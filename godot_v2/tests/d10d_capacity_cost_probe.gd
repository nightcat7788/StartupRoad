extends SceneTree

# D-10d 预研：门店容量成本曲线（只读）
#   [CAP_ERA]   各年代 total_store_capacity 公式分量：base(65 or site) × era_capacity_scale
#   [CAP_UPG]   硅街电子城(Lv1→2→3→4→5) 各年代扩建费用 / 容量增量 / 每点成本
#   [CAP_BUY]   各地标买价 / 基础容量 / 每点买价 / 租金
#   [CAP_ROI]   basic 真实局：每 60 月 store_cap vs load，每点容量的边际月毛利
#   [CAP_DONE]

const SEED: int = 77031


func _w(v: int) -> String:
	var a: float = absf(float(v))
	var s: String = "-" if v < 0 else ""
	if a >= 100000000.0:
		return "%s%.2f亿" % [s, a / 100000000.0]
	if a >= 10000.0:
		return "%s%.1f万" % [s, a / 10000.0]
	return "%s%d" % [s, int(a)]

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
	var tmp: GameState = TurnEngine.create_new_game(data, "heir", "CAPTMP", SEED)
	print("========== store capacity cost curve ==========")
	print("[CAP_ERA] %-5s | %-10s | %-12s | %-10s" % ["年", "era_scale", "hq-only cap", "site1 cap"])
	for y in [1984, 1990, 1995, 2000, 2005, 2010, 2015, 2020, 2026]:
		var sc: float = EstateSim.era_capacity_scale(y)
		var lm0: Dictionary = data.landmarks_by_id.get(0, {})
		var site1: float = 65.0 + EstateSim.effective_upgrade_base_cap(lm0, "store")
		print("[CAP_ERA] %d    | %-10.2f | %-12d | %-10d" % [y, sc, int(round(65.0 * sc)), int(round(site1 * sc))])
	# 硅街电子城作为 store 角色各级扩建成本（按年代）
	var lm: Dictionary = data.landmarks_by_id.get(0, {})
	var base_cap: float = EstateSim.effective_upgrade_base_cap(lm, "store")
	var inc: int = maxi(1, int(round(base_cap * 0.25)))
	print("[CAP_UPG] 硅街电子城 base_cap=%.0f  每级容量增量=%d  (hq/store Lv1 起步)" % [base_cap, inc])
	print("[CAP_UPG] %-5s | %-9s | %-10s | %-10s | %-11s | %-12s" % ["年", "era_constr", "Lv1→2", "Lv2→3", "Lv3→4", "每点成本(均)"])
	for y in [1984, 1990, 1995, 2000, 2005, 2010, 2016, 2026]:
		tmp.year = y
		var c1: int = EstateSim.current_upgrade_cost(tmp, 1, lm, "store")
		var c2: int = EstateSim.current_upgrade_cost(tmp, 2, lm, "store")
		var c3: int = EstateSim.current_upgrade_cost(tmp, 3, lm, "store")
		var per: int = int((c1 + c2 + c3) / float(inc * 3))
		print("[CAP_UPG] %d    | %-9.2f | %-10s | %-10s | %-11s | %s/点" % [y, EstateSim.era_construction_mult(y), _w(c1), _w(c2), _w(c3), _w(per)])
	print("[CAP_BUY] %-4s | %-14s | %-6s | %-8s | %-8s | %-7s | %-7s" % ["id", "name", "cap", "buy", "rent/m", "cap/点", "open"])
	for l in data.landmarks:
		var cap_i: int = int(l.get("store_capacity", 0))
		if cap_i <= 0:
			continue
		var bp: int = int(l.get("buy_price", 0))
		print("[CAP_BUY] %-4d | %-14s | %-6d | %-8s | %-8s | %-7s | %-7d" % [int(l.get("id", -1)), String(l.get("name", "")), cap_i, _w(bp), _w(int(l.get("monthly_rent", 0))), _w(int(bp / float(maxi(1, cap_i)))), int(l.get("open_year", 0))])
	# 真实局：边际容量价值 = 月毛利 / 月负载（独立 state，不受上面改 year 影响）
	var st: GameState = TurnEngine.create_new_game(data, "heir", "CAP", SEED)
	print("[CAP_ROI] %-5s | %-9s | %-6s | %-10s | %-10s | %-12s" % ["年", "load/cap", "溢出%", "月毛利", "每点月毛利", "每点年毛利"])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 123
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_basic_step(st, data, rng, m)
		TurnEngine.advance_month(st, data)
		if m % 60 == 59:
			var gp: int = int(st.last_turn_breakdown.get("gross_profit", 0))
			var load_i: int = maxi(1, st.last_store_load)
			var per_m: int = int(float(gp) / float(load_i))
			print("[CAP_ROI] %d    | %4d/%-4d | %5d%% | %-10s | %-10s | %-12s" % [st.year, st.last_store_load, st.last_store_cap, st.last_store_overflow_pct, _w(gp), _w(per_m), _w(per_m * 12)])
	print("[CAP_DONE]")
	quit(0)
