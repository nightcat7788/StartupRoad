class_name OfficeInteriorView
extends Control

signal zone_clicked(zone_id: String)
signal staff_clicked(talent_id: int)

const SIDEBAR_W: float = 412.0
const SIDEBAR_MARGIN: float = 14.0

var data: DataLoader = null
var state: GameState = null

var _zone_rects: Dictionary = {}
var _staff_rects: Dictionary = {}
var _hovered_zone: String = ""
var _hovered_staff_id: int = -1
var _anim_t: float = 0.0
var _floaters: Array = []

var _sidebar: PanelContainer = null
var _sb_title: Label = null
var _sb_sub: Label = null
var _sb_body: VBoxContainer = null

static var _circle_portrait_cache: Dictionary = {}


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_executive_sidebar()


func _build_executive_sidebar() -> void:
	# 方案 A 右侧固定商业级暖白「总部中枢」行政面板（与 9.9 分模态窗同源视觉体系）
	_sidebar = PanelContainer.new()
	_sidebar.anchor_left = 1.0
	_sidebar.anchor_right = 1.0
	_sidebar.anchor_top = 0.0
	_sidebar.anchor_bottom = 1.0
	_sidebar.offset_left = -(SIDEBAR_W + SIDEBAR_MARGIN)
	_sidebar.offset_right = -SIDEBAR_MARGIN
	_sidebar.offset_top = 74.0
	_sidebar.offset_bottom = -86.0
	_sidebar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_MODAL_CANVAS, ThemeFactory.COL_HUD_GOLD_BORDER, 16, 1, 0, 0, 20))
	add_child(_sidebar)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 0)
	_sidebar.add_child(root_vb)

	# 顶部深海蓝金行政抬头带
	var hdr_p: PanelContainer = PanelContainer.new()
	var hsb: StyleBoxFlat = StyleBoxFlat.new()
	hsb.bg_color = Color("#111E36")
	hsb.border_color = ThemeFactory.COL_GOLD
	hsb.border_width_bottom = 2
	hsb.corner_radius_top_left = 15
	hsb.corner_radius_top_right = 15
	hsb.content_margin_left = 16
	hsb.content_margin_right = 16
	hsb.content_margin_top = 11
	hsb.content_margin_bottom = 11
	hdr_p.add_theme_stylebox_override("panel", hsb)
	root_vb.add_child(hdr_p)

	var hdr_h: HBoxContainer = HBoxContainer.new()
	hdr_h.add_theme_constant_override("separation", 10)
	hdr_p.add_child(hdr_h)

	var ic_wrap: PanelContainer = PanelContainer.new()
	ic_wrap.custom_minimum_size = Vector2(36, 36)
	ic_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.85, 0.61, 0.17, 0.22), ThemeFactory.COL_GOLD, 10, 1, 8, 8))
	hdr_h.add_child(ic_wrap)
	var ic_tr: TextureRect = TextureRect.new()
	ic_tr.texture = ThemeFactory.get_icon("dashboard")
	ic_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic_tr.custom_minimum_size = Vector2(18, 18)
	ic_tr.modulate = ThemeFactory.COL_GOLD_LIGHT
	ic_wrap.add_child(ic_tr)

	var tvb: VBoxContainer = VBoxContainer.new()
	tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tvb.add_theme_constant_override("separation", 1)
	hdr_h.add_child(tvb)
	_sb_title = UiWidgets.make_label("华德科技公司 · 总部中枢", 15, Color("#F8FAFC"), true)
	tvb.add_child(_sb_title)
	_sb_sub = UiWidgets.make_label("Lv.1 创业起步间 · 净资产 ¥10万", 11, ThemeFactory.COL_GOLD_LIGHT)
	tvb.add_child(_sb_sub)

	# 中部可滚动暖白内容区
	var body_m: MarginContainer = MarginContainer.new()
	body_m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_m.add_theme_constant_override("margin_left", 12)
	body_m.add_theme_constant_override("margin_right", 10)
	body_m.add_theme_constant_override("margin_top", 10)
	body_m.add_theme_constant_override("margin_bottom", 8)
	root_vb.add_child(body_m)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_m.add_child(scroll)

	_sb_body = VBoxContainer.new()
	_sb_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_sb_body)

	# 底部固定双主操作栏（常驻不随滚动消失）
	var foot_p: PanelContainer = PanelContainer.new()
	var fsb: StyleBoxFlat = StyleBoxFlat.new()
	fsb.bg_color = Color("#ECE6D9")
	fsb.border_color = ThemeFactory.COL_CARD_BORDER
	fsb.border_width_top = 1
	fsb.corner_radius_bottom_left = 15
	fsb.corner_radius_bottom_right = 15
	fsb.content_margin_left = 12
	fsb.content_margin_right = 12
	fsb.content_margin_top = 9
	fsb.content_margin_bottom = 10
	foot_p.add_theme_stylebox_override("panel", fsb)
	root_vb.add_child(foot_p)

	var foot_h: HBoxContainer = HBoxContainer.new()
	foot_h.add_theme_constant_override("separation", 8)
	foot_p.add_child(foot_h)

	var b_hire: Button = UiWidgets.make_icon_button("招贤纳士", "talent")
	b_hire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_hire.custom_minimum_size = Vector2(0, 38)
	b_hire.add_theme_font_size_override("font_size", 13)
	b_hire.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_accent_button(b_hire, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 10)
	b_hire.pressed.connect(func() -> void: zone_clicked.emit("mgmt"))
	foot_h.add_child(b_hire)

	var b_exp: Button = UiWidgets.make_icon_button("总部扩建 / 地产", "estate")
	b_exp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_exp.custom_minimum_size = Vector2(0, 38)
	b_exp.add_theme_font_size_override("font_size", 13)
	b_exp.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_accent_button(b_exp, Color("#D97706"), Color("#F59E0B"), Color.WHITE, 10)
	b_exp.pressed.connect(func() -> void: zone_clicked.emit("estate"))
	foot_h.add_child(b_exp)


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	refresh_drawer()
	queue_redraw()


func refresh_drawer() -> void:
	if _sb_body == null or state == null or data == null:
		return
	var tier: int = clampi(state.office_tier, 1, 3)
	var nw: int = state.net_worth(data)
	_sb_title.text = "%s · 总部中枢" % state.company_name
	_sb_sub.text = "Lv.%d %s  ·  估值 %s" % [tier, _tier_name(tier), ThemeFactory.fmt_compact_money(nw)]

	for ch in _sb_body.get_children():
		ch.queue_free()

	# 1. 总部成长进度与经营脉搏卡
	var hq_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE)
	_sb_body.add_child(hq_card)
	var hqv: VBoxContainer = VBoxContainer.new()
	hqv.add_theme_constant_override("separation", 6)
	hq_card.add_child(hqv)

	var hq_top: HBoxContainer = HBoxContainer.new()
	hqv.add_child(hq_top)
	var hq_l: Label = UiWidgets.make_label("Lv.%d %s" % [tier, _tier_name(tier)], 14, ThemeFactory.COL_TEXT, true)
	hq_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hq_top.add_child(hq_l)
	var next_tag: String = "升 Lv.2 写字楼" if tier == 1 else ("升 Lv.3 旗舰总部" if tier == 2 else "★ 顶级标杆")
	hq_top.add_child(UiWidgets.make_badge(next_tag, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))

	var prog_f: float = 1.0
	var goal_s: String = "已建成中关村顶级旗舰云端总部，享最高声望光环"
	if tier == 1:
		prog_f = clampf(maxf(float(state.owned_sites.size()) / 2.0, maxf(float(state.staff.size()) / 5.0, float(maxi(0, state.cash)) / 300000.0)), 0.08, 0.99)
		goal_s = "升级条件：据点 %d/2 或 团队 %d/5 或 现金 %s/30万" % [state.owned_sites.size(), state.staff.size(), ThemeFactory.fmt_compact_money(state.cash)]
	elif tier == 2:
		prog_f = clampf(maxf(float(state.owned_sites.size()) / 3.0, float(maxi(0, state.cash)) / 1000000.0), 0.12, 0.99)
		goal_s = "升级条件：买断整栋大楼 或 据点 %d/3 或 现金 100万" % state.owned_sites.size()

	var pb: ProgressBar = ProgressBar.new()
	pb.max_value = 100.0
	pb.value = prog_f * 100.0
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 7)
	pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 4, 0, 0, 0))
	hqv.add_child(pb)
	hqv.add_child(UiWidgets.make_label(goal_s, 11, ThemeFactory.COL_MUTED))

	# 紧凑三列财务与团队脉搏条
	var pulse_p: PanelContainer = PanelContainer.new()
	pulse_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_MODAL_CANVAS, ThemeFactory.COL_CARD_BORDER, 9, 1, 8, 6))
	hqv.add_child(pulse_p)
	var phb: HBoxContainer = HBoxContainer.new()
	phb.add_theme_constant_override("separation", 6)
	pulse_p.add_child(phb)
	for pm in [
		{"t": "工位占用", "v": "%d / %d" % [state.staff.size(), EstateSim.total_staff_capacity(state)], "c": ThemeFactory.COL_TEXT},
		{"t": "月薪支出", "v": ThemeFactory.fmt_compact_money(TalentSim.total_monthly_payroll(state)), "c": ThemeFactory.COL_RED_DARK},
		{"t": "全员均忠诚", "v": "%d 分" % _avg_loyalty(), "c": ThemeFactory.COL_GREEN_DARK},
	]:
		var pv: VBoxContainer = VBoxContainer.new()
		pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_theme_constant_override("separation", 1)
		phb.add_child(pv)
		pv.add_child(UiWidgets.make_label(String(pm["t"]), 10, ThemeFactory.COL_MUTED, true))
		pv.add_child(UiWidgets.make_label(String(pm["v"]), 13, pm["c"], true))

	# 2. 2×2 部门实况快捷总控卡片（点击直达对应中心）
	var rd_open: bool = ProgressionSim.is_unlocked(state, "research")
	var shelf: Array = _collect_shelf()
	var zero_cnt: int = 0
	for s_it in shelf:
		if int(s_it["stock"]) <= 0:
			zero_cnt += 1
	var lab_p: Dictionary = TalentSim.room_power(state, "lab")
	var sal_p: Dictionary = TalentSim.room_power(state, "sales")
	var f_cap: int = EstateSim.total_factory_capacity(state)

	var rd_val: String = "待筹建" if not rd_open else ("%d 项在研" % state.active_projects.size() if not state.active_projects.is_empty() else "可立项")
	var rd_sub: String = "招研发或4月开启" if not rd_open else (("%s (%d%%)" % [_clip_to_width(ThemeFactory.get_cjk_font(), String(state.active_projects[0]["name"]), 118.0, 11), int(round(float(state.active_projects[0].get("progress", 0))))]) if not state.active_projects.is_empty() else "%d 工程师 · 均技%.0f" % [int(lab_p["count"]), float(lab_p["avg_tech"])])
	var mkt_val: String = "缺货 %d 款!" % zero_cnt if zero_cnt > 0 else "在售 %d 款" % shelf.size()
	var mkt_sub: String = "待签大单 %d · %d销售" % [state.pending_orders.size(), int(sal_p["count"])]
	var fac_val: String = "%d 台/月" % f_cap if f_cap > 0 else "未建厂"
	var fac_sub: String = "硬件直降-%d%%" % int(round((1.0 - EstateSim.hardware_cost_multiplier(state)) * 100.0)) if f_cap > 0 else "1986起可建厂代工"

	var dept_grid: GridContainer = GridContainer.new()
	dept_grid.columns = 2
	dept_grid.add_theme_constant_override("h_separation", 8)
	dept_grid.add_theme_constant_override("v_separation", 8)
	_sb_body.add_child(dept_grid)

	var dept_specs: Array = [
		{"title": "研发中心", "val": rd_val, "sub": rd_sub, "col": ThemeFactory.COL_PRIMARY if rd_open else ThemeFactory.COL_MUTED, "zone": "lab"},
		{"title": "销售卖场", "val": mkt_val, "sub": mkt_sub, "col": ThemeFactory.COL_RED_DARK if zero_cnt > 0 else ThemeFactory.COL_GREEN_DARK, "zone": "sales"},
		{"title": "总裁财务", "val": "声望 %d" % state.reputation, "sub": "名下 %d 处物业/空地" % state.owned_sites.size(), "col": ThemeFactory.COL_AMBER_HOVER, "zone": "boss"},
		{"title": "生产工厂", "val": fac_val, "sub": fac_sub, "col": ThemeFactory.COL_TEAL, "zone": "factory_or_map"},
	]
	for ds in dept_specs:
		var dc: PanelContainer = PanelContainer.new()
		dc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		dc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_CARD_BORDER, 11, 1, 10, 8, 3))
		var target_z: String = String(ds["zone"])
		dc.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				zone_clicked.emit(target_z)
		)
		dept_grid.add_child(dc)
		var dv: VBoxContainer = VBoxContainer.new()
		dv.add_theme_constant_override("separation", 3)
		dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dc.add_child(dv)
		var dbar_h: HBoxContainer = HBoxContainer.new()
		dbar_h.add_theme_constant_override("separation", 5)
		dbar_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dv.add_child(dbar_h)
		var stripe: ColorRect = ColorRect.new()
		stripe.color = ds["col"]
		stripe.custom_minimum_size = Vector2(14, 3)
		stripe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dbar_h.add_child(stripe)
		var dtl: Label = UiWidgets.make_label(String(ds["title"]), 11, ThemeFactory.COL_MUTED, true)
		dtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dbar_h.add_child(dtl)
		var arr_l: Label = UiWidgets.make_label("→", 11, ds["col"], true)
		arr_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dbar_h.add_child(arr_l)
		var dvl: Label = UiWidgets.make_label(String(ds["val"]), 15, ds["col"], true)
		dvl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dv.add_child(dvl)
		var dsl: Label = UiWidgets.make_label(String(ds["sub"]), 10, ThemeFactory.COL_MUTED)
		dsl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dv.add_child(dsl)

	# 3. 在职核心团队花名册（清晰肖像 + 忠诚度条 + 一键交谈）
	var r_hdr: HBoxContainer = HBoxContainer.new()
	_sb_body.add_child(r_hdr)
	var r_lbl: Label = UiWidgets.make_label("在职核心团队（%d 人）" % state.staff.size(), 13, ThemeFactory.COL_TEXT, true)
	r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_hdr.add_child(r_lbl)
	r_hdr.add_child(UiWidgets.make_label("点击头像或按钮直接交谈", 11, ThemeFactory.COL_MUTED))

	if state.staff.is_empty():
		var emp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
		_sb_body.add_child(emp)
		emp.add_child(UiWidgets.make_label("暂未招募骨干员工，点击下方「招贤纳士」组建创业团队！", 12, ThemeFactory.COL_MUTED))
	else:
		for m in state.staff:
			var tid: int = int(m.get("id", 0))
			var loy: int = clampi(int(m.get("loyalty", 80)), 0, 100)
			var aff: int = clampi(int(m.get("affection", 40)), 0, 100)
			var r_key: String = String(m.get("room", "lab"))
			var r_col: Color = _room_accent(r_key)
			var scard: PanelContainer = UiWidgets.make_card(r_col, ThemeFactory.COL_SURFACE)
			_sb_body.add_child(scard)
			var shb: HBoxContainer = HBoxContainer.new()
			shb.add_theme_constant_override("separation", 9)
			scard.add_child(shb)

			var av_tr: TextureRect = TextureRect.new()
			av_tr.texture = _get_circle_portrait(ThemeFactory.get_staff_portrait(m))
			av_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			av_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			av_tr.custom_minimum_size = Vector2(40, 40)
			av_tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			shb.add_child(av_tr)

			var svb: VBoxContainer = VBoxContainer.new()
			svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			svb.add_theme_constant_override("separation", 3)
			shb.add_child(svb)

			var name_r: HBoxContainer = HBoxContainer.new()
			name_r.add_theme_constant_override("separation", 5)
			svb.add_child(name_r)
			var star_s: String = " ★" if aff >= 80 else ""
			name_r.add_child(UiWidgets.make_label("%s%s" % [String(m.get("name", "")), star_s], 13, ThemeFactory.COL_TEXT, true))
			name_r.add_child(UiWidgets.make_badge(String(TalentSim.ROOM_LABELS.get(r_key, "研发")), r_col.lightened(0.86), r_col.darkened(0.18)))

			var meta_l: Label = UiWidgets.make_label("技%d · 商%d · 忠诚%d · 默契%d/80" % [
				int(m.get("tech_skill", 60)), int(m.get("biz_skill", 60)), loy, aff
			], 10, ThemeFactory.COL_MUTED)
			svb.add_child(meta_l)

			var loy_pb: ProgressBar = ProgressBar.new()
			loy_pb.max_value = 100.0
			loy_pb.value = float(loy)
			loy_pb.show_percentage = false
			loy_pb.custom_minimum_size = Vector2(0, 5)
			var l_col: Color = ThemeFactory.COL_GREEN_DARK if loy >= 75 else (ThemeFactory.COL_AMBER_HOVER if loy >= 55 else ThemeFactory.COL_RED_DARK)
			loy_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(l_col, Color(0, 0, 0, 0), 3, 0, 0, 0))
			svb.add_child(loy_pb)

			var b_chat: Button = Button.new()
			b_chat.text = "交谈"
			b_chat.custom_minimum_size = Vector2(54, 30)
			b_chat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b_chat.add_theme_font_size_override("font_size", 12)
			ThemeFactory.style_accent_button(b_chat, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
			UiWidgets.attach_button_juice(b_chat)
			b_chat.pressed.connect(func() -> void: staff_clicked.emit(tid))
			shb.add_child(b_chat)


func clear_floaters() -> void:
	_floaters.clear()
	queue_redraw()


func spawn_turn_floaters(events: Array) -> void:
	_floaters.clear()
	var idx: int = 0
	for ev in events:
		var t: String = String(ev.get("type", ""))
		var room: String = String(ev.get("room", "boss"))
		var anchor: Vector2 = _zone_center(room)
		if t == "store_sales":
			_floaters.append({"pos": anchor + Vector2(0, -24), "text": "+%s 门店回款" % ThemeFactory.fmt_money(int(ev.get("amount", 0))), "color": Color("#34D399"), "age": 0.0, "ttl": 2.2})
		elif t == "research_completed":
			_floaters.append({"pos": anchor + Vector2(0, -30), "text": "自研上市 · %s" % String(ev.get("title", "")), "color": Color("#60A5FA"), "age": 0.0, "ttl": 2.6})
		elif t == "research_progress":
			_floaters.append({"pos": anchor + Vector2(0, -14 - idx * 30), "text": String(ev.get("text", "研发推进")), "color": Color("#A78BFA"), "age": 0.0, "ttl": 2.0})
			idx += 1
		elif t == "fixed_expense":
			var amt: int = int(ev.get("amount", 0))
			if amt < 0:
				_floaters.append({"pos": _zone_center("boss") + Vector2(0, -16), "text": "%s 固定支出" % ThemeFactory.fmt_money(amt), "color": Color("#F87171"), "age": 0.0, "ttl": 2.0})
		elif t == "staff_left":
			_floaters.append({"pos": _zone_center("mgmt") + Vector2(0, -24), "text": String(ev.get("title", "人才流失")), "color": Color("#F87171"), "age": 0.0, "ttl": 2.6})


func _zone_center(room_key: String) -> Vector2:
	var k: String = "boss" if room_key == "finance" else room_key
	if _zone_rects.has(k):
		return (_zone_rects[k] as Rect2).get_center()
	return Vector2(maxf(200.0, (size.x - SIDEBAR_W) * 0.5), size.y * 0.5)


func _process(delta: float) -> void:
	_anim_t += delta
	if not _floaters.is_empty():
		var alive: Array = []
		for f in _floaters:
			f["age"] = float(f["age"]) + delta
			if float(f["age"]) < float(f["ttl"]):
				alive.append(f)
		_floaters = alive
	if visible:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		var prev_z: String = _hovered_zone
		var prev_s: int = _hovered_staff_id
		_hovered_staff_id = _pick_staff(mm.position)
		_hovered_zone = "" if _hovered_staff_id >= 0 else _pick_zone(mm.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (_hovered_staff_id >= 0 or not _hovered_zone.is_empty()) else Control.CURSOR_ARROW
		if prev_z != _hovered_zone or prev_s != _hovered_staff_id:
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var sid: int = _pick_staff(mb.position)
			if sid >= 0:
				staff_clicked.emit(sid)
				return
			var zid: String = _pick_zone(mb.position)
			if not zid.is_empty():
				zone_clicked.emit(zid)


func _pick_staff(pos: Vector2) -> int:
	for k in _staff_rects.keys():
		if (_staff_rects[k] as Rect2).has_point(pos):
			return int(k)
	return -1


func _pick_zone(pos: Vector2) -> String:
	for k in _zone_rects.keys():
		if (_zone_rects[k] as Rect2).has_point(pos):
			return String(k)
	return ""


func _draw() -> void:
	if state == null:
		return
	var bold_font: Font = ThemeFactory.get_bold_font()
	var tier: int = clampi(state.office_tier, 1, 3)
	_staff_rects.clear()

	# 1. 左侧 66% 纯净无遮挡 2.5D 现代科技公司全景剖面舞台（右侧留给「总部中枢」行政面板）
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101A2C"), true)
	var stage_w: float = maxf(480.0, size.x - SIDEBAR_W - SIDEBAR_MARGIN * 2.0)
	var stage_r: Rect2 = Rect2(0.0, 0.0, stage_w + SIDEBAR_MARGIN, size.y)
	var bg_tex: Texture2D = ThemeFactory.get_office_bg_tex(tier)
	var bg_rect: Rect2 = stage_r
	if bg_tex != null:
		var tw: float = float(bg_tex.get_width())
		var th: float = float(bg_tex.get_height())
		var sc: float = maxf(stage_r.size.x / tw, stage_r.size.y / th)
		var dw: float = tw * sc
		var dh: float = th * sc
		bg_rect = Rect2((stage_r.size.x - dw) * 0.5, (stage_r.size.y - dh) * 0.5, dw, dh)
		draw_texture_rect(bg_tex, bg_rect, false, Color.WHITE)

	# 顶部/底部/右侧交界柔滑暗角（无缝融合深海蓝金 HUD 与右侧中枢面板）
	for gi in range(6):
		var frac_t: float = 1.0 - float(gi) / 6.0
		draw_rect(Rect2(0, float(gi) * 14.0, size.x, 15.0), Color(0.05, 0.09, 0.17, 0.36 * frac_t), true)
		var frac_b: float = float(gi + 1) / 6.0
		draw_rect(Rect2(0, size.y - 88.0 + float(gi) * 14.5, size.x, 15.5), Color(0.05, 0.09, 0.17, 0.38 * frac_b), true)
	# 右侧边微暗衔接带（衬托右侧暖白总部中枢立体投影）
	draw_rect(Rect2(stage_w + SIDEBAR_MARGIN, 0.0, size.x - stage_w, size.y), Color("#0E182B"), true)
	draw_rect(Rect2(stage_w - 18.0, 0.0, 32.0, size.y), Color(0.05, 0.09, 0.17, 0.30), true)

	# 2. 按左侧 66% 舞台内的 5 大物理房间精准对齐交互热区（彻底清空大块浮框，仅放极简角落房间微标！）
	var sx: float = maxf(14.0, bg_rect.position.x + bg_rect.size.x * 0.04)
	var sw: float = minf(stage_w - 20.0, bg_rect.size.x * 0.92)
	var sy_top: float = 126.0
	var sh_top: float = (size.y - 224.0) * 0.52
	var sy_bot: float = sy_top + sh_top + 14.0
	var sh_bot: float = size.y - 96.0 - sy_bot

	_zone_rects = {
		"lab": Rect2(sx, sy_top, sw * 0.48, sh_top),
		"sales": Rect2(sx + sw * 0.50, sy_top, sw * 0.50, sh_top),
		"mgmt": Rect2(sx, sy_bot, sw * 0.32, sh_bot),
		"boss": Rect2(sx + sw * 0.34, sy_bot, sw * 0.31, sh_bot),
		"city_table": Rect2(sx + sw * 0.67, sy_bot, sw * 0.33, sh_bot),
	}

	var rd_open: bool = ProgressionSim.is_unlocked(state, "research")
	var zone_tags: Dictionary = {
		"lab": {"t": "研发室", "c": Color("#60A5FA") if rd_open else Color("#94A3B8")},
		"sales": {"t": "产品展厅", "c": Color("#34D399")},
		"mgmt": {"t": "人才协作区", "c": Color("#A78BFA")},
		"boss": {"t": "总裁室", "c": ThemeFactory.COL_GOLD},
		"city_table": {"t": "中关村沙盘", "c": Color("#2DD4BF")},
	}

	for zid in _zone_rects.keys():
		var zr: Rect2 = _zone_rects[zid]
		var zinfo: Dictionary = zone_tags[zid]
		var zc: Color = zinfo["c"]
		var hov: bool = (_hovered_zone == String(zid))
		if hov:
			draw_style_box(ThemeFactory.make_box(Color(zc.r, zc.g, zc.b, 0.14), zc, 14, 2, 0, 0), zr)
		# 极简半透小房间标签（22px 高，绝不遮挡工位、门洞、展柜与沙盘！）
		var lbl: String = String(zinfo["t"]) + (" · 点击进入 →" if hov else "")
		var lw: float = bold_font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var chip: Rect2 = Rect2(zr.position.x + 10.0, zr.position.y + 8.0, lw + 24.0, 22.0)
		draw_style_box(ThemeFactory.make_box(Color(0.067, 0.114, 0.200, 0.88 if hov else 0.72), zc if hov else Color(zc.r, zc.g, zc.b, 0.55), 11, 1, 0, 0, 4), chip)
		draw_circle(chip.position + Vector2(10.0, 11.0), 3.2, zc)
		draw_string(bold_font, chip.position + Vector2(18.0, 15.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE if hov else Color("#E2E8F0"))

	# 3. 办公室鲜活手绘赛璐璐 2.5D 全身动画人物（按 Lv.1 / Lv.2 / Lv.3 精确校准空地站位，零踩家具/展柜/沙盘！）
	var lab_r: Rect2 = _zone_rects["lab"]
	var lab_staff: Array = _staff_in_room("lab")
	var lab_slots: Array = [
		Vector2(0.34, 0.68), Vector2(0.64, 0.62), Vector2(0.22, 0.80), Vector2(0.76, 0.78),
	] if tier == 1 else [
		Vector2(0.30, 0.62), Vector2(0.62, 0.58), Vector2(0.46, 0.78), Vector2(0.76, 0.74),
	]
	for i in range(mini(lab_slots.size(), lab_staff.size())):
		var m_l: Dictionary = lab_staff[i]
		var sp_l: Vector2 = lab_slots[i]
		var lx: float = lab_r.position.x + lab_r.size.x * sp_l.x
		var ly: float = lab_r.position.y + lab_r.size.y * sp_l.y
		var st_l: String = "架构攻坚" if not state.active_projects.is_empty() else "进修待命"
		_draw_staff_character(Vector2(lx, ly), m_l, bold_font, st_l, "typing" if not state.active_projects.is_empty() else "idle", Color("#60A5FA"))

	var sales_r: Rect2 = _zone_rects["sales"]
	var sales_staff: Array = _staff_in_room("sales")
	var sales_slots: Array = [
		Vector2(0.32, 0.74), Vector2(0.52, 0.78), Vector2(0.24, 0.84),
	] if tier == 1 else [
		Vector2(0.48, 0.72), Vector2(0.64, 0.80), Vector2(0.38, 0.84),
	]
	for i in range(mini(sales_slots.size(), sales_staff.size())):
		var m_s: Dictionary = sales_staff[i]
		var sp_s: Vector2 = sales_slots[i]
		var sx_p: float = sales_r.position.x + sales_r.size.x * sp_s.x
		var sy_p: float = sales_r.position.y + sales_r.size.y * sp_s.y
		var st_s: String = "大单洽谈!" if not state.pending_orders.is_empty() else "推介新品"
		_draw_staff_character(Vector2(sx_p, sy_p), m_s, bold_font, st_s, "pitch", Color("#34D399"))

	# 展厅看货顾客（严格限定在右侧开阔木地板/大理石通道缓步看货，绝不踩展柜或与销售重叠）
	var cust_anchors: Array = [
		Vector2(0.62, 0.76), Vector2(0.79, 0.72),
	] if tier == 1 else [
		Vector2(0.68, 0.66), Vector2(0.79, 0.76),
	]
	var cust_keys: Array = ["char_guest_m", "char_guest_f"]
	for ci in range(cust_anchors.size()):
		var base_c: Vector2 = cust_anchors[ci]
		var wt: float = _anim_t * (0.55 + float(ci) * 0.14) + float(ci) * 2.2
		var cpos: Vector2 = Vector2(
			sales_r.position.x + sales_r.size.x * base_c.x + sin(wt) * 10.0,
			sales_r.position.y + sales_r.size.y * base_c.y + cos(wt * 0.8) * 5.0
		)
		_draw_sprite_person(cpos, cust_keys[ci], "walk", cos(wt) >= 0.0, _anim_t + float(ci) * 1.7, false, false)

	var mgmt_r: Rect2 = _zone_rects["mgmt"]
	var mgmt_staff: Array = _staff_in_room("mgmt")
	for i in range(mini(3, mgmt_staff.size())):
		var mwt: float = _anim_t * 0.45 + float(i) * 1.9
		var mx_p: float = mgmt_r.position.x + mgmt_r.size.x * (0.34 + float(i) * 0.24) + sin(mwt) * 8.0
		var my_p: float = mgmt_r.position.y + mgmt_r.size.y * 0.58
		_draw_staff_character(Vector2(mx_p, my_p), mgmt_staff[i], bold_font, "统筹协调", "walk", Color("#A78BFA"))
	# 协作区行政前台（落位开阔通道，避开餐椅与盆栽）
	if mgmt_staff.is_empty() and (tier >= 2 or state.staff.size() >= 2):
		var a_base: Vector2 = Vector2(0.62, 0.56) if tier == 1 else Vector2(0.66, 0.54)
		var a_pos: Vector2 = Vector2(mgmt_r.position.x + mgmt_r.size.x * a_base.x + sin(_anim_t * 0.45) * 8.0, mgmt_r.position.y + mgmt_r.size.y * a_base.y)
		_draw_sprite_person(a_pos, "char_admin_f", "walk", cos(_anim_t * 0.45) >= 0.0, _anim_t + 0.8, false, false)
		_draw_mini_nameplate(a_pos, "行政前台", Color("#A78BFA"), -1, bold_font)

	# 总裁室：玩家老板本人（严格落位总裁皮椅/办公桌旁开阔地面，绝不踩办公桌！）
	var boss_r: Rect2 = _zone_rects["boss"]
	var boss_base: Vector2 = Vector2(0.72, 0.54) if tier == 1 else Vector2(0.74, 0.58)
	var boss_pos: Vector2 = Vector2(boss_r.position.x + boss_r.size.x * boss_base.x, boss_r.position.y + boss_r.size.y * boss_base.y)
	_draw_sprite_person(boss_pos, "char_boss", "idle", false, _anim_t, true, false)
	_draw_mini_nameplate(boss_pos, "总裁 · 本人", ThemeFactory.COL_GOLD, -1, bold_font)

	# 中关村沙盘桌旁：规划顾问（严格站在沙盘桌左侧开阔地面，绝不踩全息建筑模型！）
	var tbl_r: Rect2 = _zone_rects["city_table"]
	var adv_base: Vector2 = Vector2(0.24, 0.70) if tier == 1 else Vector2(0.20, 0.74)
	var adv_pos: Vector2 = Vector2(tbl_r.position.x + tbl_r.size.x * adv_base.x, tbl_r.position.y + tbl_r.size.y * adv_base.y)
	_draw_sprite_person(adv_pos, "char_advisor", "pitch", true, _anim_t + 1.3, false, false)
	_draw_mini_nameplate(adv_pos, "规划顾问", Color("#2DD4BF"), -1, bold_font)

	# 悬停在职员工时，在最上层叠加精致圆形头像交互预览浮卡
	if _hovered_staff_id >= 0:
		for m_hov in state.staff:
			if int(m_hov.get("id", -1)) == _hovered_staff_id and _staff_rects.has(_hovered_staff_id):
				var hr: Rect2 = _staff_rects[_hovered_staff_id]
				_draw_staff_hover_card(Vector2(hr.get_center().x, hr.position.y - 6.0), m_hov, bold_font)
				break

	# 4. 飘字演出胶囊
	for fl in _floaters:
		var prog: float = float(fl["age"]) / float(fl["ttl"])
		var fp: Vector2 = fl["pos"] + Vector2(0, -prog * 44.0)
		var col: Color = fl["color"]
		var a: float = clampf(1.35 - prog * 1.25, 0.0, 1.0)
		var txt: String = String(fl["text"])
		var ts: Vector2 = bold_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var fr: Rect2 = Rect2(fp.x - ts.x * 0.5 - 12, fp.y - ts.y - 5, ts.x + 24, ts.y + 12)
		draw_style_box(ThemeFactory.make_box(Color(0.067, 0.114, 0.200, 0.94 * a), Color(col.r, col.g, col.b, a), 12, 2, 0, 0, 6), fr)
		draw_string(bold_font, Vector2(fr.position.x + 12, fr.position.y + ts.y + 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col.r, col.g, col.b, a))


func _draw_staff_character(pos: Vector2, member: Dictionary, bold_font: Font, status_txt: String, pose: String, dept_col: Color) -> void:
	var tid: int = int(member.get("id", 0))
	var is_hov: bool = (_hovered_staff_id == tid)
	var is_leg: bool = bool(member.get("legendary", false))
	var is_partner: bool = int(member.get("affection", 40)) >= 80
	var is_female: bool = String(member.get("gender", "男")) == "女"
	var room_k: String = String(member.get("room", "lab"))
	var loy: int = clampi(int(member.get("loyalty", 80)), 0, 100)
	var ring_c: Color = ThemeFactory.COL_GOLD_LIGHT if is_hov else (Color("#F87171") if loy < 60 else (ThemeFactory.COL_GOLD if (is_leg or is_partner) else dept_col))

	# 悬停脚下鎏金选中圈
	if is_hov:
		var pulse_r: float = 24.0 + sin(_anim_t * 6.0) * 2.0
		draw_arc(pos + Vector2(0, 2.0), pulse_r, 0.0, TAU, 32, ThemeFactory.COL_GOLD_LIGHT, 2.4, true)
		draw_circle(pos + Vector2(0, 2.0), pulse_r - 2.0, Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.18))

	var char_key: String = "char_rd_f" if (room_k == "lab" and is_female) else ("char_rd_m" if room_k == "lab" else ("char_admin_f" if (room_k == "mgmt" or is_female) else "char_sales_m"))
	_draw_sprite_person(pos, char_key, pose, (tid % 2 == 0), _anim_t + float(tid) * 1.1, is_leg or is_partner, is_hov)

	# 顶部轻盈状态微泡
	if not is_hov:
		var tag: String = "忠诚告警!" if loy < 60 else ("★ " + status_txt if is_partner else status_txt)
		var bw: float = bold_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var br: Rect2 = Rect2(pos.x - bw * 0.5 - 6.0, pos.y - 84.0, bw + 12.0, 16.0)
		var b_bg: Color = Color("#991B1B") if loy < 60 else Color(1.0, 0.99, 0.95, 0.94)
		var b_fg: Color = Color.WHITE if loy < 60 else Color("#1E293B")
		draw_style_box(ThemeFactory.make_box(b_bg, Color("#F87171") if loy < 60 else Color("#D6CBB8"), 8, 1, 0, 0, 3), br)
		draw_colored_polygon(PackedVector2Array([
			Vector2(pos.x - 3.5, br.end.y - 0.5),
			Vector2(pos.x + 3.5, br.end.y - 0.5),
			Vector2(pos.x, br.end.y + 3.5),
		]), b_bg)
		draw_string(bold_font, br.position + Vector2(6.0, 11.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, b_fg)

	# 脚下精致姓名牌 + 3px 实时忠诚度微条
	var nr: Rect2 = _draw_mini_nameplate(pos, String(member.get("name", "")), ring_c, loy, bold_font)
	_staff_rects[tid] = Rect2(pos.x - 28.0, pos.y - 72.0, 56.0, 76.0).merge(nr)


func _draw_sprite_person(feet: Vector2, char_key: String, pose: String, flip_h: bool, t: float, is_vip: bool, is_hov: bool) -> void:
	# 手绘赛璐璐透明矢量精灵渲染 + 柔和接地投影 + 呼吸/行走律动
	var bob: float = -absf(sin(t * 5.2)) * 2.8 if pose == "walk" else sin(t * 3.0) * 1.2
	var hover_lift: float = -4.0 if is_hov else 0.0
	var sw: float = 58.0
	var sh: float = 72.0
	var sway_x: float = sin(t * 5.2) * 1.2 if pose == "walk" else 0.0

	# 柔和椭圆接地投影
	draw_colored_polygon(PackedVector2Array([
		feet + Vector2(-18.0, 0.5),
		feet + Vector2(-10.0, 5.5),
		feet + Vector2(10.0, 5.5),
		feet + Vector2(18.0, 0.5),
		feet + Vector2(10.0, -3.5),
		feet + Vector2(-10.0, -3.5),
	]), Color(0.05, 0.09, 0.17, 0.28))

	var tex: Texture2D = ThemeFactory.get_office_char_tex(char_key)
	if tex != null:
		var dst: Rect2 = Rect2(feet.x - sw * 0.5 + sway_x, feet.y - sh + 5.0 + bob + hover_lift, sw, sh)
		var mod_c: Color = Color(1.08, 1.08, 1.08, 1.0) if is_hov else Color.WHITE
		if flip_h:
			draw_texture_rect(tex, Rect2(dst.position.x + dst.size.x, dst.position.y, -dst.size.x, dst.size.y), false, mod_c)
		else:
			draw_texture_rect(tex, dst, false, mod_c)
	if is_vip:
		var star_p: Vector2 = feet + Vector2(14.0, -sh + 12.0 + bob + hover_lift)
		draw_circle(star_p, 5.0, ThemeFactory.COL_GOLD)
		draw_circle(star_p, 2.2, Color("#FFFBEB"))


func _draw_mini_nameplate(feet_pos: Vector2, nm: String, border_c: Color, loy: int, bold_font: Font) -> Rect2:
	var has_bar: bool = loy >= 0
	var nw: float = maxf(46.0, bold_font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x)
	var h_box: float = 20.0 if has_bar else 17.0
	var nr: Rect2 = Rect2(feet_pos.x - nw * 0.5 - 8.0, feet_pos.y + 6.0, nw + 16.0, h_box)
	draw_style_box(ThemeFactory.make_box(Color(0.067, 0.114, 0.200, 0.90), border_c, 8, 1, 0, 0, 3), nr)
	var real_w: float = bold_font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	draw_string(bold_font, Vector2(nr.position.x + (nr.size.x - real_w) * 0.5, nr.position.y + 12.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#F8FAFC"))
	if has_bar:
		var loy_col: Color = Color("#34D399") if loy >= 80 else (Color("#FBBF24") if loy >= 60 else Color("#F87171"))
		var bw: float = nr.size.x - 14.0
		draw_rect(Rect2(nr.position.x + 7.0, nr.position.y + 15.5, bw, 2.5), Color(1, 1, 1, 0.18), true)
		draw_rect(Rect2(nr.position.x + 7.0, nr.position.y + 15.5, maxf(4.0, bw * float(loy) / 100.0), 2.5), loy_col, true)
	return nr


func _draw_staff_hover_card(anchor_top: Vector2, member: Dictionary, bold_font: Font) -> void:
	var card_w: float = 166.0
	var card_h: float = 52.0
	var cx: float = clampf(anchor_top.x - card_w * 0.5, 16.0, maxf(16.0, size.x - SIDEBAR_W - SIDEBAR_MARGIN * 2.0 - card_w - 8.0))
	var cy: float = maxf(114.0, anchor_top.y - card_h - 6.0)
	var r: Rect2 = Rect2(cx, cy, card_w, card_h)
	draw_style_box(ThemeFactory.make_box(Color(0.067, 0.114, 0.200, 0.96), ThemeFactory.COL_GOLD, 12, 2, 0, 0, 10), r)
	var ctex: Texture2D = _get_circle_portrait(ThemeFactory.get_staff_portrait(member))
	if ctex != null:
		draw_texture_rect(ctex, Rect2(r.position + Vector2(8.0, 8.0), Vector2(36.0, 36.0)), false)
	draw_string(bold_font, r.position + Vector2(52.0, 22.0), String(member.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#F8FAFC"))
	draw_string(bold_font, r.position + Vector2(52.0, 39.0), "点击一对一交谈 →", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_GOLD_LIGHT)


static func _get_circle_portrait(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var key: int = tex.get_rid().get_id()
	if _circle_portrait_cache.has(key):
		return _circle_portrait_cache[key]
	var img: Image = tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var sz: int = 96
	img.resize(sz, sz, Image.INTERPOLATE_LANCZOS)
	var half: float = float(sz) * 0.5
	var rad: float = half - 1.0
	for y in range(sz):
		for x in range(sz):
			var dx: float = float(x) + 0.5 - half
			var dy: float = float(y) + 0.5 - half
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > rad + 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif dist > rad - 0.8:
				var c: Color = img.get_pixel(x, y)
				var a: float = clampf((rad + 1.0 - dist) / 1.8, 0.0, 1.0)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * a))
	var out_tex: ImageTexture = ImageTexture.create_from_image(img)
	_circle_portrait_cache[key] = out_tex
	return out_tex


func _tier_name(tier: int) -> String:
	if tier <= 1:
		return "创业起步间"
	if tier == 2:
		return "科技写字楼整层"
	return "现代旗舰总部"


func _room_accent(r_key: String) -> Color:
	if r_key == "sales":
		return ThemeFactory.COL_GREEN_DARK
	if r_key == "mgmt":
		return ThemeFactory.COL_PURPLE
	return ThemeFactory.COL_PRIMARY


func _avg_loyalty() -> int:
	if state.staff.is_empty():
		return 100
	var s: int = 0
	for m in state.staff:
		s += int(m.get("loyalty", 80))
	return int(round(float(s) / float(state.staff.size())))


func _collect_shelf() -> Array:
	var shelf: Array = []
	for op in state.own_products:
		shelf.append({"name": String(op["name"]), "cat": int(op["category_id"]), "price": int(op["sell_price"]), "stock": int(op["stock"]), "own": true})
	for ag in state.agencies:
		shelf.append({"name": String(ag["name"]), "cat": int(ag["category_id"]), "price": int(ag["sell_price"]), "stock": int(ag["stock"]), "own": false})
	return shelf


func _clip_to_width(f: Font, txt: String, max_w: float, fsize: int) -> String:
	if f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
		return txt
	var out: String = txt
	while out.length() > 1 and f.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
		out = out.left(out.length() - 1)
	return out + "…"


func _staff_in_room(room: String) -> Array:
	var out: Array = []
	for m in state.staff:
		if String(m.get("room", "lab")) == room:
			out.append(m)
	return out
