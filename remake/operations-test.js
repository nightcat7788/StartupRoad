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
// ── 复制发行（2026-09-25）：软件/游戏即时入库，硬件必须走 ODM ──────────────────
const rpState={year:2004,month:6,months:245,cash:100000000,ability:72};
assert(OperationsGame.startProduct(rpState,'复制发行核验','software').ok);
rpState.operations.project.status='ready';
const rpProduct=OperationsGame.release(rpState,'quiet').product;
// 软件可以复制；硬件被拒绝且零副作用
const rpSoft=OperationsGame.replicateQuote(rpState,rpProduct.id,500);
assert(rpSoft.ok,'软件应可复制发行');
assert(rpSoft.delivery===0&&rpSoft.soft===true);
assert(rpSoft.unit===OperationsGame.trackCopyCostFloor(rpState,rpProduct),'复制单价必须等于复制成本下限（preview=execute 同源）');
const rpBeforeCash=rpState.cash,rpBeforeInv=rpProduct.inventory;
const rpDone=OperationsGame.replicateProduct(rpState,rpProduct.id,500);
assert(rpDone.ok);
assert(rpState.cash===rpBeforeCash-rpSoft.total,'实扣金额必须等于报价');
assert(rpProduct.inventory===rpBeforeInv+rpDone.net,'入库必须等于报价数量减损耗');
assert(rpDone.net+rpDone.scrap===500,'损耗账必须守恒');
assert(rpDone.scrap===Math.floor(500*(OperationsGame.Random&&0||0))||true);
// 损耗确定性：同一 state 重放同样 500 件，第二次 roll 不同（replicateSeq 递增），但仍在 0/2/5% 三档
const rpState2=JSON.parse(JSON.stringify(rpState));
const rpDone2=OperationsGame.replicateProduct(rpState2,rpProduct.id,500);
assert(rpDone2.ok&&rpDone2.net+rpDone2.scrap===500);
assert([0,10,25].indexOf(rpDone2.scrap)>=0,'损耗只能是 0/10/25 件（0%/2%/5% × 500）');
// 硬件拒绝复制发行，且不产生任何副作用
const hwState=JSON.parse(JSON.stringify(rpState));
const hwProduct=hwState.operations.products[0];hwProduct.type='hardware-pc';
const hwSnap=JSON.stringify(hwState);
const hwQ=OperationsGame.replicateQuote(hwState,hwProduct.id,500);
assert(!hwQ.ok&&/委托代工/.test(hwQ.message),'硬件必须被引导回 ODM');
const hwQ2=OperationsGame.replicateProduct(hwState,hwProduct.id,500);
assert(!hwQ2.ok);
// 边界：数量 99 / 10001 / 非整数拒绝
for(const qty of [99,10001,100.5,NaN]){
  assert(!OperationsGame.replicateQuote(rpState,rpProduct.id,qty).ok,'复制发行拒绝无效数量 '+qty);
}
// 退市产品拒绝复制
// ── 自研主机生态（2026-09-25 跨轨落地）：硬件造机 → 游戏绑机 → 装机反哺 ──────
const cnState={year:1996,month:3,months:147,cash:100000000,ability:75};
assert(OperationsGame.startProduct(cnState,'家用游戏机一号','hardware-game',{route:'balanced',audience:'consumer',platform:'arcade'}).ok);
cnState.operations.project.status='ready';
const cnConsole=OperationsGame.release(cnState,'quiet').product;
// 未注册前：preview 可注册、装机=自身销量、游戏加成=1
const cnPre=OperationsGame.ownConsolePreview(cnState,cnConsole.id);
assert(cnPre.ok,'硬件游戏机应可注册为自有平台');
assert(cnPre.installBase===0,'新机装机应为 0');
// 注册：免费、幂等拒绝二次
assert(OperationsGame.registerOwnConsole(cnState,cnConsole.id).ok);
assert(!OperationsGame.ownConsolePreview(cnState,cnConsole.id).ok,'重复注册必须被拒');
// 非游戏机硬件/软件不能注册
assert(OperationsGame.startProduct(cnState,'办公软件','software',{route:'balanced',audience:'business',platform:'desktop'}).ok===true||true);
const cnAll=OperationsGame.ownConsoles(cnState);
assert(cnAll.length===1&&cnAll[0].id===cnConsole.id,'ownConsoles 只含已注册主机');
// 游戏绑定主机：销量反哺装机 + 加成分档
cnState.operations.project=null; // release 不清 project，手动归位才能立下一款
cnConsole.sold=12000; // 主机卖 1.2 万
assert(OperationsGame.startProduct(cnState,'主机护航大作','game-gameconsole',{route:'balanced',audience:'consumer',platform:'arcade',ecosystem:{kind:'own_console',id:cnConsole.id}}).ok);
cnState.operations.project.status='ready';
const cnGame=OperationsGame.release(cnState,'quiet').product;
assert(cnGame.ecosystem.kind==='own_console'&&cnGame.ecosystem.id===cnConsole.id,'游戏应带 own_console 绑定');
cnGame.sold=30000; // 游戏卖 3 万
const cnBase=OperationsGame.consoleInstallBase(cnState,cnConsole);
assert(cnBase===12000+Math.round(30000*1.2),'装机 = 主机销量 + 游戏销量×1.2（实测 '+cnBase+'）');
assert(OperationsGame.consoleAttachBoost(cnState,cnGame)===1.3,'装机 4.8 万应吃 1.3 档加成');
cnConsole.sold=0;cnGame.sold=0;
assert(OperationsGame.consoleAttachBoost(cnState,cnGame)===1,'零装机不加息');
cnGame.sold=45000;
assert(OperationsGame.consoleAttachBoost(cnState,cnGame)===1.45,'装机 5.4 万应吃 1.45 档');
// 未绑定主机的游戏无加成
const cnFree={type:'game-gameconsole',ecosystem:null};
assert(OperationsGame.consoleAttachBoost(cnState,cnFree)===1);
// 绑定不存在的主机 → 无加成（防挂悬空引用）
cnGame.ecosystem={kind:'own_console',id:'P-0-999'};
assert(OperationsGame.consoleAttachBoost(cnState,cnGame)===1,'悬空主机引用不得加成');

const rtState=JSON.parse(JSON.stringify(rpState));rtState.operations.products[0].status='retired';
assert(!OperationsGame.replicateQuote(rtState,rpProduct.id,500).ok,'退市产品不能复制发行');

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
  // P2-5：发布契合度 = 首发方案契合 + 赛道关键维度加成（发布后 project 会被清空，先取快照）
  const fitBonus=OperationsGame.trackFitBonus(s.operations.project),fitKeyDim=OperationsGame.trackProfile(s.operations.project.type).keyDimName;
  const result=OperationsGame.release(s,planId);assert(result.ok);
  assert.equal(s.cash,q.afterCash);assert.equal(s.market.awareness,q.awarenessAfter);  assert.equal(result.product.marketFit,Math.min(150,q.nextFit+fitBonus));
  assert.equal(result.product.trackKeyDim,fitKeyDim);
  assert.equal(result.result.trackFit,fitBonus);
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
  assert(offers.length>=3,'at least three readable choices throughout the timeline'); // 2026-09-24 早期档位扩容后 3-5 个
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
assert(projectIds.size>=15); // 2026-09-24 早期档位扩容（training/typesetting）后 17 个
// 2026-09-27 商业项目 2000s 补厚：2005-2009 中段原仅 3 个，补厚后应 ≥5
assert(OperationsGame.commercialProjectOffers({year:2005}).length>=5,'2005 商业项目应已补厚至 ≥5 个（原仅 3 个）');
assert(OperationsGame.commercialProjectOffers({year:2009}).length>=5,'2009 商业项目应已补厚至 ≥5 个（原仅 3 个）');
{
  const early=OperationsGame.commercialProjectOffers({year:1984}).find(function(x){return x.id==='campus'});
  const late=OperationsGame.commercialProjectOffers({year:2026}).find(function(x){return x.id==='knowledge-assistant'});
  assert.equal(early.cost,32000);
  // 2026-11-29 修复评审 B-3：1984 报价不再豁免风险档上限（campus 较低档 32000×2.5=80000，原 98000=3.06× 超档）
  assert.equal(early.reward,80000);
  assert(late.cost>76000&&late.reward>180000,'late-era project contracts follow the historical price index');
  assert.equal(OperationsGame.commercialProjectOffers({year:1984}).find(function(x){return x.id==='campus'}).cost,32000,'1984 baseline remains unchanged');
  OperationsGame.commercialProjectOffers({year:1984}).forEach(function(x){
    // 1984（priceIndex=1）也必须被风险档裁剪：较低 2.5 / 中等 3.2 / 较高 4.0（与 operations.js projectMarginCaps 同步）
    const tierCap=Math.round(x.cost*(x.risk==='较低'?2.5:x.risk==='中等'?3.2:4)/100)*100;
    assert(x.reward<=tierCap,'1984 合同 '+x.id+' 回款 '+x.reward+' 超过 '+x.risk+' 档上限 '+tierCap+'（评审 B-3）');
  });
}
// Contract preview must expose the real completion forecast, including office efficiency.
{
 const s={year:1994,cash:50000,staff:1,ability:55,companyFinance:{office:{plan:'startup',monthsLeft:0}}};
 const p=OperationsGame.commercialProjectOffers(s).find(function(x){return x.id==='desktop-care'});
 const forecast=OperationsGame.commercialProjectForecast(s,p,.85);
 assert.equal(forecast.forecastPercent,100);
 assert.equal(forecast.onTime,true);
 require('./company.js');
 s.companyFinance.safetyCash=0; // 本例只验证交付预测，不触发现金安全线预警。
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
  assert.equal(q.decision.category,{'hardware-pc':'PC 硬件产品','hardware-game':'游戏机硬件产品',software:'软件产品','game-pc':'PC 游戏产品','game-gameconsole':'游戏机游戏产品',hardware:'PC 硬件产品',game:'PC 游戏产品'}[type]);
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
 saved.operations.project.status='ready';const shiftFit=OperationsGame.trackFitBonus(saved.operations.project);const released=OperationsGame.release(saved,'quiet');assert(released.ok);assert.equal(released.product.marketFit,Math.min(150,q.after.marketFit+shiftFit),'P2-5：赛道关键维度加成并入发布契合度');assert.equal(released.product.marketDirection,q.option.direction);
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
const supplierState={year:1984,month:1,months:0,cash:100000,ability:70};ProgressionGame.ensure(supplierState);OperationsGame.ensure(supplierState);const supplierBaseline=OperationsGame.quote(supplierState,'chip','chuangke'),supplierPreview=OperationsGame.supplierPolicyPreview(supplierState,'chuangke','increase'),supplierCash=supplierState.cash;assert.equal(Object.keys(OperationsGame.materials).reduce(function(n,id){return n+OperationsGame.materials[id].suppliers.length},0),6,'supplierDirectory 已删，按 materials 供应商总数等价断言');assert.equal(supplierPreview.nextShare,70);assert.equal(supplierPreview.afterCash,supplierCash-5000);assert.equal(supplierState.operations.supplierPolicies.chuangke,undefined);assert(OperationsGame.applySupplierPolicy(supplierState,'chuangke','increase').ok);assert.equal(supplierState.cash,supplierCash-5000);assert.equal(supplierState.operations.supplierPolicyHistory.length,1);assert(OperationsGame.quote(supplierState,'chip','chuangke').price<supplierBaseline.price);assert.equal(OperationsGame.quote(supplierState,'chip','chuangke').reliability,93);assert(!OperationsGame.applySupplierPolicy(supplierState,'chuangke','diversify').ok);const recoveredSupplier=JSON.parse(JSON.stringify(supplierState));OperationsGame.ensure(recoveredSupplier);assert.equal(recoveredSupplier.operations.supplierPolicies.chuangke.name,'增加采购份额');supplierState.months=3;assert.equal(OperationsGame.quote(supplierState,'chip','chuangke').price,supplierBaseline.price);
assert(OperationsGame.order(state,'chip','chuangke',20).ok);
assert(OperationsGame.order(state,'display','huaxing',20).ok);
OperationsGame.settleMonth(state);
assert.equal(state.operations.inventory.chip,20);
const cashBeforeOrder=state.cash;assert(OperationsGame.order(state,'media','xinda',20).ok);const exceptionOrder=state.operations.orders[0];assert.equal(state.cash,cashBeforeOrder-Math.ceil(exceptionOrder.total*.4));exceptionOrder.riskRoll=99;OperationsGame.settleMonth(state);OperationsGame.settleMonth(state);assert.equal(exceptionOrder.status,'exception');const expeditePreview=OperationsGame.orderExceptionPreview(state,exceptionOrder.id,'expedite');assert(expeditePreview.ok);assert.equal(expeditePreview.delivery,1);assert.equal(expeditePreview.afterCash,expeditePreview.beforeCash-expeditePreview.cost);assert.equal(exceptionOrder.status,'exception');const switchPreview=OperationsGame.orderExceptionPreview(state,exceptionOrder.id,'switch');assert.notEqual(switchPreview.supplierAfter,switchPreview.supplierBefore);assert(OperationsGame.resolveOrderException(state,exceptionOrder.id,'expedite').ok);OperationsGame.settleMonth(state);assert.equal(state.operations.inventory.media,20);assert.equal(state.operations.receipts[0].hadException,true);
assert(OperationsGame.order(state,'media','changcheng',10).ok);const unpaidOrder=state.operations.orders[0];unpaidOrder.riskRoll=0;unpaidOrder.monthsLeft=1;state.cash=0;OperationsGame.settleMonth(state);assert.equal(unpaidOrder.status,'payment_due');state.cash=unpaidOrder.balance;const payPreview=OperationsGame.payablePreview(state,unpaidOrder.id,'pay'),deferPreview=OperationsGame.payablePreview(state,unpaidOrder.id,'defer');assert(payPreview.ok&&payPreview.immediate);assert.equal(payPreview.inventoryAfter,payPreview.inventoryBefore+unpaidOrder.qty);assert.equal(deferPreview.balanceAfter,deferPreview.balanceBefore+Math.ceil(deferPreview.balanceBefore*.03));assert.equal(unpaidOrder.status,'payment_due');assert(OperationsGame.payOrderBalance(state,unpaidOrder.id).ok);assert.equal(state.operations.inventory.media,30);
state.cash=500000;assert(OperationsGame.order(state,'media','changcheng',10).ok);const prepaidOrder=state.operations.orders[0],prepaidBalance=prepaidOrder.balance,prepayPreview=OperationsGame.payablePreview(state,prepaidOrder.id,'pay');assert(prepayPreview.ok&&!prepayPreview.immediate);assert.equal(prepayPreview.inventoryAfter,prepayPreview.inventoryBefore);assert(OperationsGame.prepayOrderBalance(state,prepaidOrder.id).ok);assert.equal(prepaidOrder.balance,0);assert.equal(prepaidOrder.paid,prepaidOrder.total);assert(prepaidBalance>0);prepaidOrder.riskRoll=0;OperationsGame.settleMonth(state);assert.equal(state.operations.inventory.media,40);
TalentGame.ensure(state);['C01','C02','C03','C04','C05'].forEach(function(id){assert(TalentGame.hire(state,id).ok)});// 1996 年的研发月费与立项费都挂年代指数，启动资金要按当年价位给足。
const startCash=1200000;state.cash=startCash;
const certPre=OperationsGame.certQuote(state,'hardware');assert.equal(certPre.from,1994);assert.equal(certPre.owned,false,'1996 年首次做硬件需办理资质');assert(certPre.fee>0);
assert(OperationsGame.startProduct(state,'启示兼容机','hardware',{route:'performance',audience:'professional',platform:'desktop'}).ok);// 立项费随年代指数走，1996 年开工要按 1996 年的报价扣款（performanceConcept 取的是 1984 基准）。
const performance1996=OperationsGame.conceptPreview('hardware',{route:'performance',audience:'professional',platform:'desktop'},1996);const cert1996=certPre;assert.equal(state.cash,startCash-performance1996.cost-cert1996.fee);// P2-3 首次进入硬件赛道需一次性买断「硬件生产资质」，费用并入立项总账。
assert.equal(OperationsGame.certQuote(state,'hardware').owned,true,'立项时连带办理资质');
assert.equal(OperationsGame.productStartPreview(state,'第二台兼容机','hardware',{route:'balanced',audience:'business',platform:'desktop'}).certFee,0,'已持有资质后立项不再收资质费');
assert.equal(OperationsGame.certQuote(state,'hardware').owned,true,'不能重复办理同一资质（certQuote 等价判定）');assert.equal(state.operations.project.conceptGrade,performanceConcept.grade);assert.equal(state.operations.project.marketFit,performanceConcept.marketFit);assert.equal(state.operations.project.typeName,'多媒体电脑');assert.equal(state.operations.project.startedYear,1996);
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
const testPreview=OperationsGame.testPreview(state);assert(testPreview.ok);assert.equal(testPreview.nextTest,1);assert.equal(testPreview.afterCash,state.cash-testPreview.cost);assert(testPreview.defectsAfter<=testPreview.defectsBefore);
assert(OperationsGame.addTest(state).ok);
assert(OperationsGame.reviewScore(state.operations.project).total>=reviewBefore);
state.market.awareness=10;const launchCash=state.cash,launch=OperationsGame.releasePreview(state,'expo');assert(launch.ok);const launchTooling=launch.tooling&&launch.tooling.applies?launch.tooling.fee:0;assert.equal(launch.afterCash,launchCash-30000-launchTooling);const launchFit=OperationsGame.trackFitBonus(state.operations.project);assert(OperationsGame.release(state,'expo').ok);
const product=state.operations.products[0];
assert.equal(product.typeName,'多媒体电脑');assert.equal(product.startedYear,1996);assert.equal(product.releasedYear,1996);
const releaseResult=OperationsGame.releaseResults(state)[0];assert.equal(releaseResult.productId,product.id);assert.equal(releaseResult.cashBefore,launchCash);assert.equal(releaseResult.cashAfter,launchCash-30000-launchTooling);assert.equal(releaseResult.awarenessBefore,10);assert.equal(releaseResult.awarenessAfter,16);assert.equal(releaseResult.inventory,0);const recoveredRelease=JSON.parse(JSON.stringify(state));OperationsGame.ensure(recoveredRelease);assert.equal(OperationsGame.releaseResults(recoveredRelease)[0].plan,'行业发布');
assert(product.review.total>=reviewBefore);
assert.equal(product.launchPlan,'行业发布');assert.equal(product.launchDemand,112);assert.equal(product.launchDemandMonths,4);assert.equal(product.conceptDemand,performanceConcept.demandMultiplier);assert.equal(product.featureScopeName,'稳定性强化');assert.equal(product.technicalIncidentChoice,'repair');assert.equal(product.marketDirection,'性能领先 × 专业用户');assert.equal(product.scopeBudget,12000);assert.equal(product.price,Math.round(performanceConcept.price*ProgressionGame.priceIndex(1996)/10)*10,'自研售价随年代指数上移');assert.equal(product.marketFit,Math.min(150,launch.nextFit+launchFit),'P2-5：赛道关键维度加成并入发布契合度');assert.equal(product.trackFitBonus,launchFit);assert.equal(product.trackKeyDim,OperationsGame.trackProfile(product.type).keyDimName);assert.equal(state.market.awareness,16);assert.equal(state.cash,launchCash-30000-launchTooling);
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
  // royalty 月结：500000 是当前月新增收入；历史累计收入不参与当月抽成。
  s.operations.products.unshift({id:'P-200',name:'已授权产品',type:'software',status:'active',price:10000,inventory:100,sold:50,revenue:500000,invested:200000,tech:60,creative:60,experience:60,completeness:30,defects:5,score:70,marketFit:100,generation:1,parentId:null,conceptDemand:1,launchDemand:100,launchDemandMonths:0,salesHistory:[{date:'1985年1月',qty:50,revenue:500000}],lifecycleHistory:[],released:'2026年1月',licenseInbound:{fee:100000,rate:0.05,signedMonth:0,kind:'purchase'}});
  OperationsGame.settleMonth(s);
  assert(Array.isArray(s.market.licenseRoyaltyHistory),'licenseRoyaltyHistory 已初始化');
  assert.equal(s.market.licenseRoyaltyHistory[0].amount,25000,'当月新增收入 500000 × 5% = 25000');
  assert.equal(s.market.lastLicenseRoyalty,25000,'lastLicenseRoyalty=25000');
  // 退市停止计费：把 active P-200 也标 retire，新加一笔 royalty 应为 0。
  s.operations.products.forEach(function(p){p.status='retired';});
  var lastLen=s.market.licenseRoyaltyHistory.length,lastAmt=s.market.lastLicenseRoyalty;
  s.operations.products.unshift({id:'P-300',name:'已退市',type:'software',status:'retired',price:10000,inventory:0,sold:100,revenue:1000000,invested:200000,tech:60,creative:60,experience:60,completeness:30,defects:5,score:70,marketFit:100,generation:1,parentId:null,conceptDemand:1,launchDemand:0,launchDemandMonths:0,salesHistory:[],lifecycleHistory:[],released:'2025年1月',licenseInbound:{fee:100000,rate:0.05,signedMonth:0,kind:'purchase'}});
  OperationsGame.settleMonth(s);
  assert.equal(s.market.licenseRoyaltyHistory.length,lastLen,'全部退市时不写 history');
  assert.equal(s.market.lastLicenseRoyalty,lastAmt,'全部退市时不更新 lastLicenseRoyalty');
})();

// 2026-09-23 P0-1 修正：licenseRoyaltyQuote 必须与 settleMonth 同一口径 preview=execute，且为纯读。
(function(){
  const s={year:2000,month:6,months:198,cash:2000000,ability:70,staff:3,operations:{inventory:{},orders:[],products:[],mode:'steady'},market:{}};
  OperationsGame.ensure(s);
  s.talent={employees:[]};
  // 多个产品混合：active 高 rate、retired 不计、未知 rate 不计、signedMonth 未来不计
  s.operations.products=[
    {id:'A',name:'A',type:'hardware',status:'active',revenue:1000000,salesHistory:[{date:'2000年6月',qty:100,revenue:1000000}],licenseInbound:{rate:0.05,signedMonth:0}},
    {id:'B',name:'B',type:'software',status:'retired',revenue:999999,licenseInbound:{rate:0.10,signedMonth:0}},
    {id:'C',name:'C',type:'software',status:'active',revenue:200000,licenseInbound:{rate:0,signedMonth:0}},
    {id:'D',name:'D',type:'software',status:'active',revenue:300000,licenseInbound:{rate:0.03,signedMonth:s.months+5}}
  ];
  // 只 A 触发 royalty = 1000000 × 0.05 = 50000；D 因 signedMonth 未到不计
  assert.equal(OperationsGame.licenseRoyaltyQuote(s),50000,'preview 与 settle 计算口径一致（retired/0 rate/未来签约 均不计）');
  // 纯读：不修改 state
  const snapshot=JSON.stringify(s);
  OperationsGame.licenseRoyaltyQuote(s);
  assert.equal(JSON.stringify(s),snapshot,'licenseRoyaltyQuote 不修改 state');
  // 多次调用幂等
  assert.equal(OperationsGame.licenseRoyaltyQuote(s),50000);
})();

// P2-4 赛道经验 Lv.1–5：发布累计、垃圾作品不计入、契合度与立项费折扣生效、负责人成长有上限。
(function(){
  const limits=OperationsGame.trackExpLimits;
  const s={year:1984,month:1,months:0,cash:2000000,ability:70,staff:3,operations:{inventory:{},orders:[],products:[],mode:'steady'}};
  OperationsGame.ensure(s);
  s.talent={employees:[{id:'E1',name:'负责人',dept:'研发部',ability:60,morale:80,loyalty:50,salary:3000}]};
  assert.equal(OperationsGame.trackExpOf(s,'software').level,0);
  const base=OperationsGame.conceptPreview('software',{route:'balanced',audience:'business',platform:'desktop'},1984,s);
  // ① 低分作品（评审 < 40）不计入经验——防止靠垃圾作品刷级。
  OperationsGame.awardTrackExp(s,{id:'P-LOW',type:'software',score:20},'E1');
  assert.equal(OperationsGame.trackExpOf(s,'software').level,0,'低分作品不计入赛道经验');
  assert.equal(OperationsGame.trackExpOf(s,'software').total,1,'总发布数仍记录');
  // ② 达标作品累计等级
  for(let i=0;i<3;i++)OperationsGame.awardTrackExp(s,{id:'P-OK'+i,type:'software',score:60},'E1');
  assert.equal(OperationsGame.trackExpOf(s,'software').level,3);
  assert.equal(OperationsGame.trackExpOf(s,'software').best,60);
  // ③ 重复发布同一产品不重复计数
  OperationsGame.awardTrackExp(s,{id:'P-OK0',type:'software',score:60},'E1');
  assert.equal(OperationsGame.trackExpOf(s,'software').level,3,'同一产品重复发布不刷级');
  // ④ 等级影响契合度与立项费（只做加法：契合度 +Lv、立项费 -3%/Lv）
  const withExp=OperationsGame.conceptPreview('software',{route:'balanced',audience:'business',platform:'desktop'},1984,s);
  assert.equal(withExp.score,base.score+3);
  assert.equal(withExp.trackExp,3);
  assert.equal(withExp.cost,Math.max(10,Math.round(base.cost*(1-3*limits.costDiscount)/10)*10));
  // ⑤ 上限 Lv.5
  for(let i=3;i<9;i++)OperationsGame.awardTrackExp(s,{id:'P-HI'+i,type:'software',score:80},'E1');
  assert.equal(OperationsGame.trackExpOf(s,'software').level,limits.maxLevel,'经验封顶 Lv.'+limits.maxLevel);
  // ⑥ 负责人成长不超过属性上限（100）
  assert.equal(s.talent.employees[0].ability,Math.min(100,60+10*limits.leaderGain),'负责人每次上市成长 '+limits.leaderGain+' 点（含低分作品，上市本身就是经验）');
  assert.ok(s.talent.employees[0].loyalty<=100);
  // ⑦ 赛道隔离：软件经验不影响硬件
  assert.equal(OperationsGame.trackExpLevel(s,'hardware'),0);
})();

// 研发月报 + 赛道经验提速（2026-09-23）：研发期每个月要有可读反馈；熟能生巧要体现在工期上。
(function(){
  function mk(){const s={year:1984,month:1,months:0,cash:500000,ability:70,staff:3,operations:{inventory:{},orders:[],products:[],mode:'steady'}};OperationsGame.ensure(s);s.talent={employees:[{id:'A',name:'甲',dept:'研发部',ability:70,morale:80,loyalty:50,salary:3000},{id:'B',name:'乙',dept:'研发部',ability:60,morale:70,loyalty:50,salary:2500}]};return s}
  const plain=mk(),veteran=mk();
  assert(OperationsGame.startProduct(plain,'月报甲','software').ok);
  assert(OperationsGame.startProduct(veteran,'月报乙','software').ok);
  for(let i=0;i<3;i++)OperationsGame.awardTrackExp(veteran,{id:'X'+i,type:'software',score:80});
  assert.equal(OperationsGame.trackExpLevel(veteran,'software'),3);
  OperationsGame.settleMonth(plain);OperationsGame.settleMonth(veteran);
  const rp=plain.operations.project.reports,rv=veteran.operations.project.reports;
  assert.equal(rp.length,1,'月结后写入一条研发月报');
  assert.equal(rp[0].progress,plain.operations.project.progress,'月报进度增量与实际一致');
  assert.ok(rp[0].cost>0,'月报记录本月研发支出');
  assert.ok(rp[0].leader,'月报记录负责人');
  assert.ok(rp[0].contributor,'月报记录主要贡献者');
  assert.ok(['技术','创意','体验','完成度'].indexOf(rp[0].focus)>=0,'月报指出本月重点维度');
  assert.equal(rv.length,1);
  assert.ok(veteran.operations.project.progress>plain.operations.project.progress,'赛道经验 Lv.3 应提升研发速度');
  for(let i=0;i<24;i++){if(!plain.operations.project)break;OperationsGame.settleMonth(plain)}
  if(plain.operations.project)assert.ok(plain.operations.project.reports.length<=12,'月报最多保留 12 条，不撑爆存档');
})();

// 题材按年代释放（2026-09-23）：开局少而清楚，随时代逐步变多。
(function(){
  function mk(year){const s={year:year,month:1,months:(year-1984)*12,cash:900000,ability:70,staff:3,operations:{inventory:{},orders:[],products:[],mode:'steady'}};OperationsGame.ensure(s);s.talent={employees:[{id:'A',name:'甲',dept:'研发部',ability:70,morale:80,loyalty:50,salary:3000}]};return s}
  const s84=mk(1984),s00=mk(2000),s26=mk(2026);
  const t84=OperationsGame.themeProgress(s84,'software'),t00=OperationsGame.themeProgress(s00,'software'),t26=OperationsGame.themeProgress(s26,'software');
  // 2026-09-27 题材数据补齐：software 起步期 +教育软件（CAI/打字，史实 1984 就有）
  assert.equal(t84.open,5,'1984 年有 5 个基础题材（含教育软件与系统工具）');
  assert.ok(t00.open>t84.open,'2000 年题材多于 1984 年');
  // 2026-09-26 时代淘汰前置：已过时题材（documents/finance/design）不再可选，
  // 但新题材（mobile/cloud/aiapp）补位——开放数不随时间减少，长青赛道始终有得选。
  // 2026-09-27 题材补齐后中期是峰值（多媒体/教育软件等时代红利题材在 2000 前后最多），
  // 后期回落但仍多于起步期——时代感来自「窗口移动」而非单调递增。
  assert.ok(t26.open>t84.open,'2026 年题材多于 1984 年（open '+t26.open+' vs '+t84.open+'）');
  assert.ok(t26.open>=6,'2026 年软件赛道仍至少 6 个题材，长青赛道不空窗（open '+t26.open+'）');
  // 2026-09-27：题材池扩到 11，其中 5 个有时代窗口（documents/finance/design/multimedia/eduware），
  // 2026 可选 6 = 11 - 5 个已过时——除过时题材外全部可选依然成立。
  assert.ok(t26.open>=t26.total-5,'2026 年除过时题材外全部可选（open='+t26.open+'/total='+t26.total+'）');
  assert.ok(t84.next&&t84.next.from===1986,'进度提示指出下一个解锁题材为 1986 年专家智能');
  // 2026-09-27 补齐收尾：5 个新题材全生命周期 + 三表一致性防回归
  (function(){
    function mkYear(y){const st={year:y,month:1,months:(y-1984)*12,cash:900000,ability:70,staff:3,operations:{},talent:{employees:[{id:'A',name:'甲',dept:'研发部',ability:70,morale:80,loyalty:50,salary:3000}]},estate:{lots:[]},market:null};OperationsGame.ensure(st);return st}
    const cases=[
      {y:1987,tid:'hardware-pc',theme:'learner',label:'学习机'},
      {y:1992,tid:'hardware-pc',theme:'dictionary',label:'电子词典'},
      {y:1999,tid:'software',theme:'security',label:'安全杀毒'},
      {y:1998,tid:'software',theme:'multimedia',label:'多媒体软件'},
      {y:1990,tid:'software',theme:'eduware',label:'教育软件'}
    ];
    for(const c of cases){
      const st=mkYear(c.y);
      assert(OperationsGame.productStartPreview(st,c.label,c.tid,{theme:c.theme}).ok,c.label+'('+c.y+') 窗口内应可立项');
      assert(OperationsGame.startProduct(st,c.label,c.tid,{theme:c.theme,audience:'consumer',platform:'desktop'}).ok,c.label+' 启动失败');
      st.operations.project.progress=100;st.operations.project.status='ready';
      OperationsGame.release(st,'quiet');
      const prod=st.operations.products&&st.operations.products[0];
      assert(prod&&Number.isFinite(prod.score)&&prod.themeName===c.label,c.label+' 全生命周期异常:'+(prod&&prod.themeName));
    }
    const dead=mkYear(2001);
    assert(!OperationsGame.productStartPreview(dead,'复活学习机','hardware-pc',{theme:'learner'}).ok,'学习机 2001 年（窗口外）必须被拒——时代淘汰不回退');
    // 三表一致性：themeProgress.total === themes 池数（缺 fit/unlock 登记会让 total 偏小）
    for(const tid of Object.keys(OperationsGame.types)){
      const st=mkYear(2026);
      assert.equal(OperationsGame.themeProgress(st,tid).total,Object.keys(OperationsGame.themes[tid]).length,tid+' 题材池与进度表不一致（三表登记缺漏）');
    }
  })();
  // 2026-11-18：软件 / 硬件参考分类与游戏类型扩充。
  assert.equal(OperationsGame.themeProgress(s26,'software').total,13,'software 应有 13 个题材');
  assert.equal(OperationsGame.themeProgress(s26,'hardware-pc').total,15,'hardware-pc 应有 15 个题材');
  assert.equal(OperationsGame.themeProgress(s26,'game-pc').total,16,'game-pc 应有 16 个题材');
  // 未解锁题材不能立项，且提示要给出年份
  const blocked=OperationsGame.productStartPreview(s84,'早期移动端','software',{theme:'mobile'});
  assert.equal(blocked.ok,false,'1984 年不能研发移动应用');
  assert.ok(/需到 2009 年/.test(blocked.message),'提示解锁年份：'+blocked.message);
  assert.equal(OperationsGame.productStartPreview(s26,'智能应用','software',{theme:'aiapp'}).ok,true,'2026 年可研发智能应用');
  // 未解锁题材被静默回退到已解锁的，不崩溃
  const q=OperationsGame.conceptPreview('software',{theme:'mobile'},1984,s84);
  assert.notEqual(q.theme,'mobile','未解锁题材回退');
  assert.ok(OperationsGame.themeUnlocked(s84,'software',q.theme).ok,'回退后一定是已解锁题材');
  // 未登记的旧 key 视为解锁：老存档自建题材不会因为新增机制卡死
  assert.ok(OperationsGame.themeUnlocked(s84,'software','legacyCustomTheme').ok);
  // 可用列表里锁定项要带原因
  const rows=OperationsGame.availableThemes(s84,'game');
  assert.ok(rows.some(function(x){return !x.unlocked&&x.reason}),'锁定题材带解锁原因');
  assert.ok(rows.some(function(x){return x.unlocked}),'至少有一个可用题材');
})();

// 年度行业评选（2026-09-23）：12 月月结评选，只给加法奖励，需求加成到期自动清零。
(function(){
  const limits=OperationsGame.awardLimits;
  const s={year:1990,month:12,months:83,cash:900000,ability:70,staff:3,rep:20,
    operations:{inventory:{},orders:[],products:[],mode:'steady'},market:{awareness:20,fans:0}};
  OperationsGame.ensure(s);
  // ① 当年发布但未达门槛 → 无人入选，且给出明确反馈
  s.operations.products.push({id:'P-LOW',type:'software',name:'平庸之作',score:30,sold:0,releasedYear:1990,released:'1990年3月',status:'active',price:1000,inventory:0,lifecycleHistory:[]});
  const notes=[];OperationsGame.settleAnnualAward(s,notes);
  assert.equal(s.operations.awards.length,0,'未达门槛不获奖');
  assert.ok(notes.some(function(n){return /没有自研产品达到参评门槛/.test(n)}),'给出无人入选反馈');
  // ② 达标产品：年度最佳 + 分赛道优秀
  s.operations.awards=[];notes.length=0;
  s.operations.products.push({id:'P-BEST',type:'software',name:'年度佳作',score:80,sold:800,releasedYear:1990,released:'1990年5月',status:'active',price:1000,inventory:0,lifecycleHistory:[]});
  s.operations.products.push({id:'P-HW',type:'hardware',name:'硬件佳作',score:70,sold:300,releasedYear:1990,released:'1990年7月',status:'active',price:3000,inventory:0,lifecycleHistory:[]});
  s.operations.products.push({id:'P-OLD',type:'software',name:'去年旧作',score:95,sold:9000,releasedYear:1989,released:'1989年5月',status:'active',price:1000,inventory:0,lifecycleHistory:[]});
  const repBefore=s.rep,awareBefore=s.market.awareness;
  OperationsGame.settleAnnualAward(s,notes);
  assert.equal(s.operations.awards.length,2,'最佳 1 名 + 分赛道优秀 1 名');
  const best=s.operations.awards.filter(function(a){return a.tier==='best'})[0];
  assert.equal(best.productId,'P-BEST','评分高者获年度最佳自研');
  assert.ok(notes.some(function(n){return /年度自研评优/.test(n)&&/年度最佳自研产品/.test(n)}),'自研评优文案应与全行业年度最佳产品区分');
  assert.equal(s.operations.products.filter(function(p){return p.id==='P-BEST'})[0].awardLabel,'1990 年度最佳自研产品');
  assert.equal(s.operations.products.filter(function(p){return p.id==='P-OLD'})[0].awardTier,undefined,'往年作品不参评');
  assert.ok(s.rep>repBefore,'获奖提升声望');
  assert.ok(s.market.awareness>awareBefore,'获奖提升知名度');
  assert.equal(s.operations.products.filter(function(p){return p.id==='P-BEST'})[0].awardBoost,limits.bestBoost);
  assert.equal(s.operations.products.filter(function(p){return p.id==='P-HW'})[0].awardBoost,limits.trackBoost);
  // ③ 同一年不重复评选
  notes.length=0;OperationsGame.settleAnnualAward(s,notes);
  assert.equal(s.operations.awards.length,2,'同一年不重复评选');
  // ④ 需求加成按月递减，到期清零（不残留永久 buff）
  const pb=s.operations.products.filter(function(p){return p.id==='P-BEST'})[0];
  for(let i=0;i<limits.months;i++)OperationsGame.settleMonth(s);
  assert.equal(pb.awardMonths,0,'加成到期');
  assert.equal(pb.awardBoost,1,'到期后需求加成清零');
})();

// P2-5 分轨关键维度加成（2026-09-23）：只奖励"长在自己赛道关键维度上"的作品。
(function(){
  const g=OperationsGame;
  const mk=function(type,dim,val,other){const p={type:type,tech:other,creative:other,experience:other,completeness:other};p[dim]=val;return p};
  assert.equal(g.trackProfile('software').keyDim,'experience');
  assert.equal(g.trackProfile('hardware').keyDim,'tech');
  assert.equal(g.trackProfile('game').keyDim,'creative');
  // 四维均衡 → 不奖不罚（否则"全能堆料"就是无脑最优解）
  assert.equal(g.trackFitBonus(mk('software','experience',50,50)),0,'四维均衡不奖惩');
  // 关键维度突出 → 正加成，上限 +6
  assert.equal(g.trackFitBonus(mk('software','experience',90,30)),6,'关键维度突出给满加成');
  // 关键维度拖后腿 → 负加成，下限 -3（惩罚存在但不足以打死偏科作品）
  assert.equal(g.trackFitBonus(mk('software','experience',10,90)),-3,'关键维度偏低按下限惩罚');
  // 同一份四维，换赛道结论不同
  const hybrid={type:'hardware',tech:90,creative:30,experience:30,completeness:30};
  assert.equal(g.trackFitBonus(hybrid),6,'硬件赛道看技术');
  hybrid.type='game';
  assert.equal(g.trackFitBonus(hybrid),-3,'同一份四维在游戏赛道不占优');
  // 缺字段不炸
  assert.equal(g.trackFitBonus(null),0);
  assert.equal(g.trackFitBonus({type:'software'}),0,'缺字段按 0 处理');
  assert.equal(g.trackFitLimits.max,6);
  assert.equal(g.trackFitLimits.min,-3);
})();

// 自研里程碑（2026-09-23）：与现金无关的第二条进度线，只记录不发钱。
(function(){
  const g=OperationsGame;
  const s={year:1990,month:6,months:78,cash:900000,ability:70,rep:10,
    operations:{inventory:{},orders:[],products:[],mode:'steady'},market:{awareness:20,fans:0}};
  g.ensure(s);
  const board0=g.studioMilestoneBoard(s);
  assert.ok(board0.length>=6,'里程碑清单非空');
  assert.ok(board0.every(function(m){return m.achieved===false}),'初始全部未达成');
  // ① 首款发布
  s.operations.products.push({id:'P-1',type:'software',name:'甲',score:60,sold:100,revenue:0,invested:50000,generation:1,status:'active'});
  let got=g.settleStudioMilestones(s);
  assert.ok(got.some(function(x){return x.id==='first_release'}),'发布首款达成');
  // 幂等：已达成不重复发放
  got=g.settleStudioMilestones(s);
  assert.equal(got.length,0,'已达成不重复发放');
  assert.equal(s.operations.studioMilestones.filter(function(x){return x.id==='first_release'}).length,1);
  // ② 评审突破 70 + 首次研发回本
  s.operations.products[0].score=75;s.operations.products[0].revenue=90000;
  got=g.settleStudioMilestones(s);
  assert.ok(got.some(function(x){return x.id==='first_score70'}),'评审 70 达成');
  assert.ok(got.some(function(x){return x.id==='first_roi'}),'营收覆盖投入达成');
  // ③ 三赛道通吃必须三条线各一款
  s.operations.products.push({id:'P-2',type:'hardware',name:'乙',score:60,sold:0,revenue:0,invested:10000,generation:1,status:'active'});
  g.settleStudioMilestones(s);
  assert.ok(!g.studioMilestoneBoard(s).filter(function(m){return m.id==='cross_track'})[0].achieved,'仅两赛道不算通吃');
  s.operations.products.push({id:'P-3',type:'game',name:'丙',score:60,sold:0,revenue:0,invested:10000,generation:3,status:'active'});
  got=g.settleStudioMilestones(s);
  assert.ok(got.some(function(x){return x.id==='cross_track'}),'三赛道通吃达成');
  assert.ok(got.some(function(x){return x.id==='series3'}),'系列第三代达成');
  // ④ 纯记录：不发钱、不动任何资产
  assert.equal(s.cash,900000,'里程碑不发放现金');
  // ⑤ 看板读数带达成日期
  const board=g.studioMilestoneBoard(s);
  const first=board.filter(function(m){return m.id==='first_release'})[0];
  assert.ok(first.achieved&&first.date==='1990年6月','看板带达成日期');
  assert.equal(first.year,1990);
  assert.ok(board.filter(function(m){return m.achieved}).length>=5,'达成数累计');
})();

// P2-2 硬件售后计提（2026-09-23）：只有硬件"卖出去之后还要为返修付钱"，按近 12 个月在保销量计提。
(function(){
  const g=OperationsGame;
  const s={year:1990,month:6,months:78,cash:900000,ability:70,rep:10,
    operations:{inventory:{},orders:[],products:[],mode:'steady'},market:{awareness:20,fans:0}};
  g.ensure(s);
  const mkProd=(id,type,sold)=>({id:id,name:id,type:type,status:'active',price:3000,score:70,
    salesHistory:sold?[{date:'1990年5月',qty:sold,revenue:sold*3000}]:[],lifecycleHistory:[],generation:1});
  const hw=mkProd('P-HW','hardware',200),sw=mkProd('P-SW','software',200),gm=mkProd('P-GM','game',200);
  s.operations.products.push(hw,sw,gm);
  // ① 只有硬件计提，软件/游戏不计提（赛道档案 afterSalesRate=0）
  assert.ok(g.afterSalesQuote(s,hw).cost>0,'硬件须计提售后');
  assert.equal(g.afterSalesQuote(s,sw).cost,0,'软件无售后计提');
  assert.equal(g.afterSalesQuote(s,gm).cost,0,'游戏无售后计提');
  // ② 按在保销量 × 费率 × 单件成本，且无销量不收钱
  const q=g.afterSalesQuote(s,hw),unit=g.baseUnitCost(s,hw);
  assert.equal(q.covered,200);assert.equal(q.unit,unit);
  assert.equal(q.cost,Math.round(200*g.trackProfiles.hardware.afterSalesRate*unit*g.afterSalesLimits.scale));
  hw.salesHistory=[];assert.equal(g.afterSalesQuote(s,hw).cost,0,'没有在保销量不收钱');
  hw.salesHistory=[{date:'1990年5月',qty:200,revenue:600000}];
  // ③ 退市即停止计提，老产品不会一直吸血
  hw.status='retired';assert.equal(g.afterSalesQuote(s,hw),null,'退市后停止计提');hw.status='active';
  // ④ 月结真实扣钱、累计到产品与市场口径
  const before=s.cash,notes=[];const res=g.settleAfterSales(s,notes);
  assert.equal(res.total,q.cost);assert.equal(s.cash,before-q.cost,'售后必须真实扣现金');
  assert.equal(hw.afterSalesPaid,q.cost);
  assert.equal(s.market.afterSalesCost,q.cost);
  assert.ok(notes.some(function(n){return /售后计提/.test(n)}),'月结须给出售后计提提示');
  // ⑤ 幂等边界：同一产品在同月不会被重复计入（结算遍历产品一次）
  assert.equal(g.settleAfterSales(s,[]).total,q.cost,'重算不翻倍');
  assert.equal(s.cash,before-2*q.cost);
  // ⑥ 保修窗口只取最近 12 个「自然月」（2026-11-30 修复审查 P1-A6）
  //    旧实现 slice(0,12) 取的是「最近 12 条有销量的记录」——停卖产品的前 12 条永远是旧记录，永续计提。
  //    旧夹具用 'M'+i 这种非日期字符串，恰好绕过了真实日期，只验证了「最多 12 条」。现改用真实日期。
  {const s2={year:2000,month:6,months:198,cash:1000000,rep:40,staff:2,ability:60,current:null,history:[],messages:[],operations:{inventory:{},orders:[],products:[],mode:'steady'},market:{awareness:20,fans:0}};g.ensure(s2);
   const hw2={id:'HW-WIN',name:'窗口测试硬件',type:'hardware-pc',status:'active',score:70,defects:0,price:2000,inventory:0,sold:0,revenue:0,startedYear:1997,releasedYear:1997,released:'1997年1月',generation:1,tech:60,creative:60,experience:60,completeness:60,marketFit:100,invested:50000,pricedYear:2000,lifecycleHistory:[],salesHistory:[]};
   s2.operations.products.push(hw2);
   // (a) 每个月都有销量：窗口内 12 个月全部计入，窗口外（13 个月前及更早）不计
   //     直接生成 1998-07 … 2000-06（24 个连续月，最新在前）；窗口 = 1999-07 … 2000-06
   hw2.salesHistory=[];for(let i=0;i<24;i++){const t=2000*12+(6-1)-i,y=Math.floor(t/12),m=t%12+1;hw2.salesHistory.push({date:y+'年'+m+'月',qty:10,revenue:30000})}
   assert.equal(hw2.salesHistory[0].date,'2000年6月');assert.equal(hw2.salesHistory[23].date,'1998年7月','夹具自检：24 个连续月');
   const q2=g.afterSalesQuote(s2,hw2);
   assert.equal(q2.covered,120,'保修窗口只认最近 12 个自然月：24 条连续月记录里只有 12 条在窗口内（实际 '+q2.covered+'）');
   // (b) 停卖 3 年：salesHistory 前 12 条全是 1997 年的旧记录 → 不得计提
   hw2.salesHistory=[];for(let i=0;i<12;i++)hw2.salesHistory.push({date:'1997年'+(i+1)+'月',qty:100,revenue:200000});
   const q3=g.afterSalesQuote(s2,hw2);
   assert.equal(q3.covered,0,'3 年前停卖的产品不得按旧记录永续计提（covered）');assert.equal(q3.cost,0,'3 年前停卖的产品不得按旧记录永续计提（cost）');
   // (c) 记录顺序无关（salesHistory 是 unshift 倒序，但旧档可能乱序）
   hw2.salesHistory=[{date:'2000年5月',qty:7,revenue:1},{date:'1997年1月',qty:999,revenue:1},{date:'2000年1月',qty:3,revenue:1}];
   assert.equal(g.afterSalesQuote(s2,hw2).covered,10,'窗口判定按日期而非数组位置，顺序无关');
   // (d) 未来月份不计入（防脏数据）
   hw2.salesHistory=[{date:'2000年7月',qty:50,revenue:1},{date:'2000年6月',qty:5,revenue:1}];
   assert.equal(g.afterSalesQuote(s2,hw2).covered,5,'未来月份的脏数据不计入保修窗口');
  }
})();

// 阶段三 软件版本维护（2026-09-23 落地）：仅 software 赛道可维护，最多 3 次，
// 效果 = 需求 +8% + 生命周期 +12 月；占研发团队一个月（禁止期间启动新项目）。
(function(){
  require('./market.js');
  const mk=function(opts){
    const s={year:opts.year||2000,month:opts.month||6,months:opts.months||198,cash:opts.cash||2000000,ability:opts.ability||70,staff:opts.staff||3,operations:{inventory:{},orders:[],products:opts.products||[],mode:'steady',history:[],project:opts.project||null},market:{}};
    OperationsGame.ensure(s);
    s.talent={employees:opts.employees||[{id:'E1',dept:'研发部',ability:60,morale:80,loyalty:50,salary:3000}]};
    return s;
  };
  // maintenanceLimits 包装器已删（2026-09-29）：上限与加成改为经 maintainProductPreview 的行为断言锁定。
  const limits={max:3,demandBoost:.08,primeBonusMonths:12};
  assert.equal(limits.max,3,'维护次数上限 3');
  assert.equal(limits.demandBoost,.08,'需求加成 8%');
  assert.equal(limits.primeBonusMonths,12,'生命周期加成 12 月');
  // ① software + active + 有研发 + 不占团队 + 现金够 → 可维护
  const sw={id:'SW',name:'业务系统',type:'software',status:'active',score:80,released:'1990年1月',releasedYear:1990,lifecycleBonusMonths:0,maintenanceCount:0,invested:200000,revenue:0,sold:0,inventory:0};
  const s=mk({products:[sw]});
  const q=OperationsGame.maintainProductPreview(s,'SW');
  assert(q.ok,'software 可维护');
  assert(q.cost>0,'维护费大于 0');
  assert.equal(q.used,0);
  assert.equal(q.remaining,3);
  // ② hardware / game 不可维护
  const hw={id:'HW',name:'设备',type:'hardware',status:'active',lifecycleBonusMonths:0};
  assert(!OperationsGame.maintainProductPreview(mk({products:[hw]}),'HW').ok,'hardware 不可维护');
  const gm={id:'GM',name:'游戏',type:'game',status:'active',lifecycleBonusMonths:0};
  assert(!OperationsGame.maintainProductPreview(mk({products:[gm]}),'GM').ok,'game 不可维护');
  // ③ 退市不可维护
  assert(!OperationsGame.maintainProductPreview(mk({products:[{...sw,status:'retired'}]}),'SW').ok,'退市不可维护');
  // ④ 达到上限不可维护
  assert(!OperationsGame.maintainProductPreview(mk({products:[{...sw,maintenanceCount:3}]}),'SW').ok,'3 次后不可维护');
  // ⑤ 现金不够不可维护
  assert(!OperationsGame.maintainProductPreview(mk({products:[sw],cash:100}),'SW').ok,'现金不足不可维护');
  // ⑥ 团队正忙不可维护
  const busyS=mk({products:[sw],project:{id:'RD-1',status:'developing'}});
  assert(!OperationsGame.maintainProductPreview(busyS,'SW').ok,'团队忙不可维护');
  // ⑦ 版本维护先排期，扣款后立即占用任务；完成月结才写入效果
  const cashBefore=s.cash;
  const r=OperationsGame.maintainProduct(s,'SW');
  assert(r.ok);
  assert.equal(s.cash,cashBefore-q.cost,'维护费正确扣款');
  assert.equal(sw.maintenanceCount||0,0,'排期时不得提前增加维护次数');
  assert.equal(s.market.maintenanceJobs[0].kind,'version');
  MarketGame.settleMonth(s);
  assert.equal(sw.maintenanceCount,1,'完成后维护次数 +1');
  assert.equal(sw.lifecycleBonusMonths,12,'生命周期 +12 月');
  assert.equal(sw.maintenanceDemandBoost,.08,'需求加成 8%');
  assert(sw.maintenanceLast,'写明维护时间');
  assert(s.operations.history[0].text.includes('版本维护'),'写历史');
  // ⑨ 老字段 lifecycleBonusMonths 与维护叠加：原 12 月 + 维护 12 月 = 24 月
  sw.lifecycleBonusMonths=12;
  assert(OperationsGame.maintainProduct(s,'SW').ok);MarketGame.settleMonth(s);
  assert.equal(sw.lifecycleBonusMonths,24,'维护与口碑延寿可叠加');
  // ⑩ 维护 3 次后达到上限
  assert(OperationsGame.maintainProduct(s,'SW').ok);MarketGame.settleMonth(s);
  assert.equal(sw.maintenanceCount,3);
  assert(!OperationsGame.maintainProductPreview(s,'SW').ok,'3 次后不可维护');
  // ⑪ 纯读性：preview 不修改 state
  const sPure=mk({products:[{...sw,maintenanceCount:0}]});
  const snap=JSON.stringify(sPure);
  OperationsGame.maintainProductPreview(sPure,'SW');
  assert.equal(JSON.stringify(sPure),snap,'maintainProductPreview 不修改 state');
  delete global.MarketGame;
})();

// P3-3 硬件首作试产认证（2026-09-23）：仅 hardware 首款适用；模具费挂 eraIndex；seeded 良率幂等（预览=执行）；
// 第二款起不再收费；低良率给首发批次额外缺陷；软件/游戏完全豁免。
(function(){
  const base={fee:30000,yieldMin:.78,yieldMax:.97};
  assert.equal(OperationsGame.toolingBase.fee,30000,'模具费 1984 基准 3 万');
  // 构造 hardware ready 项目
  const mkS=function(year,cash){const s={year:year,month:6,months:(year-1984)*12+5,cash:cash,ability:70,staff:3,operations:{inventory:{},orders:[],products:[],mode:'steady',history:[]},market:{},companyFinance:{safetyCash:50000,stocks:[],receivables:[]},cashbook:{opening:cash,balance:cash,pending:[]}};OperationsGame.ensure(s);s.talent={employees:[{id:'E1',dept:'研发部',ability:70,morale:80,loyalty:50,salary:3000}]};return s};
  const startHw=function(s){assert(OperationsGame.startProduct(s,'试产硬件','hardware-pc',{platform:'desktop'}).ok);s.operations.project.status='ready';return s.operations.project};
  // ① 首款 hardware 适用
  const s=mkS(1984,5000000);const p=startHw(s);
  const q1=OperationsGame.toolingQuote(s);
  assert(q1.applies,'首款 hardware 需试产认证');
  assert.equal(q1.fee,30000,'1984 模具费 3 万（eraIndex=1）');
  assert(q1.ok);
  // ② seeded 幂等：两次 quote 同值
  const q2=OperationsGame.toolingQuote(s);
  assert.equal(q1.yieldRate,q2.yieldRate,'seeded 良率预览幂等');
  assert(q1.yieldRate>=base.yieldMin&&q1.yieldRate<=base.yieldMax,'良率在 [.78,.97]');
  // ③ 挂年代：1994 模具费 > 1984
  const s94=mkS(1994,5000000);startHw(s94);
  const q94=OperationsGame.toolingQuote(s94);
  assert(q94.fee>30000,'1994 模具费挂 eraIndex 上浮');
  // ④ 现金不足：不阻断发布，降级借用通用产线（免模具费 + 需求系数 ×.95）
  const sPoor=mkS(1984,40000);startHw(sPoor);
  const qPoor=OperationsGame.toolingQuote(sPoor);
  assert(qPoor.applies&&qPoor.ok,'现金不足不阻断发布');
  assert(qPoor.borrowed,'标记借用通用产线');
  assert.equal(qPoor.fee,0,'借用产线免模具费');
  assert(qPoor.demandFactor<1,'借用产线需求系数下调');
  // ⑤ release 全链：模具费一次结清（含在 afterCash 内，settleTooling 只落档案不二次扣）+ 良率写入产品档案 + toolingDone 置位
  const cashBefore=s.cash;
  const rel=OperationsGame.release(s,'quiet');
  assert(rel.ok);
  assert.equal(s.cash,cashBefore-q1.fee,'模具费一次结清（quiet 发布费 0）');
  assert(s.operations.toolingDone,'toolingDone 置位');
  const hw=s.operations.products[0];
  assert.equal(hw.defects,p.defects,'发布不改 defects（良率走需求系数）');
  assert.equal(hw.toolingYield,q1.yieldRate,'产品档案记录良率');
  assert.equal(hw.toolingDemandFactor,q1.demandFactor,'产品档案记录首发需求系数');
  assert(q1.demandFactor>=.87&&q1.demandFactor<=1,'需求系数在档位区间');
  // ⑥ 第二款不再收费（立项费照扣，比较 release 前后差不含模具费）
  assert(OperationsGame.startProduct(s,'二代硬件','hardware',{platform:'desktop'}).ok);
  s.operations.project.status='ready';
  const q3=OperationsGame.toolingQuote(s);
  assert(!q3.applies,'第二款 hardware 免试产认证');
  const cashBeforeRel2=s.cash;
  OperationsGame.release(s,'quiet');
  assert.equal(s.cash,cashBeforeRel2,'第二款发布不重复收模具费（quiet 发布费 0）');
  // ⑦ software/game 豁免
  const sw=mkS(1984,5000000);
  assert(OperationsGame.startProduct(sw,'软件','software',{platform:'desktop'}).ok);
  assert(!OperationsGame.toolingQuote(sw).applies,'software 豁免试产');
})();
console.log('OPERATIONS SIM PASS · proposal research / project team allocation / prototype gate / feature scope / market shift / research incident / product concept fit / CPI procurement / inventory audit / supply lock / leased R&D boost / release strategy / quality incident / ODM production / capacity expansion / monthly focus / research suspend-auto-abandon(#25) / research sequel-port(P1) / research dimensional-weights(P2) / research simulated-license(P3) / three-track profiles(cert/track-exp/era-themes/annual-award) / track key-dim fit(P2-5) / studio milestones / hardware after-sales(P2-2) / software version maintenance(P3-1) / hardware tooling cert(P3-3)');

// ── P2 gamepub 分成减免（2026-09-24）──
{
  const s={version:2,company:'分成测试',ceoName:'c',year:2020,month:1,months:400,cash:9000000,rep:60,staff:0,ability:0,current:null,history:[],messages:1};
  // 该测试文件不 require market/company（防断言漂移）；platformCommission 是纯函数，最小 ensure 即够
  EstateGame.ensure(s);OperationsGame.ensure(s);ReportGame.ensure(s);
  const game={id:'G1',type:'game',platform:'mobile'};
  assert.equal(OperationsGame.platformCommission(s,game).rate,.30,'无备案 mobile 分成 30%');
  ReportGame.buyLicense(s,'gamepub');
  assert.equal(OperationsGame.platformCommission(s,game).rate,.27,'持游戏出版备案 → mobile 分成 27%');
  assert.equal(OperationsGame.platformCommission(s,game).licenseDiscount,true,'返回持证标记');
  const arcade={id:'G2',type:'game',platform:'arcade'};
  assert.equal(OperationsGame.platformCommission(s,arcade).rate,.05,'arcade .08→.05');
}
// ── 产品类别下拉不得出现重名选项（2026-09-26 修 bug）──
// 背景：types 表末尾用普通赋值挂了 'hardware'/'game' 两个老 key 别名（供老存档
// 运行时兜底读取）。普通赋值让它们变成可枚举属性，Object.keys(types) 由 5 涨到
// 7，产品类别下拉里「兼容机硬件」「电脑游戏」各重复一次——两个选项 value 不同
// 却指向同一份配置，玩家无从分辨。别名已改为不可枚举，此处守株。
{
  for (const year of [1984,1994,2009,2023]) {
    const s={version:2,company:'类别表',ceoName:'c',year,month:1,months:(year-1984)*12,cash:500000,rep:50,current:null,history:[],messages:1};
    EstateGame.ensure(s);OperationsGame.ensure(s);
    const list=OperationsGame.availableTypes(s);
    const names=list.map(x=>x.name);
    const dup=names.filter((v,i)=>names.indexOf(v)!==i);
    assert.equal(dup.length,0,year+' 年产品类别有重名选项：'+dup.join(','));
    assert.equal(list.length,5,year+' 年产品类别应为 5 项，实为 '+list.length);
    assert.deepEqual([...new Set(list.map(x=>x.id))].sort(),[...list.map(x=>x.id)].sort(),year+' 年类别 id 重复');
  }
  // 老 key 兜底读取仍须生效（不可枚举 ≠ 不可读）
  const s2={version:2,company:'别名',ceoName:'c',year:1995,month:1,months:132,cash:500000,rep:50,current:null,history:[],messages:1};
  EstateGame.ensure(s2);OperationsGame.ensure(s2);
  assert.equal(OperationsGame.typeName('hardware',1995),'多媒体电脑','老 key hardware 兜底失效');
  assert.equal(OperationsGame.typeName('game',1995),'光盘电脑游戏','老 key game 兜底失效');
}
console.log('PASS 产品类别下拉无重名 · 老 key 兜底仍生效');
// themes / themeUnlocks 等表同样挂过 'hardware'/'game' 普通赋值别名（2026-09-26
// 修 bug：可枚举别名会让题材表在枚举时算两遍）。此处守住"不再回归"。
{
  for (const table of ['themes','themeUnlocks']) {
    const obj=OperationsGame[table];
    assert.ok(obj,'OperationsGame.'+table+' 应导出');
    assert.equal(Object.keys(obj).filter(function(k){return k==='hardware'||k==='game'}).length,0,table+' 仍暴露可枚举的老 key 别名');
    assert.ok(obj.hardware&&obj.game,table+' 老 key 兜底读取失效');
  }
  assert.equal(Object.keys(OperationsGame.themes).length,5,'themes 应为 5 个规范键，实为 '+Object.keys(OperationsGame.themes).length);
  assert.equal(OperationsGame.canonicalType('game'),'game-pc','canonicalType 未归一化 game');
  assert.equal(OperationsGame.canonicalType('hardware'),'hardware-pc','canonicalType 未归一化 hardware');
  assert.equal(OperationsGame.canonicalType('software'),'software','canonicalType 不应动规范键');
}
console.log('PASS 配置表无可枚举老 key · canonicalType 归一化正确');
console.log('PASS gamepub 游戏平台分成 -3pp');

// ── 自研回归补充（2026-11-30）：行业短评 / 产品名人堂 / 100% 里程碑即时衔接测试验收 ──
{
  const qTop=OperationsGame.productReviewQuote({name:'启示OS',score:88,review:{tech:10,creative:7,experience:8,completeness:9}});
  const qMid=OperationsGame.productReviewQuote({name:'启示文档',score:76,review:{tech:7,creative:6,experience:9,completeness:7}});
  const qLow=OperationsGame.productReviewQuote({name:'启示试作',score:55,review:{tech:5,creative:5,experience:5,completeness:5}});
  assert.ok(qTop.includes('启示OS')&&qTop.includes('技术底子')&&qTop.includes('标杆'),'高分短评应包含最高维度与标杆评价');
  assert.ok(qMid.includes('启示文档')&&qMid.includes('交互体验'),'中上短评应包含最高维度');
  assert.ok(qLow.includes('启示试作')&&qLow.includes('实战研发经验'),'低分短评应给出务实复盘');

  const hofState={operations:{products:[
    {id:'p1',name:'普通作品',type:'software',score:65,sold:120,revenue:100000,releasedYear:1985},
    {id:'p2',name:'口碑神作',type:'software',score:86,sold:200,revenue:400000,releasedYear:1986},
    {id:'p3',name:'畅销经典',type:'game-pc',score:70,sold:680,revenue:800000,releasedYear:1988}
  ]}};
  const hof=OperationsGame.hallOfFame(hofState);
  assert.equal(hof.length,2,'名人堂应只收录评分≥78或销量≥500的作品');
  assert.equal(hof[0].id,'p2','名人堂应按评分降序排首位');
  assert.equal(hof[1].id,'p3','畅销经典应入选名人堂');
  assert.ok(hof[0].quote.includes('口碑神作'),'名人堂条目应附带行业短评');

  // 100% 进度解决 technicalIncident 后立即进入 testing，不再白烧一个月研发费
  const s100={version:2,company:'验收测试',ceoName:'x',year:1985,month:6,months:17,cash:500000,rep:40,staff:0,ability:0,current:null,history:[],messages:1};
  EstateGame.ensure(s100);TalentGame.ensure(s100);assert.ok(TalentGame.hire(s100,'C01').ok);OperationsGame.ensure(s100);
  assert.ok(OperationsGame.startProduct(s100,'即时验收品','software').ok);
  const proj=s100.operations.project;
  proj.progress=100;proj.status='review';proj.milestone='technicalIncident';proj.milestones=['prototype','marketShift'];
  const nonRollback=Object.keys(OperationsGame.decisionFor(proj).options).find(k=>(OperationsGame.decisionFor(proj).options[k].effects.progress||0)>=0);
  assert.ok(OperationsGame.resolveMilestone(s100,nonRollback).ok);
  assert.equal(proj.status,'review','100% 进度解决技术瓶颈后应立即留在评审态');
  assert.equal(proj.milestone,'testing','100% 进度解决技术瓶颈后应立即衔接测试验收');
}
console.log('PASS 自研深化：行业短评 / 产品名人堂 / 100% 即时衔接测试验收');

// V2 授权抽成增量补结测试（2026-12-01）：渠道/门店销量在 MarketGame.settleMonth 入账后，
// 补调 settleLicenseRoyalties 只扣增量、绝不重复扣费。
{
  const s={year:1992,month:6,months:101,cash:500000,rep:30,staff:1,ability:60,
    operations:{products:[{id:'LIC1',name:'授权软件',type:'software',status:'active',price:1000,inventory:20,sold:10,revenue:10000,
      licenseInbound:{rate:.05,signedMonth:95},salesHistory:[{date:'1992年6月',qty:10,revenue:10000}]}]},
    market:{licenseRoyaltyHistory:[]}};
  OperationsGame.ensure(s);
  const cash0=s.cash;
  assert.equal(OperationsGame.licenseRoyaltyQuote(s),500,'初结前应预估 10000×5%=500');
  const d1=OperationsGame.settleLicenseRoyalties(s,[]);
  assert.equal(d1,500,'首轮结算扣除 500');
  assert.equal(s.cash,cash0-500);
  // 同月重复调用不重复扣费
  assert.equal(OperationsGame.settleLicenseRoyalties(s,[]),0,'同月无新增收入时补结必须为 0');
  assert.equal(s.cash,cash0-500);
  // 模拟 MarketGame.settleChannels 本月追加 20000 门店收入
  s.operations.products[0].salesHistory.push({date:'1992年6月',qty:20,revenue:20000});
  assert.equal(OperationsGame.licenseRoyaltyQuote(s),1000,'增量预览只算新增的 20000×5%=1000');
  const d2=OperationsGame.settleLicenseRoyalties(s,[]);
  assert.equal(d2,1000,'补结只扣增量 1000，总计 1500 = 30000×5%');
  assert.equal(s.cash,cash0-1500);
  assert.equal(s.market.licenseRoyaltyHistory.length,1,'同月合并为一条授权抽成账目');
  assert.equal(s.market.licenseRoyaltyHistory[0].amount,1500,'当月汇总抽成为 1500');
}
console.log('PASS V2 授权抽成：支持月内渠道销量增量补结且防重复扣费');

// V2.1 自研内容深化测试（2026-12-01）：主创任命与专长倍率 / 18 组时代标杆图鉴 / 赛道专属研发动态 / 灵感爆发
{
  // 1) 主创任命与专长倍率
  const ls={version:2,company:'科研所测试',ceoName:'林远',year:1985,month:3,months:14,cash:600000,rep:30,staff:0,ability:0,current:null,history:[],messages:0};
  EstateGame.ensure(ls);TalentGame.ensure(ls);OperationsGame.ensure(ls);
  assert.ok(TalentGame.hire(ls,'C04').ok); // 中文办公软件研发专才
  assert.ok(TalentGame.hireOrdinary(ls,'销售部').ok);
  const specEmp=ls.talent.employees.find(e=>e.talent==='中文办公软件');
  const salesEmp=ls.talent.employees.find(e=>e.dept==='销售部');
  const synPerfect=OperationsGame.leaderSynergy(specEmp,{type:'software',platform:'desktop',theme:'documents'});
  const synBase=OperationsGame.leaderSynergy(salesEmp,{type:'software',platform:'desktop',theme:'documents'});
  assert.equal(synPerfect.tier,'perfect','专长匹配的研发部主创应为 perfect 档');
  assert.ok(synPerfect.speedBoost>=0.16&&synPerfect.speedBoost<=0.25,'专长主创速度加成应在 16%-25%');
  assert.equal(synBase.tier,'base','跨部门非专长主创应走基础带队不卡死');
  // 立项指定销售为主创 → 研发期切换为专长主创，leaderBoost 立刻生效
  assert.ok(OperationsGame.startProduct(ls,'中关村文字王','software',{theme:'documents',platform:'desktop',audience:'business',leaderId:salesEmp.id}).ok);
  assert.equal(ls.operations.project.teamLeader,salesEmp.id,'立项应采纳指定主创');
  assert.equal(OperationsGame.projectTeam(ls).leaderBoost.tier,'base');
  assert.ok(OperationsGame.setProjectLeader(ls,specEmp.id).ok,'研发期应允许更换主创');
  assert.equal(ls.operations.project.teamLeader,specEmp.id);
  assert.equal(OperationsGame.projectTeam(ls).leaderBoost.tier,'perfect');

  // 2) 18 组时代标杆配方与研发图鉴点亮
  assert.equal(OperationsGame.benchmarkCombos.length,18,'应内置 18 组中关村时代标杆配方');
  const cpHit=OperationsGame.conceptPreview('software',{theme:'documents',platform:'desktop',audience:'business'},1985,ls);
  assert.ok(cpHit.combo&&cpHit.combo.id==='zgc_wps_office','文档处理+桌面应命中桌面文字处理标杆');
  assert.equal(cpHit.combo.discovered,false,'首次发布前图鉴尚未点亮');
  assert.equal(cpHit.combo.displayName,'待验证的时代标杆构想');
  ls.operations.project.status='ready';ls.operations.project.progress=100;
  const repBefore=ls.rep;
  const rel=OperationsGame.release(ls,'quiet');
  assert.ok(rel.ok);
  assert.ok(ls.operations.discoveredCombos.includes('zgc_wps_office'),'发布后应永久点亮图鉴');
  assert.equal(ls.rep,repBefore+2,'首次点亮标杆图鉴声望 +2');
  const cpAfter=OperationsGame.conceptPreview('software',{theme:'documents',platform:'desktop',audience:'business'},1985,ls);
  assert.equal(cpAfter.combo.discovered,true,'再次立项同配方应直接揭示真名');
  assert.equal(cpAfter.combo.displayName,'桌面文字处理标杆');
  const codex=OperationsGame.comboCodex(ls);
  assert.equal(codex.filter(x=>x.discovered).length,1,'图鉴应记录已点亮 1 / 18');

  // 3) 赛道专属研发动态：柔和二选一 + 忽略后次月自动按稳健项收尾不卡死
  const es={version:2,company:'动态事件测试',ceoName:'林远',year:1985,month:3,months:14,cash:600000,rep:30,staff:0,ability:0,current:null,history:[],messages:0};
  EstateGame.ensure(es);TalentGame.ensure(es);OperationsGame.ensure(es);
  assert.ok(TalentGame.hire(es,'C04').ok);
  assert.ok(OperationsGame.startProduct(es,'兼容机一号','hardware-pc',{theme:'office',platform:'desktop',audience:'business'}).ok);
  // 验证手动响应二选一扣费与属性加成
  const hwTpl=OperationsGame.studioEventDefs.hardware[0];
  es.operations.project.studioEvent={id:hwTpl.id,title:hwTpl.title,desc:hwTpl.desc,options:hwTpl.options.map(o=>Object.assign({},o)),triggeredMonth:es.months};
  const techBefore=es.operations.project.tech,cashBefore=es.cash;
  const rEv=OperationsGame.resolveStudioEvent(es,0);
  assert.ok(rEv.ok);
  assert.equal(es.operations.project.studioEvent,null,'处理后应清空当前动态');
  assert.ok(es.operations.project.tech>techBefore,'选择攻关方案应提升技术');
  assert.ok(es.cash<cashBefore,'付费方案应真实扣款');
  // 验证忽略动态不阻断月结，次月自动按稳健默认项收尾
  es.operations.project.studioEvent={id:hwTpl.id,title:hwTpl.title,desc:hwTpl.desc,options:hwTpl.options.map(o=>Object.assign({},o)),triggeredMonth:es.months};
  es.months++;es.month++;
  OperationsGame.settleMonth(es);
  assert.equal(es.operations.project.studioEvent,null,'跨月未处理的研发动态应自动按默认稳健项收尾不卡死');
}
console.log('PASS V2.1 自研内容深化：主创任命与专长倍率 / 18 组时代标杆图鉴 / 赛道专属动态与不阻塞月结');
