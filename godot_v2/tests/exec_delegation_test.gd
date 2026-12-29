extends RefCounted


static func _office(data: DataLoader, role: String) -> GameState:
	var st := TurnEngine.create_new_game(data, "heir", "授权测试", 1251)
	st.cash = 1000000
	st.debt = 0
	st.staff.append({"id": 7811, "name": "林总", "legendary": true, "role": "software",
		"room": "lab", "loyalty": 90, "monthly_salary": 800, "tech_skill": 85, "biz_skill": 90})
	st.executives[role] = 7811
	st.reset_month_ledger()
	return st


static func _test_restock_tax_reserve(data: DataLoader, check: Callable) -> void:
	var st := _office(data, "coo")
	st.tax_year_profit = 100000
	st.month = 10
	st.turn_index = 9
	check.call(TurnEngine.expansion_tax_reserve(st) == 0, "Tax-exempt firms keep the full restock budget")
	st.year = 1987
	st.turn_index = 45
	check.call(TurnEngine.expansion_tax_reserve(st) == 16500, "The reduced tax period halves the restock reserve")
	st.year = 1990
	st.month = 9
	st.turn_index = 80
	check.call(TurnEngine.expansion_tax_reserve(st) == 0, "No early withholding before Q4")
	st.month = 10
	st.turn_index += 1
	st.tax_year_profit = 110000
	st.tax_loss_buckets = [{"year": 1989, "loss": 10000}]
	st.own_products = [{"id": 1, "name": "星火", "kind": "software", "stock": 0, "unit_cost": 100, "last_month_sold": 100}]
	var reserve := MarketSim._auto_ops_safe_reserve(st, data)
	st.cash = reserve + 40000
	var before := st.to_dict().duplicate(true)
	check.call(TurnEngine.expansion_tax_reserve(st) == 33000, "Q4 forecast offsets prior losses")
	check.call(MarketSim.bulk_restock_plan(st, true, data).total_cost == 10000, "Tax reserve defers extra stock but protects this month's demand")
	check.call(MarketSim.bulk_restock_plan(st, false, data).total_cost == 30000, "Manual restocks retain their three-month target")
	check.call(st.to_dict() == before, "Forecasts and restock previews leave cash, losses and the ledger untouched")
	st.cash = reserve + 50000
	check.call(MarketSim.bulk_restock_plan(st, true, data, 25000).total_cost == 17000, "A large COO budget still protects tax while filling affordable extra stock")
	check.call(MarketSim.bulk_restock_plan(st, true, data, 15000).total_cost == 15000, "A smaller COO budget is not charged the tax reserve twice")


static func run(data: DataLoader, check: Callable) -> void:
	_test_restock_tax_reserve(data, check)
	var st := _office(data, "cto")
	st.active_projects.append({"id": 1, "category_id": 0, "name": "星火", "progress": 12.0, "total_months": 15})
	var old := st.to_dict()
	old.erase("executive_office")
	st = GameState.from_dict(old)
	var events := []
	ExecBriefSim.run_delegated(st, data, events)
	check.call(st.cash == 1000000 and events.is_empty() and ExecBriefSim.has_pending_brief(st, data), "Delegation remains opt-in for old saves")
	check.call(not ExecBriefSim.set_delegated(st, "cfo", true).ok, "Vacant executive seats cannot be delegated")
	check.call(ExecBriefSim.set_delegated(st, "cto", true).ok and not ExecBriefSim.has_pending_brief(st, data), "Delegated seats leave the pending count")
	check.call(not ExecBriefSim.execute_all(st, data).ok and not ExecBriefSim.execute_brief(st, data, "cto").ok, "Bulk and stale approvals cannot bypass delegation")
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	check.call(ExecBriefSim.is_delegated(st, "cto"), "The appointed holder retains delegation after a save round trip")
	ExecBriefSim.run_delegated(st, data, events)
	var cost := 1000000 - st.cash
	check.call(st.active_projects[0].progress == 24.0 and cost > 0 and st.month_ledger.operating_expense == cost, "Delegated CTO accelerates a project and books its actual cost")
	check.call(ExecBriefSim.delegation_info(st, "cto").last.contains(ThemeFactory.fmt_money(cost)), "Executive report discloses amount spent")
	ExecBriefSim.run_delegated(st, data, events)
	ExecBriefSim.set_delegated(st, "cto", false)
	check.call(not ExecBriefSim.execute_brief(st, data, "cto").ok and events.size() == 1 and st.cash == 1000000 - cost, "Revoking authority cannot spend twice this month")
	st.turn_index += 1
	ExecBriefSim.execute_brief(st, data, "cto")
	ExecBriefSim.set_delegated(st, "cto", true)
	ExecBriefSim.run_delegated(st, data, events)
	check.call(st.active_projects[0].progress == 36.0, "Manual approval also blocks delegation in the same month")
	st.turn_index += 1
	st.active_projects[0].bug_risk = 25
	ExecBriefSim.run_delegated(st, data, events)
	check.call(st.active_projects[0].qa_passes == 1 and st.active_projects[0].bug_risk < 10, "CTO prioritizes QA for a risky project")
	st.turn_index += 1
	st.active_projects[0].progress = 99.0
	var cash := st.cash
	ExecBriefSim.run_delegated(st, data, events)
	check.call(st.cash == cash and st.active_projects[0].progress == 99.0, "No payment or regression for an almost finished project")
	TalentSim.dismiss_executive(st, "cto")
	TalentSim.appoint_executive(st, 7811, "cto")
	check.call(not ExecBriefSim.is_delegated(st, "cto"), "Rehiring the same person does not restore a revoked authority")

	st = _office(data, "coo")
	check.call(not ExecBriefSim.has_pending_brief(st, data), "An empty shop needs no price approval")
	ExecBriefSim.set_delegated(st, "coo", true)
	st.agencies = [{"pid": 1, "name": "热销品", "stock": 0, "cost_price": 500, "sell_price": 750, "months_left": 1, "last_month_sold": 200, "sign_fee": 4000},
		{"pid": 2, "name": "清仓品", "stock": 0, "cost_price": 500, "sell_price": 700, "months_left": 1, "last_month_sold": 200, "flash_sale_months": 1}]
	var reserve := maxi(3 * TurnEngine.estimate_monthly_fixed_cost(st, data), MarketSim._auto_ops_safe_reserve(st, data))
	st.cash = reserve
	ExecBriefSim.run_delegated(st, data, [])
	check.call(st.cash == reserve and st.agencies[0].months_left == 1, "COO preserves the reserve, even on an expiring agency")
	st.turn_index += 1
	st.cash += 60000
	ExecBriefSim.run_delegated(st, data, [])
	var spent := reserve + 60000 - st.cash
	check.call(st.agencies[0].months_left == 13 and st.agencies[0].stock > 0 and spent <= 12000, "Renewals and partial purchases share a single 20% seat budget")
	check.call(st.month_ledger.inventory_purchase + st.month_ledger.operating_expense == spent, "COO ledgers reconcile with cash")
	check.call(st.agencies[1].months_left == 1 and st.agencies[1].stock == 0 and st.agencies[0].sell_price == 750, "Delegation respects liquidation and manual prices")
	st.turn_index += 1
	st.set_auto_ops_mode(3)
	cash = st.cash
	ExecBriefSim.run_delegated(st, data, [])
	check.call(st.cash == cash and st.auto_ops_mode == 3, "Full autopilot retains control without duplicate purchases")

	st = _office(data, "cfo")
	check.call(not ExecBriefSim.has_pending_brief(st, data) and not ExecBriefSim.execute_all(st, data).ok, "Finance summaries require no acknowledgement")
	ExecBriefSim.set_delegated(st, "cfo", true)
	st.debt = 100000
	st.debt_monthly_rate = 0.02
	ExecBriefSim.run_delegated(st, data, [])
	check.call(st.cash == 980000 and st.debt == 80000 and st.month_ledger.financing_out == 20000, "CFO pays down interest-bearing debt through the financing ledger")
	st.turn_index += 1
	st.debt = 0
	st.staff[0].loyalty = 50
	st.set_auto_ops_mode(3)
	ExecBriefSim.run_delegated(st, data, [])
	check.call(st.cash == 980000 and st.staff[0].loyalty == 50, "CFO cannot double-pay a retention bonus alongside automatic raises")
	st.turn_index += 1
	st.set_auto_ops_mode(0)
	ExecBriefSim.run_delegated(st, data, [])
	check.call(st.staff[0].loyalty == 62 and st.month_ledger.operating_expense == 2000, "CFO can make a one-time retention payment in manual HR mode")
