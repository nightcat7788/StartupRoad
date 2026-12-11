extends SceneTree

# 综合数值审计探针（一次性设计验证工具，不计入 CI 断言基线）
# 目的：改数值前先量分布。回答四个问题：
#   Q1 经济曲线：每年代现金/净资产/营收/固定成本是否平滑，有无断崖或通胀失控
#   Q2 饱和项：评分 6 分项、关键乘数是否长期顶在上限（顶满 = 该维度失去决策意义）
#   Q3 策略支配：定价/广告/渠道是否存在唯一最优解（无脑拉满即必胜）
#   Q4 竞争压力：玩家相对 NPC 的领先倍数走势，是否过松（无压力）或过紧（无法追赶）

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		print("[FAIL] " + msg)


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")

	# ---- Q1 经济曲线（basic bot，逐月采样后按年代聚合）----
	var routes: Array = [
		{"id": "heir", "seed": 26201},
		{"id": "tsinghua", "seed": 26202},
	]
	for rt in routes:
		_run_economy_curve(data, String(rt["id"]), int(rt["seed"]))

	# ---- Q2/Q4 饱和项与竞争压力 ----
	for rt in routes:
		_run_saturation(data, String(rt["id"]), int(rt["seed"]))

	# ---- Q3 策略支配性：定价敏感性（同一产品，扫不同 price_ratio）----
	_run_pricing_sensitivity(data)

	# ---- Q3 广告/渠道 ROI ----
	_run_ad_channel_scan(data)

	# ---- Q3b 容量瓶颈下渠道是否翻盘（这是渠道设计的核心卖点）----
	_run_channel_under_cap(data)

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


# ============ Q1 经济曲线 ============
func _run_economy_curve(data: DataLoader, protag_id: String, seed_v: int) -> void:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "数值审计", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var by_year: Dictionary = {}
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_bot_step(st, data, rng, m, "basic")
		TurnEngine.advance_month(st, data)
		var y: int = st.year
		if not by_year.has(y):
			by_year[y] = {"cash": 0, "nw": 0, "rev": 0, "fixed": 0, "n": 0, "min_cash": 9999999999}
		var b: Dictionary = by_year[y]
		var ltb: Dictionary = st.last_turn_breakdown
		var fixed: int = int(ltb.get("payroll", 0)) + int(ltb.get("rent", 0)) + int(ltb.get("ad_spend", 0)) + int(ltb.get("interest", 0)) + int(ltb.get("shield_cost", 0))
		b["cash"] = int(b["cash"]) + st.cash
		b["nw"] = int(b["nw"]) + st.net_worth(data)
		b["rev"] = int(b["rev"]) + int(ltb.get("revenue", 0)) + int(ltb.get("dist_rev", 0))
		b["fixed"] = int(b["fixed"]) + fixed
		b["n"] = int(b["n"]) + 1
		b["min_cash"] = mini(int(b["min_cash"]), st.cash)
	print("[CURVE] %s seed=%d months=%d bankrupt=%s end=%s" % [protag_id, seed_v, st.turn_index, str(st.bankrupt), st.date_string()])
	var ys: Array = by_year.keys()
	ys.sort()
	for y in ys:
		var b2: Dictionary = by_year[y]
		var n: int = maxi(1, int(b2["n"]))
		var avg_rev: int = int(b2["rev"]) / n
		var avg_fix: int = int(b2["fixed"]) / n
		var avg_nw: int = int(b2["nw"]) / n
		print("[YR] %s %d rev=%-12d fixed=%-11d ratio=%5.2f nw=%-13d mincash=%-12d eraEco=%.2f mkt=%.2f" % [
			protag_id, int(y), avg_rev, avg_fix,
			float(avg_rev) / float(maxi(1, avg_fix)), avg_nw, int(b2["min_cash"]),
			EstateSim.era_economy_mult(int(y)), EstateSim.era_market_scale(int(y)),
		])


# ============ Q2/Q4 饱和项与竞争压力 ============
func _run_saturation(data: DataLoader, protag_id: String, seed_v: int) -> void:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "饱和审计", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var samples: Array = []
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_bot_step(st, data, rng, m, "basic")
		TurnEngine.advance_month(st, data)
		if m % 24 == 0:
			samples.append(_snapshot(st, data))
	print("[SAT] %s seed=%d samples=%d" % [protag_id, seed_v, samples.size()])
	for s in samples:
		print("[SATP] %s %s score=%3d nw=%2d ms=%2d own=%2d ipo=%d rep=%d eco=%2d | rep=%3d aw=%5.1f salesm=%.3f ovf=%3d%% rank=%s rivcash=%.2f亿 lead=%.2fx" % [
			protag_id, String(s["date"]), int(s["score"]), int(s["nw_s"]), int(s["ms_s"]), int(s["own_s"]),
			int(s["ipo_s"]), int(s["rep_s"]), int(s["eco_s"]), int(s["rep"]), float(s["aw"]),
			float(s["sales_mult"]), int(s["overflow"]), String(s["rank"]), float(s["rival_cash"]) / 100000000.0,
			float(s["lead"]),
		])


func _snapshot(st: GameState, data: DataLoader) -> Dictionary:
	var ev: Dictionary = ProgressionSim.evaluate_final_score(st, data)
	var nw: int = st.net_worth(data)
	var nw_s: int = mini(34, int(round(log(maxf(10000.0, float(maxi(10000, nw)))) / log(10.0) * 4.0)))
	var fac_sum: int = EstateSim.facility_level(st, "lab") + EstateSim.facility_level(st, "sales") + EstateSim.facility_level(st, "mgmt")
	var eco_s: int = mini(10, st.ma_deals_done * 3 + mini(4, fac_sum / 2) + mini(3, st.annual_awards.size() / 2) + (1 if st.total_oem_profit >= 100000 else 0))
	var aw_sum: float = 0.0
	var aw_n: int = 0
	for ag in st.agencies:
		aw_sum += float(ag.get("awareness", 45.0))
		aw_n += 1
	for op in st.own_products:
		aw_sum += float(op.get("awareness", 45.0))
		aw_n += 1
	var rk: Dictionary = RivalAiSim.company_rankings(st, data)
	var rival_cash: int = 0
	var lead: float = 0.0
	for rv in RivalAiSim.active_rivals(st):
		rival_cash = maxi(rival_cash, int(rv.get("cash", 0)))
	lead = float(nw) / float(maxi(1, rival_cash))
	return {
		"date": st.date_string(), "score": int(ev.get("score", 0)),
		"nw_s": nw_s, "ms_s": ProgressionSim.milestone_score(st.achieved_milestones.size()),
		"own_s": mini(18, maxi(st.own_products.size(), st.total_own_products_launched) * 3),
		"ipo_s": 8 if st.ipo_completed else 0,
		"rep_s": mini(8, int(round(float(st.reputation) * 0.08))), "eco_s": eco_s,
		"rep": st.reputation, "aw": (aw_sum / float(aw_n)) if aw_n > 0 else 45.0,
		"sales_mult": float(st.last_turn_breakdown.get("sales_mult", 1.0)),
		"overflow": int(st.last_store_overflow_pct),
		"rank": "%d/%d" % [int(rk.get("player_rank", 0)), int(rk.get("total", 0))],
		"rival_cash": rival_cash, "lead": lead,
	}


# ============ Q3 定价敏感性 ============
func _run_pricing_sensitivity(data: DataLoader) -> void:
	# 造一个中期自研产品（2010 年、硬件、评分 70），扫 price_ratio 看销量×毛利
	var st: GameState = TurnEngine.create_new_game(data, "heir", "定价扫描", 777)
	st.year = 2010
	st.turn_index = 312
	st.cash = 50000000
	var op: Dictionary = {
		"id": 9001, "name": "扫描机型", "kind": "hardware", "category_id": 1,
		"weighted_score": 70, "base_price": 3000, "sell_price": 3000,
		"unit_cost": 1500, "stock": 100000, "age_months": 6, "awareness": 60.0,
		"sales_channel": 0, "ad_tier": 0, "version": 1, "protection_level": 0,
	}
	st.own_products = [op]
	print("[PRICE] year=2010 hardware score=70 base=3000 cost=1500 stock=100000")
	var rows: Array = []
	for ratio_x100 in [70, 80, 90, 100, 110, 120, 130, 150, 180, 220, 250]:
		var ratio: float = float(ratio_x100) / 100.0
		var p: int = int(round(3000.0 * ratio))
		op["sell_price"] = p
		op["stock"] = 100000
		op["age_months"] = 6
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 4242
		var units: int = _sim_units_only(st, data, rng)
		var gross: int = units * (p - 1500)
		rows.append({"ratio": ratio, "p": p, "u": units, "g": gross})
		print("[PRICEROW] ratio=%.2f price=%-6d units=%-7d gross=%-12d rev=%-12d" % [ratio, p, units, gross, units * p])
	# 最优解检测
	var best: Dictionary = rows[0]
	for r in rows:
		if int(r["g"]) > int(best["g"]):
			best = r
	print("[PRICE_BEST] ratio=%.2f gross=%d" % [float(best["ratio"]), int(best["g"])])
	# 若最优解不在公允价附近，说明定价无决策意义（唯一最优解）
	_assert(float(best["ratio"]) < 1.35, "Pricing: optimum is not at the price ceiling (best ratio=%.2f)" % float(best["ratio"]))


# 只跑一次市场结算取销量，不推进月份（避免状态互相污染）
func _sim_units_only(st: GameState, data: DataLoader, rng: RandomNumberGenerator) -> int:
	var events: Array = []
	var mkt: Dictionary = MarketSim.settle_monthly_market(st, data, rng, events)
	return int(mkt.get("units", 0))


# ============ Q3 广告/渠道 ROI ============
func _run_ad_channel_scan(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "广告扫描", 778)
	st.year = 2010
	st.turn_index = 312
	st.cash = 50000000
	var cat9: Dictionary = data.categories_by_id.get(9, {})
	var price_m: float = EstateSim.era_product_price_mult(2010, int(cat9.get("unlock_month", 24)), "hardware")
	var sell_price: int = maxi(280, int(round(float(cat9.get("base_unit_price", 2592)) * price_m * (0.85 + 70.0 / 115.0) / 10.0)) * 10)
	var unit_cost: int = maxi(70, int(round(float(sell_price) * float(cat9.get("unit_cost_ratio", 0.46)))))
	var op: Dictionary = {
		"id": 9002, "name": "扫描机型2", "kind": "hardware", "category_id": 9,
		"weighted_score": 70, "base_price": sell_price, "sell_price": sell_price,
		"unit_cost": unit_cost, "stock": 100000, "age_months": 6, "awareness": 45.0,
		"sales_channel": 0, "ad_tier": 0, "version": 1, "protection_level": 0,
	}
	st.own_products = [op]
	print("[ADSCAN] year=2010 单产品，扫广告档位与渠道组合（月度）")
	print("[ADNOTE] mkt.revenue 已是扣渠道费后的净收入（net_unit_p），故不再重复扣 fee；真实 sell_price=%d unit_cost=%d" % [sell_price, unit_cost])
	for ch in [0, 1, 2]:
		for ad in [0, 1, 2]:
			op["sales_channel"] = ch
			op["ad_tier"] = ad
			op["stock"] = 100000
			op["awareness"] = 45.0
			op["age_months"] = 6
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = 4242
			var events: Array = []
			var mkt: Dictionary = MarketSim.settle_monthly_market(st, data, rng, events)
			var u: int = int(mkt.get("units", 0))
			var rev: int = int(mkt.get("revenue", 0))
			var cost_ym: int = MarketSim.ad_tier_cost(st, ad)
			# revenue 已扣渠道费；净毛利 = 净收入 - 真实公式生产成本 - 广告费
			var net: int = rev - u * unit_cost - cost_ym
			print("[ADROW] ch=%d ad=%d units=%-7d netrev=%-12d net=%-12d adcost=%-7d ovf=%d%%" % [
				ch, ad, u, rev, net, cost_ym, int(st.last_store_overflow_pct),
			])


# ============ Q3b 容量瓶颈下渠道价值 ============
func _run_channel_under_cap(data: DataLoader) -> void:
	# 渠道的核心卖点是「外部消化缓解门店溢出」。造一个门店极小的场景，
	# 让直销被容量卡死，看联销/总代能否翻盘。
	var st: GameState = TurnEngine.create_new_game(data, "heir", "渠道瓶颈", 779)
	st.year = 2010
	st.turn_index = 312
	st.cash = 50000000
	st.owned_sites = []
	# 多产品把门店挤爆
	var prods: Array = []
	for i in range(6):
		prods.append({
			"id": 9100 + i, "name": "瓶颈机型%d" % i, "kind": "hardware", "category_id": 1,
			"weighted_score": 72, "base_price": 3000, "sell_price": 3000,
			"unit_cost": 1500, "stock": 100000, "age_months": 6, "awareness": 60.0,
			"sales_channel": 0, "ad_tier": 0, "version": 1, "protection_level": 0,
		})
	st.own_products = prods
	print("[CAP] year=2010 门店=%d 6 款产品满库存，扫渠道（看溢出与净毛利）" % EstateSim.total_store_capacity(st))
	for ch in [0, 1, 2]:
		for op in st.own_products:
			op["sales_channel"] = ch
			op["stock"] = 100000
			op["awareness"] = 60.0
			op["age_months"] = 6
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 4242
		var events: Array = []
		var mkt: Dictionary = MarketSim.settle_monthly_market(st, data, rng, events)
		var u: int = int(mkt.get("units", 0))
		var rev: int = int(mkt.get("revenue", 0))
		var net: int = rev - u * 1500
		print("[CAPROW] ch=%d units=%-7d netrev=%-13d net=%-13d overflow=%d%% storecap=%d" % [
			ch, u, rev, net, int(st.last_store_overflow_pct), EstateSim.total_store_capacity(st),
		])


# ============ bot ============
func _bot_step(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int, mode: String) -> void:
	if not st.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
	if st.debt > 0 and st.cash > 45000:
		TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))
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
	if st.owned_sites.size() < 2 and st.cash > 120000:
		EstateSim.lease_landmark(st, data, 0, "store")
	if st.cash > 650000 and st.owned_sites.size() < 3:
		EstateSim.buy_landmark(st, data, 2, "hq")
	if m == 24 and st.cash > 150000 and not st.stocks.is_empty():
		StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
	if m == 96 and not st.stocks.is_empty() and int(st.stocks[0]["held_shares"]) > 0:
		StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"]))
	if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
		StockSim.execute_ipo(st, data)
	if not st.legal_shield_active and st.cash > 400000:
		RivalrySim.toggle_legal_shield(st)
	for lw in st.active_lawsuits.duplicate():
		RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
	if mode != "basic":
		for dept in ["lab", "sales", "mgmt"]:
			var fcost: int = EstateSim.facility_upgrade_cost(st, dept)
			if fcost > 0 and st.cash > fcost * 3:
				EstateSim.upgrade_office_facility(st, dept)
