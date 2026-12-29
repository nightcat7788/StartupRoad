extends SceneTree

# 终局评级分布探针（设计校准与回归验证工具）
# 目的：在 20 局 43 年长跑（5 档 bot × 2 主角 × 2 种子）上实测终局总分、各维明细与 2010→2026 爬坡增量。
# 2026-12-29 起纳入 run_all_tests.ps1 的 CI 基线：阈值与公式脱钩时红线会被直接拦下。
# 分项口径直接从 ProgressionSim.evaluate_final_score(st, data)["breakdown"] 读取，杜绝探针公式漂移：
#   净资产(34) + 里程碑(26) + 自研实业(18) + IPO(8) + 声望(8) + 生态(10) = 104 上限

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		print("[FAIL] " + msg)


static func _breakdown_map(ev: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var bd_arr: Array = ev.get("breakdown", [])
	for item in bd_arr:
		var d: Dictionary = item as Dictionary
		out[String(d.get("id", ""))] = int(d.get("score", 0))
	return out


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	var protags: Array = ["heir", "tsinghua"]
	var seeds: Array = [26201, 26202]
	var rows: Array = []
	var grade_counts: Dictionary = {}
	# 五档 bot 用来验证评级全谱区分度（含消极经营失败/低档防保底 A）：
	#   "passive"  消极经营者（低频单代理、极少自研、不 IPO、不升设施、不扩张）→ 预期稳落 B / C / D（绝不混进 A/S）
	#   "casual"   普通经营者（代理+适度自研+基础扩张，不 IPO/不升设施/不并购/不出海）→ 预期稳落 A
	#   "basic"    主业经营者（代理+自研+IPO，不升设施不并购不出海）→ 预期稳落 S
	#   "partial"  进阶经营者（主业 + 升设施 + 2 栋自有物业，不并购/不出海）→ 预期稳落 SS
	#   "full"     顶配操盘手（并购 + 设施满级 + 后期开放生态 + 全球出海）→ 预期稳落 SSS（且不饱和到 104）
	for mode in ["passive", "casual", "basic", "partial", "full"]:
		for pid in protags:
			for sd in seeds:
				var run_res: Dictionary = _run_43_year_route(data, String(pid), int(sd), String(mode))
				var st: GameState = run_res["state"] as GameState
				var ev: Dictionary = ProgressionSim.evaluate_final_score(st, data)
				var ev_2010: Dictionary = run_res.get("ev_2010", {}) as Dictionary
				var bd: Dictionary = _breakdown_map(ev)
				var nw_s: int = int(bd.get("net_worth", 0))
				var ms_s: int = int(bd.get("milestones", 0))
				var own_s: int = int(bd.get("own_rd", 0))
				var ipo_s: int = int(bd.get("ipo", 0))
				var rep_s: int = int(bd.get("reputation", 0))
				var eco_s: int = int(bd.get("ecosystem", 0))
				var hold_s: int = int(bd.get("estate_hold", 0))
				var bd_sum: int = nw_s + ms_s + own_s + ipo_s + rep_s + hold_s + eco_s
				var score_v: int = int(ev.get("score", 0))
				var raw_score_v: int = int(ev.get("raw_score", 0))
				_assert(bd_sum == raw_score_v, "breakdown sum == raw_score for %s/%s/%d (%d vs %d)" % [mode, pid, sd, bd_sum, raw_score_v])
				if not st.bankrupt:
					_assert(bd_sum == score_v, "breakdown sum == score for %s/%s/%d (%d vs %d)" % [mode, pid, sd, bd_sum, score_v])
				var rank_info: Dictionary = RivalAiSim.company_rankings(st, data)
				var rank_n: int = maxi(2, int(rank_info.get("total", 2)))
				var player_rank: int = clampi(int(rank_info.get("player_rank", rank_n)), 1, rank_n)
				var fac_sum: int = EstateSim.facility_level(st, "lab") + EstateSim.facility_level(st, "sales") + EstateSim.facility_level(st, "mgmt")
				var g: String = String(ev.get("grade", "?"))
				var bd_2010: Dictionary = _breakdown_map(ev_2010)
				var sc_2010: int = int(ev_2010.get("score", 0))
				var nw_2010: int = int(ev_2010.get("net_worth", 0))
				var own_2010: int = int(ev_2010.get("own_score", 0))
				var nw_abs_2010: int = int(ev_2010.get("nw_absolute", 0))
				var nw_rk_2010: int = int(ev_2010.get("nw_rank", 0))
				var prem_2010: int = int(ev_2010.get("premium_products", 0))
				var own_h_2010: int = int(ev_2010.get("own_products", 0))
				grade_counts[g] = int(grade_counts.get(g, 0)) + 1
				rows.append({
					"mode": mode, "pid": pid, "seed": sd, "score": score_v, "grade": g,
					"nw": nw_s, "nw_abs": int(ev.get("nw_absolute", 0)), "nw_rk": int(ev.get("nw_rank", 0)),
					"nw_raw": int(ev.get("net_worth", 0)), "rank": player_rank, "rank_n": rank_n,
					"ms": ms_s, "own": own_s, "ipo": ipo_s, "rep": rep_s, "eco": eco_s,
					"milestones": st.achieved_milestones.size(),
					"own_prod": st.self_developed_product_count(),
					"prem": st.total_premium_products,
					"protag_done": st.protag_goal_done,
					"bankrupt": st.bankrupt, "completed": st.completed_43_years, "date": st.date_string(),
					"ma": st.ma_deals_done, "fac": fac_sum, "awards": st.annual_awards.size(),
					"hold": hold_s, "towers": int(ev.get("owned_towers", 0)),
					"eco_lv": st.ecosystem_level, "ov_cnt": st.overseas_markets.size(),
					"pillars": int(ev.get("sss_pillars_met", 0)), "pillars_need": int(ev.get("sss_pillars_need", 2)),
					"rep_raw": st.reputation, "ipo_done": st.ipo_completed,
					"score_2010": sc_2010, "delta_10_26": score_v - sc_2010,
					"nw_2010": nw_2010, "nw_abs_2010": nw_abs_2010, "nw_rk_2010": nw_rk_2010,
					"own_2010": own_2010, "own_h_2010": own_h_2010, "prem_2010": prem_2010,
					"ms_2010": int(bd_2010.get("milestones", 0)), "ipo_2010": int(bd_2010.get("ipo", 0)),
					"rep_2010": int(bd_2010.get("reputation", 0)), "eco_2010": int(bd_2010.get("ecosystem", 0)),
				})

	# 明细：每个分项与 2010→2026 爬坡增量
	for r in rows:
		print("[GRADE] %-7s %-8s seed=%d score=%3d %-3s (2010=%2d d=+%2d) | nw=%2d(%2d+%2d rk=%d/%d %s) ms=%2d own=%2d(h=%2d p=%2d) ipo=%d rep=%d eco=%2d(pg=%s) | ma=%d fac=%2d elv=%d ov=%d pil=%d/%d hold=%d tw=%d" % [
			String(r["mode"]), String(r["pid"]), int(r["seed"]), int(r["score"]), String(r["grade"]),
			int(r["score_2010"]), int(r["delta_10_26"]),
			int(r["nw"]), int(r["nw_abs"]), int(r["nw_rk"]), int(r["rank"]), int(r["rank_n"]),
			ThemeFactory.fmt_compact_money(int(r["nw_raw"])),
			int(r["ms"]), int(r["own"]), int(r["own_prod"]), int(r["prem"]),
			int(r["ipo"]), int(r["rep"]), int(r["eco"]), "Y" if bool(r["protag_done"]) else "N",
			int(r["ma"]), int(r["fac"]), int(r["eco_lv"]), int(r["ov_cnt"]), int(r["pillars"]), int(r["pillars_need"]),
			int(r.get("hold", 0)), int(r.get("towers", 0)),
		])
		print("        [2010] nw=%s(%2d+%2d) ms=%2d own=%2d(h=%2d p=%2d) ipo=%d rep=%d eco=%2d" % [
			ThemeFactory.fmt_compact_money(int(r["nw_2010"])),
			int(r["nw_abs_2010"]), int(r["nw_rk_2010"]),
			int(r["ms_2010"]), int(r["own_2010"]), int(r["own_h_2010"]), int(r["prem_2010"]),
			int(r["ipo_2010"]), int(r["rep_2010"]), int(r["eco_2010"]),
		])

	# 分布统计与 2010→2026 增量统计
	var scores: Array = []
	var deltas: Array = []
	var mode_scores: Dictionary = {"passive": [], "casual": [], "basic": [], "partial": [], "full": []}
	for r in rows:
		var m_s: String = String(r["mode"])
		scores.append(int(r["score"]))
		if m_s != "passive":
			deltas.append(int(r["delta_10_26"]))
		(mode_scores[m_s] as Array).append(int(r["score"]))
	scores.sort()
	deltas.sort()
	var n: int = scores.size()
	var dn: int = deltas.size()
	var sum: int = 0
	for s in scores:
		sum += int(s)
	var d_sum: int = 0
	for d in deltas:
		d_sum += int(d)
	var mean: float = float(sum) / float(maxi(1, n))
	var d_mean: float = float(d_sum) / float(maxi(1, dn))
	var p50: int = int(scores[n / 2]) if n > 0 else 0
	var p90: int = int(scores[mini(n - 1, int(float(n) * 0.9))]) if n > 0 else 0
	print("[DIST] runs=%d min=%d p50=%d p90=%d max=%d mean=%.1f" % [n, int(scores[0]) if n > 0 else 0, p50, p90, int(scores[n - 1]) if n > 0 else 0, mean])
	print("[CLIMB_2010_2026] active_runs=%d min=+%d p50=+%d max=+%d mean=+%.2f" % [
		dn,
		int(deltas[0]) if dn > 0 else 0,
		int(deltas[dn / 2]) if dn > 0 else 0,
		int(deltas[dn - 1]) if dn > 0 else 0,
		d_mean,
	])
	for m_key in ["passive", "casual", "basic", "partial", "full"]:
		var arr: Array = mode_scores[m_key] as Array
		arr.sort()
		print("[MODE] %-7s range=%d..%d scores=%s" % [String(m_key), int(arr[0]), int(arr[arr.size() - 1]), str(arr)])
	var expected_grade: Dictionary = {"casual": "A", "basic": "S", "partial": "SS", "full": "SSS"}
	for r in rows:
		var m_r: String = String(r["mode"])
		var got_g: String = String(r["grade"])
		var sc_r: int = int(r["score"])
		var d_r: int = int(r["delta_10_26"])
		if m_r == "passive":
			_assert(got_g in ["B", "C", "D"], "passive tier falls into B/C/D (never A/S+) for %s/%d: got %s (score=%d bankrupt=%s)" % [String(r["pid"]), int(r["seed"]), got_g, sc_r, str(bool(r["bankrupt"]))])
		else:
			var want_g: String = String(expected_grade[m_r])
			_assert(got_g == want_g, "tier grade match %s/%s/%d: want %s got %s (score=%d)" % [m_r, String(r["pid"]), int(r["seed"]), want_g, got_g, sc_r])
			_assert(d_r >= 1, "2010->2026 positive climb for %s/%s/%d (delta=+%d)" % [m_r, String(r["pid"]), int(r["seed"]), d_r])
		_assert(sc_r < ProgressionSim.SCORE_MAX, "no score saturation for %s/%s/%d (score=%d)" % [m_r, String(r["pid"]), int(r["seed"]), sc_r])
		if m_r == "full":
			_assert(int(r["pillars"]) >= int(r["pillars_need"]), "full tier satisfies SSS empire dual pillars (%d/%d)" % [int(r["pillars"]), int(r["pillars_need"])])
	_assert(d_mean >= 5.0, "2010->2026 mean climb >= +5.0 (got mean=+%.2f)" % d_mean)
	var passive_arr: Array = mode_scores["passive"] as Array
	var casual_arr: Array = mode_scores["casual"] as Array
	var basic_arr: Array = mode_scores["basic"] as Array
	var partial_arr: Array = mode_scores["partial"] as Array
	var full_arr: Array = mode_scores["full"] as Array
	var gap_pc: int = int(casual_arr[0]) - int(passive_arr[passive_arr.size() - 1])
	var gap_cb: int = int(basic_arr[0]) - int(casual_arr[casual_arr.size() - 1])
	var gap_bp: int = int(partial_arr[0]) - int(basic_arr[basic_arr.size() - 1])
	var gap_pf: int = int(full_arr[0]) - int(partial_arr[partial_arr.size() - 1])
	_assert(gap_pc >= 3, "zero crossing & min gap >= 3: casual_min(%d) - passive_max(%d) = %d" % [int(casual_arr[0]), int(passive_arr[passive_arr.size() - 1]), gap_pc])
	_assert(gap_cb >= 3, "zero crossing & min gap >= 3: basic_min(%d) - casual_max(%d) = %d" % [int(basic_arr[0]), int(casual_arr[casual_arr.size() - 1]), gap_cb])
	_assert(gap_bp >= 3, "zero crossing & min gap >= 3: partial_min(%d) - basic_max(%d) = %d" % [int(partial_arr[0]), int(basic_arr[basic_arr.size() - 1]), gap_bp])
	_assert(gap_pf >= 3, "zero crossing & min gap >= 3: full_min(%d) - partial_max(%d) = %d" % [int(full_arr[0]), int(partial_arr[partial_arr.size() - 1]), gap_pf])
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


func _run_43_year_route(data: DataLoader, protag_id: String, seed_v: int, mode: String = "basic") -> Dictionary:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "评级分布", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	var ev_2010: Dictionary = {}
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		if not st.pending_era_event.is_empty():
			var n_idx: int = int(st.pending_era_event.get("neutral_idx", -1))
			var pick_ev_idx: int = n_idx if n_idx >= 0 else (0 if st.cash > 250000 else 1)
			var res_ev: Dictionary = ProgressionSim.apply_era_choice(st, pick_ev_idx, data)
			if not bool(res_ev.get("ok", false)):
				ProgressionSim.apply_era_choice(st, 0, data)
		if st.debt > 0:
			var pay_buf: int = 35000
			if mode == "full":
				var est_pay: int = 0
				for s_e in st.staff:
					est_pay += int((s_e as Dictionary).get("monthly_salary", 600))
				pay_buf = maxi(35000, est_pay * 6)
			if st.cash > pay_buf + 10000:
				TurnEngine.repay_debt(st, mini(st.debt, st.cash - pay_buf))
		if mode == "passive":
			# 消极经营 bot：仅低频单代理、极少自研（最多 1 款）、不 IPO、不升设施、不扩张物业、不炒股
			if st.staff.size() < 1 and st.cash > 20000 and m % 6 == 0:
				var cands_p: Array = TalentSim.available_candidates(st, data)
				if not cands_p.is_empty():
					TalentSim.hire_talent(st, data, int(cands_p[0]["id"]), "sales")
			if st.agencies.is_empty() and m % 6 == 0:
				var avail_p: Array = MarketSim.available_catalog(st, data)
				for p_pa in avail_p:
					if not bool(p_pa["is_signed"]) and int(p_pa["sign_fee"]) + int(p_pa["cost_price"]) * 15 < st.cash * 0.45:
						MarketSim.sign_agency(st, data, int(p_pa["pid"]), 15)
						break
			for ag_p in st.agencies:
				if int(ag_p["months_left"]) <= 1 and st.cash > 35000 and m % 3 == 0:
					MarketSim.renew_agency(st, data, int(ag_p["pid"]))
				if int(ag_p["stock"]) < 10 and st.cash > int(ag_p["cost_price"]) * 35 and m % 4 == 0:
					MarketSim.restock_agency(st, int(ag_p["pid"]), 20)
			if st.active_projects.is_empty() and st.self_developed_product_count() < 1 and st.year >= 1990 and st.cash > 160000 and m % 36 == 0:
				var cats_p: Array = OperationsSim.available_categories(st, data)
				if not cats_p.is_empty():
					OperationsSim.start_project(st, data, int(cats_p[0]["id"]), "", [4, 3, 3])
			for lw_p in st.active_lawsuits.duplicate():
				RivalrySim.resolve_lawsuit(st, int(lw_p["id"]), "settle", rng)
			TurnEngine.advance_month(st, data)
			if ev_2010.is_empty() and st.year == 2010 and st.month == 12:
				ev_2010 = ProgressionSim.evaluate_final_score(st, data)
			continue
		var staff_cap: int = 3 if mode == "casual" else 4
		if st.staff.size() < staff_cap and st.cash > 12000:
			var cands: Array = TalentSim.available_candidates(st, data)
			if not cands.is_empty():
				TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales")
		for emp in st.staff:
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15)
		var ag_cap: int = 1 if mode == "casual" else 2
		if st.agencies.size() < ag_cap:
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
		var rd_cadence: int = 44 if mode == "casual" else 28
		var rd_cap: int = 11 if mode == "casual" else 12
		if st.active_projects.is_empty() and st.own_products.size() < rd_cap and st.cash > 90000 and m % rd_cadence == 2:
			var cats: Array = OperationsSim.available_categories(st, data)
			if not cats.is_empty():
				var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
				var dims: Array = pick_c.get("dims", [])
				var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
				OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
		if st.owned_sites.size() < 2 and st.cash > 120000:
			EstateSim.lease_landmark(st, data, 0, "store")
		if mode == "casual":
			if st.year >= 2012 and st.cash > 3000000 and st.owned_sites.size() < 3:
				EstateSim.buy_landmark(st, data, 2, "hq")
		elif st.cash > 650000 and st.owned_sites.size() < 3:
			EstateSim.buy_landmark(st, data, 2, "hq")
		if m == 24 and st.cash > 150000 and not st.stocks.is_empty():
			StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
		if m == 96 and not st.stocks.is_empty() and int(st.stocks[0]["held_shares"]) > 0:
			StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"]))
		if mode != "casual" and not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
			StockSim.execute_ipo(st, data)
		if not st.legal_shield_active and st.cash > 400000:
			RivalrySim.toggle_legal_shield(st)
		for lw in st.active_lawsuits.duplicate():
			RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
		if mode == "partial" or mode == "full":
			# partial / full 代表中阶以上扩张：升满三部门设施，并补全至 2 栋自有物业（确保地产类主角目标可正常达成）
			var owned_cnt_p: int = 0
			for s_p in st.owned_sites:
				if String((s_p as Dictionary).get("mode", "")) == "owned":
					owned_cnt_p += 1
			if owned_cnt_p < 2 and st.cash > 2500000:
				EstateSim.buy_landmark(st, data, 3, "lab")
			for dept in ["lab", "sales", "mgmt"]:
				var fcost: int = EstateSim.facility_upgrade_cost(st, dept)
				if fcost > 0 and st.cash > fcost * 3:
					EstateSim.upgrade_office_facility(st, dept)
		if mode == "full":
			# 顶配操盘手：理性并购 + 后期开放平台生态(2014+) + 全球化出海远征(2016+)
			if st.ma_deals_done < 3 and RivalrySim.can_acquire_rivals(st) and st.cash > 3000000:
				for rv in RivalAiSim.active_rivals(st):
					if st.ma_deals_done >= 3 or st.cash < 3000000:
						break
					var pv: Dictionary = RivalrySim.ma_buyout_preview(st, data, int(rv["id"]))
					if bool(pv.get("ok", false)) and int(pv.get("buyout_price", 999999999)) < st.cash * 0.45:
						RivalrySim.acquire_rival(st, data, int(rv["id"]), st.ipo_completed)
						break
			if st.year >= 2014:
				var eco_inf: Dictionary = IndustrySim.ecosystem_upgrade_info(st, data)
				if bool(eco_inf.get("can_upgrade", false)) and int(eco_inf.get("next_cost", 999999999)) < st.cash * 0.25:
					IndustrySim.upgrade_ecosystem(st, data)
			if st.year >= 2016:
				for ov_it in IndustrySim.overseas_market_info(st, data):
					var ov_d: Dictionary = ov_it as Dictionary
					if bool(ov_d.get("can_expand", false)) and int(ov_d.get("cost", 999999999)) < st.cash * 0.25:
						IndustrySim.expand_overseas_market(st, data, String(ov_d["id"]))
						break
		TurnEngine.advance_month(st, data)
		if ev_2010.is_empty() and st.year == 2010 and st.month == 12:
			ev_2010 = ProgressionSim.evaluate_final_score(st, data)
	return {"state": st, "ev_2010": ev_2010}
