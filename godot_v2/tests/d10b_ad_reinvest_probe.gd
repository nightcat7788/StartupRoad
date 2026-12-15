extends SceneTree

# D-10b 广告复投对照探针（只读，零 core 改动）
# 契约见 docs/reviews/GAME-AUDIT-2026-12-15.md §13.4
#   A 组 = basic bot（§13.1 审计读数，seed 77031：净资产 6.47 亿，毛利率 61.4%，不复跑）
#   B 组 = 同一 bot 骨架 + 公司级广告策略（唯一差异），实跑
#   _basic_step 由 d10_core_business_probe.gd:22-66 sed 逐字提取，勿手改。
#   输出 [D10B_SLICE] [D10B_FLOW] [D10B_ASSET] [D10B_GATE]，[D10B_DONE]

const SEED: int = 77031
const A_NET: float = 647000000.0
const A_GM: float = 0.614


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


# B 组唯一差异：公司级广告策略（契约 §13.4 写死）。
#   tier 1 街景灯箱（12000/月，全线 +6%）：有在售品 且 cash > cost*12 且 上月毛利 > 0
#   tier 2 电子城巨幕（28000/月，全线 +12%）：cash > cost*24 且 上月毛利 > 0
#   现金跌破缓冲即降档；tier 3 不投。
func _ad_step(st: GameState, m: int) -> Dictionary:
	var ev: Dictionary = {"up": 0, "down": 0}
	var has_product: bool = st.own_products.size() > 0 or st.agencies.size() > 0
	if not has_product:
		if st.company_ad_tier != 0:
			st.company_ad_tier = 0
			ev["down"] += 1
		return ev
	var c1: int = MarketSim.company_ad_cost(st, 1)
	var c2: int = MarketSim.company_ad_cost(st, 2)
	var last_gp: int = int(st.last_turn_breakdown.get("gross_profit", 0))
	var target: int = 0
	if st.cash > c2 * 24 and last_gp > 0:
		target = 2
	elif st.cash > c1 * 12 and last_gp > 0:
		target = 1
	if target != st.company_ad_tier:
		if target > st.company_ad_tier:
			ev["up"] += 1
		else:
			ev["down"] += 1
		st.company_ad_tier = target
	return ev


func _new_slice(y: int) -> Dictionary:
	return {"year": y, "rev": 0, "gp": 0, "ad": 0, "net_op": 0, "payroll": 0, "fixed": 0}


func _acc(s: Dictionary, bd: Dictionary) -> void:
	s["rev"] = int(s["rev"]) + int(bd.get("sales_revenue", 0))
	s["gp"] = int(s["gp"]) + int(bd.get("gross_profit", 0))
	s["ad"] = int(s["ad"]) + int(bd.get("ad_spend", 0))
	s["payroll"] = int(s["payroll"]) + int(bd.get("payroll", 0))
	s["fixed"] = int(s["fixed"]) + int(bd.get("fixed_cost", 0))
	s["net_op"] = int(s["net_op"]) + int(bd.get("gross_profit", 0)) + int(bd.get("other_operating_rev", 0)) - int(bd.get("operating_expense", 0))


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	print("========== D-10b ad reinvest (seed %d, 43y, basic bot + company ad) ==========" % SEED)
	var st: GameState = TurnEngine.create_new_game(data, "heir", "D10B", SEED)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 123
	var slices: Array = []
	var cur: Dictionary = _new_slice(1984)
	var tot: Dictionary = _new_slice(1984)
	var ev: Dictionary = {"up": 0, "down": 0}
	var tier_months: Array = [0, 0, 0, 0]
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_basic_step(st, data, rng, m)
		var e: Dictionary = _ad_step(st, m)
		ev["up"] = int(ev["up"]) + int(e["up"])
		ev["down"] = int(ev["down"]) + int(e["down"])
		tier_months[clampi(st.company_ad_tier, 0, 3)] += 1
		TurnEngine.advance_month(st, data)
		var bd: Dictionary = st.last_turn_breakdown
		var y: int = st.year
		if (y - 1984) % 5 == 0 and y != int(cur["year"]) and y > int(cur["year"]):
			slices.append(cur)
			cur = _new_slice(y)
		_acc(cur, bd)
		_acc(tot, bd)
	slices.append(cur)
	print("[D10B_SLICE] %-9s | %-10s | %-10s | %-6s | %-8s | %-9s | %-8s | %-10s" % ["年代", "营收", "毛利", "毛利率", "广告", "工资", "固定", "净经营"])
	for s in slices:
		var rev: float = float(s["rev"])
		var gm: float = float(s["gp"]) / rev * 100.0 if rev > 0.0 else 0.0
		print("[D10B_SLICE] %d-%d | %-10s | %-10s | %5.1f%% | %-8s | %-9s | %-8s | %-10s" % [int(s["year"]), int(s["year"]) + 4, _w(int(s["rev"])), _w(int(s["gp"])), gm, _w(int(s["ad"])), _w(int(s["payroll"])), _w(int(s["fixed"])), _w(int(s["net_op"]))])
	var rev_t: float = float(tot["rev"])
	var gm_t: float = float(tot["gp"]) / rev_t * 100.0 if rev_t > 0.0 else 0.0
	var ad_pct: float = float(tot["ad"]) / rev_t * 100.0 if rev_t > 0.0 else 0.0
	print("[D10B_FLOW] 43y total: rev=%s gp=%s(%.1f%%) ad=%s(%.1f%%) payroll=%.1f%% fixed=%.1f%% net_op=%s" % [_w(int(tot["rev"])), _w(int(tot["gp"])), gm_t, _w(int(tot["ad"])), ad_pct, float(tot["payroll"]) / rev_t * 100.0 if rev_t > 0.0 else 0.0, float(tot["fixed"]) / rev_t * 100.0 if rev_t > 0.0 else 0.0, _w(int(tot["net_op"]))])
	print("[D10B_AD] tier months t0=%d t1=%d t2=%d t3=%d | up=%d down=%d" % [int(tier_months[0]), int(tier_months[1]), int(tier_months[2]), int(tier_months[3]), int(ev["up"]), int(ev["down"])])
	var ab: Dictionary = st.asset_breakdown(data)
	var net: int = int(ab.get("net_worth", 0))
	print("[D10B_ASSET] cash=%s estate=%s inventory=%s stock=%s debt=%s | net_worth=%s | own=%d agencies=%d staff=%d sites=%d ipo=%s bankrupt=%s end=%d.%02d" % [_w(int(ab.get("cash", 0))), _w(int(ab.get("estate_value", 0))), _w(int(ab.get("inventory_cost", 0))), _w(int(ab.get("stock_value", 0))), _w(int(ab.get("debt", 0))), _w(net), st.own_products.size(), st.agencies.size(), st.staff.size(), st.owned_sites.size(), str(st.ipo_completed), str(st.bankrupt), st.year, st.month])
	var ratio: float = float(net) / A_NET
	var g1: String = "PASS" if ratio >= 1.5 else ("WEAK" if ratio >= 1.2 else "FAIL")
	var g2: bool = gm_t >= 48.0 and gm_t <= 77.0
	var g3: bool = ad_pct >= 2.0 and ad_pct <= 15.0
	var g4: bool = not st.bankrupt
	print("[D10B_GATE] G1 %s (B/A=%.2fx, need>=1.50) | G2 %s (gm=%.1f%% in 48-77) | G3 %s (ad/rev=%.1f%% in 2-15) | G4 %s (bankrupt=%s)" % [g1, ratio, "PASS" if g2 else "FAIL", gm_t, "PASS" if g3 else "FAIL", ad_pct, "PASS" if g4 else "FAIL", str(st.bankrupt)])
	print("[D10B_DONE]")
	quit(0)
