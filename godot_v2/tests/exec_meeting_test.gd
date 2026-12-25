extends RefCounted


static func _team(data: DataLoader) -> GameState:
	var st := TurnEngine.create_new_game(data, "heir", "季度计划", 721)
	st.cash = 1000000
	st.staff.append({"id": 549, "name": "小林", "role": "software", "room": "lab",
		"monthly_salary": 800, "loyalty": 95, "tech_skill": 65, "biz_skill": 51})
	st.reset_month_ledger()
	return st


static func run(data: DataLoader, check: Callable) -> void:
	var st := _team(data)
	var before := st.to_dict()
	var agenda := ExecMeeting.view(st, data)
	check.call(st.to_dict() == before and agenda.options.size() in [2, 3], "Meeting previews are optional, deterministic and side-effect free")
	var option: Dictionary = agenda.options[0]
	check.call(option.id == "develop" and option.has("category"), "Small teams can start a relevant product without legendary executives")
	var cash := st.cash
	check.call(ExecMeeting.choose(st, data, agenda.id, "develop").ok and st.active_projects.size() == 1, "Meeting starts a real project")
	check.call(st.cash == cash - int(option.cost) and st.month_ledger.operating_expense == option.cost, "Meeting quotes and charges the exact development cost once")
	var proj: Dictionary = st.active_projects[0]
	var cost_after := st.cash
	check.call(not ExecMeeting.choose(st, data, agenda.id, "mentor").ok and not OperationsSim.start_project(st, data, option.category).ok and st.cash == cost_after, "Stale taps and duplicate upgrades are locked")
	var control := GameState.from_dict(st.to_dict())
	control.executive_office.clear()
	var normal := OperationsSim.estimate_project_monthly_step(control, data, control.active_projects[0])
	var fast := OperationsSim.estimate_project_monthly_step(st, data, proj)
	check.call(is_equal_approx(fast.step_pct, normal.step_pct * 1.2) and ExecMeeting.research_months(st, {"id": -1}) == 0, "Only the chosen project receives a speed bonus")
	var old_prog := float(proj.progress)
	TurnEngine.advance_month(st, data)
	check.call(is_equal_approx(float(proj.progress) - old_prog, fast.step_pct), "Research settlement matches meeting forecast")
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	check.call(ExecMeeting.research_months(st, st.active_projects[0]) == 2 and ExecMeeting.view(st, data).options.is_empty(), "Save round trip preserves remaining months and single choice")
	st.active_projects[0].progress = 99.9
	TurnEngine.advance_month(st, data)
	check.call(not st.own_products.is_empty() and st.own_products[0].source_project_id == proj.id, "Launch preserves project identity for meeting and story results")
	TurnEngine.advance_month(st, data)
	check.call(ExecMeeting.plan(st).is_empty() and ExecMeeting.view(st, data).note.contains("已上市"), "Third settlement unlocks a new agenda with the actual launch report")

	st.distributors = [{"id": "dlr", "name": "东区"}]
	st.own_products[0].stock = 800
	st.own_products[0].last_month_sold = 300
	agenda = ExecMeeting.view(st, data)
	check.call(agenda.options.size() == 3 and agenda.options[0].label == "立项 V2", "Existing bestseller can be upgraded or promoted")
	var pull := float(MarketSim.distributor_offers(st, data)[0].pull)
	var retail := float(MarketSim._market_demand_context(st, data).sales_mult)
	var branch := GameState.from_dict(st.to_dict())
	check.call(ExecMeeting.choose(branch, data, agenda.id, "retail").ok and is_equal_approx(MarketSim._market_demand_context(branch, data).sales_mult, retail * 1.15) and is_equal_approx(MarketSim.distributor_offers(branch, data)[0].pull, pull * 0.9), "Retail focus trades distributor pull for local demand")
	check.call(ExecMeeting.choose(st, data, agenda.id, "dealers").ok and is_equal_approx(MarketSim._market_demand_context(st, data).sales_mult, retail * 0.92) and is_equal_approx(MarketSim.distributor_offers(st, data)[0].pull, pull * 1.18), "Dealer focus trades local demand for distributor pull")
	var market := {"retail": {"volume": 6}, "dist_units": 15}
	for i in 3:
		ExecMeeting.settle(st, market)
		ExecMeeting.settle(st, market)
		st.turn_index += 1
	check.call(ExecMeeting.demand_factor(st, true) == 1.0 and ExecMeeting.demand_factor(st, false) == 1.0 and st.executive_office.recap.contains("18 件") and st.executive_office.recap.contains("45 件"), "Temporary effects expire and count each sale only once")

	st = _team(data)
	agenda = ExecMeeting.view(st, data)
	st.staff[0].room = "sales"
	check.call(not ExecMeeting.choose(st, data, agenda.id, "mentor").ok and st.cash == 1000000, "A changed employee assignment invalidates an old meeting quote")
	agenda = ExecMeeting.view(st, data)
	st.cash = 0
	check.call(not ExecMeeting.choose(st, data, agenda.id, "mentor").ok and st.cash == 0, "Insufficient funds cannot start training")
	st.cash = 1000000
	check.call(ExecMeeting.choose(st, data, agenda.id, "mentor").ok, "Sales-only teams may opt into training")
	ExecMeeting.settle(st, market)
	ExecMeeting.settle(st, market)
	check.call(st.staff[0].biz_skill == 52, "Training does not double count")
	st.staff.clear()
	st.turn_index += 1
	ExecMeeting.settle(st, market)
	check.call(ExecMeeting.view(st, data).note.contains("已离开"), "Departures end training without transferring it")
	st = _team(data)
	st.year = TurnEngine.scenario_end_year(st)
	st.month = 11
	check.call(ExecMeeting.view(st, data).is_empty(), "No new spending on three-month plans in the last two months")
	st.endless_mode = true
	check.call(not ExecMeeting.view(st, data).is_empty(), "Endless games retain meeting access")
