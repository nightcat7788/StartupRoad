extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	call_deferred("_run")

func _incident_seed(sim, risk: float) -> int:
	for candidate in range(1, 500):
		sim.rng.seed = candidate
		var roll: float = sim.rng.randf()
		if roll < risk:
			return candidate
	return 1

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 5.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Quality test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var audit = Sim.new()
	audit.new_game()
	assert(audit.start_research("software").ok)
	audit.state.research.progress = 100
	assert(audit.release_product("品控审核系统").ok)
	var audit_product: Dictionary = audit.state.products[0]
	assert(audit_product.quality == 72)
	assert(is_equal_approx(audit.quality_control_info(audit_product).risk, 0.015))
	assert(not audit.recall_product("P1").ok)
	var cash_before: int = audit.state.cash
	assert(audit.audit_product("P1").ok)
	assert(audit.state.cash == cash_before - 4000)
	assert(audit_product.quality == 76)
	assert(audit_product.audit_cooldown == 6)
	assert(not audit.audit_product("P1").ok)
	var summaries: Array[String] = []
	for month_index in range(6):
		audit.settle_quality_control(summaries)
	assert(audit_product.audit_cooldown == 0)
	assert(not audit_product.recall_required)
	assert(audit.audit_product("P1").ok)
	assert(audit_product.quality == 80)
	assert(audit.quality_control_info(audit_product).risk == 0.0)

	var incident = Sim.new()
	incident.new_game()
	assert(incident.start_research("software").ok)
	incident.state.research.progress = 100
	assert(incident.release_product("召回测试系统").ok)
	var product: Dictionary = incident.state.products[0]
	product.quality = 40
	product.sold = 50
	product.inventory = 100
	var info: Dictionary = incident.quality_control_info(product)
	assert(is_equal_approx(info.risk, 0.095))
	assert(info.recall_cost == 5000)
	assert(info.inventory_loss == 25)
	incident.rng.seed = _incident_seed(incident, float(info.risk))
	incident.settle_quality_control(summaries)
	assert(product.recall_required)
	assert(incident.quality_control_info(product).recall_demand_factor == 0.65)
	var rep_before: int = incident.state.rep
	var brand_before: int = incident.state.brand
	incident.settle_quality_control(summaries)
	assert(incident.state.rep == rep_before - 2)
	assert(incident.state.brand == brand_before - 2)
	cash_before = incident.state.cash
	rep_before = incident.state.rep
	brand_before = incident.state.brand
	assert(incident.recall_product("P1").ok)
	assert(incident.state.cash == cash_before - 5000)
	assert(product.inventory == 75)
	assert(product.quality == 45)
	assert(not product.recall_required)
	assert(incident.state.rep == rep_before - 4)
	assert(incident.state.brand == brand_before - 3)
	assert(not incident.recall_product("P1").ok)

	var normal = Sim.new()
	var recalled = Sim.new()
	for demand_sim in [normal, recalled]:
		demand_sim.new_game()
		assert(demand_sim.start_research("software").ok)
		demand_sim.state.research.progress = 100
		assert(demand_sim.release_product("召回需求系统").ok)
		demand_sim.rng.seed = 42
	recalled.state.products[0].recall_required = true
	normal.generate_orders(summaries)
	recalled.generate_orders(summaries)
	assert(normal.state.orders[0].qty > recalled.state.orders[0].qty)

	var poor = Sim.new()
	poor.new_game()
	assert(poor.start_research("software").ok)
	poor.state.research.progress = 100
	assert(poor.release_product("召回预算系统").ok)
	poor.state.products[0].recall_required = true
	poor.state.cash = 1000
	assert(not poor.recall_product("P1").ok)
	assert(poor.state.products[0].recall_required)
	poor.state.products[0].erase("recall_required")
	poor.state.products[0].erase("audit_cooldown")
	poor.migrate_state()
	assert(not poor.state.products[0].recall_required)
	assert(poor.state.products[0].audit_cooldown == 0)

	var safe = Sim.new()
	safe.new_game()
	assert(safe.start_research("software").ok)
	safe.state.research.progress = 100
	assert(safe.release_product("高品质系统").ok)
	safe.state.products[0].quality = 90
	safe.state.products[0].sold = 100
	safe.settle_quality_control(summaries)
	assert(not safe.state.products[0].recall_required)
	safe.state.products[0].sold = 1000
	assert(safe.quality_control_info(safe.state.products[0]).recall_cost == 10800)

	print("QUALITY PASS · risk / audit and cooldown / incident / unresolved penalties / recall cost and inventory / demand / budget / zero risk / migration")
	quit(0)
