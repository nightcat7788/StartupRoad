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
var _layer_sky: CityMapLayer = null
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
# 地标命中矩形：存「静态建筑层局部坐标」（静态层不随相机平移重绘，屏幕坐标会陈旧）
var _landmark_rects: Dictionary = {}
# 静态建筑层产出的地标铭牌队列（锚点同样是静态建筑层局部坐标），由动态顶层每帧绘制
var _building_label_queue: Array = []
# 静态建筑层产出的发光点队列（楼顶 LED / 霓虹条锚点），由动态顶层每帧绘制
var _building_glow_queue: Array = []
# 静态建筑层产出的路灯灯头队列（层本地坐标 + 是否现代灯），由动态顶层按夜间强度画光晕
var _street_lamp_queue: Array = []
# 父层帧号：静态层用它记录重绘发生在哪一帧（验证两层错帧重烘）
var _frame_index: int = 0
# 建筑层重烘延后一帧的标志：月份/时代推进时地面层与建筑层不同帧重烘
var _buildings_rebake_pending: bool = false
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
var active_filter: String = "all"
var _filter_buttons: Dictionary = {}
var _static_bldg_cells: Array = []
var _last_focus_grid: Vector2 = Vector2(11.6, 12.2)
var _redraw_accum: float = 0.0
var _diamond_pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _diamond_ring: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pill_style_normal = ThemeFactory.make_box(Color("#FCF9F2"), ThemeFactory.COL_BORDER, 7, 1, 9, 3, 4)
	_pill_style_muted = ThemeFactory.make_box(Color(0.067, 0.114, 0.200, 0.78), Color(0.79, 0.59, 0.23, 0.42), 7, 1, 8, 3, 3)
	_pill_style_hover = ThemeFactory.make_box(ThemeFactory.COL_BRAND_NAVY, ThemeFactory.COL_BRAND_GOLD_HI, 7, 2, 10, 4, 7)
	_pill_style_owned = ThemeFactory.make_box(Color("#2D210B"), ThemeFactory.COL_GOLD, 7, 2, 9, 3, 5)
	_pill_style_gold = ThemeFactory.make_box(ThemeFactory.COL_BRAND_NAVY, ThemeFactory.COL_BRAND_GOLD_HI, 7, 2, 9, 3, 6)
	_pill_style_rival = ThemeFactory.make_box(Color("#3D1412"), ThemeFactory.COL_BRAND_CINNABAR, 7, 1, 9, 3, 4)
	_pill_style_vacant = ThemeFactory.make_box(Color("#F2EBDD"), Color("#8E6A2A"), 7, 1, 8, 3, 3)
	_district_pill_style = ThemeFactory.make_box(Color(0.95, 0.92, 0.85, 0.78), Color(0.56, 0.42, 0.16, 0.45), 7, 1, 0, 0)
	var hsb: StyleBoxFlat = ThemeFactory.make_box(Color("#FCF9F2"), ThemeFactory.COL_GOLD, 10, 1, 14, 12, 10)
	hsb.border_width_top = 3
	hsb.shadow_color = Color(0.06, 0.10, 0.20, 0.26)
	_hover_card_style = hsb
	_floater_box = ThemeFactory.make_box(Color("#FCF9F2"), ThemeFactory.COL_GOLD, 8, 1, 0, 0, 5)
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
	# 入树顺序 = 绘制顺序：天空 → 静态地面 → 动态车辆 → 静态建筑 → 动态顶层。
	# 父层 _draw_all() 已搬空：父节点先画自己再画子节点，留在父层的内容会被后画的子层盖住。
	_layer_sky = CityMapLayer.new(CityMapLayer.KIND_SKY, self)
	_layer_ground = CityMapLayer.new(CityMapLayer.KIND_GROUND, self)
	_layer_agents = CityMapLayer.new(CityMapLayer.KIND_AGENTS, self)
	_layer_buildings = CityMapLayer.new(CityMapLayer.KIND_BUILDINGS, self)
	_layer_top = CityMapLayer.new(CityMapLayer.KIND_TOP, self)
	add_child(_layer_sky)
	add_child(_layer_ground)
	add_child(_layer_agents)
	add_child(_layer_buildings)
	add_child(_layer_top)
	_build_map_controls()


func _build_map_controls() -> void:
	# 右侧竖排紧凑图标缩放栏（+ / − / ⌂回总部 / ⤢全景），彻底解放底栏视野
	_ctrl_bar = PanelContainer.new()
	_ctrl_bar.anchor_left = 1.0
	_ctrl_bar.anchor_right = 1.0
	_ctrl_bar.anchor_top = 1.0
	_ctrl_bar.anchor_bottom = 1.0
	_ctrl_bar.offset_left = -58
	_ctrl_bar.offset_right = -14
	_ctrl_bar.offset_top = -242
	_ctrl_bar.offset_bottom = -82
	_ctrl_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_GOLD_BORDER, 11, 1, 5, 5, 10))
	add_child(_ctrl_bar)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_ctrl_bar.add_child(vb)

	var zspecs: Array = [
		{"txt": "+", "tip": "放大地图视角", "cb": Callable(self, "_on_zoom_in_pressed")},
		{"txt": "−", "tip": "缩小地图视角", "cb": Callable(self, "_on_zoom_out_pressed")},
		{"txt": "⌂", "tip": "居中定位我方总部", "cb": Callable(self, "_on_center_hq_pressed")},
		{"txt": "⤢", "tip": "俯瞰中关村全景", "cb": Callable(self, "_on_overview_pressed")},
	]
	for zs in zspecs:
		var zb: Button = Button.new()
		zb.text = String(zs["txt"])
		zb.tooltip_text = String(zs["tip"])
		zb.custom_minimum_size = Vector2(34, 34)
		zb.add_theme_font_size_override("font_size", 16)
		zb.add_theme_font_override("font", ThemeFactory.get_bold_font())
		ThemeFactory.style_hud_button(zb, ThemeFactory.COL_GOLD, 8, 4, 2)
		UiWidgets.attach_button_juice(zb)
		zb.pressed.connect(zs["cb"])
		vb.add_child(zb)

	# 左下品牌化可点击「地标筛选图例」（兼具图例说明 + 一键高亮筛选我方/友商/待拍）
	var leg_bar: PanelContainer = PanelContainer.new()
	leg_bar.anchor_left = 0.0
	leg_bar.anchor_top = 1.0
	leg_bar.anchor_bottom = 1.0
	leg_bar.offset_left = 14
	leg_bar.offset_top = -124
	leg_bar.offset_bottom = -84
	leg_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_GOLD_BORDER, 11, 1, 8, 5, 10))
	add_child(leg_bar)
	var lhb: HBoxContainer = HBoxContainer.new()
	lhb.add_theme_constant_override("separation", 5)
	lhb.alignment = BoxContainer.ALIGNMENT_CENTER
	leg_bar.add_child(lhb)
	_filter_buttons.clear()
	for item in [
		{"k": "all", "t": "全部", "c": Color("#F6EEDC"), "tip": "显示中关村全部地标"},
		{"k": "own", "t": "● 我方", "c": ThemeFactory.COL_BRAND_GOLD_HI, "tip": "筛选高亮我方在租与自有产权据点"},
		{"k": "vacant", "t": "◇ 待拍", "c": Color("#E8DCC4"), "tip": "筛选高亮可拍购储备空地"},
		{"k": "rival", "t": "● 友商", "c": Color("#E06D60"), "tip": "筛选高亮中关村友商驻扎大楼"},
	]:
		var fb: Button = Button.new()
		fb.text = String(item["t"])
		fb.tooltip_text = String(item["tip"])
		fb.custom_minimum_size = Vector2(0, 26)
		fb.add_theme_font_size_override("font_size", 11)
		fb.add_theme_font_override("font", ThemeFactory.get_bold_font())
		var fkey: String = String(item["k"])
		var fcol: Color = item["c"]
		fb.pressed.connect(func() -> void: _set_map_filter(fkey))
		lhb.add_child(fb)
		_filter_buttons[fkey] = {"btn": fb, "col": fcol}
	_sync_filter_buttons()


func set_controls_visible(on: bool) -> void:
	if _ctrl_bar != null:
		_ctrl_bar.visible = on


func _on_zoom_in_pressed() -> void:
	_zoom_at(size * 0.5, 1.18)


func _on_zoom_out_pressed() -> void:
	_zoom_at(size * 0.5, 0.85)


func _on_center_hq_pressed() -> void:
	center_on_player_hq(true)


func _on_overview_pressed() -> void:
	cam_zoom = 0.56
	focus_on_grid(17.5, 17.5, true)


func _set_map_filter(fkey: String) -> void:
	active_filter = "all" if (active_filter == fkey and fkey != "all") else fkey
	_sync_filter_buttons()
	if _layer_buildings != null:
		_layer_buildings.queue_redraw()
	if _layer_top != null:
		_layer_top.queue_redraw()
	queue_redraw()


func _sync_filter_buttons() -> void:
	for fk in _filter_buttons.keys():
		var rec: Dictionary = _filter_buttons[fk]
		var b: Button = rec["btn"]
		var col: Color = rec["col"]
		var is_on: bool = (String(fk) == active_filter)
		if is_on:
			var sb: StyleBoxFlat = ThemeFactory.make_box(Color("#243656"), ThemeFactory.COL_GOLD, 7, 1, 8, 3, 0)
			sb.border_width_bottom = 2
			b.add_theme_stylebox_override("normal", sb)
			b.add_theme_stylebox_override("hover", sb)
			b.add_theme_color_override("font_color", col)
		else:
			b.add_theme_stylebox_override("normal", ThemeFactory.make_box(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.12), 7, 1, 8, 3, 0))
			b.add_theme_stylebox_override("hover", ThemeFactory.make_box(Color(1, 1, 1, 0.12), ThemeFactory.COL_HUD_GOLD_BORDER, 7, 1, 8, 3, 0))
			b.add_theme_color_override("font_color", Color(col.r, col.g, col.b, 0.78))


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
			var nxt2_cell: Vector2i = _pick_next_road_cell(start_cell, next_cell)
			var step0: Vector2i = next_cell - start_cell
			var spd0: float = 0.92 + float(i % 4) * 0.15
			_cars.append({
				"prev": start_cell - step0,
				"cur": start_cell,
				"nxt": next_cell,
				"nxt2": nxt2_cell,
				"t": fmod(float(i) * 0.27, 0.9),
				"spd": spd0,
				"v": spd0,
				"angle": atan2(float(step0.y), float(step0.x)),
				"braking": false,
				"lane_off": 0.16,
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
			var b_next: Vector2i = bnbs[(bi + 1) % bnbs.size()]
			var b_nxt2: Vector2i = _pick_next_road_cell(b_start, b_next)
			var b_step0: Vector2i = b_next - b_start
			var b_spd0: float = 0.42 + float(bi % 3) * 0.08
			_bikes.append({
				"prev": b_start - b_step0,
				"cur": b_start,
				"nxt": b_next,
				"nxt2": b_nxt2,
				"t": fmod(float(bi) * 0.37, 0.92),
				"spd": b_spd0,
				"v": b_spd0,
				"angle": atan2(float(b_step0.y), float(b_step0.x)),
				"braking": false,
				"lane_off": 0.35,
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
	_update_era_stage_label()
	_frame_index += 1
	# 分层重绘策略：静态地面层与静态建筑层只在缓存键变化时重绘（平移相机不触发），
	# 天空层 / 动态车辆层 / 动态顶层每帧重绘（昼夜 / 时代 / 车辆 / 铭牌都在动）。
	_poll_static_layer_redraws()
	if _layer_sky != null:
		_layer_sky.queue_redraw()
	if _layer_agents != null:
		_layer_agents.queue_redraw()
	if _layer_top != null:
		_layer_top.queue_redraw()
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


func _poll_static_layer_redraws() -> void:
	# 静态层重烘调度。
	#
	# 两层静态重烘必须错帧：月份或时代推进时，地面层与建筑层的缓存键会同帧失效，
	# 同帧重烘单帧 ≈ 52ms(地面) + 24ms(建筑) + 11ms(稳态) ≈ 88ms，超 16.7ms 帧预算 5 倍。
	# 因此建筑层检测到键变化后只记「待重烘」，下一帧才真正请求重绘。
	# 平移相机既不进缓存键也不进内容纪元 → 仍然零重绘。
	if _layer_ground != null:
		_layer_ground.request_redraw_if_key_changed()
	if _layer_buildings != null:
		if _buildings_rebake_pending:
			_layer_buildings.request_redraw_if_key_changed()
			_buildings_rebake_pending = false
		elif not _layer_buildings.call("is_cache_fresh"):
			_buildings_rebake_pending = true


func get_day_phase() -> float:
	return fposmod(_anim_t / GameFeelConfig.DAY_CYCLE_SEC, 1.0)


func get_night_intensity() -> float:
	return 0.5 - 0.5 * cos(get_day_phase() * TAU)


func _pick_next_road_cell(prev_cell: Vector2i, cur_cell: Vector2i) -> Vector2i:
	var nbs: Array = _road_adj.get(cur_cell, [])
	if nbs.is_empty():
		return prev_cell
	var forward: Array = []
	for nb in nbs:
		if (nb as Vector2i) != prev_cell:
			forward.append(nb)
	if forward.is_empty():
		return prev_cell
	var straight_cell: Vector2i = cur_cell + (cur_cell - prev_cell)
	if forward.has(straight_cell) and (forward.size() == 1 or _car_rng.randf() < 0.72):
		return straight_cell
	return forward[_car_rng.randi_range(0, forward.size() - 1)]


func sample_road_agent_pose(agent: Dictionary, lane_off: float = -1.0) -> Dictionary:
	var cur_c: Vector2i = agent["cur"]
	var nxt_c: Vector2i = agent["nxt"]
	var d1_i: Vector2i = nxt_c - cur_c
	if d1_i == Vector2i.ZERO:
		return {"pos": Vector2(float(cur_c.x), float(cur_c.y)), "dir": Vector2(1.0, 0.0)}
	var off: float = lane_off if lane_off >= 0.0 else float(agent.get("lane_off", 0.16))
	var d1: Vector2 = Vector2(float(d1_i.x), float(d1_i.y))
	var r1: Vector2 = Vector2(-d1.y, d1.x)
	var t: float = clampf(float(agent.get("t", 0.0)), 0.0, 1.0)
	var r_inset: float = clampf(maxf(GameFeelConfig.VEH_CORNER_INSET, off + 0.04), 0.12, 0.44)

	# 即将进入 90° 弯道：二次贝塞尔前半段（完全落在路口格 nxt_c 内，半径 <= 路面半宽）
	if t > 1.0 - r_inset:
		var nxt2_c: Vector2i = agent.get("nxt2", nxt_c + d1_i)
		var d2_i: Vector2i = nxt2_c - nxt_c
		if d2_i != Vector2i.ZERO and (d1_i.x * d2_i.x + d1_i.y * d2_i.y == 0):
			var d2: Vector2 = Vector2(float(d2_i.x), float(d2_i.y))
			var r2: Vector2 = Vector2(-d2.y, d2.x)
			var corner: Vector2 = Vector2(float(nxt_c.x), float(nxt_c.y))
			var p0: Vector2 = corner - d1 * r_inset + r1 * off
			var p1: Vector2 = corner + (r1 + r2) * off
			var p2: Vector2 = corner + d2 * r_inset + r2 * off
			var u: float = (t - (1.0 - r_inset)) / (2.0 * r_inset)
			var om: float = 1.0 - u
			var pos: Vector2 = om * om * p0 + 2.0 * om * u * p1 + u * u * p2
			var tang: Vector2 = 2.0 * om * (p1 - p0) + 2.0 * u * (p2 - p1)
			return {"pos": pos, "dir": tang.normalized() if tang.length_squared() > 1e-6 else d1}

	# 正在驶出 90° 弯道：二次贝塞尔后半段（与前半段在 u=0.5 处 C1 连续，完全落在 cur_c 内）
	if t < r_inset:
		var prev_c: Vector2i = agent.get("prev", cur_c - d1_i)
		var d0_i: Vector2i = cur_c - prev_c
		if d0_i != Vector2i.ZERO and (d0_i.x * d1_i.x + d0_i.y * d1_i.y == 0):
			var d0: Vector2 = Vector2(float(d0_i.x), float(d0_i.y))
			var r0: Vector2 = Vector2(-d0.y, d0.x)
			var corner_in: Vector2 = Vector2(float(cur_c.x), float(cur_c.y))
			var p0_in: Vector2 = corner_in - d0 * r_inset + r0 * off
			var p1_in: Vector2 = corner_in + (r0 + r1) * off
			var p2_in: Vector2 = corner_in + d1 * r_inset + r1 * off
			var u_in: float = 0.5 + t / (2.0 * r_inset)
			var om_in: float = 1.0 - u_in
			var pos_in: Vector2 = om_in * om_in * p0_in + 2.0 * om_in * u_in * p1_in + u_in * u_in * p2_in
			var tang_in: Vector2 = 2.0 * om_in * (p1_in - p0_in) + 2.0 * u_in * (p2_in - p1_in)
			return {"pos": pos_in, "dir": tang_in.normalized() if tang_in.length_squared() > 1e-6 else d1}

	var lin_pos: Vector2 = Vector2(lerpf(float(cur_c.x), float(nxt_c.x), t), lerpf(float(cur_c.y), float(nxt_c.y), t)) + r1 * off
	return {"pos": lin_pos, "dir": d1}


func _step_road_agent(agent: Dictionary, delta: float) -> void:
	if delta <= 0.0:
		return
	var cur_c: Vector2i = agent["cur"]
	var nxt_c: Vector2i = agent["nxt"]
	if not agent.has("nxt2"):
		agent["nxt2"] = _pick_next_road_cell(cur_c, nxt_c)
	if not agent.has("prev"):
		agent["prev"] = cur_c - (nxt_c - cur_c)
	var prev_c: Vector2i = agent["prev"]
	var nxt2_c: Vector2i = agent["nxt2"]
	var d0_i: Vector2i = cur_c - prev_c
	var d1_i: Vector2i = nxt_c - cur_c
	var d2_i: Vector2i = nxt2_c - nxt_c
	var t_cur: float = float(agent.get("t", 0.0))
	var lane_off: float = float(agent.get("lane_off", 0.16))
	var r_inset: float = clampf(maxf(GameFeelConfig.VEH_CORNER_INSET, lane_off + 0.04), 0.12, 0.44)
	var turn_ahead: bool = (d1_i != Vector2i.ZERO) and (d2_i != Vector2i.ZERO) and (d1_i != d2_i)
	var exiting_turn: bool = (d0_i != Vector2i.ZERO) and (d1_i != Vector2i.ZERO) and (d0_i != d1_i) and (t_cur < r_inset)
	var should_slow: bool = (turn_ahead and t_cur >= 0.35) or exiting_turn

	var spd: float = float(agent.get("spd", 1.0))
	var v_prev: float = float(agent.get("v", spd))
	var target_v: float = spd * GameFeelConfig.VEH_TURN_SLOWDOWN if should_slow else spd
	var v_now: float = v_prev
	if v_now > target_v:
		v_now = maxf(target_v, v_now - GameFeelConfig.VEH_DECEL_RATE * delta)
	elif v_now < target_v:
		v_now = minf(target_v, v_now + GameFeelConfig.VEH_ACCEL_RATE * delta)
	agent["v"] = v_now
	var decel_rate: float = (v_prev - v_now) / delta
	agent["braking"] = decel_rate >= GameFeelConfig.VEH_BRAKE_DECEL_THRESHOLD

	var t_next: float = t_cur + v_now * delta
	while t_next >= 1.0:
		t_next -= 1.0
		var old_cur: Vector2i = agent["cur"]
		var old_nxt: Vector2i = agent["nxt"]
		var old_nxt2: Vector2i = agent["nxt2"]
		var nbs: Array = _road_adj.get(old_nxt, [])
		if nbs.is_empty():
			break
		var next_nxt2: Vector2i = _pick_next_road_cell(old_nxt, old_nxt2)
		agent["prev"] = old_cur
		agent["cur"] = old_nxt
		agent["nxt"] = old_nxt2
		agent["nxt2"] = next_nxt2
	agent["t"] = t_next

	var pose: Dictionary = sample_road_agent_pose(agent, lane_off)
	var dir: Vector2 = pose["dir"]
	var target_ang: float = atan2(dir.y, dir.x)
	var cur_ang: float = float(agent.get("angle", target_ang))
	var ang_diff: float = wrapf(target_ang - cur_ang, -PI, PI)
	var max_ang_step: float = GameFeelConfig.VEH_MAX_ANGULAR_SPEED * delta
	agent["angle"] = wrapf(cur_ang + clampf(ang_diff, -max_ang_step, max_ang_step), -PI, PI)


func _grid_to_iso(col: float, row: float) -> Vector2:
	return Vector2((col - row) * (TILE_W * 0.5), (col + row) * (TILE_H * 0.5))


func _iso_to_screen(p: Vector2) -> Vector2:
	return cam_offset + p * cam_zoom


func _sync_layer_transforms() -> void:
	# 静态层用「图层只承担平移、缩放烘焙进绘制常量」的方式绘制：
	# 平移缩放由子 Control 的 transform 承担 → 相机平移不需要重绘静态地面层；
	# 而缩放被烘焙进绘制常量后，若把缩放交给图层 scale，Godot 对被缩放 CanvasItem 的
	# 抗锯齿覆盖率与未缩放时并不一致（1px 描边会整像素错位），画面会与拆分前走样。
	for layer in [_layer_ground, _layer_buildings]:
		if layer != null:
			layer.position = cam_offset
			layer.scale = Vector2.ONE
			# 静态层的有效剔除矩形必须覆盖全部内容：
			# Godot 用 CanvasItem 的有效矩形做视口剔除，size=(0,0) 的图层矩形会退化成
			# 「图层原点一个点」，相机偏移为负时那个点在视口外 → 整张静态地图被剔除掉
			# （Task 4 评审 Critical）。这里随相机同步一起刷新覆盖内容的矩形。
			layer.call("refresh_cull_rect")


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
	# 地标命中矩形存的是「静态建筑层局部坐标」，这里先换算回屏幕坐标再比对
	var lp: Vector2 = pos - _layer_local_origin()
	var best_id: int = -1
	for lid in _landmark_rects.keys():
		if (_landmark_rects[lid] as Rect2).has_point(lp):
			best_id = int(lid)
	return best_id


func _layer_local_origin() -> Vector2:
	# 静态建筑层用「图层 position 承担相机平移」：图层局部坐标原点 = 图层 position。
	# 未入树（CityMapView.new() 不挂树）时退回 cam_offset。
	if _layer_buildings != null:
		return _layer_buildings.position
	return cam_offset


func _landmark_state_signature() -> String:
	# 静态建筑层的缓存键成分：每座地标「建筑本体长什么样」的状态。
	# 覆盖的分支与 _draw_buildings_pass2 里的绘制分支一一对应：
	#   竣工与否（施工工地 vs 成品楼）/ 是否待拍空地（空地围栏 vs 自建楼）/
	#   入驻方式（自有产权 vs 租入，影响配色）/ 入驻角色（影响贴图）/ 友商驻扎。
	# 昼夜与月份不进签名：它们由「内容纪元」通道负责，不污染缓存键。
	if data == null or state == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for lm in data.landmarks:
		var lid: int = int(lm["id"])
		var site: Dictionary = EstateSim.get_site_by_landmark(state, lid)
		var rival: int = 1 if not RivalAiSim.get_rival_site(state, lid).is_empty() else 0
		parts.append("%d:%d:%d:%s:%s:%d" % [
			lid,
			1 if EstateSim.is_landmark_open(lm, state.year) else 0,
			1 if EstateSim.is_vacant_plot(lm) else 0,
			String(site.get("mode", "")),
			String(site.get("role", "")),
			rival,
		])
	return "|".join(parts)


func _draw() -> void:
	var t0: int = Time.get_ticks_usec()
	parent_draw_count += 1
	_draw_all()
	parent_draw_usec += Time.get_ticks_usec() - t0


func _draw_all() -> void:
	pass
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


func _update_era_stage_label() -> void:
	# 时代风貌微胶囊：拆分前写在父层 _draw_all() 的天空段里，父层搬空后改由 _process 驱动
	if _era_stage_lbl == null:
		return
	var st: GameState = state
	var yr_cur: int = int(st.year) if st != null else 1984
	var u_stage: int = _urban_stage(yr_cur)
	if u_stage != _last_era_stage:
		_last_era_stage = u_stage
		_era_stage_lbl.text = _urban_stage_label(u_stage)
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