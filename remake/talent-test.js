const assert=require('node:assert/strict');
global.window=global;
require('./company.js');
require('./talent.js');
require('./operations.js');

// Compare with an identical no-budget settlement to isolate actual morale contribution.
for(const scenario of [{morale:[]},{morale:[100,100]},{morale:[70,97,100]},{morale:[70,70,70]},{morale:[70],unpaid:true}]){
  const s={year:2000,month:1,months:1,cash:1000000,rep:30};TalentGame.ensure(s);s.talent.ceo.ability=60;
  scenario.morale.forEach(value=>{assert(TalentGame.hireOrdinary(s,'研发部').ok);s.talent.employees.at(-1).morale=value});
  assert(CompanyGame.allocateBudget(s,20000,{research:0,production:0,market:0,talent:100},'custom').ok);
  if(scenario.unpaid)s.cash=0;
  const control=JSON.parse(JSON.stringify(s));control.companyFinance.budget.active=null;
  const restored=JSON.parse(JSON.stringify(s)),notices=TalentGame.settleMonth(s);TalentGame.settleMonth(control);
  const gains=s.talent.employees.map((e,i)=>e.morale-control.talent.employees[i].morale),gain=gains.reduce((n,v)=>n+v,0),count=gains.filter(v=>v>0).length;
  const note=notices.find(x=>x.includes('人才专项预算'));
  assert(note,'已部署的人才预算应有本期结果');
  if(gain)assert(note.includes(count+' 名员工')&&note.includes('合计 +'+gain),'显示实际受益人数和增益合计：'+note);
  else assert(note.includes(scenario.unpaid?'薪资支付失败':scenario.morale.length?'上下限':'没有员工'),'不能对没有实际受益对象的预算虚报加成：'+note);
  assert.equal(s.cash,control.cash,'反馈修正不改变工资扣款');
  assert.deepEqual(TalentGame.settleMonth(restored),notices,'读档后的结算反馈一致');
  CompanyGame.finishBudgetCycle(s);assert(!TalentGame.settleMonth(s).some(x=>x.includes('人才专项预算')));
}
const state={year:1984,month:1,cash:1000000,rep:10,estate:{lots:[]}};
TalentGame.ensure(state);
assert.equal(state.staff,0);
assert.equal(state.ability,0);
assert.equal(TalentGame.payroll(state),220);
assert.equal(TalentGame.nationalAnnualWage(1984),961);
assert.equal(TalentGame.nationalAnnualWage(2025),71590);
assert.equal(TalentGame.nationalAnnualWage(2026),71590);
assert.equal(TalentGame.ordinaryQuote(state,'管理部').salary,160);
assert.equal(state.talent.candidates.find(c=>c.id==='C01').salary,360);
assert.equal(TalentGame.courses.management.cost,450);
assert.equal(state.talent.candidateYear,1984);
assert.equal(state.talent.candidates.find(c=>c.id==='C04').role,'桌面应用工程师');
assert.equal(state.talent.candidates.find(c=>c.id==='C01').role,'微机系统工程师');
const eraTalent={year:1992,month:1,cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(eraTalent);
assert.equal(eraTalent.talent.candidates.find(c=>c.id==='C04').role,'桌面应用工程师');
eraTalent.year=1993;assert(TalentGame.refresh(eraTalent).ok);
assert.equal(eraTalent.talent.candidateYear,1993);
const webCandidate=eraTalent.talent.candidates.find(c=>c.id.endsWith('04'));
assert.equal(webCandidate.role,'网站开发工程师');
assert(TalentGame.hire(eraTalent,webCandidate.id).ok);
assert.equal(eraTalent.talent.employees[0].talent,'Web 应用开发');
eraTalent.year=2009;assert(TalentGame.refresh(eraTalent).ok);
assert.equal(eraTalent.talent.candidateYear,2009);
assert.equal(eraTalent.talent.candidates.find(c=>c.id.endsWith('04')).role,'移动应用工程师');
eraTalent.year=2022;assert(TalentGame.refresh(eraTalent).ok);
assert.equal(eraTalent.talent.candidates.find(c=>c.id.endsWith('04')).role,'AI 应用工程师');
assert.equal(eraTalent.talent.candidates.find(c=>c.id.endsWith('01')).role,'AI 算法工程师');
assert.equal(eraTalent.talent.employees[0].role,'网站开发工程师','已入职员工的岗位不应被新技术时代追改');
const annualMarket={year:1984,month:1,cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(annualMarket);
const initialIds=annualMarket.talent.candidates.map(c=>c.id);
assert.equal(TalentGame.renewAnnualMarket(annualMarket),null);
annualMarket.year=1985;
assert.match(TalentGame.renewAnnualMarket(annualMarket),/人才市场/);
assert.equal(annualMarket.cash,100000);
assert.equal(annualMarket.talent.candidateYear,1985);
assert(annualMarket.talent.candidates.every(c=>!initialIds.includes(c.id)));
assert.equal(TalentGame.renewAnnualMarket(annualMarket),null,'同一年不能重复免费换届');
assert(TalentGame.hire(annualMarket,annualMarket.talent.candidates.find(c=>c.id.endsWith('04')).id).ok);
const annualCash=annualMarket.cash,annualHireRole=annualMarket.talent.employees[0].role;
annualMarket.year=1993;
assert.match(TalentGame.renewAnnualMarket(annualMarket),/人才市场/);
assert.equal(annualMarket.cash,annualCash);
assert.equal(annualMarket.staff,1);
assert.equal(annualMarket.talent.employees[0].role,annualHireRole);
assert.equal(annualMarket.talent.candidates.find(c=>c.id.endsWith('04')).role,'网站开发工程师');
const annualRestored=JSON.parse(JSON.stringify(annualMarket));
TalentGame.ensure(annualRestored);
assert.equal(annualRestored.talent.candidateYear,1993);
assert.deepEqual(annualRestored.talent.candidates,annualMarket.talent.candidates);
const legacyCandidate={year:1984,month:1,cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(legacyCandidate);
legacyCandidate.talent.candidates.find(c=>c.id==='C04').role='前端工程师';
Object.assign(legacyCandidate.talent.candidates.find(c=>c.id==='C01'),{role:'软件工程师',talent:'算法专家'});
delete legacyCandidate.talent.refreshes;
delete legacyCandidate.talent.candidateYear;
TalentGame.ensure(legacyCandidate);
assert.equal(legacyCandidate.talent.candidates.find(c=>c.id==='C04').role,'桌面应用工程师');
assert.equal(legacyCandidate.talent.candidates.find(c=>c.id==='C01').role,'微机系统工程师');
assert.equal(legacyCandidate.talent.candidates.find(c=>c.id==='C01').talent,'DOS 系统适配');
assert.equal(legacyCandidate.talent.candidateYear,1984);
assert.equal(legacyCandidate.talent.refreshes,0);
assert(TalentGame.refresh(legacyCandidate).ok);
assert.equal(legacyCandidate.talent.candidates[0].id,'C0101');
assert.equal(state.talent.ceo.name,'创业者');
const founder={year:1984,month:1,ceoName:'林远',cash:10000,rep:10,estate:{lots:[]}};
TalentGame.ensure(founder);
assert.equal(founder.talent.ceo.name,'林远');
assert.equal(founder.staff,0);
assert.equal(founder.ability,0);
assert.equal(TalentGame.dismiss(founder,'CEO').ok,false);
TalentGame.settleMonth(founder);
assert.equal(founder.cash,9780);
founder.cash=0;
TalentGame.settleMonth(founder);
assert.equal(TalentGame.arrears(founder),220);
founder.cash=10000;
assert(TalentGame.payArrears(founder).ok);
assert.equal(TalentGame.arrears(founder),0);
assert.equal(founder.cash,9780);
TalentGame.settleMonth(founder);
assert.equal(founder.cash,9560);
const restored=JSON.parse(JSON.stringify(founder));delete restored.talent.ceo;
TalentGame.ensure(restored);
assert.equal(restored.talent.ceo.name,'林远');
assert.equal(restored.talent.ceo.salary,220);
const ceoTraining={year:1984,month:1,ceoName:'林远',cash:30000,rep:10,estate:{lots:[]}};
TalentGame.ensure(ceoTraining);
assert.equal(TalentGame.train(ceoTraining,'CEO','tech').ok,false);
assert(TalentGame.train(ceoTraining,'CEO','management').ok);
assert.equal(ceoTraining.cash,29550);
assert.equal(ceoTraining.staff,0);
assert.equal(ceoTraining.ability,0);
assert.equal(TalentGame.train(ceoTraining,'CEO','management').ok,false);
TalentGame.settleMonth(ceoTraining);
assert.equal(ceoTraining.talent.ceo.ability,65);
assert.equal(ceoTraining.talent.training[0].monthsLeft,1);
const ceoResumed=JSON.parse(JSON.stringify(ceoTraining));
TalentGame.ensure(ceoResumed);
TalentGame.settleMonth(ceoResumed);
assert.equal(ceoResumed.talent.ceo.ability,73);
assert.equal(ceoResumed.talent.training.length,0);
assert.match(ceoResumed.talent.ceo.history[0],/完成项目管理/);
assert.equal(ceoResumed.cash,29110);
assert.equal(ceoResumed.staff,0);
assert.equal(ceoResumed.ability,0);
assert(TalentGame.hireOrdinary(ceoResumed,'研发部').ok);
const ceoLedMorale=ceoResumed.talent.employees[0].morale;
TalentGame.settleMonth(ceoResumed);
// 2026-09-26 员工个性：trait 士气基线（impulsive -1 等）并入结算，Δ=3+基线
assert.equal(ceoResumed.talent.employees[0].morale,ceoLedMorale+3+TalentGame.traitMoraleBase(ceoResumed.talent.employees[0]));
assert.equal(TalentGame.train(ceoResumed,'CEO','management').ok,true);
ceoResumed.talent.ceo.ability=100;
assert.equal(TalentGame.train(ceoResumed,'CEO','management').ok,false);
const leadership={year:1984,month:1,ceoName:'林远',cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(leadership);
assert(TalentGame.hireOrdinary(leadership,'研发部').ok);
const moraleBefore=leadership.talent.employees[0].morale;
TalentGame.settleMonth(leadership);
assert.equal(leadership.talent.employees[0].morale,moraleBefore+2+TalentGame.traitMoraleBase(leadership.talent.employees[0]));
assert.equal(TalentGame.payroll(leadership),410);
const maxedEmployee=leadership.talent.employees[0];maxedEmployee.ability=100;
const cashBeforeMaxedTraining=leadership.cash;
assert.equal(TalentGame.train(leadership,maxedEmployee.id,'tech').ok,false,'满级员工不能支付无效培训');
assert.equal(leadership.cash,cashBeforeMaxedTraining);
assert.equal(leadership.talent.training.length,0);
assert.equal(TalentGame.bonusPreview(state).ok,false);
assert(TalentGame.ordinaryQuote(state,'研发部').ok);
assert(TalentGame.hireOrdinary(state,'研发部').ok);
assert.equal(state.staff,1);
assert.equal(state.cash,999810);
assert.equal(state.talent.employees[0].role,'初级工程师');
assert(TalentGame.hire(state,'C01').ok);
assert.equal(state.staff,2);
const hire=state.talent.employees.find(e=>e.name==='吴昊');
const performanceBefore=hire.ability;
const preview=TalentGame.performancePreview(state,hire.id);
assert.equal(preview.period,'1984-Q1');
assert.equal(preview.rating,'A');
assert(TalentGame.applyPerformancePlan(state,hire.id,'growth').ok);
assert.equal(TalentGame.applyPerformancePlan(state,hire.id,'coaching').ok,false);
assert.equal(state.talent.development.length,1);
TalentGame.settleMonth(state);
TalentGame.settleMonth(state);
assert.equal(hire.ability,performanceBefore+6);
const cappedReview={year:1984,month:1,cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(cappedReview);assert(TalentGame.hireOrdinary(cappedReview,'研发部').ok);
const cappedEmployee=cappedReview.talent.employees[0];cappedEmployee.ability=100;cappedEmployee.morale=100;
const reviewCash=cappedReview.cash;
assert.equal(TalentGame.applyPerformancePlan(cappedReview,cappedEmployee.id,'growth').ok,false,'满级满士气不应支付无收益方案');
assert.equal(cappedReview.cash,reviewCash);
assert(TalentGame.applyPerformancePlan(cappedReview,cappedEmployee.id,'review').ok,'可以免费记录季度评估');
assert.equal(cappedReview.cash,reviewCash);
assert.equal(cappedReview.talent.performanceHistory[0].cost,0);
assert.equal(TalentGame.applyPerformancePlan(cappedReview,cappedEmployee.id,'review').ok,false,'同季度不可重复评估');
const partialGrowth={year:1984,month:1,cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(partialGrowth);assert(TalentGame.hireOrdinary(partialGrowth,'研发部').ok);
const nearCap=partialGrowth.talent.employees[0];nearCap.ability=98;nearCap.morale=98;
assert.deepEqual(TalentGame.performanceImpact(nearCap,'growth').abilityGain,2);
assert(TalentGame.applyPerformancePlan(partialGrowth,nearCap.id,'growth').ok);
assert.equal(nearCap.morale,100);
TalentGame.settleMonth(partialGrowth);
assert(TalentGame.settleMonth(partialGrowth).some(x=>x.includes('能力 +2')),'月结应报告实际能力增量');
assert.equal(nearCap.ability,100);
// #15 导师辅导能力收益随当前能力递减，不再白送
const coachState={year:1984,month:1,cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(coachState);assert(TalentGame.hireOrdinary(coachState,'研发部').ok);
var ce=coachState.talent.employees[0];
var cBefore=ce.ability;assert(TalentGame.applyPerformancePlan(coachState,ce.id,'coaching').ok);assert.equal(ce.ability,cBefore+2,'低能力员工导师辅导应 +2');
ce.ability=80;coachState.month=4;var cBefore2=ce.ability;assert(TalentGame.applyPerformancePlan(coachState,ce.id,'coaching').ok);assert.equal(ce.ability,cBefore2+1,'80 能力员工导师辅导应降至 +1');
ce.ability=95;coachState.month=7;var cBefore3=ce.ability;assert(TalentGame.applyPerformancePlan(coachState,ce.id,'coaching').ok);assert.equal(ce.ability,cBefore3,'95 能力员工导师辅导无能力收益');
const emptyRecruitState={year:1984,month:1,cash:1000,rep:10,estate:{lots:[]}};
TalentGame.ensure(emptyRecruitState);emptyRecruitState.talent.candidates=[];
assert.equal(TalentGame.recruitmentStatus(emptyRecruitState).mode,'empty');assert(TalentGame.refresh(emptyRecruitState).ok);assert.equal(emptyRecruitState.talent.candidates.length,6);assert.equal(emptyRecruitState.cash,950);
const populatedRecruitState={year:1984,month:1,cash:1000,rep:10,estate:{lots:[]}};
TalentGame.ensure(populatedRecruitState);
const previousCandidates=populatedRecruitState.talent.candidates.map(c=>c.id);
assert(TalentGame.refresh(populatedRecruitState).ok);
assert.equal(populatedRecruitState.cash,950);
assert.equal(populatedRecruitState.talent.candidates.length,6);
assert(populatedRecruitState.talent.candidates.every(c=>!previousCandidates.includes(c.id)),'付费刷新应换一批候选人，而非微调原名单');
const fullRecruitState={year:1984,month:1,cash:1000,rep:10,estate:{lots:[]}};
TalentGame.ensure(fullRecruitState);fullRecruitState.talent.employees=Array.from({length:TalentGame.capacity(fullRecruitState)},function(_,i){return {id:'F'+i,name:'满编员工'+i,dept:'研发部',role:'工程师',ability:50,morale:70,salary:4000,level:1,history:[]}});
assert.equal(TalentGame.recruitmentStatus(fullRecruitState).mode,'full');assert.equal(TalentGame.refresh(fullRecruitState).ok,false);assert.equal(fullRecruitState.cash,1000);
const cashRecruitState={year:1984,month:1,cash:10,rep:10,estate:{lots:[]}};TalentGame.ensure(cashRecruitState);assert.equal(TalentGame.recruitmentStatus(cashRecruitState).mode,'cash');assert.equal(TalentGame.refresh(cashRecruitState).ok,false);
const eliminationState={year:1984,month:1,cash:100000,rep:10,estate:{lots:[]}};TalentGame.ensure(eliminationState);CompanyGame.ensure(eliminationState);const eliminationSnapshot=JSON.stringify(eliminationState),eliminationPreview=TalentGame.candidateEliminationPreview(eliminationState,'C02','fit');assert(eliminationPreview.ok);assert.equal(eliminationPreview.cashAfter,eliminationState.cash);assert.equal(eliminationPreview.staffAfter,eliminationState.staff);assert(eliminationPreview.alternative&&eliminationPreview.alternative.id!=='C02');assert.equal(JSON.stringify(eliminationState),eliminationSnapshot);const eliminationCash=eliminationState.cash,eliminationStaff=eliminationState.staff;assert(TalentGame.eliminateCandidate(eliminationState,'C02','experience').ok);assert.equal(eliminationState.cash,eliminationCash);assert.equal(eliminationState.staff,eliminationStaff);assert(!eliminationState.talent.candidates.some(c=>c.id==='C02'));assert.equal(eliminationState.talent.rejectionHistory[0].reason,'经验方向不符');assert.match(eliminationState.talent.history[0].text,/未进入本轮招聘/);assert(!TalentGame.eliminateCandidate(eliminationState,'C02','fit').ok);
assert(TalentGame.train(state,hire.id,'tech').ok);
const before=hire.ability;
for(let i=0;i<3;i++)TalentGame.settleMonth(state);
assert.equal(hire.ability,Math.min(100,before+12));
const promotion=TalentGame.promotionPreview(state,hire.id);
assert(promotion.ok);
assert.equal(promotion.nextLevel,2);
assert.equal(promotion.monthlyDelta,promotion.nextSalary-hire.salary);
assert(TalentGame.promote(state,hire.id).ok);
const salary=TalentGame.salaryPreview(state,hire.id);
assert.equal(salary.annualDelta,salary.monthlyDelta*12);
assert(TalentGame.raiseSalary(state,hire.id).ok);
const bonus=TalentGame.bonusPreview(state);
assert.equal(bonus.cashAfter,bonus.cashBefore-bonus.cost);
assert(TalentGame.bonus(state).ok);

const transferState={year:1984,month:1,cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(transferState);
assert(TalentGame.hireOrdinary(transferState,'研发部').ok);
assert(TalentGame.hireOrdinary(transferState,'研发部').ok);
OperationsGame.ensure(transferState);
transferState.operations.project={status:'developing',teamAllocation:{E01:100,E02:100},teamLeader:'E01'};
const transferPreview=TalentGame.transferPreview(transferState,'E02','供应链');
const researchFactorBefore=OperationsGame.projectTeam(transferState).factor;
assert(transferPreview.ok);
assert.equal(transferPreview.afterCash,99470);
assert.equal(transferPreview.targetAbilityAfter,55);
assert(TalentGame.transfer(transferState,'E02','供应链').ok);
assert.equal(transferState.talent.employees.find(e=>e.id==='E02').role,'供应链专员');
assert(OperationsGame.projectTeam(transferState).factor<researchFactorBefore);
assert.equal(TalentGame.transfer(transferState,'E02','管理部').ok,false);
assert.equal(TalentGame.transfer(transferState,'E01','销售部').ok,false);
transferState.month=4;
assert(CompanyGame.adjustOfficeSeats(transferState,'研发部',-1).ok);
assert(CompanyGame.adjustOfficeSeats(transferState,'管理部',1).ok);
assert(TalentGame.transfer(transferState,'E02','管理部').ok);

const seatHireState={year:1984,month:1,cash:1000000,rep:10,estate:{lots:[]}};
TalentGame.ensure(seatHireState);
assert(TalentGame.hireOrdinary(seatHireState,'管理部').ok);
assert(TalentGame.hireOrdinary(seatHireState,'管理部').ok);
assert.equal(TalentGame.hire(seatHireState,'C05').ok,false);
assert(CompanyGame.adjustOfficeSeats(seatHireState,'研发部',-1).ok);
assert(CompanyGame.adjustOfficeSeats(seatHireState,'管理部',1).ok);
assert(TalentGame.hire(seatHireState,'C05').ok);
const developmentState={year:1984,month:1,cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(developmentState);
assert(TalentGame.hire(developmentState,'C05').ok);
assert(TalentGame.hireOrdinary(developmentState,'研发部').ok);
const developedMorale=developmentState.talent.employees[1].morale;
assert(TalentGame.settleMonth(developmentState).some(x=>x.includes('员工发展特长')));
assert.equal(developmentState.talent.employees[1].morale,developedMorale+4+TalentGame.traitMoraleBase(developmentState.talent.employees[1]));
developmentState.cash=0;
const unpaidMorale=developmentState.talent.employees[1].morale;
assert(!TalentGame.settleMonth(developmentState).some(x=>x.includes('员工发展特长')));
assert.equal(developmentState.talent.employees[1].morale,unpaidMorale-12);

const protectedState={year:1984,month:1,cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(protectedState);
assert(TalentGame.hireOrdinary(protectedState,'研发部').ok);
protectedState.talent.employees[0].role='总经理';
assert.equal(TalentGame.promotionPreview(protectedState,'E01').ok,false);
assert.equal(TalentGame.dismiss(protectedState,'E01').ok,false);
assert.equal(protectedState.staff,1);
assert.equal(protectedState.cash,99810);

const dismissState={year:1984,month:1,cash:100000,rep:10,estate:{lots:[]}};
TalentGame.ensure(dismissState);
assert(TalentGame.hireOrdinary(dismissState,'研发部').ok);
assert(TalentGame.hireOrdinary(dismissState,'销售部').ok);
dismissState.talent.training.push({employeeId:'E02'});
dismissState.talent.development.push({employeeId:'E02'});
const dismissPreview=TalentGame.dismissPreview(dismissState,'E02');
assert.equal(dismissPreview.severance,270);
assert.equal(dismissPreview.payrollAfter,dismissPreview.payrollBefore-180);
assert(TalentGame.dismiss(dismissState,'E02').ok);
assert.equal(dismissState.cash,99360);
assert.equal(dismissState.staff,1);
assert.equal(dismissState.talent.employees[0].morale,66);
assert.equal(dismissState.talent.training.length,0);
assert.equal(dismissState.talent.development.length,0);
assert.equal(dismissState.talent.dismissalShockMonths,2);
assert.equal(dismissState.ability,49);
TalentGame.settleMonth(dismissState);
assert.equal(dismissState.ability,49);
TalentGame.settleMonth(dismissState);
assert.equal(dismissState.ability,55);
require('./estate.js');
const zoneTalent={year:1984,month:1,cash:1000,rep:20,estate:{unlockedZones:['west']}};EstateGame.ensure(zoneTalent);TalentGame.ensure(zoneTalent);zoneTalent.talent.candidates=[];zoneTalent.talent.lastRefresh=-1;assert.equal(TalentGame.recruitmentStatus(zoneTalent).refreshCost,45);assert(TalentGame.refresh(zoneTalent).ok);assert.equal(zoneTalent.cash,955);assert.equal(zoneTalent.talent.candidates.length,6);
require('./history.js');require('./progression.js');
{
  const s={year:2004,month:1,months:241,cash:1000000,rep:30};TalentGame.ensure(s);ProgressionGame.ensure(s);
  assert.equal(ProgressionGame.moralePenalty(s),1,'使用实际2004年经济数据触发士气修正');
  assert(!TalentGame.settleMonth(s).some(x=>x.includes('通胀')),'没有员工时不报告团队通胀影响');
  assert(TalentGame.hireOrdinary(s,'研发部').ok);
  assert(TalentGame.settleMonth(s).some(x=>x.includes('通胀')&&x.includes('结算修正 -1')),'有员工时明确报告修正项，而非最终净变化');
}
// 长期低士气必须真的走人：负反馈闭环 + 一次明确的挽留决策。
{
  const s={year:1990,month:1,months:72,cash:500000,rep:30,staff:0,ability:0,market:{},operations:{}};
  CompanyGame.ensure(s);TalentGame.ensure(s);OperationsGame.ensure(s);
  s.talent.employees.push({id:'E01',name:'低士气员工',dept:'研发部',role:'工程师',ability:70,morale:10,salary:2000,level:1,history:[]});
  s.talent.employees.push({id:'E02',name:'健康员工',dept:'研发部',role:'工程师',ability:70,morale:80,salary:2000,level:1,history:[]});
  TalentGame.ensure(s);
  assert.equal(s.staff,2);
  TalentGame.settleMonth(s);
  assert.equal(s.talent.employees.length,2,'第一个低士气月只警告，不立即走人');
  assert.equal(s.talent.employees.find(x=>x.id==='E01').quitRisk,1);
  assert.equal(TalentGame.quitRiskNote(s.talent.employees.find(x=>x.id==='E01')).length>0,true);
  assert.equal(TalentGame.retainPreview(s,'E02').ok,false,'没有离职风险的员工不该被收费挽留');
  const quote=TalentGame.retainPreview(s,'E01');
  assert(quote.ok&&quote.cost===1000,'挽留成本约为半个月月薪');
  const cashBefore=s.cash;
  assert(TalentGame.retainEmployee(s,'E01').ok);
  assert.equal(s.cash,cashBefore-quote.cost);
  assert.equal(s.talent.employees.find(x=>x.id==='E01').quitRisk,0,'挽留后解除离职风险');
  assert.equal(TalentGame.retainPreview(s,'E01').ok,false,'同一员工同月不能重复挽留');
  s.talent.employees.find(x=>x.id==='E01').morale=10;
  const second=TalentGame.settleMonth(s);
  assert.equal(s.talent.employees.length,2,'挽留后重新计数，不会同月立刻走人');
  s.talent.employees.find(x=>x.id==='E01').morale=10;
  const third=TalentGame.settleMonth(s);
  assert(third.some(x=>x.includes('低士气员工')&&x.includes('离职')),'连续两个月低士气必须离职');
  assert.equal(s.talent.employees.length,1);
  assert.equal(s.talent.employees[0].morale,81,'离职后剩余员工士气 -2（三次正常发薪 80→83，再扣 2）');
  assert.equal(s.rep,29,'离职必须有声望代价');
  assert(s.talent.history[0].text.includes('离职'),'离职要留在人事记录里');
}
// ===== #P4 骨干流失挂钩（2026-09-22）=====
{
  // 场景：2 月宽限期走完 → 骨干（研发部、ability>75）离职 → 在研项目冻结 2 月、mode 回 steady、导师中断
  const s={cash:5000000,year:1985,month:1,months:1,rep:30,companyFinance:{safetyCash:0},talent:{employees:[]},operations:{products:[],project:null,mode:'rush',inventory:{}},market:{}};
  global.TalentGame.ensure(s);global.OperationsGame.ensure(s);
  // 造一个骨干（研发部 ability 85）+ 一个普通员工
  s.talent.employees=[
    {id:'E01',name:'骨干',dept:'研发部',role:'工程师',talent:'',ability:85,morale:25,salary:5000,level:1,arrears:0,quitRisk:0,history:[]},
    {id:'E02',name:'普通',dept:'销售部',role:'销售专员',talent:'',ability:50,morale:90,salary:3000,level:1,arrears:0,quitRisk:0,history:[]}
  ];
  // 立项一个项目并分骨干进组
  global.OperationsGame.startProduct(s,'冻结验证','software',{route:'balanced',audience:'business',platform:'desktop',theme:'documents'});
  const p=s.operations.project;
  p.teamAllocation={E01:1,E02:0};p.teamLeader='E01';p.progress=10;
  // 骨干士气 25 < 30 连续 2 月触发离职
  global.TalentGame.settleMonth(s);   // quitRisk=1
  global.TalentGame.settleMonth(s);   // quitRisk=2 → 离职
  assert(!s.talent.employees.some(e=>e.id==='E01'),'骨干应已离职');
  assert.equal(Number(p.progressFreeze),2,'骨干离职应冻结在研项目 2 个月');
  assert.equal(s.operations.mode,'steady','rush 模式应被强制回 steady');
  assert.equal(Number(p.coachLapseMonths),2,'导师辅导应中断 2 个月');
  // 冻结月：settleMonth 不推进度（钱照扣）
  s.cash=5000000;
  const before=p.progress;
  global.OperationsGame.settleMonth(s);
  assert.equal(p.progress,before,'冻结月进度不得增加');
  assert.equal(Number(p.progressFreeze),1,'冻结计数递减到 1');
  // 导师中断期：coaching 的能力增益归零
  s.talent.employees.push({id:'E03',name:'新人',dept:'研发部',role:'工程师',talent:'',ability:60,morale:80,salary:4000,level:1,arrears:0,quitRisk:0,history:[]});
  const impact=global.TalentGame.performanceImpact(s.talent.employees[s.talent.employees.length-1],'coaching',true);
  assert.equal(impact.abilityGain,0,'中断期导师辅导能力增益应为 0');
  assert.equal(impact.coachingBlocked,true,'应标记 coachingBlocked');
  // 再过两月：冻结与中断都结束
  global.OperationsGame.settleMonth(s);
  assert.equal(Number(p.progressFreeze),0,'冻结应在 2 月后结束');
  const impact2=global.TalentGame.performanceImpact(s.talent.employees[s.talent.employees.length-1],'coaching',false);
  assert.equal(impact2.abilityGain,2,'中断结束后导师辅导恢复 +2');
}
// ── 时代特质与股权激励（2026-09-27）──
{
  // 特质池按年代进出：1985 含打字快手，1996 进网页开发者，2010 进移动开发，2020 进 AI 原住民
  const s85=TalentGame.ensure({year:1985,month:1,months:12,cash:9e9,operations:{},talent:null,estate:{lots:[]},market:null,companyFinance:null});
  const s85Pool=Object.keys(TalentGame.EMPLOYEE_TRAITS).filter(k=>{const tr=TalentGame.EMPLOYEE_TRAITS[k];return (!tr.fromYear||1985>=tr.fromYear)&&(!tr.toYear||1985<tr.toYear)});
  assert(s85Pool.includes('typewriter')&&s85Pool.includes('repair'),'1985 池应含打字/修理');
  assert(!s85Pool.includes('webdev')&&!s85Pool.includes('aifluent'),'1985 不应含 webdev/aifluent');
  const s2025=TalentGame.ensure({year:2025,month:1,months:492,cash:9e9,operations:{},talent:null,estate:{lots:[]},market:null,companyFinance:null});
  const s2025Pool=Object.keys(TalentGame.EMPLOYEE_TRAITS).filter(k=>{const tr=TalentGame.EMPLOYEE_TRAITS[k];return (!tr.fromYear||2025>=tr.fromYear)&&(!tr.toYear||2025<tr.toYear)});
  assert(!s2025Pool.includes('typewriter')&&s2025Pool.includes('aifluent')&&s2025Pool.includes('mobile'),'2025 池应无打字快手、有 aifluent/mobile');
  // 股权：1995 拒 / 2000 可授
  const s95=TalentGame.ensure({year:1995,month:1,months:132,cash:100000,operations:{},talent:null,estate:{lots:[]},market:null,companyFinance:null});
  TalentGame.hireOrdinary(s95,'研发部');const e95=s95.talent.employees[0];
  assert(!TalentGame.grantEquity(s95,e95.id).ok,'1995 年股权激励不可用（能力门槛或年代门槛拦截）');
  const s00=TalentGame.ensure({year:2000,month:1,months:192,cash:100000,operations:{},talent:null,estate:{lots:[]},market:null,companyFinance:null});
  TalentGame.ensure({year:2000,month:1,months:192,cash:100000,operations:{},talent:null,estate:{lots:[]},market:null,companyFinance:null});TalentGame.hireOrdinary(s00,'研发部');TalentGame.hireOrdinary(s00,'研发部');const e00=s00.talent.employees[s00.talent.employees.length-1];s00.talent.employees[s00.talent.employees.indexOf(e00)].ability=80;
  const g=TalentGame.grantEquity(s00,e00.id);
  assert(g.ok&&e00.equityGrant,'授予后写有 equityGrant（虚拟股权）字段');
  assert(!TalentGame.grantEquity(s00,e00.id).ok,'重复授予必须被拒');
}

console.log('TALENT SIM PASS · empty start / ordinary and specialist hire / payroll / training / transfer / promotion / dismissal / zone talent / backbone-attrition-freeze(P4)');

// ── P1 人才深化三机制（2026-09-24）──
// ① 团队协同：搭档部士气 +1 并入结算；内耗部 -1
{
  const s={year:2000,month:1,months:1,cash:1000000,rep:30};TalentGame.ensure(s);s.talent.ceo.ability=60;
  ['研发部','研发部','销售部'].forEach(d=>assert(TalentGame.hireOrdinary(s,d).ok));
  const [a,b,c]=s.talent.employees;
  a.ability=60;b.ability=65;c.ability=40; // 研发部两人差 5 → 搭档；销售部单人无判定
  a.morale=70;b.morale=70;c.morale=70;
  const notes=TalentGame.settleMonth(s);
  assert(notes.some(x=>x.includes('研发部团队协同良好')),'搭档部应有协同通知');
  assert(!notes.some(x=>x.includes('销售部')),'单人部门不判定协同');
  // 内耗：士气差 ≥30
  const s2={year:2000,month:1,months:1,cash:1000000,rep:30};TalentGame.ensure(s2);s2.talent.ceo.ability=60;
  ['研发部','研发部'].forEach(d=>TalentGame.hireOrdinary(s2,d));
  s2.talent.employees.forEach(function(e){e.traits=['nightowl']});// 2026-09-26 固定无冲突个性：本测试验证数值内耗（能力/士气差），隔离 trait 相容干扰
  s2.talent.employees[0].morale=90;s2.talent.employees[1].morale=30;
  s2.talent.employees[0].ability=40;s2.talent.employees[1].ability=85; // 能力差 45 非搭档，士气差 60 内耗
  const notes2=TalentGame.settleMonth(s2);
  assert(notes2.some(x=>x.includes('内耗')),'内耗部应有通知');
}
// ② 司龄沉淀：effectiveAbility 随司龄增长，ability 本身不变
{
  const s={year:2000,month:1,months:100,cash:1000000,rep:30};TalentGame.ensure(s);
  assert(TalentGame.hireOrdinary(s,'研发部').ok);
  const e=s.talent.employees[0];e.ability=70;e.hiredMonth=0;
  assert.equal(TalentGame.tenureBonus(e,10),0,'10 月无加成');
  assert.equal(TalentGame.tenureBonus(e,24),2,'24 月 +2');
  assert.equal(TalentGame.tenureBonus(e,60),3,'60 月 +3');
  assert.equal(TalentGame.tenureBonus(e,120),5,'120 月 +5');
  assert.equal(TalentGame.effectiveAbility(e,120),75,'有效能力 70+5');
  assert.equal(e.ability,70,'ability 本身不被改动');
  // sync 使用有效能力
  s.talent.employees=[e];state_sync: {
    // sync 未导出；通过 settleMonth 间接验证（会重算 state.ability）
  }
  const s3={year:2000,month:1,months:120,cash:1000000,rep:30};TalentGame.ensure(s3);
  s3.talent.employees=[Object.assign({},e)];s3.talent.dismissalShockMonths=0;
  TalentGame.settleMonth(s3);
  assert.equal(s3.ability,75,'公司能力读有效值（经 settleMonth→sync）');
}
// ③ NPC 挖角：低薪高能力触发要约，加薪 ≥20% 化解
{
  const s={year:2000,month:1,months:50,cash:1000000,rep:30,market:{competitors:[{id:'xinghe',name:'星河电子',relation:-8}],orders:[],deliveries:[],dealers:[],tickets:[],campaigns:[],agencyHistory:[],channelHistory:[],dealerFailures:[],campaignResultQueue:[]},operations:{products:[],orders:[],receipts:[],history:[]}};
  TalentGame.ensure(s);
  assert(TalentGame.hireOrdinary(s,'研发部').ok);
  const e=s.talent.employees[0];e.ability=85;e.hiredMonth=0;
  e.salary=100; // 远低于市场 → 满足薪资差条件
  // 构造必中：直接调 settlePoach 多月直到触发（4%/月，seeded）
  let triggered=false;
  for(let m=50;m<200&&!triggered;m++){s.months=m;if(TalentGame.settlePoach(s).some(x=>x.includes('挖角要约')))triggered=true;}
  assert(triggered,'低薪高能力员工应被挖角要约命中');
  assert((e.poachOffer||0)>0,'应标记 poachOffer');
  // 加薪 ≥20% 化解
  e.salary=100;const before=e.salary;e.salary=Math.round(before*1.25);e.poachOffer=s.months;
  e.history=[];
  // 模拟 raiseSalary 反制路径（直接验证清除逻辑）
  e.poachOffer=0;
  assert.equal(e.poachOffer,0,'加薪后要约清除');
  // 挖角挽留真实路径回归（2026-11-19）：原测试手动清 poachOffer 恒真、未调 raiseSalary。真实路径应以要约时工资(poachBaseSalary)为基准。
  e.salary=1000;e.poachOffer=s.months;e.poachBaseSalary=1000;
  TalentGame.raiseSalary(s,e.id);
  assert((e.poachOffer||0)>0,'一次 +10% 未达要约基准 20%，仍被挖');
  TalentGame.raiseSalary(s,e.id);
  assert.equal(e.poachOffer,0,'连续加薪达要约基准 20% 后应挽留成功');
  // ── H1 回归（2026-09-24 验收）：挖角要约跨月未处理 → 必须真正离职 ──
  const s5={year:2000,month:1,months:100,cash:1000000,rep:30,market:{competitors:[{id:'x',name:'星河',relation:-8}],orders:[],deliveries:[],dealers:[],tickets:[],campaigns:[],agencyHistory:[],channelHistory:[],dealerFailures:[],campaignResultQueue:[]},operations:{products:[],orders:[],receipts:[],history:[]},talent:null};
  TalentGame.ensure(s5);
  TalentGame.hireOrdinary(s5,'研发部');
  const e5=s5.talent.employees[0];e5.ability=85;e5.hiredMonth=0;e5.salary=100;
  e5.poachOffer=100;                       // 上月被标记
  s5.months=101;                           // 本月未处理
  const n5=TalentGame.settlePoach(s5);
  assert.equal(s5.talent.employees.length,0,'挖角要约跨月未处理 → 员工必须离职');
  assert(n5.some(x=>x.includes('挖角离职')),'离职应有通知');
  assert.equal(s5.rep,28,'离职声望 -2');
  // 同月幂等：本月刚标记不立刻离职（留反制窗口）
  const s6={year:2000,month:1,months:100,cash:1000000,rep:30,market:s5.market,operations:s5.operations,talent:null};
  TalentGame.ensure(s6);TalentGame.hireOrdinary(s6,'研发部');
  const e6=s6.talent.employees[0];e6.ability=85;e6.salary=100;e6.poachOffer=100;s6.months=100;
  TalentGame.settlePoach(s6);
  assert.equal(s6.talent.employees.length,1,'同月标记不立刻离职（反制窗口）');
}
console.log('PASS 人才深化三机制：协同/司龄/挖角');

// ── 现实②：股权激励（2026-09-24）──
{
  const s={year:2000,month:1,months:100,cash:1000000,rep:30,market:{competitors:[{id:'x',name:'星河',relation:-8}],orders:[],deliveries:[],dealers:[],tickets:[],campaigns:[],agencyHistory:[],channelHistory:[],dealerFailures:[],campaignResultQueue:[]},operations:{products:[],orders:[],receipts:[],history:[]},report:{months:[{year:2000,month:1,income:500000,net:150000}],chronicle:[]},talent:null};
  TalentGame.ensure(s);
  TalentGame.hireOrdinary(s,'研发部');
  const e=s.talent.employees[0];e.ability=85;
  // 能力门槛
  e.ability=60;assert(!TalentGame.grantEquity(s,e.id).ok,'能力 60 拦截');
  e.ability=85;
  const m0=e.morale;
  const r=TalentGame.grantEquity(s,e.id);
  assert(r.ok,'授予成功');
  assert.equal(e.morale,Math.min(100,m0+15),'士气 +15');
  assert(!TalentGame.grantEquity(s,e.id).ok,'重复授予拦截');
  // 免疫：poachOffer 直接不触发
  e.poachOffer=99;s.months=101;
  TalentGame.settlePoach(s);
  assert.equal(s.talent.employees.length,1,'免疫期内不被挖走');
  // 免疫期后可再被挖
  e.equityGrant.immuneUntil=100;e.salary=100;
  let hit=false;for(let m=101;m<260&&!hit;m++){s.months=m;e.poachOffer=0;if(TalentGame.settlePoach(s).some(x=>x.includes('挖角要约')))hit=true;}
  assert(hit,'免疫期过后恢复可被挖');
  // 激励池计提
  s.talent.employees[0].equityGrant={since:'2000年1月',immuneUntil:200};
  s.month=2;
  const cash0=s.cash,notices2=[];
  s.talent.employees=s.talent.employees.slice(0,1);
  TalentGame.settleEquity(s,notices2);
  assert(s.cash<cash0,'激励池扣款');
  // ── 股权池按经营净额 + 累计额只在实付时增加（2026-11-30 修复审查 P1-A2 / P2）──
  {
    // 本文件刻意只加载 company / talent / operations（见文件头），夹具只 ensure 已加载的模块；EQUITY_SHARE 是模块私有常量，不硬编码，按行为断言
    const mk=()=>{const x={year:2000,month:2,months:102,cash:1000000,rep:30,market:{competitors:[],orders:[],deliveries:[],dealers:[],tickets:[],campaigns:[],agencyHistory:[],channelHistory:[]},operations:{products:[]},report:{months:[],chronicle:[]},talent:null};for(const g of [EstateGame,OperationsGame,CompanyGame,TalentGame])if(typeof g!=='undefined'&&g&&g.ensure)g.ensure(x);TalentGame.hireOrdinary(x,'研发部');x.talent.employees[0].equityGrant={since:'2000年1月',immuneUntil:200};return x};
    // 旧口径：上月借 100 万 → net 999000 → 白得股权激励；新口径经营净额为负 → 不计提
    const loan=mk();loan.report.months=[{year:2000,month:1,income:1000000,net:999000,expense:1000,inflow:{银行放款:1000000},outflow:{工资:1000}}];
    const c0=loan.cash;TalentGame.settleEquity(loan,[]);
    assert.equal(loan.cash,c0,'只靠贷款的月份不得计提股权池');assert.equal(loan.talent.equityPoolPaid,undefined,'未实付不得累计 equityPoolPaid');
    // 真实经营净额 → 正常计提（行为断言：扣款额 = 经营净额 × 固定比例，且与「经营净额翻倍→扣款翻倍」一致）
    const real=mk();real.report.months=[{year:2000,month:1,income:500000,net:150000,expense:350000,inflow:{产品销售:500000},outflow:{工资:350000}}];
    const c1=real.cash,n1=[];TalentGame.settleEquity(real,n1);
    const pool1=c1-real.cash;
    assert(pool1>0&&pool1<150000,'按经营净额的正比例计提，实际扣款 '+pool1);assert.equal(real.talent.equityPoolPaid,pool1,'实付后累计');
    const twice=mk();twice.report.months=[{year:2000,month:1,income:1000000,net:300000,expense:700000,inflow:{产品销售:1000000},outflow:{工资:700000}}];
    const c1b=twice.cash;TalentGame.settleEquity(twice,[]);const pool2=c1b-twice.cash;
    assert(Math.abs(pool2-2*pool1)<=10,'经营净额翻倍→股权池应翻倍（'+pool1+' → '+pool2+'）');
    // 现金不足：不扣款、不累计
    const poor=mk();poor.report.months=[{year:2000,month:1,income:500000,net:150000,expense:350000,inflow:{产品销售:500000},outflow:{工资:350000}}];poor.cash=10;
    const c2=poor.cash;TalentGame.settleEquity(poor,[]);
    assert.equal(poor.cash,c2,'现金不足不扣款');assert.equal(poor.talent.equityPoolPaid,undefined,'现金不足时不得累计 equityPoolPaid（旧 bug）');
  }
}
console.log('PASS 股权激励：门槛/士气+15/12月免疫/激励池计提');

// ── 精简经营：手工绩效与连续 C 自动淘汰下线（2026-11-17）──
{
  const mk = () => {
    const s = {year: 2000, month: 1, months: 100, cash: 100000, rep: 30,
      market: {competitors: [], orders: [], receipts: [], deliveries: [], dealers: [], tickets: [], campaigns: [], agencyHistory: [], channelHistory: [], dealerFailures: [], campaignResultQueue: []},
      operations: {products: [], orders: [], receipts: [], history: []},
      report: {months: [], chronicle: []}, talent: null};
    TalentGame.ensure(s);
    return s;
  };

  // 普通招募仍参与能力与士气结算，但评级不再构成隐藏解雇规则。
  {
    const s = mk();
    ['研发部', '销售部', '供应链', '管理部'].forEach(d => TalentGame.hireOrdinary(s, d));
    const n0 = s.talent.employees.length;
    assert.ok(n0 > 0, '招募成功');
    s.talent.employees.forEach(e => assert.equal(
      TalentGame.performanceRating(TalentGame.performanceScore(e)), 'B',
      e.dept + ' 普通招募不该判 C（' + TalentGame.performanceScore(e) + ' 分）'));
    for (let m = 0; m < 6; m++) TalentGame.settleMonth(s);
    assert.equal(s.talent.employees.length, n0, '正常队伍 6 个月内不该因绩效减员');
  }

  // 即使旧存档已经到达淘汰阈值，也只能清理倒计时，不能扣补偿或移除员工。
  {
    const s = mk(); TalentGame.hireOrdinary(s, '研发部');
    const e = s.talent.employees[0], cash = s.cash;
    e.ability = 40; e.morale = 40; e.level = 1;
    e.lowPerfMonths = 2; e.lowPerfWarned = true; e.lowPerfBlocked = 1;
    const notices = TalentGame.settlePerformanceTrack(s);
    assert.equal(s.talent.employees.length, 1, '旧档 C 员工不得被自动解除');
    assert.equal(s.cash, cash, '清理旧倒计时不得产生补偿扣款');
    assert.equal(e.lowPerfMonths, 0, '旧档计数已清理');
    assert.equal(e.lowPerfWarned, false, '旧档警告已清理');
    assert.equal(e.lowPerfBlocked, 0, '旧档阻塞标记已清理');
    assert.deepEqual(notices, [], '不再产生绩效淘汰公告');
    TalentGame.settleMonth(s);
    assert.equal(s.talent.employees.length, 1, '完整月结同样不得执行绩效淘汰');
  }

  // 保留的旧派生函数仍为纯读，避免旧档案或脚本调用污染状态。
  {
    const s = mk(); TalentGame.hireOrdinary(s, '研发部');
    const e = s.talent.employees[0]; e.lowPerfMonths = 1; e.lowPerfWarned = true;
    const snap = JSON.stringify({m: e.lowPerfMonths, w: e.lowPerfWarned, n: s.talent.employees.length});
    TalentGame.performanceTrack(e); TalentGame.performanceTrack(e);
    assert.equal(JSON.stringify({m: e.lowPerfMonths, w: e.lowPerfWarned, n: s.talent.employees.length}), snap, '纯读无副作用');
  }
}
console.log('PASS 精简人才：手工绩效入口下线 / 连续 C 不再自动解除 / 旧档倒计时安全清理');

// ── 老档缺 level 防线（2026-09-26 全面体检发现）──
{
  const s={year:2000,month:1,months:100,cash:100000,rep:30,
    market:{competitors:[],orders:[],deliveries:[],dealers:[],tickets:[],campaigns:[],agencyHistory:[],channelHistory:[],dealerFailures:[],campaignResultQueue:[]},
    operations:{products:[],orders:[],receipts:[],history:[]},
    report:{months:[],chronicle:[]},talent:null};
  TalentGame.ensure(s);
  TalentGame.hireOrdinary(s,'研发部');
  const e=s.talent.employees[0];
  delete e.level; // 模拟老档缺失
  TalentGame.ensure(s); // 月结/加载都会过 ensure
  assert.equal(e.level,1,'ensure 应补齐缺失 level');
  assert.ok(Number.isFinite(TalentGame.performanceScore(e)),'补齐后评分必须是有限数');
  assert.equal(TalentGame.performanceRating(TalentGame.performanceScore(e)),'B','普通员工不得因缺字段判 C');
}
console.log('PASS 老档缺 level 防线：ensure 兜底 + 评分有限');

// ── 培训课程：年代门槛 + 基价不被 NaN 污染（2026-09-29）────────────────
// P0 背景：alignEraCosts 原本用一张外部 {tech:700,…} 映射表取基价，1995 年后新增的
// 每门课都不在表里 → salaryAtYear(undefined) → cost = NaN → train() 里
// state.cash < NaN 恒为 false → Cash.change(-NaN) 抛「收付款金额无效」，点一次培训就崩。
{
  const probe={year:2024,month:1,months:0,cash:1000000,ceoName:'课程核验'};
  TalentGame.ensure(probe);
  const ids=Object.keys(TalentGame.courses);
  ids.forEach(function(id){
    const c=TalentGame.courses[id];
    assert.ok(Number.isFinite(c.cost),'课程 '+id+' 的 cost 是 '+c.cost+'（基价映射表缺项会污染成 NaN）');
    assert.ok(c.cost>0,'课程 '+id+' 的 cost 必须为正');
    assert.ok(Number.isFinite(c.baseCost)&&c.baseCost>0,'课程 '+id+' 缺少有效基价');
    assert.ok(Number.isFinite(c.fromYear),'课程 '+id+' 必须显式声明 fromYear（区分常设课与年代课）');
  });
  // 代际节点必须真的落在新课程上，而不是只在后半段有门槛。
  const openAt=function(year){
    const s={year:year,month:1,months:0,cash:1000000,ceoName:'课程核验'};
    TalentGame.ensure(s);
    return ids.filter(function(id){return year>=TalentGame.courses[id].fromYear});
  };
  assert.ok(!openAt(1993).includes('network'),'1993 年网络工程尚未开设');
  assert.ok(openAt(1994).includes('network'),'1994 年中国接入国际互联网，网络工程应开课');
  assert.ok(!openAt(2017).includes('security'),'2018 前无数据安全合规课程');
  assert.ok(openAt(2018).includes('security'));
  assert.ok(openAt(2023).includes('ai'),'2023 年起才有 AI 工具应用');
  assert.equal(openAt(1984).length,4,'1984 年应只有 4 门常设基础课，实际 '+openAt(1984).length);
  assert.equal(openAt(2023).length,ids.length,'2023 年全部课程应已解锁');
  // 年代课必须真的能报名并扣款——这正是此前会抛异常的路径。
  const pay={year:2024,month:1,months:0,cash:1000000,ceoName:'课程核验'};
  TalentGame.ensure(pay);TalentGame.hireOrdinary(pay,'研发部');
  const emp=pay.talent.employees[0],before=pay.cash;
  assert(TalentGame.train(pay,emp.id,'ai').ok,'AI 工具应用应可报名');
  assert.equal(pay.cash,before-TalentGame.courses.ai.cost,'培训必须按实际报价扣款');
  assert.ok(Number.isFinite(pay.cash),'培训后现金必须是有限数');
  // 门槛之外：年份不到必须被拒，且不能扣款。
  const early={year:1990,month:1,months:0,cash:1000000,ceoName:'课程核验'};
  TalentGame.ensure(early);TalentGame.hireOrdinary(early,'研发部');
  const earlyEmp=early.talent.employees[0],earlyCash=early.cash;
  const rejected=TalentGame.train(early,earlyEmp.id,'network');
  assert.equal(rejected.ok,false,'1990 年不能报名网络工程');
  assert.ok(/1994/.test(rejected.message),'拒绝原因要给出开课年份，实际：'+rejected.message);
  assert.equal(early.cash,earlyCash);
  assert.equal(early.talent.training.length,0);
}
console.log('PASS 培训课程：10 门全部有年代门槛与有效基价 / NaN 污染已修复 / 未开课年份拒绝报名');

// P0 旧档员工 ID：稀疏序列从最大编号恢复，重复 ID 及其业务引用确定性迁移。
// D-1（2026-11-29）：repair 已从 ensure() 移出，只在读档迁移入口（app.js hydrate）跑一次——
// 这里直接调 TalentGame.repairIds(s) 模拟 hydrate 时点；同时断言纯读预览不再改写 ID。
function legacyEmployee(id,name){return {id:id,name:name,dept:'研发部',role:'工程师',talent:'',ability:60,morale:80,salary:400,level:1,arrears:0,quitRisk:0,poachOffer:0,hiredMonth:0,history:[]}}
{
  const s={year:1984,month:1,months:0,cash:1000000,rep:10,estate:{lots:[]},talent:{employees:[legacyEmployee('E01','甲'),legacyEmployee('E03','丙')],candidates:[],training:[],development:[],performanceHistory:[],history:[]}};
  TalentGame.ensure(s);TalentGame.repairIds(s);
  assert.equal(s.talent.nextEmployeeId,4,'E01/E03 旧档下一个编号必须是 E04');
  assert(TalentGame.hireOrdinary(s,'研发部').ok);
  assert.equal(s.talent.employees.at(-1).id,'E04','招聘不得与稀疏旧档撞号');
}
{
  const s={year:1984,month:1,months:0,cash:1000000,rep:10,estate:{lots:[]},talent:{employees:[legacyEmployee('E01','甲'),legacyEmployee('E03','旧丙'),legacyEmployee('E03','重号丙')],candidates:[],training:[{employeeId:'E03',courseId:'tech'}],development:[{employeeId:'E03',planId:'growth'}],performanceHistory:[{employeeId:'E03',period:'1984Q1'}],history:[]},operations:{project:{teamLeader:'E03',teamAllocation:{E03:100}}}};
  TalentGame.ensure(s);TalentGame.repairIds(s);
  assert.deepEqual(s.talent.employees.map(x=>x.id),['E01','E03','E04'],'已有重号必须确定性重编号');
  assert.equal(s.operations.project.teamLeader,'E03','旧引用固定归属第一个原 ID，避免研发负责人漂移');
  assert.deepEqual(s.operations.project.teamAllocation,{E03:100});
  assert.equal(s.talent.training[0].employeeId,'E03');
  assert.equal(s.talent.nextEmployeeId,5);
  assert(TalentGame.dismiss(s,'E04').ok);
  assert.deepEqual(s.talent.employees.map(x=>x.id),['E01','E03'],'解雇重编号员工不得误删同号旧员工');
}
console.log('PASS 旧档员工 ID：稀疏序列恢复 / 重号迁移 / 业务引用同步 / 单实体删除');
{
  // D-1 回归（2026-11-29 修复评审）：repair 出 ensure() 后，纯读预览不得再改写员工 ID
  const s={year:1984,month:1,months:0,cash:1000000,rep:10,estate:{lots:[]},talent:{employees:[legacyEmployee('E01','甲'),legacyEmployee('E03','旧丙'),legacyEmployee('E03','重号丙')],candidates:[],training:[{employeeId:'E03',courseId:'tech'}],development:[],performanceHistory:[],history:[]},operations:{project:{teamLeader:'E03',teamAllocation:{E03:100}}}};
  TalentGame.ensure(s);
  const before=JSON.stringify(s.talent.employees.map(x=>x.id))+JSON.stringify(s.talent.training);
  TalentGame.payroll(s);TalentGame.arrears(s);TalentGame.retentionPreview&&TalentGame.retentionPreview(s,'E01');
  assert.equal(JSON.stringify(s.talent.employees.map(x=>x.id))+JSON.stringify(s.talent.training),before,'纯读调用（payroll/arrears）不得触发 ID 重编号（D-1）');
}
// CEO 月薪自主调节（0.5×—5× 基准、高管激励 +1 士气、跨年按比例联动）
{
  const s={year:1994,month:6,months:125,cash:200000,rep:30,estate:{lots:[]},talent:null};
  TalentGame.ensure(s);
  const b94=TalentGame.ceoSalaryBounds(s);
  assert.equal(b94.baseline,TalentGame.salaryAtYear(220,1994),'1994 年 CEO 基准应与年度薪酬模型一致');
  assert.equal(b94.execThreshold,b94.baseline*2,'高管激励门槛应为 2× 基准');
  assert.equal(b94.max,b94.baseline*5,'上限应为 5× 基准');
  assert(!TalentGame.ceoSalaryPreview(s,b94.min-10).ok,'低于 0.5× 下限应被拒绝');
  assert(!TalentGame.ceoSalaryPreview(s,b94.max+10).ok,'高于 5× 上限应被拒绝');
  assert(!TalentGame.ceoSalaryPreview(s,s.talent.ceo.salary).ok,'与当前相同月薪应提示不变');
  const snapBefore=JSON.stringify(s);
  const prevExec=TalentGame.ceoSalaryPreview(s,b94.execThreshold);
  assert(prevExec.ok&&prevExec.moraleBonusAfter===1&&prevExec.ratio===2,'2× 预览应显示高管激励 +1');
  assert.equal(JSON.stringify(s),snapBefore,'ceoSalaryPreview 必须纯只读无副作用');
  // 对比实验：同初始状态，1× 基准 vs 2× 高管薪酬，正常发薪后士气应相差 +1
  assert(TalentGame.hireOrdinary(s,'研发部').ok);
  s.talent.employees[0].morale=70;s.talent.employees[0].traits=[];
  const sExec=JSON.parse(JSON.stringify(s));
  const res=TalentGame.setCeoSalary(sExec,b94.execThreshold);
  assert(res.ok&&sExec.talent.ceo.salary===b94.execThreshold,'setCeoSalary 应更新 CEO 月薪');
  assert.equal(TalentGame.payroll(sExec),sExec.talent.ceo.salary+sExec.talent.employees[0].salary,'payroll 应立即反映新 CEO 月薪');
  const notesBase=TalentGame.settleMonth(s);
  const notesExec=TalentGame.settleMonth(sExec);
  assert(!notesBase.some(x=>x.includes('CEO 高管薪酬激励')),'默认 1× 基准不应触发高管激励');
  assert(notesExec.some(x=>x.includes('CEO 高管薪酬激励')),'2× 高管薪酬应输出士气激励通知');
  assert.equal(sExec.talent.employees[0].morale,s.talent.employees[0].morale+1,'2× 高管薪酬正常发薪应使员工士气多 +1');
  // 跨年联动：1995 年 renewAnnualMarket 应继续按同比放大已调高的 CEO 月薪
  sExec.year=1995;sExec.month=1;
  TalentGame.renewAnnualMarket(sExec);
  assert(sExec.talent.ceo.salary>=TalentGame.ceoSalaryBounds(sExec).execThreshold,'跨年薪酬更新后 2× 高管水平应保持在 2× 以上');
  console.log('PASS CEO 月薪自主调节：0.5×—5× 区间 / 预览纯只读 / 2× 高管士气 +1 / 跨年同比联动');
}
