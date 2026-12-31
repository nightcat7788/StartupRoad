extends SceneTree

var _out_dir: String = ""
var _frame: int = 0
var _main: Control = null
var _layout_checks: int = 0
var _layout_violations: Array[String] = []
var _perf_gate_ok: bool = true
var _era_shot_active: bool = false
var _era_shot_elapsed: float = 0.0
var _era_shot_saved: bool = false
var _commercial_started: bool = false
var _challenge_started: bool = false
var _finish_requested: bool = false
const EXPECTED_SHOTS := 32
var _saved_shots: Dictionary = {}


func _get_out_dir() -> String:
	if _out_dir.is_empty():
		var env_dir: String = OS.get_environment("ZGC_SHOT_DIR").strip_edges()
		_out_dir = env_dir if not env_dir.is_empty() else ProjectSettings.globalize_path("user://shots")
	return _out_dir


func _save_shot(fname: String) -> void:
	var out_dir: String = _get_out_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img: Image = root.get_texture().get_image()
	if img == null or img.is_empty() or img.save_png(out_dir.path_join(fname)) != OK:
		push_error("Could not save render probe image " + fname)
		return
	_saved_shots[fname] = true
	print("[SHOT_SAVED] ", fname, " frame=", _frame, " count=", _saved_shots.size())


func _find_button_by_substr(root_node: Node, substr: String) -> Button:
	if root_node is Button:
		var b: Button = root_node
		if b.visible and not b.disabled and b.text.find(substr) != -1:
			return b
	for ch in root_node.get_children():
		var found: Button = _find_button_by_substr(ch, substr)
		if found != null:
			return found
	return null


func _freeze_pulse_at_peak(b: Button) -> void:
	# 把引导脉冲定格在峰值（1.06 倍，锚点在正中）：截图要稳定看到脉冲痕迹，不受机器帧率影响
	if b == null or not b.has_meta("guide_pulse_tween"):
		return
	var tw: Tween = b.get_meta("guide_pulse_tween")
	if not tw.is_running():
		return
	tw.pause()
	b.scale = Vector2(1.06, 1.06)


func _viewport_size() -> Vector2:
	return root.get_visible_rect().size


func _check_control_bounds(tag: String, ctrl: Control) -> void:
	if ctrl == null or not ctrl.is_visible_in_tree():
		return
	var vp: Vector2 = _viewport_size()
	var r: Rect2 = ctrl.get_global_rect()
	_layout_checks += 1
	var bad_neg: bool = r.position.x < -0.5 or r.position.y < -0.5
	var bad_over: bool = r.end.x > vp.x + 0.5 or r.end.y > vp.y + 0.5
	var bad_empty: bool = r.size.x <= 0.0 or r.size.y <= 0.0
	if bad_neg or bad_over or bad_empty:
		var msg: String = "%s rect=%s end=%s vp=%s" % [tag, str(r), str(r.end), str(vp)]
		_layout_violations.append(msg)
		printerr("[LAYOUT_VIOLATION] " + msg)


func _get_top_hud_bar() -> Control:
	if _main == null:
		return null
	var btn_city: Control = _main.get("_btn_city")
	if btn_city == null:
		return null
	var p1: Node = btn_city.get_parent()
	var p2: Node = p1.get_parent() if p1 != null else null
	var p3: Node = p2.get_parent() if p2 != null else null
	return p3 as Control


func _get_bottom_dock_bar() -> Control:
	if _main == null:
		return null
	var btn_tal: Control = _main.get("_btn_talent")
	if btn_tal == null:
		return null
	var p1: Node = btn_tal.get_parent()
	var p2: Node = p1.get_parent() if p1 != null else null
	var p3: Node = p2.get_parent() if p2 != null else null
	return p3 as Control


func _check_map_overlays(stage_tag: String) -> void:
	# V2.9 #31 右侧/左上浮卡越界检查：筛选条、分区镜头条、时代目标卡、广宣浮卡、经营指挥条、镜头微条
	# 此前只查顶栏与底栏，这些浮卡贴边或互相压盖不会被发现
	var names: Array = ["_map_filter_bar", "_map_filter_popup", "_map_district_bar", "_era_card", "_map_ad_popover", "_map_ad_btn_wrap", "_autopilot_popover", "_cmd_strip", "_zoom_pod"]
	for nm in names:
		var c: Control = _main.get(String(nm)) as Control
		if c != null:
			_check_control_bounds("%s:%s" % [String(nm), stage_tag], c)


func _check_hud_and_dock(stage_tag: String) -> void:
	var top_bar: Control = _get_top_hud_bar()
	_check_control_bounds("top_hud:%s" % stage_tag, top_bar)
	if top_bar != null:
		for ci in range(top_bar.get_child_count()):
			var ch: Control = top_bar.get_child(ci) as Control
			if ch != null and ch.is_visible_in_tree():
				_check_control_bounds("top_hud_child_%d:%s" % [ci, stage_tag], ch)
				# 违规时把每个子项的矩形与最小宽度打出来，便于定位是谁把顶栏撑宽（此前 1457px 视口会掩盖这类溢出）
				for vi in range(_layout_violations.size()):
					if String(_layout_violations[vi]).begins_with("top_hud:%s" % stage_tag):
						print("[LAYOUT_DIAG] top_hud_child_%d rect=%s min=%s" % [ci, str(ch.get_global_rect()), str(ch.get_combined_minimum_size())])
						break
	var dock_bar: Control = _get_bottom_dock_bar()
	_check_control_bounds("bottom_dock:%s" % stage_tag, dock_bar)
	if dock_bar != null:
		for ci in range(dock_bar.get_child_count()):
			var ch: Control = dock_bar.get_child(ci) as Control
			if ch != null and ch.is_visible_in_tree():
				_check_control_bounds("bottom_dock_child_%d:%s" % [ci, stage_tag], ch)


func _check_open_panel(panel_tag: String) -> void:
	var panels: Control = _main.get("_panels")
	if panels == null:
		return
	var mc: Control = panels.get("_modal_card")
	if mc != null and mc.is_visible_in_tree():
		_check_control_bounds("modal_card:%s" % panel_tag, mc)
	var dc: Control = panels.get("_drawer_card")
	if dc != null and dc.is_visible_in_tree():
		_check_control_bounds("drawer_card:%s" % panel_tag, dc)


# Windows 渲染脚本用单独的用户目录启动此项。关闭垂直同步，帧耗时只作记录。
var _display_check := OS.get_environment("ZGC_DISPLAY_CHECK") == "1"


func _verify_display(ok: bool, description: String) -> void:
	_layout_checks += 1
	if not ok:
		_layout_violations.append(description)
		printerr("[DISPLAY_FAIL] " + description)


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame


func _measure_scene(tag: String, expected: Vector2i, city: CityMapView, capture: bool = false) -> void:
	await _wait_frames(14)
	var times: Array[int] = []
	var start := Time.get_ticks_usec()
	var prev := start
	for i in 72:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(now - prev)
		prev = now
	times.sort()
	var vp: SubViewport = city._sub_vp
	_verify_display(vp.size == expected, "%s 3D surface %s expected %s" % [tag, vp.size, expected])
	_verify_display(vp.render_target_update_mode != SubViewport.UPDATE_DISABLED, tag + " 3D surface active")
	print("[DISPLAY] %s output=%s 3D=%s mean_ms=%.2f median_ms=%.2f p95_ms=%.2f draw_calls=%d video_MiB=%.1f static_MiB=%.1f" % [
		tag, root.size, vp.size, (prev - start) / 72000.0, times[36] / 1000.0, times[68] / 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	if capture:
		_verify_display(root.get_texture().get_size() == Vector2(expected), tag + " native framebuffer")
		_save_shot(tag + ".png")


func _measure_steady_perf() -> void:
	# 在真实渲染上下文中采样稳态帧耗时（不做截图回读，避免把 GPU readback 误算成游戏帧成本）。
	var city: CityMapView = _main.get("_city_view") as CityMapView
	if city == null:
		return
	if not city.is_visible_in_tree():
		_main.call("_switch_main_view", "city")
		await _wait_frames(4)
	var times: Array[int] = []
	var start := Time.get_ticks_usec()
	var prev := start
	for i in 72:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(now - prev)
		prev = now
	times.sort()
	var p95_ms: float = float(times[mini(times.size() - 1, int(floor(float(times.size()) * 0.95)))]) / 1000.0
	var budget_ms: float = 25.0
	if FileAccess.file_exists("res://perf-baseline.json"):
		var pb_v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://perf-baseline.json"))
		if pb_v is Dictionary:
			budget_ms = float(((pb_v as Dictionary).get("budgets", {}) as Dictionary).get("max_city_steady_frame_ms", 25.0))
	print("[PERF_STEADY] p95_ms=%.2f budget_ms=%.1f" % [p95_ms, budget_ms])
	if p95_ms > budget_ms:
		_perf_gate_ok = false
		printerr("[PERF_GATE_FAIL] city_steady_frame_ms=%.2f>%.1f" % [p95_ms, budget_ms])
	else:
		print("[PERF_STEADY_OK] p95_ms=%.2f<=%.1f" % [p95_ms, budget_ms])


func _phone_touch(index: int, pos: Vector2, down: bool, canceled := false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.device = 0
	ev.pressed = down
	ev.canceled = canceled
	root.push_input(ev, true)


func _phone_drag(index: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	ev.device = 0
	root.push_input(ev, true)


func _phone_map_check(game, city: CityMapView) -> void:
	game._audio.set_touch_ui_mode("auto")
	game._panels.settings_changed.emit()
	city._mobile_rendering = true
	root.content_scale_factor = 1.25
	root.size = Vector2i(1920, 1080)
	await _wait_frames(10)
	_verify_display(city._sub_vp.size == Vector2i(1920, 1080), "mobile standard native FHD")
	root.size = Vector2i(2400, 1080)
	await _wait_frames(10)
	_verify_display(city._sub_vp.size == Vector2i(2147, 966), "mobile ultrawide scene budget")
	game._on_map_filter_clicked("vacant")
	game._toggle_map_ad_popover(true)
	game._map_ad_tools_toggle.pressed.emit()
	# 在保留上下系统栏的短屏上才需要滚动，无遮挡时整张卡片可放下。
	game._layout_safe_area(44, 32, 18, 28)
	await _wait_frames(8)
	var ad_option: Button = game._map_ad_tier_btns[1]
	var ad_scroll := ad_option.get_parent().get_parent() as ScrollContainer
	var previous_tier: int = game.state.company_ad_tier
	var before_cash: int = game.state.cash
	ad_scroll.ensure_control_visible(ad_option)
	await _wait_frames(4)
	var old_y := ad_scroll.scroll_vertical
	var bar := ad_scroll.get_v_scroll_bar()
	_verify_display(bar.max_value > bar.page and ad_scroll.get_global_rect().encloses(ad_option.get_global_rect()), "visible tier in a scrollable ad card")
	await _screen_swipe(ad_option, Vector2(0, -84))
	_verify_display(ad_scroll.scroll_vertical > old_y, "a swipe starting on an ad tier scrolls the card")
	_verify_display(game.state.cash == before_cash and game.state.company_ad_tier == previous_tier, "ad drag never changes the contract")
	ad_scroll.scroll_vertical = 0
	game._apply_mobile_safe_area()
	var slogan := "科技 创新每一天"
	game._map_ad_slogan_edit.text = slogan
	game._on_vp_size_changed()
	_verify_display(game._map_ad_tools_box.is_visible_in_tree(), "ad tools survive resize")
	game._map_ad_tier_btns[2].pressed.emit()
	await _wait_frames(50)
	_verify_display(city.active_filter == "all", "ad focus clears incompatible filter")
	_save_shot("phone_ad_panel.png")
	game._toggle_map_ad_popover(false)
	city._labels_hint_left = 0
	city.set_selected_landmark(-1)
	await _wait_frames(12)
	var pos := Vector2.ZERO
	for item in city._label_draw_items:
		if item.kind == "ad_banner" and String(item.title).contains(slogan):
			pos = item.pill.get_center()
	_verify_display(city._map_labels_overlay.is_visible_in_tree() and pos != Vector2.ZERO, "ad retains slogan without hints")
	_verify_display(root.get_texture().get_size() == Vector2(2400, 1080), "mobile native overlay")
	_save_shot("phone_map.png")
	var mq = city._maquette
	var pickable := false
	for surface in mq._ad_surfaces:
		var face: Label3D = surface.face
		if face.is_visible_in_tree() and mq.pick_landmark_at(mq.project_world_pos(face.global_position), true) == -100:
			pickable = true
			break
	_verify_display(pickable, "physical ad face selectable")
	var taps := [0]
	city.ad_banner_clicked.connect(func(): taps[0] += 1)
	game._toggle_map_filter_popup(true)
	await _screen_tap(city, pos)
	_verify_display(not game._map_filter_popup.visible and taps[0] == 0 and city._touch_points.is_empty(), "dismissing filter does not tap the ad behind it")
	# 经由引擎输入队列验证首指和模拟鼠标不会重复触发地图操作。
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = city.get_viewport_transform() * pos
		event.pressed = down
		event.index = 0
		event.device = 0
		Input.parse_input_event(event)
		await _wait_frames(3)
	_verify_display(game._map_ad_popover.is_visible_in_tree() and taps[0] == 1, "first finger opens ad once")
	game._toggle_map_ad_popover(false)
	_phone_touch(2, pos, true)
	_phone_touch(2, pos, false, true)
	_verify_display(city._touch_points.is_empty() and not game._map_ad_popover.visible, "cancel does not activate ad")
	var center := city.size * Vector2(0.5, 0.62)
	var first := center - Vector2(100, 0)
	var second := center + Vector2(100, 0)
	var target: Vector3 = mq.cam_target
	var yaw: float = mq.cam_yaw
	_phone_touch(5, first, true)
	first.x += 40
	_phone_drag(5, first)
	await process_frame
	_verify_display(target.distance_to(mq.cam_target) > 0.01 and is_equal_approx(yaw, mq.cam_yaw), "one finger pans")
	var dist: float = mq.cam_dist
	_phone_touch(1, second, true)
	var anchor: Vector2 = city._local_to_subvp_pos((first + second) * 0.5)
	var ray: Vector3 = mq.camera.project_ray_normal(anchor)
	var ground: Vector3 = mq.camera.global_position + ray * ((mq.cam_target.y - mq.camera.global_position.y) / ray.y)
	second.x += 60
	_phone_drag(1, second)
	await process_frame
	_verify_display(mq.cam_dist < dist and is_equal_approx(yaw, mq.cam_yaw), "reverse finger IDs pinch without spin")
	var moved: Vector2 = mq.project_world_pos(ground)
	_verify_display(moved.distance_to(city._local_to_subvp_pos((first + second) * 0.5)) < 2.0, "pinch tracks midpoint")
	_phone_touch(1, second, false)
	target = mq.cam_target
	first.y += 35
	_phone_drag(5, first)
	await process_frame
	_verify_display(target.distance_to(mq.cam_target) > 0.01, "remaining finger resumes pan")
	_phone_touch(5, first, false)
	_verify_display(city._touch_points.is_empty() and not game._map_ad_popover.visible, "gesture released cleanly")
	await _check_touch_continuity(city, center)
	game._on_pick_company_ad_tier(0)
	await _wait_frames(8)
	_verify_display(not mq.has_campaign_signs(), "stopped ad loses physical targets")
	print("[PHONE] framebuffer=", root.get_texture().get_size(), " scene=", city._sub_vp.size, " ad=", pos)


func _check_touch_continuity(city: CityMapView, center: Vector2) -> void:
	var mq = city._maquette
	var start: Vector3 = mq.cam_target
	var yaw: float = mq.cam_yaw
	var dist: float = mq.cam_dist
	var target_size := city._sub_vp.size
	_phone_touch(0, center, true)
	for dx in range(1, 40):
		_phone_drag(0, center + Vector2(dx, 0))
	_verify_display(city._touch_pending and mq.cam_target == start, "fast input coalesced before render")
	await process_frame
	_verify_display(start.distance_to(mq.cam_target) > 0.1, "subpixel samples combine into pan")
	city.mouse_exited.emit()
	_phone_drag(0, center)
	_phone_touch(0, center, false)
	_verify_display(start.distance_to(mq.cam_target) < 0.01 and not city._touch_pending, "pan returns to start on same-frame release across HUD")
	var a := center - Vector2(90, 0)
	var b := center + Vector2(90, 0)
	_phone_touch(0, a, true)
	_phone_touch(3, b, true)
	_phone_touch(4, center, true)
	_phone_touch(4, center, false, true)
	_verify_display(city._touch_points.size() == 2, "ignored third touch cannot cancel active pinch")
	for frame in 60:
		for sub in 4:
			var t := TAU * (frame * 4 + sub + 1) / 120.0
			var arm := Vector2(90 + 35 * (1 - cos(t)), 0)
			var mid := center + Vector2(16 * sin(t), 0)
			_phone_drag(0, mid - arm)
			_phone_drag(3, mid + arm)
		await process_frame
		if frame == 14:
			_verify_display(absf(mq.cam_dist / dist - 90.0 / 160.0) < 0.005, "pinch scale follows distance")
	_verify_display(absf(mq.cam_dist - dist) < 0.02 and start.distance_to(mq.cam_target) < 0.02, "pinch and pan round trip")
	_verify_display(is_equal_approx(mq.cam_yaw, yaw) and city._sub_vp.size == target_size, "no spurious orbit or viewport resize")
	_phone_drag(0, center - Vector2(5, 0))
	_phone_drag(3, center + Vector2(5, 0))
	await process_frame
	_phone_drag(0, b)
	_phone_drag(3, a)
	await process_frame
	_verify_display(absf(mq.cam_dist - dist) < 0.02 and is_equal_approx(mq.cam_yaw, yaw), "crossed fingers do not flip or jump")
	_phone_touch(0, b, false)
	_phone_drag(3, a + Vector2(20, 0))
	_phone_touch(3, a + Vector2(20, 0), false)
	_verify_display(mq.cam_target.distance_to(start) > 0.1 and city._touch_points.is_empty(), "first finger lifted, second resumes")
	start = mq.cam_target
	_phone_touch(0, center, true)
	_phone_drag(0, center + Vector2(30, 0))
	city.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	city.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_phone_touch(0, center, false)
	await process_frame
	_verify_display(not city._touch_pending and city._touch_points.is_empty() and start == mq.cam_target, "focus loss discards pending drag")


func _foldable_layout_check(game, city: CityMapView) -> void:
	# 桌面探针提供手机 DPI，实际调整窗口，让 Godot 重算画布和输入坐标。
	var adapt := func() -> void:
		var scale := AudioSynth.recommended_mobile_ui_scale(360, 1.0, root.size)
		if not is_equal_approx(root.content_scale_factor, scale):
			root.content_scale_factor = scale
	root.size_changed.connect(adapt, CONNECT_DEFERRED)
	var folded := Vector2i(2232, 1008)
	var expanded := Vector2i(3184, 2232)
	root.size = folded
	await _wait_frames(8)
	var finger := city.size * Vector2(0.5, 0.62)
	_phone_touch(0, finger, true)
	_verify_display(not city._touch_points.is_empty(), "fold starts with active touch")
	root.size = expanded
	await _wait_frames(10)
	_verify_display(city._touch_points.is_empty(), "old touch discarded after unfolding")
	_phone_touch(0, finger, false)
	_verify_display(ThemeFactory.touch_mode_active and game._audio.touch_ui_mode == "auto", "fold maintains automatic touch UI")
	_verify_display(_viewport_size().x >= 1365 and _viewport_size().y >= 950, "expanded logical canvas")
	_verify_display(game._btn_advance_month.size.y >= 44 and not game._dock_center.get_global_rect().intersects(game._turn_pod.get_global_rect()), "unfolded dock and turn buttons")
	game._open_ui_panel("settings")
	for window in [expanded, Vector2i(2232, 2048), folded, expanded]:
		root.size = window
		await _wait_frames(12)
		var panel: Rect2 = game._panels._modal_card.get_global_rect()
		var bounds := Rect2(Vector2.ZERO, _viewport_size() - Vector2(0, 74))
		_verify_display(bounds.encloses(panel), "settings fits above dock %s" % window)
		_verify_display(is_equal_approx(root.content_scale_factor, 1.25 if window == folded else 1.0), "window scale %s" % window)
	root.size_changed.disconnect(adapt)
	await _check_expanded_touch(game)
	await _check_executive_touch(game)
	await _check_nested_touch(game)
	root.size = Vector2i(2400, 1080)
	root.content_scale_factor = 1.25
	await _wait_frames(10)


func _screen_tap(view: Control, point: Vector2) -> void:
	# 从物理屏幕分派，经过引擎的坐标变换与触摸转鼠标路径。
	var center_px := view.get_viewport_transform() * point
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = center_px
		event.device = 0
		event.pressed = down
		Input.parse_input_event(event)
		# 窗口刚完成缩放时也先分发本次触控，再验证回调后的界面。
		Input.flush_buffered_events()
		await _wait_frames(3)


func _screen_swipe(control: Control, delta: Vector2) -> void:
	var previous := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	var xf := control.get_viewport_transform()
	var start := xf * control.get_global_rect().get_center()
	var step := xf.basis_xform(delta) / 6.0
	var touch := InputEventScreenTouch.new()
	touch.position = start
	touch.pressed = true
	Input.parse_input_event(touch)
	await process_frame
	for i in range(1, 7):
		var drag := InputEventScreenDrag.new()
		drag.relative = step
		drag.position = start + step * i
		Input.parse_input_event(drag)
		Input.flush_buffered_events()
		await process_frame
	var release := InputEventScreenTouch.new()
	release.position = start + 6.0 * step
	Input.parse_input_event(release)
	await _wait_frames(10)
	Input.emulate_touch_from_mouse = previous


func _check_founder_swipe(game) -> void:
	root.size = Vector2i(3184, 2232)
	root.content_scale_factor = 1.35
	await _wait_frames(5)
	game._set_start_safe_area(Vector4(44, 32, 18, 28))
	await _wait_frames(8)
	var scroll: ScrollContainer = game._wizard_step1_scroll
	var before: String = game.selected_protagonist
	var pid: String = game._protag_cards.keys()[1]
	if pid == before:
		pid = game._protag_cards.keys()[2]
	var card: Control = game._protag_cards[pid].card
	scroll.scroll_horizontal = 0
	await _wait_frames(4)
	await _screen_swipe(card, Vector2(-98, 0))
	_verify_display(scroll.scroll_horizontal > 0 and game.selected_protagonist == before, "expanded founder swipe scrolls without selection")
	scroll.ensure_control_visible(card)
	await _wait_frames(8)
	await _screen_tap(card, card.get_global_rect().get_center())
	_verify_display(game.selected_protagonist == pid and game._start_wizard_step == 1, "expanded founder tap selects once")
	game._select_protagonist(before)
	root.size = Vector2i(1366, 820)
	await _wait_frames(6)


func _check_expanded_touch(game) -> void:
	var panels: GamePanels = game._panels
	var office: OfficeInteriorView = game._office_view
	var st: GameState = game.state
	var original_name := st.company_name
	panels.close_panel(true)
	st.company_name = "中关村国际高科技研究与开发有限公司"
	game._switch_main_view("office")
	game._layout_safe_area(44, 32, 18, 28)
	await _wait_frames(10)
	var safe := Rect2(Vector2(44, 32), _viewport_size() - Vector2(62, 60))
	_verify_display(safe.encloses(game._top_hud_margin.get_child(0).get_global_rect()), "expanded HUD preserves settings with long name")
	for pin in office._zone_pins.values():
		_verify_display(safe.encloses(pin) and (not game._guide_card.is_visible_in_tree() or not game._guide_card.get_global_rect().intersects(pin)), "office pin clear of guide")
	_verify_display(office._zone_pins.has("boss"), "office has a boss pin")
	if office._zone_pins.has("boss"):
		await _screen_tap(office, office._zone_pins.boss.get_center())
		await _wait_frames(6)
		_verify_display(panels.visible and panels._current_panel == "exec_brief" and panels._modal_title.text == "总裁办公室", "boss pin opens the executive office")
		if panels.visible:
			await _screen_tap(panels, panels._close_btn.get_global_rect().get_center())
			_verify_display(panels._current_panel.is_empty(), "expanded close button receives physical tap")
	panels.close_panel(true)
	st.company_name = original_name
	game._switch_main_view("city")
	var products := st.own_products
	var dealers := st.distributors
	var race := st.channel_race
	st.own_products = [{"id": 1, "name": "中关村企业级分布式管理系统旗舰版", "category_id": 1, "stock": 150,
		"base_price": 1000, "sell_price": 2500, "unit_cost": 150, "weighted_score": 90}]
	st.distributors = [MarketSim.DISTRIBUTOR_CATALOG[0].duplicate()]
	st.channel_race = {"streak": 2, "result": "上季 2 胜 1 负，优先供货，提货量 +10%"}
	RivalAiSim._open_channel_round(st, RivalAiSim.active_rivals(st), [])
	st.channel_race.merge({"last_won": false, "last_minimum": 45, "last_units": 42,
		"last_score": 82, "last_target": 81, "last_warehouse": 2, "last_rival": "全国连锁",
		"last_profit": 80000, "last_volume": 100, "last_secondary": {"name": "区域代理", "volume": 90, "profit": 60000}})
	for zoom in [1.0, 1.3]:
		root.content_scale_factor = zoom
		await _wait_frames(5)
		game._layout_safe_area(44, 32, 18, 28)
		safe.size = _viewport_size() - Vector2(62, 60)
		for item in [["landmark", 1], ["market", 2], ["market", 4], ["rivalry", 0], ["talent", 1], ["research", 0], ["report", 0], ["report", 2], ["settings", -1]]:
			panels.open_panel(item[0], item[1])
			await _wait_frames(8)
			var drawer: bool = item[0] == "landmark"
			var shell := panels._drawer_card if drawer else panels._modal_card
			_verify_display(safe.encloses(shell.get_global_rect()), "safe frame %s at %.2f" % [item[0], zoom])
			if not drawer:
				_verify_display(is_equal_approx(panels._modal_center.offset_top, safe.position.y), "animation respects top inset")
				var scroll := panels._modal_scroll
				var bar := scroll.get_v_scroll_bar()
				var usable := scroll.size.x - (bar.size.x if bar.visible else 0.0)
				_verify_display(panels._modal_body.size.x <= usable + 1.0, "no horizontal crop %s at %.2f" % [item[0], zoom])
			if item[0] == "market" and item[1] == 4:
				var to_bid: bool = zoom == 1.0
				var toggle := _find_button_by_substr(shell, "竞标优先" if to_bid else "销量优先")
				_verify_display(toggle != null and toggle.is_visible_in_tree(), "expanded distributor priority available")
				if toggle != null:
					await _screen_tap(toggle, toggle.get_global_rect().get_center())
					_verify_display(st.channel_race.get("bid_first") == to_bid, "expanded distributor priority receives tap at %.2f" % zoom)
		var sample := {"id": 9900 + int(zoom * 10), "name": "远山数据平台", "category_id": 1,
			"weighted_score": 90, "dim_names": ["数据处理", "安全性", "易用性"], "dim_scores": [98, 90, 82], "bug_risk": 10}
		panels.open_notice_panel("product_launch", {"product_id": sample.id, "product": sample})
		await _wait_frames(12)
		var skip := panels.find_child("PressSkipBtn", true, false) as Button
		if skip != null and skip.visible:
			skip.pressed.emit()
		await _wait_frames(4)
		var total := panels.find_child("PressTotalLabel", true, false) as Label
		_verify_display(total != null and total.text == "总分 34/40", "expanded media scores match the four reviews")
		_verify_display(safe.encloses(panels._modal_card.get_global_rect()) and panels._modal_body.size.x <= panels._modal_scroll.size.x + 1.0, "expanded launch panel fits at %.2f" % zoom)
		panels.close_panel(true)
	st.own_products = products
	st.distributors = dealers
	st.channel_race = race
	game._apply_mobile_safe_area()


func _tap_executive_button(panels: GamePanels, key: String) -> void:
	var button := panels.find_child(key, true, false) as Button
	var ready := button != null and button.is_visible_in_tree() and not button.disabled
	_verify_display(ready, "%s is available" % key)
	if not ready:
		return
	var scroll := panels._modal_scroll
	var in_body := scroll.is_ancestor_of(button)
	if in_body:
		scroll.ensure_control_visible(button)
		await _wait_frames(4)
	var bounds: Rect2 = scroll.get_global_rect() if in_body else panels._modal_card.get_global_rect()
	var rect := button.get_global_rect()
	_verify_display(rect.size.y >= 44.0 and bounds.grow(1).encloses(rect), "%s fits and has a touch target" % key)
	await _screen_tap(button, rect.get_center())
	await _wait_frames(10)


func _check_executive_touch(game) -> void:
	# 沿用完全展开的 1.3 倍缩放，单独给面板绑定试验公司，不改后续货架用的局面。
	var panels: GamePanels = game._panels
	var original := panels.state
	var st := TurnEngine.create_new_game(game.data, "heir", "三月会议", 4205)
	st.cash = 1000000
	st.turn_index = 2
	st.month = 3
	st.staff.append({"id": 7811, "name": "林总", "legendary": true, "role": "software",
		"room": "lab", "loyalty": 90, "monthly_salary": 800, "tech_skill": 85, "biz_skill": 90})
	st.executives["cto"] = 7811
	BusinessStories.step(st, game.data, [])
	panels.state = st
	game._layout_safe_area(44, 32, 18, 28)
	panels.open_panel("report", 0)
	await _wait_frames(12)
	await _tap_executive_button(panels, "OpenExecMeeting")
	_verify_display(panels._current_panel == "exec_brief", "expanded report opens the executive meeting")
	var safe := Rect2(Vector2(44, 32), _viewport_size() - Vector2(62, 60))
	var scroll := panels._modal_scroll
	var bar := scroll.get_v_scroll_bar()
	var available := scroll.size.x - (bar.size.x if bar.visible else 0.0)
	_verify_display(safe.encloses(panels._modal_card.get_global_rect()) and panels._modal_body.size.x <= available + 1.0, "expanded meeting fits with story, proposals and delegation")
	await _tap_executive_button(panels, "ExecDelegate_cto")
	_verify_display(ExecBriefSim.is_delegated(st, "cto") and st.cash == 1000000, "delegation tap does not accept a proposal")
	await _tap_executive_button(panels, "ExecStoryChoice0")
	_verify_display(st.executive_office.get("story", {}).get("choice") == "bid" and ExecMeeting.plan(st).is_empty(), "story reply is independent of the meeting")
	await _tap_executive_button(panels, "ExecMeetingChoice0")
	_verify_display(ExecMeeting.plan(st).get("kind") == "develop" and st.active_projects.size() == 1, "tap starts exactly one development plan")
	await _tap_executive_button(panels, "ExecDelegate_cto")
	_verify_display(not ExecBriefSim.is_delegated(st, "cto"), "delegation can be revoked while a plan is active")
	await _tap_executive_button(panels, "ExecClose")
	_verify_display(panels._current_panel.is_empty(), "docked meeting exit receives touch")
	panels.close_panel(true)
	panels.state = original
	game._apply_mobile_safe_area()


func _check_nested_touch(game) -> void:
	var panels: GamePanels = game._panels
	game._layout_safe_area(44, 32, 18, 28)
	panels.open_panel("report", 0)
	await _wait_frames(8)
	var body := panels._modal_body
	UiWidgets.clear_children_safe(body)
	var nested := ScrollContainer.new()
	UiWidgets.configure_scroll(nested)
	nested.custom_minimum_size.y = 235
	nested.gui_input.connect(func(_event: InputEvent) -> void: pass)
	body.add_child(nested)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nested.add_child(rows)
	var menu := OptionButton.new()
	menu.custom_minimum_size.y = 44
	for i in 24:
		menu.add_item("测试选项 %d" % i)
	rows.add_child(menu)
	UiWidgets.attach_crisp_popup(menu)
	var selected := [0]
	for i in 12:
		var item := Button.new()
		item.text = "操作 %d" % i
		item.custom_minimum_size.y = 44
		item.pressed.connect(func() -> void: selected[0] += 1)
		rows.add_child(item)
	var slider := HSlider.new()
	var edit := LineEdit.new()
	body.add_child(slider)
	body.add_child(edit)
	var filler := Control.new()
	filler.custom_minimum_size.y = 600
	body.add_child(filler)
	UiWidgets.allow_touch_scroll(body)
	panels._modal_scroll.scroll_vertical = 0
	await _wait_frames(10)
	_verify_display(slider.mouse_filter == Control.MOUSE_FILTER_STOP and edit.mouse_filter == Control.MOUSE_FILTER_STOP, "slider and input retain their own gestures")
	await _screen_swipe(rows.get_child(3), Vector2(0, -84))
	_verify_display(nested.scroll_vertical > 0 and panels._modal_scroll.scroll_vertical == 0 and selected[0] == 0, "only nested list moves during a swipe")
	nested.scroll_vertical = 0
	await _wait_frames(6)
	await _screen_tap(menu, menu.get_global_rect().get_center())
	var overlay := UiWidgets._active_crisp_popup
	_verify_display(is_instance_valid(overlay), "one tap opens option list")
	if is_instance_valid(overlay):
		var card := overlay.get_node("CrispPopupCard") as Control
		var safe := Rect2(Vector2(44, 32), _viewport_size() - Vector2(62, 60))
		_verify_display(safe.encloses(card.get_global_rect()), "expanded dropdown respects safe area")
		var scroll := card.get_child(0) as ScrollContainer
		await _screen_swipe(scroll.get_child(0).get_child(3), Vector2(0, -84))
		_verify_display(is_instance_valid(scroll) and scroll.scroll_vertical > 0 and menu.selected == 0, "option swipe scrolls without committing")
		game._handle_mobile_back()
		await _wait_frames(5)
		_verify_display(not quit_on_go_back and UiWidgets._active_crisp_popup == null and panels.visible, "mobile back dismisses only the top menu")
		await _screen_tap(menu, menu.get_global_rect().get_center())
		_verify_display(is_instance_valid(UiWidgets._active_crisp_popup), "menu can reopen")
		menu.hide()
		await _wait_frames(4)
		_verify_display(UiWidgets._active_crisp_popup == null, "hidden owner cannot leave a paid menu behind")
	nested.custom_minimum_size.y = 720
	await _wait_frames(6)
	await _screen_swipe(rows.get_child(3), Vector2(0, -84))
	_verify_display(panels._modal_scroll.scroll_vertical > 0 and selected[0] == 0, "non-overflowing inner list hands gestures to parent")
	panels.close_panel(true)
	game._apply_mobile_safe_area()
	await _wait_frames(5)


func _phone_shelf_check(game) -> void:
	# 通过输入队列验证触控松开、货架重绘和再次点击，避免一次点击切换两次。
	game.state.cash = 5000000
	MarketSim.sign_agency(game.state, game.data, 58, 40)
	game.state.set_auto_ops_mode(0)
	game.state.auto_fair_pricing = true
	game._open_ui_panel("market", 0)
	await _wait_frames(12)
	for expected_mode in [1, 0, 2, 2]:
		if expected_mode == 2 and game.state.auto_ops_mode != 2:
			game.state.set_auto_ops_mode(2)
			game._open_ui_panel("market", 0)
			await _wait_frames(8)
		var previous_policy: bool = game.state.protect_retail
		var toggle := game._panels.find_child("ShelfSalesPolicy" if expected_mode == 2 else "ShelfAutoRestock", true, false) as Button
		_verify_display(toggle != null and toggle.is_visible_in_tree(), "phone shelf automatic replenishment visible")
		if toggle == null:
			break
		await _screen_tap(toggle, toggle.get_global_rect().get_center())
		await _wait_frames(6)
		_verify_display(game.state.auto_ops_mode == expected_mode, "phone shelf switches replenishment mode once")
		_verify_display(game.state.auto_fair_pricing, "shelf shortcut preserves standalone pricing")
		if expected_mode == 2:
			_verify_display(previous_policy != game.state.protect_retail, "phone shelf changes retail policy without disabling automation")
	# 保持货架打开，覆盖直接退出窗口时的面板清理路径。


func _run_display_check() -> void:
	root.size = Vector2i(1366, 820)
	var game = load("res://scenes/main.tscn").instantiate()
	_main = game
	root.add_child(game)
	await _wait_frames(6)
	var audio: AudioSynth = game._audio
	var city: CityMapView = game._city_view
	_phone_touch(0, Vector2(40, 40), true)
	_phone_touch(0, Vector2(40, 40), false)
	await _wait_frames(5)
	_verify_display(ThemeFactory.touch_mode_active and audio.touch_ui_mode == "auto", "native touch detected")
	audio.set_touch_ui_mode("off")
	game._panels.settings_changed.emit()
	_phone_touch(0, Vector2(40, 40), true)
	_phone_touch(0, Vector2(40, 40), false)
	await _wait_frames(3)
	_verify_display(not ThemeFactory.touch_mode_active, "manual touch override")
	_verify_display(game._panels._modal_scroll.scroll_deadzone == 6, "compact mode resets scroll sensitivity")
	audio.set_touch_ui_mode("auto")
	game._panels.settings_changed.emit()
	_verify_display(ThemeFactory.touch_mode_active, "restore detected layout")
	_verify_display(game._panels._modal_scroll.scroll_deadzone == 18 and game._panels._drawer_scroll.scroll_deadzone == 18, "modal and drawer follow automatic touch mode")
	root.content_scale_factor = 1.35
	game._apply_mobile_safe_area()
	game._set_start_wizard_step(1)
	game._select_protagonist("comeback")
	await _check_founder_swipe(game)
	game._founder_input.text = "海淀创业者林静"
	game._select_founder_talent("researcher")
	var pad := Vector4(62, 8, 20, 24)
	for scale in [1.0, 1.25, 1.35]:
		root.content_scale_factor = scale
		for scenario in ["1984", "2000", "2010", "1995"]:
			game._set_start_wizard_step(1)
			game._set_start_safe_area(pad)
			game._select_scenario(scenario, false)
			game._set_start_wizard_step(2)
			await _wait_frames(6)
			var bounds := Rect2(Vector2(pad.x, pad.y), _viewport_size() - Vector2(pad.x + pad.z, pad.y + pad.w))
			for ctrl: Control in [game._step2_cash, game._company_input, game._btn_start_step2_cta]:
				_verify_display(ctrl.is_visible_in_tree() and bounds.encloses(ctrl.get_global_rect()), "%s %.2f %s inside safe area" % [scenario, scale, ctrl.name])
			_verify_display(game._company_input.get_global_rect().end.y <= bounds.get_center().y, "name above keyboard")
	_save_shot("safe_hq.png")
	game._company_input.grab_focus()
	game._company_input.text_submitted.emit("测试企业")
	_verify_display(game.state == null and not game._company_input.has_focus(), "IME submit dismisses keyboard only")
	game._set_start_wizard_step(1)
	await _wait_frames(6)
	var scroller: ScrollContainer = game._wizard_step1_scroll
	var chosen: Control = game._protag_cards[game.selected_protagonist].wrap
	_verify_display(scroller.get_global_rect().encloses(chosen.get_global_rect()), "selected founder visible after return")
	game._set_start_wizard_step(2)
	game._set_start_safe_area(Vector4.ZERO)
	ThemeFactory.set_touch_mode(false)
	root.content_scale_factor = 1.0
	game._apply_mobile_safe_area()
	game._on_start_new_game()
	city.set_sky_mode("day")
	# 自动化窗口可能在后台启动。先模拟切回前台，后面仍独立检查失焦暂停和恢复。
	city.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	# 同宽高比改变物理分辨率，逻辑视口可能保持不变。
	for size in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]:
		root.size = size
		await _measure_scene("city_%d" % size.x, size, city, true)
	game._open_ui_panel("settings")
	await _wait_frames(8)
	audio.set_temporary_quality("low")
	audio.set_graphics_quality("low")
	_verify_display(game._auto_quality_locked and audio.graphics_quality == "low", "manual selection locks active tier")
	await _wait_frames(8)
	var frame := city._sub_vp.get_texture().get_image()
	_verify_display(frame.get_size() == Vector2i(1920, 1080), "low quality downscales")
	frame.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	_verify_display(frame.get_pixel(0, 0).a > 0.5 and frame.get_pixel(0, 0).v > 0.05, "settings background repainted")
	_verify_display(city._sub_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "map paused after repaint")
	_save_shot("quality_change.png")
	game._panels.close_panel(true)
	await _measure_scene("low", Vector2i(1920, 1080), city)
	audio.set_graphics_quality("medium")
	await _measure_scene("medium", Vector2i(2560, 1440), city)
	city.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_verify_display(city._sub_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "background rendering suspended")
	city.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_verify_display(city._sub_vp.render_target_update_mode == SubViewport.UPDATE_WHEN_VISIBLE, "foreground rendering resumed")
	await _phone_map_check(game, city)
	await _foldable_layout_check(game, city)
	await _phone_shelf_check(game)
	_verify_display(_saved_shots.size() == 7, "all seven captures written")
	game.queue_free()
	await process_frame
	_verify_display(not UiWidgets._master_nav_cb.is_valid(), "shelf navigation released on exit")
	if _layout_violations.is_empty():
		print("[DISPLAY_OK] checks=%d screenshots=%d" % [_layout_checks, _saved_shots.size()])
	quit(0 if _layout_violations.is_empty() else 1)


func _process(_delta: float) -> bool:
	_frame += 1
	if _display_check:
		if _frame == 1:
			_run_display_check.call_deferred()
		return false
	if _frame == 1:
		# P0-5：固定设计基准逻辑视口（perf-baseline.json 的 resolution = 1366×820）。
		# 探针窗口会被机器屏幕尺寸裁切（例如 1366×768 的屏幕放不下 1366×820 的窗口），
		# 在 stretch aspect=expand 下逻辑视口会被横向拉宽成 1457×820，布局门禁与截图都不是设计基准。
		# 这里显式钉住 content_scale 并改用 KEEP（窗口不够大时留黑边），让逻辑视口恒等于设计基准。
		root.content_scale_size = Vector2i(1366, 820)
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		var packed: PackedScene = load("res://scenes/main.tscn")
		_main = packed.instantiate()
		root.add_child(_main)
		# 探针截图需不受执行机器当前时钟昼夜影响：auto 模式固定在正午日景，夜景由 02b 显式切 night
		var cv_init: Control = _main.get("_city_view")
		if cv_init != null:
			cv_init.set("use_system_clock_sky", false)
	elif _frame == 6:
		_save_shot("01_start.png")
		_main.call("_select_protagonist", "speculator")
		_main.call("_on_start_new_game")
	elif _frame == 7:
		# 01b 开局引导卡三段式（先隐藏开场 toast，否则引导卡按互斥规则不可见）
		# 注：截图取的是上一帧的渲染结果，所以状态要提前一帧布置
		var tp: Control = _main.get("_toast_panel")
		if tp != null:
			tp.visible = false
		_main.call("_refresh_guide_card")
	elif _frame == 8:
		var gc_r: Control = _main.get("_guide_card")
		var gw_r: Control = _main.get("_guide_wrap")
		print("[GUIDE_GEOM] card=", gc_r.get_global_rect(), " slot=", gw_r.get_global_rect(), " card_h=", gc_r.size.y, " slot_h=", gw_r.size.y)
		_check_hud_and_dock("start_1984")
		_check_control_bounds("guide_card:start_1984", gc_r)
		_save_shot("01b_guide_card.png")
	elif _frame == 10:
		_main.call("_open_ui_panel", "talent", 1)
	elif _frame == 11:
		# 把引导脉冲定格在峰值，截图才能稳定看到脉冲痕迹（不依赖机器帧率）
		_freeze_pulse_at_peak(_find_button_by_substr(_main.get("_panels"), "招入研发"))
	elif _frame == 12:
		# 01c 面板顶部「当前目标」细条 + 目标按钮脉冲高亮
		_check_open_panel("talent")
		_save_shot("01c_guide_goal_strip.png")
		_main.get("_panels").call("close_panel", true)
	elif _frame == 14:
		# 02 抓取最纯粹的 1984-01 清爽起步大地图（真 3D 建筑模型日景）
		_save_shot("02_city_map.png")
		_main.get("_city_view").call("set_sky_mode", "night")
	elif _frame == 16:
		# 02b 抓取真 3D 建筑模型月夜璀璨实景
		_save_shot("02b_city_map_night.png")
		_main.get("_city_view").call("set_sky_mode", "auto")
		var st: GameState = _main.get("state")
		var dt: DataLoader = _main.get("data")
		var cands: Array = TalentSim.available_candidates(st, dt)
		TalentSim.hire_talent(st, dt, int(cands[0]["id"]), "lab")
		TalentSim.hire_talent(st, dt, int(cands[1]["id"]), "sales")
		MarketSim.sign_agency(st, dt, 58, 40)
		MarketSim.sign_agency(st, dt, 59, 40)
		OperationsSim.start_project(st, dt, 0, "华德文字 1.0", [3, 3, 4])
		_main.call("_on_advance_month")
		_main.call("_on_advance_month")
		_main.get("_city_view").call("set_selected_landmark", 0)
		_main.call("_open_ui_panel", "landmark", 0)
	elif _frame == 19:
		# 租入按钮的引导脉冲同样定格在峰值
		_freeze_pulse_at_peak(_find_button_by_substr(_main.get("_panels"), "租入"))
	elif _frame == 20:
		# 03b 地标抽屉内的「当前目标」细条 + 租入按钮脉冲（第 14 帧已打开 id=0 抽屉）
		_save_shot("03b_guide_lease_pulse.png")
	elif _frame == 24:
		_check_open_panel("landmark_drawer")
		_save_shot("03_city_drawer.png")
		_main.get("_panels").call("close_panel")
		_main.call("_switch_main_view", "office")
	elif _frame == 33:
		# 月结弹窗可能在关闭地标抽屉后重新排队弹出；先清空通知并强制关闭，确保截图是真正的总部内景。
		_main.get("_notice_queue").clear()
		_main.get("_panels").call("close_panel", true)
		_main.call("_switch_main_view", "office")
	elif _frame == 34:
		_save_shot("04_office_interior.png")
		_main.call("_open_ui_panel", "research")
	elif _frame == 44:
		_check_open_panel("research")
		_save_shot("05_research_workshop.png")
		var st_aw: GameState = _main.get("state")
		st_aw.annual_awards = [{"year": 1984, "rank": 3, "bonus_cash": 55000, "awards": ["年度最佳自研科技奖（华德文字 1.0）", "中关村商业领航者"]}]
		_main.call("_open_ui_panel", "report")
	elif _frame == 54:
		_check_open_panel("report")
		_save_shot("06_report_chart.png")
		_main.get("_panels").set("_market_tab", 2)
		_main.call("_open_ui_panel", "market")
	elif _frame == 64:
		_check_open_panel("market")
		_save_shot("07_market_catalog.png")
		# 08 展示【友商名将录 · 挖角】页签（清晰展示每位传奇大佬供职于各自真实公司，不在普通人才市场）
		_main.call("_open_ui_panel", "talent", 2)
	elif _frame == 74:
		_save_shot("08_talent_portraits.png")
		# 09 展示 1984 银行信贷中心（股市筹建中历史预告），或 1991 开市后股市终端；这里展示 1991 刚开市首批 6 股 + IPO 预告
		var st_s: GameState = _main.get("state")
		st_s.year = 1991
		st_s.month = 1
		StockSim.buy_stock(st_s, int(st_s.stocks[0]["id"]), 500)
		_main.call("_open_ui_panel", "stocks")
	elif _frame == 84:
		_check_open_panel("stocks")
		_save_shot("09_stocks_terminal.png")
		var st_r: GameState = _main.get("state")
		var dt_r: DataLoader = _main.get("data")
		var rng_r: RandomNumberGenerator = RandomNumberGenerator.new()
		rng_r.seed = 42
		RivalrySim.run_spy_operation(st_r, dt_r, "market_intel", rng_r)
		st_r.active_lawsuits.append({"id": 77, "kind": "plaintiff", "opponent": "思维发展公司", "reason": "抄袭盗版【华德文字 1.0】核心代码", "claim_amount": 120000, "months_left": 3})
		_main.call("_open_ui_panel", "rivalry")
	elif _frame == 94:
		_save_shot("10_rivalry_law.png")
		var st2: GameState = _main.get("state")
		var dt2: DataLoader = _main.get("data")
		st2.pending_era_event = dt2.era_events[0].duplicate(true)
		_main.call("_open_ui_panel", "era_event")
	elif _frame == 104:
		_check_open_panel("era_event")
		_save_shot("11_era_event.png")
		_main.call("_open_ui_panel", "ending")
	elif _frame == 114:
		_check_open_panel("ending")
		_save_shot("12_ending_hof.png")
		# 额外抓取 2024 现代算力时代货架（实测 cat_17..20 现代科技图标在真实 UI 中的渲染！）
		var st3: GameState = _main.get("state")
		st3.year = 2024
		st3.month = 6
		st3.turn_index = (2024 - 1984) * 12 + 5
		_main.get("_panels").set("_market_tab", 2)
		_main.call("_open_ui_panel", "market")
	elif _frame == 124:
		_save_shot("13_modern_2024_catalog.png")
		_main.get("_panels").call("close_panel")
		var st4: GameState = _main.get("state")
		st4.office_tier = 3
		st4.ipo_completed = true
		_main.call("_switch_main_view", "office")
	elif _frame == 134:
		_save_shot("14_office_tier3_penthouse.png")
		# 15. 开场 43 年历史横向长卷（跳转至 38% 黄金年代构图）
		_main.call("_show_intro_scroll")
		var intro_ov: Control = _main.get("_intro_overlay")
		if intro_ov != null:
			intro_ov.call("jump_to_progress", 0.38)
	elif _frame == 142:
		_save_shot("15_intro_scroll.png")
		var intro_ov2: Control = _main.get("_intro_overlay")
		if intro_ov2 != null:
			intro_ov2.call("_finish")
		# 16. 《中关村商报》完整月刊头版（先推进 1 月确保有鲜活战报）
		_main.call("_open_ui_panel", "newspaper")
	elif _frame == 150:
		_check_open_panel("newspaper")
		_save_shot("16_newspaper_gazette.png")
		# 17. 我的在售货架（实测品类市占率与头号劲敌竞争条）
		_main.get("_panels").set("_market_tab", 0)
		_main.call("_open_ui_panel", "market")
	elif _frame == 158:
		_save_shot("17_shelf_market_share.png")
		# 18. NPC 员工主动敲门汇报职场对话弹窗（展示高清大肖像 + 个性标签 + 老板决策）
		var st5: GameState = _main.get("state")
		var mem0: Dictionary = st5.staff[0] if not st5.staff.is_empty() else {"id": 1, "name": "方凌霄", "gender": "男", "tech_skill": 93, "biz_skill": 89, "loyalty": 62, "monthly_salary": 720, "legendary": true}
		st5.pending_npc_event = {
			"kind": "poach_crisis",
			"staff_id": int(mem0.get("id", 1)),
			"staff_name": String(mem0.get("name", "方凌霄")),
			"staff_member": mem0.duplicate(true),
			"title": "【核心人才告急】%s 遭五通科技公司重金挖角！" % String(mem0.get("name", "方凌霄")),
			"dialogue": "“老板，五通科技刚刚私下找到我，开出翻倍月薪邀请我过去带队。我心里其实还想留在 %s 干一番大事业，您看……”" % st5.company_name,
			"choices": [
				{"label": "立刻加薪 +20% 并发留任奖金（¥4,000）", "desc": "支付 ¥4,000 奖金并涨薪，忠诚度大涨 +22，彻底打消跳槽念头。", "action": "retain_paid", "cost": 4000},
				{"label": "谈创业愿景与未来股权（不花现金）", "desc": "以情动人：声望高时可省钱稳住（忠诚 +6），但若忠诚过低可能当场离职！", "action": "retain_talk", "cost": 0},
			],
		}
		_main.call("_open_ui_panel", "npc_event")
	elif _frame == 166:
		_save_shot("18_npc_dialogue_event.png")
		# 19. 办公室一对一与员工交谈互动面板
		var st6: GameState = _main.get("state")
		var tid_show: int = int(st6.staff[0]["id"]) if not st6.staff.is_empty() else 0
		_main.call("_open_ui_panel", "staff_chat", tid_show)
	elif _frame == 174:
		_save_shot("19_staff_chat_interaction.png")
		# 20. 登门拜访中关村友商掌门商业谈判面板
		var st7: GameState = _main.get("state")
		var rid_show: int = int(st7.rivals[0]["id"]) if not st7.rivals.is_empty() else 0
		_main.call("_open_ui_panel", "rival_interact", rid_show)
	elif _frame == 182:
		_save_shot("20_rival_ceo_diplomacy.png")
		# 21. 生产工厂 · 自有硬件量产与 OEM 硬件代工中心（租入名副其实的 id=2 华成无线电产业基地）
		var st8: GameState = _main.get("state")
		var dt8: DataLoader = _main.get("data")
		st8.cash = maxi(st8.cash, 200000)
		EstateSim.lease_landmark(st8, dt8, 2, "factory")
		_main.call("_open_ui_panel", "factory")
	elif _frame == 190:
		_check_open_panel("factory")
		_save_shot("21_factory_oem_hub.png")
		# 22. 1998 年全城 14 地标 + 8 块可拍空地（含 1 块我方囤地 + 1 座空地自建大厦）的 36x36 中关村科创城全景天际线
		_main.get("_panels").call("close_panel")
		var st9: GameState = _main.get("state")
		var dt9: DataLoader = _main.get("data")
		st9.year = 1998
		st9.month = 6
		st9.cash = maxi(st9.cash, 1800000)
		EstateSim.buy_vacant_land(st9, dt9, 14)
		EstateSim.develop_vacant_land(st9, dt9, 15, "lab")
		_main.call("_switch_main_view", "city")
		var cv9: Control = _main.get("_city_view")
		cv9.call("refresh_3d_buildings")
		cv9.call("set_camera_preset", "overview", false)
	elif _frame == 198:
		_save_shot("22_city_map_1998_full.png")
		# 23. 2022 年 AI 科创未来城全景（验证 43 年城市动态演进：高架地铁 4 号线、玻璃塔楼群、流光天际线）
		var st10: GameState = _main.get("state")
		st10.year = 2022
		st10.month = 6
		_main.call("_sync_all_views")
		var cv10: Control = _main.get("_city_view")
		cv10.call("refresh_3d_buildings")
		cv10.call("set_camera_preset", "overview", false)
	elif _frame == 199:
		# 24 起步完成反馈卡（强制把 4 步全部置为完成，状态提前一帧布置：截图取上一帧渲染）
		var st_done: GameState = _main.get("state")
		if st_done.staff.is_empty():
			st_done.staff.append({"id": 1, "name": "测试员", "room": "lab", "loyalty": 80, "monthly_salary": 600})
		if st_done.agencies.is_empty():
			st_done.agencies.append({"pid": 58, "name": "测试代理", "stock": 10, "months_left": 12, "cost_price": 500, "sell_price": 750, "max_price": 1000, "category_id": 0, "quality": 50})
		if st_done.active_projects.is_empty() and st_done.own_products.is_empty():
			st_done.active_projects.append({"id": 1, "name": "测试项目", "category_id": 0, "progress": 10.0, "focus": [4, 3, 3]})
		while st_done.owned_sites.size() < 2:
			st_done.owned_sites.append({"landmark_id": st_done.owned_sites.size(), "name": "测试楼", "mode": "rent", "role": "store", "level": 1, "staff_capacity": 16, "store_capacity": 90, "monthly_rent": 2000})
		_main.set("_onboarding_done_shown", false)
		_main.call("_refresh_guide_card")
	elif _frame == 200:
		_save_shot("24_guide_done_card.png")
		_main.get("_guide_card").visible = false
	elif _frame == 205:
		# 打开筛选下拉，供下一帧的越界检查覆盖（下拉默认收起，不打开就查不到）
		_main.call("_toggle_map_filter_popup", true)
	elif _frame == 206:
		# 分层渲染统计（Task 7）：与 Task 1 的 [RENDER_BASELINE] 同探针、同二进制、同命令对比。
		# 前缀字段与任务书 Step 4 的格式完全一致；尾部追加的是「对比必需的额外计数」：
		#   · city_*_us  : 动态层各自的 GDScript 提交耗时（任务书的对比口径要用「动态层 draw_usec + 父层 usec」）
		#   · city_*_req : 静态层的「重绘请求」次数（headless 下 static_draw_count 恒不变，看请求数才准）
		var cv_s: Control = _main.get("_city_view")
		var ov_s: Control = _main.get("_office_view")
		var perf_gate_ok: bool = true
		if cv_s != null and ov_s != null:
			var mq_s: Node3D = cv_s.get("_maquette")
			var svp_s: SubViewport = cv_s.get("_sub_vp")
			var os_s: Control = ov_s.get("_static_layer")
			if mq_s != null and svp_s != null and os_s != null:
				var br_s: Node3D = mq_s.get("_buildings_root")
				var b_cnt: int = br_s.get_child_count() if br_s != null else 0
				var lbl_draws_n: int = int(cv_s.get("labels_draw_count"))
				var off_req_n: int = int(os_s.get("static_redraw_requests"))
				print("[RENDER_STATS] 3d_blocks=%d 3d_labels=%d subvp=%dx%d labels_draws=%d office_static=%d office_static_req=%d probe_frames=%d" % [
					b_cnt,
					(mq_s.call("get_map_label_anchors") as Array).size(),
					svp_s.size.x,
					svp_s.size.y,
					lbl_draws_n,
					int(os_s.get("static_draw_count")),
					off_req_n,
					_frame,
				])
				if FileAccess.file_exists("res://perf-baseline.json"):
					var pb_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://perf-baseline.json"))
					if pb_raw is Dictionary:
						var bud: Dictionary = (pb_raw as Dictionary).get("budgets", {}) as Dictionary
						var max_ld: int = int(bud.get("max_labels_draws_in_probe", 32))
						var max_os: int = int(bud.get("max_office_static_redraws", 4))
						var max_lv: int = int(bud.get("max_layout_violations", 0))
						if lbl_draws_n > max_ld or off_req_n > max_os or _layout_violations.size() > max_lv:
							perf_gate_ok = false
							printerr("[PERF_GATE_FAIL] labels_draws=%d/%d office_static_req=%d/%d layout_violations=%d/%d" % [lbl_draws_n, max_ld, off_req_n, max_os, _layout_violations.size(), max_lv])
						else:
							print("[PERF_GATE_OK] labels_draws=%d<=%d office_static_req=%d<=%d layout_violations=%d<=%d" % [lbl_draws_n, max_ld, off_req_n, max_os, _layout_violations.size(), max_lv])
		_check_hud_and_dock("late_2022")
		_check_map_overlays("late_2022")
		_main.call("_toggle_map_filter_popup", false)
		_save_shot("23_city_map_2022_future.png")
		_perf_gate_ok = perf_gate_ok
	elif _frame == 207:
		# 24. 2020 年商战中心 Tab 3「平台开放生态 + 全球化出海远征 + 行业标准」实机截图
		var st_u5: GameState = _main.get("state") as GameState
		st_u5.year = 2020
		st_u5.month = 6
		st_u5.turn_index = (2020 - 1984) * 12 + 5
		st_u5.cash = maxi(st_u5.cash, 90000000)
		st_u5.reputation = maxi(st_u5.reputation, 85)
		st_u5.ecosystem_level = 1
		st_u5.ecosystem_devs = 140
		st_u5.ecosystem_revenue_total = 3200000
		st_u5.overseas_markets = ["sea"]
		st_u5.overseas_revenue_total = 4800000
		if st_u5.own_products.size() < 2:
			st_u5.own_products.append({"id": 9201, "name": "中关村云枢 OS", "category_id": 0, "weighted_score": 88, "obsolete": false, "stock": 200, "age_months": 6, "unit_cost": 500, "sell_price": 1500})
			st_u5.own_products.append({"id": 9202, "name": "海淀智算底座", "category_id": 1, "weighted_score": 86, "obsolete": false, "stock": 200, "age_months": 4, "unit_cost": 600, "sell_price": 1800})
		st_u5.standard_wars = [{
			"id": "std_2019_probe", "name": "云智算与大模型开放算力标准", "cats": [0, 1], "start_turn": st_u5.turn_index - 4, "end_turn": st_u5.turn_index + 8,
			"status": "active", "mode": "fund", "fund": 800000, "p_score": 64.0, "r_score": 36.0, "share": 0.64, "winner": "", "loser_until": -1,
		}]
		_main.call("_open_ui_panel", "rivalry", 3)
	elif _frame == 214:
		_check_open_panel("rivalry_eco_overseas")
		_save_shot("24_rivalry_eco_overseas.png")
		_main.get("_panels").call("close_panel", true)
	elif _frame == 216:
		# 25. 2014 智算与全球生态时代跃迁过场动画（展开 0.7s 后实机截图）
		var cel_u5: Control = _main.get("_celebration") as Control
		if cel_u5 != null and cel_u5.has_method("play_era_transition"):
			cel_u5.set("allow_headless_preview", true)
			cel_u5.call("play_era_transition", {
				"era_idx": 3,
				"from_year": 2013,
				"to_year": 2014,
				"art_key": "era_2010s",
				"title": "城市风貌跃迁 · 2014 智算与全球生态时代",
				"subtitle": "中关村迈入云智算与全球化未来：超塔冠顶灯带、新能源车流与低空自主无人机闪耀全城！",
				"highlights": [
					"3D 街区升级：青金冠顶地标塔楼、光伏阵与低空无人机巡航刷新城市天际线",
					"后期新引擎：解锁【平台开放生态（Lv1–3）】与【全球化出海远征（2016+）】",
					"时代主旋律：云计算、政企信创与大模型算力生态决战终局榜单",
				],
			})
		_era_shot_active = true
		_era_shot_elapsed = 0.0
	elif _era_shot_active and not _era_shot_saved:
		_era_shot_elapsed += _delta
		var cel_chk: Control = _main.get("_celebration") as Control
		var stg_chk: Control = cel_chk.get("_stage") as Control if cel_chk != null else null
		var cards_ready: bool = false
		if stg_chk != null and stg_chk.get_child_count() > 0:
			var panel_cnt: int = 0
			var opaque_cnt: int = 0
			for ch_e in stg_chk.get_children():
				if ch_e is PanelContainer:
					panel_cnt += 1
					if (ch_e as PanelContainer).modulate.a >= 0.95:
						opaque_cnt += 1
			cards_ready = (panel_cnt >= 3 and opaque_cnt == panel_cnt)
		var cel_done: bool = (cel_chk == null or not bool(cel_chk.call("is_playing")))
		if (_era_shot_elapsed >= 0.72 and cards_ready) or _era_shot_elapsed >= 4.8 or cel_done:
			_era_shot_saved = true
			_save_shot("25_era_transition_cutscene.png")
			return false
	elif _era_shot_saved and not _commercial_started:
		_commercial_started = true
		call_deferred("_capture_commercial_scene")
	elif _saved_shots.has("26_commercial_scene.png") and not _challenge_started:
		_challenge_started = true
		call_deferred("_capture_challenge_select")
	elif _saved_shots.has("27_challenge_select.png") and not _finish_requested:
		# 等新增面板与启动页都完成截图后，再采样稳态性能并退出。
		_finish_requested = true
		call_deferred("_finish_steady_and_quit")
	return false


func _capture_commercial_scene() -> void:
	# 挑战目标与待处理现场同时出现；先清掉探针前段的主线测试弹窗。
	var st_c: GameState = _main.get("state") as GameState
	st_c.scenario_id = "commercial_supply"
	st_c.pending_era_event = {}
	st_c.pending_npc_event = {}
	st_c.story_flags["commercial_pending"] = CommercialSim.build_commercial_event(st_c, _main.get("data") as DataLoader)
	_main.call("_open_ui_panel", "commercial")
	await _wait_frames(3)
	_save_shot("26_commercial_scene.png")


func _capture_challenge_select() -> void:
	# 三个时代挑战的启动选择页。
	_main.get("_panels").close_panel(true)
	_main.get("_start_screen").visible = true
	_main.call("_select_scenario", "commercial_supply")
	_main.call("_set_start_wizard_step", 1)
	await _wait_frames(3)
	_save_shot("27_challenge_select.png")
	_main.get("_start_screen").visible = false


func _finish_steady_and_quit() -> void:
	await _measure_steady_perf()
	# Godot 4.3 实机兼容回归：爆款停顿必须恢复全局倍速，否则后续面板动画会全部慢放。
	_main.call("_trigger_blockbuster_hitstop")
	await _wait_frames(30)
	_verify_display(is_equal_approx(Engine.time_scale, 1.0), "blockbuster hitstop restores Engine.time_scale to 1.0")
	var vp_final: Vector2 = _viewport_size()
	# P0-5：逻辑视口必须等于设计基准，否则截图与布局结论不可比（此前会静默跑在 1457×820 上）
	if FileAccess.file_exists("res://perf-baseline.json"):
		var pb_v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://perf-baseline.json"))
		if pb_v is Dictionary:
			var res_s: String = String((pb_v as Dictionary).get("resolution", "1366x820"))
			var res_parts: PackedStringArray = res_s.split("x")
			if res_parts.size() == 2:
				var want_w: float = float(res_parts[0])
				var want_h: float = float(res_parts[1])
				if absf(vp_final.x - want_w) > 0.5 or absf(vp_final.y - want_h) > 0.5:
					var vmsg: String = "viewport res=%dx%d expected=%dx%d" % [int(round(vp_final.x)), int(round(vp_final.y)), int(want_w), int(want_h)]
					_layout_violations.append(vmsg)
					printerr("[LAYOUT_VIOLATION] " + vmsg)
	if _saved_shots.size() != EXPECTED_SHOTS:
		printerr("[FAIL] Saved %d of %d distinct screenshots" % [_saved_shots.size(), EXPECTED_SHOTS])
		quit(1)
		return
	if _layout_violations.is_empty() and _perf_gate_ok:
		print("[LAYOUT_OK] res=%dx%d checks=%d" % [int(round(vp_final.x)), int(round(vp_final.y)), _layout_checks])
		print("[PASS] Captured all %d real OpenGL screenshots cleanly." % _saved_shots.size())
	else:
		printerr("[LAYOUT_FAIL] res=%dx%d checks=%d violations=%d perf_gate_ok=%s" % [int(round(vp_final.x)), int(round(vp_final.y)), _layout_checks, _layout_violations.size(), str(_perf_gate_ok)])
		printerr("[FAIL] Render probe failed layout or perf baseline gate.")
	quit(0 if (_layout_violations.is_empty() and _perf_gate_ok) else 1)
