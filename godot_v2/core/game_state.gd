class_name GameState
extends RefCounted

const SAVE_VERSION: int = 3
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
# 提前退休可留下阶段战绩，但正式通关/破产必须能再写入一次最终结果。
var hof_terminal_recorded: bool = false
var leased_rep_awarded: Dictionary = {}

# Stage 3 (v2.3) 扩展：三部门设施、战略并购、卖场客流溢出统计
var office_facilities: Dictionary = {"lab": 0, "sales": 0, "mgmt": 0}
var acquired_rival_ids: Dictionary = {}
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
# v3.0 运营自动驾驶扩展：智能公允调价（每月结算前自动按当季行情与竞争力校准售价）
var auto_fair_pricing: bool = false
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
	var gross_nw: int = cash - debt + stock_v + estate_v + inv_v
	# 定向增发引入外部机构股权后，创始人真实净资产按剩余股比折算（未增发时 100% 不变）
	var ext_pct: float = clampf(ipo_external_equity_pct, 0.0, 0.45)
	var nw: int = int(round(float(gross_nw) * (1.0 - ext_pct))) if (ext_pct > 0.0001 and gross_nw > 0) else gross_nw
	return {
		"cash": cash,
		"debt": debt,
		"stock_value": stock_v,
		"estate_value": estate_v,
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
		# 保留最早的 5 条开局/奠基里程碑，从倒数第 6 条位置裁剪，避免 43 年终局挤掉 1984 创业原点
		var tail_keep: Array = chronicle.slice(chronicle.size() - 5)
		chronicle = chronicle.slice(0, 55) + tail_keep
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


func auto_restock_active() -> bool:
	return auto_restock_enabled or auto_ops_mode >= 1


func auto_orders_active() -> bool:
	return auto_ops_mode >= 2


func auto_renew_active() -> bool:
	return auto_renew_agencies or auto_ops_mode >= 3


func auto_raise_active() -> bool:
	return auto_ops_mode >= 3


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
		"cash": cash,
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
		"hof_terminal_recorded": hof_terminal_recorded,
		"leased_rep_awarded": leased_rep_awarded.duplicate(true),
		"office_facilities": office_facilities.duplicate(true),
		"acquired_rival_ids": acquired_rival_ids.duplicate(true),
		"ma_deals_done": ma_deals_done,
		"last_store_overflow_pct": last_store_overflow_pct,
		"last_store_load": last_store_load,
		"last_store_cap": last_store_cap,
		"auto_renew_agencies": auto_renew_agencies,
		"auto_restock_enabled": auto_restock_enabled,
		"auto_ops_mode": auto_ops_mode,
		"auto_fair_pricing": auto_fair_pricing,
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
	if not (value is int or value is float or value is String):
		return fallback
	var number: int = int(value)
	return clampi(number, low, high)


static func _safe_float(value: Variant, fallback: float, low: float, high: float) -> float:
	if not (value is int or value is float or value is String):
		return fallback
	var number: float = float(value)
	if is_nan(number) or is_inf(number):
		return fallback
	return clampf(number, low, high)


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
	var st: GameState = GameState.new()
	st.year = _safe_int(d.get("year", 1984), 1984, 1984, 9999)
	st.month = _safe_int(d.get("month", 1), 1, 1, 12)
	st.turn_index = _safe_int(d.get("turn_index", 0), 0, 0, 1000000)
	st.rng_seed = _safe_int(d.get("rng_seed", 19840101), 19840101, -1000000000, 1000000000)
	st.company_name = String(d.get("company_name", "华德科技公司"))
	st.protagonist_id = String(d.get("protagonist_id", "speculator"))
	st.protagonist_title = String(d.get("protagonist_title", "南下商海实业客"))
	st.cash = _safe_int(d.get("cash", 100000), 100000, -1000000000000000, 1000000000000000)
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
	if st.temp_sales_penalty <= 0.0 and raw_boost < 0.0:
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
	st.staff = _dup_record_array(d, "staff")
	st.hired_talent_ids = _dup_dict(d, "hired_talent_ids")
	st.agencies = _dup_record_array(d, "agencies")
	st.active_projects = _dup_record_array(d, "active_projects")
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
		max_inb_id = maxi(max_inb_id, int((im_r as Dictionary).get("id", 0)))
	st.next_inbox_id = maxi(max_inb_id + 1, _safe_int(d.get("next_inbox_id", 1), 1, 1, 100000000))
	st.oem_contracts = _dup_record_array(d, "oem_contracts")
	st.factory_used_this_month = _safe_int(d.get("factory_used_this_month", 0), 0, 0, 1000000000)
	st.outsource_used_this_month = _safe_int(d.get("outsource_used_this_month", 0), 0, 0, 1000000000)
	# 旧存档无按厂分账字段时按空账本迁移（缺失的厂视为本月零接单）
	var obf_raw: Variant = d.get("outsource_used_by_foundry", {})
	st.outsource_used_by_foundry = _dup_dict(d, "outsource_used_by_foundry") if (obf_raw is Dictionary) else {}
	st.total_oem_profit = _safe_int(d.get("total_oem_profit", 0), 0, 0, 1000000000000000)
	st.last_debt_rep_year = _safe_int(d.get("last_debt_rep_year", 0), 0, 0, 9999)
	st.debt_cycle_peak = maxi(st.debt, _safe_int(d.get("debt_cycle_peak", st.debt), st.debt, 0, 1000000000000000))
	st.spy_last_turn_by_op = _dup_dict(d, "spy_last_turn_by_op")
	st.category_max_version = _dup_dict(d, "category_max_version")
	st.history = _dup_record_array(d, "history")
	st.last_month_summary = _dup_dict(d, "last_month_summary")
	st.stocks = _dup_record_array(d, "stocks")
	st.stock_realized_profit = _safe_int(d.get("stock_realized_profit", 0), 0, -1000000000000000, 1000000000000000)
	st.ipo_completed = bool(d.get("ipo_completed", false))
	st.ipo_valuation = _safe_int(d.get("ipo_valuation", 0), 0, 0, 1000000000000000)
	st.ipo_year = _safe_int(d.get("ipo_year", 0), 0, 0, 9999)
	st.legal_shield_active = bool(d.get("legal_shield_active", false))
	st.intel_reports = _dup_record_array(d, "intel_reports")
	st.active_lawsuits = _dup_record_array(d, "active_lawsuits")
	st.poach_discount_ids = _dup_dict(d, "poach_discount_ids")
	st.poach_talks = _dup_dict(d, "poach_talks")
	st.spy_ops_done = _safe_int(d.get("spy_ops_done", 0), 0, 0, 1000000)
	st.lawsuits_won = _safe_int(d.get("lawsuits_won", 0), 0, 0, 1000000)
	st.pending_era_event = _dup_dict(d, "pending_era_event")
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
	st.hof_recorded = bool(d.get("hof_recorded", false))
	st.hof_terminal_recorded = bool(d.get("hof_terminal_recorded", st.hof_recorded and (st.bankrupt or st.completed_43_years)))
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
	st.ma_deals_done = _safe_int(d.get("ma_deals_done", 0), 0, 0, 1000000)
	st.last_store_overflow_pct = _safe_int(d.get("last_store_overflow_pct", 0), 0, 0, 999)
	st.last_store_load = _safe_int(d.get("last_store_load", 0), 0, 0, 1000000000)
	st.last_store_cap = _safe_int(d.get("last_store_cap", 0), 0, 0, 1000000000)
	st.auto_renew_agencies = bool(d.get("auto_renew_agencies", false))
	st.auto_restock_enabled = bool(d.get("auto_restock_enabled", false))
	if d.has("auto_ops_mode"):
		st.auto_ops_mode = _safe_int(d.get("auto_ops_mode", 0), 0, 0, 3)
	else:
		st.auto_ops_mode = 1 if st.auto_restock_enabled else 0
	st.auto_fair_pricing = bool(d.get("auto_fair_pricing", false))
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
	st.distributor_policy = _safe_int(d.get("distributor_policy", 0), 0, 0, 2)
	st.vendor_sales_history = _dup_dict(d, "vendor_sales_history")
	st.holding_high_annual_rate = _safe_float(d.get("holding_high_annual_rate", 0.014), 0.014, 0.0, 0.50)
	st.ever_owned_landmarks = _dup_dict(d, "ever_owned_landmarks")
	for os_eo in st.owned_sites:
		var os_d: Dictionary = os_eo as Dictionary
		if String(os_d.get("mode", "")) == "owned":
			st.record_owned_landmark(int(os_d.get("landmark_id", -1)))
	st.scenario_id = String(d.get("scenario_id", "1984"))
	st.start_year = _safe_int(d.get("start_year", 1984), 1984, 1984, 9999)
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
		if ov_id in ["sea", "eu", "na"] and not clean_ov.has(ov_id):
			clean_ov.append(ov_id)
	st.overseas_markets = clean_ov
	st.overseas_revenue_total = _safe_int(d.get("overseas_revenue_total", 0), 0, 0, 1000000000000000)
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
	var text: String = JSON.stringify(payload)
	return _write_bytes_atomic(path, text.to_utf8_buffer())


func save_autosave(primary_path: String = AUTOSAVE_PATH, backup_path: String = AUTOSAVE_BACKUP_PATH, rotate_backup: bool = true) -> bool:
	if rotate_backup and not backup_path.is_empty() and FileAccess.file_exists(primary_path):
		var prev_bytes: PackedByteArray = FileAccess.get_file_as_bytes(primary_path)
		if prev_bytes.size() > 16:
			# 轮转前校验旧主档 JSON 合法性，防止已损坏主档覆盖最后一份完好备份
			var check_json: JSON = JSON.new()
			if check_json.parse(prev_bytes.get_string_from_utf8()) == OK and check_json.data is Dictionary:
				var check_state: GameState = GameState.from_dict(check_json.data as Dictionary)
				if check_state != null:
					_write_bytes_atomic(backup_path, prev_bytes)
	return save_to_file(primary_path)


static func load_from_file(path: String) -> GameState:
	last_load_error = ""
	if not FileAccess.file_exists(path):
		last_load_error = "存档文件不存在。"
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		last_load_error = "无法打开存档文件。"
		return null
	var raw_txt: String = f.get_as_text()
	f.close()
	var json: JSON = JSON.new()
	if json.parse(raw_txt) == OK and json.data is Dictionary:
		return GameState.from_dict(json.data as Dictionary)
	last_load_error = "存档文件内容已损坏，无法解析。"
	return null


static func slot_meta(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"exists": false}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"exists": false, "error": "无法读取存档文件"}
	var raw_txt: String = f.get_as_text()
	f.close()
	var json: JSON = JSON.new()
	if json.parse(raw_txt) != OK or not (json.data is Dictionary):
		return {"exists": false, "error": "存档文件已损坏，无法解析"}
	var d: Dictionary = json.data as Dictionary
	var sv: int = _safe_int(d.get("save_version", 1), 1, 1, 1000000)
	if sv < MIN_SAVE_VERSION:
		return {"exists": false, "legacy_version": sv, "error": "旧版 v%d 存档（v3.0 全新架构不兼容，请开启新局或覆盖）" % sv}
	if sv > SAVE_VERSION:
		return {"exists": false, "future_version": sv, "error": "更新版本 v%d 存档（当前 v%d 无法读取）" % [sv, SAVE_VERSION]}
	var yr: int = _safe_int(d.get("year", 1984), 1984, 1984, 9999)
	var mo: int = _safe_int(d.get("month", 1), 1, 1, 12)
	var unix_t: int = _safe_int(d.get("saved_unix", 0), 0, 0, 9223372036854775807)
	if unix_t <= 0:
		unix_t = int(FileAccess.get_modified_time(path))
	var saved_at_s: String = String(d.get("saved_at", ""))
	if saved_at_s.is_empty() and unix_t > 0:
		saved_at_s = Time.get_datetime_string_from_unix_time(unix_t, true).left(16)
	return {
		"exists": true,
		"company_name": String(d.get("company_name", "华德科技公司")),
		"date": "%d年%02d月" % [yr, mo],
		"cash": _safe_int(d.get("cash", 100000), 100000, -1000000000000000, 1000000000000000),
		"ipo": bool(d.get("ipo_completed", false)),
		"turn_index": _safe_int(d.get("turn_index", 0), 0, 0, 1000000),
		"saved_unix": unix_t,
		"saved_at": saved_at_s,
	}
