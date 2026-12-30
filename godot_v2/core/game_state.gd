class_name GameState
extends RefCounted

const SAVE_VERSION: int = 4
const MIN_SAVE_VERSION: int = 3
static var last_load_error: String = ""
const RD_BONUS_CAP: float = 0.75
const RD_BONUS_SOFT_CAP: float = 0.45
# 永久销量加成上限：与 RD_BONUS_CAP 同口径，运行时写入点与读档钳制必须用同一个常量。
# 旧写法只有读档端夹到 2.0、运行期无上限，存读一趟就会把超出的部分静默截断（往返不对称）。
const SALES_BONUS_CAP: float = 2.0
const AUTOSAVE_PATH: String = "user://zgc_v2_autosave.json"
const AUTOSAVE_BACKUP_PATH: String = "user://zgc_v2_autosave_prev.json"

var year: int = 1984
var month: int = 1
var turn_index: int = 0
var rng_seed: int = 19840101

var company_name: String = "华德科技公司"
var protagonist_id: String = "speculator"
var protagonist_title: String = "南下商海实业客"
const FOUNDER_NAME_LIMIT := 12
const FOUNDER_NAMES := {
	"heir": "沈远航", "speculator": "陈立新", "tsinghua": "林知夏",
	"researcher": "周明远", "comeback": "顾振华",
}
var founder_name: String = ""
var founder_talent_id: String = ""

var cash: int = 100000
var service_equipment: int = 0  # 自营售后设备净值，非现金资产
var empire: Dictionary = {}  # 历史经营记录。当前产权与商圈控制权始终由实际资产计算。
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
# 临时销量增益（正向）：所有正向增益源用 maxf 合并，取其中最强的一个。
var temp_sales_boost: float = 0.0
var temp_sales_months: int = 0
# 临时销量惩罚（负向）：与增益分槽存放。早期实现让两者共用一个槽，
# 正向源的 maxf 合并会把负值直接抹成正值，负向抉择（如 2008 金融危机 -10%）形同虚设。
# 惩罚单独用 minf 合并（取最重的一个），到期独立清零。
var temp_sales_penalty: float = 0.0
var temp_sales_penalty_months: int = 0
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
# 下架/仓库流水：记录已清仓或主动下架的商品，便于卖场「下架/仓库」页签回溯
var off_shelf_log: Array = []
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
var inbox_messages: Array = []
var next_inbox_id: int = 1
var pending_tenant_offers: Array = []
var oem_contracts: Array = []
var factory_used_this_month: int = 0
var outsource_used_this_month: int = 0
# 外部代工厂按厂分账的月度接单量（键=代工厂 id，值=本月该厂已接单台数）。
# 与 outsource_used_this_month（共享总池）并存：前者决定"这家厂还能接多少"，后者决定"外协总产能上限"。
var outsource_used_by_foundry: Dictionary = {}
var total_oem_profit: int = 0
var last_debt_rep_year: int = 0
var debt_cycle_peak: int = 0
var serviced_principal: int = 0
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
var ipo_month: int = 1  # 挂牌月份：板块名按年月判定（1992 年挂牌不得显示科创板）。默认 1 与 from_dict 对齐

var legal_shield_active: bool = false
var intel_reports: Array = []
var active_lawsuits: Array = []
var poach_discount_ids: Dictionary = {}
var poach_talks: Dictionary = {}
var spy_ops_done: int = 0
var lawsuits_won: int = 0

var pending_era_event: Dictionary = {}
var deferred_era_ids: Array = []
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
var final_month_settled: bool = false
var hof_recorded: bool = false
# 提前退休可留下阶段战绩，但正式通关/破产必须能再写入一次最终结果。
var hof_terminal_recorded: bool = false
var leased_rep_awarded: Dictionary = {}

# Stage 3 (v2.3) 扩展：三部门设施、战略并购、卖场客流溢出统计
var office_facilities: Dictionary = {"lab": 0, "sales": 0, "mgmt": 0}
var acquired_rival_ids: Dictionary = {}
var nemesis_ids: Array = []
var defeated_nemesis_ids: Dictionary = {}
var ma_deals_done: int = 0
var last_store_overflow_pct: int = 0
# 上月门店总负载（各产品 raw 销量 × 渠道 store_load_ratio 之和）与门店容量，
# 供 UI 推演「升级渠道后溢出可降多少」并随存档持久化保留读档首月参考值。
var last_store_load: int = 0
var last_store_cap: int = 0

# v2.5 深度优化扩展：自动续约开关、部门月度任务限流、收支归因明细与常规访客静默选项
var auto_renew_agencies: bool = false
var auto_restock_enabled: bool = false
# v2.9 分级托管策略：0=全手动 / 1=自动补货 / 2=供销托管(补货+订单) / 3=全托管(补货+订单+续约+加薪稳忠)
var auto_ops_mode: int = 0
var protect_retail: bool = true
# v3.0 运营自动驾驶扩展：智能公允调价（每月结算前自动按当季行情与竞争力校准售价）
var auto_fair_pricing: bool = false
# 全权托管的补员偏好。仅对开启期间产生的岗位缺口生效。
var auto_staffing_enabled: bool = true
var staff_backfill: Dictionary = {}
var last_staffing_turn: int = -1
# v3.0.1 决策反馈闭环：上月真实托管战报 + 本月战略拍板队列 + 上月拍板结果回执（均向后兼容 SAVE_VERSION=3 旧档）
var last_auto_ops_report: Dictionary = {}
var pending_decisions: Array = []
var last_decision_receipts: Array = []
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
var channel_race: Dictionary = {}
var distributor_policy: int = 0
var vendor_sales_history: Dictionary = {}
# D8-a 扫档参数：第 3 栋起的年化持有率；默认 1.4%，随存档持久化防止自定义难度读档回退。
var holding_high_annual_rate: float = 0.014
# 历史累计曾拥有过完整产权的地标集合（landmark_id 字符串 -> true），使「地产大亨」成就与持有税优化出售解耦。
var ever_owned_landmarks: Dictionary = {}

# v2.8 新增：多剧本开局、硬核/无尽模式、分年代阶段目标链与上市后市值管理
var scenario_id: String = "1984"
var start_year: int = 1984
var hardcore_mode: bool = false
var endless_mode: bool = false
var hof_43y_recorded: bool = false
var era_quest_progress: Dictionary = {}
var contract_book: Dictionary = {}
var guide_paused: bool = false
var last_buyback_turn: int = -99
var last_dividend_year: int = 0
# v3.1 玩法深化：跨事件因果链标记、IPO 年度业绩指引与定增冷却、并购整合期、友商定向价格战、多周目挑战词条、主角专属目标
var story_flags: Dictionary = {}
var ipo_guidance: Dictionary = {}
var last_offering_turn: int = -99
var ipo_offering_count: int = 0
var ipo_external_equity_pct: float = 0.0
var ma_integration: Dictionary = {}
var rival_price_war: Dictionary = {}
var challenge_mode: String = ""
var protag_goal_done: bool = false
# 终局评级首次晋升记录：-1 = 未初始化（旧存档首次加载静默校准），0..6 = D/C/B/A/S/SS/SSS
var highest_grade_rank: int = -1
# 传奇名将高管内阁（CTO / COO / CFO）：值 = 在职传奇员工 id，-1 表示空缺
var executives: Dictionary = {"cto": -1, "coo": -1, "cfo": -1}
# Phase A 扩展：战略流派、行业标准战、技术断崖抉择、资本寒冬洗牌、流动性危机与财富阶梯追踪
var doctrine: String = ""
var standard_wars: Array = []
var standards_held: Array = []
var cliff_decisions: Dictionary = {}
var cliff_success_count: int = 0
var cliff_buyout_discounts: Dictionary = {}
var winter_distressed_rivals: Dictionary = {}
var winter_credit_penalty_year: int = 0
var liquidity_crisis: Dictionary = {}
var bridge_loan_freeze_until: int = 0
var overtaken_rivals: Array = []
# 净资产阶梯提示记录：-1 = 未初始化（旧存档静默基线），0..5 = 已播报最高阶梯（新局由 create_new_game 置 0）
var nw_ladder_rank: int = -1
# 后期（2014-2026）双核心机制：平台开放生态 & 全球化出海远征（旧档默认 0 / []）
var ecosystem_level: int = 0
var ecosystem_devs: int = 0
var ecosystem_revenue_total: int = 0
var overseas_markets: Array = []
var overseas_revenue_total: int = 0
# P1 后期产业奇观与高管早会执行标记（旧档缺省 [] / {}）
var wonders_built: Array = []
var exec_brief_acted: Dictionary = {}
var executive_office: Dictionary = {}
# P2 老员工退休传帮带荣誉留档与师徒接班绑定（旧档缺省 [] / {}）
var retired_legacy: Array = []
var mentor_links: Dictionary = {}
# v3.7 P0 经济底座与四档难度持久化字段（旧档缺省静默迁移）
var npc_difficulty: String = "standard"
var startup_rescue_loan_used: bool = false
var tax_year_profit: int = 0
var tax_loss_buckets: Array = []
var ad_low_roi_months: int = 0
var last_income_tax_info: Dictionary = {}
# v3.7 全球贸易、18 节点科技树、工厂良率、硅谷双城、VC/做空战、成就进度缓存与通知预算
var global_trade_nodes: Dictionary = {}
var trade_export_license: String = ""
var trade_batches: Array = []
var trade_incidents: Array = []
var trade_incident_cooldowns: Dictionary = {}
var trade_sourcing_buffs: Dictionary = {}
var trade_autopilot_tier: int = 0
var trade_settled_batches: int = 0
var trade_next_batch_id: int = 1
var trade_pending_refunds: Array = []
var trade_jpkr_quake_until: int = 0
var trade_jpkr_alt_until: int = 0
var trade_last_month_net: int = 0
var trade_last_month_gross: int = 0
var q4_overseas_best_ratio: float = 0.0
var active_tech_projects: Array = []
var factory_yield_level: int = 0
var agency_leaps_done: Dictionary = {}
var vendor_block_until: Dictionary = {}
var grey_market_rd_boost: Dictionary = {}
var active_city: String = "zgc"
var sv_opened: bool = false
var sv_open_mode: String = ""
var sv_free_rent_until: int = 0
var sv_blueprints: Array = []
var sv_blueprints_done: int = 0
var domestic_tender_offer: Dictionary = {}
var domestic_tender_active: Dictionary = {}
var sv_relay_launches: int = 0
var sv_bubble_deals: int = 0
var sv_bubble_dealt_ids: Dictionary = {}
var tender_wins_count: int = 0
var offshore_structure: bool = false
var offshore_setup_until: int = 0
var strategic_vc: Dictionary = {}
var vc_rounds_done: int = 0
var last_vc_round_turn: int = -99
var last_vc_round_rev12: int = 0
var listing_venue: String = ""
var hk_secondary_listed: bool = false
var inst_trust: int = 60
var last_clean_audit_turn: int = -99
var short_war: Dictionary = {}
var short_wars_won: int = 0
var short_wars_total: int = 0
var last_short_war_end_turn: int = -99
var insider_blackout_until: int = 0
var buyback_reissue_lock_until: int = 0
var ach_cache_score: int = 0
var ach_cache_grade: String = "C"
var ach_cache_pillars: int = 0
var ach_hint_flags: Dictionary = {}
var notice_budget_month: Dictionary = {}
var wind_rumors: Array = []
# v3.8.0 季度经营总纲、产品微迭代 SP、跨境 ODM 全球代工与战略成就追踪
var strategic_mandate: String = "balanced"
var mandate_locked_quarter: int = -1
var mandate_non_default_quarters: int = 0
var profitable_streak_months: int = 0
var sp_releases_count: int = 0
var global_odm_offers: Array = []
var global_odm_active: Array = []
var odm_contracts_completed: int = 0


static func resolve_founder_name(raw: Variant, background: String) -> String:
	var clean := String(raw).strip_escapes().strip_edges().left(FOUNDER_NAME_LIMIT).strip_edges() if raw is String else ""
	return clean if not clean.is_empty() else String(FOUNDER_NAMES.get(background, "创始人"))


# 旧档没有独立天赋字段。沿用原身世对应的一项加成，避免重复计算。
static func resolve_founder_talent(talent_id: Variant, background: String) -> String:
	return talent_id if talent_id is String and EstateSim.FOUNDER_TALENTS.has(talent_id) else background


func grace_months_left() -> int:
	return maxi(0, int(story_flags.get("comeback_interest_until", 0)) - turn_index)


func debt_interest(principal: int = -1) -> int:
	if grace_months_left() > 0 or int(story_flags.get("comeback_opening_waiver_until", 0)) > turn_index:
		return 0
	if principal < 0:
		return roundi(debt * debt_monthly_rate)
	return roundi(principal * rate_for_remaining_debt(principal))


# 普通还款先冲非抵押贷款，再冲物业抵押：sync_mortgages_to_total_debt 从末尾向前削减抵押，
# 等价于「保留靠前的物业」。本函数同样按正序累加保留，故与 sync 的结果一致。
# 预览与实还共用，不修改物业也不提前舍入利息。
func rate_for_remaining_debt(remaining: int) -> float:
	if remaining <= 0:
		return 0.0
	var secured := 0
	var secured_interest := 0.0
	for site in owned_sites:
		var kept := _safe_int(site.get("mortgage_debt", 0), 0, 0, remaining - secured)
		if kept <= 0:
			continue
		secured += kept
		secured_interest += kept * _safe_float(site.get("mortgage_rate"), debt_monthly_rate, 0.0, 1.0)
		if secured == remaining:
			return secured_interest / remaining
	if secured == 0 or remaining >= debt:
		return debt_monthly_rate
	var unsecured_rate := (debt * debt_monthly_rate - secured_interest) / (debt - secured)
	return (secured_interest + (remaining - secured) * maxf(0.0, unsecured_rate)) / remaining


# 售楼代偿和应急清算只结清本轮信用记录，主动归还已计息借款才有年度奖励。
func finish_debt_cycle(voluntary: bool) -> bool:
	if debt != 0:
		return false
	var eligible := voluntary and serviced_principal >= 10000 and last_debt_rep_year != year
	debt_monthly_rate = 0.0
	debt_cycle_peak = 0
	serviced_principal = 0
	if eligible:
		last_debt_rep_year = year
		add_reputation(5)
	return eligible


func configure_founder(raw_name: Variant, talent_id: Variant) -> void:
	founder_name = resolve_founder_name(raw_name, protagonist_id)
	founder_talent_id = resolve_founder_talent(talent_id, protagonist_id)


func founder_talent() -> Dictionary:
	return EstateSim.protagonist_perk_info(founder_talent_id if not founder_talent_id.is_empty() else protagonist_id)


static func new_month_ledger() -> Dictionary:
	return {
		"sales_revenue": 0,
		# 以下为已计入销售额的客户订单，分项用于研发占比与年度汇算。
		"own_sw_order_rev": 0,
		"own_hw_order_rev": 0,
		"agency_order_rev": 0,
		"agency_cogs": 0,  # 销售成本中的代理部分，只作分项分析
		"sales_cogs": 0,
		"other_operating_rev": 0,
		# 日常经营费用（与主营无关但属经常性支出）：签约金/猎头/培训/团建/公关/间谍/律师费/峰会等。
		# 单列一桶而非塞进 other_operating_rev —— 后者会被 stock_sim 拿去算 op_prof 推动股价，
		# 混入费用会凭空抬高估值。
		"operating_expense": 0,
		"income_tax": 0,
		# 自有产权处置增值税：卖楼时按成交价超出实付成本的部分计征 30%。
		# 单列一桶而非塞进 income_tax —— 后者专指企业所得税，混列会让报表把两种税混成一项。
		"property_tax": 0,
		# 偶发非经营损益（净额，可正可负）：诉讼获赔/赔款、间谍反获赔偿、年度峰会奖金、事件赞助等。
		# 刻意不进 other_operating_rev（同上，会抬高估值），也不留在 other_cash_net 里当垃圾桶。
		"non_operating": 0,
		"inventory_purchase": 0,
		"pilot_stock_transfer": 0,  # 从立项费用转入存货的非现金金额
		"investing_in": 0,
		"investing_out": 0,
		"financing_in": 0,
		"financing_out": 0,
	}


func reset_month_ledger() -> void:
	month_cash_open = cash
	month_ledger = new_month_ledger()
	cash_txn.clear()  # 令牌只在当月有效：跨月后未 commit/rollback 的令牌一律失效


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
			estate_v += EstateSim.site_market_value(lm, m_s, year, month)
	var wonder_v: int = IndustrySim.wonders_book_value(self)
	estate_v += wonder_v
	var inv_v: int = total_inventory_cost()
	var gross_nw: int = cash - debt + stock_v + estate_v + inv_v + service_equipment
	# 定向增发引入外部机构股权后，创始人真实净资产按剩余股比折算（未增发时 100% 不变）
	var ext_pct: float = clampf(ipo_external_equity_pct, 0.0, 0.45)
	var nw: int = int(round(float(gross_nw) * (1.0 - ext_pct))) if (ext_pct > 0.0001 and gross_nw > 0) else gross_nw
	return {
		"cash": cash,
		"service_equipment": service_equipment,
		"debt": debt,
		"stock_value": stock_v,
		"estate_value": estate_v,
		"wonder_value": wonder_v,
		"inventory_cost": inv_v,
		"gross_net_worth": gross_nw,
		"founder_equity_pct": 1.0 - ext_pct,
		"net_worth": nw,
	}


func add_rd_bonus(delta: float) -> Dictionary:
	# 永久研发加成统一写入入口：0..0.45 全额生效，0.45..0.75 递减 50% 生效；满帽后溢出转成主力研发进度或研发专项返还
	if delta <= 0.0:
		return {"added": 0.0, "overflow_prog": 0.0, "overflow_cash": 0, "capped": rd_bonus >= RD_BONUS_CAP - 0.0001}
	var before: float = rd_bonus
	var rem: float = delta
	var gained: float = 0.0
	if rd_bonus < RD_BONUS_SOFT_CAP:
		var room_lo: float = RD_BONUS_SOFT_CAP - rd_bonus
		var take_lo: float = minf(rem, room_lo)
		rd_bonus += take_lo
		gained += take_lo
		rem -= take_lo
	if rem > 0.0 and rd_bonus < RD_BONUS_CAP:
		var room_hi: float = RD_BONUS_CAP - rd_bonus
		var take_hi: float = minf(rem * 0.5, room_hi)
		rd_bonus += take_hi
		gained += take_hi
		rem -= take_hi * 2.0
	rd_bonus = minf(RD_BONUS_CAP, rd_bonus)
	var ov_prog: float = 0.0
	var ov_cash: int = 0
	if rem > 0.001:
		var pr_ov: Dictionary = OperationsSim.primary_project(self)
		if not pr_ov.is_empty():
			ov_prog = clampf(rem * 220.0, 5.0, 15.0)
			pr_ov["progress"] = minf(98.0, float(pr_ov.get("progress", 0.0)) + ov_prog)
		else:
			ov_cash = int(round(maxf(8000.0, rem * 400000.0) * EstateSim.era_ops_mult(year) / 1000.0)) * 1000
			cash += ov_cash
			record_ledger("non_operating", ov_cash)
	return {"added": rd_bonus - before, "overflow_prog": ov_prog, "overflow_cash": ov_cash, "capped": rd_bonus >= RD_BONUS_CAP - 0.0001}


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
	var before_val: float = float(before) + pool_before
	var after_val: float = clampf(before_val + target, 0.0, 100.0)
	reputation = int(floor(after_val))
	rep_progress = after_val - float(reputation)
	rep_last_delta = after_val - before_val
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


func has_completed_scenario() -> bool:
	return completed_43_years or hof_43y_recorded or (endless_mode and year > TurnEngine.scenario_end_year(self))


func record_owned_landmark(lm_id: int) -> void:
	if lm_id >= 0:
		ever_owned_landmarks[str(lm_id)] = true


func record_premium_threshold_crossing(old_score: int, new_score: int) -> void:
	# 精品不仅来自首发：后续精装、维护补丁与员工优化首次跨过 80 分也应计入历史。
	if old_score < 80 and new_score >= 80:
		total_premium_products += 1


# 自研口径的累计产品数：只计真正自主研发的上市产品。
# 买断友商版权的产品带 acquired_from_rival 标记，不算自研——否则时代任务奖、IPO 门槛、
# 终局自研分等都能靠买断白嫖。total_own_products_launched 是历史累计口径（含已退市品），
# own_products.size() 是当前在架口径，这里取两者较大值，与既有 maxi(...) 写法保持一致。
func self_developed_product_count() -> int:
	var cur_count: int = 0
	for op in own_products:
		if not bool((op as Dictionary).get("acquired_from_rival", false)):
			cur_count += 1
	return maxi(cur_count, total_own_products_launched)


func add_chronicle(tag: String, text: String, send_to_inbox: bool = true) -> void:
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
		# 保留最早的 5 条开局/奠基里程碑，从倒数第 6 条位置裁剪，避免 43 年终局挤掉 1984 创业原点
		var tail_keep: Array = chronicle.slice(chronicle.size() - 5)
		chronicle = chronicle.slice(0, 55) + tail_keep
	if not send_to_inbox:
		return
	var cat_in: String = "biz"
	var sev_in: String = "info"
	if tag.contains("名将") or tag.contains("挖角") or tag.contains("跳槽") or tag.contains("离职") or tag.contains("高管") or tag.contains("CTO") or tag.contains("COO") or tag.contains("CFO") or tag.contains("大度"):
		cat_in = "talent"
		sev_in = "gold"
	elif tag.contains("时代") or tag.contains("里程碑") or tag.contains("主线") or tag.contains("危机") or tag.contains("风口") or tag.contains("夙愿") or tag.contains("问鼎"):
		cat_in = "event"
		sev_in = "gold"
	elif tag.contains("爆款") or tag.contains("上市") or tag.contains("竣工") or tag.contains("置业") or tag.contains("收购"):
		sev_in = "gold"
	add_inbox_message(cat_in, tag, tag, clean_t, sev_in)


func add_inbox_message(category: String, tag: String, title: String, text: String, severity: String = "info", action_panel: String = "", action_arg: int = -1, action_label: String = "") -> void:
	var clean_t: String = text.strip_edges()
	var clean_title: String = title.strip_edges()
	if clean_t.is_empty() and clean_title.is_empty():
		return
	var ds: String = date_string()
	for i in range(mini(4, inbox_messages.size())):
		var prev: Dictionary = inbox_messages[i] as Dictionary
		if String(prev.get("date", "")) == ds and String(prev.get("text", "")) == clean_t and String(prev.get("title", "")) == clean_title:
			return
	var eff_cat: String = category if category in ["talent", "event", "biz"] else "biz"
	var ap: String = action_panel
	var aa: int = action_arg
	var al: String = action_label
	if ap.is_empty():
		if eff_cat == "talent":
			var to_leg: bool = tag.contains("挖角受挫") or tag.contains("猎头")
			ap = "talent"; aa = 2 if to_leg else 0; al = "前往名将录 →" if to_leg else "查看团队 →"
		elif tag.contains("主线") or tag.contains("里程碑") or tag.contains("问鼎"):
			ap = "report"; aa = 1; al = "查看目标链 →"
		elif tag.contains("发布") or tag.contains("爆款") or tag.contains("分销"):
			ap = "market"; aa = 0; al = "查看货架 →"
		elif tag.contains("置业") or tag.contains("竣工") or tag.contains("招商"):
			ap = "estate"; aa = 0; al = "查看地产 →"
	var msg_id: int = next_inbox_id
	next_inbox_id += 1
	inbox_messages.insert(0, {
		"id": msg_id,
		"date": ds,
		"category": eff_cat,
		"severity": severity if severity in ["danger", "gold", "info"] else "info",
		"tag": tag if not tag.is_empty() else "消息",
		"title": clean_title if not clean_title.is_empty() else tag,
		"text": clean_t,
		"read": false,
		"action_panel": ap,
		"action_arg": aa,
		"action_label": al,
	})
	if inbox_messages.size() > 80:
		inbox_messages.resize(80)


func unread_inbox_count() -> int:
	var n: int = 0
	for m_raw in inbox_messages:
		if not bool((m_raw as Dictionary).get("read", true)):
			n += 1
	return n


func mark_all_inbox_read() -> void:
	for m_raw in inbox_messages:
		(m_raw as Dictionary)["read"] = true


func delete_inbox_message(msg_id: int) -> bool:
	for i in range(inbox_messages.size()):
		if int((inbox_messages[i] as Dictionary).get("id", -1)) == msg_id:
			inbox_messages.remove_at(i)
			return true
	return false


func clear_inbox_messages(category: String = "all") -> int:
	if category == "all" or category.is_empty():
		var cnt: int = inbox_messages.size()
		inbox_messages.clear()
		return cnt
	var kept: Array = []
	var removed: int = 0
	for m_raw in inbox_messages:
		if String((m_raw as Dictionary).get("category", "biz")) == category:
			removed += 1
		else:
			kept.append(m_raw)
	inbox_messages = kept
	return removed


func set_auto_ops_mode(mode: int) -> void:
	auto_ops_mode = clampi(mode, 0, 3)
	auto_restock_enabled = auto_ops_mode >= 1
	auto_renew_agencies = auto_ops_mode >= 3
	if auto_ops_mode < 3:
		staff_backfill.clear()
	if auto_ops_mode == 0:
		auto_fair_pricing = false


func auto_restock_active() -> bool:
	return auto_restock_enabled or auto_ops_mode >= 1


func auto_orders_active() -> bool:
	return auto_ops_mode >= 2


func auto_renew_active() -> bool:
	return auto_renew_agencies or auto_ops_mode >= 3


func auto_raise_active() -> bool:
	return auto_ops_mode >= 3


func auto_staffing_active() -> bool:
	return auto_ops_mode >= 3 and auto_staffing_enabled


func set_auto_staffing(enabled: bool) -> void:
	auto_staffing_enabled = enabled
	if not enabled:
		staff_backfill.clear()


func auto_fair_pricing_active() -> bool:
	return auto_fair_pricing


func active_autopilot_count() -> int:
	var n: int = 0
	if auto_restock_active():
		n += 1
	if auto_orders_active():
		n += 1
	if auto_renew_active():
		n += 1
	if auto_raise_active():
		n += 1
	if auto_fair_pricing_active():
		n += 1
	return n


func record_decision(kind: String, target: String, action: String, meta: Dictionary = {}) -> void:
	pending_decisions.append({
		"kind": kind,
		"target": target,
		"action": action,
		"turn": turn_index,
		"meta": meta.duplicate(true),
	})
	if pending_decisions.size() > 4:
		pending_decisions.remove_at(0)


func is_entering_endless() -> bool:
	return endless_mode and final_month_settled and year == TurnEngine.scenario_end_year(self) and month == 12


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


# 记录一条下架/清仓流水（保留最近 60 条），供卖场「下架/仓库」页签回溯
func record_off_shelf(
	kind: String,
	prod_name: String,
	units: int,
	payout: int,
	reason: String
) -> void:
	off_shelf_log.append({
		"kind": kind,
		"name": prod_name,
		"units": maxi(0, units),
		"payout": payout,
		"reason": reason,
		"year": year,
		"month": month,
		"turn_index": turn_index,
	})
	while off_shelf_log.size() > 60:
		off_shelf_log.pop_front()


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
		"founder_name": founder_name,
		"founder_talent_id": founder_talent_id,
		"cash": cash,
		"service_equipment": service_equipment,
		"empire": empire.duplicate(true),
		"debt": debt,
		"debt_monthly_rate": debt_monthly_rate,
		"reputation": reputation,
		"rep_progress": rep_progress,
		"rd_bonus": rd_bonus,
		"sales_bonus": sales_bonus,
		"temp_sales_boost": temp_sales_boost,
		"temp_sales_months": temp_sales_months,
		"temp_sales_penalty": temp_sales_penalty,
		"temp_sales_penalty_months": temp_sales_penalty_months,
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
		"off_shelf_log": off_shelf_log.duplicate(true),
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
		"inbox_messages": inbox_messages.duplicate(true),
		"next_inbox_id": next_inbox_id,
		"pending_tenant_offers": pending_tenant_offers.duplicate(true),
		"oem_contracts": oem_contracts.duplicate(true),
		"factory_used_this_month": factory_used_this_month,
		"outsource_used_this_month": outsource_used_this_month,
		"outsource_used_by_foundry": outsource_used_by_foundry.duplicate(true),
		"total_oem_profit": total_oem_profit,
		"last_debt_rep_year": last_debt_rep_year,
		"debt_cycle_peak": debt_cycle_peak,
		"serviced_principal": serviced_principal,
		"spy_last_turn_by_op": spy_last_turn_by_op.duplicate(true),
		"category_max_version": category_max_version.duplicate(true),
		"history": history.duplicate(true),
		"last_month_summary": last_month_summary.duplicate(true),
		"stocks": stocks.duplicate(true),
		"stock_realized_profit": stock_realized_profit,
		"ipo_completed": ipo_completed,
		"ipo_valuation": ipo_valuation,
		"ipo_year": ipo_year,
		"ipo_month": ipo_month,
		"legal_shield_active": legal_shield_active,
		"intel_reports": intel_reports.duplicate(true),
		"active_lawsuits": active_lawsuits.duplicate(true),
		"poach_discount_ids": poach_discount_ids.duplicate(true),
		"poach_talks": poach_talks.duplicate(true),
		"spy_ops_done": spy_ops_done,
		"lawsuits_won": lawsuits_won,
		"pending_era_event": pending_era_event.duplicate(true),
		"deferred_era_ids": deferred_era_ids.duplicate(),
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
		"final_month_settled": final_month_settled,
		"hof_recorded": hof_recorded,
		"hof_terminal_recorded": hof_terminal_recorded,
		"leased_rep_awarded": leased_rep_awarded.duplicate(true),
		"office_facilities": office_facilities.duplicate(true),
		"acquired_rival_ids": acquired_rival_ids.duplicate(true),
		"nemesis_ids": nemesis_ids.duplicate(true),
		"defeated_nemesis_ids": defeated_nemesis_ids.duplicate(true),
		"ma_deals_done": ma_deals_done,
		"last_store_overflow_pct": last_store_overflow_pct,
		"last_store_load": last_store_load,
		"last_store_cap": last_store_cap,
		"auto_renew_agencies": auto_renew_agencies,
		"auto_restock_enabled": auto_restock_enabled,
		"auto_ops_mode": auto_ops_mode,
		"protect_retail": protect_retail,
		"auto_fair_pricing": auto_fair_pricing,
		"auto_staffing_enabled": auto_staffing_enabled,
		"staff_backfill": staff_backfill.duplicate(),
		"last_staffing_turn": last_staffing_turn,
		"last_auto_ops_report": last_auto_ops_report.duplicate(true),
		"pending_decisions": pending_decisions.duplicate(true),
		"last_decision_receipts": last_decision_receipts.duplicate(true),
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
		"channel_race": channel_race.duplicate(true),
		"distributor_policy": distributor_policy,
		"vendor_sales_history": vendor_sales_history.duplicate(true),
		"holding_high_annual_rate": holding_high_annual_rate,
		"ever_owned_landmarks": ever_owned_landmarks.duplicate(true),
		"scenario_id": scenario_id,
		"start_year": start_year,
		"hardcore_mode": hardcore_mode,
		"endless_mode": endless_mode,
		"hof_43y_recorded": hof_43y_recorded,
		"era_quest_progress": era_quest_progress.duplicate(true),
		"contract_book": contract_book.duplicate(true),
		"guide_paused": guide_paused,
		"last_buyback_turn": last_buyback_turn,
		"last_dividend_year": last_dividend_year,
		"story_flags": story_flags.duplicate(true),
		"ipo_guidance": ipo_guidance.duplicate(true),
		"last_offering_turn": last_offering_turn,
		"ipo_offering_count": ipo_offering_count,
		"ipo_external_equity_pct": ipo_external_equity_pct,
		"ma_integration": ma_integration.duplicate(true),
		"rival_price_war": rival_price_war.duplicate(true),
		"challenge_mode": challenge_mode,
		"protag_goal_done": protag_goal_done,
		"highest_grade_rank": highest_grade_rank,
		"executives": executives.duplicate(true),
		"doctrine": doctrine,
		"standard_wars": standard_wars.duplicate(true),
		"standards_held": standards_held.duplicate(true),
		"cliff_decisions": cliff_decisions.duplicate(true),
		"cliff_success_count": cliff_success_count,
		"cliff_buyout_discounts": cliff_buyout_discounts.duplicate(true),
		"winter_distressed_rivals": winter_distressed_rivals.duplicate(true),
		"winter_credit_penalty_year": winter_credit_penalty_year,
		"liquidity_crisis": liquidity_crisis.duplicate(true),
		"bridge_loan_freeze_until": bridge_loan_freeze_until,
		"overtaken_rivals": overtaken_rivals.duplicate(true),
		"nw_ladder_rank": nw_ladder_rank,
		"ecosystem_level": ecosystem_level,
		"ecosystem_devs": ecosystem_devs,
		"ecosystem_revenue_total": ecosystem_revenue_total,
		"overseas_markets": overseas_markets.duplicate(),
		"overseas_revenue_total": overseas_revenue_total,
		"wonders_built": wonders_built.duplicate(),
		"exec_brief_acted": exec_brief_acted.duplicate(true),
		"executive_office": executive_office.duplicate(true),
		"retired_legacy": retired_legacy.duplicate(true),
		"mentor_links": mentor_links.duplicate(true),
		"npc_difficulty": npc_difficulty,
		"startup_rescue_loan_used": startup_rescue_loan_used,
		"tax_year_profit": tax_year_profit,
		"tax_loss_buckets": tax_loss_buckets.duplicate(true),
		"ad_low_roi_months": ad_low_roi_months,
		"last_income_tax_info": last_income_tax_info.duplicate(true),
		"global_trade_nodes": global_trade_nodes.duplicate(true),
		"trade_export_license": trade_export_license,
		"trade_batches": trade_batches.duplicate(true),
		"trade_incidents": trade_incidents.duplicate(true),
		"trade_incident_cooldowns": trade_incident_cooldowns.duplicate(true),
		"trade_sourcing_buffs": trade_sourcing_buffs.duplicate(true),
		"trade_autopilot_tier": trade_autopilot_tier,
		"trade_settled_batches": trade_settled_batches,
		"trade_next_batch_id": trade_next_batch_id,
		"trade_pending_refunds": trade_pending_refunds.duplicate(true),
		"trade_jpkr_quake_until": trade_jpkr_quake_until,
		"trade_jpkr_alt_until": trade_jpkr_alt_until,
		"trade_last_month_net": trade_last_month_net,
		"trade_last_month_gross": trade_last_month_gross,
		"q4_overseas_best_ratio": q4_overseas_best_ratio,
		"active_tech_projects": active_tech_projects.duplicate(true),
		"factory_yield_level": factory_yield_level,
		"agency_leaps_done": agency_leaps_done.duplicate(true),
		"vendor_block_until": vendor_block_until.duplicate(true),
		"grey_market_rd_boost": grey_market_rd_boost.duplicate(true),
		"active_city": active_city,
		"sv_opened": sv_opened,
		"sv_open_mode": sv_open_mode,
		"sv_free_rent_until": sv_free_rent_until,
		"sv_blueprints": sv_blueprints.duplicate(true),
		"sv_blueprints_done": sv_blueprints_done,
		"domestic_tender_offer": domestic_tender_offer.duplicate(true),
		"domestic_tender_active": domestic_tender_active.duplicate(true),
		"sv_relay_launches": sv_relay_launches,
		"sv_bubble_deals": sv_bubble_deals,
		"sv_bubble_dealt_ids": sv_bubble_dealt_ids.duplicate(true),
		"tender_wins_count": tender_wins_count,
		"offshore_structure": offshore_structure,
		"offshore_setup_until": offshore_setup_until,
		"strategic_vc": strategic_vc.duplicate(true),
		"vc_rounds_done": vc_rounds_done,
		"last_vc_round_turn": last_vc_round_turn,
		"last_vc_round_rev12": last_vc_round_rev12,
		"listing_venue": listing_venue,
		"hk_secondary_listed": hk_secondary_listed,
		"inst_trust": inst_trust,
		"last_clean_audit_turn": last_clean_audit_turn,
		"short_war": short_war.duplicate(true),
		"short_wars_won": short_wars_won,
		"short_wars_total": short_wars_total,
		"last_short_war_end_turn": last_short_war_end_turn,
		"insider_blackout_until": insider_blackout_until,
		"buyback_reissue_lock_until": buyback_reissue_lock_until,
		"ach_cache_score": ach_cache_score,
		"ach_cache_grade": ach_cache_grade,
		"ach_cache_pillars": ach_cache_pillars,
		"ach_hint_flags": ach_hint_flags.duplicate(true),
		"notice_budget_month": notice_budget_month.duplicate(true),
		"wind_rumors": wind_rumors.duplicate(true),
		"strategic_mandate": strategic_mandate,
		"mandate_locked_quarter": mandate_locked_quarter,
		"mandate_non_default_quarters": mandate_non_default_quarters,
		"profitable_streak_months": profitable_streak_months,
		"sp_releases_count": sp_releases_count,
		"global_odm_offers": global_odm_offers.duplicate(true),
		"global_odm_active": global_odm_active.duplicate(true),
		"odm_contracts_completed": odm_contracts_completed,
	}


static func _dup_arr(d: Dictionary, key: String) -> Array:
	var raw: Variant = d.get(key, [])
	return (raw as Array).duplicate(true) if raw is Array else []


static func _dup_dict(d: Dictionary, key: String) -> Dictionary:
	var raw: Variant = d.get(key, {})
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}


static func _dup_record_array(d: Dictionary, key: String) -> Array:
	var out: Array = []
	var raw: Variant = d.get(key, [])
	if not raw is Array:
		return out
	for item in raw:
		if item is Dictionary:
			out.append((item as Dictionary).duplicate(true))
	return out


static func _safe_int(value: Variant, fallback: int, low: int, high: int) -> int:
	if value is int:
		return clampi(int(value), low, high)
	if value is float:
		var f: float = float(value)
		if is_nan(f) or is_inf(f):
			return fallback
		return clampi(int(f), low, high)
	if value is String:
		var sv: String = String(value).strip_edges()
		if sv.is_valid_int():
			return clampi(int(sv), low, high)
		if sv.is_valid_float():
			var fv: float = float(sv)
			if not is_nan(fv) and not is_inf(fv):
				return clampi(int(fv), low, high)
	return fallback


static func _safe_float(value: Variant, fallback: float, low: float, high: float) -> float:
	if not (value is int or value is float or value is String):
		return fallback
	var number: float = float(value)
	if is_nan(number) or is_inf(number):
		return fallback
	return clampf(number, low, high)


static func _migrate_summary_date(rec: Dictionary, terminal: bool) -> void:
	if rec.has("settled_year") or not rec.has_all(["turn", "date"]):
		return
	var turn := _safe_int(rec.turn, 0, 0, 1000000)
	if not terminal:
		turn = maxi(0, turn - 1)
	var settled_year := 1984 + floori(float(turn) / 12.0)
	rec["settled_year"] = settled_year
	rec["turn"] = turn
	rec["date"] = "%d年%02d月" % [settled_year, turn % 12 + 1]


static func from_dict(d: Dictionary) -> GameState:
	last_load_error = ""
	var sv: int = _safe_int(d.get("save_version", 1), 1, 1, 1000000)
	if sv < MIN_SAVE_VERSION:
		last_load_error = "该存档为旧版 v%d 格式，v3.0 全新架构不再兼容 v2.x 旧档，请开启新局或覆盖该槽位。" % sv
		return null
	if sv > SAVE_VERSION:
		last_load_error = "该存档来自更新版本（v%d），当前 v%d 无法读取。" % [sv, SAVE_VERSION]
		push_warning("GameState: save_version %d is newer than supported version %d" % [sv, SAVE_VERSION])
		return null
	if not d.has_all(["year", "month"]):
		last_load_error = "存档缺少游戏日期。"
		return null
	var st: GameState = GameState.new()
	st.year = _safe_int(d.get("year", 1984), 1984, 1984, 9999)
	st.month = _safe_int(d.get("month", 1), 1, 1, 12)
	st.turn_index = _safe_int(d.get("turn_index", 0), 0, 0, 1000000)
	st.rng_seed = _safe_int(d.get("rng_seed", 19840101), 19840101, -1000000000, 1000000000)
	st.company_name = String(d.get("company_name", "华德科技公司"))
	st.protagonist_id = String(d.get("protagonist_id", "speculator"))
	st.protagonist_title = String(d.get("protagonist_title", "南下商海实业客"))
	st.configure_founder(d.get("founder_name"), d.get("founder_talent_id"))
	st.set_cash_initial(_safe_int(d.get("cash", 100000), 100000, -1000000000000000, 1000000000000000))
	st.service_equipment = _safe_int(d.get("service_equipment", 0), 0, 0, 1000000000000000)
	st.empire = _dup_dict(d, "empire")
	st.debt = _safe_int(d.get("debt", 0), 0, 0, 1000000000000000)
	st.debt_monthly_rate = _safe_float(d.get("debt_monthly_rate", 0.0), 0.0, 0.0, 1.0)
	st.reputation = _safe_int(d.get("reputation", 14), 14, 0, 100)
	# 旧存档无 rep_progress：按 0 处理（不足 1 点的折算余额丢失，不影响既有声望值）
	st.rep_progress = _safe_float(d.get("rep_progress", 0.0), 0.0, 0.0, 0.999)
	st.rd_bonus = _safe_float(d.get("rd_bonus", 0.0), 0.0, 0.0, RD_BONUS_CAP)
	st.sales_bonus = _safe_float(d.get("sales_bonus", 0.0), 0.0, 0.0, SALES_BONUS_CAP)
	# 时代抉择的负向 sales_temp 是真实生效的销量惩罚，读档下限必须允许负值，
	# 否则存一次再读一次档就能无损甩掉 -4%~-10% 的惩罚。
	# 旧存档把负值存在 temp_sales_boost 里：必须先取原始值再钳制，否则负值在钳制时就被抹成 0，
	# 后面的旧档迁移分支永远走不到。
	var raw_boost: float = _safe_float(d.get("temp_sales_boost", 0.0), 0.0, -1.0, 2.0)
	var raw_boost_months: int = _safe_int(d.get("temp_sales_months", 0), 0, 0, 120)
	st.temp_sales_boost = maxf(0.0, raw_boost)
	st.temp_sales_months = raw_boost_months
	st.temp_sales_penalty = _safe_float(d.get("temp_sales_penalty", 0.0), 0.0, -1.0, 0.0)
	st.temp_sales_penalty_months = _safe_int(d.get("temp_sales_penalty_months", 0), 0, 0, 120)
	if st.temp_sales_penalty == 0.0 and raw_boost < 0.0:
		# 旧档迁移：负向惩罚原本与正向增益共用一个槽
		st.temp_sales_penalty = raw_boost
		st.temp_sales_penalty_months = raw_boost_months
		st.temp_sales_boost = 0.0
		st.temp_sales_months = 0
	st.office_tier = _safe_int(d.get("office_tier", 1), 1, 1, 3)
	st.next_project_id = _safe_int(d.get("next_project_id", 1), 1, 1, 1000000000)
	st.next_product_id = _safe_int(d.get("next_product_id", 1), 1, 1, 1000000000)
	st.next_order_id = _safe_int(d.get("next_order_id", 1), 1, 1, 1000000000)
	st.next_lawsuit_id = _safe_int(d.get("next_lawsuit_id", 1), 1, 1, 1000000000)
	st.next_rival_prod_id = _safe_int(d.get("next_rival_prod_id", 1), 1, 1, 1000000000)
	st.next_generic_talent_id = _safe_int(d.get("next_generic_talent_id", 10001), 10001, 1, 1000000000)
	st.next_oem_id = _safe_int(d.get("next_oem_id", 1), 1, 1, 1000000000)
	st.owned_sites = _dup_record_array(d, "owned_sites")
	# 旧档若只剩按揭，可从逐楼合同恢复原利率，避免继续沿用已结清的混合利率。
	st.debt_monthly_rate = st.rate_for_remaining_debt(st.debt)
	st.staff = _dup_record_array(d, "staff")
	st.hired_talent_ids = _dup_dict(d, "hired_talent_ids")
	st.agencies = _dup_record_array(d, "agencies")
	st.active_projects = _dup_record_array(d, "active_projects")
	# 旧项目有真实进度但缺少时间戳，只在迁移时补一次，之后停滞仍会减值。
	for project in st.active_projects:
		if not project.has("last_progress_turn") and float(project.get("pace_q_weight", 0.0)) > 0.0:
			project["last_progress_turn"] = st.turn_index - 1
	st.own_products = _dup_record_array(d, "own_products")
	st.off_shelf_log = _dup_record_array(d, "off_shelf_log")
	st.pending_orders = _dup_record_array(d, "pending_orders")
	st.rivals = _dup_record_array(d, "rivals")
	st.rival_products = _dup_record_array(d, "rival_products")
	st.rival_sites = _dup_dict(d, "rival_sites")
	st.category_markets = _dup_dict(d, "category_markets")
	st.generic_candidates = _dup_record_array(d, "generic_candidates")
	st.pending_npc_event = _dup_dict(d, "pending_npc_event")
	st.npc_events_resolved = _safe_int(d.get("npc_events_resolved", 0), 0, 0, 1000000)
	st.newspapers = _dup_record_array(d, "newspapers")
	st.newspaper_unread = bool(d.get("newspaper_unread", false))
	st.inbox_messages = _dup_record_array(d, "inbox_messages")
	var max_inb_id: int = 0
	for im_r in st.inbox_messages:
		max_inb_id = maxi(max_inb_id, _safe_int((im_r as Dictionary).get("id", 0), 0, 0, 100000000))
	st.next_inbox_id = maxi(max_inb_id + 1, _safe_int(d.get("next_inbox_id", 1), 1, 1, 100000000))
	st.pending_tenant_offers = _dup_record_array(d, "pending_tenant_offers")
	st.oem_contracts = _dup_record_array(d, "oem_contracts")
	st.factory_used_this_month = _safe_int(d.get("factory_used_this_month", 0), 0, 0, 1000000000)
	st.outsource_used_this_month = _safe_int(d.get("outsource_used_this_month", 0), 0, 0, 1000000000)
	# 旧存档无按厂分账字段时按空账本迁移（缺失的厂视为本月零接单）
	var obf_raw: Variant = d.get("outsource_used_by_foundry", {})
	st.outsource_used_by_foundry = _dup_dict(d, "outsource_used_by_foundry") if (obf_raw is Dictionary) else {}
	st.total_oem_profit = _safe_int(d.get("total_oem_profit", 0), 0, 0, 1000000000000000)
	st.last_debt_rep_year = _safe_int(d.get("last_debt_rep_year", 0), 0, 0, 9999)
	st.debt_cycle_peak = maxi(st.debt, _safe_int(d.get("debt_cycle_peak", st.debt), st.debt, 0, 1000000000000000))
	st.serviced_principal = _safe_int(d.get("serviced_principal", 0), 0, 0, st.debt_cycle_peak) if st.debt > 0 else 0
	st.spy_last_turn_by_op = _dup_dict(d, "spy_last_turn_by_op")
	st.category_max_version = _dup_dict(d, "category_max_version")
	st.history = _dup_record_array(d, "history")
	st.last_month_summary = _dup_dict(d, "last_month_summary")
	st.stocks = _dup_record_array(d, "stocks")
	st.stock_realized_profit = _safe_int(d.get("stock_realized_profit", 0), 0, -1000000000000000, 1000000000000000)
	st.ipo_completed = bool(d.get("ipo_completed", false))
	st.ipo_valuation = _safe_int(d.get("ipo_valuation", 0), 0, 0, 1000000000000000)
	st.ipo_year = _safe_int(d.get("ipo_year", 0), 0, 0, 9999)
	# 旧档没有挂牌月份：回退为 1 月，板块名按该年 1 月判定（1992 年仍显示沪深主板）。
	st.ipo_month = _safe_int(d.get("ipo_month", 1), 1, 1, 12)
	st.legal_shield_active = bool(d.get("legal_shield_active", false))
	st.intel_reports = _dup_record_array(d, "intel_reports")
	st.active_lawsuits = _dup_record_array(d, "active_lawsuits")
	st.poach_discount_ids = _dup_dict(d, "poach_discount_ids")
	st.poach_talks = _dup_dict(d, "poach_talks")
	st.spy_ops_done = _safe_int(d.get("spy_ops_done", 0), 0, 0, 1000000)
	st.lawsuits_won = _safe_int(d.get("lawsuits_won", 0), 0, 0, 1000000)
	st.pending_era_event = _dup_dict(d, "pending_era_event")
	st.deferred_era_ids = _dup_arr(d, "deferred_era_ids")
	st.triggered_event_ids = _dup_dict(d, "triggered_event_ids")
	st.unlocked_features = _dup_dict(d, "unlocked_features")
	st.achieved_milestones = _dup_dict(d, "achieved_milestones")
	st.completed_era_quests = _dup_dict(d, "completed_era_quests")
	st.annual_awards = _dup_record_array(d, "annual_awards")
	st.total_revenue = _safe_int(d.get("total_revenue", 0), 0, 0, 1000000000000000)
	var pat_sum_fallback: int = 0
	for op_pat in st.own_products:
		pat_sum_fallback += _safe_int((op_pat as Dictionary).get("patent_income_total", 0), 0, 0, 1000000000000000)
	st.total_patent_income = maxi(pat_sum_fallback, _safe_int(d.get("total_patent_income", pat_sum_fallback), pat_sum_fallback, 0, 1000000000000000))
	st.total_own_products_launched = _safe_int(d.get("total_own_products_launched", st.own_products.size()), st.own_products.size(), 0, 1000000)
	var premium_fallback: int = 0
	for op_premium in st.own_products:
		var op_pm_d: Dictionary = op_premium as Dictionary
		if not bool(op_pm_d.get("acquired_from_rival", false)) and _safe_int(op_pm_d.get("weighted_score", 0), 0, 0, 100) >= 80:
			premium_fallback += 1
	st.total_premium_products = maxi(premium_fallback, _safe_int(d.get("total_premium_products", premium_fallback), premium_fallback, 0, 1000000))
	st.peak_net_worth = _safe_int(d.get("peak_net_worth", st.cash), st.cash, -1000000000000000, 1000000000000000)
	st.bankrupt = bool(d.get("bankrupt", false))
	st.completed_43_years = bool(d.get("completed_43_years", false))
	st.scenario_id = String(d.get("scenario_id", "1984"))
	st.start_year = _safe_int(d.get("start_year", 1984), 1984, 1984, 9999)
	# 旧档也可能在点击无尽按钮之后、首次推进之前存盘。
	var legacy_resume := st.year == TurnEngine.scenario_end_year(st) and st.month == 12 and bool(d.get("endless_mode", false)) and bool(d.get("hof_terminal_recorded", false))
	st.final_month_settled = bool(d.get("final_month_settled", st.completed_43_years or legacy_resume))
	# 旧档的普通月报写入了下一月的日期和回合。终局回拨和破产停表时日期本来就正确。
	for i in range(st.history.size()):
		var rec: Dictionary = st.history[i]
		var terminal: bool = i == st.history.size() - 1 and (st.bankrupt or st.final_month_settled)
		_migrate_summary_date(rec, terminal)
	_migrate_summary_date(st.last_month_summary, st.bankrupt or st.final_month_settled)
	st.hof_recorded = bool(d.get("hof_recorded", false))
	st.hof_terminal_recorded = bool(d.get("hof_terminal_recorded", st.hof_recorded and (st.bankrupt or st.completed_43_years)))
	st.leased_rep_awarded = _dup_dict(d, "leased_rep_awarded")
	if st.leased_rep_awarded.is_empty():
		for os_l in st.owned_sites:
			var lid_l: int = _safe_int((os_l as Dictionary).get("landmark_id", -1), -1, -1, 1000000)
			if lid_l >= 0:
				st.leased_rep_awarded[str(lid_l)] = true
	var fac_raw: Variant = d.get("office_facilities", {"lab": 0, "sales": 0, "mgmt": 0})
	if fac_raw is Dictionary:
		var fd: Dictionary = fac_raw as Dictionary
		st.office_facilities = {
			"lab": _safe_int(fd.get("lab", 0), 0, 0, 3),
			"sales": _safe_int(fd.get("sales", 0), 0, 0, 6),
			"mgmt": _safe_int(fd.get("mgmt", 0), 0, 0, 3),
		}
	else:
		st.office_facilities = {"lab": 0, "sales": 0, "mgmt": 0}
	var acq_raw: Variant = d.get("acquired_rival_ids", {})
	st.acquired_rival_ids = (acq_raw as Dictionary).duplicate(true) if acq_raw is Dictionary else {}
	var nem_raw: Variant = d.get("nemesis_ids", [])
	st.nemesis_ids = []
	if nem_raw is Array:
		for nid_v in (nem_raw as Array):
			var nid_i: int = _safe_int(nid_v, -1, -1, 1000000000)
			if nid_i >= 0:
				st.nemesis_ids.append(nid_i)
	var dnem_raw: Variant = d.get("defeated_nemesis_ids", {})
	st.defeated_nemesis_ids = (dnem_raw as Dictionary).duplicate(true) if dnem_raw is Dictionary else {}
	st.ma_deals_done = _safe_int(d.get("ma_deals_done", 0), 0, 0, 1000000)
	st.last_store_overflow_pct = _safe_int(d.get("last_store_overflow_pct", 0), 0, 0, 999)
	st.last_store_load = _safe_int(d.get("last_store_load", 0), 0, 0, 1000000000)
	st.last_store_cap = _safe_int(d.get("last_store_cap", 0), 0, 0, 1000000000)
	st.auto_renew_agencies = bool(d.get("auto_renew_agencies", false))
	st.auto_restock_enabled = bool(d.get("auto_restock_enabled", false))
	st.protect_retail = bool(d.get("protect_retail", true))
	if d.has("auto_ops_mode"):
		st.auto_ops_mode = _safe_int(d.get("auto_ops_mode", 0), 0, 0, 3)
	else:
		st.auto_ops_mode = 1 if st.auto_restock_enabled else 0
	st.auto_fair_pricing = bool(d.get("auto_fair_pricing", false))
	st.auto_staffing_enabled = d.get("auto_staffing_enabled", true) == true
	st.last_staffing_turn = _safe_int(d.get("last_staffing_turn", -1), -1, -1, st.turn_index)
	if st.auto_staffing_active():
		var saved_targets := _dup_dict(d, "staff_backfill")
		var total_target := _safe_int(saved_targets.get("total", 0), 0, 0, 10000)
		if total_target > st.staff.size():
			for room in ["lab", "sales", "mgmt"]:
				var target_count := _safe_int(saved_targets.get(room, 0), 0, 0, total_target)
				if target_count > 0:
					st.staff_backfill[room] = target_count
			if not st.staff_backfill.is_empty():
				st.staff_backfill["total"] = total_target
	var laor_raw: Variant = d.get("last_auto_ops_report", {})
	st.last_auto_ops_report = (laor_raw as Dictionary).duplicate(true) if laor_raw is Dictionary else {}
	st.pending_decisions = _dup_record_array(d, "pending_decisions")
	st.last_decision_receipts = _dup_record_array(d, "last_decision_receipts")
	st.quiet_visitors = bool(d.get("quiet_visitors", false))
	st.rd_tech_platforms = _dup_arr(d, "rd_tech_platforms")
	var mut_raw: Variant = d.get("mission_used_turns", {})
	st.mission_used_turns = (mut_raw as Dictionary).duplicate(true) if mut_raw is Dictionary else {}
	var ltb_raw: Variant = d.get("last_turn_breakdown", {})
	st.last_turn_breakdown = (ltb_raw as Dictionary).duplicate(true) if ltb_raw is Dictionary else {}
	st.active_patent_royalties = _dup_record_array(d, "active_patent_royalties")
	st.chronicle = _dup_record_array(d, "chronicle")
	st.last_expo_turn = _safe_int(d.get("last_expo_turn", -99), -99, -99, 1000000)
	st.company_ad_tier = _safe_int(d.get("company_ad_tier", 0), 0, 0, 3)
	st.company_ad_slogan = String(d.get("company_ad_slogan", "")).strip_edges().left(16)
	st.month_cash_open = _safe_int(d.get("month_cash_open", st.cash), st.cash, -1000000000000000, 1000000000000000)
	var ml_merged: Dictionary = new_month_ledger()
	var ml_raw: Variant = d.get("month_ledger", {})
	if ml_raw is Dictionary:
		for k in (ml_raw as Dictionary).keys():
			ml_merged[String(k)] = _safe_int((ml_raw as Dictionary)[k], 0, -1000000000000000, 1000000000000000)
	st.month_ledger = ml_merged
	st.distributors = _dup_record_array(d, "distributors")
	st.channel_race = _dup_dict(d, "channel_race")
	st.distributor_policy = _safe_int(d.get("distributor_policy", 0), 0, 0, 2)
	st.vendor_sales_history = _dup_dict(d, "vendor_sales_history")
	st.holding_high_annual_rate = _safe_float(d.get("holding_high_annual_rate", 0.014), 0.014, 0.0, 0.50)
	st.ever_owned_landmarks = _dup_dict(d, "ever_owned_landmarks")
	for os_eo in st.owned_sites:
		var os_d: Dictionary = os_eo as Dictionary
		if String(os_d.get("mode", "")) == "owned" and String(os_d.get("city", "zgc")) != "sv":
			st.record_owned_landmark(int(os_d.get("landmark_id", -1)))
	st.hardcore_mode = bool(d.get("hardcore_mode", false))
	st.endless_mode = bool(d.get("endless_mode", false))
	# 旧存档没有 hof_43y_recorded 字段时按 false 处理：该字段语义是「已进入 2027 无尽里程碑」
	# （turn_engine 在 2027 年 1 月置位并播报 endless_milestone），与 hof_recorded「已写入名人堂快照」
	# 不是一回事。用 hof_recorded 兜底会让旧档一旦写过名人堂就永远收不到无尽里程碑播报。
	st.hof_43y_recorded = bool(d.get("hof_43y_recorded", false))
	st.era_quest_progress = _dup_dict(d, "era_quest_progress")
	st.last_buyback_turn = _safe_int(d.get("last_buyback_turn", -99), -99, -99, 1000000)
	st.last_dividend_year = _safe_int(d.get("last_dividend_year", 0), 0, 0, 9999)
	st.story_flags = _dup_dict(d, "story_flags")
	st.ipo_guidance = _dup_dict(d, "ipo_guidance")
	st.last_offering_turn = _safe_int(d.get("last_offering_turn", -99), -99, -99, 1000000)
	st.ipo_offering_count = _safe_int(d.get("ipo_offering_count", 0), 0, 0, 10)
	st.ipo_external_equity_pct = _safe_float(d.get("ipo_external_equity_pct", 0.0), 0.0, 0.0, 0.45)
	st.ma_integration = _dup_dict(d, "ma_integration")
	st.rival_price_war = _dup_dict(d, "rival_price_war")
	var raw_cm: String = String(d.get("challenge_mode", ""))
	st.challenge_mode = raw_cm if raw_cm in ["", "pure_rd", "no_loan"] else ""
	st.protag_goal_done = bool(d.get("protag_goal_done", false))
	st.highest_grade_rank = _safe_int(d.get("highest_grade_rank", -1), -1, -1, 6)
	var exec_clean: Dictionary = {"cto": -1, "coo": -1, "cfo": -1}
	var exec_raw: Variant = d.get("executives", {})
	if exec_raw is Dictionary:
		var exec_d: Dictionary = exec_raw as Dictionary
		var leg_staff_ids: Dictionary = {}
		for m_ex in st.staff:
			var md_ex: Dictionary = m_ex as Dictionary
			if bool(md_ex.get("legendary", false)):
				leg_staff_ids[int(md_ex.get("id", -1))] = true
		var used_exec_ids: Dictionary = {}
		for rk_ex in ["cto", "coo", "cfo"]:
			var tid_ex: int = _safe_int(exec_d.get(rk_ex, -1), -1, -1, 1000000000)
			if tid_ex >= 0 and leg_staff_ids.has(tid_ex) and not used_exec_ids.has(tid_ex):
				exec_clean[rk_ex] = tid_ex
				used_exec_ids[tid_ex] = true
	st.executives = exec_clean
	var raw_doc_v: Variant = d.get("doctrine", null)
	if raw_doc_v is String and String(raw_doc_v) in ["industrial", "capital", "tech"]:
		st.doctrine = String(raw_doc_v)
	elif not d.has("doctrine"):
		if bool(st.story_flags.get("route_industrial_steady", false)):
			st.doctrine = "industrial"
		elif bool(st.story_flags.get("route_capital_ipo", false)):
			st.doctrine = "capital"
		elif bool(st.story_flags.get("route_tech_standard", false)):
			st.doctrine = "tech"
		else:
			st.doctrine = ""
	else:
		st.doctrine = ""
	st.standard_wars = _dup_record_array(d, "standard_wars")
	st.standards_held = _dup_record_array(d, "standards_held")
	st.cliff_decisions = _dup_dict(d, "cliff_decisions")
	st.cliff_success_count = _safe_int(d.get("cliff_success_count", 0), 0, 0, 1000)
	st.cliff_buyout_discounts = _dup_dict(d, "cliff_buyout_discounts")
	st.winter_distressed_rivals = _dup_dict(d, "winter_distressed_rivals")
	st.winter_credit_penalty_year = _safe_int(d.get("winter_credit_penalty_year", 0), 0, 0, 9999)
	st.liquidity_crisis = _dup_dict(d, "liquidity_crisis")
	st.bridge_loan_freeze_until = _safe_int(d.get("bridge_loan_freeze_until", 0), 0, 0, 1000000)
	st.overtaken_rivals = _dup_arr(d, "overtaken_rivals")
	st.nw_ladder_rank = _safe_int(d.get("nw_ladder_rank", -1), -1, -1, 10)
	st.ecosystem_level = _safe_int(d.get("ecosystem_level", 0), 0, 0, 3)
	st.ecosystem_devs = _safe_int(d.get("ecosystem_devs", 0), 0, 0, 10000000)
	st.ecosystem_revenue_total = _safe_int(d.get("ecosystem_revenue_total", 0), 0, 0, 1000000000000000)
	var raw_ov: Array = _dup_arr(d, "overseas_markets")
	var clean_ov: Array = []
	for ov_v in raw_ov:
		var ov_id: String = String(ov_v)
		if ov_id in ["hk_sz", "jp_kr_tw", "sea", "latam_me", "eu", "na"] and not clean_ov.has(ov_id):
			clean_ov.append(ov_id)
	st.overseas_markets = clean_ov
	st.overseas_revenue_total = _safe_int(d.get("overseas_revenue_total", 0), 0, 0, 1000000000000000)
	var raw_wd: Array = _dup_arr(d, "wonders_built")
	var clean_wd: Array = []
	for wd_v in raw_wd:
		var wid: String = String(wd_v)
		if wid in ["chip_fab", "ai_compute", "global_hq"] and not clean_wd.has(wid):
			clean_wd.append(wid)
	st.wonders_built = clean_wd
	st.exec_brief_acted = _dup_dict(d, "exec_brief_acted")
	st.executive_office = _dup_dict(d, "executive_office")
	st.retired_legacy = _dup_record_array(d, "retired_legacy")
	var raw_ml: Dictionary = _dup_dict(d, "mentor_links")
	var clean_ml: Dictionary = {}
	var staff_id_set: Dictionary = {}
	for sm_v in st.staff:
		staff_id_set[int((sm_v as Dictionary).get("id", -1))] = true
	for mk in raw_ml.keys():
		var m_id: int = int(str(mk)) if str(mk).is_valid_int() else -1
		var a_id: int = _safe_int(raw_ml.get(mk, -1), -1, -1, 1000000000)
		if m_id >= 0 and a_id >= 0 and m_id != a_id and staff_id_set.has(m_id) and staff_id_set.has(a_id):
			clean_ml[str(m_id)] = a_id
	st.mentor_links = clean_ml
	var raw_diff: String = String(d.get("npc_difficulty", ""))
	if raw_diff in ["easy", "standard", "challenge", "hardcore"]:
		st.npc_difficulty = raw_diff
	else:
		st.npc_difficulty = "hardcore" if st.hardcore_mode else "standard"
	st.startup_rescue_loan_used = bool(d.get("startup_rescue_loan_used", false))
	st.tax_year_profit = _safe_int(d.get("tax_year_profit", 0), 0, -1000000000000000, 1000000000000000)
	st.tax_loss_buckets = _dup_record_array(d, "tax_loss_buckets")
	st.ad_low_roi_months = _safe_int(d.get("ad_low_roi_months", 0), 0, 0, 1000)
	st.last_income_tax_info = _dup_dict(d, "last_income_tax_info")
	st.global_trade_nodes = _dup_dict(d, "global_trade_nodes")
	st.trade_export_license = String(d.get("trade_export_license", ""))
	st.trade_batches = _dup_record_array(d, "trade_batches")
	st.trade_incidents = _dup_record_array(d, "trade_incidents")
	st.trade_incident_cooldowns = _dup_dict(d, "trade_incident_cooldowns")
	st.trade_sourcing_buffs = _dup_dict(d, "trade_sourcing_buffs")
	st.trade_autopilot_tier = _safe_int(d.get("trade_autopilot_tier", 0), 0, 0, 2)
	st.trade_settled_batches = _safe_int(d.get("trade_settled_batches", 0), 0, 0, 1000000)
	st.trade_next_batch_id = _safe_int(d.get("trade_next_batch_id", 1), 1, 1, 100000000)
	st.trade_pending_refunds = _dup_record_array(d, "trade_pending_refunds")
	st.trade_jpkr_quake_until = _safe_int(d.get("trade_jpkr_quake_until", 0), 0, 0, 1000000)
	st.trade_jpkr_alt_until = _safe_int(d.get("trade_jpkr_alt_until", 0), 0, 0, 1000000)
	st.trade_last_month_net = _safe_int(d.get("trade_last_month_net", 0), 0, -1000000000000, 1000000000000)
	st.trade_last_month_gross = _safe_int(d.get("trade_last_month_gross", 0), 0, 0, 1000000000000)
	st.q4_overseas_best_ratio = _safe_float(d.get("q4_overseas_best_ratio", 0.0), 0.0, 0.0, 10.0)
	st.active_tech_projects = _dup_record_array(d, "active_tech_projects")
	st.factory_yield_level = _safe_int(d.get("factory_yield_level", 0), 0, 0, 3)
	st.agency_leaps_done = _dup_dict(d, "agency_leaps_done")
	st.vendor_block_until = _dup_dict(d, "vendor_block_until")
	st.grey_market_rd_boost = _dup_dict(d, "grey_market_rd_boost")
	var raw_city: String = String(d.get("active_city", "zgc"))
	st.active_city = raw_city if raw_city in ["zgc", "sv"] else "zgc"
	st.sv_opened = bool(d.get("sv_opened", false))
	st.sv_open_mode = String(d.get("sv_open_mode", ""))
	st.sv_free_rent_until = _safe_int(d.get("sv_free_rent_until", 0), 0, 0, 1000000)
	st.sv_blueprints = _dup_record_array(d, "sv_blueprints")
	st.sv_blueprints_done = _safe_int(d.get("sv_blueprints_done", 0), 0, 0, 10000)
	var dto_v: Variant = d.get("domestic_tender_offer", {})
	st.domestic_tender_offer = (dto_v as Dictionary).duplicate(true) if dto_v is Dictionary else {}
	var dta_v: Variant = d.get("domestic_tender_active", {})
	st.domestic_tender_active = (dta_v as Dictionary).duplicate(true) if dta_v is Dictionary else {}
	st.sv_relay_launches = _safe_int(d.get("sv_relay_launches", 0), 0, 0, 10000)
	st.sv_bubble_deals = _safe_int(d.get("sv_bubble_deals", 0), 0, 0, 1000)
	st.sv_bubble_dealt_ids = _dup_dict(d, "sv_bubble_dealt_ids")
	st.tender_wins_count = _safe_int(d.get("tender_wins_count", 0), 0, 0, 10000)
	st.offshore_structure = bool(d.get("offshore_structure", false))
	st.offshore_setup_until = _safe_int(d.get("offshore_setup_until", 0), 0, 0, 1000000)
	st.strategic_vc = _dup_dict(d, "strategic_vc")
	st.vc_rounds_done = _safe_int(d.get("vc_rounds_done", 0), 0, 0, 20)
	st.last_vc_round_turn = _safe_int(d.get("last_vc_round_turn", -99), -99, -99, 1000000)
	st.last_vc_round_rev12 = _safe_int(d.get("last_vc_round_rev12", 0), 0, 0, 1000000000000000)
	var raw_lv: String = String(d.get("listing_venue", ""))
	st.listing_venue = raw_lv if raw_lv in ["zgc", "na", "dual", "privatized"] else ("zgc" if st.ipo_completed else "")
	st.hk_secondary_listed = bool(d.get("hk_secondary_listed", false))
	st.inst_trust = _safe_int(d.get("inst_trust", 60), 60, 0, 100)
	st.last_clean_audit_turn = _safe_int(d.get("last_clean_audit_turn", -99), -99, -99, 1000000)
	st.short_war = _dup_dict(d, "short_war")
	st.short_wars_won = _safe_int(d.get("short_wars_won", 0), 0, 0, 100)
	st.short_wars_total = _safe_int(d.get("short_wars_total", 0), 0, 0, 100)
	st.last_short_war_end_turn = _safe_int(d.get("last_short_war_end_turn", -99), -99, -99, 1000000)
	st.insider_blackout_until = _safe_int(d.get("insider_blackout_until", 0), 0, 0, 1000000)
	st.buyback_reissue_lock_until = _safe_int(d.get("buyback_reissue_lock_until", 0), 0, 0, 1000000)
	st.ach_cache_score = _safe_int(d.get("ach_cache_score", 0), 0, 0, 200)
	st.ach_cache_grade = String(d.get("ach_cache_grade", "C"))
	st.ach_cache_pillars = _safe_int(d.get("ach_cache_pillars", 0), 0, 0, 10)
	st.ach_hint_flags = _dup_dict(d, "ach_hint_flags")
	st.notice_budget_month = _dup_dict(d, "notice_budget_month")
	st.wind_rumors = _dup_record_array(d, "wind_rumors")
	var raw_mandate: String = String(d.get("strategic_mandate", "balanced"))
	st.strategic_mandate = raw_mandate if raw_mandate in ["balanced", "cash_discipline", "rd_surge", "global_blitz", "capital_steward"] else "balanced"
	st.mandate_locked_quarter = _safe_int(d.get("mandate_locked_quarter", -1), -1, -1, 10000000)
	st.mandate_non_default_quarters = _safe_int(d.get("mandate_non_default_quarters", 0), 0, 0, 1000000)
	st.profitable_streak_months = _safe_int(d.get("profitable_streak_months", 0), 0, 0, 1000000)
	st.sp_releases_count = _safe_int(d.get("sp_releases_count", 0), 0, 0, 1000000)
	st.global_odm_offers = _dup_record_array(d, "global_odm_offers")
	st.global_odm_active = _dup_record_array(d, "global_odm_active")
	st.odm_contracts_completed = _safe_int(d.get("odm_contracts_completed", 0), 0, 0, 1000000)
	for op_v in st.own_products:
		var op_d: Dictionary = op_v as Dictionary
		if bool(op_d.get("sp_patched", false)) and int(op_d.get("sp_count", 0)) == 0:
			op_d["sp_count"] = 1
			op_d["sp_life_bonus"] = 0
		else:
			op_d["sp_life_bonus"] = clampi(int(op_d.get("sp_life_bonus", 0)), 0, 12)
		if not op_d.has("sv_joint_signed"):
			op_d["sv_joint_signed"] = false
	st.guide_paused = d.get("guide_paused") is bool and bool(d.guide_paused)
	TradeContracts.restore(st, _dup_dict(d, "contract_book"))
	if sv < 4:
		GlobalTradeSim.ensure_nodes(st)
		var ym_mig: int = st.year * 100 + st.month
		if st.year >= 1994 and st.trade_export_license.is_empty():
			st.trade_export_license = "self" if ym_mig >= 200407 else "proxy"
		if ym_mig >= 199807 and not st.story_flags.has("anti_smuggling_1998"):
			st.story_flags["anti_smuggling_1998"] = true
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
		if FileAccess.file_exists(old_path):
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
	# 临时文件和目标文件在同一目录。改名失败时绝不能以 WRITE 截断原档。
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	return false



func save_to_file(path: String) -> bool:
	var payload: Dictionary = to_dict()
	payload["saved_unix"] = int(Time.get_unix_time_from_system())
	payload["saved_at"] = Time.get_datetime_string_from_system(false, true).left(16)
	var text: String = JSON.stringify(payload)
	return _write_bytes_atomic(path, text.to_utf8_buffer())


# 槽位展示、实际加载和备份轮转使用同一份磁盘校验。可选字段仍由 from_dict 补全。
static func _read_save_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"exists": false, "error": "无法读取存档文件"}
	var bytes := f.get_buffer(f.get_length())
	f.close()
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK or not (json.data is Dictionary):
		return {"exists": false, "error": "存档文件已损坏，无法解析"}
	var d: Dictionary = json.data
	var sv: int = _safe_int(d.get("save_version", 1), 1, 1, 1000000)
	if sv < MIN_SAVE_VERSION:
		return {"exists": false, "legacy_version": sv, "error": "旧版 v%d 存档（v3.0 全新架构不兼容，请开启新局或覆盖）" % sv}
	if sv > SAVE_VERSION:
		return {"exists": false, "future_version": sv, "error": "更新版本 v%d 存档（当前 v%d 无法读取）" % [sv, SAVE_VERSION]}
	if not (d.get("company_name") is String) or String(d["company_name"]).strip_edges().is_empty():
		return {"exists": false, "error": "存档缺少公司名称"}
	for key in ["year", "month", "turn_index", "cash", "rng_seed"]:
		var value: Variant = d.get(key)
		if not (value is int or value is float) or not is_finite(float(value)) or float(value) != floor(float(value)):
			return {"exists": false, "error": "存档关键字段缺失或无效（%s）" % key}
	if int(d.year) < 1984 or int(d.year) > 9999 or int(d.month) < 1 or int(d.month) > 12 or int(d.turn_index) < 0:
		return {"exists": false, "error": "存档日期或回合无效"}
	return {"exists": true, "data": d, "bytes": bytes, "path": path}


static func _read_slot(path: String) -> Dictionary:
	if FileAccess.file_exists(path):
		return _read_save_file(path)
	# 两次改名之间中断时优先恢复已提交的旧档。首次存盘中断则尝试完整的临时档。
	for suffix in [".old", ".tmp"]:
		var candidate: String = path + suffix
		if not FileAccess.file_exists(candidate):
			continue
		var result := _read_save_file(candidate)
		if not result.exists:
			continue
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(candidate), ProjectSettings.globalize_path(path)) == OK:
			result.path = path
		return result
	return {"exists": false}


func save_autosave(primary_path: String = AUTOSAVE_PATH, backup_path: String = AUTOSAVE_BACKUP_PATH, rotate_backup: bool = true) -> bool:
	if rotate_backup and not backup_path.is_empty():
		var prev := _read_slot(primary_path)
		if prev.exists and not _write_bytes_atomic(backup_path, prev.bytes):
			return false
	return save_to_file(primary_path)


static func load_from_file(path: String) -> GameState:
	var result := _read_slot(path)
	if not result.exists:
		last_load_error = String(result.get("error", "存档文件不存在。"))
		return null
	return from_dict(result.data)


static func slot_meta(path: String) -> Dictionary:
	var result := _read_slot(path)
	if not result.exists:
		return result
	var d: Dictionary = result.data
	var yr: int = _safe_int(d.get("year", 1984), 1984, 1984, 9999)
	var mo: int = _safe_int(d.get("month", 1), 1, 1, 12)
	var unix_t: int = _safe_int(d.get("saved_unix", 0), 0, 0, 9223372036854775807)
	if unix_t <= 0:
		unix_t = int(FileAccess.get_modified_time(result.path))
	var saved_at_s: String = String(d.get("saved_at", ""))
	if saved_at_s.is_empty() and unix_t > 0:
		saved_at_s = Time.get_datetime_string_from_unix_time(unix_t, true).left(16)
	var background := String(d.get("protagonist_id", "speculator"))
	return {
		"exists": true,
		"company_name": String(d.get("company_name", "华德科技公司")),
		"founder_name": resolve_founder_name(d.get("founder_name"), background),
		"founder_talent_id": resolve_founder_talent(d.get("founder_talent_id"), background),
		"date": "%d年%02d月" % [yr, mo],
		"cash": _safe_int(d.get("cash", 100000), 100000, -1000000000000000, 1000000000000000),
		"ipo": bool(d.get("ipo_completed", false)),
		"turn_index": _safe_int(d.get("turn_index", 0), 0, 0, 1000000),
		"saved_unix": unix_t,
		"saved_at": saved_at_s,
	}


# ════════════════════════════════════════════════════════════════════════════
# 现金写入收口契约（B3）
#
# 现金的唯一写入口。此前 188 处 `state.cash += / -=` 散落在 22 个模块里，
# 「改现金」与「记账」是两步、且顺序/符号各写各的 —— 漏账、双扣、符号记反
# 都无法被任何守卫发现。本契约把两者绑成一次调用。
#
# ★ 物理落点是 GameState 的实例方法，而不是独立的 CashService 类：
#   独立类带 `state: GameState` 类型标注会立即制造 game_state ↔ cash_service 二环，
#   正好违反本次要立的 R2；且现有范式 add_reputation / record_ledger 本来就是
#   GameState 实例方法。
#
# ★ 本批（B3）只提供入口 + 测试，**不改任何调用点** —— 188 处裸写保持原样，
#   可独立验收、独立回滚。迁移属 B4a-d。
# ════════════════════════════════════════════════════════════════════════════

# 现金事务令牌表：{token: {kind, delta, bucket, reason}}。
# 实例字段而非 static var —— static var 是脚本级进程全局，会跨存档/跨局/跨测试泄漏。
# ★ 不入存档：to_dict 不写、from_dict 不读（事务是瞬态的，读档后不得复活）。
var cash_txn: Dictionary = {}
var cash_txn_seq: int = 0

const CASH_EXCEPTIONS_PATH: String = "res://core/_arch/cash_exceptions.json"
const TXN_KIND_RESERVE: String = "reserve"
const TXN_KIND_DEFER: String = "defer"


# 读取「刻意不记账」白名单里的 reason 集合。
# ★ 只认非下划线键 —— `_rule` / `_rule_note` / `_line_numbers_note` 是元数据，
#   若把它们当成合法 reason，「忘记记账」会被静默放行，白名单就废了。
static func _cash_exception_reasons() -> Array[String]:
	var out: Array[String] = []
	if not FileAccess.file_exists(CASH_EXCEPTIONS_PATH):
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CASH_EXCEPTIONS_PATH))
	if not (parsed is Dictionary):
		return out
	var d: Dictionary = parsed
	for k in d.keys():
		var key: String = String(k)
		if not key.begins_with("_"):
			out.append(key)
	return out


# apply_cash 的 bucket / reason 校验。合法返回空串，否则返回拒绝原因。
# 校验失败一律 push_warning + 拒绝变更（现金不变、不记账），**不用 push_error / assert**：
# push_error 产出的 `ERROR:` 行会被 tools/ci_suite_verdict.py 的 ERROR_RE 命中，
# 使「设计内的正常拒绝」被判成崩溃类失败（实测验证）。
static func _cash_reject_reason(bucket: String, reason: String) -> String:
	if bucket == "":
		if reason == "":
			return "bucket 为空时必须给出 opts.reason"
		if not (reason in _cash_exception_reasons()):
			return "reason 未登记在 core/_arch/cash_exceptions.json：" + reason
		return ""
	if not LedgerBuckets.is_valid(bucket):
		return "非法桶名：" + bucket
	return ""


# ── 核心写入口 ──────────────────────────────────────────────────────────────
# 现金唯一写入口。delta > 0 入账，delta < 0 出账，返回变更后的现金余额。
#
# bucket: LedgerBuckets 的 20 个合法桶名之一；"" 表示本笔不记账，
#         此时 opts.reason 必须在 core/_arch/cash_exceptions.json 白名单内。
# opts:   "reason" (String) 审计理由；bucket == "" 时必填
#         "defer"  (bool)   true = 现金立即变动、账桶延迟到 commit_deferred_cash
#         "allow_negative" (bool, 默认 true) false = 结果现金 < 0 则拒绝本次变更
#
# ★ 记账符号口径由 LedgerBuckets.ledger_amount 按桶给出，**本方法不得自行判断**：
#   成本桶记正的数量级（cash -= X ⇒ 桶 +X），收入桶与 non_operating 记 delta 本身。
#   若这里直接 record_ledger(bucket, delta)，全部成本类写点会记反符号。
#
# 校验失败 ⇒ push_warning + 返回当前 cash（现金不变、不记账、不抛错）。
func apply_cash(delta: int, bucket: String = "", opts: Dictionary = {}) -> int:
	var reason: String = String(opts.get("reason", ""))
	var reject: String = _cash_reject_reason(bucket, reason)
	if reject != "":
		push_warning("apply_cash rejected: " + reject)
		return cash
	if delta == 0:
		return cash
	if not bool(opts.get("allow_negative", true)) and cash + delta < 0:
		push_warning("apply_cash rejected: 结果现金为负且 allow_negative=false")
		return cash
	cash += delta
	if bucket != "" and not bool(opts.get("defer", false)):
		record_ledger(bucket, LedgerBuckets.ledger_amount(bucket, delta))
	return cash


# ── 预留型事务（S3 成对回滚）────────────────────────────────────────────────
# 先按 delta 变动现金并返回令牌（> 0）；失败时 rollback_cash_reserve 原路退回
# 且不记账；成功时 commit_cash_reserve 按令牌记录的桶确认记账。
#
# ★ delta 带符号（与 apply_cash 同构）：delta < 0 = 预留支出（先扣现金）；
#   delta > 0 = 预留入账（先垫高现金）。过桥债 progression_sim.gd:530 是后者
#   —— 照「amount 恒为正 + 先扣现金」实现会把过桥债反向扣掉。
#
# delta == 0 或校验失败 ⇒ 返回 0（令牌恒 > 0，0 即失败信号）。
func reserve_cash(delta: int, bucket: String = "", opts: Dictionary = {}) -> int:
	if delta == 0:
		return 0
	var reason: String = String(opts.get("reason", ""))
	var reject: String = _cash_reject_reason(bucket, reason)
	if reject != "":
		push_warning("reserve_cash rejected: " + reject)
		return 0
	if not bool(opts.get("allow_negative", true)) and cash + delta < 0:
		push_warning("reserve_cash rejected: 结果现金为负且 allow_negative=false")
		return 0
	cash += delta
	cash_txn_seq += 1
	var token: int = cash_txn_seq
	cash_txn[token] = {"kind": TXN_KIND_RESERVE, "delta": delta, "bucket": bucket, "reason": reason}
	return token


# 确认预留：按令牌记录的 bucket 记账。令牌不存在/已失效 ⇒ false。
func commit_cash_reserve(token: int) -> bool:
	if not cash_txn.has(token):
		return false
	var txn: Dictionary = cash_txn[token]
	if String(txn.get("kind", "")) != TXN_KIND_RESERVE:
		return false
	cash_txn.erase(token)
	var bucket: String = String(txn.get("bucket", ""))
	if bucket != "":
		var delta: int = int(txn.get("delta", 0))
		record_ledger(bucket, LedgerBuckets.ledger_amount(bucket, delta))
	return true


# 回滚预留：退回 delta 的相反数，**不记账**。令牌不存在/已失效 ⇒ false。
func rollback_cash_reserve(token: int) -> bool:
	if not cash_txn.has(token):
		return false
	var txn: Dictionary = cash_txn[token]
	if String(txn.get("kind", "")) != TXN_KIND_RESERVE:
		return false
	cash_txn.erase(token)
	cash -= int(txn.get("delta", 0))
	return true


# ── 延迟记账型（S1/S2）──────────────────────────────────────────────────────
# 现金立即变动，账桶稍后由调用方决定。返回 pending_id（> 0）。
# commit_deferred_cash 把这笔金额记入指定桶；
# discard_deferred_cash 放弃记账（**现金不回滚**）。
func defer_cash(delta: int, opts: Dictionary = {}) -> int:
	if delta == 0:
		return 0
	if not bool(opts.get("allow_negative", true)) and cash + delta < 0:
		push_warning("defer_cash rejected: 结果现金为负且 allow_negative=false")
		return 0
	cash += delta
	cash_txn_seq += 1
	var pending_id: int = cash_txn_seq
	cash_txn[pending_id] = {
		"kind": TXN_KIND_DEFER, "delta": delta, "bucket": "", "reason": String(opts.get("reason", "")),
	}
	return pending_id


# 把延迟的金额记入指定桶。pending_id 不存在/已失效/桶名非法 ⇒ false（现金不变）。
func commit_deferred_cash(pending_id: int, bucket: String) -> bool:
	if not cash_txn.has(pending_id):
		return false
	var txn: Dictionary = cash_txn[pending_id]
	if String(txn.get("kind", "")) != TXN_KIND_DEFER:
		return false
	if not LedgerBuckets.is_valid(bucket):
		push_warning("commit_deferred_cash rejected: 非法桶名：" + bucket)
		return false
	cash_txn.erase(pending_id)
	var delta: int = int(txn.get("delta", 0))
	record_ledger(bucket, LedgerBuckets.ledger_amount(bucket, delta))
	return true


# 放弃延迟记账：令牌作废，**现金不回滚**。
func discard_deferred_cash(pending_id: int) -> bool:
	if not cash_txn.has(pending_id):
		return false
	var txn: Dictionary = cash_txn[pending_id]
	if String(txn.get("kind", "")) != TXN_KIND_DEFER:
		return false
	cash_txn.erase(pending_id)
	return true


# ── 初始化专用（不是「变更」）────────────────────────────────────────────────
# 仅用于读档与开局赋值（game_state.gd 的 from_dict、turn_engine.gd:112）。
# 独立于 apply_cash，避免把「置值」误记进账桶。
func set_cash_initial(value: int) -> void:
	cash = value
