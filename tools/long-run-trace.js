#!/usr/bin/env node
// #8.3.4 长局随机决策 trace 工具
// 用法：node tools/long-run-trace.js [--months=N] [--key=incident|...] [--tail=20]
// 从长局第一条策略跑 N 月，输出 rng.decisions 的关键抽样，验证"同 seed 同 key 同 roll"可重放。
'use strict';
global.window = global;
require('../remake/cash.js');
require('../remake/rng.js');
require('../remake/progression.js');
require('../remake/history.js');
require('../remake/report.js');
require('../remake/estate.js');
require('../remake/talent.js');
require('../remake/company.js');
require('../remake/operations.js');
require('../remake/market.js');

const args = process.argv.slice(2);
const opt = {};
for (const a of args) {
  const m = a.match(/^--(\w+)=(.+)$/);
  if (m) opt[m[1]] = m[2];
}
const months = Number(opt.months) || 120;
const tail = Number(opt.tail) || 20;
const keyFilter = opt.key || null;

// 最小可跑状态：不经营基线（不雇人不开店），只推进月结算让事件/专利/竞标随机流发生
const state = {
  company: '观测科技', ceoName: '观测员', year: 1984, month: 1, months: 0,
  cash: 2000000, rep: 20, ability: 60, staff: 0, awareness: 10, share: 0,
  companyFinance: { safetyCash: 0, stocks: [], wealth: [], overseasChannels: [] },
  talent: { employees: [] },
  operations: { products: [], project: null, mode: 'steady', inventory: {}, orders: [], receipts: [], history: [], odmOrders: [], capacity: 1000, lines: 1 },
  market: null, estate: null, report: null, history: [],
};
global.TalentGame.ensure(state);
global.EstateGame.ensure(state);
global.ReportGame.ensure(state);
global.CompanyGame.ensure(state);
global.OperationsGame.ensure(state);
global.MarketGame.ensure(state);
global.ProgressionGame.ensure(state);
// 触发条件铺底：员工（让商业项目在途）、在研项目（让 incident 流发生）、专利（让 patentAround 有对象）
state.talent.employees = [
  { id: 'E01', name: '研发A', dept: '研发部', role: '工程师', talent: '', ability: 80, morale: 80, salary: 4000, level: 1, arrears: 0, quitRisk: 0, history: [] },
  { id: 'E02', name: '销售A', dept: '销售部', role: '销售专员', talent: '', ability: 60, morale: 80, salary: 3000, level: 1, arrears: 0, quitRisk: 0, history: [] },
];
state.staff = 2;
if (global.OperationsGame.startProduct(state, '观测产品', 'software', { route: 'balanced', audience: 'business', platform: 'desktop', theme: 'documents' }).ok) {
  const p = state.operations.project;
  p.teamAllocation = { E01: 1, E02: 0 }; p.teamLeader = 'E01'; p.progress = 30;
}
state.market.patents = [{ id: 'PAT-1', npcId: 'xinghe', type: 'software', monthsLeft: 24 }];
// 在途商业项目（让 settleCommercialIncident 每月真实掷骰）
const offers = global.OperationsGame.commercialProjectOffers(state);
const take = offers.find(o => o.risk === '较低') || offers[0];
if (take) state.current = { id: take.id, name: take.name, risk: take.risk, need: take.need || 55, progress: 10, monthsLeft: take.months || 3, incidents: [] };

let notices = [];
for (let i = 1; i <= months; i++) {
  state.months = i;
  state.month = ((i - 1) % 12) + 1;
  state.year = 1984 + Math.floor((i - 1) / 12);
  state.cash = 2000000; // 防破产：每月补足
  notices = notices.concat(global.OperationsGame.settleMonth(state));
  const cp = global.OperationsGame.settleCommercialProject(state);
  if (cp) notices = notices.concat(cp.notices);
  notices = notices.concat(global.TalentGame.settleMonth(state));
  notices = notices.concat(global.MarketGame.settleMonth(state));
  // 商业项目完结后立刻再接一单（保持事件流持续）
  if (!state.current) {
    const offers2 = global.OperationsGame.commercialProjectOffers(state);
    const t2 = offers2.find(o => o.risk === '较低') || offers2[0];
    if (t2) state.current = { id: t2.id, name: t2.name, risk: t2.risk, need: t2.need || 55, progress: 10, monthsLeft: t2.months || 3, incidents: [] };
  }
}

const decisions = (state.rng && state.rng.decisions) || [];
console.log('=== LONG RUN TRACE ===');
console.log('months=' + months + ' decisions=' + decisions.length + ' (limit ' + global.GameRandom.decisionLogLimit + ')');
if (keyFilter) {
  const hits = decisions.filter(d => d.key.indexOf(keyFilter) >= 0);
  console.log('key filter "' + keyFilter + '" hits=' + hits.length);
  hits.slice(0, tail).forEach(d => console.log(JSON.stringify(d)));
} else {
  decisions.slice(0, tail).forEach(d => console.log(JSON.stringify(d)));
}
// 重放一致性抽检：任取 10 条，重新算 seeded 对比 roll
const Random = global.GameRandom;
let checked = 0, mismatch = 0;
for (const d of decisions.slice(0, 10)) {
  const re = Random.seeded({ rng: { seed: d.seed } }, d.key, d.spread);
  checked++;
  if (re !== d.roll) { mismatch++; console.error('MISMATCH', JSON.stringify(d), 'replay=' + re); }
}
console.log('replay check: ' + (checked - mismatch) + '/' + checked + ' consistent' + (mismatch ? ' ** FAILED **' : ''));
process.exit(mismatch ? 1 : 0);
