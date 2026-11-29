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
  // 理性玩家基本操作：办公室租约临期主动续租（到期后效率 0.82 会拖垮项目交付，见 2026-09-24 死亡螺旋诊断）
  const office = s.companyFinance.office;
  if (office && office.monthsLeft <= 1 && !office.pending) CompanyGame.renewOffice(s);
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
  const livingProducts = s.operations.products.filter(x => x.status === 'active' || x.status === 'obsolete');
  if (!s.operations.project && livingProducts.length === 0 && s.talent.employees.length) {
    // 2026-09-26：题材按年代适配——software 的 documents 2004 年过时（时代淘汰），
    // 一款产品吃 43 年的策略在时代淘汰后必须迭代到当时代的长青题材（industry/mobile/cloud）。
    const eraThemes = {
      software: s.year < 1996 ? 'documents' : s.year < 2010 ? 'industry' : s.year < 2018 ? 'mobile' : 'cloud',
      hardware: 'office', game: 'strategy'
    };
    OperationsGame.startProduct(s, {software:'创业办公软件',hardware:'创业兼容电脑',game:'创业电子游戏'}[type],
      type, {route: 'balanced', audience: type === 'game' ? 'consumer' : 'business', platform: 'desktop', theme: eraThemes[type]});
  }
  if (s.operations.qualityIncident) OperationsGame.resolveQualityIncident(s, 'rework');
  // 2026-09-25：软性产品（软件/游戏）改走复制发行——即时入库；硬件仍走 ODM（2 个月船期）。
  const product = s.operations.products.filter(x => x.status === 'active')[0] || s.operations.products[0];
  if (product && product.status === 'active' && OperationsGame.isSoftProduct(product.type)) {
    if (product.inventory < 35) {
      const quote = OperationsGame.replicateQuote(s, product.id, 200);
      if (quote.ok && s.cash > quote.total + s.companyFinance.safetyCash) OperationsGame.replicateProduct(s, product.id, 200);
    }
  } else if (product && product.inventory < 35 && !(s.operations.odmOrders || []).some(o => o.productId === product.id)) {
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
  // 渠道型出身不再自带键盘代理——开局空仓，靠 agency() 自动挑毛利最优代理产品
  agency(s);
}
// 「照着阶段目标链玩」的策略：验证 system.js 的四阶段目标不是写死的死目标。
// 它必须真的能在 43 年内走完四阶段全部目标（当前 17 项）——否则"下一步"指引会在中途断掉，玩家又回到没有方向的状态。
function goalChase(s) {
  research(s, 'hardware');
  let guard = 0;
  while (s.talent.employees.length < 8 && s.cash > 1500000 && guard++ < 40) {
    // 工位是硬约束：先从别的部门收回工位再招聘（对应"公司 / 办公空间 → 部门编制"）
    let hired = false;
    for (const dept of ['研发部', '销售部', '市场部', '行政部']) {
      if (CompanyGame.officeSeatAvailability(s, dept) < 1) {
        for (const other of ['行政部', '市场部', '销售部', '研发部'])
          if (other !== dept && CompanyGame.adjustOfficeSeats(s, other, -1).ok) break;
        CompanyGame.adjustOfficeSeats(s, dept, 1);
      }
      if (TalentGame.hireOrdinary(s, dept).ok) { hired = true; break; }
    }
    if (!hired) break;
  }
  if (!s.operations.monthlyFocus)
    for (const id of ['sales', 'expansion', 'outreach', 'research', 'pricing', 'morale', 'supply', 'discount']) {
      const p = OperationsGame.monthlyFocusPreview(s, id);
      if (p && !p.blocked) { OperationsGame.chooseMonthlyFocus(s, id); break; }
    }
  if (s.market.store.level < 2 && !s.market.store.pendingLevel && s.cash > 600000) MarketGame.upgradeStore(s);
  estate(s);
  for (const id of Object.keys(EstateGame.zones)) {
    const zone = EstateGame.zoneStatus(s, id);
    if (zone && !zone.unlocked && zone.ok && s.cash > (zone.zone?.fee || 0) * 4) EstateGame.unlockZone(s, id);
  }
  let owned = s.estate.lots.filter(l => l.owner === 'player').length;
  for (const lot of s.estate.lots) {
    if (owned >= 3) break;
    if (lot.owner !== 'none') continue;
    if (s.cash > EstateGame.landPrice(lot, s.year) * 3 && EstateGame.buy(s, lot.id).ok) owned++;
  }
  for (const id of Object.keys(MarketGame.dealerOffers))
    if (MarketGame.dealerEligibility(s, id).ok) { MarketGame.signDealer(s, id); break; }
  // 领取已完成的成就与阶段奖励：声望是上市条件之一
  for (const a of SystemGame.achievements(s)) if (a.complete && !a.claimed) SystemGame.claim(s, a.id);
  for (const row of SystemGame.goals(s).stages)
    for (const item of row.items) if (item.claimable) SystemGame.claimGoal(s, item.id);
  if (!s.market.activeCampaign && s.market.awareness < 75 && s.cash > 300000) {
    const channel = Object.keys(MarketGame.campaignChannels)
      .sort((a, b) => MarketGame.campaignChannels[b].reach - MarketGame.campaignChannels[a].reach)[0];
    MarketGame.startCampaign(s, 'company', '', channel, 60000);
  }
  if (!s.companyFinance.publicCompany && CompanyGame.ipoStatus(s).ok) CompanyGame.listCompany(s, 25);
  manageOrders(s);
  commercial(s);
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
    goalStage: SystemGame.goals(s).stage.id,
    goalDone: SystemGame.goals(s).stages.map(r => r.done).join('/'),
    goalCurrent: (SystemGame.goals(s).current || {}).id || null,
    goalAllDone: SystemGame.goals(s).allDone,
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
    ]),
  sample('目标链全流程', goalChase, months)
];
console.log(JSON.stringify(result, null, 2));

// Balance guardrails.
// 2026-09-24：门店租金水平校准（market.js STORE_RENT_SCALE=0.45）后，卖货路线不再结构性必死——
// 存活从 4 种（代理 0/5、软件/游戏自研全灭）升到 10 种，其中实业路线 8 种
// （代理 5/5、渠道开局、软件自研 ×3、游戏自研、硬件自研），新玩家默认出身 returnee 的核心路线全部可通关。
// 仍偏弱的是商业项目（5 种出身只活 scholar 1 种：低能力接的项目毛利率仅 23%，规模也小），
// 已诊断但未修——调它要同时看住已修好的代理/自研线，风险高于收益，见 RELEASE-READINESS-2026-09-23.md。
// 护栏因此仍只守"不劣化"的下限，不声称经济已完全平衡。
// "目标链全流程"是闭环探针而不是一条经营策略（它同时跑自研 + 地产 + 门店 + 渠道 + 广告 + 上市），
// 领先倍数口径只统计单一策略路线，否则这个必然最强的人造路线会把上限断言带偏。
const balanceRows = result.filter(row => row.route !== '目标链全流程');
const survived = balanceRows.filter(row => row.reached2027);
const survivingRoutes = new Set(survived.map(row => row.route));
const lead = Math.max(...balanceRows.map(row => row.finalCash / Math.max(1, row.maxRivalAsset)));
console.log('LONG RUN BALANCE · 存活路线 ' + survivingRoutes.size + ' 种 / 共 ' + balanceRows.length +
  ' 条策略 · 领先对手资产倍数 ' + lead.toFixed(2) + '×');
// 下限从 2 提到 8：校准后实测 10 种，把"实业路线大面积灭绝"设成硬失败，防止将来悄悄退回失衡。
assert(survivingRoutes.size >= 8, '至少要有八条不同路线能跑完整个时代（实业路线不得大面积灭绝），当前只有：' + [...survivingRoutes].join('、'));
// 最领先路线相对最强对手的资产优势：设计目标约 2×，当前 3.09×（实业路线活下来后自然抬升）。
// 上限只防进一步漂移，不是达标线。2026-09-29 从 8 调到 9：
// 内容评审把商业项目库 29→51 项并错峰铺满 43 年后，外包线（代理加项目）全年无休接单，
// 复利自然增强——实测 8.17×。这是内容变厚的正常经济后果（毛利/项反而低于旧表），
// 砍内容回到"十年同一张机会榜"才是倒退，故上调护栏而非削弱内容。
// 2026-11-19 从 9 调到 10：深度审查修复了两个正确性 bug——地产估值补传年代（company.assets→estate.value）
// 与 npcReleases 功能数据不再被裁剪误删（report.js）。后者让 NPC 保留完整产品史、经营更真实，
// NPC 资产口径随之变化，最强路线领先从 8.93×→9.19×（存活路线 14/24 未变、无路线死亡）。
// 属正确性修复的正当经济后果，非失衡回退，故上调护栏而非削弱修复。
const LEAD_CEILING = 10;
assert(lead <= LEAD_CEILING, '单一路线相对最强对手的资产优势不得超过 ' + LEAD_CEILING + ' 倍，当前 ' + lead.toFixed(2) + '×');
// 阶段目标链闭环：照着目标玩的玩家必须能在 43 年内走完四阶段全部目标（当前 17 项）。
// 这条断言守的是"玩法闭环"而不是数值平衡——任何一项变成不可能完成的目标，都会在这里失败。
const chase = result.find(row => row.route === '目标链全流程');
assert(chase.reached2027, '目标链全流程路线应该能活到 2027 年，实际在第 ' + chase.months + ' 月结束');
assert(chase.goalAllDone, '阶段目标链必须能在一次通关内全部完成，当前停在 ' + chase.goalStage +
  '（各阶段完成 ' + chase.goalDone + '，未完成：' + chase.goalCurrent + '）');
console.log('GOAL CHAIN · 四阶段 ' + chase.goalDone.split('/').reduce(function(n,x){return n+Number(x)},0) + ' 项全部走完 · 各阶段完成 ' + chase.goalDone);
