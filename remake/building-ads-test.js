// 楼宇广告招商（2026-09-26）
// 设计不变量：①广告商按年代轮换 ②满租楼广告溢价 15% ③冠名需 5 层满租
// ④退租违约终止+罚金 ⑤冠名月费=全楼租金 20% ⑥adQuote 纯读
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(year) {
  const s = {version: 2, company: '广告测试', ceoName: 'x', year: year, month: 1, months: (year - 1984) * 12,
    cash: 50000000, rep: 50, staff: 3, ability: 60, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    g.ensure(s);
  return s;
}
function mkLot(s, floors) {
  const lot = s.estate.lots.find(l => l.id === 'A-03');
  lot.floors = floors || 2;
  lot.floorUses = Array.from({length: lot.floors}, () => 'retail');
  lot.units = Array.from({length: lot.floors}, (_, i) => ({floor: i + 1, type: 'retail', selfUse: false}));
  return lot;
}

// ── 1. 年代轮换：每年代 4-5 家、跨年代不重复 ──
{
  const eras = EstateGame.adOfferEras;
  assert.equal(eras.length, 5, '五个年代段');
  const allIds = new Set();
  eras.forEach(e => {
    assert.ok(e.list.length >= 4, e.from + ' 年代至少 4 家');
    assert.ok(e.list.length <= 5);
    e.list.forEach(o => assert.ok(!allIds.has(o.id), 'id 不跨年代重复'));
    e.list.forEach(o => allIds.add(o.id));
  });
  assert.ok(EstateGame.adOfferList(1985).some(o => o.id === 'huabei'), '1985 华北电子');
  assert.ok(EstateGame.adOfferList(1996).some(o => o.id === 'cctv-bid'), '1996 央视标王');
  assert.ok(EstateGame.adOfferList(2005).some(o => o.id === 'dotcom-tower'), '2005 门户楼宇广告');
  assert.ok(EstateGame.adOfferList(2023).some(o => o.id === 'nevcampaign'), '2023 新能源');
}

// ── 2. 满租溢价：带租户的楼 +15% ──
{
  const s = fresh(2005);
  const lot = mkLot(s, 2);
  const empty = EstateGame.adQuote(s, 'dotcom-tower', lot);
  lot.units[0].tenant = {name: '租户', rent: 5000, monthsLeft: 12};
  const tenanted = EstateGame.adQuote(s, 'dotcom-tower', lot);
  assert.ok(tenanted.monthly > empty.monthly, '满租溢价：' + empty.monthly + ' → ' + tenanted.monthly);
  assert.ok(Math.abs(tenanted.monthly - empty.monthly * 1.15) <= 100, '溢价 15%（含百位取整容差）');
}

// ── 3. adQuote 纯读 ──
{
  const s = fresh(2005);
  const lot = mkLot(s);
  const snap = JSON.stringify(s);
  EstateGame.adQuote(s, 'dotcom-tower', lot);
  assert.equal(JSON.stringify(s), snap, '广告报价纯读');
}

// ── 4. leaseAd 用年代表（新 id 可签）──
{
  const s = fresh(1996);
  const lot = mkLot(s);
  const r = EstateGame.leaseAd(s, 'A-03', 'cctv-bid');
  assert.ok(r.ok, '年代广告可签约: ' + (r.message || ''));
  assert.equal(lot.ads.length, 1);
  assert.ok(lot.ads[0].name.includes('央视'), '签的是当年代广告商');
}

// ── 5. 冠名：门槛 / 签约 / 月结 / 违约 ──
{
  const s = fresh(2005);
  const lot = mkLot(s, 5);
  // 门槛
  assert.ok(!EstateGame.namingQuote(s, 'A-03', '星辰').ok, '未满租不可冠名');
  lot.units.forEach(u => u.tenant = {name: '租户' + u.floor, rent: 8000, monthsLeft: 12, noAutoRenew: true, noClose: true});
  const q = EstateGame.namingQuote(s, 'A-03', '星辰');
  assert.ok(q.ok, '满租可冠名');
  assert.equal(q.monthly, 8000, '月费 = 全楼租金 40000 × 20%');
  // signNaming 执行器已删（2026-09-29：UI 无冠名入口，功能对玩家不可达，整线留 settleNaming 兜底旧档）。
  // 这里直接按执行器原本的写入结构落 lot.naming，后续月结/违约断言不变。
  lot.naming = {brand: '星辰', monthly: q.monthly, signed: s.year + '年' + s.month + '月'};
  lot.displayName = '星辰' + lot.name;
  assert.equal(lot.displayName, '星辰A-03 空地', '楼名带品牌前缀');
  // 月结收钱
  const cash0 = s.cash;
  s.months++; s.settlingMonth = true;
  EstateGame.settleMonth(s);
  delete s.settlingMonth;
  assert.ok(s.cash > cash0, '冠名月费入账');
  // 违约
  lot.units[2].tenant = null;
  s.months++; s.settlingMonth = true;
  const ns = EstateGame.settleMonth(s);
  delete s.settlingMonth;
  assert.ok(ns.some(n => n.includes('冠名违约')), '违约通知必达');
  assert.ok(!lot.naming, '冠名终止');
  assert.ok(!lot.displayName, '显示名还原');
}

console.log('building-ads: OK · 年代广告商 + 满租溢价 + 冠名门槛/月结/违约 + 纯读');
