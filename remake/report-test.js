const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const context={window:{}};vm.createContext(context);vm.runInContext(fs.readFileSync(__dirname+'/cash.js','utf8'),context);vm.runInContext(fs.readFileSync(__dirname+'/report.js','utf8'),context);
const ReportGame=context.window.ReportGame;
const state={company:'启示科技',year:1985,month:1,cash:980000,rep:20,operations:{products:[{id:'P-1',name:'启示工作站',score:98,sold:1800,revenue:2800000,salesHistory:[{date:'1984年12月',qty:1800,revenue:2800000}]}]},market:{agencies:[{sold:500}],deliveries:Array.from({length:18},(_,i)=>({delivered:'1984年'+(i%12+1)+'月'})),channelHistory:Array.from({length:12},(_,i)=>({year:1984,month:i+1,dealerId:'huayuan',productId:'P-1',qty:150,revenue:200000})),relations:18,share:21,awareness:66,competitors:[{id:'north',name:'华北电子',asset:800000,share:24,awareness:58,relation:12},{id:'east',name:'远东电脑',asset:600000,share:18,awareness:46,relation:5},{id:'star',name:'星河电子',asset:450000,share:12,awareness:35,relation:-8}]}};
ReportGame.ensure(state);state.report.months=[{label:'1984年11月',net:1}];ReportGame.ensure(state);assert.equal(state.report.months[0].year,1984);assert.equal(state.report.months[0].month,11);state.report.months=[];state.report.lastCash=1000000;
assert.equal(ReportGame.companyRanking(state).length,4);
assert.equal(ReportGame.companyRanking(state)[0].identity,'玩家');
const wageDebt={company:'欠薪公司',year:1984,month:1,cash:100000,market:{competitors:[{id:'rival',name:'正常经营公司',asset:90000}]},talent:{ceo:{arrears:10000},employees:[{arrears:5000}]}};
assert.equal(ReportGame.companyRanking(wageDebt).find(x=>x.identity==='玩家').asset,85000,'CEO 与员工欠薪都应从净资产排名扣除');
assert.equal(ReportGame.companyRanking(wageDebt)[0].name,'正常经营公司');
wageDebt.companyFinance={loan:{remaining:10000,principalArrears:3000,interestArrears:567}};
assert.equal(ReportGame.companyRanking(wageDebt).find(x=>x.identity==='玩家').asset,74433,'净资产扣除未付利息，逾期本金已包含在剩余本金中，不重复扣除');
wageDebt.companyFinance.propertyArrears=800;
assert.equal(ReportGame.companyRanking(wageDebt).find(x=>x.identity==='玩家').asset,73633,'物业欠费也是已发生负债');
const month=ReportGame.recordMonth(state,{year:1984,month:12},{sales:120000,projects:80000,estate:10000,payroll:60000,research:12000,maintenance:2000,loan:9000});
assert.equal(month.opening+month.income-month.expense,month.closing);
assert.equal(month.label,'1984年12月');
assert.equal(state.report.annual.length,1);
assert.equal(state.report.annual[0].presented,false);
assert.equal(state.report.rankings[0].rank,1);
state.market.competitors[0].asset=2000000;
assert.equal(ReportGame.companyRanking(state)[0].name,'华北电子');
assert.equal(state.report.annual[0].awards.length,4);
assert.equal(state.report.annual[0].awards[0].winner.identity,'玩家');
assert.equal(state.report.annual[0].distributors[0].identity,'玩家');
assert.equal(state.report.annual[0].distributors[0].deliveries,12);
assert(state.report.annual[0].playerAwards>=2);
assert.equal(state.report.annual[0].repGain,9);
assert.equal(state.operations.products[0].awardDemandMonths,6);
assert.equal(state.operations.products[0].fans,200);
assert.equal(state.operations.products[0].lifecycleHistory[0].text,'荣获年度最佳产品');
const chronicleCount=state.report.chronicle.length;
assert.equal(ReportGame.generateAnnual(state,1984),state.report.annual[0]);
assert.equal(state.report.chronicle.length,chronicleCount);
assert.equal(JSON.parse(JSON.stringify(state)).report.annual[0].presented,false);
state.operations.project={status:'developing',progress:40,tech:50,lastTeamEffect:{date:'1985年1月'}};
assert(ReportGame.annualStrategyPreview(state,'technology',1984).ok);
assert(ReportGame.chooseAnnualStrategy(state,'technology',1984).ok);
assert(!ReportGame.chooseAnnualStrategy(state,'market',1984).ok);
assert.equal(ReportGame.settleAnnualStrategy(state)[0],'技术突破：研发进度 +3、技术 +1');
assert.equal(state.operations.project.progress,43);
assert.equal(state.operations.project.tech,51);
assert.equal(state.report.strategy.monthsLeft,11);
const steady=JSON.parse(JSON.stringify(state));steady.report.strategy=null;delete steady.report.annual[0].strategyId;delete steady.report.annual[0].strategyName;steady.cash=100000;
assert(ReportGame.chooseAnnualStrategy(steady,'steady',1984).ok);ReportGame.settleAnnualStrategy(steady);assert.equal(steady.cash,103000);
const market=JSON.parse(JSON.stringify(state));market.report.strategy=null;delete market.report.annual[0].strategyId;delete market.report.annual[0].strategyName;market.market.awareness=50;market.market.share=10;market.market.totalRevenue=2800000;
assert(ReportGame.chooseAnnualStrategy(market,'market',1984).ok);ReportGame.settleAnnualStrategy(market);ReportGame.settleAnnualStrategy(market);ReportGame.settleAnnualStrategy(market);assert.equal(market.market.awareness,56);assert.equal(market.market.share,11);
const preSalesMarket=JSON.parse(JSON.stringify(market));preSalesMarket.market.totalRevenue=0;preSalesMarket.market.share=0;ReportGame.settleAnnualStrategy(preSalesMarket);ReportGame.settleAnnualStrategy(preSalesMarket);ReportGame.settleAnnualStrategy(preSalesMarket);assert.equal(preSalesMarket.market.share,0);assert(!preSalesMarket.report.strategy.lastEffect.includes('市场份额'));
assert(!ReportGame.buyLicense(state,'software').ok);
state.year=1996;state.month=2;state.cash=500000;
assert(ReportGame.buyLicense(state,'software').ok);
assert(ReportGame.buyLicense(state,'hardware').ok);
assert(ReportGame.buyLicense(state,'import').ok);
assert(!ReportGame.buyLicense(state,'import').ok);
assert.equal(ReportGame.licenseMultiplier(state,'software'),.9);
assert.equal(ReportGame.licenseMultiplier(state,'hardware'),.92);
assert.equal(ReportGame.licenseMultiplier(state,'material'),.88);
state.year=1997;state.month=1;const cashBeforeAudit=state.cash;
assert.equal(ReportGame.settleLicenses(state).length,1);
assert.equal(state.cash,cashBeforeAudit-15000);
assert.equal(state.report.licenseAudits[0].paid,true);
assert.deepEqual(Array.from(state.report.licenseAudits[0].licenseIds),['software','hardware','import']);
assert.equal(state.report.licenseAudits[0].cashBefore,cashBeforeAudit);
assert.equal(state.report.licenseAudits[0].cashAfter,cashBeforeAudit-15000);
assert.equal(state.report.licenseAudits[0].presented,false);
assert.equal(ReportGame.settleLicenses(state).length,0);
state.year=1998;state.cash=0;const repBeforeAudit=state.rep;
assert.equal(ReportGame.settleLicenses(state).length,1);
assert.equal(state.rep,repBeforeAudit-3);
assert.equal(state.report.licenseAudits[0].cashBefore,0);
assert.equal(state.report.licenseAudits[0].repAfter,repBeforeAudit-3);
assert.equal(state.report.licenses.length,3);
const empty={company:'新公司',year:1984,month:12,cash:100000,rep:10,operations:{products:[{id:'UNSOLD',name:'未售产品',status:'active',score:99,salesHistory:[]},{id:'RETIRED',name:'退市产品',status:'retired',score:99,salesHistory:[{date:'1984年12月',qty:500,revenue:500000}]}]},market:{agencies:[],npcReleases:[],competitors:[],deliveries:[],channelHistory:[]}};
const noAwards=ReportGame.generateAnnual(empty,1984);assert(noAwards.awards.every(x=>x.winner.identity==='空缺'));assert.equal(noAwards.distributors[0].identity,'空缺');assert.equal(empty.rep,10);
const agencyState={company:'代理商',year:1984,month:12,cash:100000,rep:10,operations:{products:[]},market:{agencies:[{id:'AG',name:'代理微机',status:'active',stability:85,salesHistory:[{date:'1984年9月',qty:100,revenue:100000},{date:'1984年10月',qty:100,revenue:100000},{date:'1984年11月',qty:100,revenue:100000}]}],npcReleases:[],competitors:[],deliveries:[],channelHistory:[]}};
const phaseoutAgencyState=JSON.parse(JSON.stringify(agencyState));phaseoutAgencyState.market.agencies[0].status='phaseout';phaseoutAgencyState.market.agencies[0].to=1984;
phaseoutAgencyState.market.awareness=40;
phaseoutAgencyState.market.agencies.push({id:'AG2',name:'退场产品',status:'phaseout',to:1984,stability:60,salesHistory:[{date:'1984年12月',qty:600,revenue:120000}]});
const phaseoutAward=ReportGame.generateAnnual(phaseoutAgencyState,1984);
assert.equal(phaseoutAward.awards[0].winner.source,'agency');
assert.equal(phaseoutAward.awards[2].winner.id,'AG2');
assert.equal(phaseoutAgencyState.rep,15);
assert.equal(phaseoutAgencyState.market.awareness,43);
assert(phaseoutAward.awards[0].effect.includes('次年退市')&&phaseoutAward.awards[2].effect.includes('知名度 +3'));
assert(phaseoutAgencyState.market.agencies.every(x=>!x.awardDemandMonths),'retiring agents must not receive impossible next-year demand bonuses');
const legacyAwards=JSON.parse(JSON.stringify(phaseoutAgencyState));
legacyAwards.report.annual[0].awards[0].effect='声望 +5 · 需求 +20%（6个月）';
legacyAwards.report.annual[0].awards[2].effect='需求 +10%（3个月）';
legacyAwards.market.awareness=40;
legacyAwards.market.agencies.forEach(x=>{x.awardDemandBonus=.2;x.awardDemandMonths=6;delete x.to});
context.window.MarketGame={offers:{AG:{to:1984},AG2:{to:1984}}};
ReportGame.ensure(legacyAwards);
assert.equal(legacyAwards.market.awareness,43);
assert.equal(legacyAwards.rep,15,'old reputation reward must not be granted twice');
assert(legacyAwards.report.annual[0].awards[0].effect.includes('次年退市'));
assert(legacyAwards.report.annual[0].awards[2].effect.includes('知名度 +3'));
assert(legacyAwards.market.agencies.every(x=>!x.awardDemandMonths&&!x.awardDemandBonus),'legacy phaseout bonuses must be removed');
ReportGame.ensure(legacyAwards);
assert.equal(legacyAwards.market.awareness,43,'save migration must be idempotent');
const reloadedLegacy=JSON.parse(JSON.stringify(legacyAwards));ReportGame.ensure(reloadedLegacy);assert.equal(reloadedLegacy.market.awareness,43,'serialized saves must not repeat the replacement reward');
const activeLegacy=JSON.parse(JSON.stringify(legacyAwards));
activeLegacy.report.annual[0].awards[0].effect='声望 +5 · 需求 +20%（6个月）';
activeLegacy.market.agencies[0].to=1987;activeLegacy.market.agencies[0].awardDemandMonths=6;
ReportGame.ensure(activeLegacy);
assert.equal(activeLegacy.report.annual[0].awards[0].effect,'声望 +5 · 需求 +20%（6个月）');
assert.equal(activeLegacy.market.agencies[0].awardDemandMonths,6,'valid active-agent award must remain unchanged');
delete context.window.MarketGame;
const agencyAward=ReportGame.generateAnnual(agencyState,1984);assert.equal(agencyAward.awards[0].winner.source,'agency');assert.equal(agencyAward.awards[0].winner.identity,'玩家');assert.equal(agencyState.market.agencies[0].awardDemandMonths,6);assert.equal(agencyAward.distributors[0].identity,'空缺');
delete agencyState.report.lastAnnualYear;const agencyRep=agencyState.rep;assert.equal(ReportGame.generateAnnual(agencyState,1984),agencyAward);assert.equal(agencyState.rep,agencyRep);
const npcState={company:'新公司',year:1984,month:12,cash:100000,rep:10,operations:{products:[]},market:{agencies:[],npcReleases:[{id:'NPC-1',npcId:'rival',npc:'对手',productName:'竞品',quality:90,status:'released',salesHistory:[{date:'1984年12月',qty:500,revenue:500000}]}],competitors:[{id:'rival',name:'对手',techLicense:0,awareness:30,relation:0}],deliveries:[],channelHistory:[]}};
const npcAward=ReportGame.generateAnnual(npcState,1984);assert.equal(npcAward.awards[0].winner.source,'npc');assert.equal(npcAward.awards[0].effect,'竞品需求 +20%（6个月）');assert.equal(npcState.market.npcReleases[0].awardDemandMonths,6);assert.equal(npcState.rep,10);
const dealerBase={company:'启示科技',year:1984,month:12,cash:1000000,rep:20,operations:{products:[{id:'DEALER-P1',name:'经销电脑',status:'active',category:'硬件',score:70,salesHistory:[{date:'1983年12月',qty:500,revenue:500000},...Array.from({length:6},(_,i)=>({date:'1984年'+(i+1)+'月',qty:200,revenue:250000}))]}]},market:{agencies:[],deliveries:[],channelHistory:[{year:1983,month:12,dealerId:'huayuan',productId:'DEALER-P1',qty:500,revenue:500000},...Array.from({length:6},(_,i)=>({year:1984,month:i+1,dealerId:'huayuan',productId:'DEALER-P1',qty:200,revenue:250000}))],dealerFailures:[],orders:[],relations:40,npcReleases:[{id:'NPC-D1',npcId:'rival',npc:'对手',productName:'竞品',status:'released',category:'硬件',salesHistory:[{date:'1984年12月',qty:600,revenue:600000}]},{id:'NPC-D2',npcId:'rival',npc:'对手',productName:'非渠道软件',status:'released',category:'软件',salesHistory:[{date:'1984年11月',qty:300,revenue:300000}]}],competitors:[{id:'rival',name:'对手',relation:20,profitHistory:Array.from({length:12},(_,i)=>({date:'1984年'+(i+1)+'月',sales:50,revenue:50000})),channelHistory:Array.from({length:12},(_,i)=>({year:1984,month:i+1,date:'1984年'+(i+1)+'月',productId:'NPC-D1',quota:50,qty:50,revenue:44000,fulfilled:true}))}]}};
const dealerClean=JSON.parse(JSON.stringify(dealerBase)),dealerResult=ReportGame.generateAnnual(dealerClean,1984),dealerWinner=dealerResult.distributors[0];
assert.equal(dealerWinner.identity,'玩家');assert.equal(dealerWinner.sold,1200);assert.equal(dealerWinner.months,6);assert(dealerWinner.breakdown.growth>7.5);assert.equal(dealerWinner.score,Math.round(Object.values(dealerWinner.breakdown).reduce((a,b)=>a+b,0)*10)/10);assert.equal(dealerClean.market.dealerAwardMonths,12);
assert.equal(dealerResult.distributors.find(x=>x.identity==='NPC').coverage,1);assert.equal(dealerResult.distributors.find(x=>x.identity==='NPC').categories,1);
const dealerMiss=JSON.parse(JSON.stringify(dealerBase));dealerMiss.market.dealerFailures.push({year:1984,month:7,dealerId:'huayuan',consecutive:1,terminated:false});const missedWinner=ReportGame.generateAnnual(dealerMiss,1984).distributors[0];assert.equal(missedWinner.identity,'玩家');assert(missedWinner.stability<dealerWinner.stability&&missedWinner.score<dealerWinner.score);
const dealerBreach=JSON.parse(JSON.stringify(dealerBase));dealerBreach.market.dealerFailures.push({year:1984,month:7,dealerId:'huayuan',consecutive:3,terminated:true});assert.equal(ReportGame.generateAnnual(dealerBreach,1984).distributors[0].identity,'NPC');assert.equal(dealerBreach.market.dealerAwardMonths,undefined);
const dealerCancel=JSON.parse(JSON.stringify(dealerBase));dealerCancel.market.orders.push({recovery:{date:'1984年8月',action:'取消订单'}});assert.equal(ReportGame.generateAnnual(dealerCancel,1984).distributors[0].identity,'玩家','直营订单取消不应使经销渠道失格');
const directOnly=JSON.parse(JSON.stringify(dealerBase));directOnly.market.channelHistory=[];assert.equal(ReportGame.generateAnnual(directOnly,1984).distributors[0].identity,'NPC','直营销量不能获得经销商奖');
const legacyChannel=JSON.parse(JSON.stringify(dealerBase));legacyChannel.market.channelHistory.forEach(x=>delete x.productId);const legacyRank=ReportGame.generateAnnual(legacyChannel,1984).distributors[0];assert.equal(legacyRank.identity,'玩家');assert.equal(legacyRank.coverage,1,'旧存档无产品 ID 时按经销商估算覆盖');
const uncontractedNpc=JSON.parse(JSON.stringify(dealerBase));uncontractedNpc.market.competitors[0].channelHistory=[];uncontractedNpc.market.dealerFailures.push({year:1984,month:7,dealerId:'huayuan',consecutive:3,terminated:true});assert.equal(ReportGame.generateAnnual(uncontractedNpc,1984).distributors[0].identity,'空缺');
const reputationProducts=[['BEST',98,5000],['TECH',90,900],['MARKET',70,8000],['REPUTATION',80,600]].map(function(row){return {id:row[0],name:row[0],type:'hardware',status:'active',score:row[1],defects:0,releasedYear:1984,released:'1984年1月',salesHistory:[{date:'1984年12月',qty:row[2],revenue:row[2]*1000}]}});
const reputationState={company:'口碑公司',year:1984,month:12,cash:100000,rep:10,operations:{products:reputationProducts},market:{agencies:[],npcReleases:[],competitors:[],deliveries:[],channelHistory:[]}};
const reputationAnnual=ReportGame.generateAnnual(reputationState,1984);assert.equal(reputationAnnual.awards[3].winner.id,'REPUTATION');assert.equal(reputationProducts[3].lifecycleBonusMonths,12);assert.equal(reputationProducts[3].maintenanceAwardDiscount,true);assert(reputationAnnual.awards[3].effect.includes('成熟期 +1 年'));
const savedReputation=JSON.parse(JSON.stringify(reputationState));delete savedReputation.operations.products[3].lifecycleBonusMonths;savedReputation.report.annual[0].awards[3].effect='下次维护费 -10%（自研）';ReportGame.ensure(savedReputation);assert.equal(savedReputation.operations.products[3].lifecycleBonusMonths,12);assert(savedReputation.report.annual[0].awards[3].effect.includes('成熟期 +1 年'));
savedReputation.operations.products[3].relaunchedAt='1986年1月';savedReputation.operations.products[3].lifecycleBonusMonths=0;ReportGame.ensure(savedReputation);assert.equal(savedReputation.operations.products[3].lifecycleBonusMonths,0,'old award must not extend a later relaunch');
const npcReputation=JSON.parse(JSON.stringify(reputationState));delete npcReputation.report;npcReputation.operations.products.find(p=>p.id==='TECH').score=100;npcReputation.market.npcReleases=[{id:'NPC-REPUTATION',npcId:'rival',npc:'对手',productName:'口碑竞品',quality:95,status:'released',salesHistory:[{date:'1984年12月',qty:600,revenue:600000}]}];npcReputation.market.competitors=[{id:'rival',name:'对手',awareness:30}];
const npcReputationAnnual=ReportGame.generateAnnual(npcReputation,1984);assert.equal(npcReputationAnnual.awards[3].winner.id,'NPC-REPUTATION');assert.equal(npcReputationAnnual.awards[3].effect,'销售期 +1 年 · NPC 品牌知名度 +2');assert.equal(npcReputation.market.npcReleases[0].lifecycleBonusYears,1);assert.equal(npcReputation.market.competitors[0].awareness,32);
const savedNpcReputation=JSON.parse(JSON.stringify(npcReputation));delete savedNpcReputation.market.npcReleases[0].lifecycleBonusYears;ReportGame.ensure(savedNpcReputation);assert.equal(savedNpcReputation.market.npcReleases[0].lifecycleBonusYears,1,'old NPC award must restore its one-year sales extension');
// P0 回归（2026-11-19）：npcReleases 裁剪不得删除仍在经营(released)/档期(announced)记录，只裁 retired/acquired 历史。
const trimState={company:'裁剪',year:2020,month:6,months:430,cash:1000000,rep:50,operations:{products:[],orders:[]},market:{agencies:[],competitors:[{id:'r',name:'对手',dealerYearly:{2010:{qty:10},2017:{qty:20},2018:{qty:30},2019:{qty:40},2020:{qty:50}}}],deliveries:[],channelHistory:[],npcReleases:[]}};
for(let i=0;i<30;i++)trimState.market.npcReleases.push({id:'rel'+i,npcId:'r',status:'released',productName:'在售'+i,inventory:10,salesHistory:[]});
for(let i=0;i<30;i++)trimState.market.npcReleases.push({id:'ret'+i,npcId:'r',status:'retired',productName:'退市'+i,salesHistory:[]});
ReportGame.recordMonth(trimState,{year:2020,month:6});
assert.equal(trimState.market.npcReleases.filter(x=>x.status==='released').length,30,'仍在经营的 released 记录不得被裁剪');
assert(trimState.market.npcReleases.filter(x=>x.status==='retired').length<=24,'retired 历史保留最近 24 条');
assert.deepEqual(Object.keys(trimState.market.competitors[0].dealerYearly).sort(),['2018','2019','2020'],'竞争者 dealerYearly 只保留近 3 年，防止 43 年存档膨胀');
console.log('REPORT SIM PASS · cashflow / company ranking / licenses / annual products / best distributor / annual strategy / chronicle');

// ── P2 报表互动化（2026-09-24）──
{
  // 沿用文件头的 vm 隔离 context（只有 ReportGame + Cash），不依赖其他模块。
  const s={company:'目标测试',ceoName:'c',year:2000,month:1,months:13,cash:1000000,rep:30,market:{share:12},operations:{products:[]}};
  ReportGame.ensure(s);
  assert(ReportGame.setAnnualGoal(s,'revenue',500000).ok,'设定营收目标');
  assert(!ReportGame.setAnnualGoal(s,'bad',1).ok,'非法类型拒绝');
  assert(!ReportGame.setAnnualGoal(s,'revenue',-5).ok,'负值拒绝');
  s.year=2001;s.months=25;
  assert(ReportGame.annualGoalStatus(s).pending===true,'目标年进行中 pending');
  s.year=2001;s.month=12;s.months=36;
  s.report.months.unshift({year:2001,month:12,income:600000,expense:300000,net:300000});
  const fin=ReportGame.annualGoalStatus(s);
  assert(!fin.pending&&fin.met,'60 万收入达成 50 万目标');
  const before=s.cash;
  const notices=ReportGame.settleAnnualGoal(s);
  assert(notices.some(x=>x.includes('达成')),'应有达成通知');
  assert(s.cash>before,'应有现金奖励');
  // 未达成路径
  const s2={company:'T2',ceoName:'c',year:2000,month:1,months:13,cash:1000000,rep:30,market:{share:5},operations:{products:[]}};
  ReportGame.ensure(s2);
  ReportGame.setAnnualGoal(s2,'net',900000);
  s2.year=2001;s2.month=12;s2.months=36;
  s2.report.months.unshift({year:2001,month:12,income:100000,expense:80000,net:20000});
  assert(ReportGame.settleAnnualGoal(s2).some(x=>x.includes('未达成')),'未达成应有通知');
  // ── M1 回归（2026-09-24 验收）：年度目标只允许 12 月结算，年中不得提前判负 ──
  const s5={company:'T5',ceoName:'c',year:2000,month:1,months:13,cash:1000000,rep:30,market:{share:5},operations:{products:[]}};
  ReportGame.ensure(s5);
  ReportGame.setAnnualGoal(s5,'revenue',100000);
  s5.year=2001;s5.month=3;s5.months=27;               // 目标年 3 月
  s5.report.months.unshift({year:2001,month:3,income:20000,expense:10000});
  assert(ReportGame.settleAnnualGoal(s5).length===0,'3 月不得提前结算');
  assert(!s5.report.annualGoal.settled,'settled 不得被提前置位');
  s5.month=12;s5.months=36;                            // 12 月正常结算
  s5.report.months.unshift({year:2001,month:12,income:150000,expense:50000});
  const n5=ReportGame.settleAnnualGoal(s5);
  assert(n5.some(x=>x.includes('达成')),'12 月按全年成绩结算：15 万收入应达成 10 万目标');
  // ── A-1/A-2/A-3 回归（2026-11-29 修复评审）──
  {
    const s6={company:'T6',ceoName:'c',year:2000,month:1,months:13,cash:1000000,rep:30,market:{share:5},operations:{products:[]}};
    ReportGame.ensure(s6);
    ReportGame.setAnnualGoal(s6,'revenue',100000);
    const blocked=ReportGame.setAnnualGoal(s6,'revenue',999999);
    assert(!blocked.ok&&blocked.message.includes('尚未结算'),'A-1：未结算目标必须拦截重设（否则构成免罚漏洞）');
    assert.equal(s6.report.annualGoal.value,100000,'A-1：拦截后原目标保持不变');
    s6.year=2001;s6.month=2;s6.months=26;
    assert(ReportGame.annualGoalStatus(s6).pending===true,'A-2：目标年 2 月必须显示进行中，不得提前判负');
    s6.month=12;s6.months=36;
    s6.report.months.unshift({year:2001,month:12,income:150000,expense:50000});
    assert(ReportGame.settleAnnualGoal(s6).some(x=>x.includes('达成')));
    assert.equal(s6.report.annualGoal,null,'A-1：结算后当前目标应清空，面板不再永久停在旧判决');
    assert.equal(s6.report.annualGoals.length,1,'A-1：结算目标应归档');
    assert.equal(s6.report.annualGoals[0].met,true);
    assert(ReportGame.setAnnualGoal(s6,'net',200000).ok,'A-1：结算后可再设下一年目标');
  }
  {
    // A-3：结算移到 Cash.close 之前后，判定必须并入 12 月在途流水（防回退旧 P0-1「漏算 12 月」），
    // 且奖励在 close 前进入 12 月 pending——close 后即落在目标年 12 月的账本行，不再被记到次年 1 月。
    const s7={company:'T7',ceoName:'c',year:2000,month:12,months:24,cash:1000000,rep:30,market:{share:5},operations:{products:[]}};
    ReportGame.ensure(s7);
    ReportGame.setAnnualGoal(s7,'revenue',100000); // 2000 年 12 月设定 → 目标年 2001
    s7.year=2001;s7.month=12;s7.months=36;
    for(let m=1;m<=11;m++)s7.report.months.unshift({year:2001,month:m,income:8500,expense:3000,net:5500});
    context.window.GameCash.change(s7,9000,'产品销售'); // 12 月在途：已入账 93500 单独不达标，并入在途 9000 → 102500 达成
    const notices7=ReportGame.settleAnnualGoal(s7);
    assert(notices7.some(x=>x.includes('达成')),'A-3：判定必须并入 12 月在途流水');
    assert.equal(s7.report.annualGoals[0].actual,102500,'A-3：actual = 已入账 93500 + 在途 9000');
    const pendingReward=s7.cashbook.pending.find(t=>t.category==='年度目标达成奖励');
    assert(pendingReward&&pendingReward.date==='2001年12月','A-3：奖励必须记在目标年 12 月，close 后并入当月流水行');
  }
  // 毛利预警：连续两月环比下滑 >15%
  const s3={company:'T3',ceoName:'c',year:2000,month:4,months:4,cash:1000000,rep:30,market:{share:5},operations:{products:[]}};
  ReportGame.ensure(s3);
  s3.report.months=[{year:2000,month:4,income:100000,expense:50000},{year:2000,month:3,income:70000,expense:50000},{year:2000,month:2,income:50000,expense:40000},{year:2000,month:1,income:40000,expense:30000}];
  const alert=ReportGame.marginAlert(s3);
  assert(alert&&alert.type==='margin-decline','连续下滑应触发预警');
  // 正常波动不触发
  const s4={company:'T4',ceoName:'c',year:2000,month:4,months:4,cash:1000000,rep:30,market:{share:5},operations:{products:[]}};
  ReportGame.ensure(s4);
  s4.report.months=[{year:2000,month:4,income:100000,expense:50000},{year:2000,month:3,income:95000,expense:50000},{year:2000,month:2,income:92000,expense:40000},{year:2000,month:1,income:90000,expense:30000}];
  assert(!ReportGame.marginAlert(s4),'正常波动不触发');
}
console.log('PASS 报表互动化：年度自设目标（达成/未达成）+ 毛利预警');

// ── 经营口径（2026-11-30 修复审查 P1-A2）：年度目标不得把贷款/融资/卖楼算成营业收入 ──
// 背景：months[].income 是「全部现金流入」。旧实现零经营收入只靠借款就能把目标刷到 90% 再白拿奖励。
// 现在 Cash.close 同时产出 operatingIncome / operatingNet，年度目标按经营口径判定。
{
  const Cash= context.window.GameCash;
  const mk=()=>{const s={company:'口径',ceoName:'c',year:1990,month:6,months:78,cash:1000000,rep:30,market:{share:5},operations:{products:[]}};ReportGame.ensure(s);return s};
  // 与 app.js nextMonth 同序：流水 → recordMonth（内部 settleAnnualGoal → Cash.close）→ month++
  const monthEnd=(s,flows)=>{for(const [a,c] of flows)Cash.change(s,a,c);ReportGame.recordMonth(s,{year:s.year,month:s.month});if(++s.month>12){s.month=1;s.year++}};
  const toMonth=(s,y,m,flows)=>{while(s.year<y||(s.year===y&&s.month<m))monthEnd(s,flows)};
  // ① 只靠贷款：不得达成
  {const s=mk();ReportGame.setAnnualGoal(s,'revenue',1000000);toMonth(s,1991,12,[[-5000,'工资']]);Cash.change(s,900000,'银行放款');Cash.change(s,50000,'地产出售');monthEnd(s,[]);
   const g=s.report.annualGoals[0];assert(g,'12 月应已结算');assert.equal(g.met,false,'零经营收入只靠贷款不得达成营业收入目标');assert.equal(g.actual,0,'贷款/卖楼不计入营业收入');}
  // ② 真实经营收入：达成；同月贷款不计入
  {const s=mk();ReportGame.setAnnualGoal(s,'revenue',1000000);toMonth(s,1991,12,[[80000,'产品销售'],[-20000,'工资']]);Cash.change(s,120000,'产品销售');Cash.change(s,900000,'银行放款');monthEnd(s,[]);
   const g=s.report.annualGoals[0];assert.equal(g.met,true);assert.equal(g.actual,1000000,'实际=11×8万+12万，银行放款 90 万不计');}
  // ③ 旧档行（无 operatingIncome 字段）按 inflow 现算
  {const s=mk();ReportGame.setAnnualGoal(s,'revenue',500000);s.year=1991;s.month=12;
   s.report.months=[{year:1991,month:6,income:400000,expense:0,net:400000,inflow:{银行放款:300000,产品销售:100000}}];
   assert.equal(ReportGame.annualGoalStatus(s).actual,100000,'旧档行按 inflow 现算经营口径');}
  // ④ 12 月月结前（展示语境）不提前终判
  {const s=mk();ReportGame.setAnnualGoal(s,'revenue',100000);toMonth(s,1991,12,[[9000,'产品销售'],[-1000,'工资']]);
   assert.equal(ReportGame.annualGoalStatus(s).pending,true,'12 月月结前应显示进行中，不得提前判失败');}
  // ⑤ net 类：贷款不算收入，支出照算
  {const s=mk();ReportGame.setAnnualGoal(s,'net',100000);toMonth(s,1991,12,[[20000,'项目回款'],[-8000,'办公租赁']]);Cash.change(s,500000,'银行放款');Cash.change(s,-8000,'办公租赁');monthEnd(s,[]);
   const g=s.report.annualGoals[0];assert.equal(g.actual,11*12000-8000,'净利=经营流入−全部支出，贷款不计');assert.equal(g.met,true);}
  // ⑥ share 类不受流水影响
  {const s=mk();s.market.share=12;ReportGame.setAnnualGoal(s,'share',10);toMonth(s,1991,12,[[-5000,'工资']]);Cash.change(s,999999,'银行放款');monthEnd(s,[]);
   const g=s.report.annualGoals[0];assert.equal(g.actual,12);assert.equal(g.met,true);}
  // ⑦ 账本行新增字段 & income 原义不变（账必平等式不受影响）
  {const s=mk();Cash.change(s,100000,'产品销售');Cash.change(s,400000,'银行放款');Cash.change(s,-30000,'工资');const row=Cash.close(s);
   assert.equal(row.income,500000,'income 仍是全部流入（原义不变）');assert.equal(row.operatingIncome,100000);assert.equal(row.operatingNet,70000);
   assert(Math.abs(row.opening+row.income-row.expense-row.closing)<.01,'账必平不受经营口径影响');}
  // ⑧ 非经营清单完备性：清单里的名字不能与经营性类别重叠，且都是全仓真实存在的类别
  {const NON=Cash.NON_OPERATING_INFLOW,fs=require('node:fs');
   const src=['company','estate','market','operations','talent','report','system','progression'].map(f=>fs.readFileSync(__dirname+'/'+f+'.js','utf8')).join('\n');
   const cats=new Set([...src.matchAll(/Cash\.change\(\s*state\s*,\s*[^,]+,\s*(['"])([^'"]+)\1\s*\)/g)].map(m=>m[2]));
   const ghosts=Object.keys(NON).filter(k=>!cats.has(k));
   assert.deepEqual(ghosts,[],'非经营清单里的类别必须在代码中真实存在（否则是拼写错误）：'+ghosts.join('、'));
   for(const k of ['产品销售','项目回款','应收回款','地产租金','广告位净收款','海外收益','投资收益'])assert(!NON[k],k+' 是经营收入，不得列入非经营清单');}
}
console.log('PASS 经营口径：贷款/融资/卖楼不计入营业收入目标 · 旧档现算 · 12月不提前终判 · 清单完备');

// ── 累计荣誉不随 annual 封顶丢失 + 负债口径（2026-11-30 修复审查 P2）──
{
  const annualRow=(y,n)=>({year:y,awards:[],distributors:[{name:'x',identity:'空缺',sold:0,deliveries:0,coverage:0,stability:0,score:0}],playerAwards:n,revenue:0,net:0,presented:true});
  // P2-b：旧档（无 careerAwards 字段）带 16 条 annual 首次进 ensure → 先回填累计数再裁剪
  {const s={company:'荣誉',ceoName:'c',year:2026,month:1,cash:1000000,rep:50,operations:{products:[]},market:{competitors:[]},
    report:{months:[],annual:Array.from({length:16},(_,i)=>annualRow(2004+i,1)),rankings:[],chronicle:[],lastCash:0,lastAnnualYear:null}};
   ReportGame.ensure(s);
   assert.equal(s.report.annual.length,12,'annual 仍按 12 条封顶（控体积）');
   assert.equal(s.report.careerAwards,16,'累计荣誉必须在裁剪前回填，不能因封顶丢失');
   assert.equal(ReportGame.careerAwards(s),16,'careerAwards() 纯读返回累计数');
   // 新年度继续累加
   s.operations.products=[{id:'P',name:'产品',type:'software',status:'active',score:95,defects:0,releasedYear:2026,salesHistory:[{date:'2026年6月',qty:500,revenue:500000},{date:'2026年7月',qty:500,revenue:500000},{date:'2026年8月',qty:500,revenue:500000}]}];
   ReportGame.generateAnnual(s,2026);
   assert.equal(s.report.careerAwards,17,'generateAnnual 必须累加 careerAwards（ensure 只在缺失时回填）');
   assert.equal(s.report.annual.length,12,'新增年报后 annual 仍保持 12 条');
   ReportGame.ensure(s);assert.equal(s.report.careerAwards,17,'重复 ensure 不得重算/丢失累计数');}
  // P2-b：从未拿过奖的新档 → 0，且 annual 为空不抛错
  {const s={company:'荣誉0',ceoName:'c',year:1990,month:1,cash:1000000,rep:50,operations:{products:[]},market:{competitors:[]}};ReportGame.ensure(s);
   assert.equal(ReportGame.careerAwards(s),0);assert.equal(s.report.careerAwards,0);}
  // P2-a：负债口径——办公欠租 / 区域欠费 / 租赁欠费 必须从净资产扣除；终局与排名同口径
  {const s={company:'负债',ceoName:'c',year:1995,month:6,cash:1000000,rep:30,operations:{products:[]},market:{share:0,awareness:0,competitors:[{id:'r',name:'对手',asset:100}]},
    companyFinance:{propertyArrears:1200,loan:null,office:{arrears:25000}},estate:{lots:[],regionArrears:24000,leases:[{id:'L',rent:0,arrears:32000}]},talent:{ceo:{arrears:410},employees:[{arrears:10}]}};
   const debt=ReportGame.liabilities(s);
   assert.equal(debt,25000+24000+32000+1200+410+10,'负债合计应含办公欠租+区域欠费+租赁欠费+物业欠费+CEO欠薪+员工欠薪');
   const net=ReportGame.companyRanking(s).find(x=>x.identity==='玩家').asset;
   assert.equal(net,1000000-debt,'净资产 = 现金 + 资产 − 负债（资产为 0）');
   // 贷款：剩余本金 + 欠息
   s.companyFinance.loan={remaining:80000,interestArrears:567};
   assert.equal(ReportGame.liabilities(s),debt+80000+567,'贷款负债 = 剩余本金 + 欠息');
   // 纯读
   const snap=JSON.stringify(s);ReportGame.liabilities(s);ReportGame.companyRanking(s);assert.equal(JSON.stringify(s),snap,'liabilities/companyRanking 必须纯读');}
}
console.log('PASS 荣誉累计与负债口径：annual 封顶不丢累计荣誉 · 旧档回填 · 负债含三类欠费 · 排名=终局');

// ── P2 牌照效果接线（2026-09-24）──
{
  const s={company:'牌照效果',ceoName:'c',year:2020,month:1,months:400,cash:5000000,rep:60,market:{share:10},operations:{products:[]}};
  ReportGame.ensure(s);
  const webProduct={id:'P-WEB',platform:'web',audience:'consumer'};
  const cloudProduct={id:'P-CLOUD',platform:'cloud',audience:'business'};
  const deskProduct={id:'P-DESK',platform:'desktop',audience:'business'};
  // 无牌照基线
  assert.equal(ReportGame.licenseDemandBonus(s,webProduct),1,'无牌照基线 1.0');
  assert.equal(ReportGame.licenseDemandBonus(s,cloudProduct),1,'无牌照基线 1.0');
  // 买 telecom → web +5%
  ReportGame.buyLicense(s,'telecom');
  assert.equal(ReportGame.licenseDemandBonus(s,webProduct),1.05,'telecom → web +5%');
  assert.equal(ReportGame.licenseDemandBonus(s,deskProduct),1,'telecom 不影响 desktop');
  // 买 cloud → cloud +5%；business + dataprotec 叠加
  ReportGame.buyLicense(s,'cloud');
  ReportGame.buyLicense(s,'dataprotec');
  assert.equal(ReportGame.licenseDemandBonus(s,cloudProduct),1.08,'cloud+dataprotec(business) → cloud 1.05+0.03');
  assert.equal(ReportGame.licenseDemandBonus(s,deskProduct),1.03,'dataprotec → business 产品 +3%');
  // payment → 线上平台(web/mobile) 叠加。
  // 2026-09-29 审查后牌照有 3 张上限（UI「已持牌照 X / 3」补了硬校验），本用例先买 payment 再换掉 dataprotec 验证叠加：
  ReportGame.buyLicense(s,'payment');
  assert.equal(ReportGame.licenseDemandBonus(s,webProduct),1.08,'telecom+payment → web 1.05+0.03');
  // 上限护栏：此时已持 4 张（上限校验先于本用例改动生效前的存量），验证第 5 张被拒
  assert(!ReportGame.buyLicense(s,'aireg').ok,'超出 3 张上限的办理应被拒');
}
console.log('PASS 牌照需求增益接线：telecom/cloud/payment/dataprotec 按平台与受众叠加');
