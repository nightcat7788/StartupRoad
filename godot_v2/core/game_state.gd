class_name GameState
extends RefCounted

const SAVE_VERSION: int = 1

var year: int = 1984
var month: int = 1
var turn_index: int = 0
var rng_seed: int = 19840101
var rng_state: int = 0

var company_name: String = "华德科技公司"
var protagonist_id: String = "speculator"
var protagonist_title: String = "南下商海实业客"

var cash: int = 100000
var debt: int = 0
var debt_monthly_rate: float = 0.0
var reputation: int = 14
var rd_bonus: float = 0.0
var sales_bonus: float = 0.0
var office_tier: int = 1 # 1=初创隔间 2=成长写字楼 3=现代总部

var next_project_id: int = 1
var next_product_id: int = 1
var next_order_id: int = 1

var owned_sites: Array = []
var staff: Array = []
var hired_talent_ids: Dictionary = {}
var agencies: Array = []
var active_projects: Array = []
var own_products: Array = []
var pending_orders: Array = []
var rivals: Array = []
var history: Array = []
var last_turn_events: Array = []
var last_month_summary: Dictionary = {}

var total_revenue: int = 0
var total_profit: int = 0
var bankrupt: bool = false


func date_string() -> String:
	return "%d年%02d月" % [year, month]


func era_label() -> String:
	if year < 1990:
		return "1984-1989 · 中关村电子一条街起步"
	if year < 1996:
		return "1990-1995 · 汉卡、软硬件与奔腾浪潮"
	if year < 2001:
		return "1996-2000 · 国产软件与互联网前夜"
	if year < 2011:
		return "2001-2010 · 互联网与宽带爆发"
	if year < 2020:
		return "2011-2019 · 移动互联与云端生态"
	return "2020-2026 · 智能算力与自主芯片"


func net_worth(data: DataLoader) -> int:
	var val: int = cash - debt
	for s in owned_sites:
		if String(s.get("mode", "rent")) == "owned":
			var lm: Dictionary = data.landmarks_by_id.get(int(s.get("landmark_id", -1)), {})
			val += int(lm.get("buy_price", 80000))
	for ag in agencies:
		val += int(ag.get("stock", 0)) * int(ag.get("cost_price", 0))
	for p in own_products:
		val += int(p.get("stock", 0)) * int(p.get("unit_cost", 0))
	return val


func to_dict() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"year": year,
		"month": month,
		"turn_index": turn_index,
		"rng_seed": rng_seed,
		"rng_state": rng_state,
		"company_name": company_name,
		"protagonist_id": protagonist_id,
		"protagonist_title": protagonist_title,
		"cash": cash,
		"debt": debt,
		"debt_monthly_rate": debt_monthly_rate,
		"reputation": reputation,
		"rd_bonus": rd_bonus,
		"sales_bonus": sales_bonus,
		"office_tier": office_tier,
		"next_project_id": next_project_id,
		"next_product_id": next_product_id,
		"next_order_id": next_order_id,
		"owned_sites": owned_sites.duplicate(true),
		"staff": staff.duplicate(true),
		"hired_talent_ids": hired_talent_ids.duplicate(true),
		"agencies": agencies.duplicate(true),
		"active_projects": active_projects.duplicate(true),
		"own_products": own_products.duplicate(true),
		"pending_orders": pending_orders.duplicate(true),
		"rivals": rivals.duplicate(true),
		"history": history.duplicate(true),
		"last_turn_events": last_turn_events.duplicate(true),
		"last_month_summary": last_month_summary.duplicate(true),
		"total_revenue": total_revenue,
		"total_profit": total_profit,
		"bankrupt": bankrupt,
	}


static func from_dict(d: Dictionary) -> GameState:
	var st: GameState = GameState.new()
	st.year = int(d.get("year", 1984))
	st.month = int(d.get("month", 1))
	st.turn_index = int(d.get("turn_index", 0))
	st.rng_seed = int(d.get("rng_seed", 19840101))
	st.rng_state = int(d.get("rng_state", 0))
	st.company_name = String(d.get("company_name", "华德科技公司"))
	st.protagonist_id = String(d.get("protagonist_id", "speculator"))
	st.protagonist_title = String(d.get("protagonist_title", "南下商海实业客"))
	st.cash = int(d.get("cash", 100000))
	st.debt = int(d.get("debt", 0))
	st.debt_monthly_rate = float(d.get("debt_monthly_rate", 0.0))
	st.reputation = int(d.get("reputation", 14))
	st.rd_bonus = float(d.get("rd_bonus", 0.0))
	st.sales_bonus = float(d.get("sales_bonus", 0.0))
	st.office_tier = int(d.get("office_tier", 1))
	st.next_project_id = int(d.get("next_project_id", 1))
	st.next_product_id = int(d.get("next_product_id", 1))
	st.next_order_id = int(d.get("next_order_id", 1))
	st.owned_sites = (d.get("owned_sites", []) as Array).duplicate(true)
	st.staff = (d.get("staff", []) as Array).duplicate(true)
	st.hired_talent_ids = (d.get("hired_talent_ids", {}) as Dictionary).duplicate(true)
	st.agencies = (d.get("agencies", []) as Array).duplicate(true)
	st.active_projects = (d.get("active_projects", []) as Array).duplicate(true)
	st.own_products = (d.get("own_products", []) as Array).duplicate(true)
	st.pending_orders = (d.get("pending_orders", []) as Array).duplicate(true)
	st.rivals = (d.get("rivals", []) as Array).duplicate(true)
	st.history = (d.get("history", []) as Array).duplicate(true)
	st.last_turn_events = (d.get("last_turn_events", []) as Array).duplicate(true)
	st.last_month_summary = (d.get("last_month_summary", {}) as Dictionary).duplicate(true)
	st.total_revenue = int(d.get("total_revenue", 0))
	st.total_profit = int(d.get("total_profit", 0))
	st.bankrupt = bool(d.get("bankrupt", false))
	return st


func save_to_file(path: String) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	return true


static func load_from_file(path: String) -> GameState:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		return GameState.from_dict(parsed)
	return null
