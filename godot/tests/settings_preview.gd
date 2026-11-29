extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_window.hide()
	game.sim.start_company("星河测试科技", "YQ")
	game.current_slot = 2
	game.current_tab = 7
	game.render()
	game.scroll.scroll_vertical = 650
	await get_tree().process_frame
	game.scroll.scroll_vertical = 800
	await get_tree().process_frame
