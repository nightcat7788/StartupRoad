const assert=require('node:assert/strict');
global.window=global;
require('./estate.js');
require('./company.js');

// An unanswered expansion request must not turn a fixed lease into perpetual rent.
for(const decision of [null,'invest','decline']){
  let s={year:2000,month:1,cash:1000000,rep:30};EstateGame.ensure(s);
  Object.assign(EstateGame.find(s,'A-03'),{name:'合同到期测试楼',use:'retail',style:'glass',floors:1});
  assert(EstateGame.listForRent(s,'A-03',1,'market').ok);
  EstateGame.unitAt(EstateGame.find(s,'A-03'),1).listing.chance=100;
  EstateGame.settleMonth(s);assert.equal(s.cash,1000000,'签约月不提前收租');EstateGame.unitAt(EstateGame.find(s,'A-03'),1).tenant.noAutoRenew=true;EstateGame.unitAt(EstateGame.find(s,'A-03'),1).tenant.noClose=true;// 验证到期与扩租处理：豁免生态随机（自动续约/倒闭，2026-09-26 新机制）
  const duration=decision==='invest'?18:decision==='decline'?15:12;
  for(let i=1;i<=duration;i++){
    const lot=EstateGame.find(s,'A-03');lot.condition=100;s.months=i;
    EstateGame.settleMonth(s);
    if(i===3){const u=EstateGame.unitAt(lot,1);assert(u.tenant.expansion);if(decision){assert(EstateGame.resolveTenantExpansion(s,'A-03',1,decision,u.tenant.id).ok);assert(!EstateGame.resolveTenantExpansion(s,'A-03',1,decision,u.tenant.id).ok)}}
    if(i===11)s=JSON.parse(JSON.stringify(s));
  }
  const lot=EstateGame.find(s,'A-03'),unit=EstateGame.unitAt(lot,1);
  assert(!unit.tenant,'原租期或明确续期结束后必须退出，未处理扩租不延长');assert.equal(unit.selfUse,false);
  assert.equal(s.estate.tenantHistory.filter(x=>x.type==='租约到期').length,1);
  const expected=decision==='invest'?3*3000+15*3300-6000:duration*3000;
  assert.equal(s.cash,1000000+expected);const cash=s.cash;
  EstateGame.settleMonth(s);assert.equal(s.cash,cash);assert.equal(EstateGame.tenantIncome(s,true),0);
  assert(!EstateGame.resolveTenantExpansion(s,'A-03',1,'invest').ok);
  assert.equal(s.estate.tenantHistory.filter(x=>x.type==='租约到期').length,1);
}
for(const remaining of [0,-1]){
  const s={year:2000,month:1,cash:1000000,estate:{lots:[{id:'A-03',name:'历史楼宇',owner:'player',use:'rnd',floors:1,units:[{floor:1,tenant:{id:'OLD',name:'历史租户',rent:2800,monthsLeft:remaining,monthsHeld:11,expansion:{cost:5600}}}]}]}};
  assert.equal(EstateGame.tenantIncome(s,true),0,'已到期存档不计入应收预测');
  assert(!EstateGame.resolveTenantExpansion(s,'A-03',1,'invest','OLD').ok,'过期申请不能复活租约');
  EstateGame.settleMonth(s);assert.equal(s.cash,1000000);assert(!EstateGame.unitAt(EstateGame.find(s,'A-03'),1).tenant);
}
{
  const tenant={id:'NEW',name:'新租户',rent:3000,monthsLeft:9,monthsHeld:3,expansion:{cost:6000}},s={year:2000,month:1,cash:1000000,rep:30,estate:{lots:[{id:'A-03',owner:'player',use:'retail',floors:1,units:[{floor:1,tenant:tenant}]}]}};
  assert(!EstateGame.resolveTenantExpansion(s,'A-03',1,'invest','OLD').ok,'旧确认框不能处理同一楼层的新合同');assert.equal(s.cash,1000000);assert.equal(tenant.monthsLeft,9);
  const lot=EstateGame.find(s,'A-03');lot.owner='npc';assert(!EstateGame.resolveTenantExpansion(s,'A-03',1,'decline','NEW').ok,'非自有楼宇不能替业主续租');
}

// Floor operation is exclusive: vacant, self-use, listed or rented.
for(const mode of ['tenant','listing']){
  const unit={floor:1};unit[mode]=mode==='tenant'?{name:'租户',rent:1800,monthsLeft:1,monthsHeld:4,expansionHandled:true,noAutoRenew:true,noClose:true}:{planId:'market',rent:1800,chance:0};
  const s={year:2000,month:1,cash:1000000,estate:{lots:[{id:'A-03',owner:'player',use:'rnd',floors:1,floorUses:['mixed'],units:[unit]}]}};
  assert.equal(EstateGame.researchBonus(s),0,'出租或挂牌楼层不能重复提供自用研发加成');
  assert.equal(EstateGame.officeCapacityBonus(s),0,'出租或挂牌楼层不能重复提供公司工位');
  assert(!EstateGame.setFloorSelfUse(s,'A-03',1,true).ok,'不能直接抢占租户或挂牌楼层');
  if(mode==='listing')assert(EstateGame.cancelListing(s,'A-03',1).ok);else EstateGame.settleMonth(s);
  const loaded=JSON.parse(JSON.stringify(s));EstateGame.ensure(loaded);
  assert.equal(EstateGame.unitAt(EstateGame.find(loaded,'A-03'),1).selfUse,false,'到期或撤牌后读档仍空置');
  assert.equal(EstateGame.officeCapacityBonus(loaded),0);
  assert(EstateGame.setFloorSelfUse(loaded,'A-03',1,true).ok);assert.equal(EstateGame.officeCapacityBonus(loaded),4);assert.equal(EstateGame.researchBonus(loaded),.06);
  loaded.talent={employees:Array.from({length:13},()=>({dept:'研发部'}))};const before=loaded.cash;
  assert(!EstateGame.setFloorSelfUse(loaded,'A-03',1,false).ok,'停止自用不能挤掉在岗员工');
  assert(!EstateGame.listForRent(loaded,'A-03',1,'low').ok,'挂牌入口必须复核同一容量限制');
  assert.equal(loaded.cash,before);assert.equal(EstateGame.officeCapacityBonus(loaded),4);
  loaded.talent.employees.pop();assert(EstateGame.listForRent(loaded,'A-03',1,'low').ok);
  assert.equal(EstateGame.officeCapacityBonus(loaded),0);assert.equal(EstateGame.researchBonus(loaded),0);
  assert.equal(EstateGame.saleQuote(loaded,'A-03').capacityLost,0,'出售报价只扣实际自用容量');
}
for(const use of ['hq','rnd']){
  const s={year:2000,month:1,cash:1000000};EstateGame.ensure(s);
  assert(EstateGame.build(s,'A-03',use,'stone').ok);
  const lot=EstateGame.find(s,'A-03');lot.construction.changeResolved=true;lot.construction.monthsLeft=1;
  EstateGame.settleMonth(s);assert.equal(lot.units[0].selfUse,false,'新竣工楼层先空置');
  assert.equal(EstateGame.officeCapacityBonus(s),0);assert.equal(EstateGame.researchBonus(s),0);
  assert(EstateGame.setFloorSelfUse(s,'A-03',1,true).ok);
  assert.equal(EstateGame.officeCapacityBonus(s),use==='hq'?10:0);assert.equal(EstateGame.researchBonus(s),use==='rnd'?.12:0);
  const loaded=JSON.parse(JSON.stringify(s));EstateGame.ensure(loaded);assert.equal(EstateGame.unitAt(EstateGame.find(loaded,'A-03'),1).selfUse,true);
  assert(!EstateGame.setFloorSelfUse(s,'A-03',1,true).ok,'重复操作不重复记录');
  assert(!EstateGame.setFloorSelfUse(s,'A-03',99,true).ok);assert(!EstateGame.setFloorSelfUse(s,'A-02',1,true).ok);
}

{
  const s={year:2000,month:1,cash:2000000,rep:30,talent:{employees:Array.from({length:13},()=>({dept:'研发部'}))},estate:{lots:[{id:'A-03',owner:'player',use:'rnd',floors:1,floorUses:['mixed']}]}};
  EstateGame.ensure(s);CompanyGame.ensure(s);assert.equal(EstateGame.officeCapacityBonus(s),4,'旧档未标记的自用楼层保留原贡献');
  const o=s.companyFinance.office;o.plan='growth';o.deposit=36000;assert(CompanyGame.scheduleOfficeMove(s,'startup').ok);
  assert(EstateGame.floorUseQuote(s,'A-03',1,false).moveWarning.includes('仅剩 12 个工位'));
  assert(EstateGame.setFloorSelfUse(s,'A-03',1,false).ok);
  CompanyGame.settleMonth(s);CompanyGame.settleMonth(s);assert.equal(o.plan,'growth');assert.equal(o.pending.monthsLeft,1);assert.equal(s.talent.employees.length,13);
  const unit=EstateGame.unitAt(EstateGame.find(s,'A-03'),1);unit.selfUse=true;unit.tenant={name:'历史租户',rent:1800,monthsLeft:8};
  const loaded=JSON.parse(JSON.stringify(s));EstateGame.ensure(loaded);assert.equal(EstateGame.officeCapacityBonus(loaded),0,'历史矛盾状态优先保留租约');assert.equal(loaded.talent.employees.length,13);assert.equal(loaded.estate.lots[0].units[0].tenant.name,'历史租户');
}
{
  const s={year:2000,month:1,cash:2000000,rep:30};EstateGame.ensure(s);
  assert(EstateGame.inspectAsset(s,'B-02').ok);assert(EstateGame.acquireAsset(s,'B-02').ok);
  assert.equal(EstateGame.researchBonus(s),0,'收购后未出租楼层也须明确配置自用');
  assert(EstateGame.setFloorSelfUse(s,'B-02',1,true).ok);assert.equal(EstateGame.researchBonus(s),.12);
  assert(EstateGame.leaseAd(s,'B-02','huabei').ok);const lot=EstateGame.find(s,'B-02'),ad=JSON.stringify(lot.ads),income=EstateGame.lotAdIncome(lot);
  assert(EstateGame.setFloorSelfUse(s,'B-02',1,false).ok);assert.equal(JSON.stringify(lot.ads),ad);assert.equal(EstateGame.lotAdIncome(lot),income,'停止自用不改变独立广告合同');
}

// Main building use must not hide office capacity contributed by upper floors.
for(const type of ['office','mixed']){
  const s={year:2000,month:1,cash:1000000,rep:30,staff:0,talent:{employees:Array.from({length:13},()=>({dept:'研发部'}))},estate:{lots:[{id:'A-03',owner:'player',use:'retail',style:'glass',name:'办公商业楼',floors:2,floorUses:['retail',type],ads:[]}]}};
  EstateGame.ensure(s);CompanyGame.ensure(s);const before=s.cash;
  assert(!EstateGame.sellAsset(s,'A-03').ok,'出售办公或综合楼层前必须保障在岗人员工位');
  assert.equal(s.cash,before);assert.equal(EstateGame.find(s,'A-03').owner,'player');
  const q=EstateGame.saleQuote(s,'A-03');assert.equal(q.capacityLost,EstateGame.floorDefs[type].capacity);assert.equal(q.capacityAfter,12);assert.equal(q.staff,13);
  s.talent.employees.pop();s.staff=999;
  assert.equal(EstateGame.saleQuote(s,'A-03').blocked,'','以真实员工数组而非过期人数摘要判断');
  assert(EstateGame.createNpcOffer(s).ok);const offer=JSON.parse(JSON.stringify(s.estate.npcOffer));
  s.talent.employees.push({dept:'研发部'});
  const loaded=JSON.parse(JSON.stringify(s));assert(!EstateGame.resolveNpcOffer(loaded,'accept').ok,'报价生成后新增员工也必须再次核验容量');
  assert.equal(loaded.cash,before);assert.equal(loaded.estate.npcOffer.id,offer.id);
  loaded.estate.lots.push({id:'HQ-EXTRA',owner:'player',use:'hq',floors:1,ads:[]});
  assert(EstateGame.resolveNpcOffer(loaded,'accept').ok);assert.equal(loaded.cash,before+offer.payout);assert.equal(CompanyGame.officeCapacity(loaded),22);
  assert(!EstateGame.resolveNpcOffer(loaded,'accept').ok);assert(!EstateGame.sellAsset(loaded,'A-03').ok);
  assert(!EstateGame.sellAsset(loaded,'HQ-EXTRA').ok,'原有总部不可出售规则不改变');
  s.talent.employees.pop();assert(EstateGame.sellAsset(s,'A-03').ok);assert.equal(CompanyGame.officeCapacity(s),12);assert.equal(s.talent.employees.length,12);
}
{
  const s={year:2000,month:1,cash:1000000,rep:30,talent:{employees:Array.from({length:20},()=>({dept:'研发部'}))},estate:{lots:[{id:'A-03',owner:'player',use:'retail',floors:2,floorUses:['retail','office'],ads:[]}]}};
  EstateGame.ensure(s);CompanyGame.ensure(s);const o=s.companyFinance.office;o.plan='growth';o.deposit=36000;
  assert(CompanyGame.scheduleOfficeMove(s,'startup').ok);
  const q=EstateGame.saleQuote(s,'A-03');assert.equal(q.capacityAfter,24);assert.equal(q.blocked,'');assert(q.moveWarning.includes('仅剩 12 个工位'));
  assert(EstateGame.sellAsset(s,'A-03').ok,'现有办公室仍足够时不强制禁止出售');
  CompanyGame.settleMonth(s);CompanyGame.settleMonth(s);assert.equal(o.plan,'growth');assert.equal(o.pending.monthsLeft,1);assert.equal(s.talent.employees.length,20);
}

// Region fees must survive missed payments and be settled at the old area's rate before moving.
for(const region of ['university','business','industry','emerging']){
  const s={year:2000,month:1,cash:2000000,rep:30,companyFinance:{safetyCash:100000}};
  EstateGame.ensure(s);assert(EstateGame.moveRegion(s,region).ok);
  const rent=EstateGame.regions[region].rent;
  s.cash=0;EstateGame.settleMonth(s);
  assert.equal(s.estate.regionArrears,1);
  s.cash=rent;EstateGame.settleMonth(s);
  assert.equal(s.estate.regionArrears,1,'支付本月费用不能抹掉旧欠费');
  s.cash=rent*2;EstateGame.settleMonth(s);
  assert.equal(s.cash,0);assert.equal(s.estate.regionArrears,0);
  s.cash=0;EstateGame.settleMonth(s);
  const restored=JSON.parse(JSON.stringify(s));EstateGame.ensure(restored);
  assert.equal(EstateGame.regionBill(restored).arrears,rent);
  assert.equal(EstateGame.regionBill(restored).due,rent*2);
  CompanyGame.ensure(restored);
  const debtForecast=CompanyGame.forecast(restored).outgoing;
  restored.estate.regionArrears=0;
  assert.equal(CompanyGame.forecast(restored).outgoing,debtForecast-rent,'资金预测不能漏算区域旧欠费');
  restored.estate.regionArrears=1;
  const quote=EstateGame.regionStatus(restored,'innovation');
  assert.equal(quote.cost,0);assert.equal(quote.arrears,rent);assert.equal(quote.totalCost,rent);
  restored.cash=100000+rent-1;
  assert(!EstateGame.moveRegion(restored,'innovation').ok,'搬迁安全线应计算旧欠费');
  assert.equal(restored.estate.region,region);assert.equal(restored.estate.regionArrears,1);
  restored.cash=100000+rent;
  assert(EstateGame.moveRegion(restored,'innovation').ok);
  assert.equal(restored.cash,100000);assert.equal(restored.estate.regionArrears,0);
  assert.equal(restored.estate.regionHistory[0].arrearsPaid,rent);
  assert.equal(restored.estate.regionHistory[0].cost,rent);
  EstateGame.settleMonth(restored);assert.equal(restored.cash,100000,'免租区不能继续按旧费率扣款');
}
{
  const s={year:1984,month:1,cash:1000000,rep:30};
  EstateGame.ensure(s);s.estate.region='university';s.estate.regionHistory=[];
  assert.equal(EstateGame.regionCost(s),8000,'当前收费区域不能依赖历史记录是否完整');
  s.estate.regionArrears=2;
  const q=EstateGame.regionStatus(s,'industry');
  assert.equal(q.totalCost,136000);assert.equal(q.afterCash,864000);
  assert(EstateGame.moveRegion(s,'industry').ok);
  assert.equal(s.cash,864000);assert.equal(s.estate.regionArrears,0);
  assert.deepEqual(s.cashbook.pending.slice(-2).map(x=>[x.category,x.amount]),[['区域租金',-16000],['区域搬迁',-120000]]);
  s.cash=0;EstateGame.settleMonth(s);
  assert(!EstateGame.payRegionArrears(s).ok);
  s.cash=6000;assert(EstateGame.payRegionArrears(s).ok);
  assert.equal(s.cash,0);assert.equal(s.estate.regionArrears,0);
  assert.equal(EstateGame.regionBill(s).due,6000,'补缴不预付下月费用');
  assert(!EstateGame.payRegionArrears(s).ok);
}
{
  const legacy={year:1984,month:1,cash:100000,rep:30};
  EstateGame.ensure(legacy);legacy.estate.regionArrears=2;
  const before=JSON.stringify(legacy);
  assert.equal(EstateGame.regionBill(legacy).arrears,0,'免费区旧存档未记录实际费率，不应猜测并补收费用');
  assert(!EstateGame.payRegionArrears(legacy).ok);
  assert.equal(JSON.stringify(legacy),before);
  legacy.estate.region='university';legacy.estate.regionArrears=-2;
  assert(!EstateGame.payRegionArrears(legacy).ok);
  assert.equal(legacy.cash,100000,'无效负欠费不能变成现金奖励');
}

// Missed property rent is a debt, not a temporary flag.
for(const type of Object.keys(EstateGame.leaseDefs)){
  const s={year:1984,month:1,cash:2000000,rep:30};
  EstateGame.ensure(s);assert(EstateGame.rentProperty(s,type).ok);
  const contract=s.estate.leases[0],rent=contract.rent;
  s.cash=0;EstateGame.settleMonth(s);
  assert.equal(contract.arrears,1);assert.equal(EstateGame.leaseBonus(s,type),0);
  s.cash=rent;EstateGame.settleMonth(s);
  assert.equal(contract.arrears,1,'只够支付一月租金，不能同时清除旧欠租');
  assert.equal(s.cash,0);assert.equal(EstateGame.leaseBonus(s,type),0);
  s.cash=rent*2;EstateGame.settleMonth(s);
  assert.equal(contract.arrears,0);assert.equal(s.cash,0);
  assert.equal(EstateGame.leaseBonus(s,type),EstateGame.leaseDefs[type].bonus);
  s.cash=rent-1;EstateGame.settleMonth(s);
  assert.equal(s.cash,rent-1);assert.equal(contract.arrears,1);
  const restored=JSON.parse(JSON.stringify(s));EstateGame.ensure(restored);
  assert.equal(restored.estate.leases[0].arrears,1);
  assert.equal(EstateGame.leaseSummary(restored).due,rent*2);
  CompanyGame.ensure(restored);
  const forecastWithDebt=CompanyGame.forecast(restored).outgoing;
  const before=JSON.stringify(restored);
  assert(!EstateGame.payLeaseArrears(restored,contract.id).ok);
  assert.equal(JSON.stringify(restored),before,'资金不足不能清除欠租');
  restored.cash=rent;
  assert(EstateGame.payLeaseArrears(restored,contract.id).ok);
  assert.equal(restored.cash,0);assert.equal(restored.estate.leases[0].arrears,0);
  assert(!EstateGame.payLeaseArrears(restored,contract.id).ok,'补缴不能重复扣款');
  assert.equal(EstateGame.leaseSummary(restored).due,rent,'补缴旧欠租不预付下月租金');
  assert.equal(CompanyGame.forecast(restored).outgoing,forecastWithDebt-rent,'资金预测包括未补缴欠租');
  const l=restored.estate.leases[0];l.arrears=Math.floor(l.deposit/rent)+1;l.monthsHeld=l.arrears;
  const shortfall=l.arrears*rent-l.deposit;
  restored.cash=shortfall-1;
  assert.equal(EstateGame.leaseExitQuote(restored,l.id).payment,shortfall);
  assert(!EstateGame.exitLease(restored,l.id).ok,'押金不足时不能借退租抹除欠款');
  assert.equal(restored.estate.leases.length,1);
  restored.cash=shortfall;
  assert(EstateGame.exitLease(restored,l.id).ok);
  assert.equal(restored.cash,0);assert.equal(restored.estate.leases.length,0);
  assert.deepEqual(restored.cashbook.pending.slice(-2).map(x=>[x.category,x.amount]),[['租赁退还',l.deposit],['物业租金',-l.arrears*rent]],'押金退回和租金抵扣分别进入真实流水');
  assert(!EstateGame.exitLease(restored,l.id).ok);
}

// Real purchase/construction/settlement paths must not manufacture resale capital.
{
  const s={year:1984,month:1,cash:2000000,rep:30};EstateGame.ensure(s);
  assert(EstateGame.rentProperty(s,'office').ok);assert(EstateGame.rentProperty(s,'office').ok);
  s.estate.leases[0].arrears=1;
  assert.equal(EstateGame.leaseBonus(s,'office'),.1,'一份欠租不能暂停另一份正常合同');
  assert(EstateGame.payLeaseArrears(s,s.estate.leases[0].id).ok);
  assert.equal(EstateGame.leaseBonus(s,'office'),.2);
}
for(const use of Object.keys(EstateGame.uses))for(const style of Object.keys(EstateGame.styles))for(const choice of ['accept','optimize']){
  const s={year:1984,month:1,cash:3000000,rep:30,company:'估值测试'};
  EstateGame.ensure(s);CompanyGame.ensure(s);
  const startingAssets=s.cash+CompanyGame.assets(s).property,startingCash=s.cash;
  assert(EstateGame.buy(s,'D-03').ok);
  assert(EstateGame.build(s,'D-03',use,style).ok);
  const l=EstateGame.find(s,'D-03');
  for(let n=0;l.construction&&n<8;n++){
    EstateGame.settleMonth(s);
    if(l.construction&&l.construction.change)assert(EstateGame.resolveChange(s,l.id,choice).ok);
  }
  assert.equal(l.floors,1);assert(!l.construction);
  assert(s.cash+CompanyGame.assets(s).property<=startingAssets,'建设不能凭空增加净资产');
  assert.equal(CompanyGame.assets(s).property,s.estate.lots.filter(x=>x.owner==='player').reduce((sum,x)=>sum+EstateGame.value(x),0));
  const q=EstateGame.saleQuote(s,l.id);
  assert(q.payout<startingCash-s.cash,'立即转售所得应低于购地和建设投入');
  const credit=CompanyGame.creditLimit(s);
  assert(CompanyGame.borrow(s,50000,12).ok);
  assert.equal(CompanyGame.creditLimit(s),credit-50000);
  const cash=s.cash,loan=JSON.stringify(s.companyFinance.loan),saved=JSON.parse(JSON.stringify(s));
  EstateGame.ensure(saved);
  assert.equal(saved.cash,cash);assert.equal(JSON.stringify(saved.companyFinance.loan),loan);
  assert.equal(CompanyGame.assets(saved).property,CompanyGame.assets(s).property);
  if(use==='hq')assert.equal(q.blocked,'公司总部不可出售');
  else{
    assert(EstateGame.createNpcOffer(s).ok);
    assert.equal(EstateGame.currentNpcOffer(s).offer.payout,q.payout);
    assert(EstateGame.resolveNpcOffer(s,'accept').ok);
    assert.equal(s.cash,cash+q.payout);
    assert(!EstateGame.sellAsset(s,l.id).ok);
    assert.equal(JSON.stringify(s.companyFinance.loan),loan,'出售不抹除贷款');
  }
}

{
const valuationState={year:1984,month:1,cash:5000000,rep:30};
EstateGame.ensure(valuationState);
assert(EstateGame.unlockZone(valuationState,'west').ok);
for(const land of valuationState.estate.lots.filter(l=>l.zone==='west')){
  assert.equal(EstateGame.value(land),land.price,'空地估值应保留各地块价格');
}
const floorLot=EstateGame.find(valuationState,'D-03');
assert(EstateGame.buy(valuationState,floorLot.id).ok);
assert(EstateGame.build(valuationState,floorLot.id,'retail','glass').ok);
EstateGame.settleMonth(valuationState);EstateGame.resolveChange(valuationState,floorLot.id,'optimize');EstateGame.settleMonth(valuationState);
for(const type of Object.keys(EstateGame.floorDefs)){
  const before=EstateGame.value(floorLot),cash=valuationState.cash,cost=EstateGame.floorDefs[type].cost;
  assert(EstateGame.buildFloor(valuationState,floorLot.id,type).ok);
  assert.equal(EstateGame.value(floorLot),before,'未竣工加建不应计入抵押估值');
  EstateGame.settleMonth(valuationState);EstateGame.settleMonth(valuationState);
  assert.equal(valuationState.cash,cash-cost);
  assert(EstateGame.value(floorLot)-before<=cost,'加建价值增长不能远大于投入');
}
floorLot.condition=100;const pristine=EstateGame.value(floorLot);
floorLot.condition=60;assert(EstateGame.value(floorLot)<pristine);
floorLot.yieldBonus=.1;assert(EstateGame.value(floorLot)<pristine,'收益加成不能凭空放大重置成本');
floorLot.condition=1000;assert.equal(EstateGame.value(floorLot),pristine);
assert.equal(EstateGame.value(null),0);
}

const historicalState={year:1984,month:1,cash:10000000,rep:100,company:'我的公司'};
EstateGame.ensure(historicalState);
assert(!historicalState.estate.lots.some(l=>/方正|联想|四通|希望电脑/.test(l.ownerName||'')),'1984年1月不能预先出现尚未成立的园区企业');
historicalState.month=5;EstateGame.ensure(historicalState);
assert.equal(EstateGame.find(historicalState,'A-01').ownerName,'四通公司');
historicalState.month=11;EstateGame.ensure(historicalState);
assert.match(EstateGame.find(historicalState,'A-02').ownerName,/联想/);
historicalState.year=1985;historicalState.month=1;EstateGame.ensure(historicalState);
assert.equal(EstateGame.find(historicalState,'C-01').ownerName,'希望电脑');
historicalState.year=1986;EstateGame.ensure(historicalState);
assert.equal(EstateGame.find(historicalState,'B-02').ownerName,'北大校办科技企业');
historicalState.year=1992;historicalState.month=11;EstateGame.ensure(historicalState);
assert.equal(EstateGame.find(historicalState,'B-02').ownerName,'北大校办科技企业');
historicalState.month=12;EstateGame.ensure(historicalState);
assert.equal(EstateGame.find(historicalState,'B-02').ownerName,'北大方正集团');
historicalState.year=2004;EstateGame.ensure(historicalState);
assert.equal(EstateGame.find(historicalState,'A-02').ownerName,'联想');
assert.match(EstateGame.residentNote(historicalState,'B-02'),/不代表真实产权记录/);
const oldEstate=JSON.parse(JSON.stringify(historicalState));oldEstate.year=1984;oldEstate.month=1;
oldEstate.estate.lots.find(l=>l.id==='B-02').ownerName='方正集团';
EstateGame.ensure(oldEstate);
assert.equal(EstateGame.find(oldEstate,'B-02').ownerName,'园区研发物业');
const stable=JSON.stringify(oldEstate);EstateGame.ensure(oldEstate);assert.equal(JSON.stringify(oldEstate),stable);
assert(EstateGame.inspectAsset(oldEstate,'B-02').ok);assert(EstateGame.acquireAsset(oldEstate,'B-02').ok);
const bought=EstateGame.find(oldEstate,'B-02');bought.name='我命名的研发中心';
oldEstate.year=2004;EstateGame.ensure(oldEstate);
assert.equal(bought.owner,'player');assert.equal(bought.ownerName,'我的公司');assert.equal(bought.name,'我命名的研发中心');
assert(EstateGame.sellAsset(oldEstate,'B-02').ok);EstateGame.ensure(oldEstate);
assert.equal(bought.ownerName,'园区资产公司','转售后的买家不能被历史企业覆盖');
assert.equal(EstateGame.residentNote(oldEstate,'B-02'),'','玩家转售资产不再附会原企业历史');
const custom=EstateGame.find(oldEstate,'A-01');custom.ownerName='另一家买方';EstateGame.ensure(oldEstate);
assert.equal(custom.ownerName,'另一家买方','不改写非初始业主');

const state={year:1984,month:1,cash:200000};
EstateGame.ensure(state);
assert(EstateGame.build(state,'A-03','retail','glass').ok);
assert.equal(state.cash,146000);
EstateGame.settleMonth(state);
const pending=EstateGame.find(state,'A-03').construction;
assert.equal(pending.change.status,'pending');
assert.equal(pending.monthsLeft,1);
EstateGame.settleMonth(state);
assert.equal(pending.monthsLeft,1,'待审批时施工不应继续推进');
assert(EstateGame.resolveChange(state,'A-03','pause').ok);
assert(pending.paused);
assert(EstateGame.resume(state,'A-03').ok);
const optimized=EstateGame.changeOptions(state,'A-03').optimize;
assert(EstateGame.resolveChange(state,'A-03','optimize').ok);
assert.equal(state.cash,146000-optimized.cost);
EstateGame.settleMonth(state);
const lot=EstateGame.find(state,'A-03');
assert.equal(lot.floors,1);
assert.equal(lot.style,'glass');
assert.equal(state.estate.completionQueue.length,1);
assert.deepEqual(Object.assign({},state.estate.completionQueue[0],{date:'DATE'}),{kind:'building',lotId:'A-03',name:'商业街',style:'glass',use:'商业街',floorName:'商业街',beforeFloors:0,afterFloors:1,cost:54000+optimized.cost,valueBefore:120000,valueAfter:174000,effect:'空置待运营；以下为自用或签约后的效果：每层市场参考月租 ¥3,000（需出租）',date:'DATE'});
assert(EstateGame.rename(state,'A-03','星河数码广场').ok);
assert.equal(lot.name,'星河数码广场');
assert(EstateGame.leaseAd(state,'A-03','huabei').ok);
EstateGame.settleMonth(state);
assert.equal(state.cash,147600-optimized.cost);
assert.equal(lot.ads[0].monthsLeft,5);
assert.equal(lot.adRevenue,1600);
assert(!EstateGame.leaseAd(state,'A-03','yanshan').ok);

const upgraded={year:1984,month:1,cash:200000};
EstateGame.ensure(upgraded);
assert(EstateGame.build(upgraded,'A-03','retail','brick').ok);
EstateGame.settleMonth(upgraded);
const accepted=EstateGame.changeOptions(upgraded,'A-03').accept;
assert(EstateGame.resolveChange(upgraded,'A-03','accept').ok);
assert.equal(upgraded.cash,146000-accepted.cost);
EstateGame.settleMonth(upgraded);
EstateGame.settleMonth(upgraded);
assert.equal(EstateGame.find(upgraded,'A-03').floors,1,'管线变更补款不能额外获得一层');
const oldPending={year:1984,month:1,cash:200000};
EstateGame.ensure(oldPending);
EstateGame.build(oldPending,'A-03','rnd','stone');
Object.assign(EstateGame.find(oldPending,'A-03').construction,{finalFloors:2,changeResolved:true,monthsLeft:1});
EstateGame.settleMonth(oldPending);
assert.equal(EstateGame.find(oldPending,'A-03').floors,1,'已批准变更但未竣工的存档也不能额外获得楼层');
const transactionState={year:1984,month:1,cash:2000000,rep:30,company:'启示科技',companyFinance:{safetyCash:150000}};
EstateGame.ensure(transactionState);
assert.equal(EstateGame.acquisitionQuote(transactionState,'A-01').price,312000);
assert( EstateGame.inspectAsset(transactionState,'A-01').ok);
assert(EstateGame.acquireAsset(transactionState,'A-01').ok);
assert.equal(EstateGame.find(transactionState,'A-01').owner,'player');
assert.equal(EstateGame.value(EstateGame.find(transactionState,'A-01')),284000);
const saleCash=transactionState.cash;
assert(EstateGame.sellAsset(transactionState,'A-01').ok);
assert.equal(transactionState.cash,saleCash+227000);
assert.equal(transactionState.estate.transactions.length,3);
const safeLand={year:1984,month:1,cash:200000,rep:10,companyFinance:{safetyCash:100000}};EstateGame.ensure(safeLand);
assert(!EstateGame.buy(safeLand,'D-03').ok);safeLand.companyFinance.safetyCash=50000;assert(EstateGame.buy(safeLand,'D-03').ok);
const headquarters=EstateGame.find(transactionState,'A-02');headquarters.owner='player';assert.equal(EstateGame.saleQuote(transactionState,'A-02').blocked,'公司总部不可出售');
const leaseState={year:1984,month:1,cash:2000000,rep:30,companyFinance:{safetyCash:150000}};EstateGame.ensure(leaseState);
assert(EstateGame.rentProperty(leaseState,'office').ok);assert(EstateGame.rentProperty(leaseState,'rnd').ok);assert(EstateGame.rentProperty(leaseState,'retail').ok);assert(!EstateGame.rentProperty(leaseState,'office').ok);
assert.deepEqual(EstateGame.leaseSummary(leaseState),{count:3,deposits:1400000,rent:26000,arrears:0,due:26000});assert.equal(EstateGame.leaseBonus(leaseState,'rnd'),.15);
EstateGame.settleMonth(leaseState);assert.equal(leaseState.estate.leases[0].monthsHeld,1);assert(!EstateGame.exitLease(leaseState,'LEASE-1').ok);
EstateGame.settleMonth(leaseState);EstateGame.settleMonth(leaseState);const leaseExitCash=leaseState.cash;assert(EstateGame.exitLease(leaseState,'LEASE-1').ok);assert.equal(leaseState.cash,leaseExitCash+500000);
leaseState.cash=0;EstateGame.settleMonth(leaseState);assert.equal(EstateGame.leaseBonus(leaseState,'rnd'),0);assert.equal(leaseState.rep,28);
const tenantState={year:1984,month:1,cash:500000,rep:20,companyFinance:{safetyCash:100000}};EstateGame.ensure(tenantState);
const tenantLot=EstateGame.find(tenantState,'A-03');tenantLot.use='retail';tenantLot.style='glass';tenantLot.floors=2;tenantLot.name='星河商业楼';
assert.deepEqual(EstateGame.rentalQuote(tenantState,'A-03',1,'low'),{floor:1,type:'retail',planId:'low',name:'90% 低价策略',market:3000,rent:2700,chance:88,note:'更快找到租户'});assert(EstateGame.listForRent(tenantState,'A-03',1,'low').ok);assert(EstateGame.listForRent(tenantState,'A-03',2,'market').ok);assert.equal(EstateGame.saleQuote(tenantState,'A-03').blocked,'请先取消出租挂牌');
// 招租命中改用存档种子随机：显式挑一个同月两间都命中的种子，让结果可复现且不依赖月份公式
const tenantCash=tenantState.cash;
var tenantSeed=null;
for(var tSeed=1;tSeed<2000;tSeed++){tenantState.rng={seed:tSeed,calls:0};
 var hit1=GameRandom.seeded(tenantState,'listing|A-03|1|1|1',100)<88,hit2=GameRandom.seeded(tenantState,'listing|A-03|2|1|1',100)<88;
 if(hit1&&hit2){tenantSeed=tSeed;break}}
assert(tenantSeed,'应存在同月两间都签约的存档种子');
tenantState.rng={seed:tenantSeed,calls:0};
EstateGame.settleMonth(tenantState);const tenantUnits=EstateGame.rentableUnits(tenantLot);assert(tenantUnits.every(function(unit){return unit.tenant}));assert.equal(tenantState.cash,tenantCash);assert.equal(EstateGame.tenantIncome(tenantState),5700);assert.equal(EstateGame.tenantIncome(tenantState,true),5700,'签约后下一次月结应计入租金');tenantUnits[0].tenant.rentStartsNext=true;assert.equal(EstateGame.tenantIncome(tenantState,true),3000,'本月才起租的楼层不应预支到月结预测');tenantUnits[0].tenant.rentStartsNext=false;assert.equal(EstateGame.saleQuote(tenantState,'A-03').blocked,'请先等待租户合同到期');EstateGame.settleMonth(tenantState);EstateGame.settleMonth(tenantState);EstateGame.settleMonth(tenantState);assert.equal(tenantState.cash,tenantCash+17100);assert(tenantUnits.every(function(unit){return unit.tenant.expansion}));
const firstTenant=tenantUnits[0].tenant,oldRent=firstTenant.rent,oldMonths=firstTenant.monthsLeft,oldRep=tenantState.rep;assert(EstateGame.resolveTenantExpansion(tenantState,'A-03',1,'invest').ok);assert.equal(firstTenant.rent,Math.round(oldRent*1.1/100)*100);assert.equal(firstTenant.monthsLeft,oldMonths+6);assert.equal(tenantState.rep,oldRep+1);assert(tenantUnits[1].tenant.expansion);
const declineState={year:1984,month:1,cash:500000,rep:20,companyFinance:{safetyCash:100000}};EstateGame.ensure(declineState);const declineLot=EstateGame.find(declineState,'A-03');declineLot.use='rnd';declineLot.style='stone';declineLot.floors=1;assert(EstateGame.listForRent(declineState,'A-03',1,'low').ok);EstateGame.settleMonth(declineState);EstateGame.settleMonth(declineState);EstateGame.settleMonth(declineState);EstateGame.settleMonth(declineState);const declineTenant=EstateGame.unitAt(declineLot,1).tenant,declineRent=declineTenant.rent,declineMonths=declineTenant.monthsLeft;assert(EstateGame.resolveTenantExpansion(declineState,'A-03',1,'decline').ok);assert.equal(declineTenant.rent,declineRent);assert.equal(declineTenant.monthsLeft,declineMonths+3);
const cancelState={year:1984,month:1,cash:500000,rep:20,companyFinance:{safetyCash:100000}};EstateGame.ensure(cancelState);const cancelLot=EstateGame.find(cancelState,'A-03');Object.assign(cancelLot,{use:'retail',style:'brick',floors:1});assert(EstateGame.listForRent(cancelState,'A-03',1,'high').ok);assert.equal(EstateGame.unitAt(cancelLot,1).listing.rent,3300);assert.equal(EstateGame.unitAt(cancelLot,1).listing.chance,48);assert(EstateGame.cancelListing(cancelState,'A-03',1).ok);assert(!EstateGame.unitAt(cancelLot,1).listing);
const floorState={year:1984,month:1,cash:500000,rep:20,companyFinance:{safetyCash:100000}};EstateGame.ensure(floorState);const floorLot=EstateGame.find(floorState,'A-03');Object.assign(floorLot,{name:'星河商业楼',use:'retail',style:'glass',floors:2,condition:100});EstateGame.ensure(floorState);assert.deepEqual(EstateGame.floorTypes(floorLot),['retail','retail']);assert.equal(EstateGame.marketRent(floorState,floorLot),6000,'1984 基准年市场参考月租不变');assert.deepEqual(EstateGame.floorQuote(floorState,'A-03','office'),{type:'office',name:'办公层',cost:120000,months:2,effect:'新增 10 个办公工位',nextFloor:3,blocked:''});assert(EstateGame.buildFloor(floorState,'A-03','office').ok);assert.equal(floorState.cash,380000);assert.equal(EstateGame.saleQuote(floorState,'A-03').blocked,'施工中的楼宇不可出售');assert(!EstateGame.scheduleAssetMaintenance(floorState,'A-03','routine').ok);EstateGame.settleMonth(floorState);assert.equal(floorLot.floors,2);assert.equal(floorLot.floorConstruction.monthsLeft,1);EstateGame.settleMonth(floorState);assert.equal(floorLot.floors,3);assert.equal(EstateGame.floorTypes(floorLot).filter(function(x){return x==='office'}).length,1,'floorCount 已删，按 floorTypes 等价计数');assert.equal(EstateGame.officeCapacityBonus(floorState),0,'加建完工先空置');assert(EstateGame.setFloorSelfUse(floorState,'A-03',3,true).ok);assert.equal(EstateGame.officeCapacityBonus(floorState),10);assert.equal(CompanyGame.officeCapacity(floorState),22);assert.equal(EstateGame.marketRent(floorState,floorLot),6000);assert(!floorLot.floorConstruction);floorLot.floorUses=['retail','rnd','mixed'];assert(EstateGame.setFloorSelfUse(floorState,'A-03',2,true).ok);assert.equal(EstateGame.researchBonus(floorState),.18);floorLot.floors=5;EstateGame.ensure(floorState);assert.equal(EstateGame.floorQuote(floorState,'A-03','retail').blocked,'楼宇已达到 5 层上限');
assert.equal(floorState.estate.completionQueue.length,1);assert.equal(floorState.estate.completionQueue[0].kind,'floor');assert.equal(floorState.estate.completionQueue[0].beforeFloors,2);assert.equal(floorState.estate.completionQueue[0].afterFloors,3);assert.equal(floorState.estate.completionQueue[0].effect,'空置待运营；以下为自用或签约后的效果：新增 10 个办公工位');
const maintenanceState={year:1984,month:1,cash:500000,rep:20,companyFinance:{safetyCash:100000}};EstateGame.ensure(maintenanceState);CompanyGame.ensure(maintenanceState);const maintenanceLot=EstateGame.find(maintenanceState,'A-03');Object.assign(maintenanceLot,{name:'星河商业楼',use:'retail',style:'glass',floors:2,condition:60});assert(EstateGame.listForRent(maintenanceState,'A-03',1,'low').ok);EstateGame.settleMonth(maintenanceState);maintenanceLot.condition=60;assert(EstateGame.leaseAd(maintenanceState,'A-03','huabei').ok);assert(EstateGame.value(maintenanceLot)<284000);assert.equal(CompanyGame.assets(maintenanceState).property,EstateGame.value(maintenanceLot));const damagedCredit=CompanyGame.creditLimit(maintenanceState),routine=EstateGame.maintenanceQuote(maintenanceState,'A-03','routine');assert.equal(routine.cost,20000);// 2026-09-26 楼宇广告招商：满租楼广告位溢价 15%（2100/月），维护暂停损失同步上浮
assert.equal(routine.lost,3680);const maintenanceCash=maintenanceState.cash;var mNormTenant=EstateGame.lotTenantIncome(maintenanceLot);assert(EstateGame.scheduleAssetMaintenance(maintenanceState,'A-03','routine').ok);assert.equal(EstateGame.saleQuote(maintenanceState,'A-03').blocked,'维护中的楼宇不可出售');EstateGame.settleMonth(maintenanceState);assert.equal(maintenanceState.cash,maintenanceCash-routine.cost+mNormTenant*0.5,'维护月照收 50% 租户租金（#24）');assert.equal(maintenanceLot.condition,90);assert(CompanyGame.creditLimit(maintenanceState)>damagedCredit);assert(!maintenanceLot.maintenance);
const upgrade=EstateGame.maintenanceQuote(maintenanceState,'A-03','upgrade');assert(EstateGame.scheduleAssetMaintenance(maintenanceState,'A-03','upgrade').ok);EstateGame.settleMonth(maintenanceState);assert.equal(maintenanceLot.condition,100);assert.equal(maintenanceLot.yieldBonus,.1);const upgradedIncome=EstateGame.tenantIncome(maintenanceState);assert.equal(upgradedIncome,2970);assert(EstateGame.scheduleAssetMaintenance(maintenanceState,'A-03','postpone').ok);assert.equal(maintenanceLot.condition,92);
const adIncomeState={year:1984,month:1,cash:500000,companyFinance:{safetyCash:100000}};EstateGame.ensure(adIncomeState);const adIncomeLot=EstateGame.find(adIncomeState,'A-03');Object.assign(adIncomeLot,{use:'retail',style:'glass',floors:1,condition:60});assert(EstateGame.leaseAd(adIncomeState,'A-03','huabei').ok);assert.equal(EstateGame.lotAdIncome(adIncomeLot),1280,'状态一般时广告收入应折减');const adCashBefore=adIncomeState.cash;EstateGame.settleMonth(adIncomeState);assert.equal(adIncomeState.cash-adCashBefore,1280,'预估广告收入应等于实际现金流');assert.equal(adIncomeLot.adRevenue,1280);assert(EstateGame.scheduleAssetMaintenance(adIncomeState,'A-03','routine').ok);assert.equal(EstateGame.lotAdIncome(adIncomeLot),0,'维护期间广告收入应暂停');const maintenanceCashBefore=adIncomeState.cash;EstateGame.settleMonth(adIncomeState);assert.equal(adIncomeState.cash,maintenanceCashBefore,'维护完成当月仍不得预收广告租金');assert.equal(adIncomeLot.adRevenue,1280);
const offerState={year:1985,month:1,months:12,cash:500000,rep:20,company:'启示科技',companyFinance:{safetyCash:100000}};EstateGame.ensure(offerState);const offerLot=EstateGame.find(offerState,'A-03');Object.assign(offerLot,{name:'星河商业楼',use:'retail',style:'glass',floors:2,condition:100});EstateGame.ensure(offerState);const offerNotices=EstateGame.settleMonth(offerState);assert(offerNotices.some(function(x){return x.includes('限期收购报价')}));const currentOffer=EstateGame.currentNpcOffer(offerState);assert(currentOffer);assert.equal(currentOffer.offer.payout,Math.round(currentOffer.offer.market*.8/1000)*1000);const offerCash=offerState.cash;assert(EstateGame.resolveNpcOffer(offerState,'accept').ok);assert.equal(offerState.cash,offerCash+currentOffer.offer.payout);assert.equal(offerLot.owner,'npc');assert.equal(offerLot.ownerName,currentOffer.buyer.name);assert(!EstateGame.currentNpcOffer(offerState));
const rejectState={year:1985,month:1,months:12,cash:500000,companyFinance:{safetyCash:100000}};EstateGame.ensure(rejectState);const rejectLot=EstateGame.find(rejectState,'A-03');Object.assign(rejectLot,{name:'星河研发楼',use:'rnd',style:'stone',floors:1,condition:100});EstateGame.ensure(rejectState);assert(EstateGame.createNpcOffer(rejectState).ok);assert(EstateGame.resolveNpcOffer(rejectState,'reject').ok);assert.equal(rejectLot.owner,'player');assert(!EstateGame.currentNpcOffer(rejectState));assert(EstateGame.createNpcOffer(rejectState).ok);rejectState.months=13;assert(EstateGame.settleMonth(rejectState).some(function(x){return x.includes('报价已失效')}));assert(!EstateGame.currentNpcOffer(rejectState));
const regionState={year:1984,month:1,cash:500000,rep:20,company:'启示科技',companyFinance:{safetyCash:100000},report:{chronicle:[]}};EstateGame.ensure(regionState);assert.equal(EstateGame.regionCost(regionState),0);assert(!EstateGame.moveRegion(regionState,'business').ok);assert(EstateGame.moveRegion(regionState,'university').ok);assert.equal(regionState.cash,350000);assert.equal(EstateGame.regionCost(regionState),8000);assert.equal(EstateGame.regionEffects(regionState).research,1.05);EstateGame.settleMonth(regionState);assert.equal(regionState.cash,342000);assert.equal(regionState.estate.regionTransition,2);assert.equal(regionState.estate.regionHistory.length,1);assert(regionState.report.chronicle[0].text.includes('大学城'));
const zoneState={year:1984,month:1,cash:96400,rep:20,company:'启示科技',companyFinance:{safetyCash:60000},report:{chronicle:[]}};EstateGame.ensure(zoneState);const zoneLotCount=zoneState.estate.lots.length,zonePreview=EstateGame.zoneStatus(zoneState,'west');assert(zonePreview.ok);assert.equal(zonePreview.afterCash,84400);assert(EstateGame.unlockZone(zoneState,'west').ok);assert.equal(zoneState.cash,84400);assert.equal(zoneState.estate.lots.length,zoneLotCount+8);assert.equal(EstateGame.zoneEffects(zoneState).customer,1.15);assert.equal(EstateGame.zoneEffects(zoneState).talentRefresh,.9);EstateGame.ensure(zoneState);assert.equal(zoneState.estate.lots.length,zoneLotCount+8);assert(!EstateGame.unlockZone(zoneState,'west').ok);assert(zoneState.report.chronicle[0].text.includes('中关村西区'));
const blockedZone={year:1984,month:1,cash:70000,rep:20,companyFinance:{safetyCash:60000}};EstateGame.ensure(blockedZone);assert.equal(EstateGame.zoneStatus(blockedZone,'west').message,'解锁后现金将低于安全线');blockedZone.cash=200000;EstateGame.find(blockedZone,'A-03').construction={};assert.equal(EstateGame.zoneStatus(blockedZone,'west').message,'有地图建设项目正在进行');
// #24 维护月仍收 50% 租户租金（不再归零）；每月折旧降至 2
const mRateState={year:2000,month:1,cash:100000,estate:{lots:[{id:'M-01',owner:'player',use:'retail',style:'glass',floors:1,condition:100,units:[{floor:1,type:'retail',selfUse:false,tenant:{id:'T-M',name:'测试租户',rent:10000,monthsLeft:12,monthsHeld:0,occupancy:100,totalEarned:0,expansionHandled:false,rentStartsNext:false}}]}],leases:[]}};
EstateGame.ensure(mRateState);
var mLot=EstateGame.find(mRateState,'M-01');
var mNorm=EstateGame.lotTenantIncome(mLot);
assert.equal(mNorm,10000,'正常月租户收入应为全额租金');
mLot.maintenance={planId:'routine',monthsLeft:1};
assert.equal(EstateGame.lotTenantIncome(mLot),5000,'维护月期间租户收入应为正常的 50%（#24）');
var mBefore=mRateState.cash;EstateGame.settleMonth(mRateState);
assert.equal(mRateState.cash,mBefore+5000,'维护月实际入账租户租金应为 50%');
const dState={year:2000,month:1,cash:100000,estate:{lots:[{id:'D-01',owner:'player',use:'retail',style:'glass',floors:1,condition:100,units:[]}]}};
EstateGame.ensure(dState);EstateGame.settleMonth(dState);
assert.equal(EstateGame.find(dState,'D-01').condition,98,'每月折旧应为 2（#24）');
// #6 收购整个中关村彩蛋：全购触发一次，重复收购不再触发
{
  const s2={cash:999999999,year:2001,month:6,months:200,rep:60,company:'彩蛋公司',companyFinance:{safetyCash:0}};
  EstateGame.ensure(s2);
  s2.estate.lots.forEach(l=>{if(l.type!=='civic')l.owner='player'});
  const msg=EstateGame.checkWholeStreet(s2);
  assert(msg&&msg.includes('整条中关村'),'全购触发彩蛋');
  assert(s2.estate.estateWon===true,'标记一次性置位');
  assert(EstateGame.checkWholeStreet(s2)===null,'重复不再触发');
}

// ── 区域扩展（2026-09-27）：5 区按史实年代解锁，unlockZone 通用化 ──
{
  assert.equal(Object.keys(EstateGame.zones).length,5,'园区应有 5 个区域（西区+东西南北+后厂村）');
  assert.equal(EstateGame.zones.houchang.unlockYear,2017,'后厂村 2017 年（互联网大厂总部村史实）');
  const zs=EstateGame.ensure({year:1990,month:1,months:72,cash:900000,rep:30,operations:{},talent:{employees:[]},market:null,companyFinance:null});
  const early=EstateGame.zoneStatus(zs,'east');
  assert(!early.ok&&/1992 年后/.test(early.message),'东区 1990 年必须被年代门槛拦截：'+early.message);
  zs.year=1993;
  assert(EstateGame.zoneStatus(zs,'east').ok,'东区 1993 年应可解锁');
  const before=zs.estate.lots.length,cashBefore=zs.cash;
  const r=EstateGame.unlockZone(zs,'east');
  assert(r.ok&&zs.estate.lots.length===before+6,'解锁东区应入账 6 块地');
  assert(zs.cash===cashBefore-EstateGame.zones.east.fee,'解锁扣费必须精确');
  assert(!EstateGame.unlockZone(zs,'east').ok,'重复解锁必须被拒');
}

console.log('ESTATE SIM PASS · construction / completion results / floor expansion / floor use bonuses / per-floor listing / NPC contracts / expansion / asset maintenance / NPC offers / region relocation / zone unlock');
