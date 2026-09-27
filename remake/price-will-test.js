// 定价意志持久化（2026-09-26 修复）
// Bug：setPrice 只写 p.price 不回写 priceMultiplier → 次年 repriceProducts 用旧
// multiplier 覆盖玩家定价（"改了价又弹回去"）。修复：setPrice 时折算并锁定当年。
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(year) {
  const s = {version: 2, company: '定价测试', ceoName: 'x', year: year, month: 6, months: (year - 1984) * 12 + 6,
    cash: 10000000, rep: 50, staff: 3, ability: 60, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    g.ensure(s);
  s.operations.products = [{id: 'P1', name: '测试软件', type: 'software', status: 'active', score: 70,
    invested: 50000, price: 2000, priceMultiplier: 1, pricedYear: year - 1, inventory: 100, sold: 0,
    revenue: 0, defects: 0, marketFit: 100, lifecycleHistory: [], salesHistory: [],
    startedYear: year - 1, releasedYear: year - 1, released: (year - 1) + '年1月', generation: 1}];
  return s;
}

// ── 1. 手动改价回写 multiplier ──
{
  const s = fresh(1995);
  const p = s.operations.products[0];
  assert.equal(MarketGame.setPrice(s, 'o:P1', 1500).ok, true);
  assert.ok(p.priceMultiplier < 1, '降价回写 multiplier<1: ' + p.priceMultiplier);
  assert.equal(p.pricedYear, 1995, '定价年锁定当年');
  // 提价回写的 multiplier 高于降价（语义：相对市场基准的高低位）
  const s2 = fresh(1995);
  const p2 = s2.operations.products[0];
  MarketGame.setPrice(s2, 'o:P1', 2800);
  assert.ok(p2.priceMultiplier > p.priceMultiplier, '提价 multiplier 高于降价: ' + p2.priceMultiplier + ' > ' + p.priceMultiplier);
}

// ── 2. 核心回归：次年 reprice 保持玩家意志（不再弹回）──
{
  const s = fresh(1995);
  const p = s.operations.products[0];
  MarketGame.setPrice(s, 'o:P1', 1500);
  // 无 multiplier 回写的旧行为会把价格弹到 basePrice×1×eraIndex(1996)≈3940
  s.year = 1996; s.month = 1; s.months = 143;
  s.settlingMonth = true; OperationsGame.settleMonth(s); delete s.settlingMonth;
  assert.ok(p.price < 1800, '玩家定价 1500 次年应保持附近（含温和通胀），实测 ' + p.price);
  assert.ok(p.price >= 1500, '通胀应温和上调不低于原价: ' + p.price);
}

// ── 3. 通胀仍然生效（不因修复而冻结价格）──
{
  const s = fresh(1995);
  const p = s.operations.products[0];
  MarketGame.setPrice(s, 'o:P1', 1500);
  const y96 = (() => { s.year = 1996; s.month = 1; s.months = 143; s.settlingMonth = true; OperationsGame.settleMonth(s); delete s.settlingMonth; return p.price; })();
  const y97 = (() => { s.year = 1997; s.month = 1; s.months = 155; s.settlingMonth = true; OperationsGame.settleMonth(s); delete s.settlingMonth; return p.price; })();
  assert.ok(y97 >= y96, 'eraIndex 通胀逐年温和上调: ' + y96 + ' → ' + y97);
  assert.ok(y97 < y96 * 1.1, '通胀幅度受控（<10%/年）: ' + y96 + ' → ' + y97);
}

// ── 4. 未手动改价的产品仍走年度 reprice（原机制不破坏）──
{
  const s = fresh(1995);
  const p = s.operations.products[0]; // 不调价
  const price95 = p.price;
  s.year = 1996; s.month = 1; s.months = 143;
  s.settlingMonth = true; OperationsGame.settleMonth(s); delete s.settlingMonth;
  assert.ok(p.price > price95, '未调价产品年度 reprice 通胀上调: ' + price95 + ' → ' + p.price);
  assert.ok((p.lifecycleHistory || []).some(h => h.text.includes('调整售价')), 'reprice 留痕');
}

// ── 5. 代理产品定价不受影响（reprice 本就不覆盖代理）──
{
  const s = fresh(1995);
  MarketGame.signAgency(s, 'pc'); // calc 1992 年已退市，1995 用 pc
  const a = s.market.agencies[0];
  const priceAfter = a.price;
  s.year = 1996; s.month = 1; s.months = 143;
  s.settlingMonth = true; OperationsGame.settleMonth(s); delete s.settlingMonth;
  assert.equal(a.price, priceAfter, '代理定价不随年度 reprice 变动');
}

// ── 6. 产品档案弹窗 setOwnPrice 同样回写 multiplier（2026-09-28 修复：双入口同口径）──
{
  const s = fresh(1995);
  const p = s.operations.products[0];
  assert.equal(MarketGame.setOwnPrice(s, 'P1', 1500).ok, true);
  assert.ok(p.priceMultiplier < 1, '档案弹窗降价也回写 multiplier<1: ' + p.priceMultiplier);
  assert.equal(p.pricedYear, 1995, '档案弹窗定价年同样锁定当年');
  s.year = 1996; s.month = 1; s.months = 143;
  s.settlingMonth = true; OperationsGame.settleMonth(s); delete s.settlingMonth;
  assert.ok(p.price < 2000, '档案弹窗改价后次年不被弹回原价位: ' + p.price);
  assert.ok(p.price >= 1500, '但仍随通胀温和上浮: ' + p.price);
}

console.log('price-will: OK · 定价意志持久化 + 通胀温和 + 原机制不破坏 + 代理不受影响 + 档案弹窗同口径');
