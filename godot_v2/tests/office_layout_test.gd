extends SceneTree

# Standalone Godot probe. Layout is recalculated while the same office stays open.
var panels: GamePanels
var state: GameState
var failed := 0
var checked := 0
const INSETS := Vector4(44, 32, 18, 28)


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		printerr("[OFFICE] ", label)


func _wait_layout() -> void:
	for i in 8:
		await process_frame


func _capture(label: String) -> void:
	var dir := OS.get_environment("ZGC_OFFICE_SHOTS")
	if not dir.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(dir.path_join(label + ".png")) == OK, "capture " + label)


func _tap(key: String) -> void:
	var button := panels.find_child(key, true, false) as Button
	var ready := button != null and button.is_visible_in_tree() and not button.disabled
	_check(ready, key + " is actionable")
	if not ready:
		return
	var scroll := panels._modal_scroll
	if scroll.is_ancestor_of(button):
		scroll.ensure_control_visible(button)
		await _wait_layout()
	var rect := button.get_global_rect()
	var bounds := scroll.get_global_rect() if scroll.is_ancestor_of(button) else panels._modal_card.get_global_rect()
	_check(bounds.grow(1).encloses(rect), key + " reachable by scrolling")
	for down in [true, false]:
		if DisplayServer.get_name() == "headless":
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = rect.get_center()
			e.global_position = e.position
			root.push_input(e, true)
		else:
			var touch := InputEventScreenTouch.new()
			touch.position = button.get_viewport_transform() * rect.get_center()
			touch.pressed = down
			Input.parse_input_event(touch)
		for i in 3:
			await process_frame
	await _wait_layout()


func _layout(size: Vector2i, zoom: float, columns: int) -> void:
	root.size = size
	root.content_scale_factor = zoom
	await _wait_layout()
	var vp := panels.get_viewport_rect().size
	var safe := Rect2(Vector2(INSETS.x, INSETS.y), vp - Vector2(INSETS.x + INSETS.z, INSETS.y + INSETS.w))
	var card := panels._modal_card.get_global_rect()
	var scroll := panels._modal_scroll
	var bar := scroll.get_v_scroll_bar()
	var right := scroll.get_global_rect().end.x - (bar.size.x if bar.visible else 0.0)
	var grid := panels.find_child("OfficeAgenda", true, false) as GridContainer
	var foot := panels.find_child("ExecBriefFooter", true, false) as Control
	var context := "%s @ %.2f" % [size, zoom]
	print(context, " logical=", vp, " modal=", card.size, " columns=", grid.columns, " scroll=", scroll.size, " content=", panels._modal_body.size)
	_check(grid.columns == columns, context + " column count")
	_check(safe.grow(1).encloses(card), context + " safe area")
	_check(card.encloses(foot.get_global_rect()) and foot.global_position.y >= scroll.get_global_rect().end.y, context + " pinned footer")
	for node in panels.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree():
			continue
		var r := button.get_global_rect()
		_check(r.size.y >= 44 and r.size.x >= 44, context + " hit area " + button.name)
		if scroll.is_ancestor_of(button):
			_check(r.position.x >= scroll.global_position.x - 1 and r.end.x <= right + 1, context + " clipped button " + button.name)
		else:
			_check(safe.grow(1).encloses(r), context + " clipped fixed button " + button.name)
	_check(panels._modal_body.get_global_rect().end.x <= right + 1, context + " no horizontal crop")


func _drag_over_offer() -> void:
	var previous := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	var button := panels.find_child("ExecStoryChoice0", true, false) as Button
	var transform := button.get_viewport_transform()
	var start := transform * button.get_global_rect().get_center()
	var step := transform.basis_xform(Vector2(0, -14))
	var finger := InputEventScreenTouch.new()
	finger.position = start
	finger.pressed = true
	Input.parse_input_event(finger)
	await process_frame
	for i in range(1, 7):
		var drag := InputEventScreenDrag.new()
		drag.relative = step
		drag.position = start + step * i
		Input.parse_input_event(drag)
		await process_frame
	var release := InputEventScreenTouch.new()
	release.position = start + step * 6
	Input.parse_input_event(release)
	await _wait_layout()
	_check(state.cash == 1000000 and not state.executive_office.story.has("choice"), "drag across a paid option never purchases it")
	_check(panels._modal_scroll.scroll_vertical > 0, "dragging from a paid option scrolls the office")
	Input.emulate_touch_from_mouse = previous
	panels._modal_scroll.scroll_vertical = 0
	await _wait_layout()


func _run() -> void:
	ThemeFactory.set_touch_mode(true)
	var data := DataLoader.load_all()
	state = TurnEngine.create_new_game(data, "heir", "中关村国际高科技研究与开发有限公司", 4205)
	panels = GamePanels.new()
	panels.theme = ThemeFactory.build_app_theme()
	root.add_child(panels)
	panels.bind(data, state)
	panels.set_safe_insets(INSETS)
	panels.open_panel("exec_brief")
	await _wait_layout()
	_check(panels._modal_title.text == "总裁办公室", "office heading")
	await _capture("opening")
	await _tap("ExecOpenTalent")
	_check(panels._current_panel == "talent" and panels._talent_tab == 1, "empty company goes to recruitment")
	state.cash = 1000000
	state.turn_index = 2
	state.month = 3
	for i in 3:
		var id := 7811 + i
		state.staff.append({"id": id, "name": ["欧阳临江", "陆总", "林总"][i], "legendary": true, "role": "software",
			"room": "lab", "loyalty": 90, "monthly_salary": 800, "tech_skill": 85, "biz_skill": 90})
		state.executives[ExecBriefSim.ROLE_ORDER[i]] = id
	BusinessStories.step(state, data, [])
	for tab in [0, 4, 5]:
		panels.open_panel("report", tab)
		await _wait_layout()
		await _tap("OpenExecMeeting")
		_check(panels._current_panel == "exec_brief", "office from report " + str(tab))
		await _tap("ExecOpenReport")
		_check(panels._current_panel == "report" and panels._report_tab == tab, "report tab restored")
	panels.open_panel("talent", 0)
	await _wait_layout()
	await _tap("OpenExecMeeting")
	_check(panels._current_panel == "exec_brief", "team management links to delegation")
	_check(panels.find_child("ExecManual_cfo", true, false) == null and panels.find_child("ExecManual_coo", true, false) == null, "no approval for a healthy balance sheet or empty shelves")
	await _layout(Vector2i(2232, 1008), 1.25, 1)
	await _capture("phone")
	await _layout(Vector2i(2232, 2048), 1.0, 2)
	await _layout(Vector2i(3184, 2232), 1.0, 2)
	await _capture("expanded")
	await _layout(Vector2i(3184, 2232), 1.35, 2)
	await _capture("zoom")
	await _layout(Vector2i(2400, 1080), 1.25, 1)
	if DisplayServer.get_name() != "headless":
		await _drag_over_offer()
	await _tap("OfficeJump")
	_check(panels._modal_scroll.scroll_vertical > 0, "jump to delegation")
	await _capture("team")
	await _tap("ExecDelegate_cto")
	_check(ExecBriefSim.is_delegated(state, "cto") and state.cash == 1000000, "toggle has no immediate cost")
	await _tap("ExecStoryChoice0")
	_check(state.executive_office.story.get("choice") == "bid" and ExecMeeting.plan(state).is_empty(), "letter reply only")
	await _tap("ExecMeetingChoice0")
	_check(ExecMeeting.plan(state).get("kind") == "develop" and state.active_projects.size() == 1, "one product only")
	await _capture("decision")
	await _tap("ExecDelegate_cto")
	_check(not ExecBriefSim.is_delegated(state, "cto"), "revoke")
	_check(panels.find_child("ExecAcceptAll", true, false) == null, "no batch button for a single manual decision")
	# 财务体检无需点击。加入一笔有息债务，验证两项真实支出的批量审批。
	state.debt = 100000
	state.debt_monthly_rate = 0.02
	await _tap("ExecDelegate_coo")
	var before := state.cash
	var expected_cost := 0
	for brief: Dictionary in ExecBriefSim.build_briefs(state, data):
		if brief.actionable and not brief.acted:
			expected_cost += int(brief.cost)
	await _tap("ExecAcceptAll")
	_check(ExecBriefSim.is_acted(state, "cto") and ExecBriefSim.is_acted(state, "cfo") and not ExecBriefSim.is_acted(state, "coo"), "batch only accepts manual roles")
	_check(state.debt == 80000 and before - state.cash == expected_cost and expected_cost > 20000 and state.active_projects.size() == 1, "batch charges only the displayed costs and cannot repeat a meeting")
	_check(panels.find_child("ExecAcceptAll", true, false) == null, "no duplicate approvals")
	await _tap("ExecClose")
	_check(panels._current_panel.is_empty(), "close")
	print("OFFICE_LAYOUT_RESULTS: passed=", checked - failed, " failed=", failed)
	print("[SUITE_COMPLETE]")
	quit(1 if failed else 0)
