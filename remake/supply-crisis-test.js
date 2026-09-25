// 分物料供应危机（2026-09-25）
// 设计不变量：①危机系数只影响目标物料 ②quote 是唯一报价出口（所见即所扣）③预警先行
// ④危机不可被供应锁价豁免（结构性压力，同关税）⑤月结播报每节点只播一次 ⑥纯读
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(year, month) {
  const s = {version: 2, company: '危机测试', ceoName: 'x', year: year, month: month, months: (year - 1984) * 12 + month,
    cash: 10000000, rep: 40, staff: 3, ability: 60, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame])
    g.ensure(s);
  s.operations.products = [{id: 'P1', name: '测试硬件', type: 'hardware-pc', status: 'active', score: 70,
    invested: 50000, price: 2000, inventory: 0, sold: 0, revenue: 0, defects: 0, marketFit: 100,
    lifecycleHistory: [], salesHistory: [], startedYear: year}];
  return s;
}

// ── 1. 危机表覆盖 43 年，时点判定纯读 ──
{
  const s = fresh(1984, 1), snap = JSON.stringify(s);
  assert.ok(OperationsGame.supplyCrises.length >= 7, '危机表 ≥7 条');
  assert.equal(OperationsGame.supplyCrisisFactor(s, 'chip').priceFactor, 1, '1984 无危机');
  assert.equal(OperationsGame.supplyCrisisFactor(fresh(1988, 10), 'chip').priceFactor, 2.2, '1988-10 DRAM 危机 ×2.2');
  assert.equal(OperationsGame.supplyCrisisFactor(fresh(1990, 8), 'chip').priceFactor, 1, '1990-8 危机已结束');
  assert.equal(OperationsGame.supplyCrisisFactor(fresh(2021, 5), 'chip').priceFactor, 2, '2021 缺芯 ×2.0');
  assert.equal(JSON.stringify(s), snap, '系数查询必须纯读');
}

// ── 2. 分物料隔离：芯片危机不影响显示模组 ──
{
  const s = fresh(1988, 10);
  assert.equal(OperationsGame.supplyCrisisFactor(s, 'chip').priceFactor, 2.2);
  assert.equal(OperationsGame.supplyCrisisFactor(s, 'display').priceFactor, 1, '显示模组不受芯片危机影响');
  assert.equal(OperationsGame.supplyCrisisFactor(s, 'media').priceFactor, 1, '包装介质不受芯片危机影响');
}

// ── 3. quote 联动：报价 × 危机系数，交付延长，可靠性下降 ──
{
  const normal = fresh(1988, 3), crisis = fresh(1988, 10);
  const q1 = OperationsGame.quote(normal, 'chip', 'chuangke');
  const q2 = OperationsGame.quote(crisis, 'chip', 'chuangke');
  assert.ok(q2.price > q1.price * 2, '危机期芯片报价应显著上浮：' + q1.price + ' → ' + q2.price);
  assert.equal(q2.delivery, q1.delivery + 1, '危机期交付 +1 月');
  assert.equal(q2.reliability, q1.reliability - 15, '危机期可靠性 -15（异常率上升）');
  assert.ok(q2.crisis && q2.crisis.titles.length === 1, 'quote 应携带危机标记供 UI 展示');
  const d1 = OperationsGame.quote(normal, 'display', 'huaxing'), d2 = OperationsGame.quote(crisis, 'display', 'huaxing');
  assert.equal(d2.price, d1.price, '非目标物料报价不受影响');
}

// ── 4. ODM 代工联动：BOM 成本与交付都吃危机 ──
{
  const normal = fresh(1988, 3), crisis = fresh(1988, 10);
  const a = OperationsGame.odmQuote(normal, 'P1', 1000);
  const b = OperationsGame.odmQuote(crisis, 'P1', 1000);
  assert.ok(b.unit > a.unit * 1.4, '危机期 ODM 单价应显著上浮：' + a.unit + ' → ' + b.unit);
  assert.equal(b.delivery, a.delivery + 1, '危机期 ODM 交付 +1 月（BOM 最大延迟）');
}

// ── 5. 预警先行：生效前 warnMonths 有 warningSupplyCrisis ──
{
  const s = fresh(1988, 4);
  const warns = OperationsGame.warningSupplyCrisis(s, 'chip');
  assert.equal(warns.length, 1, '1988-4 应有 DRAM 危机预警');
  assert.equal(warns[0].id, 'dram-1988');
  assert.equal(OperationsGame.warningSupplyCrisis(fresh(1988, 2), 'chip').length, 0, '1988-2 预警窗口未开');
  assert.equal(OperationsGame.warningSupplyCrisis(fresh(1988, 7), 'chip').length, 0, '生效后预警关闭');
}

// ── 6. 月结播报三节点各只一次 ──
{
  const s = fresh(1988, 3);
  const seen = [];
  for (let m = 3; m <= 12; m++) {
    s.month = m;
    OperationsGame.settleMonth(s).forEach(n => { if (n.includes('供应')) seen.push(m + ':' + n.slice(0, 12)); });
  }
  assert.equal(seen.filter(x => x.includes('预警')).length, 1, '预警只播一次');
  assert.equal(seen.filter(x => x.includes('危机')).length, 1, '开始只播一次');
  // 推到结束后
  s.year = 1989; s.month = 9; // 1988-6 + 14 = 1989-8 结束
  const endNotices = OperationsGame.settleMonth(s).filter(n => n.includes('供应恢复'));
  assert.equal(endNotices.length, 1, '结束播报一次');
}

// ── 7. 供应锁价不豁免危机（结构性压力）──
{
  const crisis = fresh(1988, 10);
  crisis.operations.supplyLockMonths = 3; crisis.operations.supplyLockMultiplier = 1;
  crisis.progression.economy = crisis.progression.economy || {};
  const locked = OperationsGame.quote(crisis, 'chip', 'chuangke');
  assert.ok(locked.price > 800 * 2, '锁价只锁 CPI，危机系数仍生效：' + locked.price);
}

// ── 8. 2008 金融危机是利好方向（priceFactor<1）──
{
  assert.equal(OperationsGame.supplyCrisisFactor(fresh(2009, 1), 'media').priceFactor, 0.6, '2009 包装介质 ×0.6');
}

console.log('supply-crisis: OK · 分物料危机系数 + quote/ODM 联动 + 预警先行 + 三节点播报 + 锁价不豁免');
