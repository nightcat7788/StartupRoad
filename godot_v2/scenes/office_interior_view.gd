class_name OfficeInteriorView
extends Control

signal zone_clicked(zone_id: String)

var data: DataLoader = null
var state: GameState = null

var _zone_rects: Dictionary = {}
var _hovered_zone: String = ""
var _anim_t: float = 0.0
var _floaters: Array = []


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	queue_redraw()


func spawn_turn_floaters(events: Array) -> void:
	var idx: int = 0
	for ev in events:
		var t: String = String(ev.get("type", ""))
		var room: String = String(ev.get("room", "boss"))
		var anchor: Vector2 = _zone_center(room)
		if t == "store_sales":
			_floaters.append({"pos": anchor + Vector2(0, -18), "text": "+%s 门店回款" % ThemeFactory.fmt_money(int(ev.get("amount", 0))), "color": ThemeFactory.COL_GREEN_DARK, "age": 0.0, "ttl": 2.6})
		elif t == "research_completed":
			_floaters.append({"pos": anchor + Vector2(0, -24), "text": "★ %s" % String(ev.get("title", "新品上市")), "color": ThemeFactory.COL_PRIMARY, "age": 0.0, "ttl": 3.0})
		elif t == "research_progress":
			_floaters.append({"pos": anchor + Vector2(0, -10 - idx * 18), "text": String(ev.get("text", "研发推进")), "color": ThemeFactory.COL_PURPLE, "age": 0.0, "ttl": 2.2})
			idx += 1
		elif t == "fixed_expense":
			var amt: int = int(ev.get("amount", 0))
			if amt < 0:
				_floaters.append({"pos": _zone_center("boss") + Vector2(0, -10), "text": "%s 固定支出" % ThemeFactory.fmt_money(amt), "color": ThemeFactory.COL_RED, "age": 0.0, "ttl": 2.2})
		elif t == "staff_left":
			_floaters.append({"pos": _zone_center("mgmt") + Vector2(0, -18), "text": String(ev.get("title", "人才流失")), "color": ThemeFactory.COL_RED, "age": 0.0, "ttl": 3.0})


func _zone_center(room_key: String) -> Vector2:
	var map_key: String = room_key
	if room_key == "finance":
		map_key = "boss"
	if _zone_rects.has(map_key):
		return (_zone_rects[map_key] as Rect2).get_center()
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
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		var prev: String = _hovered_zone
		_hovered_zone = _pick_zone(mm.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _hovered_zone.is_empty() else Control.CURSOR_ARROW
		if prev != _hovered_zone:
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var zid: String = _pick_zone(mb.position)
			if not zid.is_empty():
				zone_clicked.emit(zid)


func _pick_zone(pos: Vector2) -> String:
	for k in _zone_rects.keys():
		if (_zone_rects[k] as Rect2).has_point(pos):
			return String(k)
	return ""


func _draw() -> void:
	if state == null:
		return
	var font: Font = ThemeFactory.get_cjk_font()
	var tier: int = clampi(state.office_tier, 1, 3)

	# 随办公室等级升级的室内地板与天际线背景
	var bg_col: Color = Color("#F5EFE6") if tier == 1 else (Color("#EBF3FB") if tier == 2 else Color("#E6F0FA"))
	draw_rect(Rect2(Vector2.ZERO, size), bg_col, true)

	# 顶部全景落地窗（Lv.2 / Lv.3 现代写字楼天际线）
	var win_h: float = 72.0
	draw_rect(Rect2(0, 0, size.x, win_h), Color("#BAE6FD") if tier >= 2 else Color("#E2E8F0"), true)
	for i in range(0, int(size.x / 90.0) + 1):
		var bx: float = float(i) * 90.0 + 14.0
		var bh: float = 28.0 + float((i * 19) % 34)
		draw_rect(Rect2(bx, win_h - bh, 52, bh), Color(0.45, 0.62, 0.82, 0.35), true)
	draw_line(Vector2(0, win_h), Vector2(size.x, win_h), Color("#94A3B8"), 2.0)

	# 计算 5 大模块化功能区响应式布局
	var pad: float = 22.0
	var top_y: float = win_h + 18.0
	var avail_w: float = maxf(640.0, size.x - pad * 3.0)
	var avail_h: float = maxf(360.0, size.y - top_y - pad * 2.0)
	var left_w: float = avail_w * 0.56
	var right_w: float = avail_w - left_w
	var row1_h: float = avail_h * 0.54
	var row2_h: float = avail_h - row1_h - pad

	_zone_rects = {
		"lab": Rect2(pad, top_y, left_w, row1_h),
		"sales": Rect2(pad * 2.0 + left_w, top_y, right_w, row1_h),
		"mgmt": Rect2(pad, top_y + row1_h + pad, left_w * 0.58, row2_h),
		"boss": Rect2(pad + left_w * 0.58 + pad * 0.7, top_y + row1_h + pad, left_w * 0.42 - pad * 0.7, row2_h),
		"city_table": Rect2(pad * 2.0 + left_w, top_y + row1_h + pad, right_w, row2_h),
	}

	var tier_name: String = "Lv.1 初创隔间" if tier == 1 else ("Lv.2 成长科技写字楼" if tier == 2 else "Lv.3 现代旗舰总部")
	draw_string(font, Vector2(pad, 44), "%s · 内部实景运营中心  [%s]" % [state.company_name, tier_name], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ThemeFactory.COL_TEXT)
	draw_string(font, Vector2(size.x - 370, 44), "点击任意功能区直接开展研发、销售、招聘或切回大地图", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_MUTED)

	# 绘制 5 大功能区
	_draw_lab_zone(_zone_rects["lab"], font, tier)
	_draw_sales_zone(_zone_rects["sales"], font, tier)
	_draw_mgmt_zone(_zone_rects["mgmt"], font, tier)
	_draw_boss_zone(_zone_rects["boss"], font, tier)
	_draw_city_table_zone(_zone_rects["city_table"], font)

	# 飘字演出
	for fl in _floaters:
		var prog: float = float(fl["age"]) / float(fl["ttl"])
		var fp: Vector2 = fl["pos"] + Vector2(0, -prog * 38.0)
		var col: Color = fl["color"]
		col.a = clampf(1.3 - prog * 1.2, 0.0, 1.0)
		draw_string(font, fp, String(fl["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)


func _draw_zone_frame(rect: Rect2, zid: String, title: String, subtitle: String, accent: Color, font: Font) -> void:
	var hov: bool = _hovered_zone == zid
	# 卡片投影
	draw_rect(Rect2(rect.position + Vector2(0, 4), rect.size), Color(0.06, 0.1, 0.18, 0.08), true)
	draw_rect(rect, Color("#FFFFFF") if not hov else Color("#F8FBFF"), true)
	draw_rect(rect, accent if hov else ThemeFactory.COL_BORDER, false, 2.6 if hov else 1.4)
	# 顶部色带
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 38)), accent.lightened(0.84) if not hov else accent.lightened(0.72), true)
	draw_rect(Rect2(rect.position, Vector2(6, 38)), accent, true)
	draw_string(font, rect.position + Vector2(16, 25), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ThemeFactory.COL_TEXT)
	var sub_w: float = font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(font, Vector2(rect.end.x - sub_w - 14, rect.position.y + 24), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, accent.darkened(0.15))


func _draw_lab_zone(rect: Rect2, font: Font, tier: int) -> void:
	var lab_staff: Array = _staff_in_room("lab")
	var sub: String = "在研 %d 项 · 工程师 %d 人 · 点击立项研发" % [state.active_projects.size(), lab_staff.size()]
	_draw_zone_frame(rect, "lab", "研发实验室（16品类·三维权重自研）", sub, ThemeFactory.COL_PRIMARY, font)

	# 画出电脑工作台
	var desk_count: int = maxi(3, mini(6, tier * 2))
	var desk_y: float = rect.position.y + 92.0
	var spacing: float = (rect.size.x - 48.0) / float(desk_count)
	for i in range(desk_count):
		var dx: float = rect.position.x + 28.0 + float(i) * spacing
		draw_rect(Rect2(dx, desk_y + 18, 56, 22), Color("#E2E8F0"), true)
		draw_rect(Rect2(dx + 14, desk_y, 28, 18), Color("#1E293B"), true)
		var screen_col: Color = Color("#38BDF8") if i < lab_staff.size() else Color("#64748B")
		draw_rect(Rect2(dx + 17, desk_y + 3, 22, 12), screen_col, true)
		if i < lab_staff.size():
			_draw_staff_avatar(Vector2(dx + 28, desk_y + 52), lab_staff[i], font, "研发中" if not state.active_projects.is_empty() else "待命")

	# 在研项目进度条卡片
	var py: float = rect.end.y - 76.0
	if state.active_projects.is_empty():
		draw_string(font, Vector2(rect.position.x + 18, py + 32), "当前无在研项目 —— 点击此区域发起新一代软硬件三维权重自研", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_MUTED)
	else:
		var proj: Dictionary = state.active_projects[0]
		var pct: float = float(proj.get("progress", 0.0))
		draw_string(font, Vector2(rect.position.x + 18, py + 18), "主力在研：%s  (%d%%)" % [String(proj["name"]), int(round(pct))], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_TEXT)
		var bar_r: Rect2 = Rect2(rect.position.x + 18, py + 28, rect.size.x - 36, 16)
		draw_rect(bar_r, Color("#E2E8F0"), true)
		draw_rect(Rect2(bar_r.position, Vector2(bar_r.size.x * clampf(pct / 100.0, 0.0, 1.0), bar_r.size.y)), ThemeFactory.COL_PRIMARY, true)


func _draw_sales_zone(rect: Rect2, font: Font, _tier: int) -> void:
	var sales_staff: Array = _staff_in_room("sales")
	var sub: String = "在售 %d 款 · 待签单 %d · 点击管理市场" % [state.agencies.size() + state.own_products.size(), state.pending_orders.size()]
	_draw_zone_frame(rect, "sales", "销售展厅与中关村专卖柜台", sub, ThemeFactory.COL_GREEN_DARK, font)

	# 货架展柜
	var shelf_y: float = rect.position.y + 62.0
	var items: Array = []
	for op in state.own_products:
		items.append({"name": String(op["name"]), "stock": int(op["stock"]), "price": int(op["sell_price"]), "own": true})
	for ag in state.agencies:
		items.append({"name": String(ag["name"]), "stock": int(ag["stock"]), "price": int(ag["sell_price"]), "own": false})

	if items.is_empty():
		draw_string(font, Vector2(rect.position.x + 20, shelf_y + 42), "展柜空空如也 —— 点击进入【代理与市场】签约爆款货架！", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_MUTED)
	else:
		for i in range(mini(4, items.size())):
			var it: Dictionary = items[i]
			var row_y: float = shelf_y + float(i) * 34.0
			var row_r: Rect2 = Rect2(rect.position.x + 16, row_y, rect.size.x - 32, 28)
			draw_rect(row_r, Color("#ECFDF5") if bool(it["own"]) else Color("#F8FAFC"), true)
			draw_rect(row_r, ThemeFactory.COL_GREEN if bool(it["own"]) else ThemeFactory.COL_BORDER, false, 1.0)
			var tag: String = "[自研]" if bool(it["own"]) else "[代理]"
			draw_string(font, row_r.position + Vector2(10, 19), "%s %s  |  ¥%d  |  库存 %d" % [tag, String(it["name"]).left(16), int(it["price"]), int(it["stock"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT)

	# 销售人员形象
	for i in range(mini(3, sales_staff.size())):
		_draw_staff_avatar(Vector2(rect.position.x + 64 + float(i) * 96, rect.end.y - 46), sales_staff[i], font, "冲业绩")


func _draw_mgmt_zone(rect: Rect2, font: Font, _tier: int) -> void:
	var cap: int = EstateSim.total_staff_capacity(state)
	var sub: String = "在职 %d / %d 工位 · 点击招聘/调薪" % [state.staff.size(), cap]
	_draw_zone_frame(rect, "mgmt", "人才工作区与传奇名人榜", sub, ThemeFactory.COL_PURPLE, font)

	var mgmt_staff: Array = _staff_in_room("mgmt")
	var low_loy: int = 0
	for m in state.staff:
		if int(m.get("loyalty", 80)) < 65:
			low_loy += 1
	draw_string(font, rect.position + Vector2(16, 68), "月度总薪资：%s" % ThemeFactory.fmt_money(TalentSim.total_monthly_payroll(state)), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_TEXT)
	var warn_col: Color = ThemeFactory.COL_RED if low_loy > 0 else ThemeFactory.COL_GREEN_DARK
	var warn_txt: String = "⚠ 有 %d 名核心人才忠诚度偏低，谨防挖角！" % low_loy if low_loy > 0 else "✓ 团队军心稳定（点击可招募裘伯钧、雷君等名将）"
	draw_string(font, rect.position + Vector2(16, 94), warn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, warn_col)
	for i in range(mini(3, mgmt_staff.size())):
		_draw_staff_avatar(Vector2(rect.position.x + 56 + float(i) * 90, rect.end.y - 42), mgmt_staff[i], font, "统筹")


func _draw_boss_zone(rect: Rect2, font: Font, _tier: int) -> void:
	var sub: String = "声望 %d · 点击查看月报/还款" % state.reputation
	_draw_zone_frame(rect, "boss", "老板办公室与财务风控", sub, ThemeFactory.COL_AMBER_HOVER, font)
	draw_string(font, rect.position + Vector2(16, 70), "创业身份：%s" % state.protagonist_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_TEXT)
	draw_string(font, rect.position + Vector2(16, 96), "公司净资产：%s" % ThemeFactory.fmt_money(state.net_worth(data)), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_GREEN_DARK)
	var debt_txt: String = "当前负债：%s（点击立即还款）" % ThemeFactory.fmt_money(state.debt) if state.debt > 0 else "无负债 · 现金流健康"
	draw_string(font, rect.position + Vector2(16, 122), debt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_RED if state.debt > 0 else ThemeFactory.COL_MUTED)
	draw_string(font, rect.position + Vector2(16, 148), "月度写字楼租金：%s" % ThemeFactory.fmt_money(EstateSim.total_monthly_rent(state)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_MUTED)


func _draw_city_table_zone(rect: Rect2, font: Font) -> void:
	var sub: String = "已入驻 %d 处中关村据点 · 点击切回大地图" % state.owned_sites.size()
	_draw_zone_frame(rect, "city_table", "中关村 26×32 立体沙盘桌", sub, Color("#0284C7"), font)
	# 绘制迷你沙盘预览
	var map_box: Rect2 = Rect2(rect.position.x + 18, rect.position.y + 52, rect.size.x - 36, rect.size.y - 68)
	draw_rect(map_box, Color("#E0F2FE"), true)
	draw_rect(map_box, Color("#7DD3FC"), false, 1.5)
	# 几条象征道路与高亮己方据点
	draw_line(Vector2(map_box.position.x + map_box.size.x * 0.35, map_box.position.y), Vector2(map_box.position.x + map_box.size.x * 0.35, map_box.end.y), Color("#94A3B8"), 3.0)
	draw_line(Vector2(map_box.position.x, map_box.position.y + map_box.size.y * 0.55), Vector2(map_box.end.x, map_box.position.y + map_box.size.y * 0.55), Color("#94A3B8"), 3.0)
	for s in state.owned_sites:
		var rx: float = map_box.position.x + (float(s.get("col", 12)) / 26.0) * map_box.size.x
		var ry: float = map_box.position.y + (float(s.get("row", 14)) / 32.0) * map_box.size.y
		draw_circle(Vector2(rx, ry), 7.0 + sin(_anim_t * 4.0) * 1.5, ThemeFactory.COL_GREEN)
		draw_circle(Vector2(rx, ry), 3.5, Color.WHITE)
	draw_string(font, map_box.position + Vector2(12, map_box.size.y - 12), "点击沙盘立即切换至【中关村大地图】选址租楼/扩建", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#0369A1"))


func _staff_in_room(room: String) -> Array:
	var out: Array = []
	for m in state.staff:
		if String(m.get("room", "lab")) == room:
			out.append(m)
	return out


func _draw_staff_avatar(pos: Vector2, member: Dictionary, font: Font, bubble: String) -> void:
	var bob: float = sin(_anim_t * 3.6 + float(int(member.get("id", 0)))) * 2.5
	var p: Vector2 = pos + Vector2(0, bob)
	var is_leg: bool = bool(member.get("legendary", false))
	if is_leg:
		draw_circle(p + Vector2(0, 8), 16.0, Color(0.96, 0.62, 0.04, 0.25))
	# Q版商业插画小人（身体 + 头部）
	var suit: Color = ThemeFactory.COL_PRIMARY if String(member.get("room", "")) == "lab" else (ThemeFactory.COL_GREEN_DARK if String(member.get("room", "")) == "sales" else ThemeFactory.COL_PURPLE)
	draw_circle(p + Vector2(0, 6), 11.0, suit)
	draw_circle(p + Vector2(0, -8), 9.0, Color("#FDE68A"))
	draw_arc(p + Vector2(0, -8), 9.0, 0, TAU, 18, Color("#92400E"), 1.2)
	var nm: String = String(member.get("name", ""))
	var nw: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(font, Vector2(p.x - nw * 0.5, p.y + 30), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT)
	var loy: int = int(member.get("loyalty", 80))
	var tag: String = "忠诚低!" if loy < 60 else bubble
	var bw: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var br: Rect2 = Rect2(p.x - bw * 0.5 - 5, p.y - 34, bw + 10, 16)
	draw_rect(br, Color("#FEF2F2") if loy < 60 else Color(1, 1, 1, 0.92), true)
	draw_rect(br, ThemeFactory.COL_RED if loy < 60 else ThemeFactory.COL_BORDER, false, 1.0)
	draw_string(font, br.position + Vector2(5, 12), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_RED if loy < 60 else ThemeFactory.COL_MUTED)
