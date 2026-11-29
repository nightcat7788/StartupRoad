extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 5.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Pricing test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var sim = Sim.new()
	sim.new_game()
	assert(sim.start_research("software").ok)
	sim.state.research.progress = 100
	assert(sim.release_product("星河汉字系统").ok)
	var product: Dictionary = sim.state.products[0]
	var product_id: String = product.id
	assert(product.base_price == product.price)
	assert(product.promo_months == 0)
	assert(product.promo_cooldown == 0)
	var initial: Dictionary = sim.pricing_info(product)
	assert(initial.minimum_price == 108)
	assert(initial.maximum_price == 2400)
	assert(initial.price_factor == 1.0)
	assert(not sim.set_product_price(product_id, 100).ok)
	assert(not sim.set_product_price(product_id, 2500).ok)
	assert(product.price == 1200)
	assert(sim.set_product_price(product_id, 1800).ok)
	assert(product.price == 1800)
	assert(sim.pricing_info(product).price_factor < 1.0)
	sim.create_order(product.name, product_id, "own", 1, product.price)
	var locked_total: int = sim.state.orders[0].total
	assert(sim.set_product_price(product_id, 1200).ok)
	assert(sim.state.orders[0].total == locked_total)
	assert(sim.set_product_price(product_id, 600).ok)
	assert(sim.pricing_info(product).price_factor > 1.0)
	assert(sim.set_product_price(product_id, 1200).ok)
	var cash_before: int = sim.state.cash
	assert(sim.start_promotion(product_id).ok)
	assert(sim.state.cash == cash_before - 6000)
	assert(product.promo_months == 3)
	assert(product.promo_cooldown == 8)
	assert(not sim.start_promotion(product_id).ok)
	var promoted: Dictionary = sim.pricing_info(product)
	assert(promoted.effective_price == 960)
	assert(promoted.promotion_factor == 1.6)
	assert(sim.advance_month().ok)
	assert(product.promo_months == 2)
	assert(product.promo_cooldown == 7)
	assert(sim.advance_month().ok)
	assert(product.promo_months == 1)
	assert(sim.advance_month().ok)
	assert(product.promo_months == 0)
	assert(product.promo_cooldown == 5)
	assert(not sim.start_promotion(product_id).ok)
	for month_index in range(5):
		if not sim.state.pending_event.is_empty():
			assert(sim.resolve_event("substitute").ok)
		assert(sim.advance_month().ok)
	assert(product.promo_cooldown == 0)
	assert(sim.start_promotion(product_id).ok)

	var low = Sim.new()
	var normal = Sim.new()
	var high = Sim.new()
	for priced_sim in [low, normal, high]:
		priced_sim.new_game()
		assert(priced_sim.start_research("software").ok)
		priced_sim.state.research.progress = 100
		assert(priced_sim.release_product("需求测试系统").ok)
		priced_sim.rng.seed = 42
	assert(low.set_product_price("P1", 600).ok)
	assert(high.set_product_price("P1", 2400).ok)
	var summaries: Array[String] = []
	low.generate_orders(summaries)
	normal.generate_orders(summaries)
	high.generate_orders(summaries)
	assert(low.state.orders[0].qty > normal.state.orders[0].qty)
	assert(normal.state.orders[0].qty > high.state.orders[0].qty)
	assert(low.state.orders[0].total == low.state.orders[0].qty * 600)
	assert(high.state.orders[0].total == high.state.orders[0].qty * 2400)

	var regular = Sim.new()
	var sale = Sim.new()
	for promo_sim in [regular, sale]:
		promo_sim.new_game()
		assert(promo_sim.start_research("software").ok)
		promo_sim.state.research.progress = 100
		assert(promo_sim.release_product("促销测试系统").ok)
		promo_sim.rng.seed = 42
	assert(sale.start_promotion("P1").ok)
	regular.generate_orders(summaries)
	sale.generate_orders(summaries)
	assert(sale.state.orders[0].qty > regular.state.orders[0].qty)
	assert(regular.state.orders[0].total == regular.state.orders[0].qty * 1200)
	assert(sale.state.orders[0].total == sale.state.orders[0].qty * 960)

	var poor = Sim.new()
	poor.new_game()
	assert(poor.start_research("software").ok)
	poor.state.research.progress = 100
	assert(poor.release_product("预算测试系统").ok)
	poor.state.cash = 5000
	assert(not poor.start_promotion("P1").ok)
	assert(poor.state.products[0].promo_months == 0)
	assert(not poor.set_product_price("missing", 1200).ok)
	assert(poor.retire_product("P1").ok)
	assert(not poor.set_product_price("P1", 1200).ok)
	assert(not poor.start_promotion("P1").ok)

	var legacy = Sim.new()
	legacy.new_game()
	assert(legacy.start_research("software").ok)
	legacy.state.research.progress = 100
	assert(legacy.release_product().ok)
	legacy.state.products[0].price = 1500
	for key in ["base_price", "promo_months", "promo_cooldown"]:
		legacy.state.products[0].erase(key)
	legacy.migrate_state()
	assert(legacy.state.products[0].base_price == 1500)
	assert(legacy.state.products[0].promo_months == 0)
	assert(legacy.state.products[0].promo_cooldown == 0)

	print("PRICING PASS · bounds / elasticity / locked orders / sale price / 3-month duration / 8-month cooldown / budget / retirement / migration")
	quit(0)
