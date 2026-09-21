const assert=require('node:assert/strict');
global.window=global;
for(const module of ['history','progression','report','estate','operations','market','company','talent'])require('./'+module+'.js');
function fresh(){
  const state={version:2,company:'回归科技',year:1984,month:1,months:0,cash:1000000,rep:20};
  for(const game of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame,ReportGame,ProgressionGame])game.ensure(state);
  return state;
}

// The generic payment action must also accept goods that already arrived.
const procurement=fresh();
assert(OperationsGame.order(procurement,'chip','chuangke',10).ok);
const purchase=procurement.operations.orders[0],stock=procurement.operations.inventory.chip;
purchase.monthsLeft=1;purchase.resolvedRisk=true;procurement.cash=0;
OperationsGame.settleMonth(procurement);
assert.equal(purchase.status,'payment_due');
const originalTotal=purchase.total,penalty=Math.ceil(purchase.balance*.03);
assert(OperationsGame.deferOrderPayment(procurement,purchase.id).ok);
assert.equal(purchase.total,originalTotal+penalty);
assert.equal(purchase.paid+purchase.balance,purchase.total);
assert(!OperationsGame.deferOrderPayment(procurement,purchase.id).ok);
OperationsGame.settleMonth(procurement);
assert.equal(purchase.status,'payment_due');
procurement.cash=100000;
const balance=purchase.balance;
assert(OperationsGame.prepayOrderBalance(procurement,purchase.id).ok);
assert.equal(procurement.cash,100000-balance);
assert.equal(procurement.operations.inventory.chip,stock+10);
assert.equal(procurement.operations.receipts[0].total,originalTotal+penalty);
assert.equal(procurement.operations.receipts[0].hadException,false,'买方延付不能变成供货异常');
assert.equal(OperationsGame.supplierPerformance(procurement,'chuangke').exceptionRate,0);
assert.equal(OperationsGame.supplierPerformance(procurement,'chuangke').cleanDeliveryRate,100);
assert(!OperationsGame.prepayOrderBalance(procurement,purchase.id).ok);
assert.equal(procurement.operations.inventory.chip,stock+10);

// Unresolved supply exceptions cannot masquerade as in-transit prepayments.
// Deferring payment preserves genuine supply incidents, including across a save/load.
const delayedSupply=fresh();assert(OperationsGame.order(delayedSupply,'chip','chuangke',10).ok);
const delayed=delayedSupply.operations.orders[0];delayed.riskRoll=99;OperationsGame.settleMonth(delayedSupply);
assert.equal(delayed.status,'exception');assert(OperationsGame.resolveOrderException(delayedSupply,delayed.id,'expedite').ok);
delayedSupply.cash=0;OperationsGame.settleMonth(delayedSupply);assert.equal(delayed.status,'payment_due');
assert(OperationsGame.deferOrderPayment(delayedSupply,delayed.id).ok);assert.equal(delayed.hadException,true);
const resumedSupply=JSON.parse(JSON.stringify(delayedSupply));resumedSupply.cash=100000;OperationsGame.settleMonth(resumedSupply);
assert.equal(resumedSupply.operations.receipts[0].hadException,true);
assert.equal(OperationsGame.supplierPerformance(resumedSupply,'chuangke').exceptionRate,100,'真正供货异常不会被买方延期抹掉');
for(const action of ['expedite','switch','reschedule']){
 const s=fresh();assert(OperationsGame.order(s,'chip','chuangke',11).ok);const p=s.operations.orders[0];p.riskRoll=99;OperationsGame.settleMonth(s);assert.equal(p.status,'exception');
 const before=JSON.stringify(s),q=OperationsGame.payablePreview(s,p.id,'pay');assert(!q.ok);assert(q.blockedByException);
 assert(!OperationsGame.prepayOrderBalance(s,p.id).ok);assert(!OperationsGame.payOrderBalance(s,p.id).ok);assert(!OperationsGame.deferOrderPayment(s,p.id).ok);assert.equal(JSON.stringify(s),before,'异常未解除不能扣款或改变订单');
 for(const invalid of ['constructor','__proto__','missing']){assert(!OperationsGame.resolveOrderException(s,p.id,invalid).ok);assert.equal(JSON.stringify(s),before);}
 const choice=OperationsGame.orderExceptionPreview(s,p.id,action),total=p.total,paid=p.paid,balance=p.balance,cash=s.cash;
 assert(OperationsGame.resolveOrderException(s,p.id,action).ok);assert.equal(s.cash,cash-choice.cost);assert.equal(p.total,total);assert.equal(p.paid,paid);assert.equal(p.balance,balance);
 const resolved=JSON.stringify(s);assert(!OperationsGame.resolveOrderException(s,p.id,action).ok);assert.equal(JSON.stringify(s),resolved);
 assert(OperationsGame.prepayOrderBalance(s,p.id).ok);assert.equal(s.cash,cash-choice.cost-balance);assert.equal(s.operations.inventory.chip,0);
 const loaded=JSON.parse(JSON.stringify(s));for(let i=0;i<choice.delivery;i++)OperationsGame.settleMonth(loaded);assert.equal(loaded.operations.inventory.chip,11);assert.equal(loaded.operations.receipts.length,1);assert.equal(loaded.operations.receipts[0].total,total);assert.equal(loaded.cash,s.cash);
 OperationsGame.settleMonth(loaded);assert.equal(loaded.operations.inventory.chip,11);assert.equal(loaded.operations.receipts.length,1);assert(!OperationsGame.prepayOrderBalance(loaded,p.id).ok);
}
const prepaidException=fresh();assert(OperationsGame.order(prepaidException,'chip','chuangke',10).ok);const prepaid=prepaidException.operations.orders[0];assert(OperationsGame.prepayOrderBalance(prepaidException,prepaid.id).ok);prepaid.riskRoll=99;OperationsGame.settleMonth(prepaidException);assert.equal(prepaid.status,'exception');const prepaidCash=prepaidException.cash;assert(OperationsGame.resolveOrderException(prepaidException,prepaid.id,'reschedule').ok);OperationsGame.settleMonth(prepaidException);OperationsGame.settleMonth(prepaidException);assert.equal(prepaidException.operations.inventory.chip,10);assert.equal(prepaidException.cash,prepaidCash,'已提前付清的异常单解决后不再扣尾款');

// Promotions and NPC learning survive the next employee normalization/load.
// Quality communication must not charge for capped or missing customer effects.
const cappedContact=fresh();cappedContact.operations.qualityIncident={id:'Q-cap',productId:'P-cap'};cappedContact.market.relations=100;cappedContact.market.satisfaction=100;
const cappedBefore=JSON.stringify(cappedContact);
assert(!OperationsGame.contactQualityCustomers(cappedContact).ok,'客户指标已满时不应收取无效沟通费');
assert.equal(JSON.stringify(cappedContact),cappedBefore);
for(const scenario of [{relations:99,satisfaction:100,relationGain:1,satisfactionGain:0},{relations:120,satisfaction:98,relationGain:0,satisfactionGain:1},{relations:70,satisfaction:80,relationGain:2,satisfactionGain:1}]){
 const s=fresh();s.operations.qualityIncident={id:'Q-communication',productId:'P-test'};Object.assign(s.market,{relations:scenario.relations,satisfaction:scenario.satisfaction,orders:[{productKey:'o:P-test',status:'open'},{productKey:'o:P-test',status:'overdue'},{productKey:'o:P-test',status:'cancelled'},{productKey:'o:P-test',status:'delivered'},{productKey:'o:P-other',status:'open'},{productKey:'a:P-test',status:'open'}]});
 const before=JSON.stringify(s),q=OperationsGame.qualityContactPreview(s);assert(q.ok);assert.equal(q.orders,2);assert.equal(JSON.stringify(s),before,'沟通预览只读');
 const cash=s.cash,result=OperationsGame.contactQualityCustomers(s);assert(result.ok);assert.equal(s.cash,cash-2000);assert.equal(s.market.relations,scenario.relations+scenario.relationGain);assert.equal(s.market.satisfaction,scenario.satisfaction+scenario.satisfactionGain);assert(result.message.includes('客户关系 +'+scenario.relationGain));assert(s.operations.qualityIncident,'沟通不消除生产异常');
 const saved=JSON.parse(JSON.stringify(s)),snapshot=JSON.stringify(saved);assert(!OperationsGame.contactQualityCustomers(saved).ok);assert.equal(JSON.stringify(saved),snapshot,'读档不能重复领取沟通收益');
}
for(const reason of ['cash','missingMarket','missingIncident']){const s=fresh();s.operations.qualityIncident={id:'Q-block'};if(reason==='cash')s.cash=1999;if(reason==='missingMarket')delete s.market;if(reason==='missingIncident')s.operations.qualityIncident=null;const before=JSON.stringify(s);assert(!OperationsGame.contactQualityCustomers(s).ok);assert.equal(JSON.stringify(s),before);}
const people=fresh();
assert.equal(people.staff,0);
assert(TalentGame.hire(people,'C01').ok);
assert(TalentGame.hireOrdinary(people,'研发部').ok);
const employee=people.talent.employees.find(e=>e.name==='吴昊');
assert(TalentGame.promote(people,employee.id).ok);
assert.equal(employee.level,2);
assert.equal(employee.role,'高级工程师');
const abilities=people.talent.employees.map(e=>e.ability);
assert(MarketGame.acceptCommission(people,'exchange').ok);
assert(MarketGame.completeCommission(people).ok);
const loaded=JSON.parse(JSON.stringify(people));TalentGame.ensure(loaded);
assert.deepEqual(loaded.talent.employees.map(e=>e.ability),abilities.map(n=>Math.min(100,n+2)));
assert.equal(loaded.ability,Math.round(loaded.talent.employees.reduce((n,e)=>n+e.ability,0)/2));
const noTeam=fresh();noTeam.companyFinance.governance.pending.push({id:'REQ-test-no-team',key:'research',title:'研发设备专项投入',type:'资金划拨',department:'研发部',requester:'研发负责人',amount:60000,risk:'高',effect:'研发团队能力 +2',status:'pending',created:'1984年1月',expires:3});const researchRequest=noTeam.companyFinance.governance.pending.find(r=>r.key==='research'),startCash=noTeam.cash;
assert(!CompanyGame.resolveGovernance(noTeam,researchRequest.id,'approve').ok);
assert.equal(noTeam.cash,startCash);assert.equal(noTeam.ability,0);
people.companyFinance.governance.pending.push({id:'REQ-test-research',key:'research',title:'研发设备专项投入',type:'资金划拨',department:'研发部',requester:'研发负责人',amount:60000,risk:'高',effect:'研发团队能力 +2',status:'pending',created:'1984年1月',expires:3});
const request=people.companyFinance.governance.pending.find(r=>r.key==='research');
const beforeResearch=people.talent.employees.map(e=>e.ability);
assert(CompanyGame.resolveGovernance(people,request.id,'approve').ok);TalentGame.ensure(people);
assert.deepEqual(people.talent.employees.map(e=>e.ability),beforeResearch.map(n=>Math.min(100,n+2)));
people.year=1992;people.cash=1000000;
let successfulIntel;
for(let month=0;month<100&&!successfulIntel;month++){
  people.months=month;const preview=MarketGame.competitionActionPreview(people,'xinghe','intelligence');
  if(preview.ok&&preview.roll<preview.chance)successfulIntel=preview;
}
assert(successfulIntel);
const beforeIntel=people.talent.employees.map(e=>e.ability);
assert(MarketGame.executeCompetitionAction(people,'xinghe','intelligence').success);
TalentGame.ensure(people);
assert.deepEqual(people.talent.employees.map(e=>e.ability),beforeIntel.map(n=>Math.min(100,n+5)));

// Contracted volume is not multiplied by consumer demand or marketing buffs.
const channel=fresh();
channel.operations.products.push({id:'fixed',name:'办公软件',type:'software',status:'active',score:80,review:{total:32},inventory:100,price:1000,sold:0,revenue:0,conceptDemand:2,marketFit:130,launchDemand:122,launchDemandMonths:2});
channel.market.store.strategy='pause';
assert(MarketGame.signDealer(channel,'huayuan').ok);
MarketGame.settleMonth(channel);
assert.equal(channel.operations.products[0].inventory,92);
assert.equal(channel.market.dealers[0].sold,8);
assert.equal(channel.market.dealers[0].lastRevenue,6240);
channel.market.dealers[0].monthsLeft=24;
for(let i=1;i<=12;i++){
  channel.year=1984+Math.floor(i/12);channel.month=i%12+1;channel.months=i;
  channel.operations.products[0].inventory=100;MarketGame.settleMonth(channel);
}
assert.equal(channel.operations.products[0].salesHistory.length,13);
assert.equal(ReportGame.generateAnnual(channel,1984).distributors.find(p=>p.identity==='玩家').sold,96);

// Awards use the selected year's records and actual releases, never lifetime sales.
const awards=fresh();awards.year=1985;awards.month=1;awards.months=12;
awards.operations.products=[
  {id:'past',name:'兼容机',released:'1984年1月',score:90,sold:99999,revenue:99999999,salesHistory:[{date:'1984年1月',qty:8,revenue:10000},{date:'1984年2月',qty:8,revenue:10000},{date:'1984年3月',qty:8,revenue:10000},{date:'1985年1月',qty:900,revenue:900000}]},
  {id:'future',name:'次年新品',released:'1985年1月',score:100,sold:99999,revenue:99999999}
];
awards.market.npcReleases=[
  {id:'npc-real',npc:'星河电子',npcId:'xinghe',productName:'星河微机',status:'released',releasedYear:1984,releaseMonth:3,quality:80,salesHistory:[{date:'1984年12月',qty:500,revenue:500000}]},
  {id:'npc-future',npc:'星河电子',productName:'未来新品',status:'announced',targetMonth:13}
];
const annual=ReportGame.generateAnnual(awards,1984),winners=annual.awards.map(a=>a.winner);
assert(winners.some(p=>p.id==='past'&&p.sold===24&&p.revenue===30000));
assert(winners.some(p=>p.id==='npc-real'&&p.sold===500));
assert(!winners.some(p=>p.id==='future'||p.id==='npc-future'));
assert(winners.some(p=>p.identity==='空缺'));
assert(!annual.distributors.some(p=>p.identity==='玩家'));
assert(ReportGame.generateAnnual(fresh(),1984).awards.every(a=>a.winner.identity==='空缺'));
const emptyAwards=ReportGame.generateAnnual(fresh(),1984);
assert.equal(emptyAwards.distributors[0].identity,'空缺');
assert.equal(emptyAwards.playerAwards,0);
const dormant=fresh();dormant.year=1985;
dormant.operations.products=[{id:'old',name:'停销产品',released:'1984年1月',score:100,sold:99999}];
assert(ReportGame.generateAnnual(dormant,1985).awards.every(a=>a.winner.identity==='空缺'));
console.log('AUDIT REGRESSION PASS · payable arrival / deferred fee / promotion / persistent NPC learning / fixed dealer quota / annual real-product records');
