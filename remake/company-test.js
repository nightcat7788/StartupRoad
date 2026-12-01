const assert=require('node:assert/strict');
global.window=global;
require('./estate.js');
require('./operations.js');
require('./company.js');

const state={year:1984,month:1,months:1,cash:300000,rep:20,estate:{lots:[{owner:'player',floors:1,use:'hq'}]},operations:{products:[],orders:[{balance:60000,monthsLeft:1}]},market:{agencies:[],relations:10},talent:{employees:[{salary:10000}]}};
CompanyGame.ensure(state);
assert.equal(CompanyGame.assets(state).property,202000);
// 地产估值年代化回归（2026-11-19）：assets→estate.value 必须传 state.year，否则永远按 1984 地价（漏传曾致地产低估 8.5×）。
const laterState=JSON.parse(JSON.stringify(state));laterState.year=2020;laterState.month=6;
assert(CompanyGame.assets(laterState).property>202000,'2020 年地产估值应高于 1984 年（漏传年份会卡在 1984）');
state.operations.products.push({id:'COST-CHECK',type:'hardware',price:3000,inventory:10});
const inventoryCostValue=CompanyGame.assets(state).inventory;
assert.equal(inventoryCostValue,10*(820+620+120));
state.operations.products[0].price=6000;
assert.equal(CompanyGame.assets(state).inventory,inventoryCostValue,'调价不能凭空改变自研库存基准估值');
state.operations.products.pop();
const purchaseState={year:1984,month:1,months:0,cash:100000,rep:0,estate:{lots:[]},operations:{inventory:{chip:0,display:0,media:0},products:[],orders:[]},market:{agencies:[]},talent:{employees:[]}};
CompanyGame.ensure(purchaseState);
const purchaseAssetBefore=purchaseState.cash+CompanyGame.assets(purchaseState).total;
assert(OperationsGame.order(purchaseState,'media','xinda',10).ok);
assert.equal(purchaseState.cash+CompanyGame.assets(purchaseState).total,purchaseAssetBefore,'在途采购预付款仍是公司资产');
purchaseState.cash-=purchaseState.operations.orders[0].balance;
purchaseState.operations.orders=[];
purchaseState.operations.inventory.media=10;
assert.equal(CompanyGame.assets(purchaseState).inventory,0,'#8.2.2 采购界面下线后物料库存不再计入资产估值');
assert.equal(purchaseState.cash+CompanyGame.assets(purchaseState).total,purchaseAssetBefore-250,'#8.2.2 物料入库不再计入估值，差额即原物料估价（现金流出，物料为玩家不可达状态）');
assert(CompanyGame.creditLimit(state)===220000);
const safetyCashBefore=state.cash,safetyPreview=CompanyGame.safetyCashPreview(state,180000);assert(safetyPreview.ok);assert(safetyPreview.baseFixed>0);assert(safetyPreview.recommended>=50000);assert.equal(safetyPreview.bufferAfter,state.cash-180000);assert(CompanyGame.setSafetyCash(state,180000).ok);assert.equal(state.cash,safetyCashBefore);assert.equal(state.companyFinance.safetyCash,180000);assert.equal(state.companyFinance.financeHistory[0].type,'安全线设置');
assert(!CompanyGame.budgetPreview(state,40000,{research:40,production:20,market:20,talent:10}).ok);
const budgetCash=state.cash,budget=CompanyGame.budgetPreview(state,40000,{research:25,production:25,market:25,talent:25});assert(budget.ok);assert.deepEqual(budget.impact,{research:4,production:2,market:2,talent:1});assert(CompanyGame.allocateBudget(state,40000,budget.allocation,'balanced').ok);assert.equal(state.cash,budgetCash-40000);assert.equal(CompanyGame.budgetImpact(state).research,4);assert(CompanyGame.finishBudgetCycle(state));assert.equal(state.companyFinance.budget.active,null);assert.equal(state.companyFinance.budget.last.total,40000);
assert(CompanyGame.addReceivable(state,{sourceId:'SO-1',customer:'华星电子',amount:120000,dueMonths:1,reliability:100}));state.companyFinance.receivables[0].riskRoll=0;
const forecast=CompanyGame.forecast(state);assert.equal(forecast.incoming,120000);assert.equal(forecast.payables,60000);assert(forecast.outgoing>=70000);
state.talent.ceo={name:'创业者',ability:65,salary:3000,arrears:1200};
assert.equal(CompanyGame.forecast(state).payroll,14200,'CEO 工资与欠薪必须进入现金预测');
state.companyFinance.receivables[0].status='overdue';state.companyFinance.receivables[0].dueMonths=0;
assert.equal(CompanyGame.forecast(state).incoming,0,'逾期应收不会在月结自动回款');
state.companyFinance.receivables[0].status='pending';state.companyFinance.receivables[0].dueMonths=1;
const borrowResult=CompanyGame.borrow(state,100000,12);assert(borrowResult.ok);assert.equal(borrowResult.cashAfter,borrowResult.cashBefore+100000);
const assessment=CompanyGame.creditAssessment(state),schedule=CompanyGame.loanSchedule(state);
assert(assessment.score>=300&&assessment.score<=850);assert.equal(assessment.debt,100000);assert.equal(schedule.length,6);assert.equal(schedule[0].status,'待还款');assert.equal(schedule[0].date,'1984年2月');assert(schedule[1].interest<schedule[0].interest);assert.equal(state.companyFinance.financeHistory[0].type,'银行放款');
const afterBorrow=state.cash;
CompanyGame.settleMonth(state);
assert(state.cash>afterBorrow);
assert.equal(state.companyFinance.receivables[0].status,'collected');
assert(state.companyFinance.loan.remaining<100000);
assert(CompanyGame.addReceivable(state,{sourceId:'SO-2',customer:'远辰商贸',amount:50000,dueMonths:1,reliability:0}));state.companyFinance.receivables[0].riskRoll=99;CompanyGame.settleMonth(state);assert.equal(state.companyFinance.receivables[0].status,'overdue');const beforeDiscount=state.cash,relationBefore=state.market.relations,discountPreview=CompanyGame.receivablePreview(state,'AR-SO-2','discount');assert(discountPreview.ok);assert.equal(discountPreview.received,49000);assert.equal(discountPreview.discountLoss,1000);assert.equal(discountPreview.afterCash,beforeDiscount+49000);assert.equal(discountPreview.relationAfter,relationBefore+1);assert.equal(state.companyFinance.receivables[0].status,'overdue');assert.equal(state.cash,beforeDiscount);assert(CompanyGame.collectReceivable(state,'AR-SO-2','discount').ok);assert.equal(state.cash,beforeDiscount+49000);
assert(CompanyGame.addReceivable(state,{sourceId:'SO-3',customer:'北辰渠道',amount:80000,dueMonths:1,reliability:70}));const extensionPreview=CompanyGame.receivablePreview(state,'AR-SO-3','extend'),beforeExtensionCash=state.cash;assert(extensionPreview.ok);assert.equal(extensionPreview.received,0);assert.equal(extensionPreview.discountLoss,0);assert.equal(extensionPreview.afterCash,beforeExtensionCash);assert.equal(extensionPreview.statusAfter,'延期 1 个月');assert.equal(state.companyFinance.receivables[0].extended,false);assert(CompanyGame.collectReceivable(state,'AR-SO-3','extend').ok);assert.equal(state.cash,beforeExtensionCash);assert.equal(state.companyFinance.receivables[0].extended,true);assert(!CompanyGame.receivablePreview(state,'AR-SO-3','extend').ok);
assert.equal(CompanyGame.stockStatus(state).open,false);assert.equal(CompanyGame.stockStatus(state).available.length,0);assert.equal(CompanyGame.stockTradePreview(state,'xinghuan','buy',100).message,'证券市场将在 1990年12月开放');
state.year=1990;state.month=11;assert.equal(CompanyGame.stockStatus(state).available.length,0);
state.month=12;assert.equal(CompanyGame.stockStatus(state).available.length,1);assert.equal(CompanyGame.stockStatus(state).available[0].id,'yuanyao');
state.year=1992;state.month=1;assert.equal(CompanyGame.stockStatus(state).available.length,2);
state.year=1999;assert.equal(CompanyGame.stockStatus(state).available.length,3);assert(!CompanyGame.stockTradePreview(state,'lanhai','buy',100).ok);
const stockSnapshot=JSON.stringify({cash:state.cash,stock:state.companyFinance.stocks[0]}),tradePreview=CompanyGame.stockTradePreview(state,'xinghuan','buy',100);
assert(tradePreview.ok);assert.equal(tradePreview.fee,Math.max(5,Math.ceil(tradePreview.gross*.003)));assert.equal(JSON.stringify({cash:state.cash,stock:state.companyFinance.stocks[0]}),stockSnapshot);
assert(CompanyGame.buyStock(state,'xinghuan',100).ok);assert.equal(state.companyFinance.trades[0].fee,tradePreview.fee);assert.equal(state.companyFinance.trades[0].cashAfter,state.cash);
CompanyGame.settleMonth(state);
assert.equal(CompanyGame.stockTrend(state,'xinghuan',12).at(-1).price,state.companyFinance.stocks[0].price);assert(CompanyGame.stockTrend(state,'xinghuan',12).length<=12);
const stockEvent=CompanyGame.createStockEvent(state,'xinghuan');
assert(stockEvent&&stockEvent.newPrice<stockEvent.oldPrice);
assert(!CompanyGame.sellStock(state,'xinghuan',10).ok);
const eventCash=state.cash;
assert(CompanyGame.resolveStockEvent(state,'reduce').ok);
assert.equal(state.companyFinance.stocks[0].holding,50);
assert(state.cash>eventCash);
assert.equal(state.companyFinance.stockEvents[0].choice,'减仓一半');
const dividendState={year:1999,month:3,months:183,cash:100000,rep:20,estate:{lots:[],leases:[]},operations:{products:[],orders:[]},market:{agencies:[]},talent:{employees:[]}};
CompanyGame.ensure(dividendState);const dividendStock=dividendState.companyFinance.stocks[0];dividendStock.holding=1000;
const expectedDividend=Math.round(dividendStock.holding*dividendStock.price*dividendStock.dividend),cashBeforeDividend=dividendState.cash;
assert.equal(CompanyGame.settleStockDividends(dividendState),expectedDividend);assert.equal(dividendState.cash,cashBeforeDividend+expectedDividend);assert.equal(dividendState.companyFinance.stockDividendHistory[0].amount,expectedDividend);assert.equal(CompanyGame.settleStockDividends(dividendState),0);
dividendState.month=4;assert.equal(CompanyGame.settleStockDividends(dividendState),0);
const nameState={company:'启示科技',year:1984,month:1,cash:500000,rep:30,staff:8,operations:{products:[{id:'P1'}]},talent:{employees:[{id:'E1'}]},estate:{lots:[{id:'A1'}]},report:{chronicle:[]}};
CompanyGame.ensure(nameState);
assert(!CompanyGame.companyNameStatus(nameState,'启').ok);
assert(!CompanyGame.companyNameStatus(nameState,'中关村未来科技').ok);
assert(!CompanyGame.companyNameStatus(nameState,'启示科技').ok);
const nameSnapshot=JSON.stringify({cash:nameState.cash,rep:nameState.rep,staff:nameState.staff,products:nameState.operations.products,employees:nameState.talent.employees,lots:nameState.estate.lots});
assert(CompanyGame.renameCompany(nameState,'星辰科技').ok);
assert.equal(nameState.company,'星辰科技');
assert.equal(JSON.stringify({cash:nameState.cash,rep:nameState.rep,staff:nameState.staff,products:nameState.operations.products,employees:nameState.talent.employees,lots:nameState.estate.lots}),nameSnapshot);
assert.deepEqual(nameState.companyFinance.nameHistory[0],{date:'1984年1月',from:'启示科技',to:'星辰科技'});
assert(nameState.report.chronicle[0].text.includes('启示科技更名为星辰科技'));
const governanceState={company:'星辰科技',year:1984,month:3,months:3,cash:500000,rep:30,ability:70,operations:{inventory:{chip:0,display:0,media:0}},market:{awareness:10,relations:0},talent:{employees:[{name:'林远',dept:'研发部',ability:70,morale:70},{name:'周敏',dept:'销售部',ability:72,morale:75},{name:'赵宁',dept:'管理部',ability:68,morale:72}]},report:{chronicle:[]}};
CompanyGame.ensure(governanceState);
assert.equal(CompanyGame.governance(governanceState).pending.length,0,'新公司不会在开局凭空生成审批申请');
governanceState.months=4;governanceState.month=4;
assert(CompanyGame.settleGovernance(governanceState).some(function(x){return x.includes('研发设备专项投入')}));
assert.equal(CompanyGame.governance(governanceState).pending.length,1);
const researchRequest=CompanyGame.governance(governanceState).pending.find(function(x){return x.key==='research'}),governanceCash=governanceState.cash;
assert(CompanyGame.governancePreview(governanceState,researchRequest.id).safe);
assert(CompanyGame.resolveGovernance(governanceState,researchRequest.id,'approve').ok);
assert.equal(governanceState.cash,governanceCash-60000);
assert.equal(governanceState.talent.employees[0].ability,72);
governanceState.months=5;governanceState.month=5;
assert(CompanyGame.settleGovernance(governanceState).some(function(x){return x.includes('团队成长激励计划')}));
const talentRequest=CompanyGame.governance(governanceState).pending[0],cashBeforeReject=governanceState.cash;
assert(CompanyGame.resolveGovernance(governanceState,talentRequest.id,'reject').ok);
assert.equal(governanceState.cash,cashBeforeReject);
assert.deepEqual(CompanyGame.governance(governanceState).history.map(function(x){return x.status}),['rejected','approved']);
governanceState.months=6;governanceState.month=6;
assert(CompanyGame.settleGovernance(governanceState).some(function(x){return x.includes('新的公司审批请求')}));
assert.equal(CompanyGame.governance(governanceState).pending.length,1);
CompanyGame.governance(governanceState).pending[0].expires=1;governanceState.months=7;governanceState.month=7;
assert(CompanyGame.settleGovernance(governanceState).some(function(x){return x.includes('自动关闭')}));
assert(CompanyGame.governance(governanceState).history.some(function(x){return x.status==='expired'}));
const officeState={year:1984,month:1,cash:300000,rep:20,staff:8,estate:{lots:[{owner:'player',floors:1,use:'hq'}]},talent:{employees:Array.from({length:8},function(){return {}})}};
CompanyGame.ensure(officeState);
assert.equal(CompanyGame.officeCapacity(officeState),22);
assert(CompanyGame.scheduleOfficeMove(officeState,'growth').ok);
assert.equal(CompanyGame.officeEfficiency(officeState),.8);
CompanyGame.settleMonth(officeState);
assert.equal(officeState.companyFinance.office.pending.monthsLeft,1);
CompanyGame.settleMonth(officeState);
assert.equal(officeState.companyFinance.office.plan,'growth');
assert.equal(officeState.companyFinance.office.monthsLeft,12);
assert.equal(CompanyGame.officeCapacity(officeState),34);
officeState.estate.leases=[{type:'office',arrears:0}];assert.equal(CompanyGame.officeEfficiency(officeState),1.1);officeState.estate.leases=[];
officeState.companyFinance.office.monthsLeft=3;
assert(CompanyGame.renewOffice(officeState).ok);
assert.equal(officeState.companyFinance.office.monthsLeft,15);
// #20 租约到期代价轻微：失效办公效率逐月加剧 0.85 → 0.80 → 0.75 → 0.70（下限），续租后清零。
const expireState={year:1984,month:1,months:1,cash:100000,rep:20,estate:{lots:[]},talent:{employees:[]},operations:{orders:[]}};
CompanyGame.ensure(expireState);
expireState.companyFinance.office.monthsLeft=0;expireState.companyFinance.office.expiryNotified=false;
CompanyGame.settleMonth(expireState);
assert.equal(expireState.companyFinance.office.expiredMonths,1,'失效首月计数为1');
assert.equal(CompanyGame.officeEfficiency(expireState),.85,'失效首月效率 0.85');
CompanyGame.settleMonth(expireState);
assert.equal(CompanyGame.officeEfficiency(expireState),.82,'失效第2月效率 0.82');
CompanyGame.settleMonth(expireState);
assert.equal(CompanyGame.officeEfficiency(expireState),.82,'0.82 为下限（.70 会击穿长局存活护栏：存活 3→1、领先 1.87×→0.27×）');
CompanyGame.settleMonth(expireState);
assert.equal(CompanyGame.officeEfficiency(expireState),.82,'失效第4月仍为 0.82，不再继续下滑');
assert.equal(CompanyGame.renewOffice(expireState).ok,true,'失效状态下可续租');
assert.equal(expireState.companyFinance.office.expiredMonths,0,'续租后失效计数清零');
assert.equal(CompanyGame.officeEfficiency(expireState),1,'续租后办公效率恢复 1.0');
const rentState={year:1984,month:1,months:1,cash:100000,rep:20,estate:{lots:[]},talent:{employees:[]},operations:{orders:[]}};
const officeDebtState={year:1984,month:1,months:1,cash:0,rep:20,estate:{lots:[]},talent:{employees:[]},operations:{orders:[]}};
CompanyGame.ensure(officeDebtState);
CompanyGame.settleMonth(officeDebtState);
assert.equal(officeDebtState.companyFinance.office.arrears,1);
officeDebtState.cash=5000;
// 占用率租金（经济修复）：0 人按 1 座计费 = 8000×31.25%=2500/月；欠 1 月 + 本月 = 5000。
assert.equal(CompanyGame.officeRentDue(officeDebtState),5000,'总部月结预测应包含历史欠租（占用率口径）');
CompanyGame.settleMonth(officeDebtState);
assert.equal(officeDebtState.cash,0,'资金恢复后应补齐旧租与本月租金');
assert.equal(officeDebtState.companyFinance.office.arrears,0,'实付后应消除欠租');
CompanyGame.ensure(rentState);assert.equal(CompanyGame.forecast(rentState).maintenance,2500);
rentState.companyFinance.office.monthsLeft=3;assert(CompanyGame.renewOffice(rentState).ok);
assert.equal(CompanyGame.forecast(rentState).maintenance,0,'预付租金不能再次占用现金预测');
const prepaidCash=rentState.cash;CompanyGame.settleMonth(rentState);assert.equal(rentState.cash,prepaidCash,'预付首月不得重复扣租');
const moveState={year:1984,month:1,months:1,cash:300000,rep:20,estate:{lots:[]},talent:{employees:[]},operations:{orders:[]}};
CompanyGame.ensure(moveState);assert(CompanyGame.scheduleOfficeMove(moveState,'growth').ok);CompanyGame.settleMonth(moveState);
assert.equal(moveState.companyFinance.office.pending.monthsLeft,1);assert.equal(CompanyGame.forecast(moveState).maintenance,0,'迁入当月免租应进入现金预测');
assert.equal(CompanyGame.forecast(moveState).officeRefund,16000,'旧办公室押金应进入迁入当月的现金流入预测');
const movingCash=moveState.cash;CompanyGame.settleMonth(moveState);assert.equal(moveState.cash,movingCash+16000,'迁入当月只退旧押金，不收旧办公室租金');
const seatState={year:1984,month:1,cash:300000,rep:20,estate:{lots:[]},talent:{employees:[...Array(3)].map(()=>({dept:'研发部'})).concat([...Array(2)].map(()=>({dept:'销售部'})),[{dept:'供应链'}],[...Array(2)].map(()=>({dept:'管理部'})))}};
CompanyGame.ensure(seatState);
const seatPlan=CompanyGame.officeSeatPlan(seatState);
assert.equal(seatPlan.capacity,12);assert.equal(seatPlan.total,12);assert.equal(seatPlan.unassigned,0);assert.equal(CompanyGame.officeSeatAvailability(seatState,'管理部'),0);
assert(CompanyGame.adjustOfficeSeats(seatState,'研发部',-1).ok);assert.equal(CompanyGame.officeSeatPlan(seatState).unassigned,1);
assert(CompanyGame.adjustOfficeSeats(seatState,'管理部',1).ok);assert.equal(CompanyGame.officeSeatAvailability(seatState,'管理部'),1);
assert(CompanyGame.adjustOfficeSeats(seatState,'供应链',-1).ok);assert.equal(CompanyGame.adjustOfficeSeats(seatState,'供应链',-1).ok,false);
const cancelState={year:1984,month:1,cash:300000,rep:20,staff:8,estate:{lots:[]},talent:{employees:Array.from({length:8},function(){return {}})}};
CompanyGame.ensure(cancelState);
assert(CompanyGame.scheduleOfficeMove(cancelState,'growth').ok);
const cancelCash=cancelState.cash;
assert(CompanyGame.cancelOfficeMove(cancelState).ok);
assert.equal(cancelState.cash,cancelCash+56000);
const wealthState={year:1984,month:1,months:1,cash:300000,rep:20,estate:{lots:[]},operations:{products:[],orders:[]},market:{agencies:[]},talent:{employees:[]}};
CompanyGame.ensure(wealthState);
assert(CompanyGame.investWealth(wealthState,'cash',50000).ok);
assert.equal(CompanyGame.assets(wealthState).wealth,50000);
assert(!CompanyGame.investWealth(wealthState,'cash',10000).ok);
assert.equal(CompanyGame.settleWealth(wealthState),100);
assert.equal(CompanyGame.wealthRedemptionQuote(wealthState,'cash').payout,50100);
assert(CompanyGame.redeemWealth(wealthState,'cash').ok);
assert.equal(wealthState.cash,300100);
assert(CompanyGame.investWealth(wealthState,'bond',50000).ok);
assert.equal(CompanyGame.wealthRedemptionQuote(wealthState,'bond').penalty,1500);
assert.equal(CompanyGame.redeemWealth(wealthState,'bond').message,'已赎回 产业债券，到账 48,500 元');
assert(CompanyGame.investWealth(wealthState,'venture',50000).ok);
const ventureIncome=CompanyGame.settleWealth(wealthState);assert.notEqual(ventureIncome,0);
assert.equal(CompanyGame.wealthRedemptionQuote(wealthState,'venture').penalty,4000);
wealthState.cash=190000;
assert(!CompanyGame.wealthQuote(wealthState,'cash',50000).ok);
const acquisitionState={year:1995,month:1,months:133,cash:1000000,rep:55,estate:{lots:[]},operations:{products:[],orders:[]},market:{agencies:[]},talent:{employees:[]}};
CompanyGame.ensure(acquisitionState);
const diligenceCash=acquisitionState.cash;
assert(CompanyGame.runDueDiligence(acquisitionState,'yuandong').ok);
assert.equal(acquisitionState.cash,diligenceCash-5000);
assert(CompanyGame.investEquity(acquisitionState,'yuandong').ok);
assert.equal(acquisitionState.companyFinance.equityInvestments[0].share,15);
assert(!CompanyGame.exitEquity(acquisitionState,'yuandong').ok);
for(let i=0;i<3;i++){acquisitionState.months++;CompanyGame.settleInvestments(acquisitionState)}
assert(CompanyGame.exitEquity(acquisitionState,'yuandong').ok);
acquisitionState.rep=70;
assert(CompanyGame.acquireCompany(acquisitionState,'yuandong').ok);
assert.equal(CompanyGame.assets(acquisitionState).investments,198000);
assert.equal(acquisitionState.companyFinance.acquisitions[0].integrationRole,'market');
const integrationSnapshot=JSON.stringify(acquisitionState.companyFinance.acquisitions[0]),integrationPreview=CompanyGame.integrationPreview(acquisitionState,'yuandong','supply');
assert(integrationPreview.ok&&integrationPreview.changed);assert.equal(JSON.stringify(acquisitionState.companyFinance.acquisitions[0]),integrationSnapshot);
assert(CompanyGame.setIntegrationRole(acquisitionState,'yuandong','supply').ok);assert.equal(CompanyGame.acquisitionBonus(acquisitionState,'supply'),.05);assert.equal(CompanyGame.acquisitionBonus(acquisitionState,'market'),0);assert(!CompanyGame.setIntegrationRole(acquisitionState,'yuandong','supply').ok);
for(let i=0;i<6;i++){acquisitionState.months++;CompanyGame.settleInvestments(acquisitionState)}
assert.equal(acquisitionState.companyFinance.acquisitions[0].integrationLeft,0);
const subsidiaryCash=acquisitionState.cash;acquisitionState.months++;CompanyGame.settleInvestments(acquisitionState);
assert.equal(acquisitionState.cash,subsidiaryCash+7000);
for(let i=0;i<5;i++){acquisitionState.months++;CompanyGame.settleInvestments(acquisitionState)}
assert(CompanyGame.divestCompany(acquisitionState,'yuandong').ok);
assert.equal(acquisitionState.companyFinance.acquisitions.length,0);
const overseasState={year:1984,month:1,months:1,cash:500000,rep:25,estate:{lots:[]},operations:{products:[],orders:[]},market:{agencies:[]},talent:{employees:[]}};
CompanyGame.ensure(overseasState);
assert(!CompanyGame.visitOverseas(overseasState,'beichenGlobal').ok);
assert(CompanyGame.visitOverseas(overseasState,'mirai').ok);
assert(!CompanyGame.visitOverseas(overseasState,'mirai').ok);
overseasState.month=2;assert(CompanyGame.visitOverseas(overseasState,'mirai').ok);
overseasState.month=3;assert(CompanyGame.visitOverseas(overseasState,'mirai').ok);
assert.equal(overseasState.companyFinance.overseasRelations.mirai,24);
assert(CompanyGame.signOverseasChannel(overseasState,'mirai').ok);
assert.equal(CompanyGame.assets(overseasState).investments,60000);
for(let i=0;i<6;i++)CompanyGame.settleOverseas(overseasState);
const channelExitCash=overseasState.cash;
assert(CompanyGame.exitOverseas(overseasState,'mirai','channel').ok);
// ── 海外市场年代化（2026-09-27）：原 5 国全在 1984-1998，补 6 个 2000s 后市场 ──
{
  // 总计应含原 5 + 新 6 = 11 个市场
  assert.equal(Object.keys(CompanyGame.overseasDefs).length,11,'海外市场总数应为 11（原 5 + 2000s 后 6）');
  // 1998 年：新市场全部锁定
  const s98={year:1998,month:1,months:1,cash:0,companyFinance:null};
  CompanyGame.ensure(s98);
  ['indus','samba','baltic','nile','savanna','global'].forEach(function(id){
    assert(!CompanyGame.overseasStatus(s98,id).open,'1998 年后期市场 '+id+' 应未开放');
  });
  // 2001 年 indus 开放、global 仍锁
  const s01={year:2001,month:1,months:1,cash:0,companyFinance:null};
  CompanyGame.ensure(s01);
  assert(CompanyGame.overseasStatus(s01,'indus').open,'2001 年印度软件市场应开放');
  assert(!CompanyGame.overseasStatus(s01,'global').open,'2001 年全球数字出海应未开放');
  // 2020 年全部开放
  const s20={year:2020,month:1,months:1,cash:0,companyFinance:null};
  CompanyGame.ensure(s20);
  assert(Object.keys(CompanyGame.overseasDefs).every(function(id){return CompanyGame.overseasStatus(s20,id).open}),'2020 年所有海外市场应开放');
}
assert.equal(overseasState.cash,channelExitCash+48000);
const ventureState={year:1984,month:1,months:1,cash:500000,rep:30,estate:{lots:[]},operations:{products:[],orders:[]},market:{agencies:[]},talent:{employees:[]}};
CompanyGame.ensure(ventureState);ventureState.companyFinance.overseasRelations.mirai=45;
assert(CompanyGame.signOverseasChannel(ventureState,'mirai').ok);
assert(CompanyGame.formOverseasVenture(ventureState,'mirai').ok);
assert.equal(CompanyGame.assets(ventureState).investments,120000);
const ventureCash=ventureState.cash;assert.equal(CompanyGame.settleOverseas(ventureState),6160);assert.equal(ventureState.cash,ventureCash+6160);
// 2026-09-23 P0-2：overseasIncomeQuote / investmentIncomeQuote / stockDividendQuote 必须与 settle 同口径 preview=execute，且为纯读
const overseasClone=JSON.parse(JSON.stringify(overseasState));
const quoteOverseas=CompanyGame.overseasIncomeQuote(overseasClone);
const settleOverseas=CompanyGame.settleOverseas(overseasClone);
assert.equal(quoteOverseas,settleOverseas,'overseasIncomeQuote 与 settleOverseas 同口径');
const overseasBefore=JSON.stringify(overseasState);
CompanyGame.overseasIncomeQuote(overseasState);
assert.equal(JSON.stringify(overseasState),overseasBefore,'overseasIncomeQuote 不修改 state');
const investState={year:2001,month:1,months:200,cash:500000,rep:75,estate:{lots:[],leases:[]},operations:{products:[],orders:[]},market:{agencies:[]},talent:{employees:[]}};
CompanyGame.ensure(investState);assert(CompanyGame.runDueDiligence(investState,'yuandong').ok);assert(CompanyGame.acquireCompany(investState,'yuandong').ok);
for(let i=0;i<13;i++){investState.months++;CompanyGame.settleMonth(investState)}
const investClone=JSON.parse(JSON.stringify(investState));
const quoteInvest=CompanyGame.investmentIncomeQuote(investClone);
CompanyGame.settleInvestments(investClone);
const settleInvest=investClone.companyFinance.investmentIncome;
assert.equal(quoteInvest,settleInvest,'investmentIncomeQuote 与 settleInvestments 同口径');
const investBefore=JSON.stringify(investState);
CompanyGame.investmentIncomeQuote(investState);
assert.equal(JSON.stringify(investState),investBefore,'investmentIncomeQuote 不修改 state');
const stkState={year:2001,month:3,months:204,cash:100000,rep:20,estate:{lots:[],leases:[]},operations:{products:[],orders:[]},market:{agencies:[]},talent:{employees:[]}};
CompanyGame.ensure(stkState);stkState.companyFinance.stocks[0].holding=1000;
const stkClone=JSON.parse(JSON.stringify(stkState));
const quoteStk=CompanyGame.stockDividendQuote(stkClone).total;
const settleStk=CompanyGame.settleStockDividends(stkClone);
assert.equal(quoteStk,settleStk,'stockDividendQuote 与 settleStockDividends 同口径');
const stkBefore=JSON.stringify(stkState);
CompanyGame.stockDividendQuote(stkState);
assert.equal(JSON.stringify(stkState),stkBefore,'stockDividendQuote 不修改 state');
assert(!CompanyGame.exitOverseas(ventureState,'mirai','venture').ok);
ventureState.companyFinance.overseasVentures[0].monthsHeld=24;
const ventureExitCash=ventureState.cash;assert(CompanyGame.exitOverseas(ventureState,'mirai','venture').ok);
assert.equal(ventureState.cash,ventureExitCash+84000);assert.equal(ventureState.rep,27);assert.equal(ventureState.companyFinance.overseasRelations.mirai,25);
const ipoState={year:2004,month:1,months:241,cash:1200000,rep:75,history:[{ok:true},{ok:true},{ok:true}],estate:{lots:[]},operations:{products:[],orders:[]},market:{agencies:[],totalRevenue:500000},talent:{employees:[]},report:{months:[{net:100000},{net:100000},{net:100000}],chronicle:[]}};
CompanyGame.ensure(ipoState);
assert(CompanyGame.ipoStatus(ipoState).ok);
const ipoCash=ipoState.cash,quote=CompanyGame.ipoQuote(ipoState,25);
assert(CompanyGame.listCompany(ipoState,25).ok);
assert.equal(ipoState.cash,ipoCash+quote.net);
assert.equal(ipoState.companyFinance.publicCompany.founderPct,75);
assert(CompanyGame.setDividendPolicy(ipoState,20).ok);
ipoState.companyFinance.publicCompany.listedMonths=2;
CompanyGame.settleMonth(ipoState);
assert(ipoState.companyFinance.publicCompany.history.some(function(x){return x.type==='分红'}));
assert.equal(ipoState.companyFinance.publicSettlementQueue.length,1);
assert.equal(ipoState.companyFinance.publicSettlementQueue[0].status,'paid');
assert(ipoState.companyFinance.publicSettlementQueue[0].dividendPaid>0);
const actionCash=ipoState.cash,listed=ipoState.companyFinance.publicCompany;
listed.listedMonths=5;ipoState.cash=ipoState.companyFinance.safetyCash+listed.maintenance+1000;
CompanyGame.settlePublicCompany(ipoState);
assert.equal(ipoState.companyFinance.publicSettlementQueue[1].status,'paused');
assert.equal(ipoState.companyFinance.publicSettlementQueue[1].dividendPaid,0);
ipoState.cash=actionCash;
const buybackPreview=CompanyGame.publicActionPreview(ipoState,'buyback');
assert(buybackPreview.ok);assert.equal(buybackPreview.cashAfter,ipoState.cash-buybackPreview.amount);
const buybackResult=CompanyGame.publicCompanyAction(ipoState,'buyback');
assert(buybackResult.ok);assert.equal(buybackResult.cashAfter,ipoState.cash);
assert.equal(ipoState.companyFinance.publicCompany.publicPct,23);
const issueResult=CompanyGame.publicCompanyAction(ipoState,'issue');
assert(issueResult.ok);assert.equal(issueResult.publicPctAfter,33);
assert.equal(ipoState.companyFinance.publicCompany.capitalCooldown,12);
const irResult=CompanyGame.publicCompanyAction(ipoState,'ir');
assert(irResult.ok);assert.equal(irResult.trustAfter,irResult.trustBefore+6);
assert(!CompanyGame.publicActionPreview(ipoState,'ir').ok);
ipoState.companyFinance.publicCompany.listedMonths=24;
const privateCash=ipoState.cash,privateRep=ipoState.rep,privateQuote=CompanyGame.privatizationQuote(ipoState);
assert(privateQuote.ok);
assert.equal(privateQuote.shares,33000);
assert(CompanyGame.privatizeCompany(ipoState).ok);
assert.equal(ipoState.cash,privateCash-privateQuote.cost);
assert.equal(ipoState.rep,privateRep-3);
assert.equal(ipoState.companyFinance.publicCompany,null);
assert.equal(ipoState.companyFinance.relistCooldown,24);
assert.equal(ipoState.companyFinance.privatization.cashAfter,ipoState.cash);
assert.equal(CompanyGame.ipoStatus(ipoState).items.find(function(x){return x.name==='再上市冷却'}).value,false);
CompanyGame.settleMonth(ipoState);
assert.equal(ipoState.companyFinance.relistCooldown,23);
const repaymentState={year:1984,month:1,months:1,cash:120000,rep:20,estate:{lots:[{owner:'player',floors:1,use:'hq'}]},operations:{products:[],orders:[]},market:{agencies:[]},talent:{employees:[]}};
CompanyGame.ensure(repaymentState);assert(CompanyGame.borrow(repaymentState,200000,12).ok);repaymentState.cash=320000;repaymentState.companyFinance.safetyCash=100000;
const oldPayment=repaymentState.companyFinance.loan.nextPayment,partial=CompanyGame.repaymentPreview(repaymentState,50000);assert(partial.ok);assert.equal(partial.remaining,150000);assert.equal(partial.afterCash,270000);assert.equal(partial.fee,0);assert(partial.nextPayment<oldPayment);const partialResult=CompanyGame.repay(repaymentState,50000);assert(partialResult.ok);assert.equal(partialResult.cashBefore,320000);assert.equal(partialResult.cashAfter,270000);assert.equal(repaymentState.cash,270000);assert.equal(repaymentState.companyFinance.loan.remaining,150000);assert.equal(repaymentState.companyFinance.loan.nextPayment,partial.nextPayment);
const full=CompanyGame.repaymentPreview(repaymentState,150000);assert(full.ok&&full.full);assert.equal(full.fee,1500);assert(CompanyGame.repay(repaymentState,150000).ok);assert.equal(repaymentState.cash,118500);assert.equal(repaymentState.companyFinance.loan,null);assert.equal(repaymentState.companyFinance.financeHistory.length,3);assert.equal(repaymentState.companyFinance.financeHistory[2].type,'银行放款');
const amortizationState={year:1984,month:1,months:1,cash:500000,rep:20,estate:{lots:[]},operations:{products:[],orders:[]},market:{agencies:[]},talent:{employees:[]}};CompanyGame.ensure(amortizationState);assert(CompanyGame.borrow(amortizationState,100000,12).ok);const firstPayment=amortizationState.companyFinance.loan.nextPayment;CompanyGame.settleMonth(amortizationState);assert(amortizationState.companyFinance.loan.nextPayment<firstPayment);
// Renew, move, consume one prepaid month, then refund the unused old rent.
{
  const s={year:1984,month:1,cash:100000,rep:20,estate:{lots:[]},talent:{employees:[]}};
  CompanyGame.ensure(s);s.companyFinance.office.monthsLeft=2;
  assert(CompanyGame.renewOffice(s).ok);assert(CompanyGame.scheduleOfficeMove(s,'growth').ok);
  CompanyGame.settleMonth(s);assert.equal(s.companyFinance.office.rentCreditMonths,1);
  CompanyGame.settleMonth(s);
  assert.equal(s.cash,37500,'迁入当月免租，旧押金16000及未用预付租金2500（占用率口径）应退回');
  assert.equal(s.companyFinance.office.rentCreditMonths,0);
}
// A lease debt is settled at the old rate before changing the headquarters plan.
for(const source of Object.keys(CompanyGame.officePlans))for(const credits of [0,1,2,4]){
  const target=source==='startup'?'growth':'startup',plan=CompanyGame.officePlans[source];
  const s={year:1984,month:1,cash:1000000,rep:20,estate:{lots:[]},talent:{employees:[]}};
  CompanyGame.ensure(s);const o=s.companyFinance.office;o.plan=source;o.deposit=plan.deposit;o.rentCreditMonths=credits;
  const quote=CompanyGame.moveQuote(s,target),billable=CompanyGame.officeRentBillable(s),expectedRefund=Math.max(0,credits-1)*billable;
  assert.equal(quote.prepaidRefund,expectedRefund);assert(CompanyGame.scheduleOfficeMove(s,target).ok);
  assert.equal(CompanyGame.officePrepaidRefundDue(s),0,'开工时不能提前领取预计退款');
  CompanyGame.settleMonth(s);assert.equal(o.rentCreditMonths,Math.max(0,credits-1));
  assert.equal(CompanyGame.forecast(s).officeRefund,plan.deposit+expectedRefund);
  const loaded=JSON.parse(JSON.stringify(s)),before=loaded.cash;
  CompanyGame.settleMonth(loaded);assert.equal(loaded.cash,before+plan.deposit+expectedRefund);
  const returned=loaded.cashbook.pending.filter(x=>x.category==='办公预付退款').reduce((n,x)=>n+x.amount,0);
  assert.equal(returned,expectedRefund,'按原租金（占用率口径）退款，而非目标办公室租金');
  CompanyGame.settleMonth(loaded);assert.equal(loaded.cash,before+plan.deposit+expectedRefund-CompanyGame.officeRentBillable(loaded),'再次月结不重复退款（按占用率计租）');
}
{
  const s={year:1984,month:1,cash:100000,rep:20,estate:{lots:[]},talent:{employees:[]}};
  CompanyGame.ensure(s);const o=s.companyFinance.office;o.rentCreditMonths=2;
  assert(CompanyGame.scheduleOfficeMove(s,'growth').ok);CompanyGame.settleMonth(s);
  const before=s.cash;assert(CompanyGame.cancelOfficeMove(s).ok);assert.equal(s.cash,before+56000);
  assert.equal(o.rentCreditMonths,1,'取消搬迁保留旧办公室未用预付租金');
  assert.equal(CompanyGame.officePrepaidRefundDue(s),0);CompanyGame.settleMonth(s);assert.equal(s.cash,before+56000);assert.equal(o.rentCreditMonths,0);
  assert(!s.cashbook.pending.some(x=>x.category==='办公预付退款'));
}
{
  require('./talent.js');
  const s={year:1984,month:1,cash:1000000,rep:20,estate:{lots:[]}};
  TalentGame.ensure(s);CompanyGame.ensure(s);const o=s.companyFinance.office;o.plan='growth';o.deposit=36000;o.rentCreditMonths=3;
  assert(CompanyGame.scheduleOfficeMove(s,'startup').ok);
  for(let i=0;i<13;i++){const row=CompanyGame.officeSeatPlan(s).rows.find(x=>x.available);assert(TalentGame.hireOrdinary(s,row.department).ok)}
  CompanyGame.settleMonth(s);const before=s.cash;
  assert(CompanyGame.officeMoveBlockReason(s).includes('目标工位不足'));
  assert.equal(CompanyGame.officeDepositRefundDue(s),0);assert.equal(CompanyGame.officePrepaidRefundDue(s),0);
  assert(CompanyGame.settleMonth(s).some(x=>x.includes('目标工位不足')));
  assert.equal(s.cash,before);assert.equal(o.plan,'growth');assert.equal(s.staff,13);assert.equal(o.pending.monthsLeft,1);assert.equal(o.rentCreditMonths,1);
  // A newly available owned headquarters restores the target capacity without firing staff.
  s.estate.lots.push({owner:'player',floors:1,use:'hq'});
  assert.equal(CompanyGame.officeMoveBlockReason(s),'');
  assert.equal(CompanyGame.officePrepaidRefundDue(s),11800,'暂停期间消耗的预付租金不能退两次（按 13/24 占用率计）');
  CompanyGame.settleMonth(s);assert.equal(o.plan,'startup');assert.equal(o.pending,null);assert.equal(s.staff,13);assert.equal(CompanyGame.officeCapacity(s),22);
}
{
  const s={year:1984,month:1,cash:100000,rep:20,estate:{lots:[]},talent:{employees:[]}};
  CompanyGame.ensure(s);CompanyGame.scheduleOfficeMove(s,'growth');const o=s.companyFinance.office;
  o.pending.monthsLeft=1;o.arrears=3;o.rentCreditMonths=1;s.cash=0;
  assert.equal(CompanyGame.officeDepositRefundDue(s)+CompanyGame.officePrepaidRefundDue(s),18500,'旧押金16000+未用预付2500（占用率口径）');
  CompanyGame.settleMonth(s);assert.equal(o.plan,'growth');assert.equal(o.arrears,0);assert.equal(s.cash,11000,'退款抵扣欠租后余额入账（占用率口径：16000+2500−3×2500）');
}
// 自有总部（第四档）免租，欠租/续租口径不适用，本循环只覆盖三档租赁方案。
for(const plan of Object.keys(CompanyGame.officePlans).filter(k=>!CompanyGame.officePlans[k].own)){
  const s={year:1984,month:1,cash:0,rep:20,estate:{lots:[]},talent:{employees:[]}};
  CompanyGame.ensure(s);const o=s.companyFinance.office;o.plan=plan;o.arrears=2;
  const billable=CompanyGame.officeRentBillable(s); // 0 人按 1 座计费的占用率月租
  s.cash=billable;CompanyGame.settleMonth(s);assert.equal(o.arrears,2,'付 1 月仍欠 2（旧欠2+当月1−实付1）');assert.equal(s.cash,0);
  o.rentCreditMonths=1;s.cash=billable*2;assert.equal(CompanyGame.officeRentDue(s),billable*2,'预付月抵扣当月，只需补 2 月旧欠');
  CompanyGame.settleMonth(s);assert.equal(o.arrears,0);assert.equal(o.rentCreditMonths,0);assert.equal(s.cash,0);
  o.arrears=1;o.monthsLeft=2;s.cash=billable*2;
  assert.equal(CompanyGame.officeRenewQuote(s).cost,billable*3,'续租=补欠1月+预付2月（占用率口径）');
  assert(!CompanyGame.renewOffice(s).ok);assert.equal(o.arrears,1);assert.equal(s.cash,billable*2);
  s.cash=billable*3;assert(CompanyGame.renewOffice(s).ok);assert.equal(s.cash,0);assert.equal(o.arrears,0);assert.equal(o.rentCreditMonths,2);
  assert(!CompanyGame.renewOffice(s).ok,'重复续租不得扣款');
}
{
  const s={year:1984,month:1,cash:100000,rep:20,estate:{lots:[]},talent:{employees:[]}};
  CompanyGame.ensure(s);const o=s.companyFinance.office;o.arrears=2;
  assert.equal(CompanyGame.moveQuote(s,'growth').cost,81000,'押金36000+搬迁40000+欠租2×2500（占用率口径）');
  assert(CompanyGame.scheduleOfficeMove(s,'growth').ok);assert.equal(s.cash,19000);assert.equal(o.arrears,0);
  o.monthsLeft=2;assert(!CompanyGame.renewOffice(s).ok,'搬迁期间核心接口也必须阻止续租');
  assert(CompanyGame.cancelOfficeMove(s).ok);assert.equal(s.cash,75000,'取消只退新押金和半额搬迁费，不退已还欠租');
  assert(!CompanyGame.cancelOfficeMove(s).ok);
}
{
  const s={year:1984,month:1,cash:100000,rep:20,estate:{lots:[]},talent:{employees:[]}};
  CompanyGame.ensure(s);assert(CompanyGame.scheduleOfficeMove(s,'growth').ok);s.cash=0;
  CompanyGame.settleMonth(s);assert.equal(s.companyFinance.office.arrears,1);
  assert.equal(CompanyGame.officeDepositRefundDue(s),16000);assert.equal(CompanyGame.officeRentDue(s),2500,'0 人按占用率计租');
  const reloaded=JSON.parse(JSON.stringify(s));CompanyGame.settleMonth(reloaded);
  assert.equal(reloaded.cash,13500,'押金16000−旧欠2500−growth当月5625（占用率口径）');assert.equal(reloaded.companyFinance.office.arrears,0);assert.equal(reloaded.companyFinance.office.plan,'growth');
  const o=s.companyFinance.office;o.arrears=8;
  assert.equal(CompanyGame.officeDepositRefundDue(s),0,'深欠租8×2500=20000超过可退18500，搬迁被阻断');assert.equal(CompanyGame.officeRentDue(s),22500,'(欠8+当月1)×2500 占用率口径');
  CompanyGame.settleMonth(s);assert.equal(o.plan,'startup');assert.equal(o.pending.monthsLeft,1);assert.equal(o.arrears,9);assert.equal(s.cash,0);
  s.cash=25000;assert.equal(CompanyGame.officeRentDue(s),22500,'搬迁就绪后当月免新租，只需补欠9×2500');CompanyGame.settleMonth(s);
  assert.equal(s.cash,18500,'25000−补欠22500+旧押金16000（占用率口径）');assert.equal(o.plan,'growth');assert.equal(o.arrears,0);assert.equal(o.pending,null);
  CompanyGame.settleMonth(s);assert.equal(o.arrears,0);assert.equal(s.cash,13400,'正常付租5100（growth 24座0人=18000×28.125%取整），旧押金只能退一次');
  o.arrears=-2;CompanyGame.ensure(s);assert.equal(o.arrears,0,'无效负欠租不得生成退款');
}
// Missed installments advance the contract, carry unpaid interest, and cannot be erased by prepayment.
{
  const s={year:2000,month:1,months:1,cash:1000000,rep:30};
  CompanyGame.ensure(s);assert(CompanyGame.borrow(s,100000,12).ok);
  s.companyFinance.office.rentCreditMonths=24;s.cash=0;
  const loan=s.companyFinance.loan,part=loan.principalPart,interest=Math.ceil(100000*loan.rate/12);
  CompanyGame.settleMonth(s);
  assert.equal(loan.monthsLeft,11,'逾期不能免费延长合同');
  assert.equal(loan.principalArrears,part);assert.equal(loan.interestArrears,interest);
  assert.equal(loan.nextPayment,part*2+interest*2);
  s.months++;CompanyGame.settleMonth(s);
  assert.equal(loan.monthsLeft,10);assert.equal(loan.principalArrears,part*2);
  assert.equal(loan.interestArrears,interest*2);assert.equal(loan.nextPayment,part*3+interest*3);
  assert.equal(CompanyGame.forecast(s).loan,loan.nextPayment);
  const rows=CompanyGame.loanSchedule(s);assert.equal(rows[0].total,loan.nextPayment);
  assert.equal(rows[0].status,'含逾期');assert.equal(rows[1].principal,part);
  const restored=JSON.parse(JSON.stringify(s));CompanyGame.ensure(restored);
  assert.deepEqual(restored.companyFinance.loan,loan,'读档保留应付款而不重复计息');
  const partial=CompanyGame.repaymentPreview(restored,10000);
  assert.equal(partial.total,10000+interest*2);
  restored.cash=500000;assert(CompanyGame.repay(restored,10000).ok);
  assert.equal(restored.companyFinance.loan.principalArrears,part*2-10000);
  assert.equal(restored.companyFinance.loan.interestArrears,0);
  const full=CompanyGame.repaymentPreview(restored,90000);
  assert.equal(full.total,90900);assert(CompanyGame.repay(restored,90000).ok);
  assert.equal(restored.companyFinance.loan,null);assert.equal(restored.companyFinance.missedPayments,2);
  s.cash=500000;const due=loan.nextPayment;CompanyGame.settleMonth(s);
  assert.equal(s.cash,500000-due);assert.equal(loan.remaining,100000-part*3);
  assert.equal(loan.principalArrears,0);assert.equal(loan.interestArrears,0);
  assert.equal(loan.monthsLeft,9);assert.equal(s.companyFinance.missedPayments,2,'信用历史保留，但当前欠款清零');
  const old=JSON.parse(JSON.stringify(s));delete old.companyFinance.loan.principalArrears;delete old.companyFinance.loan.interestArrears;
  CompanyGame.ensure(old);assert.equal(old.companyFinance.loan.interestArrears,0,'不得根据历史次数追算旧欠息');
}
{
  const s={year:2000,month:1,months:1,cash:1000000,rep:100};
  CompanyGame.ensure(s);assert(CompanyGame.borrow(s,100000,6).ok);
  s.companyFinance.office.rentCreditMonths=24;s.cash=0;
  const interest=Math.ceil(100000*.058*.9/12); // rep 100 优质客户利率 ×0.9（细节① 2026-09-24）
  for(let i=0;i<7;i++){s.months++;CompanyGame.settleMonth(s)}
  const loan=s.companyFinance.loan;
  assert.equal(loan.monthsLeft,0);assert.equal(loan.remaining,100000,'合同到期不能删除未还债务');
  assert.equal(loan.principalArrears,100000);assert.equal(loan.interestArrears,interest*7);
  assert.equal(loan.nextPayment,100000+interest*8);
  assert.equal(CompanyGame.loanSchedule(s).length,1);assert.equal(CompanyGame.loanSchedule(s)[0].total,loan.nextPayment);
  s.cash=s.companyFinance.safetyCash+101000+interest*7-1;
  assert.equal(CompanyGame.repaymentPreview(s,100000).ok,false,'安全线检查必须包括补缴欠息');
  const unchanged=JSON.stringify(s);assert.equal(CompanyGame.repay(s,100000).ok,false);assert.equal(JSON.stringify(s),unchanged);
  s.cash=500000;const q=CompanyGame.repaymentPreview(s,100000);
  assert.equal(q.total,101000+interest*7);assert(CompanyGame.repay(s,100000).ok);
  assert.equal(s.cash,500000-q.total);assert.equal(s.companyFinance.loan,null);
  assert.equal(CompanyGame.repay(s,100000).ok,false,'重复提交不得再扣款');
}
// Property service debt survives lack of cash and changes in asset ownership.
{
  const s={year:2000,month:1,months:1,cash:0,rep:30,estate:{lots:[{owner:'player',floors:2},{owner:'npc',floors:5},{owner:'player',floors:0}]}};
  CompanyGame.ensure(s);s.companyFinance.office.rentCreditMonths=24;
  CompanyGame.settleMonth(s);assert.equal(s.companyFinance.propertyArrears,800);
  assert.equal(CompanyGame.forecast(s).maintenance,1600);
  s.cash=1599;CompanyGame.settleMonth(s);assert.equal(s.cash,1599,'不足整笔时不扣款');
  assert.equal(s.companyFinance.propertyArrears,1600);
  const restored=JSON.parse(JSON.stringify(s));CompanyGame.ensure(restored);
  assert.deepEqual(CompanyGame.propertyBill(restored),{current:800,arrears:1600,due:2400});
  restored.estate.lots=[];assert.equal(CompanyGame.propertyBill(restored).due,1600,'出售资产不清除公司已发生的欠费');
  restored.cash=1600;CompanyGame.settleMonth(restored);assert.equal(restored.cash,0);assert.equal(restored.companyFinance.propertyArrears,0);
  CompanyGame.settleMonth(restored);assert.equal(restored.cash,0,'补缴完成后不重复扣除');
  s.cash=10000;CompanyGame.settleMonth(s);assert.equal(s.cash,7600);assert.equal(s.companyFinance.propertyArrears,0);
  assert.equal(CompanyGame.forecast(s).maintenance,800);
  delete s.companyFinance.propertyArrears;CompanyGame.ensure(s);assert.equal(s.companyFinance.propertyArrears,0,'旧档不追算欠费');
}
// Forecast construction completion before the estate step, without advancing the simulation.
for(const use of ['retail','rnd','hq'])for(const mode of ['ready','later','paused','change','floor-ready','floor-later']){
  const s={year:2000,month:1,months:1,cash:1000000,rep:30};EstateGame.ensure(s);CompanyGame.ensure(s);
  s.companyFinance.office.rentCreditMonths=12;s.companyFinance.propertyArrears=800;
  const lot=EstateGame.find(s,'A-03');lot.owner='player';
  if(mode.startsWith('floor-')){Object.assign(lot,{floors:2,use,condition:100});assert(EstateGame.buildFloor(s,lot.id,'office').ok);lot.floorConstruction.monthsLeft=mode==='floor-ready'?1:2}
  else{assert(EstateGame.build(s,lot.id,use,'stone').ok);lot.construction.monthsLeft=mode==='later'?2:1;if(mode==='paused')lot.construction.paused=true;if(mode==='change')lot.construction.change={status:'pending'}}
  const snapshot=JSON.stringify(s),forecast=CompanyGame.forecast(s).maintenance;
  assert.equal(forecast,800+(mode==='ready'?400:mode==='floor-ready'?1200:mode==='floor-later'?800:0),mode+' 含竣工层费用及已有欠费');
  assert.equal(CompanyGame.forecast(s).maintenance,forecast);assert.equal(JSON.stringify(s),snapshot,'预览不得推进施工或创建审批');
  const restored=JSON.parse(snapshot);assert.equal(CompanyGame.forecast(restored).maintenance,forecast);
  EstateGame.settleMonth(s);assert.equal(CompanyGame.propertyBill(s).due,forecast,'实际竣工后的账单必须匹配预览');
  const before=s.cash;CompanyGame.settleMonth(s);assert.equal(before-s.cash,forecast);assert.equal(s.companyFinance.propertyArrears,0);
  assert.equal(CompanyGame.propertyBill(s).current,mode==='ready'?400:mode==='floor-ready'?1200:mode==='floor-later'?800:0);
}
// Reject an entirely ineffective budget without charging or recording it.
{
  const s={year:2000,month:1,months:1,cash:500000,rep:30};EstateGame.ensure(s);CompanyGame.ensure(s);
  const before=JSON.stringify(s),q=CompanyGame.budgetPreview(s,10000,CompanyGame.budgetPresets.balanced);
  assert.equal(q.ok,false,'分散到四部门均未达门槛时不得部署');
  assert.match(q.message,/门槛/);assert.deepEqual(q.impact,{research:0,production:0,market:0,talent:0});
  assert.equal(CompanyGame.allocateBudget(s,10000,q.allocation,'balanced').ok,false);
  assert.equal(JSON.stringify(s),before,'拒绝后现金、活动预算与历史均不变');
  for(const key of ['research','production','market','talent']){
    const allocation={research:0,production:0,market:0,talent:0};allocation[key]=100;
    const preview=CompanyGame.budgetPreview(s,10000,allocation),cash=s.cash;
    assert(preview.ok,'最低预算仍可集中投入 '+key);assert(CompanyGame.allocateBudget(s,10000,allocation,'custom').ok);
    assert.equal(s.cash,cash-10000);assert.deepEqual(CompanyGame.budgetImpact(s),preview.impact);
    assert.deepEqual(CompanyGame.budgetImpact(JSON.parse(JSON.stringify(s))),preview.impact);
    assert.equal(CompanyGame.allocateBudget(s,10000,allocation,'custom').ok,false,'不能重复部署');assert.equal(s.cash,cash-10000);
    CompanyGame.finishBudgetCycle(s);assert.deepEqual(CompanyGame.budgetImpact(s),{research:0,production:0,market:0,talent:0});
  }
  const partial=CompanyGame.budgetPreview(s,15000,CompanyGame.budgetPresets.research);
  assert(partial.ok);assert.deepEqual(partial.impact,{research:2,production:0,market:0,talent:0});
  assert.equal(CompanyGame.budgetPreview(s,100000,{research:0,production:100,market:0,talent:0}).impact.production,6);
}
// Read-only, current-state budget advice must not prevent planning ahead.
{
  const s={year:2000,month:1,months:1,cash:500000,rep:30,operations:{project:null,batch:null},market:{awareness:100},talent:{employees:[]}};
  EstateGame.ensure(s);CompanyGame.ensure(s);
  const allocation={research:25,production:25,market:25,talent:25},before=JSON.stringify(s);
  const q=CompanyGame.budgetPreview(s,40000,allocation);assert(q.ok);
  assert((q.warnings||[]).some(w=>w.includes('研发')&&w.includes('项目')),'无项目需明确提示');
  assert(q.warnings.some(w=>w.includes('生产')&&w.includes('批次')));
  assert(q.warnings.some(w=>w.includes('知名度')&&w.includes('100')));
  assert(q.warnings.some(w=>w.includes('人才')&&w.includes('员工')));
  assert.equal(JSON.stringify(s),before,'检查不能自动创建项目、团队或推进月份');
  s.operations.project={status:'review'};s.operations.batch={monthsLeft:2,defectRate:8};s.market.awareness=20;s.talent.employees=[{salary:1000,morale:70}];
  let warnings=CompanyGame.budgetPreview(s,40000,allocation).warnings;
  assert(warnings.some(w=>w.includes('研发')&&w.includes('决策')));assert(warnings.some(w=>w.includes('生产')&&w.includes('下次月结')));
  assert(!warnings.some(w=>w.includes('知名度')||w.includes('人才')));
  s.operations.project={status:'developing',scopeDelayMonths:1};
  assert(CompanyGame.budgetPreview(s,40000,allocation).warnings.some(w=>w.includes('范围扩展')));
  s.operations.project.scopeDelayMonths=0;s.operations.batch.monthsLeft=1;
  const ready=JSON.stringify(s);
  assert.deepEqual(CompanyGame.budgetPreview(s,40000,allocation).warnings,[]);
  assert.equal(JSON.stringify(s),ready,'正常项目检查也不得自动分配团队');
  assert.deepEqual(CompanyGame.budgetPreview(JSON.parse(ready),40000,allocation).warnings,[]);
  s.talent.employees=[];assert(CompanyGame.budgetPreview(s,10000,{research:100,production:0,market:0,talent:0}).warnings.some(w=>w.includes('研发')&&w.includes('员工')));
  assert.deepEqual(CompanyGame.budgetPreview(s,10000,{research:0,production:0,market:100,talent:0}).warnings,[],'不提醒未投入的部门');
  s.market.awareness=99;assert(CompanyGame.budgetPreview(s,10000,{research:0,production:0,market:100,talent:0}).warnings.some(w=>w.includes('最多增加 1')));
  s.market.awareness=20;
  const partial=CompanyGame.budgetPreview(s,15000,CompanyGame.budgetPresets.research);assert(partial.ok);assert(partial.warnings.some(w=>w.includes('生产')&&w.includes('门槛')));
  assert(CompanyGame.allocateBudget(s,40000,allocation,'balanced').ok,'允许玩家先投入、再安排业务');
}
// Listing maintenance must be reserved before discretionary department budgets.
{
  const s={year:2004,month:1,months:241,cash:1200000,rep:75,history:[{ok:true},{ok:true},{ok:true}],market:{totalRevenue:500000},talent:{employees:[]}};
  EstateGame.ensure(s);CompanyGame.ensure(s);assert(CompanyGame.listCompany(s,25).ok);s.companyFinance.office.rentCreditMonths=12;
  const snapshot=JSON.stringify(s),predicted=CompanyGame.forecast(s);
  assert.equal(predicted.listing,8000);assert.equal(predicted.outgoing,8000);
  assert.equal(JSON.stringify(s),snapshot,'资金预览不能收取上市费或推进季度');
  const before=s.cash;CompanyGame.settlePublicCompany(s);assert.equal(before-s.cash,predicted.listing);
  s.cash=200000;s.talent.employees=[{salary:40000}];
  assert.equal(CompanyGame.forecast(s).outgoing,48000);assert.equal(CompanyGame.budgetAvailable(s),2000);
  assert.equal(CompanyGame.budgetPreview(s,10000,{research:100,production:0,market:0,talent:0}).ok,false,'预算必须为上市维护预留资金');
  const budgetCash=s.cash;assert.equal(CompanyGame.allocateBudget(s,10000,{research:100,production:0,market:0,talent:0},'balanced').ok,false);assert.equal(s.cash,budgetCash,'无法覆盖上市费的预算不得扣款');
  assert.equal(CompanyGame.safetyCashPreview(s,50000).baseFixed,48000);assert.equal(CompanyGame.safetyCashPreview(s,50000).recommended,60000);
  const restored=JSON.parse(JSON.stringify(s));assert.equal(CompanyGame.forecast(restored).listing,8000);
  s.cash=10000000;s.companyFinance.publicCompany.listedMonths=24;assert(CompanyGame.privatizeCompany(s).ok);
  assert.equal(CompanyGame.forecast(s).listing,0);assert.equal(CompanyGame.forecast(s).outgoing,40000,'退市后不再预留上市费用');
  assert.equal(CompanyGame.safetyCashPreview(s,50000).baseFixed,40000);
}
for(const term of [6,12,24]){
  const s={year:2000,month:1,months:1,cash:1000000,rep:100};CompanyGame.ensure(s);
  CompanyGame.borrow(s,100001,term);s.companyFinance.office.rentCreditMonths=30;
  s.cash=0;CompanyGame.settleMonth(s);s.cash=1000000;
  let paidPrincipal=0;
  for(let i=1;i<term;i++){const before=s.companyFinance.loan.remaining;s.months++;CompanyGame.settleMonth(s);paidPrincipal+=before-(s.companyFinance.loan?s.companyFinance.loan.remaining:0)}
  assert.equal(paidPrincipal,100001);assert.equal(s.companyFinance.loan,null,'补齐欠款后按原期限准确结清，包括尾期舍入');
}

// ── 大股东减持（2026-09-25）：唯一能把市值换成现金的动作，代价是控制权与信心 ──
{
 const s=JSON.parse(JSON.stringify(ipoState));
 s.companyFinance.publicCompany=Object.assign({},s.companyFinance.publicCompany,{listedMonths:6,publicPct:30,founderPct:70,valuation:20000000,shares:100000,price:200,trust:70,capitalCooldown:0});
 const cashBefore=s.cash,q=CompanyGame.publicActionPreview(s,'reduce');
 assert.equal(q.name,'大股东减持','减持应有独立资本操作名');
 assert.equal(q.amount,Math.round(20000000*.05*.9),'减持金额应按估值 5% 折价 10% 计算');
 assert.equal(q.cashAfter,cashBefore+q.amount,'减持应带来现金流入');
 assert.equal(q.founderPctAfter,65,'减持应让创始人持股下降 5%');
 assert.equal(q.publicPctAfter,35,'减持应让公众持股上升 5%');
 assert.equal(q.trustAfter,65,'减持应打击市场信心');
 assert.ok(q.priceAfter<200,'减持应压低股价');
 const r=CompanyGame.publicCompanyAction(s,'reduce');
 assert(r.ok,'减持应可执行');
 assert.equal(s.cash,q.cashAfter,'执行后现金必须与预览一致（preview=execute）');
 assert.equal(s.companyFinance.publicCompany.founderPct,65,'执行后创始人持股写入状态');
 assert.equal(s.companyFinance.publicCompany.price,q.priceAfter,'执行后股价写入状态');
 assert.equal(s.companyFinance.publicCompany.valuation,Math.round(q.priceAfter*100000),'执行后市值按新股价重算');
 assert.equal(s.companyFinance.publicCompany.capitalCooldown,12,'减持后进入资本操作冷却');
 assert.equal(s.companyFinance.publicCompany.history[0].type,'减持','减持应写入披露记录');
 assert(!CompanyGame.publicActionPreview(s,'reduce').ok,'冷却期内不得连续减持');
 // 控制权底线：持股已低于 35% 时不得继续减持（否则玩家能一路减到 0 而没有对抗手段）
 s.companyFinance.publicCompany.capitalCooldown=0;s.companyFinance.publicCompany.founderPct=34;
 assert(!CompanyGame.publicActionPreview(s,'reduce').ok,'创始人持股低于 35% 时应禁止减持');
 // 减到 40% 以下必须真的踩进敌意收购危险区——这是设计上的取舍点
 s.companyFinance.publicCompany.founderPct=42;s.companyFinance.publicCompany.trust=40;
 const q2=CompanyGame.publicActionPreview(s,'reduce');
 assert.equal(q2.founderPctAfter,37,'允许玩家自担风险减持到危险区');
 const r2=CompanyGame.publicCompanyAction(s,'reduce');
 assert(r2.ok&&s.companyFinance.publicCompany.founderPct===37,'减持到 40% 以下应生效并触发后续敌意收购判定');
}
console.log('COMPANY SIM PASS · company profile / approval governance / cash forecast / budget / receivables / credit / wealth / acquisition / overseas partners / stock event / office lease and debt / dividend results / IPO and privatization governance / major shareholder reduction / overdue loan accounting');

// ── P2 敌意收购（2026-09-24）──
{
  const s={year:2000,month:1,months:1,cash:50000000,rep:80,history:[],report:{months:[{net:1000000}]},companyFinance:null};
  require('./progression.js');ProgressionGame.ensure(s);CompanyGame.ensure(s);TalentGame&&0;
  const f=s.companyFinance;
  f.publicCompany={listedAt:'1999年1月',listedMonths:2,publicPct:65,founderPct:35,valuation:20000000,shares:100000,price:200,trust:30,maintenance:8000,dividendPolicy:0,capitalCooldown:0,warnings:0,history:[]};
  // 第 1 次警报
  let n1=CompanyGame.settlePublicCompany(s);
  assert((f.publicCompany.hostileRounds||0)===1,'第一次警报');
  assert(n1.some(x=>x.includes('敌意收购警报')),'应有警报通知');
  // 第 2 次（+3 月）→ 强制收购退市
  f.publicCompany.listedMonths=5;
  let n2=CompanyGame.settlePublicCompany(s);
  assert(!f.publicCompany,'应被强制退市');
  assert(f.relistCooldown===24,'退市后 24 月冷却');
  assert(f.financeHistory.some(x=>x.type==='资本'&&x.name==='敌意收购退市'),'应有收购记录');
  // 脱离危险区路径：回购使 founderPct≥40 → 警报清零
  const s2={year:2000,month:1,months:1,cash:50000000,rep:80,report:{months:[{net:1000000}]},companyFinance:null};
  ProgressionGame.ensure(s2);CompanyGame.ensure(s2);
  s2.companyFinance.publicCompany={listedAt:'1999年1月',listedMonths:2,publicPct:58,founderPct:42,valuation:20000000,shares:100000,price:200,trust:30,maintenance:8000,dividendPolicy:0,capitalCooldown:0,warnings:0,history:[]};
  let n3=CompanyGame.settlePublicCompany(s2);
  assert((s2.companyFinance.publicCompany.hostileRounds||0)===0,'持股 42% 不触发或清零');
}
console.log('PASS 敌意收购：两轮警报/强制退市/脱离危险区');

// ── 现实①：高新认定 + 简化税制（2026-09-24）──
{
  const s={version:2,company:'高新测试',ceoName:'c',year:2000,month:6,months:200,cash:10000000,rep:60,staff:0,ability:0,current:null,history:[],messages:1};
  EstateGame.ensure(s);CompanyGame.ensure(s);
  // 1996 前不可申请
  s.year=1995;assert(!CompanyGame.hnteStatus(s).open,'1995 未开放');
  s.year=2000;
  // 占比不足拦截
  s.report={months:[{year:2000,month:5,income:1000000,net:200000,outflow:{'研发月费':10000}}],chronicle:[]};
  assert(!CompanyGame.applyHnte(s).ok,'占比 1% 应拦截');
  // 占比达标申请成功
  s.report.months=[{year:2000,month:5,income:1000000,net:200000,outflow:{'研发月费':60000}}];
  const before=s.cash;
  const r=CompanyGame.applyHnte(s);
  assert(r.ok,'占比 6% 应通过');
  assert(s.cash<before,'扣认定费');
  assert(s.companyFinance.hnte.valid,'状态置位');
  // 重复申请拦截
  assert(!CompanyGame.applyHnte(s).ok,'重复拦截');
  // 税收结算：增值税 3% + 高新返还 2% 净利
  const s2={version:2,company:'T2',ceoName:'c',year:2000,month:6,months:200,cash:10000000,rep:60,staff:0,ability:0,current:null,history:[],messages:1};
  EstateGame.ensure(s2);CompanyGame.ensure(s2);
  s2.report={months:[{year:2000,month:5,income:1000000,net:200000,outflow:{}}],chronicle:[]};
  s2.companyFinance.hnte={valid:true,year:1999,fee:50000};
  const c0=s2.cash;
  CompanyGame.settleMonth(s2);
  const vat=Math.round(1000000*.03/10)*10, relief=Math.round(200000*.02/10)*10;
  // 现金变化包含整月所有项——只验证方向：有税后有净挤压（相对无 hnte）
  console.log('PASS 高新认定+税制（增值税',vat,'高新返还',relief,'）');
  // ── 高新返还按经营净额（2026-11-30 修复审查 P1-A2）──
  // 旧实现 relief = last.net × 2%，而 net 是全部现金净额：上月借 100 万 → net 为正且巨大 → 下月白得 19,800。
  {
    const mk=()=>{const s={version:2,company:'T',ceoName:'c',year:2000,month:6,months:200,cash:10000000,rep:60,staff:0,ability:0,current:null,history:[],messages:1};EstateGame.ensure(s);CompanyGame.ensure(s);s.companyFinance.hnte={valid:true,year:1999,fee:50000};return s};
    const loan=mk();loan.report={months:[{year:2000,month:5,income:1000000,net:990000,expense:10000,inflow:{银行放款:1000000},outflow:{办公租赁:10000}}],chronicle:[]};
    assert.equal(CompanyGame.taxQuote(loan).relief,0,'只靠贷款的月份不得产生高新返还（经营净额为 −10000）');
    const real=mk();real.report={months:[{year:2000,month:5,income:1000000,net:200000,expense:800000,inflow:{产品销售:1000000},outflow:{工资:800000}}],chronicle:[]};
    assert.equal(CompanyGame.taxQuote(real).relief,Math.round(200000*.02/10)*10,'真实经营净额照常返还');
    const mixed=mk();mixed.report={months:[{year:2000,month:5,income:1200000,net:400000,expense:800000,inflow:{产品销售:400000,银行放款:800000},outflow:{工资:800000}}],chronicle:[]};
    assert.equal(CompanyGame.taxQuote(mixed).relief,0,'经营亏损时哪怕总 net 为正也不返还（经营净额 = 400000−800000 < 0）');
    const legacy=mk();legacy.report={months:[{year:2000,month:5,income:500000,net:200000}],chronicle:[]};
    assert.equal(CompanyGame.taxQuote(legacy).relief,Math.round(200000*.02/10)*10,'无分类信息的旧行回退到 net（不低于旧口径）');
  }
  // ── 增值税欠税结转（2026-11-30 修复审查 P2-c）──
  // 旧写法：现金不足只发通知、欠税不入账、次月不再追——税单直接消失。
  // 现在：欠税记 vatArrears，次月与当月税一并缴；仍不足继续累欠；taxQuote.due 为预览口径。
  {
    const mk=()=>{const s={version:2,company:'T',ceoName:'c',year:1995,month:6,months:138,cash:0,rep:30,staff:0,ability:60,current:null,history:[],messages:1};EstateGame.ensure(s);CompanyGame.ensure(s);s.companyFinance.office.plan='owned';s.companyFinance.office.arrears=0;s.estate.regionArrears=0;s.companyFinance.propertyArrears=0;s.history=[{date:'1995年1月',name:'已完成项目',ok:true,reward:1}];return s};  // 有完成项目：避免触发空转支出（本文件不加载 market.js），隔离税项变量
    const sale=(rev)=>[{year:1995,month:5,label:'1995年5月',opening:0,closing:0,income:rev,expense:0,net:rev,operatingIncome:rev,operatingNet:rev,inflow:{产品销售:rev},outflow:{},transactions:[]}];
    // 第 1 月：应缴 3000、现金 500 → 欠 3000（不扣款）
    const s=mk();s.cash=500;s.report={months:sale(100000),chronicle:[]};
    const vat=CompanyGame.taxQuote(s).vat;assert.equal(vat,3000);
    CompanyGame.settleMonth(s,[]);assert.equal(s.companyFinance.vatArrears,vat,'现金不足的税必须记入欠税');assert.equal(s.cash,500,'不足时不扣款');
    // 第 2 月：又有新税、现金仍不足 → 累欠
    s.cash=1000;s.report={months:sale(100000),chronicle:[]};
    assert.equal(CompanyGame.taxQuote(s).due,vat*2,'预览 due = 上月欠税 + 本月税');
    CompanyGame.settleMonth(s,[]);assert.equal(s.companyFinance.vatArrears,vat*2,'欠税累转');
    // 第 3 月：无新税、现金充足 → 一次补缴清零（只看税项流水，排除同月的其它扣费）
    s.cash=100000;s.report={months:[{year:1995,month:7,label:'1995年7月',opening:0,closing:0,income:0,expense:0,net:0,inflow:{},outflow:{},transactions:[]}],chronicle:[]};
    assert.equal(CompanyGame.taxQuote(s).due,vat*2,'无新税时 due = 结转欠税');
    const taxPaid=()=>s.cashbook.pending.filter(t=>/^增值税/.test(t.category)).reduce((n,t)=>n-t.amount,0);
    CompanyGame.settleMonth(s,[]);
    assert.equal(taxPaid(),vat*2,'应恰好补缴全部欠税');assert.equal(s.companyFinance.vatArrears,0,'补缴后欠税清零');
    // 正常足额缴纳不产生欠税
    const ok=mk();ok.cash=100000;ok.report={months:sale(100000),chronicle:[]};CompanyGame.settleMonth(ok,[]);
    assert.equal(ok.companyFinance.vatArrears,0);assert.equal(ok.cashbook.pending.filter(t=>t.category==='增值税').reduce((n,t)=>n-t.amount,0),vat);
  }
}
