class_name CityMapLayer
extends Control

# 城市地图的绘制分层节点。kind 决定它属于静态层（只在缓存键变化时重绘）还是动态层（每帧重绘）。
#
# 绘制顺序（= 入树顺序）：父层(空) → 天空 → 静态地面 → 动态车辆 → 静态建筑 → 动态顶层。
# 父节点先画自己、再画子节点，所以父层必须保持为空：任何仍留在父层的内容都会被排在它之后的
# 子层盖住。Task 2 结束时的画面顺序 = 天空 → 地面 → 其余全部内容（与拆分前的基线画面一致）。
#
# 坐标约定：
#   · 天空层（KIND_SKY）：屏幕坐标，不挂 transform。
#   · 静态地面层（KIND_GROUND）：世界坐标，图层自身的 position/scale 承担相机平移与缩放。
#   · 动态顶层（KIND_TOP）：屏幕坐标（与拆分前的父层坐标系一致）。

const KIND_GROUND: int = 0
const KIND_BUILDINGS: int = 1
const KIND_AGENTS: int = 2
const KIND_TOP: int = 3
const KIND_SKY: int = 4

const TILE_W: float = 58.0
const TILE_H: float = 30.0

var kind: int = KIND_GROUND
var owner_view: CityMapView = null
var static_draw_count: int = 0
var dynamic_draw_count: int = 0
var draw_call_count: int = 0
var draw_usec: int = 0
# 静态层「请求重绘」计数：queue_redraw() 在 headless 下不会再次触发 _draw()，
# 光看 static_draw_count 分不出「没请求重绘」和「请求了但 headless 没画」。
var static_redraw_requests: int = 0
# 最近一次请求重绘时父层的帧号：用于验证「地面层与建筑层不同帧重烘」。
var last_redraw_frame: int = -1
# 静态层的剔除矩形（图层局部坐标）：必须覆盖全部绘制内容，否则整层会被 Godot 视口剔除。
# 详见 _compute_cull_rect() 的说明。
var cull_rect: Rect2 = Rect2()
# 动态车辆层最近一次绘制的据点脉冲圈数量与其呼吸系数：用于验证脉冲圈已恢复动画。
var pulse_ring_count: int = 0
var last_pulse_scale: float = -1.0
# 最近一次绘制脉冲圈时用的动画时钟：用于验证呼吸相位逐帧推进（动画没被冻结）。
var last_pulse_anim_t: float = -1.0
# 批次 3 动效观测计数：车辆刹车灯绘制计数、本帧刹车灯数量、夜间路灯光晕数量、天空主色
var brake_light_draw_count: int = 0
var last_frame_brake_lights: int = 0
var lamp_glow_draw_count: int = 0
var last_sky_top_color: Color = Color.WHITE
var last_sky_bot_color: Color = Color.WHITE

var _last_key: String = ""
var _last_epoch: String = ""
var _diamond_pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _diamond_ring: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _init(p_kind: int = KIND_GROUND, p_owner: CityMapView = null) -> void:
	kind = p_kind
	owner_view = p_owner
	# 分层节点绝不能吃掉父节点的拖拽与点击
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_static_layer() -> bool:
	# 天空层必须每帧重绘（否则昼夜 / 时代变化会让画面陈旧）
	return kind == KIND_GROUND or kind == KIND_BUILDINGS


# ---------------------------------------------------------------- 静态层剔除矩形

func _compute_cull_rect() -> Rect2:
	# Godot 用 CanvasItem 的「有效矩形」做视口剔除：矩形不与视口相交 → 整层不渲染。
	# 静态层曾经是 size=(0,0) 的 Control（画布矩形退化成「图层原点」这一个点），
	# 相机偏移 cam_offset 任一分量为负时这个点落到视口外 → 整层被剔除
	# → 整张静态地图消失，只剩天空层与动态层（Task 4 评审 Critical）。
	#
	# 这里给出覆盖全部绘制内容的局部矩形：矩形随图层 transform 一起平移，
	# 于是「内容可见」⇒「图层有效矩形与视口相交」恒成立，
	# 任意 cam_offset（含负值、大幅越界）都不会再把静态层剔除掉。
	var data: DataLoader = owner_view.data if owner_view != null else null
	var cols: int = data.city_cols if data != null else 36
	var rows: int = data.city_rows if data != null else 36
	var z: float = owner_view.cam_zoom if owner_view != null else 1.0
	# 绘制坐标（缩放已烘焙进常量）的实际范围：
	#   iso.x = (col - row) * TILE_W/2 ∈ [-TILE_W/2*rows, TILE_W/2*cols]
	#   iso.y = (col + row) * TILE_H/2 ∈ [-TILE_H/2, TILE_H/2*(cols+rows)]
	# 建筑贴图与树冠向上伸出、沙盘基座与浮岛投影向下伸出 → 上下各留余量。
	var half_w: float = TILE_W * 0.5 * z
	var half_h: float = TILE_H * 0.5 * z
	var pad_up: float = 260.0 * z
	var pad_down: float = 90.0 * z
	var x0: float = -half_w * float(rows) - half_w
	var x1: float = half_w * float(cols) + half_w
	var y0: float = -half_h - pad_up
	var y1: float = half_h * float(cols + rows) + pad_down
	return Rect2(x0, y0, x1 - x0, y1 - y0)


func refresh_cull_rect() -> void:
	# 把剔除矩形同步给渲染器（也把 Control 自身的 size 撑成非退化矩形）。
	# 渲染器侧用 canvas_item_set_custom_rect 覆盖默认矩形：默认矩形是「图层原点一个点」，
	# 相机偏移为负时那个点在视口外 → 整层被剔除；覆盖后矩形覆盖全部内容 → 恒不被剔除。
	if not is_static_layer():
		return
	var r: Rect2 = _compute_cull_rect()
	if r == cull_rect and size == r.size:
		return
	cull_rect = r
	size = r.size
	_apply_cull_rect()


func _apply_cull_rect() -> void:
	# Control 每次进入 NOTIFICATION_DRAW 都会把 Rect2(0, 0, size) 作为剔除矩形推给渲染器
	# （Godot 4.3 scene/gui/control.cpp），矩形因此退化成「图层原点一个点」——
	# 相机偏移任一分量为负时那个点在视口外 → 整层被剔除 → 整张静态地图消失。
	# _draw() 在该通知之后才执行（CanvasItem::_redraw_callback：notification → draw signal → _draw），
	# 所以在这里把剔除矩形换成「覆盖全部绘制内容」的局部矩形即可。
	if cull_rect.size.x <= 0.0 or cull_rect.size.y <= 0.0:
		return
	if not is_inside_tree():
		return
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, cull_rect)


func effective_cull_rect() -> Rect2:
	# 有效剔除矩形在父节点坐标系里的样子（父级偏移由 CityMapView 的布局决定，这里只算图层自身贡献）。
	return Rect2(position + cull_rect.position, cull_rect.size)


func _draw() -> void:
	var t0: int = Time.get_ticks_usec()
	if is_static_layer():
		static_draw_count += 1
		# Control 的 NOTIFICATION_DRAW 会把 Rect2(0,0,size) 重新推给渲染器当剔除矩形，
		# 这里紧跟着换回覆盖全部内容的矩形（详见 _apply_cull_rect）。
		_apply_cull_rect()
	else:
		dynamic_draw_count += 1
	_draw_body()
	draw_usec += Time.get_ticks_usec() - t0


func _draw_body() -> void:
	if owner_view == null:
		return
	match kind:
		KIND_SKY:
			_draw_sky()
		KIND_GROUND:
			_draw_ground_base()
			_draw_ground_pass1()
			_draw_lake_static()
			_draw_block_micro_lots()
			_draw_plaza_patterns()
		KIND_AGENTS:
			_draw_agents()
		KIND_BUILDINGS:
			_draw_buildings_pass2()
			_draw_streetscape_static()
		KIND_TOP:
			_draw_top_layer()
		_:
			pass


# ---------------------------------------------------------------- 静态层重绘语义

func _static_cache_key() -> String:
	# 静态地面层的缓存键：时代阶段 + 相机缩放 + 窗口尺寸。
	# 相机缩放必须进键：地面绘制的细节阈值（人行道 / 黄虚线 / 斑马线 / 菜畦 / 街区织理）
	# 与线宽下限都依赖缩放，缩放变了却复用旧图会让地面走样。
	if owner_view == null:
		return "none"
	var st: GameState = owner_view.state
	var yr: int = int(st.year) if st != null else 1984
	var u_stage: int = owner_view._urban_stage(yr)
	if kind == KIND_BUILDINGS:
		# 静态建筑层的缓存键：时代阶段 + 地标状态签名 + 相机缩放 + 窗口尺寸。
		# 地标状态签名覆盖「建筑本体长什么样」的全部状态分支（是否竣工 / 是否待拍空地 /
		# 自有产权 or 租入 / 入驻角色 / 友商驻扎）：这些一变，建筑贴图与配色就变，必须失效。
		var sig: String = String(owner_view.call("_landmark_state_signature"))
		return "b:%d:%s:%s:%.4f:%dx%d" % [u_stage, sig, String(owner_view.active_filter), float(owner_view.cam_zoom), int(owner_view.size.x), int(owner_view.size.y)]
	return "g:%d:%.4f:%dx%d" % [u_stage, float(owner_view.cam_zoom), int(owner_view.size.x), int(owner_view.size.y)]


func _content_epoch() -> String:
	# 缓存键之外的「内容纪元」：同一时代阶段内部，外观仍会随年份 / 月份变化
	# （郊区农田菜畦只在 1992 年前绘制、草坪配色随四季轮换、夏荷只在 4–9 月开放；
	#  建筑层还会在秋天改用银杏贴图）。
	# 悬停不进纪元：悬停的提亮与抬升已搬进动态顶层（_draw_hover_overlay），
	# 悬停变化不再触发建筑层整层重烘（每次悬停变化曾触发一次约 23.6ms 的重烘）。
	if owner_view == null:
		return "none"
	var st: GameState = owner_view.state
	var yr: int = int(st.year) if st != null else 1984
	var mo: int = int(st.month) if st != null else 3
	if kind == KIND_BUILDINGS:
		# 选中态仍进纪元：选中的地标楼要抬升 + 提亮 + 投影加深，这些都改建筑本体，
		# 只能由静态层烘焙（悬停态则已全部交给动态顶层；
		# 琥珀脉冲圈也已搬进动态车辆层，不再被冻结在烘焙帧里）。
		return "%d-%d-%d" % [yr, mo, int(owner_view._selected_landmark_id)]
	return "%d-%d" % [yr, mo]


func is_cache_fresh() -> bool:
	# 缓存键与内容纪元是否都还新鲜（不触发重绘，只回报状态）。
	# 父层用它决定「建筑层要不要延后一帧重烘」，避免与地面层同帧重烘。
	if not is_static_layer():
		return true
	return _static_cache_key() == _last_key and _content_epoch() == _last_epoch


func request_redraw_if_key_changed() -> void:
	if not is_static_layer():
		return
	var k: String = _static_cache_key()
	var e: String = _content_epoch()
	if k != _last_key or e != _last_epoch:
		_last_key = k
		_last_epoch = e
		static_redraw_requests += 1
		last_redraw_frame = owner_view._frame_index
		queue_redraw()


# ---------------------------------------------------------------- 天空层（屏幕坐标）

func _draw_sky() -> void:
	# 暖羊皮纸与时代情绪天际渐变（1980s 暖金怀旧 / 1990s-2000s 象牙晴空 / 2010s+ 现代科创暮蓝微晕）
	var size: Vector2 = owner_view.size
	var state: GameState = owner_view.state
	var m_cur: int = int(state.month) if state != null else 3
	var yr_cur: int = int(state.year) if state != null else 1984
	var sky_top: Color = Color("#E8DFCC")
	var sky_bot: Color = Color("#F2EBDD")
	var is_autumn: bool = (m_cur >= 9 and m_cur <= 11)
	if is_autumn:
		sky_top = Color("#E5D8BF")
		sky_bot = Color("#F4EBD7")
	elif m_cur == 12 or m_cur <= 2:
		sky_top = Color("#DFDDD6")
		sky_bot = Color("#EFECE4")
	# 分年代色调微调：1980s 胶片暖黄 -> 1990s-2000s 清朗羊皮纸 -> 2010s+ 暮蓝科创氛围
	if yr_cur < 1990:
		sky_top = sky_top.lerp(Color("#DFCEB0"), 0.35)
		sky_bot = sky_bot.lerp(Color("#F6ECD7"), 0.35)
	elif yr_cur >= 2015:
		sky_top = sky_top.lerp(Color("#B8C7D9"), 0.38)
		sky_bot = sky_bot.lerp(Color("#E9E2D2"), 0.25)
	elif yr_cur >= 2000:
		sky_top = sky_top.lerp(Color("#D4DDE6"), 0.28)

	# 昼夜平滑插值（night: 0 = 正午, 1 = 午夜；黄昏/黎明叠微暖霞光）
	var night: float = owner_view.get_night_intensity()
	var twilight: float = 4.0 * night * (1.0 - night)
	var night_top: Color = Color("#0D182E")
	var night_bot: Color = Color("#1E3150")
	sky_top = sky_top.lerp(night_top, night)
	sky_bot = sky_bot.lerp(night_bot, night).lerp(Color("#D99B2B"), twilight * 0.16)
	last_sky_top_color = sky_top
	last_sky_bot_color = sky_bot

	var bands: int = 20
	for b in range(bands):
		var y0: float = size.y * float(b) / float(bands)
		var h0: float = size.y / float(bands) + 1.5
		var c: Color = sky_top.lerp(sky_bot, float(b) / float(bands - 1))
		draw_rect(Rect2(0, y0, size.x, h0), c, true)

	# 顶部右上柔和日光/月光光晕 + 北京西山/香山远黛剪影（暖墨青灰，与羊皮纸品牌呼应）
	var sun_pos: Vector2 = Vector2(size.x * 0.84, size.y * 0.14)
	var day_w: float = 1.0 - night
	if day_w > 0.02:
		draw_circle(sun_pos, 220.0, Color(0.99, 0.94, 0.80, (0.22 if yr_cur < 1990 else 0.14) * day_w))
		draw_circle(sun_pos, 120.0, Color(1.0, 0.96, 0.84, 0.18 * day_w))
	if night > 0.05:
		var moon_pos: Vector2 = Vector2(size.x * 0.18, size.y * 0.15)
		draw_circle(moon_pos, 140.0, Color(0.74, 0.84, 1.0, 0.11 * night))
		draw_circle(moon_pos, 48.0, Color(0.90, 0.95, 1.0, 0.18 * night))
	var hill_y: float = size.y * 0.30
	var hill_col: Color = Color(0.42, 0.40, 0.36, 0.13).lerp(Color(0.08, 0.14, 0.26, 0.28), night)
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
	]), hill_col)


# ---------------------------------------------------------------- 静态地面层（世界坐标）

func _grid_to_iso(col: float, row: float) -> Vector2:
	return Vector2((col - row) * (TILE_W * 0.5), (col + row) * (TILE_H * 0.5))


func _world_local(col: float, row: float) -> Vector2:
	# 静态层局部坐标 = 世界坐标 × 相机缩放（缩放烘焙进绘制常量）。
	# 图层自身的 position 承担相机平移，所以这里必须减掉 cam_offset：
	# 内容与相机无关 → 平移不需要重绘静态层。
	return owner_view._iso_to_screen(_grid_to_iso(col, row)) - owner_view.cam_offset


func _ground_local(col: float, row: float) -> Vector2:
	return _world_local(col, row)


func _season_ground_colors(m_cur: int, yr_cur: int) -> Array:
	# 建筑模型风克制鼠尾草草坪配色（低饱和暖灰绿，突出红旗、黄车、冰青水系与暖灯）
	var grass_a: Color = Color("#B8C8B2")
	var grass_b: Color = Color("#B2C2AC")
	if m_cur >= 9 and m_cur <= 11:
		grass_a = Color("#C4C9AD")
		grass_b = Color("#BDC2A6")
	elif m_cur == 12 or m_cur <= 2:
		grass_a = Color("#BECAC4")
		grass_b = Color("#B7C3BD")
	if yr_cur < 1990:
		grass_a = grass_a.lerp(Color("#CEC8B0"), 0.14)
		grass_b = grass_b.lerp(Color("#C6C0A8"), 0.14)
	return [grass_a, grass_b]


func _draw_ground_base() -> void:
	var data: DataLoader = owner_view.data
	if data == null or data.city_grid.is_empty():
		return
	var cam_zoom: float = owner_view.cam_zoom
	var cols: int = data.city_cols
	var rows: int = data.city_rows
	# 立体三层剖面沙盘底座（草皮卷边 → 北京黄土层 → 深青岩基底 + 浮岛投影）
	var p_right: Vector2 = _ground_local(float(cols) - 0.5, -0.5)
	var p_bot: Vector2 = _ground_local(float(cols) - 0.5, float(rows) - 0.5)
	var p_left: Vector2 = _ground_local(-0.5, float(rows) - 0.5)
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


func _draw_ground_pass1() -> void:
	# Pass 1: 去网格化自然草坪、四大功能区铺装、石材人行道、生态湖泊与柏油大道
	var data: DataLoader = owner_view.data
	var state: GameState = owner_view.state
	if data == null or state == null or data.city_grid.is_empty():
		return
	var cam_zoom: float = owner_view.cam_zoom
	var m_cur: int = int(state.month)
	var yr_cur: int = int(state.year)
	var u_stage: int = owner_view._urban_stage(yr_cur)
	var cols: int = data.city_cols
	var rows: int = data.city_rows
	var road_cells: Dictionary = owner_view._road_cells
	var water_cells: Dictionary = owner_view._water_cells
	var grass_cols: Array = _season_ground_colors(m_cur, yr_cur)
	var grass_a: Color = grass_cols[0]
	var grass_b: Color = grass_cols[1]
	# 局部坐标 = 世界坐标 × 相机缩放（缩放烘焙进绘制常量，见 _ground_local 的说明）
	var tw: float = TILE_W * cam_zoom
	var th: float = TILE_H * cam_zoom
	var hw: float = tw * 0.5
	var hh: float = th * 0.5
	for r in range(rows):
		var row_arr: Array = data.city_grid[r]
		for c in range(cols):
			var bid: int = int((row_arr[c] as Array)[0])
			var ctr: Vector2 = _ground_local(float(c), float(r))
			var cell_v: Vector2i = Vector2i(c, r)
			var is_road_tile: bool = road_cells.has(cell_v)
			var is_water_tile: bool = water_cells.has(cell_v)
			var is_monument_plaza: bool = (c >= 11 and c <= 12 and r >= 14 and r <= 15)

			var tile_col: Color = grass_a if (c + r) % 2 == 0 else grass_b
			var stroke_col: Color = Color(1, 1, 1, 0.04)

			if is_road_tile:
				# 建筑模型风深灰克制柏油路面（衬托白色斑马线、箭头与夜间车灯光锥）
				if u_stage == 0:
					tile_col = Color("#454B54")
					stroke_col = Color(0.32, 0.36, 0.41, 0.28)
				elif u_stage == 1:
					tile_col = Color("#39414C")
					stroke_col = Color(0.28, 0.33, 0.40, 0.30)
				elif u_stage <= 3:
					tile_col = Color("#303845")
					stroke_col = Color(0.23, 0.28, 0.36, 0.32)
				else:
					tile_col = Color("#28303D")
					stroke_col = Color(0.22, 0.38, 0.48, 0.30)
			elif is_water_tile:
				# 千人小镇同款冰青镜面水系（浅岸青蓝 -> 深潭钢蓝，夜晚承托建筑与串灯倒影）
				var touches_land: bool = (not water_cells.has(Vector2i(c + 1, r))) or (not water_cells.has(Vector2i(c - 1, r))) or (not water_cells.has(Vector2i(c, r + 1))) or (not water_cells.has(Vector2i(c, r - 1)))
				tile_col = Color("#579FB8") if touches_land else Color("#2F6D88")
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

			_draw_iso_diamond(ctr, tw, th, tile_col, stroke_col)

			# 1984–1992 海淀外围郊区农田菜畦田垄纹理
			if yr_cur <= 1992 and bid == 32 and (c >= 22 or r >= 22) and c >= 2 and c <= 33 and r >= 2 and r <= 33 and not (r <= 4 and c >= 29) and not (r >= 30 and c >= 30) and cam_zoom >= 0.55:
				var furrow_a: float = 0.32 if yr_cur <= 1989 else 0.16
				for fi_f in [-1, 0, 1]:
					var foff: Vector2 = Vector2(float(fi_f) * 4.5 * cam_zoom, float(fi_f) * 2.25 * cam_zoom)
					draw_line(ctr + foff - Vector2(6.0 * cam_zoom, -3.0 * cam_zoom), ctr + foff + Vector2(6.0 * cam_zoom, -3.0 * cam_zoom), Color(0.46, 0.56, 0.28, furrow_a), maxf(1.0, 1.3 * cam_zoom))

			# 自动临街石材人行道与路缘石（赋予街区真实城市骨架）
			if not is_road_tile and not is_water_tile and cam_zoom >= 0.62:
				var p_n: Vector2 = Vector2(ctr.x, ctr.y - hh)
				var p_e: Vector2 = Vector2(ctr.x + hw, ctr.y)
				var p_s: Vector2 = Vector2(ctr.x, ctr.y + hh)
				var p_w: Vector2 = Vector2(ctr.x - hw, ctr.y)
				var curb_c: Color = Color("#EAE3D6")
				var edge_c: Color = Color("#B4ABA0")
				var cw: float = maxf(2.0, 3.6 * cam_zoom)
				if road_cells.has(Vector2i(c, r - 1)):
					draw_line(p_n, p_e, curb_c, cw)
					draw_line(p_n, p_e, edge_c, 1.0)
				if road_cells.has(Vector2i(c + 1, r)):
					draw_line(p_e, p_s, curb_c, cw)
					draw_line(p_e, p_s, edge_c, 1.0)
				if road_cells.has(Vector2i(c, r + 1)):
					draw_line(p_s, p_w, curb_c, cw)
					draw_line(p_s, p_w, edge_c, 1.0)
				if road_cells.has(Vector2i(c - 1, r)):
					draw_line(p_w, p_n, curb_c, cw)
					draw_line(p_w, p_n, edge_c, 1.0)

			# 湖泊外沿石砌亲水驳岸（动态波光与荷叶属动态内容，留在动态车辆层）
			if is_water_tile:
				var wp_n: Vector2 = Vector2(ctr.x, ctr.y - hh)
				var wp_e: Vector2 = Vector2(ctr.x + hw, ctr.y)
				var wp_s: Vector2 = Vector2(ctr.x, ctr.y + hh)
				var wp_w: Vector2 = Vector2(ctr.x - hw, ctr.y)
				var bank_w: float = maxf(2.0, 3.2 * cam_zoom)
				if not water_cells.has(Vector2i(c, r - 1)):
					draw_line(wp_n, wp_e, Color("#D9D3C5"), bank_w)
					draw_line(wp_n + Vector2(0, 2.0 * cam_zoom), wp_e + Vector2(0, 2.0 * cam_zoom), Color("#6E7D8B"), maxf(1.2, 1.8 * cam_zoom))
				if not water_cells.has(Vector2i(c - 1, r)):
					draw_line(wp_w, wp_n, Color("#D9D3C5"), bank_w)
					draw_line(wp_w + Vector2(0, 2.0 * cam_zoom), wp_n + Vector2(0, 2.0 * cam_zoom), Color("#6E7D8B"), maxf(1.2, 1.8 * cam_zoom))
				if not water_cells.has(Vector2i(c + 1, r)):
					draw_line(wp_e, wp_s, Color("#C7C0B0"), bank_w)
				if not water_cells.has(Vector2i(c, r + 1)):
					draw_line(wp_s, wp_w, Color("#C7C0B0"), bank_w)
				# 道路中心黄虚线与十字路口斑马线
			elif bid == 41 and cam_zoom >= 0.65:
				draw_line(ctr - Vector2(8.5 * cam_zoom, -4.25 * cam_zoom), ctr + Vector2(8.5 * cam_zoom, -4.25 * cam_zoom), Color(0.99, 0.88, 0.46, 0.82), maxf(1.2, 1.6 * cam_zoom))
			elif bid == 42 and cam_zoom >= 0.65:
				draw_line(ctr - Vector2(8.5 * cam_zoom, 4.25 * cam_zoom), ctr + Vector2(8.5 * cam_zoom, 4.25 * cam_zoom), Color(0.99, 0.88, 0.46, 0.82), maxf(1.2, 1.6 * cam_zoom))
			elif is_road_tile and bid in [49, 50, 53] and cam_zoom >= 0.65:
				for zi in range(-1, 2):
					var zoff: Vector2 = Vector2(float(zi) * 5.0 * cam_zoom, float(zi) * 2.5 * cam_zoom)
					draw_line(ctr + zoff - Vector2(5.0 * cam_zoom, -2.5 * cam_zoom), ctr + zoff + Vector2(5.0 * cam_zoom, -2.5 * cam_zoom), Color(1, 1, 1, 0.74), maxf(1.2, 1.5 * cam_zoom))


func _draw_lake_static() -> void:
	# 双生态湖泊专属园林小品的静态部分（古韵红栏木拱桥 / 朱柱湖心亭 / 湖畔垂柳 / 亲水木椅）
	var sc: float = owner_view.cam_zoom
	# 1. 东北角未名学府湖（30..33, 2..4）：古韵红栏木拱桥
	var br_a: Vector2 = _ground_local(31.1, 2.4)
	var br_b: Vector2 = _ground_local(32.7, 3.0)
	var br_m: Vector2 = br_a.lerp(br_b, 0.5) + Vector2(0.0, -7.5 * sc)
	var bridge_pts: PackedVector2Array = PackedVector2Array([br_a, br_m, br_b])
	draw_polyline(PackedVector2Array([br_a + Vector2(0, 3 * sc), br_m + Vector2(0, 4 * sc), br_b + Vector2(0, 3 * sc)]), Color(0.06, 0.16, 0.24, 0.28), maxf(3.0, 5.2 * sc))
	draw_polyline(bridge_pts, Color("#B48352"), maxf(3.2, 5.6 * sc))
	draw_polyline(PackedVector2Array([br_a + Vector2(0, -3.5 * sc), br_m + Vector2(0, -4.0 * sc), br_b + Vector2(0, -3.5 * sc)]), Color("#991B1B"), maxf(1.2, 1.8 * sc))

	# 2. 西北角海淀公园大湖（2..4, 2..4）：传统朱柱湖心亭与亲水木栈台
	var pv: Vector2 = _ground_local(3.0, 2.9)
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

	# 4. 湖畔垂柳静态枝干与亲水木椅（细垂柳枝丝摇摆属动态内容，留在动态顶层）
	if sc >= 0.55:
		for wp_cfg in [Vector2(4.45, 3.2), Vector2(2.15, 4.4), Vector2(30.2, 3.6), Vector2(33.3, 4.1), Vector2(30.8, 32.4)]:
			var wp: Vector2 = _ground_local(wp_cfg.x, wp_cfg.y)
			draw_circle(wp + Vector2(2.0 * sc, 2.0 * sc), 6.2 * sc, Color(0.05, 0.14, 0.08, 0.18))
			draw_line(wp, wp + Vector2(0, -8.5 * sc), Color("#6B4F35"), maxf(1.4, 2.0 * sc))
			draw_circle(wp + Vector2(0, -10.5 * sc), 6.8 * sc, Color("#4D7C0F", 0.85))
			draw_circle(wp + Vector2(-2.2 * sc, -12.0 * sc), 4.6 * sc, Color("#84CC16", 0.88))
		# 湖畔木质长椅
		for bch in [Vector2(4.65, 2.3), Vector2(30.4, 2.3), Vector2(31.6, 30.6)]:
			var bcp: Vector2 = _ground_local(bch.x, bch.y)
			draw_line(bcp + Vector2(-4.5 * sc, 0), bcp + Vector2(4.5 * sc, -2.2 * sc), Color("#92400E"), maxf(1.8, 2.6 * sc))


func _draw_block_micro_lots() -> void:
	# 街区功能性地面织理（随年代演化的车棚/停车场/充电桩、工业货场、学院路篮球场与红柱校门）
	var sc: float = owner_view.cam_zoom
	if sc < 0.45:
		return
	var state: GameState = owner_view.state
	var u_stage: int = owner_view._urban_stage(int(state.year) if state != null else 1984)
	# 1. 地标旁时代演化配套场院（80s 蓝色单车棚 -> 90s-10s 划线停车场 -> 2020s 新能源超充站）
	var lot_spots: Array = [
		Vector2(9.6, 7.6), Vector2(9.6, 15.6), Vector2(17.6, 15.6),
		Vector2(17.6, 23.6), Vector2(25.6, 15.6), Vector2(17.6, 2.6),
	]
	for ls in lot_spots:
		var lp: Vector2 = _ground_local(ls.x, ls.y)
		var pw: float = TILE_W * 1.15 * sc
		var ph: float = TILE_H * 1.15 * sc
		if u_stage == 0:
			# 1984-89 北京经典蓝铁皮顶单位自行车棚
			_draw_iso_diamond(lp, pw, ph, Color("#D6D3CD"), Color("#A8A29E"))
			_draw_iso_box_local(ls.x, ls.y, 0.36, 0.24, 5.2 * sc, 7.2 * sc, Color("#2563EB"), Color("#1D4ED8"), Color("#1E40AF"))
			for post_o in [Vector2(-0.32, -0.20), Vector2(0.32, -0.20), Vector2(0.32, 0.20), Vector2(-0.32, 0.20)]:
				var pp: Vector2 = _ground_local(ls.x + post_o.x, ls.y + post_o.y)
				draw_line(pp, pp + Vector2(0, -5.6 * sc), Color("#64748B"), maxf(1.0, 1.4 * sc))
		else:
			# 1990+ 柏油划线停车场（2018+ 升级青色超充桩与新能源车）
			_draw_iso_diamond(lp, pw, ph, Color("#475569") if u_stage >= 4 else Color("#64748B"), Color("#38BDF8", 0.55) if u_stage >= 4 else Color("#CBD5E1", 0.70))
			if sc >= 0.58:
				for si in [-0.22, 0.0, 0.22]:
					var pa: Vector2 = _ground_local(ls.x + si, ls.y - 0.32)
					var pb: Vector2 = _ground_local(ls.x + si, ls.y + 0.14)
					draw_line(pa, pb, Color(1, 1, 1, 0.55), maxf(0.9, 1.1 * sc))
				var p_cols: Array = [Color("#F8FAFC"), Color("#38BDF8"), Color("#34D399")] if u_stage >= 4 else [Color("#E2E8F0"), Color("#DC2626"), Color("#2563EB")]
				for ci_p in range(2):
					var c_off: float = -0.11 + float(ci_p) * 0.24
					_draw_iso_box_local(ls.x + c_off, ls.y - 0.06, 0.09, 0.14, 0.0, 3.6 * sc, p_cols[ci_p], (p_cols[ci_p] as Color).darkened(0.18), (p_cols[ci_p] as Color).darkened(0.32))
				if u_stage >= 4:
					var chg_p: Vector2 = _ground_local(ls.x - 0.34, ls.y - 0.34)
					draw_line(chg_p, chg_p + Vector2(0, -6.0 * sc), Color("#0EA5E9"), maxf(1.4, 2.0 * sc))
					draw_circle(chg_p + Vector2(0, -6.4 * sc), maxf(1.4, 1.8 * sc), Color("#7DD3FC"))

	# 2. 西区工业制造基地装卸货场 + 集装箱（华成 & 华峰南侧）
	for iy in [Vector2(3.4, 17.6), Vector2(3.4, 25.6)]:
		var ip: Vector2 = _ground_local(iy.x, iy.y)
		_draw_iso_diamond(ip, TILE_W * 1.18 * sc, TILE_H * 1.18 * sc, Color("#CBD5E1"), Color("#EAB308", 0.78))
		_draw_iso_box_local(iy.x - 0.18, iy.y - 0.10, 0.14, 0.26, 0.0, 6.2 * sc, Color("#2563EB"), Color("#1D4ED8"), Color("#1E3A8A"))
		_draw_iso_box_local(iy.x + 0.16, iy.y + 0.08, 0.14, 0.24, 0.0, 5.8 * sc, Color("#C2410C"), Color("#9A3412"), Color("#7C2D12"))

	# 3. 东北学院路科研园：迷你高校篮球场 (26.2, 8.2) + 传统红柱校门 (18.0, 5.45)
	var bc_p: Vector2 = _ground_local(26.2, 8.2)
	_draw_iso_diamond(bc_p, TILE_W * 1.24 * sc, TILE_H * 1.24 * sc, Color("#15803D"), Color("#F8FAFC"))
	_draw_iso_diamond(bc_p, TILE_W * 0.96 * sc, TILE_H * 0.96 * sc, Color("#2563EB", 0.85), Color("#F8FAFC"))
	var b_mid1: Vector2 = _ground_local(26.2, 7.75)
	var b_mid2: Vector2 = _ground_local(26.2, 8.65)
	draw_line(b_mid1, b_mid2, Color("#F8FAFC", 0.85), maxf(1.0, 1.3 * sc))
	draw_circle(bc_p, 3.2 * sc, Color("#F59E0B", 0.82))

	var gp_l: Vector2 = _ground_local(17.55, 5.52)
	var gp_r: Vector2 = _ground_local(18.45, 5.52)
	var gh: float = 15.0 * sc
	draw_line(gp_l, gp_l + Vector2(0, -gh), Color("#991B1B"), maxf(2.0, 2.8 * sc))
	draw_line(gp_r, gp_r + Vector2(0, -gh), Color("#991B1B"), maxf(2.0, 2.8 * sc))
	draw_line(gp_l + Vector2(0, -gh), gp_r + Vector2(0, -gh), Color("#1E6F5C"), maxf(3.0, 4.4 * sc))
	draw_line(gp_l + Vector2(-2.0 * sc, -gh - 2.2 * sc), gp_r + Vector2(2.0 * sc, -gh - 2.2 * sc), Color("#145344"), maxf(2.2, 3.2 * sc))
	var g_mid: Vector2 = gp_l.lerp(gp_r, 0.5) + Vector2(0, -gh + 1.5 * sc)
	draw_rect(Rect2(g_mid.x - 5.5 * sc, g_mid.y - 2.0 * sc, 11.0 * sc, 4.2 * sc), Color("#B45309"), true)


func _draw_plaza_patterns() -> void:
	# 双螺旋核心市民广场地面同心石环纹样 + 四角北京花坛（环绕 11,14；2018+ AI 时代亮起科技光环）
	var state: GameState = owner_view.state
	var u_stage: int = owner_view._urban_stage(int(state.year) if state != null else 1984)
	var cam_zoom: float = owner_view.cam_zoom
	var mp_ctr: Vector2 = _ground_local(11.2, 14.2)
	_draw_iso_diamond(mp_ctr, TILE_W * 1.85 * cam_zoom, TILE_H * 1.85 * cam_zoom, Color(0.97, 0.94, 0.88, 0.55), Color("#38BDF8", 0.65) if u_stage >= 4 else Color("#C9963B", 0.55))
	_draw_iso_diamond(mp_ctr, TILE_W * 1.15 * cam_zoom, TILE_H * 1.15 * cam_zoom, Color(0.86, 0.96, 1.0, 0.85) if u_stage >= 4 else Color(0.90, 0.94, 0.98, 0.75), Color("#0EA5E9") if u_stage >= 4 else ThemeFactory.COL_PRIMARY.lightened(0.30))
	if cam_zoom >= 0.58:
		for fl_off in [Vector2(-0.78, -0.78), Vector2(0.78, -0.78), Vector2(0.78, 0.78), Vector2(-0.78, 0.78)]:
			var fp_m: Vector2 = _ground_local(11.2 + fl_off.x, 14.2 + fl_off.y)
			_draw_iso_diamond(fp_m, 12.0 * cam_zoom, 6.2 * cam_zoom, Color("#D6CBB8"), Color("#94A3B8"))
			draw_circle(fp_m + Vector2(0, -1.2 * cam_zoom), 2.8 * cam_zoom, Color("#DC2626"))
			draw_circle(fp_m + Vector2(1.4 * cam_zoom, -1.6 * cam_zoom), 1.6 * cam_zoom, Color("#FBBF24"))


func _draw_iso_diamond(c: Vector2, w: float, h: float, fill: Color, stroke: Color) -> void:
	draw_call_count += 1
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


func _draw_iso_box_local(gc: float, gr: float, hc: float, hr: float, z0: float, z1: float, top_c: Color, right_c: Color, left_c: Color, outline_c: Color = Color(0, 0, 0, 0)) -> void:
	# 静态层局部（世界）坐标版立体方盒（静态地面层与静态建筑层共用）
	draw_call_count += 1
	var n0: Vector2 = _ground_local(gc - hc, gr - hr) + Vector2(0.0, -z0)
	var e0: Vector2 = _ground_local(gc + hc, gr - hr) + Vector2(0.0, -z0)
	var s0: Vector2 = _ground_local(gc + hc, gr + hr) + Vector2(0.0, -z0)
	var w0: Vector2 = _ground_local(gc - hc, gr + hr) + Vector2(0.0, -z0)
	var dz: Vector2 = Vector2(0.0, -(z1 - z0))
	var n1: Vector2 = n0 + dz
	var e1: Vector2 = e0 + dz
	var s1: Vector2 = s0 + dz
	var w1: Vector2 = w0 + dz
	draw_colored_polygon(PackedVector2Array([e0, s0, s1, e1]), right_c)
	draw_colored_polygon(PackedVector2Array([w0, s0, s1, w1]), left_c)
	draw_colored_polygon(PackedVector2Array([n1, e1, s1, w1]), top_c)
	if outline_c.a > 0.01:
		draw_polyline(PackedVector2Array([n1, e1, s1, w1, n1]), outline_c, 1.0, true)


# ---------------------------------------------------------------- 静态建筑层（世界坐标）

func _draw_buildings_pass2() -> void:
	# Pass 2（静态建筑层）：建筑 + 随年代自然生长的街区建筑 + 路灯 + 行道树。
	# 与拆分前父层 _draw_all() 的差别只有两处：
	#   1. 全部视口剔除被删除 —— 静态层内容与相机无关（相机平移由图层 position 承担），
	#      按屏幕位置剔除会在平移后留下缺块；
	#   2. 坐标换成图层局部（世界）坐标 —— 缩放烘焙进绘制常量，图层 scale 恒为 Vector2.ONE。
	var data: DataLoader = owner_view.data
	var state: GameState = owner_view.state
	if data == null or state == null or data.city_grid.is_empty():
		return
	var cam_zoom: float = owner_view.cam_zoom
	var yr_cur: int = int(state.year)
	var u_stage: int = owner_view._urban_stage(yr_cur)
	var is_autumn: bool = (int(state.month) >= 9 and int(state.month) <= 11)

	var lm_by_origin: Dictionary = {}
	for lm in data.landmarks:
		lm_by_origin["%d,%d" % [int(lm["col"]), int(lm["row"])]] = lm
	var owned_by_lm: Dictionary = {}
	for s in state.owned_sites:
		owned_by_lm[int(s.get("landmark_id", -1))] = s

	# 地标命中矩形必须与相机无关：静态层不随平移重绘，屏幕坐标会陈旧。
	# 这里存「静态建筑层局部坐标」，由 CityMapView._pick_landmark 换算回屏幕坐标比对。
	owner_view._landmark_rects.clear()
	var label_queue: Array = []
	# 动态发光点队列（楼顶 LED 航标灯 / 电子卖场霓虹流光条）：静态层算出锚点，
	# 动态顶层每帧画（会呼吸闪烁），静态层不再把动画冻结在烘焙帧里。
	var glow_queue: Array = []
	# 路灯灯头队列（层本地坐标 + 是否现代灯）：夜间光晕走动态顶层，静态层不因昼夜重绘。
	var lamp_queue: Array = []
	# 建筑模型风夜景四通道队列（室内加班窗格 + 门厅暖光 + 楼顶 LED 招牌锚点），零静态重烘
	var night_queue: Array = []

	var draw_list: Array = []
	for tr_it in owner_view._trees:
		draw_list.append({"kind": "tree", "c": tr_it["c"], "r": tr_it["r"], "sz": tr_it["sz"], "depth": float(tr_it["depth"])})
	if cam_zoom >= 0.68:
		for lp_it in owner_view._lamps:
			draw_list.append({"kind": "lamp", "c": lp_it["c"], "r": lp_it["r"], "depth": float(lp_it["depth"])})
	for ug in owner_view._urban_growth_sites:
		var syr: int = int(ug["spawn_year"])
		if yr_cur >= syr - 1:
			draw_list.append({
				"kind": "growth_bldg" if yr_cur >= syr else "growth_scaffold",
				"c": ug["c"],
				"r": ug["r"],
				"bid": ug["bid"],
				"spawn_year": syr,
				"depth": float(ug["depth"]),
			})
	for sb_it in owner_view._static_bldg_cells:
		draw_list.append(sb_it)

	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["depth"]) < float(b["depth"]))

	var tree_green_tex: Texture2D = ThemeFactory.get_prop_tex("prop_tree_green")
	var tree_ginkgo_tex: Texture2D = ThemeFactory.get_prop_tex("prop_tree_ginkgo")
	var fountain_tex: Texture2D = ThemeFactory.get_prop_tex("prop_fountain")
	for item in draw_list:
		var ikind: String = String(item["kind"])
		if ikind == "growth_scaffold":
			_draw_mini_scaffold(float(item["c"]), float(item["r"]))
			continue
		if ikind == "growth_bldg":
			var age_bonus: int = clampi((yr_cur - int(item["spawn_year"])) / 6, 0, 2)
			_draw_context_block(float(item["c"]), float(item["r"]), int(item["bid"]), mini(4, maxi(1, u_stage + (1 if age_bonus >= 2 and u_stage < 4 else 0))))
			continue
		if ikind == "lamp":
			var lp_pos: Vector2 = _world_local(float(item["c"]), float(item["r"]))
			var is_mod_lamp: bool = yr_cur >= 2000
			_draw_street_lamp(lp_pos, is_mod_lamp)
			lamp_queue.append({
				"pos": lp_pos + Vector2(3.5 * cam_zoom, -16.8 * cam_zoom),
				"is_modern": is_mod_lamp,
			})
			continue
		if ikind == "tree":
			var tp: Vector2 = _world_local(float(item["c"]), float(item["r"]))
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
		# 悬停态不进静态层：悬停提亮与抬升由动态顶层叠加（_draw_hover_overlay），
		# 静态层永远画「常态」，这样悬停变化不会触发建筑层整层重烘。
		var is_sel: bool = is_lm and lm_id == owner_view._selected_landmark_id

		var base_c: float = float(c) + float(bw - 1) * 0.5
		var base_r: float = float(r) + float(bh - 1) * 0.5
		var scr: Vector2 = _world_local(base_c, base_r)

		var fw: float = TILE_W * float(maxi(bw, bh)) * 0.78 * cam_zoom
		var fh: float = TILE_H * float(maxi(bw, bh)) * 0.78 * cam_zoom

		# 己方据点脉冲光圈已搬进动态车辆层（_draw_owned_pulse_rings）：
		# 静态层一旦烘焙就把呼吸相位冻结了（Task 4 评审 Important）。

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
			_draw_vacant_plot(base_c, base_r, lm, owned_site, lm_open, is_sel)
			var hit_v: Rect2 = Rect2(scr.x - fw * 0.85, scr.y - 38.0 * cam_zoom, fw * 1.70, fh * 1.50 + 38.0 * cam_zoom)
			owner_view._landmark_rects[lm_id] = hit_v
			# 铭牌队列恒收：动态顶层按「已竣工 或 悬停/选中」决定是否真的画出来
			label_queue.append({
				"lm": lm,
				"owned": owned_site,
				"open": lm_open,
				"vacant": true,
				"pos": Vector2(scr.x, scr.y - 26.0 * cam_zoom),
				"priority": 3 if is_sel else (2 if not owned_site.is_empty() else 1),
				"hovered": is_sel,
			})
			continue

		if is_lm and not lm_open:
			# 仅 3 年内即将竣工的未来地标画真实施工工地；更远期规划地块画安静的羊皮纸测绘留白（大幅降噪）
			var open_yr_f: int = int(lm.get("open_year", 1990))
			var is_imminent_build: bool = state != null and (open_yr_f <= state.year + 3)
			if is_imminent_build:
				_draw_construction_static(base_c, base_r, is_sel)
			else:
				_draw_planned_plot_static(base_c, base_r, is_sel)
			var hit_c: Rect2 = Rect2(scr.x - fw * 0.78, scr.y - 64.0 * cam_zoom, fw * 1.56, fh * 1.45 + 64.0 * cam_zoom)
			owner_view._landmark_rects[lm_id] = hit_c
			label_queue.append({
				"lm": lm,
				"owned": owned_site,
				"open": false,
				"pos": Vector2(scr.x, scr.y - (54.0 if is_imminent_build else 24.0) * cam_zoom),
				"priority": 3,
				"hovered": is_sel,
			})
			continue

		var built_r_key: String = String(owned_site.get("role", "")) if vac_built else ""
		var tex: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm, built_r_key) if is_lm else ThemeFactory.get_building_tex_for_block(bid, c * 7 + r * 13)
		var floor_scale: float = clampf(0.84 + float(int(lm.get("floors", 12))) * 0.014, 0.88, 1.22) if is_lm else 1.0
		var sprite_sz: float = (118.0 if bid == 59 else (136.0 * floor_scale if is_lm else 66.0)) * cam_zoom
		var rv_site_b: Dictionary = RivalAiSim.get_rival_site(state, lm_id) if (is_lm and state != null and owned_site.is_empty()) else {}
		var is_player_b: bool = is_lm and not owned_site.is_empty()
		var is_rival_b: bool = is_lm and not rv_site_b.is_empty()
		var flt: String = String(owner_view.active_filter)
		var filter_dim: bool = false
		if is_lm and flt != "all":
			if flt == "own" and not is_player_b:
				filter_dim = true
			elif flt == "rival" and not is_rival_b:
				filter_dim = true
			elif flt == "vacant":
				filter_dim = true
		if tex != null:
			# 建筑归属地块着色 + 2px 归属描边（一眼看清「我的帝国」vs 友商领地）+ 统一 30° 日光投影
			var lift_y: float = -GameFeelConfig.MAP_HOVER_LIFT_PX * cam_zoom if (is_lm and is_sel) else 0.0
			if is_lm:
				var base_fill: Color = Color(0.93, 0.90, 0.84, 0.82)
				var base_rim: Color = Color(0.74, 0.69, 0.60, 0.72)
				if is_player_b:
					var is_own_prop: bool = String(owned_site.get("mode", "")) == "owned"
					base_fill = Color(0.79, 0.59, 0.23, 0.42 if is_own_prop else 0.34)
					base_rim = ThemeFactory.COL_BRAND_GOLD_HI if is_own_prop else ThemeFactory.COL_GOLD
				elif is_rival_b:
					base_fill = Color(0.70, 0.23, 0.18, 0.32)
					base_rim = ThemeFactory.COL_BRAND_CINNABAR
				_draw_iso_diamond(scr, fw * 1.24, fh * 1.24, base_fill, base_rim)
				if is_player_b or is_rival_b:
					_draw_iso_diamond(scr, fw * 1.32, fh * 1.32, Color(0, 0, 0, 0), base_rim)
				var sh_len: float = clampf(float(int(lm.get("floors", 12))) * 1.65, 16.0, 42.0) * cam_zoom
				draw_colored_polygon(PackedVector2Array([
					scr + Vector2(-fw * 0.34, fh * 0.06),
					scr + Vector2(fw * 0.36, -fh * 0.10),
					scr + Vector2(fw * 0.36 + sh_len, -fh * 0.10 + sh_len * 0.48),
					scr + Vector2(0.0 + sh_len * 0.85, fh * 0.44 + sh_len * 0.38),
					scr + Vector2(-fw * 0.34, fh * 0.16),
				]), Color(0.05, 0.11, 0.21, 0.21 if is_sel else 0.17))
			else:
				draw_colored_polygon(PackedVector2Array([
					scr + Vector2(-sprite_sz * 0.26, 2.0 * cam_zoom),
					scr + Vector2(sprite_sz * 0.34, -2.0 * cam_zoom),
					scr + Vector2(sprite_sz * 0.56, 10.0 * cam_zoom),
					scr + Vector2(sprite_sz * 0.08, 16.0 * cam_zoom),
				]), Color(0.05, 0.12, 0.22, 0.18))
			var dst_r: Rect2 = Rect2(scr.x - sprite_sz * 0.5, scr.y - sprite_sz * 0.78 + fh * 0.30 + lift_y, sprite_sz, sprite_sz)
			var mod_c: Color = Color(0.78, 0.76, 0.73, 0.58) if filter_dim else (Color(1.10, 1.10, 1.10, 1.0) if is_sel else Color.WHITE)
			draw_texture_rect(tex, dst_r, false, mod_c)
			# 我方总部与自有产权楼顶专属鎏金三角旗帜（居于右肩屋檐，避开正中铭牌）
			if is_player_b and (String(owned_site.get("mode", "")) == "owned" or String(owned_site.get("role", "")) == "hq") and not filter_dim:
				var fp_b: Vector2 = Vector2(scr.x + sprite_sz * 0.24, dst_r.position.y + sprite_sz * 0.26)
				var fp_t: Vector2 = fp_b + Vector2(0.0, -18.0 * cam_zoom)
				draw_line(fp_b + Vector2(1.0, 1.0), fp_t + Vector2(1.0, 1.0), Color(0.06, 0.10, 0.18, 0.55), maxf(1.8, 2.4 * cam_zoom))
				draw_line(fp_b, fp_t, Color("#F6EEDC"), maxf(1.6, 2.1 * cam_zoom))
				draw_colored_polygon(PackedVector2Array([
					fp_t,
					fp_t + Vector2(15.0 * cam_zoom, 4.5 * cam_zoom),
					fp_t + Vector2(0.0, 9.5 * cam_zoom),
				]), ThemeFactory.COL_GOLD)
				draw_polyline(PackedVector2Array([
					fp_t,
					fp_t + Vector2(15.0 * cam_zoom, 4.5 * cam_zoom),
					fp_t + Vector2(0.0, 9.5 * cam_zoom),
				]), ThemeFactory.COL_GOLD_LIGHT, maxf(1.0, 1.2 * cam_zoom))
			# 2005+ 现代高层大厦天台微光航标灯 & 1998+ 电子卖场顶部流光霓虹条：
			# 动画属动态内容 → 只把锚点交给动态顶层（_draw_building_glow_overlays），
			# 静态层不再把闪烁相位冻结在烘焙帧里。
			if is_lm and yr_cur >= 2005 and int(lm.get("floors", 10)) >= 18:
				glow_queue.append({
					"id": lm_id,
					"led": Vector2(scr.x, dst_r.position.y + sprite_sz * 0.12),
					"led_r": 3.0 * cam_zoom,
				})
			if is_lm and yr_cur >= 1998 and String(lm.get("zone_type", "")) == "mall" and cam_zoom >= 0.52:
				glow_queue.append({
					"id": lm_id,
					"neon": Vector2(scr.x, dst_r.position.y + sprite_sz * 0.28),
					"neon_w": 14.0 * cam_zoom,
					"neon_col": Color(0.22, 0.74, 0.97) if yr_cur >= 2016 else Color(0.98, 0.75, 0.14),
				})
		else:
			var h_px: float = (20.0 + float(floors) * 3.6) * cam_zoom
			var pal: Dictionary = _building_palette(bid, is_lm, owned_site, is_sel)
			_draw_modern_building(scr, fw, fh, h_px, pal, floors, is_sel)

		if is_lm:
			var label_y: float = scr.y - sprite_sz * 0.72
			var hit_rect: Rect2 = Rect2(scr.x - sprite_sz * 0.44, label_y - 24.0, sprite_sz * 0.88, sprite_sz * 0.84 + 24.0)
			owner_view._landmark_rects[lm_id] = hit_rect
			var sign_txt: String = ""
			var sign_col: Color = Color("#7DD3FC")
			if is_player_b:
				sign_txt = state.company_name.left(4)
				sign_col = Color("#FDE68A")
			elif is_rival_b:
				sign_txt = String(rv_site_b.get("rival_name", "")).left(4)
				sign_col = Color("#FCA5A5")
			elif String(lm.get("zone_type", "")) == "mall":
				sign_txt = _short_landmark_name(String(lm.get("name", ""))).left(4)
				sign_col = Color("#93C5FD")
			night_queue.append({
				"id": lm_id,
				"ctr": scr,
				"top_y": scr.y - sprite_sz * 0.56 + fh * 0.25,
				"span_w": sprite_sz * 0.36,
				"span_h": sprite_sz * 0.42,
				"floors": int(lm.get("floors", 10)),
				"is_player": is_player_b,
				"is_rival": is_rival_b,
				"zone_type": String(lm.get("zone_type", "mixed")),
				"sign_txt": sign_txt,
				"sign_col": sign_col,
			})
			label_queue.append({
				"lm": lm,
				"owned": owned_site,
				"open": true,
				"pos": Vector2(scr.x, label_y),
				"priority": 3 if is_sel else (2 if not owned_site.is_empty() else 1),
				"hovered": is_sel,
			})

	# 铭牌队列交给动态顶层绘制（顶层每帧重绘，悬停高亮与友商名次才不会陈旧）
	owner_view._building_label_queue = label_queue
	# 发光点队列（楼顶 LED / 霓虹条）、夜景四通道队列与路灯灯位队列同样交给动态顶层每帧画
	owner_view._building_glow_queue = glow_queue
	owner_view._building_night_queue = night_queue
	owner_view._street_lamp_queue = lamp_queue


func _draw_streetscape_static() -> void:
	# 标志性北京中关村街景的静态部分：绿底白字主干道龙门架路牌 + 红白公交站亭与候车乘客
	# （十字路口红绿灯随时间跳动，属动态内容，留在动态顶层）
	var sc: float = owner_view.cam_zoom
	var size: Vector2 = owner_view.size
	var state: GameState = owner_view.state
	if sc < 0.48:
		return
	var u_stage: int = owner_view._urban_stage(int(state.year) if state != null else 1984)
	var bold_font: Font = ThemeFactory.get_bold_font()
	# 1. 标志性北京绿底白字主干道龙门架路牌（中关村大街 / 知春路 / 学院路）
	var gantries: Array = [
		{"c1": 12.45, "r1": 8.4, "c2": 13.55, "r2": 8.4, "txt": "中关村大街"},
		{"c1": 10.2, "r1": 20.45, "c2": 10.2, "r2": 21.55, "txt": "知春路"},
		{"c1": 20.45, "r1": 11.4, "c2": 21.55, "r2": 11.4, "txt": "学院路"},
	]
	for g in gantries:
		var p1: Vector2 = _world_local(float(g["c1"]), float(g["r1"]))
		var p2: Vector2 = _world_local(float(g["c2"]), float(g["r2"]))
		var mid: Vector2 = p1.lerp(p2, 0.5)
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

	# 3. 北京经典红白公交站亭与候车乘客
	if sc >= 0.58:
		for bs in [Vector2(5.48, 10.6), Vector2(13.48, 18.0), Vector2(21.48, 18.0), Vector2(18.0, 5.48)]:
			var bp: Vector2 = _world_local(bs.x, bs.y)
			var sh_col: Color = Color("#0EA5E9") if u_stage >= 4 else Color("#DC2626")
			draw_line(bp + Vector2(-5.5 * sc, 0), bp + Vector2(-5.5 * sc, -9.5 * sc), Color("#475569"), maxf(1.1, 1.5 * sc))
			draw_line(bp + Vector2(5.5 * sc, -2.0 * sc), bp + Vector2(5.5 * sc, -11.5 * sc), Color("#475569"), maxf(1.1, 1.5 * sc))
			draw_line(bp + Vector2(-7.0 * sc, -9.5 * sc), bp + Vector2(7.0 * sc, -11.8 * sc), sh_col, maxf(2.2, 3.2 * sc))
			draw_line(bp + Vector2(-5.0 * sc, -5.0 * sc), bp + Vector2(5.0 * sc, -6.8 * sc), Color(0.88, 0.95, 1.0, 0.55), maxf(2.0, 2.8 * sc))
			_draw_pedestrian(bp + Vector2(-1.8 * sc, 1.0 * sc), Color("#1E3A5F"), 0.0)
			_draw_pedestrian(bp + Vector2(2.6 * sc, 0.2 * sc), Color("#B45309"), 0.0)


# ---------------------------------------------------------------- 动态车辆层（屏幕坐标）

func _draw_agents() -> void:
	# 动态车辆层：画在静态地面层之上、静态建筑层之下。
	# 拆分前父层 _draw_all() 的顺序是「Pass 1 地面（含湖面波光与荷叶）→ 湖上游船与垂柳
	# → 自行车 → 汽车 → 行人 → Pass 2 建筑」，这里原样保留，
	# 因此车辆 / 自行车 / 行人重新被建筑正确遮挡（Task 4 的核心验收点）。
	var data: DataLoader = owner_view.data
	var state: GameState = owner_view.state
	if data == null or state == null or data.city_grid.is_empty():
		return
	_draw_water_ripples()
	_draw_boats()
	_draw_willow_sway()
	_draw_road_agents()
	_draw_owned_pulse_rings()


func _draw_owned_pulse_rings() -> void:
	# 己方据点脉冲光圈（Task 4 评审 Important：脉冲圈不能被冻结在静态建筑层里）。
	#
	# 拆分前父层 _draw_all() 的顺序是「车辆 → 行人 → Pass 2 建筑」，
	# 而光圈画在 Pass 2 里、每栋建筑绘制之前 —— 也就是「建筑之下、车辆之上」。
	# 动态车辆层正好落在这个等价位置：光圈画在这里既恢复了呼吸动画，
	# 又仍然被静态建筑层盖住（与基线的遮挡关系一致）。
	#
	# 几何与基线逐行一致：圈心取建筑基座中心的屏幕坐标，
	# 半宽/半高取 TILE_W / TILE_H × max(bw,bh) × 0.78 × 缩放，
	# 呼吸系数 1.0 + sin(_anim_t * 3.5) * 0.06，自有据点绿色、选中琥珀。
	var data: DataLoader = owner_view.data
	var state: GameState = owner_view.state
	if data == null or state == null or data.city_grid.is_empty():
		return
	var cam_zoom: float = owner_view.cam_zoom
	var _anim_t: float = owner_view._anim_t
	var sel_id: int = owner_view._selected_landmark_id
	var ring_ids: Dictionary = {}
	for s in state.owned_sites:
		ring_ids[int(s.get("landmark_id", -1))] = true
	if sel_id >= 0:
		ring_ids[sel_id] = true
	pulse_ring_count = 0
	last_pulse_scale = -1.0
	last_pulse_anim_t = _anim_t
	for rid in ring_ids.keys():
		var lm_id: int = int(rid)
		if not data.landmarks_by_id.has(lm_id):
			continue
		var lm: Dictionary = data.landmarks_by_id[lm_id]
		var lc: int = int(lm["col"])
		var lr: int = int(lm["row"])
		var bid: int = int((data.city_grid[lr][lc] as Array)[0])
		var bdef: Dictionary = data.block_defs.get(str(bid), {})
		var bw: int = maxi(1, int(bdef.get("width", 1)))
		var bh: int = maxi(1, int(bdef.get("height", 1)))
		var base_c: float = float(lc) + float(bw - 1) * 0.5
		var base_r: float = float(lr) + float(bh - 1) * 0.5
		var scr: Vector2 = owner_view._iso_to_screen(_grid_to_iso(base_c, base_r))
		var span: float = float(maxi(bw, bh))
		var fw: float = TILE_W * span * 0.78 * cam_zoom
		var fh: float = TILE_H * span * 0.78 * cam_zoom
		var pulse: float = 1.0 + sin(_anim_t * 3.5) * 0.06
		var ring_col: Color = ThemeFactory.COL_AMBER if lm_id == sel_id else ThemeFactory.COL_GREEN
		_draw_iso_diamond(scr, fw * 1.32 * pulse, fh * 1.32 * pulse, Color(ring_col.r, ring_col.g, ring_col.b, 0.22), ring_col)
		pulse_ring_count += 1
		last_pulse_scale = pulse


# ---------------------------------------------------------------- 动态顶层（屏幕坐标）

func _draw_top_layer() -> void:
	# 动态顶层：画在静态建筑层之上（地铁列车 / 铭牌 / 悬停卡 / 飘字 / 粒子都在这里）。
	# 拆分前这些内容都排在 Pass 2 建筑之后，顺序原样保留。
	var data: DataLoader = owner_view.data
	var state: GameState = owner_view.state
	if data == null or state == null or data.city_grid.is_empty():
		return
	var yr_cur: int = int(state.year)
	var u_stage: int = owner_view._urban_stage(yr_cur)
	var bold_font: Font = ThemeFactory.get_bold_font()

	# 未竣工地标的动态部分：黄色塔吊（缓慢摆动）+ 塔尖闪烁红航标
	# 静态主体（围挡 / 混凝土基座 / 蓝篷布）已随建筑进静态建筑层；塔吊与航标留在动态顶层才会动。
	_draw_construction_motion()
	# 十字路口双色红绿灯（随时间交替跳动；龙门架路牌与公交站亭属静态街景，已进静态建筑层）
	_draw_traffic_lights()

	# 2009+ 北京地铁 4 号线 / 中关村高架轨交走廊、玻璃拱顶高架站与穿梭银青列车（真实历史里程碑！）
	if yr_cur >= 2009:
		_draw_metro_trains(u_stage, bold_font)

	# 36×36 中关村五大片区路标水印（沿外围绿化带/湖畔大道摆放，与全部 22 处地标/空地铭牌零重叠）
	_draw_district_pills()

	# 极轻柔日光漂移云影 + 盘旋的北京白鸽群 + 千人小镇式空气光束微尘（日间/黄昏）
	_draw_cloud_shadows()
	_draw_pigeon_flocks()
	_draw_maquette_atmosphere()

	# 夜间轻柔深海蓝氛围罩（仅在夜间绘制，白天零开销，静态层不重绘）
	var night_amt: float = owner_view.get_night_intensity()
	if night_amt >= 0.02:
		draw_rect(Rect2(Vector2.ZERO, owner_view.size), Color(0.03, 0.07, 0.16, 0.28 * night_amt), true)

	# 四通道真实夜景（门厅光池 / 加班窗格 / 楼顶公司 LED 招牌）+ 探照灯飞艇 + 路灯光晕 + 悬停叠加
	_draw_maquette_night_lights()
	_draw_night_sky_spectacle()
	_draw_building_glow_overlays()
	_draw_street_lamp_glows()
	_draw_hover_overlay()

	# Pass 3 铭牌（纯享观景模式下仅悬停浮现，还原千人小镇零浮窗摄影感）→ Pass 4 悬停预览卡 → Pass 5 粒子与飘字
	_draw_nameplates()
	_draw_hover_card()
	_draw_particles_and_floaters()


func _draw_road_agents() -> void:
	# 城市 2.5D 立体等距车流 + 时代演化的北京自行车潮 + 广场湖畔行人
	var cam_zoom: float = owner_view.cam_zoom
	var size: Vector2 = owner_view.size
	var _anim_t: float = owner_view._anim_t
	var st: GameState = owner_view.state
	var u_stage: int = owner_view._urban_stage(int(st.year) if st != null else 1984)
	last_frame_brake_lights = 0
	var bike_limit: int = owner_view._bikes.size() if u_stage == 0 else (mini(18, owner_view._bikes.size()) if u_stage == 1 else (mini(10, owner_view._bikes.size()) if u_stage <= 3 else mini(6, owner_view._bikes.size())))
	for bi in range(bike_limit):
		var bk: Dictionary = owner_view._bikes[bi]
		var b_from: Vector2i = bk["cur"]
		var b_to: Vector2i = bk["nxt"]
		var b_step: Vector2i = b_to - b_from
		if b_step == Vector2i.ZERO:
			continue
		var b_pose: Dictionary = owner_view.sample_road_agent_pose(bk, 0.35)
		var b_pos: Vector2 = b_pose["pos"]
		var b_dir: Vector2 = b_pose["dir"]
		var b_ang: float = float(bk.get("angle", atan2(b_dir.y, b_dir.x)))
		var bp: Vector2 = owner_view._iso_to_screen(_grid_to_iso(b_pos.x, b_pos.y))
		if bp.x >= -30.0 and bp.x <= size.x + 30.0 and bp.y >= -30.0 and bp.y <= size.y + 30.0:
			_draw_iso_bicycle(bp, Vector2(cos(b_ang), sin(b_ang)), bk["col"])

	# 车辆数量与涂装随年代演化：80年代黄面的/军绿 → 90年代夏利红出租 → 2000+多彩私家车 → 2018+新能源白银青车流
	var car_limit: int = mini(8, owner_view._cars.size()) if u_stage == 0 else (mini(14, owner_view._cars.size()) if u_stage == 1 else owner_view._cars.size())
	var era_car_pal: Array = [Color("#EAB308"), Color("#4D5D4E"), Color("#E2E8F0"), Color("#334155")] if u_stage == 0 else ([Color("#DC2626"), Color("#EAB308"), Color("#F8FAFC"), Color("#2563EB")] if u_stage == 1 else ([Color("#F8FAFC"), Color("#38BDF8"), Color("#F59E0B"), Color("#EF4444"), Color("#10B981")] if u_stage <= 3 else [Color("#FFFFFF"), Color("#E0F2FE"), Color("#34D399"), Color("#38BDF8"), Color("#CBD5E1")]))
	for ci_car in range(car_limit):
		var car: Dictionary = owner_view._cars[ci_car]
		var c_from: Vector2i = car["cur"]
		var c_to: Vector2i = car["nxt"]
		var step_i: Vector2i = c_to - c_from
		if step_i == Vector2i.ZERO:
			continue
		var c_pose: Dictionary = owner_view.sample_road_agent_pose(car, 0.16)
		var c_pos: Vector2 = c_pose["pos"]
		var c_dir: Vector2 = c_pose["dir"]
		var c_ang: float = float(car.get("angle", atan2(c_dir.y, c_dir.x)))
		var cp: Vector2 = owner_view._iso_to_screen(_grid_to_iso(c_pos.x, c_pos.y))
		if cp.x < -40.0 or cp.x > size.x + 40.0 or cp.y < -40.0 or cp.y > size.y + 40.0:
			continue
		var car_c: Color = era_car_pal[ci_car % era_car_pal.size()]
		_draw_iso_car(c_pos.x, c_pos.y, c_ang, car_c, bool(car.get("is_bus", false)), bool(car.get("braking", false)))

	if cam_zoom >= 0.68:
		for ped in owner_view._pedestrians:
			var phome: Vector2 = ped["home"]
			var pamp: Vector2 = ped["amp"]
			var wt: float = _anim_t * float(ped["spd"]) + float(ped["phase"])
			var pgc: float = phome.x + sin(wt) * pamp.x
			var pgr: float = phome.y + cos(wt * 0.85) * pamp.y
			var pp_s: Vector2 = owner_view._iso_to_screen(_grid_to_iso(pgc, pgr))
			if pp_s.x >= -20.0 and pp_s.x <= size.x + 20.0 and pp_s.y >= -20.0 and pp_s.y <= size.y + 20.0:
				_draw_pedestrian(pp_s, ped["col"], absf(sin(wt * 4.5)))


func _draw_district_pills() -> void:
	# 五大片区地图级淡色水印大字（替代易碰撞白底胶囊，保留战略分区定位且不抢地标视线）
	var cam_zoom: float = owner_view.cam_zoom
	var size: Vector2 = owner_view.size
	var bold_font: Font = ThemeFactory.get_bold_font()
	if cam_zoom >= 0.44:
		var districts: Array = [
			{"c": -0.3, "r": 21.5, "txt": "西区 · 工业制造基地"},
			{"c": 29.0, "r": 2.5, "txt": "东北 · 学院路科研园"},
			{"c": 12.2, "r": -1.3, "txt": "中轴 · 海淀商办大道"},
			{"c": 34.4, "r": 21.0, "txt": "东南 · 核心电子卖场"},
			{"c": 18.0, "r": 35.0, "txt": "南区 · 科创拓展空地带"},
		]
		var fsz: int = clampi(int(round(19.0 * clampf(cam_zoom, 0.65, 1.25))), 14, 24)
		for dist_it in districts:
			var dp: Vector2 = owner_view._iso_to_screen(_grid_to_iso(float(dist_it["c"]), float(dist_it["r"])))
			if dp.x < 70.0 or dp.x > size.x - 90.0 or dp.y < 104.0 or dp.y > size.y - 96.0:
				continue
			var dt: String = String(dist_it["txt"])
			var dsz: Vector2 = bold_font.get_string_size(dt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
			var pos_t: Vector2 = Vector2(dp.x - dsz.x * 0.5, dp.y + dsz.y * 0.35)
			draw_string(bold_font, pos_t + Vector2(1.0, 1.0), dt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.96, 0.94, 0.89, 0.55))
			draw_string(bold_font, pos_t, dt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.067, 0.114, 0.200, 0.34))


func _draw_cloud_shadows() -> void:
	# 极轻柔日光漂移云影（增添鲜活城市气息）
	var size: Vector2 = owner_view.size
	var _anim_t: float = owner_view._anim_t
	for ci in range(3):
		var cx: float = fmod(_anim_t * (10.0 + float(ci) * 3.5) + float(ci) * 480.0, size.x + 360.0) - 180.0
		var cy: float = 120.0 + float(ci) * 210.0
		draw_circle(Vector2(cx, cy), 110.0, Color(1.0, 1.0, 1.0, 0.045))
		draw_circle(Vector2(cx + 68.0, cy + 12.0), 82.0, Color(1.0, 1.0, 1.0, 0.035))


func _draw_nameplates() -> void:
	# Pass 3: 两级清爽地标铭牌体系（己方/友商/悬停用高辨识深色行政标牌 + 短名；未入驻中立地标用低干扰半透深蓝微签）
	# 铭牌队列由静态建筑层产出（它才知道每座地标楼画在哪），队列里的锚点是「静态建筑层局部坐标」，
	# 这里换算回屏幕坐标再画 —— 铭牌必须留在动态顶层，否则悬停高亮与友商名次会陈旧。
	var state: GameState = owner_view.state
	var cam_zoom: float = owner_view.cam_zoom
	var size: Vector2 = owner_view.size
	var font: Font = ThemeFactory.get_cjk_font()
	var bold_font: Font = ThemeFactory.get_bold_font()
	var label_queue: Array = owner_view._building_label_queue.duplicate()
	var bldg_off: Vector2 = owner_view._layer_local_origin()
	# 悬停 / 选中实时参与排序：静态层不再感知悬停态，优先级必须由动态顶层现算
	label_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _label_priority(a) > _label_priority(b))
	var placed_pills: Array = []
	for lq in label_queue:
		var lm: Dictionary = lq["lm"]
		var owned: Dictionary = lq["owned"]
		var pos: Vector2 = (lq["pos"] as Vector2) + bldg_off
		var lid_chk: int = int(lm.get("id", -1))
		# 悬停态每帧重新判定：悬停已从静态层搬走（静态层不知道悬停），
		# 铭牌的高亮样式与优先级必须由动态顶层按当前悬停/选中状态实时算。
		var hovered: bool = (lid_chk == owner_view._hovered_landmark_id) or (lid_chk == owner_view._selected_landmark_id)
		# 纯享观景模式下收起全部非悬停浮窗铭牌，画面如千人小镇建筑摄影般纯粹
		if owner_view.diorama_mode and not hovered:
			continue
		var is_open_lbl: bool = bool(lq.get("open", true))
		# 未竣工 / 未入驻的地标：只有悬停或选中时才出铭牌（拆分前父层同此逻辑）
		if not is_open_lbl and not hovered:
			continue
		var rv_site: Dictionary = RivalAiSim.get_rival_site(state, lid_chk) if state != null else {}
		var prio: int = 4 if hovered else (3 if not owned.is_empty() else (2 if not rv_site.is_empty() else 1))
		var is_vac_lbl: bool = bool(lq.get("vacant", false))
		var full_name: String = String(lm.get("name", ""))
		var short_name: String = _short_landmark_name(full_name)
		var title: String = full_name if hovered else short_name
		if not is_open_lbl:
			title = "%s（%d年%s）" % [full_name, int(lm.get("open_year", 1987)), "挂牌" if is_vac_lbl else "竣工"]
		var flt_n: String = String(owner_view.active_filter)
		if not hovered and flt_n != "all":
			if flt_n == "own" and owned.is_empty():
				continue
			if flt_n == "vacant" and not (is_vac_lbl and is_open_lbl and owned.is_empty()):
				continue
			if flt_n == "rival" and rv_site.is_empty():
				continue
		# 缩放分级（LOD）：视野拉远时隐藏无归属中立楼铭牌，确保我方与劲敌版图一目了然
		if not hovered and owned.is_empty() and rv_site.is_empty() and not (is_vac_lbl and is_open_lbl) and cam_zoom < 0.78 and flt_n == "all":
			continue

		var style: StyleBoxFlat = owner_view._pill_style_muted
		var txt_col: Color = Color("#E8E1D0")
		var ptr_col: Color = Color(0.79, 0.59, 0.23, 0.65)
		var sub_pnl_txt: String = ""
		var sub_pnl_col: Color = ThemeFactory.COL_GOLD_LIGHT
		if hovered:
			style = owner_view._pill_style_hover
			txt_col = Color("#FFF9E8")
			ptr_col = ThemeFactory.COL_BRAND_GOLD_HI
		elif not owned.is_empty():
			var is_land_only: bool = String(owned.get("mode", "")) == "land_only"
			if is_land_only:
				title = "%s · 囤地(待建)" % short_name
				style = owner_view._pill_style_gold
				txt_col = ThemeFactory.COL_GOLD_LIGHT
				ptr_col = ThemeFactory.COL_GOLD
			else:
				var role_s: String = String(EstateSim.ROLE_LABELS.get(String(owned.get("role", "hq")), "据点")).replace("生产", "").replace("研发中心", "研发")
				var is_own_buy: bool = String(owned.get("mode", "")) == "owned"
				var tag: String = "自建" if is_own_buy and EstateSim.is_vacant_plot(lm) else ("自有★" if is_own_buy else "Lv.%d" % int(owned.get("level", 1)))
				title = "%s · %s(%s)" % [short_name, role_s, tag]
				style = owner_view._pill_style_gold if is_own_buy else owner_view._pill_style_owned
				txt_col = ThemeFactory.COL_GOLD_LIGHT
				ptr_col = ThemeFactory.COL_BRAND_GOLD_HI if is_own_buy else ThemeFactory.COL_GOLD
				var m_rent: int = int(owned.get("monthly_rent", 0))
				if is_own_buy:
					sub_pnl_txt = "自有免租"
					sub_pnl_col = Color("#7ED4A2")
				elif m_rent > 0:
					sub_pnl_txt = "月租 −%s" % ThemeFactory.fmt_compact_money(m_rent)
					sub_pnl_col = Color("#E8C46A")
		elif is_vac_lbl and is_open_lbl:
			title = "%s · ¥待拍" % short_name
			style = owner_view._pill_style_vacant
			txt_col = Color("#6B4E16")
			ptr_col = ThemeFactory.COL_BRAND_GOLD_LO
		elif not rv_site.is_empty():
			var rv_raw: String = String(rv_site.get("rival_name", "友商"))
			var rv_short: String = rv_raw.left(2) if rv_raw.length() >= 4 else rv_raw
			title = "%s · %s" % [short_name, rv_short]
			style = owner_view._pill_style_rival
			txt_col = Color("#FADBD5")
			ptr_col = ThemeFactory.COL_BRAND_CINNABAR

		var fsize: int = 12 if (hovered or prio >= 3) else 11
		var use_font: Font = bold_font if (hovered or prio >= 3) else font
		var tsz: Vector2 = use_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
		var pad_h: float = 9.0 if (hovered or prio >= 3) else 7.5
		var pill: Rect2 = Rect2(pos.x - tsz.x * 0.5 - pad_h, pos.y - tsz.y - 8.0, tsz.x + pad_h * 2.0, tsz.y + 8.0)
		if pill.position.y < 76.0 or pill.end.y > size.y - 84.0:
			continue

		# 全优先级防重叠避让（我方与友商标签若与更高优先级冲突则向上轻推 24px 或向下避让，确保友商不漏签）
		var overlaps: bool = false
		if not hovered:
			for prev_r in placed_pills:
				if (prev_r as Rect2).grow(4.0).intersects(pill):
					overlaps = true
					break
			if overlaps and prio >= 2:
				for dy_try in [-24.0, 22.0, -44.0]:
					var shifted: Rect2 = Rect2(pill.position.x, pill.position.y + dy_try, pill.size.x, pill.size.y)
					if shifted.position.y < 76.0 or shifted.end.y > size.y - 84.0:
						continue
					var still_hit: bool = false
					for prev_r2 in placed_pills:
						if (prev_r2 as Rect2).grow(3.0).intersects(shifted):
							still_hit = true
							break
					if not still_hit:
						pill = shifted
						overlaps = false
						break
		if overlaps and cam_zoom < 1.35:
			continue

		placed_pills.append(pill)
		draw_style_box(style, pill)
		# 精致图钉细杆 + 圆点锚标（商业策略游戏感）
		draw_line(Vector2(pos.x, pill.end.y), Vector2(pos.x, pill.end.y + 6.0), ptr_col, 1.5)
		draw_circle(Vector2(pos.x, pill.end.y + 6.0), 2.4, ptr_col)
		draw_string(use_font, Vector2(pill.position.x + pad_h, pill.position.y + tsz.y + 0.5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)
		if not sub_pnl_txt.is_empty() and not hovered and cam_zoom >= 0.62:
			var s_ts: Vector2 = bold_font.get_string_size(sub_pnl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var sp_r: Rect2 = Rect2(pill.get_center().x - s_ts.x * 0.5 - 5.0, pill.position.y - 16.0, s_ts.x + 10.0, 15.0)
			if sp_r.position.y >= 76.0:
				draw_rect(sp_r, Color(0.067, 0.114, 0.200, 0.88), true)
				draw_string(bold_font, Vector2(sp_r.position.x + 5.0, sp_r.position.y + 11.5), sub_pnl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, sub_pnl_col)

		var lid2: int = int(lm.get("id", -1))
		if owner_view._landmark_rects.has(lid2):
			# 命中矩形存的是静态建筑层局部坐标 → 铭牌胶囊（屏幕坐标）要先换算回去
			owner_view._landmark_rects[lid2] = (owner_view._landmark_rects[lid2] as Rect2).merge(Rect2(pill.position - bldg_off, pill.size))


func _label_priority(lq: Dictionary) -> int:
	# 铭牌优先级（悬停/选中 = 4，我方据点 = 3，友商据点 = 2，其余 = 1）。
	var lm: Dictionary = lq["lm"]
	var lid: int = int(lm.get("id", -1))
	if lid == owner_view._hovered_landmark_id or lid == owner_view._selected_landmark_id:
		return 4
	var owned: Dictionary = lq["owned"]
	if not owned.is_empty():
		return 3
	if owner_view.state != null and not RivalAiSim.get_rival_site(owner_view.state, lid).is_empty():
		return 2
	return 1


func _draw_hover_card() -> void:
	# Pass 4: 左下角悬浮悬停预览卡（在控制条上方）
	var data: DataLoader = owner_view.data
	var state: GameState = owner_view.state
	if data == null or state == null:
		return
	var size: Vector2 = owner_view.size
	var font: Font = ThemeFactory.get_cjk_font()
	var bold_font: Font = ThemeFactory.get_bold_font()
	var owned_by_lm: Dictionary = {}
	for s in state.owned_sites:
		owned_by_lm[int(s.get("landmark_id", -1))] = s
	if owner_view._hovered_landmark_id >= 0 and data.landmarks_by_id.has(owner_view._hovered_landmark_id):
		var hlm: Dictionary = data.landmarks_by_id[owner_view._hovered_landmark_id]
		var hown: Dictionary = owned_by_lm.get(owner_view._hovered_landmark_id, {})
		# 悬停预览卡就近贴合在所指建筑旁（自动左右翻转防出界），替代远距离左下角固定框
		var anchor_p: Vector2 = owner_view._iso_to_screen(_grid_to_iso(float(hlm.get("col", 14)), float(hlm.get("row", 10))))
		var cw: float = 336.0
		var ch: float = 98.0
		var cx: float = anchor_p.x + 42.0
		if cx + cw > size.x - 66.0:
			cx = anchor_p.x - cw - 42.0
		cx = clampf(cx, 16.0, maxf(16.0, size.x - cw - 66.0))
		var cy: float = clampf(anchor_p.y - ch * 0.5, 78.0, maxf(78.0, size.y - ch - 134.0))
		var card_r: Rect2 = Rect2(cx, cy, cw, ch)
		draw_style_box(owner_view._hover_card_style, card_r)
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
			var hrv: Dictionary = RivalAiSim.get_rival_site(state, owner_view._hovered_landmark_id) if state != null else {}
			var cta_s: String = "点击管理已入驻据点 →" if not hown.is_empty() else ("劲敌驻扎：%s · 点击买断清空 →" % String(hrv.get("rival_name", "")) if not hrv.is_empty() else "点击查看入驻 / 买断方案 →")
			draw_string(bold_font, card_r.position + Vector2(14, 88), cta_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#BE123C") if (hown.is_empty() and not hrv.is_empty()) else ThemeFactory.COL_PRIMARY)


func _draw_particles_and_floaters() -> void:
	# Pass 5b: 庆典与升级粒子烟花（零场景树节点开销，柔和重力抛物线）
	var cam_zoom: float = owner_view.cam_zoom
	var bold_font: Font = ThemeFactory.get_bold_font()
	for pt in owner_view._particles:
		var pa: float = clampf(1.0 - float(pt["age"]) / maxf(0.01, float(pt["ttl"])), 0.0, 1.0)
		var pp: Vector2 = owner_view._iso_to_screen(pt["iso"]) + (pt["off"] as Vector2) * cam_zoom
		var pc: Color = pt["col"]
		draw_circle(pp, float(pt["sz"]) * cam_zoom * (0.6 + pa * 0.6), Color(pc.r, pc.g, pc.b, pa))

	# Pass 5: 月度飘字胶囊（按序号保留独立垂直通道，彻底消除顶部钳制叠加）
	for fi in range(owner_view._floaters.size()):
		var fl: Dictionary = owner_view._floaters[fi]
		var prog: float = float(fl["age"]) / float(fl["ttl"])
		var fp: Vector2 = owner_view._iso_to_screen(fl["iso"]) + Vector2(128.0, float(fl.get("dy", -90.0)) + 26.0 - prog * 26.0)
		fp.y = maxf(168.0 + float(fi) * 34.0, fp.y)
		var col: Color = fl["color"]
		var a: float = clampf(1.35 - prog * 1.25, 0.0, 1.0)
		var txt: String = String(fl["text"])
		var ts: Vector2 = bold_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var fr: Rect2 = Rect2(fp.x - ts.x * 0.5 - 12, fp.y - ts.y - 5, ts.x + 24, ts.y + 12)
		owner_view._floater_box.bg_color = Color(1, 1, 1, 0.96 * a)
		owner_view._floater_box.border_color = Color(col.r, col.g, col.b, a)
		draw_style_box(owner_view._floater_box, fr)
		draw_string(bold_font, Vector2(fr.position.x + 12, fr.position.y + ts.y + 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col.r, col.g, col.b, a))


func _draw_water_ripples() -> void:
	# 湖面缓行白色波光 + 盛夏荷叶（拆分前位于 Pass 1 水格分支内；属动态内容，
	# 留在动态车辆层才会 shimmer，荷叶也随月份开合）
	var cam_zoom: float = owner_view.cam_zoom
	var size: Vector2 = owner_view.size
	var _anim_t: float = owner_view._anim_t
	var state: GameState = owner_view.state
	var m_cur: int = int(state.month) if state != null else 3
	var night_w: float = owner_view.get_night_intensity()
	for cell in owner_view._water_cells.keys():
		var cv: Vector2i = cell
		var c: int = cv.x
		var r: int = cv.y
		var ctr: Vector2 = owner_view._iso_to_screen(_grid_to_iso(float(c), float(r)))
		if ctr.x < -140.0 or ctr.x > size.x + 140.0 or ctr.y < -140.0 or ctr.y > size.y + 140.0:
			continue
		var wave: float = sin(_anim_t * 2.1 + float(c * 1.7 + r * 1.3)) * 2.8 * cam_zoom
		if night_w >= 0.12:
			# 夜间水面镜面霓虹/暖金建筑倒影与微光拉丝（复刻千人小镇镜面运河夜景）
			var ref_col: Color = Color(0.99, 0.85, 0.48, 0.34 * night_w) if ((c + r) % 2 == 0) else Color(0.45, 0.86, 0.98, 0.32 * night_w)
			draw_line(ctr + Vector2(-9.5 * cam_zoom + wave, -1.5 * cam_zoom), ctr + Vector2(8.0 * cam_zoom + wave, -1.5 * cam_zoom), ref_col, maxf(1.4, 2.2 * cam_zoom))
			draw_line(ctr + Vector2(-5.0 * cam_zoom - wave * 0.6, 2.5 * cam_zoom), ctr + Vector2(6.5 * cam_zoom - wave * 0.6, 2.5 * cam_zoom), Color(1.0, 0.92, 0.70, 0.22 * night_w), maxf(1.0, 1.5 * cam_zoom))
			# 临岸串灯微光
			if not owner_view._water_cells.has(Vector2i(c, r - 1)) or not owner_view._water_cells.has(Vector2i(c - 1, r)):
				var shore_p: Vector2 = ctr + Vector2(0.0, -TILE_H * 0.38 * cam_zoom)
				draw_circle(shore_p, 4.5 * cam_zoom, Color(1.0, 0.82, 0.42, 0.28 * night_w))
				draw_circle(shore_p, 1.6 * cam_zoom, Color(1.0, 0.96, 0.82, 0.85 * night_w))
		else:
			draw_line(ctr + Vector2(-8.0 * cam_zoom + wave, -1.0 * cam_zoom), ctr + Vector2(5.0 * cam_zoom + wave, -1.0 * cam_zoom), Color(0.88, 0.96, 1.0, 0.48), maxf(1.0, 1.3 * cam_zoom))
		# 荷叶与夏荷点缀（4–9 月长叶，6–8 月开花）
		if (c + r) % 2 == 0 and m_cur >= 4 and m_cur <= 9:
			draw_circle(ctr + Vector2(7.0 * cam_zoom, 3.0 * cam_zoom), 3.4 * cam_zoom, Color("#2E8B57", 0.78))
			if m_cur >= 6 and m_cur <= 8:
				draw_circle(ctr + Vector2(7.0 * cam_zoom, 2.6 * cam_zoom), 1.4 * cam_zoom, Color("#F9A8D4"))


func _draw_boats() -> void:
	# 湖面缓行白色游船与柔和 V 形水波（海淀公园大湖 & 未名学府湖）
	var sc: float = owner_view.cam_zoom
	var _anim_t: float = owner_view._anim_t
	var size: Vector2 = owner_view.size
	# 3. 湖面缓行白色游船与柔和 V 形水波（海淀公园大湖 & 未名学府湖）
	for boat_cfg in [
		{"c": 3.55 + sin(_anim_t * 0.35) * 0.45, "r": 3.75 + cos(_anim_t * 0.28) * 0.35, "dir": cos(_anim_t * 0.35)},
		{"c": 32.1 + cos(_anim_t * 0.31) * 0.45, "r": 3.55 + sin(_anim_t * 0.25) * 0.32, "dir": -sin(_anim_t * 0.31)},
	]:
		var bp: Vector2 = owner_view._iso_to_screen(_grid_to_iso(float(boat_cfg["c"]), float(boat_cfg["r"])))
		if bp.x > -30.0 and bp.x < size.x + 30.0 and bp.y > -30.0 and bp.y < size.y + 30.0:
			var sgn: float = 1.0 if float(boat_cfg["dir"]) >= 0.0 else -1.0
			draw_line(bp, bp + Vector2(-sgn * 7.5 * sc, -2.5 * sc), Color(1, 1, 1, 0.45), maxf(1.0, 1.2 * sc))
			draw_line(bp, bp + Vector2(-sgn * 7.5 * sc, 2.5 * sc), Color(1, 1, 1, 0.45), maxf(1.0, 1.2 * sc))
			draw_line(bp + Vector2(-3.5 * sc, 0), bp + Vector2(3.5 * sc, 0), Color("#F8FAFC"), maxf(2.0, 3.0 * sc))
			draw_line(bp + Vector2(-2.2 * sc, -1.2 * sc), bp + Vector2(2.2 * sc, -1.2 * sc), Color("#DC2626"), maxf(1.0, 1.4 * sc))


func _draw_willow_sway() -> void:
	# 湖畔垂柳细枝丝摇摆（垂柳枝干本体属静态地面层）
	var sc: float = owner_view.cam_zoom
	var _anim_t: float = owner_view._anim_t
	# 4. 湖畔垂柳细枝丝摇摆（垂柳枝干本体属静态地面层）
	if sc >= 0.55:
		for wp_cfg in [Vector2(4.45, 3.2), Vector2(2.15, 4.4), Vector2(30.2, 3.6), Vector2(33.3, 4.1), Vector2(30.8, 32.4)]:
			var wp: Vector2 = owner_view._iso_to_screen(_grid_to_iso(wp_cfg.x, wp_cfg.y))
			for lx in [-3.8, -1.2, 1.5, 3.8]:
				var sway_l: float = sin(_anim_t * 1.8 + wp_cfg.x + lx) * 1.0 * sc
				draw_line(wp + Vector2(lx * sc, -9.0 * sc), wp + Vector2(lx * sc + sway_l, -2.5 * sc), Color("#A3E635", 0.72), maxf(0.8, 1.1 * sc))


func _draw_iso_box(gc: float, gr: float, hc: float, hr: float, z0: float, z1: float, top_c: Color, right_c: Color, left_c: Color, outline_c: Color = Color(0, 0, 0, 0)) -> void:
	# 屏幕坐标版立体方盒（动态顶层沿用父层坐标系）
	draw_call_count += 1
	var n0: Vector2 = owner_view._iso_to_screen(_grid_to_iso(gc - hc, gr - hr)) + Vector2(0.0, -z0)
	var e0: Vector2 = owner_view._iso_to_screen(_grid_to_iso(gc + hc, gr - hr)) + Vector2(0.0, -z0)
	var s0: Vector2 = owner_view._iso_to_screen(_grid_to_iso(gc + hc, gr + hr)) + Vector2(0.0, -z0)
	var w0: Vector2 = owner_view._iso_to_screen(_grid_to_iso(gc - hc, gr + hr)) + Vector2(0.0, -z0)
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


func _draw_iso_oriented_box(gc: float, gr: float, fwd: Vector2, right: Vector2, half_l: float, half_w: float, z0: float, z1: float, top_c: Color, right_c: Color, left_c: Color, outline_c: Color = Color(0, 0, 0, 0)) -> void:
	draw_call_count += 1
	var ctr: Vector2 = Vector2(gc, gr)
	var df: Vector2 = fwd * half_l
	var dr: Vector2 = right * half_w
	# 屏幕顺时针顺序：bl → fl → fr → br（等距投影保定向，任意航向角均顺时针）
	var c0: Vector2 = ctr - df - dr
	var c1: Vector2 = ctr + df - dr
	var c2: Vector2 = ctr + df + dr
	var c3: Vector2 = ctr - df + dr
	var z_base: Vector2 = Vector2(0.0, -z0)
	var dz: Vector2 = Vector2(0.0, -(z1 - z0))
	var b0: Vector2 = owner_view._iso_to_screen(_grid_to_iso(c0.x, c0.y)) + z_base
	var b1: Vector2 = owner_view._iso_to_screen(_grid_to_iso(c1.x, c1.y)) + z_base
	var b2: Vector2 = owner_view._iso_to_screen(_grid_to_iso(c2.x, c2.y)) + z_base
	var b3: Vector2 = owner_view._iso_to_screen(_grid_to_iso(c3.x, c3.y)) + z_base
	var t0: Vector2 = b0 + dz
	var t1: Vector2 = b1 + dz
	var t2: Vector2 = b2 + dz
	var t3: Vector2 = b3 + dz
	var base_pts: Array = [b0, b1, b2, b3]
	var top_pts: Array = [t0, t1, t2, t3]
	for ei in range(4):
		var a_b: Vector2 = base_pts[ei]
		var b_b: Vector2 = base_pts[(ei + 1) % 4]
		if (b_b.x - a_b.x) < -0.01:
			var a_t: Vector2 = top_pts[ei]
			var b_t: Vector2 = top_pts[(ei + 1) % 4]
			var face_col: Color = right_c if (b_b.y - a_b.y) >= 0.0 else left_c
			draw_colored_polygon(PackedVector2Array([a_b, b_b, b_t, a_t]), face_col)
	draw_colored_polygon(PackedVector2Array([t0, t1, t2, t3]), top_c)
	if outline_c.a > 0.01:
		draw_polyline(PackedVector2Array([t0, t1, t2, t3, t0]), outline_c, 1.0, true)


func _draw_iso_car(gc: float, gr: float, angle: float, col: Color, is_bus: bool, is_braking: bool = false) -> void:
	var cam_zoom: float = owner_view.cam_zoom
	var fwd: Vector2 = Vector2(cos(angle), sin(angle))
	var right: Vector2 = Vector2(-fwd.y, fwd.x)
	var half_l: float = 0.29 if is_bus else 0.23
	var half_w: float = 0.13 if is_bus else 0.115
	var ctr: Vector2 = Vector2(gc, gr)

	# 1. 贴地柔影（随平滑航向角旋转，绝不穿帮）
	var sh_df: Vector2 = fwd * (half_l * 1.08)
	var sh_dr: Vector2 = right * (half_w * 1.08)
	var sh_off: Vector2 = Vector2(1.5 * cam_zoom, 2.0 * cam_zoom)
	var s0: Vector2 = ctr - sh_df - sh_dr
	var s1: Vector2 = ctr + sh_df - sh_dr
	var s2: Vector2 = ctr + sh_df + sh_dr
	var s3: Vector2 = ctr - sh_df + sh_dr
	draw_colored_polygon(PackedVector2Array([
		owner_view._iso_to_screen(_grid_to_iso(s0.x, s0.y)) + sh_off,
		owner_view._iso_to_screen(_grid_to_iso(s1.x, s1.y)) + sh_off,
		owner_view._iso_to_screen(_grid_to_iso(s2.x, s2.y)) + sh_off,
		owner_view._iso_to_screen(_grid_to_iso(s3.x, s3.y)) + sh_off,
	]), Color(0.05, 0.10, 0.18, 0.26))

	# 2. 下层车身主箱体（随航向角平滑旋转）
	var h_body: float = (6.6 if is_bus else 3.8) * cam_zoom
	var body_top: Color = col.lightened(0.14)
	var body_r: Color = col.darkened(0.18)
	var body_l: Color = col.darkened(0.32)
	_draw_iso_oriented_box(gc, gr, fwd, right, half_l, half_w, 0.8 * cam_zoom, h_body, body_top, body_r, body_l, Color(0.08, 0.14, 0.24, 0.35))

	# 3. 驾驶舱/风挡与车顶（轿车带引擎盖阶梯，中巴带蓝黑全景车窗带）
	var win_col: Color = Color("#1E3A5F")
	var win_hi: Color = Color("#38BDF8")
	if is_bus:
		var w_z0: float = 3.6 * cam_zoom
		var w_z1: float = 5.7 * cam_zoom
		_draw_iso_oriented_box(gc, gr, fwd, right, half_l * 0.94, half_w * 0.94, w_z0, w_z1, body_top, win_col, win_col.darkened(0.18))
		# 车顶空调小包
		_draw_iso_oriented_box(gc, gr, fwd, right, half_l * 0.45, half_w * 0.55, h_body, h_body + 1.4 * cam_zoom, Color("#E2E8F0"), Color("#CBD5E1"), Color("#94A3B8"))
	else:
		# 驾驶舱略向车尾偏移，留出前方引擎盖，车头方向一目了然
		var cab_ctr: Vector2 = ctr - fwd * 0.03
		var cab_hl: float = half_l * 0.54
		var cab_hw: float = half_w * 0.84
		var h_cab: float = h_body + 3.0 * cam_zoom
		_draw_iso_oriented_box(cab_ctr.x, cab_ctr.y, fwd, right, cab_hl, cab_hw, h_body, h_cab, body_top.lightened(0.08), win_col, win_col.darkened(0.16), Color(0.10, 0.18, 0.30, 0.35))
		# 前风挡亮蓝反光条（严格位于 +fwd 车头侧）
		var wf_base: Vector2 = cab_ctr + fwd * (half_l * 0.50)
		var wf_g1: Vector2 = wf_base - right * (half_w * 0.62)
		var wf_g2: Vector2 = wf_base + right * (half_w * 0.62)
		var wf_z: Vector2 = Vector2(0.0, -(h_body + 1.8 * cam_zoom))
		var wf_p1: Vector2 = owner_view._iso_to_screen(_grid_to_iso(wf_g1.x, wf_g1.y)) + wf_z
		var wf_p2: Vector2 = owner_view._iso_to_screen(_grid_to_iso(wf_g2.x, wf_g2.y)) + wf_z
		draw_line(wf_p1, wf_p2, win_hi, maxf(1.2, 1.8 * cam_zoom))

	# 4. 车头暖白大灯（+fwd）+ 夜间路面车灯光锥；仅在减速超过阈值时点亮车尾刹车红灯（-fwd）
	var night_car: float = owner_view.get_night_intensity()
	var light_r: float = maxf(1.2, 1.6 * cam_zoom)
	var lz: float = (2.4 if is_bus else 2.0) * cam_zoom
	var f_base: Vector2 = ctr + fwd * half_l
	var b_base: Vector2 = ctr - fwd * half_l
	var lat_v: Vector2 = right * (half_w * 0.55)
	if night_car >= 0.14:
		var beam_far: Vector2 = ctr + fwd * (half_l + (0.72 if is_bus else 0.56))
		var cone_p0: Vector2 = owner_view._iso_to_screen(_grid_to_iso((f_base - lat_v).x, (f_base - lat_v).y))
		var cone_p1: Vector2 = owner_view._iso_to_screen(_grid_to_iso((f_base + lat_v).x, (f_base + lat_v).y))
		var cone_p2: Vector2 = owner_view._iso_to_screen(_grid_to_iso((beam_far + right * (half_w * 1.45)).x, (beam_far + right * (half_w * 1.45)).y))
		var cone_p3: Vector2 = owner_view._iso_to_screen(_grid_to_iso((beam_far - right * (half_w * 1.45)).x, (beam_far - right * (half_w * 1.45)).y))
		draw_colored_polygon(PackedVector2Array([cone_p0, cone_p1, cone_p2, cone_p3]), Color(1.0, 0.94, 0.68, 0.22 * night_car))
	for sgn in [-1.0, 1.0]:
		var f_pt: Vector2 = f_base + lat_v * sgn
		var hl: Vector2 = owner_view._iso_to_screen(_grid_to_iso(f_pt.x, f_pt.y)) + Vector2(0.0, -lz)
		draw_circle(hl, light_r, Color("#FEF08A"))
		if is_braking:
			var b_pt: Vector2 = b_base + lat_v * sgn
			var tl: Vector2 = owner_view._iso_to_screen(_grid_to_iso(b_pt.x, b_pt.y)) + Vector2(0.0, -lz)
			draw_circle(tl, light_r * 1.85, Color(1.0, 0.14, 0.14, 0.42))
			draw_circle(tl, light_r * 1.02, Color("#FF2D2D"))
	if is_braking:
		brake_light_draw_count += 1
		last_frame_brake_lights += 1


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


func _draw_vacant_plot(base_c: float, base_r: float, _lm: Dictionary, owned_site: Dictionary, is_open: bool, highlight: bool) -> void:
	# 品牌化 2.5D 羊皮纸待拍地块（平整暖沙底 + 虚线鎏金界桩 + 清爽「¥」或私产金旗，零荧光绿噪点）
	var cam_zoom: float = owner_view.cam_zoom
	var ctr: Vector2 = _world_local(base_c, base_r)
	var fw: float = TILE_W * 1.66 * cam_zoom
	var fh: float = TILE_H * 1.66 * cam_zoom
	var owns_land: bool = not owned_site.is_empty()
	var fill_c: Color = Color(0.79, 0.59, 0.23, 0.34) if owns_land else (Color("#EFE6D2") if is_open else Color("#E5DDD0"))
	var rim_c: Color = ThemeFactory.COL_BRAND_GOLD_HI if highlight else (ThemeFactory.COL_GOLD if owns_land else (Color("#A9741C") if is_open else Color("#9A907E")))
	_draw_iso_diamond(ctr, fw, fh, fill_c, rim_c)
	_draw_iso_diamond(ctr, fw * 0.84, fh * 0.84, fill_c.darkened(0.03), Color(rim_c.r, rim_c.g, rim_c.b, 0.48))

	var sc: float = cam_zoom
	for corner in [Vector2(-0.58, -0.58), Vector2(0.58, -0.58), Vector2(0.58, 0.58), Vector2(-0.58, 0.58)]:
		var cp: Vector2 = _world_local(base_c + corner.x, base_r + corner.y)
		draw_line(cp, cp + Vector2(0, -6.5 * sc), Color("#FAF4E6"), maxf(1.2, 1.8 * sc))
		draw_circle(cp + Vector2(0, -7.0 * sc), maxf(1.4, 2.0 * sc), rim_c)

	# 地块中央极简品牌徽记：可拍画暖金「¥」圆章；已囤地画我方鎏金小旗
	if owns_land:
		var fp_b: Vector2 = ctr + Vector2(0.0, 2.0 * sc)
		var fp_t: Vector2 = fp_b + Vector2(0.0, -18.0 * sc)
		draw_line(fp_b, fp_t, Color("#F6EEDC"), maxf(1.5, 2.0 * sc))
		draw_colored_polygon(PackedVector2Array([
			fp_t,
			fp_t + Vector2(13.0 * sc, 4.0 * sc),
			fp_t + Vector2(0.0, 8.5 * sc),
		]), ThemeFactory.COL_GOLD)
	elif is_open:
		var badge_r: float = maxf(7.0, 10.5 * sc)
		draw_circle(ctr + Vector2(0, -2.0 * sc), badge_r, Color("#111D33"))
		draw_arc(ctr + Vector2(0, -2.0 * sc), badge_r, 0.0, TAU, 24, ThemeFactory.COL_GOLD, maxf(1.2, 1.6 * sc))
		var bf: Font = ThemeFactory.get_bold_font()
		var ysz: int = clampi(int(round(12.0 * sc)), 9, 15)
		var tw_y: float = bf.get_string_size("¥", HORIZONTAL_ALIGNMENT_LEFT, -1, ysz).x
		draw_string(bf, ctr + Vector2(-tw_y * 0.5, ysz * 0.32 - 2.0 * sc), "¥", HORIZONTAL_ALIGNMENT_LEFT, -1, ysz, ThemeFactory.COL_GOLD_LIGHT)


func _draw_iso_bicycle(p: Vector2, dir_g: Vector2, jacket_col: Color) -> void:
	var sc: float = owner_view.cam_zoom
	var raw_scr: Vector2 = Vector2((dir_g.x - dir_g.y) * 0.5, (dir_g.x + dir_g.y) * 0.25)
	var dir_scr: Vector2 = raw_scr.normalized() if raw_scr.length_squared() > 1e-6 else Vector2(1.0, 0.0)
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
	var sc: float = owner_view.cam_zoom
	var dy: float = -bob * 1.1 * sc
	draw_circle(p + Vector2(1.0 * sc, 1.0 * sc), maxf(1.3, 2.0 * sc), Color(0.06, 0.12, 0.20, 0.20))
	draw_line(p + Vector2(0, dy), p + Vector2(0, -4.6 * sc + dy), coat_col, maxf(1.7, 2.4 * sc))
	draw_circle(p + Vector2(0, -6.2 * sc + dy), maxf(1.2, 1.6 * sc), Color("#FDE6C4"))


func _draw_street_lamp(p: Vector2, is_modern: bool) -> void:
	draw_call_count += 1
	var sc: float = owner_view.cam_zoom
	var top_p: Vector2 = p + Vector2(0, -16.0 * sc)
	draw_line(p + Vector2(1.5 * sc, 0.5 * sc), p + Vector2(8.0 * sc, 3.5 * sc), Color(0.05, 0.10, 0.18, 0.16), maxf(1.0, 1.4 * sc))
	draw_line(p, top_p, Color("#475569"), maxf(1.2, 1.6 * sc))
	draw_line(top_p, top_p + Vector2(3.2 * sc, -0.8 * sc), Color("#64748B"), maxf(1.0, 1.3 * sc))
	# 千人小镇同款路灯小红旗点缀（在克制暖灰建筑群里极其出挑）
	var flag_p: Vector2 = p + Vector2(0, -10.5 * sc)
	draw_colored_polygon(PackedVector2Array([
		flag_p,
		flag_p + Vector2(-4.4 * sc, 1.2 * sc),
		flag_p + Vector2(0.0, 3.4 * sc),
	]), Color("#C83A32"))
	var lamp_c: Color = Color("#E0F2FE") if is_modern else Color("#FEF3C7")
	draw_circle(top_p + Vector2(3.5 * sc, -0.8 * sc), maxf(1.6, 2.1 * sc), lamp_c)


func _draw_mini_scaffold(gc: float, gr: float) -> void:
	# 城市街区有机生长前 1 年的迷你脚手架动工状态
	var cam_zoom: float = owner_view.cam_zoom
	var h_sc: float = 11.0 * cam_zoom
	_draw_iso_box_local(gc, gr, 0.28, 0.26, 0.0, 2.2 * cam_zoom, Color("#CBD5E1"), Color("#94A3B8"), Color("#64748B"))
	_draw_iso_box_local(gc, gr, 0.22, 0.20, 2.2 * cam_zoom, h_sc, Color(0.95, 0.72, 0.22, 0.42), Color(0.85, 0.55, 0.12, 0.50), Color(0.72, 0.44, 0.08, 0.55), Color("#F59E0B"))


func _draw_traffic_lights() -> void:
	# 十字路口双色红绿灯（随时间交替跳动）
	# 龙门架路牌与公交站亭属静态街景，已随静态建筑层绘制（_draw_streetscape_static）。
	var sc: float = owner_view.cam_zoom
	var size: Vector2 = owner_view.size
	if sc >= 0.62:
		var _anim_t: float = owner_view._anim_t
		var phase_ns: bool = fmod(_anim_t, 6.0) < 3.0
		for ix in [Vector2(5, 13), Vector2(13, 13), Vector2(21, 13), Vector2(13, 21), Vector2(21, 21)]:
			var sp_n: Vector2 = owner_view._iso_to_screen(_grid_to_iso(ix.x - 0.45, ix.y - 0.45))
			if sp_n.x < -20.0 or sp_n.x > size.x + 20.0 or sp_n.y < -20.0 or sp_n.y > size.y + 20.0:
				continue
			draw_line(sp_n, sp_n + Vector2(0, -13.0 * sc), Color("#334155"), maxf(1.2, 1.6 * sc))
			draw_rect(Rect2(sp_n.x - 2.2 * sc, sp_n.y - 16.5 * sc, 4.4 * sc, 5.2 * sc), Color("#0F172A"), true)
			draw_circle(sp_n + Vector2(0, -14.8 * sc), maxf(1.1, 1.4 * sc), Color("#22C55E") if phase_ns else Color("#EF4444"))


func _draw_metro_trains(u_stage: int, bold_font: Font) -> void:
	# 2009+ 北京地铁 4 号线中关村北/东外环高架轻轨、玻璃拱顶高架站与动态 3 节编组列车
	# （整条高架走廊都在动态顶层：列车必须画在建筑之上，与拆分前的父层顺序一致）
	var sc: float = owner_view.cam_zoom
	var _anim_t: float = owner_view._anim_t
	var rail_z: float = 14.0 * sc
	var deck_c: Color = Color("#CBD5E1")
	var pier_c: Color = Color("#64748B")
	var line_c: Color = Color("#0EA5E9") if u_stage >= 4 else Color("#0D9488")

	# 东北外环高架桥段 1：r = 0.25, c = 5..29
	var n_a: Vector2 = owner_view._iso_to_screen(_grid_to_iso(5.0, 0.25)) + Vector2(0, -rail_z)
	var n_b: Vector2 = owner_view._iso_to_screen(_grid_to_iso(29.0, 0.25)) + Vector2(0, -rail_z)
	for pc in [6.0, 11.0, 16.0, 21.0, 26.0]:
		var pb_bot: Vector2 = owner_view._iso_to_screen(_grid_to_iso(pc, 0.25))
		draw_circle(pb_bot + Vector2(2.0 * sc, 1.5 * sc), 3.6 * sc, Color(0.05, 0.10, 0.18, 0.22))
		draw_line(pb_bot, pb_bot + Vector2(0, -rail_z), pier_c, maxf(1.8, 2.6 * sc))
	draw_line(n_a + Vector2(0, 3.0 * sc), n_b + Vector2(0, 3.0 * sc), Color(0.05, 0.11, 0.20, 0.18), maxf(3.0, 5.0 * sc))
	draw_line(n_a, n_b, deck_c, maxf(3.2, 5.2 * sc))
	draw_line(n_a + Vector2(0, -1.6 * sc), n_b + Vector2(0, -1.6 * sc), line_c, maxf(1.2, 1.8 * sc))

	# 玻璃拱顶高架站 1：中关村站 (14.2, 0.25)
	_draw_iso_box(14.2, 0.25, 1.35, 0.42, rail_z - 1.0 * sc, rail_z + 10.5 * sc, Color(0.38, 0.80, 0.96, 0.78), Color(0.14, 0.56, 0.78, 0.85), Color(0.08, 0.42, 0.62, 0.88), Color("#E0F2FE", 0.85))

	# 动态穿梭 3 节编组地铁列车（沿北线平稳往返）
	var train_u: float = 0.5 + 0.44 * sin(_anim_t * 0.26)
	var train_c: float = lerpf(6.5, 27.5, train_u)
	for car_idx in range(-1, 2):
		var seg_c: float = train_c + float(car_idx) * 0.92
		_draw_iso_box(seg_c, 0.25, 0.42, 0.16, rail_z + 1.0 * sc, rail_z + 6.5 * sc, Color("#F8FAFC"), line_c, line_c.darkened(0.22), Color("#0F172A", 0.35))

	# 东南外环高架桥段 2：c = 34.75, r = 5..29
	var e_a: Vector2 = owner_view._iso_to_screen(_grid_to_iso(34.75, 5.0)) + Vector2(0, -rail_z)
	var e_b: Vector2 = owner_view._iso_to_screen(_grid_to_iso(34.75, 29.0)) + Vector2(0, -rail_z)
	for pr in [6.0, 11.0, 16.0, 21.0, 26.0]:
		var pe_bot: Vector2 = owner_view._iso_to_screen(_grid_to_iso(34.75, pr))
		draw_circle(pe_bot + Vector2(2.0 * sc, 1.5 * sc), 3.6 * sc, Color(0.05, 0.10, 0.18, 0.22))
		draw_line(pe_bot, pe_bot + Vector2(0, -rail_z), pier_c, maxf(1.8, 2.6 * sc))
	draw_line(e_a + Vector2(0, 3.0 * sc), e_b + Vector2(0, 3.0 * sc), Color(0.05, 0.11, 0.20, 0.18), maxf(3.0, 5.0 * sc))
	draw_line(e_a, e_b, deck_c, maxf(3.2, 5.2 * sc))
	draw_line(e_a + Vector2(0, -1.6 * sc), e_b + Vector2(0, -1.6 * sc), line_c, maxf(1.2, 1.8 * sc))

	# 玻璃拱顶高架站 2：海淀黄庄站 (34.75, 17.0)
	_draw_iso_box(34.75, 17.0, 0.42, 1.35, rail_z - 1.0 * sc, rail_z + 10.5 * sc, Color(0.38, 0.80, 0.96, 0.78), Color(0.14, 0.56, 0.78, 0.85), Color(0.08, 0.42, 0.62, 0.88), Color("#E0F2FE", 0.85))

	var train2_u: float = 0.5 + 0.44 * cos(_anim_t * 0.22 + 1.2)
	var train2_r: float = lerpf(6.5, 27.5, train2_u)
	for car_idx2 in range(-1, 2):
		var seg_r: float = train2_r + float(car_idx2) * 0.92
		_draw_iso_box(34.75, seg_r, 0.16, 0.42, rail_z + 1.0 * sc, rail_z + 6.5 * sc, Color("#F8FAFC"), line_c, line_c.darkened(0.22), Color("#0F172A", 0.35))

	# 地铁站名标牌统一在两段高架与编组列车之上置顶绘制，杜绝轨道/列车切字
	if sc >= 0.48:
		var st1_p: Vector2 = owner_view._iso_to_screen(_grid_to_iso(14.2, 0.25)) + Vector2(0, -rail_z - 16.0 * sc)
		var st1_s: String = "M4 中关村站"
		var st1_w: float = bold_font.get_string_size(st1_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var st1_r: Rect2 = Rect2(st1_p.x - st1_w * 0.5 - 6.0, st1_p.y - 12.0, st1_w + 12.0, 16.0)
		draw_rect(st1_r, Color("#0C4A6E", 0.94), true)
		draw_rect(st1_r, Color("#38BDF8"), false, 1.0)
		draw_string(bold_font, st1_r.position + Vector2(6.0, 11.5), st1_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#E0F2FE"))

		var st2_p: Vector2 = owner_view._iso_to_screen(_grid_to_iso(34.75, 17.0)) + Vector2(-8.0, -rail_z - 22.0 * sc)
		var st2_s: String = "M4 海淀黄庄"
		var st2_w: float = bold_font.get_string_size(st2_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var st2_r: Rect2 = Rect2(st2_p.x - st2_w * 0.5 - 6.0, st2_p.y - 12.0, st2_w + 12.0, 16.0)
		draw_rect(st2_r, Color("#0C4A6E", 0.94), true)
		draw_rect(st2_r, Color("#38BDF8"), false, 1.0)
		draw_string(bold_font, st2_r.position + Vector2(6.0, 11.5), st2_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#E0F2FE"))


func _draw_pigeon_flocks() -> void:
	# 盘旋于中关村晴空的 2 群北京白鸽（柔和 V 字队形 + 地面微影）
	var sc: float = owner_view.cam_zoom
	var size: Vector2 = owner_view.size
	var _anim_t: float = owner_view._anim_t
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


func _draw_building_glow_overlays() -> void:
	# 地标楼顶的 LED 航标灯与电子卖场顶部流光霓虹条（会呼吸闪烁 → 属动态内容）。
	# 锚点由静态建筑层产出（它才知道每座楼画在哪），这里只画发光点，不重画整栋楼。
	var glow_queue: Array = owner_view._building_glow_queue
	if glow_queue.is_empty():
		return
	var bldg_off: Vector2 = owner_view._layer_local_origin()
	var cam_zoom: float = owner_view.cam_zoom
	var _anim_t: float = owner_view._anim_t
	var hov_id: int = owner_view._hovered_landmark_id
	var sel_id: int = owner_view._selected_landmark_id
	for g in glow_queue:
		var gid: int = int(g["id"])
		# 悬停/选中的地标楼整体抬升，发光点跟着抬
		var lift_y: float = -GameFeelConfig.MAP_HOVER_LIFT_PX * cam_zoom if (gid == hov_id or gid == sel_id) else 0.0
		if g.has("led"):
			var led_p: float = 0.55 + 0.45 * sin(_anim_t * 3.2 + float(gid))
			var top_pt: Vector2 = (g["led"] as Vector2) + bldg_off + Vector2(0.0, lift_y)
			var led_r: float = float(g["led_r"])
			draw_circle(top_pt, led_r, Color(0.22, 0.74, 0.97, 0.35 * led_p))
			draw_circle(top_pt, led_r * (1.4 / 3.0), Color(0.95, 0.98, 1.0, 0.9 * led_p))
		if g.has("neon"):
			var m_pulse: float = 0.65 + 0.35 * sin(_anim_t * 2.4 + float(gid) * 1.3)
			var neon_p: Vector2 = (g["neon"] as Vector2) + bldg_off + Vector2(0.0, lift_y)
			var neon_col: Color = g["neon_col"]
			var sign_c: Color = Color(neon_col.r, neon_col.g, neon_col.b, 0.85 * m_pulse)
			var nw: float = float(g["neon_w"])
			draw_line(Vector2(neon_p.x - nw, neon_p.y), Vector2(neon_p.x + nw, neon_p.y), sign_c, maxf(1.5, 2.2 * cam_zoom))


func _draw_maquette_atmosphere() -> void:
	# 复刻千人小镇 city-light.js 空气感：日间/黄昏 3 道极柔斜向丁达尔光束 + 缓慢漂浮光尘星芒
	var night: float = owner_view.get_night_intensity()
	var day_strength: float = clampf(1.0 - night * 1.25, 0.0, 1.0)
	var twilight: float = 4.0 * night * (1.0 - night)
	var str_v: float = maxf(day_strength * 0.55, twilight * 0.85)
	if str_v < 0.04:
		return
	var sz: Vector2 = owner_view.size
	var t: float = owner_view._anim_t
	var drift: float = sin(t * 0.09) * sz.x * 0.015
	var shaft_c: Color = Color(1.0, 0.94, 0.78, 0.055 * str_v).lerp(Color(1.0, 0.76, 0.45, 0.075 * str_v), twilight)
	for sh_cfg in [[0.38, 0.055], [0.64, 0.042], [0.88, 0.068]]:
		var ex: float = sz.x * float(sh_cfg[0]) + drift
		var w_half: float = sz.x * float(sh_cfg[1])
		var ox: float = sz.x * 0.12
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox - w_half * 0.12, -20.0),
			Vector2(ox + w_half * 0.12, -20.0),
			Vector2(ex + w_half, sz.y + 20.0),
			Vector2(ex - w_half, sz.y + 20.0),
		]), shaft_c)
	for m in owner_view._light_motes:
		var ph: float = float(m["phase"])
		var mx: float = sz.x * float(m["nx"]) + sin(t * 0.18 + ph) * 14.0
		var my: float = sz.y * float(m["ny"]) + cos(t * 0.24 + ph) * 10.0
		var pulse: float = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(t * 0.72 + ph), 2.5)
		var ma: float = pulse * str_v * 0.55
		if ma < 0.03:
			continue
		var mr: float = float(m["r"])
		var mcol: Color = Color(1.0, 0.86, 0.52) if bool(m["warm"]) else Color(0.55, 0.88, 0.96)
		draw_circle(Vector2(mx, my), mr * 2.2, Color(mcol.r, mcol.g, mcol.b, ma * 0.28))
		draw_circle(Vector2(mx, my), mr * 0.55, Color(1.0, 0.98, 0.90, minf(1.0, ma * 1.4)))
		if bool(m["star"]):
			var sl: float = mr * 1.7
			draw_line(Vector2(mx - sl, my), Vector2(mx + sl, my), Color(1.0, 0.97, 0.85, ma * 0.85), 1.0)
			draw_line(Vector2(mx, my - sl), Vector2(mx, my + sl), Color(1.0, 0.97, 0.85, ma * 0.85), 1.0)


func _draw_maquette_night_lights() -> void:
	# 四通道真实建筑夜景：门厅光池 (entry) + 真实活跃度驱动加班窗格 (room) + 楼顶公司 LED 招牌 (decoration)
	var night: float = owner_view.get_night_intensity()
	if night < 0.10:
		return
	var nq: Array = owner_view._building_night_queue
	if nq.is_empty():
		return
	var st: GameState = owner_view.state
	var sc: float = owner_view.cam_zoom
	var bldg_off: Vector2 = owner_view._layer_local_origin()
	var view_sz: Vector2 = owner_view.size
	var bold_font: Font = ThemeFactory.get_bold_font()
	var hov_id: int = owner_view._hovered_landmark_id
	var sel_id: int = owner_view._selected_landmark_id
	var has_rd: bool = st != null and not st.active_projects.is_empty()
	var staff_n: int = st.staff.size() if st != null else 0

	for it in nq:
		var lid: int = int(it["id"])
		var lift_y: float = -GameFeelConfig.MAP_HOVER_LIFT_PX * sc if (lid == hov_id or lid == sel_id) else 0.0
		var ctr: Vector2 = (it["ctr"] as Vector2) + bldg_off + Vector2(0.0, lift_y)
		if ctr.x < -120.0 or ctr.x > view_sz.x + 120.0 or ctr.y < -160.0 or ctr.y > view_sz.y + 120.0:
			continue
		var sw: float = float(it["span_w"])
		var sh: float = float(it["span_h"])
		var top_y: float = float(it["top_y"]) + bldg_off.y + lift_y
		var is_pl: bool = bool(it["is_player"])
		var is_rv: bool = bool(it["is_rival"])

		# 1. entry 通道：楼底门厅暖白光池（市政底线微光）
		draw_circle(ctr + Vector2(0.0, 2.0 * sc), maxf(8.0, sw * 0.55), Color(1.0, 0.88, 0.58, 0.16 * night))

		# 2. room 通道：按真实入驻与研发加班状态点亮错落暖黄室内窗格（绝不做无脑满屏假亮灯）
		var lit_ratio: float = 0.72 if (is_pl and (has_rd or staff_n >= 3)) else (0.52 if (is_pl or is_rv) else 0.24)
		var rows_w: int = clampi(int(it["floors"]) / 4, 2, 5)
		var cols_w: int = 3 if sc >= 0.65 else 2
		for r_i in range(rows_w):
			for c_i in range(cols_w):
				var h_val: float = float((lid * 37 + r_i * 17 + c_i * 29) % 100) / 100.0
				if h_val > lit_ratio:
					continue
				var wx: float = ctr.x + (float(c_i) - float(cols_w - 1) * 0.5) * (sw * 0.42)
				var wy: float = top_y + sh * (0.20 + float(r_i) * 0.18)
				var wc: Color = Color(1.0, 0.90, 0.56, 0.78 * night) if ((r_i + c_i) % 3 != 0) else Color(0.68, 0.91, 1.0, 0.65 * night)
				draw_rect(Rect2(wx - 2.2 * sc, wy - 1.5 * sc, 4.4 * sc, 2.8 * sc), wc, true)

		# 3. decoration 通道：招牌上楼体！（我方公司鎏金 LED 铭牌 / 电子卖场与友商发光灯箱）
		var stxt: String = String(it.get("sign_txt", ""))
		if not stxt.is_empty() and sc >= 0.58:
			var scol: Color = it["sign_col"]
			var fsz: int = clampi(int(round(9.5 * sc)), 8, 12)
			var tsz: Vector2 = bold_font.get_string_size(stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
			var box_r: Rect2 = Rect2(ctr.x - tsz.x * 0.5 - 4.0, top_y - 2.0 * sc, tsz.x + 8.0, tsz.y + 3.0)
			draw_rect(box_r.grow(2.5), Color(scol.r, scol.g, scol.b, 0.18 * night), true)
			draw_rect(box_r, Color(0.05, 0.09, 0.18, 0.86 * night), true)
			draw_rect(box_r, Color(scol.r, scol.g, scol.b, 0.92 * night), false, 1.0)
			draw_string(bold_font, Vector2(box_r.position.x + 4.0, box_r.position.y + tsz.y - 0.5), stxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(scol.r, scol.g, scol.b, minf(1.0, 0.96 * night)))


func _draw_night_sky_spectacle() -> void:
	# 复刻千人小镇夜景彩蛋：2 道缓缓摇曳的夜空探照光束 + 巡航中关村发光飞艇
	var night: float = owner_view.get_night_intensity()
	if night < 0.35:
		return
	var n_a: float = clampf((night - 0.35) / 0.65, 0.0, 1.0)
	var sz: Vector2 = owner_view.size
	var t: float = owner_view._anim_t
	var bold_font: Font = ThemeFactory.get_bold_font()

	# 1. 两道从海淀核心大厦向上扫射的柔光探照灯
	for si in range(2):
		var bx: float = sz.x * (0.28 if si == 0 else 0.72)
		var by: float = sz.y * 0.62
		var ang: float = -PI * 0.5 + sin(t * (0.42 + float(si) * 0.13) + float(si) * 2.1) * 0.34
		var tip: Vector2 = Vector2(bx + cos(ang) * sz.y * 0.72, by + sin(ang) * sz.y * 0.72)
		var perp: Vector2 = Vector2(-sin(ang), cos(ang)) * 34.0
		var beam_c: Color = Color(0.68, 0.90, 1.0, 0.08 * n_a) if si == 0 else Color(1.0, 0.88, 0.56, 0.08 * n_a)
		draw_colored_polygon(PackedVector2Array([Vector2(bx - 3.0, by), Vector2(bx + 3.0, by), tip + perp, tip - perp]), beam_c)

	# 2. 巡航中关村发光飞艇（承载公司名流光横幅，带探照灯光锥）
	var ax: float = fmod(t * 18.0 + 220.0, sz.x + 260.0) - 130.0
	var ay: float = 112.0 + sin(t * 0.65) * 10.0
	var ap: Vector2 = Vector2(ax, ay)
	# 飞艇下照探照光束
	draw_colored_polygon(PackedVector2Array([
		ap + Vector2(-4.0, 8.0),
		ap + Vector2(4.0, 8.0),
		ap + Vector2(36.0, 118.0),
		ap + Vector2(-36.0, 118.0),
	]), Color(0.98, 0.92, 0.68, 0.09 * n_a))
	# 艇身椭圆近似（双圆+矩形）与尾翼
	var hull_c: Color = Color(0.14, 0.22, 0.36, 0.92 * n_a)
	var hull_hi: Color = Color(0.95, 0.76, 0.32, 0.90 * n_a)
	draw_colored_polygon(PackedVector2Array([
		ap + Vector2(-28.0, -7.0), ap + Vector2(-18.0, 0.0), ap + Vector2(-28.0, 7.0),
	]), Color(0.75, 0.22, 0.20, 0.90 * n_a))
	draw_rect(Rect2(ap.x - 19.0, ap.y - 8.5, 38.0, 17.0), hull_c, true)
	draw_circle(ap + Vector2(-18.0, 0.0), 8.5, hull_c)
	draw_circle(ap + Vector2(18.0, 0.0), 8.5, hull_c)
	draw_line(ap + Vector2(-16.0, 0.0), ap + Vector2(16.0, 0.0), hull_hi, 2.0)
	draw_circle(ap + Vector2(25.0, 0.0), 2.2, Color(1.0, 0.35, 0.30, 0.95 * n_a))
	var cname_air: String = owner_view.state.company_name.left(4) if owner_view.state != null else "中关村"
	var tw_a: float = bold_font.get_string_size(cname_air, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	draw_string(bold_font, Vector2(ap.x - tw_a * 0.5, ap.y + 3.0), cname_air, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.95, 0.76, 0.95 * n_a))


func _draw_street_lamp_glows() -> void:
	# 夜间路灯光晕（动态顶层按 night 强度绘制；静态建筑层只产出灯位，绝不因昼夜重绘）
	lamp_glow_draw_count = 0
	var lamp_queue: Array = owner_view._street_lamp_queue
	if lamp_queue.is_empty():
		return
	var night: float = owner_view.get_night_intensity()
	if night < 0.04:
		return
	var view_sz: Vector2 = owner_view.size
	var bldg_off: Vector2 = owner_view._layer_local_origin()
	var sc: float = owner_view.cam_zoom
	var r_outer: float = GameFeelConfig.LAMP_GLOW_RADIUS_OUTER * sc
	var r_inner: float = GameFeelConfig.LAMP_GLOW_RADIUS_INNER * sc
	var a_outer: float = GameFeelConfig.LAMP_GLOW_ALPHA_MAX * 0.45 * night
	var a_inner: float = GameFeelConfig.LAMP_GLOW_ALPHA_MAX * night
	var a_core: float = minf(0.95, 0.85 * night)
	for lp in lamp_queue:
		var sp: Vector2 = (lp["pos"] as Vector2) + bldg_off
		if sp.x < -r_outer or sp.x > view_sz.x + r_outer or sp.y < -r_outer or sp.y > view_sz.y + r_outer:
			continue
		var is_mod: bool = bool(lp.get("is_modern", false))
		var glow_col: Color = Color(0.82, 0.94, 1.0) if is_mod else Color(1.0, 0.84, 0.48)
		var core_col: Color = Color(0.95, 0.99, 1.0) if is_mod else Color(1.0, 0.95, 0.78)
		draw_circle(sp, r_outer, Color(glow_col.r, glow_col.g, glow_col.b, a_outer))
		draw_circle(sp, r_inner, Color(glow_col.r, glow_col.g, glow_col.b, a_inner))
		draw_circle(sp, maxf(1.8, 2.6 * sc), Color(core_col.r, core_col.g, core_col.b, a_core))
		lamp_glow_draw_count += 1


func _draw_hover_overlay() -> void:
	# 悬停提亮与抬升叠加（Task 3 评审追加要求 ①）。
	# 静态建筑层不再感知悬停态 —— 悬停变化不再触发整层重烘（每次悬停变化曾触发一次约 23.6ms），
	# 悬停的视觉反馈全部由动态顶层每帧叠加：楼体贴图提亮 + 抬升 3px。
	var data: DataLoader = owner_view.data
	var state: GameState = owner_view.state
	if data == null or state == null:
		return
	var hov_id: int = owner_view._hovered_landmark_id
	if hov_id < 0 or not data.landmarks_by_id.has(hov_id):
		return
	# 已选中的地标由静态层烘焙（抬升 + 提亮），不再叠加，避免二次绘制；
	# 琥珀脉冲圈是动态内容，由动态车辆层每帧画（_draw_owned_pulse_rings）。
	if hov_id == owner_view._selected_landmark_id:
		return
	var lm: Dictionary = data.landmarks_by_id[hov_id]
	var cam_zoom: float = owner_view.cam_zoom
	var lc: int = int(lm["col"])
	var lr: int = int(lm["row"])
	var bid: int = int((data.city_grid[lr][lc] as Array)[0])
	var bdef: Dictionary = data.block_defs.get(str(bid), {})
	var bw: int = maxi(1, int(bdef.get("width", 1)))
	var bh: int = maxi(1, int(bdef.get("height", 1)))
	var base_c: float = float(lc) + float(bw - 1) * 0.5
	var base_r: float = float(lr) + float(bh - 1) * 0.5
	var scr: Vector2 = owner_view._iso_to_screen(_grid_to_iso(base_c, base_r))
	var fh: float = TILE_H * float(maxi(bw, bh)) * 0.78 * cam_zoom
	var lift_y: float = -GameFeelConfig.MAP_HOVER_LIFT_PX * cam_zoom
	var owned_site: Dictionary = EstateSim.get_site_by_landmark(state, hov_id)
	var is_vac_plot: bool = EstateSim.is_vacant_plot(lm)
	var vac_built: bool = is_vac_plot and (not owned_site.is_empty()) and String(owned_site.get("mode", "")) == "owned"
	if is_vac_plot and not vac_built:
		# 待拍储备空地：静态层画的是常态描边，悬停时叠一圈高亮描边
		_draw_iso_diamond(scr, TILE_W * 1.70 * cam_zoom, TILE_H * 1.70 * cam_zoom, Color(0, 0, 0, 0), ThemeFactory.COL_PRIMARY)
		return
	if not EstateSim.is_landmark_open(lm, state.year):
		# 未竣工工地：同样叠一圈高亮描边
		_draw_iso_diamond(scr, TILE_W * 1.66 * cam_zoom, TILE_H * 1.66 * cam_zoom, Color(0, 0, 0, 0), ThemeFactory.COL_PRIMARY)
		return
	var built_r_key: String = String(owned_site.get("role", "")) if vac_built else ""
	var tex: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm, built_r_key)
	if tex == null:
		return
	var floor_scale: float = clampf(0.84 + float(int(lm.get("floors", 12))) * 0.014, 0.88, 1.22)
	var sprite_sz: float = 136.0 * floor_scale * cam_zoom
	var dst_r: Rect2 = Rect2(scr.x - sprite_sz * 0.5, scr.y - sprite_sz * 0.78 + fh * 0.30 + lift_y, sprite_sz, sprite_sz)
	draw_texture_rect(tex, dst_r, false, Color(1.10, 1.10, 1.10, 1.0))


func _draw_context_block(gc: float, gr: float, bid: int, u_stage: int = 1) -> void:
	# 随五大时代演化的北京中关村街区建筑：
	# Stage 0 (80s): 1-2层红砖灰瓦平房小院 | Stage 1 (90s): 3-4层贴砖商住楼
	# Stage 2 (00s): 5-6层玻璃幕墙中高层 | Stage 3 (10s): 7-8层科创园大厦 | Stage 4 (20s): 9-11层流光AI塔楼
	var cam_zoom: float = owner_view.cam_zoom
	var top_c: Color = Color("#EDF2F7")
	var r_c: Color = Color("#CBD5E1")
	var l_c: Color = Color("#9FB0C4")
	var roof_c: Color = Color("#64748B")
	var win_c: Color = Color("#5B7DA1")
	var awning_c: Color = Color(0, 0, 0, 0)
	var led_c: Color = Color(0, 0, 0, 0)

	if u_stage == 0:
		# 1984–1989 建筑模型风暖灰砖房与小院（克制质感）
		top_c = Color("#DDD5C7")
		r_c = Color("#C8B9A6") if bid == 64 else Color("#C4BCB0")
		l_c = Color("#A89A88") if bid == 64 else Color("#A39B8F")
		roof_c = Color("#636B74") if bid != 62 else Color("#9C5242")
		win_c = Color("#505C6B")
	elif u_stage == 1:
		# 1990–1997 建筑模型风暖石商住楼与砖红商场
		if bid == 62:
			top_c = Color("#E8E4DB")
			r_c = Color("#D0C9BD")
			l_c = Color("#B0A89C")
			roof_c = Color("#A65A46")
			win_c = Color("#547B8E")
		elif bid == 63:
			top_c = Color("#D5D9DE")
			r_c = Color("#AAB2BC")
			l_c = Color("#86909C")
			roof_c = Color("#5B6470")
			win_c = Color("#475569")
		elif bid == 64:
			top_c = Color("#EFE8DA")
			r_c = Color("#DCD1BC")
			l_c = Color("#BEB29C")
			roof_c = Color("#A85B44")
			win_c = Color("#64748B")
			awning_c = Color("#B85A42")
	elif u_stage == 2:
		# 1998–2007 冰青玻璃与暖白石材写字楼（千人小镇标志性材质语言）
		top_c = Color("#EAE6DC")
		r_c = Color("#93BCC9") if bid != 64 else Color("#DFD6C5")
		l_c = Color("#6A9AA9") if bid != 64 else Color("#BEB3A0")
		roof_c = Color("#4B6475") if bid != 64 else Color("#9A5B47")
		win_c = Color("#5A99AE")
		if bid == 64:
			awning_c = Color("#B45A40")
	elif u_stage == 3:
		# 2008–2017 冰青幕墙与浅灰金属科创园大厦
		top_c = Color("#E6EAEE")
		r_c = Color("#7DB0C2") if bid != 63 else Color("#A5B0BC")
		l_c = Color("#588BA0") if bid != 63 else Color("#7B8794")
		roof_c = Color("#395062")
		win_c = Color("#BFE3EE")
		led_c = Color("#63A8BB")
	else:
		# 2018–2026 冰青玻璃流光未来塔楼
		top_c = Color("#E7EFF4")
		r_c = Color("#69A4BC") if bid != 64 else Color("#89B0C4")
		l_c = Color("#457E99") if bid != 64 else Color("#5F89A0")
		roof_c = Color("#243A4E")
		win_c = Color("#D7EFF7")
		led_c = ThemeFactory.COL_GOLD_LIGHT if bid == 64 else Color("#63C5DA")

	var stage_h_mult: float = 0.62 if u_stage == 0 else (1.02 if u_stage == 1 else (1.42 if u_stage == 2 else (1.82 if u_stage == 3 else 2.22)))
	var h1: float = (13.5 if bid == 63 else 17.5) * stage_h_mult * cam_zoom
	# 随楼高拉长的统一 30° 东南方向日光投影
	var c0: Vector2 = _world_local(gc, gr)
	var sh_ext: float = h1 * 0.55
	draw_colored_polygon(PackedVector2Array([
		c0 + Vector2(-12.0 * cam_zoom, 2.0 * cam_zoom),
		c0 + Vector2(14.0 * cam_zoom, -2.0 * cam_zoom),
		c0 + Vector2(18.0 * cam_zoom + sh_ext, 4.0 * cam_zoom + sh_ext * 0.45),
		c0 + Vector2(0.0 + sh_ext * 0.7, 10.0 * cam_zoom + sh_ext * 0.35),
	]), Color(0.06, 0.12, 0.22, 0.16))

	_draw_iso_box_local(gc - 0.10, gr - 0.08, 0.30, 0.24, 0.0, h1, roof_c, r_c, l_c, Color(0.12, 0.18, 0.28, 0.22))
	# 立面窗格带（随楼层增高自动加密幕墙楼层数）
	if cam_zoom >= 0.52:
		var w_e1: Vector2 = _world_local(gc + 0.20, gr - 0.30)
		var w_s1: Vector2 = _world_local(gc + 0.20, gr + 0.16)
		var w_w1: Vector2 = _world_local(gc - 0.38, gr + 0.16)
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
		_draw_iso_box_local(gc + 0.18, gr + 0.16, 0.24, 0.22, 0.0, 4.4 * cam_zoom, Color("#94A3B8"), Color("#CBD5E1"), Color("#9CA3AF"), Color("#475569", 0.45))
		var gate_c: Vector2 = _world_local(gc + 0.36, gr + 0.16) + Vector2(0, -2.0 * cam_zoom)
		draw_rect(Rect2(gate_c.x - 2.2 * cam_zoom, gate_c.y - 2.6 * cam_zoom, 4.4 * cam_zoom, 4.6 * cam_zoom), Color("#B91C1C"), true)
	else:
		_draw_iso_box_local(gc + 0.16, gr + 0.15, 0.22, 0.22, 0.0, h1 * (0.82 if variant == 1 else 0.64), top_c, r_c.darkened(0.06), l_c.darkened(0.06), Color(0.12, 0.18, 0.28, 0.18))
	if u_stage == 1 and variant == 1:
		# 90年代屋顶银色水箱
		_draw_iso_box_local(gc - 0.10, gr - 0.08, 0.08, 0.08, h1, h1 + 3.4 * cam_zoom, Color("#E2E8F0"), Color("#CBD5E1"), Color("#94A3B8"))
	elif u_stage >= 4:
		if variant == 1:
			# 2020s 屋顶深蓝光伏太阳能板阵列
			_draw_iso_box_local(gc - 0.10, gr - 0.08, 0.18, 0.14, h1, h1 + 1.6 * cam_zoom, Color("#1D4ED8"), Color("#1E40AF"), Color("#1E3A8A"), Color("#93C5FD", 0.7))
		elif variant == 2 and bid in [61, 62]:
			# 2020s 高端科创楼顶停机坪 H 标识
			var hp_c: Vector2 = _world_local(gc - 0.10, gr - 0.08) + Vector2(0, -h1)
			draw_circle(hp_c, 4.6 * cam_zoom, Color("#334155"))
			draw_arc(hp_c, 3.8 * cam_zoom, 0.0, TAU, 16, Color("#FDE047"), maxf(1.0, 1.3 * cam_zoom), true)
			draw_line(hp_c + Vector2(-1.4 * cam_zoom, -1.8 * cam_zoom), hp_c + Vector2(-1.4 * cam_zoom, 1.8 * cam_zoom), Color("#FDE047"), maxf(1.0, 1.2 * cam_zoom))
			draw_line(hp_c + Vector2(1.4 * cam_zoom, -1.8 * cam_zoom), hp_c + Vector2(1.4 * cam_zoom, 1.8 * cam_zoom), Color("#FDE047"), maxf(1.0, 1.2 * cam_zoom))
			draw_line(hp_c + Vector2(-1.4 * cam_zoom, 0), hp_c + Vector2(1.4 * cam_zoom, 0), Color("#FDE047"), maxf(1.0, 1.2 * cam_zoom))
		else:
			_draw_iso_box_local(gc - 0.12, gr - 0.08, 0.10, 0.09, h1, h1 + 2.8 * cam_zoom, Color("#38BDF8"), Color("#0284C7"), Color("#0369A1"))
	elif u_stage >= 2:
		_draw_iso_box_local(gc - 0.12, gr - 0.08, 0.09, 0.08, h1, h1 + 2.8 * cam_zoom, Color("#E2E8F0"), Color("#CBD5E1"), Color("#94A3B8"))


func _draw_planned_plot_static(base_c: float, base_r: float, highlight: bool) -> void:
	# 远期规划地块（距离竣工 >3 年）：沉静羊皮纸测绘地块，零亮橙吊车与蓝篷布噪点
	var cam_zoom: float = owner_view.cam_zoom
	var ctr: Vector2 = _world_local(base_c, base_r)
	var fw: float = TILE_W * 1.60 * cam_zoom
	var fh: float = TILE_H * 1.60 * cam_zoom
	var border_c: Color = ThemeFactory.COL_GOLD if highlight else Color("#B8AB92")
	_draw_iso_diamond(ctr, fw, fh, Color("#E7DFCE"), border_c)
	_draw_iso_diamond(ctr, fw * 0.80, fh * 0.80, Color("#DDD4C0"), Color(border_c.r, border_c.g, border_c.b, 0.45))


func _draw_construction_static(base_c: float, base_r: float, highlight: bool) -> void:
	# 近期即将竣工地标的静态主体：柔和米灰围挡 + 混凝土基座（去掉刺眼荧光蓝篷布）
	var cam_zoom: float = owner_view.cam_zoom
	var ctr: Vector2 = _world_local(base_c, base_r)
	var fw: float = TILE_W * 1.66 * cam_zoom
	var fh: float = TILE_H * 1.66 * cam_zoom
	var border_c: Color = ThemeFactory.COL_GOLD if highlight else Color("#A9741C")
	_draw_iso_diamond(ctr, fw, fh, Color("#EFE9DC"), border_c)
	_draw_iso_diamond(ctr, fw * 0.84, fh * 0.84, Color("#DDD4C3"), Color("#B9B0A0"))
	_draw_iso_box_local(base_c, base_r, 0.56, 0.56, 0.0, 4.5 * cam_zoom, Color("#D6CFC0"), Color("#B8B0A0"), Color("#8F8777"))
	_draw_iso_box_local(base_c + 0.26, base_r + 0.24, 0.18, 0.14, 4.5 * cam_zoom, 8.0 * cam_zoom, Color("#C9963B"), Color("#A9741C"), Color("#8E6A2A"))


func _draw_construction_motion() -> void:
	# 仅 3 年内即将竣工的工地才画旋转塔吊，避免 1984 年满屏十几座吊车抢视觉焦点
	var data: DataLoader = owner_view.data
	var state: GameState = owner_view.state
	if data == null or state == null:
		return
	var cam_zoom: float = owner_view.cam_zoom
	var _anim_t: float = owner_view._anim_t
	for lm in data.landmarks:
		if EstateSim.is_landmark_open(lm, state.year):
			continue
		if int(lm.get("open_year", 1990)) > state.year + 3:
			continue
		# 待拍储备空地画的是「空地围桩 + 地产告示牌」，不是施工工地 —— 那里没有塔吊。
		# （只有「已自建」的空地才会走施工工地分支。）
		var is_vac: bool = EstateSim.is_vacant_plot(lm)
		var site: Dictionary = EstateSim.get_site_by_landmark(state, int(lm["id"]))
		var vac_built: bool = is_vac and (not site.is_empty()) and String(site.get("mode", "")) == "owned"
		if is_vac and not vac_built:
			continue
		var c: int = int(lm["col"])
		var r: int = int(lm["row"])
		var bid: int = int((data.city_grid[r][c] as Array)[0])
		var bdef: Dictionary = data.block_defs.get(str(bid), {})
		var bw: int = maxi(1, int(bdef.get("width", 1)))
		var bh: int = maxi(1, int(bdef.get("height", 1)))
		var base_c: float = float(c) + float(bw - 1) * 0.5
		var base_r: float = float(r) + float(bh - 1) * 0.5
		# 黄色迷你施工塔吊（立柱 + 缓慢旋转摆动的吊臂 + 配重 + 吊钩 + 红色防撞闪烁灯）
		var sway: float = sin(_anim_t * 0.75 + base_c * 0.7 + base_r * 0.5)
		var mast_b: Vector2 = owner_view._iso_to_screen(_grid_to_iso(base_c - 0.18, base_r - 0.18)) + Vector2(0.0, -4.5 * cam_zoom)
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
	draw_call_count += 1
	draw_circle(p + Vector2(2 * sc, 2 * sc), 7.5 * sc, Color(0.05, 0.14, 0.08, 0.18))
	draw_line(p, p + Vector2(0, -6 * sc), Color("#78350F"), maxf(1.5, 2.2 * sc))
	draw_circle(p + Vector2(0, -9 * sc), 7.5 * sc, Color("#22C55E").darkened(0.15))


func _draw_modern_building(c: Vector2, w: float, h: float, height: float, pal: Dictionary, floors: int, highlight: bool) -> void:
	var cam_zoom: float = owner_view.cam_zoom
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
		draw_colored_polygon(PackedVector2Array([
			Vector2(c.x - w * 0.16, c.y - hh - height + 4.0),
			Vector2(c.x + w * 0.16, c.y - hh - height + 4.0),
			Vector2(c.x, c.y - hh - height - 9.0),
		]), Color(0.78, 0.86, 0.93, 0.85))
