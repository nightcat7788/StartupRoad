extends SceneTree

# 中后期规则决策密度门禁探针（1993–2025，33 年全覆盖）
# 验证 1993–2025（33 年）期间，带 neutral_idx 的规则型决策（含高光流派改制 / 行业标准之战 / 技术断崖抉择 / 资本寒冬洗牌 / 后期生态与出海抉择）：
#   1. 总密度 >= 1 次 / 2.5 年（即 33 年内 >= 14 次）
#   2. 每个 4 年滑动窗口 [y, y+3]（y = 1993..2022）至少触发 1 次
#   3. 2014–2025 后段（12 年）规则决策数 >= 5 次（后段决策密度不低于中期）

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _init() -> void:
	print("=== ZGC V2 Mid-to-Late Rule-Decision Density Probe (1993-2025) ===")
	var data: DataLoader = DataLoader.load_all("res://data")
	var st: GameState = TurnEngine.create_new_game(data, "tsinghua", "中期密度测企", 26601)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 26601 + 123

	# 准备要覆盖 5 次技术断崖的品类暴露（cat 11@1994, 8@2002, 12@2004, 10@2007, 13@2010）
	var cliff_targets: Array = [
		{"cat": 11, "prep_year": 1992},
		{"cat": 8, "prep_year": 2000},
		{"cat": 12, "prep_year": 2002},
		{"cat": 10, "prep_year": 2005},
		{"cat": 13, "prep_year": 2008},
	]
	var prepped_cats: Dictionary = {}
	var rule_events: Array = []

	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		if not st.pending_era_event.is_empty():
			var ev: Dictionary = st.pending_era_event
			var ev_id: String = String(ev.get("id", ""))
			var has_neutral: bool = ev.has("neutral_idx") and int(ev.get("neutral_idx", -1)) >= 0
			if st.year >= 1993 and st.year <= 2025 and has_neutral:
				rule_events.append({
					"year": st.year,
					"month": st.month,
					"id": ev_id,
					"title": String(ev.get("title", "")),
					"tag": String(ev.get("chain_tag", "")),
				})
			var n_idx: int = int(ev.get("neutral_idx", -1))
			var pick_i: int = n_idx if n_idx >= 0 else (0 if st.cash > 250000 else 1)
			var res_ev: Dictionary = ProgressionSim.apply_era_choice(st, pick_i, data)
			if not bool(res_ev.get("ok", false)):
				ProgressionSim.apply_era_choice(st, 0, data)

		# 保持健康经营并在各断崖前拥有对应在售自研产品，确保完整测出所有可触发断崖
		if st.staff.size() < 5 and st.cash > 12000:
			var cands: Array = TalentSim.available_candidates(st, data)
			if not cands.is_empty():
				TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales")
		for emp in st.staff:
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15)
		if st.agencies.size() < 2:
			var avail: Array = MarketSim.available_catalog(st, data)
			for p in avail:
				if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.45:
					MarketSim.sign_agency(st, data, int(p["pid"]), 20)
					break
		for ag in st.agencies:
			if int(ag["months_left"]) <= 2 and st.cash > 25000:
				MarketSim.renew_agency(st, data, int(ag["pid"]))
			if int(ag["stock"]) < 35 and st.cash > int(ag["cost_price"]) * 60:
				MarketSim.restock_agency(st, int(ag["pid"]), 50)
		for op in st.own_products:
			if int(op["stock"]) < 50 and st.cash > int(op["unit_cost"]) * 120:
				OperationsSim.restock_own_product(st, int(op["id"]), 100)
		if st.owned_sites.size() < 2 and st.cash > 120000:
			EstateSim.lease_landmark(st, data, 0, "store")
		if st.cash > 650000 and st.owned_sites.size() < 3:
			EstateSim.buy_landmark(st, data, 2, "hq")

		if st.active_projects.is_empty() and st.cash > 90000:
			var chosen_cat: int = -1
			for ct_v in cliff_targets:
				var ct: Dictionary = ct_v as Dictionary
				var cid_t: int = int(ct["cat"])
				if st.year >= int(ct["prep_year"]) and not prepped_cats.has(cid_t):
					chosen_cat = cid_t
					prepped_cats[cid_t] = true
					break
			if chosen_cat >= 0:
				var cd_t: Dictionary = data.categories_by_id.get(chosen_cat, {})
				if not cd_t.is_empty():
					var foc_t: Array = OperationsSim.recommended_focus_for_category(cd_t, 10, 1)
					OperationsSim.start_project(st, data, chosen_cat, "", foc_t)

		if not st.legal_shield_active and st.cash > 400000:
			RivalrySim.toggle_legal_shield(st)
		for lw in st.active_lawsuits.duplicate():
			RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
		TurnEngine.advance_month(st, data)
		if st.year > 2026:
			break

	var total_cnt: int = rule_events.size()
	var span_years: float = 33.0
	var avg_gap_years: float = span_years / float(maxi(1, total_cnt))
	var late_cnt: int = 0
	for re_v in rule_events:
		var re: Dictionary = re_v as Dictionary
		if int(re["year"]) >= 2014 and int(re["year"]) <= 2025:
			late_cnt += 1
		print("[MIDGAME_DECISION] %d-%02d id=%-14s tag=%-10s title=%s" % [
			int(re["year"]), int(re["month"]), String(re["id"]), String(re["tag"]), String(re["title"])
		])
	print("[MIDGAME_SUMMARY] count=%d span=%.0fy density=%.2f/2.5y avg_gap=%.2fy late_2014_2025=%d" % [
		total_cnt, span_years, float(total_cnt) * 2.5 / span_years, avg_gap_years, late_cnt
	])
	_assert(total_cnt >= 14 and avg_gap_years <= 2.5,
		"1993-2025 neutral_idx rule decisions density >= 1 / 2.5y (need >=14, got %d, avg_gap=%.2fy)" % [total_cnt, avg_gap_years])
	_assert(late_cnt >= 5,
		"2014-2025 late segment (12y) neutral_idx rule decisions >= 5 (got %d)" % late_cnt)

	# 检查每个 4 年窗口 [y, y+3] (1993..2022) 至少 1 次
	var empty_windows: Array = []
	for y_start in range(1993, 2023):
		var y_end: int = y_start + 3
		var win_cnt: int = 0
		for re_v2 in rule_events:
			var yr_e: int = int((re_v2 as Dictionary)["year"])
			if yr_e >= y_start and yr_e <= y_end:
				win_cnt += 1
		if win_cnt == 0:
			empty_windows.append("%d-%d" % [y_start, y_end])
		_assert(win_cnt >= 1, "4-year window %d-%d must have >=1 neutral_idx rule decision (got %d)" % [y_start, y_end, win_cnt])
	if not empty_windows.is_empty():
		print("[MIDGAME_EMPTY_WINDOWS] " + ", ".join(empty_windows))

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)
