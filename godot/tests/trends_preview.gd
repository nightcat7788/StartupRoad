extends Control

const MainScene = preload("res://scenes/main.tscn")
const TrendChart = preload("res://scripts/trend_chart.gd")

func _ready() -> void:
	var game = MainScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_window.hide()
	game.sim.start_company("星河测试科技", "YQ")
	game.sim.state.settings.auto_save = false
	game.sim.state.metrics_history.clear()
	for index in range(24):
		var year: int = 1984 + int(index / 12)
		var month: int = index % 12 + 1
		game.sim.state.metrics_history.append({
			"label": "%d 年 %02d 月" % [year, month], "year": year, "month": month,
			"cash": 1000000 + index * 35000 - (index % 4) * 20000,
			"revenue": index * index * 3500,
			"orders": int(index * 1.5),
			"net": (index % 5 - 2) * 12000 + index * 2000
		})
	var latest: Dictionary = game.sim.state.metrics_history[-1]
	game.sim.state.months = 23
	game.sim.state.year = 1985
	game.sim.state.month = 12
	game.sim.state.cash = latest.cash
	game.sim.state.total_revenue = latest.revenue
	game.sim.state.orders_completed = latest.orders
	game.sim.state.last_net = latest.net
	game.sim.state.business_event_history = [
		{"date": "1985 年 12 月", "year": 1985, "month": 12, "id": "quality_crisis", "title": "售后投诉集中爆发", "choice": "recall", "choice_name": "执行全面召回", "recalls": 2},
		{"date": "1985 年 07 月", "year": 1985, "month": 7, "id": "customer_data", "title": "客户数据意外丢失", "choice": "compensate", "choice_name": "赔偿并全面复盘", "recalls": 0},
		{"date": "1984 年 07 月", "year": 1984, "month": 7, "id": "supplier_shortage", "title": "核心配件断供", "choice": "substitute", "choice_name": "验证兼容替代", "recalls": 0}
	]
	game.current_tab = 7
	game.render()
	var charts: Array = []
	_collect_charts(game, charts)
	if not charts.is_empty():
		charts[0].hover_index = 23
		charts[0].queue_redraw()
	game.scroll.scroll_vertical = 0
	await get_tree().process_frame
	game.scroll.scroll_vertical = 250
	await get_tree().process_frame
	game.scroll.scroll_vertical = 700
	await get_tree().process_frame
	game.scroll.scroll_vertical = 700
	await get_tree().process_frame

func _collect_charts(node: Node, output: Array) -> void:
	if node.get_script() == TrendChart:
		output.append(node)
	for child in node.get_children():
		_collect_charts(child, output)
