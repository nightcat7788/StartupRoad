extends SceneTree

# D-10 主业端收益取证探针（只读，seed 77031，43 年，basic bot 与审计探针逐字一致）
# 目的：拆出 basic 终局的损益结构（按年代切片）与资产构成，定位主业回报偏低的具体环节。
#   [D10_SLICE] 每 5 年一段：营收 / 毛利 / 毛利率 / 工资 / 广告 / 租金 / 利息 / 持有 / 固定 / 自研投入 / 净经营
#   [D10_ASSET] 终局资产构成：现金 / 地产 / 存货 / 股票 / 负债 / 净资产
#   [D10_FLOW]  43 年累计：各桶占营收比
#   [D10_DONE]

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

func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	print("========== D-10 core-business structure (seed %d, 43y, basic bot) ==========" % SEED)
	var st: GameState = TurnEngine.create_new_game(data, "heir", "D10", SEED)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 123
	var slices: Array = []
	var cur: Dictionary = _new_slice(1984)
	var tot: Dictionary = _new_slice(1984)
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_basic_step(st, data, rng, m)
		TurnEngine.advance_month(st, data)
		var bd: Dictionary = st.last_turn_breakdown
		var y: int = st.year
		if (y - 1984) % 5 == 0 and y != int(cur["year"]) and y > int(cur["year"]):
			slices.append(cur)
			cur = _new_slice(y)
		_acc(cur, bd)
		_acc(tot, bd)
	slices.append(cur)
	print("[D10_SLICE] %-9s | %-10s | %-10s | %-6s | %-9s | %-8s | %-8s | %-8s | %-8s | %-9s | %-10s" % ["年代", "营收", "毛利", "毛利率", "工资", "广告", "租金", "利息", "持有", "固定", "净经营"])
	for s in slices:
		var rev: float = float(s["rev"])
		var gm: float = float(s["gp"]) / rev * 100.0 if rev > 0.0 else 0.0
		print("[D10_SLICE] %d-%d | %-10s | %-10s | %5.1f%% | %-9s | %-8s | %-8s | %-8s | %-8s | %-9s | %-10s" % [int(s["year"]), int(s["year"]) + 4, _w(int(s["rev"])), _w(int(s["gp"])), gm, _w(int(s["payroll"])), _w(int(s["ad"])), _w(int(s["rent"])), _w(int(s["interest"])), _w(int(s["hold"])), _w(int(s["fixed"])), _w(int(s["net_op"]))])
	var rev_t: float = float(tot["rev"])
	print("[D10_FLOW] 43y total: rev=%s gp=%s(%.1f%%) payroll=%.1f%% ad=%.1f%% rent=%.1f%% interest=%.1f%% hold=%.1f%% fixed=%.1f%% rd=%.1f%% net_op=%s" % [_w(int(tot["rev"])), _w(int(tot["gp"])), float(tot["gp"]) / rev_t * 100.0 if rev_t > 0 else 0.0, float(tot["payroll"]) / rev_t * 100.0 if rev_t > 0 else 0.0, float(tot["ad"]) / rev_t * 100.0 if rev_t > 0 else 0.0, float(tot["rent"]) / rev_t * 100.0 if rev_t > 0 else 0.0, float(tot["interest"]) / rev_t * 100.0 if rev_t > 0 else 0.0, float(tot["hold"]) / rev_t * 100.0 if rev_t > 0 else 0.0, float(tot["fixed"]) / rev_t * 100.0 if rev_t > 0 else 0.0, float(tot["rd"]) / rev_t * 100.0 if rev_t > 0 else 0.0, _w(int(tot["net_op"]))])
	var ab: Dictionary = st.asset_breakdown(data)
	print("[D10_ASSET] cash=%s estate=%s inventory=%s stock=%s debt=%s | net_worth=%s | own_products=%d agencies=%d staff=%d sites=%d ipo=%s bankrupt=%s end=%d.%02d" % [_w(int(ab.get("cash", 0))), _w(int(ab.get("estate_value", 0))), _w(int(ab.get("inventory_cost", 0))), _w(int(ab.get("stock_value", 0))), _w(int(ab.get("debt", 0))), _w(int(ab.get("net_worth", 0))), st.own_products.size(), st.agencies.size(), st.staff.size(), st.owned_sites.size(), str(st.ipo_completed), str(st.bankrupt), st.year, st.month])
	print("[D10_ASSET] net_worth - cumulative net_op = %s  (gap = 资产重估/非经营项)" % _w(int(ab.get("net_worth", 0)) - int(tot["net_op"])))
	print("[D10_DONE]")
	quit(0)


func _new_slice(y: int) -> Dictionary:
	return {"year": y, "rev": 0, "gp": 0, "payroll": 0, "ad": 0, "rent": 0, "interest": 0, "hold": 0, "fixed": 0, "rd": 0, "net_op": 0, "prop_rev": 0, "patent_rev": 0}


func _acc(s: Dictionary, bd: Dictionary) -> void:
	s["rev"] = int(s["rev"]) + int(bd.get("sales_revenue", 0))
	s["gp"] = int(s["gp"]) + int(bd.get("gross_profit", 0))
	s["payroll"] = int(s["payroll"]) + int(bd.get("payroll", 0))
	s["ad"] = int(s["ad"]) + int(bd.get("ad_spend", 0))
	s["rent"] = int(s["rent"]) + int(bd.get("rent", 0))
	s["interest"] = int(s["interest"]) + int(bd.get("interest", 0))
	s["hold"] = int(s["hold"]) + int(bd.get("holding_cost", 0))
	s["fixed"] = int(s["fixed"]) + int(bd.get("fixed_cost", 0))
	s["prop_rev"] = int(s["prop_rev"]) + int(bd.get("property_rev", 0))
	s["patent_rev"] = int(s["patent_rev"]) + int(bd.get("patent_rev", 0))
	# 净经营 = 毛利 + 其他经营收入 - 经营费用（含工资/广告/租金/利息/持有/固定）
	s["net_op"] = int(s["net_op"]) + int(bd.get("gross_profit", 0)) + int(bd.get("other_operating_rev", 0)) - int(bd.get("operating_expense", 0))


