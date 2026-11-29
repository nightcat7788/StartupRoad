extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_window.hide()
	game.sim.start_company("星河测试科技", "YQ")
	game.sim.buy_property("shop")
	game.sim.borrow_loan("growth")
	game.sim.state.loan.arrears = 4500
	game.sim.state.agency = {"signed": true, "inventory": 1000, "sold": 0, "revenue": 0}
	game.sim.create_order("学习微机", "agency", "agency", 2, 1000)
	game.sim.state.orders[0].due_months = 1
	game.sim.state.orders[0].reliability = 70
	game.sim.deliver_order("SO1")
	game.current_tab = 6
	game.render()
