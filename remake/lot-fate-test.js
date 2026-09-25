// 园区业主命运甩卖（2026-09-26）
// 设计不变量：①窗口时点判定纯读 ②甩卖折价真实省于常规收购 ③接盘转移产权
// ④窗口关闭物业运营方接手 ⑤玩家已接盘则关闭事件不触发 ⑥哨兵幂等
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(year, month) {
  const s = {version: 2, company: '甩卖测试', ceoName: 'x', year: year, month: month, months: (year - 1984) * 12 + month,
    cash: 8000000, rep: 50, staff: 3, ability: 60, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    g.ensure(s);
  return s;
}

// ── 1. 窗口判定：甩卖期/前期/后期 ──
{
  const inWindow = fresh(1999, 6);
  assert.ok(EstateGame.lotFateWindow(inWindow, 'A-01'), '1999-6 四通甩卖窗口内');
  const before = fresh(1999, 2);
  assert.equal(EstateGame.lotFateWindow(before, 'A-01'), null, '1999-2 窗口未开');
  const after = fresh(2000, 3);
  assert.equal(EstateGame.lotFateWindow(after, 'A-01'), null, '2000-3 窗口已关');
  // 希望电脑窗口
  assert.ok(EstateGame.lotFateWindow(fresh(2003, 9), 'C-01'), '2003-9 希望甩卖窗口');
  // 无命运的地块
  assert.equal(EstateGame.lotFateWindow(fresh(1999, 6), 'B-02'), null, '方正无命运甩卖');
}

// ── 2. 甩卖价：折价 + 省去溢价 ──
{
  const s = fresh(1999, 6);
  const q = EstateGame.distressQuote(s, 'A-01');
  assert.ok(q && q.ok, '窗口内有甩卖报价');
  const regular = EstateGame.acquisitionQuote(s, 'A-01');
  assert.ok(q.price < regular.market, '甩卖价低于市场估值');
  assert.ok(q.saved > regular.market * .3, '相比常规收购（估值×1.1）至少省 30%+');
  assert.ok(q.monthsLeft > 0 && q.monthsLeft <= 6);
  // 纯读
  const snap = JSON.stringify(s);
  EstateGame.distressQuote(s, 'A-01');
  assert.equal(JSON.stringify(s), snap, '报价纯读');
}

// ── 3. 接盘：产权转移 + 现金扣减 ──
{
  const s = fresh(1999, 6);
  const q = EstateGame.distressQuote(s, 'A-01');
  const cash0 = s.cash;
  const r = EstateGame.buyDistressedLot(s, 'A-01');
  assert.equal(r.ok, true);
  const lot = s.estate.lots.find(l => l.id === 'A-01');
  assert.equal(lot.owner, 'player', '产权转移');
  assert.equal(cash0 - s.cash, q.price, '按甩卖价真实扣款');
  // 已接盘后窗口报价消失
  assert.equal(EstateGame.distressQuote(s, 'A-01'), null, '接盘后无甩卖报价');
}

// ── 4. 窗口关闭：物业运营方接手 ──
{
  const s = fresh(2000, 3);
  s.settlingMonth = true;
  const ns = EstateGame.settleMonth(s);
  delete s.settlingMonth;
  assert.ok(ns.some(n => n.includes('甩卖结束')), '关闭通知必达');
  assert.equal(s.estate.lots.find(l => l.id === 'A-01').ownerName, '园区物业运营方', '运营方接手');
}

// ── 5. 玩家已接盘时关闭事件不触发 ──
{
  const s = fresh(1999, 8);
  EstateGame.buyDistressedLot(s, 'A-01');
  s.year = 2000; s.month = 3; s.months = 195;
  s.settlingMonth = true;
  const ns = EstateGame.settleMonth(s);
  delete s.settlingMonth;
  assert.ok(!ns.some(n => n.includes('甩卖结束')), '玩家接盘后无关闭事件');
  assert.equal(s.estate.lots.find(l => l.id === 'A-01').owner, 'player', '产权保持');
}

// ── 6. 开窗通知 + 幂等 ──
{
  const s = fresh(1999, 4);
  s.settlingMonth = true;
  const n1 = EstateGame.settleMonth(s);
  delete s.settlingMonth;
  assert.ok(n1.some(n => n.includes('物业甩卖')), '开窗通知');
  s.month = 5; s.months++;
  s.settlingMonth = true;
  const n2 = EstateGame.settleMonth(s);
  delete s.settlingMonth;
  assert.equal(n2.filter(n => n.includes('物业甩卖')).length, 0, '同窗只播一次');
}

// ── 7. 联想扩楼事件（封顶走翻新分支）──
{
  const s = fresh(2004, 6);
  const floors0 = s.estate.lots.find(l => l.id === 'A-02').floors;
  s.settlingMonth = true;
  const ns = EstateGame.settleMonth(s);
  delete s.settlingMonth;
  const lot = s.estate.lots.find(l => l.id === 'A-02');
  assert.ok(ns.some(n => n.includes('园区动态')), '扩楼/翻新通知必达');
  assert.ok(lot.floors > floors0 || lot.yieldBonus > 0, '要么加层要么翻新增益');
}

console.log('lot-fate: OK · 甩卖窗口 + 折价接盘 + 运营方兜底 + 接盘豁免 + 幂等 + 扩楼事件');
