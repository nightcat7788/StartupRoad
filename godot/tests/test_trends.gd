extends SceneTree

const Sim = preload("res://scripts/simulation.gd")
const TrendChart = preload("res://scripts/trend_chart.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 5.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Trend test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var sim = Sim.new()
	sim.new_game()
	assert(sim.state.metrics_history.size() == 1)
	var initial: Dictionary = sim.state.metrics_history[0]
	assert(initial.label == "1984 年 01 月")
	assert(initial.cash == 1000000)
	assert(initial.revenue == 0)
	assert(initial.orders == 0)
	assert(initial.net == 0)
	assert(sim.start_project("repair").ok)
	assert(sim.advance_month().ok)
	assert(sim.advance_month().ok)
	assert(sim.state.metrics_history.size() == 3)
	assert(sim.state.total_projects == 1)
	var latest: Dictionary = sim.state.metrics_history[-1]
	assert(latest.cash == sim.state.cash)
	assert(latest.revenue == sim.state.total_revenue)
	assert(latest.orders == sim.state.orders_completed)
	assert(latest.net == sim.state.last_net)
	assert(sim.start_research("software").ok)
	sim.state.research.progress = 100
	assert(sim.release_product("趋势测试系统").ok)
	assert(sim.produce_product("P1").ok)
	assert(sim.advance_month().ok)
	assert(sim.state.metrics_history.size() == 4)
	var delivered_before: int = sim.state.metrics_history[-1].orders
	var order_id: String = sim.state.orders[0].id
	sim.state.orders[0].due_months = 0
	assert(sim.deliver_order(order_id).ok)
	assert(sim.state.metrics_history[-1].orders == delivered_before)
	assert(sim.advance_month().ok)
	assert(sim.state.metrics_history.size() == 5)
	latest = sim.state.metrics_history[-1]
	assert(latest.orders == sim.state.orders_completed)
	assert(latest.revenue == sim.state.total_revenue)
	assert(latest.cash == sim.state.cash)

	var capped = Sim.new()
	capped.new_game()
	for index in range(50):
		capped.state.months = index
		capped.state.cash = index * 100
		capped.record_metrics_snapshot()
	assert(capped.state.metrics_history.size() == 36)
	assert(capped.state.metrics_history[0].cash == 1400)
	assert(capped.state.metrics_history[-1].cash == 4900)

	var legacy = Sim.new()
	legacy.new_game()
	legacy.state.cash = 123456
	legacy.state.total_revenue = 654321
	legacy.state.orders_completed = 7
	legacy.state.erase("metrics_history")
	legacy.migrate_state()
	assert(legacy.state.metrics_history.size() == 1)
	assert(legacy.state.metrics_history[0].cash == 123456)
	assert(legacy.state.metrics_history[0].revenue == 654321)
	assert(legacy.state.metrics_history[0].orders == 7)

	legacy.state.metrics_history = [
		{"label": "1984 年 01 月", "cash": 1000000, "revenue": 0, "orders": 0, "net": 0},
		{"label": "1984 年 02 月", "cash": 1010000, "revenue": 10000, "orders": 1, "net": 5000},
		{"label": "1984 年 12 月", "cash": 1050000, "revenue": 50000, "orders": 4, "net": -2000},
		{"label": "1985 年 01 月", "cash": 1060000, "revenue": 60000, "orders": 5, "net": 8000},
		{"label": "1985 年 12 月", "cash": 1100000, "revenue": 120000, "orders": 9, "net": 4000}
	]
	var annual: Array[Dictionary] = legacy.annual_metrics()
	assert(annual.size() == 2)
	assert(annual[0].year == 1984)
	assert(annual[0].revenue == 50000)
	assert(annual[0].orders == 4)
	assert(annual[0].net == 3000)
	assert(annual[0].cash == 1050000)
	assert(annual[1].year == 1985)
	assert(annual[1].revenue == 70000)
	assert(annual[1].orders == 5)
	assert(annual[1].net == 12000)
	assert(annual[1].cash == 1100000)

	var chart = TrendChart.new()
	chart.money_format = true
	assert(chart._format_value(1000000) == "¥1,000,000")
	assert(chart._format_axis(1000000) == "¥1.0M")
	assert(chart._format_axis(2500) == "¥3k")
	chart.money_format = false
	assert(chart._format_value(-1234) == "-1,234")
	chart.size = Vector2(500, 190)
	var chart_points: Array[float] = [0.0, 10.0, 20.0]
	var chart_labels: Array[String] = ["一月", "二月", "三月"]
	chart.points = chart_points
	chart.labels = chart_labels
	var plot: Rect2 = chart._plot_rect()
	assert(chart.index_at_position(Vector2(plot.position.x, 50)) == 0)
	assert(chart.index_at_position(Vector2(plot.position.x + plot.size.x * 0.5, 50)) == 1)
	assert(chart.index_at_position(Vector2(plot.end.x, 50)) == 2)
	assert(chart.index_at_position(Vector2(0, 50)) == -1)
	assert(chart.index_at_position(Vector2(plot.position.x, 0)) == -1)
	chart.hover_index = chart.index_at_position(Vector2(plot.position.x + plot.size.x * 0.5, 50))
	assert(chart.hover_index == 1)
	chart.free()

	print("TREND PASS · snapshots / 36-point cap / annual deltas / legacy years / chart formatting / hover hit testing")
	quit(0)
