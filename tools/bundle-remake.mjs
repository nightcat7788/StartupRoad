// 把重制版首屏的 21 个样式表与 13 个脚本各合并成 1 个文件，把首屏阻塞请求从 35 降到 3。
//
// 用法：
//   node tools/bundle-remake.mjs          生成 / 刷新 bundle.css 与 bundle.js
//   node tools/bundle-remake.mjs --check  只校验产物与源文件一致（供测试链防漂移）
//
// 幂等：合并后的入口标签带 data-sources，列出原始文件与顺序；再次运行读的就是这份清单，
// 不会因为入口里已经只剩 bundle.* 而丢失源文件顺序。
import {readdir, readFile, stat, writeFile} from 'node:fs/promises';
import {dirname, join, resolve} from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';
import {createHash} from 'node:crypto';
import {gzipSync,gunzipSync} from 'node:zlib';

const root=resolve(dirname(fileURLToPath(import.meta.url)),'..');
const sourceDir=join(root,'remake');
const entry=join(sourceDir,'index.html');
const CSS_BUNDLE='bundle.css',JS_BUNDLE='bundle.js';

const linkRe=/[ \t]*<link rel="stylesheet" href="([^"]+)"([^>]*)>\r?\n?/g;
const scriptRe=/[ \t]*<script src="([^"]+)"([^>]*)><\/script>\r?\n?/g;

function parseTags(html,pattern){
  const found=[];
  for(const match of html.matchAll(pattern))found.push({href:match[1],attrs:match[2]||'',start:match.index,raw:match[0]});
  return found;
}

// 已合并的入口用 data-sources 记住源清单；未合并的入口直接按标签顺序取。
// href 允许携带 ?v=… 缓存击穿参数（构建时写入内容 hash），解析源清单时剥离 query。
function sourcesOf(tags,bundleName){
  const bare=x=>x.split('?')[0];
  const bundled=tags.find(x=>bare(x.href)===bundleName);
  if(!bundled)return {list:tags.map(x=>x.href),bundled:null};
  // P2-8（2026-11-29 修复评审）：入口里出现 data-sources 之外的新引用必须直接报错——
  // 旧写法 rewrite 会把不在清单里的标签整体删除且 bundle 不含它，新功能在发布版"彻底消失"
  // 而构建仍打印 PASS，文件留在磁盘零引用。新增 css/js 后把它写进 bundle 标签的 data-sources 再构建。
  const stray=tags.filter(x=>x!==bundled).map(x=>bare(x.href));
  if(stray.length)throw Error(`${bundleName} 入口存在未合并的新引用：${stray.join('、')}。请把它加进 bundle 标签的 data-sources 清单后重新运行构建（发布版才会真正包含它）`);
  const declared=(bundled.attrs.match(/data-sources="([^"]*)"/)||[])[1];
  if(!declared)throw Error(`${bundleName} 缺少 data-sources，无法确定源文件与顺序`);
  const list=declared.split(',').map(x=>x.trim()).filter(Boolean);
  if(!list.length)throw Error(`${bundleName} 的 data-sources 为空`);
  return {list,bundled};
}

async function readSources(names){
  const parts=[];
  for(const name of names){
    if(!/^(?:ui\/)?[a-zA-Z0-9._-]+\.(css|js)$/.test(name))throw Error('非法的合并源文件：'+name);
    // 2026-11-30（审查 P1-C2）：读入即把 CRLF 规范化为 LF。否则 Windows 新 clone（autocrlf=true）
    // 把源文件转成 CRLF 后，--check 与按 LF 构建的 bundle.* 逐字节比较必败，59 步链停在第 3 步。
    const text=(await readFile(join(sourceDir,name),'utf8')).replace(/\r\n/g,'\n');
    parts.push({name,text});
  }
  return parts;
}

function joinCss(parts){
  return parts.map(p=>`/* ===== ${p.name} ===== */\n${p.text.replace(/\s*$/,'')}\n`).join('\n');
}

// 模型层源文件各自以 `})();` 收尾，直接拼接并补空语句；ui/*.js 拆分为按领域划分的独立源码文件，
// 在构建阶段自动合并入同一 IIFE 共享闭包，既保持单文件语法校验通过，又不产生额外运行时开销。
function joinJs(parts){
  const out=[];
  for(let i=0;i<parts.length;){
    if(parts[i].name.startsWith('ui/')){
      const group=[];
      while(i<parts.length&&parts[i].name.startsWith('ui/'))group.push(parts[i++]);
      const inner=group.map(p=>`  /* ===== ${p.name} ===== */\n${p.text.replace(/\s*$/,'')}`).join('\n\n');
      out.push(`/* ===== ui bundle (${group.map(p=>p.name).join(', ')}) ===== */\n(function(){\n  'use strict';\n${inner}\n})();\n;\n`);
    }else{
      const p=parts[i++];
      out.push(`/* ===== ${p.name} ===== */\n${p.text.replace(/\s*$/,'')}\n;\n`);
    }
  }
  return out.join('\n');
}

const sha=text=>createHash('sha256').update(text).digest('hex');

// 工程守卫（2026-11-29 / 2026-12-01 扩展至全命名空间）：
// 1. 校验全部 window.<Namespace> 顶层导出块与 Object.assign(window.<Namespace>, ...) 无同名静默覆盖；
// 2. 校验 remake/assets/ 总体积不突破 17MB 预算，防止大素材回潮。
function checkDuplicateGameRemakeKeys(jsParts){
  const seenByNs=new Map();
  const dups=[];
  for(const part of jsParts){
    const text=part.text;
    const re=/(?:window\.([A-Za-z_$][A-Za-z0-9_$]*)\s*=\s*\{|Object\.assign\(\s*window\.([A-Za-z_$][A-Za-z0-9_$]*)\s*,\s*\{)/g;
    let m;
    while((m=re.exec(text))){
      const ns=m[1]||m[2];
      if(!seenByNs.has(ns))seenByNs.set(ns,new Map());
      const seen=seenByNs.get(ns);
      let depth=1,i=re.lastIndex;
      while(i<text.length&&depth>0){
        const ch=text[i];
        if(ch==='{'||ch==='('||ch==='[')depth++;
        else if(ch==='}'||ch===')'||ch===']')depth--;
        i++;
      }
      const body=text.slice(re.lastIndex,i-1);
      // 仅提取最外层 key（depth===0 的 key: 形式）
      let d=0,tok='',inStr=false,q='';
      for(let j=0;j<body.length;j++){
        const c=body[j];
        if(inStr){if(c==='\\'){j++;continue}if(c===q)inStr=false;continue}
        if(c==="'"||c==='"'||c==='`'){inStr=true;q=c;continue}
        if(c==='{'||chOpen(c)){d++;continue}
        if(c==='}'||chClose(c)){d--;continue}
        if(d===0){
          if(c===':'){
            const key=tok.trim().replace(/^.*,\s*/,'').trim();
            if(/^[A-Za-z_$][A-Za-z0-9_$]*$/.test(key)){
              if(seen.has(key))dups.push(`${ns}.${key}（${seen.get(key)} vs ${part.name}）`);
              else seen.set(key,part.name);
            }
            tok='';
          }else if(c===','){tok=''}
          else tok+=c;
        }
      }
    }
  }
  if(dups.length)throw Error(`window.* 命名空间存在重复导出键（后者会静默覆盖前者）：${dups.join('、')}`);
}
function chOpen(c){return c==='('||c==='['}
function chClose(c){return c===')'||c===']'}

async function assetsTotalBytes(dir){
  let total=0;
  for(const ent of await readdir(dir,{withFileTypes:true})){
    const p=join(dir,ent.name);
    if(ent.isDirectory())total+=await assetsTotalBytes(p);
    else total+=(await stat(p)).size;
  }
  return total;
}

async function build(){
  const html=await readFile(entry,'utf8');
  const cssTags=parseTags(html,linkRe),jsTags=parseTags(html,scriptRe);
  if(!cssTags.length)throw Error('index.html 里没有样式表引用');
  if(!jsTags.length)throw Error('index.html 里没有脚本引用');
  const css=sourcesOf(cssTags,CSS_BUNDLE),js=sourcesOf(jsTags,JS_BUNDLE);
  const cssParts=await readSources(css.list),jsParts=await readSources(js.list);
  checkDuplicateGameRemakeKeys(jsParts);
  // 资源预算（2026-12-02 瘦身后收紧）：全部引用素材经高质量有损 WebP 压缩与清理后约 2.9 MB，
  // 设 6 MB 预算（留足余量给后续新增场景），防止无损大图或未清理原型图回潮。
  const assetMB=(await assetsTotalBytes(join(sourceDir,'assets')))/1024/1024;
  const ASSET_BUDGET_MB=6;
  if(assetMB>ASSET_BUDGET_MB)throw Error(`remake/assets 体积 ${assetMB.toFixed(2)}MB 超过 ${ASSET_BUDGET_MB}.00MB 预算（当前瘦身后水位约 2.9MB）。请确认是否有无损大图或废图误入。`);
  const cssText=joinCss(cssParts),jsText=joinJs(jsParts);

  if(process.argv.includes('--check')){
    // 磁盘产物同样规范化，保证 --check 在 LF/CRLF 两种检出方式下结论一致
    const readNormalized=name=>readFile(join(sourceDir,name),'utf8').then(t=>t.replace(/\r\n/g,'\n')).catch(()=>null);
    const onDisk={
      [CSS_BUNDLE]:await readNormalized(CSS_BUNDLE),
      [JS_BUNDLE]:await readNormalized(JS_BUNDLE)
    };
    for(const [name,text] of [[CSS_BUNDLE,cssText],[JS_BUNDLE,jsText]]){
      if(onDisk[name]===null)throw Error(`缺少合并产物 ${name}，请先运行 node tools/bundle-remake.mjs`);
      if(onDisk[name]!==text)throw Error(`${name} 与源文件不一致（源 sha256=${sha(text)}，产物 sha256=${sha(onDisk[name])}），请重新运行 node tools/bundle-remake.mjs`);
    }
    // 2026-11-30（审查 P2）：--check 此前不校验 .gz 与 ?v=——把 bundle.js.gz 截成 1000 字节或把 ?v= 改成 deadbeef 都报 PASS。
    // .gz：解压后必须与源一致（服务器开 gzip_static 时直接回传，损坏 = 玩家下载到坏文件）。
    for(const [name,text] of [[CSS_BUNDLE,cssText],[JS_BUNDLE,jsText]]){
      const gzPath=join(sourceDir,name+'.gz');
      const gz=await readFile(gzPath).catch(()=>null);
      if(gz===null)throw Error(`缺少预压缩产物 ${name}.gz，请重新运行 node tools/bundle-remake.mjs`);
      let inflated=null;
      try{inflated=gunzipSync(gz).toString('utf8')}catch(_){inflated=null}
      if(inflated===null||inflated!==text)throw Error(`${name}.gz 与源文件不一致（损坏或过期），请重新运行 node tools/bundle-remake.mjs`);
    }
    // ?v=：index.html 引用的缓存击穿参数必须等于当前内容的 hash 前 10 位（否则浏览器缓存不失效）。
    {
      const htmlNow=await readFile(entry,'utf8');
      const expect={css:sha(cssText).slice(0,10),js:sha(jsText).slice(0,10)};
      const vCss=(htmlNow.match(new RegExp(CSS_BUNDLE.replace('.','\\.')+'\\?v=([0-9a-f]+)'))||[])[1];
      const vJs=(htmlNow.match(new RegExp(JS_BUNDLE.replace('.','\\.')+'\\?v=([0-9a-f]+)'))||[])[1];
      if(vCss!==expect.css)throw Error(`index.html 的 ${CSS_BUNDLE}?v=${vCss} 与内容 hash ${expect.css} 不一致，请重新运行 node tools/bundle-remake.mjs`);
      if(vJs!==expect.js)throw Error(`index.html 的 ${JS_BUNDLE}?v=${vJs} 与内容 hash ${expect.js} 不一致，请重新运行 node tools/bundle-remake.mjs`);
    }
    console.log(`REMAKE BUNDLE CHECK PASS · ${css.list.length} 个样式表 → ${CSS_BUNDLE} · ${js.list.length} 个脚本 → ${JS_BUNDLE} · .gz 与 ?v= 一致`);
    return {changed:false,css:css.list.length,js:js.list.length};
  }

  // 先删掉全部原始标签，再在第一个标签的位置插入合并后的单一引用；中间的内联 <style>
  // 原样保留并落在 bundle 之后，仍可覆盖全部样式表。
  // 2026-09-29：href 携带 ?v=<内容 hash 前 10 位>——bundle 内容变化时浏览器缓存自动失效，
  // 内容不变时保持稳定（同样的源构建出同样的参数，不破坏 --check 幂等）。
  const cssVersion=sha(cssText).slice(0,10),jsVersion=sha(jsText).slice(0,10);
  const rewrite=(text,tags,list,tag)=>{
    let next='';
    let cursor=0;
    tags.forEach((item,index)=>{
      next+=text.slice(cursor,item.start);
      if(index===0)next+=tag.replace('%SOURCES%',list.join(','));
      cursor=item.start+item.raw.length;
    });
    return next+text.slice(cursor);
  };
  // 每次重写都重新解析标签：删掉样式表后脚本标签的下标已经变了。
  const withoutCss=rewrite(html,cssTags,css.list,`  <link rel="stylesheet" href="${CSS_BUNDLE}?v=${cssVersion}" data-sources="%SOURCES%">\n`);
  const next=rewrite(withoutCss,parseTags(withoutCss,scriptRe),js.list,`  <script src="${JS_BUNDLE}?v=${jsVersion}" data-sources="%SOURCES%"></script>\n`);
  await writeFile(join(sourceDir,CSS_BUNDLE),cssText);
  await writeFile(join(sourceDir,JS_BUNDLE),jsText);
  // 预压缩产物（2026-09-26）：静态服务开 gzip_static 可直接回传，省运行时压缩；
  // gzip 压缩级别取 zlib 默认（6），与常见 nginx 预期一致。file:// 直开不受影响。
  await writeFile(join(sourceDir,CSS_BUNDLE+'.gz'),gzipSync(Buffer.from(cssText,'utf8')));
  await writeFile(join(sourceDir,JS_BUNDLE+'.gz'),gzipSync(Buffer.from(jsText,'utf8')));
  await writeFile(entry,next);
  const saved=Math.round((1-(gzipSync(Buffer.from(cssText,'utf8')).length+gzipSync(Buffer.from(jsText,'utf8')).length)/(cssText.length+jsText.length))*100);
  console.log(`REMAKE BUNDLE PASS · ${css.list.length} 个样式表 → ${CSS_BUNDLE} · ${js.list.length} 个脚本 → ${JS_BUNDLE} · 首屏阻塞请求 ${css.list.length+js.list.length+1} → 3 · 预压缩 .gz 同步产出（传输省 ~${saved}%）`);
  return {changed:true,css:css.list.length,js:js.list.length};
}

if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
  build().catch(error=>{console.error(error.message);process.exitCode=1});
}

export {build};
