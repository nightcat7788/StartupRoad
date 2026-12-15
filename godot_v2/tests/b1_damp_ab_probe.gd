extends SceneTree

# B1 友商阻尼 A/B 探针（2 主角 × 6 种子 = 12 局，43 年，basic bot 与审计探针逐字一致）
# 输出 [B1] 每局 lead / rank / nw / 破产；[B1_GATE] 对照审计 §10.3 五门逐条判定。
# 用法：改 _damp_base 系数后重跑，与 A 组（0.70，审计 12-15 读数）对比。

const PROTS: Array = ["heir", "comeback"]
const SEEDS: Array = [77031, 424242, 131072, 99991, 20261215, 777]

func _w(v: int) -> String:
	var a: float = absf(float(v))
	var sign_s: String = "-" if v < 0 else ""
	if a >= 100000000.0:
		return "%s%.2f亿" % [sign_s, a / 100000000.0]
	if a >= 10000.0:
		return "%s%.1f万" % [sign_s, a / 10000.0]
	return "%s%d" % [sign_s, int(a)]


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


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	print("========== B1 rubber-band A/B (2 prot x 6 seeds = 12 runs, 43y) ==========")
	var leads: Array = []
	var ranks: Array = []
	var bankrupt: int = 0
	var nws: Array = []
	for prot in PROTS:
		for sd in SEEDS:
			var out: Dictionary = _run_one(data, String(prot), int(sd))
			leads.append(float(out["lead"]))
			ranks.append(int(out["rank"]))
			nws.append(int(out["nw"]))
			if bool(out["bankrupt"]):
				bankrupt += 1
			print("[B1] %-9s seed=%-9d | lead=%.2fx | rank=%d/%d | nw=%s | %s" % [String(prot), int(sd), float(out["lead"]), int(out["rank"]), int(out["rank_total"]), _w(int(out["nw"])), String(out["end"])])
	_gates(leads, ranks, bankrupt)
	print("[B1_DONE]")
	quit(0)


func _gates(leads: Array, ranks: Array, bankrupt: int) -> void:
	# 审计 §10.3（12-15 修正版）五门：分布门而非均值门
	var n: int = leads.size()
	var sum_l: float = 0.0
	var max_l: float = 0.0
	var min_l: float = 10.0
	var first_cnt: int = 0
	var press_cnt: int = 0
	var capped_cnt: int = 0
	var despair_cnt: int = 0
	for i in range(n):
		var l: float = float(leads[i])
		sum_l += l
		max_l = maxf(max_l, l)
		min_l = minf(min_l, l)
		if int(ranks[i]) == 1:
			first_cnt += 1
		if l < 0.85:
			press_cnt += 1
		if l >= 0.98:
			capped_cnt += 1
		if l < 0.60:
			despair_cnt += 1
	var mean_l: float = sum_l / float(maxi(1, n))
	var g1: bool = press_cnt >= 2 and press_cnt <= 5
	var g2: bool = despair_cnt == 0
	var g3: bool = bankrupt == 0
	var g4: bool = first_cnt <= 5
	var g5: bool = capped_cnt <= 6
	print("[B1_GATE] mean=%.3fx min=%.2fx max=%.2fx | first=%d/%d | press(<0.85)=%d | capped(>=0.98)=%d | despair(<0.60)=%d | bankrupt=%d" % [mean_l, min_l, max_l, first_cnt, n, press_cnt, capped_cnt, despair_cnt, bankrupt])
	print("[B1_GATE] G1 press(<0.85) in [2,5]   : %s   (%d)" % ["PASS" if g1 else "FAIL", press_cnt])
	print("[B1_GATE] G2 despair(<0.60) == 0     : %s   (%d)" % ["PASS" if g2 else "FAIL", despair_cnt])
	print("[B1_GATE] G3 zero bankrupt           : %s   (%d)" % ["PASS" if g3 else "FAIL", bankrupt])
	print("[B1_GATE] G4 first-place <= 5        : %s   (%d)" % ["PASS" if g4 else "FAIL", first_cnt])
	print("[B1_GATE] G5 capped(>=0.98) <= 6     : %s   (%d)" % ["PASS" if g5 else "FAIL", capped_cnt])


func _run_one(data: DataLoader, prot: String, seed_v: int) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, prot, "B1", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_basic_step(st, data, rng, m)
		TurnEngine.advance_month(st, data)
	var ab: Dictionary = st.asset_breakdown(data)
	var nw: int = int(ab.get("net_worth", 0))
	var rk: Dictionary = RivalAiSim.company_rankings(st, data)
	var lst: Array = rk.get("list", [])
	var top_v: float = float(lst[0].get("value", 1)) if not lst.is_empty() else 1.0
	var end: String = "破产 %d.%02d" % [st.year, st.month] if st.bankrupt else "存活 2026.12"
	return {
		"lead": float(nw) / maxf(1.0, top_v),
		"rank": int(rk.get("player_rank", 0)), "rank_total": int(rk.get("total", 0)),
		"nw": nw, "bankrupt": st.bankrupt, "end": end,
	}
