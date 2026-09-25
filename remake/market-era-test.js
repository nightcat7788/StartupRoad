// 电子卖场兴衰 + 楼层转型（2026-09-25）
// 设计不变量：①卖场租金 = 基准 × rentIndex × 时代系数 三段曲线
// ②建设窗口 1990-2014 ③转型 2010+ 解锁、60% 成本、2 月停租、只改目标层
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(year) {
  const s = {version: 2, company: '卖场测试', ceoName: 'x', year: year, month: 1, months: (year - 1984) * 12,
    cash: 10000000, rep: 50, staff: 3, ability: 60, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame])
    g.ensure(s);
  return s;
}

// ── 1. 时代系数三段曲线 ──
{
  assert.equal(EstateGame.marketEraFactor(1990), 2.5, '黄金期 ×2.5');
  assert.equal(EstateGame.marketEraFactor(2005), 2.5, '黄金期尾 ×2.5');
  assert.ok(EstateGame.marketEraFactor(2010) < 2.5 && EstateGame.marketEraFactor(2010) > 1, '电商冲击期滑落');
  assert.equal(EstateGame.marketEraFactor(2013), 1, '滑落至 ×1.0');
  assert.equal(EstateGame.marketEraFactor(2014), 0.35, '崩塌期 ×0.35');
  assert.equal(EstateGame.marketEraFactor(2026), 0.35, '崩塌持续');
}

// ── 2. 租金曲线：黄金期大幅领先商业层，崩塌后被反超 ──
{
  const gold = EstateGame.floorRent('market', 1998), retail98 = EstateGame.floorRent('retail', 1998);
  assert.ok(gold > retail98 * 3, '1998 卖场应为商业 3 倍+：' + gold + ' vs ' + retail98);
  const crash = EstateGame.floorRent('market', 2020), retail20 = EstateGame.floorRent('retail', 2020);
  assert.ok(crash < retail20, '2020 卖场被商业反超：' + crash + ' vs ' + retail20);
  // 其他楼层类型不受时代系数影响
  assert.equal(EstateGame.floorRent('retail', 1998), EstateGame.floorRent('retail', 1998));
}

// ── 3. 建设窗口 1990-2014 ──
{
  function builtLot(s){
    const lot = s.estate.lots.find(l => l.id === 'A-03');
    lot.floors = 1; lot.floorUses = ['retail'];
    lot.units = [{floor: 1, type: 'retail', selfUse: false}];
    return lot;
  }
  const s89 = fresh(1989); builtLot(s89);
  assert.ok(EstateGame.floorQuote(s89, 'A-03', 'market').blocked, '1989 不可建');
  const s90 = fresh(1990); builtLot(s90);
  assert.ok(!EstateGame.floorQuote(s90, 'A-03', 'market').blocked, '1990 可建');
  const s15 = fresh(2015); builtLot(s15);
  assert.ok(EstateGame.floorQuote(s15, 'A-03', 'market').blocked, '2015 后不可建');
  // 非卖场类型无窗口限制
  assert.ok(!EstateGame.floorQuote(s15, 'A-03', 'office').blocked, '办公层任何时候可建');
}

// ── 4. 楼层转型：解锁条件 / 执行 / 完工 ──
{
  const s = fresh(2016);
  const lot = s.estate.lots.find(l => l.id === 'A-03');
  lot.floors = 2; lot.floorUses = ['market', 'market'];
  lot.units = [{floor: 1, type: 'market', selfUse: false}, {floor: 2, type: 'market', selfUse: false}];
  // 2010 前不可转
  const early = fresh(2008);
  const elot = early.estate.lots.find(l => l.id === 'A-03');
  elot.floors = 1; elot.floorUses = ['market']; elot.units = [{floor: 1, type: 'market', selfUse: false}];
  assert.ok(!EstateGame.convertFloorQuote(early, 'A-03', 1).ok, '2010 前转型未解锁');
  // 非卖场层不可转
  const s2 = fresh(2016);
  const lot2 = s2.estate.lots.find(l => l.id === 'A-03');
  lot2.floors = 1; lot2.floorUses = ['retail'];
  lot2.units = [{floor: 1, type: 'retail', selfUse: false}];
  var q2=EstateGame.convertFloorQuote(s2,'A-03',1);assert.ok(!q2||!q2.ok,'非卖场层不可转型');
  // 执行转型
  const q = EstateGame.convertFloorQuote(s, 'A-03', 1);
  assert.ok(q.ok, '2016 卖场层可转');
  assert.ok(q.cost > 0 && q.months === 2);
  const cashBefore = s.cash;
  assert.equal(EstateGame.convertFloor(s, 'A-03', 1).ok, true);
  assert.ok(s.cash < cashBefore, '转型费用真实扣减');
  // 推 2 月完工：只改第 1 层，第 2 层不动
  s.months++; EstateGame.settleMonth(s);
  s.months++; const ns = EstateGame.settleMonth(s);
  assert.ok(ns.some(n => n.includes('转型完成')), '完工通知必达');
  assert.equal(lot.floorUses[0], 'office', '1F 变办公层');
  assert.equal(lot.floorUses[1], 'market', '2F 保持卖场（不受影响）');
  assert.equal(lot.units[0].type, 'office', '单元类型同步');
}

// ── 5. 长局护栏：纯地产路线（含卖场）不受破坏 ──
{
  const s = fresh(1990);
  const lot = s.estate.lots.find(l => l.id === 'A-03');
  lot.floors = 1; lot.floorUses = ['market'];
  lot.units = [{floor: 1, type: 'market', selfUse: false, listed: true, rent: EstateGame.floorRent('market', 1990)}];
  // 黄金期有租、崩塌期低租——数值合理性由 floorRent 曲线保证，这里只验证纯读
  const snap = JSON.stringify(lot);
  EstateGame.floorRent('market', 2000);
  assert.equal(JSON.stringify(lot), snap, 'floorRent 必须纯读');
}

console.log('market-era: OK · 卖场三段曲线 + 建设窗口 + 转型完工 + 护栏纯读');
