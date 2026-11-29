extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	call_deferred("_run")

func _reject_seed(sim, chance: float) -> int:
	for candidate in range(1, 500):
		sim.rng.seed = candidate
		var roll: float = sim.rng.randf()
		if roll >= chance:
			return candidate
	return 1

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 5.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Customer test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var sim = Sim.new()
	sim.new_game()
	assert(sim.start_research("software").ok)
	sim.state.research.progress = 100
	assert(sim.release_product("续约测试系统").ok)
	sim.state.products[0].inventory = 100
	var customer := "京华培训学校"
	sim.create_order("续约测试系统", "P1", "own", 10, 1200, customer)
	sim.state.orders[0].due_months = 0
	assert(sim.deliver_order("SO1").ok)
	var relation: Dictionary = sim.customer_info(customer)
	assert(relation.completed == 1)
	assert(relation.trust == 54)
	assert(not sim.renew_customer_order(customer).ok)
	sim.create_order("续约测试系统", "P1", "own", 10, 1200, customer)
	sim.state.orders[0].due_months = 0
	assert(sim.deliver_order("SO2").ok)
	assert(relation.completed == 2)
	assert(relation.trust == 58)
	assert(sim.set_product_price("P1", 600).ok)
	assert(sim.renew_customer_order(customer).ok)
	assert(relation.renewals == 1)
	assert(relation.renewal_cooldown == 6)
	assert(relation.trust == 60)
	var renewed: Dictionary = sim.state.orders[0]
	assert(renewed.id == "SO3")
	assert(renewed.customer == customer)
	assert(renewed.qty == 6)
	assert(renewed.unit_price == 1200)
	assert(renewed.total == 7200)
	assert(renewed.months_left == 3)
	assert(renewed.renewal)
	assert(not sim.renew_customer_order(customer).ok)
	renewed.due_months = 0
	assert(sim.deliver_order("SO3").ok)
	assert(relation.completed == 3)
	assert(relation.trust == 64)
	assert(sim.state.products[0].inventory == 74)
	var products_backup: Array = sim.state.products
	sim.state.products = []
	for month_index in range(6):
		assert(sim.advance_month().ok)
	assert(sim.state.pending_event.kind == "business")
	assert(sim.resolve_event("substitute").ok)
	sim.state.products = products_backup
	assert(relation.renewal_cooldown == 0)
	assert(sim.renew_customer_order(customer).ok)
	assert(relation.trust == 66)
	var overdue_id: String = sim.state.orders[0].id
	sim.state.orders[0].months_left = 0
	assert(sim.advance_month().ok)
	assert(relation.overdue == 1)
	assert(relation.trust == 56)
	var found_overdue := false
	for order in sim.state.orders:
		if order.id == overdue_id:
			assert(order.status == "overdue")
			found_overdue = true
	assert(found_overdue)
	sim.change_customer_trust(customer, 1000)
	assert(relation.trust == 100)
	sim.change_customer_trust(customer, -1000)
	assert(relation.trust == 0)

	var default_credit = Sim.new()
	var trusted_credit = Sim.new()
	default_credit.new_game()
	trusted_credit.new_game()
	trusted_credit.customer_info(customer).trust = 100
	default_credit.create_order("信用订单", "P1", "own", 5, 1000, customer)
	trusted_credit.create_order("信用订单", "P1", "own", 5, 1000, customer)
	assert(default_credit.state.orders[0].reliability == 87)
	assert(trusted_credit.state.orders[0].reliability == 97)
	assert(default_credit.state.orders[0].due_months == 1)
	assert(trusted_credit.state.orders[0].due_months == 0)

	var bulk = Sim.new()
	bulk.new_game()
	assert(bulk.start_research("software").ok)
	bulk.state.research.progress = 100
	assert(bulk.release_product("批量信任系统").ok)
	bulk.state.products[0].inventory = 100
	bulk.create_order("批量信任系统", "P1", "own", 10, 1200, customer)
	assert(bulk.bulk_contract("SO1").ok)
	assert(bulk.customer_info(customer).trust == 53)
	assert(bulk.deliver_order("SO1").ok)
	assert(bulk.customer_info(customer).trust == 59)
	assert(bulk.customer_info(customer).completed == 1)
	assert(bulk.renew_customer_order(customer).ok)
	assert(bulk.state.orders[0].qty == 18)

	var rejected = Sim.new()
	rejected.new_game()
	assert(rejected.start_research("software").ok)
	rejected.state.research.progress = 100
	assert(rejected.release_product("拒绝信任系统").ok)
	rejected.create_order("拒绝信任系统", "P1", "own", 10, 1200, customer)
	var chance: float = rejected.negotiation_info(rejected.state.orders[0]).chance
	rejected.rng.seed = _reject_seed(rejected, chance)
	assert(rejected.negotiate_order("SO1").ok)
	assert(rejected.state.orders[0].negotiated == "rejected")
	assert(rejected.customer_info(customer).trust == 48)

	var retired = Sim.new()
	retired.new_game()
	assert(retired.start_research("software").ok)
	retired.state.research.progress = 100
	assert(retired.release_product("退市续约系统").ok)
	retired.state.products[0].inventory = 20
	retired.create_order("退市续约系统", "P1", "own", 5, 1200, customer)
	retired.state.orders[0].due_months = 0
	assert(retired.deliver_order("SO1").ok)
	retired.change_customer_trust(customer, 10)
	assert(retired.retire_product("P1").ok)
	assert(not retired.renew_customer_order(customer).ok)

	var legacy = Sim.new()
	legacy.new_game()
	legacy.create_order("旧版订单", "P1", "own", 5, 1000, customer)
	legacy.state.orders[0].erase("renewal")
	legacy.state.erase("customer_relations")
	legacy.migrate_state()
	assert(legacy.state.customer_relations.is_empty())
	assert(not legacy.state.orders[0].renewal)

	print("CUSTOMER PASS · trust gains / renewal unlock / original price / quantity / cooldown / overdue / credit terms / bulk trust / rejection / retirement / migration")
	quit(0)
