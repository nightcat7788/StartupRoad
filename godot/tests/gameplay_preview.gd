extends Control

const MainScene = preload("res://scenes/main.tscn")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.dialog.hide()
	game.start_window.hide()
	game.sim.start_research("hardware")
	game.sim.state.research.progress = 100
	game.sim.release_product()
	game.sim.state.products[0].age_months = 30
	game.sim.state.products[0].inventory = 46
	game.sim.state.products[0].sold = 328
	game.current_tab = 2
	game.render()
	game.scroll.set_deferred("scroll_vertical", 10000)
	await get_tree().process_frame
	await get_tree().process_frame
	game.sim.state.npc_pressure = {"months": 2, "factor": 0.88, "source": "星河电子新品"}
	game.sim.state.total_projects = 5
	game.sim.state.orders_completed = 10
	game.sim.state.cash = game.sim.monthly_cost() - 1000
	game.sim.create_order("月结风险订单", "agency", "agency", 5, 680, "风险预览客户")
	game.sim.state.orders[0].months_left = 1
	game.sim.state.auto_run_stats = {"months": 6, "cashDelta": 120000, "revenue": 180000, "orders": 24}
	game.sim.state.last_automation = {"date": "1984 年 01 月", "delivered": 12, "productionRuns": 4, "restocks": 3, "spent": 96000, "skipped": 1}
	game.sim.state.last_maintenance = {"date": "1984 年 01 月", "audits": 5, "renewals": 8, "spent": 20000, "skippedAudits": 1}
	game.current_tab = 0
	game.render()
	game.scroll.set_deferred("scroll_vertical", 1300)
