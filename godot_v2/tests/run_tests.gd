extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _test_p2_mentorship_and_talents(data: DataLoader) -> void:
	# 1. 老员工退休传帮带（指定徒弟额外 +3、传奇元老留永久底蕴、荣誉留档与坏链清理）
	var stm: GameState = TurnEngine.create_new_game(data, "speculator", "传承测试", 9601)
	var leg_m: Dictionary = {}
	for t_v in data.talents:
		if bool((t_v as Dictionary).get("legendary", false)):
			leg_m = (t_v as Dictionary).duplicate(true)
			break
	if not leg_m.is_empty():
		leg_m["id"] = 8801
		leg_m["room"] = "lab"
		leg_m["age"] = 61
		leg_m["tech_skill"] = 90
		leg_m["loyalty"] = 90
		var app: Dictionary = {"id": 8802, "name": "接班新锐", "room": "lab", "role": "software", "age": 26, "tech_skill": 60, "biz_skill": 50, "loyalty": 70, "monthly_salary": 600, "legendary": false}
		stm.staff.append(leg_m)
		stm.staff.append(app)
		var bind_r: Dictionary = TalentSim.designate_successor(stm, 8801, 8802)
		_assert(bool(bind_r["ok"]) and int(stm.mentor_links.get("8801", -1)) == 8802, "P2 Mentorship: age 60+ binds same-room successor")
		var rd_pre: float = stm.rd_bonus
		stm.month = 1
		stm.turn_index = 12
		stm.year = 1985
		var ret_ev: Array = []
		TalentSim.settle_monthly_loyalty(stm, RandomNumberGenerator.new(), ret_ev)
		_assert(stm.retired_legacy.size() == 1 and stm.rd_bonus > rd_pre, "P2 Mentorship: legend retirement records legacy and grants permanent rd_bonus")
		var app_after: Dictionary = stm.staff[0] as Dictionary
		_assert(int(app_after.get("tech_skill", 0)) == 70 and not stm.mentor_links.has("8801"), "P2 Mentorship: manual apprentice gains +10 skill and link clears")
		var rel_m: GameState = GameState.from_dict(JSON.parse_string(JSON.stringify(stm.to_dict())))
		_assert(rel_m.retired_legacy.size() == 1, "P2 Mentorship: retired_legacy survives JSON round-trip")

	# 2. 五位创始人改规则级专属天赋
	var st_heir: GameState = TurnEngine.create_new_game(data, "heir", "传承", 9602, 1, "2010")
	st_heir.year = 2014
	var ov_heir: Array = IndustrySim.overseas_market_info(st_heir, data)
	_assert(int((ov_heir[0] as Dictionary).get("unlock_year", 2016)) == 2014, "P2 Talent heir: overseas unlocks 2 years earlier")
	var st_spec: GameState = TurnEngine.create_new_game(data, "speculator", "商海", 9603)
	var st_ts: GameState = TurnEngine.create_new_game(data, "tsinghua", "高校", 9604)
	_assert(EstateSim.max_agency_slots(st_spec) == EstateSim.max_agency_slots(st_ts) + 2, "P2 Talent speculator: +2 agency slots")
	_assert(EstateSim.max_rd_projects(st_ts) == EstateSim.max_rd_projects(st_spec) + 1, "P2 Talent tsinghua: +1 free parallel R&D slot")
	var st_res: GameState = TurnEngine.create_new_game(data, "researcher", "院所", 9605)
	_assert(int(OperationsSim.predecessor_preview(st_res, 0).get("focus_budget", 10)) == 11, "P2 Talent researcher: V1 focus budget +1")
	_assert(int(RivalrySim.estimate_lawsuit_outcome(st_res, 100000).get("lawyer_fee", 1)) == 0, "P2 Talent researcher: lawsuit lawyer fee free")
	var st_cb: GameState = TurnEngine.create_new_game(data, "comeback", "老商海", 9606)
	_assert(TalentSim.effective_poach_min_rep(st_cb) <= TalentSim.effective_poach_min_rep(st_ts) - 12, "P2 Talent comeback: poach min rep reduced by 12")
	st_cb.cash = -9999999
	st_cb.debt = 0
	st_cb.turn_index = 24
	st_cb.year = 1986
	st_cb.month = 3
	TurnEngine.advance_month(st_cb, data)
	_assert(not st_cb.bankrupt and bool(st_cb.story_flags.get("comeback_grace_used", false)) and st_cb.cash > 0, "P2 Talent comeback: crisis grace rescues first insolvency once")


func _test_p1_exec_wonders_scenario(data: DataLoader) -> void:
	# 1. 1995—2010 黄金年代短剧本
	var st15: GameState = TurnEngine.create_new_game(data, "speculator", "黄金测试", 9501, 1, "1995")
	_assert(st15.start_year == 1995 and st15.year == 1995 and TurnEngine.scenario_end_year(st15) == 2010, "P1 Scenario: 1995 starts at 1995 and ends at 2010")
	_assert(st15.staff.size() == 2 and st15.own_products.size() == 1, "P1 Scenario: 1995 seeds 2 starter staff and 1 V1 product")
	st15.year = 2010
	st15.month = 12
	st15.turn_index = (2010 - 1984) * 12 + 11
	st15.cash = 5000000
	var ev15: Array = []
	TurnEngine._advance_calendar(st15, data, RandomNumberGenerator.new(), ev15)
	_assert(st15.completed_43_years and st15.year == 2010 and st15.month == 12, "P1 Scenario: 1995 completes cleanly at 2010-12")
	_assert(not ProfileStore.is_full_43_year_completion(st15), "P1 Scenario: short 1995 run does not grant full 1984-2026 history achievement")

	# 2. L3 三大产业奇观 + 评级加分 + 存档往返
	var stw: GameState = TurnEngine.create_new_game(data, "heir", "奇观测试", 9502, 1, "2010")
	stw.year = 2022
	stw.reputation = 90
	stw.cash = 1000000000
	var score_pre: int = int(ProgressionSim.evaluate_final_score(stw, data).get("score", 0))
	var r1: Dictionary = IndustrySim.build_wonder(stw, data, "chip_fab")
	var r2: Dictionary = IndustrySim.build_wonder(stw, data, "ai_compute")
	var r3: Dictionary = IndustrySim.build_wonder(stw, data, "global_hq")
	var r_dup: Dictionary = IndustrySim.build_wonder(stw, data, "chip_fab")
	_assert(bool(r1["ok"]) and bool(r2["ok"]) and bool(r3["ok"]) and not bool(r_dup["ok"]), "P1 Wonders: all 3 build once and reject duplicate")
	_assert(is_equal_approx(IndustrySim.wonder_hw_discount(stw), 0.10) and is_equal_approx(IndustrySim.wonder_rd_speed_bonus(stw), 0.15) and is_equal_approx(IndustrySim.wonder_demand_bonus(stw), 0.10), "P1 Wonders: passive bonuses active")
	var score_post: int = int(ProgressionSim.evaluate_final_score(stw, data).get("score", 0))
	_assert(score_post >= score_pre, "P1 Wonders: built wonders boost final score")
	var rel_w: GameState = GameState.from_dict(JSON.parse_string(JSON.stringify(stw.to_dict())))
	_assert(rel_w.wonders_built.size() == 3, "P1 Wonders: wonders_built survives JSON save/load")

	# 3. 高管早会简报（空态不扰民 + 在任可执行 + 单月防重）
	var stb: GameState = TurnEngine.create_new_game(data, "speculator", "早会测试", 9503)
	_assert(not ExecBriefSim.has_any_executive(stb) and not ExecBriefSim.has_pending_brief(stb, data), "P1 ExecBrief: vacant cabinet has no pending brief")
	var leg: Dictionary = {}
	for t_v in data.talents:
		if bool((t_v as Dictionary).get("legendary", false)):
			leg = (t_v as Dictionary).duplicate(true)
			break
	if not leg.is_empty():
		leg["room"] = "lab"
		leg["loyalty"] = 85
		stb.staff.append(leg)
		TalentSim.appoint_executive(stb, int(leg["id"]), "cto")
		stb.cash = 500000
		_assert(ExecBriefSim.has_any_executive(stb) and ExecBriefSim.has_pending_brief(stb, data), "P1 ExecBrief: appointed CTO triggers pending brief")
		var b_res: Dictionary = ExecBriefSim.execute_brief(stb, data, "cto")
		var b_dup: Dictionary = ExecBriefSim.execute_brief(stb, data, "cto")
		_assert(bool(b_res["ok"]) and not bool(b_dup["ok"]) and not ExecBriefSim.has_pending_brief(stb, data), "P1 ExecBrief: executes once per month and clears pending")


func _test_p0_nemesis_and_launch_gamble(data: DataLoader) -> void:
	# 1. 动态核心宿敌锁定、性格确定性、存档往返与反超递补
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "宿敌测试", 9021)
	var nems: Array = RivalAiSim.get_nemeses(st, data)
	_assert(nems.size() == 3, "P0 Nemesis: initializes 3 dynamic core nemeses at game start (got %d)" % nems.size())
	var first_nem: Dictionary = nems[0] as Dictionary
	var nid0: int = int(first_nem.get("id", -1))
	var arch0: Dictionary = first_nem.get("archetype", {}) as Dictionary
	_assert(RivalAiSim.is_nemesis(st, nid0) and String(arch0.get("key", "")) in ["price_butcher", "patent_sniper", "capital_hunter"], "P0 Nemesis: deterministic archetype assigned")
	var reloaded: GameState = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	_assert(reloaded.nemesis_ids.size() == 3 and RivalAiSim.is_nemesis(reloaded, nid0), "P0 Nemesis: nemesis_ids survive JSON save/load")
	# 模拟净资产 2× 反超触发宿敌落幕与递补
	st.turn_index = 24
	st.cash = 12000000
	var rep_before: float = st.reputation
	var shift_evs: Array = []
	RivalAiSim.refresh_nemeses(st, data, shift_evs)
	_assert(st.defeated_nemesis_ids.has(str(nid0)) and st.reputation > rep_before and st.nemesis_ids.size() == 3 and not shift_evs.is_empty(), "P0 Nemesis: 2x net-worth overtake defeats nemesis, awards rep, and promotes replacements")

	# 2. 首销定位二选一（锁定防重选 + 价格调整 + 旗舰声望）与三档发布会博弈（破圈 vs 翻车）
	var st2: GameState = TurnEngine.create_new_game(data, "tsinghua", "发布测试", 9022)
	st2.cash = 500000
	st2.own_products.append({
		"id": 901, "name": "龙腾汉字 V1", "category_id": 0, "kind": "software",
		"weighted_score": 84, "bug_risk": 6, "base_price": 1000, "sell_price": 1000,
		"unit_cost": 120, "stock": 100, "awareness": 45.0, "last_launch_promo_turn": -99,
	})
	st2.own_products.append({
		"id": 902, "name": "草台测试版 V1", "category_id": 0, "kind": "software",
		"weighted_score": 62, "bug_risk": 22, "base_price": 1000, "sell_price": 1000,
		"unit_cost": 120, "stock": 100, "awareness": 50.0, "last_launch_promo_turn": -99,
	})
	var rep_fl_pre: float = st2.reputation
	var r_st1: Dictionary = MarketSim.set_own_product_launch_stance(st2, 901, "flagship")
	var r_st1_dup: Dictionary = MarketSim.set_own_product_launch_stance(st2, 901, "value")
	_assert(bool(r_st1.get("ok", false)) and int(st2.own_products[0]["base_price"]) == 1160 and st2.reputation > rep_fl_pre and not bool(r_st1_dup.get("ok", true)), "P0 Stance: flagship locks 1.16x price, grants rep, and blocks re-selection")
	var r_st2: Dictionary = MarketSim.set_own_product_launch_stance(st2, 902, "value")
	_assert(bool(r_st2.get("ok", false)) and int(st2.own_products[1]["base_price"]) == 880, "P0 Stance: value locks 0.88x price")
	var r_viral: Dictionary = MarketSim.run_product_launch_event(st2, data, 901, null, 2)
	_assert(bool(r_viral.get("ok", false)) and String(r_viral.get("outcome", "")) == "viral" and is_equal_approx(float(st2.own_products[0]["awareness"]), 100.0) and is_equal_approx(float(st2.own_products[0]["launch_hype_boost"]), 0.32), "P0 Launch Gamble: high score + low bug_risk tier 2 triggers viral blockbuster")
	var r_back: Dictionary = MarketSim.run_product_launch_event(st2, data, 902, null, 2)
	_assert(bool(r_back.get("ok", false)) and String(r_back.get("outcome", "")) == "backfire" and float(st2.own_products[1]["awareness"]) < 40.0 and float(st2.own_products[1]["launch_hype_boost"]) < 0.0, "P0 Launch Gamble: high bug_risk tier 2 triggers PR backfire")


func _test_restock_cycle(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "speculator", "库存周转", 9271)
	st.cash = 5000000
	var ag := {"pid": 1, "name": "热销品", "cost_price": 500, "stock": 0, "stock_cost": 0, "last_month_sold": 120, "months_left": 12}
	st.agencies = [ag]
	MarketSim._run_auto_restock_if_enabled(st, [], data)
	_assert(st.cash == 5000000 and MarketSim.stockout_hints(st, data).has("ag:1"), "Manual mode never spends automatically")
	st.set_auto_ops_mode(1)
	_assert(MarketSim.stockout_hints(st, data).is_empty(), "No manual stock warning for a funded automatic order")
	_assert(GuideSteps.steps(st, data)[3]["label"] != "补充缺货", "Guide does not ask for automatic purchases")
	var brief := {}
	ExecBriefSim._fill_coo_brief(brief, st, data)
	_assert(brief["kind"] != "coo_restock", "COO does not request a duplicate purchase for managed stock")
	var events := []
	var sold := 0
	for month in 12:
		MarketSim._run_auto_restock_if_enabled(st, events, data)
		var units := mini(120, int(ag["stock"]))
		GameState.consume_stock_cost(ag, true, units)
		sold += units
	_assert(sold == 1440 and events.size() == 6, "Hot agency covers twelve months with six automatic purchases")
	ag["stock"] = 0
	ag["stock_cost"] = 0
	var reserve := MarketSim._auto_ops_safe_reserve(st, data)
	st.cash = reserve
	_assert(MarketSim.stockout_hints(st, data).has("ag:1"), "Blocked purchases still raise a warning")
	st.cash += MarketSim.agency_restock_cost(st, ag, 100)
	MarketSim._run_auto_restock_if_enabled(st, [], data)
	_assert(int(ag["stock"]) == 100 and st.cash == reserve, "Partial purchase hits the large discount without spending reserves")
	ag["months_left"] = 1
	_assert(int(MarketSim.bulk_restock_plan(st)["items"][0]["qty"]) == 20, "Only cover remaining sales before expiry")
	ag["retired"] = true
	ag["stock"] = 0
	st.cash = 5000000
	st.own_products = [{"id": 1, "name": "软件", "kind": "software", "stock": 0, "unit_cost": 50, "last_month_sold": 200}]
	MarketSim.execute_bulk_restock(st)
	_assert(int(st.own_products[0]["stock"]) == 600 and MarketSim.stockout_hints(st, data).is_empty(), "One batch covers hot software and ignores retired agencies")
	st.own_products.clear()
	st.staff.clear()
	for i in 4:
		st.own_products.append({"id": i, "name": "主机", "kind": "hardware", "stock": 0, "unit_cost": 50, "last_month_sold": 10 + i})
	st.outsource_used_this_month = int(OperationsSim.outsource_limits(st)["monthly_cap"]) - 1
	var items: Array = MarketSim.bulk_restock_plan(st, true, data)["items"]
	_assert(items.size() == 1 and int(items[0]["id"]) != 0 and int(items[0]["qty"]) == 1, "Unmanaged products cannot reserve outsourced capacity")


func _test_supply_policy(data: DataLoader) -> void:
	var base := TurnEngine.create_new_game(data, "speculator", "经营调度", 8848)
	base.cash = 5000000
	MarketSim.sign_agency(base, data, 58, 25)
	var ag: Dictionary = base.agencies[0]
	ag.stock = 0
	ag.stock_cost = 0
	ag.last_month_sold = 10
	base.set_auto_ops_mode(2)
	var od := {"id": 77, "product_key": "ag:58", "product_name": ag.name, "client_name": "客户", "qty": 50, "unit_price": 1500, "expires_in": 1}
	for protect in [true, false]:
		base.protect_retail = protect
		var st := GameState.from_dict(base.to_dict())
		st.pending_orders = [od.duplicate()]
		TurnEngine.advance_month(st, data)
		_assert(st.protect_retail == protect and st.last_auto_ops_report.orders_count == 1, "Sales policy persists and fulfills profitable order")
		_assert((int(st.agencies[0].last_month_sold) > 0) == protect, "Retail reserve can be explicitly released for orders")
	var risk := GameState.from_dict(base.to_dict())
	risk.cash = 3500
	risk.set_auto_ops_mode(3)
	risk.agencies[0].months_left = 1
	TurnEngine.advance_month(risk, data)
	_assert(risk.cash == 1300 and risk.last_auto_ops_report.renew_count == 0, "Renewal cannot spend rent")
	var sunset := GameState.from_dict(base.to_dict())
	sunset.turn_index = 47
	sunset.year = 1987
	sunset.month = 12
	sunset.set_auto_ops_mode(3)
	sunset.agencies[0].months_left = 2
	TurnEngine.advance_month(sunset, data)
	_assert(sunset.last_auto_ops_report.renew_count == 0, "No automatic renewal in final catalog month")
	ag.months_left = 2
	ag.last_month_sold = 0
	_assert(MarketSim.bulk_restock_plan(base, true, data).items[0].qty == 20, "Do not treat empty shelves as zero demand")
	ag.months_left = 12
	ag.last_month_sold = 40
	MarketSim.sign_agency(base, data, 59, 25)
	var other: Dictionary = base.agencies[1]
	other.stock = 0
	other.stock_cost = 0
	other.last_month_sold = 10
	var need_one_month: int = 40 * int(ag.get("cost_price", 1000)) + 10 * int(other.get("cost_price", 300))
	for reverse in [true, false]:
		var limited := GameState.from_dict(base.to_dict())
		if reverse: limited.agencies.reverse()
		limited.cash = MarketSim._auto_ops_safe_reserve(limited, data) + need_one_month
		MarketSim._run_auto_restock_if_enabled(limited, [], data)
		_assert(MarketSim._find_product_by_key(limited, "ag:58").stock == 40 and MarketSim._find_product_by_key(limited, "ag:59").stock == 10, "One month of both goods before surplus, independent of shelf order")
	for pid in [61, 63]:
		MarketSim.sign_agency(base, data, pid, 25)
	var last: Dictionary = base.agencies.back()
	_assert(MarketSim.toggle_managed_priority(base, last).ok, "Player can pin a low-volume product")
	var restored := GameState.from_dict(base.to_dict())
	var cov := MarketSim.auto_ops_coverage(restored)
	_assert(cov["keys"].has("ag:63") and cov.managed_count == 3, "Pinned slot survives load and respects cap")
	base.agencies = [ag]
	ag.stock = 40
	ag.stock_cost = 40000
	od.qty = 6
	od.unit_price = 991
	base.pending_orders = [od]
	MarketSim._run_auto_orders_if_enabled(base, [], data)
	_assert(base.pending_orders.size() == 1 and ag.stock == 40, "Ordinary negative-margin orders require a manual decision")
	var staff := {"id": 2222, "name": "总监", "monthly_salary": 350, "loyalty": 50, "room": "lab", "tech_skill": 80, "biz_skill": 70}
	base.staff = [staff]
	base.executives["cto"] = staff.id
	var preview := TalentSim.stabilization_preview(base, base.staff)
	var payroll := TalentSim.total_monthly_payroll(base)
	var result := TalentSim.stabilize_low_loyalty_staff(base)
	_assert(result.add_payroll == 116 and preview.delta == result.add_payroll and TalentSim.total_monthly_payroll(base) - payroll == result.add_payroll, "Stabilization includes minimum raise and executive stipend")


func _test_product_reviews(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "首测", 3610, 1, "2000")
	st.cash = 50000000
	st.office_facilities["lab"] = 3
	st.rd_tech_platforms = ["cjk_kernel", "gui_sdk"]
	st.rd_bonus = 0.5
	for i in 6:
		st.staff.append({"id": 6000 + i, "name": "工程师", "role": "software", "room": "lab",
			"tech_skill": 97, "loyalty": 90, "monthly_salary": 2000})
	var focus := OperationsSim.recommended_focus_for_category(data.categories_by_id[0], 10, 1)
	var normal := OperationsSim.project_launch_forecast(st, data, 0, focus, 6000)
	var funded := OperationsSim.project_launch_forecast(st, data, 0, focus, 6000, 2, 2)
	_assert(normal.mid_score < funded.mid_score and funded.mid_score < 98, "Elite labs retain headroom and a meaningful budget choice")
	var proj := {"id": 50, "name": "首发", "category_id": 0, "version": 1, "kind": "software", "lead_talent_id": 6000,
		"budget_tier": 2, "rd_route": 2, "focus": focus, "work_pace": 0, "progress": 85,
		"extra_funded": true, "bug_risk": 0, "qa_quality_bonus": 2}
	var rng := RandomNumberGenerator.new()
	var scores := {}
	var first := {}
	for i in 32:
		rng.seed = 700 + i
		var result := OperationsSim._finalize_product(st, data, proj, 97, 6, rng)
		scores[result.weighted_score] = true
		if i == 0:
			first = result
	_assert(scores.size() >= 3, "Top team and investment no longer flatten every launch to 99")
	rng.seed = 700
	var rushed := OperationsSim._finalize_product(st, data, proj, 97, 6, rng, true)
	_assert(rushed.weighted_score < first.weighted_score, "Rushing an elite project still costs quality")
	var sample := {"id": 9, "weighted_score": 99, "dim_scores": [99, 99, 99], "bug_risk": 0}
	var perfect := PressReviewStrip.build_press_scores(sample, 2000)
	_assert(perfect.all(func(review): return review.score == 10), "Flawless launch can earn all four tens")
	sample.dim_scores[1] = 77
	sample.bug_risk = 19
	var reviews := PressReviewStrip.build_press_scores(sample, 2000)
	_assert(reviews[0].score == 10 and reviews[1].score < 10 and reviews[3].score < 10, "Weak dimension and bugs affect their own reviewers")
	sample.id = 17
	_assert(PressReviewStrip.build_press_scores(sample, 2000) == reviews, "Press results are independent of product ID")
	for score in [85, 97, 98, 99]:
		sample.weighted_score = score
		var gain := OperationsSim.post_launch_gain(sample, 3)
		_assert(gain == (3 if score == 85 else (1 if score == 97 else 0)), "Post-launch gain preserves old scores and reserves perfect scores for launch")


func _test_late_market(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "渠道轮换", 7120, 1, "2000")
	st.turn_index += 72
	st.year = 2006
	var top := {"id": 301, "name": "甲", "cash": 20000000, "style": "扩张型"}
	var tech := {"id": 302, "name": "乙", "cash": 15000000, "style": "研发型"}
	var flagship := {"id": 77, "name": "工具", "rival_id": 302, "category_id": 0, "price": 1200,
		"quality": 94, "price_ratio": 1.0, "age_months": 2, "total_sold": 150}
	st.rivals = [top, tech]
	st.rival_products = [flagship]
	st.distributors = [{"id": "a", "base_units": 84}]
	var events := []
	RivalAiSim._open_channel_round(st, st.rivals, events)
	var race := st.channel_race
	_assert(int(race.rival_id) == 302 and race.bids.size() == 2 and int(race.bids[0].pid) == 77, "Younger specialist product beats richer agency bidder")
	var before := int(tech.cash)
	var order := RivalAiSim._wholesale_order(st, tech, race.bids[0], 50.0)
	st.rival_products.clear()
	var agent_order := RivalAiSim._wholesale_order(st, tech, race.bids[0], 50.0)
	_assert(order.profit > agent_order.profit and tech.cash == before + order.profit + agent_order.profit, "Retiring the flagship removes its wholesale margin")
	_assert(tech.wholesale_units == 50, "Only completed own-product deliveries count toward warehouse upgrades")
	st.rival_products = [flagship]
	tech.wholesale_units = 3999
	var balance := int(tech.cash)
	var expansion := RivalAiSim._wholesale_order(st, tech, race.bids[0], 100.0)
	_assert(expansion.volume == 100 and expansion.spent > 0 and tech.cash == balance + expansion.profit - expansion.spent, "First warehouse investment is paid for before it earns any bonus")
	var reloaded := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	var next := RivalAiSim._wholesale_order(reloaded, reloaded.rivals[1], reloaded.channel_race.bids[0], 100.0)
	# 2006 年开始回落，一级仓吞吐加成为 7% + 30% × 7/8，100 件可接 133 件。
	_assert(reloaded.year == 2006 and next.warehouse_level == 1 and next.volume == 133 and next.spent == 0, "Paid warehouse capacity applies on next order and survives reload in 2006")
	top.cash = 100
	var tiny := RivalAiSim._wholesale_order(st, top, {}, 10000.0)
	_assert(tiny.volume == 0 and tiny.profit == 0 and top.cash == 100, "No wholesale shipment without working capital")
	top.cash = 20000000
	var ci := {"index": 75, "prod_idx": 85, "brand_idx": 85}
	_assert(RivalAiSim.channel_bid(ci, 0, 0, {"age_months": 5}) == 82 and RivalAiSim.channel_bid(ci, 0, 0, {"age_months": 39}) == 72, "New releases win on technology, aging products lose their advantage")
	_assert(RivalAiSim.channel_bid(ci, 2, 0, {"total_sold": 500}) == 82, "Established products benefit from their install base")
	st.own_products = [{"category_id": 0, "last_month_sold": 200}, {"category_id": 1, "last_month_sold": 110}]
	var open := [{"id": 0}, {"id": 1}]
	_assert(RivalAiSim._contested_category(st, open, {}).id == 0 and RivalAiSim._contested_category(st, open, {0: 1}).id == 1, "Entrants weigh actual demand and existing competition")
	_assert(RivalAiSim._contested_category(st, [{"id": 1}], {1: 2}).is_empty(), "No targeted launch in a saturated or closed category")
	st.rival_products = [flagship]
	var original := RivalAiSim.category_competition_info(st, 0, 80, 1100)
	st.rival_products.append({"id": 78, "rival_id": 301, "category_id": 0, "price": 3500, "quality": 52})
	var crowded := RivalAiSim.category_competition_info(st, 0, 80, 1100)
	_assert(crowded.comp_factor <= original.comp_factor and crowded.share_pct < original.share_pct, "Weak entrants cannot dilute the market leader")
	st.nemesis_ids = [301]
	st.defeated_nemesis_ids = {"301": st.date_string()}
	st.rivals.append_array([{"id": 303, "cash": 12000000}, {"id": 304, "cash": 11000000}])
	st.cash = 3000000
	var rep := st.reputation
	RivalAiSim.refresh_nemeses(st, data, events)
	_assert(not st.nemesis_ids.has(301) and st.nemesis_ids.size() == 3 and st.reputation == rep, "Defeated stand-ins yield to active challengers without another reputation reward")


func _test_channel_race(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "渠道赛", 7100, 1, "2000")
	st.cash = 50000000
	st.turn_index += 16
	var op := {"id": 1, "name": "旗舰", "category_id": 1, "kind": "software", "weighted_score": 96,
		"base_price": 1000, "sell_price": 1250, "unit_cost": 120, "stock": 1000, "awareness": 90.0}
	var value := op.duplicate()
	value.merge({"id": 2, "name": "普及版", "weighted_score": 65, "sell_price": 700}, true)
	st.own_products = [op, value]
	var dist := {"id": "d", "name": "渠道", "total_sold": 350, "last_trade_turn": st.turn_index, "last_month_sold": 120}
	st.distributors = [dist]
	var active := RivalAiSim.active_rivals(st)
	var by_id := {}
	for rv in active:
		by_id[int(rv.id)] = rv
	var events := []
	var race := st.channel_race
	RivalAiSim._settle_channel_race(st, data, active, by_id, events)
	_assert(race.is_empty(), "Channel race uses elapsed months even with a late start")
	st.turn_index += 1
	dist.last_trade_turn = st.turn_index
	dist.total_sold = 349
	RivalAiSim._settle_channel_race(st, data, active, by_id, events)
	_assert(race.is_empty(), "Channel race requires 350 deliveries")
	dist.total_sold = 350
	RivalAiSim._settle_channel_race(st, data, active, by_id, events)
	_assert(not race.is_empty() and race.played == 0 and not race.has("last_profit"), "First qualification announces a round without retroactive losses")
	if race.is_empty():
		return
	var rival: Dictionary = by_id[int(race.rival_id)]
	var initial_cash := int(rival.cash)
	var win_profit := 0
	for i in 3:
		st.turn_index += 1
		dist.last_trade_turn = st.turn_index
		dist.last_month_sold = 1 if i == 1 else 120
		dist.bid_score = 100
		RivalAiSim._settle_channel_race(st, data, active, by_id, events)
		if i == 0:
			win_profit = int(race.last_profit)
			RivalAiSim._settle_channel_race(st, data, active, by_id, events)
			_assert(race.played == 1 and rival.cash == initial_cash + win_profit and win_profit > 0, "Channel orders settle once per month")
		if i == 1:
			_assert(not race.last_won and race.last_profit > win_profit, "One sample cannot win and losing gives the rival more orders")
	_assert(race.titles == 1 and race.focus == 1 and race.defense == 2 and is_equal_approx(RivalAiSim.channel_volume_factor(st), 1.10), "Two wins earn preference and rotate to price competition")
	_assert(st.cash == 50000000, "Channel competition cannot debit player cash")
	var ci := {"index": 70, "value_idx": 80}
	_assert(RivalAiSim.channel_bid(ci, 1, 1) == 84 and RivalAiSim.channel_bid(ci, 1, 2) == 70, "Price bids reflect distributor rebate policy")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7100
	MarketSim._settle_distributors_monthly(st, data, rng, events, 1.0)
	_assert(dist.last_product == "旗舰", "Normal selection keeps sales priority")
	MarketSim.set_channel_priority(st, true)
	MarketSim._settle_distributors_monthly(st, data, rng, events, 1.0)
	_assert(dist.last_product == "普及版", "Bid priority selects a better price bid from actual stock")
	var saved := st.to_dict()
	var loaded := GameState.from_dict(JSON.parse_string(JSON.stringify(saved)))
	_assert(loaded.channel_race.bid_first and loaded.channel_race.titles == 1, "Save roundtrip preserves strategy and titles")
	saved.erase("channel_race")
	_assert(GameState.from_dict(saved).channel_race.is_empty(), "Old saves wait for a qualifying delivery")
	for i in 3:
		st.turn_index += 1
		RivalAiSim._settle_channel_race(st, data, active, by_id, events)
	_assert(race.last_units == 0 and race.streak == 0 and is_equal_approx(RivalAiSim.channel_volume_factor(st), 0.78), "Stale deliveries cannot score, a loss resets defense")
	var outgoing: Dictionary = by_id[int(race.rival_id)]
	var before := int(outgoing.cash)
	st.acquired_rival_ids[str(outgoing.id)] = true
	by_id.erase(int(outgoing.id))
	st.turn_index += 1
	RivalAiSim._settle_channel_race(st, data, RivalAiSim.active_rivals(st), by_id, events)
	_assert(outgoing.cash == before and race.rival_id != outgoing.id and race.factor == 1.0, "Acquisition voids the round and stops payouts")


func _test_business_choices(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "speculator", "经营事件", 3, 1, "2000")
	var rng := RandomNumberGenerator.new()
	rng.seed = 10
	for i in 50:
		if NpcEventSim.try_spawn_business_crisis(st, rng, []): break
	_assert(st.pending_npc_event.get("kind") == "startup_workshop", "Pre-launch company gets a workshop instead of phantom debt")
	var old_cash := st.cash
	var tech := int(st.staff[0].tech_skill)
	NpcEventSim.apply_npc_choice(st, 0)
	_assert(st.cash == old_cash and st.staff[0].tech_skill == mini(100, tech + 2), "Workshop improves skills without spending cash")
	st.own_products = [{"id": 1, "kind": "software", "name": "测试软件"}]
	st.distributors = [{"id": "d", "name": "合作渠道", "last_trade_turn": st.turn_index - 1, "last_month_rev": 10000, "last_product": "测试软件", "last_month_sold": 10}]
	for i in 100:
		st.story_flags.erase("last_crisis_turn")
		st.pending_npc_event = {}
		NpcEventSim.try_spawn_business_crisis(st, rng, [])
		if st.pending_npc_event.get("kind") == "channel_demo": break
	_assert(st.pending_npc_event.get("kind") == "channel_demo", "Actual distributor sales unlock joint promotion")
	if st.pending_npc_event.get("kind") == "channel_demo":
		var free := GameState.from_dict(st.to_dict())
		NpcEventSim.apply_npc_choice(free, 1)
		_assert(free.cash == old_cash, "Feedback option stays free")
		NpcEventSim.apply_npc_choice(st, 0)
		_assert(st.cash == old_cash - 1000 and st.temp_sales_months == 3 and st.temp_sales_boost >= 0.10, "Joint promotion charges stated fee and applies sales boost")
	st.pending_npc_event = {"kind": "crisis_channel_default", "choices": [{"action": "crisis_default_sue", "recover_amount": 33000, "cost": 0}]}
	old_cash = st.cash
	NpcEventSim.apply_npc_choice(st, 0)
	_assert(st.cash == old_cash and st.pending_npc_event.is_empty(), "Legacy unbacked payment events close without cash change")


func _test_salary_requests(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "speculator", "调薪测试", 354)
	st.cash = 5000000
	st.month = 4
	st.turn_index = 3
	var member := {"id": 99203, "name": "研发骨干", "age": 29, "role": "software", "room": "lab", "tech_skill": 92, "biz_skill": 65, "monthly_salary": 350, "mood": 78, "loyalty": 90}
	st.staff = [member]
	st.executives["cto"] = member.id
	TurnEngine.advance_month(st, data)
	_assert(st.cash > 4000000 and st.last_turn_breakdown.payroll > 0, "Payroll: wages charged with ample cash")
	_assert(TalentSim.staff_mood_info(st, member).needs_raise, "Payroll: low base salary can trigger a raise request")
	var locked := member.duplicate(true)
	locked.id = 99204
	locked.last_raise_turn = st.turn_index
	st.staff.append(locked)
	var cash := st.cash
	var payroll := TalentSim.total_monthly_payroll(st)
	var preview := TalentSim.underpaid_staff_summary(st)
	_assert(preview.count == 1 and preview.add_payroll > 0, "Payroll: skip employees already raised this month")
	var menu := TalentPanel._build_team_manage_menu(st, [], Callable())
	var popup := menu.get_popup()
	var label := ""
	for i in popup.item_count:
		if popup.get_item_metadata(i) == "raise_market":
			label = popup.get_item_text(i)
	_assert(label.contains("1 人希望加薪") and label.contains(ThemeFactory.fmt_money(preview.add_payroll)), "Payroll: team menu explains the proposed monthly increase")
	menu.free()
	var result := TalentSim.raise_underpaid_to_market(st)
	_assert(result.ok and result.count == 1 and locked.monthly_salary == 350, "Payroll: grant only eligible requests")
	_assert(TalentSim.total_monthly_payroll(st) - payroll == preview.add_payroll and st.cash == cash, "Payroll: include executive stipend and no immediate extra charge")
	_assert(not TalentSim.raise_underpaid_to_market(st).ok, "Payroll: no duplicate raise")


func _test_review_fixes(data: DataLoader) -> void:
	var short := TurnEngine.create_new_game(data, "speculator", "短篇", 341, 1, "1995")
	_assert(GuideSteps.next_step(short).panel == "market", "Guide: starter product needs a stock check before expansion")
	short.own_products[0].stock = 0
	_assert(GuideSteps.next_step(short).label.contains("补"), "Guide: sold-out stock points to replenishment")
	short.year = 2010
	short.month = 12
	short.turn_index = (2010 - 1984) * 12 + 11
	short.cash = 40000000
	short.ma_deals_done = 1
	TurnEngine.advance_month(short, data)
	var eid := "era_2001_mobile"
	_assert(short.completed_43_years and short.era_quest_progress.get(eid, {}).get("claimed", false), "1995: automatic reward on final settlement")
	short = GameState.from_dict(short.to_dict())
	var balance := short.cash
	_assert(not QuestSim.claim_era_reward(short, data, eid).ok and balance == short.cash, "1995: no repeat payout after reload")
	var grace := TurnEngine.create_new_game(data, "researcher", "免息", 341, 1, "1984", false, false, "", "林", "comeback")
	grace.cash = -120000
	TurnEngine.advance_month(grace, data)
	_assert(grace.grace_months_left() == 6 and grace.debt == 50000, "Grace: old principal unchanged")
	for month in 6:
		if not grace.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(grace, 1, data)
		grace = GameState.from_dict(grace.to_dict())
		_assert(grace.grace_months_left() == 6 - month and StockSim.max_bank_credit(grace, data) == 0, "Grace: credit freeze survives reload")
		TurnEngine.advance_month(grace, data)
		_assert(grace.last_turn_breakdown.interest == 0, "Grace: no interest during waiver")
	_assert(grace.debt_interest() == 300 and StockSim.max_bank_credit(grace, data) > 0, "Grace: interest and credit resume together")
	TurnEngine.advance_month(grace, data)
	_assert(grace.last_turn_breakdown.interest == 300, "Grace: month seven charges regular interest")
	for era in ["1984", "1995", "2000", "2010"]:
		var st := TurnEngine.create_new_game(data, "speculator", "选品", 341, 1, era)
		var goals := QuestSim.all_eras_report(st, data).filter(func(er: Dictionary) -> bool: return not er.skipped_by_scenario)
		_assert(goals.size() == (4 if era == "1984" else 2), "Quest: playable stages for " + era)
		var catalog := MarketSim.available_catalog(st, data)
		var estimates := MarketSim.estimate_catalog_batch(st, data, catalog)
		_assert(estimates.size() == catalog.size(), "Catalog: preserve product count " + era)
		for i in catalog.size():
			var p: Dictionary = catalog[i]
			var eco := MarketSim.estimate_catalog_economics(st, data, p)
			_assert(eco == estimates[i], "Catalog: batch keeps order and single quote " + era)
			_assert(eco.first_units == mini(eco.init_qty, eco.est_monthly_units) and eco.first_gross == eco.first_units * (p.retail_price - p.cost_price), "Catalog: cap first batch at stock")
			_assert(eco.first_after_fee == eco.first_gross - eco.sign_fee and eco.balance_after == st.cash - eco.need_cash, "Catalog: fee and payment balance")
	var partners := TurnEngine.create_new_game(data)
	partners.turn_index = 9
	partners.month = 10
	_assert(not TradeContracts.choose_partner(partners, "channel").ok, "Contract: cannot choose early")
	for route in TradeContracts.ROUTES:
		var offer := TradeContracts.offer(0, route)
		partners.contract_book[offer.key] = {"samples": [offer.floor, 0, 0], "target": offer.floor, "start": 3 * TradeContracts.ROUTES.find(route), "route": route, "era": 0}
	var supplier := GameState.from_dict(partners.to_dict())
	var product: Dictionary = MarketSim.available_catalog(supplier, data)[0]
	var fee := MarketSim.effective_sign_fee(supplier, product)
	_assert(TradeContracts.choose_partner(supplier, "supplier").ok, "Contract: eligible after reload")
	supplier = GameState.from_dict(supplier.to_dict())
	var offer_eco := MarketSim.estimate_catalog_economics(supplier, data, product)
	_assert(offer_eco.sign_fee == roundi(0.9 * fee), "Contract: persisted supplier perk discounts real quote")
	_assert(MarketSim.sign_agency(supplier, data, int(product.pid), int(offer_eco.init_qty)).ok and supplier.cash == offer_eco.balance_after, "Contract: quote matches purchase")
	var signed: Dictionary = supplier.agencies[0]
	signed.stock = 0
	signed.last_month_sold = 0
	var signed_catalog := MarketSim.available_catalog(supplier, data)
	signed_catalog.append(product)
	var before := supplier.to_dict()
	var quotes := MarketSim.estimate_catalog_batch(supplier, data, signed_catalog)
	_assert(before == supplier.to_dict(), "Catalog: batch does not change saved state")
	for i in signed_catalog.size():
		_assert(quotes[i] == MarketSim.estimate_catalog_economics(supplier, data, signed_catalog[i]), "Catalog: signed and out-of-stock target")
	signed.stock = 20
	supplier.cash += 300
	var updated := MarketSim.estimate_catalog_batch(supplier, data, signed_catalog)
	_assert(updated.back().balance_after == quotes.back().balance_after + 300, "Catalog: next batch sees current cash")
	var buckets := {}
	var ranks := MarketSim._add_demand_plans(buckets, [{"cat_id": 1, "raw": 5}, {"cat_id": 1, "raw": 5}, {"cat_id": 2, "raw": 7}], true)
	MarketSim._add_demand_plans(buckets, [{"cat_id": 1, "raw": 5}, {"cat_id": 1, "raw": 0}], false)
	_assert(ranks == PackedInt32Array([1, 2, 0]) and buckets[1].size() == 3 and not buckets[1][2].is_ag, "Catalog: stable ties and inactive products")
	var cap := EstateSim.total_store_capacity(partners)
	_assert(TradeContracts.choose_partner(partners, "channel").ok and EstateSim.total_store_capacity(partners) > cap, "Contract: channel increases actual store capacity")
	_assert(not TradeContracts.choose_partner(partners, "supplier").ok, "Contract: cannot stack partners")
	partners.year = 1993
	_assert(TradeContracts.partner(partners).is_empty(), "Contract: partnership expires next era")


func _test_trade_contracts(data: DataLoader) -> void:
	var s := TurnEngine.create_new_game(data, "speculator", "试销", 8021)
	var opening := s.cash
	var q := TradeContracts.quote(s, "volume")
	_assert(not TradeContracts.sign_contract(s, "original").ok and not TradeContracts.sign_contract(s, "unknown").ok, "Contract: no unsupported or pre-launch offer")
	s.cash = 0
	_assert(not TradeContracts.sign_contract(s, "volume").ok and s.contract_book.is_empty(), "Contract: insufficient cash is a no-op")
	s.cash = opening
	_assert(TradeContracts.sign_contract(s, "volume").ok and not TradeContracts.sign_contract(s, "margin").ok, "Contract: one commitment at a time")
	_assert(s.cash == opening - q.fee and s.month_ledger.operating_expense == q.fee, "Contract: one fee posted correctly")
	var ev: Array = []
	TradeContracts.settle(s, {"volume": 20}, ev)
	TradeContracts.settle(s, {"volume": 3000}, ev)
	_assert(TradeContracts.total(TradeContracts.active(s)) == 20 and ev.is_empty(), "Contract: duplicate settlement cannot advance time")
	s.turn_index += 1
	s.month += 1
	s.guide_paused = true
	s = GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_assert(s.guide_paused and TradeContracts.active(s).samples == [20], "Contract and guide survive JSON save/load")
	TradeContracts.settle(s, {"volume": 20}, ev)
	s.turn_index += 1
	s.month += 1
	TradeContracts.settle(s, {"volume": 20}, ev)
	TradeContracts.settle(s, {"volume": 20}, ev)
	_assert(s.cash == opening - q.fee + q.bonus and s.month_ledger.non_operating == q.bonus and s.total_revenue == 0, "Contract: award paid once outside sales")
	_assert(ev.size() == 1 and s.inbox_messages.front().action_arg == 4 and TradeContracts.active(s).is_empty(), "Contract: result delivered with report link")
	_assert(not TradeContracts.sign_contract(s, "volume").ok, "Contract: no repeated bonus in one era")
	var legacy := s.to_dict()
	legacy.erase("guide_paused")
	legacy.erase("contract_book")
	var old := GameState.from_dict(legacy)
	_assert(old.contract_book.is_empty() and not old.guide_paused, "Contract: legacy defaults")
	legacy.contract_book = {"1984_volume": {"start": 0, "samples": [1,2], "route": "bad", "target": 1}, "x": 8}
	_assert(GameState.from_dict(legacy).contract_book.is_empty(), "Contract: malformed records ignored")
	var fail := TurnEngine.create_new_game(data, "heir", "试销", 551)
	TradeContracts.sign_contract(fail, "margin")
	var failures := 0
	for i in 3:
		for event in TurnEngine.advance_month(fail, data):
			if event.type == "trade_contract" and event.amount == 0:
				failures += 1
		if i == 0:
			_assert(fail.last_month_summary.operating_expense >= 2000 and fail.last_month_summary.retail.margin == 0, "Contract: fee in first statement, no retail revenue from non-sales")
	_assert(failures == 1 and TradeContracts.sign_contract(fail, "margin").ok, "Contract: missed target can be retried")
	var scaled := TurnEngine.create_new_game(data)
	scaled.history = [{"retail": {"volume": 40}}, {"retail": {"volume": 40}}, {"retail": {"volume": 40}}]
	_assert(TradeContracts.quote(scaled, "volume").target == 126, "Contract: last three comparable months scale the target")
	var partial_q: GameState = TurnEngine.create_new_game(data, "heir", "合约外推", 909)
	partial_q.history.append({"retail": {"margin": 100000}})
	_assert(TradeContracts.quote(partial_q, "margin").target == 315000, "Contract: 1-month history extrapolates proportionally instead of falling to ¥30k floor")
	scaled.turn_index = 514
	scaled.year = 2026
	scaled.month = 11
	_assert(not TradeContracts.sign_contract(scaled, "volume").ok, "Contract: no unfinishable November 2026 deal")
	scaled.endless_mode = true
	_assert(TradeContracts.sign_contract(scaled, "volume").ok, "Contract: endless mode can continue")
	var pure := TurnEngine.create_new_game(data, "tsinghua", "纯研", 99, 1, "1984", false, false, "pure_rd")
	pure.active_projects = [{"progress": 22.0}]
	var steps := GuideSteps.steps(pure)
	_assert(steps[1].done and not steps[2].done and steps[2].label.contains("22%"), "Guide: signing off a project is distinct from releasing it")
	pure.own_products = [{"acquired_from_rival": true}]
	_assert(not GuideSteps.steps(pure)[2].done, "Guide: an acquisition is not an original release")
	pure.total_own_products_launched = 1
	_assert(GuideSteps.steps(pure)[2].done, "Guide: first original release completes step 3")
	var borrower := TurnEngine.create_new_game(data, "comeback", "预览", 420, 1, "2010")
	var current := TurnEngine.estimate_monthly_fixed_cost(borrower, data)
	var repay_test_amt: int = mini(borrower.debt, borrower.cash - 120000)
	var preview := TurnEngine.repayment_preview(borrower, data, repay_test_amt)
	_assert(preview.risk and preview.remaining == borrower.cash - repay_test_amt and preview.months < 3, "Debt: 2010 startup lacks a three-month buffer after a large repayment")
	TurnEngine.repay_debt(borrower, repay_test_amt)
	_assert(TurnEngine.estimate_monthly_fixed_cost(borrower, data) == preview.fixed and preview.interest_saved == current - preview.fixed, "Debt: projected interest matches actual fixed costs")
	var crossing := TurnEngine.create_new_game(data)
	crossing.year = 1992
	crossing.month = 12
	crossing.turn_index = 107
	TradeContracts.sign_contract(crossing, "volume")
	for turn in range(107, 110):
		crossing.turn_index = turn
		crossing.year = 1984 + floori(turn / 12.0)
		crossing.month = turn % 12 + 1
		TradeContracts.settle(crossing, {"volume": 20}, [])
	_assert(TradeContracts.won(crossing.contract_book["1984_volume"]) and TradeContracts.quote(crossing, "volume").key == "1993_volume", "Contract: era rollover keeps old terms and unlocks next partner")
	var st_2000 := TurnEngine.create_new_game(data, "speculator", "千禧跳过测试", 421, 1, "2000")
	var hud_2000 := QuestSim.current_hud_summary(st_2000, data)
	var rep_2000 := QuestSim.all_eras_report(st_2000, data)
	_assert(bool(hud_2000.get("skipped_by_scenario", false)) and int(hud_2000.get("end_year", 0)) == 2000, "Quest: 2000 scenario marks 1993-2000 HUD summary as skipped")
	_assert(rep_2000.size() >= 2 and bool((rep_2000[1] as Dictionary).get("skipped_by_scenario", false)), "Quest: all_eras_report agrees with evaluate_era_status on 2000 scenario skip")
	StockSim.settle_stock_results(st_2000, {}, [])
	_assert(true, "StockSim: settle_stock_results handles partial/empty moves safely")
	var clip_script := load("res://ui/celebration_clip.gd") as GDScript
	var bad_clip: TextureRect = clip_script.new()
	_assert(not bad_clip.open("res://assets/cinematics/ipo.zip", 0.0), "CelebrationClip: rejects non-positive duration")
	bad_clip.free()
	for cin_name: String in ["ipo", "launch"]:
		var ok_clip: TextureRect = clip_script.new()
		_assert(ok_clip.open("res://assets/cinematics/%s.zip" % cin_name, 5.0), "CelebrationClip: loads rebuilt %s.zip cleanly" % cin_name)
		ok_clip.call("_exit_tree")
		ok_clip.free()
	var crisp_mb: MenuButton = UiWidgets.make_batch_menu_button("测试菜单", [{"id": "go", "label": "执行"}], Callable())
	_assert(bool(crisp_mb.get_meta(&"_crisp_popup_bound", false)), "UiWidgets: MenuButton binds crisp in-viewport popup overlay")
	crisp_mb.free()
	var crisp_opt: OptionButton = OptionButton.new()
	crisp_opt.add_item("A", 0)
	UiWidgets.attach_crisp_popup(crisp_opt)
	_assert(bool(crisp_opt.get_meta(&"_crisp_popup_bound", false)), "UiWidgets: OptionButton binds crisp in-viewport popup overlay")
	crisp_opt.free()


func _test_founder(data: DataLoader) -> void:
	var base := TurnEngine.create_new_game(data, "heir", "星海科技", 27)
	var chosen := TurnEngine.create_new_game(data, "heir", "星海科技", 27, 1, "1984", false, false, "", "  林清  ", "comeback")
	_assert(chosen.founder_name == "林清" and chosen.company_name == "星海科技", "Founder and company names are independent")
	_assert(chosen.cash == base.cash and chosen.sales_bonus == base.sales_bonus and chosen.protagonist_id == base.protagonist_id, "Custom talent preserves starting background")
	_assert(is_equal_approx(StockSim.effective_bank_loan_monthly_rate(chosen), StockSim.effective_bank_loan_monthly_rate(base) * 0.75), "Selected credit talent reduces new loan rates")
	var product := {"sign_fee": 50000}
	_assert(MarketSim.effective_sign_fee(base, product) < MarketSim.effective_sign_fee(chosen, product), "Original supply talent does not stack")
	var saved := chosen.to_dict()
	var restored := GameState.from_dict(saved)
	_assert(restored.founder_name == "林清" and restored.founder_talent_id == "comeback" and restored.founder_talent() == chosen.founder_talent(), "Save restores founder and selected talent")
	saved.erase("founder_name")
	saved.erase("founder_talent_id")
	var legacy := GameState.from_dict(saved)
	_assert(legacy.founder_talent_id == "heir" and legacy.founder_name == base.founder_name and not legacy.founder_name.is_empty(), "Legacy saves retain the original perk")
	legacy.configure_founder(" \t ", "unknown")
	_assert(legacy.founder_name == base.founder_name and legacy.founder_talent_id == "heir", "Blank name and invalid perk use background defaults")
	chosen.configure_founder("甲乙丙丁戊己庚辛壬癸一二三", "tsinghua")
	_assert(chosen.founder_name.length() == GameState.FOUNDER_NAME_LIMIT and NpcEventSim.train_cost(chosen) < NpcEventSim.train_cost(base), "Name bound and cross-background training discount")
	chosen.configure_founder("林清", "researcher")
	_assert(RivalrySim.estimate_lawsuit_outcome(chosen, 20000).win_pct == RivalrySim.estimate_lawsuit_outcome(base, 20000).win_pct + 10, "Selected patent talent adds ten lawsuit points")
	var cat_id := int(data.categories[0].id)
	_assert(OperationsSim.estimate_project_cost(chosen, data, cat_id) < OperationsSim.estimate_project_cost(base, data, cat_id), "Selected patent talent reduces initial project cost")
	chosen.configure_founder("林清", "speculator")
	chosen.year = 2000
	base.year = 2000
	var stock_id := int(StockSim.listed_stocks(base)[0].id)
	_assert(StockSim.buy_stock(chosen, stock_id, 100).ok and StockSim.buy_stock(base, stock_id, 100).ok and chosen.cash > base.cash, "Selected capital talent waives stock commission")


func _test_standard_war_cats_live(data: DataLoader) -> void:
	# 标准战争夺品类必须在开战当年有产品可售：玩家在赛道无在售自研时 prod_pts 恒 0，该局必输。
	# 回归背景：std_1997 原含 cat11 汉卡/排版卡（sunset=144 / 1995-12 已退市），1997-03 开战已成死局。
	for w_v in IndustrySim.STANDARD_WAR_DEFS:
		var w: Dictionary = w_v as Dictionary
		var war_ym: int = (int(w.get("year", 1984)) - 1984) * 12 + int(w.get("month", 1)) - 1
		var wid := String(w.get("id", ""))
		var cats: Array = w.get("cats", []) as Array
		_assert(cats.size() > 0, "Standard war %s declares contest categories" % wid)
		for cid_v in cats:
			var cid := int(cid_v)
			var cat: Dictionary = data.categories_by_id.get(cid, {}) as Dictionary
			_assert(not cat.is_empty(), "Standard war %s references an existing category %d" % [wid, cid])
			if cat.is_empty():
				continue
			var sunset := int(cat.get("sunset_month", 0))
			_assert(sunset <= 0 or sunset > war_ym, "Standard war %s category %s (%s) must still be on sale at %d" % [
				wid, str(cid), String(cat.get("name", "?")), war_ym])
			# 开战当年至少要有一款该品类的产品处于在售窗口内（玩家才有得卖、有得分）。
			var alive: int = 0
			for p_v in data.catalog_products:
				var p: Dictionary = p_v as Dictionary
				if int(p.get("category_id", -1)) != cid:
					continue
				var rm := int(p.get("release_month", -1))
				var tm := int(p.get("retire_month", 9999))
				if rm <= 0 or rm > war_ym:
					continue
				if tm > war_ym:
					alive += 1
			_assert(alive > 0, "Standard war %s category %s (%s) needs at least one product on sale at %d" % [
				wid, str(cid), String(cat.get("name", "?")), war_ym])


func _init() -> void:
	print("=== ZGC V2 Complete: Full Unit & 43-Year Multi-Route Balance Suite ===")
	var data: DataLoader = DataLoader.load_all("res://data")
	_test_founder(data)
	_test_standard_war_cats_live(data)
	_test_restock_cycle(data)
	_test_supply_policy(data)
	_test_business_choices(data)
	_test_channel_race(data)
	_test_late_market(data)
	_test_product_reviews(data)
	_test_salary_requests(data)
	_test_review_fixes(data)
	_test_trade_contracts(data)
	_test_p0_nemesis_and_launch_gamble(data)
	_test_p1_exec_wonders_scenario(data)
	preload("res://tests/rd_economy_test.gd").run(data, _assert)
	preload("res://tests/continuity_economy_test.gd").run(data, _assert)
	preload("res://tests/exec_meeting_test.gd").run(data, _assert)
	preload("res://tests/business_stories_test.gd").run(data, _assert)
	preload("res://tests/exec_delegation_test.gd").run(data, _assert)
	_test_p2_mentorship_and_talents(data)
	_assert(data.protagonists.size() >= 5, "Expected >= 5 protagonists, got %d" % data.protagonists.size())
	_assert(data.categories.size() >= 20, "Expected >= 20 categories (classic + modern), got %d" % data.categories.size())
	_assert(data.catalog_products.size() >= 100, "Expected >= 100 catalog products, got %d" % data.catalog_products.size())
	_assert(data.landmarks.size() >= 22, "Expected >= 22 landmarks (towers + vacant land plots), got %d" % data.landmarks.size())
	_assert(data.city_cols >= 36 and data.city_rows >= 36 and data.city_grid.size() == data.city_rows, "Expected >= 36x36 Zhongguancun metropolis grid")
	_assert(data.talents.size() >= 55, "Expected >= 55 talents, got %d" % data.talents.size())
	_assert(data.stocks.size() >= 20, "Expected >= 20 industry stocks, got %d" % data.stocks.size())
	_assert(data.era_events.size() >= 19, "Expected >= 19 era events, got %d" % data.era_events.size())
	_assert(data.milestones.size() >= 10, "Expected >= 10 milestones, got %d" % data.milestones.size())
	var dead_grade_count: int = 0
	var missing_era_hints: int = 0
	for tal_d in data.talents:
		dead_grade_count += int((tal_d as Dictionary).has("grade"))
	for ms_d in data.milestones:
		missing_era_hints += int(String((ms_d as Dictionary).get("era_hint", "")).is_empty())
	_assert(dead_grade_count == 0, "E0-a: talent data must not retain dead grade fields")
	_assert(missing_era_hints == 0 and data.milestones.size() == 16, "F2: all 16 milestones include era_hint")
	var st_f1: GameState = TurnEngine.create_new_game(data, "speculator", "时代节点", 2027)
	ProgressionSim.sync_feature_unlocks(st_f1, [])
	_assert(not st_f1.unlocked_features.has("cat_internet"), "F1: internet notification stays locked before 2000")
	st_f1.year = 2020
	st_f1.month = 1
	st_f1.turn_index = 432
	ProgressionSim.sync_feature_unlocks(st_f1, [])
	var f1_all: bool = true
	for fk in ["ma", "cat_internet", "mega_chain", "cat_phone", "ecom", "cat_cloud", "xinchuang", "cat_ai"]:
		f1_all = f1_all and st_f1.unlocked_features.has(fk)
	_assert(f1_all, "F1: all eight late-era feature notifications unlock by 2020")
	var st_b3: GameState = TurnEngine.create_new_game(data, "speculator", "并购风险", 2028)
	st_b3.owned_sites = []
	st_b3.staff = []
	st_b3.cash = 100000
	_assert(bool(RivalryPanel.ma_cash_risk_info(st_b3, 50000)["risky"]), "B3: acquisition above 40% cash triggers warning")
	_assert(not bool(RivalryPanel.ma_cash_risk_info(st_b3, 10000)["risky"]), "B3: affordable acquisition stays clear")
	st_b3.cash = 20000
	st_b3.staff = [{"id": 9901, "name": "高薪员工", "monthly_salary": 6000, "room": "lab", "role": "software", "tech_skill": 70, "biz_skill": 50, "loyalty": 80}]
	_assert(bool(RivalryPanel.ma_cash_risk_info(st_b3, 1000)["risky"]), "B3: remaining cash below six months fixed cost triggers warning")
	var st_cb_rate: GameState = TurnEngine.create_new_game(data, "comeback", "相对利率", 2029)
	st_cb_rate.debt = 0
	st_cb_rate.debt_monthly_rate = 0.0
	var cb_loan: Dictionary = StockSim.take_bank_loan(st_cb_rate, data, 50000)
	_assert(bool(cb_loan.get("ok", false)) and is_equal_approx(st_cb_rate.debt_monthly_rate, StockSim.BASE_BANK_LOAN_MONTHLY_RATE * 0.75), "comeback: base loan rate receives 0.75 multiplier")
	var st_hold: GameState = TurnEngine.create_new_game(data, "speculator", "持有成本", 2030)
	st_hold.owned_sites = [
		{"landmark_id": 1, "mode": "owned"},
		{"landmark_id": 2, "mode": "owned"},
		{"landmark_id": 3, "mode": "owned"},
		{"landmark_id": 4, "mode": "rent"},
	]
	var hold_expect: int = int(round((float(EstateSim.site_market_value(data.landmarks_by_id[1], "owned", 1984)) + float(EstateSim.site_market_value(data.landmarks_by_id[2], "owned", 1984))) * 0.004 / 12.0 + maxf(0.0, float(EstateSim.site_market_value(data.landmarks_by_id[3], "owned", 1984)) - float(EstateSim.current_buy_price(data.landmarks_by_id[3], 1984))) * 0.014 / 12.0))
	_assert(EstateSim.monthly_holding_cost(st_hold, data) == hold_expect, "D8-a: first two properties use 0.4%% maintenance and third uses high holding rate")
	var st_premium: GameState = TurnEngine.create_new_game(data, "speculator", "精品存档", 2031)
	st_premium.total_own_products_launched = 4
	st_premium.total_premium_products = 2
	var premium_loaded: GameState = GameState.from_dict(st_premium.to_dict())
	_assert(premium_loaded.total_premium_products == 2, "A2: premium product history persists through save/load")
	st_premium.cash = 1000000
	st_premium.own_products = [{"id": 8801, "name": "临界精品", "weighted_score": 79, "base_price": 1000, "sell_price": 1000, "packaging_upgraded": false}]
	var premium_up: Dictionary = OperationsSim.upgrade_product_packaging(st_premium, 8801)
	_assert(bool(premium_up.get("ok", false)) and st_premium.total_premium_products == 3, "A2: post-launch upgrade crossing 80 increments premium history once")

	# 注册流程首处总部选型：默认路线不变，四种场地真实写入新局并随存档保留
	var st_start_default: GameState = TurnEngine.create_new_game(data, "speculator", "默认首址", 2032)
	var default_site: Dictionary = st_start_default.owned_sites[0]
	_assert(int(default_site.get("landmark_id", -1)) == 1 and String(default_site.get("role", "")) == "hq" and int(default_site.get("monthly_rent", 0)) == 2200, "Starter Office: default remains Haidian startup HQ at original rent")
	_assert(st_start_default.cash == int(data.protagonists_by_id["speculator"]["cash"]) and int(default_site.get("deposit", -1)) == 0, "Starter Office: default start keeps original cash and charges no deposit")
	var st_start_rd: GameState = TurnEngine.create_new_game(data, "researcher", "科研首址", 2033, 3)
	var rd_site: Dictionary = st_start_rd.owned_sites[0]
	_assert(int(rd_site.get("landmark_id", -1)) == 3 and int(rd_site.get("staff_capacity", 0)) == 95 and float(rd_site.get("rd_speed_bonus", 0.0)) >= 0.10, "Starter Office: research HQ applies staff and R&D bonuses")
	var st_start_rd_back: GameState = GameState.from_dict(st_start_rd.to_dict())
	_assert(int(st_start_rd_back.owned_sites[0].get("landmark_id", -1)) == 3 and int(st_start_rd_back.owned_sites[0].get("monthly_rent", 0)) == 5200, "Starter Office: selected HQ persists through save/load")
	var st_start_mall: GameState = TurnEngine.create_new_game(data, "heir", "商业首址", 2034, 0)
	_assert(int(st_start_mall.owned_sites[0].get("store_capacity", 0)) == 156 and float(EstateSim.district_bonus_summary(st_start_mall, data).get("mall_traffic_mult", 1.0)) > 1.0, "Starter Office: mall HQ activates capacity and commercial traffic")
	var st_start_big: GameState = TurnEngine.create_new_game(data, "tsinghua", "大空间首址", 2035, 4)
	_assert(int(st_start_big.owned_sites[0].get("staff_capacity", 0)) == 100 and int(st_start_big.owned_sites[0].get("store_capacity", 0)) == 127, "Starter Office: large HQ applies its actual scale")
	var st_start_invalid: GameState = TurnEngine.create_new_game(data, "heir", "非法首址", 2036, 14)
	_assert(int(st_start_invalid.owned_sites[0].get("landmark_id", -1)) == 1, "Starter Office: vacant or invalid HQ falls back to default")
	# 总部容量跨路径契约：注册/重租/直接买断/租后买断/升级必须同源，不得因操作顺序凭空增减。
	for hq_case in [{"lid": 1, "lv1": 65, "lv2": 95}, {"lid": 0, "lv1": 156, "lv2": 192}, {"lid": 4, "lv1": 127, "lv2": 156}]:
		var hq_lid: int = int(hq_case.lid)
		var st_hq_start: GameState = TurnEngine.create_new_game(data, "speculator", "总部路径", 8800 + hq_lid, hq_lid)
		_assert(int(st_hq_start.owned_sites[0].get("store_capacity", 0)) == int(hq_case.lv1), "HQ Path: starter capacity matches unified formula (lid=%d)" % hq_lid)
		var st_hq_lease: GameState = TurnEngine.create_new_game(data, "speculator", "总部重租", 8900 + hq_lid)
		st_hq_lease.owned_sites = []
		st_hq_lease.cash = 10000000
		EstateSim.lease_landmark(st_hq_lease, data, hq_lid, "hq")
		_assert(int(st_hq_lease.owned_sites[0].get("store_capacity", 0)) == int(hq_case.lv1), "HQ Path: re-lease preserves starter capacity (lid=%d)" % hq_lid)
		var st_hq_direct: GameState = TurnEngine.create_new_game(data, "speculator", "总部直买", 9000 + hq_lid)
		st_hq_direct.owned_sites = []
		st_hq_direct.cash = 10000000
		EstateSim.buy_landmark(st_hq_direct, data, hq_lid, "hq")
		_assert(int(st_hq_direct.owned_sites[0].get("store_capacity", 0)) == int(hq_case.lv2), "HQ Path: direct buyout matches level-2 formula (lid=%d)" % hq_lid)
		st_hq_start.cash = 10000000
		EstateSim.buy_landmark(st_hq_start, data, hq_lid, "hq")
		_assert(int(st_hq_start.owned_sites[0].get("store_capacity", 0)) == int(hq_case.lv2), "HQ Path: rent-then-buyout matches direct buyout (lid=%d)" % hq_lid)
		EstateSim.upgrade_site(st_hq_start, hq_lid, data)
		_assert(int(st_hq_start.owned_sites[0].get("store_capacity", 0)) == EstateSim.hq_store_capacity_for_level(data.landmarks_by_id[hq_lid], 3), "HQ Path: upgrade uses same absolute formula (lid=%d)" % hq_lid)
	_check_estate_and_cost_parity(data)

	# 1. Progressive 1984 locks + post-unlock stock trading, bank credit, rivalry spy/lawsuit, era events & V2 save/load roundtrip
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "中关村先锋", 2026)
	_assert(st.stocks.size() == data.stocks.size(), "GameState should initialize all %d stocks (got %d)" % [data.stocks.size(), st.stocks.size()])
	_assert(not bool(StockSim.buy_stock(st, int(st.stocks[0]["id"]), 100)["ok"]), "1984-01 stock exchange must be closed")
	_assert(not bool(RivalrySim.toggle_legal_shield(st)["ok"]), "1984-01 IP legal shield must be locked")

	var loan_res: Dictionary = StockSim.take_bank_loan(st, data, 50000)
	_assert(bool(loan_res["ok"]) and st.debt == 50000, "Bank loan failed")
	var rep_res: Dictionary = TurnEngine.repay_debt(st, 20000)
	_assert(bool(rep_res["ok"]) and st.debt == 30000, "Repay debt failed")

	# 1b. 测试可拍购储备空地：禁止租赁 -> 拍下空地囤地(免月租+计入净资产) -> 自主选型开工自建大楼
	st.cash = 3500000
	var lease_vac: Dictionary = EstateSim.lease_landmark(st, data, 14, "store")
	_assert(not bool(lease_vac["ok"]), "Vacant land plot must not be leasable")
	var buy_land_r: Dictionary = EstateSim.buy_vacant_land(st, data, 14)
	_assert(bool(buy_land_r["ok"]), "Buy vacant land plot 14 failed: %s" % String(buy_land_r.get("msg", "")))
	var land_s: Dictionary = EstateSim.get_site_by_landmark(st, 14)
	_assert(String(land_s.get("mode", "")) == "land_only" and int(land_s.get("monthly_rent", -1)) == 0, "Bought vacant land must be land_only with 0 rent")
	var dev_r: Dictionary = EstateSim.develop_vacant_land(st, data, 14, "lab")
	_assert(bool(dev_r["ok"]), "Develop vacant land plot 14 into lab failed: %s" % String(dev_r.get("msg", "")))
	var con_s: Dictionary = EstateSim.get_site_by_landmark(st, 14)
	_assert(String(con_s.get("mode", "")) == "constructing" and int(con_s.get("build_months_left", 0)) == 9 and int(con_s.get("staff_capacity", -1)) == 0, "Developed plot must start constructing with 9-month duration and 0 active capacity")
	var rush_r: Dictionary = EstateSim.rush_constructing_site(st, data, 14)
	_assert(bool(rush_r["ok"]) and int(con_s.get("build_months_left", 9)) < 9, "Mid-construction rush must shorten remaining build months")
	var con_ev: Array = []
	var rem_guard: int = 12
	while String(EstateSim.get_site_by_landmark(st, 14).get("mode", "")) == "constructing" and rem_guard > 0:
		EstateSim.settle_monthly_construction(st, data, con_ev)
		rem_guard -= 1
	var built_s: Dictionary = EstateSim.get_site_by_landmark(st, 14)
	_assert(String(built_s.get("mode", "")) == "owned" and String(built_s.get("role", "")) == "lab" and int(built_s.get("staff_capacity", 0)) >= 80, "Completed construction plot must become owned lab with full capacity")
	# 1c. 测试自有大厦对外招租给中关村 NPC 友商：候选列表 -> 签约增收与外交+4 -> 月度收租与友好度+1 -> 提前清退与关系-12
	var base_rent_14: int = EstateSim.total_owned_rental_income(st, data)
	var cands_14: Array = EstateSim.available_npc_tenants(st, data, 14)
	_assert(not cands_14.is_empty(), "Owned building must expose available Zhongguancun NPC tenant applicants")
	if not cands_14.is_empty():
		var c0: Dictionary = cands_14[0] as Dictionary
		var c0_rid: int = int(c0["rival_id"])
		var rel_before: int = int(c0["relation"])
		var lease_out_r: Dictionary = EstateSim.lease_out_to_npc(st, data, 14, c0_rid)
		_assert(bool(lease_out_r["ok"]), "Leasing owned building floor to NPC company must succeed")
		_assert(EstateSim.total_owned_rental_income(st, data) > base_rent_14, "Signed NPC tenant must increase monthly owned rental income")
		var t_ev: Array = []
		var t_res: Dictionary = EstateSim.settle_monthly_tenants(st, data, t_ev)
		_assert(int(t_res.get("npc_rev", 0)) > 0 and int(t_res.get("tenant_count", 0)) >= 1, "Monthly tenant settlement must pay NPC tenant rent")
		var rel_after: int = rel_before
		for rv_chk in st.rivals:
			if int((rv_chk as Dictionary).get("id", -1)) == c0_rid:
				rel_after = int((rv_chk as Dictionary).get("relation", 0))
				break
		_assert(rel_after >= rel_before + 5, "Signing (+4) and 1 month leasing (+1) must boost NPC rival relation")
		var evict_r: Dictionary = EstateSim.evict_npc_tenant(st, 14, c0_rid)
		_assert(bool(evict_r["ok"]) and (EstateSim.get_site_by_landmark(st, 14).get("tenants", []) as Array).is_empty(), "Evicting NPC tenant must free tenant slot")

	# 推进到 1991 年（沪深交易所开市 & 版权暗战法务已解锁）测试股市与商战法务全流程
	st.year = 1991
	st.month = 1
	st.turn_index = 84
	ProgressionSim.sync_feature_unlocks(st, [])
	var b_res: Dictionary = StockSim.buy_stock(st, int(st.stocks[0]["id"]), 200)
	_assert(bool(b_res["ok"]) and int(st.stocks[0]["held_shares"]) == 200, "Buy stock failed")
	var s_res: Dictionary = StockSim.sell_stock(st, int(st.stocks[0]["id"]), 100)
	_assert(bool(s_res["ok"]) and int(st.stocks[0]["held_shares"]) == 100, "Sell stock failed")

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	var sh_res: Dictionary = RivalrySim.toggle_legal_shield(st)
	_assert(bool(sh_res["ok"]) and st.legal_shield_active, "Toggle legal shield failed")
	var spy_m: Dictionary = RivalrySim.run_spy_operation(st, data, "market_intel", rng)
	_assert(bool(spy_m["ok"]) and st.spy_ops_done == 1, "Market intel spy op failed")
	var spy_m_dup: Dictionary = RivalrySim.run_spy_operation(st, data, "market_intel", rng)
	_assert(not bool(spy_m_dup["ok"]), "Same-turn spy op cooldown must block duplicate spam")
	var spy_p: Dictionary = RivalrySim.run_spy_operation(st, data, "poach_infiltrate", rng)
	_assert(bool(spy_p["ok"]) and not st.poach_discount_ids.is_empty(), "Poach infiltrate failed")

	# Audit Regression Suite: Data integrity, exploit guards, deadlock guard & dual-occupancy guard
	_assert(data.block_defs.has("16") and data.block_defs.has("17") and int(data.block_defs["17"]["floors"]) == 17, "Missing block_defs 16/17 for 大众楼 & 中关村188大楼")
	var bad_tf: bool = false
	for co_d in data.companies:
		if int(co_d.get("tech_focus", 0)) == 14:
			bad_tf = true
	_assert(not bad_tf, "Companies must not reference nonexistent tech_focus 14")

	var st_aud: GameState = TurnEngine.create_new_game(data, "speculator", "合规测试", 2026)
	# 1. Loan/repay infinite reputation exploit blocked
	var rep0: int = st_aud.reputation
	StockSim.take_bank_loan(st_aud, data, 50000)
	TurnEngine.repay_debt(st_aud, 50000)
	var rep1: int = st_aud.reputation
	StockSim.take_bank_loan(st_aud, data, 50000)
	TurnEngine.repay_debt(st_aud, 50000)
	_assert(rep1 == rep0 and st_aud.reputation == rep0, "Same-month borrowing and repayment cannot grant reputation")
	var credit := TurnEngine.create_new_game(data, "speculator", "按期清偿", 2026)
	for cycle in 2:
		StockSim.take_bank_loan(credit, data, 50000)
		TurnEngine.advance_month(credit, data)
		TurnEngine.repay_debt(credit, 49000)
		credit = GameState.from_dict(credit.to_dict())
		var before_clear := credit.reputation
		TurnEngine.repay_debt(credit, 1000)
		_assert(credit.reputation == before_clear + (5 if cycle == 0 else 0), "Serviced debt keeps eligibility through installments and load, once per year")

	# 2. Multi-tenant co-leasing rival-occupied tower succeeds & supports expansion; buy_landmark on vacant plot blocked
	var st_co: GameState = TurnEngine.create_new_game(data, "tsinghua", "合租测试", 2027)
	var rv_lid: int = int(st_co.rival_sites.keys()[0]) if not st_co.rival_sites.is_empty() else 3
	st_co.cash = 500000
	var co_role: String = String(EstateSim.allowed_roles_for_landmark(data.landmarks_by_id[rv_lid])[0])
	var co_lease: Dictionary = EstateSim.lease_landmark(st_co, data, rv_lid, co_role)
	var co_up: Dictionary = EstateSim.upgrade_site(st_co, rv_lid, data)
	_assert(bool(co_lease["ok"]) and bool(co_up["ok"]), "Multi-tenant office tower allows co-leasing & floor expansion")
	_assert(not bool(EstateSim.buy_landmark(st_aud, data, 14, "hq")["ok"]), "buy_landmark must reject vacant plot")

	# 3. Undeveloped land_only plot does NOT upgrade HQ tier (leave cash < Lv.2 threshold after ¥110万 land buy)
	st_aud.cash = 1200000
	var buy_v_aud: Dictionary = EstateSim.buy_vacant_land(st_aud, data, 14)
	_assert(bool(buy_v_aud["ok"]) and st_aud.office_tier == 1, "Undeveloped land_only plot must not upgrade HQ tier")

	# 3b. Macro Economy & Real-Estate Realism Regressions (1984-2026)
	var st_econ_h: GameState = TurnEngine.create_new_game(data, "heir", "物价校验", 198401)
	_assert(not bool(EstateSim.buy_landmark(st_econ_h, data, 1, "hq")["ok"]), "Economy: Turn-1 heir (¥20万) cannot buy out 8F starter building #1 (¥120万)")
	var p_ts_26: int = EstateSim.current_buy_price(data.landmarks_by_id[12], 2026)
	# 终局旗舰楼的购置成本仍应与头部公司的资金体量匹配。
	_assert(p_ts_26 >= 200000000 and p_ts_26 <= 300000000, "Economy: 2026 26F flagship #12 天枢科技广场 priced realistically at ¥2亿-¥3亿 after D5' curve (got %d)" % p_ts_26)
	var lm_king: Dictionary = data.landmarks_by_id[21]
	var k_land84: int = EstateSim.current_buy_price(lm_king, 1984)
	var k_bld84: int = EstateSim.current_build_cost(lm_king, 1984)
	var k_land26: int = EstateSim.current_buy_price(lm_king, 2026)
	var k_bld26: int = EstateSim.current_build_cost(lm_king, 2026)
	var share84: float = float(k_land84) / float(k_land84 + k_bld84)
	var share26: float = float(k_land26) / float(k_land26 + k_bld26)
	_assert(share84 < 0.50 and share26 > 0.65, "Economy: vacant plot land share evolves from <50%% in 1984 (%.1f%%) to >65%% in 2026 (%.1f%%)" % [share84 * 100.0, share26 * 100.0])
	var st_e26: GameState = TurnEngine.create_new_game(data, "speculator", "2026校验", 202601)
	st_e26.year = 2026
	st_e26.turn_index = 504
	var fac_s6_26: int = EstateSim.facility_upgrade_cost(st_e26, "sales", 6)
	var bld1_26: int = EstateSim.current_buy_price(data.landmarks_by_id[1], 2026)
	_assert(fac_s6_26 < bld1_26 / 5, "Economy: 2026 Lv.6 showroom (%d) must be far cheaper than 8F building (%d)" % [fac_s6_26, bld1_26])
	var rng_w26: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_w26.seed = 2026
	NpcEventSim.refresh_generic_candidates(st_e26, rng_w26)
	var gen_sal_26: int = int(st_e26.generic_candidates[0]["monthly_salary"]) if not st_e26.generic_candidates.is_empty() else 0
	var leg_sal_26: int = TalentSim._poach_scaled_salary(st_e26, data.talents[4])
	_assert(gen_sal_26 >= 18000 and leg_sal_26 >= 40000, "Economy: 2026 IT salaries realistic (gen=%d, leg=%d)" % [gen_sal_26, leg_sal_26])
	_assert(EstateSim.total_owned_rental_income(st_aud, data) == 0, "Economy: land_only plot earns 0 surplus-floor rent")
	st_aud.cash = 3000000
	EstateSim.develop_vacant_land(st_aud, data, 14, "hq", true)
	_assert(EstateSim.total_owned_rental_income(st_aud, data) == 0, "Economy: constructing building earns 0 rent until completed")
	for _cm in range(6):
		EstateSim.settle_monthly_construction(st_aud, data, [])
	_assert(EstateSim.total_owned_rental_income(st_aud, data) > 0, "Economy: completed owned building earns positive surplus-floor rental income")

	# 3c. P1-1 统一月账验收算例（期初10万/进货3万/卖2万成本得4万 -> 毛利2万、现金+1万、期末现金11万、期末库存1万；手动与托管完全一致；借款单列不改毛利）
	var st_acc: GameState = TurnEngine.create_new_game(data, "speculator", "月账验收", 26201)
	st_acc.owned_sites = []
	st_acc.staff = []
	st_acc.cash = 100000
	st_acc.reset_month_ledger()
	st_acc.own_products = [{
		"id": 501, "name": "对账软件 1.0", "category_id": 0, "kind": "software", "version": 1,
		"weighted_score": 80, "unit_cost": 500, "base_price": 1000, "sell_price": 1000,
		"stock": 0, "stock_cost": 0, "age_months": 0, "total_sold": 0, "total_revenue": 0, "awareness": 45.0,
	}]
	var rs_acc: Dictionary = OperationsSim.restock_own_product(st_acc, 501, 60)
	_assert(bool(rs_acc["ok"]) and st_acc.cash == 70000 and st_acc.total_inventory_cost() == 30000, "P1-1 Exact: 30k restock leaves 70k cash & 30k inventory cost")
	st_acc.pending_orders = [{
		"id": 9001, "kind": "order", "client_name": "审计客户", "product_key": "own:501",
		"product_name": "对账软件 1.0", "qty": 40, "unit_price": 1000, "expires_in": 2,
	}]
	var fo_acc: Dictionary = MarketSim.fulfill_order(st_acc, 9001)
	var gp_acc: int = int(st_acc.month_ledger.get("sales_revenue", 0)) - int(st_acc.month_ledger.get("sales_cogs", 0))
	var cd_acc: int = st_acc.cash - st_acc.month_cash_open
	_assert(bool(fo_acc["ok"]) and gp_acc == 20000 and cd_acc == 10000 and st_acc.cash == 110000 and st_acc.total_inventory_cost() == 10000,
		"P1-1 Exact: gross_profit=20k, cash_delta=+10k, cash_end=110k, inv_cost_end=10k (got gp=%d cd=%d c=%d inv=%d)" % [gp_acc, cd_acc, st_acc.cash, st_acc.total_inventory_cost()])

	# Paired Manual vs Auto-Restock equivalence through full TurnEngine.advance_month()
	var st_man: GameState = TurnEngine.create_new_game(data, "speculator", "手动对账", 26202)
	st_man.owned_sites = []
	st_man.staff = []
	st_man.cash = 100000
	st_man.agencies = [{
		"pid": 1, "name": "对账代理", "vendor": "测厂", "category_id": 0,
		"cost_price": 500, "wholesale_price": 650, "retail_price": 1000, "sell_price": 1000, "max_price": 1500,
		"stock": 5, "stock_cost": 2500, "quality": 45, "months_left": 12,
		"total_sold": 0, "total_revenue": 0, "last_month_sold": 40, "awareness": 50.0,
	}]
	st_man.reset_month_ledger()
	var st_auto: GameState = GameState.from_dict(st_man.to_dict())
	var bp_eq: Dictionary = MarketSim.bulk_restock_plan(st_man)
	var bp_it: Dictionary = (bp_eq["items"] as Array)[0]
	MarketSim.restock_agency(st_man, int(bp_it["id"]), int(bp_it["qty"]))
	st_auto.auto_restock_enabled = true
	TurnEngine.advance_month(st_man, data)
	TurnEngine.advance_month(st_auto, data)
	var sm_m: Dictionary = st_man.last_month_summary
	var sm_a: Dictionary = st_auto.last_month_summary
	_assert(int(sm_m["gross_profit"]) == int(sm_a["gross_profit"]) and int(sm_m["month_cash_delta"]) == int(sm_a["month_cash_delta"]) and int(sm_m["cash_end"]) == int(sm_a["cash_end"]) and int(sm_m["inventory_cost_end"]) == int(sm_a["inventory_cost_end"]),
		"P1-1 Equivalence: manual vs auto restock produce identical 4 ledger numbers (man=%s vs auto=%s)" % [
			str([sm_m["gross_profit"], sm_m["month_cash_delta"], sm_m["cash_end"], sm_m["inventory_cost_end"]]),
			str([sm_a["gross_profit"], sm_a["month_cash_delta"], sm_a["cash_end"], sm_a["inventory_cost_end"]]),
		])
	_assert(st_man.last_turn_breakdown.has("fixed_cost") and int(st_man.last_turn_breakdown.get("fixed_cost", -1)) == int(st_man.last_month_summary.get("fixed_cost", -2)),
		"CODE-1: TurnEngine publishes the exact monthly fixed_cost to stock valuation")
	st_man.last_turn_breakdown = {"gross_profit": 1000, "other_operating_rev": 100, "fixed_cost": 1500, "operating_expense": 200}
	_assert(StockSim.player_operating_profit(st_man) == -600, "CODE-1: loss-making month stays negative after fixed and operating expenses")
	var compound_trait: String = OperationsSim.format_focus_traits(5, 5, 0, 0.055, 1.04, 0)
	_assert(compound_trait.find("爆款易用") >= 0 and compound_trait.find("性能旗舰") >= 0 and compound_trait.find(" · ") >= 0,
		"CODE-4: multi-axis product focus displays every triggered trait")
	_assert(OperationsSim.focus_budget_for_version(1) == 10 and OperationsSim.focus_budget_for_version(2) == 12 and OperationsSim.focus_budget_for_version(3) == 14 and OperationsSim.focus_budget_for_version(4) == 16 and OperationsSim.focus_budget_for_version(5) == 18 and OperationsSim.focus_budget_for_version(7) == 18,
		"GenFocus: version budgets follow V1=10, V2=12, V3=14, V4=16, V5+=18 cap")
	var cat0_f: Dictionary = data.categories_by_id.get(0, {})
	var rec_v2: Array = OperationsSim.recommended_focus_for_category(cat0_f, 12)
	var rec_v5: Array = OperationsSim.recommended_focus_for_category(cat0_f, 18)
	_assert(int(rec_v2[0]) + int(rec_v2[1]) + int(rec_v2[2]) == 12 and int(rec_v5[0]) + int(rec_v5[1]) + int(rec_v5[2]) == 18,
		"GenFocus: recommended_focus_for_category allocates full V2=12 / V5=18 budget (got %s / %s)" % [str(rec_v2), str(rec_v5)])
	_assert(OperationsSim.focus_dim_align_bonus(6, 4) > OperationsSim.focus_dim_align_bonus(4, 4) and OperationsSim.focus_dim_align_bonus(2, 4) < OperationsSim.focus_dim_align_bonus(4, 4),
		"GenFocus: exceeding benchmark gives bonus while shortfall below benchmark penalizes")
	var adj_v5: Array = OperationsSim.adjust_focus_alloc(rec_v5, 0, 1, 18)
	_assert(int(adj_v5[0]) + int(adj_v5[1]) + int(adj_v5[2]) == 18 and int(adj_v5[0]) == mini(8, int(rec_v5[0]) + 1),
		"GenFocus: adjust_focus_alloc preserves V5 budget=18")
	var st_gf: GameState = TurnEngine.create_new_game(data, "tsinghua", "代际配额校验", 2049)
	st_gf.cash = 300000
	st_gf.staff = [{"id": 9961, "name": "代际主程", "role": "software", "room": "lab", "tech_skill": 82, "biz_skill": 60, "loyalty": 90, "monthly_salary": 1200}]
	st_gf.own_products = [{"id": 1, "name": "初代文字 1.0", "category_id": 0, "kind": "software", "version": 1, "weighted_score": 78, "total_sold": 300, "stock": 10, "unit_cost": 100, "base_price": 800, "sell_price": 800}]
	st_gf.category_max_version["0"] = 1
	var pv_gf: Dictionary = OperationsSim.predecessor_preview(st_gf, 0)
	_assert(int(pv_gf.get("focus_budget", 0)) == 12, "GenFocus: shipped V1 grants focus_budget=12 for V2")
	var r_gf_v2: Dictionary = OperationsSim.start_project(st_gf, data, 0, "二代文字 2.0", rec_v2, 9961)
	var f_gf_v2: Array = (r_gf_v2.get("project", {}) as Dictionary).get("focus", [])
	_assert(bool(r_gf_v2.get("ok", false)) and int(f_gf_v2[0]) + int(f_gf_v2[1]) + int(f_gf_v2[2]) == 12,
		"GenFocus: V2 start_project persists full 12-point focus allocation (got %s)" % str(f_gf_v2))
	_assert(OperationsSim.focus_trait_threshold(2) == 5 and OperationsSim.focus_trait_threshold(4) == 6 and OperationsSim.focus_trait_threshold(5) == 7,
		"Opus M2: trait thresholds scale cleanly V2=5 / V4=6 / V5=7 to preserve late-game trade-offs")
	var st_age_fix: GameState = TurnEngine.create_new_game(data, "tsinghua", "年龄同步回归", 2051)
	st_age_fix.year = 2015
	st_age_fix.cash = 9000000
	for t_af in data.talents:
		if bool(t_af.get("free_agent", false)) and int(t_af.get("appear_year", 1984)) <= 1995:
			var exp_age_af: int = TalentSim.current_talent_age(st_age_fix, t_af)
			if exp_age_af > int(t_af.get("age", 26)) and exp_age_af < 62:
				var hr_af: Dictionary = TalentSim.hire_talent(st_age_fix, data, int(t_af["id"]), "lab")
				_assert(bool(hr_af.get("ok", false)) and int(st_age_fix.staff[0].get("age", 0)) == exp_age_af,
					"Opus M1: hiring late-game free agent preserves aged current_talent_age (%d)" % exp_age_af)
				break
	st_age_fix.bankrupt = true
	var end_bk_p: Dictionary = HallOfFamePanel.build_ending_gala_payload(st_age_fix, data)
	_assert(bool(end_bk_p.get("bankrupt", false)), "Opus B1: ending gala payload carries bankrupt=true flag")
	_assert(AudioSynth.recommended_mobile_ui_scale(320, 1.0) >= 1.15 and AudioSynth.recommended_mobile_ui_scale(400, 1.0) <= 1.25 and is_equal_approx(AudioSynth.recommended_mobile_ui_scale(320, 1.15), 1.15),
		"Opus B3: mobile DPI auto-scales default 1.0 within [1.10, 1.25] safe ceiling while preserving explicit user scale")
	for unfolded in [Vector2i(3184, 2232), Vector2i(2232, 2048), Vector2i(2232, 3184), Vector2i(1592, 1116)]:
		_assert(is_equal_approx(AudioSynth.recommended_mobile_ui_scale(480, 1.0, unfolded), 1.0), "Expanded window keeps design width %s" % unfolded)
		_assert(is_equal_approx(AudioSynth.recommended_mobile_ui_scale(0, 1.15, unfolded), 1.15), "Explicit zoom preserved %s" % unfolded)
	_assert(is_equal_approx(AudioSynth.recommended_mobile_ui_scale(360, 1.0, Vector2i(2232, 1008)), 1.25), "Folded phone retains DPI scaling")
	_assert(ThemeFactory.eff_font_size(10) == 12, "Opus UI: eff_font_size enforces 12px floor even for 10px inputs")
	var st_quiet: GameState = TurnEngine.create_new_game(data, "tsinghua", "静默月结测试", 2052)
	st_quiet.turn_index = 12
	st_quiet.history = [{"turn": 1}, {"turn": 2}]
	st_quiet.cash = 200000
	st_quiet.last_month_summary = {"net_delta": -1000, "month_cash_delta": -1000, "fixed_cost": 15000}
	var gp_quiet: Dictionary = NoticeFlowController.classify_monthly_gazette_priority(st_quiet, [{"type": "agency_expired"}, {"type": "rent_reindex"}])
	_assert(not bool(gp_quiet.get("interrupt", true)), "Opus B2: routine events and mild loss do not force-interrupt monthly flow")
	_assert(is_equal_approx(OperationsSim.expected_base_q(72.0, 2, 83) + OperationsSim.ITERATION_ALIGN_OFFSET, 86.5), "H1: iteration target preserves predecessor plus V2 step on base_q scale")
	_assert(OperationsSim.expected_base_q(45.0, 2, 83) < 72.0, "H1: gutted team does not receive free generational step bonus")
	var st_cap99: GameState = TurnEngine.create_new_game(data, "tsinghua", "封顶校验", 2037)
	st_cap99.staff = [{"id": 9951, "name": "顶配主程", "role": "software", "room": "lab", "tech_skill": 98, "biz_skill": 80, "loyalty": 95, "monthly_salary": 2000}]
	st_cap99.own_products = [{"id": 1, "name": "前代神作", "category_id": 0, "kind": "software", "version": 1, "weighted_score": 97, "total_sold": 5000, "stock": 10, "unit_cost": 100, "base_price": 900, "sell_price": 900}]
	st_cap99.category_max_version["0"] = 1
	var fc_cap: Dictionary = OperationsSim.project_launch_forecast(st_cap99, data, 0, [4, 3, 3], 9951, 2, 2)
	_assert(int(fc_cap.get("est_high", 100)) <= 99 and int(fc_cap.get("est_low", 100)) <= 97, "H1: V2+ forecast never exceeds 99 score cap")
	var st_a2_cap: GameState = TurnEngine.create_new_game(data, "heir", "终局满分", 2038)
	st_a2_cap.year = 2026
	st_a2_cap.completed_43_years = true
	st_a2_cap.total_own_products_launched = 20
	st_a2_cap.total_premium_products = 0
	_assert(int(ProgressionSim.evaluate_final_score(st_a2_cap, data).get("own_score", 0)) == 9, "A2: mass-spamming 20 non-premium products cannot cap own_score (got 9/18)")
	st_a2_cap.total_premium_products = 19
	_assert(int(ProgressionSim.evaluate_final_score(st_a2_cap, data).get("own_score", 0)) == 18, "A2: sustained premium portfolio reaches full 18/18 own_score")
	# 审查回归：科研地标(store_capacity=0)作总部扩建与改业态不归零、持有税顺序无关、迟交亏本单不自动倾销、安全垫覆盖广宣/负债、批量调价保留领跑溢价
	var st_rd_up: GameState = TurnEngine.create_new_game(data, "researcher", "科研总部扩建", 2039, 3)
	st_rd_up.cash = 5000000
	var cap_b4_rd_up: int = int(st_rd_up.owned_sites[0].get("store_capacity", 0))
	var rd_up_res: Dictionary = EstateSim.upgrade_site(st_rd_up, 3, data)
	_assert(bool(rd_up_res.get("ok", false)) and int(st_rd_up.owned_sites[0].get("store_capacity", 0)) > cap_b4_rd_up, "HQ Zero-Cap Fix: upgrading research HQ (landmark 3) increases store_capacity")
	EstateSim.buy_landmark(st_rd_up, data, 9, "lab")
	var rep_to_hq: Dictionary = EstateSim.repurpose_owned_site(st_rd_up, data, 9, "hq")
	_assert(bool(rep_to_hq.get("ok", false)) and int(EstateSim.get_site_by_landmark(st_rd_up, 9).get("store_capacity", 0)) >= 95, "HQ Zero-Cap Fix: repurposing research tower to HQ keeps >=95 store_capacity")
	var st_hold_rev: GameState = TurnEngine.create_new_game(data, "speculator", "持有税逆序", 2040)
	st_hold_rev.year = 2018
	st_hold_rev.owned_sites = [
		{"landmark_id": 12, "mode": "owned"},
		{"landmark_id": 4, "mode": "owned"},
		{"landmark_id": 1, "mode": "owned"},
	]
	var h_cost_a: int = EstateSim.monthly_holding_cost(st_hold_rev, data)
	st_hold_rev.owned_sites.reverse()
	var h_cost_b: int = EstateSim.monthly_holding_cost(st_hold_rev, data)
	_assert(h_cost_a > 0 and h_cost_a == h_cost_b, "D8-a Order Invariance: monthly_holding_cost is independent of purchase order")
	var st_late_guard: GameState = TurnEngine.create_new_game(data, "heir", "迟交止损", 2041)
	st_late_guard.cash = 500000
	st_late_guard.set_auto_ops_mode(2)
	st_late_guard.agencies = [{"pid": 1, "name": "高成本代理", "cost_price": 750, "retail_price": 1000, "sell_price": 1000, "stock": 30, "stock_cost": 22500, "months_left": 10, "last_month_sold": 20, "retired": false}]
	st_late_guard.pending_orders = [{"id": 9801, "kind": "wholesale", "client_name": "七折迟交户", "product_key": "ag:1", "product_name": "高成本代理", "qty": 20, "unit_price": 650, "original_unit_price": 930, "late": true, "expires_in": 2}]
	var pv_loss: Dictionary = MarketSim.order_fulfill_preview(st_late_guard, st_late_guard.pending_orders[0])
	var ev_loss: Array = []
	MarketSim._run_auto_orders_if_enabled(st_late_guard, ev_loss, data)
	_assert(int(pv_loss.get("true_profit", 0)) < 0 and st_late_guard.pending_orders.size() == 1, "Auto-Orders Loss Guard: mode=2 skips below-cost 70% late orders")
	var res_base: int = MarketSim._auto_ops_safe_reserve(st_late_guard, data)
	st_late_guard.company_ad_tier = 3
	st_late_guard.debt = 5000000
	st_late_guard.debt_monthly_rate = 0.01
	_assert(MarketSim._auto_ops_safe_reserve(st_late_guard, data) > res_base + 50000, "Auto-Ops Reserve: safe reserve accounts for company ads and debt interest")
	var st_leader_opt: GameState = TurnEngine.create_new_game(data, "tsinghua", "领跑定价权", 2042)
	st_leader_opt.reputation = 90
	st_leader_opt.company_ad_tier = 2
	st_leader_opt.rival_products = []
	st_leader_opt.own_products = [{"id": 1, "name": "领跑旗舰", "category_id": 0, "kind": "software", "version": 3, "weighted_score": 95, "base_price": 1000, "sell_price": 1000, "unit_cost": 160, "stock": 200, "awareness": 95.0, "sales_channel": 0}]
	var opt_leader_r: Dictionary = MarketSim.optimize_all_prices(st_leader_opt, data)
	_assert(bool(opt_leader_r.get("ok", false)) and int(st_leader_opt.own_products[0]["sell_price"]) >= 1180, "Pricing Power: optimize_all_prices preserves category-leader premium (>=118% fair price)")

	# Bank loan increases cash & financing_in without changing gross_profit
	var st_ln: GameState = TurnEngine.create_new_game(data, "speculator", "借贷单列", 26203)
	st_ln.owned_sites = []
	st_ln.staff = []
	st_ln.cash = 100000
	st_ln.reset_month_ledger()
	var st_nl: GameState = GameState.from_dict(st_ln.to_dict())
	var ln_r: Dictionary = StockSim.take_bank_loan(st_ln, data, 50000)
	_assert(bool(ln_r["ok"]), "P1-1 Loan: take_bank_loan succeeds")
	TurnEngine.advance_month(st_ln, data)
	TurnEngine.advance_month(st_nl, data)
	_assert(int(st_ln.last_month_summary["gross_profit"]) == int(st_nl.last_month_summary["gross_profit"]) and int(st_ln.last_month_summary["financing_in"]) == 50000 and int(st_ln.last_month_summary["month_cash_delta"]) > int(st_nl.last_month_summary["month_cash_delta"]),
		"P1-1 Loan: financing inflow increases cash & financing_in without inflating gross_profit")

	# 3d. P2-2 首发铺货与 IPO 资产快照核对
	var st_p22: GameState = TurnEngine.create_new_game(data, "speculator", "资产透明", 26204)
	st_p22.cash = 500000
	st_p22.staff.append({"id": 7701, "name": "主程甲", "role": "software", "room": "lab", "tech_skill": 82, "biz_skill": 50, "loyalty": 85, "monthly_salary": 600})
	OperationsSim.start_project(st_p22, data, 0, "透明办公 1.0", [4, 3, 3], 7701)
	st_p22.active_projects[0]["progress"] = 85.0
	var nw_pre_l: int = st_p22.net_worth(data)
	var cash_pre_l: int = st_p22.cash
	var er_l: Dictionary = OperationsSim.early_release_project(st_p22, data, int(st_p22.active_projects[0]["id"]))
	var nw_post_l: int = st_p22.net_worth(data)
	_assert(bool(er_l["ok"]) and int(er_l.get("init_stock_cost", 0)) > 0 and st_p22.cash == cash_pre_l and (nw_post_l - nw_pre_l) == int(er_l["init_stock_cost"]),
		"P2-2 Launch Snapshot: initial stock value reconciles exact net_worth delta (%d == %d)" % [nw_post_l - nw_pre_l, int(er_l.get("init_stock_cost", 0))])
	st_p22.year = 1995
	st_p22.month = 6
	st_p22.turn_index = 137
	st_p22.cash = 5000000
	st_p22.reputation = 80
	st_p22.total_own_products_launched = 3
	st_p22.reset_month_ledger()
	var ab_pre_ipo: Dictionary = st_p22.asset_breakdown(data)
	var ipo_r: Dictionary = StockSim.execute_ipo(st_p22, data)
	var ab_post_ipo: Dictionary = st_p22.asset_breakdown(data)
	_assert(bool(ipo_r["ok"]) and (int(ab_post_ipo["cash"]) - int(ab_pre_ipo["cash"])) == int(ipo_r["raised"]) and (int(ab_post_ipo["stock_value"]) - int(ab_pre_ipo["stock_value"])) == int(ipo_r["founder_equity_val"]) and (int(ab_post_ipo["gross_net_worth"]) - int(ab_pre_ipo["gross_net_worth"])) == int(ipo_r["raised"]) + int(ipo_r["founder_equity_val"]) and float(ab_post_ipo.get("founder_equity_pct", 1.0)) < 0.90 and int(st_p22.month_ledger.get("financing_in", 0)) == int(ipo_r["raised"]) and int(st_p22.month_ledger.get("sales_revenue", 0)) == 0,
		"P2-2 IPO Snapshot: cash raised & founder equity reconcile gross_net_worth with real public float dilution")

	# 3e. P2-1 托管例外提示（普通月份无噪音；冲突/临期积货才提示）
	var st_ex: GameState = TurnEngine.create_new_game(data, "speculator", "托管例外", 26205)
	_assert(MarketSim.auto_restock_exceptions(st_ex, data).is_empty(), "P2-1 Exceptions: normal month produces zero alerts")
	st_ex.agencies.append({"pid": 99, "name": "临期滞销机", "cost_price": 500, "sell_price": 800, "stock": 60, "stock_cost": 30000, "months_left": 1, "last_month_sold": 8, "retired": false})
	var ex_res: Array = MarketSim.auto_restock_exceptions(st_ex, data)
	_assert(ex_res.size() == 1 and String((ex_res[0] as Dictionary)["kind"]) == "expiring_overstock", "P2-1 Exceptions: detects expiring overstock cleanly")
	# 无尽模式常青代理（retire_month >= 516）在 2027 之后不退市，不得误报「停产退市」积货（与 is_catalog_retired 同口径）
	var ever_pid: int = 94
	var ever_retire: int = int((data.catalog_by_pid.get(ever_pid, {}) as Dictionary).get("retire_month", 0))
	st_ex.endless_mode = true
	st_ex.turn_index = ever_retire
	st_ex.agencies.append({"pid": ever_pid, "name": "常青现代整机", "cost_price": 500, "sell_price": 800, "stock": 60, "stock_cost": 30000, "months_left": 12, "last_month_sold": 8, "retired": false})
	var ever_flags: int = 0
	for ex_e in MarketSim.auto_restock_exceptions(st_ex, data):
		if String((ex_e as Dictionary).get("kind", "")) == "expiring_overstock" and int((ex_e as Dictionary).get("pid", -1)) == ever_pid:
			ever_flags += 1
	_assert(ever_retire >= 516 and ever_flags == 0, "P2-1 Exceptions: endless-mode evergreen catalog (retire_month %d) is never flagged as expiring overstock (got %d)" % [ever_retire, ever_flags])

	# 3f. P2 读档 month_ledger 缺桶迁移（保留旧桶数值并补齐全部模板键）
	var partial_d: Dictionary = st_ex.to_dict()
	partial_d["month_ledger"] = {"sales_revenue": 12345}
	var st_mig: GameState = GameState.from_dict(partial_d)
	var tmpl_keys: Array = GameState.new_month_ledger().keys()
	var all_ledger_keys: bool = int(st_mig.month_ledger.get("sales_revenue", 0)) == 12345
	for lk in tmpl_keys:
		if not st_mig.month_ledger.has(lk) or not (st_mig.month_ledger[lk] is int):
			all_ledger_keys = false
			break
	_assert(all_ledger_keys, "P2 Ledger Migration: partial month_ledger save fills missing template keys as int")

	# 3g. 投资现金流账桶闭环（地产/股票归入 investing_in/out，不污染毛利且 other_cash_net == 0）
	var st_inv: GameState = TurnEngine.create_new_game(data, "speculator", "投资账桶", 26206)
	st_inv.cash = 500000
	st_inv.year = 1991
	st_inv.turn_index = 84
	st_inv.reset_month_ledger()
	var open_st_id: int = -1
	for sc in st_inv.stocks:
		if int(sc.get("unlock_year", 1984)) <= st_inv.year:
			open_st_id = int(sc.get("id", -1))
			break
	var buy_st_r: Dictionary = StockSim.buy_stock(st_inv, open_st_id, 100) if open_st_id >= 0 else {"ok": false}
	var up_fac_r: Dictionary = EstateSim.upgrade_office_facility(st_inv, "lab")
	TurnEngine.advance_month(st_inv, data)
	var sum_inv: Dictionary = st_inv.last_month_summary
	_assert(bool(buy_st_r.get("ok", false)) and bool(up_fac_r.get("ok", false)) and int(sum_inv.get("investing_out", 0)) > 0 and int(sum_inv.get("other_cash_net", -1)) == 0,
		"P2 Investing Ledger: stock buy + facility capex reconcile under investing_out with other_cash_net==0 (got out=%d other=%d)" % [int(sum_inv.get("investing_out", 0)), int(sum_inv.get("other_cash_net", -1))])

	# 3g2. 经营费用桶：签约金/猎头/培训/公关等日常支出必须进 operating_expense，不得污染 other_cash_net
	var st_opx: GameState = TurnEngine.create_new_game(data, "engineer", "经营费用桶", 26207)
	st_opx.cash = 800000
	st_opx.year = 1993
	st_opx.turn_index = 108
	var opx_cands: Array = TalentSim.market_candidates(st_opx, data)
	var opx_hire: Dictionary = TalentSim.hire_talent(st_opx, data, int(opx_cands[0]["id"]), "lab") if not opx_cands.is_empty() else {"ok": false}
	st_opx.reset_month_ledger()
	var opx_before: int = st_opx.cash
	var train_r: Dictionary = NpcEventSim.train_staff(st_opx, int(st_opx.staff[0]["id"])) if bool(opx_hire.get("ok", false)) else {"ok": false}
	var opx_paid: int = opx_before - st_opx.cash
	var opx_bucket: int = int(st_opx.month_ledger.get("operating_expense", 0))
	_assert(bool(train_r.get("ok", false)) and opx_paid > 0 and opx_bucket == opx_paid,
		"P2 Operating Expense Ledger: staff training cash outflow lands in operating_expense (paid=%d bucket=%d)" % [opx_paid, opx_bucket])

	# 3g2b. 评级阈值契约：满分 110，加入「实业根基」分项后按实测分布重标定
	# （实测 casual 72-75 -> A，basic 79-85 -> S，partial 88-93 -> SS，full 96-99 -> SSS）
	_assert(ProgressionSim.GRADE_SSS > ProgressionSim.GRADE_SS and ProgressionSim.GRADE_SS > ProgressionSim.GRADE_S and ProgressionSim.GRADE_S > ProgressionSim.GRADE_A and ProgressionSim.GRADE_A > ProgressionSim.GRADE_B and ProgressionSim.GRADE_B > 0,
		"P2 Grade Thresholds: SSS>SS>S>A>B>0 strictly decreasing (%d>%d>%d>%d>%d)" % [ProgressionSim.GRADE_SSS, ProgressionSim.GRADE_SS, ProgressionSim.GRADE_S, ProgressionSim.GRADE_A, ProgressionSim.GRADE_B])
	_assert(75 >= ProgressionSim.GRADE_A and 79 >= ProgressionSim.GRADE_S and 85 < ProgressionSim.GRADE_SS and 88 >= ProgressionSim.GRADE_SS and 93 < ProgressionSim.GRADE_SSS and 96 >= ProgressionSim.GRADE_SSS,
		"P2 Grade Distinction: casual(72..75)->A, basic(79..85)->S, partial(88..93)->SS, full(96+)->SSS (SSS>=%d SS>=%d S>=%d A>=%d)" % [ProgressionSim.GRADE_SSS, ProgressionSim.GRADE_SS, ProgressionSim.GRADE_S, ProgressionSim.GRADE_A])
	_assert(ProgressionSim.GRADE_SSS <= ProgressionSim.SCORE_MAX,
		"P2 Grade Reachability: SSS threshold must be reachable within SCORE_MAX=%d (got %d)" % [ProgressionSim.SCORE_MAX, ProgressionSim.GRADE_SSS])

	# 3g3. 非经营损益桶：偶发流入/流出（诉讼获赔、峰会奖金等）必须进 non_operating，不得抬高 other_operating_rev（会影响股价估值）
	var st_nop: GameState = TurnEngine.create_new_game(data, "engineer", "非经营损益桶", 26208)
	st_nop.reset_month_ledger()
	var nop_before: int = st_nop.cash
	ProgressionSim.evaluate_annual_awards(st_nop, data, [])
	var nop_gain: int = st_nop.cash - nop_before
	var nop_bucket: int = int(st_nop.month_ledger.get("non_operating", 0))
	var nop_leak: int = int(st_nop.month_ledger.get("other_operating_rev", 0))
	_assert(nop_gain == 0 or (nop_bucket == nop_gain and nop_leak == 0),
		"P2 Non-Operating Ledger: annual award cash lands in non_operating only, never other_operating_rev (gain=%d bucket=%d leak=%d)" % [nop_gain, nop_bucket, nop_leak])

	# 3g4. 账桶全覆盖硬证明：长跑 18 个月，每个月 other_cash_net 必须恒为 0（任何 >0 都意味着有现金变动漏记账桶）
	var st_cov: GameState = TurnEngine.create_new_game(data, "trader", "账桶全覆盖", 26209)
	var cov_max_other: int = 0
	var cov_months: int = 0
	for _ci in range(18):
		TurnEngine.advance_month(st_cov, data)
		cov_months += 1
		cov_max_other = maxi(cov_max_other, absi(int(st_cov.last_month_summary.get("other_cash_net", 0))))
	_assert(cov_months == 18 and cov_max_other == 0,
		"P2 Ledger Coverage: 18-month run keeps other_cash_net residual at exactly 0 every month (max_abs=%d)" % cov_max_other)

	# 3h. 同种子连续跑 12 个月 vs 第 6 月存读档再跑 6 个月确定性等价验证
	var st_det_a: GameState = TurnEngine.create_new_game(data, "engineer", "确定性甲", 26299)
	var st_det_b: GameState = TurnEngine.create_new_game(data, "engineer", "确定性甲", 26299)
	for _dm in range(6):
		TurnEngine.advance_month(st_det_a, data)
		TurnEngine.advance_month(st_det_b, data)
	var det_path: String = "user://test_det_roundtrip.json"
	var det_saved: bool = st_det_b.save_to_file(det_path)
	var st_det_b2: GameState = GameState.load_from_file(det_path)
	if st_det_b2 != null:
		for _dm2 in range(6):
			TurnEngine.advance_month(st_det_a, data)
			TurnEngine.advance_month(st_det_b2, data)
	_assert(det_saved and st_det_b2 != null and st_det_a.cash == st_det_b2.cash and st_det_a.net_worth(data) == st_det_b2.net_worth(data) and st_det_a.reputation == st_det_b2.reputation and st_det_a.turn_index == st_det_b2.turn_index,
		"Save/Load Determinism: 6m+save/load+6m matches continuous 12m exactly (cash %d vs %d)" % [st_det_a.cash, st_det_b2.cash if st_det_b2 != null else -1])

	# 4. Retired agency restock blocked
	var avail0: Array = MarketSim.available_catalog(st_aud, data)
	var pid0: int = int(avail0[0]["pid"]) if not avail0.is_empty() else 0
	var s_ag: Dictionary = MarketSim.sign_agency(st_aud, data, pid0, 10)
	_assert(bool(s_ag["ok"]) and not st_aud.agencies.is_empty(), "Sign starter agency failed")
	st_aud.agencies[0]["retired"] = true
	_assert(not bool(MarketSim.restock_agency(st_aud, pid0, 50)["ok"]), "Retired agency must not allow restock")

	# 5. Zero-cost morale_proposal choice prevents <¥800 deadlock
	st_aud.cash = 100
	st_aud.pending_npc_event = {
		"kind": "morale_proposal", "staff_id": -1, "staff_name": "测试员",
		"choices": [
			{"label": "沙龙", "action": "team_salon", "cost": 3000},
			{"label": "慰问", "action": "personal_care", "cost": 800},
			{"label": "免费表彰", "action": "encourage_free", "cost": 0},
		],
	}
	var free_npc: Dictionary = NpcEventSim.apply_npc_choice(st_aud, 2)
	_assert(bool(free_npc["ok"]) and st_aud.pending_npc_event.is_empty(), "morale_proposal zero-cost choice must resolve cleanly at low cash")

	# Verify lawsuit resolution
	st.active_lawsuits.append({"id": 99, "kind": "plaintiff", "opponent": "山寨公司", "reason": "抄袭代码", "claim_amount": 80000, "months_left": 2})
	var law_res: Dictionary = RivalrySim.resolve_lawsuit(st, 99, "settle", rng)
	_assert(bool(law_res["ok"]) and st.lawsuits_won >= 1, "Lawsuit settle failed")

	# Verify V2 multi-slot save/load roundtrip preserves all new fields
	var sv_path: String = "user://test_v2_complete_slot.json"
	_assert(st.save_to_file(sv_path), "Save V2 state failed")
	var ld: GameState = GameState.load_from_file(sv_path)
	_assert(ld != null and ld.stocks.size() == st.stocks.size() and ld.legal_shield_active and ld.spy_ops_done == 2 and ld.lawsuits_won >= 1, "V2 save/load mismatch")
	var meta: Dictionary = GameState.slot_meta(sv_path)
	_assert(bool(meta.get("exists", false)) and String(meta.get("company_name", "")) == "中关村先锋", "Slot meta check failed")

	# Legacy v2.5/v2.6.0 save migration drill (no stock_cost / month_cash_open / month_ledger / init_stock)
	var leg_path: String = "user://test_legacy_v25_migration.json"
	var leg_dict: Dictionary = st.to_dict()
	leg_dict.erase("month_cash_open")
	leg_dict.erase("month_ledger")
	leg_dict.erase("last_expo_turn")
	leg_dict["cash"] = 250000
	leg_dict["agencies"] = [{
		"pid": 0, "name": "旧档代理机", "vendor": "老厂", "category_id": 0,
		"cost_price": 400, "wholesale_price": 520, "retail_price": 680, "sell_price": 680, "max_price": 900,
		"stock": 25, "quality": 35, "months_left": 8, "total_sold": 10, "total_revenue": 6800,
	}]
	leg_dict["own_products"] = [{
		"id": 1, "name": "旧档办公 1.0", "category_id": 0, "kind": "software", "version": 1,
		"weighted_score": 76, "unit_cost": 200, "base_price": 800, "sell_price": 800,
		"stock": 30, "age_months": 3, "total_sold": 20, "total_revenue": 16000,
	}]
	var lf: FileAccess = FileAccess.open(leg_path, FileAccess.WRITE)
	_assert(lf != null, "Legacy Migration: open legacy json file for write")
	if lf != null:
		lf.store_string(JSON.stringify(leg_dict, "\t"))
		lf.close()
	var st_leg: GameState = GameState.load_from_file(leg_path)
	_assert(st_leg != null and st_leg.month_cash_open == 250000 and st_leg.total_inventory_cost() == (25 * 400 + 30 * 200),
		"Legacy Migration: restores opening cash & falls back inventory cost accurately (%d)" % (st_leg.total_inventory_cost() if st_leg != null else -1))
	for _lm_i in range(3):
		if not st_leg.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st_leg, 0)
		if not st_leg.pending_npc_event.is_empty():
			NpcEventSim.apply_npc_choice(st_leg, 0)
		TurnEngine.advance_month(st_leg, data)
	_assert(st_leg.last_month_summary.has("gross_profit") and st_leg.last_month_summary.has("month_cash_delta") and st_leg.last_month_summary.has("inventory_cost_end"),
		"Legacy Migration: advancing 3 months emits complete unified ledger fields")
	_assert(st_leg.save_to_file(leg_path) and GameState.load_from_file(leg_path) != null, "Legacy Migration: re-saving migrated state roundtrips cleanly")
	for tmp_p in [sv_path, sv_path + ".bak", sv_path + ".tmp", sv_path + ".old", leg_path, leg_path + ".bak", leg_path + ".tmp", leg_path + ".old"]:
		var abs_p: String = ProjectSettings.globalize_path(tmp_p)
		if FileAccess.file_exists(tmp_p):
			DirAccess.remove_absolute(abs_p)

	# 1c. Stage 1 Targeted Fix Assertions:
	# (a) StockSim.buy_stock includes buy fee in avg_cost so immediate buy+sell realized profit reflects both fees
	var st_fee: GameState = TurnEngine.create_new_game(data, "heir", "手续费均价校验", 202605)
	st_fee.year = 1991
	st_fee.month = 1
	st_fee.turn_index = 84
	st_fee.cash = 500000
	ProgressionSim.sync_feature_unlocks(st_fee, [])
	var fee_stk: Dictionary = st_fee.stocks[0]
	var fee_sid: int = int(fee_stk["id"])
	fee_stk["price"] = 100.0
	var cash_pre_rt: int = st_fee.cash
	var buy_rt: Dictionary = StockSim.buy_stock(st_fee, fee_sid, 1000)
	_assert(bool(buy_rt["ok"]) and is_equal_approx(float(fee_stk["avg_cost"]), 100.20), "Stage 1: StockSim.buy_stock includes buy fee in avg_cost (got %.2f)" % float(fee_stk["avg_cost"]))
	var sell_rt: Dictionary = StockSim.sell_stock(st_fee, fee_sid, 1000)
	var cash_loss_rt: int = st_fee.cash - cash_pre_rt
	_assert(bool(sell_rt["ok"]) and st_fee.stock_realized_profit == -400 and st_fee.stock_realized_profit == cash_loss_rt, "Stage 1: immediate buy+sell realized profit reflects both buy & sell fees (pnl=%d cash_delta=%d)" % [st_fee.stock_realized_profit, cash_loss_rt])

	# (b) TurnEngine.advance_month aggregates multi-product catalog retires (turn 48) and unlocks (turn 108) without dropping
	var expected_ret_48: int = 0
	var expected_unl_108: int = 0
	for cp_item in data.catalog_products:
		if int(cp_item.get("retire_month", -1)) == 48:
			expected_ret_48 += 1
		if int(cp_item.get("release_month", -1)) == 108:
			expected_unl_108 += 1
	_assert(expected_ret_48 >= 2, "Stage 1 precondition: turn 48 has multi-product retirements (got %d)" % expected_ret_48)
	var st_agg: GameState = TurnEngine.create_new_game(data, "heir", "批量上下架验证", 202606)
	st_agg.cash = 500000
	st_agg.year = 1987
	st_agg.month = 12
	st_agg.turn_index = 47
	var evs_48: Array = TurnEngine.advance_month(st_agg, data)
	var ret_agg_ev: Dictionary = {}
	for ev_i in evs_48:
		if String(ev_i.get("type", "")) == "catalog_retired":
			ret_agg_ev = ev_i
	_assert(not ret_agg_ev.is_empty() and String(ret_agg_ev.get("text", "")).find("等 %d 款" % expected_ret_48) != -1, "Stage 1: turn 48 aggregates all %d retired products cleanly (%s)" % [expected_ret_48, String(ret_agg_ev.get("text", ""))])
	if expected_unl_108 >= 2:
		st_agg.year = 1992
		st_agg.month = 12
		st_agg.turn_index = 107
		var evs_108: Array = TurnEngine.advance_month(st_agg, data)
		var unl_agg_ev: Dictionary = {}
		for ev_u in evs_108:
			if String(ev_u.get("type", "")) == "catalog_unlock":
				unl_agg_ev = ev_u
		_assert(not unl_agg_ev.is_empty() and String(unl_agg_ev.get("text", "")).find("等 %d 款" % expected_unl_108) != -1, "Stage 1: turn 108 aggregates all %d unlocked products cleanly (%s)" % [expected_unl_108, String(unl_agg_ev.get("text", ""))])

	# (b2) 无尽模式下常青现代货架（retire_month >= 516）持续供应：到月的「停产退市」新闻不得误报（与 is_catalog_retired 同口径），
	#      而 516 之前的正常退市新闻照常播报
	var ever_retire_months: Array = []
	for cp_ever in data.catalog_products:
		var cp_ever_ret: int = int(cp_ever.get("retire_month", -1))
		if cp_ever_ret >= 516 and not ever_retire_months.has(cp_ever_ret):
			ever_retire_months.append(cp_ever_ret)
	ever_retire_months.sort()
	_assert(ever_retire_months.size() >= 1 and int(ever_retire_months[0]) == 516, "Stage 1 precondition: evergreen catalog retires from turn 516 on (got %s)" % str(ever_retire_months))
	var st_ever: GameState = TurnEngine.create_new_game(data, "heir", "无尽常青退市", 26210, 1, "1984", false, true)
	st_ever.cash = 500000
	var ever_bogus_news: int = 0
	for ever_m in ever_retire_months:
		var ever_prev: int = int(ever_m) - 1
		st_ever.year = 1984 + floori(ever_prev / 12.0)
		st_ever.month = ever_prev % 12 + 1
		st_ever.turn_index = ever_prev
		for ev_ever in TurnEngine.advance_month(st_ever, data):
			if String(ev_ever.get("type", "")) == "catalog_retired":
				ever_bogus_news += 1
	_assert(ever_bogus_news == 0, "Stage 1: endless mode announces no catalog retirement for evergreen products at turns %s (got %d)" % [str(ever_retire_months), ever_bogus_news])
	var st_ever_ctl: GameState = TurnEngine.create_new_game(data, "heir", "无尽正常退市", 26211, 1, "1984", false, true)
	st_ever_ctl.cash = 500000
	st_ever_ctl.year = 1987
	st_ever_ctl.month = 12
	st_ever_ctl.turn_index = 47
	var ever_ctl_ev: Dictionary = {}
	for ev_ectl in TurnEngine.advance_month(st_ever_ctl, data):
		if String(ev_ectl.get("type", "")) == "catalog_retired":
			ever_ctl_ev = ev_ectl
	_assert(not ever_ctl_ev.is_empty() and String(ever_ctl_ev.get("text", "")).find("等 %d 款" % expected_ret_48) != -1, "Stage 1: endless mode still announces the normal turn-48 retirements (%s)" % String(ever_ctl_ev.get("text", "")))

	# (c) NpcEventSim.apply_npc_choice for boost_rd/boost_sales when staff already fired does NOT deduct cash and closes cleanly
	var st_fired: GameState = TurnEngine.create_new_game(data, "heir", "离职事件校验", 202607)
	st_fired.cash = 80000
	var f_cands: Array = TalentSim.available_candidates(st_fired, data)
	var f_tid: int = int(f_cands[0]["id"])
	TalentSim.hire_talent(st_fired, data, f_tid, "lab")
	TalentSim.fire_talent(st_fired, f_tid)
	var cash_f0: int = st_fired.cash
	var res_f0: int = st_fired.npc_events_resolved
	st_fired.pending_npc_event = {
		"kind": "rd_breakthrough", "staff_id": f_tid, "staff_name": "已离职研发",
		"choices": [{"label": "批准攻坚预算", "action": "boost_rd", "cost": 6000}],
	}
	var r_fired_rd: Dictionary = NpcEventSim.apply_npc_choice(st_fired, 0)
	_assert(bool(r_fired_rd["ok"]) and st_fired.cash == cash_f0 and st_fired.pending_npc_event.is_empty() and st_fired.npc_events_resolved == res_f0 + 1, "Stage 1: fired-staff boost_rd closes cleanly without deducting cash")
	st_fired.pending_npc_event = {
		"kind": "sales_opportunity", "staff_id": f_tid, "staff_name": "已离职销售",
		"choices": [{"label": "批准展台预算", "action": "boost_sales", "cost": 4500}],
	}
	var r_fired_sl: Dictionary = NpcEventSim.apply_npc_choice(st_fired, 0)
	_assert(bool(r_fired_sl["ok"]) and st_fired.cash == cash_f0 and st_fired.pending_npc_event.is_empty() and st_fired.npc_events_resolved == res_f0 + 2, "Stage 1: fired-staff boost_sales closes cleanly without deducting cash")

	# (d) NpcEventSim.rival_ceo_name maps renamed 博雅照排公司 to 王教授（首席顾问）
	_assert(NpcEventSim.rival_ceo_name({"id": 2, "name": "博雅照排公司"}) == "王教授（首席顾问）", "Stage 1: rival_ceo_name returns 王教授（首席顾问） for 博雅照排公司")

	# 1c. Audit regression tests (salvage 1x, winter arbitrage, ledger parity, flash-sale reset, pricing, rd_bonus cap, ProfileStore safety)
	# (1) Own-product auto-retirement salvage credits cash & ledger exactly once (not 2x)
	var st_sal: GameState = TurnEngine.create_new_game(data, "tsinghua", "残值校验", 7001)
	st_sal.auto_restock_enabled = false
	st_sal.own_products.append({
		"id": 901, "name": "旧版系统 1.0", "category_id": 0, "kind": "software",
		"sell_price": 500, "fair_price": 500, "unit_cost": 100, "stock": 20, "stock_cost": 2000,
		"weighted_score": 60, "age_months": 200, "awareness": 10.0, "ad_tier": 0, "channel": 0,
		"bug_risk": 0, "version": 1, "peak_monthly_sales": 0,
	})
	st_sal.reset_month_ledger()
	var sal_cash0: int = st_sal.cash
	var sal_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	sal_rng.seed = 7001
	var sal_ev: Array = []
	var sal_res: Dictionary = MarketSim.settle_monthly_market(st_sal, data, sal_rng, sal_ev)
	var sal_rev: int = int(sal_res.get("revenue", 0))
	var sal_cash_gain: int = st_sal.cash - sal_cash0
	_assert(st_sal.own_products.is_empty(), "Audit #1: expired own product auto-retires")
	_assert(sal_cash_gain == sal_rev, "Audit #1: own-product retirement salvage credits cash once (gain=%d rev=%d)" % [sal_cash_gain, sal_rev])
	_assert(int(st_sal.month_ledger.get("sales_revenue", 0)) == sal_rev, "Audit #1: sales_revenue ledger matches settled revenue")

	# (2) Winter buy/sell arbitrage impossible + purchase rep deduplicated
	var st_win: GameState = TurnEngine.create_new_game(data, "speculator", "寒冬校验", 7002)
	st_win.year = 2008
	st_win.month = 6
	st_win.cash = 100000000
	var lm_win: Dictionary = data.landmarks_by_id[2] as Dictionary
	var win_cash0: int = st_win.cash
	var win_rep0: int = st_win.reputation
	var r_buy1: Dictionary = EstateSim.buy_landmark(st_win, data, 2, "hq")
	var buy_spent: int = win_cash0 - st_win.cash
	var rep_after_b1: int = st_win.reputation
	var est_sale_w: int = EstateSim.estimate_sale_price(lm_win, "owned", 2008, 6)
	_assert(bool(r_buy1["ok"]) and est_sale_w < buy_spent, "Audit #2: winter sale price (%d) < winter buy price (%d)" % [est_sale_w, buy_spent])
	var r_sell1: Dictionary = EstateSim.sell_owned_site(st_win, data, 2)
	_assert(bool(r_sell1["ok"]) and st_win.cash < win_cash0, "Audit #2: winter buy->sell round-trip produces net loss (no arbitrage)")
	var r_buy2: Dictionary = EstateSim.buy_landmark(st_win, data, 2, "hq")
	_assert(bool(r_buy2["ok"]) and rep_after_b1 > win_rep0 and st_win.reputation == rep_after_b1, "Audit #2: repeat buy of same landmark awards +0 extra rep")

	# (3) Ledger parity: sign_agency, restock_and_fulfill_order, era-event debt split, rival_bid_sell COGS
	var st_led: GameState = TurnEngine.create_new_game(data, "speculator", "账本校验", 7003)
	st_led.cash = 500000
	st_led.reset_month_ledger()
	var c0_ag: int = st_led.cash
	var cat_avail: Array = MarketSim.available_catalog(st_led, data)
	var ag_pid: int = int(cat_avail[0]["pid"])
	var r_ag: Dictionary = MarketSim.sign_agency(st_led, data, ag_pid, 20)
	var spent_ag: int = c0_ag - st_led.cash
	var rec_ag: int = int(st_led.month_ledger.get("operating_expense", 0)) + int(st_led.month_ledger.get("inventory_purchase", 0))
	_assert(bool(r_ag["ok"]) and spent_ag == rec_ag, "Audit #6: sign_agency cash spent (%d) == opex+inv_purchase (%d)" % [spent_ag, rec_ag])

	st_led.reset_month_ledger()
	var ag_obj: Dictionary = st_led.agencies[0]
	ag_obj["stock"] = 0
	st_led.pending_orders = [{"id": 501, "product_key": "ag:%d" % ag_pid, "product_name": String(ag_obj["name"]), "qty": 10, "unit_price": int(ag_obj["sell_price"]), "client_name": "测试单位", "expires_in": 2}]
	var c0_ord: int = st_led.cash
	var r_ord: Dictionary = MarketSim.restock_and_fulfill_order(st_led, 501)
	var ord_inv: int = int(st_led.month_ledger.get("inventory_purchase", 0))
	var ord_rev: int = int(st_led.month_ledger.get("sales_revenue", 0))
	_assert(bool(r_ord["ok"]) and (st_led.cash - c0_ord) == (ord_rev - ord_inv), "Audit #6: restock_and_fulfill_order records inventory_purchase once")

	st_led.reset_month_ledger()
	st_led.pending_era_event = {"id": "test_loan_ev", "title": "测试信贷", "choices": [{"label": "借贷", "cash": 50000, "debt": 30000}]}
	var d0_era: int = st_led.debt
	var r_era: Dictionary = ProgressionSim.apply_era_choice(st_led, 0)
	_assert(bool(r_era["ok"]) and st_led.debt == d0_era + 30000 and st_led.debt_cycle_peak >= st_led.debt, "Audit #6/#17: era choice add_debt updates debt_cycle_peak")
	_assert(int(st_led.month_ledger.get("financing_in", 0)) == 30000 and int(st_led.month_ledger.get("non_operating", 0)) == 20000, "Audit #6: era choice splits financing_in and non_operating cleanly")

	# (4) Raising agency price clears flash_sale_months
	ag_obj["flash_sale_months"] = 2
	var cur_ag_p: int = int(ag_obj["sell_price"])
	var r_pr_up: Dictionary = MarketSim.set_agency_price(st_led, ag_pid, cur_ag_p + 100)
	_assert(bool(r_pr_up["ok"]) and int(ag_obj.get("flash_sale_months", -1)) == 0, "Audit #9a: raising agency price clears active flash_sale_months")

	# (5) best_price_ratio increases monotonically with cost_ratio and fee_rate
	var br_low_c: float = MarketSim.best_price_ratio(1.0, 0.20, 0.0)
	var br_hi_c: float = MarketSim.best_price_ratio(1.0, 0.70, 0.0)
	var br_no_fee: float = MarketSim.best_price_ratio(1.0, 0.40, 0.0)
	var br_hi_fee: float = MarketSim.best_price_ratio(1.0, 0.40, 0.15)
	_assert(br_hi_c > br_low_c, "Audit #13: best_price_ratio rises with cost_ratio (%.3f > %.3f)" % [br_hi_c, br_low_c])
	_assert(br_hi_fee > br_no_fee, "Audit #13: best_price_ratio rises with channel fee_rate (%.3f > %.3f)" % [br_hi_fee, br_no_fee])

	# (6) state.rd_bonus respects GameState.RD_BONUS_CAP
	var st_cap: GameState = TurnEngine.create_new_game(data, "tsinghua", "研发上限校验", 7004)
	st_cap.year = 1998
	st_cap.cash = 5000000
	st_cap.reputation = 80
	st_cap.rd_bonus = GameState.RD_BONUS_CAP - 0.01
	var r_sum: Dictionary = RivalrySim.host_industry_summit(st_cap)
	_assert(bool(r_sum["ok"]) and st_cap.rd_bonus <= GameState.RD_BONUS_CAP + 0.0001, "Audit #14: host_industry_summit caps rd_bonus at RD_BONUS_CAP (%.3f)" % st_cap.rd_bonus)

	# (7) ProfileStore sanitizes corrupted hall_of_fame and unlocks run achievements
	var tmp_prof: String = "user://_audit_test_profile.cfg"
	var bad_cfg: ConfigFile = ConfigFile.new()
	bad_cfg.set_value("profile", "hall_of_fame", ["corrupted_string", 12345, {"company_name": "正常科技", "score": 88}])
	bad_cfg.save(tmp_prof)
	var loaded_p: Dictionary = ProfileStore.load_profile(tmp_prof)
	var clean_hof: Array = loaded_p.get("hall_of_fame", []) as Array
	_assert(clean_hof.size() == 1 and String((clean_hof[0] as Dictionary).get("company_name", "")) == "正常科技", "Audit #15b: ProfileStore drops non-Dictionary hall_of_fame entries")
	var st_ach: GameState = TurnEngine.create_new_game(data, "speculator", "成就校验", 7005)
	st_ach.cash = 2000000
	st_ach.ipo_completed = true
	st_ach.total_own_products_launched = 1
	var new_achs: Array[String] = ProfileStore.evaluate_run_achievements(st_ach, data, {}, tmp_prof)
	_assert(new_achs.has("ach_first_million") and new_achs.has("ach_first_own_prod") and new_achs.has("ach_ipo_bell"), "Audit #16: ProfileStore evaluates core run achievements (%s)" % str(new_achs))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_prof))

	# 2. Multi-route 43-year (516 months, 1984 -> 2026) doctrine-differentiated balance simulations!
	var routes: Array = [
		{"id": "speculator", "doctrine": "industrial", "name": "实业自持+门店工厂线", "seed": 1984},
		{"id": "tsinghua", "doctrine": "tech", "name": "高校极客技术标准线", "seed": 1988},
		{"id": "comeback", "doctrine": "capital", "name": "高利贷资本寒冬并购线", "seed": 1992},
	]
	for rt in routes:
		var doc_plan: String = String(rt["doctrine"])
		var sim_st: GameState = _run_43_year_route(data, String(rt["id"]), int(rt["seed"]), doc_plan)
		var ev_final: Dictionary = ProgressionSim.evaluate_final_score(sim_st, data)
		var total_own_p: int = maxi(sim_st.own_products.size(), sim_st.total_own_products_launched)
		print("[43Y Route: %s] End=%s Completed43Y=%s Bankrupt=%s Doc=%s Cash=%s NetWorth=%s OwnProd=%d(Live=%d) IPO=%s SelfHold=%s Std=%d MA=%d Milestones=%d/%d Grade=%s Tag=%s" % [
			String(rt["name"]), sim_st.date_string(), str(sim_st.completed_43_years), str(sim_st.bankrupt), sim_st.doctrine,
			ThemeFactory.fmt_compact_money(sim_st.cash), ThemeFactory.fmt_compact_money(sim_st.net_worth(data)),
			total_own_p, sim_st.own_products.size(), str(sim_st.ipo_completed), str(bool(ev_final.get("ind_self_hold", false))),
			sim_st.standards_held.size(), sim_st.ma_deals_done,
			sim_st.achieved_milestones.size(), data.milestones.size(), String(ev_final["grade"]), String(ev_final.get("archetype_tag", ""))
		])
		_assert(not sim_st.bankrupt, "Route %s went bankrupt!" % String(rt["name"]))
		_assert(sim_st.completed_43_years, "Route %s did not complete 43 years!" % String(rt["name"]))
		_assert(sim_st.doctrine == doc_plan, "Route %s should lock doctrine=%s (got %s)" % [String(rt["name"]), doc_plan, sim_st.doctrine])
		if doc_plan == "capital":
			_assert(sim_st.ipo_completed, "Capital route %s must reach IPO within 43 years" % String(rt["name"]))
		elif doc_plan == "industrial":
			_assert((not sim_st.ipo_completed) and bool(ev_final.get("ind_self_hold", false)) and int(ev_final.get("ipo_score", 0)) == 8,
				"Industrial route %s may stay unlisted and earn full 8pt self-holding credit (ipo=%s self_hold=%s pts=%d)" % [String(rt["name"]), str(sim_st.ipo_completed), str(ev_final.get("ind_self_hold", false)), int(ev_final.get("ipo_score", 0))])
		elif doc_plan == "tech":
			_assert(sim_st.agencies.size() <= 3, "Tech route %s keeps agency shelf lean <=3 (got %d)" % [String(rt["name"]), sim_st.agencies.size()])
		_assert(total_own_p >= 6, "Route %s should develop multiple products across eras (got %d)" % [String(rt["name"]), total_own_p])
		_assert(sim_st.achieved_milestones.size() >= 7, "Route %s should unlock >=7 milestones (got %d)" % [String(rt["name"]), sim_st.achieved_milestones.size()])
		var base_era_cnt: int = 0
		for ev_b in data.era_events:
			var ev_bd: Dictionary = ev_b as Dictionary
			if String(ev_bd.get("protagonist_id", "")).is_empty() and String(ev_bd.get("requires_flag", "")).is_empty():
				base_era_cnt += 1
		_assert(sim_st.triggered_event_ids.size() >= base_era_cnt + 2, "Route %s should experience all %d base era events + >=2 exclusive/chain events (got %d)" % [String(rt["name"]), base_era_cnt, sim_st.triggered_event_ids.size()])
		_assert(ev_final.has("breakdown"), "V2.8 Ending: evaluate_final_score exposes a multi-dimension breakdown array")
		var bd_arr: Array = ev_final.get("breakdown", [])
		# 维度数由 core 决定（加入实业根基分项后为 7 维），不得写死；下方循环已校验各分项 max 之和 == 满分。
		_assert(bd_arr.size() >= 6, "V2.8 Ending: breakdown exposes every score dimension (got %d)" % bd_arr.size())
		var bd_sum: int = 0
		var bd_max_sum: int = 0
		for bd_it in bd_arr:
			var bd: Dictionary = bd_it as Dictionary
			var b_sc: int = int(bd.get("score", -1))
			var b_mx: int = int(bd.get("max", 0))
			_assert(not String(bd.get("title", "")).is_empty(), "V2.8 Ending: breakdown entry has title")
			_assert(not String(bd.get("subtitle", "")).is_empty(), "V2.8 Ending: breakdown entry has subtitle")
			_assert(b_sc >= 0 and b_sc <= b_mx, "V2.8 Ending: breakdown score within 0..max (%d/%d)" % [b_sc, b_mx])
			bd_sum += b_sc
			bd_max_sum += b_mx
		_assert(bd_max_sum == ProgressionSim.SCORE_MAX, "V2.8 Ending: breakdown max sum == SCORE_MAX %d (got %d)" % [ProgressionSim.SCORE_MAX, bd_max_sum])
		_assert(bd_sum == int(ev_final.get("raw_score", -1)), "V2.8 Ending: breakdown score sum == raw_score (%d vs %d)" % [bd_sum, int(ev_final.get("raw_score", -1))])


	# 3. V2.8 Architecture, Archipelago 48-Lot Map, Agency UX, Era Quests, Scenarios/Hardcore/Endless & Post-IPO Capital
	_assert(data.landmarks.size() == 36, "V2.8 CityMap: 36 landmarks loaded (got %d)" % data.landmarks.size())
	var vac_cnt_v28: int = 0
	for lm_v28 in data.landmarks:
		if bool((lm_v28 as Dictionary).get("is_vacant_plot", false)):
			vac_cnt_v28 += 1
	_assert(vac_cnt_v28 == 16, "V2.8 CityMap: 16 buildable vacant plots across core & expansion islands (got %d)" % vac_cnt_v28)
	_assert(City3DMaquette.LOT_TO_LANDMARK.size() == 48, "V2.8 3D Archipelago: LOT_TO_LANDMARK has 48 blocks (got %d)" % City3DMaquette.LOT_TO_LANDMARK.size())
	var mapped_lids: Dictionary = {}
	for lid_map in City3DMaquette.LOT_TO_LANDMARK:
		if int(lid_map) >= 0:
			mapped_lids[int(lid_map)] = true
	_assert(mapped_lids.size() == 36, "V2.8 3D Archipelago: all 36 landmarks mapped to 3D island lots (got %d)" % mapped_lids.size())

	# Agency Sourcing Economics & Batch Shelf Operations
	var st_mkt28: GameState = TurnEngine.create_new_game(data, "speculator", "货架经测", 202801)
	var cat_avail28: Array = MarketSim.available_catalog(st_mkt28, data)
	_assert(not cat_avail28.is_empty(), "V2.8 Agency: 1984 catalog available")
	var eco28: Dictionary = MarketSim.estimate_catalog_economics(st_mkt28, data, cat_avail28[0] as Dictionary)
	_assert(int(eco28.get("est_monthly_units", 0)) > 0 and int(eco28.get("payback_months", 0)) >= 1, "V2.8 Agency: estimate_catalog_economics returns positive units & payback")
	_assert(int(eco28.get("need_cash", 0)) == int(eco28["sign_fee"]) + int(eco28["cost_price"]) * int(eco28["init_qty"]), "V2.8 Agency: need_cash is the shared UI signing-threshold contract")
	var hot_contract_tested: bool = false
	for raw_hot in cat_avail28:
		var p_hot: Dictionary = raw_hot as Dictionary
		if String(MarketSim.catalog_trend_tag(st_mkt28, data, p_hot).get("code", "")) != "hotspot":
			continue
		var hot_eco: Dictionary = MarketSim.estimate_catalog_economics(st_mkt28, data, p_hot)
		var virt_hot: Dictionary = {
			"pid": int(p_hot.get("pid", -1)), "category_id": int(p_hot.get("category_id", 0)),
			"cost_price": int(p_hot.get("cost_price", 100)), "retail_price": int(p_hot.get("retail_price", 100)),
			"sell_price": int(p_hot.get("retail_price", 100)), "quality": int(p_hot.get("quality", 50)),
			"awareness": 49.0, "ad_tier": 0, "total_sold": 0, "exclusive": false,
		}
		var hot_exp: Dictionary = MarketSim.agency_expected_monthly_units(st_mkt28, data, virt_hot, false, 45.0, 1.0)
		var hot_raw: int = maxi(1, int(round(float(hot_exp["raw_base"]) * 1.02)))
		var hot_cap: int = EstateSim.total_store_capacity(st_mkt28)
		_assert(int(hot_eco.get("est_monthly_units", 0)) == mini(hot_cap, hot_raw), "V2.8 Agency: estimate_catalog_economics matches unified agency_expected_monthly_units formula")
		hot_contract_tested = true
	_assert(hot_contract_tested, "V2.8 Agency: initial catalog exposes hotspot products for UI filter contract")
	MarketSim.sign_agency(st_mkt28, data, int((cat_avail28[0] as Dictionary)["pid"]), 10)
	st_mkt28.agencies[0]["months_left"] = 2
	st_mkt28.agencies[0]["stock"] = 0
	var attn28: Dictionary = MarketSim.agency_attention_summary(st_mkt28, data)
	_assert(int(attn28.get("total_alerts", 0)) >= 1 and (attn28.get("expiring_soon", []) as Array).size() == 1, "V2.8 Agency: agency_attention_summary detects expiring & out-of-stock agencies")
	var batch_ren: Dictionary = MarketSim.renew_all_expiring_agencies(st_mkt28, data, 3)
	_assert(bool(batch_ren.get("ok", false)) and int(st_mkt28.agencies[0]["months_left"]) > 6, "V2.8 Agency: renew_all_expiring_agencies renews expiring contracts")
	st_mkt28.agencies[0]["retired"] = true
	st_mkt28.agencies[0]["stock"] = 12
	var batch_liq: Dictionary = MarketSim.liquidate_all_retired_agencies(st_mkt28, data)
	_assert(bool(batch_liq.get("ok", false)) and st_mkt28.agencies.is_empty(), "V2.8 Agency: liquidate_all_retired_agencies clears retired shelf slots")

	# 4-Era Dual-Path Quests & Reward Claiming
	_assert(data.era_quests.size() == 4, "V2.8 Quests: 4 era quest stages loaded (got %d)" % data.era_quests.size())
	var st_q28: GameState = TurnEngine.create_new_game(data, "heir", "目标链测试", 202802)
	var hud_q0: Dictionary = QuestSim.current_hud_summary(st_q28, data)
	# 时代 id 取自 data/era_quests.json（era_1984_pc / era_1993_web / era_2001_mobile / era_2013_ai），不硬编码
	# HUD 摘要字段名以 QuestSim.evaluate_era_status 的返回契约为准：id / main_done
	var q_first_id: String = String((data.era_quests[0] as Dictionary).get("id", ""))
	_assert(String(hud_q0.get("id", "")) == q_first_id and not bool(hud_q0.get("main_done", true)), "V2.8 Quests: 1984 starts on era_1980s active quest (got %s, expected %s)" % [String(hud_q0.get("id", "")), q_first_id])
	st_q28.total_own_products_launched = 2
	st_q28.reputation = 28
	st_q28.cash = 200000
	st_q28.total_revenue = 2000000
	# 路径A「own_score_and_cash」判定的是真实自研产品加权评分（>=75）与现金（>=5万），计数器不参与判定
	st_q28.own_products.append({"id": 9101, "name": "自制旗舰 1.0", "category_id": 6, "version": 1, "weighted_score": 78, "quality": 78, "unit_cost": 200, "sell_price": 980, "stock": 120, "awareness": 80.0})
	st_q28.staff.append({"id": 9101, "name": "研一", "role": "software", "room": "lab", "tech_skill": 75, "biz_skill": 50, "loyalty": 80, "monthly_salary": 400})
	st_q28.staff.append({"id": 9102, "name": "研二", "role": "hardware", "room": "lab", "tech_skill": 72, "biz_skill": 50, "loyalty": 80, "monthly_salary": 400})
	QuestSim.step_monthly_quests(st_q28, data, [])
	var cash_before_q: int = st_q28.cash
	var clm_q: Dictionary = QuestSim.claim_era_reward(st_q28, data, q_first_id)
	var q_rec: Dictionary = st_q28.era_quest_progress.get(q_first_id, {}) as Dictionary
	_assert(bool(clm_q.get("ok", false)) and st_q28.cash > cash_before_q and bool(q_rec.get("claimed", false)) and st_q28.completed_era_quests.has(q_first_id), "V2.8 Quests: claim_era_reward grants cash/title & marks claimed")

	# Multi-Era Scenarios (2000 / 2010), Hardcore Mode & 2027+ Endless Mode
	var st_2000: GameState = TurnEngine.create_new_game(data, "speculator", "千禧互联网", 202803, 1, "2000", false, false)
	var st_2010_hc: GameState = TurnEngine.create_new_game(data, "speculator", "移动硬核", 202804, 1, "2010", true, true)
	_assert(st_2000.year == 2000 and st_2000.turn_index == (2000 - 1984) * 12, "V2.8 Scenario: 2000 scenario starts at 2000-01 (turn %d)" % st_2000.turn_index)
	_assert(st_2010_hc.year == 2010 and st_2010_hc.hardcore_mode and st_2010_hc.endless_mode, "V2.8 Scenario: 2010 scenario sets hardcore & endless flags")
	st_2010_hc.year = 2026
	st_2010_hc.month = 12
	st_2010_hc.turn_index = (2026 - 1984) * 12 + 11
	st_2010_hc.cash = 50000000
	TurnEngine.advance_month(st_2010_hc, data)
	# 无尽模式语义：跨过 2026-12 后进入 2027-01 且游戏不结束。
	# 注意 completed_43_years 必须保持 false——TurnEngine.advance_month 在该标志置位时直接返回空数组（终局停摆），
	# 置位它等同于结束游戏，与无尽模式「持续运转」的设计相反（见 turn_engine.gd:143 / :273）。
	_assert(st_2010_hc.year == 2027 and st_2010_hc.month == 1 and not st_2010_hc.completed_43_years and not st_2010_hc.bankrupt, "V2.8 Endless: endless_mode crosses 2026-12 into 2027-01 without ending game")
	var st_short_final: GameState = TurnEngine.create_new_game(data, "speculator", "短剧本终局", 202814, 1, "2010")
	st_short_final.year = 2026
	st_short_final.month = 12
	st_short_final.completed_43_years = true
	var short_eval: Dictionary = ProgressionSim.evaluate_final_score(st_short_final, data)
	_assert(int(short_eval.get("years_played", 0)) == 17 and not ProfileStore.is_full_43_year_completion(st_short_final), "V2.8 Scenario: 2010—2026 reports 17 years and is not full 43-year completion")
	_assert(not ProfileStore.evaluate_run_achievements(st_short_final, data, short_eval).has("ach_full_43_years"), "V2.8 Scenario: short scenario cannot unlock full-history achievement")

	# Post-IPO Share Buyback & Annual Dividend
	var st_ipo28: GameState = TurnEngine.create_new_game(data, "heir", "资本领航", 202805, 1, "2000")
	st_ipo28.cash = 80000000
	st_ipo28.reputation = 85
	st_ipo28.total_own_products_launched = 4
	st_ipo28.own_products.append({"id": 1, "name": "旗舰引擎 1.0", "category_id": 6, "version": 1, "weighted_score": 85, "quality": 85, "unit_cost": 200, "sell_price": 980, "stock": 200, "awareness": 80.0})
	var ipo_r28: Dictionary = StockSim.execute_ipo(st_ipo28, data)
	_assert(bool(ipo_r28.get("ok", false)) and st_ipo28.ipo_completed, "V2.8 Capital: IPO succeeds for post-IPO capital test")
	var bb_r28: Dictionary = StockSim.execute_share_buyback(st_ipo28)
	var div_r28: Dictionary = StockSim.distribute_annual_dividend(st_ipo28)
	_assert(bool(bb_r28.get("ok", false)) and bool(div_r28.get("ok", false)), "V2.8 Capital: execute_share_buyback & distribute_annual_dividend both succeed post-IPO")

	# PlatformBridge Steamworks 16-Achievement Mapping & Rich Presence
	# 映射值为 Steamworks API 成就全名（STEAM_ACH_* 前缀），直接作为 setAchievement 参数下发
	_assert(PlatformBridge.STEAM_ACHIEVEMENT_MAP.size() == 26 and PlatformBridge.mapped_steam_achievement_id("ach_ipo_bell") == "STEAM_ACH_IPO_BELL", "V2.8 PlatformBridge: maps all 26 Steam achievements")
	_assert(not PlatformBridge.format_game_rich_presence(st_ipo28, data).is_empty(), "V2.8 PlatformBridge: formats Rich Presence status string")

	# InputMap 3D 镜头导航动作：逻辑动作名 + 物理键位绑定（WASD/方向键/QE），供玩家重映射
	var cam_acts: Array = ["city_pan_right", "city_pan_left", "city_pan_forward", "city_pan_back", "city_yaw_right", "city_yaw_left"]
	var cam_expect: Dictionary = {
		"city_pan_right": [KEY_D, KEY_RIGHT],
		"city_pan_left": [KEY_A, KEY_LEFT],
		"city_pan_forward": [KEY_W, KEY_UP],
		"city_pan_back": [KEY_S, KEY_DOWN],
		"city_yaw_right": [KEY_E],
		"city_yaw_left": [KEY_Q],
	}
	var cam_all_ok: bool = true
	for act_v in cam_acts:
		var act: String = String(act_v)
		if not InputMap.has_action(act):
			cam_all_ok = false
			continue
		var bound: Array = []
		for ev_v in InputMap.action_get_events(act):
			var ev: InputEvent = ev_v as InputEvent
			if ev is InputEventKey:
				bound.append(int((ev as InputEventKey).physical_keycode))
		for want_v in (cam_expect[act] as Array):
			if not bound.has(int(want_v)):
				cam_all_ok = false
	_assert(cam_all_ok, "V2.8 InputMap: 6 camera navigation actions bound to WASD/arrows/QE physical keys")
	Input.action_press("city_pan_right")
	var axis_r: float = Input.get_axis("city_pan_left", "city_pan_right")
	Input.action_release("city_pan_right")
	Input.action_press("city_yaw_left")
	var axis_y: float = Input.get_axis("city_yaw_left", "city_yaw_right")
	Input.action_release("city_yaw_left")
	_assert(is_equal_approx(axis_r, 1.0) and is_equal_approx(axis_y, -1.0), "V2.8 InputMap: camera axes resolve with correct sign (r=%.1f y=%.1f)" % [axis_r, axis_y])

	# V2.8 Audit Regression: ZGC8888 retail trade guard, float cap, quest ledger, 2010 scenario skip, cumulative estate & endless years
	_assert(not bool(StockSim.buy_stock(st_ipo28, 999, 100).get("ok", true)) and not bool(StockSim.sell_stock(st_ipo28, 999, 100).get("ok", true)), "V2.8 Audit: ZGC8888 blocks direct retail buy/sell")
	var ps_audit: Dictionary = StockSim._find_player_stock(st_ipo28)
	ps_audit["total_shares"] = int(ps_audit.get("held_shares", 10000))
	st_ipo28.last_buyback_turn = -99
	_assert(not bool(StockSim.execute_share_buyback(st_ipo28).get("ok", true)), "V2.8 Audit: buyback stops once public float is exhausted")
	_assert(int(st_q28.month_ledger.get("non_operating", 0)) > 0 and int(st_q28.month_ledger.get("other_operating_rev", 0)) == 0, "V2.8 Audit: era quest cash reward books to non_operating")
	var st_2010_fresh: GameState = TurnEngine.create_new_game(data, "speculator", "二〇一〇开局", 202898, 1, "2010")
	st_2010_fresh.own_products.append({"id": 9901, "name": "移动终端 1.0", "category_id": 6, "version": 1, "weighted_score": 82, "quality": 82, "unit_cost": 200, "sell_price": 980, "stock": 80, "awareness": 75.0})
	ProgressionSim.check_milestones(st_2010_fresh, data, [])
	_assert(String(GuideSteps.active_era_quest(st_2010_fresh, data).get("id", "")) == "q_mobile_era" and not st_2010_fresh.completed_era_quests.has("q_pc_era") and not bool(QuestSim.claim_era_reward(st_2010_fresh, data, q_first_id).get("ok", true)), "V2.8 Audit: 2010 scenario starts on q_mobile_era and skips 80s/90s quests")
	st_q28.completed_era_quests["q_pc_era"] = "1985年01月"
	_assert(GuideSteps.era_quests_done_count(st_q28) == 1, "V2.8 Audit: era_quests_done_count deduplicates legacy & V2.8 era IDs")
	var st_est_ach: GameState = TurnEngine.create_new_game(data, "heir", "置业累计", 202899)
	for lid_a in [1, 2, 3, 4]:
		st_est_ach.record_owned_landmark(lid_a)
	var st_est_rt: GameState = GameState.from_dict(st_est_ach.to_dict())
	_assert(ProfileStore.evaluate_run_achievements(st_est_rt, data, {}).has("ach_real_estate_tycoon"), "V2.8 Audit: ach_real_estate_tycoon tracks cumulative ever_owned_landmarks across save/load")
	var st_end2030: GameState = TurnEngine.create_new_game(data, "heir", "无尽年数", 202900, 1, "1984", false, true)
	st_end2030.year = 2030
	st_end2030.month = 12
	st_end2030.last_store_load = 420
	st_end2030.last_store_cap = 360
	var st_end_rt: GameState = GameState.from_dict(st_end2030.to_dict())
	_assert(int(ProgressionSim.evaluate_final_score(st_end_rt, data).get("years_played", 0)) == 47 and st_end_rt.last_store_load == 420 and st_end_rt.last_store_cap == 360, "V2.8 Audit: endless years_played uncapped (47y) & store load/cap round-trip")
	_assert(OperationsSim.expected_base_q(65.0, 6, 95, 0.0) <= 75.5, "V2.8 Audit: H1 multi-gen iteration base_q converges softly to team capability")

	# 4. 终局评分曲线重构、next_grade 元数据、首次晋升与四态边界回归
	# 4a. 净资产绝对分曲线：1 亿不再顶满，10 亿 / 25 亿 / 50 亿持续保留正边际
	var nw_100m: int = ProgressionSim.net_worth_absolute_score(100000000)
	var nw_1b: int = ProgressionSim.net_worth_absolute_score(1000000000)
	var nw_2500m: int = ProgressionSim.net_worth_absolute_score(2500000000)
	var nw_5b: int = ProgressionSim.net_worth_absolute_score(5000000000)
	_assert(ProgressionSim.net_worth_absolute_score(0) == 0 and nw_100m < 18 and nw_100m < nw_1b and nw_1b < nw_2500m and nw_2500m < nw_5b and nw_5b == 20,
		"Endgame Curve: nw_absolute keeps positive late-game slope (1e8=%d < 1e9=%d < 2.5e9=%d < 5e9=%d)" % [nw_100m, nw_1b, nw_2500m, nw_5b])
	# 4b. 全村排名陡峭头部梯度：仅第 1 名 = 14，第 2-5 名清晰递减，末位 = 1，单调不增
	var rk_1: int = ProgressionSim.rank_score(1, 53)
	var rk_2: int = ProgressionSim.rank_score(2, 53)
	var rk_3: int = ProgressionSim.rank_score(3, 53)
	var rk_4: int = ProgressionSim.rank_score(4, 53)
	var rk_5: int = ProgressionSim.rank_score(5, 53)
	var rk_6: int = ProgressionSim.rank_score(6, 53)
	var rk_last: int = ProgressionSim.rank_score(53, 53)
	var rk_mono: bool = true
	var rk_prev: int = 99
	for r_i in range(1, 54):
		var cur_r: int = ProgressionSim.rank_score(r_i, 53)
		if cur_r > rk_prev:
			rk_mono = false
		rk_prev = cur_r
	_assert(rk_1 == 14 and rk_2 == 13 and rk_3 == 12 and rk_4 == 11 and rk_5 == 10 and rk_6 == 9 and rk_last == 1 and rk_mono,
		"Endgame Curve: rank_score smooth top ladder (1=%d 2=%d 3=%d 4=%d 5=%d 6=%d 53=%d mono=%s)" % [rk_1, rk_2, rk_3, rk_4, rk_5, rk_6, rk_last, str(rk_mono)])
	# 4c. 自研实业与精品权重：移除 own_era_cap，年代无关且精品权重显著高于普通铺量
	var st_own_yr: GameState = TurnEngine.create_new_game(data, "tsinghua", "自研权重回归", 202901)
	st_own_yr.total_own_products_launched = 12
	st_own_yr.total_premium_products = 8
	st_own_yr.year = 1995
	var own_1995: int = int(ProgressionSim.evaluate_final_score(st_own_yr, data).get("own_score", -1))
	st_own_yr.year = 2025
	var own_2025: int = int(ProgressionSim.evaluate_final_score(st_own_yr, data).get("own_score", -1))
	_assert(own_1995 == own_2025 and own_1995 == ProgressionSim.own_rd_score(12, 8) and ProgressionSim.own_rd_score(18, 0) < ProgressionSim.own_rd_score(10, 10),
		"Endgame Curve: own_rd_score era-independent (%d==%d) & rewards premium over spam (%d < %d)" % [own_1995, own_2025, ProgressionSim.own_rd_score(18, 0), ProgressionSim.own_rd_score(10, 10)])
	# 4d. grade_rank_index 与 next_grade / next_grade_threshold / points_to_next_grade 元数据
	_assert(ProgressionSim.grade_rank_index("D") == 0 and ProgressionSim.grade_rank_index("C") == 1 and ProgressionSim.grade_rank_index("B") == 2 and ProgressionSim.grade_rank_index("A") == 3 and ProgressionSim.grade_rank_index("S") == 4 and ProgressionSim.grade_rank_index("SS") == 5 and ProgressionSim.grade_rank_index("SSS") == 6,
		"Endgame Meta: grade_rank_index exact 0..6 mapping")
	var st_meta: GameState = TurnEngine.create_new_game(data, "heir", "元数据回归", 202902)
	var ev_c: Dictionary = ProgressionSim.evaluate_final_score(st_meta, data)
	_assert(String(ev_c.get("grade", "")) == "C" and String(ev_c.get("next_grade", "")) == "B" and int(ev_c.get("next_grade_threshold", 0)) == ProgressionSim.GRADE_B and int(ev_c.get("points_to_next_grade", -1)) == maxi(0, ProgressionSim.GRADE_B - int(ev_c.get("score", 0))),
		"Endgame Meta: C-grade exposes next_grade=B and exact points_to_next_grade")
	# 推到 SSS 满级
	st_meta.cash = 6000000000
	st_meta.reputation = 100
	st_meta.ipo_completed = true
	st_meta.total_own_products_launched = 20
	st_meta.total_premium_products = 20
	st_meta.ma_deals_done = 4
	for ms_m in data.milestones:
		st_meta.achieved_milestones[String((ms_m as Dictionary).get("id", ""))] = "2025年01月"
	var ev_sss: Dictionary = ProgressionSim.evaluate_final_score(st_meta, data)
	_assert(String(ev_sss.get("grade", "")) == "SSS" and String(ev_sss.get("next_grade", "x")) == "" and int(ev_sss.get("next_grade_threshold", -1)) == 0 and int(ev_sss.get("points_to_next_grade", -1)) == 0,
		"Endgame Meta: SSS grade returns empty next_grade and 0 threshold/gap")
	# 破产态：D 级、0.5x 折算、next_grade 为空且不触发晋升
	st_meta.bankrupt = true
	st_meta.highest_grade_rank = 2
	st_meta.turn_index = 10
	var ev_bk: Dictionary = ProgressionSim.evaluate_final_score(st_meta, data)
	var bk_promo_evs: Array = []
	ProgressionSim.check_grade_promotion(st_meta, data, bk_promo_evs)
	_assert(String(ev_bk.get("grade", "")) == "D" and int(ev_bk.get("score", -1)) == int(floor(float(int(ev_bk.get("raw_score", 0))) * ProgressionSim.BANKRUPT_SCORE_RATIO)) and String(ev_bk.get("next_grade", "x")) == "" and int(ev_bk.get("next_grade_threshold", -1)) == 0 and int(ev_bk.get("points_to_next_grade", -1)) == 0 and bk_promo_evs.is_empty(),
		"Endgame Boundary: bankrupt applies 0.5x ratio, clears next_grade, and suppresses promotion")
	# 4e. 旧存档静默初始化：缺失 highest_grade_rank -> -1，首次检查静默对齐不发事件，再次升级才触发
	var st_legacy_src: GameState = TurnEngine.create_new_game(data, "tsinghua", "旧档静默", 202903)
	st_legacy_src.turn_index = 24
	st_legacy_src.cash = 150000000
	st_legacy_src.reputation = 75
	st_legacy_src.ipo_completed = true
	st_legacy_src.total_own_products_launched = 8
	st_legacy_src.total_premium_products = 6
	for mi_l in range(mini(8, data.milestones.size())):
		st_legacy_src.achieved_milestones[String((data.milestones[mi_l] as Dictionary).get("id", ""))] = "1995年01月"
	var legacy_dict: Dictionary = st_legacy_src.to_dict()
	legacy_dict.erase("highest_grade_rank")
	var st_legacy: GameState = GameState.from_dict(legacy_dict)
	_assert(st_legacy.highest_grade_rank == -1, "Legacy Save: missing highest_grade_rank defaults to -1")
	var leg_evs_1: Array = []
	var leg_chr_before: int = st_legacy.chronicle.size()
	ProgressionSim.check_grade_promotion(st_legacy, data, leg_evs_1)
	var leg_cur_g: String = String(ProgressionSim.evaluate_final_score(st_legacy, data).get("grade", ""))
	_assert(leg_evs_1.is_empty() and st_legacy.chronicle.size() == leg_chr_before and st_legacy.highest_grade_rank == ProgressionSim.grade_rank_index(leg_cur_g) and st_legacy.highest_grade_rank >= 3,
		"Legacy Save: first promotion check silently initializes highest_grade_rank=%d (%s) with 0 events" % [st_legacy.highest_grade_rank, leg_cur_g])
	# 4f. 新局首次晋升、波动不重复触发与存档往返
	var st_promo: GameState = TurnEngine.create_new_game(data, "heir", "晋升回归", 202904)
	_assert(st_promo.highest_grade_rank == 2, "New Game: highest_grade_rank initializes to 2 (B)")
	st_promo.turn_index = 12
	st_promo.cash = 120000000
	st_promo.reputation = 75
	st_promo.ipo_completed = true
	st_promo.total_own_products_launched = 8
	st_promo.total_premium_products = 6
	for mi_p in range(mini(8, data.milestones.size())):
		st_promo.achieved_milestones[String((data.milestones[mi_p] as Dictionary).get("id", ""))] = "1992年01月"
	var p_evs_1: Array = []
	ProgressionSim.check_grade_promotion(st_promo, data, p_evs_1)
	var p_ev0: Dictionary = p_evs_1[0] as Dictionary if not p_evs_1.is_empty() else {}
	var promo_rank_1: int = st_promo.highest_grade_rank
	_assert(p_evs_1.size() == 1 and String(p_ev0.get("type", "")) == "grade_promoted" and int(p_ev0.get("score_max", 0)) == ProgressionSim.SCORE_MAX and not String(p_ev0.get("grade", "")).is_empty() and promo_rank_1 >= 3,
		"Grade Promotion: first cross into A+ emits grade_promoted with expected payload (rank=%d)" % promo_rank_1)
	# 回落再重返同级不重复触发
	st_promo.cash = 10000
	var p_evs_dip: Array = []
	ProgressionSim.check_grade_promotion(st_promo, data, p_evs_dip)
	st_promo.cash = 120000000
	var p_evs_ret: Array = []
	ProgressionSim.check_grade_promotion(st_promo, data, p_evs_ret)
	var st_promo_rt: GameState = GameState.from_dict(st_promo.to_dict())
	_assert(p_evs_dip.is_empty() and p_evs_ret.is_empty() and st_promo_rt.highest_grade_rank == promo_rank_1,
		"Grade Promotion: dip & return does not duplicate banner and round-trips highest_grade_rank")
	# 4g. 无尽模式 (2027+) 正常评估与晋升
	var st_end_grade: GameState = TurnEngine.create_new_game(data, "heir", "无尽评级", 202905, 1, "1984", false, true)
	st_end_grade.year = 2030
	st_end_grade.month = 6
	st_end_grade.turn_index = (2030 - 1984) * 12 + 5
	st_end_grade.cash = 6000000000
	st_end_grade.reputation = 98
	st_end_grade.ipo_completed = true
	st_end_grade.total_own_products_launched = 20
	st_end_grade.total_premium_products = 20
	st_end_grade.ma_deals_done = 4
	for ms_e in data.milestones:
		st_end_grade.achieved_milestones[String((ms_e as Dictionary).get("id", ""))] = "2028年01月"
	var end_evs: Array = []
	ProgressionSim.check_grade_promotion(st_end_grade, data, end_evs)
	var ev_end_g: Dictionary = ProgressionSim.evaluate_final_score(st_end_grade, data)
	_assert(String(ev_end_g.get("grade", "")) == "SSS" and String(ev_end_g.get("next_grade", "x")) == "" and end_evs.size() == 1 and String((end_evs[0] as Dictionary).get("grade", "")) == "SSS",
		"Endless Mode: 2027+ evaluates SSS cleanly and promotes when reaching new highest tier")

	# 5. Wave 2 1998–2020 4条3幕商战连续剧（12事件）数据完整性、无撞月、Flag 串行流转与高光 art_key 校验
	var drama_chains: Array = [
		{
			"name": "dotcom", "art_key": "event_dotcom_winter",
			"acts": ["chain_dotcom_1", "chain_dotcom_2", "chain_dotcom_3"],
			"flags": ["dotcom_act1", "dotcom_act2"],
		},
		{
			"name": "gfc", "art_key": "era_2000s",
			"acts": ["chain_gfc_1", "chain_gfc_2", "chain_gfc_3"],
			"flags": ["gfc_act1", "gfc_act2"],
		},
		{
			"name": "mobile", "art_key": "event_mobile_wave",
			"acts": ["chain_mobile_1", "chain_mobile_2", "chain_mobile_3"],
			"flags": ["mobile_act1", "mobile_act2"],
		},
		{
			"name": "chip", "art_key": "event_chip_breakthrough",
			"acts": ["chain_chip_1", "chain_chip_2", "chain_chip_3"],
			"flags": ["chip_act1", "chip_act2"],
		},
	]
	var ev_by_id: Dictionary = {}
	var ym_counts: Dictionary = {}
	for raw_ev in data.era_events:
		var ev_d: Dictionary = raw_ev as Dictionary
		var eid_s: String = String(ev_d.get("id", ""))
		ev_by_id[eid_s] = ev_d
		var ym_k: String = "%d-%02d" % [int(ev_d.get("year", 0)), int(ev_d.get("month", 0))]
		ym_counts[ym_k] = int(ym_counts.get(ym_k, 0)) + 1

	var all_chain_schema_ok: bool = true
	var all_chain_no_collision: bool = true
	for dc_raw in drama_chains:
		var dc: Dictionary = dc_raw as Dictionary
		var acts: Array = dc["acts"] as Array
		var flags: Array = dc["flags"] as Array
		var want_art: String = String(dc["art_key"])
		for ai in range(acts.size()):
			var aid: String = String(acts[ai])
			if not ev_by_id.has(aid):
				all_chain_schema_ok = false
				continue
			var aev: Dictionary = ev_by_id[aid] as Dictionary
			var a_ym: String = "%d-%02d" % [int(aev.get("year", 0)), int(aev.get("month", 0))]
			if int(ym_counts.get(a_ym, 0)) != 1:
				all_chain_no_collision = false
			if String(aev.get("art_key", "")) != want_art:
				all_chain_schema_ok = false
			if String(aev.get("chain_tag", "")) != ("商战连续剧 · 第%d/3幕" % (ai + 1)):
				all_chain_schema_ok = false
			if ai >= 1:
				if not bool(aev.get("dynamic_window", false)) or String(aev.get("requires_flag", "")) != String(flags[ai - 1]):
					all_chain_schema_ok = false
			var chs: Array = aev.get("choices", []) as Array
			var has_zero_cash: bool = false
			for ch_raw in chs:
				var ch_d: Dictionary = ch_raw as Dictionary
				if int(ch_d.get("cash", -1)) == 0:
					has_zero_cash = true
				if int(ch_d.get("rep", 0)) > 4 or float(ch_d.get("rd_perm", 0.0)) > 0.0151:
					all_chain_schema_ok = false
				if ai < 2 and String(ch_d.get("set_flag", "")) != String(flags[ai]):
					all_chain_schema_ok = false
			if not has_zero_cash or chs.size() < 2:
				all_chain_schema_ok = false
	_assert(all_chain_schema_ok, "Wave 2 Drama Chains: all 12 chain events carry valid art_key, chain_tag, dynamic_window, flags, zero-cash choice & conservative balance")
	_assert(all_chain_no_collision, "Wave 2 Drama Chains: none of the 12 drama events collide on year/month with any other event")

	# 逐条验证 Act 1 -> Act 2 -> Act 3 串行触发（同时覆盖 choice 0 进取分支与 choice 1 零成本稳健分支）
	for dc_raw2 in drama_chains:
		var dc2: Dictionary = dc_raw2 as Dictionary
		var acts2: Array = dc2["acts"] as Array
		var flags2: Array = dc2["flags"] as Array
		var want_art2: String = String(dc2["art_key"])
		for branch_idx in [0, 1]:
			var st_ch: GameState = TurnEngine.create_new_game(data, "heir", "连续剧校验", 26300 + branch_idx)
			st_ch.cash = 5000000
			# Act 2 未解锁前置 flag 时不得触发
			var ev2_def: Dictionary = ev_by_id[String(acts2[1])] as Dictionary
			st_ch.year = int(ev2_def["year"])
			st_ch.month = int(ev2_def["month"])
			var pre_out: Array = []
			ProgressionSim.check_era_events(st_ch, data, pre_out)
			_assert(String(st_ch.pending_era_event.get("id", "")) != String(acts2[1]),
				"Wave 2 Chain %s (ch=%d): Act 2 stays gated before Act 1 flag" % [String(dc2["name"]), branch_idx])
			st_ch.pending_era_event = {}
			# 顺序触发 Act 1 -> Act 2 -> Act 3
			var chain_ok: bool = true
			for ai2 in range(3):
				var aid2: String = String(acts2[ai2])
				var adef: Dictionary = ev_by_id[aid2] as Dictionary
				st_ch.year = int(adef["year"])
				st_ch.month = int(adef["month"])
				var step_evs: Array = []
				ProgressionSim.check_era_events(st_ch, data, step_evs)
				if String(st_ch.pending_era_event.get("id", "")) != aid2:
					chain_ok = false
					break
				if String(st_ch.pending_era_event.get("art_key", "")) != want_art2 or String(st_ch.pending_era_event.get("chain_tag", "")).is_empty():
					chain_ok = false
					break
				var out_has_meta: bool = false
				for se_raw in step_evs:
					var se: Dictionary = se_raw as Dictionary
					if String(se.get("type", "")) == "era_event" and String(se.get("art_key", "")) == want_art2 and not String(se.get("chain_tag", "")).is_empty():
						out_has_meta = true
				if not out_has_meta:
					chain_ok = false
					break
				var pick_r: Dictionary = ProgressionSim.apply_era_choice(st_ch, branch_idx)
				if not bool(pick_r.get("ok", false)) or not st_ch.pending_era_event.is_empty():
					chain_ok = false
					break
				if ai2 < 2 and not bool(st_ch.story_flags.get(String(flags2[ai2]), false)):
					chain_ok = false
					break
			_assert(chain_ok, "Wave 2 Chain %s (branch %d): Act 1 -> Act 2 -> Act 3 resolves cleanly with art_key & chain_tag" % [String(dc2["name"]), branch_idx])

	# 高光拍板 art_key 挂载校验：hl_ipo_ready -> event_ipo_gong，hl_2024_sprint -> event_ai_compute
	var st_hl_ipo: GameState = TurnEngine.create_new_game(data, "heir", "IPO高光校验", 26310)
	st_hl_ipo.year = 1995
	st_hl_ipo.month = 2
	st_hl_ipo.turn_index = 133
	st_hl_ipo.cash = 8000000
	st_hl_ipo.reputation = 85
	st_hl_ipo.total_own_products_launched = 3
	st_hl_ipo.story_flags["hl_1993_corp"] = true
	var hl_ipo_evs: Array = []
	ProgressionSim.check_highlight_decisions(st_hl_ipo, data, hl_ipo_evs)
	_assert(String(st_hl_ipo.pending_era_event.get("id", "")) == "hl_ipo_ready" and String(st_hl_ipo.pending_era_event.get("art_key", "")) == "event_ipo_gong" and not hl_ipo_evs.is_empty() and String((hl_ipo_evs[0] as Dictionary).get("art_key", "")) == "event_ipo_gong",
		"Wave 2 Highlight: hl_ipo_ready attaches art_key=event_ipo_gong")

	var st_hl_ai: GameState = TurnEngine.create_new_game(data, "heir", "AI冲刺高光校验", 26311)
	st_hl_ai.year = 2024
	st_hl_ai.month = 4
	st_hl_ai.turn_index = 483
	st_hl_ai.ipo_completed = true
	st_hl_ai.story_flags["hl_1993_corp"] = true
	st_hl_ai.story_flags["hl_ipo_ready"] = true
	st_hl_ai.story_flags["hl_ma_titan"] = true
	st_hl_ai.story_flags["hl_top3_crown"] = true
	var hl_ai_evs: Array = []
	ProgressionSim.check_highlight_decisions(st_hl_ai, data, hl_ai_evs)
	_assert(String(st_hl_ai.pending_era_event.get("id", "")) == "hl_2024_sprint" and String(st_hl_ai.pending_era_event.get("art_key", "")) == "event_ai_compute" and not hl_ai_evs.is_empty() and String((hl_ai_evs[0] as Dictionary).get("art_key", "")) == "event_ai_compute",
		"Wave 2 Highlight: hl_2024_sprint attaches art_key=event_ai_compute")

	# 员工全生命周期单测：随年代动态长岁/62岁退休/情绪与市场薪资差距/加薪诉求与消息中心归档
	var st_lc: GameState = TurnEngine.create_new_game(data, "speculator", "员工周期测试", 202955)
	var sample_t: Dictionary = data.talents[0] as Dictionary
	var age_1984: int = TalentSim.current_talent_age(st_lc, sample_t)
	st_lc.year = 2004
	var age_2004: int = TalentSim.current_talent_age(st_lc, sample_t)
	_assert(age_2004 > age_1984, "Staff Lifecycle 1: candidate age grows dynamically with era year (%d -> %d)" % [age_1984, age_2004])
	st_lc.year = 2000; st_lc.month = 1; st_lc.turn_index = 192; st_lc.clear_inbox_messages("all")
	st_lc.staff = [
		{"id": 99101, "name": "老周", "age": 61, "role": "software", "room": "lab", "tech_skill": 85, "biz_skill": 60, "loyalty": 85, "mood": 80, "monthly_salary": 2000, "legendary": false},
		{"id": 99102, "name": "小吴", "age": 30, "role": "sales", "room": "sales", "tech_skill": 55, "biz_skill": 82, "loyalty": 70, "mood": 50, "monthly_salary": 400, "legendary": false},
	]
	var lc_evs: Array = []
	var lc_rng: RandomNumberGenerator = RandomNumberGenerator.new(); lc_rng.seed = 42
	TalentSim.settle_monthly_loyalty(st_lc, lc_rng, lc_evs)
	_assert(st_lc.staff.size() == 1 and String(st_lc.staff[0]["name"]) == "小吴", "Staff Lifecycle 2: 61yo staff ages to 62 on Jan and retires cleanly")
	var wu_m: Dictionary = st_lc.staff[0] as Dictionary
	_assert(int(wu_m.get("age", 0)) == 31 and int(wu_m.get("mood", 99)) < 50 and bool(wu_m.get("needs_raise", false)), "Staff Lifecycle 3: underpaid staff ages +1, drops mood (%d), and flags needs_raise" % int(wu_m.get("mood", 0)))
	var has_ret_msg: bool = false
	var has_mood_msg: bool = false
	for im_lc in st_lc.inbox_messages:
		var tg_lc: String = String((im_lc as Dictionary).get("tag", ""))
		if tg_lc == "功勋荣退": has_ret_msg = true
		if tg_lc == "情绪预警": has_mood_msg = true
	_assert(has_ret_msg and has_mood_msg, "Staff Lifecycle 4: retirement and low-mood raise warning both archive into inbox_messages")
	var r_wu: Dictionary = TalentSim.raise_salary(st_lc, 99102, 0.25)
	_assert(bool(r_wu.get("ok", false)) and int(wu_m.get("mood", 0)) >= 65 and not bool(wu_m.get("needs_raise", true)), "Staff Lifecycle 5: raising salary boosts mood (+24) and clears needs_raise")

	# 5 项体验细节升级单测：空缺接班提醒、一键按行情调薪+团建情绪回血、现金安全垫、周年庆典
	st_lc.clear_inbox_messages("all")
	st_lc.staff = [
		{"id": 99201, "name": "退休CTO", "age": 61, "role": "hardware", "room": "lab", "tech_skill": 92, "biz_skill": 75, "loyalty": 90, "mood": 85, "monthly_salary": 2200, "legendary": true},
		{"id": 99202, "name": "低薪骨干", "age": 29, "role": "sales", "room": "sales", "tech_skill": 55, "biz_skill": 84, "loyalty": 68, "mood": 45, "monthly_salary": 350, "needs_raise": true, "legendary": false},
	]
	st_lc.executives["cto"] = 99201
	st_lc.year = 1998; st_lc.month = 1; st_lc.turn_index = 168
	TalentSim.settle_monthly_loyalty(st_lc, lc_rng, [])
	var has_vac_cto: bool = false
	for im_v in st_lc.inbox_messages:
		var imd: Dictionary = im_v as Dictionary
		if String(imd.get("text", "")).contains("CTO") and String(imd.get("action_panel", "")) == "talent":
			has_vac_cto = true
	_assert(has_vac_cto, "Polish 1: retiring CTO archives vacated-role alert with direct jump to talent panel")
	var r_mkt_up: Dictionary = TalentSim.raise_underpaid_to_market(st_lc)
	_assert(bool(r_mkt_up.get("ok", false)) and int(r_mkt_up.get("count", 0)) == 1 and not bool(st_lc.staff[0].get("needs_raise", true)), "Polish 2a: raise_underpaid_to_market brings underpaid staff to market rate")
	st_lc.cash = 100000; st_lc.staff[0]["mood"] = 60
	var r_tb_m: Dictionary = NpcEventSim.team_building_all(st_lc)
	_assert(bool(r_tb_m.get("ok", false)) and int(st_lc.staff[0].get("mood", 0)) == 78, "Polish 2b: team_building_all lifts staff mood by +18")
	st_lc.cash = 3000
	var rw_low: Dictionary = TurnEngine.cash_runway_info(st_lc, data)
	st_lc.cash = 500000
	var rw_ok: Dictionary = TurnEngine.cash_runway_info(st_lc, data)
	_assert(String(rw_low["status"]) in ["warn", "danger"] and String(rw_ok["status"]) == "safe", "Polish 3: cash_runway_info classifies tight vs healthy runway accurately")
	st_lc.start_year = 1984; st_lc.year = 1989; st_lc.month = 1; st_lc.pending_npc_event = {}; st_lc.cash = 200000
	var anniv_ok: bool = NpcEventSim.try_spawn_company_anniversary(st_lc)
	_assert(anniv_ok and String(st_lc.pending_npc_event.get("kind", "")) == "company_anniversary", "Polish 4a: 5-year anniversary spawns company_anniversary event")
	var anniv_res: Dictionary = NpcEventSim.apply_npc_choice(st_lc, 0)
	_assert(bool(anniv_res.get("ok", false)) and int(st_lc.staff[0].get("mood", 0)) >= 95, "Polish 4b: choosing anniversary bonus lifts team mood & archives chronicle")

	# Phase A 关键单测：M2 标尺抬升 / M10 金额折算 / M11 蚕食与注意力 / M8 紧急变卖 / apply_era_choice 分发 / 旧档静默基线
	_run_phase_a_unit_tests(data)
	# 后期生态/出海双机制 + SSS 帝国双柱降级守卫 + scaled_event_cash(cash<=0) 回归单测
	_run_late_game_and_polish_unit_tests(data)
	_check_accounts(data)
	_check_event(data, 2018, 5, "chain_chip_1")
	_check_event(data, 2020, 7, "ev_2020_remote_work")
	_check_industry(data)
	_check_save(data)

	# 友商名将头像零撞脸守卫：53 位名将全量映射 + 全年代在役零重复 + 新图集加载非空
	var all_rival_mapped: bool = true
	var null_tex_cnt: int = 0
	var active_dup_cnt: int = 0
	for t_raw in data.talents:
		var td: Dictionary = t_raw as Dictionary
		if bool(td.get("free_agent", true)):
			continue
		if not ThemeFactory.LEGEND_PORTRAIT_BY_NAME.has(String(td.get("name", ""))):
			all_rival_mapped = false
		elif ThemeFactory.get_staff_portrait(td) == null:
			null_tex_cnt += 1
	for yr_ck in [1984, 1986, 1990, 1995, 2000, 2010, 2020, 2026]:
		var seen_p: Dictionary = {}
		for t_raw in data.talents:
			var td: Dictionary = t_raw as Dictionary
			if bool(td.get("free_agent", true)):
				continue
			var ay: int = int(td.get("appear_year", 1984))
			var age_now: int = int(td.get("age", 30)) + (yr_ck - ay)
			if ay <= yr_ck and age_now < 62:
				var p_idx: int = int(ThemeFactory.LEGEND_PORTRAIT_BY_NAME.get(String(td.get("name", "")), -1))
				if seen_p.has(p_idx):
					active_dup_cnt += 1
				seen_p[p_idx] = String(td.get("name", ""))
	_assert(all_rival_mapped and null_tex_cnt == 0 and active_dup_cnt == 0, "Rival legends portraits: all mapped, non-null, 0 active duplicates (mapped=%s null=%d dups=%d)" % [str(all_rival_mapped), null_tex_cnt, active_dup_cnt])

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _check_estate_and_cost_parity(data: DataLoader) -> void:
	# 2026-12-31 审查回归：地产六条路径同源、工厂/研发/门店买断不互相套利、
	# 自建总部扩建不倒退、首发成本预估与结算同公式、流派长期修正有唯一出口。
	var seed_base: int = 9100

	# ---- 门店：直接买断 == 租后买断 == 租赁扩建 == 业态改造 == 自建竣工 ----
	var lm_store: Dictionary = data.landmarks_by_id[0]
	var st_store_direct: GameState = TurnEngine.create_new_game(data, "heir", "门店直买", seed_base + 1)
	st_store_direct.cash = 100000000
	EstateSim.buy_landmark(st_store_direct, data, 0, "store")
	var st_store_rentbuy: GameState = TurnEngine.create_new_game(data, "heir", "门店租后买断", seed_base + 2)
	st_store_rentbuy.cash = 100000000
	EstateSim.lease_landmark(st_store_rentbuy, data, 0, "store")
	EstateSim.buy_landmark(st_store_rentbuy, data, 0, "store")
	var st_store_upgrade: GameState = TurnEngine.create_new_game(data, "heir", "门店租赁扩建", seed_base + 3)
	st_store_upgrade.cash = 100000000
	EstateSim.lease_landmark(st_store_upgrade, data, 0, "store")
	EstateSim.upgrade_site(st_store_upgrade, 0, data)
	var store_lv2: int = EstateSim.store_capacity_for_level(lm_store, 2)
	for st_v in [st_store_direct, st_store_rentbuy, st_store_upgrade]:
		_assert(int(EstateSim.get_site_by_landmark(st_v, 0).get("store_capacity", 0)) == store_lv2, "Store Path: direct/rent-buy/lease-upgrade share level-2 capacity=%d" % store_lv2)
	for st_v3 in [st_store_direct, st_store_rentbuy]:
		EstateSim.upgrade_site(st_v3, 0, data)
		_assert(int(EstateSim.get_site_by_landmark(st_v3, 0).get("store_capacity", 0)) == EstateSim.store_capacity_for_level(lm_store, 3), "Store Path: next upgrade stays on the same absolute formula")
	var lm_mixed: Dictionary = data.landmarks_by_id[4]
	var st_store_rep: GameState = TurnEngine.create_new_game(data, "heir", "门店业态改造", seed_base + 4)
	st_store_rep.cash = 100000000
	EstateSim.buy_landmark(st_store_rep, data, 4, "store")
	EstateSim.repurpose_owned_site(st_store_rep, data, 4, "lab")
	EstateSim.repurpose_owned_site(st_store_rep, data, 4, "store")
	_assert(int(EstateSim.get_site_by_landmark(st_store_rep, 4).get("store_capacity", 0)) == EstateSim.store_capacity_for_level(lm_mixed, 2), "Store Path: repurpose does not reset or inflate capacity")
	var st_store_self: GameState = TurnEngine.create_new_game(data, "heir", "门店自建", seed_base + 5)
	st_store_self.cash = 500000000
	EstateSim.develop_vacant_land(st_store_self, data, 17, "store", true)
	for _i_sb in range(24):
		EstateSim.settle_monthly_construction(st_store_self, data, [])
	_assert(int(EstateSim.get_site_by_landmark(st_store_self, 17).get("store_capacity", 0)) == EstateSim.store_capacity_for_level(data.landmarks_by_id[17], 2), "Store Path: self-built completion uses the same formula")

	# ---- 研发楼：直接买断与租后买断/扩建一致，科研区加成不再因直买被吃低 ----
	var lm_lab: Dictionary = data.landmarks_by_id[3]
	var st_lab_direct: GameState = TurnEngine.create_new_game(data, "heir", "研发直买", seed_base + 6)
	st_lab_direct.cash = 100000000
	EstateSim.buy_landmark(st_lab_direct, data, 3, "lab")
	var st_lab_rentbuy: GameState = TurnEngine.create_new_game(data, "heir", "研发租后买断", seed_base + 7)
	st_lab_rentbuy.cash = 100000000
	EstateSim.lease_landmark(st_lab_rentbuy, data, 3, "lab")
	EstateSim.buy_landmark(st_lab_rentbuy, data, 3, "lab")
	var st_lab_upgrade: GameState = TurnEngine.create_new_game(data, "heir", "研发租赁扩建", seed_base + 8)
	st_lab_upgrade.cash = 100000000
	EstateSim.lease_landmark(st_lab_upgrade, data, 3, "lab")
	EstateSim.upgrade_site(st_lab_upgrade, 3, data)
	var lab_lv2: float = EstateSim.lab_rd_bonus_for_level(lm_lab, 2)
	for st_lv in [st_lab_direct, st_lab_rentbuy, st_lab_upgrade]:
		_assert(is_equal_approx(float(EstateSim.get_site_by_landmark(st_lv, 3).get("rd_speed_bonus", 0.0)), lab_lv2), "Lab Path: direct/rent-buy/lease-upgrade share level-2 R&D bonus=%.2f" % lab_lv2)
	var st_lab_rep: GameState = TurnEngine.create_new_game(data, "heir", "研发业态改造", seed_base + 9)
	st_lab_rep.cash = 100000000
	EstateSim.buy_landmark(st_lab_rep, data, 4, "lab")
	EstateSim.repurpose_owned_site(st_lab_rep, data, 4, "store")
	EstateSim.repurpose_owned_site(st_lab_rep, data, 4, "lab")
	_assert(is_equal_approx(float(EstateSim.get_site_by_landmark(st_lab_rep, 4).get("rd_speed_bonus", 0.0)), EstateSim.lab_rd_bonus_for_level(lm_mixed, 2)), "Lab Path: repurpose uses zone-aware formula")
	var st_lab_self: GameState = TurnEngine.create_new_game(data, "heir", "研发自建", seed_base + 10)
	st_lab_self.cash = 500000000
	EstateSim.develop_vacant_land(st_lab_self, data, 15, "lab", true)
	for _i_sl in range(24):
		EstateSim.settle_monthly_construction(st_lab_self, data, [])
	_assert(is_equal_approx(float(EstateSim.get_site_by_landmark(st_lab_self, 15).get("rd_speed_bonus", 0.0)), EstateSim.lab_rd_bonus_for_level(data.landmarks_by_id[15], 2)), "Lab Path: self-built lab keeps research-district bonus")

	# ---- 工厂：直接买断/租后买断/扩建/自建/改造同源，不再出现三条产能曲线 ----
	var lm_fac: Dictionary = data.landmarks_by_id[2]
	var st_fac_direct: GameState = TurnEngine.create_new_game(data, "heir", "工厂直买", seed_base + 11)
	st_fac_direct.cash = 100000000
	EstateSim.buy_landmark(st_fac_direct, data, 2, "factory")
	var st_fac_rentbuy: GameState = TurnEngine.create_new_game(data, "heir", "工厂租后买断", seed_base + 12)
	st_fac_rentbuy.cash = 100000000
	EstateSim.lease_landmark(st_fac_rentbuy, data, 2, "factory")
	EstateSim.buy_landmark(st_fac_rentbuy, data, 2, "factory")
	var st_fac_upgrade: GameState = TurnEngine.create_new_game(data, "heir", "工厂租赁扩建", seed_base + 13)
	st_fac_upgrade.cash = 100000000
	EstateSim.lease_landmark(st_fac_upgrade, data, 2, "factory")
	EstateSim.upgrade_site(st_fac_upgrade, 2, data)
	var fac_lv2: int = EstateSim.factory_capacity_for_level(lm_fac, 2)
	for st_fv in [st_fac_direct, st_fac_rentbuy, st_fac_upgrade]:
		_assert(int(EstateSim.get_site_by_landmark(st_fv, 2).get("factory_capacity", 0)) == fac_lv2, "Factory Path: direct/rent-buy/lease-upgrade share level-2 capacity=%d" % fac_lv2)
	var st_fac_self: GameState = TurnEngine.create_new_game(data, "heir", "工厂自建", seed_base + 14)
	st_fac_self.cash = 500000000
	EstateSim.develop_vacant_land(st_fac_self, data, 16, "factory", true)
	for _i_sf in range(24):
		EstateSim.settle_monthly_construction(st_fac_self, data, [])
	_assert(int(EstateSim.get_site_by_landmark(st_fac_self, 16).get("factory_capacity", 0)) == EstateSim.factory_capacity_for_level(data.landmarks_by_id[16], 2), "Factory Path: self-built completion uses the same formula")
	var st_fac_rep: GameState = TurnEngine.create_new_game(data, "heir", "工厂业态改造", seed_base + 15)
	st_fac_rep.cash = 100000000
	EstateSim.buy_landmark(st_fac_rep, data, 2, "factory")
	EstateSim.repurpose_owned_site(st_fac_rep, data, 2, "lab")
	EstateSim.repurpose_owned_site(st_fac_rep, data, 2, "factory")
	_assert(int(EstateSim.get_site_by_landmark(st_fac_rep, 2).get("factory_capacity", 0)) == fac_lv2, "Factory Path: repurpose keeps capacity on the absolute formula")

	# ---- 自建总部：扩建绝不降容，改造与扩建同级同值 ----
	var lm_hq_self: Dictionary = data.landmarks_by_id[15]
	var st_hq_self: GameState = TurnEngine.create_new_game(data, "heir", "自建总部", seed_base + 16)
	st_hq_self.cash = 500000000
	EstateSim.develop_vacant_land(st_hq_self, data, 15, "hq", true)
	for _i_hq in range(24):
		EstateSim.settle_monthly_construction(st_hq_self, data, [])
	var hq_lv2_cap: int = int(EstateSim.get_site_by_landmark(st_hq_self, 15).get("store_capacity", 0))
	_assert(hq_lv2_cap == EstateSim.hq_store_capacity_for_level(lm_hq_self, 2, true), "Self-built HQ: completion uses self-built floor")
	st_hq_self.cash = 500000000
	EstateSim.upgrade_site(st_hq_self, 15, data)
	var hq_lv3_cap: int = int(EstateSim.get_site_by_landmark(st_hq_self, 15).get("store_capacity", 0))
	_assert(hq_lv3_cap == EstateSim.hq_store_capacity_for_level(lm_hq_self, 3, true) and hq_lv3_cap > hq_lv2_cap, "Self-built HQ: upgrade must never shrink store capacity (Lv2=%d Lv3=%d)" % [hq_lv2_cap, hq_lv3_cap])
	EstateSim.repurpose_owned_site(st_hq_self, data, 15, "lab")
	EstateSim.repurpose_owned_site(st_hq_self, data, 15, "hq")
	_assert(int(EstateSim.get_site_by_landmark(st_hq_self, 15).get("store_capacity", 0)) == hq_lv3_cap, "Self-built HQ: repurpose at same level matches upgraded capacity")

	# ---- 首发成本：立项预估与实际首发公式完全一致，含供应链压力与 0.50 下限 ----
	for cost_case in [{"doc": "", "yr": 2015}, {"doc": "", "yr": 2021}, {"doc": "industrial", "yr": 2015}, {"doc": "industrial", "yr": 2021}]:
		var stc: GameState = TurnEngine.create_new_game(data, "speculator", "成本预估一致", seed_base + 30 + int(cost_case.yr) % 10)
		stc.year = int(cost_case.yr)
		stc.month = 6
		stc.doctrine = String(cost_case.doc)
		var fc: Dictionary = OperationsSim.project_launch_forecast(stc, data, 16, [4, 3, 3], -1, 1, 1)
		var pred_c: Dictionary = OperationsSim.predecessor_preview(stc, 16)
		var reuse_c: Dictionary = OperationsSim.cross_category_reuse_preview(stc, 16) if int(pred_c.get("next_version", 1)) == 1 else {}
		var sv_c: Dictionary = SiliconValleySim.ready_blueprint_for_category(stc, 16)
		var hw_c: float = OperationsSim.hardware_launch_cost_mult(stc, 16, float(sv_c.get("hw_cost_discount", 0.0)) + float(reuse_c.get("hw_disc", 0.0)))
		var expected_c: int = OperationsSim._launch_unit_cost(stc.year, data.categories_by_id[16], int(fc.get("est_price", 0)), OperationsSim.RD_ROUTES[1], hw_c)
		_assert(expected_c == int(fc.get("est_cost", -1)), "Launch Cost: forecast==actual formula (doc=%s yr=%d preview=%d actual=%d)" % [String(cost_case.doc), int(cost_case.yr), int(fc.get("est_cost", -1)), expected_c])
		if String(cost_case.doc) == "industrial":
			_assert(float(ProgressionSim.era_and_strategy_bonuses(stc).get("hw_cost_mult", 1.0)) >= 0.5, "Industrial: hardware cost multiplier respects the 0.50 floor")
	var st_bp: GameState = TurnEngine.create_new_game(data, "speculator", "蓝图只读预估", seed_base + 40)
	st_bp.sv_blueprints = [{"category_id": 16, "ready": true, "hw_cost_discount": 0.06, "quality_cap_bonus": 3, "init_progress_bonus": 15}]
	var bp_before: int = st_bp.sv_blueprints.size()
	var fc_bp: Dictionary = OperationsSim.project_launch_forecast(st_bp, data, 16, [4, 3, 3], -1, 1, 1)
	_assert(st_bp.sv_blueprints.size() == bp_before, "Launch Cost: forecast must not consume the ready SV blueprint")
	var expected_bp: int = OperationsSim._launch_unit_cost(st_bp.year, data.categories_by_id[16], int(fc_bp.get("est_price", 0)), OperationsSim.RD_ROUTES[1], OperationsSim.hardware_launch_cost_mult(st_bp, 16, 0.06))
	_assert(expected_bp == int(fc_bp.get("est_cost", -1)), "Launch Cost: forecast includes SV hardware discount without consuming it")

	# ---- 战略流派：长期修正与抉择文案/分红比例同源 ----
	var st_doc_ind: GameState = TurnEngine.create_new_game(data, "speculator", "流派数值出口", seed_base + 41)
	st_doc_ind.doctrine = "industrial"
	var b_ind: Dictionary = ProgressionSim.era_and_strategy_bonuses(st_doc_ind)
	_assert(is_equal_approx(float(b_ind.get("factory_cap_mult", 0.0)), 1.25) and is_equal_approx(float(b_ind.get("sales_vol_mult", 0.0)), 1.30), "Doctrine: factory capacity and sales volume exposed from single source")
	var st_doc_cap: GameState = TurnEngine.create_new_game(data, "comeback", "资本流派出口", seed_base + 42)
	st_doc_cap.doctrine = "capital"
	var ds_cap: Dictionary = ProgressionSim.doctrine_summary(st_doc_cap)
	_assert("\n".join(ds_cap.get("lines", [])).contains("10.5"), "Doctrine: summary discloses the capital mandatory dividend rate")
	var st_hl: GameState = TurnEngine.create_new_game(data, "speculator", "流派抉择文案", seed_base + 43)
	st_hl.year = 1993
	st_hl.month = 1
	ProgressionSim.check_highlight_decisions(st_hl, data, [])
	var choice_labels: Array = []
	for ch_v in st_hl.pending_era_event.get("choices", []):
		choice_labels.append(String((ch_v as Dictionary).get("label", "")))
	var all_labels: String = "\n".join(choice_labels)
	_assert(all_labels.contains("销量×1.30") and all_labels.contains("10.5%") and all_labels.contains("销量×0.92"), "Doctrine: irreversible choice cards disclose permanent effects and costs")
	_assert(all_labels.contains("管理部费用-3%") and not all_labels.contains("-3%%"), "Doctrine: industrial choice renders a single literal percent sign")


func _game_at(data: DataLoader, year: int, month: int) -> GameState:
	var s := TurnEngine.create_new_game(data, "heir", "Review", 2222)
	s.year = year
	s.month = month
	s.turn_index = (year - 1984) * 12 + month - 1
	s.cash = 1000000000
	s.reset_month_ledger()
	return s


func _dividend_paid(events: Array) -> int:
	var amount := 0
	for event in events:
		if event.get("type", "") == "capital_mandatory_dividend":
			amount -= int(event.amount)
	return amount


func _check_accounts(data: DataLoader) -> void:
	var s := _game_at(data, 2024, 12)
	s.cash += 100000000
	s.record_ledger("other_operating_rev", 100000000)
	TurnEngine.advance_month(s, data)
	_assert(s.history.back().date == "2024年12月" and s.history.back().turn == 491, "历史记录按结算月保存")
	var legacy := s.to_dict()
	legacy.history[0].erase("settled_year")
	legacy.history[0].date = "2025年01月"
	legacy.history[0].turn = 492
	s = GameState.from_dict(legacy)
	_assert(s.history[0].date == "2024年12月" and s.history[0].turn == 491, "旧档跨年历史修正到实际结算月")
	s = GameState.from_dict(s.to_dict())
	_assert(s.history[0].turn == 491, "再次读档不得重复回拨")
	s.ipo_completed = true
	s.doctrine = "capital"
	var profit := 0
	var paid := 0
	for t in range(12):
		s.pending_era_event.clear()
		s.pending_npc_event.clear()
		paid += _dividend_paid(TurnEngine.advance_month(s, data))
		profit += StockSim.player_operating_profit(s)
	_assert(paid == roundi(maxi(0, profit) * 0.105), "2025 年经营利润 %d，实际分红 %d，应排除上年 12 月" % [profit, paid])

	s = _game_at(data, 2025, 12)
	s.ipo_completed = true
	s.doctrine = "capital"
	s.ecosystem_level = 3
	s.ecosystem_devs = 2000
	paid = _dividend_paid(TurnEngine.advance_month(s, data))
	profit = StockSim.player_operating_profit(s)
	_assert(profit > 0 and paid == roundi(profit * 0.105), "仅当年 12 月有记录，经营利润 %d，实际分红 %d，应包含生态分成" % [profit, paid])

	s = _game_at(data, 2026, 12)
	s.ipo_completed = true
	s.doctrine = "capital"
	s.cash += 10000000
	s.record_ledger("other_operating_rev", 10000000)
	var first := _dividend_paid(TurnEngine.advance_month(s, data))
	# 对应 settings_saves_panel.gd 的无尽模式按钮
	s.endless_mode = true
	s.completed_43_years = false
	s = GameState.from_dict(s.to_dict())
	var history_size := s.history.size()
	var second := _dividend_paid(TurnEngine.advance_month(s, data))
	_assert(s.history.size() == history_size and s.year == 2027 and s.month == 1 and s.hof_43y_recorded, "无尽接续时仅打开 2027 年 1 月")
	TurnEngine.advance_month(s, data)
	_assert(s.history.size() == history_size + 1 and s.history.back().date == "2027年01月", "无尽首月正常结算一次")
	_assert(first > 0 and second == 0, "转无尽模式前后两次分红 %d、%d，应只分一次" % [first, second])


func _check_event(data: DataLoader, year: int, month: int, id: String) -> void:
	var s := _game_at(data, year, month)
	var seen := PackedStringArray()
	for t in range(4):
		TurnEngine.advance_month(s, data)
		if t == 0:
			_assert(s.deferred_era_ids.has(id) and not s.triggered_event_ids.has(id), "冲突时事件入队且尚未发放效果 " + id)
			s = GameState.from_dict(s.to_dict())
		if not s.pending_era_event.is_empty():
			seen.append(str(s.pending_era_event.get("id", "")))
			ProgressionSim.apply_era_choice(s, 0, data)
		s.pending_npc_event.clear()
	_assert(seen.count(id) == 1, "应出现 %s，实际出现 %s" % [id, ", ".join(seen)])


func _check_industry(data: DataLoader) -> void:
	var s := _game_at(data, 2024, 3)
	s.overseas_markets = ["sea"]
	for t in range(4):
		s.own_products.append({"age_months":20, "stock":0, "last_month_sold":0, "sell_price":4000, "unit_cost":1000, "category_id":17})
	var rng := RandomNumberGenerator.new()
	var nets: Array[int] = []
	for sold in range(2):
		rng.seed = 10
		s.own_products[0].last_month_sold = sold
		nets.append(IndustrySim._step_overseas_monthly(s, data, rng, []))
	_assert(nets[0] < nets[1] and nets[0] < 0, "上市 20 个月，零销量和售出一件的东南亚净收益分别为 %d、%d" % nets)
	s.own_products[0].last_month_sold = 0
	s.own_products.append({"age_months": 0})
	var base := int(IndustrySim._overseas_own_portfolio_stats(s).own_gp_base)
	_assert(base == roundi(14000 * EstateSim.era_ops_mult(s.year)), "仅首月没有销售记录的新品获得出海估值")
	s = _game_at(data, 2022, 6)
	s.ecosystem_level = 2
	s.ecosystem_devs = 200
	var shield := IndustrySim.ecosystem_demand_shield(s)
	IndustrySim._act_eco_clash_hold(s, {})
	var reduced := 0
	for t in range(8):
		if IndustrySim.ecosystem_demand_shield(s) < shield:
			reduced += 1
		s.turn_index += 1
	_assert(reduced == 6, "护城河减半应为 6 个月，实际 %d 个月" % reduced)
	IndustrySim._act_eco_clash_open_tools(s, {})
	var gross: Array[int] = []
	for offset in [5, 6]:
		var sample := GameState.from_dict(s.to_dict())
		sample.turn_index += int(offset)
		rng.seed = 42
		IndustrySim._step_ecosystem_monthly(sample, data, rng, [])
		gross.append(int(sample.month_ledger.other_operating_rev))
	_assert(gross[0] > 0 and absi(2 * gross[0] - gross[1]) <= 1, "开源工具链分成第 6 个月减半，第 7 个月恢复")


func _check_save(data: DataLoader) -> void:
	var temp := OS.get_user_data_dir()
	var folder := temp.path_join("zgc_review_" + str(OS.get_process_id()) + "_" + str(Time.get_ticks_usec()))
	if DirAccess.make_dir_absolute(folder) != OK:
		_assert(false, "无法创建临时测试目录")
		return
	var path := folder.path_join("sample.json")
	var backup := folder.path_join("prev.json")
	var s := _game_at(data, 2023, 2)
	s.configure_founder("陆云帆", "tsinghua")
	if not s.save_to_file(backup) or not s.save_to_file(path):
		_assert(false, "测试存档写入失败")
		return
	var slot := GameState.slot_meta(path)
	var loaded := GameState.load_from_file(path)
	_assert(slot.founder_name == "陆云帆" and slot.founder_talent_id == "tsinghua" and loaded.founder_name == slot.founder_name and loaded.founder_talent_id == slot.founder_talent_id, "存档预览与实际读取的姓名和天赋一致")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_assert(false, "临时文件无法写入")
		return
	f.store_string(JSON.stringify({"save_version":GameState.SAVE_VERSION}))
	f.close()
	_assert(not GameState.slot_meta(path).exists and GameState.load_from_file(path) == null, "仅含版本号的主档不得出现在可读槽位中")
	var saved := s.save_autosave(path, backup)
	var old := GameState.load_from_file(backup)
	_assert(saved and old != null and old.company_name == s.company_name, "仅含版本号的主档不应覆盖完好备份，备份公司名为 %s" % [old.company_name if old else "无法读取"])
	s.company_name = "Uncommitted"
	if s.save_to_file(path + ".tmp") and DirAccess.rename_absolute(path, path + ".old") == OK:
		var visible := bool(GameState.slot_meta(path).get("exists", false))
		var restored := GameState.load_from_file(path)
		_assert(visible and restored != null and restored.company_name == "Review", "模拟两次改名之间中断，槽位应可见且能恢复")
	else:
		_assert(false, "未能模拟存档改名")
	var first := folder.path_join("first.json")
	_assert(s.save_to_file(first + ".tmp") and GameState.load_from_file(first) != null and FileAccess.file_exists(first), "首次存档中断可恢复完整临时档")
	for p in [path, backup, path + ".tmp", path + ".old", first, first + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(folder)


func _run_phase_a_unit_tests(data: DataLoader) -> void:
	# (A3-a M2) 有效标尺 V2..V5 之和为 11/13/14/16，且 V5 零缺口（非技术流派）最多 1 个特质
	var expected_sums: Dictionary = {2: 11, 3: 13, 4: 14, 5: 16}
	for cid_m2 in [0, 20]:
		var cat_m2: Dictionary = data.categories_by_id.get(cid_m2, {})
		for ver_m2 in [2, 3, 4, 5]:
			var w_eff: Array = OperationsSim.effective_focus_benchmarks(cat_m2, ver_m2)
			var w_sum: int = int(w_eff[0]) + int(w_eff[1]) + int(w_eff[2])
			_assert(w_sum == int(expected_sums[ver_m2]), "PhaseA M2: cat=%d V%d effective benchmark sum == %d (got %d: %s)" % [cid_m2, ver_m2, int(expected_sums[ver_m2]), w_sum, str(w_eff)])
	var cat_ai: Dictionary = data.categories_by_id.get(20, {})
	var w_v5: Array = OperationsSim.effective_focus_benchmarks(cat_ai, 5)
	var budget_v5: int = OperationsSim.focus_budget_for_version(5)
	var max_zero_def_traits: int = 0
	for a0 in range(int(w_v5[0]), 9):
		for a1 in range(int(w_v5[1]), 9):
			var a2: int = budget_v5 - a0 - a1
			if a2 >= int(w_v5[2]) and a2 <= 8:
				var tb_v5: Dictionary = OperationsSim.focus_trait_bonuses([a0, a1, a2], 5, cat_ai, null)
				max_zero_def_traits = maxi(max_zero_def_traits, int(tb_v5.get("trait_count", 0)))
	_assert(max_zero_def_traits <= 1, "PhaseA M2: V5 zero-deficit allocation grants at most 1 trait for standard doctrine (got %d)" % max_zero_def_traits)
	var dims_ai: Array = cat_ai.get("dims", []) as Array
	var rec_v5: Array = OperationsSim.recommended_focus_for_category(cat_ai, budget_v5, 5)
	var gl_rec: String = OperationsSim.focus_grade_label(dims_ai, rec_v5, 5, null)
	var gl_flat: String = OperationsSim.focus_grade_label(dims_ai, [int(w_v5[0]), int(w_v5[1]) + 1, int(w_v5[2]) + 1], 5, null)
	_assert(gl_rec.begins_with("S+级") and not gl_flat.begins_with("S+级"), "PhaseA M2: S+ label requires zero-deficit + >=1 trait (rec=%s flat=%s)" % [gl_rec, gl_flat])
	var st_tech_m2: GameState = TurnEngine.create_new_game(data, "tsinghua", "技术标尺", 8801)
	st_tech_m2.doctrine = "tech"
	var tb_plain_v3: Dictionary = OperationsSim.focus_trait_bonuses([5, 5, 4], 3, cat_ai, null)
	var tb_tech_v3: Dictionary = OperationsSim.focus_trait_bonuses([5, 5, 4], 3, cat_ai, st_tech_m2)
	_assert(int(tb_tech_v3.get("threshold", 99)) == int(tb_plain_v3.get("threshold", 0)) - 1, "PhaseA M2: tech doctrine lowers V3+ trait threshold by 1")

	# (A3-d M10) NpcEventSim.scaled_event_cash 单调性与 35% 现金封顶
	var st_m10: GameState = TurnEngine.create_new_game(data, "speculator", "折算测企", 8802)
	st_m10.year = 2020
	st_m10.cash = 100000000
	st_m10.history = [{"gross_profit": 2000000}, {"gross_profit": 2000000}, {"gross_profit": 2000000}]
	var c_min: int = NpcEventSim.scaled_event_cash(st_m10, 5000, "minor")
	var c_med: int = NpcEventSim.scaled_event_cash(st_m10, 5000, "medium")
	var c_maj: int = NpcEventSim.scaled_event_cash(st_m10, 5000, "major")
	_assert(c_min <= c_med and c_med <= c_maj and c_maj > c_min, "PhaseA M10: scaled_event_cash is monotonic across minor/medium/major (%d <= %d <= %d)" % [c_min, c_med, c_maj])
	st_m10.history = [{"gross_profit": 5000000}, {"gross_profit": 5000000}, {"gross_profit": 5000000}]
	var c_maj_hi: int = NpcEventSim.scaled_event_cash(st_m10, 5000, "major")
	_assert(c_maj_hi > c_maj, "PhaseA M10: scaled_event_cash rises monotonically with GP3 (%d > %d)" % [c_maj_hi, c_maj])
	st_m10.cash = 400000
	var c_capped: int = NpcEventSim.scaled_event_cash(st_m10, 5000, "major")
	_assert(c_capped <= int(floor(0.35 * float(st_m10.cash))), "PhaseA M10: scaled_event_cash respects 35%% cash cap (%d <= %d)" % [c_capped, int(floor(0.35 * float(st_m10.cash)))])

	# (A3-e M11) 同品类蚕食与代理货架注意力
	var cm1: float = MarketSim.category_cannibalization_mult(1)
	var cm2: float = MarketSim.category_cannibalization_mult(2)
	var cm3: float = MarketSim.category_cannibalization_mult(3)
	_assert(is_equal_approx(cm1, 1.0) and is_equal_approx(cm2, 1.0 / 1.65) and is_equal_approx(cm3, 1.0 / 2.30) and cm1 > cm2 and cm2 > cm3,
		"PhaseA M11: category_cannibalization_mult follows 1/(1+0.65*(k-1)) (%.3f, %.3f, %.3f)" % [cm1, cm2, cm3])
	var st_m11: GameState = TurnEngine.create_new_game(data, "speculator", "货架测企", 8803)
	var attn_4: float = MarketSim.agency_shelf_attention_mult(st_m11, 4)
	var attn_12_base: float = MarketSim.agency_shelf_attention_mult(st_m11, 12)
	st_m11.owned_sites.append({"landmark_id": 0, "name": "电子城门店", "mode": "rent", "role": "store", "store_capacity": 200})
	var attn_12_store: float = MarketSim.agency_shelf_attention_mult(st_m11, 12)
	_assert(is_equal_approx(attn_4, 1.0) and attn_12_base < 1.0 and attn_12_store > attn_12_base,
		"PhaseA M11: agency_shelf_attention_mult dilutes above S_ref and improves with stores (4=%.3f 12base=%.3f 12store=%.3f)" % [attn_4, attn_12_base, attn_12_store])

	# (A3-b M8) 紧急变卖计划预览与执行严格一致，且保护唯一总部
	var st_m8: GameState = TurnEngine.create_new_game(data, "heir", "变卖一致测企", 8804)
	st_m8.year = 1995; st_m8.month = 6; st_m8.turn_index = 138
	st_m8.cash = -80000
	st_m8.stocks[0]["held_shares"] = 1000
	st_m8.stocks[0]["price"] = 25.0
	st_m8.stocks[0]["avg_cost"] = 20.0
	st_m8.owned_sites.append({"landmark_id": 0, "name": "硅街门店", "mode": "owned", "role": "store", "level": 1, "store_capacity": 240})
	var target_m8: int = 120000
	var plan_m8: Dictionary = EstateSim.emergency_liquidation_plan(st_m8, data, target_m8, 0.80)
	var exec_m8: Dictionary = EstateSim.execute_emergency_liquidation(st_m8, data, target_m8, 0.80)
	_assert(int(plan_m8.get("proceeds", -1)) > 0 and int(exec_m8.get("proceeds", -2)) == int(plan_m8.get("proceeds", -1)),
		"PhaseA M8: emergency_liquidation_plan proceeds matches execute (%d vs %d)" % [int(plan_m8.get("proceeds", -1)), int(exec_m8.get("proceeds", -2))])
	_assert(st_m8.cash == int(plan_m8.get("after_cash", -999999)),
		"PhaseA M8: post-liquidation cash equals plan.after_cash (%d vs %d)" % [st_m8.cash, int(plan_m8.get("after_cash", -999999))])
	_assert((exec_m8.get("stocks", []) as Array).size() == (plan_m8.get("stocks", []) as Array).size() and (exec_m8.get("sites", []) as Array).size() == (plan_m8.get("sites", []) as Array).size(),
		"PhaseA M8: executed stock/site liquidation list matches preview")
	_assert(EstateSim.sites_by_role(st_m8, "hq").size() >= 1, "PhaseA M8: emergency liquidation never sells the lone HQ")

	# (A1/A2) apply_era_choice 统一 action 分发（std_fund / cliff_pivot / winter_hunt / liquidity_hold）
	var st_act: GameState = TurnEngine.create_new_game(data, "tsinghua", "动作分发测企", 8805)
	st_act.year = 1997; st_act.month = 3; st_act.turn_index = 159; st_act.cash = 2000000
	st_act.pending_era_event = {"id": "std_test", "title": "标准战测试", "choices": [{"label": "联盟基金", "action": "std_fund", "war_id": "std_test", "war_name": "测试标准", "cats": [0], "fund": 200000, "base_fund": 180000}]}
	var res_std: Dictionary = ProgressionSim.apply_era_choice(st_act, 0, data)
	_assert(bool(res_std.get("ok", false)) and st_act.standard_wars.size() == 1 and st_act.cash == 1800000,
		"PhaseA Action: apply_era_choice dispatches std_fund and starts active war")
	st_act.pending_era_event = {"id": "cliff_test", "title": "断崖测试", "choices": [{"label": "押注转型", "action": "cliff_pivot", "old_cat_id": 11, "old_cat_name": "汉卡", "successor_id": 0, "successor_name": "软件", "old_best_q": 82, "pivot_cost": 50000}]}
	var res_clf: Dictionary = ProgressionSim.apply_era_choice(st_act, 0, data)
	_assert(bool(res_clf.get("ok", false)) and st_act.cliff_decisions.has("11") and int((st_act.cliff_decisions["11"] as Dictionary).get("choice", -1)) == 1,
		"PhaseA Action: apply_era_choice dispatches cliff_pivot and records cliff_decisions")
	st_act.pending_era_event = {"id": "winter_test", "title": "寒冬测试", "choices": [{"label": "逆周期抄底", "action": "winter_hunt", "year": 2001}]}
	var res_win: Dictionary = ProgressionSim.apply_era_choice(st_act, 0, data)
	_assert(bool(res_win.get("ok", false)) and String(res_win.get("open_panel", "")) == "rivalry",
		"PhaseA Action: apply_era_choice dispatches winter_hunt and returns open_panel='rivalry'")
	st_act.liquidity_crisis = {"stage": 1, "deficit": 50000, "target_cash": 60000, "turn": st_act.turn_index}
	st_act.pending_era_event = {"id": "liq_test", "title": "危机测试", "choices": [{"label": "硬扛", "action": "liquidity_hold"}]}
	var res_liq: Dictionary = ProgressionSim.apply_era_choice(st_act, 0, data)
	_assert(bool(res_liq.get("ok", false)) and int(st_act.liquidity_crisis.get("stage", 0)) == 2,
		"PhaseA Action: apply_era_choice dispatches liquidity_hold and advances stage to 2")
	# 现金不足守卫：std_fund / cliff_pivot 拒绝部分扣款并保留事件；M10 支出严格 <= 35% 现金且正向奖励不被低现金封顶
	st_act.cash = 10000
	st_act.pending_era_event = {"id": "std_poor", "title": "资金不足测试", "choices": [{"label": "观望", "action": "std_watch"}, {"label": "联盟基金", "action": "std_fund", "war_id": "std_poor", "war_name": "测试标准2", "cats": [0], "fund": 200000}]}
	var res_std_poor: Dictionary = ProgressionSim.apply_era_choice(st_act, 1, data)
	_assert((not bool(res_std_poor.get("ok", true))) and st_act.cash == 10000 and not st_act.pending_era_event.is_empty(),
		"PhaseA Guard: std_fund rejects insufficient cash without partial deduction")
	st_act.pending_era_event = {"id": "cliff_poor", "title": "断崖不足测试", "choices": [{"label": "收割", "action": "cliff_harvest"}, {"label": "押注", "action": "cliff_pivot", "old_cat_id": 12, "successor_id": 17, "pivot_cost": 80000}]}
	var res_clf_poor: Dictionary = ProgressionSim.apply_era_choice(st_act, 1, data)
	_assert((not bool(res_clf_poor.get("ok", true))) and st_act.cash == 10000 and not st_act.pending_era_event.is_empty(),
		"PhaseA Guard: cliff_pivot rejects insufficient cash without partial deduction")
	st_act.pending_era_event = {}
	st_act.history = [{"gross_profit": 200000}, {"gross_profit": 200000}, {"gross_profit": 200000}]
	var cost_low_c: int = NpcEventSim.scaled_event_cash(st_act, 6000, "medium", false)
	var rew_low_c: int = NpcEventSim.scaled_event_cash(st_act, 20000, "major", true)
	_assert(cost_low_c <= 3500 and rew_low_c >= 20000,
		"PhaseA M10: low-cash cost strictly <=35%% cash (%d <= 3500) while positive reward stays uncapped (%d >= 20000)" % [cost_low_c, rew_low_c])

	# (save/backwards-compat) 旧档 from_dict 静默基线与流派推断
	var leg_d: Dictionary = TurnEngine.create_new_game(data, "speculator", "旧档静默测企", 8806).to_dict()
	leg_d.erase("doctrine")
	leg_d.erase("nw_ladder_rank")
	leg_d.erase("overtaken_rivals")
	leg_d.erase("standard_wars")
	leg_d.erase("standards_held")
	leg_d.erase("cliff_decisions")
	leg_d.erase("liquidity_crisis")
	leg_d["story_flags"] = {"route_industrial_steady": true}
	leg_d["cash"] = 25000000
	var st_old: GameState = GameState.from_dict(leg_d)
	_assert(st_old.doctrine == "industrial" and st_old.nw_ladder_rank == -1 and st_old.overtaken_rivals.is_empty(),
		"PhaseA Compat: legacy from_dict infers industrial doctrine and sets silent nw_ladder_rank=-1")
	var chr_pre_old: int = st_old.chronicle.size()
	var old_evs: Array = TurnEngine.advance_month(st_old, data)
	var old_has_ladder: bool = false
	for ev_o in old_evs:
		var t_o: String = String((ev_o as Dictionary).get("type", ""))
		if t_o == "nw_ladder_up" or t_o == "rival_overtaken_top":
			old_has_ladder = true
	_assert((not old_has_ladder) and st_old.nw_ladder_rank >= 1,
		"PhaseA Compat: legacy first turn silently calibrates nw_ladder_rank without firing nw_ladder_up/rival_overtaken_top (rank=%d)" % st_old.nw_ladder_rank)
	var leg_cap_d: Dictionary = leg_d.duplicate(true)
	leg_cap_d["story_flags"] = {"route_capital_ipo": true}
	var st_old_cap: GameState = GameState.from_dict(leg_cap_d)
	var leg_none_d: Dictionary = leg_d.duplicate(true)
	leg_none_d["story_flags"] = {}
	var st_old_none: GameState = GameState.from_dict(leg_none_d)
	_assert(st_old_cap.doctrine == "capital" and st_old_none.doctrine == "" and chr_pre_old >= 0,
		"PhaseA Compat: legacy from_dict infers capital or empty doctrine cleanly")


func _run_late_game_and_polish_unit_tests(data: DataLoader) -> void:
	# 1. 平台开放生态（L1）：升级 Lv1->Lv2->Lv3、护城河 +6%/+12%/+18%、月结分成与维护费账桶闭环、缺自研流失 10%、存档兼容
	var st_eco: GameState = TurnEngine.create_new_game(data, "tsinghua", "生态出海测企", 26801, 1, "2010")
	st_eco.year = 2014
	st_eco.month = 3
	st_eco.turn_index = (2014 - 1984) * 12 + 2
	st_eco.cash = 120000000
	st_eco.reputation = 85
	st_eco.own_products = [
		{"id": 1, "name": "云底座 1.0", "category_id": 19, "kind": "software", "version": 1, "weighted_score": 86, "quality": 86, "base_price": 4200, "sell_price": 4200, "unit_cost": 900, "stock": 400, "awareness": 75.0, "age_months": 3, "last_month_sold": 80, "obsolete": false},
		{"id": 2, "name": "智算终端 2.0", "category_id": 18, "kind": "hardware", "version": 2, "weighted_score": 85, "quality": 85, "base_price": 3800, "sell_price": 3800, "unit_cost": 1200, "stock": 400, "awareness": 75.0, "age_months": 4, "last_month_sold": 70, "obsolete": false},
		{"id": 3, "name": "大模型引擎 1.0", "category_id": 20, "kind": "software", "version": 1, "weighted_score": 88, "quality": 88, "base_price": 5000, "sell_price": 5000, "unit_cost": 1000, "stock": 400, "awareness": 75.0, "age_months": 2, "last_month_sold": 90, "obsolete": false},
	]
	_assert(is_equal_approx(IndustrySim.ecosystem_demand_shield(st_eco), 0.0), "Late L1: Lv0 ecosystem demand shield == 0.0")
	var eco_inf0: Dictionary = IndustrySim.ecosystem_upgrade_info(st_eco, data)
	_assert(bool(eco_inf0.get("can_upgrade", false)) and int(eco_inf0.get("next_level", 0)) == 1, "Late L1: 2014 eligible to upgrade to Lv1")
	var up1: Dictionary = IndustrySim.upgrade_ecosystem(st_eco, data)
	_assert(bool(up1.get("ok", false)) and st_eco.ecosystem_level == 1 and st_eco.ecosystem_devs > 0 and is_equal_approx(IndustrySim.ecosystem_demand_shield(st_eco), 0.06),
		"Late L1: Lv1 upgrade succeeds with devs>0 and +6%% shield")
	st_eco.reset_month_ledger()
	TurnEngine.advance_month(st_eco, data)
	var eco_other_net: int = int(st_eco.last_month_summary.get("other_cash_net", -999))
	_assert(st_eco.ecosystem_devs > 30 and eco_other_net == 0,
		"Late L1: monthly step grows devs (%d) and keeps ledger other_cash_net==0 (got %d)" % [st_eco.ecosystem_devs, eco_other_net])
	# 升级至 Lv2（2016+）与 Lv3（2019+）
	st_eco.year = 2016
	st_eco.month = 5
	st_eco.turn_index = (2016 - 1984) * 12 + 4
	st_eco.ecosystem_devs = 80
	var up2: Dictionary = IndustrySim.upgrade_ecosystem(st_eco, data)
	_assert(bool(up2.get("ok", false)) and st_eco.ecosystem_level == 2 and is_equal_approx(IndustrySim.ecosystem_demand_shield(st_eco), 0.12),
		"Late L1: Lv2 upgrade succeeds with +12%% shield")
	st_eco.year = 2019
	st_eco.month = 6
	st_eco.turn_index = (2019 - 1984) * 12 + 5
	st_eco.ecosystem_devs = 250
	var up3: Dictionary = IndustrySim.upgrade_ecosystem(st_eco, data)
	_assert(bool(up3.get("ok", false)) and st_eco.ecosystem_level == 3 and is_equal_approx(IndustrySim.ecosystem_demand_shield(st_eco), 0.18),
		"Late L1: Lv3 upgrade succeeds with +18%% shield")
	# 无在售自研时开发者流失 10%
	var st_churn: GameState = GameState.from_dict(st_eco.to_dict())
	st_churn.own_products.clear()
	st_churn.active_projects.clear()
	var devs_pre_churn: int = st_churn.ecosystem_devs
	var ch_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	ch_rng.seed = 901
	IndustrySim.step_monthly(st_churn, data, ch_rng, [])
	_assert(st_churn.ecosystem_devs < devs_pre_churn, "Late L1: no active own products causes developer churn (%d -> %d)" % [devs_pre_churn, st_churn.ecosystem_devs])

	# 2. 全球化出海远征（L2）：三区开拓（sea/eu/na）、月结增量营收入账与账桶闭环、active_summary 与存档往返兼容
	st_eco.year = 2020
	st_eco.month = 3
	st_eco.turn_index = (2020 - 1984) * 12 + 2
	st_eco.cash = 150000000
	for op_restock in st_eco.own_products:
		(op_restock as Dictionary)["stock"] = 400
	var ov_info: Array = IndustrySim.overseas_market_info(st_eco, data)
	_assert(ov_info.size() == 3, "Late L2: overseas_market_info exposes all 3 regions (sea/eu/na)")
	var ex_sea: Dictionary = IndustrySim.expand_overseas_market(st_eco, data, "sea")
	var ex_eu: Dictionary = IndustrySim.expand_overseas_market(st_eco, data, "eu")
	var ex_na: Dictionary = IndustrySim.expand_overseas_market(st_eco, data, "na")
	var ex_dup: Dictionary = IndustrySim.expand_overseas_market(st_eco, data, "sea")
	_assert(bool(ex_sea.get("ok", false)) and bool(ex_eu.get("ok", false)) and bool(ex_na.get("ok", false)) and not bool(ex_dup.get("ok", true)) and st_eco.overseas_markets.size() == 3,
		"Late L2: expands sea/eu/na cleanly and rejects duplicate region")
	st_eco.reset_month_ledger()
	TurnEngine.advance_month(st_eco, data)
	var ov_other_net: int = int(st_eco.last_month_summary.get("other_cash_net", -999))
	_assert(st_eco.overseas_revenue_total > 0 and st_eco.ecosystem_revenue_total > 0 and ov_other_net == 0,
		"Late L2: monthly step books overseas(%d) & ecosystem(%d) revenue with other_cash_net==0 (got %d)" % [st_eco.overseas_revenue_total, st_eco.ecosystem_revenue_total, ov_other_net])
	var sum_ind: Dictionary = IndustrySim.active_summary(st_eco)
	_assert(int(sum_ind.get("ecosystem_level", 0)) == 3 and int(sum_ind.get("ecosystem_devs", 0)) == st_eco.ecosystem_devs and int(sum_ind.get("overseas_count", 0)) == 3 and (sum_ind.get("overseas_markets", []) as Array).size() == 3,
		"Late L1/L2: IndustrySim.active_summary reports ecosystem_level, ecosystem_devs, overseas_count, overseas_markets")
	var st_eco_rt: GameState = GameState.from_dict(st_eco.to_dict())
	_assert(st_eco_rt.ecosystem_level == 3 and st_eco_rt.ecosystem_devs == st_eco.ecosystem_devs and st_eco_rt.ecosystem_revenue_total == st_eco.ecosystem_revenue_total and st_eco_rt.overseas_markets.size() == 3 and st_eco_rt.overseas_revenue_total == st_eco.overseas_revenue_total,
		"Late L1/L2: GameState to_dict/from_dict preserves all 5 ecosystem/overseas fields")
	var old_no_late: Dictionary = st_eco.to_dict()
	old_no_late.erase("ecosystem_level")
	old_no_late.erase("ecosystem_devs")
	old_no_late.erase("ecosystem_revenue_total")
	old_no_late.erase("overseas_markets")
	old_no_late.erase("overseas_revenue_total")
	var st_old_late: GameState = GameState.from_dict(old_no_late)
	_assert(st_old_late.ecosystem_level == 0 and st_old_late.ecosystem_devs == 0 and st_old_late.overseas_markets.is_empty(),
		"Late L1/L2 Compat: legacy save missing ecosystem/overseas fields defaults safely to 0 / []")
	# 后期事件现金不足严审
	var st_poor_late: GameState = TurnEngine.create_new_game(data, "speculator", "现金严审", 26802)
	st_poor_late.cash = 10000
	var poor_r: Dictionary = IndustrySim.apply_choice_action(st_poor_late, data, {"action": "late_sea_direct", "late_cost": 500000})
	_assert(not bool(poor_r.get("ok", true)) and st_poor_late.cash == 10000 and st_poor_late.overseas_markets.is_empty(),
		"Late Decisions: apply_choice_action strictly rejects unaffordable late_cost without mutating state")

	# 3. SSS 帝国双柱硬门槛降级守卫
	var st_sss: GameState = TurnEngine.create_new_game(data, "heir", "帝国双柱测企", 26803)
	st_sss.year = 2026
	st_sss.month = 12
	st_sss.turn_index = 515
	st_sss.cash = 9000000000
	st_sss.reputation = 100
	st_sss.ipo_completed = true
	st_sss.ipo_year = 2005
	st_sss.total_own_products_launched = 25
	st_sss.total_premium_products = 22
	st_sss.office_facilities = {"lab": 4, "sales": 4, "mgmt": 4}
	st_sss.protag_goal_done = true
	st_sss.hardcore_mode = true
	st_sss.challenge_mode = "pure_rd"
	st_sss.total_oem_profit = 500000
	for ms_d in data.milestones:
		st_sss.achieved_milestones[String((ms_d as Dictionary).get("id", ""))] = "2020年01月"
	st_sss.standards_held.clear()
	st_sss.ma_deals_done = 0
	st_sss.ecosystem_level = 0
	st_sss.overseas_markets.clear()
	var ev_1pil: Dictionary = ProgressionSim.evaluate_final_score(st_sss, data)
	_assert(int(ev_1pil.get("score", 0)) >= ProgressionSim.GRADE_SSS and String(ev_1pil.get("grade", "")) == "SS" and bool(ev_1pil.get("sss_pillar_capped", false)) and int(ev_1pil.get("sss_pillars_met", -1)) == 1 and int(ev_1pil.get("sss_pillars_need", 0)) == 2 and (ev_1pil.get("sss_pillars", []) as Array).size() == 4 and not String(ev_1pil.get("sss_diagnosis", "")).is_empty(),
		"SSS Dual-Pillar Guard: score>=%d with only 1/2 pillars is capped at SS (score=%d grade=%s met=%d)" % [ProgressionSim.GRADE_SSS, int(ev_1pil.get("score", 0)), String(ev_1pil.get("grade", "")), int(ev_1pil.get("sss_pillars_met", -1))])
	st_sss.overseas_markets = ["sea"]
	var ev_2pil: Dictionary = ProgressionSim.evaluate_final_score(st_sss, data)
	_assert(String(ev_2pil.get("grade", "")) == "SSS" and not bool(ev_2pil.get("sss_pillar_capped", true)) and int(ev_2pil.get("sss_pillars_met", 0)) == 2,
		"SSS Dual-Pillar Guard: adding 2nd pillar (overseas) unlocks SSS cleanly (grade=%s met=%d)" % [String(ev_2pil.get("grade", "")), int(ev_2pil.get("sss_pillars_met", 0))])

	# 4. Nit #3 修复（防负债免疫）：scaled_event_cash 当 cash <= 0 且非正向奖励时返回 20% 应急/违约最低底线；正向奖励不受影响；正现金仍封顶 <=35%
	var st_zero: GameState = TurnEngine.create_new_game(data, "comeback", "零现金测企", 26804)
	st_zero.cash = 0
	var c_zero: int = NpcEventSim.scaled_event_cash(st_zero, 5000, "medium", false)
	var r_zero: int = NpcEventSim.scaled_event_cash(st_zero, 5000, "medium", true)
	st_zero.cash = -18000
	var c_neg: int = NpcEventSim.scaled_event_cash(st_zero, 5000, "major", false)
	var r_neg: int = NpcEventSim.scaled_event_cash(st_zero, 5000, "major", true)
	var c_tiny: int = NpcEventSim.scaled_event_cash(st_zero, 300, "minor", false)
	_assert(c_zero == 1000 and c_neg == 1000 and c_tiny == 100 and r_zero >= 5000 and r_neg >= 5000,
		"Nit #3 Fix scaled_event_cash: cash<=0 enforces 20%% floor (min 100) for expenses (%d/%d/%d) while preserving rewards (%d/%d)" % [c_zero, c_neg, c_tiny, r_zero, r_neg])

	# 5. G1 海外市场真实盈亏（合规运营成本 + 36 月新鲜度衰减 + 亏损月份扣现记 opex）与 withdraw_overseas_market 撤出止损
	var st_ov_loss: GameState = TurnEngine.create_new_game(data, "tsinghua", "出海止损测企", 26805, 1, "2010")
	st_ov_loss.year = 2021
	st_ov_loss.month = 6
	st_ov_loss.turn_index = (2021 - 1984) * 12 + 5
	st_ov_loss.cash = 50000000
	st_ov_loss.reputation = 88
	st_ov_loss.overseas_markets = ["eu", "na"]
	st_ov_loss.overseas_revenue_total = 1234567
	# 老化且品类不匹配的低销自研产品：触发 -40% 新鲜度衰减与低适配度，毛利远低于 EU+NA 合规月费 -> 必发生真实单月亏损
	st_ov_loss.own_products = [
		{"id": 11, "name": "老化外设 1.0", "category_id": 7, "kind": "hardware", "version": 1, "weighted_score": 76, "quality": 76, "base_price": 1200, "sell_price": 1200, "unit_cost": 700, "stock": 50, "awareness": 40.0, "age_months": 48, "last_month_sold": 10, "obsolete": false},
	]
	var ov_info_loss: Array = IndustrySim.overseas_market_info(st_ov_loss, data)
	var eu_meta: Dictionary = {}
	for ov_i in ov_info_loss:
		if String((ov_i as Dictionary).get("id", "")) == "eu":
			eu_meta = ov_i as Dictionary
	_assert(int(eu_meta.get("est_monthly_maint", 0)) > 0 and not String(eu_meta.get("affinity_hint", "")).is_empty() and bool(eu_meta.get("is_stale", false)) and int(eu_meta.get("est_monthly_net", 0)) < 0,
		"G1 Overseas Meta: exposes est_monthly_maint(%d), affinity_hint, is_stale and negative est_monthly_net(%d)" % [int(eu_meta.get("est_monthly_maint", 0)), int(eu_meta.get("est_monthly_net", 0))])
	st_ov_loss.reset_month_ledger()
	var cash_pre_ov: int = st_ov_loss.cash
	var ov_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	ov_rng.seed = 26805
	var ov_evs: Array = []
	var ov_net_m: int = IndustrySim._step_overseas_monthly(st_ov_loss, data, ov_rng, ov_evs)
	var ov_opex: int = int(st_ov_loss.month_ledger.get("operating_expense", 0))
	var has_loss_ev: bool = false
	for oe in ov_evs:
		if String((oe as Dictionary).get("type", "")) == "overseas_loss":
			has_loss_ev = true
	_assert(ov_net_m < 0 and st_ov_loss.cash == cash_pre_ov + ov_net_m and ov_opex > 0 and has_loss_ev,
		"G1 Overseas Loss: stale/mismatched overseas month records real net loss (%d), deducts cash, books opex (%d) and emits overseas_loss" % [ov_net_m, ov_opex])
	var wd_r: Dictionary = IndustrySim.withdraw_overseas_market(st_ov_loss, "na")
	var wd_dup: Dictionary = IndustrySim.withdraw_overseas_market(st_ov_loss, "na")
	_assert(bool(wd_r.get("ok", false)) and not bool(wd_dup.get("ok", true)) and not st_ov_loss.overseas_markets.has("na") and st_ov_loss.overseas_revenue_total == 1234567,
		"G1 Withdraw Stop-Loss: withdraw_overseas_market removes NA, rejects duplicate withdraw, and preserves historical overseas_revenue_total")

	# 6. G3 平台生态友商补贴抢人事件（eco_clash_2017 / eco_clash_2021）三选项与现金严审
	var st_clash: GameState = TurnEngine.create_new_game(data, "tsinghua", "生态抢人测企", 26806, 1, "2010")
	st_clash.year = 2017
	st_clash.month = 5
	st_clash.turn_index = (2017 - 1984) * 12 + 4
	st_clash.ecosystem_level = 2
	st_clash.ecosystem_devs = 200
	st_clash.cash = 50000000
	st_clash.pending_era_event = {}
	var clash_evs: Array = []
	IndustrySim._check_late_game_decisions(st_clash, data, clash_evs)
	var clash_ev: Dictionary = st_clash.pending_era_event
	_assert(String(clash_ev.get("id", "")) == "eco_clash_2017" and int(clash_ev.get("neutral_idx", -1)) == 0 and String(clash_ev.get("art_key", "")) == "event_ai_compute" and (clash_ev.get("choices", []) as Array).size() == 3,
		"G3 Eco Clash Trigger: spawns eco_clash_2017 with neutral_idx=0, art_key=event_ai_compute and 3 choices (got id=%s)" % String(clash_ev.get("id", "")))
	# 分支 0（坚守毛利不跟进）：免费，开发者流失 20%，护城河 6 个月减半
	var st_c0: GameState = GameState.from_dict(st_clash.to_dict())
	var r_c0: Dictionary = ProgressionSim.apply_era_choice(st_c0, 0, data)
	_assert(bool(r_c0.get("ok", false)) and st_c0.ecosystem_devs == 160 and is_equal_approx(IndustrySim.ecosystem_demand_shield(st_c0), 0.06),
		"G3 Eco Clash Choice 0 (Hold): free, devs 200->%d (-20%%), Lv2 shield halved to %.2f" % [st_c0.ecosystem_devs, IndustrySim.ecosystem_demand_shield(st_c0)])
	# 分支 1（对等补贴）：现金不足严审拒绝，现金充足保住开发者并 +15% & 声望 +2
	var st_c1_poor: GameState = GameState.from_dict(st_clash.to_dict())
	st_c1_poor.cash = 1000
	var r_c1_poor: Dictionary = ProgressionSim.apply_era_choice(st_c1_poor, 1, data)
	_assert(not bool(r_c1_poor.get("ok", true)) and st_c1_poor.cash == 1000 and st_c1_poor.ecosystem_devs == 200,
		"G3 Eco Clash Choice 1 (Poor Guard): rejects unaffordable match subsidy without mutating state")
	var st_c1: GameState = GameState.from_dict(st_clash.to_dict())
	var c1_cash0: int = st_c1.cash
	var c1_rep0: float = st_c1.rep_value()
	var r_c1: Dictionary = ProgressionSim.apply_era_choice(st_c1, 1, data)
	_assert(bool(r_c1.get("ok", false)) and st_c1.cash < c1_cash0 and st_c1.ecosystem_devs == 230 and st_c1.rep_value() > c1_rep0,
		"G3 Eco Clash Choice 1 (Match): spends cash, grows devs 200->%d (+15%%) and raises rep" % st_c1.ecosystem_devs)
	# 分支 2（开源核心工具链）：6 个月分成减半 + 开发者 +30% + 永久开源增速旗标
	var st_c2: GameState = GameState.from_dict(st_clash.to_dict())
	var r_c2: Dictionary = ProgressionSim.apply_era_choice(st_c2, 2, data)
	_assert(bool(r_c2.get("ok", false)) and st_c2.ecosystem_devs == 260 and bool(st_c2.story_flags.get("eco_open_toolchain", false)) and int(st_c2.story_flags.get("eco_rev_halved_until", -1)) == st_c2.turn_index + 6,
		"G3 Eco Clash Choice 2 (Open Toolchain): boosts devs 200->%d (+30%%), sets eco_open_toolchain & 6m rev halve" % st_c2.ecosystem_devs)


func _run_43_year_route(data: DataLoader, protag_id: String, seed_v: int, doctrine_plan: String = "industrial") -> GameState:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "测试科技", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		# Handle era & highlight events according to doctrine_plan
		if not st.pending_era_event.is_empty():
			var ev_id: String = String(st.pending_era_event.get("id", ""))
			var n_idx: int = int(st.pending_era_event.get("neutral_idx", -1))
			var pick_i: int = n_idx if n_idx >= 0 else (0 if st.cash > 250000 else 1)
			if ev_id == "hl_1993_corp":
				pick_i = 0 if doctrine_plan == "industrial" else (1 if doctrine_plan == "capital" else 2)
			elif ev_id.begins_with("std_") and doctrine_plan == "tech":
				pick_i = 1 if st.cash > 600000 else 2
			elif ev_id.begins_with("cliff_") and doctrine_plan == "tech":
				pick_i = 1
			elif ev_id.begins_with("winter_") and doctrine_plan == "capital":
				pick_i = 1
			var res_ev: Dictionary = ProgressionSim.apply_era_choice(st, pick_i, data)
			if not bool(res_ev.get("ok", false)):
				ProgressionSim.apply_era_choice(st, maxi(0, n_idx), data)
		# Pay down high-interest debt aggressively
		if st.debt > 0 and st.cash > 45000:
			TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))
		# Hire core staff by doctrine
		var staff_cap_target: int = 6 if doctrine_plan == "tech" else 5
		if st.staff.size() < staff_cap_target and st.cash > 12000:
			var cands: Array = TalentSim.available_candidates(st, data)
			if not cands.is_empty():
				var want_room: String = "lab" if (doctrine_plan == "tech" or st.staff.size() % 2 == 0) else "sales"
				TalentSim.hire_talent(st, data, int(cands[0]["id"]), want_room)
		# Keep loyalty healthy
		for emp in st.staff:
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15)
		# Agencies: industrial expands shelves, tech stays lean <=3, capital moderate <=2
		var ag_cap_target: int = 5 if doctrine_plan == "industrial" else (2 if doctrine_plan == "capital" else 2)
		if st.agencies.size() < ag_cap_target:
			var avail: Array = MarketSim.available_catalog(st, data)
			for p in avail:
				if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.45:
					MarketSim.sign_agency(st, data, int(p["pid"]), 20)
					break
		# Restock & fulfill orders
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
			if doctrine_plan == "tech" and not bool(op.get("packaging_upgraded", false)) and st.cash > 120000:
				OperationsSim.upgrade_product_packaging(st, int(op["id"]))
		# Develop new era products across 43 years
		var rd_interval: int = 20 if doctrine_plan == "tech" else 28
		var rd_cap: int = 16 if doctrine_plan == "tech" else 12
		if st.active_projects.is_empty() and st.own_products.size() < rd_cap and st.cash > 90000 and m % rd_interval == 2:
			var cats: Array = OperationsSim.available_categories(st, data)
			if not cats.is_empty():
				var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
				if doctrine_plan == "tech":
					# 极客线优先布局即将打响标准战的目标赛道
					var pref_cid: int = 0 if st.year < 2000 else (17 if st.year < 2008 else (18 if st.year < 2016 else 19))
					for cd_c in cats:
						if int((cd_c as Dictionary).get("id", -1)) == pref_cid:
							pick_c = cd_c as Dictionary
							break
				var next_v: int = int(st.category_max_version.get(str(int(pick_c["id"])), 0)) + 1
				var foc: Array = OperationsSim.recommended_focus_for_category(pick_c, OperationsSim.focus_budget_for_version(next_v), next_v)
				OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
		# Estate & facilities by doctrine
		if doctrine_plan == "industrial":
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
		if doctrine_plan == "tech":
			var lab_cost: int = EstateSim.facility_upgrade_cost(st, "lab")
			if lab_cost > 0 and st.cash > lab_cost * 3:
				EstateSim.upgrade_office_facility(st, "lab")
			if m % 12 == 0 and st.year >= 1995 and st.cash > 200000:
				for rv_f in RivalAiSim.active_rivals(st):
					if int((rv_f as Dictionary).get("relation", 0)) < 15:
						RivalrySim.befriend_rival(st, int((rv_f as Dictionary).get("id", -1)))
						break
		# Stock investment & IPO / M&A by doctrine
		if doctrine_plan == "capital":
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
		elif doctrine_plan == "tech":
			if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
				StockSim.execute_ipo(st, data)
		# Rivalry shield & lawsuits
		if not st.legal_shield_active and st.cash > 400000:
			RivalrySim.toggle_legal_shield(st)
		for lw in st.active_lawsuits.duplicate():
			RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
		TurnEngine.advance_month(st, data)
	return st
