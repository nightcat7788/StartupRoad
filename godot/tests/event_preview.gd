extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.dialog.hide()
	game.start_window.hide()
	game.sim.state.months = 6
	game.sim.state.next_business_event_month = 6
	game.sim.check_business_event()
	game.render()
