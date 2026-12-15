extends SceneTree

# 落地后复测探针（只读，seed 固定，不进 CI 断言基线，游戏代码零侵入）
# 目的：A-H 文档方案（B1/D8/G1/G2/H1）已由并行提交落地后，用 2026-12-09 同一 bot 骨架与 seed 77031
#       重跑同一组读数，验证「字面落地」是否等于「实质解决」。
#   [P_ECON]  basic / 节制囤楼 / 满额囤楼 / 全现金囤楼 / comeback 节制  → 终局、地产占比、累计持有成本
#   [P_ITER]  自研迭代掉分率（对照 12-09：10 次迭代 3 次掉分，平均 +2.50）
#   [P_LEAD]  2026 玩家 vs 友商 lead（对照 12-09：0.79x）

var _wy: int = 0

func _w(v: int) -> String:
	var a: float = absf(float(v))
	var sign_s: String = "-" if v < 0 else ""
	if a >= 100000000.0:
		return "%s%.2f亿" % [sign_s, a / 100000000.0]
	if a >= 10000.0:
		return "%s%.1f万" % [sign_s, a / 10000.0]
	return "%s%d" % [sign_s, int(a)]


func _credit_d1(st: GameState, data: DataLoader, disc: float) -> int:
	var ab: Dictionary = st.asset_breakdown(data)
	var nw: int = int(ab.get("net_worth", 0))
	var est: int = int(ab.get("estate_value", 0))
	var op_nw: int = nw - int(round(float(est) * (1.0 - disc)))
	var econ_m: float = EstateSim.era_economy_mult(st.year)
	var ops_m: float = EstateSim.era_ops_mult(st.year)
	var base_cap: int = int(round(15000000.0 * econ_m))
	var max_cap: int = int(round(20000000.0 * econ_m))
	var base_limit: float = float(clampi(int(round(float(maxi(50000, op_nw)) * 0.45)) + int(round(float(st.reputation) * 2500.0 * ops_m)), 100000, base_cap))
	var credit_mult: float = 1.0 + float(TalentSim.mgmt_bonus_summary(st).get("credit_bonus", 0.0)) + float(EstateSim.district_bonus_summary(st, data).get("office_credit_bonus", 0.0))
	var limit: int = clampi(int(round(base_limit * credit_mult)), 100000, max_cap)
	return maxi(0, limit - st.debt)


# 探针侧「按年代利率放贷」：调用游戏侧 take_bank_loan 后，重算混合利率。
# 与 GameState.add_debt 同口径：旧债 × 旧息 + 新债 × 新息，按本金加权。
func _r_of(arm: Dictionary, year: int) -> float:
	return 0.0065


func _loan_at_curve(st: GameState, data: DataLoader, amount: int, arm: Dictionary) -> bool:
	var old_d: int = st.debt
	var old_r: float = st.debt_monthly_rate
	var res: Dictionary = StockSim.take_bank_loan(st, data, amount)
	if not bool(res.get("ok", false)):
		return false
	var new_r: float = _r_of(arm, st.year)
	if old_d > 0 and old_r > 0.0001:
		st.debt_monthly_rate = (float(old_d) * old_r + float(amount) * new_r) / float(st.debt)
	else:
		st.debt_monthly_rate = new_r
	return true


func _pick_cheapest_open(st: GameState, data: DataLoader) -> Dictionary:
	var best: Dictionary = {}
	var best_price: int = 0
	for lm in data.landmarks:
		var lid: int = int(lm.get("id", -1))
		if not EstateSim.is_landmark_open(lm, st.year):
			continue
		if EstateSim.is_vacant_plot(lm):
			continue
		var site: Dictionary = EstateSim.get_site_by_landmark(st, lid)
		if not site.is_empty() and String(site.get("mode", "")) == "owned":
			continue
		var bp: int = EstateSim.effective_buy_price(lm, st.year, st.month)
		if best.is_empty() or bp < best_price:
			best = {"id": lid, "price": bp}
			best_price = bp
	return best


# 「节制囤楼」：可贷额度够一栋楼价才动手（D1 敏感性里活到 2026 的那种节奏）
func _leverage_step(st: GameState, data: DataLoader, avail: int, acc: Dictionary, arm: Dictionary) -> void:
	if st.year >= 2010 or avail < 1200000:
		return
	var pick: Dictionary = _pick_cheapest_open(st, data)
	if pick.is_empty():
		return
	var price: int = int(pick["price"])
	var need: int = price - st.cash
	if need <= 0:
		if _try_buy(st, data, int(pick["id"])):
			acc["buys"] = int(acc["buys"]) + 1
		return
	var want: int = mini(need, avail)
	if want < need:
		return
	if not _loan_at_curve(st, data, want, arm):
		return
	acc["loans"] = int(acc["loans"]) + 1
	if st.cash >= price:
		if _try_buy(st, data, int(pick["id"])):
			acc["buys"] = int(acc["buys"]) + 1


# 「全现金囤楼」：不贷款，现金 ≥ 楼价 × 2 才买（留一倍经营缓冲）。测「无杠杆囤楼」是否支配。
func _cashonly_step(st: GameState, data: DataLoader, acc: Dictionary, max_buys: int = -1) -> void:
	if st.year >= 2010:
		return
	if max_buys >= 0 and int(acc.get("buys", 0)) >= max_buys:
		return
	var pick: Dictionary = _pick_cheapest_open(st, data)
	if pick.is_empty():
		return
	if st.cash < int(pick["price"]) * 2:
		return
	if _try_buy(st, data, int(pick["id"]), max_buys >= 0):
		acc["buys"] = int(acc["buys"]) + 1


func _try_buy(st: GameState, data: DataLoader, lid: int, limited_route: bool = false) -> bool:
	# 节制路线的现金流纪律：新增物业持有成本不得吞噬超过 5% 的既有租金。
	# basic2 / four 属明确限量路线，不受此扩张刹车影响。
	# 12-15 复测：去掉「首栋楼前 rental<=0 即拒买」的刹车（它会让囤楼 bot 永远 0 买），
	# 直接让 D8 持有成本在月结里发挥作用；本探针只验证「落地后囤楼还支不支配」。
	var r: Dictionary = EstateSim.buy_landmark(st, data, lid, "store")
	return bool(r.get("ok", false))


# basic bot（与 d1_credit_sens_probe 逐行一致，保证基线可复现）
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
	print("========== 落地后复测（seed 77031, 43y, read-only）==========")
	var arms: Array = [
		{"tag": "basic", "bot": "basic", "k": 1.0, "prot": "heir"},
		{"tag": "moderate_k0.7", "bot": "leveraged", "k": 0.7, "prot": "heir"},
		{"tag": "moderate_k1.0", "bot": "leveraged", "k": 1.0, "prot": "heir"},
		{"tag": "cashonly", "bot": "cashonly", "k": 1.0, "prot": "heir"},
		{"tag": "comeback_k0.7", "bot": "leveraged", "k": 0.7, "prot": "comeback"},
	]
	var basic_nw: int = -1
	var launches_by_arm: Dictionary = {}
	for arm in arms:
		var out: Dictionary = _run_one(data, arm)
		if String(arm["tag"]) == "basic":
			basic_nw = int(out["nw"])
			launches_by_arm["basic"] = out["launches"]
			print("[P_LEAD] basic lead_2026=%.2fx rank=%d/%d" % [float(out["lead"]), int(out["rank"]), int(out["rank_total"])])
		var rel: String = "-"
		if basic_nw > 0 and int(out["nw"]) > 0:
			rel = "%.2fx" % (float(out["nw"]) / float(basic_nw))
		print("[P_ECON] %-16s | %-8s | %-14s | nw=%-10s | est=%-9s | %5.1f%% | hold=%-9s | rent=%-9s | int=%-8s | buys=%2d loans=%2d | %s" % [
			String(arm["tag"]), String(arm["prot"]), String(out["end"]), _w(int(out["nw"])), _w(int(out["est"])),
			float(out["ratio"]), _w(int(out["hold"])), _w(int(out["tot_rent"])), _w(int(out["tot_int"])),
			int(out["buys"]), int(out["loans"]), rel,
		])
	_iter_stats(launches_by_arm.get("basic", []))
	print("[P_AUDIT_DONE]")
	quit(0)


func st_dummy() -> GameState:
	return null


func _print_lead(_st: GameState, _data: DataLoader, out: Dictionary) -> void:
	print("[P_LEAD] basic lead_2026=%.2fx rank=%s/%s" % [float(out["lead"]), str(out["rank"]), str(out["rank_total"])])


func _iter_stats(launches: Array) -> void:
	var by_cat: Dictionary = {}
	var n: int = launches.size()
	var iters: int = 0
	var drops: int = 0
	var sum_gain: float = 0.0
	var max_q: int = 0
	var ge90: int = 0
	var seq: Array = []
	for l in launches:
		var c: int = int(l["cat"])
		var q: int = int(l["q"])
		var v: int = int(l["ver"])
		seq.append("c%dv%d:%d" % [c, v, q])
		max_q = maxi(max_q, q)
		if q >= 90:
			ge90 += 1
		if by_cat.has(c) and v >= 2:
			iters += 1
			var g: float = float(q) - float(by_cat[c])
			sum_gain += g
			if g < 0.0:
				drops += 1
		by_cat[c] = maxi(int(by_cat.get(c, 0)), q)
	print("[P_ITER] launches=%d iters=%d drops=%d(%.0f%%) meanGain=%+.2f maxQ=%d ge90=%d(%.0f%%)" % [
		n, iters, drops, float(drops) / float(maxi(1, iters)) * 100.0, sum_gain / float(maxi(1, iters)), max_q, ge90, float(ge90) / float(maxi(1, n)) * 100.0])
	print("[P_ITER_SEQ] %s" % " ".join(seq))


func _run_one(data: DataLoader, arm: Dictionary) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, String(arm["prot"]), "P_audit", 77031)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77031 + 123
	var bot: String = String(arm["bot"])
	var disc: float = float(arm["k"])
	var acc: Dictionary = {"peak": 0, "int": 0, "rent": 0, "hold": 0, "buys": 0, "loans": 0}
	var launches: Array = []
	var seen: Dictionary = {}
	var yr_hold: Dictionary = {}
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		if bot == "leveraged":
			_leverage_step(st, data, _credit_d1(st, data, disc), acc, arm)
		elif bot == "cashonly":
			_cashonly_step(st, data, acc, int(arm.get("max_buys", -1)))
		_basic_step(st, data, rng, m)
		TurnEngine.advance_month(st, data)
		acc["peak"] = maxi(int(acc["peak"]), st.debt)
		acc["int"] = int(acc["int"]) + int(st.last_turn_breakdown.get("interest", 0))
		acc["rent"] = int(acc["rent"]) + int(st.last_turn_breakdown.get("property_rev", 0))
		var hc: int = int(st.last_turn_breakdown.get("holding_cost", 0))
		acc["hold"] = int(acc["hold"]) + hc
		yr_hold[st.year] = int(yr_hold.get(st.year, 0)) + hc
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
			})
	var end: String = "破产 %d.%02d" % [st.year, st.month] if st.bankrupt else "存活 2026.12"
	var ab: Dictionary = st.asset_breakdown(data)
	var nw: int = int(ab.get("net_worth", 0))
	var est: int = int(ab.get("estate_value", 0))
	var rk: Dictionary = RivalAiSim.company_rankings(st, data)
	var lst: Array = rk.get("list", [])
	var top_v: float = float(lst[0].get("value", 1)) if not lst.is_empty() else 1.0
	var lead: float = float(nw) / maxf(1.0, top_v)
	var hold_parts: Array = []
	for y in yr_hold.keys():
		if int(y) % 5 == 1 or int(y) == 2026:
			if int(yr_hold[y]) > 0:
				hold_parts.append("%d:%s" % [int(y), _w(int(yr_hold[y]))])
	var out: Dictionary = {
		"end": end, "nw": nw, "est": est,
		"ratio": float(est) / float(maxi(1, nw)) * 100.0,
		"peak_debt": int(acc["peak"]), "tot_int": int(acc["int"]), "tot_rent": int(acc["rent"]),
		"hold": int(acc["hold"]), "buys": int(acc["buys"]), "loans": int(acc["loans"]),
		"launches": launches, "lead": lead, "rank": int(rk.get("player_rank", 0)), "rank_total": int(rk.get("total", 0)),
	}
	if bot != "basic":
		print("[P_HOLDDIAG] %s yearly holding: %s" % [String(arm["tag"]), " ".join(hold_parts)])
	return out
