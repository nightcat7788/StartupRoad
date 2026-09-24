// 导出完整性检查器。
//
// 起因（2026-09-23 事故）：删除 `payProcurementBalance` 函数时漏改 `Object.assign(window.GameRemake,{...})`
// 导出块里的同名引用，bundle 执行到该行抛 ReferenceError，整个 IIFE 中断 —— 页面全白。
// 而 Node 端的单模块测试全都 capturing 不到（它们各自 require 单个模块，不跑 app.js 的导出块）。
//
// 本脚本在三个层面做静态 + 运行时校验，秒级完成，不启动浏览器：
//   ① 导出块成员必须有定义：每个 `key:value` 里的 value 标识符，必须在同文件出现定义形态。
//   ② 模块运行时导出不得为 undefined：在 Node 里真加载模型层模块，遍历导出对象逐一取值。
//   ③ UI 字符串里的 `GameRemake.xxx` 调用必须有导出：UI 是字符串拼接出来的，onclick 写错方法名
//      只有点到那一刻才炸，人工 review 和单模块测试都容易漏。
//
// 用法：node tools/export-integrity-check.mjs
import {readFile} from 'node:fs/promises';
import {dirname, join, resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {createRequire} from 'node:module';

const root=resolve(dirname(fileURLToPath(import.meta.url)),'..');
const sourceDir=join(root,'remake');
const require=createRequire(import.meta.url);

// 模型层模块：可在 Node 里直接 require（无 DOM 依赖）。app.js 属于 UI 层，只能静态检查 + browser-test 覆盖。
const RUNTIME_MODULES=['rng.js','cash.js','history.js','progression.js','report.js','talent.js','company.js','estate.js','operations.js','market.js'];

const fails=[],warns=[];
const fail=m=>fails.push(m),warn=m=>warns.push(m);

// ---- 通用工具 --------------------------------------------------------------
// 收集“成员名”用宽松正则（值可能是内联函数 `key:function(){}`，只要 key 有效即可）。
const KEY_RE=/([A-Za-z_$][\w$]*)\s*:/g;
// 校验“值是有定义的标识符”用严格正则：值必须是裸标识符，且紧跟 `,` 或 `}`——
// 这样 `{state:function(){...}}` 里的 `function` 不会被误判成一个需要去查定义的函数引用。
const VALUE_RE=/([A-Za-z_$][\w$]*)\s*:\s*([A-Za-z_$][\w$]*)\s*(?=[,}])/g;
// 导出块里“= 右边是定义名”的其它形态：`avar:function`, `avar=` 等
const ASSIGN_RE=/Object\.assign\(\s*window\.([A-Za-z_$][\w$]*)\s*,\s*\{/g;
const LITERAL_RE=/window\.([A-Za-z_$][\w$]*)\s*=\s*\{/g;

// 关键字不能被当成“需要查定义的标识符”
const RESERVED=new Set(['function','async','await','true','false','null','undefined','new','typeof','void','delete','in','of','instanceof','this']);

// 抽取一个文件里所有被定义过的顶层名：函数声明、var/let/const（含 `var a=1,b=2` 多重声明）、裸赋值。
// 按顶层逗号切分（跳过括号/花括号/引号内部）
function splitTopLevel(s){
  const out=[];let cur='',depth=0,quote=null;
  for(let i=0;i<s.length;i++){
    const ch=s[i],prev=s[i-1];
    if(quote){cur+=ch;if(ch===quote&&prev!=='\\')quote=null;continue}
    if(ch==='"'||ch==="'"||ch==='`'){quote=ch;cur+=ch;continue}
    if(ch==='('||ch==='['||ch==='{'){depth++;cur+=ch;continue}
    if(ch===')'||ch===']'||ch==='}'){depth--;cur+=ch;continue}
    if(ch===','&&depth===0){out.push(cur);cur='';continue}
    cur+=ch;
  }
  out.push(cur);
  return out;
}

// 从 start 扫到深度为 0 的 `;`（找不到就到行尾），期间跳过括号与字符串。
// MAX_SPAN 很关键：一旦某处括号失配，扫描会一路吞到文件尾，把沿途所有标识符都误收成“已定义”，
// 真正的漏定义反而被判定为安全 —— 宁可少收，不可误判通过。
const MAX_SPAN=800;
function scanStatementEnd(src,start){
  const limit=Math.min(src.length,start+MAX_SPAN);
  let depth=0,quote=null;
  for(let i=start;i<limit;i++){
    const ch=src[i],prev=src[i-1];
    if(quote){if(ch===quote&&prev!=='\\')quote=null;continue}
    if(ch==='"'||ch==="'"||ch==='`'){quote=ch;continue}
    if(ch==='('||ch==='['||ch==='{'){depth++;continue}
    if(ch===')'||ch===']'||ch==='}'){depth--;continue}
    if(ch===';'&&depth===0)return i;
    if(ch==='\n'&&depth===0)return i;
  }
  // 超长：退化为到行尾，不再继续吞
  const nl=src.indexOf('\n',start);
  return nl<0?src.length:Math.min(nl,limit);
}

function definitionNames(src){
  const names=new Set();
  for(const m of src.matchAll(/\bfunction\s+([A-Za-z_$][\w$]*)\s*\(/g))names.add(m[1]);
  // var/let/const 声明：深度感知地取到语句尾，再按顶层逗号拆出每个被声明的名字
  const declRe=/\b(?:var|let|const)\s+/g;
  let m;
  while((m=declRe.exec(src))){
    const body=src.slice(m.index+m[0].length,scanStatementEnd(src,m.index+m[0].length));
    for(const part of splitTopLevel(body)){
      const id=part.match(/^\s*([A-Za-z_$][\w$]*)/);
      if(id)names.add(id[1]);
    }
  }
  // 裸赋值：`NAME=function` / `NAME={...}`（代码块或语句边界之后）
  for(const a of src.matchAll(/(?:^|[;{}\n])\s*([A-Za-z_$][\w$]*)\s*=/gm))names.add(a[1]);
  return names;
}

function collectBlocks(src){
  const blocks=[];
  const scan=(re,kind)=>{
    re.lastIndex=0;
    let m;
    while((m=re.exec(src))){
      const braceStart=src.indexOf('{',m.index+m[0].length-1);
      if(braceStart<0)continue;
      let depth=0,i=braceStart,end=-1;
      for(;i<src.length;i++){
        const ch=src[i];
        if(ch==='{')depth++;
        else if(ch==='}'){depth--;if(depth===0){end=i;break}}
      }
      if(end<0)continue;
      // 保留结尾的 `}` 作为哨兵：当对象是最后一项成员时，lookahead `[,}]` 才有东西可锚定。
      // 少了这个哨兵，每个导出块的最后一项都会被静默跳过（事故恰恰最爱藏在最后追加的那一项里）。
      const body=src.slice(braceStart+1,end)+'}';
      const keys=[],references=[];
      KEY_RE.lastIndex=0;
      let km;
      while((km=KEY_RE.exec(body)))keys.push(km[1]);
      VALUE_RE.lastIndex=0;
      let vm;
      while((vm=VALUE_RE.exec(body))){
        if(RESERVED.has(vm[2]))continue;
        references.push({key:vm[1],value:vm[2]});
      }
      blocks.push({namespace:m[1],kind,keys,members:references,at:src.slice(0,m.index).split('\n').length});
    }
  };
  scan(ASSIGN_RE,'Object.assign');
  scan(LITERAL_RE,'literal');
  return blocks;
}

// ---- ① 导出成员必须有定义 --------------------------------------------------
// app.js 属于 UI 层，无法在 Node 里加载（依赖 document），它的导出块一旦引用了不存在的标识符，
// bundle 加载即 ReferenceError → 整页空白。这是 2026-09-23 事故的确切位置，必须硬失败。
// 模型层模块已由 ② 的运行时检查兜底，这里只做交叉参考，降级为 warn。
async function checkMembersHaveDefinitions(){
  for(const name of ['app.js',...RUNTIME_MODULES]){
    const strict=name==='app.js';
    const src=await readFile(join(sourceDir,name),'utf8');
    const blocks=collectBlocks(src);
    if(!blocks.length){warn(`${name}: 未发现任何导出块`);continue}
    const defined=definitionNames(src);
    const seen=new Set();
    for(const block of blocks){
      for(const {key,value} of block.members){
        const tag=`${name}:${block.namespace}.${key}`;
        if(seen.has(tag))continue;
        seen.add(tag);
        if(value==='undefined'||value==='null')continue;
        if(defined.has(value))continue;
        const msg=`${tag} 引用了未见定义的成员 \`${value}\`（第 ${block.at} 行附近）`;
        if(strict)fail(`${msg} —— app.js 导出块引用不存在会导致 bundle 加载抛 ReferenceError、整页空白`);
        else warn(`${msg}（模型层，以运行时检查结果为准）`);
      }
    }
  }
}

// ---- ② 运行时导出不得为 undefined -----------------------------------------
function checkRuntimeExports(){
  global.window=global;
  for(const name of RUNTIME_MODULES){
    try{require(join(sourceDir,name))}
    catch(err){fail(`${name}: Node 加载失败 —— ${err.message}`);continue}
  }
  const namespaces=Object.keys(global).filter(k=>/Game$/.test(k)&&global[k]&&typeof global[k]==='object');
  if(!namespaces.length){fail('未在 Node 环境发现任何 *Game 导出对象，检查器失效');return}
  let members=0;
  for(const ns of namespaces){
    for(const [key,value] of Object.entries(global[ns])){
      members++;
      if(value===undefined)fail(`${ns}.${key} 运行时为 undefined —— 导出块引用了不存在的函数`);
      else if(value===null)warn(`${ns}.${key} 运行时为 null`);
    }
  }
  console.log(`  · 运行时校验命名空间 ${namespaces.length} 个 / 成员 ${members} 项`);
}

// ---- ③ UI 字符串里的 GameRemake 调用必须有导出 ----------------------------
async function checkUiCallSites(){
  const appSrc=await readFile(join(sourceDir,'app.js'),'utf8');
  const htmlSrc=await readFile(join(sourceDir,'index.html'),'utf8');
  const exported=new Set();
  for(const block of collectBlocks(appSrc)){
    if(block.namespace!=='GameRemake')continue;
    for(const key of block.keys)exported.add(key);
  }
  // app.js 里形如 `GameRemake.xxx=function` / `window.GameRemake.xxx=` 的直接挂载也算导出
  for(const m of appSrc.matchAll(/GameRemake\.([A-Za-z_$][\w$]*)\s*=/g))exported.add(m[1]);
  if(!exported.size){fail('未能从 app.js 解析出 GameRemake 导出集合');return}

  const check=(label,src)=>{
    const missing=new Map();
    for(const m of src.matchAll(/GameRemake\.([A-Za-z_$][\w$]*)/g)){
      const name=m[1];
      if(exported.has(name))continue;
      if(!missing.has(name))missing.set(name,src.slice(0,m.index).split('\n').length);
    }
    for(const [name,line] of missing)fail(`${label} 调用了未导出的 \`GameRemake.${name}\`（第 ${line} 行）—— 点击该处按钮会抛 TypeError`);
    return missing.size;
  };
  check('app.js',appSrc);
  check('index.html',htmlSrc);
  console.log(`  · GameRemake 导出 ${exported.size} 项，UI 调用点校验完成`);
}

// ---- 主流程 ----------------------------------------------------------------
console.log('EXPORT INTEGRITY CHECK');
await checkMembersHaveDefinitions();
checkRuntimeExports();
await checkUiCallSites();

for(const w of warns)console.log(`  ! WARN ${w}`);
if(fails.length){
  console.error(`\nEXPORT INTEGRITY FAIL (${fails.length})`);
  for(const f of fails)console.error(`  ✗ ${f}`);
  process.exit(1);
}
console.log('EXPORT INTEGRITY PASS · 导出成员有定义 / 运行时无 undefined / UI 调用点全部有导出');
