// UI 核心层：共享状态、存档编解码与迁移、格式化工具、图标、标题页与顶部指标栏
  var Cash=window.GameCash || (typeof require==='function'?require('./cash.js'):null);
  var KEY='zgc_remake_v1',SLOT_PREFIX='zgc_remake_slot_',ACTIVE_SLOT_KEY='zgc_remake_active_slot_v1',LEGENDS_KEY='zgc_remake_legends_v1',state=null,activeSlot=1,saveSlotSelected=1,startOriginSelected='returnee',startOfficeSelected='startup',startGender='男',active='operations',homePage='map',estateWorkspaceOpen=false,regionSelected='university',opsView='console',operationsTaskFilter='all',marketPage='overview',marketOrderSelected='',npcPage='landscape',npcSelected='xinghe',companyPage='overview',assetPage='owned',capitalPage='overview',acquisitionManagedId='',overseasSelected='mirai',governanceSelected='',talentPage='overview',talentDepartment='研发部',talentTransferDraft=null,reportPage='overview',reportDetailPage='overview',reportDetailPeriod=6,talentSelected='E01',trainingCourseSelected='tech',budgetPreset='balanced',supplierPolicyDraft='hold',pendingCompanyName='',decisionSelected='',decisionModule='all',decisionKeyword='',monthEndReturn=null,productDraft={touched:false,name:'',type:'hardware',theme:'office',content:'fantasy',route:'balanced',audience:'business',platform:'desktop'},toastTimer=0;
  var stockSelected='xinghuan',stockTradeSide='buy',agencySelectedOffer='',agencySearchQuery='',agencyCategoryFilter='all';
  var dealerRiskAction=null;
  var modules={
    home:{title:'园区地图',sub:'把握区位机会，选择发展地块，拓展公司版图。',crumb:'园区 / 园区地图'},
    operations:{title:'商业项目中心',sub:'承接外部项目，锻炼团队能力，按期交付获得回款与客户关系。',crumb:'业务 / 商业项目中心'},
    market:{title:'市场与渠道',sub:'经营代理产品、客户订单、售后服务与竞争企业。',crumb:'市场 / 总览'},
    company:{title:'公司与资产',sub:'统筹总部、园区地产、现金流与银行融资。',crumb:'公司 / 总览'},
    talent:{title:'人才中心',sub:'招聘、培养、晋升并维持团队士气与薪酬竞争力。',crumb:'人才 / 总览'},
    report:{title:'经营报表',sub:'复盘月度现金流、年度大奖与公司的成长历史。',crumb:'报表 / 总览'}
  };
  var homeMeta={map:modules.home,estate:{title:'地产管理',sub:'管理园区地块、楼宇建设与资产交易。',crumb:'园区 / 园区地图 / 地产管理'},regions:{title:'区域机会评估',sub:'比较租金、客流与产业环境，选择更适合公司战略的经营区域。',crumb:'园区 / 区域机会评估'}};
  // 2026-11-29 修复评审 C-2：恢复完整页集。11-17 的「导航减法」把 12 个功能页裁出 tab 栏
  //（operations decisions / market overseas·keyaccounts·ads·competition / company governance·stocks /
  // talent departments·payroll·performance / report monthly·awards），但模型层仍在向这些页面推事件
  //（竞争事件永久挂起、大客户商机 100% 过期、审批队列无人处理），README 也在宣传这些系统。
  // 恢复后与 meta/标签字典/CSS 栅格（市场 9 / 公司 9 / 人才 7 / 报表 7 列）重新对齐；
  // 「导航减负」的意图日后用折叠/渐进披露重做，不再用「裁入口」实现。
  // 2026-11-30 全面导航减法（40→23 子视图，各模块 ≤5 栏）。页面去向（2026-11-30 审查 P1-B1 修正，
  // 依据真浏览器遍历全部 23 个 tab 页 + 页内跳转的可达性盘点）：
  //   内嵌进复合页（不需跳转）：产品线→市场总览；海外/大客户/广告→产品代理·订单交付·渠道门店；
  //                          资金/资产→公司与资金·办公与资产；月结账目/年度荣誉/编年史→财务复盘·年度总结·榜单页。
  //   经页内按钮可达（不在 tab 栏）：决策日志（经营台「查看决策日志」）、公司档案、产品线详情等。
  //   整体下线·仅旧档兼容（渲染函数保留给旧档/脚本，不提供玩家入口）：
  //     治理审批——settleGovernance 已从月结摘除，新档不再生成请求；旧档残留请求由 hydrate 读档时一次性关闭并记编年史。
  //     薪资预览 / 绩效评估——手工绩效面板与自动淘汰 2026-11 已下线；薪资在月结自动结算，员工档案页可查可调。
  //     若日后恢复任一页面，需同时恢复 tab、目标链登记（goalRoute）与回归测试。
  // 业务 4、市场 5、公司 5、人才 5、报表 4。
  var coreViews={
    operations:['console','projects','research','history'],
    market:['overview','agency','orders','channels','competition'],
    company:['overview','office','inventory','bank','stocks'],
    talent:['overview','recruit','employees','departments','training'],
    report:['overview','annual','licenses','ranking']
  };
  var operationMeta={console:{title:'经营台',sub:'每月完成一轮经营：看风险 → 选策略 → 预览月结 → 推进下月。',crumb:'业务 / 经营台'},projects:{title:'商业项目中心',sub:'承接外部项目，按期交付获得回款与客户关系。',crumb:'业务 / 商业项目'},research:{title:'自研产品',sub:'调研目标用户，选择研发策略，打磨品质并把产品推向市场。',crumb:'业务 / 自研产品'},history:{title:'历史周期与宏观经营',sub:'观察时代变化，并用库存、价格和员工策略应对经营波动。',crumb:'业务 / 历史周期'},decisions:{title:'决策日志与操作回溯',sub:'集中检索重要经营决策、指标影响与关联业务，辅助下一步经营。',crumb:'业务 / 决策日志'}};
  var marketMeta={overview:{title:'市场与订单',sub:'经营产品、获取订单并拓展全国销售网络。',crumb:'市场 / 总览'},agency:{title:'产品与代理',sub:'选择外部产品，签约代理并采购销售库存。',crumb:'市场 / 产品代理'},overseas:{title:'海外市场',sub:'走访海外市场，建立销售渠道并经营跨境合作。',crumb:'市场 / 海外市场'},orders:{title:'订单交付中心',sub:'核验库存、按期交付并回收货款。',crumb:'市场 / 订单交付'},keyaccounts:{title:'大客户报价谈判',sub:'研判客户需求，制定报价并与竞争企业竞标。',crumb:'市场 / 大客户'},channels:{title:'渠道与门店',sub:'扩建直营门店、诊断经营表现并维护经销商供货。',crumb:'市场 / 渠道门店'},ads:{title:'广告投放中心',sub:'制定投放目标、渠道与预算，并根据真实转化调整活动。',crumb:'市场 / 广告投放'},competition:{title:'竞争态势',sub:'观察竞争企业与外资企业的决策，处理价格、品牌、研发和渠道争夺。',crumb:'市场 / 竞争态势'},lab:{title:'产品线管理',sub:'统一管理代理与自研产品，平衡价格、库存、渠道和生命周期。',crumb:'市场 / 产品线'}};
  var npcMeta={landscape:marketMeta.competition,contacts:{title:'竞争企业联络台',sub:'维护企业关系，开展联合采购并争夺关键客户。',crumb:'市场 / 竞争态势 / 联络'},commissions:{title:'竞争企业委托中心',sub:'接受企业委托，核验真实资源并复盘履约结果。',crumb:'市场 / 竞争态势 / 委托'}};
  var companyMeta={overview:{title:'公司总览',sub:'统一查看资产、成本、库存、业务与财务风险。',crumb:'公司 / 总览'},profile:{title:'公司档案',sub:'管理由玩家设置的公司名称，并预览它在游戏中的显示。',crumb:'公司 / 公司档案'},governance:{title:'权限与审批流',sub:'配置经营权限，审批部门申请并追踪高风险操作。',crumb:'公司 / 权限与审批流'},assets:{title:'资产管理',sub:'管理公司名下园区地产、使用状态与资产估值。',crumb:'公司 / 资产管理'},inventory:{title:'库存明细',sub:'核对产品库存、需求预测与库存覆盖，衔接复制发行、代工与订单交付。',crumb:'公司 / 供应链资产 / 库存明细'},finance:{title:'资金管理',sub:'预测现金流，安排应收催收、代工付款与现金安全线。',crumb:'公司 / 资金管理'},office:{title:'办公空间',sub:'管理总部租约、工位容量与搬迁期间的经营效率。',crumb:'公司 / 办公空间'},bank:{title:'银行与信贷',sub:'根据资产和声望申请授信，并管理还款计划。',crumb:'公司 / 银行信贷'},stocks:{title:'资本中心',sub:'配置闲置资金、证券持仓与公司上市计划。',crumb:'公司 / 资本中心'}};
  var talentMeta={overview:{title:'人才中心',sub:'以员工成长、部门能力和现金安全为核心管理团队。',crumb:'人才 / 总览'},recruit:{title:'候选人招聘',sub:'从人才市场选择符合岗位缺口与薪资预算的候选人。',crumb:'人才 / 招聘'},employees:{title:'员工档案',sub:'查看能力、士气、职级与薪酬，并进行人员决策。',crumb:'人才 / 员工档案'},departments:{title:'部门与工位管理',sub:'统筹部门编制、空闲工位与人员调配，让团队结构匹配经营目标。',crumb:'人才 / 团队管理 / 部门与工位'},payroll:{title:'月度薪资结算预览',sub:'核对团队工资与月结资金压力；薪资在推进月份时自动结算。',crumb:'人才 / 人事管理 / 月度薪资'},training:{title:'培训计划',sub:'安排专业课程，以时间和资金换取长期能力提升。',crumb:'人才 / 培训'},performance:{title:'绩效评估与发展',sub:'按季度评估员工表现，并把认可、辅导与成长计划落实到月结。',crumb:'人才 / 绩效评估'}};
  var reportMeta={overview:{title:'经营复盘',sub:'把现金流、销售、成本与经营事件放在同一张决策看板。',crumb:'报表 / 经营复盘'},monthly:{title:'月结账目',sub:'核对每月现金流入、流出与期末余额。',crumb:'报表 / 月结账目'},licenses:{title:'经营牌照',sub:'办理经营资质，以年度年检成本换取长期供应与渠道优势。',crumb:'报表 / 经营牌照'},awards:{title:'年度荣誉',sub:'玩家与竞争企业产品同场评选，并评出年度最佳经销商。',crumb:'报表 / 年度荣誉'},annual:{title:'年度经营总结',sub:'复盘年度成果与问题，并为未来十二个月确定发展战略。',crumb:'报表 / 年度经营总结'},ranking:{title:'企业排行榜',sub:'用真实资产、市场份额与知名度观察玩家和竞争企业的竞争位置。',crumb:'报表 / 企业排行榜'},chronicle:{title:'公司编年史',sub:'记录公司从创业起点到行业领军者的关键选择。',crumb:'报表 / 公司编年史'}};
  function normalizeCeoName(name){if(name===undefined)return '创业者';if(typeof name!=='string')return null;name=name.trim();return name.length<=24&&!/[\u0000-\u001f\u007f]/.test(name)?name||'创业者':null}
  function validSave(v){return !!(v&&v.version===2&&typeof v.company==='string'&&v.company.trim().length>=2&&v.company.trim().length<=24&&Number.isFinite(v.cash)&&Number.isInteger(v.year)&&v.year>=1984&&Number.isInteger(v.month)&&v.month>=1&&v.month<=12)}
  function hydrate(v){v.ceoName=normalizeCeoName(v.ceoName);if(v.ceoName===null)throw Error('CEO 姓名无效');delete v.settlingMonth;if(!Array.isArray(v.history))v.history=[];if(!Number.isFinite(v.months))v.months=0;if(!Number.isFinite(v.rep))v.rep=0;if(!Number.isFinite(v.messages))v.messages=0;
// 老存档产品 type 迁移（2026-09-24 五轨化）：hardware→hardware-pc、game→game-pc；
// 已发布产品补 ecosystem 字段（默认 desktop 平台，不享受生态加成也不受 NPC 退市拖累）。
// 项目里残留的 hardware/game 同样迁移；typeName/themes/themeFit 都有 alias 兜底。
var LEGACY_TYPE={hardware:'hardware-pc',game:'game-pc'};
var products=v.operations&&Array.isArray(v.operations.products)?v.operations.products:[];
products.forEach(function(p){if(LEGACY_TYPE[p.type])p.type=LEGACY_TYPE[p.type];if(!p.ecosystem)p.ecosystem={kind:'platform',id:'desktop',synced:true}});
if(v.operations&&v.operations.project&&LEGACY_TYPE[v.operations.project.type])v.operations.project.type=LEGACY_TYPE[v.operations.project.type];
// D-1（2026-11-29 修复评审）：ID 重号修复只在读档迁移入口跑一次。旧写法在 TalentGame/EstateGame
// 的 ensure() 里执行，而 ensure 被 payroll/arrears/find 等纯读路径高频调用——玩家只是打开加薪预览
// 或分部评估面板，就静默重命名员工/分部 ID、重挂培训与绩效记录、改写项目团队分配（铁律「preview 禁副作用」）。
var hydrated=ProgressionGame.ensure(SystemGame.ensure(ReportGame.ensure(TalentGame.ensure(CompanyGame.ensure(MarketGame.ensure(OperationsGame.ensure(EstateGame.ensure(v))))))));
if(window.TalentGame&&TalentGame.repairIds)TalentGame.repairIds(hydrated);
if(window.EstateGame&&EstateGame.repairIds&&hydrated.estate)EstateGame.repairIds(hydrated.estate);
// 导航减法（2026-11-30）配套迁移：治理审批已从月结摘除（settleGovernance 不再被调用），审批页也移出了导航。
// 但旧存档里可能残留「待审批」请求——它们既不会过期（过期逻辑在 settleGovernance 里）也没有页面能处理，
// 会永久悬挂。读档时一次性关闭并记入编年史与审批历史，保证可追溯。幂等：只在有残留时动作。
var _g=hydrated.companyFinance&&hydrated.companyFinance.governance;
if(_g&&Array.isArray(_g.pending)&&_g.pending.length){
  var _closed=_g.pending.splice(0,_g.pending.length),_when=hydrated.year+'年'+hydrated.month+'月';
  _closed.forEach(function(req){req.status='expired';req.decided=_when;_g.history.unshift(req)});
  _g.history=_g.history.slice(0,30);
  if(hydrated.report&&Array.isArray(hydrated.report.chronicle))hydrated.report.chronicle.unshift({date:_when,type:'公司',text:'审批流已随组织精简下线，'+_closed.length+' 项待审批申请自动关闭'});
}
return hydrated}
  function fresh(name,originId,ceoName){var next=hydrate({version:2,company:name,ceoName:ceoName,year:1984,month:1,months:0,cash:1000000,rep:10,staff:0,ability:0,current:null,history:[],messages:1});MarketGame.ensure(next).market.store.strategy='pause';return ProgressionGame.applyOrigin(next,originId)}
  function normalizeSlot(id){id=Number(id);return id>=1&&id<=3?Math.floor(id):1}
  function slotKey(id){return SLOT_PREFIX+normalizeSlot(id)}
  var pendingDeletes={},observedSlots={},actionDepth=0,commitSequence=0,lastCommittedState=null;
  function storedSlot(id){return localStorage.getItem(slotKey(id))||(id===1?localStorage.getItem(KEY):null)}
  function observeSlot(id,refresh){id=normalizeSlot(id);var raw=storedSlot(id);if(refresh||!Object.prototype.hasOwnProperty.call(observedSlots,id))observedSlots[id]=raw;return raw}
  // ponytail: snapshot conflict detection, not cross-process transactions; use Web Locks before supporting simultaneous multi-window editing.
  function checkSlotVersion(id,expected){id=normalizeSlot(id);var raw=storedSlot(id);if(arguments.length>1?expected!==raw:Object.prototype.hasOwnProperty.call(observedSlots,id)&&observedSlots[id]!==raw){var error=Error('另一窗口已更新此存档');error.name='SaveConflictError';throw error}return raw}
  function rememberActiveSlot(){try{localStorage.setItem(ACTIVE_SLOT_KEY,String(activeSlot))}catch(_){/* Slot contents are authoritative; this is only a title-screen preference. */}}
  function restoreActionState(previous,raw){state=previous;if(!state)return;Object.keys(state).forEach(function(k){delete state[k]});Object.assign(state,JSON.parse(raw))}
  function operationFailure(error){
    var conflict=error.name==='SaveConflictError',quota=error.name==='QuotaExceededError',storage=conflict||quota||error.name==='SecurityError';
    if(!storage)console.error('GameRemake operation failed',error);
    // P2-13（2026-11-29 修复评审）：配额溢出必须明说「本次进度未保存」——旧文案把配额与安全错误
    // 混在一句"释放存储空间"里，玩家分不清该清空间还是被浏览器策略拦截，甚至以为存上了。
    var title=conflict?'存档冲突：另一窗口已更新':quota?'浏览器存档空间已满，本次进度未保存':storage?'保存失败，操作未提交':'操作失败，已恢复经营进度';
    if(state){try{applySettings();render()}catch(renderError){console.error('GameRemake recovery render failed',renderError)}}else{document.getElementById('start').hidden=false;document.getElementById('game').hidden=true}
    openDialog('<div class="dialog-content"><h2 id="dialog-title">'+title+'</h2><p>'+(conflict?'已阻止覆盖其他窗口的进度。可先导出本窗口备份，再载入最新存档。':quota?'存档没有被写入。请先导出备份，再清理其他网站的本地存储数据（或删除本游戏旧存档槽位），然后重试。':storage?'本次未提交的操作已撤回。请释放浏览器存储空间后返回重试，也可先导出备份。':'本次未提交的操作已撤回，请重试；若持续发生，请导出备份并反馈。')+'</p><div class="dialog-actions">'+(state?'<button onclick="GameRemake.exportMemoryBackup()">导出本窗口备份</button>':'')+(conflict?'<button class="primary" onclick="GameRemake.reloadActiveSave()">载入最新进度</button>':'<button class="primary" onclick="GameRemake.closeDialog()">返回</button>')+'</div></div>');
    var status=document.getElementById('save-status');if(status)status.textContent=title;
  }
  function runAction(fn,args){
    if(actionDepth)return fn.apply(null,args);
    var previous=state,before=state&&JSON.stringify(state),slot=activeSlot,selected=saveSlotSelected,sequence=commitSequence;
    actionDepth++;
    try{return fn.apply(null,args)}catch(error){
      if(commitSequence===sequence)restoreActionState(previous,before);
      else if(lastCommittedState)restoreActionState(state||{},lastCommittedState);
      // 切档会先保存当前公司，再修改 activeSlot；后续水合/渲染失败时也必须恢复槽位，
      // 否则内存已回滚到当前公司，下一次自动保存却会写进刚切换的目标槽。
      activeSlot=slot;saveSlotSelected=selected;rememberActiveSlot();
      operationFailure(error);return false;
    }finally{actionDepth--}
  }
  function exportMemoryBackup(){if(!state)return false;var url=URL.createObjectURL(new Blob([JSON.stringify(serializeSave(state))],{type:'application/json'})),a=document.createElement('a');a.href=url;a.download='zgc-recovery-'+state.year+'-'+state.month+'.json';a.click();setTimeout(function(){URL.revokeObjectURL(url)},0);return true}
  function reloadActiveSave(){var raw=observeSlot(activeSlot,true),next=parseSave(raw);if(!next){toast('最新存档无法读取，请先保留备份');return false}state=next;closeDialog();enter(state);return true}
  // 存档使用同步 LZW + UTF-16 安全编码（已独立抽离至 save-codec.js）。
  var SaveCodec=window.SaveCodec;
  function serializeSave(data){return SaveCodec.serialize(data)}
  function deserializeSave(data){return SaveCodec.deserialize(data)}
  // 只读存档解码入口（2026-11-23）：存档已改为 LZW 压缩信封，磁盘上的原始 JSON
  // 顶层只有 version/company/saveMeta/year/month/zgcEncoding，完整存档在 data 字段内。
  // 外部（回归测试、诊断工具）要核对"存档里到底存了什么"时必须走这里解码，
  // 不要自己 JSON.parse 磁盘原文——那只会拿到信封，深层字段全是 undefined。
  // 纯读：不写 localStorage、不 hydrate、不触碰全局 state。
  function decodeSlot(id){var raw=storedSlot(normalizeSlot(id));if(!raw)return null;try{return deserializeSave(JSON.parse(raw))}catch(_){return null}}
  // 与 decodeSlot 对称的编码入口：把存档对象写成与 writeSlot 完全一致的磁盘文本。
  // 回归测试用它构造"损坏档/旧档"再喂给 importSave——走真实编码路径，
  // 避免测试自己拼字符串导致与生产序列化漂移。
  function encodeSlot(data){return JSON.stringify(serializeSave(data))}
  function parseSave(raw){try{var v=deserializeSave(raw&&JSON.parse(raw));
    // C-1（2026-11-29 修复评审）：删除 v1 存档导入 +800000 补偿——老存档缺 talent 由 hydrate 补默认值，
    // 不补资源。旧分支可被构造 {"version":1} JSON 反复白拿 80 万（≈起始资金 80%），破坏长局平衡与榜单公平。
    if(v&&v.version===1){v.version=2}return validSave(v)?hydrate(v):null}catch(_){return null}}
  function slotRecord(id){id=normalizeSlot(id);var raw=observeSlot(id,false),data=parseSave(raw);return {id:id,data:data,error:!!raw&&!data}}
  function rawSlot(id){return slotRecord(id).data}
  function saveSlots(){return [1,2,3].map(slotRecord)}
  function load(id){activeSlot=normalizeSlot(id||localStorage.getItem(ACTIVE_SLOT_KEY));saveSlotSelected=activeSlot;var v=parseSave(observeSlot(activeSlot,true));return v?hydrate(v):null}
  function writeSlot(id,data){id=normalizeSlot(id);checkSlotVersion(id);var raw=JSON.stringify(serializeSave(data));localStorage.setItem(slotKey(id),raw);observedSlots[id]=raw;lastCommittedState=JSON.stringify(data);commitSequence++;return true}
  function saveToSlot(id){if(!state)return false;id=normalizeSlot(id);var old=rawSlot(id),name=old&&old.saveMeta&&old.saveMeta.name||(id===activeSlot&&state.saveMeta&&state.saveMeta.name)||('存档 '+id);state.saveMeta={name:name,savedAt:new Date().toISOString()};writeSlot(id,state);activeSlot=id;saveSlotSelected=id;rememberActiveSlot();var el=document.getElementById('save-status');if(el)el.textContent='已保存 · 存档 '+id+' · '+state.year+'年'+state.month+'月';return true}
  function save(){return saveToSlot(activeSlot)}
  function autoSave(){
    if(!state||document.getElementById('game').hidden)return false;
    var ok=runAction(save,[]),el=document.getElementById('save-status');
    if(ok&&el)el.textContent='自动保存 · 存档 '+activeSlot+' · '+state.year+'年'+state.month+'月';
    return ok;
  }
  function money(n){return '¥'+Math.round(Number(n)||0).toLocaleString()}
  // 员工头像（2026-09-25 改回渐变底 + 姓氏字的方案）。
  // 上一版是程序化像素头像（8×9 网格）：32px 尺寸下每个格子只有 4px，看上去就是一块马赛克，
  // 辨识度远不如字，也和全站扁平蓝白调打架。这里恢复旧版的圆角渐变 + 姓名首字，
  // 并按部门给确定性配色——同一员工永远同一张脸，不引入随机，不占素材体积。
  var STAFF_TONE={'研发部':0,'销售部':1,'供应链':2,'管理部':3};
  function staffAvatar(name,dept){
    var label=String(name==null?'':name),initial=label.trim().slice(0,1)||'员';
    var tone=STAFF_TONE[dept];
    if(tone==null)tone=(window.GameRandom?GameRandom.hashText(label||'员工'):0)%4;
    return '<span class="staff-avatar tone-'+tone+'" role="img" aria-label="'+safe(label||'员工')+'头像">'+safe(initial)+'</span>';
  }
  // HTML 转义（2026-09-26 加缓存）：safe 是全项目渲染最高频函数（298 处调用，
  // 每次 render 全量重算），而入参绝大多数是重复的产品名/员工名/公司名等稳定
  // 字符串。基准：热字符串 33×、千变字符串 3×（未命中时代价可忽略）。
  // 只缓存 string 类型——数字等原始值 String() 后长度极短，不值得占用 Map 键。
  var SAFE_CACHE=new Map(),SAFE_LIMIT=4000,HTML_ESCAPES={'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'};
  function escapeHtml(v){return String(v==null?'':v).replace(/[&<>"']/g,function(c){return HTML_ESCAPES[c]})}
  function safe(v){
    if(typeof v==='string'){
      var hit=SAFE_CACHE.get(v);
      if(hit!==undefined)return hit;
      var out=escapeHtml(v);
      if(SAFE_CACHE.size<SAFE_LIMIT)SAFE_CACHE.set(v,out);
      return out;
    }
    return escapeHtml(v);
  }
  function playerCopy(v){v=String(v).replace(/AI 玩家/gi,'电脑对手').replace(/AI 竞争/gi,'同行竞争').replace(/AI 当前策略/gi,'对手当前策略').replace(/NPC\s*企业/gi,'竞争企业').replace(/\bNPC\b/gi,'竞争企业');// \bAI\b 兜底前先保护专名（AI 算法工程师/AI 原住民/AI PC/星河 AI 工作站/生成式 AI 备案 等，2026-09-29 审查 C1）：
v=v.replace(/\bAI(?=\s?(算法工程师|原住民|PC|工作站|电脑|算力|浪潮|备案|应用|终端|智能体|编程助手|推理设备|平台|类产品))/gi,'⟦A⟧I⟧');v=v.replace(/\bAI\b/gi,'人工智能').replace(/⟦A⟧I⟧/g,'AI').replace(/([\u4e00-\u9fa5、，；：])\s+(竞争企业|人工智能)/g,'$1$2').replace(/(竞争企业|人工智能)\s+([\u4e00-\u9fa5、，；：])/g,'$1$2');v=v.replace(/采购预付款/g,'在途付款').replace(/补产或备货/g,'补货或安排代工').replace(/前往生产补货/g,'前往自研产品补货').replace(/采购或研发/g,'代理或研发').replace(/必须生产才能销售/g,'需要库存才能销售').replace(/安排首批生产/g,'安排首批发行').replace(/完成生产入库/g,'完成发行或代工入库').replace(/生产质量异常/g,'代工质检异常').replace(/生产线暂停排产/g,'代工交付暂停').replace(/报废并补产/g,'报废并重新代工').replace(/供应锁价/g,'代工成本锁价').replace(/采购通胀系数/g,'代工成本基础系数').replace(/请先补货或生产/g,'请先补货或安排代工').replace(/还需采购备货/g,'还需完成备货').replace(/生产加工费/g,'代工成本');return v}
  function localizeVisibleText(root){var walker=document.createTreeWalker(root,NodeFilter.SHOW_TEXT),node;while((node=walker.nextNode())){var localized=playerCopy(node.nodeValue);if(localized!==node.nodeValue)node.nodeValue=localized}}
  function date(){return state.year+'年'+state.month+'月'}
  function legends(){try{var rows=JSON.parse(localStorage.getItem(LEGENDS_KEY)||'[]');return Array.isArray(rows)?rows:[]}catch(_){return []}}
  function startSlotHtml(row){var d=row.data,current=row.id===activeSlot,selected=row.id===saveSlotSelected;if(row.error)return '<article class="start-slot error"><div class="start-slot-art"><span>!</span></div><div class="start-slot-copy"><span class="status warn">存档 '+row.id+' · 读取失败</span><h3>本地存档已损坏</h3><p>可导入此前备份，或删除后重新开始。</p></div><div class="start-slot-actions"><label>导入备份<input hidden type="file" accept="application/json" onchange="GameRemake.importSave(this.files[0],'+row.id+')"></label><button class="danger" onclick="GameRemake.reviewReset('+row.id+')">删除无效存档</button></div></article>';if(!d)return '<article class="start-slot empty '+(selected?'selected':'')+'"><div class="start-slot-art"><span>＋</span></div><div class="start-slot-copy"><span class="status">存档 '+row.id+'</span><h3>空存档位</h3><p>'+(selected?'已选择此存档，可在左侧设置公司名称与 CEO 姓名，或直接导入此前的备份文件。':'开始新的创业，书写属于你的经营故事；也可以把导出的备份恢复到这里。')+'</p></div><div class="start-slot-actions"><button onclick="GameRemake.selectStartSlot('+row.id+')">'+(selected?'已选择':'开始新游戏')+'</button><label>导入备份到此槽<input hidden type="file" accept="application/json,.json" onchange="GameRemake.importSave(this.files[0],'+row.id+')"></label></div></article>';var meta=d.saveMeta||{},saved=meta.savedAt?new Date(meta.savedAt).toLocaleString('zh-CN',{hour12:false}):'自动存档',milestone=d.progression&&d.progression.milestones&&d.progression.milestones[0];return '<article class="start-slot occupied '+(current?'current':'')+'"><div class="start-slot-art slot-'+row.id+'"><span>'+safe(d.company.slice(0,1))+'</span></div><div class="start-slot-copy"><span class="status '+(current?'good':'')+'">存档 '+row.id+(current?' · 上次游玩':'')+'</span><h3>'+safe(meta.name||d.company)+'</h3><dl><div><dt>公司名称</dt><dd>'+safe(d.company)+'</dd></div><div><dt>CEO 姓名</dt><dd>'+safe(d.ceoName)+'</dd></div><div><dt>游戏年月</dt><dd>'+d.year+'年'+d.month+'月</dd></div><div><dt>公司现金</dt><dd>'+money(d.cash)+'</dd></div><div><dt>存档时间</dt><dd>'+safe(saved)+'</dd></div></dl><p>'+(milestone?safe(milestone.title||milestone.text||'正在拓展公司的下一段历程。'):'正在拓展公司的下一段历程。')+'</p></div><div class="start-slot-actions"><button class="primary" onclick="GameRemake.loadStartSlot('+row.id+')">继续游戏</button><button onclick="GameRemake.exportSave('+row.id+')">导出备份</button><button class="danger" onclick="GameRemake.reviewReset('+row.id+')">删除存档</button></div></article>'}
  function renderStartSlots(){var box=document.getElementById('start-save-slots');if(box)box.innerHTML=saveSlots().map(startSlotHtml).join('')}
  function renderStartOrigins(){var box=document.getElementById('start-origin-options');if(!box)return;var current=ProgressionGame.origins[startOriginSelected],label=document.getElementById('start-origin-current');if(label)label.textContent='当前：'+current.name+' · '+money(current.cash)+' · 声望 '+current.rep;box.innerHTML=Object.keys(ProgressionGame.origins).map(function(id){var o=ProgressionGame.origins[id],selected=id===startOriginSelected;return '<button class="start-origin '+(selected?'selected':'')+'" aria-pressed="'+selected+'" onclick="GameRemake.selectStartOrigin(\''+id+'\')"><span>'+safe(o.route)+'</span><b>'+safe(o.name)+'</b><small>'+safe(o.summary)+'</small><em>'+money(o.cash)+' · 声望 '+o.rep+(o.debt?' · 净资产 '+money(o.cash-o.debt):'')+'</em><i>'+safe(o.effect)+'</i></button>'}).join('')}
  function selectStartOrigin(id){if(!ProgressionGame.origins[id])return false;startOriginSelected=id;renderStartOrigins();renderStartOffices();var picker=document.getElementById('start-origin-picker');if(picker&&picker.open){picker.open=false;picker.querySelector('summary').focus()}return true}
  // 开局总部选址：默认草创间；三档与 company.js officePlans 同源，展示按 1984 名义价（开局年）。
  function renderStartOffices(){var box=document.getElementById('start-office-options');if(!box)return;var plans=CompanyGame&&CompanyGame.officePlans?CompanyGame.officePlans:null;if(!plans){document.getElementById('start-office-picker').hidden=true;return}var current=plans[startOfficeSelected]||plans.startup,label=document.getElementById('start-office-current');if(label)label.textContent='当前：'+current.name+' · 月租 '+money(current.rent)+' · 工位 '+current.seats;box.innerHTML=Object.keys(plans).filter(function(id){return id!=='owned'}).map(function(id){var o=plans[id],selected=id===startOfficeSelected;return '<button class="start-origin '+(selected?'selected':'')+'" aria-pressed="'+selected+'" onclick="GameRemake.selectStartOffice(\''+id+'\')"><span>'+(id==='startup'?'起步':id==='growth'?'成长':'旗舰')+'</span><b>'+o.name+'</b><small>月租 '+money(o.rent)+' · 押金 '+money(o.deposit)+' · 工位 '+o.seats+'</small><i>'+(id==='startup'?'低固定成本，适合验证方向':id==='growth'?'容纳更大团队，租金适中':'一次到位，适合重团队路线')+'</i></button>'}).join('')}
  function setStartGender(g){startGender=(g==='女')?'女':'男';var m=document.getElementById('gender-m'),f=document.getElementById('gender-f');if(m){m.classList.toggle('selected',startGender==='男');m.setAttribute('aria-checked',startGender==='男')}if(f){f.classList.toggle('selected',startGender==='女');f.setAttribute('aria-checked',startGender==='女')}return true}
  function selectStartOffice(id){var plans=CompanyGame&&CompanyGame.officePlans?CompanyGame.officePlans:null;if(!plans||!plans[id]||id==='owned')return false;startOfficeSelected=id;renderStartOffices();var picker=document.getElementById('start-office-picker');if(picker&&picker.open){picker.open=false;picker.querySelector('summary').focus()}return true}
  function showStart(){var existing=load(),slots=saveSlots(),empty=slots.find(function(x){return !x.data&&!x.error}),archive=legends();if(empty)saveSlotSelected=empty.id;document.getElementById('start').hidden=false;document.getElementById('game').hidden=true;var cont=document.getElementById('continue-game'),gallery=document.getElementById('legend-gallery'),create=document.getElementById('new-game'),name=document.getElementById('start-company-name'),dateLabel=document.getElementById('start-date-label');cont.hidden=!existing;if(existing){cont.textContent='继续存档 '+activeSlot+' · '+existing.company+'（'+existing.year+'年'+existing.month+'月）';name.textContent=existing.company;dateLabel.textContent=existing.year+'年'+existing.month+'月'}else{name.textContent='你的公司名称';dateLabel.textContent='等待开始'}create.disabled=!empty;create.textContent=empty?'在存档 '+saveSlotSelected+' 开始新游戏':'存档已满，请先删除一个存档';gallery.hidden=!archive.length;if(archive.length)gallery.textContent='传奇图鉴 · '+archive.length+' 家公司';renderStartOrigins();renderStartOffices();renderStartSlots();upgradeIcons(document.getElementById('start'))}
  function enter(next){state=next;document.getElementById('start').hidden=true;document.getElementById('game').hidden=false;applySettings();render();if(state.progression.ended&&!state.progression.sandbox)openEnding();else openPendingResult()}
  function selectStartSlot(id){var row=slotRecord(id);if(row.data||row.error)return false;saveSlotSelected=row.id;renderStartSlots();var button=document.getElementById('new-game');button.textContent='在存档 '+row.id+' 开始新游戏';document.getElementById('company-input').focus();return true}
  function loadStartSlot(id){var next=parseSave(observeSlot(id,true));if(!next){toast('该存档无法读取');return false}activeSlot=normalizeSlot(id);saveSlotSelected=activeSlot;rememberActiveSlot();state=hydrate(next);enter(state);return true}
  function start(){var input=document.getElementById('company-input'),name=input.value.trim().slice(0,24),row=slotRecord(saveSlotSelected);if(row.data||row.error){var empty=saveSlots().find(function(x){return !x.data&&!x.error});if(!empty){toast('存档已满，请先删除或导出一个存档');return false}saveSlotSelected=empty.id}if(name.length<2){input.focus();toast('公司名称至少需要 2 个字');return false}var ceoInput=document.getElementById('ceo-input'),ceoName=normalizeCeoName(ceoInput.value);if(ceoName===null){ceoInput.focus();toast('CEO 姓名最多 24 个字符，不能包含控制字符');return false}activeSlot=saveSlotSelected;var _fresh=fresh(name,startOriginSelected,ceoName);if(_fresh&&_fresh.talent&&_fresh.talent.ceo)_fresh.talent.ceo.gender=startGender;if(startOfficeSelected!=='startup'&&CompanyGame&&CompanyGame.officePlans&&CompanyGame.officePlans[startOfficeSelected]){var _plan=CompanyGame.officePlans[startOfficeSelected],_o=_fresh.companyFinance.office;if(_o&&!_o.pending){_o.plan=startOfficeSelected;var _depositDiff=_plan.deposit-CompanyGame.officePlans.startup.deposit;_fresh.cash-=_depositDiff;_fresh.cashbook={opening:_fresh.cash,balance:_fresh.cash,pending:[]};}}enter(_fresh);save();openSystem('guide');return true}
  function timeline(){var track=document.getElementById('timeline-track'),years=[1984,1990,1996,2001,2008,2015,2020,2026],current=Math.max(0,Math.min(100,(state.year-1984)/(2026-1984)*100));track.innerHTML=years.map(function(y){var p=(y-1984)/(2026-1984)*100;return '<i style="left:'+p+'%"></i>'}).join('')+'<i class="current" style="left:'+current+'%"></i>';if(window.ProgressionGame&&ProgressionGame.eraAct){var act=ProgressionGame.eraAct(state.year),prevAct=document.body.dataset.eraAct;document.body.dataset.eraAct=String(act.act);var dl=document.getElementById('date-label');if(dl)dl.title=act.name+'（'+act.from+'—'+act.to+'）';if(window.SfxGame&&SfxGame.setEraAct){SfxGame.setEraAct(act.act);if(prevAct&&prevAct!==String(act.act))SfxGame.play('actChange')}}}
  function originPassiveBanner(kind){
    var o=state&&state.progression&&state.progression.origin;
    if(!o)return '';
    if(kind==='overseas'&&o.overseasBonus>1)return '<div class="origin-perk-banner"><b>出身加成生效</b> · '+safe(o.name)+' · 海外渠道与合资回款 +'+Math.round((o.overseasBonus-1)*100)+'%</div>';
    if(kind==='research'&&o.researchDiscount>0&&o.researchDiscount<1)return '<div class="origin-perk-banner"><b>出身加成生效</b> · '+safe(o.name)+' · 自研立项费 '+Math.round(o.researchDiscount*10)+' 折</div>';
    if(kind==='keyaccounts'&&o.keyAccountBonus>0)return '<div class="origin-perk-banner"><b>出身加成生效</b> · '+safe(o.name)+' · 大客户报价信任 +'+o.keyAccountBonus+'</div>';
    if(kind==='crisis'&&o.crisisMoraleShield&&window.ProgressionGame&&ProgressionGame.demandEffect(state)<0)return '<div class="origin-perk-banner"><b>出身加成生效</b> · '+safe(o.name)+' · 行业逆风期全员士气损失减半</div>';
    return '';
  }
  function hallOfFamePanel(){
    if(!window.OperationsGame||!OperationsGame.hallOfFame)return '';
    var list=OperationsGame.hallOfFame(state);
    var body=list.length?list.slice(0,6).map(function(x){return '<article class="hof-card"><header><b>《'+safe(x.name)+'》</b><span>'+safe(x.typeName)+' · '+x.releasedYear+'年</span></header><div class="hof-stats"><span>评审 <b>'+x.score+'</b></span><span>累计销量 <b>'+x.sold.toLocaleString()+' 件</b></span><span>累计营收 <b>'+money(x.revenue)+'</b></span></div><p>'+safe(x.quote)+'</p></article>'}).join(''):'<div class="empty-mini">打造评审分 ≥78 或累计销量 ≥500 件的自研作品，即可永久入选「公司产品名人堂」。</div>';
    return '<section class="panel hall-of-fame-panel"><div class="panel-title"><h2>公司产品名人堂</h2><a>'+(list.length?list.length+' 款传世作品':'等待代表作诞生')+'</a></div><div class="hof-grid">'+body+'</div></section>';
  }
  function metrics(){return '<section class="metrics"><div class="metric"><span class="metric-icon">'+estateIcon('cash')+'</span><span class="metric-copy"><small>可用现金</small><strong>'+money(state.cash)+'</strong></span></div><div class="metric"><span class="metric-icon">'+estateIcon('people')+'</span><span class="metric-copy"><small>在岗员工</small><strong>'+state.staff+' 人</strong></span></div><div class="metric"><span class="metric-icon">'+estateIcon('chart')+'</span><span class="metric-copy"><small>团队能力</small><strong>'+state.ability+'</strong></span></div><div class="metric"><span class="metric-icon">'+estateIcon('trophy')+'</span><span class="metric-copy"><small>公司声望</small><strong>'+state.rep+'</strong></span></div></section>'}
  function head(m){var icons={home:'map',operations:'chart',market:'store',company:'building',talent:'people',report:'document'};return '<header class="page-head"><section class="title-card"><div class="breadcrumb">'+estateIcon('home')+'<span>'+m.crumb+'</span></div><span class="page-title-icon">'+estateIcon(icons[active])+'</span><div class="page-title-copy"><h1>'+m.title+'</h1><p>'+m.sub+'</p></div></section>'+metrics()+'</header>'}
  function estateIconUncached(name){var paths={home:'<path d="M3 11l9-8 9 8M5 10v11h14V10M9 21v-7h6v7"/>',map:'<path d="M3 6l6-3 6 3 6-3v15l-6 3-6-3-6 3V6zm6-3v15m6-12v15"/>',building:'<path d="M5 21V5l7-3 7 3v16M2 21h20M9 7h2m2 0h2M9 11h2m2 0h2M9 15h2m2 0h2M9 19h6"/>',store:'<path d="M3 9l2-6h14l2 6M4 9v12h16V9M8 21v-6h8v6M3 9c0 2 3 2 3 0 0 2 3 2 3 0 0 2 3 2 3 0 0 2 3 2 3 0 0 2 3 2 3 0 0 2 3 2 3 0"/>',people:'<path d="M8 11a4 4 0 100-8 4 4 0 000 8zm8-1a3 3 0 100-6m-8 9c-4 0-6 2-6 5v2h12v-2c0-3-2-5-6-5zm8-1c4 0 6 2 6 5v1h-6"/>',document:'<path d="M6 2h9l4 4v16H6zM14 2v5h5M9 12h7M9 16h7"/>',cash:'<path d="M3 7h18v12H3zM7 11a2 2 0 01-2 2m12-2a2 2 0 002 2m-7-3v6m2-5.5c-.6-.4-1.3-.5-2-.5-1.1 0-2 .6-2 1.5s.9 1.2 2 1.5 2 .6 2 1.5-.9 1.5-2 1.5c-.8 0-1.6-.2-2.3-.7"/>',trophy:'<path d="M8 3h8v5c0 3-1.8 5-4 5S8 11 8 8V3zm0 2H4v2c0 2 1.3 3 4 3m8-5h4v2c0 2-1.3 3-4 3m-4 3v4m-4 4h8m-6-4h4"/>',clock:'<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',target:'<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="4"/><path d="M12 2v3m0 14v3M2 12h3m14 0h3"/>',flag:'<path d="M5 22V3m0 1h12l-2 4 2 4H5"/>',alert:'<circle cx="12" cy="12" r="9"/><path d="M12 7v6m0 4h.01"/>',search:'<circle cx="10" cy="10" r="6"/><path d="M15 15l6 6"/>',box:'<path d="M3 7l9-4 9 4-9 4-9-4zm0 0v10l9 4 9-4V7m-9 4v10"/>',gear:'<circle cx="12" cy="12" r="3"/><path d="M12 2v3m0 14v3M2 12h3m14 0h3M5 5l2 2m10 10 2 2M19 5l-2 2M7 17l-2 2"/>',mail:'<path d="M3 5h18v14H3zM3 6l9 8 9-8"/>',plus:'<path d="M12 5v14M5 12h14"/>',left:'<path d="M15 5l-7 7 7 7"/>',right:'<path d="M9 5l7 7-7 7"/>',refresh:'<path d="M20 7v5h-5M4 17v-5h5M6 8a7 7 0 0112-2l2 3M18 16a7 7 0 01-12 2l-2-3"/>',hammer:'<path d="M14 4l6 6-3 3-2-2-8 8H3v-4l8-8-2-2 3-3 2 2z"/>',tag:'<path d="M3 12l9-9h7l2 2v7l-9 9-9-9zm13-5h.01"/>',wallet:'<path d="M3 6h16v14H3zM3 9h18v7h-6a3 3 0 010-6h6M16 13h.01"/>',chart:'<path d="M4 20V10m6 10V4m6 16v-7m5 7H2"/>',signal:'<path d="M4 19a16 16 0 0116 0M7 16a12 12 0 0110 0M10 13a8 8 0 014 0M12 19h.01"/>',shield:'<path d="M12 2l8 3v6c0 5-3.5 9-8 11-4.5-2-8-6-8-11V5zM8.5 12l2.5 2.5L16 9.5"/>'};return '<svg class="estate-icon" viewBox="0 0 24 24" aria-hidden="true">'+(paths[name]||paths.building)+'</svg>'}
  function upgradeIcons(root){var icons={'⌂':'home','▦':'building','▣':'document','▤':'document','▥':'document','▧':'document','▱':'store','■':'box','◇':'tag','◆':'tag','♙':'people','♕':'trophy','♛':'trophy','★':'trophy','⚑':'flag','⚙':'gear','✉':'mail','⌕':'search','⌘':'hammer','◷':'clock','↻':'refresh','↗':'chart','↘':'chart','▲':'chart','▼':'chart','◎':'target','◉':'target','○':'target','●':'target','⊘':'alert','＋':'plus','←':'left','→':'right'};(root||document).querySelectorAll('span,i').forEach(function(el){var name=el.children.length?'':icons[el.textContent.trim()];if(name){el.classList.add('ui-glyph-icon');el.innerHTML=estateIcon(name)}})}
  var estateIconCache={};
  function estateIcon(name){return estateIconCache[name]||(estateIconCache[name]=estateIconUncached(name))}
