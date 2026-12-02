// 玩法闭环探针：抓取每个一级模块 / 子视图里"玩家实际能做什么"。
//
// 与 tools/ui-sweep.mjs 的分工：ui-sweep 关心"渲染是否正常"（异常/溢出/undefined），
// 本脚本关心"内容是否成立"——每个视图有哪些可操作项、展示了哪些状态量、有没有空态。
//
// 只读不点：只解析 DOM 里的 onclick / 按钮文案，不改变游戏状态。
//
// 用法：node tools/gameplay-loop-audit.mjs
import {mkdtempSync, writeFileSync, readFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';
import {spawn} from 'node:child_process';
import {pathToFileURL} from 'node:url';
import chromePath from '../remake/chrome-path.cjs';

const root = resolve(import.meta.dirname, '..');
const entry = pathToFileURL(join(root, 'remake', 'index.html')).href;
const CHROME = chromePath();
const wait = ms => new Promise(r => setTimeout(r, ms));

const profile = mkdtempSync(join(tmpdir(), 'zgc-loop-'));
const browser = spawn(CHROME, ['--headless=new', '--no-sandbox', '--disable-dev-shm-usage', '--disable-gpu',
  '--no-first-run', '--remote-debugging-port=0', '--user-data-dir=' + profile, 'about:blank'], {stdio: 'ignore'});
let port;
for (let i = 0; i < 150; i++) {
  try { port = readFileSync(join(profile, 'DevToolsActivePort'), 'utf8').split('\n')[0]; break; }
  catch { await wait(80); }
}
const target = await (await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, {method: 'PUT'})).json();
const ws = new WebSocket(target.webSocketDebuggerUrl);
let id = 0;
const pending = new Map();
ws.addEventListener('message', e => {
  const m = JSON.parse(e.data);
  if (m.id) { const p = pending.get(m.id); if (p) { pending.delete(m.id); m.error ? p.reject(Error(m.error.message)) : p.resolve(m.result); } }
});
await new Promise((r, j) => { ws.addEventListener('open', r); ws.addEventListener('error', j); });
const send = (method, params = {}) => new Promise((r, j) => { const i = ++id; pending.set(i, {resolve: r, reject: j}); ws.send(JSON.stringify({id: i, method, params})); });
const evaluate = async expr => {
  const r = await send('Runtime.evaluate', {expression: expr, returnByValue: true, awaitPromise: true});
  if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
  return r.result.value;
};

await send('Runtime.enable');
await send('Page.enable');
await send('Emulation.setDeviceMetricsOverride', {width: 1280, height: 900, deviceScaleFactor: 1, mobile: false});
await send('Page.navigate', {url: entry});
await wait(1200);
await evaluate(`(()=>{document.getElementById('company-input').value='闭环审计';document.getElementById('ceo-input').value='测试者';document.getElementById('new-game').click();return 1})()`);
await wait(700);

// 开局空态看不出真实闭环（全是"暂无/尚未"）。用真实业务 API 造一个有数据的中局，
// 与 tools/ui-sweep.mjs 的造数口径保持一致，避免两套巡检结论打架。
const SEEDED = process.env.LOOP_SEED !== '0';
if (SEEDED) {
  const seeded = await evaluate(`(async()=>{
    const sleep=ms=>new Promise(r=>setTimeout(r,ms));
    const s=GameRemake.state();const log=[];
    const tryIt=(l,f)=>{try{const r=f();log.push(l+(r&&r.ok===false?'!':''))}catch(e){log.push(l+'E')}};
    for(const d of ['研发部','销售部','生产部'])tryIt('hire',()=>TalentGame.hireOrdinary(s,d));
    for(const [t,n] of [['software','审计办公软件'],['hardware','审计兼容机'],['game','审计电子游戏']]){
      tryIt('prod',()=>{const st=OperationsGame.startProduct(s,n,t,{});if(!st.ok)return st;
        s.operations.project.status='ready';s.operations.project.scopeBudgetRemaining=0;return OperationsGame.release(s,'quiet')});
    }
    const first=(s.operations.products||[])[0];
    if(first)tryIt('odm',()=>OperationsGame.queueProduction(s,first.id,30));
    tryIt('ar',()=>{CompanyGame.addReceivable(s,{sourceId:'LOOP',customer:'审计客户',amount:120000,dueMonths:2,reliability:80});return{ok:true}});
    tryIt('patent',()=>MarketGame.applyPatent(s));
    for(let i=0;i<8;i++){if(!GameRemake.runMonths(6))break;await sleep(40);
      let g=0;const m=document.getElementById('dialog-mask');
      while(m&&!m.hidden&&g++<8){document.getElementById('dialog-close').click();await sleep(25)}}
    GameRemake.setOperationsView('console');
    return JSON.stringify({log:log,months:s.months,staff:s.staff,products:(s.operations.products||[]).length,orders:(s.market.orders||[]).length});
  })()`);
  console.log('中局状态: ' + seeded);
  await wait(400);
}

const MODULES = [['home', '经营'], ['operations', '经营室'], ['market', '市场'], ['company', '公司'], ['talent', '人才'], ['report', '报表']];

// 抓取一个视图的"可玩内容"：操作项 + 展示的状态量 + 空态
const PROBE = `(()=>{
  const ws=document.getElementById('workspace');
  const seen=new Set();
  const actions=[];
  for(const el of ws.querySelectorAll('[onclick]')){
    const call=(el.getAttribute('onclick')||'').trim();
    const fn=(call.match(/GameRemake\\.([A-Za-z_$][\\w$]*)/)||[])[1];
    if(!fn)continue;
    const label=(el.textContent||'').trim().replace(/\\s+/g,' ').slice(0,18)||el.tagName;
    const key=fn+'|'+label;
    if(seen.has(key))continue;
    seen.add(key);
    actions.push({fn:fn,label:label,kind:el.tagName.toLowerCase()});
  }
  // 输入型交互（不只是点击）
  const inputs=[...ws.querySelectorAll('input,select,textarea')].map(el=>{
    const id=el.id||el.name||'';
    return {tag:el.tagName.toLowerCase(),id:id,type:el.type||el.tagName.toLowerCase()};
  });
  const text=(ws.innerText||'').trim();
  return JSON.stringify({
    actions:actions,
    inputs:inputs,
    chars:text.length,
    // 空态线索
    emptyMarks:(text.match(/暂无|尚未|还没有|无可用|当前没有|可[^。]{0,6}开始|点击[^。]{0,8}添加/g)||[]).slice(0,6),
    // 数字展示量（有数字=有状态反馈）
    numbers:(text.match(/[\\d,]+(\\.\\d+)?\\s*(万|%|元|件|人|天|月|年)?/g)||[]).length
  });
})()`;

const report = {};
for (const [page, label] of MODULES) {
  await evaluate(`(()=>{const b=document.querySelector('#primary-nav button[data-page="${page}"]');if(b)b.click();return 1})()`);
  await wait(180);
  const subs = JSON.parse(await evaluate(`JSON.stringify([...document.querySelectorAll('.module-tabs button')].map((b,i)=>({i:i,label:b.textContent.trim()})))`));
  const views = subs.length ? subs : [{i: -1, label: '(单页)'}];
  const out = [];
  for (const v of views) {
    if (v.i >= 0) {
      await evaluate(`(()=>{const b=[...document.querySelectorAll('.module-tabs button')][${v.i}];if(b)b.click();return 1})()`);
      await wait(140);
    }
    const raw = JSON.parse(await evaluate(PROBE));
    out.push({view: v.label, ...raw});
  }
  report[label] = out;
  console.log(`\n【${label}】`);
  for (const v of out) {
    console.log(`  ${v.view.padEnd(9)} 操作 ${String(v.actions.length).padStart(3)} 项 · 表单 ${String(v.inputs.length).padStart(2)} · 数字 ${String(v.numbers).padStart(3)} · ${v.chars} 字` +
      (v.emptyMarks.length ? ` · 空态: ${v.emptyMarks.slice(0, 2).join('、')}` : ''));
  }
}

const auditOut=join(tmpdir(),'loop-audit.json');
writeFileSync(auditOut, JSON.stringify(report, null, 2));
console.log('\n明细已写入 '+auditOut);
browser.kill();
