extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 5.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Brand test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var sim = Sim.new()
	sim.new_game()
	assert(sim.state.brand == 0)
	assert(sim.brand_factor() == 1.0)
	assert(sim.start_research("software").ok)
	sim.state.research.progress = 100
	var cash_before: int = sim.state.cash
	assert(not sim.release_product("星").ok)
	assert(not sim.state.research.is_empty())
	assert(sim.state.products.is_empty())
	assert(sim.state.brand == 0)
	assert(sim.state.cash == cash_before)
	assert(sim.release_product("星河汉字系统").ok)
	assert(sim.state.products[0].name == "星河汉字系统")
	assert(sim.state.brand == 5)
	assert(is_equal_approx(sim.brand_factor(), 1.01))
	var product_id: String = sim.state.products[0].id
	assert(sim.produce_product(product_id).ok)
	sim.create_order("星河汉字系统", product_id, "own", 5, 1000)
	sim.state.orders[0].due_months = 0
	assert(sim.deliver_order(sim.state.orders[0].id).ok)
	assert(sim.state.brand == 6)
	sim.state.agency = {"signed": true, "inventory": 100, "sold": 0, "revenue": 0}
	sim.create_order("学习微机", "agency", "agency", 1, 680)
	assert(sim.deliver_order(sim.state.orders[0].id).ok)
	assert(sim.state.brand == 6)
	assert(sim.update_product(product_id).ok)
	assert(sim.state.brand == 8)
	assert(sim.advertise().ok)
	assert(sim.state.brand == 11)
	sim.create_order("星河汉字系统", product_id, "own", 1, 1000)
	var overdue_id: String = sim.state.orders[0].id
	sim.state.orders[0].months_left = 0
	assert(sim.advance_month().ok)
	assert(sim.state.brand == 9)
	var found_overdue := false
	for order in sim.state.orders:
		if order.id == overdue_id:
			assert(order.status == "overdue")
			found_overdue = true
	assert(found_overdue)
	sim.change_brand(1000)
	assert(sim.state.brand == 100)
	assert(is_equal_approx(sim.brand_factor(), 1.2))
	sim.change_brand(-1000)
	assert(sim.state.brand == 0)

	var names = Sim.new()
	names.new_game()
	assert(names.start_research("software").ok)
	names.state.research.progress = 100
	assert(names.release_product().ok)
	var default_name: String = names.state.products[0].name
	assert(names.start_research("software").ok)
	names.state.research.progress = 100
	assert(not names.release_product(default_name).ok)
	assert(names.state.products.size() == 1)
	assert(not names.state.research.is_empty())
	assert(names.release_product().ok)
	assert(names.state.products.size() == 2)
	assert(names.state.products[1].name != default_name)
	assert(names.product_name_taken(names.state.products[1].name))

	var low = Sim.new()
	var high = Sim.new()
	low.new_game()
	high.new_game()
	for demand_sim in [low, high]:
		assert(demand_sim.start_research("software").ok)
		demand_sim.state.research.progress = 100
		assert(demand_sim.release_product("品牌测试系统").ok)
		demand_sim.rng.seed = 42
	low.state.brand = 0
	high.state.brand = 100
	var low_summary: Array[String] = []
	var high_summary: Array[String] = []
	low.generate_orders(low_summary)
	high.generate_orders(high_summary)
	assert(high.state.orders[0].qty > low.state.orders[0].qty)
	assert(low.state.orders[0].product_name == "品牌测试系统")

	var agency_low = Sim.new()
	var agency_high = Sim.new()
	agency_low.new_game()
	agency_high.new_game()
	for agency_sim in [agency_low, agency_high]:
		agency_sim.state.agency = {"signed": true, "inventory": 100, "sold": 0, "revenue": 0}
		agency_sim.rng.seed = 42
	agency_low.state.brand = 0
	agency_high.state.brand = 100
	agency_low.generate_orders(low_summary)
	agency_high.generate_orders(high_summary)
	assert(agency_low.state.orders[0].qty == agency_high.state.orders[0].qty)

	var plain = Sim.new()
	var branded = Sim.new()
	plain.new_game()
	branded.new_game()
	branded.state.brand = 40
	assert(branded.career_score() - plain.career_score() == 80)
	branded.state.erase("brand")
	branded.migrate_state()
	assert(branded.state.brand == 0)

	print("BRAND PASS · custom names / duplicate safety / brand gains and losses / own demand / agency isolation / career score / migration")
	quit(0)
