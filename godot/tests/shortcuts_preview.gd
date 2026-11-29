extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_window.hide()
	game.sim.start_company("星河测试科技", "YQ")
	game.sim.state.settings.auto_save = false
	game.current_tab = 0
	game.render()
	game._focus_first_action()
	await get_tree().process_frame
	await get_tree().process_frame
	var event := InputEventKey.new()
	event.keycode = KEY_F1
	event.pressed = true
	game._unhandled_key_input(event)
	await get_tree().process_frame
	await get_tree().process_frame
