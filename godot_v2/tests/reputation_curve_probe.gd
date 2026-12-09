extends SceneTree

# 声望专项探针（一次性设计验证工具，不计入 CI 断言基线）
# 目的：量化「声望增益封顶过早」问题。回答三个问题：
#   Q1 曲线：逐月声望走势，多少年封顶，封顶后还剩多少年
#   Q2 门槛：所有声望门槛（代工厂/分销商/挖角/IPO/峰会/并购）的实际解锁时点，
#            是否有门槛在游戏前 1/3 就全部解开（= 后 2/3 声望无决策意义）
#   Q3 归因：声望增量按来源分类（bot 主动动作 vs 月度结算），找出最大贡献者

var _passed: int = 0
var _failed: int = 0

# 声望门槛清单：名称 -> 阈值
const THRESHOLDS: Array = [
	{"name": "代工厂·京津SMT", "rep": 20},
	{"name": "分销商·京津冀政教", "rep": 18},
	{"name": "挖角·基础门槛", "rep": 28},
	{"name": "分销商·华东总代", "rep": 28},
	{"name": "分销商·华南外贸", "rep": 36},
	{"name": "代工厂·华南OEM", "rep": 38},
	{"name": "挖角·名将门槛", "rep": 38},
	{"name": "分销商·西南联盟", "rep": 44},
	{"name": "并购·解锁", "rep": 45},
	{"name": "代工厂·晶圆封测", "rep": 55},
	{"name": "分销商·全国卖场", "rep": 54},
	{"name": "IPO·门槛", "rep": 60},
	{"name": "分销商·全网电商", "rep": 62},
	{"name": "峰会·资格", "rep": 65},
	{"name": "分销商·信创政企", "rep": 70},
	{"name": "广告·灯箱上限", "rep": 89},
	{"name": "广告·巨幕上限", "rep": 92},
	{"name": "广告·飞艇上限", "rep": 95},
]


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		print("[FAIL] " + msg)


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	var routes: Array = [
		{"id": "heir", "seed": 26201},
		{"id": "tsinghua", "seed": 26202},
		{"id": "speculator", "seed": 26203},
	]
	for rt in routes:
		_run_rep_curve(data, String(rt["id"]), int(rt["seed"]))

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _run_rep_curve(data: DataLoader, protag_id: String, seed_v: int) -> void:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "声望审计", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var by_year: Dictionary = {}
	var cross: Dictionary = {}
	var gains: Dictionary = {}
	var cap_turn: int = -1
	var cap95_turn: int = -1
	var rep_curve: Array = []

	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		# bot 主动动作：逐个记录声望增量归因
		var labels: Array = _bot_step_traced(st, data, rng, m)
		for lb in labels:
			_note_gain(gains, String(lb["src"]), int(lb["d"]))
		# 月度结算
		var r0: int = st.reputation
		TurnEngine.advance_month(st, data)
		var d_m: int = st.reputation - r0
		if d_m != 0:
			_note_gain(gains, "月度结算", d_m)

		if cap95_turn < 0 and st.reputation >= 95:
			cap95_turn = st.turn_index
		if cap_turn < 0 and st.reputation >= 100:
			cap_turn = st.turn_index
		for th in THRESHOLDS:
			var key: String = String(th["name"])
			if not cross.has(key) and st.reputation >= int(th["rep"]):
				cross[key] = {"turn": st.turn_index, "date": st.date_string(), "rep": int(th["rep"])}

		var y: int = st.year
		if not by_year.has(y):
			by_year[y] = {"rep_sum": 0, "n": 0, "rep_max": 0, "rep_min": 999}
		var b: Dictionary = by_year[y]
		b["rep_sum"] = int(b["rep_sum"]) + st.reputation
		b["n"] = int(b["n"]) + 1
		b["rep_max"] = maxi(int(b["rep_max"]), st.reputation)
		b["rep_min"] = mini(int(b["rep_min"]), st.reputation)
		if m % 12 == 0:
			rep_curve.append({"date": st.date_string(), "rep": st.reputation})

	var total_m: int = st.turn_index
	print("[REP] %s seed=%d months=%d end=%s bankrupt=%s cap95@turn=%d cap100@turn=%d" % [
		protag_id, seed_v, total_m, st.date_string(), str(st.bankrupt), cap95_turn, cap_turn,
	])
	var dead_m: int = maxi(0, total_m - cap_turn) if cap_turn >= 0 else 0
	print("[REPDEAD] %s 封顶后无意义月数=%d / 总月数=%d (%.0f%%)" % [
		protag_id, dead_m, total_m, 100.0 * float(dead_m) / float(maxi(1, total_m)),
	])

	print("[REPYEAR] %s 年份 平均声望 最低 最高" % protag_id)
	var ys: Array = by_year.keys()
	ys.sort()
	for y in ys:
		var b2: Dictionary = by_year[y]
		var n: int = maxi(1, int(b2["n"]))
		print("[REPYR] %s %d avg=%5.1f min=%3d max=%3d" % [
			protag_id, int(y), float(b2["rep_sum"]) / float(n), int(b2["rep_min"]), int(b2["rep_max"]),
		])

	print("[REPCROSS] %s 门槛解锁时点（按阈值升序）" % protag_id)
	var sorted_th: Array = THRESHOLDS.duplicate()
	sorted_th.sort_custom(func(a, b): return int(a["rep"]) < int(b["rep"]))
	for th in sorted_th:
		var key: String = String(th["name"])
		if cross.has(key):
			var c: Dictionary = cross[key]
			print("[REPC] %s rep>=%-3d %-22s 解锁@%s (turn %d)" % [
				protag_id, int(th["rep"]), key, String(c["date"]), int(c["turn"]),
			])
		else:
			print("[REPC] %s rep>=%-3d %-22s 始终未达成" % [protag_id, int(th["rep"]), key])

	print("[REPSRC] %s 声望增量归因（降序）" % protag_id)
	var srcs: Array = gains.keys()
	srcs.sort_custom(func(a, b): return int(gains[a]) > int(gains[b]))
	for s in srcs:
		print("[REPS] %s %-24s %+d" % [protag_id, String(s), int(gains[s])])

	# 断言：最后 1/3 游戏进程里应当仍有未解锁的声望门槛
	var unlocked_late: int = 0
	for th in THRESHOLDS:
		var key2: String = String(th["name"])
		if cross.has(key2) and int(cross[key2]["turn"]) >= total_m * 2 / 3:
			unlocked_late += 1
	print("[REPLATE] %s 后 1/3 进程才解锁的门槛数=%d / %d" % [protag_id, unlocked_late, THRESHOLDS.size()])
	_assert(unlocked_late >= 3, "Rep Curve %s: at least 3 rep thresholds should still unlock in the final third (got %d)" % [protag_id, unlocked_late])


func _note_gain(gains: Dictionary, src: String, d: int) -> void:
	if d == 0:
		return
	gains[src] = int(gains.get(src, 0)) + d


# 返回本轮各动作的声望增量归因列表
func _bot_step_traced(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int) -> Array:
	var out: Array = []
	out.append(_traced("时代抉择", func(): ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1), st))
	out.append(_traced("还债", func():
		if st.debt > 0 and st.cash > 45000:
			TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000)), st))
	out.append(_traced("招聘", func():
		if st.staff.size() < 4 and st.cash > 12000:
			var cands: Array = TalentSim.available_candidates(st, data)
			if not cands.is_empty():
				TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales"), st))
	for emp in st.staff.duplicate():
		out.append(_traced("加薪", func():
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15), st))
	out.append(_traced("签约代理", func():
		if st.agencies.size() < 2:
			var avail: Array = MarketSim.available_catalog(st, data)
			for p in avail:
				if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.55:
					MarketSim.sign_agency(st, data, int(p["pid"]), 20)
					break, st))
	for od in st.pending_orders.duplicate():
		out.append(_traced("交付订单", func():
			var pk: String = String(od["product_key"])
			if pk.begins_with("ag:"):
				MarketSim.restock_agency(st, int(pk.substr(3)), int(od["qty"]))
			MarketSim.fulfill_order(st, int(od["id"])), st))
	for ag in st.agencies.duplicate():
		out.append(_traced("代理续约补货", func():
			if int(ag["months_left"]) <= 2 and st.cash > 25000:
				MarketSim.renew_agency(st, data, int(ag["pid"]))
			if int(ag["stock"]) < 35 and st.cash > int(ag["cost_price"]) * 60:
				MarketSim.restock_agency(st, int(ag["pid"]), 50), st))
	for op in st.own_products.duplicate():
		out.append(_traced("自研补货", func():
			if int(op["stock"]) < 50 and st.cash > int(op["unit_cost"]) * 120:
				OperationsSim.restock_own_product(st, int(op["id"]), 100), st))
	out.append(_traced("研发立项", func():
		if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash > 90000 and m % 28 == 2:
			var cats: Array = OperationsSim.available_categories(st, data)
			if not cats.is_empty():
				var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
				var dims: Array = pick_c.get("dims", [])
				var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
				OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc), st))
	out.append(_traced("租地标", func():
		if st.owned_sites.size() < 2 and st.cash > 120000:
			EstateSim.lease_landmark(st, data, 0, "store"), st))
	out.append(_traced("买地标", func():
		if st.cash > 650000 and st.owned_sites.size() < 3:
			EstateSim.buy_landmark(st, data, 2, "hq"), st))
	out.append(_traced("股票买卖", func():
		if m == 24 and st.cash > 150000 and not st.stocks.is_empty():
			StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
		if m == 96 and not st.stocks.is_empty() and int(st.stocks[0]["held_shares"]) > 0:
			StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"])), st))
	out.append(_traced("IPO", func():
		if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
			StockSim.execute_ipo(st, data), st))
	out.append(_traced("法务防火墙", func():
		if not st.legal_shield_active and st.cash > 400000:
			RivalrySim.toggle_legal_shield(st), st))
	for lw in st.active_lawsuits.duplicate():
		out.append(_traced("应诉", func(): RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng), st))
	out.append(_traced("NPC事件", func():
		if not st.pending_npc_event.is_empty():
			NpcEventSim.apply_npc_choice(st, 0), st))
	return out


func _traced(src: String, fn: Callable, st: GameState) -> Dictionary:
	var r0: int = st.reputation
	fn.call()
	return {"src": src, "d": st.reputation - r0}
