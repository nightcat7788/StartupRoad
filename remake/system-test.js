const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const context={window:{}};vm.createContext(context);vm.runInContext(fs.readFileSync(__dirname+'/cash.js','utf8'),context);vm.runInContext(fs.readFileSync(__dirname+'/system.js','utf8'),context);
const SystemGame=context.window.SystemGame,state={company:'启示科技',cash:100000,rep:10,staff:8,history:[],estate:{lots:[]},operations:{products:[],project:null},market:{deliveries:[],orders:[],event:null},companyFinance:{loan:null},report:{annual:[]}};
SystemGame.ensure(state);
assert.equal(SystemGame.unread(state),1);
SystemGame.markAllRead(state);assert.equal(SystemGame.unread(state),0);
assert(SystemGame.achievements(state)[0].complete);
// founded 是开局白送的成就：不给现金（否则抹平出身之间的资金差异），只给声望
assert(SystemGame.claim(state,'founded').ok);assert.equal(state.cash,100000);assert.equal(state.rep,13);
assert(!SystemGame.claim(state,'founded').ok);
const milestoneState=JSON.parse(JSON.stringify(state));
milestoneState.operations.products=[{status:'active'},{status:'active'}];milestoneState.market.awareness=50;milestoneState.market.share=20;milestoneState.months=60;milestoneState.report.months=[{net:1}];
assert(SystemGame.achievements(milestoneState).find(x=>x.id==='portfolio').complete);
assert(SystemGame.achievements(milestoneState).find(x=>x.id==='breakthrough').complete);
assert(SystemGame.achievements(milestoneState).find(x=>x.id==='longevity').complete);
milestoneState.market.dealers=[{id:'d1'},{id:'d2'}];assert(SystemGame.achievements(milestoneState).find(x=>x.id==='network').complete);
// 年代限定成就：判定必须读"已发生的事实"，窗口外做同样的事不能补做。
const eraState=JSON.parse(JSON.stringify(state));
const eraDone=function(id,products){eraState.operations.products=products;return SystemGame.achievements(eraState).find(x=>x.id===id).complete};
// ──「说到做到」成就读归档表（2026-11-30 修复审查 P1-A3）──
// 2026-11-29 的 A-1 把年度目标改成结算后归档进 annualGoals[] 并把 annualGoal 置 null，
// 旧判定读 report.annualGoal.settled → 结算后恒空，成就永久不可达（上轮修复引入的回归）。
{
  const goalDone=function(report){const s=JSON.parse(JSON.stringify(state));s.report=report;return SystemGame.achievements(s).find(x=>x.id==='annual-goal').complete};
  assert.equal(goalDone({annual:[],annualGoal:null,annualGoals:[]}),false,'从未设过目标');
  assert.equal(goalDone({annual:[],annualGoal:{year:1991,kind:'revenue',value:1000},annualGoals:[]}),false,'目标进行中（未结算）');
  assert.equal(goalDone({annual:[],annualGoal:null,annualGoals:[{year:1991,kind:'revenue',value:1000,settled:true,met:true,actual:2400}]}),true,'达成并归档后必须可达成');
  assert.equal(goalDone({annual:[],annualGoal:null,annualGoals:[{year:1991,kind:'revenue',value:9999,settled:true,met:false,actual:1}]}),false,'未达成不算');
  assert.equal(goalDone({annual:[],annualGoal:{year:1991,kind:'revenue',value:1000,settled:true,met:true},annualGoals:[]}),true,'旧档：已结算但未归档的目标仍算');
  assert.equal(goalDone({annual:[],annualGoal:null}),false,'老存档没有 annualGoals 字段不得抛错');
}
assert(!eraDone('era-web',[{platform:'web',releasedYear:2005}]),'窗口外发布的互联网产品不能补做「触网」');
assert(!eraDone('era-web',[{platform:'desktop',releasedYear:1996}]),'平台对不上不能算「触网」');
assert(eraDone('era-web',[{platform:'web',releasedYear:1996}]));
assert(eraDone('era-web',[{platform:'desktop',releasedYear:1990},{platform:'web',releasedYear:1999}]));
assert(!eraDone('era-mobile',[{platform:'mobile',releasedYear:2015}]),'4G 普及后发布移动端不算「移动元年」');
assert(!eraDone('era-mobile',[{platform:'mobile',releasedYear:2008}]),'3G 发牌前发布移动端不算「移动元年」');
assert(eraDone('era-mobile',[{platform:'mobile',releasedYear:2009}]));
assert(!eraDone('era-cloud',[{platform:'cloud',releasedYear:2013}]),'云平台上线前发布不算「云上布局」');
assert(eraDone('era-cloud',[{platform:'cloud',releasedYear:2017}]));
assert(!eraDone('era-ai',[{platform:'cloud',releasedYear:2020}]));
assert(eraDone('era-ai',[{platform:'cloud',releasedYear:2024}]));
assert(!eraDone('era-ai',[{}]),'没有发布年份的老存档不能被误判为 AI 时代产品');
const contrarianState=JSON.parse(JSON.stringify(state));
const contrarianDone=function(history){contrarianState.progression={economy:{history:history}};return SystemGame.achievements(contrarianState).find(x=>x.id==='era-contrarian').complete};
assert(!contrarianDone([{choice:'稳健观望'}]),'普通应对不算逆势者');
assert(!contrarianDone([]));
assert(contrarianDone([{choice:'稳健观望'},{choice:'逆势扩张'}]));
assert(contrarianDone([{choice:'逆势投入'}]));
// 成就表本身：id 唯一、每项都有名称与说明，且年代限定项确实在册。
{
  const defs=SystemGame.achievements(state),ids=defs.map(x=>x.id);
  assert.equal(ids.length,new Set(ids).size,'成就 id 必须唯一：'+ids.filter((x,i)=>ids.indexOf(x)!==i).join(','));
  defs.forEach(function(a){assert.ok(a.name&&a.desc,a.id+' 缺少名称或说明')});
  ['era-web','era-mobile','era-cloud','era-ai','era-contrarian'].forEach(function(id){assert.ok(ids.includes(id),'缺少年代限定成就 '+id)});
  assert.ok(defs.length>=23,'成就表应有 23 项以上，实际 '+defs.length);
}
const starter={cash:100000,rep:10,staff:0,months:0,history:[],market:{agencies:[]},operations:{products:[],project:null,history:[]}};
assert.equal(SystemGame.goals(starter).current.id,'team','开局应先引导玩家招聘，而不是前往无法承接的项目');
assert.equal(SystemGame.goals(starter).items[0].reward,3000);
assert(!SystemGame.claimGoal(starter,'team').ok);
starter.staff=1;assert.equal(SystemGame.goals(starter).current.id,'business');
assert(SystemGame.claimGoal(starter,'team').ok);assert.equal(starter.cash,103000);assert.equal(starter.rep,13,'基础 +1 叠加 team 结构奖励声望 +2');
assert(!SystemGame.claimGoal(starter,'team').ok);
starter.market.agencies.push({id:'agency',inventory:0,sold:0});assert.equal(SystemGame.goals(starter).current.id,'business','仅签约未售出不能视作完成首笔回款');
starter.market.agencies[0].inventory=20;assert.equal(SystemGame.goals(starter).current.id,'business','备货未交付仍无回款，business 未完成');
starter.market.agencies[0].sold=5;assert.equal(SystemGame.goals(starter).current.id,'strategy','首笔代理销售完成即视为首笔回款');
// 2026-09-29 回归：纯商业项目路线。项目交付条目没有 text 字段（结构是 name/date/reward/ok/...），
// 曾因 test 里写成 /项目|交付/.test(x.text||'') 永不匹配，纯项目路线卡死在起步阶段。
starter.market.agencies[0].sold=0;
starter.history.push({name:'XX 管理系统',date:'1984年5月',reward:80000,ok:true});
assert.equal(SystemGame.goals(starter).current.id,'strategy','项目交付回款（ok:true）即完成首笔回款，不依赖 text 字段');
starter.history[0].ok=false;assert.equal(SystemGame.goals(starter).current.id,'business','项目逾期（ok:false）不算首笔回款');
starter.history.length=0;starter.market.agencies[0].sold=5;
starter.operations.lastFocusPeriod='1984-1';assert.equal(SystemGame.goals(starter).current.id,'month');
// 起步 4 步做完之后必须继续给出下一阶段目标，否则第 1 个月之后 42 年没有"下一步"。
starter.months=1;assert.equal(SystemGame.goals(starter).stage.id,'growth','起步完成后应推进到立足市场阶段');
assert.equal(SystemGame.goals(starter).current.id,'orders-3','立足市场先引导完成三笔客户订单');
assert.equal(SystemGame.goals(starter).stage.count,4);
assert(!SystemGame.goals(starter).allDone);
state.operations.products.push({name:'启示终端'});assert.equal(SystemGame.goals(state).done,2);
// 阶段链必须能一路推进到行业领袖：每阶段的判定都要能真实达成，不能有写死的死目标。
const chain={cash:100000,rep:10,staff:0,months:0,history:[],estate:{lots:[]},companyFinance:{overseasChannels:[],overseasVentures:[]},
  market:{agencies:[],dealers:[],deliveries:[],store:{level:1},share:0,awareness:0},operations:{products:[],project:null,history:[],lastFocusPeriod:'1984-1'}};
SystemGame.ensure(chain);
assert.equal(SystemGame.goals(chain).stage.id,'startup');
chain.staff=8;chain.months=12;chain.operations.products=[{status:'active'}];
assert.equal(SystemGame.goals(chain).stage.id,'growth','起步四项完成即进入立足市场');
assert.equal(SystemGame.goals(chain).current.id,'orders-3','订单目标在前，未完成交付时优先引导');
chain.market.deliveries=[{id:'D1'},{id:'D2'},{id:'D3'}];
chain.market.dealers=[{id:'d1'}];assert.equal(SystemGame.goals(chain).current.id,'net-worth-1');
chain.cash=1500000;assert.equal(SystemGame.goals(chain).stage.id,'scale','立足市场四项完成即进入规模扩张');
chain.estate.lots=[{owner:'player',floors:1},{owner:'player'}];
assert.equal(SystemGame.goals(chain).current.id,'market-15');
chain.market.share=15;assert.equal(SystemGame.goals(chain).current.id,'net-worth-2');
chain.cash=4000000;assert.equal(SystemGame.goals(chain).stage.id,'legacy','规模扩张四项完成即进入行业领袖');
assert.equal(SystemGame.goals(chain).current.id,'park-3');
chain.estate.lots.push({owner:'player'});assert.equal(SystemGame.goals(chain).current.id,'own-sales-1000');
chain.operations.products=[{status:'active',sold:1000}];assert.equal(SystemGame.goals(chain).current.id,'brand-70');
chain.market.awareness=70;chain.market.share=25;assert.equal(SystemGame.goals(chain).current.id,'net-worth-3');
chain.cash=10000000;assert(SystemGame.goals(chain).allDone,'全部阶段完成后应标记 allDone');
// 精简目标链保留替代达成路径，避免纯代理 / 纯地产路线被永久卡住。
// growth[0]=orders-3（真实交付），main-product 保留自研、代理销量与自有楼宇替代。
const alt={cash:100000,rep:10,staff:8,months:12,history:[],estate:{lots:[]},companyFinance:{overseasChannels:[],overseasVentures:[]},
  market:{agencies:[{status:'active',sold:500}],deliveries:[{id:'D1'},{id:'D2'},{id:'D3'}],campaigns:[],dealers:[],store:{level:1},share:0,awareness:0},operations:{products:[],project:null,history:[],lastFocusPeriod:'1984-1'}};
SystemGame.ensure(alt);
assert(SystemGame.goals(alt).stages[1].items[0].complete,'纯代理路线完成三笔交付即完成立足市场首项');
assert(SystemGame.goals(alt).stages[1].items.some(x=>x.id==='main-product'&&x.complete),'代理路线靠累计销量 500 件也算形成主营业务');
alt.estate.lots=[{owner:'player',floors:1}];alt.market.agencies=[];
SystemGame.ensure(alt);
assert(SystemGame.goals(alt).stages[1].items.some(x=>x.id==='main-product'&&x.complete),'地产路线靠自有楼宇也算形成主营业务');
assert.equal(SystemGame.goals(chain).current,null);
// 已跨阶段但漏领的奖励不能被吞掉：pendingRewards 必须跨全部阶段扫描，而不只看当前阶段。
const totalGoals=SystemGame.goals(chain).stages.reduce((n,r)=>n+r.items.length,0);
assert.equal(SystemGame.goals(chain).pendingRewards.length,totalGoals);
assert(SystemGame.claimGoal(chain,'team').ok,'跨阶段的目标仍可领取');
assert(!SystemGame.goals(chain).pendingRewards.some(x=>x.id==='team'));
assert.equal(SystemGame.goals(chain).pendingRewards.length,totalGoals-1);
assert.equal(SystemGame.goals(chain).stages[0].items[0].claimed,true,'领取状态要回写到起始阶段，UI 才能显示已领取');
assert(SystemGame.setSettings(state,'compact',false).ok);assert.equal(state.system.settings.density,'compact');
state.companyFinance={missedPayments:3,loan:{amount:100000,remaining:90000,monthsLeft:9,nextPayment:18000,principalArrears:8000,interestArrears:500}};
assert.equal(SystemGame.messages(state).find(x=>x.target==='bank').title,'贷款存在逾期');
const overdueMessageId=SystemGame.messages(state).find(x=>x.target==='bank').id;
state.companyFinance.propertyArrears=800;
assert(SystemGame.messages(state).some(x=>x.target==='finance'&&x.text.includes('800')));
state.companyFinance.propertyArrears=0;
assert(!SystemGame.messages(state).some(x=>x.id.startsWith('property-arrears-')));
state.companyFinance.loan.principalArrears=state.companyFinance.loan.interestArrears=0;
state.companyFinance.loan.nextPayment=9000;
assert.equal(SystemGame.messages(state).find(x=>x.target==='bank').title,'贷款待还款');
assert.notEqual(SystemGame.messages(state).find(x=>x.target==='bank').id,overdueMessageId);
SystemGame.recordNotices(state,['专项预算本期已结算']);
let notice=SystemGame.messages(state).find(x=>x.text==='专项预算本期已结算');
assert.equal(notice.actionable,false,'月结结果是通知，不是待办');
assert.equal(SystemGame.messages(state).find(x=>x.id==='welcome').actionable,false);
assert.equal(SystemGame.messages(state).find(x=>x.target==='bank').actionable,false,'自动正常还款是提醒');
const stored=JSON.stringify(state.system.notifications);
SystemGame.markRead(state,notice.id);assert(SystemGame.messages(state).find(x=>x.id===notice.id).read);
assert.equal(JSON.stringify(state.system.notifications),stored,'显示分类和已读状态不得写回历史通知');
state.companyFinance.loan.principalArrears=8000;state.companyFinance.propertyArrears=800;
state.market.orders=[{id:'CHECK',status:'open',customer:'客户',productName:'终端',qty:2,monthsLeft:1}];
state.progression={economy:{pending:{id:'CHECK',title:'历史决策',desc:'请选择'}}};
let tasks=SystemGame.messages(state).filter(x=>x.actionable);
assert.equal(tasks.length,4,'订单、贷款逾期、物业欠费与历史决策属于待办');
SystemGame.markAllRead(state);assert.equal(SystemGame.unread(state),0);
assert.equal(SystemGame.messages(state).filter(x=>x.actionable).length,4,'全部已读不代表业务已处理');
assert.equal(state.companyFinance.propertyArrears,800);assert.equal(state.market.orders[0].status,'open');
assert(SystemGame.messages(JSON.parse(JSON.stringify(state))).find(x=>x.id===notice.id).read);
state.companyFinance.governance={pending:[{id:'REQ-1-1',title:'研发设备专项投入',department:'研发部',amount:18000,expires:2,status:'pending'},{id:'REQ-1-2',status:'approved'}]};
state.operations.project={id:'RD-1',name:'测试终端',status:'review',milestone:'prototype'};
const businessBefore=JSON.stringify([state.companyFinance,state.operations,state.cash]);
assert(!SystemGame.messages(state).some(x=>x.target==='governance'),'精简模式不再生成权限审批待办');
let milestone=SystemGame.messages(state).find(x=>x.target==='research');
assert(milestone&&milestone.actionable,'等待研发决策必须进入待办');
SystemGame.markRead(state,milestone.id);
assert.equal(JSON.stringify([state.companyFinance,state.operations,state.cash]),businessBefore,'生成和阅读消息不改变业务状态');
assert(SystemGame.messages(JSON.parse(JSON.stringify(state))).find(x=>x.id===milestone.id).read);
assert(milestone.title.includes('原型评审'));
state.operations.project.prototypeReview='continue';
const featureTask=SystemGame.messages(state).find(x=>x.target==='research');
assert(featureTask&&!featureTask.read&&featureTask.id!==milestone.id,'原型评审后的功能取舍也是独立待办');
state.companyFinance.governance.pending[0].status='expired';
assert(!SystemGame.messages(state).some(x=>x.target==='governance'),'审批历史不会重新进入待办');
state.operations.project.status='developing';state.operations.project.milestone=null;
assert(!SystemGame.messages(state).some(x=>x.id===milestone.id));
state.operations.project.status='review';state.operations.project.milestone='testing';
let testing=SystemGame.messages(state).find(x=>x.target==='research');
assert(testing&&!testing.read&&testing.id!==milestone.id,'下一阶段必须独立提醒');
state.operations.project.status='ready';state.operations.project.milestone=null;
assert(SystemGame.messages(state).some(x=>x.target==='research'&&x.title.includes('等待发布')),'发布提醒直达研发工作台');
assert(!SystemGame.messages(state).some(x=>x.id===testing.id));
state.operations.project=null;assert(!SystemGame.messages(state).some(x=>x.target==='research'));
console.log('SYSTEM SIM PASS · messages / achievements / rewards / goals / settings / current vs historical loan arrears / governance and research tasks');
