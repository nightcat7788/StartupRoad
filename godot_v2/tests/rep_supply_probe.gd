extends SceneTree

# 声望原始供给探针（一次性设计验证工具，不计入 CI 断言基线）
# 目的：封顶会吸收增益，导致「来源归因」严重低估真实供给。
#       本探针每月把声望重置到固定锚点，使任何增益都不会被 cap 吞掉，
#       从而测出各来源的「原始供给量」——这是决定削减幅度的唯一可靠依据。

var _passed: int = 0
var _failed: int = 0

const ANCHOR: int = 50


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		print("[FAIL] " + msg)


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	var routes: Array = [
		{"id": "heir", "seed": 26201},
		{"id": "tsinghua", "seed": 26202},
		{"id": "speculator", "seed": 26203},
	]
	for rt in routes:
		_run_raw_supply(data, String(rt["id"]), int(rt["seed"]))

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _run_raw_supply(data: DataLoader, protag_id: String, seed_v: int) -> void:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "供给审计", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var gains: Dictionary = {}
	var by_era: Dictionary = {}
	var months: int = 0

	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		st.reputation = ANCHOR
		var labels: Array = _bot_step_traced(st, data, rng, m)
		for lb in labels:
			_note(gains, String(lb["src"]), int(lb["d"]))
			_note(by_era, _era_key(st.year), int(lb["d"]))
		var r0: int = st.reputation
		TurnEngine.advance_month(st, data)
		var d_m: int = st.reputation - r0
		if d_m != 0:
			_note(gains, "月度结算", d_m)
			_note(by_era, _era_key(st.year), d_m)
		months += 1

	var total: int = 0
	for k in gains.keys():
		total += int(gains[k])
	print("[SUPPLY] %s seed=%d months=%d 原始总供给=%d 月均=%.2f" % [
		protag_id, seed_v, months, total, float(total) / float(maxi(1, months)),
	])
	print("[SUPPLYSRC] %s 来源原始供给（降序）" % protag_id)
	var srcs: Array = gains.keys()
	srcs.sort_custom(func(a, b): return int(gains[a]) > int(gains[b]))
	for s in srcs:
		var v: int = int(gains[s])
		print("[SUPS] %s %-24s %+5d  占比 %5.1f%%  月均 %.3f" % [
			protag_id, String(s), v, 100.0 * float(v) / float(maxi(1, total)), float(v) / float(maxi(1, months)),
		])
	print("[SUPPLYERA] %s 分年代月均供给" % protag_id)
	for k in ["1984-1992", "1993-2001", "2002-2010", "2011-2018", "2019-2026"]:
		var v2: int = int(by_era.get(k, 0))
		print("[SUPE] %s %s 供给=%d" % [protag_id, k, v2])
	_assert(total > 0, "Rep Supply %s: raw supply measured (got %d)" % [protag_id, total])


func _era_key(year: int) -> String:
	if year <= 1992:
		return "1984-1992"
	if year <= 2001:
		return "1993-2001"
	if year <= 2010:
		return "2002-2010"
	if year <= 2018:
		return "2011-2018"
	return "2019-2026"


func _note(d: Dictionary, k: String, v: int) -> void:
	if v == 0:
		return
	d[k] = int(d.get(k, 0)) + v


func _bot_step_traced(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int) -> Array:
	var out: Array = []
	out.append(_traced("时代抉择", func(): ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1), st))
	out.append(_traced("还债", func():
		if st.debt > 0 and st.cash > 45000:
			TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000)), st))
	out.append(_traced("招聘", func():
		if st.staff.size() < 4 and st.cash > 12000:
			var cands: Array = TalentSim.available_candidates(st, data)
			if not cands.is_empty():
				TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales"), st))
	for emp in st.staff.duplicate():
		out.append(_traced("加薪", func():
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15), st))
	out.append(_traced("签约代理", func():
		if st.agencies.size() < 2:
			var avail: Array = MarketSim.available_catalog(st, data)
			for p in avail:
				if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.55:
					MarketSim.sign_agency(st, data, int(p["pid"]), 20)
					break, st))
	for od in st.pending_orders.duplicate():
		out.append(_traced("交付订单", func():
			var pk: String = String(od["product_key"])
			if pk.begins_with("ag:"):
				MarketSim.restock_agency(st, int(pk.substr(3)), int(od["qty"]))
			MarketSim.fulfill_order(st, int(od["id"])), st))
	for ag in st.agencies.duplicate():
		out.append(_traced("代理续约补货", func():
			if int(ag["months_left"]) <= 2 and st.cash > 25000:
				MarketSim.renew_agency(st, data, int(ag["pid"]))
			if int(ag["stock"]) < 35 and st.cash > int(ag["cost_price"]) * 60:
				MarketSim.restock_agency(st, int(ag["pid"]), 50), st))
	for op in st.own_products.duplicate():
		out.append(_traced("自研补货", func():
			if int(op["stock"]) < 50 and st.cash > int(op["unit_cost"]) * 120:
				OperationsSim.restock_own_product(st, int(op["id"]), 100), st))
	out.append(_traced("研发立项", func():
		if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash > 90000 and m % 28 == 2:
			var cats: Array = OperationsSim.available_categories(st, data)
			if not cats.is_empty():
				var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
				var dims: Array = pick_c.get("dims", [])
				var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
				OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc), st))
	out.append(_traced("租地标", func():
		if st.owned_sites.size() < 2 and st.cash > 120000:
			EstateSim.lease_landmark(st, data, 0, "store"), st))
	out.append(_traced("买地标", func():
		if st.cash > 650000 and st.owned_sites.size() < 3:
			EstateSim.buy_landmark(st, data, 2, "hq"), st))
	out.append(_traced("股票买卖", func():
		if m == 24 and st.cash > 150000 and not st.stocks.is_empty():
			StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
		if m == 96 and not st.stocks.is_empty() and int(st.stocks[0]["held_shares"]) > 0:
			StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"])), st))
	out.append(_traced("IPO", func():
		if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
			StockSim.execute_ipo(st, data), st))
	out.append(_traced("法务防火墙", func():
		if not st.legal_shield_active and st.cash > 400000:
			RivalrySim.toggle_legal_shield(st), st))
	for lw in st.active_lawsuits.duplicate():
		out.append(_traced("应诉", func(): RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng), st))
	out.append(_traced("NPC事件", func():
		if not st.pending_npc_event.is_empty():
			NpcEventSim.apply_npc_choice(st, 0), st))
	return out


func _traced(src: String, fn: Callable, st: GameState) -> Dictionary:
	var r0: int = st.reputation
	fn.call()
	return {"src": src, "d": st.reputation - r0}
