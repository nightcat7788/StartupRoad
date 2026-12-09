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
signal ipo_completed_in_ui(raised_cash: int)

var data: DataLoader = null
var state: GameState = null
var audio: AudioSynth = null

var _guide_goal_label: String = ""
var _guide_goal_panel: String = ""
var _guide_target_key: String = ""
var _guide_pulsed_key: String = ""

var _backdrop: ColorRect = null
var _backdrop_shader_mat: ShaderMaterial = null
var _modal_center: CenterContainer = null
var _modal_card: PanelContainer = null
var _modal_hdr_panel: PanelContainer = null
var _modal_icon_wrap: PanelContainer = null
var _modal_icon: TextureRect = null
var _modal_title: Label = null
var _modal_sub: Label = null
var _close_btn: Button = null
var _modal_scroll: ScrollContainer = null
var _modal_body: VBoxContainer = null
var _modal_fade_overlay: TextureRect = null

var _drawer_card: PanelContainer = null
var _drawer_scroll: ScrollContainer = null
var _drawer_body: VBoxContainer = null

var _current_panel: String = ""
var _current_arg: int = -1
var _estate_tab: int = 0
var _build_rush_mode: bool = false
var _market_tab: int = 0
var _talent_tab: int = 1
var _poach_target_room: String = "lab"
var _rivalry_tab: int = 0
var _hof_tab: int = 0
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


func set_guide_goal(label: String, panel_id: String, target_key: String) -> void:
	# 目标未变则原地不动：避免每次状态变更都拆掉重建细条节点（节点身份丢失会打断其上挂着的动画）
	if label == _guide_goal_label and panel_id == _guide_goal_panel and target_key == _guide_target_key:
		return
	_guide_goal_label = label
	_guide_goal_panel = panel_id
	_guide_target_key = target_key
	_sync_guide_goal_strip()


func request_map_for_role(role: String, lease_only: bool = false) -> void:
	# 公开入口：供新手引导第 4 步直接走地图跳转（复用 _goto_map_for_role 的候选选取链路）
	_goto_map_for_role(role, lease_only)


# 面板顶部「当前目标」细条：显示当前这一步要做什么（仅当所在面板就是该步目标面板时渲染）
func _build_guide_goal_strip() -> Control:
	var box: PanelContainer = PanelContainer.new()
	box.set_meta("guide_goal_strip", true)
	box.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER, 10, 1, 12, 6))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	box.add_child(hb)
	hb.add_child(UiWidgets.make_badge("当前目标", ThemeFactory.COL_AMBER, Color.WHITE))
	var lbl: Label = UiWidgets.make_label(_guide_goal_label, 12, ThemeFactory.COL_TEXT, true)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lbl)
	return box


func _guide_pulse(b: Button, key: String) -> void:
	# 只在 key 与当前引导目标一致、且本次打开面板尚未脉冲过时触发
	if key.is_empty() or key != _guide_target_key or _guide_pulsed_key == key:
		return
	_guide_pulsed_key = key
	UiWidgets.pulse_highlight(b)


# 目标在面板打开期间也可能变化（做完一步后下一步立刻接上），这里原地重画细条避免残留旧目标
func _sync_guide_goal_strip() -> void:
	if not visible:
		return
	var host: VBoxContainer = null
	if _current_panel == "landmark":
		host = _drawer_body
	else:
		host = _modal_body
	if host == null:
		return
	for ch in host.get_children():
		if ch.has_meta("guide_goal_strip"):
			host.remove_child(ch)
			ch.queue_free()
	if _guide_goal_label.is_empty() or _guide_goal_panel != _current_panel:
		return
	var strip: Control = _build_guide_goal_strip()
	host.add_child(strip)
	host.move_child(strip, 0)


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.05, 0.07, 0.06, 0.56)
	_backdrop.gui_input.connect(_on_backdrop_input)
	# 磨砂玻璃底层：独立材质实例（抽屉模式会把模糊关掉，不能与别的节点共享）
	if ResourceLoader.exists("res://assets/shaders/frosted_backdrop.gdshader"):
		var bd_mat: ShaderMaterial = ShaderMaterial.new()
		bd_mat.shader = load("res://assets/shaders/frosted_backdrop.gdshader")
		_backdrop.material = bd_mat
	add_child(_backdrop)

	# 居中大模态窗口
	_modal_center = CenterContainer.new()
	_modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_modal_center)

	_modal_card = PanelContainer.new()
	_modal_card.custom_minimum_size = Vector2(1020, 620)
	_modal_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_MODAL_CANVAS, ThemeFactory.COL_BORDER, 14, 1, 0, 0, 26))
	_modal_card.material = ThemeFactory.get_ui_shader_material("parchment_grain")
	_modal_center.add_child(_modal_card)

	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 0)
	_modal_card.add_child(rv)

	# 商业级分模块深色行政抬头带（顶部圆角贴合外框 + 底部 2px 鎏金/主题色强调线）
	_modal_hdr_panel = PanelContainer.new()
	rv.add_child(_modal_hdr_panel)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 13)
	_modal_hdr_panel.add_child(hdr)

	_modal_icon_wrap = PanelContainer.new()
	_modal_icon_wrap.custom_minimum_size = Vector2(46, 46)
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

	_modal_title = UiWidgets.make_label("", 19, Color("#F8FAFC"), true)
	title_box.add_child(_modal_title)
	_modal_sub = UiWidgets.make_label("", 12, Color("#CBD5E1"))
	title_box.add_child(_modal_sub)

	_close_btn = Button.new()
	_close_btn.text = ""
	_close_btn.tooltip_text = "关闭当前窗口 (Esc)"
	_close_btn.custom_minimum_size = Vector2(96, 36)
	_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemeFactory.style_close_dark_button(_close_btn)
	UiWidgets.attach_button_juice(_close_btn)
	var cls_hb: HBoxContainer = HBoxContainer.new()
	cls_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cls_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	cls_hb.add_theme_constant_override("separation", 6)
	cls_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_close_btn.add_child(cls_hb)
	var cls_x: Label = UiWidgets.make_label("✕", 14, Color("#F8FAFC"), true)
	cls_x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cls_hb.add_child(cls_x)
	var esc_cap: PanelContainer = PanelContainer.new()
	esc_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	esc_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	esc_cap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.14), Color(1.0, 1.0, 1.0, 0.34), 5, 1, 6, 1))
	var esc_lbl: Label = UiWidgets.make_label("ESC", 10, Color("#E2E8F0"), true)
	esc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	esc_cap.add_child(esc_lbl)
	cls_hb.add_child(esc_cap)
	_close_btn.pressed.connect(func() -> void: close_panel())
	hdr.add_child(_close_btn)

	var body_margin: MarginContainer = MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_left", 20)
	body_margin.add_theme_constant_override("margin_right", 20)
	body_margin.add_theme_constant_override("margin_top", 14)
	body_margin.add_theme_constant_override("margin_bottom", 14)
	rv.add_child(body_margin)

	var scroll_wrap: Control = Control.new()
	scroll_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_wrap.clip_contents = true
	body_margin.add_child(scroll_wrap)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_wrap.add_child(scroll)
	_modal_scroll = scroll

	_modal_body = VBoxContainer.new()
	_modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_constant_override("separation", 11)
	scroll.add_child(_modal_body)

	# 列表底缘极轻渐隐遮罩（高度收窄至 14px，绝不压淡最底一行文字）
	_modal_fade_overlay = UiWidgets.make_scroll_fade_overlay(ThemeFactory.COL_MODAL_CANVAS, 14.0)
	scroll_wrap.add_child(_modal_fade_overlay)

	# 右侧滑出式地标写字楼详情抽屉（暖白建筑底色 + 炭绿暖金顶帽，与全屏 PC 浮岛 HUD 同一视觉体系）
	_drawer_card = PanelContainer.new()
	_drawer_card.visible = false
	_drawer_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_MODAL_CANVAS, ThemeFactory.COL_BORDER, 14, 1, 16, 14, 22))
	_drawer_card.material = ThemeFactory.get_ui_shader_material("parchment_grain")
	add_child(_drawer_card)

	var d_scroll: ScrollContainer = ScrollContainer.new()
	d_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_drawer_card.add_child(d_scroll)
	_drawer_scroll = d_scroll

	_drawer_body = VBoxContainer.new()
	_drawer_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_body.add_theme_constant_override("separation", 6)
	d_scroll.add_child(_drawer_body)

	get_viewport().size_changed.connect(func() -> void:
		if visible:
			_sync_overlay_geometry()
	)


func _sync_overlay_geometry() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(1366.0, 820.0)
	position = Vector2.ZERO
	size = vp
	_backdrop.position = Vector2.ZERO
	_backdrop.size = vp
	_modal_center.position = Vector2.ZERO
	_modal_center.size = vp
	if _current_panel == "era_event":
		var era_ch_n: int = (state.pending_era_event.get("choices", []) as Array).size() if state != null else 2
		var era_h: float = 690.0 if era_ch_n >= 3 else 600.0
		_modal_card.custom_minimum_size = Vector2(minf(830.0, vp.x - 100.0), minf(era_h, vp.y - 68.0))
	elif _current_panel == "npc_event":
		var npc_ch_n: int = (state.pending_npc_event.get("choices", []) as Array).size() if state != null else 2
		var npc_h: float = 532.0 if npc_ch_n >= 3 else 438.0
		_modal_card.custom_minimum_size = Vector2(minf(860.0, vp.x - 100.0), minf(npc_h, vp.y - 76.0))
	elif _current_panel == "staff_chat" or _current_panel == "rival_interact":
		_modal_card.custom_minimum_size = Vector2(minf(820.0, vp.x - 100.0), minf(520.0, vp.y - 110.0))
	elif _current_panel == "product_launch" or _current_panel == "important_notice":
		_modal_card.custom_minimum_size = Vector2(minf(920.0, vp.x - 100.0), minf(600.0, vp.y - 88.0))
	elif _current_panel == "monthly_gazette":
		_modal_card.custom_minimum_size = Vector2(minf(964.0, vp.x - 100.0), minf(564.0, vp.y - 88.0))
	elif _current_panel == "poach_negotiate":
		_modal_card.custom_minimum_size = Vector2(minf(1060.0, vp.x - 64.0), minf(784.0, vp.y - 24.0))
	else:
		_modal_card.custom_minimum_size = Vector2(minf(1040.0, vp.x - 80.0), minf(660.0, vp.y - 76.0))
	_modal_card.size = _modal_card.custom_minimum_size
	_modal_card.pivot_offset = _modal_card.custom_minimum_size * 0.5
	var dw: float = minf(430.0, vp.x * 0.36)
	var dh: float = maxf(480.0, vp.y - 156.0)
	_drawer_card.size = Vector2(dw, dh)
	_drawer_card.position = Vector2(vp.x - dw - 20.0, 74.0)


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	_current_panel = ""
	_current_arg = -1
	_market_tab = 0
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
	_newspaper_idx = 0
	_notice_payload = {}
	_notice_remaining = 0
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
	_current_panel = panel_id
	_current_arg = arg
	_guide_pulsed_key = ""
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
		if arg >= 0 and arg <= 1:
			_hof_tab = arg
	elif panel_id == "research":
		if arg >= 0 and arg <= 2:
			_rd_tab = arg
	elif panel_id == "estate":
		if arg >= 0 and arg <= 3:
			_estate_tab = arg
	visible = true
	if _close_btn != null:
		_close_btn.visible = not is_mandatory_panel()
	_sync_overlay_geometry()
	var is_drawer: bool = (panel_id == "landmark")
	_backdrop.color = Color(0.05, 0.07, 0.06, 0.18 if is_drawer else 0.56)
	if _backdrop_shader_mat == null and _backdrop.material is ShaderMaterial:
		_backdrop_shader_mat = _backdrop.material as ShaderMaterial
	if is_drawer:
		# 抽屉模式无需磨砂模糊：卸掉 ShaderMaterial 彻底跳过整屏 hint_screen_texture 拷贝
		_backdrop.material = null
	elif _backdrop_shader_mat != null:
		_backdrop.material = _backdrop_shader_mat
		_backdrop_shader_mat.set_shader_parameter("blur_px", 6.5)
		_backdrop_shader_mat.set_shader_parameter("vignette", 0.5)
		_backdrop_shader_mat.set_shader_parameter("desaturate", 0.28)
	_modal_center.visible = not is_drawer
	_drawer_card.visible = is_drawer
	if _modal_scroll != null:
		_modal_scroll.scroll_vertical = 0
	if _drawer_scroll != null:
		_drawer_scroll.scroll_vertical = 0
	refresh()
	if is_drawer:
		if _drawer_card.has_meta("_drawer_tw"):
			var prev_dtw: Variant = _drawer_card.get_meta("_drawer_tw")
			if prev_dtw is Tween and (prev_dtw as Tween).is_valid():
				(prev_dtw as Tween).kill()
		var target_x: float = _drawer_card.position.x
		_drawer_card.position.x = target_x + 18.0
		_drawer_card.modulate.a = 0.0
		var tw: Tween = _drawer_card.create_tween().set_parallel(true)
		_drawer_card.set_meta("_drawer_tw", tw)
		tw.tween_property(_drawer_card, "position:x", target_x, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_drawer_card, "modulate:a", 1.0, 0.16)
	else:
		UiWidgets.animate_fade_in(_modal_card)
		if _close_btn != null and _close_btn.visible:
			_close_btn.call_deferred("grab_focus")
	panel_opened.emit(panel_id)


func close_panel(force: bool = false) -> void:
	if not force and is_mandatory_panel():
		return
	visible = false
	_current_panel = ""
	panel_closed.emit()


func _on_backdrop_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if is_mandatory_panel() or (Time.get_ticks_msec() - _opened_msec) < 320:
			return
		close_panel()


func _goto_map_for_role(role: String, lease_only: bool = false) -> void:
	if data == null or state == null:
		map_landmark_requested.emit(-1, "")
		return
	var role_lbl: String = String(EstateSim.ROLE_LABELS.get(role, "地标据点"))
	var pick_lease: Dictionary = {}
	var pick_co_lease: Dictionary = {}
	var pick_upgrade: Dictionary = {}
	var pick_vacant: Dictionary = {}
	var pick_any: Dictionary = {}
	for lm in data.landmarks:
		if not EstateSim.is_landmark_open(lm, state.year):
			continue
		var allowed: Array = EstateSim.allowed_roles_for_landmark(lm)
		if not allowed.has(role):
			continue
		var lid: int = int(lm["id"])
		var site: Dictionary = EstateSim.get_site_by_landmark(state, lid)
		var is_vac: bool = EstateSim.is_vacant_plot(lm)
		var rv_occ: bool = not RivalAiSim.get_rival_site(state, lid).is_empty()
		if site.is_empty() and not is_vac and not rv_occ:
			if pick_lease.is_empty():
				pick_lease = lm
		elif site.is_empty() and not is_vac and rv_occ:
			if pick_co_lease.is_empty():
				pick_co_lease = lm
		elif not site.is_empty() and String(site.get("role", "")) == role and not EstateSim.is_site_inactive(String(site.get("mode", ""))) and int(site.get("level", 1)) < 5:
			if pick_upgrade.is_empty():
				pick_upgrade = lm
		elif is_vac and (site.is_empty() or String(site.get("mode", "")) == "land_only"):
			if pick_vacant.is_empty():
				pick_vacant = lm
		elif pick_any.is_empty():
			pick_any = lm
	if pick_lease.is_empty() and not pick_co_lease.is_empty():
		pick_lease = pick_co_lease

	sfx_requested.emit("click")
	if not pick_lease.is_empty():
		map_landmark_requested.emit(int(pick_lease["id"]), "已定位可租入开设【%s】的地标：%s（亦可在左侧地图点选其他地标）" % [role_lbl, String(pick_lease["name"])])
	elif lease_only:
		# 只认可租候选时（如新手引导第 4 步「扩租第 2 座」）：没有可租楼就别把玩家领到自己的楼上
		map_landmark_requested.emit(-1, "已切回中关村大地图，可点选任意写字楼或空地开设【%s】。" % role_lbl)
	elif not pick_upgrade.is_empty():
		map_landmark_requested.emit(int(pick_upgrade["id"]), "已定位自有【%s】%s，可直接点击扩建升级！" % [role_lbl, String(pick_upgrade["name"])])
	elif not pick_vacant.is_empty():
		map_landmark_requested.emit(int(pick_vacant["id"]), "已定位可自建【%s】的储备空地：%s！" % [role_lbl, String(pick_vacant["name"])])
	elif not pick_any.is_empty():
		map_landmark_requested.emit(int(pick_any["id"]), "已定位【%s】地标：%s（可在左侧地图查看全部地块）" % [role_lbl, String(pick_any["name"])])
	else:
		map_landmark_requested.emit(-1, "已切回中关村大地图，可点选任意写字楼或空地扩建【%s】。" % role_lbl)


func _notify(res: Dictionary, sfx_kind: String = "click") -> void:
	if bool(res.get("ok", false)):
		sfx_requested.emit(sfx_kind)
	else:
		sfx_requested.emit("alert")
	state_changed.emit(String(res.get("msg", "")))
	if bool(res.get("ok", false)):
		if res.has("product") and (res["product"] is Dictionary) and not (res["product"] as Dictionary).is_empty():
			var is_early_ui: bool = not bool(res.get("acquired_product", false))
			product_launched_in_ui.emit(res["product"] as Dictionary, is_early_ui)
			return
		if res.has("raised") and int(res.get("raised", 0)) > 0 and _current_panel == "stocks":
			ipo_completed_in_ui.emit(int(res.get("raised", 0)))
			return
	refresh()


func refresh() -> void:
	if not visible:
		return
	if _current_panel == "settings":
		UiWidgets.clear_children_safe(_modal_body)
		_set_modal_header("系统设置", "显示画面、音频音量、存档提醒与快捷操作（全部偏好实时生效并自动保存）", "settings")
		V2Panels.render_settings(
			_modal_body, audio, state != null,
			func() -> void:
				settings_changed.emit()
				refresh(),
			func() -> void:
				close_panel(true)
				replay_intro_requested.emit(),
			func() -> void:
				restart_requested.emit(),
			func() -> void:
				quit_app_requested.emit(),
			func() -> void:
				open_panel("hall_of_fame", 0),
			func() -> void:
				open_panel("credits"),
			func() -> void:
				open_panel("saves")
		)
		return
	if _current_panel == "hall_of_fame":
		UiWidgets.clear_children_safe(_modal_body)
		_set_modal_header("中关村创业名人堂 · 商业成就与历代荣耀榜", "跨存档永久记录 16 项商业成就与历代 Top 10 企业家荣耀战绩", "report")
		HallOfFamePanel.render_hall_of_fame(
			_modal_body,
			_hof_tab,
			func(idx: int) -> void:
				_hof_tab = idx
				sfx_requested.emit("click")
				refresh()
		)
		return
	if _current_panel == "credits":
		UiWidgets.clear_children_safe(_modal_body)
		_set_modal_header("关于《创业之路》 · 制作致谢与合规声明", "Godot 4.3 开源组件致谢、自适应配乐系统、AI 辅助创作透明披露与原创致敬声明", "news")
		HallOfFamePanel.render_credits(_modal_body)
		return
	if data == null or state == null:
		return
	if _current_panel == "landmark":
		UiWidgets.clear_children_safe(_drawer_body)
		if not _guide_goal_label.is_empty() and _guide_goal_panel == "landmark":
			_drawer_body.add_child(_build_guide_goal_strip())
		_render_landmark_drawer(_current_arg)
		return

	UiWidgets.clear_children_safe(_modal_body)

	if not _guide_goal_label.is_empty() and _guide_goal_panel == _current_panel:
		_modal_body.add_child(_build_guide_goal_strip())

	match _current_panel:
		"estate":
			_set_modal_header("中关村地产与储备空地总览（14 地标 + 8 空地）", "租入/买断成熟写字楼，或在中关村 36×36 科创城拍下储备空地囤地升值、自主开工自建总部/卖场/研发中心/工厂", "estate")
			_render_estate_overview()
		"market":
			_set_modal_header("中关村卖场 · 商城货架、广宣与代理签约大厅", "卖场规模决定月零售吞吐量与代理柜位上限 · 按年份陆续解锁 %d 款时代货架、到点自动退市" % data.catalog_products.size(), "market")
			_render_market_panel()
		"research":
			_set_modal_header("研发中心 · 20 品类三维权重立项工坊", "自研产品依托研发中心并行槽位与团队实力 · 租建独立研发中心可扩充至 4 条并行研发线", "research")
			_render_research_panel()
		"factory":
			_set_modal_header("生产工厂 · 外部代工与自有制造中心", "前期可委托外部合作代工厂生产自研硬件，后期在地图自建工厂直降 15%~36% 成本并承接 OEM 订单创收", "factory")
			V2Panels.render_factory(
				_modal_body, state, data,
				func(res: Dictionary, sk: String) -> void: _notify(res, sk),
				func() -> void: _goto_map_for_role("factory"),
				func() -> void: open_panel("research"),
				_selected_foundry_id,
				func(fid: String) -> void:
					_selected_foundry_id = fid
					sfx_requested.emit("click")
					refresh()
			)
		"talent":
			_set_modal_header("中关村人才招聘与友商名将录", "普通人才在【海淀人才市场】直招 · 传奇人物皆供职于各自中关村公司，须在【友商名将录】高薪挖角", "talent")
			_render_talent_panel()
		"stocks":
			if StockSim.is_market_open(state):
				_set_modal_header("中关村科创股市、银行信贷与 IPO 上市", "科技股按年代陆续 IPO 挂牌 · 1992年南巡后达成门槛可敲钟上市并挂牌本公司股票", "finance")
			else:
				_set_modal_header("中关村银行信贷中心（沪深股市筹建中）", "当前开放低息科技发展贷与提前还贷 · 1990年12月 沪深交易所开市后升级为科创股市", "finance")
			V2Panels.render_stocks(
				_modal_body, state, data, _selected_stock_id,
				func(sid: int) -> void:
					_selected_stock_id = sid
					sfx_requested.emit("click")
					refresh(),
				func(res: Dictionary, sk: String) -> void: _notify(res, sk)
			)
		"rivalry":
			if ProgressionSim.is_unlocked(state, "espionage_law"):
				_set_modal_header("商业情报（SPY）、海淀法务诉讼与友商谈判", "黑白双路径商战：既可情报刺探与维权诉讼，也可登门拜访活跃友商掌门谈合作", "projects")
			else:
				_set_modal_header("中关村行业商战外交与市场情报", "拜访活跃友商掌门结盟联促或刺探市场景气，把握中关村竞合先机", "projects")
			RivalryPanel.render(
				_modal_body, state, data,
				func(res: Dictionary, sk: String) -> void: _notify(res, sk),
				func(rvid: int) -> void: open_panel("rival_interact", rvid),
				_rivalry_tab,
				func(tidx: int) -> void:
					_rivalry_tab = tidx
					sfx_requested.emit("click")
					refresh()
			)
		"staff_chat":
			_set_modal_header("办公室一对一交谈 · 员工羁绊与任务委派", "与麾下干将谈心、发红包、委派专项攻坚或夜校进修，默契满 80 晋升【创业合伙人】", "talent")
			V2Panels.render_staff_chat(
				_modal_body, state, _current_arg,
				func(res: Dictionary, sk: String) -> void: _notify(res, sk)
			)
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
					var res: Dictionary = ProgressionSim.apply_era_choice(state, ci)
					if bool(res.get("ok", false)):
						sfx_requested.emit("fanfare")
						close_panel(true)
						state_changed.emit(String(res.get("msg", "")))
					else:
						_notify(res, "alert")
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
						sfx_requested.emit("fanfare")
						close_panel(true)
						state_changed.emit(String(res.get("msg", "")))
					else:
						_notify(res, "alert")
			)
		"saves":
			_set_modal_header("多槽位本地存档与功成身退", "随时切换 3 个独立经营帝国存档，或提前进入中关村名人堂终局评价", "save")
			V2Panels.render_saves(
				_modal_body, state,
				func(slot: int) -> void: save_slot_requested.emit(slot),
				func(slot: int) -> void: load_slot_requested.emit(slot),
				func() -> void: open_panel("ending")
			)
		"ending":
			_set_modal_header("中关村名人堂 · 创业终局评价殿堂", "回望从 1984 电子一条街至今的创业辉煌历程与十项里程碑成就", "report")
			V2Panels.render_ending(
				_modal_body, state, data,
				func() -> void: restart_requested.emit(),
				func() -> void: close_panel(),
				func() -> void: open_panel("hall_of_fame", 1)
			)
		"report":
			var rk_rep: Dictionary = RivalAiSim.company_rankings(state, data)
			var tot_rep: int = int(rk_rep.get("total", 9))
			_set_modal_header("总裁驾驶舱 · 财务趋势、全村 %d 强与荣誉柜" % tot_rep, "掌控月度现金流、中关村 %d 家活跃企业实时财富排名、时代主线、年度峰会奖杯与 %d 项里程碑" % [tot_rep, data.milestones.size()], "report")
			_render_report_panel()
		"newspaper":
			var act_rv_n: int = RivalAiSim.active_rivals(state).size()
			_set_modal_header("《中关村商报》月度商业头版与行业榜", "每月追踪 %d 家活跃友商新品研发、品类市占风云、地标争夺与科创股市龙虎榜（快捷键 N）" % act_rv_n, "news")
			V2Panels.render_newspaper(
				_modal_body, state, data, _newspaper_idx,
				func(next_idx: int) -> void:
					_newspaper_idx = next_idx
					sfx_requested.emit("click")
					refresh()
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
				func(pid: String, parg: int) -> void: open_panel(pid, parg),
				func() -> void: close_panel(),
				_notice_remaining
			)
		_:
			push_error("GamePanels.refresh: unknown panel_id '%s'" % _current_panel)
			close_panel(true)


func _set_modal_header(title: String, sub: String, icon_name: String) -> void:
	_modal_title.text = title
	_modal_sub.text = sub
	_modal_icon.texture = ThemeFactory.get_icon(icon_name)

	# 品牌统一抬头：研发/卖场采用深炭玉金属控制台底盘；其余经营面板墨蓝配暖纸；报刊保留朱红宣纸
	var hdr_bg: Color = ThemeFactory.COL_BRAND_NAVY
	var hdr_acc: Color = ThemeFactory.COL_GOLD
	var canvas_bg: Color = ThemeFactory.COL_MODAL_CANVAS
	var is_console_panel: bool = (_current_panel == "research" or _current_panel == "market")
	if _current_panel == "newspaper" or _current_panel == "monthly_gazette":
		hdr_bg = Color("#4A1416")
		canvas_bg = ThemeFactory.COL_NEWSPRINT
	elif is_console_panel:
		canvas_bg = Color("#0E1715")
	_modal_card.material = null if is_console_panel else ThemeFactory.get_ui_shader_material("parchment_grain")
	if _modal_scroll != null:
		var vsb: VScrollBar = _modal_scroll.get_v_scroll_bar()
		if vsb != null:
			if is_console_panel:
				vsb.add_theme_stylebox_override("scroll", ThemeFactory.make_box(Color("#0B1311"), Color(0, 0, 0, 0), 4, 0, 2, 2))
				vsb.add_theme_stylebox_override("grabber", ThemeFactory.make_box(Color("#2F4942"), Color(0, 0, 0, 0), 4, 0, 0, 0))
				vsb.add_theme_stylebox_override("grabber_highlight", ThemeFactory.make_box(Color("#486D63"), Color(0, 0, 0, 0), 4, 0, 0, 0))
				vsb.add_theme_stylebox_override("grabber_pressed", ThemeFactory.make_box(Color("#C9973E"), Color(0, 0, 0, 0), 4, 0, 0, 0))
			else:
				for sb_k in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
					vsb.remove_theme_stylebox_override(sb_k)

	var card_sb: StyleBoxFlat = ThemeFactory.make_box(canvas_bg, Color(0.75, 0.58, 0.28, 0.62), 14, 1, 0, 0, 28)
	card_sb.shadow_color = Color(0.08, 0.07, 0.05, 0.44)
	card_sb.shadow_offset = Vector2(0, 12)
	_modal_card.add_theme_stylebox_override("panel", card_sb)
	var hsb: StyleBoxFlat = StyleBoxFlat.new()
	hsb.bg_color = hdr_bg
	hsb.border_color = hdr_acc
	hsb.border_width_bottom = 2
	hsb.corner_radius_top_left = 13
	hsb.corner_radius_top_right = 13
	hsb.corner_radius_bottom_left = 0
	hsb.corner_radius_bottom_right = 0
	hsb.content_margin_left = 22
	hsb.content_margin_right = 20
	hsb.content_margin_top = 12
	hsb.content_margin_bottom = 12
	_modal_hdr_panel.add_theme_stylebox_override("panel", hsb)
	_modal_title.add_theme_color_override("font_color", Color("#F6EEDC"))
	_modal_sub.add_theme_font_size_override("font_size", 13)
	_modal_sub.add_theme_color_override("font_color", Color("#D9C79E"))
	var ic_sb: StyleBoxFlat = ThemeFactory.make_box(Color("#121D1A"), Color(0.86, 0.68, 0.34, 0.72), 10, 1, 5, 5, 2)
	ic_sb.border_width_top = 2
	_modal_icon_wrap.add_theme_stylebox_override("panel", ic_sb)
	_modal_icon.modulate = Color.WHITE
	if _modal_fade_overlay != null:
		_modal_fade_overlay.visible = not (_current_panel in ["monthly_gazette", "poach_negotiate", "npc_event", "era_event"])
		var gtex_f: GradientTexture2D = _modal_fade_overlay.texture as GradientTexture2D
		if gtex_f != null and gtex_f.gradient != null:
			gtex_f.gradient.colors = PackedColorArray([
				Color(canvas_bg.r, canvas_bg.g, canvas_bg.b, 0.0),
				Color(canvas_bg.r, canvas_bg.g, canvas_bg.b, 0.80),
				Color(canvas_bg.r, canvas_bg.g, canvas_bg.b, 1.0),
			])


# ==============================================================================
# 1. 右侧滑出式写字楼商业抽屉
# ==============================================================================
func _render_landmark_drawer(lm_id: int) -> void:
	var lm: Dictionary = data.landmarks_by_id.get(lm_id, {})
	if lm.is_empty():
		return
	var site: Dictionary = EstateSim.get_site_by_landmark(state, lm_id)
	var ztype: String = String(lm.get("zone_type", "mixed"))
	var zlabel: String = String(lm.get("zone_label", EstateSim.ZONE_LABELS.get(ztype, "综合商办写字楼")))

	var cap: PanelContainer = PanelContainer.new()
	var cap_acc: Color = Color("#63C2B0") if ztype == "factory" else Color("#DFB462")
	var cap_sb: StyleBoxFlat = ThemeFactory.make_box(Color("#1C2421"), cap_acc, 10, 1, 14, 11, 4)
	cap_sb.border_width_bottom = 2
	cap.add_theme_stylebox_override("panel", cap_sb)
	_drawer_body.add_child(cap)

	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 8)
	cap.add_child(top_h)
	var t_box: VBoxContainer = VBoxContainer.new()
	t_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_box.add_theme_constant_override("separation", 2)
	top_h.add_child(t_box)
	t_box.add_child(UiWidgets.make_label(String(lm["name"]), 19, Color("#F8FAFC"), true))
	t_box.add_child(UiWidgets.make_label("%s · 坐标 (%d, %d)" % [zlabel, int(lm["col"]), int(lm["row"])], 12, cap_acc, true))
	var b_cls: Button = Button.new()
	b_cls.text = "关闭"
	b_cls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemeFactory.style_close_dark_button(b_cls)
	UiWidgets.attach_button_juice(b_cls)
	b_cls.pressed.connect(close_panel)
	top_h.add_child(b_cls)

	# 嵌入带蓝图网格、分区标识与地段星级的 2.5D 大厦商业预览舞台
	var is_vac: bool = EstateSim.is_vacant_plot(lm)
	var is_constructing: bool = (not site.is_empty() and String(site.get("mode", "")) == "constructing")
	var built_r: String = String(site.get("role", "")) if (not site.is_empty() and String(site.get("mode", "")) == "owned") else ""
	var is_vac_unbuilt_p: bool = is_vac and built_r.is_empty()
	var btex: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm, built_r)
	if btex != null:
		var fl_cnt: int = int(lm.get("floors", 8))
		var star_lbl: String = "★★★★★ 地标之王" if fl_cnt >= 22 else ("★★★★ 黄金地段" if (fl_cnt >= 14 or is_vac) else "★★★ 核心旺铺")
		var z_short: String = ("在建工程 · 剩%d月" % int(site.get("build_months_left", 1))) if is_constructing else ("储备空地 · 可自建" if is_vac_unbuilt_p else ("工业制造基地" if ztype == "factory" else ("科研软件园" if ztype == "rd_office" else ("商业卖场旺铺" if ztype == "mall" else "综合商办核心"))))
		var stage: UiWidgets.BlueprintPreviewStage = UiWidgets.BlueprintPreviewStage.new(btex, z_short, cap_acc, star_lbl, is_vac_unbuilt_p)
		stage.custom_minimum_size = Vector2(0, 108)
		_drawer_body.add_child(stage)

	# 2×2 KPI 数据格
	var g: GridContainer = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 7)
	_drawer_body.add_child(g)
	var cur_r: int = EstateSim.current_rent(lm, state.year)
	var cur_b: int = EstateSim.effective_buy_price(lm, state.year, state.month)
	var cur_bc: int = EstateSim.current_build_cost(lm, state.year)
	var cap_sc: float = EstateSim.era_capacity_scale(state.year)
	var is_fac_zone: bool = ztype == "factory"
	var is_vac_unbuilt: bool = is_vac and (site.is_empty() or String(site.get("mode", "")) == "land_only" or is_constructing)
	if is_vac_unbuilt:
		g.add_child(UiWidgets.make_kpi_tile("规划容积 / 工位", "可建 %d 层 · %d 人" % [int(lm["floors"]), int(lm["staff_capacity"])], ThemeFactory.COL_TEXT))
		if is_fac_zone:
			g.add_child(UiWidgets.make_kpi_tile("自建工厂产能", "%d 台/月" % int(round(float(int(lm.get("factory_capacity", 760))) * cap_sc)), ThemeFactory.COL_TEAL))
		else:
			g.add_child(UiWidgets.make_kpi_tile("自建卖场吞吐", "%d 台/月" % int(round(float(int(lm["store_capacity"])) * cap_sc)) if int(lm["store_capacity"]) > 0 else "专精研发中心", ThemeFactory.COL_PRIMARY))
		g.add_child(UiWidgets.make_kpi_tile("%d年土地拍价" % state.year, ThemeFactory.fmt_compact_money(cur_b), ThemeFactory.COL_AMBER_HOVER))
		g.add_child(UiWidgets.make_kpi_tile("%d年建安造价" % state.year, ThemeFactory.fmt_compact_money(cur_bc), ThemeFactory.COL_GREEN_DARK))
	else:
		g.add_child(UiWidgets.make_kpi_tile("建筑层高 / 工位", "%d 层 · %d 人" % [int(lm["floors"]), int(site.get("staff_capacity", lm["staff_capacity"])) if not site.is_empty() else int(lm["staff_capacity"])], ThemeFactory.COL_TEXT))
		if is_fac_zone:
			g.add_child(UiWidgets.make_kpi_tile("工厂月产能", "%d 台/月" % int(round(float(int(site.get("factory_capacity", lm.get("factory_capacity", 480)))) * cap_sc)), ThemeFactory.COL_TEAL))
		else:
			var eff_store_cap: int = int(site.get("store_capacity", lm["store_capacity"])) if not site.is_empty() else int(lm["store_capacity"])
			g.add_child(UiWidgets.make_kpi_tile("卖场月吞吐", "%d 台/月" % int(round(float(eff_store_cap) * cap_sc)) if eff_store_cap > 0 else "纯科研办公楼", ThemeFactory.COL_PRIMARY))
		var is_owned_now: bool = (not site.is_empty() and String(site.get("mode", "")) == "owned")
		var owned_rent_inc: int = int(EstateSim.site_monthly_rental_breakdown(state, data, site)["total"]) if is_owned_now else EstateSim.owned_site_monthly_rental_income(lm, "owned", state.year)
		g.add_child(UiWidgets.make_kpi_tile(
			"自有物业月收租" if is_owned_now else "%d年承租月租" % state.year,
			("+%s/月" % ThemeFactory.fmt_compact_money(owned_rent_inc)) if is_owned_now else ThemeFactory.fmt_money(cur_r),
			ThemeFactory.COL_GREEN_DARK if is_owned_now else ThemeFactory.COL_TEXT_SUB
		))
		g.add_child(UiWidgets.make_kpi_tile("%d年整栋市价" % state.year, ThemeFactory.fmt_compact_money(EstateSim.site_market_value(lm, "owned", state.year)), ThemeFactory.COL_AMBER_HOVER))

	# 片区特色与时代风口红利提示条
	var dinfo: Dictionary = EstateSim.landmark_district_info(lm, state.year)
	var is_hot_d: bool = bool(dinfo.get("is_hotspot", false))
	var dist_card: PanelContainer = PanelContainer.new()
	dist_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(
		ThemeFactory.COL_AMBER_SOFT if is_hot_d else ThemeFactory.COL_PRIMARY_SOFT,
		ThemeFactory.COL_AMBER if is_hot_d else ThemeFactory.COL_PRIMARY.lightened(0.45),
		9, 1, 10, 6
	))
	_drawer_body.add_child(dist_card)
	var dv_d: VBoxContainer = VBoxContainer.new()
	dv_d.add_theme_constant_override("separation", 3)
	dist_card.add_child(dv_d)
	var dh_d: HBoxContainer = HBoxContainer.new()
	dh_d.add_theme_constant_override("separation", 6)
	dv_d.add_child(dh_d)
	dh_d.add_child(UiWidgets.make_badge(
		String(dinfo.get("badge", "核心片区")),
		ThemeFactory.COL_AMBER_HOVER if is_hot_d else ThemeFactory.COL_PRIMARY,
		Color.WHITE
	))
	var dist_perk: Label = UiWidgets.make_label(
		String(dinfo.get("hotspot_perk", "")) if is_hot_d else ("红利期 %s" % String(dinfo.get("hotspot_window", ""))),
		11, Color("#9A3412") if is_hot_d else ThemeFactory.COL_MUTED, is_hot_d
	)
	dist_perk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dist_perk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh_d.add_child(dist_perk)
	var dist_base: Label = UiWidgets.make_label("片区常驻：" + String(dinfo.get("base_perk", "")), 11, ThemeFactory.COL_TEXT_SUB)
	dist_base.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv_d.add_child(dist_base)

	# 商业投资测算条（直观呈现买断回本周期与中关村地价升值红利）
	var roi_strip: PanelContainer = PanelContainer.new()
	roi_strip.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FAF5E8"), Color("#E6D2A2"), 9, 1, 11, 6))
	_drawer_body.add_child(roi_strip)
	var roi_txt: String = ""
	var est_rent_inc: int = EstateSim.owned_site_monthly_rental_income(lm, "owned", state.year)
	if is_vac_unbuilt:
		var tot_dev: int = maxi(1, cur_b + cur_bc)
		var land_pct: int = int(round(float(cur_b) * 100.0 / float(tot_dev)))
		roi_txt = "投资测算：拍地+建安总计 %s（地价 %d%% / 建安 %d%%）· 囤地免租享中关村核心地价升值，竣工后余层月收租 %s" % [
			ThemeFactory.fmt_compact_money(tot_dev), land_pct, 100 - land_pct, ThemeFactory.fmt_compact_money(est_rent_inc)
		]
	else:
		roi_txt = "整栋产权收益：永久免缴自用月租 %s + 余层对外月收租 %s · 享中关村核心写字楼长期升值与银行授信抵押" % [
			ThemeFactory.fmt_compact_money(cur_r), ThemeFactory.fmt_compact_money(est_rent_inc)
		]
	var roi_l: Label = UiWidgets.make_label(roi_txt, 11, Color("#854D0E"), true)
	roi_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roi_strip.add_child(roi_l)

	# 若有 30 家 AI 劲敌入驻该大楼，醒目展示商业竞争情报并提供一键登门拜访掌门入口
	var rv_site: Dictionary = RivalAiSim.get_rival_site(state, lm_id)
	# 复刻《千人小镇》杂志编辑风「此刻在这里 · 楼内驻留人物」实况卡片
	if EstateSim.is_landmark_open(lm, state.year) and not is_vac_unbuilt:
		_render_landmark_occupants_card(lm_id, site, rv_site)

	if not rv_site.is_empty():
		var rv_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
		_drawer_body.add_child(rv_card)
		var rvh: HBoxContainer = HBoxContainer.new()
		rvh.add_theme_constant_override("separation", 8)
		rv_card.add_child(rvh)
		var rvv: VBoxContainer = VBoxContainer.new()
		rvv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvv.add_theme_constant_override("separation", 2)
		rvh.add_child(rvv)
		rvv.add_child(UiWidgets.make_label("劲敌驻扎 · %s" % String(rv_site.get("rival_name", "友商")), 13, ThemeFactory.COL_RED_DARK, true))
		var rvd: Label = UiWidgets.make_label("自 %s 入驻 · 买断可清空对手（额外声望+3）" % String(rv_site.get("since_date", "")), 11, ThemeFactory.COL_TEXT_SUB)
		rvd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rvv.add_child(rvd)
		var b_vis: Button = Button.new()
		b_vis.text = "拜访掌门"
		b_vis.custom_minimum_size = Vector2(78, 30)
		ThemeFactory.style_accent_button(b_vis, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED, Color.WHITE, 8)
		var rvid_cap: int = int(rv_site.get("rival_id", -1))
		b_vis.pressed.connect(func() -> void: open_panel("rival_interact", rvid_cap))
		rvh.add_child(b_vis)

	if not EstateSim.is_landmark_open(lm, state.year):
		var c_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		_drawer_body.add_child(c_card)
		var cv_u: VBoxContainer = VBoxContainer.new()
		cv_u.add_theme_constant_override("separation", 4)
		c_card.add_child(cv_u)
		cv_u.add_child(UiWidgets.make_label(("土地储备规划中 · 预计 %d 年挂牌拍卖" if is_vac else "规划建设中 · 预计 %d 年竣工招商") % int(lm.get("open_year", 1987)), 14, ThemeFactory.COL_AMBER_HOVER, true))
		var cd_u: Label = UiWidgets.make_label("海淀中关村随年代分批开发，该%s将在 %d 年正式开放，届时可抢先拍地或入驻！" % ["地块" if is_vac else "地标", int(lm.get("open_year", 1987))], 12, ThemeFactory.COL_TEXT_SUB)
		cd_u.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv_u.add_child(cd_u)
	elif is_constructing:
		var tot_bm: int = maxi(1, int(site.get("build_months_total", 9)))
		var rem_bm: int = clampi(int(site.get("build_months_left", 1)), 1, tot_bm)
		var done_bm: int = maxi(0, tot_bm - rem_bm)
		var tgt_r_lbl: String = String(EstateSim.ROLE_LABELS.get(String(site.get("target_role", "hq")), "自建大楼"))
		var is_rushed: bool = bool(site.get("build_rush", false))
		var con_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		_drawer_body.add_child(con_card)
		var conv: VBoxContainer = VBoxContainer.new()
		conv.add_theme_constant_override("separation", 6)
		con_card.add_child(conv)
		conv.add_child(UiWidgets.make_label("正在火热施工 · 目标【%s】" % tgt_r_lbl, 14, ThemeFactory.COL_AMBER_HOVER, true))
		var con_pb: ProgressBar = ProgressBar.new()
		con_pb.min_value = 0.0
		con_pb.max_value = float(tot_bm)
		con_pb.value = float(done_bm)
		con_pb.show_percentage = false
		con_pb.custom_minimum_size = Vector2(0, 12)
		con_pb.add_theme_stylebox_override("background", ThemeFactory.make_box(Color("#E5D8BA"), Color("#C8B48A"), 5, 1, 0, 0))
		con_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_AMBER_HOVER, Color(0, 0, 0, 0), 5, 0, 0, 0))
		conv.add_child(con_pb)
		var con_info: Label = UiWidgets.make_label(
			"工程进度：%d / %d 个月（还剩 %d 个月封顶竣工%s）· 竣工后立即投入运营并开放富余楼层招租 NPC！" % [
				done_bm, tot_bm, rem_bm, " · 已三班倒赶工" if is_rushed else ""
			], 12, ThemeFactory.COL_TEXT_SUB
		)
		con_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		conv.add_child(con_info)
		if not is_rushed and rem_bm >= 2:
			var rush_delta: int = maxi(10000, EstateSim.current_build_cost(lm, state.year, true) - EstateSim.current_build_cost(lm, state.year, false))
			var est_save_m: int = maxi(1, int(floor(float(rem_bm) * 0.35)))
			var b_rush_now: Button = UiWidgets.make_icon_button("追加赶工提速（%s · 提前 %d 个月竣工）" % [ThemeFactory.fmt_compact_money(rush_delta), est_save_m], "estate")
			b_rush_now.custom_minimum_size = Vector2(0, 38)
			ThemeFactory.style_role_button(b_rush_now, "gold")
			UiWidgets.apply_affordability(b_rush_now, state.cash, rush_delta)
			b_rush_now.pressed.connect(func() -> void: _notify(EstateSim.rush_constructing_site(state, data, lm_id), "fanfare"))
			conv.add_child(b_rush_now)
	elif is_vac and (site.is_empty() or String(site.get("mode", "")) == "land_only"):
		var owns_land: bool = not site.is_empty()
		var allowed_v: Array = EstateSim.allowed_roles_for_landmark(lm)
		if owns_land:
			var l_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN, ThemeFactory.COL_GREEN_SOFT)
			_drawer_body.add_child(l_card)
			var lv_o: VBoxContainer = VBoxContainer.new()
			l_card.add_child(lv_o)
			var lt1: Label = UiWidgets.make_label("已拍下该储备空地产权（免月租 · 逐年升值）", 14, ThemeFactory.COL_GREEN_DARK, true)
			lt1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lv_o.add_child(lt1)
			var lt2: Label = UiWidgets.make_label("当前地价估值 %s · 随时可支付造价 %s 开工自建大楼！" % [ThemeFactory.fmt_compact_money(cur_b), ThemeFactory.fmt_compact_money(cur_bc)], 12, ThemeFactory.COL_TEXT_SUB)
			lt2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lv_o.add_child(lt2)
		else:
			var b_land: Button = UiWidgets.make_icon_button("先拍下空地产权囤地升值（%s · 声望+4）" % ThemeFactory.fmt_compact_money(cur_b), "estate")
			b_land.custom_minimum_size = Vector2(0, 42)
			ThemeFactory.style_accent_button(b_land, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			UiWidgets.apply_affordability(b_land, state.cash, cur_b)
			b_land.pressed.connect(func() -> void: _notify(EstateSim.buy_vacant_land(state, data, lm_id), "cash"))
			_drawer_body.add_child(b_land)

		var rush_row: HBoxContainer = HBoxContainer.new()
		rush_row.add_theme_constant_override("separation", 6)
		_drawer_body.add_child(rush_row)
		var b_norm_m: Button = Button.new()
		b_norm_m.text = "常规工期 (6–9月)"
		b_norm_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_norm_m.custom_minimum_size = Vector2(0, 28)
		b_norm_m.add_theme_font_size_override("font_size", 11)
		if not _build_rush_mode:
			ThemeFactory.style_accent_button(b_norm_m, ThemeFactory.COL_BRAND_NAVY, ThemeFactory.COL_BRAND_NAVY_HOVER, ThemeFactory.COL_BRAND_CREAM_TEXT, 7)
		else:
			ThemeFactory.style_ghost_button(b_norm_m, ThemeFactory.COL_MUTED, 7)
		b_norm_m.pressed.connect(func() -> void:
			_build_rush_mode = false
			refresh()
		)
		rush_row.add_child(b_norm_m)
		var b_rush_m: Button = Button.new()
		b_rush_m.text = "赶工提速 (+25%造价 · 缩至4–6月)"
		b_rush_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_rush_m.custom_minimum_size = Vector2(0, 28)
		b_rush_m.add_theme_font_size_override("font_size", 11)
		if _build_rush_mode:
			ThemeFactory.style_accent_button(b_rush_m, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 7)
		else:
			ThemeFactory.style_ghost_button(b_rush_m, ThemeFactory.COL_AMBER_HOVER, 7)
		b_rush_m.pressed.connect(func() -> void:
			_build_rush_mode = true
			refresh()
		)
		rush_row.add_child(b_rush_m)

		var eff_bc: int = EstateSim.current_build_cost(lm, state.year, _build_rush_mode)
		var cost_dev: int = eff_bc if owns_land else (cur_b + eff_bc)
		var act_prefix: String = ("赶工自建" if _build_rush_mode else "开工自建") if owns_land else ("拍地赶工自建" if _build_rush_mode else "拍地开工自建")
		_drawer_body.add_child(UiWidgets.make_label("%s符合规划的自有大楼（总计 %s · 竣工永久免租）：" % [act_prefix, ThemeFactory.fmt_compact_money(cost_dev)], 12, ThemeFactory.COL_TEXT, true))
		for r_opt in allowed_v:
			var r_key: String = String(r_opt)
			var r_lbl: String = String(EstateSim.ROLE_LABELS.get(r_key, "旗舰大楼"))
			var r_mo: int = EstateSim.construction_months_for(r_key, _build_rush_mode)
			var r_icon: String = "market" if r_key == "store" else ("research" if r_key == "lab" else ("factory" if r_key == "factory" else "estate"))
			var r_col: Color = ThemeFactory.COL_GREEN_DARK if r_key == "store" else (ThemeFactory.COL_PRIMARY if r_key == "lab" else (ThemeFactory.COL_TEAL if r_key == "factory" else Color("#B45309")))
			var b_dev: Button = UiWidgets.make_icon_button("%s【%s】（%d个月 · %s）" % [act_prefix, r_lbl, r_mo, ThemeFactory.fmt_compact_money(cost_dev)], r_icon)
			b_dev.custom_minimum_size = Vector2(0, 40)
			ThemeFactory.style_accent_button(b_dev, r_col, r_col.lightened(0.1))
			UiWidgets.apply_affordability(b_dev, state.cash, cost_dev)
			var rush_cap: bool = _build_rush_mode
			b_dev.pressed.connect(func() -> void: _notify(EstateSim.develop_vacant_land(state, data, lm_id, r_key, rush_cap), "fanfare"))
			_drawer_body.add_child(b_dev)
	elif site.is_empty():
		var allowed_r: Array = EstateSim.allowed_roles_for_landmark(lm)
		var is_rv_occ: bool = not rv_site.is_empty()
		var rv_co_nm: String = String(rv_site.get("rival_name", "友商"))
		var hdr_s_d: String = "多租户大厦（【%s】已入驻，剩余楼层仍可租入扩建；买断产权可清空对方）" % rv_co_nm if is_rv_occ else "选择符合规划的入驻方案（%s）" % zlabel
		var hdr_l_d: Label = UiWidgets.make_label(hdr_s_d, 13, ThemeFactory.COL_AMBER_HOVER if is_rv_occ else ThemeFactory.COL_TEXT, true)
		hdr_l_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_drawer_body.add_child(hdr_l_d)
		if allowed_r.has("store"):
			var b_store: Button = UiWidgets.make_icon_button("租入开设【专卖卖场】（代理柜位+2 · 押金 %s）" % ThemeFactory.fmt_money(cur_r), "market")
			b_store.custom_minimum_size = Vector2(0, 40)
			ThemeFactory.style_role_button(b_store, "navy")
			UiWidgets.apply_affordability(b_store, state.cash, cur_r)
			_guide_pulse(b_store, "lease_site")
			b_store.pressed.connect(func() -> void: _notify(EstateSim.lease_landmark(state, data, lm_id, "store")))
			_drawer_body.add_child(b_store)

		if allowed_r.has("lab"):
			var b_lab: Button = UiWidgets.make_icon_button("租入开设【研发中心】（并行槽位+1 · 押金 %s）" % ThemeFactory.fmt_money(cur_r), "research")
			b_lab.custom_minimum_size = Vector2(0, 40)
			ThemeFactory.style_accent_button(b_lab, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			UiWidgets.apply_affordability(b_lab, state.cash, cur_r)
			_guide_pulse(b_lab, "lease_site")
			b_lab.pressed.connect(func() -> void: _notify(EstateSim.lease_landmark(state, data, lm_id, "lab")))
			_drawer_body.add_child(b_lab)

		if allowed_r.has("factory"):
			var scaled_fac_cap: int = int(round(float(maxi(420, int(lm.get("factory_capacity", 480)))) * cap_sc))
			var b_fac: Button = UiWidgets.make_icon_button("租入开设【生产工厂】（月产能 %d · 押金 %s）" % [scaled_fac_cap, ThemeFactory.fmt_money(cur_r)], "factory")
			b_fac.custom_minimum_size = Vector2(0, 40)
			ThemeFactory.style_accent_button(b_fac, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
			UiWidgets.apply_affordability(b_fac, state.cash, cur_r)
			_guide_pulse(b_fac, "lease_site")
			b_fac.pressed.connect(func() -> void: _notify(EstateSim.lease_landmark(state, data, lm_id, "factory")))
			_drawer_body.add_child(b_fac)

		var buy_role: String = "factory" if is_fac_zone else ("lab" if ztype == "rd_office" else ("store" if ztype == "mall" else "hq"))
		var buy_slot_hint: String = " · 代理柜位+5" if buy_role == "store" else (" · 代理柜位+1" if buy_role == "hq" else "")
		var b_buy: Button = UiWidgets.make_icon_button("整栋买断产权（%s%s · 升值免租）" % [ThemeFactory.fmt_compact_money(cur_b), buy_slot_hint], "estate")
		b_buy.custom_minimum_size = Vector2(0, 40)
		ThemeFactory.style_accent_button(b_buy, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		UiWidgets.apply_affordability(b_buy, state.cash, cur_b)
		b_buy.pressed.connect(func() -> void: _notify(EstateSim.buy_landmark(state, data, lm_id, buy_role)))
		_drawer_body.add_child(b_buy)
	else:
		var st_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN, ThemeFactory.COL_GREEN_SOFT)
		_drawer_body.add_child(st_card)
		var sv: VBoxContainer = VBoxContainer.new()
		st_card.add_child(sv)
		var is_own: bool = String(site["mode"]) == "owned"
		var site_role: String = String(site.get("role", ""))
		sv.add_child(UiWidgets.make_label("已入驻 · %s · Lv.%d" % [String(EstateSim.ROLE_LABELS.get(site_role, "据点")), int(site["level"])], 15, ThemeFactory.COL_GREEN_DARK, true))
		var r_bd_st: Dictionary = EstateSim.site_monthly_rental_breakdown(state, data, site) if is_own else {}
		var own_inc_st: int = int(r_bd_st.get("total", 0))
		var npc_inc_st: int = int(r_bd_st.get("npc_rent", 0))
		var rent_sub_txt: String = ""
		if is_own:
			rent_sub_txt = "自有整栋产权（永久免租 · 月收租 +%s = 散租 %s + NPC %s）" % [
				ThemeFactory.fmt_compact_money(own_inc_st),
				ThemeFactory.fmt_compact_money(int(r_bd_st.get("base_rent", 0))),
				ThemeFactory.fmt_compact_money(npc_inc_st),
			] if npc_inc_st > 0 else "自有整栋产权（永久免租 · 散租保底 +%s/月 · 可招商 NPC 增收）" % ThemeFactory.fmt_compact_money(own_inc_st)
		else:
			rent_sub_txt = "在租中 · 当前月租 %s" % ThemeFactory.fmt_money(int(site["monthly_rent"]))
		var rs_lbl: Label = UiWidgets.make_label(rent_sub_txt, 12, ThemeFactory.COL_TEXT_SUB)
		rs_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv.add_child(rs_lbl)
		if site_role == "hq":
			var b_enter_off: Button = UiWidgets.make_icon_button("进入公司总部实景 →", "dashboard")
			b_enter_off.custom_minimum_size = Vector2(0, 38)
			ThemeFactory.style_role_button(b_enter_off, "gold")
			b_enter_off.pressed.connect(func() -> void: office_view_requested.emit())
			_drawer_body.add_child(b_enter_off)

		# 自有产权大厦：富余楼层招租给中关村 NPC 友商（额外月租 + 每月外交关系 +1 + 随时清退）
		if is_own:
			var max_ts: int = EstateSim.max_tenant_slots(lm)
			var cur_tenants: Array = site.get("tenants", []) as Array
			var t_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, Color("#FBF7EC"))
			_drawer_body.add_child(t_card)
			var tv: VBoxContainer = VBoxContainer.new()
			tv.add_theme_constant_override("separation", 6)
			t_card.add_child(tv)
			tv.add_child(UiWidgets.make_label(
				"富余楼层对外招租 NPC（%d / %d 席 · 额外月租 +%s）" % [cur_tenants.size(), max_ts, ThemeFactory.fmt_compact_money(npc_inc_st)],
				12, Color("#78480B"), true
			))
			for raw_tn in cur_tenants:
				var tn: Dictionary = raw_tn as Dictionary
				var t_rid: int = int(tn.get("rival_id", -1))
				var t_row: HBoxContainer = HBoxContainer.new()
				t_row.add_theme_constant_override("separation", 5)
				tv.add_child(t_row)
				var t_lbl: Label = UiWidgets.make_label(
					"%s · +%s/月 · 剩%d月" % [
						String(tn.get("name", "租客")),
						ThemeFactory.fmt_compact_money(int(tn.get("monthly_rent", 0))),
						int(tn.get("months_left", 12)),
					], 11, ThemeFactory.COL_GREEN_DARK, true
				)
				t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				t_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
				t_lbl.tooltip_text = "%s 入驻中（月租 +%s · 剩余 %d 月 · 每月外交关系 +1）" % [
					String(tn.get("name", "租客")),
					ThemeFactory.fmt_compact_money(int(tn.get("monthly_rent", 0))),
					int(tn.get("months_left", 12)),
				]
				t_row.add_child(t_lbl)
				var b_tvis: Button = Button.new()
				b_tvis.text = "拜访"
				b_tvis.custom_minimum_size = Vector2(44, 24)
				b_tvis.add_theme_font_size_override("font_size", 11)
				ThemeFactory.style_ghost_button(b_tvis, ThemeFactory.COL_PRIMARY, 6)
				b_tvis.pressed.connect(func() -> void: open_panel("rival_interact", t_rid))
				t_row.add_child(b_tvis)
				var b_evict: Button = Button.new()
				b_evict.text = "清退"
				b_evict.tooltip_text = "提前解除租约腾出席位（双方外交关系 -12）"
				b_evict.custom_minimum_size = Vector2(44, 24)
				b_evict.add_theme_font_size_override("font_size", 11)
				ThemeFactory.style_ghost_button(b_evict, ThemeFactory.COL_RED_DARK, 6)
				b_evict.pressed.connect(func() -> void: _notify(EstateSim.evict_npc_tenant(state, lm_id, t_rid), "click"))
				t_row.add_child(b_evict)
			if cur_tenants.size() < max_ts:
				var cands: Array = EstateSim.available_npc_tenants(state, data, lm_id)
				if cands.is_empty():
					tv.add_child(UiWidgets.make_label("当前暂无新的求租企业，下月将有更多中关村企业前来询价。", 11, ThemeFactory.COL_MUTED))
				else:
					tv.add_child(UiWidgets.make_label("本月意向求租企业（签约享额外月租 + 关系+4 及每月+1）：", 11, ThemeFactory.COL_TEXT_SUB))
					for ci_t in range(mini(3, cands.size())):
						var cand: Dictionary = cands[ci_t] as Dictionary
						var c_rid: int = int(cand["rival_id"])
						var c_row: HBoxContainer = HBoxContainer.new()
						c_row.add_theme_constant_override("separation", 6)
						tv.add_child(c_row)
						var c_lbl: Label = UiWidgets.make_label(
							"%s（%s·%d月）" % [String(cand["name"]), String(cand["rel_label"]).left(2), int(cand["lease_months"])],
							11, ThemeFactory.COL_TEXT, true
						)
						c_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						c_lbl.clip_text = true
						c_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
						c_lbl.tooltip_text = "%s（%s · 租期 %d 个月 · 月租 +%s · 签约关系+4 且每月+1）" % [
							String(cand["name"]), String(cand["rel_label"]), int(cand["lease_months"]),
							ThemeFactory.fmt_compact_money(int(cand["monthly_rent"]))
						]
						c_row.add_child(c_lbl)
						var b_rent_out: Button = Button.new()
						b_rent_out.text = "招租 +%s/月" % ThemeFactory.fmt_compact_money(int(cand["monthly_rent"]))
						b_rent_out.custom_minimum_size = Vector2(104, 24)
						b_rent_out.add_theme_font_size_override("font_size", 11)
						ThemeFactory.style_role_button(b_rent_out, "positive", 6)
						b_rent_out.pressed.connect(func() -> void: _notify(EstateSim.lease_out_to_npc(state, data, lm_id, c_rid), "cash"))
						c_row.add_child(b_rent_out)

		# 卖场 / 总部坐镇店长委任卡片
		if site_role == "store" or site_role == "hq":
			var mgr: Dictionary = EstateSim.get_site_manager(state, site)
			var sales_list: Array = []
			for sm in state.staff:
				if String(sm.get("room", "")) == "sales":
					sales_list.append(sm)
			var mgr_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD if not mgr.is_empty() else ThemeFactory.COL_BORDER, ThemeFactory.COL_AMBER_SOFT if not mgr.is_empty() else ThemeFactory.COL_SURFACE_ALT)
			_drawer_body.add_child(mgr_card)
			var mv: VBoxContainer = VBoxContainer.new()
			mv.add_theme_constant_override("separation", 6)
			mgr_card.add_child(mv)
			var mgr_txt: String = "坐镇店长：%s（商务 %d）" % [String(mgr.get("name", "")), int(mgr.get("biz_skill", 60))] if not mgr.is_empty() else "坐镇店长：暂未指派（派驻销售骨干可强化门店转化）"
			var mgr_lbl: Label = UiWidgets.make_label(mgr_txt, 12, ThemeFactory.COL_TEXT, true)
			mgr_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			mv.add_child(mgr_lbl)
			var mgr_row: HBoxContainer = HBoxContainer.new()
			mgr_row.add_theme_constant_override("separation", 6)
			mv.add_child(mgr_row)
			var b_mgr: Button = Button.new()
			b_mgr.custom_minimum_size = Vector2(0, 28)
			b_mgr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_mgr.add_theme_font_size_override("font_size", 11)
			if sales_list.is_empty():
				b_mgr.text = "销售部暂无人员（请先招入销售）"
				b_mgr.disabled = true
				ThemeFactory.style_ghost_button(b_mgr, ThemeFactory.COL_MUTED, 7)
			elif mgr.is_empty():
				var best_m: Dictionary = TalentSim.best_store_manager(state)
				var best_id: int = int(best_m.get("id", -1))
				b_mgr.text = "委任最佳店长：%s（商%d）" % [String(best_m.get("name", "")), int(best_m.get("biz_skill", 60))]
				ThemeFactory.style_accent_button(b_mgr, ThemeFactory.COL_GOLD_DARK, ThemeFactory.COL_GOLD, Color.WHITE, 7)
				b_mgr.pressed.connect(func() -> void: _notify(EstateSim.assign_site_manager(state, lm_id, best_id)))
			else:
				var cur_mid: int = int(mgr.get("id", -1))
				var nxt_mid: int = cur_mid
				for si in range(sales_list.size()):
					if int((sales_list[si] as Dictionary).get("id", -1)) == cur_mid:
						nxt_mid = int((sales_list[(si + 1) % sales_list.size()] as Dictionary).get("id", -1))
						break
				b_mgr.text = "轮换店长 →" if sales_list.size() > 1 else "销售部 1 人坐镇中"
				b_mgr.disabled = sales_list.size() <= 1
				ThemeFactory.style_ghost_button(b_mgr, ThemeFactory.COL_GOLD_DARK, 7)
				b_mgr.pressed.connect(func() -> void: _notify(EstateSim.assign_site_manager(state, lm_id, nxt_mid)))
			mgr_row.add_child(b_mgr)
			if not mgr.is_empty():
				var b_clr_m: Button = Button.new()
				b_clr_m.text = "卸任"
				b_clr_m.custom_minimum_size = Vector2(56, 28)
				b_clr_m.add_theme_font_size_override("font_size", 11)
				ThemeFactory.style_ghost_button(b_clr_m, ThemeFactory.COL_RED_DARK, 7)
				b_clr_m.pressed.connect(func() -> void: _notify(EstateSim.assign_site_manager(state, lm_id, -1)))
				mgr_row.add_child(b_clr_m)

		var cur_lv: int = int(site["level"])
		var up_cost: int = EstateSim.current_upgrade_cost(state, cur_lv)
		var b_up: Button = Button.new()
		var up_slot_hint: String = "柜位+2 · " if site_role == "store" else ("柜位+1 · " if site_role == "hq" else ("研发+12%% · " if site_role == "lab" else ("产能+260 · " if site_role == "factory" else "")))
		b_up.text = "已达最高等级 Lv.5" if cur_lv >= 5 else "扩建升级至 Lv.%d（%s费用 %s）" % [cur_lv + 1, up_slot_hint, ThemeFactory.fmt_money(up_cost)]
		b_up.custom_minimum_size = Vector2(0, 44)
		b_up.disabled = cur_lv >= 5
		ThemeFactory.style_accent_button(b_up, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		if cur_lv < 5:
			UiWidgets.apply_affordability(b_up, state.cash, up_cost)
		b_up.pressed.connect(func() -> void: _notify(EstateSim.upgrade_site(state, lm_id)))
		_drawer_body.add_child(b_up)

		if not is_own:
			var buyout_slots: int = (3 if cur_lv < 2 else 1) if site_role == "store" else (1 if (site_role == "hq" and cur_lv < 2) else 0)
			var buyout_slot_hint: String = " · 柜位+%d" % buyout_slots if buyout_slots > 0 else ""
			var b_buy2: Button = Button.new()
			if not rv_site.is_empty():
				b_buy2.text = "买断产权并清空【%s】（%s · 声望 +11%s）" % [String(rv_site.get("rival_name", "友商")).left(6), ThemeFactory.fmt_compact_money(cur_b), buyout_slot_hint]
			else:
				b_buy2.text = "买断整栋产权（%s · 声望 +8%s）" % [ThemeFactory.fmt_compact_money(cur_b), buyout_slot_hint]
			b_buy2.custom_minimum_size = Vector2(0, 40)
			ThemeFactory.style_accent_button(b_buy2, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			UiWidgets.apply_affordability(b_buy2, state.cash, cur_b)
			b_buy2.pressed.connect(func() -> void: _notify(EstateSim.buy_landmark(state, data, lm_id, String(site["role"]))))
			_drawer_body.add_child(b_buy2)
			if state.owned_sites.size() > 1 and not (site_role == "hq" and EstateSim.sites_by_role(state, "hq").size() <= 1):
				var dep_ref: int = int(site.get("deposit", int(site.get("monthly_rent", 0))))
				var early_t: bool = (state.turn_index - int(site.get("leased_turn", -99))) < 3
				var ref_actual: int = (dep_ref - dep_ref / 2) if early_t else dep_ref
				var b_term: Button = Button.new()
				b_term.text = ("提前退租（扣50%%违约金 · 退 %s）" if early_t else "退租解约（全额退押金 %s）") % ThemeFactory.fmt_money(ref_actual)
				b_term.custom_minimum_size = Vector2(0, 34)
				ThemeFactory.style_ghost_button(b_term, ThemeFactory.COL_RED_DARK, 9)
				UiWidgets.attach_button_juice(b_term)
				b_term.pressed.connect(func() -> void: _notify(EstateSim.terminate_lease(state, lm_id), "cash"))
				_drawer_body.add_child(b_term)
		else:
			# 自有产权支持业态改造与挂牌出售（顺应 1984->2026 商圈红利迁移灵活资产配置）
			var allowed_rep: Array = EstateSim.allowed_roles_for_landmark(lm)
			var rep_cost: int = EstateSim.estimate_repurpose_cost(state)
			var rep_row: HBoxContainer = HBoxContainer.new()
			rep_row.add_theme_constant_override("separation", 6)
			var has_alt_role: bool = false
			for alt_r in allowed_rep:
				var rs_k: String = String(alt_r)
				if rs_k == site_role:
					continue
				has_alt_role = true
				var b_rep: Button = Button.new()
				b_rep.text = "改建%s(%s)" % [String(EstateSim.ROLE_LABELS.get(rs_k, rs_k)), ThemeFactory.fmt_compact_money(rep_cost)]
				b_rep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_rep.custom_minimum_size = Vector2(0, 30)
				ThemeFactory.style_ghost_button(b_rep, ThemeFactory.COL_PRIMARY, 8)
				UiWidgets.apply_affordability(b_rep, state.cash, rep_cost)
				var rk_cap: String = rs_k
				b_rep.pressed.connect(func() -> void: _notify(EstateSim.repurpose_owned_site(state, data, lm_id, rk_cap), "unlock"))
				rep_row.add_child(b_rep)
			if has_alt_role:
				_drawer_body.add_child(rep_row)
			if state.owned_sites.size() > 1 and not (site_role == "hq" and EstateSim.sites_by_role(state, "hq").size() <= 1):
				var sale_est: int = EstateSim.estimate_sale_price(lm, String(site.get("mode", "")), state.year)
				var b_sell_s: Button = Button.new()
				b_sell_s.text = "挂牌出售物业变现（到手 %s）" % ThemeFactory.fmt_compact_money(sale_est)
				b_sell_s.custom_minimum_size = Vector2(0, 32)
				ThemeFactory.style_ghost_button(b_sell_s, ThemeFactory.COL_RED_DARK, 8)
				b_sell_s.pressed.connect(func() -> void: _notify(EstateSim.sell_owned_site(state, data, lm_id), "cash"))
				_drawer_body.add_child(b_sell_s)


func _render_landmark_occupants_card(_lm_id: int, site: Dictionary, rv_site: Dictionary) -> void:
	var occ_card: PanelContainer = PanelContainer.new()
	occ_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#F7F5EF"), Color("#D5CEC0"), 10, 1, 12, 8))
	_drawer_body.add_child(occ_card)
	var ov: VBoxContainer = VBoxContainer.new()
	ov.add_theme_constant_override("separation", 5)
	occ_card.add_child(ov)

	var oh: HBoxContainer = HBoxContainer.new()
	oh.add_theme_constant_override("separation", 6)
	ov.add_child(oh)
	var status_txt: String = "招商中"
	var status_bg: Color = Color("#EAE6DC")
	var status_fg: Color = Color("#64748B")
	var people_btns: Array = []
	var summary_txt: String = "此刻楼内暂无企业入驻，租入或买断即可开启办公。"

	if not site.is_empty() and String(site.get("mode", "")) != "land_only":
		var role_o: String = String(site.get("role", "hq"))
		var matching_staff: Array = []
		for m in state.staff:
			var rm: String = String(m.get("room", "lab"))
			if role_o == "hq" or (role_o == "lab" and rm == "lab") or (role_o == "store" and rm == "sales") or (role_o == "factory" and String(m.get("role", "")) == "hardware"):
				matching_staff.append(m)
		if matching_staff.is_empty() and not state.staff.is_empty():
			matching_staff.append(state.staff[0])
		if role_o == "lab" and not state.active_projects.is_empty():
			status_txt = "研发攻坚中"
			status_bg = ThemeFactory.COL_PRIMARY_SOFT
			status_fg = ThemeFactory.COL_PRIMARY
			summary_txt = "%d 人此刻在这里 · 正全力攻关【%s】(%d%%)" % [matching_staff.size(), String(state.active_projects[0]["name"]), int(round(float(state.active_projects[0].get("progress", 0.0))))]
		elif role_o == "store":
			status_txt = "营业中"
			status_bg = ThemeFactory.COL_GREEN_SOFT
			status_fg = ThemeFactory.COL_GREEN_DARK
			var sc_occ: float = EstateSim.era_capacity_scale(state.year)
			summary_txt = "%d 人此刻在这里 · 卖场迎客中（月吞吐 %d 台）" % [matching_staff.size(), int(round(float(int(site.get("store_capacity", 90))) * sc_occ))]
		elif role_o == "factory":
			status_txt = "量产运转中"
			status_bg = Color("#CCFBF1")
			status_fg = ThemeFactory.COL_TEAL
			var fc_occ: float = EstateSim.era_capacity_scale(state.year)
			summary_txt = "%d 人此刻在这里 · 产线运转中（月产能 %d 台）" % [matching_staff.size(), int(round(float(int(site.get("factory_capacity", 480))) * fc_occ))]
		else:
			status_txt = "总部运转中"
			status_bg = ThemeFactory.COL_AMBER_SOFT
			status_fg = ThemeFactory.COL_AMBER_HOVER
			summary_txt = "%d 位核心团队此刻在这里 · 统筹全公司业务" % matching_staff.size()
		for pi in range(mini(4, matching_staff.size())):
			var sm: Dictionary = matching_staff[pi]
			var tid_o: int = int(sm.get("id", -1))
			people_btns.append({
				"label": "%s · %s" % [String(sm.get("name", "")), String(TalentSim.ROOM_LABELS.get(String(sm.get("room", "lab")), "办公")).left(2)],
				"tip": "点击与 %s 一对一交谈或派发攻坚任务" % String(sm.get("name", "")),
				"cb": func() -> void: open_panel("staff_chat", tid_o),
			})
	elif not rv_site.is_empty():
		var rv_id: int = int(rv_site.get("rival_id", -1))
		var rv_nm: String = String(rv_site.get("rival_name", "友商"))
		var rv_obj: Dictionary = {}
		for r in state.rivals:
			if int(r.get("id", -1)) == rv_id:
				rv_obj = r
				break
		var ceo_s: String = NpcEventSim.rival_ceo_name(rv_obj) if not rv_obj.is_empty() else "掌门人"
		var rv_legends: Array = []
		for t in data.talents:
			if bool(t.get("legendary", false)) and int(t.get("appear_year", 1984)) <= state.year and not state.hired_talent_ids.has(str(int(t["id"]))):
				if String(t.get("employer_name", "")) == rv_nm:
					rv_legends.append(t)
		status_txt = "友商办公中"
		status_bg = ThemeFactory.COL_RED_SOFT
		status_fg = ThemeFactory.COL_RED_DARK
		summary_txt = "此刻由 %s 坐镇（共 %d 位知名人物在楼内）" % [ceo_s, 1 + rv_legends.size()]
		people_btns.append({
			"label": "%s（掌门）" % ceo_s.split("（")[0],
			"tip": "登门拜访 %s 掌门谈合作或专利授权" % rv_nm,
			"cb": func() -> void: open_panel("rival_interact", rv_id),
		})
		for li in range(mini(3, rv_legends.size())):
			var lt: Dictionary = rv_legends[li]
			people_btns.append({
				"label": "%s（名将·技%d）" % [String(lt["name"]), int(lt.get("tech_skill", 80))],
				"tip": "前往【友商名将录】查看并重金挖角 %s" % String(lt["name"]),
				"cb": func() -> void: open_panel("talent", 2),
			})

	var title_l: Label = UiWidgets.make_label("此刻在这里", 12, ThemeFactory.COL_TEXT, true)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oh.add_child(title_l)
	oh.add_child(UiWidgets.make_badge(status_txt, status_bg, status_fg))

	var sum_l: Label = UiWidgets.make_label(summary_txt, 11, ThemeFactory.COL_TEXT_SUB)
	sum_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ov.add_child(sum_l)

	if not people_btns.is_empty():
		var pflow: HFlowContainer = HFlowContainer.new()
		pflow.add_theme_constant_override("h_separation", 5)
		pflow.add_theme_constant_override("v_separation", 4)
		ov.add_child(pflow)
		for pb_it in people_btns:
			var pb: Button = Button.new()
			pb.text = String(pb_it["label"])
			pb.tooltip_text = String(pb_it["tip"])
			pb.custom_minimum_size = Vector2(0, 24)
			pb.add_theme_font_size_override("font_size", 11)
			pb.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 7, 1, 8, 2, 0))
			pb.add_theme_stylebox_override("hover", ThemeFactory.make_box(Color("#1C2421"), ThemeFactory.COL_HUD_GOLD_BORDER, 7, 1, 8, 2, 0))
			pb.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
			pb.add_theme_color_override("font_hover_color", Color("#FAF8F3"))
			pb.pressed.connect(pb_it["cb"])
			pflow.add_child(pb)


func _render_estate_overview() -> void:
	var open_lms: Array = []
	var future_lms: Array = []
	var open_vacant_avail: Array = []
	var own_lms: Array = []
	var built_lms: Array = []
	for lm in data.landmarks:
		if EstateSim.is_landmark_open(lm, state.year):
			open_lms.append(lm)
			var lm_id_c: int = int(lm["id"])
			var own_c: Dictionary = EstateSim.get_site_by_landmark(state, lm_id_c)
			var is_vac_c: bool = EstateSim.is_vacant_plot(lm)
			if not own_c.is_empty():
				own_lms.append(lm)
			if is_vac_c and (own_c.is_empty() or String(own_c.get("mode", "")) == "land_only"):
				open_vacant_avail.append(lm)
			elif not is_vac_c:
				built_lms.append(lm)
		else:
			future_lms.append(lm)

	var kpi_row: HBoxContainer = HBoxContainer.new()
	kpi_row.add_theme_constant_override("separation", 12)
	_modal_body.add_child(kpi_row)
	kpi_row.add_child(UiWidgets.make_kpi_tile("待拍 / 待建空地", "%d 块" % open_vacant_avail.size(), ThemeFactory.COL_AMBER_HOVER))
	kpi_row.add_child(UiWidgets.make_kpi_tile("已入驻 / 已开放", "%d / %d 处" % [state.owned_sites.size(), open_lms.size()], ThemeFactory.COL_PRIMARY))
	kpi_row.add_child(UiWidgets.make_kpi_tile("总办公工位", "%d / %d 人" % [state.staff.size(), EstateSim.total_staff_capacity(state)], ThemeFactory.COL_TEXT))
	kpi_row.add_child(UiWidgets.make_kpi_tile("月租支出 / 余层收租", "%s / +%s" % [ThemeFactory.fmt_compact_money(EstateSim.total_monthly_rent(state)), ThemeFactory.fmt_compact_money(EstateSim.total_owned_rental_income(state, data))], ThemeFactory.COL_GREEN_DARK))

	var tab_row: HFlowContainer = HFlowContainer.new()
	tab_row.add_theme_constant_override("h_separation", 8)
	tab_row.add_theme_constant_override("v_separation", 6)
	_modal_body.add_child(tab_row)
	for tspec in [
		{"i": 0, "t": "全部开放 (%d)" % open_lms.size()},
		{"i": 1, "t": "待拍/待建空地 (%d)" % open_vacant_avail.size()},
		{"i": 2, "t": "我方资产 (%d)" % own_lms.size()},
		{"i": 3, "t": "成熟写字楼 (%d)" % built_lms.size()},
	]:
		var ti: int = int(tspec["i"])
		var tb: Button = Button.new()
		tb.text = String(tspec["t"])
		tb.custom_minimum_size = Vector2(0, 32)
		if ti == _estate_tab:
			ThemeFactory.style_accent_button(tb, ThemeFactory.COL_BRAND_NAVY, ThemeFactory.COL_BRAND_NAVY_HOVER, ThemeFactory.COL_BRAND_CREAM_TEXT, 8)
		else:
			ThemeFactory.style_ghost_button(tb, ThemeFactory.COL_PRIMARY, 8)
		tb.pressed.connect(func() -> void:
			_estate_tab = ti
			sfx_requested.emit("click")
			refresh()
		)
		tab_row.add_child(tb)

	var display_lms: Array = open_lms
	if _estate_tab == 1:
		display_lms = open_vacant_avail
	elif _estate_tab == 2:
		display_lms = own_lms
	elif _estate_tab == 3:
		display_lms = built_lms

	if display_lms.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		_modal_body.add_child(empty_c)
		empty_c.add_child(UiWidgets.make_label("当前分类暂无地块，随着年代推进将陆续挂牌更多中关村储备空地与写字楼。", 12, ThemeFactory.COL_MUTED))

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_modal_body.add_child(grid)

	for lm in display_lms:
		var lm_id: int = int(lm["id"])
		var owned: Dictionary = EstateSim.get_site_by_landmark(state, lm_id)
		var is_in: bool = not owned.is_empty()
		var is_vac2: bool = EstateSim.is_vacant_plot(lm)
		var is_land_only: bool = is_in and String(owned.get("mode", "")) == "land_only"
		var is_con2: bool = is_in and String(owned.get("mode", "")) == "constructing"
		var card_acc: Color = (ThemeFactory.COL_AMBER if is_con2 else ThemeFactory.COL_GREEN) if is_in else (ThemeFactory.COL_AMBER if is_vac2 else ThemeFactory.COL_PRIMARY)
		var card_bg: Color = (ThemeFactory.COL_AMBER_SOFT if is_con2 else ThemeFactory.COL_GREEN_SOFT) if is_in else (ThemeFactory.COL_AMBER_SOFT if is_vac2 else ThemeFactory.COL_SURFACE)
		var card: PanelContainer = UiWidgets.make_card(card_acc, card_bg)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var row_wrap: HBoxContainer = HBoxContainer.new()
		row_wrap.add_theme_constant_override("separation", 12)
		card.add_child(row_wrap)

		var b_thumb: PanelContainer = PanelContainer.new()
		b_thumb.custom_minimum_size = Vector2(68, 68)
		b_thumb.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#ECF7EE") if is_vac2 else Color("#EFF6FF"), ThemeFactory.COL_BORDER_LIGHT, 10, 1, 4, 4))
		var b_tex: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm, String(owned.get("role", "")) if (is_in and not is_land_only) else "")
		if b_tex != null:
			var b_tr: TextureRect = TextureRect.new()
			b_tr.texture = b_tex
			b_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			b_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			b_tr.custom_minimum_size = Vector2(60, 60)
			if is_vac2 and (not is_in or is_land_only):
				b_tr.modulate = Color(1.0, 1.0, 1.0, 0.72)
			b_thumb.add_child(b_tr)
		row_wrap.add_child(b_thumb)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		row_wrap.add_child(vb)

		var top: HBoxContainer = HBoxContainer.new()
		vb.add_child(top)
		var nl: Label = UiWidgets.make_label(String(lm["name"]), 15, ThemeFactory.COL_TEXT, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nl)
		var rv_ov: Dictionary = RivalAiSim.get_rival_site(state, lm_id)
		if is_con2:
			top.add_child(UiWidgets.make_badge("在建 · 剩%d月" % int(owned.get("build_months_left", 1)), ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
		elif is_land_only:
			top.add_child(UiWidgets.make_badge("我方囤地 · 待建", ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
		elif is_in:
			var in_tag: String = "自建产权" if is_vac2 else ("同楼合租" if not rv_ov.is_empty() else "已入驻")
			top.add_child(UiWidgets.make_badge("Lv.%d · %s" % [int(owned["level"]), in_tag], ThemeFactory.COL_GREEN, Color.WHITE))
		elif is_vac2:
			top.add_child(UiWidgets.make_badge("待拍空地 · %s" % String(lm.get("zone_label", "储备地")), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		else:
			var rent_tag: String = "同楼可租 · %d层" % int(lm["floors"]) if not rv_ov.is_empty() else "空置可租 · %d层" % int(lm["floors"])
			top.add_child(UiWidgets.make_badge(rent_tag, ThemeFactory.COL_AMBER_SOFT if not rv_ov.is_empty() else ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_AMBER_HOVER if not rv_ov.is_empty() else ThemeFactory.COL_PRIMARY))

		var cur_r2: int = EstateSim.current_rent(lm, state.year)
		var cur_b2: int = EstateSim.effective_buy_price(lm, state.year, state.month)
		if is_con2:
			var tot_c2: int = maxi(1, int(owned.get("build_months_total", 9)))
			var rem_c2: int = int(owned.get("build_months_left", 1))
			var tgt_c2: String = String(EstateSim.ROLE_LABELS.get(String(owned.get("target_role", "hq")), "大厦"))
			vb.add_child(UiWidgets.make_label("正在施工【%s】· 进度 %d/%d 月（还剩 %d 月竣工）" % [
				tgt_c2, maxi(0, tot_c2 - rem_c2), tot_c2, rem_c2
			], 12, ThemeFactory.COL_AMBER_HOVER, true))
		elif is_vac2 and (not is_in or is_land_only):
			var cur_bc2: int = EstateSim.current_build_cost(lm, state.year)
			vb.add_child(UiWidgets.make_label("可建 %d 层 · 拍地 %s + 建安 %s = %s" % [
				int(lm["floors"]), ThemeFactory.fmt_compact_money(cur_b2), ThemeFactory.fmt_compact_money(cur_bc2), ThemeFactory.fmt_compact_money(cur_b2 + cur_bc2)
			], 12, ThemeFactory.COL_MUTED))
		elif is_in and String(owned.get("mode", "")) == "owned":
			var r_bd2: Dictionary = EstateSim.site_monthly_rental_breakdown(state, data, owned)
			var tn_cnt2: int = (owned.get("tenants", []) as Array).size()
			var max_ts2: int = EstateSim.max_tenant_slots(lm)
			vb.add_child(UiWidgets.make_label("自有 %d 层 · 工位 %d · NPC租客 %d/%d · 月收租 +%s" % [
				int(lm["floors"]), int(owned.get("staff_capacity", lm["staff_capacity"])),
				tn_cnt2, max_ts2,
				ThemeFactory.fmt_compact_money(int(r_bd2["total"]))
			], 12, ThemeFactory.COL_GREEN_DARK))
		else:
			var disp_seats: int = int(owned.get("staff_capacity", lm["staff_capacity"])) if is_in else int(lm["staff_capacity"])
			vb.add_child(UiWidgets.make_label("工位 %d · %d年承租 %s/月 · 整栋买断 %s" % [
				disp_seats, state.year, ThemeFactory.fmt_compact_money(cur_r2), ThemeFactory.fmt_compact_money(cur_b2)
			], 12, ThemeFactory.COL_MUTED))

		var act: HFlowContainer = HFlowContainer.new()
		act.add_theme_constant_override("h_separation", 6)
		act.add_theme_constant_override("v_separation", 6)
		vb.add_child(act)
		var btn: Button = Button.new()
		btn.text = "查看进度 / 赶工" if is_con2 else ("开工建楼" if is_land_only else ("管理 / 招租NPC" if (is_in and String(owned.get("mode", "")) == "owned") else ("管理 / 扩建" if is_in else ("定位 / 自建大楼" if is_vac2 else "查看入驻方案"))))
		if is_con2:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		elif is_in:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
		elif is_vac2:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		else:
			ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_PRIMARY)
		btn.pressed.connect(func() -> void: map_landmark_requested.emit(lm_id, ""))
		act.add_child(btn)
		if is_vac2 and not is_in:
			var b_buy_vac: Button = Button.new()
			b_buy_vac.text = "直接拍地囤地 (%s)" % ThemeFactory.fmt_compact_money(cur_b2)
			ThemeFactory.style_role_button(b_buy_vac, "gold", 8)
			UiWidgets.apply_affordability(b_buy_vac, state.cash, cur_b2)
			b_buy_vac.pressed.connect(func() -> void: _notify(EstateSim.buy_vacant_land(state, data, lm_id), "cash"))
			act.add_child(b_buy_vac)
		if is_in and not is_land_only and not is_con2:
			var r_ov: String = String(owned.get("role", ""))
			var ov_lv: int = int(owned.get("level", 1))
			if ov_lv < 5:
				var ov_cost: int = EstateSim.current_upgrade_cost(state, ov_lv)
				var ov_gain: String = "+2柜位" if r_ov == "store" else ("+1柜位" if r_ov == "hq" else ("+12%研发" if r_ov == "lab" else "+260产能"))
				var b_up_ov: Button = Button.new()
				b_up_ov.text = "扩建 Lv.%d→%d (%s · %s)" % [ov_lv, ov_lv + 1, ov_gain, ThemeFactory.fmt_compact_money(ov_cost)]
				ThemeFactory.style_role_button(b_up_ov, "gold", 8)
				UiWidgets.apply_affordability(b_up_ov, state.cash, ov_cost)
				b_up_ov.pressed.connect(func() -> void: _notify(EstateSim.upgrade_site(state, lm_id)))
				act.add_child(b_up_ov)
			if r_ov == "store" or r_ov == "hq":
				var cur_mgr: Dictionary = EstateSim.get_site_manager(state, owned)
				if cur_mgr.is_empty():
					var best_m2: Dictionary = TalentSim.best_store_manager(state)
					if not best_m2.is_empty():
						var b_am: Button = Button.new()
						b_am.text = "委任店长：%s" % String(best_m2.get("name", ""))
						ThemeFactory.style_ghost_button(b_am, ThemeFactory.COL_GOLD_DARK, 8)
						var bm_id: int = int(best_m2.get("id", -1))
						b_am.pressed.connect(func() -> void: _notify(EstateSim.assign_site_manager(state, lm_id, bm_id)))
						act.add_child(b_am)
				else:
					act.add_child(UiWidgets.make_badge("店长:%s" % String(cur_mgr.get("name", "")), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK))


# ==============================================================================
# 2. 代理市场、货架与订单面板（双栏现代卡片）
# ==============================================================================
func _render_market_panel() -> void:
	MarketPanel.render(
		_modal_body,
		state,
		data,
		_market_tab,
		func(idx: int) -> void:
			_market_tab = idx
			refresh(),
		_notify,
		open_panel,
		func(role: String) -> void: _goto_map_for_role(role),
		_guide_pulse,
		_start_upgrade_for_product,
		func() -> void: map_view_requested.emit("ad_showcase")
	)

# ==============================================================================
# 3. 交互式三维权重研发工坊
# ==============================================================================
func _start_upgrade_for_product(op: Dictionary) -> void:
	if op.is_empty():
		return
	var cid: int = int(op.get("category_id", 0))
	var next_ver: int = int(op.get("version", 1)) + 1
	_rd_selected_cat = cid
	var cat_d: Dictionary = data.categories_by_id.get(cid, {})
	var dims_d: Array = cat_d.get("dims", [])
	if dims_d.size() >= 3:
		_rd_focus = [int(dims_d[0].get("weight", 4)), int(dims_d[1].get("weight", 3)), int(dims_d[2].get("weight", 3))]
	else:
		_rd_focus = [4, 3, 3]
	_rd_name_draft = OperationsSim.suggest_upgrade_name(String(op.get("name", "")), next_ver)
	_rd_lead_id = int(op.get("lead_talent_id", -1))
	_rd_retire_prev = true
	_rd_tab = 0
	sfx_requested.emit("click")
	open_panel("research", 0)


func _render_research_panel() -> void:
	_rd_name_edit = ResearchPanel.render(
		_modal_body,
		state,
		data,
		_rd_selected_cat,
		_rd_focus,
		_rd_name_draft,
		_rd_lead_id,
		_rd_retire_prev,
		func(cid: int) -> void:
			_rd_selected_cat = cid
			_rd_focus = [4, 3, 3]
			_rd_lead_id = -1
			_rd_retire_prev = false
			refresh(),
		_adjust_focus,
		func(nt: String) -> void: _rd_name_draft = nt,
		func(lid: int) -> void:
			_rd_lead_id = lid
			sfx_requested.emit("click")
			refresh(),
		func(on_v: bool) -> void: _rd_retire_prev = on_v,
		_notify,
		_guide_pulse,
		func() -> void: _rd_name_draft = "",
		func(new_f: Array) -> void:
			_rd_focus = new_f.duplicate()
			sfx_requested.emit("click")
			refresh(),
		_rd_tab,
		_rd_budget_tier,
		func(tidx: int) -> void:
			_rd_tab = tidx
			sfx_requested.emit("click")
			refresh(),
		func(btier: int) -> void:
			_rd_budget_tier = btier
			sfx_requested.emit("click")
			refresh(),
		_start_upgrade_for_product,
		_rd_route,
		func(ridx: int) -> void:
			_rd_route = ridx
			sfx_requested.emit("click")
			refresh(),
		func() -> void: open_panel("talent", 1)
	)

func _adjust_focus(idx: int, delta_v: int) -> void:
	var nxt: int = clampi(int(_rd_focus[idx]) + delta_v, 1, 8)
	if nxt == int(_rd_focus[idx]):
		return
	var other: int = (idx + 1) % 3
	if int(_rd_focus[other]) - delta_v < 1 or int(_rd_focus[other]) - delta_v > 8:
		other = (idx + 2) % 3
	if int(_rd_focus[other]) - delta_v < 1 or int(_rd_focus[other]) - delta_v > 8:
		return
	_rd_focus[idx] = nxt
	_rd_focus[other] = int(_rd_focus[other]) - delta_v
	refresh()


# ==============================================================================
# 4. 传奇人才市场（双栏精致人物档案卡）
# ==============================================================================
func _render_talent_panel() -> void:
	TalentPanel.render(
		_modal_body,
		state,
		data,
		_talent_tab,
		func(tidx: int) -> void:
			_talent_tab = tidx
			sfx_requested.emit("click")
			refresh(),
		_notify,
		func(tid: int) -> void: open_panel("staff_chat", tid),
		_guide_pulse,
		func(tid: int) -> void: open_panel("poach_negotiate", tid)
	)

# ==============================================================================
# 5. 经营月报与收支可视化图表
# ==============================================================================
func _render_report_panel() -> void:
	var rk: Dictionary = RivalAiSim.company_rankings(state, data)
	var my_rank: int = int(rk.get("player_rank", 31))
	var tot_co: int = int(rk.get("total", 31))

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 12)
	_modal_body.add_child(krow)
	var fmt_kpi: Callable = func(v: int) -> String: return ThemeFactory.fmt_compact_money(v) if absi(v) >= 10000000 else ThemeFactory.fmt_money(v)
	krow.add_child(UiWidgets.make_kpi_tile("可用现金", fmt_kpi.call(state.cash), ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("公司净资产", fmt_kpi.call(state.net_worth(data)), ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("中关村财富排名", "第 %d / %d 名" % [my_rank, tot_co], ThemeFactory.COL_AMBER_HOVER if my_rank <= 3 else ThemeFactory.COL_PURPLE))
	krow.add_child(UiWidgets.make_kpi_tile("剩余负债 / 峰会荣誉", fmt_kpi.call(state.debt) if state.debt > 0 else "无债 · 获 %d 届大奖" % state.annual_awards.size(), ThemeFactory.COL_RED_DARK if state.debt > 0 else ThemeFactory.COL_GREEN_DARK))

	if state.debt > 0:
		var dcard: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
		_modal_body.add_child(dcard)
		var dhb: HBoxContainer = HBoxContainer.new()
		dhb.add_theme_constant_override("separation", 8)
		dcard.add_child(dhb)
		var dl: Label = UiWidgets.make_label("当前月利率 %.2f%%，月息支出 %s，提前清债获声望 +5！" % [state.debt_monthly_rate * 100.0, ThemeFactory.fmt_compact_money(int(round(float(state.debt) * state.debt_monthly_rate)))], 12, ThemeFactory.COL_RED_DARK, true)
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dhb.add_child(dl)
		var repay_opts: Array = []
		var q1_d: int = maxi(10000, int(round(float(state.debt) * 0.25 / 10000.0)) * 10000)
		var q2_d: int = maxi(50000, int(round(float(state.debt) * 0.50 / 10000.0)) * 10000)
		for cand_amt in [q1_d, q2_d]:
			if cand_amt < state.debt and (repay_opts.is_empty() or int(repay_opts[0]["amt"]) != cand_amt):
				repay_opts.append({"amt": cand_amt, "label": "还款 %s" % ThemeFactory.fmt_compact_money(cand_amt)})
		repay_opts.append({"amt": state.debt, "label": "全额清债 (%s)" % ThemeFactory.fmt_compact_money(state.debt)})
		for ro in repay_opts:
			var rb: Button = Button.new()
			rb.text = String(ro["label"])
			ThemeFactory.style_accent_button(rb, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED)
			var pv: int = int(ro["amt"])
			UiWidgets.apply_affordability(rb, state.cash, pv)
			rb.pressed.connect(func() -> void: _notify(TurnEngine.repay_debt(state, pv)))
			dhb.add_child(rb)

	_modal_body.add_child(UiWidgets.make_section_header("近 12 个月经营现金流趋势图", "绿色柱 = 销售与经营收入 · 浅红柱 = 固定支出 · 墨绿折线 = 整月现金净变动"))
	# 统一月账四项核心指标（销售毛利 / 整月现金增减 / 期末现金 / 期末库存成本）+ 资产来源与融资单列
	var ab_r: Dictionary = state.asset_breakdown(data)
	var sum_r: Dictionary = state.last_month_summary
	if not sum_r.is_empty():
		var led_row: HBoxContainer = HBoxContainer.new()
		led_row.add_theme_constant_override("separation", 10)
		_modal_body.add_child(led_row)
		var gp_v: int = int(sum_r.get("gross_profit", int(sum_r.get("sales_revenue", 0)) - int(sum_r.get("sales_cogs", 0))))
		var mcd_v: int = int(sum_r.get("month_cash_delta", sum_r.get("net_delta", 0)))
		var inv_end_v: int = int(sum_r.get("inventory_cost_end", int(ab_r.get("inventory_cost", 0))))
		var fin_in_v: int = int(sum_r.get("financing_in", 0))
		var fin_out_v: int = int(sum_r.get("financing_out", 0))
		var gp_tile: PanelContainer = UiWidgets.make_kpi_tile("上月销售毛利", ("%s%s" % ["+" if gp_v >= 0 else "", ThemeFactory.fmt_compact_money(gp_v)]), ThemeFactory.COL_GREEN_DARK if gp_v >= 0 else ThemeFactory.COL_RED_DARK)
		gp_tile.tooltip_text = "销售收入 %s − 销货成本 %s（采购先入库存，售出时计入毛利；借款与 IPO 融资不计入销售毛利）" % [ThemeFactory.fmt_compact_money(int(sum_r.get("sales_revenue", 0))), ThemeFactory.fmt_compact_money(int(sum_r.get("sales_cogs", 0)))]
		led_row.add_child(gp_tile)
		var cd_tile: PanelContainer = UiWidgets.make_kpi_tile("整月现金增减", ("%s%s" % ["+" if mcd_v >= 0 else "", ThemeFactory.fmt_compact_money(mcd_v)]), ThemeFactory.COL_GREEN_DARK if mcd_v >= 0 else ThemeFactory.COL_RED_DARK)
		var inv_net_v: int = int(sum_r.get("investing_net", 0))
		var op_exp_v: int = int(sum_r.get("operating_expense", 0))
		var non_op_v: int = int(sum_r.get("non_operating", 0))
		cd_tile.tooltip_text = "期初现金 %s → 期末现金 %s\n投资净额 %s%s · 融资净额 %s%s\n经营费用 -%s（签约/猎头/培训/公关/法务等）· 非经营损益 %s%s\n未归类残差 %s%s（正常应为 0）" % [
			ThemeFactory.fmt_compact_money(int(sum_r.get("cash_open", state.cash))),
			ThemeFactory.fmt_compact_money(int(sum_r.get("cash_end", state.cash))),
			"+" if inv_net_v >= 0 else "", ThemeFactory.fmt_compact_money(inv_net_v),
			"+" if (fin_in_v - fin_out_v) >= 0 else "", ThemeFactory.fmt_compact_money(fin_in_v - fin_out_v),
			ThemeFactory.fmt_compact_money(op_exp_v),
			"+" if non_op_v >= 0 else "", ThemeFactory.fmt_compact_money(non_op_v),
			"+" if int(sum_r.get("other_cash_net", 0)) >= 0 else "", ThemeFactory.fmt_compact_money(int(sum_r.get("other_cash_net", 0))),
		]
		led_row.add_child(cd_tile)
		led_row.add_child(UiWidgets.make_kpi_tile("上月期末库存", ThemeFactory.fmt_compact_money(inv_end_v), ThemeFactory.COL_PRIMARY))
		var fin_txt: String = "无借贷/募资"
		if fin_in_v > 0 and fin_out_v > 0:
			fin_txt = "+%s / -%s" % [ThemeFactory.fmt_compact_money(fin_in_v), ThemeFactory.fmt_compact_money(fin_out_v)]
		elif fin_in_v > 0:
			fin_txt = "流入 +%s" % ThemeFactory.fmt_compact_money(fin_in_v)
		elif fin_out_v > 0:
			fin_txt = "还债 -%s" % ThemeFactory.fmt_compact_money(fin_out_v)
		var fin_tile: PanelContainer = UiWidgets.make_kpi_tile("融资流动（借款/IPO）", fin_txt, ThemeFactory.COL_PURPLE if fin_in_v > 0 else ThemeFactory.COL_TEXT_SUB)
		fin_tile.tooltip_text = "借款与 IPO 募资单列为融资流入，不计入销售收入与毛利"
		led_row.add_child(fin_tile)

	var asset_bar: PanelContainer = PanelContainer.new()
	asset_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#F7F5EE"), ThemeFactory.COL_BORDER_LIGHT, 9, 1, 12, 6))
	_modal_body.add_child(asset_bar)
	var asset_lbl: Label = UiWidgets.make_label("净资产构成（%s）：可用现金 %s − 负债 %s + 持股账面市值 %s + 自持房产/土地 %s + 库存成本 %s（注：股票、房产与库存计入净资产，不可直接用于补货发薪）" % [
		ThemeFactory.fmt_compact_money(int(ab_r["net_worth"])),
		ThemeFactory.fmt_compact_money(int(ab_r["cash"])),
		ThemeFactory.fmt_compact_money(int(ab_r["debt"])),
		ThemeFactory.fmt_compact_money(int(ab_r["stock_value"])),
		ThemeFactory.fmt_compact_money(int(ab_r["estate_value"])),
		ThemeFactory.fmt_compact_money(int(ab_r["inventory_cost"])),
	], 11, ThemeFactory.COL_TEXT_SUB, true)
	asset_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	asset_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	asset_bar.add_child(asset_lbl)

	var exc_list: Array = MarketSim.auto_restock_exceptions(state, data)
	if not exc_list.is_empty():
		var exc_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		_modal_body.add_child(exc_card)
		var exc_v: VBoxContainer = VBoxContainer.new()
		exc_v.add_theme_constant_override("separation", 3)
		exc_card.add_child(exc_v)
		for ex_i in range(mini(2, exc_list.size())):
			var ex_it: Dictionary = exc_list[ex_i]
			var ex_l: Label = UiWidgets.make_label("⚠ %s：%s" % [String(ex_it.get("title", "经营提醒")), String(ex_it.get("text", ""))], 11, ThemeFactory.COL_AMBER_HOVER, true)
			ex_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ex_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			exc_v.add_child(ex_l)

	if not state.last_turn_breakdown.is_empty():
		var bd: Dictionary = state.last_turn_breakdown
		var bd_card: PanelContainer = PanelContainer.new()
		bd_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 10, 1, 12, 8))
		_modal_body.add_child(bd_card)
		var bd_v: VBoxContainer = VBoxContainer.new()
		bd_v.add_theme_constant_override("separation", 3)
		bd_card.add_child(bd_v)
		var pat_rev_v: int = int(bd.get("patent_rev", 0))
		var prop_rev_v: int = int(bd.get("property_rev", 0))
		var inv_buy_v: int = int(bd.get("inventory_purchase", 0))
		var pat_rev_s: String = " + 专利版税 %s" % ThemeFactory.fmt_compact_money(pat_rev_v) if pat_rev_v > 0 else ""
		var prop_rev_s: String = " + 物业收租 %s" % ThemeFactory.fmt_compact_money(prop_rev_v) if prop_rev_v > 0 else ""
		var inv_buy_s: String = " · 本月进货投入 %s（入库计成本）" % ThemeFactory.fmt_compact_money(inv_buy_v) if inv_buy_v > 0 else ""
		var bd_l1: Label = UiWidgets.make_label("上月收支归因：门店营收 %s（%d台）%s%s − 工资 %s − 房租 %s − 广宣 %s − 息/法务 %s（管理降本省 %s）%s" % [
			ThemeFactory.fmt_compact_money(int(bd.get("revenue", 0))),
			int(bd.get("units", 0)),
			pat_rev_s,
			prop_rev_s,
			ThemeFactory.fmt_compact_money(int(bd.get("payroll", 0))),
			ThemeFactory.fmt_compact_money(int(bd.get("rent", 0))),
			ThemeFactory.fmt_compact_money(int(bd.get("ad_spend", 0))),
			ThemeFactory.fmt_compact_money(int(bd.get("interest", 0)) + int(bd.get("shield_cost", 0))),
			ThemeFactory.fmt_compact_money(int(bd.get("cost_saved", 0))),
			inv_buy_s,
		], 12, ThemeFactory.COL_TEXT, true)
		bd_l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bd_l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bd_v.add_child(bd_l1)
		var ov_s: String = " · 客流溢出 -%d%%（扩建卖场可释放）" % int(bd.get("overflow_pct", 0)) if int(bd.get("overflow_pct", 0)) > 0 else " · 卖场容量充足"
		var ops_d_v: int = int(bd.get("ops_disc_pct", 0))
		var ops_d_s: String = ("-%d%%" % ops_d_v) if ops_d_v > 0 else "0%"
		var bd_l2: Label = UiWidgets.make_label("生效乘数构成：综合销售倍率 %.2f× · 商圈客流 %.2f× · 店长商务 +%d%% · 展厅设施 +%d%% · 降本 %s%s" % [
			float(bd.get("sales_mult", 1.0)),
			float(bd.get("district_mult", 1.0)),
			int(round(float(bd.get("biz_bonus", 0.0)) * 100.0)),
			int(round(float(bd.get("fac_sales_bonus", 0.0)) * 100.0)),
			ops_d_s,
			ov_s,
		], 11, ThemeFactory.COL_PRIMARY, true)
		bd_l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bd_l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bd_v.add_child(bd_l2)
	var chart: UiWidgets.CashflowChart = UiWidgets.CashflowChart.new()
	chart.set_history(state.history)
	_modal_body.add_child(chart)

	# 双列战略板块：左【中关村 31 强实时财富榜】 + 右【年度中关村科技峰会荣誉陈列柜】
	var strat_h: HBoxContainer = HBoxContainer.new()
	strat_h.add_theme_constant_override("separation", 12)
	_modal_body.add_child(strat_h)

	var rk_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE)
	rk_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strat_h.add_child(rk_card)
	var rkv: VBoxContainer = VBoxContainer.new()
	rkv.add_theme_constant_override("separation", 5)
	rk_card.add_child(rkv)
	var gap_v: int = int(rk.get("gap_to_next", 0))
	var tot_co_rep: int = int(rk.get("total", rk.get("list", []).size()))
	var gap_s: String = "稳居中关村榜首！" if my_rank == 1 else "距上一名仅差 %s" % ThemeFactory.fmt_compact_money(gap_v)
	rkv.add_child(UiWidgets.make_section_header("中关村全村 %d 强实时财富榜" % tot_co_rep, "我方当前第 %d 名 · %s" % [my_rank, gap_s]))

	var rk_list: Array = rk.get("list", [])
	var shown_player: bool = false
	for i in range(mini(5, rk_list.size())):
		var co: Dictionary = rk_list[i]
		var is_p: bool = bool(co.get("is_player", false))
		if is_p:
			shown_player = true
		var rrow: PanelContainer = PanelContainer.new()
		rrow.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if is_p else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN if is_p else ThemeFactory.COL_BORDER_LIGHT, 8, 1, 10, 4))
		rkv.add_child(rrow)
		var rhb: HBoxContainer = HBoxContainer.new()
		rhb.add_theme_constant_override("separation", 8)
		rrow.add_child(rhb)
		rhb.add_child(UiWidgets.make_badge("#%d" % (i + 1), ThemeFactory.COL_AMBER_SOFT if i < 3 else ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_AMBER_HOVER if i < 3 else ThemeFactory.COL_TEXT_SUB))
		var cnl: Label = UiWidgets.make_label(String(co["name"]) + ("（本公司）" if is_p else ""), 12, ThemeFactory.COL_GREEN_DARK if is_p else ThemeFactory.COL_TEXT, is_p or i < 3)
		cnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rhb.add_child(cnl)
		rhb.add_child(UiWidgets.make_label(ThemeFactory.fmt_compact_money(int(co["value"])), 12, ThemeFactory.COL_TEXT_SUB, true))
	if not shown_player and my_rank <= rk_list.size():
		var me_c: Dictionary = rk_list[my_rank - 1]
		var me_row: PanelContainer = PanelContainer.new()
		me_row.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY, 8, 1, 10, 4))
		rkv.add_child(me_row)
		var mhb: HBoxContainer = HBoxContainer.new()
		mhb.add_theme_constant_override("separation", 8)
		me_row.add_child(mhb)
		mhb.add_child(UiWidgets.make_badge("#%d" % my_rank, ThemeFactory.COL_PRIMARY, Color.WHITE))
		var mnl: Label = UiWidgets.make_label("%s（本公司）" % String(me_c["name"]), 12, ThemeFactory.COL_PRIMARY, true)
		mnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mhb.add_child(mnl)
		mhb.add_child(UiWidgets.make_label(ThemeFactory.fmt_compact_money(int(me_c["value"])), 12, ThemeFactory.COL_PRIMARY, true))

	var aw_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
	aw_card.custom_minimum_size = Vector2(400, 0)
	strat_h.add_child(aw_card)
	var awv: VBoxContainer = VBoxContainer.new()
	awv.add_theme_constant_override("separation", 6)
	aw_card.add_child(awv)
	awv.add_child(UiWidgets.make_section_header("年度中关村科技峰会荣誉柜", "每年 12 月评选：最佳自研科技、最佳雇主与商业领航者大奖"))
	for ai in range(mini(2, state.annual_awards.size())):
		var aw: Dictionary = state.annual_awards[ai]
		var aw_r: PanelContainer = PanelContainer.new()
		aw_r.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color.WHITE, ThemeFactory.COL_AMBER, 8, 1, 10, 5))
		awv.add_child(aw_r)
		var aw_vb: VBoxContainer = VBoxContainer.new()
		aw_vb.add_theme_constant_override("separation", 2)
		aw_r.add_child(aw_vb)
		aw_vb.add_child(UiWidgets.make_label("%d 年度峰会 · 全村第 %d 名（奖金 %s）" % [int(aw["year"]), int(aw.get("rank", 1)), ThemeFactory.fmt_compact_money(int(aw.get("bonus_cash", 0)))], 12, ThemeFactory.COL_AMBER_HOVER, true))
		var al: Label = UiWidgets.make_label(" · ".join(aw.get("awards", [])), 11, ThemeFactory.COL_TEXT_SUB)
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		aw_vb.add_child(al)

	if state.annual_awards.size() < 3:
		var best_own_sc: int = 0
		for op_sc in state.own_products:
			best_own_sc = maxi(best_own_sc, int(op_sc.get("weighted_score", 0)))
		var avg_loy_r: int = 0
		for st_r in state.staff:
			avg_loy_r += int(st_r.get("loyalty", 75))
		if not state.staff.is_empty():
			avg_loy_r = int(round(float(avg_loy_r) / float(state.staff.size())))
		var thr_r: Dictionary = ProgressionSim.annual_award_thresholds(state.year)
		var score_bar_r: int = int(thr_r["score_bar"])
		var min_emp_r: int = int(thr_r["min_emp"])
		var goal_specs: Array = [
			{"t": "最佳自研科技奖", "req": "自研产品 ≥ %d 分" % score_bar_r, "cur": "最高 %d/%d" % [best_own_sc, score_bar_r], "ok": best_own_sc >= score_bar_r},
			{"t": "中关村最佳雇主奖", "req": "团队 ≥ %d 人且均忠 ≥ 80" % min_emp_r, "cur": "%d/%d人 · 均忠%d" % [state.staff.size(), min_emp_r, avg_loy_r], "ok": state.staff.size() >= min_emp_r and avg_loy_r >= 80},
			{"t": "商业领航者大奖", "req": "年末净资产前 3 或完成 IPO", "cur": "已上市" if state.ipo_completed else "全村第 %d 名" % my_rank, "ok": my_rank <= 3 or state.ipo_completed},
		]
		var show_lim: int = 3 - mini(1, state.annual_awards.size())
		for gi_a in range(mini(show_lim, goal_specs.size())):
			var tr_spec: Dictionary = goal_specs[gi_a]
			var tok: bool = bool(tr_spec["ok"])
			var tc: PanelContainer = PanelContainer.new()
			tc.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FFFDF7") if tok else Color(1, 1, 1, 0.72), ThemeFactory.COL_GOLD if tok else ThemeFactory.COL_CARD_BORDER, 9, 1, 10, 5))
			awv.add_child(tc)
			var th_a: HBoxContainer = HBoxContainer.new()
			th_a.add_theme_constant_override("separation", 8)
			tc.add_child(th_a)
			var tv_a: VBoxContainer = VBoxContainer.new()
			tv_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tv_a.add_theme_constant_override("separation", 1)
			th_a.add_child(tv_a)
			tv_a.add_child(UiWidgets.make_label(("★ " if tok else "☆ ") + String(tr_spec["t"]), 12, ThemeFactory.COL_AMBER_HOVER if tok else ThemeFactory.COL_TEXT, true))
			tv_a.add_child(UiWidgets.make_label(String(tr_spec["req"]), 10, ThemeFactory.COL_MUTED))
			th_a.add_child(UiWidgets.make_badge("12月可获奖" if tok else String(tr_spec["cur"]), ThemeFactory.COL_GREEN_SOFT if tok else ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_GREEN_DARK if tok else ThemeFactory.COL_TEXT_SUB))

	# 时代主线任务线（仅展示已到年代的章节，未解锁年代不剧透）
	var unlocked_qs: Array = []
	for eq_it in GuideSteps.era_quests(state, data):
		if int(eq_it.get("unlock_year", 1984)) <= state.year:
			unlocked_qs.append(eq_it)
	if not unlocked_qs.is_empty():
		_modal_body.add_child(UiWidgets.make_section_header("时代主线任务线（已达成 %d / %d）" % [GuideSteps.era_quests_done_count(state), unlocked_qs.size()], "每阶段提供双路径目标，达成即获颁专属荣誉称号与声望"))
		var q_grid: GridContainer = GridContainer.new()
		q_grid.columns = 2
		q_grid.add_theme_constant_override("h_separation", 10)
		q_grid.add_theme_constant_override("v_separation", 6)
		_modal_body.add_child(q_grid)
		for eq_i in unlocked_qs:
			var q_done: bool = not String(eq_i.get("completed_date", "")).is_empty()
			var qc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if q_done else ThemeFactory.COL_BORDER, ThemeFactory.COL_PRIMARY_SOFT if q_done else ThemeFactory.COL_SURFACE_ALT)
			qc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			q_grid.add_child(qc)
			var qv: VBoxContainer = VBoxContainer.new()
			qv.add_theme_constant_override("separation", 3)
			qc.add_child(qv)
			var qh: HBoxContainer = HBoxContainer.new()
			qv.add_child(qh)
			var qt: Label = UiWidgets.make_label("%s · %s" % [String(eq_i["era_label"]), String(eq_i["title"])], 11, ThemeFactory.COL_TEXT if q_done else ThemeFactory.COL_TEXT_SUB, true)
			qt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			qh.add_child(qt)
			qh.add_child(UiWidgets.make_badge(String(eq_i["completed_date"]) if q_done else "进行中", ThemeFactory.COL_PRIMARY if q_done else ThemeFactory.COL_AMBER_SOFT, Color.WHITE if q_done else ThemeFactory.COL_AMBER_HOVER))
			var qg: Label = UiWidgets.make_label("称号「%s」｜%s" % [String(eq_i["honor_title"]), String(eq_i["goal_text"])], 10, ThemeFactory.COL_MUTED)
			qg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			qv.add_child(qg)

	# 创业里程碑成就与名人堂快捷入口
	var ms_hdr: HBoxContainer = HBoxContainer.new()
	_modal_body.add_child(ms_hdr)
	var ms_t: VBoxContainer = UiWidgets.make_section_header("创业里程碑成就（已达成 %d / %d）" % [state.achieved_milestones.size(), data.milestones.size()], "每达成一项自动奖励现金与声望")
	ms_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ms_hdr.add_child(ms_t)
	var b_hof: Button = Button.new()
	b_hof.text = "中关村名人堂评价"
	ThemeFactory.style_accent_button(b_hof, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
	b_hof.pressed.connect(func() -> void: open_panel("ending"))
	ms_hdr.add_child(b_hof)

	var ms_grid: GridContainer = GridContainer.new()
	ms_grid.columns = 2
	ms_grid.add_theme_constant_override("h_separation", 10)
	ms_grid.add_theme_constant_override("v_separation", 6)
	_modal_body.add_child(ms_grid)
	for ms in data.milestones:
		var mid: String = String(ms["id"])
		var done: bool = state.achieved_milestones.has(mid)
		var mc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if done else ThemeFactory.COL_BORDER, ThemeFactory.COL_GREEN_SOFT if done else ThemeFactory.COL_SURFACE_ALT)
		mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ms_grid.add_child(mc)
		var mh: HBoxContainer = HBoxContainer.new()
		mc.add_child(mh)
		var ml: Label = UiWidgets.make_label("%s · %s" % [String(ms["title"]), String(ms["desc"])], 12, ThemeFactory.COL_TEXT if done else ThemeFactory.COL_MUTED, done)
		ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mh.add_child(ml)
		mh.add_child(UiWidgets.make_badge(String(state.achieved_milestones.get(mid, "未达成")) if done else "奖%s" % ThemeFactory.fmt_compact_money(int(ms["reward_cash"])), ThemeFactory.COL_GREEN if done else ThemeFactory.COL_AMBER_SOFT, Color.WHITE if done else ThemeFactory.COL_AMBER_HOVER))

	if not state.chronicle.is_empty():
		_modal_body.add_child(UiWidgets.make_section_header("企业创业编年史（共记录 %d 项大事记）" % state.chronicle.size(), "自动铭刻创立、自研神作、专利授权、地标置业、战略并购、敲钟上市与时代抉择"))
		var chr_box: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE)
		_modal_body.add_child(chr_box)
		var chr_v: VBoxContainer = VBoxContainer.new()
		chr_v.add_theme_constant_override("separation", 4)
		chr_box.add_child(chr_v)
		for ci_r in range(mini(6, state.chronicle.size())):
			var ce_r: Dictionary = state.chronicle[ci_r]
			var cr_h: HBoxContainer = HBoxContainer.new()
			cr_h.add_theme_constant_override("separation", 8)
			chr_v.add_child(cr_h)
			var dl_r: Label = UiWidgets.make_label(String(ce_r.get("date", "")), 11, ThemeFactory.COL_MUTED, true)
			dl_r.custom_minimum_size = Vector2(78, 0)
			cr_h.add_child(dl_r)
			cr_h.add_child(UiWidgets.make_badge(String(ce_r.get("tag", "事件")), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
			var tl_r: Label = UiWidgets.make_label(String(ce_r.get("text", "")), 12, ThemeFactory.COL_TEXT)
			tl_r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tl_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cr_h.add_child(tl_r)

	if not state.history.is_empty():
		var start_i: int = maxi(0, state.history.size() - 6)
		for i in range(state.history.size() - 1, start_i - 1, -1):
			var rec: Dictionary = state.history[i]
			var cash_chg: int = int(rec.get("month_cash_delta", rec.get("net_delta", 0)))
			var rc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if cash_chg >= 0 else ThemeFactory.COL_RED, ThemeFactory.COL_SURFACE_ALT)
			_modal_body.add_child(rc)
			var rh: HBoxContainer = HBoxContainer.new()
			rh.add_theme_constant_override("separation", 8)
			rc.add_child(rh)
			var d_l: Label = UiWidgets.make_label(String(rec["date"]), 13, ThemeFactory.COL_TEXT, true)
			d_l.custom_minimum_size = Vector2(90, 0)
			rh.add_child(d_l)
			var gp_h: int = int(rec.get("gross_profit", 0))
			var sr_h: int = int(rec.get("sales_revenue", rec.get("revenue", 0)))
			var sc_h: int = int(rec.get("sales_cogs", 0))
			var fin_h: int = int(rec.get("financing_net", 0))
			var fin_s_h: String = "  |  融资 %s%s" % ["+" if fin_h >= 0 else "", ThemeFactory.fmt_compact_money(fin_h)] if fin_h != 0 else ""
			var mid_txt: String = "毛利 %s（销 %s − 成 %s）  |  固定 -%s%s" % [
				ThemeFactory.fmt_compact_money(gp_h),
				ThemeFactory.fmt_compact_money(sr_h),
				ThemeFactory.fmt_compact_money(sc_h),
				ThemeFactory.fmt_compact_money(int(rec.get("fixed_cost", 0))),
				fin_s_h,
			] if rec.has("gross_profit") else "营收 %s（%d台）  |  工资+房租+利息 -%s" % [
				ThemeFactory.fmt_compact_money(int(rec.get("revenue", 0))),
				int(rec.get("units", 0)),
				ThemeFactory.fmt_compact_money(int(rec.get("fixed_cost", 0))),
			]
			var mid: Label = UiWidgets.make_label(mid_txt, 12, ThemeFactory.COL_TEXT_SUB)
			mid.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rh.add_child(mid)
			rh.add_child(UiWidgets.make_label("现金 %s%s" % ["+" if cash_chg >= 0 else "", ThemeFactory.fmt_compact_money(cash_chg)], 13, ThemeFactory.COL_GREEN_DARK if cash_chg >= 0 else ThemeFactory.COL_RED_DARK, true))
