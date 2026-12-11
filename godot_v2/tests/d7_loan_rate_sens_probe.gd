extends SceneTree

# D7 融资成本敏感性探针（设计验证工具，不进 CI 断言基线，零游戏代码侵入）
# 裁定前提（2026-12-09）：D6 = 否决「地产大亨」路线。主玩法是模拟经营。
#
# 根因（代码事实）：
#   fixed_cost = payroll + rent + ad_spend + interest，持有成本恒 0；
#   自有楼宇月租 = 估值 × 0.18%（2.16%/年）；贷款月息 0.65%（8.08%/年）。
#   → 负债率 LTV ≤ 27.7% 时，租金 ≥ 利息，地产组合「自融资」，增值全是净赚。
#   这是 D1 授信折扣越打越赚的真正原因：折扣只是把 LTV 压到自融资区间内。
#
# 单变量：新一笔银行贷款的月息 r(year)。其余全部钉死。
#   探针在 StockSim.take_bank_loan 之后重算混合利率：
#   新一笔按 r(year)，与旧债按本金加权混合（与 GameState.add_debt 同口径，
#   契约见 deep_qa_suite.gd:118「必须混合加权」）。等价于游戏侧
#   把 stock_sim.gd:186 的默认 0.0065 换成年代曲线。
#
# 验收门（实跑前写死，见 NUMERIC-OPTIMIZATION-D §7.4）：
#   pass  : 节制囤楼(k=0.7) 终局净资产 ≤ basic × 1.5，且 basic 读数逐位不变
#   fail  : 节制囤楼 > basic × 1.5
#   stop  : r ≥ 1.45%/月 仍 > basic × 2.0 → carry 不是主瓶颈，进归因门，禁止继续加码

var _w_year: int = 1984
var _acc: Dictionary = {}


func _w(v: int) -> String:
	var a: float = absf(float(v))
	var sign_s: String = "-" if v < 0 else ""
	if a >= 100000000.0:
		return "%s%.2f亿" % [sign_s, a / 100000000.0]
	if a >= 10000.0:
		return "%s%.1f万" % [sign_s, a / 10000.0]
	return "%s%d" % [sign_s, int(a)]


func _lerp(year: int, values: Array) -> float:
	var yrs: Array = EstateSim.MACRO_YEARS
	var n: int = mini(yrs.size(), values.size())
	if year <= int(yrs[0]):
		return float(values[0])
	if year >= int(yrs[n - 1]):
		return float(values[n - 1])
	for i in range(n - 1):
		if year >= int(yrs[i]) and year <= int(yrs[i + 1]):
			var t: float = float(year - int(yrs[i])) / float(maxi(1, int(yrs[i + 1]) - int(yrs[i])))
			return lerpf(float(values[i]), float(values[i + 1]), t)
	return float(values[n - 1])


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	print("========== D7 融资成本敏感性（单变量 r，seed 固定，游戏代码零侵入）==========")
	var seed_base: int = 77031
	# 利率档：flat=全程固定；curve=按年代（1984 高、2010 回到 0.65%）
	var arms: Array = [
		{"tag": "R0 基线", "kind": "flat", "r": 0.0065, "bot": "basic", "k": 1.0, "prot": "heir", "mult": 1.0},
		{"tag": "R0 现状", "kind": "flat", "r": 0.0065, "bot": "leveraged", "k": 1.0, "prot": "heir", "mult": 1.0},
		{"tag": "R0 节制", "kind": "flat", "r": 0.0065, "bot": "leveraged", "k": 0.7, "prot": "heir", "mult": 1.0},
		{"tag": "R0 全现金", "kind": "flat", "r": 0.0065, "bot": "cashonly", "k": 1.0, "prot": "heir", "mult": 1.0},
		{"tag": "R0 东山", "kind": "flat", "r": 0.0045, "bot": "leveraged", "k": 0.7, "prot": "comeback", "mult": 1.0},
		{"tag": "R1 1.05%", "kind": "flat", "r": 0.0105, "bot": "leveraged", "k": 0.7, "prot": "heir", "mult": 1.0},
		{"tag": "R2 1.45%", "kind": "flat", "r": 0.0145, "bot": "leveraged", "k": 0.7, "prot": "heir", "mult": 1.0},
		{"tag": "C-A 曲线", "kind": "curve", "curve": [0.0145, 0.0140, 0.0130, 0.0115, 0.0100, 0.0080, 0.0070, 0.0065, 0.0065], "bot": "leveraged", "k": 0.7, "prot": "heir", "mult": 1.0},
		{"tag": "C-B 缓降", "kind": "curve", "curve": [0.0145, 0.0145, 0.0140, 0.0130, 0.0120, 0.0095, 0.0075, 0.0065, 0.0065], "bot": "leveraged", "k": 0.7, "prot": "heir", "mult": 1.0},
		{"tag": "C-A 东山x0.7", "kind": "curve", "curve": [0.0145, 0.0140, 0.0130, 0.0115, 0.0100, 0.0080, 0.0070, 0.0065, 0.0065], "bot": "leveraged", "k": 0.7, "prot": "comeback", "mult": 0.7},
	]
	print("[D7HDR] 档位 | 主角 | 结局 | 终局净资产 | 地产 | 地产占比 | 峰值负债 | 累计利息 | 累计租金 | 买楼 | 贷款")
	var basic_nw: int = -1
	for arm in arms:
		var out: Dictionary = _run_one(data, arm)
		if String(arm["tag"]) == "R0 基线":
			basic_nw = int(out["nw"])
		var rel: String = "-"
		if basic_nw > 0 and int(out["nw"]) > 0:
			rel = "%.2fx" % (float(out["nw"]) / float(basic_nw))
		print("[D7ROW] %-14s | %-8s | %-14s | %-10s | %-9s | %5.1f%% | %-9s | %-9s | %-9s | %3d | %3d | vs basic %s" % [
			String(arm["tag"]), String(arm["prot"]), String(out["end"]), _w(int(out["nw"])), _w(int(out["est"])),
			float(out["ratio"]), _w(int(out["peak_debt"])), _w(int(out["tot_int"])), _w(int(out["tot_rent"])),
			int(out["buys"]), int(out["loans"]), rel,
		])
	print("[D7_SENS_DONE]")
	quit(0)


func _r_of(arm: Dictionary, year: int) -> float:
	var base_r: float
	if String(arm["kind"]) == "curve":
		base_r = _lerp(year, arm["curve"])
	else:
		base_r = float(arm["r"])
	return base_r * float(arm.get("mult", 1.0))


func _run_one(data: DataLoader, arm: Dictionary) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, String(arm["prot"]), "D7敏感", 77031)
	if arm.has("h"):
		st.holding_high_annual_rate = float(arm["h"])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77031 + 123
	var bot: String = String(arm["bot"])
	var disc: float = float(arm["k"])
	var acc: Dictionary = {"peak": 0, "int": 0, "rent": 0, "buys": 0, "loans": 0}
	var series: Dictionary = {}
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		if bot == "leveraged":
			_leverage_step(st, data, _credit_d1(st, data, disc), acc, arm)
		elif bot in ["cashonly", "basic2", "four"]:
			_cashonly_step(st, data, acc, int(arm.get("max_buys", -1)))
		_basic_step(st, data, rng, m)
		TurnEngine.advance_month(st, data)
		acc["peak"] = maxi(int(acc["peak"]), st.debt)
		acc["int"] = int(acc["int"]) + int(st.last_turn_breakdown.get("interest", 0))
		acc["rent"] = int(acc["rent"]) + int(st.last_turn_breakdown.get("property_rev", 0))
		if st.year != _w_year:
			_w_year = st.year
			if st.year % 5 == 1 or st.year == 2026:
				series[st.year] = {
					"debt": st.debt,
					"int": int(st.last_turn_breakdown.get("interest", 0)),
					"rent": int(st.last_turn_breakdown.get("property_rev", 0)),
					"est": int(st.asset_breakdown(data).get("estate_value", 0)),
				}
	var end: String = "破产 %d.%02d" % [st.year, st.month] if st.bankrupt else "存活 2026.12"
	var ab: Dictionary = st.asset_breakdown(data)
	var nw: int = int(ab.get("net_worth", 0))
	var est: int = int(ab.get("estate_value", 0))
	var out: Dictionary = {
		"end": end, "nw": nw, "est": est,
		"ratio": float(est) / float(maxi(1, nw)) * 100.0,
		"peak_debt": int(acc["peak"]), "tot_int": int(acc["int"]), "tot_rent": int(acc["rent"]),
		"buys": int(acc["buys"]), "loans": int(acc["loans"]),
	}
	# 逐年诊断：只给 leveraged / cashonly，看「自融资」是否被切断
	if bot != "basic" and not series.is_empty():
		var parts: Array = []
		for y in series.keys():
			var s: Dictionary = series[y]
			parts.append("%d[债%s 息%s/月 租%s/月 产%s]" % [int(y), _w(int(s["debt"])), _w(int(s["int"])), _w(int(s["rent"])), _w(int(s["est"]))])
		print("[D7DIAG] %s: %s" % [String(arm["tag"]), " ".join(parts)])
	return out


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
	if not limited_route and st.holding_high_annual_rate > 0.0:
		var next_cost: int = EstateSim.monthly_holding_cost(st, data)
		var rental: int = EstateSim.total_owned_rental_income(st, data)
		if rental <= 0:
			return false
		if next_cost > int(round(float(rental) * 0.05)):
			return false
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
