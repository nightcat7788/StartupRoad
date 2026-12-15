extends SceneTree

# D-10b 诊断探针（只读）：A=basic / B=basic+广告，每 60 月打门店负载 vs 容量、售罄率。
# 目的：证实「广告拉高需求但门店容量是硬天花板」假设。
#   [D10D_*] [D10D_DONE]

const SEED: int = 77031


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


func _ad_step(st: GameState) -> void:
	var has_product: bool = st.own_products.size() > 0 or st.agencies.size() > 0
	if not has_product:
		st.company_ad_tier = 0
		return
	var c1: int = MarketSim.company_ad_cost(st, 1)
	var c2: int = MarketSim.company_ad_cost(st, 2)
	var last_gp: int = int(st.last_turn_breakdown.get("gross_profit", 0))
	var target: int = 0
	if st.cash > c2 * 24 and last_gp > 0:
		target = 2
	elif st.cash > c1 * 12 and last_gp > 0:
		target = 1
	st.company_ad_tier = target


func _run(label: String, with_ad: bool, data: DataLoader) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "D10D", SEED)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 123
	var tot: Dictionary = {"rev": 0, "gp": 0, "ad": 0, "sold": 0, "stockout_m": 0, "ovf_m": 0}
	print("[D10D_%s] %-7s | %-8s | %-8s | %-6s | %-7s | %-8s | %-8s" % [label, "年", "load/cap", "溢出%", "售罄率", "营收累计", "广告累计", "现金"])
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_basic_step(st, data, rng, m)
		if with_ad:
			_ad_step(st)
		TurnEngine.advance_month(st, data)
		var bd: Dictionary = st.last_turn_breakdown
		tot["rev"] = int(tot["rev"]) + int(bd.get("sales_revenue", 0))
		tot["gp"] = int(tot["gp"]) + int(bd.get("gross_profit", 0))
		tot["ad"] = int(tot["ad"]) + int(bd.get("ad_spend", 0))
		if st.last_store_overflow_pct > 15:
			tot["ovf_m"] = int(tot["ovf_m"]) + 1
		var sold_m: int = 0
		var stock_m: int = 0
		for op in st.own_products:
			sold_m += int(op.get("last_month_sold", 0))
			stock_m += int(op.get("stock", 0))
		for ag in st.agencies:
			sold_m += int(ag.get("last_month_sold", 0))
			stock_m += int(ag.get("stock", 0))
		tot["sold"] = int(tot["sold"]) + sold_m
		if stock_m == 0 and sold_m > 0:
			tot["stockout_m"] = int(tot["stockout_m"]) + 1
		if m % 60 == 59:
			print("[D10D_%s] %4d    | %4d/%-4d | %5d%%  | %5.0f%% | %-8s | %-8s | %-8s" % [label, st.year, st.last_store_load, st.last_store_cap, st.last_store_overflow_pct, float(sold_m) / float(maxi(1, sold_m + stock_m)) * 100.0, _w(int(tot["rev"])), _w(int(tot["ad"])), _w(st.cash)])
	var ab: Dictionary = st.asset_breakdown(data)
	var r: Dictionary = {"net": int(ab.get("net_worth", 0)), "rev": int(tot["rev"]), "gp": int(tot["gp"]), "ad": int(tot["ad"]), "sold": int(tot["sold"]), "ovf_m": int(tot["ovf_m"]), "stockout_m": int(tot["stockout_m"]), "cap": st.last_store_cap, "sites": st.owned_sites.size()}
	print("[D10D_%s] END net=%s rev=%s gp=%s ad=%s sold_total=%d ovf_months(>15%%)=%d stockout_months=%d final_cap=%d sites=%d" % [label, _w(int(r["net"])), _w(int(r["rev"])), _w(int(r["gp"])), _w(int(r["ad"])), int(r["sold"]), int(r["ovf_m"]), int(r["stockout_m"]), int(r["cap"]), int(r["sites"])])
	return r


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	print("========== D-10b diagnostic: store capacity ceiling (seed %d) ==========" % SEED)
	var a: Dictionary = _run("A", false, data)
	var b: Dictionary = _run("B", true, data)
	print("[D10D_SUM] A net=%s rev=%s sold=%d ovf=%d so=%d | B net=%s rev=%s sold=%d ovf=%d so=%d | B/A rev=%.2fx sold=%.2fx net=%.2fx" % [_w(int(a["net"])), _w(int(a["rev"])), int(a["sold"]), int(a["ovf_m"]), int(a["stockout_m"]), _w(int(b["net"])), _w(int(b["rev"])), int(b["sold"]), int(b["ovf_m"]), int(b["stockout_m"]), float(b["rev"]) / float(maxi(1, int(a["rev"]))), float(b["sold"]) / float(maxi(1, int(a["sold"]))), float(b["net"]) / float(maxi(1, int(a["net"])))])
	print("[D10D_DONE]")
	quit(0)
