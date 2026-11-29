extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_window.hide()
	game.sim.start_company("星河测试科技", "YQ")
	game.sim.state.settings.auto_save = false
	assert(game.sim.start_research("software").ok)
	game.sim.state.research.progress = 100
	assert(game.sim.release_product("星河汉字系统").ok)
	var product: Dictionary = game.sim.state.products[0]
	product.quality = 40
	product.sold = 50
	product.inventory = 100
	game.current_tab = 2
	game.render()
	game.scroll.scroll_vertical = 650
	await get_tree().process_frame
	game.scroll.scroll_vertical = 10000
	await get_tree().process_frame
	var risk: float = game.sim.quality_control_info(product).risk
	var incident_seed := 1
	for candidate in range(1, 500):
		game.sim.rng.seed = candidate
		var roll: float = game.sim.rng.randf()
		if roll < risk:
			incident_seed = candidate
			break
	game.sim.rng.seed = incident_seed
	var summary: Array[String] = []
	game.sim.settle_quality_control(summary)
	game.render()
	game.scroll.scroll_vertical = 10000
	await get_tree().process_frame
	game.scroll.scroll_vertical = 10000
	await get_tree().process_frame
