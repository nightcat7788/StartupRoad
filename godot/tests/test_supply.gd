extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 5.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Supply test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var sim = Sim.new()
	sim.new_game()
	assert(sim.supply_factor("software") == 1.0)
	assert(sim.supply_factor("software", 1) > 1.0)
	for product_type in ["software", "hardware", "game"]:
		var minimum := 99.0
		var maximum := 0.0
		for month_index in range(120):
			sim.state.months = month_index
			var factor := sim.supply_factor(product_type)
			assert(factor >= 0.65 and factor <= 1.40)
			minimum = minf(minimum, factor)
			maximum = maxf(maximum, factor)
		assert(maximum - minimum > 0.10)
	sim.state.months = 0
	assert(sim.start_research("software").ok)
	sim.state.research.progress = 100
	assert(sim.release_product("供应测试系统").ok)
	assert(sim.production_quote(sim.state.products[0]).cost == 9000)
	var cash_before: int = sim.state.cash
	assert(sim.start_supply_contract("software").ok)
	assert(sim.state.cash == cash_before - 3000)
	assert(sim.state.supply_contract.months == 6)
	assert(sim.state.supply_contract.cooldown == 10)
	assert(is_equal_approx(sim.state.supply_contract.factor, 0.95))
	assert(not sim.start_supply_contract("hardware").ok)
	assert(sim.production_quote(sim.state.products[0]).contracted)
	assert(sim.production_quote(sim.state.products[0]).cost == 8550)
	cash_before = sim.state.cash
	assert(sim.produce_product("P1").ok)
	assert(sim.state.cash == cash_before - 8550)
	assert(sim.state.products[0].inventory == 100)
	sim.state.months = 3
	assert(sim.supply_factor("software") > 1.0)
	assert(sim.effective_supply_factor("software") == 0.95)
	assert(sim.production_quote(sim.state.products[0]).cost == 8550)
	var summaries: Array[String] = []
	for month_index in range(6):
		sim.settle_supply_contract(summaries)
	assert(sim.state.supply_contract.months == 0)
	assert(sim.state.supply_contract.cooldown == 4)
	assert(sim.effective_supply_factor("software") == sim.supply_factor("software"))
	assert(not sim.start_supply_contract("software").ok)
	for month_index in range(4):
		sim.settle_supply_contract(summaries)
	assert(sim.state.supply_contract.cooldown == 0)
	assert(sim.start_supply_contract("software").ok)

	var efficient = Sim.new()
	efficient.new_game()
	assert(efficient.start_research("software").ok)
	efficient.state.research.progress = 100
	assert(efficient.release_product("供应效率系统").ok)
	efficient.state.staff = 5
	efficient.state.departments = {"engineering": 0, "production": 5, "sales": 0, "unassigned": 0}
	efficient.state.supply_contract = {"type": "software", "months": 6, "factor": 0.9, "cooldown": 10}
	var quote: Dictionary = efficient.production_quote(efficient.state.products[0])
	assert(quote.cost == 6480)
	cash_before = efficient.state.cash
	assert(efficient.produce_product("P1").ok)
	assert(cash_before - efficient.state.cash == 6480)

	var agency = Sim.new()
	agency.new_game()
	assert(agency.sign_agency().ok)
	agency.state.supply_contract = {"type": "hardware", "months": 3, "factor": 0.8, "cooldown": 10}
	cash_before = agency.state.cash
	assert(agency.restock_agency().ok)
	assert(cash_before - agency.state.cash == 10080)
	assert(agency.state.agency.inventory == 30)

	var monthly = Sim.new()
	monthly.new_game()
	assert(monthly.start_supply_contract("game").ok)
	assert(monthly.advance_month().ok)
	assert(monthly.state.supply_contract.months == 5)
	assert(monthly.state.supply_contract.cooldown == 9)

	var poor = Sim.new()
	poor.new_game()
	poor.state.cash = 2000
	assert(not poor.start_supply_contract("software").ok)
	assert(poor.state.supply_contract.is_empty())
	assert(not poor.start_supply_contract("invalid").ok)
	poor.state.erase("supply_contract")
	poor.migrate_state()
	assert(poor.state.supply_contract.is_empty())

	print("SUPPLY PASS · cycles and bounds / lock price / production cost / 6-month duration / 10-month cooldown / department stack / agency / monthly / migration")
	quit(0)
