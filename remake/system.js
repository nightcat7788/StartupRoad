(function(){
  'use strict';
  var Cash=window.GameCash || (typeof require==='function'?require('./cash.js'):null);
  // 一次性 faucet 的两条硬规则（评审 #18）：
  // 1) 现金部分挂 priceIndex，否则后期被工资/租金曲线稀释成噪声、早期又过重；
  // 2) founding 这类"开局白送"的成就不给现金（它会抹平几种出身之间的资金差异），
  //    改为声望/知名度这类非货币奖励——成就该给的是荣誉，不是第二笔启动资金。
  // 现金总额由 14.8 万降到 3.1 万（约开局资金的 3%），差额转为声望与知名度。
  function eraCash(state,base){
    var idx=window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(state.year):1;
    return Math.round(base*idx/100)*100;
  }
  var achievementDefs=[
    {id:'founded',name:'初创启航',desc:'创建属于自己的科技公司。',reward:0,honor:2,fame:0,test:function(){return true}},
    {id:'project',name:'首次交付',desc:'完成第一个商业项目。',reward:2000,honor:2,fame:3,test:function(s){return (s.history||[]).some(function(x){return x.ok})}},
    {id:'building',name:'自有园区',desc:'建成第一栋自有楼宇。',reward:2500,honor:3,fame:0,test:function(s){return ((s.estate||{}).lots||[]).some(function(x){return x.owner==='player'&&x.floors})}},
    {id:'product',name:'产品诞生',desc:'发布第一款自研产品。',reward:2500,honor:2,fame:3,test:function(s){return ((s.operations||{}).products||[]).length>0}},
    {id:'team',name:'十人团队',desc:'在岗员工达到 10 人。',reward:3000,honor:2,fame:0,test:function(s){return s.staff>=10}},
    {id:'channel',name:'渠道新星',desc:'累计完成 5 笔客户订单。',reward:4000,honor:2,fame:0,test:function(s){return ((s.market||{}).deliveries||[]).length>=5}},
    {id:'award',name:'年度荣誉',desc:'在年度评选中获得奖项。',reward:5000,honor:4,fame:0,test:function(s){return ((s.report||{}).annual||[]).some(function(x){return x.playerAwards>0})}},
    {id:'portfolio',name:'产品矩阵',desc:'同时运营 2 款在售自研产品，形成互补产品线。',reward:3000,honor:2,fame:2,test:function(s){return ((s.operations||{}).products||[]).filter(function(x){return x.status==='active'}).length>=2}},
    {id:'breakthrough',name:'市场突破',desc:'品牌知名度达到 50，市场份额达到 20%。',reward:4000,honor:3,fame:0,test:function(s){return ((s.market||{}).awareness||0)>=50&&((s.market||{}).share||0)>=20}},
    {id:'network',name:'渠道布局',desc:'签订 2 家经销商或建立 1 条海外销售渠道。',reward:4500,honor:2,fame:0,test:function(s){return ((s.market||{}).dealers||[]).length>=2||(s.companyFinance&&((s.companyFinance.overseasChannels||[]).length+(s.companyFinance.overseasVentures||[]).length>0))}},
    {id:'longevity',name:'持续经营',desc:'经营满 5 年，并完成过至少一次月结。',reward:5500,honor:3,fame:0,test:function(s){return (s.months||0)>=60&&((s.report||{}).months||[]).length>0}}
  ];
  function ensure(state){if(!state.system)state.system={read:[],claimed:[],guideClaimed:[],settings:{density:'comfortable',motion:true},guideSeen:false};var x=state.system;if(!Array.isArray(x.read))x.read=[];if(!Array.isArray(x.claimed))x.claimed=[];if(!Array.isArray(x.guideClaimed))x.guideClaimed=[];if(!x.settings)x.settings={density:'comfortable',motion:true};return state}
  function achievements(state){ensure(state);return achievementDefs.map(function(a){return Object.assign({},a,{reward:eraCash(state,a.reward),complete:!!a.test(state),claimed:state.system.claimed.includes(a.id)})})}
  function claim(state,id){var a=achievements(state).find(function(x){return x.id===id});if(!a)return {ok:false,message:'成就不存在'};if(!a.complete)return {ok:false,message:'尚未满足成就条件'};if(a.claimed)return {ok:false,message:'奖励已经领取'};state.system.claimed.push(id);if(a.reward>0){Cash.change(state, a.reward, "成就奖励");}state.rep=Math.min(100,(state.rep||0)+1+(a.honor||0));if(a.fame&&state.market)state.market.awareness=Math.min(100,(state.market.awareness||0)+a.fame);return {ok:true,message:'领取 '+a.name+' 奖励：'+(a.reward>0?'¥'+a.reward.toLocaleString()+'、':'')+'声望 +'+(1+(a.honor||0))+(a.fame?'、知名度 +'+a.fame:'')}}
  function goals(state){
    ensure(state);var market=state.market||{},operations=state.operations||{},agencies=market.agencies||[],history=operations.history||[];
    var businessReady=agencies.some(function(a){return a.inventory>0||a.sold>0})||!!state.current||(state.history||[]).some(function(x){return x.ok})||!!operations.project||(operations.products||[]).length>0;
    var items=[
      {id:'team',name:'组建第一支团队',desc:'招聘至少 1 名员工；开局不会自动配备人手。',reward:3000,complete:state.staff>0},
      {id:'business',name:'开展第一项业务',desc:'代理产品完成备货，或承接商业项目、启动自研。',reward:5000,complete:businessReady},
      {id:'strategy',name:'确定月度重点',desc:'在月度经营台选择 1 项策略，确认成本与效果。',reward:8000,complete:!!operations.lastFocusPeriod||history.some(function(x){return /^本月重点：/.test(x.text||'')})},
      {id:'month',name:'完成首次月结',desc:'先核对待办和现金预测，再推进到下个月。',reward:12000,complete:state.months>0}
    ];
    items.forEach(function(x){x.reward=eraCash(state,x.reward);x.claimed=state.system.guideClaimed.includes(x.id);x.claimable=x.complete&&!x.claimed});
    var done=items.filter(function(x){return x.complete}).length,pendingRewards=items.filter(function(x){return x.claimable});
    return {done:done,total:items.length,current:items.find(function(x){return !x.complete})||null,items:items,pendingRewards:pendingRewards}
  }
  // P2-3 新手奖励结构化：现金奖励在百万级开局里没有体感，领取时追加可见的结构性反馈。
  var guidePerks={team:{rep:2,label:'声望 +2（小有名气）'},business:{fame:3,label:'知名度 +3（首批客户注意到你）'},strategy:{rep:1,label:'声望 +1（经营有章法）'},month:{fame:2,label:'知名度 +2（平稳起步）'}};
  function claimGoal(state,id){var item=goals(state).items.find(function(x){return x.id===id});if(!item)return {ok:false,message:'引导目标不存在'};if(!item.complete)return {ok:false,message:'完成目标后才能领取奖励'};if(item.claimed)return {ok:false,message:'该引导奖励已经领取'};state.system.guideClaimed.push(id);Cash.change(state,item.reward,'新手引导奖励');state.rep=Math.min(100,(state.rep||0)+1);var perk=guidePerks[id]||{},extra='';if(perk.rep){state.rep=Math.min(100,(state.rep||0)+perk.rep);extra+='、'+perk.label}if(perk.fame&&state.market){state.market.awareness=Math.min(100,(state.market.awareness||0)+perk.fame);extra+='、'+perk.label}return {ok:true,message:'领取 '+item.name+' 奖励 ¥'+item.reward.toLocaleString()+extra}}
  function messages(state){
    ensure(state);var rows=[{id:'welcome',actionable:false,type:'系统',title:'欢迎开始创业',text:'先观察市场、配置团队，再选择采购、自研或商业项目。',target:'home'}],m=state.market||{},f=state.companyFinance||{},o=state.operations||{},event=state.progression&&state.progression.economy&&state.progression.economy.pending;
    (m.orders||[]).filter(function(x){return x.status==='open'}).slice(0,4).forEach(function(x){rows.push({id:'order-'+x.id,type:'市场',title:x.monthsLeft<=0?'订单即将逾期':'待交付客户订单',text:x.customer+'需要 '+x.productName+' × '+x.qty+'，剩余 '+Math.max(0,x.monthsLeft)+' 个月。',target:'market'})});
    if(m.event&&!m.event.resolved)rows.push({id:'competition-'+m.event.title,type:'竞争',title:m.event.title,text:m.event.impact+'，需要决定应对策略。',target:'market'});
    if(f.propertyArrears>0)rows.push({id:'property-arrears-'+f.propertyArrears,type:'财务',title:'物业维护费待补缴',text:'累计欠费 '+f.propertyArrears.toLocaleString()+' 元，将在下次月结与当期费用一起扣除；出售楼宇不免除已有欠费。',target:'finance'});
    if(f.loan)rows.push({id:'loan-'+f.loan.amount+'-'+f.loan.monthsLeft+'-'+f.loan.nextPayment+'-'+(f.loan.principalArrears||0),actionable:!!(f.loan.principalArrears||f.loan.interestArrears),type:'财务',title:(f.loan.principalArrears||f.loan.interestArrears)?'贷款存在逾期':'贷款待还款',text:'下月应还 '+f.loan.nextPayment.toLocaleString()+' 元，剩余 '+f.loan.monthsLeft+' 期；已含欠息 '+(f.loan.interestArrears||0).toLocaleString()+' 元。',target:'bank'});
    ((f.governance||{}).pending||[]).filter(function(x){return x.status==='pending'}).forEach(function(x){rows.push({id:'approval-'+x.id,type:'公司',title:'待审批 · '+x.title,text:x.department+'申请 '+x.amount.toLocaleString()+' 元，剩余 '+x.expires+' 个月。请审核后批准或拒绝。',target:'governance',referenceId:x.id})});
    var project=o.project,projectId=project&&(project.id||project.name+'-'+(project.startedYear||''));
    if(project&&project.status==='review'&&project.milestone){var gate=project.milestone==='prototype'&&!project.prototypeReview,decision=window.OperationsGame&&window.OperationsGame.decisionFor(project);rows.push({id:'research-'+projectId+'-'+project.milestone+(gate?'-gate':''),type:'研发',title:'等待决策 · '+(gate?'原型评审':decision?decision.title:'研发里程碑'),text:'《'+project.name+'》已暂停推进，请进入自研工作台比较方案后作出选择。',target:'research'})}
    if(project&&project.status==='ready')rows.push({id:project.id?'release-'+project.id:'release-'+project.name,type:'研发',title:'自研产品等待发布',text:'《'+project.name+'》已完成研发，请进行发布评审。',target:'research'});
    if(event)rows.push({id:'history-'+event.id,type:'历史',title:event.title,text:event.desc+' 请制定本期应对策略。',target:'history'});
    var debt=window.TalentGame?TalentGame.arrears(state):0;
    if(debt)rows.unshift({id:'payroll-due-'+debt,type:'人才',title:'工资待补发 · 欠薪',text:'累计欠薪 '+debt.toLocaleString()+' 元，请到薪资预览补发。',target:'payroll'});
    (o.orders||[]).filter(function(x){return x.status==='payment_due'}).forEach(function(x){rows.push({id:'purchase-due-'+x.id,type:'采购',title:'采购到货等待尾款',text:'订单 '+x.id+' 需支付尾款后验收入库。',target:'procurement'})});
    (m.orders||[]).filter(function(x){return x.status==='overdue'}).forEach(function(x){rows.push({id:'overdue-'+x.id,type:'市场',title:'客户订单已经逾期',text:x.customer+' 的订单需要补救或协商。',target:'market'})});
    rows=rows.concat((state.system.notifications||[]).map(function(x){return Object.assign({},x,{actionable:false})}));
    return rows.map(function(x){return Object.assign({},x,{actionable:x.actionable!==false,read:state.system.read.includes(x.id)})})
  }
  function recordNotices(state,notices){var s=ensure(state).system;if(!Array.isArray(s.notifications))s.notifications=[];if(!Number.isFinite(s.noticeSeq))s.noticeSeq=0;notices.forEach(function(text){s.notifications.unshift({id:'notice-'+(++s.noticeSeq),type:'月结记录',title:state.year+'年'+state.month+'月经营动态',text:text,target:'report'})});s.notifications=s.notifications.slice(0,200);var retained=new Set(messages(state).map(function(x){return x.id}));s.read=s.read.filter(function(id){return retained.has(id)})}
  function markRead(state,id){ensure(state);if(!state.system.read.includes(id))state.system.read.push(id);return true}
  function markAllRead(state){messages(state).forEach(function(x){markRead(state,x.id)});return true}
  function unread(state){return messages(state).filter(function(x){return !x.read}).length}
  function setSettings(state,density,motion){ensure(state);if(!['comfortable','compact'].includes(density))return {ok:false,message:'界面密度设置无效'};state.system.settings={density:density,motion:!!motion};return {ok:true,message:'游戏设置已保存'}}
  window.SystemGame={recordNotices:recordNotices,ensure:ensure,eraCash:eraCash,achievements:achievements,claim:claim,goals:goals,claimGoal:claimGoal,messages:messages,markRead:markRead,markAllRead:markAllRead,unread:unread,setSettings:setSettings};
})();
