(function(){
  'use strict';
  var Cash=window.GameCash || (typeof require==='function'?require('./cash.js'):null);
  var Random=window.GameRandom || (typeof require==='function'?require('./rng.js'):null);
  var candidatePool=[
    {id:'C01',name:'吴昊',dept:'研发部',role:'微机系统工程师',ability:88,morale:84,salary:360,talent:'DOS 系统适配'},
    {id:'C02',name:'郑雨琪',dept:'销售部',role:'产品专员',ability:78,morale:82,salary:285,talent:'渠道拓展'},
    {id:'C03',name:'黄志远',dept:'供应链',role:'供应链专员',ability:66,morale:76,salary:240,talent:'成本控制'},
    {id:'C04',name:'王浩',dept:'研发部',role:'桌面应用工程师',ability:72,morale:75,salary:270,talent:'中文办公软件'},
    {id:'C05',name:'陈雨欣',dept:'管理部',role:'人力资源专员',ability:68,morale:88,salary:250,talent:'员工发展'},
    {id:'C06',name:'周凯',dept:'销售部',role:'渠道经理',ability:75,morale:70,salary:300,talent:'区域拓展'}
  ];
  // 国家统计局职工年平均货币工资：1984 961、1990 2140、2000 9371、2010 36539 元；2024/2025 私营单位 69476/71590 元。
  // 游戏科技岗位按该基准的溢价定价；相邻锚点间线性插值，2025 后沿用最近已核实值。
  var wageAnchors=[[1984,961],[1990,2140],[2000,9371],[2010,36539],[2024,69476],[2025,71590]];
  function nationalAnnualWage(year){for(var i=1;i<wageAnchors.length;i++){if(year<=wageAnchors[i][0]){var a=wageAnchors[i-1],b=wageAnchors[i];return Math.round(a[1]+(b[1]-a[1])*(Math.max(a[0],year)-a[0])/(b[0]-a[0]))}}return wageAnchors[wageAnchors.length-1][1]}
  function salaryAtYear(base,year){return Math.max(10,Math.round(base*nationalAnnualWage(year)/961/10)*10)}
  var careerStages={
    C01:[{year:1994,role:'网络软件工程师',talent:'网络协议'},{year:2010,role:'云计算工程师',talent:'云服务架构'},{year:2022,role:'AI 算法工程师',talent:'模型研发'}],
    C02:[{year:2000,role:'电商产品经理',talent:'线上转化'},{year:2012,role:'用户增长负责人',talent:'移动拉新'},{year:2023,role:'AI 商业化经理',talent:'智能体变现'}],
    C03:[{year:2002,role:'外贸供应链专家',talent:'跨境采购'},{year:2018,role:'国产替代采购经理',talent:'核心料保供'}],
    C04:[{year:1993,role:'网站开发工程师',talent:'Web 应用开发'},{year:2009,role:'移动应用工程师',talent:'移动交互'},{year:2022,role:'AI 应用工程师',talent:'生成式 AI 应用'}],
    C05:[{year:2000,role:'组织发展经理',talent:'股权与激励'},{year:2015,role:'人才生态总监',talent:'高密团队治理'}],
    C06:[{year:1998,role:'大区渠道总监',talent:'卖场与分销'},{year:2015,role:'全渠道运营总监',talent:'线上线下融合'}]
  };
  function candidateForYear(candidate,year){var current=Object.assign({},candidate);current.salary=salaryAtYear(candidate.salary,year);(careerStages[candidate.id]||[]).forEach(function(stage){if(year>=stage.year){current.role=stage.role;current.talent=stage.talent}});return current}
  function alignCandidateRoles(t){t.candidates.forEach(function(c){var index=/^C\d+$/.test(c.id)?Number(c.id.slice(-2))-1:-1,base=candidatePool[index];if(!base)return;var current=candidateForYear(base,t.candidateYear);c.role=current.role;c.talent=current.talent})}
  // 培训体系扩容（2026-09-24）：4→8 门，后 4 门按年代解锁（fromYear）。
  // 新课程偏"软技能/时代技能"：外语/数据分析/AI 工具补不同维度，moraleGain 让课程有情感差异。
  var courses={tech:{name:'高级编程技术',cost:700,months:3,gain:12,dept:'研发部',fromYear:1984},product:{name:'产品经理进阶',cost:600,months:3,gain:10,dept:'通用',fromYear:1984},market:{name:'市场营销实战',cost:500,months:2,gain:9,dept:'销售部',fromYear:1984},management:{name:'项目管理',cost:450,months:2,gain:8,dept:'通用',fromYear:1984},
    network:{name:'网络工程实战',cost:780,months:3,gain:13,dept:'研发部',fromYear:1994,desc:'中国接入国际互联网后的第一波硬手艺'},
    foreign:{name:'外贸英语强化',cost:520,months:2,gain:8,dept:'通用',fromYear:1995,moraleGain:4,desc:'外贸放开后的沟通底气'},
    pmp:{name:'系统化项目管理',cost:800,months:3,gain:14,dept:'通用',fromYear:2000,desc:'PMP 体系引入中国'},
    data:{name:'数据分析实务',cost:750,months:2,gain:11,dept:'通用',fromYear:2012,moraleGain:3,desc:'大数据时代的通用语言'},
    security:{name:'数据安全与合规',cost:820,months:2,gain:11,dept:'通用',fromYear:2018,moraleGain:2,desc:'个人信息保护与数据安全成为硬门槛'},
    ai:{name:'AI 工具应用',cost:900,months:1,gain:10,dept:'通用',fromYear:2023,moraleGain:5,desc:'大模型时代的效率革命'}};
  var performancePlans={review:{name:'常规评估',desc:'记录本季度绩效评级，不产生额外费用或属性提升。',cost:0,months:0,gain:0,morale:0},recognition:{name:'即时认可',desc:'发放半月薪奖金，快速提升士气。',costRate:.5,months:0,gain:0,morale:8},growth:{name:'重点发展',desc:'制定两个月成长计划，完成时最多提升能力 6。',cost:300,months:2,gain:6,morale:2},coaching:{name:'导师辅导',desc:'安排岗位导师，本月最多提升能力 2、士气 3。',cost:100,months:0,gain:2,morale:3}};
  // #15 导师辅导不再是"白送"能力：收益随当前能力递减，90+ 完全无效，75-89 仅 +1，<75 满 +2。稀缺性回归。
  function coachAbilityGain(ability){if(ability>=90)return 0;if(ability>=75)return 1;return 2}
  var departments={研发部:['工程师','高级工程师','研发负责人'],销售部:['客户经理','销售经理','销售总监'],供应链:['供应链专员','采购经理','供应链总监'],管理部:['运营专员','运营主管','运营总监']};
  var ordinaryRoles={研发部:{role:'初级工程师',ability:55,morale:72,salary:190},销售部:{role:'销售专员',ability:52,morale:76,salary:180},供应链:{role:'采购助理',ability:50,morale:72,salary:170},管理部:{role:'行政专员',ability:48,morale:75,salary:160}};
  var rejectionReasons={fit:'薪资与岗位匹配度不足',ability:'能力不足',experience:'经验方向不符',closed:'暂不开放岗位'};
  // P0 修复（2026-09-29）：原本按 {tech:700,…} 这张**外部**映射表取基价，
  // 任何不在表里的课程（1995 之后新增的 6 门）都会走到 salaryAtYear(undefined, year) →
  // cost = NaN → train() 的 state.cash<NaN 恒为 false，进而 Cash.change(-NaN) 抛
  // 「收付款金额无效」：玩家点一下培训按钮整个页面就崩。
  // 基价改由课程自身持有（首次调用时从 cost 快照），新增课程再也不需要同步第二张表。
  function alignEraCosts(year){Object.keys(courses).forEach(function(id){var c=courses[id];if(!Number.isFinite(c.baseCost))c.baseCost=c.cost;c.cost=salaryAtYear(c.baseCost,year)});performancePlans.growth.cost=salaryAtYear(300,year);performancePlans.coaching.cost=salaryAtYear(100,year)}
  function migrateWages(state,t){if(t.wageVersion)return;var oldCandidates=[9800,7200,6000,6800,6200,7600],oldOrdinary={研发部:4800,销售部:4500,供应链:4300,管理部:4000};if(t.ceo&&t.ceo.salary>=1000)t.ceo.salary=Math.round(salaryAtYear(220,state.year)*t.ceo.salary/3000/10)*10;(t.candidates||[]).forEach(function(c){var i=Number(String(c.id).slice(-2))-1;if(candidatePool[i]&&c.salary===oldCandidates[i])c.salary=salaryAtYear(candidatePool[i].salary,state.year)});(t.employees||[]).forEach(function(e){var i=candidatePool.findIndex(function(c){return c.name===e.name}),old=i>=0?oldCandidates[i]:oldOrdinary[e.dept],base=i>=0?candidatePool[i].salary:(ordinaryRoles[e.dept]||{}).salary;if(old&&base&&e.salary>=old)e.salary=Math.round(salaryAtYear(base,state.year)*e.salary/old/10)*10});t.wageVersion=1;t.wageYear=state.year;(t.history||(t.history=[])).unshift({date:state.year+'年'+state.month+'月',text:'按历史阶段重新校准薪酬基准；原有晋升与调薪比例已保留'})}
  function employees(){return []}
  function repairEmployeeIds(state){
    var t=state.talent,used=new Set(),firstByOldId={},max=0;
    t.employees.forEach(function(e){var match=/^E(\d+)$/.exec(e&&e.id||'');if(match)max=Math.max(max,Number(match[1]))});
    var next=max+1;
    t.employees.forEach(function(e){
      if(!e)return;
      if(typeof e.id==='string'&&!used.has(e.id)){used.add(e.id);if(firstByOldId[e.id]===undefined)firstByOldId[e.id]=e.id;return}
      var old=e.id;
      while(used.has('E'+String(next).padStart(2,'0')))next++;
      e.id='E'+String(next).padStart(2,'0');used.add(e.id);next++;
      if(typeof old==='string'&&firstByOldId[old]===undefined)firstByOldId[old]=e.id;
    });
    function remap(id){return typeof id==='string'&&firstByOldId[id]!==undefined?firstByOldId[id]:id}
    ['training','development','performanceHistory'].forEach(function(key){(t[key]||[]).forEach(function(row){if(row&&row.employeeId!==undefined)row.employeeId=remap(row.employeeId)})});
    var project=state.operations&&state.operations.project;
    if(project){
      if(project.teamLeader)project.teamLeader=remap(project.teamLeader);
      if(project.teamAllocation&&typeof project.teamAllocation==='object'){
        var allocation={};Object.keys(project.teamAllocation).forEach(function(id){allocation[remap(id)]=project.teamAllocation[id]});project.teamAllocation=allocation;
      }
    }
    var saved=Number.isSafeInteger(t.nextEmployeeId)&&t.nextEmployeeId>0?t.nextEmployeeId:1;
    t.nextEmployeeId=Math.max(saved,next);
  }
  function ensure(state){if(!state.talent)state.talent={employees:employees(),candidates:candidatePool.map(function(x){return candidateForYear(x,state.year)}),training:[],history:[],performanceHistory:[],development:[],rejectionHistory:[],refreshes:0,candidateYear:state.year,nextEmployeeId:1,wageVersion:1,wageYear:state.year};var t=state.talent;migrateWages(state,t);alignEraCosts(state.year);if(!t.ceo)t.ceo={ability:65,salary:salaryAtYear(220,state.year),arrears:0};t.ceo.name=state.ceoName||'创业者';if(!Number.isFinite(t.ceo.ability)||t.ceo.ability<0||t.ceo.ability>100||!Number.isFinite(t.ceo.salary)||t.ceo.salary<0||!Number.isFinite(t.ceo.arrears)||t.ceo.arrears<0)throw Error('CEO 人事存档无效');if(!Array.isArray(t.ceo.history))t.ceo.history=[];if(!Array.isArray(t.employees))t.employees=employees();if(!Array.isArray(t.candidates))t.candidates=candidatePool.map(function(x){return candidateForYear(x,state.year)});if(!Number.isInteger(t.refreshes)||t.refreshes<0)t.refreshes=0;if(!Number.isInteger(t.candidateYear)||t.candidateYear<1984||t.candidateYear>state.year)t.candidateYear=1984;alignCandidateRoles(t);if(!Array.isArray(t.training))t.training=[];if(!Array.isArray(t.history))t.history=[];if(!Array.isArray(t.performanceHistory))t.performanceHistory=[];if(!Array.isArray(t.development))t.development=[];if(!Array.isArray(t.rejectionHistory))t.rejectionHistory=[];if(!Number.isFinite(t.dismissalShockMonths))t.dismissalShockMonths=0;t.employees.forEach(function(e){if(!Array.isArray(e.history))e.history=[];if(!Number.isFinite(e.lowPerfMonths))e.lowPerfMonths=0;if(!e.lowPerfWarned&&e.lowPerfWarned!==false)e.lowPerfWarned=false;if(!e.lowPerfBlocked&&e.lowPerfBlocked!==false)e.lowPerfBlocked=0;if(!Number.isFinite(e.level)||e.level<1)e.level=1;if(e.arrears===undefined)e.arrears=0;if(!Number.isFinite(e.quitRisk)||e.quitRisk<0)e.quitRisk=0;if(!Number.isFinite(e.arrears)||e.arrears<0)throw Error('欠薪存档无效');if(!Number.isFinite(e.hiredMonth))e.hiredMonth=0;if(!Number.isFinite(e.poachOffer))e.poachOffer=0});
  // D-1（2026-11-29 修复评审）：repairEmployeeIds 从 ensure() 移出——ensure 被 payroll/arrears/
  // 普通招聘报价等纯读路径高频调用，预览面板打开一次就静默重命名员工 ID、重挂培训/绩效记录、
  // 改写项目团队分配。重号修复只在读档迁移入口跑一次（app.js hydrate → TalentGame.repairIds）。
  sync(state);return state}
  function capacity(state){if(window.CompanyGame&&CompanyGame.officeCapacity)return CompanyGame.officeCapacity(state);var hq=((state.estate&&state.estate.lots)||[]).filter(function(l){return l.owner==='player'&&l.floors&&l.use==='hq'}).reduce(function(n,l){return n+l.floors},0);return 12+hq*6}
  function sync(state){var list=state.talent.employees,shock=state.talent.dismissalShockMonths>0?6:0;state.staff=list.length;state.ability=list.length?Math.max(0,Math.round(list.reduce(function(n,e){return n+effectiveAbility(e,state.months)},0)/list.length)-shock):0}
  function payroll(state){var t=ensure(state).talent;return t.ceo.salary+t.employees.reduce(function(n,e){return n+e.salary},0)}
  function leadershipBonus(ability){return Math.max(0,Math.floor((ability-50)/10))}
  function arrears(state){var t=ensure(state).talent;return t.ceo.arrears+t.employees.reduce(function(n,e){return n+(e.arrears||0)},0)}
  function payArrears(state){var amount=arrears(state);if(!amount)return {ok:false,message:'当前没有欠薪'};if(state.cash<amount)return {ok:false,message:'现金不足以补发全部欠薪'};Cash.change(state,-amount,'工资补发');state.talent.ceo.arrears=0;state.talent.employees.forEach(function(e){e.arrears=0});state.talent.history.unshift({date:state.year+'年'+state.month+'月',text:'已补发欠薪 '+amount.toLocaleString()+' 元'});return {ok:true,message:'欠薪已全部补发'}}
  function improveAbility(state,amount,dept){ensure(state).talent.employees.filter(function(e){return !dept||e.dept===dept}).forEach(function(e){e.ability=Math.min(100,e.ability+amount)});sync(state);return state.ability}
  function hire(state,id){ensure(state);var t=state.talent,c=t.candidates.find(function(x){return x.id===id});if(!c)return {ok:false,message:'候选人不存在'};var _lb=window.CompanyGame&&CompanyGame.officeLeaseBlocked?CompanyGame.officeLeaseBlocked(state):'';if(_lb)return {ok:false,message:_lb};if(t.employees.length>=capacity(state))return {ok:false,message:'办公工位不足，无法入职'};if(window.CompanyGame&&CompanyGame.officeSeatAvailability&&CompanyGame.officeSeatAvailability(state,c.dept)<=0)return {ok:false,message:c.dept+'没有已分配的空闲工位'};var fee=c.salary*2;if(state.cash<fee)return {ok:false,message:'现金不足，无法支付招聘与安置费用'};Cash.change(state, -((fee)), "招聘");t.employees.push({id:'E'+String(t.nextEmployeeId++).padStart(2,'0'),name:c.name,dept:c.dept,role:c.role,talent:c.talent,ability:c.ability,morale:c.morale,salary:c.salary,level:1,arrears:0,quitRisk:0,poachOffer:0,hiredMonth:state.months,traits:rollTraits(state,t.nextEmployeeId),history:[state.year+'年'+state.month+'月 入职']});t.candidates=t.candidates.filter(function(x){return x.id!==id});t.history.unshift({date:state.year+'年'+state.month+'月',text:c.name+'加入公司'});sync(state);return {ok:true,message:c.name+'已入职，招聘费用 ¥'+fee.toLocaleString()}}
  var candidateSurnames=['林','唐','韩','许','沈','蒋','顾','罗','叶','程'],candidateGiven=['宇','悦','峰','宁','岚','辰'];
  function ordinaryQuote(state,dept){var t=ensure(state).talent,role=ordinaryRoles[dept];if(!role)return {ok:false,message:'招聘岗位不存在'};var salary=salaryAtYear(role.salary,state.year),seat=window.CompanyGame&&CompanyGame.officeSeatAvailability?CompanyGame.officeSeatAvailability(state,dept):capacity(state)-t.employees.length,message=t.employees.length>=capacity(state)?'公司工位已满':seat<=0?dept+'没有已分配的空闲工位':state.cash<salary?'现金不足，无法支付入职费用':'';return {ok:!message,message:message,dept:dept,role:role.role,ability:role.ability,morale:role.morale,salary:salary,fee:salary,seat:Math.max(0,seat)}}
  function hireOrdinary(state,dept){var _lb=window.CompanyGame&&CompanyGame.officeLeaseBlocked?CompanyGame.officeLeaseBlocked(state):'';if(_lb)return {ok:false,message:_lb};var q=ordinaryQuote(state,dept);if(!q.ok)return q;var t=state.talent,seq=t.nextEmployeeId,name=candidateSurnames[(seq-1)%candidateSurnames.length]+candidateGiven[((seq-1)*2)%candidateGiven.length],employee={id:'E'+String(t.nextEmployeeId++).padStart(2,'0'),name:name,dept:dept,role:q.role,ability:q.ability,morale:q.morale,salary:q.salary,level:1,arrears:0,quitRisk:0,poachOffer:0,hiredMonth:state.months,traits:rollTraits(state,t.nextEmployeeId),history:[state.year+'年'+state.month+'月 普通招聘入职']};Cash.change(state, -((q.fee)), "招聘");t.employees.push(employee);t.history.unshift({date:state.year+'年'+state.month+'月',text:name+'通过普通招聘加入公司'});sync(state);return {ok:true,message:name+'已入职，入职费用 ¥'+q.fee.toLocaleString(),employee:employee}}
  function candidateBatch(state){var cycle=state.talent.refreshes;return candidatePool.map(function(c,i){return Object.assign(candidateForYear(c,state.year),{id:'C'+String(cycle).padStart(2,'0')+String(i+1).padStart(2,'0'),name:candidateSurnames[(cycle*3+i)%candidateSurnames.length]+candidateGiven[(cycle+i*2)%candidateGiven.length],ability:Math.max(55,Math.min(96,c.ability+((Random?Random.seeded(state,'candidate|'+cycle+'|'+i,7):((cycle+i)%7))-3)+(state.market&&state.market.recruitBoostNextCycle?4:0)))})})}
  // 'lease' = 无址经营（办公租约到期）：没有经营场所就不能再招人，2026-09-27。
  function recruitmentStatus(state){var t=ensure(state).talent,cap=capacity(state),available=Math.max(0,cap-t.employees.length),minimum=t.candidates.length?Math.min.apply(Math,t.candidates.map(function(c){return c.salary*2})):0,leaseBlock=window.CompanyGame&&CompanyGame.officeLeaseBlocked?CompanyGame.officeLeaseBlocked(state):'',mode=leaseBlock?'lease':!available?'full':!t.candidates.length?'empty':state.cash<minimum?'cash':'ready',leaseReason=leaseBlock,refreshCost=Math.round(salaryAtYear(50,state.year)*(window.EstateGame&&EstateGame.zoneEffects?EstateGame.zoneEffects(state).talentRefresh:1));return {mode:mode,capacity:cap,available:available,candidates:t.candidates.length,minimumFee:minimum,refreshCost:refreshCost}}
  function candidateScore(candidate){return Math.round(candidate.ability*.7+candidate.morale*.3)}
  function candidateEliminationPreview(state,id,reasonId){var t=ensure(state).talent,c=t.candidates.find(function(x){return x.id===id}),reason=rejectionReasons[reasonId||'fit'];if(!c)return {ok:false,message:'候选人不存在'};if(!reason)return {ok:false,message:'淘汰原因不存在'};var alternative=t.candidates.filter(function(x){return x.id!==id}).sort(function(a,b){return candidateScore(b)-candidateScore(a)||a.salary-b.salary})[0]||null;return {ok:true,candidate:c,reasonId:reasonId||'fit',reason:reason,score:candidateScore(c),alternative:alternative,alternativeScore:alternative?candidateScore(alternative):0,cashBefore:state.cash,cashAfter:state.cash,staffBefore:t.employees.length,staffAfter:t.employees.length,capacity:capacity(state),remaining:t.candidates.length-1}}
  function eliminateCandidate(state,id,reasonId){var q=candidateEliminationPreview(state,id,reasonId);if(!q.ok)return q;state.talent.candidates=state.talent.candidates.filter(function(x){return x.id!==id});var record={date:state.year+'年'+state.month+'月',candidateId:id,name:q.candidate.name,dept:q.candidate.dept,role:q.candidate.role,score:q.score,salary:q.candidate.salary,reasonId:q.reasonId,reason:q.reason};state.talent.rejectionHistory.unshift(record);state.talent.history.unshift({date:record.date,text:q.candidate.name+'未进入本轮招聘：'+q.reason});return {ok:true,message:q.candidate.name+'已从本轮候选名单移除',preview:q,record:record}}
  function refresh(state){ensure(state);var cost=recruitmentStatus(state).refreshCost;if(state.talent.employees.length>=capacity(state))return {ok:false,message:'公司工位已满，请先调整办公编制'};if(state.cash<cost)return {ok:false,message:'现金不足，无法刷新候选人'};Cash.change(state, -((cost)), "招聘");state.talent.refreshes++;state.talent.candidates=candidateBatch(state);state.talent.candidateYear=state.year;if(state.market&&state.market.recruitBoostNextCycle)state.market.recruitBoostNextCycle=0;return {ok:true,message:'已更换本批候选人'}}
  function renewAnnualMarket(state){ensure(state);var t=state.talent;if(state.year<=t.candidateYear)return null;var previous=Math.max(1984,Math.min(state.year,t.wageYear||t.candidateYear)),factor=nationalAnnualWage(state.year)/nationalAnnualWage(previous);if(factor>1){t.ceo.salary=Math.ceil(t.ceo.salary*factor/10)*10;t.employees.forEach(function(e){e.salary=Math.ceil(e.salary*factor/10)*10})}t.wageYear=state.year;t.refreshes++;t.candidates=candidateBatch(state);t.candidateYear=state.year;if(state.market&&state.market.recruitBoostNextCycle)state.market.recruitBoostNextCycle=0;t.history.unshift({date:state.year+'年1月',text:'人才市场与薪酬基准按年度更新'});return state.year+' 年人才市场和薪酬基准已更新，可在人才中心查看'}
  function train(state,employeeId,courseId){ensure(state);var ceo=employeeId==='CEO',employee=ceo?state.talent.ceo:state.talent.employees.find(function(e){return e.id===employeeId}),course=courses[courseId];if(!employee||!course||ceo&&courseId!=='management')return {ok:false,message:'人员或课程不存在'};if(course.fromYear&&state.year<course.fromYear)return {ok:false,message:course.name+' '+course.fromYear+' 年后开设'};if(employee.ability>=100)return {ok:false,message:ceo?'CEO 管理能力已达到上限':'员工能力已达到上限，无法继续培训'};if(state.talent.training.some(function(x){return x.employeeId===employeeId}))return {ok:false,message:'该人员已有培训计划'};if(state.cash<course.cost)return {ok:false,message:'现金不足，无法安排培训'};Cash.change(state,-course.cost,'培训');state.talent.training.push({employeeId:employeeId,employeeName:employee.name,courseId:courseId,courseName:course.name,monthsLeft:course.months,totalMonths:course.months,gain:course.gain});state.talent.history.unshift({date:state.year+'年'+state.month+'月',text:employee.name+'开始'+course.name});return {ok:true,message:employee.name+'已参加'+course.name}}
  // 绩效淘汰（2026-09-26）：连续 PERF_EXIT_MONTHS 个月评级 C 且期间无改善，
  // 公司解除劳动合同。规则预先公示（第一次进入 C 即一次性警告，玩家有一整月
  // 时间通过培训/加薪/换岗补救），不做隐藏判负。
  var PERF_EXIT_MONTHS=2;
  // 评级口径抽成纯函数：月结算与绩效面板必须用同一套算法，否则"面板显示 B、
  // 月底却被判 C"这种不可预期规则就出现了。
  // 2026-09-26 重新标定分档：原来的 S90/A80/B70 在本作数值体系下不可达——普通
  // 招募线是 ability 48~55 / morale 72~76，名义综合分只有 52~56，全员常驻 C 档，
  // 绩效淘汰一接上就会把新招的队伍在入职第二个月整队清空。新分档以"普通招募
  // 即合格、能力弱或士气显著低落才算低绩效"为准：ab48 mo75 → 52 B，ab48 mo60
  // → 49 C。改公式前先读这段，别只调数字不看分布。
  function performanceScore(e){return Math.max(0,Math.min(100,Math.round(e.ability*.65+e.morale*.25+Math.min(100,e.level*25)*.1)))}
  function performanceRating(score){return score>=88?'S':score>=76?'A':score>=50?'B':'C'}
  function performancePeriod(state){return state.year+'-Q'+Math.ceil(state.month/3)}
  // 绩效淘汰追踪（纯读）：连续 C 月数 + 淘汰阈值 + 是否已警告。月结算把它从
  // 0 推到 2，绩效面板读它显示"淘汰倒计时"。外部只读，不含任何写状态副作用。
  function performanceTrack(e){var months=e.lowPerfMonths||0,warned=!!e.lowPerfWarned;return {months:months,limit:PERF_EXIT_MONTHS,warned:warned,risk:months>=PERF_EXIT_MONTHS,monthsLeft:Math.max(0,PERF_EXIT_MONTHS-months)}}
  function performanceCost(employee,planId){var p=performancePlans[planId];return p?(p.cost===undefined?Math.ceil(employee.salary*p.costRate/10)*10:p.cost):0}
  function performanceImpact(employee,planId,coachingBlockedNow){var p=performancePlans[planId];if(!employee||!p)return null;var abilityGain=planId==='coaching'?(coachingBlockedNow?0:coachAbilityGain(employee.ability)):Math.max(0,Math.min(p.gain,100-employee.ability)),moraleGain=Math.max(0,Math.min(p.morale,100-employee.morale));return {cost:performanceCost(employee,planId),abilityGain:abilityGain,moraleGain:moraleGain,useful:planId==='review'||abilityGain+moraleGain>0,coachingBlocked:planId==='coaching'&&!!coachingBlockedNow}}
  function performancePreview(state,employeeId){var t=ensure(state).talent,e=t.employees.find(function(x){return x.id===employeeId});if(!e)return null;var score=performanceScore(e),rating=performanceRating(score),period=performancePeriod(state);return {employee:e,score:score,rating:rating,period:period,track:performanceTrack(e),reviewed:t.performanceHistory.some(function(x){return x.employeeId===employeeId&&x.period===period}),active:t.development.find(function(x){return x.employeeId===employeeId})||null}}
  function applyPerformancePlan(state,employeeId,planId){var preview=performancePreview(state,employeeId),p=performancePlans[planId];if(!preview||!p)return {ok:false,message:'员工或发展方案不存在'};if(preview.reviewed)return {ok:false,message:'该员工本季度已完成绩效评估'};var impact=performanceImpact(preview.employee,planId,coachBlocked(state)),cost=impact.cost;if(!impact.useful)return {ok:false,message:impact.coachingBlocked?'导师辅导中断期（骨干离职影响），能力增益暂不可用':'该方案当前没有额外收益，可选择常规评估或其他方案'};if(state.cash<cost)return {ok:false,message:'现金不足，无法执行发展方案'};if(cost)Cash.change(state,-cost,'人才发展');preview.employee.morale=Math.min(100,preview.employee.morale+impact.moraleGain);if(p.months)state.talent.development.push({employeeId:employeeId,employeeName:preview.employee.name,planId:planId,planName:p.name,monthsLeft:p.months,totalMonths:p.months,gain:p.gain});else preview.employee.ability=Math.min(100,preview.employee.ability+impact.abilityGain);var record={date:state.year+'年'+state.month+'月',employeeId:employeeId,employeeName:preview.employee.name,period:preview.period,score:preview.score,rating:preview.rating,planId:planId,planName:p.name,cost:cost};state.talent.performanceHistory.unshift(record);preview.employee.history.unshift(record.date+' '+preview.period+' 绩效 '+preview.rating+' · '+p.name);sync(state);return {ok:true,message:preview.employee.name+'完成绩效评估：'+preview.rating+'，已执行'+p.name}}
  // #P4 导师中断：骨干离职留下的 coachLapseMonths>0 期间，导师辅导方案的能力增益归零（士气照常）。
  function coachingAvailable(state){var p=state.operations&&state.operations.project;return !p||!(Number(p.coachLapseMonths)>0)}
  function coachBlocked(state){var p=state.operations&&state.operations.project;return !!(p&&Number(p.coachLapseMonths)>0)}
  function salaryPreview(state,id){var e=ensure(state).talent.employees.find(function(x){return x.id===id});if(!e)return null;var step=e.salary<1000?10:100,next=Math.ceil(e.salary*1.1/step)*step;return {employee:e,current:e.salary,next:next,monthlyDelta:next-e.salary,annualDelta:(next-e.salary)*12,moraleBefore:e.morale,moraleAfter:Math.min(100,e.morale+6)}}
  function ceoSalaryBounds(state){
    var t=ensure(state).talent,baseline=salaryAtYear(220,state.year);
    var min=Math.max(10,Math.ceil(baseline*.5/10)*10),execThreshold=baseline*2,leader=Math.ceil(baseline*3.5/10)*10,max=baseline*5;
    return {
      baseline:baseline,min:min,max:max,step:10,execThreshold:execThreshold,current:t.ceo.salary,
      presets:[
        {id:'frugal',label:'创业节流 0.5×',salary:min},
        {id:'baseline',label:'标准基准 1×',salary:baseline},
        {id:'executive',label:'高管激励 2×',salary:execThreshold},
        {id:'leader',label:'行业领军 3.5×',salary:leader},
        {id:'cap',label:'上限 5×',salary:max}
      ]
    };
  }
  function ceoSalaryPreview(state,nextSalary){
    var b=ceoSalaryBounds(state),raw=Number(nextSalary),before=b.current,payBefore=payroll(state);
    var invalid=!Number.isFinite(raw)||raw<=0,after=invalid?before:Math.round(raw/10)*10;
    var outOfRange=!invalid&&(raw<b.min||raw>b.max),unchanged=!invalid&&!outOfRange&&after===before;
    var message=invalid?'请输入有效的月薪金额':outOfRange?'CEO 月薪须在 ¥'+b.min.toLocaleString()+' — ¥'+b.max.toLocaleString()+'（当前基准 0.5× 至 5×）之间':unchanged?'调整后月薪与当前相同':'';
    var delta=after-before,bonusBefore=before>=b.execThreshold?1:0,bonusAfter=after>=b.execThreshold?1:0;
    var tier=after<b.baseline?'创业节流（降低固定现金流出）':after>=b.execThreshold?'高管激励（正常发薪时全员士气 +1）':'标准基准';
    return {
      ok:!message,unchanged:unchanged,message:message,baseline:b.baseline,min:b.min,max:b.max,step:b.step,execThreshold:b.execThreshold,
      before:before,after:after,delta:delta,annualDelta:delta*12,
      payrollBefore:payBefore,payrollAfter:payBefore+delta,
      ratio:Math.round(after/Math.max(1,b.baseline)*10)/10,
      moraleBonusBefore:bonusBefore,moraleBonusAfter:bonusAfter,tier:tier
    };
  }
  function setCeoSalary(state,nextSalary){
    var q=ceoSalaryPreview(state,nextSalary);
    if(!q.ok)return q;
    var t=state.talent,date=state.year+'年'+state.month+'月';
    t.ceo.salary=q.after;
    t.ceo.history.unshift(date+' CEO 月薪调整：¥'+q.before.toLocaleString()+' → ¥'+q.after.toLocaleString());
    if(t.ceo.history.length>60)t.ceo.history=t.ceo.history.slice(0,60);
    t.history.unshift({date:date,text:'CEO 月薪调整为 ¥'+q.after.toLocaleString()+'（原 ¥'+q.before.toLocaleString()+'）'});
    return {ok:true,message:'CEO 月薪已调整为 ¥'+q.after.toLocaleString()+'（下月工资结算生效）',preview:q};
  }
  function promotionPreview(state,id){var e=ensure(state).talent.employees.find(function(x){return x.id===id});if(!e)return null;var need=65+e.level*8,step=e.salary<1000?10:100,nextSalary=Math.ceil(e.salary*1.15/step)*step,blocked=e.level>=3?'该员工已达到当前最高职级':e.ability<need?'能力尚未达到晋升要求':'';return {ok:!blocked,message:blocked,employee:e,need:need,nextLevel:e.level+1,nextSalary:nextSalary,monthlyDelta:nextSalary-e.salary,moraleBefore:e.morale,moraleAfter:Math.min(100,e.morale+10)}}
  function bonusPreview(state){var t=ensure(state).talent,cost=Math.max(10,Math.round(t.employees.reduce(function(n,e){return n+e.salary},0)*.5/10)*10),ok=t.employees.length>0&&state.cash>=cost;return {ok:ok,message:!t.employees.length?'当前没有在岗员工':state.cash<cost?'现金不足，无法发放奖金':'',employees:t.employees,cost:cost,cashBefore:state.cash,cashAfter:state.cash-cost,moraleGain:8}}
  function raiseSalary(state,id){var p=salaryPreview(state,id);if(!p)return {ok:false,message:'员工不存在'};var before=p.employee.salary,hadPoach=(Number(p.employee.poachOffer)||0)>0,poachBase=(Number(p.employee.poachBaseSalary)>0?Number(p.employee.poachBaseSalary):before);p.employee.salary=p.next;p.employee.morale=p.moraleAfter;
    // 挖角反制：当前薪资 ≥ 被挖前薪资 ×1.2 即视为有效挽留
    if(hadPoach&&p.next>=poachBase*(1+POACH_RAISE)-1){p.employee.poachOffer=0;p.employee.history.unshift(state.year+'年'+state.month+'月 加薪挽留成功');if(state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:state.year+'年'+state.month+'月',type:'人才',text:'加薪挽留成功，'+p.employee.name+'选择留在公司继续效力'});}
    p.employee.history.unshift(state.year+'年'+state.month+'月 调薪');return {ok:true,message:p.employee.name+'薪资已上调 10%'+(hadPoach&&!p.employee.poachOffer?'，挖角要约已化解':'')}}
  function promote(state,id){var p=promotionPreview(state,id);if(!p)return {ok:false,message:'员工不存在'};if(!p.ok)return {ok:false,message:p.message};p.employee.level=p.nextLevel;p.employee.role=departments[p.employee.dept][p.nextLevel-1];p.employee.salary=p.nextSalary;p.employee.morale=p.moraleAfter;p.employee.history.unshift(state.year+'年'+state.month+'月 晋升');return {ok:true,message:p.employee.name+'晋升成功'}}
  function bonus(state){var p=bonusPreview(state);if(!p.ok)return {ok:false,message:p.message};Cash.change(state, (p.cashAfter)-state.cash, "奖金");p.employees.forEach(function(e){e.morale=Math.min(100,e.morale+p.moraleGain)});return {ok:true,message:'团队奖金已发放，士气 +8'}}
  function departmentAbility(list,name){var rows=list.filter(function(e){return e.dept===name});return rows.length?Math.round(rows.reduce(function(n,e){return n+e.ability},0)/rows.length):0}
  function hasSpecialty(state,dept,talent){return !!(state.talent&&Array.isArray(state.talent.employees)&&state.talent.employees.some(function(e){return e.dept===dept&&e.talent===talent}))}
  function transferPreview(state,id,dept){var t=ensure(state).talent,e=t.employees.find(function(x){return x.id===id}),roles=departments[dept],period=performancePeriod(state),cost=salaryAtYear(150,state.year);if(!e||!roles)return {ok:false,message:'员工或目标部门不存在'};var project=state.operations&&state.operations.project,blocked=e.role==='总经理'?'总经理承担公司经营职责，不能调岗':e.dept===dept?'员工已经在该部门':e.lastTransferPeriod===period?'该员工本季度已经调岗':project&&project.teamLeader===id?'在研项目负责人需先完成或终止项目':window.CompanyGame&&CompanyGame.officeSeatAvailability&&CompanyGame.officeSeatAvailability(state,dept)<=0?'目标部门没有已分配的空闲工位':state.cash<cost?'现金不足，无法办理调岗':'';var source=e.dept,sourceAfter=t.employees.filter(function(x){return x.id!==id}),targetAfter=t.employees.map(function(x){return x.id===id?Object.assign({},x,{dept:dept}):x});return {ok:!blocked,message:blocked,employee:e,period:period,cost:cost,beforeCash:state.cash,afterCash:state.cash-cost,source:source,target:dept,roleBefore:e.role,roleAfter:roles[Math.min(2,Math.max(0,e.level-1))],moraleBefore:e.morale,moraleAfter:Math.max(0,e.morale-4),sourceAbilityBefore:departmentAbility(t.employees,source),sourceAbilityAfter:departmentAbility(sourceAfter,source),targetAbilityBefore:departmentAbility(t.employees,dept),targetAbilityAfter:departmentAbility(targetAfter,dept)} }
  function transfer(state,id,dept){var p=transferPreview(state,id,dept);if(!p.ok)return {ok:false,message:p.message};var e=p.employee;Cash.change(state, (p.afterCash)-state.cash, "调岗");e.dept=p.target;e.role=p.roleAfter;e.morale=p.moraleAfter;e.lastTransferPeriod=p.period;e.history.unshift(state.year+'年'+state.month+'月 调岗至'+p.target+' · '+p.roleAfter);state.talent.history.unshift({date:state.year+'年'+state.month+'月',text:e.name+'由'+p.source+'调岗至'+p.target});sync(state);return {ok:true,message:e.name+'已调岗至'+p.target,preview:p}}
  function dismissPreview(state,id){var t=ensure(state).talent,e=t.employees.find(function(x){return x.id===id});if(!e)return {ok:false,message:'员工不存在'};var severance=Math.max(salaryAtYear(100,state.year),Math.ceil(e.salary*1.5/10)*10),blocked=e.role==='总经理'?'总经理承担公司经营职责，不能办理离职':state.operations&&state.operations.project&&state.operations.project.teamLeader===id?'在研项目负责人需先完成或终止项目':state.cash<severance+(e.arrears||0)?'现金不足，无法结清离职补偿与欠薪':'';return {ok:!blocked,message:blocked,employee:e,severance:severance,arrears:e.arrears||0,beforeCash:state.cash,afterCash:state.cash-severance-(e.arrears||0),staffBefore:t.employees.length,staffAfter:t.employees.length-1,payrollBefore:t.employees.reduce(function(n,x){return n+x.salary},0),payrollAfter:t.employees.reduce(function(n,x){return n+x.salary},0)-e.salary,moralePenalty:6,shockMonths:2}}
  function dismiss(state,id){var preview=dismissPreview(state,id);if(!preview.ok)return {ok:false,message:preview.message};var t=state.talent,e=preview.employee;Cash.change(state,-preview.severance,'离职补偿');Cash.change(state,-preview.arrears,'工资补发');t.employees=t.employees.filter(function(x){return x!==e});t.employees.forEach(function(x){x.morale=Math.max(0,x.morale-preview.moralePenalty)});t.training=t.training.filter(function(x){return x.employeeId!==id});t.development=t.development.filter(function(x){return x.employeeId!==id});t.dismissalShockMonths=preview.shockMonths;t.history.unshift({date:state.year+'年'+state.month+'月',text:e.name+'办理离职，团队士气 -'+preview.moralePenalty});sync(state);return {ok:true,message:e.name+'已办理离职，补偿 '+preview.severance.toLocaleString()+' 元',preview:preview}}
  // 长期低士气必须真的走人：负反馈回路闭合，同时给玩家一次明确的挽留决策（只在关键时刻出现）。
  var quitThreshold=30,quitGraceMonths=2,retainMorale=12,retainCostRate=.5;
  // ── P1 人才深化三机制（2026-09-24）────────────────────────────
  // ① 团队协同：同部门存在能力搭档（差≤10）士气 +1/月，存在内耗（士气差≥30）士气 -1/月。
  //    只动士气结算，效果经研发因子/绩效自然传导，不改产能公式（改动局部化，不破护栏）。
  // ② NPC 挖角：能力 ≥80 且市场薪资差 ≥15% 的员工，每月 hashText 只读判定（不碰推进 RNG）；
  //    触发后标记 poachOffer，玩家一个月内加薪 ≥20% 反制，否则离职（带走声望 -2）。
  // ③ 司龄沉淀：满 24/60/120 月分别 +2/+3/+5 有效能力（纯读派生 effectiveAbility，不改 ability 本身），
  //    离职即清零——老员工有真实价值。
  var SYNERGY_ABILITY_GAP=10,SYNERGY_MORALE_GAP=30,POACH_ABILITY_MIN=80,POACH_SALARY_GAP=.15,POACH_RAISE=.2;
  // 员工个性（2026-09-26 现代规划第一层）：把员工从数值工人变成有性格的人。
  // 每人入职掷 1-2 个 trait（seeded）；trait 影响：协同相容（搭档/内耗判定升级）、
  // 士气基线、挖角抗性。纯增量字段，不动 ability/morale 老口径（30+ 测试耦合）。
  var EMPLOYEE_TRAITS={
    perfectionist:{name:'完美主义',desc:'交付品质高但节奏慢',synergyWith:['mentor','steady'],conflictWith:['impulsive'],moraleBase:0,diggingResist:.1},
    // 时代特质（2026-09-27）：随年代进出池——招聘市场永远反映当下技能结构。
    typewriter:{name:'打字快手',desc:'字处理时代的效率标杆',synergyWith:['perfectionist'],conflictWith:[],moraleBase:1,diggingResist:.05,fromYear:1984,toYear:1996},
    repair:{name:'修理行家',desc:'攒机维修一把好手',synergyWith:['eager'],conflictWith:[],moraleBase:0,diggingResist:.1,fromYear:1984,toYear:2006},
    webdev:{name:'网页开发者',desc:'互联网泡沫期的稀缺手艺',synergyWith:['nightowl','eager'],conflictWith:[],moraleBase:1,diggingResist:.08,fromYear:1996,toYear:2014},
    certified:{name:'认证达人',desc:'思科微软认证加持',synergyWith:['steady'],conflictWith:[],moraleBase:0,diggingResist:.12,fromYear:2001},
    mobile:{name:'移动开发者',desc:'App 时代的多面手',synergyWith:['webdev','nightowl'],conflictWith:[],moraleBase:1,diggingResist:.08,fromYear:2010},
    aifluent:{name:'AI 原住民',desc:'大模型用得炉火纯青',synergyWith:['nightowl'],conflictWith:[],moraleBase:2,diggingResist:.1,fromYear:2020},
    mentor:{name:'乐于带人',desc:'团队黏合剂',synergyWith:['steady','eager','perfectionist'],conflictWith:[],moraleBase:2,diggingResist:.15},
    eager:{name:'冲劲十足',desc:'上手快稳定性差',synergyWith:['mentor','impulsive'],conflictWith:['perfectionist'],moraleBase:1,diggingResist:0},
    steady:{name:'沉稳可靠',desc:'波动小上限稳',synergyWith:['mentor','perfectionist'],conflictWith:['impulsive'],moraleBase:2,diggingResist:.1},
    impulsive:{name:'急脾气',desc:'爆发力强易内耗',synergyWith:['eager'],conflictWith:['steady','perfectionist'],moraleBase:-1,diggingResist:0},
    nightowl:{name:'夜猫子',desc:'独处效率高',synergyWith:[],conflictWith:['eager'],moraleBase:0,diggingResist:.05}
  };
  // 入职掷 trait（写路径专用；每员工 1-2 个，seeded）
  function rollTraits(state,seq){
    // 防御：裸 state / vm 沙箱（progression-test）下 Random 可能缺——退回无 trait（老存档兼容）。
    if(!Random||!state||!Number.isFinite(state.months))return [];
    var pool=Object.keys(EMPLOYEE_TRAITS).filter(function(k){var tr=EMPLOYEE_TRAITS[k];return (!tr.fromYear||state.year>=tr.fromYear)&&(!tr.toYear||state.year<tr.toYear)}),count=Random.seeded(state,'traits|'+seq+'|'+state.months,100)<30?2:1,traits=[];
    for(var i=0;i<count;i++){
      var pick=pool[Random.seeded(state,'trait-pick|'+seq+'|'+i+'|'+state.months,pool.length)];
      if(traits.indexOf(pick)<0)traits.push(pick);
    }
    return traits;
  }
  // 个性相容（纯读）：a/b 返回 +1 相投 / -1 冲突 / 0 无感
  function traitCompat(a,b){
    var ta=a.traits||[],tb=b.traits||[];
    for(var i=0;i<ta.length;i++){
      var def=EMPLOYEE_TRAITS[ta[i]];
      if(!def)continue;
      for(var j=0;j<tb.length;j++){
        if(def.synergyWith.indexOf(tb[j])>=0)return 1;
        if(def.conflictWith.indexOf(tb[j])>=0)return -1;
      }
    }
    return 0;
  }
  // 挖角抗性加成（纯读）：trait 自带 resist 之和
  // 士气基线加成（纯读）
  function traitMoraleBase(e){
    return (e.traits||[]).reduce(function(n,k){return n+((EMPLOYEE_TRAITS[k]&&EMPLOYEE_TRAITS[k].moraleBase)||0)},0);
  }
  function synergyDelta(deptList){
    // 返回 {pairs, conflicts}：同部门搭档对数与内耗对数
    var pairs=0,conflicts=0;
    for(var i=0;i<deptList.length;i++)for(var j=i+1;j<deptList.length;j++){
      var a=deptList[i],b=deptList[j];
      var compat=traitCompat(a,b);
      if(compat>0)pairs++;
      else if(compat<0)conflicts++;
      if(Math.abs((a.ability||0)-(b.ability||0))<=SYNERGY_ABILITY_GAP)pairs++;
      if(Math.abs((a.morale||0)-(b.morale||0))>=SYNERGY_MORALE_GAP)conflicts++;
    }
    return {pairs:pairs,conflicts:conflicts};
  }
  function marketSalary(state,e){return salaryAtYear(Math.round((e.salary||0)/(1+((e.level||1)-1)*.15)),state.year)}
  function settlePoach(state){
    var t=ensure(state).talent,notices=[];
    var comps=(state.market&&state.market.competitors)||[];
    var seed=(state.rng&&Number.isFinite(state.rng.seed))?state.rng.seed:0;
    t.employees.forEach(function(e){
      // 股权激励免疫：已有要约也被保护（公司用真金白银留下了人）
      if(e.equityGrant&&((e.equityGrant.immuneUntil||0)>(state.months||0))){e.poachOffer=0;return}
      if((Number(e.poachOffer)||0)>0){
        // 挖角要约：标记月 < 当前月（跨月未处理）→ 离职；本月刚标记 → 保留等待玩家加薪反制。
        // 同月重复调用（读档/重算）走 return 分支，不重复判定——幂等。
        if((e.poachOffer||0)<state.months){
          e.poachOffer=0;e._poachQuit=1;return;
        }
        return;
      }
      // 股权激励免疫期：不可被挖（真实：期权未归属不敢走）
      if(e.equityGrant&&((e.equityGrant.immuneUntil||0)>(state.months||0)))return;
      if((Number(e.ability)||0)<POACH_ABILITY_MIN)return;
      var market=marketSalary(state,e);
      if(market&&e.salary>=market*(1-POACH_SALARY_GAP))return;
      var hostile=comps.filter(function(c){return (c.relation||0)<10});
      if(!hostile.length)return;
      var roll=Random.hashText(seed+'|poach|'+e.id+'|'+state.months)%100;
      if(roll<4){ // 每月 4% 基础概率
        e.poachOffer=state.months;e.poachBaseSalary=e.salary;
        var poacher=hostile[roll%hostile.length];
        notices.push(poacher.name+'向'+e.name+'发出挖角要约（能力 '+e.ability+'）；一个月内加薪 ≥20% 可挽留');
        t.history.unshift({date:state.year+'年'+state.month+'月',text:poacher.name+'试图挖角'+e.name});
        if(state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:state.year+'年'+state.month+'月',type:'人才',text:poacher.name+'向研发骨干'+e.name+'发出挖角要约'});
      }
    });
    var left=t.employees.filter(function(e){return e._poachQuit});
    if(left.length){
      t.employees=t.employees.filter(function(e){return !e._poachQuit});
      state.rep=Math.max(0,(state.rep||0)-2*left.length);
      var names=left.map(function(e){return e.name}).join('、');
      t.history.unshift({date:state.year+'年'+state.month+'月',text:names+' 被竞争对手挖角离职'});
      if(state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:state.year+'年'+state.month+'月',type:'人才',text:'核心成员'+names+'被竞争对手挖走，公司声望受损'});
      notices.push(names+' 被 NPC 竞争对手挖角离职；公司声望 -'+(2*left.length)+'。加薪挽留可避免骨干流失');
    }
    return notices;
  }
  // 司龄沉淀：纯读派生。hire 时记录 hiredMonth（ensure 兜底补齐）。
  var TENURE_TIERS=[[120,5],[60,3],[24,2]];
  // ── 现实对齐②（2026-09-24）：股权激励留骨干 ──────────────────
  // 真实科技公司留人核心手段：给核心成员虚拟股权（简化为净利 1% 年化分红权）。
  // 效果：士气 +15（一次性）、挖角免疫 12 个月（poachOffer 判定跳过）、离职风险清零。
  // 代价：每月按上月净利 1% 计提激励池（无净利不计提）；离职时股权自动收回。
  var EQUITY_SHARE=.01,EQUITY_MORALE=15,EQUITY_IMMUNE_MONTHS=12;
  function grantEquity(state,id){
    var t=ensure(state).talent,e=t.employees.find(function(x){return x.id===id});
    if(!e)return {ok:false,message:'员工不存在'};
    if(e.equityGrant)return {ok:false,message:e.name+'已持有股权激励'};
    if(state.year<1999)return {ok:false,message:'股权激励 1999 年后才开放'};
    if((Number(e.ability)||0)<70)return {ok:false,message:'股权激励面向核心成员（能力 ≥70），'+e.name+'当前 '+e.ability};
    e.equityGrant={since:state.year+'年'+state.month+'月',immuneUntil:(state.months||0)+EQUITY_IMMUNE_MONTHS};
    e.morale=Math.min(100,e.morale+EQUITY_MORALE);
    e.quitRisk=0;e.poachOffer=0;
    t.history.unshift({date:state.year+'年'+state.month+'月',text:e.name+'获授虚拟股权（净利 1% 分红权），士气 +'+EQUITY_MORALE});
    if(state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:state.year+'年'+state.month+'月',type:'人才',text:'授予核心成员'+e.name+'虚拟股权，绑定未来三年发展'});
    return {ok:true,message:e.name+'已获授股权激励：士气 +'+EQUITY_MORALE+'，12 个月内不被挖角，公司每月按净利 1% 计提激励'};
  }
  function settleEquity(state,notices){
    var t=ensure(state).talent;
    var holders=t.employees.filter(function(e){return e.equityGrant});
    if(!holders.length)return;
    var lastNet=((state.report&&state.report.months)||[])[0];
    // P1-A2（2026-11-30）：股权池按「上月经营净额」计提——旧值用 last.net（全部现金净额），
    // 上月借 100 万则 3 名持有人白得 3 万股权激励。经营净额 = 经营流入 − 全部支出；旧行现算。
    if(!lastNet)return;
    var opNet=Cash.rowOperating(lastNet).net;
    if(opNet<=0)return;
    var pool=Math.round(opNet*EQUITY_SHARE*holders.length/10)*10;
    if(pool<=0)return;
    if(state.cash>=pool){Cash.change(state,-pool,'股权激励');
      if(state.month%3===1)notices.push('股权激励池 '+pool.toLocaleString()+' 元（'+holders.length+' 名持有人）');
      // P2：累计额只在实付时增加（旧写法现金不足跳过扣款却仍累计，账实不符）
      t.equityPoolPaid=(t.equityPoolPaid||0)+pool;
    }
  }
  // ── 情感②（2026-09-24）：员工背景小传 ──────────────────
  // 纯读派生（hashText 确定性）：名字→籍贯/前东家/入行故事，不占存档、不随读档漂移。
  // 让花名册上的名字变成"人"——招聘决策从纯数值比较变成有温度的取舍。
  var BIO_ORIGINS=['河北保定','山西太原','辽宁沈阳','江苏南京','浙江杭州','广东广州','四川成都','陕西西安','湖北武汉','湖南长沙','山东济南','福建厦门'];
  var BIO_PAST=['国企技术员','中学电脑教师','电子市场柜哥','报社排版员','无线电修理学徒','纺织厂电工','图书管理员','邮局话务员','部队通信兵','供销社会计','个体组装机商','录像厅老板'];
  var BIO_STORIES=['自学 BASIC 三年','拆过全村第一台电视','给县志画过排版','靠一本《无线电》入门','帮邻居修好过收音机上百台','在机房值过一千个夜班','抄过程序到软盘装满一书包','用工资买了第一台计算器','给学校攒过整间机房','在柜台前练出速算心算'];
  function employeeBio(e){
    if(!e||!e.name)return '';
    var h=function(key,n){return GameRandom.hashText('bio|'+e.name+'|'+key)%n};
    return BIO_ORIGINS[h('o',BIO_ORIGINS.length)]+'人，此前是'+BIO_PAST[h('p',BIO_PAST.length)]+'，'+BIO_STORIES[h('s',BIO_STORIES.length)]+'。';
  }
  // ── 补②（2026-09-24）：员工团建 ──────────────────
  // 士气系统的主动动作：此前士气只能被动等（月结/协同/股权），现在可以花钱主动组织。
  // 成本 = 人均 120 元 × 在职人数（era 挂钩），全员士气 +10，冷却 2 个月（月月团建=灌水）。
  var TEAM_BUILD_PER_HEAD=120,TEAM_BUILD_MORALE=10,TEAM_BUILD_COOLDOWN=2;
  function teamBuildingPreview(state){
    var t=ensure(state).talent,heads=t.employees.length;
    if(!heads)return {ok:false,message:'还没有员工，先组建团队'};
    var cost=Math.round(salaryAtYear(TEAM_BUILD_PER_HEAD,state.year)*heads);
    var cooling=(t.lastTeamBuilding||-99)+TEAM_BUILD_COOLDOWN>(state.months||0);
    return cooling?{ok:false,message:'上次团建刚结束不久（冷却 '+(t.lastTeamBuilding+TEAM_BUILD_COOLDOWN-(state.months||0))+' 月）'}:{ok:state.cash>=cost,message:state.cash<cost?'现金不足（需 '+cost.toLocaleString()+'）':'',cost:cost,heads:heads,moraleGain:TEAM_BUILD_MORALE};
  }
  function runTeamBuilding(state){
    var q=teamBuildingPreview(state);
    if(!q.ok)return q;
    Cash.change(state,-q.cost,'团队建设');
    var t=state.talent;
    t.employees.forEach(function(e){e.morale=Math.min(100,(Number(e.morale)||0)+TEAM_BUILD_MORALE)});
    t.lastTeamBuilding=state.months;
    t.history.unshift({date:state.year+'年'+state.month+'月',text:'全员团建：士气 +'+TEAM_BUILD_MORALE});
    return {ok:true,message:'团建完成：全员士气 +'+TEAM_BUILD_MORALE,cost:q.cost};
  }
  function tenureBonus(e,months){
    var hired=Number(e&&e.hiredMonth);
    if(!Number.isFinite(hired))return 0;
    var span=(months||0)-hired;
    for(var i=0;i<TENURE_TIERS.length;i++)if(span>=TENURE_TIERS[i][0])return TENURE_TIERS[i][1];
    return 0;
  }
  function effectiveAbility(e,months){return Math.min(100,(Number(e&&e.ability)||0)+tenureBonus(e,months))}
  function quitRiskNote(e){return (Number(e&&e.quitRisk)||0)>0?'士气持续过低，下月仍无改善将离职':(Number(e&&e.poachOffer)||0)>0?'收到挖角要约，加薪 ≥20% 可挽留':''}
  function settleQuitRisk(state){
    ensure(state);
    var t=state.talent,notices=[],left=[];
    t.employees.forEach(function(e){
      if(e.morale<quitThreshold)e.quitRisk=(Number(e.quitRisk)||0)+1;
      else e.quitRisk=0;
    });
    t.employees=t.employees.filter(function(e){
      if((Number(e.quitRisk)||0)<quitGraceMonths)return true;
      left.push(e);return false;
    });
    if(left.length){
      t.employees.forEach(function(e){e.morale=Math.max(0,e.morale-2)});
      state.rep=Math.max(0,(state.rep||0)-left.length);
      var names=left.map(function(e){return e.name}).join('、');
      t.history.unshift({date:state.year+'年'+state.month+'月',text:names+' 因长期士气过低离职'});
      notices.push(names+' 因长期士气过低离职；剩余团队士气 -2，公司声望 -'+left.length);
      // #P4 流失挂钩：骨干离职直接冲击在研项目——进度冻结 2 月、模式强制回稳、导师辅导中断 2 月。
      // 骨干 = 在研 teamLeader 或 能力>75 的研发部成员；识别放这里（talent 层），
      // 但字段写在 operations.project 上（operations 层月结时消费），保持模块单向依赖。
      var p=state.operations&&state.operations.project;
      if(p&&window.OperationsGame){
        var backbone=left.filter(function(e){
          return e.dept==='研发部'&&(p.teamLeader===e.id||(Number(e.ability)||0)>75);
        });
        if(backbone.length){
          p.progressFreeze=Math.max(Number(p.progressFreeze)||0,2);
          state.operations.mode='steady';
          p.coachLapseMonths=Math.max(Number(p.coachLapseMonths)||0,2);
          var bn=backbone.map(function(e){return e.name}).join('、');
          state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'骨干 '+bn+' 离职，《'+p.name+'》进度冻结 2 个月、研发模式回到稳健、导师辅导中断'});
          notices.push('研发骨干 '+bn+' 离职：《'+p.name+'》进度冻结 2 个月，研发模式已回到稳健，导师辅导中断 2 个月');
        }
      }
      sync(state);
    }
    return notices;
  }
  // 绩效淘汰（2026-09-26）：连续 PERF_EXIT_MONTHS 个月评级 C 且期间无改善 →
  // 公司主动解除劳动合同。与 settleQuitRisk（士气过低自动离职）同构，两条退出通道
  // 互不覆盖：一个是"人要走"，一个是"公司不要了"。
  // 规则前置公示：第一次进入 C 只警告（给玩家一整月补救窗口：培训 / 加薪 / 换岗），
  // 第二次仍为 C 才真正解除。解除成本与主动解雇一致（1.5×月薪补偿 + 结清欠薪 +
  // 全员士气 -6 + 2 个月招聘震慑），所以"留一个低绩效员工"是付费选择，不是免费拖着。
  // 现金或结构性阻塞（如该员工是在研项目负责人）时解除延后到下月，条件转销——
  // 不做"付不起就免罚"，也不做隐藏判负。
  // 精简经营（2026-11-17）：手工绩效面板与连续 C 自动淘汰同时下线。
  // 保留本函数作为旧存档/旧脚本兼容入口，只清理历史倒计时，不再解除任何员工。
  // 员工成长统一走培训，离职只保留玩家主动办理与既有士气离职规则。
  function settlePerformanceTrack(state){
    ensure(state);
    state.talent.employees.forEach(function(e){e.lowPerfMonths=0;e.lowPerfWarned=false;e.lowPerfBlocked=0});
    return [];
  }
  function retainPreview(state,id){
    ensure(state);
    var t=state.talent,e=t.employees.find(function(x){return x.id===id});
    if(!e)return {ok:false,message:'员工不存在'};
    var cost=Math.max(100,Math.round(e.salary*retainCostRate/10)*10);
    var message=!(Number(e.quitRisk)||0)?'该员工目前没有离职风险':e.retainedPeriod===state.year+'-'+state.month?'本月已经与该员工沟通过':state.cash<cost?'现金不足，无法安排挽留沟通':'';
    return {ok:!message,message:message,employee:e,cost:cost,moraleGain:retainMorale,afterCash:state.cash-cost,period:state.year+'年'+state.month+'月'};
  }
  function retainEmployee(state,id){
    var q=retainPreview(state,id);
    if(!q.ok)return q;
    Cash.change(state,-q.cost,'员工挽留');
    q.employee.morale=Math.min(100,q.employee.morale+retainMorale);
    q.employee.quitRisk=0;
    q.employee.retainedPeriod=state.year+'-'+state.month;
    q.employee.history.unshift(q.period+' 挽留沟通');
    state.talent.history.unshift({date:q.period,text:q.employee.name+'挽留沟通完成，士气 +'+retainMorale+'，支出 ¥'+q.cost.toLocaleString()});
    return {ok:true,message:q.employee.name+'挽留成功，士气 +'+retainMorale+'，支出 ¥'+q.cost.toLocaleString(),preview:q};
  }
  function settleMonth(state){
    ensure(state);
    var t=state.talent,notices=[],wages=payroll(state)+arrears(state),budget=window.CompanyGame?CompanyGame.budgetImpact(state):{talent:0},inflation=window.ProgressionGame?ProgressionGame.moralePenalty(state):0,developmentBonus=hasSpecialty(state,'管理部','员工发展')?2:0;
    t.ceo.arrears+=t.ceo.salary;
    t.employees.forEach(function(e){e.arrears+=e.salary});
    if(state.cash>=wages){
      Cash.change(state,-wages,'工资');
      t.ceo.arrears=0;
      var budgetGain=0,budgetRecipients=0;
      // 团队协同并入主结算 base（与预算同段同钳制）——事后追加会改变上限基准，吞掉预算增益（talent-test 隔离对比）。
      var byDept={};t.employees.forEach(function(e){(byDept[e.dept]=byDept[e.dept]||[]).push(e)});
      var synergyByDept={};Object.keys(byDept).forEach(function(dept){synergyByDept[dept]=synergyDelta(byDept[dept])});
      var synergyNoted={},ceoExecBonus=t.ceo.salary>=ceoSalaryBounds(state).execThreshold?1:0;
      t.employees.forEach(function(e){
        var syn=synergyByDept[e.dept]||{pairs:0,conflicts:0};
        var synDelta=0;
        if(syn.pairs&&!syn.conflicts)synDelta=1;else if(syn.conflicts&&!syn.pairs)synDelta=-1;
        var base=e.morale+1+synDelta+leadershipBonus(t.ceo.ability)+developmentBonus+ceoExecBonus-inflation+traitMoraleBase(e);e.arrears=0;e.morale=Math.max(0,Math.min(100,base+budget.talent));var gain=e.morale-Math.max(0,Math.min(100,base));budgetGain+=gain;if(gain>0)budgetRecipients++;
        if(synDelta&&!synergyNoted[e.dept]){synergyNoted[e.dept]=1;notices.push(e.dept+(synDelta>0?'团队协同良好，士气 +1':'存在士气落差，团队内耗，士气 -1')+'（已并入士气结算）')}
      });
      if(budget.talent)notices.push(!t.employees.length?'人才专项预算未生效：当前没有员工':budgetGain>0?'人才专项预算：'+budgetRecipients+' 名员工获得额外加成，士气合计 +'+budgetGain+'（已计入上下限）':'人才专项预算未产生额外士气增益：受士气上下限约束');
      if(developmentBonus)notices.push('员工发展特长：每名员工士气结算修正 +'+developmentBonus+'（与其他加成合并计算，受上下限约束）');
      if(ceoExecBonus&&t.employees.length)notices.push('CEO 高管薪酬激励：每名员工士气结算额外 +'+ceoExecBonus+'（与其他加成合并计算，受上下限约束）');
      if(inflation&&t.employees.length)notices.push('通胀影响：每名员工士气结算修正 -'+inflation+'（与薪资、管理和预算加成合并计算）')
    }else{
      t.employees.forEach(function(e){e.morale=Math.max(0,e.morale-12)});
      state.rep=Math.max(0,state.rep-2);
      notices.push('薪资支付失败，累计欠薪 '+wages.toLocaleString()+' 元，团队士气下降');
      if(budget.talent)notices.push('人才专项预算未生效：薪资支付失败')
    }
    t.training.forEach(function(plan){
      plan.monthsLeft--;
      if(plan.monthsLeft<=0){
        var isCeo=plan.employeeId==='CEO',e=isCeo?t.ceo:t.employees.find(function(x){return x.id===plan.employeeId});
        if(e){
          var gained=Math.max(0,Math.min(plan.gain,100-e.ability));
          e.ability+=gained;
          if(!isCeo)e.morale=Math.min(100,e.morale+5);
          e.history.unshift(state.year+'年'+state.month+'月 完成'+plan.courseName);
          notices.push(e.name+'完成'+plan.courseName+'，能力 +'+gained)
        }
      }
    });
    t.training=t.training.filter(function(x){return x.monthsLeft>0});
    t.development.forEach(function(plan){plan.monthsLeft--;if(plan.monthsLeft<=0){var e=t.employees.find(function(x){return x.id===plan.employeeId});if(e){var gained=Math.max(0,Math.min(plan.gain,100-e.ability));e.ability+=gained;e.history.unshift(state.year+'年'+state.month+'月 完成'+plan.planName);notices.push(e.name+'完成'+plan.planName+'，能力 +'+gained)}}});
    t.development=t.development.filter(function(x){return x.monthsLeft>0});
    if(t.dismissalShockMonths>0)t.dismissalShockMonths--;
    settleEquity(state,notices);
    settlePoach(state).forEach(function(text){notices.push(text)});
    settleQuitRisk(state).forEach(function(text){notices.push(text)});
    settlePerformanceTrack(state).forEach(function(text){notices.push(text)});
    sync(state);
    return notices
  }
  window.TalentGame={EMPLOYEE_TRAITS:EMPLOYEE_TRAITS,traitCompat:traitCompat,traitMoraleBase:traitMoraleBase,quitThreshold:quitThreshold,quitGraceMonths:quitGraceMonths,courses:courses,performancePlans:performancePlans,departments:departments,ordinaryRoles:ordinaryRoles,rejectionReasons:rejectionReasons,ensure:ensure,capacity:capacity,payroll:payroll,hire:hire,ordinaryQuote:ordinaryQuote,hireOrdinary:hireOrdinary,refresh:refresh,renewAnnualMarket:renewAnnualMarket,nationalAnnualWage:nationalAnnualWage,salaryAtYear:salaryAtYear,train:train,performancePeriod:performancePeriod,performanceCost:performanceCost,performanceImpact:performanceImpact,performancePreview:performancePreview,applyPerformancePlan:applyPerformancePlan,salaryPreview:salaryPreview,promotionPreview:promotionPreview,bonusPreview:bonusPreview,raiseSalary:raiseSalary,promote:promote,bonus:bonus,transferPreview:transferPreview,transfer:transfer,dismissPreview:dismissPreview,dismiss:dismiss,settleMonth:settleMonth};
  Object.assign(window.TalentGame,{arrears:arrears,payArrears:payArrears,leadershipBonus:leadershipBonus,improveAbility:improveAbility,recruitmentStatus:recruitmentStatus,candidateEliminationPreview:candidateEliminationPreview,eliminateCandidate:eliminateCandidate,hasSpecialty:hasSpecialty,performanceScore:performanceScore,performanceRating:performanceRating,performanceTrack:performanceTrack,perfExitMonths:PERF_EXIT_MONTHS,quitRiskNote:quitRiskNote,settlePerformanceTrack:settlePerformanceTrack,settleQuitRisk:settleQuitRisk,retainPreview:retainPreview,retainEmployee:retainEmployee,synergyDelta:synergyDelta,tenureBonus:tenureBonus,effectiveAbility:effectiveAbility,settlePoach:settlePoach,grantEquity:grantEquity,employeeBio:employeeBio,teamBuildingPreview:teamBuildingPreview,runTeamBuilding:runTeamBuilding,settleEquity:settleEquity,repairIds:repairEmployeeIds,ceoSalaryBounds:ceoSalaryBounds,ceoSalaryPreview:ceoSalaryPreview,setCeoSalary:setCeoSalary});
})();
