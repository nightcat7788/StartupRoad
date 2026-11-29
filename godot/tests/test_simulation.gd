extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	var sim = Sim.new()
	sim.new_game()
	assert(sim.state.cash == 1000000)
	assert(sim.start_project("repair").ok)
	assert(not sim.start_project("assembly").ok)
	sim.advance_month()
	sim.advance_month()
	assert(sim.state.project.is_empty())
	assert(sim.state.total_projects == 1)
	assert(sim.start_research("software").ok)
	sim.state.research.progress = 100
	assert(sim.release_product().ok)
	var product_id: String = sim.state.products[0].id
	assert(sim.produce_product(product_id).ok)
	sim.advance_month()
	assert(not sim.state.orders.is_empty())
	var order_id: String = sim.state.orders[0].id
	sim.state.orders[0].due_months = 0
	var cash_before: int = sim.state.cash
	assert(sim.deliver_order(order_id).ok)
	assert(sim.state.cash > cash_before)
	assert(sim.sign_agency().ok)
	assert(sim.restock_agency().ok)
	assert(sim.hire().ok)
	assert(sim.train().ok)

	var yearly = Sim.new()
	yearly.new_game()
	assert(yearly.choose_annual_goal("revenue").ok)
	assert(not yearly.choose_annual_goal("orders").ok)
	for project_round in range(3):
		assert(yearly.start_project("assembly").ok)
		for month_index in range(3):
			if not yearly.state.pending_event.is_empty():
				assert(yearly.resolve_event(yearly.state.pending_event.choices[1].id).ok)
			assert(yearly.advance_month().ok)
	assert(yearly.state.total_revenue == 138000)
	assert(yearly.state.annual_goal.completed)
	while yearly.state.year == 1984:
		if not yearly.state.pending_event.is_empty():
			assert(yearly.resolve_event(yearly.state.pending_event.choices[1].id).ok)
		assert(yearly.advance_month().ok)
	assert(yearly.state.annual_reports.size() == 1)
	assert(yearly.state.annual_reports[0].completed)
	assert(yearly.state.annual_goal.is_empty())
	while yearly.state.year < 1985 or yearly.state.month < 3:
		yearly.advance_month()
	assert(yearly.state.pending_event.id == "street_1985")
	var months_before: int = yearly.state.months
	assert(not yearly.advance_month().ok)
	assert(yearly.state.months == months_before)
	var event_cash: int = yearly.state.cash
	assert(yearly.resolve_event("expand").ok)
	assert(yearly.state.cash == event_cash - 8000)
	assert(yearly.state.market_modifier.factor == 1.2)
	assert(yearly.state.market_modifier.months == 6)
	assert(yearly.advance_month().ok)
	assert(yearly.state.market_modifier.months == 5)
	assert(yearly.state.seen_events.has("street_1985"))
	yearly.state.year = 1998
	assert(yearly.era_info().name == "互联网浪潮")

	var product_goal = Sim.new()
	product_goal.new_game()
	assert(product_goal.choose_annual_goal("products").ok)
	assert(product_goal.start_research("software").ok)
	product_goal.state.research.progress = 100
	assert(product_goal.release_product().ok)
	assert(product_goal.state.annual_goal.completed)

	var order_goal = Sim.new()
	order_goal.new_game()
	assert(order_goal.choose_annual_goal("orders").ok)
	order_goal.state.agency = {"signed": true, "inventory": 1000, "sold": 0, "revenue": 0}
	for order_index in range(8):
		order_goal.create_order("学习微机", "agency", "agency", 1, 680)
		assert(order_goal.deliver_order("SO%d" % (order_index + 1)).ok)
	assert(order_goal.state.orders_completed == 8)
	assert(order_goal.state.annual_goal.completed)

	var legacy = Sim.new()
	legacy.new_game()
	for key in ["orders_completed", "annual_goal", "annual_reports", "year_start_revenue", "year_start_projects", "pending_event", "seen_events", "market_modifier"]:
		legacy.state.erase(key)
	legacy.migrate_state()
	assert(legacy.state.orders_completed == 0)
	assert(legacy.state.annual_goal.is_empty())
	assert(legacy.state.market_modifier.factor == 1.0)

	var lifecycle = Sim.new()
	lifecycle.new_game()
	assert(lifecycle.start_research("hardware").ok)
	lifecycle.state.research.progress = 100
	assert(lifecycle.release_product().ok)
	var lifecycle_id: String = lifecycle.state.products[0].id
	assert(lifecycle.lifecycle_info(lifecycle.state.products[0]).phase == "首发增长")
	assert(lifecycle.lifecycle_info(lifecycle.state.products[0]).factor == 1.25)
	for month_index in range(4):
		lifecycle.advance_month()
	assert(lifecycle.state.products[0].age_months == 4)
	assert(lifecycle.lifecycle_info(lifecycle.state.products[0]).phase == "成长销售")
	lifecycle.state.products[0].age_months = 40
	assert(lifecycle.lifecycle_info(lifecycle.state.products[0]).factor < 0.9)
	var update_cash: int = lifecycle.state.cash
	assert(lifecycle.update_product(lifecycle_id).ok)
	assert(lifecycle.state.cash == update_cash - 18000)
	assert(lifecycle.state.products[0].age_months == 22)
	assert(lifecycle.state.products[0].generation == 2)
	assert(lifecycle.state.products[0].update_cooldown == 12)
	assert(not lifecycle.update_product(lifecycle_id).ok)
	lifecycle.create_order("兼容个人电脑", lifecycle_id, "own", 1, 6800)
	assert(not lifecycle.retire_product(lifecycle_id).ok)
	for order in lifecycle.state.orders:
		order.status = "delivered"
	assert(lifecycle.retire_product(lifecycle_id).ok)
	assert(lifecycle.state.products.is_empty())
	assert(lifecycle.state.retired_products.size() == 1)
	assert(lifecycle.find_product(lifecycle_id).status == "retired")

	var competition = Sim.new()
	competition.new_game()
	assert(competition.state.rivals.size() == 3)
	for month_index in range(6):
		competition.advance_month()
	assert(competition.state.npc_pressure.factor == 0.88)
	assert(competition.state.npc_pressure.months == 2)
	assert(competition.state.npc_pressure.source == "星河电子新品")
	var counter_cash: int = competition.state.cash
	assert(competition.counter_rival("xinghe").ok)
	assert(competition.state.cash == counter_cash - 8000)
	assert(competition.state.npc_pressure.months == 0)
	assert(competition.rival_by_id("xinghe").cooldown == 3)
	assert(not competition.counter_rival("xinghe").ok)

	legacy.state.products.append({"id": "OLD", "name": "旧产品"})
	for key in ["retired_products", "rivals", "npc_pressure"]:
		legacy.state.erase(key)
	legacy.migrate_state()
	assert(legacy.state.products[0].age_months == 0)
	assert(legacy.state.products[0].generation == 1)
	assert(legacy.state.products[0].status == "active")
	assert(legacy.state.rivals.size() == 3)
	assert(legacy.state.npc_pressure.factor == 1.0)

	var estate = Sim.new()
	estate.new_game()
	assert(estate.office_capacity() == 4)
	assert(estate.office_rent() == 3000)
	assert(estate.hire().ok)
	assert(estate.hire().ok)
	assert(estate.state.staff == 4)
	assert(not estate.hire().ok)
	var office_cash: int = estate.state.cash
	assert(estate.upgrade_office().ok)
	assert(estate.state.cash == office_cash - 60000)
	assert(estate.office_capacity() == 8)
	assert(estate.office_rent() == 6500)
	assert(estate.state.office == "成长办公室")
	var estate_cash: int = estate.state.cash
	assert(estate.buy_property("shop").ok)
	assert(estate.state.cash == estate_cash - 180000)
	assert(estate.state.properties.size() == 1)
	var property_id: String = estate.state.properties[0].id
	assert(estate.advance_month().ok)
	assert(estate.state.properties[0].months == 1)
	assert(estate.state.properties[0].condition == 99)
	assert(estate.state.ledger.any(func(row): return row.category == "地产租金" and row.amount == 6500))
	estate.state.properties[0].condition = 40
	var maintenance_cash: int = estate.state.cash
	assert(estate.maintain_property(property_id).ok)
	assert(estate.state.cash == maintenance_cash - 6600)
	assert(estate.state.properties[0].condition == 65)
	var sale_cash: int = estate.state.cash
	var expected_payout: int = int(round(estate.state.properties[0].value * 0.95))
	assert(estate.sell_property(property_id).ok)
	assert(estate.state.cash == sale_cash + expected_payout)
	assert(estate.state.properties.is_empty())

	for key in ["office_id", "properties", "property_seq"]:
		legacy.state.erase(key)
	legacy.migrate_state()
	assert(legacy.state.office_id == "startup")
	assert(legacy.state.office == "初创办公室")
	assert(legacy.state.properties.is_empty())
	assert(legacy.state.property_seq == 1)

	var manager = Sim.new()
	assert(manager.start_company("星河测试科技", "YQ").ok)
	assert(manager.state.company == "星河测试科技")
	assert(manager.state.ceo == "YQ")
	assert(not manager.start_company("A", "CEO").ok)
	assert(not manager.start_company("有效公司", "").ok)
	assert(manager.set_setting("auto_save", false).ok)
	assert(manager.set_setting("show_tips", false).ok)
	assert(not manager.state.settings.auto_save)
	assert(not manager.state.settings.show_tips)
	assert(not manager.set_setting("unknown", true).ok)
	manager.state.cash = 111111
	var slot_one := "res://artifacts/test_company_slot_1.json"
	var slot_two := "res://artifacts/test_company_slot_2.json"
	assert(manager.save_game(slot_one).ok)
	assert(manager.start_company("远东测试科技", "测试员").ok)
	manager.state.cash = 222222
	assert(manager.save_game(slot_two).ok)
	assert(manager.load_game(slot_one).ok)
	assert(manager.state.company == "星河测试科技")
	assert(manager.state.ceo == "YQ")
	assert(manager.state.cash == 111111)
	assert(not manager.state.settings.auto_save)
	assert(manager.load_game(slot_two).ok)
	assert(manager.state.company == "远东测试科技")
	assert(manager.state.cash == 222222)
	DirAccess.remove_absolute(slot_one)
	DirAccess.remove_absolute(slot_two)
	legacy.state.erase("settings")
	legacy.migrate_state()
	assert(legacy.state.settings.auto_save)
	assert(legacy.state.settings.show_tips)

	var bank = Sim.new()
	bank.new_game()
	assert(bank.credit_limit() == 120000)
	assert(not bank.borrow_loan("growth").ok)
	var loan_cash: int = bank.state.cash
	assert(bank.borrow_loan("small").ok)
	assert(bank.state.cash == loan_cash + 50000)
	assert(bank.state.loan.months_left == 12)
	assert(bank.state.loan.arrears == 0)
	assert(bank.loan_payment_due() == bank.state.loan.monthly_payment)
	assert(bank.monthly_cost() == bank.office_rent() + bank.payroll() + bank.loan_payment_due())
	assert(not bank.borrow_loan("small").ok)
	var remaining_before: int = bank.state.loan.remaining
	assert(bank.advance_month().ok)
	assert(bank.state.loan.remaining < remaining_before)
	assert(bank.state.loan.months_left == 11)
	var repay_amount: int = bank.state.loan.remaining
	var repay_cash: int = bank.state.cash
	assert(bank.repay_loan().ok)
	assert(bank.state.cash == repay_cash - repay_amount)
	assert(bank.state.loan.is_empty())
	assert(bank.loan_payment_due() == 0)

	var collateral = Sim.new()
	collateral.new_game()
	assert(collateral.buy_property("shop").ok)
	assert(collateral.credit_limit() == 210000)
	assert(collateral.borrow_loan("growth").ok)

	var delinquent = Sim.new()
	delinquent.new_game()
	assert(delinquent.borrow_loan("small").ok)
	delinquent.state.cash = 0
	var rep_before: int = delinquent.state.rep
	assert(delinquent.advance_month().ok)
	assert(delinquent.state.loan.arrears == delinquent.state.loan.monthly_payment)
	assert(delinquent.state.rep == rep_before - 2)
	assert(delinquent.state.distress_months == 1)
	assert(not delinquent.state.game_over)
	delinquent.state.cash = 1000000
	assert(delinquent.advance_month().ok)
	assert(delinquent.state.loan.arrears == 0)
	assert(delinquent.state.distress_months == 0)
	for key in ["loan", "distress_months"]:
		legacy.state.erase(key)
	legacy.migrate_state()
	assert(legacy.state.loan.is_empty())
	assert(legacy.state.distress_months == 0)

	var credit = Sim.new()
	credit.new_game()
	credit.state.agency = {"signed": true, "inventory": 1000, "sold": 0, "revenue": 0}
	credit.create_order("学习微机", "agency", "agency", 1, 1000)
	credit.state.orders[0].due_months = 2
	credit.state.orders[0].reliability = 100
	var credit_cash: int = credit.state.cash
	assert(credit.deliver_order("SO1").ok)
	assert(credit.state.cash == credit_cash)
	assert(credit.state.receivables.size() == 1)
	assert(credit.pending_receivables() == 1000)
	assert(credit.state.receivables[0].due_months == 2)
	credit.advance_month()
	assert(credit.state.receivables[0].status == "pending")
	credit.advance_month()
	assert(credit.state.receivables[0].status == "collected")
	assert(credit.state.ledger.any(func(row): return row.category == "应收回款" and row.amount == 1000))
	assert(credit.pending_receivables() == 0)

	var discount = Sim.new()
	discount.new_game()
	discount.state.agency = {"signed": true, "inventory": 1000, "sold": 0, "revenue": 0}
	discount.create_order("学习微机", "agency", "agency", 1, 1000)
	discount.state.orders[0].due_months = 1
	discount.state.orders[0].reliability = 50
	assert(discount.deliver_order("SO1").ok)
	var discount_cash: int = discount.state.cash
	assert(discount.collect_receivable("AR-SO1").ok)
	assert(discount.state.cash == discount_cash + 900)
	assert(discount.state.receivables[0].status == "collected_discount")

	var dunning = Sim.new()
	dunning.new_game()
	dunning.state.agency = {"signed": true, "inventory": 1000, "sold": 0, "revenue": 0}
	dunning.create_order("学习微机", "agency", "agency", 1, 10000)
	dunning.state.orders[0].due_months = 2
	dunning.state.orders[0].reliability = 95
	assert(dunning.deliver_order("SO1").ok)
	var dunning_cash: int = dunning.state.cash
	var dunning_revenue: int = dunning.state.total_revenue
	assert(dunning.dun_receivable("AR-SO1").ok)
	assert(dunning.state.cash == dunning_cash - 1000)
	assert(dunning.state.receivables[0].collection_attempted)
	assert(dunning.state.receivables[0].due_months == 1)
	assert(dunning.state.receivables[0].reliability == 100)
	assert(not dunning.dun_receivable("AR-SO1").ok)
	assert(dunning.state.cash == dunning_cash - 1000)
	var dunning_monthly_cost: int = dunning.monthly_cost()
	dunning.advance_month()
	assert(dunning.state.receivables[0].status == "collected")
	assert(dunning.state.cash == dunning_cash + 9000 - dunning_monthly_cost)
	assert(dunning.state.total_revenue == dunning_revenue)

	var gentle = Sim.new()
	gentle.new_game()
	gentle.state.receivables = [{"id": "AR-GENTLE", "customer": "温和客户", "amount": 5000, "status": "pending", "due_months": 2, "reliability": 80, "overdue_months": 0}]
	var gentle_options: Array[Dictionary] = gentle.receivable_dun_options("AR-GENTLE")
	assert(gentle_options.size() == 3)
	assert(gentle_options[0].id == "gentle" and gentle_options[0].cost == 500)
	assert(gentle_options[1].id == "standard" and gentle_options[1].cost == 1000)
	assert(gentle_options[2].id == "legal" and gentle_options[2].cost == 2500)
	assert(gentle_options.all(func(row: Dictionary) -> bool: return bool(row.enabled)))
	var gentle_cash: int = gentle.state.cash
	assert(not gentle.dun_receivable("AR-GENTLE", "unknown").ok)
	assert(gentle.state.cash == gentle_cash)
	assert(gentle.dun_receivable("AR-GENTLE", "gentle").ok)
	assert(gentle.state.cash == gentle_cash - 500)
	assert(gentle.state.receivables[0].due_months == 2)
	assert(gentle.state.receivables[0].reliability == 85)
	assert(gentle.customer_info("温和客户").trust == 52)
	assert(gentle.state.receivables[0].collection_strategy == "gentle")
	assert(gentle.state.receivables[0].collectionTrustDelta == 2)
	assert(not gentle.dun_receivable("AR-GENTLE", "legal").ok)
	assert(gentle.state.cash == gentle_cash - 500)
	assert(gentle.customer_info("温和客户").trust == 52)

	var legal = Sim.new()
	legal.new_game()
	legal.state.receivables = [{"id": "AR-LEGAL", "customer": "法务客户", "amount": 10000, "status": "pending", "due_months": 2, "reliability": 90, "overdue_months": 0}]
	var legal_cash: int = legal.state.cash
	assert(legal.dun_receivable("AR-LEGAL", "legal").ok)
	assert(legal.state.cash == legal_cash - 2500)
	assert(legal.state.receivables[0].due_months == 0)
	assert(legal.state.receivables[0].reliability == 100)
	assert(legal.customer_info("法务客户").trust == 42)
	assert(legal.state.receivables[0].collection_strategy == "legal")
	assert(legal.state.receivables[0].collectionTrustDelta == -8)

	var dun_analytics_sim = Sim.new()
	dun_analytics_sim.new_game()
	dun_analytics_sim.state.receivables = [
		{"id": "A1", "customer": "统计客户", "amount": 5000, "status": "collected", "collection_attempted": true, "collection_strategy": "gentle", "collectionTrustDelta": 2},
		{"id": "A2", "customer": "统计客户", "amount": 5000, "status": "collected_discount", "collection_attempted": true, "collection_strategy": "gentle", "collectionTrustDelta": 2},
		{"id": "A3", "customer": "统计客户", "amount": 5000, "status": "pending", "collection_attempted": true, "collection_strategy": "gentle", "collectionTrustDelta": 2},
		{"id": "B1", "customer": "统计客户", "amount": 5000, "status": "bad_debt", "collection_attempted": true, "collection_strategy": "standard", "collectionTrustDelta": 0},
		{"id": "B2", "customer": "统计客户", "amount": 5000, "status": "collected", "collection_attempted": true, "collection_strategy": "standard", "collectionTrustDelta": 0},
		{"id": "C1", "customer": "统计客户", "amount": 5000, "status": "collected", "collection_attempted": true, "collection_strategy": "legal", "collectionTrustDelta": -8},
		{"id": "TARGET", "customer": "推荐客户", "amount": 10000, "status": "pending", "due_months": 2, "reliability": 80}
	]
	var dun_analytics: Dictionary = dun_analytics_sim.receivable_dun_analytics()
	assert(dun_analytics.attempts == 6)
	assert(dun_analytics.collected == 4 and dun_analytics.pending == 1 and dun_analytics.bad == 1)
	assert(dun_analytics.resolved == 5 and dun_analytics.successRate == 80)
	assert(dun_analytics.spent == 6000)
	assert(dun_analytics.byType.gentle.uses == 3 and dun_analytics.byType.gentle.resolved == 2)
	assert(dun_analytics.byType.gentle.successRate == 100 and dun_analytics.byType.gentle.spent == 1500)
	assert(dun_analytics.byType.gentle.trustDelta == 6)
	assert(dun_analytics.byType.standard.resolved == 2 and dun_analytics.byType.standard.successRate == 50)
	assert(dun_analytics.byType.legal.resolved == 1)
	var history_recommendation: Dictionary = dun_analytics_sim.receivable_dun_recommendation("TARGET")
	assert(history_recommendation.available and history_recommendation.id == "gentle")
	assert(history_recommendation.historyUsed)
	assert(history_recommendation.reason.contains("2 次") and history_recommendation.reason.contains("100%"))
	assert(not dun_analytics_sim.receivable_dun_recommendation("A1").available)

	var fallback_recommendation = Sim.new()
	fallback_recommendation.new_game()
	fallback_recommendation.state.receivables = [{"id": "FALLBACK", "customer": "兜底客户", "amount": 10000, "status": "pending", "due_months": 2, "reliability": 80}]
	fallback_recommendation.customer_info("兜底客户").trust = 40
	assert(fallback_recommendation.receivable_dun_recommendation("FALLBACK").id == "gentle")
	fallback_recommendation.customer_info("兜底客户").trust = 60
	fallback_recommendation.state.receivables[0].reliability = 50
	assert(fallback_recommendation.receivable_dun_recommendation("FALLBACK").id == "gentle")
	fallback_recommendation.state.receivables[0].amount = 25000
	assert(fallback_recommendation.receivable_dun_recommendation("FALLBACK").id == "legal")
	fallback_recommendation.state.receivables[0].reliability = 80
	assert(fallback_recommendation.receivable_dun_recommendation("FALLBACK").id == "standard")
	fallback_recommendation.state.receivables[0].amount = 50000
	assert(fallback_recommendation.receivable_dun_recommendation("FALLBACK").id == "legal")
	fallback_recommendation.state.receivables[0].amount = 5000
	var small_recommendation: Dictionary = fallback_recommendation.receivable_dun_recommendation("FALLBACK")
	assert(small_recommendation.available and small_recommendation.id == "none")
	assert(small_recommendation.cost == 0 and small_recommendation.costLabel == "无费用")
	fallback_recommendation.state.cash = 0
	var liquidity_recommendation: Dictionary = fallback_recommendation.receivable_dun_recommendation("FALLBACK")
	assert(liquidity_recommendation.available and liquidity_recommendation.id == "discount")
	assert(liquidity_recommendation.costLabel.contains("4,500"))
	assert(liquidity_recommendation.enabled)

	var bad = Sim.new()
	bad.new_game()
	bad.state.agency = {"signed": true, "inventory": 1000, "sold": 0, "revenue": 0}
	bad.create_order("学习微机", "agency", "agency", 1, 1000)
	bad.state.orders[0].due_months = 1
	bad.state.orders[0].reliability = 0
	assert(bad.deliver_order("SO1").ok)
	for attempt in range(3):
		bad.advance_month()
	assert(bad.state.receivables[0].status == "bad_debt")
	assert(bad.state.bad_debt == 1000)
	assert(bad.pending_receivables() == 0)
	var recovery_info: Dictionary = bad.bad_debt_recovery_info("AR-SO1")
	assert(recovery_info.available and recovery_info.recovery == 500)
	assert(recovery_info.cost == 2000 and recovery_info.net == -1500)
	var recovery_cash: int = bad.state.cash
	var recovery_revenue: int = bad.state.total_revenue
	assert(bad.recover_bad_debt("AR-SO1").ok)
	assert(bad.state.cash == recovery_cash - 1500)
	assert(bad.state.bad_debt == 500)
	assert(bad.state.total_revenue == recovery_revenue)
	assert(bad.state.receivables[0].status == "recovered")
	assert(bad.state.receivables[0].recoveredAmount == 500)
	assert(bad.state.receivables[0].recoveryCost == 2000)
	assert(not bad.recover_bad_debt("AR-SO1").ok)
	assert(bad.state.cash == recovery_cash - 1500)
	assert(bad.state.ledger.any(func(row): return row.category == "坏账追回" and row.amount == 500))
	assert(bad.state.ledger.any(func(row): return row.category == "坏账追回费用" and row.amount == -2000))
	for key in ["receivables", "bad_debt"]:
		legacy.state.erase(key)
	legacy.migrate_state()
	assert(legacy.state.receivables.is_empty())
	assert(legacy.state.bad_debt == 0)
	legacy.state.receivables = [{"id": "AR-OLD", "status": "pending", "amount": 1000}]
	legacy.migrate_state()
	assert(not legacy.state.receivables[0].collection_attempted)
	assert(legacy.state.receivables[0].collection_strategy.is_empty())
	assert(legacy.state.receivables[0].collectionTrustDelta == 0)
	assert(legacy.state.receivables[0].recoveredAmount == 0)
	assert(legacy.state.receivables[0].recoveryCost == 0)
	legacy.state.receivables[0].collection_attempted = true
	legacy.state.receivables[0].erase("collection_strategy")
	legacy.migrate_state()
	assert(legacy.state.receivables[0].collection_strategy == "standard")
	legacy.state.receivables.clear()

	var achievement = Sim.new()
	achievement.new_game()
	assert(achievement.start_project("repair").ok)
	achievement.advance_month()
	achievement.advance_month()
	assert(achievement.state.achievements.has("first_project"))
	var achievement_cash: int = achievement.state.cash
	var achievement_rep: int = achievement.state.rep
	assert(achievement.claim_achievement("first_project").ok)
	assert(achievement.state.cash == achievement_cash + 3000)
	assert(achievement.state.rep == achievement_rep + 2)
	assert(not achievement.claim_achievement("first_project").ok)
	assert(achievement.start_research("software").ok)
	achievement.state.research.progress = 100
	assert(achievement.release_product().ok)
	achievement.update_achievements()
	assert(achievement.state.achievements.has("first_product"))
	achievement.state.orders_completed = 10
	achievement.update_achievements()
	assert(achievement.state.achievements.has("orders_10"))
	achievement.career_archive_file = "res://artifacts/test_core_career_archive.json"
	assert(not achievement.retire_career().ok)
	achievement.state.months = 12
	achievement.state.total_revenue = 200000
	achievement.update_achievements()
	assert(achievement.state.achievements.has("debt_free"))
	assert(achievement.retire_career().ok)
	assert(achievement.state.career_ended)
	assert(achievement.state.game_over)
	assert(achievement.state.career_recorded)
	assert(FileAccess.file_exists(achievement.career_archive_file))
	assert(achievement.state.career_result.score > 0)
	assert(not achievement.advance_month().ok)
	DirAccess.remove_absolute(achievement.career_archive_file)

	var rating = Sim.new()
	rating.new_game()
	rating.state.cash = 20000000
	rating.state.total_revenue = 50000000
	rating.state.orders_completed = 1000
	rating.state.achievement_claims = rating.Gameplay.achievements().keys()
	rating.state.rep = 100
	assert(rating.career_summary().rating == "S")
	for key in ["achievements", "achievement_claims", "competition_actions", "career_ended", "career_result"]:
		legacy.state.erase(key)
	legacy.migrate_state()
	assert(legacy.state.achievements.is_empty())
	assert(legacy.state.achievement_claims.is_empty())
	assert(legacy.state.competition_actions == 0)
	assert(not legacy.state.career_ended)
	assert(legacy.state.career_result.is_empty())

	var backup = Sim.new()
	assert(backup.start_company("备份测试科技", "YQ").ok)
	backup.state.cash = 333333
	var backup_path := "res://artifacts/test_external_backup.json"
	assert(not backup.export_save("res://artifacts/test_external_backup.txt").ok)
	assert(backup.export_save(backup_path).ok)
	backup.state.company = "被修改公司"
	backup.state.cash = 999999
	assert(backup.import_save(backup_path).ok)
	assert(backup.state.company == "备份测试科技")
	assert(backup.state.ceo == "YQ")
	assert(backup.state.cash == 333333)
	var invalid_path := "res://artifacts/test_invalid_backup.json"
	var invalid_file := FileAccess.open(invalid_path, FileAccess.WRITE)
	invalid_file.store_string("{broken json")
	invalid_file.close()
	var before_invalid := JSON.stringify(backup.state)
	assert(not backup.import_save(invalid_path).ok)
	assert(JSON.stringify(backup.state) == before_invalid)
	invalid_file = FileAccess.open(invalid_path, FileAccess.WRITE)
	invalid_file.store_string("{}")
	invalid_file.close()
	assert(not backup.import_save(invalid_path).ok)
	assert(JSON.stringify(backup.state) == before_invalid)
	DirAccess.remove_absolute(backup_path)
	DirAccess.remove_absolute(invalid_path)
	print("SIMULATION PASS · core / annual / lifecycle / rivals / estate / finance / achievements / career / backup round-trip / invalid import / migration")
	quit()
