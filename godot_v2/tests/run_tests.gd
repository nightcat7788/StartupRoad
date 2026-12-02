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
	print("=== ZGC V2 Godot 4 Headless Core & 15-Year Balance Tests ===")
	var data: DataLoader = DataLoader.load_all("res://data")
	_assert(data.protagonists.size() == 5, "Expected 5 protagonists, got %d" % data.protagonists.size())
	_assert(data.categories.size() == 16, "Expected 16 categories, got %d" % data.categories.size())
	_assert(data.catalog_products.size() == 68, "Expected 68 catalog products, got %d" % data.catalog_products.size())
	_assert(data.city_cols == 26 and data.city_rows == 32, "Expected 26x32 map")
	_assert(data.landmarks.size() == 14, "Expected 14 landmarks, got %d" % data.landmarks.size())
	_assert(data.talents.size() == 55, "Expected 55 legendary talents, got %d" % data.talents.size())

	# Test 1: All 5 protagonists creation + save/load roundtrip
	for p in data.protagonists:
		var pid: String = String(p["id"])
		var st: GameState = TurnEngine.create_new_game(data, pid, "测试科技", 42)
		_assert(st.cash == int(p["cash"]), "Protagonist %s initial cash mismatch" % pid)
		_assert(st.debt == int(p["debt"]), "Protagonist %s initial debt mismatch" % pid)
		_assert(st.owned_sites.size() == 1, "Protagonist %s should start with 1 starter site" % pid)

	# Test 2: Agency + 3D-weighted R&D + Estate + Talent + Save/Load full loop
	var state: GameState = TurnEngine.create_new_game(data, "speculator", "中关村先锋", 2026)
	var cands: Array = TalentSim.available_candidates(state, data)
	_assert(cands.size() == 55, "All 55 talents available initially")
	# Hire top free agent (裘伯钧) into lab and another into sales
	var hired_lab: Dictionary = TalentSim.hire_talent(state, data, int(cands[0]["id"]), "lab")
	_assert(bool(hired_lab["ok"]), "Hire lab talent failed: %s" % String(hired_lab.get("msg", "")))
	var hired_sales: Dictionary = TalentSim.hire_talent(state, data, int(cands[1]["id"]), "sales")
	_assert(bool(hired_sales["ok"]), "Hire sales talent failed: %s" % String(hired_sales.get("msg", "")))

	# Sign WPS 1.0 (pid 58) & PC人猿 (pid 59)
	var ag1: Dictionary = MarketSim.sign_agency(state, data, 58, 30)
	_assert(bool(ag1["ok"]), "Sign agency pid 58 failed: %s" % String(ag1.get("msg", "")))
	var ag2: Dictionary = MarketSim.sign_agency(state, data, 59, 40)
	_assert(bool(ag2["ok"]), "Sign agency pid 59 failed: %s" % String(ag2.get("msg", "")))

	# Start a 3D-weighted R&D project in category 0 (weights 3/3/4)
	var proj_res: Dictionary = OperationsSim.start_project(state, data, 0, "先锋文字 1.0", [3, 3, 4])
	_assert(bool(proj_res["ok"]), "Start R&D project failed: %s" % String(proj_res.get("msg", "")))

	# Save & reload roundtrip check
	var save_path: String = "user://test_v2_save.json"
	_assert(state.save_to_file(save_path), "Save file failed")
	var loaded: GameState = GameState.load_from_file(save_path)
	_assert(loaded != null and loaded.cash == state.cash and loaded.agencies.size() == 2 and loaded.active_projects.size() == 1, "Save/load state mismatch")

	# Simulate 12 months (1 year) active play: auto-restock & fulfill orders
	for _m in range(12):
		for od in loaded.pending_orders.duplicate():
			var pkey: String = String(od["product_key"])
			if pkey.begins_with("ag:"):
				var pid: int = int(pkey.substr(3))
				MarketSim.restock_agency(loaded, pid, int(od["qty"]))
			MarketSim.fulfill_order(loaded, int(od["id"]))
		for ag in loaded.agencies:
			if int(ag["stock"]) < 35 and loaded.cash > int(ag["cost_price"]) * 50:
				MarketSim.restock_agency(loaded, int(ag["pid"]), 50)
		for op in loaded.own_products:
			if int(op["stock"]) < 40 and loaded.cash > int(op["unit_cost"]) * 80:
				OperationsSim.restock_own_product(loaded, int(op["id"]), 80)
		TurnEngine.advance_month(loaded, data)

	print("[Year 1 Sim] Date=%s Cash=¥%d NetWorth=¥%d OwnProducts=%d OfficeTier=%d" % [
		loaded.date_string(), loaded.cash, loaded.net_worth(data), loaded.own_products.size(), loaded.office_tier
	])
	_assert(not loaded.bankrupt, "Year 1 active play should not go bankrupt")
	_assert(loaded.own_products.size() >= 1, "Year 1 should finish at least 1 self-developed product")
	_assert(loaded.cash > 180000, "Year 1 active play should show strong positive cashflow (got ¥%d)" % loaded.cash)

	# Lease another landmark & expand to verify estate loop
	var lease_res: Dictionary = EstateSim.lease_landmark(loaded, data, 0, "store")
	_assert(bool(lease_res["ok"]), "Lease landmark 0 failed: %s" % String(lease_res.get("msg", "")))
	var up_res: Dictionary = EstateSim.upgrade_site(loaded, 0)
	_assert(bool(up_res["ok"]), "Upgrade landmark 0 failed: %s" % String(up_res.get("msg", "")))

	# Simulate remaining 14 years (total 15 years = 180 months)
	for _m2 in range(168):
		for ag in loaded.agencies:
			if int(ag["months_left"]) <= 2 and loaded.cash > 20000:
				MarketSim.renew_agency(loaded, data, int(ag["pid"]))
			if int(ag["stock"]) < 40 and loaded.cash > int(ag["cost_price"]) * 60:
				MarketSim.restock_agency(loaded, int(ag["pid"]), 60)
		for op in loaded.own_products:
			if int(op["stock"]) < 50 and loaded.cash > int(op["unit_cost"]) * 100:
				OperationsSim.restock_own_product(loaded, int(op["id"]), 100)
		if loaded.active_projects.is_empty() and loaded.own_products.size() < 6 and loaded.cash > 80000:
			var avail_cats: Array = OperationsSim.available_categories(loaded, data)
			var pick_cat: Dictionary = avail_cats[loaded.own_products.size() % avail_cats.size()]
			OperationsSim.start_project(loaded, data, int(pick_cat["id"]))
		TurnEngine.advance_month(loaded, data)

	print("[Year 15 Sim] Date=%s Cash=¥%d NetWorth=¥%d OwnProducts=%d Sites=%d Tier=%d" % [
		loaded.date_string(), loaded.cash, loaded.net_worth(data), loaded.own_products.size(), loaded.owned_sites.size(), loaded.office_tier
	])
	_assert(not loaded.bankrupt, "15-year simulation should survive")
	_assert(loaded.cash > 500000, "15-year active play should scale into a tech leader (got ¥%d)" % loaded.cash)

	# Test 3: Hardest protagonist ("comeback": 25k cash, 100k high-interest debt) can pay down debt
	var hard: GameState = TurnEngine.create_new_game(data, "comeback", "逆袭科技", 99)
	_assert(hard.debt == 100000 and hard.cash == 25000, "Comeback start mismatch")
	var rep: Dictionary = TurnEngine.repay_debt(hard, 10000)
	_assert(bool(rep["ok"]) and hard.debt == 90000 and hard.cash == 15000, "Debt repayment failed")

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
