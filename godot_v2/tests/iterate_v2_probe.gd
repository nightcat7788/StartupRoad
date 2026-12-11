extends SceneTree

# H 方向 · V2+ iteration score stacking probe (read-only design tool, not in CI).
# Question: should an iterated product start from the predecessor's score and add on top?
# Current formula recomputes from team/facilities + a per-version constant, with a floor.
# This probe never mutates game state. It only reads and recomputes.

const SEED: int = 77031


func _w(v: int) -> String:
	var a: float = absf(float(v))
	var sign_s: String = "-" if v < 0 else ""
	if a >= 100000000.0:
		return "%s%.2fY" % [sign_s, a / 100000000.0]
	if a >= 10000.0:
		return "%s%.1fW" % [sign_s, a / 10000.0]
	return "%s%d" % [sign_s, int(a)]


func _step_bonus(ver: int) -> float:
	return maxf(2.0, 4.0 - 0.5 * float(ver - 1))


func _qfloor(prev: int) -> int:
	return OperationsSim.iteration_quality_floor(prev)


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	print("========== H probe: iterate V2 score stacking (read-only) ==========")
	_q1_terms()
	_q2_sequence(data)
	_q3_replay(data)
	print("[H_DONE]")
	quit(0)


func _q1_terms() -> void:
	print("[H_Q1] H1 step bonus: V2=%.1f V3=%.1f V4=%.1f V5+=%.1f" % [_step_bonus(2), _step_bonus(3), _step_bonus(4), _step_bonus(5)])
	print("[H_Q1] floor prev+0 clamp[40,94]: 60->%d 70->%d 80->%d 88->%d 95->%d" % [_qfloor(60), _qfloor(70), _qfloor(80), _qfloor(88), _qfloor(95)])


# expected score with aligned focus and rng mean (+1), no floor applied
func _exp_score(lead_tech: float, support_avg: float, support_cnt: int, weights: Array, ver: int, prev_q: int = 0) -> float:
	var eff_tech: float = 0.68 * lead_tech + 0.32 * support_avg
	var support_syn: float = minf(10.0, float(support_cnt) * 2.2)
	var team_raw: float = eff_tech * 0.60 + 2.0 + support_syn
	var base_q: float = OperationsSim.expected_base_q(team_raw, ver, prev_q)
	var align_avg: float = 0.0
	for i in range(3):
		align_avg += 10.0 * float(weights[i])
	return clampf(base_q + align_avg / 10.0 + 1.0, 35.0, 99.0)


func _q2_sequence(data: DataLoader) -> void:
	var lead_tech: float = 75.0
	var support_avg: float = 60.0
	var support_cnt: int = 3
	print("[H_Q2] fixed config: lead 75, support avg 60 x3, other bonuses 0, focus aligned")
	print("[H_Q2] cat | weights | V1 | V2 | V3 | V4 | V2-V1 | V3-V1")
	for c in data.categories:
		var cat: Dictionary = data.categories_by_id[int(c["id"])]
		var dims: Array = cat.get("dims", [])
		if dims.size() < 3:
			continue
		var weights: Array = [int(dims[0].get("weight", 3)), int(dims[1].get("weight", 3)), int(dims[2].get("weight", 3))]
		var e1: float = _exp_score(lead_tech, support_avg, support_cnt, weights, 1)
		var e2: float = _exp_score(lead_tech, support_avg, support_cnt, weights, 2, int(round(e1)))
		var e3: float = _exp_score(lead_tech, support_avg, support_cnt, weights, 3, int(round(e2)))
		var e4: float = _exp_score(lead_tech, support_avg, support_cnt, weights, 4, int(round(e3)))
		print("[H_Q2] %s | %s | %.1f | %.1f | %.1f | %.1f | %+.1f | %+.1f" % [String(cat.get("name", "")), str(weights), e1, e2, e3, e4, e2 - e1, e3 - e1])
	var std_one: float = 7.0 / sqrt(12.0)
	print("[H_Q2] per-dim rng U(-3,5): mean +1, std %.2f; weighted std ~ %.2f; std of (Vn - Vn-1) ~ %.2f" % [std_one, std_one * 0.6, std_one * 0.6 * sqrt(2.0)])
	var eff_t: float = 0.68 * lead_tech + 0.32 * support_avg
	var team_q: float = eff_t * 0.60 + 2.0 + minf(10.0, float(support_cnt) * 2.2) + 10.0 + 1.0
	print("[H_Q2] raw team score (no version term) = %.1f -> a recomputed Vn falls below predecessor when predecessor score > %.1f" % [team_q, team_q])


# basic bot (identical to d1_credit_sens_probe / site_scale_probe, keeps baseline reproducible)
func _basic_step(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int) -> void:
	if not st.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
	var buf: int = 120000 if st.debt > 0 else 60000
	if st.debt > 0 and st.cash > buf * 4:
		TurnEngine.repay_debt(st, mini(st.debt, st.cash - buf))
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
	if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
		StockSim.execute_ipo(st, data)
	if not st.legal_shield_active and st.cash > 400000:
		RivalrySim.toggle_legal_shield(st)
	for lw in st.active_lawsuits.duplicate():
		RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)


# Q3: run the real 43-year game once with the basic bot, record every own-product launch
# (category, version, score, year). Then replay the launch sequence offline with an additive rule
# V_n >= V_{n-1} + delta and estimate price / sales-factor / competitiveness deltas per product.
# The live game is never modified; the additive rule is evaluated purely on the recorded sequence.
func _q3_replay(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "H_iter", SEED)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 123
	var launches: Array = []
	var seen: Dictionary = {}
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_basic_step(st, data, rng, m)
		TurnEngine.advance_month(st, data)
		for op in st.own_products:
			var pid: int = int(op.get("id", -1))
			if seen.has(pid):
				continue
			seen[pid] = true
			launches.append({
				"cat": int(op.get("category_id", -1)),
				"ver": int(op.get("version", 1)),
				"q": int(op.get("weighted_score", 65)),
				"year": int(st.year),
				"price": int(op.get("sell_price", 0)),
				"base": int(op.get("base_price", 0)),
				"kind": String(op.get("kind", "software")),
			})
	_print_launches(launches)
	var n: int = launches.size()
	var ge90: int = 0
	var v2p: int = 0
	var drops: int = 0
	var max_q: int = 0
	var sum_gain: float = 0.0
	var gain_n: int = 0
	var by_cat: Dictionary = {}
	for l in launches:
		max_q = maxi(max_q, int(l["q"]))
		if int(l["q"]) >= 90:
			ge90 += 1
		var c: int = int(l["cat"])
		if by_cat.has(c) and int(l["ver"]) >= 2:
			v2p += 1
			var g: float = float(l["q"]) - float(by_cat[c])
			sum_gain += g
			gain_n += 1
			if g < 0.0:
				drops += 1
		by_cat[c] = int(l["q"])
	print("[H_BASE] launches=%d V2+=%d maxQ=%d ge90=%d(%.0f%%) meanGainV2=%+.2f P(Vn<Vn-1)=%.1f%%" % [n, v2p, max_q, ge90, float(ge90) / float(maxi(1, n)) * 100.0, (sum_gain / float(maxi(1, gain_n))), float(drops) / float(maxi(1, gain_n)) * 100.0])
	for delta in [2, 3, 4]:
		_eval_additive(data, launches, delta)


func _print_launches(launches: Array) -> void:
	var parts: Array = []
	for l in launches:
		parts.append("c%dv%d:%d@%d" % [int(l["cat"]), int(l["ver"]), int(l["q"]), int(l["year"])])
	print("[H_LAUNCH] %s" % " ".join(parts))


func _score_factor(q: int) -> float:
	return 0.72 + float(q) / 80.0


func _sell_price(cat_id: int, data: DataLoader, q: int, year: int) -> int:
	var cat: Dictionary = data.categories_by_id.get(cat_id, {})
	if cat.is_empty():
		return 0
	var base_unit_price: int = int(cat.get("base_unit_price", 800))
	var kind: String = String(cat.get("kind", "software"))
	var cpi_m: float = EstateSim.era_product_price_mult(year, int(cat.get("unlock_month", 0)), kind)
	return maxi(280, int(round(float(base_unit_price) * cpi_m * (0.85 + float(q) / 115.0) / 10.0)) * 10)


func _eval_additive(data: DataLoader, launches: Array, delta: int) -> void:
	var by_cat: Dictionary = {}
	var n: int = launches.size()
	var ge90: int = 0
	var max_q: int = 0
	var sum_gain: float = 0.0
	var gain_n: int = 0
	var drops: int = 0
	var raised: int = 0
	var sum_vol: float = 0.0
	var sum_pri: float = 0.0
	var vol_n: int = 0
	var detail: Array = []
	for l in launches:
		var c: int = int(l["cat"])
		var q0: int = int(l["q"])
		var q1: int = q0
		if by_cat.has(c) and int(l["ver"]) >= 2:
			var floor_add: float = float(by_cat[c]) + float(delta)
			if float(q0) < floor_add:
				q1 = clampi(int(round(floor_add)), 35, 99)
			var g: float = float(q1) - float(by_cat[c])
			sum_gain += g
			gain_n += 1
			if g < 0.0:
				drops += 1
			var p0: int = _sell_price(c, data, q0, int(l["year"]))
			var p1: int = _sell_price(c, data, q1, int(l["year"]))
			sum_vol += _score_factor(q1) / _score_factor(q0) - 1.0
			sum_pri += float(p1) / float(maxi(1, p0)) - 1.0
			vol_n += 1
			if q1 != q0:
				raised += 1
			detail.append("c%dv%d:%d->%d" % [c, int(l["ver"]), q0, q1])
		else:
			by_cat[c] = q0
		by_cat[c] = maxi(int(by_cat.get(c, 0)), q1)
		max_q = maxi(max_q, q1)
		if q1 >= 90:
			ge90 += 1
	var mean_gain: float = sum_gain / float(maxi(1, gain_n))
	var mean_vol: float = sum_vol / float(maxi(1, vol_n))
	var mean_pri: float = sum_pri / float(maxi(1, vol_n))
	print("[H_ADD] delta=%d meanGain=%+.2f P(Vn<Vn-1)=%.1f%% maxQ=%d ge90=%.0f%%(%d/%d) raised=%d/%d estPrice%+.1f%% estSalesFactor%+.1f%%" % [delta, mean_gain, float(drops) / float(maxi(1, gain_n)) * 100.0, max_q, float(ge90) / float(maxi(1, n)) * 100.0, ge90, n, raised, gain_n, mean_pri * 100.0, mean_vol * 100.0])
	print("[H_ADDD] delta=%d %s" % [delta, " ".join(detail)])


func _dummy_tail() -> void:
	pass
