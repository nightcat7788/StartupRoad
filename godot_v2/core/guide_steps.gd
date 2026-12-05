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
