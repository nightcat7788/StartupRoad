const assert=require('node:assert/strict');
global.window=global;
require('./progression.js');
require('./history.js');
require('./report.js');
require('./estate.js');
require('./talent.js');
require('./company.js');
require('./operations.js');

const state={year:1984,month:1,months:0,cash:500000,ability:72};
// Supplier performance must distinguish observed receipts from promises and forecasts.
const performanceState={year:1984,month:1,months:0,cash:10000000,ability:72};OperationsGame.ensure(performanceState);
let performance=OperationsGame.supplierPerformance(performanceState,'chuangke');
assert.equal(performance.cleanDeliveryRate,null);assert.equal(performance.avgPrice,null);assert.equal(performance.share,null);assert.deepEqual(performance.trend,[null,null,null]);
assert(OperationsGame.applySupplierPolicy(performanceState,'chuangke','increase').ok);
performance=OperationsGame.supplierPerformance(performanceState,'chuangke');assert.equal(performance.targetShare,70);assert.equal(performance.share,null,'签策略不制造实际采购占比');
const otherChip=OperationsGame.materials.chip.suppliers.find(x=>x.id!=='chuangke').id;
assert(OperationsGame.order(performanceState,'chip','chuangke',1000).ok);assert(OperationsGame.order(performanceState,'chip',otherChip,10).ok);assert(OperationsGame.order(performanceState,'display','huaxing',1000).ok);
performance=OperationsGame.supplierPerformance(performanceState,'chuangke');assert.equal(performance.share,99,'同物料按数量统计，不按订单笔数或混合不同物料');assert.equal(performance.avgPrice,null,'尚未入库不产生入库均价');assert.equal(performance.targetShare,70);
performanceState.operations.orders.forEach(o=>o.riskRoll=0);OperationsGame.settleMonth(performanceState);
performance=OperationsGame.supplierPerformance(performanceState,'chuangke');assert.equal(performance.cleanDeliveryRate,100);assert.equal(performance.exceptionRate,0);assert.equal(performance.sampleSize,1);assert.equal(performance.avgPrice,performanceState.operations.receipts.find(x=>x.supplierId==='chuangke').total/1000);
assert(OperationsGame.order(performanceState,'chip','chuangke',10).ok);const failed=performanceState.operations.orders.find(x=>x.supplierId==='chuangke');failed.riskRoll=99;OperationsGame.settleMonth(performanceState);
performance=OperationsGame.supplierPerformance(performanceState,'chuangke');assert.equal(performance.cleanDeliveryRate,100);assert.equal(performance.exceptionRate,0);assert.equal(performance.pendingExceptions,1,'未完成异常不能除以已完成订单产生超100%的异常率');
assert(OperationsGame.resolveOrderException(performanceState,failed.id,'expedite').ok);OperationsGame.settleMonth(performanceState);
performance=OperationsGame.supplierPerformance(performanceState,'chuangke');assert.equal(performance.sampleSize,2);assert.equal(performance.cleanDeliveryRate,50);assert.equal(performance.exceptionRate,50);assert.equal(performance.pendingExceptions,0);
const performanceReload=JSON.parse(JSON.stringify(performanceState));assert.equal(OperationsGame.supplierPerformance(performanceReload,'chuangke').share,performance.share);performanceReload.months=3;assert.equal(OperationsGame.supplierPerformance(performanceReload,'chuangke').targetShare,null);assert.equal(OperationsGame.supplierPerformance(performanceReload,'chuangke').share,performance.share);
const oldPerformance={year:1984,month:1,months:0,cash:100000};OperationsGame.ensure(oldPerformance);oldPerformance.operations.receipts=[{id:'OLD',supplier:'创科科技',materialId:'chip',qty:10,total:8000}];oldPerformance.operations.supplierPerformanceHistory=[{supplierId:'chuangke',onTimeRate:95}];oldPerformance.operations.supplierStats.chuangke={orders:999,completed:999,onTime:999,exceptions:0};const legacyBefore=JSON.stringify(oldPerformance);const legacyPerformance=OperationsGame.supplierPerformance(oldPerformance,'chuangke');assert.equal(legacyPerformance.avgPrice,800);assert.equal(legacyPerformance.cleanDeliveryRate,null,'旧入库缺少异常标记时不假定合格');assert.deepEqual(legacyPerformance.trend,[null,null,null]);
assert.equal(JSON.stringify(oldPerformance),legacyBefore,'查询不能修改已有统计和旧记录');
oldPerformance.operations.receipts.push({id:'NEW',supplierId:'chuangke',materialId:'chip',qty:30,total:30000,hadException:false});const weightedPerformance=OperationsGame.supplierPerformance(oldPerformance,'chuangke');assert.equal(weightedPerformance.avgPrice,950,'入库均价按数量加权');assert.equal(weightedPerformance.sampleSize,1,'旧记录有价格但无结果时，仅参与均价');
assert.equal(performanceState.operations.supplierPerformanceHistory.filter(x=>x.supplierId==='chuangke').length,1,'同一月反复调用月结只保留一个统计快照');
const identityState={year:1984,month:1,months:0,cash:500000,ability:72};
assert(OperationsGame.startProduct(identityState,'重复立项验证','hardware').ok);
const firstProjectId=identityState.operations.project.id;
assert(firstProjectId,'研发项目需要稳定标识，供待办区分不同项目');
const identityReload=JSON.parse(JSON.stringify(identityState));
assert(OperationsGame.cancelProject(identityReload).ok);
assert(OperationsGame.startProduct(identityReload,'重复立项验证','hardware').ok);
assert.notEqual(identityReload.operations.project.id,firstProjectId,'读档后同名重建不复用已读消息');
const projectIds=new Set();
const readOnlyQuoteState={year:1994,month:1,months:120,cash:100000};
const readOnlyQuoteBefore=JSON.stringify(readOnlyQuoteState),readOnlyQuote=OperationsGame.quote(readOnlyQuoteState,'media','xinda');
// 物料报价只挂当年 CPI（可被“供应锁价”冻结），不再叠加年代指数，否则锁价策略会失效且重复计通胀。
assert.equal(readOnlyQuote.price,Math.ceil(25*(1+ProgressionGame.climate(1994).cpi/100)));
assert.equal(JSON.stringify(readOnlyQuoteState),readOnlyQuoteBefore,'CPI 报价不能触发历史事件或初始化存档');
// Purchase quantities must reach the order unchanged; preview and payment share one quote.
const purchaseValidation={year:1984,month:1,months:0,cash:100000,ability:72};
OperationsGame.ensure(purchaseValidation);OperationsGame.quote(purchaseValidation,'chip','chuangke');
for(const qty of [10.9,9,1001,NaN,Infinity,'',null,-10]){
 const before=JSON.stringify(purchaseValidation);assert(!OperationsGame.order(purchaseValidation,'chip','chuangke',qty).ok,'采购拒绝无效数量 '+qty);assert.equal(JSON.stringify(purchaseValidation),before);
}
for(const materialId of Object.keys(OperationsGame.materials))for(const supplier of OperationsGame.materials[materialId].suppliers)for(const qty of [11,1000]){
 const s={year:2004,month:1,months:240,cash:10000000,ability:72};OperationsGame.ensure(s);OperationsGame.quote(s,materialId,supplier.id);
 const before=JSON.stringify(s),q=OperationsGame.purchasePreview(s,materialId,supplier.id,qty);
 assert(q.ok);assert.equal(JSON.stringify(s),before);assert.equal(q.total,q.quote.price*qty);assert.equal(q.deposit,Math.ceil(q.total*.4));assert.equal(q.deposit+q.balance,q.total);
 const poor=JSON.parse(JSON.stringify(s));poor.cash=q.deposit-1;const poorBefore=JSON.stringify(poor);assert(!OperationsGame.purchasePreview(poor,materialId,supplier.id,qty).ok);assert(!OperationsGame.order(poor,materialId,supplier.id,qty).ok);assert.equal(JSON.stringify(poor),poorBefore);
 const cash=s.cash;assert(OperationsGame.order(s,materialId,supplier.id,qty).ok);const order=s.operations.orders[0];assert.equal(order.qty,qty);assert.equal(order.paid,q.deposit);assert.equal(order.balance,q.balance);assert.equal(s.cash,q.afterCash);assert.equal(s.operations.inventory[materialId],0);
 const restored=JSON.parse(JSON.stringify(s));
 for(let month=0;month<supplier.delivery;month++){restored.month++;restored.months++;OperationsGame.settleMonth(restored)}
 assert.equal(restored.operations.orders.length,0);assert.equal(restored.operations.inventory[materialId],qty);assert.equal(restored.cash,cash-q.total);assert.equal(restored.operations.receipts[0].total,q.total);
 const deliveredCash=restored.cash;OperationsGame.settleMonth(restored);assert.equal(restored.cash,deliveredCash);assert.equal(restored.operations.inventory[materialId],qty);assert.equal(restored.operations.receipts.length,1);
}
// ODM accepts exact whole quantities only; delivery consumes no extra cash or materials.
const odmValidation={year:2004,month:12,months:251,cash:100000000,ability:72};
assert(OperationsGame.startProduct(odmValidation,'代工边界核验','hardware').ok);
odmValidation.operations.project.status='ready';
const odmProduct=OperationsGame.release(odmValidation,'quiet').product;
OperationsGame.odmQuote(odmValidation,odmProduct.id,1000); // initialize existing optional state
for(const qty of [100.9,99,10001,NaN,Infinity,'',null,-100]){
  const before=JSON.stringify(odmValidation);
  assert(!OperationsGame.odmQuote(odmValidation,odmProduct.id,qty).ok,'代工报价拒绝无效数量 '+qty);
  assert(!OperationsGame.orderOdm(odmValidation,odmProduct.id,qty).ok);
  assert.equal(JSON.stringify(odmValidation),before,'无效代工不能扣款或占用额度');
}
// ODM 额度随自有产线分档：代工是补充产能，产线越多额度越高，扩产投资始终有边际价值。
const odmLines=odmValidation.operations.lines;
assert.equal(OperationsGame.odmBaseCapacity(odmValidation),1000+odmLines*500);
assert.equal(OperationsGame.odmHardCapacity(odmValidation),Math.min(10000,(1000+odmLines*500)*2));
assert.equal(OperationsGame.odmDefectRate,8);
odmValidation.operations.lines=odmLines+2;
assert.equal(OperationsGame.odmBaseCapacity(odmValidation),1000+(odmLines+2)*500,'扩产应同步抬高 ODM 额度');
odmValidation.operations.lines=odmLines;
const odmBase=OperationsGame.odmBaseCapacity(odmValidation);
const odmFirst=OperationsGame.odmQuote(odmValidation,odmProduct.id,1001),odmInitial=odmValidation.cash,odmStock=JSON.stringify(odmValidation.operations.inventory);
assert(odmFirst.ok);assert.equal(odmFirst.urgent,false);assert(OperationsGame.orderOdm(odmValidation,odmProduct.id,1001).ok);
assert.equal(odmValidation.operations.odmOrders[0].qty,1001);
assert.equal(odmValidation.operations.odmOrders[0].defectRate,8,'代工批次必须带固定缺陷率');
assert.equal(odmValidation.cash,odmInitial-odmFirst.total);
assert.equal(JSON.stringify(odmValidation.operations.inventory),odmStock);
assert.equal(OperationsGame.odmCapacity(odmValidation),OperationsGame.odmHardCapacity(odmValidation)-1001);
// 超出基础额度进入加急档：整单按更高溢价计价，但仍受硬顶约束
const odmSecond=OperationsGame.odmQuote(odmValidation,odmProduct.id,odmBase);
assert(odmSecond.ok);assert.equal(odmSecond.urgent,true);assert(odmSecond.premium>odmFirst.premium);
assert(OperationsGame.orderOdm(odmValidation,odmProduct.id,odmBase).ok);
const odmPaid=odmValidation.cash,odmCommitted=JSON.stringify(odmValidation);
assert(!OperationsGame.orderOdm(odmValidation,odmProduct.id,1000).ok);assert.equal(JSON.stringify(odmValidation),odmCommitted);
const odmReload=JSON.parse(JSON.stringify(odmValidation));odmReload.year=2005;odmReload.month=1;odmReload.months++;
assert.equal(OperationsGame.odmCapacity(odmReload),OperationsGame.odmHardCapacity(odmReload));
OperationsGame.settleOdm(odmReload);assert.equal(odmReload.operations.products[0].inventory,0);assert.equal(odmReload.operations.odmOrders.length,2);
odmReload.month=2;odmReload.months++;odmReload.operations.products[0].status='retired';
// 到货按 8% 固定缺陷率质检：命中的批次转为待处置事故（不直接入库），未命中才入库
odmReload.operations.odmOrders.forEach(o=>{o.qualityRoll=99}); // 强制通过质检，验证正常入库路径
OperationsGame.settleOdm(odmReload);
assert.equal(odmReload.operations.products[0].inventory,1001+odmBase);assert.equal(odmReload.operations.odmHistory.length,2);assert.equal(odmReload.operations.odmOrders.length,0);
OperationsGame.settleOdm(odmReload);assert.equal(odmReload.operations.products[0].inventory,1001+odmBase);assert.equal(odmReload.operations.odmHistory.length,2);
assert.equal(odmReload.cash,odmPaid);assert.equal(JSON.stringify(odmReload.operations.inventory),odmStock);assert.equal(odmReload.operations.capacity,300);
// 缺陷命中时代工批次转为质量事故，且标记为 odm（只能退回返修，不提升品质）
const odmBad={year:2004,month:12,months:251,cash:100000000,ability:72};
assert(OperationsGame.startProduct(odmBad,'代工质检核验','hardware').ok);
odmBad.operations.project.status='ready';
const odmBadProduct=OperationsGame.release(odmBad,'quiet').product;
OperationsGame.odmQuote(odmBad,odmBadProduct.id,1000);
assert(OperationsGame.orderOdm(odmBad,odmBadProduct.id,1000).ok);
odmBad.operations.odmOrders[0].qualityRoll=0; // 强制命中缺陷
odmBad.month=2;odmBad.months++;
OperationsGame.settleOdm(odmBad); // 第一个月：仍在运输途中
odmBad.month=3;odmBad.months++;
OperationsGame.settleOdm(odmBad); // 第二个月：到货并质检
// 简化（2026-09-22）：生产基地与它的处置界面下线后，代工不良品改为当场报废——
// 只减少到货数量，不再生成待处置事故，否则后续每一批都会被"先处置事故"永久挡住。
assert(!odmBad.operations.qualityIncident,'代工不良品不再生成待处置事故（处置界面已下线）');
assert.equal(odmBad.operations.products[0].inventory,920,'1000 件中报废 80 件，其余正常入库');
assert.equal(odmBad.operations.odmHistory[0].affected,80,'到货记录要写明报废数量');
// 自研批次的同类处置仍然提升品质，两者不可混为一谈
const odmOwn={year:2004,month:1,months:240,cash:100000000,ability:72};
assert(OperationsGame.startProduct(odmOwn,'自研质检核验','hardware').ok);
odmOwn.operations.project.status='ready';
const odmOwnProduct=OperationsGame.release(odmOwn,'quiet').product;
Object.keys(OperationsGame.materials).forEach(k=>odmOwn.operations.inventory[k]=1000);
OperationsGame.queueProduction(odmOwn,odmOwnProduct.id,10);
odmOwn.operations.batch.qualityRoll=0;odmOwn.operations.batch.monthsLeft=1;
OperationsGame.settleMonth(odmOwn);
assert(odmOwn.operations.qualityIncident,'自研批次质检不合格应转为待处置事故');
assert.equal(odmOwn.operations.qualityIncident.source,undefined);
const odmOwnFix=OperationsGame.qualityResolutionPreview(odmOwn,'rework');
assert.equal(odmOwnFix.name,'立即返工');
assert(odmOwnFix.after.score>odmOwnFix.before.score,'自研返工应提升产品品质');
// Production preview and execution share regional discounts, stock checks and integer quantities.
for(const type of ['hardware','software','game'])for(const region of ['innovation','industry','emerging'])for(const moving of [false,true])for(const qty of [10,11]){
  const s={year:2004,month:1,months:240,cash:500000,ability:72};
  assert(OperationsGame.startProduct(s,'排产核验',type).ok);s.operations.project.status='ready';const p=OperationsGame.release(s,'quiet').product;
  EstateGame.ensure(s);s.estate.region=region;s.estate.regionTransition=moving?1:0;
  Object.keys(OperationsGame.materials).forEach(k=>s.operations.inventory[k]=1000);
  const before=JSON.stringify(s),q=OperationsGame.productionQuote(s,p.id,qty),expected=Math.round(OperationsGame.types[type].labor*qty*OperationsGame.laborIndex(s)*EstateGame.regionEffects(s).production);
  assert(q.ok);assert.equal(q.labor,expected);assert.equal(q.afterCash,s.cash-expected);assert.equal(JSON.stringify(s),before,'报价不消费物料、资金或产能');
  const restored=JSON.parse(JSON.stringify(s));assert.equal(OperationsGame.productionQuote(restored,p.id,qty).labor,q.labor);
  assert(OperationsGame.queueProduction(s,p.id,qty).ok);assert.equal(s.cash,q.afterCash);assert.equal(s.operations.batch.cost,q.labor);assert.equal(s.operations.batch.defectRate,q.defectRate);
  for(const material of q.materials)assert.equal(s.operations.inventory[material.id],material.stock-material.need);
  const committed=JSON.stringify(s);assert(!OperationsGame.queueProduction(s,p.id,qty).ok);assert.equal(JSON.stringify(s),committed);
}
const productionInvalid={year:2004,month:1,months:240,cash:500000,ability:72};OperationsGame.startProduct(productionInvalid,'排产限制','hardware');productionInvalid.operations.project.status='ready';
const productionProduct=OperationsGame.release(productionInvalid,'quiet').product;EstateGame.ensure(productionInvalid);Object.keys(OperationsGame.materials).forEach(k=>productionInvalid.operations.inventory[k]=1000);
for(const qty of [10.9,9,301,NaN,Infinity,'',null,-10]){const before=JSON.stringify(productionInvalid);assert(!OperationsGame.productionQuote(productionInvalid,productionProduct.id,qty).ok);assert(!OperationsGame.queueProduction(productionInvalid,productionProduct.id,qty).ok);assert.equal(JSON.stringify(productionInvalid),before)}
for(const reason of ['missing','undefinedStock','cash','retired','quality']){
  const s=JSON.parse(JSON.stringify(productionInvalid));
  if(reason==='missing')s.operations.inventory.chip=0;if(reason==='undefinedStock')delete s.operations.inventory.chip;if(reason==='cash')s.cash=0;if(reason==='retired')s.operations.products[0].status='retired';if(reason==='quality')s.operations.qualityIncident={id:'Q-test'};
  const before=JSON.stringify(s),q=OperationsGame.productionQuote(s,productionProduct.id,10);assert(!q.ok);assert(q.message);assert(!OperationsGame.queueProduction(s,productionProduct.id,10).ok);assert.equal(JSON.stringify(s),before);
}
// Release quotes must report capped effects and never block a zero-cost recovery action.
for(const awareness of [20,99,100])for(const fit of [95,149,150])for(const planId of Object.keys(OperationsGame.launchPlans)){
  const s=JSON.parse(JSON.stringify(identityState));s.market={awareness};
  Object.assign(s.operations.project,{status:'ready',marketFit:fit});OperationsGame.ensure(s);
  const before=JSON.stringify(s),q=OperationsGame.releasePreview(s,planId),plan=OperationsGame.launchPlans[planId];
  assert(q.ok);assert.equal(JSON.stringify(s),before);
  assert.equal(q.awarenessBefore,awareness);assert.equal(q.awarenessAfter,Math.min(100,awareness+plan.awareness));
  assert.equal(q.awarenessGain,q.awarenessAfter-awareness);assert.equal(q.fitGain,Math.min(150,fit+plan.fit)-fit);
  const result=OperationsGame.release(s,planId);assert(result.ok);
  assert.equal(s.cash,q.afterCash);assert.equal(s.market.awareness,q.awarenessAfter);assert.equal(result.product.marketFit,q.nextFit);
  assert.equal(result.product.launchDemand,plan.demand);assert.equal(result.product.launchDemandMonths,4,'参考游戏开发物语：首发爆发窗扩到 4 个月线性衰减');assert.equal(result.product.inventory,0);
  assert.equal(result.result.awarenessBefore,q.awarenessBefore);assert.equal(result.result.awarenessAfter,q.awarenessAfter);
  const restored=JSON.parse(JSON.stringify(s));assert.equal(restored.operations.releaseResultQueue[0].awarenessAfter,q.awarenessAfter);
  const released=JSON.stringify(s);assert(!OperationsGame.release(s,planId).ok);assert.equal(JSON.stringify(s),released);
}
const recoveryRelease=JSON.parse(JSON.stringify(identityState));
recoveryRelease.companyFinance={safetyCash:150000};recoveryRelease.cash=50000;recoveryRelease.operations.project.status='ready';
recoveryRelease.operations.project.scopeBudgetRemaining=1000;assert(!OperationsGame.releasePreview(recoveryRelease,'quiet').ok,'免费首发不能绕过未付研发范围预算');
recoveryRelease.operations.project.scopeBudgetRemaining=0;recoveryRelease.operations.project.status='developing';assert(!OperationsGame.releasePreview(recoveryRelease,'quiet').ok,'免费首发不能绕过研发完成条件');
recoveryRelease.operations.project.status='ready';
assert(OperationsGame.releasePreview(recoveryRelease,'quiet').ok,'免费发布不降低现金，不应被安全线阻断');
assert(!OperationsGame.releasePreview(recoveryRelease,'expo').ok,'付费首发仍需保留安全储备');
const recoveryBefore=JSON.stringify(recoveryRelease);assert(!OperationsGame.release(recoveryRelease,'expo').ok);assert.equal(JSON.stringify(recoveryRelease),recoveryBefore);
assert(OperationsGame.release(recoveryRelease,'quiet').ok);assert.equal(recoveryRelease.cash,50000);
// Paid tests must produce actual improvements, never charge for a fully capped product.
for(const [defects,completeness,experience] of [[5,90,90],[1,99,99],[0,100,98],[1,100,100],[0,99,100],[0,100,100]]){
  const s=JSON.parse(JSON.stringify(identityState));
  Object.assign(s.operations.project,{status:'ready',defects,completeness,experience,extraTests:0});
  OperationsGame.ensure(s);
  const before=JSON.stringify(s),q=OperationsGame.testPreview(s),gain=[Math.min(2,defects),Math.min(4,100-completeness),Math.min(2,100-experience)];
  assert.equal(q.ok,gain.some(Boolean),'只有实际可提升指标才能追加测试');
  assert.equal(JSON.stringify(s),before,'报价不得改变项目或资金');
  const result=OperationsGame.addTest(s);
  if(!gain.some(Boolean)){assert(!result.ok);assert(result.message.includes('无需追加测试'));assert.equal(JSON.stringify(s),before);continue}
  assert(result.ok);assert.equal(s.cash,JSON.parse(before).cash-6000);
  assert.equal(result.message,'追加测试完成：修复缺陷 '+gain[0]+' 项，完成度 +'+gain[1]+'，体验 +'+gain[2]);
  assert.equal(s.operations.project.defects,defects-gain[0]);assert.equal(s.operations.project.completeness,completeness+gain[1]);assert.equal(s.operations.project.experience,experience+gain[2]);
  assert.equal(s.operations.project.extraTests,1);
  if(s.operations.project.defects===0&&s.operations.project.completeness===100&&s.operations.project.experience===100){const restored=JSON.parse(JSON.stringify(s)),snapshot=JSON.stringify(restored);assert(!OperationsGame.addTest(restored).ok);assert.equal(JSON.stringify(restored),snapshot)}
}
const waitingState=JSON.parse(JSON.stringify(identityState));
Object.assign(waitingState.operations.project,{status:'review',milestone:'prototype'});
const waitingCash=waitingState.cash,waitingProgress=waitingState.operations.project.progress;
assert(OperationsGame.settleMonth(waitingState).some(x=>x.includes('等待原型评审')));
assert.equal(waitingState.cash,waitingCash);assert.equal(waitingState.operations.project.progress,waitingProgress);
assert(OperationsGame.resolvePrototypeGate(waitingState,'continue').ok);
assert(OperationsGame.settleMonth(waitingState).some(x=>x.includes('等待产品功能取舍')));
for(let year=1984;year<=2026;year++){
  const s={year,cash:500000,staff:1,ability:100,current:null},offers=OperationsGame.commercialProjectOffers(s);
  assert.equal(offers.length,3,'three readable choices throughout the timeline');
  for(const p of offers){
    projectIds.add(p.id);
    assert(p.cost>0&&p.reward>p.cost&&p.months>=2&&p.months<=4);
    assert(OperationsGame.commercialProjectPreview(s,p.id).ok);
    assert(!OperationsGame.commercialProjectPreview({...s,year:p.from-1},p.id).ok);
    if(p.to)assert(!OperationsGame.commercialProjectPreview({...s,year:p.to+1},p.id).ok);
    assert(!OperationsGame.commercialProjectPreview({...s,staff:0},p.id).ok);
    assert(!OperationsGame.commercialProjectPreview({...s,ability:p.need-1},p.id).ok);
    assert(!OperationsGame.commercialProjectPreview({...s,cash:p.cost-1},p.id).ok);
    assert(!OperationsGame.commercialProjectPreview({...s,current:{id:'ongoing'}},p.id).ok);
    const snapshot=JSON.stringify(s);OperationsGame.commercialProjectPreview(s,p.id);assert.equal(JSON.stringify(s),snapshot);
  }
}
assert.equal(projectIds.size,15);
{
  const early=OperationsGame.commercialProjectOffers({year:1984}).find(function(x){return x.id==='campus'});
  const late=OperationsGame.commercialProjectOffers({year:2026}).find(function(x){return x.id==='knowledge-assistant'});
  assert.equal(early.cost,32000);
  assert.equal(early.reward,98000);
  assert(late.cost>76000&&late.reward>180000,'late-era project contracts follow the historical price index');
  assert.equal(OperationsGame.commercialProjectOffers({year:1984}).find(function(x){return x.id==='campus'}).cost,32000,'1984 baseline remains unchanged');
}
// Contract preview must expose the real completion forecast, including office efficiency.
{
 const s={year:1994,cash:50000,staff:1,ability:55,companyFinance:{office:{plan:'startup',monthsLeft:0}}};
 const p=OperationsGame.commercialProjectOffers(s).find(function(x){return x.id==='desktop-care'});
 const forecast=OperationsGame.commercialProjectForecast(s,p,.85);
 assert.equal(forecast.forecastPercent,100);
 assert.equal(forecast.onTime,true);
 require('./company.js');
 const preview=OperationsGame.commercialProjectPreview(s,'desktop-care');
 assert(preview.ok);
 assert(!preview.forecastRisk);
 assert.equal(preview.warning,'');
}
{
 const s={year:2023,cash:100000,staff:1,ability:55};
 for(const p of OperationsGame.commercialProjectOffers(s).filter(function(x){return x.risk==='较低'})){
   const forecast=OperationsGame.commercialProjectForecast(s,p,.85);
   assert(forecast.onTime,'普通团队应能按期完成较低风险项目：'+p.id);
 }
}
// One-off contract support is paid now, helps the next working month, never replaces staff.
{
 const s={year:1984,cash:10000,staff:1,ability:45,current:{id:'ledger',name:'门店账目电子化',need:45,months:2,monthsLeft:1,cost:8000,reward:32000,progress:40}};
 const before=JSON.stringify(s),q=OperationsGame.commercialSupportPreview(s,.8);assert(q.ok);assert.equal(q.cost,1600);assert.equal(q.normalProgress,80);assert.equal(q.supportedProgress,92);assert.equal(JSON.stringify(s),before);
 assert(OperationsGame.arrangeCommercialSupport(s,.8).ok);assert.equal(s.cash,8400);assert.equal(s.current.progress,40);assert.equal(OperationsGame.commercialProjectStep(s,s.current,.8),52);
 const paid=JSON.stringify(s);assert(!OperationsGame.arrangeCommercialSupport(s,.8).ok);assert.equal(JSON.stringify(s),paid);const restored=JSON.parse(paid);assert.equal(OperationsGame.commercialProjectStep(restored,restored.current,.8),52);
 restored.staff=0;assert.equal(OperationsGame.commercialProjectStep(restored,restored.current,.8),0);assert.equal(restored.current.supportBoost,12);
 for(const [key,value] of [['staff',0],['cash',1599]]){const blocked=JSON.parse(before);blocked[key]=value;const old=JSON.stringify(blocked);assert(!OperationsGame.arrangeCommercialSupport(blocked,.8).ok);assert.equal(JSON.stringify(blocked),old)}
 const near=JSON.parse(before);near.current.progress=65;assert(!OperationsGame.arrangeCommercialSupport(near,.8).ok);assert.equal(near.cash,10000);near.current.progress=55;assert.equal(OperationsGame.commercialSupportPreview(near,.8).gain,5);
 assert(!OperationsGame.commercialSupportPreview({...s,current:null},1).ok);
}
assert(OperationsGame.commercialProjectPreview({year:1984,staff:1,ability:55,cash:8000},'ledger').ok,'ordinary recruitment opens a first service contract');
assert(!OperationsGame.commercialProjectPreview({year:1984,staff:1,ability:100,cash:500000},'unknown').ok);
// Each product family must expose and settle its own meaningful scope choices.
for(const type of ['hardware','software','game'])for(const choice of ['light','supply','story'])for(const audience of ['business','consumer','professional']){
  const s={year:1984,month:1,months:0,cash:200000,ability:70};
  OperationsGame.ensure(s);
  assert(OperationsGame.startProduct(s,'研发品类验证',type,{audience}).ok);
  Object.assign(s.operations.project,{milestone:'prototype',progress:25,status:'review',prototypeReview:'continue'});
  const before=JSON.stringify(s),q=OperationsGame.milestonePreview(s,choice);
  assert(q.ok);
  assert.equal(JSON.stringify(s),before,'preview cannot commit an effect or charge');
  if(type!=='game')assert(!/剧情|玩法|经营深度/.test(q.option.name+q.option.desc),'hardware/software cannot use game scope copy');
  assert.equal(q.decision.category,{hardware:'硬件产品',software:'软件产品',game:'游戏产品'}[type]);
  const cash=s.cash;
  assert(OperationsGame.resolveMilestone(s,choice).ok);
  const p=s.operations.project;
  assert.equal(s.cash,cash,'scope budget is paid by subsequent development months');
  assert.equal(p.scopeBudgetRemaining,q.scopeCost);
  assert.equal(p.scopeDelayMonths,q.scopeMonths);
  for(const key of Object.keys(q.after))assert.equal(p[key],q.after[key],type+' '+choice+' '+key);
  assert(!OperationsGame.resolveMilestone(s,choice).ok,'cannot collect scope effects twice');
  const restored=JSON.parse(JSON.stringify(s));OperationsGame.ensure(restored);
  assert.equal(restored.operations.project.featureScopeName,q.option.name);
  assert.equal(restored.operations.project.scopeBudgetRemaining,q.scopeCost);
  const monthQuote=OperationsGame.researchMonthlyQuote(restored);
  assert.equal(monthQuote.scope,Math.ceil(q.scopeCost/2));
  if(q.scopeCost){const oldProgress=p.progress;restored.cash=monthQuote.total-1;OperationsGame.settleMonth(restored);assert.equal(restored.operations.project.scopeBudgetRemaining,q.scopeCost);assert.equal(restored.operations.project.progress,oldProgress)}
}
OperationsGame.ensure(state);
ProgressionGame.ensure(state);
const strongConcept=OperationsGame.conceptPreview('software',{route:'balanced',audience:'business',platform:'desktop'}),weakConcept=OperationsGame.conceptPreview('software',{route:'balanced',audience:'consumer',platform:'arcade'}),performanceConcept=OperationsGame.conceptPreview('hardware',{route:'performance',audience:'professional',platform:'desktop'});
assert(strongConcept.score>weakConcept.score);assert.equal(strongConcept.grade,'A');assert.equal(weakConcept.grade,'C');assert(performanceConcept.cost>30000);assert(performanceConcept.effects.tech>0);assert(performanceConcept.effects.defects>0);
const strategyConcept=OperationsGame.conceptPreview('game',{route:'balanced',audience:'consumer',platform:'arcade',theme:'strategy'}),puzzleConcept=OperationsGame.conceptPreview('game',{route:'balanced',audience:'consumer',platform:'arcade',theme:'puzzle'}),proPuzzle=OperationsGame.conceptPreview('game',{route:'balanced',audience:'professional',platform:'arcade',theme:'puzzle'}),proStrategy=OperationsGame.conceptPreview('game',{route:'balanced',audience:'professional',platform:'arcade',theme:'strategy'});
assert(puzzleConcept.score>strategyConcept.score,'大众用户更偏好益智休闲');assert(proPuzzle.score<proStrategy.score,'专业用户不应无条件偏好同一题材');assert.equal(puzzleConcept.themeName,'益智休闲');assert.equal(strongConcept.score,OperationsGame.conceptPreview('software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents'}).score,'默认题材保持旧存档数值');
const themeState={year:1984,month:1,months:0,cash:200000,ability:70};OperationsGame.ensure(themeState);assert(!OperationsGame.productStartPreview(themeState,'题材核验','game',{theme:'finance'}).ok);assert(OperationsGame.startProduct(themeState,'益智新品','game',{theme:'puzzle',audience:'consumer',platform:'arcade'}).ok);assert.equal(themeState.operations.project.themeName,'益智休闲');assert.equal(themeState.operations.project.conceptScore,OperationsGame.conceptPreview('game',{theme:'puzzle',audience:'consumer',platform:'arcade'},1984).score);themeState.operations.project.status='ready';assert.equal(OperationsGame.release(themeState,'quiet').product.theme,'puzzle');
assert.deepEqual(OperationsGame.availablePlatforms(state).map(function(x){return x.id}),['desktop','terminal','arcade']);
assert.equal(OperationsGame.typeName('software',1984),'办公软件');assert.equal(OperationsGame.typeName('software',2023),'生成式 AI 应用');
assert(!OperationsGame.productStartPreview(state,'移动应用方案','software',{route:'balanced',audience:'consumer',platform:'mobile'}).ok);
assert(!OperationsGame.productStartPreview(state,'云服务平台','software',{route:'balanced',audience:'business',platform:'desktop'}).ok);
assert(!OperationsGame.productStartPreview(state,'网络办公软件','software',{route:'balanced',audience:'business',platform:'desktop'}).ok);assert(!OperationsGame.productStartPreview(state,'AI 工作站','hardware',{route:'balanced',audience:'professional',platform:'desktop'}).ok);
// 立项费随年代指数走，2009 年的启动资金要按当年价位给足，否则测的是"现金不够"而不是年代解锁。
const mobileEra={year:2009,month:1,months:300,cash:600000,ability:70};OperationsGame.ensure(mobileEra);assert(OperationsGame.productStartPreview(mobileEra,'移动办公方案','software',{route:'balanced',audience:'business',platform:'mobile'}).ok);
assert(!OperationsGame.productStartPreview(mobileEra,'4G 移动终端','hardware',{route:'balanced',audience:'consumer',platform:'mobile'}).ok);mobileEra.year=2013;assert(OperationsGame.productStartPreview(mobileEra,'4G 移动终端','hardware',{route:'balanced',audience:'consumer',platform:'mobile'}).ok);assert(!OperationsGame.productStartPreview(mobileEra,'5G 移动终端','hardware',{route:'balanced',audience:'consumer',platform:'mobile'}).ok);mobileEra.year=2019;assert(OperationsGame.productStartPreview(mobileEra,'5G 移动终端','hardware',{route:'balanced',audience:'consumer',platform:'mobile'}).ok);
const proposalState={company:'启示科技',year:1984,month:1,months:0,cash:100000,ability:70};OperationsGame.ensure(proposalState);const interview=OperationsGame.proposalResearchPreview(proposalState,'professional','interview'),proposalCash=proposalState.cash;assert(interview.ok);assert.equal(interview.plan.cost,3000);assert.equal(interview.plan.sample,30);assert.equal(interview.delivery,'1984年2月');assert.equal(proposalState.operations.proposalResearch.active,null);assert(OperationsGame.startProposalResearch(proposalState,'professional','interview').ok);assert.equal(proposalState.cash,proposalCash-3000);assert(!OperationsGame.productStartPreview(proposalState,'访谈中的产品','software',{route:'balanced',audience:'professional',platform:'desktop'}).ok);const fixedResult=JSON.stringify(proposalState.operations.proposalResearch.active.result);assert(OperationsGame.settleProposalResearch(proposalState));assert.equal(proposalState.operations.proposalResearch.active,null);assert.equal(proposalState.operations.proposalResearch.results.length,1);assert.equal(JSON.stringify(proposalState.operations.proposalResearch.results[0]),fixedResult.replace('"completed":""','"completed":"1984年1月"'));const recoveredProposal=JSON.parse(JSON.stringify(proposalState));OperationsGame.ensure(recoveredProposal);assert.equal(recoveredProposal.operations.proposalResearch.results[0].seed,proposalState.operations.proposalResearch.results[0].seed);assert(!OperationsGame.startProposalResearch(proposalState,'professional','interview').ok);const freeCash=proposalState.cash;assert(OperationsGame.startProposalResearch(proposalState,'consumer','desk').ok);assert.equal(proposalState.cash,freeCash);assert.equal(proposalState.operations.proposalResearch.results[0].sample,0);
proposalState.year=1985;assert(OperationsGame.proposalResearchPreview(proposalState,'professional','interview').ok,'new technology stage should allow a new interview');assert(OperationsGame.startProposalResearch(proposalState,'professional','interview').ok);assert(OperationsGame.settleProposalResearch(proposalState));assert.equal(proposalState.operations.proposalResearch.results[0].started,'1985年1月');proposalState.year=1986;assert(!OperationsGame.proposalResearchPreview(proposalState,'professional','interview').ok,'same technology stage must not charge for a duplicate report');proposalState.year=1989;assert(OperationsGame.proposalResearchPreview(proposalState,'professional','interview').ok);
const startPreview=OperationsGame.productStartPreview(state,'启示兼容机','hardware',{route:'performance',audience:'professional',platform:'desktop'});
assert(startPreview.ok);assert.equal(startPreview.cost,performanceConcept.cost);assert.equal(startPreview.afterCash,state.cash-performanceConcept.cost);assert(!OperationsGame.productStartPreview(state,'A','hardware').ok);
const noResearchTeam={year:1984,month:1,months:0,cash:100000,ability:70,talent:{employees:[]}};OperationsGame.ensure(noResearchTeam);const noTeamPreview=OperationsGame.productStartPreview(noResearchTeam,'无人研发项目','software',{route:'balanced',audience:'business',platform:'desktop'});assert(!noTeamPreview.ok);assert.equal(noTeamPreview.message,'当前没有可投入研发的员工');assert.equal(noTeamPreview.teamCount,0);
// Mid-development demand choices vary by product and audience, not only their labels.
const shiftCases={
 hardware:{name:'低功耗与易部署',direction:'低功耗易部署',progress:-12,defects:-2,portable:[8,6,-3],trim:[-2,2,-5]},
 software:{name:'优化高频工作流',direction:'高频工作流优先',progress:-12,defects:1,portable:[8,6,1],trim:[-2,2,-4]},
 game:{name:'短局与快速上手',direction:'短局易上手',progress:-10,defects:2,portable:[0,8,-4],trim:[0,-2,-6]}
};
for(const type of Object.keys(shiftCases))for(const [index,audience] of ['business','consumer','professional'].entries())for(const choice of ['portable','hold','trim']){
 const s={year:1984,month:1,months:0,cash:150000,ability:70};OperationsGame.ensure(s);assert(OperationsGame.startProduct(s,'市场取舍验证',type,{audience:audience}).ok);
 const p=s.operations.project;Object.assign(p,{progress:60,marketFit:80,defects:5,status:'review',milestone:'marketShift',milestones:['prototype'],marketShiftSeen:true,marketDirection:'已确定的产品方向'});
 const snapshot=JSON.stringify(s),q=OperationsGame.milestonePreview(s,choice),rule=shiftCases[type];assert(q.ok);assert.equal(JSON.stringify(s),snapshot);assert(OperationsGame.decisionFor(p).signals[audience]);
 assert.equal(q.cost,choice==='portable'?10000:0);assert.equal(q.after.progress,60+(choice==='portable'?rule.progress:choice==='trim'?8:0));assert.equal(q.after.defects,5+(choice==='portable'?rule.defects:choice==='trim'?-2:0));assert.equal(q.after.marketFit,80+(choice==='hold'?0:rule[choice][index]));
 if(choice==='portable')assert.equal(q.option.name,rule.name);if(choice==='hold')assert.equal(q.option.direction,p.marketDirection);
 const cash=s.cash;assert(OperationsGame.resolveMilestone(s,choice).ok);assert.equal(s.cash,cash-q.cost);assert.equal(p.marketFit,q.after.marketFit);assert.equal(p.defects,q.after.defects);assert.equal(p.marketDirection,q.option.direction);assert.equal(p.status,'developing');
 const saved=JSON.parse(JSON.stringify(s));OperationsGame.ensure(saved);assert.equal(saved.operations.project.marketDirection,q.option.direction);const savedBefore=JSON.stringify(saved);assert(!OperationsGame.resolveMilestone(saved,choice).ok);assert.equal(JSON.stringify(saved),savedBefore);
 saved.operations.project.status='ready';const released=OperationsGame.release(saved,'quiet');assert(released.ok);assert.equal(released.product.marketFit,q.after.marketFit);assert.equal(released.product.marketDirection,q.option.direction);
}
// Late research stages have independent product-specific outcomes and survive release.
const lateCases={
 technicalIncident:{
  hardware:{repair:[12000,[-10,8,0,0,4,-5,0]],delay:[6000,[-16,2,0,0,8,-4,0]],accept:[0,[6,0,0,0,-3,4,-5]]},
  software:{repair:[12000,[-8,7,0,0,3,-4,0]],delay:[6000,[-14,2,0,5,6,-3,0]],accept:[0,[6,0,0,0,-2,3,-4]]},
  game:{repair:[12000,[-10,6,0,4,2,-5,0]],delay:[6000,[-14,0,0,7,5,-3,0]],accept:[0,[8,0,0,-3,-2,4,-6]]}
 },
 testing:{
  hardware:{fix:[0,[0,1,0,0,6,-7,0]],polish:[0,[0,0,0,6,3,-3,0]],launch:[0,[0,3,0,0,2,0,0]]},
  software:{fix:[0,[0,0,0,0,5,-6,0]],polish:[0,[0,0,0,8,2,-3,0]],launch:[0,[0,2,0,0,3,0,0]]},
  game:{fix:[0,[0,0,0,0,6,-5,0]],polish:[0,[0,0,4,8,0,-2,0]],launch:[0,[0,0,2,0,3,0,0]]}
 }
};
const lateKeys=['progress','tech','creative','experience','completeness','defects','marketFit'];
for(const [stage,types] of Object.entries(lateCases))for(const [type,plans] of Object.entries(types))for(const [choice,[cost,deltas]] of Object.entries(plans))for(const capped of [false,true]){
 const s={year:1984,month:1,months:0,cash:150000,ability:70};OperationsGame.ensure(s);assert(OperationsGame.startProduct(s,'后期研发验证',type).ok);
 const p=s.operations.project;Object.assign(p,{progress:stage==='testing'?100:80,tech:capped?100:60,creative:capped?100:60,experience:capped?100:60,completeness:capped?100:60,defects:capped?0:10,marketFit:capped?130:80,status:'review',milestone:stage,milestones:['prototype','marketShift'],marketShiftSeen:true,technicalIncidentSeen:true});
 const before=JSON.stringify(s),cash=s.cash,invested=p.invested,q=OperationsGame.milestonePreview(s,choice);assert(q.ok);assert.equal(JSON.stringify(s),before);assert.equal(q.cost,cost);
 lateKeys.forEach((key,i)=>assert.equal(q.after[key],deltas[i]!==0?Math.max(key==='defects'?0:1,Math.min(key==='marketFit'?130:100,q.before[key]+deltas[i])):q.before[key],type+' '+stage+' '+choice+' '+key));
 assert(OperationsGame.resolveMilestone(s,choice).ok);assert.equal(s.cash,cash-cost);assert.equal(p.invested,invested+cost);lateKeys.forEach(key=>assert.equal(p[key],q.after[key]));assert.equal(p.status,stage==='testing'?'ready':'developing');assert.equal(s.operations.products.length,0,'验收不自动发布');assert(s.operations.history[0].text.includes(q.option.name));
 const saved=JSON.parse(JSON.stringify(s));OperationsGame.ensure(saved);const after=JSON.stringify(saved);assert(!OperationsGame.resolveMilestone(saved,choice).ok);assert.equal(JSON.stringify(saved),after);lateKeys.forEach(key=>assert.equal(saved.operations.project[key],q.after[key]));
 if(stage==='testing'){const published=OperationsGame.release(saved,'quiet');assert(published.ok);assert.equal(published.product.defects,q.after.defects);assert.equal(published.product.review.total,q.reviewAfter.total);assert.equal(published.product.score,Math.round(q.reviewAfter.total*2.5));}
 else {assert.equal(saved.operations.project.technicalIncidentChoice,choice);saved.cash=5999;saved.operations.project.status='review';saved.operations.project.milestone=stage;const b=JSON.stringify(saved);assert(!OperationsGame.resolveMilestone(saved,'delay').ok);assert.equal(JSON.stringify(saved),b);assert(OperationsGame.milestonePreview(saved,'accept').ok);}
}
const shiftBlocked={year:1984,month:1,months:0,cash:150000,ability:70};OperationsGame.ensure(shiftBlocked);assert(OperationsGame.startProduct(shiftBlocked,'受限方案','game').ok);Object.assign(shiftBlocked.operations.project,{status:'review',milestone:'marketShift'});shiftBlocked.cash=9999;const shiftBlockedBefore=JSON.stringify(shiftBlocked);assert(!OperationsGame.resolveMilestone(shiftBlocked,'portable').ok);assert.equal(JSON.stringify(shiftBlocked),shiftBlockedBefore);
for(const key of ['constructor','__proto__','missing']){assert(!OperationsGame.resolveMilestone(shiftBlocked,key).ok);assert.equal(JSON.stringify(shiftBlocked),shiftBlockedBefore)}
assert(OperationsGame.milestonePreview(shiftBlocked,'hold').ok);
const shiftState={year:1984,month:1,months:0,cash:150000,ability:70};OperationsGame.ensure(shiftState);assert(OperationsGame.startProduct(shiftState,'便携办公测试','software',{route:'balanced',audience:'business',platform:'desktop'}).ok);Object.assign(shiftState.operations.project,{progress:48,milestones:['prototype'],marketShiftSeen:false,status:'developing'});OperationsGame.settleMonth(shiftState);assert.equal(shiftState.operations.project.milestone,'marketShift');assert.equal(shiftState.operations.project.status,'review');const shiftBefore=JSON.stringify(shiftState.operations.project),shiftCash=shiftState.cash,shiftPreview=OperationsGame.milestonePreview(shiftState,'portable');assert(shiftPreview.ok);assert.equal(shiftPreview.cost,10000);assert.equal(shiftPreview.after.progress,shiftPreview.before.progress-12);assert.equal(shiftPreview.after.marketFit,Math.min(130,shiftPreview.before.marketFit+8));assert.equal(JSON.stringify(shiftState.operations.project),shiftBefore);assert(OperationsGame.resolveMilestone(shiftState,'portable').ok);assert.equal(shiftState.cash,shiftCash-10000);assert.equal(shiftState.operations.project.marketDirection,'高频工作流优先');assert(shiftState.operations.project.milestones.includes('marketShift'));assert.equal(shiftState.operations.project.status,'developing');Object.assign(shiftState.operations.project,{progress:74,defects:7});OperationsGame.settleMonth(shiftState);assert.equal(shiftState.operations.project.milestone,'technicalIncident');const incidentBefore=JSON.stringify(shiftState.operations.project),incidentCash=shiftState.cash,incidentPreview=OperationsGame.milestonePreview(shiftState,'repair');assert(incidentPreview.ok);assert.equal(incidentPreview.cost,12000);assert.equal(incidentPreview.after.progress,incidentPreview.before.progress-8);assert.equal(incidentPreview.after.defects,incidentPreview.before.defects-4);assert.equal(JSON.stringify(shiftState.operations.project),incidentBefore);assert(OperationsGame.resolveMilestone(shiftState,'repair').ok);assert.equal(shiftState.cash,incidentCash-12000);assert.equal(shiftState.operations.project.technicalIncidentChoice,'repair');assert(shiftState.operations.project.milestones.includes('technicalIncident'));shiftState.operations.project.progress=100;OperationsGame.settleMonth(shiftState);assert.equal(shiftState.operations.project.milestone,'testing');
const baseResearch={year:1984,month:1,months:0,cash:200000,ability:70},leasedResearch={year:1984,month:1,months:0,cash:200000,ability:70,estate:{leases:[{type:'rnd',arrears:0}]}};
OperationsGame.ensure(baseResearch);OperationsGame.ensure(leasedResearch);assert(OperationsGame.startProduct(baseResearch,'基础方案','software').ok);assert(OperationsGame.startProduct(leasedResearch,'租赁方案','software').ok);OperationsGame.settleMonth(baseResearch);OperationsGame.settleMonth(leasedResearch);assert(leasedResearch.operations.project.progress>baseResearch.operations.project.progress);
const ownedResearch={year:1984,month:1,months:0,cash:200000,ability:70};EstateGame.ensure(ownedResearch);const researchLot=EstateGame.find(ownedResearch,'A-03');Object.assign(researchLot,{use:'rnd',style:'glass',floors:1,floorUses:['rnd'],condition:100});OperationsGame.ensure(ownedResearch);assert(OperationsGame.startProduct(ownedResearch,'自有研发楼方案','software').ok);OperationsGame.settleMonth(ownedResearch);assert(ownedResearch.operations.project.progress>baseResearch.operations.project.progress);
global.CompanyGame={acquisitionBonus:function(s,key){return s.integrationBonus&&s.integrationBonus[key]||0},budgetImpact:function(){return {research:0,production:0}}};const plainResearch={year:1984,month:1,months:0,cash:200000,ability:70},integratedResearch={year:1984,month:1,months:0,cash:200000,ability:70,integrationBonus:{research:.08}};OperationsGame.ensure(plainResearch);OperationsGame.ensure(integratedResearch);assert(OperationsGame.startProduct(plainResearch,'普通研发方案','software').ok);assert(OperationsGame.startProduct(integratedResearch,'并购研发方案','software').ok);OperationsGame.settleMonth(plainResearch);OperationsGame.settleMonth(integratedResearch);assert(integratedResearch.operations.project.progress>plainResearch.operations.project.progress);
const teamState={year:1984,month:1,months:0,cash:300000,ability:70};TalentGame.ensure(teamState);['研发部','研发部','研发部','销售部','供应链','管理部'].forEach(function(dept){assert(TalentGame.hireOrdinary(teamState,dept).ok)});OperationsGame.ensure(teamState);assert(OperationsGame.startProduct(teamState,'团队协作方案','software').ok);const initialTeam=OperationsGame.projectTeam(teamState),flexible=initialTeam.rows.find(function(x){return x.active&&!x.leader});assert.equal(initialTeam.activeCount,5);assert.equal(initialTeam.rows.find(function(x){return x.leader}).allocation,100);assert(!OperationsGame.setProjectAllocation(teamState,initialTeam.leader,50).ok);assert(OperationsGame.setProjectAllocation(teamState,flexible.employee.id,0).ok);const bench=OperationsGame.projectTeam(teamState).rows.find(function(x){return !x.active});assert(OperationsGame.setProjectAllocation(teamState,bench.employee.id,100).ok);assert.equal(OperationsGame.projectTeam(teamState).activeCount,5);const teamProgress=teamState.operations.project.progress;OperationsGame.settleMonth(teamState);assert(teamState.operations.project.progress>teamProgress);assert(teamState.operations.project.lastTeamEffect);const recoveredTeam=JSON.parse(JSON.stringify(teamState));OperationsGame.ensure(recoveredTeam);assert.equal(OperationsGame.projectTeam(recoveredTeam).activeCount,5);
const stalledProject=JSON.parse(JSON.stringify(teamState)),assigned=OperationsGame.projectTeam(stalledProject).active,assignedMorale=assigned.map(function(e){return e.morale});stalledProject.cash=0;assert(OperationsGame.cancelProject(stalledProject).ok);assert.equal(stalledProject.cash,0);assert.equal(stalledProject.operations.project,null);assert(stalledProject.operations.history[0].text.includes('终止自研项目'));assigned.forEach(function(e,i){assert.equal(e.morale,Math.max(0,assignedMorale[i]-4))});assert(!OperationsGame.cancelProject(stalledProject).ok);stalledProject.cash=100000;assert(OperationsGame.startProduct(stalledProject,'重新立项方案','software').ok);
const matchedResearch={year:1984,month:1,months:0,cash:200000,ability:70};TalentGame.ensure(matchedResearch);assert(TalentGame.hire(matchedResearch,'C04').ok);
const plainTeamResearch=JSON.parse(JSON.stringify(matchedResearch)),wrongProductResearch=JSON.parse(JSON.stringify(matchedResearch));delete plainTeamResearch.talent.employees[0].talent;
[matchedResearch,plainTeamResearch,wrongProductResearch].forEach(function(s){OperationsGame.ensure(s)});
assert(OperationsGame.startProduct(matchedResearch,'中文办公方案','software',{platform:'desktop'}).ok);
assert(OperationsGame.startProduct(plainTeamResearch,'普通办公方案','software',{platform:'desktop'}).ok);
assert(OperationsGame.startProduct(wrongProductResearch,'桌面硬件方案','hardware',{platform:'desktop'}).ok);
assert.equal(OperationsGame.projectTeam(matchedResearch).rows[0].specialtyMatch,true);
assert.equal(OperationsGame.projectTeam(matchedResearch).factor,.55);
const savedSpecialistResearch=JSON.parse(JSON.stringify(matchedResearch));TalentGame.ensure(savedSpecialistResearch);OperationsGame.ensure(savedSpecialistResearch);assert.equal(OperationsGame.projectTeam(savedSpecialistResearch).factor,.55,'specialist effect survives save restoration');
assert.equal(OperationsGame.projectTeam(plainTeamResearch).factor,.5);
assert.equal(OperationsGame.projectTeam(wrongProductResearch).rows[0].specialtyMatch,false);
OperationsGame.settleMonth(matchedResearch);OperationsGame.settleMonth(plainTeamResearch);
assert(matchedResearch.operations.project.progress>plainTeamResearch.operations.project.progress,'specialty must improve actual monthly R&D progress');
const aiResearch={year:2024,month:1,months:480,cash:1200000,ability:70};TalentGame.ensure(aiResearch);assert(TalentGame.hire(aiResearch,'C01').ok);OperationsGame.ensure(aiResearch);
assert(OperationsGame.startProduct(aiResearch,'智能终端方案','hardware',{platform:'desktop',archetypeId:'aipc'}).ok);
assert.equal(OperationsGame.projectTeam(aiResearch).rows[0].specialtyMatch,true);
assert(OperationsGame.quote(state,'chip','chuangke').price>OperationsGame.materials.chip.suppliers[0].price);
assert(ProgressionGame.resolveEvent(state,'stock').ok);
assert.equal(OperationsGame.quote(state,'chip','chuangke').price,OperationsGame.materials.chip.suppliers[0].price);
state.year=1996;assert(ReportGame.buyLicense(state,'import').ok);
assert.equal(OperationsGame.quote(state,'chip','chuangke').price,Math.ceil(OperationsGame.materials.chip.suppliers[0].price*.88));
state.market={jointPurchaseMonths:2};assert.equal(OperationsGame.quote(state,'chip','chuangke').price,Math.ceil(OperationsGame.materials.chip.suppliers[0].price*.88*.95));state.market.jointPurchaseMonths=0;
const plainSupply={year:1984,month:1,months:0,cash:200000,ability:70},integratedSupply={year:1984,month:1,months:0,cash:200000,ability:70,integrationBonus:{supply:.05}};ProgressionGame.ensure(plainSupply);OperationsGame.ensure(plainSupply);ProgressionGame.ensure(integratedSupply);OperationsGame.ensure(integratedSupply);assert(OperationsGame.quote(integratedSupply,'chip','chuangke').price<OperationsGame.quote(plainSupply,'chip','chuangke').price);delete global.CompanyGame;
const costState={year:1984,month:1,months:0,cash:200000,ability:70};ProgressionGame.ensure(costState);OperationsGame.ensure(costState);TalentGame.ensure(costState);const costBefore=OperationsGame.quote(costState,'chip','chuangke');assert(TalentGame.hire(costState,'C03').ok);const costQuote=OperationsGame.quote(costState,'chip','chuangke');assert.equal(costQuote.talentDiscount,.97);assert.equal(costQuote.price,Math.ceil(costQuote.basePrice*costBefore.multiplier*.97));const costCash=costState.cash;assert(OperationsGame.order(costState,'chip','chuangke',20).ok);assert.equal(costState.operations.orders[0].total,costQuote.price*20);assert.equal(costCash-costState.cash,Math.ceil(costQuote.price*20*.4));costState.talent.employees=[];assert.equal(OperationsGame.quote(costState,'chip','chuangke').price,costBefore.price);
const supplierState={year:1984,month:1,months:0,cash:100000,ability:70};ProgressionGame.ensure(supplierState);OperationsGame.ensure(supplierState);const supplierBaseline=OperationsGame.quote(supplierState,'chip','chuangke'),supplierPreview=OperationsGame.supplierPolicyPreview(supplierState,'chuangke','increase'),supplierCash=supplierState.cash;assert.equal(OperationsGame.supplierDirectory(supplierState).length,6);assert.equal(supplierPreview.nextShare,70);assert.equal(supplierPreview.afterCash,supplierCash-5000);assert.equal(supplierState.operations.supplierPolicies.chuangke,undefined);assert(OperationsGame.applySupplierPolicy(supplierState,'chuangke','increase').ok);assert.equal(supplierState.cash,supplierCash-5000);assert.equal(supplierState.operations.supplierPolicyHistory.length,1);assert(OperationsGame.quote(supplierState,'chip','chuangke').price<supplierBaseline.price);assert.equal(OperationsGame.quote(supplierState,'chip','chuangke').reliability,93);assert(!OperationsGame.applySupplierPolicy(supplierState,'chuangke','diversify').ok);const recoveredSupplier=JSON.parse(JSON.stringify(supplierState));OperationsGame.ensure(recoveredSupplier);assert.equal(recoveredSupplier.operations.supplierPolicies.chuangke.name,'增加采购份额');supplierState.months=3;assert.equal(OperationsGame.quote(supplierState,'chip','chuangke').price,supplierBaseline.price);
assert(OperationsGame.order(state,'chip','chuangke',20).ok);
assert(OperationsGame.order(state,'display','huaxing',20).ok);
OperationsGame.settleMonth(state);
assert.equal(state.operations.inventory.chip,20);
const cashBeforeOrder=state.cash;assert(OperationsGame.order(state,'media','xinda',20).ok);const exceptionOrder=state.operations.orders[0];assert.equal(state.cash,cashBeforeOrder-Math.ceil(exceptionOrder.total*.4));exceptionOrder.riskRoll=99;OperationsGame.settleMonth(state);OperationsGame.settleMonth(state);assert.equal(exceptionOrder.status,'exception');const expeditePreview=OperationsGame.orderExceptionPreview(state,exceptionOrder.id,'expedite');assert(expeditePreview.ok);assert.equal(expeditePreview.delivery,1);assert.equal(expeditePreview.afterCash,expeditePreview.beforeCash-expeditePreview.cost);assert.equal(exceptionOrder.status,'exception');const switchPreview=OperationsGame.orderExceptionPreview(state,exceptionOrder.id,'switch');assert.notEqual(switchPreview.supplierAfter,switchPreview.supplierBefore);assert(OperationsGame.resolveOrderException(state,exceptionOrder.id,'expedite').ok);OperationsGame.settleMonth(state);assert.equal(state.operations.inventory.media,20);assert.equal(state.operations.receipts[0].hadException,true);
assert(OperationsGame.order(state,'media','changcheng',10).ok);const unpaidOrder=state.operations.orders[0];unpaidOrder.riskRoll=0;unpaidOrder.monthsLeft=1;state.cash=0;OperationsGame.settleMonth(state);assert.equal(unpaidOrder.status,'payment_due');state.cash=unpaidOrder.balance;const payPreview=OperationsGame.payablePreview(state,unpaidOrder.id,'pay'),deferPreview=OperationsGame.payablePreview(state,unpaidOrder.id,'defer');assert(payPreview.ok&&payPreview.immediate);assert.equal(payPreview.inventoryAfter,payPreview.inventoryBefore+unpaidOrder.qty);assert.equal(deferPreview.balanceAfter,deferPreview.balanceBefore+Math.ceil(deferPreview.balanceBefore*.03));assert.equal(unpaidOrder.status,'payment_due');assert(OperationsGame.payOrderBalance(state,unpaidOrder.id).ok);assert.equal(state.operations.inventory.media,30);
state.cash=500000;assert(OperationsGame.order(state,'media','changcheng',10).ok);const prepaidOrder=state.operations.orders[0],prepaidBalance=prepaidOrder.balance,prepayPreview=OperationsGame.payablePreview(state,prepaidOrder.id,'pay');assert(prepayPreview.ok&&!prepayPreview.immediate);assert.equal(prepayPreview.inventoryAfter,prepayPreview.inventoryBefore);assert(OperationsGame.prepayOrderBalance(state,prepaidOrder.id).ok);assert.equal(prepaidOrder.balance,0);assert.equal(prepaidOrder.paid,prepaidOrder.total);assert(prepaidBalance>0);prepaidOrder.riskRoll=0;OperationsGame.settleMonth(state);assert.equal(state.operations.inventory.media,40);
TalentGame.ensure(state);['C01','C02','C03','C04','C05'].forEach(function(id){assert(TalentGame.hire(state,id).ok)});// 1996 年的研发月费与立项费都挂年代指数，启动资金要按当年价位给足。
const startCash=1200000;state.cash=startCash;
assert(OperationsGame.startProduct(state,'启示兼容机','hardware',{route:'performance',audience:'professional',platform:'desktop'}).ok);// 立项费随年代指数走，1996 年开工要按 1996 年的报价扣款（performanceConcept 取的是 1984 基准）。
const performance1996=OperationsGame.conceptPreview('hardware',{route:'performance',audience:'professional',platform:'desktop'},1996);assert.equal(state.cash,startCash-performance1996.cost);assert.equal(state.operations.project.conceptGrade,performanceConcept.grade);assert.equal(state.operations.project.marketFit,performanceConcept.marketFit);assert.equal(state.operations.project.typeName,'多媒体电脑');assert.equal(state.operations.project.startedYear,1996);
for(let i=0;i<2;i++)OperationsGame.settleMonth(state);
assert.equal(state.operations.project.milestone,'prototype');
const prototypeGate=OperationsGame.prototypeGatePreview(state,'accelerate'),stoppedPrototype=JSON.parse(JSON.stringify(state)),acceleratedPrototype=JSON.parse(JSON.stringify(state));assert(prototypeGate.ok);assert(prototypeGate.readiness>=55);assert.equal(prototypeGate.afterCash,state.cash-30000);TalentGame.ensure(stoppedPrototype);const stoppedMorale=OperationsGame.projectTeam(stoppedPrototype).active[0].morale;assert(OperationsGame.resolvePrototypeGate(stoppedPrototype,'stop').ok);assert.equal(stoppedPrototype.operations.project,null);assert.equal(OperationsGame.projectTeam(stoppedPrototype).activeCount,0);assert(stoppedPrototype.talent.employees.some(function(e){return e.morale===stoppedMorale-4}));const acceleratedProgress=acceleratedPrototype.operations.project.progress;assert(OperationsGame.resolvePrototypeGate(acceleratedPrototype,'accelerate').ok);assert.equal(acceleratedPrototype.operations.project.progress,acceleratedProgress+15);assert.equal(acceleratedPrototype.operations.project.prototypeReview,'accelerate');assert(!OperationsGame.resolvePrototypeGate(acceleratedPrototype,'continue').ok);assert(OperationsGame.resolvePrototypeGate(state,'continue').ok);assert.equal(state.operations.project.prototypeReview,'continue');
const prototypePreview=OperationsGame.milestonePreview(state,'supply'),scopeCash=state.cash,scopeProgress=state.operations.project.progress;assert(prototypePreview.ok);assert.equal(prototypePreview.scopeCost,12000);assert.equal(prototypePreview.scopeMonths,1);assert.equal(prototypePreview.after.marketFit,Math.min(130,prototypePreview.before.marketFit+5));assert.equal(prototypePreview.nextStatus,'继续开发制作');assert.equal(state.cash,scopeCash);
assert(OperationsGame.resolveMilestone(state,'supply').ok);assert.equal(state.cash,scopeCash);assert.equal(state.operations.project.featureScopeName,'稳定性强化');assert.equal(state.operations.project.scopeBudgetRemaining,12000);assert(!OperationsGame.resolveMilestone(state,'supply').ok);const recoveredScope=JSON.parse(JSON.stringify(state));OperationsGame.ensure(recoveredScope);assert.equal(recoveredScope.operations.project.scopeBudgetRemaining,12000);const monthly96=Math.round(10000*ProgressionGame.priceIndex(1996)/10)*10;const blockedScope=JSON.parse(JSON.stringify(state));blockedScope.cash=15000;const blockedProgress=blockedScope.operations.project.progress,blockedNotice=OperationsGame.settleMonth(blockedScope);assert.equal(blockedScope.cash,15000);assert.equal(blockedScope.operations.project.progress,blockedProgress);assert.equal(blockedScope.operations.project.scopeBudgetRemaining,12000);assert(blockedNotice.some(function(x){return x.includes((monthly96+6000).toLocaleString())}));
assert.equal(OperationsGame.researchMonthlyQuote(state).total,monthly96+6000);OperationsGame.settleMonth(state);assert.equal(state.operations.project.progress,scopeProgress);assert.equal(state.operations.project.scopeBudgetRemaining,6000);OperationsGame.settleMonth(state);assert.equal(state.operations.project.scopeBudgetRemaining,0);assert.equal(state.operations.project.milestone,'marketShift');assert(OperationsGame.resolveMilestone(state,'hold').ok);OperationsGame.settleMonth(state);
assert.equal(state.operations.project.milestone,'technicalIncident');assert(OperationsGame.resolveMilestone(state,'repair').ok);while(state.operations.project.milestone!=='testing')OperationsGame.settleMonth(state);
const acceptancePreview=OperationsGame.milestonePreview(state,'fix');assert(acceptancePreview.ok);assert(acceptancePreview.after.defects<=acceptancePreview.before.defects);assert.equal(acceptancePreview.nextStatus,'进入发布评审');
assert(OperationsGame.resolveMilestone(state,'fix').ok);
assert.equal(state.operations.project.status,'ready');
const reviewBefore=OperationsGame.reviewScore(state.operations.project).total;
const testPreview=OperationsGame.testPreview(state);assert(testPreview.ok);assert.equal(testPreview.nextTest,1);assert.equal(testPreview.afterCash,state.cash-6000);assert(testPreview.defectsAfter<=testPreview.defectsBefore);
assert(OperationsGame.addTest(state).ok);
assert(OperationsGame.reviewScore(state.operations.project).total>=reviewBefore);
state.market.awareness=10;const launchCash=state.cash,launch=OperationsGame.releasePreview(state,'expo');assert(launch.ok);assert.equal(launch.afterCash,launchCash-30000);assert(OperationsGame.release(state,'expo').ok);
const product=state.operations.products[0];
assert.equal(product.typeName,'多媒体电脑');assert.equal(product.startedYear,1996);assert.equal(product.releasedYear,1996);
const releaseResult=OperationsGame.releaseResults(state)[0];assert.equal(releaseResult.productId,product.id);assert.equal(releaseResult.cashBefore,launchCash);assert.equal(releaseResult.cashAfter,launchCash-30000);assert.equal(releaseResult.awarenessBefore,10);assert.equal(releaseResult.awarenessAfter,16);assert.equal(releaseResult.inventory,0);const recoveredRelease=JSON.parse(JSON.stringify(state));OperationsGame.ensure(recoveredRelease);assert.equal(OperationsGame.releaseResults(recoveredRelease)[0].plan,'行业发布');
assert(product.review.total>=reviewBefore);
assert.equal(product.launchPlan,'行业发布');assert.equal(product.launchDemand,112);assert.equal(product.launchDemandMonths,4);assert.equal(product.conceptDemand,performanceConcept.demandMultiplier);assert.equal(product.featureScopeName,'稳定性强化');assert.equal(product.technicalIncidentChoice,'repair');assert.equal(product.marketDirection,'性能领先 × 专业用户');assert.equal(product.scopeBudget,12000);assert.equal(product.price,Math.round(performanceConcept.price*ProgressionGame.priceIndex(1996)/10)*10,'自研售价随年代指数上移');assert.equal(product.marketFit,launch.nextFit);assert.equal(state.market.awareness,16);assert.equal(state.cash,launchCash-30000);
assert(OperationsGame.queueProduction(state,product.id,20).ok);
OperationsGame.settleMonth(state);
assert.equal(product.inventory,20);
assert.equal(state.operations.inventory.chip,0);
state.operations.inventory.chip=10;state.operations.inventory.display=10;product.defects=8;assert(OperationsGame.queueProduction(state,product.id,10).ok);state.operations.batch.qualityRoll=0;OperationsGame.settleMonth(state);assert.equal(product.inventory,20);assert.equal(state.operations.qualityIncident.affected,2);const cashBeforeRework=state.cash;assert(OperationsGame.contactQualityCustomers(state).ok);const releaseRisk=OperationsGame.qualityResolutionPreview(state,'release');assert.equal(releaseRisk.after.score,releaseRisk.before.score-4);assert.equal(releaseRisk.after.defects,releaseRisk.before.defects+2);assert.equal(product.score,releaseRisk.before.score);const reworkPreview=OperationsGame.qualityResolutionPreview(state,'rework');assert(reworkPreview.ok);assert.equal(reworkPreview.after.inventory,reworkPreview.before.inventory+10);assert.equal(reworkPreview.after.defects,reworkPreview.before.defects-1);assert.equal(reworkPreview.after.cash,reworkPreview.before.cash-reworkPreview.cost);assert(OperationsGame.resolveQualityIncident(state,'rework').ok);assert.equal(product.inventory,30);assert(state.cash<cashBeforeRework);assert.equal(state.operations.productionHistory[0].result,'返工复检');
// 代工单价随产品售价走，1996 年的售价已按年代指数上移，测试现金要跟上。
state.cash=60000000;const odmInventory=product.inventory,odmCash=state.cash,odmQuote=OperationsGame.odmQuote(state,product.id,1000);assert(odmQuote.ok);assert.equal(odmQuote.unit,Math.ceil(odmQuote.ownUnit*1.15));assert(OperationsGame.orderOdm(state,product.id,1000).ok);assert.equal(state.cash,odmCash-odmQuote.total);assert.equal(state.operations.capacity,300);assert(!OperationsGame.odmQuote(state,product.id,10000).ok);
assert(OperationsGame.expandLine(state).ok);OperationsGame.settleMonth(state);assert.equal(state.operations.capacity,300);assert.equal(state.operations.odmOrders[0].monthsLeft,1);OperationsGame.settleMonth(state);assert.equal(state.operations.capacity,600);assert.equal(state.operations.lines,2);assert.equal(product.inventory,odmInventory+1000);assert.equal(state.operations.odmOrders.length,0);assert.equal(state.operations.productionHistory[0].result,'ODM 到货');
product.status='retired';assert(!OperationsGame.queueProduction(state,product.id,10).ok);
const focusState={year:1984,month:1,months:0,cash:100000,ability:70,market:{agencies:[{id:'demo',name:'示例产品',price:100,inventory:10}],awareness:12,monthlyRevenue:0},talent:{employees:[{name:'员工甲',morale:70},{name:'员工乙',morale:80}]}};OperationsGame.ensure(focusState);ProgressionGame.ensure(focusState);assert.equal(OperationsGame.monthlyFocusPreview(focusState,'pricing').cost,0);assert.equal(OperationsGame.monthlyFocusPreview(focusState,'supply').cost,110);assert(OperationsGame.chooseMonthlyFocus(focusState,'pricing').ok);assert.equal(focusState.market.agencies[0].price,110);assert(!OperationsGame.chooseMonthlyFocus(focusState,'supply').ok);assert(OperationsGame.completeMonthlyFocus(focusState));assert.equal(focusState.operations.monthlyFocusResult.name,'统一调价 +10%');focusState.month=2;const moraleCash=focusState.cash;assert(OperationsGame.chooseMonthlyFocus(focusState,'morale').ok);assert.equal(focusState.cash,moraleCash-40);assert.deepEqual(focusState.talent.employees.map(function(e){return e.morale}),[76,86]);OperationsGame.completeMonthlyFocus(focusState);focusState.month=3;assert(OperationsGame.chooseMonthlyFocus(focusState,'supply').ok);assert.equal(focusState.operations.supplyLockMonths,3);OperationsGame.settleMonth(focusState);OperationsGame.settleMonth(focusState);OperationsGame.settleMonth(focusState);assert.equal(focusState.operations.supplyLockMonths,0);
const auditState={company:'启示科技',year:1984,month:3,months:2,cash:88000,market:{orders:[{qty:10,status:'open'}]}};OperationsGame.ensure(auditState);auditState.operations.inventory.chip=12;auditState.operations.products.push({id:'own-1',name:'启示终端',type:'hardware',status:'active',inventory:8,score:70});OperationsGame.ensure(auditState);const auditBefore=JSON.stringify(auditState),audit=OperationsGame.inventoryAuditPreview(auditState,{'m-chip':9,'p-own-1':10});assert(audit.ok);assert.equal(audit.adjustment,-1);assert.equal(audit.sellableBefore,8);assert.equal(audit.sellableAfter,10);assert.equal(audit.coverageAfter,100);assert.equal(JSON.stringify(auditState),auditBefore);assert(!OperationsGame.inventoryAuditPreview(auditState,{'m-chip':-1}).ok);const auditCash=auditState.cash;assert(OperationsGame.confirmInventoryAudit(auditState,{'m-chip':9,'p-own-1':10}).ok);assert.equal(auditState.operations.inventory.chip,9);assert.equal(auditState.operations.products[0].inventory,10);assert.equal(auditState.cash,auditCash);assert.equal(auditState.operations.inventoryAuditHistory.length,1);assert(!OperationsGame.confirmInventoryAudit(auditState,{'m-chip':8}).ok);const recoveredAudit=JSON.parse(JSON.stringify(auditState));OperationsGame.ensure(recoveredAudit);assert.equal(recoveredAudit.operations.inventoryAuditHistory[0].id,'PD-198403');
const fullMorale={year:1984,month:1,months:0,cash:100000,talent:{employees:[{name:'满值员工',morale:100},{name:'补贴员工',morale:100}]}};OperationsGame.ensure(fullMorale);
for(const id of ['invalid','constructor','__proto__']){const before=JSON.stringify(fullMorale);assert.equal(OperationsGame.monthlyFocusPreview(fullMorale,id),null);assert(!OperationsGame.chooseMonthlyFocus(fullMorale,id).ok);assert.equal(JSON.stringify(fullMorale),before)}
assert(OperationsGame.monthlyFocusPreview(fullMorale,'morale').blocked);const moraleSnapshot=JSON.stringify(fullMorale);assert(!OperationsGame.chooseMonthlyFocus(fullMorale,'morale').ok);assert.equal(JSON.stringify(fullMorale),moraleSnapshot);
fullMorale.talent.employees[1].morale=98;const moralePreview=OperationsGame.monthlyFocusPreview(fullMorale,'morale');assert.equal(moralePreview.cost,40);assert.match(moralePreview.desc,/每人 20 元/);assert.equal(moralePreview.changes[1].after,100);assert(OperationsGame.chooseMonthlyFocus(fullMorale,'morale').ok);assert.equal(fullMorale.cash,99960);assert.deepEqual(fullMorale.talent.employees.map(e=>e.morale),[100,100]);assert.equal(fullMorale.operations.monthlyFocus.effect,moralePreview.effect);assert.match(moralePreview.effect,/1 人/);
const moraleRestored=JSON.parse(JSON.stringify(fullMorale));assert(!OperationsGame.chooseMonthlyFocus(moraleRestored,'morale').ok);OperationsGame.completeMonthlyFocus(moraleRestored);assert.equal(moraleRestored.operations.monthlyFocusResult.effect,moralePreview.effect);assert.equal(moraleRestored.operations.monthlyFocusResult.before.morale,99);assert.equal(moraleRestored.operations.monthlyFocusResult.after.morale,100);
const duplicateLock={year:1984,month:1,months:0,cash:100000};OperationsGame.ensure(duplicateLock);ProgressionGame.ensure(duplicateLock);duplicateLock.operations.supplyLockMonths=3;duplicateLock.operations.supplyLockMultiplier=1;const lockBefore=JSON.stringify(duplicateLock);assert(OperationsGame.monthlyFocusPreview(duplicateLock,'supply').blocked);assert(!OperationsGame.chooseMonthlyFocus(duplicateLock,'supply').ok);assert.equal(JSON.stringify(duplicateLock),lockBefore);
const discountState={year:1984,month:1,months:0,cash:100000,market:{agencies:[{id:'discount',name:'试销终端',cost:80,price:160,inventory:10}],orders:[{id:'SO-old',unitPrice:160,status:'open'}]}};OperationsGame.ensure(discountState);assert(OperationsGame.chooseMonthlyFocus(discountState,'discount').ok);assert.equal(discountState.market.agencies[0].price,150);assert.equal(discountState.market.orders[0].unitPrice,160,'既有订单价格不可追溯改写');assert(!OperationsGame.chooseMonthlyFocus(discountState,'discount').ok);OperationsGame.completeMonthlyFocus(discountState);discountState.month=2;discountState.market.agencies[0].price=80;assert(OperationsGame.monthlyFocusPreview(discountState,'discount').blocked,'已到成本下限不得继续降价');
const outreachState={year:1984,month:1,months:0,cash:1000,market:{agencies:[],relations:98,satisfaction:100}};OperationsGame.ensure(outreachState);const outreachCost=OperationsGame.monthlyFocusPreview(outreachState,'outreach').cost;assert.equal(outreachCost,180);assert(OperationsGame.chooseMonthlyFocus(outreachState,'outreach').ok);assert.equal(outreachState.cash,1000-outreachCost);assert.equal(outreachState.market.relations,100);assert.equal(outreachState.market.satisfaction,100);OperationsGame.completeMonthlyFocus(outreachState);outreachState.month=2;assert(OperationsGame.monthlyFocusPreview(outreachState,'outreach').blocked,'两项指标满值后不得收费');
const researchState={year:1984,month:1,months:0,cash:100000,talent:{employees:[]}};OperationsGame.ensure(researchState);researchState.operations.project={id:'RD-test',name:'测试项目',type:'hardware',platform:'desktop',status:'developing',tech:80,defects:5,invested:10000,teamAllocation:{}};assert(OperationsGame.monthlyFocusPreview(researchState,'research').blocked,'没有研发团队时不可购买研发策略');researchState.talent.employees.push({id:'E1',name:'研发员',dept:'研发部',ability:75,morale:80});const researchCost=OperationsGame.monthlyFocusPreview(researchState,'research').cost;assert.equal(researchCost,2500);assert(OperationsGame.chooseMonthlyFocus(researchState,'research').ok);assert.equal(researchState.cash,100000-researchCost);assert.equal(researchState.operations.project.tech,83);assert.equal(researchState.operations.project.defects,3);assert.equal(researchState.operations.project.invested,12500);assert(!OperationsGame.chooseMonthlyFocus(researchState,'research').ok);OperationsGame.completeMonthlyFocus(researchState);assert.equal(researchState.operations.monthlyFocusResult.before.projectTech,80);assert.equal(researchState.operations.monthlyFocusResult.after.projectTech,83);
// 商业项目风险必须真的发生：概率随风险档与能力余量变化，且逾期要赔违约金。
{
  const offers=OperationsGame.commercialProjectOffers({year:1999,months:0,cash:1e9,rep:20});
  assert(offers.length>0&&offers.every(x=>typeof x.risk==='string'),'offer 必须带风险档');
  const low=offers.find(x=>x.risk==='较低'),high=offers.find(x=>x.risk==='较高'),mid=offers.find(x=>x.risk==='中等');
  const base={year:1999,month:1,months:0,cash:1e9,rep:20,staff:3,market:{relations:50},operations:{}};
  const chances={};
  for(const [label,p] of [['low',low],['mid',mid],['high',high]]){
    const s=JSON.parse(JSON.stringify(base));s.ability=p.need;OperationsGame.ensure(s);
    chances[label]=OperationsGame.commercialIncidentPreview(s,p).chance;
  }
  assert(chances.low<chances.mid&&chances.mid<chances.high,'风险档必须真的改变事故概率：'+JSON.stringify(chances));
  assert(chances.low>0&&chances.high<=.2,'事故概率要落在可理解的区间：'+JSON.stringify(chances));
  const strong=JSON.parse(JSON.stringify(base));strong.ability=high.need+40;OperationsGame.ensure(strong);
  assert(OperationsGame.commercialIncidentPreview(strong,high).chance<chances.high,'能力高于门槛必须降低事故概率');
  // 事故不可预读：同存档同月结果固定（不能靠读档重刷），但不同月份不能形成等差查表。
  const probe=JSON.parse(JSON.stringify(base));probe.ability=high.need;OperationsGame.ensure(probe);
  const seen=[];
  for(let m=1;m<=240;m++){
    probe.months=m;
    const fresh=JSON.parse(JSON.stringify(probe));
    seen.push(OperationsGame.settleCommercialIncident(fresh,Object.assign({},high,{incidents:[]}))?'1':'0');
  }
  assert(seen.includes('1')&&seen.includes('0'),'240 个月里既要出事也要有平安月');
  assert(!/^(1+|0+)$/.test(seen.join('')),'事故不能永远命中或永远不中');
  const runs=seen.join('').split('0').filter(Boolean).map(x=>x.length);
  assert(Math.max.apply(null,runs)<12,'事故不能连成一大段（说明可以按月份查表规避）');
  // 逾期代价：违约金 = 20% 启动资金 + 客户关系 -8 + 声望 -2。
  const overdue=JSON.parse(JSON.stringify(base));overdue.ability=high.need;
  OperationsGame.ensure(overdue);
  const penalty=OperationsGame.commercialOverduePenalty(overdue,Object.assign({},high,{cost:100000}));
  assert.equal(penalty.penalty,20000);assert.equal(penalty.relations,-8);assert.equal(penalty.rep,-2);
  // 逾期结算必须真的扣钱并写历史。
  overdue.current=Object.assign({},high,{progress:10,monthsLeft:1,cost:100000,reward:400000,incidents:[]});
  overdue.history=[];overdue.cash=500000;
  const before=overdue.cash;
  const settled=OperationsGame.settleCommercialProject(overdue);
  assert.equal(overdue.current,null,'到期未完成必须中止项目');
  assert.equal(overdue.cash,before-20000,'逾期必须赔付违约金');
  assert.equal(overdue.market.relations,42,'逾期必须损失客户关系');
  assert.equal(overdue.rep,18,'逾期必须损失声望');
  assert.equal(overdue.history[0].ok,false);assert.equal(overdue.history[0].penalty,20000);
}
// #25 研发挂起惩罚错位：连续停滞达阈值自动烂尾（已投入沉没 + 团队士气 -2），释放唯一研发槽。
const suspendState={year:1984,month:1,months:0,cash:500000,ability:72};
OperationsGame.ensure(suspendState);
suspendState.talent={employees:[
  {id:'sx1',name:'甲',dept:'研发部',ability:80,morale:70,talent:'DOS 系统适配'},
  {id:'sx2',name:'乙',dept:'研发部',ability:70,morale:70,talent:'中文办公软件'}
]};
assert(OperationsGame.startProduct(suspendState,'挂起烂尾验证','software').ok,'应能立项');
assert.equal(suspendState.operations.project.suspendedMonths,0,'新立项挂起计数为0');
const suspendInvested=Number(suspendState.operations.project.invested)||0;
assert(suspendInvested>0,'立项已有投入，将作为沉没成本');
suspendState.cash=0; // 现金不足 → 每月暂停
for(let m=0;m<3;m++){suspendState.month++;suspendState.months++;OperationsGame.settleMonth(suspendState);}
assert.equal(suspendState.operations.project,null,'连续3月现金不足挂起应自动烂尾释放研发槽');
assert.equal(suspendState.operations.mode,'steady','烂尾后研发模式回到 steady');
const suspendMorale=suspendState.talent.employees.reduce((s,e)=>s+e.morale,0)/suspendState.talent.employees.length;
assert.equal(suspendMorale,68,'烂尾对当前团队仅施加 -2 士气（低于主动取消 -4）');
assert.equal(suspendState.cash,0,'烂尾不退还已投入（沉没）');
// 恢复路径：挂起未达阈值即恢复现金，项目应继续且计数清零。
const resumeState={year:1984,month:1,months:0,cash:500000,ability:72};
OperationsGame.ensure(resumeState);
resumeState.talent={employees:[
  {id:'rz1',dept:'研发部',ability:80,morale:70,talent:'DOS 系统适配'},
  {id:'rz2',dept:'研发部',ability:70,morale:70,talent:'中文办公软件'}
]};
assert(OperationsGame.startProduct(resumeState,'挂起后恢复','software').ok,'应能立项');
resumeState.cash=0;
for(let m=0;m<2;m++){resumeState.month++;resumeState.months++;OperationsGame.settleMonth(resumeState);}
assert.equal(resumeState.operations.project.suspendedMonths,2,'挂起2月计数应为2');
assert(resumeState.operations.project,'未达阈值不应烂尾');
resumeState.cash=100000; // 恢复现金，下月可推进
resumeState.month++;resumeState.months++;OperationsGame.settleMonth(resumeState);
assert.equal(resumeState.operations.project.suspendedMonths,0,'恢复推进后挂起计数清零');
assert(resumeState.operations.project,'恢复后项目仍在进行');
// ===== #P1 续作 / 移植（2026-09-22）=====
(function(){
  function ensure(s){if(!s.operations)OperationsGame.ensure(s);return s.operations}
  var s={cash:2000000,year:1985,month:1,months:1,ability:60,rep:30,awareness:20,share:5,staff:5,companyFinance:{safetyCash:200000},talent:{employees:[{id:'e1',name:'研发A',dept:'研发部',ability:85,morale:85,salary:5000,talent:'DOS 系统适配'},{id:'e2',name:'研发B',dept:'研发部',ability:75,morale:80,salary:4500,talent:'Web 应用开发'}]},operations:{products:[],project:null,mode:'steady'},market:{}};
  OperationsGame.ensure(s);
  // 先发布一款爆款产品
  OperationsGame.startProduct(s,'母版','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents'});
  // 项目跑几月，过 milestone（prototype / marketShift / technicalIncident / testing）
  var milestoneChoices={prototype:'light',marketShift:'hold',technicalIncident:'repair',testing:'fix'};
  // 原型评审结论：continue/accelerate/stop（feature scope 之前的门）
  var gateChoices={continue:'continue'};
  for(var i=0;i<20;i++){
    s.cash=5000000;
    OperationsGame.settleMonth(s);
    var proj=s.operations.project;
    if(!proj)break;
    // 先做 prototypeGate（continue），再做 feature scope（light）
    if(proj.status==='review'&&proj.milestone==='prototype'&&!proj.prototypeReview){
      var gp=OperationsGame.prototypeGatePreview(s,'continue');
      if(gp&&gp.ok)OperationsGame.resolvePrototypeGate(s,'continue');
    }else if(proj.status==='review'&&proj.milestone){
      var m=proj.milestone,choice=milestoneChoices[m];
      var preview=OperationsGame.milestonePreview(s,choice);
      if(preview&&preview.ok)OperationsGame.resolveMilestone(s,choice);
    }
  }
  if(s.operations.project&&s.operations.project.status==='ready'){
    OperationsGame.release(s,'quiet');
  }
  // 直接塞入爆款产品作为续作母本
  s.operations.products.unshift({id:'P-100',name:'母版产品',type:'software',typeName:'软件',theme:'documents',startedYear:1985,releasedYear:1985,route:'balanced',audience:'business',platform:'desktop',score:80,defects:5,marketFit:100,sold:5000,revenue:5000000,invested:30000,status:'active',licenseInbound:null});
  // 续作立项
  OperationsGame.startProduct(s,'续作产品','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents',parentId:'P-100',kind:'sequel'});
  assert.equal(s.operations.project.generation,2,'续作 generation 升级');
  assert.equal(s.operations.project.parentId,'P-100','续作 parentId 正确');
  assert(s.operations.project.milestones.indexOf('prototype')>=0,'续作 prototype 里程碑预跳');
  assert.equal(s.operations.project.marketShiftSeen,true,'续作 marketShiftSeen=true');
})();

// ===== #P2 维度点数（2026-09-22）=====
(function(){
  function ensure(s){if(!s.operations)OperationsGame.ensure(s);return s.operations}
  var s={cash:2000000,year:1985,month:1,months:1,ability:60,rep:30,awareness:20,share:5,staff:5,companyFinance:{safetyCash:200000},talent:{employees:[{id:'e1',name:'A',dept:'研发部',ability:70,morale:80,salary:5000,talent:'DOS 系统适配'},{id:'e2',name:'B',dept:'研发部',ability:70,morale:80,salary:5000,talent:'Web 应用开发'},{id:'e3',name:'C',dept:'研发部',ability:70,morale:80,salary:5000,talent:'云服务架构'},{id:'e4',name:'D',dept:'研发部',ability:70,morale:80,salary:5000,talent:'生成式 AI 应用'}]},operations:{products:[],project:null,mode:'steady'},market:{}};
  OperationsGame.ensure(s);
  OperationsGame.startProduct(s,'P2测试','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents'});
  // 验证默认权重
  assert.deepEqual(OperationsGame.defaultResearchWeights(),{tech:2,creative:2,experience:2,completeness:2,defectCtrl:0},'默认权重均分 4 维');
  // 验证 budget 公式
  assert.equal(OperationsGame.researchWeightBudget(0.5),4,'fte=0.5 → budget=4');
  assert.equal(OperationsGame.researchWeightBudget(1.0),8,'fte=1.0 → budget=8');
  assert.equal(OperationsGame.researchWeightBudget(1.4),11,'fte=1.4 → budget=11');
  // 钳制（999 → cap=4）
  var q=OperationsGame.setProjectWeights(s,{tech:999,creative:999,experience:999,completeness:999,defectCtrl:999});
  assert(q.ok,'setProjectWeights ok');
  // 跑 3 月：偏科 tech=4 其余=0，tech 应明显涨、其他维度不涨
  s.cash=5000000;
  var p=s.operations.project;p.researchWeights={tech:4,creative:0,experience:0,completeness:0,defectCtrl:0};
  OperationsGame.settleMonth(s);
  var baseline={tech:p.tech,creative:p.creative,experience:p.experience,completeness:p.completeness};
  OperationsGame.settleMonth(s);OperationsGame.settleMonth(s);
  assert(p.tech>baseline.tech,'偏科 tech 应涨');
  assert.equal(p.creative,baseline.creative,'偏科 creative 应不变');
  assert.equal(p.experience,baseline.experience,'偏科 experience 应不变');
})();

// ===== #P3 模拟技术授权（2026-09-22）=====
(function(){
  function ensure(s){if(!s.operations)OperationsGame.ensure(s);return s.operations}
  var s={cash:2000000,year:1985,month:1,months:1,ability:60,rep:30,awareness:20,share:5,staff:5,companyFinance:{safetyCash:200000},talent:{employees:[{id:'e1',name:'A',dept:'研发部',ability:70,morale:80,salary:5000,talent:'DOS 系统适配'},{id:'e2',name:'B',dept:'研发部',ability:70,morale:80,salary:5000,talent:'Web 应用开发'}]},operations:{products:[],project:null,mode:'steady'},market:{}};
  OperationsGame.ensure(s);
  // 阈值常量
  var t=OperationsGame.licenseThresholds;
  assert.equal(t.costFactor,1.5,'licenseThresholds.costFactor=1.5');
  assert.equal(t.startProgress,55,'licenseThresholds.startProgress=55');
  assert.equal(t.scoreCap,74,'licenseThresholds.scoreCap=74');
  assert.equal(t.royaltyRate,0.05,'licenseThresholds.royaltyRate=0.05');
  // 立项费 ×1.5
  var q0=OperationsGame.productStartPreview(s,'无授权','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents'});
  var q1=OperationsGame.productStartPreview(s,'买授权','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents',purchaseLicense:true});
  assert(q1.cost===Math.round(q0.cost*1.5),'买授权 cost ×1.5');
  // sequel + purchaseLicense 互斥
  var qc=OperationsGame.productStartPreview(s,'互斥','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents',purchaseLicense:true,parentId:'X',kind:'sequel'});
  assert(!qc.ok,'purchaseLicense + sequel 互斥');
  // 现金不足
  var sPoor=Object.assign({},s,{cash:100});
  var qp=OperationsGame.productStartPreview(sPoor,'无钱','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents',purchaseLicense:true});
  assert(!qp.ok,'现金不足拒买授权');
  // startProduct 注入 licenseInbound
  OperationsGame.startProduct(s,'授权产品','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents',purchaseLicense:true});
  assert.equal(s.operations.project.progress,55,'授权产品 progress 起始 55');
  assert(s.operations.project.licenseInbound,'licenseInbound 已写入');
  assert.equal(s.operations.project.licenseInbound.rate,0.05,'licenseInbound.rate=0.05');
  assert(s.operations.project.milestones.indexOf('prototype')>=0,'授权产品 milestones 预跳');
  // royalty 月结（用 direct 调 settleMonth 验证 history 写入；不比较 cash 总额，因 settleMonth 同时扣工资/研发）
  s.operations.products.unshift({id:'P-200',name:'已授权产品',type:'software',status:'active',price:10000,inventory:100,sold:50,revenue:500000,invested:200000,tech:60,creative:60,experience:60,completeness:30,defects:5,score:70,marketFit:100,generation:1,parentId:null,conceptDemand:1,launchDemand:100,launchDemandMonths:0,salesHistory:[],lifecycleHistory:[],released:'2026年1月',licenseInbound:{fee:100000,rate:0.05,signedMonth:0,kind:'purchase'}});
  OperationsGame.settleMonth(s);
  assert(Array.isArray(s.market.licenseRoyaltyHistory),'licenseRoyaltyHistory 已初始化');
  assert.equal(s.market.licenseRoyaltyHistory[0].amount,25000,'royalty = 500000 × 5% = 25000');
  assert.equal(s.market.lastLicenseRoyalty,25000,'lastLicenseRoyalty=25000');
  // 退市停止计费：把 active P-200 也标 retire，新加一笔 royalty 应为 0。
  s.operations.products.forEach(function(p){p.status='retired';});
  var lastLen=s.market.licenseRoyaltyHistory.length,lastAmt=s.market.lastLicenseRoyalty;
  s.operations.products.unshift({id:'P-300',name:'已退市',type:'software',status:'retired',price:10000,inventory:0,sold:100,revenue:1000000,invested:200000,tech:60,creative:60,experience:60,completeness:30,defects:5,score:70,marketFit:100,generation:1,parentId:null,conceptDemand:1,launchDemand:0,launchDemandMonths:0,salesHistory:[],lifecycleHistory:[],released:'2025年1月',licenseInbound:{fee:100000,rate:0.05,signedMonth:0,kind:'purchase'}});
  OperationsGame.settleMonth(s);
  assert.equal(s.market.licenseRoyaltyHistory.length,lastLen,'全部退市时不写 history');
  assert.equal(s.market.lastLicenseRoyalty,lastAmt,'全部退市时不更新 lastLicenseRoyalty');
})();

console.log('OPERATIONS SIM PASS · proposal research / project team allocation / prototype gate / feature scope / market shift / research incident / product concept fit / CPI procurement / inventory audit / supply lock / leased R&D boost / release strategy / quality incident / ODM production / capacity expansion / monthly focus / research suspend-auto-abandon(#25) / research sequel-port(P1) / research dimensional-weights(P2) / research simulated-license(P3)');
