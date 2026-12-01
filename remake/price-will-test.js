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

// ── 4. 路线定价乘数跨年不丢（2026-11-30 修复审查 P1-A4）──
// Bug：release() 算发布价时用了 project.priceMultiplier，却没把它复制到产品对象上 →
// performance(×1.2) / value(×0.85) 发布的产品 priceMultiplier=undefined，次年 repriceProducts 用默认 1
// 把三条路线全部弹回同一个基准价（实测 1990/2380/1690 → 全部 2050）。
// 判定口径：重挂价 ÷ 当年基准价 应等于路线乘数（跨年 eraIndex 上浮是设计，不能拿发布价直接比）。
{
  const build = (route) => {
    const s = fresh(1990); s.operations.products = [];
    TalentGame.hireOrdinary(s, '研发部'); TalentGame.hireOrdinary(s, '研发部');
    assert.ok(OperationsGame.startProduct(s, '路线', 'software', {route, audience: 'business', platform: 'desktop', theme: 'documents'}).ok);
    for (let i = 0; i < 40 && s.operations.project; i++) {
      const pr = s.operations.project;
      if (pr.status === 'review') {
        if (pr.milestone === 'prototype' && !pr.prototypeReview) OperationsGame.resolvePrototypeGate(s, 'continue');
        const d = OperationsGame.decisionFor(pr), pref = {prototype: 'light', marketShift: 'hold', technicalIncident: 'repair', testing: 'fix'}[pr.milestone];
        const ch = d && (Object.hasOwn(d.options, pref) ? pref : Object.keys(d.options)[0]);
        if (ch) OperationsGame.resolveMilestone(s, ch);
      }
      if (s.operations.project && s.operations.project.status === 'ready') OperationsGame.release(s, 'quiet');
      s.months++; s.settlingMonth = true; OperationsGame.settleMonth(s); delete s.settlingMonth;
      if (++s.month > 12) { s.month = 1; s.year++; }
    }
    return s;
  };
  for (const [route, want] of [['balanced', 1], ['performance', 1.2], ['value', 0.85]]) {
    const s = build(route), own = s.operations.products[0];
    assert.ok(own, route + ' 路线应能发布产品');
    assert.ok(Number.isFinite(own.priceMultiplier), route + ' 发布的产品必须带 priceMultiplier（旧实现为 undefined）');
    assert.ok(Math.abs(own.priceMultiplier - want) < 1e-9, route + ' 的 priceMultiplier 应为 ' + want + '，实际 ' + own.priceMultiplier);
    const releaseYear = own.pricedYear;
    s.year = releaseYear + 1; s.month = 1;            // 跨年
    OperationsGame.repriceProducts(s);
    const ratio = own.price / OperationsGame.priceBand(s, 'software').scaled;
    assert.ok(Math.abs(ratio - want) < 0.03, route + ' 跨年重挂后应保住路线乘数 ' + want + '，实际 重挂÷基准 = ' + ratio.toFixed(3) + '（修复前三条路线全部弹回 1.0）');
  }
  // 旧档回填：修复前发布的产品无 priceMultiplier 字段 → MarketGame.ensure 按「发布价 ÷ 发布当年基准价」反推
  const legacy = fresh(1995); legacy.operations.products = [{
    id: 'LEGACY', name: '旧档产品', type: 'software', status: 'active', score: 70, invested: 50000, inventory: 10, sold: 0, revenue: 0, defects: 0, marketFit: 100, lifecycleHistory: [], salesHistory: [],
    startedYear: 1993, releasedYear: 1993, released: '1993年1月', generation: 1, pricedYear: 1993,
    price: Math.round(OperationsGame.types.software.basePrice * ProgressionGame.priceIndex(1993) * 1.2 / 10) * 10,   // 1993 年以 performance(×1.2) 发布
  }];
  MarketGame.ensure(legacy);
  const lp = legacy.operations.products[0];
  assert.ok(Number.isFinite(lp.priceMultiplier) && lp.priceMultiplier > 1.15 && lp.priceMultiplier < 1.25, '旧档产品应回填出约 1.2 的乘数，实际 ' + lp.priceMultiplier);
  const keep = fresh(1995); keep.operations.products[0].priceMultiplier = 0.5; MarketGame.ensure(keep);
  assert.equal(keep.operations.products[0].priceMultiplier, 0.5, '回填只补缺失字段，不改已有值');
  const rt = fresh(1995); rt.operations.products[0].status = 'retired'; delete rt.operations.products[0].priceMultiplier; MarketGame.ensure(rt);
  assert.equal(rt.operations.products[0].priceMultiplier, undefined, '退市产品不回填');
}

console.log('price-will: OK · 定价意志持久化 + 通胀温和 + 原机制不破坏 + 代理不受影响 + 档案弹窗同口径 + 路线乘数跨年不丢(P1-A4) + 旧档回填');
