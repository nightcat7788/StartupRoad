extends SceneTree

const MainScene = preload("res://scenes/main.tscn")
const PAGE_IDS := ["", "projects", "research", "market", "talent", "estate", "finance", "report"]

func _init() -> void:
	call_deferred("_run")

func _find_label(node: Node, text: String) -> Label:
	if node is Label and node.text == text:
		return node
	for child in node.get_children():
		var found := _find_label(child, text)
		if found != null:
			return found
	return null

func _count_plain_buttons(node: Node) -> int:
	var count := 0
	if node is Button and not node is OptionButton and not node is CheckButton:
		count += 1
		assert(node.icon != null)
		assert(node.get_theme_stylebox("normal") is StyleBoxFlat)
		assert(node.get_theme_stylebox("hover") is StyleBoxFlat)
	for child in node.get_children():
		count += _count_plain_buttons(child)
	return count

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 20.0
	watchdog.one_shot = true
	watchdog.timeout.connect(func() -> void:
		push_error("Graphical UI test timed out")
		quit(2)
	)
	root.add_child(watchdog)
	watchdog.start()
	var game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	assert(game.start_window.visible)
	var start_scene = game.start_window.find_child("StartScene", true, false)
	assert(start_scene != null)
	assert(start_scene.page_id == "start")
	assert(start_scene.artwork.size() == 4)
	for index in range(game.difficulty_option.item_count):
		assert(game.difficulty_option.get_item_icon(index) != null)
	for index in range(game.strategy_option.item_count):
		assert(game.strategy_option.get_item_icon(index) != null)
	for index in range(game.start_slot_option.item_count):
		assert(game.start_slot_option.get_item_icon(index) != null)
	game.start_window.hide()
	game.sim.state.settings.auto_save = false
	game._switch_tab(0)
	await process_frame
	assert(_find_label(game.content, "经营指挥中心") != null)
	assert(_find_label(game.content, "首年经营节奏 · 第 1 季 · 1—3 月 · 起步与现金流") != null)
	var quarter_title := _find_label(game.content, "第 1 季度挑战 · 交付冲刺")
	assert(quarter_title != null)
	var quarter_panel = quarter_title.get_parent().get_parent().get_parent()
	assert(not quarter_panel.visible)
	game._on_action("dashboard_details")
	await process_frame
	assert(game.dashboard_expanded)
	quarter_title = _find_label(game.content, "第 1 季度挑战 · 交付冲刺")
	assert(quarter_title != null)
	quarter_panel = quarter_title.get_parent().get_parent().get_parent()
	assert(quarter_panel.visible)
	game._on_action("dashboard_details")
	await process_frame
	assert(not game.dashboard_expanded)
	quarter_title = _find_label(game.content, "第 1 季度挑战 · 交付冲刺")
	quarter_panel = quarter_title.get_parent().get_parent().get_parent()
	assert(not quarter_panel.visible)
	game.sim.state.total_projects = 1
	game.sim.update_achievements()
	game.render()
	await process_frame
	var reward_cash_before: int = game.sim.state.cash
	game._on_action("claim_next_reward")
	await process_frame
	assert(game.sim.state.cash > reward_cash_before)
	assert(not game.sim.state.achievement_claims.is_empty())
	game.dialog.hide()
	game._on_action("goto", "talent")
	assert(game.current_tab == 4)
	for tab in range(1, 8):
		game._switch_tab(tab)
		await process_frame
		var scene = game.content.find_child("PageScene_" + PAGE_IDS[tab], true, false)
		assert(scene != null)
		assert(scene.page_id == PAGE_IDS[tab])
		assert(scene.projection_mode == "isometric_2_5d")
		assert(scene.artwork.size() == 4)
		assert(scene.hotspots.size() >= 1)
		assert(_count_plain_buttons(game.content) > 0)
		var design_point: Vector2 = scene.hotspots[0].rect.get_center()
		var local_point: Vector2 = scene.view_offset + design_point * scene.view_scale
		var motion := InputEventMouseMotion.new()
		motion.position = local_point
		scene._gui_input(motion)
		assert(scene.hover_id == String(scene.hotspots[0].id))
		assert(scene._hotspot_at(design_point).action == String(scene.hotspots[0].action))
		if tab == 1:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.position = local_point
			scene._gui_input(click)
			assert(String(game.sim.state.project.get("id", "")) == "repair")
			game.dialog.hide()
	game._switch_tab(2)
	await process_frame
	var animated_scene = game.content.find_child("PageScene_research", true, false)
	assert(animated_scene != null)
	var before := float(animated_scene.elapsed)
	await create_timer(0.12).timeout
	assert(float(animated_scene.elapsed) > before)
	print("GRAPHICAL UI PASS · dashboard command center / detail expansion / talent navigation / start scene / 7 operating scenes / buttons / hotspots / project click / animation")
	game.audio.set_enabled(false)
	game.audio.set_music_enabled(false)
	await create_timer(0.5).timeout
	game.free()
	watchdog.free()
	quit(0)
