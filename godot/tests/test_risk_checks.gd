extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func has_risk(risks: Array[Dictionary], fragment: String) -> bool:
	return risks.any(func(risk): return String(risk.text).contains(fragment))

func _init() -> void:
	var sim = Sim.new()
	sim.new_game()
	assert(sim.monthly_risk_checks().is_empty())
	assert(sim.monthly_critical_risks().is_empty())

	sim.state.cash = sim.monthly_cost() - 1
	var cash_risks := sim.monthly_risk_checks()
	assert(cash_risks.size() == 1)
	assert(cash_risks[0].severity == "critical")
	assert(cash_risks[0].target == "finance")
	assert(has_risk(cash_risks, "现金危机"))
	assert(sim.monthly_critical_risks().size() == 1)
	assert(sim.set_setting("cash_warnings", false).ok)
	assert(sim.monthly_risk_checks().is_empty())
	assert(sim.set_setting("cash_warnings", true).ok)
	assert(sim.monthly_risk_checks().size() == 1)

	sim.state.cash = 1000000
	sim.create_order("临期风险订单", "agency", "agency", 5, 680, "风险客户")
	sim.state.orders[0].months_left = 1
	var order_risks := sim.monthly_risk_checks()
	assert(has_risk(order_risks, "仍缺 5 件库存"))
	assert(sim.monthly_critical_risks().size() == 1)
	assert(sim.monthly_critical_risks()[0].target == "market")
	assert(sim.set_setting("order_warnings", false).ok)
	assert(sim.monthly_risk_checks().is_empty())
	assert(sim.set_setting("order_warnings", true).ok)
	assert(sim.monthly_risk_checks().size() == 1)
	sim.state.agency.inventory = 5
	assert(sim.monthly_risk_checks().is_empty())

	assert(sim.start_research("software").ok)
	sim.state.research.progress = 100
	assert(sim.release_product("风险检查系统").ok)
	sim.state.products[0].recall_required = true
	var recall_risks := sim.monthly_risk_checks()
	assert(has_risk(recall_risks, "1 款产品仍待召回"))
	assert(sim.monthly_critical_risks().is_empty())
	assert(recall_risks[0].target == "research")

	assert(sim.start_research("hardware").ok)
	sim.state.research.progress = 100
	var release_risks := sim.monthly_risk_checks()
	assert(has_risk(release_risks, "已具备发布条件"))
	assert(release_risks.size() == 2)

	sim.state.total_projects = 5
	sim.state.orders_completed = 10
	sim.update_achievements()
	var reward_risks := sim.monthly_risk_checks()
	assert(has_risk(reward_risks, "路线奖励 ¥8,000 尚未领取"))
	assert(sim.monthly_critical_risks().is_empty())
	assert(sim.claim_achievement("balanced_diversified").ok)
	assert(not has_risk(sim.monthly_risk_checks(), "路线奖励"))
	for key in ["cash_warnings", "order_warnings", "auto_advance", "auto_interval"]:
		sim.state.settings.erase(key)
	sim.state.erase("auto_run_stats")
	sim.migrate_state()
	assert(sim.state.settings.cash_warnings)
	assert(sim.state.settings.order_warnings)
	assert(not sim.state.settings.auto_advance)
	assert(sim.state.settings.auto_interval == 3.0)
	assert(sim.auto_run_summary().months == 0)
	assert(sim.set_setting("auto_advance", true).ok)
	assert(sim.state.settings.auto_advance)
	assert(sim.set_auto_interval(1.0).ok)
	assert(sim.state.settings.auto_interval == 1.0)
	assert(sim.set_auto_interval(5.0).ok)
	assert(not sim.set_auto_interval(2.0).ok)
	assert(sim.state.settings.auto_interval == 5.0)
	sim.state.months = 10
	sim.state.cash = 1000
	sim.state.total_revenue = 500
	sim.state.orders_completed = 2
	var before := {"months": 10, "cash": 1000, "revenue": 500, "orders": 2}
	sim.state.months = 11
	sim.state.cash = 900
	sim.state.total_revenue = 700
	sim.state.orders_completed = 3
	sim.record_auto_run(before)
	var summary: Dictionary = sim.auto_run_summary()
	assert(summary.months == 1)
	assert(summary.cashDelta == -100)
	assert(summary.revenue == 200)
	assert(summary.orders == 1)
	assert(summary.averageCash == -100)
	sim.reset_auto_run_stats()
	assert(sim.auto_run_summary().months == 0)

	print("RISK CHECK PASS · warning preferences / auto interval validation / continuous run statistics / recall and release reminders / route reward / critical filtering / settings migration")
	quit(0)
