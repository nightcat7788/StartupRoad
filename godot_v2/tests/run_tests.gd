extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _init() -> void:
	print("=== ZGC V2 Complete: Full Unit & 43-Year Multi-Route Balance Suite ===")
	var data: DataLoader = DataLoader.load_all("res://data")
	_assert(data.protagonists.size() == 5, "Expected 5 protagonists")
	_assert(data.categories.size() == 20, "Expected 20 categories (16 classic + 4 modern), got %d" % data.categories.size())
	_assert(data.catalog_products.size() == 100, "Expected 100 catalog products, got %d" % data.catalog_products.size())
	_assert(data.landmarks.size() == 22, "Expected 22 landmarks (14 towers + 8 vacant land plots)")
	_assert(data.city_cols == 36 and data.city_rows == 36, "Expected 36x36 Zhongguancun metropolis grid")
	_assert(data.talents.size() == 55, "Expected 55 talents")
	_assert(data.stocks.size() == 20, "Expected 20 industry stocks")
	_assert(data.era_events.size() == 19, "Expected 19 era events")
	_assert(data.milestones.size() == 10, "Expected 10 milestones")

	# 1. Progressive 1984 locks + post-unlock stock trading, bank credit, rivalry spy/lawsuit, era events & V2 save/load roundtrip
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "中关村先锋", 2026)
	_assert(st.stocks.size() == 20, "GameState should initialize 20 stocks")
	_assert(not bool(StockSim.buy_stock(st, int(st.stocks[0]["id"]), 100)["ok"]), "1984-01 stock exchange must be closed")
	_assert(not bool(RivalrySim.toggle_legal_shield(st)["ok"]), "1984-01 IP legal shield must be locked")

	var loan_res: Dictionary = StockSim.take_bank_loan(st, data, 50000)
	_assert(bool(loan_res["ok"]) and st.debt == 50000, "Bank loan failed")
	var rep_res: Dictionary = TurnEngine.repay_debt(st, 20000)
	_assert(bool(rep_res["ok"]) and st.debt == 30000, "Repay debt failed")

	# 1b. 测试可拍购储备空地：禁止租赁 -> 拍下空地囤地(免月租+计入净资产) -> 自主选型开工自建大楼
	st.cash = 350000
	var lease_vac: Dictionary = EstateSim.lease_landmark(st, data, 14, "store")
	_assert(not bool(lease_vac["ok"]), "Vacant land plot must not be leasable")
	var buy_land_r: Dictionary = EstateSim.buy_vacant_land(st, data, 14)
	_assert(bool(buy_land_r["ok"]), "Buy vacant land plot 14 failed: %s" % String(buy_land_r.get("msg", "")))
	var land_s: Dictionary = EstateSim.get_site_by_landmark(st, 14)
	_assert(String(land_s.get("mode", "")) == "land_only" and int(land_s.get("monthly_rent", -1)) == 0, "Bought vacant land must be land_only with 0 rent")
	var dev_r: Dictionary = EstateSim.develop_vacant_land(st, data, 14, "lab")
	_assert(bool(dev_r["ok"]), "Develop vacant land plot 14 into lab failed: %s" % String(dev_r.get("msg", "")))
	var built_s: Dictionary = EstateSim.get_site_by_landmark(st, 14)
	_assert(String(built_s.get("mode", "")) == "owned" and String(built_s.get("role", "")) == "lab" and int(built_s.get("staff_capacity", 0)) >= 80, "Developed plot must become owned lab with full capacity")

	# 推进到 1991 年（沪深交易所开市 & 版权暗战法务已解锁）测试股市与商战法务全流程
	st.year = 1991
	st.month = 1
	st.turn_index = 84
	ProgressionSim.sync_feature_unlocks(st, [])
	var b_res: Dictionary = StockSim.buy_stock(st, int(st.stocks[0]["id"]), 200)
	_assert(bool(b_res["ok"]) and int(st.stocks[0]["held_shares"]) == 200, "Buy stock failed")
	var s_res: Dictionary = StockSim.sell_stock(st, int(st.stocks[0]["id"]), 100)
	_assert(bool(s_res["ok"]) and int(st.stocks[0]["held_shares"]) == 100, "Sell stock failed")

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	var sh_res: Dictionary = RivalrySim.toggle_legal_shield(st)
	_assert(bool(sh_res["ok"]) and st.legal_shield_active, "Toggle legal shield failed")
	var spy_m: Dictionary = RivalrySim.run_spy_operation(st, data, "market_intel", rng)
	_assert(bool(spy_m["ok"]) and st.spy_ops_done == 1, "Market intel spy op failed")
	var spy_m_dup: Dictionary = RivalrySim.run_spy_operation(st, data, "market_intel", rng)
	_assert(not bool(spy_m_dup["ok"]), "Same-turn spy op cooldown must block duplicate spam")
	var spy_p: Dictionary = RivalrySim.run_spy_operation(st, data, "poach_infiltrate", rng)
	_assert(bool(spy_p["ok"]) and not st.poach_discount_ids.is_empty(), "Poach infiltrate failed")

	# Audit Regression Suite: Data integrity, exploit guards, deadlock guard & dual-occupancy guard
	_assert(data.block_defs.has("16") and data.block_defs.has("17") and int(data.block_defs["17"]["floors"]) == 17, "Missing block_defs 16/17 for 大众楼 & 中关村188大楼")
	var bad_tf: bool = false
	for co_d in data.companies:
		if int(co_d.get("tech_focus", 0)) == 14:
			bad_tf = true
	_assert(not bad_tf, "Companies must not reference nonexistent tech_focus 14")

	var st_aud: GameState = TurnEngine.create_new_game(data, "speculator", "合规测试", 2026)
	# 1. Loan/repay infinite reputation exploit blocked
	var rep0: int = st_aud.reputation
	StockSim.take_bank_loan(st_aud, data, 50000)
	TurnEngine.repay_debt(st_aud, 50000)
	var rep1: int = st_aud.reputation
	StockSim.take_bank_loan(st_aud, data, 50000)
	TurnEngine.repay_debt(st_aud, 50000)
	_assert(rep1 == rep0 + 5 and st_aud.reputation == rep1, "Loan/repay loop must only grant +5 rep once per year")

	# 2. Leasing rival-occupied landmark blocked; buy_landmark on vacant plot blocked
	var rv_lid: int = int(st_aud.rival_sites.keys()[0]) if not st_aud.rival_sites.is_empty() else 3
	st_aud.cash = 500000
	_assert(not bool(EstateSim.lease_landmark(st_aud, data, rv_lid, "lab")["ok"]), "Must block leasing rival-occupied landmark")
	_assert(not bool(EstateSim.buy_landmark(st_aud, data, 14, "hq")["ok"]), "buy_landmark must reject vacant plot")

	# 3. Undeveloped land_only plot does NOT upgrade HQ tier
	st_aud.cash = 200000
	EstateSim.buy_vacant_land(st_aud, data, 14)
	_assert(st_aud.office_tier == 1, "Undeveloped land_only plot must not upgrade HQ tier")

	# 4. Retired agency restock blocked
	var avail0: Array = MarketSim.available_catalog(st_aud, data)
	var pid0: int = int(avail0[0]["pid"]) if not avail0.is_empty() else 0
	var s_ag: Dictionary = MarketSim.sign_agency(st_aud, data, pid0, 10)
	_assert(bool(s_ag["ok"]) and not st_aud.agencies.is_empty(), "Sign starter agency failed")
	st_aud.agencies[0]["retired"] = true
	_assert(not bool(MarketSim.restock_agency(st_aud, pid0, 50)["ok"]), "Retired agency must not allow restock")

	# 5. Zero-cost morale_proposal choice prevents <¥800 deadlock
	st_aud.cash = 100
	st_aud.pending_npc_event = {
		"kind": "morale_proposal", "staff_id": -1, "staff_name": "测试员",
		"choices": [
			{"label": "沙龙", "action": "team_salon", "cost": 3000},
			{"label": "慰问", "action": "personal_care", "cost": 800},
			{"label": "免费表彰", "action": "encourage_free", "cost": 0},
		],
	}
	var free_npc: Dictionary = NpcEventSim.apply_npc_choice(st_aud, 2)
	_assert(bool(free_npc["ok"]) and st_aud.pending_npc_event.is_empty(), "morale_proposal zero-cost choice must resolve cleanly at low cash")

	# Verify lawsuit resolution
	st.active_lawsuits.append({"id": 99, "kind": "plaintiff", "opponent": "山寨公司", "reason": "抄袭代码", "claim_amount": 80000, "months_left": 2})
	var law_res: Dictionary = RivalrySim.resolve_lawsuit(st, 99, "settle", rng)
	_assert(bool(law_res["ok"]) and st.lawsuits_won >= 1, "Lawsuit settle failed")

	# Verify V2 multi-slot save/load roundtrip preserves all new fields
	var sv_path: String = "user://test_v2_complete_slot.json"
	_assert(st.save_to_file(sv_path), "Save V2 state failed")
	var ld: GameState = GameState.load_from_file(sv_path)
	_assert(ld != null and ld.stocks.size() == 20 and ld.legal_shield_active and ld.spy_ops_done == 2 and ld.lawsuits_won >= 1, "V2 save/load mismatch")
	var meta: Dictionary = GameState.slot_meta(sv_path)
	_assert(bool(meta.get("exists", false)) and String(meta.get("company_name", "")) == "中关村先锋", "Slot meta check failed")

	# 2. Multi-route 43-year (516 months, 1984 -> 2026) balance simulations!
	var routes: Array = [
		{"id": "speculator", "name": "实业+自研+IPO标准线", "seed": 1984},
		{"id": "tsinghua", "name": "高校极客研发冲刺线", "seed": 1988},
		{"id": "comeback", "name": "高利贷硬核逆袭线", "seed": 1992},
	]
	for rt in routes:
		var sim_st: GameState = _run_43_year_route(data, String(rt["id"]), int(rt["seed"]))
		var ev_final: Dictionary = ProgressionSim.evaluate_final_score(sim_st, data)
		var total_own_p: int = maxi(sim_st.own_products.size(), sim_st.total_own_products_launched)
		print("[43Y Route: %s] End=%s Completed43Y=%s Bankrupt=%s Cash=%s NetWorth=%s OwnProd=%d(Live=%d) IPO=%s Milestones=%d/10 Grade=%s" % [
			String(rt["name"]), sim_st.date_string(), str(sim_st.completed_43_years), str(sim_st.bankrupt),
			ThemeFactory.fmt_compact_money(sim_st.cash), ThemeFactory.fmt_compact_money(sim_st.net_worth(data)),
			total_own_p, sim_st.own_products.size(), str(sim_st.ipo_completed), sim_st.achieved_milestones.size(), String(ev_final["grade"])
		])
		_assert(not sim_st.bankrupt, "Route %s went bankrupt!" % String(rt["name"]))
		_assert(sim_st.completed_43_years, "Route %s did not complete 43 years!" % String(rt["name"]))
		_assert(sim_st.ipo_completed, "Route %s should reach IPO within 43 years" % String(rt["name"]))
		_assert(total_own_p >= 6, "Route %s should develop multiple products across eras (got %d)" % [String(rt["name"]), total_own_p])
		_assert(sim_st.achieved_milestones.size() >= 7, "Route %s should unlock >=7 milestones (got %d)" % [String(rt["name"]), sim_st.achieved_milestones.size()])
		_assert(sim_st.triggered_event_ids.size() == 19, "Route %s should experience all 19 era events (got %d)" % [String(rt["name"]), sim_st.triggered_event_ids.size()])

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _run_43_year_route(data: DataLoader, protag_id: String, seed_v: int) -> GameState:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "测试科技", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		# Handle era events automatically
		if not st.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
		# Pay down high-interest debt aggressively
		if st.debt > 0 and st.cash > 45000:
			TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))
		# Hire initial core staff
		if st.staff.size() < 4 and st.cash > 12000:
			var cands: Array = TalentSim.available_candidates(st, data)
			if not cands.is_empty():
				TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales")
		# Keep loyalty healthy
		for emp in st.staff:
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15)
		# Sign early agency to generate cashflow
		if st.agencies.size() < 2:
			var avail: Array = MarketSim.available_catalog(st, data)
			for p in avail:
				if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.55:
					MarketSim.sign_agency(st, data, int(p["pid"]), 20)
					break
		# Restock & fulfill orders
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
		# Develop new era products across 43 years
		if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash > 90000 and m % 28 == 2:
			var cats: Array = OperationsSim.available_categories(st, data)
			var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
			var dims: Array = pick_c.get("dims", [])
			var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
			OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
		# Expand estate & buy flagship tower
		if st.owned_sites.size() < 2 and st.cash > 120000:
			EstateSim.lease_landmark(st, data, 0, "store")
		if st.cash > 650000 and st.owned_sites.size() < 3:
			EstateSim.buy_landmark(st, data, 2, "hq")
		# Stock investment & IPO
		if m == 24 and st.cash > 150000:
			StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
		if m == 96 and int(st.stocks[0]["held_shares"]) > 0:
			StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"]))
		if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
			StockSim.execute_ipo(st, data)
		# Rivalry shield & lawsuits
		if not st.legal_shield_active and st.cash > 400000:
			RivalrySim.toggle_legal_shield(st)
		for lw in st.active_lawsuits.duplicate():
			RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
		TurnEngine.advance_month(st, data)
	return st
