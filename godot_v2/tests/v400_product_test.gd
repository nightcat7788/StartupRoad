extends SceneTree

var passed := 0
var failed := 0


func _check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", message)


func _init() -> void:
	var data := DataLoader.load_all()
	var st := TurnEngine.create_new_game(data, "heir", "自研测试", 40001)
	var op := {"category_id": 0, "id": 1, "version": 1, "name": "星河", "launch_year": 1984,
		"dev_cost": 10000, "total_sold": 0, "total_revenue": 0, "total_gross_profit": 0, "weighted_score": 80, "stock": 100}
	st.own_products.append(op)
	st.category_max_version["0"] = 1
	st.total_own_products_launched = 1
	var saved := st.to_dict()
	saved.erase("empire")
	_check(ProductLegacy.summary(GameState.from_dict(saved)).text.is_empty(), "No invented sales for an old save")
	var hit := ProductLegacy.sales_goal(op, false)
	var legend := ProductLegacy.sales_goal(op, true)
	_check(legend > hit and ProductLegacy.sales_goal({"launch_year": 2026}, false) > hit, "Volume benchmarks track the launch era")
	op.total_sold = hit - 1
	op.total_revenue = 300000
	op.total_gross_profit = 120000
	op.blockbuster_notified = true
	_check(ProductLegacy.tier(op) == 0, "A financial award alone cannot create a hit")
	op.total_sold = hit
	op.total_gross_profit = 29999
	op.patent_income_total = 100000
	_check(ProductLegacy.tier(op) == 0, "Sales losses cannot be covered by royalty income for a hit")
	op.total_gross_profit = 30000
	_check(ProductLegacy.tier(op) == 1 and ProductLegacy.awareness_bonus(st, 0) == 2, "A real hit gives a modest launch bonus")
	op.total_sold = legend
	op.total_gross_profit = 120000
	op.weighted_score = 79
	_check(ProductLegacy.tier(op) == 1, "Legend requires critical success as well")
	op.weighted_score = 80
	var acquired := op.duplicate()
	acquired.acquired_from_rival = true
	var agency := op.duplicate()
	agency.pid = 1
	_check(ProductLegacy.tier(acquired) == 0 and ProductLegacy.tier(agency) == 0, "Agency and acquired products do not count as original products")
	var cash := st.cash
	var mail := st.inbox_messages.size()
	ProductLegacy.settle(st)
	var notes := st.chronicle.size()
	ProductLegacy.settle(st)
	var report := ProductLegacy.summary(st)
	_check(report.hits == 1 and report.legends == 1 and report.sold == legend and report.revenue == 300000, "Legend is also a hit, counted once")
	_check(st.cash == cash and st.inbox_messages.size() == mail and st.chronicle.size() == notes, "No extra cash, notifications or repeated honors")
	_check(OperationsSim.retire_own_product(st, 1).ok, "Retire the former champion")
	ProductLegacy.archive(st, op)
	_check(ProductLegacy.summary(st).sold == legend and ProductLegacy.summary(st).revenue == 300000, "Retirement and salvage do not duplicate sales")
	var loaded := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	_check(ProductLegacy.summary(loaded).name == "星河" and ProductLegacy.awareness_bonus(loaded, 0) == 4, "Retired champion stays in the archive across reload")
	_check(ProductLegacy.awareness_bonus(loaded, 1) == 0 and OperationsSim.predecessor_preview(loaded, 0).legacy_awareness == 4, "The benefit is specific to the same category")
	var control := GameState.from_dict(loaded.to_dict())
	control.empire.clear()
	var rng := RandomNumberGenerator.new()
	var project := {"name": "星河 2", "version": 2, "category_id": 0, "budget": 40000}
	rng.seed = 40005
	var successor := OperationsSim._finalize_product(loaded, data, project, 72, 2, rng)
	rng.seed = 40005
	var baseline := OperationsSim._finalize_product(control, data, project, 72, 2, rng)
	_check(is_equal_approx(successor.awareness - baseline.awareness, 4.0) and successor.weighted_score == baseline.weighted_score, "Legacy boosts launch recognition without changing ratings")
	loaded.own_products.append(successor)
	successor.total_sold = legend
	successor.total_revenue = 500000
	successor.total_gross_profit = 2000000
	successor.weighted_score = 82
	var before := loaded.to_dict()
	var result := ProductLegacy.summary(loaded)
	_check(result.hits == 2 and result.series == 1 and result.families["0"].sold == 2 * legend and ProductLegacy.awareness_bonus(loaded, 0) == 4, "Several legends cannot stack their benefits")
	_check(loaded.to_dict() == before, "Inspecting the honor roll is read-only")
	print("V400_PRODUCT_RESULTS: passed=%d failed=%d" % [passed, failed])
	print("[SUITE_COMPLETE]")
	quit(1 if failed else 0)
