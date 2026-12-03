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


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	queue_redraw()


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
			_floaters.append({"pos": anchor + Vector2(0, -24), "text": "+%s 门店回款" % ThemeFactory.fmt_money(int(ev.get("amount", 0))), "color": ThemeFactory.COL_GREEN_DARK, "age": 0.0, "ttl": 2.2})
		elif t == "research_completed":
			_floaters.append({"pos": anchor + Vector2(0, -30), "text": "自研上市 · %s" % String(ev.get("title", "")), "color": ThemeFactory.COL_PRIMARY, "age": 0.0, "ttl": 2.6})
		elif t == "research_progress":
			_floaters.append({"pos": anchor + Vector2(0, -14 - idx * 30), "text": String(ev.get("text", "研发推进")), "color": ThemeFactory.COL_PURPLE, "age": 0.0, "ttl": 2.0})
			idx += 1
		elif t == "fixed_expense":
			var amt: int = int(ev.get("amount", 0))
			if amt < 0:
				_floaters.append({"pos": _zone_center("boss") + Vector2(0, -16), "text": "%s 固定支出" % ThemeFactory.fmt_money(amt), "color": ThemeFactory.COL_RED_DARK, "age": 0.0, "ttl": 2.0})
		elif t == "staff_left":
			_floaters.append({"pos": _zone_center("mgmt") + Vector2(0, -24), "text": String(ev.get("title", "人才流失")), "color": ThemeFactory.COL_RED_DARK, "age": 0.0, "ttl": 2.6})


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

	# 1. 高清 2.5D 现代科技公司全景剖面插画（随 Lv.1 创业起步间 → Lv.2 写字楼整层 → Lv.3 旗舰云端总部 进化！）
	draw_rect(Rect2(Vector2.ZERO, size), Color("#E6EFF7"), true)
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
		# 极轻柔底部微渐变衬托底部悬浮 Dock
		draw_rect(Rect2(0, size.y - 86, size.x, 86), Color(0.06, 0.1, 0.18, 0.16), true)

	# 2. 按原画 5 大真实物理房间精准对齐交互热区
	var rx: float = bg_rect.position.x
	var ry: float = bg_rect.position.y
	var rw: float = bg_rect.size.x
	var rh: float = bg_rect.size.y

	_zone_rects = {
		"lab": Rect2(rx + rw * 0.03, ry + rh * 0.24, rw * 0.45, rh * 0.34),
		"sales": Rect2(rx + rw * 0.51, ry + rh * 0.24, rw * 0.46, rh * 0.34),
		"mgmt": Rect2(rx + rw * 0.03, ry + rh * 0.60, rw * 0.31, rh * 0.28),
		"boss": Rect2(rx + rw * 0.36, ry + rh * 0.60, rw * 0.29, rh * 0.28),
		"city_table": Rect2(rx + rw * 0.67, ry + rh * 0.60, rw * 0.30, rh * 0.28),
	}

	# 悬停房间高亮发光描边（平时保持通透展示精美原画！）
	var rd_open: bool = ProgressionSim.is_unlocked(state, "research")
	var zone_meta: Dictionary = {
		"lab": {"title": "研发实验室", "accent": ThemeFactory.COL_PRIMARY if rd_open else ThemeFactory.COL_MUTED, "sub": ("在研 %d 项 · %d 工程师" % [state.active_projects.size(), _staff_in_room("lab").size()]) if rd_open else "待筹建 · 招研发员或4月解锁"},
		"sales": {"title": "销售展厅与专卖柜", "accent": ThemeFactory.COL_GREEN_DARK, "sub": "在售 %d 款 · 待签单 %d" % [state.agencies.size() + state.own_products.size(), state.pending_orders.size()]},
		"mgmt": {"title": "人才协同区", "accent": ThemeFactory.COL_PURPLE, "sub": "团队 %d / %d 工位" % [state.staff.size(), EstateSim.total_staff_capacity(state)]},
		"boss": {"title": "总裁室与财务", "accent": ThemeFactory.COL_AMBER_HOVER, "sub": "净资产 %s" % ThemeFactory.fmt_compact_money(state.net_worth(data))},
		"city_table": {"title": "中关村沙盘桌", "accent": ThemeFactory.COL_TEAL, "sub": "已占 %d 座大楼 · 点击切图" % state.owned_sites.size()},
	}

	for zid in _zone_rects.keys():
		var zr: Rect2 = _zone_rects[zid]
		var meta: Dictionary = zone_meta[zid]
		var acc: Color = meta["accent"]
		var hov: bool = (_hovered_zone == String(zid))
		if hov:
			draw_style_box(ThemeFactory.make_box(Color(acc.r, acc.g, acc.b, 0.13), acc, 16, 2, 0, 0), zr)
		# 房间顶部精致悬浮毛玻璃铭牌
		var label_txt: String = "%s  ·  %s" % [String(meta["title"]), String(meta["sub"])]
		var lsz: Vector2 = bold_font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		var pill: Rect2 = Rect2(zr.position.x + 12, zr.position.y + 8, lsz.x + 26, 28)
		draw_style_box(ThemeFactory.make_box(acc if hov else Color(1, 1, 1, 0.94), acc, 14, 1, 0, 0, 5), pill)
		draw_circle(pill.position + Vector2(11, 14), 4.0, Color.WHITE if hov else acc)
		draw_string(bold_font, pill.position + Vector2(20, 19), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE if hov else ThemeFactory.COL_TEXT)

	# 3. 研发室实时进度浮卡 + 研发员工高清真人头像气泡
	var lab_r: Rect2 = _zone_rects["lab"]
	if not state.active_projects.is_empty():
		var proj: Dictionary = state.active_projects[0]
		var pct: float = float(proj.get("progress", 0.0))
		var pcard: Rect2 = Rect2(lab_r.end.x - 224, lab_r.position.y + 44, 210, 52)
		draw_style_box(ThemeFactory.make_box(Color(1, 1, 1, 0.94), ThemeFactory.COL_PRIMARY, 10, 1, 0, 0, 5), pcard)
		var pname_s: String = _clip_to_width(bold_font, "%s (%d%%)" % [String(proj["name"]), int(round(pct))], 190.0, 11)
		draw_string(bold_font, pcard.position + Vector2(10, 20), pname_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT)
		draw_rect(Rect2(pcard.position.x + 10, pcard.position.y + 30, 190, 10), Color("#E2E8F0"), true)
		draw_rect(Rect2(pcard.position.x + 10, pcard.position.y + 30, 190.0 * clampf(pct / 100.0, 0.0, 1.0), 10), ThemeFactory.COL_PRIMARY, true)

	var lab_staff: Array = _staff_in_room("lab")
	for i in range(mini(4, lab_staff.size())):
		var ls_m: Dictionary = lab_staff[i]
		var ls_txt: String = "★ 合伙人攻坚" if (int(ls_m.get("affection", 40)) >= 80 and not state.active_projects.is_empty()) else (("架构攻坚" if i % 2 == 0 else "模块调试") if not state.active_projects.is_empty() else "待命进修")
		_draw_staff_portrait_badge(Vector2(lab_r.position.x + 275 + float(i) * 96, lab_r.end.y - 120), ls_m, font, bold_font, ls_txt)

	# 4. 销售展厅真实在售产品缩略图陈列 + 销售员工真人头像气泡
	var sales_r: Rect2 = _zone_rects["sales"]
	var shelf: Array = []
	for op in state.own_products:
		shelf.append({"name": String(op["name"]), "cat": int(op["category_id"]), "price": int(op["sell_price"]), "stock": int(op["stock"]), "own": true})
	for ag in state.agencies:
		shelf.append({"name": String(ag["name"]), "cat": int(ag["category_id"]), "price": int(ag["sell_price"]), "stock": int(ag["stock"]), "own": false})

	for i in range(mini(3, shelf.size())):
		var it: Dictionary = shelf[i]
		var pr: Rect2 = Rect2(sales_r.position.x + 12 + float(i) * 184, sales_r.position.y + 44, 176, 56)
		draw_style_box(ThemeFactory.make_box(Color(1, 1, 1, 0.94), ThemeFactory.COL_GREEN if bool(it["own"]) else ThemeFactory.COL_BORDER, 10, 1, 0, 0, 4), pr)
		var ptex: Texture2D = ThemeFactory.get_product_tex(int(it["cat"]))
		if ptex != null:
			draw_texture_rect(ptex, Rect2(pr.position + Vector2(6, 6), Vector2(44, 44)), false)
		var disp_name: String = _clip_to_width(bold_font, String(it["name"]), pr.size.x - 62.0, 11)
		draw_string(bold_font, pr.position + Vector2(54, 22), disp_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT)
		draw_string(font, pr.position + Vector2(54, 41), "¥%d · 存%d" % [int(it["price"]), int(it["stock"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_GREEN_DARK)

	var sales_staff: Array = _staff_in_room("sales")
	for i in range(mini(3, sales_staff.size())):
		var ss_m: Dictionary = sales_staff[i]
		var ss_txt: String = "大单洽谈!" if not state.pending_orders.is_empty() else ("★ 渠道合伙人" if int(ss_m.get("affection", 40)) >= 80 else "柜台热销")
		_draw_staff_portrait_badge(Vector2(sales_r.position.x + 216 + float(i) * 108, sales_r.end.y - 88), ss_m, font, bold_font, ss_txt)

	# 5. 人才区管理员工真人头像
	var mgmt_r: Rect2 = _zone_rects["mgmt"]
	var mgmt_staff: Array = _staff_in_room("mgmt")
	for i in range(mini(3, mgmt_staff.size())):
		_draw_staff_portrait_badge(Vector2(mgmt_r.position.x + 64 + float(i) * 96, mgmt_r.end.y - 54), mgmt_staff[i], font, bold_font, "战略统筹")

	# 6. 总部等级视觉徽章（Lv.1 暖橙 / Lv.2 科技蓝 / Lv.3 旗舰金）
	var tier_s: String = "Lv.%d %s" % [tier, "创业起步间" if tier == 1 else ("科技写字楼整层" if tier == 2 else "现代旗舰总部")]
	var tier_c: Color = ThemeFactory.COL_AMBER_HOVER if tier == 1 else (ThemeFactory.COL_PRIMARY if tier == 2 else Color("#B45309"))
	var tier_bg: Color = ThemeFactory.COL_AMBER_SOFT if tier == 3 else Color(1, 1, 1, 0.94)
	var tsz: Vector2 = bold_font.get_string_size(tier_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	var tp: Rect2 = Rect2(18, 76, tsz.x + 28, 28)
	draw_style_box(ThemeFactory.make_box(tier_bg, tier_c, 14, 1, 0, 0, 4), tp)
	draw_circle(tp.position + Vector2(12, 14), 4.0, tier_c)
	draw_string(bold_font, tp.position + Vector2(21, 19), tier_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tier_c)

	# 7. 飘字演出胶囊
	for fl in _floaters:
		var prog: float = float(fl["age"]) / float(fl["ttl"])
		var fp: Vector2 = fl["pos"] + Vector2(0, -prog * 44.0)
		var col: Color = fl["color"]
		var a: float = clampf(1.35 - prog * 1.25, 0.0, 1.0)
		var txt: String = String(fl["text"])
		var ts: Vector2 = bold_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		var fr: Rect2 = Rect2(fp.x - ts.x * 0.5 - 12, fp.y - ts.y - 5, ts.x + 24, ts.y + 12)
		draw_style_box(ThemeFactory.make_box(Color(1, 1, 1, 0.96 * a), Color(col.r, col.g, col.b, a), 12, 2, 0, 0, 4), fr)
		draw_string(bold_font, Vector2(fr.position.x + 12, fr.position.y + ts.y + 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(col.r, col.g, col.b, a))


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


func _draw_staff_portrait_badge(pos: Vector2, member: Dictionary, font: Font, bold_font: Font, status_txt: String) -> void:
	var tid: int = int(member.get("id", 0))
	var is_hov: bool = (_hovered_staff_id == tid)
	var bob: float = sin(_anim_t * 3.0 + float(tid)) * 2.0
	var p: Vector2 = pos + Vector2(0, bob - (3.0 if is_hov else 0.0))
	var is_leg: bool = bool(member.get("legendary", false))
	var is_partner: bool = int(member.get("affection", 40)) >= 80
	var loy: int = int(member.get("loyalty", 80))
	var border_c: Color = ThemeFactory.COL_AMBER if is_hov else (ThemeFactory.COL_RED if loy < 60 else (ThemeFactory.COL_AMBER if (is_leg or is_partner) else ThemeFactory.COL_PRIMARY))

	# 高清人物肖像徽章（46×46，支持点击直接一对一交谈；悬停附加呼吸外光环提示可交互）
	var av_r: Rect2 = Rect2(p.x - 23, p.y - 23, 46, 46)
	if is_hov:
		var glow_r: float = 28.0 + sin(_anim_t * 6.0) * 2.0
		draw_circle(p, glow_r, Color(ThemeFactory.COL_AMBER.r, ThemeFactory.COL_AMBER.g, ThemeFactory.COL_AMBER.b, 0.24))
	draw_style_box(ThemeFactory.make_box(Color.WHITE, border_c, 12, 3 if is_hov else 2, 0, 0, 8 if is_hov else 6), av_r.grow(2.0))
	var tex: Texture2D = ThemeFactory.get_staff_portrait(member)
	if tex != null:
		draw_texture_rect(tex, av_r, false)
	if is_partner:
		draw_circle(av_r.position + Vector2(44, 4), 6.0, ThemeFactory.COL_AMBER)
		draw_circle(av_r.position + Vector2(44, 4), 2.5, Color.WHITE)

	# 上方状态气泡
	var tag: String = "点击交谈 →" if is_hov else ("忠诚低!" if loy < 60 else status_txt)
	var bw: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var br: Rect2 = Rect2(p.x - bw * 0.5 - 6, av_r.position.y - 20, bw + 12, 16)
	draw_style_box(ThemeFactory.make_box(ThemeFactory.COL_AMBER_HOVER if is_hov else (ThemeFactory.COL_RED_SOFT if loy < 60 else Color(1, 1, 1, 0.96)), border_c, 8, 1, 0, 0), br)
	draw_string(font, br.position + Vector2(6, 12), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE if is_hov else (ThemeFactory.COL_RED_DARK if loy < 60 else ThemeFactory.COL_TEXT_SUB))

	# 下方姓名胶囊（严格分离零重叠）
	var nm: String = String(member.get("name", ""))
	var nw: float = bold_font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var nr: Rect2 = Rect2(pos.x - nw * 0.5 - 7, pos.y + 28, nw + 14, 17)
	draw_style_box(ThemeFactory.make_box(Color(1, 1, 1, 0.95), border_c, 8, 1, 0, 0, 2), nr)
	draw_string(bold_font, Vector2(nr.position.x + 7, nr.position.y + 13), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT)
	_staff_rects[tid] = av_r.grow(6.0).merge(nr)
