extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_window.hide()
	game.sim.start_company("星河测试科技", "YQ")
	game.sim.state.settings.auto_save = false
	game.current_tab = 4
	game.render()
	game.scroll.scroll_vertical = 0
	await get_tree().process_frame
	await get_tree().process_frame
	game._on_action("hire_role", "sales")
	game.dialog.hide()
	game._on_action("department", "engineering:-1")
	game.dialog.hide()
	game._on_action("department", "production:1")
	game.dialog.hide()
	game.scroll.scroll_vertical = 0
	await get_tree().process_frame
	await get_tree().process_frame
