(function(){
  'use strict';
  var Cash=window.GameCash || (typeof require==='function'?require('./cash.js'):null);
  var climates=[
    {from:1984,name:'创业启蒙期',demand:1},{from:1988,name:'价格波动期',demand:-2},{from:1992,name:'市场扩张期',demand:2},{from:1998,name:'产业调整期',demand:0},{from:2004,name:'国产化机遇期',demand:-1},{from:2008,name:'金融震荡期',demand:-3},{from:2015,name:'移动互联期',demand:3},{from:2020,name:'供应链调整期',demand:-2},{from:2024,name:'智能产业期',demand:4}
  ];
  var eraActs=[
    {act:1,from:1984,to:1987,name:'第一幕 · 破土',summary:'电子一条街起步，汉卡、微机与个体创业者共同点燃中关村火种。'},
    {act:2,from:1988,to:1997,name:'第二幕 · 浪潮',summary:'试验区获批、价格闯关与南方谈话交织，外资入华与国产整机正面交锋。'},
    {act:3,from:1998,to:2007,name:'第三幕 · 触网',summary:'中关村科技园成立、入世与电商觉醒，软件、网络与电子卖场全面起势。'},
    {act:4,from:2008,to:2014,name:'第四幕 · 换挡',summary:'金融震荡中孕育 3G/4G 与触屏终端革命，移动互联网重塑商业格局。'},
    {act:5,from:2015,to:2026,name:'第五幕 · 智变',summary:'卖场转型、国产替代与生成式 AI 浪潮奔涌，迈向智能产业新纪元。'}
  ];
  function eraAct(year){var y=Number(year)||1984;return eraActs.reduce(function(cur,item){return y>=item.from?item:cur},eraActs[0])}
  var prices={
    1984:{value:2.8,metric:'商品零售价格',period:'1984年全年',status:'proxy'},1985:{value:9.3},1986:{value:6.5},1987:{value:7.3},1988:{value:18.8},1989:{value:18},1990:{value:3.1},1991:{value:3.4},1992:{value:6.4},1993:{value:14.7},1994:{value:24.1},1995:{value:17.1},1996:{value:8.3},1997:{value:2.8},1998:{value:-.8},1999:{value:-1.4},2000:{value:.4},2001:{value:.7},2002:{value:-.8},2003:{value:1.2},2004:{value:3.9},2005:{value:1.8},2006:{value:1.5},2007:{value:4.8},2008:{value:5.9},2009:{value:-.7},2010:{value:3.3},2011:{value:5.4},2012:{value:2.6},2013:{value:2.6},2014:{value:2},2015:{value:1.4},2016:{value:2},2017:{value:1.6},2018:{value:2.1},2019:{value:2.9},2020:{value:2.5},2021:{value:.9},2022:{value:2},2023:{value:.2},2024:{value:.2},2025:{value:0},2026:{value:.9,period:'2026年1—8月平均',status:'provisional'}
  };
  var dataSources=[
    {name:'国家统计局·1984 年国民经济和社会发展统计公报',url:'https://www.stats.gov.cn/sj/tjgb/ndtjgb/qgndtjgb/202302/t20230206_1901927.html'},
    {name:'国家统计局·2025 年城镇单位就业人员平均工资',url:'https://www.stats.gov.cn/xxgk/sjfb/zxfb2020/202605/t20260515_1963707.html'},
    {name:'国家统计局·历史价格指数',url:'https://www.stats.gov.cn/sj/ndsj/yb2004-c/html/I0901ac.htm'},
    {name:'国家统计局·2025年统计公报',url:'https://www.stats.gov.cn/sj/zxfb/202602/t20260228_1962662.html'},
    {name:'国家统计局·2026年8月CPI',url:'https://www.stats.gov.cn/xxgk/sjfb/zxfb2020/202609/t20260909_1965263.html'},
    {name:'中关村示范区·发展历程',url:'https://www.ncsti.gov.cn/kjdt/yqdy/?idx=8'},
    {name:'CNNIC·中国互联网大事记',url:'https://www3.cnnic.cn/n4/2022/0401/c87-912.html'},
    {name:'工业和信息化部·3G 牌照节点',url:'https://www.miit.gov.cn/zwgk/zcwj/wjfb/gg/art/2020/art_1784fc5237774bec892e4b44c677e7bc.html'},
    {name:'上海证券交易所·本所简介',url:'https://www.sse.com.cn/aboutus/overview/'},
    {name:'深圳证券交易所·本所介绍',url:'https://www.szse.cn/aboutus/sse/introduction/'},
    {name:'中国网信网·4G 牌照节点',url:'https://www.cac.gov.cn/2014-04/18/c_126407251.htm'},
    {name:'中国网信网·互联网+行动',url:'https://www.cac.gov.cn/2015-07/04/c_1115815010.htm'},
    {name:'中国网信网·5G 商用牌照节点',url:'https://www.cac.gov.cn/2019-06/06/c_1124591450.htm'},
    {name:'中国政府网·生成式人工智能管理办法',url:'https://www.gov.cn/zhengce/zhengceku/202307/content_6891752.htm'}
  ];
  // 事件即世界效果：official 为有官方来源的真实节点，scenario 为基于史实的经营压力测试。
  // world 字段在事件触发当月自动生效（玩家选什么都不能阻止时代），按月衰减；
  // options 为定制应对（缺省用通用三项）。描述里必须写明量级与时长——世界可预判、可应对。
  var events={
    '1984-1':{id:'market-birth',title:'电子一条街创业窗口',desc:'中关村电子一条街自1983年起形成，科技企业与个体经营者在此聚集。',sourceType:'official'},
    '1984-5':{id:'stone-found',title:'两通两海聚齐电子一条街',desc:'1984 年四通（5 月）、信通（11 月）先后创立，与京海、科海并称"两通两海"，一条街的科技企业生态成型，预计 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12}},
    '1984-3':{id:'pc-first-wave',title:'国产 PC 首波上市',desc:'1984 年起国产微型计算机陆续上市，单位采购与爱好者需求同步启动，预计 12 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:12},options:{
      stock:{name:'备货抢首发',cost:18000,effect:'采购成本保护 3 个月，抢占首批订单',effects:{supplyLock:3}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，维持当前经营',effects:{}},
      promote:{name:'借势推广',cost:12000,effect:'声望 +2、知名度 +4',effects:{rep:2,awareness:4}}}},
    '1985-6':{id:'hanka-wave',title:'汉卡热潮',desc:'联想式汉卡带动中文信息处理需求，整机与外设市场持续升温，预计 12 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:12},options:{
      bundle:{name:'推出汉卡装机套餐',cost:12000,effect:'顺应中文办公热潮：知名度 +5、声望 +2',effects:{rep:2,awareness:5,share:1}},
      tech:{name:'钻研中文处理技术',cost:15000,effect:'夯实技术口碑：声望 +3、团队士气 +4',effects:{rep:3,morale:4}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，维持当前经营',effects:{}}}},
    '1985-8':{id:'gwpch-2w',title:'长城 0520CH 供不应求',desc:'首批 50 台样机发布后订货迅速破万，国产微机进入放量周期，预计 12 个月需求 +1、大盘情绪 +1。',sourceType:'official',world:{demand:1,sentiment:1,months:12}},
    '1988-5':{id:'trial-zone',title:'新技术产业开发试验区成立',desc:'1988年5月，国务院批准北京市新技术产业开发试验区成立，政策利好预计带来 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12}},
    '1988-9':{id:'price-reform',title:'价格闯关',desc:'物价改革引发抢购与通胀（1988 年商品零售价格上涨 18.8%），消费观望情绪蔓延，预计 6 个月需求 -2。',sourceType:'scenario',world:{demand:-2,months:6},options:{
      hedge:{name:'提前锁料稳价',cost:16000,effect:'采购成本保护 4 个月，抵御通胀波动',effects:{supplyLock:4}},
      subsidy:{name:'发放物价补贴',cost:9000,effect:'全员士气 +5，士气保护 3 个月',effects:{morale:5,moraleShield:3}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，承受通胀与士气压力',effects:{}}}},
    '1992-2':{id:'southern-tour',title:'南方谈话掀起经商潮',desc:'1992 年初南方谈话后全国掀起经商办企业热潮，预计 18 个月需求 +2、大盘情绪 +2。',sourceType:'official',world:{demand:2,sentiment:2,months:18},options:{
      expand:{name:'趁东风大举拓客',cost:18000,effect:'借经商热潮放量：知名度 +6、声望 +2',effects:{rep:2,awareness:6,share:1}},
      brand:{name:'打响中关村招牌',cost:12000,effect:'强化行业地位：声望 +3、知名度 +3',effects:{rep:3,awareness:3}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，按原节奏经营',effects:{}}}},
    '1993-7':{id:'macro-tightening',title:'宏观调控收紧',desc:'为抑制过热与通胀（1994 年 CPI 达 24.1%）实施宏观调控，信贷与消费同步收紧，预计 12 个月需求 -2。',sourceType:'scenario',world:{demand:-2,months:12},options:{
      tighten:{name:'降本稳住团队',cost:6000,effect:'士气保护 4 个月，熬过紧缩周期',effects:{moraleShield:4,morale:3}},
      counter:{name:'逆周期稳供货',cost:15000,effect:'采购成本保护 4 个月、声望 +2',effects:{supplyLock:4,rep:2}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，静待政策转暖',effects:{}}}},
    '1997-7':{id:'asia-crisis',title:'亚洲金融危机',desc:'东南亚金融风暴波及出口与外向型客户预算，预计 12 个月需求 -1、大盘情绪 -1。',sourceType:'scenario',world:{demand:-1,sentiment:-1,months:12}},
    '1999-6':{id:'science-park',title:'中关村科技园区获批',desc:'1999年6月，国务院批准建设中关村科技园区，产业集聚效应预计带来 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12}},
    '2000-4':{id:'dotcom-bust',title:'互联网泡沫破裂',desc:'纳斯达克崩盘传导至国内互联网概念，资本急冻，预计 12 个月大盘情绪 -3、需求 -1。',sourceType:'scenario',world:{demand:-1,sentiment:-3,months:12},options:{
      cut:{name:'收缩过冬',cost:0,effect:'团队士气保护 3 个月（免除通胀士气损失）',effects:{moraleShield:3}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，维持当前经营',effects:{}},
      invest:{name:'逆势投入',cost:25000,effect:'泡沫期人才与资源便宜：声望 +2、知名度 +4',effects:{rep:2,awareness:4}}}},
    '2001-12':{id:'wto',title:'加入世界贸易组织',desc:'2001年12月，中国正式加入 WTO，出口与外资采购同步放量，预计 24 个月需求 +2。',sourceType:'official',world:{demand:2,months:24},options:{
      export:{name:'布局外贸与国际认证',cost:18000,effect:'对接国际标准：声望 +3、知名度 +5',effects:{rep:3,awareness:5,share:1,setFlag:'wtoExport'}},
      brand:{name:'借开放东风拓渠道',cost:12000,effect:'扩大品牌声量：知名度 +6',effects:{awareness:6}},
      steady:{name:'稳健观望',cost:0,effect:'专注国内存量市场',effects:{}}}},
    '2003-4':{id:'sars',title:'非典疫情',desc:'2003 年春非典疫情冲击线下商业，门店客流锐减，预计 6 个月需求 -2；线上交易与远程办公逆势萌芽。',sourceType:'official',world:{demand:-2,months:6},options:{
      online:{name:'转向线上与远程交付',cost:15000,effect:'顺势转型：6 个月需求 +1 对冲疫情冲击',effects:{mitigate:{demand:1,months:6},setFlag:'sarsOnline'}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，维持当前经营',effects:{}},
      care:{name:'稳住团队',cost:8000,effect:'全员士气 +6，士气保护 3 个月',effects:{morale:6,moraleShield:3}}}},
    '2003-10':{id:'post-sars-online',title:'非典后电商觉醒',desc:'非典催生的线上习惯延续，电商平台与网上开店需求快速上升，预计 12 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:12},options:{
      ecommerce:{name:'加码线上直营渠道',cost:14000,effect:'承接线上消费潮：知名度 +5、声望 +1',effects:{rep:1,awareness:5,share:1},chainFlag:'sarsOnline',chainNote:'非典期提前布局线上，转化事半功倍',chainDiscount:.5,chainEffects:{awareness:4,share:1}},
      steady:{name:'稳健观望',cost:0,effect:'继续以线下渠道为主',effects:{}}}},
    '2008-10':{id:'finance-shock',title:'全球金融危机冲击',desc:'外部需求和客户预算收紧，预计 18 个月需求 -3、大盘情绪 -3；现金安全线与应收回款更重要。',sourceType:'scenario',world:{demand:-3,sentiment:-3,months:18},options:{
      conserve:{name:'现金为王',cost:0,effect:'团队士气保护 3 个月（免除通胀士气损失）',effects:{moraleShield:3}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，维持当前经营',effects:{}},
      expand:{name:'逆势扩张',cost:30000,effect:'危机中抢占市场：声望 +3、知名度 +6',effects:{rep:3,awareness:6,share:2}}}},
    '2009-1':{id:'3g-license',title:'3G 牌照发放',desc:'2009年1月，工信部发放三张 3G 牌照，移动互联网产业链启动，预计 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12},options:{
      mobile3g:{name:'对接运营商与移动终端',cost:16000,effect:'切入 3G 产业链：知名度 +5、声望 +2',effects:{rep:2,awareness:5,share:1},chainFlag:'internetPioneer',chainNote:'1994 年起深耕网络业务，3G 对接费用减半且声望额外 +2',chainDiscount:.5,chainEffects:{rep:2,awareness:2}},
      steady:{name:'稳健观望',cost:0,effect:'观察资费与终端普及节奏',effects:{}}}},
    '2009-10':{id:'win7-iphone',title:'Windows 7 与 iPhone 同月入华',desc:'2009 年 10 月 Windows 7 全球发布、iPhone 通过联通正式开售，换机与智能终端预期共振，预计 9 个月需求 +2。',sourceType:'official',world:{demand:2,months:9},options:{
      terminal:{name:'顺势发力智能终端与系统适配',cost:16000,effect:'抢抓换机窗口：知名度 +6、声望 +2',effects:{rep:2,awareness:6,share:1,setFlag:'smartTerminal'}},
      steady:{name:'稳健观望',cost:0,effect:'按既有产品线承接自然换机',effects:{}}}},
    '2009-3':{id:'innovation-zone',title:'国家自主创新示范区成立',desc:'2009年3月，中关村成为首个国家自主创新示范区，政策与资本集聚预计带来 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12},options:{
      apply:{name:'申报示范区重点项目',cost:14000,effect:'强化自主创新背书：声望 +4、知名度 +3',effects:{rep:4,awareness:3},chainFlag:'plan863',chainNote:'863 计划时期积累的科研院所渊源见效，费用减半且声望额外 +2',chainDiscount:.5,chainEffects:{rep:2,awareness:3}},
      steady:{name:'稳健观望',cost:0,effect:'按原计划推进主营业务',effects:{}}}},
    '2012-10':{id:'sixteen-parks',title:'中关村扩展为一区十六园',desc:'2012年10月，中关村国家自主创新示范区空间规模和布局调整获批，产业腹地扩大预计带来 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12}},
    '2013-12':{id:'4g-license',title:'4G 牌照发放',desc:'2013年12月，工信部发放 4G 牌照，移动应用与智能终端换代启动，预计 12 个月需求 +2。',sourceType:'official',world:{demand:2,months:12},options:{
      app:{name:'发力移动终端与生态',cost:16000,effect:'抢占 4G 换代窗口：知名度 +6、声望 +2',effects:{rep:2,awareness:6,share:1},chainFlag:'mobileEarly',chainNote:'2007 年提前启动移动预研，费用减半且声望额外 +2',chainDiscount:.5,chainEffects:{rep:2,share:1}},
      steady:{name:'稳健观望',cost:0,effect:'等待生态成熟再跟进',effects:{}}}},
    '2015-3':{id:'mass-innovation',title:'双创与互联网+',desc:'2015 年「大众创业、万众创新」与「互联网+」行动写入政府工作报告，创业与数字化需求高涨，预计 18 个月需求 +2、大盘情绪 +2。',sourceType:'official',world:{demand:2,sentiment:2,months:18},options:{
      ecosystem:{name:'借势打造开放生态',cost:16000,effect:'品牌与渠道共振：声望 +3、知名度 +5',effects:{rep:3,awareness:5,share:1}},
      talent:{name:'稳团队防挖角',cost:10000,effect:'双创热潮下稳定军心：全员士气 +6、士气保护 3 个月',effects:{morale:6,moraleShield:3}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，聚焦既有主业',effects:{}}}},
    '2015-5':{id:'premier-coffee',title:'总理到访创业大街',desc:'2015 年 5 月总理到中关村创业大街调研并在 3W 喝了一杯咖啡，双创热度达到顶点，预计 6 个月需求 +1、大盘情绪 +1。',sourceType:'official',world:{demand:1,sentiment:1,months:6}},
    '2015-10':{id:'mall-transform',title:'电子卖场启动转型',desc:'2015 年《中关村大街发展规划》提出 3-5 年内告别电子卖场，e 世界、百脑汇相继关停，渠道格局巨变，预计 12 个月需求 -1。',sourceType:'official',world:{demand:-1,months:12},options:{
      transform:{name:'门店体验升级 + 线上引流',cost:15000,effect:'顺应转型：6 个月需求 +1 对冲线下萎缩，知名度 +4',effects:{awareness:4,mitigate:{demand:1,months:6}}},
      steady:{name:'稳健观望',cost:0,effect:'维持现有渠道结构',effects:{}}}},
    '2018-7':{id:'trade-war',title:'中美贸易争端',desc:'2018 年起美方对华加征关税，关键物料与采购成本承压，预计 12 个月需求 -1、采购成本 +2%（供应锁价不能豁免）。',sourceType:'scenario',world:{demand:-1,purchase:2,months:12},options:{
      local:{name:'国产替代采购',cost:20000,effect:'重构供应链：采购成本保护 6 个月',effects:{supplyLock:6,setFlag:'localSupply'}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，维持当前经营',effects:{}},
      stock:{name:'战略备货',cost:24000,effect:'提前囤料：采购成本保护 9 个月',effects:{supplyLock:9}}}},
    '2018-4':{id:'zte-ban',title:'中兴遭遇出口管制',desc:'2018 年 4 月美国对中兴启用 7 年禁售令，"缺芯少魂"成为全民议题，自主可控预算骤增，预计 12 个月需求 +1、采购成本 +2%。',sourceType:'official',world:{demand:1,purchase:2,months:12}},
    '2020-2':{id:'supply-shock',title:'全球供应链冲击',desc:'关键物料供应趋紧，预计 12 个月需求 -2、采购成本 +2%、大盘情绪 -2；库存覆盖与供应商可靠性受到考验。',sourceType:'scenario',world:{demand:-2,sentiment:-2,purchase:2,months:12},options:{
      stock:{name:'锁定供应',cost:20000,effect:'采购成本保护 6 个月',effects:{supplyLock:6}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，维持当前经营',effects:{}},
      remote:{name:'远程交付',cost:12000,effect:'交付线上化：6 个月需求 +1 对冲冲击',effects:{mitigate:{demand:1,months:6}}}}},
    '2020-3':{id:'new-infra',title:'新基建定调',desc:'2020 年 3 月中央明确加快 5G 网络、数据中心等新型基础设施建设，预计 15 个月需求 +2。',sourceType:'official',world:{demand:2,months:15},options:{
      infra:{name:'切入政企数字化与算力配套',cost:18000,effect:'承接新基建预算：声望 +3、知名度 +5',effects:{rep:3,awareness:5,share:1}},
      steady:{name:'稳健观望',cost:0,effect:'聚焦既有客户群稳步出货',effects:{}}}},
    '2020-6':{id:'remote-work',title:'远程办公潮',desc:'疫情推动远程办公与数字化采购常态化，办公设备与协作工具需求上行，预计 12 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:12}},
    '2023-7':{id:'genai-wave',title:'生成式 AI 管理新规落地',desc:'2023年7月，《生成式人工智能服务管理暂行办法》发布，AI 应用进入合规化快车道，企业智能化改造需求爆发，预计 24 个月需求 +3、大盘情绪 +2。',sourceType:'official',world:{demand:3,sentiment:2,months:24},options:{
      genai:{name:'全线接入合规大模型应用',cost:18000,effect:'抢占智能应用潮头：声望 +3、知名度 +6',effects:{rep:3,awareness:6,share:1},chainFlag:'aiEarly',chainNote:'2017 年提前布局智能研发，厚积薄发额外获益',chainDiscount:.5,chainEffects:{rep:3,share:1}},
      comply:{name:'优先合规与安全审计',cost:10000,effect:'稳健建立合规口碑：声望 +2、士气 +4',effects:{rep:2,morale:4}},
      steady:{name:'稳健观望',cost:0,effect:'保持现有产品路线',effects:{}}}},
    '2023-8':{id:'llm-public',title:'首批国产大模型向公众开放',desc:'2023 年 8 月 31 日百度文心一言、百川、智谱清言等首批通过备案全面开放，AI 应用采购进入实操阶段，预计 12 个月需求 +2。',sourceType:'official',world:{demand:2,months:12}},
    '2025-1':{id:'smart-industry',title:'智能产业深化',desc:'AI 与实体经济深度融合，行业智能化预算持续释放，预计 12 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:12}},
    '1984-8':{id:'pc-vendor-boom',title:'电脑公司注册潮',desc:'1984 年中关村新增电脑企业数十家，装机与培训需求集中释放，预计 9 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:9}},
    '1985-11':{id:'great-wall-pc',title:'长城 0520CH 量产',desc:'国产微机进入规模化生产，整机价格步入下行通道，预计 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12}},
    '1986-6':{id:'hanka-price-war',title:'汉卡价格战',desc:'多家厂商汉卡产品集中上市引发价格竞争，预计 9 个月需求 -1、采购成本 +1%。',sourceType:'scenario',world:{demand:-1,purchase:1,months:9}},
    '1986-8':{id:'plan-863',title:'863 计划启动',desc:'1986 年 3 月四位科学家上书获中央批复，高技术研究发展计划（信息技术列七大领域之一）落地，科研信息化预算释放，预计 18 个月需求 +1、大盘情绪 +1。',sourceType:'official',world:{demand:1,sentiment:1,months:18},options:{
      bid:{name:'对接科研院所课题',cost:14000,effect:'切入高技术配套：声望 +4、知名度 +3',effects:{rep:4,awareness:3,setFlag:'plan863'}},
      steady:{name:'稳健观望',cost:0,effect:'专注商业流通业务',effects:{}}}},
    '1987-3':{id:'one-street-renamed',title:'电子一条街正式定名',desc:'中关村电子一条街品牌确立，客流与订单进一步集中，预计 6 个月需求 +1。',sourceType:'official',world:{demand:1,months:6}},
    '1987-9':{id:'first-email',title:'中国第一封电子邮件发出',desc:'1987 年 9 月"越过长城，走向世界"从北京发往德国，数据通信开始进入国人视野，预计 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12}},
    '1987-10':{id:'kit-market-hot',title:'散件市场火爆',desc:'兼容机散件现货紧张，渠道加价采购，预计 6 个月采购成本 +2%。',sourceType:'scenario',world:{purchase:2,months:6},options:{
      stock:{name:'提前锁单备货',cost:15000,effect:'采购成本保护 3 个月',effects:{supplyLock:3,setFlag:'kitSupplyLocked'}},
      steady:{name:'按需采购',cost:0,effect:'接受现货溢价',effects:{}}}},
    '1989-4':{id:'import-tighten',title:'进口审批收紧',desc:'关键进口部件审批周期拉长，预计 9 个月采购成本 +2%、需求 -1。',sourceType:'scenario',world:{demand:-1,purchase:2,months:9},options:{
      local:{name:'切换本地替代渠道',cost:14000,effect:'采购成本保护 4 个月，降低断货风险',effects:{supplyLock:4},chainFlag:'kitSupplyLocked',chainNote:'1987 年锁单沉淀的老渠道保供，费用减半且锁价延至 6 个月',chainDiscount:.5,chainEffects:{supplyLock:6}},
      steady:{name:'稳健观望',cost:0,effect:'承受进口审批波动',effects:{}}}},
    '1989-12':{id:'printer-demand',title:'票据打印设备普及',desc:'财务电算化带动打印机与票据设备采购，预计 9 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:9}},
    '1989-9':{id:'virus-first',title:'小球病毒侵入国内',desc:'1989 年 4 月国内首例计算机病毒报告，公安部 9 月发文要求加强防治，杀毒与安全管理需求萌芽，预计 9 个月需求 +1。',sourceType:'official',world:{demand:1,months:9}},
    '1990-3':{id:'stock-market-open',title:'沪深交易所开业',desc:'1990 年底沪深交易所相继开业，资本意识觉醒，预计 12 个月大盘情绪 +2。',sourceType:'official',world:{sentiment:2,months:12}},
    '1992-6':{id:'tech-share-reform',title:'科研院所分流下海',desc:'科研人员下海创业成风，技术供给增加，预计 9 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:9}},
    '1993-2':{id:'corp-standard',title:'公司法施行',desc:'现代企业制度确立，公司注册与采购规范化，预计 6 个月需求 +1、大盘情绪 +1。',sourceType:'official',world:{demand:1,sentiment:1,months:6}},
    '1993-11':{id:'legend-586',title:'联想推出首台 586',desc:'1993 年 11 月联想 586 面世，国产整机与国际主流同步进入奔腾时代，预计 9 个月需求 +1。',sourceType:'official',world:{demand:1,months:9}},
    '2001-5':{id:'pc-popularization',title:'家用电脑普及提速',desc:'家用电脑价格下探至万元内，个人市场扩容，预计 9 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:9}},
    '2001-9':{id:'campus-network',title:'校园网二期扩容',desc:'高校信息化投资落地，网络设备需求上行，预计 6 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:6}},
    '2013-5':{id:'o2o-food',title:'外卖平台混战',desc:'地推补贴战抬升渠道成本，预计 6 个月需求 -1。',sourceType:'scenario',world:{demand:-1,months:6}},
    '2013-8':{id:'freq-redeem',title:'余额理财冲击存款',desc:'居民资金流向变化，存款竞争传导至企业信贷，预计 9 个月大盘情绪 -1。',sourceType:'scenario',world:{sentiment:-1,months:9}},
    '2025-8':{id:'ai-embedded',title:'端侧 AI 全面嵌入',desc:'AI 能力成为终端标配，换机与授权需求共振，预计 12 个月需求 +2。',sourceType:'scenario',world:{demand:2,months:12}},
    '2026-9':{id:'quantum-pilot',title:'量子计算试点落地',desc:'行业级量子试点启动，前沿设备预算释放，预计 6 个月需求 +1、大盘情绪 +1。',sourceType:'scenario',world:{demand:1,sentiment:1,months:6}},
    '1990-9':{id:'asian-games',title:'亚运会采购潮',desc:'北京亚运会带动办公自动化与显示设备采购，预计 6 个月需求 +1。',sourceType:'official',world:{demand:1,months:6}},
    '1991-5':{id:'gold-engineering',title:'金卡工程筹备启动',desc:'金融电子化试点酝酿，金融行业 IT 需求先行升温，预计 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12}},
    '1991-10':{id:'wps-era',title:'WPS 风靡全国',desc:'求伯君单枪匹马写就的 WPS 占据中文字处理九成市场，办公软件成为装机标配，预计 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12}},
    '1994-4':{id:'jintong-internet',title:'全功能接入国际互联网',desc:'1994 年 4 月中国全功能接入国际互联网，网络设备与服务需求萌芽，预计 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12},options:{
      pioneer:{name:'抢先布局网络业务',cost:15000,effect:'抢占联网先机：声望 +3、知名度 +4',effects:{rep:3,awareness:4,setFlag:'internetPioneer'}},
      steady:{name:'稳健观望',cost:0,effect:'继续深耕传统桌面市场',effects:{}}}},
    '1994-10':{id:'vat-reform',title:'分税制改革落地',desc:'税制改革后企业采购决策更谨慎，预计 6 个月需求 -1。',sourceType:'scenario',world:{demand:-1,months:6}},
    '1994-2':{id:'legend-ipo',title:'联想香港上市',desc:'1994 年 2 月联想在港交所挂牌，进口电脑关税同期从 200% 降至 26%，国际品牌大举进入，国产阵营背水一战，预计 6 个月大盘情绪 -1、采购成本 -1%。',sourceType:'official',world:{sentiment:-1,purchase:-1,months:6}},
    '1995-8':{id:'prc-cyber-cafe',title:'网吧审批放开',desc:'网吧在全国主要城市兴起，组网与终端需求集中释放，预计 12 个月需求 +2。',sourceType:'scenario',world:{demand:2,months:12}},
    '1995-5':{id:'yinghaiwei',title:'瀛海威竖起信息高速路广告牌',desc:'1995 年 5 月"中国人离信息高速公路还有多远——向北 1500 米"竖立在白石桥，ISP 启蒙时代开启，预计 9 个月需求 +1、大盘情绪 +1。',sourceType:'official',world:{demand:1,sentiment:1,months:9}},
    '1996-2':{id:'window95-launch',title:'Windows 95 中文版发布',desc:'操作系统换代带动整机升级潮，预计 12 个月需求 +2、大盘情绪 +1。',sourceType:'official',world:{demand:2,sentiment:1,months:12},options:{
      upgrade:{name:'推出图形界面升级方案',cost:15000,effect:'承接换机浪潮：知名度 +6、声望 +2',effects:{rep:2,awareness:6,share:1}},
      steady:{name:'稳健观望',cost:0,effect:'按自然需求出货',effects:{}}}},
    '1996-9':{id:'compatible-price-war',title:'兼容机价格战加剧',desc:'整机价格快速下探，渠道利润被压缩，预计 9 个月需求 -1。',sourceType:'scenario',world:{demand:-1,months:9},options:{
      service:{name:'拼售后与品质口碑',cost:10000,effect:'避开低价泥潭：声望 +3、团队士气 +3',effects:{rep:3,morale:3}},
      lock:{name:'压低供应链成本',cost:14000,effect:'采购成本保护 4 个月',effects:{supplyLock:4}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金观望竞争格局',effects:{}}}},
    '1996-4':{id:'legend-1st',title:'联想登顶国内 PC 市场',desc:'"万元奔腾"闪电战奏效，联想首次坐上中国 PC 市场份额头把交椅，国产阵营信心大振，预计 12 个月大盘情绪 +2。',sourceType:'official',world:{sentiment:2,months:12}},
    '1997-2':{id:'startup-standard',title:'中关村民营企业改制',desc:'一批街区企业完成股份制改造，经营信心增强，预计 12 个月大盘情绪 +2。',sourceType:'official',world:{sentiment:2,months:12}},
    '1998-3':{id:'it-market-south',title:'IT 卖场南迁扩容',desc:'大型电子卖场陆续开业，渠道容量扩大，预计 9 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:9}},
    '1998-8':{id:'flood-relief',title:'抗洪救灾募捐',desc:'企业社会责任窗口，捐赠可换取声誉，预计 3 个月大盘情绪 +1。',sourceType:'scenario',world:{sentiment:1,months:3},options:{
      donate:{name:'捐资捐物',cost:12000,effect:'声望 +3、知名度 +2',effects:{rep:3,awareness:2}},
      steady:{name:'量力而行',cost:0,effect:'保留现金',effects:{}}}},
    '1998-9':{id:'zgc-computer-festival',title:'首届中关村电脑节开幕',desc:'1998 年 9 月首届中关村电脑节在海淀开幕，展销两旺引爆全城客流，预计 3 个月需求 +2。',sourceType:'official',world:{demand:2,months:3},options:{
      exhibit:{name:'租展位参展',cost:30000,effect:'知名度 +8、声望 +2，借节展获客',effects:{rep:2,awareness:8}},
      steady:{name:'观望不打烊',cost:0,effect:'承接节庆自然客流',effects:{}}}},
    '1999-1':{id:'gov-online',title:'政府上网工程启动',desc:'1999 年政府上网工程启动，政企采购放量，预计 15 个月需求 +2。',sourceType:'official',world:{demand:2,months:15}},
    '1999-8':{id:'ecommerce-8848',title:'8848 引爆电商概念',desc:'1999 年 3 月上线、5 月正式开通的 8848 连创销售纪录，11 月被英特尔总裁誉为"中国电子商务领头羊"，预计 12 个月需求 +1、大盘情绪 +1。',sourceType:'official',world:{demand:1,sentiment:1,months:12}},
    '1998-6':{id:'jd-counter',title:'京东多媒体租下柜台',desc:'1998 年 6 月刘强东在中关村租下柜台卖刻录机，两年做到全国最大光磁代理，柜台经济最后的黄金期，预计 6 个月需求 +1。',sourceType:'official',world:{demand:1,months:6}},
    '2000-2':{id:'dotcom-craze',title:'互联网创业潮顶点',desc:'门户网站与电商概念炙手可热，预计 9 个月需求 +2、大盘情绪 +2。',sourceType:'scenario',world:{demand:2,sentiment:2,months:9}},
    '2000-10':{id:'telecom-split',title:'电信重组',desc:'运营商拆分带来基础设施投资再平衡，预计 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12}},
    '2002-6':{id:'worldcup-broadcast',title:'世界杯转播带动显示升级',desc:'球迷采购显示器与大屏设备，预计 3 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:3}},
    '2002-11':{id:'digital-tv-standard',title:'数字电视标准推进',desc:'显示与接收设备换代预期升温，预计 9 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:9}},
    '2004-3':{id:'3c-cert',title:'3C 认证全面实施',desc:'强制认证抬高中小厂商合规成本，预计 6 个月需求 -1、采购成本 +1%。',sourceType:'official',world:{demand:-1,purchase:1,months:6}},
    '2004-8':{id:'new-netcafe-rule',title:'网吧管理新规',desc:'网吧牌照收紧，终端换代需求短期受抑，预计 6 个月需求 -1。',sourceType:'official',world:{demand:-1,months:6}},
    '2004-12':{id:'cuntdown-wto',title:'入世三年过渡期收官',desc:'进口 IT 产品关税进一步下调，渠道价格竞争加剧，预计 9 个月采购成本 -1%、需求 +1。',sourceType:'official',world:{demand:1,purchase:-1,months:9}},
    '2005-6':{id:'lenovo-ibm',title:'联想完成收购 IBM PC',desc:'国产品牌全球化的信心冲击波，预计 12 个月大盘情绪 +2、需求 +1。',sourceType:'official',world:{demand:1,sentiment:2,months:12},options:{
      global:{name:'借国产品牌东风拓展大客户',cost:15000,effect:'提升行业信任度：声望 +3、知名度 +4',effects:{rep:3,awareness:4,share:1},chainFlag:'wtoExport',chainNote:'入世初期即完成国际标准认证，费用减半且声望额外 +2',chainDiscount:.5,chainEffects:{rep:2,awareness:2}},
      steady:{name:'稳健观望',cost:0,effect:'保持既有渠道与定价节奏',effects:{}}}},
    '2005-11':{id:'e-commerce-law-track',title:'电子商务支付环境改善',desc:'在线支付普及带动线上渠道，预计 12 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:12}},
    '2006-7':{id:'comp-price-collapse',title:'组装机市场见顶',desc:'品牌机与笔记本挤压兼容机生存空间，预计 12 个月需求 -2。',sourceType:'scenario',world:{demand:-2,months:12}},
    '2006-2':{id:'zgc-mall-peak',title:'电子卖场面积登顶',desc:'2006 年前后 e 世界、鼎好二期相继开业，中关村 IT 卖场面积达 32 万平方米的巅峰，"买电脑去中关村"成为全民习惯，预计 9 个月需求 +1。',sourceType:'official',world:{demand:1,months:9}},
    '2007-1':{id:'property-cycle',title:'园区租金上行周期',desc:'商业地产升温推高经营成本，预计 9 个月采购成本 +1%、需求 -1。',sourceType:'scenario',world:{demand:-1,purchase:1,months:9}},
    '2007-6':{id:'iphone-era',title:'触屏智能手机亮相',desc:'移动终端范式转移启动，PC 配件需求承压，预计 12 个月需求 -1；移动平台预期升温。',sourceType:'official',world:{demand:-1,months:12},options:{
      mobile:{name:'启动移动交互预研',cost:15000,effect:'提前卡位移动浪潮：声望 +3、知名度 +3',effects:{rep:3,awareness:3,setFlag:'mobileEarly'}},
      steady:{name:'稳健观望',cost:0,effect:'继续专注 PC 业务',effects:{}}}},
    '2008-5':{id:'olympic-tech',title:'奥运科技采购落地',desc:'奥运信息化项目集中交付，预计 6 个月需求 +2。',sourceType:'official',world:{demand:2,months:6}},
    '2010-2':{id:'3g-scale',title:'3G 用户规模化',desc:'移动互联网用户破亿，移动应用与终端配件需求上行，预计 12 个月需求 +2。',sourceType:'scenario',world:{demand:2,months:12},options:{
      scale:{name:'扩充移动应用与配套供货',cost:14000,effect:'顺势放量：知名度 +5、声望 +1',effects:{rep:1,awareness:5,share:1}},
      steady:{name:'稳健观望',cost:0,effect:'保持现有库存节奏',effects:{}}}},
    '2010-9':{id:'groupbuy-war',title:'团购大战开打',desc:'千团大战抬高线上获客成本，预计 6 个月需求 -1。',sourceType:'scenario',world:{demand:-1,months:6},options:{
      retain:{name:'深耕老客口碑避开烧钱战',cost:8000,effect:'保护利润与团队：士气 +5、士气保护 3 个月',effects:{morale:5,moraleShield:3}},
      steady:{name:'稳健观望',cost:0,effect:'保留现金，静观渠道洗牌',effects:{}}}},
    '2011-3':{id:'weibo-rise',title:'社交媒体营销兴起',desc:'社会化营销成为新渠道，预计 9 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:9},options:{
      promote:{name:'投放社媒营销',cost:15000,effect:'知名度 +5、声望 +1',effects:{rep:1,awareness:5}},
      steady:{name:'观望渠道成熟',cost:0,effect:'保留现金',effects:{}}}},
    '2011-7':{id:'group-buy-end',title:'千团大战洗牌',desc:'团购泡沫破裂，大批同质化渠道出清，预计 6 个月需求 -1、大盘情绪 -1。',sourceType:'scenario',world:{demand:-1,sentiment:-1,months:6}},
    '2011-11':{id:'pad-boom',title:'平板设备热销',desc:'平板与轻薄本分流传统 PC 需求，预计 9 个月需求 -1。',sourceType:'scenario',world:{demand:-1,months:9},options:{
      pivot:{name:'优化便携体验与跨屏服务',cost:14000,effect:'对冲传统 PC 分流：6 个月需求 +1、知名度 +4',effects:{awareness:4,mitigate:{demand:1,months:6}}},
      steady:{name:'稳健观望',cost:0,effect:'稳住既有 PC 与政企存量客户',effects:{}}}},
    '2012-4':{id:'smart-hardware-wave',title:'智能硬件创业潮',desc:'硬件孵化器与众筹平台兴起，预计 12 个月需求 +2、大盘情绪 +1。',sourceType:'scenario',world:{demand:2,sentiment:1,months:12},options:{
      crowd:{name:'推出智能硬件新品与众筹预热',cost:15000,effect:'抢占话题热度：知名度 +6、声望 +2',effects:{rep:2,awareness:6,share:1},chainFlag:'smartTerminal',chainNote:'2009 年智能终端换机期积累的研发与渠道基础见效，费用减半且声望额外 +2',chainDiscount:.5,chainEffects:{rep:2,awareness:3}},
      steady:{name:'稳健观望',cost:0,effect:'观察供应链成熟度再跟进',effects:{}}}},
    '2014-3':{id:'o2o-craze',title:'O2O 创业泡沫',desc:'线上线下融合概念过热后资本收紧，预计 9 个月需求 -1、大盘情绪 -1。',sourceType:'scenario',world:{demand:-1,sentiment:-1,months:9},options:{
      discipline:{name:'严控补贴留足过冬现金',cost:0,effect:'拒绝盲目烧钱：士气保护 3 个月',effects:{moraleShield:3}},
      service:{name:'精耕服务体验稳住复购',cost:10000,effect:'口碑突围：声望 +2、士气 +4',effects:{rep:2,morale:4}},
      steady:{name:'稳健观望',cost:0,effect:'维持既有业务节奏',effects:{}}}},
    '2014-9':{id:'alibaba-ipo',title:'科技公司境外上市潮',desc:'标杆企业上市提振行业信心，预计 9 个月大盘情绪 +2。',sourceType:'official',world:{sentiment:2,months:9},options:{
      roadshow:{name:'对接资本市场与行业论坛',cost:15000,effect:'扩大行业影响力：声望 +3、知名度 +5',effects:{rep:3,awareness:5},chainFlag:'wtoExport',chainNote:'长期海外规范经营赢得资本青睐，费用减半且声望额外 +2',chainDiscount:.5,chainEffects:{rep:2,awareness:3}},
      steady:{name:'稳健观望',cost:0,effect:'专注主业现金流',effects:{}}}},
    '2016-3':{id:'alphago-moment',title:'深度学习进入大众视野',desc:'人机大战带动 AI 概念关注，预计 12 个月大盘情绪 +2、需求 +1。',sourceType:'official',world:{demand:1,sentiment:2,months:12},options:{
      study:{name:'设立机器学习专项研讨组',cost:12000,effect:'储备前沿认知：声望 +2、士气 +5',effects:{rep:2,morale:5}},
      steady:{name:'稳健观望',cost:0,effect:'关注实用化落地节奏',effects:{}}}},
    '2016-8':{id:'live-commerce',title:'直播与内容电商兴起',desc:'新渠道分流传统零售，预计 9 个月需求 -1。',sourceType:'scenario',world:{demand:-1,months:9}},
    '2017-5':{id:'cyber-law',title:'网络安全法实施',desc:'合规需求转化为安全产品采购，预计 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12},options:{
      comply:{name:'率先通过安全合规体系认证',cost:14000,effect:'树立政企合规口碑：声望 +3、知名度 +3',effects:{rep:3,awareness:3,setFlag:'dataComply'}},
      steady:{name:'稳健观望',cost:0,effect:'按基础合规要求推进',effects:{}}}},
    '2017-12':{id:'ai-plan',title:'新一代人工智能规划发布',desc:'国家级 AI 战略带动产业链预期，预计 18 个月需求 +2、大盘情绪 +2。',sourceType:'official',world:{demand:2,sentiment:2,months:18},options:{
      aiPrep:{name:'提前布局智能研发',cost:16000,effect:'沉淀算法与数据能力：声望 +3、知名度 +4',effects:{rep:3,awareness:4,setFlag:'aiEarly'}},
      steady:{name:'稳健观望',cost:0,effect:'等待商业化路径明朗',effects:{}}}},
    '2019-3':{id:'rhinoceros-ic',title:'存储芯片行情反转',desc:'上游存储供需波动传导至整机成本，预计 9 个月采购成本 +2%。',sourceType:'scenario',world:{purchase:2,months:9},options:{
      stock:{name:'提前锁价囤料',cost:22000,effect:'采购成本保护 6 个月',effects:{supplyLock:6}},
      steady:{name:'随行就市',cost:0,effect:'接受成本波动',effects:{}}}},
    '2019-10':{id:'blockchain-pivot',title:'区块链概念退潮',desc:'概念炒作降温，相关预算缩减，预计 6 个月需求 -1、大盘情绪 -1。',sourceType:'scenario',world:{demand:-1,sentiment:-1,months:6}},
    '2021-3':{id:'carbon-goal',title:'双碳目标细化落地',desc:'绿色数据中心与能效改造需求释放，预计 12 个月需求 +1。',sourceType:'official',world:{demand:1,months:12}},
    '2021-9':{id:'anti-monopoly',title:'平台经济反垄断',desc:'巨头生态调整带来中小服务商机会，预计 9 个月需求 +1。',sourceType:'official',world:{demand:1,months:9}},
    '2021-5':{id:'chip-famine',title:'全球缺芯潮冲击整机',desc:'2021 年车规与消费芯片全面短缺，备货周期从 26 周拉到 70 周，整机与配件成本上行，预计 12 个月采购成本 +2%、需求 -1。',sourceType:'official',world:{demand:-1,purchase:2,months:12},options:{
      stock:{name:'提前锁价囤料',cost:22000,effect:'采购成本保护 6 个月',effects:{supplyLock:6},chainFlag:'localSupply',chainNote:'2018 年国产替代供应链发力，锁价费用减半且延至 9 个月',chainDiscount:.5,chainEffects:{supplyLock:9}},
      steady:{name:'随行就市',cost:0,effect:'接受成本波动',effects:{}}}},
    '2022-1':{id:'east-data',title:'东数西算工程启动',desc:'算力基础设施投资加码，预计 18 个月需求 +2。',sourceType:'official',world:{demand:2,months:18},options:{
      compute:{name:'布局算力中心与政企集成方案',cost:18000,effect:'切入算力大单窗口：声望 +3、知名度 +5',effects:{rep:3,awareness:5,share:1}},
      steady:{name:'稳健观望',cost:0,effect:'服务好既有区域客户',effects:{}}}},
    '2022-6':{id:'consumption-coupon',title:'消费刺激政策密集出台',desc:'数码家电补贴带动终端换新，预计 6 个月需求 +1。',sourceType:'scenario',world:{demand:1,months:6}},
    '2024-1':{id:'data-elem',title:'数据要素市场化推进',desc:'数据资产入表试点扩大，企业数字化预算追加，预计 12 个月需求 +2。',sourceType:'official',world:{demand:2,months:12},options:{
      dataAsset:{name:'推出数据治理与合规入表方案',cost:16000,effect:'承接企业数字化预算：声望 +3、知名度 +5',effects:{rep:3,awareness:5,share:1},chainFlag:'dataComply',chainNote:'2017 年起持续构建安全合规体系，费用减半且声望额外 +2',chainDiscount:.5,chainEffects:{rep:2,share:1}},
      steady:{name:'稳健观望',cost:0,effect:'等待细则进一步落地',effects:{}}}},
    '2024-6':{id:'ai-devices',title:'AI 终端集中上市',desc:'AI PC 与 AI 手机密集发布，换机预期升温，预计 12 个月需求 +2、大盘情绪 +1。',sourceType:'scenario',world:{demand:2,sentiment:1,months:12},options:{
      edgeAi:{name:'推出端侧智能体验与换机促销',cost:18000,effect:'把握智能换机潮：知名度 +6、声望 +2',effects:{rep:2,awareness:6,share:1},chainFlag:'smartTerminal',chainNote:'从智能终端浪潮沉淀至今的交互与渠道优势显现，费用减半且知名度额外 +3',chainDiscount:.5,chainEffects:{awareness:3,share:1}},
      steady:{name:'稳健观望',cost:0,effect:'保持既有产品线稳健出货',effects:{}}}},
    '2026-3':{id:'agent-economy',title:'智能体应用规模化',desc:'AI 智能体进入企业日常流程，软件与集成需求共振，预计 12 个月需求 +2、大盘情绪 +1。',sourceType:'scenario',world:{demand:2,sentiment:1,months:12}}
  };
  var origins={
    returnee:{name:'归国投资者',route:'现金型',cash:1000000,rep:10,debt:0,overseasBonus:1.15,summary:'资金最自由，具备国际视野与海外人脉。',effect:'无负债 · 海外合作收益 +15%'},
    trader:{name:'广东投机者',route:'渠道型',cash:960000,rep:15,debt:0,agencyDiscount:.8,summary:'现金略少，但熟悉本地代理产品行情，签约有渠道优势。',effect:'代理签约费 8 折 · 现金 96 万 · 声望 15'},
    scholar:{name:'清华高材生',route:'技术型',cash:900000,rep:25,debt:0,candidateBoost:8,researchDiscount:.9,summary:'现金有限，但技术声望和研发人才吸引力领先。',effect:'首批研发候选人能力 +8 · 自研立项费 9 折'},
    resigned:{name:'愤然辞职者',route:'人脉型',cash:1000000,rep:30,debt:80000,keyAccountBonus:6,summary:'行业人脉充足，但需承担银行还款。',effect:'声望 30 · 大客户谈判信任 +6 · 负债 ¥80,000'},
    veteran:{name:'常败将军',route:'杠杆型',cash:1100000,rep:30,debt:150000,rate:.15,crisisMoraleShield:true,summary:'可用现金最多，历经沉浮，抗危机韧性极强。',effect:'高息负债 ¥150,000（15%）· 危机期士气损减半'}
  };
  function origin(id){return origins[id]||origins.returnee}
  function applyOrigin(state,id){var selected=origin(id),key=origins[id]?id:'returnee';ensure(state);state.rep=selected.rep;state.cash=selected.cash-selected.debt;state.progression.origin={id:key,name:selected.name,route:selected.route,effect:selected.effect,agencyDiscount:selected.agencyDiscount||null,overseasBonus:selected.overseasBonus||null,researchDiscount:selected.researchDiscount||null,keyAccountBonus:selected.keyAccountBonus||0,crisisMoraleShield:!!selected.crisisMoraleShield};if(selected.candidateBoost&&state.talent&&Array.isArray(state.talent.candidates))state.talent.candidates.forEach(function(c){if(c.dept==='研发部')c.ability=Math.min(96,c.ability+selected.candidateBoost)});if(selected.debt&&window.CompanyGame){window.CompanyGame.borrow(state,selected.debt,24);if(selected.rate&&state.companyFinance.loan){var loan=state.companyFinance.loan;loan.rate=selected.rate;loan.nextPayment=loan.payment=loan.principalPart+Math.ceil(loan.remaining*loan.rate/12)}}state.cashbook={opening:state.cash,balance:state.cash,pending:[]};if(state.report)state.report.lastCash=state.cash;return state}
  function climate(year){var era=climates.reduce(function(current,item){return year>=item.from?item:current},climates[0]),price=prices[year]||{value:0,metric:'经营情景值',period:year+'年',status:'scenario'};return {name:era.name,demand:era.demand,cpi:price.value,metric:price.metric||'全国居民消费价格',period:price.period||year+'年全年',status:price.status||'official'}}
  function priceIndex(year){var target=Math.max(1984,Math.min(2026,Number(year)||1984)),factor=1;for(var y=1985;y<=target;y++)factor*=1+(prices[y]?prices[y].value:0)/100;return Math.round(factor*1000)/1000}
  function triggerEvent(state){var p=state.progression,e=p.economy,event=events[state.year+'-'+state.month];if(!e.pending&&e.pendingQueue.length)e.pending=e.pendingQueue.shift();if(!event||e.seen.indexOf(event.id)>=0)return null;var decision=Object.assign({year:state.year,month:state.month},event);if(e.pending)e.pendingQueue.push(decision);else e.pending=decision;e.seen.push(event.id);if(event.world){var w=event.world;e.worldEffects.push({id:event.id,title:event.title,demand:w.demand||0,sentiment:w.sentiment||0,purchase:w.purchase||0,monthsLeft:w.months||12})}return decision}
  function ensure(state,skipEvent){if(!state.progression)state.progression={distressMonths:0,ended:false,sandbox:false,result:null,milestones:[]};var p=state.progression;if(!Array.isArray(p.milestones))p.milestones=[];if(!Number.isFinite(p.distressMonths))p.distressMonths=0;if(!p.economy)p.economy={pending:null,pendingQueue:[],seen:[],history:[],strategyMonth:'',supplyLockMonths:0,moraleShieldMonths:0,worldEffects:[]};var e=p.economy,c=climate(state.year);if(!Array.isArray(e.pendingQueue))e.pendingQueue=[];if(!Array.isArray(e.seen))e.seen=[];if(!Array.isArray(e.history))e.history=[];if(!Array.isArray(e.worldEffects))e.worldEffects=[];e.worldEffects=e.worldEffects.filter(function(w){return w&&typeof w==='object'&&Number.isFinite(w.monthsLeft)});if(!Number.isFinite(e.supplyLockMonths))e.supplyLockMonths=0;if(!Number.isFinite(e.moraleShieldMonths))e.moraleShieldMonths=0;e.climate=c.name;e.cpi=c.cpi;e.cpiMetric=c.metric;e.cpiPeriod=c.period;e.cpiStatus=c.status;e.demand=c.demand;e.purchaseImpact=e.supplyLockMonths?0:c.cpi;if(!skipEvent)triggerEvent(state);return state}
  // 通用三项为默认应对；危机事件可在 events 表内定制 options。选项效果统一走 effects 词汇表：
  // supplyLock / moraleShield / rep / awareness / share（未销售不生效并明示）/ morale / mitigate。
  var defaultOptionDefs={
    stock:{name:'提前锁定供应',cost:18000,effect:'采购成本保护 3 个月',effects:{supplyLock:3}},
    steady:{name:'稳健观望',cost:0,effect:'保留现金，维持当前经营',effects:{}},
    promote:{name:'加大推广',cost:12000,effect:'声望 +2、知名度 +4',effects:{rep:2,awareness:4,share:1}}
  };
  function eventOptions(state){var e=state.progression&&state.progression.economy,pending=e&&e.pending,event=pending&&events[pending.year+'-'+pending.month],defs=event&&event.options||defaultOptionDefs,sold=!!(state&&state.market&&state.market.totalRevenue>0),flags=(state&&state.progression&&state.progression.flags)||{},eraScale=Math.max(1,Math.min(3,Math.sqrt(priceIndex(state&&state.year||1984)))),out={};Object.keys(defs).forEach(function(id){var def=defs[id],chainHit=!!(def.chainFlag&&flags[def.chainFlag]),fx=Object.assign({},def.effects||{}),effect=def.effect,baseCost=def.cost?Math.round(def.cost*eraScale/100)*100:0;if(chainHit){if(def.chainDiscount)baseCost=Math.round(baseCost*def.chainDiscount/100)*100;if(def.chainEffects)Object.keys(def.chainEffects).forEach(function(k){if(k==='supplyLock'||k==='moraleShield')fx[k]=Math.max(fx[k]||0,def.chainEffects[k]);else fx[k]=(fx[k]||0)+def.chainEffects[k]});if(def.chainNote)effect+=' · 【历史回响】'+def.chainNote}if(fx.share)effect+=sold?'、份额 +'+fx.share:'（未销售时无份额奖励）';out[id]={name:def.name,cost:baseCost,effect:effect,effects:fx,chainHit:chainHit}});return out}
  function resolveEvent(state,choice){ensure(state);var e=state.progression.economy,event=e.pending,option=eventOptions(state)[choice];if(!event||!option)return {ok:false,message:'当前没有可处理的历史事件'};if(state.cash<option.cost)return {ok:false,message:'现金不足，无法执行该策略'};Cash.change(state, -((option.cost)), "历史事件");var fx=option.effects||{};if(fx.supplyLock)e.supplyLockMonths=Math.max(e.supplyLockMonths,fx.supplyLock);if(fx.moraleShield)e.moraleShieldMonths=Math.max(e.moraleShieldMonths,fx.moraleShield);if(fx.rep)state.rep=Math.min(100,(state.rep||0)+fx.rep);if(fx.awareness&&state.market)state.market.awareness=Math.min(100,(state.market.awareness||0)+fx.awareness);if(fx.share&&state.market&&state.market.totalRevenue>0){state.market.share=Math.min(60,(state.market.share||0)+fx.share);if(window.MarketGame&&window.MarketGame.normalizeShares)window.MarketGame.normalizeShares(state.market)}if(fx.morale)(state.talent&&state.talent.employees||[]).forEach(function(x){x.morale=Math.min(100,x.morale+fx.morale)});if(fx.mitigate)e.worldEffects.push({id:event.id+'-mitigate',title:event.title+'（应对）',demand:fx.mitigate.demand||0,sentiment:fx.mitigate.sentiment||0,purchase:fx.mitigate.purchase||0,monthsLeft:fx.mitigate.months||6});if(fx.setFlag){if(!state.progression.flags)state.progression.flags={};state.progression.flags[fx.setFlag]=true}e.history.unshift({date:state.year+'年'+state.month+'月',kind:event.sourceType==='official'?'历史节点':'产业情景',title:event.title,choice:option.name,effect:option.effect});if(event.sourceType==='official'&&state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:state.year+'年'+state.month+'月',type:'时代',text:event.title+'：'+option.name});
// 成就哨兵：chronicle 会被 report.js trimLongRunHistory 裁到 120 条，长局里 1998 年参展记录必然被裁，
// festival-exhibit 成就会从已完成倒退（违反 system.js「限定成就不倒退」原则）。改读稳定 flags。
if(event.id==='zgc-computer-festival'&&choice==='exhibit'){if(!state.progression.flags)state.progression.flags={};state.progression.flags.festivalExhibit=true}e.pending=null;ensure(state);return {ok:true,message:event.title+'：已选择'+option.name}}
  function inventoryValue(state){if(window.CompanyGame)return CompanyGame.assets(state).inventory;var value=0,o=state.operations||{},m=state.market||{};/* #8.2.2 物料库存不再估值（采购界面已下线）*/(m.agencies||[]).forEach(function(a){value+=a.inventory*a.cost});(o.products||[]).forEach(function(p){value+=p.inventory*(window.OperationsGame&&OperationsGame.types[p.type]?OperationsGame.baseUnitCost(state,p):p.price*.4)});return Math.round(value)}
  function fixedCost(state){var payroll=window.TalentGame?TalentGame.payroll(state):0,store=state.market&&state.market.store,rent=0;if(store&&window.MarketGame&&window.MarketGame.storeRent)rent=store.strategy==='pause'||store.rentCreditMonths>0||(window.MarketGame.storeStockOnHand?window.MarketGame.storeStockOnHand(state)<=0:false)?0:window.MarketGame.storeRent(store.level, state.year);return payroll+rent}
  function macroOptions(state){
    ensure(state);var inv=inventoryValue(state),fixed=fixedCost(state),payroll=window.TalentGame?TalentGame.payroll(state):0,rows=[];
    function add(record,base){
      var before=record.price,valid=Number.isFinite(before)&&before>0&&Number.isFinite(base)&&base>0,cap=Math.round(base*1.2),
        after=valid?Math.max(before,Math.min(cap,Math.round(before*1.1))):before;
      rows.push({record:record,before:before,after:after,reason:!valid?'价格数据异常，保持原价':after>before?'上调 '+Math.round((after/before-1)*1000)/10+'%':before>=cap?'已达策略上限，保持原价':'取整后无变化'});
    }
    (((state.market||{}).agencies)||[]).filter(function(a){return (window.MarketGame&&MarketGame.agencyStatus?MarketGame.agencyStatus(state,a):a.status)!=='retired'}).forEach(function(a){add(a,window.MarketGame&&MarketGame.offers&&MarketGame.offers[a.id]?MarketGame.offers[a.id].price:a.price)});
    (((state.operations||{}).products)||[]).filter(function(p){return p.status==='active'}).forEach(function(p){var band=window.OperationsGame&&OperationsGame.priceBand?OperationsGame.priceBand(state,p.type):null;add(p,band?band.scaled:(window.OperationsGame&&OperationsGame.types[p.type]?OperationsGame.types[p.type].basePrice:p.price))});
    var changed=rows.filter(function(row){return row.after>row.before}).length,rule='按现价×110%四舍五入，最高到基础价120%；已达或超过上限的售价保留。不调整退市产品，不修改已签订单。';
    return {pricing:{name:'统一调价',cost:0,rows:rows,changed:changed,available:changed>0,rule:rule,effect:changed?'本次 '+changed+' 款产品上调，'+(rows.length-changed)+' 款保持原价':'当前没有可上调的在售商品，不占用本月策略'},lock:{name:'供应锁价',cost:Math.max(1000,Math.ceil(Math.max(inv,fixed)*.03/100)*100),effect:'3 个月免除 CPI 采购上浮'},allowance:{name:'生活补贴',cost:Math.max(500,Math.ceil(payroll*.08/100)*100),effect:'团队士气 +6，3 个月免除通胀士气损失'}}
  }
  function applyMacro(state,choice){ensure(state);var e=state.progression.economy,option=macroOptions(state)[choice],key=state.year+'-'+state.month;if(!option)return {ok:false,message:'宏观策略不存在'};
  // B1（2026-09-29）：「每月 1 项」改为全局唯一额度——经营台策略与宏观策略共享同一个月度名额，
  // 否则同月可以两页各调一次价。旧存档的 strategyMonth 仍作为已用标记生效。
  // 名额以 lastFocusPeriod 为准；monthlyFocus 是跨月仍在结算的进行中标记，不占新月名额。
  var focusUsed=(state.operations&&state.operations.lastFocusPeriod)===key;
  if(e.strategyMonth===key||focusUsed)return {ok:false,message:'本月策略已经执行（经营台策略与宏观策略共享每月 1 次名额）'};if(state.cash<option.cost)return {ok:false,message:'现金不足，无法执行该策略'};if(choice==='pricing'){if(!option.available)return {ok:false,message:option.effect};option.rows.forEach(function(row){if(row.after>row.before)row.record.price=row.after})}Cash.change(state, -((option.cost)), "宏观策略");if(choice==='lock')e.supplyLockMonths=Math.max(e.supplyLockMonths||0,3);if(choice==='allowance'){e.moraleShieldMonths=3;(state.talent&&state.talent.employees||[]).forEach(function(x){x.morale=Math.min(100,x.morale+6)})}e.strategyMonth=key;e.history.unshift({date:state.year+'年'+state.month+'月',kind:'宏观策略',title:option.name,choice:option.name,effect:option.effect});ensure(state);return {ok:true,message:option.name+'已执行：'+option.effect}}
  function settleEconomy(state){var before=state.progression&&state.progression.economy&&state.progression.economy.pending&&state.progression.economy.pending.id;ensure(state,true);var e=state.progression.economy,notices=[];if(e.supplyLockMonths>0)e.supplyLockMonths--;if(e.moraleShieldMonths>0)e.moraleShieldMonths--;e.worldEffects.forEach(function(x){x.monthsLeft--});e.worldEffects=e.worldEffects.filter(function(x){return x.monthsLeft>0});ensure(state);if(e.pending&&e.pending.id!==before)notices.push(e.pending.title+'已发生，等待经营决策');
    // P0-4 月度时代简报：即使无事件，玩家每月也应感到时代在走（气候期/CPI/需求）。
    var c=climate(state.year),active=e.worldEffects.filter(function(x){return x.monthsLeft>0}),demandShift=Math.round(e.demand+active.reduce(function(n,x){return n+(x.demand||0)},0));
    var act=eraAct(state.year);
    if(state.month===1&&act.from===state.year&&act.act>1){
      if(!Array.isArray(state.progression.seenActs))state.progression.seenActs=[];
      if(state.progression.seenActs.indexOf(act.act)<0){
        state.progression.seenActs.push(act.act);
        notices.push('【时代换幕】进入'+act.name+'（'+act.from+'—'+act.to+'）：'+act.summary);
        if(state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:state.year+'年1月',type:'时代',text:'迈入'+act.name+'：'+act.summary});
      }
    }
    notices.push('时代简报 · '+state.year+' 年 '+state.month+' 月 · '+act.name+' · '+c.name+' · CPI '+(c.cpi>=0?'+':'')+c.cpi+'% · 需求 '+(demandShift>=0?'+':'')+demandShift+(active.length?'（含 '+active.length+' 项事件影响）':''));
    return notices}
  // 采购乘数 = CPI 通胀（供应锁价可豁免）+ 世界效果带来的结构性采购压力（不可豁免，如关税）。
  function purchaseMultiplier(state){var economy=state.progression&&state.progression.economy,pressure=economy&&Array.isArray(economy.worldEffects)?economy.worldEffects.reduce(function(n,x){return n+(x.purchase||0)},0):0;return 1+(economy&&economy.supplyLockMonths>0?0:climate(state.year).cpi)/100+pressure/100}
  // 需求效应 = 时代气候 ± 在效的世界效果，总钳制 -6..+8（参照气候期最大幅度 ±4 留出叠加空间）。
  function demandEffect(state){ensure(state);var e=state.progression.economy,extra=e.worldEffects.reduce(function(n,x){return n+(x.demand||0)},0);return Math.max(-6,Math.min(8,e.demand+extra))}
  // 大盘情绪：在效世界效果的 sentiment 合计，接入证券月收益率（company.js）。无为 0。
  function marketSentiment(state){var e=state.progression&&state.progression.economy;if(!e||!Array.isArray(e.worldEffects))return 0;return e.worldEffects.reduce(function(n,x){return n+(x.sentiment||0)},0)}
  function moralePenalty(state){ensure(state);var e=state.progression.economy;if(e.moraleShieldMonths)return 0;var base=e.cpi>=5?2:e.cpi>=3?1:0;if(base&&state.progression.origin&&state.progression.origin.crisisMoraleShield&&demandEffect(state)<0)return Math.floor(base/2);return base}
  function addMilestone(state,id,title){var p=ensure(state).progression;if(!p.milestones.some(function(x){return x.id===id}))p.milestones.unshift({id:id,title:title,date:state.year+'年'+state.month+'月'})}
  function updateMilestones(state){
    addMilestone(state,'founded','公司正式成立');
    if(state.history.some(function(x){return x.ok}))addMilestone(state,'project','完成首次商业项目交付');
    if(state.estate.lots.some(function(x){return x.owner==='player'&&x.floors}))addMilestone(state,'building','建成首栋自有楼宇');
    if(state.operations.products.length)addMilestone(state,'product','首款自研产品上市');
    if(state.market.totalRevenue>=1000000)addMilestone(state,'revenue','累计销售收入突破百万元');
    if((window.ReportGame&&ReportGame.careerAwards?ReportGame.careerAwards(state):state.report.annual.some(function(x){return x.playerAwards>0})))addMilestone(state,'award','首次获得年度行业荣誉');
    if(state.companyFinance&&state.companyFinance.publicCompany)addMilestone(state,'listed','完成公司上市');
  }
  function totalAssets(state){if(window.ReportGame&&ReportGame.companyRanking)return ReportGame.companyRanking(state).find(function(x){return x.identity==='玩家'}).asset;var property=state.estate.lots.filter(function(x){return x.owner==='player'}).reduce(function(n,x){return n+(x.floors?x.floors*360000:120000)},0),inventory=state.operations.products.reduce(function(n,x){return n+x.inventory*x.price*.6},0)+state.market.agencies.reduce(function(n,x){return n+x.inventory*x.cost},0),stocks=state.companyFinance.stocks.reduce(function(n,x){return n+x.holding*x.price},0);return Math.max(0,Math.round(state.cash+property+inventory+stocks))}
  // 终局评分预览（评审 P0-2，2026-09-22）：公式是同一套，这里只是把它"现在几分、差哪一档"暴露给玩家。
  // 背景：长局实测显示"活到 2027"的最优打法是零份额、零产品、零荣誉的纯外包，
  // 而这种打法在本公式下上限只有 50 分，永远拿不到任何称号——玩家若不知道，
  // 会在第 400 个月才发现自己一直在为错误的终局目标优化。
  var scoreTiers=[{rank:'时代领军者',min:85},{rank:'科技强企',min:70},{rank:'行业新锐',min:55},{rank:'创业幸存者',min:0}];
  function scoreParts(state){var awards=(window.ReportGame&&ReportGame.careerAwards?ReportGame.careerAwards(state):((state.report||{}).annual||[]).reduce(function(n,x){return n+(x.playerAwards||0)},0)),products=((state.operations||{}).products||[]).length;
    return [{name:'声望',value:Math.round((state.rep||0)*.3),max:30},{name:'能力',value:Math.round((state.ability||0)*.2),max:20},
      {name:'市场份额',value:Math.round(((state.market||{}).share||0)*.8),max:48},{name:'自研产品',value:Math.min(16,products*4),max:16},{name:'年度荣誉',value:Math.min(14,awards*3),max:14}]}
  function scorePreview(state){var parts=scoreParts(state),score=Math.max(0,Math.min(100,parts.reduce(function(n,x){return n+x.value},0))),tier=scoreTiers.find(function(t){return score>=t.min}),next=scoreTiers.filter(function(t){return t.min>score}).pop();
    return {score:score,rank:tier?tier.rank:'创业幸存者',nextRank:next?next.rank:null,gap:next?next.min-score:0,parts:parts}}
  function companyArchetype(state){
    var prods=((state&&state.operations&&state.operations.products)||[]),listed=!!(state&&state.companyFinance&&state.companyFinance.publicCompany),share=(state&&state.market&&state.market.share)||0,lots=((state&&state.estate&&state.estate.lots)||[]).filter(function(l){return l&&l.owner==='player'&&l.floors>0}),completed=((state&&state.history)||[]).filter(function(x){return x&&x.ok}).length,assets=totalAssets(state),
    // P2（2026-11-30 修复审查）：地产占比原用名义值 Σ层数×360000，而 assets 随年代指数增长——
    // 同样 3 块地各 4 层，名义占比从 1984 的 1.62 滑到 2026 的 0.29（<0.35 阈值），流派从 estate 变 pioneer。
    // 改用 CompanyGame.assets 的真实地产估值（与净资产同口径）；公司层未加载时回退名义值。
    propVal=(window.CompanyGame&&window.CompanyGame.assets?window.CompanyGame.assets(state).total:lots.reduce(function(a,l){return a+l.floors*360000},0));
    if(prods.length>=3&&listed&&share>=40)return {id:'empire',title:'全生态科技帝国',desc:'自研矩阵、资本市场与行业份额三线登顶，定义了一个时代。'};
    if(lots.length>=2&&assets>0&&propVal/assets>=.35)return {id:'estate',title:'中关村地产大亨',desc:'深耕园区土地与楼宇经营，以实业资产穿越数轮周期。'};
    if(prods.length){
      var counts={hw:0,sw:0,gm:0};
      prods.forEach(function(p){var t=String(p.type||'');if(t.indexOf('hardware')===0)counts.hw+=(p.sold||1);else if(t.indexOf('game')===0)counts.gm+=(p.sold||1);else counts.sw+=(p.sold||1)});
      if(counts.hw>=counts.sw&&counts.hw>=counts.gm&&counts.hw>0)return {id:'hardware',title:'中关村硬件教父',desc:'以自研整机与硬件体系立身，在电子一条街打出硬核招牌。'};
      if(counts.gm>=counts.sw&&counts.gm>0)return {id:'game',title:'第九艺术梦工厂',desc:'用一代代互动娱乐作品沉淀玩家口碑，打造出独树一帜的内容品牌。'};
      return {id:'software',title:'国民软件常青树',desc:'专注软件产品打磨与版本演进，成为政企与个人桌面的常青力量。'};
    }
    if(listed)return {id:'capital',title:'资本运作猎手',desc:'善用融资、证券与资本杠杆，在浪潮起落间实现资产跃升。'};
    if(completed>=15||((state&&state.market&&state.market.totalRevenue)||0)>=500000)return {id:'channel',title:'渠道与项目常青树',desc:'凭稳健代理网络与高质量项目交付，在风云变幻中稳步壮大。'};
    return {id:'pioneer',title:'中关村创业拓荒者',desc:'从 1984 年电子一条街出发，亲历中国科技产业的波澜壮阔。'};
  }
  function companyBiography(state,arch){
    var a=arch||companyArchetype(state),orig=(state&&state.progression&&state.progression.origin&&state.progression.origin.name)||'创业者',flags=(state&&state.progression&&state.progression.flags)||{},prods=((state&&state.operations&&state.operations.products)||[]).slice().sort(function(x,y){return (y.score||0)-(x.score||0)}),topProd=prods[0],beats=[];
    if(flags.sarsOnline)beats.push('非典期间果断转向线上');
    if(flags.mobileEarly)beats.push('提前卡位移动交互浪潮');
    if(flags.localSupply)beats.push('在贸易风波中筑牢国产供应链');
    if(flags.aiEarly)beats.push('早早布局智能研发');
    if(flags.festivalExhibit)beats.push('亮相首届中关村电脑节');
    return (state.company||'本公司')+'以「'+orig+'」之姿起步，历经 '+(state.months||0)+' 个月经营，赢得「'+a.title+'」之誉。'+(topProd?'代表作《'+topProd.name+'》（评审 '+topProd.score+' 分）令人铭记；':'')+(beats.length?'关键节点上曾'+beats.slice(0,2).join('、')+'。':a.desc);
  }
  function buildResult(state,outcome,reason){var p=ensure(state).progression,awards=(window.ReportGame&&ReportGame.careerAwards?ReportGame.careerAwards(state):state.report.annual.reduce(function(n,x){return n+x.playerAwards},0)),assets=totalAssets(state),preview=scorePreview(state),score=preview.score,rank=preview.rank,arch=companyArchetype(state),bio=companyBiography(state,arch);return {outcome:outcome,reason:reason,year:state.year,month:state.month,months:state.months,score:score,rank:rank,archetype:arch,biography:bio,industryRank:Math.max(1,8-Math.floor(score/14)),cash:Math.round(state.cash),assets:assets,rep:state.rep,ability:state.ability,staff:state.staff,share:Math.round(state.market.share),products:state.operations.products.length,awards:awards,milestones:p.milestones.slice()}}
  function finish(state,outcome,reason){var p=ensure(state).progression;p.ended=true;p.result=buildResult(state,outcome,reason);return p.result}
  // #23 胜利条件过松 → 2026 不是终点：跨过 2026 不再终局胜利，改为一次性里程碑标记（result.outcome='win' + 通知），
  // 游戏继续跑（唯一真实终局只剩"连续3月违约破产"）。既化解"带亏也算赢"的虚胖，又与 continueSandbox 精神一致。
  function evaluate(state,notices){var p=ensure(state).progression;if(p.sandbox||p.ended)return null;updateMilestones(state);var crisis=(notices||[]).some(function(x){return /薪资支付失败|贷款还款失败/.test(x)});p.distressMonths=crisis?p.distressMonths+1:0;if(p.distressMonths>=3)return finish(state,'loss','连续三个月无法履行工资或债务，公司现金流断裂');if(!p.reached2027&&state.year>2026){p.reached2027=true;p.result=buildResult(state,'win','跨越 1984—2026 科技创业时代，经营在新的时代继续');if(notices&&notices.push){var pv=scorePreview(state),tip=pv.nextRank?('距离「'+pv.nextRank+'」还差 '+pv.gap+' 分：'+pv.parts.filter(function(x){return x.value<x.max}).map(function(x){return x.name+' 最多还能 +'+(x.max-x.value)}).slice(0,3).join('、')):'你已站在最高一档。';notices.push('跨越 2026：你的公司进入新的科技时代，经营继续，没有终点。当前终局评分 '+pv.score+' 分（'+pv.rank+'）· '+tip)}}return null}
  // 主动收官（2026-09-25）：2027 之后没有终点，玩家需要一个"我玩到这儿了"的仪式。
  // 与破产终局的区别只是 reason/outcome，评分公式完全同一套，避免两套终局口径。
  function retire(state){var p=ensure(state).progression;if(p.ended)return null;return finish(state,'retire','创业者选择在这一刻收官，公司继续由时间书写')}
  function continueSandbox(state){var p=ensure(state).progression;if(!p.result||(p.result.outcome!=='win'&&p.result.outcome!=='retire'))return false;p.ended=false;p.sandbox=true;return true}
  // 世界影响的展示口径（2026-09-26 重设计）：三个维度（需求/情绪/采购成本）只列
  // 非零项，全零不出现。此前硬编码只显示需求维度，"散件市场火爆（需求0）"这种
  // 自相矛盾的文案就是这么来的——事件明明动的是采购成本 +2%，需求维度本来就是 0。
  function worldEffectSummary(w){
    var parts=[];
    if(w.demand)parts.push('市场需求'+(w.demand>0?'+':'')+w.demand);
    if(w.sentiment)parts.push('行业情绪'+(w.sentiment>0?'+':'')+w.sentiment);
    if(w.purchase)parts.push('采购成本+'+w.purchase+'%');
    return parts.length?parts.join(' · '):'影响已基本消退';
  }
  window.ProgressionGame={
  // 公告板（2026-09-26）：当月游戏动态总看板——纯读聚合，事件/产品/代理/园区/市场一屏尽览。
  bulletin(state){
    var p=(state&&state.progression)||{},m=(state&&state.market)||{},o=(state&&state.operations)||{},e=(state&&state.estate)||{};
    var period=state.year+'-'+state.month,items=[];
    // 1. 世界事件（当月触发 + 生效中的持续影响）
    var ev=events[period];
    if(ev&&p.economy&&p.economy.seen.indexOf(ev.id)>=0)items.push({cat:'世界事件',tone:ev.world?'impact':'info',text:ev.title+(ev.world?'（'+worldEffectSummary(ev.world)+' · '+ev.world.months+'个月）':'')});
    (p.economy&&p.economy.worldEffects||[]).filter(function(w){return w&&w.monthsLeft>0}).forEach(function(w){
      if(!ev||w.title!==ev.title)items.push({cat:'持续影响',tone:'impact',text:(w.title||'未命名影响')+' 剩余 '+w.monthsLeft+' 个月（'+worldEffectSummary(w)+'）'});
    });
    // 2. 时代淘汰预警与到期（题材寿命）
    if(window.OperationsGame&&window.OperationsGame.availableThemes){
      ['software','hardware-pc','game-pc'].forEach(function(track){
        (OperationsGame.availableThemes(state,track)||[]).forEach(function(th){
          if(th.unlocked&&th.lifespanNote)items.push({cat:'市场风向',tone:'warn',text:th.name+'：'+th.lifespanNote});
        });
      });
    }
    // 3. 到期产品与合同（当月内到期）
    (o.products||[]).filter(function(pr){return pr.status==='active'&&pr.releasedYear&&state.year-pr.releasedYear>=18}).slice(0,3).forEach(function(pr){
      items.push({cat:'产品动态',tone:'info',text:'《'+pr.name+'》已上市 '+(state.year-pr.releasedYear)+' 年——考虑版本维护或迭代'});
    });
    (m.agencies||[]).filter(function(a){return a.status==='renewal_due'}).forEach(function(a){
      items.push({cat:'合同到期',tone:'warn',text:'《'+a.name+'》代理合同到期待处理'});
    });
    // 3b. 自研运营提醒：NPC 包销邀约与待处理售后工单
    var npcPending=(m.npcAgencyOffers||[]).filter(function(x){return x.status==='pending'});
    if(npcPending.length){
      var bestOffer=npcPending.slice().sort(function(a,b){return (b.rate||0)-(a.rate||0)})[0];
      items.push({cat:'包销邀约',tone:'good',text:npcPending.length+' 家竞争企业有意包销《'+bestOffer.productName+'》，最高出价 '+Math.round((bestOffer.rate||0)*100)+'% 批发价'});
    }
    var openTickets=(m.tickets||[]).filter(function(t){return t.status!=='resolved'});
    if(openTickets.length)items.push({cat:'售后提醒',tone:'warn',text:'当前有 '+openTickets.length+' 笔自研产品售后工单待处理，及时处理可保护满意度'});
    if(window.MarketGame&&window.MarketGame.expoStatus){
      var expo=window.MarketGame.expoStatus(state);
      if(expo&&expo.open)items.push({cat:'年度展会',tone:'good',text:state.year+' 年「'+expo.meta.name+'」（'+expo.meta.venue+'）现已开放报名，可携自研/在研新品参展引流'});
    }
    // 4. 代理池动态：本年新上/退市
    if(window.MarketGame&&window.MarketGame.availableOffers){
      var ids=(m.agencies||[]).map(function(a){return a.id});
      window.MarketGame.availableOffers(state).slice(0,20).forEach(function(off){
        if(off.from===state.year)items.push({cat:'新品招商',tone:'good',text:off.name+' 开放代理（'+off.type+'）'});
      });
    }
    // 5. 园区动态：甩卖窗口/租户/冠名
    if(window.EstateGame&&window.EstateGame.lotFateWindow){
      (e.lots||[]).forEach(function(lot){
        var win=EstateGame.lotFateWindow(state,lot.id);
        if(win)items.push({cat:'园区动态',tone:'good',text:win.fate.title+' · 剩 '+win.monthsLeft+' 个月'});
      });
    }
    (e.tenantHistory||[]).slice(0,3).forEach(function(h){
      if(h.date===state.year+'年'+state.month+'月')items.push({cat:'园区动态',tone:'info',text:h.type+'：'+h.name+'（'+h.building+'）'});
    });
    // 6. NPC 竞争对手动态
    (m.competitors||[]).slice(0,8).forEach(function(c){
      if(c.lastAction)items.push({cat:'同行动态',tone:'info',text:c.name+'：'+c.lastAction});
    });
    return {period:period,year:state.year,month:state.month,items:items};
  },
origins:origins,dataSources:dataSources,origin:origin,applyOrigin:applyOrigin,ensure:ensure,scorePreview:scorePreview,scoreParts:scoreParts,eraAct:eraAct,companyArchetype:companyArchetype,companyBiography:companyBiography,climate:climate,priceIndex:priceIndex,eventOptions:eventOptions,resolveEvent:resolveEvent,macroOptions:macroOptions,applyMacro:applyMacro,settleEconomy:settleEconomy,purchaseMultiplier:purchaseMultiplier,demandEffect:demandEffect,marketSentiment:marketSentiment,moralePenalty:moralePenalty,updateMilestones:updateMilestones,addMilestone:addMilestone,totalAssets:totalAssets,evaluate:evaluate,retire:retire,continueSandbox:continueSandbox};
})();
