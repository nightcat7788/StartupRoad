// Reproducible player-route probe. Run directly; this is diagnostic, not a release gate.
const assert = require('node:assert/strict');
global.window = global;
for (const name of ['cash', 'history', 'progression', 'report', 'estate', 'operations', 'market', 'company', 'talent', 'system'])
  require('./' + name + '.js');

function fresh(origin = 'returnee') {
  const s = {version: 2, company: '长期经营测试', ceoName: '创始人', year: 1984, month: 1, months: 0,
    cash: 1000000, rep: 10, staff: 0, ability: 0, current: null, history: [], messages: 1};
  for (const game of [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame, ReportGame, ProgressionGame, SystemGame])
    game.ensure(s);
  return ProgressionGame.applyOrigin(s, origin);
}
function advance(s) {
  const period = {year: s.year, month: s.month};
  s.months++;
  s.settlingMonth = true;
  const notices = [EstateGame, OperationsGame, MarketGame, CompanyGame, TalentGame]
    .flatMap(game => game.settleMonth(s));
  const budgetNotice = CompanyGame.finishBudgetCycle(s);
  if (budgetNotice) notices.push(budgetNotice);
  // 商业项目月结与浏览器共用 OperationsGame.settleCommercialProject，避免两套推进逻辑漂移。
  notices.push(...OperationsGame.settleCommercialProject(s).notices);
  OperationsGame.completeMonthlyFocus(s);
  const row = ReportGame.recordMonth(s, period);
  assert(Math.abs(row.opening + row.net - row.closing) < .01);
  delete s.settlingMonth;
  if (++s.month > 12) { s.month = 1; s.year++; }
  notices.push(...ReportGame.settleLicenses(s), ...ProgressionGame.settleEconomy(s));
  // 世界事件：模拟玩家一律选「稳健观望」（零成本、无增益），让事件流动起来，
  // 世界效果（需求/大盘情绪/采购压力）真实作用于 43 年经营，平衡护栏才覆盖世界层。
  if (s.progression.economy.pending) ProgressionGame.resolveEvent(s, 'steady');
  if (s.month === 1) TalentGame.renewAnnualMarket(s);
  ProgressionGame.evaluate(s, notices);
  return row;
}
function manageOrders(s) {
  for (const order of s.market.orders.filter(o => o.status === 'open' || o.status === 'overdue')) {
    const product = MarketGame.item(s, order.productKey);
    if (product && product.record.inventory >= order.qty) MarketGame.deliver(s, order.id);
  }
  for (const ticket of s.market.tickets.filter(t => t.status === 'open' || t.status === 'overdue'))
    MarketGame.resolveTicket(s, ticket.id, 'repair');
}
function commercial(s) {
  if (!s.staff) TalentGame.hireOrdinary(s, '研发部');
  if (s.current) return;
  const best = OperationsGame.commercialProjectOffers(s)
    .filter(p => OperationsGame.commercialProjectPreview(s, p.id).ok)
    .sort((a, b) => (b.reward - b.cost) / b.months - (a.reward - a.cost) / a.months)[0];
  if (best) { GameCash.change(s, -best.cost, '商业项目启动'); s.current = {...best, progress: 0, monthsLeft: best.months}; }
}
function agency(s) {
  manageOrders(s);
  for (const a of s.market.agencies.filter(a => a.status === 'renewal_due'))
    MarketGame.resolveAgencyRenewal(s, a.id, 'renew');
  for (const a of [...s.market.agencies]) {
    if (MarketGame.agencyStatus(s, a) === 'retired') MarketGame.terminateAgency(s, a.id);
  }
  if (!s.market.agencies.some(a => a.status === 'active')) {
    const best = MarketGame.availableOffers(s)
      .sort((a, b) => (b.offer.price - b.offer.cost) * 8 - b.offer.fee / 12 -
        ((a.offer.price - a.offer.cost) * 8 - a.offer.fee / 12))[0];
    if (best) MarketGame.signAgency(s, best.id);
  }
  for (const a of s.market.agencies.filter(a => a.status === 'active' && a.inventory < 35)) {
    const q = MarketGame.restockPreview(s, a.id, 60);
    if (q.ok && q.cashAfter >= s.companyFinance.safetyCash) MarketGame.restock(s, a.id, 60);
  }
}
function estate(s) {
  const lot = EstateGame.find(s, 'D-03');
  if (lot.owner === 'none') EstateGame.buy(s, lot.id);
  if (lot.owner !== 'player') return;
  if (lot.construction?.change) EstateGame.resolveChange(s, lot.id, 'optimize');
  if (!lot.floors && !lot.construction) EstateGame.build(s, lot.id, 'retail', 'glass');
  if (!lot.floors) return;
  for (const unit of EstateGame.rentableUnits(lot)) {
    if (unit.tenant && unit.tenant.expansion) EstateGame.resolveTenantExpansion(s, lot.id, unit.floor, 'decline');
    if (!unit.tenant && !unit.listing) EstateGame.listForRent(s, lot.id, unit.floor, 'low');
  }
  if (lot.floors < 3 && !lot.floorConstruction && s.cash > 400000) EstateGame.buildFloor(s, lot.id, 'retail');
  if (lot.condition < 55 && !lot.maintenance && !lot.floorConstruction)
    EstateGame.scheduleAssetMaintenance(s, lot.id, 'routine');
  for (const id of Object.keys(EstateGame.adOffers)) {
    if (lot.ads.some(a => a.id === id)) continue;
    if (EstateGame.leaseAd(s, lot.id, id).ok) break;
  }
}
function research(s, type = 'software') {
  while (s.talent.employees.length < 2 && s.cash > 300000) TalentGame.hireOrdinary(s, '研发部');
  const p = s.operations.project;
  if (p && p.status === 'review') {
    if (p.milestone === 'prototype' && !p.prototypeReview) OperationsGame.resolvePrototypeGate(s, 'continue');
    const decision = OperationsGame.decisionFor(p);
    const preferred = {prototype: 'light', marketShift: 'hold', technicalIncident: 'repair', testing: 'fix'}[p.milestone];
    const choice = decision && (Object.hasOwn(decision.options, preferred) ? preferred : Object.keys(decision.options)[0]);
    if (choice) OperationsGame.resolveMilestone(s, choice);
  }
  if (s.operations.project && s.operations.project.status === 'ready') OperationsGame.release(s, 'quiet');
  if (!s.operations.project && s.operations.products.length === 0 && s.talent.employees.length)
    OperationsGame.startProduct(s, {software:'创业办公软件',hardware:'创业兼容电脑',game:'创业电子游戏'}[type],
      type, {route: 'balanced', audience: type === 'game' ? 'consumer' : 'business', platform: 'desktop'});
  if (s.operations.qualityIncident) OperationsGame.resolveQualityIncident(s, 'rework');
  // 简化（2026-09-22）：采购中心与生产基地已下线，自研出货唯一路径是委托代工（ODM）。
  const product = s.operations.products[0];
  if (product && product.inventory < 35 && !(s.operations.odmOrders || []).some(o => o.productId === product.id)) {
    const quote = OperationsGame.odmQuote(s, product.id, 200);
    if (quote.ok && s.cash > quote.total + s.companyFinance.safetyCash) OperationsGame.orderOdm(s, product.id, 200);
  }
  manageOrders(s);
}
function commercialExpert(s) {
  if (!s.staff) TalentGame.hire(s, 'C01');
  commercial(s);
}
function pausedStore(s) {
  if (s.market.store.strategy !== 'pause') MarketGame.setStoreStrategy(s, 'pause');
}
function commercialLean(s) { pausedStore(s); commercial(s); }
function expertLean(s) { pausedStore(s); commercialExpert(s); }
function estateLean(s) { pausedStore(s); estate(s); }
function researchLean(s) {
  if (s.operations.products.length) {
    if (s.market.store.strategy === 'pause') MarketGame.setStoreStrategy(s, 'balanced');
  } else pausedStore(s);
  research(s);
}
function mixed(s) {
  agency(s);
  commercial(s);
}
function researchBidder(s) {
  // 大客户竞标策略（验证 P1-2b/P1-1 通道的长局经济性）：有在售产品后报价 balanced 方案。
  // 用软件产品：硬件单位成本高于报价上限（实测 margin=-69%）；软件 margin~93%。
  // 注意：商机由 keyAccountPreview→ensureKeyAccount 惰性生成，必须先调 preview 才有商机可投。
  if (s.operations.products.some(p => p.status === 'active')) {
    const preview = MarketGame.keyAccountPreview(s, 'balanced'); // 内部生成当季商机
    if (preview && preview.margin >= 10) MarketGame.bidKeyAccount(s, 'balanced');
  }
  research(s, 'software');
}
function traderSwitch(s) {
  if (s.months === 0 && s.market.agencies.some(a => a.id === 'keyboard'))
    MarketGame.terminateAgency(s, 'keyboard');
  agency(s);
}
function sample(label, policy, months, origin = 'returnee') {
  const s = fresh(origin), points = [], inflow = {}, outflow = {};
  for (let i = 0; i < months && !s.progression.ended; i++) {
    policy(s);
    const row = advance(s);
    for (const [key, amount] of Object.entries(row.inflow)) inflow[key] = (inflow[key] || 0) + amount;
    for (const [key, amount] of Object.entries(row.outflow)) outflow[key] = (outflow[key] || 0) + amount;
    if ([12, 24, 36, 48, 60, 84, 120, 240, 360, 516].includes(s.months)) {
      const a = CompanyGame.assets(s), debt = s.companyFinance.loan?.remaining || 0;
      points.push({months: s.months, cash: s.cash, property: a.property, inventory: a.inventory,
        netWorth: s.cash + a.total - debt, debt, sales: s.market.totalRevenue,
        completed: s.history.filter(x => x.ok).length, failed: s.history.filter(x => !x.ok).length});
    }
  }
  return {route: label, origin, months: s.months, ended: s.progression.result?.outcome || null, reached2027: !!s.progression.reached2027, points,
    finalCash: s.cash, finalShare: s.market.share, maxRivalAsset: Math.max(...s.market.competitors.map(c => c.asset)),
    rivalSales: s.market.competitors.reduce((n, c) => n + c.totalSales, 0),
    rivalRevenue: s.market.competitors.reduce((n, c) => n + c.totalRevenue, 0),
    rivalShare: s.market.competitors.reduce((n, c) => n + c.share, 0),
    annualAwards: s.report.annual.reduce((n, row) => n + row.playerAwards, 0),
    firstFailure: s.history.filter(x => !x.ok).at(-1) || null, inflow, outflow};
}
const months = Number(process.argv[2]) || 516;
assert(Number.isInteger(months) && months > 0 && months <= 516);
const result = [
  sample('不经营基线', () => {}, months),
  sample('暂停门店基线', pausedStore, months),
  sample('商业项目', commercial, months),
  sample('商业项目且暂停门店', commercialLean, months),
  sample('资深员工商业项目', commercialExpert, months),
  sample('资深员工项目且暂停门店', expertLean, months),
  sample('单品代理', agency, months),
  sample('单块地产', estate, months),
  sample('单块地产且暂停门店', estateLean, months),
  sample('首款软件自研', research, months),
  sample('首款软件自研按需开店', researchLean, months),
  sample('首款硬件自研', s => research(s, 'hardware'), months),
  sample('软件自研加竞标', researchBidder, months),
  sample('首款游戏自研', s => research(s, 'game'), months),
  sample('代理加项目', mixed, months),
  sample('渠道开局更换产品', traderSwitch, months, 'trader'),
  ...Object.keys(ProgressionGame.origins).filter(origin => origin !== 'returnee')
    .flatMap(origin => [
      sample('单品代理', agency, months, origin),
      sample('资深员工项目且暂停门店', expertLean, months, origin)
    ])
];
console.log(JSON.stringify(result, null, 2));

// Balance guardrails. The current economy is still skewed toward commercial
// contracts, so this does not assert a balanced game yet; it stops the skew from
// getting worse and keeps the diagnosis visible in the automated run.
const survived = result.filter(row => row.reached2027);
const survivingRoutes = new Set(survived.map(row => row.route));
const lead = Math.max(...result.map(row => row.finalCash / Math.max(1, row.maxRivalAsset)));
console.log('LONG RUN BALANCE · 存活路线 ' + survivingRoutes.size + ' 种 / 共 ' + result.length +
  ' 条策略 · 领先对手资产倍数 ' + lead.toFixed(2) + '×');
assert(survivingRoutes.size >= 2, '至少要有两条不同路线能跑完整个时代，当前只有：' + [...survivingRoutes].join('、'));
// Today the best route already leads the strongest rival by ~6x. The design target is
// roughly 2x, so this ceiling only guards against further drift; reach the target first.
const LEAD_CEILING = 8;
assert(lead <= LEAD_CEILING, '单一路线相对最强对手的资产优势不得超过 ' + LEAD_CEILING + ' 倍，当前 ' + lead.toFixed(2) + '×');
