extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	call_deferred("_run")

func _seed_for_result(sim, chance: float, accepted: bool) -> int:
	for candidate in range(1, 500):
		sim.rng.seed = candidate
		var roll: float = sim.rng.randf()
		if (roll < chance) == accepted:
			return candidate
	return 1

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 5.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Negotiation test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var accepted = Sim.new()
	accepted.new_game()
	assert(accepted.start_research("software").ok)
	accepted.state.research.progress = 100
	assert(accepted.release_product("谈判测试系统").ok)
	accepted.create_order("谈判测试系统", "P1", "own", 10, 1200)
	var accepted_order: Dictionary = accepted.state.orders[0]
	var chance: float = accepted.negotiation_info(accepted_order).chance
	accepted.rng.seed = _seed_for_result(accepted, chance, true)
	var rep_before: int = accepted.state.rep
	assert(accepted.negotiate_order("SO1").ok)
	assert(accepted_order.negotiation_used)
	assert(accepted_order.negotiated == "premium")
	assert(accepted_order.total == 13200)
	assert(accepted_order.unit_price == 1320)
	assert(accepted.state.rep == rep_before + 1)
	assert(not accepted.negotiate_order("SO1").ok)
	assert(accepted_order.total == 13200)
	accepted.state.products[0].inventory = 100
	accepted_order.due_months = 0
	assert(accepted.deliver_order("SO1").ok)
	assert(accepted.state.total_revenue == 13200)

	var rejected = Sim.new()
	rejected.new_game()
	assert(rejected.start_research("software").ok)
	rejected.state.research.progress = 100
	assert(rejected.release_product("拒绝测试系统").ok)
	rejected.create_order("拒绝测试系统", "P1", "own", 10, 1200)
	var rejected_order: Dictionary = rejected.state.orders[0]
	chance = rejected.negotiation_info(rejected_order).chance
	rejected.rng.seed = _seed_for_result(rejected, chance, false)
	rep_before = rejected.state.rep
	assert(rejected.negotiate_order("SO1").ok)
	assert(rejected_order.negotiation_used)
	assert(rejected_order.negotiated == "rejected")
	assert(rejected_order.total == 12000)
	assert(rejected.state.rep == rep_before - 1)
	assert(not rejected.negotiate_order("SO1").ok)

	var low = Sim.new()
	var normal = Sim.new()
	var high = Sim.new()
	for price_sim in [low, normal, high]:
		price_sim.new_game()
		assert(price_sim.start_research("software").ok)
		price_sim.state.research.progress = 100
		assert(price_sim.release_product("概率测试系统").ok)
	assert(low.set_product_price("P1", 600).ok)
	assert(high.set_product_price("P1", 2400).ok)
	low.create_order("概率测试系统", "P1", "own", 10, 600)
	normal.create_order("概率测试系统", "P1", "own", 10, 1200)
	high.create_order("概率测试系统", "P1", "own", 10, 2400)
	var low_chance: float = low.negotiation_info(low.state.orders[0]).chance
	var normal_chance: float = normal.negotiation_info(normal.state.orders[0]).chance
	var high_chance: float = high.negotiation_info(high.state.orders[0]).chance
	assert(low_chance > normal_chance)
	assert(normal_chance > high_chance)
	assert(high_chance >= 0.25 and low_chance <= 0.90)

	var bulk = Sim.new()
	bulk.new_game()
	assert(bulk.start_research("software").ok)
	bulk.state.research.progress = 100
	assert(bulk.release_product("批量测试系统").ok)
	bulk.create_order("批量测试系统", "P1", "own", 10, 1200)
	var bulk_order: Dictionary = bulk.state.orders[0]
	var old_reliability: int = bulk_order.reliability
	assert(bulk.bulk_contract("SO1").ok)
	assert(bulk_order.qty == 30)
	assert(bulk_order.total == 32400)
	assert(bulk_order.unit_price == 1080)
	assert(bulk_order.months_left == 5)
	assert(bulk_order.due_months == 2)
	assert(bulk_order.reliability == old_reliability + 5)
	assert(bulk_order.negotiation_used and bulk_order.bulk)
	assert(bulk_order.negotiated == "bulk")
	assert(not bulk.bulk_contract("SO1").ok)
	assert(not bulk.negotiate_order("SO1").ok)
	bulk.create_order("批量测试系统", "P1", "own", 10, 1200)
	assert(not bulk.bulk_contract("SO2").ok)
	bulk.state.products[0].inventory = 100
	assert(bulk.deliver_order("SO1").ok)
	assert(bulk.state.total_revenue == 32400)
	assert(bulk.state.products[0].inventory == 70)
	assert(bulk.bulk_contract("SO2").ok)

	var agency = Sim.new()
	agency.new_game()
	agency.state.agency = {"signed": true, "inventory": 100, "sold": 0, "revenue": 0}
	agency.create_order("学习微机", "agency", "agency", 10, 680)
	assert(not agency.bulk_contract("SO1").ok)
	agency.create_order("学习微机", "agency", "agency", 10, 680)
	agency.state.orders[0].status = "delivered"
	assert(not agency.negotiate_order("SO2").ok)

	var small = Sim.new()
	small.new_game()
	assert(small.start_research("software").ok)
	small.state.research.progress = 100
	assert(small.release_product("小单测试系统").ok)
	small.create_order("小单测试系统", "P1", "own", 4, 1200)
	assert(not small.bulk_contract("SO1").ok)

	var legacy = Sim.new()
	legacy.new_game()
	legacy.create_order("旧版订单", "legacy", "own", 8, 500)
	for key in ["unit_price", "negotiation_used", "negotiated", "bulk"]:
		legacy.state.orders[0].erase(key)
	legacy.migrate_state()
	assert(legacy.state.orders[0].unit_price == 500)
	assert(not legacy.state.orders[0].negotiation_used)
	assert(legacy.state.orders[0].negotiated == "")
	assert(not legacy.state.orders[0].bulk)

	print("NEGOTIATION PASS · accepted premium / rejection / pricing chance / single use / revenue / bulk conversion / delivery / open limit / restrictions / migration")
	quit(0)
