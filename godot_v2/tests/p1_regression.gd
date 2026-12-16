extends SceneTree

# P1 回归套件：10 条 P1 缺陷的复现与修复验证。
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


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 2:
		print("=== ZGC V2 P1 Regression Suite (10 P1 defects) ===")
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
		_t5_negative_boost(data)
		_t6_buyback(data)
		_t7_endless_evergreen(data)
		_t8_buyout_predecessor(data)
		_t9_office_tier(data)
		_t10_confirm_and_feedback(data)
		for f in _failures:
			print("P1_STILL_FAILING: %s" % String(f))
		print("P1_REGRESSION_RESULTS: passed=%d failed=%d" % [_passed, _failed])
		print("[SUITE_COMPLETE]")
		quit(0 if _failed == 0 else 1)
	return false
