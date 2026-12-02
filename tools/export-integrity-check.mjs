// 导出完整性检查器（2026-11-30 重写；审查 P1-C6 修五类漏报）。
//
// 起因（2026-09-23 事故）：删除 `payProcurementBalance` 函数时漏改 `Object.assign(window.GameRemake,{...})`
// 导出块里的同名引用，bundle 执行到该行抛 ReferenceError，整个 IIFE 中断 —— 页面全白。
// 而 Node 端的单模块测试全都 capturing 不到（它们各自 require 单个模块，不跑 app.js 的导出块）。
//
// 设计原则（重写后的取舍）：能用运行时真相的地方不做静态分析。
//   ① 模型层 13 个模块能在 Node 里加载 → 加载后遍历导出表，值为 undefined 即坏。这就是全部真相，
//      不需要任何词法扫描。（旧版对这些模块做静态扫描，反而因花括号/正则识别不准产生误报与漏报。）
//   ② app.js 依赖 DOM 加载不了 → 只做一种保守静态检查：导出块 `key:VALUE` 的 VALUE 必须在 app.js
//      里有声明形态（任何位置）。不做作用域分析——「定义被挪进嵌套函数」这类错误浏览器测试加载页面即红。
//   ③ 调用点：用 ① 得到的运行时真实导出表，比对**全部模块 + index.html** 源码里的 `XxxGame.xxx` 引用。
//      （旧版只查 app.js/index.html 里的 GameRemake.，模型层模块间的调用写错名查不到。）
//
// 覆盖审查列出的变异体：
//   E1/E6/E11  导出引用不存在的函数（对象字面量 / 逐键赋值两种写法）       → ②
//   E7/E8      SystemGame / SaveCodec 导出块引用未定义                      → ①（旧版检查清单缺这些模块）
//   E9         模型层模块里的调用点写错名                                   → ③
//   E4/E6      导出块里有含 } 或 ) 的注释、字符串                           → 新解析器逐字符跳过，不再误报
//
// 用法：node tools/export-integrity-check.mjs
import {readFile} from 'node:fs/promises';
import {dirname, join, resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {createRequire} from 'node:module';

const root=resolve(dirname(fileURLToPath(import.meta.url)),'..');
const sourceDir=join(root,'remake');
const require=createRequire(import.meta.url);

// 全部进入 bundle 的模块（与 index.html 的 data-sources 一致）
const UI_MODULE_LIST=['ui/core.js','ui/operations.js','ui/market.js','ui/company.js','ui/talent.js','ui/report.js','ui/estate.js','ui/shell.js'];
const ALL_MODULES=['rng.js','cash.js','save-codec.js','history.js','progression.js','report.js','talent.js','company.js','estate.js','operations.js','market.js','system.js','audio.js',...UI_MODULE_LIST];
const UI_MODULES=new Set(UI_MODULE_LIST);
const RUNTIME_MODULES=ALL_MODULES.filter(n=>!UI_MODULES.has(n));
// 导出命名空间的命名模式：XxxGame / GameCash / GameRandom / SaveCodec / SfxGame
const NS_RE=/^(?:[A-Za-z]+Game|SaveCodec|GameRandom|GameCash|SfxGame)$/;

const fails=[],warns=[];
const fail=m=>fails.push(m),warn=m=>warns.push(m);

// ---- 唯一需要的词法工具：跳过字符串 / 注释 / 正则，找到对象字面量的闭合花括号 -------------
// 只用于 app.js 的导出块定位。逐字符、状态机式，比旧版的「数括号」稳：
// 关键改进是正则字面量的识别——用「上一个 token」判断（return/typeof/运算符后面是正则；标识符、)、数字后面是除号）。
const REGEX_KEYWORDS=new Set(['return','typeof','case','in','of','instanceof','new','void','delete','do','else','yield','await','throw']);
function skipLiteral(src,i){
  // 返回 [nextIndex, isRegex]；i 指向字符串/模板/注释/正则的起始字符。不是字面量则返回 null。
  const c=src[i],n=src[i+1];
  if(c==='/'&&n==='/'){const e=src.indexOf('\n',i);return [e<0?src.length:e,false]}
  if(c==='/'&&n==='*'){const e=src.indexOf('*/',i+2);return [e<0?src.length:e+2,false]}
  if(c==='"'||c==="'"||c==='`'){
    let j=i+1;
    while(j<src.length&&src[j]!==c){if(src[j]==='\\'){j+=2;continue}
      if(c==='`'&&src[j]==='$'&&src[j+1]==='{'){ // 模板插值：递归跳到配对的 }
        let d=1,k=j+2;while(k<src.length&&d>0){const r=skipLiteral(src,k);if(r){k=r[0];continue}if(src[k]==='{')d++;else if(src[k]==='}')d--;k++}
        j=k;continue}
      j++}
    return [Math.min(src.length,j+1),false]
  }
  return null;
}
// 从 openBrace 起扫到配对的 }，返回其下标（-1 表示未找到）。期间跳过字符串/注释/正则。
function matchBrace(src,openBrace,lastTokenBefore){
  let depth=0,i=openBrace,lastToken=lastTokenBefore||'';
  while(i<src.length){
    const c=src[i];
    const lit=skipLiteral(src,i);
    if(lit){i=lit[0];lastToken='"';continue}
    if(/[A-Za-z_$]/.test(c)){let j=i;while(j<src.length&&/[\w$]/.test(src[j]))j++;lastToken=src.slice(i,j);i=j;continue}
    if(c==='/'){
      // 正则还是除号：上一个 token 是关键字/运算符/起始 → 正则
      if(REGEX_KEYWORDS.has(lastToken)||/^[()\[\{,;:=!?:&|+\-*%<>^~]$/.test(lastToken)||lastToken===''){
        let j=i+1,inClass=false;for(;j<src.length;j++){const x=src[j];if(x==='\\'){j++;continue}if(x==='[')inClass=true;else if(x===']')inClass=false;else if(x==='/'&&!inClass)break;else if(x==='\n')break}
        i=j+1;lastToken='regex';continue;
      }
    }
    if(c==='{')depth++;
    else if(c==='}'){depth--;if(depth===0)return i}
    else if(c==='/')lastToken='/';
    if(!/\s/.test(c)&&c!=='{'&&c!=='}')lastToken=c;
    i++;
  }
  return -1;
}
// 解析对象字面量块体内的顶层 `key: VALUE`（VALUE 为裸标识符）。逐字符跳过嵌套层与字面量。
function parseMembers(src,openBrace,closeBrace){
  const members=[];let i=openBrace+1,depth=0,key='',expectKey=true;
  while(i<closeBrace){
    const c=src[i];
    const lit=skipLiteral(src,i);if(lit){i=lit[0];continue}
    if(c==='{'){depth++;i++;continue}
    if(c==='}'){depth--;i++;continue}
    if(depth===0){
      if(expectKey&&/[A-Za-z_$]/.test(c)){let j=i;while(j<closeBrace&&/[\w$]/.test(src[j]))j++;key=src.slice(i,j);i=j;expectKey=false;continue}
      if(c===':'&&key){let j=i+1;while(j<closeBrace&&/\s/.test(src[j]))j++;let k=j;while(k<closeBrace&&/[\w$]/.test(src[k]))k++;
        const value=src.slice(j,k);let after=k;while(after<closeBrace&&/\s/.test(src[after]))after++;
        if(/^[A-Za-z_$][\w$]*$/.test(value)&&src[after]===','){members.push({key,value})}
        else if(/^[A-Za-z_$][\w$]*$/.test(value)&&after>=closeBrace){members.push({key,value})}
        key='';i=k;continue}
      if(c===','){expectKey=true}
      else if(c!==' '&&c!=='\n'&&c!=='\t'&&c!=='\r'){expectKey=false}
    }
    i++;
  }
  return members;
}

// ---- ① 运行时：加载全部模型层模块，导出表不得有 undefined；同时得到真实导出表 ----
function loadRuntime(){
  global.window=global;
  // 最小 DOM stub：audio.js 在模块顶层注册事件监听；没有这些它加载即抛，检查器就看不到它的导出表。
  if(typeof global.localStorage==='undefined')global.localStorage={getItem:()=>null,setItem(){},removeItem(){}};
  if(typeof global.addEventListener!=='function'){global.addEventListener=()=>{};global.removeEventListener=()=>{}}
  const loaded=[];
  for(const name of RUNTIME_MODULES){
    try{require(join(sourceDir,name));loaded.push(name)}
    catch(err){fail(`${name}: Node 加载失败 —— ${err.message}`)}
  }
  const namespaces=Object.keys(global).filter(k=>NS_RE.test(k)&&global[k]&&typeof global[k]==='object');
  if(!namespaces.length)fail('未在 Node 环境发现任何导出对象，检查器失效');
  let members=0;
  const exportedByNs=new Map();
  for(const ns of namespaces){
    exportedByNs.set(ns,new Set());
    for(const [key,value] of Object.entries(global[ns])){
      members++;exportedByNs.get(ns).add(key);
      if(value===undefined)fail(`${ns}.${key} 运行时为 undefined —— 导出块引用了不存在的函数`);
      else if(value===null)warn(`${ns}.${key} 运行时为 null`);
    }
  }
  console.log(`  · 运行时：加载 ${loaded.length} 个模块 / 命名空间 ${namespaces.length} 个 / 成员 ${members} 项`);
  return exportedByNs;
}

// ---- ② UI 模块静态：导出块引用的标识符必须在共享 IIFE 的 UI 模块集合中有声明；同时收集 GameRemake 导出键 ----
async function checkAppExports(exportedByNs){
  const uiSources=[];
  const declared=new Set();
  for(const name of UI_MODULE_LIST){
    const src=await readFile(join(sourceDir,name),'utf8');
    uiSources.push({name,src});
    for(const m of src.matchAll(/\bfunction\s+([A-Za-z_$][\w$]*)\s*\(/g))declared.add(m[1]);
    for(const m of src.matchAll(/\b(?:var|let|const)\s+([A-Za-z_$][\w$]*)/g))declared.add(m[1]);
    for(const m of src.matchAll(/,\s*([A-Za-z_$][\w$]*)\s*=/g))declared.add(m[1]); // var a=1,b=2 的 b
  }
  const exported=exportedByNs.get('GameRemake')||new Set();
  let checked=0;
  for(const {name,src} of uiSources){
    // 写法一/二：window.GameRemake={…} / Object.assign(window.GameRemake,{…})
    const re=/(?:window\.GameRemake\s*=\s*|Object\.assign\(\s*window\.GameRemake\s*,\s*)\{/g;
    let m;
    while((m=re.exec(src))){
      const open=m.index+m[0].length-1;
      const close=matchBrace(src,open,'(');
      if(close<0){fail(`${name}: 第 ${src.slice(0,m.index).split('\n').length} 行的 GameRemake 导出块花括号不配对（解析失败，无法校验该块）`);continue}
      for(const {key,value} of parseMembers(src,open,close)){
        exported.add(key);checked++;
        if(declared.has(value)||/^(?:function|true|false|null|undefined|\d)/.test(value))continue;
        fail(`${name} 导出 \`${key}\` 引用了未声明的标识符 \`${value}\`（第 ${src.slice(0,m.index).split('\n').length} 行附近的导出块）—— bundle 加载会抛 ReferenceError、整页空白`);
      }
    }
    // 写法三：window.GameRemake.NAME = VALUE;
    for(const p of src.matchAll(/window\.GameRemake\.([A-Za-z_$][\w$]*)\s*=\s*([A-Za-z_$][\w$]*)\s*;/g)){
      exported.add(p[1]);checked++;
      if(!declared.has(p[2]))fail(name+' 逐键导出 `'+p[1]+'` 引用了未声明的标识符 `'+p[2]+'`（第 '+src.slice(0,p.index).split('\n').length+' 行）');
    }
  }
  if(!checked)fail('未能从 ui/*.js 解析出任何 GameRemake 导出，检查器失效');
  exportedByNs.set('GameRemake',exported);
  console.log(`  · UI 模块静态（${UI_MODULE_LIST.length} 文件）：导出成员 ${checked} 项 / 引用全部有声明`);
}

// ---- ③ 调用点：全部模块 + index.html 里的 `Ns.member` 引用必须在真实导出表里 ----
async function checkCallSites(exportedByNs){
  const callRe=/\b([A-Za-z]+Game|SaveCodec|GameRandom|GameCash|SfxGame)\.([A-Za-z_$][\w$]*)/g;
  let refs=0,missing=0;
  for(const name of [...ALL_MODULES,'index.html']){
    const src=await readFile(join(sourceDir,name),'utf8');
    let m;const seen=new Set();
    while((m=callRe.exec(src))){
      // 只看代码里的引用，跳过注释与字符串里的文字（onclick 字符串里的 GameRemake.xxx 是真调用，要算）
      const ns=m[1],id=m[2],ex=exportedByNs.get(ns);if(!ex)continue;
      const tag=ns+'.'+id;if(seen.has(tag))continue;
      if(ex.has(id)){refs++;continue}
      // 跳过行注释里的提及
      const lineStart=src.lastIndexOf('\n',m.index)+1;if(src.slice(lineStart,m.index).trimStart().startsWith('//'))continue;
      seen.add(tag);
      const line=src.slice(0,m.index).split('\n').length;
      fail(`${name} 第 ${line} 行引用了未导出的 \`${tag}\` —— ${UI_MODULES.has(name)||name==='index.html'?'点击该处会抛 TypeError（或被 runAction 吞掉后表现为按钮无反应）':'模型层模块间调用，运行时会抛 TypeError'}`);
      missing++;
    }
  }
  console.log(`  · 调用点：${ALL_MODULES.length+1} 个文件 / 有效引用 ${refs} 处 / 未导出 ${missing} 处`);
}

// ---- 主流程 ----------------------------------------------------------------
console.log('EXPORT INTEGRITY CHECK');
const exportedByNs=loadRuntime();
await checkAppExports(exportedByNs);
await checkCallSites(exportedByNs);

for(const w of warns)console.log(`  ! WARN ${w}`);
if(fails.length){
  console.error(`\nEXPORT INTEGRITY FAIL (${fails.length})`);
  for(const f of fails.slice(0,40))console.error(`  ✗ ${f}`);
  if(fails.length>40)console.error(`  … 还有 ${fails.length-40} 条`);
  process.exit(1);
}
console.log('EXPORT INTEGRITY PASS · 运行时导出无 undefined / app.js 导出引用有声明 / 全模块调用点有导出');
