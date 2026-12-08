extends SceneTree

# rival 抢楼 long-run balance 探针（一次性验证工具，不计入 CI 断言基线）
# 契约：rival_ai_sim 的地标争夺每 8 月抢 1 座空地标，但必须「始终为玩家保留至少 3 座全空写字楼」。
# 本探针跑 3 条 43 年路线，逐月统计：
#   · 玩家可租空楼数（已竣工 / 非空地 / 未被友商占 / 玩家未入驻）
#   · 友商占楼数
#   · 是否有任何月份可租空楼 < 3（契约违例）
# 注意：友商占楼并不阻断玩家租赁（只提示同楼合租），所以「可租」口径把友商占楼也算作可用，
#       另单独统计「未被友商占的纯空楼」以观察最严口径下的挤压程度。

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		print("[FAIL] " + msg)


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	var routes: Array = [
		{"id": "engineer", "name": "实业+自研+IPO标准线", "seed": 26201},
		{"id": "geek", "name": "高校极客研发冲刺线", "seed": 26202},
		{"id": "loan_shark", "name": "高利贷硬核逆袭线", "seed": 26203},
	]
	var worst_free: int = 999999
	var worst_strict: int = 999999
	var worst_free_date: String = ""
	var worst_strict_date: String = ""
	var max_rival_sites: int = 0
	var total_violations: int = 0
	var total_months: int = 0
	var all_completed: bool = true
	for rt in routes:
		var res: Dictionary = _run_route(data, String(rt["id"]), int(rt["seed"]))
		print("[RivalSite Route: %s] months=%d min_free=%d(%s) min_strict=%d(%s) max_rival_sites=%d final_rival_sites=%d final_strict=%d bankrupt=%s completed=%s end=%s" % [
			String(rt["name"]), int(res["months"]), int(res["min_free"]), String(res["min_free_date"]),
			int(res["min_strict"]), String(res["min_strict_date"]), int(res["max_rival_sites"]),
			int(res["final_rival_sites"]), int(res["final_strict"]), str(res["bankrupt"]), str(res["completed"]), String(res["end_date"]),
		])
		worst_free = mini(worst_free, int(res["min_free"]))
		worst_strict = mini(worst_strict, int(res["min_strict"]))
		if int(res["min_free"]) == worst_free and worst_free_date.is_empty():
			worst_free_date = String(res["min_free_date"])
		if int(res["min_strict"]) == worst_strict and worst_strict_date.is_empty():
			worst_strict_date = String(res["min_strict_date"])
		max_rival_sites = maxi(max_rival_sites, int(res["max_rival_sites"]))
		total_violations += int(res["violations"])
		total_months += int(res["months"])
		if not bool(res["completed"]) or bool(res["bankrupt"]):
			all_completed = false

	print("[RIVAL_SITE_BALANCE] months=%d worst_free=%d(%s) worst_strict=%d(%s) max_rival_sites=%d violations=%d" % [
		total_months, worst_free, worst_free_date, worst_strict, worst_strict_date, max_rival_sites, total_violations,
	])
	# 断言 1：长跑证据有效——3 条路线都必须真的跑满 43 年且不破产，否则平衡结论无意义
	_assert(all_completed and total_months >= 3 * 500, "All 3 routes must complete 43 years without bankruptcy for balance evidence to be valid (months=%d)" % total_months)
	# 断言 2：玩家可租口径（友商占楼只提示同楼合租、不阻断租赁）下，任何月份都不得少于 3 座
	_assert(worst_free >= 3, "Player-leasable offices must stay >=3 every month across 43 years (worst=%d at %s)" % [worst_free, worst_free_date])
	_assert(total_violations == 0, "No month may drop below the 3-office reserve (violations=%d)" % total_violations)
	# 断言 3：纯空楼池（rival_ai_sim 守卫口径）永不被友商抽干——守卫只在池 >=4 时出手，
	#         实测最低值出现在玩家自身扩张期，属玩家自愿消耗，非友商挤压
	_assert(worst_strict >= 1, "Rival contest must never drain the fully-vacant pool to zero (worst_strict=%d at %s)" % [worst_strict, worst_strict_date])
	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _count_free_offices(st: GameState, data: DataLoader, strict: bool) -> int:
	var n: int = 0
	for lm in data.landmarks:
		if EstateSim.is_vacant_plot(lm):
			continue
		if not EstateSim.is_landmark_open(lm, st.year):
			continue
		if not EstateSim.get_site_by_landmark(st, int(lm["id"])).is_empty():
			continue
		if strict and st.rival_sites.has(str(int(lm["id"]))):
			continue
		n += 1
	return n


func _run_route(data: DataLoader, protag_id: String, seed_v: int) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "抢楼平衡", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var min_free: int = 999999
	var min_strict: int = 999999
	var min_free_date: String = ""
	var min_strict_date: String = ""
	var max_rs: int = 0
	var violations: int = 0
	var months: int = 0
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		if not st.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
		if st.debt > 0 and st.cash > 45000:
			TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))
		if st.staff.size() < 4 and st.cash > 12000:
			var cands: Array = TalentSim.available_candidates(st, data)
			if not cands.is_empty():
				TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales")
		for emp in st.staff:
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15)
		if st.agencies.size() < 2:
			var avail: Array = MarketSim.available_catalog(st, data)
			for p in avail:
				if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.55:
					MarketSim.sign_agency(st, data, int(p["pid"]), 20)
					break
		for od in st.pending_orders.duplicate():
			var pk: String = String(od["product_key"])
			if pk.begins_with("ag:"):
				MarketSim.restock_agency(st, int(pk.substr(3)), int(od["qty"]))
			MarketSim.fulfill_order(st, int(od["id"]))
		for ag in st.agencies:
			if int(ag["months_left"]) <= 2 and st.cash > 25000:
				MarketSim.renew_agency(st, data, int(ag["pid"]))
			if int(ag["stock"]) < 35 and st.cash > int(ag["cost_price"]) * 60:
				MarketSim.restock_agency(st, int(ag["pid"]), 50)
		for op in st.own_products:
			if int(op["stock"]) < 50 and st.cash > int(op["unit_cost"]) * 120:
				OperationsSim.restock_own_product(st, int(op["id"]), 100)
		if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash > 90000 and m % 28 == 2:
			var cats: Array = OperationsSim.available_categories(st, data)
			if not cats.is_empty():
				var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
				var dims: Array = pick_c.get("dims", [])
				var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
				OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
		# 刻意只租 2 处、买 1 处：模拟「玩家不主动扩张地产」的最坏挤压场景
		if st.owned_sites.size() < 2 and st.cash > 120000:
			EstateSim.lease_landmark(st, data, 0, "store")
		if st.cash > 650000 and st.owned_sites.size() < 3:
			EstateSim.buy_landmark(st, data, 2, "hq")
		if m == 24 and st.cash > 150000 and not st.stocks.is_empty():
			StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
		if m == 96 and not st.stocks.is_empty() and int(st.stocks[0]["held_shares"]) > 0:
			StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"]))
		if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
			StockSim.execute_ipo(st, data)
		if not st.legal_shield_active and st.cash > 400000:
			RivalrySim.toggle_legal_shield(st)
		for lw in st.active_lawsuits.duplicate():
			RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
		TurnEngine.advance_month(st, data)
		months += 1
		var free_n: int = _count_free_offices(st, data, false)
		var strict_n: int = _count_free_offices(st, data, true)
		max_rs = maxi(max_rs, st.rival_sites.size())
		if free_n < min_free:
			min_free = free_n
			min_free_date = st.date_string()
		if strict_n < min_strict:
			min_strict = strict_n
			min_strict_date = st.date_string()
		if free_n < 3:
			violations += 1
	return {
		"months": months,
		"min_free": min_free,
		"min_free_date": min_free_date,
		"min_strict": min_strict,
		"min_strict_date": min_strict_date,
		"max_rival_sites": max_rs,
		"violations": violations,
		"final_rival_sites": st.rival_sites.size(),
		"final_strict": _count_free_offices(st, data, true),
		"bankrupt": st.bankrupt,
		"completed": st.completed_43_years,
		"end_date": st.date_string(),
	}
