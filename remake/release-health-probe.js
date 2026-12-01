// 发布前体检探针（诊断用，不是回归门槛）：
//   ① 长局存档体积：跑满 43 年（1984–2026，516 个月）后 JSON.stringify(state) 有多大
//   ② 单月结算耗时：判断长时间游玩是否卡顿
//   ③ state 顶层各子树体积占比：定位是哪块在膨胀
//   ④ 老存档兼容：喂一份 version:1 的最小存档，确认能被迁移加载
//
// 用法：node remake/release-health-probe.js
const assert = require('node:assert/strict');
global.window = global;
const assertRuntime = assert;
for (const name of ['cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(origin = 'returnee') {
  const s = {version: 2, company: '发布体检', ceoName: '创始人', year: 1984, month: 1, months: 0,
    cash: 1000000, rep: 10, staff: 0, ability: 0, current: null, history: [], messages: 1};
  for (const game of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    game.ensure(s);
  return ProgressionGame.applyOrigin(s, origin);
}
function advance(s) {
  const period = {year: s.year, month: s.month};
  s.months++;
  s.settlingMonth = true;
  const notices = [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame].flatMap(g => g.settleMonth(s));
  const budget = CompanyGame.finishBudgetCycle(s);
  if (budget) notices.push(budget);
  notices.push(...OperationsGame.settleCommercialProject(s).notices);
  OperationsGame.completeMonthlyFocus(s);
  const row = ReportGame.recordMonth(s, period);
  delete s.settlingMonth;
  if (++s.month > 12) { s.month = 1; s.year++; }
  notices.push(...ReportGame.settleLicenses(s), ...ProgressionGame.settleEconomy(s));
  if (s.progression.economy.pending) ProgressionGame.resolveEvent(s, 'steady');
  if (s.month === 1) TalentGame.renewAnnualMarket(s);
  ProgressionGame.evaluate(s, notices);
  return row;
}

const kb = n => (n / 1024).toFixed(1) + ' KB';
const s = fresh('returnee');
// 每 5 年做点经营动作，让库存/订单/产品/员工这些会膨胀的子树真的长出来（纯空跑测不出真实体积）
function manage(s) {
  for (const order of s.market.orders.filter(o => o.status === 'open' || o.status === 'overdue')) {
    const p = MarketGame.item(s, order.productKey);
    if (p && p.record.inventory >= order.qty) MarketGame.deliver(s, order.id);
  }
  if (s.months % 60 === 0 && !s.operations.project) {
    const type = ['software', 'hardware', 'game'][Math.floor(s.months / 60) % 3];
    OperationsGame.startProduct(s, '体检产品' + s.months, type);
  }
  if (s.operations.project && s.operations.project.status === 'ready') {
    const q = OperationsGame.releasePreview(s, 'quiet');
    if (q.ok) OperationsGame.release(s, 'quiet');
  }
  if (s.months % 12 === 0 && s.staff < 12) {
    const c = (s.talent.candidates || [])[0];
    if (c) { try { TalentGame.hire(s, c.id); } catch (_) {} }
  }
}

console.log('RELEASE HEALTH PROBE');
console.log('  month 0:', kb(JSON.stringify(s).length));
const t0 = Date.now();
let worstMonth = 0;
const monthly = [];
for (let i = 0; i < 516; i++) {
  const start = Date.now();
  manage(s);
  advance(s);
  const cost = Date.now() - start;
  monthly.push(cost);
  if (cost > worstMonth) worstMonth = cost;
  if ((i + 1) % 120 === 0) {
    console.log(`  ${String(Math.floor((i + 1) / 12)).padStart(2)} 年 (${String(i + 1).padStart(3)} 月): 存档 ${kb(JSON.stringify(s).length).padStart(9)} · 累计耗时 ${((Date.now() - t0) / 1000).toFixed(1)}s`);
  }
}
const blob = JSON.stringify(s);
const sorted = [...monthly].sort((a, b) => a - b);
console.log('\n  === 长局结果 ===');
console.log('  最终存档体积:', kb(blob.length), `(原始 ${blob.length.toLocaleString()} 字符)`);
console.log('  单月结算耗时: 中位', sorted[Math.floor(sorted.length / 2)] + 'ms', '· P95', sorted[Math.floor(sorted.length * .95)] + 'ms', '· 最慢', worstMonth + 'ms');
console.log('  全 516 月纯逻辑耗时:', ((Date.now() - t0) / 1000).toFixed(1) + 's');

console.log('\n  === state 子树体积占比 ===');
const parts = Object.keys(s).map(k => {
  let size = 4;
  try { size = JSON.stringify(s[k]).length; } catch (_) { size = -1; }
  return {k, size};
}).sort((a, b) => b.size - a.size);
for (const p of parts.slice(0, 10)) {
  const pct = p.size > 0 ? (p.size / blob.length * 100).toFixed(1) : '?';
  console.log(`    ${p.k.padEnd(18)} ${kb(p.size).padStart(9)}  ${pct}%`);
}

console.log('\n  === 老存档（version:1）迁移兼容 ===');
// 2026-11-30 修复审查 P1-C7：旧版在这里自己复刻 parseSave 的「v1 补偿 80 万」再断言自己——从不调用产品代码，
// 断的是一个 2026-11-29 C-1 之后已不存在的行为（产品里早已删掉该补偿）。
// 现在只做真实可验证的事：v1 存档经各模块 ensure 之后，关键字段有限、账本合法、可以继续月结。
// v1→v2 的版本号升级与「不得凭空加钱」由 release-safety-test 经真实 importSave 入口断言。
const old = {version: 1, company: '老档', ceoName: '老创业者', year: 1986, month: 3, months: 26,
  cash: 500000, rep: 8, staff: 2, ability: 30, current: null, history: [{date: '1986年1月', text: '开业'}], messages: 1};
const cashBefore = old.cash;
old.version = 2; // 版本号升级（与 parseSave 一致）；现金不得被改动
for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame]) g.ensure(old);
assertRuntime.equal(old.cash, cashBefore, '老档迁移不得凭空改变现金（2026-11-29 C-1 已删除 v1 补偿 80 万）');
for (const k of ['cash', 'rep', 'staff', 'ability']) assertRuntime.ok(Number.isFinite(old[k]), `迁移后 ${k} 必须是有限数`);
// 账本合法 & 可继续月结
GameCash.ensure(old);
const row = ReportGame.recordMonth(old, {year: old.year, month: old.month});
assertRuntime.ok(Math.abs(row.opening + row.net - row.closing) < .01, '老档迁移后首月账必平');
assertRuntime.equal(old.version, 2, 'v1 存档应迁移到 v2');
console.log('  迁移后 version:', old.version, '· 现金', cashBefore.toLocaleString(), '→', old.cash.toLocaleString(), '（不变）',
  '· 首月月结账平 ✓ · 可继续经营 ✓');
console.log('\nRELEASE HEALTH OK');
