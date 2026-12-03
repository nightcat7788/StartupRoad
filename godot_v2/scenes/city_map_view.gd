class_name CityMapView
extends Control

signal landmark_clicked(landmark_id: int)

const TILE_W: float = 58.0
const TILE_H: float = 30.0

var data: DataLoader = null
var state: GameState = null

var cam_offset: Vector2 = Vector2.ZERO
var _target_offset: Vector2 = Vector2.ZERO
var _lerp_cam: bool = false
var cam_zoom: float = 1.08
var _dragging: bool = false
var _drag_moved: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
var _hovered_landmark_id: int = -1
var _selected_landmark_id: int = -1
var _landmark_rects: Dictionary = {}
var _floaters: Array = []
var _particles: Array = []
var _cars: Array = []
var _road_cells: Dictionary = {}
var _road_adj: Dictionary = {}
var _car_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _trees: Array = []
var _anim_t: float = 0.0
var _centered_once: bool = false

var _pill_style_normal: StyleBoxFlat = null
var _pill_style_hover: StyleBoxFlat = null
var _pill_style_owned: StyleBoxFlat = null
var _pill_style_gold: StyleBoxFlat = null
var _pill_style_rival: StyleBoxFlat = null
var _ctrl_bar: PanelContainer = null


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pill_style_normal = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.94), Color("#94A3B8"), 12, 1, 10, 4, 4)
	_pill_style_hover = ThemeFactory.make_box(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, 12, 1, 10, 4, 6)
	_pill_style_owned = ThemeFactory.make_box(Color("#ECFDF5"), ThemeFactory.COL_GREEN_DARK, 12, 2, 10, 4, 5)
	_pill_style_gold = ThemeFactory.make_box(Color("#FFFBEB"), ThemeFactory.COL_AMBER_HOVER, 12, 2, 10, 4, 5)
	_pill_style_rival = ThemeFactory.make_box(Color("#FEF2F2"), Color("#E11D48"), 12, 1, 10, 4, 4)
	_build_map_controls()


func _build_map_controls() -> void:
	var bot_row: HBoxContainer = HBoxContainer.new()
	bot_row.anchor_left = 0.0
	bot_row.anchor_top = 1.0
	bot_row.anchor_bottom = 1.0
	bot_row.offset_left = 18
	bot_row.offset_top = -126
	bot_row.offset_bottom = -84
	bot_row.add_theme_constant_override("separation", 10)
	bot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_row)

	_ctrl_bar = PanelContainer.new()
	_ctrl_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_BORDER, 12, 1, 9, 5, 10))
	bot_row.add_child(_ctrl_bar)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	_ctrl_bar.add_child(hb)

	var b_hq: Button = Button.new()
	b_hq.text = "回总部"
	b_hq.custom_minimum_size = Vector2(66, 28)
	b_hq.add_theme_font_size_override("font_size", 12)
	ThemeFactory.style_hud_button(b_hq, ThemeFactory.COL_GOLD, 8)
	UiWidgets.attach_button_juice(b_hq)
	b_hq.pressed.connect(func() -> void: center_on_player_hq(true))
	hb.add_child(b_hq)

	var b_in: Button = Button.new()
	b_in.text = "放大 +"
	b_in.custom_minimum_size = Vector2(68, 28)
	b_in.add_theme_font_size_override("font_size", 12)
	ThemeFactory.style_hud_button(b_in, ThemeFactory.COL_PRIMARY, 8)
	UiWidgets.attach_button_juice(b_in)
	b_in.pressed.connect(func() -> void: _zoom_at(size * 0.5, 1.18))
	hb.add_child(b_in)

	var b_out: Button = Button.new()
	b_out.text = "缩小 −"
	b_out.custom_minimum_size = Vector2(68, 28)
	b_out.add_theme_font_size_override("font_size", 12)
	ThemeFactory.style_hud_button(b_out, ThemeFactory.COL_PRIMARY, 8)
	UiWidgets.attach_button_juice(b_out)
	b_out.pressed.connect(func() -> void: _zoom_at(size * 0.5, 0.85))
	hb.add_child(b_out)

	var b_reset: Button = Button.new()
	b_reset.text = "全景"
	b_reset.custom_minimum_size = Vector2(46, 28)
	b_reset.add_theme_font_size_override("font_size", 12)
	ThemeFactory.style_hud_button(b_reset, ThemeFactory.COL_TEAL, 8)
	UiWidgets.attach_button_juice(b_reset)
	b_reset.pressed.connect(func() -> void:
		cam_zoom = 0.72
		focus_on_grid(11.5, 11.5, true)
	)
	hb.add_child(b_reset)

	# 自适应紧贴控制条右侧的三色地标图例微胶囊（同属深海蓝金体系，绝对零重叠）
	var leg_bar: PanelContainer = PanelContainer.new()
	leg_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leg_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_BORDER, 12, 1, 12, 6, 8))
	bot_row.add_child(leg_bar)
	var lhb: HBoxContainer = HBoxContainer.new()
	lhb.add_theme_constant_override("separation", 12)
	lhb.alignment = BoxContainer.ALIGNMENT_CENTER
	leg_bar.add_child(lhb)
	for item in [
		{"t": "● 我方据点", "c": Color("#34D399")},
		{"t": "● 自有产权", "c": Color("#FBBF24")},
		{"t": "● 友商驻扎", "c": Color("#FB7185")},
	]:
		lhb.add_child(UiWidgets.make_label(String(item["t"]), 11, item["c"], true))


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	if _cars.is_empty():
		_init_ambient_props()
	if not _centered_once:
		center_on_player_hq(false)
		_centered_once = true
	queue_redraw()


func _init_ambient_props() -> void:
	_cars.clear()
	_trees.clear()
	_road_cells.clear()
	_road_adj.clear()
	if data == null or data.city_grid.is_empty():
		return
	_car_rng.seed = 19840530

	# 1. 从真实 city_grid 提取所有合法柏油马路与十字/T字路口（彻底杜绝车辆压草坪、下湖、穿楼）
	var raw_roads: Dictionary = {}
	for r in range(data.city_rows):
		var row_arr: Array = data.city_grid[r]
		for c in range(data.city_cols):
			var bid: int = int((row_arr[c] as Array)[0])
			if bid in [41, 42, 43, 49, 50, 53]:
				raw_roads[Vector2i(c, r)] = bid

	var dirs: Array = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for cell in raw_roads.keys():
		var bid: int = int(raw_roads[cell])
		if bid in [41, 42]:
			_road_cells[cell] = true
		else:
			var road_nbs: int = 0
			for d in dirs:
				var nb: Vector2i = (cell as Vector2i) + (d as Vector2i)
				if raw_roads.has(nb) and int(raw_roads[nb]) in [41, 42, 53]:
					road_nbs += 1
			if road_nbs >= 2:
				_road_cells[cell] = true

	# 构建连通邻接图并提取最大连通主干道网（128 格完整中关村井字大道）
	for cell in _road_cells.keys():
		var nbs: Array = []
		for d in dirs:
			var nb: Vector2i = (cell as Vector2i) + (d as Vector2i)
			if _road_cells.has(nb):
				nbs.append(nb)
		_road_adj[cell] = nbs

	var visited: Dictionary = {}
	var main_comp: Array = []
	for cell in _road_cells.keys():
		if visited.has(cell):
			continue
		var q: Array = [cell]
		visited[cell] = true
		var comp: Array = []
		while not q.is_empty():
			var cur_c: Vector2i = q.pop_front()
			comp.append(cur_c)
			for nb in _road_adj.get(cur_c, []):
				if not visited.has(nb):
					visited[nb] = true
					q.append(nb)
		if comp.size() > main_comp.size():
			main_comp = comp

	# 沿主干环路均匀投放 12 辆守交规、靠右行驶的 2.5D 立体车流
	var car_cols: Array = [Color("#FFFFFF"), Color("#38BDF8"), Color("#F59E0B"), Color("#EF4444"), Color("#10B981")]
	if main_comp.size() >= 4:
		var count: int = mini(12, main_comp.size() / 6)
		var stride: int = maxi(1, main_comp.size() / maxi(1, count))
		for i in range(count):
			var start_cell: Vector2i = main_comp[(i * stride) % main_comp.size()]
			var nbs: Array = _road_adj.get(start_cell, [])
			if nbs.is_empty():
				continue
			var next_cell: Vector2i = nbs[i % nbs.size()]
			_cars.append({
				"cur": start_cell,
				"nxt": next_cell,
				"t": fmod(float(i) * 0.27, 0.9),
				"spd": 0.95 + float(i % 4) * 0.16,
				"col": car_cols[i % car_cols.size()],
				"is_bus": (i % 3 == 0),
			})

	# 2. 在外环生态绿化带、双湖泊周边与街角空地雅致点缀行道树（绝不遮挡地标与道路）
	for r in range(data.city_rows):
		var row_arr: Array = data.city_grid[r]
		for c in range(data.city_cols):
			var bid: int = int((row_arr[c] as Array)[0])
			if bid != 32:
				continue
			var is_border: bool = (c == 0 or c == data.city_cols - 1 or r == 0 or r == data.city_rows - 1)
			var is_lake_park: bool = (r <= 4 and (c <= 4 or c >= 18))
			if (is_border and ((c + r) % 2 == 0)) or (is_lake_park and ((c + r) % 2 == 1)) or ((c * 19 + r * 29) % 11 == 0):
				_trees.append({"c": float(c) + 0.06, "r": float(r) - 0.04, "sz": 0.80 + float((c + r) % 3) * 0.12, "depth": float(c + r)})


func set_selected_landmark(lm_id: int) -> void:
	_selected_landmark_id = lm_id
	if lm_id >= 0 and data != null and data.landmarks_by_id.has(lm_id):
		var lm: Dictionary = data.landmarks_by_id[lm_id]
		focus_on_grid(float(lm["col"]) + 1.8, float(lm["row"]) + 0.5, true)
	queue_redraw()


func center_on_player_hq(smooth: bool = false) -> void:
	if data == null or state == null:
		return
	# 默认取景中关村中心黄金十字口与四大分区交汇处（开局一屏尽览起步总部、双螺旋广场、商业区与工业/科研边缘）
	var tc: float = 10.6
	var tr: float = 11.2
	if smooth and not state.owned_sites.is_empty():
		tc = clampf(float(state.owned_sites[0].get("col", 7)) + 1.5, 6.0, 17.0)
		tr = clampf(float(state.owned_sites[0].get("row", 7)) + 1.5, 6.0, 17.0)
	cam_zoom = 0.86 if not smooth else maxf(cam_zoom, 0.92)
	focus_on_grid(tc, tr, smooth)


func focus_on_grid(col: float, row: float, smooth: bool = true) -> void:
	var iso: Vector2 = _grid_to_iso(col, row)
	var view_sz: Vector2 = size if size.x > 100.0 else Vector2(1366.0, 760.0)
	var target: Vector2 = view_sz * 0.5 - iso * cam_zoom
	if smooth:
		_target_offset = target
		_lerp_cam = true
	else:
		cam_offset = target
		_lerp_cam = false
	queue_redraw()


func clear_floaters() -> void:
	_floaters.clear()
	_particles.clear()
	queue_redraw()


func spawn_burst_at_iso(iso_pos: Vector2, col: Color, count: int = GameFeelConfig.MAP_BURST_MEDIUM) -> void:
	for i in range(count):
		var ang: float = (TAU * float(i) / float(maxi(1, count))) + _car_rng.randf_range(-0.22, 0.22)
		var spd: float = _car_rng.randf_range(38.0, 96.0)
		_particles.append({
			"iso": iso_pos,
			"off": Vector2(0.0, -48.0),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd * 0.55 - _car_rng.randf_range(28.0, 62.0)),
			"col": col.lightened(_car_rng.randf_range(0.0, 0.28)),
			"sz": _car_rng.randf_range(2.2, 4.2),
			"age": 0.0,
			"ttl": _car_rng.randf_range(0.55, 0.95),
		})


func spawn_turn_floaters(events: Array) -> void:
	_floaters.clear()
	if state == null or state.owned_sites.is_empty():
		return
	var hq: Dictionary = state.owned_sites[0]
	var base_iso: Vector2 = _grid_to_iso(float(hq.get("col", 7)) + 0.5, float(hq.get("row", 7)) + 0.5)
	var idx: int = 0
	for ev in events:
		var t: String = String(ev.get("type", ""))
		if t == "store_sales":
			var amt: int = int(ev.get("amount", 0))
			_floaters.append({"iso": base_iso, "dy": -128.0 - float(idx) * 34.0, "text": "+%s 门店回款" % ThemeFactory.fmt_money(amt), "color": ThemeFactory.COL_GREEN_DARK, "age": 0.0, "ttl": 2.1})
			if amt >= 35000:
				spawn_burst_at_iso(base_iso, ThemeFactory.COL_GREEN, GameFeelConfig.MAP_BURST_SMALL)
			idx += 1
		elif t == "research_completed":
			_floaters.append({"iso": base_iso, "dy": -128.0 - float(idx) * 34.0, "text": "自研上市 · %s" % String(ev.get("title", "")), "color": ThemeFactory.COL_PRIMARY, "age": 0.0, "ttl": 2.4})
			spawn_burst_at_iso(base_iso, ThemeFactory.COL_PRIMARY, GameFeelConfig.MAP_BURST_MEDIUM)
			idx += 1
		elif t in ["milestone_reached", "feature_unlocked", "annual_award"]:
			spawn_burst_at_iso(base_iso, ThemeFactory.COL_AMBER, GameFeelConfig.MAP_BURST_HEAVY)
		elif t == "fixed_expense":
			var amt2: int = int(ev.get("amount", 0))
			if amt2 < 0:
				_floaters.append({"iso": base_iso, "dy": -128.0 - float(idx) * 34.0, "text": "%s 固定支出" % ThemeFactory.fmt_money(amt2), "color": ThemeFactory.COL_RED_DARK, "age": 0.0, "ttl": 1.9})
				idx += 1


func _process(delta: float) -> void:
	_anim_t += delta
	if _lerp_cam:
		cam_offset = cam_offset.lerp(_target_offset, minf(1.0, delta * 9.0))
		if cam_offset.distance_to(_target_offset) < 1.0:
			cam_offset = _target_offset
			_lerp_cam = false
	for car in _cars:
		var t_next: float = float(car["t"]) + float(car["spd"]) * delta
		while t_next >= 1.0:
			t_next -= 1.0
			var prev_cell: Vector2i = car["cur"]
			var cur_cell: Vector2i = car["nxt"]
			var nbs: Array = _road_adj.get(cur_cell, [])
			if nbs.is_empty():
				break
			var forward: Array = []
			for nb in nbs:
				if (nb as Vector2i) != prev_cell:
					forward.append(nb)
			var chosen: Vector2i = prev_cell
			if not forward.is_empty():
				var straight_cell: Vector2i = cur_cell + (cur_cell - prev_cell)
				if forward.has(straight_cell) and (forward.size() == 1 or _car_rng.randf() < 0.72):
					chosen = straight_cell
				else:
					chosen = forward[_car_rng.randi_range(0, forward.size() - 1)]
			car["cur"] = cur_cell
			car["nxt"] = chosen
		car["t"] = t_next
	if not _floaters.is_empty():
		var alive: Array = []
		for f in _floaters:
			f["age"] = float(f["age"]) + delta
			if float(f["age"]) < float(f["ttl"]):
				alive.append(f)
		_floaters = alive
	if not _particles.is_empty():
		var alive_p: Array = []
		for pt in _particles:
			pt["age"] = float(pt["age"]) + delta
			if float(pt["age"]) < float(pt["ttl"]):
				var vel: Vector2 = pt["vel"]
				pt["off"] = (pt["off"] as Vector2) + vel * delta
				pt["vel"] = vel + Vector2(0.0, 140.0) * delta
				alive_p.append(pt)
		_particles = alive_p
	if visible:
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
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_lerp_cam = false
				_last_mouse = mb.position
			else:
				var was_click: bool = _dragging and not _drag_moved and mb.button_index == MOUSE_BUTTON_LEFT
				_dragging = false
				if was_click:
					var hit_id: int = _pick_landmark(mb.position)
					if hit_id >= 0:
						_selected_landmark_id = hit_id
						landmark_clicked.emit(hit_id)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _dragging:
			var dv: Vector2 = mm.position - _last_mouse
			if dv.length() > 3.0:
				_drag_moved = true
			cam_offset += dv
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
	cam_zoom = clampf(cam_zoom * factor, 0.58, 2.1)
	var world_pt: Vector2 = (screen_pos - cam_offset) / old_z
	cam_offset = screen_pos - world_pt * cam_zoom
	_lerp_cam = false
	queue_redraw()


func _pick_landmark(pos: Vector2) -> int:
	var best_id: int = -1
	for lid in _landmark_rects.keys():
		if (_landmark_rects[lid] as Rect2).has_point(pos):
			best_id = int(lid)
	return best_id


func _draw() -> void:
	# 柔和四季日间天际渐变画布（春明/夏翠/北京金秋/冬晴）
	var m_cur: int = state.month if state != null else 3
	var sky_top: Color = Color("#D5E9FA")
	var sky_bot: Color = Color("#E8F5EE")
	var grass_a: Color = Color("#CBE6CF")
	var grass_b: Color = Color("#C2E0C7")
	var is_autumn: bool = (m_cur >= 9 and m_cur <= 11)
	if is_autumn:
		sky_top = Color("#DCEAF7")
		sky_bot = Color("#F5EFE0")
		grass_a = Color("#D7E2BF")
		grass_b = Color("#CFDBB5")
	elif m_cur == 12 or m_cur <= 2:
		sky_top = Color("#D6E5F3")
		sky_bot = Color("#EBF2F7")
		grass_a = Color("#D2E2DC")
		grass_b = Color("#C9DBD4")
	draw_colored_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		sky_top
	)
	var bands: int = 8
	for b in range(bands):
		var y0: float = size.y * float(b) / float(bands)
		var h0: float = size.y / float(bands) + 1.0
		var c: Color = sky_top.lerp(sky_bot, float(b) / float(bands))
		draw_rect(Rect2(0, y0, size.x, h0), c, true)

	if data == null or state == null or data.city_grid.is_empty():
		return

	var font: Font = ThemeFactory.get_cjk_font()
	var bold_font: Font = ThemeFactory.get_bold_font()
	var cols: int = data.city_cols
	var rows: int = data.city_rows

	var lm_by_origin: Dictionary = {}
	for lm in data.landmarks:
		lm_by_origin["%d,%d" % [int(lm["col"]), int(lm["row"])]] = lm
	var owned_by_lm: Dictionary = {}
	for s in state.owned_sites:
		owned_by_lm[int(s.get("landmark_id", -1))] = s

	_landmark_rects.clear()

	# 城市地块底板（带柔和厚边阴影）
	var p_top: Vector2 = _iso_to_screen(_grid_to_iso(-0.5, -0.5))
	var p_right: Vector2 = _iso_to_screen(_grid_to_iso(float(cols) - 0.5, -0.5))
	var p_bot: Vector2 = _iso_to_screen(_grid_to_iso(float(cols) - 0.5, float(rows) - 0.5))
	var p_left: Vector2 = _iso_to_screen(_grid_to_iso(-0.5, float(rows) - 0.5))
	var slab_d: Vector2 = Vector2(0, 14.0 * cam_zoom)
	draw_colored_polygon(PackedVector2Array([p_left, p_bot, p_bot + slab_d, p_left + slab_d]), Color("#94B3A4"))
	draw_colored_polygon(PackedVector2Array([p_bot, p_right, p_right + slab_d, p_bot + slab_d]), Color("#7B9E8E"))

	# Pass 1: 地表、道路、水系波纹、广场
	for r in range(rows):
		var row_arr: Array = data.city_grid[r]
		for c in range(cols):
			var bid: int = int((row_arr[c] as Array)[0])
			var ctr: Vector2 = _iso_to_screen(_grid_to_iso(float(c), float(r)))
			if ctr.x < -140.0 or ctr.x > size.x + 140.0 or ctr.y < -140.0 or ctr.y > size.y + 140.0:
				continue
			var tile_col: Color = grass_a if (c + r) % 2 == 0 else grass_b
			var stroke_col: Color = Color(1, 1, 1, 0.20)
			var is_road_tile: bool = _road_cells.has(Vector2i(c, r))
			if is_road_tile:
				tile_col = Color("#475569")
				stroke_col = Color("#64748B")
			elif bid in [31, 33, 34, 35, 44, 47, 51, 52]:
				tile_col = Color("#5EC0F0") if (c + r) % 2 == 0 else Color("#4BB2E6")
				stroke_col = Color(1, 1, 1, 0.32)
			elif bid == 59:
				tile_col = Color("#F8FAFC")
				stroke_col = ThemeFactory.COL_PRIMARY.lightened(0.45)
			elif bid in [1, 2, 3, 4, 63]:
				# 西区工业制造基地：浅石板混凝土广场
				tile_col = Color("#DCE4EC")
				stroke_col = Color("#B8C7D6")
			elif bid in [14, 17, 24, 26, 28, 64]:
				# 东南商业卖场区：暖米金商业步行广场
				tile_col = Color("#F6EEE0")
				stroke_col = Color("#DECBA8")
			elif bid in [22, 23, 62]:
				# 东北学院路科研软件园：蓝灰花岗岩科研园区
				tile_col = Color("#E4EFFA")
				stroke_col = Color("#BBD3EC")
			elif (bid >= 11 and bid <= 28) or bid == 61:
				# 中央海淀商办大道：现代象牙灰商办广场
				tile_col = Color("#EEF2F7")
				stroke_col = Color("#CBD5E1")

			_draw_iso_diamond(ctr, TILE_W * cam_zoom, TILE_H * cam_zoom, tile_col, stroke_col)

			# 道路中心双虚线与十字/T字路口斑马线
			if bid == 41 and cam_zoom >= 0.68:
				draw_line(ctr - Vector2(8 * cam_zoom, -4.0 * cam_zoom), ctr + Vector2(8 * cam_zoom, -4.0 * cam_zoom), Color(1, 0.96, 0.80, 0.78), maxf(1.2, 1.6 * cam_zoom))
			elif bid == 42 and cam_zoom >= 0.68:
				draw_line(ctr - Vector2(8 * cam_zoom, 4.0 * cam_zoom), ctr + Vector2(8 * cam_zoom, 4.0 * cam_zoom), Color(1, 0.96, 0.80, 0.78), maxf(1.2, 1.6 * cam_zoom))
			elif is_road_tile and bid in [49, 50, 53] and cam_zoom >= 0.68:
				for zi in range(-1, 2):
					var zoff: Vector2 = Vector2(float(zi) * 5.0 * cam_zoom, float(zi) * 2.5 * cam_zoom)
					draw_line(ctr + zoff - Vector2(5 * cam_zoom, -2.5 * cam_zoom), ctr + zoff + Vector2(5 * cam_zoom, -2.5 * cam_zoom), Color(1, 1, 1, 0.72), maxf(1.2, 1.5 * cam_zoom))
			# 水面微光波纹
			elif bid in [31, 33, 34, 35] and ((c + r) % 3 == 0):
				var wave: float = sin(_anim_t * 2.2 + float(c + r)) * 2.5 * cam_zoom
				draw_line(ctr + Vector2(-7 * cam_zoom + wave, 0), ctr + Vector2(5 * cam_zoom + wave, 0), Color(1, 1, 1, 0.58), maxf(1.0, 1.3 * cam_zoom))

	# 城市 2.5D 立体等距车流（严格沿真实沥青四向路网 + 等距右侧靠边分道 + 车头/风挡/车灯 100% 对齐行驶方向）
	for car in _cars:
		var c_from: Vector2i = car["cur"]
		var c_to: Vector2i = car["nxt"]
		var step_i: Vector2i = c_to - c_from
		if step_i == Vector2i.ZERO:
			continue
		var frac: float = float(car["t"])
		# 网格空间右侧法线（中国靠右通行，严格与等距道路边缘平行）
		var right_g: Vector2 = Vector2(-float(step_i.y), float(step_i.x))
		var gc: float = lerpf(float(c_from.x), float(c_to.x), frac) + right_g.x * 0.17
		var gr: float = lerpf(float(c_from.y), float(c_to.y), frac) + right_g.y * 0.17
		var cp: Vector2 = _iso_to_screen(_grid_to_iso(gc, gr))
		if cp.x < -40.0 or cp.x > size.x + 40.0 or cp.y < -40.0 or cp.y > size.y + 40.0:
			continue
		_draw_iso_car(gc, gr, step_i, car["col"], bool(car.get("is_bus", false)))

	# Pass 2: 建筑 + 行道树深度排序绘制
	var draw_list: Array = []
	for tr_it in _trees:
		draw_list.append({"kind": "tree", "c": tr_it["c"], "r": tr_it["r"], "sz": tr_it["sz"], "depth": float(tr_it["depth"])})
	for r in range(rows):
		var row_arr: Array = data.city_grid[r]
		for c in range(cols):
			var cell: Array = row_arr[c]
			var bid: int = int(cell[0])
			var sub: int = int(cell[1])
			if sub != 0 or bid in [32, 31, 33, 34, 35] or (bid >= 41 and bid <= 53):
				continue
			draw_list.append({"kind": "bldg", "c": c, "r": r, "bid": bid, "depth": float(c + r) + 0.2})

	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["depth"]) < float(b["depth"]))

	var tree_green_tex: Texture2D = ThemeFactory.get_prop_tex("prop_tree_green")
	var tree_ginkgo_tex: Texture2D = ThemeFactory.get_prop_tex("prop_tree_ginkgo")
	var fountain_tex: Texture2D = ThemeFactory.get_prop_tex("prop_fountain")
	var label_queue: Array = []
	for item in draw_list:
		if String(item["kind"]) == "tree":
			var tp: Vector2 = _iso_to_screen(_grid_to_iso(float(item["c"]), float(item["r"])))
			if tp.x > -48 and tp.x < size.x + 48 and tp.y > -48 and tp.y < size.y + 48:
				var use_ginkgo: bool = is_autumn or (int(round(float(item["depth"]))) % 4 == 0)
				var t_tex: Texture2D = tree_ginkgo_tex if (use_ginkgo and tree_ginkgo_tex != null) else tree_green_tex
				if t_tex != null:
					var tsz_px: float = 34.0 * float(item["sz"]) * cam_zoom
					draw_circle(tp + Vector2(2.0 * cam_zoom, 2.0 * cam_zoom), tsz_px * 0.28, Color(0.05, 0.14, 0.08, 0.16))
					draw_texture_rect(t_tex, Rect2(tp.x - tsz_px * 0.5, tp.y - tsz_px * 0.84, tsz_px, tsz_px), false)
				else:
					_draw_tree(tp, float(item["sz"]) * cam_zoom)
			continue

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
		var is_hov: bool = is_lm and lm_id == _hovered_landmark_id
		var is_sel: bool = is_lm and lm_id == _selected_landmark_id

		var base_c: float = float(c) + float(bw - 1) * 0.5
		var base_r: float = float(r) + float(bh - 1) * 0.5
		var scr: Vector2 = _iso_to_screen(_grid_to_iso(base_c, base_r))
		if scr.x < -200.0 or scr.x > size.x + 200.0 or scr.y < -200.0 or scr.y > size.y + 200.0:
			continue

		var fw: float = TILE_W * float(maxi(bw, bh)) * 0.78 * cam_zoom
		var fh: float = TILE_H * float(maxi(bw, bh)) * 0.78 * cam_zoom

		# 己方据点脉冲光圈
		if not owned_site.is_empty() or is_sel:
			var pulse: float = 1.0 + sin(_anim_t * 3.5) * 0.06
			var ring_col: Color = ThemeFactory.COL_AMBER if is_sel else ThemeFactory.COL_GREEN
			_draw_iso_diamond(scr, fw * 1.32 * pulse, fh * 1.32 * pulse, Color(ring_col.r, ring_col.g, ring_col.b, 0.22), ring_col)

		# 低矮雅致的 2.5D 街区配套建筑（61..64），绝不用摩天楼贴图喧宾夺主！
		if bid >= 61 and bid <= 64 and not is_lm:
			_draw_context_block(float(c), float(r), bid)
			continue

		if bid >= 43 and bid != 59 and not is_lm:
			# 街角现代喷泉小广场与银杏/绿树丛
			_draw_iso_diamond(scr, fw * 0.92, fh * 0.92, Color("#EAF1F8"), Color("#CBD5E1"))
			if fountain_tex != null and ((c + r) % 2 == 0):
				var fsz: float = 42.0 * cam_zoom
				draw_texture_rect(fountain_tex, Rect2(scr.x - fsz * 0.5, scr.y - fsz * 0.65, fsz, fsz), false)
			elif tree_green_tex != null:
				var csz: float = 34.0 * cam_zoom
				draw_texture_rect(tree_ginkgo_tex if is_autumn else tree_green_tex, Rect2(scr.x - csz * 0.5, scr.y - csz * 0.82, csz, csz), false)
			else:
				_draw_tree(scr + Vector2(-5 * cam_zoom, 2 * cam_zoom), 0.78 * cam_zoom)
			continue

		var lm_open: bool = (not is_lm) or state == null or EstateSim.is_landmark_open(lm, state.year)
		if is_lm and not lm_open:
			# 未竣工未来地标：绘制真实 2.5D 规划施工工地（围挡 + 混凝土基座 + 黄色塔吊）而非幽灵成品楼！
			_draw_construction_site(base_c, base_r, is_hov or is_sel)
			var hit_c: Rect2 = Rect2(scr.x - fw * 0.78, scr.y - 64.0 * cam_zoom, fw * 1.56, fh * 1.45 + 64.0 * cam_zoom)
			_landmark_rects[lm_id] = hit_c
			if is_hov or is_sel:
				label_queue.append({
					"lm": lm,
					"owned": owned_site,
					"open": false,
					"pos": Vector2(scr.x, scr.y - 54.0 * cam_zoom),
					"priority": 3,
					"hovered": true,
				})
			continue

		var tex: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm) if is_lm else ThemeFactory.get_building_tex_for_block(bid, c * 7 + r * 13)
		var floor_scale: float = clampf(0.84 + float(int(lm.get("floors", 12))) * 0.014, 0.88, 1.22) if is_lm else 1.0
		var sprite_sz: float = (132.0 if bid == 59 else (136.0 * floor_scale if is_lm else 66.0)) * cam_zoom
		if tex != null:
			# 柔影接地垫 + 悬停微抬升手感反馈（per game-feel-craft）
			var lift_y: float = -GameFeelConfig.MAP_HOVER_LIFT_PX * cam_zoom if (is_lm and (is_hov or is_sel)) else 0.0
			draw_circle(scr + Vector2(3.0 * cam_zoom, 5.0 * cam_zoom), sprite_sz * 0.30, Color(0.06, 0.14, 0.24, 0.18 if (is_hov or is_sel) else 0.15))
			var dst_r: Rect2 = Rect2(scr.x - sprite_sz * 0.5, scr.y - sprite_sz * 0.78 + fh * 0.30 + lift_y, sprite_sz, sprite_sz)
			var mod_c: Color = Color(1.10, 1.10, 1.10, 1.0) if (is_hov or is_sel) else Color.WHITE
			draw_texture_rect(tex, dst_r, false, mod_c)
		else:
			var h_px: float = (20.0 + float(floors) * 3.6) * cam_zoom
			var pal: Dictionary = _building_palette(bid, is_lm, owned_site, is_hov or is_sel)
			_draw_modern_building(scr, fw, fh, h_px, pal, floors, is_hov or is_sel)

		if is_lm:
			var label_y: float = scr.y - sprite_sz * 0.72
			var hit_rect: Rect2 = Rect2(scr.x - sprite_sz * 0.44, label_y - 24.0, sprite_sz * 0.88, sprite_sz * 0.84 + 24.0)
			_landmark_rects[lm_id] = hit_rect
			label_queue.append({
				"lm": lm,
				"owned": owned_site,
				"open": true,
				"pos": Vector2(scr.x, label_y),
				"priority": 3 if (is_hov or is_sel) else (2 if not owned_site.is_empty() else 1),
				"hovered": is_hov or is_sel,
			})

	# 城市四大功能区路标水印（沿外围绿化带/湖畔大道摆放，与所有 14 座地标铭牌 100% 零重叠）
	if cam_zoom >= 0.55:
		var districts: Array = [
			{"c": -0.2, "r": 17.5, "txt": "西区 · 工业制造基地", "col": ThemeFactory.COL_TEAL},
			{"c": 20.2, "r": 3.0, "txt": "东北 · 学院路科研园", "col": ThemeFactory.COL_PRIMARY},
			{"c": 2.0, "r": 1.6, "txt": "海淀商办大道", "col": ThemeFactory.COL_TEXT_SUB},
			{"c": 22.4, "r": 16.5, "txt": "东南 · 核心电子卖场", "col": ThemeFactory.COL_AMBER_HOVER},
		]
		for dist_it in districts:
			var dp: Vector2 = _iso_to_screen(_grid_to_iso(float(dist_it["c"]), float(dist_it["r"])))
			if dp.x < 60.0 or dp.x > size.x - 60.0 or dp.y < 118.0 or dp.y > size.y - 92.0:
				continue
			var dt: String = String(dist_it["txt"])
			var dcol: Color = dist_it["col"]
			var dsz: Vector2 = bold_font.get_string_size(dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var dr_pill: Rect2 = Rect2(dp.x - dsz.x * 0.5 - 8.0, dp.y - dsz.y * 0.5 - 3.0, dsz.x + 16.0, dsz.y + 6.0)
			draw_style_box(ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.78), Color(dcol.r, dcol.g, dcol.b, 0.45), 9, 1, 0, 0), dr_pill)
			draw_string(bold_font, Vector2(dr_pill.position.x + 8.0, dr_pill.position.y + dsz.y + 1.0), dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, dcol)

	# 极轻柔日光漂移云影（增添活世界商业质感）
	for ci in range(3):
		var cx: float = fmod(_anim_t * (10.0 + float(ci) * 3.5) + float(ci) * 480.0, size.x + 360.0) - 180.0
		var cy: float = 120.0 + float(ci) * 210.0
		draw_circle(Vector2(cx, cy), 110.0, Color(1.0, 1.0, 1.0, 0.045))
		draw_circle(Vector2(cx + 68.0, cy + 12.0), 82.0, Color(1.0, 1.0, 1.0, 0.035))

	# Pass 3: 防重叠圆角胶囊铭牌（己方 & 选中优先，避免文字打架）
	label_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["priority"]) > int(b["priority"]))
	var placed_pills: Array = []
	for lq in label_queue:
		var lm: Dictionary = lq["lm"]
		var owned: Dictionary = lq["owned"]
		var pos: Vector2 = lq["pos"]
		var hovered: bool = bool(lq["hovered"])
		var prio: int = int(lq["priority"])
		var title: String = String(lm.get("name", ""))
		if not bool(lq.get("open", true)):
			title = "%s（%d年竣工）" % [title, int(lm.get("open_year", 1987))]
		var lid_chk: int = int(lm.get("id", -1))
		var rv_site: Dictionary = RivalAiSim.get_rival_site(state, lid_chk) if state != null else {}
		var style: StyleBoxFlat = _pill_style_normal
		var txt_col: Color = ThemeFactory.COL_TEXT
		if hovered:
			style = _pill_style_hover
			txt_col = Color.WHITE
		elif not owned.is_empty():
			var role_s: String = String(EstateSim.ROLE_LABELS.get(String(owned.get("role", "hq")), "据点"))
			var tag: String = "自有" if String(owned.get("mode", "")) == "owned" else "Lv.%d" % int(owned.get("level", 1))
			title = "%s · %s(%s)" % [title, role_s, tag]
			style = _pill_style_gold if String(owned.get("mode", "")) == "owned" else _pill_style_owned
			txt_col = ThemeFactory.COL_AMBER_HOVER if String(owned.get("mode", "")) == "owned" else ThemeFactory.COL_GREEN_DARK
		elif not rv_site.is_empty():
			var rv_short: String = String(rv_site.get("rival_name", "友商")).left(4)
			title = "%s · %s" % [title, rv_short]
			style = _pill_style_rival
			txt_col = Color("#BE123C")

		var fsize: int = 12 if cam_zoom >= 0.82 else 11
		var use_font: Font = bold_font if prio >= 2 else font
		var tsz: Vector2 = use_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var pill: Rect2 = Rect2(pos.x - tsz.x * 0.5 - 10.0, pos.y - tsz.y - 9.0, tsz.x + 20.0, tsz.y + 10.0)
		if pill.position.y < 114.0 or pill.end.y > size.y - 84.0:
			continue

		var overlaps: bool = false
		if prio == 1:
			for prev_r in placed_pills:
				if (prev_r as Rect2).grow(4.0).intersects(pill):
					overlaps = true
					break
		if overlaps and cam_zoom < 1.25:
			# 简化为现代蓝色标点，悬停或放大即展开全名
			draw_circle(pos + Vector2(0, -4), 6.0, ThemeFactory.COL_PRIMARY)
			draw_circle(pos + Vector2(0, -4), 2.5, Color.WHITE)
			continue

		placed_pills.append(pill)
		draw_style_box(style, pill)
		# 底部指向小三角
		var ptr_col: Color = ThemeFactory.COL_PRIMARY if hovered else (ThemeFactory.COL_GREEN_DARK if not owned.is_empty() else (Color("#E11D48") if not rv_site.is_empty() else Color("#94A3B8")))
		draw_colored_polygon(PackedVector2Array([
			Vector2(pos.x - 5.0, pill.end.y - 1.0),
			Vector2(pos.x + 5.0, pill.end.y - 1.0),
			Vector2(pos.x, pill.end.y + 5.0),
		]), ptr_col)
		draw_string(use_font, Vector2(pill.position.x + 10.0, pill.position.y + tsz.y + 1.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)

		var lid2: int = int(lm.get("id", -1))
		if _landmark_rects.has(lid2):
			_landmark_rects[lid2] = (_landmark_rects[lid2] as Rect2).merge(pill)

	# Pass 4: 左下角悬浮悬停预览卡（在控制条上方）
	if _hovered_landmark_id >= 0 and data.landmarks_by_id.has(_hovered_landmark_id):
		var hlm: Dictionary = data.landmarks_by_id[_hovered_landmark_id]
		var hown: Dictionary = owned_by_lm.get(_hovered_landmark_id, {})
		var card_r: Rect2 = Rect2(18, size.y - 234, 332, 98)
		draw_style_box(ThemeFactory.make_box(ThemeFactory.COL_SURFACE_GLASS, ThemeFactory.COL_PRIMARY, 14, 1, 14, 12, 8), card_r)
		draw_string(bold_font, card_r.position + Vector2(14, 26), String(hlm["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ThemeFactory.COL_TEXT)
		var zlbl_h: String = String(hlm.get("zone_label", "商办大楼"))
		var cap_meta: String = "工厂产能 %d台/月" % int(hlm.get("factory_capacity", 480)) if String(hlm.get("zone_type", "")) == "factory" else ("月销基线 %d台" % int(hlm["store_capacity"]) if int(hlm["store_capacity"]) > 0 else "科研办公专精")
		var meta_s: String = "%s · %d层 · %s" % [zlbl_h, int(hlm["floors"]), cap_meta]
		draw_string(font, card_r.position + Vector2(14, 48), meta_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_MUTED)
		var h_open: bool = state == null or EstateSim.is_landmark_open(hlm, state.year)
		if not h_open:
			draw_string(font, card_r.position + Vector2(14, 68), "规划在建阶段 · 预计 %d 年正式竣工招商" % int(hlm.get("open_year", 1987)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_AMBER_HOVER)
			draw_string(bold_font, card_r.position + Vector2(14, 88), "点击查看规划信息 →", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_MUTED)
		else:
			var price_s: String = "%d年市价：月租 %s  |  买断 %s" % [state.year, ThemeFactory.fmt_money(EstateSim.current_rent(hlm, state.year)), ThemeFactory.fmt_compact_money(EstateSim.current_buy_price(hlm, state.year))]
			draw_string(font, card_r.position + Vector2(14, 68), price_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT_SUB)
			var hrv: Dictionary = RivalAiSim.get_rival_site(state, _hovered_landmark_id) if state != null else {}
			var cta_s: String = "点击管理已入驻据点 →" if not hown.is_empty() else ("劲敌驻扎：%s · 点击入驻/收购 →" % String(hrv.get("rival_name", "")) if not hrv.is_empty() else "点击查看入驻 / 买断方案 →")
			draw_string(bold_font, card_r.position + Vector2(14, 88), cta_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#BE123C") if (hown.is_empty() and not hrv.is_empty()) else ThemeFactory.COL_PRIMARY)

	# Pass 5b: 庆典与升级粒子烟花（零场景树节点开销，柔和重力抛物线）
	for pt in _particles:
		var pa: float = clampf(1.0 - float(pt["age"]) / maxf(0.01, float(pt["ttl"])), 0.0, 1.0)
		var pp: Vector2 = _iso_to_screen(pt["iso"]) + (pt["off"] as Vector2) * cam_zoom
		var pc: Color = pt["col"]
		draw_circle(pp, float(pt["sz"]) * cam_zoom * (0.6 + pa * 0.6), Color(pc.r, pc.g, pc.b, pa))

	# Pass 5: 月度飘字胶囊（按序号保留独立垂直通道，彻底消除顶部钳制叠加）
	for fi in range(_floaters.size()):
		var fl: Dictionary = _floaters[fi]
		var prog: float = float(fl["age"]) / float(fl["ttl"])
		var fp: Vector2 = _iso_to_screen(fl["iso"]) + Vector2(128.0, float(fl.get("dy", -90.0)) + 26.0 - prog * 26.0)
		fp.y = maxf(168.0 + float(fi) * 34.0, fp.y)
		var col: Color = fl["color"]
		var a: float = clampf(1.35 - prog * 1.25, 0.0, 1.0)
		var txt: String = String(fl["text"])
		var ts: Vector2 = bold_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var fr: Rect2 = Rect2(fp.x - ts.x * 0.5 - 12, fp.y - ts.y - 5, ts.x + 24, ts.y + 12)
		draw_style_box(ThemeFactory.make_box(Color(1, 1, 1, 0.96 * a), Color(col.r, col.g, col.b, a), 12, 2, 0, 0, 4), fr)
		draw_string(bold_font, Vector2(fr.position.x + 12, fr.position.y + ts.y + 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col.r, col.g, col.b, a))


func _draw_iso_box(gc: float, gr: float, hc: float, hr: float, z0: float, z1: float, top_c: Color, right_c: Color, left_c: Color, outline_c: Color = Color(0, 0, 0, 0)) -> void:
	var n0: Vector2 = _iso_to_screen(_grid_to_iso(gc - hc, gr - hr)) + Vector2(0.0, -z0)
	var e0: Vector2 = _iso_to_screen(_grid_to_iso(gc + hc, gr - hr)) + Vector2(0.0, -z0)
	var s0: Vector2 = _iso_to_screen(_grid_to_iso(gc + hc, gr + hr)) + Vector2(0.0, -z0)
	var w0: Vector2 = _iso_to_screen(_grid_to_iso(gc - hc, gr + hr)) + Vector2(0.0, -z0)
	var dz: Vector2 = Vector2(0.0, -(z1 - z0))
	var n1: Vector2 = n0 + dz
	var e1: Vector2 = e0 + dz
	var s1: Vector2 = s0 + dz
	var w1: Vector2 = w0 + dz
	# 右侧面 (+c 朝向右下屏幕) 与 左侧面 (+r 朝向左下屏幕) 与 顶面
	draw_colored_polygon(PackedVector2Array([e0, s0, s1, e1]), right_c)
	draw_colored_polygon(PackedVector2Array([w0, s0, s1, w1]), left_c)
	draw_colored_polygon(PackedVector2Array([n1, e1, s1, w1]), top_c)
	if outline_c.a > 0.01:
		draw_polyline(PackedVector2Array([n1, e1, s1, w1, n1]), outline_c, 1.0, true)


func _draw_iso_car(gc: float, gr: float, step_i: Vector2i, col: Color, is_bus: bool) -> void:
	var along_c: bool = step_i.x != 0
	var half_l: float = 0.29 if is_bus else 0.23
	var half_w: float = 0.13 if is_bus else 0.115
	var hc: float = half_l if along_c else half_w
	var hr: float = half_w if along_c else half_l

	# 1. 贴地柔影（与车身同向拉长，绝不穿帮）
	var sh_n: Vector2 = _iso_to_screen(_grid_to_iso(gc - hc * 1.08, gr - hr * 1.08)) + Vector2(1.5 * cam_zoom, 2.0 * cam_zoom)
	var sh_e: Vector2 = _iso_to_screen(_grid_to_iso(gc + hc * 1.08, gr - hr * 1.08)) + Vector2(1.5 * cam_zoom, 2.0 * cam_zoom)
	var sh_s: Vector2 = _iso_to_screen(_grid_to_iso(gc + hc * 1.08, gr + hr * 1.08)) + Vector2(1.5 * cam_zoom, 2.0 * cam_zoom)
	var sh_w: Vector2 = _iso_to_screen(_grid_to_iso(gc - hc * 1.08, gr + hr * 1.08)) + Vector2(1.5 * cam_zoom, 2.0 * cam_zoom)
	draw_colored_polygon(PackedVector2Array([sh_n, sh_e, sh_s, sh_w]), Color(0.05, 0.10, 0.18, 0.26))

	# 2. 下层车身主箱体（四向精准对齐道路轴线）
	var h_body: float = (6.6 if is_bus else 3.8) * cam_zoom
	var body_top: Color = col.lightened(0.14)
	var body_r: Color = col.darkened(0.18)
	var body_l: Color = col.darkened(0.32)
	_draw_iso_box(gc, gr, hc, hr, 0.8 * cam_zoom, h_body, body_top, body_r, body_l, Color(0.08, 0.14, 0.24, 0.35))

	# 3. 驾驶舱/风挡与车顶（轿车带引擎盖阶梯，中巴带蓝黑全景车窗带）
	var win_col: Color = Color("#1E3A5F")
	var win_hi: Color = Color("#38BDF8")
	if is_bus:
		var w_z0: float = 3.6 * cam_zoom
		var w_z1: float = 5.7 * cam_zoom
		_draw_iso_box(gc, gr, hc * 0.94, hr * 0.94, w_z0, w_z1, body_top, win_col, win_col.darkened(0.18))
		# 车顶空调小包
		_draw_iso_box(gc, gr, hc * 0.45, hr * 0.55, h_body, h_body + 1.4 * cam_zoom, Color("#E2E8F0"), Color("#CBD5E1"), Color("#94A3B8"))
	else:
		# 驾驶舱略向车尾偏移，留出前方引擎盖，车头方向一目了然
		var cab_gc: float = gc - float(step_i.x) * 0.03
		var cab_gr: float = gr - float(step_i.y) * 0.03
		var cab_hc: float = (half_l * 0.54) if along_c else (half_w * 0.84)
		var cab_hr: float = (half_w * 0.84) if along_c else (half_l * 0.54)
		var h_cab: float = h_body + 3.0 * cam_zoom
		_draw_iso_box(cab_gc, cab_gr, cab_hc, cab_hr, h_body, h_cab, body_top.lightened(0.08), win_col, win_col.darkened(0.16), Color(0.10, 0.18, 0.30, 0.35))
		# 前风挡亮蓝反光条（严格位于 +step_i 车头侧）
		var wf_c: float = cab_gc + float(step_i.x) * (half_l * 0.50)
		var wf_r: float = cab_gr + float(step_i.y) * (half_l * 0.50)
		var wf_p1: Vector2 = _iso_to_screen(_grid_to_iso(wf_c - (0.0 if along_c else half_w * 0.62), wf_r - (half_w * 0.62 if along_c else 0.0))) + Vector2(0.0, -(h_body + 1.8 * cam_zoom))
		var wf_p2: Vector2 = _iso_to_screen(_grid_to_iso(wf_c + (0.0 if along_c else half_w * 0.62), wf_r + (half_w * 0.62 if along_c else 0.0))) + Vector2(0.0, -(h_body + 1.8 * cam_zoom))
		draw_line(wf_p1, wf_p2, win_hi, maxf(1.2, 1.8 * cam_zoom))

	# 4. 车头暖白大灯（+step_i）与车尾红灯（-step_i）
	var light_r: float = maxf(1.2, 1.6 * cam_zoom)
	var lz: float = (2.4 if is_bus else 2.0) * cam_zoom
	var fc_base: float = gc + float(step_i.x) * half_l
	var fr_base: float = gr + float(step_i.y) * half_l
	var bc_base: float = gc - float(step_i.x) * half_l
	var br_base: float = gr - float(step_i.y) * half_l
	var lat_c: float = 0.0 if along_c else half_w * 0.55
	var lat_r: float = half_w * 0.55 if along_c else 0.0
	for sgn in [-1.0, 1.0]:
		var hl: Vector2 = _iso_to_screen(_grid_to_iso(fc_base + lat_c * sgn, fr_base + lat_r * sgn)) + Vector2(0.0, -lz)
		var tl: Vector2 = _iso_to_screen(_grid_to_iso(bc_base + lat_c * sgn, br_base + lat_r * sgn)) + Vector2(0.0, -lz)
		draw_circle(hl, light_r, Color("#FEF08A"))
		draw_circle(tl, light_r * 0.88, Color("#EF4444"))


func _draw_context_block(gc: float, gr: float, bid: int) -> void:
	# 精致低矮 2.5D 街区配套建筑（2~3 层，彻底区分于 14 座高大交互地标大厦）
	var top_c: Color = Color("#F1F5F9")
	var r_c: Color = Color("#CBD5E1")
	var l_c: Color = Color("#94A3B8")
	var roof_c: Color = Color("#64748B")
	if bid == 62:
		# 学院路科研园低层实验楼（米白墙+砖红屋顶）
		top_c = Color("#E8EEF5")
		r_c = Color("#C8D6E5")
		l_c = Color("#9EB2C8")
		roof_c = Color("#B45309").lightened(0.18)
	elif bid == 63:
		# 工业配套仓储低层厂棚（浅灰蓝）
		top_c = Color("#CBD5E1")
		r_c = Color("#94A3B8")
		l_c = Color("#64748B")
		roof_c = Color("#475569")
	elif bid == 64:
		# 商业步行小铺（暖米白+琥珀檐）
		top_c = Color("#FEF3C7")
		r_c = Color("#E5D5B5")
		l_c = Color("#C8B48F")
		roof_c = Color("#D97706").lightened(0.12)
	var h1: float = (13.0 if bid == 63 else 17.0) * cam_zoom
	_draw_iso_box(gc - 0.10, gr - 0.08, 0.30, 0.24, 0.0, h1, roof_c, r_c, l_c, Color(0.12, 0.18, 0.28, 0.18))
	_draw_iso_box(gc + 0.16, gr + 0.15, 0.22, 0.22, 0.0, h1 * 0.72, top_c, r_c.darkened(0.06), l_c.darkened(0.06), Color(0.12, 0.18, 0.28, 0.16))


func _draw_construction_site(base_c: float, base_r: float, highlight: bool) -> void:
	# 未竣工未来地标：2.5D 真实规划施工工地（安全围挡 + 地基 + 黄色迷你塔吊）
	var ctr: Vector2 = _iso_to_screen(_grid_to_iso(base_c, base_r))
	var fw: float = TILE_W * 1.66 * cam_zoom
	var fh: float = TILE_H * 1.66 * cam_zoom
	var border_c: Color = ThemeFactory.COL_PRIMARY if highlight else Color("#D97706")
	_draw_iso_diamond(ctr, fw, fh, Color("#F3EFE6"), border_c)
	_draw_iso_diamond(ctr, fw * 0.84, fh * 0.84, Color("#E5DDD0"), Color("#CBD5E1"))
	# 混凝土基座
	_draw_iso_box(base_c, base_r, 0.56, 0.56, 0.0, 4.5 * cam_zoom, Color("#CBD5E1"), Color("#94A3B8"), Color("#64748B"))
	# 黄色迷你施工塔吊（立柱 + 缓慢旋转摆动的吊臂 + 配重 + 吊钩）
	var sway: float = sin(_anim_t * 0.75 + base_c * 0.7 + base_r * 0.5)
	var mast_b: Vector2 = _iso_to_screen(_grid_to_iso(base_c - 0.18, base_r - 0.18)) + Vector2(0.0, -4.5 * cam_zoom)
	var mast_t: Vector2 = mast_b + Vector2(0.0, -34.0 * cam_zoom)
	var jib_f: Vector2 = mast_t + Vector2((26.0 + sway * 5.0) * cam_zoom, (7.0 - sway * 3.0) * cam_zoom)
	var jib_b: Vector2 = mast_t + Vector2((-11.0 - sway * 2.0) * cam_zoom, (-3.0 + sway * 1.2) * cam_zoom)
	var crane_col: Color = Color("#F59E0B")
	var crane_dark: Color = Color("#B45309")
	draw_line(mast_b, mast_t, crane_dark, maxf(2.0, 3.0 * cam_zoom))
	draw_line(jib_b, jib_f, crane_col, maxf(2.0, 2.8 * cam_zoom))
	draw_line(mast_t + Vector2(0.0, -5.0 * cam_zoom), jib_f, crane_dark, maxf(1.0, 1.3 * cam_zoom))
	draw_line(mast_t + Vector2(0.0, -5.0 * cam_zoom), jib_b, crane_dark, maxf(1.0, 1.3 * cam_zoom))
	# 吊绳与小配重
	var hook_top: Vector2 = mast_t.lerp(jib_f, 0.72)
	draw_line(hook_top, hook_top + Vector2(0.0, 14.0 * cam_zoom), Color("#475569"), maxf(1.0, 1.2 * cam_zoom))
	draw_rect(Rect2(jib_b - Vector2(4.0, 2.5) * cam_zoom, Vector2(7.0, 5.0) * cam_zoom), Color("#475569"), true)


func _building_palette(bid: int, is_lm: bool, owned_site: Dictionary, bright: bool) -> Dictionary:
	var top_c: Color = Color("#F8FAFC")
	var left_c: Color = Color("#CBD5E1")
	var right_c: Color = Color("#94A3B8")
	var win_c: Color = Color("#E0F2FE")
	if not owned_site.is_empty():
		var is_buy: bool = String(owned_site.get("mode", "")) == "owned"
		top_c = Color("#FEF3C7") if is_buy else Color("#D1FAE5")
		left_c = Color("#F59E0B") if is_buy else Color("#10B981")
		right_c = Color("#D97706") if is_buy else Color("#047857")
		win_c = Color("#FFFBEB") if is_buy else Color("#ECFDF5")
	elif is_lm:
		top_c = Color("#EFF6FF")
		left_c = Color("#3B82F6")
		right_c = Color("#1D4ED8")
		win_c = Color("#DBEAFE")
	elif bid >= 1 and bid <= 4:
		top_c = Color("#F1F5F9")
		left_c = Color("#94A3B8")
		right_c = Color("#64748B")
		win_c = Color("#CBD5E1")
	elif bid >= 43:
		top_c = Color("#F5F3FF")
		left_c = Color("#A78BFA")
		right_c = Color("#6D28D9")
		win_c = Color("#EDE9FE")
	if bright:
		top_c = top_c.lightened(0.14)
		left_c = left_c.lightened(0.14)
		right_c = right_c.lightened(0.12)
	return {"top": top_c, "left": left_c, "right": right_c, "win": win_c}


func _draw_tree(p: Vector2, sc: float) -> void:
	draw_circle(p + Vector2(2 * sc, 2 * sc), 7.5 * sc, Color(0.05, 0.14, 0.08, 0.18))
	draw_line(p, p + Vector2(0, -6 * sc), Color("#78350F"), maxf(1.5, 2.2 * sc))
	draw_circle(p + Vector2(0, -9 * sc), 7.5 * sc, Color("#22C55E").darkened(0.15))
	draw_circle(p + Vector2(-2 * sc, -11.5 * sc), 5.2 * sc, Color("#4ADE80"))


func _draw_monument_plaza(c: Vector2, fw: float, fh: float, sc: float) -> void:
	_draw_iso_diamond(c, fw * 1.05, fh * 1.05, Color("#E2E8F0"), Color("#94A3B8"))
	_draw_iso_diamond(c, fw * 0.72, fh * 0.72, Color("#EFF6FF"), ThemeFactory.COL_PRIMARY)
	# 现代中关村双螺旋科技雕塑塔
	var spire_h: float = 64.0 * sc
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-10 * sc, 2 * sc),
		c + Vector2(10 * sc, 2 * sc),
		c + Vector2(3 * sc, -spire_h),
		c + Vector2(-3 * sc, -spire_h),
	]), ThemeFactory.COL_AMBER)
	draw_circle(c + Vector2(0, -spire_h - 4 * sc), 6.5 * sc, Color("#FEF3C7"))
	draw_arc(c + Vector2(0, -spire_h * 0.55), 14.0 * sc, 0, TAU, 20, ThemeFactory.COL_PRIMARY, maxf(1.6, 2.2 * sc))


func _draw_iso_diamond(c: Vector2, w: float, h: float, fill: Color, stroke: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(c.x, c.y - h * 0.5),
		Vector2(c.x + w * 0.5, c.y),
		Vector2(c.x, c.y + h * 0.5),
		Vector2(c.x - w * 0.5, c.y),
	])
	draw_colored_polygon(pts, fill)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), stroke, 1.0)


func _draw_modern_building(c: Vector2, w: float, h: float, height: float, pal: Dictionary, floors: int, highlight: bool) -> void:
	var hw: float = w * 0.5
	var hh: float = h * 0.5
	# 斜向软投影
	var sh_shift: Vector2 = Vector2(height * 0.32 + 6.0, height * 0.14 + 4.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(c.x, c.y - hh) + sh_shift * 0.3,
		Vector2(c.x + hw, c.y) + sh_shift,
		Vector2(c.x, c.y + hh) + sh_shift * 0.75,
		Vector2(c.x - hw, c.y),
	]), Color(0.06, 0.12, 0.24, 0.13))

	var b_l: Vector2 = Vector2(c.x - hw, c.y)
	var b_b: Vector2 = Vector2(c.x, c.y + hh)
	var b_r: Vector2 = Vector2(c.x + hw, c.y)

	var t_t: Vector2 = Vector2(c.x, c.y - hh - height)
	var t_r: Vector2 = Vector2(c.x + hw, c.y - height)
	var t_b: Vector2 = Vector2(c.x, c.y + hh - height)
	var t_l: Vector2 = Vector2(c.x - hw, c.y - height)

	var left_c: Color = pal["left"]
	var right_c: Color = pal["right"]
	var top_c: Color = pal["top"]
	var win_c: Color = pal["win"]

	# 左右主墙体 + 首层深色裙楼基座
	draw_colored_polygon(PackedVector2Array([t_l, t_b, b_b, b_l]), left_c)
	draw_colored_polygon(PackedVector2Array([t_b, t_r, b_r, b_b]), right_c)
	var base_h: float = minf(height * 0.22, 10.0 * cam_zoom)
	draw_colored_polygon(PackedVector2Array([b_l - Vector2(0, base_h), b_b - Vector2(0, base_h), b_b, b_l]), left_c.darkened(0.22))
	draw_colored_polygon(PackedVector2Array([b_b - Vector2(0, base_h), b_r - Vector2(0, base_h), b_r, b_b]), right_c.darkened(0.22))

	# 立体窗格带（横向+竖向玻璃幕墙质感）
	var rows_w: int = clampi(int(height / (9.5 * cam_zoom)), 1, 9)
	for i in range(1, rows_w):
		var frac: float = float(i) / float(rows_w)
		var y_off: float = height * frac
		draw_line(Vector2(t_l.x + 3, t_l.y + y_off), Vector2(t_b.x - 2, t_b.y + y_off), Color(win_c.r, win_c.g, win_c.b, 0.62), maxf(1.2, 2.0 * cam_zoom))
		draw_line(Vector2(t_b.x + 2, t_b.y + y_off), Vector2(t_r.x - 3, t_r.y + y_off), Color(win_c.r, win_c.g, win_c.b, 0.36), maxf(1.2, 2.0 * cam_zoom))

	# 屋顶 + 女儿墙内框 + 天台设施
	draw_colored_polygon(PackedVector2Array([t_t, t_r, t_b, t_l]), top_c)
	var rc: Vector2 = Vector2(c.x, c.y - height)
	_draw_iso_diamond(rc, w * 0.72, h * 0.72, top_c.darkened(0.06), Color(1, 1, 1, 0.6))
	if floors >= 10:
		# 天台小机房/玻璃顶盖
		var cap_h: float = 5.0 * cam_zoom
		_draw_iso_diamond(rc - Vector2(0, cap_h), w * 0.34, h * 0.34, top_c.lightened(0.08), right_c)

	var out_c: Color = ThemeFactory.COL_AMBER if highlight else Color(0.08, 0.16, 0.3, 0.32)
	draw_polyline(PackedVector2Array([t_t, t_r, b_r, b_b, b_l, t_l, t_t]), out_c, 2.5 if highlight else 1.0)
