extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_window.hide()
	game.sim.start_company("星河测试科技", "YQ", "hard", "merchant")
	game.sim.state.months = 60
	game.sim.state.total_projects = 12
	game.sim.state.total_revenue = 10000000
	game.sim.state.orders_completed = 300
	game.sim.state.staff = 6
	game.sim.state.competition_actions = 1
	game.sim.buy_property("shop")
	game.sim.update_achievements()
	for id in ["first_project", "orders_10", "revenue_1m", "staff_6", "property_owner", "merchant_network", "hard_survivor"]:
		game.sim.claim_achievement(id)
	game.sim.career_archive_file = "res://artifacts/career-preview-v3.3.json"
	game.sim.record_career_archive("active")
	game.sim.state.strategy = "balanced"
	game.sim.state.total_projects = 5
	game.sim.state.retired_products = [{"id": "PREVIEW-BALANCED"}]
	game.sim.state.orders_completed = 10
	game.sim.update_achievements()
	game.current_tab = 7
	game.render()
	await get_tree().process_frame
	game.scroll.scroll_vertical = 1250
	await get_tree().process_frame
	game.scroll.scroll_vertical = 2200
	await get_tree().process_frame
	game.scroll.scroll_vertical = 2200
	DirAccess.remove_absolute(game.sim.career_archive_file)
