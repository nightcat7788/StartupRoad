(function(){
  'use strict';
  var Cash=window.GameCash || (typeof require==='function'?require('./cash.js'):null);
  var Random=window.GameRandom || (typeof require==='function'?require('./rng.js'):null);
  // Opening windows describe simulated demand, not the invention dates of technologies.
  var commercialProjects=[
    {id:'campus',name:'高校机房建设',client:'海河大学',type:'教育',from:1984,to:1993,need:68,months:3,cost:32000,reward:98000,risk:'较低',desc:'安装计算机与教学终端，完成机房配置和使用培训。'},
    {id:'repair',name:'电子设备维修网点',client:'京海电子',type:'服务',from:1984,to:1993,need:58,months:2,cost:18000,reward:54000,risk:'中等',desc:'建立维修服务网点，完成检测设备、备件与技术支持配置。'},
    {id:'ledger',name:'门店账目电子化',client:'海淀文具商店',type:'办公',from:1984,to:1993,need:45,months:2,cost:8000,reward:32000,risk:'较低',desc:'将纸面进销存录入单机账表，培训店员并交付打印报表。'},
    {id:'training',name:'微机装机与培训',client:'中关村培训中心',type:'服务',from:1984,to:1995,need:52,months:2,cost:12000,reward:52000,risk:'较低',desc:'为单位用户组装兼容机并完成上机培训，交付操作手册。'},
    {id:'typesetting',name:'打字排版服务',client:'高校学报编辑部',type:'办公',from:1984,to:1995,need:48,months:2,cost:9000,reward:42000,risk:'较低',desc:'承接论文与讲义排版，交付激光照排清样。'},
    {id:'portal',name:'门户网站建设',client:'华星集团',type:'互联网',from:1994,to:2008,need:76,months:4,cost:45000,reward:120000,risk:'较高',desc:'建设企业信息网站，完成栏目、页面和内容发布培训。'},
    {id:'lan',name:'企业局域网改造',client:'北辰商贸',type:'网络',from:1994,to:2008,need:68,months:3,cost:36000,reward:102000,risk:'中等',desc:'铺设办公网络并配置共享打印、文件权限与网络验收。'},
    {id:'desktop-care',name:'办公电脑维护',client:'京西事务所',type:'服务',from:1994,to:2008,need:46,months:3,cost:10000,reward:50000,risk:'较低',desc:'检修办公电脑、整理文档备份并完成基础软件维护。'},
    // ── 时间线扩容（2026-09-24 史实锚定）：千年虫 / 政府上网 / 校园网 ──
    {id:'y2k-fix',name:'千年虫系统修复',client:'华星集团财务部',type:'软件',from:1998,to:2000,need:62,months:3,cost:38000,reward:128000,risk:'较高',desc:'1999 年全球千年虫恐慌：排查财务与档案系统的两位年份缺陷，逐模块修复并演练灾备。'},
    {id:'gov-online',name:'政府上网工程建站',client:'海淀街道办',type:'互联网',from:1999,to:2003,need:56,months:3,cost:30000,reward:96000,risk:'中等',desc:'1999 年政府上网工程启动：为街道办建设政务公开页，培训工作人员维护公告与信箱。'},
    {id:'campus-net',name:'高校校园网布线',client:'海河大学网络中心',type:'网络',from:1997,to:2003,need:64,months:4,cost:52000,reward:158000,risk:'中等',desc:'宿舍楼与机房综合布线，配置拨号接入与邮件服务器，交付验收文档。'},
    // ── 时间线扩容（2026-09-27）：补厚 2005-2009 中段（原仅 3 个，明显薄于其他年代）──
    {id:'cms',name:'企业内容管理建站',client:'华星集团市场部',type:'互联网',from:2004,to:2009,need:64,months:3,cost:42000,reward:126000,risk:'中等',desc:'门户落伍后企业转向自助更新，搭建内容管理系统让市场部独立发稿与归档。'},
    {id:'smb-erp',name:'中小企业进销存',client:'邻里连锁总部',type:'软件',from:2005,to:2010,need:70,months:4,cost:50000,reward:150000,risk:'中等',desc:'连锁扩张需要统一库存与会员，部署进销存一体化并培训店长对账。'},
    {id:'crm',name:'客户关系管理系统',client:'北辰商贸',type:'软件',from:2006,to:2010,need:66,months:3,cost:44000,reward:132000,risk:'中等',desc:'销售线索与售后分散，搭建 CRM 统一管理并对接呼叫中心与短信。'},
    {id:'mobile-order',name:'移动订货系统',client:'远成配送',type:'移动',from:2009,to:2014,need:78,months:4,cost:55000,reward:144000,risk:'较高',desc:'为外勤人员提供移动下单和订单同步，验证弱网络下的数据恢复。'},
    {id:'web-store',name:'网上商城建设',client:'星桥百货',type:'电商',from:2009,to:2014,need:70,months:3,cost:40000,reward:114000,risk:'中等',desc:'配置商品目录、购物流程和订单后台，完成商家操作培训。'},
    {id:'data-backup',name:'企业备份整理',client:'清源设计室',type:'服务',from:2009,to:2014,need:45,months:2,cost:12000,reward:40000,risk:'较低',desc:'梳理办公文件与设备，建立定期备份并演练数据恢复。'},
    // ── 时间线扩容：团购建站 / 微信开发 / 智慧城市 ──
    {id:'groupbuy-site',name:'团购网站搭建',client:'星桥百货电商部',type:'电商',from:2010,to:2013,need:68,months:3,cost:48000,reward:150000,risk:'较高',desc:'千团大战背景：搭建一日多团站点，对接支付与短信验证，交付运营后台。'},
    {id:'wechat-app',name:'微信公众号开发',client:'远成配送市场部',type:'移动',from:2012,to:2016,need:66,months:3,cost:44000,reward:138000,risk:'中等',desc:'微信公众平台开放后：开发订餐与查询菜单，打通会员卡与客服消息接口。'},
    {id:'smart-city',name:'智慧路灯试点',client:'城南物业管理处',type:'物联网',from:2013,to:2018,need:74,months:4,cost:62000,reward:172000,risk:'较高',desc:'智慧城市试点：园区路灯单灯控制与能耗采集，交付运维看板。'},
    {id:'iot-monitor',name:'园区设备监测',client:'城南物业',type:'物联网',from:2015,to:2022,need:80,months:4,cost:65000,reward:162000,risk:'较高',desc:'接入能耗与环境传感器，交付监测看板和异常告警流程。'},
    {id:'cloud-office',name:'云端协作迁移',client:'远成咨询',type:'云服务',from:2015,to:2022,need:72,months:3,cost:46000,reward:126000,risk:'中等',desc:'迁移团队文件，配置访问权限、协作空间和恢复演练。'},
    {id:'device-setup',name:'终端部署与培训',client:'邻里连锁',type:'服务',from:2015,to:2022,need:45,months:2,cost:14000,reward:44000,risk:'较低',desc:'部署门店终端、配置账号并培训员工完成日常业务操作。'},
    // ── 时间线扩容：移动支付改造 / 短视频代运营 / 在线教育 ──
    {id:'pay-upgrade',name:'门店扫码支付改造',client:'邻里连锁信息部',type:'支付',from:2015,to:2019,need:58,months:2,cost:36000,reward:112000,risk:'中等',desc:'移动支付普及潮：收银系统对接扫码与对账，培训店员处理退款差错。'},
    {id:'video-ops',name:'短视频账号代运营',client:'星桥百货品牌部',type:'内容',from:2018,to:2022,need:64,months:3,cost:40000,reward:126000,risk:'较高',desc:'短视频红利期：规划内容日历、拍摄门店探店系列，交付粉丝运营方案。'},
    {id:'online-edu',name:'在线课堂平台',client:'海河大学继续教育院',type:'教育',from:2020,to:2023,need:72,months:4,cost:68000,reward:188000,risk:'较高',desc:'停课不停学：搭建直播课堂与作业批改，压测并发并培训教师应急方案。'},
    {id:'knowledge-assistant',name:'企业知识助手',client:'北辰咨询',type:'智能应用',from:2023,to:null,need:82,months:4,cost:76000,reward:180000,risk:'较高',desc:'整理授权知识库，开发问答助手并验证出处、权限和错误回答。'},
    {id:'edge-inspection',name:'边缘视觉质检',client:'精工制造',type:'工业应用',from:2023,to:null,need:75,months:3,cost:54000,reward:138000,risk:'中等',desc:'部署产线视觉检测设备，完成样本标注、误报验证和人工复核流程。'},
    {id:'data-readiness',name:'企业数据整理',client:'新程服务社',type:'服务',from:2023,to:null,need:45,months:2,cost:16000,reward:48000,risk:'较低',desc:'清理重复资料、建立分类与访问权限，为后续系统升级准备数据。'},
    // ── 时间线扩容（2026-09-28 内容评审）：创业十年逐年换血 + 1996 低谷补厚 ──
    {id:'payroll-pc',name:'工资人事微机管理',client:'华北商贸集团人事科',type:'办公',from:1985,to:1988,need:52,months:3,cost:16000,reward:52000,risk:'较低',desc:'用微机替代手工工资册，录入人事档案并按月生成工资条。'},
    {id:'tech-retrieval',name:'科技情报检索服务',client:'海河大学图书馆',type:'服务',from:1986,to:1990,need:58,months:3,cost:20000,reward:64000,risk:'中等',desc:'建设期刊题录数据库，配置检索终端并培训馆员代查代检。'},
    {id:'room-power',name:'机房供电环境改造',client:'京海电子机房',type:'网络',from:1987,to:1991,need:60,months:3,cost:26000,reward:78000,risk:'中等',desc:'改造UPS与接地防雷，配置恒温恒湿与监控报警，通过机房验收。'},
    {id:'desktop-publish',name:'桌面排版印刷系统',client:'高校学报编辑部',type:'办公',from:1988,to:1992,need:64,months:3,cost:30000,reward:92000,risk:'中等',desc:'部署激光照排系统，完成字体库安装、编辑培训与出样交付。'},
    {id:'single-user-fin',name:'单机财务软件上机辅导',client:'邻里连锁总部',type:'软件',from:1990,to:1994,need:56,months:2,cost:18000,reward:58000,risk:'较低',desc:'为财务科安装单机账务软件，辅导建账、结转与报表打印。'},
    {id:'multimedia-cd',name:'多媒体光盘课件',client:'海河大学电教中心',type:'软件',from:1995,to:2001,need:62,months:3,cost:34000,reward:96000,risk:'中等',desc:'把教学讲义做成图文声像光盘，完成素材采集、交互制作与压盘交付。'},
    {id:'finance-elect',name:'财务电算化实施',client:'北辰商贸财务部',type:'软件',from:1996,to:2002,need:64,months:3,cost:36000,reward:104000,risk:'中等',desc:'手工账向电算化切换：并行运行三个月，完成科目迁移与甩账验收。'},
    // ── 时间线扩容（2026-09-28）：互联网中段换血 ──
    {id:'mail-domain',name:'企业邮件域名服务',client:'华星集团办公室',type:'互联网',from:1999,to:2004,need:60,months:2,cost:26000,reward:76000,risk:'较低',desc:'注册域名、开通企业邮箱，培训全员收发与通讯录管理。'},
    {id:'erp-lite',name:'小型 ERP 上线',client:'精工制造',type:'软件',from:2000,to:2005,need:74,months:4,cost:56000,reward:168000,risk:'较高',desc:'财务、库存、生产模块分步上线，完成主数据整理与月结并行。'},
    {id:'call-center',name:'呼叫中心工单系统',client:'邻里连锁客服部',type:'软件',from:2006,to:2011,need:66,months:3,cost:42000,reward:118000,risk:'中等',desc:'部署坐席工单与知识库，打通来电弹屏、派单与回访闭环。'},
    {id:'website-seo',name:'网站改版与搜索优化',client:'华星集团市场部',type:'互联网',from:2007,to:2008,need:62,months:2,cost:28000,reward:82000,risk:'中等',desc:'门户改版并对搜索引擎优化，重构栏目结构与关键词着陆页。'},
    {id:'voip-office',name:'IP 语音办公改造',client:'京西事务所',type:'网络',from:2008,to:2012,need:64,months:3,cost:38000,reward:112000,risk:'中等',desc:'用 IP 话机替换模拟话路，部署语音网关并完成分机割接。'},
    {id:'mini-store',name:'小程序商城搭建',client:'邻里连锁电商部',type:'互联网',from:2016,to:2021,need:68,months:3,cost:46000,reward:132000,risk:'中等',desc:'搭建小程序商城，完成会员打通、优惠券与到店自提流程。'},
    // ── 时间线扩容（2026-09-28）：2020s 收官段换血（史实锚定：远程办公/私域/信创/大模型/智能体/具身智能）──
    {id:'remote-office',name:'远程办公部署',client:'华星集团信息部',type:'网络',from:2020,to:2023,need:66,months:3,cost:52000,reward:148000,risk:'中等',desc:'为分支机构部署远程接入与视频会议，完成安全策略与全员培训。'},
    {id:'private-domain',name:'私域会员运营',client:'邻里连锁市场部',type:'互联网',from:2020,to:2024,need:60,months:2,cost:38000,reward:108000,risk:'中等',desc:'搭建企业微信私域，完成社群SOP、导购分销与复购分层运营。'},
    {id:'data-govern',name:'企业数据治理',client:'精工制造信息部',type:'软件',from:2021,to:2026,need:76,months:4,cost:78000,reward:178000,risk:'较高',desc:'盘点数据资产，建立主数据标准、质量稽核与分级授权体系。'},
    {id:'carbon-monitor',name:'园区能耗碳排监测',client:'中关村管委会',type:'工业应用',from:2021,to:null,need:72,months:4,cost:78000,reward:180000,risk:'较高',desc:'部署能耗计量与碳排核算平台，完成分项计量与披露报表。'},
    {id:'xin-chuang',name:'信创国产化迁移',client:'华北商贸集团信息部',type:'软件',from:2022,to:null,need:78,months:4,cost:78000,reward:180000,risk:'较高',desc:'办公套件与业务系统向国产平台迁移，完成适配测试与并行切换。'},
    {id:'model-safety',name:'大模型内容合规',client:'北辰咨询',type:'智能应用',from:2023,to:null,need:74,months:3,cost:64000,reward:156000,risk:'较高',desc:'为生成式应用建立内容安全评估：敏感词库、人工复核与留痕审计。'},
    {id:'agent-flow',name:'智能体流程自动化',client:'邻里连锁运营部',type:'智能应用',from:2024,to:null,need:80,months:4,cost:78000,reward:182000,risk:'较高',desc:'把客服、补货、对账流程交给智能体编排，完成异常兜底与人工接管。'},
    {id:'embodied-line',name:'具身智能产线试点',client:'精工制造',type:'工业应用',from:2025,to:null,need:82,months:4,cost:78000,reward:184000,risk:'较高',desc:'引入具身智能机器人执行上下料与巡检，完成安全围栏与人机协作验证。'},
    {id:'ai-governance',name:'AI 治理与评测',client:'中关村管委会',type:'智能应用',from:2026,to:null,need:84,months:4,cost:78000,reward:186000,risk:'较高',desc:'建立算法备案、风险评测与应急演练机制，交付年度治理报告。'}
   ];
  // 合同毛利率上限：承接商业项目的回款相对启动资金的倍数。原表普遍为 2.7—5.0 倍且几乎
  // 无失败风险，长期经营诊断显示这使商业项目成为唯一跑得赢固定成本的路线，故统一收敛。
  // 2026-09-29 审查修复：cap 按风险差异化（较低 2.5/中等 3.2/较高 4.0）。
  // 原单一 cap=3 使 1990 年全池 9 项目标回报倍数全部恰好 3.00，「选哪单」只剩 need/months 维度。
  // 2026-11-29 修复评审 B-3：cap 不再与原始合同 reward 取 max——旧写法在 1984（priceIndex=1）
  // 恒不生效，低风险档反成全池回报最高（打字排版 4.667×＞较高档上限），风险分档形同虚设。
  // 代价：1984 部分合同回款被压进档位上限（开局经济收紧），以 long-run 护栏不劣于基线为准。
  var projectMarginCaps={'较低':2.5,'中等':3.2,'较高':4},projectMarginCap=3;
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
  // P0-1 外包天花板：客户集中度惩罚。近 12 月同一客户回款占营收 >50% 后，该客户新合同报价 ×0.75
  //（"对方知道你离不开这一单"），把外包从永动机压回现金流缓冲垫。旋钮：CONCENTRATION_THRESHOLD / DISCOUNT。
  // 2026-11-29 修复评审 P2-11：注释与 UI 文案原写 ×0.85，与实际常量 .75 不一致，统一为 ×0.75。
  var CONCENTRATION_WINDOW=12,CONCENTRATION_THRESHOLD=.5,CONCENTRATION_DISCOUNT=.75;
  function clientConcentration(state,client){
    var hist=(state&&state.history||[]).filter(function(x){return x.ok&&x.reward>0&&x.client===client&&state.months-(x.monthsIndex||0)<=CONCENTRATION_WINDOW});
    var clientSum=hist.reduce(function(n,x){return n+x.reward},0);
    var total=(state&&state.history||[]).filter(function(x){return x.ok&&x.reward>0&&state.months-(x.monthsIndex||0)<=12}).reduce(function(n,x){return n+x.reward},0);
    return total>0?clientSum/total:0;
  }
  function commercialProjectOffers(state){var factor=window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(state.year):1;return commercialProjects.filter(function(p){return state.year>=p.from&&(p.to==null||state.year<=p.to)}).map(function(p){var _taken=projectTakenBy(state,p.id);var cost=Math.round(p.cost*factor/100)*100,raw=Math.round(p.reward*factor/100)*100,cap=Math.round(cost*(projectMarginCaps[p.risk]||projectMarginCap)/100)*100,reward=Math.min(raw,cap),concentration=clientConcentration(state,p.client),concentrated=concentration>CONCENTRATION_THRESHOLD;if(concentrated)reward=Math.round(reward*CONCENTRATION_DISCOUNT/100)*100;return Object.assign({},p,{takenBy:_taken||null,cost:cost,reward:reward,concentration:Math.round(concentration*100)/100,concentrated:concentrated,concentrationNote:concentrated?'近 12 月该客户占营收 '+Math.round(concentration*100)+'%，议价力下降，报价 ×0.75':''})})}
  function commercialProjectBaseStep(state,p,efficiency){if(!p||!state.staff||state.ability<=0)return 0;var factor=Number(efficiency);if(!Number.isFinite(factor)||factor<=0)factor=1;return Math.max(0,Math.min(68,Math.ceil(100/Math.max(1,p.months)*state.ability/Math.max(1,p.need)*factor*Math.min(1.5,1+.08*(state.staff-1)))))}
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
  // ── 对抗①（2026-09-24）：NPC 抢项目 ──────────────────
  // 项目市场从自助餐变竞争场：每项目每月 8%（hashText 确定性，SL 不可刷）被某 NPC
  // 对手签走——本月不可接，下月自动回到市场（甲方新一轮采购）。
  // 与大客户竞标零和不同：这里是"你犹豫的单被人拿了"的持续压力，逼玩家盯紧机会窗口。
  var POACH_PROJECT_RATE=.08;
  function projectTakenBy(state,id){
    if(!state.market||!Array.isArray(state.market.competitors)||!state.market.competitors.length)return null;
    var roll=GameRandom.hashText('proj-taken|'+id+'|'+state.months)%1000;
    if(roll>=POACH_PROJECT_RATE*1000)return null;
    var rival=state.market.competitors[GameRandom.hashText('proj-rival|'+id+'|'+state.months)%state.market.competitors.length];
    return rival&&rival.name||'竞争对手';
  }
  function commercialProjectPreview(state,id){
    var p=commercialProjectOffers(state).find(function(x){return x.id===id}),taken=p?projectTakenBy(state,id):null,_leaseBlock=window.CompanyGame&&CompanyGame.officeLeaseBlocked?CompanyGame.officeLeaseBlocked(state):'',message=!p?'该项目不在当前年代的需求范围':taken?'本月已被 '+taken+' 签下（下月甲方重新招标）':_leaseBlock?_leaseBlock:state.current?'需先完成当前项目':!state.staff?'先去人才中心招聘员工':state.ability<p.need?'团队平均能力 '+state.ability+' / '+p.need:state.cash<p.cost?'启动资金还差 ¥'+(p.cost-state.cash).toLocaleString():'',efficiency=window.CompanyGame&&CompanyGame.officeEfficiency?CompanyGame.officeEfficiency(state):1,forecast=p?commercialProjectForecast(state,p,efficiency):null;
    var forecastWarning=!message&&forecast&&!forecast.onTime?'按当前团队与办公效率预计完成 '+forecast.forecastPercent+'%，存在逾期风险；提升能力或安排外援后再承接更稳妥。':'';
    // 2026-09-24 修复：预计完成率 <85% 视为必违约合同，直接拦截承接（理性乙方不签必炸单）。
    // 由来：办公室租约到期后效率 0.82-0.85，低能力团队 2 月项目只推进 88% → 逾期 → 违约金 20% →
    // 立即再接新单再逾期，循环放血至破产（长局实测商业线 83-114 月全灭，病根不是项目毛利而是这条死亡螺旋）。
    // 85% 档位依据：外援可补 12 点，<85% 时外援也救不回（85+12=97<100 仍有缺口风险），承接无正期望。
    if(!message&&forecast&&forecast.onTime===false&&forecast.forecastPercent<85)message='按当前团队与办公效率预计完成率仅 '+forecast.forecastPercent+'%，交付风险过高，客户要求先提升交付能力';
    var cashAfter=p?state.cash-p.cost:state.cash,safetyCash=state.companyFinance&&Number(state.companyFinance.safetyCash)||0,cashWarning=!message&&cashAfter<safetyCash?'承接后现金将低于公司安全线，后续工资、租金与债务可能无法履约。':'',warning=[forecastWarning,cashWarning].filter(Boolean).join(' ');
    return {ok:!message,project:p,message:message||warning,warning:warning,cashAfter:cashAfter,safetyCash:safetyCash,cashWarning:cashWarning,efficiency:efficiency,forecast:forecast,forecastRisk:!!(forecast&&!forecast.onTime)};
  }
  var materials={
    chip:{name:'芯片组',unit:'片',suppliers:[{id:'chuangke',name:'创科科技',price:820,reliability:95,delivery:1},{id:'dongfang',name:'东方科技',price:850,reliability:98,delivery:1}]},
    display:{name:'显示模组',unit:'件',suppliers:[{id:'huaxing',name:'华星电子',price:620,reliability:98,delivery:1},{id:'lanhai',name:'蓝海电子',price:640,reliability:92,delivery:2}]},
    media:{name:'包装介质',unit:'套',suppliers:[{id:'changcheng',name:'长城机电',price:28,reliability:97,delivery:1},{id:'xinda',name:'信达实业',price:25,reliability:90,delivery:2}]}
  };
  // 分物料供应危机（2026-09-25，史实锚定）：43 年里真实发生过的单品类供应冲击。
  // 三通道：priceFactor 报价系数（该物料全供应商）/ deliveryPlus 交付延长 / reliabilityCut 异常率上升。
  // 提前 warnMonths 个月发行业预警——囤货博弈的真实价值：预警期买入 = 按当前价锁定。
  // 不豁免：供应锁价只锁 CPI（effectiveSupplyMultiplier），危机系数独立叠加，
  // 理由与关税相同——结构性压力不该被"锁价"凭空消掉。
  var supplyCrises=[
    {id:'dram-1988',material:'chip',startYear:1988,startMonth:6,months:14,priceFactor:2.2,deliveryPlus:1,reliabilityCut:15,warnMonths:2,
     title:'存储芯片合约价暴涨',story:'日本 DRAM 厂商收紧合约供应，内存价格一年内翻倍'},
    {id:'display-1999',material:'display',startYear:1999,startMonth:7,months:4,priceFactor:1.5,deliveryPlus:2,reliabilityCut:20,warnMonths:1,
     title:'显示模组供应紧张',story:'亚洲供应商产能调整，显示模组交付周期显著拉长'},
    {id:'gfc-2008',material:'media',startYear:2008,startMonth:9,months:8,priceFactor:0.6,deliveryPlus:0,reliabilityCut:0,warnMonths:0,
     title:'金融危机物料跌价',story:'全球需求骤降，包装介质等外围物料价格走低（利好）'},
    {id:'hdd-2011',material:'chip',startYear:2011,startMonth:10,months:9,priceFactor:1.9,deliveryPlus:2,reliabilityCut:18,warnMonths:1,
     title:'硬盘与主控芯片缺货',story:'东南亚洪灾冲击硬盘产能，主控芯片连带短缺'},
    {id:'panel-2016',material:'display',startYear:2016,startMonth:3,months:11,priceFactor:1.7,deliveryPlus:1,reliabilityCut:10,warnMonths:2,
     title:'面板价格上行周期',story:'面板厂产能整合，显示模组进入涨价周期'},
    {id:'tariff-2018',material:'chip',startYear:2018,startMonth:7,months:14,priceFactor:1.4,deliveryPlus:1,reliabilityCut:8,warnMonths:2,
     title:'进口元器件加价',story:'贸易摩擦推高进口芯片与元器件成本'},
    {id:'chip-2020',material:'chip',startYear:2020,startMonth:9,months:16,priceFactor:2.0,deliveryPlus:2,reliabilityCut:22,warnMonths:2,
     title:'全球缺芯潮',story:'汽车与消费电子抢产能，芯片交期一再延长'}
  ];
  function crisisSerial(year,month){return Number(year)*12+Number(month)-1}
  // 当前生效的危机（含进行中与本月到期），纯读。
  function activeSupplyCrisis(state,materialId){
    var now=crisisSerial(state.year,state.month),list=[];
    (supplyCrises||[]).forEach(function(c){
      if(c.material!==materialId)return;
      var start=crisisSerial(c.startYear,c.startMonth),end=start+c.months;
      if(now>=start&&now<end)list.push(c);
    });
    return list;
  }
  // 预警中的危机（未生效但已进入预警窗口），纯读。
  function warningSupplyCrisis(state,materialId){
    var now=crisisSerial(state.year,state.month),list=[];
    (supplyCrises||[]).forEach(function(c){
      if(c.material!==materialId||!c.warnMonths)return;
      var start=crisisSerial(c.startYear,c.startMonth);
      if(now>=start-c.warnMonths&&now<start)list.push(c);
    });
    return list;
  }
  // 危机综合系数（quote 唯一出口用），纯读。
  function supplyCrisisFactor(state,materialId){
    var cs=activeSupplyCrisis(state,materialId),price=1,delivery=0,reliability=0;
    cs.forEach(function(c){price*=c.priceFactor;delivery=Math.max(delivery,c.deliveryPlus);reliability=Math.max(reliability,c.reliabilityCut)});
    return {crises:cs,priceFactor:price,deliveryPlus:delivery,reliabilityCut:reliability}
  }
  // 五轨分化（2026-09-24）：按"形态 + 平台"细分，软件不拆；硬件拆 PC 硬件 / 游戏硬件；
  // 游戏拆 PC 游戏 / 游戏机游戏。`hardware` / `game` 两个旧 key 通过 alias 指向 PC 路径
  // （hydrate() 会把老存档的 type=hardware 映射到 hardware-pc，type=game 映射到 game-pc）。
  // 数值档位先沿用三轨 basePrice，按 long-run-balance 探针校准后再细调。
  var LEGACY_TYPE={hardware:'hardware-pc',game:'game-pc'};
var types={
    software:{name:'办公软件',eras:[{from:1984,name:'办公软件'},{from:1994,name:'网络与办公软件'},{from:2009,name:'移动与企业软件'},{from:2015,name:'云服务软件'},{from:2023,name:'生成式 AI 应用'}],basePrice:1100,labor:18,bom:{media:1}},
    'hardware-pc':{name:'兼容机硬件',eras:[{from:1984,name:'兼容机硬件'},{from:1994,name:'多媒体电脑'},{from:2009,name:'智能终端'},{from:2015,name:'物联网设备'},{from:2023,name:'AI 智能终端'}],basePrice:3800,labor:120,bom:{chip:1,display:1}},
    'hardware-game':{name:'游戏机硬件',eras:[{from:1984,name:'街机主板'},{from:1989,name:'家用游戏机'},{from:2001,name:'掌上游戏机'},{from:2012,name:'体感与体感外设'},{from:2020,name:'VR 与混合现实'}],basePrice:2400,labor:110,bom:{chip:1,display:1}},
    'game-pc':{name:'电脑游戏',eras:[{from:1984,name:'电脑游戏'},{from:1994,name:'光盘电脑游戏'},{from:2009,name:'网络与电脑游戏'},{from:2015,name:'云电脑游戏'},{from:2023,name:'AI 电脑游戏'}],basePrice:1500,labor:40,bom:{media:1}},
    'game-gameconsole':{name:'游戏机游戏',eras:[{from:1984,name:'街机游戏'},{from:1989,name:'卡带游戏'},{from:1994,name:'光盘游戏'},{from:2001,name:'掌机与便携游戏'},{from:2015,name:'在线服务与下载版'},{from:2023,name:'AI 互动游戏'}],basePrice:1500,labor:40,bom:{media:1}}
  };
  // 四条玩家产品线（2026-11-18）：内部五轨不变，只重新组织立项分类。
  var productLines={
    software:{name:'软件',types:['software'],dimensions:'功能 / 易用 / 稳定 / 完成度'},
    hardware:{name:'硬件',types:['hardware-pc'],dimensions:'技术 / 可靠 / 体验 / 完成度'},
    game:{name:'游戏',types:['game-pc','game-gameconsole'],dimensions:'玩法 / 创意 / 表现 / 完成度'},
    console:{name:'游戏机',types:['hardware-game'],dimensions:'技术 / 成本 / 体验 / 生态'}
  };
  function productLineOf(type){type=type==='hardware'?'hardware-pc':type==='game'?'game-pc':type;var id=Object.keys(productLines).find(function(k){return productLines[k].types.indexOf(type)>=0});return id||'software'}
  function productLineGroups(state){var available=availableTypes(state);return Object.keys(productLines).map(function(id){var line=productLines[id];return {id:id,name:line.name,dimensions:line.dimensions,types:line.types.map(function(t){return available.find(function(x){return x.id===t})}).filter(Boolean)}})}
  // 游戏“类型 × 内容 × 平台”中的内容层。题材长青，不借年代强行淘汰；平台另行处理。
  var gameContents={
    fantasy:{name:'奇幻幻想',from:1984,fit:{business:-3,consumer:3,professional:2}},
    history:{name:'历史文化',from:1984,fit:{business:1,consumer:0,professional:3}},
    city:{name:'城市生活',from:1984,fit:{business:0,consumer:3,professional:0}},
    business:{name:'商业经营',from:1984,fit:{business:4,consumer:-2,professional:3}},
    sports:{name:'体育运动',from:1984,fit:{business:-2,consumer:4,professional:0}},
    animals:{name:'动物宠物',from:1984,fit:{business:-2,consumer:4,professional:-2}},
    campus:{name:'校园成长',from:1986,fit:{business:0,consumer:3,professional:-1}},
    detective:{name:'侦探悬疑',from:1986,fit:{business:-2,consumer:2,professional:4}},
    scifi:{name:'科幻太空',from:1986,fit:{business:-2,consumer:2,professional:4}},
    war:{name:'战争策略',from:1986,fit:{business:0,consumer:0,professional:5}},
    culture:{name:'艺术文化',from:1988,fit:{business:0,consumer:2,professional:3}},
    family:{name:'家庭日常',from:1989,fit:{business:-2,consumer:5,professional:-2}}
  };
  function availableGameContents(state,type){if(productLineOf(type)!=='game')return [];var year=Number(state&&state.year)||1984;return Object.keys(gameContents).map(function(id){var c=gameContents[id];return {id:id,name:c.name,from:c.from,unlocked:year>=c.from,reason:year<c.from?'需到 '+c.from+' 年后才可研发':''}})}
  function gameContentFor(type,id,year){if(productLineOf(type)!=='game')return null;var y=Number(year)||1984,requested=gameContents[id];if(requested&&y>=requested.from)return requested;var first=Object.keys(gameContents).map(function(k){return gameContents[k]}).filter(function(c){return y>=c.from})[0];return first||gameContents.fantasy}
  // 注：products.type 字段迁移由 hydrate() 完成，这里只兜底运行时引用。
  // 2026-09-26 修 bug：普通赋值会把这两个 key 变成可枚举属性，令
  // Object.keys(types) 由 5 涨到 7 —— 产品类别下拉里「兼容机硬件」「电脑游戏」
  // 各重复一次（两项 value 不同却指向同一配置，玩家无从分辨）。改为不可枚举：
  // 读取兜底照旧生效，但不再进入任何基于 Object.keys 的枚举（下拉/选项表）。
  if(!Object.getOwnPropertyDescriptor(types,'hardware'))Object.defineProperty(types,'hardware',{value:types['hardware-pc'],enumerable:false,writable:false,configurable:true});
  if(!Object.getOwnPropertyDescriptor(types,'game'))Object.defineProperty(types,'game',{value:types['game-pc'],enumerable:false,writable:false,configurable:true});
  // 三轨分化（2026-09-22）：软件 / 硬件 / 游戏 不再只是"同一条研发管的三种皮肤"。
  // 资料依据：①老版本 数值设计文档-M0.11.md `selfCostRate` = 软件 .10 / 游戏 .15 / 游戏机 .42 / 硬件 .55；
  //          ②老版本 SELF_RESEARCH_PLAN.md §4「品类的重点差异」表（主要开发难点 / 主要商业约束）；
  //          ③老版本 细化设计文档 §56 经营牌照（软件许可 1989 ¥3万 / 硬件资质 1994 ¥5万，阶段二接入）；
  //          ④1996 原作《中关村启示录》科研所所长特长「软件开发 / 硬件开发」与"贸→工→技"路线。
  // copyCostRate = **单件成本占当前售价的下限**（复制 / 介质 / 版税），不是毛利率目标：
  //   硬件给 null —— 硬件成本就该由 BOM 与人工主导，走到哪儿算哪儿；
  //   软件/游戏给老版本原值 —— 早年 laborIndex≈1 时 BOM+人工只有售价的 4%~5%，
  //   等于"复制不要钱"，底价把它托回 10% / 15%。2026 年 laborIndex≈74 后底价自动不再生效。
  // lifeMonths / decayPerMonth / afterSalesRate：阶段一仅用于档案与预计生命周期展示，结算接入见阶段二。
  var trackProfiles={
    software:{id:'software',name:'软件开发',tagline:'一套代码，可以卖很多份',
      keyDim:'experience',keyDimName:'体验',
      copyCostRate:.10,lifeMonths:96,decayPerMonth:.004,afterSalesRate:0,
      tooling:'介质与授权',devHard:'功能适配、可用性与环境兼容',bizHard:'获客、渠道与长期维护',
      cert:{year:1989,fee:30000,name:'软件经营许可'},
      summary:'前置研发贵、复制几乎不要钱。首版就要押对工作流，靠版本维护把一款卖很多年。'},
    hardware:{id:'hardware',name:'硬件开发',tagline:'每卖出一台，都要先买齐物料',
      keyDim:'tech',keyDimName:'技术',
      copyCostRate:null,lifeMonths:60,decayPerMonth:.008,afterSalesRate:.015,
      tooling:'物料与产线',devHard:'性能、可靠性与试产',bizHard:'BOM、良率、库存与售后',
      cert:{year:1994,fee:50000,name:'硬件生产资质'},
      summary:'毛利被物料锁死，走量才能摊掉试产与模具。卖出去之后还要为返修付钱。'},
    game:{id:'game',name:'游戏开发',tagline:'首发四个月，决定这一作能走多远',
      keyDim:'creative',keyDimName:'创意',
      copyCostRate:.15,lifeMonths:36,decayPerMonth:.014,afterSalesRate:0,
      tooling:'内容与表现',devHard:'可玩性、内容量与体验',bizHard:'热度窗口、平台覆盖与同档竞争',
      cert:null,
      summary:'生命周期短、衰减快。首发热度窗口一过就靠口碑与续作，不适合当长期现金牛。'},
    'hardware-pc':{id:'hardware-pc',name:'PC 硬件开发',tagline:'每卖出一台，都要先买齐物料',
      keyDim:'tech',keyDimName:'技术',
      copyCostRate:null,lifeMonths:60,decayPerMonth:.008,afterSalesRate:.015,
      tooling:'物料与产线',devHard:'性能、可靠性与试产',bizHard:'BOM、良率、库存与售后',
      cert:{year:1994,fee:50000,name:'硬件生产资质'},
      summary:'毛利被物料锁死，走量才能摊掉试产与模具。卖出去之后还要为返修付钱。'},
    'hardware-game':{id:'hardware-game',name:'游戏机硬件',tagline:'跟着主机平台迭代节奏',
      keyDim:'tech',keyDimName:'技术',
      copyCostRate:null,lifeMonths:72,decayPerMonth:.006,afterSalesRate:.012,
      tooling:'模具与产线',devHard:'性能、兼容性、与平台 SDK 接入',bizHard:'平台代际切换、生态窗口',
      cert:{year:1989,fee:35000,name:'游戏机生产资质'},
      summary:'生命周期跟着平台走，平台换代时自家产品也会过时；量产前需对 NPC 主机平台做适配。'},
    'game-pc':{id:'game-pc',name:'PC 游戏开发',tagline:'一台电脑就是一座街机',
      keyDim:'creative',keyDimName:'创意',
      copyCostRate:.15,lifeMonths:36,decayPerMonth:.014,afterSalesRate:0,
      tooling:'内容与表现',devHard:'可玩性、内容量与体验',bizHard:'热度窗口、平台覆盖与同档竞争',
      cert:null,
      summary:'生命周期短、衰减快。首发热度窗口一过就靠口碑与续作，不适合当长期现金牛。'},
    'game-gameconsole':{id:'game-gameconsole',name:'游戏机游戏',tagline:'锁平台、吃主机销量',
      keyDim:'creative',keyDimName:'创意',
      copyCostRate:.15,lifeMonths:48,decayPerMonth:.012,afterSalesRate:0,
      tooling:'内容与平台认证',devHard:'平台 SDK、玩法与内容',bizHard:'锁主机销量、生态代际更替',
      cert:null,
      summary:'锁在 NPC 主机平台才有销量；主机换代时游戏价值下降，但老用户黏性略高于 PC 游戏。'}
  };
  // 老 key 别名——确保 trackProfile(type) 兼容老存档的 type=hardware / type=game
  trackProfiles.hardware=trackProfiles['hardware-pc'];
  trackProfiles.game=trackProfiles['game-pc'];
  function trackProfile(type){return trackProfiles[type]||trackProfiles.software}
  // P2-5 分轨关键维度加成：同一个四维总分下，硬件靠技术、软件靠体验、游戏靠创意，需求应当不同。
  // 取 keyDim 相对四维均值的偏离，映射到 [-3, +6] 的 marketFit 加成——
  // 只奖励"长在自己赛道的关键维度上"，不惩罚偏低太多（下限 -3 是为了防止全能堆料无脑最优）。
  var TRACK_FIT_GAIN=.25,TRACK_FIT_MIN=-3,TRACK_FIT_MAX=6;
  // 阶段三 软件版本维护：仅 software 赛道可主动维护。维护 = 花费 1 个月研发月费 + 占用研发团队一个月，
  // 效果 = 需求 +8% + 生命周期 +12 月（叠加在 lifecycleBonusMonths 上），最多 3 次。
  // 不抢团队版本：占团队期间禁止启动新研发项目，下月可恢复。
  var MAINTENANCE_MAX=3,MAINTENANCE_DEMAND_BOOST=.08,MAINTENANCE_PRIME_BONUS=12;
  function maintainProductPreview(state,productId){
    ensure(state);
    var o=state.operations||{},products=o.products||[];
    var product=products.find(function(p){return p.id===productId});
    if(!product)return {ok:false,message:'产品不存在'};
    if(product.status==='retired')return {ok:false,message:'已退市产品不能再维护'};
    if(product.status==='obsolete')return {ok:false,message:'该产品已因品类过时停产，维护也救不回时代——请规划迭代新品'};
    var prof=trackProfiles[product.type];
    if(!prof||prof.id!=='software')return {ok:false,message:'版本维护仅限软件赛道'};
    var used=Number(product.maintenanceCount)||0;
    if(used>=MAINTENANCE_MAX)return {ok:false,message:'已达维护次数上限（'+MAINTENANCE_MAX+' 次）'};
    if(o.project)return {ok:false,message:'研发团队正忙于新项目，请先完成当前项目'};
    if(state.market&&(state.market.maintenanceJobs||[]).some(function(x){return x.productId===productId}))return {ok:false,message:'该产品已有维护或重构任务'};
    var team=projectTeam(state);
    if(!team.factor&&o.project)return {ok:false,message:'研发团队当前无人可用'};
    var fee=eraAmount(10000,state.year),debt=Math.max(0,Number(product.techDebt)||0);
    var safety=state.companyFinance&&state.companyFinance.safetyCash||0;
    if(state.cash-fee<safety)return {ok:false,message:'支付维护费后现金将低于安全线'};
    return {ok:true,message:'可维护',product:product,cost:fee,afterCash:state.cash-fee,months:1,
      demandBoost:MAINTENANCE_DEMAND_BOOST,primeBonusMonths:MAINTENANCE_PRIME_BONUS,
      techDebtBefore:debt,techDebtAfter:Math.max(0,debt-12),used:used,remaining:MAINTENANCE_MAX-used};
  }
  function maintainProduct(state,productId){
    var q=maintainProductPreview(state,productId);
    if(!q.ok)return q;
    var product=q.product;
    if(window.MarketGame)MarketGame.ensure(state);
    Cash.change(state, -q.cost, '软件版本维护');
    state.market.maintenanceJobs.push({productId:product.id,productName:product.name,kind:'version',monthsLeft:1,totalMonths:1});
    state.operations.history=state.operations.history||[];
    state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+product.name+'》启动第 '+(q.used+1)+' 次版本维护，预计 1 个月完成'});
    return {ok:true,message:'《'+product.name+'》版本维护已排期，下月完成后降低技术债并延长生命周期',preview:q};
  }
  function refactorProductPreview(state,productId){
    ensure(state);
    var o=state.operations||{},product=(o.products||[]).find(function(p){return p.id===productId});
    if(!product)return {ok:false,message:'产品不存在'};
    if(product.type!=='software')return {ok:false,message:'重构仅限软件产品'};
    if(product.status==='retired')return {ok:false,message:'已退市产品不能重构'};
    if(product.status==='obsolete')return {ok:false,message:'过时产品不能通过重构恢复，请规划迭代新品'};
    var debt=Math.max(0,Number(product.techDebt)||0);
    if(debt<40)return {ok:false,message:'技术债低于 40，无需投入重构'};
    if(o.project)return {ok:false,message:'研发团队正忙于新项目，请先完成当前项目'};
    if(state.market&&(state.market.maintenanceJobs||[]).some(function(x){return x.productId===productId}))return {ok:false,message:'该产品已有维护或重构任务'};
    var count=Math.max(0,Number(product.refactorCount)||0),cost=Math.round(eraAmount(30000,state.year)*(1+count*.5)/10)*10;
    var safety=state.companyFinance&&state.companyFinance.safetyCash||0;
    if(state.cash-cost<safety)return {ok:false,message:'支付重构费用后现金将低于安全线'};
    return {ok:true,message:'可重构',product:product,cost:cost,afterCash:state.cash-cost,months:2,count:count,
      techDebtBefore:debt,techDebtAfter:Math.max(0,debt-45),defectsBefore:Math.max(0,Number(product.defects)||0),defectsAfter:Math.max(0,(Number(product.defects)||0)-3),
      fitBefore:Number(product.marketFit)||100,fitAfter:Math.min(130,(Number(product.marketFit)||100)+4)};
  }
  function refactorProduct(state,productId){
    var q=refactorProductPreview(state,productId);if(!q.ok)return q;
    var product=q.product;if(window.MarketGame)MarketGame.ensure(state);
    Cash.change(state,-q.cost,'软件产品重构');
    state.market.maintenanceJobs.push({productId:product.id,productName:product.name,kind:'refactor',monthsLeft:2,totalMonths:2});
    state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+product.name+'》启动第 '+(q.count+1)+' 次产品重构，预计 2 个月完成'});
    return {ok:true,message:'《'+product.name+'》重构已排期，完成后技术债 -45、缺陷 -3、市场契合 +4',preview:q};
  }
  function trackFitBonus(p){
    if(!p)return 0;
    var prof=trackProfile(p.type),dims=['tech','creative','experience','completeness'],
        avg=dims.reduce(function(n,k){return n+(Number(p[k])||0)},0)/dims.length,
        v=Number(p[prof.keyDim])||0;
    return Math.max(TRACK_FIT_MIN,Math.min(TRACK_FIT_MAX,Math.round((v-avg)*TRACK_FIT_GAIN)));
  }
  // 阶段一：预计生命周期只做档案展示与"现在处在哪个阶段"的提示，不参与退市判定与需求计算。
  // 阶段二再把它接到 channelSaleQuote 的衰减项与硬件售后计提上（需要重新跑长局护栏）。
  // P2-3 经营牌照（老版本 细化设计文档 §56 / 数值设计文档 LICENSES）：
  // 软件经营许可 1989+ ¥3万、硬件生产资质 1994+ ¥5万、进出口权 1996+ ¥15万（进出口权不属自研，暂不引入）。
  // **设计取舍：不硬阻断立项。** 硬门槛会让长局里"买不起牌照的那几年"整条自研路线直接断掉，
  // 存活路线数会塌（护栏 ≥2）。改成"首次进入该赛道必须一次性买断"——钱本身就是门槛，
  // 且 1984 年名义 ¥5万 在早年是一笔真金白银，足以复刻原作"先贸工、后技"的节奏压力。
  // 买断后永久有效，写入 state.operations.certs[type]；老存档缺字段视为未办理。
  // P2-4 赛道经验 Lv.1–5（老版本 SELF_RESEARCH.md 第 12 条：每款上市作品积累同品类经验，最高 Lv.5；
  // 在岗负责人能力 +2、忠诚 +2，均有原属性上限）。
  // 收敛说明：①负责人涨幅先给 +1（TRACK_EXP_LEADER_GAIN），跑长局护栏后再决定是否回调到 +2；
  // ②有效作品门槛 TRACK_EXP_MIN_SCORE=40（评审 40/100）——低于这条线的作品不计入经验，
  //   否则"发一堆垃圾作品刷级"就是最优解（老版本评审 #10 明确要防的）。
  // 经验只做**加法**：契合度 +Lv、立项费 -3%/Lv。不扣钱、不减工期，对护栏的冲击方向是正面的。
  var TRACK_EXP_MAX_LEVEL=5,TRACK_EXP_MIN_SCORE=40,TRACK_EXP_LEADER_GAIN=1,TRACK_EXP_COST_DISCOUNT=.03,TRACK_EXP_SPEED_BONUS=.04;
  function trackExpState(state){var o=ensure(state).operations;if(!o.trackExp||typeof o.trackExp!=='object')o.trackExp={};return o.trackExp}
  function trackExpOf(state,type){
    var e=trackExpState(state),row=e[type]||(e[type]={count:0,best:0,total:0,ids:[]}),level=Math.min(TRACK_EXP_MAX_LEVEL,row.count||0);
    return {type:type,track:(trackProfile(type)||{}).name||'',count:row.count||0,total:row.total||0,best:row.best||0,
      level:level,max:TRACK_EXP_MAX_LEVEL,minScore:TRACK_EXP_MIN_SCORE,
      costDiscount:Math.round(level*TRACK_EXP_COST_DISCOUNT*100)/100};
  }
  function trackExpLevel(state,type){return trackExpOf(state,type).level}

  // 代理→自研联动（2026-09-27）：代理同赛道产品积累的行业认知反哺自研。
  // 纯读派生：统计 state.market.agencies 中已完成交付（有销量）的同赛道代理，
  // 每条 +1 分上限 +5（够指导决策但不替代研发经验）。映射按代理 type 品类归到 5 赛道。
  var AGENCY_TRACK_MAP={};
  [['software',['基础软件','办公软件','安全软件','企业软件','教育软件','互联网软件','移动软件','云服务','行业软件','金融科技','开发工具','生成式 AI']],
   ['hardware-pc',['个人电脑','电脑配件','办公设备','办公电子','通信设备','通信终端','企业设备','存储设备','中文处理硬件','智能硬件','物联网','智能计算','机器人']],
   ['hardware-game',['游戏主机']],
   ['game-pc',['电子游戏']],
   ['game-gameconsole',['电子游戏','游戏主机']]].forEach(function(pair){pair[1].forEach(function(t){AGENCY_TRACK_MAP[t]=AGENCY_TRACK_MAP[t]||[];AGENCY_TRACK_MAP[t].push(pair[0])})});
  function agencyInsightLevel(state,type){
    if(!state||!state.market||!Array.isArray(state.market.agencies))return 0;
    var count=0;
    state.market.agencies.forEach(function(a){
      var offer=a;
      var tracks=AGENCY_TRACK_MAP[a.type]||[];
      if(tracks.indexOf(type)>=0&&(Number(a.sold)||0)>0)count++;
    });
    return Math.min(5,count);
  }
  // 研发月报（2026-09-23）：研发期最长要熬十几个月，以前玩家每个月只能看到一根进度条涨，
  // 中间发生了什么全靠猜。月报把"这个月钱花在哪、哪一维涨了、谁的贡献最大"写成一条可读记录。
  // **纯记录层**：不改任何经济数值，只写 project.reports（最近 12 条，存档膨胀可控）。
  // ── V2 自研深化（2026-12-01）：中关村时代标杆配方（18 组）+ 研发图鉴 + 主创专长倍率 + 双层研发事件 ──
  var benchmarkCombos=[
    {id:'zgc_wps_office',name:'桌面文字处理标杆',era:'1984—2004',from:1984,type:'software',theme:'documents',platform:'desktop',note:'一代中关村程序员用汇编与 C 写出的中文办公传奇，让国产办公软件走进千家万户。'},
    {id:'zgc_pc_workhorse',name:'电子一条街装机王',era:'1984 起',from:1984,type:'hardware-pc',theme:'office',platform:'desktop',note:'稳定可靠、性价比出众的国产兼容整机代表，支撑起电子一条街的黄金年代。'},
    {id:'zgc_accounting_suite',name:'电算化财务中枢',era:'1984—2012',from:1984,type:'software',theme:'finance',audience:'business',platform:'desktop',note:'推动全国企事业单位告别算盘与手工账本的财务电算化底座。'},
    {id:'zgc_dtp_design',name:'激光照排与桌面出版',era:'1984—2005',from:1984,type:'software',theme:'design',audience:'professional',platform:'desktop',note:'重塑报社、出版社与图文行业的中文排版出版生态。'},
    {id:'zgc_hanzi_card',name:'中文汉卡先驱',era:'1985—2002',from:1985,type:'hardware-pc',theme:'hanzi',platform:'desktop',note:'让英文微机流利显示与输入汉字，拉开中关村自主硬件创新的大幕。'},
    {id:'zgc_edu_learner',name:'家庭学习机启蒙',era:'1986—2000',from:1986,type:'hardware-pc',theme:'learner',audience:'consumer',platform:'desktop',note:'乘「计算机普及从娃娃抓起」浪潮，成为一代家庭的第一台启蒙设备。'},
    {id:'zgc_console_flagship',name:'客厅娱乐主机标杆',era:'1989 起',from:1989,type:'hardware-game',theme:'console',platform:'terminal',note:'以扎实硬件与护航独占阵容奠定自有客厅娱乐平台地位。'},
    {id:'zgc_enterprise_erp',name:'政企信息化底座',era:'1990 起',from:1990,type:'software',theme:'industry',audience:'business',note:'从进销存到大型行业管理套件的政企级长青软件。'},
    {id:'zgc_wuxia_rpg',name:'东方武侠单机传奇',era:'1994 起',from:1994,type:'game-pc',theme:'rpg',content:'history',note:'江湖儿女、原声配乐与国产单机黄金年代的集体记忆。'},
    {id:'zgc_net_gateway',name:'拨号与宽带冲浪引擎',era:'1996 起',from:1996,type:'hardware-pc',theme:'netdevice',note:'把家庭、高校与网吧接入中国互联网大潮的关键网络设备。'},
    {id:'zgc_antivirus_guard',name:'装机必备安全卫士',era:'1997 起',from:1997,type:'software',theme:'security',platform:'desktop',note:'伴随互联网普及守住亿万台电脑的第一道安全防线。'},
    {id:'zgc_cybercafe_mmo',name:'网吧百人同屏热潮',era:'2001—2013',from:2001,type:'game-pc',theme:'online',platform:'web',note:'点燃 2000 年代中国网吧与点卡经济的现象级联机大作。'},
    {id:'zgc_handheld_fun',name:'随身掌机热潮',era:'2001 起',from:2001,type:'hardware-game',theme:'handheld',audience:'consumer',note:'把主机级游戏乐趣装进口袋的便携娱乐利器。'},
    {id:'zgc_mobile_wave',name:'移动互联超级入口',era:'2009 起',from:2009,type:'software',theme:'mobile',platform:'mobile',note:'借 3G/4G 智能手机换机潮引爆大众日常高频使用的移动产品。'},
    {id:'zgc_smart_geek',name:'中关村智能硬件新物种',era:'2013 起',from:2013,type:'hardware-pc',theme:'smartdevice',audience:'consumer',note:'软硬结合、生态互联引领消费电子新一轮换代浪潮。'},
    {id:'zgc_esports_arena',name:'国民电竞竞技场',era:'2013 起',from:2013,type:'game-pc',theme:'esports',audience:'consumer',note:'以高观赏性与公平竞技驱动的长青赛事级联机作品。'},
    {id:'zgc_cloud_platform',name:'企业上云协同底座',era:'2013 起',from:2013,type:'software',theme:'cloud',platform:'cloud',note:'以弹性高可用云架构重构政企数字化交付方式。'},
    {id:'zgc_ai_brain',name:'中关村智脑应用',era:'2022 起',from:2022,type:'software',theme:'aiapp',platform:'cloud',note:'大模型时代以行业真实落地领跑的新一代智能工作台。'}
  ];
  var COMBO_FIT_BONUS=8,COMBO_SCORE_BONUS=3;
  function discoveredComboSet(state){
    var list=(state&&state.operations&&Array.isArray(state.operations.discoveredCombos))?state.operations.discoveredCombos:[];
    return list;
  }
  function matchBenchmarkCombo(type,theme,content,platform,audience,state){
    var resolved=LEGACY_TYPE[type]||type;
    var hit=benchmarkCombos.find(function(c){
      if(c.type!==resolved||c.theme!==theme)return false;
      if(c.content&&c.content!==content)return false;
      if(c.platform&&c.platform!==platform)return false;
      if(c.audience&&c.audience!==audience)return false;
      return true;
    });
    if(!hit)return null;
    var discovered=discoveredComboSet(state).indexOf(hit.id)>=0;
    return {id:hit.id,name:hit.name,era:hit.era,from:hit.from,note:hit.note,discovered:discovered,
      displayName:discovered?hit.name:'待验证的时代标杆构想',fitBonus:COMBO_FIT_BONUS,scoreBonus:COMBO_SCORE_BONUS};
  }
  function comboCodex(state){
    var found=discoveredComboSet(state),year=Number(state&&state.year)||1984;
    return benchmarkCombos.map(function(c){
      var unlocked=found.indexOf(c.id)>=0;
      return {id:c.id,name:unlocked?c.name:'？？？',realName:c.name,era:c.era,from:c.from,available:year>=c.from,
        type:c.type,typeName:typeName(c.type,year),theme:c.theme,themeName:(themes[c.type]&&themes[c.type][c.theme])||c.theme,
        hint:typeName(c.type,year)+' · '+((themes[c.type]&&themes[c.type][c.theme])||c.theme)+(c.content&&gameContents[c.content]?' × '+gameContents[c.content].name:'')+(c.platform&&platforms[c.platform]?' · '+platforms[c.platform]:'')+(c.audience&&audiences[c.audience]?' · '+audiences[c.audience]:''),
        note:unlocked?c.note:('预计 '+c.era+' 可探索的'+typeName(c.type,year)+'时代标杆方向'),discovered:unlocked};
    });
  }
  var studioEventDefs={
    software:[
      {id:'sw_univ_lab',title:'高校实验室算法协作',desc:'海淀高校实验室愿与团队共建核心模块，但需承担一笔联合研发经费。',options:[
        {id:'collab',name:'联合攻关共建模块',cost:8000,desc:'借助院所功底突破关键技术',effects:{tech:7,completeness:4}},
        {id:'solo',name:'独立自研保完整产权',cost:0,desc:'沿既定架构稳步收口并压低缺陷',effects:{defects:-2,progress:4}}
      ]},
      {id:'sw_enterprise_pilot',title:'政企老客户抢先试用',desc:'一家海淀政企客户愿意提供真实业务单据参与内测，反馈极其直接。',options:[
        {id:'onsite',name:'派骨干驻场打磨工作流',cost:6000,desc:'围绕真实业务大幅提升体验与契合',effects:{experience:7,marketFit:5}},
        {id:'remote',name:'收集书面清单线上微调',cost:0,desc:'控费保进度，顺带小幅优化体验',effects:{experience:3,progress:4}}
      ]},
      {id:'sw_piracy_leak',title:'测试盘外泄与盗版风声',desc:'中关村柜台传出未加密测试版风声，团队对加密与口碑策略产生分歧。',options:[
        {id:'encrypt',name:'加装加密与序列号校验',cost:7000,desc:'封堵外泄隐患并完善工程收尾',effects:{completeness:5,defects:-3}},
        {id:'open',name:'顺势放出限时体验口碑',cost:0,desc:'以免费体验换取用户创意与契合口碑',effects:{creative:4,marketFit:4}}
      ]},
      {id:'sw_poach_lead',title:'同行高薪挖角核心研发',desc:'周边软件公司开出诱人薪资接触项目骨干，研发节奏一度承压。',options:[
        {id:'bonus',name:'发放项目专项攻关奖金',cost:10000,desc:'稳住核心军心，全队士气与技术齐升',effects:{tech:4,morale:8}},
        {id:'vision',name:'深谈产品愿景耐心挽留',cost:0,desc:'保住现金但短期消耗部分排期沟通成本',effects:{progress:-4,completeness:3}}
      ]},
      {id:'sw_compat_patch',title:'多版本系统环境兼容冲突',desc:'新老操作系统字体与接口表现不一致，客户机房部署存在隐患。',options:[
        {id:'layer',name:'专门开发兼容适配层',cost:6000,desc:'彻底解决跨环境问题，体验升缺陷降',effects:{experience:6,defects:-3}},
        {id:'mainstream',name:'优先保障主流系统版本',cost:0,desc:'抢先推进核心进度，留少量边缘缺陷',effects:{progress:6,defects:1}}
      ]}
    ],
    hardware:[
      {id:'hw_thermal_test',title:'工程样机满载温升偏高',desc:'连续 48 小时烤机测试显示核心区域散热余量偏紧，需决定结构方案。',options:[
        {id:'cooler',name:'升级散热风道与铜片方案',cost:10000,desc:'追加开模成本换取扎实技术与低故障',effects:{tech:7,defects:-4}},
        {id:'throttle',name:'保守降频保稳态通过',cost:0,desc:'零额外费用过检，但略损发烧用户契合',effects:{defects:-2,marketFit:-2}}
      ]},
      {id:'hw_supply_sample',title:'上游高集成度样片到货',desc:'供应商送来新一代核心芯片样片，可显著精简主板设计但需重画版图。',options:[
        {id:'adopt',name:'切入新样片重画主板',cost:8000,desc:'技术与产品创意同步迈上一个台阶',effects:{tech:6,creative:5}},
        {id:'keep',name:'沿用成熟料单守交期',cost:0,desc:'避免试错风险，加快工程完成度与进度',effects:{completeness:5,progress:5}}
      ]},
      {id:'hw_industrial_design',title:'外观工业模具改型提议',desc:'结构工程师拿出更契合时代审美的机身设计稿，现场好评颇多。',options:[
        {id:'mold',name:'追加外观精细开模',cost:9000,desc:'显著提升产品辨识度与上手手感',effects:{creative:7,experience:5}},
        {id:'standard',name:'实用公模定型控成本',cost:0,desc:'节省预算并按期推进研发进度',effects:{completeness:4,progress:4}}
      ]},
      {id:'hw_cert_precheck',title:'电磁兼容摸底测试告警',desc:'实验室摸底检测提示主板抗干扰余量接近红线，量产抽检有隐忧。',options:[
        {id:'shield',name:'补齐屏蔽罩与布线重测',cost:7000,desc:'彻底根除干扰隐患，技术与可靠性双升',effects:{tech:5,defects:-4}},
        {id:'patch',name:'仅调关键点位抢工期',cost:0,desc:'保住上市节奏，留少量品控压力',effects:{progress:5,defects:1}}
      ]},
      {id:'hw_engineer_night',title:'硬件骨干通宵调通总线瓶颈',desc:'研发团队意外找到主板通信带宽优化路径，整机潜力超出预期。',options:[
        {id:'overclock',name:'顺势压榨极限性能指标',cost:5000,desc:'技术分大幅跃升，伴随轻微调试缺陷',effects:{tech:8,defects:1}},
        {id:'stabilize',name:'固化稳态版本并犒劳团队',cost:4000,desc:'提升工程完成度并提振全队士气',effects:{completeness:5,morale:6}}
      ]}
    ],
    game:[
      {id:'gm_story_spark',title:'剧情与世界观加戏提案',desc:'主策通宵写出一段极富时代情怀的隐藏支线，团队热情高涨。',options:[
        {id:'add',name:'投入工时做成招牌支线',cost:6000,desc:'大幅拔高作品创意与玩家情感体验',effects:{creative:8,experience:4}},
        {id:'defer',name:'留作续作彩蛋稳保主线',cost:0,desc:'守住开发节奏并提升主线完成度',effects:{completeness:5,progress:4}}
      ]},
      {id:'gm_magazine_preview',title:'行业杂志邀约前瞻试玩',desc:'知名电脑与游戏刊物希望刊登开发截图与试玩评测，正是造势良机。',options:[
        {id:'demo',name:'赶制高水准前瞻试玩版',cost:7000,desc:'提前引爆玩家期待，契合与创意齐升',effects:{marketFit:7,creative:4}},
        {id:'quiet',name:'婉拒造势专注打磨手感',cost:0,desc:'省下筹备精力，专注提升体验并消缺陷',effects:{experience:5,defects:-3}}
      ]},
      {id:'gm_ost_upgrade',title:'原创配乐与音效全面重制',desc:'合作乐手提出重做全套主题曲与交互音效，让作品更有灵魂。',options:[
        {id:'ost',name:'签约全套精品原创配乐',cost:8000,desc:'沉浸感与创意表现双双拉满',effects:{experience:7,creative:5}},
        {id:'theme',name:'仅精做主题曲严控预算',cost:0,desc:'控制支出同时稳步提升完成度',effects:{completeness:4,creative:2}}
      ]},
      {id:'gm_balance_debate',title:'试玩团对前期难度意见分化',desc:'内测玩家普遍夸后期耐玩，但新手反馈前两小时上手门槛偏高。',options:[
        {id:'guide',name:'补做新手引导与双难度',cost:5000,desc:'兼顾大众玩家，体验与市场契合大涨',effects:{experience:6,marketFit:5}},
        {id:'hardcore',name:'坚持硬核调性树立口碑',cost:0,desc:'强化核心玩法辨识度，创意与技术提升',effects:{creative:6,tech:3}}
      ]},
      {id:'gm_crunch_fatigue',title:'封版前夕美术与程序磨合吃紧',desc:'内容量膨胀导致团队连续加班，缺陷开始抬头。',options:[
        {id:'support',name:'安排外包支援并轮休调剂',cost:9000,desc:'大幅降缺陷、提完成度并恢复团队士气',effects:{completeness:6,defects:-4,morale:6}},
        {id:'cut',name:'精简边缘过场保核心玩法',cost:0,desc:'快速收敛推进进度并压减缺陷',effects:{progress:6,defects:-2}}
      ]}
    ]
  };
  function studioEventPoolFor(type){
    var line=productLineOf(type);
    return studioEventDefs[line]||studioEventDefs.software;
  }
  function maybeTriggerStudioEvent(state,p,notices){
    if(!p||p.status!=='developing'||p.studioEvent||p.studioEventSeen)return null;
    if((p.progress||0)<25||(p.progress||0)>85)return null;
    var roll=Random?Random.seeded(state,'studioEvt|'+p.id+'|'+state.months,100):((state.months*37+p.progress*13)%100);
    if(roll>=55)return null;
    var pool=studioEventPoolFor(p.type);
    var idx=Random?Random.seeded(state,'studioEvtPick|'+p.id+'|'+state.months,pool.length):(state.months%pool.length);
    var tpl=pool[idx];
    var opts=tpl.options.map(function(opt){return Object.assign({},opt,{cost:opt.cost?eraAmount(opt.cost,state.year):0,effects:Object.assign({},opt.effects)})});
    p.studioEvent={id:tpl.id,title:tpl.title,desc:tpl.desc,options:opts,triggeredMonth:state.months};
    p.studioEventSeen=true;
    if(Array.isArray(notices))notices.push('《'+p.name+'》触发研发动态「'+tpl.title+'」，可在自研工作台二选一（不影响月结）');
    return p.studioEvent;
  }
  function resolveStudioEvent(state,choiceIndex){
    var o=ensure(state).operations,p=o.project,ev=p&&p.studioEvent;
    if(!p||!ev)return {ok:false,message:'当前没有待处理的研发动态'};
    var idx=Number(choiceIndex)===0?0:1,opt=ev.options[idx];
    if(!opt)return {ok:false,message:'所选研发方案无效'};
    if(opt.cost>0&&state.cash<opt.cost)return {ok:false,message:'现金不足，需要 ¥'+opt.cost.toLocaleString()};
    if(opt.cost>0){Cash.change(state,-opt.cost,'研发决策');p.invested=(Number(p.invested)||0)+opt.cost}
    var fx=Object.assign({},opt.effects||{}),moraleGain=Number(fx.morale)||0;
    delete fx.morale;
    applyEffects(p,fx);
    if(moraleGain){projectTeam(state).active.forEach(function(e){e.morale=Math.max(0,Math.min(100,(e.morale||70)+moraleGain))})}
    o.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+p.name+'》研发动态「'+ev.title+'」选择：'+opt.name});
    p.studioEvent=null;
    return {ok:true,message:'已采纳「'+opt.name+'」，研发状态已更新',event:ev,option:opt};
  }
  function rollResearchEureka(state,p,team,notices){
    if(!p||!team||!team.activeCount)return null;
    if(Number.isFinite(p.lastEurekaMonth)&&state.months-p.lastEurekaMonth<2)return null;
    var lb=team.leaderBoost||{tier:'base'},chance=16+(lb.tier==='perfect'?12:lb.tier==='strong'?6:0)+(team.average>=80?6:0);
    chance=Math.min(36,chance);
    var roll=Random?Random.seeded(state,'eureka|'+p.id+'|'+state.months,100):((state.months*29+p.progress*7)%100);
    if(roll>=chance)return null;
    var leadRow=team.rows.find(function(r){return r.leader&&r.active});
    var star=leadRow?leadRow.employee:team.active[0];
    if(!star)return null;
    var prof=trackProfile(p.type),dim=prof.keyDim||'tech',dimName=prof.keyDimName||'技术';
    var gain=4+(Random?Random.seeded(state,'eurekaGain|'+p.id+'|'+state.months,3):1);
    p[dim]=Math.min(100,(p[dim]||0)+gain);
    p.lastEurekaMonth=state.months;
    var verbs={hardware:'攻克电路与结构关键难点',software:'重构核心交互与模块架构',game:'打磨出令人拍案的核心玩法点子'};
    var verb=verbs[productLineOf(p.type)]||'提出关键优化思路';
    var eureka={date:state.year+'年'+state.month+'月',member:star.name,leader:!!(leadRow&&leadRow.employee.id===star.id),dim:dim,dimName:dimName,gain:gain,text:star.name+' 灵感爆发：'+verb+'（'+dimName+' +'+gain+'）'};
    p.lastEureka=eureka;
    if(Array.isArray(notices))notices.push('《'+p.name+'》'+eureka.text);
    return eureka;
  }

  var RESEARCH_REPORT_LIMIT=12;
  function buildResearchReport(state,p,before,team,monthly,modeName,eureka){
    var dims=[['tech','技术'],['creative','创意'],['experience','体验'],['completeness','完成度']],
        gains=dims.map(function(d){return {key:d[0],name:d[1],delta:Math.round((p[d[0]]||0)-(before[d[0]]||0))}}),
        ranked=gains.slice().sort(function(a,b){return b.delta-a.delta}),
        best=ranked[0]||{name:'完成度',delta:0,key:'completeness'},
        dp=Math.round((p.progress||0)-(before.progress||0)),
        dd=Math.round((p.defects||0)-(before.defects||0)),
        lead=team.rows.filter(function(r){return r.leader})[0]||null,
        weight=function(r){return (r.employee.ability*.7+r.employee.morale*.3)*researchFit(r.employee)*(r.allocation/100)},
        top=team.rows.filter(function(r){return r.active}).slice().sort(function(a,b){return weight(b)-weight(a)})[0]||null,
        prof=trackProfile(p.type),
        focus=dp<=0?'本月没有推进度':best.delta>0?'本月重点落在'+best.name:'本月主要在压缺陷',
        people=lead?('负责人 '+lead.employee.name):'无负责人',
        contributor=(top&&(!lead||top.employee.id!==lead.employee.id))?('，主要贡献 '+top.employee.name):'';
    return {date:state.year+'年'+state.month+'月',progress:dp,defects:dd,mode:modeName||'',cost:monthly?monthly.total:0,
      tech:gains[0].delta,creative:gains[1].delta,experience:gains[2].delta,completeness:gains[3].delta,
      focus:best.name,focusDelta:best.delta,keyDim:prof.keyDimName,keyDimGain:(p[prof.keyDim]||0)-(before[prof.keyDim]||0),
      leader:lead?lead.employee.name:'',contributor:top?top.employee.name:'',
      members:team.activeCount,fte:team.fte,eureka:eureka||null,
      text:focus+'：进度 +'+dp+'%，'+people+contributor+(eureka?' · ★ '+eureka.text:'')};
  }
  function pushResearchReport(p,report){
    if(!p)return null;
    if(!Array.isArray(p.reports))p.reports=[];
    p.reports.unshift(report);
    if(p.reports.length>RESEARCH_REPORT_LIMIT)p.reports=p.reports.slice(0,RESEARCH_REPORT_LIMIT);
    return report;
  }
  // 只在发布时结算一次：按 product.id 去重，重复发布同一产品不重复计数。
  function awardTrackExp(state,product,leaderId){
    if(!product||!product.type)return null;
    var e=trackExpState(state),row=e[product.type]||(e[product.type]={count:0,best:0,total:0,ids:[]});
    if(!Array.isArray(row.ids))row.ids=[];
    if(row.ids.indexOf(product.id)>=0)return trackExpOf(state,product.type);
    row.ids.push(product.id);if(row.ids.length>40)row.ids=row.ids.slice(-40);
    var score=Number(product.score)||0,qualified=score>=TRACK_EXP_MIN_SCORE;
    row.total=(row.total||0)+1;row.best=Math.max(row.best||0,score);
    if(qualified)row.count=(row.count||0)+1;
    var leader=null;
    if(leaderId&&state&&state.talent&&Array.isArray(state.talent.employees)){
      leader=state.talent.employees.filter(function(x){return x.id===leaderId})[0]||null;
      if(leader){
        leader.ability=Math.min(100,Math.round((Number(leader.ability)||0)+TRACK_EXP_LEADER_GAIN));
        leader.loyalty=Math.min(100,Math.round((Number(leader.loyalty)||0)+TRACK_EXP_LEADER_GAIN));
      }
    }
    return Object.assign(trackExpOf(state,product.type),{qualified:qualified,score:score,leader:leader?leader.name:''});
  }
  // 年度行业评选（2026-09-23）：发布之后没有任何年度节奏点——玩家做完整年不知道自己做得怎么样。
  // 参照《游戏开发物语》年度游戏大奖赛的仪式感，但**只给加法奖励**：不惩罚、不占用团队、不花钱，
  // 让"做出好产品"在"年"这个尺度上被记住，也给 12 月月结一个值得期待的结果。
  // 奖励分两档：年度最佳（1 名）+ 分赛道优秀（每赛道 1 名，不与最佳重复）。
  var AWARD_MIN_SCORE=60,AWARD_MONTH=12,AWARD_DEMAND_MONTHS=12,AWARD_BEST_BOOST=1.12,AWARD_TRACK_BOOST=1.06,
      AWARD_BEST_REP=6,AWARD_TRACK_REP=2,AWARD_BEST_AWARENESS=5,AWARD_TRACK_AWARENESS=2;
  function awardRating(p){var score=Number(p&&p.score)||0,sold=Number(p&&p.sold)||0;return Math.round(score*.7+Math.min(100,sold/50)*.3)}
  function awardCandidates(state,year){
    return (state&&state.operations&&Array.isArray(state.operations.products)?state.operations.products:[])
      .filter(function(p){return p&&p.type&&Number(p.releasedYear)===Number(year)&&(Number(p.score)||0)>=AWARD_MIN_SCORE&&(!p.acquiredFrom||(Number(p.sold)||0)>0)});
  }
  function awardPreview(state,year){
    var y=Number.isFinite(Number(year))?Number(year):Number(state&&state.year),
        ranked=awardCandidates(state,y).slice().sort(function(a,b){return awardRating(b)-awardRating(a)}),
        best=ranked[0]||null,
        trackWinners=Object.keys(trackProfiles).map(function(t){
          var inTrack=ranked.filter(function(p){return p.type===t&&(!best||p.id!==best.id)});
          return inTrack.length?{type:t,name:trackProfiles[t].name,product:inTrack[0]}:null;
        }).filter(Boolean);
    return {year:y,month:AWARD_MONTH,minScore:AWARD_MIN_SCORE,candidates:ranked,eligible:!!best,best:best,
      trackWinners:trackWinners,demandBest:AWARD_BEST_BOOST,demandTrack:AWARD_TRACK_BOOST,demandMonths:AWARD_DEMAND_MONTHS};
  }
  function applyAward(state,p,tier){
    if(!p)return null;
    var isBest=tier==='best',prof=trackProfile(p.type);
    p.awardTier=tier;p.awardYear=Number(state.year);p.awardLabel=Number(state.year)+' 年度'+(isBest?'最佳自研产品':('自研优秀 · '+prof.name));
    p.awardBoost=isBest?AWARD_BEST_BOOST:AWARD_TRACK_BOOST;p.awardMonths=AWARD_DEMAND_MONTHS;
    if(Number.isFinite(state.rep))state.rep=Math.round((state.rep+(isBest?AWARD_BEST_REP:AWARD_TRACK_REP))*100)/100;
    if(state.market){
      state.market.awareness=Math.min(100,(Number(state.market.awareness)||0)+(isBest?AWARD_BEST_AWARENESS:AWARD_TRACK_AWARENESS));
      var mg=window.MarketGame,gain=isBest?Math.round((Number(p.score)||0)*1.2):Math.round((Number(p.score)||0)*.6);
      if(mg&&mg.marketFans)state.market.fans=Math.max(0,mg.marketFans(state.market)+Math.max(0,gain));
    }
    return {year:Number(state.year),productId:p.id,name:p.name,type:p.type,trackName:prof.name,tier:tier,rating:awardRating(p)};
  }
  // 12 月月结时结算当年评选；奖励需求加成按月递减，到期自动清零（不残留永久 buff）。
  function settleAnnualAward(state,notices){
    var o=ensure(state).operations;
    if(!Array.isArray(o.awards))o.awards=[];
    if(Number(state.month)!==AWARD_MONTH)return null;
    if(o.awards.some(function(a){return Number(a.year)===Number(state.year)}))return null;
    var q=awardPreview(state,state.year),granted=[];
    if(!q.eligible){
      notices.push(Number(state.year)+' 年度自研评优：没有自研产品达到参评门槛（评审 ≥'+AWARD_MIN_SCORE+'）');
      o.history.unshift({date:state.year+'年'+state.month+'月',text:Number(state.year)+' 年度自研评优无人入选'});
      return {year:Number(state.year),granted:granted,eligible:false};
    }
    var rec=applyAward(state,q.best,'best');if(rec)granted.push(rec);
    q.trackWinners.forEach(function(w){var r=applyAward(state,w.product,'track');if(r)granted.push(r)});
    granted.forEach(function(r){o.awards.unshift(r)});
    if(o.awards.length>60)o.awards=o.awards.slice(0,60);
    var bestRec=granted.filter(function(r){return r.tier==='best'})[0];
    notices.push(Number(state.year)+' 年度自研评优：《'+(bestRec?bestRec.name:'')+'》获年度最佳自研产品，声望 +'+AWARD_BEST_REP+'、知名度 +'+AWARD_BEST_AWARENESS);
    granted.forEach(function(r){
      o.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+r.name+'》获 '+r.year+' 年度'+(r.tier==='best'?'最佳自研产品':('自研优秀 · '+r.trackName))+'，需求 +'+Math.round((r.tier==='best'?AWARD_BEST_BOOST:AWARD_TRACK_BOOST)*100-100)+'% 持续 '+AWARD_DEMAND_MONTHS+' 个月'});
      var prod=o.products.find(function(x){return x.id===r.productId});
      if(prod)prod.lifecycleHistory=Array.isArray(prod.lifecycleHistory)?prod.lifecycleHistory:[];
      if(prod&&Array.isArray(prod.lifecycleHistory))prod.lifecycleHistory.unshift({date:state.year+'年'+state.month+'月',text:'获 '+r.year+' 年度'+(r.tier==='best'?'最佳自研产品':('自研优秀 · '+r.trackName))});
    });
    return {year:Number(state.year),granted:granted,eligible:true,preview:q};
  }
  // 自研里程碑（2026-09-23）：老版本 SELF_RESEARCH_PLAN §7.5 有「产品里程碑：首款发布、首次研发回本、
  // 首次跨品类、系列突破」。自研此前只有"做完了/没做完"，没有一个可追逐的目标清单。
  // **纯记录 + 展示**：达成不发钱、不加成，只写入 state.operations.studioMilestones，
  // 让长局玩家有除了现金之外的第二条进度线。
  var studioMilestoneDefs=[
    {id:'first_release',name:'第一款自研产品',desc:'发布第一款自研产品',check:function(o){return o.products.length>=1}},
    {id:'first_score70',name:'评审突破 70',desc:'有一款自研产品评审达到 70',check:function(o){return o.products.some(function(p){return (Number(p.score)||0)>=70})}},
    {id:'first_roi',name:'首次研发回本',desc:'有一款自研产品的累计营收覆盖其研发投入',check:function(o){return o.products.some(function(p){return (Number(p.revenue)||0)>0&&(Number(p.invested)||0)>0&&Number(p.revenue)>=Number(p.invested)})}},
    {id:'first_award',name:'首次年度获奖',desc:'有产品获得年度行业评选奖项',check:function(o){return (o.awards||[]).length>=1}},
    {id:'cross_track',name:'三赛道通吃',desc:'软件、PC 硬件、游戏三个赛道各发布至少一款产品（五轨化兼容老三轨口径）',check:function(o){return ['software','hardware-pc','game-pc'].every(function(t){return o.products.some(function(p){return p.type===t||p.type===LEGACY_TYPE[t]})})}},
    {id:'series3',name:'系列第三代',desc:'同一赛道做出第三代产品',check:function(o){return o.products.some(function(p){return (Number(p.generation)||1)>=3})}},
    {id:'sales10k',name:'单作销量破万',desc:'有一款自研产品累计销量达到 10,000 件',check:function(o){return o.products.some(function(p){return (Number(p.sold)||0)>=10000})}},
    {id:'portfolio5',name:'五款在售',desc:'同时有 5 款自研产品在售',check:function(o){return o.products.filter(function(p){return p.status!=='retired'}).length>=5}}
  ];
  // 每月结算一次；已达成的不再重复写入。返回本次新达成的列表。
  function settleStudioMilestones(state){
    var o=ensure(state).operations;
    if(!Array.isArray(o.studioMilestones))o.studioMilestones=[];
    var done=o.studioMilestones,granted=[];
    studioMilestoneDefs.forEach(function(def){
      if(done.some(function(x){return x.id===def.id}))return;
      var ok=false;try{ok=!!def.check(o)}catch(e){ok=false}
      if(!ok)return;
      var rec={id:def.id,name:def.name,desc:def.desc,date:state.year+'年'+state.month+'月',year:Number(state.year)};
      done.unshift(rec);granted.push(rec);
      o.history.unshift({date:rec.date,text:'自研里程碑达成：'+def.name});
    });
    if(granted.length&&window.ProgressionGame&&ProgressionGame.addMilestone)granted.forEach(function(r){ProgressionGame.addMilestone(state,'studio_'+r.id,'自研里程碑 · '+r.name)});
    return granted;
  }
  function studioMilestoneBoard(state){
    var o=ensure(state).operations;
    if(!Array.isArray(o.studioMilestones))o.studioMilestones=[];
    return studioMilestoneDefs.map(function(def){
      var got=o.studioMilestones.filter(function(x){return x.id===def.id})[0]||null;
      return {id:def.id,name:def.name,desc:def.desc,achieved:!!got,date:got?got.date:'',year:got?got.year:null};
    });
  }
  function settleAwardBoost(state){
    var o=state&&state.operations;
    if(!o||!Array.isArray(o.products))return;
    o.products.forEach(function(p){
      if(!p||!Number.isFinite(p.awardMonths)||p.awardMonths<=0)return;
      p.awardMonths--;
      if(p.awardMonths<=0){p.awardMonths=0;p.awardBoost=1}
    });
  }
  function certState(state){var o=ensure(state).operations;if(!o.certs||typeof o.certs!=='object')o.certs={};return o.certs}
  function certRequired(state,type){var prof=trackProfile(type),c=prof&&prof.cert;if(!c)return null;var y=Number(state&&state.year);if(!Number.isFinite(y)||y<c.year)return null;return c}
  function certQuote(state,type){
    var resolved=LEGACY_TYPE[type]||type;
    var c=certRequired(state,resolved);
    if(!c)return null;
    var owned=certState(state)[resolved]||null;
    return {type:type,name:c.name,fee:eraAmount(c.fee,state.year),from:c.year,owned:!!owned,
      ownedMonth:owned&&Number.isFinite(owned.month)?owned.month:null,
      ownedLabel:owned?owned.date||(owned.year+'年'):'',paid:owned?Number(owned.fee)||0:0};
  }
  // 立项流程内连带办理（一次性费用并入立项总账，单独列一行给玩家看）。
  function settleCertOnStart(state,type,fee){
    if(!fee||fee<=0)return null;
    certState(state)[type]={month:state.months,year:state.year,date:state.year+'年'+state.month+'月',fee:fee,name:(certRequired(state,type)||{}).name||'经营资质'};
    ensure(state).operations.history.unshift({date:state.year+'年'+state.month+'月',text:'办理'+certState(state)[type].name+'，一次性支付 ¥'+fee.toLocaleString()});
    return certState(state)[type];
  }
  function productEndurance(state,product){
    if(!product)return null;
    var prof=trackProfile(product.type),months=0,
        m=/^(\d{4})年(\d{1,2})月$/.exec(String(product.released||''));
    if(m&&state)months=Math.max(0,(Number(state.year)-Number(m[1]))*12+(Number(state.month)-Number(m[2])));
    var left=Math.max(0,prof.lifeMonths-months);
    return {track:prof,months:months,lifeMonths:prof.lifeMonths,left:left,
      phase:left<=0?'已过预计生命周期':months<=4?'首发热度窗口':left<=Math.round(prof.lifeMonths*.25)?'生命周期尾段':'稳定销售期'};
  }
  var modes={steady:{name:'稳步开发',progress:25,quality:8,defects:1},rush:{name:'赶工推进',progress:36,quality:2,defects:4},polish:{name:'精细打磨',progress:18,quality:14,defects:-2}};
  var launchPlans={quiet:{name:'口碑试销',cost:0,awareness:0,fit:0,demand:100,desc:'不追加推广费用，依靠产品评分逐步打开市场。'},expo:{name:'行业发布',cost:30000,awareness:6,fit:4,demand:112,desc:'举办行业发布会，兼顾品牌曝光与目标客户反馈。'},channel:{name:'渠道首发',cost:60000,awareness:10,fit:8,demand:122,desc:'联合渠道集中铺货，获得更高首发需求与市场契合。'}};
  var launchTimings={
    auto:{name:'常规发布',desc:'不调整既有首发方案。'},
    headon:{name:'正面迎战',desc:'有竞品窗口时，高品质产品 ×1.22；品质不足时 ×0.88。'},
    offpeak:{name:'错峰发布',desc:'有竞品窗口时 ×1.08；没有窗口时 ×0.96。'},
    ecosystem:{name:'生态借势',desc:'有效自有主机或同步 NPC 生态 ×1.12；条件不足 ×0.95。'}
  };
  var transitionPlans={
    none:{name:'不指定换代策略',fit:0,demand:1,parentDemand:1},
    compat:{name:'兼容老用户',fit:4,demand:1.08,parentDemand:1,desc:'新品契合老用户，前代保留既有需求。'},
    innovate:{name:'彻底革新',fit:8,demand:1.12,parentDemand:.7,desc:'新品获得更高契合与首发需求，前代需求下降。'},
    parallel:{name:'双代并行',fit:0,demand:.95,parentDemand:1,desc:'新品首发略收敛，两代产品同时继续经营。'}
  };
  var proposalPlans={desk:{name:'案头判断',cost:0,sample:0,duration:0,desc:'立即整理公开线索，得到方向性判断。'},interview:{name:'用户访谈',cost:3000,sample:30,duration:1,desc:'访谈 30 位目标用户，下月形成更可靠的偏好报告。'}};
  var featurePlans={
    light:{name:'精简玩法',budget:0,months:0,tradeoff:'更容易上手，但复杂策略与内容规模有限。',desc:'集中打磨核心循环与操作反馈，减少外围系统。',effects:{experience:4,completeness:5,defects:-3},fit:{business:-4,consumer:6,professional:-2}},
    supply:{name:'系统深度',budget:12000,months:1,tradeoff:'策略层次更丰富，但学习门槛与平衡难度提高。',desc:'增加规则组合、关卡变化与长期成长系统。',effects:{tech:4,creative:7,experience:-2,completeness:2,defects:2},fit:{business:-4,consumer:5,professional:8}},
    story:{name:'角色剧情',budget:18000,months:1,tradeoff:'人物更鲜活，内容与测试负担增加。',desc:'制作角色互动与叙事内容，增强情感体验。',effects:{creative:9,experience:6,completeness:-2,defects:3},fit:{business:-4,consumer:8,professional:1}}
  };
  var featurePlansByType={
    'hardware-pc':{
      light:{name:'标准配置',budget:0,months:0,tradeoff:'成熟方案更易交付，但性能上限和差异化有限。',desc:'优先采用成熟部件与标准接口，收敛首代规格。',effects:{tech:-2,experience:2,completeness:6,defects:-2},fit:{business:4,consumer:6,professional:-4}},
      supply:{name:'稳定性强化',budget:12000,months:1,tradeoff:'减少故障并提高交付完整性，但需要追加验证时间。',desc:'加强散热、电源与部件兼容验证，提升长期运行稳定性。',effects:{tech:7,completeness:6,defects:-4},fit:{business:8,consumer:2,professional:5}},
      story:{name:'性能扩展',budget:18000,months:1,tradeoff:'技术上限更高，但集成复杂度、缺陷和使用门槛增加。',desc:'扩展处理性能与接口能力，服务高负载专业场景。',effects:{tech:10,creative:2,experience:-2,completeness:-2,defects:3},fit:{business:2,consumer:-2,professional:8}}
    },
    'hardware-game':{
      light:{name:'标准主机平台适配',budget:0,months:0,tradeoff:'成熟方案更易交付，但与 NPC 主机的差异化空间有限。',desc:'优先采用主流主机平台与标准接口，收敛首代规格。',effects:{tech:-2,experience:2,completeness:6,defects:-2},fit:{business:4,consumer:6,professional:-4}},
      supply:{name:'主机 SDK 兼容性强化',budget:12000,months:1,tradeoff:'减少主机适配故障，但需要追加验证时间。',desc:'加强与 NPC 主机的 SDK 接入验证与散热稳定性。',effects:{tech:7,completeness:6,defects:-4},fit:{business:8,consumer:2,professional:5}},
      story:{name:'外设与算力扩展',budget:18000,months:1,tradeoff:'技术上限更高，但集成复杂度、缺陷和使用门槛增加。',desc:'扩展外设兼容与算力，服务高负载主机场景。',effects:{tech:10,creative:2,experience:-2,completeness:-2,defects:3},fit:{business:2,consumer:-2,professional:8}}
    },
    software:{
      light:{name:'核心功能优先',budget:0,months:0,tradeoff:'交付清晰易用，但复杂业务覆盖有限。',desc:'集中完善高频任务与基础交互，精简边缘功能。',effects:{experience:5,completeness:4,defects:-3},fit:{business:2,consumer:6,professional:-2}},
      supply:{name:'流程自动化',budget:12000,months:1,tradeoff:'提高重复任务效率，但配置复杂度和测试负担增加。',desc:'增加批量处理与任务编排，减少业务中的重复操作。',effects:{tech:5,experience:7,completeness:2,defects:2},fit:{business:8,consumer:-3,professional:5}},
      story:{name:'兼容与扩展',budget:18000,months:1,tradeoff:'可覆盖更多环境与业务，但适配范围扩大拖累交付。',desc:'扩展文件格式、接口与已有系统的互操作能力。',effects:{tech:8,experience:3,completeness:-2,defects:2},fit:{business:5,consumer:-2,professional:8}}
    },
    'game-pc':featurePlans,
    'game-gameconsole':featurePlans
  };
  // 老 key 别名——确保 decisionFor 兼容老存档的 type=hardware / type=game
  featurePlansByType.hardware=featurePlansByType['hardware-pc'];
  featurePlansByType.game=featurePlansByType['game-pc'];
  function decisionFor(project){
    if(!project)return null;
    if(project.milestone==='marketShift')return marketShiftPlans[project.type]||null;
    if(project.milestone==='technicalIncident'||project.milestone==='testing')return lateResearchPlans[project.milestone][project.type]||null;
    if(project.milestone!=='prototype')return decisions[project.milestone]||null;
    var options=featurePlansByType[project.type];
    return options?{title:'产品功能取舍',category:{'hardware-pc':'PC 硬件产品','hardware-game':'游戏机硬件产品',software:'软件产品','game-pc':'PC 游戏产品','game-gameconsole':'游戏机游戏产品'}[project.type],options:options}:null;
  }
  var prototypePlans={continue:{name:'继续研发',cost:0,desc:'保留当前方案，进入功能范围取舍后继续完整开发。',effects:{}},accelerate:{name:'加速转测',cost:30000,desc:'投入额外资源，把成熟原型快速推进到测试准备阶段。',effects:{progress:15,completeness:6,defects:2,marketFit:3}},stop:{name:'终止项目',cost:0,desc:'立即释放研发席位；既有投入无法收回，并影响团队士气。',effects:{}}};
  var routes={balanced:'均衡路线',performance:'性能领先',value:'高性价比'},audiences={business:'企业客户',consumer:'大众用户',professional:'专业用户'},platforms={desktop:'桌面平台',terminal:'专用终端',arcade:'街机平台',web:'互联网平台',mobile:'移动平台',cloud:'云服务平台'},platformYears={desktop:1984,terminal:1984,arcade:1984,web:1994,mobile:2009,cloud:2015};
  // P3-2 游戏平台分成（阶段三 2026-09-23）：仅 game 轨、仅渠道零售（直营/经销）计入分成；
  // B2B 客户订单（deliver）豁免——给玩家"绕平台做直客"的策略空间。桌面/街机是自有硬件渠道 0 分成。
  // 分成比例按平台年代递增：web 12%（1994 门户网站分发）→ mobile 30%（2009 应用商店时代）→ cloud 20%（2015，竞争缓和）。
  // 只削收入不削需求（count 不变），玩家在结算报表能看到分成单列；与售后计提（P2-2）同属"后期成本显性化"。
  var PLATFORM_COMMISSIONS={desktop:0,terminal:0,arcade:.08,web:.12,mobile:.30,cloud:.20};
  function platformCommission(state,record){if(!record)return {rate:0,applies:false,platform:''};var _t=record.type,_isGame=(_t==='game'||_t==='game-pc'||_t==='game-gameconsole');if(!_isGame)return {rate:0,applies:false,platform:''};var platform=record.platform||'desktop',rate=Number(PLATFORM_COMMISSIONS[platform]);
    // P2 游戏出版备案（2026-09-24）：持证后游戏平台分成 -3 个百分点（mobile .30→.27 等），floor 0
    if(rate>0&&window.ReportGame&&ReportGame.hasLicense&&ReportGame.hasLicense(state,'gamepub'))rate=Math.max(0,rate-.03);
    if(!Number.isFinite(rate)||rate<=0)return {rate:0,applies:false,platform:platform};return {rate:Math.round(rate*1000)/1000,applies:true,platform:platform,platformName:platforms[platform]||platform,licenseDiscount:window.ReportGame&&ReportGame.hasLicense&&ReportGame.hasLicense(state,'gamepub')}}
  // P3-3 硬件首作试产认证（阶段三 2026-09-23）：hardware 第一款自研发布时，收一次性模具/试产费（挂 eraIndex，
  // 1984 基准 3 万），并做一次 seeded 试产良率 roll——良率影响首发批次的 defects 初始档（低良率多缺陷）。
  // 只作用首款（hardware 才有"开模"概念），后续产品复用产线不再收费；失败不阻断发布（只付出成本与缺陷代价）。
  var TOOLING_BASE_FEE=30000,TOOLING_YIELD_MIN=.78,TOOLING_YIELD_MAX=.97;
  function toolingQuote(state){
    ensure(state);
    var o=state.operations,hadHardware=(o.products||[]).some(function(p){return p.type==='hardware-pc'||p.type==='hardware-game'});
    var already=!!o.toolingDone,p=state.operations.project;
    var applies=!!(p&&(p.type==='hardware-pc'||p.type==='hardware-game')&&!hadHardware&&!already);
    var fee=eraAmount(TOOLING_BASE_FEE,state.year);
    // 只读派生哈希（hashText 纯函数，不触碰 state.rng——releasePreview 有纯读断言，ensure 写入 rng 会破坏幂等）：
    // 值仍取决于存档种子（rng.seed 若已存在）+ 产品名 + 月份，同存档同月同产品恒定（预览=执行），换产品/换月不同。
    var seed=(state.rng&&Number.isFinite(state.rng.seed))?state.rng.seed:0;
    var roll=Random.hashText(seed+'|tooling|'+(p?p.name:'')+'|'+state.months)%100/100;
    var yieldRate=TOOLING_YIELD_MIN+(TOOLING_YIELD_MAX-TOOLING_YIELD_MIN)*roll;
    // 良率影响首发需求而非 defects（defects 有大量既有断言耦合，且"良率差=口碑受损"语义同样成立）：
    // 良率≥.92 需求×1.0；.85–.92 ×.96；<.85 ×.92。
    var demandFactor=yieldRate>=.92?1:yieldRate>=.85?.96:.92;
    // 现金不足以付模具费时不阻断发布（免费发布不被安全线拦是既有断言原则）：
    // 降级为"借用通用产线"——免模具费，但需求系数再 ×.95，玩家可等现金宽裕再发布换取更好首发。
    var safety=state.companyFinance&&state.companyFinance.safetyCash||0,canPay=state.cash-fee>=safety,borrowed=applies&&!canPay;
    return {ok:true,message:applies?(canPay?'可试产':'现金不足，将借用通用产线（首发需求下调）'):'当前项目无需试产认证',
      applies:applies,fee:applies&&canPay?fee:0,borrowed:borrowed,
      yieldRate:Math.round(yieldRate*100)/100,demandFactor:Math.round(demandFactor*(borrowed?.95:1)*1000)/1000,
      grade:borrowed?'借用产线':yieldRate>=.92?'良率高':yieldRate>=.85?'良率正常':'良率偏低'};
  }
  function settleTooling(state,quote){
    if(!quote||!quote.applies||!quote.ok)return null;
    // 现金已在 release 的 Cash.change（afterCash 含 tooling.fee）一次结清，此处只落档案，绝不二次扣款。
    ensure(state).operations.toolingDone=true;
    ensure(state).operations.history.unshift({date:state.year+'年'+state.month+'月',text:'首款硬件试产认证'+(quote.borrowed?'（借用通用产线）':'：模具费 ¥'+quote.fee.toLocaleString())+' · 试产良率 '+Math.round(quote.yieldRate*100)+'%（'+quote.grade+'）'});
    return quote;
  }
  var routeEffects={balanced:{cost:0,tech:0,creative:2,experience:2,completeness:2,defects:0,price:1,demand:1},performance:{cost:12000,tech:8,creative:1,experience:-2,completeness:0,defects:2,price:1.2,demand:.92},value:{cost:8000,tech:-2,creative:2,experience:5,completeness:1,defects:1,price:.85,demand:1.12}};
  // 五轨 audienceFit/platformFit/themeFit/themes/themeUnlocks。
  // `hardware-pc`/`hardware-game` 共享硬件题材池（办公室/创作/便携/网络/智能/AI/IoT），
  // `game-pc`/`game-gameconsole` 共享游戏题材池（动作/策略/益智/角色扮演/网络/竞技…）。
  // 数值先用 hardware/software/game 的现成数据复制给 PC 路径；游戏硬件/游戏机游戏暂用相近数据，
  // 阶段 2 档位扫描后细调。
  var audienceFit={
    'hardware-pc':{business:3,consumer:8,professional:6},
    'hardware-game':{business:6,consumer:8,professional:2},
    software:{business:10,consumer:-4,professional:5},
    'game-pc':{business:-10,consumer:10,professional:-2},
    'game-gameconsole':{business:-4,consumer:10,professional:-2}
  };
  var platformFit={
    'hardware-pc':{desktop:8,terminal:5,arcade:-8,web:-6,mobile:5,cloud:-4},
    'hardware-game':{desktop:-6,terminal:4,arcade:10,web:-4,mobile:6,cloud:-2},
    software:{desktop:8,terminal:3,arcade:-8,web:8,mobile:9,cloud:10},
    'game-pc':{desktop:5,terminal:-4,arcade:12,web:6,mobile:10,cloud:2},
    'game-gameconsole':{desktop:-8,terminal:6,arcade:12,web:-2,mobile:8,cloud:6}
  };
  // 题材池按年代逐步开放（2026-09-23）：原先每条赛道固定 3 个题材、1984 到 2026 一成不变，
  // 玩家在 2026 年看到的选项和 1984 年完全一样——时代感全靠 typeName 那一行文字撑着。
  // 现在每条赛道 8 个题材，前 2 个开局可用，第 3 个沿用老版本 SELF_RESEARCH.md 第 1 条
  // 「第三个方向在完成一款同类作品后解锁」，其余按年代解锁。解锁表见 themeUnlocks。
  var themes={
    'hardware-pc':{office:'办公终端',creative:'创作工作站',education:'教学设备',portable:'便携终端',netdevice:'网络接入设备',smartdevice:'智能硬件',aidevice:'端侧智能设备',iotnode:'物联终端',learner:'学习机',dictionary:'电子词典'},
    'hardware-game':{console:'家用主机',handheld:'掌上游戏机',arcade:'街机主板',peripheral:'游戏外设',vr:'虚拟现实',controller:'体感外设',developer:'开发者套件',service:'云游戏设备'},
    software:{documents:'文档处理',finance:'财务管理',design:'图形设计',industry:'行业应用',internet:'互联网服务',mobile:'移动应用',cloud:'云端服务',aiapp:'智能应用',security:'安全杀毒',multimedia:'多媒体软件',eduware:'教育软件'},
    'game-pc':{strategy:'经营策略',action:'动作冒险',puzzle:'益智休闲',edutainment:'教育益智',rpg:'角色扮演',online:'网络游戏',handheld:'掌机游戏',esports:'竞技对战'},
    'game-gameconsole':{strategy:'主机策略',action:'主机动作',rpg:'主机角色扮演',party:'合家欢',online:'主机联网',arcade:'街机移植',fighting:'对战格斗',simulation:'模拟经营'}
  };
  var themeFit={
    'hardware-pc':{office:{business:0,consumer:0,professional:0},creative:{business:-3,consumer:1,professional:7},education:{business:3,consumer:4,professional:-3},portable:{business:5,consumer:8,professional:1},netdevice:{business:8,consumer:2,professional:6},smartdevice:{business:2,consumer:9,professional:3},aidevice:{business:6,consumer:5,professional:9},iotnode:{business:9,consumer:1,professional:7},learner:{business:1,consumer:8,professional:-2},dictionary:{business:0,consumer:9,professional:-1}},
    'hardware-game':{console:{business:2,consumer:9,professional:1},handheld:{business:1,consumer:10,professional:0},arcade:{business:8,consumer:7,professional:0},peripheral:{business:2,consumer:7,professional:3},vr:{business:3,consumer:8,professional:4},controller:{business:2,consumer:8,professional:2},developer:{business:7,consumer:3,professional:6},service:{business:6,consumer:5,professional:3}},
    software:{documents:{business:0,consumer:0,professional:0},finance:{business:6,consumer:-3,professional:2},design:{business:-2,consumer:1,professional:7},industry:{business:9,consumer:-5,professional:8},internet:{business:5,consumer:8,professional:2},mobile:{business:2,consumer:10,professional:1},cloud:{business:8,consumer:0,professional:6},aiapp:{business:7,consumer:6,professional:9},security:{business:8,consumer:3,professional:7},multimedia:{business:2,consumer:9,professional:2},eduware:{business:3,consumer:6,professional:-2}},
    'game-pc':{strategy:{business:0,consumer:0,professional:0},action:{business:-6,consumer:7,professional:1},puzzle:{business:-4,consumer:8,professional:-2},edutainment:{business:4,consumer:6,professional:-4},rpg:{business:-5,consumer:6,professional:9},online:{business:-3,consumer:9,professional:4},handheld:{business:-6,consumer:10,professional:2},esports:{business:-2,consumer:7,professional:10}},
    'game-gameconsole':{strategy:{business:2,consumer:5,professional:0},action:{business:-2,consumer:9,professional:0},rpg:{business:-3,consumer:8,professional:6},party:{business:1,consumer:9,professional:-2},online:{business:-2,consumer:10,professional:3},arcade:{business:7,consumer:8,professional:0},fighting:{business:2,consumer:9,professional:0},simulation:{business:4,consumer:7,professional:3}}
  };
  // 题材解锁表：from = 年代门槛。每条赛道 3 个基础题材开局全开，其余 5 个按年代逐步释放。
  // needReleased 字段保留（进度门槛，判定已实现），但**不用于基础题材**——
  // 老版本 SELF_RESEARCH.md 第 1 条是「第三个方向在完成一款同类作品后解锁」，照搬会卡住
  // 开局第一款产品，而那正是玩家最需要选择权的时刻。这里改为纯年代释放。
  // 未登记在表里的题材（旧存档自建的 key）一律视为已解锁，老档不会因新增机制卡死。
  var themeUnlocks={
    'hardware-pc':{office:{from:1984},creative:{from:1984},education:{from:1984},portable:{from:1994},netdevice:{from:1996},smartdevice:{from:2013},iotnode:{from:2015},aidevice:{from:2020},learner:{from:1986,to:2000},dictionary:{from:1988,to:2005}},
    'hardware-game':{console:{from:1989},handheld:{from:2001},arcade:{from:1984,to:2001},peripheral:{from:1990},vr:{from:2016},controller:{from:2012},developer:{from:1989},service:{from:2015}},
    software:{documents:{from:1984,to:2004},finance:{from:1984,to:2012},design:{from:1984,to:2005},industry:{from:1990},internet:{from:1996},mobile:{from:2009},cloud:{from:2013},aiapp:{from:2022},security:{from:1997},multimedia:{from:1995,to:2012},eduware:{from:1984,to:2003}},
    'game-pc':{strategy:{from:1984},action:{from:1984},puzzle:{from:1984},edutainment:{from:1988,to:1999},rpg:{from:1994},online:{from:2001,to:2013},handheld:{from:2008},esports:{from:2013}},
    'game-gameconsole':{strategy:{from:1989},action:{from:1989},rpg:{from:1990},party:{from:1994},online:{from:2001,to:2013},arcade:{from:1984,to:2001},fighting:{from:1992},simulation:{from:1996}}
  };
  // 新分类内容复用现有 themeFit / themeUnlocks 管线：每个选项都有真实契合与年代规则。
  var extraProductTaxonomy={
    software:[
      {id:'systemtools',name:'系统工具',fit:{business:6,consumer:4,professional:5},from:1984},
      {id:'expert',name:'专家智能',fit:{business:8,consumer:-2,professional:9},from:1986}
    ],
    'hardware-pc':[
      {id:'components',name:'电脑零组件',fit:{business:2,consumer:6,professional:4},from:1984},
      {id:'storage',name:'存储设备',fit:{business:6,consumer:3,professional:7},from:1984},
      {id:'graphics',name:'图形显示',fit:{business:0,consumer:6,professional:8},from:1985},
      {id:'hanzi',name:'中文汉卡',fit:{business:7,consumer:4,professional:5},from:1985,to:2002},
      {id:'coreparts',name:'主板与 CPU',fit:{business:5,consumer:2,professional:9},from:1986}
    ]
  };
  Object.keys(extraProductTaxonomy).forEach(function(type){extraProductTaxonomy[type].forEach(function(x){themes[type][x.id]=x.name;themeFit[type][x.id]=x.fit;themeUnlocks[type][x.id]={from:x.from};if(x.to)themeUnlocks[type][x.id].to=x.to})});
  var extraGameGenres=[
    {id:'shooting',name:'射击',fit:{business:-5,consumer:7,professional:4},from:1984},
    {id:'racing',name:'竞速',fit:{business:-5,consumer:7,professional:4},from:1984},
    {id:'cards',name:'卡牌桌游',fit:{business:-2,consumer:6,professional:5},from:1984},
    {id:'sports',name:'体育',fit:{business:-3,consumer:8,professional:1},from:1984},
    {id:'raising',name:'育成',fit:{business:-3,consumer:8,professional:0},from:1994},
    {id:'visualnovel',name:'视觉小说',fit:{business:-4,consumer:6,professional:5},from:1994},
    {id:'actionrpg',name:'动作 RPG',fit:{business:-5,consumer:8,professional:7},from:1994},
    {id:'music',name:'音乐节奏',fit:{business:-4,consumer:8,professional:3},from:1994}
  ];
  ['game-pc','game-gameconsole'].forEach(function(type){extraGameGenres.forEach(function(x){themes[type][x.id]=x.name;themeFit[type][x.id]=x.fit;themeUnlocks[type][x.id]={from:type==='game-gameconsole'?Math.max(1989,x.from):x.from}})});
  // 时代淘汰（2026-09-25）：题材 to（退出年代）到期 = 市场不再需要这个品类。
  // 史实锚定：DOS 文档软件让位办公套件（documents 2004）/ 单机财务被 SaaS 取代
  // （finance 2012）/ 照排设计软件退场（design 2005）/ 街机衰亡（arcade 2001）/
  // 学习机退场（edutainment 1999）/ 早期网游让位手游（online 2013）。
  // 缺省 to = 长青题材（策略/动作/益智/RPG 等玩法类不随年代死）。
  // 三段式：过时前 12 月「时代预警」→ 过时即「停产清库存」（不再补产/续经销，
  // 仍可售既有库存）→ 连续 6 月零销量自动「时代退市」（无 rep 惩罚——
  // 不是经营失误，是时代变了；与主动退市 rep-2 区分）。
  function themeObsolete(state, product){
    var table = themeUnlocks[product && product.type];
    if(!table || !product || !product.theme) return null;
    var row = table[product.theme];
    if(!row || !row.to) return null;
    // 已过时：驱动停产/退市；临近（前一年）：仅驱动预警。
    if(state.year >= row.to) return { theme: product.theme, toYear: row.to, yearsLate: state.year - row.to, warning: false };
    if(state.year === row.to - 1) return { theme: product.theme, toYear: row.to, yearsLate: 0, warning: true };
    return null;
  }
  // 老 key 别名——确保概念预览等机制兼容老存档的 type=hardware / type=game。
  // 2026-09-26 修 bug：原先是普通赋值，五个别名键全部可枚举。themes 表一旦被
  // 枚举（Object.keys(themes)）就会把「兼容机硬件」类题材/适配表算两遍；产品
  // 类别下拉更因此直接重复。现在统一改为不可枚举：读取兜底照旧，但任何
  // Object.keys 枚举都看不到它们。新增表请沿用 defineAlias 这个写法。
  function defineAlias(table,legacy,canonical){Object.defineProperty(table,legacy,{value:table[canonical],enumerable:false,writable:false,configurable:true})}
  defineAlias(audienceFit,'hardware','hardware-pc');defineAlias(audienceFit,'game','game-pc');
  defineAlias(platformFit,'hardware','hardware-pc');defineAlias(platformFit,'game','game-pc');
  defineAlias(themes,'hardware','hardware-pc');defineAlias(themes,'game','game-pc');
  defineAlias(themeFit,'hardware','hardware-pc');defineAlias(themeFit,'game','game-pc');
  defineAlias(themeUnlocks,'hardware','hardware-pc');defineAlias(themeUnlocks,'game','game-pc');
  function themeRule(type,key){return (themeUnlocks[type]||{})[key]||null}
  // 年代 + 进度双门槛判定。返回 {ok,reason,from,needReleased,released}。
  function themeUnlocked(state,type,key){
    var rule=themeRule(type,key);
    // 拿不到年代信息的调用（旧的三参 conceptPreview、裸对象 state）一律不设限，保证向后兼容。
    if(!rule||!Number.isFinite(Number(state&&state.year)))return {ok:true,reason:'',from:null,needReleased:0,released:0,to:rule?rule.to||null:null};
    var y=Number(state.year),products=(state&&state.operations&&Array.isArray(state.operations.products))?state.operations.products:[],
        released=products.filter(function(p){return p&&p.type===type}).length;
    if(Number.isFinite(y)&&rule.from&&y<rule.from)return {ok:false,reason:'需到 '+rule.from+' 年后才可研发',from:rule.from,needReleased:rule.needReleased||0,released:released,to:rule.to||null};
    if(rule.needReleased&&released<rule.needReleased)return {ok:false,reason:'需先发布 '+rule.needReleased+' 款该赛道产品（当前 '+released+' 款）',from:rule.from||null,needReleased:rule.needReleased,released:released,to:rule.to||null};
    // 时代淘汰前置拦截（2026-09-26）：题材已过时（含当年到期）不允许立项——
    // 与其发布当月直接吃【时代淘汰】，不如在立项预检就挡住并说明原因。
    if(rule.to&&y>=rule.to)return {ok:false,reason:'该品类已于 '+rule.to+' 年退出主流市场，不能立项（时代淘汰）',from:rule.from||null,needReleased:rule.needReleased||0,released:released,to:rule.to};
    return {ok:true,reason:'',from:rule.from||null,needReleased:rule.needReleased||0,released:released,to:rule.to||null};
  }
  function availableThemes(state,type){
    var pool=themes[type]||{};
    return Object.keys(pool).map(function(key){
      var gate=themeUnlocked(state,type,key);
      return {id:key,name:pool[key],unlocked:gate.ok,reason:gate.reason,from:gate.from,needReleased:gate.needReleased,released:gate.released,to:gate.to||null,
      // 寿命提示（2026-09-26）：立项时就要让玩家看见品类什么时候死——
      // 已过时：不建议立项；剩余 ≤3 年：黄色临期警示；长青/远期：正常。
      lifespanNote:(gate.to&&Number.isFinite(Number(state&&state.year)))?(state.year>=gate.to?'该品类已退出主流市场，不建议立项':(gate.to-state.year)<=3?'⚠ 距品类退出主流市场仅 '+(gate.to-state.year)+' 年（'+gate.to+' 年），注意产品生命周期规划':''):''};
    });
  }
  function themeProgress(state,type){
    var rows=availableThemes(state,type),open=rows.filter(function(x){return x.unlocked}),locked=rows.filter(function(x){return !x.unlocked}),
        next=null;
    locked.forEach(function(x){if(!next||(x.from&&(!next.from||x.from<next.from)))next=x});
    return {type:type,open:open.length,total:rows.length,rows:rows,next:next};
  }
  var futureNameTerms=[{from:1994,pattern:/互联网|网站|门户|路由|网络/},{from:2007,pattern:/智能手机|iPhone/i},{from:2009,pattern:/3G|移动(?:应用|办公|终端|游戏)/},{from:2013,pattern:/4G/i},{from:2015,pattern:/云服务|云计算|物联网|大数据/},{from:2019,pattern:/5G/i},{from:2022,pattern:/生成式|大模型|人工智能|AIGC|ChatGPT|\bAI\b/i},{from:2024,pattern:/Wi-?Fi\s*7|AI\s*PC|空间计算/i},{from:2025,pattern:/智能体|Agent/i}];
  function researchStage(year){var y=Number(year)||1984;return window.HistoryGame&&y<=2026?HistoryGame.currentTechnology(y).year:y}
  function typeName(type,year){var t=types[type];if(!t)return '';return t.eras.reduce(function(name,era){return Number(year)>=era.from?era.name:name},t.name)}
  function availableTypes(state){return Object.keys(types).map(function(id){return {id:id,name:typeName(id,state.year)}})}
  // 老 key 归一化（2026-09-26）：历史产品数据仍用 'hardware'/'game' 老 key，
  // 而 types 表的规范键是 'hardware-pc'/'game-pc'。别名只存在于不可枚举属性上
  // （不再出现在下拉里），凡是"把历史产品的 type 回填进界面"的地方都必须先
  // 过一遍这里的归一化，否则 select 赋一个不存在的 option 会静默失效。
  function canonicalType(id){return id==='hardware'?'hardware-pc':id==='game'?'game-pc':id}
  function availablePlatforms(state){return Object.keys(platforms).filter(function(id){return state.year>=platformYears[id]}).map(function(id){return {id:id,name:platforms[id],from:platformYears[id]}})}
  function nameAvailability(name,year){var blocked=futureNameTerms.find(function(rule){return year<rule.from&&rule.pattern.test(name)});return blocked?{ok:false,message:'该产品名称所代表的技术需到 '+blocked.from+' 年后才可立项'}:{ok:true,message:''}}
  // 年代指数：自研链路的所有名义值（立项费、研发月费、产线投资、物料价、产品定价）统一挂到它上面。
  // 1984 = 1、2026 ≈ 5.97，与商业项目报价同一口径。挂同一条指数后，自研的毛利率与回报周期
  // 跨年代恒定，不再是"1984 年研发贵到离谱、2026 年又接近免费"。
  function eraIndex(year){return window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(year):1}
  function eraAmount(value,year){return Math.max(10,Math.round(Number(value)*eraIndex(year)/10)*10)}
  // 游戏组合新鲜感：只读取过去 24 个月的真实发布记录，并只在原需求系数上打折。
  // 旧产品的 theme/content/platform 任一缺失时，该维度不参与匹配，绝不把缺失值伪造成空字符串组合。
  function gameFreshness(state,options,excludeId){
    var choice=options||{},type=canonicalType(choice.type),applies=type==='game-pc'||type==='game-gameconsole',windowMonths=24;
    if(!applies)return {applies:false,count:0,factor:1,windowMonths:windowMonths,reason:'仅游戏产品适用组合新鲜感'};
    var currentYear=Number(state&&state.year),currentMonth=Number(state&&state.month),products=state&&state.operations&&Array.isArray(state.operations.products)?state.operations.products:[];
    if(!Number.isFinite(currentYear)||!Number.isFinite(currentMonth)||currentMonth<1||currentMonth>12)return {applies:true,count:0,factor:1,windowMonths:windowMonths,reason:'过去24个月没有相同组合，需求保持新鲜'};
    var current=currentYear*12+currentMonth-1,line=productLineOf(type),count=products.reduce(function(total,p){
      if(!p||excludeId!==undefined&&excludeId!==null&&p.id===excludeId||productLineOf(p.type)!==line)return total;
      var matched=['theme','content','platform'].every(function(key){return choice[key]===undefined||choice[key]===null||p[key]===undefined||p[key]===null||choice[key]===p[key]});
      if(!matched)return total;
      var released=typeof p.released==='string'?p.released.match(/(\d{4})\s*年\s*(\d{1,2})\s*月/):null,releasedYear=released?Number(released[1]):Number(p.releasedYear),releasedMonth=released?Number(released[2]):1;
      if(!Number.isFinite(releasedYear)||!Number.isFinite(releasedMonth)||releasedMonth<1||releasedMonth>12)return total;
      var age=current-(releasedYear*12+releasedMonth-1);
      return age>=0&&age<windowMonths?total+1:total;
    },0),factor=count===0?1:count===1?.9:count===2?.78:.65;
    return {applies:true,count:count,factor:factor,windowMonths:windowMonths,reason:count===0?'过去24个月没有相同组合，需求保持新鲜':'过去24个月已有 '+count+' 款相同组合，需求系数 ×'+factor};
  }
  function conceptPreview(type,options,year,state){
    var choice=options||{},route=routes[choice.route]?choice.route:'balanced',audience=audiences[choice.audience]?choice.audience:'business',requested=platforms[choice.platform]?choice.platform:'desktop',currentYear=Number(year)||1984,platform=currentYear>=platformYears[requested]?requested:'desktop',effect=routeEffects[route],t=types[type];
    var theme=themes[type]&&themes[type][choice.theme]&&(function(){var g=themeUnlocked(state,type,choice.theme);return g.ok})()?choice.theme:(function(){var open=availableThemes(state,type).filter(function(x){return x.unlocked});return open.length?open[0].id:Object.keys(themes[type]||{})[0]})();
    if(!t)return null;
    var content=gameContentFor(type,choice.content,currentYear),contentId=content?Object.keys(gameContents).find(function(id){return gameContents[id]===content}):'',contentFit=content?content.fit[audience]:0;
    var exp=(state&&Number.isFinite(Number(year)))?trackExpLevel(state,type):0,synergy=route==='performance'&&audience==='professional'||route==='value'&&audience==='consumer'?6:route==='balanced'?3:0,insight=(state&&Number.isFinite(Number(year)))?agencyInsightLevel(state,type):0;
    var score=Math.max(30,Math.min(95,58+audienceFit[type][audience]+platformFit[type][platform]+themeFit[type][theme][audience]+contentFit+synergy+exp+insight)),grade=score>=85?'S':score>=75?'A':score>=62?'B':'C',labels={S:'黄金组合',A:'强势组合',B:'稳健组合',C:'小众组合'};
    var contentText=content?' × '+content.name:'',baseDemandMultiplier=Math.round(effect.demand*(.7+score/250)*100)/100,freshness=gameFreshness(state,{type:type,theme:theme,content:contentId,platform:platform}),combo=matchBenchmarkCombo(type,theme,contentId,platform,audience,state),comboFit=combo?combo.fitBonus:0;
    return {type:type,typeName:typeName(type,currentYear),productLine:productLineOf(type),theme:theme,insight:insight,themeName:themes[type][theme],content:contentId,contentName:content?content.name:'',route:route,audience:audience,platform:platform,cost:Math.max(10,Math.round(eraAmount(30000+effect.cost,currentYear)*(1-exp*TRACK_EXP_COST_DISCOUNT)/10)*10),score:score,grade:grade,label:labels[grade],combo:combo,description:score>=75?themes[type][theme]+contentText+'面向'+audiences[audience]+'、'+platforms[platform]+'定位清晰，适合采用'+routes[route]+'。':'目标用户、内容题材与平台适配偏弱，需要依靠研发决策和推广补足。',marketFit:Math.min(120,score+25+comboFit),price:Math.round(t.basePrice*effect.price*eraIndex(currentYear)/10)*10,priceMultiplier:effect.price,trackExp:exp,baseDemandMultiplier:baseDemandMultiplier,demandMultiplier:Math.round(baseDemandMultiplier*freshness.factor*100)/100,freshness:freshness,track:trackProfile(type),effects:{tech:effect.tech,creative:effect.creative,experience:effect.experience,completeness:effect.completeness,defects:effect.defects}}
  }
  // 五轨 decisions/marketShiftPlans/lateResearchPlans。
  // PC 路径（hardware-pc/game-pc）直接沿用老硬件/游戏数据；游戏硬件/游戏机游戏暂用相近数据，
  // 阶段 2 档位扫描后细调——游戏硬件与 PC 硬件语义相近（都是"硬件生产"），游戏机游戏与 PC 游戏也共用研发流程。
  var marketShiftPlans={
    'hardware-pc':{title:'市场需求发生变化',signals:{business:'企业客户更关注部署成本与长期运行稳定性。',consumer:'大众用户偏好省电、易用的标准配置。',professional:'专业用户更看重性能余量，不愿为精简规格牺牲能力。'},options:{
      portable:{name:'低功耗与易部署',cost:10000,direction:'低功耗易部署',desc:'重做功耗与兼容验证；降低缺陷，但专业用户可能不接受性能取舍。',effects:{progress:-12,defects:-2},fit:{business:8,consumer:6,professional:-3}},
      hold:{name:'保留现有规格',cost:0,desc:'保持已有定位与研发进度，等待发布后验证需求。',effects:{}},
      trim:{name:'精简首发规格',cost:0,direction:'标准规格优先',desc:'减少部件组合，加快交付；专业场景覆盖随之减少。',effects:{progress:8,defects:-2},fit:{business:-2,consumer:2,professional:-5}}
    }},
    'hardware-game':{title:'市场需求发生变化',signals:{business:'商用客户关注稳定供货与平台授权。',consumer:'玩家偏好主流机型适配与首发期热点。',professional:'硬核玩家关注性能与外设兼容性。'},options:{
      portable:{name:'主流机型适配优先',cost:10000,direction:'主流机型优先',desc:'重做对 NPC 主机的适配验证；缺陷降低，但专业机型覆盖可能减少。',effects:{progress:-12,defects:-2},fit:{business:6,consumer:8,professional:-3}},
      hold:{name:'保留当前规格',cost:0,desc:'保持与目标平台的兼容性不变，等待发布后验证需求。',effects:{}},
      trim:{name:'精简首发机型',cost:0,direction:'精简机型优先',desc:'减少支持机型数量，加快交付；但商用客户可能不接受。',effects:{progress:8,defects:-2},fit:{business:-3,consumer:2,professional:-5}}
    }},
    software:{title:'市场需求发生变化',signals:{business:'企业客户希望减少高频工作中的重复操作。',consumer:'大众用户偏好清晰、上手快的操作流程。',professional:'专业用户仍需要完整功能与灵活配置。'},options:{
      portable:{name:'优化高频工作流',cost:10000,direction:'高频工作流优先',desc:'重构常用操作，提升目标用户契合；改动会新增适配缺陷。',effects:{progress:-12,defects:1},fit:{business:8,consumer:6,professional:1}},
      hold:{name:'保留现有流程',cost:0,desc:'不改动已有业务方案，继续按当前定位研发。',effects:{}},
      trim:{name:'缩减边缘功能',cost:0,direction:'核心功能优先',desc:'减少测试范围换取更快交付，但复杂业务支持变少。',effects:{progress:8,defects:-2},fit:{business:-2,consumer:2,professional:-4}}
    }},
    'game-pc':{title:'市场需求发生变化',signals:{business:'机构客户关注固定场景适配，短局化未必增加价值。',consumer:'大众玩家希望单局更短、操作更容易上手。',professional:'核心玩家偏好系统深度与可反复钻研的内容。'},options:{
      portable:{name:'短局与快速上手',cost:10000,direction:'短局易上手',desc:'重做节奏和引导，吸引大众玩家；增加测试负担，核心玩家可能流失。',effects:{progress:-10,defects:2},fit:{business:0,consumer:8,professional:-4}},
      hold:{name:'保留核心玩法',cost:0,desc:'保留原有玩法深度和制作进度，不追逐当前偏好。',effects:{}},
      trim:{name:'收敛首发内容',cost:0,direction:'核心内容首发',desc:'削减关卡和外围系统，尽快交付；内容规模下降会影响用户契合。',effects:{progress:8,defects:-2},fit:{business:0,consumer:-2,professional:-6}}
    }},
    'game-gameconsole':{title:'市场需求发生变化',signals:{business:'商用渠道关注内容合规与发行档期。',consumer:'玩家偏好与同主机首发作品差异化。',professional:'硬核玩家关注操作手感与成就深度。'},options:{
      portable:{name:'轻量级与多平台',cost:10000,direction:'轻量多平台',desc:'精简玩法深度，覆盖休闲玩家；核心玩家可能觉得太浅。',effects:{progress:-10,defects:2},fit:{business:2,consumer:8,professional:-4}},
      hold:{name:'保留主机核心体验',cost:0,desc:'保留为锁平台设计的玩法深度与节奏。',effects:{}},
      trim:{name:'收敛首发内容',cost:0,direction:'首发内容优先',desc:'削减周边系统，尽快交付；核心玩家会觉得内容单薄。',effects:{progress:8,defects:-2},fit:{business:0,consumer:-2,professional:-6}}
    }}
  };
  var lateResearchPlans={
    technicalIncident:{
      'hardware-pc':{title:'研发技术瓶颈',issue:'电源与部件兼容验证未通过，长期运行和量产稳定性存在风险。',options:{
        repair:{name:'电源与兼容专项攻关',cost:12000,desc:'重新验证关键部件组合，追加投入和进度换取技术提升与故障减少。',effects:{progress:-10,tech:8,completeness:4,defects:-5}},
        delay:{name:'延长稳定性验证',cost:6000,desc:'用更长的验证周期补齐长期运行测试，完整性提升更大。',effects:{progress:-16,tech:2,completeness:8,defects:-4}},
        accept:{name:'保留兼容风险转测',cost:0,desc:'继续推进测试，但未解决的兼容问题增加缺陷并降低用户契合。',effects:{progress:6,completeness:-3,defects:4,marketFit:-5}}
      }},
      'hardware-game':{title:'研发技术瓶颈',issue:'与 NPC 主机的 SDK 接入未通过量产稳定性验证，存在返修风险。',options:{
        repair:{name:'主机 SDK 接入攻关',cost:12000,desc:'重新适配目标主机 SDK，追加投入换取技术提升与缺陷减少。',effects:{progress:-10,tech:8,completeness:4,defects:-5}},
        delay:{name:'扩展平台适配测试',cost:6000,desc:'延长平台适配与长局运行测试，提升完整性。',effects:{progress:-16,tech:2,completeness:8,defects:-4}},
        accept:{name:'保留适配风险转测',cost:0,desc:'继续推进测试，未解决的适配问题增加缺陷并降低用户契合。',effects:{progress:6,completeness:-3,defects:4,marketFit:-5}}
      }},
      software:{title:'研发技术瓶颈',issue:'核心模块出现性能瓶颈，复杂业务与不同运行环境下表现不一致。',options:{
        repair:{name:'核心模块重构',cost:12000,desc:'重构瓶颈模块，牺牲进度集中修复缺陷并提升技术基础。',effects:{progress:-8,tech:7,completeness:3,defects:-4}},
        delay:{name:'扩大环境回归验证',cost:6000,desc:'增加不同环境与工作流的回归验证，用时间改善体验和完整性。',effects:{progress:-14,tech:2,experience:5,completeness:6,defects:-3}},
        accept:{name:'记录限制继续转测',cost:0,desc:'把已知限制带入后续测试，保留进度但承担缺陷与契合损失。',effects:{progress:6,completeness:-2,defects:3,marketFit:-4}}
      }},
      'game-pc':{title:'研发技术瓶颈',issue:'渲染与输入响应不稳定，长局运行可能出现卡顿和操作失灵。',options:{
        repair:{name:'性能与输入专项修复',cost:12000,desc:'集中处理帧率与输入问题，追加投入改善技术、手感和稳定性。',effects:{progress:-10,tech:6,experience:4,completeness:2,defects:-5}},
        delay:{name:'追加长局试玩验证',cost:6000,desc:'扩大长局试玩，花更多时间验证操作体验与流程完整性。',effects:{progress:-14,experience:7,completeness:5,defects:-3}},
        accept:{name:'保留已知问题转测',cost:0,desc:'快速进入测试，但卡顿和操作问题会损害体验与玩家契合。',effects:{progress:8,experience:-3,completeness:-2,defects:4,marketFit:-6}}
      }},
      'game-gameconsole':{title:'研发技术瓶颈',issue:'在锁定主机上的渲染与输入未通过稳定性验证，存在主机用户口碑风险。',options:{
        repair:{name:'主机性能与输入修复',cost:12000,desc:'集中处理锁主机上的帧率与输入问题，追加投入改善稳定性。',effects:{progress:-10,tech:6,experience:4,completeness:2,defects:-5}},
        delay:{name:'追加主机长局验证',cost:6000,desc:'扩大主机长局试玩，花更多时间验证操作体验与流程完整性。',effects:{progress:-14,experience:7,completeness:5,defects:-3}},
        accept:{name:'保留已知问题转测',cost:0,desc:'快速进入测试，但卡顿和操作问题会损害主机用户口碑。',effects:{progress:8,experience:-3,completeness:-2,defects:4,marketFit:-6}}
      }}
    },
    testing:{
      'hardware-pc':{title:'测试验收',options:{
        fix:{name:'兼容性与可靠性验收',desc:'将最后验收资源集中于部件兼容与运行可靠性，优先降低故障。',effects:{tech:1,completeness:6,defects:-7}},
        polish:{name:'安装与维护体验验收',desc:'重点完善安装步骤、维护提示和操作体验，兼顾少量缺陷修复。',effects:{experience:6,completeness:3,defects:-3}},
        launch:{name:'按规格完成验收',desc:'重点校对技术规格与交付清单，保留已有缺陷进入发布评审。',effects:{tech:3,completeness:2}}
      }},
      'hardware-game':{title:'测试验收',options:{
        fix:{name:'主机兼容与可靠性验收',desc:'集中资源验证与 NPC 主机的兼容与运行可靠性，优先降低故障。',effects:{tech:1,completeness:6,defects:-7}},
        polish:{name:'主机外设体验验收',desc:'重点完善主机外设体验，兼顾少量缺陷修复。',effects:{experience:6,completeness:3,defects:-3}},
        launch:{name:'按规格完成验收',desc:'重点校对主机适配规格与交付清单，保留已有缺陷进入发布评审。',effects:{tech:3,completeness:2}}
      }},
      software:{title:'测试验收',options:{
        fix:{name:'数据与功能回归验收',desc:'集中检查数据处理与功能回归，减少遗留缺陷并补齐交付。',effects:{completeness:5,defects:-6}},
        polish:{name:'工作流与易用性验收',desc:'以高频任务完成体验为重点，优化工作流并修复部分问题。',effects:{experience:8,completeness:2,defects:-3}},
        launch:{name:'按需求清单验收',desc:'重点核对技术实现和需求清单，已有缺陷留待发布前追加测试。',effects:{tech:2,completeness:3}}
      }},
      'game-pc':{title:'测试验收',options:{
        fix:{name:'存档与流程完整性验收',desc:'重点检查存档和关卡流程，优先保障内容可完整体验。',effects:{completeness:6,defects:-5}},
        polish:{name:'节奏与操作手感验收',desc:'集中打磨节奏、反馈和操作手感，缺陷修复范围较小。',effects:{creative:4,experience:8,defects:-2}},
        launch:{name:'按首发范围验收',desc:'校对核心内容表达与首发清单，保留现有缺陷进入发布评审。',effects:{creative:2,completeness:3}}
      }},
      'game-gameconsole':{title:'测试验收',options:{
        fix:{name:'主机流程完整性验收',desc:'重点检查主机版本的存档与关卡流程，优先保障内容可完整体验。',effects:{completeness:6,defects:-5}},
        polish:{name:'主机节奏与操作手感验收',desc:'集中打磨主机操作手感，缺陷修复范围较小。',effects:{creative:4,experience:8,defects:-2}},
        launch:{name:'按主机首发范围验收',desc:'校对主机核心内容表达与首发清单，保留现有缺陷进入发布评审。',effects:{creative:2,completeness:3}}
      }}
    }
  };
  var decisions={
    prototype:{title:'产品功能取舍',options:featurePlans},
    marketShift:marketShiftPlans['hardware-pc'],
    technicalIncident:lateResearchPlans.technicalIncident['hardware-pc'],
    testing:lateResearchPlans.testing['hardware-pc']
  };
  // 老 key 别名
  marketShiftPlans.hardware=marketShiftPlans['hardware-pc'];
  marketShiftPlans.game=marketShiftPlans['game-pc'];
  lateResearchPlans.technicalIncident.hardware=lateResearchPlans.technicalIncident['hardware-pc'];
  lateResearchPlans.technicalIncident.game=lateResearchPlans.technicalIncident['game-pc'];
  lateResearchPlans.testing.hardware=lateResearchPlans.testing['hardware-pc'];
  lateResearchPlans.testing.game=lateResearchPlans.testing['game-pc'];
  var focusPlans={pricing:{name:'统一调价 +10%',desc:'按现价×110%取整到十元，受普通售价上限限制；高价保持不变，已签订单不变。',effect:'在售产品售价最高上调 10%，市场需求随价格变化'},discount:{name:'让利拓客 · 降价约 5%',desc:'在售产品按现价约95%取整，不能低于售价下限；需求可能增加，但单件毛利下降，已签订单不变。',effect:'在售产品降价约 5%，以毛利换取需求'},supply:{name:'代工成本锁价 3 个月',desc:'锁定当前代工成本中的年代与通胀因素 3 个月；代工厂加急费、许可和团队折扣仍会影响最终报价。',effect:'代工成本基础系数锁定 3 个月'},morale:{name:'生活补贴 · 士气 +6',desc:'按当年工资水平向全体员工发放补贴；每人士气最多提升6点，上限100。全员无提升时不执行。',effect:'全体员工士气 +6'},outreach:{name:'客户走访 · 维护关系',desc:'按当年工资水平支付走访费用，提升客户关系与满意度；不保证立即产生订单。',effect:'客户关系 +4，满意度 +2'},expansion:{name:'开拓市场 · 新客触达',desc:'投入新客户渠道，未来3次月结的直营与新增订单需求提高15%；实际成交仍受库存限制。',effect:'未来3个月直营与新增订单需求 +15%'},sales:{name:'销售攻坚 · 员工增销',desc:'安排销售部员工集中跟进门店与客户订单，按团队工资支付一次激励；能力和士气决定本月增幅。',effect:'本月直营与新增订单需求随销售团队提升'},research:{name:'研发质控 · 攻克缺陷',desc:'追加当前研发月投入的25%，提升技术并减少缺陷；仅对有团队、正常推进的自研项目有效。',effect:'项目技术 +3，缺陷 -2'}};
  var supplierPlans={increase:{name:'增加采购份额',share:70,cost:5000,priceFactor:.97,reliability:-2,note:'用三个月采购承诺换取 3% 报价优惠，但集中度风险上升。'},hold:{name:'采用标准合作',share:50,cost:0,priceFactor:1,reliability:0,note:'恢复标准价格比例和可靠性，替换原策略的额外折扣或交付加成。'},diversify:{name:'降低份额并引入备选',share:30,cost:8000,priceFactor:1,reliability:5,note:'支付供应切换成本，提高交付韧性并降低集中度。'}};
  function ensure(state){if(!state.operations)state.operations={inventory:{chip:0,display:0,media:0},orders:[],receipts:[],supplierStats:{},orderSeq:0,project:null,products:[],batch:null,capacity:300,lines:1,pendingLine:null,qualityIncident:null,productionHistory:[],batchSeq:0,mode:'steady',history:[]};var o=state.operations;if(!o.inventory)o.inventory={chip:0,display:0,media:0};if(!Array.isArray(o.orders))o.orders=[];if(!Array.isArray(o.receipts))o.receipts=[];if(!o.supplierStats)o.supplierStats={};if(!o.supplierPolicies)o.supplierPolicies={};if(!Array.isArray(o.supplierPolicyHistory))o.supplierPolicyHistory=[];if(!Array.isArray(o.supplierPerformanceHistory))o.supplierPerformanceHistory=[];if(!Array.isArray(o.inventoryAuditHistory))o.inventoryAuditHistory=[];if(!Number.isFinite(o.lastInventoryAuditMonth))o.lastInventoryAuditMonth=-1;if(!Number.isFinite(o.orderSeq))o.orderSeq=0;if(!Number.isFinite(o.supplyLockMonths))o.supplyLockMonths=0;if(!Number.isFinite(o.supplyLockMultiplier))o.supplyLockMultiplier=1;if(typeof o.lastFocusPeriod!=='string')o.lastFocusPeriod='';o.orders.forEach(function(x){if(!x.status){var s=supplier(x.materialId,x.supplierId);x.status='in_transit';x.total=x.price*x.qty;x.paid=x.total;x.balance=0;x.reliability=s?s.reliability:100;x.riskRoll=0;x.resolvedRisk=true;x.hadException=false}});if(!Array.isArray(o.products))o.products=[];if(!Array.isArray(o.discoveredCombos))o.discoveredCombos=[];if(!Array.isArray(o.history))o.history=[];if(!Array.isArray(o.productionHistory))o.productionHistory=[];if(!Number.isFinite(o.batchSeq))o.batchSeq=0;if(!modes[o.mode])o.mode='steady';if(!Number.isFinite(o.capacity))o.capacity=300;if(!Number.isFinite(o.lines))o.lines=Math.max(1,Math.round(o.capacity/300));if(o.batch&&!o.batch.id){o.batch.id='B-LEGACY';o.batch.qualityRoll=100;o.batch.defectRate=0}if(o.project){var p=o.project;if(!Array.isArray(p.milestones))p.milestones=[];if(!Number.isFinite(p.marketFit))p.marketFit=100;if(!Number.isFinite(p.extraTests))p.extraTests=0;if(!routes[p.route])p.route='balanced';if(!audiences[p.audience])p.audience='business';if(!platforms[p.platform])p.platform='desktop';if(typeof p.marketShiftSeen!=='boolean')p.marketShiftSeen=p.milestones.indexOf('marketShift')>=0;if(typeof p.technicalIncidentSeen!=='boolean')p.technicalIncidentSeen=p.milestones.indexOf('technicalIncident')>=0;if(typeof p.marketDirection!=='string')p.marketDirection=routes[p.route]+' × '+audiences[p.audience];if(!Number.isFinite(p.scopeBudget))p.scopeBudget=0;if(!Number.isFinite(p.scopeBudgetPaid))p.scopeBudgetPaid=0;if(!Number.isFinite(p.scopeBudgetRemaining))p.scopeBudgetRemaining=0;if(!Number.isFinite(p.scopeInstallmentsLeft))p.scopeInstallmentsLeft=0;if(!Number.isFinite(p.scopeDelayMonths))p.scopeDelayMonths=0}o.products.forEach(function(p){if(!Number.isFinite(p.invested))p.invested=30000;if(!Number.isFinite(p.defects))p.defects=0;if(!Number.isFinite(p.marketFit))p.marketFit=100;if(!Number.isFinite(p.sold))p.sold=0;if(!Number.isFinite(p.revenue))p.revenue=0;if(!p.review)p.review={total:Math.max(4,Math.min(40,Math.round((p.score||0)/2.5)))};if(LEGACY_TYPE[p.type])p.type=LEGACY_TYPE[p.type];if(p.type==='software'){if(!Number.isFinite(p.techDebt))p.techDebt=Math.min(40,Math.max(0,Number(p.defects)||0)*5);if(!Number.isFinite(p.refactorCount))p.refactorCount=0;if(typeof p.debtIncidentSeen!=='boolean')p.debtIncidentSeen=false}if(!p.ecosystem)p.ecosystem={kind:'platform',id:'desktop',synced:true}});if(!o.proposalResearch)o.proposalResearch={active:null,results:[]};if(!Array.isArray(o.proposalResearch.results))o.proposalResearch.results=[];return state}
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
  function supplierPolicyPreview(state,supplierId,planId){var performance=supplierPerformance(state,supplierId),plan=Object.prototype.hasOwnProperty.call(supplierPlans,planId)?supplierPlans[planId]:null,current=performance&&activeSupplierPolicy(state,supplierId),message=!performance?'供应商不存在':!plan?'采购策略不存在':current&&current.updatedMonth===state.months?'本月已经调整过该供应商策略':state.cash<plan.cost?'现金不足，无法执行供应策略':'';if(!performance||!plan)return {ok:false,message:message};var nextQuote=quote(state,performance.materialId,supplierId,plan),reliability=nextQuote.reliability,quotePrice=nextQuote.price;return {ok:!message,message:message,supplier:performance,planId:planId,plan:plan,beforeCash:state.cash,afterCash:state.cash-plan.cost,currentShare:performance.targetShare,nextShare:plan.share,currentPrice:quote(state,performance.materialId,supplierId).price,quotePrice:quotePrice,deliveryRisk:reliability>=97?'低':reliability>=92?'中':'高',exceptionRisk:performance.exceptionRate===null?'暂无样本':performance.exceptionRate<=2?'低':performance.exceptionRate<=5?'中':'高',reliability:reliability,expiresMonth:state.months+3}}
  function applySupplierPolicy(state,supplierId,planId){var q=supplierPolicyPreview(state,supplierId,planId);if(!q.ok)return q;var o=state.operations;Cash.change(state, (q.afterCash)-state.cash, "供应商管理");o.supplierPolicies[supplierId]={id:planId,name:q.plan.name,share:q.plan.share,priceFactor:q.plan.priceFactor,reliability:q.plan.reliability,updatedMonth:state.months,expiresMonth:q.expiresMonth};o.supplierPolicyHistory.unshift({date:state.year+'年'+state.month+'月',supplierId:supplierId,supplier:q.supplier.name,plan:q.plan.name,share:q.plan.share,cost:q.plan.cost});o.history.unshift({date:state.year+'年'+state.month+'月',text:q.supplier.name+'采购策略调整为“'+q.plan.name+'”'});return {ok:true,message:'供应策略已生效，未来 3 个月影响报价与交付风险',preview:q}}
  function recordSupplierPerformance(state){var o=ensure(state).operations;Object.keys(materials).forEach(function(materialId){materials[materialId].suppliers.forEach(function(s){var p=supplierPerformance(state,s.id),row={month:state.months,supplierId:s.id,cleanDeliveryRate:p.cleanDeliveryRate,sampleSize:p.sampleSize,exceptionRate:p.exceptionRate,avgPrice:p.avgPrice},index=o.supplierPerformanceHistory.findIndex(function(x){return x.month===state.months&&x.supplierId===s.id});if(index>=0)o.supplierPerformanceHistory[index]=row;else o.supplierPerformanceHistory.push(row)})});if(o.supplierPerformanceHistory.length>72)o.supplierPerformanceHistory=o.supplierPerformanceHistory.slice(-72)}
  // 供应保护是**双通道设计**，不是重复状态（P2-2 复核结论，勿合并）：
  // ① progression.economy.supplyLockMonths——宏观策略/历史事件的 CPI 豁免（系数恒为 1）；
  // ② operations.supplyLockMonths + supplyLockMultiplier——月度重点"供应锁价"（可带 <1 的优惠系数，与事件叠加时取更优）。
  // effectiveSupplyMultiplier 的 Math.min 是两通道取优的正确语义；分层断言见 progression-test.js 叠加用例。
  function effectiveSupplyMultiplier(state){var o=state.operations||{},e=state.progression&&state.progression.economy,current=window.ProgressionGame?ProgressionGame.purchaseMultiplier(state):1;if(!(o.supplyLockMonths>0))return current;var locked=Number.isFinite(o.supplyLockMultiplier)?o.supplyLockMultiplier:1;return e&&e.supplyLockMonths>0?1:locked}
  function quote(state,materialId,supplierId,policyOverride){var s=supplier(materialId,supplierId);if(!s)return null;var policy=policyOverride===undefined?activeSupplierPolicy(state,supplierId):policyOverride,progression=effectiveSupplyMultiplier(state),crisis=supplyCrisisFactor(state,materialId),integration=window.CompanyGame?1-CompanyGame.acquisitionBonus(state,'supply'):1,talentDiscount=window.TalentGame&&TalentGame.hasSpecialty(state,'供应链','成本控制')? .97:1,multiplier=progression*integration*(window.ReportGame?ReportGame.licenseMultiplier(state,'material'):1)*((state.market&&state.market.jointPurchaseMonths)>0?.95:1)*(policy?policy.priceFactor:1)*talentDiscount*crisis.priceFactor,reliability=Math.max(70,Math.min(100,s.reliability+(policy?policy.reliability:0)-crisis.reliabilityCut));return {price:Math.ceil(s.price*multiplier),basePrice:s.price,multiplier:multiplier,talentDiscount:talentDiscount,delivery:s.delivery+crisis.deliveryPlus,crisis:crisis.crises.length?{titles:crisis.crises.map(function(c){return c.title})}:null,reliability:reliability,name:s.name,policy:policy}}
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
  function productStartPreview(state,name,type,options,investment){ensure(state);var clean=String(name||'').trim(),t=types[type]||(LEGACY_TYPE[type]&&types[LEGACY_TYPE[type]]),platform=options&&options.platform||'desktop',archetype=window.HistoryGame&&options&&options.archetypeId?HistoryGame.product(options.archetypeId):null,available=platforms[platform]&&state.year>=platformYears[platform],themeOk=(function(){if(!options||!options.theme)return true;if(!(themes[type]&&themes[type][options.theme]))return false;return themeUnlocked(state,type,options.theme).ok})(),themeGate=(options&&options.theme&&themes[type]&&themes[type][options.theme])?themeUnlocked(state,type,options.theme):null,archetypeOk=!archetype||HistoryGame.isAvailable(archetype,state.year),nameCheck=nameAvailability(clean,state.year),preview=t&&available?conceptPreview(type,options,state.year,state):null,cost=Number.isFinite(investment)?Math.max(0,Math.round(investment)):preview?preview.cost:0;var _seq=resolveSequel(state,options),_p=_seq.parent,_inh=_seq.inh,_isSeq=_seq.isSeq,_isPort=_seq.isPort;cost=Math.round(cost*_seq.costFactor);
  // #P3 模拟技术授权：勾选 purchaseLicense 后立项费再 ×1.5，现金不足时按"现金不足"提示。
  var _purchaseLicense=!!(options&&options.purchaseLicense);if(_purchaseLicense)cost=Math.round(cost*LICENSE_COST_FACTOR);
  // P1-A7（2026-11-30 修复审查）：清华高材生出身的「研发立项 9 折」此前只写不读——开局选择页承诺了却从不生效。
  // 只折基础立项费（含授权）；下一行的资质费是第三方收费，按其注释不打折。
  var _originResearchDiscount=Number(state.progression&&state.progression.origin&&state.progression.origin.researchDiscount)||1;
  if(_originResearchDiscount<1)cost=Math.round(cost*_originResearchDiscount);
  // P2-3 首次进入该赛道的一次性资质费并入立项总账（不打折、单独列一行给玩家看）。
  var _cert=certQuote(state,type),_certFee=(_cert&&!_cert.owned)?_cert.fee:0;cost=cost+_certFee;
  var safety=state.companyFinance&&state.companyFinance.safetyCash||0,teamCount=state.talent&&Array.isArray(state.talent.employees)?state.talent.employees.length:null,_leaseBlock=window.CompanyGame&&CompanyGame.officeLeaseBlocked?CompanyGame.officeLeaseBlocked(state):'',message=_p&&(_p.status==='retired'||((_p.score||0)<SEQUEL_MIN_SCORE&&(_p.sold||0)<SEQUEL_MIN_SOLD))?'所选产品未达续作门槛（评审≥'+SEQUEL_MIN_SCORE+' 或 累计销量≥'+SEQUEL_MIN_SOLD+'）':_p&&options&&options.kind==='port'&&platform===_p.platform?'移植需要选择与原产品不同的平台':_purchaseLicense&&(_p||(options&&options.kind==='sequel'||options.kind==='port'))?'购买授权不能与续作/移植同时使用':_leaseBlock?_leaseBlock:state.operations.project?'已有自研项目正在进行':state.operations.proposalResearch.active?'用户访谈尚未完成，请进入下个月查看结果后再立项':!t?'请选择产品类型':!themeOk?(themeGate&&themeGate.reason?themeGate.reason:'该产品类别不支持所选核心题材'):!platforms[platform]?'请选择目标平台':!available?platforms[platform]+'需到 '+platformYears[platform]+' 年后才可立项':!archetypeOk?'该时代产品当前尚未上市或已经退出主流市场':archetype&&(archetype.type!==type||archetype.platform!==platform)?'产品类别或平台与所选时代产品不一致':clean.length<2||clean.length>24?'产品名称需要 2—24 个字':!nameCheck.ok?nameCheck.message:teamCount===0?'当前没有可投入研发的员工':state.cash<cost?'现金不足，无法立项':'';return {ok:!message,message:message,name:clean,type:type,typeName:archetype?archetype.name:t&&typeName(type,state.year),archetype:archetype,preview:preview,cost:cost,monthlyCost:eraAmount(10000,state.year),afterCash:state.cash-cost,safetyCash:safety,belowSafety:state.cash-cost<safety,teamCount:teamCount,seq:_seq,inh:_inh,isSeq:_isSeq,isPort:_isPort,purchaseLicense:_purchaseLicense,licenseFee:_purchaseLicense?cost:0,cert:_cert,certFee:_certFee}}
  function researchFit(employee){return employee.dept==='研发部'?1:employee.dept==='管理部'?.9:employee.dept==='销售部'?.8:.75}
  function specialtyMatches(employee,project){if(!project||employee.dept!=='研发部')return false;var line=productLineOf(project.type);switch(employee.talent){case 'DOS 系统适配':return project.platform==='desktop'&&line!=='game';case '中文办公软件':return project.platform==='desktop'&&line==='software';case '网络协议':return project.platform==='web'||['router','modem','adsl','server'].includes(project.archetypeId)||project.theme==='netdevice';case 'Web 应用开发':return project.platform==='web'&&line==='software';case '云服务架构':return project.platform==='cloud'&&line==='software';case '移动交互':return project.platform==='mobile'&&line!=='hardware';case '模型研发':return ['aichip','codeai','genai','aipc','agentos','robotkit'].includes(project.archetypeId)||project.theme==='aiapp'||project.theme==='aidevice';case '生成式 AI 应用':return ['codeai','genai','agentos'].includes(project.archetypeId)||project.theme==='aiapp';default:return false}}
  // 参考 1996 原作《中关村启示录》科研所长机制：主创能力与赛道特长匹配可提供显著提速与品质上限加成（最高 +25%），不匹配也不卡死。
  function leaderSynergy(employee,project){
    if(!employee)return {speedBoost:0,qualityBoost:0,tier:'none',label:'未指定主创',specMatch:false};
    var spec=specialtyMatches(employee,project),ab=Number(employee.ability)||50;
    if(employee.dept==='研发部'&&spec){
      var sb=Math.round((0.16+Math.min(0.09,Math.max(0,(ab-60)*0.0025)))*1000)/1000;
      var qb=Math.round((0.10+Math.min(0.08,Math.max(0,(ab-60)*0.002)))*1000)/1000;
      return {speedBoost:sb,qualityBoost:qb,tier:'perfect',label:'专长契合 · 领衔攻关（速度 +'+Math.round(sb*100)+'% · 品质 +'+Math.round(qb*100)+'%）',specMatch:true};
    }
    if(employee.dept==='研发部'&&ab>=70){
      var sb2=Math.round((0.08+Math.min(0.06,Math.max(0,(ab-70)*0.002)))*1000)/1000;
      var qb2=Math.round((0.05+Math.min(0.05,Math.max(0,(ab-70)*0.0015)))*1000)/1000;
      return {speedBoost:sb2,qualityBoost:qb2,tier:'strong',label:'研发骨干 · 稳步带队（速度 +'+Math.round(sb2*100)+'% · 品质 +'+Math.round(qb2*100)+'%）',specMatch:false};
    }
    return {speedBoost:0,qualityBoost:0,tier:'base',label:'基础带队（按标准研发效率推进）',specMatch:false};
  }
  function leaderCandidates(state,projectLike){
    var employees=((state&&state.talent&&state.talent.employees)||[]);
    return employees.map(function(e){
      var syn=leaderSynergy(e,projectLike);
      var rank=(syn.tier==='perfect'?200:syn.tier==='strong'?100:0)+(Number(e.ability)||0)*researchFit(e);
      return {employee:e,synergy:syn,rank:rank};
    }).sort(function(a,b){return b.rank-a.rank});
  }
  function defaultProjectTeam(state,project,preferredLeaderId){var employees=((state.talent||{}).employees)||[],ranked=employees.slice().sort(function(a,b){return (b.ability*researchFit(b)*(specialtyMatches(b,project)?1.2:1))-(a.ability*researchFit(a)*(specialtyMatches(a,project)?1.2:1))});var chosen=preferredLeaderId?employees.find(function(e){return e.id===preferredLeaderId}):null;if(chosen)ranked=[chosen].concat(ranked.filter(function(e){return e.id!==chosen.id}));ranked=ranked.slice(0,5);var allocation={};ranked.forEach(function(e,i){allocation[e.id]=i<2?100:50});return {allocation:allocation,leader:ranked[0]?ranked[0].id:''}}
  function projectTeam(state){ensure(state);var p=state.operations.project,employees=((state.talent||{}).employees)||[];if(!p)return {rows:[],active:[],activeCount:0,fte:0,factor:0,qualityFactor:1,average:0,leader:'',leaderBoost:leaderSynergy(null,null)};if(employees.length&&(!p.teamAllocation||!Object.keys(p.teamAllocation).some(function(id){return employees.some(function(e){return e.id===id})&&p.teamAllocation[id]>0}))){var seeded=defaultProjectTeam(state,p);p.teamAllocation=seeded.allocation;p.teamLeader=seeded.leader}var allocation=p.teamAllocation||{},active=employees.filter(function(e){return Number(allocation[e.id])>0});if(active.length&&!active.some(function(e){return e.id===p.teamLeader})){p.teamLeader=active[0].id;allocation[p.teamLeader]=100}var leaderObj=active.find(function(e){return e.id===p.teamLeader})||null,leaderBoost=leaderSynergy(leaderObj,p),fte=active.reduce(function(n,e){return n+Number(allocation[e.id]||0)/100},0),weighted=active.reduce(function(n,e){return n+(e.ability*.7+e.morale*.3)*researchFit(e)*Number(allocation[e.id]||0)/100},0),specialized=active.reduce(function(n,e){return n+(specialtyMatches(e,p)?(e.ability*.7+e.morale*.3)*researchFit(e)*Number(allocation[e.id]||0)/100:0)},0),average=fte?Math.round(active.reduce(function(n,e){return n+(e.ability*.7+e.morale*.3)*Number(allocation[e.id]||0)/100},0)/fte):0,factor=active.length?Math.max(.5,Math.min(1.4,weighted/215))*(1+.1*specialized/Math.max(1,weighted)):state.talent?0:Math.max(.75,Math.min(1.35,(state.ability||70)/70));return {rows:employees.map(function(e){var value=Number(allocation[e.id]||0);return {employee:e,allocation:value,active:value>0,leader:e.id===p.teamLeader,fit:researchFit(e)>=1?'高':researchFit(e)>=.85?'中高':researchFit(e)>=.8?'中':'较低',specialtyMatch:value>0&&specialtyMatches(e,p),synergy:leaderSynergy(e,p)}}),active:active,activeCount:active.length,fte:Math.round(fte*10)/10,factor:Math.round(factor*100)/100,qualityFactor:Math.max(.8,Math.min(1.25,average/70)),average:average,leader:p.teamLeader||'',leaderBoost:leaderBoost}}
  function setProjectLeader(state,employeeId){var p=ensure(state).operations.project;if(!p||p.status!=='developing')return {ok:false,message:'当前研发阶段不能更换项目主创'};var employees=((state.talent||{}).employees)||[],target=employees.find(function(e){return e.id===employeeId});if(!target)return {ok:false,message:'员工不存在'};var team=projectTeam(state);if(p.teamLeader===employeeId)return {ok:true,message:target.name+' 已是当前项目主创',team:team};if(!(Number(p.teamAllocation[employeeId])>0)&&team.activeCount>=5){var drop=team.rows.filter(function(r){return r.active&&!r.leader}).sort(function(a,b){return a.allocation-b.allocation||(a.employee.ability-b.employee.ability)})[0];if(drop)p.teamAllocation[drop.employee.id]=0}p.teamAllocation[employeeId]=100;p.teamLeader=employeeId;var nextTeam=projectTeam(state);return {ok:true,message:'已任命 '+target.name+' 为项目主创 · '+nextTeam.leaderBoost.label,team:nextTeam}}
  function setProjectAllocation(state,employeeId,value){var p=ensure(state).operations.project,count=Math.floor(Number(value));if(!p||p.status!=='developing')return {ok:false,message:'当前研发阶段不能调整团队'};if([0,50,100].indexOf(count)<0)return {ok:false,message:'投入比例仅支持 0%、50% 或 100%'};var team=projectTeam(state),row=team.rows.find(function(x){return x.employee.id===employeeId});if(!row)return {ok:false,message:'员工不存在'};if(row.leader&&count!==100)return {ok:false,message:'项目负责人必须保持 100% 投入'};if(!row.active&&count>0&&team.activeCount>=5)return {ok:false,message:'研发团队最多配置 5 人'};p.teamAllocation[employeeId]=count;team=projectTeam(state);return {ok:true,message:row.employee.name+(count?'研发投入调整为 '+count+'%':'已移出研发团队'),team:team}}
  function startProduct(state,name,type,options,investment){var quote=productStartPreview(state,name,type,options,investment);if(!quote.ok)return {ok:false,message:quote.message};
  // 老 type 兜底迁移到新 key（hardware→hardware-pc, game→game-pc），让后续阶段都按新 key 工作
  var resolvedType=LEGACY_TYPE[quote.type]||quote.type;
  Cash.change(state, (quote.afterCash)-state.cash, "研发立项");if(quote.certFee>0)settleCertOnStart(state,resolvedType,quote.certFee);var seq=resolveSequel(state,options),preview=quote.preview,e=preview.effects,archetypeId=quote.archetype&&quote.archetype.id||'',team=defaultProjectTeam(state,{type:resolvedType,platform:preview.platform,theme:preview.theme,archetypeId:archetypeId},options&&options.leaderId),_comboDim=(preview.combo&&options&&options.theme)?(trackProfile(resolvedType).keyDim||'tech'):'';var _license=!!(options&&options.purchaseLicense);state.operations.projectSeq=(state.operations.projectSeq||0)+1;state.operations.project={id:'RD-'+state.operations.projectSeq,name:quote.name,type:resolvedType,typeName:quote.typeName,theme:preview.theme,themeName:preview.themeName,content:preview.content||'',contentName:preview.contentName||'',archetypeId:archetypeId,archetypeName:quote.archetype&&quote.archetype.name||'',benchmarkComboId:preview.combo?preview.combo.id:'',startedYear:state.year,generation:(seq.isSeq||seq.isPort)?(seq.parent.generation||1)+1:1,parentId:(seq.isSeq||seq.isPort)?seq.parent.id:null,route:preview.route,audience:preview.audience,platform:preview.platform,ecosystem:(options&&options.ecosystem)||{kind:'platform',id:'desktop',synced:true},conceptScore:preview.score,conceptGrade:preview.grade,conceptLabel:preview.label,priceMultiplier:preview.priceMultiplier,conceptDemand:preview.demandMultiplier,progress:seq.isSeq?SEQUEL_START_PROGRESS:(seq.isPort?PORT_START_PROGRESS:(_license?LICENSE_START_PROGRESS:0)),tech:Math.min(100,(seq.inh?seq.inh.tech:(25+e.tech))+(_comboDim==='tech'?5:0)),creative:Math.min(100,(seq.inh?seq.inh.creative:(25+e.creative))+(_comboDim==='creative'?5:0)),experience:Math.min(100,(seq.inh?seq.inh.experience:(25+e.experience))+(_comboDim==='experience'?5:0)),completeness:seq.inh?seq.inh.completeness:(5+e.completeness),defects:seq.inh?seq.inh.defects:e.defects,marketFit:preview.marketFit,marketShiftSeen:!!(seq.isSeq||seq.isPort||_license),technicalIncidentSeen:false,studioEvent:null,studioEventSeen:false,lastEurekaMonth:-9,lastEureka:null,marketDirection:routes[preview.route]+' × '+audiences[preview.audience],milestone:null,milestones:(seq.isSeq||seq.isPort||_license)?['prototype','marketShift']:[],extraTests:0,invested:quote.cost,featureScope:'',featureScopeName:'',scopeBudget:0,scopeBudgetPaid:0,scopeBudgetRemaining:0,scopeInstallmentsLeft:0,scopeDelayMonths:0,teamAllocation:team.allocation,teamLeader:team.leader,suspendedMonths:0,status:'developing',researchWeights:defaultResearchWeights(),licenseInbound:_license?{fee:quote.cost,rate:LICENSE_ROYALTY_RATE,signedMonth:state.months,kind:'purchase'}:null};state.operations.mode='steady';state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'自研产品《'+quote.name+'》以'+preview.label+'正式立项'+(quote.archetype?' · 时代原型 '+quote.archetype.name:'')+(preview.combo?' · 命中时代标杆配方':'')+(_license?'（含模拟技术授权，评分封顶 B 档）':'')});return {ok:true,message:'自研项目已立项，组合评级 '+preview.grade+'，每月选择研发模式推进'}}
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
  function resolveMilestone(state,choice){var preview=milestonePreview(state,choice);if(!preview.ok)return preview;var p=preview.project;Cash.change(state, (preview.afterCash)-state.cash, "研发决策");p.invested+=preview.cost;applyEffects(p,preview.option.effects);if(preview.stage==='prototype'){p.featureScope=choice;p.featureScopeName=preview.option.name;p.scopeBudget=preview.scopeCost;p.scopeBudgetPaid=0;p.scopeBudgetRemaining=preview.scopeCost;p.scopeInstallmentsLeft=preview.scopeCost?2:0;p.scopeDelayMonths=preview.scopeMonths}else if(preview.stage==='marketShift'){p.marketShiftChoice=choice;p.marketDirection=preview.option.direction}else if(preview.stage==='technicalIncident')p.technicalIncidentChoice=choice;p.milestones.push(preview.stage);p.milestone=null;if(preview.stage==='testing'){p.status='ready'}else if(preview.stage==='technicalIncident'&&p.progress>=100){p.status='review';p.milestone='testing'}else{p.status='developing'}state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+p.name+'》完成'+preview.decision.title+'：'+preview.option.name});return {ok:true,message:preview.option.name+'已锁定，研发状态已更新',preview:preview}}
  function reviewScore(p){var scores={tech:Math.max(1,Math.min(10,Math.round(p.tech/10))),creative:Math.max(1,Math.min(10,Math.round(p.creative/10))),experience:Math.max(1,Math.min(10,Math.round(p.experience/10))),completeness:Math.max(1,Math.min(10,Math.round((p.completeness-p.defects*.8)/10)))};scores.total=scores.tech+scores.creative+scores.experience+scores.completeness;return scores}
  function researchMonthlyQuote(state){ensure(state);var p=state.operations.project;if(!p||p.status!=='developing')return {base:0,scope:0,total:0};var team=projectTeam(state);if(!team.factor)return {base:0,scope:0,total:0,paused:true,delay:p.scopeDelayMonths||0};var left=Math.max(1,p.scopeInstallmentsLeft||0),scope=p.scopeBudgetRemaining?Math.ceil(p.scopeBudgetRemaining/left):0;return {base:eraAmount(10000,state.year),scope:scope,total:eraAmount(10000,state.year)+scope,paused:false,delay:p.scopeDelayMonths||0}}
  function testPreview(state){ensure(state);var p=state.operations.project,cost=eraAmount(6000,state.year),message=!p||p.status!=='ready'?'产品尚未进入发布评审':p.extraTests>=3?'追加测试已达到 3 次上限':state.cash<cost?'现金不足，无法追加测试':'';var quote={ok:!message,message:message,project:p,cost:cost,afterCash:state.cash-cost,nextTest:p?(p.extraTests||0)+1:0,defectsBefore:p?p.defects:0,defectsAfter:p?Math.max(0,p.defects-2):0,completenessBefore:p?p.completeness:0,completenessAfter:p?Math.min(100,p.completeness+4):0,experienceBefore:p?p.experience:0,experienceAfter:p?Math.min(100,p.experience+2):0};if(quote.ok&&quote.defectsAfter===quote.defectsBefore&&quote.completenessAfter===quote.completenessBefore&&quote.experienceAfter===quote.experienceBefore){quote.ok=false;quote.message='当前测试指标已达上限，无需追加测试'}return quote}
  function addTest(state){var quote=testPreview(state);if(!quote.ok)return {ok:false,message:quote.message};var p=quote.project;Cash.change(state, (quote.afterCash)-state.cash, "研发测试");p.invested+=quote.cost;p.extraTests=quote.nextTest;p.defects=quote.defectsAfter;p.completeness=quote.completenessAfter;p.experience=quote.experienceAfter;state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+p.name+'》追加第 '+p.extraTests+' 次发布测试'});return {ok:true,message:'追加测试完成：修复缺陷 '+(quote.defectsBefore-quote.defectsAfter)+' 项，完成度 +'+(quote.completenessAfter-quote.completenessBefore)+'，体验 +'+(quote.experienceAfter-quote.experienceBefore)}}
  function releaseTimingPreview(state,p,id){
    var key=launchTimings[id]?id:'auto',def=launchTimings[key],market=state.market||{},releases=Array.isArray(market.npcReleases)?market.npcReleases:[],rivalWindow=!!(market.npcLaunchPressureMonths>0||releases.some(function(x){return x.status==='announced'&&x.targetMonth>=state.months&&x.targetMonth<=state.months+2})),score=Math.max(1,Math.round(reviewScore(p).total*2.5)),eco=p&&p.ecosystem,validEco=false;
    if(eco&&eco.kind==='own_console')validEco=ownConsoles(state).some(function(c){return c.id===eco.id});
    else if(eco&&eco.kind==='npc_product'&&window.MarketGame&&MarketGame.ecosystemStatus)validEco=MarketGame.ecosystemStatus(state,p).volume>1;
    var factor=1,reason='保持既有首发需求。';
    if(key==='headon'){factor=rivalWindow?(score>=75?1.22:.88):1;reason=rivalWindow?(score>=75?'竞品窗口明确，品质评分 '+score+' 达到迎战门槛。':'竞品窗口明确，但品质评分 '+score+' 不足 75，正面迎战会削弱首发。'):'当前没有公开竞品窗口，按常规需求发布。'}
    else if(key==='offpeak'){factor=rivalWindow?1.08:.96;reason=rivalWindow?'避开竞品集中关注期，首发需求稳步提升。':'当前没有竞品窗口，错峰不会凭空创造需求。'}
    else if(key==='ecosystem'){factor=validEco?1.12:.95;reason=validEco?'已绑定有效主机或同步生态，可以承接真实平台需求。':'当前绑定关系不满足生态借势条件。'}
    return {id:key,name:def.name,desc:def.desc,factor:factor,rivalWindow:rivalWindow,validEco:validEco,score:score,reason:reason}
  }
  function productTransitionPreview(state,p,id){
    var products=((state.operations||{}).products)||[],previous=p&&p.parentId?products.find(function(x){return x.id===p.parentId}):null;
    if(!previous&&p&&p.type==='hardware-game')previous=ownConsoles(state).filter(function(x){return x.id!==p.id}).sort(function(a,b){return (Number(b.releasedYear)||0)-(Number(a.releasedYear)||0)})[0]||null;
    var applicable=!!previous&&!!(p.parentId||p.type==='hardware-game'),key=applicable&&transitionPlans[id]?id:'none',def=transitionPlans[key];
    return {applicable:applicable,id:key,name:def.name,desc:def.desc||'普通新品无需处理前代交接。',fit:def.fit,demand:def.demand,parentDemand:def.parentDemand,previous:previous,previousName:previous?previous.name:'',reason:applicable?(previousNameSafe(previous)+' → '+p.name+' · '+def.name):'普通新品无需处理前代交接。'}
  }
  function previousNameSafe(p){return p&&p.name?String(p.name):'前代产品'}
  function releasePreview(state,planId,timingId,transitionId){ensure(state);var p=state.operations.project,plan=launchPlans[planId||'quiet'];if(!p||!plan)return {ok:false,message:!p?'产品尚未达到发布条件':'首发方案不存在'};var review=reviewScore(p),timing=releaseTimingPreview(state,p,timingId),transition=productTransitionPreview(state,p,transitionId),combo=matchBenchmarkCombo(p.type,p.theme,p.content,p.platform,p.audience,state),awarenessBefore=state.market&&state.market.awareness||0,awarenessAfter=state.market?Math.min(100,awarenessBefore+plan.awareness):awarenessBefore,nextFit=Math.min(150,p.marketFit+plan.fit+transition.fit),launchDemand=Math.max(1,Math.round(plan.demand*timing.factor*transition.demand)),safety=state.companyFinance&&state.companyFinance.safetyCash||0,
    tooling=p&&(p.type==='hardware-pc'||p.type==='hardware-game')?toolingQuote(state):null,totalCost=plan.cost+(tooling&&tooling.ok?tooling.fee:0),
    message=p.status!=='ready'?'产品尚未达到发布条件':p.scopeBudgetRemaining>0?'功能范围预算尚未付清':(totalCost>0&&state.cash-totalCost<safety)?'发布后现金将低于安全线':'';
    return {ok:!message,message:message,project:p,plan:plan,timing:timing,transition:transition,combo:combo,launchDemand:launchDemand,review:review,score:Math.max(1,Math.round(review.total*2.5)),afterCash:state.cash-totalCost,safetyCash:safety,tooling:tooling,nextFit:nextFit,fitGain:nextFit-p.marketFit,awarenessBefore:awarenessBefore,awarenessAfter:awarenessAfter,awarenessGain:awarenessAfter-awarenessBefore}}
  function releaseResults(state){ensure(state);return state.operations.releaseResultQueue||(state.operations.releaseResultQueue=[])}
  // 产品 ID 唯一化（2026-09-25 修）：旧式 'P-'+月份在同月发布第二款时会撞 ID
  // （复制发行按 ID 定位产品会被同月前作劫持）。改为月份 + 累计发布序号。
  function release(state,planId,timingId,transitionId){var q=releasePreview(state,planId,timingId,transitionId);if(!q.ok)return q;var p=q.project,t=types[p.type],plan=q.plan,cashBefore=state.cash,awarenessBefore=q.awarenessBefore,_fitBonus=trackFitBonus(p),_combo=q.combo,_comboNew=false;if(_combo){if(!Array.isArray(state.operations.discoveredCombos))state.operations.discoveredCombos=[];if(state.operations.discoveredCombos.indexOf(_combo.id)<0){state.operations.discoveredCombos.push(_combo.id);_comboNew=true}}state.operations.releaseSeq=(state.operations.releaseSeq||0)+1;
    var product={id:'P-'+(state.months+1)+'-'+state.operations.releaseSeq,name:p.name,type:p.type,typeName:p.typeName||typeName(p.type,p.startedYear||state.year),theme:p.theme||'',themeName:p.themeName||'',content:p.content||'',contentName:p.contentName||'',benchmarkCombo:_combo?{id:_combo.id,name:_combo.name,note:_combo.note,firstDiscovery:_comboNew}:null,startedYear:p.startedYear||state.year,releasedYear:state.year,route:p.route,audience:p.audience,platform:p.platform,conceptScore:p.conceptScore||0,conceptGrade:p.conceptGrade||'',conceptDemand:p.conceptDemand||1,generation:p.generation||1,parentId:p.parentId||null,status:'active',score:p.licenseInbound?Math.min(q.score,LICENSE_SCORE_CAP):q.score,review:q.review,price:Math.round(t.basePrice*(p.priceMultiplier||1)*eraIndex(state.year)/10)*10,priceMultiplier:(p.priceMultiplier||1),inventory:0,sold:0,revenue:0,invested:p.invested+plan.cost,tech:p.tech,creative:p.creative,experience:p.experience,completeness:p.completeness,defects:p.defects,techDebt:p.type==='software'?Math.min(40,Math.max(0,Number(p.defects)||0)*5):null,refactorCount:0,debtIncidentSeen:false,toolingYield:q.tooling&&q.tooling.applies?q.tooling.yieldRate:null,toolingDemandFactor:q.tooling&&q.tooling.applies?q.tooling.demandFactor:null,marketFit:Math.min(150,q.nextFit+_fitBonus),trackFitBonus:_fitBonus,trackKeyDim:trackProfile(p.type).keyDimName,marketDirection:p.marketDirection||'',featureScope:p.featureScope||'',featureScopeName:p.featureScopeName||'',technicalIncidentChoice:p.technicalIncidentChoice||'',scopeBudget:p.scopeBudget||0,extraTests:p.extraTests,launchPlan:plan.name,launchTiming:q.timing.id,launchTimingName:q.timing.name,transitionMode:q.transition.id,transitionName:q.transition.name,previousProductId:q.transition.previous?q.transition.previous.id:'',launchDemand:q.launchDemand,launchDemandMonths:4,launchDemandTotalMonths:4,salesHistory:[],lifecycleHistory:[],pricedYear:state.year,released:state.year+'年'+state.month+'月',licenseInbound:p.licenseInbound||null,ecosystem:p.ecosystem||{kind:'platform',id:'desktop',synced:true}};Cash.change(state, (q.afterCash)-state.cash, "产品发布");if(q.tooling&&q.tooling.ok)settleTooling(state,q.tooling);if(state.market)state.market.awareness=q.awarenessAfter;state.operations.products.unshift(product);if(_comboNew){if(Number.isFinite(state.rep))state.rep=Math.min(100,state.rep+2);state.operations.history.unshift({date:product.released,text:'点亮时代标杆图鉴 · 「'+_combo.name+'」：'+_combo.note});if(state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:product.released,type:'研发',text:'点亮时代标杆配方「'+_combo.name+'」（《'+product.name+'》）'})}if(q.transition.applicable&&q.transition.previous&&q.transition.parentDemand!==1){q.transition.previous.transitionDemandFactor=q.transition.parentDemand;q.transition.previous.lifecycleHistory=q.transition.previous.lifecycleHistory||[];q.transition.previous.lifecycleHistory.unshift({date:product.released,text:'《'+product.name+'》采用'+q.transition.name+'，前代需求 ×'+q.transition.parentDemand})}// 参考游戏开发物语：发布即揭晓——粉丝结算 + 四家媒体评语（评语按四维短板生成，好作品该被看见）。
var _mg=window.MarketGame,_fansBefore=_mg?_mg.marketFans(state.market):0,_gain=_mg?_mg.fanGain(product.score,q.awarenessAfter):0,_loss=_mg?_mg.fanLoss(product.score):0;
if(_mg&&state.market){state.market.fans=Math.max(0,_fansBefore+_gain-_loss);product.fansAtRelease=_fansBefore;product.fansGain=_gain;product.fansLoss=_loss;}
var _rv=q.review,_quotes=[];
if(_rv.tech>=8)_quotes.push('《计算机世界》：技术底子扎实，同类中难得');else if(_rv.tech<=5)_quotes.push('《计算机世界》：技术表现平庸，撑不起售价');
if(_rv.creative>=8)_quotes.push('《软件天地》：创意让人眼前一亮');else if(_rv.creative<=5)_quotes.push('《软件天地》：设计保守，缺乏记忆点');
if(_rv.experience>=8)_quotes.push('《大众电子》：上手顺滑，普通用户也友好');else if(_rv.experience<=5)_quotes.push('《大众电子》：使用门槛偏高，劝退新手');
if(_rv.completeness>=8)_quotes.push('《质量监督》：完成度出色，几乎挑不出毛病');else if(_rv.completeness<=5)_quotes.push('《质量监督》：细节毛糙，像赶工之作');
if(_quotes.length<2)_quotes.push(product.score>=28?'行业媒体普遍给出好评，建议抓住热度扩大铺货':'媒体反响平淡，靠口碑慢慢爬坡吧');
// P2-4 赛道经验：发布即累计本赛道经验（按 product.id 去重），并给在岗负责人一点成长。
var _exp=awardTrackExp(state,product,p.teamLeader);product.trackExpLevel=_exp?_exp.level:0;if(_exp&&_exp.qualified&&_exp.level)state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:trackProfile(product.type).name+'经验提升至 Lv.'+_exp.level+'（契合度 +'+_exp.level+'、立项费 -'+Math.round(_exp.costDiscount*100)+'%）'});
releaseResults(state).push({productId:product.id,name:product.name,type:product.typeName,date:product.released,plan:plan.name,timing:q.timing.name,transition:q.transition.name,combo:_combo?{id:_combo.id,name:_combo.name,note:_combo.note,firstDiscovery:_comboNew}:null,review:q.review.total,score:product.score,defects:product.defects,marketFit:product.marketFit,demand:product.launchDemand,price:product.price,cost:plan.cost,cashBefore:cashBefore,cashAfter:state.cash,awarenessBefore:awarenessBefore,awarenessAfter:q.awarenessAfter,inventory:0,fansBefore:_fansBefore,fansAfter:_mg?_mg.marketFans(state.market):0,trackFit:_fitBonus,trackKeyDim:trackProfile(p.type).keyDimName,trackExp:_exp?_exp.level:0,quotes:_quotes});state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+p.name+'》以“'+plan.name+'”正式发布，评审 '+q.review.total+'/40'});state.operations.project=null;settleStudioMilestones(state);return {ok:true,message:'产品正式发布，可以安排生产',preview:q,product:product,result:releaseResults(state).slice(-1)[0]}}
  function productionQuote(state,productId,qty){
    var o=ensure(state).operations,p=o.products.find(function(x){return x.id===productId}),count=Number(qty);
    if(!p||!types[p.type])return {ok:false,message:'产品不存在或类型无效'};
    if(!Number.isInteger(count)||count<10||count>o.capacity)return {ok:false,message:'投产数量需为 10—'+o.capacity+' 之间的整数'};
    var t=types[p.type],items=Object.keys(t.bom).map(function(id){var stock=Number.isFinite(o.inventory[id])?Math.max(0,o.inventory[id]):0;return {id:id,name:materials[id].name,unit:materials[id].unit,need:t.bom[id]*count,stock:stock}}),missing=items.find(function(x){return x.stock<x.need}),baseLabor=t.labor*count*laborIndex(state),labor=Math.round(baseLabor*(window.EstateGame&&EstateGame.regionEffects?EstateGame.regionEffects(state).production:1)*(window.EstateGame&&EstateGame.branchEffects?1+EstateGame.branchEffects(state).production:1)),discount=Math.round(baseLabor-labor);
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
  var SOFT_MIN_BATCH=100,SOFT_MAX_BATCH=10000;
  function odmCapacity(state){var o=ensureOdm(state);return Math.max(0,odmHardCapacity(state)-(o.odmPeriod===odmPeriod(state)?o.odmUsed:0))}
  // 人工是工资成本，必须和 payroll 一样随年代涨，否则售价挂 priceIndex 而成本冻结在 1984，
  // 后期毛利会趋近 100%（无本万利）。t.labor 是 1984 年名义人工额，乘以工资指数即可。
  // laborInflation 是可调旋钮：1 = 完全跟随工资；调小 = 只部分跟随。
  // laborInflation 旋钮（#16 年代错位修复 2026-09-23）：ODM 劳动分量挂年代的比例。
  // 实测 1984→2026：售价 6.0×（eraIndex）vs 软件 ODM 成本 12.4×（1.0 档）——成本端涨太快压毛利。
  // 档位扫描（4/24 存活恒定）：1.0→1.71×、0.9→2.14×（贴设计目标 2×，采用）、0.8→2.57×。
  // 0.9 档软件 ODM 涨幅收敛至 11.2×；立项费/资质费不挂此旋钮（纯 eraIndex，本身对称）。
  var laborInflation=0.9;
  function laborIndex(state){
    var year=Number(state&&state.year)||1984;
    var wage=window.TalentGame&&TalentGame.nationalAnnualWage;
    if(!wage)return 1;
    var base=wage(1984)||1,ratio=wage(year)/base;
    return 1+(Math.max(0,ratio)-1)*laborInflation;
  }
  // 三轨分化的成本侧出口：老版本 selfCostRate（软件 .10 / 游戏 .15 / 硬件由 BOM 决定）。
  // 只在"人工+物料"低于该赛道的复制成本下限时托底，售价走 priceIndex，所以跨年代口径一致。
  // 注意：底价必须挂"年代基准价"（basePrice × eraIndex），不能挂 product.price ——
  // 否则玩家改一次零售价，单位成本与库存账面价值就跟着变（browser-test 明确禁止这种行为）。
  function trackCopyCostFloor(state,product){
    var prof=trackProfile(product&&product.type);
    if(!prof||!prof.copyCostRate)return 0;
    var t=types[product&&product.type];
    if(!t)return 0;
    return Math.round(t.basePrice*eraIndex(state&&state.year)*prof.copyCostRate);
  }
  function odmUnitCost(state,product){var t=types[product.type],cost=t.labor*laborIndex(state);Object.keys(t.bom).forEach(function(id){cost+=Math.min.apply(null,materials[id].suppliers.map(function(s){return quote(state,id,s.id).price}))*t.bom[id]});var floor=trackCopyCostFloor(state,product);return Math.round(Math.max(cost,floor))}
  function odmQuote(state,productId,qty){var o=ensureOdm(state),p=o.products.find(function(x){return x.id===productId}),count=Number(qty),available=odmCapacity(state);if(!p)return {ok:false,message:'产品不存在'};if(p.status==='obsolete')return {ok:false,message:'该产品已因品类过时停产清库存，不能再安排代工'};var own=odmUnitCost(state,p),used=o.odmPeriod===odmPeriod(state)?o.odmUsed:0,urgent=used+count>odmBaseCapacity(state),premium=urgent?ODM_PREMIUM_URGENT:ODM_PREMIUM,unit=Math.ceil(own*premium),total=unit*(Number.isFinite(count)?count:0),safety=(state.companyFinance&&state.companyFinance.safetyCash)||0,message=!Number.isInteger(count)||count<ODM_MIN_BATCH||count>ODM_MAX_BATCH?'代工数量必须为 '+ODM_MIN_BATCH.toLocaleString()+'—'+ODM_MAX_BATCH.toLocaleString()+' 之间的整数':p.status==='retired'?'退市产品不能安排代工':p.status==='obsolete'?'该产品已因品类过时停产清库存，不能再安排代工':o.qualityIncident?'请先处理当前待处置的质量异常':count>available?'本月 ODM 剩余额度不足（含加急额度）':state.cash-total<safety?'下单后现金将低于安全线':'订单可以提交';return {ok:message==='订单可以提交',message:message,product:p,qty:count,ownUnit:own,unit:unit,total:total,available:available,base:odmBaseCapacity(state),hard:odmHardCapacity(state),urgent:urgent,premium:premium,defectRate:ODM_DEFECT_RATE,urgentNote:urgent?'超出代工厂基础额度，整单按加急价 '+ODM_PREMIUM_URGENT+'× 计价':'',defectNote:'代工批次固定缺陷率 '+ODM_DEFECT_RATE+'%，且不随产品品质改善',afterCash:state.cash-total,safetyCash:safety,delivery:2+odmCrisisDelay(state,p)}}
  // ODM 代工交付的危机延迟：产品 BOM 各物料中最大的 deliveryPlus（同月 quote 已带）。
  function odmCrisisDelay(state,product){var t=types[product&&product.type];if(!t)return 0;var worst=0;Object.keys(t.bom).forEach(function(id){var f=supplyCrisisFactor(state,id);worst=Math.max(worst,f.deliveryPlus)});return worst}
  function orderOdm(state,productId,qty){var q=odmQuote(state,productId,qty);if(!q.ok)return q;var o=state.operations,period=odmPeriod(state);if(o.odmPeriod!==period){o.odmPeriod=period;o.odmUsed=0}Cash.change(state, (q.afterCash)-state.cash, "ODM代工");o.odmUsed+=q.qty;o.odmSeq++;o.odmOrders.push({id:'ODM-'+(state.months+1)+'-'+o.odmSeq,productId:q.product.id,name:q.product.name,qty:q.qty,unit:q.unit,total:q.total,monthsLeft:q.delivery,ordered:state.year+'年'+state.month+'月',status:'in_transit',source:'odm',defectRate:q.defectRate,qualityRoll:Random?Random.seeded(state,'odm|'+o.odmSeq):0});o.history.unshift({date:state.year+'年'+state.month+'月',text:'ODM 代工《'+q.product.name+'》 '+q.qty+' 件'});return {ok:true,message:'ODM 订单已确认，全额付款后 2 个月交付（到货将按 '+q.defectRate+'% 固定缺陷率质检）'}}
  // 代工批次到货同样要过质检：固定 8% 缺陷率、不可用研发品质压低，
  // 且处置时不能"返工提升品质"——货不是你做的，只能退回代工厂修复（评审 #10）。
  function settleOdm(state){var o=ensureOdm(state),notices=[];
    // 2026-09-23 P0-3：生产基地已下线（2026-09-22），不再生成 o.qualityIncident，
    // 历史残留的 qualityIncident 唯一来源 = 老存档自带。遗留老存档若有，请先运行 ensureOdm 清理：
    o.odmOrders.forEach(function(order){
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
  function qualityResolutionPreview(state,action){ensure(state);var o=state.operations,x=o.qualityIncident,p=x&&o.products.find(function(item){return item.id===x.productId}),odm=!!(x&&x.source==='odm'),plans={rework:{name:odm?'退回代工厂返修':'立即返工',result:odm?'退回返修':'返工复检',desc:odm?'退回不良品由代工厂修复后整批入库；代工批次不会提升产品品质。':'修复不良品后整批入库，产品品质小幅提升。'},scrap:{name:odm?'报废并重新代工':'报废并补产',result:odm?'报废重下代工单':'报废补产',desc:odm?'报废不良品并重新安排代工，合格品整批入库；代工批次不会提升产品品质。':'替换全部不良品后整批入库，产品品质提升更多。'},release:{name:'风险放行',result:'风险放行',desc:'不追加成本立即入库，但会损害品质、声望与客户满意度。'}},plan=plans[action],costs=qualityCosts(state);if(!x||!p)return {ok:false,message:'当前没有待处理的质量异常'};if(!plan)return {ok:false,message:'质量处置方案不存在'};var cost=costs[action],before={cash:state.cash,inventory:p.inventory||0,score:p.score||0,defects:p.defects||0,rep:state.rep||0,satisfaction:state.market&&state.market.satisfaction||0},after={cash:state.cash-cost,inventory:before.inventory+x.qty,score:before.score,defects:before.defects,rep:before.rep,satisfaction:before.satisfaction};if(action==='rework'){after.defects=Math.max(0,after.defects-1);if(!odm)after.score=Math.min(100,after.score+1)}else if(action==='scrap')after.score=Math.min(100,after.score+2);else{after.defects+=2;after.score=Math.max(1,after.score-4);after.rep=Math.max(0,after.rep-2);after.satisfaction=Math.max(0,after.satisfaction-5)}return {ok:state.cash>=cost,message:state.cash>=cost?'可以执行':'现金不足，无法执行质量处置',action:action,name:plan.name,result:plan.result,desc:plan.desc,cost:cost,incident:x,product:p,before:before,after:after}}
  function resolveQualityIncident(state,action){var q=qualityResolutionPreview(state,action);if(!q.ok)return q;var o=state.operations,x=q.incident,p=q.product;Cash.change(state, (q.after.cash)-state.cash, "品质处理");p.inventory=q.after.inventory;p.score=q.after.score;p.defects=q.after.defects;state.rep=q.after.rep;if(state.market)state.market.satisfaction=q.after.satisfaction;o.productionHistory.unshift({id:x.id,date:state.year+'年'+state.month+'月',name:x.name,qty:x.qty,affected:x.affected,result:q.result,cost:q.cost});o.history.unshift({date:state.year+'年'+state.month+'月',text:x.id+' 完成质量处置：'+q.result});o.qualityIncident=null;return {ok:true,message:q.result+'完成，批次已入库',preview:q}}
  // ── 自研主机生态（2026-09-25 落地，SELF-RESEARCH-REDESIGN §5 跨轨挂起项）──────
  // 硬件轨做出自己的游戏主机（hardware-game 且 platform=console 类）→ 注册为"自有平台"；
  // 游戏机游戏（game-gameconsole）立项时可绑定自有主机 → 销量反哺主机装机量 →
  // 装机量给游戏需求乘数。闭环 = 先造机器、再给机器做游戏、游戏火机器更值钱。
  // 约束遵守既有铁律：quote 纯读预览=执行同源；随机只用 hashText；不阻断发布。
  function isOwnConsole(p){return !!p&&p.type==='hardware-game'&&p.ownConsole&&p.ownConsole.registered}
  function ownConsoles(state){return ((state.operations||{}).products||[]).filter(isOwnConsole)}
  // 主机装机量：绑定该主机的在售游戏累计销量 × 系数 + 主机自身销量。纯读派生，不入 state。
  function consoleInstallBase(state,console){
    var selfSales=(console.sold||0);
    var attach=0;
    ((state.operations||{}).products||[]).forEach(function(g){
      if(g.type==='game-gameconsole'&&g.ecosystem&&g.ecosystem.kind==='own_console'&&g.ecosystem.id===console.id)attach+=(g.sold||0);
    });
    return Math.round(selfSales+attach*1.2);
  }
  // 平台助推系数：装机 0 → 1.0（还没人买机器，游戏没得卖——实际上架即常态）；
  // 5000 台 → 1.15；2 万台 → 1.3；5 万+ → 1.45。给"先造机器后做游戏"的玩家真实回报。
  function consoleAttachBoost(state,game){
    var eco=game&&game.ecosystem;
    if(!eco||eco.kind!=='own_console')return 1;
    var con=((state.operations||{}).products||[]).find(function(p){return p.id===eco.id});
    if(!isOwnConsole(con))return 1;
    var base=consoleInstallBase(state,con);
    return base>=50000?1.45:base>=20000?1.3:base>=5000?1.15:1;
  }
  // 内容轮：把主机与兼容游戏的真实关系拆开解释，不新增平台维护状态。
  function consoleEcosystem(state,productOrId){
    var products=((state.operations||{}).products)||[],p=typeof productOrId==='string'?products.find(function(x){return x.id===productOrId}):productOrId,con=null,kind='';
    if(!p)return null;
    if(isOwnConsole(p)){con=p;kind='console'}else if(p.type==='game-gameconsole'&&p.ecosystem&&p.ecosystem.kind==='own_console'){
      con=products.find(function(x){return x.id===p.ecosystem.id});if(!isOwnConsole(con))return null;kind='game'
    }else return null;
    var attached=products.filter(function(g){return g.type==='game-gameconsole'&&g.ecosystem&&g.ecosystem.kind==='own_console'&&g.ecosystem.id===con.id}),consoleSold=Number(con.sold)||0,attachedSales=attached.reduce(function(n,g){return n+(Number(g.sold)||0)},0),installBase=consoleInstallBase(state,con),boost=installBase>=50000?1.45:installBase>=20000?1.3:installBase>=5000?1.15:1,nextThreshold=installBase<5000?5000:installBase<20000?20000:installBase<50000?50000:null,nextBoost=nextThreshold===5000?1.15:nextThreshold===20000?1.3:nextThreshold===50000?1.45:null,needsGames=!attached.length;
    return {kind:kind,console:con,installBase:installBase,consoleSold:consoleSold,attachedSales:attachedSales,attachContribution:Math.round(attachedSales*1.2),attachedGames:attached.map(function(g){return {id:g.id,name:g.name,score:Number(g.score)||0,sold:Number(g.sold)||0,status:g.status==='active'?'在售':g.status==='retired'?'已退市':'清库'}}),boost:kind==='game'?consoleAttachBoost(state,p):boost,nextThreshold:nextThreshold,nextBoost:nextBoost,needsGames:needsGames,reason:needsGames?'当前装机量只来自主机真实销量，尚无兼容游戏形成内容支撑。':attached.length+' 款兼容游戏累计销售 '+attachedSales.toLocaleString()+' 件，贡献 '+Math.round(attachedSales*1.2).toLocaleString()+' 台生态装机。',recommendation:needsGames?'在自研产品中选择游戏线，并绑定这台主机组建首发阵容。':nextThreshold?'保持兼容游戏品质与供货，向 '+nextThreshold.toLocaleString()+' 台装机量的下一档需求加成推进。':'生态需求加成已达最高档，继续保持主机与游戏的真实销售。'}
  }
  // 注册自有主机：把已发布的 hardware-game 产品登记为平台（一次性、免费、不可撤销）。
  function ownConsolePreview(state,productId){
    ensure(state);var o=state.operations,p=(o.products||[]).find(function(x){return x.id===productId});
    if(!p)return {ok:false,message:'产品不存在'};
    if(p.type!=='hardware-game')return {ok:false,message:'只有游戏机硬件可以注册为自有主机平台'};
    if(p.status==='retired')return {ok:false,message:'退市产品不能注册为平台'};
    if(p.ownConsole&&p.ownConsole.registered)return {ok:false,message:'该主机已注册为自有平台'};
    var attached=((o.products||[]).filter(function(g){return g.type==='game-gameconsole'&&g.ecosystem&&g.ecosystem.id===p.id})).length;
    return {ok:true,message:'注册后游戏机游戏可绑定此主机，享受装机量需求加成',product:p,attachedGames:attached,installBase:consoleInstallBase(state,p)};
  }
  function registerOwnConsole(state,productId){
    var q=ownConsolePreview(state,productId);
    if(!q.ok)return q;
    q.product.ownConsole={registered:true,since:state.year};
    state.operations.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+q.product.name+'》注册为自有主机平台，游戏机游戏可绑定发行'});
    return {ok:true,message:'《'+q.product.name+'》已注册为自有主机平台',preview:q};
  }
  // ── 复制发行（2026-09-25，用户设计诉求："软件库存应该非常多，硬件才需要代工生产"）──────
  // 软性产品（software / game）的本质是"写一份、卖很多份"：出货 = 复制介质 + 授权封装，
  // 无产线、无模具、当场入库。现实中对应压盘/预装/数字分发，游戏规则上对应：
  //   即时到货（不走 2 个月船期）、无 8% 报废（复制良率按 seeded 掷点，均值 1.55%）、
  //   单件成本 = trackCopyCostFloor（复制成本率 × basePrice × eraIndex，与 ODM 下限同源）。
  // 硬件（hardware-*）BOM 主导，继续走 ODM：2 个月交付 + 8% 固定报废 + 月额度。
  // 金额口径遵守 preview=execute：replicateQuote 是唯一计价源，replicate 与弹窗都只调它。
  // 新版本反馈轮：角色、谱系与竞争解释全部为只读派生，不写存档。
  function productRole(state,productOrId){
    var p=typeof productOrId==='string'?((state.operations||{}).products||[]).find(function(x){return x.id===productOrId}):productOrId;
    if(!p)return null;
    var sales=(p.salesHistory||[]),monthly=sales.length?Math.round(sales.slice(0,3).reduce(function(n,x){return n+(Number(x.qty)||0)},0)/Math.min(3,sales.length)):0,overstock=(Number(p.inventory)||0)>Math.max(50,monthly*6),debt=Number(p.techDebt)||0;
    if(p.status==='retired'||p.status==='obsolete')return {id:'archive',label:'历史产品',tone:'muted',reason:'产品已经停产或退出市场，保留档案供复盘。',recommendation:'清售余货，或评估下一代产品。'};
    if(debt>=70||(Number(p.defects)||0)>=8||overstock)return {id:'action',label:'待处理品',tone:'warn',reason:debt>=70?'技术债达到 '+debt+'，后续需求会受到抑制。':(Number(p.defects)||0)>=8?'遗留缺陷 '+p.defects+' 项，品质风险需要处理。':'库存显著高于近期销量，继续补货会放大占用。',recommendation:debt>=70?'优先重构或维护，再评估扩大销售。':overstock?'暂停补货并优先消化库存。':'安排测试、维护或品质修复。'};
    if(p.ecosystem&&(p.ecosystem.kind==='own_console'||p.ecosystem.kind==='npc_product'))return {id:'ecosystem',label:'生态品',tone:'good',reason:'产品绑定主机或配套产品，价值不只在单品销量。',recommendation:'关注配套平台装机量、代际和兼容产品。'};
    if((Number(p.launchDemandMonths)||0)>0||((state.year-(Number(p.releasedYear)||state.year)===0)&&(Number(p.marketFit)||0)>=100))return {id:'growth',label:'成长品',tone:'good',reason:'产品处于首发或成长窗口，当前市场契合 '+(Number(p.marketFit)||100)+'%。',recommendation:'保证库存与交付，把首发关注转化为真实销量。'};
    if((Number(p.conceptScore)||Number(p.score)||0)>=75&&(Number(p.sold)||0)<50)return {id:'explore',label:'探索品',tone:'info',reason:'产品方向评分较高，但真实销量仍在验证阶段。',recommendation:'先验证目标用户和平台，再决定是否扩大投入。'};
    if((Number(p.sold)||0)>=100&&(Number(p.defects)||0)<=3)return {id:'cashcow',label:'现金牛',tone:'good',reason:'真实累计销量 '+p.sold+' 件，且缺陷控制稳定。',recommendation:'保持供货与维护，避免频繁改动成功配方。'};
    return {id:'watch',label:'观察品',tone:'info',reason:'产品尚未形成明显的现金、成长或生态优势。',recommendation:'继续观察真实销量与反馈，再决定维护或迭代。'}
  }
  function productPortfolioGuidance(state){
    var products=((state.operations||{}).products)||[],active=products.filter(function(p){return p.status==='active'}),counts={action:0,ecosystem:0,growth:0,explore:0,cashcow:0,watch:0,archive:0},items=[];
    active.forEach(function(p){var role=productRole(state,p);if(role)counts[role.id]=(counts[role.id]||0)+1});
    if(!active.length)return {activeCount:0,counts:counts,items:items};
    if(counts.action)items.push({id:'action-products',tone:'warn',title:counts.action+' 款产品值得优先复盘',detail:'库存、缺陷或技术债已影响产品健康；这只是经营观察，不会生成强制待办。',action:"GameRemake.setMarketView('lab')",actionLabel:'查看产品线'});
    var missing=ownConsoles(state).filter(function(c){return c.status==='active'&&!products.some(function(g){return g.status==='active'&&g.type==='game-gameconsole'&&g.ecosystem&&g.ecosystem.kind==='own_console'&&g.ecosystem.id===c.id})});
    if(missing.length)items.push({id:'console-lineup',tone:'info',title:'主机缺少兼容游戏',detail:missing.map(function(c){return '《'+c.name+'》'}).join('、')+' 尚无在售兼容游戏，装机量目前只由主机销量支撑。',action:"GameRemake.setOperationsView('research')",actionLabel:'规划兼容游戏'});
    var innovation=counts.growth+counts.explore;
    if(counts.cashcow>=2&&!innovation)items.push({id:'cashcow-heavy',tone:'info',title:'现金牛较多，缺少成长品',detail:'当前 '+counts.cashcow+' 款现金牛提供稳定销量，但产品组合缺少成长品或探索品；可评估下一代或新组合。',action:"GameRemake.setOperationsView('research')",actionLabel:'评估下一款产品'});
    else if(active.length>=2&&!innovation)items.push({id:'needs-growth',tone:'info',title:'产品组合缺少成长品',detail:'当前在售产品均未处于首发成长或新组合验证阶段，可结合真实销售记录决定下一步研发。',action:"GameRemake.setOperationsView('research')",actionLabel:'查看研发方向'});
    return {activeCount:active.length,counts:counts,items:items}
  }
  function productFamily(state,id){
    var products=((state.operations||{}).products)||[],current=products.find(function(p){return p.id===id});
    if(!current)return null;
    var parents=[],seen={},cursor=current;
    while(cursor&&cursor.parentId&&!seen[cursor.parentId]){
      seen[cursor.parentId]=true;var parent=products.find(function(p){return p.id===cursor.parentId});if(!parent)break;parents.unshift(parent);cursor=parent
    }
    var children=products.filter(function(p){return p.parentId===current.id}),root=parents.length?parents[0]:current;
    var source=((state.market||{}).competitors||[]).find(function(c){return c.id===current.acquiredFrom});
    return {current:current,parents:parents,children:children,root:root,acquiredFrom:current.acquiredFrom||'',acquiredFromName:source?source.name:'',acquisitionPrice:Number(current.acquisitionPrice)||0,loopSafe:true}
  }
  function competitionGuidance(state,productOrId){
    var p=typeof productOrId==='string'?((state.operations||{}).products||[]).find(function(x){return x.id===productOrId}):productOrId;
    if(!p)return null;
    var rows=window.MarketGame&&MarketGame.npcState?MarketGame.npcState(state).npcReleases:[],labels=[p.typeName,p.themeName,p.category].filter(function(x){return typeof x==='string'&&x});
    var candidates=rows.filter(function(x){return x.status==='released'&&labels.indexOf(x.category)>=0});
    if(!candidates.length)return {hasRival:false,reason:'当前没有可确认的直接同类竞品。',recommendation:'继续关注公开档期和真实销量，不需要为假想敌调整产品。',tone:'muted'};
    candidates.sort(function(a,b){return (Number(b.quality)||0)-(Number(a.quality)||0)||(Number(b.lastPrice)||0)-(Number(a.lastPrice)||0)});
    var rival=candidates[0],ownRecent=(p.salesHistory||[])[0]||{},rivalRecent=(rival.salesHistory||[])[0]||{},reasons=[];
    if((Number(rival.quality)||0)>(Number(p.score)||0))reasons.push('对方品质 '+rival.quality+'，高于我方 '+(Number(p.score)||0));
    if((Number(rival.lastPrice)||0)>(Number(p.price)||0)){}else if(Number(rival.lastPrice)>0)reasons.push('对方价格 '+rival.lastPrice+' 元，低于我方 '+(Number(p.price)||0)+' 元');
    if((Number(rivalRecent.qty)||0)>(Number(ownRecent.qty)||0))reasons.push('对方近期销量 '+rivalRecent.qty+' 件，高于我方 '+(Number(ownRecent.qty)||0)+' 件');
    var recommendation=(Number(rival.quality)||0)>(Number(p.score)||0)?'优先补齐品质与产品差异化，不只依靠降价。':(Number(rival.lastPrice)||0)<(Number(p.price)||0)?'评估价格与目标用户是否匹配，避免无底线跟价。':reasons.length?'保证库存与交付，复盘渠道和平台覆盖差距。':'当前指标不弱于对方，保持产品品质与稳定供货。';
    return {hasRival:true,rivalId:rival.id,rivalName:rival.npc,rivalProduct:rival.productName,reason:reasons.length?reasons.join('；'):'双方品质、价格与近期销量接近。',recommendation:recommendation,tone:reasons.length?'warn':'good'}
  }
  function isSoftProduct(type){var prof=trackProfile(type);return !!(prof&&prof.copyCostRate)}
  function replicateQuote(state,productId,qty){
    var o=ensureOdm(state),p=o.products.find(function(x){return x.id===productId}),count=Number(qty);
    if(!p)return {ok:false,message:'产品不存在'};
    var soft=isSoftProduct(p.type);
    if(!soft)return {ok:false,message:'硬件产品需走委托代工（ODM），复制发行仅支持软件与游戏'};
    var unit=trackCopyCostFloor(state,p);
    var total=unit*(Number.isFinite(count)&&count>0?count:0);
    var safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;
    var min=SOFT_MIN_BATCH,max=SOFT_MAX_BATCH;
    var message=!Number.isInteger(count)||count<min||count>max?'复制数量必须为 '+min.toLocaleString()+'—'+max.toLocaleString()+' 之间的整数':p.status==='retired'?'退市产品不能复制发行':p.status==='obsolete'?'该产品已因品类过时停产清库存，不能再复制发行':state.cash-total<safety?'发行后现金将低于安全线':'订单可以提交';
    return {ok:message==='订单可以提交',message:message,product:p,qty:count,unit:unit,total:total,afterCash:state.cash-total,safetyCash:safety,min:min,max:max,delivery:0,defectNote:'介质复制按批次掷点，平均损耗约 1.55%',soft:true};
  }
  function replicateProduct(state,productId,qty){
    var q=replicateQuote(state,productId,qty);
    if(!q.ok)return q;
    var o=state.operations,p=q.product;
    o.replicateSeq=(o.replicateSeq||0)+1;
    var roll=Random?Random.seeded(state,'replicate|'+o.replicateSeq):0;
    // 复制损耗：0% / 2% / 5% 三档（roll<45 / <85 / 其余，即 45%/40%/15%），均值 = .40×2 + .15×5 = 1.55%，损失由我方承担——只影响入库数量。
    // 2026-11-30 修复审查 P2：此处注释原写「均值 2.33%」、UI 文案写「约 2.5%」，都与公式不符，统一为 1.55%。
    var lossRate=roll<45?0:roll<85?2:5;
    var scrap=Math.floor(q.qty*lossRate/100),net=q.qty-scrap;
    Cash.change(state,q.afterCash-state.cash,'复制发行');
    p.inventory+=net;
    o.productionHistory.unshift({id:'RP-'+(state.months+1)+'-'+o.replicateSeq,date:state.year+'年'+state.month+'月',name:q.product.name,qty:net,affected:scrap,result:'复制发行',cost:q.total});
    o.history.unshift({date:state.year+'年'+state.month+'月',text:'复制发行《'+p.name+'》 '+net+' 件'+(scrap?'（损耗 '+scrap+' 件）':'')});
    return {ok:true,message:'已复制发行 '+net.toLocaleString()+' 件并即时入库'+(scrap?'（介质损耗 '+scrap+' 件，成本已含）':''),net:net,scrap:scrap,preview:q};
  }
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
      blocked=o.monthlyFocus||o.lastFocusPeriod===state.year+'-'+state.month?'本月已经选择过重点策略':
        (state.progression&&state.progression.economy&&state.progression.economy.strategyMonth===state.year+'-'+state.month)?'本月已在历史周期执行过宏观策略（共享每月 1 次名额）':id==='pricing'&&!changed?'当前没有可上调的在售产品':id==='discount'&&!changed?'当前没有可降价的在售产品':id==='morale'&&!changed?(employees.length?'团队士气没有提升空间':'当前没有可发放补贴的员工'):id==='supply'&&o.supplyLockMonths>=3&&supplyBefore<=supplyMultiplier?'已有不少于3个月且不更贵的通胀保护，无需重复付费':id==='outreach'&&(!market||market.relations>=100&&market.satisfaction>=100)?'客户关系与满意度均已达到上限':id==='sales'&&!salesStaff.length?'请先招聘销售部员工':(id==='expansion'||id==='sales')&&!products.some(function(p){return p.status==='active'&&p.inventory>0})?'当前没有可售库存，请先补货或生产':id==='expansion'&&(!market||market.expansionMonths>0)?'市场开拓仍在执行，无需重复付费':id==='sales'&&!salesBoost?'销售团队当前无法形成有效增销':id==='research'&&(!project||project.status!=='developing')?'当前没有正常推进的自研项目':id==='research'&&researchQuote.paused?'请先配置研发团队':id==='research'&&project.tech>=100&&project.defects<=0?'项目技术与缺陷已达到目标':state.cash<cost?'现金不足，无法执行该策略':'';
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
  // P2-2 硬件售后计提（2026-09-23）：三轨里只有硬件"卖出去之后还要为返修付钱"（trackProfiles.hardware.afterSalesRate=1.5%）。
  // 改前这条只是档案文案——硬件卖得越多越像软件，长卖无成本，和"硬件毛利被物料锁死"的定位对不上。
  // **按近 12 个月销量（在保量）计提，不是按库存**：保修是对已卖出机器的义务，按库存计提等于没卖先付钱、
  // 还会被"压库存"反向利用。退市（status==='retired'）即停止计提，老产品不会一直吸血。
  // 两个旋钮：AFTERSALES_WINDOW（保修窗口月数）、AFTERSALES_SCALE（整体强度倍率）。
  // **档位扫描（516 月长局 / 24 条策略，单元格 = 存活路线 / 领先倍数）**：
  //   scale \ window      6月            12月           24月
  //     0.5            4 / 2.29×      4 / 2.09×      4 / 1.70×
  //     0.75           4 / 2.20×      4 / 1.90×      4 / 1.32×
  //     1.0            4 / 2.11×    ★ 4 / 1.71× ★   4 / 1.10×
  //     1.5            4 / 1.93×      4 / 1.33×      4 / 1.10×（硬件仅剩 1.0M，已无余量）
  //     2.0            4 / 1.75×      4 / 1.10×      3 / 1.10×（**硬件被打死，不可采用**）
  // 采用 scale=1.0 / window=12：赛道档案原值 + 1 年保修，最可解释；硬件期末现金 15.15M → 10.51M 仍留足余量，
  // 且领先倍数 2.47× → 1.71×，更贴近 long-run-balance 里"设计目标约 2×"的口径。
  // 计提只累计到 product.afterSalesPaid / market.afterSalesCost，**不逐月写 lifecycleHistory**——
  // 516 月的逐条记录是存档膨胀的老路子（见 trimLongRunHistory）。
  var AFTERSALES_WINDOW=12,AFTERSALES_SCALE=1;
  function afterSalesQuote(state,product){
    if(!product||product.status==='retired')return null;
    var prof=trackProfiles[product.type];
    if(!prof)return null;
    // P1-A6（2026-11-30 修复审查）：旧写法 slice(0,12) 取的是「最近 12 条有销量的记录」而非「最近 12 个自然月」。
    // salesHistory 只在有销量时新增行，停卖产品的前 12 条永远是旧记录 → 永续计提（实测 3 年前停卖仍计提 45216）。
    // 改为按行 date 解析年月，只取 window 内的自然月；顺序无关，兼容乱序/缺字段的旧行。
    var now=state.year*12+(state.month-1),rows=(product.salesHistory||[]).filter(function(x){
      if(!x||!x.date)return false;
      var m=/(\d{4})年(\d{1,2})月/.exec(String(x.date));if(!m)return false;
      var age=now-(Number(m[1])*12+(Number(m[2])-1));
      return age>=0&&age<AFTERSALES_WINDOW;
    }),
        covered=rows.reduce(function(n,x){return n+(Number(x&&x.qty)||0)},0),
        rate=Number(prof.afterSalesRate)>0?prof.afterSalesRate:0,
        // 软件/游戏不返回 null：UI 需要能显示"本赛道无售后计提"，null 只留给"不适用"（退市 / 未知赛道）。
        unit=rate>0?odmUnitCost(state,product):0;
    return {productId:product.id,name:product.name,type:product.type,rate:rate,
      window:AFTERSALES_WINDOW,months:rows.length,covered:covered,unit:unit,
      cost:rate>0&&covered>0?Math.round(covered*rate*unit*AFTERSALES_SCALE):0};
  }
  function settleAfterSales(state,notices){
    var o=state.operations,total=0,rows=[];
    (o.products||[]).forEach(function(p){
      var q=afterSalesQuote(state,p);
      if(!q||q.cost<=0)return;
      total+=q.cost;rows.push(q);
      p.afterSalesPaid=Math.round((Number(p.afterSalesPaid)||0)+q.cost);
    });
    if(total<=0)return {total:0,rows:rows};
    Cash.change(state,-total,'自研售后');
    if(state.market)state.market.afterSalesCost=Math.round((Number(state.market.afterSalesCost)||0)+total);
    o.lastAfterSales={date:state.year+'年'+state.month+'月',total:total,rows:rows};
    if(notices)notices.push('本月自研售后计提 ¥'+total.toLocaleString()+'（在保 '+rows.reduce(function(n,x){return n+x.covered},0)+' 件）');
    return {total:total,rows:rows};
  }
  // 时代淘汰月结（2026-09-25）：三段式推进——预警 / 停产 / 自动退市。
  // 幂等：哨兵存 product.themeFlags；连续 6 月零销量才退市（清库存窗口）。
  function settleThemeObsolescence(state, notices){
    var o = state.operations;
    (o.products || []).forEach(function(p){
      if(p.status !== 'active' && p.status !== 'obsolete') return;
      var ob = themeObsolete(state, p);
      if(!ob) return;
      // 预警：过时前一年提示一次（只提醒，不断产）
      if(ob.warning){
        if(!p.obsoleteWarned){
          p.obsoleteWarned = true;
          notices.push('【时代预警】《' + p.name + '》所属品类（' + (p.themeName || ob.theme) + '）将在 ' + ob.toYear + ' 年退出主流市场，请提前规划迭代');
          p.lifecycleHistory.unshift({date: state.year + '年' + state.month + '月', text: '品类时代预警：' + ob.toYear + ' 年退出主流市场'});
        }
        return;
      }
      // 发布即过时（2026-09-26 补）：立项时没看见寿命信息、发布时直接撞上淘汰的——
      // 在淘汰通知前先补一条解释，让玩家明白发生了什么（不是 bug，是品类死了）。
      if(p.status === 'active' && !p.obsoleteWarned && ob.yearsLate >= 1){
        p.obsoleteWarned = true;
        notices.push('【时代预警】《' + p.name + '》发布时所属品类（' + (p.themeName || ob.theme) + '）已于 ' + ob.toYear + ' 年退出主流市场——立项前可查看题材寿命提示');
      }
      // 过时：进入停产清库存
      if(p.status === 'active'){
        p.status = 'obsolete';
        p.obsoleteSince = state.months;
        p.zeroSalesMonths = 0;
        notices.push('【时代淘汰】《' + p.name + '》所属品类（' + (p.themeName || ob.theme) + '）已退出主流市场 · 停止补产与经销续约，库存仍可销售，清完即止');
        p.lifecycleHistory.unshift({date: state.year + '年' + state.month + '月', text: '品类过时，停产清库存'});
      }
      // 自动退市：连续 6 月零销量
      if(p.status === 'obsolete'){
        // 运营与市场结算存在先后差异：当前月或上一完整月有实际销量，都不得累计零销售月。
        var lastSale = (p.salesHistory || [])[0],lastParts=lastSale&&String(lastSale.date).match(/^(\d+)年(\d+)月$/),
            saleAge=lastParts?(state.year-Number(lastParts[1]))*12+state.month-Number(lastParts[2]):-1,
            hasRecentSale=!!(lastSale&&lastParts&&saleAge>=0&&saleAge<=1&&Number(lastSale.qty)>0);
        p.zeroSalesMonths = hasRecentSale ? 0 : (p.zeroSalesMonths || 0) + 1;
        if(p.zeroSalesMonths >= 6&&(Number(p.inventory)||0)<=0){
          p.status = 'retired';
          p.retiredAt = state.year + '年' + state.month + '月';
          p.retireReason = 'era';
          p.lifecycleHistory.unshift({date: p.retiredAt, text: '时代退市：品类退出主流市场，连续半年零销量'});
          notices.push('【时代退市】《' + p.name + '》正式退出历史舞台（时代变迁，无声誉影响）');
        }
      }
    });
  }
  // 供应危机月结播报（2026-09-25）：每条危机三个节点各播一次——
  // 预警（生效前 warnMonths 个月）/ 开始 / 结束。哨兵集合存 o.crisisNotified，幂等。
  function settleSupplyCrisis(state,notices){
    var o=state.operations;
    if(!Array.isArray(o.crisisNotified))o.crisisNotified=[];
    var now=crisisSerial(state.year,state.month);
    supplyCrises.forEach(function(c){
      var key=c.id,start=crisisSerial(c.startYear,c.startMonth),end=start+c.months,mat=materials[c.material];
      if(o.crisisNotified.indexOf(key+'-warn')<0&&c.warnMonths&&now>=start-c.warnMonths&&now<start){
        o.crisisNotified.push(key+'-warn');
        notices.push('【供应预警】'+(mat?mat.name:c.material)+'：'+c.title+' · '+c.story+' · 约 '+c.warnMonths+' 个月后传导至采购报价');
      }
      if(o.crisisNotified.indexOf(key+'-start')<0&&now>=start&&now<end){
        o.crisisNotified.push(key+'-start');
        notices.push('【供应危机】'+(mat?mat.name:c.material)+'报价进入'+(c.priceFactor>1?'上行':'调整')+'通道 · '+c.title+' · 预计持续 '+c.months+' 个月'+(c.priceFactor>1?' · 报价 ×'+c.priceFactor:''));
      }
      if(o.crisisNotified.indexOf(key+'-end')<0&&now>=end){
        o.crisisNotified.push(key+'-end');
        notices.push('【供应恢复】'+(mat?mat.name:c.material)+'供应恢复常态 · '+c.title+'影响结束');
      }
    });
  }
  function settleSoftwareTechDebt(state,notices){
    (state.operations.products||[]).forEach(function(p){
      if(!p||p.type!=='software'||p.status!=='active')return;
      p.techDebt=Math.min(100,Math.max(0,Number(p.techDebt)||0)+1);
      if(p.techDebt>=70&&!p.debtIncidentSeen){
        p.debtIncidentSeen=true;
        notices.push('【技术债预警】《'+p.name+'》技术债已达 '+p.techDebt+'，产品需求开始受损；请安排版本维护或重构');
      }
    });
  }
  function settleMonth(state){
    ensure(state);
    repriceProducts(state);
    settleAwardBoost(state);
    settleStudioMilestones(state);
    var o=state.operations,notices=[],proposalNotice=settleProposalResearch(state),budget=window.CompanyGame?CompanyGame.budgetImpact(state):{research:0,production:0};
    settleAnnualAward(state,notices);
    settleAfterSales(state,notices);
    settleSupplyCrisis(state,notices);
    settleThemeObsolescence(state,notices);
    settleSoftwareTechDebt(state,notices);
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
          // P2-4 赛道经验速度加成：熟能生巧要真的体现在工期上（+4%/级，最多 +20%）。
          var _expLv=trackExpLevel(state,p.type),m=modes[o.mode],leaseBoost=(window.EstateGame&&EstateGame.leaseBonus?EstateGame.leaseBonus(state,'rnd'):0)+(window.EstateGame&&EstateGame.researchBonus?EstateGame.researchBonus(state):0),regionBoost=window.EstateGame&&EstateGame.regionEffects?EstateGame.regionEffects(state).research:1,branchBoost=window.EstateGame&&EstateGame.branchEffects?1+EstateGame.branchEffects(state).research:1,integration=window.CompanyGame?CompanyGame.acquisitionBonus(state,'research'):0,_lb=team.leaderBoost||{speedBoost:0,qualityBoost:0},factor=team.factor*(1+leaseBoost)*(1+integration)*regionBoost*branchBoost*(1+_expLv*TRACK_EXP_SPEED_BONUS)*(1+(_lb.speedBoost||0)),quality=Math.min(1.4,team.qualityFactor*(1+(_lb.qualityBoost||0)));
          var _snap={progress:p.progress,tech:p.tech,creative:p.creative,experience:p.experience,completeness:p.completeness,defects:p.defects};
          p.progress=Math.min(100,p.progress+Math.round(m.progress*factor)+budget.research);
          // #P2 维度点数：均分 4 维时 = 原版手感；偏科时按权重放大 4 倍归一化（保持 4 维总和不变）。
          var _w=p.researchWeights||defaultResearchWeights(),_wt=_w.tech||0,_wc=_w.creative||0,_we=_w.experience||0,_wm=_w.completeness||0,_wd=_w.defectCtrl||0,_tw=_wt+_wc+_we+_wm||1,_sb=o.mode==='steady'?1.1:.8,_pb=o.mode==='polish'?1.1:.8;
          p.tech=Math.min(100,p.tech+Math.round(m.quality*_sb*((_wt/_tw)*4)*quality));
          p.creative=Math.min(100,p.creative+Math.round(m.quality*_pb*((_wc/_tw)*4)*quality));
          p.experience=Math.min(100,p.experience+Math.round(m.quality*0.9*((_we/_tw)*4)*quality));
          p.completeness=Math.min(100,p.completeness+Math.round(m.quality*1.2*((_wm/_tw)*4)*quality));
          p.defects=Math.max(0,p.defects+m.defects-Math.round(_wd*RESEARCH_DEFECT_CTRL_K));
          if(p.studioEvent&&state.months>p.studioEvent.triggeredMonth){resolveStudioEvent(state,1)}
          var _eureka=rollResearchEureka(state,p,team,notices);
          p.lastTeamEffect={date:state.year+'年'+state.month+'月',members:team.activeCount,fte:team.fte,factor:team.factor,average:team.average,trackExp:_expLv};
          pushResearchReport(p,buildResearchReport(state,p,_snap,team,monthly,m.name,_eureka));
          maybeTriggerStudioEvent(state,p,notices);
          if(p.progress>=40&&p.milestones.indexOf('prototype')<0){p.status='review';p.milestone='prototype';notices.push('《'+p.name+'》完成原型，需要你的选择')}else if(p.milestones.indexOf('prototype')>=0&&!p.marketShiftSeen&&p.progress>=48){p.status='review';p.milestone='marketShift';p.marketShiftSeen=true;notices.push('《'+p.name+'》遇到市场需求变化，需要调整研发方向')}else if(p.milestones.indexOf('marketShift')>=0&&!p.technicalIncidentSeen&&p.progress>=72){p.status='review';p.milestone='technicalIncident';p.technicalIncidentSeen=true;notices.push('《'+p.name+'》遇到研发技术瓶颈，需要决定处置方案')}else if(p.progress>=100){p.status='review';p.milestone='testing';notices.push('《'+p.name+'》进入测试验收，需要你的选择')}
        }
        }
      }
    }
    if(o.batch){o.batch.monthsLeft--;if(o.batch.monthsLeft<=0){var batch=o.batch,product=o.products.find(function(x){return x.id===batch.productId});if(product&&batch.qualityRoll<Math.max(1,batch.defectRate-budget.production)){var affected=Math.max(1,Math.ceil(batch.qty*batch.defectRate/100));o.qualityIncident={id:'Q-'+batch.id,name:batch.name,productId:batch.productId,qty:batch.qty,affected:affected,defectRate:batch.defectRate,unitLabor:types[product.type].labor,issue:batch.qualityRoll%2?'稳定性不达标':'功能异常',contacted:false};notices.push('《'+batch.name+'》发现质量异常，'+affected+' 件待处置')}else if(product){product.inventory+=batch.qty;o.productionHistory.unshift({id:batch.id,date:state.year+'年'+state.month+'月',name:batch.name,qty:batch.qty,affected:0,result:'质检合格',cost:batch.cost});notices.push('《'+batch.name+'》完成生产并质检入库 '+batch.qty+' 件')}o.batch=null}}
    recordSupplierPerformance(state);
    if(o.supplyLockMonths>0)o.supplyLockMonths--;
    // #P3 模拟技术授权：按当前月实际销售收入 × royaltyRate 计费（支持月内增量补结，不重复扣费）。
    // 渠道/门店销量在 MarketGame.settleMonth 才入账，因此 MarketGame.settleMonth 也会补调 settleLicenseRoyalties。
    settleLicenseRoyalties(state,notices);
    return notices
  }
  function settleLicenseRoyalties(state,notices){
    if(!state||!state.market)return 0;
    if(!Array.isArray(state.market.licenseRoyaltyHistory))state.market.licenseRoyaltyHistory=[];
    var o=state.operations||{},products=o.products||[],period=state.year+'年'+state.month+'月',deltaTotal=0;
    products.forEach(function(p){
      if(!p||p.status==='retired'||!p.licenseInbound)return;
      var rate=Number(p.licenseInbound.rate);if(!Number.isFinite(rate)||rate<=0)return;
      if((state.months-Number(p.licenseInbound.signedMonth||state.months))<0)return;
      var rev=(p.salesHistory||[]).filter(function(x){return x&&x.date===period}).reduce(function(sum,x){return sum+Math.max(0,Number(x.revenue)||0)},0);
      var full=Math.round(rev*rate);
      var paid=p.licenseRoyaltyPaidPeriod===period?(Number(p.licenseRoyaltyPaidAmount)||0):0;
      var delta=Math.max(0,full-paid);
      if(delta<=0)return;
      p.licenseRoyaltyPaidPeriod=period;p.licenseRoyaltyPaidAmount=paid+delta;
      deltaTotal+=delta;
    });
    if(deltaTotal>0){
      Cash.change(state,-deltaTotal,'授权抽成');
      var hist=state.market.licenseRoyaltyHistory;
      if(hist.length&&hist[0].date===period&&hist[0].month===state.months){
        hist[0].amount+=deltaTotal;
        state.market.lastLicenseRoyalty=hist[0].amount;
      }else{
        state.market.lastLicenseRoyalty=deltaTotal;
        hist.unshift({date:period,amount:deltaTotal,month:state.months});
        if(hist.length>60)state.market.licenseRoyaltyHistory=hist.slice(0,60);
      }
      if(Array.isArray(notices))notices.push('本月模拟授权抽成 ¥'+deltaTotal.toLocaleString());
    }
    return deltaTotal;
  }
  function licenseRoyaltyQuote(state){var o=state.operations||{},products=o.products||[],period=state.year+'年'+state.month+'月',total=0;products.forEach(function(p){if(!p||p.status==='retired'||!p.licenseInbound)return;var rate=Number(p.licenseInbound.rate);if(!Number.isFinite(rate)||rate<=0)return;var _monthsLeft=(state.months-Number(p.licenseInbound.signedMonth||state.months));if(_monthsLeft<0)return;var _rev=(p.salesHistory||[]).filter(function(x){return x&&x.date===period}).reduce(function(sum,x){return sum+Math.max(0,Number(x.revenue)||0)},0),_royalty=Math.round(_rev*rate),_paid=p.licenseRoyaltyPaidPeriod===period?(Number(p.licenseRoyaltyPaidAmount)||0):0,_delta=Math.max(0,_royalty-_paid);if(_delta<=0)return;total+=_delta});return total}
  function productReviewQuote(p){
    if(!p)return '';
    var score=Number(p.score||(p.review&&p.review.total)||0),r=p.review||{},dims=[{k:'tech',n:'技术底子'},{k:'creative',n:'创意设计'},{k:'experience',n:'交互体验'},{k:'completeness',n:'工程完成度'}].sort(function(a,b){return (r[b.k]||0)-(r[a.k]||0)}),top=dims[0]?dims[0].n:'综合品质';
    if(score>=85)return '《'+p.name+'》凭借惊艳的'+top+'横扫业内口碑，堪称这一代中关村标杆之作。';
    if(score>=75)return '《'+p.name+'》在'+top+'上表现扎实，赢得了渠道与终端用户的广泛认可。';
    if(score>=62)return '《'+p.name+'》定位务实、'+top+'可圈可点，在细分市场站稳了脚跟。';
    return '《'+p.name+'》虽有遗憾，但为团队积累了宝贵的实战研发经验。';
  }
  function hallOfFame(state){
    var list=((state&&state.operations&&state.operations.products)||[]).filter(function(p){return p&&(Number(p.score||0)>=78||Number(p.sold||0)>=500)});
    return list.sort(function(a,b){return (b.score||0)-(a.score||0)||(b.sold||0)-(a.sold||0)}).map(function(p){return {id:p.id,name:p.name,typeName:p.typeName||typeName(p.type),releasedYear:p.releasedYear,score:p.score,sold:p.sold||0,revenue:p.revenue||0,quote:p.reviewQuote||productReviewQuote(p)}});
  }
  function settleAll(state){return settleMonth(state).concat(settleOdm(state))}
  window.OperationsGame={themeObsolete:themeObsolete,supplyCrises:supplyCrises,activeSupplyCrisis:activeSupplyCrisis,warningSupplyCrisis:warningSupplyCrisis,supplyCrisisFactor:supplyCrisisFactor,commercialProjectStep:commercialProjectStep,commercialSupportPreview:commercialSupportPreview,arrangeCommercialSupport:arrangeCommercialSupport,commercialProjectOffers:commercialProjectOffers,commercialProjectPreview:commercialProjectPreview,materials:materials,types:types,themes:themes,modes:modes,launchPlans:launchPlans,proposalPlans:proposalPlans,featurePlans:featurePlans,prototypePlans:prototypePlans,decisionFor:decisionFor,routes:routes,audiences:audiences,platforms:platforms,typeName:typeName,canonicalType:canonicalType,availableTypes:availableTypes,availablePlatforms:availablePlatforms,nameAvailability:nameAvailability,conceptPreview:conceptPreview,proposalResearchPreview:proposalResearchPreview,startProposalResearch:startProposalResearch,settleProposalResearch:settleProposalResearch,productStartPreview:productStartPreview,decisions:decisions,focusPlans:focusPlans,salesTeamBoost:salesTeamBoost,supplierPlans:supplierPlans,ensure:ensure,quote:quote,effectiveSupplyMultiplier:effectiveSupplyMultiplier,purchasePreview:purchasePreview,order:order,inventoryAuditPreview:inventoryAuditPreview,confirmInventoryAudit:confirmInventoryAudit,supplierPerformance:supplierPerformance,supplierPolicyPreview:supplierPolicyPreview,applySupplierPolicy:applySupplierPolicy,orderExceptionPreview:orderExceptionPreview,resolveOrderException:resolveOrderException,payablePreview:payablePreview,payOrderBalance:payOrderBalance,prepayOrderBalance:prepayOrderBalance,deferOrderPayment:deferOrderPayment,monthlyFocusPreview:monthlyFocusPreview,chooseMonthlyFocus:chooseMonthlyFocus,completeMonthlyFocus:completeMonthlyFocus,startProduct:startProduct,cancelProject:cancelProject,projectTeam:projectTeam,setProjectAllocation:setProjectAllocation,setMode:setMode,setProjectWeights:setProjectWeights,defaultResearchWeights:defaultResearchWeights,researchWeightBudget:researchWeightBudget,prototypeGatePreview:prototypeGatePreview,resolvePrototypeGate:resolvePrototypeGate,milestonePreview:milestonePreview,resolveMilestone:resolveMilestone,reviewScore:reviewScore,researchMonthlyQuote:researchMonthlyQuote,testPreview:testPreview,addTest:addTest,releasePreview:releasePreview,release:release,productionQuote:productionQuote,queueProduction:queueProduction,qualityCosts:qualityCosts,qualityContactPreview:qualityContactPreview,qualityResolutionPreview:qualityResolutionPreview,contactQualityCustomers:contactQualityCustomers,resolveQualityIncident:resolveQualityIncident,lineCost:lineCost,expandLine:expandLine,settleMonth:settleAll};
  window.OperationsGame.settleLicenseRoyalties=settleLicenseRoyalties;
  window.OperationsGame.commercialProjectForecast=commercialProjectForecast;
  Object.assign(window.OperationsGame,{eraIndex:eraIndex,eraAmount:eraAmount,priceBand:priceBand,repriceProducts:repriceProducts});
  Object.assign(window.OperationsGame,{commercialIncidentPreview:commercialIncidentPreview,settleCommercialIncident:settleCommercialIncident,settleCommercialProject:settleCommercialProject,commercialOverduePenalty:commercialOverduePenalty,incidentRisk:incidentRisk});
  // #P1 续作/移植：把门槛常量导出给视图层，避免 UI 候选列表与模型判定漂移。
  window.OperationsGame.sequelThresholds={minScore:SEQUEL_MIN_SCORE,minSold:SEQUEL_MIN_SOLD};
  window.OperationsGame.licenseThresholds={costFactor:LICENSE_COST_FACTOR,startProgress:LICENSE_START_PROGRESS,scoreCap:LICENSE_SCORE_CAP,royaltyRate:LICENSE_ROYALTY_RATE};
  window.OperationsGame.productReviewQuote=productReviewQuote;
  window.OperationsGame.hallOfFame=hallOfFame;
  Object.assign(window.OperationsGame,{ownConsoles:ownConsoles,consoleInstallBase:consoleInstallBase,consoleAttachBoost:consoleAttachBoost,ownConsolePreview:ownConsolePreview,registerOwnConsole:registerOwnConsole,replicateQuote:replicateQuote,replicateProduct:replicateProduct,isSoftProduct:isSoftProduct,releaseResults:releaseResults,odmCapacity:odmCapacity,odmBaseCapacity:odmBaseCapacity,odmHardCapacity:odmHardCapacity,odmDefectRate:ODM_DEFECT_RATE,odmPremium:ODM_PREMIUM,odmPremiumUrgent:ODM_PREMIUM_URGENT,baseUnitCost:odmUnitCost,trackCopyCostFloor:trackCopyCostFloor,laborIndex:laborIndex,odmQuote:odmQuote,orderOdm:orderOdm,settleOdm:settleOdm,licenseRoyaltyQuote:licenseRoyaltyQuote});
  // 阶段三 软件版本维护：纯函数式扩展，preview 与 settle 同口径
  Object.assign(window.OperationsGame,{maintainProductPreview:maintainProductPreview,maintainProduct:maintainProduct,refactorProductPreview:refactorProductPreview,refactorProduct:refactorProduct});
  // P3-2 游戏平台分成：平台费率表 + 查询函数（渠道销售结算挂 market.js recordChannelSale）
  Object.assign(window.OperationsGame,{platformCommissions:PLATFORM_COMMISSIONS,platformCommission:platformCommission,projectTakenBy:projectTakenBy});
  // P3-3 硬件首作试产认证：报价（seeded 良率幂等）+ 结算导出
  Object.assign(window.OperationsGame,{toolingQuote:toolingQuote,settleTooling:settleTooling,toolingBase:{fee:TOOLING_BASE_FEE,yieldMin:TOOLING_YIELD_MIN,yieldMax:TOOLING_YIELD_MAX}});
  // 三轨分化对外口径（2026-09-22）：赛道档案、赛道查询、产品生命周期读数。
  Object.assign(window.OperationsGame,{trackProfiles:trackProfiles,trackProfile:trackProfile,productEndurance:productEndurance});
  // P2-3 经营资质：赛道门槛报价、单独办理、立项连带办理、资质名录。
  Object.assign(window.OperationsGame,{certQuote:certQuote,certRequired:certRequired});
  // P2-4 赛道经验：等级读数、常量与手动结算出口。
  Object.assign(window.OperationsGame,{trackExpOf:trackExpOf,trackExpLevel:trackExpLevel,awardTrackExp:awardTrackExp,trackExpLimits:{maxLevel:TRACK_EXP_MAX_LEVEL,minScore:TRACK_EXP_MIN_SCORE,costDiscount:TRACK_EXP_COST_DISCOUNT,leaderGain:TRACK_EXP_LEADER_GAIN,speedBonus:TRACK_EXP_SPEED_BONUS}});
  // 题材按年代释放：可用列表、解锁进度、单题材门槛判定。
  Object.assign(window.OperationsGame,{availableThemes:availableThemes,themeProgress:themeProgress,themeUnlocked:themeUnlocked,themeUnlocks:themeUnlocks});
  // 年度行业评选：参评预览、获奖名录、需求加成常量。
  Object.assign(window.OperationsGame,{awardPreview:awardPreview,awardRating:awardRating,settleAnnualAward:settleAnnualAward,awardLimits:{minScore:AWARD_MIN_SCORE,month:AWARD_MONTH,months:AWARD_DEMAND_MONTHS,bestBoost:AWARD_BEST_BOOST,trackBoost:AWARD_TRACK_BOOST}});
  // P2-5 分轨关键维度加成：发布时按赛道关键维度相对四维均值的偏离，给 marketFit 一个 [-3,+6] 的加成。
  Object.assign(window.OperationsGame,{trackFitBonus:trackFitBonus,trackFitLimits:{gain:TRACK_FIT_GAIN,min:TRACK_FIT_MIN,max:TRACK_FIT_MAX}});
  // 自研里程碑：纯记录层的第二条进度线（定义 / 手动结算 / 看板读数）。
  Object.assign(window.OperationsGame,{studioMilestoneDefs:studioMilestoneDefs,settleStudioMilestones:settleStudioMilestones,studioMilestoneBoard:studioMilestoneBoard});
  // P2-2 硬件售后计提：单产品计提预览与月度结算出口。
  Object.assign(window.OperationsGame,{afterSalesQuote:afterSalesQuote,settleAfterSales:settleAfterSales,afterSalesLimits:{window:AFTERSALES_WINDOW,scale:AFTERSALES_SCALE}});
  // 四线分类与游戏内容题材（2026-11-18）。
  Object.assign(window.OperationsGame,{productLines:productLines,productLineOf:productLineOf,productLineGroups:productLineGroups,gameContents:gameContents,availableGameContents:availableGameContents,productRole:productRole,productFamily:productFamily,competitionGuidance:competitionGuidance});
  Object.assign(window.OperationsGame,{gameFreshness:gameFreshness,consoleEcosystem:consoleEcosystem,productPortfolioGuidance:productPortfolioGuidance,launchTimings:launchTimings,transitionPlans:transitionPlans,releaseTimingPreview:releaseTimingPreview,productTransitionPreview:productTransitionPreview});
  // V2 自研深化（2026-12-01）：主创任命与倍率 / 时代标杆图鉴 / 赛道专属动态事件与灵感爆发
  Object.assign(window.OperationsGame,{benchmarkCombos:benchmarkCombos,matchBenchmarkCombo:matchBenchmarkCombo,comboCodex:comboCodex,leaderSynergy:leaderSynergy,leaderCandidates:leaderCandidates,setProjectLeader:setProjectLeader,studioEventDefs:studioEventDefs,resolveStudioEvent:resolveStudioEvent});
})();
