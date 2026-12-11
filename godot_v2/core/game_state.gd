class_name GameState
extends RefCounted

const SAVE_VERSION: int = 2
const RD_BONUS_CAP: float = 0.45
const AUTOSAVE_PATH: String = "user://zgc_v2_autosave.json"
const AUTOSAVE_BACKUP_PATH: String = "user://zgc_v2_autosave_prev.json"

var year: int = 1984
var month: int = 1
var turn_index: int = 0
var rng_seed: int = 19840101

var company_name: String = "华德科技公司"
var protagonist_id: String = "speculator"
var protagonist_title: String = "南下商海实业客"

var cash: int = 100000
var debt: int = 0
var debt_monthly_rate: float = 0.0
var reputation: int = 14
# 声望唯一写入口是 add_reputation()（扣减同样走它），禁止各模块自行 mini(100, rep+N)。
# 实测旧写法月均供给 3.6 点、全程约 1900 点，而声望空间只有 100 → 25 个月即封顶，
# 此后 93% 的月份声望失去决策意义；且 18 个声望门槛全部在 1984—1986 年内解开。
# 现改为分段递减折算：低声望段 100% 速率（早期解锁节奏不变），越高越慢，
# 不足 1 点的折算结果进 rep_progress 小数池跨月结转（不被整数截断丢弃）。
# 高位段配合 turn_engine 既有的「>84 每 3 月自然衰减」形成拉锯，
# 使声望在 43 年全程持续爬升、永不封顶，高位需要持续公关投入才能守住。
var rep_progress: float = 0.0
# 最近一次 add_reputation 的净生效增量（含小数），仅供事后文案读取，不入存档。
# 多数调用点是「先加声望、再拼 msg」，用它可避免在 40 处改造局部变量结构。
var rep_last_delta: float = 0.0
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
# 外部代工厂按厂分账的月度接单量（键=代工厂 id，值=本月该厂已接单台数）。
# 与 outsource_used_this_month（共享总池）并存：前者决定"这家厂还能接多少"，后者决定"外协总产能上限"。
var outsource_used_by_foundry: Dictionary = {}
var total_oem_profit: int = 0
var last_debt_rep_year: int = 0
var debt_cycle_peak: int = 0
var spy_last_turn_by_op: Dictionary = {}
var category_max_version: Dictionary = {}
var history: Array = []
var last_month_summary: Dictionary = {}

# V2 扩展：科创股市、IPO、商业间谍与法律诉讼、时代抉择事件、里程碑与终局
var stocks: Array = []
var stock_realized_profit: int = 0
var ipo_completed: bool = false
var ipo_valuation: int = 0
var ipo_year: int = 0

var legal_shield_active: bool = false
var intel_reports: Array = []
var active_lawsuits: Array = []
var poach_discount_ids: Dictionary = {}
var poach_talks: Dictionary = {}
var spy_ops_done: int = 0
var lawsuits_won: int = 0

var pending_era_event: Dictionary = {}
var triggered_event_ids: Dictionary = {}
var unlocked_features: Dictionary = {}
var achieved_milestones: Dictionary = {}
var completed_era_quests: Dictionary = {}
var annual_awards: Array = []

var total_revenue: int = 0
var total_patent_income: int = 0
var total_own_products_launched: int = 0
var total_premium_products: int = 0
var peak_net_worth: int = 100000
var bankrupt: bool = false
var completed_43_years: bool = false
var hof_recorded: bool = false
var leased_rep_awarded: Dictionary = {}

# Stage 3 (v2.3) 扩展：三部门设施、战略并购、卖场客流溢出统计
var office_facilities: Dictionary = {"lab": 0, "sales": 0, "mgmt": 0}
var acquired_rival_ids: Dictionary = {}
var ma_deals_done: int = 0
var last_store_overflow_pct: int = 0
# 上月门店总负载（各产品 raw 销量 × 渠道 store_load_ratio 之和）与门店容量，
# 供 UI 推演「升级渠道后溢出可降多少」。运行时派生，不入存档（同 last_store_overflow_pct 语义）。
var last_store_load: int = 0
var last_store_cap: int = 0

# v2.5 深度优化扩展：自动续约开关、部门月度任务限流、收支归因明细与常规访客静默选项
var auto_renew_agencies: bool = false
var auto_restock_enabled: bool = false
# v2.9 分级托管策略：0=全手动 / 1=自动补货 / 2=供销托管(补货+订单) / 3=全托管(补货+订单+续约+加薪稳忠)
var auto_ops_mode: int = 0
var quiet_visitors: bool = false
var rd_tech_platforms: Array = []
var mission_used_turns: Dictionary = {}
var last_turn_breakdown: Dictionary = {}
# v2.6 DOS 自研专利对外授权版税合约池 & 企业创业编年史（大事记）& DOS 展销订货会冷却
var active_patent_royalties: Array = []
var chronicle: Array = []
var last_expo_turn: int = -99
var company_ad_tier: int = 0
var company_ad_slogan: String = ""
# v2.6.2 统一月账：期初现金（上次结算后）与本月实时分类账（覆盖推进前手动 + 推进中自动交易）
var month_cash_open: int = 100000
var month_ledger: Dictionary = {}
# v2.6.3 双向代理商扩展：下游自研分销代理商网络 + 返利政策（0=标准10% / 1=重赏冲量16% / 2=严格控价6%）
var distributors: Array = []
var distributor_policy: int = 0
var vendor_sales_history: Dictionary = {}
# D8-a 扫档参数：第 3 栋起的年化持有率；运行期配置，不入存档，默认 1.4%。
var holding_high_annual_rate: float = 0.014


static func new_month_ledger() -> Dictionary:
	return {
		"sales_revenue": 0,
		"sales_cogs": 0,
		"other_operating_rev": 0,
		# 日常经营费用（与主营无关但属经常性支出）：签约金/猎头/培训/团建/公关/间谍/律师费/峰会等。
		# 单列一桶而非塞进 other_operating_rev —— 后者会被 stock_sim 拿去算 op_prof 推动股价，
		# 混入费用会凭空抬高估值。
		"operating_expense": 0,
		# 偶发非经营损益（净额，可正可负）：诉讼获赔/赔款、间谍反获赔偿、年度峰会奖金、事件赞助等。
		# 刻意不进 other_operating_rev（同上，会抬高估值），也不留在 other_cash_net 里当垃圾桶。
		"non_operating": 0,
		"inventory_purchase": 0,
		"investing_in": 0,
		"investing_out": 0,
		"financing_in": 0,
		"financing_out": 0,
	}


func reset_month_ledger() -> void:
	month_cash_open = cash
	month_ledger = new_month_ledger()


func record_ledger(bucket: String, amount: int) -> void:
	if amount == 0:
		return
	if month_ledger.is_empty():
		month_ledger = new_month_ledger()
	month_ledger[bucket] = int(month_ledger.get(bucket, 0)) + amount


func add_debt(amount: int, monthly_rate: float) -> void:
	if amount <= 0:
		return
	var old_d: int = debt
	var old_r: float = debt_monthly_rate
	debt = old_d + amount
	debt_cycle_peak = maxi(debt_cycle_peak, debt)
	if old_d > 0 and old_r > 0.0001:
		debt_monthly_rate = (float(old_d) * old_r + float(amount) * monthly_rate) / float(debt)
	else:
		debt_monthly_rate = monthly_rate


static func item_stock_cost(item: Dictionary, is_agency: bool) -> int:
	if item.has("stock_cost"):
		return maxi(0, int(item["stock_cost"]))
	var qty: int = maxi(0, int(item.get("stock", 0)))
	var unit_c: int = maxi(0, int(item.get("cost_price" if is_agency else "unit_cost", 0)))
	return qty * unit_c


static func add_stock_with_cost(item: Dictionary, is_agency: bool, qty: int, paid_cost: int) -> void:
	var add_q: int = maxi(0, qty)
	var cur_q: int = maxi(0, int(item.get("stock", 0)))
	var cur_c: int = item_stock_cost(item, is_agency)
	item["stock"] = cur_q + add_q
	item["stock_cost"] = maxi(0, cur_c + maxi(0, paid_cost))


static func consume_stock_cost(item: Dictionary, is_agency: bool, qty: int) -> int:
	var cur_q: int = maxi(0, int(item.get("stock", 0)))
	var cur_c: int = item_stock_cost(item, is_agency)
	var take: int = mini(cur_q, maxi(0, qty))
	if take <= 0:
		return 0
	var cogs: int = cur_c if take >= cur_q else int(round(float(cur_c) * float(take) / float(cur_q)))
	cogs = clampi(cogs, 0, cur_c)
	item["stock"] = cur_q - take
	item["stock_cost"] = cur_c - cogs
	return cogs


func total_inventory_cost() -> int:
	var tot: int = 0
	for ag in agencies:
		tot += item_stock_cost(ag, true)
	for p in own_products:
		tot += item_stock_cost(p, false)
	return tot


func asset_breakdown(data: DataLoader) -> Dictionary:
	var stock_v: int = stock_portfolio_value()
	var estate_v: int = 0
	for s in owned_sites:
		var m_s: String = String(s.get("mode", "rent"))
		if m_s == "owned" or m_s == "land_only" or m_s == "constructing":
			var lm: Dictionary = data.landmarks_by_id.get(int(s.get("landmark_id", -1)), {}) if data != null else {}
			estate_v += EstateSim.site_market_value(lm, m_s, year)
	var inv_v: int = total_inventory_cost()
	var nw: int = cash - debt + stock_v + estate_v + inv_v
	return {
		"cash": cash,
		"debt": debt,
		"stock_value": stock_v,
		"estate_value": estate_v,
		"inventory_cost": inv_v,
		"net_worth": nw,
	}


func add_reputation(delta: int) -> int:
	# 声望唯一写入口（增益与扣减都走这里），返回实际生效的整数点数供调用方生成准确文案。
	# 实测名义供给约 3.68 点/月、全程约 1900 点，而声望空间只有 100：
	# 旧写法 25 个月即封顶，此后 93% 的月份声望失去决策意义，18 个门槛全部在 1984—1986 年内解开。
	# 现按当前声望分段折算（rep_gain_rate），不足 1 点的部分进 rep_progress 小数池跨月结转。
	# rep_last_delta 记录本次净生效增量（含小数），供事后文案用 fmt_rep_delta() 显示实际值。
	rep_last_delta = 0.0
	if delta == 0:
		return 0
	var before: int = reputation
	var pool_before: float = rep_progress
	var target: float = _scaled_rep_delta(float(delta), before)
	if target == 0.0:
		return 0
	rep_progress += target
	var whole: int = int(floor(rep_progress))
	if whole == 0:
		rep_last_delta = target
		return 0
	rep_progress -= float(whole)
	reputation = clampi(before + whole, 0, 100)
	rep_last_delta = float(reputation - before) + (rep_progress - pool_before)
	return reputation - before


func rep_value() -> float:
	# 供界面显示的精确声望（整数部分 + 小数池）。门槛判定仍一律用整数 reputation。
	return float(reputation) + rep_progress


func fmt_rep() -> String:
	var v: float = rep_value()
	if is_equal_approx(v, roundf(v)):
		return "%d" % int(roundf(v))
	return "%.1f" % v


static func fmt_rep_delta(d: float) -> String:
	# 把净生效增量格式化成文案片段：整数显示 "+3"，小数显示 "+0.2"。
	# 非零但不足 0.05 的增量至少显示 0.1，避免玩家看到「+0」误以为功能失效。
	if is_zero_approx(d):
		return "+0"
	var r: float = roundf(d * 10.0) / 10.0
	if is_zero_approx(r):
		r = 0.1 if d > 0.0 else -0.1
	var sign_s: String = "+" if r > 0.0 else "-"
	var a: float = absf(r)
	if is_equal_approx(a, roundf(a)):
		return "%s%d" % [sign_s, int(roundf(a))]
	return "%s%.1f" % [sign_s, a]


static func rep_gain_rate(rep: int) -> float:
	# 增益折算率（仅对增益生效，扣减按原值扣，见 _scaled_rep_delta）。
	# 30 以下 100%：1984—1986 的入门门槛与早期手感完全不变。
	# 30—85 逐段收紧，实测使声望在 43 年内持续爬升、直到 2024 年前后才接近满值。
	# 系数经两轮校准：过松（0.060/0.050/0.042）会让封顶提前到 2016 年，
	# 过紧（0.048/0.036/0.028）会在 1999—2015 出现每年仅 +1 的平台期，当前取值介于两者之间。
	# 85 以上与 turn_engine 既有的「>84 每 3 月自然衰减」形成拉锯：
	# 高位声望需要持续公关投入（新品/获奖/里程碑）才能守住，不再是拿到即永久的满值。
	if rep < 30:
		return 1.0
	if rep < 40:
		return 0.10
	if rep < 50:
		return 0.068
	if rep < 60:
		return 0.052
	if rep < 70:
		return 0.041
	if rep < 80:
		return 0.033
	if rep < 85:
		return 0.034
	return 0.09


static func _scaled_rep_delta(delta: float, rep: int) -> float:
	return delta * rep_gain_rate(rep) if delta > 0.0 else delta


func record_premium_threshold_crossing(old_score: int, new_score: int) -> void:
	# 精品不仅来自首发：后续精装、维护补丁与员工优化首次跨过 80 分也应计入历史。
	if old_score < 80 and new_score >= 80:
		total_premium_products += 1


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


func set_auto_ops_mode(mode: int) -> void:
	auto_ops_mode = clampi(mode, 0, 3)
	auto_restock_enabled = auto_ops_mode >= 1
	auto_renew_agencies = auto_ops_mode >= 3


func auto_restock_active() -> bool:
	return auto_restock_enabled or auto_ops_mode >= 1


func auto_orders_active() -> bool:
	return auto_ops_mode >= 2


func auto_renew_active() -> bool:
	return auto_renew_agencies or auto_ops_mode >= 3


func auto_raise_active() -> bool:
	return auto_ops_mode >= 3


func date_string() -> String:
	return "%d年%02d月" % [year, month]


func era_label() -> String:
	if year < 1990:
		return "1984-1989 · 中关村电子一条街起步"
	if year < 1996:
		return "1990-1995 · 汉卡、软硬件与微机浪潮"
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
	return int(asset_breakdown(data)["net_worth"])


func to_dict() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"year": year,
		"month": month,
		"turn_index": turn_index,
		"rng_seed": rng_seed,
		"company_name": company_name,
		"protagonist_id": protagonist_id,
		"protagonist_title": protagonist_title,
		"cash": cash,
		"debt": debt,
		"debt_monthly_rate": debt_monthly_rate,
		"reputation": reputation,
		"rep_progress": rep_progress,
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
		"outsource_used_by_foundry": outsource_used_by_foundry.duplicate(true),
		"total_oem_profit": total_oem_profit,
		"last_debt_rep_year": last_debt_rep_year,
		"debt_cycle_peak": debt_cycle_peak,
		"spy_last_turn_by_op": spy_last_turn_by_op.duplicate(true),
		"category_max_version": category_max_version.duplicate(true),
		"history": history.duplicate(true),
		"last_month_summary": last_month_summary.duplicate(true),
		"stocks": stocks.duplicate(true),
		"stock_realized_profit": stock_realized_profit,
		"ipo_completed": ipo_completed,
		"ipo_valuation": ipo_valuation,
		"ipo_year": ipo_year,
		"legal_shield_active": legal_shield_active,
		"intel_reports": intel_reports.duplicate(true),
		"active_lawsuits": active_lawsuits.duplicate(true),
		"poach_discount_ids": poach_discount_ids.duplicate(true),
		"poach_talks": poach_talks.duplicate(true),
		"spy_ops_done": spy_ops_done,
		"lawsuits_won": lawsuits_won,
		"pending_era_event": pending_era_event.duplicate(true),
		"triggered_event_ids": triggered_event_ids.duplicate(true),
		"unlocked_features": unlocked_features.duplicate(true),
		"achieved_milestones": achieved_milestones.duplicate(true),
		"completed_era_quests": completed_era_quests.duplicate(true),
		"annual_awards": annual_awards.duplicate(true),
		"total_revenue": total_revenue,
		"total_patent_income": total_patent_income,
		"total_own_products_launched": total_own_products_launched,
		"total_premium_products": total_premium_products,
		"peak_net_worth": peak_net_worth,
		"bankrupt": bankrupt,
		"completed_43_years": completed_43_years,
		"hof_recorded": hof_recorded,
		"leased_rep_awarded": leased_rep_awarded.duplicate(true),
		"office_facilities": office_facilities.duplicate(true),
		"acquired_rival_ids": acquired_rival_ids.duplicate(true),
		"ma_deals_done": ma_deals_done,
		"last_store_overflow_pct": last_store_overflow_pct,
		"auto_renew_agencies": auto_renew_agencies,
		"auto_restock_enabled": auto_restock_enabled,
		"auto_ops_mode": auto_ops_mode,
		"quiet_visitors": quiet_visitors,
		"rd_tech_platforms": rd_tech_platforms.duplicate(),
		"mission_used_turns": mission_used_turns.duplicate(true),
		"last_turn_breakdown": last_turn_breakdown.duplicate(true),
		"active_patent_royalties": active_patent_royalties.duplicate(true),
		"chronicle": chronicle.duplicate(true),
		"last_expo_turn": last_expo_turn,
		"company_ad_tier": company_ad_tier,
		"company_ad_slogan": company_ad_slogan,
		"month_cash_open": month_cash_open,
		"month_ledger": month_ledger.duplicate(true),
		"distributors": distributors.duplicate(true),
		"distributor_policy": distributor_policy,
		"vendor_sales_history": vendor_sales_history.duplicate(true),
	}


static func _dup_arr(d: Dictionary, key: String) -> Array:
	var raw: Variant = d.get(key, [])
	return (raw as Array).duplicate(true) if raw is Array else []


static func _dup_dict(d: Dictionary, key: String) -> Dictionary:
	var raw: Variant = d.get(key, {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


static func from_dict(d: Dictionary) -> GameState:
	var sv: int = int(d.get("save_version", 1))
	if sv > SAVE_VERSION:
		push_warning("GameState: save_version %d is newer than supported version %d" % [sv, SAVE_VERSION])
		return null
	var st: GameState = GameState.new()
	st.year = int(d.get("year", 1984))
	st.month = int(d.get("month", 1))
	st.turn_index = int(d.get("turn_index", 0))
	st.rng_seed = int(d.get("rng_seed", 19840101))
	st.company_name = String(d.get("company_name", "华德科技公司"))
	st.protagonist_id = String(d.get("protagonist_id", "speculator"))
	st.protagonist_title = String(d.get("protagonist_title", "南下商海实业客"))
	st.cash = int(d.get("cash", 100000))
	st.debt = int(d.get("debt", 0))
	st.debt_monthly_rate = float(d.get("debt_monthly_rate", 0.0))
	st.reputation = int(d.get("reputation", 14))
	# 旧存档无 rep_progress：按 0 处理（不足 1 点的折算余额丢失，不影响既有声望值）
	st.rep_progress = clampf(float(d.get("rep_progress", 0.0)), 0.0, 0.999)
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
	st.owned_sites = _dup_arr(d, "owned_sites")
	st.staff = _dup_arr(d, "staff")
	st.hired_talent_ids = _dup_dict(d, "hired_talent_ids")
	st.agencies = _dup_arr(d, "agencies")
	st.active_projects = _dup_arr(d, "active_projects")
	st.own_products = _dup_arr(d, "own_products")
	st.pending_orders = _dup_arr(d, "pending_orders")
	st.rivals = _dup_arr(d, "rivals")
	st.rival_products = _dup_arr(d, "rival_products")
	st.rival_sites = _dup_dict(d, "rival_sites")
	st.category_markets = _dup_dict(d, "category_markets")
	st.generic_candidates = _dup_arr(d, "generic_candidates")
	st.pending_npc_event = _dup_dict(d, "pending_npc_event")
	st.npc_events_resolved = int(d.get("npc_events_resolved", 0))
	st.newspapers = _dup_arr(d, "newspapers")
	st.newspaper_unread = bool(d.get("newspaper_unread", false))
	st.oem_contracts = _dup_arr(d, "oem_contracts")
	st.factory_used_this_month = int(d.get("factory_used_this_month", 0))
	st.outsource_used_this_month = int(d.get("outsource_used_this_month", 0))
	# 旧存档无按厂分账字段时按空账本迁移（缺失的厂视为本月零接单）
	var obf_raw: Variant = d.get("outsource_used_by_foundry", {})
	st.outsource_used_by_foundry = _dup_dict(d, "outsource_used_by_foundry") if (obf_raw is Dictionary) else {}
	st.total_oem_profit = int(d.get("total_oem_profit", 0))
	st.last_debt_rep_year = int(d.get("last_debt_rep_year", 0))
	st.debt_cycle_peak = maxi(st.debt, int(d.get("debt_cycle_peak", st.debt)))
	st.spy_last_turn_by_op = _dup_dict(d, "spy_last_turn_by_op")
	st.category_max_version = _dup_dict(d, "category_max_version")
	st.history = _dup_arr(d, "history")
	st.last_month_summary = _dup_dict(d, "last_month_summary")
	st.stocks = _dup_arr(d, "stocks")
	st.stock_realized_profit = int(d.get("stock_realized_profit", 0))
	st.ipo_completed = bool(d.get("ipo_completed", false))
	st.ipo_valuation = int(d.get("ipo_valuation", 0))
	st.ipo_year = int(d.get("ipo_year", 0))
	st.legal_shield_active = bool(d.get("legal_shield_active", false))
	st.intel_reports = _dup_arr(d, "intel_reports")
	st.active_lawsuits = _dup_arr(d, "active_lawsuits")
	st.poach_discount_ids = _dup_dict(d, "poach_discount_ids")
	st.poach_talks = _dup_dict(d, "poach_talks")
	st.spy_ops_done = int(d.get("spy_ops_done", 0))
	st.lawsuits_won = int(d.get("lawsuits_won", 0))
	st.pending_era_event = _dup_dict(d, "pending_era_event")
	st.triggered_event_ids = _dup_dict(d, "triggered_event_ids")
	st.unlocked_features = _dup_dict(d, "unlocked_features")
	st.achieved_milestones = _dup_dict(d, "achieved_milestones")
	st.completed_era_quests = _dup_dict(d, "completed_era_quests")
	st.annual_awards = _dup_arr(d, "annual_awards")
	st.total_revenue = int(d.get("total_revenue", 0))
	var pat_sum_fallback: int = 0
	for op_pat in st.own_products:
		pat_sum_fallback += int((op_pat as Dictionary).get("patent_income_total", 0))
	st.total_patent_income = maxi(pat_sum_fallback, int(d.get("total_patent_income", pat_sum_fallback)))
	st.total_own_products_launched = int(d.get("total_own_products_launched", st.own_products.size()))
	var premium_fallback: int = 0
	for op_premium in st.own_products:
		if int((op_premium as Dictionary).get("weighted_score", 0)) >= 80:
			premium_fallback += 1
	st.total_premium_products = maxi(premium_fallback, int(d.get("total_premium_products", premium_fallback)))
	st.peak_net_worth = int(d.get("peak_net_worth", st.cash))
	st.bankrupt = bool(d.get("bankrupt", false))
	st.completed_43_years = bool(d.get("completed_43_years", false))
	st.hof_recorded = bool(d.get("hof_recorded", false))
	st.leased_rep_awarded = _dup_dict(d, "leased_rep_awarded")
	if st.leased_rep_awarded.is_empty():
		for os_l in st.owned_sites:
			var lid_l: int = int((os_l as Dictionary).get("landmark_id", -1))
			if lid_l >= 0:
				st.leased_rep_awarded[str(lid_l)] = true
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
	st.auto_restock_enabled = bool(d.get("auto_restock_enabled", false))
	if d.has("auto_ops_mode"):
		st.auto_ops_mode = clampi(int(d.get("auto_ops_mode", 0)), 0, 3)
	else:
		st.auto_ops_mode = 1 if st.auto_restock_enabled else 0
	st.quiet_visitors = bool(d.get("quiet_visitors", false))
	st.rd_tech_platforms = _dup_arr(d, "rd_tech_platforms")
	var mut_raw: Variant = d.get("mission_used_turns", {})
	st.mission_used_turns = (mut_raw as Dictionary).duplicate(true) if mut_raw is Dictionary else {}
	var ltb_raw: Variant = d.get("last_turn_breakdown", {})
	st.last_turn_breakdown = (ltb_raw as Dictionary).duplicate(true) if ltb_raw is Dictionary else {}
	var apr_raw: Variant = d.get("active_patent_royalties", [])
	st.active_patent_royalties = (apr_raw as Array).duplicate(true) if apr_raw is Array else []
	var chr_raw: Variant = d.get("chronicle", [])
	st.chronicle = (chr_raw as Array).duplicate(true) if chr_raw is Array else []
	st.last_expo_turn = int(d.get("last_expo_turn", -99))
	st.company_ad_tier = clampi(int(d.get("company_ad_tier", 0)), 0, 3)
	st.company_ad_slogan = String(d.get("company_ad_slogan", "")).strip_edges().left(16)
	st.month_cash_open = int(d.get("month_cash_open", st.cash))
	var ml_merged: Dictionary = new_month_ledger()
	var ml_raw: Variant = d.get("month_ledger", {})
	if ml_raw is Dictionary:
		for k in (ml_raw as Dictionary).keys():
			ml_merged[String(k)] = int((ml_raw as Dictionary)[k])
	st.month_ledger = ml_merged
	st.distributors = _dup_arr(d, "distributors")
	st.distributor_policy = clampi(int(d.get("distributor_policy", 0)), 0, 2)
	st.vendor_sales_history = _dup_dict(d, "vendor_sales_history")
	return st


static func _atomic_replace_file(tmp_path: String, dst_path: String) -> bool:
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(dst_path)
	var old_path: String = dst_path + ".old"
	var abs_old: String = ProjectSettings.globalize_path(old_path)
	var had_dst: bool = FileAccess.file_exists(dst_path)
	if had_dst:
		if FileAccess.file_exists(old_path):
			DirAccess.remove_absolute(abs_old)
		if DirAccess.rename_absolute(abs_dst, abs_old) != OK:
			return false
	if DirAccess.rename_absolute(abs_tmp, abs_dst) == OK:
		if had_dst and FileAccess.file_exists(old_path):
			DirAccess.remove_absolute(abs_old)
		return true
	# 回滚保护：若临时文件改名失败，立刻恢复旧档确保绝不丢档
	if had_dst and FileAccess.file_exists(old_path):
		DirAccess.rename_absolute(abs_old, abs_dst)
	return false


static func _write_bytes_atomic(path: String, bytes: PackedByteArray) -> bool:
	if bytes.is_empty():
		return false
	var tmp_path: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.flush()
	var write_err: Error = f.get_error()
	var written_len: int = f.get_length()
	f.close()
	if write_err != OK or written_len != bytes.size():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return false
	if _atomic_replace_file(tmp_path, path):
		return true
	# 兼容兜底：跨区无法重命名时保留旧档直至直接写入确认成功
	var f2: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f2 == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return false
	f2.store_buffer(bytes)
	f2.flush()
	var err2: Error = f2.get_error()
	var len2: int = f2.get_length()
	f2.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	return err2 == OK and len2 == bytes.size()


func save_to_file(path: String) -> bool:
	var payload: Dictionary = to_dict()
	payload["saved_unix"] = int(Time.get_unix_time_from_system())
	payload["saved_at"] = Time.get_datetime_string_from_system(false, true).left(16)
	var text: String = JSON.stringify(payload, "\t")
	return _write_bytes_atomic(path, text.to_utf8_buffer())


func save_autosave(primary_path: String = AUTOSAVE_PATH, backup_path: String = AUTOSAVE_BACKUP_PATH, rotate_backup: bool = true) -> bool:
	if rotate_backup and not backup_path.is_empty() and FileAccess.file_exists(primary_path):
		var prev_bytes: PackedByteArray = FileAccess.get_file_as_bytes(primary_path)
		if prev_bytes.size() > 16:
			# 轮转前校验旧主档 JSON 合法性，防止已损坏主档覆盖最后一份完好备份
			var check_json: JSON = JSON.new()
			if check_json.parse(prev_bytes.get_string_from_utf8()) == OK and check_json.data is Dictionary:
				_write_bytes_atomic(backup_path, prev_bytes)
	return save_to_file(primary_path)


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
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"exists": false}
	var raw_txt: String = f.get_as_text()
	f.close()
	var json: JSON = JSON.new()
	if json.parse(raw_txt) != OK or not (json.data is Dictionary):
		return {"exists": false}
	var d: Dictionary = json.data as Dictionary
	var sv: int = int(d.get("save_version", 1))
	if sv > SAVE_VERSION:
		return {"exists": false}
	var yr: int = int(d.get("year", 1984))
	var mo: int = int(d.get("month", 1))
	var unix_t: int = int(d.get("saved_unix", 0))
	if unix_t <= 0:
		unix_t = int(FileAccess.get_modified_time(path))
	var saved_at_s: String = String(d.get("saved_at", ""))
	if saved_at_s.is_empty() and unix_t > 0:
		saved_at_s = Time.get_datetime_string_from_unix_time(unix_t, true).left(16)
	return {
		"exists": true,
		"company_name": String(d.get("company_name", "华德科技公司")),
		"date": "%d年%02d月" % [yr, mo],
		"cash": int(d.get("cash", 100000)),
		"ipo": bool(d.get("ipo_completed", false)),
		"turn_index": int(d.get("turn_index", 0)),
		"saved_unix": unix_t,
		"saved_at": saved_at_s,
	}
