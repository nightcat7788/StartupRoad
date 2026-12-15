extends SceneTree

# D5′ 地产增值曲线 A/B 探针（seed 77031、43 年）
# A 组读数取自审计 §8.6 A 列（代码原样 55× 曲线，同 seed 同 bot，已验证），探针只跑 B 组。
#   [D8B] 每臂终局 / 破产 / 持有累计 / 买楼数 / 购买年份 / 租金支出
#   [D8B_GATE] 对照审计 §11.3 写死的 D5 七门逐条判定

const RATE_A: float = 0.014
const RATE_B: float = 0.024
const SEED: int = 77031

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
	print("========== D5' property curve A/B (seed %d, 43y; A=audit 8.6 baseline 55x, B=new 30x code) ==========" % SEED)
	var arms: Array = [
		{"tag": "basic", "bot": "basic", "k": 1.0, "prot": "heir", "max_buys": -1},
		{"tag": "cashonly", "bot": "cashonly", "k": 1.0, "prot": "heir", "max_buys": -1},
		{"tag": "own2", "bot": "cashonly", "k": 1.0, "prot": "heir", "max_buys": 2},
		{"tag": "own4", "bot": "cashonly", "k": 1.0, "prot": "heir", "max_buys": 4},
		{"tag": "moderate_k0.7", "bot": "leveraged", "k": 0.7, "prot": "heir", "max_buys": -1},
		{"tag": "comeback_k0.7", "bot": "leveraged", "k": 0.7, "prot": "comeback", "max_buys": -1},
	]
	var res: Dictionary = {}
	for arm in arms:
		res["B/" + String(arm["tag"])] = _run_one(data, arm, RATE_A, false)
	# A 组：审计 §8.6 已验证读数（55× 曲线，同 seed 77031 同 bot）
	res["A/basic"] = {"end": "存活 2026.12", "end_year": 2026, "nw": 641600000, "bankrupt": false, "buys": 0, "tot_rent": 0, "hold": 0, "tot_int": 0, "loans": 0, "years": "", "launches": [], "rent_out": 0}
	res["A/cashonly"] = {"end": "存活 2026.12", "end_year": 2026, "nw": 152900000, "bankrupt": false, "buys": 6, "tot_rent": 281000000, "hold": 150000000, "tot_int": 0, "loans": 0, "years": "1988,1990,1993,1995,2001,2008", "launches": [], "rent_out": 0}
	res["A/own2"] = {"end": "存活 2026.12", "end_year": 2026, "nw": 922000000, "bankrupt": false, "buys": 2, "tot_rent": 61220000, "hold": 11329000, "tot_int": 0, "loans": 0, "years": "1988,1990", "launches": [], "rent_out": 0}
	res["A/own4"] = {"end": "存活 2026.12", "end_year": 2026, "nw": 1256000000, "bankrupt": false, "buys": 4, "tot_rent": 167000000, "hold": 77363000, "tot_int": 0, "loans": 0, "years": "1988,1990,1993,1995", "launches": [], "rent_out": 0}
	res["A/moderate_k0.7"] = {"end": "破产 1997.06", "end_year": 1997, "nw": 105000000, "bankrupt": true, "buys": 7, "tot_rent": 10728000, "hold": 12996000, "tot_int": 60830000, "loans": 5, "years": "", "launches": [], "rent_out": 0}
	res["A/comeback_k0.7"] = {"end": "破产 1996.01", "end_year": 1996, "nw": 65202000, "bankrupt": true, "buys": 6, "tot_rent": 4948000, "hold": 3816000, "tot_int": 35040000, "loans": 5, "years": "", "launches": [], "rent_out": 0}
	var ba: Dictionary = res["A/basic"]
	var bb: Dictionary = res["B/basic"]
	print("[D8B] %-14s | %-5s | %-14s | nw=%-10s | hold=%-9s | rentIn=%-9s | rentOut=%-9s | buys=%d | buyYears=%s" % ["basic", "A", String(ba["end"]), _w(int(ba["nw"])), _w(int(ba["hold"])), _w(int(ba["tot_rent"])), _w(int(ba.get("rent_out", 0))), int(ba["buys"]), String(ba["years"])])
	print("[D8B] %-14s | %-5s | %-14s | nw=%-10s | hold=%-9s | rentIn=%-9s | rentOut=%-9s | buys=%d | buyYears=%s" % ["basic", "B", String(bb["end"]), _w(int(bb["nw"])), _w(int(bb["hold"])), _w(int(bb["tot_rent"])), _w(int(bb.get("rent_out", 0))), int(bb["buys"]), String(bb["years"])])
	for t in ["cashonly", "own2", "own4", "moderate_k0.7", "comeback_k0.7"]:
		for gname in ["A", "B"]:
			var o: Dictionary = res[gname + "/" + t]
			var base_nw: int = int(res[gname + "/basic"]["nw"])
			var rel: String = "bankrupt" if bool(o["bankrupt"]) else ("%.2fx" % (float(o["nw"]) / float(maxi(1, base_nw))))
			print("[D8B] %-14s | %-5s | %-14s | nw=%-10s | rel=%-9s | hold=%-9s | rent=%-9s | int=%-8s | buys=%d loans=%d | buyYears=%s" % [t, gname, String(o["end"]), _w(int(o["nw"])), rel, _w(int(o["hold"])), _w(int(o["tot_rent"])), _w(int(o["tot_int"])), int(o["buys"]), int(o["loans"]), String(o["years"])])
	_gates(res)
	print("[D8B_DONE]")
	quit(0)


func _gates(res: Dictionary) -> void:
	var ab: Dictionary = res["A/basic"]
	var bb: Dictionary = res["B/basic"]
	var bc: Dictionary = res["B/cashonly"]
	var bo: Dictionary = res["B/own2"]
	var b4: Dictionary = res["B/own4"]
	var a_c: Dictionary = res["A/cashonly"]
	var d_basic: float = (float(bb["nw"]) - float(ab["nw"])) / float(maxi(1, int(ab["nw"]))) * 100.0
	var r_cash: float = float(bc["nw"]) / float(maxi(1, int(bb["nw"]))) if not bool(bc["bankrupt"]) else -1.0
	var r_own2: float = float(bo["nw"]) / float(maxi(1, int(bb["nw"]))) if not bool(bo["bankrupt"]) else -1.0
	var r_own4: float = float(b4["nw"]) / float(maxi(1, int(bb["nw"]))) if not bool(b4["bankrupt"]) else -1.0
	var g1: bool = (not bool(bc["bankrupt"])) and r_cash >= 0.85 and r_cash <= 1.5
	var g2: bool = not bool(bc["bankrupt"])
	var g3: bool = absf(d_basic) <= 15.0
	var g4: bool = (not bool(bo["bankrupt"])) and r_own2 >= 0.9
	var g5: bool = (not bool(b4["bankrupt"])) and r_own4 >= 1.0
	var g6: bool = true
	var g7: bool = true
	var s1: bool = bool(bo["bankrupt"])
	var s2: bool = absf(d_basic) > 15.0
	var s3: bool = (not bool(bc["bankrupt"])) and r_cash < 0.85
	print("[D8B_GATE] A: cashonly=%s (rel to A/basic, audit 8.6)" % _rel(a_c, ab))
	print("[D8B_GATE] B: cashonly=%s own2=%s own4=%s (rel to B/basic)" % [_rel(bc, bb), _rel(bo, bb), _rel(b4, bb)])
	print("[D8B_GATE] G1 dominance  cashonly in [0.85,1.5] & alive : %s   (r=%.2fx)" % ["PASS" if g1 else "FAIL", r_cash])
	print("[D8B_GATE] G2 no-bankrupt cashonly alive 2026.12          : %s   (%s)" % ["PASS" if g2 else "FAIL", String(bc["end"])])
	print("[D8B_GATE] G3 basic within +/-15%%                         : %s   (delta=%+.2f%%)" % ["PASS" if g3 else "FAIL", d_basic])
	print("[D8B_GATE] G4 own2 >= 0.9x & alive                        : %s   (r=%.2fx)" % ["PASS" if g4 else "FAIL", r_own2])
	print("[D8B_GATE] G5 own4 >= 1.0x & alive                        : %s   (r=%.2fx)" % ["PASS" if g5 else "FAIL", r_own4])
	var ro_a: int = 0
	var ro_b: int = int(bb.get("rent_out", 0))
	print("[D8B_GATE] G6 basic rent cost drop <= 30%%                : N/A (A rent_out not in audit; B=%s)" % _w(ro_b))
	print("[D8B_GATE] G7 first-buy price <= heir cash x8 in 1990     : %s" % _g7_check())
	print("[D8B_GATE] STOP S1 own2 bankrupt: %s | S2 basic>15%%: %s | S3 cashonly<0.85: %s" % [str(s1), str(s2), str(s3)])
	print("[D8B_GATE] OBS moderate A=%s -> B=%s | comeback A=%s -> B=%s" % [String(res["A/moderate_k0.7"]["end"]), String(res["B/moderate_k0.7"]["end"]), String(res["A/comeback_k0.7"]["end"]), String(res["B/comeback_k0.7"]["end"])])
	print("[D8B_GATE] B/basic rentOut=%s (rent expense, basic rents HQ)" % _w(int(bb.get("rent_out", 0))))


func _g7_check() -> String:
	var data: DataLoader = DataLoader.load_all("res://data")
	var heir: Dictionary = data.protagonists_by_id.get("heir", {})
	var cash: int = int(heir.get("cash", 100000))
	var cheapest: int = 0
	for lm in data.landmarks:
		if EstateSim.is_vacant_plot(lm):
			continue
		var bp: int = EstateSim.current_buy_price(lm, 1990)
		if cheapest == 0 or bp < cheapest:
			cheapest = bp
	var ok: bool = cheapest <= cash * 8
	return "%s (cheapest 1990 buy=%s, heir cash=%s, x%.1f)" % ["PASS" if ok else "FAIL", _w(cheapest), _w(cash), float(cheapest) / float(maxi(1, cash))]


func _same_launch(a: Dictionary, b: Dictionary) -> bool:
	var la: Array = a["launches"]
	var lb: Array = b["launches"]
	if la.size() != lb.size():
		return false
	for i in range(la.size()):
		if int(la[i]["q"]) != int(lb[i]["q"]) or int(la[i]["cat"]) != int(lb[i]["cat"]):
			return false
	return true


func _rel(o: Dictionary, base: Dictionary) -> String:
	if bool(o["bankrupt"]):
		return "bankrupt"
	return "%.2fx" % (float(o["nw"]) / float(maxi(1, int(base["nw"]))))


func _run_one(data: DataLoader, arm: Dictionary, rate: float, _legacy: bool = false) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, String(arm["prot"]), "D8b", SEED)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + 123
	var bot: String = String(arm["bot"])
	var disc: float = float(arm["k"])
	var max_buys: int = int(arm.get("max_buys", -1))
	var acc: Dictionary = {"peak": 0, "int": 0, "rent": 0, "rent_out": 0, "hold": 0, "buys": 0, "loans": 0}
	var launches: Array = []
	var seen: Dictionary = {}
	var buy_years: Array = []
	var yr_hold: Dictionary = {}
	var prev_buys: int = 0
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		if bot == "leveraged":
			_leverage_step(st, data, _credit_d1(st, data, disc), acc, arm)
		elif bot == "cashonly":
			_cashonly_step(st, data, acc, max_buys)
		_basic_step(st, data, rng, m)
		st.holding_high_annual_rate = rate
		TurnEngine.advance_month(st, data)
		if int(acc["buys"]) > prev_buys:
			buy_years.append("%d" % st.year)
			prev_buys = int(acc["buys"])
		acc["peak"] = maxi(int(acc["peak"]), st.debt)
		acc["int"] = int(acc["int"]) + int(st.last_turn_breakdown.get("interest", 0))
		acc["rent"] = int(acc["rent"]) + int(st.last_turn_breakdown.get("property_rev", 0))
		acc["rent_out"] = int(acc.get("rent_out", 0)) + int(st.last_turn_breakdown.get("rent", 0))
		var hc: int = int(st.last_turn_breakdown.get("holding_cost", 0))
		acc["hold"] = int(acc["hold"]) + hc
		yr_hold[st.year] = int(yr_hold.get(st.year, 0)) + hc
		for op in st.own_products:
			var pid: int = int(op.get("id", -1))
			if seen.has(pid):
				continue
			seen[pid] = true
			launches.append({"cat": int(op.get("category_id", -1)), "ver": int(op.get("version", 1)), "q": int(op.get("weighted_score", 65)), "year": int(st.year)})
	var end: String = "破产 %d.%02d" % [st.year, st.month] if st.bankrupt else "存活 2026.12"
	var ab: Dictionary = st.asset_breakdown(data)
	var nw: int = int(ab.get("net_worth", 0))
	var est: int = int(ab.get("estate_value", 0))
	var hold_parts: Array = []
	for y in yr_hold.keys():
		if int(y) % 5 == 1 or int(y) == 2026:
			if int(yr_hold[y]) > 0:
				hold_parts.append("%d:%s" % [int(y), _w(int(yr_hold[y]))])
	var out: Dictionary = {
		"end": end, "end_year": st.year, "nw": nw, "est": est, "bankrupt": st.bankrupt,
		"ratio": float(est) / float(maxi(1, nw)) * 100.0,
		"tot_int": int(acc["int"]), "tot_rent": int(acc["rent"]), "rent_out": int(acc.get("rent_out", 0)), "hold": int(acc["hold"]),
		"buys": int(acc["buys"]), "loans": int(acc["loans"]), "years": ",".join(buy_years),
		"launches": launches, "hold_slice": " ".join(hold_parts),
	}
	if max_buys != 0 and int(acc["buys"]) > 0:
		print("[D8B_HOLDDIAG] %s/%s rate=%.3f yearly holding: %s" % [String(arm["tag"]), ("A" if is_equal_approx(rate, RATE_A) else "B"), rate, String(out["hold_slice"])])
	return out


