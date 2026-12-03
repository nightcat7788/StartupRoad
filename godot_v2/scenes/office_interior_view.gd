class_name OfficeInteriorView
extends Control

signal zone_clicked(zone_id: String)
signal staff_clicked(talent_id: int)

var data: DataLoader = null
var state: GameState = null

var _zone_rects: Dictionary = {}
var _staff_rects: Dictionary = {}
var _hovered_zone: String = ""
var _hovered_staff_id: int = -1
var _anim_t: float = 0.0
var _floaters: Array = []

var _drawer_open: bool = false
var _btn_drawer_toggle: Button = null
var _hq_drawer: PanelContainer = null
var _hq_drawer_body: VBoxContainer = null

static var _circle_portrait_cache: Dictionary = {}


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_hq_drawer_chrome()


func _build_hq_drawer_chrome() -> void:
	# 右上角独立「公司总览」抽屉开关（与左上总部成长卡左右对称，默认收起不遮挡精美室内原画与 3D 沙盘）
	_btn_drawer_toggle = UiWidgets.make_icon_button("公司总览 ☰", "dashboard", 126)
	_btn_drawer_toggle.anchor_left = 1.0
	_btn_drawer_toggle.anchor_right = 1.0
	_btn_drawer_toggle.anchor_top = 0.0
	_btn_drawer_toggle.anchor_bottom = 0.0
	_btn_drawer_toggle.offset_left = -142
	_btn_drawer_toggle.offset_right = -14
	_btn_drawer_toggle.offset_top = 74
	_btn_drawer_toggle.offset_bottom = 110
	_btn_drawer_toggle.add_theme_font_size_override("font_size", 12)
	_btn_drawer_toggle.tooltip_text = "展开/收起公司总览：部门战力、全员花名册一键交谈与总部快捷指令"
	ThemeFactory.style_hud_button(_btn_drawer_toggle, ThemeFactory.COL_GOLD, 12)
	_btn_drawer_toggle.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_LIGHT)
	_btn_drawer_toggle.pressed.connect(toggle_hq_drawer)
	add_child(_btn_drawer_toggle)

	# 可收起右侧行政级「公司总览」抽屉（严格落于顶栏 y=116 与底坞 y=684 之间）
	_hq_drawer = PanelContainer.new()
	_hq_drawer.visible = false
	_hq_drawer.anchor_left = 1.0
	_hq_drawer.anchor_right = 1.0
	_hq_drawer.anchor_top = 0.0
	_hq_drawer.anchor_bottom = 1.0
	_hq_drawer.offset_left = -340
	_hq_drawer.offset_right = -14
	_hq_drawer.offset_top = 116
	_hq_drawer.offset_bottom = -86
	_hq_drawer.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_GOLD_BORDER, 16, 1, 14, 12, 18))
	add_child(_hq_drawer)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_hq_drawer.add_child(scroll)

	_hq_drawer_body = VBoxContainer.new()
	_hq_drawer_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hq_drawer_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_hq_drawer_body)


func toggle_hq_drawer() -> void:
	_drawer_open = not _drawer_open
	if _btn_drawer_toggle != null:
		_btn_drawer_toggle.text = "收起总览 ✕" if _drawer_open else "公司总览 ☰"
	if _hq_drawer != null:
		_hq_drawer.visible = _drawer_open
		if _drawer_open:
			refresh_drawer()
			_hq_drawer.modulate.a = 0.0
			var tw: Tween = _hq_drawer.create_tween()
			tw.tween_property(_hq_drawer, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	if _drawer_open:
		refresh_drawer()
	queue_redraw()


func refresh_drawer() -> void:
	if _hq_drawer_body == null or state == null or data == null:
		return
	for ch in _hq_drawer_body.get_children():
		ch.queue_free()

	# 抽屉顶标题
	var hdr: HBoxContainer = HBoxContainer.new()
	_hq_drawer_body.add_child(hdr)
	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 1)
	hdr.add_child(hv)
	hv.add_child(UiWidgets.make_label("%s · 总部总览" % state.company_name, 15, ThemeFactory.COL_GOLD_LIGHT, true))
	var tier_t: String = "Lv.%d %s" % [state.office_tier, _tier_name(state.office_tier)]
	hv.add_child(UiWidgets.make_label("%s · 月薪支出 %s" % [tier_t, ThemeFactory.fmt_compact_money(_total_monthly_salary())], 11, ThemeFactory.COL_HUD_MUTED))

	# 部门实力三格速览
	var lab_p: Dictionary = TalentSim.room_power(state, "lab")
	var sal_p: Dictionary = TalentSim.room_power(state, "sales")
	var f_cap: int = EstateSim.total_factory_capacity(state)
	var d_row: HBoxContainer = HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 6)
	_hq_drawer_body.add_child(d_row)
	for item in [
		{"t": "研发部", "v": "%d人 · %.0f技" % [int(lab_p["count"]), float(lab_p["avg_tech"])], "c": Color("#60A5FA")},
		{"t": "销售部", "v": "%d人 · %.0f商" % [int(sal_p["count"]), float(sal_p["avg_biz"])], "c": Color("#34D399")},
		{"t": "工厂产能", "v": "%d台/月" % f_cap if f_cap > 0 else "未建厂", "c": Color("#2DD4BF")},
	]:
		var box_p: PanelContainer = PanelContainer.new()
		box_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_SURFACE, ThemeFactory.COL_HUD_BORDER, 9, 1, 8, 6))
		d_row.add_child(box_p)
		var bv: VBoxContainer = VBoxContainer.new()
		bv.add_theme_constant_override("separation", 2)
		box_p.add_child(bv)
		bv.add_child(UiWidgets.make_label(String(item["t"]), 10, ThemeFactory.COL_HUD_MUTED, true))
		bv.add_child(UiWidgets.make_label(String(item["v"]), 12, item["c"], true))

	# 全员花名册（一键交谈）
	_hq_drawer_body.add_child(UiWidgets.make_label("在职团队花名册（%d / %d 工位）" % [state.staff.size(), EstateSim.total_staff_capacity(state)], 12, ThemeFactory.COL_GOLD_LIGHT, true))
	if state.staff.is_empty():
		var emp: PanelContainer = PanelContainer.new()
		emp.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_SURFACE, ThemeFactory.COL_HUD_BORDER, 10, 1, 10, 8))
		_hq_drawer_body.add_child(emp)
		emp.add_child(UiWidgets.make_label("暂无在职员工，点击下方「招贤纳士」招募骨干！", 12, ThemeFactory.COL_HUD_MUTED))
	else:
		for m in state.staff:
			var tid: int = int(m.get("id", 0))
			var loy: int = int(m.get("loyalty", 80))
			var aff: int = int(m.get("affection", 40))
			var r_key: String = String(m.get("room", "lab"))
			var r_col: Color = _room_accent(r_key)
			var row_p: PanelContainer = PanelContainer.new()
			row_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_SURFACE, ThemeFactory.COL_HUD_BORDER, 10, 1, 8, 6))
			_hq_drawer_body.add_child(row_p)
			var rh: HBoxContainer = HBoxContainer.new()
			rh.add_theme_constant_override("separation", 8)
			row_p.add_child(rh)

			var av_tr: TextureRect = TextureRect.new()
			av_tr.texture = _get_circle_portrait(ThemeFactory.get_staff_portrait(m))
			av_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			av_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			av_tr.custom_minimum_size = Vector2(36, 36)
			rh.add_child(av_tr)

			var rv: VBoxContainer = VBoxContainer.new()
			rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rv.add_theme_constant_override("separation", 2)
			rh.add_child(rv)
			var star: String = " ★" if aff >= 80 else ""
			rv.add_child(UiWidgets.make_label("%s%s · %s" % [String(m.get("name", "")), star, String(TalentSim.ROOM_LABELS.get(r_key, "研发"))], 12, Color("#F8FAFC"), true))
			var loy_c: Color = Color("#34D399") if loy >= 80 else (Color("#FBBF24") if loy >= 60 else Color("#F87171"))
			rv.add_child(UiWidgets.make_label("忠诚 %d · 默契 %d/80 · 月薪 ¥%d" % [loy, aff, int(m.get("monthly_salary", 600))], 10, loy_c))

			var b_chat: Button = Button.new()
			b_chat.text = "交谈"
			b_chat.custom_minimum_size = Vector2(52, 28)
			b_chat.add_theme_font_size_override("font_size", 11)
			ThemeFactory.style_hud_button(b_chat, r_col, 8)
			UiWidgets.attach_button_juice(b_chat)
			b_chat.pressed.connect(func() -> void: staff_clicked.emit(tid))
			rh.add_child(b_chat)

	# 总裁快捷入口
	_hq_drawer_body.add_child(UiWidgets.make_label("总裁快捷指令", 12, ThemeFactory.COL_GOLD_LIGHT, true))
	var act_h: HBoxContainer = HBoxContainer.new()
	act_h.add_theme_constant_override("separation", 6)
	_hq_drawer_body.add_child(act_h)
	for qa in [
		{"t": "招贤纳士", "z": "mgmt", "c": ThemeFactory.COL_PURPLE},
		{"t": "扩建总部", "z": "estate", "c": ThemeFactory.COL_TEAL},
		{"t": "总裁看板", "z": "boss", "c": ThemeFactory.COL_GOLD},
	]:
		var qb: Button = Button.new()
		qb.text = String(qa["t"])
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 32)
		qb.add_theme_font_size_override("font_size", 12)
		ThemeFactory.style_hud_button(qb, qa["c"], 9)
		UiWidgets.attach_button_juice(qb)
		var z_target: String = String(qa["z"])
		qb.pressed.connect(func() -> void: zone_clicked.emit(z_target))
		act_h.add_child(qb)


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
	return size * 0.5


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
	var font: Font = ThemeFactory.get_cjk_font()
	var bold_font: Font = ThemeFactory.get_bold_font()
	var tier: int = clampi(state.office_tier, 1, 3)
	_staff_rects.clear()

	# 1. 高清 2.5D 现代科技公司全景剖面插画（随 Lv.1 → Lv.2 → Lv.3 动态进化）
	draw_rect(Rect2(Vector2.ZERO, size), Color("#162236"), true)
	var bg_tex: Texture2D = ThemeFactory.get_office_bg_tex(tier)
	var bg_rect: Rect2 = Rect2(Vector2.ZERO, size)
	if bg_tex != null:
		var tw: float = float(bg_tex.get_width())
		var th: float = float(bg_tex.get_height())
		var sc: float = maxf(size.x / tw, size.y / th)
		var dw: float = tw * sc
		var dh: float = th * sc
		bg_rect = Rect2((size.x - dw) * 0.5, (size.y - dh) * 0.5, dw, dh)
		draw_texture_rect(bg_tex, bg_rect, false, Color.WHITE)

	# 顶部与底部柔滑暗角晕影（让明亮室内原画无缝衔接深海蓝金顶栏与底坞）
	for gi in range(6):
		var frac_t: float = 1.0 - float(gi) / 6.0
		draw_rect(Rect2(0, float(gi) * 14.0, size.x, 15.0), Color(0.05, 0.09, 0.17, 0.34 * frac_t), true)
		var frac_b: float = float(gi + 1) / 6.0
		draw_rect(Rect2(0, size.y - 88.0 + float(gi) * 14.5, size.x, 15.5), Color(0.05, 0.09, 0.17, 0.36 * frac_b), true)

	# 2. 按原画 5 大真实物理房间精准对齐交互热区（安全落于 y=132..674 黄金带内）
	var rx: float = bg_rect.position.x
	var ry: float = bg_rect.position.y
	var rw: float = bg_rect.size.x
	var rh: float = bg_rect.size.y

	_zone_rects = {
		"lab": Rect2(rx + rw * 0.025, maxf(132.0, ry + rh * 0.20), rw * 0.455, rh * 0.36),
		"sales": Rect2(rx + rw * 0.505, maxf(132.0, ry + rh * 0.20), rw * 0.465, rh * 0.36),
		"mgmt": Rect2(rx + rw * 0.025, ry + rh * 0.59, rw * 0.315, minf(rh * 0.28, size.y - 86.0 - (ry + rh * 0.59))),
		"boss": Rect2(rx + rw * 0.355, ry + rh * 0.59, rw * 0.295, minf(rh * 0.28, size.y - 86.0 - (ry + rh * 0.59))),
		"city_table": Rect2(rx + rw * 0.665, ry + rh * 0.59, rw * 0.310, minf(rh * 0.28, size.y - 86.0 - (ry + rh * 0.59))),
	}

	# 3. 左上角「总部成长与经营脉搏」行政升级卡（替代旧版孤立白胶囊）
	_draw_hq_growth_badge(font, bold_font, tier)

	# 4. 五大房间深海蓝金磨砂指令牌（研发进度无缝内嵌至研发牌，彻底释放走廊门洞！）
	var rd_open: bool = ProgressionSim.is_unlocked(state, "research")
	var lab_staff: Array = _staff_in_room("lab")
	var sales_staff: Array = _staff_in_room("sales")
	var mgmt_staff: Array = _staff_in_room("mgmt")
	var avg_loy: int = _avg_loyalty()
	var shelf: Array = _collect_shelf()
	var zero_stock_cnt: int = 0
	for s_it in shelf:
		if int(s_it["stock"]) <= 0:
			zero_stock_cnt += 1

	var zone_meta: Dictionary = {
		"lab": {
			"title": "研发实验室",
			"accent": Color("#60A5FA") if rd_open else Color("#94A3B8"),
			"sub": ("%d 工程师 · 在研 %d 项" % [lab_staff.size(), state.active_projects.size()]) if rd_open else "待筹建 · 招研发员或4月解锁",
			"cta": "研发工坊 →" if rd_open else "未解锁",
		},
		"sales": {
			"title": "销售展厅",
			"accent": Color("#34D399"),
			"sub": "在售 %d 款 · 待签大单 %d" % [shelf.size(), state.pending_orders.size()],
			"cta": "缺货 %d!" % zero_stock_cnt if zero_stock_cnt > 0 else "卖场大厅 →",
			"warn": zero_stock_cnt > 0,
		},
		"mgmt": {
			"title": "人才协同区",
			"accent": Color("#A78BFA"),
			"sub": "团队 %d/%d · 均忠诚 %d" % [state.staff.size(), EstateSim.total_staff_capacity(state), avg_loy],
			"cta": "招聘/管理 →",
		},
		"boss": {
			"title": "总裁室与财务",
			"accent": ThemeFactory.COL_GOLD,
			"sub": "净资产 %s · 声望 %d" % [ThemeFactory.fmt_compact_money(state.net_worth(data)), state.reputation],
			"cta": "驾驶舱 →",
		},
		"city_table": {
			"title": "中关村沙盘桌",
			"accent": Color("#2DD4BF"),
			"sub": "已占 %d 座地标大楼" % state.owned_sites.size(),
			"cta": "切大地图 →",
		},
	}

	for zid in _zone_rects.keys():
		var zr: Rect2 = _zone_rects[zid]
		var meta: Dictionary = zone_meta[zid]
		var acc: Color = meta["accent"]
		var hov: bool = (_hovered_zone == String(zid))
		if hov:
			draw_style_box(ThemeFactory.make_box(Color(acc.r, acc.g, acc.b, 0.14), acc, 16, 2, 0, 0), zr)

		var has_rd_bar: bool = (String(zid) == "lab" and rd_open and not state.active_projects.is_empty())
		var title_s: String = String(meta["title"])
		var sub_s: String = String(meta["sub"])
		var cta_s: String = String(meta["cta"])
		var is_warn: bool = bool(meta.get("warn", false))

		var tw1: float = bold_font.get_string_size(title_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var tw2: float = font.get_string_size(sub_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var tw3: float = bold_font.get_string_size(cta_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var pill_w: float = clampf(maxf(tw1 + tw3 + 54.0, tw2 + 34.0), 216.0, minf(336.0, zr.size.x - 20.0))
		var pill_h: float = 68.0 if has_rd_bar else 46.0
		var pill: Rect2 = Rect2(zr.position.x + 12.0, zr.position.y + 8.0, pill_w, pill_h)

		var psb: StyleBoxFlat = ThemeFactory.make_box(
			Color(0.09, 0.16, 0.28, 0.96) if hov else Color(0.067, 0.114, 0.200, 0.90),
			acc if hov else ThemeFactory.COL_HUD_BORDER,
			12, 1, 0, 0, 10 if hov else 6
		)
		psb.border_width_left = 4
		psb.border_color = acc
		draw_style_box(psb, pill)

		# 标题行 + 右侧行动微签
		draw_circle(pill.position + Vector2(14.0, 15.0), 3.6, acc)
		draw_string(bold_font, pill.position + Vector2(23.0, 19.5), title_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#F8FAFC"))
		var cta_bg: Color = Color("#991B1B") if is_warn else (acc if hov else Color(acc.r, acc.g, acc.b, 0.20))
		var cta_fg: Color = Color("#FEE2E2") if is_warn else (Color("#0B1324") if hov else acc.lightened(0.28))
		var cta_r: Rect2 = Rect2(pill.end.x - tw3 - 20.0, pill.position.y + 6.0, tw3 + 12.0, 18.0)
		draw_style_box(ThemeFactory.make_box(cta_bg, Color(0, 0, 0, 0), 8, 0, 0, 0), cta_r)
		draw_string(bold_font, cta_r.position + Vector2(6.0, 13.0), cta_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, cta_fg)

		# 副标题行
		draw_string(font, pill.position + Vector2(14.0, 37.5), _clip_to_width(font, sub_s, pill_w - 24.0, 11), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_HUD_MUTED)

		# 研发实验室铭牌内嵌实时项目进度条（彻底释放走廊门洞空间！）
		if has_rd_bar:
			var proj: Dictionary = state.active_projects[0]
			var pct: float = clampf(float(proj.get("progress", 0.0)), 0.0, 100.0)
			var bar_y: float = pill.position.y + 46.0
			var bar_w: float = pill_w - 28.0
			var pname_s: String = _clip_to_width(bold_font, "%s" % String(proj["name"]), bar_w - 42.0, 10)
			draw_string(bold_font, Vector2(pill.position.x + 14.0, bar_y + 7.0), pname_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#BFDBFE"))
			draw_string(bold_font, Vector2(pill.end.x - 42.0, bar_y + 7.0), "%d%%" % int(round(pct)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#60A5FA"))
			draw_style_box(ThemeFactory.make_box(Color(1, 1, 1, 0.14), Color(0, 0, 0, 0), 3, 0, 0, 0), Rect2(pill.position.x + 14.0, bar_y + 11.0, bar_w, 6.0))
			draw_style_box(ThemeFactory.make_box(Color("#3B82F6"), Color(0, 0, 0, 0), 3, 0, 0, 0), Rect2(pill.position.x + 14.0, bar_y + 11.0, maxf(6.0, bar_w * pct / 100.0), 6.0))

		# 精致小指引尖角
		draw_colored_polygon(PackedVector2Array([
			Vector2(pill.position.x + 26.0, pill.end.y),
			Vector2(pill.position.x + 36.0, pill.end.y),
			Vector2(pill.position.x + 31.0, pill.end.y + 5.0),
		]), acc)

	# 5. 销售展厅紧凑暗色玻璃货品微卡（紧贴展厅铭牌下方，绝不遮挡原画展柜！）
	var sales_r: Rect2 = _zone_rects["sales"]
	var chip_y: float = sales_r.position.y + 62.0
	for i in range(mini(3, shelf.size())):
		var it: Dictionary = shelf[i]
		var st_n: int = int(it["stock"])
		var is_low: bool = st_n <= 0
		var chip_w: float = 166.0
		var pr: Rect2 = Rect2(sales_r.position.x + 12.0 + float(i) * (chip_w + 8.0), chip_y, chip_w, 42.0)
		if pr.end.x > size.x - 16.0:
			break
		var c_border: Color = Color("#F87171") if is_low else (Color("#34D399") if bool(it["own"]) else ThemeFactory.COL_HUD_BORDER)
		draw_style_box(ThemeFactory.make_box(Color(0.067, 0.114, 0.200, 0.88), c_border, 10, 1, 0, 0, 5), pr)
		var ptex: Texture2D = ThemeFactory.get_product_tex(int(it["cat"]))
		if ptex != null:
			draw_style_box(ThemeFactory.make_box(Color(1, 1, 1, 0.92), Color(0, 0, 0, 0), 7, 0, 0, 0), Rect2(pr.position + Vector2(5, 5), Vector2(32, 32)))
			draw_texture_rect(ptex, Rect2(pr.position + Vector2(7, 7), Vector2(28, 28)), false)
		var disp_name: String = _clip_to_width(bold_font, String(it["name"]), chip_w - 48.0, 11)
		draw_string(bold_font, pr.position + Vector2(43, 17), disp_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#F8FAFC"))
		var stock_s: String = "● 缺货!" if is_low else "存%d" % st_n
		var stock_c: Color = Color("#FCA5A5") if is_low else Color("#6EE7B7")
		draw_string(font, pr.position + Vector2(43, 33), "¥%d · " % int(it["price"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_HUD_MUTED)
		var pw_p: float = font.get_string_size("¥%d · " % int(it["price"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(bold_font, pr.position + Vector2(43.0 + pw_p, 33), stock_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, stock_c)

	# 6. 各房间圆形肖像勋章员工（带底部 3px 忠诚度微条 + 暖白语音气泡 + 点击一键交谈）
	var lab_r: Rect2 = _zone_rects["lab"]
	for i in range(mini(4, lab_staff.size())):
		var ls_m: Dictionary = lab_staff[i]
		var ls_txt: String = "★ 合伙人攻坚" if (int(ls_m.get("affection", 40)) >= 80 and not state.active_projects.is_empty()) else (("架构攻坚" if i % 2 == 0 else "模块调试") if not state.active_projects.is_empty() else "待命进修")
		var lx: float = lab_r.position.x + 110.0 + float(i) * 116.0
		var ly: float = lab_r.end.y - (88.0 if i % 2 == 0 else 58.0)
		_draw_staff_medallion(Vector2(lx, ly), ls_m, font, bold_font, ls_txt, Color("#60A5FA"))

	for i in range(mini(3, sales_staff.size())):
		var ss_m: Dictionary = sales_staff[i]
		var ss_txt: String = "大单洽谈!" if not state.pending_orders.is_empty() else ("★ 渠道合伙人" if int(ss_m.get("affection", 40)) >= 80 else "柜台热销")
		var sx: float = sales_r.position.x + 112.0 + float(i) * 124.0
		var sy: float = sales_r.end.y - (74.0 if i % 2 == 0 else 52.0)
		_draw_staff_medallion(Vector2(sx, sy), ss_m, font, bold_font, ss_txt, Color("#34D399"))

	var mgmt_r: Rect2 = _zone_rects["mgmt"]
	for i in range(mini(3, mgmt_staff.size())):
		var mx: float = mgmt_r.position.x + 74.0 + float(i) * 102.0
		var my: float = mgmt_r.end.y - 48.0
		_draw_staff_medallion(Vector2(mx, my), mgmt_staff[i], font, bold_font, "战略统筹", Color("#A78BFA"))

	# 7. 飘字演出胶囊（深海蓝金质感）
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


func _draw_hq_growth_badge(font: Font, bold_font: Font, tier: int) -> void:
	var card_r: Rect2 = Rect2(14.0, 74.0, 326.0, 52.0)
	var csb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_GOLD_BORDER, 13, 1, 0, 0, 10)
	csb.border_width_left = 4
	csb.border_color = ThemeFactory.COL_GOLD
	draw_style_box(csb, card_r)

	var tier_title: String = "Lv.%d %s" % [tier, _tier_name(tier)]
	draw_string(bold_font, card_r.position + Vector2(14.0, 19.0), tier_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_GOLD_LIGHT)

	var sal_s: String = "月薪 %s · %d/%d人" % [ThemeFactory.fmt_compact_money(_total_monthly_salary()), state.staff.size(), EstateSim.total_staff_capacity(state)]
	var sw: float = font.get_string_size(sal_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	draw_string(font, Vector2(card_r.end.x - sw - 12.0, card_r.position.y + 18.0), sal_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_HUD_MUTED)

	var prog: float = 1.0
	var goal_s: String = "★ 顶级旗舰云端总部已竣工"
	if tier == 1:
		var p_site: float = float(state.owned_sites.size()) / 2.0
		var p_staff: float = float(state.staff.size()) / 5.0
		var p_cash: float = float(maxi(0, state.cash)) / 300000.0
		prog = clampf(maxf(p_site, maxf(p_staff, p_cash)), 0.08, 0.99)
		goal_s = "升Lv.2：据点 %d/2 或 团队 %d/5 或 现金 %s/30万" % [state.owned_sites.size(), state.staff.size(), ThemeFactory.fmt_compact_money(state.cash)]
	elif tier == 2:
		var p_site2: float = float(state.owned_sites.size()) / 3.0
		var p_cash2: float = float(maxi(0, state.cash)) / 1000000.0
		prog = clampf(maxf(p_site2, p_cash2), 0.12, 0.99)
		goal_s = "升Lv.3：买断整栋大楼 或 据点 %d/3 或 现金 100万" % state.owned_sites.size()

	draw_string(font, card_r.position + Vector2(14.0, 34.5), _clip_to_width(font, goal_s, card_r.size.x - 26.0, 10), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#CBD5E1"))
	var bar_r: Rect2 = Rect2(card_r.position.x + 14.0, card_r.position.y + 40.0, card_r.size.x - 28.0, 5.0)
	draw_style_box(ThemeFactory.make_box(Color(1, 1, 1, 0.14), Color(0, 0, 0, 0), 3, 0, 0, 0), bar_r)
	draw_style_box(ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 3, 0, 0, 0), Rect2(bar_r.position, Vector2(maxf(8.0, bar_r.size.x * prog), 5.0)))


func _draw_staff_medallion(pos: Vector2, member: Dictionary, font: Font, bold_font: Font, status_txt: String, dept_col: Color) -> void:
	var tid: int = int(member.get("id", 0))
	var is_hov: bool = (_hovered_staff_id == tid)
	var bob: float = sin(_anim_t * 2.8 + float(tid) * 1.3) * 1.8
	var p: Vector2 = pos + Vector2(0, bob - (4.0 if is_hov else 0.0))
	var is_leg: bool = bool(member.get("legendary", false))
	var is_partner: bool = int(member.get("affection", 40)) >= 80
	var loy: int = clampi(int(member.get("loyalty", 80)), 0, 100)
	var loy_col: Color = Color("#34D399") if loy >= 80 else (Color("#FBBF24") if loy >= 60 else Color("#F87171"))
	var ring_c: Color = ThemeFactory.COL_GOLD_LIGHT if is_hov else (Color("#F87171") if loy < 60 else (ThemeFactory.COL_GOLD if (is_leg or is_partner) else dept_col))

	# 1. 柔和脚下投影 + 悬停鎏金呼吸光圈
	draw_circle(pos + Vector2(0.0, 26.0), 18.0, Color(0.04, 0.08, 0.16, 0.28))
	if is_hov:
		var glow_r: float = 31.0 + sin(_anim_t * 6.0) * 2.0
		draw_circle(p, glow_r, Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.28))

	# 2. 52×52 抗锯齿圆形肖像勋章 + 部门色外环
	draw_circle(p, 28.0, Color(0.067, 0.114, 0.200, 0.94))
	draw_arc(p, 27.5, 0.0, TAU, 36, ring_c, 3.0 if is_hov else 2.4, true)
	var ctex: Texture2D = _get_circle_portrait(ThemeFactory.get_staff_portrait(member))
	if ctex != null:
		draw_texture_rect(ctex, Rect2(p.x - 25.0, p.y - 25.0, 50.0, 50.0), false)
	if is_partner:
		draw_circle(p + Vector2(19.0, -19.0), 7.0, ThemeFactory.COL_GOLD)
		draw_circle(p + Vector2(19.0, -19.0), 3.0, Color("#FFFBEB"))

	# 3. 顶部暖白对话微泡 + 指向小尖角
	var tag: String = "点击交谈 →" if is_hov else ("忠诚告警!" if loy < 60 else status_txt)
	var bw: float = bold_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var br: Rect2 = Rect2(p.x - bw * 0.5 - 7.0, p.y - 50.0, bw + 14.0, 18.0)
	var b_bg: Color = Color("#D97706") if is_hov else (Color("#991B1B") if loy < 60 else Color("#FFFBF2"))
	var b_fg: Color = Color.WHITE if (is_hov or loy < 60) else Color("#1E293B")
	var b_bd: Color = ThemeFactory.COL_GOLD_LIGHT if is_hov else (Color("#F87171") if loy < 60 else Color("#D6CBB8"))
	draw_style_box(ThemeFactory.make_box(b_bg, b_bd, 9, 1, 0, 0, 4), br)
	draw_colored_polygon(PackedVector2Array([
		Vector2(p.x - 4.0, br.end.y - 0.5),
		Vector2(p.x + 4.0, br.end.y - 0.5),
		Vector2(p.x, br.end.y + 4.0),
	]), b_bg)
	draw_string(bold_font, br.position + Vector2(7.0, 12.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, b_fg)

	# 4. 底部深海蓝姓名铭牌 + 内嵌 3px 实时忠诚度微条
	var nm: String = String(member.get("name", ""))
	var nw: float = maxf(48.0, bold_font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)
	var nr: Rect2 = Rect2(pos.x - nw * 0.5 - 9.0, pos.y + 27.0, nw + 18.0, 22.0)
	draw_style_box(ThemeFactory.make_box(Color(0.067, 0.114, 0.200, 0.94), ring_c, 9, 1, 0, 0, 4), nr)
	var nm_w_real: float = bold_font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(bold_font, Vector2(nr.position.x + (nr.size.x - nm_w_real) * 0.5, nr.position.y + 13.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#F8FAFC"))
	var lbar_w: float = nr.size.x - 14.0
	draw_rect(Rect2(nr.position.x + 7.0, nr.position.y + 16.5, lbar_w, 3.0), Color(1, 1, 1, 0.18), true)
	draw_rect(Rect2(nr.position.x + 7.0, nr.position.y + 16.5, maxf(4.0, lbar_w * float(loy) / 100.0), 3.0), loy_col, true)

	_staff_rects[tid] = Rect2(p.x - 30.0, p.y - 30.0, 60.0, 60.0).merge(nr)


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
		return Color("#34D399")
	if r_key == "mgmt":
		return Color("#A78BFA")
	return Color("#60A5FA")


func _total_monthly_salary() -> int:
	return TalentSim.total_monthly_payroll(state)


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
