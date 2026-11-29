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
	game.sim.create_order("星河汉字系统", "P1", "own", 12, 1200)
	game.sim.create_order("星河汉字系统", "P1", "own", 12, 1200)
	game.current_tab = 3
	game.render()
	game.scroll.scroll_vertical = 650
	await get_tree().process_frame
	game.scroll.scroll_vertical = 10000
	await get_tree().process_frame
	var order: Dictionary = game.sim.state.orders[0]
	var chance: float = game.sim.negotiation_info(order).chance
	var accepted_seed := 1
	for candidate in range(1, 500):
		game.sim.rng.seed = candidate
		var roll: float = game.sim.rng.randf()
		if roll < chance:
			accepted_seed = candidate
			break
	game.sim.rng.seed = accepted_seed
	game._on_action("negotiate", "SO2")
	game.dialog.hide()
	game._on_action("bulk", "SO1")
	game.dialog.hide()
	game.scroll.scroll_vertical = 10000
	await get_tree().process_frame
	await get_tree().process_frame
