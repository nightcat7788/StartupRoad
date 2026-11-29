extends SceneTree

const MainScene = preload("res://scenes/main.tscn")

func _init() -> void:
	call_deferred("_run")

func _find_button(node: Node, text: String, prefix: bool = false) -> Button:
	if node is Button:
		var matched: bool = node.text.begins_with(text) if prefix else node.text == text
		if matched:
			return node
	for child in node.get_children():
		var found := _find_button(child, text, prefix)
		if found != null:
			return found
	return null

func _find_label(node: Node, text: String, prefix: bool = false) -> Label:
	if node is Label:
		var matched: bool = node.text.begins_with(text) if prefix else node.text == text
		if matched:
			return node
	for child in node.get_children():
		var found := _find_label(child, text, prefix)
		if found != null:
			return found
	return null

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 15.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Usability test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	assert(game.difficulty_option.item_count == 3)
	assert(game.strategy_option.item_count == 6)
	var locked_advanced := 0
	for index in range(game.strategy_option.item_count):
		if String(game.strategy_option.get_item_metadata(index)) in ["capital", "incubator", "franchise"]:
			assert(game.strategy_option.is_item_disabled(index))
			locked_advanced += 1
	assert(locked_advanced == 3)
	game._select_start_option(game.difficulty_option, "hard")
	game._select_start_option(game.strategy_option, "merchant")
	game._update_start_mode_detail()
	assert(String(game.difficulty_option.get_selected_metadata()) == "hard")
	assert(String(game.strategy_option.get_selected_metadata()) == "merchant")
	assert(game.start_mode_detail.text.contains("¥800,000"))
	assert(game.start_mode_detail.text.contains("市场先行"))
	game.start_window.hide()
	game.sim.state.settings.auto_save = false
	assert(game.tab_buttons.size() == 8)
	assert(game.save_button.icon != null)
	assert(game.advance_button.icon != null)
	for index in range(game.tab_buttons.size()):
		assert(game.tab_buttons[index].icon != null)
		assert(game.tab_buttons[index].custom_minimum_size.y >= 74)
		assert(game.tab_buttons[index].tooltip_text.contains("Ctrl +"))
	game.tab_buttons[2].pressed.emit()
	assert(game.current_tab == 2)
	game.tab_buttons[0].pressed.emit()
	assert(game.current_tab == 0)
	await process_frame
	var world = game.content.find_child("GameWorld", true, false)
	assert(world != null)
	assert(world.projection_mode == "isometric_2_5d")
	assert(world.hotspots.size() == 5)
	assert(world.artwork.size() == 4)
	await game.get_tree().process_frame
	assert(world.worker_positions.size() == 2)
	var initial_worker_positions: Array[Vector2] = world.worker_positions.duplicate()
	await game.get_tree().create_timer(0.12).timeout
	assert(world.worker_positions[0] != initial_worker_positions[0])
	var facility_click := InputEventMouseButton.new()
	facility_click.button_index = MOUSE_BUTTON_LEFT
	facility_click.pressed = true
	facility_click.position = Vector2(180, 210)
	world._gui_input(facility_click)
	assert(game.current_tab == 2)
	game.current_tab = 0
	game.render()
	await process_frame
	assert(_find_label(game.content, "科技工坊 · 实时经营场景", true) != null)
	assert(_find_label(game.content, "当前路线 · 稳健起步") != null)
	assert(_find_label(game.content, "第 1 季度挑战 · 交付冲刺") != null)
	assert(_find_label(game.content, "挑战等级 Lv.1 · 目标系数 ×1.00 · 奖励系数 ×1.00") != null)
	assert(_find_label(game.content, "季度战绩 · 暂无已结算季度 · 当前连胜 0 · 最佳 0") != null)
	assert(_find_label(game.content, "连续完成 2 个季度开始获得连胜奖金 · 单次连胜奖金上限 ¥10,000") != null)
	assert(_find_label(game.content, "季度复盘 · 等待首次结算 · 首个季度结束后生成复盘。") != null)
	assert(_find_label(game.content, "季度推荐 · 研发突破", true) != null)
	assert(_find_button(game.content, "采用推荐 · 研发突破") != null)
	assert(_find_label(game.content, "推荐效果 · 尚无季度结果") != null)
	assert(_find_label(game.content, "季度对手 · 玩家 0 分 · 最强 远东电脑 91 分 · 当前第 4/4") != null)
	assert(_find_label(game.content, "年度联赛 · 1984 · 已赛 0/4 · 玩家 0 分 · 当前第 1/4") != null)
	assert(_find_label(game.content, "联赛积分 · 第 1 · 新中关村科技 · 0 分") != null)
	assert(_find_label(game.content, "对手评分 · 星河电子 · 70 分 · 技术 68") != null)
	assert(_find_label(game.content, "对手强度 · 星河电子 · 满 4 轮后动态调整 · 近 0 季胜率 0%") != null)
	assert(_find_label(game.content, "对手强度 · 远东电脑 · 满 4 轮后动态调整 · 近 0 季胜率 0%") != null)
	assert(_find_label(game.content, "对手行动 · 远东电脑 · 技术突破 · 技术攻坚 · +4 分") != null)
	assert(_find_label(game.content, "对手行动 · 星河电子 · 渠道扩张 · 渠道铺货 · +2 分") != null)
	assert(_find_label(game.content, "强度规则 · 每位对手独立统计 · 满 4 季按胜率 ±10 分") != null)
	assert(_find_label(game.content, "强度预告 · 远东电脑 · 当前 +0 · 预计下季 +0 · 预计交锋 1 轮") != null)
	assert(_find_label(game.content, "应对策略 · 追赶远东电脑 · 当前需要再缩小 92 分差距；再交付 2 笔订单。按当前结果，对方下季强度 +0。", true) != null)
	assert(_find_button(game.content, "前往市场订单") != null)
	game._on_action("goto", "market")
	assert(game.current_tab == 3)
	game.current_tab = 0
	game.render()
	await process_frame
	assert(_find_button(game.content, "克制最强 · 技术路线反制 · ¥5,000") != null)
	assert(_find_button(game.content, "节约克制 · ¥3,000 · 抵消 2/4 分") != null)
	var overdrive_button: Button = _find_button(game.content, "强攻克制 · ¥7,500 · 额外 -2 分")
	assert(overdrive_button != null and overdrive_button.disabled)
	assert(overdrive_button.tooltip_text.contains("成功克制 1 次"))
	assert(_find_label(game.content, "克制预算 · 稳妥支付后 ¥995,000 · 固定支出安全 · 保底固定支出 ¥3,640") != null)
	assert(_find_label(game.content, "克制推荐 · 稳妥反制 · ¥5,000 · 现金安全，完整抵消行动加成且无额外风险") != null)
	assert(_find_button(game.content, "采用推荐 · 稳妥反制") != null)
	var before_counter_cash: int = game.sim.state.cash
	var recommended_plan := String(game.sim.quarterly_counter_recommendation().planId)
	game._on_action("quarterly_counter", "yuandong:" + recommended_plan)
	await process_frame
	assert(game.sim.state.cash == before_counter_cash - 5000)
	assert(_find_label(game.content, "对手行动 · 远东电脑 · 技术突破 · 技术攻坚 · +4 分 · 已克制") != null)
	assert(_find_label(game.content, "本季克制 · 远东电脑 · 技术路线反制 · 稳妥反制 · 修正 4 分") != null)
	assert(_find_button(game.content, "克制最强 · 技术路线反制 · ¥5,000") == null)
	assert(_find_label(game.content, "季度对手 · 玩家 0 分 · 最强 远东电脑 87 分 · 当前第 4/4") != null)
	assert(_find_label(game.content, "克制战绩 · 暂无记录 · 克制当季最强并获胜可解锁专属成就") != null)
	assert(_find_label(game.content, "比拼战绩 · 近 0 季胜 0 · 胜率 0% · 获胜奖励 ¥3,000＋品牌 2") != null)
	assert(_find_label(game.content, "每三个月自动结算；失败无额外惩罚") != null)
	assert(_find_label(game.content, "经营健康度 · 稳健 96/100") != null)
	assert(_find_label(game.content, "健康度环比 · 首次记录，月结后显示环比") != null)
	assert(_find_label(game.content, "主要扣分 · 团队士气 -4") != null)
	assert(_find_label(game.content, "环比归因 · 等待首次月结") != null)
	assert(_find_label(game.content, "方案预览 · 组织团队培训", true) != null)
	assert(_find_label(game.content, "预计健康度 · 96 → 97（+1）", true) != null)
	var comparison_label := _find_label(game.content, "预计健康度 · 96 → 97（+1）", true)
	assert(comparison_label.text.contains("现金 ¥-3,400"))
	assert(comparison_label.text.contains("资金成本 ¥3,400"))
	var health_action: Button = _find_button(game.content, "执行方案 · 组织团队培训")
	assert(health_action != null)
	assert(not health_action.disabled)
	assert(_find_button(game.content, "查看相关页面") != null)
	var initial_health_chart = game.content.find_child("HealthTrendChart", true, false)
	assert(initial_health_chart != null)
	assert(initial_health_chart.points.size() == 1)
	assert(initial_health_chart.title == "近 12 个月健康度趋势")
	var selected_quarter: Button = _find_button(game.content, "当前 · 交付冲刺")
	assert(selected_quarter != null and selected_quarter.disabled)
	assert(_find_button(game.content, "选择 · 研发突破") != null)
	assert(_find_button(game.content, "选择 · 现金积累") != null)
	game._on_action("quarterly_select", "research")
	await process_frame
	assert(game.sim.state.quarterly_active.id == "research")
	assert(_find_label(game.content, "第 1 季度挑战 · 研发突破") != null)
	game.dialog.hide()
	game._on_action("quarterly_select", "delivery")
	game.dialog.hide()
	assert(game.sim.state.quarterly_active.id == "delivery")
	var initial_route_action: Dictionary = game.sim.route_challenge_action()
	assert(initial_route_action.target == "projects")
	game._on_action("goto", initial_route_action.target)
	assert(game.current_tab == 1)
	game.current_tab = 0
	game.render()
	await process_frame
	game.sim.state.total_projects = 5
	game.sim.state.retired_products = [{"id": "NOTICE-BALANCED"}]
	game.sim.state.orders_completed = 9
	game.sim.state.agency.inventory = 10
	game.sim.create_order("路线完成通知订单", "agency", "agency", 1, 100, "路线通知客户")
	var route_order_id: String = game.sim.state.orders[0].id
	game._on_action("deliver", route_order_id)
	assert(game.sim.state.orders_completed == 10)
	assert(game.dialog.visible)
	assert(game.dialog.title == "路线挑战完成 · 稳健起步")
	assert(game.dialog.dialog_text.contains("¥8,000"))
	game.dialog.hide()
	game.sim.state.retired_products.clear()
	var disabled: Button = game.make_button("不可用", "noop", "", false, false, "测试原因")
	assert(disabled.disabled)
	assert(disabled.tooltip_text == "测试原因")
	assert(disabled.focus_mode == Control.FOCUS_NONE)
	assert(disabled.mouse_default_cursor_shape == Control.CURSOR_FORBIDDEN)
	assert(disabled.get_theme_stylebox("disabled") != null)
	disabled.free()
	var enabled: Button = game.make_button("可用", "noop")
	assert(not enabled.disabled)
	assert(enabled.tooltip_text.is_empty())
	assert(enabled.focus_mode == Control.FOCUS_ALL)
	enabled.free()

	assert(game.sim.start_research("software").ok)
	game.sim.state.research.progress = 40
	game.current_tab = 2
	game.render()
	await process_frame
	var release: Button = _find_button(game.content, "命名并发布产品")
	assert(release != null and release.disabled)
	assert(release.tooltip_text.contains("40"))
	game.sim.state.research.progress = 100
	game.render()
	await process_frame
	release = _find_button(game.content, "命名并发布产品")
	assert(release != null and not release.disabled)
	assert(game.sim.release_product("可用性测试系统").ok)
	game.sim.state.cash = 0
	game.current_tab = 2
	game.render()
	await process_frame
	var produce: Button = _find_button(game.content, "安排生产", true)
	assert(produce != null and produce.disabled)
	assert(produce.tooltip_text.contains("备货资金不足"))
	assert(not game.sim.production_block_reason(game.sim.state.products[0]).is_empty())
	game.sim.state.cash = 1000000
	assert(game.sim.production_block_reason(game.sim.state.products[0]).is_empty())
	game.sim.state.products[0].inventory = 0
	game.sim.create_order("可用性测试系统", "P1", "own", 10, 1200)
	game.sim.state.cash = 0
	game.current_tab = 3
	game.render()
	await process_frame
	var deliver: Button = _find_button(game.content, "交付订单")
	assert(deliver != null and deliver.disabled)
	assert(deliver.tooltip_text.contains("10"))
	var lock: Button = _find_button(game.content, "锁价 6 月", true)
	assert(lock != null and lock.disabled)
	assert(lock.tooltip_text.contains("服务费"))
	game.sim.state.products[0].inventory = 100
	game.sim.state.cash = 1000000
	assert(game.sim.delivery_block_reason(game.sim.state.orders[0]).is_empty())
	game.render()
	await process_frame
	deliver = _find_button(game.content, "交付订单")
	assert(deliver != null and not deliver.disabled)

	game.sim.state.game_over = true
	game.render()
	assert(game.advance_button.disabled)
	assert(game.advance_button.tooltip_text.contains("本局已经结束"))
	game.sim.state.game_over = false
	game.render()
	assert(not game.advance_button.disabled)
	game.sim.state.next_business_event_month = game.sim.state.months
	game.sim.check_business_event()
	game.current_tab = 0
	game.shown_event_id = ""
	game.render()
	await process_frame
	assert(game.event_dialog.visible)
	assert(game.event_dialog.title.begins_with("商业事件"))
	assert(game.advance_button.disabled)
	assert(game.advance_button.tooltip_text.contains("经营事件"))
	game._on_event_choice("substitute")
	await process_frame
	assert(game.sim.state.pending_event.is_empty())
	assert(game.sim.state.business_event_history.size() == 1)
	assert(game.sim.state.business_event_history[0].choice == "substitute")
	game.dialog.hide()
	game.sim.state.strategy = "merchant"
	game.sim.career_archive_file = "res://artifacts/test_usability_career_archive.json"
	assert(game.sim.record_career_archive("active").ok)
	game.current_tab = 7
	game.render()
	await process_frame
	assert(_find_label(game.content, "商业事件复盘") != null)
	assert(_find_label(game.content, "1984 年 · 决策 1 起", true) != null)
	assert(_find_label(game.content, "1984 年 01 月 · 核心配件断供 · 选择", true) != null)
	assert(_find_label(game.content, "基础分 ", true) != null)
	assert(_find_label(game.content, "季度战绩趋势") != null)
	assert(_find_label(game.content, "尚无季度结算，首个季度完成后生成趋势。") != null)
	assert(_find_label(game.content, "推荐效果明细 · 暂无采纳记录") != null)
	assert(_find_label(game.content, "成就总览 ·", true) != null)
	assert(_find_label(game.content, "待领现金", true) != null)
	assert(_find_label(game.content, "渠道先锋 · 模式专属", true) != null)
	assert(_find_label(game.content, "路线挑战 · 市场先行") != null)
	assert(_find_label(game.content, "生涯档案") != null)
	assert(_find_label(game.content, "生涯声望 Lv.", true) != null)
	assert(_find_label(game.content, "下一周目传承：", true) != null)
	assert(_find_label(game.content, "季度传承 · 历史最佳连胜", true) != null)
	assert(_find_label(game.content, "比拼传承 · 历史最佳胜率", true) != null)
	assert(_find_label(game.content, "反制传承 · 历史最佳成功率", true) != null)
	assert(_find_label(game.content, "冠军传承 · 历史冠军", true) != null)
	assert(_find_label(game.content, "赞助传承 · 技术基金最佳履约", true) != null)
	assert(_find_label(game.content, "赞助评分 · 履约每次 40 分", true) != null)
	assert(_find_label(game.content, "赞助合作", true) != null)
	assert(_find_label(game.content, "跨代信任", true) != null)
	assert(_find_label(game.content, "新中关村科技 · 标准经营 · 市场先行", true) != null)
	DirAccess.remove_absolute(game.sim.career_archive_file)
	game.sim.state.strategy = "capital"
	game.sim.state.route_stats = {"loansBorrowed": 2, "loansRepaid": 2}
	game.render()
	await process_frame
	assert(_find_label(game.content, "路线挑战 · 资本运作") != null)
	assert(_find_label(game.content, "资本杠杆 · 模式专属", true) != null)
	game.sim.state.strategy = "balanced"
	game.sim.state.total_projects = 5
	game.sim.state.retired_products = [{"id": "UI-BALANCED"}]
	game.sim.state.orders_completed = 10
	game.render()
	await process_frame
	assert(_find_label(game.content, "主目标进度 5/5 · 自研产品 1/1 · 客户订单 10/10") != null)
	assert(_find_label(game.content, "稳健多元经营 · 模式专属", true) != null)
	game.current_tab = 0
	game.render()
	await process_frame
	assert(_find_label(game.content, "路线已完成，可在下方直接领取专属奖励。") != null)
	assert(_find_button(game.content, "领取路线奖励", true) != null)
	var route_cash: int = game.sim.state.cash
	game._on_action("claim_achievement", "balanced_diversified")
	await process_frame
	assert(game.sim.state.cash == route_cash + 8000)
	assert(game.sim.state.achievement_claims.has("balanced_diversified"))
	assert(_find_label(game.content, "路线奖励已领取：稳健多元经营") != null)
	assert(_find_button(game.content, "领取路线奖励", true) == null)
	assert(_find_button(game.content, "检查客户订单") != null)
	assert(_find_button(game.content, "查看挑战与成就") != null)
	game.dialog.hide()
	game.current_tab = 4
	game.render()
	await process_frame
	var assign: Button = _find_button(game.content, "调入")
	assert(assign != null and assign.disabled)
	assert(assign.tooltip_text.contains("待分配"))
	var remove_production: Button = _find_button(game.content, "调出")
	assert(remove_production != null)
	assert(_find_label(game.content, "月度部门预算") != null)
	assert(_find_label(game.content, "预算绩效复盘 · 首次月结后生成") != null)
	assert(_find_label(game.content, "研发预算 · ¥0／月 · 额外研发进度 +0") != null)
	assert(_find_label(game.content, "生产预算 · ¥0／月 · 额外降本 0%") != null)
	assert(_find_label(game.content, "销售预算 · ¥0／月 · 订单需求 +0%") != null)
	assert(_find_label(game.content, "维护预算 · ¥0／月 · 品控风险 ×1.00") != null)
	assert(_find_button(game.content, "调整为 ¥3,000") != null)
	for preset_name in ["稳健均衡", "研发优先", "扩产优先", "市场扩张"]:
		assert(_find_button(game.content, preset_name) != null)
	game._on_action("department_budget", "engineering:3000")
	await process_frame
	assert(game.sim.state.department_budgets.engineering == 3000)
	assert(game.sim.department_budget_total() == 3000)
	assert(_find_label(game.content, "研发预算 · ¥3,000／月 · 额外研发进度 +2") != null)
	game.dialog.hide()
	game._on_action("department_budget_preset", "research")
	await process_frame
	assert(game.sim.state.department_budget_preset == "research")
	assert(game.sim.department_budget_total() == 18000)
	assert(game.sim.state.department_budgets.engineering == 12000)
	assert(game.sim.state.department_budgets.sales == 0)
	game.dialog.hide()
	for role in ["engineering", "production", "maintenance"]:
		game._on_action("department_budget", role + ":0")
		game.dialog.hide()
	assert(game.sim.department_budget_total() == 0)
	assert(game.sim.state.department_budget_preset == "custom")
	game.current_tab = 0
	game.sim.state.cash = game.sim.monthly_cost() - 1
	game.render()
	await process_frame
	assert(_find_label(game.content, "月结前检查 · 1 项待处理") != null)
	assert(game.preview_label.text.contains("月结待办 1 项"))
	var risk_month: int = game.sim.state.months
	game._on_action("advance")
	assert(game.sim.state.months == risk_month)
	assert(game.risk_confirm.visible)
	assert(game.risk_confirm.dialog_text.contains("现金危机"))
	game._confirm_risky_advance()
	assert(game.sim.state.months == risk_month + 1)
	assert(not game.risk_confirm.visible)
	game.sim.set_setting("auto_advance", true)
	game._sync_auto_advance()
	var auto_month: int = game.sim.state.months
	assert(game.dialog.visible)
	game._on_auto_advance_timeout()
	assert(game.sim.state.months == auto_month)
	assert(game.sim.state.settings.auto_advance)
	game.dialog.hide()
	game._on_auto_advance_timeout()
	assert(game.sim.state.months == auto_month)
	assert(not game.sim.state.settings.auto_advance)
	assert(game.dialog.title == "自动月结已暂停")
	assert(game.auto_advance_timer.is_stopped())
	game.dialog.hide()
	game.sim.set_setting("cash_warnings", false)
	game.sim.set_setting("order_warnings", false)
	assert(game.sim.monthly_risk_checks().is_empty())
	game.sim.set_setting("auto_fulfill", true)
	game.sim.set_setting("auto_maintenance", true)
	game.sim.set_setting("auto_advance", true)
	assert(game.sim.set_auto_interval(1.0).ok)
	game._sync_auto_advance()
	assert(game.auto_advance_timer.wait_time == 1.0)
	var auto_cash_before: int = game.sim.state.cash
	game._on_auto_advance_timeout()
	assert(game.sim.state.months == auto_month + 1)
	assert(game.sim.state.auto_run_stats.months == 1)
	assert(game.sim.state.auto_run_stats.cashDelta == game.sim.state.cash - auto_cash_before)
	assert(not game.sim.state.last_automation.is_empty())
	assert(not game.sim.state.last_maintenance.is_empty())
	assert(game.preview_label.text.contains("1 秒"))
	game.dialog.hide()
	game.sim.state.pending_event = game.sim.Content.events()["street_1985"].duplicate(true)
	game.sim.state.pending_event["id"] = "street_1985"
	game.sim.state.pending_event["kind"] = "era"
	game.render()
	await process_frame
	assert(not game.sim.state.settings.auto_advance)
	assert(game.event_dialog.visible)
	assert(_find_label(game.content, "连续自动推进 · 1 个月") != null)
	assert(_find_label(game.content, "最近自动备货交付 ·", true) != null)
	assert(_find_button(game.content, "再次执行备货交付") != null)
	assert(_find_label(game.content, "自动化效率 ·", true) != null)
	assert(_find_label(game.content, "效率环比 ·", true) != null)
	var advanced_health_chart = game.content.find_child("HealthTrendChart", true, false)
	assert(advanced_health_chart != null)
	assert(advanced_health_chart.points.size() == game.sim.state.operating_history.size())
	assert(game.sim.health_trend().available)
	assert(_find_label(game.content, "健康度环比 ·", true) != null)
	assert(_find_label(game.content, "环比归因 ·", true) != null)
	assert(_find_label(game.content, "主要扣分 ·", true) != null)
	assert(_find_label(game.content, "最近自动维护 ·", true) != null)
	assert(_find_button(game.content, "再次执行自动维护") != null)
	game.current_tab = 4
	game.render()
	await process_frame
	assert(_find_label(game.content, "预算绩效复盘 ·", true) != null)
	assert(_find_label(game.content, "预算环比 ·", true) != null)
	var spend_chart = game.content.find_child("BudgetSpendTrendChart", true, false)
	var revenue_chart = game.content.find_child("BudgetRevenueTrendChart", true, false)
	assert(spend_chart != null and revenue_chart != null)
	assert(spend_chart.points.size() == game.sim.state.budget_performance_history.size())
	assert(revenue_chart.points.size() == game.sim.state.budget_performance_history.size())
	assert(spend_chart.money_format and revenue_chart.money_format)
	assert(spend_chart.title == "近 12 个月预算投入")
	assert(revenue_chart.title == "近 12 个月同期订单收入")
	assert(_find_label(game.content, "预设汇总 ·", true) != null)
	assert(_find_button(game.content, "导出绩效 JSON") != null)
	var performance_export := "res://artifacts/test_usability_budget_performance.json"
	game.event_dialog.hide()
	game.file_dialog_mode = "budget_performance"
	game._on_backup_file_selected(performance_export)
	assert(FileAccess.file_exists(performance_export))
	var performance_parser := JSON.new()
	assert(performance_parser.parse(FileAccess.get_file_as_string(performance_export)) == OK)
	assert(performance_parser.data.history.size() == game.sim.state.budget_performance_history.size())
	assert(performance_parser.data.presetSummary.size() == 4)
	DirAccess.remove_absolute(performance_export)
	game.dialog.hide()
	game.current_tab = 0
	game.render()
	await process_frame
	game.event_dialog.hide()
	game.sim.state.pending_event = {}
	game._on_action("automation_preset", "fast")
	assert(game.sim.state.automation_preset == "fast")
	assert(game.sim.state.settings.auto_advance)
	assert(game.sim.state.settings.auto_fulfill)
	assert(game.sim.state.settings.auto_maintenance)
	assert(game.sim.state.settings.auto_interval == 1.0)
	assert(game.preview_label.text.contains("快速自动"))
	game._on_action("automation_preset", "manual")
	assert(game.sim.state.automation_preset == "manual")
	assert(not game.sim.state.settings.auto_advance)
	assert(not game.sim.state.settings.auto_fulfill)
	assert(not game.sim.state.settings.auto_maintenance)
	assert(game.auto_advance_timer.is_stopped())
	game.dialog.hide()
	game.sim.record_automation_event("fulfill", "skip", "筛选测试订单", "测试跳过原因")
	game.current_tab = 7
	game.automation_kind_filter = "all"
	game.automation_reason_filter = ""
	game.render()
	await process_frame
	assert(_find_label(game.content, "自动化运行日志") != null)
	var expected_log: String = game.sim.date_label() + " · 备货交付 · 筛选测试订单 · 原因：测试跳过原因"
	assert(_find_label(game.content, expected_log) != null)
	assert(_find_label(game.content, "异常汇总 · 测试跳过原因 · 1 次", true) != null)
	assert(_find_button(game.content, "导出日志 JSON") != null)
	var log_export := "res://artifacts/test_usability_log_export.json"
	game.file_dialog_mode = "automation_log"
	game._on_backup_file_selected(log_export)
	assert(FileAccess.file_exists(log_export))
	DirAccess.remove_absolute(log_export)
	game.dialog.hide()
	game.automation_kind_filter = "system"
	game.automation_reason_filter = "测试跳过原因"
	game.render()
	await process_frame
	assert(_find_label(game.content, "没有符合当前筛选条件的自动化记录。") != null)
	game._on_action("automation_log_reset")
	assert(game.automation_kind_filter == "all")
	assert(game.automation_reason_filter.is_empty())
	game.dialog.hide()

	game.current_tab = 0
	game.sim.state.pending_event = {}
	game.event_dialog.hide()
	game.sim.state.months = 2
	game.sim.state.month = 3
	game.sim.start_quarterly_challenge()
	game.sim.state.settings.auto_fulfill = false
	game.sim.state.settings.auto_maintenance = false
	game.sim.set_setting("auto_advance", true)
	game._sync_auto_advance()
	game._on_auto_advance_timeout()
	assert(game.sim.state.months == 3)
	assert(not game.sim.state.settings.auto_advance)
	assert(game.auto_advance_timer.is_stopped())
	assert(game.resume_auto_after_quarter)
	assert(game.dialog.title == "新季度 · 请选择挑战")
	assert(game.dialog.dialog_text.contains("选择后会自动恢复推进"))
	assert(_find_button(game.content, "保持当前挑战并恢复自动月结") != null)
	var paused_quarter_id: String = game.sim.state.quarterly_active.id
	game.dialog.hide()
	game._on_action("quarterly_continue", paused_quarter_id)
	assert(game.sim.state.quarterly_active.id == paused_quarter_id)
	assert(game.sim.state.settings.auto_advance)
	assert(not game.auto_advance_timer.is_stopped())
	assert(not game.resume_auto_after_quarter)
	assert(game.dialog.dialog_text.contains("自动月结已恢复"))
	game._on_auto_advance_toggled(false)
	game.dialog.hide()

	game.sim.state.pending_event = {}
	game.sim.state.months = 5
	game.sim.state.month = 6
	game.sim.start_quarterly_challenge()
	game.sim.set_setting("auto_advance", true)
	game._sync_auto_advance()
	game._on_auto_advance_timeout()
	assert(game.sim.state.months == 6)
	assert(game.resume_auto_after_quarter)
	assert(not game.sim.state.settings.auto_advance)
	game.dialog.hide()
	game._on_action("quarterly_select", "cash")
	assert(game.sim.state.quarterly_active.id == "cash")
	assert(game.sim.state.settings.auto_advance)
	assert(not game.resume_auto_after_quarter)
	assert(game.sim.state.automation_log[0].action == "resume")
	game._on_auto_advance_toggled(false)
	game.dialog.hide()
	game.current_tab = 7
	game.render()
	await process_frame
	var completion_chart = game.content.find_child("QuarterlyCompletionTrendChart", true, false)
	var reward_chart = game.content.find_child("QuarterlyRewardTrendChart", true, false)
	assert(completion_chart != null and reward_chart != null)
	assert(completion_chart.points.size() == game.sim.state.quarterly_history.size())
	assert(reward_chart.points.size() == game.sim.state.quarterly_history.size())
	assert(completion_chart.labels[0] == "Q1")
	assert(reward_chart.labels[0] == "Q1")
	assert(reward_chart.money_format)
	assert(completion_chart.title == "季度完成状态（100＝达成）")
	assert(reward_chart.title == "季度总奖励（含连胜奖金）")
	var adoption_chart = game.content.find_child("QuarterlyAdoptionTrendChart", true, false)
	assert(adoption_chart != null)
	assert(adoption_chart.points.size() == game.sim.quarterly_recommendation_trend().size())
	assert(adoption_chart.labels[0] == "Q1")
	assert(adoption_chart.title == "推荐采纳状态（100＝采纳）")
	assert(_find_label(game.content, "推荐类型 ·", true) != null)
	var competition_chart = game.content.find_child("QuarterlyCompetitionTrendChart", true, false)
	assert(competition_chart != null)
	assert(competition_chart.points.size() == game.sim.quarterly_competition_trend().size())
	assert(competition_chart.labels[0] == "Q1")
	assert(competition_chart.title == "季度比拼分差（玩家－最强对手）")
	for rival in game.sim.state.rivals:
		var rival_id := String(rival.id)
		var strength_chart = game.content.find_child("QuarterlyRivalStrengthTrendChart_" + rival_id, true, false)
		assert(strength_chart != null)
		assert(strength_chart.points.size() == game.sim.quarterly_rival_strength_trend(rival_id).size())
		assert(strength_chart.labels[0] == "Q1")
		assert(strength_chart.title == "%s · 季度后强度修正（下一季生效）" % rival.name)
		var rival_forecast: Dictionary = game.sim.quarterly_rival_forecast(rival_id)
		var forecast_text := "下季预告 · %s · 当前 %+d · 预计 %+d · 预计胜率 %d%%" % [rival_forecast.name, rival_forecast.currentAdjustment, rival_forecast.nextAdjustment, rival_forecast.projectedWinRate]
		assert(_find_label(game.content, forecast_text) != null)
	assert(_find_label(game.content, "克制统计 · 执行 1 次 · 成功 0 · 成功率 0% · 成本 ¥5,000 · 奖励 ¥0 · 净收益 ¥-5,000") != null)
	var counter_chart = game.content.find_child("QuarterlyCounterSuccessTrendChart", true, false)
	assert(counter_chart != null)
	assert(counter_chart.points.size() == game.sim.quarterly_counter_trend().size())
	assert(counter_chart.labels[0] == "Q1")
	assert(counter_chart.points[0] == 0.0)
	assert(counter_chart.title == "克制累计成功率（最近 12 季）")
	assert(_find_label(game.content, "克制复盘 · 第 1 季 · 远东电脑 · 技术路线反制 · 稳妥反制 · 比拼未获胜 · 成本 ¥5,000 · 奖励 ¥0") != null)
	assert(_find_label(game.content, "初次反制 · 获得 1 次季度克制奖励 · 奖励 ¥5,000、声望 +2") != null)
	assert(_find_label(game.content, "精准反制 · 累计获得 3 次季度克制奖励且近 12 季克制成功率不低于 60% · 奖励 ¥12,000、声望 +2") != null)
	assert(_find_label(game.content, "赛季首冠 · 获得 1 次赛季冠军 · 奖励 ¥8,000、声望 +2") != null)
	assert(_find_label(game.content, "卫冕成功 · 赛季最佳连冠达到 2 · 奖励 ¥15,000、声望 +2") != null)

	game.current_tab = 0
	game.sim.state.months = 9
	game.sim.start_quarterly_challenge()
	game.render()
	await process_frame
	assert(_find_label(game.content, "赛季决赛 · 入围赛 · 对手阶段 +0 · 夺冠额外 ¥10,000＋品牌 5") != null)
	game.sim.state.months = 10
	game.render()
	await process_frame
	assert(_find_label(game.content, "赛季决赛 · 淘汰赛 · 对手阶段 +2 · 夺冠额外 ¥10,000＋品牌 5") != null)
	game.sim.state.months = 11
	game.render()
	await process_frame
	assert(_find_label(game.content, "赛季决赛 · 冠军战 · 对手阶段 +4 · 夺冠额外 ¥10,000＋品牌 5") != null)
	assert(_find_label(game.content, "年度总冠军 · 第 4 季夺冠且积分第一 · 额外 ¥20,000＋品牌 10") != null)
	assert(_find_label(game.content, "对手行动 · 远东电脑 · 技术突破 · 技术攻坚 · +4 分 · 赛季 +4") != null)
	assert(_find_label(game.content, "赛季战绩 · 暂无决赛 · 每 4 季举行一次") != null)
	assert(_find_label(game.content, "冠军预览 · 当前未达胜利线 · 夺冠总奖励 ¥13,000＋品牌 7") != null)
	assert(_find_button(game.content, "技术备战 · ¥6,000 · 赛季阶段压力 -2") != null)
	assert(_find_button(game.content, "品牌备战 · ¥4,000 · 冠军品牌奖励 +3") != null)
	assert(_find_button(game.content, "冠军奖励 · 现金扩张") != null)
	assert(_find_button(game.content, "冠军奖励 · 品牌跃升") != null)
	assert(_find_label(game.content, "备战推荐 · 技术备战 · ¥6,000 · 当前尚未获胜，降低 2 分阶段压力可直接改善比分") != null)
	assert(_find_button(game.content, "采用备战推荐 · 技术备战") != null)
	assert(_find_label(game.content, "路线对比 · 现金扩张 ¥13,000＋品牌 7 ｜ 品牌跃升 ¥8,000＋品牌 12") != null)
	assert(_find_button(game.content, "赞助 · 技术基金 · 签约 ¥8,000 · 尾款 ¥4,000 · 备战费用减半") != null)
	assert(_find_button(game.content, "赞助 · 媒体合约 · 签约 ¥5,000 · 尾款 ¥2,000 · 冠军品牌 +4") != null)
	assert(_find_label(game.content, "赞助推荐 · 技术基金 · 签约 ¥8,000 · 当前尚未获胜，技术基金可降低备战成本并提高尾款") != null)
	assert(_find_button(game.content, "采用赞助推荐 · 技术基金") != null)
	var sponsor_cash: int = game.sim.state.cash
	var recommended_sponsor := String(game.sim.season_sponsor_recommendation().id)
	game._on_action("season_sponsor", recommended_sponsor)
	await process_frame
	assert(game.sim.state.cash == sponsor_cash + 8000)
	assert(_find_label(game.content, "赛季赞助 · 技术基金 · 尾款 ¥4,000 · 备战折扣 50%") != null)
	assert(_find_label(game.content, "备战推荐 · 技术备战 · ¥3,000 · 当前尚未获胜，降低 2 分阶段压力可直接改善比分") != null)
	assert(_find_label(game.content, "路线对比 · 现金扩张 ¥17,000＋品牌 7 ｜ 品牌跃升 ¥12,000＋品牌 12") != null)
	var preparation_cash: int = game.sim.state.cash
	var recommended_preparation := String(game.sim.season_preparation_recommendation().id)
	game._on_action("season_prepare", recommended_preparation)
	await process_frame
	assert(game.sim.state.cash == preparation_cash - 3000)
	assert(_find_label(game.content, "赛季决赛 · 冠军战 · 对手阶段 +2 · 夺冠额外 ¥10,000＋品牌 5") != null)
	assert(_find_label(game.content, "赛季备战 · 技术备战 · 已生效") != null)
	game._on_action("season_reward", "brand")
	await process_frame
	assert(_find_label(game.content, "冠军路线 · 品牌跃升 · 已选定") != null)
	assert(_find_label(game.content, "冠军预览 · 当前未达胜利线 · 夺冠总奖励 ¥12,000＋品牌 12") != null)

	game.sim.state.quarterly_competition_history = [{
		"quarter": 4, "seasonFinal": true, "seasonReward": 10000, "seasonBrandReward": 5,
		"seasonStageName": "冠军战", "playerScore": 150, "rivalName": "远东电脑", "rivalScore": 101, "won": true,
		"seasonPreparationId": "marketing", "seasonPreparationName": "品牌备战", "seasonPreparationCost": 4000,
		"seasonRewardChoice": "brand", "seasonRewardChoiceName": "品牌跃升",
		"sponsorId": "media", "sponsorName": "媒体合约", "sponsorUpfront": 5000,
		"sponsorReward": 2000, "sponsorBrandReward": 4, "sponsorRenewed": true, "sponsorLongTerm": false
	}]
	game.current_tab = 7
	game.render()
	await process_frame
	var champion_chart = game.content.find_child("SeasonChampionTrendChart", true, false)
	assert(champion_chart != null)
	assert(champion_chart.points.size() == 1)
	assert(champion_chart.points[0] == 100.0)
	assert(champion_chart.labels[0] == "Q4")
	assert(champion_chart.title == "赛季累计夺冠率")
	assert(_find_label(game.content, "决赛复盘 · 第 4 季 · 夺冠 · 玩家 150 · 远东电脑 101 · 分差 +49 · 奖励 ¥10,000＋品牌 5") != null)
	assert(_find_label(game.content, "备战投资 · 执行 1 次 · 成本 ¥4,000 · 奖励 ¥10,000 · 净收益 ¥6,000 · 夺冠率 100% · ROI +150%") != null)
	assert(_find_label(game.content, "品牌备战 · 使用 1 · 夺冠率 100% · 净收益 ¥6,000 · ROI +150% · 品牌奖励 5") != null)
	assert(_find_label(game.content, "路线复盘 · 第 4 季 · 品牌跃升 · 品牌备战 · 净收益 ¥6,000 · 品牌 5") != null)
	assert(_find_label(game.content, "赞助统计 · 合约 1 · 履约 1 · 履约率 100% · 签约款 ¥5,000 · 尾款 ¥2,000 · 备战节省 ¥0 · 总收益 ¥7,000") != null)
	assert(_find_label(game.content, "媒体合约 · 合约 1 · 履约 1 · 收益 ¥7,000 · 品牌加成 4") != null)
	assert(_find_label(game.content, "赞助忠诚 · 媒体合约 · 履约 1 · 续约 1 · 忠诚点 3 · 合作赞助") != null)
	var sponsor_chart = game.content.find_child("SponsorRenewalTrendChart", true, false)
	assert(sponsor_chart != null)
	assert(sponsor_chart.points.size() == 1)
	assert(sponsor_chart.points[0] == 7000.0)
	assert(sponsor_chart.labels[0] == "Q4")
	assert(sponsor_chart.title == "赞助累计收益（含续约）")
	assert(_find_label(game.content, "赞助复盘 · 第 4 季 · 媒体合约 · 已履约 · 总收益 ¥7,000 · 品牌加成 4") != null)
	game.sim.state.legacy_sponsor_fulfilled.media = 2
	game.render()
	assert(_find_label(game.content, "赞助忠诚 · 媒体合约 · 履约 1 · 续约 1 · 忠诚点 3 · 传承伙伴 · 历史履约 2 次") != null)

	var retire_archive_path := "res://artifacts/test_usability_retire_archive.json"
	DirAccess.remove_absolute(retire_archive_path)
	game.sim.career_archive_file = retire_archive_path
	game.sim.state.months = 12
	game.sim.state.game_over = false
	game.sim.state.career_ended = false
	game.sim.state.career_recorded = false
	game.dialog.hide()
	game._on_action("retire")
	assert(game.retire_confirm.visible)
	game._on_retire_confirmed()
	assert(not game.retire_confirm.visible)
	assert(game.dialog.visible)
	assert(game.sim.state.career_recorded)
	game.dialog.hide()
	DirAccess.remove_absolute(retire_archive_path)

	print("USABILITY PASS · controls / start modes / business event dialog / event review / career breakdown and archive / mode achievements / advanced route challenge panel / department availability / quarterly auto pause and resume / quarterly adoption and competition trend charts / individual rival strength charts / next-quarter forecasts and counterstrategy navigation / counter statistics review and achievements / counter plan budget controls / season final stages champion legacy trend review reward preview investment sponsor analytics loyalty and sponsor legacy / retirement dialog cleanup")
	game.audio.set_enabled(false)
	game.audio.set_music_enabled(false)
	await create_timer(0.5).timeout
	game.free()
	watchdog.free()
	quit(0)
