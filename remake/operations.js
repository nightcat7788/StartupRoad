(function(){
  'use strict';
  var Cash=window.GameCash || (typeof require==='function'?require('./cash.js'):null);
  var Random=window.GameRandom || (typeof require==='function'?require('./rng.js'):null);
  // Opening windows describe simulated demand, not the invention dates of technologies.
  var commercialProjects=[
    {id:'campus',name:'高校机房建设',client:'海河大学',type:'教育',from:1984,to:1993,need:68,months:3,cost:32000,reward:98000,risk:'较低',desc:'安装计算机与教学终端，完成机房配置和使用培训。'},
    {id:'repair',name:'电子设备维修网点',client:'京海电子',type:'服务',from:1984,to:1993,need:58,months:2,cost:18000,reward:54000,risk:'中等',desc:'建立维修服务网点，完成检测设备、备件与技术支持配置。'},
    {id:'ledger',name:'门店账目电子化',client:'海淀文具商店',type:'办公',from:1984,to:1993,need:45,months:2,cost:8000,reward:32000,risk:'较低',desc:'将纸面进销存录入单机账表，培训店员并交付打印报表。'},
    {id:'portal',name:'门户网站建设',client:'华星集团',type:'互联网',from:1994,to:2008,need:76,months:4,cost:45000,reward:120000,risk:'较高',desc:'建设企业信息网站，完成栏目、页面和内容发布培训。'},
    {id:'lan',name:'企业局域网改造',client:'北辰商贸',type:'网络',from:1994,to:2008,need:68,months:3,cost:36000,reward:102000,risk:'中等',desc:'铺设办公网络并配置共享打印、文件权限与网络验收。'},
    {id:'desktop-care',name:'办公电脑维护',client:'京西事务所',type:'服务',from:1994,to:2008,need:46,months:3,cost:10000,reward:50000,risk:'较低',desc:'检修办公电脑、整理文档备份并完成基础软件维护。'},
    {id:'mobile-order',name:'移动订货系统',client:'远成配送',type:'移动',from:2009,to:2014,need:78,months:4,cost:55000,reward:144000,risk:'较高',desc:'为外勤人员提供移动下单和订单同步，验证弱网络下的数据恢复。'},
    {id:'web-store',name:'网上商城建设',client:'星桥百货',type:'电商',from:2009,to:2014,need:70,months:3,cost:40000,reward:114000,risk:'中等',desc:'配置商品目录、购物流程和订单后台，完成商家操作培训。'},
    {id:'data-backup',name:'企业备份整理',client:'清源设计室',type:'服务',from:2009,to:2014,need:45,months:2,cost:12000,reward:40000,risk:'较低',desc:'梳理办公文件与设备，建立定期备份并演练数据恢复。'},
    {id:'iot-monitor',name:'园区设备监测',client:'城南物业',type:'物联网',from:2015,to:2022,need:80,months:4,cost:65000,reward:162000,risk:'较高',desc:'接入能耗与环境传感器，交付监测看板和异常告警流程。'},
    {id:'cloud-office',name:'云端协作迁移',client:'远成咨询',type:'云服务',from:2015,to:2022,need:72,months:3,cost:46000,reward:126000,risk:'中等',desc:'迁移团队文件，配置访问权限、协作空间和恢复演练。'},
    {id:'device-setup',name:'终端部署与培训',client:'邻里连锁',type:'服务',from:2015,to:2022,need:45,months:2,cost:14000,reward:44000,risk:'较低',desc:'部署门店终端、配置账号并培训员工完成日常业务操作。'},
    {id:'knowledge-assistant',name:'企业知识助手',client:'北辰咨询',type:'智能应用',from:2023,to:null,need:82,months:4,cost:76000,reward:180000,risk:'较高',desc:'整理授权知识库，开发问答助手并验证出处、权限和错误回答。'},
    {id:'edge-inspection',name:'边缘视觉质检',client:'精工制造',type:'工业应用',from:2023,to:null,need:75,months:3,cost:54000,reward:138000,risk:'中等',desc:'部署产线视觉检测设备，完成样本标注、误报验证和人工复核流程。'},
    {id:'data-readiness',name:'企业数据整理',client:'新程服务社',type:'服务',from:2023,to:null,need:45,months:2,cost:16000,reward:48000,risk:'较低',desc:'清理重复资料、建立分类与访问权限，为后续系统升级准备数据。'}
  ];
  // 合同毛利率上限：承接商业项目的回款相对启动资金的倍数。原表普遍为 2.7—5.0 倍且几乎
  // 无失败风险，长期经营诊断显示这使商业项目成为唯一跑得赢固定成本的路线，故统一收敛。
  // 下限取原始合同回款，保证 1984 基准年（priceIndex=1）的报价与原始合同表完全一致，
  // 上限只压制随年代系数被推高的部分，不会改写开局经济。
  var projectMarginCap=3;
  // #25 研发挂起惩罚错位：自研项目连续停滞（无团队投入或现金不足）达到该月数自动烂尾。
  // 把惩罚对准"拖延"而非"止损"——已投入沉没、当前团队士气 -2（低于主动取消的 -4）、释放唯一研发槽。
  var RESEARCH_SUSPEND_LIMIT=3;
  // #P1 续作/移植：成功产品可开续作（继承 ~70% 属性、4 折立项费、进度 50% 起）或移植到新平台
  // （进度 60% 起、缺陷 +2）。解锁阈值先给区间，跑长局护栏后再收敛。
  var SEQUEL_MIN_SCORE=70,SEQUEL_MIN_SOLD=3000,SEQUEL_COST_FACTOR=.4,SEQUEL_START_PROGRESS=50,PORT_START_PROGRESS=60,PORT_DEFECT_BONUS=2;
  // #P2 研发维度点数：把全局三档模式（steady/rush/polish）拆成 5 维权重分配。
  // 预算 = round(8 × fte)（fte 来自 projectTeam，区间 0.5–1.4 → 预算 4–11 点）。
  // totalW = tech+creative+experience+completeness，defectCtrl 不入，是减法项。
  // 仅改写 settleMonth 内 m.quality/m.defects 的固定倍率，progress 仍走 mode 基线（拍板）。
  // 系数 k=0.5/点；缺陷下限 max(0,…)。UI 步进器软上限 ceil(budget/2)，仅提示非硬约束。
  var RESEARCH_DEFECT_CTRL_K=.5;
  // #P3 模拟技术授权：立项时一次性支付 licenseFee（项目立项费 × LICENSE_COST_FACTOR），研发进度从 LICENSE_START_PROGRESS 起，
  // 里程碑 prototype/marketShift 预跳通过（沿用 P1 注入点），评分封顶 LICENSE_SCORE_CAP=74（B 档），月结按产品收入 × LICENSE_ROYALTY_RATE 计入 royalty 成本。
  // 买的授权标记 product.licenseInbound={fee, rate, signedMonth}；与既有专利台 market.patents[id] 字段独立，玩家可同款产品又买又卖。
  // 合规：界面明示"模拟技术授权，非真实企业专利/IP"；royalty 永不抽成 >0、评分永远不封顶 <=0（防止无成本捷径）。
  var LICENSE_COST_FACTOR=1.5,LICENSE_START_PROGRESS=55,LICENSE_SCORE_CAP=74,LICENSE_ROYALTY_RATE=.05;
  // #P1 续作/移植：把"是否满足续作门槛 + 继承哪些属性 + 立项费折扣"收敛成一个纯函数，
  // productStartPreview（用于费用/门槛提示）与 startProduct（用于实际注入继承属性）共用，避免两套逻辑漂移。
  // 门槛：评审≥70 或 累计销量≥3000 且未退市。继承约 70% 属性；移植额外 +2 缺陷。
  function resolveSequel(state,options){
    var p=options&&options.parentId?state.operations.products.find(function(x){return x.id===options.parentId}):null;
    if(!p)return {parent:null,inh:null,isSeq:false,isPort:false,costFactor:1,eligible:false};
    // 即使未达门槛也返回母本，让 productStartPreview 提示"未达续作门槛"而不是静默当普通立项处理。
    var eligible=p.status!=='retired'&&((p.score||0)>=SEQUEL_MIN_SCORE||(p.sold||0)>=SEQUEL_MIN_SOLD);
    if(!eligible)return {parent:p,inh:null,isSeq:false,isPort:false,costFactor:1,eligible:false};
    var inh={tech:Math.max(1,Math.round((p.tech||25)*.7)),creative:Math.max(1,Math.round((p.creative||25)*.7)),experience:Math.max(1,Math.round((p.experience||25)*.7)),completeness:Math.max(1,Math.round((p.completeness||5)*.7)),defects:Math.max(0,Math.round((p.defects||0)*.8)+(options&&options.kind==='port'?PORT_DEFECT_BONUS:0))};
    return {parent:p,inh:inh,isSeq:options&&options.kind==='sequel',isPort:options&&options.kind==='port',costFactor:SEQUEL_COST_FACTOR,eligible:true};
  }
  // #P2 默认权重：均分 8 点（tech/creative/experience/completeness 各 2，defectCtrl 0）。
  // 用 2 而非 budget/fte，避免不同 fte 团队首次进入研发时拿到的预算不一样导致显示跳动。
  // 玩家可继续微调，目标是让"快糙（rush+均分）"和"慢精（steady+全压 tech）"两条曲线都自然落地。
  function defaultResearchWeights(){return {tech:2,creative:2,experience:2,completeness:2,defectCtrl:0}}
  // 权重校验：保证 sum ≤ budget（hard cap）、单维 ≤ ceil(budget/2)（soft UI cap，0 表示"按基线补齐"）。
  // 负数、非有限数一律按 0 处理。返回 normalized 后的对象（不修改原对象）。
  function normalizeResearchWeights(w,budget){var b=Math.max(1,budget||0),cap=Math.max(1,Math.ceil(b/2)),src=w&&typeof w==='object'?w:{},out={tech:0,creative:0,experience:0,completeness:0,defectCtrl:0};['tech','creative','experience','completeness','defectCtrl'].forEach(function(k){var raw=Number(src[k]);out[k]=Number.isFinite(raw)&&raw>0?Math.max(0,Math.min(cap,Math.round(raw))):0});var sum=out.tech+out.creative+out.experience+out.completeness;if(sum>b){var s=b/sum;['tech','creative','experience','completeness'].forEach(function(k){out[k]=Math.floor(out[k]*s)})}return out}
  // 单点预算：round(8 × fte)。用于 UI 提示与权重校验。
  function researchWeightBudget(fte){return Math.max(1,Math.round(8*(Number.isFinite(fte)?fte:0)))}
  // P0-1 外包天花板：客户集中度惩罚。近 12 月同一客户回款占营收 >50% 后，该客户新合同报价 ×0.85
  //（"对方知道你离不开这一单"），把外包从永动机压回现金流缓冲垫。旋钮：CONCENTRATION_THRESHOLD / DISCOUNT。
  var CONCENTRATION_WINDOW=12,CONCENTRATION_THRESHOLD=.6,CONCENTRATION_DISCOUNT=.85;
  function clientConcentration(state,client){
    var hist=(state&&state.history||[]).filter(function(x){return x.ok&&x.reward>0&&x.client===client&&state.months-(x.monthsIndex||0)<=CONCENTRATION_WINDOW});
    var clientSum=hist.reduce(function(n,x){return n+x.reward},0);
    var total=(state&&state.history||[]).filter(function(x){return x.ok&&x.reward>0&&state.months-(x.monthsIndex||0)<=12}).reduce(function(n,x){return n+x.reward},0);
    return total>0?clientSum/total:0;
  }
  function commercialProjectOffers(state){var factor=window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(state.year):1;return commercialProjects.filter(function(p){return state.year>=p.from&&(p.to==null||state.year<=p.to)}).map(function(p){var cost=Math.round(p.cost*factor/100)*100,raw=Math.round(p.reward*factor/100)*100,cap=Math.max(p.reward,Math.round(cost*projectMarginCap/100)*100),reward=Math.min(raw,cap),concentration=clientConcentration(state,p.client),concentrated=concentration>CONCENTRATION_THRESHOLD;if(concentrated)reward=Math.round(reward*CONCENTRATION_DISCOUNT/100)*100;return Object.assign({},p,{cost:cost,reward:reward,concentration:Math.round(concentration*100)/100,concentrated:concentrated,concentrationNote:concentrated?'近 12 月该客户占营收 '+Math.round(concentration*100)+'%，议价力下降，报价 ×0.85':''})})}
  function commercialProjectBaseStep(state,p,efficiency){if(!p||!state.staff||state.ability<=0)return 0;var factor=Number(efficiency);if(!Number.isFinite(factor)||factor<=0)factor=1;return Math.max(0,Math.min(68,Math.ceil(100/Math.max(1,p.months)*state.ability/Math.max(1,p.need)*factor)))}
  function commercialProjectStep(state,p,efficiency){if(!p||!state.staff||state.ability<=0)return 0;var base=commercialProjectBaseStep(state,p,efficiency);return Math.min(Math.max(0,100-(Number(p.progress)||0)),base+(p.supportBoost||0))}
  function commercialProjectForecast(state,p,efficiency){var months=Math.max(0,Number.isFinite(Number(p&&p.monthsLeft))?Number(p.monthsLeft):Number(p&&p.months)||0),progress=Math.max(0,Number(p&&p.progress)||0),step=commercialProjectBaseStep(state,p,efficiency),normal=Math.min(100,progress+step*months),supportGain=Math.min(12,Math.max(0,100-progress-step));return {months:months,progressPerMonth:step,forecastPercent:normal,supportedForecastPercent:Math.min(100,normal+supportGain),onTime:normal>=100,supportCanFinish:normal+supportGain>=100}}
  function commercialSupportPreview(state,efficiency){var p=state.current;if(!p)return {ok:false,message:'当前没有执行中的商业项目'};var step=commercialProjectStep(state,p,efficiency),gain=p.supportUsed?0:Math.min(12,Math.max(0,100-p.progress-step)),cost=Math.ceil(p.cost*.2),message=!Number.isFinite(cost)||cost<=0?'合同启动金额异常，无法安排外援':p.supportUsed?'本项目已经安排过外援协作':!state.staff||state.ability<=0?'需先恢复公司团队，外援不能独立履约':p.monthsLeft<=0?'项目已经超过交付期限':!step||!gain?'按当前进度无需外援协作':state.cash<cost?'现金不足，无法支付外援费用':'';return {ok:!message,message:message,project:p,cost:cost,afterCash:state.cash-cost,progress:p.progress,normalProgress:p.progress+step,supportedProgress:p.progress+step+gain,gain:gain}}
  function arrangeCommercialSupport(state,efficiency){var q=commercialSupportPreview(state,efficiency);if(!q.ok)return {ok:false,message:q.message};Cash.change(state,-q.cost,'商业项目外援');q.project.supportUsed=true;q.project.supportBoost=12;q.project.supportCost=q.cost;return {ok:true,message:'外援已安排，下次有团队推进的月结最多增加12点进度，不保证按期交付'}}
  // 商业项目风险落地：合同标注的"较低/中等/较高"必须真的产生后果，否则标注是假信息。
  // 判定用稳定型随机（seeded）：玩家不能预读，也不能靠读档重刷同一个月的结果。
  var incidentRisk={'较低':.06,'中等':.12,'较高':.20};
  var incidentKinds=[
    {kind:'rework',title:'需求返工',stepFactor:.5,costRate:0,monthsDelta:0},
    {kind:'cost',title:'追加投入',stepFactor:1,costRate:.15,monthsDelta:0},
    {kind:'scope',title:'需求变更',stepFactor:1,costRate:0,monthsDelta:-1}
  ];
  function commercialIncidentChance(state,p){
    var base=incidentRisk[p&&p.risk]||.08,margin=(Number(state&&state.ability)||0)-(Number(p&&p.need)||0);
    return Math.min(base,Math.max(base*.4,base*(1-margin/100)));
  }
  function commercialIncidentPreview(state,p){
    if(!p)return null;
    return {chance:commercialIncidentChance(state,p),riskLabel:p.risk||'中等',kinds:incidentKinds.length,penaltyRate:.2};
  }
  function settleCommercialIncident(state,p){
    if(!p)return null;
    var chance=commercialIncidentChance(state,p);
    var roll=Random?Random.seeded(state,'incident|'+p.id+'|'+state.months,1000):((state.months*13)%1000);if(Random&&Random.recordDecision)Random.recordDecision(state,'incident|'+p.id+'|'+state.months,1000);
    var hit=roll<Math.round(chance*1000);
    var pick=Random?Random.seeded(state,'incident-kind|'+p.id+'|'+state.months,incidentKinds.length):((state.months)%incidentKinds.length);
    var def=incidentKinds[pick]||incidentKinds[0];
    if(!hit)return null;
    var cost=Math.round((Number(p.cost)||0)*def.costRate);
    if(cost)Cash.change(state,-cost,'项目追加投入');
    if(!Array.isArray(p.incidents))p.incidents=[];
    var item={date:state.year+'年'+state.month+'月',kind:def.kind,title:def.title,cost:cost,monthsDelta:def.monthsDelta};
    p.incidents.unshift(item);
    return Object.assign({},def,{cost:cost,record:item,
      text:'《'+p.name+'》'+def.title+(def.kind==='rework'?'，本月团队进度减半':def.kind==='cost'?'，追加支出 ¥'+cost.toLocaleString():'，交付期限提前 1 个月')});
  }
  function commercialOverduePenalty(state,p){
    var penalty=Math.round((Number(p&&p.cost)||0)*.2);
    return {penalty:penalty,relations:-8,rep:-2,text:'项目逾期中止：违约金 ¥'+penalty.toLocaleString()+'，客户关系 -8，公司声望 -2'};
  }
  // 商业项目月结的唯一出口：浏览器月结与长期经营诊断必须共用它，不能再各写一份推进逻辑。
  function settleCommercialProject(state){
    var p=state&&state.current;
    if(!p)return {notices:[],result:null};
    var notices=[],incident=settleCommercialIncident(state,p),efficiency=window.CompanyGame&&CompanyGame.officeEfficiency?CompanyGame.officeEfficiency(state):1,step=commercialProjectStep(state,p,efficiency);
    if(incident){step=Math.floor(step*incident.stepFactor);p.monthsLeft=Math.max(0,p.monthsLeft+incident.monthsDelta);notices.push(incident.text)}
    if(step&&p.supportBoost){p.supportBoost=0;notices.push('商业项目外援协作已完成，本期进度增加 '+step+' 点（含团队推进）')}
    p.progress=Math.min(100,p.progress+step);p.monthsLeft=Math.max(0,p.monthsLeft-1);
    if(!step)notices.push('商业项目缺少可用团队，本月进度暂停，交付期限仍在倒计时');
    var result=null,date=state.year+'年'+state.month+'月';
    if(p.progress>=100){
      Cash.change(state,p.reward,'项目回款');
      state.rep=Math.min(100,(state.rep||0)+4);
      var relationsBefore=((state.market||{}).relations)||0;
      state.market.relations=Math.min(100,relationsBefore+2);
      result={ok:true,name:p.name,reward:p.reward,relationsGain:state.market.relations-relationsBefore,progress:p.progress,need:p.need,ability:state.ability,efficiency:efficiency};
      state.history.unshift({name:p.name,date:date,reward:p.reward,client:p.client||'',monthsIndex:state.months,relationsGain:result.relationsGain,ok:true,need:p.need,ability:state.ability,progress:p.progress,efficiency:efficiency});
      state.current=null;
      notices.push('项目交付完成，回款 ¥'+p.reward.toLocaleString()+'，客户关系 +'+result.relationsGain);
    }else if(!p.monthsLeft){
      var overdue=commercialOverduePenalty(state,p);
      Cash.change(state,-overdue.penalty,'项目违约金');
      var relations=((state.market||{}).relations)||0;
      state.market.relations=Math.max(0,relations+overdue.relations);
      state.rep=Math.max(0,(state.rep||0)+overdue.rep);
      result={ok:false,name:p.name,reward:0,penalty:overdue.penalty,relationsGain:state.market.relations-relations,progress:p.progress,need:p.need,ability:state.ability,efficiency:efficiency};
      state.history.unshift({name:p.name,date:date,reward:0,ok:false,penalty:overdue.penalty,need:p.need,ability:state.ability,progress:p.progress,efficiency:efficiency});
      state.current=null;
      notices.push(overdue.text);
    }
    return {notices:notices,result:result};
  }
  function commercialProjectPreview(state,id){
    var p=commercialProjectOffers(state).find(function(x){return x.id===id}),message=!p?'该项目不在当前年代的需求范围':state.current?'需先完成当前项目':!state.staff?'先去人才中心招聘员工':state.ability<p.need?'团队平均能力 '+state.ability+' / '+p.need:state.cash<p.cost?'启动资金还差 ¥'+(p.cost-state.cash).toLocaleString():'',efficiency=window.CompanyGame&&CompanyGame.officeEfficiency?CompanyGame.officeEfficiency(state):1,forecast=p?commercialProjectForecast(state,p,efficiency):null;
    var forecastWarning=!message&&forecast&&!forecast.onTime?'按当前团队与办公效率预计完成 '+forecast.forecastPercent+'%，存在逾期风险；提升能力或安排外援后再承接更稳妥。':'';
    return {ok:!message,project:p,message:message||forecastWarning,warning:forecastWarning,efficiency:efficiency,forecast:forecast,forecastRisk:!!(forecast&&!forecast.onTime)};
  }
  var materials={
    chip:{name:'芯片组',unit:'片',suppliers:[{id:'chuangke',name:'创科科技',price:820,reliability:95,delivery:1},{id:'dongfang',name:'东方科技',price:850,reliability:98,delivery:1}]},
    display:{name:'显示模组',unit:'件',suppliers:[{id:'huaxing',name:'华星电子',price:620,reliability:98,delivery:1},{id:'lanhai',name:'蓝海电子',price:640,reliability:92,delivery:2}]},
    media:{name:'包装介质',unit:'套',suppliers:[{id:'changcheng',name:'长城机电',price:28,reliability:97,delivery:1},{id:'xinda',name:'信达实业',price:25,reliability:90,delivery:2}]}
  };
  var types={
    hardware:{name:'兼容机硬件',eras:[{from:1984,name:'兼容机硬件'},{from:1994,name:'多媒体电脑'},{from:2009,name:'智能终端'},{from:2015,name:'物联网设备'},{from:2023,name:'AI 智能终端'}],basePrice:3800,labor:120,bom:{chip:1,display:1}},
    software:{name:'办公软件',eras:[{from:1984,name:'办公软件'},{from:1994,name:'网络与办公软件'},{from:2009,name:'移动与企业软件'},{from:2015,name:'云服务软件'},{from:2023,name:'生成式 AI 应用'}],basePrice:1100,labor:18,bom:{media:1}},
    game:{name:'街机游戏',eras:[{from:1984,name:'街机游戏'},{from:1994,name:'光盘与街机游戏'},{from:2009,name:'网络与移动游戏'},{from:2015,name:'移动游戏'},{from:2023,name:'智能互动游戏'}],basePrice:1500,labor:40,bom:{media:1}}
  };
  var modes={steady:{name:'稳步开发',progress:25,quality:8,defects:1},rush:{name:'赶工推进',progress:36,quality:2,defects:4},polish:{name:'精细打磨',progress:18,quality:14,defects:-2}};
  var launchPlans={quiet:{name:'口碑试销',cost:0,awareness:0,fit:0,demand:100,desc:'不追加推广费用，依靠产品评分逐步打开市场。'},expo:{name:'行业发布',cost:30000,awareness:6,fit:4,demand:112,desc:'举办行业发布会，兼顾品牌曝光与目标客户反馈。'},channel:{name:'渠道首发',cost:60000,awareness:10,fit:8,demand:122,desc:'联合渠道集中铺货，获得更高首发需求与市场契合。'}};
  var proposalPlans={desk:{name:'案头判断',cost:0,sample:0,duration:0,desc:'立即整理公开线索，得到方向性判断。'},interview:{name:'用户访谈',cost:3000,sample:30,duration:1,desc:'访谈 30 位目标用户，下月形成更可靠的偏好报告。'}};
  var featurePlans={
    light:{name:'精简玩法',budget:0,months:0,tradeoff:'更容易上手，但复杂策略与内容规模有限。',desc:'集中打磨核心循环与操作反馈，减少外围系统。',effects:{experience:4,completeness:5,defects:-3},fit:{business:-4,consumer:6,professional:-2}},
    supply:{name:'系统深度',budget:12000,months:1,tradeoff:'策略层次更丰富，但学习门槛与平衡难度提高。',desc:'增加规则组合、关卡变化与长期成长系统。',effects:{tech:4,creative:7,experience:-2,completeness:2,defects:2},fit:{business:-4,consumer:5,professional:8}},
    story:{name:'角色剧情',budget:18000,months:1,tradeoff:'人物更鲜活，内容与测试负担增加。',desc:'制作角色互动与叙事内容，增强情感体验。',effects:{creative:9,experience:6,completeness:-2,defects:3},fit:{business:-4,consumer:8,professional:1}}
  };
  var featurePlansByType={
    hardware:{
      light:{name:'标准配置',budget:0,months:0,tradeoff:'成熟方案更易交付，但性能上限和差异化有限。',desc:'优先采用成熟部件与标准接口，收敛首代规格。',effects:{tech:-2,experience:2,completeness:6,defects:-2},fit:{business:4,consumer:6,professional:-4}},
      supply:{name:'稳定性强化',budget:12000,months:1,tradeoff:'减少故障并提高交付完整性，但需要追加验证时间。',desc:'加强散热、电源与部件兼容验证，提升长期运行稳定性。',effects:{tech:7,completeness:6,defects:-4},fit:{business:8,consumer:2,professional:5}},
      story:{name:'性能扩展',budget:18000,months:1,tradeoff:'技术上限更高，但集成复杂度、缺陷和使用门槛增加。',desc:'扩展处理性能与接口能力，服务高负载专业场景。',effects:{tech:10,creative:2,experience:-2,completeness:-2,defects:3},fit:{business:2,consumer:-2,professional:8}}
    },
    software:{
      light:{name:'核心功能优先',budget:0,months:0,tradeoff:'交付清晰易用，但复杂业务覆盖有限。',desc:'集中完善高频任务与基础交互，精简边缘功能。',effects:{experience:5,completeness:4,defects:-3},fit:{business:2,consumer:6,professional:-2}},
      supply:{name:'流程自动化',budget:12000,months:1,tradeoff:'提高重复任务效率，但配置复杂度和测试负担增加。',desc:'增加批量处理与任务编排，减少业务中的重复操作。',effects:{tech:5,experience:7,completeness:2,defects:2},fit:{business:8,consumer:-3,professional:5}},
      story:{name:'兼容与扩展',budget:18000,months:1,tradeoff:'可覆盖更多环境与业务，但适配范围扩大拖累交付。',desc:'扩展文件格式、接口与已有系统的互操作能力。',effects:{tech:8,experience:3,completeness:-2,defects:2},fit:{business:5,consumer:-2,professional:8}}
    },
    game:featurePlans
  };
  function decisionFor(project){
    if(!project)return null;
    if(project.milestone==='marketShift')return marketShiftPlans[project.type]||null;
    if(project.milestone==='technicalIncident'||project.milestone==='testing')return lateResearchPlans[project.milestone][project.type]||null;
    if(project.milestone!=='prototype')return decisions[project.milestone]||null;
    var options=featurePlansByType[project.type];
    return options?{title:'产品功能取舍',category:{hardware:'硬件产品',software:'软件产品',game:'游戏产品'}[project.type],options:options}:null;
  }
  var prototypePlans={continue:{name:'继续研发',cost:0,desc:'保留当前方案，进入功能范围取舍后继续完整开发。',effects:{}},accelerate:{name:'加速转测',cost:30000,desc:'投入额外资源，把成熟原型快速推进到测试准备阶段。',effects:{progress:15,completeness:6,defects:2,marketFit:3}},stop:{name:'终止项目',cost:0,desc:'立即释放研发席位；既有投入无法收回，并影响团队士气。',effects:{}}};
  var routes={balanced:'均衡路线',performance:'性能领先',value:'高性价比'},audiences={business:'企业客户',consumer:'大众用户',professional:'专业用户'},platforms={desktop:'桌面平台',terminal:'专用终端',arcade:'街机平台',web:'互联网平台',mobile:'移动平台',cloud:'云服务平台'},platformYears={desktop:1984,terminal:1984,arcade:1984,web:1994,mobile:2009,cloud:2015};
  var routeEffects={balanced:{cost:0,tech:0,creative:2,experience:2,completeness:2,defects:0,price:1,demand:1},performance:{cost:12000,tech:8,creative:1,experience:-2,completeness:0,defects:2,price:1.2,demand:.92},value:{cost:8000,tech:-2,creative:2,experience:5,completeness:1,defects:1,price:.85,demand:1.12}};
  var audienceFit={hardware:{business:3,consumer:8,professional:6},software:{business:10,consumer:-4,professional:5},game:{business:-10,consumer:10,professional:-2}};
  var platformFit={hardware:{desktop:8,terminal:5,arcade:-8,web:-6,mobile:5,cloud:-4},software:{desktop:8,terminal:3,arcade:-8,web:8,mobile:9,cloud:10},game:{desktop:5,terminal:-4,arcade:12,web:6,mobile:10,cloud:2}};
  var themes={hardware:{office:'办公终端',creative:'创作工作站',education:'教学设备'},software:{documents:'文档处理',finance:'财务管理',design:'图形设计'},game:{strategy:'经营策略',action:'动作冒险',puzzle:'益智休闲'}};
  var themeFit={hardware:{office:{business:0,consumer:0,professional:0},creative:{business:-3,consumer:1,professional:7},education:{business:3,consumer:4,professional:-3}},software:{documents:{business:0,consumer:0,professional:0},finance:{business:6,consumer:-3,professional:2},design:{business:-2,consumer:1,professional:7}},game:{strategy:{business:0,consumer:0,professional:0},action:{business:-6,consumer:7,professional:1},puzzle:{business:-4,consumer:8,professional:-2}}};
  var futureNameTerms=[{from:1994,pattern:/互联网|网站|门户|路由|网络/},{from:2007,pattern:/智能手机|iPhone/i},{from:2009,pattern:/3G|移动(?:应用|办公|终端|游戏)/},{from:2013,pattern:/4G/i},{from:2015,pattern:/云服务|云计算|物联网|大数据/},{from:2019,pattern:/5G/i},{from:2022,pattern:/生成式|大模型|人工智能|AIGC|ChatGPT|\bAI\b/i},{from:2024,pattern:/Wi-?Fi\s*7|AI\s*PC|空间计算/i},{from:2025,pattern:/智能体|Agent/i}];
  function researchStage(year){var y=Number(year)||1984;return window.HistoryGame&&y<=2026?HistoryGame.currentTechnology(y).year:y}
  function typeName(type,year){var t=types[type];if(!t)return '';return t.eras.reduce(function(name,era){return Number(year)>=era.from?era.name:name},t.name)}
  function availableTypes(state){return Object.keys(types).map(function(id){return {id:id,name:typeName(id,state.year)}})}
  function availablePlatforms(state){return Object.keys(platforms).filter(function(id){return state.year>=platformYears[id]}).map(function(id){return {id:id,name:platforms[id],from:platformYears[id]}})}
  function nameAvailability(name,year){var blocked=futureNameTerms.find(function(rule){return year<rule.from&&rule.pattern.test(name)});return blocked?{ok:false,message:'该产品名称所代表的技术需到 '+blocked.from+' 年后才可立项'}:{ok:true,message:''}}
  // 年代指数：自研链路的所有名义值（立项费、研发月费、产线投资、物料价、产品定价）统一挂到它上面。
  // 1984 = 1、2026 ≈ 5.97，与商业项目报价同一口径。挂同一条指数后，自研的毛利率与回报周期
  // 跨年代恒定，不再是"1984 年研发贵到离谱、2026 年又接近免费"。
  function eraIndex(year){return window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(year):1}
  function eraAmount(value,year){return Math.max(10,Math.round(Number(value)*eraIndex(year)/10)*10)}
  function conceptPreview(type,options,year){var choice=options||{},route=routes[choice.route]?choice.route:'balanced',audience=audiences[choice.audience]?choice.audience:'business',requested=platforms[choice.platform]?choice.platform:'desktop',currentYear=Number(year)||1984,platform=currentYear>=platformYears[requested]?requested:'desktop',effect=routeEffects[route],t=types[type],theme=themes[type]&&themes[type][choice.theme]?choice.theme:Object.keys(themes[type]||{})[0];if(!t)return null;var synergy=route==='performance'&&audience==='professional'||route==='value'&&audience==='consumer'?6:route==='balanced'?3:0,score=Math.max(30,Math.min(95,58+audienceFit[type][audience]+platformFit[type][platform]+themeFit[type][theme][audience]+synergy)),grade=score>=85?'S':score>=75?'A':score>=62?'B':'C',labels={S:'黄金组合',A:'强势组合',B:'稳健组合',C:'小众组合'};return {type:type,typeName:typeName(type,currentYear),theme:theme,themeName:themes[type][theme],route:route,audience:audience,platform:platform,cost:eraAmount(30000+effect.cost,currentYear),score:score,grade:grade,label:labels[grade],description:score>=75?themes[type][theme]+'面向'+audiences[audience]+'、'+platforms[platform]+'定位清晰，适合采用'+routes[route]+'。':'目标用户与平台适配偏弱，需要依靠研发决策和推广补足。',marketFit:Math.min(120,score+25),price:Math.round(t.basePrice*effect.price*eraIndex(currentYear)/10)*10,priceMultiplier:effect.price,demandMultiplier:Math.round(effect.demand*(.7+score/250)*100)/100,effects:{tech:effect.tech,creative:effect.creative,experience:effect.experience,completeness:effect.completeness,defects:effect.defects}}}
  var marketShiftPlans={
    hardware:{title:'市场需求发生变化',signals:{business:'企业客户更关注部署成本与长期运行稳定性。',consumer:'大众用户偏好省电、易用的标准配置。',professional:'专业用户更看重性能余量，不愿为精简规格牺牲能力。'},options:{
      portable:{name:'低功耗与易部署',cost:10000,direction:'低功耗易部署',desc:'重做功耗与兼容验证；降低缺陷，但专业用户可能不接受性能取舍。',effects:{progress:-12,defects:-2},fit:{business:8,consumer:6,professional:-3}},
      hold:{name:'保留现有规格',cost:0,desc:'保持已有定位与研发进度，等待发布后验证需求。',effects:{}},
      trim:{name:'精简首发规格',cost:0,direction:'标准规格优先',desc:'减少部件组合，加快交付；专业场景覆盖随之减少。',effects:{progress:8,defects:-2},fit:{business:-2,consumer:2,professional:-5}}
    }},
    software:{title:'市场需求发生变化',signals:{business:'企业客户希望减少高频工作中的重复操作。',consumer:'大众用户偏好清晰、上手快的操作流程。',professional:'专业用户仍需要完整功能与灵活配置。'},options:{
      portable:{name:'优化高频工作流',cost:10000,direction:'高频工作流优先',desc:'重构常用操作，提升目标用户契合；改动会新增适配缺陷。',effects:{progress:-12,defects:1},fit:{business:8,consumer:6,professional:1}},
      hold:{name:'保留现有流程',cost:0,desc:'不改动已有业务方案，继续按当前定位研发。',effects:{}},
      trim:{name:'缩减边缘功能',cost:0,direction:'核心功能优先',desc:'减少测试范围换取更快交付，但复杂业务支持变少。',effects:{progress:8,defects:-2},fit:{business:-2,consumer:2,professional:-4}}
    }},
    game:{title:'市场需求发生变化',signals:{business:'机构客户关注固定场景适配，短局化未必增加价值。',consumer:'大众玩家希望单局更短、操作更容易上手。',professional:'核心玩家偏好系统深度与可反复钻研的内容。'},options:{
      portable:{name:'短局与快速上手',cost:10000,direction:'短局易上手',desc:'重做节奏和引导，吸引大众玩家；增加测试负担，核心玩家可能流失。',effects:{progress:-10,defects:2},fit:{business:0,consumer:8,professional:-4}},
      hold:{name:'保留核心玩法',cost:0,desc:'保留原有玩法深度和制作进度，不追逐当前偏好。',effects:{}},
      trim:{name:'收敛首发内容',cost:0,direction:'核心内容首发',desc:'削减关卡和外围系统，尽快交付；内容规模下降会影响用户契合。',effects:{progress:8,defects:-2},fit:{business:0,consumer:-2,professional:-6}}
    }}
  };
  var lateResearchPlans={
    technicalIncident:{
      hardware:{title:'研发技术瓶颈',issue:'电源与部件兼容验证未通过，长期运行和量产稳定性存在风险。',options:{
        repair:{name:'电源与兼容专项攻关',cost:12000,desc:'重新验证关键部件组合，追加投入和进度换取技术提升与故障减少。',effects:{progress:-10,tech:8,completeness:4,defects:-5}},
        delay:{name:'延长稳定性验证',cost:6000,desc:'用更长的验证周期补齐长期运行测试，完整性提升更大。',effects:{progress:-16,tech:2,completeness:8,defects:-4}},
        accept:{name:'保留兼容风险转测',cost:0,desc:'继续推进测试，但未解决的兼容问题增加缺陷并降低用户契合。',effects:{progress:6,completeness:-3,defects:4,marketFit:-5}}
      }},
      software:{title:'研发技术瓶颈',issue:'核心模块出现性能瓶颈，复杂业务与不同运行环境下表现不一致。',options:{
        repair:{name:'核心模块重构',cost:12000,desc:'重构瓶颈模块，牺牲进度集中修复缺陷并提升技术基础。',effects:{progress:-8,tech:7,completeness:3,defects:-4}},
        delay:{name:'扩大环境回归验证',cost:6000,desc:'增加不同环境与工作流的回归验证，用时间改善体验和完整性。',effects:{progress:-14,tech:2,experience:5,completeness:6,defects:-3}},
        accept:{name:'记录限制继续转测',cost:0,desc:'把已知限制带入后续测试，保留进度但承担缺陷与契合损失。',effects:{progress:6,completeness:-2,defects:3,marketFit:-4}}
      }},
      game:{title:'研发技术瓶颈',issue:'渲染与输入响应不稳定，长局运行可能出现卡顿和操作失灵。',options:{
        repair:{name:'性能与输入专项修复',cost:12000,desc:'集中处理帧率与输入问题，追加投入改善技术、手感和稳定性。',effects:{progress:-10,tech:6,experience:4,completeness:2,defects:-5}},
        delay:{name:'追加长局试玩验证',cost:6000,desc:'扩大长局试玩，花更多时间验证操作体验与流程完整性。',effects:{progress:-14,experience:7,completeness:5,defects:-3}},
        accept:{name:'保留已知问题转测',cost:0,desc:'快速进入测试，但卡顿和操作问题会损害体验与玩家契合。',effects:{progress:8,experience:-3,completeness:-2,defects:4,marketFit:-6}}
      }}
    },
    testing:{
      hardware:{title:'测试验收',options:{
        fix:{name:'兼容性与可靠性验收',desc:'将最后验收资源集中于部件兼容与运行可靠性，优先降低故障。',effects:{tech:1,completeness:6,defects:-7}},
        polish:{name:'安装与维护体验验收',desc:'重点完善安装步骤、维护提示和操作体验，兼顾少量缺陷修复。',effects:{experience:6,completeness:3,defects:-3}},
        launch:{name:'按规格完成验收',desc:'重点校对技术规格与交付清单，保留已有缺陷进入发布评审。',effects:{tech:3,completeness:2}}
      }},
      software:{title:'测试验收',options:{
        fix:{name:'数据与功能回归验收',desc:'集中检查数据处理与功能回归，减少遗留缺陷并补齐交付。',effects:{completeness:5,defects:-6}},
        polish:{name:'工作流与易用性验收',desc:'以高频任务完成体验为重点，优化工作流并修复部分问题。',effects:{experience:8,completeness:2,defects:-3}},
        launch:{name:'按需求清单验收',desc:'重点核对技术实现和需求清单，已有缺陷留待发布前追加测试。',effects:{tech:2,completeness:3}}
      }},
      game:{title:'测试验收',options:{
        fix:{name:'存档与流程完整性验收',desc:'重点检查存档和关卡流程，优先保障内容可完整体验。',effects:{completeness:6,defects:-5}},
        polish:{name:'节奏与操作手感验收',desc:'集中打磨节奏、反馈和操作手感，缺陷修复范围较小。',effects:{creative:4,experience:8,defects:-2}},
        launch:{name:'按首发范围验收',desc:'校对核心内容表达与首发清单，保留现有缺陷进入发布评审。',effects:{creative:2,completeness:3}}
      }}
    }
  };
  var decisions={
    prototype:{title:'产品功能取舍',options:featurePlans},
    marketShift:marketShiftPlans.hardware,
    technicalIncident:lateResearchPlans.technicalIncident.hardware,
    testing:lateResearchPlans.testing.hardware
  };
  var focusPlans={pricing:{name:'统一调价 +10%',desc:'按现价×110%取整到十元，受普通售价上限限制；高价保持不变，已签订单不变。',effect:'在售产品售价最高上调 10%，市场需求随价格变化'},discount:{name:'让利拓客 · 降价约 5%',desc:'在售产品按现价约95%取整，不能低于售价下限；需求可能增加，但单件毛利下降，已签订单不变。',effect:'在售产品降价约 5%，以毛利换取需求'},supply:{name:'供应锁价 3 个月',desc:'只锁定当前采购通胀系数3个月，供应商政策、许可和团队折扣仍会影响最终报价。',effect:'采购通胀系数锁定 3 个月'},morale:{name:'生活补贴 · 士气 +6',desc:'按当年工资水平向全体员工发放补贴；每人士气最多提升6点，上限100。全员无提升时不执行。',effect:'全体员工士气 +6'},outreach:{name:'客户走访 · 维护关系',desc:'按当年工资水平支付走访费用，提升客户关系与满意度；不保证立即产生订单。',effect:'客户关系 +4，满意度 +2'},expansion:{name:'开拓市场 · 新客触达',desc:'投入新客户渠道，未来3次月结的直营与新增订单需求提高15%；实际成交仍受库存限制。',effect:'未来3个月直营与新增订单需求 +15%'},sales:{name:'销售攻坚 · 员工增销',desc:'安排销售部员工集中跟进门店与客户订单，按团队工资支付一次激励；能力和士气决定本月增幅。',effect:'本月直营与新增订单需求随销售团队提升'},research:{name:'研发质控 · 攻克缺陷',desc:'追加当前研发月投入的25%，提升技术并减少缺陷；仅对有团队、正常推进的自研项目有效。',effect:'项目技术 +3，缺陷 -2'}};
  var supplierPlans={increase:{name:'增加采购份额',share:70,cost:5000,priceFactor:.97,reliability:-2,note:'用三个月采购承诺换取 3% 报价优惠，但集中度风险上升。'},hold:{name:'采用标准合作',share:50,cost:0,priceFactor:1,reliability:0,note:'恢复标准价格比例和可靠性，替换原策略的额外折扣或交付加成。'},diversify:{name:'降低份额并引入备选',share:30,cost:8000,priceFactor:1,reliability:5,note:'支付供应切换成本，提高交付韧性并降低集中度。'}};
  function ensure(state){if(!state.operations)state.operations={inventory:{chip:0,display:0,media:0},orders:[],receipts:[],supplierStats:{},orderSeq:0,project:null,products:[],batch:null,capacity:300,lines:1,pendingLine:null,qualityIncident:null,productionHistory:[],batchSeq:0,mode:'steady',history:[]};var o=state.operations;if(!o.inventory)o.inventory={chip:0,display:0,media:0};if(!Array.isArray(o.orders))o.orders=[];if(!Array.isArray(o.receipts))o.receipts=[];if(!o.supplierStats)o.supplierStats={};if(!o.supplierPolicies)o.supplierPolicies={};if(!Array.isArray(o.supplierPolicyHistory))o.supplierPolicyHistory=[];if(!Array.isArray(o.supplierPerformanceHistory))o.supplierPerformanceHistory=[];if(!Array.isArray(o.inventoryAuditHistory))o.inventoryAuditHistory=[];if(!Number.isFinite(o.lastInventoryAuditMonth))o.lastInventoryAuditMonth=-1;if(!Number.isFinite(o.orderSeq))o.orderSeq=0;if(!Number.isFinite(o.supplyLockMonths))o.supplyLockMonths=0;if(!Number.isFinite(o.supplyLockMultiplier))o.supplyLockMultiplier=1;if(typeof o.lastFocusPeriod!=='string')o.lastFocusPeriod='';o.orders.forEach(function(x){if(!x.status){var s=supplier(x.materialId,x.supplierId);x.status='in_transit';x.total=x.price*x.qty;x.paid=x.total;x.balance=0;x.reliability=s?s.reliability:100;x.riskRoll=0;x.resolvedRisk=true;x.hadException=false}});if(!Array.isArray(o.products))o.products=[];if(!Array.isArray(o.history))o.history=[];if(!Array.isArray(o.productionHistory))o.productionHistory=[];if(!Number.isFinite(o.batchSeq))o.batchSeq=0;if(!modes[o.mode])o.mode='steady';if(!Number.isFinite(o.capacity))o.capacity=300;if(!Number.isFinite(o.lines))o.lines=Math.max(1,Math.round(o.capacity/300));if(o.batch&&!o.batch.id){o.batch.id='B-LEGACY';o.batch.qualityRoll=100;o.batch.defectRate=0}if(o.project){var p=o.project;if(!Array.isArray(p.milestones))p.milestones=[];if(!Number.isFinite(p.marketFit))p.marketFit=100;if(!Number.isFinite(p.extraTests))p.extraTests=0;if(!routes[p.route])p.route='balanced';if(!audiences[p.audience])p.audience='business';if(!platforms[p.platform])p.platform='desktop';if(typeof p.marketShiftSeen!=='boolean')p.marketShiftSeen=p.milestones.indexOf('marketShift')>=0;if(typeof p.technicalIncidentSeen!=='boolean')p.technicalIncidentSeen=p.milestones.indexOf('technicalIncident')>=0;if(typeof p.marketDirection!=='string')p.marketDirection=routes[p.route]+' × '+audiences[p.audience];if(!Number.isFinite(p.scopeBudget))p.scopeBudget=0;if(!Number.isFinite(p.scopeBudgetPaid))p.scopeBudgetPaid=0;if(!Number.isFinite(p.scopeBudgetRemaining))p.scopeBudgetRemaining=0;if(!Number.isFinite(p.scopeInstallmentsLeft))p.scopeInstallmentsLeft=0;if(!Number.isFinite(p.scopeDelayMonths))p.scopeDelayMonths=0}o.products.forEach(function(p){if(!Number.isFinite(p.invested))p.invested=30000;if(!Number.isFinite(p.defects))p.defects=0;if(!Number.isFinite(p.marketFit))p.marketFit=100;if(!Number.isFinite(p.sold))p.sold=0;if(!Number.isFinite(p.revenue))p.revenue=0;if(!p.review)p.review={total:Math.max(4,Math.min(40,Math.round((p.score||0)/2.5)))}});if(!o.proposalResearch)o.proposalResearch={active:null,results:[]};if(!Array.isArray(o.proposalResearch.results))o.proposalResearch.results=[];return state}
  function proposalResult(state,audience,method){var plan=proposalPlans[method],source=String(state.company||'启示公司')+'-'+audience+'-'+method+'-'+state.year+'-'+state.month,seed=source.split('').reduce(function(n,c){return (n*31+c.charCodeAt(0))%9973},17),preferences={business:['协同效率','采购透明','稳定交付'],consumer:['上手简单','价格友好','趣味反馈'],professional:['性能上限','开放扩展','数据精度']},concerns={business:['部署成本偏高','培训时间过长','售后响应不足'],consumer:['功能入口偏多','价格超出预期','学习成本较高'],professional:['高级功能不足','扩展接口有限','性能波动明显']};return {key:audience+'-'+method,audience:audience,audienceName:audiences[audience],method:method,methodName:plan.name,cost:plan.cost,sample:plan.sample,seed:seed,preference:preferences[audience][seed%3],concern:concerns[audience][Math.floor(seed/3)%3],confidence:method==='interview'?72+seed%17:48+seed%13,started:state.year+'年'+state.month+'月',completed:plan.duration?'':state.year+'年'+state.month+'月'}}
  function proposalResearchPreview(state,audience,method){ensure(state);var o=state.operations,research=o.proposalResearch,plan=proposalPlans[method],message=!audiences[audience]?'目标用户不存在':!plan?'调研方式不存在':o.project?'已有自研项目正在进行':research.active?'已有一项用户调研正在进行':research.results.some(function(x){return x.key===audience+'-'+method&&researchStage(parseInt(x.started,10))===researchStage(state.year)})?'本科技阶段该目标用户的'+plan.name+'已经完成':state.cash<plan.cost?'现金不足，无法启动调研':'';var nextMonth=state.month===12?1:state.month+1,nextYear=state.month===12?state.year+1:state.year;return plan?{ok:!message,message:message,audience:audience,audienceName:audiences[audience],method:method,plan:plan,beforeCash:state.cash,afterCash:state.cash-plan.cost,delivery:plan.duration?nextYear+'年'+nextMonth+'月':'立即生成'}:{ok:false,message:message}}
  function startProposalResearch(state,audience,method){var q=proposalResearchPreview(state,audience,method);if(!q.ok)return q;var o=state.operations,research=o.proposalResearch,result=proposalResult(state,audience,method);Cash.change(state, (q.afterCash)-state.cash, "研发调研");if(q.plan.duration)research.active={key:result.key,audience:audience,audienceName:q.audienceName,method:method,methodName:q.plan.name,cost:q.plan.cost,sample:q.plan.sample,monthsLeft:q.plan.duration,started:result.started,result:result};else research.results.unshift(result);o.history.unshift({date:state.year+'年'+state.month+'月',text:q.audienceName+'·'+q.plan.name+(q.plan.duration?'已启动':'已完成')});return {ok:true,message:q.plan.duration?'用户访谈已启动，下月形成调研报告':'案头判断已完成，可查看方向线索',preview:q,result:q.plan.duration?null:result}}
  function settleProposalResearch(state){ensure(state);var research=state.operations.proposalResearch,active=research.active;if(!active)return '';active.monthsLeft--;if(active.monthsLeft>0)return '';active.result.completed=state.year+'年'+state.month+'月';research.results.unshift(active.result);research.active=null;state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:active.audienceName+'·'+active.methodName+'报告已完成'});return active.audienceName+'用户访谈完成，可在自研产品立项台查看报告'}
  function supplier(materialId,supplierId){var m=materials[materialId];return m&&m.suppliers.find(function(x){return x.id===supplierId})}
  function supplierEntry(supplierId){var found=null;Object.keys(materials).some(function(materialId){var s=supplier(materialId,supplierId);if(s){found={materialId:materialId,material:materials[materialId],supplier:s};return true}return false});return found}
  function activeSupplierPolicy(state,supplierId){var p=state.operations&&state.operations.supplierPolicies&&state.operations.supplierPolicies[supplierId];return p&&p.expiresMonth>state.months?p:null}
  function supplierPerformance(state,supplierId){
    var entry=supplierEntry(supplierId);if(!entry)return null;
    var o=ensure(state).operations,s=entry.supplier,belongs=function(x){return x.supplierId?x.supplierId===s.id:x.supplier===s.name},validQty=function(x){return Number.isFinite(x.qty)&&x.qty>0},receipts=o.receipts.filter(function(x){return belongs(x)&&validQty(x)}),pending=o.orders.filter(function(x){return x.status!=='delivered'&&validQty(x)}),ownedPending=pending.filter(belongs),samples=receipts.filter(function(x){return typeof x.hadException==='boolean'}),sampleSize=samples.length,exceptions=samples.filter(function(x){return x.hadException}).length,cleanDeliveryRate=sampleSize?Math.round((sampleSize-exceptions)/sampleSize*100):null,exceptionRate=sampleSize?Math.round(exceptions/sampleSize*1000)/10:null,priced=receipts.filter(function(x){return Number.isFinite(x.total)&&x.total>=0}),avgPrice=priced.length?Math.round(priced.reduce(function(sum,x){return sum+x.total},0)/priced.reduce(function(sum,x){return sum+x.qty},0)):null;
    var purchases=o.receipts.filter(validQty).concat(pending),materialPurchases=purchases.filter(function(x){return x.materialId?x.materialId===entry.materialId:entry.material.suppliers.some(function(v){return x.supplierId?x.supplierId===v.id:x.supplier===v.name})}),totalQty=materialPurchases.reduce(function(sum,x){return sum+x.qty},0),ownQty=materialPurchases.filter(belongs).reduce(function(sum,x){return sum+x.qty},0),share=totalQty?Math.round(ownQty/totalQty*100):null,policy=activeSupplierPolicy(state,s.id),history=o.supplierPerformanceHistory.filter(function(x){return x.supplierId===s.id}).slice(-3),trend=history.map(function(x){return x.sampleSize>0&&Number.isFinite(x.cleanDeliveryRate)?x.cleanDeliveryRate:null});
    while(trend.length<3)trend.unshift(null);
    var pendingExceptions=ownedPending.filter(function(x){return x.status==='exception'||x.hadException}).length,backup=entry.material.suppliers.filter(function(x){return x.id!==s.id}).sort(function(a,b){return b.reliability-a.reliability})[0];
    return {id:s.id,name:s.name,materialId:entry.materialId,materialName:entry.material.name,orders:receipts.length+ownedPending.length,completed:receipts.length,sampleSize:sampleSize,cleanDeliveryRate:cleanDeliveryRate,exceptionRate:exceptionRate,pendingExceptions:pendingExceptions,avgPrice:avgPrice,basePrice:s.price,priceDeviation:avgPrice===null?null:Math.round((avgPrice/s.price-1)*1000)/10,reliability:s.reliability,share:share,targetShare:policy?policy.share:null,status:pendingExceptions?'存在未完结异常':!sampleSize?'待履约验证':cleanDeliveryRate>=97?'重点合作':cleanDeliveryRate>=92?'正常合作':'观察名单',trend:trend,policy:policy,backup:backup&&backup.name}
  }
  function supplierDirectory(state){var rows=[];Object.keys(materials).forEach(function(materialId){materials[materialId].suppliers.forEach(function(s){rows.push(supplierPerformance(state,s.id))})});return rows}
  function supplierPolicyPreview(state,supplierId,planId){var performance=supplierPerformance(state,supplierId),plan=Object.prototype.hasOwnProperty.call(supplierPlans,planId)?supplierPlans[planId]:null,current=performance&&activeSupplierPolicy(state,supplierId),message=!performance?'供应商不存在':!plan?'采购策略不存在':current&&current.updatedMonth===state.months?'本月已经调整过该供应商策略':state.cash<plan.cost?'现金不足，无法执行供应策略':'';if(!performance||!plan)return {ok:false,message:message};var nextQuote=quote(state,performance.materialId,supplierId,plan),reliability=nextQuote.reliability,quotePrice=nextQuote.price;return {ok:!message,message:message,supplier:performance,planId:planId,plan:plan,beforeCash:state.cash,afterCash:state.cash-plan.cost,currentShare:performance.targetShare,nextShare:plan.share,currentPrice:quote(state,performance.materialId,supplierId).price,quotePrice:quotePrice,deliveryRisk:reliability>=97?'低':reliability>=92?'中':'高',exceptionRisk:performance.exceptionRate===null?'暂无样本':performance.exceptionRate<=2?'低':performance.exceptionRate<=5?'中':'高',reliability:reliability,expiresMonth:state.months+3}}
  function applySupplierPolicy(state,supplierId,planId){var q=supplierPolicyPreview(state,supplierId,planId);if(!q.ok)return q;var o=state.operations;Cash.change(state, (q.afterCash)-state.cash, "供应商管理");o.supplierPolicies[supplierId]={id:planId,name:q.plan.name,share:q.plan.share,priceFactor:q.plan.priceFactor,reliability:q.plan.reliability,updatedMonth:state.months,expiresMonth:q.expiresMonth};o.supplierPolicyHistory.unshift({date:state.year+'年'+state.month+'月',supplierId:supplierId,supplier:q.supplier.name,plan:q.plan.name,share:q.plan.share,cost:q.plan.cost});o.history.unshift({date:state.year+'年'+state.month+'月',text:q.supplier.name+'采购策略调整为“'+q.plan.name+'”'});return {ok:true,message:'供应策略已生效，未来 3 个月影响报价与交付风险',preview:q}}
  function recordSupplierPerformance(state){var o=ensure(state).operations;Object.keys(materials).forEach(function(materialId){materials[materialId].suppliers.forEach(function(s){var p=supplierPerformance(state,s.id),row={month:state.months,supplierId:s.id,cleanDeliveryRate:p.cleanDeliveryRate,sampleSize:p.sampleSize,exceptionRate:p.exceptionRate,avgPrice:p.avgPrice},index=o.supplierPerformanceHistory.findIndex(function(x){return x.month===state.months&&x.supplierId===s.id});if(index>=0)o.supplierPerformanceHistory[index]=row;else o.supplierPerformanceHistory.push(row)})});if(o.supplierPerformanceHistory.length>72)o.supplierPerformanceHistory=o.supplierPerformanceHistory.slice(-72)}
  // 供应保护是**双通道设计**，不是重复状态（P2-2 复核结论，勿合并）：
  // ① progression.economy.supplyLockMonths——宏观策略/历史事件的 CPI 豁免（系数恒为 1）；
  // ② operations.supplyLockMonths + supplyLockMultiplier——月度重点"供应锁价"（可带 <1 的优惠系数，与事件叠加时取更优）。
  // effectiveSupplyMultiplier 的 Math.min 是两通道取优的正确语义；分层断言见 progression-test.js 叠加用例。
  function effectiveSupplyMultiplier(state){var o=state.operations||{},e=state.progression&&state.progression.economy,current=window.ProgressionGame?ProgressionGame.purchaseMultiplier(state):1;if(!(o.supplyLockMonths>0))return current;var locked=Number.isFinite(o.supplyLockMultiplier)?o.supplyLockMultiplier:1;return e&&e.supplyLockMonths>0?Math.min(locked,current):locked}
  function quote(state,materialId,supplierId,policyOverride){var s=supplier(materialId,supplierId);if(!s)return null;var policy=policyOverride===undefined?activeSupplierPolicy(state,supplierId):policyOverride,progression=effectiveSupplyMultiplier(state),integration=window.CompanyGame?1-CompanyGame.acquisitionBonus(state,'supply'):1,talentDiscount=window.TalentGame&&TalentGame.hasSpecialty(state,'供应链','成本控制')? .97:1,multiplier=progression*integration*(window.ReportGame?ReportGame.licenseMultiplier(state,'material'):1)*((state.market&&state.market.jointPurchaseMonths)>0?.95:1)*(policy?policy.priceFactor:1)*talentDiscount,reliability=Math.max(70,Math.min(100,s.reliability+(policy?policy.reliability:0)));return {price:Math.ceil(s.price*multiplier),basePrice:s.price,multiplier:multiplier,talentDiscount:talentDiscount,delivery:s.delivery,reliability:reliability,name:s.name,policy:policy}}
    // #8.2 玩家不可达声明（2026-09-22）：采购/生产界面已下线，purchasePreview/order/queueProduction 仅作
  // 模型层口径锚点保留（operations-test/browser-test/audit-regression 30+ 处断言依赖：预付款守恒、
  // 异常处置、审计口径）。玩家侧无任何 UI 入口调用；若未来彻底移除，需同步迁移上述测试口径。
function purchasePreview(state,materialId,supplierId,qty){
    ensure(state);var material=materials[materialId],s=supplier(materialId,supplierId),q=quote(state,materialId,supplierId),count=Number(qty);
    if(!material||!s||!q)return {ok:false,message:'供应商或物料不存在'};
    if(!Number.isInteger(count)||count<10||count>1000)return {ok:false,message:'采购数量必须为 10—1,000 之间的整数'};
    var total=q.price*count,deposit=Math.ceil(total*.4),message=state.cash<deposit?'现金不足，无法支付 40% 采购预付款':'';
    return {ok:!message,message:message,material:material,supplier:s,quote:q,qty:count,total:total,deposit:deposit,balance:total-deposit,beforeCash:state.cash,afterCash:state.cash-deposit,safetyCash:state.companyFinance&&state.companyFinance.safetyCash||0};
  }
  function order(state,materialId,supplierId,qty){var preview=purchasePreview(state,materialId,supplierId,qty);if(!preview.ok)return preview;var m=preview.material,s=preview.supplier,q=preview.quote,count=preview.qty,total=preview.total,deposit=preview.deposit,o=state.operations;Cash.change(state, -((deposit)), "物料采购");o.orderSeq++;o.orders.push({id:'PO-'+(state.months+1)+'-'+o.orderSeq,materialId:materialId,supplierId:supplierId,supplier:s.name,reliability:q.reliability,qty:count,price:q.price,basePrice:s.price,total:total,paid:deposit,balance:total-deposit,monthsLeft:s.delivery,originalMonths:s.delivery,status:'in_transit',riskRoll:Random?Random.seeded(state,'purchase|'+o.orderSeq):((state.months*17+o.orderSeq*29)%100),resolvedRisk:false,hadException:false});var stats=o.supplierStats[s.id]||(o.supplierStats[s.id]={orders:0,completed:0,onTime:0,exceptions:0});stats.orders++;o.history.unshift({date:state.year+'年'+state.month+'月',text:'向'+s.name+'采购'+m.name+' '+count+m.unit});return {ok:true,message:'采购订单已提交，已付 40%，预计 '+s.delivery+' 个月到货'}}
  function inventoryAuditItems(state){var o=ensure(state).operations,rows=Object.keys(materials).map(function(id){return {key:'m-'+id,type:'material',id:id,name:materials[id].name,unit:materials[id].unit,book:o.inventory[id]||0}});o.products.filter(function(p){return p.status!=='retired'}).forEach(function(p){rows.push({key:'p-'+p.id,type:'product',id:p.id,name:p.name,unit:'件',book:p.inventory||0})});return rows}
  function inventoryAuditPreview(state,counts){var o=ensure(state).operations,invalid='',rows=inventoryAuditItems(state).map(function(item,index){var suggested=Math.max(0,item.book+(item.book>0?(state.months+index)%4===0?-1:(state.months+index)%7===0?1:0:0)),raw=counts&&Object.prototype.hasOwnProperty.call(counts,item.key)?Number(counts[item.key]):suggested,valid=Number.isFinite(raw)&&raw>=0&&Math.floor(raw)===raw;if(!valid&&!invalid)invalid=item.name+'实盘数量必须是非负整数';return Object.assign({},item,{actual:valid?raw:0,valid:valid,delta:valid?raw-item.book:0})}),bookTotal=rows.reduce(function(sum,x){return sum+x.book},0),actualTotal=rows.reduce(function(sum,x){return sum+x.actual},0),difference=rows.reduce(function(sum,x){return sum+Math.abs(x.delta)},0),sellableBefore=rows.filter(function(x){return x.type==='product'}).reduce(function(sum,x){return sum+x.book},0),sellableAfter=rows.filter(function(x){return x.type==='product'}).reduce(function(sum,x){return sum+x.actual},0),orders=(((state.market||{}).orders)||[]).filter(function(x){return x.status==='open'||x.status==='overdue'}),demand=orders.reduce(function(sum,x){return sum+(x.qty||0)},0),coverage=function(stock){return demand?Math.min(100,Math.round(stock/demand*100)):100},blocked=o.lastInventoryAuditMonth===state.months?'本月库存盘点已经确认':'';return {ok:!invalid&&!blocked&&rows.length>0,message:invalid||blocked,number:'PD-'+state.year+String(state.month).padStart(2,'0'),warehouse:'总部库存中心',date:state.year+'年'+state.month+'月',auditor:String(state.company||'公司')+'·运营组',rows:rows,bookTotal:bookTotal,actualTotal:actualTotal,adjustment:actualTotal-bookTotal,difference:difference,accuracyBefore:bookTotal?Math.max(0,Math.round((1-difference/bookTotal)*1000)/10):100,accuracyAfter:100,sellableBefore:sellableBefore,sellableAfter:sellableAfter,coverageBefore:coverage(sellableBefore),coverageAfter:coverage(sellableAfter),cash:state.cash}}
  function confirmInventoryAudit(state,counts){var q=inventoryAuditPreview(state,counts);if(!q.ok)return q;var o=state.operations;q.rows.forEach(function(row){if(row.type==='material')o.inventory[row.id]=row.actual;else{var p=o.products.find(function(x){return x.id===row.id});if(p)p.inventory=row.actual}});o.lastInventoryAuditMonth=state.months;o.inventoryAuditHistory.unshift({id:q.number,date:q.date,warehouse:q.warehouse,auditor:q.auditor,adjustment:q.adjustment,difference:q.difference,accuracyBefore:q.accuracyBefore,accuracyAfter:100,cash:q.cash,rows:q.rows.map(function(x){return {key:x.key,name:x.name,unit:x.unit,book:x.book,actual:x.actual,delta:x.delta}})});o.history.unshift({date:q.date,text:'完成库存盘点 '+q.number+'，库存调整 '+(q.adjustment>0?'+':'')+q.adjustment+' 件'});return {ok:true,message:'库存盘点已确认，账面库存已按实盘结果修正',preview:q}}
  function productStartPreview(state,name,type,options,investment){ensure(state);var clean=String(name||'').trim(),t=types[type],platform=options&&options.platform||'desktop',archetype=window.HistoryGame&&options&&options.archetypeId?HistoryGame.product(options.archetypeId):null,available=platforms[platform]&&state.year>=platformYears[platform],themeOk=!options||!options.theme||!!(themes[type]&&themes[type][options.theme]),archetypeOk=!archetype||HistoryGame.isAvailable(archetype,state.year),nameCheck=nameAvailability(clean,state.year),preview=t&&available?conceptPreview(type,options,state.year):null,cost=Number.isFinite(investment)?Math.max(0,Math.round(investment)):preview?preview.cost:0;var _seq=resolveSequel(state,options),_p=_seq.parent,_inh=_seq.inh,_isSeq=_seq.isSeq,_isPort=_seq.isPort;cost=Math.round(cost*_seq.costFactor);
  // #P3 模拟技术授权：勾选 purchaseLicense 后立项费再 ×1.5，现金不足时按"现金不足"提示。
  var _purchaseLicense=!!(options&&options.purchaseLicense);if(_purchaseLicense)cost=Math.round(cost*LICENSE_COST_FACTOR);
  var safety=state.companyFinance&&state.companyFinance.safetyCash||0,teamCount=state.talent&&Array.isArray(state.talent.employees)?state.talent.employees.length:null,message=_p&&(_p.status==='retired'||((_p.score||0)<SEQUEL_MIN_SCORE&&(_p.sold||0)<SEQUEL_MIN_SOLD))?'所选产品未达续作门槛（评审≥'+SEQUEL_MIN_SCORE+' 或 累计销量≥'+SEQUEL_MIN_SOLD+'）':_p&&options&&options.kind==='port'&&platform===_p.platform?'移植需要选择与原产品不同的平台':_purchaseLicense&&(_p||(options&&options.kind==='sequel'||options.kind==='port'))?'购买授权不能与续作/移植同时使用':state.operations.project?'已有自研项目正在进行':state.operations.proposalResearch.active?'用户访谈尚未完成，请进入下个月查看结果后再立项':!t?'请选择产品类型':!themeOk?'该产品类别不支持所选核心题材':!platforms[platform]?'请选择目标平台':!available?platforms[platform]+'需到 '+platformYears[platform]+' 年后才可立项':!archetypeOk?'该时代产品当前尚未上市或已经退出主流市场':archetype&&(archetype.type!==type||archetype.platform!==platform)?'产品类别或平台与所选时代产品不一致':clean.length<2||clean.length>24?'产品名称需要 2—24 个字':!nameCheck.ok?nameCheck.message:teamCount===0?'当前没有可投入研发的员工':state.cash<cost?'现金不足，无法立项':'';return {ok:!message,message:message,name:clean,type:type,typeName:archetype?archetype.name:t&&typeName(type,state.year),archetype:archetype,preview:preview,cost:cost,monthlyCost:eraAmount(10000,state.year),afterCash:state.cash-cost,safetyCash:safety,belowSafety:state.cash-cost<safety,teamCount:teamCount,seq:_seq,inh:_inh,isSeq:_isSeq,isPort:_isPort,purchaseLicense:_purchaseLicense,licenseFee:_purchaseLicense?cost:0}}
  function researchFit(employee){return employee.dept==='研发部'?1:employee.dept==='管理部'?.9:employee.dept==='销售部'?.8:.75}
  function specialtyMatches(employee,project){if(!project||employee.dept!=='研发部')return false;switch(employee.talent){case 'DOS 系统适配':return project.platform==='desktop'&&project.type!=='game';case '中文办公软件':return project.platform==='desktop'&&project.type==='software';case '网络协议':return project.platform==='web'||['router','modem','adsl','server'].includes(project.archetypeId);case 'Web 应用开发':return project.platform==='web'&&project.type==='software';case '云服务架构':return project.platform==='cloud'&&project.type==='software';case '移动交互':return project.platform==='mobile'&&project.type!=='hardware';case '模型研发':return ['aichip','codeai','genai','aipc','agentos','robotkit'].includes(project.archetypeId);case '生成式 AI 应用':return ['codeai','genai','agentos'].includes(project.archetypeId);default:return false}}
  function defaultProjectTeam(state,project){var employees=((state.talent||{}).employees)||[],ranked=employees.slice().sort(function(a,b){return (b.ability*researchFit(b)*(specialtyMatches(b,project)?1.1:1))-(a.ability*researchFit(a)*(specialtyMatches(a,project)?1.1:1))}).slice(0,5),allocation={};ranked.forEach(function(e,i){allocation[e.id]=i<2?100:50});return {allocation:allocation,leader:ranked[0]?ranked[0].id:''}}
  function projectTeam(state){ensure(state);var p=state.operations.project,employees=((state.talent||{}).employees)||[];if(!p)return {rows:[],active:[],activeCount:0,fte:0,factor:0,qualityFactor:1,average:0,leader:''};if(employees.length&&(!p.teamAllocation||!Object.keys(p.teamAllocation).some(function(id){return employees.some(function(e){return e.id===id})&&p.teamAllocation[id]>0}))){var seeded=defaultProjectTeam(state,p);p.teamAllocation=seeded.allocation;p.teamLeader=seeded.leader}var allocation=p.teamAllocation||{},active=employees.filter(function(e){return Number(allocation[e.id])>0});if(active.length&&!active.some(function(e){return e.id===p.teamLeader})){p.teamLeader=active[0].id;allocation[p.teamLeader]=100}var fte=active.reduce(function(n,e){return n+Number(allocation[e.id]||0)/100},0),weighted=active.reduce(function(n,e){return n+(e.ability*.7+e.morale*.3)*researchFit(e)*Number(allocation[e.id]||0)/100},0),specialized=active.reduce(function(n,e){return n+(specialtyMatches(e,p)?(e.ability*.7+e.morale*.3)*researchFit(e)*Number(allocation[e.id]||0)/100:0)},0),average=fte?Math.round(active.reduce(function(n,e){return n+(e.ability*.7+e.morale*.3)*Number(allocation[e.id]||0)/100},0)/fte):0,factor=active.length?Math.max(.5,Math.min(1.4,weighted/215))*(1+.1*specialized/Math.max(1,weighted)):state.talent?0:Math.max(.75,Math.min(1.35,(state.ability||70)/70));return {rows:employees.map(function(e){var value=Number(allocation[e.id]||0);return {employee:e,allocation:value,active:value>0,leader:e.id===p.teamLeader,fit:researchFit(e)>=1?'高':researchFit(e)>=.85?'中高':researchFit(e)>=.8?'中':'较低',specialtyMatch:value>0&&specialtyMatches(e,p)}}),active:active,activeCount:active.length,fte:Math.round(fte*10)/10,factor:Math.round(factor*100)/100,qualityFactor:Math.max(.8,Math.min(1.25,average/70)),average:average,leader:p.teamLeader||''}}
  function setProjectAllocation(state,employeeId,value){var p=ensure(state).operations.project,count=Math.floor(Number(value));if(!p||p.status!=='developing')return {ok:false,message:'当前研发阶段不能调整团队'};if([0,50,100].indexOf(count)<0)return {ok:false,message:'投入比例仅支持 0%、50% 或 100%'};var team=projectTeam(state),row=team.rows.find(function(x){return x.employee.id===employeeId});if(!row)return {ok:false,message:'员工不存在'};if(row.leader&&count!==100)return {ok:false,message:'项目负责人必须保持 100% 投入'};if(!row.active&&count>0&&team.activeCount>=5)return {ok:false,message:'研发团队最多配置 5 人'};p.teamAllocation[employeeId]=count;team=projectTeam(state);return {ok:true,message:row.employee.name+(count?'研发投入调整为 '+count+'%':'已移出研发团队'),team:team}}
  function startProduct(state,name,type,options,investment){var quote=productStartPreview(state,name,type,options,investment);if(!quote.ok)return {ok:false,message:quote.message};Cash.change(state, (quote.afterCash)-state.cash, "研发立项");var seq=resolveSequel(state,options),preview=quote.preview,e=preview.effects,archetypeId=quote.archetype&&quote.archetype.id||'',team=defaultProjectTeam(state,{type:quote.type,platform:preview.platform,archetypeId:archetypeId});var _license=!!(options&&options.purchaseLicense);state.operations.projectSeq=(state.operations.projectSeq||0)+1;state.operations.project={id:'RD-'+state.operations.projectSeq,name:quote.name,type:quote.type,typeName:quote.typeName,theme:preview.theme,themeName:preview.themeName,archetypeId:archetypeId,archetypeName:quote.archetype&&quote.archetype.name||'',startedYear:state.year,generation:(seq.isSeq||seq.isPort)?(seq.parent.generation||1)+1:1,parentId:(seq.isSeq||seq.isPort)?seq.parent.id:null,route:preview.route,audience:preview.audience,platform:preview.platform,conceptScore:preview.score,conceptGrade:preview.grade,conceptLabel:preview.label,priceMultiplier:preview.priceMultiplier,conceptDemand:preview.demandMultiplier,progress:seq.isSeq?SEQUEL_START_PROGRESS:(seq.isPort?PORT_START_PROGRESS:(_license?LICENSE_START_PROGRESS:0)),tech:seq.inh?seq.inh.tech:(25+e.tech),creative:seq.inh?seq.inh.creative:(25+e.creative),experience:seq.inh?seq.inh.experience:(25+e.experience),completeness:seq.inh?seq.inh.completeness:(5+e.completeness),defects:seq.inh?seq.inh.defects:e.defects,marketFit:preview.marketFit,marketShiftSeen:!!(seq.isSeq||seq.isPort||_license),technicalIncidentSeen:false,marketDirection:routes[preview.route]+' × '+audiences[preview.audience],milestone:null,milestones:(seq.isSeq||seq.isPort||_license)?['prototype','marketShift']:[],extraTests:0,invested:quote.cost,featureScope:'',featureScopeName:'',scopeBudget:0,scopeBudgetPaid:0,scopeBudgetRemaining:0,scopeInstallmentsLeft:0,scopeDelayMonths:0,teamAllocation:team.allocation,teamLeader:team.leader,suspendedMonths:0,status:'developing',researchWeights:defaultResearchWeights(),licenseInbound:_license?{fee:quote.cost,rate:LICENSE_ROYALTY_RATE,signedMonth:state.months,kind:'purchase'}:null};state.operations.mode='steady';state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'自研产品《'+quote.name+'》以'+preview.label+'正式立项'+(quote.archetype?' · 时代原型 '+quote.archetype.name:'')+(_license?'（含模拟技术授权，评分封顶 B 档）':'')});return {ok:true,message:'自研项目已立项，组合评级 '+preview.grade+'，每月选择研发模式推进'}}
  function setMode(state,id){ensure(state);if(!modes[id]||!state.operations.project||state.operations.project.status!=='developing')return false;state.operations.mode=id;return true}
  // #P2 维度点数：保存玩家权重分配到 project.researchWeights。
  // 单维软上限 ceil(budget/2) 在 normalizeResearchWeights 内做；sum > budget 时按比例缩放（不报错）。
  // status!=='developing' 拒绝写入——研发期外不可调权重。
  function setProjectWeights(state,weights){ensure(state);var p=state.operations.project;if(!p)return {ok:false,message:'当前没有在研项目'};if(p.status!=='developing')return {ok:false,message:'研发期外不能调整维度权重'};var team=projectTeam(state),budget=researchWeightBudget(team.fte),normalized=normalizeResearchWeights(weights,budget);p.researchWeights=normalized;return {ok:true,message:'维度权重已更新（预算 '+budget+' 点）',weights:normalized,budget:budget,cap:Math.ceil(budget/2),used:normalized.tech+normalized.creative+normalized.experience+normalized.completeness}}
  function applyEffects(p,effects){Object.keys(effects).forEach(function(key){p[key]=Math.max(key==='defects'?0:1,Math.min(key==='marketFit'?130:100,(p[key]||0)+effects[key]))})}
  function prototypeGatePreview(state,choice){ensure(state);var p=state.operations.project,plan=prototypePlans[choice];if(!p||p.milestone!=='prototype'||!plan)return {ok:false,message:'当前没有待完成的原型评审'};var performance=Math.round((p.tech+p.completeness)/2),experience=Math.round((p.creative+p.experience)/2),stability=Math.max(0,100-p.defects*7),fit=Math.min(100,p.marketFit),readiness=Math.round(performance*.3+experience*.25+stability*.25+fit*.2),message=p.prototypeReview?'本轮原型评审已经完成':choice==='accelerate'&&readiness<55?'原型准备度不足 55，暂不能加速转测':state.cash<plan.cost?'现金不足，无法执行该评审结论':'';return {ok:!message,message:message,project:p,choice:choice,plan:plan,performance:performance,experience:experience,stability:stability,fit:fit,readiness:readiness,beforeCash:state.cash,afterCash:state.cash-plan.cost,progressAfter:Math.min(100,p.progress+(plan.effects.progress||0)),defectsAfter:Math.max(0,p.defects+(plan.effects.defects||0))}}
  function cancelProject(state){ensure(state);var p=state.operations.project;if(!p)return {ok:false,message:'当前没有可终止的自研项目'};var team=projectTeam(state);team.active.forEach(function(e){e.morale=Math.max(0,e.morale-4)});state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'终止自研项目《'+p.name+'》，累计投入 ¥'+(Number(p.invested)||0).toLocaleString()});state.operations.project=null;state.operations.mode='steady';return {ok:true,message:'项目已终止，研发席位已经释放'}}
  function resolvePrototypeGate(state,choice){var q=prototypeGatePreview(state,choice);if(!q.ok)return q;var p=q.project;if(choice==='stop'){var stopped=cancelProject(state);stopped.preview=q;return stopped}Cash.change(state, (q.afterCash)-state.cash, "研发评审");p.invested+=q.plan.cost;applyEffects(p,q.plan.effects);p.prototypeReview=choice;state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+p.name+'》原型评审结论：'+q.plan.name});return {ok:true,message:q.plan.name+'已确认，请继续完成产品功能取舍',preview:q}}
  function milestonePreview(state,choice){ensure(state);var p=state.operations.project,stage=p&&p.milestone,decision=decisionFor(p),source=decision&&Object.prototype.hasOwnProperty.call(decision.options,choice)&&decision.options[choice],option=source&&Object.assign({},source,{effects:Object.assign({},source.effects)});if(!p||p.status!=='review'||!option)return {ok:false,message:'当前没有待处理的研发决策'};if(stage==='prototype'&&!p.prototypeReview)return {ok:false,message:'请先完成原型评审结论'};if(option.fit)option.effects.marketFit=option.fit[p.audience]||0;if(stage==='marketShift'&&choice==='hold')option.direction=p.marketDirection;var keys=['progress','tech','creative','experience','completeness','defects','marketFit'],before={},after={};keys.forEach(function(key){before[key]=p[key]||0;after[key]=before[key]});applyEffects(after,option.effects);var scopeCost=stage==='prototype'?(option.budget||0):0,cost=['marketShift','technicalIncident'].indexOf(stage)>=0?(option.cost||0):0,message=state.cash<cost?'现金不足，无法执行该'+(stage==='marketShift'?'市场调整':'技术处置')+'方案':'';return {ok:!message,message:message,project:p,stage:stage,decision:decision,choice:choice,option:option,before:before,after:after,beforeCash:state.cash,afterCash:state.cash-cost,cost:cost,reviewBefore:reviewScore(p),reviewAfter:reviewScore(after),nextStatus:stage==='testing'?'进入发布评审':'继续开发制作',scopeCost:scopeCost,scopeMonths:stage==='prototype'?(option.months||0):0,scopeRemaining:(p.scopeBudgetRemaining||0)+scopeCost}}
  function resolveMilestone(state,choice){var preview=milestonePreview(state,choice);if(!preview.ok)return preview;var p=preview.project;Cash.change(state, (preview.afterCash)-state.cash, "研发决策");p.invested+=preview.cost;applyEffects(p,preview.option.effects);if(preview.stage==='prototype'){p.featureScope=choice;p.featureScopeName=preview.option.name;p.scopeBudget=preview.scopeCost;p.scopeBudgetPaid=0;p.scopeBudgetRemaining=preview.scopeCost;p.scopeInstallmentsLeft=preview.scopeCost?2:0;p.scopeDelayMonths=preview.scopeMonths}else if(preview.stage==='marketShift'){p.marketShiftChoice=choice;p.marketDirection=preview.option.direction}else if(preview.stage==='technicalIncident')p.technicalIncidentChoice=choice;p.milestones.push(preview.stage);p.milestone=null;p.status=preview.stage==='testing'?'ready':'developing';state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+p.name+'》完成'+preview.decision.title+'：'+preview.option.name});return {ok:true,message:preview.option.name+'已锁定，研发状态已更新',preview:preview}}
  function reviewScore(p){var scores={tech:Math.max(1,Math.min(10,Math.round(p.tech/10))),creative:Math.max(1,Math.min(10,Math.round(p.creative/10))),experience:Math.max(1,Math.min(10,Math.round(p.experience/10))),completeness:Math.max(1,Math.min(10,Math.round((p.completeness-p.defects*.8)/10)))};scores.total=scores.tech+scores.creative+scores.experience+scores.completeness;return scores}
  function researchMonthlyQuote(state){ensure(state);var p=state.operations.project;if(!p||p.status!=='developing')return {base:0,scope:0,total:0};var team=projectTeam(state);if(!team.factor)return {base:0,scope:0,total:0,paused:true,delay:p.scopeDelayMonths||0};var left=Math.max(1,p.scopeInstallmentsLeft||0),scope=p.scopeBudgetRemaining?Math.ceil(p.scopeBudgetRemaining/left):0;return {base:eraAmount(10000,state.year),scope:scope,total:eraAmount(10000,state.year)+scope,paused:false,delay:p.scopeDelayMonths||0}}
  function testPreview(state){ensure(state);var p=state.operations.project,cost=6000,message=!p||p.status!=='ready'?'产品尚未进入发布评审':p.extraTests>=3?'追加测试已达到 3 次上限':state.cash<cost?'现金不足，无法追加测试':'';var quote={ok:!message,message:message,project:p,cost:cost,afterCash:state.cash-cost,nextTest:p?(p.extraTests||0)+1:0,defectsBefore:p?p.defects:0,defectsAfter:p?Math.max(0,p.defects-2):0,completenessBefore:p?p.completeness:0,completenessAfter:p?Math.min(100,p.completeness+4):0,experienceBefore:p?p.experience:0,experienceAfter:p?Math.min(100,p.experience+2):0};if(quote.ok&&quote.defectsAfter===quote.defectsBefore&&quote.completenessAfter===quote.completenessBefore&&quote.experienceAfter===quote.experienceBefore){quote.ok=false;quote.message='当前测试指标已达上限，无需追加测试'}return quote}
  function addTest(state){var quote=testPreview(state);if(!quote.ok)return {ok:false,message:quote.message};var p=quote.project;Cash.change(state, (quote.afterCash)-state.cash, "研发测试");p.invested+=quote.cost;p.extraTests=quote.nextTest;p.defects=quote.defectsAfter;p.completeness=quote.completenessAfter;p.experience=quote.experienceAfter;state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+p.name+'》追加第 '+p.extraTests+' 次发布测试'});return {ok:true,message:'追加测试完成：修复缺陷 '+(quote.defectsBefore-quote.defectsAfter)+' 项，完成度 +'+(quote.completenessAfter-quote.completenessBefore)+'，体验 +'+(quote.experienceAfter-quote.experienceBefore)}}
  function releasePreview(state,planId){ensure(state);var p=state.operations.project,plan=launchPlans[planId||'quiet'];if(!p||!plan)return {ok:false,message:!p?'产品尚未达到发布条件':'首发方案不存在'};var review=reviewScore(p),awarenessBefore=state.market&&state.market.awareness||0,awarenessAfter=state.market?Math.min(100,awarenessBefore+plan.awareness):awarenessBefore,nextFit=Math.min(150,p.marketFit+plan.fit),safety=state.companyFinance&&state.companyFinance.safetyCash||0,message=p.status!=='ready'?'产品尚未达到发布条件':p.scopeBudgetRemaining>0?'功能范围预算尚未付清':plan.cost>0&&state.cash-plan.cost<safety?'发布后现金将低于安全线':'';return {ok:!message,message:message,project:p,plan:plan,review:review,score:Math.max(1,Math.round(review.total*2.5)),afterCash:state.cash-plan.cost,safetyCash:safety,nextFit:nextFit,fitGain:nextFit-p.marketFit,awarenessBefore:awarenessBefore,awarenessAfter:awarenessAfter,awarenessGain:awarenessAfter-awarenessBefore}}
  function releaseResults(state){ensure(state);return state.operations.releaseResultQueue||(state.operations.releaseResultQueue=[])}
  function release(state,planId){var q=releasePreview(state,planId);if(!q.ok)return q;var p=q.project,t=types[p.type],plan=q.plan,cashBefore=state.cash,awarenessBefore=q.awarenessBefore,product={id:'P-'+(state.months+1),name:p.name,type:p.type,typeName:p.typeName||typeName(p.type,p.startedYear||state.year),theme:p.theme||'',themeName:p.themeName||'',startedYear:p.startedYear||state.year,releasedYear:state.year,route:p.route,audience:p.audience,platform:p.platform,conceptScore:p.conceptScore||0,conceptGrade:p.conceptGrade||'',conceptDemand:p.conceptDemand||1,generation:p.generation||1,parentId:p.parentId||null,status:'active',score:p.licenseInbound?Math.min(q.score,LICENSE_SCORE_CAP):q.score,review:q.review,price:Math.round(t.basePrice*(p.priceMultiplier||1)*eraIndex(state.year)/10)*10,inventory:0,sold:0,revenue:0,invested:p.invested+plan.cost,tech:p.tech,creative:p.creative,experience:p.experience,completeness:p.completeness,defects:p.defects,marketFit:q.nextFit,marketDirection:p.marketDirection||'',featureScope:p.featureScope||'',featureScopeName:p.featureScopeName||'',technicalIncidentChoice:p.technicalIncidentChoice||'',scopeBudget:p.scopeBudget||0,extraTests:p.extraTests,launchPlan:plan.name,launchDemand:plan.demand,launchDemandMonths:4,launchDemandTotalMonths:4,salesHistory:[],lifecycleHistory:[],pricedYear:state.year,released:state.year+'年'+state.month+'月',licenseInbound:p.licenseInbound||null};Cash.change(state, (q.afterCash)-state.cash, "产品发布");if(state.market)state.market.awareness=q.awarenessAfter;state.operations.products.unshift(product);// 参考游戏开发物语：发布即揭晓——粉丝结算 + 四家媒体评语（评语按四维短板生成，好作品该被看见）。
var _mg=window.MarketGame,_fansBefore=_mg?_mg.marketFans(state.market):0,_gain=_mg?_mg.fanGain(product.score,q.awarenessAfter):0,_loss=_mg?_mg.fanLoss(product.score):0;
if(_mg&&state.market){state.market.fans=Math.max(0,_fansBefore+_gain-_loss);product.fansAtRelease=_fansBefore;product.fansGain=_gain;product.fansLoss=_loss;}
var _rv=q.review,_quotes=[];
if(_rv.tech>=8)_quotes.push('《计算机世界》：技术底子扎实，同类中难得');else if(_rv.tech<=5)_quotes.push('《计算机世界》：技术表现平庸，撑不起售价');
if(_rv.creative>=8)_quotes.push('《软件天地》：创意让人眼前一亮');else if(_rv.creative<=5)_quotes.push('《软件天地》：设计保守，缺乏记忆点');
if(_rv.experience>=8)_quotes.push('《大众电子》：上手顺滑，普通用户也友好');else if(_rv.experience<=5)_quotes.push('《大众电子》：使用门槛偏高，劝退新手');
if(_rv.completeness>=8)_quotes.push('《质量监督》：完成度出色，几乎挑不出毛病');else if(_rv.completeness<=5)_quotes.push('《质量监督》：细节毛糙，像赶工之作');
if(_quotes.length<2)_quotes.push(product.score>=28?'行业媒体普遍给出好评，建议抓住热度扩大铺货':'媒体反响平淡，靠口碑慢慢爬坡吧');
releaseResults(state).push({productId:product.id,name:product.name,type:product.typeName,date:product.released,plan:plan.name,review:q.review.total,score:product.score,defects:product.defects,marketFit:product.marketFit,demand:product.launchDemand,price:product.price,cost:plan.cost,cashBefore:cashBefore,cashAfter:state.cash,awarenessBefore:awarenessBefore,awarenessAfter:q.awarenessAfter,inventory:0,fansBefore:_fansBefore,fansAfter:_mg?_mg.marketFans(state.market):0,quotes:_quotes});state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+p.name+'》以“'+plan.name+'”正式发布，评审 '+q.review.total+'/40'});state.operations.project=null;return {ok:true,message:'产品正式发布，可以安排生产',preview:q,product:product,result:releaseResults(state).slice(-1)[0]}}
  function productionQuote(state,productId,qty){
    var o=ensure(state).operations,p=o.products.find(function(x){return x.id===productId}),count=Number(qty);
    if(!p||!types[p.type])return {ok:false,message:'产品不存在或类型无效'};
    if(!Number.isInteger(count)||count<10||count>o.capacity)return {ok:false,message:'投产数量需为 10—'+o.capacity+' 之间的整数'};
    var t=types[p.type],items=Object.keys(t.bom).map(function(id){var stock=Number.isFinite(o.inventory[id])?Math.max(0,o.inventory[id]):0;return {id:id,name:materials[id].name,unit:materials[id].unit,need:t.bom[id]*count,stock:stock}}),missing=items.find(function(x){return x.stock<x.need}),baseLabor=t.labor*count*laborIndex(state),labor=Math.round(baseLabor*(window.EstateGame&&EstateGame.regionEffects?EstateGame.regionEffects(state).production:1)),discount=Math.round(baseLabor-labor);
    var message=p.status==='retired'?'退市产品不能安排新生产':o.qualityIncident?'请先处理生产质量异常':o.batch?'生产线已有任务':missing?missing.name+'库存不足，还缺 '+(missing.need-missing.stock)+' '+missing.unit:state.cash<labor?'现金不足，无法支付生产费用':'';
    return {ok:!message,message:message,product:p,qty:count,capacity:o.capacity,materials:items,baseLabor:baseLabor,labor:labor,discount:discount,beforeCash:state.cash,afterCash:state.cash-labor,defectRate:Math.max(2,Math.min(18,14-Math.round(p.score/10)+(p.defects||0)))}
  }
  function queueProduction(state,productId,qty){var q=productionQuote(state,productId,qty);if(!q.ok)return q;var o=state.operations,p=q.product,count=q.qty;q.materials.forEach(function(x){o.inventory[x.id]=x.stock-x.need});Cash.change(state,-q.labor,'生产加工');o.batchSeq++;o.batch={id:'B-'+(state.months+1)+'-'+o.batchSeq,productId:productId,name:p.name,qty:count,cost:q.labor,monthsLeft:1,qualityRoll:Random?Random.seeded(state,'batch|'+o.batchSeq):((state.months*13+o.batchSeq*31+count*7)%100),defectRate:q.defectRate};o.history.unshift({date:state.year+'年'+state.month+'月',text:'安排生产《'+p.name+'》 '+count+' 件'});return {ok:true,message:'生产任务已排期，下月完成并质检'}}
  function ensureOdm(state){var o=ensure(state).operations;if(!Array.isArray(o.odmOrders))o.odmOrders=[];if(!Array.isArray(o.odmHistory))o.odmHistory=[];if(!Number.isFinite(o.odmSeq))o.odmSeq=0;if(!Number.isFinite(o.odmUsed))o.odmUsed=0;if(typeof o.odmPeriod!=='string')o.odmPeriod='';return o}
  function odmPeriod(state){return state.year+'-'+state.month}
  // ODM 是"补充产能"而不是"替代产能"（评审 #10）：额度随自有产线分档，
  // 建产线同时抬升自有产能与 ODM 额度，让 18—72 万的扩产投资始终有边际价值。
  // 代工批次的缺陷率固定且不可通过研发品质降低——这是"把产能外包出去"必须付出的代价。
  function odmBaseCapacity(state){return Math.min(10000,1000+(((state.operations||{}).lines)||0)*500)}
  // 基础额度之上还有一档加急额度（硬顶）：基础内 +15%，超出部分到硬顶为止 +35%。
  // 这样"本月要冲量"是一个真实决策，而不是额度不足时被硬拒。
  function odmHardCapacity(state){return Math.min(10000,odmBaseCapacity(state)*2)}
  var ODM_DEFECT_RATE=8,ODM_PREMIUM=1.15,ODM_PREMIUM_URGENT=1.35;
  // 起订量（简化 2026-09-22）：自建产线与采购中心下线后，代工是自研唯一的出货路径，
  // 原来 1000 件起订会把早期小批量产品（尤其硬件，单件成本高）直接挡在门外——
  // 长局实测硬件自研线因此从第 516 月存活跌到第 82 月破产。降到 100 件，代工才覆盖全周期。
  var ODM_MIN_BATCH=100,ODM_MAX_BATCH=10000;
  function odmCapacity(state){var o=ensureOdm(state);return Math.max(0,odmHardCapacity(state)-(o.odmPeriod===odmPeriod(state)?o.odmUsed:0))}
  // 人工是工资成本，必须和 payroll 一样随年代涨，否则售价挂 priceIndex 而成本冻结在 1984，
  // 后期毛利会趋近 100%（无本万利）。t.labor 是 1984 年名义人工额，乘以工资指数即可。
  // laborInflation 是可调旋钮：1 = 完全跟随工资；调小 = 只部分跟随。
  var laborInflation=1;
  function laborIndex(state){
    var year=Number(state&&state.year)||1984;
    var wage=window.TalentGame&&TalentGame.nationalAnnualWage;
    if(!wage)return 1;
    var base=wage(1984)||1,ratio=wage(year)/base;
    return 1+(Math.max(0,ratio)-1)*laborInflation;
  }
  function odmUnitCost(state,product){var t=types[product.type],cost=t.labor*laborIndex(state);Object.keys(t.bom).forEach(function(id){cost+=Math.min.apply(null,materials[id].suppliers.map(function(s){return quote(state,id,s.id).price}))*t.bom[id]});return Math.round(cost)}
  function odmQuote(state,productId,qty){var o=ensureOdm(state),p=o.products.find(function(x){return x.id===productId}),count=Number(qty),available=odmCapacity(state);if(!p)return {ok:false,message:'产品不存在'};var own=odmUnitCost(state,p),used=o.odmPeriod===odmPeriod(state)?o.odmUsed:0,urgent=used+count>odmBaseCapacity(state),premium=urgent?ODM_PREMIUM_URGENT:ODM_PREMIUM,unit=Math.ceil(own*premium),total=unit*(Number.isFinite(count)?count:0),safety=(state.companyFinance&&state.companyFinance.safetyCash)||0,message=!Number.isInteger(count)||count<ODM_MIN_BATCH||count>ODM_MAX_BATCH?'代工数量必须为 '+ODM_MIN_BATCH.toLocaleString()+'—'+ODM_MAX_BATCH.toLocaleString()+' 之间的整数':p.status==='retired'?'退市产品不能安排代工':o.qualityIncident?'请先处理当前待处置的质量异常':count>available?'本月 ODM 剩余额度不足（含加急额度）':state.cash-total<safety?'下单后现金将低于安全线':'订单可以提交';return {ok:message==='订单可以提交',message:message,product:p,qty:count,ownUnit:own,unit:unit,total:total,available:available,base:odmBaseCapacity(state),hard:odmHardCapacity(state),urgent:urgent,premium:premium,defectRate:ODM_DEFECT_RATE,urgentNote:urgent?'超出代工厂基础额度，整单按加急价 '+ODM_PREMIUM_URGENT+'× 计价':'',defectNote:'代工批次固定缺陷率 '+ODM_DEFECT_RATE+'%，且不随产品品质改善',afterCash:state.cash-total,safetyCash:safety,delivery:2}}
  function orderOdm(state,productId,qty){var q=odmQuote(state,productId,qty);if(!q.ok)return q;var o=state.operations,period=odmPeriod(state);if(o.odmPeriod!==period){o.odmPeriod=period;o.odmUsed=0}Cash.change(state, (q.afterCash)-state.cash, "ODM代工");o.odmUsed+=q.qty;o.odmSeq++;o.odmOrders.push({id:'ODM-'+(state.months+1)+'-'+o.odmSeq,productId:q.product.id,name:q.product.name,qty:q.qty,unit:q.unit,total:q.total,monthsLeft:q.delivery,ordered:state.year+'年'+state.month+'月',status:'in_transit',source:'odm',defectRate:q.defectRate,qualityRoll:Random?Random.seeded(state,'odm|'+o.odmSeq):0});o.history.unshift({date:state.year+'年'+state.month+'月',text:'ODM 代工《'+q.product.name+'》 '+q.qty+' 件'});return {ok:true,message:'ODM 订单已确认，全额付款后 2 个月交付（到货将按 '+q.defectRate+'% 固定缺陷率质检）'}}
  // 代工批次到货同样要过质检：固定 8% 缺陷率、不可用研发品质压低，
  // 且处置时不能"返工提升品质"——货不是你做的，只能退回代工厂修复（评审 #10）。
  function settleOdm(state){var o=ensureOdm(state),notices=[];
    o.odmOrders.forEach(function(order){
      if(o.qualityIncident){notices.push('ODM《'+order.name+'》已到货待验，请先处置当前质量异常');return}
      order.monthsLeft--;if(order.monthsLeft>0)return;
      var p=o.products.find(function(x){return x.id===order.productId}),
          roll=Number.isFinite(order.qualityRoll)?order.qualityRoll:0,
          rate=Number.isFinite(order.defectRate)?order.defectRate:ODM_DEFECT_RATE;
      // 简化（2026-09-22）：生产基地下线后，质量异常已没有处置界面——若继续生成 o.qualityIncident，
      // 后面每一批代工都会被"请先处置当前质量异常"永久挡住，玩家无法自救（实测硬件自研线因此多花
      // 5.6M 品质处理费并在第 301 月破产）。改为不良品当场报废：成本已经付在代工单价里，
      // 只体现在到货数量上，玩家看得懂，也不会卡死。
      var scrap=(p&&roll<rate)?Math.max(1,Math.ceil(order.qty*rate/100)):0,net=Math.max(0,order.qty-scrap);
      if(p)p.inventory+=net;
      order.status='delivered';order.delivered=state.year+'年'+state.month+'月';order.affected=scrap;order.deliveredQty=net;
      o.odmHistory.unshift(order);
      o.productionHistory.unshift({id:order.id,date:order.delivered,name:order.name,qty:net,affected:scrap,result:'ODM 到货',cost:order.total});
      notices.push('ODM《'+order.name+'》到货入库 '+net+' 件'+(scrap?'（不良 '+scrap+' 件已报废，货款不退）':''))
    });
    o.odmOrders=o.odmOrders.filter(function(x){return x.status!=='delivered'});
    o.odmHistory=o.odmHistory.slice(0,18);return notices}
  function qualityCosts(state){ensure(state);var x=state.operations.qualityIncident;if(!x)return null;return {rework:Math.ceil(x.affected*x.unitLabor*2),scrap:Math.ceil(x.affected*x.unitLabor*4),release:0}}
  function qualityContactPreview(state){
    var x=state.operations&&state.operations.qualityIncident,m=state.market,before={relations:m&&Number.isFinite(m.relations)?m.relations:0,satisfaction:m&&Number.isFinite(m.satisfaction)?m.satisfaction:0},after=x&&x.contacted?{relations:before.relations,satisfaction:before.satisfaction}:{relations:Math.max(before.relations,Math.min(100,before.relations+2)),satisfaction:Math.max(before.satisfaction,Math.min(100,before.satisfaction+1))},orders=x&&m?(m.orders||[]).filter(function(o){return o.productKey==='o:'+x.productId&&(o.status==='open'||o.status==='overdue')}):[],message=!x?'当前没有质量异常':x.contacted?'已向客户发送说明':!m?'客户资料尚未建立':after.relations===before.relations&&after.satisfaction===before.satisfaction?'客户关系与满意度已达上限，无需重复支出':state.cash<2000?'现金不足，无法安排客户沟通':'';
    return {ok:!message,message:message,incident:x,cost:2000,before:before,after:after,orders:orders.length};
  }
  function contactQualityCustomers(state){var q=qualityContactPreview(state);if(!q.ok)return q;Cash.change(state,-q.cost,'品质售后');q.incident.contacted=true;state.market.relations=q.after.relations;state.market.satisfaction=q.after.satisfaction;return {ok:true,message:'客户沟通完成，客户关系 +'+(q.after.relations-q.before.relations)+'，满意度 +'+(q.after.satisfaction-q.before.satisfaction),preview:q}}
  function qualityResolutionPreview(state,action){ensure(state);var o=state.operations,x=o.qualityIncident,p=x&&o.products.find(function(item){return item.id===x.productId}),odm=!!(x&&x.source==='odm'),plans={rework:{name:odm?'退回代工厂返修':'立即返工',result:odm?'退回返修':'返工复检',desc:odm?'退回不良品由代工厂修复后整批入库；代工批次不会提升产品品质。':'修复不良品后整批入库，产品品质小幅提升。'},scrap:{name:'报废并补产',result:'报废补产',desc:'替换全部不良品后整批入库，产品品质提升更多。'},release:{name:'风险放行',result:'风险放行',desc:'不追加成本立即入库，但会损害品质、声望与客户满意度。'}},plan=plans[action],costs=qualityCosts(state);if(!x||!p)return {ok:false,message:'当前没有待处理的质量异常'};if(!plan)return {ok:false,message:'质量处置方案不存在'};var cost=costs[action],before={cash:state.cash,inventory:p.inventory||0,score:p.score||0,defects:p.defects||0,rep:state.rep||0,satisfaction:state.market&&state.market.satisfaction||0},after={cash:state.cash-cost,inventory:before.inventory+x.qty,score:before.score,defects:before.defects,rep:before.rep,satisfaction:before.satisfaction};if(action==='rework'){after.defects=Math.max(0,after.defects-1);if(!odm)after.score=Math.min(100,after.score+1)}else if(action==='scrap')after.score=Math.min(100,after.score+2);else{after.defects+=2;after.score=Math.max(1,after.score-4);after.rep=Math.max(0,after.rep-2);after.satisfaction=Math.max(0,after.satisfaction-5)}return {ok:state.cash>=cost,message:state.cash>=cost?'可以执行':'现金不足，无法执行质量处置',action:action,name:plan.name,result:plan.result,desc:plan.desc,cost:cost,incident:x,product:p,before:before,after:after}}
  function resolveQualityIncident(state,action){var q=qualityResolutionPreview(state,action);if(!q.ok)return q;var o=state.operations,x=q.incident,p=q.product;Cash.change(state, (q.after.cash)-state.cash, "品质处理");p.inventory=q.after.inventory;p.score=q.after.score;p.defects=q.after.defects;state.rep=q.after.rep;if(state.market)state.market.satisfaction=q.after.satisfaction;o.productionHistory.unshift({id:x.id,date:state.year+'年'+state.month+'月',name:x.name,qty:x.qty,affected:x.affected,result:q.result,cost:q.cost});o.history.unshift({date:state.year+'年'+state.month+'月',text:x.id+' 完成质量处置：'+q.result});o.qualityIncident=null;return {ok:true,message:q.result+'完成，批次已入库',preview:q}}
  function lineCost(state){ensure(state);return eraAmount(180000,state.year)*state.operations.lines}
  function expandLine(state){ensure(state);var o=state.operations,cost=lineCost(state);if(o.pendingLine)return {ok:false,message:'新生产线正在建设'};if(o.lines>=4)return {ok:false,message:'生产线已达到 4 条上限'};if(state.cash<cost)return {ok:false,message:'现金不足，无法扩建生产线'};Cash.change(state, -((cost)), "产线建设");o.pendingLine={monthsLeft:2,cost:cost,target:o.lines+1};o.history.unshift({date:state.year+'年'+state.month+'月',text:'启动第 '+(o.lines+1)+' 条生产线建设'});return {ok:true,message:'扩产工程已启动，2 个月后新增 300 件产能'}}
  function completeOrder(state,purchase){var o=state.operations;if(state.cash<purchase.balance){purchase.status='payment_due';return false}Cash.change(state, -((purchase.balance)), "物料采购");purchase.paid=purchase.total;purchase.balance=0;purchase.status='delivered';purchase.delivered=state.year+'年'+state.month+'月';o.inventory[purchase.materialId]+=purchase.qty;o.receipts.unshift({id:purchase.id,materialId:purchase.materialId,supplierId:purchase.supplierId,supplier:purchase.supplier,qty:purchase.qty,total:purchase.total,date:purchase.delivered,month:state.months,hadException:purchase.hadException});var stats=o.supplierStats[purchase.supplierId]||(o.supplierStats[purchase.supplierId]={orders:1,completed:0,onTime:0,exceptions:0});stats.completed++;if(!purchase.hadException)stats.onTime++;return true}
  function orderExceptionPreview(state,id,action){ensure(state);var purchase=state.operations.orders.find(function(x){return x.id===id&&x.status==='exception'}),plans={expedite:{name:'催交并保留订单',result:'催交'},switch:{name:'切换备用供应商',result:'切换供应商'},reschedule:{name:'调整生产计划',result:'调整生产计划'}},plan=Object.prototype.hasOwnProperty.call(plans,action)?plans[action]:null;if(!purchase)return {ok:false,message:'采购异常不存在或已经处理'};if(!plan)return {ok:false,message:'异常处置方案不存在'};var replacement=action==='switch'&&materials[purchase.materialId].suppliers.filter(function(s){return s.id!==purchase.supplierId}).sort(function(a,b){return b.reliability-a.reliability})[0],extra=action==='expedite'?Math.ceil(purchase.total*.05):action==='switch'?Math.ceil(purchase.total*.1):0,safety=state.companyFinance&&state.companyFinance.safetyCash||0;if(action==='switch'&&!replacement)return {ok:false,message:'没有可用的备用供应商'};return {ok:state.cash>=extra,message:state.cash>=extra?'可以执行':'现金不足，无法执行处置方案',purchase:purchase,action:action,name:plan.name,result:plan.result,cost:extra,beforeCash:state.cash,afterCash:state.cash-extra,safetyCash:safety,belowSafety:state.cash-extra<safety,supplierBefore:purchase.supplier,supplierAfter:replacement?replacement.name:purchase.supplier,reliabilityBefore:purchase.reliability,reliabilityAfter:replacement?replacement.reliability:purchase.reliability,delivery:replacement?replacement.delivery:action==='expedite'?1:2,replacement:replacement}}
  function resolveOrderException(state,id,action){var q=orderExceptionPreview(state,id,action);if(!q.ok)return q;var purchase=q.purchase;Cash.change(state, (q.afterCash)-state.cash, "采购异常处理");if(q.replacement){purchase.supplierId=q.replacement.id;purchase.supplier=q.replacement.name;purchase.reliability=q.replacement.reliability}purchase.monthsLeft=q.delivery;purchase.status='in_transit';purchase.resolvedRisk=true;purchase.resolution=action;state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'处理 '+purchase.id+' 采购异常：'+q.result});return {ok:true,message:'采购异常已处理，订单重新进入交付计划',preview:q}}
  function payablePreview(state,id,action){ensure(state);var purchase=state.operations.orders.find(function(x){return x.id===id&&x.status!=='delivered'&&x.balance>0});if(!purchase)return {ok:false,message:'没有待处理的采购尾款'};if(['pay','defer'].indexOf(action)<0)return {ok:false,message:'应付处理方案不存在'};if(purchase.status==='exception')return {ok:false,purchase:purchase,blockedByException:true,message:'请先处理供货异常，恢复交付后再安排尾款'};var due=purchase.status==='payment_due',inventory=state.operations.inventory[purchase.materialId]||0,safety=state.companyFinance&&state.companyFinance.safetyCash||0;if(action==='defer'){if(!due)return {ok:false,message:'只有到货待付款订单可以协商延期'};if(purchase.paymentDeferred)return {ok:false,message:'该订单已经延期一次'};var penalty=Math.ceil(purchase.balance*.03);return {ok:true,purchase:purchase,action:action,name:'协商延期 1 个月',cost:0,penalty:penalty,beforeCash:state.cash,afterCash:state.cash,safetyCash:safety,balanceBefore:purchase.balance,balanceAfter:purchase.balance+penalty,inventoryBefore:inventory,inventoryAfter:inventory,statusAfter:'延期 1 个月后再次到货待付',immediate:false}}var cost=purchase.balance;return {ok:state.cash>=cost,message:state.cash>=cost?'可以支付':'现金不足，无法支付采购尾款',purchase:purchase,action:action,name:due?'支付尾款并验收入库':'提前支付采购尾款',cost:cost,penalty:0,beforeCash:state.cash,afterCash:state.cash-cost,safetyCash:safety,balanceBefore:purchase.balance,balanceAfter:0,inventoryBefore:inventory,inventoryAfter:inventory+(due?purchase.qty:0),statusAfter:due?'立即验收入库':'运输中，到货后自动入库',immediate:due,belowSafety:state.cash-cost<safety}}
  function payOrderBalance(state,id){var q=payablePreview(state,id,'pay'),purchase=q.purchase;if(!q.ok||!purchase||!q.immediate)return {ok:false,message:q.message||'没有待支付尾款的采购单'};completeOrder(state,purchase);state.operations.orders=state.operations.orders.filter(function(x){return x.status!=='delivered'});return {ok:true,message:'尾款已支付，物料已验收入库',preview:q}}
  function prepayOrderBalance(state,id){var q=payablePreview(state,id,'pay'),purchase=q.purchase;if(!q.ok||!purchase)return {ok:false,message:q.message||'没有可提前支付的采购尾款'};if(q.immediate)return payOrderBalance(state,id);Cash.change(state, (q.afterCash)-state.cash, "物料采购");purchase.paid=purchase.total;purchase.balance=0;state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'提前支付 '+purchase.id+' 采购尾款'});return {ok:true,message:'采购尾款已提前支付，到货后自动验收入库',preview:q}}
function deferOrderPayment(state,id){var q=payablePreview(state,id,'defer'),purchase=q.purchase;if(!q.ok||!purchase)return {ok:false,message:q.message};purchase.balance=q.balanceAfter;purchase.total+=q.penalty;purchase.status='in_transit';purchase.monthsLeft=1;purchase.resolvedRisk=true;purchase.paymentDeferred=true;state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:purchase.id+' 尾款延期 1 个月，增加费用 '+q.penalty});return {ok:true,message:'付款已延期 1 个月，追加费用 '+q.penalty.toLocaleString()+' 元',preview:q}}
  function salesTeamBoost(state){return Math.min(.35,(((state.talent||{}).employees)||[]).filter(function(e){return e.dept==='销售部'}).reduce(function(sum,e){var morale=Math.max(0,Math.min(100,e.morale||0));return sum+morale*(.1/75+Math.max(0,Math.min(100,e.ability||0))/70000)},0))}
  function focusSnapshot(state){var o=ensure(state).operations,m=state.market||{},employees=((state.talent||{}).employees)||[],agencies=m.agencies||[],morale=employees.length?Math.round(employees.reduce(function(sum,e){return sum+(e.morale||0)},0)/employees.length*10)/10:0,inventory=Object.keys(o.inventory).reduce(function(sum,id){return sum+o.inventory[id]},0)+o.products.reduce(function(sum,p){return sum+(p.inventory||0)},0)+agencies.reduce(function(sum,a){return sum+(a.inventory||0)},0),date=state.year+'年'+state.month+'月',revenue=agencies.concat(o.products).reduce(function(sum,p){var row=(p.salesHistory||[]).find(function(x){return x.date===date});return sum+(row?row.revenue:0)},0);return {cash:state.cash||0,awareness:m.awareness||0,inventory:inventory,morale:morale,revenue:revenue,relations:m.relations||0,satisfaction:m.satisfaction||0,projectId:o.project&&o.project.id,projectTech:o.project&&o.project.tech,projectDefects:o.project&&o.project.defects}}
  function monthlyFocusPreview(state,id){
    var o=ensure(state).operations,plan=Object.prototype.hasOwnProperty.call(focusPlans,id)?focusPlans[id]:null;if(!plan)return null;
    var employees=((state.talent||{}).employees)||[],agencies=(((state.market||{}).agencies)||[]).filter(function(p){var status=window.MarketGame&&MarketGame.agencyStatus?MarketGame.agencyStatus(state,p):p.status;return status!=='retired'&&status!=='phaseout'&&status!=='renewal_due'}),
      products=agencies.concat(o.products.filter(function(p){return p.status!=='retired'})),changes=[],effect=plan.effect,salesStaff=employees.filter(function(e){return e.dept==='销售部'}),salesBoost=salesTeamBoost(state),eraCost=window.TalentGame?TalentGame.salaryAtYear: function(base){return base},perPerson=eraCost(20,state.year),researchQuote=id==='research'?researchMonthlyQuote(state):null,cost=id==='supply'?eraCost(110,state.year):id==='morale'?employees.length*perPerson:id==='outreach'?eraCost(180,state.year):id==='expansion'?Math.max(1000,eraCost(250,state.year)):id==='sales'?Math.max(eraCost(60,state.year)*salesStaff.length,Math.ceil(salesStaff.reduce(function(sum,e){return sum+(e.salary||0)},0)*.3/10)*10):id==='research'&&researchQuote&&!researchQuote.paused?Math.max(1000,Math.round(researchQuote.total*.25)):0,
      supplyMultiplier=window.ProgressionGame?ProgressionGame.purchaseMultiplier(state):1,supplyBefore=effectiveSupplyMultiplier(state);
    if(id==='pricing'||id==='discount'){
      changes=products.map(function(p){
        var next=Math.round(p.price*(id==='pricing'?1.1:.95)/10)*10,key=(agencies.includes(p)?'a:':'o:')+p.id,
          quote=Number.isFinite(p.price)&&p.price>0&&window.MarketGame&&MarketGame.pricingImpact?MarketGame.pricingImpact(state,key,next):null,
          limit=quote?(id==='pricing'?quote.ceiling:quote.floor):id==='pricing'?(agencies.includes(p)?(Number.isFinite(p.cost)?p.cost*4:Infinity):((priceBand(state,p.type)||{}).ceiling||Infinity)):(agencies.includes(p)?p.cost:((priceBand(state,p.type)||{}).floor||1)),
          after=Number.isFinite(p.price)&&p.price>0?(id==='pricing'?Math.max(p.price,Math.min(next,limit)):Math.min(p.price,Math.max(next,limit))):p.price;
        return {record:p,before:p.price,after:after};
      });
      var count=changes.filter(function(row){return id==='pricing'?row.after>row.before:row.after<row.before}).length;
      effect='实际 '+count+' 款'+(id==='pricing'?'涨价':'降价')+'，'+(changes.length-count)+' 款保持原价；后续需求与毛利随售价变化';
    }else if(id==='morale'){
      changes=employees.map(function(e){return {record:e,before:e.morale,after:Number.isFinite(e.morale)?Math.min(100,e.morale+6):e.morale}});
      var improved=changes.filter(function(row){return row.after>row.before}).length;
      effect='实际 '+improved+' 人士气提升，'+(employees.length-improved)+' 人不变；按全体 '+employees.length+' 人发放补贴';
    }else if(id==='supply')effect='采购通胀系数 '+supplyBefore.toFixed(3)+' → '+supplyMultiplier.toFixed(3)+'，锁定3个月；其它报价因素仍会变化';
    else if(id==='outreach')effect='客户关系 '+(((state.market||{}).relations)||0)+' → '+Math.min(100,(((state.market||{}).relations)||0)+4)+'，满意度 '+(((state.market||{}).satisfaction)||0)+' → '+Math.min(100,(((state.market||{}).satisfaction)||0)+2);
    else if(id==='expansion')effect='未来3次月结直营与新增订单需求 +15%；实际成交仍受库存与客户订单限制';
    else if(id==='sales')effect='销售部 '+salesStaff.length+' 人投入，本月直营与新增订单需求预计 +'+Math.round(salesBoost*100)+'%；实际成交仍受库存限制';
    else if(id==='research'&&o.project)effect='项目技术 '+o.project.tech+' → '+Math.min(100,o.project.tech+3)+'，缺陷 '+o.project.defects+' → '+Math.max(0,o.project.defects-2);
    var changed=changes.some(function(row){return id==='discount'?row.after<row.before:row.after>row.before}),project=o.project,market=state.market,
      blocked=o.monthlyFocus||o.lastFocusPeriod===state.year+'-'+state.month?'本月已经选择过重点策略':id==='pricing'&&!changed?'当前没有可上调的在售产品':id==='discount'&&!changed?'当前没有可降价的在售产品':id==='morale'&&!changed?(employees.length?'团队士气没有提升空间':'当前没有可发放补贴的员工'):id==='supply'&&o.supplyLockMonths>=3&&supplyBefore<=supplyMultiplier?'已有不少于3个月且不更贵的通胀保护，无需重复付费':id==='outreach'&&(!market||market.relations>=100&&market.satisfaction>=100)?'客户关系与满意度均已达到上限':id==='sales'&&!salesStaff.length?'请先招聘销售部员工':(id==='expansion'||id==='sales')&&!products.some(function(p){return p.status==='active'&&p.inventory>0})?'当前没有可售库存，请先补货或生产':id==='expansion'&&(!market||market.expansionMonths>0)?'市场开拓仍在执行，无需重复付费':id==='sales'&&!salesBoost?'销售团队当前无法形成有效增销':id==='research'&&(!project||project.status!=='developing')?'当前没有正常推进的自研项目':id==='research'&&researchQuote.paused?'请先配置研发团队':id==='research'&&project.tech>=100&&project.defects<=0?'项目技术与缺陷已达到目标':state.cash<cost?'现金不足，无法执行该策略':'';
    return {id:id,name:plan.name,desc:id==='morale'?'每人 '+perPerson+' 元，'+plan.desc:plan.desc,effect:effect,cost:cost,blocked:blocked,changes:changes,supplyMultiplier:supplyMultiplier,salesBoost:salesBoost,salesStaffCount:salesStaff.length};
  }
  function chooseMonthlyFocus(state,id){var preview=monthlyFocusPreview(state,id),o=state.operations;if(!preview)return {ok:false,message:'月度重点策略不存在'};if(preview.blocked)return {ok:false,message:preview.blocked};var before=focusSnapshot(state);Cash.change(state,-preview.cost,id==='research'?'研发':'经营策略');if(id==='supply'){o.supplyLockMultiplier=preview.supplyMultiplier;o.supplyLockMonths=3}else if(id==='expansion'){state.market.expansionMonths=3}else if(id==='outreach'){state.market.relations=Math.min(100,(state.market.relations||0)+4);state.market.satisfaction=Math.min(100,(state.market.satisfaction||0)+2)}else if(id==='research'){o.project.tech=Math.min(100,o.project.tech+3);o.project.defects=Math.max(0,o.project.defects-2);o.project.invested+=preview.cost}else preview.changes.forEach(function(row){if(row.after!==row.before)row.record[id==='morale'?'morale':'price']=row.after});o.monthlyFocus={id:id,name:preview.name,effect:preview.effect,cost:preview.cost,period:state.year+'年'+state.month+'月',before:before};o.lastFocusPeriod=state.year+'-'+state.month;o.history.unshift({date:o.monthlyFocus.period,text:'本月重点：'+preview.name});return {ok:true,message:'已选择“'+preview.name+'”，'+preview.effect+'；本月不能更换'}}
  function completeMonthlyFocus(state){var o=ensure(state).operations,focus=o.monthlyFocus;if(!focus)return null;var after=focusSnapshot(state);o.monthlyFocusResult={id:focus.id,name:focus.name,effect:focus.effect,cost:focus.cost,period:focus.period,completed:state.year+'年'+state.month+'月',before:focus.before,after:after};delete o.monthlyFocus;o.history.unshift({date:o.monthlyFocusResult.completed,text:'月度策略完成：'+focus.name});return '月度策略“'+focus.name+'”已完成，可查看结果复盘'}
  // 老产品的定价必须随年代上移：物料价、研发费、人工都挂年代指数，若售价锁死在发布年，
  // 通胀会把毛利一点点吃光——这才是"自研路线必然破产"的真正根因，而不是立项费本身。
  // 售价区间必须跟着年代指数一起上移，否则后期自研产品的发布价会直接越过硬编码的上限，
  // 导致"刚发布就不能调价"。区间与立项费、物料价同一口径。
  function priceBand(state,type){var def=types[type];if(!def)return null;var scaled=def.basePrice*eraIndex(state.year);return {base:def.basePrice,scaled:scaled,floor:Math.max(1,Math.round(scaled*.35)),ceiling:Math.round(scaled*3)}}
  function repriceProducts(state){
    var o=ensure(state).operations;
    o.products.forEach(function(p){
      if(p.status==='retired'||!types[p.type])return;
      if(p.pricedYear===state.year)return;
      var next=Math.round(types[p.type].basePrice*(p.priceMultiplier||1)*eraIndex(state.year)/10)*10;
      p.pricedYear=state.year;
      if(next===p.price)return;
      p.price=next;
      if(!Array.isArray(p.lifecycleHistory))p.lifecycleHistory=[];
      p.lifecycleHistory.push({date:state.year+'年'+state.month+'月',text:'随市场价位调整售价至 ¥'+next.toLocaleString()});
    });
  }
  function settleMonth(state){
    ensure(state);
    repriceProducts(state);
    var o=state.operations,notices=[],proposalNotice=settleProposalResearch(state),budget=window.CompanyGame?CompanyGame.budgetImpact(state):{research:0,production:0};
    if(proposalNotice)notices.push(proposalNotice);
    o.orders.forEach(function(purchase){if(purchase.status!=='in_transit')return;purchase.monthsLeft--;if(purchase.monthsLeft>0)return;if(!purchase.resolvedRisk&&purchase.riskRoll>=purchase.reliability){purchase.status='exception';purchase.hadException=true;purchase.issue=purchase.riskRoll%2?'交付延期':'供应缺货';var stats=o.supplierStats[purchase.supplierId];if(stats)stats.exceptions++;notices.push(purchase.id+' '+purchase.issue+'，需要处理');return}if(completeOrder(state,purchase))notices.push(materials[purchase.materialId].name+'到货 '+purchase.qty);else notices.push(purchase.id+' 到货待付尾款 ¥'+purchase.balance.toLocaleString())});
    o.orders=o.orders.filter(function(x){return x.status!=='delivered'});
    if(o.pendingLine){o.pendingLine.monthsLeft--;if(o.pendingLine.monthsLeft<=0){o.lines=o.pendingLine.target;o.capacity=o.lines*300;o.history.unshift({date:state.year+'年'+state.month+'月',text:'第 '+o.lines+' 条生产线竣工投产'});o.pendingLine=null;notices.push('新生产线竣工，本月产能提升至 '+o.capacity+' 件')}}
    if(o.project&&o.project.status==='review')notices.push('《'+o.project.name+'》等待'+(o.project.milestone==='prototype'&&!o.project.prototypeReview?'原型评审':decisionFor(o.project).title)+'决策');
    if(o.project&&o.project.status==='developing'){
      var monthly=researchMonthlyQuote(state),team=projectTeam(state);
      if(!team.factor||state.cash<monthly.total){
        // #25 研发挂起惩罚错位：暂停月累计挂起月数；连续停滞达上限自动烂尾，
        // 把惩罚对准"拖延"而非"止损"——已投入沉没、当前团队士气 -2（低于主动取消 -4）、释放唯一研发槽。
        if(!team.factor)notices.push('研发团队无人投入，项目本月暂停');
        else notices.push('研发因现金不足暂停，本月需要 ¥'+monthly.total.toLocaleString());
        var sp=o.project;sp.suspendedMonths=(Number(sp.suspendedMonths)||0)+1;
        if(sp.suspendedMonths>=RESEARCH_SUSPEND_LIMIT){
          var lost=Number(sp.invested)||0;
          team.active.forEach(function(e){e.morale=Math.max(0,e.morale-2)});
          state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+sp.name+'》因长期停滞（'+sp.suspendedMonths+' 个月）自动烂尾，累计投入 ¥'+lost.toLocaleString()+' 已沉没'});
          notices.push('《'+sp.name+'》长期停滞已自动烂尾，研发投入 ¥'+lost.toLocaleString()+' 沉没');
          state.operations.project=null;state.operations.mode='steady';
        }
      } else {
        var p=o.project;
        p.suspendedMonths=0;
        Cash.change(state, -((monthly.total)), "研发");p.invested+=monthly.total;
        // #P4 骨干流失冻结：progressFreeze>0 时本月不推进度、不加维度（钱照扣——团队还在磨合）；
        // coachLapseMonths 同步递减，导师辅导在 talent 层读取该字段决定增益是否归零。
        if(Number(p.progressFreeze)>0){
          p.progressFreeze=(Number(p.progressFreeze)||0)-1;
          if(Number(p.coachLapseMonths)>0)p.coachLapseMonths=(Number(p.coachLapseMonths)||0)-1;
          notices.push('《'+p.name+'》受骨干离职影响，本月进度冻结（剩余 '+Number(p.progressFreeze)+' 个月）');
        } else {
        if(monthly.scope){p.scopeBudgetRemaining=Math.max(0,p.scopeBudgetRemaining-monthly.scope);p.scopeBudgetPaid+=monthly.scope;p.scopeInstallmentsLeft=Math.max(0,p.scopeInstallmentsLeft-1)}
        if(p.scopeDelayMonths>0){p.scopeDelayMonths--;notices.push('《'+p.name+'》完成'+p.featureScopeName+'范围扩展，本月不增加研发进度')}
        else{
          var m=modes[o.mode],leaseBoost=((state.estate&&state.estate.leases)||[]).filter(function(x){return x.type==='rnd'&&!x.arrears}).length*.15+(window.EstateGame&&EstateGame.researchBonus?EstateGame.researchBonus(state):0),regionBoost=window.EstateGame&&EstateGame.regionEffects?EstateGame.regionEffects(state).research:1,integration=window.CompanyGame?CompanyGame.acquisitionBonus(state,'research'):0,factor=team.factor*(1+leaseBoost)*(1+integration)*regionBoost,quality=team.qualityFactor;
          p.progress=Math.min(100,p.progress+Math.round(m.progress*factor)+budget.research);
          // #P2 维度点数：均分 4 维时 = 原版手感；偏科时按权重放大 4 倍归一化（保持 4 维总和不变）。
          var _w=p.researchWeights||defaultResearchWeights(),_wt=_w.tech||0,_wc=_w.creative||0,_we=_w.experience||0,_wm=_w.completeness||0,_wd=_w.defectCtrl||0,_tw=_wt+_wc+_we+_wm||1,_sb=o.mode==='steady'?1.1:.8,_pb=o.mode==='polish'?1.1:.8;
          p.tech=Math.min(100,p.tech+Math.round(m.quality*_sb*((_wt/_tw)*4)*quality));
          p.creative=Math.min(100,p.creative+Math.round(m.quality*_pb*((_wc/_tw)*4)*quality));
          p.experience=Math.min(100,p.experience+Math.round(m.quality*0.9*((_we/_tw)*4)*quality));
          p.completeness=Math.min(100,p.completeness+Math.round(m.quality*1.2*((_wm/_tw)*4)*quality));
          p.defects=Math.max(0,p.defects+m.defects-Math.round(_wd*RESEARCH_DEFECT_CTRL_K));
          p.lastTeamEffect={date:state.year+'年'+state.month+'月',members:team.activeCount,fte:team.fte,factor:team.factor,average:team.average};
          if(p.progress>=40&&p.milestones.indexOf('prototype')<0){p.status='review';p.milestone='prototype';notices.push('《'+p.name+'》完成原型，需要你的选择')}else if(p.milestones.indexOf('prototype')>=0&&!p.marketShiftSeen&&p.progress>=48){p.status='review';p.milestone='marketShift';p.marketShiftSeen=true;notices.push('《'+p.name+'》遇到市场需求变化，需要调整研发方向')}else if(p.milestones.indexOf('marketShift')>=0&&!p.technicalIncidentSeen&&p.progress>=72){p.status='review';p.milestone='technicalIncident';p.technicalIncidentSeen=true;notices.push('《'+p.name+'》遇到研发技术瓶颈，需要决定处置方案')}else if(p.progress>=100){p.status='review';p.milestone='testing';notices.push('《'+p.name+'》进入测试验收，需要你的选择')}
        }
        }
      }
    }
    if(o.batch){o.batch.monthsLeft--;if(o.batch.monthsLeft<=0){var batch=o.batch,product=o.products.find(function(x){return x.id===batch.productId});if(product&&batch.qualityRoll<Math.max(1,batch.defectRate-budget.production)){var affected=Math.max(1,Math.ceil(batch.qty*batch.defectRate/100));o.qualityIncident={id:'Q-'+batch.id,name:batch.name,productId:batch.productId,qty:batch.qty,affected:affected,defectRate:batch.defectRate,unitLabor:types[product.type].labor,issue:batch.qualityRoll%2?'稳定性不达标':'功能异常',contacted:false};notices.push('《'+batch.name+'》发现质量异常，'+affected+' 件待处置')}else if(product){product.inventory+=batch.qty;o.productionHistory.unshift({id:batch.id,date:state.year+'年'+state.month+'月',name:batch.name,qty:batch.qty,affected:0,result:'质检合格',cost:batch.cost});notices.push('《'+batch.name+'》完成生产并质检入库 '+batch.qty+' 件')}o.batch=null}}
    recordSupplierPerformance(state);
    if(o.supplyLockMonths>0)o.supplyLockMonths--;
    // #P3 模拟技术授权：遍历在售自研产品，licenseInbound 非空且未退市时按收入×royaltyRate 计入 royalty 成本。
    // history 数组挂 state.market.licenseRoyaltyHistory（与 patentRoyaltyHistory 对称），保留最近 60 条。
    // 退市产品 status==='retired' 自动停止计费；royaltyRate 来自 product.licenseInbound.rate。
    if(state.market){if(!Array.isArray(state.market.licenseRoyaltyHistory))state.market.licenseRoyaltyHistory=[];var _lrTotal=0;o.products.forEach(function(p){if(!p||p.status==='retired'||!p.licenseInbound)return;var rate=Number(p.licenseInbound.rate);if(!Number.isFinite(rate)||rate<=0)return;var _rev=Number(p.revenue)||0,_monthsLeft=(state.months-Number(p.licenseInbound.signedMonth||state.months));if(_monthsLeft<0)return;var _royalty=Math.round(_rev*rate);if(_royalty<=0)return;_lrTotal+=_royalty});if(_lrTotal>0){Cash.change(state,-_lrTotal,'授权抽成');state.market.lastLicenseRoyalty=_lrTotal;state.market.licenseRoyaltyHistory.unshift({date:state.year+'年'+state.month+'月',amount:_lrTotal,month:state.months});if(state.market.licenseRoyaltyHistory.length>60)state.market.licenseRoyaltyHistory=state.market.licenseRoyaltyHistory.slice(0,60);notices.push('本月模拟授权抽成 ¥'+_lrTotal.toLocaleString())}}
    return notices
  }
  function settleAll(state){return settleMonth(state).concat(settleOdm(state))}
  window.OperationsGame={commercialProjectStep:commercialProjectStep,commercialSupportPreview:commercialSupportPreview,arrangeCommercialSupport:arrangeCommercialSupport,commercialProjectOffers:commercialProjectOffers,commercialProjectPreview:commercialProjectPreview,materials:materials,types:types,themes:themes,modes:modes,launchPlans:launchPlans,proposalPlans:proposalPlans,featurePlans:featurePlans,prototypePlans:prototypePlans,decisionFor:decisionFor,routes:routes,audiences:audiences,platforms:platforms,typeName:typeName,availableTypes:availableTypes,availablePlatforms:availablePlatforms,nameAvailability:nameAvailability,conceptPreview:conceptPreview,proposalResearchPreview:proposalResearchPreview,startProposalResearch:startProposalResearch,settleProposalResearch:settleProposalResearch,productStartPreview:productStartPreview,decisions:decisions,focusPlans:focusPlans,salesTeamBoost:salesTeamBoost,supplierPlans:supplierPlans,ensure:ensure,quote:quote,effectiveSupplyMultiplier:effectiveSupplyMultiplier,purchasePreview:purchasePreview,order:order,inventoryAuditPreview:inventoryAuditPreview,confirmInventoryAudit:confirmInventoryAudit,supplierDirectory:supplierDirectory,supplierPerformance:supplierPerformance,supplierPolicyPreview:supplierPolicyPreview,applySupplierPolicy:applySupplierPolicy,orderExceptionPreview:orderExceptionPreview,resolveOrderException:resolveOrderException,payablePreview:payablePreview,payOrderBalance:payOrderBalance,prepayOrderBalance:prepayOrderBalance,deferOrderPayment:deferOrderPayment,monthlyFocusPreview:monthlyFocusPreview,chooseMonthlyFocus:chooseMonthlyFocus,completeMonthlyFocus:completeMonthlyFocus,startProduct:startProduct,cancelProject:cancelProject,projectTeam:projectTeam,setProjectAllocation:setProjectAllocation,setMode:setMode,setProjectWeights:setProjectWeights,defaultResearchWeights:defaultResearchWeights,researchWeightBudget:researchWeightBudget,prototypeGatePreview:prototypeGatePreview,resolvePrototypeGate:resolvePrototypeGate,milestonePreview:milestonePreview,resolveMilestone:resolveMilestone,reviewScore:reviewScore,researchMonthlyQuote:researchMonthlyQuote,testPreview:testPreview,addTest:addTest,releasePreview:releasePreview,release:release,productionQuote:productionQuote,queueProduction:queueProduction,qualityCosts:qualityCosts,qualityContactPreview:qualityContactPreview,qualityResolutionPreview:qualityResolutionPreview,contactQualityCustomers:contactQualityCustomers,resolveQualityIncident:resolveQualityIncident,lineCost:lineCost,expandLine:expandLine,settleMonth:settleMonth};
  window.OperationsGame.commercialProjectForecast=commercialProjectForecast;
  Object.assign(window.OperationsGame,{eraIndex:eraIndex,eraAmount:eraAmount,priceBand:priceBand,repriceProducts:repriceProducts});
  Object.assign(window.OperationsGame,{commercialIncidentPreview:commercialIncidentPreview,settleCommercialIncident:settleCommercialIncident,settleCommercialProject:settleCommercialProject,commercialOverduePenalty:commercialOverduePenalty,incidentRisk:incidentRisk});
  // #P1 续作/移植：把门槛常量导出给视图层，避免 UI 候选列表与模型判定漂移。
  window.OperationsGame.sequelThresholds={minScore:SEQUEL_MIN_SCORE,minSold:SEQUEL_MIN_SOLD};
  window.OperationsGame.licenseThresholds={costFactor:LICENSE_COST_FACTOR,startProgress:LICENSE_START_PROGRESS,scoreCap:LICENSE_SCORE_CAP,royaltyRate:LICENSE_ROYALTY_RATE};
  Object.assign(window.OperationsGame,{releaseResults:releaseResults,odmCapacity:odmCapacity,odmBaseCapacity:odmBaseCapacity,odmHardCapacity:odmHardCapacity,odmDefectRate:ODM_DEFECT_RATE,odmPremium:ODM_PREMIUM,odmPremiumUrgent:ODM_PREMIUM_URGENT,baseUnitCost:odmUnitCost,laborIndex:laborIndex,odmQuote:odmQuote,orderOdm:orderOdm,settleOdm:settleOdm,settleMonth:settleAll});
})();
