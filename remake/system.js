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
    {id:'longevity',name:'持续经营',desc:'经营满 5 年，并完成过至少一次月结。',reward:5500,honor:3,fame:0,test:function(s){return (s.months||0)>=60&&((s.report||{}).months||[]).length>0}},

    // ── 成就扩容（2026-09-24）：11→18，覆盖新系统与叙事时刻 ──
    {id:'hnte-cert',name:'高新技术企业',desc:'通过高新技术企业认定，研发型公司的身份认证。',reward:12000,honor:4,test:function(s){return !!(s.companyFinance&&s.companyFinance.hnte&&s.companyFinance.hnte.valid)}},
    {id:'equity-first',name:'股权绑定',desc:'第一次授予核心成员虚拟股权——用未来留住现在。',reward:8000,honor:3,test:function(s){return ((s.talent||{}).employees||[]).some(function(e){return e.equityGrant})}},
    {id:'poach-defend',name:'守土有责',desc:'在挖角要约期内成功加薪挽留核心成员。',reward:6000,honor:3,
      // P2-7（2026-11-29 修复评审）：加薪挽留（talent.js raiseSalary）写的是员工个人 history，
      // 旧判定读 state.talent.history（只有士气型挽留「挽留沟通完成」写入）→ 永不触发。
      test:function(s){return ((s.talent||{}).employees||[]).some(function(e){return JSON.stringify(e.history||[]).indexOf('加薪挽留成功')>=0})}},
    {id:'festival-exhibit',name:'电脑节参展商',desc:'在中关村电脑节租展位参展，站上时代舞台。',reward:9000,honor:4,test:function(s){var f=(s.progression||{}).flags||{};if(f.festivalExhibit)return true;var _ch=JSON.stringify((s.report||{}).chronicle||[]);return _ch.indexOf('电脑节')>=0&&/参展|展位/.test(_ch)}},
    {id:'y2k-hero',name:'千年虫幸存者',desc:'完成一次千年虫系统修复项目——世纪之交的关键一单。',reward:10000,honor:4,test:function(s){return ((s.history||[]).some(function(x){return x.ok&&x.name&&x.name.indexOf('千年虫')>=0}))}},
    // 2026-11-30 修复审查 P1-A3：2026-11-29 的 A-1 把年度目标改成「结算后归档进 annualGoals[] 并把 annualGoal 置 null」，
    // 但本判定仍读 report.annualGoal.settled → 结算后恒为空，成就永久不可达（上轮修复引入的回归）。
    // 改读归档表；兼容还没归档的旧档（annualGoal.settled 仍为 true 的存档）。
    {id:'annual-goal',name:'说到做到',desc:'完成一次自设年度目标。',reward:5000,honor:3,test:function(s){var r=s.report||{},archived=(r.annualGoals||[]).some(function(g){return g&&g.settled&&g.met!==false}),current=r.annualGoal&&r.annualGoal.settled&&r.annualGoal.met!==false?r.annualGoal:null;return archived||!!current}},
    {id:'anniversary-20',name:'二十年老店',desc:'公司成立 20 周年——中关村见证了你的名字。',reward:15000,honor:5,test:function(s){return ((s.report||{}).anniversaryDone||[]).indexOf(20)>=0}},
    {id:'full-era',name:'完整时代',desc:'从 1984 一路经营到 2027 年——亲历整个信息时代。',reward:20000,honor:6,test:function(s){return (s.months||0)>=516}},

    // ── 年代限定成就（2026-09-29）：窗口错过不再来 ──────────────────────────
    // 前 18 项成就任何时候都能补做，玩家没有"此刻不做就永远拿不到"的压力，
    // 43 年的时间轴也就失去了节点感。这 5 项绑死技术代际窗口：
    // web 平台 1994 开放（中国接入国际互联网）、mobile 2009（3G 发牌）、
    // cloud 2015（云服务普及）、2023 起为生成式 AI 时代（游戏 2026 收官，天然是晚期限定）。
    // 判定一律读"已发生的事实"（产品记录的 platform / releasedYear、事件史里的选项），
    // 不读"当前年份"——否则成就会在窗口关闭后从已完成退回未完成，那不是限定，是惩罚。
    {id:'era-web',name:'触网',desc:'在 1994—1999 年间发布一款互联网平台产品：中国接入国际互联网的头五年，错过不再来。',reward:9000,honor:4,fame:3,test:function(s){return ((s.operations||{}).products||[]).some(function(p){return p.platform==='web'&&p.releasedYear>=1994&&p.releasedYear<=1999})}},
    {id:'era-mobile',name:'移动元年',desc:'在 2009—2013 年间发布一款移动平台产品：3G 发牌到 4G 普及之间的窗口期。',reward:10000,honor:4,fame:3,test:function(s){return ((s.operations||{}).products||[]).some(function(p){return p.platform==='mobile'&&p.releasedYear>=2009&&p.releasedYear<=2013})}},
    {id:'era-cloud',name:'云上布局',desc:'在 2015—2019 年间发布一款云服务平台产品：把软件从光盘搬进数据中心。',reward:11000,honor:4,fame:3,test:function(s){return ((s.operations||{}).products||[]).some(function(p){return p.platform==='cloud'&&p.releasedYear>=2015&&p.releasedYear<=2019})}},
    {id:'era-ai',name:'AI 浪潮',desc:'在 2023 年及以后发布一款自研产品：生成式 AI 时代仍在牌桌上。',reward:12000,honor:5,fame:4,test:function(s){return ((s.operations||{}).products||[]).some(function(p){return (p.releasedYear||0)>=2023})}},
    {id:'era-contrarian',name:'逆势者',desc:'在历史危机事件中主动选择逆势投入或逆势扩张——别人收缩时你押注。',reward:10000,honor:5,test:function(s){return ((((s.progression||{}).economy)||{}).history||[]).some(function(h){return /逆势/.test(h.choice||'')})}},  ];
  function ensure(state){if(!state.system)state.system={read:[],claimed:[],guideClaimed:[],settings:{density:'comfortable',motion:true},guideSeen:false};var x=state.system;if(!Array.isArray(x.read))x.read=[];if(!Array.isArray(x.claimed))x.claimed=[];if(!Array.isArray(x.guideClaimed))x.guideClaimed=[];if(!x.settings)x.settings={density:'comfortable',motion:true};return state}
  function achievements(state){ensure(state);return achievementDefs.map(function(a){return Object.assign({},a,{reward:eraCash(state,a.reward),complete:!!a.test(state),claimed:state.system.claimed.includes(a.id)})})}
  function claim(state,id){var a=achievements(state).find(function(x){return x.id===id});if(!a)return {ok:false,message:'成就不存在'};if(!a.complete)return {ok:false,message:'尚未满足成就条件'};if(a.claimed)return {ok:false,message:'奖励已经领取'};state.system.claimed.push(id);if(a.reward>0){Cash.change(state, a.reward, "成就奖励");}state.rep=Math.min(100,(state.rep||0)+1+(a.honor||0));if(a.fame&&state.market)state.market.awareness=Math.min(100,(state.market.awareness||0)+a.fame);return {ok:true,message:'领取 '+a.name+' 奖励：'+(a.reward>0?'¥'+a.reward.toLocaleString()+'、':'')+'声望 +'+(1+(a.honor||0))+(a.fame?'、知名度 +'+a.fame:'')}}
  // ── 阶段目标链 ────────────────────────────────────────────────────────────
  // 旧版只有 4 步起步目标，第 1 个月就能全部做完，之后 42 年没有任何"下一步"。
  // 现按 创业起步 → 立足市场 → 规模扩张 → 行业领袖 四阶段推进：每阶段完成前始终给出当前目标。
  // 设计约束：① 每项都要有"任一路线都能做"的替代条件（自研 or 代理 or 地产），否则纯代理/纯地产玩家会被永久卡住；
  // ② 净资产门槛用固定名义值而非年代指数——实测 43 年长局的财富积累远慢于 CPI（代理路线第 20 年才 2.2M），
  //    挂指数会让门槛在 2000 年后变成不可能完成的目标。档位由 long-run 长局探针校准，改前先跑护栏。
  function netWorth(state){
    var base=Number(state.cash)||0;
    if(window.CompanyGame&&window.EstateGame&&window.OperationsGame){try{
      // 2026-11-19：净资产须扣负债（贷款/物业欠费/欠薪），与企业排名口径一致——否则借钱即可虚增净资产完成目标。
      var a=CompanyGame.assets(state).total,cf=state.companyFinance||{},
        debt=(cf.loan?cf.loan.remaining:0)+(cf.propertyArrears||0)+(window.TalentGame?TalentGame.arrears(state):0);
      return base+a-debt;
    }catch(_){return base}}
    return base;
  }
  function ownedLots(state){return (((state.estate||{}).lots)||[]).filter(function(l){return l.owner==='player'})}
  function builtLots(state){return ownedLots(state).filter(function(l){return (l.floors||0)>=1})}
  function activeProducts(state){return (((state.operations||{}).products)||[]).filter(function(p){return p.status==='active'})}
  function activeAgencies(state){return (((state.market||{}).agencies)||[]).filter(function(a){return a.status!=='retired'})}
  function overseasCount(state){var f=state.companyFinance||{};return ((f.overseasChannels)||[]).length+((f.overseasVentures)||[]).length}
  function sellableCount(state){return activeProducts(state).length+activeAgencies(state).length}
  function textOf(value,state){return typeof value==='function'?value(state):value}
  function money0(n){return Math.round(Number(n)||0).toLocaleString()}
  // 净资产三档（固定名义值）：开局 100 万，实测多数路线 5—7 年做到 150 万、20—30 年做到 400 万、
  // 约半数存活路线在 43 年内跨过 1000 万。
  var GOAL_NET_WORTH_1=1500000,GOAL_NET_WORTH_2=4000000,GOAL_NET_WORTH_3=10000000;
  var goalStages=[
    {id:'startup',name:'创业起步',note:'先把公司跑起来：有人手、有业务、有节奏。',items:[
      {id:'team',name:'组建第一支团队',desc:'招聘至少 1 名员工；开局不会自动配备人手。',reward:3000,metric:function(s){return (s.staff||0)+' / 1 人'},test:function(s){return (s.staff||0)>0}},
      {id:'business',name:'完成首笔回款',desc:'代理产品完成备货并交付订单，或承接商业项目获得首笔回款；纯自研路线可先发布首款产品。',reward:5000,test:function(s){var m=s.market||{},o=s.operations||{};return (m.agencies||[]).some(function(a){return (a.sold||0)>0})||(s.history||[]).some(function(x){return x.ok})||(o.products||[]).length>0}},
      {id:'strategy',name:'确定月度重点',desc:'在月度经营台选择 1 项策略，确认成本与效果。',reward:8000,test:function(s){var o=s.operations||{};return !!o.lastFocusPeriod||(o.history||[]).some(function(x){return /^本月重点：/.test(x.text||'')})}},
      {id:'month',name:'完成首次月结',desc:'先核对待办和现金预测，再推进到下个月。',reward:12000,metric:function(s){return '已结算 '+(s.months||0)+' 个月'},test:function(s){return (s.months||0)>0}}
    ]},
    {id:'growth',name:'立足市场',note:'先用代理交付建立现金流，再把利润投入自研主营业务。',items:[
      {id:'orders-3',name:'完成三笔客户订单',desc:'代理或自研产品累计交付 3 笔客户订单，熟悉备货、交付与回款循环。',reward:10000,
        metric:function(s){return '已交付 '+(((s.market||{}).deliveries)||[]).length+' / 3 笔'},
        test:function(s){return (((s.market||{}).deliveries)||[]).length>=3}},
      {id:'main-product',name:'形成自研主营产品',desc:'完成一款自研产品并发布；长期纯代理路线可让单款代理累计售出 500 件，或建成 1 栋自有楼宇代替。',reward:15000,
        metric:function(s){return '自研 '+((s.operations||{}).products||[]).length+' 款 · 代理最高 '+Math.max(0,...((s.market||{}).agencies||[]).map(function(a){return a.sold||0}))+' 件 · 自有楼宇 '+builtLots(s).length+' 栋'},
        test:function(s){return (((s.operations||{}).products)||[]).length>0||((s.market||{}).agencies||[]).some(function(a){return (a.sold||0)>=500})||builtLots(s).length>0}},
      {id:'second-channel',name:'拓展第二条销售渠道',desc:'把直营门店扩建到 Lv.2，或签约 1 家经销商，或建立 1 条海外渠道。',reward:18000,
        metric:function(s){var m=s.market||{};return '门店 Lv.'+(((m.store||{}).level)||1)+' · 经销 '+((m.dealers||[]).length)+' 家 · 海外 '+overseasCount(s)+' 条'},
        test:function(s){var m=s.market||{};return (((m.store||{}).level)||0)>=2||((m.dealers||[]).length>0)||overseasCount(s)>0}},
      {id:'team-scale',name:'团队扩张到 8 人',desc:'研发、销售与渠道都需要人手支撑。',reward:20000,metric:function(s){return (s.staff||0)+' / 8 人'},test:function(s){return (s.staff||0)>=8}},
      {id:'net-worth-1',name:'净资产跨过首个台阶',desc:'现金、房产、存货与投资合计达到 '+money0(GOAL_NET_WORTH_1)+' 元。',reward:25000,
        metric:function(s){return money0(netWorth(s))+' / '+money0(GOAL_NET_WORTH_1)+' 元'},test:function(s){return netWorth(s)>=GOAL_NET_WORTH_1}}
    ]},
    {id:'scale',name:'规模扩张',note:'用地产、渠道和产品矩阵把公司做成规模企业。',items:[
      {id:'estate-1',name:'建成首栋自有楼宇',desc:'在园区买地并完成建设，把办公与经营放进自己的楼里。',reward:30000,metric:function(s){return builtLots(s).length+' / 1 栋 · 自有地块 '+ownedLots(s).length+' 处'},test:function(s){return builtLots(s).length>0}},
      {id:'portfolio-2',name:'同时经营 2 条业务线',desc:'在售自研与代理产品合计 2 款以上，或自有地块达到 2 处。',reward:40000,
        metric:function(s){return '在售 '+sellableCount(s)+' 款 · 自有地块 '+ownedLots(s).length+' 处'},test:function(s){return sellableCount(s)>=2||ownedLots(s).length>=2}},
      {id:'market-15',name:'打进市场主流',desc:'市场份额达到 15%、品牌知名度达到 40，或在年度评选中获奖 1 次。',reward:35000,
        metric:function(s){var m=s.market||{};return '份额 '+(m.share||0)+'%/15% · 知名度 '+(m.awareness||0)+'/40 · 获奖 '+((window.ReportGame&&ReportGame.careerAwards?ReportGame.careerAwards(s):((s.report||{}).annual||[]).reduce(function(n,x){return n+(x.playerAwards||0)},0)))+' 次'},
        test:function(s){var m=s.market||{};return (m.share||0)>=15||(m.awareness||0)>=40||((window.ReportGame&&ReportGame.careerAwards?ReportGame.careerAwards(s):((s.report||{}).annual||[]).reduce(function(n,x){return n+(x.playerAwards||0)},0)))>0}},
      {id:'net-worth-2',name:'净资产跨过规模线',desc:'现金、房产、存货与投资合计达到 '+money0(GOAL_NET_WORTH_2)+' 元。',reward:45000,
        metric:function(s){return money0(netWorth(s))+' / '+money0(GOAL_NET_WORTH_2)+' 元'},test:function(s){return netWorth(s)>=GOAL_NET_WORTH_2}}
    ]},
    {id:'legacy',name:'行业领袖',note:'把规模变成行业地位：园区、自研产品与品牌。',items:[
      {id:'park-3',name:'自有地块达到 3 处',desc:'连片持有园区地块，形成自有科技园区雏形。',reward:50000,metric:function(s){return ownedLots(s).length+' / 3 处'},test:function(s){return ownedLots(s).length>=3}},
      {id:'own-sales-1000',name:'形成持续自研收益',desc:'自研产品累计售出 1000 件，用真实销量验证长期产品经营能力。',reward:60000,metric:function(s){var sold=(((s.operations||{}).products)||[]).reduce(function(n,p){return n+(Number(p.sold)||0)},0);return '自研累计售出 '+sold+' / 1000 件'},test:function(s){return (((s.operations||{}).products)||[]).reduce(function(n,p){return n+(Number(p.sold)||0)},0)>=1000}},
      {id:'brand-70',name:'品牌与份额双领先',desc:'品牌知名度达到 70，同时市场份额达到 25%。',reward:70000,metric:function(s){var m=s.market||{};return '知名度 '+(m.awareness||0)+'/70 · 份额 '+(m.share||0)+'%/25%'},test:function(s){var m=s.market||{};return (m.awareness||0)>=70&&(m.share||0)>=25}},
      {id:'net-worth-3',name:'净资产跨过行业门槛',desc:'现金、房产、存货与投资合计达到 '+money0(GOAL_NET_WORTH_3)+' 元。',reward:80000,
        metric:function(s){return money0(netWorth(s))+' / '+money0(GOAL_NET_WORTH_3)+' 元'},test:function(s){return netWorth(s)>=GOAL_NET_WORTH_3}}
    ]}
  ];
  function goals(state){
    ensure(state);var claimed=state.system.guideClaimed;
    var rows=goalStages.map(function(stage){
      var items=stage.items.map(function(it){
        var complete=!!it.test(state);
        return {id:it.id,name:it.name,desc:textOf(it.desc,state),reward:eraCash(state,it.reward),metric:it.metric?textOf(it.metric,state):'',complete:complete,claimed:claimed.indexOf(it.id)>=0,claimable:complete&&claimed.indexOf(it.id)<0};
      });
      return {id:stage.id,name:stage.name,note:stage.note,done:items.filter(function(x){return x.complete}).length,total:items.length,items:items};
    });
    var index=-1;rows.forEach(function(r,i){if(index<0&&r.done<r.total)index=i});
    var active=index<0?rows.length-1:index,stage=rows[active];
    var pendingRewards=[];rows.forEach(function(r){r.items.forEach(function(x){if(x.claimable)pendingRewards.push(x)})});
    return {done:stage.done,total:stage.total,current:stage.items.filter(function(x){return !x.complete})[0]||null,items:stage.items,pendingRewards:pendingRewards,allDone:index<0,
      stage:{id:stage.id,name:stage.name,note:stage.note,index:active+1,count:rows.length},stages:rows}
  }
  // P2-3 新手奖励结构化：现金奖励在百万级开局里没有体感，领取时追加可见的结构性反馈。
  var guidePerks={team:{rep:2,label:'声望 +2（小有名气）'},business:{fame:3,label:'知名度 +3（首批客户注意到你）'},strategy:{rep:1,label:'声望 +1（经营有章法）'},month:{fame:2,label:'知名度 +2（平稳起步）'},
    'main-product':{rep:2,fame:3,label:'声望 +2、知名度 +3（主营业务成形）'},'second-channel':{fame:3,rep:1,label:'声望 +1、知名度 +3（渠道外扩）'},'team-scale':{rep:2,label:'声望 +2（团队成形）'},'net-worth-1':{rep:2,label:'声望 +2（资产上台阶）'},
    'estate-1':{rep:3,label:'声望 +3（自有楼宇落成）'},'portfolio-2':{fame:3,rep:1,label:'声望 +1、知名度 +3（业务线扩张）'},'market-15':{fame:4,label:'知名度 +4（打进主流市场）'},'net-worth-2':{rep:2,label:'声望 +2（资产上规模）'},
    'park-3':{rep:3,label:'声望 +3（园区连片）'},'own-sales-1000':{rep:4,fame:4,label:'声望 +4、知名度 +4（自研产品畅销）'},'brand-70':{fame:5,label:'知名度 +5（行业知名）'},'net-worth-3':{rep:3,label:'声望 +3（行业资产规模）'}};
  function findGoal(state,id){var found=null;goals(state).stages.forEach(function(r){r.items.forEach(function(x){if(x.id===id)found=x})});return found}
  function claimGoal(state,id){var item=findGoal(state,id);if(!item)return {ok:false,message:'引导目标不存在'};if(!item.complete)return {ok:false,message:'完成目标后才能领取奖励'};if(item.claimed)return {ok:false,message:'该引导奖励已经领取'};state.system.guideClaimed.push(id);Cash.change(state,item.reward,'阶段目标奖励');state.rep=Math.min(100,(state.rep||0)+1);var perk=guidePerks[id]||{},gotRep=!!perk.rep,gotFame=!!(perk.fame&&state.market);if(gotRep)state.rep=Math.min(100,(state.rep||0)+perk.rep);if(gotFame)state.market.awareness=Math.min(100,(state.market.awareness||0)+perk.fame);return {ok:true,message:'领取 '+item.name+' 奖励 ¥'+item.reward.toLocaleString()+((gotRep||gotFame)?'、'+perk.label:'')}}
  function messages(state){
    ensure(state);var rows=[{id:'welcome',actionable:false,type:'系统',title:'欢迎开始创业',text:'先观察市场、配置团队，再选择采购、自研或商业项目。',target:'home'}],m=state.market||{},f=state.companyFinance||{},o=state.operations||{},event=state.progression&&state.progression.economy&&state.progression.economy.pending;
    (m.orders||[]).filter(function(x){return x.status==='open'}).slice(0,4).forEach(function(x){rows.push({id:'order-'+x.id,type:'市场',title:x.monthsLeft<=0?'订单即将逾期':'待交付客户订单',text:x.customer+'需要 '+x.productName+' × '+x.qty+'，剩余 '+Math.max(0,x.monthsLeft)+' 个月。',target:'market'})});
    // 精简模式不再生成竞争应对或权限审批待办；旧记录仍保留在存档中。
    if(f.propertyArrears>0)rows.push({id:'property-arrears-'+f.propertyArrears,type:'财务',title:'物业维护费待补缴',text:'累计欠费 '+f.propertyArrears.toLocaleString()+' 元，将在下次月结与当期费用一起扣除；出售楼宇不免除已有欠费。',target:'finance'});
    if(f.loan)rows.push({id:'loan-'+f.loan.amount+'-'+f.loan.monthsLeft+'-'+f.loan.nextPayment+'-'+(f.loan.principalArrears||0),actionable:!!(f.loan.principalArrears||f.loan.interestArrears),type:'财务',title:(f.loan.principalArrears||f.loan.interestArrears)?'贷款存在逾期':'贷款待还款',text:'下月应还 '+f.loan.nextPayment.toLocaleString()+' 元，剩余 '+f.loan.monthsLeft+' 期；已含欠息 '+(f.loan.interestArrears||0).toLocaleString()+' 元。',target:'bank'});
    var project=o.project,projectId=project&&(project.id||project.name+'-'+(project.startedYear||''));
    if(project&&project.status==='review'&&project.milestone){var gate=project.milestone==='prototype'&&!project.prototypeReview,decision=window.OperationsGame&&window.OperationsGame.decisionFor(project);rows.push({id:'research-'+projectId+'-'+project.milestone+(gate?'-gate':''),type:'研发',title:'等待决策 · '+(gate?'原型评审':decision?decision.title:'研发里程碑'),text:'《'+project.name+'》已暂停推进，请进入自研工作台比较方案后作出选择。',target:'research'})}
    if(project&&project.status==='ready')rows.push({id:project.id?'release-'+project.id:'release-'+project.name,type:'研发',title:'自研产品等待发布',text:'《'+project.name+'》已完成研发，请进行发布评审。',target:'research'});
    if(event)rows.push({id:'history-'+event.id,type:'历史',title:event.title,text:event.desc+' 请制定本期应对策略。',target:'history'});
    var debt=window.TalentGame?TalentGame.arrears(state):0;
    if(debt)rows.unshift({id:'payroll-due-'+debt,type:'人才',title:'工资待补发 · 欠薪',text:'累计欠薪 '+debt.toLocaleString()+' 元，请到薪资预览补发。',target:'payroll'});
    (o.orders||[]).filter(function(x){return x.status==='payment_due'}).forEach(function(x){rows.push({id:'purchase-due-'+x.id,type:'采购',title:'采购到货等待尾款',text:'订单 '+x.id+' 需支付尾款后验收入库。',target:'procurement'})});
    (m.orders||[]).filter(function(x){return x.status==='overdue'}).forEach(function(x){rows.push({id:'overdue-'+x.id,type:'市场',title:'客户订单已经逾期',text:x.customer+' 的订单需要补救或协商。',target:'market'})});
    rows=rows.concat((state.system.notifications||[]).slice(0,12).map(function(x){return Object.assign({},x,{actionable:false})}));
    return rows.map(function(x){return Object.assign({},x,{actionable:x.actionable!==false,read:state.system.read.includes(x.id)})})
  }
  // 经营托管（2026-09-25）：43 年长局的后期操作疲劳是真痛点——补货/交付/续租/月度重点
  // 每月都要点。托管 = 玩家设定策略，月结自动执行，像把日常交给管理层。
  // 设计铁律：①每条策略独立开关 ②执行失败静默跳过（绝不因托管卡死月结）
  // ③只做"玩家每月必点的机械动作"，不做战略决策（投产/立项/收购不托管）
  // ④执行的每一步写入 notices（托管透明，玩家可审计）。
  var AUTOMATION_DEFAULTS={
    restock:{name:'代理自动补货',desc:'库存低于安全线时按 autoRestockPlan 一键补货',on:false},
    deliver:{name:'订单自动交付',desc:'有可交付订单时批量交付（deliverBatch）',on:false},
    officeRenew:{name:'办公室自动续租',desc:'租约剩 ≤3 个月时自动续租（含欠租结清）',on:false},
    monthlyFocus:{name:'月度重点自动执行',desc:'未手动选择时自动执行上月同款重点',on:false},
    agencyRenew:{name:'代理合同自动续约',desc:'到期合约定价不变自动续约（涨价则挂起等人工）',on:false},
    // 2026-09-26 第二批：甩卖窗口不等人 / 自研维护 / 过时清库
    distressBuy:{name:'甩卖物业自动接盘',desc:'园区甩卖窗口内且现金充足时自动低价接盘（省 25-30%）',on:false},
    maintain:{name:'自研产品自动维护',desc:'上市满 18 个月的自研产品自动安排版本维护（延长生命周期）',on:false},
    scrapObsolete:{name:'过时库存自动清理',desc:'停产清库存期产品自动折价清仓（50%×售价）',on:false}
  };
  function automationConfig(state){
    var s=ensure(state).system;
    if(!s.automation)s.automation={};
    Object.keys(AUTOMATION_DEFAULTS).forEach(function(k){
      if(!s.automation[k])s.automation[k]={on:AUTOMATION_DEFAULTS[k].on};
    });
    return s.automation;
  }
  function setAutomation(state,key,on){
    var cfg=automationConfig(state);
    if(!AUTOMATION_DEFAULTS[key])return {ok:false,message:'未知的托管策略'};
    cfg[key].on=!!on;
    return {ok:true,message:AUTOMATION_DEFAULTS[key].name+(on?'已开启':'已关闭')};
  }
  // 月结托管执行器：在 recordNotices 之前跑（各模块已结算完，状态最新）。
  function runAutomation(state,notices){
    var cfg=automationConfig(state),log=[];
    function note(text){log.push(text);if(notices)notices.push(text)}
    // 1. 代理自动补货
    if(cfg.restock.on&&window.MarketGame&&MarketGame.autoRestockPlan){
      try{
        var plan=MarketGame.autoRestockPlan(state);
        if(plan&&plan.rows&&plan.rows.length){
          var r=MarketGame.autoRestock(state);
          if(r.ok)note('[托管] '+r.message);
        }
      }catch(e){}
    }
    // 2. 订单自动交付
    if(cfg.deliver.on&&window.MarketGame&&MarketGame.deliverBatch){
      try{
        var ids=(state.market.orders||[]).filter(function(o){if(o.status!=='open')return false;var p=MarketGame.item(state,o.productKey);return p&&p.record.inventory>=o.qty}).map(function(o){return o.id});
        if(ids.length===1){var r=MarketGame.deliver(state,ids[0]);if(r&&r.ok)note('[托管] 已交付 1 笔订单')}
        else if(ids.length>1){var d=MarketGame.deliverBatch(state,ids);if(d&&d.ok)note('[托管] 已交付 '+ids.length+' 笔订单')}
      }catch(e){}
    }
    // 3. 办公室自动续租
    if(cfg.officeRenew.on&&window.CompanyGame&&CompanyGame.renewOffice){
      try{
        var o=state.companyFinance&&state.companyFinance.office;
        if(o&&o.monthsLeft<=1&&!o.pending){
          var q=CompanyGame.officeRenewQuote(state);
          // 自有总部免租无租约：q.own 时不续租，也不能谎报"已自动续租"。
          if(q&&!q.own&&state.cash>=q.cost){
            var rr=CompanyGame.renewOffice(state);
            if(rr&&rr.ok)note('[托管] 办公室租约临近到期，已自动续租');
          }
        }
      }catch(e){}
    }
    // 4. 月度重点自动执行（重复上月选择）
    if(cfg.monthlyFocus.on&&window.OperationsGame&&OperationsGame.chooseMonthlyFocus){
      try{
        var period=state.year+'-'+state.month;
        if(state.operations.lastFocusPeriod!==period&&!state.operations._focusBlocked){
          var last=((state.operations.monthlyFocusResult&&state.operations.monthlyFocusResult.id)||(state.operations.monthlyFocus&&state.operations.monthlyFocus.id))||'sales';
          var r2=OperationsGame.chooseMonthlyFocus(state,last);
          if(r2&&r2.ok){note('[托管] 已自动执行月度重点：'+(r2.name||last));delete state.operations._focusAutoNote}
          // P2-5（2026-11-29 修复评审）：默认兜底 'sales' 需要「有销售部员工 + 可售库存 + 现金充足」，
          // 缺一样就被 monthlyFocusPreview 拦截，而旧写法对拒绝完全静默——托管开着却什么都没发生。
          // 按托管不变量④（notices 可审计）留痕；同一原因只提示一次，前置条件变化后再次提示。
          else if(r2){var why=r2.message||'原因未知';if(state.operations._focusAutoNote!==why){state.operations._focusAutoNote=why;note('[托管] 月度重点未自动执行：'+why+'（可在经营台手动选择）')}}
        }
      }catch(e){}
    }
    // 5. 代理合同自动续约（价格不变才续；涨价挂起）
    if(cfg.agencyRenew.on&&window.MarketGame&&MarketGame.resolveAgencyRenewal){
      try{
        (state.market.agencies||[]).filter(function(a){return a.status==='renewal_due'}).forEach(function(a){
          var opts=MarketGame.agencyRenewalOptions(state,a.id);
          if(opts&&opts.options){
            var keep=opts.options.find(function(x){return x.id==='renew'&&(!x.priceChange||x.priceChange<=0)});
            if(keep){
              var r3=MarketGame.resolveAgencyRenewal(state,a.id,'renew');
              if(r3&&r3.ok)note('[托管] 《'+a.name+'》已按原价自动续约');
            }else note('[托管] 《'+a.name+'》续约条款涨价，已挂起等待人工决策');
          }
        });
      }catch(e){}
    }
    // 6. 甩卖物业自动接盘（2026-09-26）：窗口不等人，现金充足才出手。
    if(cfg.distressBuy.on&&window.EstateGame&&EstateGame.distressQuote){
      try{
        var lotIds=(state.estate&&state.estate.lots||[]).filter(function(l){return l.owner==='npc'}).map(function(l){return l.id});
        lotIds.forEach(function(lid){
          var q=EstateGame.distressQuote(state,lid);
          if(q&&q.ok){
            var safety=(state.companyFinance&&state.companyFinance.safetyCash)||0;
            if(q.afterCash>=safety){
              var r4=EstateGame.buyDistressedLot(state,lid);
              if(r4.ok)note('[托管] '+r4.message);
            }
          }
        });
      }catch(e){}
    }
    // 7. 自研产品自动维护（2026-09-26）：上市满 18 月自动续命——版本维护是机械动作。
    if(cfg.maintain.on&&window.OperationsGame&&OperationsGame.maintainProduct){
      try{
        ((state.operations&&state.operations.products)||[]).forEach(function(pr){
          if(pr.status!=='active'||!pr.releasedYear)return;
          var ageMonths=(state.year-pr.releasedYear)*12+state.month;
          if(ageMonths>=18&&(pr.maintenanceCount||0)<3){
            var r5=OperationsGame.maintainProduct(state,pr.id);
            if(r5&&r5.ok)note('[托管] 《'+pr.name+'》自动版本维护：'+(r5.message||'').slice(0,30));
          }
        });
      }catch(e){}
    }
    // 8. 过时库存自动清理（2026-09-26）：停产清库存期折价出清，别让库存躺着。
    if(cfg.scrapObsolete.on&&window.MarketGame&&MarketGame.liquidateAgencyInventory){
      try{
        (state.market.agencies||[]).filter(function(a){return a.status==='obsolete'&&a.inventory>0}).forEach(function(a){
          var r6=MarketGame.liquidateAgencyInventory(state,a.id,a.inventory);
          if(r6&&r6.ok)note('[托管] '+r6.message);
        });
        ((state.operations&&state.operations.products)||[]).filter(function(pr){return pr.status==='obsolete'&&pr.inventory>0}).forEach(function(pr){
          // 自研过时产品：无现成清仓函数——走库存清理检查的快速通道（liquidate 仅代理），
          // 自研暂不托管（清仓涉及 trackCopy 资产核算，属战略决策边界）。
        });
      }catch(e){}
    }
    return log;
  }
  function recordNotices(state,notices){var s=ensure(state).system;if(!Array.isArray(s.notifications))s.notifications=[];if(!Number.isFinite(s.noticeSeq))s.noticeSeq=0;notices.length&&s.notifications.unshift({id:'notice-'+(++s.noticeSeq),type:'月结记录',title:state.year+'年'+state.month+'月经营动态',text:notices.join('\n'),target:'report'});s.notifications=s.notifications.slice(0,200);var retained=new Set(messages(state).map(function(x){return x.id}));s.read=s.read.filter(function(id){return retained.has(id)})}
  function markRead(state,id){ensure(state);if(!state.system.read.includes(id))state.system.read.push(id);return true}
  function markAllRead(state){messages(state).forEach(function(x){markRead(state,x.id)});return true}
  function unread(state){return messages(state).filter(function(x){return !x.read}).length}
  function setSettings(state,density,motion){ensure(state);if(!['comfortable','compact'].includes(density))return {ok:false,message:'界面密度设置无效'};state.system.settings={density:density,motion:!!motion};return {ok:true,message:'游戏设置已保存'}}
  window.SystemGame={automationDefaults:AUTOMATION_DEFAULTS,automationConfig:automationConfig,setAutomation:setAutomation,runAutomation:runAutomation,recordNotices:recordNotices,ensure:ensure,eraCash:eraCash,achievements:achievements,claim:claim,goals:goals,claimGoal:claimGoal,messages:messages,markRead:markRead,markAllRead:markAllRead,unread:unread,setSettings:setSettings};
})();
