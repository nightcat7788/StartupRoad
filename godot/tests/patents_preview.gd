extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_window.hide()
	game.sim.start_company("星河测试科技", "YQ")
	game.sim.state.settings.auto_save = false
	game.current_tab = 2
	game.render()
	game.scroll.scroll_vertical = 0
	await get_tree().process_frame
	await get_tree().process_frame
	game._on_action("specialty", "quality")
	game.dialog.hide()
	for product_name in ["品质一代", "品质二代"]:
		assert(game.sim.start_research("software").ok)
		game.sim.state.research.progress = 100
		assert(game.sim.release_product(product_name).ok)
	game.render()
	game.scroll.scroll_vertical = 0
	await get_tree().process_frame
	await get_tree().process_frame
