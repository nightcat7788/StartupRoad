extends SceneTree

# 三流派路线分化门禁探针（Phase A · A2）
# 3 流派 bot（实业自持 / 极客标准 / 资本并购）× 2 种子（同种子对比）：
#   1. 同种子终局净资产 max/min >= 1.35
#   2. 同种子终局称号 3/3 各不相同
#   3. 全员评级 >= A（读取 ProgressionSim.evaluate_final_score + grade_rank_index），且 0 破产
#   4. 至少 1 条未上市路线 >= S（验证实业独立自持替代路径）
#   5. 极客线 own_rd >= 15 且持标 >= 1

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


static func _breakdown_map(ev: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for item in (ev.get("breakdown", []) as Array):
		var d: Dictionary = item as Dictionary
		out[String(d.get("id", ""))] = int(d.get("score", 0))
	return out


func _init() -> void:
	print("=== ZGC V2 Route Divergence Probe (3 Doctrines x 2 Seeds) ===")
	var data: DataLoader = DataLoader.load_all("res://data")
	var seeds: Array = [26501, 26502]
	var specs: Array = [
		{"pid": "speculator", "doc": "industrial", "label": "实业自持"},
		{"pid": "tsinghua", "doc": "tech", "label": "极客标准"},
		{"pid": "comeback", "doc": "capital", "label": "资本并购"},
	]
	var rank_a: int = ProgressionSim.grade_rank_index("A")
	var rank_s: int = ProgressionSim.grade_rank_index("S")

	for sd_v in seeds:
		var sd: int = int(sd_v)
		var nws: Array[int] = []
		var tags: Dictionary = {}
		var unlisted_s_cnt: int = 0
		for sp_v in specs:
			var sp: Dictionary = sp_v as Dictionary
			var pid: String = String(sp["pid"])
			var doc: String = String(sp["doc"])
			var lbl: String = String(sp["label"])
			var st: GameState = _run_doctrine_bot(data, pid, sd, doc)
			var ev: Dictionary = ProgressionSim.evaluate_final_score(st, data)
			var bd: Dictionary = _breakdown_map(ev)
			var nw: int = int(ev.get("net_worth", 0))
			var sc: int = int(ev.get("score", 0))
			var gr: String = String(ev.get("grade", "D"))
			var tag: String = String(ev.get("archetype_tag", ""))
			var own_rd: int = int(bd.get("own_rd", 0))
			nws.append(nw)
			tags[tag] = true
			if (not st.ipo_completed) and ProgressionSim.grade_rank_index(gr) >= rank_s:
				unlisted_s_cnt += 1
			print("[DIV seed=%d %-4s] doc=%-10s NW=%-8s Score=%3d(%-3s) own_rd=%2d ipo=%-5s self_hold=%-5s std=%d ma=%d tag=%s" % [
				sd, lbl, st.doctrine, ThemeFactory.fmt_compact_money(nw), sc, gr, own_rd,
				str(st.ipo_completed), str(bool(ev.get("ind_self_hold", false))),
				st.standards_held.size(), st.ma_deals_done, tag
			])
			_assert((not st.bankrupt) and st.completed_43_years, "Seed %d %s: 0 bankrupt and completes 43y" % [sd, lbl])
			_assert(ProgressionSim.grade_rank_index(gr) >= rank_a, "Seed %d %s: grade >= A (got %s, score=%d)" % [sd, lbl, gr, sc])
			_assert(st.doctrine == doc, "Seed %d %s: locked doctrine == %s (got %s)" % [sd, lbl, doc, st.doctrine])
			if doc == "tech":
				_assert(own_rd >= 15, "Seed %d tech: own_rd >= 15 (got %d)" % [sd, own_rd])
				_assert(st.standards_held.size() >= 1, "Seed %d tech: standards_held >= 1 (got %d)" % [sd, st.standards_held.size()])

		nws.sort()
		var ratio: float = float(nws[nws.size() - 1]) / float(maxi(1, nws[0]))
		print("[DIV_SUMMARY seed=%d] NW_min=%s NW_max=%s ratio=%.2fx tags=%d/3 unlisted_>=S=%d" % [
			sd, ThemeFactory.fmt_compact_money(nws[0]), ThemeFactory.fmt_compact_money(nws[nws.size() - 1]),
			ratio, tags.size(), unlisted_s_cnt
		])
		_assert(ratio >= 1.35, "Seed %d: terminal net worth max/min >= 1.35 (got %.2fx)" % [sd, ratio])
		_assert(tags.size() == 3, "Seed %d: 3/3 distinct archetype tags (got %d: %s)" % [sd, tags.size(), str(tags.keys())])
		_assert(unlisted_s_cnt >= 1, "Seed %d: at least 1 unlisted route reaches >= S (got %d)" % [sd, unlisted_s_cnt])

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _run_doctrine_bot(data: DataLoader, protag_id: String, seed_v: int, doc_plan: String) -> GameState:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "分化测试_" + doc_plan, seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		if not st.pending_era_event.is_empty():
			var ev_id: String = String(st.pending_era_event.get("id", ""))
			var n_idx: int = int(st.pending_era_event.get("neutral_idx", -1))
			var pick_i: int = n_idx if n_idx >= 0 else (0 if st.cash > 250000 else 1)
			if ev_id == "hl_1993_corp":
				pick_i = 0 if doc_plan == "industrial" else (1 if doc_plan == "capital" else 2)
			elif ev_id.begins_with("std_") and doc_plan == "tech":
				pick_i = 1 if st.cash > 600000 else 2
			elif ev_id.begins_with("cliff_") and doc_plan == "tech":
				pick_i = 1
			elif ev_id.begins_with("winter_") and doc_plan == "capital":
				pick_i = 1
			var res_ev: Dictionary = ProgressionSim.apply_era_choice(st, pick_i, data)
			if not bool(res_ev.get("ok", false)):
				ProgressionSim.apply_era_choice(st, maxi(0, n_idx), data)
		if st.debt > 0 and st.cash > 45000:
			TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))
		var staff_cap: int = 6 if doc_plan == "tech" else 5
		if st.staff.size() < staff_cap and st.cash > 12000:
			var cands: Array = TalentSim.available_candidates(st, data)
			if not cands.is_empty():
				var want_room: String = "lab" if (doc_plan == "tech" or st.staff.size() % 2 == 0) else "sales"
				TalentSim.hire_talent(st, data, int(cands[0]["id"]), want_room)
		for emp in st.staff:
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15)
		var ag_target: int = 5 if doc_plan == "industrial" else 2
		if st.agencies.size() < ag_target:
			var avail: Array = MarketSim.available_catalog(st, data)
			for p in avail:
				if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.45:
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
			if doc_plan == "tech" and not bool(op.get("packaging_upgraded", false)) and st.cash > 120000:
				OperationsSim.upgrade_product_packaging(st, int(op["id"]))
		var rd_interval: int = 20 if doc_plan == "tech" else 28
		var rd_cap: int = 16 if doc_plan == "tech" else 12
		if st.active_projects.is_empty() and st.own_products.size() < rd_cap and st.cash > 90000 and m % rd_interval == 2:
			var cats: Array = OperationsSim.available_categories(st, data)
			if not cats.is_empty():
				var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
				if doc_plan == "tech":
					var pref_cid: int = 0 if st.year < 2000 else (17 if st.year < 2008 else (18 if st.year < 2016 else 19))
					for cd_c in cats:
						if int((cd_c as Dictionary).get("id", -1)) == pref_cid:
							pick_c = cd_c as Dictionary
							break
				var next_v: int = int(st.category_max_version.get(str(int(pick_c["id"])), 0)) + 1
				var foc: Array = OperationsSim.recommended_focus_for_category(pick_c, OperationsSim.focus_budget_for_version(next_v), next_v)
				OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
		if doc_plan == "industrial":
			var store_cnt_i: int = 0
			var fac_cnt_i: int = 0
			for si in st.owned_sites:
				var rl_i: String = String((si as Dictionary).get("role", ""))
				if rl_i == "store":
					store_cnt_i += 1
				elif rl_i == "factory":
					fac_cnt_i += 1
			if store_cnt_i < 3 and st.cash > 150000:
				for sl_id in [0, 6, 18]:
					if EstateSim.lease_landmark(st, data, sl_id, "store").get("ok", false):
						break
			if fac_cnt_i < 1 and st.year >= 1986 and st.cash > 250000:
				if not bool(EstateSim.buy_landmark(st, data, 2, "factory").get("ok", false)):
					EstateSim.lease_landmark(st, data, 2, "factory")
			if st.cash > 3500000 and st.owned_sites.size() < 6:
				EstateSim.buy_landmark(st, data, 13, "factory")
			for oem_c in st.oem_contracts.duplicate():
				if String((oem_c as Dictionary).get("status", "")) == "available":
					FactorySim.accept_oem_contract(st, int((oem_c as Dictionary).get("id", -1)))
					break
		else:
			if st.owned_sites.size() < 2 and st.cash > 120000:
				EstateSim.lease_landmark(st, data, 0, "store")
			if st.cash > 650000 and st.owned_sites.size() < 3:
				EstateSim.buy_landmark(st, data, 2, "hq")
		if doc_plan == "tech":
			var lab_cost: int = EstateSim.facility_upgrade_cost(st, "lab")
			if lab_cost > 0 and st.cash > lab_cost * 3:
				EstateSim.upgrade_office_facility(st, "lab")
			if m % 12 == 0 and st.year >= 1995 and st.cash > 200000:
				for rv_f in RivalAiSim.active_rivals(st):
					if int((rv_f as Dictionary).get("relation", 0)) < 15:
						RivalrySim.befriend_rival(st, int((rv_f as Dictionary).get("id", -1)))
						break
		if doc_plan == "capital":
			if m == 24 and st.cash > 150000:
				StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
			if m == 96 and int(st.stocks[0]["held_shares"]) > 0:
				StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"]))
			if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
				StockSim.execute_ipo(st, data)
			if st.ma_deals_done < 3 and RivalrySim.can_acquire_rivals(st) and st.cash > 2500000:
				for rv_m in RivalAiSim.active_rivals(st):
					var rvid_m: int = int((rv_m as Dictionary).get("id", -1))
					var pv_m: Dictionary = RivalrySim.ma_buyout_preview(st, data, rvid_m)
					if bool(pv_m.get("ok", false)) and int(pv_m.get("buyout_price", 999999999)) < st.cash * 0.45:
						RivalrySim.acquire_rival(st, data, rvid_m, st.ipo_completed)
						break
		elif doc_plan == "tech":
			if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
				StockSim.execute_ipo(st, data)
		if not st.legal_shield_active and st.cash > 400000:
			RivalrySim.toggle_legal_shield(st)
		for lw in st.active_lawsuits.duplicate():
			RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
		TurnEngine.advance_month(st, data)
	return st
