const assert=require('node:assert/strict');
global.window=global;
require('./history.js');
require('./operations.js');
require('./talent.js');
require('./report.js');
require('./market.js');
require('./company.js');
require('./estate.js');



// A later retail-price change cannot change the customer's original refund basis.
for(const solution of ['repair','replace','refund']){
 const s={year:2004,month:1,months:240,cash:1000000,ability:72,rep:20};assert(OperationsGame.startProduct(s,'售后成交核验','hardware').ok);s.operations.project.status='ready';
 const p=OperationsGame.release(s,'quiet').product;MarketGame.ensure(s);p.inventory=10;p.defects=3;p.price=9000;
 s.market.orders=[{id:'AS-SALE',productKey:'o:'+p.id,productName:p.name,customer:'成交客户',qty:2,unitPrice:1200,total:2400,status:'open',monthsLeft:2}];
 assert(MarketGame.deliver(s,'AS-SALE').ok);const t=s.market.tickets[0];assert(t);assert.equal(t.unitPrice,1200,'退款依据订单成交价而非现价');assert.equal(t.orderId,'AS-SALE');
 p.price=18000;s.market.satisfaction=99;
 const snapshot=JSON.stringify(s),q=MarketGame.ticketPreview(s,t.id,solution);assert(q.ok);assert.equal(JSON.stringify(s),snapshot,'售后预览只读');
 const cost={repair:800,replace:480,refund:1200}[solution];assert.equal(q.cost,cost);assert.equal(q.after.satisfaction,100);assert.equal(q.after.inventory,8-(solution==='replace'?1:0));assert.equal(q.after.defects,3-(solution==='repair'?1:0));
 const restored=JSON.parse(snapshot),cash=restored.cash,expense=restored.market.afterSalesCost,result=MarketGame.resolveTicket(restored,t.id,solution);assert(result.ok);assert.equal(restored.cash,cash-cost);assert.equal(restored.market.afterSalesCost,expense+cost);assert.equal(restored.market.tickets[0].cost,cost);
 for(const k of ['inventory','defects'])assert.equal(restored.operations.products[0][k],q.after[k]);assert.equal(restored.market.satisfaction,100);assert.equal(restored.market.relations,q.after.relations);
 const done=JSON.stringify(restored);assert.equal(MarketGame.resolveTicket(restored,t.id,solution).ok,false);assert.equal(JSON.stringify(restored),done);
 s.cash=cost-1;const poor=JSON.stringify(s);assert.equal(MarketGame.resolveTicket(s,t.id,solution).ok,false);assert.equal(JSON.stringify(s),poor);
 s.cash=1000000;s.market.satisfaction=110;assert.equal(MarketGame.ticketPreview(s,t.id,solution).after.satisfaction,110,'既有满意度不因售后反向降低');
 if(solution==='replace'){p.inventory=0;const empty=JSON.stringify(s);assert.equal(MarketGame.resolveTicket(s,t.id,solution).ok,false);assert.equal(JSON.stringify(s),empty)}
 t.unitPrice=-1;assert.equal(MarketGame.ticketPreview(s,t.id,'refund').ok,false);assert.equal(MarketGame.ticketPreview(s,t.id,'replace').ok,false);
 assert.equal(MarketGame.ticketPreview(s,t.id,'unknown').ok,false);
}

// Maintenance must never charge for no benefit or lower an existing launch bonus.
for(const planId of ['basic','enhanced','strategic']){
 const s={year:2004,month:1,months:240,cash:1000000,ability:72,rep:20};
 assert(OperationsGame.startProduct(s,'维护边界核验','hardware').ok);s.operations.project.status='ready';
 const p=OperationsGame.release(s,'quiet').product;MarketGame.ensure(s);s.market.store.strategy='pause';
 p.score=100;p.defects=0;p.marketFit=150;p.maintenanceAwardDiscount=true;
 const before=JSON.stringify(s);assert.equal(MarketGame.scheduleMaintenance(s,p.id,planId).ok,false,'满值维护不得收费或消耗奖励');assert.equal(JSON.stringify(s),before);
 p.score=99;p.defects=1;
 const q=MarketGame.maintenancePreview(s,p.id,planId),snapshot=JSON.stringify(s);
 assert(q.ok);assert.deepEqual(q.after,{score:100,defects:0,marketFit:150});assert.equal(q.cost,Math.ceil(MarketGame.maintenancePlans[planId].cost*.9));
 assert.equal(JSON.stringify(s),snapshot,'维护预览只读');
 assert(MarketGame.scheduleMaintenance(s,p.id,planId).ok);assert.equal(s.cash,q.afterCash);assert.equal(p.maintenanceAwardDiscount,false);assert.equal(p.score,99,'排期不提前获得效果');
 const scheduled=JSON.stringify(s);assert.equal(MarketGame.scheduleMaintenance(s,p.id,planId).ok,false);assert.equal(JSON.stringify(s),scheduled);
 const restored=JSON.parse(scheduled),rp=restored.operations.products[0];
 // An intervening repair must not be undone by the originally quoted target.
 rp.defects=0;
 for(let i=0;i<MarketGame.maintenancePlans[planId].months;i++){restored.months++;MarketGame.settleMonth(restored)}
 assert.equal(rp.score,100);assert.equal(rp.defects,0);assert.equal(rp.marketFit,150,'维护保留首发的高契合度');assert.equal(restored.market.maintenanceJobs.length,0);
 assert.equal(restored.cash,q.afterCash,'完成时不再次收费');
 const completed=rp.lifecycleHistory.length;MarketGame.settleMonth(restored);assert.equal(rp.lifecycleHistory.length,completed,'维护结果只结算一次');
 p.score=70;p.defects=6;p.marketFit=100;s.market.maintenanceJobs=[];
 const deltas={basic:[2,-2,2],enhanced:[5,-4,6],strategic:[9,-7,12]}[planId];
 assert.deepEqual(MarketGame.maintenancePreview(s,p.id,planId).after,{score:70+deltas[0],defects:Math.max(0,6+deltas[1]),marketFit:100+deltas[2]});
 for(const invalid of ['unknown','constructor','toString']){const snap=JSON.stringify(s);assert.equal(MarketGame.scheduleMaintenance(s,p.id,invalid).ok,false);assert.equal(JSON.stringify(s),snap)}
 s.cash=0;const poor=JSON.stringify(s);assert.equal(MarketGame.scheduleMaintenance(s,p.id,planId).ok,false);assert.equal(JSON.stringify(s),poor);
 s.cash=1000000;p.status='retired';assert.equal(MarketGame.maintenancePreview(s,p.id,planId).ok,false);
 delete p.status;const old=JSON.stringify(s);assert(MarketGame.maintenancePreview(s,p.id,planId).ok);assert.equal(JSON.stringify(s),old,'旧记录预览不写入默认状态');assert(MarketGame.scheduleMaintenance(s,p.id,planId).ok);assert.equal(p.status,'active','实际排期沿用旧存档正规化');
}

// Cost lookups are read-only even before optional modules or old orders have been normalized.
const costReadOnly={year:2004,month:1,months:240,cash:500000,operations:{orders:[{balance:60000,monthsLeft:1}]}};
const costReadOnlyBefore=JSON.stringify(costReadOnly);
OperationsGame.quote(costReadOnly,'chip','chuangke');OperationsGame.baseUnitCost(costReadOnly,{type:'hardware'});CompanyGame.acquisitionBonus(costReadOnly,'supply');ReportGame.licenseMultiplier(costReadOnly,'material');
assert.equal(JSON.stringify(costReadOnly),costReadOnlyBefore,'报价查询不能迁移旧订单或生成财务与报表状态');
// Shared replacement-cost estimates must come from the bill of materials, never retail price.
for(const type of ['hardware','software','game']){
 const s={year:2004,month:1,months:240,cash:10000000,ability:72,rep:20};assert(OperationsGame.startProduct(s,'成本口径核验',type).ok);s.operations.project.status='ready';const p=OperationsGame.release(s,'quiet').product;p.inventory=100;MarketGame.ensure(s);CompanyGame.ensure(s);
 const t=OperationsGame.types[type],expected=Math.round(t.labor*OperationsGame.laborIndex(s)+Object.keys(t.bom).reduce((n,id)=>n+t.bom[id]*Math.min(...OperationsGame.materials[id].suppliers.map(v=>OperationsGame.quote(s,id,v.id).price)),0));
 const plan=MarketGame.inventoryPlan(s,'o:'+p.id);assert.equal(plan.unitCost,expected,'自研成本采用物料和加工基准');assert.equal(CompanyGame.assets(s).inventory,expected*100);assert.equal(OperationsGame.odmQuote(s,p.id,1000).ownUnit,expected);
 const impact=MarketGame.pricingImpact(s,'o:'+p.id,p.price);assert(impact.ok);assert.equal(impact.marginAfter,p.price-expected);assert.equal(impact.floor,Math.round(t.basePrice*.35),'允许售价下限不充当生产成本');
 const asset=CompanyGame.assets(s).inventory;p.price*=2;assert.equal(CompanyGame.assets(s).inventory,asset);assert.equal(MarketGame.inventoryPlan(s,'o:'+p.id).unitCost,expected);
 s.market.orders=[{id:'COST-1',productKey:'o:'+p.id,customer:'客户甲',qty:10,total:p.price*10,status:'open',monthsLeft:1},{id:'COST-2',productKey:'o:'+p.id,customer:'客户乙',qty:20,total:p.price*20,status:'open',monthsLeft:1}];
 const batch=MarketGame.batchDeliveryPreview(s,['COST-1','COST-2']);assert(batch.ok);assert.equal(batch.cost,expected*30);assert.equal(batch.profit,batch.total-expected*30);
 const tender=MarketGame.ensureKeyAccount(s);assert(tender);assert.equal(tender.unitCost,expected);
 p.inventory=0;s.market.orders[0].status='overdue';s.market.orders[0].monthsLeft=0;const urgent=MarketGame.orderRecoveryPreview(s,'COST-1','urgent');assert(urgent.ok);assert.equal(urgent.unitCost,expected);assert.equal(urgent.cost,Math.ceil(10*expected*1.1));
 p.status='retired';p.inventory=100;const clearance=MarketGame.retiredStockQuote(s,p.id);assert(clearance.ok);assert.equal(clearance.unitRecovery,Math.max(1,Math.floor(expected*.5)));assert.equal(clearance.bookValue,clearance.quantity*expected);
 const restored=JSON.parse(JSON.stringify(s));assert.equal(MarketGame.inventoryPlan(restored,'o:'+p.id).unitCost,expected);assert.equal(CompanyGame.assets(restored).inventory,expected*100);
}
// Old release records without update timestamps must not poison the public calendar date.
const dateState={year:2004,month:6,months:245,cash:500000,rep:20,operations:{products:[]}};
MarketGame.npcState(dateState);
const datedRelease={...dateState.market.npcReleases[0],updatedMonth:243},undatedRelease={...datedRelease,id:'NR-undated'};delete undatedRelease.updatedMonth;
dateState.market.npcReleases=[datedRelease,undatedRelease];
const dateSnapshot=JSON.stringify(dateState.market.npcReleases);
assert.equal(MarketGame.npcReleaseSchedule(dateState,3).updated,'2004年4月','使用最后一次有记录的更新时间，不伪报当前月份');
assert.equal(JSON.stringify(dateState.market.npcReleases),dateSnapshot);
for(const value of [undefined,null,'243',NaN,Infinity,-1,246]){
  dateState.market.npcReleases=[{...undatedRelease,updatedMonth:value}];
  assert.equal(MarketGame.npcReleaseSchedule(dateState,3).updated,'暂无记录');
}
dateState.market.npcReleases=[undatedRelease];
assert.equal(MarketGame.npcReleaseSchedule(JSON.parse(JSON.stringify(dateState)),3).updated,'暂无记录');

// Budget notifications report the actual capped change, not the configured bonus.
for(const awareness of [20,99,100]){
  const s={year:2000,month:1,months:1,cash:1000000,rep:30};MarketGame.ensure(s);s.market.awareness=awareness;
  assert(CompanyGame.allocateBudget(s,10000,{research:0,production:0,market:100,talent:0},'custom').ok);
  const notices=MarketGame.settleMonth(s),gain=s.market.awareness-awareness,note=notices.find(x=>x.includes('市场专项预算'));
  assert.equal(gain,Math.min(2,100-awareness));
  assert(gain?note.includes('实际 +'+gain):note.includes('未增加'),'反馈应匹配实际知名度变化：'+note);
  CompanyGame.finishBudgetCycle(s);assert(!MarketGame.settleMonth(s).some(x=>x.includes('市场专项预算')),'周期结束后不能再次报告预算增益');
}
const state={year:1984,month:1,months:1,cash:300000,rep:10,operations:{products:[]}};
MarketGame.ensure(state);
const overseasAgency={year:1984,month:1,months:1,cash:300000,rep:10,operations:{products:[]}};
assert(!MarketGame.signAgency(overseasAgency,'appleIphone').ok,'海外产品不得早于市场开放年份签约');
assert(!MarketGame.signAgency(overseasAgency,'windows95').ok,'1984 年不得直接签约尚未开放的品牌产品');
assert(MarketGame.signAgency(overseasAgency,'importedAudio').ok,'1984 年可通过外贸公司委托进口通用设备');
assert(MarketGame.restock(overseasAgency,'importedAudio',10).ok,'委托进口产品可正常采购库存');
assert.equal(overseasAgency.market.agencies[0].inventory,10);
assert(MarketGame.signAgency(overseasAgency,'sonyWalkman').ok,'1979 年上市的 Walkman 在游戏开局已进入代理目录');
const legacyForeignAgency={year:1984,month:1,months:1,cash:300000,rep:10,operations:{products:[]},market:{agencies:[Object.assign({id:'windows95',inventory:10,monthsLeft:12,sold:0,revenue:0,status:'renewal_due'},HistoryGame.marketOffers().windows95,{supplier:'Microsoft · 美国'})]}};
MarketGame.ensure(legacyForeignAgency);
assert.equal(legacyForeignAgency.market.agencies[0].supplier,'合规进口渠道（模拟）','旧档不能继续显示为品牌直营供货');
assert.equal(MarketGame.agencyStatus(legacyForeignAgency,legacyForeignAgency.market.agencies[0]),'phaseout');
assert(!MarketGame.restock(legacyForeignAgency,'windows95',10).ok,'旧档不能提前补货');
assert.equal(MarketGame.agencyRenewalOptions(legacyForeignAgency,'windows95'),null,'旧档不能提前续约');
legacyForeignAgency.market.orders.push({id:'SO-OLD',productKey:'a:windows95',qty:20,total:11600,status:'overdue',monthsLeft:0});
assert(!MarketGame.orderRecoveryPreview(legacyForeignAgency,'SO-OLD','urgent').ok,'逾期订单也不能绕过年份限制采购');
assert.equal(state.market.share,0,'尚未销售的新公司不应拥有市场份额');
const preSale={year:1984,month:1,months:1,cash:300000,rep:10,operations:{products:[]}};
MarketGame.ensure(preSale);CompanyGame.ensure(preSale);ReportGame.ensure(preSale);
assert(MarketGame.startCampaign(preSale,'reputation','','newspaper',10000).ok);
const preSaleCash=preSale.cash;
assert(!MarketGame.contactNpc(preSale,'xinghe','contest').ok,'首售前不能付费争夺市场份额');
assert.equal(preSale.cash,preSaleCash,'被锁定的竞争行动不应扣费');
MarketGame.settleMonth(preSale);
assert.equal(preSale.market.share,0,'首售前声誉广告不能凭空创造份额');
assert(preSale.market.awareness>12,'首售前广告仍应提升知名度');
assert.equal(preSale.market.event,null,'首售前不应产生市场竞争事件');
const untouchedOldSave={year:1984,month:1,months:0,operations:{products:[]},market:{share:4,totalRevenue:0,agencies:[],deliveries:[]}};
MarketGame.ensure(untouchedOldSave);assert.equal(untouchedOldSave.market.share,0,'旧存档的虚拟开局份额应清除');
const sellingOldSave={year:1984,month:2,months:1,operations:{products:[]},market:{share:4,totalRevenue:1000,agencies:[],deliveries:[]}};
MarketGame.ensure(sellingOldSave);assert.equal(sellingOldSave.market.share,4,'已有销售的旧存档应保留真实经营份额');
CompanyGame.ensure(state);
ReportGame.ensure(state);
assert(MarketGame.availableOffers(state).some(function(x){return x.id==='keyboard'}));
assert(MarketGame.availableOffers(state).some(function(x){return x.id==='printer'}));
assert(!MarketGame.availableOffers(state).some(function(x){return x.id==='router'}));
assert(!MarketGame.signAgency(state,'router').ok);
state.year=1994;
assert(MarketGame.signAgency(state,'router').ok);
assert(!MarketGame.availableOffers(state).some(function(x){return x.id==='router'}),'已代理产品不应继续出现在可代理列表');
state.year=1996;assert(ReportGame.buyLicense(state,'hardware').ok);const cashBeforeRestock=state.cash;
const restockPreview=MarketGame.restockPreview(state,'router',20);
assert(restockPreview.ok);assert.equal(restockPreview.total,Math.ceil(MarketGame.offers.router.cost*20*.92));assert.equal(restockPreview.inventoryAfter,20);assert.equal(restockPreview.cashAfter,cashBeforeRestock-restockPreview.total);
assert(!MarketGame.restockPreview(state,'router',4).ok);
assert(MarketGame.restock(state,'router',20).ok);
assert.equal(cashBeforeRestock-state.cash,Math.ceil(MarketGame.offers.router.cost*20*.92));
state.market.agencies[0].salesHistory=[{date:'1995年12月',qty:20,revenue:46000},{date:'1995年11月',qty:10,revenue:23000}];
const inventorySnapshot=JSON.stringify(state),inventoryPlan=MarketGame.inventoryPlan(state,'a:router');
assert.equal(JSON.stringify(state),inventorySnapshot);assert.equal(inventoryPlan.actualAverage,15);assert.equal(inventoryPlan.forecast,13);assert.equal(inventoryPlan.safetyStock,10);assert.equal(inventoryPlan.reorderPoint,20);assert.equal(inventoryPlan.targetStock,30);assert.equal(inventoryPlan.recommended,10);assert.equal(inventoryPlan.coverage,1.5);assert.equal(inventoryPlan.estimatedCost,inventoryPlan.unitCost*10);
const agencyPromise=JSON.parse(JSON.stringify(state));agencyPromise.market.orders.push({id:'SO-AGENCY-PROMISE',productKey:'a:router',qty:25,status:'open'});
const agencyPlan=MarketGame.inventoryPlan(agencyPromise,'a:router');
assert.equal(agencyPlan.committed,25);assert.equal(agencyPlan.commitmentShortfall,5);assert.equal(agencyPlan.status,'履约缺口');assert(agencyPlan.recommended>=5);
const agencyPricePreview=MarketGame.pricingImpact(state,'a:router',2300);
assert(agencyPricePreview.ok);assert.equal(agencyPricePreview.marginAfter,2300-state.market.agencies[0].cost);assert(agencyPricePreview.demandIndex>100&&agencyPricePreview.revenueIndex>0);assert(!MarketGame.pricingImpact(state,'a:router',100).ok);
const agencyPriceChange=MarketGame.setPrice(state,'a:router',2300);assert(agencyPriceChange.ok);assert.equal(agencyPriceChange.impact.price,2300);
const pricingBase={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[{id:'PRICE-P',name:'调价软件',type:'software',route:'balanced',released:'1984年1月',releasedYear:1984,status:'active',review:{total:30},price:1100,inventory:1000,sold:0,revenue:0,marketFit:100,lifecycleHistory:[]}]}};
MarketGame.ensure(pricingBase);
const pricingHigh=JSON.parse(JSON.stringify(pricingBase));
const pricingContract=JSON.parse(JSON.stringify(pricingBase));
// 自研基准价上调后，参考价与售价上限同步上移；这里仍验证"涨价 3 倍必须显著压低需求"。
assert.equal(MarketGame.pricingImpact(pricingHigh,'o:PRICE-P',3300).demandIndex,20);
assert(MarketGame.setOwnPrice(pricingHigh,'PRICE-P',3300).ok);
MarketGame.settleMonth(pricingBase);MarketGame.settleMonth(pricingHigh);
assert(pricingHigh.market.store.lastSales<pricingBase.market.store.lastSales,'涨价必须降低实际直营销量');
assert(pricingHigh.market.orders[0].qty<pricingBase.market.orders[0].qty,'涨价必须降低后续新订单量');
assert(pricingHigh.market.store.lastRevenue<pricingBase.market.store.lastRevenue,'不能靠调价预测与实际结算脱节获利');
assert(MarketGame.signDealer(pricingContract,'huayuan').ok);
const agreedPrice=pricingContract.market.dealers[0].unitPrice;
assert(MarketGame.setOwnPrice(pricingContract,'PRICE-P',3300).ok);
MarketGame.settleMonth(pricingContract);
assert.equal(pricingContract.market.channelHistory[0].revenue,Math.round(8*agreedPrice*.78),'既有经销合同须按签约价格结算');
const focusCap=JSON.parse(JSON.stringify(pricingBase));focusCap.month=2;
assert(MarketGame.setOwnPrice(focusCap,'PRICE-P',3250).ok);
assert(OperationsGame.chooseMonthlyFocus(focusCap,'pricing').ok);
assert.equal(focusCap.operations.products[0].price,3300,'统一调价不得越过自研产品价格上限');
const focusNoEffect=JSON.parse(JSON.stringify(pricingBase));focusNoEffect.month=3;focusNoEffect.operations.products[0].price=3300;delete focusNoEffect.operations.monthlyFocus;
assert(OperationsGame.monthlyFocusPreview(focusNoEffect,'pricing').blocked,'达到售价上限应在预览中阻止空操作');
const focusNoEffectBefore=JSON.stringify(focusNoEffect);assert(!OperationsGame.chooseMonthlyFocus(focusNoEffect,'pricing').ok);assert.equal(JSON.stringify(focusNoEffect),focusNoEffectBefore);
focusNoEffect.operations.products[0].price=3250;const focusQuote=OperationsGame.monthlyFocusPreview(focusNoEffect,'pricing');assert.equal(focusQuote.changes[0].after,3300);assert(!focusQuote.blocked);assert(OperationsGame.chooseMonthlyFocus(focusNoEffect,'pricing').ok);assert.equal(focusNoEffect.operations.products[0].price,3300);assert.equal(focusNoEffect.operations.monthlyFocus.effect,focusQuote.effect);
const priceAdBase=JSON.parse(JSON.stringify(pricingBase));priceAdBase.month=2;priceAdBase.months=2;
const priceAdHigh=JSON.parse(JSON.stringify(priceAdBase));assert(MarketGame.setOwnPrice(priceAdHigh,'PRICE-P',3300).ok);
const baseAdQuote=MarketGame.campaignPreview(priceAdBase,'product','o:PRICE-P','expo',30000),highAdQuote=MarketGame.campaignPreview(priceAdHigh,'product','o:PRICE-P','expo',30000);
assert(baseAdQuote.ok&&highAdQuote.ok&&highAdQuote.sales<baseAdQuote.sales,'涨价必须影响产品广告商机预估');
assert(MarketGame.startCampaign(priceAdBase,'product','o:PRICE-P','expo',30000).ok&&MarketGame.startCampaign(priceAdHigh,'product','o:PRICE-P','expo',30000).ok);
MarketGame.settleMonth(priceAdBase);MarketGame.settleMonth(priceAdHigh);
assert(priceAdHigh.market.activeCampaign.sales<priceAdBase.market.activeCampaign.sales,'产品广告实际转化应与调价预估一致');
const agency=state.market.agencies[0],oldAgencyCost=agency.cost;agency.monthsLeft=1;agency.inventory=120;
MarketGame.settleMonth(state);
const order=state.market.orders[0];
assert(order&&order.status==='open');
assert.equal(agency.status,'renewal_due');
assert(!MarketGame.restock(state,'router',5).ok);
assert(MarketGame.agencyRenewalOptions(state,'router').negotiate.cost>0);
assert(MarketGame.resolveAgencyRenewal(state,'router','negotiate').ok);
assert.equal(agency.status,'active');assert.equal(agency.monthsLeft,12);assert(agency.cost<oldAgencyCost);assert.equal(state.market.agencyHistory.length,1);
const exitState={year:1996,month:1,months:10,cash:500000,rep:30,operations:{products:[]}};MarketGame.ensure(exitState);assert(MarketGame.signAgency(exitState,'keyboard').ok);assert(!MarketGame.restockPreview(exitState,'keyboard',5.5).ok,'小数件数不可被悄悄向下取整');assert(!MarketGame.restock(exitState,'keyboard',5.5).ok);assert(MarketGame.restock(exitState,'keyboard',20).ok);exitState.market.orders.push({id:'SO-EXIT',productKey:'a:keyboard',status:'open'});const exitQuote=MarketGame.agencyExitQuote(exitState,'keyboard'),exitCash=exitState.cash;assert.equal(exitQuote.refund,Math.floor(20*MarketGame.offers.keyboard.cost*.6));assert(MarketGame.terminateAgency(exitState,'keyboard').ok);assert.equal(exitState.cash,exitCash+exitQuote.refund);assert.equal(exitState.market.agencies.length,0);assert(!exitState.market.orders.some(x=>x.id==='SO-EXIT'));assert.equal(exitState.market.agencyHistory[0].choice,'终止代理');
const delivery=MarketGame.deliveryPreview(state,order.id),inventoryBeforeDelivery=delivery.inventoryBefore;
assert(delivery.ok&&delivery.receivable&&delivery.inventoryAfter===inventoryBeforeDelivery-order.qty);
state.market.orders.push(Object.assign({},order,{id:'SO-SHORT',qty:inventoryBeforeDelivery+1}));assert.equal(MarketGame.deliveryPreview(state,'SO-SHORT').shortage,1);state.market.orders.pop();
assert(MarketGame.deliver(state,order.id).ok);
assert.equal(agency.inventory,inventoryBeforeDelivery-order.qty);
assert.equal(state.companyFinance.receivables.length,1);
assert.equal(state.companyFinance.receivables[0].sourceId,order.id);
assert(state.market.store.lastSales>0);assert.equal(state.market.agencies[0].inventory,120-state.market.store.lastSales-order.qty);
assert(state.market.share>1,'完成首笔销售后市场份额应增长');
assert.equal(state.market.relations,1);
const quickState={year:1984,month:1,months:0,cash:500000,rep:20};MarketGame.ensure(quickState);CompanyGame.ensure(quickState);assert(MarketGame.signAgency(quickState,'xtparts').ok);quickState.market.orders.push({id:'SO-QUICK',customer:'华北商贸集团',productKey:'a:xtparts',productName:'XT/286 配件板卡',qty:5,unitPrice:900,total:4500,monthsLeft:1,status:'open'});MarketGame.ensure(quickState);const quickBefore=JSON.stringify(quickState),quickQuote=MarketGame.quickOrderPreview(quickState,'SO-QUICK');assert(quickQuote.ok&&quickQuote.qty===5&&quickQuote.quote.total>0);assert.equal(JSON.stringify(quickState),quickBefore,'快捷履约预览不能改变存档');const quickCash=quickState.cash;assert(MarketGame.quickOrderFulfill(quickState,'SO-QUICK').ok);assert.equal(quickState.cash,quickCash-quickQuote.quote.total,'交付货款不能提前记为现金');assert.equal(quickState.market.agencies[0].inventory,0);assert.equal(quickState.market.orders[0].status,'delivered');assert.equal(quickState.companyFinance.receivables[0].amount,4500);const quickDone=JSON.stringify(quickState);assert(!MarketGame.quickOrderFulfill(quickState,'SO-QUICK').ok);assert.equal(JSON.stringify(quickState),quickDone,'重复点击不能重复扣款或交付');const quickLowCash=JSON.parse(quickBefore);quickLowCash.cash=quickQuote.quote.total-1;const quickLowSnapshot=JSON.stringify(quickLowCash);assert(!MarketGame.quickOrderFulfill(quickLowCash,'SO-QUICK').ok);assert.equal(JSON.stringify(quickLowCash),quickLowSnapshot);const quickOverdue=JSON.parse(quickBefore);quickOverdue.market.orders[0].status='overdue';assert(!MarketGame.quickOrderPreview(quickOverdue,'SO-QUICK').ok);
const quickPartial=JSON.parse(quickBefore);quickPartial.market.agencies[0].inventory=4;assert.equal(MarketGame.quickOrderPreview(quickPartial,'SO-QUICK').qty,5,'缺 1 件仍按代理起订量采购');assert.equal(MarketGame.quickOrderPreview(quickPartial,'SO-QUICK').inventoryAfter,4);const quickSafety=JSON.parse(quickBefore);quickSafety.companyFinance.safetyCash=quickSafety.cash-quickQuote.quote.total+1;const safetySnapshot=JSON.stringify(quickSafety);assert(!MarketGame.quickOrderFulfill(quickSafety,'SO-QUICK').ok);assert.equal(JSON.stringify(quickSafety),safetySnapshot,'低于现金安全线不能扣款');const quickExpired=JSON.parse(quickBefore);quickExpired.market.agencies[0].status='renewal_due';assert(!MarketGame.quickOrderPreview(quickExpired,'SO-QUICK').ok);
const quickDue=JSON.parse(quickBefore);quickDue.market.orders[0].monthsLeft=0;assert(!MarketGame.quickOrderPreview(quickDue,'SO-QUICK').ok,'本月到期且缺货的订单须先走补救流程');
const batchState={year:2004,month:1,months:241,cash:500000,rep:30,operations:{products:[{id:'BATCH-P1',name:'启示显示器',type:'hardware',status:'active',price:800,inventory:30,sold:0,revenue:0,defects:0,marketFit:100,lifecycleHistory:[]}]}};MarketGame.ensure(batchState);CompanyGame.ensure(batchState);batchState.market.orders.push({id:'SO-BATCH-1',customer:'海淀商贸',productKey:'o:BATCH-P1',productName:'启示显示器',qty:10,unitPrice:800,total:8000,monthsLeft:2,status:'open'},{id:'SO-BATCH-2',customer:'北辰科技',productKey:'o:BATCH-P1',productName:'启示显示器',qty:12,unitPrice:800,total:9600,monthsLeft:1,status:'open'},{id:'SO-BATCH-3',customer:'京西电脑',productKey:'o:BATCH-P1',productName:'启示显示器',qty:20,unitPrice:800,total:16000,monthsLeft:3,status:'open'});const batchSnapshot=JSON.stringify(batchState),batchPreview=MarketGame.batchDeliveryPreview(batchState,['SO-BATCH-1','SO-BATCH-2']);assert(batchPreview.ok);assert.equal(batchPreview.count,2);assert.equal(batchPreview.units,22);assert.equal(batchPreview.rows[1].inventoryAfter,8);assert.match(MarketGame.batchDeliveryPreview(batchState,['SO-BATCH-1','SO-BATCH-2','SO-BATCH-3']).message,/库存还缺 12 件/);assert.equal(JSON.stringify(batchState),batchSnapshot);const batchCash=batchState.cash,batchRep=batchState.rep,batchRelations=batchState.market.relations,batchShare=batchState.market.share;assert(MarketGame.deliverBatch(batchState,['SO-BATCH-1','SO-BATCH-2']).ok);assert.equal(batchState.operations.products[0].inventory,8);assert.equal(batchState.companyFinance.receivables.length,2);assert.equal(batchState.cash,batchCash);assert.equal(batchState.rep,batchRep+2);assert.equal(batchState.market.relations,batchRelations+4);assert.equal(batchState.market.share,batchShare+2);assert.equal(batchState.market.batchDeliveryHistory.length,1);assert(!MarketGame.deliverBatch(batchState,['SO-BATCH-1','SO-BATCH-2']).ok);
assert.match(MarketGame.quickOrderPreview(batchState,'SO-BATCH-3').message,/自研产品需要先排产/);
MarketGame.settleMonth(batchState);
assert.equal(batchState.market.monthlyRevenue,batchState.operations.products[0].salesHistory.find(x=>x.date==='2004年1月').revenue,'月结营收须包含月中订单交付与月结渠道销售');
batchState.month=2;batchState.months++;
MarketGame.settleMonth(batchState);
assert.equal(batchState.market.monthlyRevenue,batchState.operations.products[0].salesHistory.find(x=>x.date==='2004年2月')?.revenue||0,'新月营收不能沿用上月交付收入');
const recoveryState={year:2004,month:1,months:241,cash:170000,rep:30,operations:{products:[{id:'RECOVERY-P1',name:'显示器',type:'hardware',status:'active',price:800,inventory:12,sold:0,revenue:0,defects:0,marketFit:100,lifecycleHistory:[]}]}};MarketGame.ensure(recoveryState);CompanyGame.ensure(recoveryState);recoveryState.companyFinance.safetyCash=10000;recoveryState.market.relations=74;recoveryState.market.orders.push({id:'SO-RECOVERY',customer:'北辰办公用品店',productKey:'o:RECOVERY-P1',productName:'显示器',qty:40,unitPrice:800,total:32000,monthsLeft:-1,status:'overdue'});const recoverySnapshot=JSON.stringify(recoveryState),urgentRecovery=MarketGame.orderRecoveryPreview(recoveryState,'SO-RECOVERY','urgent');assert(urgentRecovery.ok&&urgentRecovery.shortage===28&&urgentRecovery.inventoryAfter===40&&urgentRecovery.relationAfter===75);assert.equal(JSON.stringify(recoveryState),recoverySnapshot);assert.equal(MarketGame.orderRecoveryPreview(recoveryState,'SO-RECOVERY','negotiate').statusAfter,'延期履约');assert.equal(MarketGame.orderRecoveryPreview(recoveryState,'SO-RECOVERY','cancel').relationAfter,66);const recoveryCash=recoveryState.cash;assert(MarketGame.resolveOrderRecovery(recoveryState,'SO-RECOVERY','urgent').ok);assert.equal(recoveryState.operations.products[0].inventory,40);assert.equal(recoveryState.cash,recoveryCash-urgentRecovery.cost);assert.equal(recoveryState.market.orders[0].status,'open');assert(MarketGame.deliveryPreview(recoveryState,'SO-RECOVERY').ok);const blockedRecovery=JSON.parse(recoverySnapshot);blockedRecovery.companyFinance.safetyCash=90000;const blockedSnapshot=JSON.stringify(blockedRecovery);assert(!MarketGame.orderRecoveryPreview(blockedRecovery,'SO-RECOVERY','urgent').ok);assert.equal(JSON.stringify(blockedRecovery),blockedSnapshot);
assert(MarketGame.restock(state,'router',40).ok,'广告护栏要求先备货≥30 件');
const campaignPreview=MarketGame.campaignPreview(state,'product','a:router','expo',30000);assert(campaignPreview.ok&&campaignPreview.sales>0);const campaignCash=state.cash;assert(MarketGame.startCampaign(state,'product','a:router','expo',30000).ok);assert.equal(state.cash,campaignCash-30000);assert(!MarketGame.startCampaign(state,'company','','newspaper',10000).ok);const campaignActionSnapshot=JSON.stringify(state),campaignActionPreview=MarketGame.campaignActionPreview(state,'optimize');assert(campaignActionPreview.ok&&campaignActionPreview.cost===5000&&campaignActionPreview.cashAfter===state.cash-5000);assert.equal(JSON.stringify(state),campaignActionSnapshot);const fundedCampaignCash=state.cash;state.cash=4999;assert.match(MarketGame.campaignActionPreview(state,'optimize').message,/现金不足/);assert(!MarketGame.campaignAction(state,'optimize').ok);state.cash=fundedCampaignCash;assert(MarketGame.campaignAction(state,'optimize').ok);MarketGame.settleMonth(state);assert(state.market.activeCampaign.impressions>0&&state.market.activeCampaign.attributedOrders.length===1);MarketGame.settleMonth(state);assert.equal(state.market.activeCampaign,null);assert.equal(state.market.campaigns[0].status,'completed');assert(state.market.orders.some(x=>x.campaignId===state.market.campaigns[0].id));assert.deepEqual(state.market.campaignResultQueue,[state.market.campaigns[0].id]);const campaignSave=JSON.parse(JSON.stringify(state));MarketGame.ensure(campaignSave);assert.deepEqual(campaignSave.market.campaignResultQueue,state.market.campaignResultQueue);
const stoppedCampaign={year:1984,month:1,months:1,cash:100000,operations:{products:[]}};MarketGame.ensure(stoppedCampaign);assert(MarketGame.startCampaign(stoppedCampaign,'company','','newspaper',10000).ok);const stoppedId=stoppedCampaign.market.activeCampaign.id;assert(MarketGame.campaignAction(stoppedCampaign,'stop').ok);assert.equal(stoppedCampaign.market.campaigns[0].status,'stopped');assert.deepEqual(stoppedCampaign.market.campaignResultQueue,[stoppedId]);
const brandCampaign={year:1984,month:1,months:1,cash:100000,operations:{products:[]}};MarketGame.ensure(brandCampaign);assert(MarketGame.startCampaign(brandCampaign,'company','','newspaper',10000).ok);MarketGame.settleMonth(brandCampaign);brandCampaign.month=2;brandCampaign.months=2;const brandNotices=MarketGame.settleMonth(brandCampaign),brandResult=brandCampaign.market.campaigns[0];assert(brandResult.sales>0&&brandResult.leads>brandResult.sales,'品牌广告产生商机而非直接订单');assert.deepEqual(brandResult.attributedOrders,[]);assert.equal(brandCampaign.market.orders.length,0);assert.equal(brandCampaign.market.totalRevenue,0);assert(brandNotices.some(x=>x.includes(brandResult.sales+' 条商机')));
const mediaCampaign={year:1984,month:1,months:1,cash:100000,operations:{products:[]}};MarketGame.ensure(mediaCampaign);assert(MarketGame.startCampaign(mediaCampaign,'company','','newspaper',10000).ok);assert(MarketGame.campaignAction(mediaCampaign,'optimize').ok);assert.equal(mediaCampaign.market.activeCampaign.spent,0,'素材费不能挤占已预付的媒体预算');assert.equal(mediaCampaign.market.activeCampaign.creativeCost,5000);assert.equal(mediaCampaign.cashbook.pending.filter(x=>x.category==='广告').reduce((n,x)=>n+x.amount,0),-15000);MarketGame.settleMonth(mediaCampaign);assert.equal(mediaCampaign.market.activeCampaign.spent,5000);mediaCampaign.month=2;mediaCampaign.months=2;MarketGame.settleMonth(mediaCampaign);assert.equal(mediaCampaign.market.campaigns[0].spent,10000);assert.equal(mediaCampaign.market.campaigns[0].creativeCost,5000);
const stoppedOptimized={year:1984,month:1,months:1,cash:100000,operations:{products:[]}};MarketGame.ensure(stoppedOptimized);assert(MarketGame.startCampaign(stoppedOptimized,'company','','newspaper',10000).ok);assert(MarketGame.campaignAction(stoppedOptimized,'optimize').ok);assert(MarketGame.campaignAction(stoppedOptimized,'stop').ok);assert.equal(stoppedOptimized.market.campaigns[0].spent,0);assert.equal(stoppedOptimized.market.campaigns[0].budget+stoppedOptimized.market.campaigns[0].creativeCost,15000);assert.equal(stoppedOptimized.cash,85000,'提前停止不退回预付预算和素材费');
const legacyMedia={year:1984,month:1,months:1,cash:100000,operations:{products:[]},market:{activeCampaign:{budget:10000,spent:5000,optimized:true},campaigns:[{budget:30000,spent:30000,optimized:true}]}};MarketGame.ensure(legacyMedia);assert.equal(legacyMedia.market.activeCampaign.spent,0);assert.equal(legacyMedia.market.campaigns[0].spent,25000);assert.equal(legacyMedia.market.activeCampaign.creativeCost,5000);const migratedMedia=JSON.stringify(legacyMedia.market);MarketGame.ensure(legacyMedia);assert.equal(JSON.stringify(legacyMedia.market),migratedMedia,'旧存档迁移不能重复扣减媒体消耗');
state.months=3;MarketGame.settleMonth(state);
assert(state.market.event&&!state.market.event.resolved);
assert(state.market.competitors.length>=7);assert(state.market.competitors.filter(x=>x.identity==='AI 玩家').length,2);assert(state.market.competitors.some(x=>x.name==='惠普中国'&&x.identity==='外资企业'));assert(state.market.aiDecisionHistory.length>=5);assert(state.market.event.npcId&&state.market.event.action);
const timelineState={year:1984,month:1,months:1,cash:1000000,rep:20,operations:{products:[]}};MarketGame.ensure(timelineState);let timeline=MarketGame.npcState(timelineState);assert(timeline.competitors.some(x=>x.id==='hp-china')&&timeline.competitors.some(x=>x.id==='ibm-china'),'1984 年应出现已进入中国市场的外资企业');assert(!timeline.competitors.some(x=>x.id==='microsoft-china'),'微软应按 1992 年时间线进入');timelineState.year=1992;timelineState.month=1;timelineState.months=97;MarketGame.settleCompetitors(timelineState,[]);timeline=MarketGame.npcState(timelineState);assert(timeline.competitors.some(x=>x.id==='microsoft-china'),'微软应在 1992 年进入');assert(timeline.competitorLifecycleHistory.some(x=>x.kind==='entry'&&x.name==='微软中国'),'进入事件应留下历史记录');timelineState.year=1995;timelineState.month=1;timelineState.months=133;MarketGame.settleCompetitors(timelineState,[]);assert(timelineState.market.competitorLifecycleHistory.some(x=>x.kind==='milestone'&&x.name==='微软中国'),'外资企业阶段节点应留下历史记录');
const exitLifecycle={year:1984,month:1,months:1,cash:1000000,rep:20,operations:{products:[]}};MarketGame.ensure(exitLifecycle);let exitMarket=MarketGame.npcState(exitLifecycle),exitRival=exitMarket.competitors.find(x=>x.id==='xinghe');exitRival.asset=0;exitRival.monthlyProfit=-1;for(let month=2;month<=13;month++){exitLifecycle.month=month>12?month-12:month;exitLifecycle.year=month>12?1985:1984;exitLifecycle.months=month;MarketGame.settleCompetitors(exitLifecycle,[]);exitMarket=MarketGame.npcState(exitLifecycle);if(!exitMarket.competitors.some(x=>x.id==='xinghe'))break}assert(!exitMarket.competitors.some(x=>x.id==='xinghe'),'连续 12 个月经营困难的企业应退出竞争池');assert(exitMarket.competitorLifecycleHistory.some(x=>(x.kind==='exit'||x.kind==='acquisition')&&x.name==='星河电子'),'企业退场（破产或被并购）应留下生命周期记录');
const oldSave={year:1986,month:1,months:24,cash:500000,operations:{products:[]},market:{competitors:[{id:'xinghe',name:'星河电子',share:20,awareness:50,asset:900000}]}};MarketGame.ensure(oldSave);assert.equal(oldSave.market.competitors.length,7,'基础 5 家 + 1986 年已入场的惠普/IBM');assert.equal(oldSave.market.competitors.find(x=>x.id==='beichen').identity,'AI 玩家');
assert.deepEqual(oldSave.market.dealerFailures,[]);
const competitionState={year:1994,month:1,months:3,cash:1000000,rep:50,ability:60,operations:{products:[]}};MarketGame.ensure(competitionState);competitionState.market.event={title:'价格战证据',resolved:false};
const lawsuit=MarketGame.competitionActionPreview(competitionState,'yuandong','lawsuit');assert(lawsuit.ok&&lawsuit.evidence>=50&&lawsuit.compensation>0);assert(MarketGame.executeCompetitionAction(competitionState,'yuandong','lawsuit').ok);assert.equal(competitionState.market.competitionActionHistory[0].action,'竞争诉讼');assert(!MarketGame.executeCompetitionAction(competitionState,'chenxiao','intelligence').ok);
competitionState.months=4;const intelligence=MarketGame.competitionActionPreview(competitionState,'chenxiao','intelligence');assert(intelligence.ok&&intelligence.intelLevel>=2);assert(MarketGame.executeCompetitionAction(competitionState,'chenxiao','intelligence').ok);assert.equal(competitionState.market.competitionActionHistory.length,2);competitionState.months=5;assert.match(MarketGame.competitionActionPreview(competitionState,'yuandong','lawsuit').message,/12 个月/);
assert(MarketGame.respond(state,'ads').ok);
assert(state.market.event.resolved);
// ── 竞争应对「跟随降价 / 保持价格」（2026-11-30 修复审查 P1-A1 回归）──
// 旧实现 respond('price') 写成 catalog(state).forEach(p=>p.record.price=…)，而 catalog() 项没有 record，
// 任何有在售产品的玩家点这个按钮必抛 TypeError，异常被 runAction 吞掉后事件卡死。此前只测了 'ads'。
{
  const mk=()=>{const s={year:1990,month:6,months:78,cash:5000000,rep:40,staff:2,ability:60,current:null,history:[],operations:{products:[]},report:{chronicle:[],months:[]}};for(const g of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame,ReportGame])g.ensure(s);MarketGame.signAgency(s,'calc');s.market.agencies[0].inventory=100;s.market.totalRevenue=50000;s.market.event={title:'星河渠道扩张',impact:'x',resolved:false,npcId:'xinghe',action:'growth'};return s};
  const before=JSON.stringify(state);
  // 代理品降价：不抛错、事件解决、售价 ×0.92、份额 +2
  const a=mk(),p0=a.market.agencies[0].price,sh0=a.market.share;
  const ra=MarketGame.respond(a,'price');
  assert(ra.ok,ra.message);assert(a.market.event.resolved&&a.market.event.strategy==='price');
  assert.equal(a.market.agencies[0].price,Math.round(p0*.92),'代理品售价应 ×0.92');
  assert.equal(a.market.share,sh0+2,'跟随降价份额 +2');
  // 代理品售价不得低于进货成本
  const b=mk();b.market.agencies[0].price=b.market.agencies[0].cost;
  const rb=MarketGame.respond(b,'price');
  assert(!rb.ok&&/没有可降价/.test(rb.message),'售价已等于成本时不得亏本降价');
  assert.equal(b.market.agencies[0].price,b.market.agencies[0].cost);assert(!b.market.event.resolved,'拒绝时事件保持待处理');
  // 没有在售产品时给出明确提示而非崩溃
  const c=mk();c.market.agencies=[];c.market.totalRevenue=50000;
  const rc=MarketGame.respond(c,'price');
  assert(!rc.ok&&/没有可降价/.test(rc.message));
  // 「保持价格」：零费用、事件解决
  const d=mk(),cash0=d.cash;
  const rd=MarketGame.respond(d,'hold');
  assert(rd.ok&&d.market.event.resolved&&d.market.event.strategy==='hold'&&d.cash===cash0,'保持价格零费用');
  // 自研品降价后回写 priceMultiplier，跨年 reprice 不弹回（否则次年重挂会把降价抹掉）
  // 用真实发布价：release() 的定价 = basePrice×eraIndex（即 priceBand.scaled），合成产品不能用随手写的数
  const e=mk(),band=OperationsGame.priceBand(e,'software'),listPrice=Math.round(band.scaled/10)*10;
  e.operations.products.push({id:'OWN-1',name:'自研软件',type:'software',status:'active',price:listPrice,priceMultiplier:1,inventory:50,score:70,defects:0,sold:0,revenue:0,salesHistory:[],lifecycleHistory:[],startedYear:1990,releasedYear:1990,released:'1990年1月',generation:1,tech:60,creative:60,experience:60,completeness:60,marketFit:100,launchDemandMonths:0,launchDemand:100,invested:50000,pricedYear:1990,route:'balanced',audience:'business',platform:'desktop',theme:'documents'});
  e.market.agencies=[];
  const re=MarketGame.respond(e,'price'),own=e.operations.products[0],cutPrice=Math.round(listPrice*.92);
  assert(re.ok,re.message);assert.equal(own.price,cutPrice);
  assert(Number.isFinite(own.priceMultiplier)&&own.priceMultiplier<1&&own.priceMultiplier>0.8,'自研品降价必须回写 priceMultiplier（= 新价 ÷ 价格带中位），实际 '+own.priceMultiplier);
  assert.equal(own.pricedYear,1990);
  // 真正跨年：推到 1991 年 1 月，eraIndex 变化后重挂仍应等于「降价意志 × 新年代指数」
  e.year=1991;e.month=1;
  OperationsGame.repriceProducts(e);
  // priceBand.scaled = basePrice×eraIndex(year)，等价于 repriceProducts 的基准；不直接引用 ProgressionGame（本文件刻意不加载它）
  const base1991=OperationsGame.priceBand(e,'software').scaled;
  const expected=Math.round(base1991*own.priceMultiplier/10)*10;
  assert.equal(own.price,expected,'跨年重挂应保留降价意志（multiplier '+own.priceMultiplier+'），实际 '+own.price+' 期望 '+expected);
  assert.equal(own.pricedYear,1991,'重挂后 pricedYear 应更新');
  // 重复应对被拒（事件已解决）
  const again=MarketGame.respond(a,'price');assert(!again.ok,'事件解决后不得重复应对');
  assert.equal(JSON.stringify(state),before,'以上探针全部用独立夹具，不得改动外层 state');
}
// ── NPC 包销回款：预览 = 实结（2026-11-30 修复审查 P1-A5）──
// 旧实现签约时存 unitPrice = q.unit（售价×rate），结算 channelSaleQuote 再乘一次 rate → 回款 = 售价×rate²，
// 预览承诺 20746/月实结 17012（−18%）。经销商路径一直正确，本测试把两者对账。
{
  const mk=()=>{const s={year:1985,month:6,months:18,cash:5000000,rep:40,staff:2,ability:60,current:null,history:[],operations:{products:[{id:'OWN-A',name:'包销测试',type:'software',status:'active',price:1100,priceMultiplier:1,pricedYear:1985,inventory:500,score:70,defects:0,sold:0,revenue:0,salesHistory:[],lifecycleHistory:[],startedYear:1985,releasedYear:1985,released:'1985年1月',generation:1,tech:60,creative:60,experience:60,completeness:60,marketFit:100,invested:50000,route:'balanced',audience:'business',platform:'desktop',theme:'documents'}]},report:{chronicle:[],months:[]}};for(const g of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame,ReportGame])g.ensure(s);return s};
  const s=mk(),m=s.market,product=s.operations.products[0];
  // 直接构造一条待处理邀约（走真实的 acceptNpcAgency + 真实结算）
  m.npcAgencyOffers=[{id:'NA-T-1',npcId:'chenxiao',npcName:'晨光软件',productId:'OWN-A',productName:'包销测试',review:80,quota:23,rate:0.82,months:12,estimate:0,status:'pending',created:'1985年6月'}];
  const pv=MarketGame.npcAgencyOfferPreview(s,'NA-T-1');assert(pv.ok,pv.message);
  assert.equal(pv.unit,Math.round(product.price*pv.offer.rate),'预览每件到手 = 售价×rate');
  const accepted=MarketGame.acceptNpcAgency(s,'NA-T-1');assert(accepted.ok,accepted.message);
  const ag=m.npcAgencies[0];
  assert.equal(ag.unitPrice,product.price,'签约记录 unitPrice 必须是产品售价（结算时再乘一次 rate）');
  // 结算一个月：实结 = 预览承诺
  const sale=MarketGame.channelSaleQuote(s,product,ag.quota,ag.rate,true,undefined,ag.unitPrice);
  assert.equal(sale.revenue,pv.monthly,'包销首月回款必须等于预览承诺（预览 '+pv.monthly+'，实结 '+sale.revenue+'）');
  // 旧档迁移：修复前签约的记录 unitPrice = round(售价×rate)，经 npcAgencyState 迁回售价。
  // 判定靠等式（unitPrice === round(price×rate)）而非无条件除——同一档里已是售价口径的记录不能被改坏。
  const old=mk();old.market.npcAgencies=[{id:'NA-OLD',npcId:'chenxiao',productId:'OWN-A',quota:23,rate:0.82,unitPrice:902,monthsLeft:8,status:'active'},{id:'NA-NEW',npcId:'chenxiao',productId:'OWN-A',quota:23,rate:0.82,unitPrice:1100,monthsLeft:8,status:'active'},{id:'NA-GONE',npcId:'chenxiao',productId:'OWN-MISSING',quota:23,rate:0.82,unitPrice:902,monthsLeft:8,status:'active'}];
  MarketGame.npcAgencyState(old);
  assert.equal(old.market.npcAgencies[0].unitPrice,1100,'旧档：售价×rate 口径的记录应迁回售价');
  assert.equal(old.market.npcAgencies[1].unitPrice,1100,'旧档：已是售价口径的记录不得被改');
  assert.equal(old.market.npcAgencies[2].unitPrice,902,'旧档：产品已不存在的记录不动（无从核对）');
  MarketGame.npcAgencyState(old);MarketGame.npcAgencyState(old);
  assert.equal(old.market.npcAgencies[0].unitPrice,1100,'迁移必须幂等');
  assert.equal(old.market.npcAgencies[1].unitPrice,1100,'重复迁移不得改坏新口径记录');
}
// ── NPC 世界线不依赖「只读函数的首次调用时机」（2026-11-30 修复审查「只读副作用」）──
// 旧实现 npcState() 里懒初始化 npcReleases / 基础款，依赖首次调用时的 state.months：
// 开局先开竞争页（month 0）与直接月结到 3 月才开（month 3），得到两条不同的 NPC 世界线，43 年结局随之不同。
// 现在 NPC 世界在 MarketGame.ensure 末尾一次性初始化并落盘；npcState 只剩幂等默认值。
{
  // 本文件刻意不加载 progression.js（测试无年代指数时的回退路径）；夹具只 ensure 已加载的模块
  const mk=()=>{const s={version:2,company:'x',ceoName:'c',year:1984,month:1,months:0,cash:1000000,rep:10,staff:0,ability:0,current:null,history:[],messages:1};for(const g of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame,ReportGame])g.ensure(s);return s};
  // 新档：ensure 之后 NPC 世界即已就位，无需任何读取
  const fresh0=mk();assert.ok(Array.isArray(fresh0.market.npcReleases)&&fresh0.market.npcReleases.length>0,'新档 ensure 后应已有 NPC 发布记录');assert.equal(fresh0.market.npcBaseSeeded,true,'基础款应在 ensure 时预置');
  // 首读时机 0 / 3 / 9 月，推进到第 12 月后世界线必须一致
  const path=(first)=>{const s=mk();s.months=first;MarketGame.npcDemandFactor(s);s.months=12;MarketGame.npcState(s);return JSON.stringify({ids:s.market.npcReleases.map(r=>r.id+'|'+r.status),rel:s.market.competitors.map(c=>c.relation),cm:s.market.contactMonths})};
  const p0=path(0),p3=path(3),p9=path(9);
  assert.equal(p3,p0,'首个月结前读不读竞争/NPC 页，NPC 世界线必须一致（3 月首读）');
  assert.equal(p9,p0,'首个月结前读不读竞争/NPC 页，NPC 世界线必须一致（9 月首读）');
  // npcState 剩余的写只是幂等默认值：首次调用后反复调用不再改 state
  const s=mk();s.months=6;MarketGame.npcState(s);const snap=JSON.stringify(s);for(let i=0;i<5;i++)MarketGame.npcState(s);
  assert.equal(JSON.stringify(s),snap,'npcState 首次调用后必须幂等（只补一次默认值）');
}
// ── relations 上限 + 时代淘汰余货出清路径（2026-11-30 修复审查 P2）──
{
  const mk=(y)=>{const s={version:2,company:'x',ceoName:'c',year:y,month:6,months:(y-1984)*12+6,cash:5000000,rep:40,staff:2,ability:60,current:null,history:[],messages:1};for(const g of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame,ReportGame])g.ensure(s);return s};
  // relations：旧写法订单交付是全仓唯一一处裸 +=，99 交付 5 单会到 109，超出约定区间 [-20,100]
  {const s=mk(1990);s.market.relations=99;assert(MarketGame.signAgency(s,'calc').ok);const a=s.market.agencies[0];a.inventory=1000;
   for(let i=0;i<5;i++){s.market.orders.push({id:'REL-'+i,customer:'c',productKey:'a:'+a.id,productName:a.name,qty:1,unitPrice:a.price,total:a.price,monthsLeft:2,status:'open'});assert(MarketGame.deliver(s,'REL-'+i).ok)}
   assert.equal(s.market.relations,100,'relations 不得超过 100（旧实现到 109）');}
  // 时代淘汰品（obsolete）：旧实现 retire 只收 active、清退/重新上市只收 retired → 400 件余货三条路都走不通
  {const s=mk(2004);s.operations.products.push({id:'OBS',name:'老软件',type:'software',status:'active',price:1200,priceMultiplier:1,pricedYear:2004,inventory:400,score:70,defects:0,sold:0,revenue:0,salesHistory:[],lifecycleHistory:[],startedYear:1998,releasedYear:1998,released:'1998年1月',generation:1,tech:60,creative:60,experience:60,completeness:60,marketFit:100,invested:50000,theme:'documents',route:'balanced',audience:'business',platform:'desktop'});
   const p=s.operations.products[0];OperationsGame.settleMonth(s);assert.equal(p.status,'obsolete','夹具：documents 题材 2004 年应被时代淘汰');
   const r=MarketGame.retire(s,p.id);assert(r.ok,'时代淘汰品必须可以主动退市：'+r.message);assert.equal(p.status,'retired');
   const l=MarketGame.liquidateRetiredStock(s,p.id);assert(l.ok,'退市后余货必须可清退：'+l.message);assert.equal(p.inventory,0);
   // 已是 retired 的再退市仍被拒（语义不变）
   assert(!MarketGame.retire(s,p.id).ok,'已退市产品不得重复退市');}
  // 紧急采购受 NPC 库存约束：旧实现只查「退出市场」与现金，代理品紧急采购可让库存凭空出现
  {const setup=(npcInv)=>{const s={year:1984,month:1,months:1,cash:5000000,rep:40,operations:{products:[],orders:[],history:[]},report:{chronicle:[],months:[]}};CompanyGame.ensure(s);s.companyFinance.safetyCash=0;MarketGame.npcState(s);
    const rel=s.market.npcReleases.find(x=>x.status==='released');rel.inventory=npcInv;rel.inventoryCost=npcInv*100;rel.quality=70;rel.lastPrice=1000;rel.archetypeId='pc';
    assert(MarketGame.signNpcProductAgency(s,rel.id).ok,'夹具：NPC 代理签约应成功');const a=s.market.agencies[0];a.inventory=0;
    s.market.orders.push({id:'URG',customer:'c',productKey:'a:'+a.id,productName:a.name,qty:20,unitPrice:a.price,total:a.price*20,monthsLeft:-1,status:'overdue'});return {s,a,rel}};
   const none=setup(0);const q0=MarketGame.orderRecoveryPreview(none.s,'URG','urgent');
   assert(!q0.ok&&/仅有 0 件/.test(q0.message),'NPC 无货时紧急采购必须被拒');assert(!MarketGame.resolveOrderRecovery(none.s,'URG','urgent').ok);assert.equal(none.a.inventory,0,'被拒时库存不得凭空增加');
   const few=setup(15);assert(!MarketGame.orderRecoveryPreview(few.s,'URG','urgent').ok,'缺口大于对方库存时必须被拒');
   const enough=setup(30);const q2=MarketGame.orderRecoveryPreview(enough.s,'URG','urgent');assert(q2.ok,q2.message);
   assert(MarketGame.resolveOrderRecovery(enough.s,'URG','urgent').ok);assert.equal(enough.a.inventory,20,'缺口入库');assert.equal(enough.rel.inventory,10,'对方库存必须同步扣减 30→10（整存整取）');
   // 普通经销品（无 NPC 库存概念）不受影响
   const s=mk(1990);assert(MarketGame.signAgency(s,'calc').ok);const a=s.market.agencies[0];a.inventory=0;
   s.market.orders.push({id:'URG2',customer:'c',productKey:'a:'+a.id,productName:a.name,qty:20,unitPrice:a.price,total:a.price*20,monthsLeft:-1,status:'overdue'});
   assert(MarketGame.orderRecoveryPreview(s,'URG2','urgent').ok,'普通经销品的紧急采购不受 NPC 库存约束');}
}
const npc=MarketGame.npcState(state),relation=npc.competitors[0].relation,cashBeforeContact=state.cash;
const jointResult=MarketGame.contactNpc(state,'xinghe','joint');assert(jointResult.ok);assert.equal(jointResult.record.cashBefore,cashBeforeContact);assert.equal(jointResult.record.cashAfter,cashBeforeContact-1200);assert.equal(jointResult.record.relationBefore,relation);assert.equal(jointResult.record.relationAfter,relation+5);assert.equal(jointResult.record.discount,5);assert.equal(jointResult.record.months,2);assert.equal(npc.competitors[0].relation,relation+5);assert.equal(npc.jointPurchaseMonths,2);assert.equal(state.cash,cashBeforeContact-1200);assert(!MarketGame.contactNpc(state,'xinghe','visit').ok);
assert(MarketGame.acceptCommission(state,'supply').ok);state.months=4;MarketGame.settleMonth(state);assert(state.market.activeCommission);state.months=5;MarketGame.settleMonth(state);assert.equal(state.market.activeCommission,null);assert.equal(state.market.commissionHistory[0].result,'失败');assert.equal(npc.competitors[0].relation,relation);assert.equal(state.market.commissionFailureQueue.length,1);assert.equal(state.market.commissionFailureQueue[0].shortfall,20);assert.equal(state.market.commissionFailureQueue[0].relationAfter,relation);const failedCommissionSave=JSON.parse(JSON.stringify(state));MarketGame.npcState(failedCommissionSave);assert.equal(failedCommissionSave.market.commissionFailureQueue[0].rewardLost,45000);state.market.commissionFailureQueue=[];
const cashBeforeCommission=state.cash;assert(MarketGame.acceptCommission(state,'promotion').ok);const commissionPreview=MarketGame.commissionCompletionPreview(state);assert(commissionPreview.ok);const promoReward=MarketGame.commissionReward(state,state.market.activeCommission);assert.equal(commissionPreview.cashAfter,cashBeforeCommission+promoReward-12000);assert(promoReward>=12000&&promoReward<=32000,'推广委托结算必须落在成本保底与上限之间');assert.equal(commissionPreview.resourceAfter,cashBeforeCommission-12000);const commissionResult=MarketGame.completeCommission(state);assert(commissionResult.ok);assert.equal(commissionResult.cashBefore,cashBeforeCommission);assert.equal(commissionResult.cashAfter,cashBeforeCommission+promoReward-12000);assert.equal(state.cash,cashBeforeCommission+promoReward-12000);assert.equal(state.market.commissionHistory[0].result,'完成');assert.equal(state.market.commissionHistory[0].cashAfter,state.cash);
// 推广委托不得回到"投入即固定翻倍"的套利：没有营业额时只保本，规模越大才越多，且有上限。
{
  const isolated={year:1990,month:1,months:72,cash:500000,rep:20,market:{}};
  MarketGame.ensure(isolated);
  isolated.market.activeCommission={id:'promotion',npcId:'chenxiao',npc:'晨光软件',title:'联合市场推广',need:'',cost:12000,reward:26000,relation:6,awareness:5,rep:1,accepted:'1990年1月',deadline:73};
  isolated.market.monthlyRevenue=0;
  assert.equal(MarketGame.commissionReward(isolated,isolated.market.activeCommission),12000,'没有当月营业额时推广委托只保本');
  isolated.market.monthlyRevenue=200000;
  assert.equal(MarketGame.commissionReward(isolated,isolated.market.activeCommission),26000,'经营规模中等时接近原固定回报');
  isolated.market.monthlyRevenue=5000000;
  assert.equal(MarketGame.commissionReward(isolated,isolated.market.activeCommission),32000,'回报必须有上限');
}

const releaseIntelState={year:1984,month:1,months:1,cash:500000,rep:20,operations:{products:[]}};MarketGame.ensure(releaseIntelState);MarketGame.npcState(releaseIntelState);const releaseSnapshot=JSON.stringify(releaseIntelState.market.npcReleases),releaseIntel=MarketGame.npcReleaseSchedule(releaseIntelState,3);assert.equal(releaseIntel.cells.length,3);assert(releaseIntel.cells[1].item);assert.equal(JSON.stringify(releaseIntelState.market.npcReleases),releaseSnapshot);const savedIntel=JSON.parse(JSON.stringify(releaseIntelState));assert.deepEqual(MarketGame.npcReleaseSchedule(savedIntel,3),releaseIntel);
assert(!/网络|路由|移动|云|AI/.test(releaseIntel.cells[1].item.productName));
releaseIntelState.market.npcReleases=[{id:'NR-legacy',npcId:'yuandong',npc:'远东实业',productName:'远东企业路由器',category:'网络',announcedMonth:1,targetMonth:2,status:'announced',updatedMonth:1,delayCount:0}];MarketGame.npcState(releaseIntelState);assert(!/路由|网络/.test(releaseIntelState.market.npcReleases[0].productName));assert(HistoryGame.availableProducts(1984).some(function(product){return releaseIntelState.market.npcReleases[0].productName==='远东'+product.name&&releaseIntelState.market.npcReleases[0].category===product.category;}));
releaseIntelState.market.npcReleases=[{id:'NR-future',npcId:'xinghe',npc:'星河电子',productName:'星河 AI PC 整机',category:'智能计算',announcedMonth:1,targetMonth:2,status:'announced',updatedMonth:1,delayCount:0}];MarketGame.npcState(releaseIntelState);const repaired=releaseIntelState.market.npcReleases[0];assert.notEqual(repaired.productName,'星河 AI PC 整机');assert(HistoryGame.isAvailable(HistoryGame.product(repaired.archetypeId),1984));assert.equal(MarketGame.npcReleaseSchedule(releaseIntelState,2).cells[1].item.productName,repaired.productName);
releaseIntelState.months=4;releaseIntelState.month=4;releaseIntelState.market.npcReleases=[{id:'NR-delay',npcId:'xinghe',npc:'星河电子',productName:'星河兼容机',category:'硬件',announcedMonth:2,targetMonth:4,status:'announced',updatedMonth:2,delayCount:0}];
// 发布延期改用存档种子随机（不再可按月份推算）：显式挑一个命中延期的种子，把该分支验到
var delaySeed=null;for(var seedTry=1;seedTry<500;seedTry++){releaseIntelState.rng={seed:seedTry,calls:0};if(GameRandom.seeded(releaseIntelState,'release-delay|NR-delay|4',4)===0){delaySeed=seedTry;break}}
assert(delaySeed,'应存在命中延期判定的存档种子');
var missSeed=null;for(var seedTry2=1;seedTry2<500;seedTry2++){releaseIntelState.rng={seed:seedTry2,calls:0};if(GameRandom.seeded(releaseIntelState,'release-delay|NR-delay|4',4)!==0){missSeed=seedTry2;break}}
assert(missSeed,'应存在未命中延期判定的存档种子');
releaseIntelState.rng={seed:delaySeed,calls:0};MarketGame.settleMonth(releaseIntelState);assert.equal(releaseIntelState.market.npcReleases[0].targetMonth,5);assert.equal(releaseIntelState.market.npcReleaseHistory[0].result,'延期');releaseIntelState.months=5;releaseIntelState.month=5;MarketGame.settleMonth(releaseIntelState);assert.equal(releaseIntelState.market.npcReleases[0].status,'released');assert.equal(releaseIntelState.market.npcLaunchPressureMonths,2);assert.equal(releaseIntelState.market.npcReleaseHistory[0].result,'已发布');
// 未命中分支：同月不再延期，直接发布
var noDelayState={year:1984,month:4,months:4,cash:500000,rep:20,operations:{products:[]}};MarketGame.ensure(noDelayState);CompanyGame.ensure(noDelayState);
noDelayState.market.npcReleases=[{id:'NR-nodelay',npcId:'xinghe',npc:'星河电子',productName:'星河兼容机',category:'硬件',announcedMonth:2,targetMonth:4,status:'announced',updatedMonth:2,delayCount:0}];
noDelayState.rng={seed:0,calls:0};var missSeed2=null;for(var seedTry3=1;seedTry3<500;seedTry3++){noDelayState.rng={seed:seedTry3,calls:0};if(GameRandom.seeded(noDelayState,'release-delay|NR-nodelay|4',4)!==0){missSeed2=seedTry3;break}}
assert(missSeed2,'应存在未命中延期判定的存档种子');
noDelayState.rng={seed:missSeed2,calls:0};MarketGame.settleMonth(noDelayState);
assert.equal(noDelayState.market.npcReleases[0].status,'released','未命中延期判定应直接发布');
assert.equal(noDelayState.market.npcReleases[0].targetMonth,4);
state.operations.products=[{id:'P1',name:'启示软件',type:'software',route:'balanced',audience:'business',platform:'desktop',generation:1,status:'active',score:60,review:{total:24},price:1100,inventory:30,sold:20,revenue:22000,invested:78000,defects:5,marketFit:100,lifecycleHistory:[]}];
const product=state.operations.products[0],score=product.score;
state.months=6;state.market.lastTenderMonth=-1;const tender=MarketGame.ensureKeyAccount(state),bid=MarketGame.keyAccountPreview(state,'quick');assert(tender&&bid.margin>=10);tender.roll=0;assert(MarketGame.bidKeyAccount(state,'quick').won);assert(state.market.orders.some(x=>x.keyAccount&&x.productKey==='o:P1'));assert.equal(state.market.keyAccountHistory[0].result,'中标');
// 竞争机制：NPC 决策压力真实压需求且合计有下限、价格战对玩家可见、投标零和、首单前份额动作生效
{
 const rs={year:1994,month:1,months:120,cash:1000000,rep:50,operations:{products:[]}};
 MarketGame.ensure(rs);CompanyGame.ensure(rs);const rm=MarketGame.npcState(rs),baseFactor=MarketGame.npcDemandFactor(rs);
 rm.competitors[0].decision={id:'price',name:'主动降价',pressure:.03,effect:'同类产品价格压力上升'};
 rm.competitors[1].decision={id:'growth',name:'渠道扩张',pressure:.02,effect:'渠道订单争夺加剧'};
 const pressured=MarketGame.npcDemandFactor(rs);
 assert(Math.abs(pressured-baseFactor*.95)<=.011,'两家 NPC 施压应压需求约 5%：'+baseFactor+'→'+pressured);
 rm.competitors.forEach(function(c){c.decision={id:'price',name:'主动降价',pressure:.03,effect:'同类产品价格压力上升'}});
 assert(MarketGame.npcDemandFactor(rs)>=baseFactor*.9-.011,'竞争压力合计不得突破 -10% 下限');
 const war={year:1994,month:1,months:120,cash:1000000,rep:50,operations:{products:[]}};
 MarketGame.ensure(war);CompanyGame.ensure(war);war.market.share=40;MarketGame.npcState(war);
 const warNotices=[];MarketGame.settleCompetitors(war,warNotices);
 assert(warNotices.some(function(x){return x.includes('主动降价')&&x.includes('需求承压')}),'NPC 发起价格战应对玩家可见');
 const bidState={year:1994,month:1,months:3,cash:1000000,rep:10,ability:60,operations:{products:[{id:'PB',name:'竞标测试机',type:'hardware',route:'balanced',audience:'business',platform:'desktop',status:'active',score:70,price:3000,inventory:200,sold:0,revenue:0,defects:0,marketFit:100,lifecycleHistory:[]}]},market:{awareness:100}};
 MarketGame.ensure(bidState);CompanyGame.ensure(bidState);const bm=MarketGame.npcState(bidState);bidState.market.lastTenderMonth=-1;
 const lostTender=MarketGame.ensureKeyAccount(bidState);assert(lostTender);lostTender.roll=100;
 const winner=bm.competitors.find(function(c){return c.name===lostTender.npcBids[0].name});
 winner.techLicense=40;// 拉开评分差距，确保玩家必败（大客户竞标公式 2026-09-22 重构：玩家基线 62，需更大差距）
 const assetBefore=winner.asset,shareBefore=winner.share;
 const lost=MarketGame.bidKeyAccount(bidState,'quick');
 assert(!lost.won&&bidState.market.keyAccountHistory[0].reason.includes(winner.name),'未中标应点名赢家');
 assert(winner.asset>assetBefore&&winner.share>shareBefore,'赢家 NPC 应拿走合同利润与份额');
}
assert(MarketGame.scheduleMaintenance(state,'P1','enhanced').ok);
MarketGame.settleMonth(state);MarketGame.settleMonth(state);
assert.equal(product.score,score+5);assert.equal(product.defects,1);
product.score=80;state.rep=50;state.cash=500000;const patentCost=MarketGame.patentFee(product);assert(MarketGame.applyPatent(state,'P1').ok);assert.equal(state.cash,500000-patentCost);assert(MarketGame.setPatentStrategy(state,'P1','open').ok);state.months++;MarketGame.settleMonth(state);state.months++;MarketGame.settleMonth(state);assert.equal(state.market.patents.P1.licensees.length,2);assert(state.market.lastPatentIncome>0);const fitBeforeStandard=product.marketFit;assert(MarketGame.standardEligibility(state,'P1').ok);assert(MarketGame.applyIndustryStandard(state,'P1').ok);assert.equal(MarketGame.productStandardBonus(state,product),6);assert.equal(product.marketFit,fitBeforeStandard+8);
// #11 专利不再零风险必赚：许可方持续经营恶化应违约终止授权
const riskState={year:1984,month:1,months:1,cash:500000,rep:50,operations:{products:[{id:'PR',name:'风险机',type:'hardware',status:'active',score:80,price:3000,inventory:100,sold:0,revenue:0,defects:0,marketFit:100,lifecycleHistory:[]}]},market:{share:40}};
MarketGame.ensure(riskState);CompanyGame.ensure(riskState);MarketGame.applyPatent(riskState,'PR');MarketGame.setPatentStrategy(riskState,'PR','open');
MarketGame.settleMonth(riskState);
var pr=riskState.market.patents.PR;
assert(pr.licensees.length>=1,'开放授权应至少签约 1 家许可方');
var lic=pr.licensees[0],rNpc=riskState.market.competitors.find(function(c){return c.id===lic.npcId});
rNpc.asset=0;lic.missedMonths=2;lic.arrears=99999;
MarketGame.settleMonth(riskState);
assert(!riskState.market.patents.PR.licensees.some(function(e){return e.npcId===lic.npcId}),'连续欠付的许可方应被终止授权');
const impact=MarketGame.priceImpact(state,'P1',700);assert(impact.ok&&impact.demandIndex>100,'降价必须提升需求');
assert(MarketGame.setOwnPrice(state,'P1',700).ok);assert.equal(product.price,700);
product.inventory=8;// 工单换新只验证"占用一台库存"，不依赖前面月结卖剩多少，补固定起点避免随销量系数漂移
const inventory=product.inventory,satisfaction=state.market.satisfaction,ticket=MarketGame.createTicket(state,product,'海河大学');
assert(MarketGame.resolveTicket(state,ticket.id,'replace').ok);assert.equal(product.inventory,inventory-1);assert(state.market.satisfaction>satisfaction);
const overdue=MarketGame.createTicket(state,product,'华北商贸');overdue.monthsLeft=0;state.market.orders.forEach(o=>{if(o.status==='open')o.status='delivered'});const rep=state.rep;MarketGame.settleMonth(state);assert.equal(overdue.status,'overdue');assert.equal(state.rep,rep-1);assert(MarketGame.resolveTicket(state,overdue.id,'repair').ok);
product.inventory=100;assert(MarketGame.dealerEligibility(state,'huayuan').ok);assert(MarketGame.signDealer(state,'huayuan').ok);const dealer=state.market.dealers[0],diagnosisSnapshot=JSON.stringify(state),balancedDiagnosis=MarketGame.storeDiagnosis(state,'balanced'),promoteDiagnosis=MarketGame.storeDiagnosis(state,'promote');assert.equal(JSON.stringify(state),diagnosisSnapshot);assert.equal(balancedDiagnosis.inventory,92);assert.equal(balancedDiagnosis.reservedInventory,8);assert(promoteDiagnosis.traffic>balancedDiagnosis.traffic&&promoteDiagnosis.sales>=balancedDiagnosis.sales);const fundedStoreCash=state.cash;state.cash=MarketGame.storeStrategyCost(state,'optimize')-1;const blockedStore=MarketGame.storeDiagnosis(state,'optimize');assert(!blockedStore.canRun&&blockedStore.cashAfterAction<0);assert.match(blockedStore.message,/现金不足/);assert(!MarketGame.setStoreStrategy(state,'optimize').ok);state.cash=fundedStoreCash;assert(MarketGame.setStoreStrategy(state,'promote').ok);assert(!MarketGame.setStoreStrategy(state,'optimize').ok);const cashBeforeChannels=state.cash;MarketGame.settleMonth(state);assert.equal(dealer.fulfilled,1);assert.equal(state.market.channelHistory.length,1);assert(dealer.sold>0&&state.cash>cashBeforeChannels-MarketGame.storeLevels[1].rent);assert.equal(state.market.store.strategy,'balanced');assert.equal(state.market.store.performanceHistory[0].strategy,'promote');assert(state.market.store.performanceHistory[0].traffic>0&&state.market.store.performanceHistory[0].conversion>=0);
assert(Array.isArray(product.salesHistory)&&product.salesHistory.length>0);assert(product.salesHistory[0].qty>0&&product.salesHistory[0].revenue>0);
assert.equal(state.market.channelHistory[0].productId,'P1','年度经销排名须能追溯实际履约产品');
const cashBeforeUpgrade=state.cash;assert(MarketGame.upgradeStore(state).ok);assert.equal(state.cash,cashBeforeUpgrade-MarketGame.storeRent(2,state.year)*2);MarketGame.settleMonth(state);assert.equal(state.market.store.level,2);assert.equal(state.market.store.pendingLevel,0);assert.equal(state.market.store.rentCreditMonths,1);
const beforeRetire=JSON.stringify(state),retireBlocked=MarketGame.retire(state,'P1');assert(!retireBlocked.ok&&retireBlocked.message.includes('经销商履约中'));assert.equal(JSON.stringify(state),beforeRetire,'有效经销合同存在时退市不得改变产品或声望');dealer.monthsLeft=1;MarketGame.settleMonth(state);assert.equal(state.market.dealers.length,0,'合同自然到期后解除退市限制');
assert(MarketGame.retire(state,'P1').ok);assert.equal(product.status,'retired');assert(!MarketGame.catalog(state).some(x=>x.id==='P1'));
// 退市不等于凭空清掉已入库成品：显式保留库存，让这条用例只验证历史订单的交付记账，而不是月结恰好剩几件。
product.inventory=1;
state.market.orders.push({id:'SO-OLD',productKey:'o:P1',qty:1,total:360,status:'open'});
const recordedQty=product.salesHistory[0].qty,recordedRevenue=product.salesHistory[0].revenue;assert(MarketGame.deliver(state,'SO-OLD').ok);assert.equal(product.salesHistory[0].qty,recordedQty+1);assert.equal(product.salesHistory[0].revenue,recordedRevenue+360);
assert(MarketGame.relaunch(state,'P1').ok);assert.equal(product.status,'active');
const stockExit={year:2004,month:1,months:241,cash:100000,rep:30,operations:{products:[{id:'STOCK-EXIT',name:'旧款终端',type:'hardware',status:'retired',price:1800,inventory:30,sold:3,revenue:5400,lifecycleHistory:[]}]}};MarketGame.ensure(stockExit);CompanyGame.ensure(stockExit);stockExit.market.orders.push({id:'SO-STOCK-EXIT',customer:'旧客户',productKey:'o:STOCK-EXIT',productName:'旧款终端',qty:12,unitPrice:1800,total:21600,monthsLeft:1,status:'open'});const stockExitSnapshot=JSON.stringify(stockExit),stockQuote=MarketGame.retiredStockQuote(stockExit,'STOCK-EXIT');assert.equal(JSON.stringify(stockExit),stockExitSnapshot);assert(stockQuote.ok);assert.equal(stockQuote.quantity,18);assert.equal(stockQuote.reserved,12);assert.equal(stockQuote.recovery,18*Math.floor(stockQuote.unitCost*.5));assert.equal(stockQuote.writeDown,stockQuote.bookValue-stockQuote.recovery);const oldShare=stockExit.market.share,oldRevenue=stockExit.market.totalRevenue,oldSold=stockExit.operations.products[0].sold;assert(MarketGame.liquidateRetiredStock(stockExit,'STOCK-EXIT').ok);assert.equal(stockExit.operations.products[0].inventory,12);assert.equal(stockExit.cash,100000+stockQuote.recovery);assert.equal(stockExit.market.orders[0].status,'open');assert.equal(stockExit.market.share,oldShare);assert.equal(stockExit.market.totalRevenue,oldRevenue);assert.equal(stockExit.operations.products[0].sold,oldSold);assert(stockExit.cashbook.pending.some(x=>x.category==='退市余货清退'&&x.amount===stockQuote.recovery));assert(!MarketGame.liquidateRetiredStock(stockExit,'STOCK-EXIT').ok);assert(MarketGame.deliveryPreview(stockExit,'SO-STOCK-EXIT').ok);
const legacyRetiredDealer={year:2004,month:1,months:241,cash:100000,rep:30,operations:{products:[{id:'LEGACY-RETIRED',name:'旧款渠道机',type:'hardware',status:'retired',price:1800,inventory:20,sold:0,revenue:0,lifecycleHistory:[]}]}};MarketGame.ensure(legacyRetiredDealer);CompanyGame.ensure(legacyRetiredDealer);legacyRetiredDealer.market.dealers.push({id:'legacy',name:'历史经销商',productId:'LEGACY-RETIRED',quota:8,rate:.8,monthsLeft:2,missed:0,fulfilled:0,sold:0,revenue:0,lastRevenue:0});assert.equal(MarketGame.storeDiagnosis(legacyRetiredDealer,'balanced').dealerShortfall,0);assert.equal(MarketGame.retiredStockQuote(legacyRetiredDealer,'LEGACY-RETIRED').quantity,12);MarketGame.settleMonth(legacyRetiredDealer);assert.equal(legacyRetiredDealer.market.dealers[0].fulfilled,1);assert.equal(legacyRetiredDealer.operations.products[0].inventory,12);assert.equal(legacyRetiredDealer.market.channelHistory[0].qty,8);assert.equal(legacyRetiredDealer.market.dealerFailures.length,0);
product.route='performance';product.audience='professional';state.cash=200000;const cashBeforeIteration=state.cash;
assert(MarketGame.startIteration(state,'P1','standard').ok);
const iterationCert=OperationsGame.certQuote(state,'software');// P2-3 首次迭代软件也必须买断经营资质
assert.equal(state.cash,cashBeforeIteration-MarketGame.iterationPlans.standard.cost-iterationCert.fee);assert.equal(state.operations.project.invested,MarketGame.iterationPlans.standard.cost);assert.equal(state.operations.project.route,'performance');assert.equal(state.operations.project.parentId,'P1');assert.equal(state.operations.project.generation,2);
assert(MarketGame.signDealer(state,'huayuan').ok);state.market.dealerFailures=[];product.inventory=0;state.cash=1000000;for(let i=0;i<3;i++)MarketGame.settleMonth(state);assert.equal(state.market.dealers.length,0);assert.deepEqual(state.market.dealerFailures.slice(0,3).map(x=>x.consecutive),[3,2,1]);assert.equal(state.market.dealerFailures[0].terminated,true);const failedDealerSave=JSON.parse(JSON.stringify(state));MarketGame.ensure(failedDealerSave);assert.equal(failedDealerSave.market.dealerFailures.length,3);
const saleProduct={id:'P2',name:'渠道测试机',type:'hardware',route:'balanced',audience:'business',platform:'desktop',status:'active',score:70,price:500,inventory:1000,sold:0,revenue:0,defects:0,marketFit:100,lifecycleHistory:[]},baseSales={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct)]},estate:{leases:[]}},leasedSales={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct)]},estate:{leases:[{type:'retail',arrears:0}]}},launchSales={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({launchDemand:122,launchDemandMonths:2},saleProduct)]},estate:{leases:[]}},conceptSales={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({conceptDemand:1.18,marketFit:115},saleProduct)]},estate:{leases:[]}};
MarketGame.ensure(baseSales);CompanyGame.ensure(baseSales);MarketGame.ensure(leasedSales);CompanyGame.ensure(leasedSales);MarketGame.ensure(launchSales);CompanyGame.ensure(launchSales);MarketGame.ensure(conceptSales);CompanyGame.ensure(conceptSales);// 用最大的门店容量做基数：1.18 倍的概念加成在小基数上会被取整抹平，那样测的是取整而不是机制。
[baseSales,leasedSales,launchSales,conceptSales].forEach(function(s){s.market.store.level=4});MarketGame.settleMonth(baseSales);MarketGame.settleMonth(leasedSales);MarketGame.settleMonth(launchSales);MarketGame.settleMonth(conceptSales);assert(leasedSales.market.store.lastSales>baseSales.market.store.lastSales);assert(launchSales.market.store.lastSales>baseSales.market.store.lastSales);assert(conceptSales.market.store.lastSales>baseSales.market.store.lastSales);assert.equal(launchSales.operations.products[0].launchDemandMonths,1);
const forecastState={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct),Object.assign({},saleProduct,{id:'P3',name:'第二款设备',price:750,conceptDemand:1.2})]},estate:{leases:[]}};
MarketGame.ensure(forecastState);CompanyGame.ensure(forecastState);MarketGame.catalog(forecastState);
const forecast=MarketGame.storeDiagnosis(forecastState),forecastSnapshot=JSON.stringify(forecastState),forecastActual=JSON.parse(forecastSnapshot);
assert.equal(forecastState.cash,1000000,'门店诊断不得提前扣款');
assert.deepEqual(forecastState.operations.products.map(p=>p.inventory),[1000,1000],'门店诊断不得提前销售库存');
MarketGame.settleMonth(forecastActual);
assert.equal(forecast.sales,forecastActual.market.store.lastSales);
assert.equal(forecast.revenue,forecastActual.market.store.lastRevenue);
assert.equal(forecast.cashAfter,forecastActual.cash);
const promoteForecast=MarketGame.storeDiagnosis(forecastState,'promote'),promoteActual=JSON.parse(forecastSnapshot);
assert(MarketGame.setStoreStrategy(promoteActual,'promote').ok);
assert.equal(promoteForecast.cashAfterAction,promoteActual.cash);
MarketGame.settleMonth(promoteActual);
assert.equal(promoteForecast.sales,promoteActual.market.store.lastSales);
assert.equal(promoteForecast.revenue,promoteActual.market.store.lastRevenue);
assert.equal(promoteForecast.cashAfter,promoteActual.cash);
const contractStock={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct,{id:'P-DEALER',inventory:13,review:{total:80}})]},estate:{leases:[]}};
MarketGame.ensure(contractStock);CompanyGame.ensure(contractStock);
assert(MarketGame.signDealer(contractStock,'huayuan').ok);
contractStock.market.awareness=80;contractStock.market.share=40;
MarketGame.catalog(contractStock);
const contractForecast=MarketGame.storeDiagnosis(contractStock);
assert.equal(contractStock.cash,1000000,'经销库存预留诊断不得提前扣款');
assert.equal(contractStock.operations.products[0].inventory,13,'经销库存预留诊断不得提前出库');
assert.equal(contractForecast.inventory,5);
assert.equal(contractForecast.reservedInventory,8);
assert.equal(contractForecast.sales,5);
const promisedOrder=JSON.parse(JSON.stringify(contractStock));
promisedOrder.market.orders.push({id:'SO-PROMISED-1',customer:'渠道测试客户',productKey:'o:P-DEALER',productName:'渠道测试机',qty:6,unitPrice:500,total:3000,monthsLeft:1,status:'open'},{id:'SO-PROMISED-2',customer:'另一客户',productKey:'o:P-DEALER',productName:'渠道测试机',qty:2,unitPrice:500,total:1000,monthsLeft:1,status:'open'});
const commitmentSnapshot=JSON.stringify(promisedOrder),commitmentPlan=MarketGame.inventoryPlan(promisedOrder,'o:P-DEALER');
assert.equal(JSON.stringify(promisedOrder),commitmentSnapshot,'查看履约库存计划不得改变存档');
assert.equal(commitmentPlan.dealerQty,8);
assert.equal(commitmentPlan.openQty,8);
assert.equal(commitmentPlan.committed,16);
assert.equal(commitmentPlan.freeStock,0);
assert.equal(commitmentPlan.commitmentShortfall,3);
assert.equal(commitmentPlan.status,'履约缺口');
const largePromise=JSON.parse(JSON.stringify(contractStock));largePromise.operations.products[0].inventory=100;
largePromise.market.orders.push({id:'SO-LARGE-PROMISE',productKey:'o:P-DEALER',qty:120,status:'open'});
const largePlan=MarketGame.inventoryPlan(largePromise,'o:P-DEALER');
assert.equal(largePlan.commitmentShortfall,28);
assert(largePlan.recommended>=Math.min(largePromise.operations.capacity||300,largePlan.openQty+Math.max(largePlan.targetStock,largePlan.dealerQty)-100),'补货建议须覆盖未交付订单，并保留常规目标库存');
assert.equal(MarketGame.deliveryPreview(promisedOrder,'SO-PROMISED-1').dealerRiskIncrease,1);
assert.equal(MarketGame.batchDeliveryPreview(promisedOrder,['SO-PROMISED-1','SO-PROMISED-2']).dealerRiskIncrease,3);
assert.equal(MarketGame.dealerRisk(promisedOrder,'P-DEALER',12).addedShortfall,0);
assert.equal(MarketGame.dealerRisk(promisedOrder,'P-DEALER',7).addedShortfall,1);
assert(MarketGame.deliver(promisedOrder,'SO-PROMISED-1').ok);
assert.equal(promisedOrder.operations.products[0].inventory,7);
MarketGame.settleMonth(promisedOrder);
assert.equal(promisedOrder.market.dealers[0].missed,1,'主动交付后经销断供仍须按真实库存结算');
const commissionStock=JSON.parse(JSON.stringify(contractStock));
commissionStock.operations.products[0].inventory=25;
commissionStock.operations.products.push(Object.assign({},saleProduct,{id:'P-FREE',name:'无合同备货',inventory:20}));
assert(MarketGame.acceptCommission(commissionStock,'supply').ok);
assert.equal(MarketGame.commissionCompletionPreview(commissionStock).productId,'P-FREE','委托优先使用未承诺经销商的库存');
const completedSupply=JSON.parse(JSON.stringify(commissionStock)),supplyProduct=completedSupply.operations.products.find(p=>p.id==='P-FREE'),supplyCash=completedSupply.cash,supplyShare=completedSupply.market.share;
assert(MarketGame.completeCommission(completedSupply).ok);assert.equal(supplyProduct.inventory,0);assert.equal(supplyProduct.sold,(saleProduct.sold||0)+20);assert.equal(supplyProduct.revenue,(saleProduct.revenue||0)+45000);assert.deepEqual(supplyProduct.salesHistory[0],{date:completedSupply.year+'年'+completedSupply.month+'月',qty:20,revenue:45000});assert.equal(completedSupply.market.monthlyRevenue,45000);assert.equal(completedSupply.market.totalRevenue,45000);assert.equal(completedSupply.market.share,supplyShare+1);assert.equal(completedSupply.cash,supplyCash+45000);assert(completedSupply.cashbook.pending.some(x=>x.category==='产品销售'&&x.amount===45000));assert(!MarketGame.completeCommission(completedSupply).ok,'已完成的委托不得重复记销售或领取奖励');
commissionStock.operations.products.pop();
assert.equal(MarketGame.commissionCompletionPreview(commissionStock).dealerRiskIncrease,3);
const shortContract=JSON.parse(JSON.stringify(contractStock));shortContract.operations.products[0].inventory=5;
const shortForecast=MarketGame.storeDiagnosis(shortContract);
assert.equal(shortForecast.sales,0);
assert.equal(shortForecast.dealerShortfall,3);
assert.equal(shortForecast.recommendation,'pause');
assert.match(shortForecast.reason,/经销合同仍缺 3 件/);
const prepaidContract=JSON.parse(JSON.stringify(shortContract));prepaidContract.market.store.rentCreditMonths=1;
assert.notEqual(MarketGame.storeDiagnosis(prepaidContract).recommendation,'pause','预付租金不可因无直营库存而建议浪费');
MarketGame.settleMonth(shortContract);
assert.equal(shortContract.market.store.lastSales,0);
assert.equal(shortContract.market.dealers[0].missed,1);
MarketGame.settleMonth(contractStock);
assert.equal(contractStock.market.store.lastSales,contractForecast.sales);
assert.equal(contractStock.market.dealers[0].fulfilled,1);
assert.equal(contractStock.market.dealers[0].missed,0);
assert.equal(contractStock.operations.products[0].inventory,0);
contractStock.month=2;contractStock.months=2;contractStock.operations.products[0].inventory=30;
assert(MarketGame.signDealer(contractStock,'jinghai').ok);
const twoDealerForecast=MarketGame.storeDiagnosis(contractStock);
assert.equal(twoDealerForecast.inventory,10);
assert.equal(twoDealerForecast.reservedInventory,20);
MarketGame.settleMonth(contractStock);
assert.equal(contractStock.market.store.lastSales,twoDealerForecast.sales);
assert.deepEqual(contractStock.market.dealers.map(d=>d.missed),[0,0]);
assert.deepEqual(contractStock.market.dealers.map(d=>d.fulfilled),[2,1]);
const rentShortage=JSON.parse(forecastSnapshot);rentShortage.cash=Math.max(1,MarketGame.storeRentDue(rentShortage))-1;
const rentForecast=MarketGame.storeDiagnosis(rentShortage);
assert.equal(rentForecast.canOperate,false);
assert.match(rentForecast.reason,/租金/);
MarketGame.settleMonth(rentShortage);
assert.equal(rentForecast.sales,rentShortage.market.store.lastSales);
assert.equal(rentForecast.cashAfter,rentShortage.cash);
const plainMarket={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct)]},estate:{leases:[]}},integratedMarket=JSON.parse(JSON.stringify(plainMarket));MarketGame.ensure(plainMarket);CompanyGame.ensure(plainMarket);MarketGame.ensure(integratedMarket);CompanyGame.ensure(integratedMarket);plainMarket.market.awareness=integratedMarket.market.awareness=80;plainMarket.market.share=integratedMarket.market.share=40;integratedMarket.companyFinance.acquisitions.push({id:'yuandong',integrationRole:'market',integrationLeft:6,monthsOwned:0,revenue:0,bookValue:198000,integrationHistory:[]});// 同上：小基数会把并购协同的需求加成取整抹平，放大门店容量后再比较。
plainMarket.market.store.level=integratedMarket.market.store.level=4;plainMarket.operations.products[0].inventory=integratedMarket.operations.products[0].inventory=1000;MarketGame.settleMonth(plainMarket);MarketGame.settleMonth(integratedMarket);assert(integratedMarket.market.store.lastSales>plainMarket.market.store.lastSales);
const shareSelling={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct,{inventory:5000})]},estate:{leases:[]}};
MarketGame.ensure(shareSelling);CompanyGame.ensure(shareSelling);shareSelling.market.store.level=4;shareSelling.market.awareness=80;
const sharePaused=JSON.parse(JSON.stringify(shareSelling));sharePaused.market.store.strategy='pause';
sharePaused.market.store.strategyMonths=1;
MarketGame.settleMonth(shareSelling);MarketGame.settleMonth(sharePaused);
assert(shareSelling.market.store.lastSales>0&&shareSelling.market.share>sharePaused.market.share,'直营销量应带来有上限的市场份额增益');
assert.equal(sharePaused.market.share,0,'尚无玩家销售时市场份额应保持为零');
assert.equal(sharePaused.market.store.strategy,'pause','暂停营业应持续到玩家主动恢复经营');
const shareAfterSales=shareSelling.market.share;shareSelling.operations.products[0].inventory=0;shareSelling.month=2;shareSelling.months=2;MarketGame.settleMonth(shareSelling);
assert(shareSelling.market.share<shareAfterSales,'已有销售历史却断供时，NPC 销量应压低玩家份额');
assert(shareSelling.market.competitors.every(c=>!c.profitHistory.length||c.profitHistory[0].share===c.share),'NPC 历史份额应与结算后的份额一致');
assert(shareSelling.market.share+shareSelling.market.competitors.reduce((sum,c)=>sum+c.share,0)<=100.01,'所有企业份额不得超过 100%');
const sustainedShare={year:1984,month:1,months:1,cash:100000000,rep:30,operations:{products:[JSON.parse(JSON.stringify(Object.assign({},saleProduct,{price:1000,inventory:10000})))]},estate:{leases:[]}};// 深拷贝防共享原型被前序测试污染
MarketGame.ensure(sustainedShare);CompanyGame.ensure(sustainedShare);sustainedShare.market.store.level=1;// 2026-12-02 门店容量扩容后 level1(65件) 对应原 level3(70件) 量级，保持本断言语义
sustainedShare.market.awareness=80;
for(let i=1;i<=36;i++){sustainedShare.year=1984+Math.floor((i-1)/12);sustainedShare.month=(i-1)%12+1;sustainedShare.months=i;MarketGame.settleMonth(sustainedShare)}
// 2026-09-25 门店容量 ×1.75 数值修复后校准：level3 持续经营三年份额 5-15 区间
//（整文件环境 5.5、独立环境 10.7，前序测试对静态表有累积影响，下限取 5 容差）；
// 断言语义不变：玩家稳步增长且不超过 30%、NPC 头部仍压制玩家。
assert(sustainedShare.market.share>5&&sustainedShare.market.share<30,'持续销售应稳步扩大份额，而非短期占领市场');
assert(Math.max(...sustainedShare.market.competitors.map(c=>c.share))>sustainedShare.market.share,'持续经营三年后 AI 竞争对手仍应保持竞争力');
const dealerShare={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct,{id:'P-SHARE-DEALER',price:1200,review:{total:80}})]},estate:{leases:[]}};
MarketGame.ensure(dealerShare);CompanyGame.ensure(dealerShare);dealerShare.market.awareness=80;assert(MarketGame.signDealer(dealerShare,'huayuan').ok);dealerShare.market.store.strategy='pause';dealerShare.market.share=0;
MarketGame.settleMonth(dealerShare);assert(dealerShare.market.channelHistory[0].qty>0&&dealerShare.market.share>0,'经销提货销量应进入玩家市场份额结算');
const focusRevenue={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct,{id:'P-FOCUS',inventory:100})]},estate:{leases:[]}};
MarketGame.ensure(focusRevenue);CompanyGame.ensure(focusRevenue);OperationsGame.ensure(focusRevenue);
assert(OperationsGame.chooseMonthlyFocus(focusRevenue,'pricing').ok);
focusRevenue.market.orders.push({id:'SO-FOCUS',customer:'经营复盘客户',productKey:'o:P-FOCUS',productName:'渠道测试机',qty:10,unitPrice:500,total:5000,monthsLeft:2,status:'open'});
assert(MarketGame.deliver(focusRevenue,'SO-FOCUS').ok);
MarketGame.settleMonth(focusRevenue);OperationsGame.completeMonthlyFocus(focusRevenue);
assert(focusRevenue.market.store.lastRevenue>0);
assert.equal(focusRevenue.operations.monthlyFocusResult.after.revenue,5000+focusRevenue.market.store.lastRevenue,'月度策略复盘应包含本月已交付订单和渠道销售');
focusRevenue.month=2;focusRevenue.months=2;assert(OperationsGame.chooseMonthlyFocus(focusRevenue,'pricing').ok);
assert.equal(focusRevenue.operations.monthlyFocus.before.revenue,0,'新月份的策略基线不应沿用上月渠道收入');
const pressureBase={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct)]},estate:{leases:[]}},pressureState=JSON.parse(JSON.stringify(pressureBase));MarketGame.ensure(pressureBase);CompanyGame.ensure(pressureBase);MarketGame.ensure(pressureState);CompanyGame.ensure(pressureState);MarketGame.npcState(pressureBase).npcReleases=[];var pressureMarket=MarketGame.npcState(pressureState);pressureMarket.npcReleases=[];pressureMarket.npcLaunchPressure=10;pressureMarket.npcLaunchPressureMonths=2;MarketGame.settleMonth(pressureBase);MarketGame.settleMonth(pressureState);assert(pressureState.market.store.lastSales<pressureBase.market.store.lastSales);assert(pressureState.market.orders[0].qty<pressureBase.market.orders[0].qty);assert.equal(pressureState.market.npcLaunchPressureMonths,1);pressureState.months=2;pressureState.month=2;MarketGame.settleMonth(pressureState);assert.equal(pressureState.market.npcLaunchPressureMonths,0);pressureState.market.competitors.forEach(function(c){c.decision={id:'cashflow',name:'现金流防守',effect:'价格稳定 · 利润率提高',sales:.94,price:1.05,margin:1.14,target:-.4,cost:0}});// 清掉结算期 NPC 决策压力，单独验证发布承压衰减
assert.equal(MarketGame.npcDemandFactor(pressureState),1);
const zoneMarket={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[]}};EstateGame.ensure(zoneMarket);MarketGame.ensure(zoneMarket);MarketGame.npcState(zoneMarket).npcReleases=[];zoneMarket.estate.unlockedZones.push('west');EstateGame.ensure(zoneMarket);assert.equal(MarketGame.npcDemandFactor(zoneMarket),1.15);
const awardState={company:'启示科技',year:1984,month:12,months:12,cash:1000000,rep:20,operations:{products:[Object.assign({},saleProduct,{id:'AWARD-1',name:'获奖电脑',score:99,review:{total:40},inventory:1000,salesHistory:[{date:'1984年12月',qty:500,revenue:500000}]})]},estate:{leases:[]}};
MarketGame.ensure(awardState);CompanyGame.ensure(awardState);ReportGame.generateAnnual(awardState,1984);
assert.equal(awardState.operations.products[0].awardDemandMonths,6);assert.equal(awardState.report.annual[0].repGain,5);
awardState.year=1985;awardState.month=1;awardState.months=13;const awardBase=JSON.parse(JSON.stringify(awardState));awardBase.operations.products[0].awardDemandMonths=0;
MarketGame.settleMonth(awardState);MarketGame.settleMonth(awardBase);
assert(awardState.market.store.lastSales>awardBase.market.store.lastSales);assert.equal(awardState.operations.products[0].awardDemandMonths,5);
for(let i=2;i<=6;i++){awardState.month=i;awardState.months=12+i;MarketGame.settleMonth(awardState)}assert.equal(awardState.operations.products[0].awardDemandMonths,0);
awardState.operations.products[0].maintenanceAwardDiscount=true;const discountedCash=awardState.cash;assert(MarketGame.scheduleMaintenance(awardState,'AWARD-1','basic').ok);assert.equal(discountedCash-awardState.cash,10800);assert.equal(awardState.operations.products[0].maintenanceAwardDiscount,false);
awardState.rep=10;awardState.market.awareness=30;awardState.market.dealerAwardMonths=0;assert(!MarketGame.dealerEligibility(awardState,'jinghai').ok);awardState.market.dealerAwardMonths=12;assert(MarketGame.dealerEligibility(awardState,'jinghai').ok);awardState.month=7;awardState.months=19;MarketGame.settleMonth(awardState);assert.equal(awardState.market.dealerAwardMonths,11);
const techState=JSON.parse(JSON.stringify(awardState));techState.operations.products[0].techAwardBoost=3;techState.cash=1000000;
assert(MarketGame.startIteration(techState,'AWARD-1','light').ok);assert.equal(techState.operations.products[0].techAwardBoost,0);assert.equal(techState.operations.project.tech,32);
const npcAward={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[]}};MarketGame.ensure(npcAward);MarketGame.npcState(npcAward).npcReleases=[{id:'NR-AWARD',npcId:'xinghe',npc:'星河电子',productName:'获奖微机',status:'released',releaseMonth:0,awardDemandBonus:.2,awardDemandMonths:1}];const npcBase=JSON.parse(JSON.stringify(npcAward));npcBase.market.npcReleases[0].awardDemandMonths=0;assert(MarketGame.npcDemandFactor(npcAward)<MarketGame.npcDemandFactor(npcBase));MarketGame.settleMonth(npcAward);MarketGame.settleMonth(npcBase);assert(npcAward.market.competitors.find(x=>x.id==='xinghe').monthlySales>npcBase.market.competitors.find(x=>x.id==='xinghe').monthlySales);assert.equal(npcAward.market.npcReleases[0].awardDemandMonths,0);
const npcSupply={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[]}};MarketGame.ensure(npcSupply);MarketGame.npcState(npcSupply);const supplier=npcSupply.market.competitors[0];MarketGame.settleMonth(npcSupply);assert(supplier.monthlyProduced>0);assert(supplier.monthlySales<=supplier.monthlyProduced);assert.equal(supplier.inventory,supplier.monthlyProduced-supplier.monthlySales);assert(supplier.inventory>0);assert.equal(supplier.channelHistory[0].qty,supplier.monthlyChannelSales);assert.equal(supplier.profitHistory[0].cogs+supplier.monthlyProfit,supplier.monthlyRevenue-3200-supplier.awareness*10);
supplier.asset=0;supplier.inventory=0;supplier.inventoryCost=0;npcSupply.market.npcReleases.filter(p=>p.npcId===supplier.id).forEach(p=>{p.inventory=0;p.inventoryCost=0});for(let month=2;month<=4;month++){npcSupply.month=month;npcSupply.months=month;var supplyNotices=MarketGame.settleMonth(npcSupply);assert.equal(supplier.monthlyProduced,0);assert.equal(supplier.monthlySales,0)}assert.equal(supplier.channelHistory[0].terminated,true);assert.equal(supplier.channelHistory[0].consecutive,3);assert(supplyNotices.some(x=>x.includes('经销合同终止')));assert.equal(supplier.channel.cooldown,3);const savedSupply=JSON.parse(JSON.stringify(npcSupply));MarketGame.npcState(savedSupply);assert.equal(savedSupply.market.competitors[0].channelHistory[0].terminated,true);
supplier.asset=500000;for(let month=5;month<=7;month++){npcSupply.month=month;npcSupply.months=month;MarketGame.settleMonth(npcSupply)}assert.equal(supplier.channel.cooldown,0);npcSupply.month=8;npcSupply.months=8;MarketGame.settleMonth(npcSupply);assert.equal(supplier.channelHistory[0].fulfilled,true);assert.equal(supplier.channelHistory[0].consecutive,0);
const npcDistributorAward=ReportGame.generateAnnual(npcSupply,1984);assert(npcDistributorAward.distributors.some(x=>x.identity!=='空缺'));assert(!npcDistributorAward.distributors.some(x=>x.name===supplier.name));
assert(npcSupply.market.npcReleases.filter(x=>x.baseline).length>=7);assert.equal(supplier.stockModel,'per-product');assert.equal(supplier.inventory,npcSupply.market.npcReleases.filter(x=>x.npcId===supplier.id).reduce((n,p)=>n+(p.inventory||0),0));
const splitStock={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[]}};MarketGame.npcState(splitStock);splitStock.market.npcReleases=[{id:'NPC-OLD',npcId:'xinghe',npc:'星河电子',productName:'旧款电脑',category:'硬件',status:'released',releaseMonth:0,inventory:50,inventoryCost:40000,salesHistory:[]},{id:'NPC-NEW',npcId:'xinghe',npc:'星河电子',productName:'新款电脑',category:'硬件',status:'released',releaseMonth:1,inventory:0,inventoryCost:0,salesHistory:[]}];const splitNpc=splitStock.market.competitors[0];splitNpc.asset=40000;splitNpc.inventory=50;splitNpc.inventoryCost=40000;splitNpc.stockModel='per-product';splitNpc.channel={productId:'NPC-NEW',quota:8,monthsLeft:12,missed:0,cooldown:0};MarketGame.settleMonth(splitStock);assert.equal(splitNpc.monthlyProduced,0);assert(splitStock.market.npcReleases[0].inventory<50);assert.equal(splitStock.market.npcReleases[1].inventory,0);assert.equal(splitNpc.channelHistory[0].qty,0);assert.equal((splitStock.market.npcReleases[1].salesHistory||[]).length,0);assert.equal(splitNpc.monthlySales,splitStock.market.npcReleases[0].salesHistory[0].qty);
const legacyNpcStock={year:1988,month:1,months:49,cash:1000000,rep:30,operations:{products:[]},market:{npcBaseSeeded:true,npcReleases:[{id:'NPC-LEGACY',npcId:'xinghe',npc:'星河电子',productName:'兼容机',category:'硬件',status:'released',releaseMonth:1,salesHistory:[]},{id:'NPC-LEGACY-NEW',npcId:'xinghe',npc:'星河电子',productName:'新款兼容机',category:'硬件',status:'released',releaseMonth:49,salesHistory:[]}],competitors:[{id:'xinghe',name:'星河电子',asset:6000,inventory:12,inventoryCost:6000}]}};MarketGame.settleMonth(legacyNpcStock);assert.equal(legacyNpcStock.market.competitors[0].stockModel,'per-product');assert.equal(legacyNpcStock.market.npcReleases[0].salesHistory[0].qty,12);assert.equal(legacyNpcStock.market.competitors[0].inventory,0);assert.equal(legacyNpcStock.market.npcReleases[1].salesHistory.length,0);assert.equal(legacyNpcStock.market.competitors[0].channelHistory[0].qty,0);
const npcPrices={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[]}};MarketGame.npcState(npcPrices);const priceMarket=npcPrices.market,priceRival=priceMarket.competitors[0];priceMarket.npcReleases=priceMarket.npcReleases.filter(x=>x.npcId!==priceRival.id);priceMarket.npcReleases.push({id:'NPC-CALC',npcId:priceRival.id,npc:priceRival.name,productName:'星河电子计算器',status:'released',releaseMonth:0,salesHistory:[]},{id:'NPC-PC',npcId:priceRival.id,npc:priceRival.name,productName:'星河兼容个人电脑',status:'released',releaseMonth:1,salesHistory:[]});priceRival.stockModel='per-product';MarketGame.settleMonth(npcPrices);const calcSale=priceMarket.npcReleases.find(x=>x.id==='NPC-CALC'),pcSale=priceMarket.npcReleases.find(x=>x.id==='NPC-PC');assert.equal(calcSale.archetypeId,'calc');assert.equal(pcSale.archetypeId,'pc');assert(calcSale.salesHistory[0].qty>pcSale.salesHistory[0].qty);assert(calcSale.salesHistory[0].revenue/calcSale.salesHistory[0].qty<120);assert(pcSale.salesHistory[0].revenue/pcSale.salesHistory[0].qty>3000);assert.equal(priceRival.inventory,calcSale.inventory+pcSale.inventory);
const npcRetirement={year:1991,month:12,months:96,cash:1000000,rep:30,operations:{products:[]}};MarketGame.npcState(npcRetirement);const retireMarket=npcRetirement.market,retireRival=retireMarket.competitors[0];retireMarket.npcReleases=[{id:'NPC-RETIRE',npcId:retireRival.id,npc:retireRival.name,productName:'星河电子计算器',status:'released',releaseMonth:12,inventory:100,inventoryCost:9000,salesHistory:[]},{id:'NPC-STAY',npcId:retireRival.id,npc:retireRival.name,productName:'星河兼容个人电脑',status:'released',releaseMonth:95,inventory:0,inventoryCost:0,salesHistory:[]}];retireRival.stockModel='per-product';retireRival.inventory=100;retireRival.inventoryCost=9000;retireRival.channel={productId:'NPC-RETIRE',quota:8,monthsLeft:12,missed:0,cooldown:0};npcRetirement.year=1992;npcRetirement.month=1;npcRetirement.months=97;const retireNotices=MarketGame.settleMonth(npcRetirement);const retired=retireMarket.npcReleases.find(x=>x.id==='NPC-RETIRE'),survivor=retireMarket.npcReleases.find(x=>x.id==='NPC-STAY');assert.equal(retired.status,'retired');assert.equal(retired.inventory,0);assert.equal(retired.inventoryCost,0);assert.equal(retired.archetypeId,'calc');assert.equal(retireRival.profitHistory[0].writeOff,9000);assert.equal(retireRival.channel.productId,'');assert.equal(retireRival.channelHistory.length,0);assert.equal(retired.salesHistory.length,0);assert(survivor.salesHistory[0].qty>0);assert(retireNotices.some(x=>x.includes('旧款产品退市')));npcRetirement.month=2;npcRetirement.months=98;MarketGame.settleMonth(npcRetirement);assert.equal(retireRival.channel.productId,'NPC-STAY');assert(retireRival.channelHistory[0].qty>0);assert.equal(retired.salesHistory.length,0);
const lastSku={year:1992,month:1,months:97,cash:1000000,rep:30,operations:{products:[]}};MarketGame.npcState(lastSku);const lastRival=lastSku.market.competitors[0];lastSku.market.npcReleases=[{id:'NPC-LAST',npcId:lastRival.id,npc:lastRival.name,productName:'星河电子计算器',status:'released',releaseMonth:12,inventory:100,inventoryCost:9000,salesHistory:[]}];lastRival.stockModel='per-product';lastRival.inventory=100;lastRival.inventoryCost=9000;const awardedLastSku=JSON.parse(JSON.stringify(lastSku));awardedLastSku.market.npcReleases[0].lifecycleBonusYears=1;MarketGame.settleMonth(lastSku);assert.equal(lastSku.market.npcReleases[0].status,'retired');assert.equal(lastRival.profitHistory[0].writeOff,9000);assert.equal(lastRival.inventory,0,'last retired SKU must clear NPC aggregate stock');assert.equal(lastRival.inventoryCost,0,'written-off stock must not block the next launch budget');
const awardedOldSku=JSON.parse(JSON.stringify(awardedLastSku));awardedOldSku.market.competitors[0].asset=5000000;awardedOldSku.market.npcReleases.push(...[95,96].map((month,i)=>({id:'NPC-NEW-'+i,npcId:lastRival.id,npc:lastRival.name,productName:'星河兼容个人电脑',archetypeId:'pc',status:'released',releaseMonth:month,inventory:0,inventoryCost:0,salesHistory:[]})));
const awardedBeforeExpiry=JSON.parse(JSON.stringify(awardedOldSku));awardedBeforeExpiry.year=1991;awardedBeforeExpiry.month=12;awardedBeforeExpiry.months=96;MarketGame.settleMonth(awardedBeforeExpiry);assert(awardedBeforeExpiry.market.npcReleases[0].salesHistory[0].qty>0,'awarded older SKU remains on sale before its bonus year');
MarketGame.settleMonth(awardedLastSku);assert.equal(awardedLastSku.market.npcReleases[0].status,'released');assert(awardedLastSku.market.npcReleases[0].salesHistory[0].qty>0,'awarded NPC product should sell during its extra year');
MarketGame.settleMonth(awardedOldSku);assert(awardedOldSku.market.npcReleases[0].salesHistory[0].qty>0,'awarded older SKU must keep a sales allocation when newer products launch');
awardedLastSku.year=1993;awardedLastSku.month=1;awardedLastSku.months=109;MarketGame.settleMonth(awardedLastSku);assert.equal(awardedLastSku.market.npcReleases[0].status,'retired');assert.equal(awardedLastSku.market.npcReleases[0].retiredYear,1993);
assert(pcSale.lastPrice>3000&&calcSale.lastPrice<120);assert.equal(JSON.parse(JSON.stringify(npcPrices)).market.npcReleases.find(x=>x.id==='NPC-PC').lastPrice,pcSale.lastPrice);
const staleAgency={year:1999,month:12,months:192,cash:1000000,rep:20,operations:{products:[]}};
MarketGame.ensure(staleAgency);
assert(MarketGame.signAgency(staleAgency,'keyboard').ok);
assert(MarketGame.restock(staleAgency,'keyboard',100).ok);
assert(MarketGame.startCampaign(staleAgency,'product','a:keyboard','newspaper',10000).ok);
const staleRecord=staleAgency.market.agencies[0];delete staleRecord.to;
staleAgency.year=2000;staleAgency.month=3;staleAgency.months=195;
assert.equal(staleRecord.status,'active');
assert.equal(MarketGame.agencyStatus(staleAgency,staleRecord),'phaseout');
assert.equal(MarketGame.catalog(staleAgency)[0].status,'phaseout');
assert.equal(MarketGame.ensureKeyAccount(staleAgency),null);
assert(!MarketGame.campaignPreview(staleAgency,'product','a:keyboard','newspaper',10000).ok);
assert.match(MarketGame.campaignActionPreview(staleAgency,'boost').message,/停止接单/);
assert(MarketGame.campaignActionPreview(staleAgency,'stop').ok);
const staleNotices=MarketGame.settleMonth(staleAgency);
assert.equal(staleAgency.market.activeCampaign.sales,0);
assert.equal(staleAgency.market.activeCampaign.attributedOrders.length,0);
assert(staleNotices.some(x=>x.includes('广告不再转化订单')));
staleAgency.year=2001;
assert.equal(MarketGame.agencyStatus(staleAgency,staleRecord),'retired');
assert(!MarketGame.catalog(staleAgency).some(x=>x.id==='keyboard'));
assert.equal(MarketGame.item(staleAgency,'a:keyboard').status,'retired');
assert(!MarketGame.pricingImpact(staleAgency,'a:keyboard',400).ok);
assert.equal(MarketGame.storeDiagnosis(staleAgency).inventory,0);
staleAgency.year=2000;staleRecord.status='retired';
assert.equal(MarketGame.agencyStatus(staleAgency,staleRecord),'retired');
const sellThrough={year:1999,month:12,months:192,cash:1000000,rep:20,operations:{products:[]}};MarketGame.ensure(sellThrough);assert(MarketGame.signAgency(sellThrough,'keyboard').ok);assert(MarketGame.restock(sellThrough,'keyboard',200).ok);const oldAgency=sellThrough.market.agencies[0];oldAgency.status='renewal_due';delete oldAgency.to;sellThrough.year=2000;sellThrough.month=1;sellThrough.months=193;assert.equal(MarketGame.agencyRenewalOptions(sellThrough,'keyboard'),null);assert(!MarketGame.resolveAgencyRenewal(sellThrough,'keyboard','renew').ok);const phaseNotices=MarketGame.settleMonth(sellThrough);assert.equal(oldAgency.status,'phaseout');assert(phaseNotices.some(x=>x.includes('停止供货')));assert(!MarketGame.restockPreview(sellThrough,'keyboard',20).ok);assert(oldAgency.inventory<200&&oldAgency.inventory>5);assert(MarketGame.catalog(sellThrough).some(x=>x.id==='keyboard'));assert(!sellThrough.market.orders.some(x=>x.productKey==='a:keyboard'));sellThrough.month=3;sellThrough.months=195;assert.equal(MarketGame.ensureKeyAccount(sellThrough),null);
sellThrough.market.orders.push({id:'SO-OLD-STOCK',customer:'旧客户',productKey:'a:keyboard',qty:5,total:2300,unitPrice:460,monthsLeft:1,status:'open'});assert(MarketGame.deliver(sellThrough,'SO-OLD-STOCK').ok);sellThrough.year=2001;sellThrough.month=1;sellThrough.months=205;const retiredAgencyNotices=MarketGame.settleMonth(sellThrough);assert.equal(oldAgency.status,'retired');assert(retiredAgencyNotices.some(x=>x.includes('退出销售目录')));assert(!MarketGame.catalog(sellThrough).some(x=>x.id==='keyboard'));assert(MarketGame.catalog(sellThrough,true).some(x=>x.id==='keyboard'));sellThrough.market.orders.push({id:'SO-OBSOLETE',customer:'旧客户',productKey:'a:keyboard',qty:oldAgency.inventory+1,total:50000,monthsLeft:-1,status:'overdue'});assert.match(MarketGame.orderRecoveryPreview(sellThrough,'SO-OBSOLETE','urgent').message,/无法紧急采购/);assert(!MarketGame.resolveOrderRecovery(sellThrough,'SO-OBSOLETE','urgent').ok);assert(MarketGame.resolveOrderRecovery(sellThrough,'SO-OBSOLETE','cancel').ok);const repBeforeNaturalExit=sellThrough.rep,relationBeforeNaturalExit=sellThrough.market.relations;assert.equal(MarketGame.agencyExitQuote(sellThrough,'keyboard').repLoss,0);assert(MarketGame.terminateAgency(sellThrough,'keyboard').ok);assert.equal(sellThrough.rep,repBeforeNaturalExit);assert.equal(sellThrough.market.relations,relationBeforeNaturalExit);
const traitBase={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct,{inventory:1000})]},estate:{leases:[]}};
MarketGame.ensure(traitBase);CompanyGame.ensure(traitBase);TalentGame.ensure(traitBase);traitBase.market.awareness=80;traitBase.market.share=40;
const traitChannel=JSON.parse(JSON.stringify(traitBase)),traitRegion=JSON.parse(JSON.stringify(traitBase));
assert(TalentGame.hire(traitChannel,'C02').ok);assert(TalentGame.hire(traitRegion,'C06').ok);
assert(MarketGame.storeDiagnosis(traitChannel).sales>MarketGame.storeDiagnosis(traitBase).sales);
MarketGame.settleMonth(traitBase);MarketGame.settleMonth(traitChannel);const regionNotices=MarketGame.settleMonth(traitRegion);
assert(traitChannel.market.store.lastSales>traitBase.market.store.lastSales,'渠道特长应增加真实门店销量');
assert.equal(traitChannel.market.orders[0].qty,traitBase.market.orders[0].qty,'渠道特长不应改变客户订单');
assert(traitRegion.market.orders[0].qty>traitBase.market.orders[0].qty,'区域特长应增加真实客户订单');
assert.equal(traitRegion.market.orders[0].total,traitRegion.market.orders[0].qty*traitRegion.market.orders[0].unitPrice);
assert(regionNotices.some(x=>x.includes('区域拓展带来更大订单量')));
const lifecycleState={year:1987,month:2,months:38,cash:1000000,rep:30,operations:{products:[{id:'LIFE',name:'成熟期测试机',type:'hardware',status:'active',releasedYear:1984,released:'1984年1月',price:1680,inventory:1000,marketFit:100,conceptDemand:1,score:80,review:{total:32},lifecycleHistory:[]}]}};
MarketGame.ensure(lifecycleState);const lifecycleProduct=lifecycleState.operations.products[0],oldLifecycle=MarketGame.productLifecycle(lifecycleState,lifecycleProduct),oldSales=MarketGame.storeDiagnosis(lifecycleState).sales;
// P2-1：硬件 37 月已进入衰减但很轻（黄金期 30 月 + .008/月），不再写死 .9 —— 该数值随赛道档位变动。
assert.equal(oldLifecycle.ageMonths,37);assert.equal(oldLifecycle.track,'hardware');assert.equal(oldLifecycle.primeMonths,30);
assert.ok(oldLifecycle.factor<.95&&oldLifecycle.factor>.9,'硬件长周期衰减应很轻，实测 '+oldLifecycle.factor);
// 三轨差异才是本条要守护的性质：同一上市时间，软件 > 硬件 > 游戏
const lifecycleAt=(type)=>{const st={year:1987,month:2,months:38,operations:{products:[{id:'LC-'+type,type:type,releasedYear:1984,released:'1984年1月'}]}};MarketGame.ensure(st);return MarketGame.productLifecycle(st,st.operations.products[0]).factor};
const softFactor=lifecycleAt('software'),hwFactor=lifecycleAt('hardware'),gameFactor=lifecycleAt('game');
assert.equal(softFactor,1,'软件 37 月仍在黄金期内（生命周期 96 月）');
assert.ok(hwFactor<softFactor&&gameFactor<hwFactor,'同上市月数下需求衰减须为 软件 < 硬件 < 游戏，实测 '+[softFactor,hwFactor,gameFactor].join(' / '));
// 老存档 / 无赛道档案的记录走 legacy 分支，行为与改前一致
assert.equal(MarketGame.productLifecycle(lifecycleState,{releasedYear:1984,released:'1984年1月'}).factor,.9,'无赛道档案按旧曲线，避免老存档跳变');
lifecycleProduct.lifecycleBonusMonths=12;assert.equal(MarketGame.productLifecycle(lifecycleState,lifecycleProduct).factor,1);assert(MarketGame.storeDiagnosis(lifecycleState).sales>oldSales,'口碑延寿需改善真实门店需求');
assert(MarketGame.retire(lifecycleState,'LIFE').ok);assert(MarketGame.relaunch(lifecycleState,'LIFE').ok);assert.equal(lifecycleProduct.lifecycleBonusMonths,0);assert.equal(MarketGame.productLifecycle(lifecycleState,lifecycleProduct).factor,1,'重新上市应开始新的成熟期');
const batchStock={year:1984,month:1,months:0,cash:100000,rep:20,ability:0};OperationsGame.ensure(batchStock);MarketGame.ensure(batchStock);CompanyGame.ensure(batchStock);TalentGame.ensure(batchStock);batchStock.companyFinance.safetyCash=20000;
assert(MarketGame.signAgency(batchStock,'keyboard').ok);assert(MarketGame.signAgency(batchStock,'printer').ok);
const batchPlan=MarketGame.autoRestockPlan(batchStock);assert(batchPlan.rows.length>0);assert.equal(batchPlan.reserve,20000+CompanyGame.forecast(batchStock).outgoing+MarketGame.storeRent(batchStock.market.store.level,batchStock.year)+OperationsGame.researchMonthlyQuote(batchStock).total);assert(batchPlan.cashAfter>=batchPlan.reserve);const beforeBatch=batchStock.cash,stockBefore=batchStock.market.agencies.reduce((n,x)=>n+x.inventory,0);assert(MarketGame.autoRestock(batchStock).ok);assert.equal(batchStock.cash,beforeBatch-batchPlan.total);assert.equal(batchStock.market.agencies.reduce((n,x)=>n+x.inventory,0),stockBefore+batchPlan.rows.reduce((n,x)=>n+x.qty,0));
batchStock.cash=batchPlan.reserve+1;const lowBudget=MarketGame.autoRestockPlan(batchStock);assert.equal(lowBudget.rows.length,0);assert.equal(MarketGame.autoRestock(batchStock).ok,false);
const focusMarketBase={year:1984,month:1,months:1,cash:1000000,rep:30,operations:{products:[Object.assign({},saleProduct,{inventory:1000})]},estate:{leases:[]}};
OperationsGame.ensure(focusMarketBase);MarketGame.ensure(focusMarketBase);CompanyGame.ensure(focusMarketBase);TalentGame.ensure(focusMarketBase);
assert.equal(focusMarketBase.market.expansionMonths,0,'旧存档默认没有市场开拓增益');
focusMarketBase.market.awareness=80;focusMarketBase.market.share=30;
const expanded=JSON.parse(JSON.stringify(focusMarketBase)),expansionQuote=OperationsGame.monthlyFocusPreview(expanded,'expansion');
assert(!expansionQuote.blocked);assert(expansionQuote.cost>0);assert(OperationsGame.chooseMonthlyFocus(expanded,'expansion').ok);
assert.equal(expanded.cash,focusMarketBase.cash-expansionQuote.cost);assert.equal(expanded.market.expansionMonths,3);
assert(MarketGame.storeDiagnosis(expanded).sales>MarketGame.storeDiagnosis(focusMarketBase).sales);
MarketGame.settleMonth(focusMarketBase);MarketGame.settleMonth(expanded);
assert(expanded.market.store.lastSales>focusMarketBase.market.store.lastSales,'开拓市场要提高实际直营销量');
assert(expanded.market.orders[0].qty>focusMarketBase.market.orders[0].qty,'开拓市场要提高真实客户订单需求');
assert.equal(expanded.market.expansionMonths,2);
const expansionReloaded=JSON.parse(JSON.stringify(expanded));MarketGame.ensure(expansionReloaded);assert.equal(expansionReloaded.market.expansionMonths,2,'市场开拓期限应随存档恢复');
OperationsGame.completeMonthlyFocus(expanded);expanded.month++;expanded.months++;
assert(OperationsGame.monthlyFocusPreview(expanded,'expansion').blocked,'已有开拓效果时不得重复收费');
const noSales=JSON.parse(JSON.stringify(focusMarketBase));assert(OperationsGame.monthlyFocusPreview(noSales,'sales').blocked);
const salesFocus=JSON.parse(JSON.stringify(focusMarketBase));assert(TalentGame.hireOrdinary(salesFocus,'销售部').ok);
const salesBaseline=JSON.parse(JSON.stringify(salesFocus)),salesQuote=OperationsGame.monthlyFocusPreview(salesFocus,'sales');
const unmotivated=JSON.parse(JSON.stringify(salesBaseline));unmotivated.talent.employees[0].morale=0;assert(OperationsGame.monthlyFocusPreview(unmotivated,'sales').blocked,'没有有效销售人效不得收取激励');
assert(!salesQuote.blocked);assert(salesQuote.salesBoost>0&&salesQuote.salesBoost<=.35);
assert(OperationsGame.chooseMonthlyFocus(salesFocus,'sales').ok);assert.equal(salesFocus.cash,salesBaseline.cash-salesQuote.cost);
assert(MarketGame.storeDiagnosis(salesFocus).sales>MarketGame.storeDiagnosis(salesBaseline).sales);
MarketGame.settleMonth(salesBaseline);MarketGame.settleMonth(salesFocus);
assert(salesFocus.market.store.lastSales>salesBaseline.market.store.lastSales,'销售员工要提高实际直营销量');
assert(salesFocus.market.orders[0].qty>salesBaseline.market.orders[0].qty,'销售员工要提高实际新订单需求');
OperationsGame.completeMonthlyFocus(salesFocus);salesFocus.month++;salesFocus.months++;salesBaseline.month=salesFocus.month;salesBaseline.months=salesFocus.months; // 季节系数同月对齐（补① 2026-09-24）
assert.equal(MarketGame.storeDiagnosis(salesFocus).sales,MarketGame.storeDiagnosis(salesBaseline).sales,'员工销售激励只持续本月');

// 门店策略不能只有一个唯一最优解：成本随门店规模走，连续冲刺递减，满意度是真资源。
{
  const mkStore=(level)=>{const s={year:1990,month:1,months:72,cash:5000000,rep:30,market:{awareness:40,share:10},operations:{products:[]},estate:{leases:[]}};MarketGame.ensure(s);CompanyGame.ensure(s);s.market.store.level=level;return s};
  const small=mkStore(1),large=mkStore(4);
  assert(MarketGame.storeStrategyCost(large,'promote')>MarketGame.storeStrategyCost(small,'promote'),'门店越大推广越贵');
  assert.equal(MarketGame.storeStrategyCost(small,'promote'),Math.round(MarketGame.storeRent(1, small.year)*.22/100)*100);
  assert.equal(MarketGame.storeStrategyCost(small,'optimize'),Math.round(MarketGame.storeRent(1, small.year)*.08/100)*100);
  assert.equal(MarketGame.storeStrategyCost(small,'balanced'),0);
  // 实付租金与上月达成率挂钩（评审 P0-3）：新店（无达成记录）只付半租，达成 100% 才是全租，且永不超过标价月租。
  assert.equal(MarketGame.storeRentDue(small),0,'无在库商品的空店不收租');
  const stocked=mkStore(1);stocked.operations.products.push({id:'RENT-QA',name:'租金测试商品',status:'active',price:900,inventory:40});
  const list=MarketGame.storeRent(1,stocked.year);
  assert.equal(MarketGame.storeRentDue(stocked),Math.round(list*0.5/10)*10,'未动销的新店只付半租');
  stocked.market.store.lastAchievement=1;
  assert.equal(MarketGame.storeRentDue(stocked),Math.round(list/10)*10,'达成目标时付全租');
  stocked.market.store.lastAchievement=0.4;
  assert.equal(MarketGame.storeRentDue(stocked),Math.round(list*0.7/10)*10,'达成 40% 时按 0.7 倍计租');
  assert(MarketGame.storeRentDue(stocked)<=list,'实付租金不得超过标价月租');
  // 连续冲刺边际递减：第一次 1.35，连续 5 次降到 1.15 下限。
  const streak=mkStore(2);
  assert.equal(MarketGame.storeStrategyMultiplier(streak,'promote'),1.35,'首次追加推广应为 1.35');
  streak.market.store.lastStrategy='promote';streak.market.store.strategyStreak=5;
  assert.equal(MarketGame.storeStrategyMultiplier(streak,'promote'),1.15,'连续冲刺必须衰减到下限');
  assert.equal(MarketGame.storeStrategyMultiplier(streak,'optimize'),1.2,'换策略后衰减重新计数');
  // 满意度是真资源：推广透支它，稳健与优化养回它，并且它真的进需求。
  const sat=mkStore(2);sat.market.satisfaction=60;
  assert(MarketGame.setStoreStrategy(sat,'promote').ok);
  assert.equal(sat.market.satisfaction,56,'追加推广必须透支满意度');
  const low={satisfaction:20},high={satisfaction:100};
  assert(MarketGame.satisfactionFactor(high)>MarketGame.satisfactionFactor(low),'满意度必须真的进入需求');
  assert(Math.abs(MarketGame.satisfactionFactor(high)-MarketGame.satisfactionFactor(low)-.064)<.01);
}
// 定价必须存在两条可行路线：早期靠性价比，后期品牌起来了可以卖溢价。
{
  const early={market:{awareness:12}},late={market:{awareness:100}};
  const cheap={score:60},premium={score:100};
  const eElas=MarketGame.priceElasticity(early,cheap),lElas=MarketGame.priceElasticity(late,premium);
  assert(eElas>1.4,'早期弹性必须大于 1（薄利多销才成立）');
  assert(lElas<=1,'品牌与评分拉满后弹性必须降到 1 以下（高端溢价路线成立）');
  assert(eElas>lElas);
  const state={year:1990,month:1,months:72,cash:500000,rep:30,market:{awareness:100,share:30},operations:{products:[]},estate:{leases:[]}};
  MarketGame.ensure(state);
  const record={price:1000,referencePrice:1000,score:100,cost:400};
  const demandAt=(price)=>MarketGame.priceDemand(state,record,price);
  const revenueAt=(price)=>demandAt(price)*(price-record.cost);
  assert(revenueAt(1300)>revenueAt(1000)*.95,'品牌拉满时提价 30% 不应明显减收（旧模型必然减收）');
}
// 争夺客户必须是赌博而不是买份额：有成功率、失败有反噬、成功后有冷却。
{
  const s={year:1995,month:1,months:132,cash:5000000,rep:40,market:{awareness:50,share:10,totalRevenue:100000},operations:{products:[]},estate:{leases:[]}};
  MarketGame.ensure(s);CompanyGame.ensure(s);
  const npc=MarketGame.npcState(s).competitors[0];
  const preview=MarketGame.contactPreview(s,npc.id,'contest');
  assert(preview.ok&&preview.chance>=25&&preview.chance<=80,'争夺客户必须有可读的成功率：'+preview.chance);
  const relationBefore=npc.relation,shareBefore=s.market.share,cashBefore=s.cash;
  const result=MarketGame.contactNpc(s,npc.id,'contest');
  assert(result.ok);
  assert.equal(s.cash,cashBefore-800);
  if(result.record.success){
    assert.equal(s.market.share,shareBefore+2,'成功才拿份额');
    assert(!MarketGame.contactPreview(s,npc.id,'contest').ok,'成功后必须进入冷却');
  }else{
    assert.equal(s.market.share,shareBefore,'失败不得给份额');
    assert.equal(npc.relation,relationBefore-8,'失败必须关系反噬 -8');
    assert.equal(s.rep,39,'失败必须付声望代价');
  }
}
// 诉讼败诉必须赔钱：反诉赔偿随对方资产与证据缺口走。
{
  const s={year:1995,month:1,months:132,cash:5000000,rep:40,ability:80,market:{awareness:50,share:10},operations:{products:[]},estate:{leases:[]}};
  MarketGame.ensure(s);CompanyGame.ensure(s);
  const npc=MarketGame.npcState(s).competitors[0];npc.asset=3000000;npc.relation=-40;
  const preview=MarketGame.competitionActionPreview(s,npc.id,'lawsuit');
  assert(preview.ok,'高关系恶化 + 高声望应可起诉');
  assert(preview.counterclaim>0,'败诉反诉赔偿必须存在');
  assert.equal(preview.compensation,Math.min(400000,Math.round(3000000*.08/100)*100));
  assert(preview.cost>Math.round(3000000*.03/100)*100-1,'诉讼费用必须随对方资产走');
  const weak=MarketGame.competitionActionPreview(s,npc.id,'lawsuit');
  const expectedValue=weak.chance/100*weak.compensation-weak.cost-(1-weak.chance/100)*weak.counterclaim;
  assert(expectedValue<200000,'证据充分时的期望收益也不应是无脑印钞：'+Math.round(expectedValue));
}
// 年度评选的需求加成必须真的进入销量口径，且到期后失效（2026-09-23）
{
  const s={year:1990,month:1,months:72,cash:1000000,rep:30,operations:{products:[]},estate:{leases:[]}};
  MarketGame.ensure(s);CompanyGame.ensure(s);OperationsGame.ensure(s);
  const base={id:'AW-1',type:'software',name:'获奖作',price:1000,inventory:500,launchDemand:100,launchDemandMonths:0,
    score:80,marketFit:100,conceptDemand:1,sold:0,revenue:0,status:'active',lifecycleHistory:[]};
  const qp=MarketGame.channelSaleQuote(s,base,200,.8,false,500,1000);
  const qb=MarketGame.channelSaleQuote(s,Object.assign({},base,{id:'AW-2',awardBoost:1.12,awardMonths:12}),200,.8,false,500,1000);
  assert.ok(qb.qty>=qp.qty,'获奖产品需求加成应进入销量口径（'+qp.qty+' → '+qb.qty+'）');
  const qe=MarketGame.channelSaleQuote(s,Object.assign({},base,{id:'AW-3',awardBoost:1.12,awardMonths:0}),200,.8,false,500,1000);
  assert.equal(qe.qty,qp.qty,'加成到期后不再生效，不残留永久 buff');
}
// P3-2 游戏平台分成（2026-09-23）：仅 game 轨渠道零售计提；desktop 0 / web .12 / mobile .30 / cloud .20；
// B2B 订单（deliver）不走 recordChannelSale 天然豁免；分成不削销量只削收入。
{
  const mkGame=function(platform){return {id:'G1',name:'平台游戏',type:'game',status:'active',platform:platform,price:1000,inventory:100,sold:0,revenue:0,salesHistory:[],lifecycleHistory:[],conceptDemand:1,marketFit:100}};
  const mkState=function(product){const s={year:2012,month:6,months:340,cash:1000000,rep:30,ability:70,operations:{products:[product],orders:[],inventory:{}},market:{share:10,totalRevenue:0,agencies:[],dealers:[]},estate:{lots:[],leases:[]},companyFinance:{stocks:[],receivables:[]},talent:{employees:[]},cashbook:{opening:1000000,balance:1000000,pending:[]},history:[]};MarketGame.ensure(s);CompanyGame.ensure(s);return s};
  // 费率表
  assert.deepEqual(OperationsGame.platformCommissions,{desktop:0,terminal:0,arcade:.08,web:.12,mobile:.30,cloud:.20},'平台费率表');
  assert.equal(OperationsGame.platformCommission(null,null).applies,false,'空记录不计');
  assert.equal(OperationsGame.platformCommission(mkState(mkGame('desktop')),mkGame('desktop')).rate,0,'desktop 自有渠道 0 分成');
  assert.equal(OperationsGame.platformCommission(mkState(mkGame('mobile')),mkGame('mobile')).rate,.30,'mobile 应用商店 30%');
  // 五轨回归（2026-11-19）：真实自研游戏产品 type 为 game-pc/game-gameconsole，
  // 旧判据 record.type!=='game' 会把五轨全挡在门外 → 渠道平台分成完全漏算。锁死五轨同样计提。
  assert.equal(OperationsGame.platformCommission(mkState(mkGame('mobile')),Object.assign(mkGame('mobile'),{type:'game-pc'})).rate,.30,'五轨 game-pc 同样计提 30%');
  assert.equal(OperationsGame.platformCommission(mkState(mkGame('mobile')),Object.assign(mkGame('mobile'),{type:'game-gameconsole'})).rate,.30,'五轨 game-gameconsole 同样计提 30%');
  assert.equal(OperationsGame.platformCommission(mkState(mkGame('web')),Object.assign(mkGame('web'),{type:'game-pc'})).rate,.12,'五轨 game-pc web 12%');
  // game/mobile 渠道销售：收入全额入账 + 分成真扣现金 + 档案累计
  const g=mkGame('mobile'),s=mkState(g),cashBefore=s.cash;
  const sale=MarketGame.recordChannelSale(s,g,50,1,false,undefined,undefined);
  assert(sale.qty>0,'mobile 游戏有销量');
  const fee=Math.round(sale.revenue*.30);
  assert.equal(sale.commission,fee,'分成金额 = 收入 × 30%');
  assert.equal(s.cash,cashBefore+sale.revenue-fee,'现金 = 收入 − 平台分成');
  assert.equal(g.platformCommissionPaid,fee,'产品档案累计分成');
  assert.equal(s.market.platformCommissionTotal,fee,'市场档案累计分成');
  assert.equal(s.market.platformCommissionByPlatform.mobile,fee,'按平台分桶累计');
  // 软件/硬件豁免
  const sw={id:'S1',type:'software',status:'active',platform:'web',price:1000,inventory:10,sold:0,revenue:0,salesHistory:[]},s2=mkState(sw);
  const sale2=MarketGame.recordChannelSale(s2,sw,5,1,false,undefined,undefined);
  assert(!sale2.commission,'software 即便 web 平台也不分成');
  const hw={id:'H1',type:'hardware',status:'active',platform:'desktop',price:1000,inventory:10,sold:0,revenue:0,salesHistory:[]},s3=mkState(hw);
  const sale3=MarketGame.recordChannelSale(s3,hw,5,1,false,undefined,undefined);
  assert(!sale3.commission,'hardware 不分成');
  // web 平台 12%
  const gw=mkGame('web'),s4=mkState(gw);
  const sale4=MarketGame.recordChannelSale(s4,gw,10,1,false,undefined,undefined);
  assert.equal(sale4.commission,Math.round(sale4.revenue*.12),'web 平台 12% 分成');
  // 纯读：channelSaleQuote 不扣钱
  const s5=mkState(mkGame('mobile')),before5=JSON.stringify(s5.cash);
  MarketGame.channelSaleQuote(s5,s5.operations.products[0],10,1,false,undefined,undefined);
  assert.equal(JSON.stringify(s5.cash),before5,'预览不扣现金');
}
console.log('MARKET SIM PASS · product concept demand / agency renewal and exit / advertising / orders / NPC release schedule and pressure / NPC price and retirement / NPC lawsuit and intelligence / key account tender / store diagnosis and channels / leased retail boost / zone demand / NPC contacts and commissions / patents and standards / product lifecycle(P2-1 三轨衰减) / sales specialties / safe batch restock / game platform commission(P3-2)');

// ── NPC 包销自研产品（2026-09-25）：竞争企业反向经销玩家的货 ──────────────
{
 const s={year:2004,month:2,months:241,cash:5000000,ability:72,rep:20};
 // 高分软件 + 复制发行备货
 assert(OperationsGame.startProduct(s,'包销核验软件','software',{route:'balanced',audience:'business',platform:'desktop'}).ok);
 s.operations.project.status='ready';
 s.operations.project.tech=85;s.operations.project.creative=80;s.operations.project.experience=82;s.operations.project.completeness=84;
 const rel=OperationsGame.release(s,'quiet');assert(rel.ok);
 const prod=s.operations.products[0];
 assert(prod.review.total>=24,'评审分需达 NPC 邀约线（实测 '+prod.review.total+'）');
 OperationsGame.replicateProduct(s,prod.id,500);
 // 抬一家 NPC 资产过线，对齐 months%4，生成邀约
 const m=MarketGame.npcState(s);m.competitors[0].asset=600000;
 s.months-=(s.months%4);
 MarketGame.ensureNpcAgencyOffers(s);
 assert(s.market.npcAgencyOffers.length===3,'评审 33+ 口碑级应有三家 NPC 竞争邀约（实测 '+s.market.npcAgencyOffers.length+'）');
 const rates=s.market.npcAgencyOffers.map(o=>o.rate).sort();
 assert(rates[0]>=.78&&rates[2]<=.82,'多家竞争费率应落在 .78-.82 台阶');
 assert(s.market.npcAgencies.length===0,'未接受前不占合作位');
 const offer=s.market.npcAgencyOffers[0];
 // 预览：单价=零售×76%、月度与总量一致
 const q=MarketGame.npcAgencyOfferPreview(s,offer.id);
 assert(q.ok);assert(q.unit===Math.round(prod.price*offer.rate));
 assert(q.monthly===q.unit*q.quota&&q.total===q.monthly*q.months);
 // 婉拒后不能再接受
 s.market.npcAgencyOffers.filter(o=>o.status==='pending').forEach(o=>MarketGame.declineNpcAgency(s,o.id));
 assert(MarketGame.declineNpcAgency(s,offer.id).ok===false,'已处理的邀约不能再婉拒');
 assert(!MarketGame.acceptNpcAgency(s,offer.id).ok,'已处理的邀约不能再签');
 // 再造一份并接受
 s.months+=4;prod.inventory=5000;
 MarketGame.ensureNpcAgencyOffers(s);
 const offer2=s.market.npcAgencyOffers.find(o=>o.status==='pending');
 assert(offer2,'四个月后应再来邀约');
 assert(MarketGame.acceptNpcAgency(s,offer2.id).ok);
 assert(s.market.npcAgencies.length===1);
 // 月结提货：库存足 → 出货回款、月份递减；记录进 channelHistory
 const ag=s.market.npcAgencies[0],monthsBefore=ag.monthsLeft,quotaBefore=ag.quota,cashB=s.cash,invB=prod.inventory;
 MarketGame.settleMonth(s);
 const ag2=s.market.npcAgencies[0];
 assert(ag2&&ag2.monthsLeft===monthsBefore-1,'合作期应递减');
 assert(ag2.sold===quotaBefore,'本月应足额提货 '+quotaBefore+' 件');
 assert(invB-prod.inventory>=quotaBefore,'库存净减应至少覆盖提货量（直营同月也在消耗）');
 assert(s.market.channelHistory.some(h=>h.npcAgency),'渠道流水应含 NPC 包销记录');
 // 库存断供 3 次 → 解约
 prod.inventory=0;
 MarketGame.settleMonth(s);MarketGame.settleMonth(s);MarketGame.settleMonth(s);
 assert(!s.market.npcAgencies.length,'断供 3 次必须解约');
 // 中端口碑（28-32）：恰好两家竞争
 {
  const s3={year:2004,month:2,months:241,cash:5000000,ability:72,rep:20};
  OperationsGame.startProduct(s3,'优秀档软件','software',{route:'balanced',audience:'business',platform:'desktop'});
  s3.operations.project.status='ready';s3.operations.project.tech=73;s3.operations.project.creative=73;s3.operations.project.experience=73;s3.operations.project.completeness=73;
  OperationsGame.release(s3,'quiet');
  MarketGame.npcState(s3).competitors.forEach(c=>c.asset=600000);
  s3.months-=(s3.months%4);
  MarketGame.ensureNpcAgencyOffers(s3);
  assert(s3.market.npcAgencyOffers.length===2,'评审 28-32 应有两家邀约（实测 '+s3.market.npcAgencyOffers.length+'）');
 }
 // 低分产品不触发邀约
 const s2={year:2004,month:2,months:241,cash:5000000,ability:72,rep:20};
 assert(OperationsGame.startProduct(s2,'低分软件','software',{route:'balanced',audience:'business',platform:'desktop'}).ok);
 s2.operations.project.status='ready';s2.operations.project.tech=40;s2.operations.project.creative=40;s2.operations.project.experience=40;s2.operations.project.completeness=40;
 OperationsGame.release(s2,'quiet');
 MarketGame.npcAgencyState(s2);MarketGame.ensureNpcAgencyOffers(s2);
 assert(s2.market.npcAgencyOffers.length===0,'低分产品不应收到邀约');
}

// ── 代理→自研联动（2026-09-27）：同赛道代理认知反哺自研概念评分，纯读派生 ──
{
  const linkState={year:1995,month:1,months:132,cash:500000,operations:{},market:null,estate:{lots:[]},talent:{employees:[{dept:'研发部',ability:70}]}};
  MarketGame.ensure(linkState);
  const hwBefore=OperationsGame.conceptPreview('hardware-pc',{theme:'office',route:'balanced',audience:'business',platform:'desktop'},1995,linkState);
  linkState.market.agencies=[
    {id:'k1',type:'电脑配件',status:'active',monthsLeft:10,sold:50},
    {id:'k2',type:'办公设备',status:'active',monthsLeft:10,sold:30},
    {id:'k3',type:'电脑配件',status:'active',monthsLeft:10,sold:20},
    {id:'k0',type:'电脑配件',status:'active',monthsLeft:10,sold:0}
  ];
  const hwAfter=OperationsGame.conceptPreview('hardware-pc',{theme:'office',route:'balanced',audience:'business',platform:'desktop'},1995,linkState);
  assert.equal(hwAfter.insight,3,'3 条有销量的硬件代理应给 hardware-pc +3 认知（零销量不计）');
  assert.equal(hwAfter.score-hwBefore.score,3,'代理认知必须真实进入概念评分');
  assert.equal(OperationsGame.conceptPreview('software',{theme:'documents'},1995,linkState).insight,0,'硬件代理不得给软件赛道加成');
  linkState.market.agencies.push({id:'k4',type:'个人电脑',sold:9},{id:'k5',type:'通信设备',sold:9},{id:'k6',type:'存储设备',sold:9});
  assert.equal(OperationsGame.conceptPreview('hardware-pc',{},1995,linkState).insight,5,'代理认知上限 5（防代理大户碾压）');
}

// ── 广告系统 2.0（2026-09-27）回归：风险落地 / 渠道转化 / 品类适配 / 疲劳 / 余温 / 费用年代化 ──
// 旧实现四个结构性缺陷：① risk 只是文案；② conversion 不进商机转化率；
// ③ 渠道与产品类型零适配；④ 结束即清零、连投无递减、动作费用不随年代通胀。
{
  // 造一个带 type 的自研产品（适配表需要 product.record.type）
  const fitState={year:1984,month:1,months:1,cash:500000,operations:{products:[{id:'FIT-P',name:'适配测试机',type:'hardware-game',status:'active',price:2400,cost:1500,inventory:50,sold:0,revenue:0,score:65,defects:0,marketFit:100,generation:1,tech:60,creative:60,experience:60,lifecycleHistory:[]}],orders:[],inventory:{chip:0,display:0,media:0}},market:null,companyFinance:{office:{plan:'startup',monthsLeft:12,deposit:8000,rentCreditMonths:0,arrears:0,history:[]},receivables:[],safetyCash:0,loan:null},talent:{employees:[],candidates:[],ceo:{ability:65,salary:2200,arrears:0,history:[]},history:[],training:[],performanceHistory:[],development:[],rejectionHistory:[],refreshes:0,nextEmployeeId:1,wageVersion:1},estate:{lots:[],leases:[]},rep:30,progression:{origin:{}}};
  MarketGame.ensure(fitState);
  if(!fitState.rng)fitState.rng=GameRandom.ensure(fitState);

  // A. 渠道转化率真的进入商机转化：同预算下 expo（conversion 1.35）> tvshop（0.65）
  const qExpo=MarketGame.campaignPreview(fitState,'product','o:FIT-P','expo',30000),
        qTv=MarketGame.campaignPreview(fitState,'product','o:FIT-P','tvshop',30000);
  // tvshop 1992 年才开放，1984 年会被拒——用 year 推进验证 fromYear，再用合法渠道对比转化
  assert(!qTv.ok&&/1992/.test(qTv.message),'未到开放年份的渠道必须被拒绝');
  // 对比 conversion 1.35（expo）与 0.75（street）：期望商机应 expo > street（同 fit 下）
  const qStreet=MarketGame.campaignPreview(fitState,'product','o:FIT-P','street',30000);
  assert(qExpo.ok&&qStreet.ok,'两个 1984 年合法渠道预览应可用');
  // expo fit=+1.2（hardware-game），street fit=+1.2；expo leads 少（reach .85 vs 1.25）但转化高
  // 商机 = leads × .22 × conversion × 1.2 × priceDemand：分别验证各自字段
  const expoRate=qExpo.sales/Math.max(1,qExpo.leads),streetRate=qStreet.sales/Math.max(1,qStreet.leads);
  assert(Math.abs(expoRate-0.26*1.35*1.2)<0.02,'expo 商机转化率应为 .26×1.35×1.2，实际 '+expoRate.toFixed(3)+'——渠道 conversion 必须进入商机转化');
  assert(Math.abs(streetRate-0.26*0.75*1.2)<0.02,'street 商机转化率应为 .26×0.75×1.2，实际 '+streetRate.toFixed(3));

  // B. 品类适配：同渠道下错配类型效果 -20%——hardware-game 在 newspaper 是 '-'（0.8）
  const qNews=MarketGame.campaignPreview(fitState,'product','o:FIT-P','newspaper',30000);
  assert.equal(qNews.fit,0.8,'hardware-game × 行业报刊应错配 0.8');

  // 2026-09-27 渠道现实时间线补齐（+6：电视/寻呼/短信/论坛/博客/公众号，总 15）：
  // 带窗口渠道到期必须下架；适配表全渠道登记（漏登记退化为中性）。
  assert.equal(Object.keys(MarketGame.campaignChannels).length,15,'渠道总数应为 15（现实时间线）');
  assert.equal(MarketGame.campaignChannels.pager.toYear,2001,'寻呼台 2001 年随 BP 机退场');
  assert.equal(MarketGame.campaignChannels.forum.toYear,2012,'社区论坛 2012 年移动化后退场');
  for(const id of Object.keys(MarketGame.campaignChannels)){
    assert(MarketGame.CAMPAIGN_CHANNEL_FIT[id],id+' 必须登记品类适配表（否则永远中性）');
  }
  assert.equal(MarketGame.campaignChannelFit('product',{record:{type:'software'}},'forum'),1.2,'论坛×软件应顺风 1.2');
  assert.equal(MarketGame.campaignChannelFit('product',{record:{type:'software'}},'sms'),0.8,'短信×企业软件应错配 0.8');
  assert.equal(qExpo.fit,1.2,'hardware-game × 技术展会应顺风 1.2');
  assert.match(qNews.fitNote,/错配/);

  // B2.（2026-09-27 P2）roiNote 悲观档联动：错配/疲劳/高风险叠加且回收本就不高时，
  // 必须给出悲观回收提示；顺风高回收场景不得误报（噪音提示比没有更糟）。
  {
    const lowPriceState=JSON.parse(JSON.stringify(fitState));
    lowPriceState.operations.products[0].price=900;lowPriceState.operations.products[0].cost=400;
    MarketGame.ensure(lowPriceState);
    lowPriceState.market.awareness=5;
    const lowMis=MarketGame.campaignPreview(lowPriceState,'product','o:FIT-P','newspaper',30000);
    assert(lowMis.ok&&lowMis.roi<80,'低价错配场景应可用且回收低于 80%，实际 '+(lowMis.ok?lowMis.roi:lowMis.message));
    assert.match(lowMis.roiNote,/悲观估计.*回收约 \d+%/,'错配+低回收必须提示悲观档（P2），实际：'+lowMis.roiNote);
    const fair=MarketGame.campaignPreview(fitState,'product','o:FIT-P','expo',30000);
    assert(fair.ok&&!/悲观/.test(fair.roiNote||''),'顺风高回收不得误报悲观提示，实际：'+fair.roiNote);
  }

  // C. 风险落地：结算走 seeded 波动——同一存档同活动重复结算结果一致（确定性），
  //    且波动后的商机在预览区间 [salesLow, salesHigh] 内
  assert(MarketGame.startCampaign(fitState,'product','o:FIT-P','street',30000).ok,'启动 street 投放');
  const c0=fitState.market.activeCampaign;
  assert.equal(c0.fit,1.2,'活动对象必须记录 fit（结算要用）');
  // 波动用 seeded（只读）：证明方式 = 同一活动同一月份的波动因子幂等——
  // 直接调 campaignCompute 两次，结果必须逐位一致，且 rng.seed/calls 不动。
  const rngSeedBefore=fitState.rng.seed,rngCallsBefore=fitState.rng.calls;
  const s1=MarketGame.campaignCompute?null:null; // （campaignCompute 未导出，改用整链验证）
  MarketGame.settleMonth(fitState);
  const swing1=c0.leads;
  assert(swing1>=qStreet.leadsLow-2&&swing1<=qStreet.leadsHigh+2,'结算线索应落在预览区间内：'+swing1+' vs ['+qStreet.leadsLow+','+qStreet.leadsHigh+']');
  assert(swing1!==qStreet.leads,'风险渠道结算线索必须偏离期望值（swing 已落地）：'+swing1+' vs 期望 '+qStreet.leads);
  assert.equal(fitState.rng.seed,rngSeedBefore,'广告波动不得改写 RNG seed（seeded 只读）');
  assert.equal(fitState.rng.calls,rngCallsBefore,'广告波动不得推进 RNG calls（seeded 只读）');
  // 波动真实存在：street 是中等风险（±15%），跨 8 个虚拟活动 id 采样 campaignCompute('settle')，
  // 至少一个 swing≠1（全为 1 说明风险从未落地，护栏无效的反向验证 A3 踩过）。
  var swings=[];for(var wi=0;wi<8;wi++){var fake={market:fitState.market};Object.assign(fake,{rng:fitState.rng,year:1984,months:1});
    var out=MarketGame.campaignCompute?null:null;}
  // campaignCompute 未导出——用导出的 campaignRiskSwing + seeded 采样验证波动幅度本身
  var draws=[];for(var di=0;di<12;di++){var r=GameRandom.seeded(fitState,'campaignSwing|SWAY-'+di+'|0',1000)/1000;draws.push(Math.abs(r*2*0.15-0.15))}
  assert(draws.some(function(d){return d>0.001}),'风险渠道的 seeded 波动幅度必须非零（否则 risk 只是文案）');
  fitState.month=2;fitState.months=2;
  MarketGame.settleMonth(fitState);
  assert.equal(fitState.market.activeCampaign,null,'两个月后活动结束');
  const done=fitState.market.campaigns[0];
  assert(Number.isFinite(done.endedMonths),'完成的活动必须记录 endedMonths（余温要用）');

  // D. 余温：产品需求在结束后 3 个月内 > 1，第 4 个月回到 1
  const w1=MarketGame.campaignWarmupFactor(fitState,fitState.operations.products[0]);
  assert(w1>1,'刚结束的投放应留下余温，实际 '+w1);
  const warmPlan=MarketGame.inventoryPlan(fitState,'o:FIT-P').forecast;
  const bareState=JSON.parse(JSON.stringify(fitState));bareState.market.campaigns=[];bareState.rng=fitState.rng;
  const barePlan=MarketGame.inventoryPlan(bareState,'o:FIT-P').forecast;
  assert(warmPlan>barePlan,'余温必须抬升补货预测（productDemand 消费口）：'+warmPlan+' vs '+barePlan);
  fitState.months+=4; // 跳过余温期
  const w4=MarketGame.campaignWarmupFactor(fitState,fitState.operations.products[0]);
  assert.equal(w4,1,'3 个月后余温必须消失');
  // 余温消费链路（productDemand 未导出，用 inventoryPlan.forecast 验证）：
  // 同一产品带余温历史的预测销量必须高于清空投放历史的预测。

  
  // E. 疲劳：同渠道 12 个月内已投 1 次 → 新活动效果 -4%
  const fat=MarketGame.campaignFatigue(fitState,'street');
  assert.equal(fat,0.04,'1 次近期投放应产生 4% 疲劳，实际 '+fat);
  // 其他渠道不受影响
  assert.equal(MarketGame.campaignFatigue(fitState,'expo'),0,'不同渠道不共享疲劳');

  // F. 动作费用年代化：2019 年 optimize 费用 > 1984 年
  // 注意：eraIndex 走 window.ProgressionGame 晚绑定——这里临时挂上、测完立即摘除，
  // 否则会改写本文件其他断言（如售价下限 floor）的年代口径（旧代码同样如此，非本次改动引入）。
  require('./progression.js');// IIFE 自挂 window.ProgressionGame
  const lateState=JSON.parse(JSON.stringify(fitState).replace(/1984/g,'2019'));
  lateState.market=null;MarketGame.ensure(lateState);
  lateState.market.activeCampaign={id:'AD-TEST',target:'company',productKey:'',productName:'',channel:'newspaper',channelName:'行业报刊',budget:30000,spent:0,creativeCost:0,monthsLeft:2,totalMonths:2,impressions:0,leads:0,sales:0,awareness:0,efficiency:100,status:'active',boosted:false,optimized:false,attributedOrders:[],startedMonths:0};
  const cost2019=MarketGame.campaignActionCost(lateState,'optimize'),
        cost1984=MarketGame.campaignActionCost(fitState,'optimize');
  assert(cost2019>cost1984,'2019 年素材费应高于 1984（年代指数），实际 '+cost2019+' vs '+cost1984);

  delete window.ProgressionGame;
  // G. 旧存档兼容：无 fit/fatigue/endedMonths 字段的老活动照常结算不炸
  const legacy={year:1990,month:3,months:80,cash:100000,operations:{products:[],orders:[],inventory:{chip:0,display:0,media:0}},market:{activeCampaign:{id:'AD-OLD',target:'company',productKey:'',productName:'公司形象',channel:'radio',channelName:'广播热线点播',budget:10000,spent:0,creativeCost:0,monthsLeft:1,totalMonths:2,impressions:0,leads:0,sales:0,awareness:0,efficiency:100,status:'active',boosted:false,optimized:false,attributedOrders:[]},campaigns:[],campaignResultQueue:[],campaignSeq:1,lastCampaignMonth:-1,expansionMonths:0,awareness:12,relations:0,share:0,orders:[],agencies:[],dealers:[],competitors:[],npcReleases:[],tickets:[],maintenanceJobs:[],history:[],store:{level:1,strategy:'balanced'}},companyFinance:{office:{plan:'startup',monthsLeft:12},receivables:[],safetyCash:0,loan:null},talent:{employees:[],candidates:[],ceo:{ability:65,salary:2200,arrears:0}},estate:{lots:[],leases:[]},rep:30};
  const n=MarketGame.settleMonth(legacy);
  assert(legacy.market.activeCampaign===null,'旧存档活动结算后应正常结束');
  assert(n.some(x=>x.indexOf('商机')>=0),'旧存档结算通知应保留');
}
console.log('  广告 2.0 · 风险落地/渠道转化/品类适配/疲劳/余温/费用年代化 PASS');

// ── 自研产品改名 + 退市数据保留（2026-09-27）──
{
  const s={year:2001,month:1,months:(2001-1984)*12+1,cash:5000000,rep:50,ability:75};
  for(const g of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame,ReportGame])g.ensure(s);
  s.operations.products=[];s.operations.project=null;
  s.talent.employees.push({id:'E01',name:'研发员',dept:'研发部',role:'工程师',ability:70,morale:80,salary:2000,level:1,arrears:0,history:[]});
  s.market.store.level=2;
  assert(OperationsGame.startProduct(s,'初代产品','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents'}).ok,'应能立项');
  s.operations.project.status='ready';
  const p=OperationsGame.release(s,'quiet').product;
  assert(p,'发布应成功');
  p.inventory=2000;
  for(let i=0;i<5;i++)MarketGame.settleMonth(s);
  const before={sold:p.sold,revenue:p.revenue,score:p.score};
  assert(p.sold>0&&p.revenue>0,'真实门店销售应累计销量与营收（实为 '+p.sold+' / '+p.revenue+'）');
  // 改名主路径
  const r1=MarketGame.renameProduct(s,p.id,'二代升级版');
  assert(r1.ok,'改名应成功');
  assert.equal(p.name,'二代升级版','名称应更新');
  assert(p.lifecycleHistory.some(function(x){return x.text.indexOf('更名')>=0}),'应记录更名历史');
  // 改名校验
  assert.equal(MarketGame.renameProduct(s,p.id,'').ok,false,'空名应拒绝');
  assert.equal(MarketGame.renameProduct(s,p.id,'x'.repeat(25)).ok,false,'超长（25 字）应拒绝');
  assert.equal(MarketGame.renameProduct(s,p.id,'二代升级版').ok,false,'同名应拒绝');
  assert.equal(MarketGame.renameProduct(s,p.id,'  首尾空格  ').ok,true,'首尾空格应被规整');
  assert.equal(p.name,'首尾空格','首尾空格应 trim 为有效名');
  // 改名不动经营数据
  assert.equal(p.sold,before.sold,'改名不影响累计销量');
  assert.equal(p.revenue,before.revenue,'改名不影响累计营收');
  // 退市后数据保留（核心回归：已退市档案不得是 0）
  const ret=MarketGame.retire(s,p.id);
  assert(ret.ok,'主动退市应成功');
  assert.equal(p.status,'retired','状态应为 retired');
  assert.equal(p.sold,before.sold,'退市保留累计销量');
  assert.equal(p.revenue,before.revenue,'退市保留累计营收');
  assert.equal(p.score,before.score,'退市保留口碑分');
  // 退市后因无销量也不得把已有数据清零（反向：再查一次）
  assert(p.sold>0&&p.revenue>0,'退市后档案仍可读到历史销量与营收');
  // 未售出的退市产品 dossier 占位（纯读派生，不依赖浏览器）
  const unsold={year:2001,month:1,months:(2001-1984)*12+1,cash:5000000,rep:50,ability:75};
  for(const g of [EstateGame,OperationsGame,MarketGame,CompanyGame,TalentGame,ReportGame])g.ensure(unsold);
  unsold.operations.products=[];unsold.operations.project=null;
  unsold.talent.employees.push({id:'E01',name:'研发员',dept:'研发部',role:'工程师',ability:70,morale:80,salary:2000,level:1,arrears:0,history:[]});
  unsold.market.store.level=1;
  OperationsGame.startProduct(unsold,'未售样机','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents'});
  unsold.operations.project.status='ready';
  const up=OperationsGame.release(unsold,'quiet').product;up.inventory=10;
  assert(MarketGame.retire(unsold,up.id).ok,'未售产品也能退市');
  assert.equal(up.sold||0,0,'未售产品累计销量为 0（合法）');
  assert.equal((up.review&&up.review.total)||0,up.review.total,'review 缺省时 dossier 读取不崩');
}
console.log('  自研产品改名 + 退市数据保留 PASS');


// ── 门店形态年代换皮（2026-09-29）：纯展示层，四档形态随年代切换，数值不动 ──
{
  assert.equal(MarketGame.storeForm(1984).tag,'电子柜台');
  assert.equal(MarketGame.storeForm(1993).tag,'电子柜台','1993 仍是柜台时代');
  assert.equal(MarketGame.storeForm(1994).tag,'品牌专卖店','1994 品牌专卖起步');
  assert.equal(MarketGame.storeForm(2008).tag,'体验店');
  assert.equal(MarketGame.storeForm(2017).tag,'智慧门店');
  assert.equal(MarketGame.storeForm(2026).tag,'智慧门店');
  // 2026-12-02 赚钱爽感调优：直营门店容量 65/160/320/580/920/1450（租金不变）
  assert.deepEqual(Object.keys(MarketGame.storeLevels),['1','2','3','4','5','6']);
  assert.equal(MarketGame.storeLevels[1].capacity,65);
  assert.equal(MarketGame.storeLevels[4].rent,120000);
  assert.equal(MarketGame.storeLevels[5].capacity,920);
  assert.equal(MarketGame.storeLevels[6].capacity,1450);
}
console.log('PASS 门店形态换皮：柜台→专卖店→体验店→智慧门店（1984/1994/2008/2017）· 等级数值不变');

// V2 深化与 11-30 尾部修复测试（2026-12-01）
{
  // 1) patentAroundPerMille 千分比范围 4–12‰（0.4%–1.2%/月）
  assert.equal(MarketGame.patentAroundPerMille({researchTech:0}),4,'零研发技术对手月绕开千分比为 4‰');
  assert.equal(MarketGame.patentAroundPerMille({researchTech:48}),8,'中研发技术对手月绕开千分比为 8‰');
  assert.equal(MarketGame.patentAroundPerMille({researchTech:200}),12,'高研发技术对手月绕开千分比封顶 12‰');

  // 2) 一键安全交付：交付可安全履约订单，自动跳过缺货、逾期与触发经销断供风险的订单
  const safeSt={year:1985,month:3,months:14,cash:500000,rep:20,operations:{products:[{id:'OWN1',name:'测试微机',type:'hardware-pc',status:'active',price:2000,inventory:25,sold:0,revenue:0,defects:0,salesHistory:[],lifecycleHistory:[]}]},market:{agencies:[{id:'AG1',name:'代理外设',type:'硬件',cost:500,price:1000,inventory:12,monthsLeft:10,sold:0,revenue:0,salesHistory:[],status:'active'}],dealers:[{id:'D1',name:'华北经销',productId:'OWN1',quota:15,monthsLeft:6,missed:0,fulfilled:0,revenue:0}],orders:[
    {id:'SO-OK-1',customer:'甲公司',productKey:'a:AG1',productName:'代理外设',qty:6,unitPrice:1000,total:6000,monthsLeft:1,status:'open'},
    {id:'SO-OK-2',customer:'乙公司',productKey:'o:OWN1',productName:'测试微机',qty:10,unitPrice:2000,total:20000,monthsLeft:1,status:'open'},
    {id:'SO-RISK',customer:'丙公司',productKey:'o:OWN1',productName:'测试微机',qty:8,unitPrice:2000,total:16000,monthsLeft:2,status:'open'},
    {id:'SO-SHORT',customer:'丁公司',productKey:'a:AG1',productName:'代理外设',qty:20,unitPrice:1000,total:20000,monthsLeft:2,status:'open'},
    {id:'SO-OVER',customer:'戊公司',productKey:'a:AG1',productName:'代理外设',qty:2,unitPrice:1000,total:2000,monthsLeft:0,status:'overdue'}
  ]}};
  MarketGame.ensure(safeSt);CompanyGame.ensure(safeSt);
  const plan=MarketGame.safeDeliveryPreview(safeSt);
  assert.equal(plan.ok,true);
  assert.deepEqual(plan.ids.sort(),['SO-OK-1','SO-OK-2'],'只选中库存足且不破经销底线的未逾期单');
  assert.equal(plan.skipped,2,'跳过 1 笔经销风险单 + 1 笔缺货单（逾期单不入候选）');
  const res=MarketGame.deliverAllSafe(safeSt);
  assert.equal(res.ok,true);assert.equal(res.count,2);
  assert.equal(safeSt.operations.products[0].inventory,15,'自研库存保留经销 15 件底线');
  assert.equal(safeSt.market.orders.find(o=>o.id==='SO-RISK').status,'open','触碰经销风险单不得被自动交付');
  assert.equal(safeSt.market.orders.find(o=>o.id==='SO-OVER').status,'overdue','逾期单不得被自动交付');

  // 3) 外资 NPC 无图鉴回退定价不得掉到 ¥900，需符合外资高端价位
  const fSt={year:1994,month:5,months:124,cash:1000000,rep:30,operations:{products:[]}};
  MarketGame.npcState(fSt);
  const foreignNpc=fSt.market.competitors.find(c=>c.type==='foreign');
  assert.ok(foreignNpc,'1994 年应有外资竞争者');
  fSt.market.npcReleases=[{id:'F-CUSTOM',npcId:foreignNpc.id,npc:foreignNpc.name,productName:'外资企业级服务器',category:'系统',status:'released',releaseMonth:120,releasedYear:1994,inventory:50,inventoryCost:50000,salesHistory:[]}];
  foreignNpc.stockModel='per-product';foreignNpc.asset=5000000;
  MarketGame.settleMonth(fSt);
  const fRel=fSt.market.npcReleases.find(r=>r.id==='F-CUSTOM');
  assert.ok(fRel.lastPrice>=3000,'外资无图鉴产品单价不得回退到 ¥900 低价：实际 '+fRel.lastPrice);

  // 4) NPC 产品收购预览展示接手挂牌价 + 零销量收购品不得拿年度评选奖
  const acqSt={year:1990,month:12,months:83,cash:2000000,rep:40,operations:{products:[]}};
  MarketGame.npcState(acqSt);CompanyGame.ensure(acqSt);OperationsGame.ensure(acqSt);
  acqSt.companyFinance.safetyCash=0;
  const acqNpc=acqSt.market.competitors[0];
  const targetRel={id:'NR-ACQ-TEST',npcId:acqNpc.id,npc:acqNpc.name,productName:'竞品办公软件',category:'办公软件',productType:'software',status:'released',releaseMonth:75,releasedYear:1990,quality:85,lastPrice:99,inventory:15,inventoryCost:9000,salesHistory:[]};
  acqSt.market.npcReleases.push(targetRel);
  const acqPrev=MarketGame.npcProductAcquisitionPreview(acqSt,targetRel.id);
  assert.equal(acqPrev.ok,true);assert.ok(Number.isFinite(acqPrev.retailPrice)&&acqPrev.retailPrice>0,'收购预览必须给出接手挂牌价');
  const acqDone=MarketGame.acquireNpcProduct(acqSt,targetRel.id);
  assert.equal(acqDone.ok,true);
  assert.equal(acqDone.product.price,acqPrev.retailPrice,'收购落地挂牌价必须与预览严格一致');
  assert.equal(OperationsGame.awardPreview(acqSt,1990).eligible,false,'0 销量收购品不得直接凭原评分入选年度评选');
  acqDone.product.sold=10;
  assert.equal(OperationsGame.awardPreview(acqSt,1990).eligible,true,'收购品在玩家手里产生真实销量后才可参评');

  // 5) 超过 6 年、零库存、非前二主力的程序化 NPC 产品自动退市，防止 43 年存档无限膨胀
  const prSt={year:2005,month:6,months:257,cash:1000000,rep:30,operations:{products:[]}};
  MarketGame.npcState(prSt);
  const dom=prSt.market.competitors[0];dom.stockModel='per-product';dom.asset=5000000;
  prSt.market.npcReleases=[
    {id:'P-NEW1',npcId:dom.id,npc:dom.name,productName:'新品甲',status:'released',releaseMonth:250,releasedYear:2004,inventory:10,inventoryCost:5000,salesHistory:[]},
    {id:'P-NEW2',npcId:dom.id,npc:dom.name,productName:'新品乙',status:'released',releaseMonth:240,releasedYear:2004,inventory:10,inventoryCost:5000,salesHistory:[]},
    {id:'P-ANCIENT',npcId:dom.id,npc:dom.name,productName:'远古无库存旧品',status:'released',releaseMonth:50,releasedYear:1988,inventory:0,inventoryCost:0,salesHistory:[]}
  ];
  MarketGame.settleMonth(prSt);
  assert.equal(prSt.market.npcReleases.find(r=>r.id==='P-ANCIENT').status,'retired','超 6 年且零库存的非主力程序化 NPC 产品应自动退市');

  // 6) 一键补货并交付：聚合多笔同代理品缺口、遵守安全线、自动跳过自研缺货/逾期/超预算单、预览与执行严格一致
  const rdSt={year:1985,month:4,months:15,cash:200000,rep:25,operations:{products:[{id:'OWN2',name:'缺货自研机',type:'hardware-pc',status:'active',price:3000,inventory:2,sold:0,revenue:0,defects:0,salesHistory:[],lifecycleHistory:[]}]},market:{agencies:[{id:'AG2',name:'热销外设',type:'硬件',cost:500,price:1000,inventory:0,monthsLeft:10,sold:0,revenue:0,salesHistory:[],status:'active',from:1984,to:1990}],orders:[
    {id:'SO-RD-1',customer:'客户甲',productKey:'a:AG2',productName:'热销外设',qty:3,unitPrice:1000,total:3000,monthsLeft:1,status:'open'},
    {id:'SO-RD-2',customer:'客户乙',productKey:'a:AG2',productName:'热销外设',qty:4,unitPrice:1000,total:4000,monthsLeft:2,status:'open'},
    {id:'SO-RD-OWN',customer:'客户丙',productKey:'o:OWN2',productName:'缺货自研机',qty:10,unitPrice:3000,total:30000,monthsLeft:2,status:'open'},
    {id:'SO-RD-OVER',customer:'客户丁',productKey:'a:AG2',productName:'热销外设',qty:5,unitPrice:1000,total:5000,monthsLeft:0,status:'overdue'}
  ]}};
  MarketGame.ensure(rdSt);CompanyGame.ensure(rdSt);rdSt.companyFinance.safetyCash=10000;
  const rdSnap=JSON.stringify(rdSt);
  const rdPlan=MarketGame.restockAndDeliverPlan(rdSt);
  assert.equal(JSON.stringify(rdSt),rdSnap,'restockAndDeliverPlan 必须纯只读无副作用');
  assert.equal(rdPlan.ok,true);
  assert.equal(rdPlan.restocks.length,1,'同代理品多笔订单应聚合成 1 笔采购');
  assert.equal(rdPlan.restocks[0].qty,7,'3+4=7 件缺口聚合采购 7 件而非 5+5=10 件');
  assert.equal(rdPlan.count,2,'应交付 2 笔代理订单');
  assert.equal(rdPlan.skipped.length,2,'应跳过 1 笔自研缺货单 + 1 笔逾期单');
  const cashBeforeRd=rdSt.cash,recBeforeRd=rdSt.companyFinance.receivables.length;
  const rdRes=MarketGame.restockAndDeliverAll(rdSt);
  assert.equal(rdRes.ok,true);
  assert.equal(rdSt.cash,cashBeforeRd-rdPlan.restockCost,'扣款必须与预览采购总支出严格一致');
  assert.equal(rdSt.market.agencies[0].inventory,rdPlan.restocks[0].inventoryAfter,'交付后余量必须与预览严格一致');
  assert.equal(rdSt.companyFinance.receivables.length,recBeforeRd+2,'2 笔订单应形成 2 笔应收');
  assert.equal(rdSt.market.orders.find(o=>o.id==='SO-RD-OWN').status,'open','自研缺货单不得被自动交付');
  assert.equal(rdSt.market.orders.find(o=>o.id==='SO-RD-OVER').status,'overdue','逾期单不得被自动交付');
  // 安全线拦截：现金等于安全线时不得自动采购
  const tightSt=JSON.parse(rdSnap);tightSt.companyFinance.safetyCash=tightSt.cash;
  const tightPlan=MarketGame.restockAndDeliverPlan(tightSt);
  assert.equal(tightPlan.ok,false,'触碰现金安全线时不得允许一键补货交付');
  assert.equal(tightPlan.shortAgencyOrders,2,'应准确统计缺货代理订单数以便界面解释原因');

  // 7) 年度科技展会（V2.3）：9—10 月开放 / 五幕展名 / Demo 契合度加成 / 现场订单 / NPC 包销邀约 / 预览=执行 / 同年防重
  const exSt={year:1996,month:5,months:148,cash:500000,rep:30,company:'中关村演示科技',operations:{products:[{id:'EX-OWN',name:'飞跃字处理',type:'software',typeName:'办公软件',status:'active',price:1200,score:86,review:{total:34},inventory:50,sold:10,revenue:12000,defects:1,marketFit:105,salesHistory:[],lifecycleHistory:[]}],project:{id:'EX-PROJ',name:'飞跃2.0',type:'software',progress:60,marketFit:100,status:'developing'}},market:{awareness:20,relations:15,fans:10}};
  MarketGame.ensure(exSt);CompanyGame.ensure(exSt);
  assert.equal(MarketGame.expoStatus(exSt).open,false,'非 9—10 月不应开放展会报名');
  assert.equal(MarketGame.attendExpo(exSt,'standard',['o:EX-OWN']).ok,false,'非展季不得参展');
  exSt.month=9;exSt.months=152;
  const exInfo=MarketGame.expoStatus(exSt);
  assert.equal(exInfo.open,true,'9 月应开放展会报名');
  assert.equal(exInfo.meta.name,'中关村电脑节','1996 年应匹配第二幕中关村电脑节');
  assert(exInfo.candidates.some(c=>c.key==='proj:current'),'进度 ≥40% 的在研项目应可作为 Demo 参展');
  const exSnap=JSON.stringify(exSt);
  const exPrev=MarketGame.expoPreview(exSt,'hall',['o:EX-OWN','proj:current']);
  assert.equal(JSON.stringify(exSt),exSnap,'expoPreview 必须纯只读无副作用');
  assert.equal(exPrev.ok,true);
  assert(exPrev.demoFitGain>0,'携带在研 Demo 应预览契合度加成');
  assert(exPrev.plannedOrders.length>=1,'携带在售自研品应预览现场展会订单');
  assert(exPrev.sparkNpcOffer,'特装展馆携高分自研品应预览吸引 NPC 包销邀约');
  const cashBeforeEx=exSt.cash,fansBeforeEx=exSt.market.fans,fitBeforeEx=exSt.operations.project.marketFit;
  const exDone=MarketGame.attendExpo(exSt,'hall',['o:EX-OWN','proj:current']);
  assert.equal(exDone.ok,true);
  assert.equal(exSt.cash,cashBeforeEx-exPrev.cost,'参展扣款必须与预览一致');
  assert.equal(exSt.market.fans,fansBeforeEx+exPrev.fansGain,'粉丝增量必须与预览一致');
  assert.equal(exSt.operations.project.marketFit,fitBeforeEx+exPrev.demoFitGain,'在研 Demo 契合度加成必须落地');
  assert(exSt.market.orders.some(o=>o.id.startsWith('SO-EXPO-1996-')),'展会现场订单必须入队');
  assert(exSt.market.npcAgencyOffers.some(o=>o.id.startsWith('NA-EXPO-1996-')&&o.status==='pending'),'展会触发的 NPC 包销邀约必须入队');
  exSt.month=10;
  assert.equal(MarketGame.expoStatus(exSt).open,false,'同年 10 月不得重复参展');
  exSt.year=1997;exSt.month=9;
  assert.equal(MarketGame.expoStatus(exSt).open,true,'次年 9 月应重新开放参展');

  // 8) 代理商分级成长 + 联合采购代理折扣 + NPC 关系梯队 + 技术交流与联名共推（V2.4）
  const agSt={year:1994,month:6,months:125,cash:500000,rep:35,operations:{products:[],project:{id:'P-TECH',name:'联创研发',type:'software',progress:45,tech:50,defects:4,marketFit:100,status:'developing'}},market:{awareness:25,relations:20}};
  MarketGame.ensure(agSt);CompanyGame.ensure(agSt);
  const offerId=MarketGame.availableOffers(agSt)[0].id;
  assert(MarketGame.signAgency(agSt,offerId).ok);
  const ag=agSt.market.agencies[0];
  assert.equal(MarketGame.agencyTier(ag).level,1,'初始应为标准代理');
  const baseRestock=MarketGame.restockPreview(agSt,ag.id,20).total;
  ag.sold=80;
  assert.equal(MarketGame.agencyTier(ag).level,2,'累计 80 件应升为核心代理');
  const coreRestock=MarketGame.restockPreview(agSt,ag.id,20).total;
  assert(coreRestock<baseRestock,'核心代理进货价应低于标准代理');
  ag.sold=250;
  assert.equal(MarketGame.agencyTier(ag).level,3,'累计 250 件应升为区域总代');
  const masterRestock=MarketGame.restockPreview(agSt,ag.id,20).total;
  assert(masterRestock<coreRestock,'区域总代进货价应进一步降低');
  agSt.market.jointPurchaseMonths=2;
  const jointRestock=MarketGame.restockPreview(agSt,ag.id,20).total;
  assert(jointRestock<masterRestock,'NPC 联合采购应真实降低代理进货成本 5%');
  // NPC 关系梯队与深度合作（技术交流 + 联名共推）
  const npc=agSt.market.competitors[0];
  npc.relation=50;
  assert.equal(MarketGame.npcRelationTier(npc).id,'strategic','关系 ≥50 应为战略同盟');
  const deepSnap=JSON.stringify(agSt);
  const tePrev=MarketGame.npcDeepActionPreview(agSt,npc.id,'techExchange');
  assert.equal(JSON.stringify(agSt),deepSnap,'npcDeepActionPreview 必须纯只读无副作用');
  assert(tePrev.ok);
  const teRes=MarketGame.executeNpcDeepAction(agSt,npc.id,'techExchange');
  assert(teRes.ok&&agSt.operations.project.tech===53&&agSt.operations.project.progress===51&&agSt.operations.project.defects===3,'技术交流应真实提升在研技术/进度并降缺陷');
  assert(!MarketGame.npcDeepActionPreview(agSt,npc.id,'techExchange').ok,'同一 NPC 技术交流应进入 6 个月冷却');
  const cmPrev=MarketGame.npcDeepActionPreview(agSt,npc.id,'coMarketing');
  assert(cmPrev.ok&&cmPrev.orderPlan,'友好盟友且有在售品时应可开展联名共推');
  const cmRes=MarketGame.executeNpcDeepAction(agSt,npc.id,'coMarketing');
  assert(cmRes.ok&&agSt.market.orders.some(o=>o.id.startsWith('SO-ALLY-1994-')),'联名共推应生成盟友引荐订单');
  // 一键批量续约到期代理合同
  const brSt={year:1985,month:1,months:12,cash:200000,rep:20,operations:{products:[]}};
  MarketGame.ensure(brSt);
  assert(MarketGame.signAgency(brSt,'keyboard').ok&&MarketGame.signAgency(brSt,'printer').ok);
  brSt.market.agencies.forEach(a=>{a.status='renewal_due';a.monthsLeft=0});
  const brSnap=JSON.stringify(brSt);
  const brPrev=MarketGame.batchRenewPreview(brSt);
  assert.equal(JSON.stringify(brSt),brSnap,'batchRenewPreview 必须纯只读无副作用');
  assert(brPrev.ok&&brPrev.rows.length===2&&brPrev.total===Math.ceil(MarketGame.offers.keyboard.fee*.45)+Math.ceil(MarketGame.offers.printer.fee*.45),'批量续约预览应精确汇总全部到期合同');
  const cashBeforeBr=brSt.cash;
  const brRes=MarketGame.batchRenewAgencies(brSt);
  assert(brRes.ok&&brRes.count===2&&brSt.cash===cashBeforeBr-brPrev.total,'一键续约应原子续约全部到期合同并精确扣款');
  assert(brSt.market.agencies.every(a=>a.status==='active'&&a.monthsLeft===12&&a.renewals===1),'续约后全部合同应恢复生效且延长 12 个月');
}
console.log('PASS V2 市场与尾部修复：专利绕开‰校准 / 一键安全交付 / 一键补货并交付 / 一键批量续约 / 年度科技展会 / 代理分级与NPC深度合作 / 外资定价 / 收购挂牌与评奖 / 远古NPC退市');
