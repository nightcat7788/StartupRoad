extends SceneTree

# P1 回归套件：复现与验证经营和交互缺陷。
# 每条断言编码「正确行为」——修复前应失败（坐实触发条件），修复后应全部通过。
# 只读用户存档：仅使用当前为空的存档槽 3，跑完即删除；不触碰 slot1/slot2/自动存档。

var _passed: int = 0
var _failed: int = 0
var _failures: Array = []
var _step: int = 0

const SLOT3_PATH: String = "user://zgc_v2_slot3.json"


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_failures.append(label)
		printerr("[P1 FAIL] %s" % label)


class Noop:
	func any(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
		pass


class Recorder:
	var calls: Array = []

	func save_slot(slot: int = -1) -> void:
		calls.append(["save", slot])

	func load_slot(slot: int = -1) -> void:
		calls.append(["load", slot])

	func retire(_a: Variant = null) -> void:
		calls.append(["retire", 0])

	func count(kind: String) -> int:
		var n: int = 0
		for c in calls:
			if String(c[0]) == kind:
				n += 1
		return n


class FailingState extends GameState:
	func save_to_file(_path: String) -> bool:
		return false


func _find_button(node: Node, substr: String) -> Button:
	if node is Button and (node as Button).text.find(substr) != -1:
		return node as Button
	for ch in node.get_children():
		var found: Button = _find_button(ch, substr)
		if found != null:
			return found
	return null


func _has_action_or_menu_item(node: Node, substr: String) -> bool:
	if node is Button and (node as Button).text.find(substr) != -1:
		return true
	if node is MenuButton:
		var pop: PopupMenu = (node as MenuButton).get_popup()
		for i in range(pop.item_count):
			if not pop.is_item_separator(i) and pop.get_item_text(i).find(substr) != -1:
				return true
	for ch in node.get_children():
		if _has_action_or_menu_item(ch, substr):
			return true
	return false


func _own_product(pid: int, sell_price: int, channel: int = 0, stock: int = 300) -> Dictionary:
	return {
		"id": pid, "name": "P1回归品", "category_id": 0, "kind": "software", "version": 1,
		"weighted_score": 80, "quality": 80, "dim_names": ["易用", "性能", "稳定"], "dim_scores": [79, 80, 81],
		"base_price": sell_price, "sell_price": sell_price, "unit_cost": 200, "stock": stock,
		"awareness": 60.0, "protection_level": 1, "sales_channel": channel, "bug_risk": 0,
		"packaging_upgraded": false, "sp_patched": false, "age_months": 2, "dev_cost": 50000,
		"total_gross_profit": 0, "total_revenue": 0, "total_sold": 0, "ad_tier": 0,
		"roi_break_even_notified": false, "blockbuster_notified": false,
		"upgrade_wave_months": 0, "upgrade_wave_boost": 0.0, "launch_hype_months": 0, "launch_hype_boost": 0.0,
		"focus_extra_life": 0, "focus_trait": "",
	}


func _agency(pid: int, nm: String, months_left: int, retired: bool) -> Dictionary:
	return {
		"pid": pid, "name": nm, "stock": 40, "months_left": months_left, "cost_price": 500,
		"retail_price": 900, "sell_price": 900, "max_price": 1500, "sign_fee": 4000,
		"awareness": 50.0, "ad_tier": 0, "retired": retired, "exclusive": false, "is_rival_agency": false,
	}


# ---------------------------------------------------------------- P1-1
func _t1_batch_buttons(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "P1-1批量管家", 9101)
	var pids: Array = []
	for p in data.catalog_products:
		var rel: int = int(p.get("release_month", 0))
		var ret: int = int(p.get("retire_month", 0))
		if rel <= st.turn_index and ret > st.turn_index + 24:
			pids.append(int(p["pid"]))
		if pids.size() >= 2:
			break
	_assert(pids.size() >= 2, "P1-1 前置：存在 2 款在售商品")
	st.agencies.append(_agency(int(pids[0]), "临期代理", 2, false))
	st.agencies.append(_agency(int(pids[1]), "停产代理", 8, true))
	var sum: Dictionary = MarketSim.agency_attention_summary(st, data)
	_assert(int(sum.get("expiring_count", 0)) == 1, "P1-1 汇总必须给出 expiring_count=1（UI 读的就是这个键）")
	_assert(int(sum.get("retired_count", 0)) == 1, "P1-1 汇总必须给出 retired_count=1（UI 读的就是这个键）")
	_assert(int(sum.get("expiring_renew_cost", 0)) > 0, "P1-1 汇总必须给出 expiring_renew_cost>0")
	var body: VBoxContainer = VBoxContainer.new()
	root.add_child(body)
	var rec: Noop = Noop.new()
	MarketShelfView.render(body, st, data, rec.any, rec.any, rec.any, rec.any, rec.any)
	_assert(_has_action_or_menu_item(body, "一键续约临期"), "P1-1 货架必须渲染出『一键续约临期』操作入口（修复前永不出现）")
	_assert(_has_action_or_menu_item(body, "批量清仓停产"), "P1-1 货架必须渲染出『批量清仓停产』操作入口（修复前永不出现）")
	body.free()


# ---------------------------------------------------------------- P1-2
func _t2_settle_guard(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "P1-2和解", 9102)
	st.cash = 1000
	st.active_lawsuits.append({"id": 9001, "kind": "defense", "claim_amount": 500000, "opponent": "测试友商", "reason": "专利诉讼", "months_left": 3})
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var r: Dictionary = RivalrySim.resolve_lawsuit(st, 9001, "settle", rng)
	_assert(not bool(r.get("ok", false)), "P1-2 现金不足时被告和解必须被拒绝（修复前直接扣成负数）")
	_assert(st.cash == 1000, "P1-2 现金不足时不得扣款（实测 cash=%d）" % st.cash)
	_assert(st.active_lawsuits.size() == 1, "P1-2 被拒绝的和解不得销案")


# ---------------------------------------------------------------- P1-3
func _t3_flash_sale(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "engineer", "P1-3特卖", 9103)
	st.cash = 5000000
	st.own_products.append(_own_product(9001, 1000, 0, 500))
	var r: Dictionary = MarketSim.start_own_flash_sale(st, 9001)
	_assert(bool(r.get("ok", false)) and int(st.own_products[0]["sell_price"]) == 750, "P1-3 前置：特卖开启后售价 75 折 = 750")
	TurnEngine.advance_month(st, data)
	var m1_rev: int = int(st.own_products[0].get("total_revenue", 0))
	TurnEngine.advance_month(st, data)
	var op: Dictionary = st.own_products[0]
	var m2_sold: int = int(op.get("last_month_sold", 0))
	var m2_rev: int = int(op.get("total_revenue", 0)) - m1_rev
	_assert(m2_sold > 0 and m2_rev == m2_sold * 750, "P1-3 第 2 月清仓结算必须按 75 折 750 元计价（实测 sold=%d rev=%d）" % [m2_sold, m2_rev])
	_assert(int(op.get("flash_sale_months", -1)) == 0, "P1-3 前置：2 个月后特卖结束")
	_assert(int(op.get("sell_price", 0)) == 1000, "P1-3 特卖结束后售价必须还原为 1000（修复前永久停在 %d）" % int(op.get("sell_price", 0)))
	var r2: Dictionary = MarketSim.start_own_flash_sale(st, 9001)
	_assert(bool(r2.get("ok", false)) and int(st.own_products[0]["sell_price"]) == 750, "P1-3 再次特卖必须从原价起算（修复前复利下探）")
	st.distributors.append(MarketSim.DISTRIBUTOR_CATALOG[0].duplicate())
	op.stock = 5000
	var promo_net := int(MarketSim.distributor_quote(st, op, {}).net_unit)
	TurnEngine.advance_month(st, data)
	TurnEngine.advance_month(st, data)
	var dealer: Dictionary = st.distributors[0]
	_assert(dealer.last_month_sold > 0 and dealer.last_month_rev == promo_net * dealer.last_month_sold and op.sell_price == 1000,
		"P1-3 特卖末月按预览净价结清分销，再恢复原价")
	st.reputation = 100
	st.rep_progress = 0.0
	st.add_reputation(5)
	_assert(st.rep_value() <= 100.0 and st.rep_last_delta >= 0.0, "P1-3 声望封顶 100 后不得溢出或报负增量（val=%.2f delta=%.2f）" % [st.rep_value(), st.rep_last_delta])


# ---------------------------------------------------------------- P1-4
func _t4_order_channel_fee(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "engineer", "P1-4渠道费", 9104)
	st.own_products.append(_own_product(9001, 1000, 2, 200))
	st.pending_orders.append({
		"id": 9001, "product_key": "own:9001", "product_name": "P1回归品", "client_name": "海淀高校",
		"qty": 10, "unit_price": 1000, "kind": "normal", "late": false,
	})
	var cash_before: int = st.cash
	var r: Dictionary = MarketSim.fulfill_order(st, 9001)
	var fee: float = float((MarketSim.SALES_CHANNELS[2] as Dictionary)["fee_rate"])
	var expected: int = 10 * int(round(1000.0 * (1.0 - fee)))
	_assert(bool(r.get("ok", false)), "P1-4 前置：订单可履约")
	_assert(int(r.get("revenue", 0)) == expected, "P1-4 订单回款必须扣渠道让利（期望 %d，修复前 %d）" % [expected, int(r.get("revenue", 0))])
	_assert(st.cash - cash_before == expected, "P1-4 现金入账必须与让利后回款一致")


func _t4_subscription_orders(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "订阅交付", 4411, 1, "2010")
	st.set_auto_ops_mode(0)
	st.cash = 50000000
	st.reset_month_ledger()
	var op := _own_product(710, 1000, 2, 10)
	op.merge({"business_model": "saas", "unit_cost": 100, "stock_cost": 1000}, true)
	st.own_products.append(op)
	var od := {"id": 1, "qty": 10, "unit_price": 1000, "product_key": "own:710", "client_name": "客户",
		"product_name": "软件", "kind": "tender", "expires_in": 3, "quoted_channel": 0}
	st.pending_orders.append(od)
	var before := st.cash
	var pv := MarketSim.order_fulfill_preview(st, od)
	var bid := MarketSim.tender_bid_preview(st, data, od)
	_assert(pv.gross_rev == 5500 and MarketSim.order_payout(st, od) == 5500 and bid.bid_total == 6160 and bid.extra_rev == 660, "订阅订单按签约渠道和首年折扣计算普通与冲标回款")
	var delivered := MarketSim.fulfill_order(st, 1)
	_assert(delivered.revenue == pv.gross_rev and pv.cloud_cost == 660 and st.cash - before == 4840 and pv.net_gain == st.cash - before, "订阅订单云成本与净入账匹配")
	_assert(pv.true_profit == 3840 and op.total_gross_profit == pv.true_profit and st.month_ledger.own_sw_order_rev == 5500, "软件订单实收仅入账一次，毛利含存货和云成本")
	st = GameState.from_dict(st.to_dict())
	op = st.own_products[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 335
	for i in 12:
		MarketSim.settle_monthly_market(st, data, rng, [])
		st.turn_index += 1
	_assert(op.saas_mrr_last == 0 and op.saas_cohorts.size() == 1 and op.saas_cohorts[0].age == 11, "订阅订单前 12 个月不重复收费")
	MarketSim.settle_monthly_market(st, data, rng, [])
	_assert(op.saas_mrr_last > 0 and op.saas_cohorts.is_empty(), "第 13 个月转入续费池")

	st.set_auto_ops_mode(2)
	st.protect_retail = false
	st.pending_orders.clear()
	st.pending_orders.append(od)
	od.quoted_channel = 2
	op.sales_channel = 0
	GameState.add_stock_with_cost(op, false, 10, 4500)
	var events := []
	pv = MarketSim.order_fulfill_preview(st, od)
	MarketSim._run_auto_orders_if_enabled(st, events, data)
	_assert(pv.true_profit < 0 and st.pending_orders.size() == 1 and events.is_empty(), "托管跳过扣除渠道费和云成本后亏损的订阅订单")
	GameState.consume_stock_cost(op, false, 10)
	GameState.add_stock_with_cost(op, false, 3, 300)
	before = st.cash
	pv = MarketSim.order_fulfill_preview(st, od)
	MarketSim._run_auto_orders_if_enabled(st, events, data)
	_assert(pv.deficit == 7 and pv.gross_rev == 4675 and pv.cloud_cost == 561 and pv.net_gain == st.cash - before, "订阅紧急补货按整单计算首年款和云成本")
	_assert(events.size() == 1 and events[0].amount == pv.net_gain and events[0].revenue == pv.gross_rev and st.month_ledger.own_sw_order_rev == 10175, "托管净额扣除补货与云成本，分项收入无重复")
	st.set_auto_ops_mode(0)
	GameState.add_stock_with_cost(op, false, 3000, 300000)
	st.distributors.append(MarketSim.DISTRIBUTOR_CATALOG[0].duplicate())
	var market := MarketSim.settle_monthly_market(st, data, rng, [])
	var first_month := 0
	for group in op.saas_cohorts:
		if group.signed_turn == st.turn_index and group.age == 0:
			first_month += int(group.subs)
	_assert(op.store_last_month_sold > 0 and market.dist_units > 0 and first_month == 10 + op.store_last_month_sold + market.dist_units, "同月订单、零售和分销的订阅均从签约月算起")


func _t4_order_revenue_sources(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "多类订单", 4411)
	st.set_auto_ops_mode(0)
	var hardware := _own_product(712, 2000, 2, 2)
	hardware.kind = "hardware"
	var agency := _agency(55, "华文汉字系统", 12, false)
	agency.merge({"stock": 2, "category_id": 0, "vendor": "华文"}, true)
	st.agencies.append(agency)
	st.own_products.append(_own_product(711, 1000, 1, 2))
	st.own_products.append(hardware)
	for item in [[1, "own:711", 1000], [2, "own:712", 2000], [3, "ag:55", 900]]:
		st.pending_orders.append({"id": item[0], "product_key": item[1], "unit_price": item[2],
			"qty": 2, "client_name": "客户", "product_name": "产品", "expires_in": 3})
	var result := MarketSim.fulfill_all_ready_orders(st)
	_assert(result.ok and result.count == 3 and result.revenue == 7040, "自研软件、硬件与代理订单可同时履约，渠道让利各扣一次")
	TurnEngine.advance_month(st, data)
	var report := st.last_month_summary
	_assert(report.own_sw_rev == 1840 and report.own_hw_rev == 3400 and report.agency_rev == 1800, "月结分别确认软件、硬件及代理订单收入")
	_assert(report.own_rev == 5240 and report.sales_revenue == 7040, "自研收入不含代理，商品总收入不重复记账")


func _t4_agency_expiry(data: DataLoader) -> void:
	for route in ["joint", "independent"]:
		var st := TurnEngine.create_new_game(data, "heir", "末月补货", 777)
		var ag := _agency(55, "华文汉字系统", 1, false)
		ag.merge({"category_id": 0, "vendor": "华文", "total_sold": 148, "last_month_sold": 15, "stock": 0}, true)
		st.agencies.append(ag)
		var result := MarketSim.execute_agency_leap(st, data, 0, route)
		if route == "joint":
			_assert(result.ok and "+10%" in result.msg and "15%" in result.msg, "联合本土化提示显示加成")
			continue
		_assert(result.ok and "+20%" in result.msg and "-20%" in result.msg, "自立门户提示显示加成")
		var summary := MarketSim.agency_attention_summary(st, data)
		_assert(summary.expiring_count == 0 and summary.expiring_renew_cost == 0, "自立门户的商品不再提示续约或占用续约预算")
		st.pending_orders.append({"id": 1, "qty": 10, "unit_price": 900, "product_key": "ag:55",
			"client_name": "客户", "product_name": ag.name, "expires_in": 3})
		st.protect_retail = true
		for mode in [2, 3]:
			st.set_auto_ops_mode(mode)
			var plan := MarketSim.bulk_restock_plan(st, true, data)
			_assert(plan.count == 1 and plan.items[0].qty == 25, "禁止续约的末月仅补当月需求与未交付订单，托管模式 %d" % mode)


# ---------------------------------------------------------------- P1-5
func _t5_negative_boost(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "P1-5负向加成", 9105)
	# 负向销量惩罚已从「正向增益」槽拆到独立的惩罚槽（temp_sales_penalty）。
	# 验证意图不变：负向惩罚必须随存档无损还原，不能被钳成 0（否则存一次再读一次档就能甩掉惩罚）。
	st.temp_sales_penalty = -0.10
	st.temp_sales_penalty_months = 3
	var back: GameState = GameState.from_dict(st.to_dict())
	_assert(is_equal_approx(back.temp_sales_penalty, -0.10), "P1-5 负向销量惩罚必须随存档还原（修复前被钳成 %.2f）" % back.temp_sales_penalty)
	_assert(back.temp_sales_penalty_months == 3, "P1-5 惩罚剩余月数必须还原")
	# 旧存档兼容：负值原本与正向增益共用 temp_sales_boost 一个槽，读档必须迁移到惩罚槽
	var legacy: Dictionary = st.to_dict()
	legacy["temp_sales_boost"] = -0.10
	legacy["temp_sales_months"] = 3
	legacy.erase("temp_sales_penalty")
	legacy.erase("temp_sales_penalty_months")
	var back_legacy: GameState = GameState.from_dict(legacy)
	_assert(back_legacy != null and is_equal_approx(back_legacy.temp_sales_penalty, -0.10) and back_legacy.temp_sales_penalty_months == 3,
		"P1-5 旧存档（负值存于 temp_sales_boost）必须迁移到独立惩罚槽")
	_assert(back_legacy != null and back_legacy.temp_sales_boost >= 0.0,
		"P1-5 旧档迁移后正向增益槽必须清零，不得残留负值")


# ---------------------------------------------------------------- P1-6
func _t6_buyback(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "P1-6回购", 9106)
	st.cash = 5000000
	st.ipo_completed = true
	st.last_buyback_turn = -99
	st.stocks.append({
		"id": 999, "is_player": true, "name": "创业之路", "code": "SR", "category_id": 0,
		"price": 300.0, "prev_price": 300.0, "base_price": 300.0, "low": 60.0, "high": 900.0,
		"held_shares": 1000, "total_shares": 1000000, "history": [], "sector_boost": 0.0,
	})
	var pv: Dictionary = StockSim.share_buyback_preview(st)
	var cost: int = int(pv["cost"])
	var ps_before: Dictionary = StockSim._find_player_stock(st)
	var held_before: int = int(ps_before.get("held_shares", 0))
	var nw_before: int = st.net_worth(data)
	var r: Dictionary = StockSim.execute_share_buyback(st)
	_assert(bool(r.get("ok", false)), "P1-6 前置：回购可执行")
	var nw_after: int = st.net_worth(data)
	_assert(nw_after - nw_before >= -int(float(cost) * 0.02), "P1-6 回购不得净亏（成本 %d，净资产变动 %d）" % [cost, nw_after - nw_before])
	var held_after: int = int(StockSim._find_player_stock(st).get("held_shares", 0))
	_assert(held_after - held_before >= int(float(cost) / 300.0 * 0.9), "P1-6 回购股数应按市价成交（修复前只给 35%%，实得 %d 股）" % (held_after - held_before))


# ---------------------------------------------------------------- P1-7
func _t7_endless_evergreen(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "P1-7常青", 9107)
	st.endless_mode = true
	st.turn_index = 520
	st.year = 2027
	st.month = 5
	st.cash = 8000000
	var evergreen: Array = []
	for p in data.catalog_products:
		if int(p.get("retire_month", 0)) >= 516 and int(p.get("release_month", 0)) <= 520:
			evergreen.append(int(p["pid"]))
		if evergreen.size() >= 2:
			break
	_assert(evergreen.size() >= 2, "P1-7 前置：存在 2 款常青商品")
	st.agencies.append(_agency(int(evergreen[0]), "常青代理", 12, false))
	MarketSim.sync_product_lifecycle_flags(st, data)
	_assert(not bool((st.agencies[0] as Dictionary).get("retired", false)), "P1-7 无尽模式常青代理不得被判退市（修复前会被强制退市并 5 折清仓）")
	var r: Dictionary = MarketSim.sign_agency(st, data, int(evergreen[1]))
	_assert(bool(r.get("ok", false)), "P1-7 无尽模式常青商品必须仍可签约（修复前回『已停产无法新签』）")


# ---------------------------------------------------------------- P1-8
func _t8_buyout_predecessor(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "P1-8买断", 9108)
	st.cash = 8000000
	var rv: Dictionary = data.companies[0]
	st.rival_products.append({
		"id": 9001, "rival_id": int(rv["id"]), "rival_name": String(rv["name"]), "category_id": 0,
		"name": "友商旗舰", "quality": 92, "price": 1200, "version": 1, "awareness": 60.0,
	})
	var r: Dictionary = MarketSim.acquire_rival_product(st, data, 9001)
	_assert(bool(r.get("ok", false)), "P1-8 前置：买断可执行")
	var pv: Dictionary = OperationsSim.predecessor_preview(st, 0)
	_assert(not bool(pv["has_predecessor"]), "P1-8 买断品不得被当作自研前代（修复前 has_predecessor=true）")
	_assert(int(pv["quality_floor"]) == 0, "P1-8 买断品不得提供品质保底（修复前 quality_floor=%d）" % int(pv["quality_floor"]))


# ---------------------------------------------------------------- P1-9
func _t9_office_tier(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "P1-9档位", 9109)
	st.cash = 100000
	EstateSim.lease_landmark(st, data, 0, "store")
	EstateSim.lease_landmark(st, data, 2, "factory")
	_assert(st.office_tier == 3, "P1-9 前置：3 处据点升到 Lv.3（实测 %d）" % st.office_tier)
	for s in st.owned_sites:
		s["leased_turn"] = st.turn_index - 6
	EstateSim.terminate_lease(st, 0)
	EstateSim.terminate_lease(st, 2)
	st.cash = 100000
	EstateSim.refresh_office_tier(st)
	_assert(st.office_tier == 1, "P1-9 资产收缩后档位必须回落（修复前永久卡 Lv.3，实测 %d）" % st.office_tier)


# ---------------------------------------------------------------- P1-10
func _t10_confirm_and_feedback(data: DataLoader) -> void:
	# (a) 出售物业必须两步确认
	var st: GameState = TurnEngine.create_new_game(data, "heir", "P1-10出售", 9110)
	st.cash = 500000
	var lm0: Dictionary = data.landmarks_by_id[0]
	st.owned_sites.append({
		"landmark_id": 0, "name": String(lm0.get("name", "测试楼")), "zone_type": String(lm0.get("zone_type", "mixed")),
		"col": int(lm0.get("col", 0)), "row": int(lm0.get("row", 0)), "mode": "owned", "role": "store", "level": 1,
		"monthly_rent": 0, "deposit": 0, "leased_turn": 0, "staff_capacity": int(lm0.get("staff_capacity", 16)),
		"store_capacity": int(lm0.get("store_capacity", 60)), "rd_speed_bonus": 0.0,
	})
	var sites_before: int = st.owned_sites.size()
	var body: VBoxContainer = VBoxContainer.new()
	root.add_child(body)
	var rec: Noop = Noop.new()
	var cbs: Dictionary = {
		"close": rec.any, "open_panel": rec.any, "notify": rec.any,
		"set_rush_mode": rec.any, "guide_pulse": rec.any, "office_view": rec.any,
	}
	LandmarkDrawerPanel.render(body, st, data, 0, false, cbs)
	var b_sell: Button = _find_button(body, "挂牌出售物业变现")
	_assert(b_sell != null, "P1-10a 前置：抽屉渲染出售按钮")
	if b_sell != null:
		b_sell.pressed.emit()
		_assert(st.owned_sites.size() == sites_before, "P1-10a 首次点击出售不得立即移除据点（需两步确认）")
		b_sell.pressed.emit()
		_assert(st.owned_sites.size() == sites_before - 1, "P1-10a 二次点击确认后才出售")
	body.free()

	# (b)(c) 存档面板：占用槽位的覆盖保存与载入必须两步确认（只用当前为空的槽 3）
	var slot_state: GameState = TurnEngine.create_new_game(data, "heir", "P1-10存档槽", 9111)
	var wrote: bool = slot_state.save_to_file(SLOT3_PATH)
	_assert(wrote, "P1-10b 前置：槽 3 写入测试存档")
	var box: VBoxContainer = VBoxContainer.new()
	root.add_child(box)
	var r2: Recorder = Recorder.new()
	SettingsSavesPanel.render_saves(box, slot_state, r2.save_slot, r2.load_slot, r2.retire)
	_assert(_find_label(box, "存档槽 3") != null, "P1-10b 前置：渲染槽 3 卡片")
	var save_btns: Array = []
	_collect_buttons(box, save_btns)
	var b_overwrite: Button = null
	var b_load3: Button = null
	# 只认「覆盖存档槽 3」：槽 1/2 为空时它们的按钮是普通的「保存到此槽」，不能拿来当两步确认按钮
	for b in save_btns:
		var t: String = (b as Button).text
		if t.find("覆盖存档槽 3") != -1 and b_overwrite == null:
			b_overwrite = b
		if t.find("载入存档") != -1 and not (b as Button).disabled and b_load3 == null:
			b_load3 = b
	_assert(b_overwrite != null and b_overwrite.has_meta("_confirm_armed"), "P1-10c 占用槽位的保存按钮必须是两步确认按钮（修复前单击即覆盖唯一手动存档）")
	if b_overwrite != null:
		b_overwrite.pressed.emit()
		_assert(r2.count("save") == 0, "P1-10c 首次点击不得立即覆盖存档")
		b_overwrite.pressed.emit()
		_assert(r2.count("save") == 1, "P1-10c 二次点击确认后才覆盖")
	_assert(b_load3 != null and b_load3.has_meta("_confirm_armed"), "P1-10b 载入按钮必须是两步确认按钮（修复前单击即丢弃当前局）")
	if b_load3 != null:
		b_load3.pressed.emit()
		_assert(r2.count("load") == 0, "P1-10b 首次点击不得立即载入覆盖当前局")
		b_load3.pressed.emit()
		_assert(r2.count("load") == 1, "P1-10b 二次点击确认后才载入")
	box.free()
	if FileAccess.file_exists(SLOT3_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT3_PATH))

	# (e) 文件在但读不出的槽位（存档版本不兼容 / 损坏）：不得显示为空槽位，覆盖保存必须两步确认
	var f_bad: FileAccess = FileAccess.open(SLOT3_PATH, FileAccess.WRITE)
	_assert(f_bad != null, "P1-10e 前置：可写入槽 3 测试文件")
	if f_bad != null:
		f_bad.store_string("{\"save_version\": 99, \"company_name\": \"future build save\"}")
		f_bad.close()
	_assert(not bool(GameState.slot_meta(SLOT3_PATH).get("exists", false)), "P1-10e 前置：高版本存档 slot_meta 判为不可读")
	var box_bad: VBoxContainer = VBoxContainer.new()
	root.add_child(box_bad)
	var r3: Recorder = Recorder.new()
	SettingsSavesPanel.render_saves(box_bad, slot_state, r3.save_slot, r3.load_slot, r3.retire)
	var bad_btns: Array = []
	_collect_buttons(box_bad, bad_btns)
	var b_bad: Button = null
	var empty_slots: int = 0
	for sl_e in range(1, 4):
		if not FileAccess.file_exists("user://zgc_v2_slot%d.json" % sl_e):
			empty_slots += 1
	for bb in bad_btns:
		var bb_t: String = String((bb as Button).text)
		if bb_t.find("覆盖存档槽 3") != -1 and b_bad == null:
			b_bad = bb
	# 「保存到此槽」只能出现在真正没有文件的空槽位上（读不出的槽位不算空）
	var plain_cnt: int = 0
	for bb2 in bad_btns:
		if String((bb2 as Button).text) == "保存到此槽":
			plain_cnt += 1
	_assert(_find_label(box_bad, "无法读取的存档") != null and b_bad != null and b_bad.has_meta("_confirm_armed") and plain_cnt == empty_slots, "P1-10e 读不出的存档槽不得当作空槽位单击覆盖（修复前显示『保存到此槽』一键覆盖；plain=%d empty=%d）" % [plain_cnt, empty_slots])
	if b_bad != null:
		b_bad.pressed.emit()
		_assert(r3.count("save") == 0, "P1-10e 首次点击不得覆盖读不出的存档")
		b_bad.pressed.emit()
		_assert(r3.count("save") == 1, "P1-10e 二次点击确认后才覆盖")
	box_bad.free()
	if FileAccess.file_exists(SLOT3_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT3_PATH))

	# (d) 存盘失败必须给出提示
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Control = packed.instantiate()
	root.add_child(main)
	var failing: FailingState = FailingState.new()
	main.set("state", failing)
	main.call("_on_save_slot", 3)
	var lbl: Label = main.get("_toast_lbl") as Label
	_assert(lbl != null and lbl.text.find("失败") != -1, "P1-10d 存盘失败必须给出提示（修复前完全静默，当前 toast='%s'）" % (lbl.text if lbl != null else "<null>"))
	main.queue_free()


func _t11_parallel_acquisitions(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "并购整合", 9111, 1, "2000")
	st.cash = 1000000000
	st.rival_sites.clear()
	var targets := RivalAiSim.active_rivals(st)
	var rid := int(targets[0].id)
	var threshold := roundi(32000000.0 * EstateSim.era_economy_mult(st.year))
	targets[0].cash = threshold - 10000000
	var before := RivalrySim.ma_buyout_preview(st, data, rid)
	targets[0].cash = threshold
	var at_limit := RivalrySim.ma_buyout_preview(st, data, rid)
	targets[0].cash = threshold + 10000000
	var above := RivalrySim.ma_buyout_preview(st, data, rid)
	_assert(at_limit.valuation - before.valuation == 8000000, "P1-11 营运资金按 80% 计入并购估值")
	_assert(above.valuation - at_limit.valuation == 8000000 and above.buyout_price > at_limit.buyout_price, "P1-11 跨过原分界线后巨头不再额外打折")
	_assert(above.product_value > 0, "P1-11 有销量的竞品计入估值")

	var first := RivalrySim.acquire_rival(st, data, rid, false, "aggressive")
	_assert(first.ok and first.buyout_price == above.buyout_price, "P1-11 激进并购采用预览价")
	# 恢复只有一笔、无并行字段的旧档后，在同月再签一笔平稳交易。
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	var second := RivalrySim.acquire_rival(st, data, int(targets[1].id))
	_assert(second.ok and RivalrySim.ma_integrations(st).size() == 2, "P1-11 接续旧档并购不会覆盖原有整合")
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	var cash := st.cash
	var third_id := int(targets[2].id)
	var third := RivalrySim.ma_buyout_preview(st, data, third_id)
	_assert(third.ok and not third.can_acquire and third.blocked_reason.contains("3 个月"), "P1-11 两笔未结时可看报价和剩余整合时间")
	_assert(not RivalrySim.acquire_rival(st, data, third_id, false, "aggressive").ok and st.cash == cash and st.ma_deals_done == 2, "P1-11 激进收购不能绕过整合限制或扣款")
	st.ipo_completed = true
	_assert(not RivalrySim.acquire_rival(st, data, third_id, true).ok and st.debt == 0, "P1-11 并购贷也遵守整合限制")
	var body := VBoxContainer.new()
	root.add_child(body)
	var noop := Noop.new()
	RivalryPanel.render(body, st, data, noop.any, Callable(), 2)
	_assert(_find_label(body, "整合团队已满") != null and _find_button(body, "全现金并购") == null, "P1-11 满负荷时面板只显示报价，不提供无效按钮")
	_assert(_find_label(body, "激进吸收 1 笔") != null and _find_label(body, "平稳融合 1 笔") != null, "P1-11 商战面板展示所有待整合交易")
	body.free()
	st.staff[0].loyalty = 75
	var events := []
	for i in 3:
		RivalrySim._settle_ma_integrations(st, events)
		_assert(st.staff[0].loyalty == [73, 71, 73][i], "P1-11 激进吸收逐月扣忠诚，平稳融合只在到期时奖励")
	RivalrySim._settle_ma_integrations(st, events)
	_assert(st.ma_integration.is_empty() and events.size() == 2 and st.staff[0].loyalty == 73, "P1-11 两笔各结算一次")
	_assert(RivalrySim.ma_buyout_preview(st, data, third_id).can_acquire, "P1-11 整合完成自动恢复签约")

	st.ma_integration = {"mode": "aggressive", "rival_name": "甲", "months_left": 1,
		"parallel": [{"mode": "aggressive", "rival_name": "乙", "months_left": 2}]}
	RivalrySim._settle_ma_integrations(st, events)
	_assert(st.staff[0].loyalty == 69 and st.ma_integration.rival_name == "乙" and st.ma_integration.months_left == 1, "P1-11 两笔激进并购的成本叠加，先到期的独立退出")
	RivalrySim._settle_ma_integrations(st, events)
	_assert(st.staff[0].loyalty == 67 and st.ma_integration.is_empty(), "P1-11 错峰并购保留真实剩余期")
	st.staff[0].loyalty = 12
	st.ma_integration = {"mode": "aggressive", "rival_name": "丙", "months_left": 1}
	RivalrySim._settle_ma_integrations(st, events)
	_assert(st.staff[0].loyalty == 12, "P1-11 激进整合不可反向提升低忠诚员工")


func _t12_market_balance(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "自主研发", 8080, 1, "1984", false, false, "pure_rd")
	st.cash = 105000000
	st.reputation = 80
	var op := _own_product(77, 1200)
	st.own_products = [op]
	st.category_max_version["0"] = 1
	var current := MarketSim.distributor_offers(st, data)[0] as Dictionary
	_assert(MarketSim.generation_demand_factor(st, op) == 1.0, "P1-12 首代尚无迭代不受损")
	st.category_max_version["0"] = 2
	var old := MarketSim.distributor_offers(st, data)[0] as Dictionary
	_assert(is_equal_approx(old.pull / current.pull, 0.52), "P1-12 已上市的新版分流旧版分销订单")
	op.sell_price = 900
	_assert(is_equal_approx(MarketSim.generation_demand_factor(st, op), 0.72), "P1-12 降价能挽回部分旧版客户")
	st.category_max_version["0"] = 5
	_assert(MarketSim.generation_demand_factor(st, op) < 0.4, "P1-12 多代同售不能长期叠加满额销量")
	var firms := RivalAiSim.active_rivals(st)
	for i in 3:
		st.acquired_rival_ids[str(firms[i].id)] = true
	st.ma_deals_done = 3
	var target: Dictionary = firms[3]
	target.reputation = 80
	var solo := RivalrySim.ma_buyout_preview(st, data, target.id)
	target.relation = 40
	var ally := RivalrySim.ma_buyout_preview(st, data, target.id)
	_assert(solo.integration_months == 12 and ally.integration_months == 11 and ally.buyout_price < solo.buyout_price, "P1-12 产业集中后与强敌结盟能节省整合时间与成本")
	st.ma_integration = {"months_left": 1, "parallel": [{"months_left": 4}, {"months_left": 2}]}
	_assert(RivalrySim.ma_capacity(st).wait == 4, "P1-12 超额并行旧档按最后一笔释放时间计算")
	st.ma_integration.clear()
	st.rival_sites.clear()
	st.rival_products.clear()
	st.nemesis_ids.clear()
	for rv in firms:
		st.acquired_rival_ids[str(rv.id)] = true
	st.ma_deals_done = firms.size()
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	var events := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	RivalAiSim.step_monthly_rivals(st, data, rng, events)
	var active := RivalAiSim.active_rivals(st)
	_assert(active.size() == 3 and st.rival_products.size() >= 3 and st.acquired_rival_ids.size() == firms.size(), "P1-12 清场旧档恢复竞品并保留已购企业")
	_assert(st.cash == 105000000 and st.ma_deals_done == firms.size(), "P1-12 引入竞争不追扣现金或重置并购数")
	if not active.is_empty():
		_assert(not RivalrySim.acquire_rival(st, data, active[0].id).ok and IndustrySim._pick_successor_leader_rival(st, 0).is_empty(), "P1-12 分公司股权不出售，也不生成假折扣")
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	st.turn_index += 1
	RivalAiSim.step_monthly_rivals(st, data, rng, [])
	_assert(RivalAiSim.active_rivals(st).size() == 3, "P1-12 存读后不重复生成外埠对手")


func _t13_property_bids(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "置业测试", 8081)
	st.cash = 105000000
	st.reputation = 80
	st.rival_sites.clear()
	_assert(EstateSim.buy_landmark(st, data, 0, "store").ok and EstateSim.buy_landmark(st, data, 2, "factory").ok, "P1-13 购入两处产权")
	_assert(EstateSim.property_bid_pct(st) == 0 and EstateSim.property_bid_pct(st, 1) == 15, "P1-13 租用总部不计入产权，批量购入逐套报价")
	var target := int(RivalAiSim.active_rivals(st)[0].id)
	for lid in [3, 5]:
		st.rival_sites[str(lid)] = {"rival_id": target, "landmark_id": lid}
	var pv := RivalrySim.ma_buyout_preview(st, data, target)
	var second := EstateSim.current_buy_price(data.landmarks_by_id[5], st.year)
	_assert(pv.property_bid_extra == roundi(second * 0.15), "P1-13 并购不能规避第四处产权的竞价")
	var before := st.cash
	var result := RivalrySim.acquire_rival(st, data, target)
	var site := EstateSim.get_site_by_landmark(st, 5)
	_assert(result.ok and before - st.cash == pv.buyout_price and site.get("buy_cost", 0) == second + pv.property_bid_extra, "P1-13 并购接管产权记录价格，交割与预览一致")
	for lm in data.landmarks:
		if not EstateSim.is_vacant_plot(lm) or not EstateSim.is_landmark_open(lm, st.year):
			continue
		var price := EstateSim.property_quote(st, lm)
		var base := EstateSim.effective_buy_price(lm, st.year, st.month)
		var bid := EstateSim.property_competition(st, lm)
		_assert(bid.ceiling == 30 and bid.pct == 23 and bid.rival == "", "P1-13 第五处无竞买方时加价 23%，上限 30%")
		before = st.cash
		var bought := EstateSim.buy_vacant_land(st, data, lm.id)
		_assert(bought.ok and before - st.cash == price and price == base + roundi(base * 0.23), "P1-13 拍地按实际竞价交割")
		var land := EstateSim.get_site_by_landmark(st, lm.id)
		_assert(land.get("buy_cost", 0) == price and EstateSim.site_sale_price(st, lm, land) < price, "P1-13 竞价不推升卖价")
		break
	_assert(EstateSim.property_bid_pct(st, 99) == 180, "P1-13 竞价溢价封顶")


func _find_label(node: Node, substr: String) -> Label:
	if node is Label and (node as Label).text.find(substr) != -1:
		return node as Label
	for ch in node.get_children():
		var found: Label = _find_label(ch, substr)
		if found != null:
			return found
	return null


func _collect_buttons(node: Node, out: Array) -> void:
	if node is Button:
		out.append(node)
	for ch in node.get_children():
		_collect_buttons(ch, out)


func _t14_code_audit_fixes(data: DataLoader) -> void:
	# 1. mgmt vs management role fit
	var mgr_leg: Dictionary = {"name": "顾明涛", "role": "management", "tech_skill": 91, "biz_skill": 78, "legendary": true}
	_assert(bool(TalentSim.executive_fit_info(mgr_leg, "coo").get("matched", false)), "Audit #1: management legendary matches COO at 100%")
	_assert(bool(TalentSim.executive_fit_info(mgr_leg, "cfo").get("matched", false)), "Audit #1: management legendary matches CFO at 100%")

	# 2. Era-event paired cash & debt scaling (2008 / 2019)
	var st_ev: GameState = TurnEngine.create_new_game(data, "speculator", "缩放核验", 1401)
	st_ev.year = 2019
	var ev_ch: Dictionary = {"cash": 850000, "debt": 660000, "debt_rate": 0.004, "rep": 6}
	var eff_c: int = ProgressionSim.effective_era_choice_cash(st_ev, ev_ch)
	var eff_d: int = ProgressionSim.effective_era_choice_debt(st_ev, ev_ch)
	_assert(eff_c > 850000 and eff_d > 660000 and absf((float(eff_d) / 660000.0) - (float(eff_c) / 850000.0)) < 0.05,
		"Audit #2: 2019 era choice scales debt alongside cash (%d / %d)" % [eff_c, eff_d])

	# 3. liquidity_bridge rejects under no_loan & zero-proceeds liquidation keeps crisis
	var st_liq: GameState = TurnEngine.create_new_game(data, "speculator", "危机核验", 1402)
	st_liq.challenge_mode = "no_loan"
	st_liq.cash = -50000
	st_liq.liquidity_crisis = {"stage": 1, "fixed_c": 20000, "deficit": 50000, "target_cash": 60000}
	var br_res: Dictionary = IndustrySim.apply_choice_action(st_liq, data, {"action": "liquidity_bridge", "fixed_c": 20000, "deficit": 50000, "target_cash": 60000})
	_assert(not bool(br_res.get("ok", true)) and not st_liq.liquidity_crisis.is_empty(), "Audit #3: liquidity_bridge refuses silent fallback under no_loan")
	var eq_res: Dictionary = EstateSim.execute_emergency_liquidation(st_liq, data, 60000, 0.80)
	_assert(not bool(eq_res.get("ok", true)) and not st_liq.liquidity_crisis.is_empty(), "Audit #3: zero-proceeds liquidation keeps liquidity_crisis")

	# 4. Secondary offering respects 45% dilution cap
	var st_so: GameState = TurnEngine.create_new_game(data, "speculator", "增发封顶", 1403)
	st_so.year = 2020
	st_so.cash = 500000000
	st_so.reputation = 85
	st_so.total_own_products_launched = 4
	StockSim.init_stocks(st_so, data)
	StockSim.execute_ipo(st_so, data)
	st_so.ipo_external_equity_pct = 0.45
	st_so.last_offering_turn = -99
	var so_pv_cap: Dictionary = StockSim.secondary_offering_preview(st_so, data)
	_assert(not bool(so_pv_cap.get("available", true)) and bool(so_pv_cap.get("equity_cap_reached", false)) and int(so_pv_cap.get("equity_dilution_pct", -1)) == 0,
		"Audit #4: secondary_offering preview stops at 45% external equity cap")
	_assert(not bool(StockSim.execute_secondary_offering(st_so, data).get("ok", true)),
		"Audit #4: execute_secondary_offering blocked at 45% external equity cap")

	# 5. SaveFlowController blocks bankrupt saves and invalid slots
	var sfc: SaveFlowController = SaveFlowController.new()
	st_liq.bankrupt = true
	sfc.bind(st_liq)
	_assert(not sfc.save_slot(1) and not sfc.save_slot(4) and not sfc.save_slot(-1),
		"Audit #5: SaveFlowController rejects bankrupt save_slot and invalid slot indices")

	# 6. retain_talk failure keeps hired_talent_ids and skips -3 rep
	var st_po: GameState = TurnEngine.create_new_game(data, "speculator", "挽留核验", 1404)
	st_po.reputation = 10
	st_po.staff.append({"id": 77, "name": "传奇骨干", "role": "software", "room": "lab", "legendary": true, "loyalty": 30, "mood": 40, "affection": 20, "monthly_salary": 800})
	st_po.hired_talent_ids["77"] = true
	st_po.pending_npc_event = {"kind": "poach_crisis", "staff_id": 77, "title": "挖角", "dialogue": "测试", "choices": [{"label": "挽留", "action": "retain_talk", "cost": 0}]}
	NpcEventSim.apply_npc_choice(st_po, 0)
	_assert(st_po.hired_talent_ids.has("77") and st_po.reputation == 10,
		"Audit #6: retain_talk failure keeps hired_talent_ids and avoids -3 rep penalty (rep=%d)" % st_po.reputation)

	# 7. Same-turn obsolete product skips auto-restock & clears ad_tier in Pass 1
	var st_obs: GameState = TurnEngine.create_new_game(data, "speculator", "淘汰时序", 1405)
	var obs_max: int = OperationsSim.product_max_life({"id": 501, "kind": "software", "category_id": 0}, st_obs.year)
	var obs_age: int = OperationsSim.product_obsolete_age(obs_max) - 1
	st_obs.own_products.append({"id": 501, "name": "临界老软件", "category_id": 0, "kind": "software", "weighted_score": 70, "unit_cost": 100, "sell_price": 400, "stock": 0, "age_months": obs_age, "ad_tier": 2, "obsolete": false, "awareness": 40.0})
	var plan_pre: Dictionary = MarketSim.bulk_restock_plan(st_obs, true, data, -1, true)
	_assert(int(plan_pre.get("count", -1)) == 0, "Audit #9: pre_step_age skips auto-restocking item turning obsolete this turn")
	var rng_obs: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_obs.seed = 1405
	MarketSim.settle_monthly_market(st_obs, data, rng_obs, [])
	_assert(bool(st_obs.own_products[0].get("obsolete", false)) and int(st_obs.own_products[0].get("ad_tier", -1)) == 0,
		"Audit #9: Pass 1 clears ad_tier on product flipping obsolete same turn")

	# 8. Buyback at price == high_p does not inflate ipo_valuation and reduces external equity
	var st_bb: GameState = TurnEngine.create_new_game(data, "speculator", "回购估值", 1406)
	st_bb.ipo_completed = true
	st_bb.ipo_valuation = 10000000
	st_bb.ipo_external_equity_pct = 0.20
	st_bb.cash = 50000000
	st_bb.last_buyback_turn = -99
	st_bb.stocks.append({"id": 999, "is_player": true, "name": "测试", "code": "SR", "category_id": 0, "price": 500.0, "prev_price": 500.0, "base_price": 100.0, "low": 50.0, "high": 500.0, "held_shares": 1000, "total_shares": 10000, "history": [], "sector_boost": 0.0})
	var bb_cap_res: Dictionary = StockSim.execute_share_buyback(st_bb)
	_assert(bool(bb_cap_res.get("ok", false)) and st_bb.ipo_valuation == 10000000 and st_bb.ipo_external_equity_pct < 0.20,
		"Audit #10: buyback at high_p preserves valuation (%d) and lowers external equity (%.4f)" % [st_bb.ipo_valuation, st_bb.ipo_external_equity_pct])

	# 9. Corrupt nested fields in GameState.from_dict() & 1995 legacy_resume
	var d_cor: Dictionary = st_ev.to_dict()
	d_cor["inbox_messages"] = [{"id": "bad", "title": "x"}]
	d_cor["owned_sites"] = [{"landmark_id": "bad", "mode": "rent", "name": "HQ"}]
	d_cor["office_facilities"] = {"lab": "x", "sales": null, "mgmt": {}}
	d_cor["nemesis_ids"] = ["oops", 7]
	var st_cor: GameState = GameState.from_dict(d_cor)
	_assert(int(st_cor.office_facilities["lab"]) == 0 and st_cor.nemesis_ids.size() == 1 and int(st_cor.nemesis_ids[0]) == 7,
		"Audit #11: from_dict safely coerces corrupt nested fields")
	var st_95: GameState = TurnEngine.create_new_game(data, "speculator", "九五无尽", 1407, 1, "1995")
	var d_95: Dictionary = st_95.to_dict()
	d_95["year"] = 2010
	d_95["month"] = 12
	d_95["endless_mode"] = true
	d_95["hof_terminal_recorded"] = true
	d_95.erase("final_month_settled")
	var st_95_ld: GameState = GameState.from_dict(d_95)
	_assert(st_95_ld.final_month_settled, "Audit #18: 1995 legacy_resume sets final_month_settled")

	# 10. ProfileStore save_profile returns bool & unlock_achievement validates ID (corrupt-file backup verified separately to avoid C++ ConfigFile ERROR line in run_all_tests gate)
	var tmp_cp: String = "user://zgc_v2_prof_audit_tmp.cfg"
	_assert(ProfileStore.save_profile({"achievements": {}}, tmp_cp), "Audit #12: ProfileStore.save_profile returns true on success")
	_assert(not ProfileStore.unlock_achievement("ach_does_not_exist", tmp_cp), "Audit #12: unlock_achievement rejects unknown achievement id")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_cp))

	# 11. ExecBriefSim blocks execute_brief when can_afford is false
	var st_eb: GameState = TurnEngine.create_new_game(data, "speculator", "简报预算", 1408)
	st_eb.staff.append({"id": 88, "name": "运营高管", "role": "sales", "room": "sales", "legendary": true, "tech_skill": 70, "biz_skill": 90, "loyalty": 90, "monthly_salary": 800})
	st_eb.executives["coo"] = 88
	st_eb.own_products.append({"id": 601, "name": "缺货品", "category_id": 0, "kind": "software", "weighted_score": 80, "unit_cost": 500, "sell_price": 1200, "stock": 0, "last_month_sold": 100, "obsolete": false, "awareness": 50.0})
	st_eb.cash = 1000
	var eb_res: Dictionary = ExecBriefSim.execute_brief(st_eb, data, "coo")
	_assert(not bool(eb_res.get("ok", true)) and not ExecBriefSim.is_acted(st_eb, "coo"),
		"Audit #16: ExecBriefSim blocks unaffordable COO brief without consuming slot")

	# 12. Tenant offer quote honoring & expiry
	var st_to: GameState = TurnEngine.create_new_game(data, "speculator", "求租锁价", 1409)
	var lm_to: int = int(st_to.owned_sites[0]["landmark_id"])
	st_to.owned_sites[0]["mode"] = "owned"
	var rv_id0: int = int(st_to.rivals[0]["id"])
	st_to.pending_tenant_offers.append({"landmark_id": lm_to, "rival_id": rv_id0, "monthly_rent": 12345, "premium_pct": 10, "expires_turn": st_to.turn_index - 1})
	_assert(not bool(EstateSim.accept_tenant_offer(st_to, data, lm_to, rv_id0).get("ok", true)), "Audit #17: expired tenant offer rejected")
	st_to.pending_tenant_offers.append({"landmark_id": lm_to, "rival_id": rv_id0, "monthly_rent": 12345, "premium_pct": 10, "expires_turn": st_to.turn_index + 2})
	var to_ok: Dictionary = EstateSim.accept_tenant_offer(st_to, data, lm_to, rv_id0)
	_assert(bool(to_ok.get("ok", false)) and int((st_to.owned_sites[0]["tenants"][0] as Dictionary).get("monthly_rent", 0)) == 12345,
		"Audit #17: accept_tenant_offer honors exact quoted monthly_rent")

	# 13. Standard royalty debits rival cash & std_ally honors 2-license cap / float IDs
	var st_st: GameState = TurnEngine.create_new_game(data, "speculator", "标准版税", 1410)
	var rv_st_id: int = int(st_st.rivals[0]["id"])
	for rv_zero in st_st.rivals:
		(rv_zero as Dictionary)["cash"] = 0
	st_st.rival_products.append({"id": 701, "rival_id": rv_st_id, "category_id": 0, "price": 1000, "monthly_sales": 100})
	st_st.standards_held.append({"id": "std_t", "name": "测试标准", "cats": [0], "until_turn": st_st.turn_index + 5, "royalty_rate": 0.04})
	var cash_pre_roy: int = st_st.cash
	IndustrySim._settle_standard_royalties(st_st, data, [])
	_assert(st_st.cash == cash_pre_roy, "Audit #20: standard royalty mints zero cash when rival cash == 0")
	st_st.own_products.append({"id": 702, "name": "标准主品", "category_id": 0, "weighted_score": 85, "patent_licensed_rivals": [float(rv_st_id), 9999.0]})
	IndustrySim._act_std_ally(st_st, data, {"id": "std_t", "name": "测试标准", "cats": [0]})
	_assert((st_st.own_products[0]["patent_licensed_rivals"] as Array).size() == 2,
		"Audit #20: _act_std_ally honors float IDs and 2-license cap")

	# 14. Short scenario ms_empire, annual awards filter, NoticeFlowController crisis interrupt
	var st_sh: GameState = TurnEngine.create_new_game(data, "speculator", "短剧本奖", 1411, 1, "2000")
	st_sh.completed_43_years = true
	st_sh.month = 12
	st_sh.own_products.append({"id": 801, "name": "淘汰品", "weighted_score": 95, "obsolete": true, "acquired_from_rival": false})
	st_sh.own_products.append({"id": 802, "name": "收购品", "weighted_score": 95, "obsolete": false, "acquired_from_rival": true})
	var ev_sh: Array = []
	ProgressionSim.check_milestones(st_sh, data, ev_sh)
	ProgressionSim.evaluate_annual_awards(st_sh, data, ev_sh)
	_assert(not st_sh.achieved_milestones.has("ms_empire"), "Audit: short scenario does not grant ms_empire")
	_assert(st_sh.annual_awards.is_empty(), "Audit: annual awards exclude obsolete and acquired products")
	var g_prio: Dictionary = NoticeFlowController.classify_monthly_gazette_priority(st_ev, [{"type": "liquidity_forced_sale", "title": "强拍"}])
	_assert(bool(g_prio.get("interrupt", false)), "Audit: liquidity_forced_sale interrupts monthly gazette")

	# 15. Co-retiring mentorship skipped, Exec Act 2 holder check, ma_buyout_preview filter, rankings cache copy
	var st_mt: GameState = TurnEngine.create_new_game(data, "speculator", "师徒双退", 1412)
	st_mt.turn_index = 12
	st_mt.month = 1
	st_mt.staff.append({"id": 91, "name": "老甲", "room": "lab", "role": "software", "age": 61, "tech_skill": 80, "biz_skill": 60, "loyalty": 90, "affection": 90, "monthly_salary": 600})
	st_mt.staff.append({"id": 92, "name": "老乙", "room": "lab", "role": "software", "age": 61, "tech_skill": 70, "biz_skill": 60, "loyalty": 80, "affection": 50, "monthly_salary": 600})
	st_mt.mentor_links["91"] = 92
	var rng_mt: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_mt.seed = 1412
	TalentSim.settle_monthly_loyalty(st_mt, rng_mt, [])
	_assert(st_mt.staff.is_empty(), "Audit: co-retiring mentor and apprentice both retire cleanly")
	var st_arc: GameState = TurnEngine.create_new_game(data, "speculator", "高管换人", 1413)
	st_arc.staff.append({"id": 95, "name": "新CTO", "role": "software", "room": "lab", "legendary": true, "tech_skill": 90, "biz_skill": 70, "loyalty": 90, "monthly_salary": 900})
	st_arc.executives["cto"] = 95
	st_arc.story_flags["exec_arc_cto_act1_done"] = true
	st_arc.story_flags["exec_arc_cto_act1_id"] = 94
	st_arc.story_flags["exec_arc_cto_act1_turn"] = 0
	st_arc.story_flags["exec_arc_cto_act2_delay"] = 6
	st_arc.turn_index = 10
	_assert(not NpcEventSim.try_spawn_executive_arc(st_arc, []), "Audit: exec Act 2 skipped when holder changed since Act 1")
	var st_ma: GameState = TurnEngine.create_new_game(data, "speculator", "并购过滤", 1414)
	var ma_rid: int = int(st_ma.rivals[0]["id"])
	st_ma.rival_sites["99999"] = {"landmark_id": 99999, "rival_id": ma_rid, "landmark_name": "幽灵楼"}
	var pv_ma: Dictionary = RivalrySim.ma_buyout_preview(st_ma, data, ma_rid)
	_assert((pv_ma.get("sites", []) as Array).all(func(x: Variant) -> bool: return int((x as Dictionary).get("landmark_id", -1)) != 99999),
		"Audit: ma_buyout_preview skips unknown landmark IDs")
	var rk1: Dictionary = RivalAiSim.company_rankings(st_ma, data)
	var orig_lead: String = String(rk1.get("leader_name", ""))
	rk1["leader_name"] = "TAMPERED"
	var rk2: Dictionary = RivalAiSim.company_rankings(st_ma, data)
	_assert(String(rk2.get("leader_name", "")) == orig_lead, "Audit: company_rankings returns isolated copy on cache miss")


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 2:
		print("=== ZGC V2 P1 Regression Suite ===")
		# 本套件会写/删真实的 user:// 存档槽 3：槽位里已经有存档时直接拒绝运行，绝不覆盖玩家进度。
		# 需要在有存档的机器上跑，请把进程的 APPDATA 指到一个空目录。
		if FileAccess.file_exists(SLOT3_PATH):
			printerr("[P1 ABORT] 存档槽 3 已有存档（%s），本套件拒绝运行以免覆盖玩家进度；请把 APPDATA 指到空目录后重试。" % ProjectSettings.globalize_path(SLOT3_PATH))
			print("P1_REGRESSION_RESULTS: passed=0 failed=1")
			print("[SUITE_COMPLETE]")
			quit(2)
			return false
		var data: DataLoader = DataLoader.load_all("res://data")
		_t1_batch_buttons(data)
		_t2_settle_guard(data)
		_t3_flash_sale(data)
		_t4_order_channel_fee(data)
		_t4_subscription_orders(data)
		_t4_order_revenue_sources(data)
		_t4_agency_expiry(data)
		_t5_negative_boost(data)
		_t6_buyback(data)
		_t7_endless_evergreen(data)
		_t8_buyout_predecessor(data)
		_t9_office_tier(data)
		_t10_confirm_and_feedback(data)
		_t11_parallel_acquisitions(data)
		_t12_market_balance(data)
		_t13_property_bids(data)
		_t14_code_audit_fixes(data)
		for f in _failures:
			print("P1_STILL_FAILING: %s" % String(f))
		print("P1_REGRESSION_RESULTS: passed=%d failed=%d" % [_passed, _failed])
		print("[SUITE_COMPLETE]")
		quit(0 if _failed == 0 else 1)
	return false
