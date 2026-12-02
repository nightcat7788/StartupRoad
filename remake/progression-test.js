const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const context={window:{}};vm.createContext(context);vm.runInContext(fs.readFileSync(__dirname+'/cash.js','utf8'),context);vm.runInContext(fs.readFileSync(__dirname+'/progression.js','utf8'),context);
const ProgressionGame=context.window.ProgressionGame;
function state(){return {company:'启示科技',year:1984,month:1,months:0,cash:100000,rep:40,ability:75,staff:8,history:[],estate:{lots:[]},operations:{products:[]},market:{share:12,totalRevenue:0,agencies:[]},companyFinance:{stocks:[]},report:{annual:[]}}}
assert.deepEqual([1985,1994,2009,2025,2026].map(function(y){var c=ProgressionGame.climate(y);return [c.cpi,c.status]}),[[9.3,'official'],[24.1,'official'],[-.7,'official'],[0,'official'],[.9,'provisional']]);assert.equal(ProgressionGame.climate(1984).metric,'商品零售价格');assert.equal(ProgressionGame.dataSources.length,14);assert.equal(ProgressionGame.purchaseMultiplier(state()),1.028);
let eventState=state();eventState.market.share=0;ProgressionGame.ensure(eventState);assert.equal(eventState.progression.economy.pending.id,'market-birth');const rep=eventState.rep;assert(ProgressionGame.resolveEvent(eventState,'promote').ok);assert.equal(eventState.rep,rep+2);assert.equal(eventState.market.share,0);assert.match(eventState.progression.economy.history[0].effect,/未销售时无份额奖励/);assert.equal(eventState.progression.economy.history[0].kind,'历史节点');
const soldEvent=state();soldEvent.market.totalRevenue=100000;ProgressionGame.ensure(soldEvent);assert(ProgressionGame.resolveEvent(soldEvent,'promote').ok);assert.equal(soldEvent.market.share,13);
let trialZone=state();trialZone.year=1988;trialZone.month=5;ProgressionGame.ensure(trialZone);assert.equal(trialZone.progression.economy.pending.id,'trial-zone');let sciencePark=state();sciencePark.year=1999;sciencePark.month=6;ProgressionGame.ensure(sciencePark);assert.equal(sciencePark.progression.economy.pending.id,'science-park');
let lockState=state();ProgressionGame.ensure(lockState);assert(ProgressionGame.resolveEvent(lockState,'stock').ok);assert.equal(ProgressionGame.purchaseMultiplier(lockState),1);assert.equal(lockState.progression.economy.supplyLockMonths,3);ProgressionGame.settleEconomy(lockState);assert.equal(lockState.progression.economy.supplyLockMonths,2);
// 世界效果：触发即生效、叠加时代气候并钳制、按月衰减归零（世界圣经第五节）
let southern=state();southern.year=1992;southern.month=2;ProgressionGame.ensure(southern);
assert.equal(southern.progression.economy.worldEffects.length,1);
assert.equal(ProgressionGame.demandEffect(southern),4,'南方谈话：气候 +2 叠加世界效果 +2');
assert.equal(ProgressionGame.marketSentiment(southern),2);
assert(ProgressionGame.resolveEvent(southern,'steady').ok);
for(let i=0;i<18;i++)ProgressionGame.settleEconomy(southern);
assert.equal(southern.progression.economy.worldEffects.length,0,'世界效果 18 个月后衰减归零');
let crash=state();crash.year=2008;crash.month=10;ProgressionGame.ensure(crash);
assert.equal(ProgressionGame.demandEffect(crash),-6,'金融危机：气候 -3 叠加世界效果 -3 并钳制下限');
assert.equal(ProgressionGame.marketSentiment(crash),-3);
const crashOptions=ProgressionGame.eventOptions(crash);
assert(crashOptions.conserve&&crashOptions.steady&&crashOptions.expand,'危机事件必须有定制应对且保留观望');
assert(ProgressionGame.resolveEvent(crash,'conserve').ok);
assert.equal(crash.progression.economy.moraleShieldMonths,3);
let trade=state();trade.year=2018;trade.month=7;ProgressionGame.ensure(trade);
assert.equal(ProgressionGame.purchaseMultiplier(trade),1.021+2/100,'贸易争端：结构性采购压力叠加 CPI');
assert(ProgressionGame.resolveEvent(trade,'local').ok);
assert.equal(trade.progression.economy.supplyLockMonths,6);
assert.equal(ProgressionGame.purchaseMultiplier(trade),1+2/100,'供应锁价豁免 CPI 但不能豁免结构性采购压力');
let sars=state();sars.year=2003;sars.month=4;sars.cash=100000;ProgressionGame.ensure(sars);
assert(ProgressionGame.resolveEvent(sars,'online').ok);
assert.equal(sars.progression.economy.worldEffects.length,2,'应对型事件应追加对冲效果');
assert.equal(ProgressionGame.demandEffect(sars),0-2+1,'线上转型对冲部分疫情冲击');
let macroState=state();macroState.talent={employees:[{morale:70}]};ProgressionGame.ensure(macroState);assert(ProgressionGame.applyMacro(macroState,'allowance').ok);assert.equal(macroState.talent.employees[0].morale,76);assert.equal(ProgressionGame.moralePenalty(macroState),0);assert(!ProgressionGame.applyMacro(macroState,'lock').ok);
context.window.MarketGame={signAgency(s,id){var discount=Number(s.progression&&s.progression.origin&&s.progression.origin.agencyDiscount)||1;var fee=Math.round(12000*(discount>0&&discount<1?discount:1));s.market.agencies.push({id,signFee:fee});s.cash-=fee;return {ok:true}}};context.window.TalentGame={ensure(s){s.staff=s.talent.employees.length;s.ability=Math.round(s.talent.employees.reduce((n,x)=>n+x.ability,0)/s.staff);return s}};context.window.CompanyGame={borrow(s,amount,term){s.cash+=amount;s.companyFinance.loan={amount,remaining:amount,term,monthsLeft:term,rate:.078,principalPart:Math.ceil(amount/term),payment:0,nextPayment:0};return {ok:true}}};
let channel=state();channel.talent={employees:[]};ProgressionGame.applyOrigin(channel,'trader');assert.equal(channel.cash,960000);assert.equal(channel.market.agencies.length,0,'任何出身开局都不应自动签约代理');assert.equal(channel.progression.origin.id,'trader');
assert.equal(ProgressionGame.origin('trader').agencyDiscount,.8,'trader 应带 8 折渠道折扣');
assert.equal(ProgressionGame.origin('returnee').agencyDiscount,undefined,'归国投资者无渠道折扣');
assert.equal(ProgressionGame.origin('scholar').agencyDiscount,undefined,'技术型无渠道折扣');
let traderBuy=state();traderBuy.talent={employees:[]};ProgressionGame.applyOrigin(traderBuy,'trader');const traderBefore=traderBuy.cash;context.window.MarketGame.signAgency(traderBuy,'keyboard');assert.equal(traderBuy.cash,traderBefore-Math.round(12000*.8),'trader 应享 8 折渠道签约费');
assert.equal(traderBuy.market.agencies[0].signFee,Math.round(12000*.8),'签约快照应保存折扣后金额');
let returneeBuy=state();returneeBuy.talent={employees:[]};ProgressionGame.applyOrigin(returneeBuy,'returnee');const returneeBefore=returneeBuy.cash;context.window.MarketGame.signAgency(returneeBuy,'keyboard');assert.equal(returneeBuy.cash,returneeBefore-12000,'归国投资者按原价扣费');
let technical=state();technical.staff=0;technical.ability=0;technical.talent={employees:[],candidates:[{dept:'研发部',ability:80},{dept:'销售部',ability:70}]};ProgressionGame.applyOrigin(technical,'scholar');assert.equal(technical.staff,0);assert.equal(technical.talent.candidates[0].ability,88);assert.equal(technical.talent.candidates[1].ability,70);assert.equal(technical.rep,25);let leveraged=state();leveraged.talent={employees:[]};ProgressionGame.applyOrigin(leveraged,'veteran');assert.equal(leveraged.cash,1100000);assert.equal(leveraged.companyFinance.loan.remaining,150000);assert.equal(leveraged.companyFinance.loan.rate,.15);
let loss=state();ProgressionGame.ensure(loss);assert.equal(ProgressionGame.evaluate(loss,['薪资支付失败']),null);assert.equal(ProgressionGame.evaluate(loss,['贷款还款失败']),null);assert.equal(ProgressionGame.evaluate(loss,['薪资支付失败']).outcome,'loss');
let win=state();win.year=2027;win.months=516;win.cash=2500000;win.rep=88;win.ability=90;win.staff=18;win.market.share=28;win.market.totalRevenue=1200000;win.operations.products=[{inventory:10,price:2000}];win.report.annual=[{playerAwards:2}];
assert.equal(ProgressionGame.evaluate(win,[]),null,'#23 2026 不是终点：2027 不再终局，evaluate 返回 null 让游戏继续');
assert.equal(win.progression.result.outcome,'win','跨过 2026 仍打 win 里程碑标记');
assert.equal(win.progression.reached2027,true,'已标记 reached2027');
assert.equal(win.progression.ended,false,'未终局');
assert(win.progression.result.score>=70,'win 计分正常');
assert(ProgressionGame.continueSandbox(win),'win 标记仍可进入沙盒');
assert.equal(ProgressionGame.evaluate(win,[]),null,'reached2027 后再次 evaluate 不重复触发');
// Exercise actual product and agency records, not an isolated pricing formula.
const real={};real.window=real;vm.createContext(real);
for(const file of ['cash','history','operations','talent','report','market','company','estate','progression'])vm.runInContext(fs.readFileSync(__dirname+'/'+file+'.js','utf8'),real);
const pricingState={year:1984,month:1,months:0,cash:1000000,ability:72,rep:20};
assert(real.OperationsGame.startProduct(pricingState,'统一调价核验','software').ok);pricingState.operations.project.status='ready';const pricingProduct=real.OperationsGame.release(pricingState,'quiet').product;real.MarketGame.ensure(pricingState);real.CompanyGame.ensure(pricingState);real.ProgressionGame.ensure(pricingState);
// 自研基准价上调后售价上限同步上移（basePrice×3），这里要把手动价顶到新上限才能验证"无空间可涨"。
pricingProduct.price=1320;const priceCash=pricingState.cash;
assert(!real.ProgressionGame.applyMacro(pricingState,'pricing').ok,'没有实际涨价不能占用本月策略');
assert.equal(pricingProduct.price,1320,'统一涨价不能把手动高价压低至策略上限');
assert.equal(pricingState.progression.economy.strategyMonth,'');assert.equal(pricingState.cash,priceCash);
pricingProduct.price=1250;
const retiredProduct={...pricingProduct,id:'retired-price',status:'retired',price:200};pricingState.operations.products.push(retiredProduct);
assert(real.MarketGame.signAgency(pricingState,'keyboard').ok);const agency=pricingState.market.agencies[0],agencyBefore=agency.price;
pricingState.market.agencies.push({...agency,id:'retired-agency',status:'retired',price:80});
pricingState.market.orders=[{id:'OLD-PRICE',productKey:'o:'+pricingProduct.id,qty:10,total:4300,status:'open',monthsLeft:1}];
const options=real.ProgressionGame.macroOptions(pricingState).pricing,cash=pricingState.cash,orders=JSON.stringify(pricingState.market.orders);
assert(options.available);assert.equal(options.changed,2);assert.equal(options.rows.length,2);assert.equal(options.rows.find(x=>x.record.id===pricingProduct.id).after,1320);
assert(real.ProgressionGame.applyMacro(pricingState,'pricing').ok);assert.equal(pricingProduct.price,1320);assert.equal(agency.price,Math.round(agencyBefore*1.1));assert.equal(retiredProduct.price,200);assert.equal(pricingState.market.agencies[1].price,80);assert.equal(JSON.stringify(pricingState.market.orders),orders);assert.equal(pricingState.cash,cash);assert.match(pricingState.progression.economy.history[0].effect,/2 款/);
const after=JSON.stringify(pricingState);assert(!real.ProgressionGame.applyMacro(pricingState,'pricing').ok);assert.equal(JSON.stringify(pricingState),after);
const restored=JSON.parse(after);assert(!real.ProgressionGame.applyMacro(restored,'pricing').ok);assert.equal(restored.operations.products[0].price,1320);
restored.month=2;restored.months++;restored.market.agencies=[];assert(!real.ProgressionGame.macroOptions(restored).pricing.available);assert(!real.ProgressionGame.applyMacro(restored,'pricing').ok);assert(real.ProgressionGame.applyMacro(restored,'lock').ok,'没有可涨价商品时仍可选择另一项策略');
const stacked={year:1993,month:12,months:119,cash:1000000,ability:70,rep:20};real.OperationsGame.ensure(stacked);real.ProgressionGame.ensure(stacked);real.MarketGame.ensure(stacked);
assert(real.OperationsGame.chooseMonthlyFocus(stacked,'supply').ok);assert.equal(stacked.operations.supplyLockMultiplier,1.147);stacked.year=1994;stacked.month=1;stacked.months=120;stacked.operations.orderSeq=2;
// 采购价只挂经营系数（当年 CPI），可被“供应锁价”与宏观免通胀完全冻结；不再叠加年代指数避免重复计通胀。
assert.equal(real.OperationsGame.quote(stacked,'chip','chuangke').price,Math.ceil(820*1.147));assert(real.OperationsGame.order(stacked,'chip','chuangke',10).ok);const firstTotal=stacked.operations.orders[0].total;
assert(real.ProgressionGame.applyMacro(stacked,'lock').ok);assert.equal(real.OperationsGame.quote(stacked,'chip','chuangke').price,820,'宏观免除通胀不能被经营锁价遮盖');assert.equal(real.OperationsGame.effectiveSupplyMultiplier(stacked),1);
assert(real.OperationsGame.order(stacked,'chip','chuangke',10).ok);assert.equal(stacked.operations.orders[1].total,8200);assert.equal(stacked.operations.orders[0].total,firstTotal,'保护不追溯改价已签采购单');
stacked.progression.economy.supplyLockMonths=1;const protectedSave=JSON.parse(JSON.stringify(stacked)),quoteSnapshot=JSON.stringify(protectedSave);assert.equal(real.OperationsGame.quote(protectedSave,'chip','chuangke').price,820);assert.equal(JSON.stringify(protectedSave),quoteSnapshot);
real.OperationsGame.settleMonth(protectedSave);real.ProgressionGame.settleEconomy(protectedSave);assert.equal(protectedSave.operations.supplyLockMonths,2);assert.equal(protectedSave.progression.economy.supplyLockMonths,0);assert.equal(real.OperationsGame.quote(protectedSave,'chip','chuangke').price,Math.ceil(820*1.147),'短保护结束后仍使用尚未到期的经营锁价');
real.OperationsGame.settleMonth(protectedSave);real.ProgressionGame.settleEconomy(protectedSave);assert.equal(protectedSave.operations.inventory.chip,20);assert.deepEqual([...protectedSave.operations.receipts.map(x=>x.total)].sort((a,b)=>a-b),[8200,Math.ceil(820*1.147)*10]);real.OperationsGame.settleMonth(protectedSave);real.ProgressionGame.settleEconomy(protectedSave);assert.equal(real.OperationsGame.quote(protectedSave,'chip','chuangke').price,Math.ceil(820*real.ProgressionGame.purchaseMultiplier(protectedSave)));
const historicalProtection={year:1984,month:1,months:0,cash:100000,ability:70};real.OperationsGame.ensure(historicalProtection);real.ProgressionGame.ensure(historicalProtection);assert(real.OperationsGame.chooseMonthlyFocus(historicalProtection,'supply').ok);assert(real.ProgressionGame.resolveEvent(historicalProtection,'stock').ok);assert.equal(real.OperationsGame.quote(historicalProtection,'chip','chuangke').price,820,'历史节点提供的免通胀同样不能被遮盖');
// Strategy comparisons must use the same whole quote as a real post-signing order.
for(const scenario of ['inflation','discounts','protected']){
 const base={year:1996,month:1,months:144,cash:1000000,ability:70,rep:20};
 for(const game of ['OperationsGame','ProgressionGame','MarketGame','CompanyGame','TalentGame','ReportGame'])real[game].ensure(base);
 if(scenario==='discounts'){base.cash=2000000;assert(real.ReportGame.buyLicense(base,'import').ok);assert(real.TalentGame.hire(base,'C03').ok);base.market.jointPurchaseMonths=2;base.rep=70;assert(real.CompanyGame.runDueDiligence(base,'hualian').ok);assert(real.CompanyGame.acquireCompany(base,'hualian').ok);}
 if(scenario==='protected'){base.operations.supplyLockMonths=3;base.operations.supplyLockMultiplier=1.03;assert(real.ProgressionGame.applyMacro(base,'lock').ok);}
 for(const invalid of ['constructor','__proto__','missing']){const snapshot=JSON.stringify(base);assert(!real.OperationsGame.applySupplierPolicy(base,'chuangke',invalid).ok);assert.equal(JSON.stringify(base),snapshot);}
 for(const materialId of Object.keys(real.OperationsGame.materials))for(const supplier of real.OperationsGame.materials[materialId].suppliers)for(const plan of ['increase','hold','diversify']){
  const s=JSON.parse(JSON.stringify(base));
  assert(real.OperationsGame.applySupplierPolicy(s,supplier.id,'increase').ok);s.month++;s.months++;
  assert(real.OperationsGame.order(s,materialId,supplier.id,11).ok);const oldOrder=JSON.stringify(s.operations.orders[0]),before=JSON.stringify(s);
  const q=real.OperationsGame.supplierPolicyPreview(s,supplier.id,plan),current=real.OperationsGame.quote(s,materialId,supplier.id);
  assert(q.ok);assert.equal(JSON.stringify(s),before,'比较策略不改动当前策略、订单或现金');
  assert(real.OperationsGame.applySupplierPolicy(s,supplier.id,plan).ok);
  const actual=real.OperationsGame.quote(s,materialId,supplier.id);
  assert.equal(q.quotePrice,actual.price,scenario+'/'+supplier.id+'/'+plan+'预览与实际报价相同');
  assert.equal(q.currentPrice,current.price);assert.equal(q.reliability,actual.reliability);
  assert.equal(JSON.stringify(s.operations.orders[0]),oldOrder,'替换策略不重算已签订单');
  assert(real.OperationsGame.order(s,materialId,supplier.id,11).ok);assert.equal(s.operations.orders[1].total,q.quotePrice*11);
  const saved=JSON.parse(JSON.stringify(s));assert.equal(real.OperationsGame.quote(saved,materialId,supplier.id).price,q.quotePrice);
  const poor=JSON.parse(JSON.stringify(s));poor.month++;poor.months++;poor.cash=4999;const poorBefore=JSON.stringify(poor);assert(!real.OperationsGame.applySupplierPolicy(poor,supplier.id,'increase').ok);assert.equal(JSON.stringify(poor),poorBefore);
  const after=JSON.stringify(saved);assert(!real.OperationsGame.applySupplierPolicy(saved,supplier.id,plan).ok);assert.equal(JSON.stringify(saved),after);
  saved.months=q.expiresMonth;assert.equal(real.OperationsGame.quote(saved,materialId,supplier.id).policy,null);assert.equal(JSON.stringify(saved.operations.orders[0]),oldOrder);
 }
}

// ── 主动收官（2026-09-25）：2027 之后没有终点，玩家需要自己决定何时收官 ──
{
 const s=state();ProgressionGame.ensure(s);s.year=2005;s.month=6;s.months=258;s.market.share=25;s.operations.products=[{name:'汉卡'},{name:'杀毒软件'}];
 const pv=ProgressionGame.scorePreview(s);
 const r=ProgressionGame.retire(s);
 assert.equal(r.outcome,'retire','主动收官的 outcome 应为 retire');
 assert.equal(s.progression.ended,true,'收官后本局应标记为已结束');
 assert.equal(r.score,pv.score,'收官评分必须与 scorePreview 同口径');
 assert.equal(r.rank,pv.rank,'收官档位必须与 scorePreview 同口径');
 assert.equal(r.months,258,'收官应记录经营月份');
 assert.equal(r.products,2,'收官应记录自研产品数');
 assert.equal(ProgressionGame.retire(s),null,'已经收官的局不能重复收官');
 assert.equal(ProgressionGame.evaluate(s,[]),null,'收官后 evaluate 不应再触发终局');
 assert.equal(ProgressionGame.continueSandbox(s),true,'收官局应可继续沙盒经营');
 assert.equal(s.progression.ended,false,'继续经营后 ended 应复位');
 assert.equal(s.progression.sandbox,true,'继续经营后应进入沙盒');
 assert.equal(ProgressionGame.evaluate(s,[]),null,'沙盒中不再触发终局判定');
}
console.log('PROGRESSION SIM PASS · official price series / sourced historical events / founder origins / macro strategy / milestones / cash crisis / era ending / sandbox / supplier policy quotes / retire ending');

// ── 公告板（2026-09-26 重设计）：世界影响按实际维度展示，杜绝"火爆（需求0）"──
{
  // vm 沙箱只加载了 progression.js，bulletin 内部对 MarketGame/OperationsGame/
  // EstateGame 的引用都带 window.X 探测（不可用即跳过），这里造最小 state 即可。
  const mk=()=>{const s=state();s.year=1990;s.month=6;s.months=78;
    ProgressionGame.ensure(s);
    s.progression.economy.worldEffects=[
      {id:'k1',title:'散件市场火爆',demand:0,sentiment:0,purchase:2,monthsLeft:4},
      {id:'k2',title:'全民电脑热',demand:3,sentiment:1,purchase:0,monthsLeft:2},
      {id:'k3',title:'行业信心波动',demand:-1,sentiment:-2,purchase:1,monthsLeft:1}];
    return s};
  const texts=ProgressionGame.bulletin(mk()).items.filter(i=>i.cat==='持续影响').map(i=>i.text);
  assert.equal(texts.length,3,'三条持续影响都应出现');
  // purchase-only 事件必须展示采购维度，绝不能显示"需求0"
  assert.ok(texts[0].includes('采购成本+2%'),'散件事件应显示采购成本：'+texts[0]);
  assert.ok(!texts[0].includes('需求0'),'purchase-only 事件不得出现"需求0"：'+texts[0]);
  // demand 事件不带零值维度
  assert.ok(texts[1].includes('市场需求+3')&&texts[1].includes('行业情绪+1'),'demand+sentiment 事件两个维度都展示：'+texts[1]);
  assert.ok(!texts[1].includes('采购成本'),'未涉及的维度不得出现：'+texts[1]);
  // 负值也要带符号
  assert.ok(texts[2].includes('市场需求-1')&&texts[2].includes('行业情绪-2'),'负值维度带符号：'+texts[2]);
  // 纯读：公告板不写状态
  const s=mk(),before=JSON.stringify(s.progression.economy.worldEffects);
  ProgressionGame.bulletin(s);
  assert.equal(JSON.stringify(s.progression.economy.worldEffects),before,'bulletin 纯读无副作用');
  // 位置护栏（源码级）：园区模块 home() 三个子视图共用公告板，而
  // operationsConsoleView 里不得再拼 bulletinBoard()。
  // 2026-09-27：早前只挂在 parkMapOverview，玩家点地块进「地产管理」后公告板就消失，
  // 实测复现并改为提至 home() 顶层；这里同时断言地图页本身不再单独拼一份（避免重复渲染）。
  const fsMod=require('fs'),pathMod=require('path'),uiDir=pathMod.join(__dirname,'ui');
  const appSrc=fsMod.readdirSync(uiDir).filter(f=>f.endsWith('.js')).sort().map(f=>fsMod.readFileSync(pathMod.join(uiDir,f),'utf-8')).join('\n');
  const bodyOf=(src,name)=>{const i=src.indexOf('function '+name);if(i<0)return '';const j=src.indexOf('\n  function ',i+1);return src.slice(i,j<0?src.length:j)};
  assert.ok(bodyOf(appSrc,'home').includes('bulletinBoard()'),'园区模块（含地产管理/区域机会）都应渲染公告板');
  assert.ok(!bodyOf(appSrc,'parkMapOverview').includes('bulletinBoard()'),'公告板已提到 home() 顶层，地图页不得再拼一份');
  assert.ok(!bodyOf(appSrc,'operationsConsoleView').includes('bulletinBoard()'),'经营台不应再渲染公告板');
}
console.log('PASS 公告板：世界影响按实际维度展示 · 常驻园区模块三个子视图');

// ── 健壮性防线（2026-09-26 全面体检发现）：老档缺字段/脏数据不得崩──
{
  // worldEffects 脏元素：null / 缺 title / 缺 monthsLeft 都不进公告板
  const s=state();ProgressionGame.ensure(s);
  s.progression.economy.worldEffects.push(null,{title:'缺月数'},{monthsLeft:5},null);
  const b=ProgressionGame.bulletin(s);
  assert.ok(b.items.every(i=>!/undefined|NaN/.test(i.text)),'公告板脏数据不得渲染出 undefined/NaN');
  assert.ok(b.items.some(i=>i.text.includes('未命名影响')&&i.text.includes('剩余 5 个月')),'缺 title 的有效影响应兜底显示');
  assert.ok(!b.items.some(i=>i.text.includes('缺月数')),'缺 monthsLeft 的元素不得进列表');
  // ensure 清洗：再次 ensure 后 null 元素被滤掉
  ProgressionGame.ensure(s);
  assert.ok(!s.progression.economy.worldEffects.some(w=>!w),'ensure 应清洗 null worldEffect');
}
console.log('PASS 健壮性：公告板脏数据防线');

// ── 内容深化回归（事件年代化定价 / 5 条因果事件链 / 出身被动 / 五幕换幕 / 企业流派与传记）──
{
  const s84=state();s84.year=1984;s84.month=3;ProgressionGame.ensure(s84);
  const s18=state();s18.year=2018;s18.month=7;ProgressionGame.ensure(s18);
  assert.equal(ProgressionGame.eventOptions(s84).stock.cost,18000,'1984 年事件选项按 1x 基准价');
  assert.ok(ProgressionGame.eventOptions(s18).local.cost>20000,'2018 年事件选项成本应随年代指数上移');

  // 因果链 1：1987 散件锁单 -> 1989 进口审批收紧触发历史回响
  const ch=state();ch.year=1987;ch.month=10;ch.cash=200000;ProgressionGame.ensure(ch);
  assert.ok(ProgressionGame.resolveEvent(ch,'stock').ok);
  assert.equal(ch.progression.flags.kitSupplyLocked,true,'前置抉择应写入稳定 flag');
  const plain89=state();plain89.year=1989;plain89.month=4;ProgressionGame.ensure(plain89);
  ch.year=1989;ch.month=4;ProgressionGame.ensure(ch);
  const optChain=ProgressionGame.eventOptions(ch).local,optPlain=ProgressionGame.eventOptions(plain89).local;
  assert.equal(optChain.chainHit,true,'1989 事件应命中 1987 因果链');
  assert.ok(optChain.cost<optPlain.cost,'命中因果链应享费用折扣');
  assert.ok(optChain.effect.includes('历史回响'),'文案应明示历史回响');
  assert.ok(ProgressionGame.resolveEvent(ch,'local').ok);
  assert.equal(ch.progression.economy.supplyLockMonths,6,'因果链锁价应延长至 6 个月');

  // 出身被动：常败将军在危机期（demand<0）士气损失减半
  const vet=state();vet.year=1988;vet.month=9;vet.talent={employees:[]};ProgressionGame.applyOrigin(vet,'veteran');
  assert.equal(ProgressionGame.moralePenalty(vet),1,'1988 价格闯关 CPI 18.8% 原应扣 2，常败将军减半为 1');

  // 五幕换幕通知
  const actS=state();actS.year=1988;actS.month=1;ProgressionGame.ensure(actS);
  const actNotices=ProgressionGame.settleEconomy(actS);
  assert.ok(actNotices.some(n=>n.includes('时代换幕')&&n.includes('第二幕')),'1988 年 1 月应触发第二幕换幕播报');

  // 企业流派与传记
  const bioS=state();bioS.year=2026;bioS.month=12;bioS.months=516;bioS.market.share=48;bioS.companyFinance.publicCompany=true;
  bioS.operations.products=[{name:'启示1',type:'software',score:88,sold:600},{name:'启示2',type:'software',score:82,sold:400},{name:'启示3',type:'hardware-pc',score:80,sold:300}];
  ProgressionGame.ensure(bioS);
  const r=ProgressionGame.retire(bioS);
  assert.equal(r.archetype.id,'empire','三自研+上市+高份额应获得全生态科技帝国流派');
  assert.ok(r.biography.includes('全生态科技帝国')&&r.biography.includes('启示1'),'企业传记应包含流派与代表作');
}
// ── 地产大亨流派不随年代漂移（2026-11-30 修复审查 P2）──
// 旧实现地产占比用名义值 Σ层数×360000，而 assets 随年代指数增长：同样 3 块地各 4 层，
// 名义占比 1984=1.62 → 2026=0.29（<0.35 阈值），流派从 estate 漂成 pioneer。
// 本文件是 vm 隔离上下文（无 CompanyGame），走回退名义值分支：2026 年必须仍能判为 estate。
{
  const mk=(year)=>{const s=state();s.year=year;s.months=(year-1984)*12;s.cash=1000000;
    s.estate.lots=[{id:'A',owner:'player',floors:4},{id:'B',owner:'player',floors:4},{id:'C',owner:'player',floors:4}];ProgressionGame.ensure(s);return s};
  // 回退分支：totalAssets 也无 ReportGame，走名义估值 → 现金 + Σ(层数×360000)
  for(const y of [1984,2000,2012,2026]){const s=mk(y);const a=ProgressionGame.companyArchetype(s);assert.equal(a.id,'estate',y+' 年 3 块地各 4 层应判为地产大亨（实际 '+a.id+'）')}
  // 对照：无地产不应判成 estate
  const none=mk(2026);none.estate.lots=[];assert.notEqual(ProgressionGame.companyArchetype(none).id,'estate','无地产不得判为地产大亨');
}
console.log('PASS 内容深化：年代化事件定价 / 因果链 / 出身被动 / 五幕换幕 / 流派传记 / 地产大亨不随年代漂移');

// V2 深化测试（2026-12-01）：第四/五幕定制事件覆盖 + 补齐全部 5 条新增历史回响因果链
{
  const mkEvt=(year,month,flags)=>{const s={year,month,months:(year-1984)*12+month-1,cash:2000000,rep:40,market:{awareness:30,share:10,totalRevenue:100000},progression:{flags:Object.assign({},flags)}};ProgressionGame.ensure(s);return s};
  const chains=[
    [2005,6,'wtoExport','global'],
    [2009,1,'internetPioneer','mobile3g'],
    [2009,3,'plan863','apply'],
    [2012,4,'smartTerminal','crowd'],
    [2014,9,'wtoExport','roadshow'],
    [2024,1,'dataComply','dataAsset'],
    [2024,6,'smartTerminal','edgeAi']
  ];
  chains.forEach(([y,m,flag,optKey])=>{
    const plain=mkEvt(y,m,{});
    const chained=mkEvt(y,m,{[flag]:true});
    const oPlain=ProgressionGame.eventOptions(plain)[optKey];
    const oChain=ProgressionGame.eventOptions(chained)[optKey];
    assert.ok(oPlain&&oChain,`${y}-${m} 应有定制选项 ${optKey}`);
    assert.equal(oPlain.chainHit,false,`${y}-${m} 无前置标记时不触发回响`);
    assert.equal(oChain.chainHit,true,`${y}-${m} 携带 ${flag} 应触发历史回响`);
    assert.ok(oChain.cost<oPlain.cost,`${y}-${m} 历史回响成本应低于普通成本`);
    assert.ok(oChain.effect.includes('历史回响'),`${y}-${m} 文案应包含【历史回响】提示`);
    assert.ok(ProgressionGame.eventOptions(plain).steady,`${y}-${m} 必须保留稳健观望选项`);
  });
  // 检查 2009-10 与 2017-5 能正确写入新因果标记
  const s09=mkEvt(2009,10,{});
  assert.ok(ProgressionGame.resolveEvent(s09,'terminal').ok);
  assert.equal(s09.progression.flags.smartTerminal,true,'2009-10 应写入 smartTerminal 标记');
  const s17=mkEvt(2017,5,{});
  assert.ok(ProgressionGame.resolveEvent(s17,'comply').ok);
  assert.equal(s17.progression.flags.dataComply,true,'2017-5 应写入 dataComply 标记');
}
console.log('PASS V2 事件深度：第四/五幕定制事件与全量 10 条历史回响因果链');
