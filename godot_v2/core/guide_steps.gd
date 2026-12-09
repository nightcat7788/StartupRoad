class_name GuideSteps
extends RefCounted

# 开局起步引导的 4 个步骤定义（纯函数、无副作用，供 main.gd 引导卡与测试共用）
# 每步字段：key / done / label(做什么) / why(为什么) / then(做完会怎样) /
#           panel(目标面板 id) / panel_arg(面板参数) / goto(panel 或 map) / target_key(面板内高亮目标)

static func steps(state: GameState) -> Array:
	var research_open: bool = ProgressionSim.is_unlocked(state, "research")
	return [
		{
			"key": "hire",
			"done": state.staff.size() >= 1,
			"label": "招募首位研发/销售人才",
			"why": "没有员工就没有产出；招研发员会顺带开启【研发中心】",
			"then": "解锁研发中心入口；每月开始有工资支出",
			"panel": "talent",
			"panel_arg": 1,
			"goto": "panel",
			"target_key": "hire_lab",
		},
		{
			"key": "agency",
			"done": state.agencies.size() >= 1 or state.own_products.size() >= 1 or state.total_revenue > 0,
			"label": "去卖场签约首款 1984 代理爆款",
			"why": "代理是低风险现金流：先卖别人的货攒第一桶金",
			"then": "解锁月度回款；招标订单开始出现",
			"panel": "market",
			"panel_arg": 2,
			"goto": "panel",
			"target_key": "sign_agency",
		},
		{
			"key": "project",
			"done": (state.active_projects.size() + state.own_products.size()) >= 1,
			"label": "立项首款自主研发软硬件新品" if research_open else "先招一名研发员以开启研发中心",
			"why": "自研才有高毛利与声望，是长期主力",
			"then": "解锁自研产品定价与补货；研发进度按月推进",
			"panel": "research" if research_open else "talent",
			"panel_arg": -1 if research_open else 1,
			"goto": "panel",
			"target_key": "start_project" if research_open else "hire_lab",
		},
		{
			"key": "site",
			"done": state.owned_sites.size() >= 2,
			"label": "在中关村大地图扩租第 2 座地标楼",
			"why": "多一处场地 = 多 2 个代理货架位，或多 1 个研发并行槽",
			"then": "解锁代理位/研发槽位上限提升",
			"panel": "landmark",
			"panel_arg": -1,
			"goto": "map",
			"target_key": "lease_site",
		},
	]


static func next_step(state: GameState) -> Dictionary:
	for st in steps(state):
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
			"era_label": "1984–1992 · PC 创业时代",
			"unlock_year": 1984,
			"title": "PC 时代立足",
			"honor_title": "中关村第一代硬核创客",
			"goal_text": "自研评分 ≥75，或招募 ≥5 人并签下首家分销商",
			"then": "获得「中关村第一代硬核创客」称号与声望 +2",
			"done": state.completed_era_quests.has("q_pc_era") or c_pc,
			"completed_date": String(state.completed_era_quests.get("q_pc_era", "")),
			"reward_rep": 2,
			"panel": "research",
			"panel_arg": -1,
			"goto": "panel",
		},
		{
			"id": "q_net_era",
			"era_label": "1993–2000 · 互联网浪潮",
			"unlock_year": 1993,
			"title": "资本与地标突围",
			"honor_title": "中关村上市新锐",
			"goal_text": "完成公司 IPO 上市，或买断地标且净资产进全村前 10",
			"then": "获得「中关村上市新锐」称号与声望 +2",
			"done": state.completed_era_quests.has("q_net_era") or c_net,
			"completed_date": String(state.completed_era_quests.get("q_net_era", "")),
			"reward_rep": 2,
			"panel": "stocks",
			"panel_arg": -1,
			"goto": "panel",
		},
		{
			"id": "q_mobile_era",
			"era_label": "2001–2012 · 移动与云时代",
			"unlock_year": 2001,
			"title": "生态并购扩张",
			"honor_title": "移动互联生态巨头",
			"goal_text": "自研互联/移动/云产品，或并购 1 家友商，或炒股净赚 ¥300 万",
			"then": "获得「移动互联生态巨头」称号与声望 +2",
			"done": state.completed_era_quests.has("q_mobile_era") or c_mob,
			"completed_date": String(state.completed_era_quests.get("q_mobile_era", "")),
			"reward_rep": 2,
			"panel": "research",
			"panel_arg": -1,
			"goto": "panel",
		},
		{
			"id": "q_ai_era",
			"era_label": "2013–2026 · AI 算力纪元",
			"unlock_year": 2013,
			"title": "登顶全球智算高地",
			"honor_title": "中关村四十载传奇宗师",
			"goal_text": "自研云/AI 旗舰并登顶第 1，或三部门设施满 12 级且净资产 ≥ ¥2 亿",
			"then": "获得「中关村四十载传奇宗师」称号与声望 +2",
			"done": state.completed_era_quests.has("q_ai_era") or c_ai,
			"completed_date": String(state.completed_era_quests.get("q_ai_era", "")),
			"reward_rep": 2,
			"panel": "rivalry",
			"panel_arg": -1,
			"goto": "panel",
		},
	]


static func active_era_quest(state: GameState, data: DataLoader = null) -> Dictionary:
	for q in era_quests(state, data):
		if int(q["unlock_year"]) <= state.year and not state.completed_era_quests.has(String(q["id"])):
			return q
	return {}


static func era_quests_done_count(state: GameState) -> int:
	return state.completed_era_quests.size()
