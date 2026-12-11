extends SceneTree

# 终局评级分布探针（一次性设计验证工具，不计入 CI 断言基线）
# 目的：改评级阈值前先量分布。5 主角 × 多种子 × 43 年，输出总分与 6 个分项。
# 分项口径与 ProgressionSim.evaluate_final_score 一致：
#   净资产(34) + 里程碑(26) + 自研实业(18) + IPO(8) + 声望(8) + 生态(10) = 104 上限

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
	var protags: Array = ["heir", "tsinghua"]
	var seeds: Array = [26201, 26202]
	var rows: Array = []
	var grade_counts: Dictionary = {}
	# 三档 bot 用来验证评级有区分度：
	#   "basic"    只做主业（代理+自研+IPO），不并购不升设施 → 预期 SS，不得 SSS
	#   "full"     额外并购 + 三部门设施满级 → 预期 SSS
	#   "partial"  主业 + 仅升设施、不并购 → 预期落在 SS 与 SSS 之间
	for mode in ["basic", "partial", "full"]:
		for pid in protags:
			for sd in seeds:
				var st: GameState = _run_43_year_route(data, String(pid), int(sd), mode)
				var ev: Dictionary = ProgressionSim.evaluate_final_score(st, data)
				var nw: int = st.net_worth(data)
				var rank_info: Dictionary = RivalAiSim.company_rankings(st, data)
				var rank_n: int = maxi(2, int(rank_info.get("total", 2)))
				var player_rank: int = clampi(int(rank_info.get("player_rank", rank_n)), 1, rank_n)
				var nw_s: int = mini(20, int(round(log(maxf(10000.0, float(maxi(10000, nw)))) / log(10.0) * 2.5))) + int(round(14.0 * float(rank_n - player_rank) / float(rank_n - 1)))
				var ms_s: int = ProgressionSim.milestone_score(st.achieved_milestones.size())
				var own_s: int = int(ev.get("own_score", 0))
				var ipo_s: int = 8 if st.ipo_completed else 0
				var rep_s: int = mini(8, int(round(float(st.reputation) * 0.08)))
				var fac_sum: int = EstateSim.facility_level(st, "lab") + EstateSim.facility_level(st, "sales") + EstateSim.facility_level(st, "mgmt")
				var eco_s: int = mini(10, st.ma_deals_done * 3 + mini(4, fac_sum / 2) + mini(3, st.annual_awards.size() / 2) + (1 if st.total_oem_profit >= 100000 else 0))
				var g: String = String(ev.get("grade", "?"))
				grade_counts[g] = int(grade_counts.get(g, 0)) + 1
				rows.append({
					"mode": mode, "pid": pid, "seed": sd, "score": int(ev.get("score", 0)), "grade": g,
					"nw": nw_s, "ms": ms_s, "own": own_s, "ipo": ipo_s, "rep": rep_s, "eco": eco_s,
					"milestones": st.achieved_milestones.size(), "own_prod": maxi(st.own_products.size(), st.total_own_products_launched),
					"bankrupt": st.bankrupt, "completed": st.completed_43_years, "date": st.date_string(),
					"ma": st.ma_deals_done, "fac": fac_sum, "awards": st.annual_awards.size(),
					"rep_raw": st.reputation, "ipo_done": st.ipo_completed,
				})

	# 明细：每个分项都要看，饱和可能来自任一项
	for r in rows:
		print("[GRADE] %-7s %-11s seed=%d score=%3d %-3s | nw=%2d ms=%2d own=%2d ipo=%d rep=%d eco=%2d | ms=%2d/16 prod=%2d ma=%d fac=%d aw=%d bank=%s end=%s" % [
			String(r["mode"]), String(r["pid"]), int(r["seed"]), int(r["score"]), String(r["grade"]),
			int(r["nw"]), int(r["ms"]), int(r["own"]), int(r["ipo"]), int(r["rep"]), int(r["eco"]),
			int(r["milestones"]), int(r["own_prod"]), int(r["ma"]), int(r["fac"]), int(r["awards"]),
			str(r["bankrupt"]), String(r["date"]),
		])

	# 分布统计
	var scores: Array = []
	for r in rows:
		scores.append(int(r["score"]))
	scores.sort()
	var n: int = scores.size()
	var sum: int = 0
	for s in scores:
		sum += int(s)
	var mean: float = float(sum) / float(maxi(1, n))
	var p50: int = int(scores[n / 2]) if n > 0 else 0
	var p90: int = int(scores[mini(n - 1, int(float(n) * 0.9))]) if n > 0 else 0
	print("[DIST] runs=%d min=%d p50=%d p90=%d max=%d mean=%.1f" % [n, int(scores[0]) if n > 0 else 0, p50, p90, int(scores[n - 1]) if n > 0 else 0, mean])
	var gk: Array = grade_counts.keys()
	gk.sort()
	var dist_txt: String = ""
	for k in gk:
		dist_txt += "%s=%d " % [String(k), int(grade_counts[k])]
	print("[GRADE_DIST] " + dist_txt)

	# 各分项均值（找饱和来源）
	var names: Array = ["nw", "ms", "own", "ipo", "rep", "eco"]
	for nm in names:
		var s2: int = 0
		var mx: int = 0
		for r in rows:
			s2 += int(r[nm])
			mx = maxi(mx, int(r[nm]))
		print("[PART] %-4s mean=%.2f max=%d" % [String(nm), float(s2) / float(maxi(1, n)), mx])

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _run_43_year_route(data: DataLoader, protag_id: String, seed_v: int, mode: String = "basic") -> GameState:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "评级分布", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		if not st.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
		if st.debt > 0:
			var pay_buf: int = 35000
			if mode == "full":
				var est_pay: int = 0
				for s_e in st.staff:
					est_pay += int((s_e as Dictionary).get("monthly_salary", 600))
				pay_buf = maxi(35000, est_pay * 6)
			if st.cash > pay_buf + 10000:
				TurnEngine.repay_debt(st, mini(st.debt, st.cash - pay_buf))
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
			# partial / full 都升设施；只有 full 才做并购（并购是 eco 分项里最重的一块）
			for dept in ["lab", "sales", "mgmt"]:
				var fcost: int = EstateSim.facility_upgrade_cost(st, dept)
				if fcost > 0 and st.cash > fcost * 3:
					EstateSim.upgrade_office_facility(st, dept)
		if mode == "full":
			# 全力玩家：把 eco 分项（并购 3/笔 + 设施 + 峰会荣誉）也拉满，测分数真实上限
			if st.ma_deals_done < 8 and RivalrySim.can_acquire_rivals(st) and st.cash > 3000000:
				for rv in RivalAiSim.active_rivals(st):
					if st.ma_deals_done >= 8 or st.cash < 3000000:
						break
					var pv: Dictionary = RivalrySim.ma_buyout_preview(st, data, int(rv["id"]))
					if bool(pv.get("ok", false)) and int(pv.get("buyout_price", 999999999)) < st.cash * 0.45:
						RivalrySim.acquire_rival(st, data, int(rv["id"]), st.ipo_completed)
						break
		TurnEngine.advance_month(st, data)
	return st
