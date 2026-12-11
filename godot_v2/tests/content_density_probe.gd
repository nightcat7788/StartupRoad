extends SceneTree

# 内容密度审计探针（一次性设计验证工具，不计入 CI 断言基线）
# 目的：声望改造后门槛铺开到 2026.09，需验证内容池能否支撑后期节奏。
# 回答三个问题：
#   Q1 静态密度：时代事件/人才/公司/股票/品类/地标 按年代分桶，后期是否断档
#   Q2 动态对齐：bot 实跑 43 年，逐月记录「声望门槛已解锁但同期无新内容」的饥饿月数
#   Q3 断档定位：给出后期内容最稀薄的年代段，供补充内容时定位

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		print("[FAIL] " + msg)


# 声望门槛清单（与 reputation_curve_probe 保持一致）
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

# 分桶边界：按 5 年一段，末段 2021–2026
const BUCKETS: Array = [
	[1984, 1989], [1990, 1994], [1995, 1999], [2000, 2004],
	[2005, 2009], [2010, 2014], [2015, 2019], [2020, 2026],
]


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")

	_run_static_density(data)
	_run_catalog_density(data)

	var routes: Array = [
		{"id": "heir", "seed": 26201},
		{"id": "tsinghua", "seed": 26202},
		{"id": "speculator", "seed": 26203},
	]
	for rt in routes:
		_run_dynamic_alignment(data, String(rt["id"]), int(rt["seed"]))

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


# ============ Q1 静态密度 ============
func _bucket_of(year: int) -> String:
	for b in BUCKETS:
		if year >= int(b[0]) and year <= int(b[1]):
			return "%d-%d" % [int(b[0]), int(b[1])]
	return "其他"


func _run_static_density(data: DataLoader) -> void:
	# 各类内容的年代字段
	var ev_years: Array = []
	for e in data.era_events:
		ev_years.append(int(e.get("year", 1984)))
	var tal_years: Array = []
	for t in data.talents:
		tal_years.append(int(t.get("appear_year", 1984)))
	var comp_years: Array = []
	for c in data.companies:
		comp_years.append(int(c.get("found_year", 1984)))
	var stk_years: Array = []
	for s in data.stocks:
		stk_years.append(int(s.get("list_year", 1990)))
	# 品类 unlock_month → 年份（1984 起步）
	var cat_years: Array = []
	for cat in data.categories:
		cat_years.append(1984 + int(cat.get("unlock_month", 0)) / 12)
	# 地标 open_year
	var lm_years: Array = []
	for lm in data.landmarks:
		lm_years.append(int(lm.get("open_year", 1984)))

	var series: Array = [
		{"name": "时代事件", "years": ev_years},
		{"name": "人才", "years": tal_years},
		{"name": "友商公司", "years": comp_years},
		{"name": "上市股票", "years": stk_years},
		{"name": "可研品类", "years": cat_years},
		{"name": "地标", "years": lm_years},
	]

	print("[STATIC] 内容按年代分桶（静态数据，源自 data/*.json）")
	var header: String = "[STATHEAD] %-10s" % "年代"
	for s in series:
		header += "%10s" % String(s["name"])
	header += "%10s" % "合计"
	print(header)

	var bucket_totals: Dictionary = {}
	for b in BUCKETS:
		var key: String = "%d-%d" % [int(b[0]), int(b[1])]
		bucket_totals[key] = 0

	for b in BUCKETS:
		var key: String = "%d-%d" % [int(b[0]), int(b[1])]
		var row: String = "[STATROW] %-10s" % key
		var row_total: int = 0
		for s in series:
			var cnt: int = 0
			for y in s["years"]:
				if int(y) >= int(b[0]) and int(y) <= int(b[1]):
					cnt += 1
			row += "%10d" % cnt
			row_total += cnt
		bucket_totals[key] = row_total
		print(row + "%10d" % row_total)

	# 后期断档判定：2015+ 三段（2015-2019 / 2020-2026）合计占比
	var late_cnt: int = int(bucket_totals.get("2015-2019", 0)) + int(bucket_totals.get("2020-2026", 0))
	var all_cnt: int = 0
	for k in bucket_totals.keys():
		all_cnt += int(bucket_totals[k])
	var late_pct: float = 100.0 * float(late_cnt) / float(maxi(1, all_cnt))
	print("[STATLATE] 后期(2015-2026)内容占比 = %d / %d = %.1f%%" % [late_cnt, all_cnt, late_pct])
	print("[STATLATE] 后期占游戏时长 12/43 年 = 27.9%% → 密度比 = %.2f" % (late_pct / 27.9))

	# 断言：后期内容占比不应低于时长占比的 60%（即密度比 ≥ 0.6）
	_assert(late_pct / 27.9 >= 0.6, "后期内容密度比 %.2f < 0.6，后期可能断档" % (late_pct / 27.9))

	# 最稀薄段定位
	var min_key: String = ""
	var min_v: int = 999999
	for b in BUCKETS:
		var key2: String = "%d-%d" % [int(b[0]), int(b[1])]
		var v: int = int(bucket_totals.get(key2, 0))
		if v < min_v:
			min_v = v
			min_key = key2
	print("[STATMIN] 内容最稀薄年代段 = %s（合计 %d）" % [min_key, min_v])

	# 逐类后期分布，便于定位该补哪一类
	for s in series:
		var late: int = 0
		for y in s["years"]:
			if int(y) >= 2015:
				late += 1
		var total: int = (s["years"] as Array).size()
		print("[STATSER] %-10s 后期=%-4d / 总=%-4d (%.1f%%)" % [
			String(s["name"]), late, total, 100.0 * float(late) / float(maxi(1, total)),
		])


# ============ 代理商品逐年深度 ============
func _run_catalog_density(data: DataLoader) -> void:
	var cat_unlock: Dictionary = {}
	for cat in data.categories:
		cat_unlock[int(cat.get("id", -1))] = int(cat.get("unlock_month", 0))
	for p in data.catalog_products:
		var cid: int = int(p.get("category_id", -1))
		if int(p.get("pid", -1)) >= 187:
			_assert(int(p.get("release_month", 0)) > int(cat_unlock.get(cid, 0)), "E3 代理品 %s 上架月必须晚于品类解锁月" % String(p.get("code", p.get("pid", "?"))))
		_assert(int(p.get("retire_month", 0)) > int(p.get("release_month", 0)), "代理品 %s 退市月必须晚于上架月" % String(p.get("code", p.get("pid", "?"))))
	var final_count: int = 0
	var final_cats: Dictionary = {}
	for yr in range(1984, 2027):
		var turn: int = (yr - 1984) * 12
		var count: int = 0
		var cats: Dictionary = {}
		for p in data.catalog_products:
			if int(p.get("release_month", 0)) <= turn and int(p.get("retire_month", 9999)) > turn:
				count += 1
				cats[int(p.get("category_id", -1))] = true
		if yr == 2026:
			final_count = count
			final_cats = cats.duplicate()
		if yr % 4 == 0 or yr == 2026:
			print("[CATALOG] %d 在售=%d 品类=%d" % [yr, count, cats.size()])
	print("[CATALOG_FINAL] 2026 在售=%d / 品类=%d（E3 目标 37 / 17）" % [final_count, final_cats.size()])
	_assert(final_count >= 30, "2026 在售代理品不足 30 款：%d" % final_count)
	_assert(final_cats.size() >= 14, "2026 在售代理品类不足 14：%d" % final_cats.size())
	_assert(final_count == 37 and final_cats.size() == 17, "E3 精确目标应为 37 款 / 17 品类，实测 %d / %d" % [final_count, final_cats.size()])


# ============ Q2/Q3 动态对齐 ============
func _run_dynamic_alignment(data: DataLoader, protag_id: String, seed_v: int) -> void:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "内容密度审计", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123

	# 每月「新增可用内容」计数：人才候选变化 / 时代事件 / 新品类 / 新地标 / 新股
	var prev_tal_ids: Dictionary = {}
	var prev_cat_n: int = 0
	var prev_lm_n: int = 0
	var prev_stk_n: int = 0
	var prev_ev_turn: int = -1
	var content_by_year: Dictionary = {}
	var hunger_by_year: Dictionary = {}
	var cross: Dictionary = {}

	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		_bot_step(st, data, rng, m)
		TurnEngine.advance_month(st, data)

		# 门槛穿越记录
		for th in THRESHOLDS:
			var key: String = String(th["name"])
			if not cross.has(key) and st.reputation >= int(th["rep"]):
				cross[key] = {"turn": st.turn_index, "date": st.date_string()}

		# 本月新增内容
		var new_content: int = 0
		var cands: Array = TalentSim.available_candidates(st, data)
		for c in cands:
			var cid: int = int(c.get("id", -1))
			if not prev_tal_ids.has(cid):
				prev_tal_ids[cid] = true
				new_content += 1
		var cat_n: int = OperationsSim.available_categories(st, data).size()
		if cat_n > prev_cat_n:
			new_content += cat_n - prev_cat_n
		prev_cat_n = cat_n
		var lm_n: int = 0
		for lm in data.landmarks:
			if int(lm.get("open_year", 1984)) <= st.year:
				lm_n += 1
		if lm_n > prev_lm_n:
			new_content += lm_n - prev_lm_n
		prev_lm_n = lm_n
		var stk_n: int = st.stocks.size()
		if stk_n > prev_stk_n:
			new_content += stk_n - prev_stk_n
		prev_stk_n = stk_n
		if not st.pending_era_event.is_empty():
			new_content += 1

		var y: int = st.year
		if not content_by_year.has(y):
			content_by_year[y] = 0
			hunger_by_year[y] = 0
		content_by_year[y] = int(content_by_year[y]) + new_content
		# 饥饿月：有门槛已解锁（存在未穿越的门槛已全过）且本月无新内容
		if new_content == 0:
			hunger_by_year[y] = int(hunger_by_year[y]) + 1

	var total_m: int = st.turn_index
	print("[DYN] %s seed=%d months=%d end=%s bankrupt=%s rep=%d" % [
		protag_id, seed_v, total_m, st.date_string(), str(st.bankrupt), st.reputation,
	])

	# 门槛解锁时点
	var keys: Array = cross.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		return int(cross[a]["turn"]) < int(cross[b]["turn"]))
	for k in keys:
		print("[DYNTH] %s %-22s 解锁于 %s (turn %d)" % [
			protag_id, k, String(cross[k]["date"]), int(cross[k]["turn"]),
		])

	# 后期内容与饥饿统计
	var late_content: int = 0
	var late_hunger: int = 0
	var late_months: int = 0
	var all_content: int = 0
	var all_hunger: int = 0
	var ys: Array = content_by_year.keys()
	ys.sort()
	print("[DYNYEAR] %s 年份 新增内容 饥饿月(无新内容)" % protag_id)
	for y in ys:
		var c: int = int(content_by_year[y])
		var h: int = int(hunger_by_year[y])
		all_content += c
		all_hunger += h
		if int(y) >= 2015:
			late_content += c
			late_hunger += h
			late_months += 12
		print("[DYNYR] %s %d content=%-4d hunger=%-3d" % [protag_id, int(y), c, h])

	print("[DYNLATE] %s 后期(2015+) 新增内容=%d 饥饿月=%d/%d (%.0f%%) 月均内容=%.2f" % [
		protag_id, late_content, late_hunger, late_months,
		100.0 * float(late_hunger) / float(maxi(1, late_months)),
		float(late_content) / float(maxi(1, late_months)),
	])
	print("[DYNALL] %s 全程 新增内容=%d 饥饿月=%d/%d (%.0f%%) 月均内容=%.2f" % [
		protag_id, all_content, all_hunger, total_m,
		100.0 * float(all_hunger) / float(maxi(1, total_m)),
		float(all_content) / float(maxi(1, total_m)),
	])

	# 断言：后期月均内容不应低于全程均值的 60%
	var late_avg: float = float(late_content) / float(maxi(1, late_months))
	var all_avg: float = float(all_content) / float(maxi(1, total_m))
	_assert(late_avg >= all_avg * 0.6,
		"%s 后期月均内容 %.2f < 全程 %.2f 的 60%%，后期内容断档" % [protag_id, late_avg, all_avg])


# ============ bot（复用 reputation_curve_probe 的动作集，不追踪声望）============
func _bot_step(st: GameState, data: DataLoader, rng: RandomNumberGenerator, m: int) -> void:
	if not st.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
	if st.debt > 0 and st.cash > 45000:
		TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))
	if st.staff.size() < 4 and st.cash > 12000:
		var cands: Array = TalentSim.available_candidates(st, data)
		if not cands.is_empty():
			TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales")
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
	for ag in st.agencies.duplicate():
		if int(ag["months_left"]) <= 2 and st.cash > 25000:
			MarketSim.renew_agency(st, data, int(ag["pid"]))
		if int(ag["stock"]) < 35 and st.cash > int(ag["cost_price"]) * 60:
			MarketSim.restock_agency(st, int(ag["pid"]), 50)
	for op in st.own_products.duplicate():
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
	if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
		StockSim.execute_ipo(st, data)
