class_name GamePanels
extends Control

signal state_changed(toast_msg: String)
signal panel_opened(panel_id: String)
signal panel_closed()
signal sfx_requested(kind: String)
signal save_slot_requested(slot: int)
signal load_slot_requested(slot: int)
signal restart_requested()
signal map_landmark_requested(landmark_id: int, hint_msg: String)
signal map_view_requested(hint_msg: String)
signal office_view_requested()
signal settings_changed()
signal replay_intro_requested()
signal quit_app_requested()
signal product_launched_in_ui(product_dict: Dictionary, early_ship: bool)
signal ipo_completed_in_ui(raised_cash: int, venue: String)

var data: DataLoader = null
var _layout_columns := 0
var state: GameState = null
var audio: AudioSynth = null

var _guide_goal_label: String = ""
var _guide_goal_panel: String = ""
var _guide_target_key: String = ""
var _guide_pulsed_key: String = ""
var _guide_step_idx: int = 0
var _guide_step_total: int = 4
var _guide_goal_hint: String = ""
var _guide_goal_why: String = ""
var _guide_goal_goto: String = "panel"
var _guide_goal_arg: int = -1
var _guide_panel_entered_step: int = 0

var _backdrop: ColorRect = null
var _backdrop_shader_mat: ShaderMaterial = null
var _close_tw: Tween = null
var _modal_center: CenterContainer = null
var _modal_card: PanelContainer = null
var _modal_hdr_panel: PanelContainer = null
var _modal_icon_wrap: PanelContainer = null
var _modal_icon: TextureRect = null
var _modal_title: Label = null
var _modal_sub: Label = null
var _modal_ctx_pill: PanelContainer = null
var _modal_ctx_lbl: Label = null
var _close_btn: Button = null
var _modal_scroll: ScrollContainer = null
var _modal_body: VBoxContainer = null
var _modal_fade_overlay: TextureRect = null
var _modal_action_margin: MarginContainer = null
var _modal_action_host: VBoxContainer = null

var _drawer_card: PanelContainer = null
var _drawer_scroll: ScrollContainer = null
var _drawer_body: VBoxContainer = null

var _current_panel: String = ""
var _current_arg: int = -1
var _estate_tab: int = 0
var _build_rush_mode: bool = false
var _market_tab: int = 0
var _reset_md_scroll_next: bool = false
var _talent_tab: int = 1
var _poach_target_room: String = "lab"
var _rivalry_tab: int = 0
var _hof_tab: int = 0
var _report_tab: int = 0
var _rd_selected_cat: int = 0
var _rd_tab: int = 0
var _rd_budget_tier: int = 1
var _rd_route: int = 1
var _rd_focus: Array = [3, 3, 4]
var _rd_name_edit: LineEdit = null
var _rd_name_draft: String = ""
var _rd_lead_id: int = -1
var _rd_retire_prev: bool = false
var _selected_stock_id: int = 0
var _selected_foundry_id: String = ""
var _newspaper_idx: int = 0
var _opened_msec: int = 0
var _notice_payload: Dictionary = {}
var _notice_remaining: int = 0


func set_guide_goal(label: String, panel_id: String, target_key: String, step_idx: int = 0, step_total: int = 4, hint: String = "", why: String = "", panel_arg: int = -1, goto_mode: String = "panel") -> void:
	# 目标未变则原地不动：避免每次状态变更都拆掉重建细条节点（节点身份丢失会打断其上挂着的动画）
	if label == _guide_goal_label and panel_id == _guide_goal_panel and target_key == _guide_target_key and step_idx == _guide_step_idx and hint == _guide_goal_hint and why == _guide_goal_why and panel_arg == _guide_goal_arg and goto_mode == _guide_goal_goto:
		return
	_guide_goal_label = label; _guide_goal_panel = panel_id; _guide_target_key = target_key
	_guide_step_idx = step_idx; _guide_step_total = maxi(1, step_total)
	_guide_goal_hint = hint; _guide_goal_why = why; _guide_goal_arg = panel_arg; _guide_goal_goto = goto_mode
	_sync_guide_goal_strip()

func request_map_for_role(role: String, lease_only: bool = false) -> void:
	_goto_map_for_role(role, lease_only)

func _guide_handoff_active() -> bool:
	if state == null or state.guide_paused or _guide_panel_entered_step <= 0:
		return false
	return _guide_goal_panel != _current_panel and (_guide_step_idx == 0 or _guide_step_idx > _guide_panel_entered_step)

func _should_show_guide_strip() -> bool:
	if _current_panel == "market" and _market_tab in [2, 3] and MarketSourcingView.compact_layout(_modal_body) and not _guide_handoff_active():
		return false
	if _current_panel == "market" and _guide_target_key == "check_stock" and _market_tab != 0:
		return false
	return (not _guide_goal_label.is_empty() and _guide_goal_panel == _current_panel) or _guide_handoff_active()

func _build_guide_goal_strip() -> Control:
	var is_ho: bool = _guide_handoff_active()
	var btn_lbl: String = ""
	if is_ho:
		if _guide_goal_label.is_empty(): btn_lbl = "返回推进首月 →"
		elif _guide_goal_goto == "map": btn_lbl = "去地图扩店 →"
		else:
			var pmap: Dictionary = {"market": "前往卖场 →", "research": "前往研发 →", "talent": "前往人才 →"}
			btn_lbl = String(pmap.get(_guide_goal_panel, "前往下一步 →"))
	return UiWidgets.make_guide_goal_strip({
		"is_handoff": is_ho, "is_narrow": _is_drawer_panel(_current_panel),
		"label": ("起步完成！关闭窗口点「推进1月」结算首月" if (is_ho and _guide_goal_label.is_empty()) else (("下一步：" + _guide_goal_label) if is_ho else _guide_goal_label)),
		"why": _guide_goal_why, "hint": _guide_goal_hint,
		"step_idx": _guide_step_idx, "step_total": _guide_step_total, "action_label": btn_lbl,
	}, func() -> void:
		if _guide_goal_label.is_empty(): close_panel()
		elif _guide_goal_goto == "map": request_map_for_role("store", true)
		else: open_panel(_guide_goal_panel, _guide_goal_arg)
	)

func _guide_pulse(b: Button, key: String) -> void:
	var alternate := _guide_target_key == "hire_lab" and key == "sign_agency" and state != null and state.challenge_mode != "pure_rd" and state.agencies.is_empty()
	if key.is_empty() or (key != _guide_target_key and not alternate) or _guide_pulsed_key == key:
		return
	_guide_pulsed_key = key
	UiWidgets.pulse_highlight(b)

func _sync_guide_goal_strip() -> void:
	if not visible: return
	var host: VBoxContainer = _drawer_body if _is_drawer_panel(_current_panel) else _modal_body
	if host == null: return
	for ch in host.get_children():
		if ch.has_meta("guide_goal_strip"):
			host.remove_child(ch); ch.call_deferred("queue_free")
	if not _should_show_guide_strip(): return
	var strip: Control = _build_guide_goal_strip()
	host.add_child(strip)
	host.move_child(strip, 0)


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# v3.0 双层交互容器：根节点透传鼠标，由 _backdrop 按 L1(非模态抽屉)/L2(底栏直切)/强制弹窗分层控制
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = ThemeFactory.COL_SCRIM
	_backdrop.gui_input.connect(_on_backdrop_input)
	# 磨砂玻璃底层：独立材质实例（抽屉模式会把模糊关掉，不能与别的节点共享）
	if ResourceLoader.exists("res://assets/shaders/frosted_backdrop.gdshader"):
		var bd_mat: ShaderMaterial = ShaderMaterial.new()
		bd_mat.shader = load("res://assets/shaders/frosted_backdrop.gdshader")
		_backdrop.material = bd_mat
	add_child(_backdrop)

	_modal_center = CenterContainer.new()
	_modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_modal_center)

	_modal_card = UiWidgets.BrassModalShell.new(ThemeFactory.COL_SURFACE, 6, 6)
	_modal_card.custom_minimum_size = Vector2(880, 560)
	_modal_center.add_child(_modal_card)

	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 0)
	_modal_card.add_child(rv)

	_modal_hdr_panel = PanelContainer.new()
	rv.add_child(_modal_hdr_panel)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	_modal_hdr_panel.add_child(hdr)

	_modal_icon_wrap = PanelContainer.new()
	_modal_icon_wrap.custom_minimum_size = Vector2(44, 44)
	_modal_icon_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(_modal_icon_wrap)
	_modal_icon = TextureRect.new()
	_modal_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_modal_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_modal_icon.custom_minimum_size = Vector2(34, 34)
	_modal_icon_wrap.add_child(_modal_icon)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	hdr.add_child(title_box)

	_modal_title = UiWidgets.make_label("", 20, ThemeFactory.COL_TEXT, true)
	_modal_title.clip_text = true
	_modal_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_box.add_child(_modal_title)
	_modal_sub = UiWidgets.make_label("", 12, ThemeFactory.COL_TEXT_SUB)
	_modal_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_sub.clip_text = true
	_modal_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_box.add_child(_modal_sub)

	_modal_ctx_pill = PanelContainer.new()
	_modal_ctx_pill.visible = false
	_modal_ctx_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_modal_ctx_pill.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 12, 6))
	_modal_ctx_lbl = UiWidgets.make_label("", 12, ThemeFactory.COL_TEXT, true)
	_modal_ctx_pill.add_child(_modal_ctx_lbl)
	hdr.add_child(_modal_ctx_pill)

	_close_btn = Button.new()
	_close_btn.text = "✕"
	_close_btn.tooltip_text = "关闭当前窗口 (Esc)"
	_close_btn.custom_minimum_size = Vector2.ONE * ThemeFactory.eff_btn_height(36)
	_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	_close_btn.add_theme_font_size_override("font_size", 16)
	ThemeFactory.style_close_brass_button(_close_btn)
	UiWidgets.attach_button_juice(_close_btn)
	_close_btn.pressed.connect(func() -> void: close_panel())
	hdr.add_child(_close_btn)

	var body_margin: MarginContainer = MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_left", 20)
	body_margin.add_theme_constant_override("margin_right", 20)
	body_margin.add_theme_constant_override("margin_top", 14)
	body_margin.add_theme_constant_override("margin_bottom", 14)
	rv.add_child(body_margin) # 关键操作固定在滚动区外，避免主按钮被长内容挤出首屏。
	_modal_action_margin = MarginContainer.new()
	_modal_action_margin.visible = false
	_modal_action_margin.size_flags_vertical = Control.SIZE_SHRINK_END
	_modal_action_margin.add_theme_constant_override("margin_left", 20)
	_modal_action_margin.add_theme_constant_override("margin_right", 20)
	_modal_action_margin.add_theme_constant_override("margin_bottom", 12)
	rv.add_child(_modal_action_margin)
	var action_panel: PanelContainer = PanelContainer.new()
	action_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_BORDER_LIGHT, 10, 1, 12, 8))
	_modal_action_margin.add_child(action_panel)
	_modal_action_host = VBoxContainer.new()
	_modal_action_host.add_theme_constant_override("separation", 6)
	action_panel.add_child(_modal_action_host)
	var scroll_wrap: Control = Control.new()
	scroll_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_wrap.clip_contents = true
	body_margin.add_child(scroll_wrap)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiWidgets.configure_scroll(scroll)
	scroll_wrap.add_child(scroll)
	_modal_scroll = scroll
	# 显式登记唯一正确的滚动容器，供卖场/人才分页器复位使用。
	UiWidgets.register_modal_scroll(scroll)

	_modal_body = VBoxContainer.new()
	_modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_constant_override("separation", 11)
	scroll.add_child(_modal_body)

	_modal_fade_overlay = UiWidgets.make_scroll_fade_overlay(ThemeFactory.COL_MODAL_CANVAS, 14.0)
	scroll_wrap.add_child(_modal_fade_overlay)

	_drawer_card = UiWidgets.BrassModalShell.new(ThemeFactory.COL_SURFACE, 14, 12)
	_drawer_card.visible = false
	add_child(_drawer_card)

	var d_scroll: ScrollContainer = ScrollContainer.new()
	d_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiWidgets.configure_scroll(d_scroll)
	_drawer_card.add_child(d_scroll)
	_drawer_scroll = d_scroll

	var d_pad: MarginContainer = MarginContainer.new()
	d_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_pad.add_theme_constant_override("margin_left", 6)
	d_pad.add_theme_constant_override("margin_right", 6)
	d_scroll.add_child(d_pad)
	_drawer_body = VBoxContainer.new()
	_drawer_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_body.add_theme_constant_override("separation", 6)
	d_pad.add_child(_drawer_body)

	get_viewport().size_changed.connect(_on_vp_size_changed)


func _on_vp_size_changed() -> void:
	if visible:
		_sync_overlay_geometry()
		if ThemeFactory.touch_mode_active and _current_panel in ["settings", "report", "stocks", "ending", "rivalry", "hall_of_fame"]:
			_refit_columns.call_deferred()


func _refit_columns() -> void:
	# 折叠时尺寸和 UI 缩放可能分开发出通知。只用最终宽度重排按列构建的页面。
	if visible and _layout_columns != ThemeFactory.responsive_grid_columns(get_viewport_rect().size.x):
		refresh()


func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or (kev.keycode != KEY_UP and kev.keycode != KEY_DOWN):
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var foc: Control = vp.gui_get_focus_owner()
	if foc is LineEdit or foc is TextEdit:
		return
	if UiWidgets.step_master_nav(-1 if kev.keycode == KEY_UP else 1):
		vp.set_input_as_handled()


func _is_drawer_panel(pid: String) -> bool: return pid == "landmark" or V37PanelRegistry.is_v37_drawer(pid)
func is_drawer_open() -> bool: return visible and _is_drawer_panel(_current_panel)
func _fit_master_detail_layout() -> void:
	if _modal_body == null or _is_drawer_panel(_current_panel): return
	var has_action := _modal_action_margin != null and _modal_action_margin.visible
	if not UiWidgets.fit_master_detail_layout(_modal_body, _modal_card.custom_minimum_size.y, has_action): return
	if _modal_fade_overlay != null: _modal_fade_overlay.visible = false
var _safe_insets := Vector4.ZERO
func set_safe_insets(insets: Vector4) -> void:
	_safe_insets = insets; set_meta(&"popup_safe_insets", insets)
	if visible and _modal_center != null: _sync_overlay_geometry()


func _sync_overlay_geometry() -> void:
	# 折叠时停止旧尺寸的位移动画，避免下一帧把窗口拉回旧坐标。
	UiWidgets.cancel_slide_in(_modal_center)
	_cancel_drawer_entry()
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(1366.0, 820.0)
	var is_drawer_geom: bool = _is_drawer_panel(_current_panel)
	var keep_dock_open: bool = (not is_drawer_geom) and (not is_mandatory_panel()) and not (_current_panel in ["product_launch", "important_notice", "monthly_gazette", "exec_brief", "poach_negotiate"])
	var dock_reserve: float = (74.0 if ThemeFactory.touch_mode_active else 66.0) if keep_dock_open else 0.0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.offset_bottom = -(dock_reserve + _safe_insets.w) if keep_dock_open else 0.0
	_modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_center.offset_left = _safe_insets.x
	_modal_center.offset_top = _safe_insets.y
	_modal_center.offset_right = -_safe_insets.z
	_modal_center.offset_bottom = -dock_reserve - _safe_insets.w
	vp -= Vector2(_safe_insets.x + _safe_insets.z, _safe_insets.y + _safe_insets.w)
	if _current_panel == "era_event":
		var era_ch_n: int = (state.pending_era_event.get("choices", []) as Array).size() if state != null else 2
		var era_h: float = 650.0 if era_ch_n >= 3 else 500.0
		_modal_card.custom_minimum_size = Vector2(minf(830.0, vp.x - 100.0), minf(era_h, vp.y - 68.0))
	elif _current_panel == "npc_event":
		var npc_ch_n: int = (state.pending_npc_event.get("choices", []) as Array).size() if state != null else 2
		var npc_h: float = 532.0 if npc_ch_n >= 3 else 438.0
		_modal_card.custom_minimum_size = Vector2(minf(860.0, vp.x - 100.0), minf(npc_h, vp.y - 76.0))
	elif _current_panel == "staff_chat" or _current_panel == "rival_interact":
		_modal_card.custom_minimum_size = Vector2(minf(ThemeFactory.touch_span(820.0, 960.0), vp.x - ThemeFactory.touch_span(100.0, 24.0)), minf(576.0, vp.y - 96.0))
	elif _current_panel == "product_launch":
		_modal_card.custom_minimum_size = Vector2(minf(ThemeFactory.touch_span(920.0, 1000.0), vp.x - ThemeFactory.touch_span(100.0, 24.0)), minf(600.0, vp.y - 88.0))
	elif _current_panel == "monthly_gazette":
		_modal_card.custom_minimum_size = Vector2(minf(964.0, vp.x - 100.0), minf(564.0, vp.y - 88.0))
	elif _current_panel == "exec_brief":
		_modal_card.custom_minimum_size = ExecBriefPanel.modal_size(vp, state)
	elif _current_panel == "poach_negotiate":
		_modal_card.custom_minimum_size = Vector2(UiWidgets.modal_span_width(vp.x, 960.0, 80.0), minf(680.0, vp.y - 84.0))
	elif _current_panel == "important_notice":
		var notice_h: float = clampf(250.0 + float((_notice_payload.get("items", []) as Array).size()) * 108.0, 420.0, 660.0)
		_modal_card.custom_minimum_size = Vector2(minf(1000.0, vp.x - 80.0), minf(notice_h, vp.y - 76.0))
	else:
		var is_md_panel: bool = (_current_panel in ["market", "talent", "estate", "factory"])
		var max_work_h: float = maxf(380.0, vp.y - dock_reserve - 20.0)
		var pref_w: float = 1120.0 if (is_md_panel and vp.x >= 1200.0) else 1080.0
		var pref_h: float = 708.0 if (is_md_panel or (_current_panel in ["stocks", "research", "newspaper", "rivalry"])) else 668.0
		_modal_card.custom_minimum_size = Vector2(UiWidgets.modal_span_width(vp.x, pref_w), minf(pref_h, max_work_h))
	_modal_card.custom_minimum_size.y = minf(_modal_card.custom_minimum_size.y, vp.y - dock_reserve - 12.0)
	_modal_card.size = _modal_card.custom_minimum_size
	_modal_card.pivot_offset = _modal_card.custom_minimum_size * 0.5
	var dw: float = minf(440.0 if ThemeFactory.touch_mode_active else 420.0, vp.x * (0.44 if ThemeFactory.touch_mode_active else 0.36))
	var dh: float = clampf(vp.y - 168.0, 340.0, vp.y - 168.0)
	_drawer_card.size = Vector2(dw, dh)
	_drawer_card.position = Vector2(_safe_insets.x + vp.x - dw - 20.0, _safe_insets.y + 72.0)
	_fit_master_detail_layout()


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	_current_panel = ""
	_current_arg = -1
	_estate_tab = 0
	_build_rush_mode = false
	_market_tab = 0
	_report_tab = 0
	MarketSourcingView.reset_filters()
	MarketShelfView.reset_view_state()
	FinanceStocksView.reset_view_state()
	FinancePanel.reset_view_state()
	# 人才/经营/商战面板的筛选/排序/页码是 static 态，不复位会跨局泄漏
	TalentPanel.reset_view_state()
	ReportPanel.reset_view_state()
	RivalryPanel.reset_view_state()
	ResearchSetupView.reset_view_state()
	EstatePanel.reset_view_state(); V2Panels.reset_inbox_view_state(); V37PanelRegistry.reset_view_state(); V38StrategyWidgets.reset_view_state()
	_talent_tab = 1
	_poach_target_room = "lab"
	_rivalry_tab = 0
	_hof_tab = 0
	_rd_selected_cat = 0
	_rd_tab = 0
	_rd_budget_tier = 1
	_rd_route = 1
	_rd_focus = [4, 3, 3]
	_rd_name_draft = ""
	_rd_lead_id = -1
	_rd_retire_prev = false
	_selected_stock_id = 0
	_selected_foundry_id = ""
	_newspaper_idx = 0
	_notice_payload = {}
	_notice_remaining = 0
	UiWidgets.clear_master_nav()
	visible = false


func is_mandatory_panel() -> bool:
	if _current_panel == "era_event" or _current_panel == "npc_event":
		return true
	if _current_panel == "ending" and state != null and (state.bankrupt or state.completed_43_years):
		return true
	return false


func open_notice_panel(panel_id: String, payload: Dictionary, remaining_count: int = 0) -> void:
	_notice_payload = payload.duplicate(true)
	_notice_remaining = maxi(0, remaining_count)
	open_panel(panel_id)


func open_panel(panel_id: String, arg: int = -1) -> void:
	if _close_tw != null and _close_tw.is_valid():
		_close_tw.kill()
	_close_tw = null; UiWidgets.cancel_slide_in(_modal_center)
	UiWidgets.clear_master_nav()
	if visible and _current_panel == "inbox" and panel_id != "inbox" and state != null:
		state.mark_all_inbox_read()
	_current_panel = panel_id
	_current_arg = arg
	_guide_pulsed_key = ""
	_guide_panel_entered_step = _guide_step_idx if _guide_goal_panel == panel_id else 0
	_opened_msec = Time.get_ticks_msec()
	if panel_id == "newspaper" or panel_id == "monthly_gazette":
		_newspaper_idx = 0
		if state != null:
			state.newspaper_unread = false
	elif panel_id == "talent":
		if arg >= 0 and arg <= 2:
			_talent_tab = arg
		elif state != null and state.staff.is_empty():
			_talent_tab = 1
	elif panel_id == "poach_negotiate":
		if data != null and data.talents_by_id.has(arg):
			var pt_d: Dictionary = data.talents_by_id[arg] as Dictionary
			_poach_target_room = TalentSim.default_room_for_role(String(pt_d.get("role", "software")))
		else:
			_poach_target_room = "lab"
	elif panel_id == "market":
		if arg >= 0 and arg <= 4:
			_market_tab = arg
		elif state != null and state.agencies.is_empty() and state.own_products.is_empty():
			_market_tab = 2
	elif panel_id == "hall_of_fame":
		if arg >= 0 and arg <= 2:
			_hof_tab = arg
	elif panel_id == "research":
		if arg >= 0 and arg <= 2:
			_rd_tab = arg
	elif panel_id == "estate":
		if arg >= 0 and arg <= 3:
			_estate_tab = arg
	elif panel_id == "rivalry" and arg >= 0 and arg <= 3:
		_rivalry_tab = arg
	elif panel_id == "report":
		if arg >= 0 and arg <= 5:
			_report_tab = arg
	elif panel_id == "global_trade" and arg >= 0:
		V37PanelRegistry.set_trade_tab(arg)
	visible = true
	if _close_btn != null:
		_close_btn.visible = not is_mandatory_panel()
	_sync_overlay_geometry()
	var is_drawer: bool = _is_drawer_panel(panel_id)
	# L1 非模态情景抽屉：关闭全局遮罩让玩家可边旋转缩放 3D 活城边操作地标；Android 触屏关闭整屏模糊保 60fps
	_backdrop.visible = not is_drawer
	_backdrop.color = Color(ThemeFactory.COL_SCRIM.r, ThemeFactory.COL_SCRIM.g, ThemeFactory.COL_SCRIM.b, 0.52 if not ThemeFactory.touch_mode_active else 0.62)
	_backdrop.modulate.a = 1.0; _modal_card.modulate.a = 1.0; _drawer_card.modulate.a = 1.0
	if _backdrop_shader_mat == null and _backdrop.material is ShaderMaterial:
		_backdrop_shader_mat = _backdrop.material as ShaderMaterial
	if is_drawer or ThemeFactory.touch_mode_active or (audio != null and (audio.frame_limit == 30 or audio.effective_graphics_quality() == "low")):
		_backdrop.material = null
	elif _backdrop_shader_mat != null:
		_backdrop.material = _backdrop_shader_mat
		_backdrop_shader_mat.set_shader_parameter("blur_px", 5.0)
		_backdrop_shader_mat.set_shader_parameter("vignette", 0.38)
		_backdrop_shader_mat.set_shader_parameter("desaturate", 0.55)
	_modal_center.visible = not is_drawer
	_drawer_card.visible = is_drawer
	if _modal_scroll != null:
		_modal_scroll.scroll_vertical = 0
	if _drawer_scroll != null:
		_drawer_scroll.scroll_vertical = 0
	_reset_md_scroll_next = true
	refresh()
	if is_drawer:
		var target_x: float = _drawer_card.position.x
		_drawer_card.modulate.a = 0.0
		var tw: Tween = _drawer_card.create_tween().set_parallel(true)
		_drawer_card.set_meta("_drawer_tw", tw)
		if not ThemeFactory.touch_mode_active:
			_drawer_card.position.x = target_x + 18.0
			tw.tween_property(_drawer_card, "position:x", target_x, 0.18).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		tw.tween_property(_drawer_card, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	else:
		UiWidgets.animate_fade_in(_modal_card, _modal_center)
	panel_opened.emit(panel_id)
	if panel_id in ["newspaper", "monthly_gazette", "report"]:
		sfx_requested.emit("paper")


func _exit_tree() -> void:
	# 直接退出游戏不会经过 close_panel，先释放捕获当前货架节点的静态回调。
	UiWidgets.clear_master_nav()


func _cancel_drawer_entry() -> void:
	if _drawer_card != null and _drawer_card.has_meta("_drawer_tw"):
		var prev_dtw: Variant = _drawer_card.get_meta("_drawer_tw")
		if prev_dtw is Tween and (prev_dtw as Tween).is_valid():
			(prev_dtw as Tween).kill()
		_drawer_card.remove_meta("_drawer_tw")
		_drawer_card.modulate.a = 1.0


func close_panel(force: bool = false) -> void:
	if not force and is_mandatory_panel():
		return
	if _close_tw != null and _close_tw.is_valid():
		_close_tw.kill()
	_cancel_drawer_entry()
	_close_tw = null; UiWidgets.cancel_slide_in(_modal_center)
	UiWidgets.clear_master_nav()
	var was_open: bool = visible and not _current_panel.is_empty()
	if was_open and _current_panel == "inbox" and state != null:
		state.mark_all_inbox_read()
	var was_drawer: bool = _is_drawer_panel(_current_panel)
	_current_panel = ""
	if was_open and not force:
		sfx_requested.emit("click")
	if not was_open or force or DisplayServer.get_name() == "headless":
		visible = false
		panel_closed.emit()
		return
	var target_c: Control = _drawer_card if was_drawer else _modal_card
	var ctw: Tween = create_tween().set_parallel(true)
	_close_tw = ctw
	ctw.tween_property(target_c, "modulate:a", 0.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if not was_drawer:
		ctw.tween_property(_backdrop, "modulate:a", 0.0, 0.11)
	ctw.chain().tween_callback(func() -> void:
		if _close_tw == ctw and _current_panel.is_empty():
			_close_tw = null
			visible = false
			panel_closed.emit())
func _switch_tab_and_refresh(sfx_key: String = "click") -> void:
	if _modal_scroll != null:
		_modal_scroll.scroll_vertical = 0
	sfx_requested.emit(sfx_key)
	refresh()

func _on_backdrop_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if is_mandatory_panel() or (Time.get_ticks_msec() - _opened_msec) < 320:
			return
		close_panel()

func _goto_map_for_role(role: String, lease_only: bool = false) -> void:
	var tgt: Dictionary = EstatePanel.resolve_map_target_for_role(state, data, role, lease_only)
	if data != null and state != null:
		sfx_requested.emit("click")
	map_landmark_requested.emit(int(tgt.get("landmark_id", -1)), String(tgt.get("hint", "")))


func _notify(res: Dictionary, sfx_kind: String = "click") -> void:
	var msg: String = String(res.get("msg", ""))
	var out_sfx: String = "alert"
	if bool(res.get("ok", false)):
		out_sfx = sfx_kind
		if msg.contains("任命") or msg.contains("并购") or msg.contains("收购") or msg.contains("胜诉"):
			out_sfx = "gavel"
		elif _current_panel == "research" and sfx_kind in ["click", "cash", "unlock"]:
			out_sfx = "spark"
		elif _current_panel in ["estate", "landmark", "factory"] and sfx_kind in ["click", "cash", "unlock"] and not msg.contains("出售") and not msg.contains("退租"):
			out_sfx = "build"
		elif _current_panel in ["market", "poach_negotiate", "rival_interact"] and (msg.contains("签约") or msg.contains("签下") or msg.contains("结盟") or msg.contains("授权") or msg.contains("代理")):
			out_sfx = "stamp"
	sfx_requested.emit(out_sfx)
	state_changed.emit(String(res.get("msg", "")))
	if bool(res.get("ok", false)):
		if res.has("product") and (res["product"] is Dictionary) and not (res["product"] as Dictionary).is_empty():
			var is_early_ui: bool = not bool(res.get("acquired_product", false))
			product_launched_in_ui.emit(res["product"] as Dictionary, is_early_ui)
			return
		var ipo_r_ui: int = int(res.get("raised", res.get("net_raise", 0)))
		if ipo_r_ui > 0 and res.has("ipo_venue") and (_current_panel == "stocks" or _current_panel == "global_trade"):
			ipo_completed_in_ui.emit(ipo_r_ui, String(res.get("ipo_venue", "zgc")))
			return
	refresh()
func _reset_modal_action() -> void:
	if _modal_action_host == null:
		return
	for child in _modal_action_host.get_children():
		if child is CanvasItem:
			child.visible = false
		# 底部动作区的按钮常常正是玩家刚点下的那颗：先离树（不重复渲染），再延迟释放，避免在自己的回调里被 free
		_modal_action_host.remove_child(child)
		child.call_deferred("queue_free")
	_modal_action_margin.visible = false
func _dock_modal_action(action_name: String) -> void:
	if _modal_action_host == null or _modal_body == null:
		return
	var action: Control = _modal_body.find_child(action_name, true, false) as Control
	if action != null:
		action.reparent(_modal_action_host)
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_modal_action_margin.visible = true
func refresh() -> void:
	_layout_columns = ThemeFactory.responsive_grid_columns(get_viewport_rect().size.x)
	var md_ctx: String = "%s:%d:%d:%d" % [_current_panel, _market_tab, _talent_tab, _estate_tab]
	var md_snap: Dictionary = {} if _reset_md_scroll_next else UiWidgets.capture_master_detail_scroll(_modal_body, md_ctx)
	_reset_md_scroll_next = false
	UiWidgets.clear_master_nav()
	if _modal_body != null:
		_modal_body.size_flags_vertical = Control.SIZE_FILL
	_refresh_panel_content()
	_fit_master_detail_layout()
	UiWidgets.restore_master_detail_scroll(_modal_body, md_snap, md_ctx)
	var active_root: Node = _drawer_body if _is_drawer_panel(_current_panel) else _modal_body
	if active_root != null:
		UiWidgets.strip_button_focus(active_root)
		if ThemeFactory.touch_mode_active:
			UiWidgets.allow_touch_scroll(active_root)
			UiWidgets.enforce_touch_targets(active_root)
	if _modal_action_host != null and _modal_action_host.visible:
		UiWidgets.strip_button_focus(_modal_action_host)
		if ThemeFactory.touch_mode_active:
			UiWidgets.enforce_touch_targets(_modal_action_host)

func _refresh_panel_content() -> void:
	if not visible:
		return
	_reset_modal_action()
	if _current_panel == "settings":
		UiWidgets.clear_children_safe(_modal_body)
		_set_modal_header("系统设置", "显示画面、音频音量、存档提醒与快捷操作（全部偏好实时生效并自动保存）", "settings")
		V2Panels.render_settings(
			_modal_body, audio, state != null,
			func() -> void: settings_changed.emit(); refresh(),
			func() -> void: close_panel(true); replay_intro_requested.emit(),
			func() -> void: restart_requested.emit(),
			func() -> void: quit_app_requested.emit(),
			func() -> void: open_panel("hall_of_fame", 0),
			func() -> void: open_panel("credits"),
			func() -> void: open_panel("saves")
		)
		return
	if _current_panel == "hall_of_fame":
		UiWidgets.clear_children_safe(_modal_body)
		_set_modal_header("中关村创业名人堂 · 商业成就与历代荣耀榜", "跨存档永久记录 23 项商业成就与历代 Top 10 企业家荣耀战绩", "report")
		HallOfFamePanel.render_hall_of_fame(_modal_body, _hof_tab, func(idx: int) -> void: _hof_tab = idx; _switch_tab_and_refresh(), "", state, data, func() -> void: refresh())
		return
	if _current_panel == "credits":
		UiWidgets.clear_children_safe(_modal_body)
		_set_modal_header("关于《创业之路》 · 制作致谢与合规声明", "Godot 4.3 开源组件致谢、自适应配乐系统、AI 辅助创作透明披露与原创致敬声明", "news")
		HallOfFamePanel.render_credits(_modal_body)
		return
	if _current_panel == "saves":
		UiWidgets.clear_children_safe(_modal_body)
		_set_modal_header("多槽位本地存档与功成身退", "随时切换 3 个独立经营帝国存档，或提前进入中关村名人堂终局评价", "save")
		V2Panels.render_saves(_modal_body, state, func(slot: int) -> void: save_slot_requested.emit(slot), func(slot: int) -> void: load_slot_requested.emit(slot), func() -> void: open_panel("ending"))
		return
	if data == null or state == null:
		return
	if _is_drawer_panel(_current_panel):
		UiWidgets.clear_children_safe(_drawer_body)
		if _should_show_guide_strip(): _drawer_body.add_child(_build_guide_goal_strip())
		if V37PanelRegistry.is_v37_drawer(_current_panel): V37PanelRegistry.render_drawer(_current_panel, _drawer_body, state, data, _notify, close_panel)
		else: _render_landmark_drawer(_current_arg)
		return
	UiWidgets.clear_children_safe(_modal_body)
	if _should_show_guide_strip(): _modal_body.add_child(_build_guide_goal_strip())
	if V37PanelRegistry.is_v37_modal(_current_panel):
		var v37_h: Dictionary = V37PanelRegistry.header_info(_current_panel, state)
		_set_modal_header(String(v37_h.get("title", "全球贸易")), String(v37_h.get("sub", "")), String(v37_h.get("icon", "projects")))
		V37PanelRegistry.render_modal(_current_panel, _modal_body, state, data, _notify, refresh, open_panel); return

	match _current_panel:
		"estate":
			var vac_hdr_n: int = 0
			for lm_h in data.landmarks:
				if EstateSim.is_vacant_plot(lm_h):
					vac_hdr_n += 1
			var built_hdr_n: int = maxi(0, data.landmarks.size() - vac_hdr_n)
			_set_modal_header("地产与选址", "%d 处地标可查看，%d 块空地可规划。租买现房或拿地自建。" % [built_hdr_n, vac_hdr_n], "estate")
			_render_estate_overview()
		"market":
			var market_sub: String = ["我的在售货架 · 代理产品管理", "大客户订单与招标采购", "时代代理选品大厅", "时代代理选品大厅", "自研下游分销网络"][clampi(_market_tab, 0, 4)]
			_set_modal_header("中关村卖场与渠道中心", market_sub, "market")
			_render_market_panel()
		"research":
			_set_modal_header("研发中心", "选定产品方向，分配研发预算。租建研发中心后最多可同时开发 4 款产品。", "research")
			_render_research_panel()
			_dock_modal_action("RDLaunchAction")
		"factory":
			_set_modal_header("生产工厂", "可委托外厂生产硬件。自建工厂能降低生产成本，还能接代工订单。", "factory")
			V2Panels.render_factory(
				_modal_body, state, data, func(res: Dictionary, sk: String) -> void: _notify(res, sk),
				func() -> void: _goto_map_for_role("factory"), func() -> void: open_panel("research"), _selected_foundry_id,
				func(fid: String) -> void: _selected_foundry_id = fid; sfx_requested.emit("click"); refresh()
			)
		"talent":
			_set_modal_header("人才中心", "在人才市场直接招聘，或从友商挖角名将。任命高管后可在总裁办公室授权。", "talent")
			_render_talent_panel()
			_dock_modal_action("TalentPagerAction")
		"stocks":
			if StockSim.is_market_open(state):
				_set_modal_header("银行与股市", "办理贷款或交易科技股。1992 年南巡后，满足条件即可申请上市。", "finance")
			else:
				_set_modal_header("银行信贷", "可申请科技发展贷或提前还款。股市将于 1990 年 12 月开放。", "finance")
			V2Panels.render_stocks(
				_modal_body, state, data, _selected_stock_id,
				func(sid: int) -> void: _selected_stock_id = sid; sfx_requested.emit("click"); refresh(),
				func(res: Dictionary, sk: String) -> void: _notify(res, sk)
			)
		"rivalry":
			if ProgressionSim.is_unlocked(state, "espionage_law"):
				_set_modal_header("商战与合作", "调查市场、提起诉讼，或拜访友商洽谈合作。", "projects")
			else:
				_set_modal_header("商战与合作", "查看市场行情，拜访友商或商谈联合促销。", "projects")
			RivalryPanel.render(
				_modal_body, state, data, func(res: Dictionary, sk: String) -> void: _notify(res, sk),
				func(rvid: int) -> void: open_panel("rival_interact", rvid), _rivalry_tab,
				func(tidx: int) -> void: _rivalry_tab = tidx; _switch_tab_and_refresh()
			)
		"staff_chat":
			_set_modal_header("办公室一对一交谈 · 员工羁绊与任务委派", "与麾下干将谈心、发红包、委派专项攻坚或夜校进修，默契满 80 晋升【创业合伙人】", "talent")
			V2Panels.render_staff_chat(_modal_body, state, _current_arg, func(res: Dictionary, sk: String) -> void: _notify(res, sk))
		"poach_negotiate":
			_set_modal_header("中关村名将密约 · 多轮攻心与签约谈判", "每月限 1 次精准攻心公关，动心度 ≥ 50% 后携三档筹码正式邀约（慎防原东家警觉加薪截胡）", "talent")
			V2Panels.render_poach_negotiate(
				_modal_body, state, data, _current_arg, _poach_target_room,
				func(next_room: String) -> void:
					_poach_target_room = next_room
					sfx_requested.emit("click")
					refresh(),
				func(res: Dictionary, sk: String) -> void:
					_notify(res, sk)
					if bool(res.get("poach_success", false)):
						open_panel("talent", 0),
				func() -> void: open_panel("talent", 2)
			)
			_dock_modal_action("PoachFooterAction")
		"rival_interact":
			_set_modal_header("中关村掌门登门会谈 · 商业外交谈判", "与友商掌门面对面博弈：设宴结盟、渠道联促、合法专利授权或公开叫板", "projects")
			V2Panels.render_rival_interact(
				_modal_body, state, data, _current_arg,
				func(res: Dictionary, sk: String) -> void: _notify(res, sk)
			)
		"era_event":
			_set_modal_header("中关村时代号外 · 历史抉择", "1984—2026 中国科技产业关键历史转折点，你的战略抉择将改写公司命运", "advance")
			V2Panels.render_era_event(
				_modal_body, state,
				func(ci: int) -> void:
					var res: Dictionary = ProgressionSim.apply_era_choice(state, ci, data)
					if bool(res.get("ok", false)):
						sfx_requested.emit("stamp")
						var next_p: String = String(res.get("open_panel", ""))
						if not next_p.is_empty(): state_changed.emit(String(res.get("msg", ""))); _rivalry_tab = 3 if next_p == "rivalry" else _rivalry_tab; open_panel(next_p)
						else: close_panel(true); state_changed.emit(String(res.get("msg", "")))
					else: _notify(res, "alert")
			)
		"npc_event":
			var npc_kind_h: String = String(state.pending_npc_event.get("kind", ""))
			if npc_kind_h == "rival_product_bid":
				_set_modal_header("友商掌门登门洽购 · 代理与版权谈判", "中关村同业携重金登门求代理或买断爆款版权，权衡长期渠道版税与一次性套现", "projects")
			elif npc_kind_h.begins_with("visitor_"):
				_set_modal_header("会客室贵宾来访 · 外部商机抉择", "接待中关村政商学界与渠道贵宾，把握关键合作、融资或渠道大促契机", "talent")
			else:
				_set_modal_header("办公室敲门汇报 · 团队互动决策", "倾听中关村核心骨干的诉求与献策，稳住军心或抓住一线商机", "talent")
			V2Panels.render_npc_event(
				_modal_body, state,
				func(ci: int) -> void:
					var res: Dictionary = NpcEventSim.apply_npc_choice(state, ci)
					if bool(res.get("ok", false)):
						sfx_requested.emit("stamp")
						close_panel(true)
						state_changed.emit(String(res.get("msg", "")))
					else:
						_notify(res, "alert")
			)
		"ending":
			_set_modal_header("中关村名人堂 · 创业终局评价殿堂", "回望从创业起步至今的辉煌历程、里程碑成就与无尽长青征途", "report")
			V2Panels.render_ending(
				_modal_body, state, data,
				func() -> void: restart_requested.emit(),
				func() -> void:
					close_panel(true)
					state_changed.emit(""),
				func() -> void: open_panel("hall_of_fame", 1)
			)
			_dock_modal_action("EndingActions")
		"commercial": _set_modal_header("商业现场", "每月经营决策与时代挑战", "advance"); CommercialPanel.render(_modal_body, state, data, open_panel, close_panel)
		"report":
			if _report_tab == 5:
				_set_modal_header("经营复盘", "展开月度明细，核对利润和现金的差额。", "report")
			else:
				_set_modal_header("总裁看板", "查看现金流、排名与阶段目标。召开会议或授权高管，请进总裁办公室。", "report")
			_render_report_panel()
		"newspaper":
			var act_rv_n: int = RivalAiSim.active_rivals(state).size()
			_set_modal_header("《中关村商报》月度商业头版与行业榜", "每月追踪 %d 家活跃友商新品研发、品类市占风云、地标争夺与证券股市龙虎榜（快捷键 N）" % act_rv_n, "news")
			V2Panels.render_newspaper(
				_modal_body, state, data, _newspaper_idx,
				func(next_idx: int) -> void:
					_newspaper_idx = next_idx
					_switch_tab_and_refresh("paper")
			)
		"product_launch":
			var lp_early: bool = bool(_notice_payload.get("early_ship", false))
			var lp_acq: bool = not String(_notice_payload.get("acquired_from", "")).is_empty()
			var lp_hdr_t: String = "友商产品版权收购完成！" if lp_acq else ("自研新品抢先上市喜报！" if lp_early else "自研新品正式发布上市！")
			var lp_hdr_s: String = "已成功买断原厂产品版权并纳入我方自主产品线 · 可直接举办新品发布会或前往卖场定价补货" if lp_acq else "中关村自主研发成果正式登陆卖场 · 查收三维评分、权威媒体首评并把握首发营销窗口"
			_set_modal_header(lp_hdr_t, lp_hdr_s, "research")
			V2Panels.render_product_launch(
				_modal_body, state, data, _notice_payload,
				func(res: Dictionary, sk: String) -> void: _notify(res, sk),
				func(pid: String, parg: int) -> void: open_panel(pid, parg),
				func() -> void: close_panel(),
				_notice_remaining
			)
		"important_notice":
			_set_modal_header("中关村经营重要快报与警报", "集中汇总本月突发危机、重大喜讯、荣誉大奖与时代新机遇，一键直达业务面板处理", "advance")
			V2Panels.render_important_notice(
				_modal_body, state, _notice_payload,
				func(pid: String, parg: int) -> void: open_panel(pid, parg),
				func(hint_s: String) -> void: map_view_requested.emit(hint_s),
				func() -> void: close_panel(),
				_notice_remaining
			)
		"monthly_gazette":
			var mg_ed: Dictionary = _notice_payload.get("edition", {}) as Dictionary
			var mg_no: int = int(mg_ed.get("issue_no", state.newspapers[0].get("issue_no", 1) if not state.newspapers.is_empty() else 1))
			var mg_dt: String = String(mg_ed.get("date", state.date_string()))
			_set_modal_header("《中关村商报》月度要闻速递", "第 %03d 期 · %s · 头版头条、同业动态、热销风云榜与本月结算一屏速览" % [mg_no, mg_dt], "news")
			V2Panels.render_monthly_gazette(
				_modal_body, state, data, _notice_payload,
				open_panel,
				func() -> void: close_panel(),
				_notice_remaining
			)
		"inbox":
			_set_modal_header("消息中心", "查看商业来信、故事回音、团队动态和经营快报。", "mail")
			V2Panels.render_inbox(_modal_body, state, func() -> void: refresh(), func() -> void: state_changed.emit(""), open_panel)
		"exec_brief":
			_set_modal_header("总裁办公室", state.date_string() + "  ·  " + state.company_name, "company")
			ExecBriefPanel.render(_modal_body, state, data, _notify, open_panel, close_panel)
			_dock_modal_action("ExecBriefFooter")
		_:
			push_error("GamePanels.refresh: unknown panel_id '%s'" % _current_panel)
			close_panel(true)


func _compute_modal_context_summary() -> String:
	if _current_panel == "market" and state != null:
		return "月吞吐 %d台 · 在售 %d款" % [EstateSim.total_store_capacity(state), state.agencies.size() + state.own_products.size()]
	return V2Panels.compute_modal_context_summary(_current_panel, state, data)

func _set_modal_header(title: String, sub: String, icon_name: String) -> void:
	_modal_title.text = title
	_modal_sub.text = sub
	_modal_sub.tooltip_text = sub
	_modal_icon.texture = ThemeFactory.get_icon(icon_name)
	var is_news: bool = (_current_panel == "newspaper" or _current_panel == "monthly_gazette")
	var canvas_bg: Color = ThemeFactory.COL_NEWSPRINT if is_news else ThemeFactory.COL_SURFACE
	if _modal_card is UiWidgets.BrassModalShell:
		(_modal_card as UiWidgets.BrassModalShell).set_canvas_color(canvas_bg)
	if _modal_scroll != null:
		var vsb: VScrollBar = _modal_scroll.get_v_scroll_bar()
		if vsb != null:
			for sb_k in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
				vsb.remove_theme_stylebox_override(sb_k)

	_close_btn.custom_minimum_size = Vector2.ONE * ThemeFactory.eff_btn_height(36)
	ThemeFactory.style_modal_heading(_modal_hdr_panel, _modal_title, _modal_sub, is_news, _current_panel == "exec_brief")
	var ic_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_CARD_BORDER, 9, 1, 5, 5, 0)
	_modal_icon_wrap.add_theme_stylebox_override("panel", ic_sb)
	_modal_icon.modulate = Color.WHITE

	if _modal_ctx_pill != null and _modal_ctx_lbl != null:
		var ctx_s: String = _compute_modal_context_summary()
		_modal_ctx_pill.visible = not ctx_s.is_empty()
		_modal_ctx_lbl.text = ctx_s

	if _modal_fade_overlay != null:
		_modal_fade_overlay.visible = not (_current_panel in ["monthly_gazette", "exec_brief", "poach_negotiate", "npc_event", "era_event"])
		var gtex_f: GradientTexture2D = _modal_fade_overlay.texture as GradientTexture2D
		if gtex_f != null and gtex_f.gradient != null:
			gtex_f.gradient.colors = PackedColorArray([
				Color(canvas_bg.r, canvas_bg.g, canvas_bg.b, 0.0),
				Color(canvas_bg.r, canvas_bg.g, canvas_bg.b, 0.80),
				Color(canvas_bg.r, canvas_bg.g, canvas_bg.b, 1.0),
			])


func _render_landmark_drawer(lm_id: int) -> void:
	LandmarkDrawerPanel.render(_drawer_body, state, data, lm_id, _build_rush_mode, {
		"close": close_panel,
		"open_panel": open_panel,
		"notify": _notify,
		"set_rush_mode": func(v: bool) -> void:
			_build_rush_mode = v
			refresh(),
		"guide_pulse": _guide_pulse,
		"office_view": func() -> void: office_view_requested.emit(),
	})


func _render_estate_overview() -> void:
	EstatePanel.render(
		_modal_body, state, data, _estate_tab,
		func(idx: int) -> void:
			_estate_tab = idx
			_switch_tab_and_refresh(),
		_notify, func(lm_id: int, role_f: String) -> void: map_landmark_requested.emit(lm_id, role_f)
	)

func _render_market_panel() -> void:
	MarketPanel.render(
		_modal_body, state, data, _market_tab,
		func(idx: int) -> void:
			if idx == _market_tab:
				refresh()
			else:
				_market_tab = idx
				_switch_tab_and_refresh(),
		_notify, open_panel, func(role: String) -> void: _goto_map_for_role(role),
		_guide_pulse, _start_upgrade_for_product, func() -> void: map_view_requested.emit("ad_showcase")
	)
	_dock_modal_action("MarketPagerAction")

func _start_upgrade_for_product(op: Dictionary) -> void:
	if op.is_empty():
		return
	var cid: int = int(op.get("category_id", 0))
	var active := OperationsSim.active_project_for_category(state, cid)
	if not active.is_empty():
		_notify({"ok": false, "msg": OperationsSim.project_lock_message(active)})
		return
	var cat_d: Dictionary = data.categories_by_id.get(cid, {})
	if String(OperationsSim.category_lifecycle(state, cat_d).get("phase", "alive")) == "sunset":
		_notify({"ok": false, "msg": "【%s】所属赛道「%s」已进入退市期，无法再迭代下一代；请到研发台改选在售赛道立项新品。" % [String(op.get("name", "")), String(cat_d.get("name", "该品类"))]})
		return
	_rd_selected_cat = cid
	var pred := OperationsSim.predecessor_preview(state, cid)
	_rd_focus = OperationsSim.recommended_focus_for_category(cat_d, int(pred["focus_budget"]), int(pred["next_version"]))
	_rd_name_draft = OperationsSim.suggest_upgrade_name(String(op.get("name", "")), int(pred["next_version"]))
	_rd_lead_id = int(op.get("lead_talent_id", -1))
	_rd_retire_prev = true
	ResearchSetupView.setup_mode = "new"
	sfx_requested.emit("click")
	open_panel("research", 0)


func _render_research_panel() -> void:
	_rd_name_edit = ResearchPanel.render(
		_modal_body, state, data, _rd_selected_cat, _rd_focus, _rd_name_draft, _rd_lead_id, _rd_retire_prev,
		func(cid: int) -> void:
			_rd_selected_cat = cid; _rd_lead_id = -1; _rd_retire_prev = false
			var pred := OperationsSim.predecessor_preview(state, cid)
			_rd_focus = OperationsSim.recommended_focus_for_category(data.categories_by_id.get(cid, {}), int(pred["focus_budget"]), int(pred["next_version"]))
			ResearchSetupView.lead_page_index = 0
			refresh(),
		_adjust_focus, func(nt: String) -> void: _rd_name_draft = nt,
		func(lid: int) -> void:
			_rd_lead_id = lid; sfx_requested.emit("click"); refresh(),
		func(on_v: bool) -> void: _rd_retire_prev = on_v,
		_notify, _guide_pulse, func() -> void: _rd_name_draft = "",
		func(new_f: Array) -> void:
			_rd_focus = new_f.duplicate(); sfx_requested.emit("click"); refresh(),
		_rd_tab, _rd_budget_tier,
		func(tidx: int) -> void:
			if tidx == _rd_tab: refresh()
			else: _rd_tab = tidx; _switch_tab_and_refresh(),
		func(btier: int) -> void:
			_rd_budget_tier = btier; sfx_requested.emit("click"); refresh(),
		_start_upgrade_for_product, _rd_route,
		func(ridx: int) -> void:
			_rd_route = ridx; sfx_requested.emit("click"); refresh(),
		open_panel.bind("talent", 1), request_map_for_role
	)

func _adjust_focus(idx: int, delta_v: int) -> void:
	var fb: int = int(OperationsSim.predecessor_preview(state, _rd_selected_cat).get("focus_budget", 10))
	var nxt_f: Array = OperationsSim.adjust_focus_alloc(_rd_focus, idx, delta_v, fb)
	if nxt_f == _rd_focus:
		return
	_rd_focus = nxt_f
	refresh()

func _render_talent_panel() -> void:
	TalentPanel.render(
		_modal_body, state, data, _talent_tab,
		func(tidx: int) -> void:
			if tidx == _talent_tab: refresh()
			else: _talent_tab = tidx; _switch_tab_and_refresh(),
		_notify, func(tid: int) -> void: open_panel("staff_chat", tid),
		_guide_pulse, func(tid: int) -> void: open_panel("poach_negotiate", tid),
		open_panel
	)


func _render_report_panel() -> void:
	ReportPanel.render(
		_modal_body, state, data, _report_tab,
		func(idx: int) -> void:
			_report_tab = idx
			_switch_tab_and_refresh("paper"),
		_notify, open_panel
	)
