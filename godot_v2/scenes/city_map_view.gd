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
var _layer_ground: CityMapLayer = null
var _layer_agents: CityMapLayer = null
var _layer_buildings: CityMapLayer = null
var _layer_top: CityMapLayer = null
var parent_draw_count: int = 0
var parent_draw_usec: int = 0
var _dragging: bool = false
var _drag_moved: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
var _hovered_landmark_id: int = -1
var _selected_landmark_id: int = -1
var _landmark_rects: Dictionary = {}
var _floaters: Array = []
var _particles: Array = []
var _cars: Array = []
var _bikes: Array = []
var _pedestrians: Array = []
var _lamps: Array = []
var _urban_growth_sites: Array = []
var _road_cells: Dictionary = {}
var _water_cells: Dictionary = {}
var _road_adj: Dictionary = {}
var _car_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _trees: Array = []
var _anim_t: float = 0.0
var _centered_once: bool = false
var _era_stage_lbl: Label = null

var _pill_style_normal: StyleBoxFlat = null
var _pill_style_muted: StyleBoxFlat = null
var _pill_style_hover: StyleBoxFlat = null
var _pill_style_owned: StyleBoxFlat = null
var _pill_style_gold: StyleBoxFlat = null
var _pill_style_rival: StyleBoxFlat = null
var _pill_style_vacant: StyleBoxFlat = null
var _district_pill_style: StyleBoxFlat = null
var _hover_card_style: StyleBoxFlat = null
var _last_era_stage: int = -1
var _ctrl_bar: PanelContainer = null
var _floater_box: StyleBoxFlat = null
var _static_bldg_cells: Array = []
var _last_focus_grid: Vector2 = Vector2(11.6, 12.2)
var _redraw_accum: float = 0.0
var _diamond_pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _diamond_ring: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pill_style_normal = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.94), Color("#94A3B8"), 11, 1, 9, 3, 4)
	_pill_style_muted = ThemeFactory.make_box(Color(0.08, 0.13, 0.22, 0.76), Color(0.55, 0.67, 0.84, 0.45), 10, 1, 8, 3, 3)
	_pill_style_hover = ThemeFactory.make_box(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_GOLD_LIGHT, 11, 1, 10, 4, 6)
	_pill_style_owned = ThemeFactory.make_box(Color("#0D3B2E"), Color("#34D399"), 11, 2, 9, 3, 5)
	_pill_style_gold = ThemeFactory.make_box(Color("#3B2508"), ThemeFactory.COL_GOLD, 11, 2, 9, 3, 5)
	_pill_style_rival = ThemeFactory.make_box(Color("#4C1020"), Color("#FB7185"), 11, 1, 9, 3, 4)
	_pill_style_vacant = ThemeFactory.make_box(Color(0.11, 0.19, 0.12, 0.84), Color("#A3E635"), 10, 1, 8, 3, 3)
	_district_pill_style = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.78), Color(0.45, 0.55, 0.70, 0.45), 9, 1, 0, 0)
	_hover_card_style = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_GLASS, ThemeFactory.COL_PRIMARY, 14, 1, 14, 12, 8)
	_floater_box = ThemeFactory.make_box(Color(1, 1, 1, 0.96), ThemeFactory.COL_PRIMARY, 12, 2, 0, 0, 4)
	mouse_exited.connect(func() -> void:
		_dragging = false
		if _hovered_landmark_id >= 0:
			_hovered_landmark_id = -1
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			queue_redraw()
	)
	get_viewport().size_changed.connect(func() -> void:
		if data != null and state != null:
			call_deferred("focus_on_grid", _last_focus_grid.x, _last_focus_grid.y, false)
	)
	# 分层骨架：子节点必须先入树，控件条（_build_map_controls）才会画在它们之上。
	# 入树顺序 = 绘制顺序：地面 → 动态车辆 → 静态建筑 → 动态顶层。
	_layer_ground = CityMapLayer.new(CityMapLayer.KIND_GROUND, self)
	_layer_agents = CityMapLayer.new(CityMapLayer.KIND_AGENTS, self)
	_layer_buildings = CityMapLayer.new(CityMapLayer.KIND_BUILDINGS, self)
	_layer_top = CityMapLayer.new(CityMapLayer.KIND_TOP, self)
	add_child(_layer_ground)
	add_child(_layer_agents)
	add_child(_layer_buildings)
	add_child(_layer_top)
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
		cam_zoom = 0.56
		focus_on_grid(17.5, 17.5, true)
	)
	hb.add_child(b_reset)

	# 自适应紧贴控制条右侧的四色地标图例微胶囊（含可拍购储备空地图例）
	var leg_bar: PanelContainer = PanelContainer.new()
	leg_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leg_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_BORDER, 12, 1, 12, 6, 8))
	bot_row.add_child(leg_bar)
	var lhb: HBoxContainer = HBoxContainer.new()
	lhb.add_theme_constant_override("separation", 11)
	lhb.alignment = BoxContainer.ALIGNMENT_CENTER
	leg_bar.add_child(lhb)
	for item in [
		{"t": "● 我方据点", "c": Color("#34D399")},
		{"t": "● 自有产权", "c": Color("#FBBF24")},
		{"t": "● 待拍空地", "c": Color("#A3E635")},
		{"t": "● 友商驻扎", "c": Color("#FB7185")},
	]:
		lhb.add_child(UiWidgets.make_label(String(item["t"]), 11, item["c"], true))

	# 城市时代风貌微胶囊（直观展示 1984→2026 五阶段城市动态演进）
	var era_bar: PanelContainer = PanelContainer.new()
	era_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	era_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_GOLD_BORDER, 12, 1, 11, 6, 8))
	bot_row.add_child(era_bar)
	_era_stage_lbl = UiWidgets.make_label("风貌：1980s 电子一条街", 11, ThemeFactory.COL_GOLD_LIGHT, true)
	era_bar.add_child(_era_stage_lbl)


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	_selected_landmark_id = -1
	_hovered_landmark_id = -1
	_dragging = false
	_floaters.clear()
	_particles.clear()
	_last_era_stage = -1
	cam_zoom = 0.88
	if _cars.is_empty():
		_init_ambient_props()
	center_on_player_hq(false)
	_centered_once = true
	queue_redraw()


func _init_ambient_props() -> void:
	_cars.clear()
	_bikes.clear()
	_pedestrians.clear()
	_lamps.clear()
	_urban_growth_sites.clear()
	_trees.clear()
	_road_cells.clear()
	_water_cells.clear()
	_road_adj.clear()
	if data == null or data.city_grid.is_empty():
		return
	_car_rng.seed = 19840530

	# 1. 从真实 city_grid 提取所有合法柏油马路、十字路口与水系格
	var raw_roads: Dictionary = {}
	for r in range(data.city_rows):
		var row_arr: Array = data.city_grid[r]
		for c in range(data.city_cols):
			var bid: int = int((row_arr[c] as Array)[0])
			if bid in [41, 42, 43, 49, 50, 53]:
				raw_roads[Vector2i(c, r)] = bid
			elif bid in [31, 33, 34, 35, 44, 47, 51, 52]:
				_water_cells[Vector2i(c, r)] = true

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

	# 沿 36×36 四纵四横主干环路均匀投放 20 辆守交规、靠右行驶的 2.5D 立体车流
	var car_cols: Array = [Color("#FFFFFF"), Color("#38BDF8"), Color("#F59E0B"), Color("#EF4444"), Color("#10B981")]
	if main_comp.size() >= 4:
		var count: int = mini(20, main_comp.size() / 9)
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
				"spd": 0.92 + float(i % 4) * 0.15,
				"col": car_cols[i % car_cols.size()],
				"is_bus": (i % 3 == 0),
			})

		# 1984–90s 极具北京中关村时代记忆的「飞鸽/永久自行车潮」（紧贴非机动车道靠右缓行）
		var jacket_cols: Array = [Color("#1E3A5F"), Color("#2F5D50"), Color("#E2E8F0"), Color("#B91C1C"), Color("#D97706"), Color("#334155")]
		var b_count: int = mini(24, main_comp.size() / 8)
		var b_stride: int = maxi(1, main_comp.size() / maxi(1, b_count))
		for bi in range(b_count):
			var b_start: Vector2i = main_comp[(bi * b_stride + 3) % main_comp.size()]
			var bnbs: Array = _road_adj.get(b_start, [])
			if bnbs.is_empty():
				continue
			_bikes.append({
				"cur": b_start,
				"nxt": bnbs[(bi + 1) % bnbs.size()],
				"t": fmod(float(bi) * 0.37, 0.92),
				"spd": 0.42 + float(bi % 3) * 0.08,
				"col": jacket_cols[bi % jacket_cols.size()],
			})

	# 2. 在双螺旋广场、卖场步行区、三处湖泊公园布置悠闲漫步的行人
	var ped_zones: Array = [
		Vector2(11.3, 14.5), Vector2(12.2, 14.4), Vector2(12.0, 15.2), Vector2(11.5, 15.4),
		Vector2(14.5, 16.0), Vector2(18.0, 16.2), Vector2(14.6, 22.0), Vector2(22.2, 17.0),
		Vector2(22.4, 24.5), Vector2(17.5, 8.6), Vector2(4.2, 4.4), Vector2(30.4, 4.2),
		Vector2(8.4, 9.4), Vector2(12.4, 12.2), Vector2(30.4, 30.8), Vector2(16.8, 29.6),
	]
	var ped_cols: Array = [Color("#2563EB"), Color("#DC2626"), Color("#0F766E"), Color("#D97706"), Color("#475569"), Color("#7C3AED")]
	for pi in range(ped_zones.size()):
		var pz: Vector2 = ped_zones[pi]
		_pedestrians.append({
			"home": pz,
			"amp": Vector2(0.32 if pi % 2 == 0 else 0.12, 0.14 if pi % 2 == 0 else 0.32),
			"spd": 0.45 + float(pi % 4) * 0.14,
			"phase": float(pi) * 1.15,
			"col": ped_cols[pi % ped_cols.size()],
		})

	# 3. 沿 36×36 四纵四横主干大道人行道边点缀雅致路灯
	for c_l in [5, 13, 21, 29]:
		for r_l in [3, 10, 18, 26, 32]:
			var lamp_cell: Vector2i = Vector2i(c_l - 1, r_l)
			if not _road_cells.has(lamp_cell) and not _water_cells.has(lamp_cell):
				_lamps.append({"c": float(c_l) - 0.56, "r": float(r_l) + 0.15, "depth": float(c_l + r_l) - 0.35})
	for r_l2 in [5, 13, 21, 29]:
		for c_l2 in [3, 10, 18, 26, 32]:
			var lamp_cell2: Vector2i = Vector2i(c_l2, r_l2 - 1)
			if not _road_cells.has(lamp_cell2) and not _water_cells.has(lamp_cell2):
				_lamps.append({"c": float(c_l2) + 0.15, "r": float(r_l2) - 0.56, "depth": float(c_l2 + r_l2) - 0.35})

	# 4. 在外环生态绿化带、三处湖泊公园与街角空地雅致点缀行道树（绝不遮挡地标与道路）
	for r in range(data.city_rows):
		var row_arr: Array = data.city_grid[r]
		for c in range(data.city_cols):
			var bid: int = int((row_arr[c] as Array)[0])
			if bid != 32:
				continue
			# 双螺旋广场周边留出整洁广场空间
			if c >= 11 and c <= 12 and r >= 14 and r <= 15:
				continue
			var is_border: bool = (c == 0 or c == data.city_cols - 1 or r == 0 or r == data.city_rows - 1)
			var is_lake_park: bool = (r <= 4 and (c <= 4 or c >= 29)) or (r >= 30 and c >= 30)
			if (is_border and ((c + r) % 2 == 0)) or (is_lake_park and ((c + r) % 2 == 1)) or ((c * 19 + r * 29) % 13 == 0):
				_trees.append({"c": float(c) + 0.06, "r": float(r) - 0.04, "sz": 0.80 + float((c + r) % 3) * 0.12, "depth": float(c + r)})
			elif not is_border and not is_lake_park and c >= 2 and c <= 33 and r >= 2 and r <= 33:
				# 5. 随年代自然生长的城市街区建筑位（远离双螺旋广场与地标，按距核心远近于 1988–2021 年陆续动工建成）
				var hash_v: int = (c * 31 + r * 47) % 19
				if hash_v == 0 and ((c % 2 == 0) or (r % 2 == 0)):
					var core_dist: float = absf(float(c) - 12.0) + absf(float(r) - 12.0)
					var spawn_yr: int = clampi(1988 + int(core_dist * 0.82) + ((c * 7 + r * 5) % 5), 1988, 2021)
					var g_bid: int = 61
					if c <= 4 and r >= 14:
						g_bid = 63
					elif c >= 14 and r <= 12:
						g_bid = 62
					elif c >= 14 and r >= 14 and r <= 28:
						g_bid = 64
					_urban_growth_sites.append({
						"c": c,
						"r": r,
						"bid": g_bid,
						"spawn_year": spawn_yr,
						"depth": float(c + r) + 0.18,
					})

	# 6. 预缓存静态建筑格列表，避免 _draw() 每帧遍历 1296 格重复筛选
	_static_bldg_cells.clear()
	for r_sb in range(data.city_rows):
		var row_sb: Array = data.city_grid[r_sb]
		for c_sb in range(data.city_cols):
			var cell_sb: Array = row_sb[c_sb]
			var bid_sb: int = int(cell_sb[0])
			var sub_sb: int = int(cell_sb[1])
			if sub_sb != 0 or bid_sb in [32, 31, 33, 34, 35] or (bid_sb >= 41 and bid_sb <= 53):
				continue
			_static_bldg_cells.append({"kind": "bldg", "c": c_sb, "r": r_sb, "bid": bid_sb, "depth": float(c_sb + r_sb) + 0.2})


func set_selected_landmark(lm_id: int) -> void:
	_selected_landmark_id = lm_id
	if lm_id >= 0 and data != null and data.landmarks_by_id.has(lm_id):
		var lm: Dictionary = data.landmarks_by_id[lm_id]
		focus_on_grid(float(lm["col"]) + 1.8, float(lm["row"]) + 0.5, true)
	queue_redraw()


func center_on_player_hq(smooth: bool = false) -> void:
	if data == null or state == null:
		return
	# 默认取景 36×36 中关村核心黄金十字口（开局一屏尽览起步总部、双螺旋广场、中华商业楼、中国软件大厦与海淀北路待拍空地）
	var tc: float = 11.6
	var tr: float = 12.2
	if smooth and not state.owned_sites.is_empty():
		tc = clampf(float(state.owned_sites[0].get("col", 7)) + 2.2, 6.0, 29.0)
		tr = clampf(float(state.owned_sites[0].get("row", 7)) + 2.2, 6.0, 29.0)
	cam_zoom = 0.82 if not smooth else maxf(cam_zoom, 0.88)
	focus_on_grid(tc, tr, smooth)


func focus_on_grid(col: float, row: float, smooth: bool = true) -> void:
	_last_focus_grid = Vector2(col, row)
	var iso: Vector2 = _grid_to_iso(col, row)
	var view_sz: Vector2 = size if size.x > 100.0 else Vector2(1366.0, 820.0)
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
	if not is_visible_in_tree():
		return
	_anim_t += delta
	if _lerp_cam:
		cam_offset = cam_offset.lerp(_target_offset, minf(1.0, delta * 9.0))
		if cam_offset.distance_to(_target_offset) < 1.0:
			cam_offset = _target_offset
			_lerp_cam = false
	_sync_layer_transforms()
	for car in _cars:
		_step_road_agent(car, delta)
	for bk in _bikes:
		_step_road_agent(bk, delta)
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
		var high_freq: bool = _dragging or _lerp_cam or (not _floaters.is_empty()) or (not _particles.is_empty())
		if high_freq:
			_redraw_accum = 0.0
			queue_redraw()
		else:
			_redraw_accum += delta
			if _redraw_accum >= 0.033:
				_redraw_accum = 0.0
				queue_redraw()


func _step_road_agent(agent: Dictionary, delta: float) -> void:
	var t_next: float = float(agent["t"]) + float(agent["spd"]) * delta
	while t_next >= 1.0:
		t_next -= 1.0
		var prev_cell: Vector2i = agent["cur"]
		var cur_cell: Vector2i = agent["nxt"]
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
		agent["cur"] = cur_cell
		agent["nxt"] = chosen
	agent["t"] = t_next


func _grid_to_iso(col: float, row: float) -> Vector2:
	return Vector2((col - row) * (TILE_W * 0.5), (col + row) * (TILE_H * 0.5))


func _iso_to_screen(p: Vector2) -> Vector2:
	return cam_offset + p * cam_zoom


func _sync_layer_transforms() -> void:
	# 静态层用世界坐标绘制，平移缩放由子 Control 的 transform 承担
	for layer in [_layer_ground, _layer_buildings]:
		if layer != null:
			layer.position = cam_offset
			layer.scale = Vector2(cam_zoom, cam_zoom)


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
	cam_zoom = clampf(cam_zoom * factor, 0.42, 2.1)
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
	var t0: int = Time.get_ticks_usec()
	parent_draw_count += 1
	_draw_all()
	parent_draw_usec += Time.get_ticks_usec() - t0


func _draw_all() -> void:
	# 柔和四季 + 时代响应天际渐变（1980s 暖金晨光 / 1990s-2000s 朗润晴空 / 2010s+ 现代科创通透晴空）
	var m_cur: int = state.month if state != null else 3
	var yr_cur: int = state.year if state != null else 1984
	var u_stage: int = _urban_stage(yr_cur)
	if _era_stage_lbl != null and u_stage != _last_era_stage:
		_last_era_stage = u_stage
		_era_stage_lbl.text = _urban_stage_label(u_stage)
	var sky_top: Color = Color("#C6E2FA")
	var sky_bot: Color = Color("#EBF5EE")
	var grass_a: Color = Color("#C4E1C5")
	var grass_b: Color = Color("#BFDDC0")
	var is_autumn: bool = (m_cur >= 9 and m_cur <= 11)
	if is_autumn:
		sky_top = Color("#CFE4F8")
		sky_bot = Color("#F5ECDC")
		grass_a = Color("#CFDDB6")
		grass_b = Color("#C9D7AF")
	elif m_cur == 12 or m_cur <= 2:
		sky_top = Color("#C8DDF0")
		sky_bot = Color("#E8EFF6")
		grass_a = Color("#C8DDD4")
		grass_b = Color("#C1D7CE")
	# 1984-1989 年代暖金日光微调
	if yr_cur < 1990:
		sky_bot = sky_bot.lerp(Color("#FAF1DE"), 0.28)
		grass_a = grass_a.lerp(Color("#DCE3BD"), 0.14)
		grass_b = grass_b.lerp(Color("#D4DCBA"), 0.14)
	elif yr_cur >= 2005:
		sky_top = sky_top.lerp(Color("#B8DCFA"), 0.25)

	var bands: int = 20
	for b in range(bands):
		var y0: float = size.y * float(b) / float(bands)
		var h0: float = size.y / float(bands) + 1.5
		var c: Color = sky_top.lerp(sky_bot, float(b) / float(bands - 1))
		draw_rect(Rect2(0, y0, size.x, h0), c, true)

	# 顶部右上柔和日光光晕 + 北京西山/香山远黛剪影（赋予商业沙盘纵深感）
	var sun_pos: Vector2 = Vector2(size.x * 0.84, size.y * 0.14)
	draw_circle(sun_pos, 220.0, Color(1.0, 0.97, 0.86, 0.16 if yr_cur < 1990 else 0.10))
	draw_circle(sun_pos, 120.0, Color(1.0, 0.98, 0.90, 0.14))
	var hill_y: float = size.y * 0.30
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, hill_y + 90.0),
		Vector2(0, hill_y + 18.0),
		Vector2(size.x * 0.14, hill_y - 26.0),
		Vector2(size.x * 0.29, hill_y + 4.0),
		Vector2(size.x * 0.46, hill_y - 34.0),
		Vector2(size.x * 0.64, hill_y - 8.0),
		Vector2(size.x * 0.80, hill_y - 24.0),
		Vector2(size.x, hill_y + 10.0),
		Vector2(size.x, hill_y + 90.0),
	]), Color(0.56, 0.72, 0.84, 0.14))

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

	# 立体三层剖面沙盘底座（草皮卷边 → 北京黄土层 → 深青岩基底 + 浮岛投影）
	var p_top: Vector2 = _iso_to_screen(_grid_to_iso(-0.5, -0.5))
	var p_right: Vector2 = _iso_to_screen(_grid_to_iso(float(cols) - 0.5, -0.5))
	var p_bot: Vector2 = _iso_to_screen(_grid_to_iso(float(cols) - 0.5, float(rows) - 0.5))
	var p_left: Vector2 = _iso_to_screen(_grid_to_iso(-0.5, float(rows) - 0.5))
	var d_turf: Vector2 = Vector2(0, 4.0 * cam_zoom)
	var d_soil: Vector2 = Vector2(0, 13.0 * cam_zoom)
	var d_rock: Vector2 = Vector2(0, 26.0 * cam_zoom)
	# 浮岛柔和底影
	var sh_off: Vector2 = Vector2(0, 34.0 * cam_zoom)
	draw_colored_polygon(PackedVector2Array([p_left + sh_off * 0.85, p_bot + sh_off, p_right + sh_off * 0.85, p_bot + d_rock * 0.6]), Color(0.06, 0.13, 0.22, 0.16))
	# 第 1 层：草坪绿边
	draw_colored_polygon(PackedVector2Array([p_left, p_bot, p_bot + d_turf, p_left + d_turf]), Color("#85B58B"))
	draw_colored_polygon(PackedVector2Array([p_bot, p_right, p_right + d_turf, p_bot + d_turf]), Color("#6A9972"))
	# 第 2 层：暖黄土层剖面
	draw_colored_polygon(PackedVector2Array([p_left + d_turf, p_bot + d_turf, p_bot + d_soil, p_left + d_soil]), Color("#BBA386"))
	draw_colored_polygon(PackedVector2Array([p_bot + d_turf, p_right + d_turf, p_right + d_soil, p_bot + d_soil]), Color("#9D856A"))
	# 第 3 层：深岩青石基座
	draw_colored_polygon(PackedVector2Array([p_left + d_soil, p_bot + d_soil, p_bot + d_rock, p_left + d_rock]), Color("#5A6E82"))
	draw_colored_polygon(PackedVector2Array([p_bot + d_soil, p_right + d_soil, p_right + d_rock, p_bot + d_rock]), Color("#415366"))

	# Pass 1: 去网格化自然草坪、四大功能区铺装、石材人行道、生态湖泊与柏油大道
	var tw_z: float = TILE_W * cam_zoom
	var th_z: float = TILE_H * cam_zoom
	var hw_z: float = tw_z * 0.5
	var hh_z: float = th_z * 0.5
	for r in range(rows):
		var row_arr: Array = data.city_grid[r]
		for c in range(cols):
			var bid: int = int((row_arr[c] as Array)[0])
			var ctr: Vector2 = _iso_to_screen(_grid_to_iso(float(c), float(r)))
			if ctr.x < -140.0 or ctr.x > size.x + 140.0 or ctr.y < -140.0 or ctr.y > size.y + 140.0:
				continue
			var cell_v: Vector2i = Vector2i(c, r)
			var is_road_tile: bool = _road_cells.has(cell_v)
			var is_water_tile: bool = _water_cells.has(cell_v)
			var is_monument_plaza: bool = (c >= 11 and c <= 12 and r >= 14 and r <= 15)

			var tile_col: Color = grass_a if (c + r) % 2 == 0 else grass_b
			var stroke_col: Color = Color(1, 1, 1, 0.04)

			if is_road_tile:
				if u_stage == 0:
					tile_col = Color("#5A616A")
					stroke_col = Color(0.45, 0.49, 0.54, 0.30)
				elif u_stage == 1:
					tile_col = Color("#465264")
					stroke_col = Color(0.34, 0.40, 0.49, 0.34)
				elif u_stage <= 3:
					tile_col = Color("#374355")
					stroke_col = Color(0.28, 0.35, 0.45, 0.36)
				else:
					tile_col = Color("#2D3849")
					stroke_col = Color(0.24, 0.45, 0.58, 0.35)
			elif is_water_tile:
				# 深浅分层湖水（完全消除水面内部白格线！）
				var touches_land: bool = (not _water_cells.has(Vector2i(c + 1, r))) or (not _water_cells.has(Vector2i(c - 1, r))) or (not _water_cells.has(Vector2i(c, r + 1))) or (not _water_cells.has(Vector2i(c, r - 1)))
				tile_col = Color("#4EC0E4") if touches_land else Color("#2C94BD")
				stroke_col = Color(0, 0, 0, 0)
			elif bid == 59 or is_monument_plaza:
				# 中关村双螺旋核心市民广场（暖白花岗岩）
				tile_col = Color("#F5EFE2") if (c + r) % 2 == 0 else Color("#EDE5D5")
				stroke_col = Color(0.76, 0.70, 0.58, 0.22)
			elif bid == 65:
				# 可拍购储备空地：平整微暖草坪待开发地块
				tile_col = Color("#D6E7C3") if (c + r) % 2 == 0 else Color("#CEE1B9")
				stroke_col = Color(0.55, 0.68, 0.42, 0.28)
			elif bid in [1, 2, 3, 4, 63] or (c >= 2 and c <= 4 and r >= 14 and r <= 33 and bid != 32):
				# 西区工业制造基地：浅混凝土工业硬化坪
				tile_col = Color("#D8E0E8")
				stroke_col = Color(0.68, 0.74, 0.80, 0.20)
			elif bid in [14, 17, 24, 26, 28, 64]:
				# 东南商业卖场区：暖米砂岩商业步行广场
				tile_col = Color("#F2E8D6")
				stroke_col = Color(0.84, 0.76, 0.62, 0.24)
			elif bid in [22, 23, 62]:
				# 东北学院路科研园：淡蓝灰花岗岩科研庭院
				tile_col = Color("#E2ECF6")
				stroke_col = Color(0.72, 0.80, 0.89, 0.22)
			elif (bid >= 11 and bid <= 28) or bid == 61:
				# 中央海淀商办大道：现代浅灰花岗岩广场
				tile_col = Color("#E9EEF4")
				stroke_col = Color(0.76, 0.81, 0.86, 0.22)
			elif c >= 14 and c <= 28 and r >= 14 and r <= 28:
				# 东南电子卖场街区：随时代从草坪过渡为暖砂岩现代商业步行街区
				if u_stage >= 3:
					tile_col = Color("#EAE4D6") if (c + r) % 2 == 0 else Color("#E3DCCC")
				elif u_stage == 2:
					tile_col = Color("#E1E5D0") if (c + r) % 2 == 0 else Color("#DAE0C7")
				else:
					tile_col = Color("#D7E2C5") if (c + r) % 2 == 0 else Color("#D0DCBD")
			elif c >= 2 and c <= 4 and r >= 14 and r <= 33:
				# 西区工业区草坪偏冷静石板绿
				tile_col = Color("#C4D6CC") if (c + r) % 2 == 0 else Color("#BED1C6")
			elif u_stage == 0 and bid == 32 and (c >= 22 or r >= 22) and not (r <= 4 and c >= 29) and not (r >= 30 and c >= 30):
				# 1984–1989 海淀外围保留郊区菜畦农田风貌（随 1990s 开发潮逐渐变为都市绿地与科创园！）
				tile_col = Color("#C7D9A7") if (c + r) % 2 == 0 else Color("#BFD29D")

			_draw_iso_diamond(ctr, tw_z, th_z, tile_col, stroke_col)

			# 1984–1992 海淀外围郊区农田菜畦田垄纹理
			if yr_cur <= 1992 and bid == 32 and (c >= 22 or r >= 22) and c >= 2 and c <= 33 and r >= 2 and r <= 33 and not (r <= 4 and c >= 29) and not (r >= 30 and c >= 30) and cam_zoom >= 0.55:
				var furrow_a: float = 0.32 if yr_cur <= 1989 else 0.16
				for fi_f in [-1, 0, 1]:
					var foff: Vector2 = Vector2(float(fi_f) * 4.5 * cam_zoom, float(fi_f) * 2.25 * cam_zoom)
					draw_line(ctr + foff - Vector2(6.0 * cam_zoom, -3.0 * cam_zoom), ctr + foff + Vector2(6.0 * cam_zoom, -3.0 * cam_zoom), Color(0.46, 0.56, 0.28, furrow_a), maxf(1.0, 1.3 * cam_zoom))

			# 自动临街石材人行道与路缘石（赋予街区真实城市骨架）
			if not is_road_tile and not is_water_tile and cam_zoom >= 0.62:
				var p_n: Vector2 = Vector2(ctr.x, ctr.y - hh_z)
				var p_e: Vector2 = Vector2(ctr.x + hw_z, ctr.y)
				var p_s: Vector2 = Vector2(ctr.x, ctr.y + hh_z)
				var p_w: Vector2 = Vector2(ctr.x - hw_z, ctr.y)
				var curb_c: Color = Color("#EAE3D6")
				var edge_c: Color = Color("#B4ABA0")
				var cw: float = maxf(2.0, 3.6 * cam_zoom)
				if _road_cells.has(Vector2i(c, r - 1)):
					draw_line(p_n, p_e, curb_c, cw)
					draw_line(p_n, p_e, edge_c, 1.0)
				if _road_cells.has(Vector2i(c + 1, r)):
					draw_line(p_e, p_s, curb_c, cw)
					draw_line(p_e, p_s, edge_c, 1.0)
				if _road_cells.has(Vector2i(c, r + 1)):
					draw_line(p_s, p_w, curb_c, cw)
					draw_line(p_s, p_w, edge_c, 1.0)
				if _road_cells.has(Vector2i(c - 1, r)):
					draw_line(p_w, p_n, curb_c, cw)
					draw_line(p_w, p_n, edge_c, 1.0)

			# 湖泊外沿石砌亲水驳岸 + 水面波光 + 翠绿荷叶
			if is_water_tile:
				var wp_n: Vector2 = Vector2(ctr.x, ctr.y - hh_z)
				var wp_e: Vector2 = Vector2(ctr.x + hw_z, ctr.y)
				var wp_s: Vector2 = Vector2(ctr.x, ctr.y + hh_z)
				var wp_w: Vector2 = Vector2(ctr.x - hw_z, ctr.y)
				var bank_w: float = maxf(2.0, 3.2 * cam_zoom)
				if not _water_cells.has(Vector2i(c, r - 1)):
					draw_line(wp_n, wp_e, Color("#D9D3C5"), bank_w)
					draw_line(wp_n + Vector2(0, 2.0 * cam_zoom), wp_e + Vector2(0, 2.0 * cam_zoom), Color("#6E7D8B"), maxf(1.2, 1.8 * cam_zoom))
				if not _water_cells.has(Vector2i(c - 1, r)):
					draw_line(wp_w, wp_n, Color("#D9D3C5"), bank_w)
					draw_line(wp_w + Vector2(0, 2.0 * cam_zoom), wp_n + Vector2(0, 2.0 * cam_zoom), Color("#6E7D8B"), maxf(1.2, 1.8 * cam_zoom))
				if not _water_cells.has(Vector2i(c + 1, r)):
					draw_line(wp_e, wp_s, Color("#C7C0B0"), bank_w)
				if not _water_cells.has(Vector2i(c, r + 1)):
					draw_line(wp_s, wp_w, Color("#C7C0B0"), bank_w)
				# 动态波光
				var wave: float = sin(_anim_t * 2.1 + float(c * 1.7 + r * 1.3)) * 2.8 * cam_zoom
				draw_line(ctr + Vector2(-8.0 * cam_zoom + wave, -1.0 * cam_zoom), ctr + Vector2(5.0 * cam_zoom + wave, -1.0 * cam_zoom), Color(1, 1, 1, 0.45), maxf(1.0, 1.3 * cam_zoom))
				# 荷叶与夏荷点缀
				if (c + r) % 2 == 0 and m_cur >= 4 and m_cur <= 9:
					draw_circle(ctr + Vector2(7.0 * cam_zoom, 3.0 * cam_zoom), 3.4 * cam_zoom, Color("#2E8B57", 0.78))
					if m_cur >= 6 and m_cur <= 8:
						draw_circle(ctr + Vector2(7.0 * cam_zoom, 2.6 * cam_zoom), 1.4 * cam_zoom, Color("#F9A8D4"))
			# 道路中心黄虚线与十字路口斑马线
			elif bid == 41 and cam_zoom >= 0.65:
				draw_line(ctr - Vector2(8.5 * cam_zoom, -4.25 * cam_zoom), ctr + Vector2(8.5 * cam_zoom, -4.25 * cam_zoom), Color(0.99, 0.88, 0.46, 0.82), maxf(1.2, 1.6 * cam_zoom))
			elif bid == 42 and cam_zoom >= 0.65:
				draw_line(ctr - Vector2(8.5 * cam_zoom, 4.25 * cam_zoom), ctr + Vector2(8.5 * cam_zoom, 4.25 * cam_zoom), Color(0.99, 0.88, 0.46, 0.82), maxf(1.2, 1.6 * cam_zoom))
			elif is_road_tile and bid in [49, 50, 53] and cam_zoom >= 0.65:
				for zi in range(-1, 2):
					var zoff: Vector2 = Vector2(float(zi) * 5.0 * cam_zoom, float(zi) * 2.5 * cam_zoom)
					draw_line(ctr + zoff - Vector2(5.0 * cam_zoom, -2.5 * cam_zoom), ctr + zoff + Vector2(5.0 * cam_zoom, -2.5 * cam_zoom), Color(1, 1, 1, 0.74), maxf(1.2, 1.5 * cam_zoom))

	# 双生态湖泊专属园林小品（东北未名学府湖木拱桥/垂柳/游船 + 西北海淀公园水榭湖亭）
	_draw_lake_landmarks()

	# 街区功能性地面织理（随年代演化的车棚/停车场/充电桩、工业货场、学院路篮球场与红柱校门）
	_draw_block_micro_lots(u_stage)

	# 双螺旋核心市民广场地面同心石环纹样 + 四角北京花坛（环绕 11,14；2018+ AI 时代亮起科技光环）
	var mp_ctr: Vector2 = _iso_to_screen(_grid_to_iso(11.2, 14.2))
	_draw_iso_diamond(mp_ctr, tw_z * 1.85, th_z * 1.85, Color(0.97, 0.94, 0.88, 0.55), Color("#38BDF8", 0.65) if u_stage >= 4 else Color("#C9963B", 0.55))
	_draw_iso_diamond(mp_ctr, tw_z * 1.15, th_z * 1.15, Color(0.86, 0.96, 1.0, 0.85) if u_stage >= 4 else Color(0.90, 0.94, 0.98, 0.75), Color("#0EA5E9") if u_stage >= 4 else ThemeFactory.COL_PRIMARY.lightened(0.30))
	if cam_zoom >= 0.58:
		for fl_off in [Vector2(-0.78, -0.78), Vector2(0.78, -0.78), Vector2(0.78, 0.78), Vector2(-0.78, 0.78)]:
			var fp_m: Vector2 = _iso_to_screen(_grid_to_iso(11.2 + fl_off.x, 14.2 + fl_off.y))
			_draw_iso_diamond(fp_m, 12.0 * cam_zoom, 6.2 * cam_zoom, Color("#D6CBB8"), Color("#94A3B8"))
			draw_circle(fp_m + Vector2(0, -1.2 * cam_zoom), 2.8 * cam_zoom, Color("#DC2626"))
			draw_circle(fp_m + Vector2(1.4 * cam_zoom, -1.6 * cam_zoom), 1.6 * cam_zoom, Color("#FBBF24"))

	# 城市 2.5D 立体等距车流 + 时代演化的北京自行车潮 + 广场湖畔行人
	var bike_limit: int = _bikes.size() if u_stage == 0 else (mini(18, _bikes.size()) if u_stage == 1 else (mini(10, _bikes.size()) if u_stage <= 3 else mini(6, _bikes.size())))
	for bi in range(bike_limit):
		var bk: Dictionary = _bikes[bi]
		var b_from: Vector2i = bk["cur"]
		var b_to: Vector2i = bk["nxt"]
		var b_step: Vector2i = b_to - b_from
		if b_step == Vector2i.ZERO:
			continue
		var b_right: Vector2 = Vector2(-float(b_step.y), float(b_step.x))
		var bgc: float = lerpf(float(b_from.x), float(b_to.x), float(bk["t"])) + b_right.x * 0.35
		var bgr: float = lerpf(float(b_from.y), float(b_to.y), float(bk["t"])) + b_right.y * 0.35
		var bp: Vector2 = _iso_to_screen(_grid_to_iso(bgc, bgr))
		if bp.x >= -30.0 and bp.x <= size.x + 30.0 and bp.y >= -30.0 and bp.y <= size.y + 30.0:
			_draw_iso_bicycle(bp, b_step, bk["col"])

	# 车辆数量与涂装随年代演化：80年代黄面的/军绿 → 90年代夏利红出租 → 2000+多彩私家车 → 2018+新能源白银青车流
	var car_limit: int = mini(8, _cars.size()) if u_stage == 0 else (mini(14, _cars.size()) if u_stage == 1 else _cars.size())
	var era_car_pal: Array = [Color("#EAB308"), Color("#4D5D4E"), Color("#E2E8F0"), Color("#334155")] if u_stage == 0 else ([Color("#DC2626"), Color("#EAB308"), Color("#F8FAFC"), Color("#2563EB")] if u_stage == 1 else ([Color("#F8FAFC"), Color("#38BDF8"), Color("#F59E0B"), Color("#EF4444"), Color("#10B981")] if u_stage <= 3 else [Color("#FFFFFF"), Color("#E0F2FE"), Color("#34D399"), Color("#38BDF8"), Color("#CBD5E1")]))
	for ci_car in range(car_limit):
		var car: Dictionary = _cars[ci_car]
		var c_from: Vector2i = car["cur"]
		var c_to: Vector2i = car["nxt"]
		var step_i: Vector2i = c_to - c_from
		if step_i == Vector2i.ZERO:
			continue
		var frac: float = float(car["t"])
		# 网格空间右侧法线（中国靠右通行，严格与等距道路边缘平行）
		var right_g: Vector2 = Vector2(-float(step_i.y), float(step_i.x))
		var gc: float = lerpf(float(c_from.x), float(c_to.x), frac) + right_g.x * 0.16
		var gr: float = lerpf(float(c_from.y), float(c_to.y), frac) + right_g.y * 0.16
		var cp: Vector2 = _iso_to_screen(_grid_to_iso(gc, gr))
		if cp.x < -40.0 or cp.x > size.x + 40.0 or cp.y < -40.0 or cp.y > size.y + 40.0:
			continue
		var car_c: Color = era_car_pal[ci_car % era_car_pal.size()]
		_draw_iso_car(gc, gr, step_i, car_c, bool(car.get("is_bus", false)))

	if cam_zoom >= 0.68:
		for ped in _pedestrians:
			var phome: Vector2 = ped["home"]
			var pamp: Vector2 = ped["amp"]
			var wt: float = _anim_t * float(ped["spd"]) + float(ped["phase"])
			var pgc: float = phome.x + sin(wt) * pamp.x
			var pgr: float = phome.y + cos(wt * 0.85) * pamp.y
			var pp_s: Vector2 = _iso_to_screen(_grid_to_iso(pgc, pgr))
			if pp_s.x >= -20.0 and pp_s.x <= size.x + 20.0 and pp_s.y >= -20.0 and pp_s.y <= size.y + 20.0:
				_draw_pedestrian(pp_s, ped["col"], absf(sin(wt * 4.5)))

	# Pass 2: 建筑 + 随年代自然生长的街区建筑 + 路灯 + 行道树（先视口剔除再排序，大幅削减每帧 CPU 开销）
	var draw_list: Array = []
	var vx_min: float = -140.0
	var vx_max: float = size.x + 140.0
	var vy_min: float = -160.0
	var vy_max: float = size.y + 180.0
	for tr_it in _trees:
		var tp_c: Vector2 = _iso_to_screen(_grid_to_iso(float(tr_it["c"]), float(tr_it["r"])))
		if tp_c.x > -48.0 and tp_c.x < size.x + 48.0 and tp_c.y > -48.0 and tp_c.y < size.y + 48.0:
			draw_list.append({"kind": "tree", "c": tr_it["c"], "r": tr_it["r"], "sz": tr_it["sz"], "depth": float(tr_it["depth"])})
	if cam_zoom >= 0.68:
		for lp_it in _lamps:
			var lp_c: Vector2 = _iso_to_screen(_grid_to_iso(float(lp_it["c"]), float(lp_it["r"])))
			if lp_c.x > -24.0 and lp_c.x < size.x + 24.0 and lp_c.y > -24.0 and lp_c.y < size.y + 24.0:
				draw_list.append({"kind": "lamp", "c": lp_it["c"], "r": lp_it["r"], "depth": float(lp_it["depth"])})
	for ug in _urban_growth_sites:
		var syr: int = int(ug["spawn_year"])
		if yr_cur >= syr - 1:
			var ug_c: Vector2 = _iso_to_screen(_grid_to_iso(float(ug["c"]), float(ug["r"])))
			if ug_c.x > -100.0 and ug_c.x < size.x + 100.0 and ug_c.y > -100.0 and ug_c.y < size.y + 100.0:
				draw_list.append({
					"kind": "growth_bldg" if yr_cur >= syr else "growth_scaffold",
					"c": ug["c"],
					"r": ug["r"],
					"bid": ug["bid"],
					"spawn_year": syr,
					"depth": float(ug["depth"]),
				})
	for sb_it in _static_bldg_cells:
		var sb_p: Vector2 = _iso_to_screen(_grid_to_iso(float(sb_it["c"]), float(sb_it["r"])))
		if sb_p.x > vx_min and sb_p.x < vx_max and sb_p.y > vy_min and sb_p.y < vy_max:
			draw_list.append(sb_it)

	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["depth"]) < float(b["depth"]))

	var tree_green_tex: Texture2D = ThemeFactory.get_prop_tex("prop_tree_green")
	var tree_ginkgo_tex: Texture2D = ThemeFactory.get_prop_tex("prop_tree_ginkgo")
	var fountain_tex: Texture2D = ThemeFactory.get_prop_tex("prop_fountain")
	var label_queue: Array = []
	for item in draw_list:
		var ikind: String = String(item["kind"])
		if ikind == "growth_scaffold":
			var sc_p: Vector2 = _iso_to_screen(_grid_to_iso(float(item["c"]), float(item["r"])))
			if sc_p.x > -80 and sc_p.x < size.x + 80 and sc_p.y > -80 and sc_p.y < size.y + 80:
				_draw_mini_scaffold(float(item["c"]), float(item["r"]))
			continue
		if ikind == "growth_bldg":
			var gb_p: Vector2 = _iso_to_screen(_grid_to_iso(float(item["c"]), float(item["r"])))
			if gb_p.x > -100 and gb_p.x < size.x + 100 and gb_p.y > -100 and gb_p.y < size.y + 100:
				var age_bonus: int = clampi((yr_cur - int(item["spawn_year"])) / 6, 0, 2)
				_draw_context_block(float(item["c"]), float(item["r"]), int(item["bid"]), mini(4, maxi(1, u_stage + (1 if age_bonus >= 2 and u_stage < 4 else 0))))
			continue
		if ikind == "lamp":
			var lpp: Vector2 = _iso_to_screen(_grid_to_iso(float(item["c"]), float(item["r"])))
			if cam_zoom >= 0.68 and lpp.x > -24 and lpp.x < size.x + 24 and lpp.y > -24 and lpp.y < size.y + 24:
				_draw_street_lamp(lpp, yr_cur >= 2000)
			continue
		if ikind == "tree":
			var tp: Vector2 = _iso_to_screen(_grid_to_iso(float(item["c"]), float(item["r"])))
			if tp.x > -48 and tp.x < size.x + 48 and tp.y > -48 and tp.y < size.y + 48:
				var use_ginkgo: bool = is_autumn or (int(round(float(item["depth"]))) % 4 == 0)
				var t_tex: Texture2D = tree_ginkgo_tex if (use_ginkgo and tree_ginkgo_tex != null) else tree_green_tex
				if t_tex != null:
					var tsz_px: float = 34.0 * float(item["sz"]) * cam_zoom
					# 统一 30° 东南方向日光树影
					draw_colored_polygon(PackedVector2Array([
						tp + Vector2(-tsz_px * 0.16, 1.0 * cam_zoom),
						tp + Vector2(tsz_px * 0.42, 4.0 * cam_zoom),
						tp + Vector2(tsz_px * 0.28, 8.0 * cam_zoom),
						tp + Vector2(-tsz_px * 0.24, 4.0 * cam_zoom),
					]), Color(0.05, 0.13, 0.10, 0.17))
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

		# 低矮雅致的 2.5D 街区配套建筑（61..64），随时代从 80 年代砖房演化为 2020s 玻璃科创中高层！
		if bid >= 61 and bid <= 64 and not is_lm:
			_draw_context_block(float(c), float(r), bid, u_stage)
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
		var is_vac_plot: bool = is_lm and EstateSim.is_vacant_plot(lm)
		var vac_built: bool = is_vac_plot and (not owned_site.is_empty()) and String(owned_site.get("mode", "")) == "owned"
		if is_vac_plot and not vac_built:
			# 可拍购储备空地（未拍：带测绘界桩与待拍告示牌；已拍囤地：绿金私产围栏+我方旗帜）
			_draw_vacant_plot(base_c, base_r, lm, owned_site, lm_open, is_hov or is_sel)
			var hit_v: Rect2 = Rect2(scr.x - fw * 0.85, scr.y - 38.0 * cam_zoom, fw * 1.70, fh * 1.50 + 38.0 * cam_zoom)
			_landmark_rects[lm_id] = hit_v
			if lm_open or is_hov or is_sel:
				label_queue.append({
					"lm": lm,
					"owned": owned_site,
					"open": lm_open,
					"vacant": true,
					"pos": Vector2(scr.x, scr.y - 26.0 * cam_zoom),
					"priority": 3 if (is_hov or is_sel) else (2 if not owned_site.is_empty() else 1),
					"hovered": is_hov or is_sel,
				})
			continue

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

		var built_r_key: String = String(owned_site.get("role", "")) if vac_built else ""
		var tex: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm, built_r_key) if is_lm else ThemeFactory.get_building_tex_for_block(bid, c * 7 + r * 13)
		var floor_scale: float = clampf(0.84 + float(int(lm.get("floors", 12))) * 0.014, 0.88, 1.22) if is_lm else 1.0
		var sprite_sz: float = (118.0 if bid == 59 else (136.0 * floor_scale if is_lm else 66.0)) * cam_zoom
		if tex != null:
			# 建筑石材台基 + 统一 30° 东南方向日光拉长投影（彻底解决浮空感！）
			var lift_y: float = -GameFeelConfig.MAP_HOVER_LIFT_PX * cam_zoom if (is_lm and (is_hov or is_sel)) else 0.0
			if is_lm:
				_draw_iso_diamond(scr, fw * 1.18, fh * 1.18, Color(0.93, 0.91, 0.86, 0.82), Color(0.75, 0.72, 0.66, 0.75))
				var sh_len: float = clampf(float(int(lm.get("floors", 12))) * 1.65, 16.0, 42.0) * cam_zoom
				draw_colored_polygon(PackedVector2Array([
					scr + Vector2(-fw * 0.34, fh * 0.06),
					scr + Vector2(fw * 0.36, -fh * 0.10),
					scr + Vector2(fw * 0.36 + sh_len, -fh * 0.10 + sh_len * 0.48),
					scr + Vector2(0.0 + sh_len * 0.85, fh * 0.44 + sh_len * 0.38),
					scr + Vector2(-fw * 0.34, fh * 0.16),
				]), Color(0.05, 0.11, 0.21, 0.21 if (is_hov or is_sel) else 0.17))
			else:
				draw_colored_polygon(PackedVector2Array([
					scr + Vector2(-sprite_sz * 0.26, 2.0 * cam_zoom),
					scr + Vector2(sprite_sz * 0.34, -2.0 * cam_zoom),
					scr + Vector2(sprite_sz * 0.56, 10.0 * cam_zoom),
					scr + Vector2(sprite_sz * 0.08, 16.0 * cam_zoom),
				]), Color(0.05, 0.12, 0.22, 0.18))
			var dst_r: Rect2 = Rect2(scr.x - sprite_sz * 0.5, scr.y - sprite_sz * 0.78 + fh * 0.30 + lift_y, sprite_sz, sprite_sz)
			var mod_c: Color = Color(1.10, 1.10, 1.10, 1.0) if (is_hov or is_sel) else Color.WHITE
			draw_texture_rect(tex, dst_r, false, mod_c)
			# 2005+ 现代高层大厦天台微光航标灯 & 1998+ 电子卖场顶部流光霓虹条
			if is_lm and yr_cur >= 2005 and int(lm.get("floors", 10)) >= 18:
				var led_p: float = 0.55 + 0.45 * sin(_anim_t * 3.2 + float(lm_id))
				var top_pt: Vector2 = Vector2(scr.x, dst_r.position.y + sprite_sz * 0.12)
				draw_circle(top_pt, 3.0 * cam_zoom, Color(0.22, 0.74, 0.97, 0.35 * led_p))
				draw_circle(top_pt, 1.4 * cam_zoom, Color(0.95, 0.98, 1.0, 0.9 * led_p))
			if is_lm and yr_cur >= 1998 and String(lm.get("zone_type", "")) == "mall" and cam_zoom >= 0.52:
				var m_pulse: float = 0.65 + 0.35 * sin(_anim_t * 2.4 + float(lm_id) * 1.3)
				var sign_y: float = dst_r.position.y + sprite_sz * 0.28
				var sign_c: Color = Color(0.22, 0.74, 0.97, 0.85 * m_pulse) if yr_cur >= 2016 else Color(0.98, 0.75, 0.14, 0.85 * m_pulse)
				draw_line(Vector2(scr.x - 14.0 * cam_zoom, sign_y), Vector2(scr.x + 14.0 * cam_zoom, sign_y), sign_c, maxf(1.5, 2.2 * cam_zoom))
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

	# 标志性北京中关村街景：绿底白字主干道龙门架路牌、十字路口红绿灯与红白公交站亭
	_draw_beijing_streetscape(u_stage, bold_font)

	# 2009+ 北京地铁 4 号线 / 中关村高架轨交走廊、玻璃拱顶高架站与穿梭银青列车（真实历史里程碑！）
	if yr_cur >= 2009:
		_draw_elevated_metro(u_stage, bold_font)

	# 36×36 中关村五大片区路标水印（沿外围绿化带/湖畔大道摆放，与全部 22 处地标/空地铭牌零重叠）
	if cam_zoom >= 0.44:
		var districts: Array = [
			{"c": -0.3, "r": 21.5, "txt": "西区 · 工业制造基地", "col": ThemeFactory.COL_TEAL},
			{"c": 29.0, "r": 2.5, "txt": "东北 · 学院路科研园", "col": ThemeFactory.COL_PRIMARY},
			{"c": 2.8, "r": 0.2, "txt": "中轴 · 海淀商办大道", "col": ThemeFactory.COL_TEXT_SUB},
			{"c": 34.4, "r": 21.0, "txt": "东南 · 核心电子卖场", "col": ThemeFactory.COL_AMBER_HOVER},
			{"c": 18.0, "r": 35.0, "txt": "南区 · 中关村科创拓展带（储备空地）", "col": ThemeFactory.COL_GREEN_DARK},
		]
		for dist_it in districts:
			var dp: Vector2 = _iso_to_screen(_grid_to_iso(float(dist_it["c"]), float(dist_it["r"])))
			if dp.x < 60.0 or dp.x > size.x - 60.0 or dp.y < 118.0 or dp.y > size.y - 92.0:
				continue
			var dt: String = String(dist_it["txt"])
			var dcol: Color = dist_it["col"]
			var dsz: Vector2 = bold_font.get_string_size(dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var dr_pill: Rect2 = Rect2(dp.x - dsz.x * 0.5 - 8.0, dp.y - dsz.y * 0.5 - 3.0, dsz.x + 16.0, dsz.y + 6.0)
			_district_pill_style.border_color = Color(dcol.r, dcol.g, dcol.b, 0.45)
			draw_style_box(_district_pill_style, dr_pill)
			draw_string(bold_font, Vector2(dr_pill.position.x + 8.0, dr_pill.position.y + dsz.y + 1.0), dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, dcol)

	# 极轻柔日光漂移云影 + 盘旋的北京白鸽群（增添鲜活城市气息）
	for ci in range(3):
		var cx: float = fmod(_anim_t * (10.0 + float(ci) * 3.5) + float(ci) * 480.0, size.x + 360.0) - 180.0
		var cy: float = 120.0 + float(ci) * 210.0
		draw_circle(Vector2(cx, cy), 110.0, Color(1.0, 1.0, 1.0, 0.045))
		draw_circle(Vector2(cx + 68.0, cy + 12.0), 82.0, Color(1.0, 1.0, 1.0, 0.035))
	_draw_pigeon_flocks()

	# Pass 3: 两级清爽地标铭牌体系（己方/友商/悬停用高辨识深色行政标牌 + 短名；未入驻中立地标用低干扰半透深蓝微签）
	label_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["priority"]) > int(b["priority"]))
	var placed_pills: Array = []
	for lq in label_queue:
		var lm: Dictionary = lq["lm"]
		var owned: Dictionary = lq["owned"]
		var pos: Vector2 = lq["pos"]
		var hovered: bool = bool(lq["hovered"])
		var prio: int = int(lq["priority"])
		var is_vac_lbl: bool = bool(lq.get("vacant", false))
		var full_name: String = String(lm.get("name", ""))
		var short_name: String = _short_landmark_name(full_name)
		var title: String = full_name if hovered else short_name
		if not bool(lq.get("open", true)):
			title = "%s（%d年%s）" % [full_name, int(lm.get("open_year", 1987)), "挂牌" if is_vac_lbl else "竣工"]
		var lid_chk: int = int(lm.get("id", -1))
		var rv_site: Dictionary = RivalAiSim.get_rival_site(state, lid_chk) if state != null else {}
		var style: StyleBoxFlat = _pill_style_muted
		var txt_col: Color = Color("#E2E8F0")
		var ptr_col: Color = Color(0.55, 0.67, 0.84, 0.78)
		if hovered:
			style = _pill_style_hover
			txt_col = Color.WHITE
			ptr_col = ThemeFactory.COL_GOLD_LIGHT
		elif not owned.is_empty():
			var is_land_only: bool = String(owned.get("mode", "")) == "land_only"
			if is_land_only:
				title = "%s · 囤地(待建)" % short_name
				style = _pill_style_gold
				txt_col = ThemeFactory.COL_GOLD_LIGHT
				ptr_col = ThemeFactory.COL_GOLD
			else:
				var role_s: String = String(EstateSim.ROLE_LABELS.get(String(owned.get("role", "hq")), "据点")).replace("生产", "").replace("研发中心", "研发")
				var is_own_buy: bool = String(owned.get("mode", "")) == "owned"
				var tag: String = "自建" if (is_own_buy and EstateSim.is_vacant_plot(lm)) else ("自有" if is_own_buy else "Lv.%d" % int(owned.get("level", 1)))
				title = "%s · %s(%s)" % [short_name, role_s, tag]
				style = _pill_style_gold if is_own_buy else _pill_style_owned
				txt_col = ThemeFactory.COL_GOLD_LIGHT if is_own_buy else Color("#A7F3D0")
				ptr_col = ThemeFactory.COL_GOLD if is_own_buy else Color("#34D399")
		elif is_vac_lbl and bool(lq.get("open", true)):
			title = "%s · 待拍" % short_name
			style = _pill_style_vacant
			txt_col = Color("#D9F99D")
			ptr_col = Color("#A3E635")
		elif not rv_site.is_empty():
			var rv_raw: String = String(rv_site.get("rival_name", "友商"))
			var rv_short: String = rv_raw.left(2) if rv_raw.length() >= 4 else rv_raw
			title = "%s · %s" % [short_name, rv_short]
			style = _pill_style_rival
			txt_col = Color("#FECDD3")
			ptr_col = Color("#FB7185")

		var fsize: int = 12 if (hovered or prio >= 2) else 11
		var use_font: Font = bold_font if (hovered or prio >= 2) else font
		var tsz: Vector2 = use_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var pad_h: float = 9.0 if (hovered or prio >= 2) else 7.5
		var pill: Rect2 = Rect2(pos.x - tsz.x * 0.5 - pad_h, pos.y - tsz.y - 8.0, tsz.x + pad_h * 2.0, tsz.y + 8.0)
		if pill.position.y < 76.0 or pill.end.y > size.y - 84.0:
			continue

		var overlaps: bool = false
		if prio == 1:
			for prev_r in placed_pills:
				if (prev_r as Rect2).grow(4.0).intersects(pill):
					overlaps = true
					break
		if overlaps and cam_zoom < 1.25:
			continue

		placed_pills.append(pill)
		draw_style_box(style, pill)
		# 精致图钉细杆 + 圆点锚标（商业策略游戏感）
		draw_line(Vector2(pos.x, pill.end.y), Vector2(pos.x, pill.end.y + 6.0), ptr_col, 1.5)
		draw_circle(Vector2(pos.x, pill.end.y + 6.0), 2.4, ptr_col)
		draw_string(use_font, Vector2(pill.position.x + pad_h, pill.position.y + tsz.y + 0.5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)

		var lid2: int = int(lm.get("id", -1))
		if _landmark_rects.has(lid2):
			_landmark_rects[lid2] = (_landmark_rects[lid2] as Rect2).merge(pill)

	# Pass 4: 左下角悬浮悬停预览卡（在控制条上方）
	if _hovered_landmark_id >= 0 and data.landmarks_by_id.has(_hovered_landmark_id):
		var hlm: Dictionary = data.landmarks_by_id[_hovered_landmark_id]
		var hown: Dictionary = owned_by_lm.get(_hovered_landmark_id, {})
		var card_r: Rect2 = Rect2(18, size.y - 234, 344, 98)
		draw_style_box(_hover_card_style, card_r)
		draw_string(bold_font, card_r.position + Vector2(14, 26), String(hlm["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ThemeFactory.COL_TEXT)
		var is_vac_h: bool = EstateSim.is_vacant_plot(hlm)
		var zlbl_h: String = String(hlm.get("zone_label", "商办大楼"))
		var cap_meta: String = "工厂产能 %d台/月" % int(hlm.get("factory_capacity", 480)) if String(hlm.get("zone_type", "")) == "factory" else ("月销基线 %d台" % int(hlm["store_capacity"]) if int(hlm["store_capacity"]) > 0 else "科研办公专精")
		var meta_s: String = "%s · %s%d层 · %s" % [zlbl_h, "可建" if is_vac_h else "", int(hlm["floors"]), cap_meta]
		draw_string(font, card_r.position + Vector2(14, 48), meta_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_MUTED)
		var h_open: bool = state == null or EstateSim.is_landmark_open(hlm, state.year)
		if not h_open:
			draw_string(font, card_r.position + Vector2(14, 68), "规划阶段 · 预计 %d 年正式%s" % [int(hlm.get("open_year", 1987)), "挂牌拍卖" if is_vac_h else "竣工招商"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_AMBER_HOVER)
			draw_string(bold_font, card_r.position + Vector2(14, 88), "点击查看规划信息 →", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_MUTED)
		elif is_vac_h:
			var l_p: int = EstateSim.current_buy_price(hlm, state.year)
			var b_c: int = EstateSim.current_build_cost(hlm, state.year)
			var is_built_h: bool = (not hown.is_empty()) and String(hown.get("mode", "")) == "owned"
			var price_v: String = "自建自有产权 · 估值 %s" % ThemeFactory.fmt_compact_money(l_p + b_c) if is_built_h else "%d年拍地 %s  |  建楼造价 %s" % [state.year, ThemeFactory.fmt_compact_money(l_p), ThemeFactory.fmt_compact_money(b_c)]
			draw_string(font, card_r.position + Vector2(14, 68), price_v, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT_SUB)
			var cta_v: String = "点击管理自建大楼 →" if is_built_h else ("已囤地 · 点击开工自建大楼 →" if not hown.is_empty() else "点击拍地囤地 / 开工自建 →")
			draw_string(bold_font, card_r.position + Vector2(14, 88), cta_v, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_GREEN_DARK if not hown.is_empty() else ThemeFactory.COL_AMBER_HOVER)
		else:
			var price_s: String = "%d年：月租 %s | 买断 %s" % [state.year, ThemeFactory.fmt_compact_money(EstateSim.current_rent(hlm, state.year)), ThemeFactory.fmt_compact_money(EstateSim.current_buy_price(hlm, state.year))]
			draw_string(font, card_r.position + Vector2(14, 68), price_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT_SUB)
			var hrv: Dictionary = RivalAiSim.get_rival_site(state, _hovered_landmark_id) if state != null else {}
			var cta_s: String = "点击管理已入驻据点 →" if not hown.is_empty() else ("劲敌驻扎：%s · 点击买断清空 →" % String(hrv.get("rival_name", "")) if not hrv.is_empty() else "点击查看入驻 / 买断方案 →")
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
		_floater_box.bg_color = Color(1, 1, 1, 0.96 * a)
		_floater_box.border_color = Color(col.r, col.g, col.b, a)
		draw_style_box(_floater_box, fr)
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


func _short_landmark_name(full_name: String) -> String:
	match full_name:
		"海淀创业小楼":
			return "海淀创业楼"
		"西郊微电子工场":
			return "西郊电子厂"
		"永丰精密制造园":
			return "永丰制造园"
		"学院路创新中心":
			return "学院创新楼"
		"海淀北路储备地":
			return "海淀北路地"
		"学院路科研储备地":
			return "学院路科研地"
		"西区制造园储备地":
			return "西区制造地"
		"中关村东路商业空地":
			return "中关村东路地"
		"知春路南区储备地":
			return "知春路南地"
		"上地产业园储备地":
			return "上地产业地"
		"上地信息产业储备地":
			return "上地产业地"
		"五道口科创空地":
			return "五道口科创地"
		"中关村未来城地王":
			return "未来城地王"
	return full_name


func _draw_lake_landmarks() -> void:
	var sc: float = cam_zoom
	# 1. 东北角未名学府湖（30..33, 2..4）：古韵红栏木拱桥 + 游船涟漪 + 岸边垂柳与木椅
	var br_a: Vector2 = _iso_to_screen(_grid_to_iso(31.1, 2.4))
	var br_b: Vector2 = _iso_to_screen(_grid_to_iso(32.7, 3.0))
	var br_m: Vector2 = br_a.lerp(br_b, 0.5) + Vector2(0.0, -7.5 * sc)
	if br_m.x > -60.0 and br_m.x < size.x + 60.0 and br_m.y > -60.0 and br_m.y < size.y + 60.0:
		var bridge_pts: PackedVector2Array = PackedVector2Array([br_a, br_m, br_b])
		draw_polyline(PackedVector2Array([br_a + Vector2(0, 3 * sc), br_m + Vector2(0, 4 * sc), br_b + Vector2(0, 3 * sc)]), Color(0.06, 0.16, 0.24, 0.28), maxf(3.0, 5.2 * sc))
		draw_polyline(bridge_pts, Color("#B48352"), maxf(3.2, 5.6 * sc))
		draw_polyline(PackedVector2Array([br_a + Vector2(0, -3.5 * sc), br_m + Vector2(0, -4.0 * sc), br_b + Vector2(0, -3.5 * sc)]), Color("#991B1B"), maxf(1.2, 1.8 * sc))

	# 2. 西北角海淀公园大湖（2..4, 2..4）：传统朱柱湖心亭与亲水木栈台
	var pv: Vector2 = _iso_to_screen(_grid_to_iso(3.0, 2.9))
	if pv.x > -60.0 and pv.x < size.x + 60.0 and pv.y > -60.0 and pv.y < size.y + 60.0:
		draw_circle(pv + Vector2(4 * sc, 4 * sc), 11.5 * sc, Color(0.05, 0.14, 0.22, 0.22))
		_draw_iso_diamond(pv, 24.0 * sc, 13.0 * sc, Color("#D6C3A5"), Color("#8C7355"))
		for dx in [-6.5, 6.5]:
			draw_line(pv + Vector2(dx * sc, -1.0 * sc), pv + Vector2(dx * sc, -10.5 * sc), Color("#991B1B"), maxf(1.2, 1.7 * sc))
		draw_colored_polygon(PackedVector2Array([
			pv + Vector2(-12.5 * sc, -9.5 * sc),
			pv + Vector2(12.5 * sc, -9.5 * sc),
			pv + Vector2(0.0, -21.0 * sc),
		]), Color("#1E6F5C"))
		draw_colored_polygon(PackedVector2Array([
			pv + Vector2(0.0, -9.5 * sc),
			pv + Vector2(12.5 * sc, -9.5 * sc),
			pv + Vector2(0.0, -21.0 * sc),
		]), Color("#145344"))
		draw_circle(pv + Vector2(0.0, -21.5 * sc), 1.8 * sc, ThemeFactory.COL_GOLD_LIGHT)

	# 3. 湖面缓行白色游船与柔和 V 形水波（海淀公园大湖 & 未名学府湖）
	for boat_cfg in [
		{"c": 3.55 + sin(_anim_t * 0.35) * 0.45, "r": 3.75 + cos(_anim_t * 0.28) * 0.35, "dir": cos(_anim_t * 0.35)},
		{"c": 32.1 + cos(_anim_t * 0.31) * 0.45, "r": 3.55 + sin(_anim_t * 0.25) * 0.32, "dir": -sin(_anim_t * 0.31)},
	]:
		var bp: Vector2 = _iso_to_screen(_grid_to_iso(float(boat_cfg["c"]), float(boat_cfg["r"])))
		if bp.x > -30.0 and bp.x < size.x + 30.0 and bp.y > -30.0 and bp.y < size.y + 30.0:
			var sgn: float = 1.0 if float(boat_cfg["dir"]) >= 0.0 else -1.0
			draw_line(bp, bp + Vector2(-sgn * 7.5 * sc, -2.5 * sc), Color(1, 1, 1, 0.45), maxf(1.0, 1.2 * sc))
			draw_line(bp, bp + Vector2(-sgn * 7.5 * sc, 2.5 * sc), Color(1, 1, 1, 0.45), maxf(1.0, 1.2 * sc))
			draw_line(bp + Vector2(-3.5 * sc, 0), bp + Vector2(3.5 * sc, 0), Color("#F8FAFC"), maxf(2.0, 3.0 * sc))
			draw_line(bp + Vector2(-2.2 * sc, -1.2 * sc), bp + Vector2(2.2 * sc, -1.2 * sc), Color("#DC2626"), maxf(1.0, 1.4 * sc))

	# 4. 湖畔垂柳与亲水木椅（软化水岸与草坪过渡）
	if sc >= 0.55:
		for wp_cfg in [Vector2(4.45, 3.2), Vector2(2.15, 4.4), Vector2(30.2, 3.6), Vector2(33.3, 4.1), Vector2(30.8, 32.4)]:
			var wp: Vector2 = _iso_to_screen(_grid_to_iso(wp_cfg.x, wp_cfg.y))
			if wp.x < -30.0 or wp.x > size.x + 30.0 or wp.y < -30.0 or wp.y > size.y + 30.0:
				continue
			draw_circle(wp + Vector2(2.0 * sc, 2.0 * sc), 6.2 * sc, Color(0.05, 0.14, 0.08, 0.18))
			draw_line(wp, wp + Vector2(0, -8.5 * sc), Color("#6B4F35"), maxf(1.4, 2.0 * sc))
			draw_circle(wp + Vector2(0, -10.5 * sc), 6.8 * sc, Color("#4D7C0F", 0.85))
			draw_circle(wp + Vector2(-2.2 * sc, -12.0 * sc), 4.6 * sc, Color("#84CC16", 0.88))
			# 细垂柳枝丝
			for lx in [-3.8, -1.2, 1.5, 3.8]:
				var sway_l: float = sin(_anim_t * 1.8 + wp_cfg.x + lx) * 1.0 * sc
				draw_line(wp + Vector2(lx * sc, -9.0 * sc), wp + Vector2(lx * sc + sway_l, -2.5 * sc), Color("#A3E635", 0.72), maxf(0.8, 1.1 * sc))
		# 湖畔木质长椅
		for bch in [Vector2(4.65, 2.3), Vector2(30.4, 2.3), Vector2(31.6, 30.6)]:
			var bcp: Vector2 = _iso_to_screen(_grid_to_iso(bch.x, bch.y))
			if bcp.x > -20.0 and bcp.x < size.x + 20.0 and bcp.y > -20.0 and bcp.y < size.y + 20.0:
				draw_line(bcp + Vector2(-4.5 * sc, 0), bcp + Vector2(4.5 * sc, -2.2 * sc), Color("#92400E"), maxf(1.8, 2.6 * sc))


func _draw_block_micro_lots(u_stage: int) -> void:
	var sc: float = cam_zoom
	if sc < 0.45:
		return
	# 1. 地标旁时代演化配套场院（80s 蓝色单车棚 -> 90s-10s 划线停车场 -> 2020s 新能源超充站）
	var lot_spots: Array = [
		Vector2(9.6, 7.6), Vector2(9.6, 15.6), Vector2(17.6, 15.6),
		Vector2(17.6, 23.6), Vector2(25.6, 15.6), Vector2(17.6, 2.6),
	]
	for ls in lot_spots:
		var lp: Vector2 = _iso_to_screen(_grid_to_iso(ls.x, ls.y))
		if lp.x < -70.0 or lp.x > size.x + 70.0 or lp.y < -70.0 or lp.y > size.y + 70.0:
			continue
		var pw: float = TILE_W * 1.15 * sc
		var ph: float = TILE_H * 1.15 * sc
		if u_stage == 0:
			# 1984-89 北京经典蓝铁皮顶单位自行车棚
			_draw_iso_diamond(lp, pw, ph, Color("#D6D3CD"), Color("#A8A29E"))
			_draw_iso_box(ls.x, ls.y, 0.36, 0.24, 5.2 * sc, 7.2 * sc, Color("#2563EB"), Color("#1D4ED8"), Color("#1E40AF"))
			for post_o in [Vector2(-0.32, -0.20), Vector2(0.32, -0.20), Vector2(0.32, 0.20), Vector2(-0.32, 0.20)]:
				var pp: Vector2 = _iso_to_screen(_grid_to_iso(ls.x + post_o.x, ls.y + post_o.y))
				draw_line(pp, pp + Vector2(0, -5.6 * sc), Color("#64748B"), maxf(1.0, 1.4 * sc))
		else:
			# 1990+ 柏油划线停车场（2018+ 升级青色超充桩与新能源车）
			_draw_iso_diamond(lp, pw, ph, Color("#475569") if u_stage >= 4 else Color("#64748B"), Color("#38BDF8", 0.55) if u_stage >= 4 else Color("#CBD5E1", 0.70))
			if sc >= 0.58:
				for si in [-0.22, 0.0, 0.22]:
					var pa: Vector2 = _iso_to_screen(_grid_to_iso(ls.x + si, ls.y - 0.32))
					var pb: Vector2 = _iso_to_screen(_grid_to_iso(ls.x + si, ls.y + 0.14))
					draw_line(pa, pb, Color(1, 1, 1, 0.55), maxf(0.9, 1.1 * sc))
				var p_cols: Array = [Color("#F8FAFC"), Color("#38BDF8"), Color("#34D399")] if u_stage >= 4 else [Color("#E2E8F0"), Color("#DC2626"), Color("#2563EB")]
				for ci_p in range(2):
					var c_off: float = -0.11 + float(ci_p) * 0.24
					_draw_iso_box(ls.x + c_off, ls.y - 0.06, 0.09, 0.14, 0.0, 3.6 * sc, p_cols[ci_p], (p_cols[ci_p] as Color).darkened(0.18), (p_cols[ci_p] as Color).darkened(0.32))
				if u_stage >= 4:
					var chg_p: Vector2 = _iso_to_screen(_grid_to_iso(ls.x - 0.34, ls.y - 0.34))
					draw_line(chg_p, chg_p + Vector2(0, -6.0 * sc), Color("#0EA5E9"), maxf(1.4, 2.0 * sc))
					draw_circle(chg_p + Vector2(0, -6.4 * sc), maxf(1.4, 1.8 * sc), Color("#7DD3FC"))

	# 2. 西区工业制造基地装卸货场 + 集装箱（华成 & 华峰南侧）
	for iy in [Vector2(3.4, 17.6), Vector2(3.4, 25.6)]:
		var ip: Vector2 = _iso_to_screen(_grid_to_iso(iy.x, iy.y))
		if ip.x < -70.0 or ip.x > size.x + 70.0 or ip.y < -70.0 or ip.y > size.y + 70.0:
			continue
		_draw_iso_diamond(ip, TILE_W * 1.18 * sc, TILE_H * 1.18 * sc, Color("#CBD5E1"), Color("#EAB308", 0.78))
		_draw_iso_box(iy.x - 0.18, iy.y - 0.10, 0.14, 0.26, 0.0, 6.2 * sc, Color("#2563EB"), Color("#1D4ED8"), Color("#1E3A8A"))
		_draw_iso_box(iy.x + 0.16, iy.y + 0.08, 0.14, 0.24, 0.0, 5.8 * sc, Color("#C2410C"), Color("#9A3412"), Color("#7C2D12"))

	# 3. 东北学院路科研园：迷你高校篮球场 (26.2, 8.2) + 传统红柱校门 (18.0, 5.45)
	var bc_p: Vector2 = _iso_to_screen(_grid_to_iso(26.2, 8.2))
	if bc_p.x > -70.0 and bc_p.x < size.x + 70.0 and bc_p.y > -70.0 and bc_p.y < size.y + 70.0:
		_draw_iso_diamond(bc_p, TILE_W * 1.24 * sc, TILE_H * 1.24 * sc, Color("#15803D"), Color("#F8FAFC"))
		_draw_iso_diamond(bc_p, TILE_W * 0.96 * sc, TILE_H * 0.96 * sc, Color("#2563EB", 0.85), Color("#F8FAFC"))
		var b_mid1: Vector2 = _iso_to_screen(_grid_to_iso(26.2, 7.75))
		var b_mid2: Vector2 = _iso_to_screen(_grid_to_iso(26.2, 8.65))
		draw_line(b_mid1, b_mid2, Color("#F8FAFC", 0.85), maxf(1.0, 1.3 * sc))
		draw_circle(bc_p, 3.2 * sc, Color("#F59E0B", 0.82))

	var gate_p: Vector2 = _iso_to_screen(_grid_to_iso(18.0, 5.52))
	if gate_p.x > -60.0 and gate_p.x < size.x + 60.0 and gate_p.y > -60.0 and gate_p.y < size.y + 60.0:
		var gp_l: Vector2 = _iso_to_screen(_grid_to_iso(17.55, 5.52))
		var gp_r: Vector2 = _iso_to_screen(_grid_to_iso(18.45, 5.52))
		var gh: float = 15.0 * sc
		draw_line(gp_l, gp_l + Vector2(0, -gh), Color("#991B1B"), maxf(2.0, 2.8 * sc))
		draw_line(gp_r, gp_r + Vector2(0, -gh), Color("#991B1B"), maxf(2.0, 2.8 * sc))
		draw_line(gp_l + Vector2(0, -gh), gp_r + Vector2(0, -gh), Color("#1E6F5C"), maxf(3.0, 4.4 * sc))
		draw_line(gp_l + Vector2(-2.0 * sc, -gh - 2.2 * sc), gp_r + Vector2(2.0 * sc, -gh - 2.2 * sc), Color("#145344"), maxf(2.2, 3.2 * sc))
		var g_mid: Vector2 = gp_l.lerp(gp_r, 0.5) + Vector2(0, -gh + 1.5 * sc)
		draw_rect(Rect2(g_mid.x - 5.5 * sc, g_mid.y - 2.0 * sc, 11.0 * sc, 4.2 * sc), Color("#B45309"), true)


func _draw_beijing_streetscape(u_stage: int, bold_font: Font) -> void:
	var sc: float = cam_zoom
	if sc < 0.48:
		return
	# 1. 标志性北京绿底白字主干道龙门架路牌（中关村大街 / 知春路 / 学院路）
	var gantries: Array = [
		{"c1": 12.45, "r1": 8.4, "c2": 13.55, "r2": 8.4, "txt": "中关村大街"},
		{"c1": 10.2, "r1": 20.45, "c2": 10.2, "r2": 21.55, "txt": "知春路"},
		{"c1": 20.45, "r1": 11.4, "c2": 21.55, "r2": 11.4, "txt": "学院路"},
	]
	for g in gantries:
		var p1: Vector2 = _iso_to_screen(_grid_to_iso(float(g["c1"]), float(g["r1"])))
		var p2: Vector2 = _iso_to_screen(_grid_to_iso(float(g["c2"]), float(g["r2"])))
		var mid: Vector2 = p1.lerp(p2, 0.5)
		if mid.x < -80.0 or mid.x > size.x + 80.0 or mid.y < -80.0 or mid.y > size.y + 80.0:
			continue
		var gh: float = 20.0 * sc
		draw_line(p1, p1 + Vector2(0, -gh), Color("#64748B"), maxf(1.5, 2.2 * sc))
		draw_line(p2, p2 + Vector2(0, -gh), Color("#64748B"), maxf(1.5, 2.2 * sc))
		draw_line(p1 + Vector2(0, -gh), p2 + Vector2(0, -gh), Color("#94A3B8"), maxf(1.6, 2.4 * sc))
		var gt: String = String(g["txt"])
		var fsz: int = clampi(int(round(10.5 * sc)), 8, 12)
		var tsz: Vector2 = bold_font.get_string_size(gt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
		var board_r: Rect2 = Rect2(mid.x - tsz.x * 0.5 - 5.0, mid.y - gh - tsz.y * 0.5 - 3.5, tsz.x + 10.0, tsz.y + 5.0)
		draw_rect(board_r, Color("#047857"), true)
		draw_rect(board_r, Color("#F8FAFC"), false, maxf(1.0, 1.3 * sc))
		if sc >= 0.54:
			draw_string(bold_font, Vector2(board_r.position.x + 5.0, board_r.position.y + tsz.y + 0.5), gt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color.WHITE)

	# 2. 十字路口双色红绿灯（随时间交替跳动）
	if sc >= 0.62:
		var phase_ns: bool = fmod(_anim_t, 6.0) < 3.0
		for ix in [Vector2(5, 13), Vector2(13, 13), Vector2(21, 13), Vector2(13, 21), Vector2(21, 21)]:
			var sp_n: Vector2 = _iso_to_screen(_grid_to_iso(ix.x - 0.45, ix.y - 0.45))
			if sp_n.x < -20.0 or sp_n.x > size.x + 20.0 or sp_n.y < -20.0 or sp_n.y > size.y + 20.0:
				continue
			draw_line(sp_n, sp_n + Vector2(0, -13.0 * sc), Color("#334155"), maxf(1.2, 1.6 * sc))
			draw_rect(Rect2(sp_n.x - 2.2 * sc, sp_n.y - 16.5 * sc, 4.4 * sc, 5.2 * sc), Color("#0F172A"), true)
			draw_circle(sp_n + Vector2(0, -14.8 * sc), maxf(1.1, 1.4 * sc), Color("#22C55E") if phase_ns else Color("#EF4444"))

	# 3. 北京经典红白公交站亭与候车乘客
	if sc >= 0.58:
		for bs in [Vector2(5.48, 10.6), Vector2(13.48, 18.0), Vector2(21.48, 18.0), Vector2(18.0, 5.48)]:
			var bp: Vector2 = _iso_to_screen(_grid_to_iso(bs.x, bs.y))
			if bp.x < -40.0 or bp.x > size.x + 40.0 or bp.y < -40.0 or bp.y > size.y + 40.0:
				continue
			var sh_col: Color = Color("#0EA5E9") if u_stage >= 4 else Color("#DC2626")
			draw_line(bp + Vector2(-5.5 * sc, 0), bp + Vector2(-5.5 * sc, -9.5 * sc), Color("#475569"), maxf(1.1, 1.5 * sc))
			draw_line(bp + Vector2(5.5 * sc, -2.0 * sc), bp + Vector2(5.5 * sc, -11.5 * sc), Color("#475569"), maxf(1.1, 1.5 * sc))
			draw_line(bp + Vector2(-7.0 * sc, -9.5 * sc), bp + Vector2(7.0 * sc, -11.8 * sc), sh_col, maxf(2.2, 3.2 * sc))
			draw_line(bp + Vector2(-5.0 * sc, -5.0 * sc), bp + Vector2(5.0 * sc, -6.8 * sc), Color(0.88, 0.95, 1.0, 0.55), maxf(2.0, 2.8 * sc))
			_draw_pedestrian(bp + Vector2(-1.8 * sc, 1.0 * sc), Color("#1E3A5F"), 0.0)
			_draw_pedestrian(bp + Vector2(2.6 * sc, 0.2 * sc), Color("#B45309"), 0.0)


func _draw_pigeon_flocks() -> void:
	# 盘旋于中关村晴空的 2 群北京白鸽（柔和 V 字队形 + 地面微影）
	var sc: float = cam_zoom
	for fi in range(2):
		var fx: float = fmod(_anim_t * (22.0 + float(fi) * 7.0) + float(fi) * 620.0, size.x + 180.0) - 90.0
		var fy: float = 155.0 + float(fi) * 195.0 + sin(_anim_t * 0.9 + float(fi) * 2.0) * 24.0
		var flap: float = sin(_anim_t * 11.0 + float(fi) * 1.5) * 2.2 * sc
		for bi in range(4):
			var bx: float = fx - float(bi) * 9.5 * sc
			var by: float = fy + float(bi % 2) * 5.0 * sc - float(bi) * 1.8 * sc
			var bp: Vector2 = Vector2(bx, by)
			draw_line(bp + Vector2(-3.0 * sc, flap), bp, Color(1, 1, 1, 0.85), maxf(1.0, 1.3 * sc))
			draw_line(bp, bp + Vector2(3.0 * sc, flap), Color(1, 1, 1, 0.85), maxf(1.0, 1.3 * sc))
			draw_circle(bp + Vector2(10.0 * sc, 28.0 * sc), maxf(1.0, 1.5 * sc), Color(0.05, 0.10, 0.18, 0.10))


func _draw_vacant_plot(base_c: float, base_r: float, _lm: Dictionary, owned_site: Dictionary, is_open: bool, highlight: bool) -> void:
	# 2.5D 可拍购储备空地（四角落测绘界桩 + 围栏石基 + 立体「待拍/我方囤地」地产告示牌）
	var ctr: Vector2 = _iso_to_screen(_grid_to_iso(base_c, base_r))
	var fw: float = TILE_W * 1.70 * cam_zoom
	var fh: float = TILE_H * 1.70 * cam_zoom
	var owns_land: bool = not owned_site.is_empty()
	var fill_c: Color = Color("#DDF2D5") if owns_land else (Color("#E4EED4") if is_open else Color("#D9E2D2"))
	var rim_c: Color = ThemeFactory.COL_PRIMARY if highlight else (ThemeFactory.COL_GOLD if owns_land else (Color("#84CC16") if is_open else Color("#94A3B8")))
	_draw_iso_diamond(ctr, fw, fh, fill_c, rim_c)
	_draw_iso_diamond(ctr, fw * 0.82, fh * 0.82, fill_c.darkened(0.04), Color(rim_c.r, rim_c.g, rim_c.b, 0.45))

	# 4 根角落测绘界桩
	var sc: float = cam_zoom
	for corner in [Vector2(-0.62, -0.62), Vector2(0.62, -0.62), Vector2(0.62, 0.62), Vector2(-0.62, 0.62)]:
		var cp: Vector2 = _iso_to_screen(_grid_to_iso(base_c + corner.x, base_r + corner.y))
		draw_line(cp, cp + Vector2(0, -7.5 * sc), Color("#F8FAFC"), maxf(1.4, 2.0 * sc))
		draw_circle(cp + Vector2(0, -8.0 * sc), maxf(1.5, 2.1 * sc), rim_c)

	# 地块中央立体地产拍卖/私产告示牌
	var sp: Vector2 = _iso_to_screen(_grid_to_iso(base_c + 0.10, base_r + 0.12))
	draw_line(sp + Vector2(-5.5 * sc, 0), sp + Vector2(-5.5 * sc, -13.0 * sc), Color("#475569"), maxf(1.2, 1.8 * sc))
	draw_line(sp + Vector2(5.5 * sc, 0), sp + Vector2(5.5 * sc, -13.0 * sc), Color("#475569"), maxf(1.2, 1.8 * sc))
	var board_r: Rect2 = Rect2(sp.x - 13.0 * sc, sp.y - 22.0 * sc, 26.0 * sc, 11.5 * sc)
	var board_bg: Color = Color("#B45309") if owns_land else (Color("#166534") if is_open else Color("#475569"))
	draw_rect(board_r, board_bg, true)
	draw_rect(board_r, rim_c, false, maxf(1.0, 1.4 * sc))
	draw_line(board_r.position + Vector2(4.0 * sc, 4.0 * sc), board_r.position + Vector2(22.0 * sc, 4.0 * sc), Color("#FEF3C7"), maxf(1.2, 1.8 * sc))
	draw_line(board_r.position + Vector2(6.0 * sc, 8.0 * sc), board_r.position + Vector2(20.0 * sc, 8.0 * sc), Color("#D9F99D"), maxf(1.0, 1.4 * sc))


func _draw_iso_bicycle(p: Vector2, step_i: Vector2i, jacket_col: Color) -> void:
	var sc: float = cam_zoom
	var dir_scr: Vector2 = Vector2(float(step_i.x - step_i.y) * 0.5, float(step_i.x + step_i.y) * 0.25).normalized()
	var w1: Vector2 = p - dir_scr * (3.2 * sc)
	var w2: Vector2 = p + dir_scr * (3.2 * sc)
	draw_line(w1 + Vector2(1.0 * sc, 1.5 * sc), w2 + Vector2(1.0 * sc, 1.5 * sc), Color(0.05, 0.10, 0.18, 0.24), maxf(1.2, 1.8 * sc))
	draw_circle(w1, maxf(1.2, 1.6 * sc), Color("#1E293B"))
	draw_circle(w2, maxf(1.2, 1.6 * sc), Color("#1E293B"))
	draw_line(w1, w2 + Vector2(0, -1.8 * sc), Color("#14532D"), maxf(1.0, 1.3 * sc))
	# 骑车人上身与小头（经典 80 年代中关村单车通勤）
	var rider_base: Vector2 = p + Vector2(0, -2.5 * sc)
	draw_line(rider_base, rider_base + Vector2(0, -4.2 * sc), jacket_col, maxf(1.8, 2.5 * sc))
	draw_circle(rider_base + Vector2(0, -5.8 * sc), maxf(1.3, 1.7 * sc), Color("#FDE6C4"))


func _draw_pedestrian(p: Vector2, coat_col: Color, bob: float) -> void:
	var sc: float = cam_zoom
	var dy: float = -bob * 1.1 * sc
	draw_circle(p + Vector2(1.0 * sc, 1.0 * sc), maxf(1.3, 2.0 * sc), Color(0.06, 0.12, 0.20, 0.20))
	draw_line(p + Vector2(0, dy), p + Vector2(0, -4.6 * sc + dy), coat_col, maxf(1.7, 2.4 * sc))
	draw_circle(p + Vector2(0, -6.2 * sc + dy), maxf(1.2, 1.6 * sc), Color("#FDE6C4"))


func _draw_street_lamp(p: Vector2, is_modern: bool) -> void:
	var sc: float = cam_zoom
	var top_p: Vector2 = p + Vector2(0, -16.0 * sc)
	draw_line(p + Vector2(1.5 * sc, 0.5 * sc), p + Vector2(8.0 * sc, 3.5 * sc), Color(0.05, 0.10, 0.18, 0.16), maxf(1.0, 1.4 * sc))
	draw_line(p, top_p, Color("#475569"), maxf(1.2, 1.6 * sc))
	draw_line(top_p, top_p + Vector2(3.2 * sc, -0.8 * sc), Color("#64748B"), maxf(1.0, 1.3 * sc))
	var lamp_c: Color = Color("#E0F2FE") if is_modern else Color("#FEF3C7")
	draw_circle(top_p + Vector2(3.5 * sc, -0.8 * sc), maxf(1.6, 2.1 * sc), lamp_c)


func _urban_stage(yr: int) -> int:
	if yr < 1990:
		return 0
	if yr < 1998:
		return 1
	if yr < 2008:
		return 2
	if yr < 2018:
		return 3
	return 4


func _urban_stage_label(stage: int) -> String:
	match stage:
		0:
			return "风貌：1980s 电子一条街 · 砖房单车"
		1:
			return "风貌：1990s 海淀大开发 · 商厦林立"
		2:
			return "风貌：世纪之交 · 互联网浪潮"
		3:
			return "风貌：2010s 移动互联 · 地铁 4 号线通车"
		_:
			return "风貌：2020s AI 科创未来城 · 智慧中关村"


func _draw_mini_scaffold(gc: float, gr: float) -> void:
	# 城市街区有机生长前 1 年的迷你脚手架动工状态
	var h_sc: float = 11.0 * cam_zoom
	_draw_iso_box(gc, gr, 0.28, 0.26, 0.0, 2.2 * cam_zoom, Color("#CBD5E1"), Color("#94A3B8"), Color("#64748B"))
	_draw_iso_box(gc, gr, 0.22, 0.20, 2.2 * cam_zoom, h_sc, Color(0.95, 0.72, 0.22, 0.42), Color(0.85, 0.55, 0.12, 0.50), Color(0.72, 0.44, 0.08, 0.55), Color("#F59E0B"))


func _draw_elevated_metro(u_stage: int, bold_font: Font) -> void:
	# 2009+ 北京地铁 4 号线中关村北/东外环高架轻轨、玻璃拱顶高架站与动态 3 节编组列车
	var sc: float = cam_zoom
	var rail_z: float = 14.0 * sc
	var deck_c: Color = Color("#CBD5E1")
	var pier_c: Color = Color("#64748B")
	var line_c: Color = Color("#0EA5E9") if u_stage >= 4 else Color("#0D9488")

	# 东北外环高架桥段 1：r = 0.25, c = 5..29
	var n_a: Vector2 = _iso_to_screen(_grid_to_iso(5.0, 0.25)) + Vector2(0, -rail_z)
	var n_b: Vector2 = _iso_to_screen(_grid_to_iso(29.0, 0.25)) + Vector2(0, -rail_z)
	for pc in [6.0, 11.0, 16.0, 21.0, 26.0]:
		var pb_bot: Vector2 = _iso_to_screen(_grid_to_iso(pc, 0.25))
		draw_circle(pb_bot + Vector2(2.0 * sc, 1.5 * sc), 3.6 * sc, Color(0.05, 0.10, 0.18, 0.22))
		draw_line(pb_bot, pb_bot + Vector2(0, -rail_z), pier_c, maxf(1.8, 2.6 * sc))
	draw_line(n_a + Vector2(0, 3.0 * sc), n_b + Vector2(0, 3.0 * sc), Color(0.05, 0.11, 0.20, 0.18), maxf(3.0, 5.0 * sc))
	draw_line(n_a, n_b, deck_c, maxf(3.2, 5.2 * sc))
	draw_line(n_a + Vector2(0, -1.6 * sc), n_b + Vector2(0, -1.6 * sc), line_c, maxf(1.2, 1.8 * sc))

	# 玻璃拱顶高架站 1：中关村站 (14.2, 0.25)
	_draw_iso_box(14.2, 0.25, 1.35, 0.42, rail_z - 1.0 * sc, rail_z + 10.5 * sc, Color(0.38, 0.80, 0.96, 0.78), Color(0.14, 0.56, 0.78, 0.85), Color(0.08, 0.42, 0.62, 0.88), Color("#E0F2FE", 0.85))
	var st1_p: Vector2 = _iso_to_screen(_grid_to_iso(14.2, 0.25)) + Vector2(0, -rail_z - 14.0 * sc)
	if sc >= 0.48:
		var st1_s: String = "M4 中关村站"
		var st1_w: float = bold_font.get_string_size(st1_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var st1_r: Rect2 = Rect2(st1_p.x - st1_w * 0.5 - 6.0, st1_p.y - 12.0, st1_w + 12.0, 16.0)
		draw_rect(st1_r, Color("#0C4A6E", 0.90), true)
		draw_rect(st1_r, Color("#38BDF8"), false, 1.0)
		draw_string(bold_font, st1_r.position + Vector2(6.0, 11.5), st1_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#E0F2FE"))

	# 动态穿梭 3 节编组地铁列车（沿北线平稳往返）
	var train_u: float = 0.5 + 0.44 * sin(_anim_t * 0.26)
	var train_c: float = lerpf(6.5, 27.5, train_u)
	for car_idx in range(-1, 2):
		var seg_c: float = train_c + float(car_idx) * 0.92
		_draw_iso_box(seg_c, 0.25, 0.42, 0.16, rail_z + 1.0 * sc, rail_z + 6.5 * sc, Color("#F8FAFC"), line_c, line_c.darkened(0.22), Color("#0F172A", 0.35))

	# 东南外环高架桥段 2：c = 34.75, r = 5..29
	var e_a: Vector2 = _iso_to_screen(_grid_to_iso(34.75, 5.0)) + Vector2(0, -rail_z)
	var e_b: Vector2 = _iso_to_screen(_grid_to_iso(34.75, 29.0)) + Vector2(0, -rail_z)
	for pr in [6.0, 11.0, 16.0, 21.0, 26.0]:
		var pe_bot: Vector2 = _iso_to_screen(_grid_to_iso(34.75, pr))
		draw_circle(pe_bot + Vector2(2.0 * sc, 1.5 * sc), 3.6 * sc, Color(0.05, 0.10, 0.18, 0.22))
		draw_line(pe_bot, pe_bot + Vector2(0, -rail_z), pier_c, maxf(1.8, 2.6 * sc))
	draw_line(e_a + Vector2(0, 3.0 * sc), e_b + Vector2(0, 3.0 * sc), Color(0.05, 0.11, 0.20, 0.18), maxf(3.0, 5.0 * sc))
	draw_line(e_a, e_b, deck_c, maxf(3.2, 5.2 * sc))
	draw_line(e_a + Vector2(0, -1.6 * sc), e_b + Vector2(0, -1.6 * sc), line_c, maxf(1.2, 1.8 * sc))

	# 玻璃拱顶高架站 2：海淀黄庄站 (34.75, 17.0)
	_draw_iso_box(34.75, 17.0, 0.42, 1.35, rail_z - 1.0 * sc, rail_z + 10.5 * sc, Color(0.38, 0.80, 0.96, 0.78), Color(0.14, 0.56, 0.78, 0.85), Color(0.08, 0.42, 0.62, 0.88), Color("#E0F2FE", 0.85))
	var st2_p: Vector2 = _iso_to_screen(_grid_to_iso(34.75, 17.0)) + Vector2(0, -rail_z - 14.0 * sc)
	if sc >= 0.48:
		var st2_s: String = "M4 海淀黄庄"
		var st2_w: float = bold_font.get_string_size(st2_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var st2_r: Rect2 = Rect2(st2_p.x - st2_w * 0.5 - 6.0, st2_p.y - 12.0, st2_w + 12.0, 16.0)
		draw_rect(st2_r, Color("#0C4A6E", 0.90), true)
		draw_rect(st2_r, Color("#38BDF8"), false, 1.0)
		draw_string(bold_font, st2_r.position + Vector2(6.0, 11.5), st2_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#E0F2FE"))

	var train2_u: float = 0.5 + 0.44 * cos(_anim_t * 0.22 + 1.2)
	var train2_r: float = lerpf(6.5, 27.5, train2_u)
	for car_idx2 in range(-1, 2):
		var seg_r: float = train2_r + float(car_idx2) * 0.92
		_draw_iso_box(34.75, seg_r, 0.16, 0.42, rail_z + 1.0 * sc, rail_z + 6.5 * sc, Color("#F8FAFC"), line_c, line_c.darkened(0.22), Color("#0F172A", 0.35))


func _draw_context_block(gc: float, gr: float, bid: int, u_stage: int = 1) -> void:
	# 随五大时代演化的北京中关村街区建筑：
	# Stage 0 (80s): 1-2层红砖灰瓦平房小院 | Stage 1 (90s): 3-4层贴砖商住楼
	# Stage 2 (00s): 5-6层玻璃幕墙中高层 | Stage 3 (10s): 7-8层科创园大厦 | Stage 4 (20s): 9-11层流光AI塔楼
	var top_c: Color = Color("#EDF2F7")
	var r_c: Color = Color("#CBD5E1")
	var l_c: Color = Color("#9FB0C4")
	var roof_c: Color = Color("#64748B")
	var win_c: Color = Color("#5B7DA1")
	var awning_c: Color = Color(0, 0, 0, 0)
	var led_c: Color = Color(0, 0, 0, 0)

	if u_stage == 0:
		# 1984–1989 北京灰瓦/红砖低矮平房与院落
		top_c = Color("#D6CBB8")
		r_c = Color("#C4A98B") if bid == 64 else Color("#BFA895")
		l_c = Color("#A0866B") if bid == 64 else Color("#9C8674")
		roof_c = Color("#5C646E") if bid != 62 else Color("#9A4A36")
		win_c = Color("#4B5563")
	elif u_stage == 1:
		# 1990–1997 贴砖商住楼与高校砖红实验楼
		if bid == 62:
			top_c = Color("#E8EEF5")
			r_c = Color("#C9D6E3")
			l_c = Color("#A3B5C8")
			roof_c = Color("#B45309").lightened(0.14)
			win_c = Color("#3B6B9A")
		elif bid == 63:
			top_c = Color("#CBD5E1")
			r_c = Color("#94A3B8")
			l_c = Color("#6E7E94")
			roof_c = Color("#475569")
			win_c = Color("#334155")
		elif bid == 64:
			top_c = Color("#FBF3DE")
			r_c = Color("#E3D3B3")
			l_c = Color("#C4B08A")
			roof_c = Color("#C97B22")
			win_c = Color("#6D5D4B")
			awning_c = Color("#D97706")
	elif u_stage == 2:
		# 1998–2007 互联网时代蓝银玻璃幕墙写字楼
		top_c = Color("#E2EDF7")
		r_c = Color("#B9CEE3") if bid != 64 else Color("#E3D9C4")
		l_c = Color("#8EA8C4") if bid != 64 else Color("#BFAE91")
		roof_c = Color("#4B637E") if bid != 64 else Color("#9A6B2F")
		win_c = Color("#2B6CB0")
		if bid == 64:
			awning_c = Color("#2563EB")
	elif u_stage == 3:
		# 2008–2017 移动互联现代高新科技园大厦
		top_c = Color("#DCEAF8")
		r_c = Color("#8EB4D8") if bid != 63 else Color("#94A3B8")
		l_c = Color("#5F89B3") if bid != 63 else Color("#64748B")
		roof_c = Color("#2D4A6B")
		win_c = Color("#BAE6FD")
		led_c = Color("#38BDF8")
	else:
		# 2018–2026 AI 科创未来城流光幕墙塔楼
		top_c = Color("#E0F2FE")
		r_c = Color("#74A4D4") if bid != 64 else Color("#8FB8D8")
		l_c = Color("#4474A8") if bid != 64 else Color("#5A85AE")
		roof_c = Color("#1E3A5F")
		win_c = Color("#E0F2FE")
		led_c = ThemeFactory.COL_GOLD_LIGHT if bid == 64 else Color("#38BDF8")

	var stage_h_mult: float = 0.62 if u_stage == 0 else (1.02 if u_stage == 1 else (1.42 if u_stage == 2 else (1.82 if u_stage == 3 else 2.22)))
	var h1: float = (13.5 if bid == 63 else 17.5) * stage_h_mult * cam_zoom
	# 随楼高拉长的统一 30° 东南方向日光投影
	var c0: Vector2 = _iso_to_screen(_grid_to_iso(gc, gr))
	var sh_ext: float = h1 * 0.55
	draw_colored_polygon(PackedVector2Array([
		c0 + Vector2(-12.0 * cam_zoom, 2.0 * cam_zoom),
		c0 + Vector2(14.0 * cam_zoom, -2.0 * cam_zoom),
		c0 + Vector2(18.0 * cam_zoom + sh_ext, 4.0 * cam_zoom + sh_ext * 0.45),
		c0 + Vector2(0.0 + sh_ext * 0.7, 10.0 * cam_zoom + sh_ext * 0.35),
	]), Color(0.06, 0.12, 0.22, 0.16))

	_draw_iso_box(gc - 0.10, gr - 0.08, 0.30, 0.24, 0.0, h1, roof_c, r_c, l_c, Color(0.12, 0.18, 0.28, 0.22))
	# 立面窗格带（随楼层增高自动加密幕墙楼层数）
	if cam_zoom >= 0.52:
		var w_e1: Vector2 = _iso_to_screen(_grid_to_iso(gc + 0.20, gr - 0.30))
		var w_s1: Vector2 = _iso_to_screen(_grid_to_iso(gc + 0.20, gr + 0.16))
		var w_w1: Vector2 = _iso_to_screen(_grid_to_iso(gc - 0.38, gr + 0.16))
		var win_rows: int = 1 if u_stage == 0 else (2 if u_stage == 1 else (3 if u_stage == 2 else (4 if u_stage == 3 else 5)))
		for wi in range(1, win_rows + 1):
			var wf: float = float(wi) / float(win_rows + 1)
			var wy: float = -h1 * wf
			draw_line(w_e1.lerp(w_s1, 0.14) + Vector2(0, wy), w_e1.lerp(w_s1, 0.86) + Vector2(0, wy), Color(win_c.r, win_c.g, win_c.b, 0.78), maxf(1.0, 1.8 * cam_zoom))
			draw_line(w_w1.lerp(w_s1, 0.14) + Vector2(0, wy), w_w1.lerp(w_s1, 0.86) + Vector2(0, wy), Color(win_c.r, win_c.g, win_c.b, 0.58), maxf(1.0, 1.8 * cam_zoom))
		if awning_c.a > 0.01:
			draw_line(w_e1.lerp(w_s1, 0.10) + Vector2(0, -4.2 * cam_zoom), w_e1.lerp(w_s1, 0.90) + Vector2(0, -4.2 * cam_zoom), awning_c, maxf(1.4, 2.4 * cam_zoom))
		if led_c.a > 0.01:
			var top_e: Vector2 = w_e1 + Vector2(0, -h1)
			var top_s: Vector2 = w_s1 + Vector2(0, -h1)
			var top_w: Vector2 = w_w1 + Vector2(0, -h1)
			draw_line(top_e, top_s, Color(led_c.r, led_c.g, led_c.b, 0.82), maxf(1.1, 1.6 * cam_zoom))
			draw_line(top_w, top_s, Color(led_c.r, led_c.g, led_c.b, 0.65), maxf(1.1, 1.6 * cam_zoom))

	# 附楼与屋顶设施（按确定性形态区分：80s 四合院朱红院门/筒子楼 | 90s 水箱雨棚 | 2020s 太阳能板/绿植屋顶/停机坪）
	var variant: int = absi(int(round(gc * 7.0 + gr * 13.0))) % 3
	if u_stage == 0 and variant == 0:
		# 1980s 北京灰砖四合院围墙与朱红院门
		_draw_iso_box(gc + 0.18, gr + 0.16, 0.24, 0.22, 0.0, 4.4 * cam_zoom, Color("#94A3B8"), Color("#CBD5E1"), Color("#9CA3AF"), Color("#475569", 0.45))
		var gate_c: Vector2 = _iso_to_screen(_grid_to_iso(gc + 0.36, gr + 0.16)) + Vector2(0, -2.0 * cam_zoom)
		draw_rect(Rect2(gate_c.x - 2.2 * cam_zoom, gate_c.y - 2.6 * cam_zoom, 4.4 * cam_zoom, 4.6 * cam_zoom), Color("#B91C1C"), true)
	else:
		_draw_iso_box(gc + 0.16, gr + 0.15, 0.22, 0.22, 0.0, h1 * (0.82 if variant == 1 else 0.64), top_c, r_c.darkened(0.06), l_c.darkened(0.06), Color(0.12, 0.18, 0.28, 0.18))
	if u_stage == 1 and variant == 1:
		# 90年代屋顶银色水箱
		_draw_iso_box(gc - 0.10, gr - 0.08, 0.08, 0.08, h1, h1 + 3.4 * cam_zoom, Color("#E2E8F0"), Color("#CBD5E1"), Color("#94A3B8"))
	elif u_stage >= 4:
		if variant == 1:
			# 2020s 屋顶深蓝光伏太阳能板阵列
			_draw_iso_box(gc - 0.10, gr - 0.08, 0.18, 0.14, h1, h1 + 1.6 * cam_zoom, Color("#1D4ED8"), Color("#1E40AF"), Color("#1E3A8A"), Color("#93C5FD", 0.7))
		elif variant == 2 and bid in [61, 62]:
			# 2020s 高端科创楼顶停机坪 H 标识
			var hp_c: Vector2 = _iso_to_screen(_grid_to_iso(gc - 0.10, gr - 0.08)) + Vector2(0, -h1)
			draw_circle(hp_c, 4.6 * cam_zoom, Color("#334155"))
			draw_arc(hp_c, 3.8 * cam_zoom, 0.0, TAU, 16, Color("#FDE047"), maxf(1.0, 1.3 * cam_zoom), true)
			draw_line(hp_c + Vector2(-1.4 * cam_zoom, -1.8 * cam_zoom), hp_c + Vector2(-1.4 * cam_zoom, 1.8 * cam_zoom), Color("#FDE047"), maxf(1.0, 1.2 * cam_zoom))
			draw_line(hp_c + Vector2(1.4 * cam_zoom, -1.8 * cam_zoom), hp_c + Vector2(1.4 * cam_zoom, 1.8 * cam_zoom), Color("#FDE047"), maxf(1.0, 1.2 * cam_zoom))
			draw_line(hp_c + Vector2(-1.4 * cam_zoom, 0), hp_c + Vector2(1.4 * cam_zoom, 0), Color("#FDE047"), maxf(1.0, 1.2 * cam_zoom))
		else:
			_draw_iso_box(gc - 0.12, gr - 0.08, 0.10, 0.09, h1, h1 + 2.8 * cam_zoom, Color("#38BDF8"), Color("#0284C7"), Color("#0369A1"))
	elif u_stage >= 2:
		_draw_iso_box(gc - 0.12, gr - 0.08, 0.09, 0.08, h1, h1 + 2.8 * cam_zoom, Color("#E2E8F0"), Color("#CBD5E1"), Color("#94A3B8"))


func _draw_construction_site(base_c: float, base_r: float, highlight: bool) -> void:
	# 未竣工未来地标：2.5D 真实规划施工工地（安全围挡 + 地基 + 堆料蓝篷布 + 旋转黄色塔吊 + 闪烁红航标）
	var ctr: Vector2 = _iso_to_screen(_grid_to_iso(base_c, base_r))
	var fw: float = TILE_W * 1.66 * cam_zoom
	var fh: float = TILE_H * 1.66 * cam_zoom
	var border_c: Color = ThemeFactory.COL_PRIMARY if highlight else Color("#D97706")
	_draw_iso_diamond(ctr, fw, fh, Color("#EFE9DC"), border_c)
	_draw_iso_diamond(ctr, fw * 0.84, fh * 0.84, Color("#DDD4C3"), Color("#B9B0A0"))
	# 混凝土基座 + 工地蓝篷布建材堆
	_draw_iso_box(base_c, base_r, 0.56, 0.56, 0.0, 4.5 * cam_zoom, Color("#CBD5E1"), Color("#94A3B8"), Color("#64748B"))
	_draw_iso_box(base_c + 0.26, base_r + 0.24, 0.18, 0.14, 4.5 * cam_zoom, 8.2 * cam_zoom, Color("#3B82F6"), Color("#2563EB"), Color("#1D4ED8"))
	# 黄色迷你施工塔吊（立柱 + 缓慢旋转摆动的吊臂 + 配重 + 吊钩 + 红色防撞闪烁灯）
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
	var hook_top: Vector2 = mast_t.lerp(jib_f, 0.72)
	draw_line(hook_top, hook_top + Vector2(0.0, 14.0 * cam_zoom), Color("#475569"), maxf(1.0, 1.2 * cam_zoom))
	draw_rect(Rect2(jib_b - Vector2(4.0, 2.5) * cam_zoom, Vector2(7.0, 5.0) * cam_zoom), Color("#475569"), true)
	# 塔尖闪烁红航标灯
	var blink: float = 0.45 + 0.55 * sin(_anim_t * 4.0 + base_c)
	var apex: Vector2 = mast_t + Vector2(0.0, -5.5 * cam_zoom)
	draw_circle(apex, 3.2 * cam_zoom, Color(0.94, 0.27, 0.27, 0.35 * blink))
	draw_circle(apex, 1.5 * cam_zoom, Color(1.0, 0.35, 0.35, 0.95 * blink))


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


func _draw_iso_diamond(c: Vector2, w: float, h: float, fill: Color, stroke: Color) -> void:
	var p0: Vector2 = Vector2(c.x, c.y - h * 0.5)
	var p1: Vector2 = Vector2(c.x + w * 0.5, c.y)
	var p2: Vector2 = Vector2(c.x, c.y + h * 0.5)
	var p3: Vector2 = Vector2(c.x - w * 0.5, c.y)
	_diamond_pts[0] = p0
	_diamond_pts[1] = p1
	_diamond_pts[2] = p2
	_diamond_pts[3] = p3
	draw_colored_polygon(_diamond_pts, fill)
	if stroke.a > 0.005:
		_diamond_ring[0] = p0
		_diamond_ring[1] = p1
		_diamond_ring[2] = p2
		_diamond_ring[3] = p3
		_diamond_ring[4] = p0
		draw_polyline(_diamond_ring, stroke, 1.0)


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
