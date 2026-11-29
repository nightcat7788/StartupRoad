extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 5.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Department test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var sim = Sim.new()
	sim.new_game()
	assert(sim.state.departments.engineering == 2)
	assert(sim.state.departments.production == 0)
	assert(sim.state.departments.sales == 0)
	assert(sim.department_effects().research_bonus == 0)
	assert(sim.department_effects().production_cost_factor == 1.0)
	assert(sim.department_effects().sales_factor == 1.0)
	var payroll_before: int = sim.payroll()
	assert(not sim.change_department("sales", 1).ok)
	assert(sim.change_department("engineering", -1).ok)
	assert(sim.state.departments.engineering == 1)
	assert(sim.state.departments.unassigned == 1)
	assert(sim.change_department("sales", 1).ok)
	assert(sim.state.departments.sales == 1)
	assert(sim.state.departments.unassigned == 0)
	assert(is_equal_approx(sim.department_effects().sales_factor, 1.03))
	assert(is_equal_approx(sim.department_effects().negotiation_bonus, 0.01))
	assert(sim.payroll() == payroll_before)
	assert(not sim.change_department("production", -1).ok)
	assert(not sim.change_department("invalid", 1).ok)
	assert(sim.hire_role("production").ok)
	assert(sim.state.staff == 3)
	assert(sim.state.departments.production == 1)
	assert(sim.hire_role("sales").ok)
	assert(sim.state.staff == 4)
	assert(sim.state.departments.sales == 2)
	assert(not sim.hire_role("engineering").ok)
	assert(sim.state.staff == 4)
	var staff_before: int = sim.state.staff
	var cash_before: int = sim.state.cash
	assert(not sim.hire_role("invalid").ok)
	assert(sim.state.staff == staff_before and sim.state.cash == cash_before)

	var generic_hire = Sim.new()
	generic_hire.new_game()
	assert(generic_hire.hire().ok)
	assert(generic_hire.state.staff == 3)
	assert(generic_hire.state.departments.engineering == 3)
	assert(generic_hire.state.ability == 63)
	var sales_hire = Sim.new()
	sales_hire.new_game()
	assert(sales_hire.hire_role("sales").ok)
	assert(sales_hire.state.awareness == 13)
	assert(sales_hire.state.ability == 62)

	var research = Sim.new()
	var boosted_research = Sim.new()
	for research_sim in [research, boosted_research]:
		research_sim.new_game()
		assert(research_sim.start_research("software").ok)
	boosted_research.state.staff = 4
	boosted_research.state.departments = {"engineering": 4, "production": 0, "sales": 0, "unassigned": 0}
	assert(boosted_research.department_effects().research_bonus == 4)
	assert(research.advance_month().ok)
	assert(boosted_research.advance_month().ok)
	assert(research.state.research.progress == 19)
	assert(boosted_research.state.research.progress == 23)

	var production = Sim.new()
	var efficient = Sim.new()
	for production_sim in [production, efficient]:
		production_sim.new_game()
		assert(production_sim.start_research("software").ok)
		production_sim.state.research.progress = 100
		assert(production_sim.release_product("部门生产系统").ok)
		production_sim.state.supply_contract = {"type": "software", "months": 6, "factor": 1.0, "cooldown": 10}
	efficient.state.staff = 5
	efficient.state.departments = {"engineering": 0, "production": 5, "sales": 0, "unassigned": 0}
	assert(efficient.department_effects().production_cost_factor == 0.8)
	cash_before = production.state.cash
	assert(production.produce_product("P1").ok)
	assert(cash_before - production.state.cash == 9000)
	cash_before = efficient.state.cash
	assert(efficient.produce_product("P1").ok)
	assert(cash_before - efficient.state.cash == 7200)
	assert(production.state.products[0].inventory == 100)
	assert(efficient.state.products[0].inventory == 100)

	var sales = Sim.new()
	var strong_sales = Sim.new()
	for sales_sim in [sales, strong_sales]:
		sales_sim.new_game()
		assert(sales_sim.start_research("software").ok)
		sales_sim.state.research.progress = 100
		assert(sales_sim.release_product("部门销售系统").ok)
		sales_sim.rng.seed = 42
	strong_sales.state.staff = 10
	strong_sales.state.departments = {"engineering": 0, "production": 0, "sales": 10, "unassigned": 0}
	assert(strong_sales.department_effects().sales_factor == 1.3)
	var summaries: Array[String] = []
	sales.generate_orders(summaries)
	strong_sales.generate_orders(summaries)
	assert(strong_sales.state.orders[0].qty > sales.state.orders[0].qty)
	var base_chance: float = sales.negotiation_info(sales.state.orders[0]).chance
	var sales_chance: float = strong_sales.negotiation_info(strong_sales.state.orders[0]).chance
	assert(is_equal_approx(sales_chance - base_chance, 0.1))

	var budgets = Sim.new()
	budgets.new_game()
	assert(budgets.department_budget_total() == 0)
	assert(budgets.next_department_budget("engineering") == 3000)
	for role in ["engineering", "production", "sales", "maintenance"]:
		assert(budgets.set_department_budget(role, 3000).ok)
	assert(budgets.department_budget_total() == 12000)
	assert(budgets.monthly_cost() == 15640)
	assert(budgets.department_budget_level("engineering") == 1)
	assert(budgets.department_effects().research_bonus == 2)
	assert(is_equal_approx(budgets.department_effects().production_cost_factor, 0.98))
	assert(is_equal_approx(budgets.department_effects().sales_factor, 1.03))
	assert(is_equal_approx(budgets.department_effects().maintenance_risk_factor, 0.95))
	assert(budgets.next_department_budget("engineering") == 6000)
	assert(budgets.start_research("software").ok)
	cash_before = budgets.state.cash
	assert(budgets.advance_month().ok)
	assert(budgets.state.research.progress == 21)
	assert(budgets.state.cash == cash_before - 15640)
	assert(budgets.state.budget_performance_history.size() == 1)
	assert(not budgets.budget_performance_comparison().available)
	var research_performance: Dictionary = budgets.latest_budget_performance()
	assert(research_performance.spend == 12000)
	assert(research_performance.researchGain == 21)
	assert(research_performance.budgetResearchGain == 2)
	assert(research_performance.productionUnits == 0)
	assert(research_performance.orderRevenue == 0)
	assert(budgets.state.current_budget_stats.researchGain == 0)
	assert(budgets.state.current_budget_stats.budgetResearchGain == 0)
	var budget_entry_found := false
	for entry in budgets.state.ledger:
		if String(entry.category) == "部门月度预算":
			assert(entry.amount == -12000)
			budget_entry_found = true
			break
	assert(budget_entry_found)
	var budget_snapshot := JSON.stringify(budgets.state)
	assert(not budgets.set_department_budget("invalid", 3000).ok)
	assert(not budgets.set_department_budget("engineering", 5000).ok)
	assert(JSON.stringify(budgets.state) == budget_snapshot)
	budgets.state.cash = budgets.monthly_cost() + 2999
	assert(not budgets.set_department_budget("engineering", 6000).ok)
	assert(budgets.state.department_budgets.engineering == 3000)
	budgets.state.cash = 1000000
	assert(budgets.set_department_budget("engineering", 12000).ok)
	assert(budgets.next_department_budget("engineering") == 0)
	assert(budgets.state.department_budget_preset == "custom")

	var presets = Sim.new()
	presets.new_game()
	assert(presets.department_budget_presets().size() == 4)
	var preset_before := JSON.stringify(presets.state)
	assert(not presets.apply_department_budget_preset("missing").ok)
	assert(JSON.stringify(presets.state) == preset_before)
	presets.state.cash = presets.monthly_cost() + 17999
	preset_before = JSON.stringify(presets.state)
	assert(not presets.apply_department_budget_preset("research").ok)
	assert(JSON.stringify(presets.state) == preset_before)
	presets.state.cash = 1000000
	assert(presets.apply_department_budget_preset("research").ok)
	assert(presets.state.department_budgets == {"engineering": 12000, "production": 3000, "sales": 0, "maintenance": 3000})
	assert(presets.department_budget_total() == 18000)
	assert(presets.state.department_budget_preset == "research")
	assert(presets.apply_department_budget_preset("production").ok)
	assert(presets.state.department_budgets == {"engineering": 0, "production": 12000, "sales": 3000, "maintenance": 3000})
	assert(presets.apply_department_budget_preset("market").ok)
	assert(presets.state.department_budgets == {"engineering": 0, "production": 3000, "sales": 12000, "maintenance": 3000})
	assert(presets.apply_department_budget_preset("steady").ok)
	assert(presets.state.department_budgets == {"engineering": 3000, "production": 3000, "sales": 3000, "maintenance": 3000})
	assert(presets.department_budget_total() == 12000)
	assert(presets.set_department_budget("engineering", 0).ok)
	assert(presets.state.department_budget_preset == "custom")
	assert(presets.state.department_budgets.production == 3000)

	var budget_quality = Sim.new()
	budget_quality.new_game()
	assert(budget_quality.start_research("software").ok)
	budget_quality.state.research.progress = 100
	assert(budget_quality.release_product("预算维护系统").ok)
	budget_quality.state.products[0].quality = 60
	var base_risk: float = budget_quality.quality_control_info(budget_quality.state.products[0]).risk
	assert(budget_quality.set_department_budget("maintenance", 12000).ok)
	var maintained_risk: float = budget_quality.quality_control_info(budget_quality.state.products[0]).risk
	assert(is_equal_approx(base_risk, 0.045))
	assert(is_equal_approx(maintained_risk, 0.036))

	var performance = Sim.new()
	performance.new_game()
	assert(performance.apply_department_budget_preset("research").ok)
	assert(performance.start_research("software").ok)
	performance.state.research.progress = 100
	assert(performance.release_product("预算绩效系统").ok)
	performance.state.supply_contract = {"type": "software", "months": 6, "factor": 1.0, "cooldown": 10}
	performance.state.products[0].quality = 60
	assert(performance.audit_product("P1").ok)
	assert(performance.produce_product("P1").ok)
	performance.create_order("预算绩效系统", "P1", "own", 10, 1200, "绩效客户")
	assert(performance.deliver_order("SO1").ok)
	assert(performance.state.current_budget_stats.audits == 1)
	assert(performance.state.current_budget_stats.productionUnits == 100)
	assert(performance.state.current_budget_stats.productionSavings == 180)
	assert(performance.state.current_budget_stats.orderRevenue == 12000)
	assert(performance.advance_month().ok)
	var output_performance: Dictionary = performance.latest_budget_performance()
	assert(output_performance.spend == 18000)
	assert(output_performance.audits == 1)
	assert(output_performance.productionUnits == 100)
	assert(output_performance.productionSavings == 180)
	assert(output_performance.orderRevenue == 12000)
	assert(is_equal_approx(output_performance.maintenanceRiskFactor, 0.95))
	assert(performance.state.current_budget_stats.productionUnits == 0)
	assert(performance.state.current_budget_stats.orderRevenue == 0)
	for stat in {"researchGain": 5, "budgetResearchGain": 2, "productionUnits": 20, "productionSavings": 50, "orderRevenue": 3000, "audits": 2}:
		performance.change_budget_stat(stat, int({"researchGain": 5, "budgetResearchGain": 2, "productionUnits": 20, "productionSavings": 50, "orderRevenue": 3000, "audits": 2}[stat]))
	performance.record_budget_performance()
	var comparison: Dictionary = performance.budget_performance_comparison()
	assert(comparison.available)
	assert(comparison.deltas.spend == 0)
	assert(comparison.deltas.researchGain == 5)
	assert(comparison.deltas.budgetResearchGain == 2)
	assert(comparison.deltas.productionUnits == -80)
	assert(comparison.deltas.productionSavings == -130)
	assert(comparison.deltas.orderRevenue == -9000)
	assert(comparison.deltas.audits == 1)
	assert(comparison.deltas.has("qualityIncidents"))
	var preset_summaries: Array[Dictionary] = performance.budget_preset_performance()
	assert(preset_summaries.size() == 4)
	assert(preset_summaries[0].months == 0)
	assert(preset_summaries[1].id == "research")
	assert(preset_summaries[1].months == 2)
	assert(preset_summaries[1].spend == 36000)
	assert(preset_summaries[1].researchGain == 5)
	assert(preset_summaries[1].budgetResearchGain == 2)
	assert(preset_summaries[1].productionUnits == 120)
	assert(preset_summaries[1].productionSavings == 230)
	assert(preset_summaries[1].orderRevenue == 15000)
	assert(preset_summaries[1].audits == 3)
	assert(preset_summaries[1].averageSpend == 18000)
	assert(preset_summaries[1].averageResearch == 3)
	assert(preset_summaries[1].averageSavings == 115)
	assert(preset_summaries[1].averageRevenue == 7500)
	assert(preset_summaries[2].months == 0 and preset_summaries[3].months == 0)
	var performance_export := "res://artifacts/test_budget_performance_export.json"
	assert(not performance.export_budget_performance("res://artifacts/test_budget_performance_export.txt").ok)
	assert(performance.export_budget_performance(performance_export).ok)
	var parser := JSON.new()
	assert(parser.parse(FileAccess.get_file_as_string(performance_export)) == OK)
	var exported: Dictionary = parser.data
	assert(exported.company == performance.state.company)
	assert(exported.currentPreset == "research")
	assert(exported.currentBudgets.engineering == 12000)
	assert(exported.latest.orderRevenue == 3000)
	assert(exported.comparison.available)
	assert(exported.presetSummary.size() == 4)
	assert(exported.presetSummary[1].months == 2)
	assert(exported.history.size() == 2)
	DirAccess.remove_absolute(performance_export)
	for index in range(15):
		performance.record_budget_performance()
	assert(performance.state.budget_performance_history.size() == 12)

	var legacy = Sim.new()
	legacy.new_game()
	legacy.state.staff = 3
	legacy.state.erase("departments")
	legacy.migrate_state()
	assert(legacy.state.departments.engineering == 3)
	assert(legacy.state.departments.production == 0)
	legacy.state.departments = {"engineering": 1, "production": 0, "sales": 0, "unassigned": 0}
	legacy.migrate_state()
	assert(legacy.state.departments.engineering == 3)
	legacy.state.erase("department_budgets")
	legacy.migrate_state()
	assert(legacy.department_budget_total() == 0)
	legacy.state.department_budgets = {"engineering": 5000, "sales": 6000}
	legacy.migrate_state()
	assert(legacy.state.department_budgets.engineering == 0)
	assert(legacy.state.department_budgets.production == 0)
	assert(legacy.state.department_budgets.sales == 6000)
	assert(legacy.state.department_budgets.maintenance == 0)
	legacy.state.erase("department_budget_preset")
	legacy.migrate_state()
	assert(legacy.state.department_budget_preset == "custom")
	legacy.state.erase("budget_performance_history")
	legacy.state.current_budget_stats = {"audits": 2}
	legacy.migrate_state()
	assert(legacy.state.budget_performance_history.is_empty())
	assert(legacy.state.current_budget_stats.audits == 2)
	assert(legacy.state.current_budget_stats.researchGain == 0)
	assert(legacy.state.current_budget_stats.productionSavings == 0)

	print("DEPARTMENT PASS · transfers / payroll invariant / role hiring / capacity / research / production / sales / negotiation / monthly budgets and atomic presets / performance history / migration")
	quit(0)
