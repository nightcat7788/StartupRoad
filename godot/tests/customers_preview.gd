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
	game.sim.state.products[0].inventory = 100
	var customer := "京华培训学校"
	for order_index in range(2):
		game.sim.create_order("星河汉字系统", "P1", "own", 10, 1200, customer)
		var order: Dictionary = game.sim.state.orders[0]
		order.due_months = 0
		assert(game.sim.deliver_order(order.id).ok)
	game.current_tab = 3
	game.render()
	game.scroll.scroll_vertical = 650
	await get_tree().process_frame
	game.scroll.scroll_vertical = 10000
	await get_tree().process_frame
	game._on_action("renew", customer)
	game.dialog.hide()
	game.scroll.scroll_vertical = 10000
	await get_tree().process_frame
	game.scroll.scroll_vertical = 10000
	await get_tree().process_frame
