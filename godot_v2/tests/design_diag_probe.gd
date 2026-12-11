extends SceneTree

# 三方向设计取证探针（只读，不进 CI 断言基线，不改任何游戏代码）
# 为 A/B/C 三份设计文档提供实测依据：
#   D1 评分饱和时点：净资产/自研/声望三项分别在第几月顶满？后 20 年还剩多少可争？
#   D2 后期反超归因：玩家净资产 vs 友商「现金+声望项」拆开比，lead 0.77x 到底是谁造成的？
#      （玩家口径 = cash-debt+股票+地产+库存；友商口径 = cash + rep×3000×ops）→ 口径是否不对称？
#   D3 广告全年代 ROI：ad0→ad1 / ad1→ad2 的边际净毛利在 1984/1995/2005/2015/2026 各是多少？
#      （成本随 era_ops_mult 涨 16 倍，boost 恒定 → 性价比随年代漂移多少？）
#   D4 渠道全年代：容量瓶颈不成立时三渠道净毛利差多少？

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

	print("========== D1 评分饱和时点 ==========")
	for rt in [{"id": "heir", "seed": 26201}, {"id": "tsinghua", "seed": 26202}]:
		_run_saturation_timeline(data, String(rt["id"]), int(rt["seed"]))

	print("========== D2 后期反超归因 ==========")
	for rt in [{"id": "heir", "seed": 26201}, {"id": "tsinghua", "seed": 26202}]:
		_run_lead_attribution(data, String(rt["id"]), int(rt["seed"]), "basic")

	print("========== D2b 判别：满仓玩家能否压回榜首 ==========")
	# 判别性探针：分四个模式定位「无脑拉满会死」到底死在哪个动作上，
	# 并同时判别 basic bot 的 0.79x 是「不作为」还是「机制天花板」。
	#   maxed     = ad2 + ch2 + 公司广告3 + 并购（前两版分别死于 2008.09 / 2009.07）
	#   ads_only  = 只 ad2 + ch2（不公司广告、不并购）
	#   coad_only = 只公司广告 3
	#   ma_only   = 只并购
	for md in ["maxed", "ads_only", "coad_only", "ma_only"]:
		_run_lead_attribution(data, "heir", 26201, md)

	print("========== D3 广告全年代 ROI ==========")
	_run_ad_era_scan(data)

	print("========== D4 渠道全年代 ==========")
	_run_channel_era_scan(data)

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


# ============ D1 ============
func _run_saturation_timeline(data: DataLoader, protag_id: String, seed_v: int) -> void:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "饱和时点", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var nw_full_m: int = -1
	var own_full_m: int = -1
	var rep_full_m: int = -1
	var ms8_m: int = -1
	var first_s_m: int = -1
	var first_ss_m: int = -1
	var ms_s8: int = -1
	var prev_score: int = 0
	var score_at_2010: int = -1
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_bot_step(st, data, rng, m, "basic")
		TurnEngine.advance_month(st, data)
		var nw: int = st.net_worth(data)
		var nw_s: int = mini(34, int(round(log(maxf(10000.0, float(maxi(10000, nw)))) / log(10.0) * 4.0)))
		var own_s: int = mini(18, maxi(st.own_products.size(), st.total_own_products_launched) * 3)
		var rep_s: int = mini(8, int(round(float(st.reputation) * 0.08)))
		var ev: Dictionary = ProgressionSim.evaluate_final_score(st, data)
		var sc: int = int(ev.get("score", 0))
		if nw_full_m < 0 and nw_s >= 34:
			nw_full_m = st.turn_index
		if own_full_m < 0 and own_s >= 18:
			own_full_m = st.turn_index
		if rep_full_m < 0 and rep_s >= 8:
			rep_full_m = st.turn_index
		if ms8_m < 0 and st.achieved_milestones.size() >= 8:
			ms8_m = st.turn_index
		if first_s_m < 0 and sc >= ProgressionSim.GRADE_S:
			first_s_m = st.turn_index
			ms_s8 = st.achieved_milestones.size()
		if first_ss_m < 0 and sc >= ProgressionSim.GRADE_SS:
			first_ss_m = st.turn_index
		if st.year == 2010 and st.month == 1 and score_at_2010 < 0:
			score_at_2010 = sc
		prev_score = sc
	print("[D1] %s | 净资产顶满=%s 自研顶满=%s 声望顶满=%s 里程碑8项=%s | 首达S=%s(ms=%d) 首达SS=%s | 2010-01分=%d 终局分=%d" % [
		protag_id,
		_m(nw_full_m), _m(own_full_m), _m(rep_full_m), _m(ms8_m),
		_m(first_s_m), ms_s8, _m(first_ss_m), score_at_2010, prev_score,
	])


func _m(t: int) -> String:
	if t < 0:
		return "未达成"
	var y: int = 1984 + t / 12
	var mo: int = 1 + t % 12
	return "%d.%02d" % [y, mo]


# ============ D2 归因：把 lead 拆成「口径差」与「真实体量差」 ============
func _run_lead_attribution(data: DataLoader, protag_id: String, seed_v: int, mode: String) -> void:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "归因", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_bot_step(st, data, rng, m, mode)
		TurnEngine.advance_month(st, data)
		if st.month != 12:
			continue
		if st.year not in [1990, 2000, 2010, 2015, 2018, 2020, 2022, 2024, 2026]:
			continue
		if mode != "basic" and mode != "partial" and mode != "full" and st.year not in [2010, 2018, 2022, 2026]:
			continue
		var ab: Dictionary = st.asset_breakdown(data)
		var nw: int = int(ab["net_worth"])
		var ops: float = EstateSim.era_ops_mult(st.year)
		var top_cash: int = 0
		var top_rep: int = 0
		var top_name: String = ""
		var rep_term: int = 0
		var top_total: int = 0
		for rv in RivalAiSim.active_rivals(st):
			var c: int = int(rv.get("cash", 0))
			var r: int = int(rv.get("reputation", 25))
			var rt: int = int(round(float(r) * 3000.0 * ops))
			if c + rt > top_total:
				top_total = c + rt
				top_cash = c
				top_rep = r
				rep_term = rt
				top_name = String(rv.get("name", "?"))
		# 玩家若按友商同口径（现金 + 声望项）会是多少？
		var player_same_basis: int = st.cash + int(round(float(st.reputation) * 3000.0 * ops))
		print("[D2] %s/%s %d | 玩家nw=%s (cash=%s stock=%s estate=%s inv=%s debt=%s) | 榜首%s: cash=%s rep=%d rep项=%s 合计=%s | 同口径玩家=%s | lead_nw=%.2fx lead_cash=%.2fx 同口径lead=%.2fx" % [
			protag_id, mode, st.year,
			_w(nw), _w(int(ab["cash"])), _w(int(ab["stock_value"])), _w(int(ab["estate_value"])),
			_w(int(ab["inventory_cost"])), _w(int(ab["debt"])),
			top_name, _w(top_cash), top_rep, _w(rep_term), _w(top_total),
			_w(player_same_basis),
			float(nw) / float(maxi(1, top_total)),
			float(st.cash) / float(maxi(1, top_cash)),
			float(player_same_basis) / float(maxi(1, top_total)),
		])
	if mode != "basic" and mode != "partial" and mode != "full":
		print("[D2b-END] %-9s months=%d bankrupt=%s end=%s cash=%s nw=%s ma=%d company_ad=%d own=%d" % [
			mode, st.turn_index, str(st.bankrupt), st.date_string(),
			_w(st.cash), _w(st.net_worth(data)), st.ma_deals_done, st.company_ad_tier, st.own_products.size(),
		])


func _w(v: int) -> String:
	var a: float = absf(float(v))
	if a >= 100000000.0:
		return "%.2f亿" % (float(v) / 100000000.0)
	if a >= 10000.0:
		return "%.0f万" % (float(v) / 10000.0)
	return str(v)


# ============ D3 广告全年代 ============
# 口径说明（前两版都失真，此版按游戏真实公式重算）：
#   · 真实自研定价 = base_unit_price × era_product_price_mult(year, unlock_month, kind)
#     × (0.85 + score/115)，**硬件 43 年最多涨 1.5×、软件最多 2.2×**（摩尔定律平衡）。
#   · unit_cost = sell_price × unit_cost_ratio（硬件 0.46 / 软件 0.16）。
#   · 广告费 ad_tier_cost 随 era_ops_mult 涨 **16×**。
#   → 所以「广告性价比随年代漂移」这件事，方向是**后期越来越便宜**（售价涨幅远小于广告费涨幅，
#     但销量基数 era_market_scale 涨 8.5× 又反向补偿）。这里必须用真实公式才测得准。
# 场景固定：硬件品类 9（显示卡，unlock 1986）、score=70、ratio 1.00、门店取该年代默认。
func _run_ad_era_scan(data: DataLoader) -> void:
	var cat: Dictionary = {}
	for c in data.categories:
		if int(c.get("id", -1)) == 9:
			cat = c
			break
	var base_up: int = int(cat.get("base_unit_price", 2592))
	var cost_ratio: float = float(cat.get("unit_cost_ratio", 0.46))
	var unlock_m: int = int(cat.get("unlock_month", 24))
	print("[D3NOTE] 品类9 base_unit_price=%d unit_cost_ratio=%.2f unlock_month=%d" % [base_up, cost_ratio, unlock_m])
	for yr in [1986, 1995, 2005, 2015, 2026]:
		var st: GameState = TurnEngine.create_new_game(data, "heir", "广告年代", 778)
		st.year = yr
		st.turn_index = (yr - 1984) * 12
		st.cash = 500000000
		st.owned_sites = []
		var ops: float = EstateSim.era_ops_mult(yr)
		var cpi_m: float = EstateSim.era_product_price_mult(yr, unlock_m, "hardware")
		var price: int = maxi(280, int(round(float(base_up) * cpi_m * (0.85 + 70.0 / 115.0) / 10.0)) * 10)
		var ucost: int = maxi(70, int(round(float(price) * cost_ratio)))
		var op: Dictionary = {
			"id": 9002, "name": "扫描机型2", "kind": "hardware", "category_id": 9,
			"weighted_score": 70, "base_price": price, "sell_price": price,
			"unit_cost": ucost, "stock": 100000, "age_months": 6, "awareness": 45.0,
			"sales_channel": 0, "ad_tier": 0, "version": 1, "protection_level": 0,
		}
		st.own_products = [op]
		var nets: Array = []
		var costs: Array = []
		var units_a: Array = []
		for ad in [0, 1, 2]:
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
			var c: int = MarketSim.ad_tier_cost(st, ad)
			nets.append(rev - u * ucost - c)
			costs.append(c)
			units_a.append(u)
		var d01: int = int(nets[1]) - int(nets[0])
		var d12: int = int(nets[2]) - int(nets[1])
		var burden2: float = float(costs[2]) / float(maxi(1, int(nets[0])))
		print("[D3] %d ops=%.2f cpi_m=%.2f price=%d ucost=%d | ad0 u=%d net=%s | ad1 u=%d cost=%s net=%s | ad2 u=%d cost=%s net=%s | 边际 0→1=%s 1→2=%s 比值=%.2f | ad2费/ad0毛利=%.1f%%" % [
			yr, ops, cpi_m, price, ucost,
			int(units_a[0]), _w(int(nets[0])),
			int(units_a[1]), _w(int(costs[1])), _w(int(nets[1])),
			int(units_a[2]), _w(int(costs[2])), _w(int(nets[2])),
			_w(d01), _w(d12),
			float(d12) / float(maxi(1, absi(d01))),
			burden2 * 100.0,
		])


# ============ D4 渠道全年代 ============
# 与 D3 同源：使用品类 9 的真实年代售价与 unit_cost_ratio，禁止固定 1500 成本造成毛利口径失真。
func _run_channel_era_scan(data: DataLoader) -> void:
	for yr in [1984, 1995, 2005, 2015, 2026]:
		var st: GameState = TurnEngine.create_new_game(data, "heir", "渠道年代", 779)
		st.year = yr
		st.turn_index = (yr - 1984) * 12
		st.cash = 500000000
		st.owned_sites = []
		var cat9: Dictionary = data.categories_by_id.get(9, {})
		var price_m: float = EstateSim.era_product_price_mult(yr, int(cat9.get("unlock_month", 24)), "hardware")
		var sell_price: int = maxi(280, int(round(float(cat9.get("base_unit_price", 2592)) * price_m * (0.85 + 70.0 / 115.0) / 10.0)) * 10)
		var unit_cost: int = maxi(70, int(round(float(sell_price) * float(cat9.get("unit_cost_ratio", 0.46)))))
		var op: Dictionary = {
			"id": 9003, "name": "渠道机型", "kind": "hardware", "category_id": 9,
			"weighted_score": 70, "base_price": sell_price, "sell_price": sell_price,
			"unit_cost": unit_cost, "stock": 100000, "age_months": 6, "awareness": 45.0,
			"sales_channel": 0, "ad_tier": 0, "version": 1, "protection_level": 0,
		}
		st.own_products = [op]
		var row: String = "[D4] %d cap=%d |" % [yr, EstateSim.total_store_capacity(st)]
		for ch in [0, 1, 2]:
			op["sales_channel"] = ch
			op["stock"] = 100000
			op["awareness"] = 45.0
			op["age_months"] = 6
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = 4242
			var events: Array = []
			var mkt: Dictionary = MarketSim.settle_monthly_market(st, data, rng, events)
			var u: int = int(mkt.get("units", 0))
			var rev: int = int(mkt.get("revenue", 0))
			row += " ch%d u=%d net=%s ovf=%d%% |" % [ch, u, _w(rev - u * unit_cost), int(st.last_store_overflow_pct)]
		print(row)


# ============ bot（与 numeric_audit 的 basic 档一致，保证读数可比） ============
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
	if int(TalentSim.room_power(st, "lab").get("count", 0)) <= 0:
		for emp_lab in st.staff:
			if String((emp_lab as Dictionary).get("room", "")) != "lab":
				TalentSim.reassign_room(st, int((emp_lab as Dictionary)["id"]), "lab")
				break
	if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash > 90000 and m % 24 == 2:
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
	if mode != "basic" and mode != "partial" and mode != "full":
		# 分层判别（首两版 maxed 分别死于 2008.09 / 2009.07，本版拆开定位致死动作）
		if st.year >= 2005:
			var do_ads: bool = mode == "maxed" or mode == "ads_only"
			var do_coad: bool = mode == "maxed" or mode == "coad_only"
			var do_ma: bool = mode == "maxed" or mode == "ma_only"
			var safety: int = int(float(st.cash) * 0.5)
			if do_ads:
				for op2 in st.own_products:
					if int(op2.get("ad_tier", 0)) < 2 and safety > MarketSim.ad_tier_cost(st, 2) * 6:
						MarketSim.set_product_ad_tier(st, "own:%d" % int(op2["id"]), 2)
					if int(op2.get("sales_channel", 0)) < 2:
						MarketSim.set_own_product_channel(st, int(op2["id"]), 2)
			if do_coad and st.company_ad_tier < 3 and safety > MarketSim.company_ad_cost(st, 3) * 6:
				MarketSim.set_company_ad_tier(st, 3)
			if do_ma and st.ma_deals_done < 8 and RivalrySim.can_acquire_rivals(st) and st.cash > 5000000:
				for rv2 in RivalAiSim.active_rivals(st):
					if st.ma_deals_done >= 8:
						break
					var pv2: Dictionary = RivalrySim.ma_buyout_preview(st, data, int(rv2["id"]))
					var bp2: int = int(pv2.get("buyout_price", 999999999))
					if bool(pv2.get("ok", false)) and bp2 < int(float(st.cash) * 0.3):
						RivalrySim.acquire_rival(st, data, int(rv2["id"]), st.ipo_completed)
						break
