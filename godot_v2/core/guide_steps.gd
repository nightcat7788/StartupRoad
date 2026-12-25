class_name GuideSteps
extends RefCounted

# 开局起步引导的 4 个步骤定义（纯函数、无副作用，供 main.gd 引导卡与测试共用）
# 每步字段：key / done / label(做什么) / why(为什么) / then(做完会怎样) /
#           panel(目标面板 id) / panel_arg(面板参数) / goto(panel 或 map) / target_key(面板内高亮目标)

static func steps(state: GameState, data: DataLoader = null) -> Array:
	var research_open: bool = ProgressionSim.is_unlocked(state, "research")
	var syr: int = state.start_year if state.start_year > 0 else 1984
	var is_pure_rd: bool = state.challenge_mode == "pure_rd"
	var step2: Dictionary = {
		"key": "agency",
		"short_title": "签爆款",
		"done": state.agencies.size() >= 1 or state.own_products.size() >= 1 or state.total_revenue > 0,
		"label": "签 %d 年代理" % syr,
		"why": "首批要付进货款和授权费，销量取决于需求与库存",
		"then": "推进月份，在月报核对销量与毛利",
		"hint": "点击亮金描边「★ 签约+首进」锁定首月现金流",
		"panel": "market",
		"panel_arg": 2,
		"goto": "panel",
		"target_key": "sign_agency",
	}
	if is_pure_rd:
		step2 = {
			"key": "agency",
			"short_title": "立项目",
			"done": state.self_developed_product_count() > 0 or not state.active_projects.is_empty(),
			"label": "【纯自研】立项首款自主产品",
			"why": "纯自研挑战禁止外部代理，首款自研新品就是第一桶金",
			"then": "研发竣工后自动上架开卖，开启自研现金流",
			"hint": "进入研发中心选择低门槛软件赛道立即立项" if research_open else "先招一名研发员开启研发中心",
			"panel": "research" if research_open else "talent",
			"panel_arg": -1 if research_open else 1,
			"goto": "panel",
			"target_key": "start_project" if research_open else "hire_lab",
		}
	# 第 4 步：扩租地标或升级主店均算完成（D-10d 取证：升级主店是释放门店吞吐的主路径，3–13 个月回本）
	var site_upgraded: bool = false
	for s_site in state.owned_sites:
		if int(s_site.get("level", 1)) >= 2:
			site_upgraded = true
			break
	var result := [
		{
			"key": "hire",
			"short_title": "招人才",
			"done": state.staff.size() >= 1,
			"label": "招研发员",
			"why": "先招研发员，解锁研发中心" if is_pure_rd else "零员工也能卖代理货。先签代理赚差价，或先招研发员做新品",
			"then": "解锁研发中心入口；每月开始有工资支出",
			"hint": "点击亮金描边「★ 招入研发」顺带解锁研发中心",
			"panel": "talent",
			"panel_arg": 1,
			"goto": "panel",
			"target_key": "hire_lab",
		},
		step2,
		{
			"key": "project",
			"short_title": "立自研",
			"done": (state.active_projects.size() + state.own_products.size()) >= 1,
			"label": "立项首款自主研发软硬件新品" if research_open else "先招一名研发员以开启研发中心",
			"why": "自研需要时间和工资，先留出周转金",
			"then": "解锁自研产品定价与补货；研发进度按月推进",
			"hint": "选好赛道与三轴后点底栏「★ 立项启动研发」" if research_open else "先点击亮金描边「★ 招入研发」开启研发中心",
			"panel": "research" if research_open else "talent",
			"panel_arg": -1 if research_open else 1,
			"goto": "panel",
			"target_key": "start_project" if research_open else "hire_lab",
		},
		{
			"key": "site",
			"short_title": "扩卖场",
			"done": state.owned_sites.size() >= 2 or site_upgraded,
			"label": "扩租第 2 座地标楼，或升级现有卖场",
			"why": "上月客流溢出 %d%%，提高门店吞吐能接待更多顾客" % state.last_store_overflow_pct if state.last_store_overflow_pct > 0 else "目前没有客流溢出，门店吞吐足够时可先保留现金，点「看主线」暂缓扩店",
			"then": "扩店会增加固定开支，先核对租金和预计销量",
			"hint": "在抽屉里点「★ 租入卖场」扩充柜位，或升级现有主店",
			"panel": "landmark",
			"panel_arg": -1,
			"goto": "map",
			"target_key": "lease_site",
		},
	]
	if is_pure_rd:
		var project := OperationsSim.primary_project(state)
		var progress := int(project.get("progress", 0))
		result[2] = {
			"key": "project", "short_title": "推新品",
			"done": state.self_developed_product_count() > 0,
			"label": "推进月份，等首款自主产品上市（研发 %d%%）" % progress,
			"why": "立项后每月推进研发。检查研发人员和现金，别让工资耗尽周转金",
			"then": "上市后查看库存与定价，可在总裁看板申请自主品牌合约",
			"hint": "查看在研进度，关闭面板后推进月份",
			"panel": "research", "panel_arg": -1, "goto": "panel", "target_key": "",
		}
	# 已有商品时，缺货与客流超载要分开处理。连续两次溢出才提示扩店。
	var sustained := state.last_store_overflow_pct > 0 and state.history.size() >= 2 and int(state.history[-2].get("overflow_pct", 0)) > 0
	if not result[3].done and not sustained:
		var hints := MarketSim.stockout_hints(state, data, true)
		var scheduled := hints.values().count("")
		var empty := hints.size() - scheduled
		var stock := 0
		for product in state.own_products + state.agencies:
			if bool(product.get("obsolete", false)) or (product.has("pid") and MarketSim.agency_restock_closed(state, data, product)):
				continue
			stock += int(product.get("stock", 0))
		var why := "现有库存 %d 件。先看月结销量，连续两月客流溢出再考虑扩店" % stock
		if scheduled > 0:
			why = "%d 款预计在销售前自动补货，无需手动采购" % scheduled
		if empty > 0:
			why = "%d 款售罄待处理。查看货架上的补货提示" % empty
		result[3] = {
			"key": "site", "short_title": "查库存",
			"done": (stock > 0 or scheduled > 0) and empty == 0 and state.total_revenue > 0 and state.last_store_overflow_pct == 0,
			"label": "补充缺货" if empty > 0 else "核对库存",
			"why": why,
			"then": "预留工资和租金，推进月份查看零售实绩",
			"hint": "检查售罄商品的补货方式与可用资金" if empty > 0 else "核对在售商品后，推进月份查看销量",
			"panel": "market", "panel_arg": 0, "goto": "panel", "target_key": "check_stock",
		}
	return result


static func next_step(state: GameState, data: DataLoader = null) -> Dictionary:
	for st in steps(state, data):
		if not bool(st["done"]):
			return st
	return {}


static func done_count(state: GameState) -> int:
	var n: int = 0
	for st in steps(state):
		if bool(st["done"]):
			n += 1
	return n


# 四大时代贯穿式主线任务（每条均有替代路径；仅展示 unlock_year <= state.year 的已解锁章节）
static func era_quests(state: GameState, data: DataLoader = null) -> Array:
	var best_own_score: int = 0
	var has_mobile_cloud_own: bool = false
	var has_ai_cloud_own: bool = false
	for op in state.own_products:
		best_own_score = maxi(best_own_score, int(op.get("weighted_score", 0)))
		var cid: int = int(op.get("category_id", -1))
		if cid in [17, 18, 19]:
			has_mobile_cloud_own = true
		if cid in [19, 20]:
			has_ai_cloud_own = true
	var has_owned_tower: bool = false
	for s in state.owned_sites:
		if String(s.get("mode", "")) == "owned":
			has_owned_tower = true
			break
	var fac_sum: int = EstateSim.facility_level(state, "lab") + EstateSim.facility_level(state, "sales") + EstateSim.facility_level(state, "mgmt")
	var nw: int = state.net_worth(data) if data != null else state.cash
	var player_rank: int = int(RivalAiSim.company_rankings(state, data).get("player_rank", 99)) if data != null else 99
	var c_pc: bool = best_own_score >= 75 or (state.staff.size() >= 5 and state.distributors.size() >= 1)
	var c_net: bool = state.ipo_completed or (has_owned_tower and player_rank <= 10)
	var c_mob: bool = has_mobile_cloud_own or state.ma_deals_done >= 1 or state.stock_realized_profit >= 3000000
	var c_ai: bool = (has_ai_cloud_own and player_rank == 1) or (fac_sum >= 12 and nw >= 200000000)
	return [
		{
			"id": "q_pc_era",
			"v28_id": "era_1984_pc",
			"era_label": "1984–1992 · PC 创业时代",
			"unlock_year": 1984,
			"end_year": 1992,
			"title": "PC 时代立足",
			"honor_title": "中关村第一代硬核创客",
			"goal_text": "自研评分 ≥75，或招募 ≥5 人并签下首家分销商",
			"then": "获得「中关村第一代硬核创客」称号与声望 +2",
			"done": state.completed_era_quests.has("q_pc_era") or state.completed_era_quests.has("era_1984_pc") or c_pc,
			"completed_date": String(state.completed_era_quests.get("q_pc_era", state.completed_era_quests.get("era_1984_pc", ""))),
			"reward_rep": 2,
			"panel": "research",
			"panel_arg": -1,
			"goto": "panel",
		},
		{
			"id": "q_net_era",
			"v28_id": "era_1993_web",
			"era_label": "1993–2000 · 互联网浪潮",
			"unlock_year": 1993,
			"end_year": 2000,
			"title": "资本与地标突围",
			"honor_title": "中关村上市新锐",
			"goal_text": "完成公司 IPO 上市，或买断地标且净资产进全村前 10",
			"then": "获得「中关村上市新锐」称号与声望 +2",
			"done": state.completed_era_quests.has("q_net_era") or state.completed_era_quests.has("era_1993_web") or c_net,
			"completed_date": String(state.completed_era_quests.get("q_net_era", state.completed_era_quests.get("era_1993_web", ""))),
			"reward_rep": 2,
			"panel": "stocks",
			"panel_arg": -1,
			"goto": "panel",
		},
		{
			"id": "q_mobile_era",
			"v28_id": "era_2001_mobile",
			"era_label": "2001–2012 · 移动与云时代",
			"unlock_year": 2001,
			"end_year": 2012,
			"title": "生态并购扩张",
			"honor_title": "移动互联生态巨头",
			"goal_text": "自研互联/移动/云产品，或并购 1 家友商，或炒股净赚 ¥300 万",
			"then": "获得「移动互联生态巨头」称号与声望 +2",
			"done": state.completed_era_quests.has("q_mobile_era") or state.completed_era_quests.has("era_2001_mobile") or c_mob,
			"completed_date": String(state.completed_era_quests.get("q_mobile_era", state.completed_era_quests.get("era_2001_mobile", ""))),
			"reward_rep": 2,
			"panel": "research",
			"panel_arg": -1,
			"goto": "panel",
		},
		{
			"id": "q_ai_era",
			"v28_id": "era_2013_ai",
			"era_label": "2013–2026 · AI 算力纪元",
			"unlock_year": 2013,
			"end_year": 2026,
			"title": "登顶全球智算高地",
			"honor_title": "中关村四十三载传奇宗师",
			"goal_text": "自研云/AI 旗舰并登顶第 1，或三部门设施满 12 级且净资产 ≥ ¥2 亿",
			"then": "获得「中关村四十三载传奇宗师」称号与声望 +2",
			"done": state.completed_era_quests.has("q_ai_era") or state.completed_era_quests.has("era_2013_ai") or c_ai,
			"completed_date": String(state.completed_era_quests.get("q_ai_era", state.completed_era_quests.get("era_2013_ai", ""))),
			"reward_rep": 2,
			"panel": "rivalry",
			"panel_arg": -1,
			"goto": "panel",
		},
	]


static func active_era_quest(state: GameState, data: DataLoader = null) -> Dictionary:
	for q in era_quests(state, data):
		if state.start_year > int(q.get("end_year", 2026)):
			continue
		var qid: String = String(q["id"])
		var vid: String = String(q.get("v28_id", ""))
		if int(q["unlock_year"]) <= state.year and not state.completed_era_quests.has(qid) and (vid.is_empty() or not state.completed_era_quests.has(vid)):
			return q
	return {}


static func era_quests_done_count(state: GameState) -> int:
	if state == null:
		return 0
	var pairs: Array = [
		["q_pc_era", "era_1984_pc"],
		["q_net_era", "era_1993_web"],
		["q_mobile_era", "era_2001_mobile"],
		["q_ai_era", "era_2013_ai"],
	]
	var known: Dictionary = {}
	var cnt: int = 0
	for pair in pairs:
		var p_arr: Array = pair as Array
		var k0: String = String(p_arr[0])
		var k1: String = String(p_arr[1])
		known[k0] = true
		known[k1] = true
		if state.completed_era_quests.has(k0) or state.completed_era_quests.has(k1):
			cnt += 1
	for raw_k in state.completed_era_quests.keys():
		var ks: String = String(raw_k)
		if not known.has(ks):
			cnt += 1
	return cnt
