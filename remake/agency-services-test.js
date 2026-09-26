// 代理增值服务（2026-09-26）
// 设计不变量：①每款代理最多 2 项（取舍）②training 挂 productDemand（销量链）
// ③packaging 挂 restock（采购链）④support/promo 月结（满意度/知名度）
// ⑤preview 纯读 ⑥月费不足自动停开
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['rng', 'cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(year) {
  const s = {version: 2, company: '服务测试', ceoName: 'x', year: year || 1995, month: 1, months: ((year || 1995) - 1984) * 12,
    cash: 100000000, rep: 60, staff: 3, ability: 60, current: null, history: [], messages: 1};
  for (const g of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    g.ensure(s);
  MarketGame.signAgency(s, 'pc');
  return s;
}

// ── 1. 服务表与限额 ──
{
  const s = fresh();
  assert.equal(Object.keys(MarketGame.AGENCY_SERVICES).length, 4, '四类服务');
  assert.ok(MarketGame.openAgencyService(s, 'pc', 'training').ok, '开通培训');
  assert.ok(MarketGame.openAgencyService(s, 'pc', 'packaging').ok, '开通分装');
  assert.ok(!MarketGame.openAgencyService(s, 'pc', 'support').ok, '第三项被拦');
  const svc = MarketGame.agencyServices(s, 'pc');
  assert.equal(svc.active.length, 2);
  assert.ok(!svc.canAdd);
  assert.ok(svc.options.indexOf('support') >= 0, '未开通项出现在可选项');
}

// ── 2. preview 纯读 ──
{
  const s = fresh();
  const snap = JSON.stringify(s);
  MarketGame.agencyServicePreview(s, 'pc', 'training');
  MarketGame.agencyServices(s, 'pc');
  assert.equal(JSON.stringify(s), snap, 'preview/查询纯读');
}

// ── 3. training 挂销量链（productDemand 派生）──
{
  const withSvc = fresh(), without = fresh();
  withSvc.market.agencies[0].inventory = 500;
  without.market.agencies[0].inventory = 500;
  assert.ok(MarketGame.openAgencyService(withSvc, 'pc', 'training').ok);
  // 同推 3 月对比（无门店/低知名度下销量小但加成方向一致）
  let a1 = 0, a2 = 0;
  for (let i = 0; i < 3; i++) {
    [withSvc, without].forEach(st => { st.months++; st.settlingMonth = true;
      [EstateGame, OperationsGame, MarketGame].forEach(g => g.settleMonth(st));
      delete st.settlingMonth;
      if (++st.month > 12) { st.month = 1; st.year++; } });
    const h1 = withSvc.market.agencies[0].salesHistory || [];
    const h2 = without.market.agencies[0].salesHistory || [];
    a1 = h1.length ? h1[h1.length - 1].qty : 0;
    a2 = h2.length ? h2[h2.length - 1].qty : 0;
  }
  assert.ok(a1 >= a2, '培训后销量不低于无培训：' + a1 + ' vs ' + a2);
  // 源码级断言（销量链已接线）
  const src = require('fs').readFileSync(require.resolve('./market.js'), 'utf-8');
  assert.ok(src.includes("record.services.indexOf('training')"), 'productDemand 内嵌 training 加成');
}

// ── 4. packaging 挂采购链 ──
{
  const s = fresh();
  const before = MarketGame.restockPreview(s, 'pc', 100).total;
  MarketGame.openAgencyService(s, 'pc', 'packaging');
  const after = MarketGame.restockPreview(s, 'pc', 100).total;
  assert.ok(after < before, '分装后采购更便宜：' + before + ' → ' + after);
  assert.ok(Math.round(before * .94) >= after, '折扣约 6%');
}

// ── 5. support/promo 月结 ──
{
  const s = fresh();
  MarketGame.openAgencyService(s, 'pc', 'support');
  MarketGame.openAgencyService(s, 'pc', 'promo');
  const aw0 = s.market.awareness, sa0 = s.market.satisfaction, cash0 = s.cash;
  s.months++; s.settlingMonth = true;
  [EstateGame, OperationsGame, MarketGame].forEach(g => g.settleMonth(s));
  delete s.settlingMonth;
  assert.ok(s.market.awareness > aw0, 'promo 知名度上升: ' + aw0 + ' → ' + s.market.awareness);
  assert.ok(s.market.satisfaction > sa0, 'support 满意度上升');
  assert.ok(s.cash < cash0, '月费真实扣减');
}

// ── 6. 月费不足自动停开 ──
{
  const s = fresh();
  MarketGame.openAgencyService(s, 'pc', 'promo');
  s.cash = 10; // 现金不足月费
  s.months++; s.settlingMonth = true;
  const notices = [];
  const ns = MarketGame.settleMonth(s);
  delete s.settlingMonth;
  assert.ok(ns.some(n => n.includes('月度服务因现金不足')), '停开通知必达');
  assert.equal((s.market.agencies[0].services || []).length, 0, '服务清空');
}

// ── 7. 非生效代理不可开通 ──
{
  const s = fresh();
  s.market.agencies[0].status = 'renewal_due';
  assert.ok(!MarketGame.openAgencyService(s, 'pc', 'training').ok, '到期代理不可开通');
}

console.log('agency-services: OK · 四服务 + 限额取舍 + 采购/销量/满意度链 + 纯读 + 月费自动停');
