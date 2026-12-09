extends SceneTree
# 微操负担审计探针（不进 CI 断言基线，同 numeric_audit / content_density 定位）
#
# 回答四个问题：
#   Q1 每月玩家需要做多少次「重复性机械动作」（补货/续约/交付订单/加薪）？
#   Q2 这些动作里有多少是「无决策含量」的（结果唯一、不做就亏）？
#   Q3 若全部托管（auto_restock 开 + 订单自动交付），剩余的决策是否还有意义？
#   Q4 后期（2015+）微操负担是否比前期更重（管理规模放大）？
#
# 方法：跑一个「称职玩家」bot（沿用 reputation_curve_probe 的动作集），
# 逐月统计每个动作类别的触发次数与当时的可选分支数（决策含量）。
# 分支数=1 记为「机械动作」，分支数>=2 记为「真决策」。

var _passed: int = 0
var _failed: int = 0

func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		print("[FAIL] " + msg)

# 机械动作类别（结果唯一，无分支）
const MECH = ["补货", "交付订单", "代理续约", "加薪", "应诉"]
# 真决策类别（存在分支/权衡）
const DECIS = ["时代抉择", "招聘", "签约代理", "研发立项", "租地标", "买地标",
	"股票买卖", "IPO", "法务防火墙", "NPC事件", "定价", "渠道", "广告"]

func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	var routes: Array = [
		{"id": "heir", "seed": 26201},
		{"id": "tsinghua", "seed": 26202},
		{"id": "speculator", "seed": 26203},
	]
	var agg: Dictionary = {}
	for rt in routes:
		agg = _run(data, String(rt["id"]), int(rt["seed"]), agg)

	print("[AGG] ==== 三路线合计 ====")
	_print_agg(agg)

	# 结论性断言：这是诊断信号，不是回归门禁。
	# 只锁「探针自身能跑通且读数自洽」，不锁具体数值。
	_assert(int(agg["months"]) > 0, "probe ran at least one month")
	_assert(int(agg["mech_total"]) >= 0 and int(agg["decis_total"]) >= 0, "counters non-negative")

	# Q3 对照：开启 auto_restock（1 档）与 v2.9 全托管（3 档 + 管理部配置）后，机械动作能降多少？
	var host: Dictionary = _run_hosted(data, "heir", 26201, 1, 0)
	print("[HOST-M1] 开启补货托管(mode=1)后: mech=%d decis=%d mech/月=%.2f（对照非托管 heir mech=%d）" % [
		int(host["mech"]), int(host["decis"]),
		float(host["mech"]) / float(maxi(1, int(host["months"]))), int(agg["mech_total"]) / 3,
	])
	var host_v29: Dictionary = _run_hosted(data, "heir", 26201, 3, 1)
	var host_v29_mech_m: float = float(host_v29["mech"]) / float(maxi(1, int(host_v29["months"])))
	var host_v29_dec_m: float = float(host_v29["decis"]) / float(maxi(1, int(host_v29["months"])))
	print("[HOST-V29] 开启全托管(mode=3 + 1管理部)后: mech=%d decis=%d mech/月=%.2f decis/月=%.2f 过期单=%d" % [
		int(host_v29["mech"]), int(host_v29["decis"]), host_v29_mech_m, host_v29_dec_m, int(host_v29["expired_orders"]),
	])
	_assert(host_v29_mech_m < 2.0, "v2.9 gate: full automation conservative mech/month < 2.0 (got %.2f)" % host_v29_mech_m)

	# Q4 规模放大：扩张型玩家（代理拉满、自研 12 款）在手动 vs v2.9 全托管+管理部下的微操负担对比
	var exp_res: Dictionary = _run_expansion(data, "heir", 26201, 0, 0)
	print("[EXP-MANUAL] 扩张型手动: mech/月=%.2f decis/月=%.2f 终局自研=%d 代理=%d 员工=%d" % [
		float(exp_res["mech"]) / float(maxi(1, int(exp_res["months"]))),
		float(exp_res["decis"]) / float(maxi(1, int(exp_res["months"]))),
		int(exp_res["own"]), int(exp_res["ag"]), int(exp_res["staff"]),
	])
	var exp_v29: Dictionary = _run_expansion(data, "heir", 26201, 3, 4)
	var exp_v29_mech_m: float = float(exp_v29["mech"]) / float(maxi(1, int(exp_v29["months"])))
	print("[EXP-V29] 扩张型全托管(mode=3 + 4管理部): mech/月=%.2f decis/月=%.2f 终局自研=%d 代理=%d 员工=%d 托管槽=%d 过期单=%d" % [
		exp_v29_mech_m,
		float(exp_v29["decis"]) / float(maxi(1, int(exp_v29["months"]))),
		int(exp_v29["own"]), int(exp_v29["ag"]), int(exp_v29["staff"]), int(exp_v29["cap"]), int(exp_v29["expired_orders"]),
	])
	_assert(exp_v29_mech_m < 2.0, "v2.9 gate: full automation expansion mech/month < 2.0 (got %.2f)" % exp_v29_mech_m)

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _run(data: DataLoader, protag_id: String, seed_v: int, agg: Dictionary) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "微操审计", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123

	var by_cat: Dictionary = {}      # 类别 → 次数
	var by_year: Dictionary = {}     # 年 → {mech, decis, months}
	var mech_total: int = 0
	var decis_total: int = 0
	var months: int = 0

	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		var before: int = _count_actions(st, data, rng)
		var acts: Array = _bot_step(st, data, rng, m)
		for a in acts:
			var cat: String = String(a)
			by_cat[cat] = int(by_cat.get(cat, 0)) + 1
			if MECH.has(cat):
				mech_total += 1
			elif DECIS.has(cat):
				decis_total += 1
		TurnEngine.advance_month(st, data)
		months += 1

		var y: int = st.year
		if not by_year.has(y):
			by_year[y] = {"mech": 0, "decis": 0, "months": 0}
		var b: Dictionary = by_year[y]
		b["months"] = int(b["months"]) + 1
		for a2 in acts:
			if MECH.has(String(a2)):
				b["mech"] = int(b["mech"]) + 1
			elif DECIS.has(String(a2)):
				b["decis"] = int(b["decis"]) + 1

	print("[ROUTE] %s months=%d end=%s bankrupt=%s mech=%d decis=%d mech/月=%.2f decis/月=%.2f" % [
		protag_id, months, st.date_string(), str(st.bankrupt), mech_total, decis_total,
		float(mech_total) / float(maxi(1, months)), float(decis_total) / float(maxi(1, months)),
	])
	print("[ROUTE] %s 动作分布: %s" % [protag_id, str(by_cat)])

	# 前期 vs 后期
	var early_m: int = 0
	var early_mech: int = 0
	var early_decis: int = 0
	var late_m: int = 0
	var late_mech: int = 0
	var late_decis: int = 0
	for y2 in by_year.keys():
		var bb: Dictionary = by_year[y2]
		if int(y2) < 2015:
			early_m += int(bb["months"])
			early_mech += int(bb["mech"])
			early_decis += int(bb["decis"])
		else:
			late_m += int(bb["months"])
			late_mech += int(bb["mech"])
			late_decis += int(bb["decis"])
	print("[ROUTE] %s 前期(<2015) mech/月=%.2f decis/月=%.2f | 后期(2015+) mech/月=%.2f decis/月=%.2f" % [
		protag_id,
		float(early_mech) / float(maxi(1, early_m)), float(early_decis) / float(maxi(1, early_m)),
		float(late_mech) / float(maxi(1, late_m)), float(late_decis) / float(maxi(1, late_m)),
	])

	# 规模放大：产品/代理/员工数随时间
	print("[ROUTE] %s 终局规模: 自研=%d 代理=%d 员工=%d 场地=%d" % [
		protag_id, st.own_products.size(), st.agencies.size(), st.staff.size(), st.owned_sites.size(),
	])

	agg["months"] = int(agg.get("months", 0)) + months
	agg["mech_total"] = int(agg.get("mech_total", 0)) + mech_total
	agg["decis_total"] = int(agg.get("decis_total", 0)) + decis_total
	agg["early_m"] = int(agg.get("early_m", 0)) + early_m
	agg["early_mech"] = int(agg.get("early_mech", 0)) + early_mech
	agg["early_decis"] = int(agg.get("early_decis", 0)) + early_decis
	agg["late_m"] = int(agg.get("late_m", 0)) + late_m
	agg["late_mech"] = int(agg.get("late_mech", 0)) + late_mech
	agg["late_decis"] = int(agg.get("late_decis", 0)) + late_decis
	return agg


func _run_hosted(data: DataLoader, protag_id: String, seed_v: int, ops_mode: int = 1, mgmt_target: int = 0) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "托管对照", seed_v)
	st.set_auto_ops_mode(ops_mode)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var mech: int = 0
	var decis: int = 0
	var months: int = 0
	var expired_orders: int = 0
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		var acts: Array = _bot_step(st, data, rng, m, ops_mode >= 1, ops_mode, mgmt_target)
		for a in acts:
			if MECH.has(String(a)):
				mech += 1
			elif DECIS.has(String(a)):
				decis += 1
		var evs: Array = TurnEngine.advance_month(st, data)
		for ev in evs:
			if String((ev as Dictionary).get("type", "")) == "orders_expired":
				expired_orders += int((ev as Dictionary).get("count", 0))
		months += 1
	print("[HOST] heir mode=%d mgmt=%d 终局: %s bankrupt=%s 现金=%d 自研=%d 代理=%d" % [
		ops_mode, mgmt_target, st.date_string(), str(st.bankrupt), st.cash, st.own_products.size(), st.agencies.size(),
	])
	return {"mech": mech, "decis": decis, "months": months, "expired_orders": expired_orders}


# 扩张型 bot：尽量多签代理、多立项，模拟「管理规模放大」后的微操负担
func _run_expansion(data: DataLoader, protag_id: String, seed_v: int, ops_mode: int = 0, mgmt_target: int = 0) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "扩张对照", seed_v)
	st.set_auto_ops_mode(ops_mode)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var mech: int = 0
	var decis: int = 0
	var months: int = 0
	var expired_orders: int = 0
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		var acts: Array = _bot_expand(st, data, rng, m, ops_mode, mgmt_target)
		for a in acts:
			if MECH.has(String(a)):
				mech += 1
			elif DECIS.has(String(a)):
				decis += 1
		var evs: Array = TurnEngine.advance_month(st, data)
		for ev in evs:
			if String((ev as Dictionary).get("type", "")) == "orders_expired":
				expired_orders += int((ev as Dictionary).get("count", 0))
		months += 1
	var cap_end: int = int(MarketSim.auto_ops_coverage(st).get("cap", 3))
	print("[EXP] 扩张型 mode=%d mgmt=%d 终局: %s bankrupt=%s 现金=%d" % [ops_mode, mgmt_target, st.date_string(), str(st.bankrupt), st.cash])
	return {"mech": mech, "decis": decis, "months": months, "cap": cap_end, "expired_orders": expired_orders,
		"own": st.own_products.size(), "ag": st.agencies.size(), "staff": st.staff.size()}


func _bot_expand(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int, ops_mode: int = 0, mgmt_target: int = 0) -> Array:
	var out: Array = []
	var managed: Dictionary = (MarketSim.auto_ops_coverage(st)["keys"] as Dictionary) if ops_mode >= 1 else {}
	if not st.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
		out.append("时代抉择")
	if st.debt > 0 and st.cash > 45000:
		TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))
	# 员工扩张到 12（若开启托管，优先配齐目标管理部人数以扩充托管槽位）
	if st.staff.size() < 12 and st.cash > 30000:
		var cands: Array = TalentSim.available_candidates(st, data)
		if not cands.is_empty():
			var mgmt_now: int = int(TalentSim.room_power(st, "mgmt").get("count", 0))
			var room_pick: String = "mgmt" if mgmt_now < mgmt_target else ("lab" if st.staff.size() % 2 == 0 else "sales")
			TalentSim.hire_talent(st, data, int(cands[0]["id"]), room_pick)
			out.append("招聘")
	if ops_mode < 3:
		for emp in st.staff.duplicate():
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15)
				out.append("加薪")
	# 代理拉满（8 款）
	if st.agencies.size() < 8 and st.cash > 80000:
		var avail: Array = MarketSim.available_catalog(st, data)
		for p in avail:
			if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.35:
				MarketSim.sign_agency(st, data, int(p["pid"]), 20)
				out.append("签约代理")
				break
	for od in st.pending_orders.duplicate():
		var pk: String = String(od["product_key"])
		if ops_mode >= 2 and managed.has(pk):
			continue
		if pk.begins_with("ag:"):
			MarketSim.restock_agency(st, int(pk.substr(3)), int(od["qty"]))
		MarketSim.fulfill_order(st, int(od["id"]))
		out.append("交付订单")
	for ag in st.agencies.duplicate():
		var ag_k: String = "ag:%d" % int(ag["pid"])
		if (ops_mode < 3 or not managed.has(ag_k)) and int(ag["months_left"]) <= 2 and st.cash > 25000:
			MarketSim.renew_agency(st, data, int(ag["pid"]))
			out.append("代理续约")
		if (ops_mode < 1 or not managed.has(ag_k)) and int(ag["stock"]) < 35 and st.cash > int(ag["cost_price"]) * 60:
			MarketSim.restock_agency(st, int(ag["pid"]), 50)
			out.append("补货")
	for op in st.own_products.duplicate():
		var op_k: String = "own:%d" % int(op["id"])
		if (ops_mode < 1 or not managed.has(op_k)) and int(op["stock"]) < 50 and st.cash > int(op["unit_cost"]) * 120:
			OperationsSim.restock_own_product(st, int(op["id"]), 100)
			out.append("补货")
	# 自研拉满 12 款
	if st.active_projects.size() < 2 and st.own_products.size() < 12 and st.cash > 90000:
		var cats: Array = OperationsSim.available_categories(st, data)
		if not cats.is_empty():
			var pick_c: Dictionary = cats[st.own_products.size() % cats.size()]
			var dims: Array = pick_c.get("dims", [])
			var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
			OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
			out.append("研发立项")
	if st.owned_sites.size() < 5 and st.cash > 200000:
		var leased: bool = false
		for li in range(data.landmarks.size()):
			var r: Dictionary = EstateSim.lease_landmark(st, data, li, "store" if li % 2 == 0 else "lab")
			if bool(r.get("ok", false)):
				out.append("租地标")
				leased = true
				break
		if not leased and st.cash > 900000:
			for li2 in range(data.landmarks.size()):
				var r2: Dictionary = EstateSim.buy_landmark(st, data, li2, "hq")
				if bool(r2.get("ok", false)):
					out.append("买地标")
					break
	if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
		StockSim.execute_ipo(st, data)
		out.append("IPO")
	if not st.legal_shield_active and st.cash > 400000:
		RivalrySim.toggle_legal_shield(st)
		out.append("法务防火墙")
	for lw in st.active_lawsuits.duplicate():
		RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
		out.append("应诉")
	if not st.pending_npc_event.is_empty():
		NpcEventSim.apply_npc_choice(st, 0)
		out.append("NPC事件")
	return out


func _print_agg(agg: Dictionary) -> void:
	var m: int = int(agg["months"])
	print("[AGG] 总月数=%d 机械动作=%d 真决策=%d" % [m, int(agg["mech_total"]), int(agg["decis_total"])])
	print("[AGG] 机械/月=%.2f 真决策/月=%.2f 机械占比=%.1f%%" % [
		float(agg["mech_total"]) / float(maxi(1, m)),
		float(agg["decis_total"]) / float(maxi(1, m)),
		100.0 * float(agg["mech_total"]) / float(maxi(1, int(agg["mech_total"]) + int(agg["decis_total"]))),
	])
	print("[AGG] 前期 mech/月=%.2f decis/月=%.2f | 后期 mech/月=%.2f decis/月=%.2f" % [
		float(agg["early_mech"]) / float(maxi(1, int(agg["early_m"]))),
		float(agg["early_decis"]) / float(maxi(1, int(agg["early_m"]))),
		float(agg["late_mech"]) / float(maxi(1, int(agg["late_m"]))),
		float(agg["late_decis"]) / float(maxi(1, int(agg["late_m"]))),
	])


func _count_actions(st: GameState, _data: DataLoader, _rng: RandomNumberGenerator) -> int:
	return st.own_products.size() + st.agencies.size() + st.staff.size()


# 与 reputation_curve_probe 同构的 bot，但返回「本月实际触发的动作类别」列表
func _bot_step(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int, hosted: bool = false, ops_mode: int = 0, mgmt_target: int = 0) -> Array:
	var out: Array = []
	var eff_mode: int = ops_mode if ops_mode > 0 else (1 if hosted else 0)
	var managed: Dictionary = (MarketSim.auto_ops_coverage(st)["keys"] as Dictionary) if eff_mode >= 1 else {}

	if not st.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
		out.append("时代抉择")

	if st.debt > 0 and st.cash > 45000:
		TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))

	if st.staff.size() < 4 and st.cash > 12000:
		var cands: Array = TalentSim.available_candidates(st, data)
		if not cands.is_empty():
			var mgmt_now_b: int = int(TalentSim.room_power(st, "mgmt").get("count", 0))
			var pick_room: String = "mgmt" if mgmt_now_b < mgmt_target else ("lab" if st.staff.size() % 2 == 0 else "sales")
			TalentSim.hire_talent(st, data, int(cands[0]["id"]), pick_room)
			out.append("招聘")

	if eff_mode < 3:
		for emp in st.staff.duplicate():
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15)
				out.append("加薪")

	if st.agencies.size() < 2:
		var avail: Array = MarketSim.available_catalog(st, data)
		for p in avail:
			if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.55:
				MarketSim.sign_agency(st, data, int(p["pid"]), 20)
				out.append("签约代理")
				break

	for od in st.pending_orders.duplicate():
		var pk: String = String(od["product_key"])
		if eff_mode >= 2 and managed.has(pk):
			continue
		if pk.begins_with("ag:"):
			MarketSim.restock_agency(st, int(pk.substr(3)), int(od["qty"]))
		MarketSim.fulfill_order(st, int(od["id"]))
		out.append("交付订单")

	for ag in st.agencies.duplicate():
		var ag_k2: String = "ag:%d" % int(ag["pid"])
		if (eff_mode < 3 or not managed.has(ag_k2)) and int(ag["months_left"]) <= 2 and st.cash > 25000:
			MarketSim.renew_agency(st, data, int(ag["pid"]))
			out.append("代理续约")
		if (eff_mode < 1 or not managed.has(ag_k2)) and int(ag["stock"]) < 35 and st.cash > int(ag["cost_price"]) * 60:
			MarketSim.restock_agency(st, int(ag["pid"]), 50)
			out.append("补货")

	for op in st.own_products.duplicate():
		var op_k2: String = "own:%d" % int(op["id"])
		if (eff_mode < 1 or not managed.has(op_k2)) and int(op["stock"]) < 50 and st.cash > int(op["unit_cost"]) * 120:
			OperationsSim.restock_own_product(st, int(op["id"]), 100)
			out.append("补货")

	if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash > 90000 and m % 28 == 2:
		var cats: Array = OperationsSim.available_categories(st, data)
		if not cats.is_empty():
			var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
			var dims: Array = pick_c.get("dims", [])
			var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
			OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
			out.append("研发立项")

	if st.owned_sites.size() < 2 and st.cash > 120000:
		EstateSim.lease_landmark(st, data, 0, "store")
		out.append("租地标")

	if st.cash > 650000 and st.owned_sites.size() < 3:
		EstateSim.buy_landmark(st, data, 2, "hq")
		out.append("买地标")

	if m == 24 and st.cash > 150000 and not st.stocks.is_empty():
		StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
		out.append("股票买卖")
	if m == 96 and not st.stocks.is_empty() and int(st.stocks[0]["held_shares"]) > 0:
		StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"]))
		out.append("股票买卖")

	if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
		StockSim.execute_ipo(st, data)
		out.append("IPO")

	if not st.legal_shield_active and st.cash > 400000:
		RivalrySim.toggle_legal_shield(st)
		out.append("法务防火墙")

	for lw in st.active_lawsuits.duplicate():
		RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
		out.append("应诉")

	if not st.pending_npc_event.is_empty():
		NpcEventSim.apply_npc_choice(st, 0)
		out.append("NPC事件")

	return out
