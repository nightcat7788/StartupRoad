class_name CityMapView
extends Control

signal landmark_clicked(landmark_id: int)

const TILE_W: float = 54.0
const TILE_H: float = 28.0

var data: DataLoader = null
var state: GameState = null

var cam_offset: Vector2 = Vector2.ZERO
var cam_zoom: float = 1.05
var _dragging: bool = false
var _drag_moved: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
var _hovered_landmark_id: int = -1
var _landmark_rects: Dictionary = {} # id -> Rect2 in screen space
var _floaters: Array = [] # [{pos: Vector2, text: String, color: Color, age: float, ttl: float}]
var _anim_t: float = 0.0
var _centered_once: bool = false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	if not _centered_once:
		center_on_player_hq()
		_centered_once = true
	queue_redraw()


func center_on_player_hq() -> void:
	if data == null or state == null:
		return
	var target_c: float = 13.0
	var target_r: float = 12.0
	if not state.owned_sites.is_empty():
		target_c = float(state.owned_sites[0].get("col", 13))
		target_r = float(state.owned_sites[0].get("row", 12))
	var iso: Vector2 = _grid_to_iso(target_c, target_r)
	var view_sz: Vector2 = size if size.x > 100.0 else Vector2(1366.0, 700.0)
	cam_offset = view_sz * 0.5 - iso * cam_zoom
	queue_redraw()


func spawn_turn_floaters(events: Array) -> void:
	if state == null or state.owned_sites.is_empty():
		return
	var hq: Dictionary = state.owned_sites[0]
	var base_iso: Vector2 = _grid_to_iso(float(hq.get("col", 13)), float(hq.get("row", 12)))
	var idx: int = 0
	for ev in events:
		var t: String = String(ev.get("type", ""))
		if t == "store_sales":
			var amt: int = int(ev.get("amount", 0))
			_floaters.append({"iso": base_iso + Vector2(0, -65 - idx * 24), "text": "+%s 门店回款" % ThemeFactory.fmt_money(amt), "color": ThemeFactory.COL_GREEN_DARK, "age": 0.0, "ttl": 2.6})
			idx += 1
		elif t == "research_completed":
			_floaters.append({"iso": base_iso + Vector2(18, -70 - idx * 24), "text": "★ %s" % String(ev.get("title", "新品上市")), "color": ThemeFactory.COL_PRIMARY, "age": 0.0, "ttl": 3.0})
			idx += 1
		elif t == "fixed_expense":
			var amt2: int = int(ev.get("amount", 0))
			if amt2 < 0:
				_floaters.append({"iso": base_iso + Vector2(-18, -55 - idx * 24), "text": "%s 固定支出" % ThemeFactory.fmt_money(amt2), "color": ThemeFactory.COL_RED, "age": 0.0, "ttl": 2.2})
				idx += 1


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


func _grid_to_iso(col: float, row: float) -> Vector2:
	return Vector2((col - row) * (TILE_W * 0.5), (col + row) * (TILE_H * 0.5))


func _iso_to_screen(p: Vector2) -> Vector2:
	return cam_offset + p * cam_zoom


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at(mb.position, 1.12)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at(mb.position, 0.89)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_last_mouse = mb.position
			else:
				var was_click: bool = _dragging and not _drag_moved and mb.button_index == MOUSE_BUTTON_LEFT
				_dragging = false
				if was_click:
					var hit_id: int = _pick_landmark(mb.position)
					if hit_id >= 0:
						landmark_clicked.emit(hit_id)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _dragging:
			var delta_v: Vector2 = mm.position - _last_mouse
			if delta_v.length() > 3.0:
				_drag_moved = true
			cam_offset += delta_v
			_last_mouse = mm.position
			queue_redraw()
		else:
			var prev: int = _hovered_landmark_id
			_hovered_landmark_id = _pick_landmark(mm.position)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hovered_landmark_id >= 0 else Control.CURSOR_ARROW
			if prev != _hovered_landmark_id:
				queue_redraw()


func _zoom_at(screen_pos: Vector2, factor: float) -> void:
	var old_z: float = cam_zoom
	cam_zoom = clampf(cam_zoom * factor, 0.58, 2.2)
	var world_pt: Vector2 = (screen_pos - cam_offset) / old_z
	cam_offset = screen_pos - world_pt * cam_zoom
	queue_redraw()


func _pick_landmark(pos: Vector2) -> int:
	var best_id: int = -1
	for lid in _landmark_rects.keys():
		var r: Rect2 = _landmark_rects[lid]
		if r.has_point(pos):
			best_id = int(lid)
	return best_id


func _draw() -> void:
	# 明快日间商业沙盘背景渐变
	draw_rect(Rect2(Vector2.ZERO, size), Color("#DCE9F7"), true)
	draw_rect(Rect2(Vector2(0, size.y * 0.55), Vector2(size.x, size.y * 0.45)), Color("#E8F2EC"), true)

	if data == null or state == null or data.city_grid.is_empty():
		return

	var font: Font = ThemeFactory.get_cjk_font()
	var cols: int = data.city_cols
	var rows: int = data.city_rows

	# 建立地标位置索引与己方网点索引
	var lm_by_origin: Dictionary = {}
	for lm in data.landmarks:
		lm_by_origin["%d,%d" % [int(lm["col"]), int(lm["row"])]] = lm
	var owned_by_lm: Dictionary = {}
	for s in state.owned_sites:
		owned_by_lm[int(s.get("landmark_id", -1))] = s

	_landmark_rects.clear()

	# Pass 1: 绘制 26×32 地面、道路、园林水系
	for r in range(rows):
		var row_arr: Array = data.city_grid[r]
		for c in range(cols):
			var cell: Array = row_arr[c]
			var bid: int = int(cell[0])
			var center: Vector2 = _iso_to_screen(_grid_to_iso(float(c), float(r)))
			if center.x < -120.0 or center.x > size.x + 120.0 or center.y < -120.0 or center.y > size.y + 120.0:
				continue
			var tile_col: Color = Color("#D6EAD8") # 明快浅草地
			if bid in [41, 42]:
				tile_col = Color("#64748B") # 现代柏油主干道
			elif bid in [31, 33, 34, 35]:
				tile_col = Color("#7DD3FC") # 清透园林水系
			elif bid == 59:
				tile_col = Color("#E2E8F0") # 海淀地标广场石砖
			elif bid >= 1 and bid <= 28:
				tile_col = Color("#E5E7EB") # 建筑基座广场
			elif (c + r) % 2 == 0:
				tile_col = Color("#CEE6D1")

			_draw_iso_diamond(center, TILE_W * cam_zoom, TILE_H * cam_zoom, tile_col, Color(1, 1, 1, 0.25))
			# 主干道中线
			if bid in [41, 42] and cam_zoom >= 0.7:
				draw_line(center - Vector2(6 * cam_zoom, 3 * cam_zoom), center + Vector2(6 * cam_zoom, 3 * cam_zoom), Color(1, 1, 1, 0.65), maxf(1.0, 1.4 * cam_zoom))

	# Pass 2: 按斜向深度排序绘制所有 2.5D 立体建筑（确保完美遮挡关系）
	var draw_list: Array = []
	for r in range(rows):
		var row_arr: Array = data.city_grid[r]
		for c in range(cols):
			var cell: Array = row_arr[c]
			var bid: int = int(cell[0])
			var sub: int = int(cell[1])
			if sub != 0:
				continue
			if bid == 32 or bid in [41, 42, 31, 33, 34, 35]:
				continue
			draw_list.append({"c": c, "r": r, "bid": bid, "depth": c + r})

	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["depth"]) < int(b["depth"]))

	var label_queue: Array = []
	for item in draw_list:
		var c: int = int(item["c"])
		var r: int = int(item["r"])
		var bid: int = int(item["bid"])
		var bdef: Dictionary = data.block_defs.get(str(bid), {})
		var bw: int = maxi(1, int(bdef.get("width", 1)))
		var bh: int = maxi(1, int(bdef.get("height", 1)))
		var floors: int = int(bdef.get("floors", 4))
		var key: String = "%d,%d" % [c, r]
		var lm: Dictionary = lm_by_origin.get(key, {})
		var is_lm: bool = not lm.is_empty()
		var lm_id: int = int(lm.get("id", -1)) if is_lm else -1
		var owned_site: Dictionary = owned_by_lm.get(lm_id, {}) if is_lm else {}
		var is_hovered: bool = is_lm and lm_id == _hovered_landmark_id

		var base_c: float = float(c) + float(bw - 1) * 0.5
		var base_r: float = float(r) + float(bh - 1) * 0.5
		var scr: Vector2 = _iso_to_screen(_grid_to_iso(base_c, base_r))
		if scr.x < -180.0 or scr.x > size.x + 180.0 or scr.y < -180.0 or scr.y > size.y + 180.0:
			continue

		var footprint_w: float = TILE_W * float(maxi(bw, bh)) * 0.78 * cam_zoom
		var footprint_h: float = TILE_H * float(maxi(bw, bh)) * 0.78 * cam_zoom
		var height_px: float = (18.0 + float(floors) * 3.4) * cam_zoom
		if bid == 59:
			height_px = 54.0 * cam_zoom

		var top_col: Color = Color("#F8FAFC")
		var left_col: Color = Color("#93C5FD")
		var right_col: Color = Color("#60A5FA")
		if bid == 59:
			top_col = Color("#FEF3C7")
			left_col = Color("#F59E0B")
			right_col = Color("#D97706")
		elif bid >= 1 and bid <= 4:
			top_col = Color("#E2E8F0")
			left_col = Color("#94A3B8")
			right_col = Color("#64748B")
		elif not owned_site.is_empty():
			top_col = Color("#D1FAE5")
			left_col = Color("#10B981")
			right_col = Color("#059669")
		elif is_lm:
			top_col = Color("#EFF6FF")
			left_col = Color("#3B82F6")
			right_col = Color("#1D4ED8")
		elif bid >= 43:
			top_col = Color("#F3E8FF")
			left_col = Color("#A78BFA")
			right_col = Color("#7C3AED")

		if is_hovered:
			top_col = top_col.lightened(0.18)
			left_col = left_col.lightened(0.16)
			right_col = right_col.lightened(0.16)

		_draw_iso_building(scr, footprint_w, footprint_h, height_px, top_col, left_col, right_col, is_hovered)

		if is_lm:
			var hit_rect: Rect2 = Rect2(scr.x - footprint_w * 0.6, scr.y - height_px - 36.0 * cam_zoom, footprint_w * 1.2, height_px + footprint_h * 0.8 + 36.0 * cam_zoom)
			_landmark_rects[lm_id] = hit_rect
			label_queue.append({
				"lm": lm,
				"owned": owned_site,
				"pos": Vector2(scr.x, scr.y - height_px - 14.0 * cam_zoom),
				"hovered": is_hovered,
			})

	# Pass 3: 绘制 14 座地标写字楼悬浮名牌（总在最顶层防遮挡）
	for lq in label_queue:
		var lm: Dictionary = lq["lm"]
		var owned: Dictionary = lq["owned"]
		var pos: Vector2 = lq["pos"]
		var hovered: bool = bool(lq["hovered"])
		var title: String = String(lm.get("name", ""))
		var badge_col: Color = ThemeFactory.COL_PRIMARY
		if not owned.is_empty():
			var role_s: String = String(EstateSim.ROLE_LABELS.get(String(owned.get("role", "hq")), "据点"))
			var tag: String = "自有" if String(owned.get("mode", "")) == "owned" else "Lv.%d" % int(owned.get("level", 1))
			title = "★ %s [%s·%s]" % [title, role_s, tag]
			badge_col = ThemeFactory.COL_GREEN_DARK if String(owned.get("mode", "")) == "rent" else ThemeFactory.COL_AMBER_HOVER
		elif hovered:
			badge_col = ThemeFactory.COL_PRIMARY_HOVER

		var fsize: int = 12 if cam_zoom >= 0.85 else 10
		var txt_sz: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var pill: Rect2 = Rect2(pos.x - txt_sz.x * 0.5 - 8.0, pos.y - txt_sz.y - 6.0, txt_sz.x + 16.0, txt_sz.y + 8.0)
		draw_rect(pill, Color(1, 1, 1, 0.94) if not hovered else badge_col, true)
		draw_rect(pill, badge_col, false, 1.8 if (hovered or not owned.is_empty()) else 1.0)
		draw_string(font, Vector2(pill.position.x + 8.0, pill.position.y + txt_sz.y + 1.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE if hovered else ThemeFactory.COL_TEXT)
		# 扩展点击热区包含名牌
		var lid2: int = int(lm.get("id", -1))
		if _landmark_rects.has(lid2):
			_landmark_rects[lid2] = (_landmark_rects[lid2] as Rect2).merge(pill)

	# Pass 4: 悬浮楼盘提示卡（左下角）
	if _hovered_landmark_id >= 0 and data.landmarks_by_id.has(_hovered_landmark_id):
		var hlm: Dictionary = data.landmarks_by_id[_hovered_landmark_id]
		var hown: Dictionary = owned_by_lm.get(_hovered_landmark_id, {})
		var tip_rect: Rect2 = Rect2(18, size.y - 108, 360, 88)
		draw_rect(tip_rect, Color(1, 1, 1, 0.95), true)
		draw_rect(tip_rect, ThemeFactory.COL_PRIMARY, false, 2.0)
		draw_string(font, tip_rect.position + Vector2(14, 24), "%s  (%d层 · 工位 %d)" % [String(hlm["name"]), int(hlm["floors"]), int(hlm["staff_capacity"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ThemeFactory.COL_TEXT)
		var sub_line: String = "月租 %s  |  买断 %s  |  门店月销基线 %d台" % [ThemeFactory.fmt_money(int(hlm["monthly_rent"])), ThemeFactory.fmt_money(int(hlm["buy_price"])), int(hlm["store_capacity"])]
		draw_string(font, tip_rect.position + Vector2(14, 48), sub_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_MUTED)
		var hint_line: String = "点击管理已入驻网点（扩建/买断）" if not hown.is_empty() else "点击立即入驻租楼或买断产权"
		draw_string(font, tip_rect.position + Vector2(14, 72), hint_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_PRIMARY)

	# Pass 5: 右下角操作提示
	var ctrl_hint: String = "中关村 26×32 实景沙盘  |  滚轮缩放 · 拖拽平移 · 点击写字楼入驻/扩建"
	var hsz: Vector2 = font.get_string_size(ctrl_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	var hrect: Rect2 = Rect2(size.x - hsz.x - 32, size.y - 36, hsz.x + 20, 26)
	draw_rect(hrect, Color(1, 1, 1, 0.86), true)
	draw_rect(hrect, ThemeFactory.COL_BORDER, false, 1.0)
	draw_string(font, hrect.position + Vector2(10, 18), ctrl_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_MUTED)

	# Pass 6: 月度结算飘字
	for fl in _floaters:
		var prog: float = float(fl["age"]) / float(fl["ttl"])
		var fp: Vector2 = _iso_to_screen(fl["iso"]) + Vector2(0, -prog * 44.0)
		var col: Color = fl["color"]
		col.a = clampf(1.3 - prog * 1.2, 0.0, 1.0)
		draw_string(font, fp, String(fl["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)


func _draw_iso_diamond(c: Vector2, w: float, h: float, fill: Color, stroke: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(c.x, c.y - h * 0.5),
		Vector2(c.x + w * 0.5, c.y),
		Vector2(c.x, c.y + h * 0.5),
		Vector2(c.x - w * 0.5, c.y),
	])
	draw_colored_polygon(pts, fill)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), stroke, 1.0)


func _draw_iso_building(c: Vector2, w: float, h: float, height: float, top_c: Color, left_c: Color, right_c: Color, highlight: bool) -> void:
	var hw: float = w * 0.5
	var hh: float = h * 0.5
	# 地面柔影
	var shadow_pts: PackedVector2Array = PackedVector2Array([
		Vector2(c.x + 5, c.y - hh + 4),
		Vector2(c.x + hw + 10, c.y + 4),
		Vector2(c.x + 5, c.y + hh + 5),
		Vector2(c.x - hw + 5, c.y + 4),
	])
	draw_colored_polygon(shadow_pts, Color(0.06, 0.12, 0.24, 0.14))

	var b_l: Vector2 = Vector2(c.x - hw, c.y)
	var b_b: Vector2 = Vector2(c.x, c.y + hh)
	var b_r: Vector2 = Vector2(c.x + hw, c.y)

	var t_t: Vector2 = Vector2(c.x, c.y - hh - height)
	var t_r: Vector2 = Vector2(c.x + hw, c.y - height)
	var t_b: Vector2 = Vector2(c.x, c.y + hh - height)
	var t_l: Vector2 = Vector2(c.x - hw, c.y - height)

	draw_colored_polygon(PackedVector2Array([t_l, t_b, b_b, b_l]), left_c)
	draw_colored_polygon(PackedVector2Array([t_b, t_r, b_r, b_b]), right_c)
	draw_colored_polygon(PackedVector2Array([t_t, t_r, t_b, t_l]), top_c)

	# 现代玻璃窗格线条
	var bands: int = clampi(int(height / 11.0), 1, 7)
	for i in range(1, bands):
		var frac: float = float(i) / float(bands)
		var y_off: float = height * frac
		draw_line(Vector2(t_l.x + 3, t_l.y + y_off), Vector2(t_b.x - 2, t_b.y + y_off), Color(1, 1, 1, 0.35), 1.0)
		draw_line(Vector2(t_b.x + 2, t_b.y + y_off), Vector2(t_r.x - 3, t_r.y + y_off), Color(1, 1, 1, 0.22), 1.0)

	var outline: Color = ThemeFactory.COL_AMBER if highlight else Color(0.1, 0.18, 0.32, 0.35)
	var ow: float = 2.4 if highlight else 1.0
	draw_polyline(PackedVector2Array([t_t, t_r, b_r, b_b, b_l, t_l, t_t]), outline, ow)
