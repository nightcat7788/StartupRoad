// 地产 P2 回归（2026-11-30 修复审查）
// estate-test.js 只加载 estate + company；本文件加载全部真实模块，覆盖月结路径上的四个缺陷。
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function mk(year, month, cash) {
  const s = {version: 2, company: '地产回归', ceoName: 'x', year, month, months: (year - 1984) * 12 + month, cash, rep: 40, staff: 2, ability: 60,
    current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame]) g.ensure(s);
  s.companyFinance.office.plan = 'owned';                 // 排除办公租金，隔离变量
  s.estate.regionArrears = 0; s.companyFinance.propertyArrears = 0;
  return s;
}

// ── ① distressQuote：非甩卖窗口的地块不得抛错 ──
// 旧实现 lotFateWindow 返回 null 时直接取 win.fate → TypeError；托管 distressBuy 的循环在 A-02 中断，后面的 C-01 永远轮不到。
{
  const s = mk(1999, 6, 50000000);
  for (const lot of s.estate.lots) assert.doesNotThrow(() => EstateGame.distressQuote(s, lot.id), 'distressQuote(' + lot.id + ') 不得抛错');
  SystemGame.setAutomation(s, 'distressBuy', true);
  const notices = [];
  assert.doesNotThrow(() => SystemGame.runAutomation(s, notices), 'distressBuy 托管不得因单个地块抛错而中断');
  assert.ok(notices.some(n => /接盘/.test(n)), '甩卖窗口内的地块应被接盘');
}

// ── ② 冠名违约金：付不起不得把现金打成负数 ──
// 旧实现直接 Cash.change(-penalty)：现金 1000 也照扣 3800 → 现金 -2800，同月后面的结算全被记成欠费。
{
  const s = mk(2000, 6, 1000), lot = s.estate.lots.find(l => l.id === 'D-03');
  lot.owner = 'player'; lot.floors = 1; lot.use = 'retail';
  lot.naming = {name: 'X', monthly: 3800, monthsLeft: 3, totalMonths: 12, earned: 0};
  EstateGame.settleMonth(s, []);
  assert.ok(s.cash >= 0, '现金不得为负（实际 ' + s.cash + '）');
  assert.equal(s.cash, 1000, '付不起罚金时不扣款');
  assert.equal(s.estate.namingArrears, 3800, '罚金记入 namingArrears');
  // 付得起：正常扣款
  const t = mk(2000, 6, 10000), lot2 = t.estate.lots.find(l => l.id === 'D-03');
  lot2.owner = 'player'; lot2.floors = 1; lot2.use = 'retail';
  lot2.naming = {name: 'X', monthly: 3800, monthsLeft: 3, totalMonths: 12, earned: 0};
  EstateGame.settleMonth(t, []);
  assert.equal(t.cash, 10000 - 3800, '付得起时照扣罚金'); assert.equal(t.estate.namingArrears, undefined);
}

// ── ③ 分部月结时序：同月收入到账后再判「付不付得起」（规则不变：付不起即关停、不留死账）──
// 旧实现 settleBranches 排在月结最前面、早于全部收入：现金 5000 < 月租 8000 → 分部被关，
// 而同月稍后到账的广告收入让结算后现金到 13900，15–22 万设立费白白沉没。
{
  const branch = s => { s.estate.branches = [{id: 'BR-1', region: 'university', regionName: '高校区', kind: 'sales', kindName: '销售分部', pending: 0, rent: 8000, opened: '1995年1月'}]; };
  // 同月有广告收入 8900：分部应保留，现金 = 5000 + 8900 − 8000
  const s = mk(1995, 6, 5000); branch(s);
  const lot = s.estate.lots.find(l => l.id === 'A-01');
  lot.owner = 'player'; lot.floors = 3; lot.ads = [{name: '广告', monthly: 8900, maintenance: 0, monthsLeft: 6, totalMonths: 12, earned: 0}];
  EstateGame.settleMonth(s, []);
  assert.equal(s.estate.branches.length, 1, '同月收入足以付租时不得关停分部（旧实现在收入到账前就关了）');
  assert.equal(s.cash, 5900, '现金应 = 5000 + 8900 − 8000');
  // 真的付不起（无其它收入）：原规则保留，关停、不留死账
  const t = mk(1995, 6, 5000); branch(t);
  EstateGame.settleMonth(t, []);
  assert.equal(t.estate.branches.length, 0, '付不起月租仍按原规则关停');
}
// ── ④ 租入物业流水：金额用当年实际押金，不用定义表里的名义值 ──
// 旧实现 实付 2,959,000、流水却记 -500,000（1984 名义值）。
{
  const s = mk(2024, 6, 5000000);
  const deposit = EstateGame.leaseDeposit('office', 2024), before = s.cash;
  assert.ok(EstateGame.rentProperty(s, 'office').ok);
  assert.equal(before - s.cash, deposit, '实付 = 当年押金');
  const row = s.estate.leaseHistory[0];
  assert.equal(row.amount, -deposit, '流水金额应等于实付（旧实现记名义值 -500000）');
}

console.log('PASS 地产 P2：distressQuote 空窗口不抛错 · 冠名罚金现金校验 · 分部月结时序(收入后判定) · 租入流水用实际押金');
