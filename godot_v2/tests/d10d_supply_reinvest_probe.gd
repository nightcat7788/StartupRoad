extends SceneTree

# D-10d 供给端复投对照探针（只读，零 core 改动）
# 契约见 docs/reviews/GAME-AUDIT-2026-12-15.md §13.8
#   A 组 = basic bot（§13.1 审计读数：净资产 6.47 亿，毛利率 61.4%，不复跑）
#   B 组 = basic bot 骨架逐字不变 + 每月追加 _supply_step（扩店 + 动态补货）
#   _basic_step 由 d10_core_business_probe.gd awk 逐字提取，勿手改。
#   输出 [D10S_*]，[D10S_DONE]

const SEED: int = 77031
const A_NET: float = 647000000.0
const A_GM: float = 0.614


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


# B 组唯一差异：供给端策略（契约 §13.8 写死）。在 _basic_step 之后调用。
func _supply_step(st: GameState, data: DataLoader, ev: Dictionary) -> void:
	# 1. 扩店：溢出 > 30% 且现金充裕 → 升级所有 store/hq 据点
	if st.last_store_overflow_pct > 30:
		for s in st.owned_sites:
			var role: String = String(s.get("role", "hq"))
			if role != "store" and role != "hq":
				continue
			var lvl: int = int(s.get("level", 1))
			if lvl >= 5:
				continue
			var lm: Dictionary = data.landmarks_by_id.get(int(s.get("landmark_id", -1)), {})
			var cost: int = EstateSim.current_upgrade_cost(st, lvl, lm, role)
			if st.cash > cost * 3:
				var r: Dictionary = EstateSim.upgrade_site(st, int(s.get("landmark_id", -1)), data)
				if bool(r.get("ok", false)):
					ev["upg"] = int(ev["upg"]) + 1
		# 主店满级仍溢出 → 租最便宜的可租 store 地标（最多 3 间）
		var n_store: int = 0
		for s2 in st.owned_sites:
			if String(s2.get("role", "")) == "store":
				n_store += 1
		if n_store < 3:
			var best_id: int = -1
			var best_rent: int = 1 << 60
			for lm2 in data.landmarks:
				if EstateSim.is_vacant_plot(lm2) or not EstateSim.is_landmark_open(lm2, st.year):
					continue
				if not EstateSim.allowed_roles_for_landmark(lm2).has("store"):
					continue
				if not EstateSim.get_site_by_landmark(st, int(lm2.get("id", -1))).is_empty():
					continue
				var rnt: int = EstateSim.current_rent(lm2, st.year)
				if rnt < best_rent:
					best_rent = rnt
					best_id = int(lm2.get("id", -1))
			if best_id >= 0 and st.cash > best_rent * 40:
				var r2: Dictionary = EstateSim.lease_landmark(st, data, best_id, "store")
				if bool(r2.get("ok", false)):
					ev["lease"] = int(ev["lease"]) + 1
	# 2. 动态补货：stock < 上月销量 × 2 → 补至 × 3（骨架原规则保留，此处追加）
	for ag in st.agencies:
		var sold: int = int(ag.get("last_month_sold", 0))
		var stock: int = int(ag.get("stock", 0))
		var cp: int = int(ag.get("cost_price", 0))
		if sold > 0 and stock < sold * 2 and st.cash > cp * 200:
			var want: int = sold * 3 - stock
			if want > 0:
				MarketSim.restock_agency(st, int(ag.get("pid", -1)), want)
				ev["restock"] = int(ev["restock"]) + 1
	for op in st.own_products:
		var sold_o: int = int(op.get("last_month_sold", 0))
		var stock_o: int = int(op.get("stock", 0))
		var uc: int = int(op.get("unit_cost", 0))
		if sold_o > 0 and stock_o < sold_o * 2 and st.cash > uc * 200:
			var want_o: int = sold_o * 3 - stock_o
			if want_o > 0:
				OperationsSim.restock_own_product(st, int(op.get("id", -1)), want_o)
				ev["restock"] = int(ev["restock"]) + 1


func _new_slice(y: int) -> Dictionary:
	return {"year": y, "rev": 0, "gp": 0, "rent": 0, "net_op": 0}


func _acc(s: Dictionary, bd: Dictionary) -> void:
	s["rev"] = int(s["rev"]) + int(bd.get("sales_revenue", 0))
	s["gp"] = int(s["gp"]) + int(bd.get("gross_profit", 0))
	s["rent"] = int(s["rent"]) + int(bd.get("rent", 0))
	s["net_op"] = int(s["net_op"]) + int(bd.get("gross_profit", 0)) + int(bd.get("other_operating_rev", 0)) - int(bd.get("operating_expense", 0))


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	print("========== D-10d supply reinvest (seed %d, 43y, basic bot + expand + dynamic restock) ==========" % SEED)
	var st: GameState = TurnEngine.create_new_game(data, "heir", "D10S", SEED)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 123
	var slices: Array = []
	var cur: Dictionary = _new_slice(1984)
	var tot: Dictionary = _new_slice(1984)
	var ev: Dictionary = {"upg": 0, "lease": 0, "restock": 0}
	var so_m: int = 0
	var ovf_m: int = 0
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_basic_step(st, data, rng, m)
		_supply_step(st, data, ev)
		TurnEngine.advance_month(st, data)
		var bd: Dictionary = st.last_turn_breakdown
		if st.last_store_overflow_pct > 15:
			ovf_m += 1
		var stock_m: int = 0
		var sold_m: int = 0
		for op in st.own_products:
			stock_m += int(op.get("stock", 0))
			sold_m += int(op.get("last_month_sold", 0))
		for ag in st.agencies:
			stock_m += int(ag.get("stock", 0))
			sold_m += int(ag.get("last_month_sold", 0))
		if stock_m == 0 and sold_m > 0:
			so_m += 1
		var y: int = st.year
		if (y - 1984) % 5 == 0 and y != int(cur["year"]) and y > int(cur["year"]):
			slices.append(cur)
			cur = _new_slice(y)
		_acc(cur, bd)
		_acc(tot, bd)
		if m % 60 == 59:
			print("[D10S_SNAP] %d | load/cap %4d/%-4d | ovf %3d%% | sites=%d lv=%s | cash=%s" % [st.year, st.last_store_load, st.last_store_cap, st.last_store_overflow_pct, st.owned_sites.size(), str(_levels(st)), _w(st.cash)])
	slices.append(cur)
	var rev_t: float = float(tot["rev"])
	var gm_t: float = float(tot["gp"]) / rev_t * 100.0 if rev_t > 0.0 else 0.0
	var rent_pct: float = float(tot["rent"]) / rev_t * 100.0 if rev_t > 0.0 else 0.0
	print("[D10S_FLOW] 43y: rev=%s gp=%s(%.1f%%) rent=%.1f%% net_op=%s" % [_w(int(tot["rev"])), _w(int(tot["gp"])), gm_t, rent_pct, _w(int(tot["net_op"]))])
	print("[D10S_EV] upg=%d lease=%d restock=%d | ovf_months(>15%%)=%d (A=280) stockout_months=%d (A=187)" % [int(ev["upg"]), int(ev["lease"]), int(ev["restock"]), ovf_m, so_m])
	var ab: Dictionary = st.asset_breakdown(data)
	var net: int = int(ab.get("net_worth", 0))
	var ratio: float = float(net) / A_NET
	var g1: String = "PASS" if ratio >= 1.5 else ("WEAK" if ratio >= 1.2 else "FAIL")
	var g2: bool = gm_t >= 48.0 and gm_t <= 77.0
	var g3: bool = rent_pct <= 8.0
	var g4: bool = not st.bankrupt
	var g5: bool = st.owned_sites.size() >= 2 and int(ev["upg"]) >= 1
	print("[D10S_ASSET] cash=%s estate=%s stock=%s debt=%s | net=%s | sites=%d lv=%s staff=%d end=%d.%02d" % [_w(int(ab.get("cash", 0))), _w(int(ab.get("estate_value", 0))), _w(int(ab.get("stock_value", 0))), _w(int(ab.get("debt", 0))), _w(net), st.owned_sites.size(), str(_levels(st)), st.staff.size(), st.year, st.month])
	print("[D10S_GATE] G1 %s (B/A=%.2fx need>=1.50) | G2 %s (gm=%.1f%%) | G3 %s (rent=%.1f%%<=8) | G4 %s | G5 %s (sites=%d upg=%d)" % [g1, ratio, "PASS" if g2 else "FAIL", gm_t, "PASS" if g3 else "FAIL", rent_pct, "PASS" if g4 else "FAIL", "PASS" if g5 else "FAIL", st.owned_sites.size(), int(ev["upg"])])
	print("[D10S_DONE]")
	quit(0)


func _levels(st: GameState) -> Array:
	var out: Array = []
	for s in st.owned_sites:
		out.append("%s:%s:L%d" % [String(s.get("role", "?")).left(2), String(s.get("name", "")).left(4), int(s.get("level", 0))])
	return out
