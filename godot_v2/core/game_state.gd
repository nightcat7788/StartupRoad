class_name GameState
extends RefCounted

const SAVE_VERSION: int = 2
const AUTOSAVE_PATH: String = "user://zgc_v2_autosave.json"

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
var temp_sales_boost: float = 0.0
var temp_sales_months: int = 0
var office_tier: int = 1

var next_project_id: int = 1
var next_product_id: int = 1
var next_order_id: int = 1
var next_lawsuit_id: int = 1
var next_rival_prod_id: int = 1
var next_generic_talent_id: int = 10001
var next_oem_id: int = 1

var owned_sites: Array = []
var staff: Array = []
var hired_talent_ids: Dictionary = {}
var agencies: Array = []
var active_projects: Array = []
var own_products: Array = []
var pending_orders: Array = []
var rivals: Array = []
var rival_products: Array = []
var rival_sites: Dictionary = {}
var category_markets: Dictionary = {}
var generic_candidates: Array = []
var pending_npc_event: Dictionary = {}
var npc_events_resolved: int = 0
var newspapers: Array = []
var newspaper_unread: bool = false
var oem_contracts: Array = []
var factory_used_this_month: int = 0
var outsource_used_this_month: int = 0
var total_oem_profit: int = 0
var last_debt_rep_year: int = 0
var spy_last_turn_by_op: Dictionary = {}
var category_max_version: Dictionary = {}
var history: Array = []
var last_turn_events: Array = []
var last_month_summary: Dictionary = {}

# V2 扩展：科创股市、IPO、商业间谍与法律诉讼、时代抉择事件、里程碑与终局
var stocks: Array = []
var stock_realized_profit: int = 0
var ipo_completed: bool = false
var ipo_valuation: int = 0

var legal_shield_active: bool = false
var intel_reports: Array = []
var active_lawsuits: Array = []
var poach_discount_ids: Dictionary = {}
var spy_ops_done: int = 0
var lawsuits_won: int = 0

var pending_era_event: Dictionary = {}
var triggered_event_ids: Dictionary = {}
var unlocked_features: Dictionary = {}
var achieved_milestones: Dictionary = {}
var annual_awards: Array = []

var total_revenue: int = 0
var total_profit: int = 0
var total_own_products_launched: int = 0
var peak_net_worth: int = 100000
var bankrupt: bool = false
var completed_43_years: bool = false

# Stage 3 (v2.3) 扩展：三部门设施、战略并购、卖场客流溢出统计
var office_facilities: Dictionary = {"lab": 0, "sales": 0, "mgmt": 0}
var acquired_rival_ids: Dictionary = {}
var ma_deals_done: int = 0
var last_store_overflow_pct: int = 0

# v2.5 深度优化扩展：自动续约开关、部门月度任务限流、收支归因明细与常规访客静默选项
var auto_renew_agencies: bool = false
var quiet_visitors: bool = false
var mission_used_turns: Dictionary = {}
var last_turn_breakdown: Dictionary = {}
# v2.6 DOS 自研专利对外授权版税合约池 & 企业创业编年史（大事记）
var active_patent_royalties: Array = []
var chronicle: Array = []


func add_chronicle(tag: String, text: String) -> void:
	var clean_t: String = text.strip_edges()
	if clean_t.is_empty():
		return
	var ds: String = date_string()
	if not chronicle.is_empty():
		var head: Dictionary = chronicle[0]
		if String(head.get("date", "")) == ds and String(head.get("text", "")) == clean_t:
			return
	chronicle.insert(0, {
		"date": ds,
		"year": year,
		"tag": tag,
		"text": clean_t,
	})
	if chronicle.size() > 60:
		chronicle.resize(60)


func date_string() -> String:
	return "%d年%02d月" % [year, month]


func era_label() -> String:
	if year < 1990:
		return "1984-1989 · 中关村电子一条街起步"
	if year < 1996:
		return "1990-1995 · 汉卡、软硬件与奔腾浪潮"
	if year < 2001:
		return "1996-2000 · 国产软件与互联网前夜"
	if year < 2008:
		return "2001-2007 · 宽带门户与网游爆发"
	if year < 2014:
		return "2008-2013 · 智能手机与移动互联"
	if year < 2020:
		return "2014-2019 · 云计算与自主生态"
	return "2020-2026 · 大模型与智能算力纪元"


func stock_portfolio_value() -> int:
	var total: float = 0.0
	for s in stocks:
		total += float(int(s.get("held_shares", 0))) * float(s.get("price", 0.0))
	return int(round(total))


func net_worth(data: DataLoader) -> int:
	var val: int = cash - debt + stock_portfolio_value()
	for s in owned_sites:
		var m_s: String = String(s.get("mode", "rent"))
		if m_s == "owned" or m_s == "land_only":
			var lm: Dictionary = data.landmarks_by_id.get(int(s.get("landmark_id", -1)), {})
			if lm.is_empty():
				val += 160000
			else:
				val += EstateSim.current_buy_price(lm, year)
				if m_s == "owned" and EstateSim.is_vacant_plot(lm):
					val += EstateSim.current_build_cost(lm, year)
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
		"temp_sales_boost": temp_sales_boost,
		"temp_sales_months": temp_sales_months,
		"office_tier": office_tier,
		"next_project_id": next_project_id,
		"next_product_id": next_product_id,
		"next_order_id": next_order_id,
		"next_lawsuit_id": next_lawsuit_id,
		"next_rival_prod_id": next_rival_prod_id,
		"next_generic_talent_id": next_generic_talent_id,
		"next_oem_id": next_oem_id,
		"owned_sites": owned_sites.duplicate(true),
		"staff": staff.duplicate(true),
		"hired_talent_ids": hired_talent_ids.duplicate(true),
		"agencies": agencies.duplicate(true),
		"active_projects": active_projects.duplicate(true),
		"own_products": own_products.duplicate(true),
		"pending_orders": pending_orders.duplicate(true),
		"rivals": rivals.duplicate(true),
		"rival_products": rival_products.duplicate(true),
		"rival_sites": rival_sites.duplicate(true),
		"category_markets": category_markets.duplicate(true),
		"generic_candidates": generic_candidates.duplicate(true),
		"pending_npc_event": pending_npc_event.duplicate(true),
		"npc_events_resolved": npc_events_resolved,
		"newspapers": newspapers.duplicate(true),
		"newspaper_unread": newspaper_unread,
		"oem_contracts": oem_contracts.duplicate(true),
		"factory_used_this_month": factory_used_this_month,
		"outsource_used_this_month": outsource_used_this_month,
		"total_oem_profit": total_oem_profit,
		"last_debt_rep_year": last_debt_rep_year,
		"spy_last_turn_by_op": spy_last_turn_by_op,
		"category_max_version": category_max_version,
		"history": history.duplicate(true),
		"last_turn_events": last_turn_events.duplicate(true),
		"last_month_summary": last_month_summary.duplicate(true),
		"stocks": stocks.duplicate(true),
		"stock_realized_profit": stock_realized_profit,
		"ipo_completed": ipo_completed,
		"ipo_valuation": ipo_valuation,
		"legal_shield_active": legal_shield_active,
		"intel_reports": intel_reports.duplicate(true),
		"active_lawsuits": active_lawsuits.duplicate(true),
		"poach_discount_ids": poach_discount_ids.duplicate(true),
		"spy_ops_done": spy_ops_done,
		"lawsuits_won": lawsuits_won,
		"pending_era_event": pending_era_event.duplicate(true),
		"triggered_event_ids": triggered_event_ids.duplicate(true),
		"unlocked_features": unlocked_features.duplicate(true),
		"achieved_milestones": achieved_milestones.duplicate(true),
		"annual_awards": annual_awards.duplicate(true),
		"total_revenue": total_revenue,
		"total_profit": total_profit,
		"total_own_products_launched": total_own_products_launched,
		"peak_net_worth": peak_net_worth,
		"bankrupt": bankrupt,
		"completed_43_years": completed_43_years,
		"office_facilities": office_facilities.duplicate(true),
		"acquired_rival_ids": acquired_rival_ids.duplicate(true),
		"ma_deals_done": ma_deals_done,
		"last_store_overflow_pct": last_store_overflow_pct,
		"auto_renew_agencies": auto_renew_agencies,
		"quiet_visitors": quiet_visitors,
		"mission_used_turns": mission_used_turns.duplicate(true),
		"last_turn_breakdown": last_turn_breakdown.duplicate(true),
		"active_patent_royalties": active_patent_royalties.duplicate(true),
		"chronicle": chronicle.duplicate(true),
	}


static func from_dict(d: Dictionary) -> GameState:
	var sv: int = int(d.get("save_version", 1))
	if sv > SAVE_VERSION:
		push_error("GameState: save_version %d is newer than supported version %d" % [sv, SAVE_VERSION])
		return null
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
	st.temp_sales_boost = float(d.get("temp_sales_boost", 0.0))
	st.temp_sales_months = int(d.get("temp_sales_months", 0))
	st.office_tier = int(d.get("office_tier", 1))
	st.next_project_id = int(d.get("next_project_id", 1))
	st.next_product_id = int(d.get("next_product_id", 1))
	st.next_order_id = int(d.get("next_order_id", 1))
	st.next_lawsuit_id = int(d.get("next_lawsuit_id", 1))
	st.next_rival_prod_id = int(d.get("next_rival_prod_id", 1))
	st.next_generic_talent_id = int(d.get("next_generic_talent_id", 10001))
	st.next_oem_id = int(d.get("next_oem_id", 1))
	st.owned_sites = (d.get("owned_sites", []) as Array).duplicate(true)
	st.staff = (d.get("staff", []) as Array).duplicate(true)
	st.hired_talent_ids = (d.get("hired_talent_ids", {}) as Dictionary).duplicate(true)
	st.agencies = (d.get("agencies", []) as Array).duplicate(true)
	st.active_projects = (d.get("active_projects", []) as Array).duplicate(true)
	st.own_products = (d.get("own_products", []) as Array).duplicate(true)
	st.pending_orders = (d.get("pending_orders", []) as Array).duplicate(true)
	st.rivals = (d.get("rivals", []) as Array).duplicate(true)
	st.rival_products = (d.get("rival_products", []) as Array).duplicate(true)
	st.rival_sites = (d.get("rival_sites", {}) as Dictionary).duplicate(true)
	st.category_markets = (d.get("category_markets", {}) as Dictionary).duplicate(true)
	st.generic_candidates = (d.get("generic_candidates", []) as Array).duplicate(true)
	st.pending_npc_event = (d.get("pending_npc_event", {}) as Dictionary).duplicate(true)
	st.npc_events_resolved = int(d.get("npc_events_resolved", 0))
	st.newspapers = (d.get("newspapers", []) as Array).duplicate(true)
	st.newspaper_unread = bool(d.get("newspaper_unread", false))
	st.oem_contracts = (d.get("oem_contracts", []) as Array).duplicate(true)
	st.factory_used_this_month = int(d.get("factory_used_this_month", 0))
	st.outsource_used_this_month = int(d.get("outsource_used_this_month", 0))
	st.total_oem_profit = int(d.get("total_oem_profit", 0))
	st.last_debt_rep_year = int(d.get("last_debt_rep_year", 0))
	var spy_raw: Variant = d.get("spy_last_turn_by_op", {})
	st.spy_last_turn_by_op = (spy_raw as Dictionary).duplicate(true) if spy_raw is Dictionary else {}
	var ver_raw: Variant = d.get("category_max_version", {})
	st.category_max_version = (ver_raw as Dictionary).duplicate(true) if ver_raw is Dictionary else {}
	st.history = (d.get("history", []) as Array).duplicate(true)
	st.last_turn_events = (d.get("last_turn_events", []) as Array).duplicate(true)
	st.last_month_summary = (d.get("last_month_summary", {}) as Dictionary).duplicate(true)
	st.stocks = (d.get("stocks", []) as Array).duplicate(true)
	st.stock_realized_profit = int(d.get("stock_realized_profit", 0))
	st.ipo_completed = bool(d.get("ipo_completed", false))
	st.ipo_valuation = int(d.get("ipo_valuation", 0))
	st.legal_shield_active = bool(d.get("legal_shield_active", false))
	st.intel_reports = (d.get("intel_reports", []) as Array).duplicate(true)
	st.active_lawsuits = (d.get("active_lawsuits", []) as Array).duplicate(true)
	st.poach_discount_ids = (d.get("poach_discount_ids", {}) as Dictionary).duplicate(true)
	st.spy_ops_done = int(d.get("spy_ops_done", 0))
	st.lawsuits_won = int(d.get("lawsuits_won", 0))
	st.pending_era_event = (d.get("pending_era_event", {}) as Dictionary).duplicate(true)
	st.triggered_event_ids = (d.get("triggered_event_ids", {}) as Dictionary).duplicate(true)
	st.unlocked_features = (d.get("unlocked_features", {}) as Dictionary).duplicate(true)
	st.achieved_milestones = (d.get("achieved_milestones", {}) as Dictionary).duplicate(true)
	st.annual_awards = (d.get("annual_awards", []) as Array).duplicate(true)
	st.total_revenue = int(d.get("total_revenue", 0))
	st.total_profit = int(d.get("total_profit", 0))
	st.total_own_products_launched = int(d.get("total_own_products_launched", st.own_products.size()))
	st.peak_net_worth = int(d.get("peak_net_worth", st.cash))
	st.bankrupt = bool(d.get("bankrupt", false))
	st.completed_43_years = bool(d.get("completed_43_years", false))
	var fac_raw: Variant = d.get("office_facilities", {"lab": 0, "sales": 0, "mgmt": 0})
	if fac_raw is Dictionary:
		var fd: Dictionary = fac_raw as Dictionary
		st.office_facilities = {
			"lab": clampi(int(fd.get("lab", 0)), 0, 3),
			"sales": clampi(int(fd.get("sales", 0)), 0, 6),
			"mgmt": clampi(int(fd.get("mgmt", 0)), 0, 3),
		}
	else:
		st.office_facilities = {"lab": 0, "sales": 0, "mgmt": 0}
	var acq_raw: Variant = d.get("acquired_rival_ids", {})
	st.acquired_rival_ids = (acq_raw as Dictionary).duplicate(true) if acq_raw is Dictionary else {}
	st.ma_deals_done = int(d.get("ma_deals_done", 0))
	st.last_store_overflow_pct = int(d.get("last_store_overflow_pct", 0))
	st.auto_renew_agencies = bool(d.get("auto_renew_agencies", false))
	st.quiet_visitors = bool(d.get("quiet_visitors", false))
	var mut_raw: Variant = d.get("mission_used_turns", {})
	st.mission_used_turns = (mut_raw as Dictionary).duplicate(true) if mut_raw is Dictionary else {}
	var ltb_raw: Variant = d.get("last_turn_breakdown", {})
	st.last_turn_breakdown = (ltb_raw as Dictionary).duplicate(true) if ltb_raw is Dictionary else {}
	var apr_raw: Variant = d.get("active_patent_royalties", [])
	st.active_patent_royalties = (apr_raw as Array).duplicate(true) if apr_raw is Array else []
	var chr_raw: Variant = d.get("chronicle", [])
	st.chronicle = (chr_raw as Array).duplicate(true) if chr_raw is Array else []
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
	var raw_txt: String = f.get_as_text()
	f.close()
	var json: JSON = JSON.new()
	if json.parse(raw_txt) == OK and json.data is Dictionary:
		return GameState.from_dict(json.data as Dictionary)
	return null


static func slot_meta(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"exists": false}
	var st: GameState = load_from_file(path)
	if st == null:
		return {"exists": false}
	return {
		"exists": true,
		"company_name": st.company_name,
		"date": st.date_string(),
		"cash": st.cash,
		"ipo": st.ipo_completed,
	}
