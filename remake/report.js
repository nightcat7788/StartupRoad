(function(){
  'use strict';
  var Cash=window.GameCash || (typeof require==='function'?require('./cash.js'):null);
  var licenseDefs={
    software:{name:'软件经营许可',year:1989,cost:30000,annual:5000,icon:'⌨',effect:'软件代理采购成本 -10%',multiplier:.9},
    hardware:{name:'硬件渠道资质',year:1994,cost:50000,annual:5000,icon:'▤',effect:'硬件代理采购成本 -8%',multiplier:.92},
    import:{name:'进出口经营权',year:1996,cost:150000,annual:5000,icon:'◎',effect:'生产物料采购成本 -12%',multiplier:.88},
    telecom:{name:'电信增值业务许可',year:1998,cost:80000,annual:8000,icon:'☁',effect:'网络平台产品需求 +5%',multiplier:.95},
    gamepub:{name:'游戏出版备案',year:2004,cost:60000,annual:6000,icon:'◉',effect:'游戏产品渠道分成 -3%',multiplier:.97},
    payment:{name:'支付业务合作资质',year:2011,cost:120000,annual:10000,icon:'₿',effect:'线上平台产品需求 +3%',multiplier:.95},
    cloud:{name:'云服务经营许可',year:2015,cost:100000,annual:10000,icon:'▤',effect:'云平台产品需求 +5%',multiplier:.95},
    dataprotec:{name:'数据合规认证',year:2020,cost:90000,annual:12000,icon:'▣',effect:'企业客户订单量 +3%',multiplier:.97},
    overseas:{name:'出海合规备案',year:2018,cost:110000,annual:9000,icon:'↗',effect:'海外渠道回款 +8%',multiplier:.92},
    // ── 时间线补位（2026-09-24）：2021-26 牌照真空——AI/算法/数据要素三张 ──
    aireg:{name:'生成式 AI 备案',year:2023,cost:150000,annual:15000,icon:'✦',effect:'AI 类产品需求 +6%',multiplier:.94},
    algorec:{name:'算法推荐备案',year:2022,cost:120000,annual:10000,icon:'◈',effect:'平台类订单 +4%',multiplier:.96},
    dataex:{name:'数据交易会员',year:2024,cost:180000,annual:16000,icon:'⬡',effect:'数据合规订单 +5%',multiplier:.95}
  };
  var annualStrategies={
    steady:{name:'稳健扩张',icon:'↗',desc:'优化经营效率，在现有业务基础上稳步扩大规模。',effect:'未来 12 个月每月获得 ¥3,000 经营节余',risk:'低'},
    technology:{name:'技术突破',icon:'⚙',desc:'集中资源攻关自研产品，推动核心技术和产品品质提升。',effect:'研发进行时每月额外进度 +3、技术 +1',risk:'中'},
    market:{name:'市场深耕',icon:'◎',desc:'强化品牌和客户经营，逐步扩大市场影响与渠道优势。',effect:'每月知名度 +2；首售后每季度市场份额 +1%',risk:'中'}
  };
  function ensure(state){
    Cash.ensure(state);
    if(!state.report)state.report={months:[],annual:[],rankings:[],chronicle:[{date:'1984年1月',type:'公司',text:state.company+'正式创立'}],lastCash:Number(state.cash)||0,lastAnnualYear:null};
    var r=state.report;
    if(!Array.isArray(r.months))r.months=[];
    if(!Array.isArray(r.annual))r.annual=[];
    if(!Array.isArray(r.rankings))r.rankings=[];
    if(!Array.isArray(r.chronicle))r.chronicle=[];
    if(!Array.isArray(r.licenses))r.licenses=[];
    if(!Array.isArray(r.licenseAudits))r.licenseAudits=[];
    if(!Array.isArray(r.annualGoals))r.annualGoals=[];
    // P2-3（2026-11-29 修复评审）：annual/licenseAudits 只增不减——43 年长局实测 annual 43 条 36KB。
    // UI 只消费 [0] 与按年 find（战略补选），12 年窗口足够；存量旧档在此统一收敛。
    // P2-b（2026-11-30）：封顶只应影响「存档体积」，不应影响「累计荣誉数」——评分明细 / 终局 / 成就 / 流派 / 里程碑
    // 都在数 annual 里的奖项，12 年前拿的奖被裁掉后「年度荣誉」计 0 分、终局荣誉数最多 12。
    // 做法：另设不封顶的 r.careerAwards 累计器（generateAnnual 时累加；旧档在此按现存 annual 一次性回填后封顶）。
    if(r.annual.length>12){
      if(!Number.isFinite(r.careerAwards))r.careerAwards=r.annual.reduce(function(n,x){return n+(Number(x&&x.playerAwards)||0)},0);
      r.annual=r.annual.slice(0,12);
    }
    if(!Number.isFinite(r.careerAwards))r.careerAwards=r.annual.reduce(function(n,x){return n+(Number(x&&x.playerAwards)||0)},0);
    if(r.licenseAudits.length>12)r.licenseAudits=r.licenseAudits.slice(0,12);
    if(r.annualGoals.length>12)r.annualGoals=r.annualGoals.slice(0,12);
    if(!Array.isArray(r.strategyHistory))r.strategyHistory=[];
    r.months.forEach(function(m){if(!m||typeof m!=='object')return;var parts=String(m.label||m.date||'').match(/(\d+)年(\d+)月/);if(parts&&!Number.isFinite(m.year))m.year=Number(parts[1]);if(parts&&!Number.isFinite(m.month))m.month=Number(parts[2]);if(!m.label&&Number.isFinite(m.year)&&Number.isFinite(m.month))m.label=m.year+'年'+m.month+'月'});
    r.annual.forEach(function(annual){if(!annual||!Array.isArray(annual.awards))return;annual.awards.forEach(function(award){
      var winner=award&&award.winner,best=award&&award.title==='年度最佳产品'&&award.effect==='声望 +5 · 需求 +20%（6个月）',breakthrough=award&&award.title==='市场突破奖'&&award.effect==='需求 +10%（3个月）';
      if(winner&&winner.source==='own'&&award.title==='最佳口碑奖'){var own=(((state.operations||{}).products)||[]).find(function(p){return p.id===winner.id});if(own&&(!own.relaunchedAt||Number.parseInt(own.relaunchedAt,10)<=annual.year)){own.lifecycleBonusMonths=Math.max(Number(own.lifecycleBonusMonths)||0,12);if(award.effect==='下次维护费 -10%（自研）')award.effect='成熟期 +1 年 · 下次维护费 -10%（自研）'}}
      if(winner&&winner.source==='npc'&&award.title==='最佳口碑奖'){var rival=((state.market&&state.market.npcReleases)||[]).find(function(p){return p.id===winner.id});if(rival){rival.lifecycleBonusYears=1;award.effect='销售期 +1 年 · NPC 品牌知名度 +2'}}
      if(!winner||winner.source!=='agency'||!best&&!breakthrough)return;
      var agency=((state.market&&state.market.agencies)||[]).find(function(p){return p.id===winner.id}),offer=window.MarketGame&&window.MarketGame.offers&&window.MarketGame.offers[winner.id];
      if(!agency||Number(agency.to||(offer||{}).to)!==Number(annual.year))return;
      agency.awardDemandMonths=0;agency.awardDemandBonus=0;
      if(best){award.effect='公司声望 +5（上限 100）· 代理产品次年退市，无需求加成';return}
      var before=state.market.awareness||0;state.market.awareness=Math.min(100,before+3);
      award.effect=(state.market.awareness>before?'公司知名度 +'+(state.market.awareness-before):'公司知名度已达上限')+' · 代理产品次年退市';
    })});
    if(r.strategy&&!annualStrategies[r.strategy.id])r.strategy=null;
    if(!Number.isFinite(r.lastCash))r.lastCash=Number(state.cash)||0;
    return state;
  }
  function hasLicense(state,id){return ((state.report&&state.report.licenses)||[]).some(function(x){return x.id===id})}
  function buyLicense(state,id){
    var def=licenseDefs[id],r=ensure(state).report;
    if(!def)return {ok:false,message:'经营牌照不存在'};
    if(hasLicense(state,id))return {ok:false,message:'该经营牌照已经持有'};
    if(state.year<def.year)return {ok:false,message:def.year+' 年后开放办理'};
    // 2026-09-29 审查修复：UI 显示「已持牌照 X / 3」但此处没有上限校验，钱够可买满 12 张。补齐硬约束。
    if(r.licenses.length>=4)return {ok:false,message:'牌照持有上限 4 张，办理新牌照前请先评估现有资质组合'};
    if(state.cash<def.cost)return {ok:false,message:'现金不足，无法办理经营牌照'};
    Cash.change(state, -((def.cost)), "经营牌照");r.licenses.push({id:id,bought:state.year+'年'+state.month+'月'});r.chronicle.unshift({date:state.year+'年'+state.month+'月',type:'牌照',text:'取得'+def.name});
    return {ok:true,message:def.name+'办理完成，长期经营加成已生效'};
  }
  function licenseMultiplier(state,kind){
    if(kind==='material')return hasLicense(state,'import')?licenseDefs.import.multiplier:1;
    if(kind==='software')return hasLicense(state,'software')?licenseDefs.software.multiplier:1;
    return hasLicense(state,'hardware')?licenseDefs.hardware.multiplier:1;
  }
  // P2 牌照效果接线（2026-09-24）：6 种新牌照的需求侧增益，纯读、按产品特征叠加。
  // telecom→web 平台 +5%；cloud→云平台 +5%；payment→线上平台(web/mobile) +3%；
  // dataprotec→企业客户 +3%。返回乘数（1.0—1.08），productDemand 统一消费。
  function licenseDemandBonus(state,product){
    if(!product||!window.ReportGame)return 1;
    var bonus=0;
    if(product.platform==='web')bonus+=hasLicense(state,'telecom')?.05:0;
    if(product.platform==='cloud')bonus+=hasLicense(state,'cloud')?.05:0;
    if(product.platform==='web'||product.platform==='mobile')bonus+=hasLicense(state,'payment')?.03:0;
    if(product.audience==='business')bonus+=hasLicense(state,'dataprotec')?.03:0;
    // 时间线补位（2026-09-24）：AI 备案→AI 应用类、算法备案→平台类、数据会员→企业数据类
    if(product.platform==='cloud'||String(product.name||'').indexOf('AI')>=0)bonus+=hasLicense(state,'aireg')?.06:0;
    if(product.platform==='web'||product.platform==='mobile')bonus+=hasLicense(state,'algorec')?.04:0;
    if(product.audience==='business')bonus+=hasLicense(state,'dataex')?.05:0;
    return Math.min(1.25,1+bonus);
  }
  function settleLicenses(state){
    var r=ensure(state).report,count=r.licenses.length;
    if(state.month!==1||!count||r.lastLicenseAuditYear===state.year)return [];
    // 2026-09-29 审查修复：实收改按各牌照定义的 annual（与牌照卡片显示一致），
    // 原先统一 count*5000 造成「卡片显示 ¥15000 实收 ¥5000」的数字谎言。
    var fee=r.licenses.reduce(function(n,x){var def=licenseDefs&&licenseDefs[x.id];return n+(def&&Number.isFinite(def.annual)?def.annual:5000)},0),paid=state.cash>=fee,cashBefore=state.cash,repBefore=state.rep||0;r.lastLicenseAuditYear=state.year;
    if(paid)Cash.change(state, -((fee)), "牌照年检");else state.rep=Math.max(0,(state.rep||0)-3);
    r.licenseAudits.unshift({year:state.year,count:count,fee:fee,paid:paid,licenseIds:r.licenses.map(function(x){return x.id}),cashBefore:cashBefore,cashAfter:state.cash,repBefore:repBefore,repAfter:state.rep||0,presented:false});
    if(r.licenseAudits.length>12)r.licenseAudits=r.licenseAudits.slice(0,12);
    r.chronicle.unshift({date:state.year+'年1月',type:'牌照',text:'经营牌照年检'+(paid?'完成，缴费 '+fee.toLocaleString()+' 元':'未缴费，公司声望 -3')});
    return [paid?'经营牌照年度年检完成，缴费 '+fee.toLocaleString()+' 元':'经营牌照年检资金不足，公司声望 -3'];
  }
  // 负债合计（纯读）：企业排名 / 终局净资产 / 净资产目标共用的唯一口径。
  function liabilities(state){
    var finance=state.companyFinance||{},talent=state.talent||{},estate=state.estate||{};
    var leaseArrears=(estate.leases||[]).reduce(function(n,x){return n+(Number(x&&x.arrears)||0)},0);
    return (Number(finance.propertyArrears)||0)+(finance.loan?(Number(finance.loan.remaining)||0)+(Number(finance.loan.interestArrears)||0):0)
      +(Number(finance.office&&finance.office.arrears)||0)+(Number(estate.regionArrears)||0)+leaseArrears
      +((Number(talent.ceo&&talent.ceo.arrears)||0)+((talent.employees)||[]).reduce(function(n,e){return n+(Number(e&&e.arrears)||0)},0));
  }
  function companyRanking(state){
    var m=state.market||{},finance=state.companyFinance||{},assets=window.CompanyGame&&window.CompanyGame.assets?window.CompanyGame.assets(state):{total:0},
      // 负债口径（2026-11-30 修复审查 P2）：原扣除式漏了三笔欠费——办公欠租 office.arrears、区域欠费 regionArrears、租赁欠费 leases[].arrears，
      // 三笔都是真实负债（月结会补扣、欠费月声望下降），漏扣会让企业净资产与排行榜被高估。
      // 终局 totalAssets 直接复用本函数，修这一处即三处一致。
      debt=liabilities(state),
      player={id:'player',name:state.company,identity:'玩家',asset:Math.max(0,Math.round((Number(state.cash)||0)+(assets.total||0)-debt)),share:Math.round(Number(m.share)||0),awareness:Math.round(Number(m.awareness)||0),relation:Math.round(Number(m.relations)||0)};
    var rows=[player].concat((m.competitors||[]).map(function(c){return {id:c.id,name:c.name,identity:c.identity||'NPC 企业',asset:Math.max(0,Math.round(Number(c.asset)||0)),share:Math.round(Number(c.share)||0),awareness:Math.round(Number(c.awareness)||0),relation:Math.round(Number(c.relation)||0)}}));
    return rows.sort(function(a,b){return b.asset-a.asset||b.share-a.share||b.awareness-a.awareness}).map(function(x,i){x.rank=i+1;return x});
  }
  function recordRanking(state,period){var r=ensure(state).report,rows=companyRanking(state),player=rows.find(function(x){return x.identity==='玩家'}),leader=rows[0],snapshot={year:period.year,month:period.month,label:period.year+'年'+period.month+'月',rank:player.rank,total:rows.length,asset:player.asset,leader:leader.name,leaderAsset:leader.asset};r.rankings.unshift(snapshot);r.rankings=r.rankings.slice(0,24);return snapshot}
  // ── 情感①（2026-09-24）：公司周年里程碑 ──────────────────
  // 43 年长局的仪式感锚点：满 10/20/30/40 周年时写入编年史 + 声望/士气加成。
  // 创立年 = 1984（开局固定），state.months 与年份推进同步。
  function settleAnniversary(state){
    var r=ensure(state).report,years=state.months>=12?Math.floor(state.months/12):0;
    var milestones=[10,20,30,40];
    if(milestones.indexOf(years)<0)return [];
    if(r.anniversaryDone&&r.anniversaryDone.indexOf(years)>=0)return [];
    r.anniversaryDone=(r.anniversaryDone||[]).concat(years);
    var rep=Math.min(3,1+Math.floor(years/20)),morale=Math.min(6,2+Math.floor(years/15));
    state.rep=Math.min(100,(state.rep||0)+rep);
    if(state.talent&&Array.isArray(state.talent.employees))state.talent.employees.forEach(function(e){e.morale=Math.min(100,(Number(e.morale)||0)+morale)});
    var text=years+' 周年：从中关村一间门面走到今天，'+(state.staff||0)+' 名同事共同庆祝；声望 +'+rep+'、全员士气 +'+morale;
    r.chronicle.unshift({date:state.year+'年'+state.month+'月',type:'公司',text:text});
    return ['公司成立 '+years+' 周年！'+text];
  }
  function recordMonth(state,period,ledger){
    settleAnniversary(state); // 周年判定（通知由 app.js 消费返回值）——注意这里只做副作用
    settleAnnualStrategy(state);
    // A-3（2026-11-29 修复评审）：年度目标结算移回 Cash.close 之前——奖励必须落在目标年 12 月的
    // 账本行与流水里。旧位置在 close 之后，奖励进 cashbook.pending 被记到次年 1 月的行（日期还写着 12 月），
    // 目标年 12 月的月结行与年报营收同口径少算奖励。
    // 判定口径同步并入 12 月在途流水（见 settleAnnualGoal），不回退旧 P0-1「漏算 12 月」。
    settleAnnualGoal(state);
    var r=ensure(state).report,month=Object.assign({year:period.year,month:period.month,label:period.year+'年'+period.month+'月',accounting:'actual-cash'},Cash.close(state));
    r.months.unshift(month);r.months=r.months.slice(0,60);
    r.lastCash=month.closing;recordRanking(state,period);trimLongRunHistory(state);
    if(period.month===12)generateAnnual(state,period.year);
    return month;
  }
  // 长局存档膨胀（评审 P2-1，2026-09-22）：516 个月里每月 unshift 的日志数组如果没有上限，
  // 实测约 2.3KB/月 → 单槽存档 ≈1.3MB，三槽贴 localStorage 5MB 上限，沙盒续玩必然撞 QuotaExceededError。
  // 这里在"月结记账"这个唯一出口统一收敛一次（既有惯例：months 60 / rankings 24 / notifications 200）。
  // 只收敛纯展示型日志；订单、工单、应收、在投广告等有功能语义的数组一律不动。
  var HISTORY_LIMITS={estate:{history:60,transactions:60,maintenanceHistory:40,tenantHistory:40,leaseHistory:40,regionHistory:40},
    market:{history:60,agencyHistory:40,npcReleaseHistory:60,competitorLifecycleHistory:120,competitionActionHistory:40,contactHistory:40,commissionHistory:40},
    operations:{history:60,productionHistory:60,supplierPolicyHistory:24,inventoryAuditHistory:24,odmHistory:40}};
  var CHRONICLE_LIMIT=120;
  function trimLongRunHistory(state){
    if(!state)return;
    if(state.report&&Array.isArray(state.report.chronicle)&&state.report.chronicle.length>CHRONICLE_LIMIT)state.report.chronicle=state.report.chronicle.slice(0,CHRONICLE_LIMIT);
    if(state.talent&&state.talent.ceo&&Array.isArray(state.talent.ceo.history)&&state.talent.ceo.history.length>60)state.talent.ceo.history=state.talent.ceo.history.slice(0,60);
    Object.keys(HISTORY_LIMITS).forEach(function(root){
      var bag=state[root],limits=HISTORY_LIMITS[root];if(!bag)return;
      Object.keys(limits).forEach(function(key){
        if(!Array.isArray(bag[key])||bag[key].length<=limits[key])return;
        // 竞争者退出/收购/里程碑是防复活与防重复发放哨兵，只裁纯展示日志。
        if(root==='market'&&key==='competitorLifecycleHistory'){var displaySeen=0;bag[key]=bag[key].filter(function(x){if(x&&(x.kind==='exit'||x.kind==='acquisition'||x.kind==='milestone'))return true;displaySeen++;return displaySeen<=limits[key]});return}
        bag[key]=bag[key].slice(0,limits[key])
      });
    });
    var market=state.market;
    if(market){
      // 真正的膨胀源：每条 NPC 发布记录自带 salesHistory 并按月增长，99 个月就已 122KB（约占存档 39%）。
      // 保留全部"已公布未发布"档期 + 最近 24 条已发布记录，每条的销售史留 12 个月，顺序不变。
      if(Array.isArray(market.npcReleases)){
        // P0 修复（2026-11-19）：released(仍在经营)/announced(已公布档期)是功能数据，绝不裁剪——
        // market.js 每月靠 released 记录算 NPC 生产/销售/库存，代理与评奖也引用；误删会让 NPC 突然无产品、玩家代理误判 phaseout。
        // 只裁不再经营的 retired/acquired 历史（保留最近 24 条作展示），销售史仍各留 12 月控体积。
        var retiredTotal=market.npcReleases.filter(function(x){return x.status==='retired'||x.status==='acquired'}).length,retiredSeen=0;
        market.npcReleases=market.npcReleases.filter(function(x){
          if(x.status==='released'||x.status==='announced')return true;
          retiredSeen++;return retiredSeen>retiredTotal-24;
        });
        market.npcReleases.forEach(function(x){if(Array.isArray(x.salesHistory)&&x.salesHistory.length>12)x.salesHistory=x.salesHistory.slice(0,12)});
      }
      if(Array.isArray(market.competitors))market.competitors.forEach(function(c){
        if(Array.isArray(c.profitHistory)&&c.profitHistory.length>60)c.profitHistory=c.profitHistory.slice(0,60);
        if(Array.isArray(c.decisionHistory)&&c.decisionHistory.length>24)c.decisionHistory=c.decisionHistory.slice(0,24);
        if(Array.isArray(c.channelHistory)&&c.channelHistory.length>24)c.channelHistory=c.channelHistory.slice(0,24);
        if(c.dealerYearly&&typeof c.dealerYearly==='object'){
          var cut=(Number(state.year)||1984)-2;
          Object.keys(c.dealerYearly).forEach(function(y){if(Number(y)<cut)delete c.dealerYearly[y]});
        }
      });
      if(Array.isArray(market.deliveries)&&market.deliveries.length>60)market.deliveries=market.deliveries.slice(0,60);
      if(Array.isArray(market.orders)){
        var doneOrders=0;
        market.orders=market.orders.filter(function(o){
          if(!o||o.status==='open'||o.status==='overdue')return true;
          doneOrders++;return doneOrders<=40;
        });
      }
      if(Array.isArray(market.aiDecisionHistory)&&market.aiDecisionHistory.length>60)market.aiDecisionHistory=market.aiDecisionHistory.slice(0,60);
    }
    var operations=state.operations;
    if(operations&&Array.isArray(operations.supplierPerformanceHistory)&&operations.supplierPerformanceHistory.length>24)operations.supplierPerformanceHistory=operations.supplierPerformanceHistory.slice(0,24);
  }
  function annualSales(product,year){return (product.salesHistory||[]).filter(function(x){return String(x.date).startsWith(year+'年')}).reduce(function(total,x){total.sold+=x.qty||0;total.revenue+=x.revenue||0;if(x.qty>0)total.months++;return total},{sold:0,revenue:0,months:0})}
  function candidates(state,year){
    var market=state.market||{},eligible=function(p){var sales=annualSales(p,year);return sales.sold>0&&(sales.months>=3||sales.sold>=500)},player=(((state.operations||{}).products)||[]).filter(function(p){return p.status!=='retired'&&eligible(p)}).map(function(p){return Object.assign({id:p.id,name:p.name,owner:state.company,identity:'玩家',source:'own',quality:p.score||0,defects:p.defects||0},annualSales(p,year))}),agency=(market.agencies||[]).filter(function(p){return (p.status==='active'||p.status==='phaseout')&&eligible(p)}).map(function(p){return Object.assign({id:p.id,name:p.name,owner:state.company,identity:'玩家',source:'agency',quality:p.stability||70,defects:0},annualSales(p,year))}),npc=(market.npcReleases||[]).filter(function(p){return p.status==='released'&&eligible(p)}).map(function(p){return Object.assign({id:p.id,name:p.productName,owner:p.npc,identity:'NPC',source:'npc',quality:p.quality||0,defects:0},annualSales(p,year))});
    return player.concat(agency,npc);
  }
  function pick(list,used,score){var available=list.filter(function(x){return !used[x.id]}),winner=available.sort(function(a,b){return score(b)-score(a)})[0];if(!winner)return {id:null,name:'暂无参评产品',owner:'—',identity:'空缺',quality:0,sold:0,revenue:0};used[winner.id]=true;return winner}
  function productAwards(state,year){var list=candidates(state,year),used={},best=pick(list,used,function(p){return p.quality*.7+Math.min(20,p.sold/40)+Math.min(10,p.revenue/120000)}),tech=pick(list.filter(function(p){return p.source!=='agency'}),used,function(p){return p.quality+Math.min(8,p.revenue/200000)}),market=pick(list,used,function(p){return p.sold/10+p.quality*.25}),reputation=pick(list.filter(function(p){return p.source!=='agency'}),used,function(p){return p.quality-(p.defects||0)*4+Math.min(10,p.months*2)});return [{title:'年度最佳产品',winner:best,effect:'声望 +5 · 需求 +20%（6个月）'},{title:'技术创新奖',winner:tech,effect:'声望 +2 · 下一代研发技术 +3'},{title:'市场突破奖',winner:market,effect:'需求 +10%（3个月）'},{title:'最佳口碑奖',winner:reputation,effect:'成熟期 +1 年 · 下次维护费 -10%（自研）'}]}
  function distributorRanking(state,year){
    var m=state.market||{},products=(((state.operations||{}).products)||[]),channel=(m.channelHistory||[]).filter(function(x){return x.year===year&&x.qty>0}),previous=(m.channelHistory||[]).filter(function(x){return x.year===year-1&&x.qty>0}),failures=(m.dealerFailures||[]).filter(function(x){return x.year===year});
    // ponytail: old channel rows lack productId; count each dealer as one product line until historic contracts are recoverable.
    var productKeys=function(rows){return new Set(rows.map(function(x){return x.productId||'dealer:'+(x.dealerId||'legacy') }))},placed=productKeys(channel),priorPlaced=productKeys(previous),categories=new Set(channel.map(function(x){var product=products.find(function(p){return p.id===x.productId});return product?product.category||product.type||'未分类':'未分类'}));
    var player={name:state.company,identity:'玩家',sold:channel.reduce(function(n,x){return n+x.qty},0),revenue:channel.reduce(function(n,x){return n+(x.revenue||0)},0),deliveries:channel.length,coverage:placed.size,categories:categories.size,months:new Set(channel.map(function(x){return x.month})).size,missed:failures.length,breach:failures.some(function(x){return x.terminated}),relation:m.relations||0,previousSold:previous.reduce(function(n,x){return n+x.qty},0),previousCoverage:priorPlaced.size};
    var rows=[player].concat((m.competitors||[]).map(function(c){
      var current=(c.channelHistory||[]).filter(function(x){return x.year===year}),previous=(c.channelHistory||[]).filter(function(x){return x.year===year-1&&x.qty>0}),fulfilled=current.filter(function(x){return x.qty>0&&x.fulfilled}),placed=new Set(fulfilled.map(function(x){return x.productId}).filter(Boolean)),priorPlaced=new Set(previous.map(function(x){return x.productId}).filter(Boolean)),releases=(m.npcReleases||[]).filter(function(p){return p.npcId===c.id&&annualSales(p,year).sold>0}),priorReleases=(m.npcReleases||[]).filter(function(p){return p.npcId===c.id&&annualSales(p,year-1).sold>0}),channelProducts=placed.size?(m.npcReleases||[]).filter(function(p){return placed.has(p.id)}):releases;
      return {name:c.name,identity:c.identity||'NPC',sold:fulfilled.reduce(function(n,x){return n+x.qty},0),revenue:fulfilled.reduce(function(n,x){return n+(x.revenue||0)},0),deliveries:fulfilled.length,coverage:channelProducts.length||+(fulfilled.length>0),categories:new Set(channelProducts.map(function(p){return p.category||c.field||'未分类'})).size||+(fulfilled.length>0),months:new Set(fulfilled.map(function(x){return x.date||year+'年'+x.month+'月'})).size,missed:current.length-fulfilled.length,breach:current.some(function(x){return x.terminated}),relation:c.relation||0,previousSold:previous.reduce(function(n,x){return n+x.qty},0),previousCoverage:priorPlaced.size||priorReleases.length||+(previous.length>0)};
    }));
    var cap=function(n){return Math.max(0,Math.min(1,n))},round=function(n){return Math.round(n*10)/10};
    rows.forEach(function(x){
      x.stability=Math.round(100*x.months/Math.max(1,x.months+x.missed));
      var fulfillment=round(35*x.stability/100),trade=round(25*(.65*cap(x.sold/1200)+.35*cap(x.revenue/1200000))),coverage=round(15*(.6*cap(x.coverage/4)+.4*cap(x.categories/3))),growth=x.previousSold?round(15*(.7*cap(((x.sold-x.previousSold)/x.previousSold+.5)/1.5)+.3*cap(((x.coverage-x.previousCoverage)/Math.max(1,x.previousCoverage)+.5)/1.5))):7.5,cooperation=round(Math.max(0,Math.min(10,(x.relation+20)/15+Math.min(2,x.deliveries/6)-x.missed*.5)));
      x.breakdown={fulfillment:fulfillment,trade:trade,coverage:coverage,growth:growth,cooperation:cooperation};x.score=round(fulfillment+trade+coverage+growth+cooperation);
    });
    rows=rows.filter(function(x){return x.sold>0&&(x.sold>=1000||x.months>=6)&&!x.breach});
    return rows.length?rows.sort(function(a,b){return b.score-a.score||b.stability-a.stability||b.breakdown.cooperation-a.breakdown.cooperation||b.breakdown.trade-a.breakdown.trade}):[{name:'本年度暂无参评经销商',identity:'空缺',sold:0,deliveries:0,coverage:0,stability:0,score:0}];
  }
  function generateAnnual(state,year){
    var r=ensure(state).report,existing=r.annual.find(function(x){return x.year===year});if(existing){r.lastAnnualYear=year;return existing}
    var awards=productAwards(state,year),dealers=distributorRanking(state,year),playerAwards=awards.filter(function(a){return a.winner.identity==='玩家'}).length+(dealers[0].identity==='玩家'?1:0),months=r.months.filter(function(m){return m.year===year}),repGain=0;
    // P1-A2（2026-11-30）：年报「年度营业收入」改用经营口径——旧值把贷款/融资/卖楼算进营收，借钱即"营收暴涨"。
    // grossIncome 保留全部流入；net 仍是现金净额（与账必平一致）。
    var _opInc=months.reduce(function(n,m){return n+Cash.rowOperating(m).income},0);
    var result={year:year,awards:awards,distributors:dealers,playerAwards:playerAwards,revenue:_opInc,grossIncome:months.reduce(function(n,m){return n+m.income},0),net:months.reduce(function(n,m){return n+m.net},0),presented:false};
    awards.forEach(function(award){
      var winner=award.winner;if(!winner.id)return;
      var source=winner.source,record=source==='npc'?(state.market.npcReleases||[]).find(function(p){return p.id===winner.id}):source==='agency'?(state.market.agencies||[]).find(function(p){return p.id===winner.id}):(((state.operations||{}).products)||[]).find(function(p){return p.id===winner.id});
      if(!record)return;var phaseoutAgency=source==='agency'&&record.status==='phaseout';(record.awards||(record.awards=[])).unshift({year:year,title:award.title});
      if(source==='npc'&&award.title==='年度最佳产品')award.effect='竞品需求 +20%（6个月）';
      if(source==='npc'&&award.title==='技术创新奖')award.effect='NPC 研发能力 +3';
      if(source==='npc'&&award.title==='最佳口碑奖')award.effect='NPC 品牌知名度 +2';
      r.chronicle.unshift({date:year+'年12月',type:'奖项',text:winner.owner+'《'+winner.name+'》获得'+award.title});
      if(source==='own')(record.lifecycleHistory||(record.lifecycleHistory=[])).unshift({date:year+'年12月',text:'荣获'+award.title});
      if(award.title==='年度最佳产品'){if(phaseoutAgency)award.effect='公司声望 +5（上限 100）· 代理产品次年退市，无需求加成';else{record.awardDemandBonus=.2;record.awardDemandMonths=6;record.fans=(record.fans||0)+200}if(winner.identity==='玩家')repGain+=5}
      else if(award.title==='技术创新奖'){if(source==='own')record.techAwardBoost=(record.techAwardBoost||0)+3;else if(source==='npc'){var npc=(state.market.competitors||[]).find(function(c){return c.id===record.npcId});if(npc)npc.techLicense=(npc.techLicense||0)+3}if(winner.identity==='玩家')repGain+=2}
      else if(award.title==='市场突破奖'){if(phaseoutAgency){var before=state.market.awareness||0;state.market.awareness=Math.min(100,before+3);award.effect=(state.market.awareness>before?'公司知名度 +'+(state.market.awareness-before):'公司知名度已达上限')+' · 代理产品次年退市'}else{record.awardDemandBonus=.1;record.awardDemandMonths=3}}
      else if(award.title==='最佳口碑奖'){if(source==='own'){record.maintenanceAwardDiscount=true;record.lifecycleBonusMonths=12}else if(source==='npc'){var owner=(state.market.competitors||[]).find(function(c){return c.id===record.npcId});if(owner)owner.awareness=Math.min(100,(owner.awareness||0)+2);record.lifecycleBonusYears=1;award.effect='销售期 +1 年 · NPC 品牌知名度 +2'}}
    });
    if(dealers[0].identity==='玩家'){repGain+=4;state.market.dealerAwardMonths=12}else if(dealers[0].identity!=='空缺'){var dealer=(state.market.competitors||[]).find(function(c){return c.name===dealers[0].name});if(dealer){dealer.awareness=Math.min(100,(dealer.awareness||0)+4);dealer.relation=Math.min(100,(dealer.relation||0)+4)}}
    result.repGain=Math.max(0,Math.min(100,(state.rep||0)+repGain)-(state.rep||0));if(!Number.isFinite(r.careerAwards))r.careerAwards=r.annual.reduce(function(n,x){return n+(Number(x&&x.playerAwards)||0)},0);r.careerAwards+=playerAwards;r.annual.unshift(result);r.annual=r.annual.slice(0,12);r.lastAnnualYear=year;r.chronicle.unshift({date:year+'年12月',type:'年度',text:'年度评选揭晓，'+state.company+'获得 '+playerAwards+' 项荣誉'});// 年代短评（2026-09-25 设计完善）：年报不只是数字——给一句业界背景让玩家知道今年的大势
var industryBrief=[
 {from:1984,to:1990,line:'电脑走入机关单位与家庭，中关村电子一条街形成原始创新集群'},
 {from:1991,to:1996,line:'中文处理与世界接轨，国产 PC 走入普及元年'},
 {from:1997,to:2002,line:'互联网在中国落地，软件正版化与连锁卖场双轮驱动硬件升级'},
 {from:2003,to:2009,line:'宽带铺开、网游与电商成为新增长极，价格战让单台毛利持续下行'},
 {from:2010,to:2015,line:'智能手机普及，App 与云服务开启新一轮赢家通吃'},
 {from:2016,to:2020,line:'消费升级与新零售重塑渠道，直播带货把流量重新切回个人'},
 {from:2021,to:2026,line:'大模型与端云协同成新基础设施，传统软件行业被重新定价'}
],era=industryBrief.filter(function(x){return year>=x.from&&year<=x.to})[0]||industryBrief[industryBrief.length-1];
result.industryLine=era.line;
if(result.repGain)state.rep+=result.repGain;
    return result;
  }
  function annualStrategyPreview(state,id,year){
    var r=ensure(state).report,plan=annualStrategies[id],annual=r.annual.find(function(x){return x.year===Number(year)});
    if(!plan)return {ok:false,message:'年度战略不存在'};
    if(!annual)return {ok:false,message:'该年度尚未生成经营总结'};
    if(annual.strategyId)return {ok:false,message:'该年度已经制定下一阶段战略'};
    if(r.strategy&&r.strategy.monthsLeft>0)return {ok:false,message:'上一项年度战略仍在执行'};
    return {ok:true,plan:plan,annual:annual,months:12,start:state.year+'年'+state.month+'月'};
  }
  function chooseAnnualStrategy(state,id,year){
    var preview=annualStrategyPreview(state,id,year);if(!preview.ok)return preview;
    var r=state.report,plan=preview.plan;preview.annual.strategyId=id;preview.annual.strategyName=plan.name;
    r.strategy={id:id,name:plan.name,sourceYear:preview.annual.year,started:preview.start,monthsLeft:preview.months,monthsElapsed:0};
    r.strategyHistory.unshift({date:preview.start,year:preview.annual.year,id:id,name:plan.name,status:'执行中'});
    r.chronicle.unshift({date:preview.start,type:'年度战略',text:'制定 '+plan.name+'，执行周期 12 个月'});
    return {ok:true,message:plan.name+'已确定，将在未来 12 个月持续生效',strategy:r.strategy};
  }
  function settleAnnualStrategy(state){
    var r=ensure(state).report,active=r.strategy;if(!active||active.monthsLeft<=0)return [];
    active.monthsElapsed=(active.monthsElapsed||0)+1;var effect='';
    if(active.id==='steady'){Cash.change(state, 3000, "经营节余");effect='经营节余 +3,000 元'}
    else if(active.id==='technology'){var project=state.operations&&state.operations.project;if(project&&project.status==='developing'&&project.lastTeamEffect&&project.lastTeamEffect.date===state.year+'年'+state.month+'月'){project.progress=Math.min(99,project.progress+3);project.tech=Math.min(100,(project.tech||0)+1);effect='研发进度 +3、技术 +1'}else effect='本月没有实际研发投入，技术资源保持待命'}
    else if(active.id==='market'){if(state.market){state.market.awareness=Math.min(100,(state.market.awareness||0)+2);if(active.monthsElapsed%3===0&&state.market.totalRevenue>0)state.market.share=Math.min(60,(state.market.share||0)+1)}if(window.MarketGame)MarketGame.normalizeShares(state.market);effect='品牌知名度 +2'+(active.monthsElapsed%3===0&&state.market&&state.market.totalRevenue>0?'、市场份额 +1%':'')}
    active.lastEffect=effect;active.lastApplied=state.year+'年'+state.month+'月';active.monthsLeft--;
    if(!active.monthsLeft){var record=r.strategyHistory.find(function(x){return x.year===active.sourceYear&&x.id===active.id&&x.status==='执行中'});if(record)record.status='已完成';r.lastStrategy=Object.assign({},active,{completed:state.year+'年'+state.month+'月'});r.strategy=null;effect+='；年度战略周期完成'}
    return [active.name+'：'+effect];
  }
  // 累计年度荣誉数（纯读）：不受 annual 12 条封顶影响。评分明细 / 终局 / 成就 / 流派 / 里程碑统一读这里。
  function careerAwards(state){var r=(state&&state.report)||{};return Number.isFinite(r.careerAwards)?r.careerAwards:(r.annual||[]).reduce(function(n,x){return n+(Number(x&&x.playerAwards)||0)},0)}
  function latest(state){return ensure(state).report.months[0]||null}
  // ── P2 报表互动化（2026-09-24）──
  // ① 年度自设目标：玩家设定次年营收/净利/份额目标，年末结算达成度给奖励（声望 + 现金加成挂 eraCash）。
  // ② 毛利预警：连续 3 个月毛利环比下滑 >15% 时推送主动提示（纯读，写 messages 由 UI 层消费）。
  function setAnnualGoal(state,kind,value){
    var r=ensure(state).report;
    if(['revenue','net','share'].indexOf(kind)<0)return {ok:false,message:'目标类型仅支持 revenue / net / share'};
    // A-1（2026-11-29 修复评审）：未结算目标禁止覆盖——旧写法直接 r.annualGoal={...} 覆盖，
    // 被顶掉的目标连同其结算一起消失（不扣声望、不发奖），构成免罚漏洞。
    if(r.annualGoal&&!r.annualGoal.settled)return {ok:false,message:r.annualGoal.year+' 年度目标尚未结算，不能重设；当年 12 月结算后可再设下一年目标'};
    var v=Number(value);
    if(!Number.isFinite(v)||v<=0)return {ok:false,message:'目标值必须大于 0（空白或零目标不是有效经营目标）'};
    if(r.annualGoal&&r.annualGoal.settled){r.annualGoals.unshift(Object.assign({},r.annualGoal));r.annualGoal=null}
    r.annualGoal={year:state.year+1,kind:kind,value:kind==='share'?Math.min(60,v):Math.round(v),setAt:state.year+'年'+state.month+'月'};
    return {ok:true,message:(state.year+1)+' 年度目标已设定：'+({revenue:'营业收入',net:'净利润',share:'市场份额'}[kind])+' '+(kind==='share'?v+'%':'¥'+Math.round(v).toLocaleString())};
  }
  // 年度目标的实际值（经营口径）：revenue=经营流入，net=经营净额，share=当期份额。
  // 2026-11-30 修复审查 P1-A2：旧实现用 months[].income / .net——那是「全部现金流入」，
  // 贷款 / 融资 / 卖楼 / 押金退回全算在内，零经营收入只靠借款就能把目标刷到 90%。
  function annualGoalActual(state,goal,months){
    if(goal.kind==='share')return (state.market&&state.market.share)||0;
    var pick=goal.kind==='net'?'net':'income';
    return months.reduce(function(n,m){return n+Cash.rowOperating(m)[pick]},0);
  }
  function annualGoalStatus(state,opts){
    var r=ensure(state).report,goal=r.annualGoal;
    if(!goal)return null;
    if(goal.settled&&Number.isFinite(goal.actual))return {goal:goal,progress:Math.round(goal.actual/Math.max(1,goal.value)*100),actual:goal.actual,met:!!goal.met,pending:false};
    var year=goal.year,months=r.months.filter(function(m){return m.year===year});
    // settling=true：结算语境（settleAnnualGoal 在 Cash.close 之前调用，此时 12 月行尚未入账，不能因此判成进行中）
    // 默认（展示语境）：目标年尚未开始，或 12 月月结还没做——提前终判会与随后的结算结果相反
    var settling=!!(opts&&opts.settling);
    var inProgress=state.year<year||(state.year===year&&!settling&&(state.month!==12||!months.some(function(m){return m.month===12})));
    if(inProgress||(!months.length&&!settling)){
      var soFar=annualGoalActual(state,goal,months);
      return {goal:goal,progress:Math.round(soFar/Math.max(1,goal.value)*100),actual:soFar,met:false,pending:true};
    }
    var actual=annualGoalActual(state,goal,months);
    return {goal:goal,progress:Math.round(actual/Math.max(1,goal.value)*100),actual:actual,met:actual>=goal.value,pending:false};
  }
  function settleAnnualGoal(state){
    var r=ensure(state).report,goal=r.annualGoal;
    // 月份守卫：只在目标年 12 月结算——只看年份会在 3 月就按部分收入误判"未达成"并锁死 settled。
    if(!goal||state.year<goal.year||state.month!==12)return [];
    // 结算语境：此时 Cash.close 尚未执行、12 月行还没入账，必须走终判而非「进行中」
    var status=annualGoalStatus(state,{settling:true});
    if(status.pending||goal.settled)return [];
    // A-3（2026-11-29）：结算已移到 Cash.close 之前，此时 r.months 还没有 12 月行——
    // 把 12 月在途流水并入判定，否则回到旧 P0-1「漏算 12 月」。
    // P1-A2（2026-11-30）：在途也按经营口径——revenue 只计非经营的负数不算、非经营流入不计；net 取经营净额。
    if(goal.kind!=='share'&&state.cashbook&&Array.isArray(state.cashbook.pending)){
      var inflight=state.cashbook.pending.reduce(function(n,t){
        if(Cash.NON_OPERATING_INFLOW[t.category])return n;
        return n+(goal.kind==='net'?t.amount:Math.max(0,t.amount));
      },0);
      status.actual=Math.round(status.actual+inflight);
      status.progress=Math.round(status.actual/Math.max(1,goal.value)*100);
      status.met=status.actual>=goal.value;
    }
    goal.settled=true;goal.actual=status.actual;goal.met=status.met;
    goal.verdictAt=state.year+'年12月';
    // A-1：结算后归档并清空当前项——面板不再永久停在旧判决，次年可再设新目标。
    r.annualGoals.unshift(Object.assign({},goal));
    r.annualGoal=null;
    if(status.met){
      var reward=Math.max(3000,Math.min(15000,Math.round(5000*(1+(status.progress-100)/200))));
      Cash.change(state, reward, "年度目标达成奖励");
      state.rep=Math.min(100,(state.rep||0)+3);
      r.chronicle.unshift({date:state.year+'年12月',type:'公司',text:'年度目标达成：'+({revenue:'营业收入',net:'净利润',share:'市场份额'}[goal.kind])+' 实际 '+Math.round(status.actual).toLocaleString()+(goal.kind==='share'?'%':' 元')+' / 目标 '+goal.value.toLocaleString()+(goal.kind==='share'?'%':' 元')});
      return ['年度目标达成！'+({revenue:'营业收入',net:'净利润',share:'市场份额'}[goal.kind])+' '+Math.round(status.actual).toLocaleString()+(goal.kind==='share'?'%':' 元')+'（达成率 '+status.progress+'%）；获得奖励 ¥'+reward.toLocaleString()+'、声望 +3'];
    }
    state.rep=Math.max(0,(state.rep||0)-1);
    return ['年度目标未达成：'+({revenue:'营业收入',net:'净利润',share:'市场份额'}[goal.kind])+' 实际 '+Math.round(status.actual).toLocaleString()+(goal.kind==='share'?'%':' 元')+' / 目标 '+goal.value.toLocaleString()+(goal.kind==='share'?'%':' 元')+'（达成率 '+status.progress+'%）；声望 -1'];
  }
  function marginAlert(state){
    var r=ensure(state).report,months=r.months.slice(0,4);
    if(months.length<4)return null;
    // 近 3 个月毛利（income-支出代理）连续环比下滑 >15%
    var margins=months.slice(0,4).map(function(m){return m.income-m.expense});
    var d1=(margins[1]-margins[0])/Math.max(1,Math.abs(margins[0])),d2=(margins[2]-margins[1])/Math.max(1,Math.abs(margins[1]));
    if(d1<-.15&&d2<-.15)return {type:'margin-decline',text:'经营预警：近 3 个月毛利连续下滑超过 15%，建议核查成本结构与定价策略'};
    return null;
  }
  window.ReportGame={licenseDefs:licenseDefs,annualStrategies:annualStrategies,ensure:ensure,hasLicense:hasLicense,buyLicense:buyLicense,licenseMultiplier:licenseMultiplier,licenseDemandBonus:licenseDemandBonus,settleLicenses:settleLicenses,liabilities:liabilities,careerAwards:careerAwards,companyRanking:companyRanking,recordRanking:recordRanking,recordMonth:recordMonth,trimLongRunHistory:trimLongRunHistory,generateAnnual:generateAnnual,annualStrategyPreview:annualStrategyPreview,chooseAnnualStrategy:chooseAnnualStrategy,settleAnnualStrategy:settleAnnualStrategy,latest:latest,setAnnualGoal:setAnnualGoal,annualGoalStatus:annualGoalStatus,settleAnnualGoal:settleAnnualGoal,settleAnniversary:settleAnniversary,marginAlert:marginAlert};
})();
