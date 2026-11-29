extends SceneTree

const Sim = preload("res://scripts/simulation.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 5.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Patent test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var quality = Sim.new()
	quality.new_game()
	assert(quality.state.specialty == "balanced")
	assert(quality.state.patents.is_empty())
	assert(quality.patent_demand_factor("software") == 1.0)
	assert(not quality.choose_specialty("balanced").ok)
	assert(quality.choose_specialty("quality").ok)
	assert(quality.state.specialty_year == 1984)
	assert(not quality.choose_specialty("agile").ok)
	assert(not quality.choose_specialty("invalid").ok)
	assert(quality.start_research("software").ok)
	quality.state.research.progress = 100
	assert(quality.release_product("品质一代").ok)
	assert(quality.state.products[0].quality == 78)
	assert(quality.patent_level("software") == 1)
	assert(quality.patent_quality_bonus("software") == 4)
	assert(is_equal_approx(quality.patent_demand_factor("software"), 1.04))
	assert(quality.start_research("software").ok)
	quality.state.research.progress = 100
	assert(quality.release_product("品质二代").ok)
	assert(quality.state.products[1].quality == 82)
	assert(quality.patent_level("software") == 2)
	assert(quality.patent_quality_bonus("software") == 8)
	assert(is_equal_approx(quality.patent_demand_factor("software"), 1.08))
	quality.state.year = 1985
	assert(quality.choose_specialty("agile").ok)
	assert(quality.patent_level("software") == 2)
	assert(quality.patent_quality_bonus("software") == 4)

	var agile = Sim.new()
	agile.new_game()
	assert(agile.choose_specialty("agile").ok)
	assert(agile.start_research("software").ok)
	assert(agile.advance_month().ok)
	assert(agile.state.research.progress == 23)

	var market = Sim.new()
	market.new_game()
	assert(market.choose_specialty("market").ok)
	assert(market.start_research("software").ok)
	market.state.research.progress = 100
	assert(market.release_product("市场产品").ok)
	assert(market.state.awareness == 24)
	assert(market.state.products[0].quality == 72)
	assert(is_equal_approx(market.patent_demand_factor("software"), 1.06))
	market.state.patents["software"] = 20
	assert(market.patent_demand_factor("software") == 1.3)
	assert(market.patent_quality_bonus("software") == 40)
	market.state.ability = 100
	assert(market.start_research("software").ok)
	market.state.research.progress = 100
	assert(market.release_product("品质上限产品").ok)
	assert(market.state.products[1].quality == 100)

	var low = Sim.new()
	var high = Sim.new()
	for demand_sim in [low, high]:
		demand_sim.new_game()
		assert(demand_sim.start_research("software").ok)
		demand_sim.state.research.progress = 100
		assert(demand_sim.release_product("专利需求系统").ok)
		demand_sim.rng.seed = 42
	low.state.patents["software"] = 0
	high.state.patents["software"] = 10
	assert(high.patent_demand_factor("software") == 1.3)
	var summaries: Array[String] = []
	low.generate_orders(summaries)
	high.generate_orders(summaries)
	assert(high.state.orders[0].qty > low.state.orders[0].qty)

	var legacy = Sim.new()
	legacy.new_game()
	for key in ["patents", "specialty", "specialty_year"]:
		legacy.state.erase(key)
	legacy.migrate_state()
	assert(legacy.state.patents.is_empty())
	assert(legacy.state.specialty == "balanced")
	assert(legacy.state.specialty_year == 0)

	print("PATENT PASS · release quality / patent growth / demand and cap / agile / market / yearly specialty / quality clamp / migration")
	quit(0)
