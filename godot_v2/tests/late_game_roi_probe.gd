extends SceneTree

# 后期竞争 / 公司广告 / 渠道长期收益专项探针。
# 只读游戏代码，不进 CI 断言预算；所有路线均通过真实月结运行。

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
	var section: String = "all"
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--section="):
			section = String(arg).trim_prefix("--section=")
	if section in ["all", "b1"]:
		print("========== B1 多种子竞争矩阵 ==========")
		_run_competition_matrix(data)
	if section in ["all", "coad"]:
		print("========== 公司广告：稳定产品线配对 ==========")
		_run_company_ad_matrix(data)
	if section in ["all", "channel"]:
		print("========== 渠道：连续 24 月真实成本对照 ==========")
		_run_channel_long_cycle(data)
	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


# ============ B1：basic 原口径，2 主角 × 6 种子 ============
func _run_competition_matrix(data: DataLoader) -> void:
	var leads: Array = []
	var bankrupt_n: int = 0
	for pid in ["heir", "tsinghua"]:
		for sd in [26201, 26202, 3333, 5000, 5097, 77031]:
			var res: Dictionary = _run_route(data, String(pid), int(sd), false, false)
			var st: GameState = res["state"]
			var lead: float = _lead_nw(st, data)
			leads.append(lead)
			if st.bankrupt:
				bankrupt_n += 1
			var samples: Dictionary = res["samples"]
			print("[B1] %-8s seed=%5d end=%s bank=%s nw=%s lead=%.3fx rank=%d | 1996=%.2f 2005=%.2f 2010=%.2f 2015=%.2f 2020=%.2f 2026=%.2f own=%d" % [
				String(pid), int(sd), st.date_string(), str(st.bankrupt), _w(st.net_worth(data)), lead,
				int(RivalAiSim.company_rankings(st, data).get("player_rank", 0)),
				float(samples.get(1996, 0.0)), float(samples.get(2005, 0.0)), float(samples.get(2010, 0.0)),
				float(samples.get(2015, 0.0)), float(samples.get(2020, 0.0)), float(samples.get(2026, lead)),
				st.own_products.size(),
			])
	leads.sort()
	var below_090: int = 0
	var below_095: int = 0
	var sum: float = 0.0
	for v in leads:
		sum += float(v)
		if float(v) < 0.90:
			below_090 += 1
		if float(v) < 0.95:
			below_095 += 1
	print("[B1SUM] runs=%d bankrupt=%d min=%.3fx p50=%.3fx mean=%.3fx max=%.3fx below0.90=%d below0.95=%d" % [
		leads.size(), bankrupt_n, float(leads[0]), float(leads[leads.size() / 2]), sum / float(maxi(1, leads.size())),
		float(leads[leads.size() - 1]), below_090, below_095,
	])
	_assert(bankrupt_n == 0, "B1 basic multi-seed routes survive")
	_assert(float(leads[leads.size() / 2]) >= 0.95 and sum / float(maxi(1, leads.size())) >= 0.90 and float(leads[leads.size() - 1]) <= 1.35, "B1 median/mean/max stay inside competitive target band")
	_assert(below_090 <= 1, "B1 allows at most one severe trailing seed outlier")


# ============ 公司广告：只改变广告投放，稳定产品线配对 ============
func _run_company_ad_matrix(data: DataLoader) -> void:
	var deltas: Array = []
	var roi_values: Array = []
	for pid in ["heir", "tsinghua"]:
		for sd in [26201, 26202, 77031]:
			var base: Dictionary = _run_route(data, String(pid), int(sd), true, false)
			var coad: Dictionary = _run_route(data, String(pid), int(sd), true, true)
			var st_b: GameState = base["state"]
			var st_c: GameState = coad["state"]
			var nw_b: int = st_b.net_worth(data)
			var nw_c: int = st_c.net_worth(data)
			var delta_nw: int = nw_c - nw_b
			var spend: int = int(coad["company_ad_spend"])
			var delta_gross: int = int(coad["gross_after_2005"]) - int(base["gross_after_2005"])
			var gross_roi: float = float(delta_gross - spend) / float(maxi(1, spend))
			deltas.append(delta_nw)
			roi_values.append(gross_roi)
			print("[COAD] %-8s seed=%5d | base nw=%s lead=%.2fx ownAvg=%.1f ownMin=%d gross=%s units=%d ovf=%.0f%% | coad nw=%s lead=%.2fx ownAvg=%.1f ownMin=%d gross=%s units=%d ovf=%.0f%% | Δnw=%s Δgross=%s spend=%s grossROI=%.1f%% bank=%s/%s" % [
				String(pid), int(sd),
				_w(nw_b), _lead_nw(st_b, data), float(base["own_avg_after_2005"]), int(base["own_min_after_2005"]), _w(int(base["gross_after_2005"])), int(base["units_after_2005"]), float(base["overflow_avg_after_2005"]),
				_w(nw_c), _lead_nw(st_c, data), float(coad["own_avg_after_2005"]), int(coad["own_min_after_2005"]), _w(int(coad["gross_after_2005"])), int(coad["units_after_2005"]), float(coad["overflow_avg_after_2005"]),
				_w(delta_nw), _w(delta_gross), _w(spend), gross_roi * 100.0, str(st_b.bankrupt), str(st_c.bankrupt),
			])
			_assert(not st_b.bankrupt and not st_c.bankrupt, "company-ad paired route survives: %s/%d" % [String(pid), int(sd)])
			_assert(float(coad["own_avg_after_2005"]) >= 4.0, "stable bot keeps enough own products for ad evaluation: %s/%d" % [String(pid), int(sd)])
			_assert(delta_nw > 0 and delta_gross > spend, "company ad is profitable once channel capacity is managed: %s/%d" % [String(pid), int(sd)])
	deltas.sort()
	roi_values.sort()
	print("[COADSUM] pairs=%d Δnw min=%s p50=%s max=%s | grossROI p50=%.1f%%" % [
		deltas.size(), _w(int(deltas[0])), _w(int(deltas[deltas.size() / 2])), _w(int(deltas[deltas.size() - 1])),
		float(roi_values[roi_values.size() / 2]) * 100.0,
	])


# ============ ch2：真实定价/成本，100 初始热度，连续 24 月 ============
func _run_channel_long_cycle(data: DataLoader) -> void:
	var results: Dictionary = {}
	for ch in [0, 1, 2]:
		results[ch] = {"net": 0, "units": 0, "aw": 0.0, "series": []}
		for sd in [4242, 26201, 5000, 77031, 99007]:
			var row: Dictionary = _channel_route(data, ch, int(sd))
			results[ch]["net"] = int(results[ch]["net"]) + int(row["net"])
			results[ch]["units"] = int(results[ch]["units"]) + int(row["units"])
			results[ch]["aw"] = float(results[ch]["aw"]) + float(row["aw"])
			results[ch]["series"].append(row["series"])
			print("[CH24] ch=%d seed=%5d units=%d net=%s finalAw=%.1f" % [ch, int(sd), int(row["units"]), _w(int(row["net"])), float(row["aw"])])
	for ch in [0, 1, 2]:
		var r: Dictionary = results[ch]
		var n: int = 5
		print("[CH24SUM] ch=%d avgUnits=%.1f avgNet=%s avgFinalAw=%.1f" % [
			ch, float(r["units"]) / float(n), _w(int(r["net"]) / n), float(r["aw"]) / float(n),
		])
	var aw0: float = float(results[0]["aw"]) / 5.0
	var aw2: float = float(results[2]["aw"]) / 5.0
	_assert(aw2 >= aw0 + 20.0, "ch2 preserves awareness over 24 months")
	var ch1_net: float = float(results[1]["net"])
	var ch2_net: float = float(results[2]["net"])
	print("[CH24DELTA] ch2-vs-ch1 net=%s (%.1f%%), awareness=%.1f vs %.1f" % [
		_w(int((ch2_net - ch1_net) / 5.0)), (ch2_net / maxf(1.0, ch1_net) - 1.0) * 100.0, aw2, float(results[1]["aw"]) / 5.0,
	])
	_assert(ch2_net > ch1_net, "ch2 long-cycle gross profit exceeds ch1 under real hardware cost")


func _channel_route(data: DataLoader, channel: int, seed_v: int) -> Dictionary:
	var yr: int = 2020
	var st: GameState = TurnEngine.create_new_game(data, "heir", "渠道长期对照", seed_v)
	st.year = yr
	st.month = 1
	st.turn_index = (yr - 1984) * 12
	st.cash = 500000000
	# 超大门店仅用于隔离长期热度收益，避免容量瓶颈掩盖 ch2 的衰减差异。
	st.owned_sites = [{"store_capacity": 100000, "role": "store", "mode": "leased"}]
	var cat9: Dictionary = data.categories_by_id.get(9, {})
	var price_m: float = EstateSim.era_product_price_mult(yr, int(cat9.get("unlock_month", 24)), "hardware")
	var sell_price: int = maxi(280, int(round(float(cat9.get("base_unit_price", 2592)) * price_m * (0.85 + 70.0 / 115.0) / 10.0)) * 10)
	var unit_cost: int = maxi(70, int(round(float(sell_price) * float(cat9.get("unit_cost_ratio", 0.46)))))
	var op: Dictionary = {
		"id": 9300 + channel, "name": "渠道长测硬件", "kind": "hardware", "category_id": 9,
		"weighted_score": 70, "base_price": sell_price, "sell_price": sell_price,
		"unit_cost": unit_cost, "stock": 100000, "age_months": 6, "awareness": 100.0,
		"sales_channel": channel, "ad_tier": 0, "version": 1, "protection_level": 0,
	}
	st.own_products = [op]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	var net_sum: int = 0
	var unit_sum: int = 0
	var series: Array = []
	for m in range(24):
		st.pending_orders.clear()
		op["stock"] = 100000
		var events: Array = []
		var mkt: Dictionary = MarketSim.settle_monthly_market(st, data, rng, events)
		var units: int = int(mkt.get("units", 0))
		var net: int = int(mkt.get("revenue", 0)) - units * unit_cost
		net_sum += net
		unit_sum += units
		if m in [0, 5, 11, 17, 23]:
			series.append({"month": m + 1, "aw": float(op.get("awareness", 0.0)), "units": units, "net": net})
	var shape: String = ""
	for s in series:
		shape += "m%d:aw%.0f/u%d " % [int(s["month"]), float(s["aw"]), int(s["units"])]
	print("[CH24SHAPE] ch=%d seed=%d price=%d cost=%d %s" % [channel, seed_v, sell_price, unit_cost, shape])
	return {"net": net_sum, "units": unit_sum, "aw": float(op.get("awareness", 0.0)), "series": series}


# ============ 共通用长线机器人 ============
func _run_route(data: DataLoader, protag_id: String, seed_v: int, stable: bool, company_ad: bool) -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "后期专项", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var samples: Dictionary = {}
	var ad_spend: int = 0
	var gross: int = 0
	var units: int = 0
	var overflow_sum: int = 0
	var own_sum: int = 0
	var own_min: int = 999
	var own_months: int = 0
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_bot_step(st, data, rng, m, stable, company_ad)
		TurnEngine.advance_month(st, data)
		if st.year >= 2005:
			var bd: Dictionary = st.last_turn_breakdown
			gross += int(bd.get("gross_profit", 0))
			units += int(bd.get("units", 0))
			overflow_sum += int(bd.get("overflow_pct", 0))
			if company_ad:
				ad_spend += int(bd.get("ad_spend", 0))
			var active_own: int = _active_own_count(st)
			own_sum += active_own
			own_min = mini(own_min, active_own)
			own_months += 1
		if st.month == 12 and st.year in [1996, 2005, 2010, 2015, 2020, 2026]:
			samples[st.year] = _lead_nw(st, data)
	return {
		"state": st,
		"samples": samples,
		"company_ad_spend": ad_spend,
		"gross_after_2005": gross,
		"units_after_2005": units,
		"overflow_avg_after_2005": float(overflow_sum) / float(maxi(1, own_months)),
		"own_avg_after_2005": float(own_sum) / float(maxi(1, own_months)),
		"own_min_after_2005": 0 if own_min == 999 else own_min,
	}


func _bot_step(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int, stable: bool, company_ad: bool) -> void:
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
		if stable:
			var pv: Dictionary = MarketSim.order_fulfill_preview(st, od)
			if int(pv.get("deficit", 0)) > 0 and int(pv.get("net_gain", 0)) > 0 and st.cash > int(pv.get("restock_cost", 0)) + 25000:
				MarketSim.restock_and_fulfill_order(st, int(od["id"]))
			else:
				MarketSim.fulfill_order(st, int(od["id"]))
		else:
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
	if stable:
		_stable_restock(st)
		# 稳定经营机器人会对容量溢出做正常管理：启用外部分销，而不是让全部路线钉死在同一门店上限。
		if st.last_store_overflow_pct > 15:
			for op_ch in st.own_products:
				if not bool(op_ch.get("obsolete", false)) and int(op_ch.get("sales_channel", 0)) < 2:
					MarketSim.set_own_product_channel(st, int(op_ch["id"]), 2)
	if int(TalentSim.room_power(st, "lab").get("count", 0)) <= 0:
		for emp_lab in st.staff:
			if String((emp_lab as Dictionary).get("room", "")) != "lab":
				TalentSim.reassign_room(st, int((emp_lab as Dictionary)["id"]), "lab")
				break
	var own_for_gate: int = _active_own_count(st) if stable else st.own_products.size()
	var target_own: int = (6 if st.year < 2000 else (8 if st.year < 2010 else 10)) if stable else 12
	var cadence_ok: bool = (m % 6 == 2 or own_for_gate < 4) if stable else m % 24 == 2
	if st.active_projects.is_empty() and own_for_gate < target_own and st.cash > 90000 and cadence_ok:
		var cats: Array = OperationsSim.rd_open_categories(st, data) if stable else OperationsSim.available_categories(st, data)
		if not cats.is_empty():
			var pick_c: Dictionary = cats[st.total_own_products_launched % cats.size()] if stable else (cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()])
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
	if company_ad and st.year >= 2005 and st.company_ad_tier < 3:
		var cost: int = MarketSim.company_ad_cost(st, 3)
		if st.cash > cost * 6:
			MarketSim.set_company_ad_tier(st, 3)


func _stable_restock(st: GameState) -> void:
	var plan: Dictionary = MarketSim.bulk_restock_plan(st)
	var safe_reserve: int = maxi(25000, int(round(25000.0 * EstateSim.era_ops_mult(st.year))))
	for it in plan.get("items", []):
		var cost: int = int((it as Dictionary).get("cost", 0))
		if st.cash - cost < safe_reserve:
			continue
		if String(it["kind"]) == "own":
			OperationsSim.restock_own_product(st, int(it["id"]), int(it["qty"]))
		else:
			MarketSim.restock_agency(st, int(it["id"]), int(it["qty"]))


func _active_own_count(st: GameState) -> int:
	var n: int = 0
	for op in st.own_products:
		if not bool(op.get("obsolete", false)):
			n += 1
	return n


func _lead_nw(st: GameState, data: DataLoader) -> float:
	var top_rival: int = 0
	var ops: float = EstateSim.era_ops_mult(st.year)
	for rv in RivalAiSim.active_rivals(st):
		var value: int = int(rv.get("cash", 0)) + int(round(float(int(rv.get("reputation", 25))) * 3000.0 * ops))
		top_rival = maxi(top_rival, value)
	return float(st.net_worth(data)) / float(maxi(1, top_rival))


func _w(v: int) -> String:
	var a: float = absf(float(v))
	if a >= 100000000.0:
		return "%.2f亿" % (float(v) / 100000000.0)
	if a >= 10000.0:
		return "%.0f万" % (float(v) / 10000.0)
	return str(v)
