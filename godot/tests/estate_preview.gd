extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.dialog.hide()
	game.sim.upgrade_office()
	game.sim.buy_property("shop")
	game.sim.buy_property("office_floor")
	game.sim.state.properties[0].months = 18
	game.sim.state.properties[0].condition = 72
	game.sim.state.properties[0].value = 194000
	game.current_tab = 5
	game.render()
	await get_tree().process_frame
	await get_tree().process_frame
	game.scroll.set_deferred("scroll_vertical", 10000)
