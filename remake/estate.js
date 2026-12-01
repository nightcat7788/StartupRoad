(function(){
  'use strict';
  var Cash=window.GameCash || (typeof require==='function'?require('./cash.js'):null);
  var Random=window.GameRandom || (typeof require==='function'?require('./rng.js'):null);
  var uses={
    retail:{name:'商业街',cost:54000,months:2,effect:'每层市场参考月租 ¥3,000（需出租）'},
    rnd:{name:'研发楼',cost:68000,months:3,effect:'每层自研研发速度 +10%'},
    hq:{name:'公司总部',cost:82000,months:3,effect:'每层新增 10 个办公工位'}
  };
  var styles={brick:'红砖立面',glass:'玻璃幕墙',stone:'石材立面'};

  var regions={
    innovation:{name:'A 创新园区',short:'创新园区',rent:0,traffic:8500,competition:62,moveCost:0,year:1984,research:1,sales:1,production:1,effect:'创业扶持免租，研发与销售均衡'},
    university:{name:'B 大学城',short:'大学城',rent:8000,traffic:6200,competition:28,moveCost:150000,year:1984,research:1.1,sales:.92,production:1,effect:'研发效率 +10%，直营销售 -8%'},
    business:{name:'C 商务中心',short:'商务中心',rent:15000,traffic:9800,competition:82,moveCost:220000,year:1986,research:.95,sales:1.15,production:1,effect:'直营销售 +15%，研发效率 -5%'},
    industry:{name:'D 产业区',short:'产业区',rent:6000,traffic:4300,competition:36,moveCost:120000,year:1984,research:1,sales:.85,production:.92,effect:'生产加工费 -8%，直营销售 -15%'},
    emerging:{name:'E 新兴开发区',short:'新兴开发区',rent:4000,traffic:3000,competition:18,moveCost:90000,year:1995,research:1.05,sales:.75,production:.95,effect:'研发效率 +5%，生产加工费 -5%'}
  };
  var zones={
    west:{name:'中关村西区',fee:12000,reputation:10,lots:8,customerBonus:15,talentBonus:10,score:84},
    // 区域扩展（2026-09-27，史实锚定）：园区随中关村真实开发节奏分区解锁，
    // 后期地块更贵但增益更强——43 年长局的地产线有清晰的"下一区"盼头。
    east:{name:'中关村东区',fee:45000,reputation:18,lots:6,customerBonus:22,talentBonus:14,score:87,unlockYear:1992,note:'电脑卖场带成型（中海园/硅谷电脑城），IT 零售黄金期'},
    south:{name:'中关村南区',fee:120000,reputation:26,lots:6,customerBonus:28,talentBonus:18,score:90,unlockYear:2004,note:'中关村广场改造，商圈与写字楼升级'},
    north:{name:'中关村北区',fee:280000,reputation:34,lots:5,customerBonus:32,talentBonus:26,score:93,unlockYear:2011,note:'创业大街与创投咖啡文化，创新企业聚集'},
    houchang:{name:'西北旺后厂村',fee:600000,reputation:42,lots:5,customerBonus:35,talentBonus:34,score:96,unlockYear:2017,note:'互联网大厂总部村，科技园区标杆地段'}
  };
  var leaseDefs={office:{name:'办公物业',deposit:500000,rent:8000,bonus:.1,effect:'项目管理效率 +10%',art:'office'},rnd:{name:'研发物业',deposit:600000,rent:12000,bonus:.15,effect:'自研开发速度 +15%',art:'rnd'},retail:{name:'销售物业',deposit:300000,rent:6000,bonus:.2,effect:'直营销售能力 +20%',art:'retail'}};
  var tenantDefs={
    retail:[{name:'华北电子体验店',rent:9000},{name:'燕山家电展销部',rent:8400},{name:'四海数码快修店',rent:7800,from:1994},{name:'中关村美食广场',rent:9500,from:1996},{name:'未来智能体验馆',rent:11000,from:2010},{name:'创业咖啡',rent:8200,from:2012},{name:'新锐科技品牌店',rent:12000,from:2018},{name:'智能潮品集合店',rent:13000,from:2020}],
    rnd:[{name:'清智软件工作室',rent:7000},{name:'海河芯片实验室',rent:7600},{name:'云图设计事务所',rent:8200,from:1998},{name:'星火教育培训中心',rent:8800,from:2005},{name:'创客联合空间',rent:9200,from:2008},{name:'极客联合办公空间',rent:9600,from:2015},{name:'人工智能实验室',rent:11000,from:2016}]
  };
  // 租户匹配带年代过滤：from 未到不出现（tenantDefActive 纯读，老存档无 from 视为一直可用）。
  // 注意：与 line471 的 tenantActive(tenant)（按合同 monthsLeft 判存活）是两个不同语义——
  // 本函数判"租户定义 def 在该年代是否可出现"，彼判"租户实例合同是否仍有效"。同名会被函数提升覆盖，故改名。
  function tenantDefActive(def,year){return !def.from||Number(year)>=def.from}

  // 租户生态（2026-09-26）：租户有生老病死——明星租户带客流、老租户租金成长、
  // 经营不善会倒闭空置、到期按粘性主动续约。全部 seeded 随机（预览=执行）。
  var TENANT_STAR_RATE=.15,      // 入驻时成为明星租户的概率（旗舰店效应）
      TENANT_STAR_TRAFFIC=.10,   // 明星租户给所在楼的客流加成
      TENANT_GROWTH_MONTHS=24,   // 每满 24 个月租金 +5%（老租户粘性）
      TENANT_GROWTH_RATE=.05,
      TENANT_CLOSE_BASE=.03;     // 月倒闭基率 3%
  function isStarTenant(t){return !!(t&&t.star)}
  // 租户倒闭概率（纯读）：基率 + 时代冲击加成（retail 层在电商时代更脆弱）
  function tenantCloseChance(state,lot,unit,t){
    // 磨合期保护：入驻前 6 个月不会倒闭（刚签约就停业不符合租约现实，
    // 也避免"签约即蒸发"的挫败体验）。
    if((t.monthsHeld||0)<6)return 0;
    var chance=TENANT_CLOSE_BASE;
    if(unit.type==='retail'&&state.year>=2006&&state.year<2016)chance+=.02; // 电商冲击期
    if(isStarTenant(t))chance*=.4;                                          // 明星租户抗风险
    return Math.min(.1,chance);
  }
  // 到期续约概率（纯读）：明星必续、老租户高粘性、高价挂牌难续
  function tenantRenewChance(state,lot,unit,t,listing){
    if(isStarTenant(t))return .95;
    var chance=.5+(t.monthsHeld||0)*.02;                                    // 每月 +2%
    if(unit.listing&&unit.listing.plan==='high')chance-=.15;
    return Math.min(.9,Math.max(.15,chance));
  }
  var rentalPlans={low:{name:'90% 低价策略',ratio:.9,chance:88,note:'更快找到租户'},market:{name:'100% 市场价',ratio:1,chance:72,note:'平衡收益与速度'},high:{name:'110% 高价策略',ratio:1.1,chance:48,note:'追求更高租金'}};
  // 地价与租金必须随年代走：1984 年 12 万买下的中关村地块，2026 年不可能还是 12 万。
  // landIndex 涨得比租金快（地段增值的真实故事）：早买地 = 低门槛 + 长期收租 + 土地升值；
  // 晚买地 = 高门槛。租金与建安成本同挂 rentIndex，保证"建房—收租"的回报周期跨年代恒定，
  // 地产路线的超额回报来自早占位带来的土地升值，而不是后期无脑收租。
  var landIndexAnchors=[[1984,1],[1988,1.4],[1992,2.2],[1996,3.2],[2000,4.2],[2004,5.4],[2008,7.0],[2012,8.8],[2016,10.4],[2020,12.2],[2026,14.0]];
  // 老版参考 #6：收购整个中关村彩蛋——所有可购地块易主时一次性触发（civic 公共地块不算）。
  function checkWholeStreet(state){
    var e=ensure(state).estate;
    if(e.estateWon)return null;
    var buyable=e.lots.filter(function(l){return l.type!=='civic'});
    if(!buyable.length||!buyable.every(function(l){return l.owner==='player'}))return null;
    e.estateWon=true;
    var years=state.year-1984;
    var msg='🏆 整条中关村电子一条街都插上了你的旗！从 '+state.company+' 起家，用时 '+years+' 年';
    e.history.unshift({date:state.year+'年'+state.month+'月',type:'里程碑',name:'收购整个中关村',amount:0});
    if(window.ProgressionGame&&ProgressionGame.addMilestone)ProgressionGame.addMilestone(state,'whole-street','收购整个中关村');
    if(window.SystemGame)SystemGame.recordNotices(state,[msg]);
    return msg;
  }
    function landIndex(year){var y=Math.max(1984,Math.min(2026,Number(year)||1984));for(var i=1;i<landIndexAnchors.length;i++){if(y<=landIndexAnchors[i][0]){var a=landIndexAnchors[i-1],b=landIndexAnchors[i];return a[1]+(b[1]-a[1])*(y-a[0])/(b[0]-a[0])}}return landIndexAnchors[landIndexAnchors.length-1][1]}
  function rentIndex(year){return window.ProgressionGame&&ProgressionGame.priceIndex?ProgressionGame.priceIndex(year):1}
  function landPrice(lot,year){var base=Number.isFinite(lot&&lot.price)&&lot.price>0?lot.price:120000;return Math.round(base*landIndex(year)/1000)*1000}
  function buildCost(base,year){return Math.round(Number(base)*rentIndex(year)/1000)*1000}
  function floorRent(type,year){return Math.round((floorDefs[type]?floorDefs[type].rent:0)*rentIndex(year)/100)*100}
  // 租入物业的押金与月租同样挂 rentIndex（评审 #22 收尾）：收益侧（floorRent/广告位）早已挂指数，
  // 若租入成本冻结在 1984 名义值，后期"付 8000/月 换 +10% 效率"就成了零成本白嫖，
  // 租物业这个决策在后期自动退化成无脑必选。与自持物业一致：签约时锁定，跨年代可比。
  function leaseRent(type,year){var def=leaseDefs[type];return def?Math.round(def.rent*rentIndex(year)/100)*100:0}
  function leaseDeposit(type,year){var def=leaseDefs[type];return def?Math.round(def.deposit*rentIndex(year)/100)*100:0}
  var floorDefs={office:{name:'办公层',cost:120000,months:2,rent:0,capacity:10,research:0,effect:'新增 10 个办公工位'},retail:{name:'商业层',cost:110000,months:2,rent:3000,capacity:0,research:0,effect:'市场参考月租 +¥3,000'},rnd:{name:'研发层',cost:130000,months:2,rent:2800,capacity:0,research:.12,effect:'自研研发速度 +12%'},mixed:{name:'综合层',cost:140000,months:2,rent:1800,capacity:4,research:.06,effect:'新增 4 个工位，研发速度 +6%'}};

  var maintenancePlans={routine:{name:'常规维护',effect:'资产状态恢复 30%',tone:'good'},upgrade:{name:'升级维护',effect:'状态恢复至 100%，永久收益 +10%',tone:'primary'},postpone:{name:'暂缓处理',effect:'状态额外下降 8%',tone:'warn'}};
  // 广告商按年代轮换（2026-09-26 楼宇广告招商）：43 年用同三家没有时代感——
  // 1980s 电子招牌商 → 1990s 家电饮料央视标王 → 2000s 门户网站烧钱 →
  // 2010s 手机电商 → 2020s 新能源 AI。报价随 rentIndex 走（adQuote 已挂），
  // 表内 monthly 是 1984 基准价。
  var adOfferEras=[
    {from:1984,to:1991,list:[
      {id:'huabei',name:'华北电子',monthly:1800,maintenance:200,months:6},
      {id:'zgc-radio',name:'中关村广播站',monthly:1400,maintenance:120,months:8},
      {id:'haihe',name:'海河大学',monthly:1200,maintenance:120,months:12},
      {id:'jingmei',name:'京美照相器材',monthly:1600,maintenance:150,months:6}
    ]},
    {from:1992,to:1999,list:[
      {id:'yanshan',name:'燕山饮料',monthly:2600,maintenance:220,months:8},
      {id:'tclfei',name:'飞霞电器',monthly:3200,maintenance:260,months:6},
      {id:'baixue',name:'白雪冰箱',monthly:3000,maintenance:240,months:6},
      {id:'fangzheng-board',name:'方正广告部',monthly:2800,maintenance:200,months:12},
      {id:'cctv-bid',name:'央视标王酒企',monthly:5200,maintenance:400,months:4}
    ]},
    {from:2000,to:2009,list:[
      {id:'dotcom-tower',name:'门户网站楼宇广告部',monthly:5600,maintenance:380,months:6},
      {id:'sms',name:'SP 短信服务商',monthly:4800,maintenance:320,months:8},
      {id:'pcmaker',name:'国产 PC 品牌部',monthly:5200,maintenance:340,months:6},
      {id:'olympic',name:'奥运赞助商联合体',monthly:7200,maintenance:460,months:4}
    ]},
    {from:2010,to:2018,list:[
      {id:'smartphone',name:'智能手机品牌部',monthly:9800,maintenance:520,months:6},
      {id:'ecommerce',name:'电商平台大促投放',monthly:11200,maintenance:560,months:4},
      {id:'groupbuy',name:'团购网站地推部',monthly:8600,maintenance:480,months:6},
      {id:'express',name:'快递品牌形象部',monthly:9200,maintenance:500,months:8}
    ]},
    {from:2019,to:2026,list:[
      {id:'nevcampaign',name:'新能源汽车品牌部',monthly:16800,maintenance:760,months:6},
      {id:'aiads',name:'AI 应用投放部',monthly:15200,maintenance:700,months:8},
      {id:'livestream',name:'直播平台品牌部',monthly:14400,maintenance:680,months:4},
      {id:'green',name:'绿色科技形象广告',monthly:13600,maintenance:640,months:12}
    ]}
  ];
  function adOfferList(year){
    var era=adOfferEras.filter(function(x){return year>=x.from&&year<=x.to})[0];
    return era?era.list:adOfferEras[adOfferEras.length-1].list;
  }
  // 兼容旧引用：adOffers 作为动态查询接口保留。
  var adOffers={huabei:{name:'华北电子',monthly:1800,maintenance:200,months:6},yanshan:{name:'燕山饮料',monthly:1500,maintenance:180,months:8},haihe:{name:'海河大学',monthly:1200,maintenance:120,months:12}};
  var npcBuyers=[
    {id:'huatai',name:'华泰置业集团',type:'大型地产企业',note:'专注商业地产开发，近期正在拓展核心区域项目。'},
    {id:'beichen',name:'北辰城市发展',type:'园区运营企业',note:'擅长科技园区改造，希望补充成熟经营性资产。'},
    {id:'jinghua',name:'京华产业投资',type:'产业投资机构',note:'关注稳定租金与广告收益，资金实力雄厚。'}
  ];
  // These are simulated occupants, not records of the real companies' property holdings.
  // A year-only source uses the game's annual node; it does not assert a founding month.
  var historicalResidents={
    'A-01':{legacy:['四通电子'],fallback:'园区商铺运营方',stages:[{from:198405,name:'四通公司',note:'四通创办于1984年5月。',source:'https://blog.wenxuecity.com/myblog/11013/200904/101.html'}]},
    'A-02':{legacy:['联想科技'],fallback:'园区办公物业',stages:[{from:198411,name:'联想（早期企业）',note:'联想创办于1984年；本园区从同年11月安排模拟入驻。',source:'https://brand.lenovo.com.cn/brand/PPGS00044.html'},{from:199401,name:'联想',note:'联想于1994年在香港上市；此处按年度阶段展示，非具体上市月份。',source:'https://investor.lenovo.com/sc/about/profile.php'}]},
    'B-02':{legacy:['方正集团'],fallback:'园区研发物业',stages:[{from:198601,name:'北大校办科技企业',note:'方正前身创办于1986年；仅核验到年份，按年度节点展示，不代表具体成立月份。',source:'https://yuanyou.coe.pku.edu.cn/shows/125/580.html'},{from:199212,name:'北大方正集团',note:'北大方正集团公司的注册日期为1992年12月12日，按月度节点展示。',source:'https://news.pku.edu.cn/xwzh/129-111284.htm'}]},
    'C-01':{legacy:['希望电脑'],fallback:'园区孵化物业',stages:[{from:198501,name:'希望电脑',note:'希望电脑创办于1985年1月。',source:'https://liuren.com/liuren2020/publish/2018/05/20d287f553691bd383f4558cb5e36513.html'}]}
  };
  // 园区业主命运甩卖（2026-09-26，史实锚定）：与 NPC 命运系统同构——
  // 衰落企业折价甩卖名下物业。四通 1990s 末多元化失败衰落（史实）、希望电脑
  // 2003 年退出主流（史实）。甩卖窗口 6 个月：折价 25-30% 低价接盘；
  // 窗口过后由"园区物业运营方"接手，恢复 acquisitionQuote 原价。
  // 联想/方正史实上健在——不甩卖，但联想 2004 收购 IBM PC 后触发扩楼（+1 层）。
  var LOT_FATES={
    'A-01':{year:1999,month:4,months:6,discount:.30,
      title:'四通电子挂牌转让电子一条街物业',
      story:'四通多元化受挫后收缩战线，名下街区物业折价挂牌'},
    'C-01':{year:2003,month:7,months:6,discount:.25,
      title:'希望电脑转让创业孵化楼',
      story:'希望电脑退出主流市场，孵化楼物业折价出让'}
  };
  var LOT_EVENTS={
    'A-02':{year:2004,month:5,kind:'expand',
      title:'联想集团扩建科贸大厦',
      story:'完成 IBM PC 业务收购后，联想加建科贸大厦一层'}
  };
  function lotFateWindow(state,lotId){
    var fate=LOT_FATES[lotId];
    if(!fate)return null;
    var now=state.year*12+(state.month||1),start=fate.year*12+fate.month,end=start+fate.months;
    if(now<start||now>=end)return null;
    return {fate:fate,monthsLeft:end-now,lotId:lotId};
  }
  // 甩卖价（窗口内）：acquisitionQuote 基础上去掉溢价再打折。
  function distressQuote(state,id){
    var lot=find(state,id),win=lot&&lotFateWindow(state,id);
    if(!lot||lot.owner!=='npc'||lot.ownerName==='园区物业运营方'||!win)return null;
    var base=acquisitionQuote(state,id);
    if(!base)return null;
    var price=Math.round(base.market*(1-win.fate.discount)/1000)*1000;
    return {ok:true,lotId:id,lotName:lot.name,seller:lot.ownerName,
      market:base.market,price:price,discount:win.fate.discount,
      saved:base.price-price,monthsLeft:win.monthsLeft,
      title:win.fate.title,story:win.fate.story,
      afterCash:state.cash-price,
      note:'折价接盘窗口仅剩 '+win.monthsLeft+' 个月；按原估值 '+(1-win.fate.discount)+'× 成交，省去常规收购 10% 溢价'};
  }
  function buyDistressedLot(state,id){
    var q=distressQuote(state,id),lot=find(state,id),safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;
    if(!q)return {ok:false,message:'该物业当前没有折价甩卖'};
    if(q.afterCash<safety)return {ok:false,message:'接盘后现金将低于安全线'};
    Cash.change(state,-q.price,'折价收购物业');
    var old=lot.ownerName;
    lot.owner='player';lot.ownerName=state.company;
    state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:'折价接盘 '+old+' 的'+lot.name+'（省 '+(q.saved).toLocaleString()+' 元）'});
    return {ok:true,message:'已折价接盘 '+lot.name+'，成交价 '+q.price.toLocaleString()+' 元'};
  }
  function historicalResident(lot){var def=historicalResidents[lot.id];return lot.owner==='npc'&&def&&(def.legacy.indexOf(lot.ownerName)>=0||lot.ownerName===def.fallback||def.stages.some(function(x){return x.name===lot.ownerName}))?def:null}
  function residentStage(state,def){var time=state.year*100+(state.month||1),stages=def.stages.filter(function(x){return time>=x.from});return stages[stages.length-1]}
  function residentNote(state,id){var lot=find(state,id),def=lot&&historicalResident(lot),stage=def&&residentStage(state,def);return def?(stage?stage.note:'尚未到历史企业入驻阶段，由园区物业运营。')+' 楼宇、归属与报价为经营模拟，不代表真实产权记录。':''}
  function lots(){return [
    {id:'A-01',name:'电子一条街',owner:'npc',ownerName:'四通电子',use:'retail',style:'brick',floors:2,x:16,y:61},
    {id:'A-02',name:'科贸大厦',owner:'npc',ownerName:'联想科技',use:'hq',style:'stone',floors:5,x:35,y:37},
    {id:'A-03',name:'A-03 空地',owner:'player',price:0,use:null,style:null,floors:0,x:54,y:66},
    {id:'B-02',name:'创新研发中心',owner:'npc',ownerName:'方正集团',use:'rnd',style:'glass',floors:4,x:72,y:35},
    {id:'C-01',name:'创业孵化楼',owner:'npc',ownerName:'希望电脑',use:'hq',style:'stone',floors:4,x:84,y:67},
    {id:'D-03',name:'D-03 空地',owner:'none',price:120000,use:null,style:null,floors:0,x:40,y:78}
  ]}
function eastLots(){return [
    {id:'E-01',name:'东区 E-01 卖场地块',owner:'none',price:260000,use:null,style:null,floors:0,x:8,y:38,zone:'east'},
    {id:'E-02',name:'东区 E-02 卖场地块',owner:'none',price:280000,use:null,style:null,floors:0,x:24,y:36,zone:'east'},
    {id:'E-03',name:'东区 E-03 写字楼地块',owner:'none',price:320000,use:null,style:null,floors:0,x:41,y:38,zone:'east'},
    {id:'E-04',name:'东区 E-04 写字楼地块',owner:'none',price:360000,use:null,style:null,floors:0,x:59,y:36,zone:'east'},
    {id:'E-05',name:'东区 E-05 商业地块',owner:'none',price:420000,use:null,style:null,floors:0,x:76,y:38,zone:'east'},
    {id:'E-06',name:'东区 E-06 商业地块',owner:'none',price:480000,use:null,style:null,floors:0,x:92,y:36,zone:'east'}
  ]}
  function southLots(){return [
    {id:'S-01',name:'南区 S-01 商圈地块',owner:'none',price:620000,use:null,style:null,floors:0,x:8,y:52,zone:'south'},
    {id:'S-02',name:'南区 S-02 商圈地块',owner:'none',price:680000,use:null,style:null,floors:0,x:24,y:50,zone:'south'},
    {id:'S-03',name:'南区 S-03 写字楼地块',owner:'none',price:760000,use:null,style:null,floors:0,x:41,y:52,zone:'south'},
    {id:'S-04',name:'南区 S-04 写字楼地块',owner:'none',price:850000,use:null,style:null,floors:0,x:59,y:50,zone:'south'},
    {id:'S-05',name:'南区 S-05 综合地块',owner:'none',price:950000,use:null,style:null,floors:0,x:76,y:52,zone:'south'},
    {id:'S-06',name:'南区 S-06 综合地块',owner:'none',price:1050000,use:null,style:null,floors:0,x:92,y:50,zone:'south'}
  ]}
  function northLots(){return [
    {id:'N-01',name:'北区 N-01 创业大街地块',owner:'none',price:1400000,use:null,style:null,floors:0,x:8,y:66,zone:'north'},
    {id:'N-02',name:'北区 N-02 创业大街地块',owner:'none',price:1550000,use:null,style:null,floors:0,x:24,y:64,zone:'north'},
    {id:'N-03',name:'北区 N-03 办公园区地块',owner:'none',price:1750000,use:null,style:null,floors:0,x:41,y:66,zone:'north'},
    {id:'N-04',name:'北区 N-04 办公园区地块',owner:'none',price:1950000,use:null,style:null,floors:0,x:59,y:64,zone:'north'},
    {id:'N-05',name:'北区 N-05 综合体地块',owner:'none',price:2200000,use:null,style:null,floors:0,x:76,y:66,zone:'north'}
  ]}
  function houchangLots(){return [
    {id:'H-01',name:'后厂村 H-01 总部地块',owner:'none',price:3200000,use:null,style:null,floors:0,x:8,y:80,zone:'houchang'},
    {id:'H-02',name:'后厂村 H-02 总部地块',owner:'none',price:3600000,use:null,style:null,floors:0,x:24,y:78,zone:'houchang'},
    {id:'H-03',name:'后厂村 H-03 研发园区地块',owner:'none',price:4100000,use:null,style:null,floors:0,x:41,y:80,zone:'houchang'},
    {id:'H-04',name:'后厂村 H-04 研发园区地块',owner:'none',price:4600000,use:null,style:null,floors:0,x:59,y:78,zone:'houchang'},
    {id:'H-05',name:'后厂村 H-05 科技园标杆地块',owner:'none',price:5300000,use:null,style:null,floors:0,x:76,y:80,zone:'houchang'}
  ]}
  function westLots(){return [
    {id:'W-01',name:'西区 W-01 空地',owner:'none',price:135000,use:null,style:null,floors:0,x:8,y:24,zone:'west'},
    {id:'W-02',name:'西区 W-02 空地',owner:'none',price:145000,use:null,style:null,floors:0,x:24,y:18,zone:'west'},
    {id:'W-03',name:'西区 W-03 空地',owner:'none',price:155000,use:null,style:null,floors:0,x:41,y:20,zone:'west'},
    {id:'W-04',name:'西区 W-04 空地',owner:'none',price:165000,use:null,style:null,floors:0,x:59,y:17,zone:'west'},
    {id:'W-05',name:'西区 W-05 空地',owner:'none',price:175000,use:null,style:null,floors:0,x:76,y:18,zone:'west'},
    {id:'W-06',name:'西区 W-06 空地',owner:'none',price:185000,use:null,style:null,floors:0,x:92,y:25,zone:'west'},
    {id:'W-07',name:'西区 W-07 空地',owner:'none',price:195000,use:null,style:null,floors:0,x:12,y:84,zone:'west'},
    {id:'W-08',name:'西区 W-08 空地',owner:'none',price:210000,use:null,style:null,floors:0,x:88,y:84,zone:'west'}
  ]}
  function repairBranchIds(e){
    var used=new Set(),max=0;
    e.branches.forEach(function(b){var match=/^BR-(\d+)$/.exec(b&&b.id||'');if(match)max=Math.max(max,Number(match[1]))});
    var next=max+1;
    e.branches.forEach(function(b){
      if(!b||typeof b.id!=='string'||!used.has(b.id)){if(b)used.add(b.id);return}
      while(used.has('BR-'+next))next++;
      b.id='BR-'+next;used.add(b.id);next++;
    });
    var saved=Number.isSafeInteger(e.branchSeq)&&e.branchSeq>=0?e.branchSeq:0;
    e.branchSeq=Math.max(saved,next-1);
  }
  function ensure(state){
    if(!state.estate)state.estate={selected:'A-03',choiceUse:'retail',choiceStyle:'glass',lots:lots(),history:[]};
    if(!Array.isArray(state.estate.lots))state.estate.lots=lots();
    if(!state.estate.lots.some(function(x){return x.id===state.estate.selected}))state.estate.selected=state.estate.lots.length?state.estate.lots[0].id:null;
    state.estate.choiceUse=uses[state.estate.choiceUse]?state.estate.choiceUse:'retail';
    state.estate.choiceStyle=styles[state.estate.choiceStyle]?state.estate.choiceStyle:'glass';
    if(!Array.isArray(state.estate.history))state.estate.history=[];
    if(!Array.isArray(state.estate.transactions))state.estate.transactions=[];
    if(!Array.isArray(state.estate.leases))state.estate.leases=[];
    if(!Array.isArray(state.estate.leaseHistory))state.estate.leaseHistory=[];
    if(!Number.isFinite(state.estate.leaseSeq))state.estate.leaseSeq=0;
    if(!Array.isArray(state.estate.tenantHistory))state.estate.tenantHistory=[];
    if(!Number.isFinite(state.estate.tenantSeq))state.estate.tenantSeq=0;
    if(!Array.isArray(state.estate.maintenanceHistory))state.estate.maintenanceHistory=[];
    if(!Number.isFinite(state.estate.maintenanceSeq))state.estate.maintenanceSeq=0;
    if(!Number.isFinite(state.estate.offerSeq))state.estate.offerSeq=0;
    if(!Array.isArray(state.estate.completionQueue))state.estate.completionQueue=[];
    if(!Array.isArray(state.estate.unlockedZones))state.estate.unlockedZones=[];
    if(state.estate.unlockedZones.indexOf('west')>=0)westLots().forEach(function(lot){if(!state.estate.lots.some(function(x){return x.id===lot.id}))state.estate.lots.push(lot)});
    state.estate.region=regions[state.estate.region]?state.estate.region:'innovation';
    if(!Array.isArray(state.estate.regionHistory))state.estate.regionHistory=[];
    if(!Number.isFinite(state.estate.regionTransition))state.estate.regionTransition=0;
    if(!Array.isArray(state.estate.branches))state.estate.branches=[];
    // D-1（2026-11-29 修复评审）：repairBranchIds 从 ensure() 移出——find() 等纯读路径每次都调
    // ensure，旧写法打开分部评估面板就静默重命名分部 ID。修复只在读档迁移入口跑一次（app.js hydrate）。
    if(!Number.isSafeInteger(state.estate.regionArrears)||state.estate.regionArrears<0)state.estate.regionArrears=0;
    state.estate.leases.forEach(function(x){if(!Number.isFinite(x.monthsHeld))x.monthsHeld=0;if(!Number.isFinite(x.arrears))x.arrears=0});
    state.estate.lots.forEach(function(lot){var c=lot.construction;if(!Array.isArray(lot.ads))lot.ads=[];if(!Number.isFinite(lot.adRevenue))lot.adRevenue=0;if(lot.floors&&!Number.isFinite(lot.condition))lot.condition=100;if(!Number.isFinite(lot.yieldBonus))lot.yieldBonus=0;lot.floorUses=floorTypes(lot);lot.units=syncUnits(lot);lot.units.forEach(function(unit){var t=unit.tenant;if(unit.listing&&!Number.isFinite(unit.listing.monthsListed))unit.listing.monthsListed=0;if(t){if(!Number.isFinite(t.monthsHeld))t.monthsHeld=0;if(!Number.isFinite(t.totalEarned))t.totalEarned=0;if(!Number.isFinite(t.occupancy))t.occupancy=100;t.expansionHandled=!!t.expansionHandled}});if(c){c.originalCost=Number.isFinite(c.originalCost)?c.originalCost:c.cost;c.approvedCost=Number.isFinite(c.approvedCost)?c.approvedCost:c.cost;c.extraCost=Number.isFinite(c.extraCost)?c.extraCost:0;c.paused=!!c.paused;if(!Array.isArray(c.history))c.history=[]}});
    state.estate.lots.forEach(function(lot){var def=historicalResident(lot);if(def){var stage=residentStage(state,def);lot.ownerName=stage?stage.name:def.fallback}});
    return state;
  }
  function find(state,id){return ensure(state).estate.lots.find(function(x){return x.id===id})}
  function defaultFloorUse(lot){return lot.use==='hq'?'office':floorDefs[lot.use]?lot.use:'office'}
  function floorTypes(lot){var result=Array.isArray(lot.floorUses)?lot.floorUses.slice(0,lot.floors||0):[];while(result.length<(lot.floors||0))result.push(defaultFloorUse(lot));return result.map(function(type){return floorDefs[type]?type:defaultFloorUse(lot)})}
  function syncUnits(lot){var types=floorTypes(lot),old=Array.isArray(lot.units)?lot.units:[],units=types.map(function(type,index){var unit=old.find(function(x){return x.floor===index+1})||{floor:index+1};unit.type=type;return unit}),target=units.find(function(unit){return floorDefs[unit.type].rent>0&&!unit.tenant});if(lot.tenant&&target){target.tenant=lot.tenant;delete lot.tenant}target=units.find(function(unit){return floorDefs[unit.type].rent>0&&!unit.tenant&&!unit.listing});if(lot.listing&&target){target.listing=lot.listing;delete lot.listing}units.forEach(function(unit){var def=floorDefs[unit.type];if(unit.tenant||unit.listing)unit.selfUse=false;else if(typeof unit.selfUse!=='boolean')unit.selfUse=!!(def.capacity||def.research)});return units}
  function rentableUnits(lot){return syncUnits(lot).filter(function(unit){return floorDefs[unit.type].rent>0})}
  function unitAt(lot,floor){return syncUnits(lot).find(function(unit){return unit.floor===Number(floor)})}
  function selfUseBonus(lot,field){return syncUnits(lot).reduce(function(sum,unit){return sum+(unit.selfUse?floorDefs[unit.type][field]:0)},0)}
  function officeCapacityBonus(state){return ensure(state).estate.lots.filter(function(l){return l.owner==='player'}).reduce(function(sum,l){return sum+selfUseBonus(l,'capacity')},0)}
  function researchBonus(state){var total=ensure(state).estate.lots.filter(function(l){return l.owner==='player'}).reduce(function(sum,l){return sum+selfUseBonus(l,'research')},0);return Math.round(total*100)/100}
  function floorUseQuote(state,id,floor,selfUse){
    var lot=find(state,id),unit=lot&&unitAt(lot,floor);
    if(!lot||lot.owner!=='player'||!unit||typeof selfUse!=='boolean')return null;
    var def=floorDefs[unit.type],delta=(selfUse?1:0)-(unit.selfUse?1:0),capacityDelta=delta*def.capacity,
      capacity=window.CompanyGame?CompanyGame.officeCapacity(state):12+officeCapacityBonus(state),
      staff=((state.talent&&state.talent.employees)||[]).length,after=capacity+capacityDelta,
      office=state.companyFinance&&state.companyFinance.office,
      moving=office&&office.pending&&window.CompanyGame?CompanyGame.moveQuote(state,office.pending.target):null,
      moveWarning=capacityDelta<0&&moving&&moving.seats+capacityDelta<staff?'调整后搬迁目标仅剩 '+(moving.seats+capacityDelta)+' 个工位，原定搬迁将暂缓':'',
      blocked=unit.tenant?'该楼层租约尚未到期':unit.listing?'请先取消出租挂牌':lot.maintenance?'维护期间不能调整自用':selfUse&&!def.capacity&&!def.research?'该楼层用于出租，不提供自用增益':capacityDelta<0&&after<staff?'停止自用后仅剩 '+after+' 个工位，无法容纳 '+staff+' 名在岗员工':'';
    return {selfUse:selfUse,capacityDelta:capacityDelta,researchDelta:delta*def.research,capacityAfter:after,staff:staff,blocked:blocked,moveWarning:moveWarning};
  }
  function setFloorSelfUse(state,id,floor,selfUse){
    var q=floorUseQuote(state,id,floor,selfUse);if(!q)return {ok:false,message:'该楼层当前不可调整'};
    if(q.blocked)return {ok:false,message:q.blocked};
    var lot=find(state,id),unit=unitAt(lot,floor);if(unit.selfUse===selfUse)return {ok:false,message:'该楼层已处于所选状态'};
    unit.selfUse=selfUse;var text=lot.name+' '+unit.floor+'F '+(selfUse?'已设为公司自用':'已恢复空置');
    state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:text});return {ok:true,message:text};
  }
  function regionStatus(state,id){
    var e=ensure(state).estate,region=regions[id||e.region];if(!region)return null;
    var current=e.region===(id||e.region),cost=current?0:region.moveCost,arrears=regionBill(state).arrears,total=cost+arrears;
    return {id:id||e.region,region:region,current:current,open:state.year>=region.year,cost:cost,arrears:arrears,totalCost:total,rent:region.rent,afterCash:state.cash-total,transition:e.regionTransition};
  }
  function regionEffects(state){var e=ensure(state).estate,region=regions[e.region],weight=e.regionTransition?.5:1;return {research:1+(region.research-1)*weight,sales:1+(region.sales-1)*weight,production:1+(region.production-1)*weight}}
  function regionCost(state){return regions[ensure(state).estate.region].rent}
  function regionBill(state){
    var e=ensure(state).estate,rent=regions[e.region].rent,arrears=e.regionArrears*rent;
    return {rent:rent,arrears:arrears,due:rent+arrears};
  }
  function payRegionArrears(state){
    var e=ensure(state).estate,bill=regionBill(state);
    if(!bill.arrears)return {ok:false,message:'当前没有可补缴的区域运营费'};
    if(state.cash<bill.arrears)return {ok:false,message:'现金不足，无法补齐区域运营费'};
    Cash.change(state,-bill.arrears,'区域租金');e.regionArrears=0;
    e.transactions.unshift({date:state.year+'年'+state.month+'月',type:'补缴区域运营费',name:regions[e.region].name,amount:-bill.arrears});
    return {ok:true,message:'区域运营费欠款已结清，下月费用另计'};
  }
  function zoneStatus(state,id){var e=ensure(state).estate,zone=zones[id],unlocked=e.unlockedZones.indexOf(id)>=0,safety=(state.companyFinance&&state.companyFinance.safetyCash)||0,pending=e.lots.some(function(lot){return lot.construction||lot.floorConstruction});if(!zone)return null;var afterCash=state.cash-zone.fee,yearGate=zone.unlockYear&&state.year<zone.unlockYear,message=unlocked?'区域已经解锁':yearGate?zone.name+' '+zone.unlockYear+' 年后才开始开发':afterCash<safety?'解锁后现金将低于安全线':state.rep<zone.reputation?'公司声望不足 '+zone.reputation:pending?'有地图建设项目正在进行':'';return {id:id,zone:zone,unlocked:unlocked,afterCash:afterCash,safetyCash:safety,pending:pending,ok:!message,message:message}}
  function zoneEffects(state){var e=ensure(state).estate,maxCustomer=0,maxTalent=0;e.unlockedZones.forEach(function(id){var z=zones[id];if(z){maxCustomer=Math.max(maxCustomer,z.customerBonus||0);maxTalent=Math.max(maxTalent,z.talentBonus||0)}});return {customer:1+maxCustomer/100,talentRefresh:1-maxTalent/100}}
  function unlockZone(state,id){var status=zoneStatus(state,id);if(!status)return {ok:false,message:'区域不存在'};if(!status.ok)return {ok:false,message:status.message};Cash.change(state, (status.afterCash)-state.cash, "园区开发");state.estate.unlockedZones.push(id);var zoneLots={west:westLots,east:eastLots,south:southLots,north:northLots,houchang:houchangLots};
    if(zoneLots[id])zoneLots[id]().forEach(function(lot){state.estate.lots.push(lot)});state.estate.transactions.unshift({date:state.year+'年'+state.month+'月',type:'区域解锁',name:status.zone.name,amount:-status.zone.fee});state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:'解锁 '+status.zone.name});if(state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:state.year+'年'+state.month+'月',type:'区域',text:state.company+'开放'+status.zone.name});return {ok:true,message:status.zone.name+'已解锁，新增 '+status.zone.lots+' 个可交易地块'}}
  function moveRegion(state,id){
    var status=regionStatus(state,id),e=state.estate,safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;
    if(!status)return {ok:false,message:'目标区域不存在'};
    if(status.current)return {ok:false,message:'公司已经位于该区域'};
    if(!status.open)return {ok:false,message:status.region.year+' 年开放该区域'};
    if(status.afterCash<safety)return {ok:false,message:'结清旧欠费并迁入后现金将低于安全线'};
    var oldRegion=e.region,oldArrears=e.regionArrears;
    Cash.change(state,-status.arrears,'区域租金');Cash.change(state,-status.cost,'区域搬迁');
    e.region=id;e.regionArrears=0;e.regionTransition=3;
    // 总部迁入分部所在区（2026-09-26 修复）：该区分部自动关闭——总部直接吃全区系数，
    // 分部加成若保留会双重叠加。关闭不退设立费（沉没成本），只停月租。
    var absorbed=(e.branches||[]).filter(function(b){return b.region===id});
    if(absorbed.length){
      e.branches=e.branches.filter(function(b){return b.region!==id});
      e.history.unshift({date:state.year+'年'+state.month+'月',text:'总部迁入'+status.region.name+'，本地分部并入总部（停止月租）'});
    }
    e.regionHistory.unshift({date:state.year+'年'+state.month+'月',name:status.region.name,cost:status.totalCost,moveCost:status.cost,arrearsPaid:status.arrears,from:oldRegion,previousArrearsMonths:oldArrears});
    if(state.report&&Array.isArray(state.report.chronicle))state.report.chronicle.unshift({date:state.year+'年'+state.month+'月',type:'区域',text:state.company+'迁入'+status.region.name});
    return {ok:true,message:'已迁入'+status.region.name+'，预计 3 个月完成经营适配'+(status.arrears?'；原区域欠费已结清':'')};
  }
  // 分部系统（2026-09-25）：总部之外可在其他区域设分部，把卖货/研发/生产拆到最合适的区域。
  // 三型分部分别取目标区的单项系数——商务中心销售分部只吃 +15% 销售、不背研发 -5% 拖累，
  // "分拆"才有真实博弈价值（否则永远不如整体搬迁）。
  // 约束：每区域至多 1 个分部；全国至多 3 个；筹备 2 月后生效；同项加成叠加封顶 +25%。
  var branchDefs={
    sales:{name:'销售分部',effect:'sales',effectName:'直营销售',floorCost:180000,months:2},
    research:{name:'研发分部',effect:'research',effectName:'研发效率',floorCost:220000,months:2},
    production:{name:'生产分部',effect:'production',effectName:'生产成本',floorCost:150000,months:2}
  };
  var BRANCH_LIMIT=3, BRANCH_CAP=.25;
  function branchPreview(state,regionId,kind){
    var e=ensure(state).estate,region=regions[regionId],plan=branchDefs[kind],safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;
    if(!region||!plan)return {ok:false,message:'分部类型或区域不存在'};
    if(state.year<region.year)return {ok:false,message:region.name+' '+region.year+' 年才开放'};
    if(e.region===regionId)return {ok:false,message:'公司总部已在该区域，无需分部'};
    if(e.branches.some(function(b){return b.region===regionId}))return {ok:false,message:'该区域已有分部'};
    if(e.branches.length>=BRANCH_LIMIT)return {ok:false,message:'分部数量已达上限（'+BRANCH_LIMIT+' 个）'};
    if(e.branches.some(function(b){return b.pending}))return {ok:false,message:'有分部正在筹备中'};
    var cost=plan.floorCost,message=state.cash-cost<safety?'设立后现金将低于安全线':'';
    return {ok:!message,message:message,region:region,kind:kind,plan:plan,cost:cost,rent:region.rent,
      effectValue:region[plan.effect],
      effectText:plan.effectName+(region[plan.effect]>=1?' +':' ')+Math.round((region[plan.effect]-1)*100)+'%',
      afterCash:state.cash-cost,months:plan.months};
  }
  function openBranch(state,regionId,kind){
    var q=branchPreview(state,regionId,kind);
    if(!q.ok)return q;
    var e=state.estate;
    Cash.change(state,-q.cost,'设立分部');
    e.branchSeq=(e.branchSeq||e.branches.length)+1;
    e.branches.push({id:'BR-'+e.branchSeq,region:regionId,regionName:q.region.name,kind:kind,kindName:q.plan.name,pending:q.months,opened:null,rent:q.region.rent,established:state.year+'年'+state.month+'月'});
    e.history.unshift({date:state.year+'年'+state.month+'月',text:'在'+q.region.name+'设立'+q.plan.name+'（筹备 '+q.months+' 个月）'});
    return {ok:true,message:q.plan.name+'已落户'+q.region.name+'，筹备 '+q.months+' 个月后投入运营'};
  }
  function closeBranch(state,branchId){
    var e=ensure(state).estate,b=e.branches.find(function(x){return x.id===branchId});
    if(!b)return {ok:false,message:'分部不存在'};
    e.branches=e.branches.filter(function(x){return x!==b});
    e.history.unshift({date:state.year+'年'+state.month+'月',text:'关闭'+b.regionName+b.kindName});
    return {ok:true,message:b.regionName+b.kindName+'已关闭'};
  }
  // 分部综合加成（纯读）：各项取所属区单项系数 - 1 的和，封顶 BRANCH_CAP。
  function branchEffects(state){
    var e=ensure(state).estate,out={sales:0,research:0,production:0};
    e.branches.forEach(function(b){
      if(b.pending)return;
      var region=regions[b.region];
      if(!region)return;
      out[branchDefs[b.kind].effect]+=region[branchDefs[b.kind].effect]-1;
    });
    Object.keys(out).forEach(function(k){out[k]=Math.max(-BRANCH_CAP,Math.min(BRANCH_CAP,out[k]))});
    return out;
  }
  function settleBranches(state){
    var e=ensure(state).estate,notices=[];
    e.branches.forEach(function(b){
      if(b.pending){
        b.pending--;
        if(!b.pending){
          b.opened=state.year+'年'+state.month+'月';
          notices.push(b.regionName+b.kindName+'筹备完成，正式投入运营');
          e.history.unshift({date:b.opened,text:b.regionName+b.kindName+'投入运营'});
        }
        return;
      }
      // 月租：现金不足自动关停、不留死账（原设计，保持不变）。
      // P2（2026-11-30 修复审查）修的是时序而非规则：本函数原先排在月结最前面，早于租金/广告/租户收入——
      // 实测现金 5000 < 月租 8000 → 分部被关，而同月稍后到账的收入让结算后现金到 13900，15–22 万设立费白白沉没。
      // 现在 settleMonth 把本函数挪到全部收入之后调用（见 settleMonth），分部付得起就留、付不起才关，规则不变。
      if(b.rent&&state.cash>=b.rent){Cash.change(state,-b.rent,b.regionName+'分部租金');b.arrears=0;b.arrearMonths=0}
      else if(b.rent){
        notices.push(b.regionName+b.kindName+'因欠租关闭');
        e.branches=e.branches.filter(function(x){return x.id!==b.id});
      }
    });
    return notices;
  }
  function settleRegion(state){
    var e=ensure(state).estate,region=regions[e.region],rent=regionCost(state),notices=[];
    if(rent){
      var oldArrears=e.regionArrears,dueMonths=oldArrears+1,paidMonths=Math.min(dueMonths,Math.floor(Math.max(0,state.cash)/rent)),paid=paidMonths*rent;
      Cash.change(state,-paid,'区域租金');e.regionArrears=dueMonths-paidMonths;
      if(e.regionArrears){
        state.rep=Math.max(0,(state.rep||0)-1);
        notices.push(region.name+' 尚欠 '+e.regionArrears+' 个月运营费（'+(e.regionArrears*rent).toLocaleString()+' 元），公司声望 -1');
      }else if(oldArrears)notices.push(region.name+' 欠费与本月运营费已结清');
    }
    if(e.regionTransition&&!--e.regionTransition)notices.push(region.name+'经营适配完成，区域增益全部生效');
    return notices;
  }
  function tenantCategory(lot,floor){var unit=floor?unitAt(lot,floor):null,type=unit&&unit.type,types=floorTypes(lot);return type?(type==='retail'||type==='mixed'?'retail':type==='rnd'?'rnd':null):types.indexOf('retail')>=0||types.indexOf('mixed')>=0?'retail':types.indexOf('rnd')>=0?'rnd':null}
  function incomeRate(lot){if(!lot||lot.maintenance)return 0;var condition=Number.isFinite(lot.condition)?lot.condition:100,conditionRate=condition<45?.6:condition<70?.8:1;return conditionRate*(1+(lot.yieldBonus||0))}
  // #24 维护-折旧钳制：维护月仍按 50% 收租户租金（不再是无收入黑洞）。
  // incomeRate 维护返回 0 用于广告暂停；租户收入单独走 tenantRate，维护月打 5 折。
  function tenantRate(lot){if(!lot)return 0;var condition=Number.isFinite(lot.condition)?lot.condition:100,conditionRate=condition<45?.6:condition<70?.8:1;return conditionRate*(1+(lot.yieldBonus||0))*(lot.maintenance?0.5:1)}
  // ponytail: Replacement-cost appraisal, not a speculative property market.
  // Free starter land is a grant; land does not depreciate and unfinished work is not collateral.
  function value(lot,year){
    if(!lot)return 0;
    var land=landPrice(lot,year);
    if(!lot.floors)return land;
    var condition=Math.max(0,Math.min(100,Number.isFinite(lot.condition)?lot.condition:100));
    var base=floorTypes(lot).reduce(function(sum,type,index){return sum+buildCost(index===0&&uses[lot.use]?uses[lot.use].cost:floorDefs[type].cost,year)},0);
    return Math.round((land+base*(.7+condition*.003))/1000)*1000;
  }
  function acquisitionQuote(state,id){var lot=find(state,id);if(!lot||lot.owner!=='npc'||!lot.floors)return null;var market=value(lot,state.year);return {market:market,diligence:Math.max(8000,Math.round(market*.01/1000)*1000),price:Math.round(market*1.1/1000)*1000}}
  function inspectAsset(state,id){var lot=find(state,id),quote=acquisitionQuote(state,id),safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;if(!quote)return {ok:false,message:'该资产当前不可尽调'};if(lot.inspection)return {ok:false,message:'该资产已完成尽调'};if(state.cash-quote.diligence<safety)return {ok:false,message:'尽调后现金将低于安全线'};Cash.change(state, -((quote.diligence)), "地产尽调");lot.inspection={date:state.year+'年'+state.month+'月',cost:quote.diligence,market:quote.market,price:quote.price};state.estate.transactions.unshift({date:lot.inspection.date,type:'尽职调查',name:lot.name,amount:-quote.diligence});return {ok:true,message:'已完成 '+lot.name+' 尽职调查'}}
  function acquireAsset(state,id){var lot=find(state,id),quote=acquisitionQuote(state,id),safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;if(!quote)return {ok:false,message:'该资产当前不可收购'};if(!lot.inspection)return {ok:false,message:'请先完成资产尽调'};if((state.rep||0)<25)return {ok:false,message:'收购楼宇需要公司声望达到 25'};if(state.cash-quote.price<safety)return {ok:false,message:'收购后现金将低于安全线'};Cash.change(state, -((quote.price)), "地产收购");lot.owner='player';lot.units.forEach(function(unit){unit.selfUse=false});lot.ownerName=state.company||'玩家公司';delete lot.inspection;state.estate.selected=id;state.estate.transactions.unshift({date:state.year+'年'+state.month+'月',type:'收购楼宇',name:lot.name,amount:-quote.price});state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:'收购 '+lot.id+' '+lot.name});var _won=checkWholeStreet(state);return {ok:true,message:'已收购 '+lot.name+'，楼宇经营权完成移交'}}
  function saleQuote(state,id){
    var lot=find(state,id);if(!lot||lot.owner!=='player'||!lot.floors)return null;
    var capacityLost=selfUseBonus(lot,'capacity'),
      capacity=window.CompanyGame?CompanyGame.officeCapacity(state):12+officeCapacityBonus(state),
      capacityAfter=capacity-capacityLost,staff=((state.talent&&state.talent.employees)||[]).length,
      office=state.companyFinance&&state.companyFinance.office,
      moving=office&&office.pending&&window.CompanyGame?CompanyGame.moveQuote(state,office.pending.target):null,
      movingAfter=moving?moving.seats-capacityLost:null,
      moveWarning=capacityLost&&moving&&movingAfter<staff?'出售后搬迁目标仅剩 '+movingAfter+' 个工位，原定搬迁将暂缓；请先补足目标容量或取消搬迁':'';
    var units=rentableUnits(lot),blocked=lot.use==='hq'?'公司总部不可出售':lot.construction||lot.floorConstruction?'施工中的楼宇不可出售':lot.maintenance?'维护中的楼宇不可出售':units.some(function(unit){return unit.tenant})?'请先等待租户合同到期':units.some(function(unit){return unit.listing})?'请先取消出租挂牌':lot.ads.length?'请先等待广告合同到期':capacityLost&&capacityAfter<staff?'出售后仅剩 '+capacityAfter+' 个工位，无法容纳 '+staff+' 名在岗员工，请先扩充办公空间':'',market=value(lot,state.year);
    return {market:market,payout:Math.round(market*.8/1000)*1000,blocked:blocked,capacityLost:capacityLost,capacityAfter:capacityAfter,staff:staff,moveWarning:moveWarning};
  }
  function sellAsset(state,id){var lot=find(state,id),quote=saleQuote(state,id);if(!quote)return {ok:false,message:'该资产当前不可出售'};if(quote.blocked)return {ok:false,message:quote.blocked};Cash.change(state, quote.payout, "地产出售");lot.owner='npc';lot.ownerName='园区资产公司';delete lot.inspection;delete lot.tenant;if(state.estate.npcOffer&&state.estate.npcOffer.lotId===id)delete state.estate.npcOffer;state.estate.transactions.unshift({date:state.year+'年'+state.month+'月',type:'出售资产',name:lot.name,amount:quote.payout});state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:'出售 '+lot.id+' '+lot.name});return {ok:true,message:'已出售 '+lot.name+'，回款 '+quote.payout.toLocaleString()+' 元'}}
  function currentNpcOffer(state){var offer=ensure(state).estate.npcOffer,lot=offer&&find(state,offer.lotId),buyer=offer&&npcBuyers.find(function(x){return x.id===offer.buyerId});return offer&&lot&&buyer?{offer:offer,lot:lot,buyer:buyer}:null}
  function createNpcOffer(state){var e=ensure(state).estate;if(e.npcOffer)return {ok:false,message:'已有待处理的地产报价'};var candidates=e.lots.filter(function(lot){var quote=saleQuote(state,lot.id);return quote&&!quote.blocked}),lot=candidates[(state.months||0)%Math.max(1,candidates.length)],buyer=npcBuyers[(state.months||0)%npcBuyers.length];if(!lot)return {ok:false,message:'当前没有符合报价条件的楼宇'};var market=value(lot,state.year),payout=Math.round(market*.8/1000)*1000;e.npcOffer={id:'ESTATE-OFFER-'+(++e.offerSeq),lotId:lot.id,buyerId:buyer.id,market:market,payout:payout,monthsLeft:1,created:state.year+'年'+state.month+'月'};e.history.unshift({date:e.npcOffer.created,text:buyer.name+' 对 '+lot.id+' '+lot.name+' 提出收购报价'});return {ok:true,message:buyer.name+' 对 '+lot.name+' 提出限期收购报价'}}
  function resolveNpcOffer(state,decision){var e=ensure(state).estate,current=currentNpcOffer(state);if(!current)return {ok:false,message:'当前没有待处理的地产报价'};if(decision==='reject'){e.history.unshift({date:state.year+'年'+state.month+'月',text:'拒绝 '+current.buyer.name+' 对 '+current.lot.name+' 的报价'});delete e.npcOffer;return {ok:true,message:'已拒绝本次地产报价'}}if(decision!=='accept')return {ok:false,message:'地产报价决策不存在'};var quote=saleQuote(state,current.lot.id);if(!quote||quote.blocked)return {ok:false,message:quote&&quote.blocked||'该资产当前不可出售'};Cash.change(state, current.offer.payout, "地产出售");current.lot.owner='npc';current.lot.ownerName=current.buyer.name;delete current.lot.inspection;e.transactions.unshift({date:state.year+'年'+state.month+'月',type:'接受NPC报价',name:current.lot.name,amount:current.offer.payout});e.history.unshift({date:state.year+'年'+state.month+'月',text:'接受 '+current.buyer.name+' 对 '+current.lot.id+' '+current.lot.name+' 的报价'});var name=current.lot.name,payout=current.offer.payout;delete e.npcOffer;return {ok:true,message:'已向 '+current.buyer.name+' 出售 '+name+'，回款 '+payout.toLocaleString()+' 元'}}
  function settleNpcOffer(state){var e=ensure(state).estate,notices=[];if(e.npcOffer){e.npcOffer.monthsLeft--;if(e.npcOffer.monthsLeft<=0){var current=currentNpcOffer(state);e.history.unshift({date:state.year+'年'+state.month+'月',text:(current?current.buyer.name:'NPC 买方')+' 的地产报价已失效'});delete e.npcOffer;notices.push('一笔 NPC 地产报价已失效')}}if(!e.npcOffer&&(state.months||0)>0&&(state.months||0)%12===0){var created=createNpcOffer(state);if(created.ok)notices.push(created.message)}return notices}
  function tenantActive(tenant){return !!tenant&&Number.isSafeInteger(tenant.monthsLeft)&&tenant.monthsLeft>0}
  function lotTenantIncome(lot,dueThisMonth){var rate=tenantRate(lot);return rentableUnits(lot).reduce(function(sum,unit){return sum+(tenantActive(unit.tenant)&&(!dueThisMonth||!unit.tenant.rentStartsNext)?Math.round(unit.tenant.rent*rate):0)},0)}
  function tenantIncome(state,dueThisMonth){return ensure(state).estate.lots.reduce(function(sum,lot){return sum+(lot.owner==='player'?lotTenantIncome(lot,dueThisMonth):0)},0)}
  function adNet(ad,rate){return Math.round((ad.monthly-ad.maintenance)*rate)}
  function lotAdIncome(lot){var rate=incomeRate(lot);return (lot.ads||[]).reduce(function(sum,ad){return sum+adNet(ad,rate)},0)}
  function lotIncome(lot){return lotTenantIncome(lot)+lotAdIncome(lot)}
  function maintenanceQuote(state,id,planId){var lot=find(state,id),plan=maintenancePlans[planId];if(!lot||lot.owner!=='player'||!lot.floors||!plan)return null;var cost=planId==='routine'?12000+lot.floors*4000:planId==='upgrade'?35000+lot.floors*10000:0,target=planId==='routine'?Math.min(100,lot.condition+30):planId==='upgrade'?100:Math.max(20,lot.condition-8);return {name:plan.name,cost:cost,months:planId==='postpone'?0:1,lost:planId==='postpone'?0:Math.round(lotIncome(lot)),condition:lot.condition,target:target,yieldBonus:planId==='upgrade'?Math.max(.1,lot.yieldBonus||0):(lot.yieldBonus||0),effect:plan.effect}}
  function scheduleAssetMaintenance(state,id,planId){var lot=find(state,id),quote=maintenanceQuote(state,id,planId),safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;if(!quote)return {ok:false,message:'该资产当前不可维护'};if(lot.maintenance)return {ok:false,message:'该资产已有维护计划'};if(lot.floorConstruction)return {ok:false,message:'楼层施工期间不能安排维护'};var historyId='MAINT-'+(++state.estate.maintenanceSeq);if(planId==='postpone'){lot.condition=quote.target;state.estate.maintenanceHistory.unshift({id:historyId,date:state.year+'年'+state.month+'月',type:'暂缓维护',name:lot.name,amount:0,result:'状态降至 '+lot.condition+'%'});return {ok:true,message:'已暂缓维护，'+lot.name+' 状态降至 '+lot.condition+'%'}}if(state.cash-quote.cost<safety)return {ok:false,message:'维护后现金将低于安全线'};Cash.change(state, -((quote.cost)), "地产维护");lot.maintenance={planId:planId,name:quote.name,monthsLeft:quote.months,target:quote.target,yieldBonus:quote.yieldBonus,cost:quote.cost,historyId:historyId};state.estate.maintenanceHistory.unshift({id:historyId,date:state.year+'年'+state.month+'月',type:quote.name,name:lot.name,amount:-quote.cost,result:'维护进行中'});return {ok:true,message:lot.name+' 已安排'+quote.name+'，下月恢复运营'}}
  function marketRent(state,lot,floor){if(!lot||!lot.floors)return 0;var year=state&&state.year;if(floor){var unit=unitAt(lot,floor);return unit?floorRent(unit.type,year):0}return rentableUnits(lot).reduce(function(sum,unit){return sum+floorRent(unit.type,year)},0)}
  function floorQuote(state,id,type){var lot=find(state,id),def=floorDefs[type];if(!lot||lot.owner!=='player'||!lot.floors||!def)return null;var blocked=lot.floors>=5?'楼宇已达到 5 层上限':lot.construction||lot.floorConstruction?'已有施工项目进行中':lot.maintenance?'维护期间不能加建楼层':'';return {type:type,name:def.name,cost:buildCost(def.cost,state.year),months:def.months,effect:def.effect,nextFloor:lot.floors+1,blocked:blocked}}
  function buildFloor(state,id,type){var lot=find(state,id),quote=floorQuote(state,id,type),safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;if(!quote)return {ok:false,message:'该楼宇当前不可加建'};if(quote.blocked)return {ok:false,message:quote.blocked};if(state.cash-quote.cost<safety)return {ok:false,message:'建设后现金将低于安全线'};Cash.change(state, -((quote.cost)), "楼宇建设");lot.floorConstruction={type:type,name:quote.name,cost:quote.cost,totalMonths:quote.months,monthsLeft:quote.months,targetFloor:quote.nextFloor,started:state.year+'年'+state.month+'月'};state.estate.history.unshift({date:lot.floorConstruction.started,text:lot.id+' 启动第 '+quote.nextFloor+' 层 '+quote.name+' 建设'});return {ok:true,message:lot.name+' 第 '+quote.nextFloor+' 层已开工，预计 '+quote.months+' 个月完成'}}
  function rentalUnit(lot,floor){if(floor)return unitAt(lot,floor);var units=rentableUnits(lot);return units.find(function(unit){return unit.listing&&!unit.tenant})||units.find(function(unit){return !unit.tenant})}
  function rentalQuote(state,id,floor,planId){if(planId===undefined){planId=floor;floor=null}var lot=find(state,id),unit=lot&&rentalUnit(lot,floor),plan=rentalPlans[planId],market=unit?marketRent(state,lot,unit.floor):0;if(!lot||lot.owner!=='player'||!unit||!market||!plan)return null;return {floor:unit.floor,type:unit.type,planId:planId,name:plan.name,market:market,rent:Math.round(market*plan.ratio/100)*100,chance:plan.chance,note:plan.note}}
  function listForRent(state,id,floor,planId){if(planId===undefined){planId=floor;floor=null}var lot=find(state,id),quote=rentalQuote(state,id,floor,planId),unit=quote&&unitAt(lot,quote.floor);if(!quote||!unit)return {ok:false,message:'请选择可出租的商业层、研发层或综合层'};if(unit.tenant)return {ok:false,message:'该楼层已有租户'};if(lot.maintenance)return {ok:false,message:'维护中的楼宇不能挂牌'};var useQuote=unit.selfUse&&floorUseQuote(state,id,unit.floor,false);if(useQuote&&useQuote.blocked)return {ok:false,message:useQuote.blocked};unit.selfUse=false;unit.listing={planId:planId,rent:quote.rent,chance:quote.chance,monthsListed:0,listed:state.year+'年'+state.month+'月'};state.estate.tenantHistory.unshift({date:unit.listing.listed,type:'挂牌出租',name:lot.name+' · '+unit.floor+'F',building:quote.name,amount:0});return {ok:true,message:lot.name+' '+unit.floor+'F 已按 '+quote.name+' 挂牌'}}
  function cancelListing(state,id,floor){var lot=find(state,id),unit=lot&&(floor?unitAt(lot,floor):rentableUnits(lot).find(function(x){return x.listing}));if(!unit||!unit.listing)return {ok:false,message:'该楼层当前没有出租挂牌'};delete unit.listing;state.estate.tenantHistory.unshift({date:state.year+'年'+state.month+'月',type:'取消挂牌',name:lot.name+' · '+unit.floor+'F',building:'保持空置',amount:0});return {ok:true,message:lot.name+' '+unit.floor+'F 已取消挂牌'}}
  function settleListings(state){var e=ensure(state).estate,notices=[];e.lots.forEach(function(lot){if(lot.owner!=='player'||lot.maintenance)return;rentableUnits(lot).forEach(function(unit){var listing=!unit.tenant&&unit.listing;if(!listing)return;listing.monthsListed++;var roll=Random?Random.seeded(state,'listing|'+lot.id+'|'+unit.floor+'|'+listing.monthsListed+'|'+state.months):(((state.months||0)*31+lot.id.charCodeAt(0)*7+Number(lot.id.slice(-2))*13+unit.floor*11+listing.monthsListed*17)%100),chance=Math.max(0,listing.chance-(lot.floorConstruction?10:0));if(roll>=chance)return;var _cat=tenantCategory(lot,unit.floor),defs=((tenantDefs[_cat]||tenantDefs.retail).filter(function(d){return tenantDefActive(d,state.year)}));if(!defs.length)defs=tenantDefs.retail;var def=defs[e.tenantSeq%defs.length];e.tenantSeq++;var starRoll=Random?Random.seeded(state,'tenant-star|'+e.tenantSeq+'|'+state.months,100):((e.tenantSeq*7)%100),star=starRoll<TENANT_STAR_RATE*100;
        unit.tenant={id:'TENANT-'+e.tenantSeq,name:def.name,rent:listing.rent,monthsLeft:12,monthsHeld:0,occupancy:100,totalEarned:0,expansionHandled:false,rentStartsNext:true,star:star,baseRent:listing.rent};
        if(star){lot.trafficBonus=Math.min(.3,(lot.trafficBonus||0)+TENANT_STAR_TRAFFIC);notices.push(def.name+' 是小有名气的招牌店铺，为 '+lot.name+' 带来稳定客流')}delete unit.listing;e.tenantHistory.unshift({date:state.year+'年'+state.month+'月',type:'租户入驻',name:def.name,building:lot.name+' · '+unit.floor+'F',amount:0});notices.push(def.name+' 已签约入驻 '+lot.name+' '+unit.floor+'F')})});return notices}
  function resolveTenantExpansion(state,id,floor,choice,tenantId){if(choice===undefined){choice=floor;floor=null}var lot=find(state,id),unit=lot&&(floor?unitAt(lot,floor):rentableUnits(lot).find(function(x){return x.tenant&&x.tenant.expansion})),tenant=unit&&unit.tenant,request=tenant&&tenant.expansion;if(!lot||lot.owner!=='player'||!tenantActive(tenant)||!request||(tenantId!==undefined&&tenant.id!==tenantId)||['invest','decline'].indexOf(choice)<0)return {ok:false,message:'当前没有待处理的扩租申请'};var cost=tenant.rent*2,safety=(state.companyFinance&&state.companyFinance.safetyCash)||0,oldRent=tenant.rent;if(choice==='invest'){if(state.cash-cost<safety)return {ok:false,message:'改造后现金将低于安全线'};Cash.change(state, -((cost)), "租户扩建");tenant.rent=Math.round(oldRent*1.1/100)*100;tenant.monthsLeft+=6;state.rep=Math.min(100,(state.rep||0)+1)}else tenant.monthsLeft+=3;tenant.expansionHandled=true;delete tenant.expansion;state.estate.tenantHistory.unshift({date:state.year+'年'+state.month+'月',type:choice==='invest'?'批准扩租':'维持原租约',name:tenant.name,building:lot.name+' · '+unit.floor+'F',amount:choice==='invest'?-cost:0});return {ok:true,message:choice==='invest'?'扩租改造已批准，月租提升至 '+tenant.rent.toLocaleString()+' 元':'已维持原方案，租期延长 3 个月'}}
  function settleTenants(state){
    var e=ensure(state).estate,notices=[];
    e.lots.forEach(function(lot){if(lot.owner!=='player')return;
      rentableUnits(lot).forEach(function(unit){
        var t=unit.tenant;if(!t)return;
        // 租户生态（2026-09-26）：倒闭判定先行——经营不善的租户随时可能退场。
        var closeRoll=Random?Random.seeded(state,'tenant-close|'+t.id+'|'+state.months,100):((state.months*13+t.id.length*7)%100);
        if(!t.noClose&&closeRoll<tenantCloseChance(state,lot,unit,t)*100){
          e.tenantHistory.unshift({date:state.year+'年'+state.month+'月',type:'租户退场',name:t.name,building:lot.name+' · '+unit.floor+'F（经营不善）',amount:0});
          notices.push(t.name+' 经营不善停业，'+lot.name+' '+unit.floor+'F 空置');
          if(isStarTenant(t))lot.trafficBonus=Math.max(0,(lot.trafficBonus||0)-TENANT_STAR_TRAFFIC);
          delete unit.tenant;return;
        }
        if(tenantActive(t)){
          if(t.rentStartsNext){t.rentStartsNext=false;return}
          var earned=Math.round(t.rent*tenantRate(lot));Cash.change(state,earned,'地产租金');t.totalEarned+=earned;t.monthsHeld++;t.monthsLeft--;
          // 老租户租金成长：每满 24 个月 +5%（对齐 baseRent 防复利漂移）
          if(t.monthsHeld>0&&t.monthsHeld%TENANT_GROWTH_MONTHS===0&&t.baseRent){
            t.rent=Math.round(t.baseRent*(1+TENANT_GROWTH_RATE*Math.floor(t.monthsHeld/TENANT_GROWTH_MONTHS))/100)*100;
            e.tenantHistory.unshift({date:state.year+'年'+state.month+'月',type:'租金成长',name:t.name,building:lot.name+' · '+unit.floor+'F',amount:t.rent});
          }
          if(t.monthsLeft>0&&t.monthsHeld===3&&!t.expansionHandled){t.expansion={requested:state.year+'年'+state.month+'月',cost:t.rent*2};notices.push(lot.name+' '+unit.floor+'F 收到 '+t.name+' 的扩租申请，请在租约到期前处理')}
        }
        if(!tenantActive(t)){
          // 到期主动续约：明星必续、老租户高粘性——房东不用每次重新挂牌。
          var renewRoll=Random?Random.seeded(state,'tenant-renew|'+t.id+'|'+state.months,100):((state.months*29+t.id.length*11)%100);
          if(!t.noAutoRenew&&renewRoll<tenantRenewChance(state,lot,unit,t)*100){
            t.monthsLeft=12;t.expansionHandled=false;t.expansion=null;
            notices.push(t.name+' 主动续约 '+lot.name+' '+unit.floor+'F（合作满 '+t.monthsHeld+' 个月）');
            e.tenantHistory.unshift({date:state.year+'年'+state.month+'月',type:'续约',name:t.name,building:lot.name+' · '+unit.floor+'F',amount:t.rent});
            return;
          }
          var expired=t.expansion?'；未处理的扩租申请已失效':'';
          e.tenantHistory.unshift({date:state.year+'年'+state.month+'月',type:'租约到期',name:t.name,building:lot.name+' · '+unit.floor+'F'+expired,amount:0});
          notices.push(t.name+' 租约到期，'+lot.name+' '+unit.floor+'F 恢复空置'+expired);delete unit.tenant;
        }
      });
    });return notices;
  }
  function leaseSummary(state){
    var leases=ensure(state).estate.leases,rent=leases.reduce(function(n,x){return n+x.rent},0),arrears=leases.reduce(function(n,x){return n+x.arrears*x.rent},0);
    return {count:leases.length,deposits:leases.reduce(function(n,x){return n+x.deposit},0),rent:rent,arrears:arrears,due:rent+arrears};
  }
  function leaseArrearsQuote(state,id){
    var item=ensure(state).estate.leases.find(function(x){return x.id===id});
    if(!item)return {ok:false,message:'租赁合同不存在'};
    var amount=item.arrears*item.rent,message=!amount?'该合同没有欠租':state.cash<amount?'现金不足，无法补齐欠租':'可补缴欠租';
    return {ok:amount>0&&state.cash>=amount,message:message,name:leaseDefs[item.type].name,amount:amount,afterCash:state.cash-amount};
  }
  function payLeaseArrears(state,id){
    var q=leaseArrearsQuote(state,id);if(!q.ok)return q;
    var item=state.estate.leases.find(function(x){return x.id===id});
    Cash.change(state,-q.amount,'物业租金');item.arrears=0;
    state.estate.leaseHistory.unshift({date:state.year+'年'+state.month+'月',type:'补缴欠租',name:q.name,amount:-q.amount});
    return {ok:true,message:q.name+' 欠租已结清，经营增益恢复；下月租金另计'};
  }
  function leaseExitQuote(state,id){
    var item=ensure(state).estate.leases.find(function(x){return x.id===id});
    if(!item)return null;
    var arrears=item.arrears*item.rent,net=item.deposit-arrears,payment=Math.max(0,-net),blocked=item.monthsHeld<3?'租赁满 3 个月后才能退租':state.cash<payment?'押金不足抵扣欠租，请备足差额后退租':'';
    return {name:leaseDefs[item.type].name,monthsHeld:item.monthsHeld,deposit:item.deposit,arrears:arrears,payout:Math.max(0,net),payment:payment,net:net,afterCash:state.cash+net,blocked:blocked};
  }
  // 三档租赁增益的唯一数据源（2026-09-29 反向统一）：company(办公) / market(销售) / operations(研发)
  // 全部改调此函数，系数只存在于 leaseDefs[type].bonus。
  // 刻意不调 ensure()：本函数会被月结预览路径调用，补写默认字段会破坏纯读断言。
  function leaseBonus(state,type){var leases=(state&&state.estate&&state.estate.leases)||[];return leases.filter(function(x){return x.type===type&&!x.arrears}).length*(leaseDefs[type]?leaseDefs[type].bonus:0)}
  function rentProperty(state,type){var e=ensure(state).estate,def=leaseDefs[type],safety=(state.companyFinance&&state.companyFinance.safetyCash)||0,count=e.leases.filter(function(x){return x.type===type}).length,deposit=leaseDeposit(type,state.year),rent=leaseRent(type,state.year);if(!def)return {ok:false,message:'租赁物业类型不存在'};if(e.leases.length>=3)return {ok:false,message:'物业租赁总数已达到 3 份上限'};if(count>=3)return {ok:false,message:'该类物业已达到 3 份上限'};if(state.cash-deposit<safety)return {ok:false,message:'支付押金后现金将低于安全线'};Cash.change(state, -((deposit)), "租赁押金");var item={id:'LEASE-'+(++e.leaseSeq),type:type,deposit:deposit,rent:rent,monthsHeld:0,arrears:0,started:state.year+'年'+state.month+'月'};e.leases.push(item);e.leaseHistory.unshift({date:item.started,type:'增租',name:def.name,amount:-deposit});return {ok:true,message:'已租入 '+def.name+'，下月起计入固定租金'}}
  function exitLease(state,id){
    var q=leaseExitQuote(state,id);if(!q)return {ok:false,message:'租赁合同不存在'};
    if(q.blocked)return {ok:false,message:q.blocked};
    Cash.change(state,q.deposit,'租赁退还');Cash.change(state,-q.arrears,'物业租金');
    state.estate.leases=state.estate.leases.filter(function(x){return x.id!==id});
    state.estate.leaseHistory.unshift({date:state.year+'年'+state.month+'月',type:'退租',name:q.name,amount:q.net});
    return {ok:true,message:'已退租 '+q.name+'，'+(q.payment?'押金抵扣后补缴 '+q.payment.toLocaleString()+' 元':'返还押金 '+q.payout.toLocaleString()+' 元')};
  }
  function settleLeases(state){
    var e=ensure(state).estate,notices=[];
    e.leases.forEach(function(x){
      var oldArrears=x.arrears,dueMonths=oldArrears+1,paidMonths=Math.min(dueMonths,Math.floor(Math.max(0,state.cash)/x.rent)),paid=paidMonths*x.rent;
      x.monthsHeld++;Cash.change(state,-paid,'物业租金');x.arrears=dueMonths-paidMonths;
      if(oldArrears&&paid)e.leaseHistory.unshift({date:state.year+'年'+state.month+'月',type:'租金结算',name:leaseDefs[x.type].name,amount:-paid});
      if(x.arrears){
        state.rep=Math.max(0,(state.rep||0)-1);
        notices.push(leaseDefs[x.type].name+' 尚欠 '+x.arrears+' 个月租金（'+(x.arrears*x.rent).toLocaleString()+' 元），增益暂停');
      }else if(oldArrears)notices.push(leaseDefs[x.type].name+' 本月租金与欠租已结清，增益恢复');
    });
    return notices;
  }
  function buy(state,id){var lot=find(state,id),safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;if(!lot||lot.owner!=='none')return {ok:false,message:'该地块不可购买'};var landCost=landPrice(lot,state.year);if(state.cash-landCost<safety)return {ok:false,message:'购地后现金将低于安全线'};Cash.change(state, -((landCost)), "购地");lot.owner='player';state.estate.selected=id;state.estate.transactions.unshift({date:state.year+'年'+state.month+'月',type:'购买土地',name:id,amount:-landCost});state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:'购入 '+id});var _won2=checkWholeStreet(state);return {ok:true,message:'已购入 '+id+'，支出 ¥'+landCost.toLocaleString()}}
  function build(state,id,use,style){var lot=find(state,id),plan=uses[use];if(!lot||lot.owner!=='player'||lot.floors||lot.construction)return {ok:false,message:'该地块暂不能施工'};if(!plan||!styles[style])return {ok:false,message:'请选择有效的用途和楼宇样式'};var planCost=buildCost(plan.cost,state.year);if(state.cash<planCost)return {ok:false,message:'现金不足，无法启动建设'};Cash.change(state, -((planCost)), "楼宇建设");lot.construction={use:use,style:style,totalMonths:plan.months,monthsLeft:plan.months,cost:planCost,originalCost:planCost,approvedCost:planCost,extraCost:0,paused:false,changeResolved:false,history:[]};state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:id+' 开工建设'+plan.name});return {ok:true,message:id+' 已开工，预计 '+plan.months+' 个月竣工'}}
  function changeOptions(state,id){var lot=find(state,id),c=lot&&lot.construction,change=c&&c.change;if(!change)return null;var optimizeCost=Math.ceil(change.extraCost*.45/1000)*1000;return {accept:{cost:change.extraCost,delay:change.delay,floors:1,risk:'低'},optimize:{cost:optimizeCost,delay:0,floors:1,risk:'中'},pause:{cost:0,delay:0,floors:c.finalFloors||1,risk:'待评估'}}}
  function resolveChange(state,id,action){var lot=find(state,id),c=lot&&lot.construction,change=c&&c.change,options=changeOptions(state,id),plan=options&&options[action];if(!change||!plan)return {ok:false,message:'当前没有可处理的施工变更'};if(action==='pause'){c.paused=true;change.status='paused';c.history.unshift({date:state.year+'年'+state.month+'月',text:'暂停施工，等待重新审批'});return {ok:true,message:id+' 已暂停施工'}}if(state.cash<plan.cost)return {ok:false,message:'现金不足，无法批准该方案'};Cash.change(state, -((plan.cost)), "施工变更");c.extraCost+=plan.cost;c.cost+=plan.cost;c.approvedCost=c.cost;c.totalMonths+=plan.delay;c.monthsLeft+=plan.delay;c.finalFloors=plan.floors;c.changeResolved=true;c.paused=false;c.history.unshift({date:state.year+'年'+state.month+'月',text:(action==='accept'?'接受变更':'优化方案')+' · 追加 '+plan.cost+' 元'+(plan.delay?' · 延期 '+plan.delay+' 个月':'')});c.lastChange=Object.assign({},change,{action:action,cost:plan.cost,delay:plan.delay,risk:plan.risk});delete c.change;state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:id+' '+(action==='accept'?'批准施工变更':'采用优化施工方案')});return {ok:true,message:action==='accept'?'已批准变更，工期增加 '+plan.delay+' 个月':'已采用优化方案，原工期不变'}}
  function resume(state,id){var lot=find(state,id),c=lot&&lot.construction;if(!c||!c.paused||!c.change)return {ok:false,message:'该项目当前不可复工'};c.paused=false;c.change.status='pending';c.history.unshift({date:state.year+'年'+state.month+'月',text:'恢复审批，施工仍等待方案确认'});return {ok:true,message:id+' 已恢复审批，请选择变更方案'}}
  function rename(state,id,name){var lot=find(state,id),clean=String(name||'').trim();if(!lot||lot.owner!=='player'||!lot.floors)return {ok:false,message:'该楼宇不可改名'};if(clean.length<2||clean.length>24)return {ok:false,message:'楼宇名称需要 2—24 个字'};lot.name=clean;state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:lot.id+' 更名为 '+clean});return {ok:true,message:'楼宇名称已保存'}}
  function adSlots(lot){return lot&&lot.floors?1+(lot.floors>=3?1:0):0}
  // 广告位报价唯一出口：签约弹窗与实际入账都按当年租金指数换算，避免报价与实收脱节。
  // 广告报价（2026-09-26 楼宇广告招商）：从年代表取 offer；带租户的楼招商溢价 15%——
  // 人流量是广告价值的来源，满租楼比空楼值钱。
  function adQuote(state,offerId,lot){
    var eraList=adOfferList(state.year),offer=null;
    for(var i=0;i<eraList.length;i++)if(eraList[i].id===offerId){offer=eraList[i];break}
    if(!offer)offer=adOffers[offerId];
    if(!offer)return null;
    var tenanted=lot&&lot.units?lot.units.filter(function(u){return u.tenant}).length:0,
        occupancyBoost=tenanted>0?1.15:1,
        monthly=Math.round(offer.monthly*rentIndex(state.year)*occupancyBoost/100)*100,
        maintenance=Math.round(offer.maintenance*rentIndex(state.year)/100)*100;
    return {id:offerId,name:offer.name,months:offer.months,monthly:monthly,maintenance:maintenance,occupancyBoost:occupancyBoost,tenanted:tenanted,net:adNet({monthly:monthly,maintenance:maintenance},lot?incomeRate(lot):1)}}
  // 整楼冠名（2026-09-26）：5 层且全满租的楼可签冠名广告——最高形态的楼宇招商。
  // 月费 = 全楼月租金 × 20%，楼名带品牌前缀；退租任一租户即违约终止（补 1 月罚金）。
  function namingQuote(state,id,brandName){
    var lot=find(state,id);
    if(!lot||lot.owner!=='player')return {ok:false,message:'只有自有楼宇可以冠名'};
    if(!lot.floors||lot.floors<5)return {ok:false,message:'冠名需要 5 层楼宇'};
    var units=lot.units||[],tenanted=units.filter(function(u){return u.tenant});
    if(units.length<5||tenanted.length<units.length)return {ok:false,message:'冠名需要全部楼层满租（当前 '+tenanted.length+'/'+units.length+'）'};
    var totalRent=tenanted.reduce(function(n,u){return n+u.tenant.rent},0);
    return {ok:true,lotId:id,lot:lot,brand:String(brandName||'').slice(0,12),monthly:Math.round(totalRent*.2/100)*100,totalRent:totalRent,
      note:'冠名后楼名显示为「'+String(brandName||'').slice(0,12)+lot.name+'」，任一租户退场即违约（罚 1 个月冠名费）'};
  }
  // 冠名月结：满租存续则收钱；有退租即违约终止+罚金
  function settleNaming(state){
    var e=ensure(state).estate,notices=[];
    e.lots.forEach(function(lot){
      if(!lot.naming)return;
      var units=lot.units||[],tenanted=units.filter(function(u){return u.tenant});
      if(tenanted.length<units.length){
        // P2（2026-11-30 修复审查）：罚金加现金校验——旧写法直接 Cash.change(-penalty)，现金 1000 也照扣 3800 → 现金转负，
        // 同月后面的区域/租赁/分部结算全被记成欠费。付不起就记欠并扣声望，与项目其它「现金不足」分支同口径。
        var penalty=lot.naming.monthly,paidNaming=state.cash>=penalty;
        if(paidNaming)Cash.change(state,-penalty,'冠名违约金');
        else{state.estate.namingArrears=(Number(state.estate.namingArrears)||0)+penalty;state.rep=Math.max(0,(state.rep||0)-1)}
        notices.push('「'+(lot.displayName||lot.name)+'」有租户退场，冠名违约终止（罚金 ¥'+penalty.toLocaleString()+(paidNaming?'）':'，现金不足记欠，公司声望 -1）'));
        state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:lot.name+' 冠名终止（违约'+(paidNaming?'':'，罚金记欠')+'）'});
        delete lot.naming;delete lot.displayName;
        return;
      }
      Cash.change(state,lot.naming.monthly,'楼宇冠名费');
    });
    return notices;
  }
  function leaseAd(state,id,offerId){
    var lot=find(state,id),eraList=adOfferList(state.year),offer=null;
    for(var _i=0;_i<eraList.length;_i++)if(eraList[_i].id===offerId){offer=eraList[_i];break}
    if(!offer)offer=adOffers[offerId];if(!lot||lot.owner!=='player'||!lot.floors)return {ok:false,message:'该楼宇不能出租广告位'};if(!offer)return {ok:false,message:'广告方案不存在'};if(lot.ads.length>=adSlots(lot))return {ok:false,message:'当前广告位已全部出租'};if(lot.ads.some(function(ad){return ad.id===offerId}))return {ok:false,message:'该广告合同已经生效'};var q=adQuote(state,offerId,lot);lot.ads.push({id:offerId,name:q.name,monthly:q.monthly,maintenance:q.maintenance,monthsLeft:q.months,totalMonths:q.months,earned:0});state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:lot.id+' 与'+q.name+'签订广告合同'});return {ok:true,message:'广告合同已生效，当前预计月净收 ¥'+q.net.toLocaleString()+'（随楼宇状态变化）'}}
  function constructionCompletion(lot){
    var c=lot.construction,fc=lot.floorConstruction;
    return {building:!!(c&&!c.paused&&!c.change&&c.monthsLeft<=1),floor:!!(fc&&fc.monthsLeft<=1)};
  }
  // 业主命运月结播报（2026-09-26）：甩卖开始/窗口关闭/扩楼，各播一次（哨兵幂等）。
  function settleLotFates(state){
    var e=ensure(state).estate,notices=[];
    if(!Array.isArray(e.lotFateNotified))e.lotFateNotified=[];
    var now=state.year*12+(state.month||1);
    Object.keys(LOT_FATES).forEach(function(id){
      var fate=LOT_FATES[id],lot=find(state,id),key=fate.year+'-'+id;
      if(!lot||lot.owner!=='npc')return;
      var start=fate.year*12+fate.month,end=start+fate.months;
      if(e.lotFateNotified.indexOf(key+'-open')<0&&now>=start&&now<end){
        e.lotFateNotified.push(key+'-open');
        notices.push('【物业甩卖】'+fate.title+' · '+lot.name+' 折价 '+Math.round(fate.discount*100)+'%（'+Math.round((1-fate.discount)*10)/10+'× 估值）· 窗口 '+fate.months+' 个月');
      }
      if(e.lotFateNotified.indexOf(key+'-close')<0&&now>=end&&lot.ownerName!=='园区物业运营方'){
        e.lotFateNotified.push(key+'-close');
        lot.ownerName='园区物业运营方';
        notices.push('【甩卖结束】'+lot.name+'由园区物业运营方接手，恢复常规报价');
        e.history.unshift({date:state.year+'年'+state.month+'月',text:lot.name+'甩卖窗口关闭，物业运营方接手'});
      }
    });
    Object.keys(LOT_EVENTS).forEach(function(id){
      var ev=LOT_EVENTS[id],lot=find(state,id),key=ev.year+'-'+id;
      if(!lot||lot.owner!=='npc'||lot.ownerName==='园区物业运营方')return;
      if(e.lotFateNotified.indexOf(key+'-event')<0&&now>=ev.year*12+ev.month){
        e.lotFateNotified.push(key+'-event');
        if(ev.kind==='expand'){
          if(lot.floors<5){
            lot.floors++;
            notices.push('【园区动态】'+ev.title+' · '+lot.name+' 加建至 '+lot.floors+' 层');
          }else{
            lot.yieldBonus=Math.min(.15,(lot.yieldBonus||0)+.05);
            notices.push('【园区动态】'+ev.title+' · '+lot.name+'已封顶，改为整体翻新（收益 +5%）');
          }
          e.history.unshift({date:state.year+'年'+state.month+'月',text:ev.story});
        }
      }
    });
    return notices;
  }
  // 分部结算挪到月结末尾（P2，2026-11-30）：原先排在所有收入之前，分部会在同月收入到账前就因「现金不足」被关停。
  function settleMonth(state){var notices=settleLotFates(state).concat(settleNaming(state),settleRegion(state),settleLeases(state),settleListings(state),settleTenants(state));ensure(state).estate.lots.forEach(function(lot){var completion=constructionCompletion(lot),c=lot.construction,fc=lot.floorConstruction,offline=!!lot.maintenance,rate=incomeRate(lot),before=lot.condition,valueBefore=value(lot,state.year),floorCompleted=false;if(c&&!c.paused&&!c.change){c.monthsLeft--;if(!c.changeResolved&&c.monthsLeft>0){c.change={reason:'地下管线与原勘察记录不符',contractor:'京华建设工程队',extraCost:Math.ceil(c.originalCost*.15/1000)*1000,delay:1,status:'pending'};c.history.unshift({date:state.year+'年'+state.month+'月',text:'发现地下管线异常，施工等待审批'});notices.push(lot.id+' 施工发现方案变更，已暂停等待审批')}else if(completion.building){lot.use=c.use;lot.style=c.style;lot.floors=1;lot.floorUses=floorTypes(lot);lot.units=syncUnits(lot);lot.units.forEach(function(unit){unit.selfUse=false});lot.condition=100;lot.yieldBonus=0;lot.name=uses[c.use].name;state.estate.completionQueue.push({kind:'building',lotId:lot.id,name:lot.name,style:lot.style,use:uses[lot.use].name,floorName:uses[lot.use].name,beforeFloors:0,afterFloors:lot.floors,cost:c.approvedCost,valueBefore:valueBefore,valueAfter:value(lot,state.year),effect:'空置待运营；以下为自用或签约后的效果：'+uses[lot.use].effect,date:state.year+'年'+state.month+'月'});delete lot.construction;state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:lot.id+' '+lot.name+' 竣工'});notices.push(lot.id+' '+lot.name+'竣工')}}if(fc){fc.monthsLeft--;if(completion.floor){var oldFloors=lot.floors;lot.floors++;lot.floorUses=floorTypes(lot).slice(0,oldFloors);lot.floorUses.push(fc.type);lot.units=syncUnits(lot);lot.units[lot.units.length-1].selfUse=false;lot.condition=Math.round(((lot.condition||100)*oldFloors+100)/lot.floors);floorCompleted=true;state.estate.completionQueue.push({kind:'floor',lotId:lot.id,name:lot.name,style:lot.style,use:uses[lot.use].name,floorName:fc.name,beforeFloors:oldFloors,afterFloors:lot.floors,cost:fc.cost,valueBefore:valueBefore,valueAfter:value(lot,state.year),effect:'空置待运营；以下为自用或签约后的效果：'+floorDefs[fc.type].effect,date:state.year+'年'+state.month+'月'});state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:lot.id+' 第 '+lot.floors+' 层 '+fc.name+' 竣工'});notices.push(lot.name+' 第 '+lot.floors+' 层 '+fc.name+'竣工');delete lot.floorConstruction}}if(offline){lot.maintenance.monthsLeft--;if(lot.maintenance.monthsLeft<=0){lot.condition=lot.maintenance.target;lot.yieldBonus=lot.maintenance.yieldBonus;var record=state.estate.maintenanceHistory.find(function(x){return x.id===lot.maintenance.historyId});if(record)record.result='完成 · 状态 '+lot.condition+'%';notices.push(lot.name+' '+lot.maintenance.name+'完成');delete lot.maintenance}}else if(lot.owner==='player'&&lot.floors&&!floorCompleted){lot.condition=Math.max(20,lot.condition-2);if(before>=70&&lot.condition<70)notices.push(lot.name+' 状态降至一般，经营收益开始衰减');if(before>=45&&lot.condition<45)notices.push(lot.name+' 状态较差，建议立即维护')}lot.ads=lot.ads.filter(function(ad){var net=adNet(ad,rate);Cash.change(state, net, "广告位净收款");ad.earned+=net;lot.adRevenue+=net;ad.monthsLeft--;if(ad.monthsLeft<=0){state.estate.history.unshift({date:state.year+'年'+state.month+'月',text:lot.id+' '+ad.name+'广告合同到期'});notices.push(ad.name+'广告合同到期');return false}return true})});
    // 全部收入到账后再结算分部月租：付得起就留，付不起才关（规则不变，只是不再被时序误伤）。
    return notices.concat(settleBranches(state),settleNpcOffer(state))}
  window.EstateGame={adOfferList:adOfferList,adOfferEras:adOfferEras,namingQuote:namingQuote,tenantCloseChance:tenantCloseChance,tenantRenewChance:tenantRenewChance,isStarTenant:isStarTenant,lotFateWindow:lotFateWindow,distressQuote:distressQuote,buyDistressedLot:buyDistressedLot,regions:regions,branchDefs:branchDefs,branchPreview:branchPreview,openBranch:openBranch,closeBranch:closeBranch,branchEffects:branchEffects,BRANCH_LIMIT:BRANCH_LIMIT,BRANCH_CAP:BRANCH_CAP,checkWholeStreet:checkWholeStreet,landIndex:landIndex,rentIndex:rentIndex,landPrice:landPrice,buildCost:buildCost,floorRent:floorRent,leaseRent:leaseRent,leaseDeposit:leaseDeposit,adQuote:adQuote,constructionCompletion:constructionCompletion,tenantActive:tenantActive,residentNote:residentNote,uses:uses,styles:styles,regions:regions,zones:zones,floorDefs:floorDefs,leaseDefs:leaseDefs,tenantDefs:tenantDefs,rentalPlans:rentalPlans,maintenancePlans:maintenancePlans,adOffers:adOffers,npcBuyers:npcBuyers,ensure:ensure,find:find,repairIds:repairBranchIds,floorTypes:floorTypes,rentableUnits:rentableUnits,unitAt:unitAt,floorUseQuote:floorUseQuote,setFloorSelfUse:setFloorSelfUse,officeCapacityBonus:officeCapacityBonus,researchBonus:researchBonus,regionStatus:regionStatus,regionEffects:regionEffects,regionCost:regionCost,regionBill:regionBill,payRegionArrears:payRegionArrears,zoneStatus:zoneStatus,zoneEffects:zoneEffects,unlockZone:unlockZone,moveRegion:moveRegion,tenantCategory:tenantCategory,incomeRate:incomeRate,value:value,lotIncome:lotIncome,lotTenantIncome:lotTenantIncome,lotAdIncome:lotAdIncome,adNet:adNet,marketRent:marketRent,floorQuote:floorQuote,buildFloor:buildFloor,rentalQuote:rentalQuote,listForRent:listForRent,cancelListing:cancelListing,maintenanceQuote:maintenanceQuote,scheduleAssetMaintenance:scheduleAssetMaintenance,acquisitionQuote:acquisitionQuote,inspectAsset:inspectAsset,acquireAsset:acquireAsset,saleQuote:saleQuote,sellAsset:sellAsset,currentNpcOffer:currentNpcOffer,createNpcOffer:createNpcOffer,resolveNpcOffer:resolveNpcOffer,tenantIncome:tenantIncome,resolveTenantExpansion:resolveTenantExpansion,leaseSummary:leaseSummary,leaseArrearsQuote:leaseArrearsQuote,payLeaseArrears:payLeaseArrears,leaseExitQuote:leaseExitQuote,leaseBonus:leaseBonus,rentProperty:rentProperty,exitLease:exitLease,buy:buy,build:build,changeOptions:changeOptions,resolveChange:resolveChange,resume:resume,rename:rename,adSlots:adSlots,leaseAd:leaseAd,settleMonth:settleMonth};
})();
