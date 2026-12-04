class_name GamePanels
extends Control

signal state_changed(toast_msg: String)
signal panel_closed()
signal sfx_requested(kind: String)
signal save_slot_requested(slot: int)
signal load_slot_requested(slot: int)
signal restart_requested()
signal map_landmark_requested(landmark_id: int, hint_msg: String)
signal settings_changed()
signal replay_intro_requested()
signal quit_app_requested()

var data: DataLoader = null
var state: GameState = null
var audio: AudioSynth = null

var _guide_goal_label: String = ""
var _guide_goal_panel: String = ""
var _guide_target_key: String = ""
var _guide_pulsed_key: String = ""

var _backdrop: ColorRect = null
var _modal_center: CenterContainer = null
var _modal_card: PanelContainer = null
var _modal_hdr_panel: PanelContainer = null
var _modal_icon_wrap: PanelContainer = null
var _modal_icon: TextureRect = null
var _modal_title: Label = null
var _modal_sub: Label = null
var _close_btn: Button = null
var _modal_body: VBoxContainer = null
var _modal_fade_overlay: TextureRect = null

var _drawer_card: PanelContainer = null
var _drawer_body: VBoxContainer = null

var _current_panel: String = ""
var _current_arg: int = -1
var _market_tab: int = 0
var _talent_tab: int = 1
var _rivalry_tab: int = 0
var _rd_selected_cat: int = 0
var _rd_focus: Array = [3, 3, 4]
var _rd_name_edit: LineEdit = null
var _rd_name_draft: String = ""
var _selected_stock_id: int = 0
var _newspaper_idx: int = 0
var _opened_msec: int = 0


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
	_backdrop.color = Color(0.05, 0.09, 0.17, 0.50)
	_backdrop.gui_input.connect(_on_backdrop_input)
	add_child(_backdrop)

	# 居中大模态窗口
	_modal_center = CenterContainer.new()
	_modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_modal_center)

	_modal_card = PanelContainer.new()
	_modal_card.custom_minimum_size = Vector2(1020, 620)
	_modal_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_MODAL_CANVAS, ThemeFactory.COL_BORDER, 18, 1, 0, 0, 26))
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
	_modal_icon_wrap.custom_minimum_size = Vector2(40, 40)
	_modal_icon_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(_modal_icon_wrap)
	_modal_icon = TextureRect.new()
	_modal_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_modal_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_modal_icon.custom_minimum_size = Vector2(21, 21)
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
	body_margin.add_theme_constant_override("margin_right", 16)
	body_margin.add_theme_constant_override("margin_top", 14)
	body_margin.add_theme_constant_override("margin_bottom", 14)
	rv.add_child(body_margin)

	var scroll_wrap: Control = Control.new()
	scroll_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_margin.add_child(scroll_wrap)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_wrap.add_child(scroll)

	_modal_body = VBoxContainer.new()
	_modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_constant_override("separation", 11)
	scroll.add_child(_modal_body)

	# 列表底缘柔和渐隐遮罩（消除长列表最后一张卡片生硬腰斩感）
	_modal_fade_overlay = UiWidgets.make_scroll_fade_overlay(ThemeFactory.COL_MODAL_CANVAS, 22.0)
	scroll_wrap.add_child(_modal_fade_overlay)

	# 右侧滑出式地标写字楼详情抽屉（暖白建筑底色 + 深色顶帽，不遮挡左侧中关村沙盘）
	_drawer_card = PanelContainer.new()
	_drawer_card.visible = false
	_drawer_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_MODAL_CANVAS, ThemeFactory.COL_HUD_BORDER, 18, 1, 16, 14, 22))
	add_child(_drawer_card)

	var d_scroll: ScrollContainer = ScrollContainer.new()
	d_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_drawer_card.add_child(d_scroll)

	_drawer_body = VBoxContainer.new()
	_drawer_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_body.add_theme_constant_override("separation", 7)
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
		_modal_card.custom_minimum_size = Vector2(minf(780.0, vp.x - 120.0), minf(560.0, vp.y - 100.0))
	elif _current_panel == "npc_event":
		_modal_card.custom_minimum_size = Vector2(minf(760.0, vp.x - 120.0), minf(396.0, vp.y - 160.0))
	elif _current_panel == "staff_chat" or _current_panel == "rival_interact":
		_modal_card.custom_minimum_size = Vector2(minf(820.0, vp.x - 100.0), minf(520.0, vp.y - 110.0))
	else:
		_modal_card.custom_minimum_size = Vector2(minf(1040.0, vp.x - 80.0), minf(660.0, vp.y - 76.0))
	var dw: float = minf(430.0, vp.x * 0.36)
	var dh: float = maxf(460.0, vp.y - 166.0)
	_drawer_card.size = Vector2(dw, dh)
	_drawer_card.position = Vector2(vp.x - dw - 20.0, 78.0)


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	_current_panel = ""
	_current_arg = -1
	_market_tab = 0
	_talent_tab = 1
	_rivalry_tab = 0
	_rd_selected_cat = 0
	_rd_focus = [4, 3, 3]
	_rd_name_draft = ""
	_selected_stock_id = 0
	_newspaper_idx = 0
	visible = false


func is_mandatory_panel() -> bool:
	if _current_panel == "era_event" or _current_panel == "npc_event":
		return true
	if _current_panel == "ending" and state != null and (state.bankrupt or state.completed_43_years or state.retired):
		return true
	return false


func open_panel(panel_id: String, arg: int = -1) -> void:
	_current_panel = panel_id
	_current_arg = arg
	_guide_pulsed_key = ""
	_opened_msec = Time.get_ticks_msec()
	if panel_id == "newspaper":
		_newspaper_idx = 0
		if state != null:
			state.newspaper_unread = false
	elif panel_id == "talent":
		if arg >= 0 and arg <= 2:
			_talent_tab = arg
		elif state != null and state.staff.is_empty():
			_talent_tab = 1
	elif panel_id == "market":
		if arg >= 0 and arg <= 2:
			_market_tab = arg
		elif state != null and state.agencies.is_empty() and state.own_products.is_empty():
			_market_tab = 2
	visible = true
	if _close_btn != null:
		_close_btn.visible = not is_mandatory_panel()
	_sync_overlay_geometry()
	var is_drawer: bool = (panel_id == "landmark")
	_backdrop.color = Color(0.05, 0.09, 0.17, 0.18 if is_drawer else 0.54)
	_modal_center.visible = not is_drawer
	_drawer_card.visible = is_drawer
	refresh()
	if is_drawer:
		var target_x: float = _drawer_card.position.x
		_drawer_card.position.x = target_x + 48.0
		_drawer_card.modulate.a = 0.0
		var tw: Tween = _drawer_card.create_tween().set_parallel(true)
		tw.tween_property(_drawer_card, "position:x", target_x, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_drawer_card, "modulate:a", 1.0, 0.16)
	else:
		UiWidgets.animate_fade_in(_modal_card)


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
		elif not site.is_empty() and String(site.get("role", "")) == role and String(site.get("mode", "")) != "land_only" and int(site.get("level", 1)) < 5:
			if pick_upgrade.is_empty():
				pick_upgrade = lm
		elif is_vac and (site.is_empty() or String(site.get("mode", "")) == "land_only"):
			if pick_vacant.is_empty():
				pick_vacant = lm
		elif pick_any.is_empty():
			pick_any = lm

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
	refresh()


func refresh() -> void:
	if not visible:
		return
	if _current_panel == "settings":
		for ch_s in _modal_body.get_children():
			_modal_body.remove_child(ch_s)
			ch_s.queue_free()
		_set_modal_header("系统设置 · 显示、音频与自动存档", "个性化配置窗口显示、独立音量与自动存档策略，修改立即生效并持久化保存", "dashboard")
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
				quit_app_requested.emit()
		)
		return
	if data == null or state == null:
		return
	if _current_panel == "landmark":
		for ch in _drawer_body.get_children():
			_drawer_body.remove_child(ch)
			ch.queue_free()
		if not _guide_goal_label.is_empty() and _guide_goal_panel == "landmark":
			_drawer_body.add_child(_build_guide_goal_strip())
		_render_landmark_drawer(_current_arg)
		return

	for ch in _modal_body.get_children():
		_modal_body.remove_child(ch)
		ch.queue_free()

	if not _guide_goal_label.is_empty() and _guide_goal_panel == _current_panel:
		_modal_body.add_child(_build_guide_goal_strip())

	match _current_panel:
		"estate":
			_set_modal_header("中关村地产与储备空地总览（14 地标 + 8 空地）", "租入/买断成熟写字楼，或在中关村 36×36 科创城拍下储备空地囤地升值、自主开工自建总部/卖场/研发中心/工厂", "estate")
			_render_estate_overview()
		"market":
			_set_modal_header("中关村卖场 · 商城货架、广宣与代理签约大厅", "卖场规模决定月零售吞吐量与代理柜位上限 · 按年份陆续解锁 100 款时代货架、到点自动退市", "market")
			_render_market_panel()
		"research":
			_set_modal_header("研发中心 · 20 品类三维权重立项工坊", "自研产品依托研发中心并行槽位与团队实力 · 租建独立研发中心可扩充至 4 条并行研发线", "research")
			_render_research_panel()
		"factory":
			_set_modal_header("生产工厂 · 硬件制造基地与 OEM 代工中心", "自有工厂可大幅降低硬件制造成本（-15%~-28%），并承接中关村硬件代工（OEM）订单创收", "factory")
			V2Panels.render_factory(
				_modal_body, state, data,
				func(res: Dictionary, sk: String) -> void: _notify(res, sk),
				func() -> void: _goto_map_for_role("factory"),
				func() -> void: open_panel("research")
			)
		"talent":
			var up_t_hdr: Dictionary = TalentSim.upcoming_talents_info(state, data)
			var up_t_cnt: int = int(up_t_hdr.get("count", 0))
			var tal_hdr_sub: String = "普通人才在【海淀人才市场】直招 · 传奇人物皆供职于各自公司，须在【友商名将录】重金挖角（未来仍有 %d 位陆续登场）" % up_t_cnt if up_t_cnt > 0 else "普通人才在【海淀人才市场】直招 · 传奇人物皆供职于各自中关村公司，须在【友商名将录】高薪挖角"
			_set_modal_header("中关村人才招聘与友商名将录", tal_hdr_sub, "talent")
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
				_set_modal_header("中关村行业商战外交与市场情报", "拜访活跃友商掌门结盟联促或刺探市场景气 · 1987年03月 解锁法务防火墙与知识产权诉讼", "projects")
			V2Panels.render_rivalry(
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
				func() -> void: close_panel()
			)
		"report":
			var rk_rep: Dictionary = RivalAiSim.company_rankings(state, data)
			var tot_rep: int = int(rk_rep.get("total", 9))
			_set_modal_header("总裁驾驶舱 · 财务趋势、全村 %d 强与荣誉柜" % tot_rep, "掌控月度现金流、中关村 %d 家活跃企业实时财富排名、年度科技峰会奖杯与 10 级里程碑" % tot_rep, "report")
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
		_:
			push_error("GamePanels.refresh: unknown panel_id '%s'" % _current_panel)
			close_panel(true)


func _set_modal_header(title: String, sub: String, icon_name: String) -> void:
	_modal_title.text = title
	_modal_sub.text = sub
	_modal_icon.texture = ThemeFactory.get_icon(icon_name)

	var hdr_bg: Color = Color("#111E36")
	var hdr_acc: Color = ThemeFactory.COL_GOLD
	var canvas_bg: Color = ThemeFactory.COL_MODAL_CANVAS
	match _current_panel:
		"research":
			hdr_bg = Color("#102447")
			hdr_acc = Color("#60A5FA")
		"market":
			hdr_bg = Color("#0D2B25")
			hdr_acc = Color("#34D399")
		"factory":
			hdr_bg = Color("#0F2830")
			hdr_acc = Color("#2DD4BF")
		"talent", "staff_chat", "npc_event":
			hdr_bg = Color("#20143A")
			hdr_acc = Color("#A78BFA")
		"stocks":
			hdr_bg = Color("#2D1219")
			hdr_acc = Color("#FBBF24")
		"rivalry", "rival_interact":
			hdr_bg = Color("#2B1C0E")
			hdr_acc = Color("#F59E0B")
		"newspaper":
			hdr_bg = Color("#581317")
			hdr_acc = ThemeFactory.COL_GOLD
			canvas_bg = ThemeFactory.COL_NEWSPRINT
		"report", "ending":
			hdr_bg = Color("#0F1D35")
			hdr_acc = ThemeFactory.COL_GOLD

	_modal_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(canvas_bg, ThemeFactory.COL_BORDER, 18, 1, 0, 0, 26))
	var hsb: StyleBoxFlat = StyleBoxFlat.new()
	hsb.bg_color = hdr_bg
	hsb.border_color = hdr_acc
	hsb.border_width_bottom = 2
	hsb.corner_radius_top_left = 17
	hsb.corner_radius_top_right = 17
	hsb.corner_radius_bottom_left = 0
	hsb.corner_radius_bottom_right = 0
	hsb.content_margin_left = 22
	hsb.content_margin_right = 20
	hsb.content_margin_top = 13
	hsb.content_margin_bottom = 13
	_modal_hdr_panel.add_theme_stylebox_override("panel", hsb)
	_modal_icon_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(hdr_acc.r, hdr_acc.g, hdr_acc.b, 0.20), Color(hdr_acc.r, hdr_acc.g, hdr_acc.b, 0.55), 11, 1, 9, 9))
	_modal_icon.modulate = hdr_acc.lightened(0.28)
	if _modal_fade_overlay != null:
		var gtex_f: GradientTexture2D = _modal_fade_overlay.texture as GradientTexture2D
		if gtex_f != null and gtex_f.gradient != null:
			gtex_f.gradient.colors = PackedColorArray([
				Color(canvas_bg.r, canvas_bg.g, canvas_bg.b, 0.0),
				Color(canvas_bg.r, canvas_bg.g, canvas_bg.b, 0.72),
				Color(canvas_bg.r, canvas_bg.g, canvas_bg.b, 0.98),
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
	var cap_acc: Color = Color("#2DD4BF") if ztype == "factory" else ThemeFactory.COL_GOLD
	var cap_sb: StyleBoxFlat = ThemeFactory.make_box(Color("#111E36"), cap_acc, 13, 1, 14, 11, 4)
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
	var built_r: String = String(site.get("role", "")) if (not site.is_empty() and String(site.get("mode", "")) == "owned") else ""
	var is_vac_unbuilt_p: bool = is_vac and built_r.is_empty()
	var btex: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm, built_r)
	if btex != null:
		var fl_cnt: int = int(lm.get("floors", 8))
		var star_lbl: String = "★★★★★ 地标之王" if fl_cnt >= 22 else ("★★★★ 黄金地段" if (fl_cnt >= 14 or is_vac) else "★★★ 核心旺铺")
		var z_short: String = "储备空地 · 可自建" if is_vac_unbuilt_p else ("工业制造基地" if ztype == "factory" else ("科研软件园" if ztype == "rd_office" else ("商业卖场旺铺" if ztype == "mall" else "综合商办核心")))
		var stage: UiWidgets.BlueprintPreviewStage = UiWidgets.BlueprintPreviewStage.new(btex, z_short, cap_acc, star_lbl, is_vac_unbuilt_p)
		_drawer_body.add_child(stage)

	# 2×2 KPI 数据格
	var g: GridContainer = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	_drawer_body.add_child(g)
	var cur_r: int = EstateSim.current_rent(lm, state.year)
	var cur_b: int = EstateSim.current_buy_price(lm, state.year)
	var cur_bc: int = EstateSim.current_build_cost(lm, state.year)
	var is_fac_zone: bool = ztype == "factory"
	var is_vac_unbuilt: bool = is_vac and (site.is_empty() or String(site.get("mode", "")) == "land_only")
	if is_vac_unbuilt:
		g.add_child(UiWidgets.make_kpi_tile("规划容积 / 工位", "可建 %d 层 · %d 人" % [int(lm["floors"]), int(lm["staff_capacity"])], ThemeFactory.COL_TEXT))
		if is_fac_zone:
			g.add_child(UiWidgets.make_kpi_tile("自建工厂产能", "%d 台/月" % int(lm.get("factory_capacity", 760)), ThemeFactory.COL_TEAL))
		else:
			g.add_child(UiWidgets.make_kpi_tile("自建卖场基线", "%d 台/月" % int(lm["store_capacity"]) if int(lm["store_capacity"]) > 0 else "专精研发中心", ThemeFactory.COL_PRIMARY))
		g.add_child(UiWidgets.make_kpi_tile("%d年土地拍价" % state.year, ThemeFactory.fmt_compact_money(cur_b), ThemeFactory.COL_AMBER_HOVER))
		g.add_child(UiWidgets.make_kpi_tile("%d年建楼造价" % state.year, ThemeFactory.fmt_compact_money(cur_bc), ThemeFactory.COL_GREEN_DARK))
	else:
		g.add_child(UiWidgets.make_kpi_tile("建筑层高 / 工位", "%d 层 · %d 人" % [int(lm["floors"]), int(site.get("staff_capacity", lm["staff_capacity"])) if not site.is_empty() else int(lm["staff_capacity"])], ThemeFactory.COL_TEXT))
		if is_fac_zone:
			g.add_child(UiWidgets.make_kpi_tile("工厂月产能", "%d 台/月" % int(site.get("factory_capacity", lm.get("factory_capacity", 480))), ThemeFactory.COL_TEAL))
		else:
			g.add_child(UiWidgets.make_kpi_tile("卖场月销基线", "%d 台/月" % int(lm["store_capacity"]) if int(lm["store_capacity"]) > 0 else "纯科研办公楼", ThemeFactory.COL_PRIMARY))
		g.add_child(UiWidgets.make_kpi_tile("%d年标准月租" % state.year, "自有免租" if (is_vac or String(site.get("mode", "")) == "owned") else ThemeFactory.fmt_money(cur_r), ThemeFactory.COL_TEXT_SUB))
		g.add_child(UiWidgets.make_kpi_tile("%d年估值市价" % state.year, ThemeFactory.fmt_compact_money(cur_b + (cur_bc if is_vac else 0)), ThemeFactory.COL_AMBER_HOVER))

	# 商业投资测算条（直观呈现买断回本周期与中关村地价升值红利）
	var roi_strip: PanelContainer = PanelContainer.new()
	roi_strip.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FAF5E8"), Color("#E6D2A2"), 9, 1, 11, 6))
	_drawer_body.add_child(roi_strip)
	var roi_txt: String = ""
	if is_vac_unbuilt:
		roi_txt = "投资测算：拍地囤地零月租 · 随年代升值约 +15%~22%/年 · 随时自建永久免租"
	else:
		var pb_mo: int = int(ceil(float(cur_b) / float(maxi(1, cur_r))))
		roi_txt = "投资测算：买断约 %d 个月租金回本 · 随中关村发展年化升值约 +12%%~18%%" % pb_mo
	var roi_l: Label = UiWidgets.make_label(roi_txt, 11, Color("#854D0E"), true)
	roi_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roi_strip.add_child(roi_l)

	# 若有 30 家 AI 劲敌入驻该大楼，醒目展示商业竞争情报并提供一键登门拜访掌门入口
	var rv_site: Dictionary = RivalAiSim.get_rival_site(state, lm_id)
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
			b_land.pressed.connect(func() -> void: _notify(EstateSim.buy_vacant_land(state, data, lm_id), "cash"))
			_drawer_body.add_child(b_land)

		var cost_dev: int = cur_bc if owns_land else (cur_b + cur_bc)
		var act_prefix: String = "立即开工自建" if owns_land else "拍地并自建"
		_drawer_body.add_child(UiWidgets.make_label("%s符合规划的自有大楼（总计 %s · 永久免租）：" % [act_prefix, ThemeFactory.fmt_compact_money(cost_dev)], 12, ThemeFactory.COL_TEXT, true))
		for r_opt in allowed_v:
			var r_key: String = String(r_opt)
			var r_lbl: String = String(EstateSim.ROLE_LABELS.get(r_key, "旗舰大楼"))
			var r_icon: String = "market" if r_key == "store" else ("research" if r_key == "lab" else ("factory" if r_key == "factory" else "estate"))
			var r_col: Color = ThemeFactory.COL_GREEN_DARK if r_key == "store" else (ThemeFactory.COL_PRIMARY if r_key == "lab" else (ThemeFactory.COL_TEAL if r_key == "factory" else Color("#B45309")))
			var b_dev: Button = UiWidgets.make_icon_button("%s【%s】（%s）" % [act_prefix, r_lbl, ThemeFactory.fmt_compact_money(cost_dev)], r_icon)
			b_dev.custom_minimum_size = Vector2(0, 40)
			ThemeFactory.style_accent_button(b_dev, r_col, r_col.lightened(0.1))
			b_dev.pressed.connect(func() -> void: _notify(EstateSim.develop_vacant_land(state, data, lm_id, r_key), "fanfare"))
			_drawer_body.add_child(b_dev)
	elif site.is_empty():
		var allowed_r: Array = EstateSim.allowed_roles_for_landmark(lm)
		var is_rv_occ: bool = not rv_site.is_empty()
		var hdr_s_d: String = "该楼由友商整租中（仅支持整栋买断清空）" if is_rv_occ else "选择符合规划的入驻方案（%s）" % zlabel
		var hdr_l_d: Label = UiWidgets.make_label(hdr_s_d, 13, ThemeFactory.COL_RED_DARK if is_rv_occ else ThemeFactory.COL_TEXT, true)
		hdr_l_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_drawer_body.add_child(hdr_l_d)
		if not is_rv_occ and allowed_r.has("store"):
			var b_store: Button = UiWidgets.make_icon_button("租入开设【专卖卖场】（货架+2 · 押金 %s）" % ThemeFactory.fmt_money(cur_r), "market")
			b_store.custom_minimum_size = Vector2(0, 40)
			ThemeFactory.style_accent_button(b_store, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			_guide_pulse(b_store, "lease_site")
			b_store.pressed.connect(func() -> void: _notify(EstateSim.lease_landmark(state, data, lm_id, "store")))
			_drawer_body.add_child(b_store)

		if not is_rv_occ and allowed_r.has("lab"):
			var b_lab: Button = UiWidgets.make_icon_button("租入开设【研发中心】（并行槽位+1 · 押金 %s）" % ThemeFactory.fmt_money(cur_r), "research")
			b_lab.custom_minimum_size = Vector2(0, 40)
			ThemeFactory.style_accent_button(b_lab, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			_guide_pulse(b_lab, "lease_site")
			b_lab.pressed.connect(func() -> void: _notify(EstateSim.lease_landmark(state, data, lm_id, "lab")))
			_drawer_body.add_child(b_lab)

		if not is_rv_occ and allowed_r.has("factory"):
			var b_fac: Button = UiWidgets.make_icon_button("租入开设【生产工厂】（月产能 %d · 押金 %s）" % [int(lm.get("factory_capacity", 480)), ThemeFactory.fmt_money(cur_r)], "factory")
			b_fac.custom_minimum_size = Vector2(0, 40)
			ThemeFactory.style_accent_button(b_fac, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
			_guide_pulse(b_fac, "lease_site")
			b_fac.pressed.connect(func() -> void: _notify(EstateSim.lease_landmark(state, data, lm_id, "factory")))
			_drawer_body.add_child(b_fac)

		var buy_role: String = "factory" if is_fac_zone else ("lab" if ztype == "rd_office" else ("store" if ztype == "mall" else "hq"))
		var b_buy: Button = UiWidgets.make_icon_button("整栋买断产权（%s · 随年代升值免租）" % ThemeFactory.fmt_compact_money(cur_b), "estate")
		b_buy.custom_minimum_size = Vector2(0, 40)
		ThemeFactory.style_accent_button(b_buy, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		b_buy.pressed.connect(func() -> void: _notify(EstateSim.buy_landmark(state, data, lm_id, buy_role)))
		_drawer_body.add_child(b_buy)
	else:
		var st_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN, ThemeFactory.COL_GREEN_SOFT)
		_drawer_body.add_child(st_card)
		var sv: VBoxContainer = VBoxContainer.new()
		st_card.add_child(sv)
		var is_own: bool = String(site["mode"]) == "owned"
		sv.add_child(UiWidgets.make_label("已入驻 · %s · Lv.%d" % [String(EstateSim.ROLE_LABELS.get(String(site["role"]), "据点")), int(site["level"])], 15, ThemeFactory.COL_GREEN_DARK, true))
		sv.add_child(UiWidgets.make_label("自有产权（免缴月租）" if is_own else "在租中 · 当前月租 %s" % ThemeFactory.fmt_money(int(site["monthly_rent"])), 12, ThemeFactory.COL_TEXT_SUB))

		var cur_lv: int = int(site["level"])
		var up_cost: int = EstateSim.current_upgrade_cost(state, cur_lv)
		var b_up: Button = Button.new()
		b_up.text = "已达最高等级 Lv.5" if cur_lv >= 5 else "扩建升级至 Lv.%d（费用 %s）" % [cur_lv + 1, ThemeFactory.fmt_money(up_cost)]
		b_up.custom_minimum_size = Vector2(0, 44)
		b_up.disabled = cur_lv >= 5
		ThemeFactory.style_accent_button(b_up, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		b_up.pressed.connect(func() -> void: _notify(EstateSim.upgrade_site(state, lm_id)))
		_drawer_body.add_child(b_up)

		if not is_own:
			var b_buy2: Button = Button.new()
			b_buy2.text = "买断整栋产权（%s · 声望 +8）" % ThemeFactory.fmt_compact_money(cur_b)
			b_buy2.custom_minimum_size = Vector2(0, 40)
			ThemeFactory.style_accent_button(b_buy2, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			b_buy2.pressed.connect(func() -> void: _notify(EstateSim.buy_landmark(state, data, lm_id, String(site["role"]))))
			_drawer_body.add_child(b_buy2)
			if state.owned_sites.size() > 1 and not (String(site.get("role", "")) == "hq" and int(state.owned_sites[0].get("landmark_id", -1)) == lm_id):
				var dep_ref: int = int(site.get("deposit", int(site.get("monthly_rent", 0))))
				var b_term: Button = Button.new()
				b_term.text = "退租解约（退还押金 %s）" % ThemeFactory.fmt_money(dep_ref)
				b_term.custom_minimum_size = Vector2(0, 34)
				ThemeFactory.style_ghost_button(b_term, ThemeFactory.COL_RED_DARK, 9)
				UiWidgets.attach_button_juice(b_term)
				b_term.pressed.connect(func() -> void: _notify(EstateSim.terminate_lease(state, lm_id), "cash"))
				_drawer_body.add_child(b_term)


func _render_estate_overview() -> void:
	var open_lms: Array = []
	var future_lms: Array = []
	for lm in data.landmarks:
		if EstateSim.is_landmark_open(lm, state.year):
			open_lms.append(lm)
		else:
			future_lms.append(lm)

	var kpi_row: HBoxContainer = HBoxContainer.new()
	kpi_row.add_theme_constant_override("separation", 12)
	_modal_body.add_child(kpi_row)
	kpi_row.add_child(UiWidgets.make_kpi_tile("已入驻 / 已竣工", "%d / %d 座" % [state.owned_sites.size(), open_lms.size()], ThemeFactory.COL_PRIMARY))
	kpi_row.add_child(UiWidgets.make_kpi_tile("总办公工位", "%d / %d 人" % [state.staff.size(), EstateSim.total_staff_capacity(state)], ThemeFactory.COL_TEXT))
	kpi_row.add_child(UiWidgets.make_kpi_tile("门店月销总容量", "%d 台/月" % EstateSim.total_store_capacity(state), ThemeFactory.COL_GREEN_DARK))
	kpi_row.add_child(UiWidgets.make_kpi_tile("月度写字楼租金", ThemeFactory.fmt_money(EstateSim.total_monthly_rent(state)), ThemeFactory.COL_AMBER_HOVER))

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_modal_body.add_child(grid)

	for lm in open_lms:
		var lm_id: int = int(lm["id"])
		var owned: Dictionary = EstateSim.get_site_by_landmark(state, lm_id)
		var is_in: bool = not owned.is_empty()
		var is_vac2: bool = EstateSim.is_vacant_plot(lm)
		var is_land_only: bool = is_in and String(owned.get("mode", "")) == "land_only"
		var card_acc: Color = ThemeFactory.COL_GREEN if is_in else (ThemeFactory.COL_AMBER if is_vac2 else ThemeFactory.COL_PRIMARY)
		var card_bg: Color = ThemeFactory.COL_GREEN_SOFT if is_in else (ThemeFactory.COL_AMBER_SOFT if is_vac2 else ThemeFactory.COL_SURFACE)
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
		if is_land_only:
			top.add_child(UiWidgets.make_badge("我方囤地 · 待建", ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
		elif is_in:
			top.add_child(UiWidgets.make_badge("Lv.%d · %s" % [int(owned["level"]), "自建产权" if is_vac2 else "已入驻"], ThemeFactory.COL_GREEN, Color.WHITE))
		elif is_vac2:
			top.add_child(UiWidgets.make_badge("待拍空地 · %s" % String(lm.get("zone_label", "储备地")), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		else:
			top.add_child(UiWidgets.make_badge("%s · %d层" % [String(lm.get("zone_label", "商办")), int(lm["floors"])], ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))

		var cur_r2: int = EstateSim.current_rent(lm, state.year)
		var cur_b2: int = EstateSim.current_buy_price(lm, state.year)
		if is_vac2 and (not is_in or is_land_only):
			vb.add_child(UiWidgets.make_label("可建 %d 层 · 拍地价 %s · 建楼造价 %s" % [
				int(lm["floors"]), ThemeFactory.fmt_compact_money(cur_b2), ThemeFactory.fmt_compact_money(EstateSim.current_build_cost(lm, state.year))
			], 12, ThemeFactory.COL_MUTED))
		elif is_vac2 and is_in:
			vb.add_child(UiWidgets.make_label("已自建 %d 层 · 工位 %d · 自有免租 · 估值 %s" % [
				int(lm["floors"]), int(owned.get("staff_capacity", lm["staff_capacity"])), ThemeFactory.fmt_compact_money(cur_b2 + EstateSim.current_build_cost(lm, state.year))
			], 12, ThemeFactory.COL_GREEN_DARK))
		else:
			vb.add_child(UiWidgets.make_label("工位 %d · %d年月租 %s · 买断 %s" % [
				int(lm["staff_capacity"]), state.year, ThemeFactory.fmt_money(cur_r2), ThemeFactory.fmt_compact_money(cur_b2)
			], 12, ThemeFactory.COL_MUTED))

		var act: HBoxContainer = HBoxContainer.new()
		vb.add_child(act)
		var btn: Button = Button.new()
		btn.text = "开工建楼" if is_land_only else ("管理 / 扩建" if is_in else ("拍地 / 自建大楼" if is_vac2 else "查看入驻方案"))
		if is_in:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
		elif is_vac2:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		else:
			ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_PRIMARY)
		btn.pressed.connect(func() -> void: map_landmark_requested.emit(lm_id, ""))
		act.add_child(btn)

	if not future_lms.is_empty():
		future_lms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("open_year", 1990)) < int(b.get("open_year", 1990)))
		var f_parts: Array = []
		for flm in future_lms:
			f_parts.append("%d年 %s(%s)" % [int(flm.get("open_year", 1990)), String(flm.get("name", "")), String(flm.get("zone_label", "写字楼")).left(4)])
		var fc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		_modal_body.add_child(fc)
		var flbl: Label = UiWidgets.make_label("中关村规划在建地标（随年代陆续竣工）：" + "  ·  ".join(f_parts), 12, ThemeFactory.COL_MUTED)
		flbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fc.add_child(flbl)


# ==============================================================================
# 2. 代理市场、货架与订单面板（双栏现代卡片）
# ==============================================================================
func _render_market_panel() -> void:
	# 卖场场所规模与柜位状态条
	var stores: Array = EstateSim.sites_by_role(state, "store")
	var mall_bar: PanelContainer = PanelContainer.new()
	mall_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN.lightened(0.35), 10, 1, 12, 6))
	_modal_body.add_child(mall_bar)
	var mhb: HBoxContainer = HBoxContainer.new()
	mhb.add_theme_constant_override("separation", 12)
	mall_bar.add_child(mhb)
	var ml_info: Label = UiWidgets.make_label("卖场规模：%d 座专卖卖场（含总部展柜） · 月零售吞吐 %d 台 · 代理柜位 %d / %d 款" % [
		stores.size(), EstateSim.total_store_capacity(state), state.agencies.size(), EstateSim.max_agency_slots(state)
	], 12, ThemeFactory.COL_GREEN_DARK, true)
	ml_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mhb.add_child(ml_info)
	var b_add_mall: Button = Button.new()
	b_add_mall.text = "地图扩建卖场 →"
	b_add_mall.custom_minimum_size = Vector2(124, 28)
	ThemeFactory.style_ghost_button(b_add_mall, ThemeFactory.COL_GREEN_DARK, 8)
	UiWidgets.attach_button_juice(b_add_mall)
	b_add_mall.pressed.connect(func() -> void: _goto_map_for_role("store"))
	mhb.add_child(b_add_mall)

	var tab_bar: PanelContainer = PanelContainer.new()
	tab_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_BORDER_LIGHT, 20, 1, 6, 4))
	_modal_body.add_child(tab_bar)
	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 6)
	tab_bar.add_child(thb)

	var avail_cat_cnt: int = MarketSim.available_catalog(state, data).size()
	var tabs: Array = [
		"我的在售货架 (%d)" % (state.agencies.size() + state.own_products.size()),
		"待履约订单与招标 (%d)" % state.pending_orders.size(),
		"时代货架 · 代理签约 (%d)" % avail_cat_cnt
	]
	for i in range(tabs.size()):
		var tb: Button = Button.new()
		tb.text = String(tabs[i])
		ThemeFactory.style_pill_tab(tb, _market_tab == i, Color("#0F766E"))
		var idx: int = i
		tb.pressed.connect(func() -> void:
			_market_tab = idx
			refresh()
		)
		thb.add_child(tb)

	if _market_tab == 0:
		_render_my_shelf()
	elif _market_tab == 1:
		_render_orders_tab()
	else:
		_render_catalog_tab()


func _render_my_shelf() -> void:
	if state.agencies.is_empty() and state.own_products.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_SOFT)
		_modal_body.add_child(empty_c)
		var ev: VBoxContainer = VBoxContainer.new()
		ev.add_theme_constant_override("separation", 8)
		empty_c.add_child(ev)
		ev.add_child(UiWidgets.make_label("货架暂无在售商品", 16, ThemeFactory.COL_TEXT, true))
		ev.add_child(UiWidgets.make_label("建议先到【100 款时代货架签约大厅】签下 1–2 款热销产品（如金山文稿 1.0、微机百宝箱 PCT），立刻开启月度现金流！", 13, ThemeFactory.COL_MUTED))
		var go_b: Button = Button.new()
		go_b.text = "前往 100 款货架签约大厅 →"
		ThemeFactory.style_accent_button(go_b, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		go_b.pressed.connect(func() -> void:
			_market_tab = 2
			refresh()
		)
		ev.add_child(go_b)
		return

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_modal_body.add_child(grid)

	for op in state.own_products:
		var oid: int = int(op["id"])
		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN, ThemeFactory.COL_SURFACE)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		card.add_child(vb)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		vb.add_child(top)
		top.add_child(UiWidgets.make_product_thumb(int(op.get("category_id", 0)), 48, ThemeFactory.COL_GREEN_SOFT))
		var nl: Label = UiWidgets.make_label(String(op["name"]), 15, ThemeFactory.COL_TEXT, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nl)
		var is_hw_op: bool = String(op.get("kind", "software")) == "hardware"
		var is_obs: bool = bool(op.get("obsolete", false)) or int(op.get("age_months", 0)) >= 48
		if int(op["stock"]) <= 0:
			top.add_child(UiWidgets.make_badge("断货停售", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		elif is_obs:
			top.add_child(UiWidgets.make_badge("技术老化 · 建议换代", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		top.add_child(UiWidgets.make_badge("%s · %d分" % ["硬件自研" if is_hw_op else "软件自研", int(op["weighted_score"])], ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))

		var krow: HBoxContainer = HBoxContainer.new()
		krow.add_theme_constant_override("separation", 8)
		vb.add_child(krow)
		krow.add_child(UiWidgets.make_kpi_tile("零售价 / 成本", "¥%d / ¥%d" % [int(op["sell_price"]), int(op["unit_cost"])], ThemeFactory.COL_TEXT))
		krow.add_child(UiWidgets.make_kpi_tile("现货库存", "%d 套" % int(op["stock"]), ThemeFactory.COL_PRIMARY if int(op["stock"]) > 20 else ThemeFactory.COL_RED_DARK))
		krow.add_child(UiWidgets.make_kpi_tile("累计营收", ThemeFactory.fmt_compact_money(int(op["total_revenue"])), ThemeFactory.COL_GREEN_DARK))

		var comp_o: Dictionary = RivalAiSim.category_competition_info(state, int(op.get("category_id", 0)), int(op.get("weighted_score", 68)), int(op.get("sell_price", 1000)))
		var top_rn: String = String(comp_o.get("top_rival_name", ""))
		var sh_o: int = int(comp_o["share_pct"])
		var riv_sh_o: int = 0 if top_rn.is_empty() else clampi(int(round(float(100 - sh_o) * 0.52)), 8, 100 - sh_o)
		vb.add_child(UiWidgets.MarketShareBar.new(sh_o, riv_sh_o, top_rn))

		var brow: HBoxContainer = HBoxContainer.new()
		brow.add_theme_constant_override("separation", 6)
		vb.add_child(brow)
		if is_hw_op:
			var b_go_fac: Button = Button.new()
			b_go_fac.text = "去工厂排产 →" if EstateSim.total_factory_capacity(state) > 0 else "外协应急+60(+20%)"
			ThemeFactory.style_accent_button(b_go_fac, ThemeFactory.COL_TEAL if EstateSim.total_factory_capacity(state) > 0 else ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_TEAL.lightened(0.1))
			if EstateSim.total_factory_capacity(state) > 0:
				b_go_fac.pressed.connect(func() -> void: open_panel("factory"))
			else:
				b_go_fac.pressed.connect(func() -> void: _notify(OperationsSim.restock_own_product(state, oid, 60)))
			brow.add_child(b_go_fac)
		else:
			var b_add: Button = Button.new()
			b_add.text = "压盘补货 +80"
			ThemeFactory.style_accent_button(b_add, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			b_add.pressed.connect(func() -> void: _notify(OperationsSim.restock_own_product(state, oid, 80)))
			brow.add_child(b_add)
		var b_up: Button = Button.new()
		b_up.text = "涨价 +5%"
		b_up.pressed.connect(func() -> void: _notify(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 1.05)))))
		brow.add_child(b_up)
		var b_dn: Button = Button.new()
		b_dn.text = "降价 -5%"
		b_dn.pressed.connect(func() -> void: _notify(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 0.95)))))
		brow.add_child(b_dn)
		if is_obs:
			var b_ret_o: Button = Button.new()
			b_ret_o.text = "下架"
			ThemeFactory.style_ghost_button(b_ret_o, ThemeFactory.COL_RED_DARK)
			b_ret_o.pressed.connect(func() -> void: _notify(OperationsSim.retire_own_product(state, oid)))
			brow.add_child(b_ret_o)

		# 月度广宣档位切换（自然口碑 / 报刊广宣 / 央视大牌推广）
		var ad_row: HBoxContainer = HBoxContainer.new()
		ad_row.add_theme_constant_override("separation", 6)
		vb.add_child(ad_row)
		ad_row.add_child(UiWidgets.make_label("广宣：", 11, ThemeFactory.COL_MUTED, true))
		var cur_ad: int = int(op.get("ad_tier", 0))
		var ad_labels: Array = ["无广宣", "报刊¥4千(+18%)", "大牌¥1.2万(+36%)"]
		for ti in range(3):
			var ab: Button = Button.new()
			ab.text = String(ad_labels[ti])
			ab.custom_minimum_size = Vector2(0, 26)
			if cur_ad == ti:
				ThemeFactory.style_accent_button(ab, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 7)
			else:
				ThemeFactory.style_ghost_button(ab, ThemeFactory.COL_MUTED, 7)
			var ti_cap: int = ti
			ab.pressed.connect(func() -> void: _notify(MarketSim.set_product_ad_tier(state, "own:%d" % oid, ti_cap)))
			ad_row.add_child(ab)

	for ag in state.agencies:
		var pid: int = int(ag["pid"])
		var card2: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE)
		card2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card2)
		var vb2: VBoxContainer = VBoxContainer.new()
		vb2.add_theme_constant_override("separation", 8)
		card2.add_child(vb2)

		var top2: HBoxContainer = HBoxContainer.new()
		top2.add_theme_constant_override("separation", 10)
		vb2.add_child(top2)
		top2.add_child(UiWidgets.make_product_thumb(int(ag.get("category_id", 0)), 48, ThemeFactory.COL_PRIMARY_SOFT))
		var nl2: Label = UiWidgets.make_label(String(ag["name"]), 15, ThemeFactory.COL_TEXT, true)
		nl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top2.add_child(nl2)
		var ml: int = int(ag["months_left"])
		var is_ret_ag: bool = bool(ag.get("retired", false)) or state.turn_index >= int((data.catalog_by_pid.get(pid, {}) as Dictionary).get("retire_month", 9999))
		if int(ag["stock"]) <= 0:
			top2.add_child(UiWidgets.make_badge("断货停售", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		if is_ret_ag:
			top2.add_child(UiWidgets.make_badge("已停产 · 剩%d月清仓" % ml, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		else:
			top2.add_child(UiWidgets.make_badge("代理 · 剩%d月" % ml, ThemeFactory.COL_AMBER_SOFT if ml <= 3 else ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_AMBER_HOVER if ml <= 3 else ThemeFactory.COL_PRIMARY))

		var krow2: HBoxContainer = HBoxContainer.new()
		krow2.add_theme_constant_override("separation", 8)
		vb2.add_child(krow2)
		krow2.add_child(UiWidgets.make_kpi_tile("售价 / 进价", "¥%d / ¥%d" % [int(ag["sell_price"]), int(ag["cost_price"])], ThemeFactory.COL_TEXT))
		krow2.add_child(UiWidgets.make_kpi_tile("现货库存", "%d 台" % int(ag["stock"]), ThemeFactory.COL_PRIMARY if int(ag["stock"]) > 20 else ThemeFactory.COL_RED_DARK))
		krow2.add_child(UiWidgets.make_kpi_tile("累计营收", ThemeFactory.fmt_compact_money(int(ag["total_revenue"])), ThemeFactory.COL_GREEN_DARK))

		var comp_a: Dictionary = RivalAiSim.category_competition_info(state, int(ag.get("category_id", 0)), int(ag.get("quality", 50)) + 22, int(ag.get("sell_price", 600)))
		var top_rna: String = String(comp_a.get("top_rival_name", ""))
		var sh_a: int = int(comp_a["share_pct"])
		var riv_sh_a: int = 0 if top_rna.is_empty() else clampi(int(round(float(100 - sh_a) * 0.52)), 8, 100 - sh_a)
		vb2.add_child(UiWidgets.MarketShareBar.new(sh_a, riv_sh_a, top_rna))

		var brow2: HBoxContainer = HBoxContainer.new()
		brow2.add_theme_constant_override("separation", 8)
		vb2.add_child(brow2)
		if is_ret_ag:
			var b_clr: Button = Button.new()
			b_clr.text = "厂商已停产 · 售完自动清仓（剩 %d 台）" % int(ag["stock"])
			b_clr.disabled = true
			b_clr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_clr.add_theme_stylebox_override("disabled", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER, 9, 1, 10, 6))
			b_clr.add_theme_color_override("font_disabled_color", ThemeFactory.COL_AMBER_HOVER)
			brow2.add_child(b_clr)
		else:
			var b50: Button = Button.new()
			b50.text = "补货 +50 (94折)"
			ThemeFactory.style_accent_button(b50, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			b50.pressed.connect(func() -> void: _notify(MarketSim.restock_agency(state, pid, 50)))
			brow2.add_child(b50)
			var b100: Button = Button.new()
			b100.text = "补货 +100 (88折)"
			b100.pressed.connect(func() -> void: _notify(MarketSim.restock_agency(state, pid, 100)))
			brow2.add_child(b100)
			if ml <= 4:
				var br: Button = Button.new()
				br.text = "续约"
				ThemeFactory.style_accent_button(br, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
				br.pressed.connect(func() -> void: _notify(MarketSim.renew_agency(state, data, pid)))
				brow2.add_child(br)

		var ad_row2: HBoxContainer = HBoxContainer.new()
		ad_row2.add_theme_constant_override("separation", 6)
		vb2.add_child(ad_row2)
		ad_row2.add_child(UiWidgets.make_label("广宣：", 11, ThemeFactory.COL_MUTED, true))
		var cur_ad2: int = int(ag.get("ad_tier", 0))
		var ad_labels2: Array = ["无广宣", "报刊¥4千(+18%)", "大牌¥1.2万(+36%)"]
		for ti2 in range(3):
			var ab2: Button = Button.new()
			ab2.text = String(ad_labels2[ti2])
			ab2.custom_minimum_size = Vector2(0, 26)
			if cur_ad2 == ti2:
				ThemeFactory.style_accent_button(ab2, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 7)
			else:
				ThemeFactory.style_ghost_button(ab2, ThemeFactory.COL_MUTED, 7)
			var ti2_cap: int = ti2
			ab2.pressed.connect(func() -> void: _notify(MarketSim.set_product_ad_tier(state, "ag:%d" % pid, ti2_cap)))
			ad_row2.add_child(ab2)

	# 底部「卖场经营总览」暗金摘要条（消除商品较少时的下半屏空旷感）
	var tot_stock: int = 0
	var tot_ad_cost: int = 0
	var tot_rev_all: int = 0
	var ad_costs: Array = [0, 4000, 12000]
	for op_s in state.own_products:
		tot_stock += int(op_s.get("stock", 0))
		tot_rev_all += int(op_s.get("total_revenue", 0))
		tot_ad_cost += int(ad_costs[clampi(int(op_s.get("ad_tier", 0)), 0, 2)])
	for ag_s in state.agencies:
		tot_stock += int(ag_s.get("stock", 0))
		tot_rev_all += int(ag_s.get("total_revenue", 0))
		tot_ad_cost += int(ad_costs[clampi(int(ag_s.get("ad_tier", 0)), 0, 2)])
	var sum_p: PanelContainer = PanelContainer.new()
	sum_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#111E36"), ThemeFactory.COL_HUD_GOLD_BORDER, 12, 1, 16, 11, 5))
	_modal_body.add_child(sum_p)
	var sh_sum: HBoxContainer = HBoxContainer.new()
	sh_sum.add_theme_constant_override("separation", 18)
	sum_p.add_child(sh_sum)
	for sm in [
		{"t": "在售商品总数", "v": "%d 款（自研%d · 代理%d）" % [state.own_products.size() + state.agencies.size(), state.own_products.size(), state.agencies.size()], "c": Color("#F8FAFC")},
		{"t": "卖场总现货", "v": "%d 台/套" % tot_stock, "c": Color("#60A5FA")},
		{"t": "月广宣投入", "v": ThemeFactory.fmt_compact_money(tot_ad_cost), "c": ThemeFactory.COL_GOLD_LIGHT},
		{"t": "在售累计营收", "v": ThemeFactory.fmt_compact_money(tot_rev_all), "c": Color("#34D399")},
	]:
		var sv_m: VBoxContainer = VBoxContainer.new()
		sv_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv_m.add_theme_constant_override("separation", 2)
		sh_sum.add_child(sv_m)
		sv_m.add_child(UiWidgets.make_label(String(sm["t"]), 10, Color("#94A3B8"), true))
		sv_m.add_child(UiWidgets.make_label(String(sm["v"]), 14, sm["c"], true))


func _render_orders_tab() -> void:
	if state.pending_orders.is_empty():
		var c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		_modal_body.add_child(c)
		c.add_child(UiWidgets.make_label("当前暂无待履约大宗订单。保持在售货架并推进下一月，海淀高校与部委采购订单会自动送达！", 13, ThemeFactory.COL_MUTED))
		return
	for od in state.pending_orders:
		var oid: int = int(od["id"])
		var is_t: bool = String(od["kind"]) == "tender"
		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if is_t else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_AMBER_SOFT if is_t else ThemeFactory.COL_SURFACE)
		_modal_body.add_child(card)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		card.add_child(hb)

		var lv: VBoxContainer = VBoxContainer.new()
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lv.add_theme_constant_override("separation", 4)
		hb.add_child(lv)
		var th: HBoxContainer = HBoxContainer.new()
		th.add_theme_constant_override("separation", 8)
		lv.add_child(th)
		th.add_child(UiWidgets.make_badge("重点招标" if is_t else "机构大单", ThemeFactory.COL_AMBER if is_t else ThemeFactory.COL_PRIMARY, Color.WHITE))
		th.add_child(UiWidgets.make_label("%s · 采购【%s】" % [String(od["client_name"]), String(od["product_name"])], 15, ThemeFactory.COL_TEXT, true))
		var tot: int = int(od["qty"]) * int(od["unit_price"])
		var pv: Dictionary = MarketSim.order_fulfill_preview(state, od)
		var deficit: int = int(pv.get("deficit", 0))
		var stock_info: String = "现货充足 (%d/%d)" % [int(pv.get("stock", 0)), int(od["qty"])] if deficit == 0 else "缺口 %d 台（紧急补货成本 %s）" % [deficit, ThemeFactory.fmt_compact_money(int(pv.get("restock_cost", 0)))]
		lv.add_child(UiWidgets.make_label("需求 %d 台 · 单价 ¥%d · 总回款 %s · %s · 剩 %d 月" % [int(od["qty"]), int(od["unit_price"]), ThemeFactory.fmt_money(tot), stock_info, int(od["expires_in"])], 12, ThemeFactory.COL_TEXT_SUB))

		var b_go: Button = Button.new()
		if deficit <= 0:
			b_go.text = "立即交付回款 %s" % ThemeFactory.fmt_compact_money(tot)
			ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			b_go.pressed.connect(func() -> void: _notify(MarketSim.fulfill_order(state, oid), "cash"))
		else:
			b_go.text = "补齐%d并交付 (净赚%s)" % [deficit, ThemeFactory.fmt_compact_money(int(pv.get("net_gain", 0)))]
			ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			b_go.pressed.connect(func() -> void: _notify(MarketSim.restock_and_fulfill_order(state, oid), "cash"))
		b_go.custom_minimum_size = Vector2(204, 42)
		hb.add_child(b_go)


func _render_catalog_tab() -> void:
	var avail: Array = MarketSim.available_catalog(state, data)
	var upc: Dictionary = MarketSim.next_upcoming_product(state, data)
	var upc_str: String = " · 下款新品预告：%d年%02d月【%s】" % [int(upc["year"]), int(upc["month"]), String(upc["name"])] if not upc.is_empty() else " · 已解锁全部 43 年时代货架"
	_modal_body.add_child(UiWidgets.make_label("%s 当季开放 %d 款在售代理（按年份陆续释放，到达淘汰期自动停产下架）%s" % [state.date_string(), avail.size(), upc_str], 12, ThemeFactory.COL_MUTED, true))

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_modal_body.add_child(grid)

	for i in range(mini(24, avail.size())):
		var p: Dictionary = avail[i]
		var pid: int = int(p["pid"])
		var signed: bool = bool(p["is_signed"])
		var cat: Dictionary = data.categories_by_id.get(int(p["category_id"]), {})
		var st_arr: Array = p.get("stats", [20, 20, 20])
		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if signed else ThemeFactory.COL_BORDER, ThemeFactory.COL_GREEN_SOFT if signed else ThemeFactory.COL_SURFACE)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var outer_h: HBoxContainer = HBoxContainer.new()
		outer_h.add_theme_constant_override("separation", 12)
		card.add_child(outer_h)
		outer_h.add_child(UiWidgets.make_product_thumb(int(p["category_id"]), 62, ThemeFactory.COL_SURFACE_ALT))

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		outer_h.add_child(vb)

		var top: HBoxContainer = HBoxContainer.new()
		vb.add_child(top)
		var nl: Label = UiWidgets.make_label(String(p["name"]), 15, ThemeFactory.COL_TEXT, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nl)
		var short_cat: String = "磁盘存储" if int(p["category_id"]) == 6 else String(cat.get("name", "科技")).split("/")[0].split("(")[0]
		top.add_child(UiWidgets.make_badge(short_cat, ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))

		var rel_yr: int = int(p.get("release_year", 1984 + int(p.get("release_month", 0)) / 12))
		var m_ret: int = int(p.get("months_to_retire", maxi(1, int(p.get("retire_month", 48)) - state.turn_index)))
		var ret_txt: String = "即将淘汰 · 剩%d月" % m_ret if m_ret <= 6 else ("剩%d年%d月退市" % [m_ret / 12, m_ret % 12] if m_ret >= 12 else "剩%d月退市" % m_ret)
		var meta_h: HBoxContainer = HBoxContainer.new()
		meta_h.add_theme_constant_override("separation", 5)
		vb.add_child(meta_h)
		var ml_cat: Label = UiWidgets.make_label("%s · %d年 · %s" % [String(p["vendor"]), rel_yr, ret_txt], 11, ThemeFactory.COL_RED_DARK if m_ret <= 6 else ThemeFactory.COL_MUTED, m_ret <= 6)
		ml_cat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_h.add_child(ml_cat)
		meta_h.add_child(UiWidgets.make_badge("观%d" % int(st_arr[0]), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		meta_h.add_child(UiWidgets.make_badge("能%d" % int(st_arr[1]), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		meta_h.add_child(UiWidgets.make_badge("质%d" % int(st_arr[2]), Color("#F3E8FF"), ThemeFactory.COL_PURPLE))

		var bot: HBoxContainer = HBoxContainer.new()
		bot.add_theme_constant_override("separation", 6)
		vb.add_child(bot)
		var c_pr: int = int(p["cost_price"])
		var r_pr: int = int(p["retail_price"])
		var margin_u: int = maxi(0, r_pr - c_pr)
		var price_col: VBoxContainer = VBoxContainer.new()
		price_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		price_col.add_theme_constant_override("separation", 2)
		bot.add_child(price_col)
		var p_top: HBoxContainer = HBoxContainer.new()
		p_top.add_theme_constant_override("separation", 6)
		price_col.add_child(p_top)
		p_top.add_child(UiWidgets.make_label("进 ¥%d → 售 ¥%d" % [c_pr, r_pr], 12, ThemeFactory.COL_TEXT, true))
		p_top.add_child(UiWidgets.make_badge("毛利 +%s/台" % ThemeFactory.fmt_compact_money(margin_u), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		price_col.add_child(UiWidgets.make_label("代理签约费 %s" % ThemeFactory.fmt_compact_money(int(p["sign_fee"])), 11, ThemeFactory.COL_MUTED))
		var init_qty: int = 15 if state.cash < 45000 else 30
		var btn: Button = Button.new()
		btn.text = "已代理" if signed else "签约+首进%d台" % init_qty
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.disabled = signed
		_guide_pulse(btn, "sign_agency")
		if not signed:
			ThemeFactory.style_accent_button(btn, Color("#0F766E"), Color("#0D9488"))
			btn.pressed.connect(func() -> void: _notify(MarketSim.sign_agency(state, data, pid, init_qty)))
		bot.add_child(btn)


# ==============================================================================
# 3. 交互式三维权重研发工坊
# ==============================================================================
func _render_research_panel() -> void:
	var lab: Dictionary = TalentSim.room_power(state, "lab")
	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 12)
	_modal_body.add_child(krow)
	var labs: Array = EstateSim.sites_by_role(state, "lab")
	var max_rd: int = EstateSim.max_rd_projects(state)
	krow.add_child(UiWidgets.make_kpi_tile("研发中心据点", "%d 座独立中心" % labs.size() if not labs.is_empty() else "总部初创研发间", ThemeFactory.COL_TEAL if not labs.is_empty() else ThemeFactory.COL_MUTED))
	krow.add_child(UiWidgets.make_kpi_tile("研发团队 / 均分", "%d 人 · %.0f 分" % [int(lab["count"]), float(lab["avg_tech"])], ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("研发提速加成", "+%d%%" % int(round(EstateSim.total_rd_bonus(state) * 100.0)), ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("并行研发槽位", "%d / %d 项" % [state.active_projects.size(), max_rd], ThemeFactory.COL_PURPLE))

	for proj in state.active_projects:
		var pc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_SOFT)
		_modal_body.add_child(pc)
		var pv: VBoxContainer = VBoxContainer.new()
		pv.add_theme_constant_override("separation", 6)
		pc.add_child(pv)
		var th: HBoxContainer = HBoxContainer.new()
		pv.add_child(th)
		var pl: Label = UiWidgets.make_label("正在研发：%s（%s）" % [String(proj["name"]), String(proj["category_name"])], 15, ThemeFactory.COL_TEXT, true)
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(pl)
		th.add_child(UiWidgets.make_badge("%d%%" % int(round(float(proj["progress"]))), ThemeFactory.COL_PRIMARY, Color.WHITE))
		var pb: ProgressBar = ProgressBar.new()
		pb.value = float(proj["progress"])
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 12)
		pv.add_child(pb)

	# 交互式三维立项工坊
	var avail_cats: Array = OperationsSim.available_categories(state, data)
	var craft: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN, ThemeFactory.COL_SURFACE)
	_modal_body.add_child(craft)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	craft.add_child(cv)
	cv.add_child(UiWidgets.make_section_header("新产品立项工坊（当前年代已解锁 %d / %d 大软硬件赛道）" % [avail_cats.size(), data.categories.size()], "先选择赛道，再调配三项研发投入点数（总和固定 10 点），越贴近市场权重则上市品质越高"))

	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	cv.add_child(flow)

	for c in avail_cats:
		var cid: int = int(c["id"])
		var cb: Button = Button.new()
		cb.text = String(c["name"])
		if _rd_selected_cat == cid:
			ThemeFactory.style_accent_button(cb, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		else:
			ThemeFactory.style_ghost_button(cb, ThemeFactory.COL_PRIMARY)
		cb.pressed.connect(func() -> void:
			_rd_selected_cat = cid
			_rd_focus = [4, 3, 3]
			refresh()
		)
		flow.add_child(cb)

	var sel_cat: Dictionary = data.categories_by_id.get(_rd_selected_cat, avail_cats[0] if not avail_cats.is_empty() else {})
	if not sel_cat.is_empty():
		var dims: Array = sel_cat.get("dims", [])
		var stat_bar_row: HBoxContainer = HBoxContainer.new()
		stat_bar_row.add_theme_constant_override("separation", 10)
		cv.add_child(stat_bar_row)
		stat_bar_row.add_child(UiWidgets.make_product_thumb(int(sel_cat["id"]), 56, ThemeFactory.COL_PRIMARY_SOFT))
		stat_bar_row.add_child(UiWidgets.make_kpi_tile("立项预算", ThemeFactory.fmt_money(int(sel_cat["dev_cost"])), ThemeFactory.COL_AMBER_HOVER))
		stat_bar_row.add_child(UiWidgets.make_kpi_tile("预计周期", "%d 个月" % int(sel_cat["dev_months"]), ThemeFactory.COL_TEXT))
		stat_bar_row.add_child(UiWidgets.make_kpi_tile("基准定价", "¥%d" % int(sel_cat["base_unit_price"]), ThemeFactory.COL_GREEN_DARK))
		var mkt_ci: Dictionary = MarketSim.category_market_info(state, data, int(sel_cat["id"]))
		stat_bar_row.add_child(UiWidgets.make_kpi_tile("全国实时容量", "%d 套 · %s" % [int(mkt_ci["capacity"]), String(mkt_ci["badge"])], ThemeFactory.COL_PRIMARY))

		# 3 项可调研发侧重行 + 右侧实时三轴雷达图（商业级研发工坊视觉核心！）
		var dim_cols: Array = [ThemeFactory.COL_PRIMARY, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_PURPLE]
		var diff_sum: int = 0
		var radar_names: Array = []
		var radar_targets: Array = []
		var rd_split: HBoxContainer = HBoxContainer.new()
		rd_split.add_theme_constant_override("separation", 14)
		cv.add_child(rd_split)
		var sliders_v: VBoxContainer = VBoxContainer.new()
		sliders_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sliders_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sliders_v.add_theme_constant_override("separation", 5)
		rd_split.add_child(sliders_v)

		for i in range(mini(3, dims.size())):
			var d_it: Dictionary = dims[i]
			var mw: int = int(d_it["weight"])
			var my_f: int = int(_rd_focus[i])
			diff_sum += absi(my_f - mw)
			radar_names.append(String(d_it["name"]))
			radar_targets.append(mw)

			var dr: HBoxContainer = HBoxContainer.new()
			dr.add_theme_constant_override("separation", 10)
			sliders_v.add_child(dr)
			var dl: Label = UiWidgets.make_label("%s（市场权重 %d）" % [String(d_it["name"]), mw], 13, ThemeFactory.COL_TEXT, true)
			dl.custom_minimum_size = Vector2(182, 0)
			dr.add_child(dl)

			var b_m: Button = Button.new()
			b_m.text = "−"
			b_m.custom_minimum_size = Vector2(34, 28)
			b_m.add_theme_font_size_override("font_size", 16)
			b_m.add_theme_font_override("font", ThemeFactory.get_bold_font())
			b_m.add_theme_stylebox_override("normal", ThemeFactory.make_bevel_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 8, 2, 6, 2, 1))
			b_m.add_theme_stylebox_override("hover", ThemeFactory.make_bevel_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY, 8, 2, 6, 2, 2))
			b_m.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
			b_m.disabled = my_f <= 1
			var di: int = i
			b_m.pressed.connect(func() -> void: _adjust_focus(di, -1))
			dr.add_child(b_m)

			var bar: ProgressBar = ProgressBar.new()
			bar.max_value = 8.0
			bar.value = float(my_f)
			bar.show_percentage = false
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.custom_minimum_size = Vector2(0, 14)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(dim_cols[i], Color(0, 0, 0, 0), 6, 0, 0, 0))
			dr.add_child(bar)

			var b_p: Button = Button.new()
			b_p.text = "+"
			b_p.custom_minimum_size = Vector2(34, 28)
			b_p.add_theme_font_size_override("font_size", 16)
			b_p.add_theme_font_override("font", ThemeFactory.get_bold_font())
			b_p.add_theme_stylebox_override("normal", ThemeFactory.make_bevel_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 8, 2, 6, 2, 1))
			b_p.add_theme_stylebox_override("hover", ThemeFactory.make_bevel_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY, 8, 2, 6, 2, 2))
			b_p.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
			b_p.disabled = my_f >= 8
			b_p.pressed.connect(func() -> void: _adjust_focus(di, 1))
			dr.add_child(b_p)

			var vl: Label = UiWidgets.make_label("投入 %d / 10" % my_f, 12, dim_cols[i], true)
			vl.custom_minimum_size = Vector2(72, 0)
			dr.add_child(vl)

		var radar: UiWidgets.SpecRadarChart = UiWidgets.SpecRadarChart.new(radar_names, radar_targets, _rd_focus)
		rd_split.add_child(radar)

		var grade_s: String = "S 级 · 完美契合市场需求" if diff_sum == 0 else ("A 级 · 精准切入" if diff_sum <= 2 else "B 级 · 偏离主流卖点")
		var grade_c: Color = ThemeFactory.COL_GREEN_DARK if diff_sum <= 2 else ThemeFactory.COL_AMBER_HOVER
		var is_hw_sel: bool = String(sel_cat.get("kind", "software")) == "hardware"
		var kind_hint: String = "[硬件赛道 · 建议在工业基地建【工厂】低价量产]" if is_hw_sel else "[软件赛道 · 上市后可在【卖场】直接压盘分发]"
		cv.add_child(UiWidgets.make_label("%s  ·  当前三维投入预测：%s" % [kind_hint, grade_s], 12, grade_c, true))

		var launch_row: HBoxContainer = HBoxContainer.new()
		launch_row.add_theme_constant_override("separation", 12)
		cv.add_child(launch_row)
		_rd_name_edit = LineEdit.new()
		_rd_name_edit.text = _rd_name_draft
		_rd_name_edit.placeholder_text = "输入自定义新品名称（留空则自动按公司名+版本命名）"
		_rd_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rd_name_edit.text_changed.connect(func(nt: String) -> void: _rd_name_draft = nt)
		launch_row.add_child(_rd_name_edit)

		var go_btn: Button = UiWidgets.make_icon_button("立项启动研发（%s）" % ThemeFactory.fmt_money(int(sel_cat["dev_cost"])), "research", 210)
		ThemeFactory.style_accent_button(go_btn, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
		_guide_pulse(go_btn, "start_project")
		go_btn.pressed.connect(func() -> void:
			var nm: String = _rd_name_edit.text if _rd_name_edit != null else _rd_name_draft
			var res_rd: Dictionary = OperationsSim.start_project(state, data, int(sel_cat["id"]), nm, _rd_focus)
			if bool(res_rd.get("ok", false)):
				_rd_name_draft = ""
			_notify(res_rd)
		)
		launch_row.add_child(go_btn)

	var up_cats: Array = OperationsSim.upcoming_categories(state, data, 4)
	if not up_cats.is_empty():
		var up_parts: Array = []
		for uc in up_cats:
			up_parts.append("%d年%02d月 解锁【%s】" % [int(uc["unlock_year"]), int(uc["unlock_m"]), String(uc["name"]).split("/")[0]])
		var uc_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		_modal_body.add_child(uc_card)
		var ulbl: Label = UiWidgets.make_label("未来技术演进预告：" + "  ·  ".join(up_parts), 12, ThemeFactory.COL_MUTED)
		ulbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		uc_card.add_child(ulbl)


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
	var mkt_cands: Array = TalentSim.market_candidates(state, data)
	var leg_cands: Array = TalentSim.rival_legends(state, data)

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 12)
	_modal_body.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("团队规模", "%d / %d 工位" % [state.staff.size(), EstateSim.total_staff_capacity(state)], ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("月度总薪资", ThemeFactory.fmt_money(TalentSim.total_monthly_payroll(state)), ThemeFactory.COL_AMBER_HOVER))
	krow.add_child(UiWidgets.make_kpi_tile("研发室人数", "%d 人" % int(TalentSim.room_power(state, "lab")["count"]), ThemeFactory.COL_TEXT))
	krow.add_child(UiWidgets.make_kpi_tile("销售部人数", "%d 人" % int(TalentSim.room_power(state, "sales")["count"]), ThemeFactory.COL_GREEN_DARK))

	# 三分流页签（带统一圆角槽底，与卖场视觉同源）
	var tab_wrap: PanelContainer = PanelContainer.new()
	tab_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_BORDER_LIGHT, 20, 1, 6, 4))
	_modal_body.add_child(tab_wrap)
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	tab_wrap.add_child(tabs)
	var tab_defs: Array = [
		{"idx": 0, "lbl": "在职核心团队 (%d)" % state.staff.size()},
		{"idx": 1, "lbl": "海淀人才市场 · 直招 (%d)" % (state.generic_candidates.size() + mkt_cands.size())},
		{"idx": 2, "lbl": "友商名将录 · 挖角 (%d)" % leg_cands.size()},
	]
	for td in tab_defs:
		var tb: Button = Button.new()
		tb.text = String(td["lbl"])
		var tidx: int = int(td["idx"])
		ThemeFactory.style_pill_tab(tb, _talent_tab == tidx, Color("#6D28D9"))
		tb.pressed.connect(func() -> void:
			_talent_tab = tidx
			sfx_requested.emit("click")
			refresh()
		)
		tabs.add_child(tb)

	if _talent_tab == 0:
		_modal_body.add_child(UiWidgets.make_section_header("在职核心团队", "忠诚度低于 60 的高能人才容易被友商反挖，建议定期谈心或加薪；年满 62 岁将光荣退休"))
		if state.staff.is_empty():
			var e: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
			_modal_body.add_child(e)
			var eh: HBoxContainer = HBoxContainer.new()
			eh.add_theme_constant_override("separation", 12)
			e.add_child(eh)
			var el: Label = UiWidgets.make_label("当前尚未招募员工，请先前往【海淀人才市场】签下首批研发与销售骨干！", 13, ThemeFactory.COL_MUTED)
			el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			eh.add_child(el)
			var b_go_m: Button = Button.new()
			b_go_m.text = "前往海淀人才市场 →"
			ThemeFactory.style_accent_button(b_go_m, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			b_go_m.pressed.connect(func() -> void:
				_talent_tab = 1
				refresh()
			)
			eh.add_child(b_go_m)
		else:
			var g1: GridContainer = GridContainer.new()
			g1.columns = 2
			g1.add_theme_constant_override("h_separation", 12)
			g1.add_theme_constant_override("v_separation", 12)
			_modal_body.add_child(g1)
			for m in state.staff:
				g1.add_child(_build_talent_card(m, true))
	elif _talent_tab == 1:
		# 海淀人才市场：只放普通招聘会 + 非传奇自由专才（绝不出现传奇大佬！）
		if not state.generic_candidates.is_empty():
			_modal_body.add_child(UiWidgets.make_section_header("本月海淀人才招聘会（高忠诚 · 低月薪实用骨干）", "每月自动刷新 4 名高校应届与中关村实干老兵，性价比极高、绝不轻易跳槽"))
			var g_gen: GridContainer = GridContainer.new()
			g_gen.columns = 2
			g_gen.add_theme_constant_override("h_separation", 12)
			g_gen.add_theme_constant_override("v_separation", 10)
			_modal_body.add_child(g_gen)
			for gc in state.generic_candidates:
				g_gen.add_child(_build_talent_card(gc, false))

		if not mkt_cands.is_empty():
			_modal_body.add_child(UiWidgets.make_section_header("中关村在野专才（直接签约）", "具备较强实战经验的自由工程师与销售专才，支付 1 倍月薪即可直接入职"))
			var g_mk: GridContainer = GridContainer.new()
			g_mk.columns = 2
			g_mk.add_theme_constant_override("h_separation", 12)
			g_mk.add_theme_constant_override("v_separation", 10)
			_modal_body.add_child(g_mk)
			for i in range(mini(10, mkt_cands.size())):
				g_mk.add_child(_build_talent_card(mkt_cands[i], false))

		var tip_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		_modal_body.add_child(tip_c)
		var tip_h: HBoxContainer = HBoxContainer.new()
		tip_h.add_theme_constant_override("separation", 10)
		tip_c.add_child(tip_h)
		var tip_l: Label = UiWidgets.make_label("中关村传奇人物（如万润涛、柳志远、倪光华、王先、裘伯钧、雷君等）皆供职于各自科技公司，不在普通人才市场！", 12, ThemeFactory.COL_TEXT_SUB, true)
		tip_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip_h.add_child(tip_l)
		var b_go_l: Button = Button.new()
		b_go_l.text = "查看友商名将录 (%d) →" % leg_cands.size()
		ThemeFactory.style_accent_button(b_go_l, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		b_go_l.pressed.connect(func() -> void:
			_talent_tab = 2
			refresh()
		)
		tip_h.add_child(b_go_l)
	else:
		# 友商名将录：所有在职传奇人物（均标注各自所在真实公司 + 声望门槛 + 挖角掉好感）
		var up_tal: Dictionary = TalentSim.upcoming_talents_info(state, data)
		var up_cnt: int = int(up_tal.get("count", 0))
		var leg_sub: String = "声望 ≥ %d（或商战【猎头渗透】免门槛享 5 折）可付 8 倍月薪违约金挖角，挖走后与对方公司关系 −18%s" % [
			TalentSim.POACH_MIN_REP,
			" · 未来仍有 %d 位名将从 %d 年起陆续履新" % [up_cnt, int(up_tal.get("next_year", state.year + 1))] if up_cnt > 0 else ""
		]
		_modal_body.add_child(UiWidgets.make_section_header("中关村友商在职传奇名将录（共 %d 位现役）" % leg_cands.size(), leg_sub))
		if leg_cands.is_empty():
			var ec: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
			_modal_body.add_child(ec)
			ec.add_child(UiWidgets.make_label("当前年代所有已履新传奇名将均已为您效力！", 13, ThemeFactory.COL_MUTED))
		else:
			var g2: GridContainer = GridContainer.new()
			g2.columns = 2
			g2.add_theme_constant_override("h_separation", 12)
			g2.add_theme_constant_override("v_separation", 8)
			_modal_body.add_child(g2)
			for i in range(mini(16, leg_cands.size())):
				g2.add_child(_build_talent_card(leg_cands[i], false))


func _build_talent_card(m: Dictionary, is_hired: bool) -> PanelContainer:
	var tid: int = int(m["id"])
	var is_leg: bool = bool(m.get("legendary", false))
	var loy: int = int(m.get("loyalty", 75))
	var accent: Color = ThemeFactory.COL_RED if (is_hired and loy < 60) else (ThemeFactory.COL_AMBER if is_leg else ThemeFactory.COL_PRIMARY)
	var card: PanelContainer = UiWidgets.make_card(accent, ThemeFactory.COL_RED_SOFT if (is_hired and loy < 60) else ThemeFactory.COL_SURFACE)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)

	# 高清人物商业肖像头像（50×50 圆角，确保 768p 首屏 4 张卡按钮 100% 露出）
	var av: PanelContainer = UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(m), 50, accent, 12)
	top.add_child(av)

	var nb: VBoxContainer = VBoxContainer.new()
	nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nb)
	nb.add_child(UiWidgets.make_label("%s（%d岁）" % [String(m["name"]), int(m.get("age", 28))], 15, ThemeFactory.COL_TEXT, true))
	var emp_nm: String = String(m.get("employer_name", ""))
	var emp_tl: String = String(m.get("employer_title", "核心高管"))
	var sub_txt: String = String(TalentSim.ROOM_LABELS.get(String(m.get("room", "lab")), "研发室")) if is_hired else (
		"招聘会直招 · 高忠诚" if bool(m.get("is_generic", false)) else (
			"在野专才 · 可直招" if bool(m.get("free_agent", true)) else "现任：%s · %s" % [emp_nm if not emp_nm.is_empty() else "中关村友商", emp_tl]
		)
	)
	nb.add_child(UiWidgets.make_label("%s · 月薪 ¥%d" % [sub_txt, int(m.get("monthly_salary", 600))], 12, ThemeFactory.COL_RED_DARK if (not is_hired and not bool(m.get("free_agent", true))) else ThemeFactory.COL_MUTED, not is_hired and not bool(m.get("free_agent", true))))
	nb.add_child(UiWidgets.make_label(NpcEventSim.personality_tag(m), 11, ThemeFactory.COL_PRIMARY if not is_leg else ThemeFactory.COL_AMBER_HOVER, true))

	if is_leg:
		if not is_hired and bool(m.get("poach_discounted", false)):
			top.add_child(UiWidgets.make_badge("5折渗透", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		elif not is_hired and not emp_nm.is_empty():
			top.add_child(UiWidgets.make_badge("友商名将", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		else:
			top.add_child(UiWidgets.make_badge("传奇名将", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))

	vb.add_child(UiWidgets.make_stat_bar("技术研发", int(m.get("tech_skill", 70)), 100, ThemeFactory.COL_PRIMARY))
	vb.add_child(UiWidgets.make_stat_bar("商务营销", int(m.get("biz_skill", 70)), 100, ThemeFactory.COL_GREEN_DARK))
	vb.add_child(UiWidgets.make_stat_bar("团队忠诚", loy, 100, ThemeFactory.COL_RED if loy < 60 else ThemeFactory.COL_PURPLE))

	var brow: HBoxContainer = HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	vb.add_child(brow)
	if is_hired:
		var b_chat: Button = Button.new()
		b_chat.text = "交谈互动"
		ThemeFactory.style_accent_button(b_chat, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		b_chat.pressed.connect(func() -> void: open_panel("staff_chat", tid))
		brow.add_child(b_chat)
		var raised_now: bool = int(m.get("last_raise_turn", -99)) == state.turn_index
		var b_r: Button = Button.new()
		b_r.text = "本月已调薪" if raised_now else "加薪 (+14忠)"
		b_r.disabled = raised_now
		ThemeFactory.style_accent_button(b_r, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		b_r.pressed.connect(func() -> void: _notify(TalentSim.raise_salary(state, tid, 0.2)))
		brow.add_child(b_r)
		var nxt_r: String = "sales" if String(m.get("room", "lab")) == "lab" else "lab"
		var moved_now: bool = int(m.get("last_reassign_turn", -99)) == state.turn_index
		var b_m: Button = Button.new()
		b_m.text = "本月已调岗" if moved_now else ("调往" + String(TalentSim.ROOM_LABELS[nxt_r]))
		b_m.disabled = moved_now
		b_m.pressed.connect(func() -> void: _notify(TalentSim.reassign_room(state, tid, nxt_r)))
		brow.add_child(b_m)
	else:
		var is_gen: bool = bool(m.get("is_generic", false))
		var is_free: bool = bool(m.get("free_agent", true))
		var fee: int = int(m.get("monthly_salary", 600)) if (is_free or is_gen) else int(m.get("poach_fee", 4800))
		var min_r: int = int(m.get("min_rep", 0))
		var rep_locked: bool = (not is_free and not is_gen and state.reputation < min_r)
		var verb_s: String = "招入" if (is_free or is_gen) else "挖入"
		if rep_locked:
			var lock_b: Button = Button.new()
			lock_b.text = "声望 %d/%d 解锁挖角 · 或先【猎头渗透】" % [state.reputation, min_r]
			lock_b.disabled = true
			lock_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lock_b.custom_minimum_size = Vector2(0, 30)
			lock_b.add_theme_stylebox_override("disabled", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER, 9, 1, 10, 4))
			lock_b.add_theme_color_override("font_disabled_color", ThemeFactory.COL_AMBER_HOVER)
			brow.add_child(lock_b)
		else:
			var b_lab: Button = Button.new()
			b_lab.text = "%s研发 (%s)" % [verb_s, ThemeFactory.fmt_compact_money(fee)]
			b_lab.custom_minimum_size = Vector2(0, 30)
			ThemeFactory.style_accent_button(b_lab, ThemeFactory.COL_AMBER_HOVER if not is_free else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_AMBER if not is_free else ThemeFactory.COL_PRIMARY_HOVER)
			b_lab.pressed.connect(func() -> void: _notify(NpcEventSim.hire_generic_candidate(state, tid, "lab") if is_gen else TalentSim.hire_talent(state, data, tid, "lab")))
			_guide_pulse(b_lab, "hire_lab")
			brow.add_child(b_lab)
			var b_sal: Button = Button.new()
			b_sal.text = "%s销售" % verb_s
			b_sal.custom_minimum_size = Vector2(0, 30)
			ThemeFactory.style_accent_button(b_sal, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			b_sal.pressed.connect(func() -> void: _notify(NpcEventSim.hire_generic_candidate(state, tid, "sales") if is_gen else TalentSim.hire_talent(state, data, tid, "sales")))
			brow.add_child(b_sal)
	return card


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
	krow.add_child(UiWidgets.make_kpi_tile("可用现金", ThemeFactory.fmt_money(state.cash), ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("公司净资产", ThemeFactory.fmt_money(state.net_worth(data)), ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("中关村财富排名", "第 %d / %d 名" % [my_rank, tot_co], ThemeFactory.COL_AMBER_HOVER if my_rank <= 3 else ThemeFactory.COL_PURPLE))
	krow.add_child(UiWidgets.make_kpi_tile("剩余负债 / 峰会荣誉", ThemeFactory.fmt_money(state.debt) if state.debt > 0 else "无债 · 获 %d 届大奖" % state.annual_awards.size(), ThemeFactory.COL_RED_DARK if state.debt > 0 else ThemeFactory.COL_GREEN_DARK))

	if state.debt > 0:
		var dcard: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
		_modal_body.add_child(dcard)
		var dhb: HBoxContainer = HBoxContainer.new()
		dhb.add_theme_constant_override("separation", 10)
		dcard.add_child(dhb)
		var dl: Label = UiWidgets.make_label("当前月利率 %.2f%%，每月利息支出 %s，提前清债可获声望 +5！" % [state.debt_monthly_rate * 100.0, ThemeFactory.fmt_money(int(round(float(state.debt) * state.debt_monthly_rate)))], 13, ThemeFactory.COL_RED_DARK, true)
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dhb.add_child(dl)
		var repay_opts: Array = []
		for cand_amt in [10000, 50000]:
			if cand_amt < state.debt:
				repay_opts.append({"amt": cand_amt, "label": "还款 %s" % ThemeFactory.fmt_compact_money(cand_amt)})
		repay_opts.append({"amt": state.debt, "label": "全额清债 (%s)" % ThemeFactory.fmt_compact_money(state.debt)})
		for ro in repay_opts:
			var rb: Button = Button.new()
			rb.text = String(ro["label"])
			ThemeFactory.style_accent_button(rb, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED)
			var pv: int = int(ro["amt"])
			rb.pressed.connect(func() -> void: _notify(TurnEngine.repay_debt(state, pv)))
			dhb.add_child(rb)

	_modal_body.add_child(UiWidgets.make_section_header("近 12 个月经营现金流趋势图", "绿色柱 = 月度营收 · 浅红柱 = 固定支出 · 蓝色折线 = 净变动"))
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
		var goal_specs: Array = [
			{"t": "最佳自研科技奖", "req": "自研产品 ≥ 75 分", "cur": "最高 %d/75" % best_own_sc, "ok": best_own_sc >= 75},
			{"t": "中关村最佳雇主奖", "req": "团队 ≥ 3 人且均忠 ≥ 80", "cur": "%d/3人 · 均忠%d" % [state.staff.size(), avg_loy_r], "ok": state.staff.size() >= 3 and avg_loy_r >= 80},
			{"t": "商业领航者大奖", "req": "年末净资产冲进全村前 3", "cur": "全村第 %d 名" % my_rank, "ok": my_rank <= 3},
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

	# 10 级创业里程碑与名人堂快捷入口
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

	if not state.history.is_empty():
		var start_i: int = maxi(0, state.history.size() - 6)
		for i in range(state.history.size() - 1, start_i - 1, -1):
			var rec: Dictionary = state.history[i]
			var net_v: int = int(rec["net_delta"])
			var rc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if net_v >= 0 else ThemeFactory.COL_RED, ThemeFactory.COL_SURFACE_ALT)
			_modal_body.add_child(rc)
			var rh: HBoxContainer = HBoxContainer.new()
			rc.add_child(rh)
			var d_l: Label = UiWidgets.make_label(String(rec["date"]), 13, ThemeFactory.COL_TEXT, true)
			d_l.custom_minimum_size = Vector2(96, 0)
			rh.add_child(d_l)
			var mid: Label = UiWidgets.make_label("营收 %s（%d台）   |   工资+房租+利息 -%s" % [ThemeFactory.fmt_money(int(rec["revenue"])), int(rec["units"]), ThemeFactory.fmt_money(int(rec["fixed_cost"]))], 12, ThemeFactory.COL_TEXT_SUB)
			mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rh.add_child(mid)
			rh.add_child(UiWidgets.make_label("%s%s" % ["+" if net_v >= 0 else "", ThemeFactory.fmt_money(net_v)], 14, ThemeFactory.COL_GREEN_DARK if net_v >= 0 else ThemeFactory.COL_RED_DARK, true))
