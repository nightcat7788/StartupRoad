// 布局病理巡检：专门抓 ui-sweep 抓不到、但玩家一眼就能看见的三类 CSS 病。
//
// 为什么单开一个工具：
//   1) 竖排文本 —— 文本节点作为网格容器的直接子项，被自动排进 18px 首列，一个字一行。
//      （2026-09-25 真实报障：自研立项的"技术授权"卡片就是这个，卡片还同时缺 grid-column 被挤进窄列）
//   2) 复选框/单选被全局触控规则撑成大方块 —— 全局 min-height:44px 泄漏进小控件。
//   3) 内容被 overflow:hidden 的父容器横向裁掉且无法滚动 —— 数据永远看不到。
//
// 这三类都不会触发 JS 异常、不会让页面变短、也不会产生横向溢出，
// 所以 ui-sweep / layout-width-test / browser-test 全部会"通过"，只有人眼能发现。
// 因此这里全部改成量化判定（几何 + computed style），不依赖看图。
//
// 用法：node tools/layout-pathology.mjs
import {mkdtempSync, readFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';
import {spawn} from 'node:child_process';
import {pathToFileURL} from 'node:url';
import chromePath from '../remake/chrome-path.cjs';
import {cleanupProfile} from '../remake/cdp-client.cjs';

const root = resolve(import.meta.dirname, '..');
const entry = pathToFileURL(join(root, 'remake', 'index.html')).href;
const CHROME = chromePath();
const wait = ms => new Promise(r => setTimeout(r, ms));

const profile = mkdtempSync(join(tmpdir(), 'zgc-pathology-'));
const browser = spawn(CHROME, ['--headless=new', '--no-sandbox', '--disable-dev-shm-usage', '--disable-gpu',
  '--no-first-run', '--remote-debugging-port=0', '--user-data-dir=' + profile, 'about:blank'], {stdio: 'ignore'});

let port;
for (let i = 0; i < 150; i++) {
  try { port = readFileSync(join(profile, 'DevToolsActivePort'), 'utf8').split('\n')[0]; break; } catch { await wait(80); }
}
if (!port) { console.error('无法启动 Chrome'); browser.kill(); process.exit(1); }

const target = await (await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, {method: 'PUT'})).json();
const ws = new WebSocket(target.webSocketDebuggerUrl);
let id = 0;
const pending = new Map();
const pageErrors = [];
ws.addEventListener('message', e => {
  const m = JSON.parse(e.data);
  if (m.id) { const p = pending.get(m.id); if (p) { pending.delete(m.id); m.error ? p.reject(Error(m.error.message)) : p.resolve(m.result); } }
  else if (m.method === 'Runtime.exceptionThrown') pageErrors.push((m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text || '').split('\n')[0]);
  // 2026-11-30：玩家可点的动作全部经 runAction 包装，异常被捕获后走 operationFailure → console.error，
  // 不触发 Runtime.exceptionThrown。不收集它，巡检对所有「点击后崩溃」是盲的。
  else if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error') pageErrors.push('console.error: ' + (m.params.args || []).map(a => a.value || a.description || '').join(' ').split('\n')[0].slice(0, 160));
});
// P0（2026-11-30）：连接关闭时必须拒绝所有挂起请求，否则 Chrome 中途死亡会让进程以退出码 0 静默结束并报 PASS
let wsClosed = false;
ws.addEventListener('close', () => { wsClosed = true; for (const {reject} of pending.values()) reject(Error('Chrome 调试连接已关闭')); pending.clear(); });
await new Promise((r, j) => { ws.addEventListener('open', r); ws.addEventListener('error', j); });
const send = (method, params = {}) => new Promise((r, j) => {
  if (wsClosed || ws.readyState !== 1) return j(Error('Chrome 调试连接已关闭'));
  const i = ++id; pending.set(i, {resolve: r, reject: j}); ws.send(JSON.stringify({id: i, method, params}));
});
const evaluate = async expr => {
  const r = await send('Runtime.evaluate', {expression: expr, returnByValue: true, awaitPromise: true});
  if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
  return r.result.value;
};

await send('Runtime.enable');
await send('Page.enable');
await send('Page.navigate', {url: entry});
await wait(1000);
await evaluate(`(()=>{document.getElementById('company-input').value='病理巡检';document.getElementById('ceo-input').value='林远';document.getElementById('new-game').click();return 1})()`);
await wait(600);

// 中局状态：空公司走的渲染分支和有数据完全不同，必须长出真实数据再巡检。
await send('Emulation.setDeviceMetricsOverride', {width: 1280, height: 900, deviceScaleFactor: 1, mobile: false});
await wait(200);
await evaluate(`(async()=>{
  const sleep=ms=>new Promise(r=>setTimeout(r,ms));
  const start=GameRemake.state().months;
  for(let i=0;i<40;i++){
    if(GameRemake.state().months-start>=96)break;
    if(!GameRemake.runMonths(6))break;
    await sleep(40);
    let g=0;const m=document.getElementById('dialog-mask');
    while(m&&!m.hidden&&g++<8){document.getElementById('dialog-close').click();await sleep(25)}
  }
  return 1})()`);
await evaluate(`(()=>{
  const s=GameRemake.state();
  for(const dept of ['研发部','销售部','生产部'])try{TalentGame.hireOrdinary(s,dept)}catch(e){}
  for(const [type,name] of [['software','巡检软件'],['hardware','巡检硬件'],['game','巡检游戏']]){
    try{const st=OperationsGame.startProduct(s,name,type,{});
      if(st.ok){s.operations.project.status='ready';s.operations.project.scopeBudgetRemaining=0;OperationsGame.release(s,'quiet')}}catch(e){}}
  const first=(s.operations.products||[])[0];
  if(first)try{OperationsGame.queueProduction(s,first.id,30)}catch(e){}
  try{CompanyGame.addReceivable(s,{sourceId:'SWEEP',customer:'巡检客户',amount:120000,dueMonths:2,reliability:80})}catch(e){}
  try{MarketGame.applyPatent(s)}catch(e){}
  GameRemake.setOperationsView('console');
  return 1})()`);

// 判定全部量化。注意排除"视觉隐藏"容器：响应式表格把 thead 做成
// position:absolute;width:1px;clip-path:inset(50%) 是标准无障碍写法，不是裁切病。
const PROBE = `(()=>{
  const hiddenAncestor=el=>{
    for(let p=el.parentElement,i=0;p&&i<4;p=p.parentElement,i++){
      const cs=getComputedStyle(p),r=p.getBoundingClientRect();
      if(cs.clipPath&&cs.clipPath!=='none')return true;
      if(cs.position==='absolute'&&r.width<=2&&r.height<=2)return true;
      if(p.getAttribute('aria-hidden')==='true')return true;
      if(cs.display==='none')return true;
    }
    return false;
  };
  const out={vertical:[],inflated:[],clipped:[]};
  for(const el of document.querySelectorAll('#game *, .dialog *')){
    const cs=getComputedStyle(el);
    if(cs.display==='none'||cs.visibility==='hidden'||cs.opacity==='0')continue;
    const r=el.getBoundingClientRect();
    if(!r.width||!r.height)continue;
    const hasChild=[...el.childNodes].some(n=>n.nodeType===1);
    const txt=hasChild?'':(el.textContent||'').trim();
    if(txt.length>=4&&r.width<34&&r.height>=r.width*2&&r.height>=44&&!hiddenAncestor(el))
      out.vertical.push({cls:String(el.className||'').slice(0,32),txt:txt.slice(0,20),w:Math.round(r.width),h:Math.round(r.height),pcols:getComputedStyle(el.parentElement).gridTemplateColumns});
    if(el.tagName==='INPUT'&&/checkbox|radio/.test(el.type)&&(r.height>26||r.width>26))
      out.inflated.push({id:el.id,w:Math.round(r.width),h:Math.round(r.height)});
    const p=el.parentElement;
    if(p&&p!==document.body&&!hiddenAncestor(el)){
      const pcs=getComputedStyle(p),pr=p.getBoundingClientRect();
      if(/hidden|clip/.test(pcs.overflowX)&&/visible|hidden|clip/.test(pcs.overflowY)&&r.right>pr.right+2&&p.scrollWidth<=p.clientWidth+1)
        out.clipped.push({cls:String(el.className||'').slice(0,32),tag:el.tagName.toLowerCase(),over:Math.round(r.right-pr.right)});
    }
  }
  return JSON.stringify(out);})()`;

const MODULES = [['home', '经营'], ['operations', '经营室'], ['market', '市场'], ['company', '公司'], ['talent', '人才'], ['report', '报表']];
const problems = [];
let checked = 0;

async function sweep(width, label) {
  await send('Emulation.setDeviceMetricsOverride', {width, height: 900, deviceScaleFactor: 1, mobile: width < 500});
  await wait(250);
  console.log(`\n[${label} · ${width}px]`);
  for (const [page, pageLabel] of MODULES) {
    // 2026-11-30 修复审查 P1-C3：此前完全不看 pageErrors——页面渲染抛异常时，巡检的是一个没渲染出来的页面，
    // 三类布局病自然都"没有"，于是报 PASS。现在每次切换都比对异常增量，计入 problems。
    let errsBefore = pageErrors.length;
    await evaluate(`document.querySelector('#primary-nav button[data-page="${page}"]').click()`);
    await wait(160);
    const navErrs = pageErrors.slice(errsBefore);
    if (navErrs.length) { problems.push(`${label} ${width}px ${pageLabel}: 模块渲染抛异常 ${navErrs[0].slice(0, 110)}`); console.log(`  ✗ ${pageLabel.padEnd(4)} 渲染抛异常：${navErrs[0].slice(0, 100)}`); continue; }
    const count = await evaluate(`document.querySelectorAll('.module-tabs button').length`);
    if (!count) { await collect(pageLabel + '(无子视图)', width); continue; }
    for (let i = 0; i < count; i++) {
      errsBefore = pageErrors.length;
      const lab = await evaluate(`(()=>{const b=[...document.querySelectorAll('.module-tabs button')][${i}];if(!b)return '';b.click();return b.textContent.trim()})()`);
      await wait(120);
      const subErrs = pageErrors.slice(errsBefore);
      if (subErrs.length) { problems.push(`${label} ${width}px ${pageLabel}/${lab}: 子视图渲染抛异常 ${subErrs[0].slice(0, 110)}`); console.log(`  ✗ ${pageLabel.padEnd(4)} ${String(lab).padEnd(9)} 渲染抛异常：${subErrs[0].slice(0, 90)}`); continue; }
      await collect(`${pageLabel}/${lab}`, width);
    }
  }
}

async function collect(where, width) {
  checked++;
  const res = JSON.parse(await evaluate(PROBE));
  const lines = [];
  if (res.vertical.length) lines.push('竖排文本:' + JSON.stringify(res.vertical.slice(0, 3)));
  if (res.inflated.length) lines.push('复选/单选被撑大:' + JSON.stringify(res.inflated.slice(0, 3)));
  if (res.clipped.length) lines.push('不可滚动的横向裁切:' + JSON.stringify(res.clipped.slice(0, 3)));
  if (!lines.length) return;
  console.log(`  ✗ ${where.padEnd(18)} ${lines.join(' || ').slice(0, 240)}`);
  problems.push(`${width}px ${where}: ${lines.join(' / ')}`);
}

try {
  await sweep(1280, '中局');
  await sweep(390, '中局');
} catch (e) {
  problems.push('巡检异常: ' + e.message.split('\n')[0]);
}

browser.kill();
cleanupProfile(profile);   // 2026-12-01：此前从不删 profile，是链内最后一个泄留点
console.log('\n' + '='.repeat(56));
if (pageErrors.length) {
  console.log('页面级 JS 异常:');
  for (const e of [...new Set(pageErrors)].slice(0, 5)) console.log('  ! ' + e);
}
if (problems.length) {
  console.error(`LAYOUT PATHOLOGY FAIL (${problems.length})`);
  for (const p of problems) console.error('  ✗ ' + p);
  process.exit(1);
}
console.log(`LAYOUT PATHOLOGY PASS · ${checked} 个视图 × 2 宽度 · 无竖排文本 / 无被撑大的复选框 / 无不可滚动裁切`);
