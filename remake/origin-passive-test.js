// 出身被动接线回归（2026-11-30 修复审查 P1-A7）
//
// Bug：归国投资者「海外收益 +15%」、清华高材生「研发立项 9 折」、愤然辞职者「大客户信任 +6」
// 三个被动只在 progression.js 的 origins 表里定义，全仓没有任何读取点——开局选择页承诺了却从不生效。
// progression-test.js 用 vm 隔离上下文（只有 cash + progression）且用假 MarketGame 桩，无法验证消费点；
// 本文件加载全部真实模块，逐个验证三个被动确实改变了对应的报价/评分，且其它出身不受影响。
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function mk(origin) {
  const s = {version: 2, company: '出身测试', ceoName: 'x', year: 1990, month: 1, months: 72, cash: 5000000, rep: 40, staff: 2, ability: 60,
    current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame]) g.ensure(s);
  return ProgressionGame.applyOrigin(s, origin);
}
const ORIGINS = ['returnee', 'trader', 'scholar', 'resigned', 'veteran'];

// ── 定义表：三个被动各自只属于一个出身 ──
assert.equal(ProgressionGame.origin('returnee').overseasBonus, 1.15);
assert.equal(ProgressionGame.origin('scholar').researchDiscount, 0.9);
assert.equal(ProgressionGame.origin('resigned').keyAccountBonus, 6);

// ── ① 归国投资者：海外渠道回款 ×1.15 ──
{
  const quote = (origin) => { const s = mk(origin); s.companyFinance.overseasChannels = [{id: 'mirai', monthsHeld: 0, revenue: 0}]; return CompanyGame.overseasIncomeQuote(s); };
  const base = quote('trader');
  assert.ok(base > 0, '夹具：真实渠道 mirai 应产生正回款');
  for (const o of ['trader', 'scholar', 'resigned', 'veteran']) assert.equal(quote(o), base, o + ' 不应享受海外加成');
  assert.equal(quote('returnee'), Math.round(base * 1.15), '归国投资者海外回款应为基准 ×1.15');
}

// ── ② 清华高材生：基础立项费 ×0.9（资质费是第三方收费，不打折）──
{
  const detail = (origin) => { const s = mk(origin); TalentGame.hireOrdinary(s, '研发部'); TalentGame.hireOrdinary(s, '研发部');
    const q = OperationsGame.productStartPreview(s, '测试', 'software', {route: 'balanced', audience: 'business', platform: 'desktop', theme: 'documents'});
    assert.ok(q && Number.isFinite(q.cost), origin + ' 立项预览应可用'); return {cost: q.cost, certFee: q.certFee || 0, base: q.cost - (q.certFee || 0)}; };
  const ref = detail('trader');
  assert.ok(ref.base > 0, '夹具：基础立项费应为正');
  for (const o of ['trader', 'returnee', 'resigned', 'veteran']) assert.equal(detail(o).cost, ref.cost, o + ' 不应享受立项折扣');
  const sch = detail('scholar');
  assert.equal(sch.certFee, ref.certFee, '资质费不打折（两边相同）');
  assert.ok(Math.abs(sch.base / ref.base - 0.9) < 0.01, '清华高材生基础立项费应为 9 折，实际比值 ' + (sch.base / ref.base).toFixed(4));
  assert.ok(sch.cost < ref.cost, '折后总成本应更低');
}

// ── ③ 愤然辞职者：大客户综合评分 +6，并在原因里注明 ──
{
  const bid = (origin) => {
    const s = mk(origin); s.market.totalRevenue = 100000; s.months = 72;
    s.rep = 30;                                                      // 拉平声望：各出身基础 rep 不同(10/15/25/30)，而评分公式含 floor((rep-10)/5)，与本测试要隔离的变量无关
    s.companyFinance.safetyCash = 0;
    s.operations.products.push({id: 'KA-P', name: '大客户产品', type: 'software', status: 'active', price: 1100, priceMultiplier: 1, pricedYear: 1990, inventory: 500, score: 70, defects: 0, sold: 0, revenue: 0,
      salesHistory: [], lifecycleHistory: [], startedYear: 1990, releasedYear: 1990, released: '1990年1月', generation: 1, tech: 60, creative: 60, experience: 60, completeness: 60, marketFit: 100, invested: 50000,
      route: 'balanced', audience: 'business', platform: 'desktop', theme: 'documents'});
    MarketGame.ensureKeyAccount(s);
    const o = s.market.keyAccount; assert.ok(o, '夹具：应有可报价的大客户商机');
    o.roll = 50; o.awardTrust = false; o.npcBids = [];            // 固定随机项、无大奖信任、无对手 → 评分只差出身加成
    let captured = null; const u = s.market.keyAccountHistory.unshift.bind(s.market.keyAccountHistory);
    s.market.keyAccountHistory.unshift = r => { captured = r; return u(r); };
    const r = MarketGame.bidKeyAccount(s, 'balanced'); assert.ok(r.ok, r.message);
    const m = /综合评分 (\d+)/.exec(captured.reason); assert.ok(m, '原因里应有综合评分：' + captured.reason);
    return {score: Number(m[1]), reason: captured.reason};
  };
  const ref = bid('trader');
  for (const o of ['trader', 'returnee', 'scholar', 'veteran']) { const b = bid(o); assert.equal(b.score, ref.score, o + ' 不应享受大客户信任加成'); assert.ok(!/行业人脉/.test(b.reason), o + ' 的原因里不应出现行业人脉'); }
  const res = bid('resigned');
  assert.equal(res.score, ref.score + 6, '愤然辞职者综合评分应恰好 +6');
  assert.ok(/含行业人脉 \+6/.test(res.reason), '原因应注明「含行业人脉 +6」，实际：' + res.reason);
}

console.log('PASS 出身被动接线：归国投资者海外×1.15 / 清华高材生立项9折(资质费不打折) / 愤然辞职者大客户+6 · 其它出身不受影响');
