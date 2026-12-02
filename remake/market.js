(function(){
  'use strict';
  var Cash=window.GameCash || (typeof require==='function'?require('./cash.js'):null);
  var Random=window.GameRandom || (typeof require==='function'?require('./rng.js'):null);
  function normalizeShares(m){
    if(!m.initialShareMigrated){
      if(m.share===4&&!m.totalRevenue&&!(m.agencies||[]).some(function(a){return a.sold>0||(a.salesHistory||[]).length>0})&&!(m.deliveries||[]).length)m.share=0;
      m.initialShareMigrated=true;
    }
    m.share=Math.max(0,Math.min(60,Number(m.share)||0));
    var rows=m.competitors||[],available=100-m.share,total=rows.reduce(function(n,c){c.share=Math.max(0,Math.min(35,Number(c.share)||0));return n+c.share},0);
    if(total>available)rows.forEach(function(c){c.share=Math.floor(c.share/total*available*10)/10});
    m.otherShare=Math.round((100-m.share-rows.reduce(function(n,c){return n+c.share},0))*10)/10;
  }
  // 份额必须有真实销售支撑：首单前的份额动作一律不生效（设计不变量，market-test 锁定），
  // 各入口要么显式拦截（争夺客户），要么在文案中明示（竞争应对）。
  function setPlayerShare(state,value){if(!(state.market.totalRevenue>0))return;state.market.share=value;normalizeShares(state.market)}
  var offers=window.HistoryGame?HistoryGame.marketOffers():{
    keyboard:{name:'办公键盘套装',type:'电脑配件',supplier:'星辰科技',from:1984,fee:10000,cost:239,price:460,stability:92},
    printer:{name:'针式打印机',type:'办公设备',supplier:'长城机电',from:1984,fee:24000,cost:1366,price:1980,stability:86},
    router:{name:'局域网路由器',type:'网络设备',supplier:'远东电子',from:1994,fee:29000,cost:1608,price:2400,stability:88}
  };
  var competitors=[
    {id:'xinghe',name:'星河电子',identity:'NPC 企业',field:'硬件',share:24,awareness:58,strategy:'稳健经营',ai:'balanced',productStrategy:'technology',relation:12,asset:800000},
    {id:'chenxiao',name:'晨光软件',identity:'NPC 企业',field:'软件',share:18,awareness:46,strategy:'渠道扩张',ai:'growth',relation:5,asset:600000},
    {id:'yuandong',name:'远东电脑',identity:'NPC 企业',field:'网络设备',share:12,awareness:35,strategy:'价格竞争',ai:'price',relation:-8,asset:450000},
    {id:'beichen',name:'北辰科技',identity:'AI 玩家',field:'综合电子',share:8,awareness:28,strategy:'技术追赶',ai:'technology',productStrategy:'platform',relation:0,asset:380000},
    {id:'huaxin',name:'华新商贸',identity:'AI 玩家',field:'渠道零售',share:7,awareness:30,strategy:'区域扩张',ai:'growth',relation:3,asset:350000}
  ];
  // 进入年份来自企业公开历史节点；国内新增企业是游戏内虚构企业。
  var competitorEntrants=[
    {id:'hp-china',name:'惠普中国',identity:'外资企业',type:'foreign',origin:'美国',entryYear:1981,entryMonth:1,entryNote:'1981 年设立中国代表处',field:'计算机与打印',share:5,awareness:32,strategy:'本地化服务',ai:'balanced',relation:2,asset:620000},
    {id:'ibm-china',name:'IBM 中国',identity:'外资企业',type:'foreign',origin:'美国',entryYear:1984,entryMonth:1,entryNote:'1984 年设立北京代表处',field:'计算机系统',share:4,awareness:30,strategy:'大型客户',ai:'technology',relation:1,asset:680000},
    {id:'newtech',name:'新科电脑',identity:'本土企业',type:'domestic',entryYear:1988,entryMonth:1,entryNote:'新企业进入电子设备市场',field:'电脑设备',share:3,awareness:20,strategy:'低价切入',ai:'price',relation:0,asset:260000},
    {id:'microsoft-china',name:'微软中国',identity:'外资企业',type:'foreign',origin:'美国',entryYear:1992,entryMonth:1,entryNote:'1992 年在北京设立代表处',field:'软件与平台',share:4,awareness:28,strategy:'平台生态',ai:'technology',relation:1,asset:560000,milestones:[{year:1995,month:1,text:'微软中国公司成立',asset:90000,awareness:4},{year:1998,month:1,text:'研究院节点开启',asset:80000,awareness:4},{year:2001,month:1,text:'亚洲研究院投入运营',asset:120000,awareness:6}]},
    {id:'cisco-china',name:'思科中国',identity:'外资企业',type:'foreign',origin:'美国',entryYear:1994,entryMonth:1,entryNote:'1994 年进入中国市场',field:'网络设备',share:4,awareness:24,strategy:'网络基础设施',ai:'technology',relation:0,asset:520000},
    {id:'lianchuang',name:'联创软件',identity:'本土企业',type:'domestic',entryYear:1996,entryMonth:1,entryNote:'新企业进入企业软件市场',field:'企业软件',share:3,awareness:19,strategy:'行业深耕',ai:'growth',relation:0,asset:280000},
    {id:'dell-china',name:'戴尔中国',identity:'外资企业',type:'foreign',origin:'美国',entryYear:1998,entryMonth:1,entryNote:'1998 年进入中国市场',field:'电脑与服务器',share:4,awareness:22,strategy:'直销服务',ai:'growth',relation:0,asset:500000},
    {id:'lenovo',name:'联想集团',identity:'本土企业',type:'domestic',entryYear:2004,entryMonth:4,entryNote:'从中关村走向全球的本土 PC 巨头',field:'PC 与智能硬件',share:4,awareness:34,strategy:'全球品牌',ai:'growth',relation:3,asset:750000,milestones:[{year:2013,month:1,text:'成为全球个人电脑出货量第一',asset:150000,awareness:6}]},
    {id:'yunqi',name:'云启科技',identity:'本土企业',type:'domestic',entryYear:2012,entryMonth:1,entryNote:'云计算浪潮中成立的新一代基础设施企业',field:'云计算服务',share:3,awareness:22,strategy:'平台生态',ai:'technology',relation:0,asset:420000},
    {id:'zhiyuan',name:'智源数科',identity:'本土企业',type:'domestic',entryYear:2018,entryMonth:1,entryNote:'大数据与智能制造交叉领域的新锐企业',field:'数据与智能制造',share:3,awareness:20,strategy:'技术出海',ai:'technology',relation:0,asset:400000},
    // ── 收官年代补位（2026-09-28）：入场表原本停在 2018 年，之后八年没有新企业进场，
    // 而代理目录里已经有无人机（2015）、AI 推理设备（2020）、具身智能套件（2025）——有产品无对手。
    {id:'lingxi',name:'羚犀智能',identity:'本土企业',type:'domestic',entryYear:2019,entryMonth:1,entryNote:'消费无人机与智能影像赛道成长起来的硬件企业',field:'智能硬件与无人机',share:3,awareness:21,strategy:'硬件出海',ai:'technology',relation:0,asset:430000},
    {id:'shenmo',name:'深模科技',identity:'本土企业',type:'domestic',entryYear:2021,entryMonth:6,entryNote:'大模型浪潮中成立的 AI 平台公司',field:'大模型与 AI 平台',share:3,awareness:24,strategy:'模型生态',ai:'technology',relation:0,asset:460000,milestones:[{year:2024,month:1,text:'开放长上下文模型 API',asset:120000,awareness:6}]},
    {id:'juzhen',name:'矩身机器人',identity:'本土企业',type:'domestic',entryYear:2023,entryMonth:1,entryNote:'具身智能与工业机器人方向的创业公司',field:'具身智能与机器人',share:3,awareness:20,strategy:'产线落地',ai:'technology',relation:0,asset:410000}
  ];
  // NPC 剧本化命运（史实锚定）：43 年产业变迁里倒下的公司与被并购的品牌。
  // 每条命运三段式：经营传闻（提前半年）→ 出售传闻（并购类）→ 终局（退出/被收购）。
  // 份额守恒交给 normalizeShares；收购方承接 70% 份额（封顶 +4）与 25% 资产。
  var competitorFates={
    newtech:{rumorYear:1994,rumorMonth:4,exitYear:1994,exitMonth:10,kind:'exit',
      rumorNote:'传闻：新科电脑在兼容机价格战中库存积压，现金流吃紧',
      note:'新科电脑在兼容机价格战中失利，退出电脑零售市场'},
    'ibm-china':{rumorYear:2004,rumorMonth:11,saleYear:2005,saleMonth:2,exitYear:2005,exitMonth:5,kind:'acquired',acquirerId:'lenovo',
      rumorNote:'传闻：IBM 个人电脑业务面临全球战略调整',
      saleNote:'重磅：IBM 确认就个人电脑业务出售与联想集团深入谈判',
      note:'联想集团完成对 IBM 个人电脑业务的收购，IBM 品牌 PC 业务并入联想'},
    huaxin:{rumorYear:2006,rumorMonth:2,exitYear:2006,exitMonth:8,kind:'exit',
      rumorNote:'传闻：柜台批发模式受连锁卖场挤压，华新商贸寻求转型',
      note:'华新商贸的柜台批发模式退出主流渠道'},
    lianchuang:{rumorYear:2008,rumorMonth:9,saleYear:2009,saleMonth:1,exitYear:2009,exitMonth:3,kind:'acquired',acquirerId:'beichen',
      rumorNote:'传闻：企业软件订单受金融危机拖累，联创软件寻求出售',
      saleNote:'联创软件确认与北辰科技就并购展开谈判',
      note:'北辰科技收购联创软件，补齐行业软件产品线'}
  };
  var npcProducts={
    xinghe:[{name:'星河兼容机',type:'hardware-pc',from:1984},{name:'星河图形工作站',type:'hardware-pc',from:1989},{name:'星河多媒体电脑',type:'hardware-pc',from:1994},{name:'星河智能终端',type:'hardware-pc',from:2009},{name:'星河物联主机',type:'hardware-pc',from:2015},{name:'星河 AI 工作站',type:'hardware-pc',from:2023}],
    chenxiao:[{name:'晨光财务软件',type:'software',from:1984},{name:'晨光办公套件',type:'software',from:1990},{name:'晨光网络办公',type:'software',from:1994},{name:'晨光移动办公',type:'software',from:2009},{name:'晨光云协作',type:'software',from:2015},{name:'晨光智能助手',type:'software',from:2023}],
    yuandong:[{name:'远东微机终端',type:'hardware-pc',from:1984},{name:'远东局域网交换机',type:'hardware-pc',from:1994},{name:'远东企业路由器',type:'hardware-pc',from:1998},{name:'远东 3G 终端',type:'hardware-pc',from:2009},{name:'远东物联终端',type:'hardware-pc',from:2015},{name:'远东智能算力机',type:'hardware-pc',from:2023}],
    beichen:[{name:'北辰微型计算机',type:'hardware-pc',from:1984},{name:'北辰多媒体电脑',type:'hardware-pc',from:1994},{name:'北辰笔记本电脑',type:'hardware-pc',from:2000},{name:'北辰智能手机',type:'hardware-pc',from:2009},{name:'北辰云终端',type:'hardware-pc',from:2015},{name:'北辰 AI 电脑',type:'hardware-pc',from:2024}],
    huaxin:[{name:'华新办公微机',type:'hardware-pc',from:1984},{name:'华新家用电脑',type:'hardware-pc',from:1994},{name:'华新移动终端',type:'hardware-pc',from:2009},{name:'华新电商平台',type:'software',from:2015},{name:'华新智能零售',type:'software',from:2023}],
    'hp-china':[{name:'惠普个人电脑',type:'hardware-pc',from:1984},{name:'惠普激光打印机',type:'hardware-pc',from:1984},{name:'惠普工作站',type:'hardware-pc',from:1989},{name:'惠普服务器',type:'hardware-pc',from:1998}],
    'ibm-china':[{name:'IBM 个人电脑',type:'hardware-pc',from:1984},{name:'IBM 办公系统',type:'software',from:1987},{name:'IBM 服务器',type:'hardware-pc',from:1990},{name:'IBM 企业服务',type:'software',from:2008}],
    newtech:[{name:'新科兼容机',type:'hardware-pc',from:1988},{name:'新科显示器',type:'hardware-pc',from:1992},{name:'新科笔记本',type:'hardware-pc',from:2000}],
    'microsoft-china':[{name:'微软办公软件',type:'software',from:1992},{name:'Windows 95 中文版',type:'software',from:1995},{name:'企业网络平台',type:'software',from:2001},{name:'云服务平台',type:'software',from:2010}],
    'cisco-china':[{name:'思科企业路由器',type:'hardware-pc',from:1994},{name:'思科交换机',type:'hardware-pc',from:1998},{name:'思科网络服务',type:'software',from:2010}],
    lianchuang:[{name:'联创财务软件',type:'software',from:1996},{name:'联创企业管理',type:'software',from:2000},{name:'联创云协作',type:'software',from:2015}],
    'dell-china':[{name:'戴尔个人电脑',type:'hardware-pc',from:1998},{name:'戴尔工作站',type:'hardware-pc',from:1999},{name:'戴尔服务器',type:'hardware-pc',from:2002}],
    // 补 2012 年后入场企业的产品（原表缺联想/云启/智源三家，2026-09-28 一并补齐）
    lenovo:[{name:'联想台式电脑',type:'hardware-pc',from:2004},{name:'联想笔记本电脑',type:'hardware-pc',from:2006},{name:'联想移动互联终端',type:'hardware-pc',from:2012},{name:'联想智能算力设备',type:'hardware-pc',from:2023}],
    yunqi:[{name:'云启弹性计算',type:'software',from:2012},{name:'云启数据库服务',type:'software',from:2015},{name:'云启 AI 算力平台',type:'software',from:2023}],
    zhiyuan:[{name:'智源工业数据平台',type:'software',from:2018},{name:'智源质检视觉方案',type:'software',from:2021},{name:'智源产线智能体',type:'software',from:2024}],
    lingxi:[{name:'羚犀航拍无人机',type:'hardware-pc',from:2020},{name:'羚犀影像云台',type:'hardware-pc',from:2022},{name:'羚犀行业巡检机',type:'hardware-pc',from:2025}],
    shenmo:[{name:'深模基础大模型',type:'software',from:2022},{name:'深模企业知识底座',type:'software',from:2024},{name:'深模智能体平台',type:'software',from:2025}],
    juzhen:[{name:'矩身工业机械臂',type:'hardware-pc',from:2024},{name:'矩身具身操作模型',type:'software',from:2025}]
  };
  // 内容轮：产品策略独立于季度竞争 AI，直接约束选品、品质、定价、备货与换代节奏。
  var npcProductStrategies={
    technology:{id:'technology',name:'技术型',quality:6,price:1.16,stock:1,interval:8,lead:3,description:'高品质、较高定价、较慢换代'},
    channel:{id:'channel',name:'渠道型',quality:0,price:1.08,stock:1.2,interval:5,lead:2,description:'大众定位、更快铺货、重视代理合作'},
    value:{id:'value',name:'性价比型',quality:-3,price:.9,stock:1,interval:5,lead:2,description:'较低定价、较快换代、控制单品利润'},
    platform:{id:'platform',name:'平台型',quality:2,price:1.08,stock:1,interval:6,lead:3,description:'重视游戏机、游戏内容与平台生态'}
  };
  function npcProductStrategy(npc){var key=npc&&npc.productStrategy||({growth:'channel',price:'value',technology:'technology'}[npc&&npc.ai])||'channel';return npcProductStrategies[key]||npcProductStrategies.channel}
  // v1.1：只有真实近期销量才能触发针对性反应；预览不写存档，也不直接扣玩家需求。
  function npcReactionPreview(state,npcId){
    var npc=((state.market||{}).competitors||[]).find(function(c){return c.id===npcId});if(!npc)return null;
    var products=(((state.operations||{}).products)||[]).filter(function(p){return p.status==='active'}).map(function(p){return {product:p,recent:(p.salesHistory||[]).slice(0,3).reduce(function(n,row){return n+(Number(row.qty)||0)},0)}}).filter(function(x){return x.recent>0}).sort(function(a,b){return b.recent-a.recent||(Number(b.product.score)||0)-(Number(a.product.score)||0)});
    if(!products.length)return null;var p=products[0].product,recent=products[0].recent,strategy=npcProductStrategy(npc),kind='';
    if(strategy.id==='technology'&&(Number(p.score)||0)>=70)kind='quality_response';
    else if(strategy.id==='value')kind='volume_response';
    else if(strategy.id==='channel'&&(Number(p.inventory)||0)<=recent*1.5)kind='stock_response';
    else if(strategy.id==='platform'&&(p.type==='hardware-game'||p.type==='game-gameconsole'||p.type==='game'))kind='ecosystem_response';
    if(!kind)return null;
    var reason=kind==='quality_response'?'回应高品质产品':kind==='volume_response'?'回应真实走量产品':kind==='stock_response'?'抓住玩家库存偏紧窗口':'回应主机与游戏生态表现';
    return {kind:kind,npcId:npc.id,strategy:strategy.id,playerProductId:p.id,playerProductName:p.name,category:p.typeName||p.themeName||'',productType:p.type||'',platform:p.platform||'',recentSales:recent,reason:reason}
  }
  var customers=['北京东方贸易公司','上海华辰科技','海河大学设备处','华北商贸集团'];
  var maintenancePlans={basic:{name:'基础维护',cost:12000,months:1,score:2,defects:-2,fit:2},enhanced:{name:'增强维护',cost:28000,months:2,score:5,defects:-4,fit:6},strategic:{name:'战略升级',cost:60000,months:3,score:9,defects:-7,fit:12}},iterationPlans={light:{name:'轻量迭代',cost:40000,boost:4,fit:5},standard:{name:'标准迭代',cost:80000,boost:8,fit:12},deep:{name:'深度迭代',cost:150000,boost:14,fit:20}};
  // 门店容量 ×5（2026-09-25 数值修复）：原 8/20/40/80 件是"柜台零售"量级——1984 满状态经营
  // （1 销售+开店+备货）月销仅 6 件 ~¥480，而月固定支出 ~¥1.5 万，收入断差 50 倍，
  // 真实玩家一年多必然资金枯竭（AI 靠商业项目活，不靠卖货）。史实锚点：中关村柜台月销
  // 百台计算器是常态。提到 40/100/200/400 后早期月销 ~30 件可与支出对冲，后期 scale 放大。
  // 2026-09-29 末期体验修复（方案 B，与 history.js marketScale 上抬捆绑）：
  // 门店只到 Lv4（140 件/月），乘 scale 后 2020s 天花板 ~370 件，与玩家千万级现金尺度失衡，
  // 扩店无意义。加 Lv5/Lv6 两档（数据由 endgame 探针验证：A+B 捆绑后 Lv6 月净利 ¥31万→¥77万，
  // 全路线护栏 14/24、8.51×）。早期 scale 不足以覆盖租金，Lv5/6 天然是 2015+ 选项。
  // 2026-12-02 赚钱爽感调优：直营门店容量与客流基线整体抬升（租金不变），让开局卖货与自研爆款都能快速产生
  // 明显正向利润与规模感，同时由 43 年 long-run-balance-test 护栏锁定不失衡。
  var storeLevels={1:{name:'创业体验店',area:200,rent:4000,capacity:65},2:{name:'标准销售店',area:800,rent:28000,capacity:160},3:{name:'大型旗舰店',area:1600,rent:56000,capacity:320},4:{name:'区域核心店',area:3200,rent:120000,capacity:580},5:{name:'全国旗舰城',area:6400,rent:240000,capacity:920},6:{name:'亚太体验中心',area:12800,rent:480000,capacity:1450}};
  // ── 门店形态随年代换皮（2026-09-29 内容评审建议 3）：纯展示层，不影响任何数值。──
  // 同一个"标准销售店"在 1984 年是电子柜台，2020 年是直播智慧门店——
  // 形态文案让 43 年的门店升级有时代感；数据（面积/租金/容量）保持原有平衡不动。
  var STORE_FORMS=[
    {from:1984,tag:'电子柜台',note:'玻璃柜台 + 手写报价单'},
    {from:1994,tag:'品牌专卖店',note:'统一门头 + 开架陈列'},
    {from:2008,tag:'体验店',note:'真机试用 + 品牌体验区'},
    {from:2017,tag:'智慧门店',note:'扫码购 + 直播间 + 会员数字化'}
  ];
  function storeForm(year){var y=Number(year)||1984,form=STORE_FORMS[0];STORE_FORMS.forEach(function(f){if(y>=f.from)form=f});return form}
  // 门店租金随年代走（与地产租金一致）：1984 年价格指数为 1，故早期等于名义值，不破坏早期平衡与测试。
  // 门店租金水平校准（2026-09-24 长局体检，详见 RELEASE-READINESS-2026-09-23.md）。
  // 病根：原租金水平下，软件自研线 43 年累计门店租金 5.16M 反超其累计产品销售的 50%
  // （租售比 50%，真实零售是 5–15%），于是代理 / 软件 / 游戏三条"卖货"路线全部在 14–31 年破产，
  // 唯一活路是当地产商收租——与"科技创业"主题反向。
  // 单一可调旋钮：0.45 = 按月租表四成五计收。档位实测（24 条策略 · 43 年）：
  //   1.0 → 4 条存活（代理 0/5）；0.5 → 12 条；**0.45 → 14 条（代理 5/5、软件 1/1、游戏 1/1）**；
  //   0.35 → 15 条但领先倍数从 3.09× 升到 3.58×，边际收益递减。
  // 取 0.45：实业路线全部活下来，同时保留"开店要付真金白银"的权衡；地产与硬件自研现金不受影响。
  var STORE_RENT_SCALE=0.45;
  // 2026-09-24 生态销量系数（阶段 2）：玩家产品配套 NPC 平台/产品，按"是否同代"分档。
  // synced = 玩家配套目标与 NPC 同期在售产品 generation 相同 → ×1.3；
  // delayed = 玩家落后 ≥2 代（NPC 已有更新但玩家产品仍配套旧代）→ ×1.1；
  // obsolete = 玩家配套的 NPC 产品已退市 → ×0.6；
  // platform = 配套通用平台（不依赖 NPC）→ ×1.0（不享受加成也不受 NPC 退市拖累）。
  // 默认值在档位扫描后收敛；当前采用 1.3/1.1/0.6 设计值，先验证可达性再微调。
  var ECOSYSTEM_VOLUME={synced:1.3,delayed:1.1,obsolete:0.6};
  // NPC 同一 type 的产品按 from 升序得到 generation（1=首代），generation 决定玩家配套"代际"。
  function npcProductCatalog(){
    var catalog=[];Object.keys(npcProducts).forEach(function(npcId){
      var list=(npcProducts[npcId]||[]).slice().sort(function(a,b){return a.from-b.from});
      var byType={};
      list.forEach(function(p){
        if(!byType[p.type])byType[p.type]={type:p.type,npcId:npcId,products:[]};
        var gen=(byType[p.type].products.length+1);
        byType[p.type].products.push({npcId:npcId,name:p.name,type:p.type,from:p.from,to:p.to||null,generation:gen,key:npcId+':'+p.type+':'+gen});
      });
      Object.keys(byType).forEach(function(t){catalog.push(byType[t])});
    });
    return catalog;
  }
  function npcPublishedProducts(state,type){
    var m=state.market,store=m.ecosystem||(m.ecosystem={products:[],released:{}});
    if(!Array.isArray(store.products))store.products=[];
    if(!store.released||typeof store.released!=='object')store.released={};
    var catalog=npcProductCatalog().filter(function(c){return !type||c.type===type});
    var inYear=state.year;
    catalog.forEach(function(c){
      c.products.forEach(function(p){
        var releaseKey=p.npcId+':'+p.type+':'+p.generation;
        if(store.released[releaseKey])return;// 已记录
        if(p.from<=inYear){
          store.released[releaseKey]=true;
          store.products.push({npcId:p.npcId,name:p.name,type:p.type,from:p.from,to:p.to||null,generation:p.generation,key:releaseKey,releasedAt:state.year+'年'+state.month+'月'});
        }
      });
    });
    return store.products.filter(function(p){return !type||p.type===type});
  }
  function ecosystemStatus(state,product){
    if(!product||!product.ecosystem)return {key:'none',synced:true,label:'通用平台',volume:1.0};
    var eco=product.ecosystem;
    if(eco.kind==='platform')return {key:'platform',id:eco.id,synced:true,label:'通用平台',volume:1.0};
    if(eco.kind!=='npc_product')return {key:'none',synced:true,label:'通用平台',volume:1.0};
    // 触发 NPC 发布系统，确保 publishedProducts 已更新到当前年月
    npcPublishedProducts(state,product.type||(OperationsGame&&OperationsGame.types[product.type]?product.type:null));
    var published=(state.market.ecosystem&&state.market.ecosystem.products)||[];
    var sameType=published.filter(function(p){return p.npcId===eco.id&&p.type===product.type});
    if(!sameType.length){
      // NPC 该 type 全部未发布（玩家选了未来产品或 NPC 不做此类型）→ 视为通用平台
      return {key:'npc_product_pending',id:eco.id,synced:false,label:'配套目标未发布',volume:1.0};
    }
    var sorted=sameType.slice().sort(function(a,b){return b.generation-a.generation});
    var latest=sorted[0];
    var retired=latest.to&&latest.to<=state.year;
    if(retired)return {key:'npc_product_obsolete',id:eco.id,latestGen:latest.generation,generation:eco.generation,label:'配套目标已退市',volume:ECOSYSTEM_VOLUME.obsolete};
    // 玩家配套 generation 与 NPC 最新代差距：0/1 → synced；负（玩家超前配套）→ 视为提前布局奖励 synced；
    // ≥2 → delayed。
    var ecoGen=eco.generation||1;
    var gap=latest.generation-ecoGen;
    if(gap<0)return {key:'npc_product_ahead',id:eco.id,latestGen:latest.generation,generation:ecoGen,label:'超前配套 NPC '+latest.generation+' 代',volume:ECOSYSTEM_VOLUME.synced};
    if(gap>=2)return {key:'npc_product_delayed',id:eco.id,latestGen:latest.generation,generation:ecoGen,label:'落后 NPC '+gap+' 代',volume:ECOSYSTEM_VOLUME.delayed};
    return {key:'npc_product_synced',id:eco.id,latestGen:latest.generation,generation:ecoGen,label:'配套 NPC '+latest.generation+' 代',volume:ECOSYSTEM_VOLUME.synced};
  }
  function ecosystemOpportunities(state){
    // 给自研工作台启动表单用：列出当前在售 NPC 产品（按 type 分组）。
    var published=npcPublishedProducts(state);
    return published.filter(function(p){return !p.to||p.to>state.year}).sort(function(a,b){return a.type===b.type?(b.generation-a.generation):(a.type>b.type?1:-1)});
  }
  function storeRent(level,year){var base=(storeLevels[level]||storeLevels[1]).rent*STORE_RENT_SCALE;return Math.round(base*(typeof ProgressionGame!=='undefined'&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(year):1)/100)*100}
  // 实付门店租金 = 月租 × (下限 + (1-下限) × 上月达成率)，达成率 = 上月销量 / 上月销售目标（钳 0..1）。
  // 由来（评审 P0-3，2026-09-22）：旧逻辑是"与销量无关的固定月租"，而新品上市后的爬坡期
  // 销量只有成熟期的零头，于是"开第一家店卖自己的第一款产品"变成结构性亏损——
  // 长局实测软件自研线 43 年累计门店租金 2.43M，反超其累计产品销售 1.47M，第 240 月破产。
  // 刻意用"上月"达成率而不是本月：租金必须在月结前就能预览，且要保证 预览 == 执行（本仓库不变量）。
  // 单一可调旋钮 STORE_RENT_FLOOR：1 = 回到固定月租，0.5 = 卖不动只付半租。
  var STORE_RENT_FLOOR=0.5;
  function storeAchievement(store){var v=Number(store&&store.lastAchievement);return Number.isFinite(v)?Math.max(0,Math.min(1,v)):0}
  // 细节②（2026-09-24）：库存持有成本——囤货不再免费。
  // 计提 = Σ(在库数量 × 单位成本) × 0.8%/月（仓储/资金占用/跌价代理）。
  // quote 供月结预览与执行同口径调用（预览==执行铁律）；现金不足时豁免并提示清库存。
  var INVENTORY_HOLDING_RATE=.008;
  function inventoryHoldingQuote(state){
    ensure(state);
    var total=0;
    catalog(state).forEach(function(p){
      var rec=item(state,p.key);if(!rec||!rec.record)return;
      var qty=Math.max(0,Number(rec.record.inventory)||0);
      if(!qty)return;
      var unit=p.source==='agency'?rec.record.cost:(window.OperationsGame&&OperationsGame.types&&OperationsGame.types[rec.record.type]?OperationsGame.baseUnitCost(state,rec.record):rec.record.cost||0);
      total+=qty*unit;
    });
    var cost=Math.round(total*INVENTORY_HOLDING_RATE/10)*10;
    return {inventoryValue:Math.round(total),rate:INVENTORY_HOLDING_RATE,cost:cost};
  }
  function settleInventoryHolding(state,notices){
    var q=inventoryHoldingQuote(state);
    if(q.cost<=0)return;
    if(state.cash<q.cost){notices.push('库存持有费用不足支付（需 '+q.cost.toLocaleString()+'），本月豁免但需尽快清库存');return}
    Cash.change(state,-q.cost,'库存持有');
  }
  function storeRentDue(state,level){var m=state&&state.market,store=m&&m.store;if(!store)return 0;if(store.rentCreditMonths>0||storeStockOnHand(state)<=0)return 0;var lv=level==null?store.level:level,base=storeRent(lv,state.year);var value=base*(STORE_RENT_FLOOR+(1-STORE_RENT_FLOOR)*storeAchievement(store));return Math.round(value/10)*10}
  // 门店在库货量（**未**扣经销承诺）。零在库 = 货架全空，门店实际没有在营业，
  // 此时继续按整店收租等于隐形抽血（"营业却不补货"的空店每月纯负现金流）。
  // 刻意用"在库"而不是"可售"：否则玩家把库存全划给经销合同就能白嫖免租。
  function storeStockOnHand(state){var m=state&&state.market;if(!m||!m.store)return 0;try{return catalog(state).map(function(p){return item(state,p.key)}).filter(function(p){return p&&p.record}).reduce(function(n,p){return n+Math.max(0,Number(p.record.inventory)||0)},0)}catch(e){return 0}}
  // 门店策略：成本随门店规模走（避免后期等于免费），效果随连续冲刺递减（避免每月无脑 promote），
  // 满意度成为被管理的资源——推广透支客户满意度，稳健与优化把它养回来。
  var storeStrategies={balanced:{name:'稳健经营',costRate:0,multiplier:1,floor:1,satisfaction:1},
    optimize:{name:'优化商品',costRate:.08,multiplier:1.2,floor:1.1,satisfaction:2},
    promote:{name:'追加推广',costRate:.22,multiplier:1.35,floor:1.15,satisfaction:-4},
    pause:{name:'暂停营业',costRate:0,multiplier:0,floor:0,satisfaction:0}};
  var storeStrategyStreakCap=4,storeStrategyDecay=.05;
  function storeStrategyCost(state,id){var plan=storeStrategies[id];if(!plan)return 0;var store=((state.market||{}).store)||{},level=(store.pendingLevel&&store.monthsLeft<=1)?store.pendingLevel:store.level,rent=storeRent(level, state.year);return Math.round(rent*plan.costRate/100)*100}
  function storeStrategyStreak(state,id){var store=((state.market||{}).store)||{};return store.lastStrategy===id?Math.max(1,Number(store.strategyStreak)||1):1}
  function storeStrategyMultiplier(state,id){var plan=storeStrategies[id];if(!plan||!plan.multiplier)return plan?0:1;var decay=Math.min(storeStrategyStreakCap,storeStrategyStreak(state,id)-1)*storeStrategyDecay;return Math.max(plan.floor,Math.round((plan.multiplier-decay)*1000)/1000)}
  var dealerOffers={huayuan:{name:'华远科技',region:'华东地区',quota:8,rate:.78,term:12,minScore:20,minRep:0,minAwareness:0},jinghai:{name:'京海渠道',region:'华北地区',quota:12,rate:.74,term:12,minScore:24,minRep:15,minAwareness:0},nanfang:{name:'南方数码',region:'华南地区',quota:18,rate:.7,term:12,minScore:28,minRep:0,minAwareness:25},
    xinan:{name:'西南联合电子',region:'西南地区',quota:10,rate:.76,term:12,minScore:22,minRep:10,minAwareness:0,fromYear:1996},xibei:{name:'西北数码总代',region:'西北地区',quota:8,rate:.79,term:12,minScore:20,minRep:8,minAwareness:0,fromYear:1998},dongbei:{name:'东北科技渠道',region:'东北地区',quota:12,rate:.75,term:12,minScore:23,minRep:12,minAwareness:10,fromYear:2000},
    online:{name:'在线分销联盟',region:'全国线上',quota:25,rate:.68,term:12,minScore:26,minRep:18,minAwareness:20,fromYear:2005},crossborder:{name:'海外代销联盟',region:'跨境渠道',quota:32,rate:.72,term:12,minScore:30,minRep:25,minAwareness:30,fromYear:2012},
    county:{name:'县域下沉联盟',region:'县乡市场',quota:45,rate:.75,term:12,minScore:24,minRep:15,minAwareness:12,fromYear:2019},
    // 补 2020 年代新渠道（2026-09-28）：原表最后一家是 2019 年，之后七年没有新渠道可谈
    'live-commerce':{name:'直播电商渠道联盟',region:'全国直播',quota:60,rate:.71,term:12,minScore:27,minRep:22,minAwareness:28,fromYear:2021},
    'global-social':{name:'海外社媒分销网络',region:'跨境社媒',quota:55,rate:.73,term:12,minScore:29,minRep:28,minAwareness:35,fromYear:2023}};
  var campaignTargets={company:{name:'公司形象',desc:'提升长期品牌知名度'},product:{name:'特定产品',desc:'为指定产品获取客户订单'},reputation:{name:'声誉覆盖',desc:'强化客户关系；首售后可提升市场份额'},recruit:{name:'招聘启事',desc:'下月人才市场候选人整体更优质（能力 +4）'}},// 广告渠道年代化（2026-09-24）：3→7 个，新旧媒体随时代交替。
  // fromYear 未到不可选；旧渠道保留（报刊/户外在后期转化率打折由 reach/conversion 数值体现）。
  campaignChannels={newspaper:{name:'行业报刊',reach:1,conversion:.9,risk:'较低'},street:{name:'电子街户外',reach:1.25,conversion:.75,risk:'中等'},expo:{name:'技术展会',reach:.85,conversion:1.35,risk:'较低'},
    radio:{name:'广播热线点播',reach:1.1,conversion:1,risk:'较低',fromYear:1986,note:'80 年代广播黄金档；触达中老年客群'},
    tvshop:{name:'电视购物时段',reach:1.6,conversion:.65,risk:'较高',fromYear:1992,note:'爆发力强但口碑两极'},
    portal:{name:'门户网站横幅',reach:1.35,conversion:1.05,risk:'中等',fromYear:1999,note:'互联网泡沫期的流量入口'},
    search:{name:'搜索引擎竞价',reach:1.5,conversion:1.2,risk:'中等',fromYear:2005,note:'按点击付费，精准获客'},
    feed:{name:'信息流广告',reach:1.8,conversion:.85,risk:'中等',fromYear:2014,note:'移动时代大流量，转化偏泛'},
    live:{name:'直播带货专场',reach:2.2,conversion:.7,risk:'较高',fromYear:2019,note:'瞬时爆发，退货与舆情风险并存'},
    tv:{name:'电视台黄金段',reach:2,conversion:.8,risk:'中等',fromYear:1991,toYear:2026,note:'标王时代：一条广告全国知晓，刊例昂贵'},
    pager:{name:'寻呼台群发',reach:.8,conversion:1.25,risk:'中等',fromYear:1994,toYear:2001,note:'BP机时代的直复营销，用户新鲜感高'},
    sms:{name:'短信群发',reach:2.1,conversion:.55,risk:'较高',fromYear:2001,toYear:2014,note:'量大便宜一响就删，投诉与骚扰并存'},
    forum:{name:'社区论坛软文',reach:1,conversion:1.3,risk:'中等',fromYear:2002,toYear:2012,note:'天涯猫扑置顶与口碑帖，转化高但影响圈层有限'},
    blog:{name:'名人博客软文',reach:.9,conversion:1.4,risk:'较低',fromYear:2006,toYear:2013,note:'博主背书信任度高，KOL 营销雏形'},
    wechat:{name:'公众号投放',reach:1.4,conversion:1.25,risk:'较低',fromYear:2013,note:'自媒体红利期，精准且可信'}};
  // 渠道时间线（现实世界中国广告史，2026-09-27 补齐）：
  // 1984 报刊/户外/展会 → 1986 广播热线 → 1991 电视黄金段（标王）→ 1992 电视购物 →
  // 1994 寻呼台群发（2001 随 BP 机退场）→ 1999 门户横幅 → 2001 短信群发（2014 监管退潮）→
  // 2002 论坛软文（2012 移动化衰落）→ 2005 搜索竞价 → 2006 名人博客（2013 微博取代）→
  // 2013 公众号 → 2014 信息流 → 2019 直播带货。带 toYear 的渠道到期下架，
  // 判定与渠道开放（fromYear）同一条 productStartPreview 式链路。
  var keyAccountPlans={quick:{name:'快速成交',rate:.9,chance:70,note:'价格更有竞争力，优先争取长期合作'},balanced:{name:'平衡利润',rate:1,chance:48,note:'兼顾利润与成交率，符合市场主流水平'},margin:{name:'高利润策略',rate:1.1,chance:28,note:'利润更高，但客户与 NPC 竞争压力更大'}};// 大客户按年代轮换（2026-09-25 设计完善）：43 年用同一批客户名没有时代感——
  // 1984 的买主是机关/百货采购科，2000 后是门户网站/连锁卖场，2015 后是平台/智能制造。
  // 轮换规则：取 state.year 所处区间的名单，同一区间内仍按月轮换保持多样性。
  var keyCustomerEras=[
    {from:1984,to:1993,list:['市电子仪表局采购处','王府井百货家电部','中关村电脑租赁社','铁路分局电算室','日报社印刷技术科']},
    {from:1994,to:2002,list:['银河证券信息化部','联想分销事业部','高校计算中心联盟','国税分局电算科','都市报网络版']},
    {from:2003,to:2011,list:['门户网站技术部','国美电器采购本部','银行信用卡中心','连锁网吧联盟','同城快递调度中心']},
    {from:2012,to:2019,list:['移动支付运营部','智慧城市项目部','连锁便利店数字化部','在线教育技术部','新能源车企IT部']},
    {from:2020,to:2026,list:['智能制造示范工厂','直播电商供应链部','车联网运营中心','医疗大数据平台','跨境云服务事业部']}
  ];
  function keyCustomerList(year){
    var era=keyCustomerEras.filter(function(x){return year>=x.from&&year<=x.to})[0]||keyCustomerEras[keyCustomerEras.length-1];
    return era.list;
  }
  var keyCustomers=keyCustomerList(1984);
  var patentModes={closed:{name:'停止新增授权',max:0,rate:.08,note:'只保护技术；已有合同继续履行。'},selective:{name:'精选授权',max:1,rate:.08,note:'最多授权 1 家 NPC，许可费率较高。'},open:{name:'开放授权',max:3,rate:.05,note:'最多覆盖 3 家 NPC，以规模换持续收入。'}};
  // #11 专利不再是零风险必赚：许可方持续经营恶化会违约终止；授权满一定月份后可能被对手"绕开设计"提前终止。
  var PATENT_DEFAULT_GRACE=3, PATENT_AROUND_MIN=6;
  // 专利被竞争对手绕开的月千分比（‰）：基础 4‰（0.4%/月）随对手研发技术最高到 12‰（1.2%/月），
  // 5 年专利有效期（排除前 12 月保护期后的 48 月）单家累计绕开概率约 17.5%–44%，让防御/开放授权策略真正产生博弈感。
  function patentAroundPerMille(npc){return 4+Math.min(8,Math.round((npc.researchTech||0)/12))}
  function ensure(state){if(!state.market)state.market={agencies:[],orders:[],deliveries:[],share:0,awareness:12,relations:0,monthlyRevenue:0,totalRevenue:0,competitors:competitors.map(function(x){return Object.assign({},x)}),event:null,history:[],maintenanceJobs:[],tickets:[],satisfaction:82,afterSalesCost:0,agencyHistory:[],fans:0,dealers:[],channelHistory:[],dealerFailures:[],activeCampaign:null,campaigns:[],campaignResultQueue:[],campaignSeq:0,lastCampaignMonth:-1,expansionMonths:0,store:{level:1,pendingLevel:0,monthsLeft:0,rentCreditMonths:0,strategy:'balanced',strategyMonths:0,lastStrategyMonth:-1,lastSales:0,lastRevenue:0,totalSales:0,totalRevenue:0,history:[],performanceHistory:[]}};var m=state.market;if(!Array.isArray(m.agencies))m.agencies=[];if(!Array.isArray(m.orders))m.orders=[];if(!Array.isArray(m.deliveries))m.deliveries=[];if(!Array.isArray(m.batchDeliveryHistory))m.batchDeliveryHistory=[];if(!Array.isArray(m.competitors))m.competitors=[];competitors.forEach(function(template){
  var current=m.competitors.find(function(c){return c.id===template.id});
  if(current)Object.keys(template).forEach(function(key){if(current[key]===undefined)current[key]=template[key]});
  else{
    // 已退场（退出/被并购）的基础企业不得复活：fate 与 filter 移除后，这里曾是每月复活的源头。
    if(!Array.isArray(m.competitorLifecycleHistory))m.competitorLifecycleHistory=[];
    if(m.competitorLifecycleHistory.some(function(x){return (x.kind==='exit'||x.kind==='acquisition')&&x.id===template.id}))return;
    m.competitors.push(Object.assign({},template))
  }});if(!Array.isArray(m.history))m.history=[];if(!Array.isArray(m.agencyHistory))m.agencyHistory=[];if(!Array.isArray(m.maintenanceJobs))m.maintenanceJobs=[];if(!Array.isArray(m.tickets))m.tickets=[];if(!Array.isArray(m.dealers))m.dealers=[];if(!Array.isArray(m.channelHistory))m.channelHistory=[];if(!m.dealerYearly||typeof m.dealerYearly!=='object')m.dealerYearly={};
// 2026-11-29 修复评审 P2-12：dealerYearly 目前只写不读（年度排名读 channelHistory/dealerFailures），
// 按年累积 43 年长局只增不减；保留最近 3 年，防存档膨胀。若未来接入年度报告再放宽。
Object.keys(m.dealerYearly).forEach(function(y){if(Number(y)<state.year-2)delete m.dealerYearly[Number(y)]});if(!Array.isArray(m.dealerFailures))m.dealerFailures=[];if(!Array.isArray(m.campaigns))m.campaigns=[];if(!Array.isArray(m.campaignResultQueue))m.campaignResultQueue=[];[m.activeCampaign].concat(m.campaigns).filter(function(c){return c&&typeof c==='object'}).forEach(function(c){if(!Number.isFinite(c.creativeCost)){c.creativeCost=c.optimized?5000:0;if(c.optimized)c.spent=Math.max(0,(Number(c.spent)||0)-5000)}});if(!Number.isFinite(m.campaignSeq))m.campaignSeq=0;if(!Number.isFinite(m.lastCampaignMonth))m.lastCampaignMonth=-1;if(!Number.isInteger(m.expansionMonths)||m.expansionMonths<0)m.expansionMonths=0;m.expansionMonths=Math.min(3,m.expansionMonths);if(!m.store)m.store={level:1,pendingLevel:0,monthsLeft:0,rentCreditMonths:0,strategy:'balanced',strategyMonths:0,lastStrategyMonth:-1,lastSales:0,lastRevenue:0,totalSales:0,totalRevenue:0,history:[],performanceHistory:[]};if(!Array.isArray(m.store.history))m.store.history=[];if(!Array.isArray(m.store.performanceHistory))m.store.performanceHistory=[];if(typeof m.store.lastStrategy!=='string')m.store.lastStrategy=m.store.strategy;if(!Number.isFinite(m.store.strategyStreak))m.store.strategyStreak=0;if(!Number.isFinite(m.store.strategyMultiplier))m.store.strategyMultiplier=(storeStrategies[m.store.strategy]||storeStrategies.balanced).multiplier;['level','pendingLevel','monthsLeft','rentCreditMonths','strategyMonths','lastStrategyMonth','lastSales','lastRevenue','totalSales','totalRevenue'].forEach(function(k){if(!Number.isFinite(m.store[k]))m.store[k]=k==='level'?1:k==='lastStrategyMonth'?-1:0});if(!storeStrategies[m.store.strategy])m.store.strategy='balanced';['share','awareness','relations','monthlyRevenue','totalRevenue','afterSalesCost'].forEach(function(k){if(!Number.isFinite(m[k]))m[k]=0});if(!Number.isFinite(m.satisfaction))m.satisfaction=82;m.agencies.forEach(function(a){if(a.country&&offers[a.id])a.supplier=offers[a.id].supplier;if(!a.status)a.status='active';if(!Number.isFinite(a.transitionMonths))a.transitionMonths=0;if(!Number.isFinite(a.renewals))a.renewals=0;if(!Array.isArray(a.salesHistory))a.salesHistory=[]});(((state.operations||{}).products)||[]).forEach(function(p){if(!p.status)p.status='active';if(!Number.isFinite(p.generation))p.generation=1;if(!Array.isArray(p.lifecycleHistory))p.lifecycleHistory=[];if(!Array.isArray(p.salesHistory))p.salesHistory=[];
    // P1-A4 旧档回填（2026-11-30 修复审查）：release() 此前没把 project.priceMultiplier 复制到产品上，
    // 修复前发布的自研产品没有该字段 → 次年 repriceProducts 用默认 1 把「性能领先 ×1.2 / 高性价比 ×0.85」弹回基准价。
    // 按「发布价 ÷ 发布当年基准价」反推玩家当初的乘数；只回填缺失字段，不改已有值；基准价取不到则不动。
    if(!Number.isFinite(p.priceMultiplier)&&p.status!=='retired'&&Number.isFinite(p.price)&&p.price>0&&window.OperationsGame&&OperationsGame.types&&OperationsGame.types[p.type]){
      var _py=Number.isFinite(p.pricedYear)?p.pricedYear:(Number(p.releasedYear)||state.year),_base=OperationsGame.types[p.type].basePrice*(window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(_py):1);
      if(_base>0){p.priceMultiplier=Math.round(p.price/_base*1000)/1000;if(!Number.isFinite(p.pricedYear))p.pricedYear=_py}
    }});if(!(m.totalRevenue>0)&&m.event&&!m.event.resolved)m.event=null;
    // 开局预置（一次性）：1984 年(含)前进驻市场的外资企业随新游戏直接在场（史实上早已入场），
    // 其余入场者走月结路径拿通知。并购/退出过的不再重生。哨兵字段防止每月重跑。
    if(!m.earlyEntrantsSeeded){
      m.earlyEntrantsSeeded=true;
      competitorEntrants.forEach(function(template){
        if(competitorSerial(template.entryYear,template.entryMonth)>competitorSerial(1984,1)||competitorSerial(template.entryYear,template.entryMonth)>competitorSerial(state.year,state.month))return;
        if(m.competitors.some(function(c){return c.id===template.id}))return;
        if(!Array.isArray(m.competitorLifecycleHistory))m.competitorLifecycleHistory=[];
        if(m.competitorLifecycleHistory.some(function(x){return (x.kind==='exit'||x.kind==='acquisition')&&x.id===template.id}))return;
        var c=Object.assign({},template,{status:'active',enteredYear:template.entryYear,enteredMonth:template.entryMonth,distressMonths:0});
        m.competitors.push(c);
        m.competitorLifecycleHistory.unshift({date:state.year+'年'+state.month+'月',kind:'entry',name:c.name,identity:c.identity,entryYear:template.entryYear,entryNote:template.entryNote});
      });
    }
    normalizeShares(m);
    // 新档 NPC 世界初始化（与上方 earlyEntrantsSeeded 同模式：一次性、带落盘哨兵）。
    // 原先写在 npcState() 里、依赖「首次调用时的 months」——只读函数有副作用，且玩家开过哪些页面会改变后续 43 年。
    seedNpcWorld(state);
    return state}
  // 参考游戏开发物语：粉丝是"作品资产"——高分涨粉、低分掉粉、自然流失，
  // 粉丝基数抬升下一作的发售需求，形成"好作品→粉丝→更大首发"的飞轮。
  // 数值纪律：加成 1+min(1,fans/10000)（1 万粉封顶翻倍）；涨/掉粉挂发布评分；月流失 0.5%。全部待长局验证。
  function fanGain(score,awareness){var spread=(awareness||12)/100;return Math.max(0,Math.round((score-24)*0.8*(0.5+spread)))}
  function fanLoss(score){return score<20?Math.round((20-score)*0.6):0}
  function marketFans(m){if(!m)return 0;if(!Number.isFinite(m.fans))m.fans=0;return Math.max(0,Math.round(m.fans))}
  function fansDemandFactor(m){return 1+Math.min(1,marketFans(m)/10000)}
  function settleFans(state,notices){var m=ensure(state).market,fans=marketFans(m);if(fans>0){var decay=Math.max(1,Math.round(fans*0.005));m.fans=fans-decay;if(notices&&fans>=200)notices.push('粉丝关注自然流失 '+decay+'（当前 '+m.fans+'）')}return m.fans}
    function availableOffers(state){var agencies=state.market&&state.market.agencies||[];return Object.keys(offers).filter(function(id){var item=offers[id];return !agencies.some(function(agency){return agency.id===id})&&state.year>=item.from&&(!item.to||state.year<item.to)}).map(function(id){return {id:id,offer:offers[id]}})}
  function agencyEndYear(a){return a.to||(offers[a.id]||{}).to||0}
  function agencyExpired(state,a){return !!agencyEndYear(a)&&state.year>=agencyEndYear(a)}
  function agencyUnavailable(state,a){return !!offers[a.id]&&state.year<offers[a.id].from}
  function agencyStatus(state,a){var npc=a&&a.npcReleaseId&&state.market&&state.market.npcReleases?state.market.npcReleases.find(function(p){return p.id===a.npcReleaseId}):null;return a.status==='retired'?'retired':a.npcReleaseId&&(!npc||npc.status!=='released')?'phaseout':agencyUnavailable(state,a)?'phaseout':agencyExpired(state,a)?state.year>agencyEndYear(a)?'retired':'phaseout':a.status}
  function catalog(state,includeRetired){ensure(state);var agency=state.market.agencies.filter(function(a){return includeRetired||agencyStatus(state,a)!=='retired'}).map(function(a){return {key:'a:'+a.id,id:a.id,source:'agency',name:a.name,price:a.price,inventory:a.inventory,status:agencyStatus(state,a)}}),own=((state.operations&&state.operations.products)||[]).filter(function(p){return includeRetired||p.status!=='retired'}).map(function(p){return {key:'o:'+p.id,id:p.id,source:'own',name:p.name,price:p.price,inventory:p.inventory,status:p.status}});return own.concat(agency)}
  function orderCatalog(state){return catalog(state).filter(function(p){return p.source!=='agency'||p.status!=='phaseout'})}
  function item(state,key){var entry=catalog(state,true).find(function(x){return x.key===key});if(!entry)return null;entry.record=entry.source==='agency'?state.market.agencies.find(function(x){return x.id===entry.id}):state.operations.products.find(function(x){return x.id===entry.id});return entry}
  function signAgency(state,id){ensure(state);var offer=offers[id];if(!offer)return {ok:false,message:'代理产品不存在'};if(state.year<offer.from)return {ok:false,message:'该产品需到 '+offer.from+' 年后才进入市场'};if(offer.to&&state.year>=offer.to)return {ok:false,message:'该产品已退出主流代理市场'};if(state.market.agencies.some(function(x){return x.id===id}))return {ok:false,message:'该产品已经签约'};var agencyDiscount=Number(state.progression&&state.progression.origin&&state.progression.origin.agencyDiscount),fee=Math.round((offer.fee||0)*(agencyDiscount>0&&agencyDiscount<1?agencyDiscount:1));if(state.cash<fee)return {ok:false,message:'现金不足，无法支付代理费'};Cash.change(state, -(fee), "代理签约");state.market.agencies.push(Object.assign({id:id,inventory:0,monthsLeft:12,sold:0,revenue:0,status:'active',transitionMonths:0,renewals:0,signFee:fee},offer));state.market.history.unshift({date:state.year+'年'+state.month+'月',text:agencyDiscount>0&&agencyDiscount<1?'签约代理《'+offer.name+'》·享 '+Math.round((1-agencyDiscount)*100)+'% 渠道折扣':'签约代理《'+offer.name+'》'});return {ok:true,message:agencyDiscount>0&&agencyDiscount<1?'代理签约成功（渠道折扣 '+(Math.round((1-agencyDiscount)*100))+'%）·请先采购备货':'代理签约成功，请先采购备货'}}
  // 代理增值服务（2026-09-26）：代理生意不能只是"进货-卖货"——真实代理商靠
  // 培训/包装/售后/推广做出差异化。每产品最多 2 项（取舍），效果挂进现有
  // 销量/定价/稳定性/满意度链路，全部纯读派生（preview=execute）。
  var AGENCY_SERVICES={
    training:{name:'技术培训',kind:'once',effectName:'月销加成',desc:'为销售团队做产品培训，该产品月销 +15%',salesBoost:.15},
    packaging:{name:'本地分装',kind:'once',effectName:'采购折扣',desc:'建立本地分装与开箱定制，该产品进货价 -6%',costCut:.06},
    support:{name:'快速售后',kind:'monthly',effectName:'稳定性+满意度',desc:'建立快速响应售后，稳定性 +10、客户满意度每月 +2',stabilityBoost:10,satisfactionBoost:2},
    promo:{name:'联合推广',kind:'monthly',effectName:'知名度贡献',desc:'与供应商联合投放，公司知名度每月 +3',awarenessBoost:3}
  };
  function agencyServiceCost(state,serviceId){
    var def=AGENCY_SERVICES[serviceId];
    if(!def)return 0;
    var base=def.kind==='once'?16000:4000;
    // 挂年代指数（与其他模块 eraAmount 同口径）：晚期开通服务更贵。
    return Math.max(10,Math.round(base*(window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(state.year):1)/10)*10);
  }
  // 代理服务状态（纯读汇总）
  function agencyServices(state,id){
    // 纯读：不调 ensure（ensure 会补 salesHistory 等默认字段，破坏预览只读断言）。
    var a=state.market&&state.market.agencies.find(function(x){return x.id===id});
    if(!a)return null;
    var out={active:(a.services||[]).slice(),allowed:2,canAdd:(a.services||[]).length<2};
    out.options=Object.keys(AGENCY_SERVICES).filter(function(k){return (a.services||[]).indexOf(k)<0});
    return out;
  }
  function agencyServicePreview(state,id,serviceId){
    var a=state.market.agencies.find(function(x){return x.id===id}),def=AGENCY_SERVICES[serviceId],svc=agencyServices(state,id);
    if(!a||a.status!=='active')return {ok:false,message:'只有生效中的代理可以开通服务'};
    if(!def)return {ok:false,message:'服务不存在'};
    if(!svc.canAdd)return {ok:false,message:'每款代理最多开通 2 项服务'};
    var cost=agencyServiceCost(state,serviceId),safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;
    return {ok:state.cash-cost>=safety,message:state.cash-cost<safety?'开通后现金将低于安全线':'',serviceId:serviceId,def:def,cost:cost,kind:def.kind,
      monthlyCost:def.kind==='monthly'?Math.round(cost*.18):0,agency:a};
  }
  function openAgencyService(state,id,serviceId){
    var q=agencyServicePreview(state,id,serviceId);
    if(!q.ok)return q;
    var a=q.agency;
    a.services=a.services||[];
    a.services.push(serviceId);
    Cash.change(state,-q.cost,'代理增值服务');
    state.market.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+a.name+'》开通'+q.def.name});
    return {ok:true,message:q.def.name+'已开通，'+q.def.desc};
  }
  // 服务月结（2026-09-26）：月度型服务收月费并结算效果（stability 是派生展示——
  // 这里做真实效果：support 提满意度，promo 提知名度；月费不足自动关闭）。
  function settleAgencyServices(state,notices){
    var m=state.market;
    (m.agencies||[]).forEach(function(a){
      var svcs=a.services||[];
      if(!svcs.length||a.status!=='active')return;
      var monthlyIds=svcs.filter(function(k){return AGENCY_SERVICES[k]&&AGENCY_SERVICES[k].kind==='monthly'});
      if(!monthlyIds.length)return;
      var fee=monthlyIds.reduce(function(n,k){return n+Math.round(agencyServiceCost(state,k)*.18)},0);
      if(state.cash<fee){
        a.services=svcs.filter(function(k){return AGENCY_SERVICES[k].kind!=='monthly'});
        notices.push('《'+a.name+'》月度服务因现金不足已停开');
        return;
      }
      Cash.change(state,-fee,'代理服务月费');
      monthlyIds.forEach(function(k){
        var def=AGENCY_SERVICES[k];
        if(k==='support'){
          m.satisfaction=Math.min(100,(m.satisfaction||0)+def.satisfactionBoost);
          a.serviceStability=def.stabilityBoost; // 派生展示用（读取处合并）
        }
        if(k==='promo')m.awareness=Math.min(100,(m.awareness||0)+def.awarenessBoost);
      });
    });
  }
  function closeAgencyService(state,id,serviceId){
    var a=state.market.agencies.find(function(x){return x.id===id});
    if(!a||!(a.services||[]).length)return {ok:false,message:'该代理没有可关闭的服务'};
    var i=a.services.indexOf(serviceId);
    if(i<0)return {ok:false,message:'该服务未开通'};
    a.services.splice(i,1);
    return {ok:true,message:AGENCY_SERVICES[serviceId].name+'已关闭'};
  }
  // 代理商分级成长（V2.4 2026-12-02 调优）：加快晋升节奏并增强返点，让深耕代理形成清晰正循环。
  function agencyTier(agency){
    var sold=Number(agency&&agency.sold)||0,renewals=Number(agency&&agency.renewals)||0;
    if(sold>=160||renewals>=2)return {level:3,id:'master',name:'区域总代',costCut:.12,salesBoost:.18,sold:sold,renewals:renewals,next:''};
    if(sold>=50||renewals>=1)return {level:2,id:'core',name:'核心代理',costCut:.06,salesBoost:.10,sold:sold,renewals:renewals,next:'累计销满 160 件或续约 2 次升为区域总代（进货 -12% · 月销 +18%）'};
    return {level:1,id:'standard',name:'标准代理',costCut:0,salesBoost:0,sold:sold,renewals:renewals,next:'累计销满 50 件或续约 1 次升为核心代理（进货 -6% · 月销 +10%）'};
  }
  // NPC 关系梯队与常驻权益（V2.4 2026-12-02）：让高关系产生持续商业回报。
  function npcRelationTier(npc){
    var rel=Number(npc&&npc.relation)||0;
    if(rel>=50)return {id:'strategic',name:'战略同盟',tone:'good',feeCut:.35,restockCut:.12,packageBonus:.03,perk:'代理对方签约 -35% / 进货 -12% · 包销我方批发 +3%'};
    if(rel>=25)return {id:'ally',name:'友好盟友',tone:'good',feeCut:.20,restockCut:.06,packageBonus:0,perk:'代理对方签约 -20% / 进货 -6% · 解锁联名共推'};
    if(rel>=10)return {id:'partner',name:'商业伙伴',tone:'good',feeCut:0,restockCut:0,packageBonus:0,perk:'已解锁联合采购（代理进货 -5%）· 关系 ≥15 解锁技术交流'};
    if(rel<=-15)return {id:'rival',name:'激烈宿敌',tone:'warn',feeCut:0,restockCut:0,packageBonus:0,perk:'竞争激烈 · 需修复关系后方可合作'};
    return {id:'neutral',name:'普通同行',tone:'',feeCut:0,restockCut:0,packageBonus:0,perk:'关系 ≥10 解锁联合采购 · ≥25 享代理盟友折扣'};
  }
  function restockPreview(state,id,qty){
    ensure(state);var agency=state.market.agencies.find(function(x){return x.id===id}),count=Number(qty);if(!agency)return {ok:false,message:'尚未代理该产品'};
    var npcRelease=agency.npcReleaseId?npcProductById(state,agency.npcReleaseId):null,valid=Number.isInteger(count)&&count>=5&&count<=500,multiplier=window.ReportGame?ReportGame.licenseMultiplier(state,agency.type==='软件'?'software':'hardware'):1,svcCut=(agency.services&&agency.services.indexOf('packaging')>=0)?.94:1;
    var tier=agencyTier(agency),tierCut=1-tier.costCut,jointCut=(state.market&&state.market.jointPurchaseMonths>0)?.95:1;
    var allyNpc=agency.npcId&&(state.market.competitors||[]).find(function(c){return c.id===agency.npcId}),allyCut=allyNpc?(1-npcRelationTier(allyNpc).restockCut):1;
    var total=valid?Math.ceil(agency.cost*count*multiplier*svcCut*tierCut*jointCut*allyCut):0;
    var message=agencyUnavailable(state,agency)?'该品牌产品尚未进入本阶段的经销目录，不能继续备货':agencyExpired(state,agency)?'该产品已退出供货市场，不能继续备货':agency.status==='renewal_due'?'代理合同已到期，请先处理续约':agency.transitionMonths>0?'新代理渠道交接中，暂时无法备货':!valid?'备货数量需要在 5—500 之间':agency.npcReleaseId&&(!npcRelease||npcRelease.status!=='released')?'对方已停止该产品供货，现有库存仍可清售':npcRelease&&count>npcRelease.inventory?'对方当前仅有 '+npcRelease.inventory+' 件可供货，不能超量采购':state.cash<total?'现金不足，无法备货':'';
    return {ok:!message,message:message,agency:agency,npcRelease:npcRelease,count:valid?count:0,multiplier:multiplier,tier:tier,tierCut:tierCut,jointCut:jointCut,allyCut:allyCut,total:total,inventoryBefore:agency.inventory,inventoryAfter:agency.inventory+(valid?count:0),npcStockBefore:npcRelease?npcRelease.inventory:null,npcStockAfter:npcRelease?npcRelease.inventory-(valid?count:0):null,cashBefore:state.cash,cashAfter:state.cash-total}
  }
  function restock(state,id,qty){
    var preview=restockPreview(state,id,qty);if(!preview.ok)return {ok:false,message:preview.message};
    Cash.change(state,preview.cashAfter-state.cash,'商品采购');preview.agency.inventory=preview.inventoryAfter;
    if(preview.npcRelease){
      var release=preview.npcRelease,stock=preview.npcStockBefore,cost=stock?Math.min(release.inventoryCost||0,Math.round((release.inventoryCost||0)*preview.count/stock)):0,m=npcProductMarketState(state),npc=m.competitors.find(function(c){return c.id===release.npcId});
      release.inventory=preview.npcStockAfter;release.inventoryCost=Math.max(0,(release.inventoryCost||0)-cost);recordProductSale(state,release,preview.count,preview.total);
      if(npc){npc.asset=(Number(npc.asset)||0)+preview.total-cost;npc.monthlySales=(Number(npc.monthlySales)||0)+preview.count;npc.monthlyRevenue=(Number(npc.monthlyRevenue)||0)+preview.total;npc.totalSales=(Number(npc.totalSales)||0)+preview.count;npc.totalRevenue=(Number(npc.totalRevenue)||0)+preview.total}
    }
    state.market.history.unshift({date:state.year+'年'+state.month+'月',text:'采购'+preview.agency.name+' '+preview.count+' 件'});return {ok:true,message:'备货完成，库存增加 '+preview.count+' 件',preview:preview}
  }
  function agencyRenewalOptions(state,id){ensure(state);var a=state.market.agencies.find(function(x){return x.id===id&&x.status==='renewal_due'});if(!a||agencyUnavailable(state,a)||agencyExpired(state,a))return null;if(agencyStatus(state,a)==='phaseout'||agencyStatus(state,a)==='retired')return null;return {renew:{name:'续约合作',cost:Math.ceil(a.fee*.45),effect:'维持现有供货，稳定性 +2'},negotiate:{name:'谈判降价',cost:Math.ceil(a.fee*.30),effect:'进货价 -6%，稳定性 -6'},switch:{name:'更换代理',cost:Math.ceil(a.fee*.40),effect:'稳定性 +6，交接 2 个月'}}}
  function batchRenewPreview(state){
    var agencies=(state&&state.market&&state.market.agencies)||[],rows=[],total=0;
    agencies.forEach(function(a){
      if(a.status!=='renewal_due'||agencyUnavailable(state,a)||agencyExpired(state,a))return;
      var st=agencyStatus(state,a);if(st==='phaseout'||st==='retired')return;
      var cost=Math.ceil((Number(a.fee)||0)*.45);
      rows.push({id:a.id,name:a.name,supplier:a.supplier,cost:cost});
      total+=cost;
    });
    var cash=Number(state&&state.cash)||0,ok=rows.length>0&&cash>=total;
    return {ok:ok,rows:rows,total:total,cashBefore:cash,cashAfter:cash-total,message:!rows.length?'当前没有可续约的到期合同':cash<total?'现金不足，无法一次性续约全部到期合同':''};
  }
  function batchRenewAgencies(state){
    var plan=batchRenewPreview(state);
    if(!plan.ok)return {ok:false,message:plan.message,plan:plan};
    var count=0;
    plan.rows.forEach(function(row){if(resolveAgencyRenewal(state,row.id,'renew').ok)count++});
    return {ok:count>0,count:count,total:plan.total,message:'已完成 '+count+' 项代理合同续约（合计 '+plan.total.toLocaleString()+' 元），各延长 12 个月'};
  }
  function resolveAgencyRenewal(state,id,choice){ensure(state);var m=state.market,a=m.agencies.find(function(x){return x.id===id&&x.status==='renewal_due'}),options=agencyRenewalOptions(state,id),option=options&&options[choice];if(!a||!option)return {ok:false,message:'续约方案不存在或合同尚未到期'};if(state.cash<option.cost)return {ok:false,message:'现金不足，无法执行该续约方案'};Cash.change(state, -((option.cost)), "代理续约");if(choice==='renew'){a.stability=Math.min(100,a.stability+2);m.relations=Math.min(100,m.relations+2)}else if(choice==='negotiate'){a.cost=Math.max(1,Math.round(a.cost*.94));a.stability=Math.max(50,a.stability-6);m.relations=Math.max(-20,m.relations-1)}else{a.supplier=a.supplier==='远东电子'?'星辰渠道':'远东分销';a.cost=Math.round(a.cost*1.03);a.stability=Math.min(100,a.stability+6);a.transitionMonths=2}a.status='active';a.monthsLeft=12;a.renewals++;var record={date:state.year+'年'+state.month+'月',product:a.name,choice:option.name,cost:option.cost,effect:option.effect};m.agencyHistory.unshift(record);m.history.unshift({date:record.date,text:a.name+'：'+option.name});return {ok:true,message:option.name+'已确认，合同延长 12 个月'}}
  function agencyExitQuote(state,id){ensure(state);var m=state.market,a=m.agencies.find(function(x){return x.id===id});if(!a)return null;var orders=m.orders.filter(function(x){return x.productKey==='a:'+id&&(x.status==='open'||x.status==='overdue')}),refund=Math.floor(a.inventory*a.cost*.6),natural=(agencyUnavailable(state,a)||agencyExpired(state,a))&&!orders.length,repLoss=natural?0:Math.min(5,1+orders.length);return {agency:a,inventory:a.inventory,refund:refund,openOrders:orders.length,repLoss:repLoss,relationLoss:natural?0:3+orders.length*2}}
  // 阶段化库存清理（2026-09-25）：代理到期（phaseout/renewal_due）后玩家可主动选择如何清理剩余库存——
  // 否则库存既不再补货也不主动消耗，玩家陷在"按兵不动则永远放着"的状态。
  function liquidateAgencyInventory(state,id,qty){
    var m=state.market,a=m.agencies.find(function(x){return x.id===id});if(!a)return {ok:false,message:'代理合同不存在'};
    if(qty<=0||qty>a.inventory)return {ok:false,message:'清理数量必须在 1—'+a.inventory+' 件之间'};
    // 折价 50% 走 recordChannelSale 通道记账（与 NPC 包销/经销商同出口）
    var sale=recordChannelSale(state,a,qty,0.5,true,undefined,a.price);
    return {ok:true,message:'清理 '+sale.qty+' 件回收 ¥'+Math.round(sale.revenue).toLocaleString(),liquidated:sale.qty,revenue:Math.round(sale.revenue)};
  }
  function wholesaleAgencyInventory(state,id,qty){
    var m=state.market,a=m.agencies.find(function(x){return x.id===id});if(!a)return {ok:false,message:'代理合同不存在'};
    if(qty<=0||qty>a.inventory)return {ok:false,message:'批发数量必须在 1—'+a.inventory+' 件之间'};
    // 批发 12% 残值回收：钱少但快（1 月内出完），玩家腾出库存与现金
    var revenue=Math.floor(a.cost*qty*0.12);
    a.inventory-=qty;a.revenue=(a.revenue||0)+revenue;
    Cash.change(state,revenue,'批发残值');
    return {ok:true,message:'批发 '+qty+' 件回收 ¥'+revenue.toLocaleString(),qty,revenue};
  }
  function scrapAgencyInventory(state,id,qty){
    var m=state.market,a=m.agencies.find(function(x){return x.id===id});if(!a)return {ok:false,message:'代理合同不存在'};
    if(qty<=0||qty>a.inventory)return {ok:false,message:'销毁数量必须在 1—'+a.inventory+' 件之间'};
    a.inventory-=qty;
    return {ok:true,message:'销毁 '+qty+' 件（不计残值）',qty};
  }
  // 获取库存清理预览（一次性返回三种方案的成本/速度估计）
  function agencyInventoryCleanupPreview(state,id){
    var m=state.market,a=m.agencies.find(function(x){return x.id===id});
    if(!a)return {ok:false,message:'代理合同不存在'};
    var inv=Number(a.inventory)||0;
    if(!inv)return {ok:false,message:'该代理已无库存，无需清理'};
    var cost=Number(a.cost)||0,price=Number(a.price)||0;
    // 三方案均为一次性执行：差距在"回收金额 / 副作用"，不在耗时。
    // 折价清仓 50%×售价 —— 回收最高，但当期成交均价被拉低，会计入本月销售统计
    var liquidateRevenue=Math.floor(price*inv*0.5);
    // 批量批发 12%×成本 —— 一次性卖给回收渠道，1 月回款但几乎不赚钱
    var wholesaleRevenue=Math.floor(cost*inv*0.12);
    return {ok:true,inventory:inv,cost:cost,price:price,
      plans:[
        {id:'liquidate',name:'折价清仓（50%×售价）',description:'一次性按半价出货，回收最多；会拉低本月成交均价统计，无长期影响',revenue:liquidateRevenue,months:1},
        {id:'wholesale',name:'批量批发（12%×成本）',description:'整批卖给渠道回收商，1 月内回款，回收不足成本的两成',revenue:wholesaleRevenue,months:1},
        {id:'scrap',name:'销毁清零',description:'库存直接报废出账，零回收，但彻底结束这段历史',revenue:0,months:1}
      ]};
  }

  function terminateAgency(state,id){var quote=agencyExitQuote(state,id);if(!quote)return {ok:false,message:'代理合同不存在或已经终止'};var m=state.market,a=quote.agency;Cash.change(state, quote.refund, "代理退还");state.rep=Math.max(0,(state.rep||0)-quote.repLoss);m.relations=Math.max(-20,m.relations-quote.relationLoss);m.orders=m.orders.filter(function(x){return !(x.productKey==='a:'+id&&(x.status==='open'||x.status==='overdue'))});m.agencies=m.agencies.filter(function(x){return x.id!==id});var record={date:state.year+'年'+state.month+'月',product:a.name,choice:'终止代理',cost:0,effect:'库存回收 '+quote.refund.toLocaleString()+' 元 · 取消订单 '+quote.openOrders+' 笔'};m.agencyHistory.unshift(record);m.history.unshift({date:record.date,text:'终止代理《'+a.name+'》，库存折价回收 '+quote.refund.toLocaleString()+' 元'});return {ok:true,message:'已终止《'+a.name+'》代理，回收 '+quote.refund.toLocaleString()+' 元',quote:quote}}
  function settleAgencies(state,notices){state.market.agencies.forEach(function(a){if(agencyExpired(state,a)){var next=state.year>agencyEndYear(a)?'retired':'phaseout';if(a.status!==next){a.status=next;a.monthsLeft=0;a.transitionMonths=0;notices.push('《'+a.name+'》'+(next==='phaseout'?'停止供货，可在本年清售现有库存':'退出销售目录，可在代理管理中清退库存'))}return}if(a.transitionMonths>0&&!--a.transitionMonths)notices.push('《'+a.name+'》新代理渠道交接完成');if(a.status==='renewal_due')return;if(--a.monthsLeft<=0){a.monthsLeft=0;a.status='renewal_due';notices.push('《'+a.name+'》代理合同到期，请选择续约方案')}})}
  function referencePrice(state,record){var year=(state&&state.year)||1984,offer=offers[record.id],concept=!offer&&record.released&&window.OperationsGame&&OperationsGame.conceptPreview(record.type,{route:record.route},year);return Math.max(1,(offer&&offer.price)||(concept&&concept.price)||record.referencePrice||record.price||1)}
  // 价格弹性不再固定 1.6：品牌起来了才能卖溢价，早期只能靠性价比抢市场。
  // 早期 awareness≈12 / score≈60 → 1.74（降价增收）；后期 awareness≈80 / score≈95 → 1.0 附近（提价不再必然减收）。
  function priceElasticity(state,record){var m=(state&&state.market)||{},awareness=Number(m.awareness)||0,score=Number(record&&record.score)||0;return Math.max(.8,Math.min(1.9,Math.round((1.9-awareness/100-(score-50)/250)*1000)/1000))}
  function priceDemand(state,record,price){return Math.max(.2,Math.min(2,Math.pow(referencePrice(state,record)/Math.max(1,price),priceElasticity(state,record))))}
  function pricingImpact(state,key,nextPrice){ensure(state);var product=item(state,key),price=Math.round(Number(nextPrice));if(!product)return {ok:false,message:'产品不存在'};if(product.status==='retired')return {ok:false,message:'已退市产品不能调整售价'};var band=window.OperationsGame&&OperationsGame.priceBand?OperationsGame.priceBand(state,product.record.type):null,base=product.source==='agency'?product.record.cost:(band?band.scaled:OperationsGame.types[product.record.type].basePrice),floor=product.source==='agency'?base:(band?band.floor:Math.max(1,Math.round(base*.35))),ceiling=product.source==='agency'?base*4:(band?band.ceiling:base*3);if(!Number.isFinite(price)||price<floor||price>ceiling)return {ok:false,message:'售价需要在 '+floor+'—'+ceiling+' 之间',product:product,floor:floor,ceiling:ceiling};var cost=product.source==='agency'?product.record.cost:OperationsGame.baseUnitCost(state,product.record),current=product.record.price,demand=Math.round(priceDemand(state,product.record,price)/priceDemand(state,product.record,current)*100),revenue=Math.round(demand*price/current),pending=state.market.orders.filter(function(o){return o.productKey===product.key&&(o.status==='open'||o.status==='overdue')}).length;return {ok:true,product:product,price:price,currentPrice:current,floor:floor,ceiling:ceiling,demandIndex:demand,revenueIndex:revenue,priceChange:Math.round((price/current-1)*100),marginBefore:current-cost,marginAfter:price-cost,unitCost:cost,pendingOrders:pending}}
  function setPrice(state,key,price){var impact=pricingImpact(state,key,price);if(!impact.ok)return impact;impact.product.record.price=impact.price;
    // 定价意志持久化（2026-09-26 修复）：repriceProducts 每年按 basePrice×priceMultiplier×eraIndex 重挂售价——
    // 若手动改价不回写 multiplier，玩家定的价会在次年 reprice 时被旧 multiplier 覆盖（"改了价又弹回去"）。
    // 自研产品：multiplier = 新价 ÷ (basePrice×eraIndex 当年)；代理产品走 cost 基准（reprice 不覆盖代理，仅自研需回写）。
    if(impact.product.source==='own'){
      var band=window.OperationsGame&&OperationsGame.priceBand?OperationsGame.priceBand(state,impact.product.record.type):null,
          base=band?band.scaled:OperationsGame.types[impact.product.record.type].basePrice;
      if(base>0)impact.product.record.priceMultiplier=Math.round(impact.price/base*1000)/1000;
      impact.product.record.pricedYear=state.year;
    }
    return {ok:true,message:'产品售价已调整',impact:impact}}
  function deliveryPreview(state,id){ensure(state);var order=state.market.orders.find(function(x){return x.id===id&&(x.status==='open'||x.status==='overdue')}),product=order&&item(state,order.productKey);if(!order||!product)return {ok:false,message:'订单不存在或已处理'};var shortage=Math.max(0,order.qty-product.record.inventory),message=order.status==='overdue'?'订单已经逾期，需要先制定补救方案':shortage?'库存不足，还缺 '+shortage+' 件':'',after=Math.max(0,product.record.inventory-order.qty),risk=product.source==='own'?dealerRisk(state,product.id,after):{reserved:0,addedShortfall:0};return {ok:!message,message:message,order:order,product:product,inventoryBefore:product.record.inventory,inventoryAfter:after,shortage:shortage,dealerReserved:risk.reserved,dealerRiskIncrease:risk.addedShortfall,receivable:!!(window.CompanyGame&&CompanyGame.addReceivable),dueMonths:order.total>=100000?2:1,shareGain:1,relationGain:2}}
  function deliver(state,id){var p=deliveryPreview(state,id);if(!p.ok)return {ok:false,message:p.message};var order=p.order,product=p.product;product.record.inventory=p.inventoryAfter;product.record.sold=(product.record.sold||0)+order.qty;product.record.revenue=(product.record.revenue||0)+order.total;recordProductSale(state,product.record,order.qty,order.total);state.market.monthlyRevenue+=order.total;state.market.totalRevenue+=order.total;setPlayerShare(state,Math.min(60,state.market.share+p.shareGain));state.market.relations=Math.min(100,state.market.relations+p.relationGain);order.status='delivered';order.delivered=state.year+'年'+state.month+'月';state.market.deliveries.unshift(order);var deferred=p.receivable&&CompanyGame.addReceivable(state,{sourceId:order.id,customer:order.customer,amount:order.total,dueMonths:p.dueMonths,reliability:88+(state.market.relations%8)});if(!deferred)Cash.change(state, order.total, "产品销售");state.market.history.unshift({date:order.delivered,text:'交付'+order.customer+'订单，'+(deferred?'形成应收账款 ¥':'回款 ¥')+order.total.toLocaleString()});if(product.source==='own'&&product.record.defects>0&&(product.record.sold+state.months)%2===0)createTicket(state,product.record,order.customer,order);return {ok:true,message:'订单交付成功，'+(deferred?'应收账款 '+order.total.toLocaleString()+' 元':'回款 ¥'+order.total.toLocaleString())}}
  function quickOrderPreview(state,id){
    var delivery=deliveryPreview(state,id);
    if(!delivery.order)return {ok:false,message:delivery.message};
    var product=delivery.product,qty=Math.max(5,delivery.shortage),quote=product.source==='agency'&&delivery.shortage?restockPreview(state,product.id,qty):null,safetyCash=state.companyFinance&&state.companyFinance.safetyCash||0;
    var message=delivery.order.status!=='open'||delivery.order.monthsLeft<=0?'逾期订单需要先制定补救方案':!delivery.shortage?'库存已充足，可直接交付':!quote?'自研产品需要先排产，不能即时补货':quote.message;
    if(!message&&quote.cashAfter<safetyCash)message='补货后现金将低于安全线 '+safetyCash.toLocaleString()+' 元';
    return {ok:!message,message:message,order:delivery.order,product:product,shortage:delivery.shortage,qty:qty,quote:quote,safetyCash:safetyCash,inventoryAfter:quote?quote.inventoryAfter-delivery.order.qty:delivery.inventoryBefore,receivable:delivery.receivable,dueMonths:delivery.dueMonths};
  }
  function quickOrderFulfill(state,id){var q=quickOrderPreview(state,id);if(!q.ok)return q;var stocked=restock(state,q.product.id,q.qty);if(!stocked.ok)throw Error('快捷履约补货预览与执行不一致：'+stocked.message);var delivered=deliver(state,id);if(!delivered.ok)throw Error('快捷履约交付预览与执行不一致：'+delivered.message);return {ok:true,message:'已补货 '+q.qty+' 件并交付订单；'+delivered.message,preview:q}}
  function batchDeliveryPreview(state,ids){ensure(state);var requested=Array.from(new Set(Array.isArray(ids)?ids:[])),stock={},rows=[],invalid='';requested.forEach(function(id){var order=state.market.orders.find(function(x){return x.id===id&&(x.status==='open'||x.status==='overdue')}),product=order&&item(state,order.productKey);if(!order||!product){invalid=invalid||'所选订单不存在或已处理';return}if(order.status==='overdue'){invalid=invalid||'逾期订单需要先单独制定补救方案';return}if(!Object.prototype.hasOwnProperty.call(stock,order.productKey))stock[order.productKey]=product.record.inventory;var before=stock[order.productKey],after=before-order.qty,shortage=Math.max(0,-after),unitCost=product.source==='agency'?product.record.cost:OperationsGame.baseUnitCost(state,product.record);if(shortage)invalid=invalid||order.id+' 库存还缺 '+shortage+' 件';stock[order.productKey]=Math.max(0,after);rows.push({order:order,product:product,inventoryBefore:before,inventoryAfter:Math.max(0,after),shortage:shortage,cost:unitCost*order.qty})});var total=rows.reduce(function(sum,x){return sum+x.order.total},0),units=rows.reduce(function(sum,x){return sum+x.order.qty},0),cost=rows.reduce(function(sum,x){return sum+x.cost},0),dealerRiskIncrease=Object.keys(stock).reduce(function(n,key){var product=item(state,key);return n+(product&&product.source==='own'?dealerRisk(state,product.id,stock[key]).addedShortfall:0)},0),receivable=!!(window.CompanyGame&&CompanyGame.addReceivable),message=requested.length<2?'请至少选择 2 笔可交付订单':invalid;return {ok:!message,message:message,id:'SO-BATCH-'+state.year+String(state.month).padStart(2,'0')+'-'+(state.market.batchDeliveryHistory.length+1),rows:rows,count:rows.length,customers:new Set(rows.map(function(x){return x.order.customer})).size,units:units,total:total,cost:cost,profit:total-cost,dealerRiskIncrease:dealerRiskIncrease,receivable:receivable,cashBefore:state.cash,cashAfter:receivable?state.cash:state.cash+total,receivableAmount:receivable?total:0,relationsBefore:state.market.relations,relationsAfter:Math.min(100,state.market.relations+rows.length*2),shareBefore:state.market.share,shareAfter:Math.min(60,state.market.share+rows.length),repBefore:state.rep||0,repAfter:Math.min(100,(state.rep||0)+rows.length)}}
  function deliverBatch(state,ids){var q=batchDeliveryPreview(state,ids);if(!q.ok)return q;for(var i=0;i<q.rows.length;i++){var result=deliver(state,q.rows[i].order.id);if(!result.ok)return result}state.rep=q.repAfter;state.market.batchDeliveryHistory.unshift({id:q.id,date:state.year+'年'+state.month+'月',orders:q.rows.map(function(x){return x.order.id}),customers:q.customers,units:q.units,total:q.total,receivable:q.receivableAmount,profit:q.profit});state.market.history.unshift({date:state.year+'年'+state.month+'月',text:'完成批量交付 '+q.id+'，共 '+q.count+' 笔订单'});return {ok:true,message:'批量交付完成，'+q.count+' 笔订单已结算'+(q.receivable?'并形成应收账款':'并完成回款'),preview:q}}
  // 一键安全交付（2026-12-01）：自动挑选库存充足且不触碰经销履约风险的未逾期订单，
  // 跳过缺货/逾期/会触发经销断供的订单，避免玩家每月末逐笔重复点击。
  function safeDeliveryPreview(state){
    ensure(state);
    var open=state.market.orders.filter(function(o){return o.status==='open'}).slice().sort(function(a,b){return (a.monthsLeft-b.monthsLeft)||(b.total-a.total)});
    var stock={},ids=[],units=0,total=0,skipped=0;
    open.forEach(function(order){
      var product=item(state,order.productKey);
      if(!product){skipped++;return}
      if(!Object.prototype.hasOwnProperty.call(stock,order.productKey))stock[order.productKey]=product.record.inventory;
      var before=stock[order.productKey];
      if(before<order.qty){skipped++;return}
      var after=before-order.qty;
      var risk=product.source==='own'?dealerRisk(state,product.id,after):{addedShortfall:0};
      if(risk.addedShortfall>0){skipped++;return}
      stock[order.productKey]=after;
      ids.push(order.id);units+=order.qty;total+=order.total;
    });
    return {ok:ids.length>0,ids:ids,count:ids.length,units:units,total:total,skipped:skipped,receivable:!!(window.CompanyGame&&CompanyGame.addReceivable)};
  }
  function deliverAllSafe(state){
    var plan=safeDeliveryPreview(state);
    if(!plan.ok)return {ok:false,count:0,message:'当前没有可安全交付的订单（缺货、逾期或经销风险单已跳过）'};
    if(plan.count===1){
      var single=deliver(state,plan.ids[0]);
      if(single.ok)state.rep=Math.min(100,(state.rep||0)+1);
      return Object.assign({count:single.ok?1:0,ids:plan.ids,total:plan.total,skipped:plan.skipped},single);
    }
    var batch=deliverBatch(state,plan.ids);
    return Object.assign({count:batch.ok?plan.count:0,ids:plan.ids,total:plan.total,skipped:plan.skipped},batch);
  }
  // 一键补货并交付（2026-12-01）：针对未逾期客户订单，汇总代理品缺口并按最低 5 件/上限 500 件聚合采购，
  // 严格遵守现金安全线、合同状态与 NPC 供货库存；自研缺货单、逾期单与会触碰经销断供风险的单自动跳过并在预览说明。
  function restockAndDeliverPlan(state){
    ensure(state);
    var orders=state.market.orders.filter(function(o){return o.status==='open'||o.status==='overdue'});
    var open=orders.filter(function(o){return o.status==='open'}).slice().sort(function(a,b){return (a.monthsLeft-b.monthsLeft)||(b.total-a.total)});
    var overdue=orders.filter(function(o){return o.status==='overdue'});
    var safetyCash=(state.companyFinance&&state.companyFinance.safetyCash)||0;
    var cash=state.cash,stock={},buyQty={},buyCost={},buyMeta={};
    var orderRows=[],skipped=[],shortAgencyOrders=0;
    overdue.forEach(function(o){skipped.push({order:o,reason:'订单已逾期，需单独制定补救方案'})});
    open.forEach(function(order){
      var product=item(state,order.productKey);
      if(!product){skipped.push({order:order,reason:'产品记录不存在'});return}
      if(!Object.prototype.hasOwnProperty.call(stock,order.productKey))stock[order.productKey]=product.record.inventory;
      var avail=stock[order.productKey];
      if(avail>=order.qty){
        var after=avail-order.qty;
        var risk=product.source==='own'?dealerRisk(state,product.id,after):{addedShortfall:0};
        if(risk.addedShortfall>0){skipped.push({order:order,reason:'交付会新增经销断供缺口 '+risk.addedShortfall+' 件'});return}
        stock[order.productKey]=after;
        orderRows.push({order:order,product:product,needsRestock:false,shortage:0});
        return;
      }
      var shortage=order.qty-avail;
      if(product.source!=='agency'){skipped.push({order:order,reason:'自研产品缺货 '+shortage+' 件，需先排产或代工'});return}
      shortAgencyOrders++;
      if(order.monthsLeft<=0){skipped.push({order:order,reason:'本月到期且缺货，请使用逾期补救方案'});return}
      var prevBuy=buyQty[product.id]||0,prevCost=buyCost[product.id]||0;
      var nextBuy=Math.max(5,prevBuy+shortage);
      var q=restockPreview(state,product.id,nextBuy);
      if(!q.ok){skipped.push({order:order,reason:q.message});return}
      var addedCost=q.total-prevCost;
      if(cash<addedCost){skipped.push({order:order,reason:'现金不足，无法补货'});return}
      if(cash-addedCost<safetyCash){skipped.push({order:order,reason:'补货后现金低于安全线 ¥'+safetyCash.toLocaleString()});return}
      cash-=addedCost;
      buyQty[product.id]=nextBuy;buyCost[product.id]=q.total;
      buyMeta[product.id]={agencyId:product.id,name:product.name,qty:nextBuy,cost:q.total,inventoryBefore:product.record.inventory};
      stock[order.productKey]=avail+(nextBuy-prevBuy)-order.qty;
      orderRows.push({order:order,product:product,needsRestock:true,shortage:shortage});
    });
    var restocks=Object.keys(buyMeta).map(function(id){
      var m=buyMeta[id];
      return Object.assign({},m,{inventoryAfter:stock['a:'+id]});
    });
    var restockUnits=restocks.reduce(function(n,r){return n+r.qty},0);
    var restockCost=restocks.reduce(function(n,r){return n+r.cost},0);
    var orderIds=orderRows.map(function(r){return r.order.id});
    var units=orderRows.reduce(function(n,r){return n+r.order.qty},0);
    var total=orderRows.reduce(function(n,r){return n+r.order.total},0);
    var ok=orderIds.length>0&&restocks.length>0;
    var message=ok?'':shortAgencyOrders?'缺货代理订单暂不满足补货条件（现金安全线、合同状态或供货库存受限）':'当前没有需要补货的未逾期代理订单';
    return {
      ok:ok,message:message,shortAgencyOrders:shortAgencyOrders,
      restocks:restocks,restockUnits:restockUnits,restockCost:restockCost,
      orderIds:orderIds,orders:orderRows,count:orderIds.length,units:units,total:total,
      skipped:skipped,cashBefore:state.cash,cashAfter:state.cash-restockCost,safetyCash:safetyCash,
      receivable:!!(window.CompanyGame&&CompanyGame.addReceivable)
    };
  }
  function restockAndDeliverAll(state){
    var plan=restockAndDeliverPlan(state);
    if(!plan.ok)return {ok:false,count:0,restockUnits:0,restockCost:0,message:plan.message,plan:plan};
    for(var i=0;i<plan.restocks.length;i++){
      var r=plan.restocks[i],stocked=restock(state,r.agencyId,r.qty);
      if(!stocked.ok)throw Error('一键补货并交付预览与执行不一致（补货）：'+stocked.message);
    }
    var delivered;
    if(plan.orderIds.length===1){
      delivered=deliver(state,plan.orderIds[0]);
      if(!delivered.ok)throw Error('一键补货并交付预览与执行不一致（交付）：'+delivered.message);
      state.rep=Math.min(100,(state.rep||0)+1);
    }else{
      delivered=deliverBatch(state,plan.orderIds);
      if(!delivered.ok)throw Error('一键补货并交付预览与执行不一致（批量交付）：'+delivered.message);
    }
    return {
      ok:true,count:plan.count,ids:plan.orderIds,restockCount:plan.restocks.length,
      restockUnits:plan.restockUnits,restockCost:plan.restockCost,total:plan.total,
      skipped:plan.skipped.length,plan:plan,
      message:'已自动补货 '+plan.restockUnits+' 件（支出 ¥'+plan.restockCost.toLocaleString()+'），并交付 '+plan.count+' 笔订单'+(plan.receivable?'（形成应收 ¥':'（回款 ¥')+plan.total.toLocaleString()+'）'
    };
  }
  // 紧急采购的 NPC 库存约束（纯读；2026-11-30 修复审查 P2）。
  // 旧实现只查「是否退出供货市场」与现金，不查对方实际库存——代理品的紧急采购可以让库存凭空出现。
  // 与 restockPreview 同口径：NPC 代理产品（npcReleaseId）的可供货量 = 对方 released 记录的 inventory。
  function urgentNpcRelease(state,record){if(!record||!record.npcReleaseId)return null;var rel=(state.market.npcReleases||[]).find(function(r){return r.id===record.npcReleaseId});return rel&&rel.status==='released'?rel:null}
  function npcStockBlock(state,record,shortage){var rel=urgentNpcRelease(state,record);return rel&&shortage>rel.inventory?'对方当前仅有 '+rel.inventory+' 件可供货，无法紧急采购这么多；请协商或取消订单':''}
  function orderRecoveryPreview(state,id,action){ensure(state);var order=state.market.orders.find(function(x){return x.id===id&&(x.status==='open'||x.status==='overdue')}),product=order&&item(state,order.productKey),plans={urgent:{name:'紧急采购',relation:1,rep:1,status:'待履约'},negotiate:{name:'协商延期',relation:-2,rep:0,status:'延期履约'},cancel:{name:'取消订单',relation:-8,rep:-2,status:'已取消'}},plan=plans[action];if(!order||!product||!plan)return {ok:false,message:'订单或补救方案不存在'};var shortage=Math.max(0,order.qty-product.record.inventory),unitCost=product.source==='agency'?product.record.cost:OperationsGame.baseUnitCost(state,product.record),cost=action==='urgent'?Math.ceil(shortage*unitCost*1.1):action==='negotiate'?800:Math.max(2000,Math.round(order.total*.05/100)*100),safetyCash=state.companyFinance&&state.companyFinance.safetyCash||0,cashAfter=state.cash-cost,atRisk=order.status==='overdue'||order.monthsLeft<=0,message=!atRisk?'订单仍有正常交付时间，无需启动逾期补救':action==='urgent'&&!shortage?'库存已经充足，可直接交付或协商延期':action==='urgent'&&product.source==='agency'&&(agencyUnavailable(state,product.record)||agencyExpired(state,product.record))?'该产品已退出供货市场，无法紧急采购；请协商或取消订单':action==='urgent'&&npcStockBlock(state,product.record,shortage)?npcStockBlock(state,product.record,shortage):state.cash<cost?'现金不足，无法执行该补救方案':action==='urgent'&&cashAfter<safetyCash?'执行后现金将低于安全线 '+safetyCash.toLocaleString()+' 元':'';return {ok:!message,message:message,action:action,name:plan.name,order:order,product:product,shortage:shortage,unitCost:unitCost,cost:cost,cashBefore:state.cash,cashAfter:cashAfter,safetyCash:safetyCash,inventoryBefore:product.record.inventory,inventoryAfter:product.record.inventory+(action==='urgent'?shortage:0),relationBefore:state.market.relations,relationAfter:Math.max(-20,Math.min(100,state.market.relations+plan.relation)),relationDelta:plan.relation,repBefore:state.rep||0,repAfter:Math.max(0,Math.min(100,(state.rep||0)+plan.rep)),repDelta:plan.rep,statusAfter:plan.status,monthsAfter:action==='negotiate'?1:0}}
  function resolveOrderRecovery(state,id,action){var q=orderRecoveryPreview(state,id,action);if(!q.ok)return q;Cash.change(state, (q.cashAfter)-state.cash, "订单补救");state.market.relations=q.relationAfter;state.rep=q.repAfter;if(action==='urgent'){q.product.record.inventory=q.inventoryAfter;var _rel=urgentNpcRelease(state,q.product.record);if(_rel){_rel.inventory=Math.max(0,_rel.inventory-q.shortage);_rel.inventoryCost=Math.max(0,(Number(_rel.inventoryCost)||0)-Math.round(q.shortage*(q.unitCost||0)))}q.order.status='open';q.order.monthsLeft=0}else if(action==='negotiate'){q.order.status='open';q.order.monthsLeft=1}else q.order.status='cancelled';q.order.recovery={date:state.year+'年'+state.month+'月',action:q.name,cost:q.cost};state.market.history.unshift({date:q.order.recovery.date,text:q.order.customer+'订单：'+q.name+'，支出 '+q.cost.toLocaleString()+' 元'});q.message=q.name+'已执行'+(action==='urgent'?'，库存已补齐，请确认交付':action==='negotiate'?'，交付期限延长 1 个月':'，订单已关闭');return q}
// ── 广告系统 2.0（2026-09-27 全面优化）──────────────────────────
  // 旧实现四个结构性缺陷（全部有实证）：
  // ① 渠道 risk（较低/中等/较高）只是文案，从不参与结算——电视购物标"风险较高"却零风险；
  // ② channel.conversion 只影响线索数，商机转化率固定 .22/.13——"高转化渠道"名不副实；
  // ③ 渠道与产品类型零适配——给游戏机投行业报刊和投直播带货效果一样；
  // ④ 广告结束效果即刻清零，连投无递减，boost/optimize 费用不随年代通胀。
  // 数值纪律：所有波动走 Random.seeded（只读、同存档同 key 同值，preview=execute 铁律不破）。
  // 渠道风险落地：riskBand → 效果波动半宽 ±8% / ±15% / ±25%（预览给区间，结算取真实值）。
  var CAMPAIGN_RISK_SWING={low:.08,mid:.15,high:.25};
  function campaignRiskSwing(channelPlan){
    if(channelPlan&&channelPlan.riskBand)return CAMPAIGN_RISK_SWING[channelPlan.riskBand]||0;
    var risk=channelPlan&&channelPlan.risk;
    return risk==='较高'?.25:risk==='中等'?.15:risk==='较低'?.08:0;
  }
  // 渠道×产品类型适配（纯读系数）：'-'=0.8 明显错配 / '='=1.0 中性 / '+'=1.2 顺风。
  // 代理产品（无 type 字段）恒 1.0；company/reputation/recruit 目标恒 1（企业形象吃覆盖面不吃品类匹配）。
  var CAMPAIGN_CHANNEL_FIT={
    newspaper:{software:'+', 'hardware-pc':'=', 'hardware-game':'-', 'game-pc':'+', 'game-gameconsole':'-'},
    street:   {software:'-', 'hardware-pc':'+', 'hardware-game':'+', 'game-pc':'=', 'game-gameconsole':'+'},
    expo:     {software:'+', 'hardware-pc':'+', 'hardware-game':'+', 'game-pc':'+', 'game-gameconsole':'+'},
    radio:    {software:'=', 'hardware-pc':'=', 'hardware-game':'=', 'game-pc':'=', 'game-gameconsole':'-'},
    tvshop:   {software:'-', 'hardware-pc':'+', 'hardware-game':'=', 'game-pc':'=', 'game-gameconsole':'='},
    portal:   {software:'+', 'hardware-pc':'=', 'hardware-game':'-', 'game-pc':'+', 'game-gameconsole':'-'},
    search:   {software:'+', 'hardware-pc':'+', 'hardware-game':'=', 'game-pc':'+', 'game-gameconsole':'='},
    tv:       {software:'=', 'hardware-pc':'+', 'hardware-game':'+', 'game-pc':'+', 'game-gameconsole':'+'},
    pager:    {software:'+', 'hardware-pc':'+', 'hardware-game':'=', 'game-pc':'-', 'game-gameconsole':'-'},
    sms:      {software:'-', 'hardware-pc':'+', 'hardware-game':'=', 'game-pc':'=', 'game-gameconsole':'='},
    forum:    {software:'+', 'hardware-pc':'=', 'hardware-game':'=', 'game-pc':'+', 'game-gameconsole':'='},
    blog:     {software:'+', 'hardware-pc':'=', 'hardware-game':'=', 'game-pc':'=', 'game-gameconsole':'='},
    wechat:   {software:'+', 'hardware-pc':'=', 'hardware-game':'+', 'game-pc':'+', 'game-gameconsole':'+'},
    feed:     {software:'=', 'hardware-pc':'=', 'hardware-game':'=', 'game-pc':'+', 'game-gameconsole':'+'},
    live:     {software:'-', 'hardware-pc':'-', 'hardware-game':'=', 'game-pc':'+', 'game-gameconsole':'+'}
  };
  var CAMPAIGN_FIT_MULT={'-':.8,'=':1,'+':1.2};
  function campaignChannelFit(target,product,channel){
    if(target!=='product'||!product)return 1;
    var type=product.record&&product.record.type;
    if(!type)return 1;
    var mark=(CAMPAIGN_CHANNEL_FIT[channel]||{})[type];
    return CAMPAIGN_FIT_MULT[mark]||1;
  }
  // 高频投放递减：近 12 个月同渠道投放完成次数 ×4%，上限 -20%——老观众看腻了。
  var CAMPAIGN_FATIGUE_STEP=.04,CAMPAIGN_FATIGUE_MAX=.2;
  function campaignFatigue(state,channel){
    var m=state.market||{};
    var recent=(m.campaigns||[]).filter(function(c){return c.channel===channel&&Number.isFinite(c.startedMonths)&&state.months-c.startedMonths<=12&&state.months-c.startedMonths>=0}).length;
    return Math.min(CAMPAIGN_FATIGUE_MAX,recent*CAMPAIGN_FATIGUE_STEP);
  }
  // 基准商机转化率：product 目标 .22 × 渠道 conversion（0.65~1.35），其他目标恒 .13。
  function campaignBaseRate(target,channelPlan){return target==='product'?.26*(channelPlan?channelPlan.conversion:1):.13}
  function campaignSales(state,leads,target,product,channelPlan,fit){
    var rate=campaignBaseRate(target,channelPlan)*(fit||1);
    return Math.max(1,Math.round(leads*rate*(target==='product'?priceDemand(state,product.record,product.price):1)))
  }
  // 预览/结算共用核心推算（两端口径一致）：expect 模式用期望值（swing=1），
  // settle 模式乘 seeded 波动（同存档同活动同月份恒定，无 Math.random）。
  function campaignCompute(state,mode,target,product,channelPlan,periodBudget,efficiency,fit,fatigue,cid,monthOffset){
    var impressions=Math.round(periodBudget/10*channelPlan.reach*(efficiency||100)/100),
        damp=1-(fatigue||0),
        leadsRaw=Math.max(1,Math.round(impressions*(.06+state.market.awareness/4000)*channelPlan.conversion*damp)),
        swing=1;
    if(mode==='settle'){
      var sw=campaignRiskSwing(channelPlan);
      if(sw>0&&cid){
        var draw=(Random.seeded(state,'campaignSwing|'+cid+'|'+(monthOffset||0),1000)/1000)*2*sw-sw;
        swing=Math.max(.25,1+draw);
      }
    }
    var leads=Math.max(1,Math.round(leadsRaw*swing)),
        sales=campaignSales(state,leads,target,product,channelPlan,fit),
        awareness=Math.max(1,Math.round(periodBudget/10000*channelPlan.reach*(target==='company'?2:1)*damp));
    return {impressions:impressions,leads:leads,sales:sales,awareness:awareness,swing:swing}
  }
  function campaignPreview(state,target,productKey,channel,budget){ensure(state);var amount=Math.floor(Number(budget)),targetPlan=campaignTargets[target],channelPlan=campaignChannels[channel],product=productKey&&item(state,productKey);if(!targetPlan||!channelPlan)return {ok:false,message:'请选择有效的投放目标与渠道'};if(channelPlan.fromYear&&state.year<channelPlan.fromYear)return {ok:false,message:channelPlan.name+' '+channelPlan.fromYear+' 年后开放'};if(channelPlan.toYear&&state.year>=channelPlan.toYear)return {ok:false,message:channelPlan.name+'已于 '+channelPlan.toYear+' 年退出市场（时代渠道下架），请选择当代渠道'};if(target==='product'&&(!product||product.status==='retired'||product.status==='phaseout'))return {ok:false,message:'特定产品投放需要选择仍可接新单的产品'};if(target==='product'&&product&&((product.record||{}).inventory||0)<=0)return {ok:false,message:'《'+product.record.name+'》当前库存为 0，广告带来的订单会逾期；请先备货再投放'};if(target==='product'&&product&&((product.record||{}).inventory||0)<30)return {ok:false,message:'《'+product.record.name+'》库存仅 '+product.record.inventory+' 件，低于建议备货 30 件；库存不足时归因订单将逾期'};if([10000,30000,60000].indexOf(amount)<0)return {ok:false,message:'广告预算仅支持 1万、3万或6万元'};if(state.market.activeCampaign)return {ok:false,message:'已有广告活动正在进行'};if(state.market.lastCampaignMonth===state.months)return {ok:false,message:'本月已经发起过广告活动'};if(state.cash<amount)return {ok:false,message:'现金不足，无法支付广告预算'};
    var fit=campaignChannelFit(target,product,channel),fatigue=campaignFatigue(state,channel),
        expect=campaignCompute(state,'expect',target,product,channelPlan,amount/2,100,fit,fatigue),
        sw=campaignRiskSwing(channelPlan);
    var impressions=expect.impressions,leads=expect.leads,sales=expect.sales,awareness=expect.awareness;
    // ROI 提示（2026-09-25）：早期低客单价产品投广告几乎必亏（¥80 产品月投 3 万回款 ~¥2400，ROI 8%），
    // 但公式不告诉玩家。预览直接给出预计订单收入与回收率，让"什么时候该投"成为可读决策。
  var estOrderQty=target==='product'&&product?Math.max(5,Math.min(30,Math.ceil(sales/5)*5)):0,estOrderRevenue=target==='product'&&product?estOrderQty*product.price:0,roi=Math.round(estOrderRevenue/Math.max(1,amount)*100),roiNote=estOrderRevenue?(roi>=80?'预计订单收入 '+Math.round(estOrderRevenue).toLocaleString()+' 元（回收 '+roi+'%），客单价高时可获利':(roi>=30?'预计订单收入 '+Math.round(estOrderRevenue).toLocaleString()+' 元（回收 '+roi+'%），主要价值在长期知名度':'预计订单收入仅 '+Math.round(estOrderRevenue).toLocaleString()+' 元（回收 '+roi+'%），当前客单价下明显亏损，建议先提升产品价值再投放')):'';
  // 2026-09-27 P2：ROI 提示联动 fit/fatigue/swing。期望值口径在错配/疲劳/风险渠道下
  // 会系统性高报——用悲观档（salesLow）重算一版回收率，与期望差 ≥10pp 时明说，
  // 让"什么时候该投"的决策信息与 2.0 系数的真实力度一致。
  if(estOrderRevenue&&(fit<1||fatigue>0||sw>0)){
    // 用商机比例推悲观回收（连续值，不被订单 5 件粒度吞掉——qty 重算在小数字场景永不触发）
    var lowRoi=Math.round(roi*(1-sw)*(fit<1?fit:1)*(1-fatigue));
    // 触发条件双闸：悲观档跌到期望的 70% 以下、且绝对值已低于 80%（高回收场景波动不构成决策风险）
    if(lowRoi<roi*.75&&lowRoi<80)roiNote+='；悲观估计（错配/疲劳/渠道波动叠加）回收约 '+lowRoi+'%，请按最坏情况预留资金';
  }
  return {ok:true,target:target,productKey:target==='product'?productKey:'',productName:target==='product'?product.name:targetPlan.name,channel:channel,budget:amount,impressions:impressions,leads:leads,sales:sales,awareness:awareness,conversion:Math.round(sales/Math.max(1,leads)*1000)/10,risk:channelPlan.risk,fit:fit,fatigue:Math.round(fatigue*1000)/1000,swingHalf:sw,leadsLow:Math.max(1,Math.round(leads*(1-sw))),leadsHigh:Math.round(leads*(1+sw)),salesLow:Math.max(1,Math.round(sales*(1-sw))),salesHigh:Math.max(1,Math.round(sales*(1+sw))),fitNote:fit>1?'该渠道与此产品类型顺风（效果 +20%）':fit<1?'该渠道与此产品类型错配（效果 -20%）':'渠道与产品类型中性匹配',fatigueNote:fatigue>0?'近 12 个月在同渠道已投放多次，本次效果 -'+Math.round(fatigue*100)+'%':'',estOrderQty:estOrderQty,estOrderRevenue:estOrderRevenue,roi:roi,roiNote:roiNote};
  }
  function startCampaign(state,target,productKey,channel,budget){var preview=campaignPreview(state,target,productKey,channel,budget);if(!preview.ok)return preview;var m=state.market;Cash.change(state, -((preview.budget)), "广告");m.campaignSeq++;m.lastCampaignMonth=state.months;m.activeCampaign={id:'AD-'+(state.months+1)+'-'+m.campaignSeq,target:preview.target,targetName:campaignTargets[preview.target].name,productKey:preview.productKey,productName:preview.productName,channel:preview.channel,channelName:campaignChannels[preview.channel].name,budget:preview.budget,spent:0,creativeCost:0,monthsLeft:2,totalMonths:2,impressions:0,leads:0,sales:0,awareness:0,efficiency:100,status:'active',boosted:false,optimized:false,attributedOrders:[],started:state.year+'年'+state.month+'月',startedMonths:state.months,fit:preview.fit,fatigue:preview.fatigue};m.history.unshift({date:state.year+'年'+state.month+'月',text:'发起'+m.activeCampaign.targetName+'广告活动 '+m.activeCampaign.id});return {ok:true,message:'广告活动已启动，将持续 2 个月'}}
  // boost / optimize 费用挂年代指数（与 eraAmount 同口径，向上取整到 100 元）：晚期加码不再吃通胀免费午餐。
  function campaignActionCost(state,action){var base=action==='boost'?10000:5000;return Math.max(base,Math.ceil(base*(window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(state.year):1)/100)*100)}
  function campaignActionPreview(state,action){ensure(state);var c=state.market.activeCampaign,plans={boost:{name:'追加预算',cost:campaignActionCost(state,'boost'),effect:'活动效率 +8%'+(c&&c.monthsLeft===1?'（仅剩 1 个月，追加资金本月集中投放）':'，追加资金按剩余 '+((c&&c.monthsLeft)||2)+' 个月分摊')},optimize:{name:'优化素材',cost:campaignActionCost(state,'optimize'),effect:'转化效率 +15%'},stop:{name:'立即停止',cost:0,effect:'停止后续投放'}},plan=plans[action],product=c&&c.target==='product'&&item(state,c.productKey),blocked=c&&c.target==='product'&&(!product||product.status==='phaseout'||product.status==='retired'),message=!c?'当前没有进行中的广告活动':!plan?'广告调整方案不存在':action==='boost'&&c.boosted?'本次活动已经追加过预算':action==='optimize'&&c.optimized?'本次活动已经优化过素材':action!=='stop'&&blocked?'目标产品已停止接单，请停止活动':state.cash<plan.cost?'现金不足，还缺 '+(plan.cost-state.cash).toLocaleString()+' 元':'';return {ok:!message,message:message,action:action,name:plan&&plan.name,cost:plan&&plan.cost||0,effect:plan&&plan.effect,campaign:c,cashBefore:state.cash,cashAfter:state.cash-(plan&&plan.cost||0)}}
  function campaignAction(state,action){var q=campaignActionPreview(state,action);if(!q.ok)return {ok:false,message:q.message};var c=q.campaign;if(action==='boost'){Cash.change(state, (q.cashAfter)-state.cash, "广告");c.budget+=q.cost;c.boosted=true;c.efficiency+=8;return {ok:true,message:'已追加 '+q.cost.toLocaleString()+' 元预算，活动效率提升'}}if(action==='optimize'){Cash.change(state, (q.cashAfter)-state.cash, "广告");c.creativeCost+=q.cost;c.optimized=true;c.efficiency+=15;return {ok:true,message:'广告素材已优化，转化效率 +15%'}}c.status='stopped';c.ended=state.year+'年'+state.month+'月';c.endedMonths=state.months;state.market.campaigns.unshift(c);state.market.campaignResultQueue.push(c.id);state.market.activeCampaign=null;return {ok:true,message:'广告活动已停止，已投入费用不退回'}}
  // ── 广告余温（2026-09-27）：广告结束后效果不清零 ──
  // 结束后 3 个月内，该产品需求保留投放期商机的 60% / 30% / 10%（线性衰减，上限 +50%）——
  // 广告买来的是"记忆"，不只是当月订单。纯读派生，不写状态。
  var CAMPAIGN_WARMUP_MONTHS=3,CAMPAIGN_WARMUP_KEEP=[.6,.3,.1];
  function campaignWarmupFactor(state,record){
    var m=state.market;
    if(!m||!Array.isArray(m.campaigns)||!record||!record.id)return 1;
    var best=1;
    for(var i=0;i<Math.min(m.campaigns.length,12);i++){
      var c=m.campaigns[i];
      if(c.target!=='product'||c.productKey!=='o:'+record.id||!Number.isFinite(c.endedMonths))continue;
      var since=state.months-c.endedMonths;
      if(since<0||since>=CAMPAIGN_WARMUP_MONTHS)continue;
      var boost=((c.sales||0)/50)*CAMPAIGN_WARMUP_KEEP[since];
      best=Math.max(best,1+boost);
    }
    return Math.min(1.5,Math.round(best*1000)/1000);
  }
  function settleCampaign(state,notices){var m=state.market,c=m.activeCampaign;if(!c)return;var channel=campaignChannels[c.channel],product=c.target==='product'&&item(state,c.productKey),periodBudget=Math.max(1,Math.round((c.budget-c.spent)/Math.max(1,c.monthsLeft))),out=campaignCompute(state,'settle',c.target,product,channel,periodBudget,c.efficiency,c.fit||campaignChannelFit(c.target,product,c.channel),c.fatigue||0,c.id,c.totalMonths-c.monthsLeft),impressions=out.impressions,leads=out.leads,sales=c.target==='product'&&(!product||product.status==='phaseout'||product.status==='retired')?0:out.sales,awareness=out.awareness;c.spent=Math.min(c.budget,c.spent+periodBudget);c.impressions+=impressions;c.leads+=leads;c.sales+=sales;c.awareness+=awareness;c.monthsLeft--;m.awareness=Math.min(100,m.awareness+awareness);if(c.target==='reputation'){m.relations=Math.min(100,m.relations+1);setPlayerShare(state,Math.min(60,m.share+1))}if(c.target==='recruit')m.recruitBoostNextCycle=1;if(c.target==='product'&&!sales)notices.push('《'+c.productName+'》已停止新单，广告不再转化订单');if(product&&sales){var qty=Math.max(5,Math.min(30,Math.ceil(sales/5)*5)),order={id:'SO-AD-'+(state.months+1)+'-'+(m.orders.length+1),customer:customers[(state.months+c.sales)%customers.length],productKey:product.key,productName:product.name,qty:qty,unitPrice:product.price,total:product.price*qty,monthsLeft:2,status:'open',campaignId:c.id};m.orders.unshift(order);c.attributedOrders.unshift(order.id)}notices.push(c.id+' 投放产生 '+impressions.toLocaleString()+' 次曝光、'+leads+' 条线索'+(out.swing!==1?'（渠道波动 ×'+(Math.round(out.swing*100)/100)+'）':''));if(c.monthsLeft<=0){c.status='completed';c.ended=state.year+'年'+state.month+'月';c.endedMonths=state.months;m.campaigns.unshift(c);m.campaignResultQueue.push(c.id);m.activeCampaign=null;notices.push(c.id+' 广告活动完成，累计形成 '+c.sales+' 条商机'+(c.target==='product'&&c.sales>0?'，结束后 3 个月内该产品仍有需求余温':''))}}
  function campaign(state){return startCampaign(state,'company','','newspaper',10000)}

  function respond(state,strategy){ensure(state);var event=state.market.event;if(!event||event.resolved)return {ok:false,message:'当前没有待处理竞争事件'};if(strategy==='ads'){if(state.cash<8000)return {ok:false,message:'现金不足，无法投放广告'};Cash.change(state, -((8000)), "竞争应对");state.market.awareness=Math.min(100,state.market.awareness+10);setPlayerShare(state,Math.min(60,state.market.share+2))}else if(strategy==='price'){
    // 2026-11-30 修复审查 P1-A1：旧写法 catalog(state).forEach(p=>p.record.price=…) 必抛 TypeError——
    // catalog() 返回项只有 key/id/source/name/price/inventory/status，没有 record。三选一里这个选项点了必崩，
    // 异常被 runAction 吞掉后玩家只看到「操作失败，已恢复经营进度」，事件卡死无法以降价解决。
    // 修法：用 item(state,p.key).record 取真实记录；自研品回写 priceMultiplier/pricedYear（同 setPrice），
    // 否则次年 repriceProducts 会把这次降价弹回去。代理品不回写（reprice 不覆盖代理，走 cost 基准）。
    var cut=0;
    catalog(state).forEach(function(entry){
      var product=item(state,entry.key),record=product&&product.record;if(!record||!Number.isFinite(record.price)||record.price<=0)return;
      var next=Math.max(1,Math.round(record.price*.92));
      // 代理品售价不得低于进货成本（否则每卖一件都在亏现金）
      if(product.source==='agency'&&Number.isFinite(record.cost))next=Math.max(next,Math.round(record.cost));
      if(next>=record.price)return;
      record.price=next;cut++;
      if(product.source==='own'){
        var band=window.OperationsGame&&OperationsGame.priceBand?OperationsGame.priceBand(state,record.type):null,base=band?band.scaled:(window.OperationsGame&&OperationsGame.types[record.type]?OperationsGame.types[record.type].basePrice:0);
        if(base>0)record.priceMultiplier=Math.round(next/base*1000)/1000;
        record.pricedYear=state.year;
      }
    });
    if(!cut)return {ok:false,message:'当前没有可降价的在售产品，请选择其他应对方式'};
    setPlayerShare(state,Math.min(60,state.market.share+2));
  }else if(strategy!=='hold')return {ok:false,message:'竞争策略不存在'};event.resolved=true;event.strategy=strategy;return {ok:true,message:strategy==='ads'?'差异化广告已投放':strategy==='price'?'已执行阶段性降价':'保持价格，继续观察市场'}}
  function ownProduct(state,id){return (((state.operations||{}).products)||[]).find(function(p){return p.id===id})}
function recordProductSale(state,record,qty,revenue){if(!record||!qty)return;var rows=record.salesHistory||(record.salesHistory=[]),date=state.year+'年'+state.month+'月',row=rows.find(function(x){return x.date===date});if(row){row.qty+=qty;row.revenue+=revenue}else rows.unshift({date:date,qty:qty,revenue:revenue});record.salesHistory=rows.slice(0,24)}
  function inventoryPlan(state,key){ensure(state);var product=item(state,key);if(!product)return null;var record=product.record,sales=(record.salesHistory||[]).slice(0,6).reverse(),actual=sales.length?Math.round(sales.reduce(function(n,x){return n+x.qty},0)/sales.length):0,pressure=state.market.npcLaunchPressureMonths>0?Math.max(.7,1-(state.market.npcLaunchPressure||0)/100):1,baseline=Math.max(5,Math.round((Math.max(4,state.market.share)+state.market.awareness)/2*productDemand(state,record)*pressure)),forecast=Math.max(5,Math.round(actual?actual*.7+baseline*.3:baseline)),safetyStock=Math.ceil(forecast*.75/5)*5,reorderPoint=Math.ceil(forecast*1.5/5)*5,targetStock=Math.ceil(forecast*2/5)*5,unitCost=product.source==='agency'?record.cost:OperationsGame.baseUnitCost(state,record),openOrders=state.market.orders.filter(function(x){return x.productKey===key&&(x.status==='open'||x.status==='overdue')}),openQty=openOrders.reduce(function(n,x){return n+x.qty},0),dealerQty=dealerCommitment(state,product),committed=openQty+dealerQty,commitmentShortfall=Math.max(0,committed-record.inventory),freeStock=Math.max(0,record.inventory-committed),gap=Math.max(0,openQty+Math.max(targetStock,dealerQty)-record.inventory),recommended=gap?(product.source==='agency'?Math.min(500,Math.ceil(Math.max(5,gap)/5)*5):Math.min((state.operations&&state.operations.capacity)||300,Math.ceil(Math.max(10,gap)/10)*10)):0,coverage=Math.round(record.inventory/forecast*10)/10;return {product:product,record:record,sales:sales,actualAverage:actual,forecast:forecast,safetyStock:safetyStock,reorderPoint:reorderPoint,targetStock:targetStock,recommended:recommended,unitCost:unitCost,estimatedCost:recommended*unitCost,cashAfter:state.cash-recommended*unitCost,coverage:coverage,openOrders:openOrders.length,openQty:openQty,dealerQty:dealerQty,committed:committed,freeStock:freeStock,commitmentShortfall:commitmentShortfall,status:commitmentShortfall?'履约缺口':record.inventory<safetyStock?'紧急补货':record.inventory<reorderPoint?'库存偏低':'库存健康'}}
  function autoRestockPlan(state){ensure(state);var finance=state.companyFinance||{},payables=((state.operations||{}).orders||[]).filter(function(x){return x.status==='payment_due'||x.balance>0&&x.monthsLeft<=0&&x.status!=='exception'}).reduce(function(n,x){return n+(x.balance||0)},0),fixed=window.CompanyGame?CompanyGame.forecast(state).outgoing:(window.TalentGame?TalentGame.payroll(state):0)+(finance.loan?finance.loan.nextPayment:0)+payables,storeRentAmt=state.market.store.strategy==='pause'||state.market.store.rentCreditMonths>0?0:storeRent(state.market.store.level, state.year),research=window.OperationsGame&&OperationsGame.researchMonthlyQuote?OperationsGame.researchMonthlyQuote(state).total:0,reserve=(finance.safetyCash||0)+fixed+storeRentAmt+research,budget=Math.max(0,state.cash-reserve),rows=[],skipped=[];state.market.agencies.map(function(a){return inventoryPlan(state,'a:'+a.id)}).filter(function(p){return p&&p.recommended>0}).sort(function(a,b){return b.commitmentShortfall-a.commitmentShortfall||a.coverage-b.coverage}).forEach(function(p){var q=restockPreview(state,p.product.id,p.recommended);if(!q.ok){skipped.push(p.product.name+'：'+q.message);return}var qty=p.recommended;if(q.total>budget)qty=Math.floor(budget/q.total*qty/5)*5;if(qty<5){skipped.push(p.product.name+'：预留月结支出与安全现金后预算不足');return}q=restockPreview(state,p.product.id,qty);rows.push({id:p.product.id,name:p.product.name,qty:qty,cost:q.total,shortfall:p.commitmentShortfall,coverage:p.coverage});budget-=q.total});return {rows:rows,skipped:skipped,total:rows.reduce(function(n,x){return n+x.cost},0),reserve:reserve,cashAfter:state.cash-rows.reduce(function(n,x){return n+x.cost},0)}}
  function autoRestock(state){var plan=autoRestockPlan(state);if(!plan.rows.length)return {ok:false,message:'当前没有可安全执行的代理补货',plan:plan};for(var i=0;i<plan.rows.length;i++){var row=plan.rows[i],result=restock(state,row.id,row.qty);if(!result.ok)throw Error('一键补货预览与执行不一致：'+result.message)}return {ok:true,message:'已为 '+plan.rows.length+' 款代理商品补货，支出 '+plan.total.toLocaleString()+' 元',plan:plan}}
  function maintenanceEffect(p,plan){return {score:Math.max(p.score,Math.min(100,p.score+plan.score)),defects:Math.max(0,p.defects+plan.defects),marketFit:Math.max(p.marketFit,Math.min(130,p.marketFit+plan.fit))}}
  function maintenancePreview(state,id,planId){var p=ownProduct(state,id),plan=Object.prototype.hasOwnProperty.call(maintenancePlans,planId)&&maintenancePlans[planId];if(!p||!plan)return {ok:false,message:'产品或维护方案不存在'};var before={score:p.score,defects:p.defects,marketFit:p.marketFit},after=maintenanceEffect(p,plan),cost=p.maintenanceAwardDiscount?Math.ceil(plan.cost*.9):plan.cost,jobs=state.market&&state.market.maintenanceJobs||[],message=p.status&&p.status!=='active'?'退市产品不能安排维护':jobs.some(function(x){return x.productId===id})?'该产品已有维护任务':Object.keys(before).every(function(k){return before[k]===after[k]})?'当前指标无需维护，不收取费用':state.cash<cost?'现金不足，无法安排维护':'';return {ok:!message,message:message,product:p,plan:plan,cost:cost,afterCash:state.cash-cost,before:before,after:after}}
  function scheduleMaintenance(state,id,planId){var q=maintenancePreview(state,id,planId);if(!q.ok)return {ok:false,message:q.message};ensure(state);var p=q.product,plan=q.plan;Cash.change(state,-q.cost,"产品维护");p.maintenanceAwardDiscount=false;state.market.maintenanceJobs.push({productId:id,productName:p.name,planId:planId,monthsLeft:plan.months,totalMonths:plan.months});p.lifecycleHistory.unshift({date:state.year+'年'+state.month+'月',text:'安排'+plan.name});return {ok:true,message:plan.name+'已排期，预计 '+plan.months+' 个月完成'}}
  function retire(state,id){ensure(state);var p=ownProduct(state,id);if(!p||(p.status!=='active'&&p.status!=='obsolete'))return {ok:false,message:'产品不存在或已经退市'};var dealers=state.market.dealers.filter(function(d){return d.productId===id&&d.monthsLeft>0});if(dealers.length)return {ok:false,message:'仍有 '+dealers.length+' 家经销商履约中，请在合同到期后退市'};p.status='retired';p.retiredAt=state.year+'年'+state.month+'月';p.lifecycleHistory.unshift({date:p.retiredAt,text:'主动退市'});state.rep=Math.max(0,state.rep-2);state.market.history.unshift({date:p.retiredAt,text:'《'+p.name+'》主动退市'});return {ok:true,message:'产品已退市；库存和既有订单仍然保留'}}
  function retiredStockQuote(state,id){ensure(state);var p=ownProduct(state,id);if(!p||p.status!=='retired')return {ok:false,message:'只有已退市自研产品可以清退余货'};var plan=inventoryPlan(state,'o:'+id),quantity=plan.freeStock;if(!quantity)return {ok:false,message:p.inventory?'现有库存已用于待交付订单或经销承诺，暂无可清退余货':'当前没有可清退的余货'};var unitRecovery=Math.max(1,Math.floor(plan.unitCost*.5));return {ok:true,product:p,quantity:quantity,reserved:plan.committed,unitCost:plan.unitCost,unitRecovery:unitRecovery,bookValue:quantity*plan.unitCost,recovery:quantity*unitRecovery,writeDown:quantity*(plan.unitCost-unitRecovery),inventoryAfter:p.inventory-quantity,cashAfter:state.cash+quantity*unitRecovery}}
  function liquidateRetiredStock(state,id){var quote=retiredStockQuote(state,id);if(!quote.ok)return quote;Cash.change(state,quote.recovery,'退市余货清退');quote.product.inventory=quote.inventoryAfter;var date=state.year+'年'+state.month+'月',note='折价清退余货 '+quote.quantity+' 件，回收 '+quote.recovery.toLocaleString()+' 元';(quote.product.lifecycleHistory||(quote.product.lifecycleHistory=[])).unshift({date:date,text:note});state.market.history.unshift({date:date,text:'《'+quote.product.name+'》'+note});return {ok:true,message:note,quote:quote}}
  function relaunch(state,id){ensure(state);var p=ownProduct(state,id),cost=30000;if(!p||p.status!=='retired')return {ok:false,message:'只有已退市产品可以重新上市'};if(state.cash<cost)return {ok:false,message:'现金不足，无法支付重新上市费用'};Cash.change(state, -((cost)), "产品迭代");p.status='active';p.relaunchedAt=state.year+'年'+state.month+'月';p.lifecycleBonusMonths=0;p.marketFit=Math.min(130,(p.marketFit||100)+8);p.lifecycleHistory.unshift({date:p.relaunchedAt,text:'重新上市'});state.market.history.unshift({date:p.relaunchedAt,text:'《'+p.name+'》重新上市'});return {ok:true,message:'产品已恢复上市销售，历史数据完整保留'}}
  function startIteration(state,id,planId){ensure(state);var parent=ownProduct(state,id),plan=iterationPlans[planId];if(!parent||!plan)return {ok:false,message:'产品或迭代方案不存在'};if(state.operations.project)return {ok:false,message:'已有自研项目正在进行'};if(state.cash<plan.cost)return {ok:false,message:'现金不足，无法启动迭代'};var nextGeneration=parent.generation+1,name=String(parent.name).slice(0,24),result=OperationsGame.startProduct(state,name,parent.type,{route:parent.route,audience:parent.audience,platform:parent.platform,theme:parent.theme},plan.cost);if(!result.ok)return result;var p=state.operations.project;p.parentId=parent.id;p.generation=nextGeneration;p.tech=Math.min(100,p.tech+plan.boost+(parent.techAwardBoost||0));parent.techAwardBoost=0;p.creative=Math.min(100,p.creative+plan.boost);p.experience=Math.min(100,p.experience+plan.boost);p.marketFit=Math.min(130,p.marketFit+plan.fit);p.invested=plan.cost;parent.lifecycleHistory.unshift({date:state.year+'年'+state.month+'月',text:'启动'+plan.name+'第'+p.generation+'代'});return {ok:true,message:'下一代产品已立项，并继承同类经验'}}
  function createTicket(state,product,customer,order){ensure(state);var open=state.market.tickets.filter(function(t){return t.status==='open'}).length,ticket={id:'AS-'+(state.months+1)+'-'+(state.market.tickets.length+1),productId:product.id,productName:product.name,customer:customer||customers[state.market.tickets.length%customers.length],issue:product.defects>=5?'运行异常与兼容问题':'功能使用异常',severity:product.defects>=5?'高':'中',orderId:order?order.id:null,unitPrice:order?Math.round(order.total/order.qty):product.price,monthsLeft:Math.max(1,3-Math.min(2,open)),status:'open',created:state.year+'年'+state.month+'月'};state.market.tickets.unshift(ticket);return ticket}
  function ticketPreview(state,id,solution){var m=state.market,t=m&&m.tickets.find(function(x){return x.id===id&&x.status!=='resolved'}),p=t&&ownProduct(state,t.productId);if(!t||!p)return {ok:false,message:'工单不存在或已经处理'};if(['repair','replace','refund'].indexOf(solution)<0)return {ok:false,message:'处理方案不存在'};var validPrice=Number.isFinite(t.unitPrice)&&t.unitPrice>0,cost=solution==='repair'?800:validPrice?Math.round(t.unitPrice*(solution==='replace'?.4:1)):null,before={cash:state.cash,inventory:p.inventory,defects:p.defects,satisfaction:m.satisfaction,relations:m.relations},after={cash:cost===null?state.cash:state.cash-cost,inventory:Math.max(0,p.inventory-(solution==='replace'?1:0)),defects:Math.max(0,p.defects-(solution==='repair'?1:0)),satisfaction:Math.max(m.satisfaction,Math.min(100,m.satisfaction+(solution==='replace'?7:solution==='repair'?5:3))),relations:m.relations+(solution==='replace'?2:1)},message=cost===null?'工单成交金额异常，暂不能换货或退款':solution==='replace'&&p.inventory<1?'库存不足，无法换货':state.cash<cost?'现金不足，无法处理工单':'';return {ok:!message,message:message,ticket:t,product:p,cost:cost,before:before,after:after}}
  function resolveTicket(state,id,solution){var q=ticketPreview(state,id,solution);if(!q.ok)return {ok:false,message:q.message};ensure(state);var t=q.ticket,p=q.product;Cash.change(state,-q.cost,"售后");state.market.afterSalesCost+=q.cost;p.inventory=q.after.inventory;p.defects=q.after.defects;state.market.satisfaction=q.after.satisfaction;state.market.relations=q.after.relations;t.status='resolved';t.solution=solution;t.cost=q.cost;t.resolved=state.year+'年'+state.month+'月';state.market.history.unshift({date:t.resolved,text:'完成'+t.customer+'售后工单：'+({repair:'维修',replace:'换货',refund:'退款'}[solution])+'，支出 ¥'+q.cost+'，满意度 +'+(q.after.satisfaction-q.before.satisfaction)});return {ok:true,message:'售后工单已处理，满意度实际 +'+(q.after.satisfaction-q.before.satisfaction)}}
  function priceImpact(state,id,nextPrice){return pricingImpact(state,'o:'+id,nextPrice)}
  // 自研产品改名（2026-09-27）：仅改展示名，不动任何经营数据；
  // 历史订单/经销合同中的 productName 是当时快照，不需回刷。长度与立项名一致（≤24）。
  function renameProduct(state,id,rawName){ensure(state);var p=ownProduct(state,id);if(!p)return {ok:false,message:'产品不存在'};if(p.status==='obsolete')return {ok:false,message:'过时清库中的产品暂不能改名，请先退市或重新上市'};var name=String(rawName==null?'':rawName).replace(/\s+/g,' ').trim();if(!name)return {ok:false,message:'产品名称不能为空'};if(name.length>24)return {ok:false,message:'产品名称不能超过 24 个字符（当前 '+name.length+'）'};if(name===p.name)return {ok:false,message:'名称未发生变化'};var old=p.name;p.name=name;p.lifecycleHistory.unshift({date:state.year+'年'+state.month+'月',text:'更名为《'+name+'》'});state.market.history.unshift({date:state.year+'年'+state.month+'月',text:'《'+old+'》更名为《'+name+'》'});return {ok:true,message:'产品已更名为《'+name+'》'}}
  function setOwnPrice(state,id,nextPrice){var impact=priceImpact(state,id,nextPrice),p=ownProduct(state,id);if(!impact.ok)return impact;if(p.status!=='active')return {ok:false,message:'退市产品不能调整售价'};p.price=impact.price;
    // 定价意志持久化（2026-09-28 修复）：与 setPrice 同口径回写 multiplier 并锁定当年，
    // 否则次年 repriceProducts 按旧 multiplier 重挂售价，玩家改的价会被弹回（用户实测"改了价过段时间又变了"）。
    var ownBand=window.OperationsGame&&OperationsGame.priceBand?OperationsGame.priceBand(state,p.type):null,ownBase=ownBand?ownBand.scaled:OperationsGame.types[p.type].basePrice;
    if(ownBase>0)p.priceMultiplier=Math.round(impact.price/ownBase*1000)/1000;
    p.pricedYear=state.year;
    p.lifecycleHistory.unshift({date:state.year+'年'+state.month+'月',text:'售价调整为 ¥'+impact.price.toLocaleString()});return {ok:true,message:'产品售价已调整，后续订单将采用新价格',impact:impact}}
  // ── 补①（2026-09-24）：季节性淡旺季 ──────────────────
  // 真实中关村零售的脉搏：春节歇业潮 / 开学采购季(电脑节同月) / 年末冲刺。
  // 乘在 monthlyDemandMultiplier——门店目标、订单生成、销售预测自动同口径继承。
  var SEASONALITY={1:.9,2:.55,3:1,4:1,5:1,6:.95,7:1,8:1.1,9:1.25,10:1.05,11:1.15,12:1.2},
    SEASON_NOTES={2:'春节淡季',9:'开学+电脑节旺季',11:'年末采购启动',12:'年末冲刺'};
  function seasonalFactor(state){return SEASONALITY[((state&&state.month)||1)]||1}
  function seasonNote(state){return SEASON_NOTES[((state&&state.month)||1)]||''}
  function monthlyDemandMultiplier(state){var focus=state.operations&&state.operations.monthlyFocus,sales=focus&&focus.id==='sales'&&window.OperationsGame?OperationsGame.salesTeamBoost(state):0;return (state.market.expansionMonths>0?1.15:1)*(1+sales)*seasonalFactor(state)}
  function channelTalentMultiplier(state){return window.TalentGame&&TalentGame.hasSpecialty(state,'销售部','渠道拓展')?1.08:1}
  // 门店月销量目标：容量 × 需求系数 × 策略倍率 × 年代渠道容量系数。
  // 预览与月结必须走同一入口，否则界面显示的数字会和实际结算不一致。
  function storeSalesTarget(state,capacity,factor,multiplier){var scale=window.HistoryGame&&HistoryGame.marketScale?HistoryGame.marketScale(state.year):1;return Math.max(0,Math.round(capacity*factor*multiplier*scale))}
  // 满意度必须真的进需求：它是门店策略的代价与收益载体，否则推广透支口碑只是一句空话。
  function satisfactionFactor(m){var value=Number(m&&m.satisfaction);if(!Number.isFinite(value))value=82;return Math.max(.9,Math.min(1.02,.9+value/1250))}
  // 细节①（2026-09-24）：客户关系接入订单需求——关系是复购与转介绍的代理变量。
  // 0 → ×0.90（陌生客户）；50 → ×1.025；100 → ×1.15（老客户带单）。
  // 由来：relations 此前有 9 处写入点（订单补救/工单/经销/大客户/委托）却无任何经济消费——
  // 玩家被扣了关系值却看不到代价，属性沦为幽灵。斜率对齐 satisfaction 的 0.9-1.02 档但上限更高
  // （关系靠长期履约积累，理应比满意度回报更厚）。
  function relationsFactor(m){var value=Number(m&&m.relations);if(!Number.isFinite(value))value=0;return Math.max(.9,Math.min(1.15,.9+value/667))}
  // 士气常态化进销量（2026-09-25 修复）：全员平均士气 50 为基准 ±10%——
  // 此前士气只在"销售重点"月生效（salesTeamBoost），平时涨薪/团建对卖货零反馈，激励形同摆设。
  function teamMoraleFactor(state){var employees=(state.talent&&state.talent.employees)||[];if(!employees.length)return 1;var avg=employees.reduce(function(n,e){return n+(e.morale||0)},0)/employees.length;return Math.max(.9,Math.min(1.1,1+(avg-50)/500))}
  function storeDemandFactor(state,awareness){var m=state.market,leaseBoost=window.EstateGame&&EstateGame.leaseBonus?EstateGame.leaseBonus(state,'retail'):0,regionBoost=window.EstateGame&&EstateGame.regionEffects?EstateGame.regionEffects(state).sales:1,branchBoost=window.EstateGame&&EstateGame.branchEffects?1+EstateGame.branchEffects(state).sales:1;return Math.max(.65,Math.min(1.9,(75+awareness+Math.max(4,m.share))/100))*(1+leaseBoost)*regionBoost*branchBoost*teamMoraleFactor(state)*channelTalentMultiplier(state)*monthlyDemandMultiplier(state)*satisfactionFactor(m)*relationsFactor(m)}
  function storeDiagnosis(state,strategyId){
    ensure(state);
    var m=state.market,store=m.store,selected=strategyId||store.strategy,strategy=storeStrategies[selected]||storeStrategies.balanced;
    var levelKey=store.pendingLevel&&store.monthsLeft<=1?store.pendingLevel:store.level,level=storeLevels[levelKey];
    var products=catalog(state).map(function(p){return item(state,p.key)}).filter(function(p){return p.record.status!=='retired'});
    var inventory=products.reduce(function(n,p){return n+storeAvailable(state,p)},0);
    var reservedInventory=products.reduce(function(n,p){return n+Math.min(p.record.inventory||0,dealerCommitment(state,p))},0);
    var obligations=Object.create(null);m.dealers.forEach(function(d){if(d.monthsLeft>0)obligations[d.productId]=(obligations[d.productId]||0)+Math.max(0,d.quota)});
    var dealerShortfall=Object.keys(obligations).reduce(function(n,id){var p=ownProduct(state,id);return n+Math.max(0,obligations[id]-(p?p.inventory:0))},0);
    var fresh=strategyId&&store.lastStrategyMonth!==state.months,strategyCost=storeStrategyCost(state,selected),strategyMultiplier=storeStrategyMultiplier(state,selected);
    var awarenessAfter=Math.min(100,m.awareness+(strategyId==='promote'&&fresh?5:0));
    var satisfactionAfter=Math.max(0,Math.min(100,(Number(m.satisfaction)||0)+(fresh?strategy.satisfaction:0)));
    var cashAfterAction=state.cash-(strategyId?strategyCost:0),rentDue=storeRentDue(state,levelKey),achievement=storeAchievement(store);
    var canOperate=selected!=='pause'&&cashAfterAction>=rentDue;
    var projection=canOperate?sellAcross(state,storeSalesTarget(state,level.capacity,storeDemandFactor(state,awarenessAfter),strategyMultiplier),true):{qty:0,revenue:0};
    var sales=projection.qty,revenue=projection.revenue,traffic=Math.max(80,Math.round((level.area*.8+awarenessAfter*12+m.share*18)*(selected==='promote'?1.3:1)));
    var conversion=Math.round(sales/traffic*1000)/10,coverage=sales?Math.round(inventory/sales*30):inventory?90:0;
    var recommendation=inventory===0&&rentDue>0?'pause':inventory>level.capacity*3?'optimize':m.awareness<30?'promote':'balanced';
    var reason=!canOperate&&selected!=='pause'?'现金不足以支付下月门店租金，预计暂停营业。':inventory===0&&rentDue>0?'直营无可售库存，建议暂停营业以节省租金，补货后再开业。':inventory<=0?'直营暂无在库商品，本月不产生门店租金，补货后自动恢复经营。':inventory>level.capacity*3?'库存覆盖偏高，优先优化商品结构。':m.awareness<30?'品牌知名度偏低，追加推广更有价值。':'库存与品牌处于可控区间，可保持稳健经营。';
    if(reservedInventory)reason+=' 经销合同预留 '+reservedInventory+' 件，直营预测已扣除。';
    if(dealerShortfall)reason+=' 经销合同仍缺 '+dealerShortfall+' 件，月结可能断供。';
    if(rentDue>0)reason+=' 本月租金 ¥'+rentDue.toLocaleString()+'：月租 ¥'+storeRent(levelKey, state.year).toLocaleString()+' × 上月达成 '+Math.round(achievement*100)+'%，卖得越接近目标越接近全租，未动销时只付半租。';
    var message=!storeStrategies[selected]?'经营策略不存在':strategyId&&store.lastStrategyMonth===state.months?'本月已经执行过门店策略':state.cash<strategyCost?'现金不足，还缺 '+(strategyCost-state.cash).toLocaleString()+' 元':'';
    return {strategyId:selected,strategy:strategy,traffic:traffic,sales:sales,revenue:revenue,conversion:conversion,inventory:inventory,reservedInventory:reservedInventory,dealerShortfall:dealerShortfall,coverageDays:coverage,awarenessAfter:awarenessAfter,satisfactionAfter:satisfactionAfter,cost:strategyCost,multiplier:strategyMultiplier,streak:storeStrategyStreak(state,selected),satisfactionDelta:fresh?strategy.satisfaction:0,cashAfterAction:cashAfterAction,cashAfter:cashAfterAction-(canOperate?rentDue:0)+revenue-(state.cash>=inventoryHoldingQuote(state).cost?inventoryHoldingQuote(state).cost:0),safetyCash:state.companyFinance&&state.companyFinance.safetyCash||0,recommendation:recommendation,reason:reason,canOperate:canOperate,rentDue:rentDue,rentBase:storeRent(levelKey, state.year),rentAchievement:achievement,canRun:!message,message:message}
  }
  function upgradeStore(state){ensure(state);var store=state.market.store,next=store.level+1,plan=storeLevels[next];if(!plan)return {ok:false,message:'销售店已经达到最高等级'};if(store.pendingLevel)return {ok:false,message:'门店扩建正在进行'};var cost=storeRent(next, state.year)*2;if(state.cash<cost)return {ok:false,message:'现金不足，无法预付两个月租金'};Cash.change(state, -((cost)), "门店建设");store.pendingLevel=next;store.monthsLeft=1;store.rentCreditMonths=2;store.history.unshift({date:state.year+'年'+state.month+'月',text:'启动扩建至 '+plan.name});return {ok:true,message:'门店扩建已启动，下个月生效'}}
  function setStoreStrategy(state,id){ensure(state);var store=state.market.store,plan=storeStrategies[id];if(!plan)return {ok:false,message:'经营策略不存在'};if(store.lastStrategyMonth===state.months)return {ok:false,message:'本月已经执行过门店策略'};var cost=storeStrategyCost(state,id),multiplier=storeStrategyMultiplier(state,id),streak=store.lastStrategy===id?(Number(store.strategyStreak)||1)+1:1;if(state.cash<cost)return {ok:false,message:'现金不足，无法执行该策略'};Cash.change(state, -((cost)), "门店策略");store.strategy=id;store.strategyMonths=1;store.lastStrategyMonth=state.months;store.lastStrategy=id;store.strategyStreak=streak;store.strategyMultiplier=multiplier;store.strategyCost=cost;if(id==='promote')state.market.awareness=Math.min(100,state.market.awareness+5);state.market.satisfaction=Math.max(0,Math.min(100,(Number(state.market.satisfaction)||0)+plan.satisfaction));store.history.unshift({date:state.year+'年'+state.month+'月',text:'执行'+plan.name});return {ok:true,message:plan.name+'已生效，将影响下次月结'}}
  function dealerEligibility(state,id){ensure(state);var offer=dealerOffers[id],products=((state.operations||{}).products||[]).filter(function(p){return p.status==='active'}),best=products.slice().sort(function(a,b){return (b.review&&b.review.total||0)-(a.review&&a.review.total||0)})[0],award=state.market.dealerAwardMonths>0?5:0;if(!offer)return {ok:false,message:'经销邀约不存在'};if(offer.fromYear&&state.year<offer.fromYear)return {ok:false,message:offer.fromYear+' 年后开放合作'};if(state.market.dealers.some(function(d){return d.id===id}))return {ok:false,message:'该经销商已经签约'};if(!best)return {ok:false,message:'需要先发布一款自研产品'};if((best.review&&best.review.total||0)<offer.minScore)return {ok:false,message:'产品评审分不足 '+offer.minScore};if(state.rep<offer.minRep-award)return {ok:false,message:'公司声望不足 '+(offer.minRep-award)};if(state.market.awareness<offer.minAwareness-award)return {ok:false,message:'品牌知名度不足 '+(offer.minAwareness-award)};return {ok:true,product:best}}
  function signDealer(state,id){var check=dealerEligibility(state,id),offer=dealerOffers[id];if(!check.ok)return check;state.market.dealers.push({id:id,name:offer.name,region:offer.region,quota:offer.quota,rate:offer.rate,unitPrice:check.product.price,monthsLeft:offer.term,missed:0,fulfilled:0,sold:0,revenue:0,lastRevenue:0,productId:check.product.id});state.market.history.unshift({date:state.year+'年'+state.month+'月',text:'与'+offer.name+'签订经销合同'});return {ok:true,message:'经销合同已签署，将从下个月开始提货'}}
  function yearAtMonth(state,month){return state.year+Math.floor(((state.month-1)+(month-state.months)+(state.settlingMonth?1:0))/12)}
  function npcProduct(state,npc,seed,targetMonth,reaction){var year=yearAtMonth(state,targetMonth),pool=(npcProducts[npc.id]||[]).filter(function(x){return x.from<=year}),strategy=npcProductStrategy(npc);if(npc.type==='foreign'&&pool.length)return pool[Math.abs(seed)%pool.length];var historical=window.HistoryGame&&HistoryGame.npcProduct(year,npc.id,seed,strategy.id,reaction);if(historical)return historical;return pool[Math.abs(seed)%pool.length]||{name:npc.name+'新品',category:npc.field,from:1984}}
  function npcCatalogItem(record){if(!window.HistoryGame)return null;if(!record.archetypeId){var brand={xinghe:'星河',chenxiao:'晨光',yuandong:'远东',beichen:'北辰',huaxin:'华新'}[record.npcId],name=String(record.productName||'').replace(/（基础款）$/,'');var item=HistoryGame.products.find(function(p){return name===brand+p.name||name===brand+' '+p.name});if(item)record.archetypeId=item.id}return record.archetypeId?HistoryGame.product(record.archetypeId):null}
  function competitorSerial(year,month){return Number(year)*12+Number(month)}
  function syncCompetitorLifecycle(state,m,notices){
    if(!Array.isArray(m.competitorLifecycleHistory))m.competitorLifecycleHistory=[];
    m.competitors.forEach(function(c){if(!c.status)c.status='active';if(!Number.isFinite(c.distressMonths))c.distressMonths=0});
    // 事件（入场/里程碑/命运/困境演化）只在月结路径应用：notices 在手才能保证玩家看到，
    // 渲染等只读路径只补结构默认字段，不推进世界——通知零丢失。
    if(!notices)return;
    var now=competitorSerial(state.year,state.month);
    competitorEntrants.forEach(function(template){
      if(now<competitorSerial(template.entryYear,template.entryMonth))return;
      var current=m.competitors.find(function(c){return c.id===template.id});
      if(!current&&m.competitorLifecycleHistory.some(function(x){return (x.kind==='exit'||x.kind==='acquisition')&&x.id===template.id}))return;
      if(!current){
        current=Object.assign({},template,{status:'active',enteredYear:template.entryYear,enteredMonth:template.entryMonth,distressMonths:0});
        m.competitors.push(current);
        m.competitorLifecycleHistory.unshift({date:state.year+'年'+state.month+'月',kind:'entry',name:current.name,identity:current.identity,entryYear:template.entryYear,entryNote:template.entryNote});
        if(notices)notices.push(current.name+'进入市场 · '+template.entryNote);
        if(m.npcBaseSeeded&&Array.isArray(m.npcReleases)){
          var first=npcProduct(state,current,state.months,state.months),release={id:'NR-BASE-'+current.id,npcId:current.id,npc:current.name,productName:first.name+'（基础款）',category:first.category,archetypeId:first.id||null,productType:first.type||'',availableFrom:first.from,status:'released',releaseMonth:state.months,releasedYear:state.year,quality:Math.min(100,Math.round(60+current.awareness*.3+npcProductStrategy(current).quality)),productStrategy:npcProductStrategy(current).id,baseline:true,entryRelease:true,inventory:0,inventoryCost:0,salesHistory:[]};
          m.npcReleases.push(release);
        }
      }
      if(current.status==='exited')return;
      (template.milestones||[]).forEach(function(milestone){
        var key=template.id+'-'+milestone.year+'-'+milestone.month;
        if(now<competitorSerial(milestone.year,milestone.month)||m.competitorLifecycleHistory.some(function(x){return x.key===key}))return;
        current.asset+=milestone.asset||0;current.awareness=Math.min(95,current.awareness+(milestone.awareness||0));
        m.competitorLifecycleHistory.unshift({key:key,date:state.year+'年'+state.month+'月',kind:'milestone',name:current.name,text:milestone.text});
        if(notices)notices.push(current.name+'：'+milestone.text);
      });
    });
    // 剧本化命运（史实锚定）：传闻 → 出售传闻 → 退出/被并购，每段只播报一次。
    m.competitors.slice().forEach(function(c){
      if(c.status==='exited')return;
      var fate=competitorFates[c.id];
      if(!fate)return;
      var date=state.year+'年'+state.month+'月';
      if(now>=competitorSerial(fate.rumorYear,fate.rumorMonth)&&!c.fateRumor){c.fateRumor=true;m.competitorLifecycleHistory.unshift({id:c.id,date:date,kind:'rumor',name:c.name,identity:c.identity,text:fate.rumorNote});notices.push(fate.rumorNote)}
      if(fate.saleNote&&now>=competitorSerial(fate.saleYear,fate.saleMonth)&&!c.fateSale){c.fateSale=true;m.competitorLifecycleHistory.unshift({id:c.id,date:date,kind:'sale-rumor',name:c.name,identity:c.identity,text:fate.saleNote});notices.push(fate.saleNote)}
      if(now>=competitorSerial(fate.exitYear,fate.exitMonth)){
        c.status='exited';c.exitMonth=state.months;
        var acquirer=fate.kind==='acquired'?m.competitors.find(function(x){return x.id===fate.acquirerId&&x.status!=='exited'}):null;
        if(acquirer){
          acquirer.share=Math.min(35,Math.round((acquirer.share+Math.min(c.share*.7,4))*10)/10);
          acquirer.awareness=Math.min(100,acquirer.awareness+3);
          acquirer.asset+=Math.round(c.asset*.25);
          m.competitorLifecycleHistory.unshift({id:c.id,acquirerId:fate.acquirerId,date:date,kind:'acquisition',name:c.name,identity:c.identity,text:fate.note});
        }else{
          m.competitorLifecycleHistory.unshift({id:c.id,date:date,kind:'exit',name:c.name,identity:c.identity,text:fate.note});
        }
        c.share=0;notices.push(fate.note);
      }
    });
    // 涌现式困境演化（玩家用诉讼/竞争行动压垮 NPC 时触发的支线）：
    // 传闻(3 月) → 出售传闻(6 月) → 被并购(8 月起 50% 判定)或破产退出(12 月)；走出困境则播报复苏。
    // 计数按月幂等：npcState 每月被多次调用，同月不重复累加。
    m.competitors.slice().forEach(function(c){
      if(c.status==='exited')return;
      var distressed=c.asset<=0&&c.monthlyProfit<=0||(c.asset<100000&&c.monthlyProfit<0),date=state.year+'年'+state.month+'月';
      if(distressed&&c.distressMonth!==state.months){c.distressMonths=(c.distressMonths||0)+1;c.distressMonth=state.months}
      if(!distressed){
        if(c.distressMonths>=3){m.competitorLifecycleHistory.unshift({id:c.id,date:date,kind:'recovery',name:c.name,text:c.name+' 调整经营策略后走出经营低谷'});notices.push(c.name+'渡过经营低谷，恢复扩张')}
        c.distressMonths=0;c.rumorLogged=false;c.distressSaleLogged=false;
      }
      if(c.distressMonths>=3&&!c.rumorLogged){c.rumorLogged=true;m.competitorLifecycleHistory.unshift({id:c.id,date:date,kind:'rumor',name:c.name,text:c.name+' 连续数月经营承压，业内传闻其现金流紧张'});notices.push('传闻：'+c.name+'连续数月经营承压，业内关注其现金流状况')}
      if(c.distressMonths>=6&&c.asset<500000&&!c.distressSaleLogged){c.distressSaleLogged=true;m.competitorLifecycleHistory.unshift({id:c.id,date:date,kind:'sale-rumor',name:c.name,text:c.name+' 正在接触潜在买家，寻求整体出售'});notices.push('传闻：'+c.name+'正在接触潜在买家，寻求整体出售')}
      if(c.distressMonths>=8&&!c.fateResolved){
        var buyer=m.competitors.filter(function(x){return x.id!==c.id&&x.status!=='exited'&&!x.distressMonths}).sort(function(a,b){return b.asset-a.asset})[0];
        if(buyer&&Random.seeded(state,'npc-ma|'+c.id+'|'+state.months,100)<50){
          var acquiredShare=c.share;
          c.fateResolved=true;c.status='exited';c.exitMonth=state.months;c.share=0;
          buyer.share=Math.min(35,Math.round((buyer.share+Math.min(acquiredShare*.6,3))*10)/10);
          buyer.awareness=Math.min(100,buyer.awareness+2);
          buyer.asset+=Math.round(c.asset*.3);
          m.competitorLifecycleHistory.unshift({id:c.id,acquirerId:buyer.id,date:date,kind:'acquisition',name:c.name,text:buyer.name+' 收购经营困难的 '+c.name+'，行业格局生变'});
          notices.push(buyer.name+'收购了经营困难的'+c.name);
        }
      }
      if(c.distressMonths>=12&&!c.fateResolved){c.fateResolved=true;c.status='exited';c.exitMonth=state.months;c.share=0;m.competitorLifecycleHistory.unshift({id:c.id,date:date,kind:'exit',name:c.name,identity:c.identity,text:'连续 12 个月无法维持经营，退出市场'});notices.push(c.name+'连续经营困难，已退出市场')}
    });
    m.competitors=m.competitors.filter(function(c){return c.status!=='exited'});
    m.competitorLifecycleHistory=m.competitorLifecycleHistory.slice(0,120);
  }
// 新档 NPC 世界初始化（2026-11-30 修复审查「只读副作用」）。
// 原先这两段懒初始化写在 npcState() 里、依赖「首次调用时的 state.months」：
// 开局后先开竞争页（months=0）与直接月结到 3 月才开（months=3），会得到两个不同的 NPC 世界线——
// 同一存档的重放结果取决于玩家开过哪些页面，违反「同存档可复现」与「preview 禁副作用」。
// 现在挪到 MarketGame.ensure 末尾（新档创建 / 读档必经），用存档自身的 months 初始化一次并落盘，npcState 保持纯读。
function seedNpcWorld(state){
  var m=state.market;
  if(!Array.isArray(m.npcReleases)){
    var i=state.months%m.competitors.length,npc=m.competitors[i],product=npcProduct(state,npc,state.months,state.months+1);
    m.npcReleases=[{id:'NR-'+npc.id+'-'+state.months,npcId:npc.id,npc:npc.name,productName:product.name,category:product.category,availableFrom:product.from,announcedMonth:state.months,targetMonth:state.months+1,status:'announced',updatedMonth:state.months,delayCount:0}]
  }
  if(!m.npcBaseSeeded){
    if(state.months<=1)m.competitors.forEach(function(c,i){
      if(m.npcReleases.some(function(x){return x.npcId===c.id&&x.status==='released'}))return;
      var base=npcProduct(state,c,i,state.months);
      m.npcReleases.push({id:'NR-BASE-'+c.id,npcId:c.id,npc:c.name,productName:base.name+'（基础款）',category:base.category,archetypeId:base.id||null,productType:base.type||'',availableFrom:base.from,status:'released',releaseMonth:0,releasedYear:1984,quality:Math.min(100,Math.round(60+c.awareness*.3+npcProductStrategy(c).quality)),productStrategy:npcProductStrategy(c).id,baseline:true,inventory:0,inventoryCost:0,salesHistory:[]})
    });
    m.npcBaseSeeded=true
  }
}
function ensureNpcWorld(state){ensure(state);seedNpcWorld(state);return state.market}
  // npcState：纯读。NPC 世界的初始化在 MarketGame.ensure 末尾（seedNpcWorld）一次性完成并落盘，本函数不再建世界。
  function npcState(state){ensure(state);var m=state.market;syncCompetitorLifecycle(state,m);if(!m.contactMonths)m.contactMonths={};if(!m.contestCooldowns||typeof m.contestCooldowns!=='object')m.contestCooldowns={};if(!Array.isArray(m.contactHistory))m.contactHistory=[];if(!Array.isArray(m.competitionActionHistory))m.competitionActionHistory=[];if(!Array.isArray(m.aiDecisionHistory))m.aiDecisionHistory=[];if(!Array.isArray(m.commissionHistory))m.commissionHistory=[];if(!Array.isArray(m.commissionFailureQueue))m.commissionFailureQueue=[];if(!Array.isArray(m.npcReleaseHistory))m.npcReleaseHistory=[];if(!Number.isFinite(m.lastCompetitionActionMonth))m.lastCompetitionActionMonth=-1;if(!Number.isFinite(m.lastCommissionMonth))m.lastCommissionMonth=-1;if(!Number.isFinite(m.jointPurchaseMonths))m.jointPurchaseMonths=0;if(!Number.isFinite(m.npcLaunchPressureMonths))m.npcLaunchPressureMonths=0;if(!Number.isFinite(m.npcLaunchPressure))m.npcLaunchPressure=0;m.competitors.forEach(function(c,i){if(!Number.isFinite(c.relation))c.relation=competitors[i]?competitors[i].relation:0;if(!Number.isFinite(c.asset))c.asset=competitors[i]?competitors[i].asset:300000;if(!Number.isFinite(c.techLicense))c.techLicense=0;if(!Number.isFinite(c.decisionMonth))c.decisionMonth=-3;if(!Array.isArray(c.decisionHistory))c.decisionHistory=[];['monthlySales','monthlyRevenue','monthlyProfit','totalSales','totalRevenue'].forEach(function(k){if(!Number.isFinite(c[k]))c[k]=0});if(!Array.isArray(c.profitHistory))c.profitHistory=[];if(!Number.isFinite(c.inventory))c.inventory=0;if(!Number.isFinite(c.inventoryCost))c.inventoryCost=0;if(!Array.isArray(c.channelHistory))c.channelHistory=[]});if(!Array.isArray(m.npcReleases)){var i=state.months%m.competitors.length,npc=m.competitors[i],product=npcProduct(state,npc,state.months,state.months+1);m.npcReleases=[{id:'NR-'+npc.id+'-'+state.months,npcId:npc.id,npc:npc.name,productName:product.name,category:product.category,availableFrom:product.from,announcedMonth:state.months,targetMonth:state.months+1,status:'announced',updatedMonth:state.months,delayCount:0}]}if(!m.npcBaseSeeded){if(state.months<=1)m.competitors.forEach(function(c,i){if(m.npcReleases.some(function(x){return x.npcId===c.id&&x.status==='released'}))return;var base=npcProduct(state,c,i,state.months);m.npcReleases.push({id:'NR-BASE-'+c.id,npcId:c.id,npc:c.name,productName:base.name+'（基础款）',category:base.category,archetypeId:base.id||null,productType:base.type||'',availableFrom:base.from,status:'released',releaseMonth:0,releasedYear:1984,quality:Math.min(100,Math.round(60+c.awareness*.3+npcProductStrategy(c).quality)),productStrategy:npcProductStrategy(c).id,baseline:true,inventory:0,inventoryCost:0,salesHistory:[]})});m.npcBaseSeeded=true}m.npcReleases.forEach(function(x){if(x.status!=='announced')return;var npc=m.competitors.find(function(c){return c.id===x.npcId}),known=(npcProducts[x.npcId]||[]).find(function(p){return p.name===x.productName});if(known&&known.from>yearAtMonth(state,x.targetMonth)){var replacement=npcProduct(state,npc,Math.max(0,x.announcedMonth),x.targetMonth);x.productName=replacement.name;x.category=replacement.category;x.availableFrom=replacement.from}var item=npcCatalogItem(x);if(item&&!HistoryGame.isAvailable(item,yearAtMonth(state,x.targetMonth))&&npc){var valid=npcProduct(state,npc,Math.max(0,x.announcedMonth||0),x.targetMonth);x.productName=valid.name;x.category=valid.category;x.availableFrom=valid.from;x.archetypeId=valid.id||null}});return m}
  function calendarLabel(state,month){var offset=(state.month-1)+(month-state.months),year=state.year+Math.floor(offset/12),value=(offset%12+12)%12+1;return year+'年'+value+'月'}
  function npcReleaseSchedule(state,monthsAhead){var m=npcState(state),count=Math.max(1,Math.floor(monthsAhead||3)),cells=[];for(var i=0;i<count;i++){var month=state.months+i,item=m.npcReleases.find(function(x){return x.status==='announced'&&x.targetMonth===month});cells.push({month:month,label:calendarLabel(state,month),current:i===0,item:item?Object.assign({},item):null})}var updates=m.npcReleases.map(function(x){return x.updatedMonth}).filter(function(month){return Number.isInteger(month)&&month>=0&&month<=state.months}),updated=updates.length?calendarLabel(state,Math.max.apply(null,updates)):'暂无记录';return {cells:cells,updated:updated,pressureMonths:m.npcLaunchPressureMonths,pressure:m.npcLaunchPressure}}
  // 竞争压力：NPC 季度决策（主动降价 -3% / 渠道扩张 -2% / 品牌投放 -1%）真实压到玩家需求，
  // 合计下限 -10%。玩家领先 → NPC 群起降价 → 需求承压 → 领先收敛，自平衡负反馈。
  function npcDemandFactor(state){var m=npcState(state),competition=m.npcLaunchPressureMonths>0?Math.max(.7,1-m.npcLaunchPressure/100):1,award=(m.npcReleases||[]).some(function(p){return p.status==='released'&&p.awardDemandMonths>0})?.95:1,zone=window.EstateGame&&EstateGame.zoneEffects?EstateGame.zoneEffects(state).customer:1,pressure=m.competitors.reduce(function(n,c){return n+(c.decision&&c.decision.pressure?c.decision.pressure:0)},0),rivalry=Math.max(.9,1-pressure);return Math.round(competition*award*zone*rivalry*100)/100}
  function settleNpcReleases(state,notices){
    var m=npcState(state);
    m.npcReleases.filter(function(x){return x.status==='announced'&&x.targetMonth<=state.months}).forEach(function(x){
      var npc=m.competitors.find(function(c){return c.id===x.npcId}),index=Math.max(0,m.competitors.indexOf(npc)),strategy=npcProductStrategy(npc);
      if(x.delayCount<1&&(Random?Random.seeded(state,'release-delay|'+x.id+'|'+state.months,4):((x.targetMonth+index*7)%4))===0){x.targetMonth++;x.updatedMonth=state.months;x.delayCount++;m.npcReleaseHistory.unshift({date:calendarLabel(state,state.months),npc:x.npc,productName:x.productName,result:'延期',target:calendarLabel(state,x.targetMonth)});notices.push(x.npc+'《'+x.productName+'》延期至 '+calendarLabel(state,x.targetMonth));return}
      x.status='released';x.releaseMonth=state.months;x.releasedYear=state.year;x.quality=Math.min(100,Math.round(60+(npc?npc.awareness:0)*.3+(npc?npc.techLicense||0:0)+strategy.quality));x.productStrategy=strategy.id;x.updatedMonth=state.months;
      if(npc){npc.awareness=Math.min(100,npc.awareness+3);npc.share=Math.min(35,npc.share+1);npc.asset=Math.max(0,npc.asset-25000)}
      m.npcLaunchPressureMonths=2;m.npcLaunchPressure=Math.max(m.npcLaunchPressure,10);m.npcReleaseHistory.unshift({date:calendarLabel(state,state.months),npc:x.npc,productName:x.productName,result:'已发布',target:calendarLabel(state,state.months),reaction:x.reaction||null});notices.push(x.npc+'发布《'+x.productName+'》'+(x.reaction?'，回应你的《'+x.reaction.playerProductName+'》':'')+'，未来 2 个月市场需求承压 10%')
    });
    m.competitors.forEach(function(npc,i){
      var strategy=npcProductStrategy(npc),target=state.months+strategy.lead;
      if(m.npcReleases.some(function(x){return x.npcId===npc.id&&x.status==='announced'})||(state.months+i)%strategy.interval!==0)return;
      var reaction=npcReactionPreview(state,npc.id),product=npcProduct(state,npc,state.months+i,target,reaction);m.npcReleases.push({id:'NR-'+npc.id+'-'+state.months,npcId:npc.id,npc:npc.name,productName:product.name,category:product.category,archetypeId:product.id||null,productType:product.type||'',productStrategy:strategy.id,reaction:reaction||null,availableFrom:product.from,announcedMonth:state.months,targetMonth:target,status:'announced',updatedMonth:state.months,delayCount:0})
    });m.npcReleaseHistory=m.npcReleaseHistory.slice(0,60)
  }
  function changeRelation(m,id,amount){var npc=m.competitors.find(function(c){return c.id===id});if(npc)npc.relation=Math.max(-100,Math.min(100,npc.relation+amount));return npc}
  function competitionActionPreview(state,id,action){var m=npcState(state),npc=m.competitors.find(function(c){return c.id===id}),index=m.competitors.indexOf(npc),assetBase=Math.max(0,Number(npc&&npc.asset)||0),cost=action==='lawsuit'?Math.round((40000+assetBase*.03)/100)*100:300000;if(!npc||!cost)return null;var previous=m.competitionActionHistory.find(function(x){return x.npcId===id&&x.actionId===action}),evidence=Math.min(100,35+Math.max(0,-npc.relation)+(m.event?20:0)+Math.floor((state.rep||0)/5)),intelLevel=Math.max(1,Math.floor((state.ability||0)/20)),chance=action==='lawsuit'?Math.min(85,35+Math.floor(evidence/2)+intelLevel*2):Math.min(80,45+intelLevel*7),roll=Random?Random.seeded(state,(action==='lawsuit'?'lawsuit':'intel')+'|'+id+'|'+state.months):((state.months+index)%100),message='';if(m.lastCompetitionActionMonth===state.months)message='本月已经执行过一次专项竞争行动';else if(previous&&state.months-previous.month<12)message='同一专项行动对同一企业每 12 个月只能执行一次';else if(state.cash<cost)message='现金不足，无法承担本次行动费用';else if(action==='lawsuit'&&evidence<50)message='证据强度不足 50，暂不建议提起诉讼';else if(action==='intelligence'&&(state.year<1992||intelLevel<2))message='1992 年且情报等级达到 2 级后解锁';return {ok:!message,message:message,action:action,npc:npc,cost:cost,evidence:evidence,intelLevel:intelLevel,chance:chance,roll:roll,compensation:Math.min(400000,Math.round(assetBase*.08/100)*100),counterclaim:Math.min(250000,Math.round((assetBase*.04+Math.max(0,100-evidence)*1200)/100)*100),reward:action==='lawsuit'?'胜诉获得赔偿并提升声望':'成功获得研发能力、品牌与市场洞察',risk:action==='lawsuit'?'败诉需支付反诉赔偿（按对方资产与证据缺口计算），并损失已付费用':'行动暴露将显著降低关系与声望'}}
function executeCompetitionAction(state,id,action){var m=npcState(state),preview=competitionActionPreview(state,id,action);if(!preview)return {ok:false,message:'专项竞争行动不存在'};if(!preview.ok)return {ok:false,message:preview.message};var npc=preview.npc,success=preview.roll<preview.chance,effect;Cash.change(state, -((preview.cost)), "竞争应对");m.lastCompetitionActionMonth=state.months;if(action==='lawsuit'){if(success){npc.asset-=preview.compensation;Cash.change(state, preview.compensation, "竞争应对");state.rep=Math.min(100,(state.rep||0)+5);setPlayerShare(state,Math.min(60,m.share+1));npc.share=Math.max(5,npc.share-2);changeRelation(m,id,-20);effect='胜诉 · 获赔 ¥'+preview.compensation.toLocaleString()+' · 声望 +5'}else{var counter=Number(preview.counterclaim)||0;if(counter>0){Cash.change(state,-counter,"竞争应对");npc.asset+=counter}state.rep=Math.max(0,(state.rep||0)-5);changeRelation(m,id,-12);effect='败诉 · 支付反诉赔偿 ¥'+counter.toLocaleString()+' · 关系 -12 · 声望 -5'}}else if(success){if(state.talent&&window.TalentGame)TalentGame.improveAbility(state,5);else state.ability=Math.min(100,(state.ability||0)+5);m.awareness=Math.min(100,m.awareness+4);setPlayerShare(state,Math.min(60,m.share+1));effect='成功 · 能力 +5 · 知名度 +4'+(m.totalRevenue>0?' · 份额 +1%':'')}else{state.rep=Math.max(0,(state.rep||0)-6);changeRelation(m,id,-20);effect='行动暴露 · 关系 -20 · 声望 -6'}var record={date:state.year+'年'+state.month+'月',month:state.months,npcId:id,npc:npc.name,actionId:action,action:action==='lawsuit'?'竞争诉讼':'商业情报',effect:effect,result:success?'成功':'失败',cost:preview.cost};m.competitionActionHistory.unshift(record);m.history.unshift({date:record.date,text:npc.name+' · '+record.action+' · '+record.result});return {ok:true,success:success,message:record.action+(success?'执行成功：':'执行失败：')+effect,record:record}}
  var contactPlanDefs={visit:{name:'商务拜访',cost:300,relation:3},joint:{name:'联合采购',cost:1200,relation:5},contest:{name:'争夺客户',cost:800,relation:-3}};
  // 争夺客户必须是一次真正的赌博：成功率取决于双方实力，失败要有反噬，且成功后有冷却。
  var contestCooldownMonths=3;
  function contestChance(state,m,npc){
    var share=Number(npc&&npc.share)||0,awareness=Number(m&&m.awareness)||0,rep=Number(state&&state.rep)||0;
    return Math.max(25,Math.min(80,45+Math.floor((rep-30)/3)+Math.floor((awareness-20)/12)-Math.floor(share/5)));
  }
  function contactPreview(state,id,action){
    var m=npcState(state),npc=m.competitors.find(function(c){return c.id===id}),plan=contactPlanDefs[action],used=Object.keys(m.contactMonths).filter(function(key){return m.contactMonths[key]===state.months}).length;
    if(!npc||!plan)return {ok:false,message:'NPC 或联络方式不存在'};
    var lockedUntil=Number((m.contestCooldowns||{})[id])||0,message='';
    if(action==='contest'&&!(m.totalRevenue>0))message='完成首笔销售后才能争夺客户';
    else if(m.contactMonths[id]===state.months)message='本月已经联络过该企业';
    else if(used>=2)message='本月 NPC 联络次数已用完';
    else if(action==='joint'&&npc.relation<10)message='关系达到 10 才能发起联合采购';
    else if(action==='contest'&&lockedUntil>state.months)message='争夺该企业的客户后需要 '+contestCooldownMonths+' 个月冷却，还剩 '+(lockedUntil-state.months)+' 个月';
    else if(state.cash<plan.cost)message='现金不足，无法执行本次联络';
    var chance=action==='contest'?contestChance(state,m,npc):100;
    return {ok:!message,message:message,action:action,plan:plan,npc:npc,name:plan.name,cost:plan.cost,relation:plan.relation,chance:chance,contest:action==='contest',
      effect:(plan.relation>0?'+':'')+plan.relation+' 关系'+(action==='joint'?' · 采购价 -5%（2个月）':action==='contest'?' · 成功率 '+chance+'%，成功份额 +2%，失败关系 -8':'')};
  }
  function contactNpc(state,id,action){var m=npcState(state),npc=m.competitors.find(function(c){return c.id===id}),plan=contactPlanDefs[action],preview=contactPreview(state,id,action);if(!preview.ok)return {ok:false,message:preview.message};if(!Array.isArray(m.contactHistory))m.contactHistory=[];if(!m.contestCooldowns||typeof m.contestCooldowns!=='object')m.contestCooldowns={};var cashBefore=state.cash,relationBefore=npc.relation,shareBefore=m.share;Cash.change(state, -((plan.cost)), "商务联络");m.contactMonths[id]=state.months;changeRelation(m,id,plan.relation);if(action==='joint')m.jointPurchaseMonths=2;var succeeded=true;if(action==='contest'){var roll=Random?(Random&&Random.recordDecision?Random.recordDecision(state,'contest|'+id+'|'+state.months,100):Random.seeded(state,'contest|'+id+'|'+state.months,100)):((state.months*7)%100);succeeded=roll<contestChance(state,m,npc);if(succeeded){setPlayerShare(state,Math.min(60,m.share+2));npc.share=Math.max(5,npc.share-1);m.contestCooldowns[id]=state.months+contestCooldownMonths}else{changeRelation(m,id,-5);state.rep=Math.max(0,(state.rep||0)-1)}}var effect=(plan.relation>0?'+':'')+plan.relation+' 关系';if(action==='joint')effect+=' · 采购价 -5%（2个月）';if(action==='contest')effect=succeeded?'成功 · 市场份额 +2%（成本 '+plan.cost+' 元，成功率 '+contestChance(state,m,npc)+'%）':'失败 · 对手守住客户 · 关系 -8 · 声望 -1';var record={date:state.year+'年'+state.month+'月',npcId:id,npc:npc.name,action:plan.name,effect:effect,cost:plan.cost,cashBefore:cashBefore,cashAfter:state.cash,relationBefore:relationBefore,relationAfter:npc.relation,shareBefore:shareBefore,shareAfter:m.share,discount:action==='joint'?5:0,months:action==='joint'?2:0,success:succeeded,chance:action==='contest'?contestChance(state,m,npc):null};m.contactHistory.unshift(record);if(m.contactHistory.length>200)m.contactHistory=m.contactHistory.slice(0,200);var delta=npc.relation-relationBefore;return {ok:true,message:plan.name+(action==='contest'?(succeeded?'成功':'失败'):'完成')+'，'+npc.name+'关系 '+(delta>0?'+':'')+delta+(action==='contest'?(succeeded?'，市场份额 +2%':'，对方守住了客户'):''),record:record}}
  // 推广委托的回报必须取决于玩家自己的经营规模，而不是"点一下就翻倍"的固定套利。
  function commissionReward(state,job){if(job&&job.id==='promotion'){var base=job.cost||12000,cut=Math.round((Number(state.market&&state.market.monthlyRevenue)||0)*.07);return Math.max(base,Math.min(Math.round((base+cut)/100)*100,32000))}return job?job.reward:0}
  function commissionOffers(state){npcState(state);return [{id:'supply',npcId:'xinghe',npc:'星河电子',title:'紧急代工供货',need:'交付任一自研产品 20 件',reward:45000,relation:8,rep:2},{id:'promotion',npcId:'chenxiao',npc:'晨光软件',title:'联合市场推广',need:'投入推广费用 ¥12,000，回报随当月经营规模浮动 ¥12,000—¥32,000',cost:12000,reward:26000,relation:6,awareness:5,rep:1},{id:'exchange',npcId:'yuandong',npc:'远东电脑',title:'技术交流支持',need:'公司至少拥有 2 名员工',staff:2,reward:20000,relation:7,ability:2,rep:1}]}
  function acceptCommission(state,id){var m=npcState(state),offer=commissionOffers(state).find(function(x){return x.id===id});if(!offer)return {ok:false,message:'NPC 委托不存在'};if(m.activeCommission)return {ok:false,message:'已有 NPC 委托正在执行'};if(m.lastCommissionMonth===state.months)return {ok:false,message:'本月已经接受过 NPC 委托'};m.lastCommissionMonth=state.months;m.activeCommission={id:offer.id,npcId:offer.npcId,npc:offer.npc,title:offer.title,need:offer.need,reward:offer.reward,relation:offer.relation,cost:offer.cost||0,staff:offer.staff||0,awareness:offer.awareness||0,ability:offer.ability||0,rep:offer.rep||0,accepted:state.year+'年'+state.month+'月',deadline:state.months+1};return {ok:true,message:'已接受《'+offer.title+'》，请在下个月结束前完成'}}
  function commissionCompletionPreview(state){var m=npcState(state),job=m.activeCommission;if(!job)return {ok:false,message:'当前没有执行中的 NPC 委托'};var npc=m.competitors.find(function(c){return c.id===job.npcId}),products=(((state.operations||{}).products)||[]).filter(function(p){return p.status!=='retired'}),product=products.find(function(p){return p.inventory-dealerCommitment(state,{source:'own',id:p.id})>=20})||products.find(function(p){return p.inventory>=20})||products.slice().sort(function(a,b){return (b.inventory||0)-(a.inventory||0)})[0],staff=(((state.talent||{}).employees)||[]).length,message='',resourceLabel='',resourceBefore=0,resourceAfter=0,resourceUnit='';if(job.id==='supply'){resourceLabel=product?product.name:'自研产品库存';resourceBefore=product?product.inventory||0:0;resourceAfter=Math.max(0,resourceBefore-20);resourceUnit='件';if(!product||resourceBefore<20)message='需要任一在售自研产品库存达到 20 件'}else if(job.id==='promotion'){resourceLabel='市场推广预算';resourceBefore=state.cash;resourceAfter=state.cash-job.cost;resourceUnit='元';if(state.cash<job.cost)message='现金不足，无法支付推广费用'}else{resourceLabel='可参与员工';resourceBefore=staff;resourceAfter=staff;resourceUnit='人';if(staff<job.staff)message='员工数量不足，无法完成技术交流'}var relationBefore=npc?npc.relation:0,repBefore=state.rep||0,awarenessBefore=m.awareness||0,abilityBefore=state.ability||0;return {ok:!message,message:message,job:job,id:job.id,npc:job.npc,title:job.title,need:job.need,date:state.year+'年'+state.month+'月',productId:product&&product.id,resourceLabel:resourceLabel,resourceBefore:resourceBefore,resourceAfter:resourceAfter,resourceUnit:resourceUnit,dealerRiskIncrease:job.id==='supply'&&product?dealerRisk(state,product.id,resourceAfter).addedShortfall:0,cost:job.cost,reward:commissionReward(state,job),fixedReward:job.reward,payoutNote:job.id==='promotion'?'本次结算 ¥'+commissionReward(state,job).toLocaleString()+'（成本 ¥'+(job.cost||0).toLocaleString()+'，随当月经营额 '+Math.round(Number(m.monthlyRevenue)||0).toLocaleString()+' 元浮动）':'',cashBefore:state.cash,cashAfter:state.cash-job.cost+commissionReward(state,job),relationBefore:relationBefore,relationAfter:Math.max(-100,Math.min(100,relationBefore+job.relation)),repBefore:repBefore,repAfter:Math.min(100,repBefore+job.rep),awarenessBefore:awarenessBefore,awarenessAfter:Math.min(100,awarenessBefore+job.awareness),abilityBefore:abilityBefore,abilityAfter:Math.min(100,abilityBefore+job.ability)}}
  function completeCommission(state){var m=npcState(state),q=commissionCompletionPreview(state);if(!q.ok)return q;if(q.id==='supply'){var product=(((state.operations||{}).products)||[]).find(function(p){return p.id===q.productId});product.inventory=q.resourceAfter;var qty=q.resourceBefore-q.resourceAfter;product.sold=(product.sold||0)+qty;product.revenue=(product.revenue||0)+q.reward;recordProductSale(state,product,qty,q.reward);m.monthlyRevenue+=q.reward;m.totalRevenue+=q.reward;setPlayerShare(state,Math.min(60,m.share+1))}else if(q.id==='promotion')Cash.change(state, -((q.cost)), "商业委托");Cash.change(state, q.reward, q.id==='supply'?"产品销售":"商业委托");changeRelation(m,q.job.npcId,q.job.relation);state.rep=q.repAfter;m.awareness=q.awarenessAfter;state.ability=q.abilityAfter;if(q.job.ability&&state.talent&&window.TalentGame)q.abilityAfter=TalentGame.improveAbility(state,q.job.ability);m.commissionHistory.unshift({date:q.date,npc:q.npc,title:q.title,result:'完成',reward:q.reward,reason:'按期交付',resourceLabel:q.resourceLabel,resourceBefore:q.resourceBefore,resourceAfter:q.resourceAfter,resourceUnit:q.resourceUnit,cashBefore:q.cashBefore,cashAfter:q.cashAfter,relationBefore:q.relationBefore,relationAfter:q.relationAfter,repBefore:q.repBefore,repAfter:q.repAfter,awarenessBefore:q.awarenessBefore,awarenessAfter:q.awarenessAfter,abilityBefore:q.abilityBefore,abilityAfter:q.abilityAfter});m.activeCommission=null;q.message='委托完成，获得 '+q.reward.toLocaleString()+' 元，关系 +'+q.job.relation;return q}
  function settleNpc(state,notices){var m=npcState(state);if(m.jointPurchaseMonths>0)m.jointPurchaseMonths--;if(m.npcLaunchPressureMonths>0&&!--m.npcLaunchPressureMonths)m.npcLaunchPressure=0;settleNpcReleases(state,notices);if(m.activeCommission&&state.months>m.activeCommission.deadline){var job=m.activeCommission,q=commissionCompletionPreview(state),required=job.id==='supply'?20:job.id==='promotion'?job.cost:job.staff,relationBefore=q.relationBefore,repBefore=q.repBefore,reason=q.ok?'超过委托期限，未确认交付':q.message,result={date:state.year+'年'+state.month+'月',accepted:job.accepted,deadline:calendarLabel(state,job.deadline),id:job.id,npc:job.npc,title:job.title,need:job.need,resourceLabel:q.resourceLabel,resourceActual:q.resourceBefore,resourceRequired:required,resourceUnit:q.resourceUnit,shortfall:Math.max(0,required-q.resourceBefore),reason:reason,rewardLost:job.reward,cashBefore:state.cash,cashAfter:state.cash,relationBefore:relationBefore,relationAfter:Math.max(-100,relationBefore-5),repBefore:repBefore,repAfter:Math.max(0,repBefore-1)};changeRelation(m,job.npcId,-5);state.rep=result.repAfter;m.commissionHistory.unshift({date:result.date,npc:job.npc,title:job.title,result:'失败',reward:0,reason:reason,resourceLabel:result.resourceLabel,resourceBefore:result.resourceActual,resourceAfter:result.resourceActual,resourceUnit:result.resourceUnit,cashBefore:result.cashBefore,cashAfter:result.cashAfter,relationBefore:result.relationBefore,relationAfter:result.relationAfter,repBefore:result.repBefore,repAfter:result.repAfter});m.commissionFailureQueue.push(result);m.activeCommission=null;notices.push(job.npc+'委托逾期，关系 -5、声望 -1')}}
  function chooseNpcDecision(state,c,i){
    var gap=(state.market.share||0)-c.share,choice;
    if(c.asset<220000||c.monthlyProfit<0)choice={id:'cashflow',name:'现金流防守',reason:'利润或现金承压，暂缓扩张',effect:'价格稳定 · 利润率提高',sales:.94,price:1.05,margin:1.14,target:-.4,cost:0};
    else if(gap>5&&(state.months+i)%2===0)choice={id:'price',name:'主动降价',reason:'市场份额落后玩家，争夺订单',effect:'同类产品价格压力上升',sales:1.14,price:.93,margin:.88,target:1.5,cost:1000,pressure:.03};
    else if(c.awareness<45)choice={id:'brand',name:'品牌投放',reason:'品牌知名度低于扩张目标',effect:'广告竞争与获客成本上升',sales:1.05,price:1,margin:1,target:.8,cost:6000,awareness:3,pressure:.01};
    else if(c.ai==='technology'||(state.months+i)%4===0)choice={id:'research',name:'技术攻关',reason:'为下一代产品积累技术优势',effect:'技术型产品竞争加剧',sales:1.03,price:1.05,margin:1.05,target:1.2,cost:10000,tech:1};
    else choice={id:'growth',name:'渠道扩张',reason:'现金健康，扩大区域覆盖',effect:'渠道订单争夺加剧',sales:1.1,price:.98,margin:.96,target:1.8,cost:7000,pressure:.02};
    return choice;
  }
  function settleCompetitors(state,notices){
    notices=notices||[];
    var m=npcState(state);
    syncCompetitorLifecycle(state,m,notices);
    m=npcState(state);
    var macro=window.ProgressionGame?ProgressionGame.demandEffect(state):0,models={balanced:{sales:1.08,price:1.05,margin:.20,overhead:3200},growth:{sales:1.08,price:1.08,margin:.22,overhead:2800},price:{sales:1.18,price:.9,margin:.18,overhead:1800},technology:{sales:1.02,price:1.16,margin:.24,overhead:3600}};
    m.competitors.forEach(function(c,i){
      var fresh=!c.decision||state.months-c.decisionMonth>=3,decision=fresh?chooseNpcDecision(state,c,i):c.decision,model=models[c.ai]||models.balanced,productStrategy=npcProductStrategy(c),age=Math.max(0,state.year-1984),demand=Math.max(.65,1+macro*.05),
        era=window.ProgressionGame?ProgressionGame.priceIndex(state.year):1;
      if(fresh){c.decision=decision;c.decisionMonth=state.months;c.strategy=decision.name;c.asset=Math.max(0,c.asset-decision.cost);if(decision.awareness)c.awareness=Math.min(95,c.awareness+decision.awareness);if(decision.tech){c.researchTech=(c.researchTech||0)+decision.tech;c.techLicense+=decision.tech}var record={date:state.year+'年'+state.month+'月',npc:c.name,identity:c.identity,action:decision.name,effect:decision.effect,reason:decision.reason};c.decisionHistory.unshift(record);c.decisionHistory=c.decisionHistory.slice(0,12);m.aiDecisionHistory.unshift(record);if(decision.pressure&&notices)notices.push(c.name+' 发起「'+decision.name+'」：'+decision.effect+'，未来数月玩家需求承压 '+Math.round(decision.pressure*100)+'%')}
      // NPC 销量挂年代市场规模（2026-11-19 完善NPC）：marketScale 1984=1→2026=3.20，
      // 此前 wanted 不随年代扩大，NPC 后期销量/资产追不上时代，导致玩家长期碾压（领先9×）。
      var eraScale=window.HistoryGame&&HistoryGame.marketScale?HistoryGame.marketScale(state.year):1;
      var wanted=Math.max(8,Math.round((18+c.share*1.6+c.awareness*.35+c.techLicense*.6)*demand*model.sales*decision.sales*eraScale)),target=Math.max(5,Math.min(35,c.awareness*.3+Math.log10(Math.max(1,c.asset)/100000)*8+c.techLicense*.8-Math.max(0,m.share-15)*.12+decision.target)),cycle=((state.months+i)%5-2)*.04;
      var unitPrice=function(p){var item=npcCatalogItem(p);if(item)return Math.max(1,Math.round(item.retail*era*productStrategy.price*decision.price));if(c.type==='foreign'){var band=p&&p.productType&&window.OperationsGame&&OperationsGame.priceBand?OperationsGame.priceBand(state,p.productType):null,foreignBase=band?band.scaled:(3200*era);return Math.max(1,Math.round(foreignBase*(1+age*.015)*productStrategy.price*decision.price))}return Math.max(1,Math.round(900*(1+age*.03)*era*productStrategy.price*decision.price))};
      var releases=m.npcReleases.filter(function(p){return p.npcId===c.id&&p.status==='released'}).sort(function(a,b){return b.releaseMonth-a.releaseMonth}),latest=releases[0];
      releases.forEach(function(p){if(!Number.isFinite(p.inventory))p.inventory=0;if(!Number.isFinite(p.inventoryCost))p.inventoryCost=0});
      if(latest&&c.stockModel!=='per-product'){var legacyProduct=releases[Math.min(1,releases.length-1)];legacyProduct.inventory+=c.inventory;legacyProduct.inventoryCost+=c.inventoryCost;c.stockModel='per-product'}
      var writeOff=0;releases=releases.filter(function(p,idx){var item=npcCatalogItem(p),catalogExpired=!!(item&&item.to&&state.year>=item.to+(p.lifecycleBonusYears===1?1:0)),skuAge=state.year-(p.releasedYear||1984),isActiveAgency=(m.agencies||[]).some(function(a){return a.npcReleaseId===p.id&&a.status!=='retired'}),isContract=!!(c.channel&&c.channel.productId===p.id&&c.channel.monthsLeft>0),staleSuperseded=!catalogExpired&&idx>=2&&skuAge>=4&&!(p.inventory>0)&&!(p.awardDemandMonths>0)&&p.lifecycleBonusYears!==1&&!isActiveAgency&&!isContract;if(!catalogExpired&&!staleSuperseded)return true;writeOff+=p.inventoryCost;p.inventory=0;p.inventoryCost=0;p.status='retired';p.retiredYear=state.year;m.npcReleaseHistory.unshift({date:state.year+'年'+state.month+'月',npc:c.name,productName:p.productName,result:'退市'});notices.push(c.name+'《'+p.productName+'》结束销售');return false});latest=releases[0];
      if(c.channel&&m.npcReleases.some(function(p){return p.id===c.channel.productId&&p.status==='retired'})){c.channel.monthsLeft=0;c.channel.cooldown=1;c.channel.productId='';notices.push(c.name+'旧款产品退市，经销合同到期')}
      if(latest&&(!c.channel||(!c.channel.monthsLeft&&!c.channel.cooldown)))c.channel={productId:latest.id,quota:Math.max(1,Math.round(Math.max(8,(c.share*1.3+c.awareness*.25)/3)*Math.min(8,900/unitPrice(latest)))),monthsLeft:12,missed:0,cooldown:0,pricingModel:'catalog'};
      var contract=c.channel,active=!!(latest&&contract&&contract.cooldown<=0),quota=active?contract.quota:0;
      if(contract&&!contract.productId&&latest&&contract.cooldown<=0)contract.productId=latest.id;
      if(contract&&contract.pricingModel!=='catalog'){var bound=releases.find(function(p){return p.id===contract.productId});if(bound&&npcCatalogItem(bound)){contract.quota=Math.max(1,Math.round(contract.quota*Math.min(8,900/unitPrice(bound))));contract.pricingModel='catalog';quota=active?contract.quota:0}}
      if(contract&&!active&&contract.cooldown>0)contract.cooldown--;
      // ponytail: normal demand covers the two newest SKUs; expand allocation when obsolete-product management becomes playable.
      var current=releases.slice(0,2),contractProduct=active&&releases.find(function(p){return p.id===contract.productId});
      if(contractProduct&&!current.includes(contractProduct))current.push(contractProduct);
      releases.filter(function(p){return p.awardDemandMonths>0}).forEach(function(p){if(!current.includes(p))current.push(p)});
      releases.filter(function(p){return p.lifecycleBonusYears===1}).forEach(function(p){if(!current.includes(p))current.push(p)});
      releases.forEach(function(p){if(current.includes(p))return;writeOff+=p.inventoryCost;p.inventory=0;p.inventoryCost=0});
      // ponytail: one reference basket scales unit demand by catalog price; use category demand curves if market segments become independent.
      var weights=current.map(function(p,j){return j===0?3:j===1?1:p.awardDemandMonths>0||p.lifecycleBonusYears===1?1:0}),weightSum=weights.reduce(function(n,x){return n+x},0)||1,plans=current.map(function(p,j){var price=unitPrice(p),retail=Math.round(wanted*weights[j]/weightSum*Math.min(8,900/price));return {product:p,price:price,retail:retail,quota:active&&p.id===contract.productId?quota:0}});
      plans.forEach(function(plan){var p=plan.product;p.lastPrice=plan.price;if(p.awardDemandMonths>0){plan.retail=Math.round(plan.retail*(1+(p.awardDemandBonus||0)));p.awardDemandMonths--}});
      var demandTotal=plans.reduce(function(n,plan){return n+plan.retail+plan.quota},0),capacity=latest?Math.max(0,Math.round(demandTotal*1.1*productStrategy.stock*(c.asset<200000?.45:1))):0,availableCash=Math.max(0,c.asset-c.inventoryCost),produced=0;
      var priority=plans.slice().sort(function(a,b){return b.quota-a.quota});
      [1,1.2].forEach(function(buffer){priority.forEach(function(plan){var p=plan.product,unitCost=Math.max(1,Math.round(plan.price*(1-model.margin*decision.margin))),need=Math.max(0,Math.ceil((plan.retail+plan.quota)*buffer)-p.inventory),qty=Math.min(need,capacity-produced,Math.floor(availableCash/unitCost));if(qty<=0)return;p.inventory+=qty;p.inventoryCost+=qty*unitCost;produced+=qty;availableCash-=qty*unitCost})});
      var sold=0,revenue=0,cogs=0,retail=0,wholesale=0,channelRevenue=0;
      plans.forEach(function(plan){var p=plan.product,stock=p.inventory,wholesaleQty=plan.quota&&stock>=plan.quota?plan.quota:0,retailQty=Math.min(plan.retail,stock-wholesaleQty),qty=wholesaleQty+retailQty,productRevenue=retailQty*plan.price+Math.round(wholesaleQty*plan.price*.88),cost=stock?Math.round(p.inventoryCost*qty/stock):0;p.inventory=stock-qty;p.inventoryCost-=cost;sold+=qty;revenue+=productRevenue;cogs+=cost;retail+=retailQty;if(plan.quota){wholesale=wholesaleQty;channelRevenue=productRevenue-retailQty*plan.price}if(qty)recordProductSale(state,p,qty,productRevenue)});
      var profit=revenue-cogs-model.overhead-c.awareness*10-writeOff;
      c.inventory=releases.reduce(function(n,p){return n+p.inventory},0);c.inventoryCost=releases.reduce(function(n,p){return n+p.inventoryCost},0);c.productionCapacity=capacity;c.monthlyProduced=produced;c.monthlyChannelSales=wholesale;
      if(active){
        contract.monthsLeft--;contract.missed=wholesale===quota?0:contract.missed+1;
        var terminated=contract.missed>=3;
        c.channelHistory.unshift({year:state.year,month:state.month,date:state.year+'年'+state.month+'月',productId:contract.productId,quota:quota,qty:wholesale,revenue:channelRevenue,fulfilled:wholesale===quota,consecutive:contract.missed,terminated:terminated});
        var annual=dealerYearlyRow(c,state.year),fulfilled=wholesale>0&&wholesale===quota;
        if(fulfilled){annual.qty+=wholesale;annual.revenue+=channelRevenue;annual.deliveries++;annual.months[state.month]=1;annual.products[contract.productId]=1}else annual.missed++;
        if(terminated)annual.breach=true;
        c.channelHistory=c.channelHistory.slice(0,24);
        if(terminated){contract.monthsLeft=0;contract.cooldown=3;notices.push(c.name+'连续三个月包销断供，经销合同终止')}
      }
      // 中后期 NPC 资本追赶机制（2026-11-29）：1998 年后当玩家现金大幅甩开盈利且具规模的同行（>2.5×）时，
      // 头部同行通过产业融资与并购加速追赶，既守住基准局 3000 万护栏，又避免高增长玩家 15× 碾压失去博弈感。
      var capBoost=0;
      if(state.year>=1998&&c.asset>=1500000&&profit>0&&(m.totalRevenue||0)>10000000){
        var playerCash=Number(state.cash)||0;
        if(playerCash>c.asset*2.5)capBoost=Math.min(Math.round(c.asset*.006),Math.round((playerCash-c.asset)*.002));
      }
      c.monthlySales=sold;c.monthlyRevenue=revenue;c.monthlyProfit=profit;c.totalSales+=sold;c.totalRevenue+=revenue;c.asset=Math.max(0,c.asset+profit+capBoost);if(state.months>0&&(state.months+i*4)%12===0&&profit>0)c.awareness=Math.min(95,c.awareness+1);c.share=Math.round(Math.max(5,Math.min(35,c.share+(target-c.share)*.08+cycle-(retail<demandTotal-quota?.15:0)-(active&&wholesale<quota?.5:0)))*10)/10;c.profitHistory.unshift({date:state.year+'年'+state.month+'月',sales:sold,revenue:revenue,profit:profit,asset:c.asset,share:c.share,strategy:c.strategy,produced:produced,inventory:c.inventory,channelSales:wholesale,channelRevenue:channelRevenue,cogs:cogs,writeOff:writeOff});c.profitHistory=c.profitHistory.slice(0,24)
    });
    m.aiDecisionHistory=m.aiDecisionHistory.slice(0,60);
    normalizeShares(m);m.competitors.forEach(function(c){if(c.profitHistory[0])c.profitHistory[0].share=c.share});
    if(m.totalRevenue>0&&state.months>0&&state.months%3===0&&(!m.event||m.event.resolved)){var rival=m.competitors.slice().sort(function(a,b){return b.share-a.share})[0],decision=rival.decision;m.event={title:rival.name+'正在'+decision.name,impact:decision.effect,resolved:false,npcId:rival.id,action:decision.id}}
  }
  function patentState(state){var m=npcState(state);if(!m.patents||Array.isArray(m.patents))m.patents={};if(!Array.isArray(m.patentRoyaltyHistory))m.patentRoyaltyHistory=[];if(!Number.isFinite(m.lastPatentIncome))m.lastPatentIncome=0;return m}
  function activePatent(state,row){return !!(row&&row.expiresMonth>state.months)}
  function patentFee(product){return Math.max(10000,Math.round((product&&product.invested||50000)*.08/1000)*1000)}
  function standardFee(product){return Math.max(20000,Math.round((product&&product.invested||50000)*.05/1000)*1000)}
  function patentStatus(state,product){var row=patentState(state).patents[product.id];if(!row)return {label:'未申请',detail:'申请后保护 5 年'};if(!activePatent(state,row))return {label:'已到期',detail:'可重新申请保护'};if(row.standard)return {label:'行业标准',detail:'需求 +8% · 大客户竞标 +6'};if(row.strategy!=='closed')return {label:'开放授权',detail:row.licensees.length+' 家 NPC 被许可'};return {label:'专利保护中',detail:'剩余 '+Math.ceil((row.expiresMonth-state.months)/12)+' 年'}}
  function applyPatent(state,id){var m=patentState(state),product=ownProduct(state,id),old=m.patents[id],fee=patentFee(product);if(!product||product.status==='retired')return {ok:false,message:'只有在售自研产品可以申请专利'};if(activePatent(state,old))return {ok:false,message:'该产品专利仍在保护期'};if(state.cash<fee)return {ok:false,message:'现金不足，申请需要 '+fee.toLocaleString()+' 元'};Cash.change(state, -((fee)), "专利申请");m.patents[id]={productId:id,filedMonth:state.months,expiresMonth:state.months+60,strategy:'closed',licensees:[],standard:false,totalRoyalties:0};product.lifecycleHistory.unshift({date:state.year+'年'+state.month+'月',text:'产品专利获批，保护 5 年'});return {ok:true,message:'产品专利已获批，保护期 5 年'}}
  function setPatentStrategy(state,id,strategy){var row=patentState(state).patents[id],mode=patentModes[strategy];if(!activePatent(state,row)||!mode)return {ok:false,message:'专利不存在、已到期或授权策略无效'};row.strategy=strategy;return {ok:true,message:'授权策略已调整为 '+mode.name}}
  function standardEligibility(state,id){var m=patentState(state),product=ownProduct(state,id),row=m.patents[id],quality=product?product.score||0:0,licensees=row&&row.licensees||[];return {ok:!!(product&&activePatent(state,row)&&!row.standard&&quality>=70&&(state.rep||0)>=40&&licensees.length>=1),quality:quality,rep:state.rep||0,licensees:licensees.length,fee:standardFee(product)}}
  function applyIndustryStandard(state,id){var m=patentState(state),product=ownProduct(state,id),row=m.patents[id],check=standardEligibility(state,id);if(row&&row.standard)return {ok:false,message:'该产品已经成为行业技术标准'};if(!check.ok)return {ok:false,message:'需要产品品质 70、声望 40 且至少 1 家 NPC 被许可'};if(state.cash<check.fee)return {ok:false,message:'现金不足，申报需要 '+check.fee.toLocaleString()+' 元'};Cash.change(state, -((check.fee)), "标准认证");state.rep=Math.min(100,(state.rep||0)+3);product.marketFit=Math.min(130,(product.marketFit||100)+8);row.standard=true;row.standardYear=state.year;product.lifecycleHistory.unshift({date:state.year+'年'+state.month+'月',text:'成为行业技术标准'});return {ok:true,message:'行业技术标准已生效：需求 +8%，大客户竞标 +6'}}
  function productStandardBonus(state,product){var row=product&&patentState(state).patents[product.id];return activePatent(state,row)&&row.standard?6:0}
  function patentRoyalty(product,entry,npc){var sales=Math.max(8,Math.round((npc.awareness||20)*.18));return Math.max(500,Math.min(50000,Math.round(sales*product.price*entry.rate)))}
  function settlePatents(state,notices){var m=patentState(state),total=0;m.competitors.forEach(function(c){c.techLicense=0});Object.keys(m.patents).forEach(function(id){var row=m.patents[id],product=ownProduct(state,id);if(!product)return;if(!activePatent(state,row)){if(!row.expiredLogged){row.expiredLogged=true;product.lifecycleHistory.unshift({date:state.year+'年'+state.month+'月',text:'产品专利到期'});notices.push('《'+product.name+'》产品专利到期')}return}var survivors=[];
row.licensees.forEach(function(entry){
  var npc=m.competitors.find(function(c){return c.id===entry.npcId});
  if(!npc){survivors.push(entry);return}
  npc.techLicense=Math.max(npc.techLicense,row.standard?6:4);
  var age=state.months-(entry.signedMonth||state.months);
  // 2026-12-01 校准：随机上限与 patentAroundPerMille 的千分比（‰）口径对齐（1000），
  // 月概率 0.4%–1.2%（5 年保护期排除前 12 月后累计约 18%–44%），使专利策略真正具有风险权衡。
  if(age>=PATENT_AROUND_MIN&&Random&&(Random&&Random.recordDecision?Random.recordDecision(state,'patentAround|'+id+'|'+entry.npcId+'|'+state.months,1000):Random.seeded(state,'patentAround|'+id+'|'+entry.npcId+'|'+state.months,1000))<patentAroundPerMille(npc)){
    notices.push(entry.name+'宣布已绕开《'+product.name+'》的核心设计，专利授权提前终止');
    return
  }
  var amount=patentRoyalty(product,entry,npc);
  var pay=Math.min(npc.asset,amount);
  npc.asset-=pay;entry.paid=(entry.paid||0)+pay;row.totalRoyalties=(row.totalRoyalties||0)+pay;total+=pay;
  if(pay<amount){
    entry.arrears=(entry.arrears||0)+(amount-pay);entry.missedMonths=(entry.missedMonths||0)+1;
    if(entry.missedMonths>=PATENT_DEFAULT_GRACE){
      notices.push('《'+product.name+'》许可方 '+entry.name+' 因经营持续恶化终止授权，欠付 ¥'+entry.arrears.toLocaleString()+' 无法追回');
      return
    }
  } else {entry.arrears=0;entry.missedMonths=0}
  if(pay>0)m.patentRoyaltyHistory.unshift({date:state.year+'年'+state.month+'月',product:product.name,npc:npc.name,amount:pay});
  survivors.push(entry)
});
row.licensees=survivors;var mode=patentModes[row.strategy]||patentModes.closed;if(row.licensees.length<mode.max){var target=m.competitors.filter(function(c){return c.asset>Math.max(30000,product.price*20)&&!row.licensees.some(function(x){return x.npcId===c.id})}).sort(function(a,b){return b.asset-a.asset})[0];if(target){row.licensees.push({npcId:target.id,name:target.name,rate:mode.rate,signed:state.year+'年'+state.month+'月',signedMonth:state.months,paid:0,arrears:0,missedMonths:0});notices.push(target.name+'签约使用《'+product.name+'》专利')}}});Cash.change(state, total, "专利收益");m.monthlyRevenue+=total;m.totalRevenue+=total;m.lastPatentIncome=total;m.patentRoyaltyHistory=m.patentRoyaltyHistory.slice(0,120);if(total)notices.push('本月专利授权收入 '+total.toLocaleString()+' 元')}
  function keyAccountState(state){ensure(state);var m=state.market;if(!Array.isArray(m.keyAccountHistory))m.keyAccountHistory=[];if(!Number.isFinite(m.keyAccountSeq))m.keyAccountSeq=0;if(!Number.isFinite(m.lastTenderMonth))m.lastTenderMonth=-1;return m}
  function ensureKeyAccount(state){var m=keyAccountState(state);if(m.keyAccount||m.lastTenderMonth===state.months||state.months%3!==0)return m.keyAccount;var products=orderCatalog(state);if(!products.length)return null;var product=products[0],entry=item(state,product.key),cost=product.source==='agency'?entry.record.cost:OperationsGame.baseUnitCost(state,entry.record),qty=50+(state.months%4)*25,ceiling=Math.max(product.price,Math.round(product.price*1.12));
    // P1-2b 虚名变现：份额 ≥30%（行业领袖）报价上限 +5%；当年拿过年度大奖 → 中标评分 +8（采购信任）。
    // 两个加成都走"商机生成时快照"，预览与执行同源，SL 不可刷。
    var leaderPremium=m.share>=30,awardYear=state.report&&state.report.annual&&state.report.annual[0]&&state.report.annual[0].playerAwards>0&&state.report.annual[0].year===state.year;
    if(leaderPremium)ceiling=Math.round(ceiling*1.05/10)*10;
    m.keyAccountSeq++;m.lastTenderMonth=state.months;m.keyAccount={id:'KA-'+(state.months+1)+'-'+m.keyAccountSeq,customer:keyCustomerList(state.year)[state.months/3%keyCustomerList(state.year).length|0],industry:['企业数字化','教育信息化','政企服务','网络工程'][state.months/3%4|0],productKey:product.key,productName:product.name,qty:qty,ceiling:ceiling,unitCost:cost,monthsLeft:2,leaderPremium:leaderPremium,awardTrust:!!awardYear,roll:Random?(Random&&Random.recordDecision?Random.recordDecision(state,'tender|'+m.keyAccountSeq,100):Random.seeded(state,'tender|'+m.keyAccountSeq)):((state.months*37+m.keyAccountSeq*17)%100),npcBids:m.competitors.map(function(c,i){return {name:c.name,price:Math.round(ceiling*(.91+i*.05)),score:62+c.awareness/5-i*3}}),created:state.year+'年'+state.month+'月'};return m.keyAccount}
  function keyAccountPreview(state,planId){var m=keyAccountState(state),o=ensureKeyAccount(state),plan=keyAccountPlans[planId];if(!o||!plan)return null;var price=Math.round(o.ceiling*plan.rate),total=price*o.qty,margin=Math.round((price-o.unitCost)/price*100),chance=Math.max(15,Math.min(90,plan.chance+Math.floor(((state.rep||0)-10)/5)+Math.floor((m.awareness-12)/10)));return {id:planId,name:plan.name,note:plan.note,price:price,total:total,margin:margin,chance:chance,months:planId==='margin'?3:2,leaderPremium:o.leaderPremium||false,awardTrust:o.awardTrust||false}}
  function bidKeyAccount(state,planId){var m=keyAccountState(state),o=m.keyAccount,preview=keyAccountPreview(state,planId);if(!o||!preview)return {ok:false,message:'当前没有可报价的大客户商机'};if(preview.margin<10)return {ok:false,message:'报价毛利率低于 10%，无法提交'};var product= o.productKey.indexOf('o:')===0?ownProduct(state,o.productKey.slice(2)):null,
      // P1-A7（2026-11-30 修复审查）：愤然辞职者出身的「大客户信任 +6」此前只写不读——开局选择页承诺了却从不生效。
      // 与 awardTrust（年度大奖信任 +8）同口径，计入综合评分并在落败/中标原因里注明。
      _originTrust=Math.round(Number(state.progression&&state.progression.origin&&state.progression.origin.keyAccountBonus)||0),
      playerScore=62+preview.chance-48+(product&&product.score?Math.round((product.score-60)*.5):0)+productStandardBonus(state,product)+(o.awardTrust?8:0)+_originTrust+(100-o.roll)/10,
      _trustNote=(o.awardTrust?'（含年度大奖信任 +8）':'')+(_originTrust>0?'（含行业人脉 +'+_originTrust+'）':''),topBid=o.npcBids.reduce(function(best,x){var npc=m.competitors.find(function(c){return c.name===x.name}),score=x.score+(npc?npc.techLicense:0);return !best||score>best.score?{name:x.name,score:score}:best},null),npcScore=topBid?topBid.score:0,winner=topBid?m.competitors.find(function(c){return c.name===topBid.name}):null,won=playerScore>=npcScore,record={date:state.year+'年'+state.month+'月',customer:o.customer,product:o.productName,plan:preview.name,price:preview.price,total:preview.total,result:won?'中标':'未中标',reason:won?'综合评分 '+Math.round(playerScore)+_trustNote+'，领先 '+(winner?winner.name:'NPC')+' '+Math.round(npcScore):'综合评分 '+Math.round(playerScore)+'，低于 '+(winner?winner.name:'NPC')+' '+Math.round(npcScore)};m.keyAccountHistory.unshift(record);if(won){m.orders.unshift({id:'SO-'+o.id,customer:o.customer,productKey:o.productKey,productName:o.productName,qty:o.qty,unitPrice:preview.price,total:preview.total,monthsLeft:preview.months,status:'open',keyAccount:true});m.relations=Math.min(100,m.relations+2);m.awareness=Math.min(100,m.awareness+1);setPlayerShare(state,Math.min(60,m.share+2));if(winner)winner.share=Math.max(0,winner.share-.5)}else{m.relations=Math.max(-20,m.relations-1);if(winner){winner.asset=Math.round(winner.asset+preview.total*.15);winner.share=Math.min(35,winner.share+.5)}}if(winner)normalizeShares(m);m.keyAccount=null;return {ok:true,won:won,message:won?'报价中标，'+(winner?winner.name:'对手')+' 丢单，大客户订单已进入交付队列（份额 +2%）':'本轮未中标，'+(winner?winner.name:'对手')+' 拿走合同，谈判记录已归档'}}
  function declineKeyAccount(state){var m=keyAccountState(state),o=m.keyAccount;if(!o)return {ok:false,message:'当前没有可放弃的商机'};m.keyAccountHistory.unshift({date:state.year+'年'+state.month+'月',customer:o.customer,product:o.productName,plan:'未报价',price:0,total:0,result:'已放弃',reason:'主动保留现金与库存'});m.keyAccount=null;return {ok:true,message:'已放弃本轮大客户商机'}}
  function settleKeyAccount(state,notices){var m=keyAccountState(state),o=m.keyAccount;if(o&&--o.monthsLeft<=0){m.keyAccountHistory.unshift({date:state.year+'年'+state.month+'月',customer:o.customer,product:o.productName,plan:'未报价',price:0,total:0,result:'已过期',reason:'报价窗口关闭'});m.keyAccount=null;notices.push(o.customer+'大客户商机已过期')}ensureKeyAccount(state)}
  function settleSalesShare(state){var m=state.market;if(!m.totalRevenue)return;var date=state.year+'年'+state.month+'月',records=m.agencies.concat(((state.operations||{}).products)||[]),player=records.reduce(function(sum,p){var row=(p.salesHistory||[]).find(function(x){return x.date===date});return sum+(row?row.revenue:0)},0),rivals=m.competitors.reduce(function(sum,c){return sum+(c.monthlyRevenue||0)},0);if(!player&&!rivals)return;var target=Math.min(60,player/(player+rivals)*100),change=player?Math.max(-.4,Math.min(.6,(target-m.share)*.04)):-Math.min(.4,Math.max(.1,m.share*.04));setPlayerShare(state,Math.round((m.share+change)*10)/10);m.competitors.forEach(function(c){if(c.profitHistory[0])c.profitHistory[0].share=c.share})}
  function settleAll(state){var notices=settleMonth(state);settleNpc(state,notices);settlePatents(state,notices);settleNpcAgencies(state,notices);state.market.competitors.forEach(function(c){c.techLicense=Math.max(c.techLicense||0,(c.researchTech||0)+(c.awardTech||0))});settleCompetitors(state,notices);settleSalesShare(state);settleKeyAccount(state,notices);return notices}
  // P2-1 生命周期衰减入结算（2026-09-23）：改前三轨共用同一条曲线（黄金期 36 月、之后每 6 月 −10%、下限 .4），
  // "软件能卖很多年、游戏只有半年窗口"只是三轨档案里的文案，销量结算上完全不认。
  // 现在按赛道 lifeMonths 定黄金期、按 decayPerMonth 定斜率（软件 .004 / 硬件 .008 / 游戏 .014 每月）。
  // 两个旋钮（档位扫描后固定，注释写实测依据）：
  //   LIFECYCLE_PRIME_RATE —— 黄金期 = 预计生命周期 × 该比例。**实测档位表（516 月长局 / 24 条策略）**：
  //     .35 → 4 存活 2.63× ｜ **.50 → 4 存活 2.47×（采用）** ｜ .65 → 4 存活 2.69× ｜ .80 → 4 存活 2.95× ｜ 1.0 → 4 存活 2.91×
  //     取 1.0 等于"整个生命周期都不衰减"，软件会变成永续现金牛、领先倍数上翘；.50 是"差异最大且领先倍数不劣于改前基线(2.48×)"的档。
  //     衰减斜率另做过 ×0.7 / ×1 / ×1.5 / ×2 四档扫描，存活集合恒定（4/24），说明斜率不是当前卡点，故沿用赛道档案原值不另设旋钮。
  //   LIFECYCLE_DECAY_FLOOR —— 需求下限，与改前一致的 .4（不额外加码，避免二次打击自研路线）。
  // 实测效果（改前 → 改后，仅自研路线受影响，代理/地产/项目路线逐位相同）：
  //   首款软件自研 216 → 311 月 ｜ 软件自研加竞标 291 → 368 月 ｜ 首款游戏自研 308 → 297 月 ｜ 首款硬件自研 516 月存活不变（现金 −0.4%）。
  //   即"软件能卖很多年、游戏只有半年窗口"第一次真的体现在结算里。
  // 老存档 / 无赛道档案的记录（代理品、缺字段）走 legacy 分支，行为与改前逐字节一致。
  var LIFECYCLE_PRIME_RATE=.5,LIFECYCLE_DECAY_FLOOR=.4,LIFECYCLE_LEGACY_PRIME=36,LIFECYCLE_LEGACY_STEP=.1;
  function productLifecycle(state,record){
    var anchor=String(record.relaunchedAt||record.released||(record.releasedYear?record.releasedYear+'年1月':'')),
        parts=anchor.match(/(\d+)年(\d+)月/),
        age=parts?Math.max(0,(state.year-Number(parts[1]))*12+state.month-Number(parts[2])):0,
        bonus=Math.min(12,Math.max(0,Number(record.lifecycleBonusMonths)||0)),
        // 用 trackProfiles[type] 直接取，不能用 trackProfile(type)——后者对未知类型会回落到 software，
        // 会让"没有 type 的老存档记录"也走新曲线，产生静默跳变。
        prof=(record&&record.type&&window.OperationsGame&&OperationsGame.trackProfiles)?OperationsGame.trackProfiles[record.type]:null;
    if(!prof||!Number.isFinite(prof.lifeMonths)){
      var legacy=LIFECYCLE_LEGACY_PRIME+bonus;
      return {ageMonths:age,primeMonths:legacy,remainingMonths:Math.max(0,legacy-age),
        factor:Math.max(.4,Math.round((1-Math.ceil(Math.max(0,age-legacy)/6)*LIFECYCLE_LEGACY_STEP)*10)/10)};
    }
    var prime=Math.round((prof.lifeMonths||36)*LIFECYCLE_PRIME_RATE)+bonus,
        decay=Number.isFinite(prof.decayPerMonth)?prof.decayPerMonth:.004,
        factor=Math.max(LIFECYCLE_DECAY_FLOOR,Math.round((1-decay*Math.max(0,age-prime))*1000)/1000);
    // track 字段对外保持老 key 兼容（hardware / game / software），玩家成就/榜单/审计靠这个字符串识别赛道。
    // 五轨化后实际 type 是 hardware-pc / hardware-game / game-pc / game-gameconsole，但展示口径仍按 3 大类。
    var trackDisplay=prof.id;
    if(trackDisplay==='hardware-pc')trackDisplay='hardware';
    else if(trackDisplay==='game-pc')trackDisplay='game';
    return {ageMonths:age,primeMonths:prime,remainingMonths:Math.max(0,prime-age),factor:factor,
      track:trackDisplay,trackName:prof.name,lifeMonths:prof.lifeMonths,decayPerMonth:decay,bonusMonths:bonus,
      maintenanceCount:Number(record.maintenanceCount)||0,maintenanceDemandBoost:Number(record.maintenanceDemandBoost)||0};
  }
  // 细节③（2026-09-24）：销量归因——把黑盒需求公式拆给玩家看（纯读，UI 消费）。
  // 返回各因子的当前值与乘数贡献，产品线页/调价弹窗可直接渲染。
  function demandAttribution(state,record){
    ensure(state);
    var own=record&&record.id&&state.operations&&Array.isArray(state.operations.products)?state.operations.products.find(function(p){return p.id===record.id}):null;
    var m=state.market||{};
    var eco=1;if(own&&own.ecosystem&&own.ecosystem.kind==='npc_product')eco=ecosystemStatus(state,own).volume;
    // 自研主机生态（2026-09-25）：绑定自有主机的游戏机游戏吃装机量加成（纯读派生，1.0—1.45）。
    if(own&&own.type==='game-gameconsole'&&window.OperationsGame&&OperationsGame.consoleAttachBoost)eco*=OperationsGame.consoleAttachBoost(state,own);
    if(own&&window.ReportGame&&ReportGame.licenseDemandBonus)eco*=ReportGame.licenseDemandBonus(state,own);
    // 修复（2026-09-24 验收复审）：初版归因有三处口径错误——
    // ① total 漏乘 行业标准(standard) 与 竞争环境(competition)（虚低 ~10%）；
    // ② satisfaction/relations/fans 是**门店层**因子（storeDemandFactor 消费），
    //    不在 productDemand/渠道销量公式里，却混进了产品层清单——玩家连乘对不上 total；
    // ③ 漏展示 获奖(awardBoost) 与 维护(maintenanceBoost)。
    // 现拆两层：product 层进 total；store 层仅展示（玩家在门店诊断里可见其合成）。
    var launchFactor=record.launchDemandMonths>0?((record.launchDemand||100)/100)*(record.launchDemandMonths/(record.launchDemandTotalMonths||2)):1;
    var award=(record.awardDemandMonths>0?1+(record.awardDemandBonus||0):1);
    var maintenance=(record.maintenanceDemandBoost>0?1+(record.maintenanceDemandBoost||0):1);
    return {
      priceElasticity:priceDemand(state,record,record.price),
      marketFit:Math.max(.75,Math.min(1.25,(record.marketFit||100)/100)),
      concept:record.conceptDemand||1,
      lifecycle:(record.releasedYear||record.released||record.relaunchedAt)?productLifecycle(state,record).factor:1,
      ecosystem:Math.round(eco*1000)/1000,
      award:award,
      maintenance:maintenance,
      techDebt:techDebtDemandFactor(record),
      transition:Number.isFinite(Number(record.transitionDemandFactor))?Number(record.transitionDemandFactor):1,
      launch:Math.round(launchFactor*1000)/1000,
      standard:1+productStandardBonus(state,record)/75,
      competition:npcDemandFactor(state),
      // 门店层（仅展示，不计入产品 total）：satisfaction/relations/fans
      storeSatisfaction:satisfactionFactor(m),
      storeRelations:relationsFactor(m),
      storeFans:fansDemandFactor(m),
      total:Math.round(priceDemand(state,record,record.price)*(record.conceptDemand||1)*Math.max(.75,Math.min(1.25,(record.marketFit||100)/100))*award*maintenance*techDebtDemandFactor(record)*((record.releasedYear||record.released||record.relaunchedAt)?productLifecycle(state,record).factor:1)*eco*launchFactor*(Number.isFinite(Number(record.transitionDemandFactor))?Number(record.transitionDemandFactor):1)*(1+productStandardBonus(state,record)/75)*npcDemandFactor(state)*1000)/1000
    };
  }
  function techDebtDemandFactor(record){
    if(!record||record.type!=='software')return 1;
    var debt=Number(record.techDebt);
    return !Number.isFinite(debt)?1:debt>=85?.85:debt>=70?.95:1;
  }
  function productDemand(state,record){var maintenanceBoost=record.maintenanceDemandBoost>0?(1+record.maintenanceDemandBoost):1;
    // 广告余温（2026-09-27）：结束后 3 个月内该产品需求保留投放期商机的 60%/30%/10%——
    // 广告买来的是"记忆"。纯读派生（读 campaigns 历史），不写状态。
    var warmup=campaignWarmupFactor(state,record);
    // 2026-09-24 生态销量系数（阶段 2 落地）：自研产品配套 NPC 平台/产品，按是否同代分档。
    // 配套目标消失（NPC 退市或玩家选了未来产品）→ ×1.0；同代 → ×1.3；落后 ≥2 代 → ×1.1；NPC 已退市 → ×0.6。
    // 仅自研产品有 ecosystem 字段；代理产品没有 → 系数为 1.0。
    var ecoBoost=1;
    if(record&&record.id&&state.operations&&Array.isArray(state.operations.products)){
      var own=state.operations.products.find(function(p){return p.id===record.id});
      if(own&&own.ecosystem&&own.ecosystem.kind==='npc_product'){
        var st=ecosystemStatus(state,own);
        ecoBoost=st.volume;
      }
      // P2 牌照需求增益（2026-09-24）：telecom/cloud/payment/dataprotec 按产品平台与受众叠加
      if(own&&window.ReportGame&&ReportGame.licenseDemandBonus)ecoBoost*=ReportGame.licenseDemandBonus(state,own);
    }
    // 时代淘汰（2026-09-25）：obsolete（品类过时停产清库存）需求 ×0.35——
    // 品类被时代抛弃不是"卖得慢一点"，是没人再要；给清库存窗口但价格重锤。
    // 代理增值服务（2026-09-26）：training 月销 +15%——只对带该服务的代理产品生效；代理分级成长（V2.4）同步叠加。
    var isAgencyRec=!!(state.market&&Array.isArray(state.market.agencies)&&state.market.agencies.indexOf(record)>=0);
    var svcSales=((record.services&&record.services.indexOf('training')>=0)?1.15:1)*(isAgencyRec?(1+agencyTier(record).salesBoost):1);
    var eraFactor=record.status==='obsolete'?0.35:1,transition=Number.isFinite(Number(record.transitionDemandFactor))?Number(record.transitionDemandFactor):1;
    return priceDemand(state,record,record.price)*(record.conceptDemand||1)*Math.max(.75,Math.min(1.25,(record.marketFit||100)/100))*(record.awardDemandMonths>0?1+(record.awardDemandBonus||0):1)*maintenanceBoost*techDebtDemandFactor(record)*(record.releasedYear||record.released||record.relaunchedAt?productLifecycle(state,record).factor:1)*ecoBoost*eraFactor*svcSales*warmup*transition;
  }
  function dealerCommitment(state,product){return product.source==='own'?state.market.dealers.reduce(function(n,d){return n+(d.productId===product.id&&d.monthsLeft>0?Math.max(0,d.quota):0)},0):0}
  function dealerRisk(state,productId,after){var product=ownProduct(state,productId),reserved=product?dealerCommitment(state,{source:'own',id:productId}):0;return {reserved:reserved,addedShortfall:product?Math.max(0,Math.max(0,reserved-Math.max(0,after))-Math.max(0,reserved-product.inventory)):0}}
  function storeAvailable(state,product){return Math.max(0,product.record.inventory-dealerCommitment(state,product))}
  function channelSaleQuote(state,record,qty,rate,fixedQuota,available,unitPrice){var launch=record.launchDemandMonths>0?((record.launchDemand||100)/100)*(record.launchDemandMonths/(record.launchDemandTotalMonths||2)):1,toolingLaunch=Number(record.toolingDemandFactor)>0&&Number(record.toolingDemandFactor)<1?Number(record.toolingDemandFactor):1,fansBoost=fansDemandFactor(state.market),integration=window.CompanyGame?CompanyGame.acquisitionBonus(state,'market'):0,awardBoost=Number.isFinite(record.awardBoost)&&record.awardBoost>0&&Number(record.awardMonths)>0?record.awardBoost:1,demand=(1+productStandardBonus(state,record)/75)*(1+integration)*launch*toolingLaunch*fansBoost*awardBoost*productDemand(state,record)*npcDemandFactor(state),count=Math.min(record.inventory,available===undefined?record.inventory:Math.max(0,available),Math.max(0,Math.floor(qty*(fixedQuota?1:demand))));return {qty:count,revenue:Math.round(count*(unitPrice||record.price)*rate)}}
  function dealerYearlyRow(owner,year){var rows=owner.dealerYearly||(owner.dealerYearly={}),row=rows[year]||(rows[year]={qty:0,revenue:0,deliveries:0,months:{},products:{},missed:0,breach:false});return row}
  function recordChannelSale(state,record,qty,rate,fixedQuota,available,unitPrice){var sale=channelSaleQuote(state,record,qty,rate,fixedQuota,available,unitPrice),count=sale.qty,revenue=sale.revenue;if(!count)return sale;record.inventory-=count;record.sold=(record.sold||0)+count;record.revenue=(record.revenue||0)+revenue;recordProductSale(state,record,count,revenue);
    if(fixedQuota){var annual=dealerYearlyRow(state.market,state.year);annual.qty+=count;annual.revenue+=revenue;annual.deliveries++;annual.months[state.month]=1;annual.products[record.id||'legacy']=1}
    // P3-2 平台分成（2026-09-23）：仅 game 轨渠道零售计提，B2B 订单（deliver）不走此函数天然豁免。
    // 分成不削销量（count 不变）只削收入：revenue 全额入销售口径，commission 同步扣现金并累计到产品/市场档案。
    var _pc=window.OperationsGame&&OperationsGame.platformCommission?OperationsGame.platformCommission(state,record):null,_fee=0;
    if(_pc&&_pc.applies&&_pc.rate>0){_fee=Math.round(revenue*_pc.rate);if(_fee>0){Cash.change(state,-_fee,'平台分成');record.platformCommissionPaid=(record.platformCommissionPaid||0)+_fee;state.market.platformCommissionTotal=((state.market.platformCommissionTotal||0)+_fee);state.market.platformCommissionByPlatform=state.market.platformCommissionByPlatform||{};state.market.platformCommissionByPlatform[_pc.platform]=((state.market.platformCommissionByPlatform[_pc.platform]||0)+_fee);sale.commission=_fee;sale.commissionRate=_pc.rate;sale.platform=_pc.platformName;}}
    Cash.change(state,revenue,"产品销售");state.market.monthlyRevenue+=revenue;state.market.totalRevenue+=revenue;return sale}
  // 低单价快消品（如 1984 年 ¥80 计算器/DOS软件）薄利多销系数：单价低于 600×年代指数 时按单价反比放大出货件数（上限 8×），
  // 高单价整机/硬件（≥600×年代指数）系数恒为 1× 零扰动；预览与实结共用此逻辑。
  function lowPriceVolumeBoost(state,record){
    var era=window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(state&&state.year||1984):1;
    var price=Math.max(1,Number(record&&record.price)||0),ref=600*era;
    return price<ref?Math.max(1,Math.min(8,Math.round(ref/price))):1;
  }
  function sellAcross(state,target,preview){var list=catalog(state).map(function(p){return item(state,p.key)}).filter(function(p){return storeAvailable(state,p)>0}),remaining=target,total={qty:0,revenue:0};list.forEach(function(p,i){var slotQty=Math.ceil(remaining/(list.length-i)),boost=lowPriceVolumeBoost(state,p.record),qty=slotQty*boost,available=storeAvailable(state,p),sale=preview?channelSaleQuote(state,p.record,qty,1,false,available):recordChannelSale(state,p.record,qty,1,false,available);remaining=Math.max(0,remaining-Math.ceil(sale.qty/boost));total.qty+=sale.qty;total.revenue+=sale.revenue});return total}
  // ── NPC 代理自研产品（2026-09-25）：竞争企业反过来经销玩家的货 ──────────────
  // 设计：与"经销商目录"（玩家主动签渠道）互补——这里是 NPC 主动发邀约：
  // 它看中你某款自研产品的评审分，提出按批发价包销 N 件/月 × 12 月。
  // 玩家可拒绝（嫌压价）或接受（稳定出货渠道）。走独立结算通道 npcAgency，
  // 不碰 dealers / setPlayerShare（份额守恒断言零接触）。
  function npcAgencyState(state){var m=ensure(state).market;if(!Array.isArray(m.npcAgencies))m.npcAgencies=[];if(!Array.isArray(m.npcAgencyHistory))m.npcAgencyHistory=[];if(!Array.isArray(m.npcAgencyOffers))m.npcAgencyOffers=[];if(!Number.isFinite(m.npcAgencySeq))m.npcAgencySeq=0;
    // P1-A5 旧档迁移（2026-11-30 修复审查）：修复前签约的包销记录 unitPrice 存的是「售价×rate」（结算再乘一次 rate → 少付）。
    // 判定依据：旧口径记录满足 unitPrice === round(产品售价×rate)（它来自预览的 q.unit），新口径记录 unitPrice === 产品售价。
    // 只有满足旧口径等式的才除回售价——不能无条件除，否则新签的记录会被改坏。price 取不到时不动。
    m.npcAgencies.forEach(function(a){
      if(!a||a.status==='retired'||!Number.isFinite(a.unitPrice)||!Number.isFinite(a.rate)||a.rate<=0)return;
      var product=ownProduct(state,a.productId),price=product?Number(product.price):NaN;
      if(!Number.isFinite(price)||price<=0)return;
      if(a.unitPrice!==price&&Math.abs(a.unitPrice-Math.round(price*a.rate))<=1)a.unitPrice=price;
    });
    return m}
  var NPC_AGENCY_RATE=.76,NPC_AGENCY_MIN_SCORE=24,NPC_AGENCY_MARGIN=.12;
  function npcAgencyEligible(state,product){return !!(product&&product.status!=='retired'&&(product.review&&product.review.total||0)>=NPC_AGENCY_MIN_SCORE)}
  // 邀约生成：每 4 个月一次，评估资产最雄厚的 1-2 家未合作 NPC 发起。
  function ensureNpcAgencyOffers(state){
    var m=npcAgencyState(state);
    if(m.npcAgencyOfferMonth===state.months)return m.npcAgencyOffers;
    m.npcAgencyOfferMonth=state.months;
    if(state.months%4!==0)return m.npcAgencyOffers;
    // 口碑分档（2026-09-25 用户诉求"口碑好应有更多 NPC 来代理"）：
    // 评审分决定本轮最多几家 NPC 同时发邀约，以及批发费率台阶——
    //   ≥33（口碑级）：最多 3 家，费率 .82/.80/.78（各家按资产出价，彼此竞价）
    //   ≥28（优秀）：最多 2 家，.80/.78
    //   ≥24（达标）：1 家，.76
    // 多家邀约同一款产品时费率随竞争上浮，玩家可挑条件最好的一家。
    var tiers=[[33,3],[28,2],[24,1]];
    var products=((state.operations||{}).products||[]).filter(function(p){return npcAgencyEligible(state,p)&&!m.npcAgencies.some(function(a){return a.productId===p.id&&a.monthsLeft>0})&&!m.npcAgencyOffers.some(function(o){return o.productId===p.id&&o.status==='pending'})});
    if(!products.length)return m.npcAgencyOffers;
    products.sort(function(a,b){return (b.review&&b.review.total||0)-(a.review&&a.review.total||0)});
    var product=products[0],review=product.review.total;
    var tier=tiers.filter(function(x){return review>=x[0]})[0]||[24,1];
    var maxNpc=tier[1];
    var candidates=m.competitors.filter(function(c){return c.status!=='exited'&&c.asset>=150000&&!m.npcAgencies.some(function(a){return a.npcId===c.id&&a.monthsLeft>0})});
    if(!candidates.length)return m.npcAgencyOffers;
    candidates.sort(function(a,b){return b.asset-a.asset});
    // 同一家 NPC 不重复发同一产品；每轮最多 maxNpc 家（受候选数限制）
    var issued=Math.min(maxNpc,candidates.length);
    for(var k=0;k<issued;k++){
      var npc=candidates[k];
      // 费率台阶：基础 .76，第 k 家为证明实力加价 —— 0 家 .76 / 1 家 .78 / 2 家 .80；
      // 口碑级（3 家）封顶 .82。多家竞争 = 玩家坐收竞价。
      // 费率台阶（多家竞争时逐家抬价，第一家从 .78 起；单家维持 .76）：
      var rates=[.78,.80,.82],baseRate=issued===1&&k===0?NPC_AGENCY_RATE:(rates[k]||.82);
      var allyBonus=npcRelationTier(npc).packageBonus||0,rate=Math.min(.85,Math.round((baseRate+allyBonus)*100)/100);
      var quota=Math.max(15,Math.round(review*1.35+npc.awareness/4));
      m.npcAgencySeq++;
      m.npcAgencyOffers.unshift({id:'NA-'+(state.months+1)+'-'+m.npcAgencySeq,npcId:npc.id,npcName:npc.name,productId:product.id,productName:product.name,review:review,quota:quota,rate:rate,months:12,estimate:Math.round(product.price*rate*quota*12),status:'pending',created:state.year+'年'+state.month+'月'});
    }
    m.npcAgencyOffers=m.npcAgencyOffers.slice(0,8);
    return m.npcAgencyOffers
  }
  function npcAgencyOfferPreview(state,offerId){
    var m=npcAgencyState(state),offer=m.npcAgencyOffers.find(function(x){return x.id===offerId});
    if(!offer)return {ok:false,message:'邀约不存在'};
    if(offer.status!=='pending')return {ok:false,message:'该邀约已处理'};
    var product=ownProduct(state,offer.productId);
    if(!product||product.status==='retired')return {ok:false,message:'产品已退市，邀约失效'};
    var quota=Math.max(6,Math.round(product.review.total/2+offer.rate*0)),useQuota=offer.quota;
    var unit=Math.round(product.price*offer.rate),monthly=unit*useQuota,total=monthly*offer.months;
    return {ok:true,offer:offer,product:product,unit:unit,quota:useQuota,months:offer.months,monthly:monthly,total:total,margin:Math.round((unit-(window.OperationsGame?OperationsGame.baseUnitCost(state,product):0))/Math.max(1,unit)*100)}
  }
  function acceptNpcAgency(state,offerId){
    var q=npcAgencyOfferPreview(state,offerId);
    if(!q.ok)return q;
    var m=state.market;
    q.offer.status='accepted';
    // P1-A5（2026-11-30 修复审查）：unitPrice 必须存「产品售价」而非预览的 q.unit（= 售价×rate）。
    // 结算 channelSaleQuote 会再乘一次 rate，旧写法等于 售价×rate² —— 预览承诺 20746/月，实结 17012（少 18%）。
    // 经销商路径（signDealer → d.unitPrice = price）一直是对的，这里对齐它。
    m.npcAgencies.unshift({id:q.offer.id,npcId:q.offer.npcId,npcName:q.offer.npcName,productId:q.offer.productId,productName:q.offer.productName,quota:q.quota,rate:q.offer.rate,unitPrice:q.product.price,monthsLeft:q.months,missed:0,fulfilled:0,sold:0,revenue:0,lastRevenue:0});
    m.npcAgencyHistory.unshift({date:state.year+'年'+state.month+'月',npc:q.offer.npcName,product:q.offer.productName,action:'签约',quota:q.quota,rate:q.offer.rate});
    m.npcAgencyHistory=m.npcAgencyHistory.slice(0,24);
    return {ok:true,message:q.offer.npcName+' 开始包销《'+q.offer.productName+'》',preview:q}
  }
  function declineNpcAgency(state,offerId){
    var m=npcAgencyState(state),offer=m.npcAgencyOffers.find(function(x){return x.id===offerId});
    if(!offer||offer.status!=='pending')return {ok:false,message:'邀约不存在或已处理'};
    offer.status='declined';
    m.npcAgencyHistory.unshift({date:state.year+'年'+state.month+'月',npc:offer.npcName,product:offer.productName,action:'婉拒',quota:0,rate:offer.rate});
    return {ok:true,message:'已婉拒 '+offer.npcName+' 的包销邀约'}
  }
  // 月结：NPC 从玩家库存按批发价提货（走 recordChannelSale 同一出口记账），断供 3 次解约。
  function settleNpcAgencies(state,notices){
    var m=npcAgencyState(state);
    ensureNpcAgencyOffers(state);
    m.npcAgencies.forEach(function(a){
      a.monthsLeft--;a.lastRevenue=0;
      var product=ownProduct(state,a.productId);
      if(product&&product.status!=='retired'&&product.inventory>=a.quota){
        var sale=recordChannelSale(state,product,a.quota,a.rate,true,undefined,a.unitPrice);
        a.sold+=sale.qty;a.revenue+=sale.revenue;a.lastRevenue=sale.revenue;a.fulfilled++;a.missed=0;
        m.channelHistory.unshift({year:state.year,month:state.month,npcAgency:a.npcName,productId:a.productId,qty:sale.qty,revenue:sale.revenue});
      }else{a.missed++;notices.push(a.npcName+'包销《'+a.productName+'》本月未能提货'+(product&&product.status==='retired'?'（产品已退市）':'（库存不足）'))}
      if(a.monthsLeft<=0){notices.push(a.npcName+'与《'+a.productName+'》的包销合作期满，累计回款 ¥'+Math.round(a.revenue).toLocaleString());m.npcAgencyHistory.unshift({date:state.year+'年'+state.month+'月',npc:a.npcName,product:a.productName,action:'期满',quota:a.sold,revenue:a.revenue})}
      if(a.missed>=3){notices.push(a.npcName+'因连续三个月断供终止包销');m.npcAgencyHistory.unshift({date:state.year+'年'+state.month+'月',npc:a.npcName,product:a.productName,action:'解约',quota:a.sold,revenue:a.revenue})}
    });
    m.channelHistory=m.channelHistory.slice(0,36);
    m.npcAgencies=m.npcAgencies.filter(function(a){return a.monthsLeft>0&&a.missed<3});
  }
  // ── 年度科技展会（V2.3 2026-12-02）：每年 9–10 月主动布展 + 选品参展（含在研 Demo 首秀）──
  var EXPO_TIERS={
    standard:{id:'standard',name:'标准展位',baseCost:6000,slots:1,mult:1,repMin:0,desc:'标配展台与产品演示区，适合初创团队低成本曝光。'},
    hall:{id:'hall',name:'特装展馆',baseCost:18000,slots:2,mult:1.65,repMin:0,desc:'双产品特装体验区，吸引媒体报道与大批量客户询单。'},
    keynote:{id:'keynote',name:'主会场主题演讲',baseCost:42000,slots:3,mult:2.45,repMin:20,desc:'旗舰展馆 + 主会场新品发布演讲，极高粉丝爆发与 NPC 包销关注。'}
  };
  function expoMeta(year){
    var y=Number(year)||1984;
    if(y<1992)return {name:'北京电子展销会',venue:'北京展览馆',media:'《计算机世界》',tagline:'海淀电子街的新产品首次集中亮相'};
    if(y<2000)return {name:'中关村电脑节',venue:'中关村科技广场',media:'《中国计算机报》',tagline:'软硬件厂商同台竞技，媒体与经销商云集'};
    if(y<2010)return {name:'中国北京科博会',venue:'中国国际展览中心',media:'《电脑报》',tagline:'互联网与自主硬件走向全国舞台'};
    if(y<2020)return {name:'中关村移动互联网大会',venue:'国家会议中心',media:'《科技日报》',tagline:'移动生态与云端产品争夺亿级用户'};
    return {name:'中关村全球 AI 科技大会',venue:'中关村国际创新中心',media:'《中关村科技前沿》',tagline:'大模型、算力与智能终端定义新纪元'};
  }
  function expoState(state){
    var m=ensure(state).market;
    if(!Array.isArray(m.expoHistory))m.expoHistory=[];
    if(!Number.isFinite(m.expoLastYear))m.expoLastYear=0;
    return m;
  }
  function expoCandidates(state){
    ensure(state);
    var out=[];
    (((state.operations||{}).products)||[]).filter(function(p){return p&&p.status==='active'}).forEach(function(p){
      out.push({key:'o:'+p.id,id:p.id,kind:'own',name:p.name,typeName:p.typeName||'自研产品',score:Number(p.score)||60,review:(p.review&&p.review.total)||24,price:Number(p.price)||0,inventory:Number(p.inventory)||0});
    });
    var proj=state.operations&&state.operations.project;
    if(proj&&proj.status!=='cancelled'&&Number(proj.progress)>=40){
      out.push({key:'proj:current',id:'current',kind:'demo',name:proj.name+'（在研 Demo）',rawName:proj.name,typeName:'未上市新品首秀',progress:Number(proj.progress)||40,marketFit:Number(proj.marketFit)||100});
    }
    (state.market.agencies||[]).filter(function(a){return a&&agencyStatus(state,a)==='active'&&!agencyUnavailable(state,a)&&!agencyExpired(state,a)}).forEach(function(a){
      out.push({key:'a:'+a.id,id:a.id,kind:'agency',name:a.name,typeName:'代理产品',score:58,review:0,price:Number(a.price)||0,inventory:Number(a.inventory)||0});
    });
    return out;
  }
  function expoStatus(state){
    var m=expoState(state),y=Number(state.year)||1984,mo=Number(state.month)||1;
    var inWindow=mo===9||mo===10,attendedThisYear=m.expoLastYear===y,open=inWindow&&!attendedThisYear;
    var monthsUntil=open?0:inWindow?(12-mo+9):(mo<9?(9-mo):(12-mo+9));
    var eraScale=Math.max(1,Math.min(3,Math.sqrt(window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(y):1)));
    var tiers=['standard','hall','keynote'].map(function(id){
      var t=EXPO_TIERS[id],cost=Math.ceil(t.baseCost*eraScale/100)*100;
      return Object.assign({},t,{cost:cost});
    });
    return {open:open,inWindow:inWindow,attendedThisYear:attendedThisYear,monthsUntil:monthsUntil,year:y,month:mo,meta:expoMeta(y),tiers:tiers,candidates:expoCandidates(state),history:m.expoHistory};
  }
  function safeHeadline(company,star,expoName,tierId,hasDemo,hasOwn){
    var co=company||'创业团队';
    if(tierId==='keynote'&&hasOwn)return co+'携《'+star+'》亮相'+expoName+'主会场主题演讲，引发全场热议！';
    if(hasDemo)return co+'在'+expoName+'首次公开《'+star+'》实机 Demo，未发先热备受期待！';
    if(hasOwn)return co+'自主产品《'+star+'》在'+expoName+'人气爆棚，现场询单不断！';
    return co+'亮相'+expoName+'，品牌曝光与渠道人脉同步跃升。';
  }
  function expoPreview(state,tierId,productKeys){
    var st=expoStatus(state),m=state.market,tier=st.tiers.find(function(x){return x.id===tierId})||st.tiers[0];
    var keys=Array.from(new Set(Array.isArray(productKeys)?productKeys:[])).filter(Boolean);
    var candMap={};st.candidates.forEach(function(c){candMap[c.key]=c});
    var picked=keys.map(function(k){return candMap[k]}).filter(Boolean);
    var hasOwn=st.candidates.some(function(c){return c.kind==='own'||c.kind==='demo'});
    var invalidKey=keys.length!==picked.length;
    var message=st.attendedThisYear?'今年已参加过年度科技展会，明年 9 月再开放':!st.inWindow?'年度科技展会每年 9—10 月开放报名（距下届还有 '+st.monthsUntil+' 个月）':invalidKey?'所选参展产品无效或已下架':picked.length>tier.slots?tier.name+'最多携带 '+tier.slots+' 款展品':(tier.id==='keynote'&&(state.rep||0)<tier.repMin&&!hasOwn)?'主会场主题演讲需公司声望 ≥ '+tier.repMin+' 或拥有自研产品':state.cash<tier.cost?'现金不足，还缺 ¥'+(tier.cost-state.cash).toLocaleString():'';
    var roll=Random?Random.seeded(state,'expo|'+st.year+'|'+tier.id+'|'+picked.map(function(x){return x.key}).sort().join(','),21):((st.year*7+picked.length*3)%21);
    var buzz=0.9+roll/100;
    var ownItems=picked.filter(function(c){return c.kind==='own'});
    var demoItem=picked.find(function(c){return c.kind==='demo'})||null;
    var agencyItems=picked.filter(function(c){return c.kind==='agency'});
    var productBuzz=picked.length?picked.reduce(function(n,c){return n+(c.kind==='own'?Math.max(.75,(c.score||60)/60):c.kind==='demo'?1.15:.65)},0):.55;
    var avgOwnScore=ownItems.length?Math.round(ownItems.reduce(function(n,c){return n+c.score},0)/ownItems.length):(demoItem?75:55);
    var visitors=Math.round((900+(m.awareness||12)*18)*tier.mult*Math.max(.7,productBuzz)*buzz);
    var awarenessGain=Math.min(100-(m.awareness||0),Math.max(2,Math.round((3+productBuzz*2.8)*tier.mult)));
    var fansGain=Math.max(0,Math.round((ownItems.length*15+((demoItem?1:0)*12)+agencyItems.length*4+(picked.length?4:2))*tier.mult*(0.8+avgOwnScore/100)*buzz));
    var repGain=Math.min(100-(state.rep||0),tier.id==='keynote'?(ownItems.length||demoItem?3:2):tier.id==='hall'?(ownItems.length||demoItem?2:1):(ownItems.length||demoItem?1:0));
    var relationsGain=Math.min(100-(m.relations||0),Math.max(2,Math.round(3*tier.mult)));
    var demoFitGain=demoItem?Math.min(150-(demoItem.marketFit||100),tier.id==='keynote'?10:tier.id==='hall'?7:4):0;
    var sellable=ownItems.concat(agencyItems).slice(0,2);
    var plannedOrders=sellable.map(function(c,idx){
      var qty=Math.max(12,Math.min(90,Math.round((12+(c.kind==='own'?(c.score||60)/7:7))*tier.mult*buzz)));
      var cust=customers[(state.months+idx*2+st.year)%customers.length];
      return {productKey:c.key,productName:c.name,customer:cust,qty:qty,unitPrice:c.price,total:qty*c.price,kind:c.kind};
    });
    var sparkNpcOffer=null;
    if((tier.id==='hall'||tier.id==='keynote')&&ownItems.length){
      var agList=Array.isArray(m.npcAgencies)?m.npcAgencies:[],agOffers=Array.isArray(m.npcAgencyOffers)?m.npcAgencyOffers:[];
      var star=ownItems.slice().sort(function(a,b){return b.review-a.review})[0];
      if(star&&star.review>=NPC_AGENCY_MIN_SCORE&&!agList.some(function(a){return a.productId===star.id&&a.monthsLeft>0})&&!agOffers.some(function(o){return o.productId===star.id&&o.status==='pending'})){
        var npc=(m.competitors||[]).filter(function(c){return c.status!=='exited'&&c.asset>=150000&&!agList.some(function(a){return a.npcId===c.id&&a.monthsLeft>0})}).sort(function(a,b){return b.asset-a.asset})[0];
        if(npc){
          var rate=tier.id==='keynote'?.82:.78,quota=Math.max(15,Math.round(star.review*1.35+npc.awareness/4));
          sparkNpcOffer={npcId:npc.id,npcName:npc.name,productId:star.id,productName:star.name,review:star.review,quota:quota,rate:rate,months:12,estimate:Math.round(star.price*rate*quota*12)};
        }
      }
    }
    var starName=ownItems[0]?ownItems[0].name:demoItem?demoItem.rawName:agencyItems[0]?agencyItems[0].name:(state.company||'本公司');
    var headline=st.meta.media+'报道：'+safeHeadline(state.company,starName,st.meta.name,tier.id,!!demoItem,!!ownItems.length);
    var safetyCash=(state.companyFinance&&state.companyFinance.safetyCash)||0;
    return {
      ok:!message,message:message,meta:st.meta,tier:tier,cost:tier.cost,
      cashBefore:state.cash,cashAfter:state.cash-tier.cost,safetyCash:safetyCash,belowSafety:state.cash-tier.cost<safetyCash,
      picked:picked,visitors:visitors,awarenessGain:awarenessGain,fansGain:fansGain,repGain:repGain,relationsGain:relationsGain,
      demoFitGain:demoFitGain,demoName:demoItem?demoItem.rawName:'',plannedOrders:plannedOrders,
      orderTotal:plannedOrders.reduce(function(n,x){return n+x.total},0),sparkNpcOffer:sparkNpcOffer,headline:headline
    };
  }
  function attendExpo(state,tierId,productKeys){
    var q=expoPreview(state,tierId,productKeys);
    if(!q.ok)return q;
    var m=expoState(state),date=state.year+'年'+state.month+'月';
    Cash.change(state,-q.cost,'科技展会');
    m.awareness=Math.min(100,(m.awareness||0)+q.awarenessGain);
    m.fans=(Number(m.fans)||0)+q.fansGain;
    state.rep=Math.min(100,(state.rep||0)+q.repGain);
    m.relations=Math.min(100,(m.relations||0)+q.relationsGain);
    if(q.demoFitGain&&state.operations&&state.operations.project){
      state.operations.project.marketFit=Math.min(150,(Number(state.operations.project.marketFit)||100)+q.demoFitGain);
    }
    var createdOrders=[];
    q.plannedOrders.forEach(function(po,idx){
      var order={id:'SO-EXPO-'+state.year+'-'+(m.orders.length+idx+1),customer:po.customer,productKey:po.productKey,productName:po.productName,qty:po.qty,unitPrice:po.unitPrice,total:po.total,monthsLeft:2,status:'open',expoYear:state.year};
      m.orders.unshift(order);createdOrders.push(order);
    });
    var createdNpcOffer=null;
    if(q.sparkNpcOffer){
      var mAg=npcAgencyState(state);
      mAg.npcAgencySeq++;
      createdNpcOffer=Object.assign({id:'NA-EXPO-'+state.year+'-'+mAg.npcAgencySeq,status:'pending',created:date},q.sparkNpcOffer);
      mAg.npcAgencyOffers.unshift(createdNpcOffer);
      mAg.npcAgencyOffers=mAg.npcAgencyOffers.slice(0,8);
    }
    m.expoLastYear=state.year;
    var record={
      year:state.year,date:date,expoName:q.meta.name,venue:q.meta.venue,tierId:q.tier.id,tierName:q.tier.name,cost:q.cost,
      products:q.picked.map(function(x){return x.name}),visitors:q.visitors,
      awarenessGain:q.awarenessGain,fansGain:q.fansGain,repGain:q.repGain,relationsGain:q.relationsGain,
      demoFitGain:q.demoFitGain,demoName:q.demoName,orders:createdOrders.map(function(o){return {id:o.id,customer:o.customer,productName:o.productName,qty:o.qty,total:o.total}}),
      orderTotal:q.orderTotal,npcOffer:createdNpcOffer,headline:q.headline
    };
    m.expoHistory.unshift(record);
    if(m.expoHistory.length>20)m.expoHistory=m.expoHistory.slice(0,20);
    m.history.unshift({date:date,text:'参加'+q.meta.name+'（'+q.tier.name+'），观展 '+q.visitors.toLocaleString()+' 人次，粉丝 +'+q.fansGain});
    if(state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:date,type:'市场',text:q.headline});
    return {ok:true,message:'参展'+q.meta.name+'圆满完成！吸引 '+q.visitors.toLocaleString()+' 人次观展',result:record,preview:q};
  }
  function settleChannels(state,notices){settleFans(state,notices);var m=state.market,store=m.store,plan,chosen=store.strategy;if(store.pendingLevel){store.monthsLeft--;if(store.monthsLeft<=0){store.level=store.pendingLevel;store.pendingLevel=0;notices.push('销售店扩建完成：'+storeLevels[store.level].name)}}plan=storeLevels[store.level];var hadCredit=store.rentCreditMonths>0,hasStock=storeStockOnHand(state)>0,rentDue=storeRentDue(state);if(store.rentCreditMonths>0)store.rentCreditMonths--;store.lastSales=0;store.lastRevenue=0;if(chosen!=='pause'){if(!hasStock&&!hadCredit&&(store.level>1||store.totalSales>0))notices.push('直营无在库商品，本月不产生门店租金，补货后自动恢复');if(state.cash<rentDue){state.rep=Math.max(0,state.rep-1);store.lastAchievement=0;notices.push('销售店因租金不足暂停营业，下月按未达成计租（半租）')}else{Cash.change(state, -((rentDue)), "门店租金");var factor=storeDemandFactor(state,m.awareness),effectiveMultiplier=Number.isFinite(store.strategyMultiplier)?store.strategyMultiplier:storeStrategies[chosen].multiplier,target=storeSalesTarget(state,plan.capacity,factor,effectiveMultiplier),sale=sellAcross(state,target);store.lastAchievement=target?Math.min(1,sale.qty/target):0;store.lastSales=sale.qty;store.lastRevenue=sale.revenue;store.totalSales+=sale.qty;store.totalRevenue+=sale.revenue;if(sale.qty)store.history.unshift({date:state.year+'年'+state.month+'月',text:'直营销售 '+sale.qty+' 件，收入 ¥'+sale.revenue.toLocaleString()})}}var traffic=Math.max(80,Math.round((plan.area*.8+m.awareness*12+m.share*18)*(chosen==='promote'?1.3:1)));store.performanceHistory.unshift({date:state.year+'年'+state.month+'月',strategy:chosen,traffic:traffic,conversion:Math.round(store.lastSales/traffic*1000)/10,sales:store.lastSales,revenue:store.lastRevenue});store.performanceHistory=store.performanceHistory.slice(0,12);if(store.strategyMonths&&!--store.strategyMonths&&store.strategy!=='pause'){store.strategy='balanced';store.strategyMultiplier=storeStrategies.balanced.multiplier;}m.dealers.forEach(function(d){d.monthsLeft--;d.lastRevenue=0;var product=ownProduct(state,d.productId);if(product&&product.inventory>=d.quota){var sale=recordChannelSale(state,product,d.quota,d.rate,true,undefined,d.unitPrice);d.sold+=sale.qty;d.revenue+=sale.revenue;d.lastRevenue=sale.revenue;d.fulfilled++;d.missed=0;m.relations=Math.min(100,m.relations+1);m.channelHistory.unshift({year:state.year,month:state.month,dealerId:d.id,dealer:d.name,productId:d.productId,qty:sale.qty,revenue:sale.revenue})}else{d.missed++;m.dealerFailures.unshift({year:state.year,month:state.month,dealerId:d.id,dealer:d.name,consecutive:d.missed,terminated:d.missed>=3});m.relations=Math.max(-20,m.relations-1);notices.push(d.name+'本月未能按约提货')}if(d.missed>=3)notices.push(d.name+'因连续断供终止经销合同')});m.dealers=m.dealers.filter(function(d){return d.monthsLeft>0&&d.missed<3})}
  function npcProductMarketState(state){var m=npcState(state);if(!Array.isArray(m.npcProductAcquisitions))m.npcProductAcquisitions=[];return m}
  function npcProductById(state,id){return npcProductMarketState(state).npcReleases.find(function(p){return p.id===id})||null}
  function npcProductAgencyPreview(state,id){
    var m=npcProductMarketState(state),p=npcProductById(state,id),npc=p&&m.competitors.find(function(c){return c.id===p.npcId}),item=p&&npcCatalogItem(p),signed=p&&m.agencies.some(function(a){return a.npcReleaseId===p.id});
    if(!p||p.status!=='released')return {ok:false,message:'该 NPC 产品当前不在在售目录'};
    if(npc&&npc.bankrupt)return {ok:false,message:'该企业已失去持续供货能力'};
    if(signed)return {ok:false,message:'该产品已经签订代理合同'};
    var priceIndex=window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(state.year):1,price=Math.max(1,Math.round(Number(p.lastPrice)||((item&&item.retail)||1000)*priceIndex)),quality=Math.max(0,Math.min(100,Number(p.quality)||60)),cost=Math.max(1,Math.round(price*.55)),rawFee=Math.max(5000,Math.round((price*8+quality*80)/100)*100),relTier=npcRelationTier(npc),fee=Math.max(5000,Math.round(rawFee*(1-relTier.feeCut)/100)*100),totalSold=(p.salesHistory||[]).reduce(function(n,row){return n+(row.qty||0)},0),strategy=npcProductStrategy(npc);
    var offer={id:'npc-'+p.id,name:p.productName,type:p.category||'科技产品',supplier:p.npc+' · 自研产品',cost:cost,price:price,fee:fee,from:Number(p.releasedYear)||state.year,to:item&&item.to||null,stability:Math.min(98,75+Math.round(((npc&&npc.awareness)||30)/5)),desc:strategy.name+' · '+strategy.description+' · 实际销量 '+totalSold+' 件 · 当前可供货 '+(p.inventory||0)+' 件。',npcReleaseId:p.id,npcId:p.npcId};
    return {ok:true,message:'',offer:offer,product:p,npc:npc,strategy:strategy,relationTier:relTier,allyFeeDiscount:Math.round(relTier.feeCut*100),allyRestockDiscount:Math.round(relTier.restockCut*100),rawFee:rawFee,canAfford:state.cash>=fee,stock:p.inventory||0,price:price,cost:cost,fee:fee}
  }
  function npcProductAgencyOffers(state){var m=npcProductMarketState(state);return m.npcReleases.filter(function(p){return p.status==='released'&&!m.agencies.some(function(a){return a.npcReleaseId===p.id})}).sort(function(a,b){return (b.releaseMonth||0)-(a.releaseMonth||0)}).slice(0,8).map(function(p){return npcProductAgencyPreview(state,p.id)})}
  function signNpcProductAgency(state,id){
    var q=npcProductAgencyPreview(state,id);if(!q.ok)return q;if(!q.canAfford)return {ok:false,message:'现金不足，无法支付代理费'};
    var m=npcProductMarketState(state),offer=q.offer;Cash.change(state,-q.fee,'代理签约');m.agencies.push(Object.assign({inventory:0,monthsLeft:12,sold:0,revenue:0,salesHistory:[],status:'active',transitionMonths:0,renewals:0,signFee:q.fee},offer));
    if(q.npc)q.npc.asset=(Number(q.npc.asset)||0)+q.fee;
    m.history.unshift({date:state.year+'年'+state.month+'月',text:'签约代理 NPC 自研产品《'+offer.name+'》'});return {ok:true,message:'代理签约成功；备货将直接转移对方真实库存',agency:m.agencies[m.agencies.length-1],preview:q}
  }
  function npcProductAcquisitionPreview(state,id){
    var m=npcProductMarketState(state),p=npcProductById(state,id),npc=p&&m.competitors.find(function(c){return c.id===p.npcId});
    if(!p||p.status!=='released')return {ok:false,message:'该产品不可收购或已经完成收购'};
    if(m.agencies.some(function(a){return a.npcReleaseId===p.id&&a.status!=='retired'}))return {ok:false,message:'请先终止该产品的代理合同，再评估收购'};
    var sales=(p.salesHistory||[]).slice(0,6),revenue=sales.reduce(function(n,row){return n+(Number(row.revenue)||0)},0),quality=Math.max(0,Math.min(100,Number(p.quality)||60)),inventoryValue=Math.max(0,Number(p.inventoryCost)||0),price=Math.max(20000,Math.round((20000+quality*500+revenue*.5+inventoryValue)/100)*100),safety=state.companyFinance&&Number(state.companyFinance.safetyCash)||0;
    var item=npcCatalogItem(p),type=item?(item.type==='game'?(item.category==='游戏主机'?'hardware-game':(item.platform==='arcade'||item.platform==='terminal')?'game-gameconsole':'game-pc'):(window.OperationsGame&&OperationsGame.canonicalType?OperationsGame.canonicalType(item.type):item.type)):(p.productType||'hardware-pc'),band=window.OperationsGame&&OperationsGame.priceBand?OperationsGame.priceBand(state,type):null,retailPrice=Math.max(1,Number(p.lastPrice)||(item&&item.retail)||1000);
    if(band)retailPrice=Math.max(1,Math.round(Math.max(band.floor,Math.min(band.ceiling,retailPrice))/10)*10);
    var message=state.cash<price?'现金不足，无法支付收购款':state.cash-price<safety?'收购后现金将低于安全线':'';
    return {ok:!message,message:message,product:p,npc:npc,price:price,retailPrice:retailPrice,quality:quality,revenue:revenue,inventory:p.inventory||0,inventoryValue:inventoryValue,afterCash:state.cash-price,safetyCash:safety}
  }
  function acquireNpcProduct(state,id){
    var q=npcProductAcquisitionPreview(state,id);if(!q.ok)return q;
    var m=npcProductMarketState(state),p=q.product,item=npcCatalogItem(p),type=item?(item.type==='game'?(item.category==='游戏主机'?'hardware-game':(item.platform==='arcade'||item.platform==='terminal')?'game-gameconsole':'game-pc'):(window.OperationsGame&&OperationsGame.canonicalType?OperationsGame.canonicalType(item.type):item.type)):(p.productType||'hardware-pc'),inventoryCost=Math.max(0,Number(p.inventoryCost)||0);
    // 收购定价与玩家侧同口径（2026-11-29 修复评审 B-2）：挂进价格带并设 pricedYear，
    // 否则 repriceProducts 次月会把 lastPrice 弹回 basePrice×eraIndex（实测 99→3800）。
    var band=window.OperationsGame&&OperationsGame.priceBand?OperationsGame.priceBand(state,type):null,acqPrice=Math.max(1,Number(p.lastPrice)||(item&&item.retail)||1000);
    if(band)acqPrice=Math.max(1,Math.round(Math.max(band.floor,Math.min(band.ceiling,acqPrice))/10)*10);
    // 收购只转移权益与库存（2026-11-29 修复评审 B-1）：对方历史销量不进玩家档案，
    // 否则分文未收的销量直接变成年度评选荣誉（report.js annualSales 按 salesHistory 归年）。
    var own={id:'ACQ-'+p.id,name:p.productName,type:type,typeName:p.category||(item&&item.category)||'科技产品',theme:item&&item.id||'',themeName:p.category||'收购产品',startedYear:p.releasedYear||state.year,releasedYear:p.releasedYear||state.year,released:(p.releasedYear||state.year)+'年'+state.month+'月',route:'balanced',audience:'consumer',platform:item&&item.platform||'desktop',conceptScore:q.quality,conceptGrade:'B',conceptDemand:1,generation:1,parentId:null,status:'active',score:q.quality,review:{total:Math.max(4,Math.min(40,Math.round(q.quality/2.5)))},price:acqPrice,priceMultiplier:band?Math.round(acqPrice/Math.max(1,band.scaled)*1000)/1000:undefined,pricedYear:state.year,inventory:p.inventory||0,sold:0,revenue:0,invested:q.price,tech:q.quality,creative:q.quality,experience:q.quality,completeness:q.quality,defects:0,marketFit:100,launchDemandMonths:0,launchDemand:100,salesHistory:[],lifecycleHistory:[{date:state.year+'年'+state.month+'月',text:'从 '+p.npc+' 收购产品权益与库存，挂牌价 '+acqPrice.toLocaleString()+' 元'}],acquiredFrom:p.npcId,acquisitionPrice:q.price};
    Cash.change(state,-q.price,'产品收购');state.operations.products.unshift(own);p.status='acquired';p.acquiredBy='player';p.acquiredMonth=state.months;p.inventory=0;p.inventoryCost=0;
    if(q.npc)q.npc.asset=(Number(q.npc.asset)||0)+q.price-inventoryCost;
    m.npcProductAcquisitions.unshift({date:state.year+'年'+state.month+'月',npc:p.npc,productId:p.id,productName:p.productName,price:q.price,inventory:own.inventory});
    if(state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:state.year+'年'+state.month+'月',type:'产品',text:'收购 '+p.npc+' 的《'+p.productName+'》，支付 '+q.price.toLocaleString()+' 元'});
    if(window.OperationsGame)OperationsGame.ensure(state);
    return {ok:true,message:'产品收购完成，权益与库存已转入你的产品线',product:own,preview:q}
  }
  function settleMonth(state){
    ensure(state);var m=state.market,notices=[],budget=window.CompanyGame?CompanyGame.budgetImpact(state):{market:0};
    var period=state.year+'年'+state.month+'月';
    m.monthlyRevenue=m.agencies.concat(((state.operations||{}).products)||[]).reduce(function(sum,product){
      var sale=(product.salesHistory||[]).find(function(row){return row.date===period});
      return sum+(sale?sale.revenue||0:0)
    },0);
    if(budget.market){var awarenessBefore=m.awareness;m.awareness=Math.min(100,m.awareness+budget.market);var awarenessGain=m.awareness-awarenessBefore;notices.push(awarenessGain>0?'市场专项预算：知名度实际 +'+awarenessGain+(awarenessGain<budget.market?'（已按100上限截取）':''):'市场专项预算：知名度已达100，本期未增加')}
    settleAgencies(state,notices);
    settleAgencyServices(state,notices);
    m.orders.forEach(function(o){if(o.status==='open'){o.monthsLeft--;if(o.monthsLeft<0){o.status='overdue';state.rep=Math.max(0,state.rep-1);m.relations=Math.max(-20,m.relations-2);notices.push(o.customer+'订单逾期')}}});
    m.tickets.forEach(function(t){if(t.status==='open'){t.monthsLeft--;if(t.monthsLeft<0){t.status='overdue';state.rep=Math.max(0,state.rep-1);m.relations--;m.satisfaction=Math.max(0,m.satisfaction-5);notices.push(t.customer+'售后工单已超期')}}});
    m.maintenanceJobs.forEach(function(job){job.monthsLeft--;if(job.monthsLeft<=0){var p=ownProduct(state,job.productId),plan=maintenancePlans[job.planId];if(!p)return;
      if(job.kind==='version'||job.kind==='refactor'){
        var date=state.year+'年'+state.month+'月';
        if(p.status==='retired'||p.status==='obsolete'){notices.push('《'+p.name+'》已停产或退市，维护任务仅归档，不新增效果');return}
        if(job.kind==='version'){
          var debtBefore=Math.max(0,Number(p.techDebt)||0);
          p.techDebt=Math.max(0,debtBefore-12);p.maintenanceCount=(Number(p.maintenanceCount)||0)+1;
          p.lifecycleBonusMonths=(Number(p.lifecycleBonusMonths)||0)+12;p.maintenanceDemandBoost=.08;p.maintenanceLast=date;
          p.debtIncidentSeen=p.techDebt>=70;
          var versionResult='版本维护完成：技术债 '+debtBefore+' → '+p.techDebt+'，需求 +8%，生命周期 +12 月';
          p.lifecycleHistory.unshift({date:date,text:versionResult});notices.push('《'+p.name+'》'+versionResult);return;
        }
        var beforeDebt=Math.max(0,Number(p.techDebt)||0),beforeDefects=Math.max(0,Number(p.defects)||0),beforeFit=Number(p.marketFit)||100;
        p.techDebt=Math.max(0,beforeDebt-45);p.defects=Math.max(0,beforeDefects-3);p.marketFit=Math.min(130,beforeFit+4);
        p.refactorCount=(Number(p.refactorCount)||0)+1;p.lastRefactorAt=date;p.debtIncidentSeen=p.techDebt>=70;
        var refactorResult='产品重构完成：技术债 '+beforeDebt+' → '+p.techDebt+'，缺陷 '+beforeDefects+' → '+p.defects+'，契合 '+beforeFit+'% → '+p.marketFit+'%';
        p.lifecycleHistory.unshift({date:date,text:refactorResult});notices.push('《'+p.name+'》'+refactorResult);return;
      }
      if(p&&plan){var before={score:p.score,defects:p.defects,marketFit:p.marketFit},after=maintenanceEffect(p,plan);Object.assign(p,after);var result=plan.name+'完成：品质 +'+(after.score-before.score)+'，缺陷 '+(after.defects-before.defects)+'，契合 +'+(after.marketFit-before.marketFit);p.lifecycleHistory.unshift({date:state.year+'年'+state.month+'月',text:result});notices.push('《'+p.name+'》'+result)}}});
    m.maintenanceJobs=m.maintenanceJobs.filter(function(x){return x.monthsLeft>0});
    settleCampaign(state,notices);settleInventoryHolding(state,notices);settleChannels(state,notices);
    if(window.OperationsGame&&OperationsGame.settleLicenseRoyalties)OperationsGame.settleLicenseRoyalties(state,notices);
    if(m.dealerAwardMonths>0){m.relations=Math.min(100,m.relations+m.channelHistory.filter(function(x){return x.year===state.year&&x.month===state.month}).length);m.dealerAwardMonths--}
    var list=orderCatalog(state),open=m.orders.filter(function(o){return o.status==='open'}).length;
    if(list.length&&open<4){var product=list[state.months%list.length],record=item(state,product.key).record,demand=window.ProgressionGame?ProgressionGame.demandEffect(state):0,launch=record.launchDemandMonths>0?(record.launchDemand||100)/100:1,regionalReach=window.TalentGame&&TalentGame.hasSpecialty(state,'销售部','区域拓展')?1.1:1,qty=Math.max(1,Math.round((12+(state.months%3)*10+demand)*launch*productDemand(state,record)*npcDemandFactor(state)*regionalReach*monthlyDemandMultiplier(state)));var order={id:'SO-'+(state.months+1)+'-'+(m.orders.length+1),customer:customers[state.months%customers.length],productKey:product.key,productName:product.name,qty:qty,unitPrice:product.price,total:product.price*qty,monthsLeft:2,status:'open'};m.orders.unshift(order);notices.push('收到'+order.customer+'的新订单'+(regionalReach>1?'，区域拓展带来更大订单量':monthlyDemandMultiplier(state)>1?'，本月市场策略扩大了订单需求':''))}
    (((state.operations||{}).products)||[]).concat(m.agencies||[]).forEach(function(p){if(p.launchDemandMonths>0)p.launchDemandMonths--;if(p.awardDemandMonths>0)p.awardDemandMonths--});
    if(m.expansionMonths>0)m.expansionMonths--;
    return notices
  }
  window.MarketGame={AGENCY_SERVICES:AGENCY_SERVICES,agencyServices:agencyServices,agencyServicePreview:agencyServicePreview,openAgencyService:openAgencyService,closeAgencyService:closeAgencyService,agencyInventoryCleanupPreview:agencyInventoryCleanupPreview,liquidateAgencyInventory:liquidateAgencyInventory,wholesaleAgencyInventory:wholesaleAgencyInventory,scrapAgencyInventory:scrapAgencyInventory,ensureNpcAgencyOffers:ensureNpcAgencyOffers,npcAgencyOfferPreview:npcAgencyOfferPreview,acceptNpcAgency:acceptNpcAgency,declineNpcAgency:declineNpcAgency,npcAgencyState:npcAgencyState,offers:offers,availableOffers:availableOffers,marketFans:marketFans,fanGain:fanGain,fanLoss:fanLoss,fansDemandFactor:fansDemandFactor,maintenancePlans:maintenancePlans,iterationPlans:iterationPlans,storeLevels:storeLevels,storeRent:storeRent,storeRentDue:storeRentDue,storeAchievement:storeAchievement,storeStockOnHand:storeStockOnHand,storeStrategies:storeStrategies,dealerOffers:dealerOffers,campaignTargets:campaignTargets,campaignChannels:campaignChannels,keyAccountPlans:keyAccountPlans,patentModes:patentModes,ECOSYSTEM_VOLUME:ECOSYSTEM_VOLUME,ecosystemStatus:ecosystemStatus,ecosystemOpportunities:ecosystemOpportunities,inventoryHoldingQuote:inventoryHoldingQuote,demandAttribution:demandAttribution,seasonalFactor:seasonalFactor,seasonNote:seasonNote,relationsFactor:relationsFactor,npcProductCatalog:npcProductCatalog,npcPublishedProducts:npcPublishedProducts,ensure:ensure,agencyStatus:agencyStatus,catalog:catalog,inventoryPlan:inventoryPlan,productLifecycle:productLifecycle,signAgency:signAgency,restockPreview:restockPreview,restock:restock,agencyRenewalOptions:agencyRenewalOptions,resolveAgencyRenewal:resolveAgencyRenewal,agencyExitQuote:agencyExitQuote,terminateAgency:terminateAgency,pricingImpact:pricingImpact,setPrice:setPrice,deliveryPreview:deliveryPreview,deliver:deliver,batchDeliveryPreview:batchDeliveryPreview,deliverBatch:deliverBatch,orderRecoveryPreview:orderRecoveryPreview,resolveOrderRecovery:resolveOrderRecovery,campaign:campaign,campaignPreview:campaignPreview,startCampaign:startCampaign,campaignActionPreview:campaignActionPreview,campaignAction:campaignAction,respond:respond,npcState:npcState,npcReleaseSchedule:npcReleaseSchedule,npcDemandFactor:npcDemandFactor,settleCompetitors:settleCompetitors,competitionActionPreview:competitionActionPreview,executeCompetitionAction:executeCompetitionAction,contactNpc:contactNpc,commissionOffers:commissionOffers,acceptCommission:acceptCommission,commissionCompletionPreview:commissionCompletionPreview,completeCommission:completeCommission,patentState:patentState,patentFee:patentFee,standardFee:standardFee,patentStatus:patentStatus,applyPatent:applyPatent,setPatentStrategy:setPatentStrategy,standardEligibility:standardEligibility,applyIndustryStandard:applyIndustryStandard,productStandardBonus:productStandardBonus,keyAccountState:keyAccountState,ensureKeyAccount:ensureKeyAccount,keyAccountPreview:keyAccountPreview,bidKeyAccount:bidKeyAccount,declineKeyAccount:declineKeyAccount,maintenancePreview:maintenancePreview,scheduleMaintenance:scheduleMaintenance,retire:retire,retiredStockQuote:retiredStockQuote,liquidateRetiredStock:liquidateRetiredStock,relaunch:relaunch,renameProduct:renameProduct,startIteration:startIteration,createTicket:createTicket,ticketPreview:ticketPreview,resolveTicket:resolveTicket,dealerRisk:dealerRisk,priceImpact:priceImpact,setOwnPrice:setOwnPrice,storeDiagnosis:storeDiagnosis,upgradeStore:upgradeStore,setStoreStrategy:setStoreStrategy,dealerEligibility:dealerEligibility,signDealer:signDealer,settleMonth:settleAll,campaignWarmupFactor:campaignWarmupFactor,campaignRiskSwing:campaignRiskSwing,campaignChannelFit:campaignChannelFit,campaignFatigue:campaignFatigue,campaignActionCost:campaignActionCost,CAMPAIGN_CHANNEL_FIT:CAMPAIGN_CHANNEL_FIT};
  window.MarketGame.item=item;
  Object.assign(window.MarketGame,{autoRestockPlan:autoRestockPlan,autoRestock:autoRestock,quickOrderPreview:quickOrderPreview,quickOrderFulfill:quickOrderFulfill});
  window.MarketGame.normalizeShares=normalizeShares;
  Object.assign(window.MarketGame,{contactPlanDefs:contactPlanDefs,contactPreview:contactPreview,contestChance:contestChance,commissionReward:commissionReward,storeStrategyCost:storeStrategyCost,storeStrategyMultiplier:storeStrategyMultiplier,storeStrategyStreak:storeStrategyStreak,satisfactionFactor:satisfactionFactor,priceElasticity:priceElasticity,priceDemand:priceDemand});
  // 销量唯一出口，导出供回归测试直接断言（只读纯函数，无副作用）。
  Object.assign(window.MarketGame,{channelSaleQuote:channelSaleQuote,techDebtDemandFactor:techDebtDemandFactor});
  // P3-2 平台分成：执行入口导出（settleChannels 内部经 recordChannelSale 计提）
  Object.assign(window.MarketGame,{recordChannelSale:recordChannelSale});
  // 租赁增益统一到 EstateGame.leaseBonus 后，门店需求因子需要可观测（回归测试校验 leaseDefs 生效）。
  Object.assign(window.MarketGame,{storeDemandFactor:storeDemandFactor,storeForm:storeForm});
  // NPC 自研产品的反向代理与单产品收购。
  Object.assign(window.MarketGame,{npcProductAgencyOffers:npcProductAgencyOffers,npcProductAgencyPreview:npcProductAgencyPreview,signNpcProductAgency:signNpcProductAgency,npcProductAcquisitionPreview:npcProductAcquisitionPreview,acquireNpcProduct:acquireNpcProduct,npcProductStrategies:npcProductStrategies,npcProductStrategy:npcProductStrategy,npcReactionPreview:npcReactionPreview});
  // 2026-11-30：contestCooldownMonths 此前未导出，app.js:1214 的争夺客户确认框直接显示「undefined 个月内不可再争夺」
  // ── NPC 深度合作行动（V2.4 2026-12-02）：技术交流 + 联名渠道共推（纯读预览 === 执行）──
  var NPC_DEEP_COOLDOWN=6;
  function npcDeepActionPreview(state,npcId,actionId){
    var m=state.market||{},npc=(m.competitors||[]).find(function(c){return c.id===npcId});
    var defs={
      techExchange:{id:'techExchange',name:'技术交流',minRelation:15,baseCost:3000,relationGain:4,desc:'与对方研发团队交流架构与工程实践，助力在研项目提速降缺陷（无在研项目则提升研发团队能力）。'},
      coMarketing:{id:'coMarketing',name:'联名共推',minRelation:25,baseCost:5000,relationGain:3,desc:'借助对方渠道联合推广品牌，立即提升知名度并当场引荐 1 笔高意向客户订单。'}
    },def=defs[actionId];
    if(!npc||!def)return {ok:false,message:'合作企业或行动不存在'};
    var eraScale=Math.max(1,Math.min(3,Math.sqrt(window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(state.year):1)));
    var cost=Math.ceil(def.baseCost*eraScale/100)*100;
    var cdMap=m.deepActionCooldowns||{};
    var cdKey=npcId+':'+actionId,lockedUntil=Number(cdMap[cdKey])||0,cdLeft=Math.max(0,lockedUntil-(Number(state.months)||0));
    var activeProds=catalog(state).filter(function(x){return x.status==='active'});
    var starProd=activeProds.slice().sort(function(a,b){return (b.source==='own'?1:0)-(a.source==='own'?1:0)||(b.price-a.price)})[0]||null;
    var proj=state.operations&&state.operations.project&&state.operations.project.status!=='cancelled'?state.operations.project:null;
    var rdStaff=((state.talent&&state.talent.employees)||[]).filter(function(e){return e.dept==='研发部'});
    var message=npc.status==='exited'?'该企业已退出市场':(Number(npc.relation)||0)<def.minRelation?'需要与该企业关系达到 '+def.minRelation+'（当前 '+(Number(npc.relation)||0)+'）':cdLeft>0?'冷却中，还需 '+cdLeft+' 个月可再次发起':(actionId==='coMarketing'&&!starProd)?'需至少拥有 1 款在售产品才能开展联名共推':state.cash<cost?'现金不足，还缺 ¥'+(cost-state.cash).toLocaleString():'';
    var orderPlan=null;
    if(actionId==='coMarketing'&&starProd){
      var qty=Math.max(8,Math.min(22,Math.round(8+(Number(npc.awareness)||20)/6)));
      var cust=customers[((Number(state.months)||0)+npc.name.length)%customers.length];
      orderPlan={productKey:starProd.key,productName:starProd.name,customer:cust,qty:qty,unitPrice:starProd.price,total:qty*starProd.price};
    }
    var effectSummary=actionId==='techExchange'?(proj?'在研《'+proj.name+'》技术 +3 · 进度 +6% · 缺陷 -1 · 关系 +4':rdStaff.length?'研发部 '+rdStaff.length+' 名员工能力 +2 · 关系 +4':'公司声望 +2 · 关系 +4'):(orderPlan?'知名度 +5 · 客户关系 +4 · 引荐订单《'+orderPlan.productName+'》×'+orderPlan.qty+'（¥'+orderPlan.total.toLocaleString()+'）':'知名度 +5 · 客户关系 +4 · 引荐 1 笔客户订单');
    return {
      ok:!message,message:message,npc:npc,action:def,cost:cost,cooldown:NPC_DEEP_COOLDOWN,cooldownLeft:cdLeft,
      cashBefore:state.cash,cashAfter:state.cash-cost,relationBefore:Number(npc.relation)||0,relationAfter:Math.min(100,(Number(npc.relation)||0)+def.relationGain),
      project:proj,rdCount:rdStaff.length,orderPlan:orderPlan,effectSummary:effectSummary
    };
  }
  function executeNpcDeepAction(state,npcId,actionId){
    var m=npcState(state),q=npcDeepActionPreview(state,npcId,actionId);
    if(!q.ok)return q;
    if(!m.deepActionCooldowns||typeof m.deepActionCooldowns!=='object')m.deepActionCooldowns={};
    var date=state.year+'年'+state.month+'月';
    Cash.change(state,-q.cost,'商务联络');
    changeRelation(m,npcId,q.action.relationGain);
    m.deepActionCooldowns[npcId+':'+actionId]=(Number(state.months)||0)+NPC_DEEP_COOLDOWN;
    var createdOrder=null;
    if(actionId==='techExchange'){
      if(q.project){
        q.project.tech=Math.min(100,(Number(q.project.tech)||0)+3);
        q.project.progress=Math.min(99,(Number(q.project.progress)||0)+6);
        q.project.defects=Math.max(0,(Number(q.project.defects)||0)-1);
      }else if(q.rdCount&&window.TalentGame&&TalentGame.improveAbility){
        TalentGame.improveAbility(state,2,'研发部');
      }else{
        state.rep=Math.min(100,(state.rep||0)+2);
      }
    }else if(actionId==='coMarketing'){
      m.awareness=Math.min(100,(m.awareness||0)+5);
      m.relations=Math.min(100,(m.relations||0)+4);
      if(q.orderPlan){
        createdOrder={id:'SO-ALLY-'+state.year+'-'+(m.orders.length+1),customer:q.orderPlan.customer,productKey:q.orderPlan.productKey,productName:q.orderPlan.productName,qty:q.orderPlan.qty,unitPrice:q.orderPlan.unitPrice,total:q.orderPlan.total,monthsLeft:2,status:'open',allyNpcId:npcId};
        m.orders.unshift(createdOrder);
      }
    }
    if(!Array.isArray(m.contactHistory))m.contactHistory=[];
    m.contactHistory.unshift({date:date,npcId:npcId,npc:q.npc.name,action:q.action.name,effect:q.effectSummary,cost:q.cost});
    if(m.contactHistory.length>200)m.contactHistory=m.contactHistory.slice(0,200);
    m.history.unshift({date:date,text:'与'+q.npc.name+'开展'+q.action.name+'：'+q.effectSummary});
    return {ok:true,message:'与 '+q.npc.name+' 的'+q.action.name+'完成：'+q.effectSummary,order:createdOrder,preview:q};
  }
  Object.assign(window.MarketGame,{agencyServiceCost:agencyServiceCost,contestCooldownMonths:contestCooldownMonths,safeDeliveryPreview:safeDeliveryPreview,deliverAllSafe:deliverAllSafe,restockAndDeliverPlan:restockAndDeliverPlan,restockAndDeliverAll:restockAndDeliverAll,patentAroundPerMille:patentAroundPerMille,EXPO_TIERS:EXPO_TIERS,expoMeta:expoMeta,expoStatus:expoStatus,expoPreview:expoPreview,attendExpo:attendExpo,agencyTier:agencyTier,npcRelationTier:npcRelationTier,npcDeepActionPreview:npcDeepActionPreview,executeNpcDeepAction:executeNpcDeepAction,batchRenewPreview:batchRenewPreview,batchRenewAgencies:batchRenewAgencies});
})();
