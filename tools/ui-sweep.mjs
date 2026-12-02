// 发布前 UI 巡检：在 headless Chrome 里真的把每个模块、每个子视图都点一遍。
//
// 为什么需要它：单模块 Node 测试覆盖不到“某个页面在开局空数据下渲染崩溃”，
// browser-test 也只遍历它自己断言过的一批页面。这是二者之间的盲区。
//
// 检查项：页面级 JS 异常 / 渲染是否为空 / 横向溢出 / 是否有未渲染的 `undefined`/`NaN` 文案。
//
// 用法：node tools/ui-sweep.mjs
import {mkdtempSync, readFileSync, writeFileSync} from 'node:fs';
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

const profile = mkdtempSync(join(tmpdir(), 'zgc-sweep-'));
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
  if (m.id) {
    const p = pending.get(m.id);
    if (p) { pending.delete(m.id); m.error ? p.reject(Error(m.error.message)) : p.resolve(m.result); }
  } else if (m.method === 'Runtime.exceptionThrown') {
    pageErrors.push((m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text || '').split('\n')[0]);
  } else if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error') {
    // 2026-11-30：玩家可点的动作全部经 runAction 包装，异常被捕获后走 operationFailure → console.error，
    // 不会触发 Runtime.exceptionThrown。不收集 console.error 的话，巡检对所有「按钮点击后崩溃」天然是盲的。
    pageErrors.push('console.error: ' + (m.params.args || []).map(a => a.value || a.description || '').join(' ').split('\n')[0].slice(0, 160));
  }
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
await wait(1200);

const problems = [];
// 渲染健康度：内容长度 / 横向溢出 / 文案里是否漏出 undefined、NaN、[object Object]
async function health() {
  const raw = await evaluate(`(()=>{
    const main=document.getElementById('workspace')||document.body;
    const text=(main.innerText||'').trim();
    return JSON.stringify({
      len:text.length,
      overflow:document.documentElement.scrollWidth>innerWidth+1,
      badToken:/undefined|NaN|\\[object Object\\]/.test(text),
      badSample:(text.match(/.{0,20}(undefined|NaN|\\[object Object\\]).{0,20}/)||[''])[0].trim()
    });
  })()`);
  return JSON.parse(raw);
}
// 开局：用真实可玩状态巡检（空公司数据最容易暴露渲染崩溃）
await evaluate(`(()=>{document.getElementById('company-input').value='巡检科技';document.getElementById('ceo-input').value='林远';document.getElementById('new-game').click();return 1})()`);
await wait(600);

const MODULES = [['home', '经营'], ['operations', '经营室'], ['market', '市场'], ['company', '公司'], ['talent', '人才'], ['report', '报表']];

async function sweep(width, label) {
  await send('Emulation.setDeviceMetricsOverride', {width, height: 900, deviceScaleFactor: 1, mobile: width < 500});
  await wait(250);
  console.log(`\n[${label} · ${width}px]`);
  for (const [page, pageLabel] of MODULES) {
    // 主导航必须真的切换过去——不校验的话，脚本会一直停在同一个模块上“全部通过”，
    // 这正是 headless 巡检最容易出现的静默假通过。
    // 2026-11-30 修复审查 P1-C3：主导航点击期间抛出的异常此前不计入 problems，只打印——
    // 人才页渲染函数开头 throw 时仍报 UI SWEEP PASS，后面巡检的其实是上一个模块的 5 个 tab（画面没换）。
    const errsBeforeNav = pageErrors.length;
    const navOk = await evaluate(`(()=>{
      const btn=document.querySelector('#primary-nav button[data-page="${page}"]');
      if(!btn)return JSON.stringify({ok:false,why:'主导航缺少 '+page});
      btn.click();
      return JSON.stringify({ok:true});
    })()`);
    const nav = JSON.parse(navOk);
    if (!nav.ok) { problems.push(`${label} ${pageLabel}: ${nav.why}`); continue; }
    await wait(150);
    const navErrs = pageErrors.slice(errsBeforeNav);
    if (navErrs.length) {
      problems.push(`${label} ${pageLabel}(${page}): 主导航切换时页面抛异常 ${navErrs[0].slice(0, 110)}`);
      console.log(`  ✗ ${pageLabel.padEnd(4)} 主导航切换抛异常：${navErrs[0].slice(0, 100)}`);
      continue;
    }
    const activePage = await evaluate(`(document.querySelector('#primary-nav button.active')||{dataset:{}}).dataset.page||null`);
    if (activePage !== page) {
      problems.push(`${label} ${pageLabel}(${page}): 主导航切换未生效，当前仍停在 ${activePage}（巡检结果不可信）`);
      console.log(`  ✗ ${pageLabel.padEnd(4)} 主导航未切换到 ${page}，实际停在 ${activePage}`);
      continue;
    }
    // 切换必须真的换了内容：只看 button.active 不够——render() 在抛异常前就已改了 class。
    // 画面若停在上一模块，下面的子视图巡检会把别人的 tab 当成自己的。
    const wsLen = await evaluate(`((document.getElementById('workspace')||{}).innerHTML||'').length`);
    if (wsLen < 200) {
      problems.push(`${label} ${pageLabel}(${page}): 切换后工作区几乎为空（${wsLen} 字符），页面可能渲染失败`);
      console.log(`  ✗ ${pageLabel.padEnd(4)} 切换后工作区为空`);
      continue;
    }
    // 读该模块的子视图 tab：从 onclick 里取实参，比硬编码视图名更抗重构
    const rawSubs = await evaluate(`(()=>{
      return JSON.stringify([...document.querySelectorAll('.module-tabs button')].map(b=>{
        const m=(b.getAttribute('onclick')||'').match(/\\(([^)]*)\\)/);
        return {label:b.textContent.trim(),call:b.getAttribute('onclick')||'',args:m?m[1]:''};
      }));
    })()`);
    const subs = JSON.parse(rawSubs);
    if (!subs.length) {
      const h = await health();
      const tags = [];
      if (h.len < 40) tags.push(`渲染过短(${h.len}字符)`);
      if (h.overflow) tags.push('横向溢出');
      if (h.badToken) tags.push('文案含 undefined/NaN');
      console.log(`  ${tags.length ? '✗' : '✓'} ${pageLabel.padEnd(4)} (无子视图)    内容${String(h.len).padStart(6)}字 ${tags.join(' | ')}`);
      if (tags.length) problems.push(`${label} ${pageLabel}: ${tags.join(' | ')}`);
      continue;
    }
    let idx = 0;
    for (const t of subs) {
      idx++;
      const before = pageErrors.length;
      let switched = true;
      await evaluate(`(()=>{const b=[...document.querySelectorAll('.module-tabs button')][${idx - 1}];if(!b)throw Error('子 tab 消失');b.click();return 1})()`)
        .catch(e => { switched = false; problems.push(`${label} ${pageLabel}/${t.label}: 点击抛错 ${e.message.split('\n')[0]}`); });
      await wait(110);
      const h = await health();
      const activeSub = await evaluate(`(document.querySelector('.module-tabs button.active')||{}).textContent||''`);
      const newErrs = pageErrors.slice(before);
      const tags = [];
      if (newErrs.length) tags.push('JS异常:' + newErrs[0].slice(0, 90));
      if (!switched) tags.push('点击失败');
      if (h.len < 40) tags.push(`渲染过短(${h.len}字符)`);
      if (h.overflow) tags.push('横向溢出');
      if (h.badToken) tags.push(`文案异常「${h.badSample.slice(0, 30)}」`);
      const mark = tags.length ? '✗' : '✓';
      console.log(`  ${mark} ${pageLabel.padEnd(4)} ${String(t.label).padEnd(9)} 内容${String(h.len).padStart(6)}字 ${tags.join(' | ')}`);
      if (tags.length) problems.push(`${label} ${pageLabel}/${t.label}: ${tags.join(' | ')}`);
    }
  }
}

try {
  await sweep(1280, '开局');
  await sweep(390, '开局');

  // 中局巡检：推进若干个月，让库存/订单/产品/员工/门店/贷款这些子树真的长出数据。
  // 很多渲染崩溃只在“有数据”时出现（空数组走的是另一条分支），开局空状态巡检覆盖不到。
  // 注意：不要靠点 #next-month 自己拼月结流程——月结弹窗里第一个按钮未必是“确认”，
  // 很容易把“返回继续经营”当成推进，60 次点击后游戏纹丝不动而巡检照样全绿。
  // 游戏自带 runMonths(n) 做连续推进（含停机检测与存档），直接用它。
  console.log('\n>>> 推进到中局状态');
  await send('Emulation.setDeviceMetricsOverride', {width: 1280, height: 900, deviceScaleFactor: 1, mobile: false});
  await wait(200);
  // 纯空转基线在第 75 个月会资金耗尽破产（见 long-run-balance-test）；推进 48 个月（4 年进入 1988 中局）
  // 既可让年代/报表/年度评选充分长出历史记录，又保留充足现金供下方真实业务 API 造出员工与三轨在售产品。
  const TARGET_MONTHS = 48;
  const advanced = await evaluate(`(async()=>{
    const sleep=ms=>new Promise(r=>setTimeout(r,ms));
    const start=GameRemake.state().months;
    let batches=0;
    for(let i=0;i<40;i++){
      if(GameRemake.state().months-start>=${TARGET_MONTHS})break;
      if(!GameRemake.runMonths(6))break;
      batches++;
      await sleep(40);
      let guard=0;const mask=document.getElementById('dialog-mask');
      while(mask&&!mask.hidden&&guard++<8){document.getElementById('dialog-close').click();await sleep(25)}
    }
    const s=GameRemake.state();
    return JSON.stringify({start:start,months:s.months-start,batches:batches,year:s.year,month:s.month,
      cash:s.cash,staff:s.staff,products:(s.operations.products||[]).length,
      orders:(s.market.orders||[]).length,ended:!!s.progression.ended});
  })()`);
  // 纯挂机会让公司一直空转（不招人、不研发），各页面走的仍是空数据分支。
  // 用真实业务 API 补出“有数据的公司”：员工 / 三轨在售产品 / 在产批次 / 应收账款 / 专利。
  const seeded = await evaluate(`(()=>{
    const s=GameRemake.state();const log=[];
    const tryIt=(label,fn)=>{try{const r=fn();log.push(label+(r&&r.ok===false?':'+r.message:'ok'))}catch(e){log.push(label+'ERR:'+e.message)}};
    for(const dept of ['研发部','销售部','生产部'])tryIt('hire-'+dept,()=>TalentGame.hireOrdinary(s,dept));
    for(const [type,name] of [['software','巡检软件'],['hardware','巡检硬件'],['game','巡检游戏']]){
      tryIt('product-'+type,()=>{
        const st=OperationsGame.startProduct(s,name,type,{});
        if(!st.ok)return st;
        s.operations.project.status='ready';s.operations.project.scopeBudgetRemaining=0;
        return OperationsGame.release(s,'quiet');
      });
    }
    const first=(s.operations.products||[])[0];
    if(first)tryIt('production',()=>OperationsGame.queueProduction(s,first.id,30));
    tryIt('receivable',()=>{CompanyGame.addReceivable(s,{sourceId:'SWEEP',customer:'巡检客户',amount:120000,dueMonths:2,reliability:80});return {ok:true}});
    tryIt('patent',()=>MarketGame.applyPatent(s));
    // render() 未导出，用一次视图切换触发重绘
    GameRemake.setOperationsView('console');
    return JSON.stringify({log:log,staff:s.staff,products:(s.operations.products||[]).length,
      receivables:(s.companyFinance.receivables||[]).length,cash:Math.round(s.cash)});
  })()`);
  const seed = JSON.parse(seeded);
  console.log(`    造数据: 员工 ${seed.staff} · 在售产品 ${seed.products} · 应收 ${seed.receivables} · 现金 ${seed.cash.toLocaleString()}`);
  const seedErrors = seed.log.filter(l => l.includes('ERR:') || l.includes('ok:false') || l.endsWith(':'));
  if (seedErrors.length) console.log('    造数据部分步骤未成：' + seedErrors.slice(0, 3).join(' / '));
  if (seed.products < 2) {
    problems.push(`造数据失败（在售产品 ${seed.products}），中局巡检覆盖不到有数据的页面`);
  }
  await sweep(1280, '中局');
  await sweep(390, '中局');
} catch (e) {
  problems.push('巡检过程异常: ' + e.message.split('\n')[0]);
}

if (pageErrors.length) {
  console.log('\n页面级 JS 异常汇总:');
  for (const e of [...new Set(pageErrors)].slice(0, 10)) console.log('  ! ' + e);
}

browser.kill();
cleanupProfile(profile);   // 2026-12-01：此前从不删 profile
console.log('\n' + '='.repeat(56));
if (problems.length) {
  console.error(`UI SWEEP FAIL (${problems.length})`);
  for (const p of problems) console.error('  ✗ ' + p);
  process.exit(1);
}
console.log('UI SWEEP PASS · 6 模块全子视图在桌面/手机双端渲染正常，无异常 / 无溢出 / 无 undefined 文案');
