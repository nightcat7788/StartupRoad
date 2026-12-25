class_name OfficeInteriorView
extends Control

signal zone_clicked(zone_id: String)
signal staff_clicked(talent_id: int)
signal staff_reassigned(talent_id: int, new_room: String)
signal facility_upgrade_requested(dept: String)


# ---------------------------------------------------------------- 总部静态层（底色 / 背景贴图 / 柔光带）
#
# 总部内景没有相机变换（全文件无 zoom / offset / scale，只有 draw_set_transform 的人物镜像），
# 所以静态层用「单位变换」：绘制坐标与拆分前的父层逐像素一致，截图理论上应拿到 0 px 差异。
#
# 与城市地图 CityMapLayer 的区别：总部没有世界坐标、没有相机、没有那套缓存键体系，
# 因此不复用 CityMapLayer（它假设 owner_view 有 cam_offset / cam_zoom / _frame_index），
# 只借用同名同义的计数器（static_draw_count / draw_usec），供 Task 7 的 [RENDER_STATS] 读取。
class OfficeStaticLayer extends Control:
	var owner_view: OfficeInteriorView = null
	# 静态层「请求重绘」计数：headless 下 queue_redraw() 不会再触发 _draw()，
	# 只看 static_draw_count 分不出「没请求重绘」和「请求了但 headless 没画」（城市地图踩过的坑）。
	var static_draw_count: int = 0
	var draw_usec: int = 0
	var static_redraw_requests: int = 0
	var _last_key: String = ""

	func _init(p_owner: OfficeInteriorView = null) -> void:
		owner_view = p_owner
		# 分层节点绝不能吃掉父节点的点击（房间热区 / 员工点选）
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _static_cache_key() -> String:
		# 缓存键 = 背景贴图档位 + 窗口尺寸（总部没有相机变换，相机参数不进键）
		if owner_view == null:
			return "none"
		return owner_view._static_cache_key()

	func request_redraw_if_key_changed() -> void:
		var k: String = _static_cache_key()
		if k == _last_key:
			return
		_last_key = k
		static_redraw_requests += 1
		queue_redraw()

	func _draw() -> void:
		var t0: int = Time.get_ticks_usec()
		static_draw_count += 1
		_draw_static_body()
		draw_usec += Time.get_ticks_usec() - t0

	func _draw_static_body() -> void:
		if owner_view == null or owner_view.state == null:
			return
		var s: Vector2 = size
		var tier: int = owner_view._visual_tier()
		var y: int = owner_view.state.year
		var dec_era: int = OfficeInteriorView.decade_visual_era(y)
		var night_v: float = clampf(owner_view._atmo_night, 0.0, 1.0)
		# 1. 四时代 + 城市昼夜同步 Opt1 日间晴空天幕（与三档全新日间建筑纵切原画边缘无缝融合，入夜平滑过渡至暮色/深海蓝）
		var day_skies: Array[Color] = [
			Color("#D8E2E0"),
			Color("#B6D7EC"),
			Color("#A7D2EC"),
			Color("#9ACCEB"),
		]
		var night_sky: Color = Color(0.08, 0.14, 0.24, 1.0)
		var base_bg: Color = day_skies[dec_era].lerp(night_sky, night_v)
		draw_rect(Rect2(Vector2.ZERO, s), base_bg, true)
		var bg_tex: Texture2D = ThemeFactory.get_office_bg_tex(tier, y)
		if bg_tex != null:
			# 背景贴图矩形必须与父层算出的完全一致（否则人物落点会与背景错位）
			var tint_day: Array[Color] = [
				Color.WHITE,
				Color(1.00, 1.00, 1.00, 1.0),
				Color(0.99, 1.00, 1.02, 1.0),
				Color(0.98, 1.01, 1.03, 1.0),
			]
			var tex_mod: Color = tint_day[dec_era].lerp(Color(0.76, 0.82, 0.94, 1.0), night_v * 0.85)
			var bg_r: Rect2 = owner_view._compute_bg_rect(s, tier)
			draw_texture_rect(bg_tex, bg_r, false, tex_mod)
			if bg_r.end.y < s.y:
				var th_src: float = float(bg_tex.get_height())
				var tw_src: float = float(bg_tex.get_width())
				var strip_h: float = minf(6.0, th_src)
				draw_texture_rect_region(
					bg_tex,
					Rect2(bg_r.position.x, bg_r.end.y - 1.0, bg_r.size.x, s.y - bg_r.end.y + 1.0),
					Rect2(0.0, th_src - strip_h, tw_src, strip_h),
					tex_mod
				)
		# 极轻顶部/底部大气柔光过渡（保持晴空通透感，同时衬托顶部/底部深海磨砂 HUD）
		var rim_c: Color = Color(0.07, 0.13, 0.22, 1.0)
		for gi in range(4):
			var frac_t: float = 1.0 - float(gi) / 4.0
			draw_rect(Rect2(0, float(gi) * 11.0, s.x, 12.0), Color(rim_c.r, rim_c.g, rim_c.b, 0.12 * frac_t), true)
			var frac_b: float = float(gi + 1) / 4.0
			draw_rect(Rect2(0, s.y - 48.0 + float(gi) * 12.0, s.x, 13.0), Color(rim_c.r, rim_c.g, rim_c.b, 0.14 * frac_b), true)


var data: DataLoader = null
var state: GameState = null
var _atmo_night: float = 0.0

var _zone_rects: Dictionary = {}
var _zone_pins: Dictionary = {}
var _staff_rects: Dictionary = {}
var _ambient_rects: Array = []
var _empty_desk_rects: Array = []
var _hovered_zone: String = ""
var _hovered_staff_id: int = -1
var _hovered_ambient: Dictionary = {}
var _hovered_empty_desk: int = -1
var _selected_staff_id: int = -1
var _anim_t: float = 0.0
var _pending_anim_dt: float = 0.0
var _actor_flip_t: Dictionary = {}
var _actor_walk_phase: Dictionary = {}
var _unit_circle_24: PackedVector2Array = PackedVector2Array()
var _unit_circle_16: PackedVector2Array = PackedVector2Array()
var _scratch_outer_24: PackedVector2Array = PackedVector2Array()
var _scratch_inner_24: PackedVector2Array = PackedVector2Array()
var _scratch_ring_25: PackedVector2Array = PackedVector2Array()
var _scratch_shadow_16: PackedVector2Array = PackedVector2Array()
var last_select_ring_alpha: float = 0.0
var last_select_ring_scale: float = 1.0
const FLOATER_POOL_CAP: int = 12
const BURST_PARTICLE_CAP: int = 16
const RD_SPARK_COUNT: int = 6

# 固定容量预分配飘字与欢呼微粒子对象池（严格零每帧分配）
var _fx_pools_ready: bool = false
var _fl_active: PackedByteArray = PackedByteArray()
var _fl_pos: PackedVector2Array = PackedVector2Array()
var _fl_age: PackedFloat32Array = PackedFloat32Array()
var _fl_ttl: PackedFloat32Array = PackedFloat32Array()
var _fl_col: PackedColorArray = PackedColorArray()
var _fl_text: PackedStringArray = PackedStringArray()
var _fl_active_count: int = 0
var _fl_next_slot: int = 0

var _bp_active: PackedByteArray = PackedByteArray()
var _bp_pos: PackedVector2Array = PackedVector2Array()
var _bp_vel: PackedVector2Array = PackedVector2Array()
var _bp_age: PackedFloat32Array = PackedFloat32Array()
var _bp_ttl: PackedFloat32Array = PackedFloat32Array()
var _bp_size: PackedFloat32Array = PackedFloat32Array()
var _bp_col: PackedColorArray = PackedColorArray()
var _bp_active_count: int = 0
var _cheer_label: String = ""
var _cheer_age: float = 0.0
var _cheer_ttl: float = 0.0
var _cheer_pos: Vector2 = Vector2.ZERO

var _bubble_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bubble_cooldown: float = 4.0
var _rd_chip_cd: float = 2.4
var _active_bubble: Dictionary = {}

# 总部内景静态层（底色 + 背景贴图 + 顶部/底部柔光带）：只随「档位 + 窗口尺寸」变化重绘。
# 父层保留全部动态绘制（人物 / 空间胶囊 / 悬停卡 / 飘字 / 选中地环）。
var _static_layer: OfficeStaticLayer = null

# 磨砂炭橄榄古金悬浮 HUD 控件（与全屏 3D 城景 HUD 同源，右上空域零遮挡）
var _hq_badge: PanelContainer = null
var _hq_title: Label = null
var _hq_exp_btn: Button = null
var _hq_prog: ProgressBar = null
var _hq_goal: Label = null
var _hq_pulse: Label = null
var _hq_dept_lab_btn: Button = null
var _hq_dept_sales_btn: Button = null
var _hq_dept_mgmt_btn: Button = null
var _hq_upg_lab_btn: Button = null
var _hq_upg_sales_btn: Button = null
var _hq_upg_mgmt_btn: Button = null
var _hq_live_status: Label = null
var _hq_fac_detail: Label = null
var _hq_mandate_pill: PanelContainer = null
var _hq_mandate_icon: TextureRect = null
var _hq_mandate_lbl: Label = null
var _guide_visible: bool = false
var guide_card: Control
var _safe_pb := 0
var _safe_pl: int = 0
var _safe_pr: int = 0
var _safe_pt: int = 0

var _staff_scroll: ScrollContainer = null
var _staff_rail: GridContainer = null
var _staff_rail_sig: String = ""
var _staff_popover: PanelContainer = null
var _popover_body: VBoxContainer = null
var _side_panel_suppressed: bool = false

const _EXEC_CODES: Dictionary = {"cto": "CTO", "coo": "COO", "cfo": "CFO"}

var _draw_pin_box: StyleBoxFlat = null
var _draw_pin_hover_box: StyleBoxFlat = null
var _draw_ambient_tag_box: StyleBoxFlat = null
var _draw_name_box: StyleBoxFlat = null
var _draw_alert_box: StyleBoxFlat = null
var _draw_hover_box: StyleBoxFlat = null
var _draw_floater_box: StyleBoxFlat = null
var _draw_bubble_box: StyleBoxFlat = null
var _draw_status_box: StyleBoxFlat = null
var _draw_exec_tag_box: StyleBoxFlat = null
var _cached_zone_meta: Dictionary = {}
var _cached_lab_staff: Array = []
var _cached_sales_staff: Array = []
var _cached_mgmt_staff: Array = []
var _cached_staff_char_keys: Dictionary = {}
var _cached_staff_cap: int = 16
var _draw_cache_dirty: bool = true

static var _circle_portrait_cache: Dictionary = {}
static var _ring_portrait_cache: Dictionary = {}
static var _ring_portrait_lru: Array[String] = []

# 各角色立绘实际鞋底水平中心（实测 PNG 非透明鞋底区质心 u 坐标）：
# 围绕真实鞋底中心镜像转身，彻底消除翻转时人物横向瞬移 20px 与鞋底脱离阴影的问题
# 脚底中心相对每张高清立绘的横向位置，供镜像、地面阴影和拾取共用。
const HD_FOOT_U := {
	"char_admin_f": 0.498, "char_advisor": 0.499, "char_boss": 0.502, "char_guest_f": 0.498,
	"char_guest_m": 0.498, "char_mgmt_f": 0.500, "char_mgmt_m": 0.498, "char_rd_f": 0.500,
	"char_rd_f2": 0.499, "char_rd_m": 0.501, "char_rd_m2": 0.499, "char_rd_m3": 0.501,
	"char_sales_f": 0.501, "char_sales_f2": 0.499, "char_sales_m": 0.501, "char_sales_m2": 0.501,
}
const CHAR_FOOT_U: Dictionary = {
	"char_admin_f": 0.432,
	"char_advisor": 0.432,
	"char_boss": 0.487,
	"char_guest_f": 0.537,
	"char_guest_m": 0.501,
	"char_mgmt_f": 0.429,
	"char_mgmt_m": 0.510,
	"char_rd_f": 0.515,
	"char_rd_f2": 0.444,
	"char_rd_m": 0.375,
	"char_rd_m2": 0.432,
	"char_rd_m3": 0.606,
	"char_sales_f": 0.433,
	"char_sales_f2": 0.528,
	"char_sales_m": 0.682,
	"char_sales_m2": 0.501,
}

# 员工专属外观池（与 5 名固定环境 NPC 彻底隔离，全局去重优先、满编溢出时保证同房零双胞胎）
const STAFF_CHAR_POOLS: Dictionary = {
	"lab_f": ["char_rd_f", "char_rd_f2", "char_mgmt_f", "char_sales_f2", "char_sales_f"],
	"lab_m": ["char_rd_m", "char_rd_m2", "char_rd_m3", "char_mgmt_m", "char_sales_m2", "char_sales_m"],
	"sales_f": ["char_sales_f", "char_sales_f2", "char_rd_f2", "char_rd_f", "char_mgmt_f"],
	"sales_m": ["char_sales_m", "char_sales_m2", "char_rd_m3", "char_mgmt_m", "char_rd_m2", "char_rd_m"],
	"mgmt_f": ["char_mgmt_f", "char_rd_f2", "char_sales_f2", "char_sales_f", "char_rd_f"],
	"mgmt_m": ["char_mgmt_m", "char_sales_m2", "char_rd_m2", "char_rd_m3", "char_sales_m", "char_rd_m"],
}

# 三档日间 Opt1 大厦纵切面 16:9 生产底图的精确水平 4 层归一化坐标（实测平直地板落脚线校准）
const TIER_LAYOUTS: Dictionary = {
	1: {
		"char_scale": 0.102,
		"rooms": {
			"boss": {"rect": Rect2(0.15, 0.14, 0.52, 0.190), "pin": Vector2(0.052, 0.240)},
			"lab": {"rect": Rect2(0.15, 0.35, 0.52, 0.180), "pin": Vector2(0.052, 0.440)},
			"mgmt": {"rect": Rect2(0.15, 0.55, 0.52, 0.185), "pin": Vector2(0.052, 0.642)},
			"sales": {"rect": Rect2(0.15, 0.75, 0.29, 0.190), "pin": Vector2(0.052, 0.842)},
			"city_table": {"rect": Rect2(0.45, 0.75, 0.22, 0.190), "pin": Vector2(0.555, 0.805)},
		},
		"empty_spots": {"lab": Vector2(0.455, 0.525), "sales": Vector2(0.365, 0.902), "mgmt": Vector2(0.420, 0.732)},
		"lab_slots": [Vector2(0.280, 0.525), Vector2(0.385, 0.525), Vector2(0.495, 0.525), Vector2(0.595, 0.525)],
		"sales_slots": [Vector2(0.270, 0.902), Vector2(0.370, 0.902), Vector2(0.320, 0.902)],
		"guest_slots": [Vector2(0.235, 0.902), Vector2(0.400, 0.902)],
		"mgmt_slots": [Vector2(0.325, 0.732), Vector2(0.470, 0.732), Vector2(0.585, 0.732)],
		"admin_pos": Vector2(0.245, 0.732),
		"boss_pos": Vector2(0.420, 0.325),
		"advisor_pos": Vector2(0.490, 0.902),
	},
	2: {
		"char_scale": 0.102,
		"rooms": {
			"boss": {"rect": Rect2(0.14, 0.15, 0.48, 0.190), "pin": Vector2(0.050, 0.248)},
			"lab": {"rect": Rect2(0.14, 0.355, 0.48, 0.180), "pin": Vector2(0.050, 0.445)},
			"mgmt": {"rect": Rect2(0.14, 0.55, 0.48, 0.180), "pin": Vector2(0.050, 0.640)},
			"sales": {"rect": Rect2(0.14, 0.745, 0.27, 0.185), "pin": Vector2(0.050, 0.835)},
			"city_table": {"rect": Rect2(0.42, 0.745, 0.20, 0.185), "pin": Vector2(0.520, 0.798)},
		},
		"empty_spots": {"lab": Vector2(0.425, 0.530), "sales": Vector2(0.340, 0.900), "mgmt": Vector2(0.385, 0.725)},
		"lab_slots": [Vector2(0.245, 0.530), Vector2(0.350, 0.530), Vector2(0.460, 0.530), Vector2(0.560, 0.530)],
		"sales_slots": [Vector2(0.240, 0.900), Vector2(0.345, 0.900), Vector2(0.295, 0.900)],
		"guest_slots": [Vector2(0.205, 0.900), Vector2(0.375, 0.900)],
		"mgmt_slots": [Vector2(0.295, 0.725), Vector2(0.425, 0.725), Vector2(0.545, 0.725)],
		"admin_pos": Vector2(0.220, 0.725),
		"boss_pos": Vector2(0.375, 0.334),
		"advisor_pos": Vector2(0.465, 0.900),
	},
	3: {
		"char_scale": 0.100,
		"rooms": {
			"boss": {"rect": Rect2(0.11, 0.14, 0.56, 0.180), "pin": Vector2(0.050, 0.232)},
			"lab": {"rect": Rect2(0.11, 0.33, 0.56, 0.175), "pin": Vector2(0.050, 0.420)},
			"mgmt": {"rect": Rect2(0.11, 0.52, 0.335, 0.180), "pin": Vector2(0.050, 0.612)},
			"sales": {"rect": Rect2(0.11, 0.71, 0.335, 0.175), "pin": Vector2(0.050, 0.802)},
			"city_table": {"rect": Rect2(0.45, 0.53, 0.22, 0.355), "pin": Vector2(0.558, 0.772)},
		},
		"empty_spots": {"lab": Vector2(0.475, 0.499), "sales": Vector2(0.340, 0.880), "mgmt": Vector2(0.305, 0.692)},
		"lab_slots": [Vector2(0.245, 0.499), Vector2(0.345, 0.499), Vector2(0.450, 0.499), Vector2(0.575, 0.499)],
		"sales_slots": [Vector2(0.240, 0.880), Vector2(0.365, 0.880), Vector2(0.305, 0.880)],
		"guest_slots": [Vector2(0.195, 0.880), Vector2(0.400, 0.880)],
		"mgmt_slots": [Vector2(0.245, 0.692), Vector2(0.330, 0.692), Vector2(0.405, 0.692)],
		"admin_pos": Vector2(0.185, 0.692),
		"boss_pos": Vector2(0.335, 0.315),
		"advisor_pos": Vector2(0.495, 0.880),
	},
}


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Opt1 统一日间磨砂瓷白楼层索引标与气泡（与顶部/底部 HUD、全部弹窗完全一致）
	_draw_pin_box = ThemeFactory.make_box(Color(0.965, 0.978, 0.992, 0.94), ThemeFactory.COL_CARD_BORDER, 10, 1, 0, 0, 6)
	_draw_pin_hover_box = ThemeFactory.make_box(Color(0.99, 0.995, 1.0, 0.98), ThemeFactory.COL_AGENCY, 10, 2, 0, 0, 10)
	_draw_ambient_tag_box = ThemeFactory.make_box(Color(0.965, 0.976, 0.988, 0.92), ThemeFactory.COL_CARD_BORDER, 7, 1, 0, 0, 2)
	_draw_name_box = ThemeFactory.make_box(Color(0.975, 0.984, 0.994, 0.95), ThemeFactory.COL_AGENCY_BORDER, 9, 1, 0, 0, 3)
	_draw_alert_box = ThemeFactory.make_box(ThemeFactory.COL_RED_DARK, ThemeFactory.COL_DANGER_BORDER, 9, 1, 0, 0, 3)
	_draw_hover_box = ThemeFactory.make_box(Color(0.985, 0.990, 0.996, 0.98), ThemeFactory.COL_AGENCY, 11, 2, 0, 0, 10)
	_draw_floater_box = ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_GOLD, 12, 1, 0, 0, 6)
	_draw_bubble_box = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.97), ThemeFactory.COL_AGENCY, 11, 2, 0, 0, 6)
	_draw_status_box = ThemeFactory.make_box(Color(0.975, 0.984, 0.996, 0.97), ThemeFactory.COL_CARD_BORDER, 11, 2, 0, 0, 6)
	_draw_exec_tag_box = ThemeFactory.make_box(ThemeFactory.COL_GOLD, ThemeFactory.COL_GOLD_DARK, 5, 1, 0, 0, 0)
	_ensure_fx_pools()
	_bubble_rng.seed = 19840915
	mouse_exited.connect(func() -> void:
		if not _hovered_zone.is_empty() or _hovered_staff_id >= 0 or not _hovered_ambient.is_empty() or _hovered_empty_desk >= 0:
			_hovered_zone = ""
			_hovered_staff_id = -1
			_hovered_ambient = {}
			_hovered_empty_desk = -1
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			queue_redraw()
	)
	# 静态层必须最先入树：后建的徽章 / 头像条才会画在它之上（否则控件条被背景贴图盖住）
	_build_static_layer()
	_build_hq_badge()
	_build_staff_dock_and_popover()


# ---------------------------------------------------------------- 静态层（拆分与同步）

func _build_static_layer() -> void:
	_static_layer = OfficeStaticLayer.new(self)
	# 静态层必须画在父层「后面」：父层仍负责全部动态绘制（人物 / 空间胶囊 / 飘字 / 地环），
	# 而 Godot 的绘制顺序是「父节点先画自己、再画子节点」——子节点默认盖在父层之上，
	# 背景贴图会把人物整片盖掉。show_behind_parent 让静态层画到父层之后。
	# 注意：实测不能用 z_index=-1 —— 同一画布里 z<0 的图层会被主场景背景整个盖掉。
	_static_layer.show_behind_parent = true
	add_child(_static_layer)
	_apply_static_layer_rect()


func _apply_static_layer_rect() -> void:
	# 静态层必须与父视图同尺寸：Control 的 size 就是它的视口剔除矩形
	#（Godot 4.3 scene/gui/control.cpp 在 NOTIFICATION_DRAW 里把 Rect2(0,0,size)
	#  推给渲染器当剔除矩形）。零尺寸 → 剔除矩形退化成「图层原点一个点」
	#  → 背景贴图被整层剔除（城市地图在负相机偏移下整张地图消失的同一个坑）。
	# 用锚点 + 零偏移让它天然跟随父视图尺寸（窗口尺寸变化时 Godot 自己重算），
	# _sync_static_layer() 每帧再兜底校正一次。
	if _static_layer == null:
		return
	_static_layer.anchor_left = 0.0
	_static_layer.anchor_top = 0.0
	_static_layer.anchor_right = 1.0
	_static_layer.anchor_bottom = 1.0
	_static_layer.offset_left = 0.0
	_static_layer.offset_top = 0.0
	_static_layer.offset_right = 0.0
	_static_layer.offset_bottom = 0.0


func set_atmosphere_night(night_val: float) -> void:
	var n: float = clampf(night_val, 0.0, 1.0)
	var prev_bucket: int = int(round(_atmo_night * 2.0))
	var next_bucket: int = int(round(n * 2.0))
	_atmo_night = n
	if visible and prev_bucket != next_bucket and _static_layer != null:
		_static_layer.queue_redraw()


func _visual_tier() -> int:
	if state == null:
		return 1
	var base_t: int = clampi(state.office_tier, 1, 3)
	# 年代视觉上限保护：1984-1990 严守红砖绿墙裙老院所楼（不因早年扩租提前穿越进现代玻璃大厦）；
	# 1991-2004 最高展示千禧商业写字楼（Lv.2）；2005+ 全面开放现代智算旗舰中庭（Lv.3）
	if state.year <= 1990:
		return 1
	if state.year <= 2004:
		var t_mid: int = mini(base_t, 2)
		return maxi(t_mid, 2) if state.year >= 1998 else t_mid
	if state.year >= 2016:
		return maxi(base_t, 3)
	return base_t


func _static_cache_key() -> String:
	var tier: int = _visual_tier()
	var dec_era: int = decade_visual_era(state.year) if state != null else 0
	var night_b: int = int(round(clampf(_atmo_night, 0.0, 1.0) * 2.0))
	return "o:%d:%d:%d:%dx%d" % [tier, dec_era, night_b, int(size.x), int(size.y)]


func _sync_static_layer() -> void:
	if _static_layer == null:
		return
	# ① 尺寸同步：窗口尺寸变化时静态层必须跟着改尺寸，否则背景贴图被剔除或画错区域
	if _static_layer.size != size:
		_apply_static_layer_rect()
	# ② 缓存键：档位 + 窗口尺寸；键不变则静态层零重绘
	_static_layer.request_redraw_if_key_changed()


func _compute_bg_rect(view_size: Vector2, tier: int) -> Rect2:
	# 背景贴图按「覆盖式」缩放并居中；底部预留 30px 净空避让底部指挥坞，防止 1F 角色名牌与底栏碰撞。
	# 静态层与父层必须用同一份算法，否则人物落点会与背景贴图错位。
	var dock_margin: float = 30.0
	var usable_h: float = maxf(240.0, view_size.y - dock_margin)
	var bg_tex: Texture2D = ThemeFactory.get_office_bg_tex(tier, state.year if state != null else 2000)
	if bg_tex == null:
		return Rect2(Vector2.ZERO, Vector2(view_size.x, usable_h))
	var tw: float = float(bg_tex.get_width())
	var th: float = float(bg_tex.get_height())
	var sc: float = maxf(view_size.x / tw, usable_h / th)
	var dw: float = tw * sc
	var dh: float = th * sc
	return Rect2((view_size.x - dw) * 0.5, usable_h - dh, dw, dh)


var _overlay_dimmed: bool = false
var _dimmed_settled: bool = false
var _dim_tween: Tween = null


func set_guide_visible(vis: bool) -> void:
	if _guide_visible != vis:
		_guide_visible = vis
		_reposition_hq_badge()
		queue_redraw()


func _reposition_hq_badge() -> void:
	if _hq_badge == null:
		return
	# 纵切面大厦固定占左侧 9%–70%，右侧 30% 为专属暮色管理区，统一侧栏常驻右侧零遮挡楼层
	_hq_badge.anchor_left = 1.0
	_hq_badge.anchor_right = 1.0
	_hq_badge.offset_left = -352.0 - float(_safe_pr)
	_hq_badge.offset_right = -14.0 - float(_safe_pr)
	_hq_badge.offset_top = 66.0 + float(_safe_pt)
	_hq_badge.offset_bottom = _hq_badge.offset_top


func set_side_panel_suppressed(suppressed: bool) -> void:
	if _side_panel_suppressed == suppressed:
		return
	_side_panel_suppressed = suppressed
	_apply_side_panel_visibility()
	queue_redraw()


func _apply_side_panel_visibility() -> void:
	if _side_panel_suppressed:
		if _hq_badge != null:
			_hq_badge.visible = false
		if _staff_popover != null:
			_staff_popover.visible = false
		return
	var has_pop: bool = _selected_staff_id >= 0 and not _find_staff(_selected_staff_id).is_empty()
	if _staff_popover != null:
		_staff_popover.visible = has_pop
	if _hq_badge != null:
		_hq_badge.visible = not has_pop


func set_overlay_dimmed(on: bool, immediate: bool = false) -> void:
	# 弹窗打开时同步淡出「总部设施浮卡 / 员工调岗浮卡」并暂停绘制房间微标
	if _overlay_dimmed != on:
		_overlay_dimmed = on
		_dimmed_settled = false
		queue_redraw()
	if _dim_tween != null and _dim_tween.is_valid():
		_dim_tween.kill()
		_dim_tween = null
	var target_a: float = 0.0 if on else 1.0
	if immediate or not on:
		if _hq_badge != null and is_instance_valid(_hq_badge):
			_hq_badge.modulate.a = target_a
		if _staff_popover != null and is_instance_valid(_staff_popover):
			_staff_popover.modulate.a = target_a
		return
	_dim_tween = create_tween().set_parallel(true)
	if _hq_badge != null and is_instance_valid(_hq_badge):
		_dim_tween.tween_property(_hq_badge, "modulate:a", target_a, 0.12)
	if _staff_popover != null and is_instance_valid(_staff_popover):
		_dim_tween.tween_property(_staff_popover, "modulate:a", target_a, 0.12)


func _build_hq_badge() -> void:
	# Opt1 统一日间磨砂瓷白右侧总部管理栏：设施升级 + 状态条 + 在编团队头像与招贤合体，0% 遮挡左侧 4 层大厦主体
	_hq_badge = PanelContainer.new()
	_hq_badge.anchor_top = 0.0
	_hq_badge.anchor_bottom = 0.0
	_hq_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_hq_badge.custom_minimum_size = Vector2(338, 0)
	var hq_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_BORDER, 14, 1, 0, 0, 12)
	hq_sb.shadow_color = Color(0.08, 0.13, 0.22, 0.18)
	_hq_badge.add_theme_stylebox_override("panel", hq_sb)
	add_child(_hq_badge)
	_reposition_hq_badge()

	var outer_vb: VBoxContainer = VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 0)
	_hq_badge.add_child(outer_vb)

	var cap_bar: PanelContainer = PanelContainer.new()
	var cap_sb: StyleBoxFlat = StyleBoxFlat.new()
	cap_sb.bg_color = ThemeFactory.COL_SURFACE_ALT
	cap_sb.border_color = ThemeFactory.COL_CARD_BORDER
	cap_sb.border_width_bottom = 1
	cap_sb.corner_radius_top_left = 13
	cap_sb.corner_radius_top_right = 13
	cap_sb.content_margin_left = 12
	cap_sb.content_margin_right = 10
	cap_sb.content_margin_top = 9
	cap_sb.content_margin_bottom = 9
	cap_bar.add_theme_stylebox_override("panel", cap_sb)
	outer_vb.add_child(cap_bar)

	var top_r: HBoxContainer = HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 6)
	cap_bar.add_child(top_r)

	var ic: TextureRect = TextureRect.new()
	ic.texture = ThemeFactory.get_icon("estate")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(18, 18)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_r.add_child(ic)

	_hq_title = UiWidgets.make_label("Lv.1 创业起步楼", 14, ThemeFactory.COL_TEXT, true)
	_hq_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hq_title.clip_text = true
	top_r.add_child(_hq_title)

	_hq_exp_btn = Button.new()
	_hq_exp_btn.text = "扩建"
	_hq_exp_btn.custom_minimum_size = Vector2(44, 24)
	_hq_exp_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hq_exp_btn.add_theme_font_size_override("font_size", 11)
	_hq_exp_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_role_button(_hq_exp_btn, "gold", 6)
	UiWidgets.attach_button_juice(_hq_exp_btn)
	_hq_exp_btn.pressed.connect(func() -> void: zone_clicked.emit("estate"))
	top_r.add_child(_hq_exp_btn)

	var body_m: MarginContainer = MarginContainer.new()
	body_m.add_theme_constant_override("margin_left", 11)
	body_m.add_theme_constant_override("margin_right", 11)
	body_m.add_theme_constant_override("margin_top", 10)
	body_m.add_theme_constant_override("margin_bottom", 11)
	outer_vb.add_child(body_m)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	body_m.add_child(vb)

	# 三部门设施深蓝槽卡（左进部门 / 右香槟金一键升级）
	for dept_spec in [
		{"key": "lab", "zone": "lab", "col": ThemeFactory.COL_AGENCY, "init": "研发实验室 Lv.0"},
		{"key": "sales", "zone": "sales", "col": ThemeFactory.COL_PRIMARY, "init": "销售旗舰展厅 Lv.0"},
		{"key": "mgmt", "zone": "mgmt", "col": ThemeFactory.COL_GOLD, "init": "行政管理部 Lv.0"},
	]:
		var dkey: String = String(dept_spec["key"])
		var dzone: String = String(dept_spec["zone"])
		var dcol: Color = dept_spec["col"]
		var row_card: PanelContainer = PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 9, 1, 7, 5))
		vb.add_child(row_card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row_card.add_child(row)

		var lbl_btn: Button = Button.new()
		lbl_btn.text = String(dept_spec["init"])
		lbl_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		lbl_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_btn.custom_minimum_size = Vector2(0, 28)
		lbl_btn.clip_text = true
		lbl_btn.add_theme_font_size_override("font_size", 12)
		lbl_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
		ThemeFactory.style_hud_button(lbl_btn, dcol, 6, 6, 3)
		lbl_btn.pressed.connect(func() -> void: zone_clicked.emit(dzone))
		row.add_child(lbl_btn)

		var upg_btn: Button = Button.new()
		upg_btn.text = "升级"
		upg_btn.custom_minimum_size = Vector2(82, 28)
		upg_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		upg_btn.add_theme_font_size_override("font_size", 11)
		upg_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
		ThemeFactory.style_role_button(upg_btn, "gold", 6)
		UiWidgets.attach_button_juice(upg_btn)
		upg_btn.pressed.connect(func() -> void: facility_upgrade_requested.emit(dkey))
		row.add_child(upg_btn)

		if dkey == "lab":
			_hq_dept_lab_btn = lbl_btn
			_hq_upg_lab_btn = upg_btn
		elif dkey == "sales":
			_hq_dept_sales_btn = lbl_btn
			_hq_upg_sales_btn = upg_btn
		else:
			_hq_dept_mgmt_btn = lbl_btn
			_hq_upg_mgmt_btn = upg_btn

	_hq_fac_detail = UiWidgets.make_label("", 11, ThemeFactory.COL_HUD_MUTED)
	_hq_fac_detail.visible = false
	vb.add_child(_hq_fac_detail)

	_hq_mandate_pill = PanelContainer.new()
	_hq_mandate_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_MANDATE_ACTIVE_BG, ThemeFactory.COL_CARD_BORDER, 8, 1, 8, 4))
	vb.add_child(_hq_mandate_pill)
	var m_row: HBoxContainer = HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 6)
	_hq_mandate_pill.add_child(m_row)
	_hq_mandate_icon = TextureRect.new()
	_hq_mandate_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hq_mandate_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hq_mandate_icon.custom_minimum_size = Vector2(18, 18)
	_hq_mandate_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m_row.add_child(_hq_mandate_icon)
	_hq_mandate_lbl = UiWidgets.make_label("季度总纲 · 均衡稳健", 12, ThemeFactory.COL_MANDATE_ACTIVE_FG, true)
	_hq_mandate_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hq_mandate_lbl.clip_text = true
	m_row.add_child(_hq_mandate_lbl)

	var pulse_p: PanelContainer = PanelContainer.new()
	pulse_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_CARD_BORDER, 9, 1, 9, 7))
	vb.add_child(pulse_p)
	var pulse_v: VBoxContainer = VBoxContainer.new()
	pulse_v.add_theme_constant_override("separation", 4)
	pulse_p.add_child(pulse_v)

	_hq_prog = ProgressBar.new()
	_hq_prog.max_value = 100.0
	_hq_prog.value = 35.0
	_hq_prog.show_percentage = false
	_hq_prog.custom_minimum_size = Vector2(0, 5)
	_hq_prog.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, Color(0, 0, 0, 0), 3, 0, 0, 0))
	_hq_prog.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 3, 0, 0, 0))
	pulse_v.add_child(_hq_prog)

	_hq_goal = UiWidgets.make_label("据点 1/2 · 团队 2/5 · 现金 30万 升Lv.2", 11, ThemeFactory.COL_HUD_MUTED)
	_hq_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hq_goal.clip_text = false
	pulse_v.add_child(_hq_goal)

	_hq_live_status = UiWidgets.make_label("研发待启 · 展厅0款", 11, ThemeFactory.COL_GOLD_DARK, true)
	_hq_live_status.clip_text = true
	pulse_v.add_child(_hq_live_status)

	_hq_pulse = UiWidgets.make_label("工位 2/30  ·  月薪 ¥1,480  ·  均忠诚 75分", 11, ThemeFactory.COL_HUD_TEXT, true)
	pulse_v.add_child(_hq_pulse)

	# 统一合体：在编团队网格（内嵌在右侧管理栏下半段，告别旧版左下遮挡浮框）
	var team_div: ColorRect = ColorRect.new()
	team_div.color = ThemeFactory.COL_CARD_BORDER
	team_div.custom_minimum_size = Vector2(0, 1)
	vb.add_child(team_div)

	var team_hdr_row: HBoxContainer = HBoxContainer.new()
	team_hdr_row.add_theme_constant_override("separation", 6)
	vb.add_child(team_hdr_row)
	var team_hdr: Label = UiWidgets.make_label("在编团队 · 点击调岗 / 交谈", 12, ThemeFactory.COL_TEXT, true)
	team_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_hdr_row.add_child(team_hdr)

	var team_sc: ScrollContainer = ScrollContainer.new()
	_staff_scroll = team_sc
	UiWidgets.configure_scroll(team_sc)
	team_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	team_sc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	team_sc.custom_minimum_size = Vector2(0, 74)
	vb.add_child(team_sc)

	_staff_rail = GridContainer.new()
	_staff_rail.columns = 5
	_staff_rail.add_theme_constant_override("h_separation", 8)
	_staff_rail.add_theme_constant_override("v_separation", 8)
	_staff_rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_sc.add_child(_staff_rail)


func _build_staff_dock_and_popover() -> void:
	_staff_popover = PanelContainer.new()
	_staff_popover.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_staff_popover.anchor_left = 1.0
	_staff_popover.anchor_right = 1.0
	_staff_popover.anchor_top = 0.0
	_staff_popover.anchor_bottom = 0.0
	_staff_popover.offset_left = -684.0
	_staff_popover.offset_right = -362.0
	_staff_popover.offset_top = 66.0
	_staff_popover.offset_bottom = 266.0
	_staff_popover.custom_minimum_size = Vector2(322, 0)
	_staff_popover.visible = false
	var pop_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_AGENCY, 11, 2, 13, 11, 12)
	pop_sb.shadow_color = Color(0.08, 0.13, 0.22, 0.28)
	_staff_popover.add_theme_stylebox_override("panel", pop_sb)
	add_child(_staff_popover)

	_popover_body = VBoxContainer.new()
	_popover_body.add_theme_constant_override("separation", 8)
	_staff_popover.add_child(_popover_body)


func apply_safe_area(pl: int, pt: int, pr: int, pb: int) -> void:
	_safe_pl = pl
	_safe_pr = pr
	_safe_pt = pt
	_safe_pb = pb
	_reposition_hq_badge()
	if _staff_popover != null:
		var ov_w: float = maxf(360.0, size.x if size.x > 10.0 else get_viewport_rect().size.x)
		# 员工卡与设施卡互斥，共用右侧安全栏。
		var pop_w: float = minf(432.0 if ThemeFactory.touch_mode_active else 398.0, ov_w - 28.0 - pl - pr)
		var right_x := -14.0 - pr
		_staff_popover.offset_right = right_x
		_staff_popover.offset_left = right_x - pop_w
		_staff_popover.offset_top = 66.0 + float(pt)
		_staff_popover.offset_bottom = 266.0 + float(pt)


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	_selected_staff_id = -1
	_hovered_staff_id = -1
	_hovered_zone = ""
	_hovered_ambient = {}
	_hovered_empty_desk = -1
	_overlay_dimmed = false
	_side_panel_suppressed = false
	if _dim_tween != null and _dim_tween.is_valid():
		_dim_tween.kill()
		_dim_tween = null
	if _hq_badge != null:
		_hq_badge.modulate.a = 1.0
	if _staff_popover != null:
		_staff_popover.modulate.a = 1.0
	_staff_rail_sig = ""
	_actor_flip_t.clear()
	_actor_walk_phase.clear()
	_pending_anim_dt = 0.0
	_active_bubble.clear()
	_bubble_cooldown = 4.0
	_rd_chip_cd = 2.4
	if state != null:
		_bubble_rng.seed = state.rng_seed + 1984
	clear_floaters()
	refresh_drawer()
	queue_redraw()


static func era_label_for_year(y: int) -> String:
	if y >= 2020:
		return "AI智算时代"
	if y >= 2010:
		return "移动互联时代"
	if y >= 2001:
		return "宽带互联时代"
	if y >= 1993:
		return "电脑城时代"
	return "电子街起步"


static func decade_visual_era(y: int) -> int:
	if y >= 2020:
		return 3
	if y >= 2010:
		return 2
	if y >= 1993:
		return 1
	return 0


func refresh_drawer() -> void:
	# 总部档位（背景贴图档位）可能刚变：立刻让静态层缓存键失效
	_sync_static_layer()
	if state == null or data == null or _hq_badge == null:
		return
	var tier: int = clampi(state.office_tier, 1, 3)
	var y_hq: int = state.year
	var era_tag_hq: String = era_label_for_year(y_hq)
	_hq_title.text = "Lv.%d %s" % [tier, _tier_name(tier)]
	_hq_title.tooltip_text = "%d年 · %s · 总部实景剖面随年代与资产规模演进" % [y_hq, era_tag_hq]
	if _hq_exp_btn != null:
		if tier >= 3:
			_hq_exp_btn.text = "设施"
			ThemeFactory.style_hud_button(_hq_exp_btn, ThemeFactory.COL_GOLD, 7, 5, 2)
		else:
			_hq_exp_btn.text = "扩建"
			ThemeFactory.style_role_button(_hq_exp_btn, "gold", 7)

	var prog_f: float = 1.0
	var max_label_hq: String = "中关村实业老总部" if y_hq <= 1990 else ("海淀科创总部大厦" if y_hq <= 2004 else "现代旗舰总部")
	var goal_s: String = "%s · 声望 %s/100 · 净资产 %s" % [max_label_hq, state.fmt_rep(), ThemeFactory.fmt_compact_money(state.net_worth(data))]
	var tier_req: Dictionary = EstateSim.office_tier_requirements(state)
	var built_n: int = int(tier_req["built_cnt"])
	var t2_cash: int = maxi(1, int(tier_req["tier2_cash"]))
	var t3_cash: int = maxi(1, int(tier_req["tier3_cash"]))
	if tier == 1:
		prog_f = clampf(maxf(float(built_n) / 2.0, maxf(float(state.staff.size()) / 5.0, float(maxi(0, state.cash)) / float(t2_cash))), 0.08, 0.99)
		goal_s = "升Lv.2：据点 %d/2 · 团队 %d/5 · 现金 %s/%s" % [built_n, state.staff.size(), ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.fmt_compact_money(t2_cash)]
	elif tier == 2:
		prog_f = clampf(maxf(float(built_n) / 3.0, float(maxi(0, state.cash)) / float(t3_cash)), 0.12, 0.99)
		goal_s = "升Lv.3：买断整栋 或 据点 %d/3 或 现金 %s" % [built_n, ThemeFactory.fmt_compact_money(t3_cash)]
	_hq_prog.value = prog_f * 100.0
	_hq_goal.text = goal_s
	_hq_pulse.text = "工位 %d/%d  ·  月薪 %s  ·  均忠诚 %d分" % [
		state.staff.size(),
		EstateSim.total_staff_capacity(state),
		ThemeFactory.fmt_compact_money(TalentSim.total_monthly_payroll(state)),
		_avg_loyalty(),
	]

	# 更新三部门设施等级、实效加成与原地升级按钮（对照 #14）
	var fbon: Dictionary = EstateSim.facility_bonuses(state)
	var lab_lv: int = int(fbon.get("lab_level", 0))
	var lab_max: int = EstateSim.facility_max_level("lab")
	var sales_lv: int = int(fbon.get("sales_level", 0))
	var sales_max: int = EstateSim.facility_max_level("sales")
	var mgmt_lv: int = int(fbon.get("mgmt_level", 0))
	var mgmt_max: int = EstateSim.facility_max_level("mgmt")
	if _hq_dept_lab_btn != null:
		var rd_bonus_pct: int = int(round(float(fbon.get("rd_speed_bonus", 0.0)) * 100.0))
		_hq_dept_lab_btn.text = "研发实验室 Lv.%d (%s)" % [lab_lv, ("+%d%%研速" % rd_bonus_pct) if rd_bonus_pct > 0 else "基础工位"]
	if _hq_dept_sales_btn != null:
		var slot_bonus: int = int(fbon.get("extra_agency_slots", 0))
		var sales_nm: String = "门市销售柜台" if y_hq <= 1990 else "销售旗舰展厅"
		_hq_dept_sales_btn.text = "%s Lv.%d (%s)" % [sales_nm, sales_lv, ("+%d柜位" % slot_bonus) if slot_bonus > 0 else "基础展柜"]
	if _hq_dept_mgmt_btn != null:
		var disc_pct: int = int(round(float(fbon.get("fixed_cost_discount", 0.0)) * 100.0))
		_hq_dept_mgmt_btn.text = "行政管理部 Lv.%d (%s)" % [mgmt_lv, ("降本%d%%" % disc_pct) if disc_pct > 0 else "基础行政"]
	if _hq_fac_detail != null:
		# 三部门按钮本身已完整展示等级与实效加成，隐藏下方重复的三行明细以减轻对销售展厅的遮挡
		_hq_fac_detail.visible = false

	for upg_spec in [
		{"btn": _hq_upg_lab_btn, "dept": "lab", "lv": lab_lv, "max": lab_max},
		{"btn": _hq_upg_sales_btn, "dept": "sales", "lv": sales_lv, "max": sales_max},
		{"btn": _hq_upg_mgmt_btn, "dept": "mgmt", "lv": mgmt_lv, "max": mgmt_max},
	]:
		var ub: Button = upg_spec["btn"]
		if ub == null:
			continue
		var d_id: String = String(upg_spec["dept"])
		var cur_l: int = int(upg_spec["lv"])
		var max_l: int = int(upg_spec["max"])
		if cur_l >= max_l:
			ub.text = "已满级"
			ub.disabled = true
			ub.tooltip_text = "已升至最高 Lv.%d" % max_l
			UiWidgets.style_console_key(ub, false, ThemeFactory.COL_GOLD, true)
		else:
			var next_cost: int = EstateSim.facility_upgrade_cost(state, d_id, cur_l + 1)
			ub.text = "升级 %s" % ThemeFactory.fmt_compact_money(next_cost)
			ub.disabled = false
			ub.tooltip_text = "升级至 Lv.%d（费用 %s）" % [cur_l + 1, ThemeFactory.fmt_money(next_cost)]
			ThemeFactory.style_role_button(ub, "gold", 6)
			UiWidgets.apply_affordability(ub, state.cash, next_cost)
			if ub.disabled:
				ub.add_theme_stylebox_override("disabled", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_BORDER_LIGHT, 6, 1, 8, 4))
				ub.add_theme_color_override("font_disabled_color", ThemeFactory.COL_MUTED)

	# 底部凹槽保留实时经营告警（研发进度 / 展厅缺货）
	if _hq_live_status != null:
		var rd_s: String = "研发待启"
		if ProgressionSim.is_unlocked(state, "research"):
			if not state.active_projects.is_empty():
				rd_s = "在研 %d%%" % int(round(float(state.active_projects[0].get("progress", 0.0))))
			else:
				rd_s = "研发 %d人空闲" % _staff_in_room("lab").size()
		var shelf_b: Array = _collect_shelf()
		var zero_b: int = 0
		for sb_it in shelf_b:
			if int(sb_it["stock"]) <= 0:
				zero_b += 1
		var sale_s: String = ("展厅缺货 %d款" % zero_b) if zero_b > 0 else ("展厅在售 %d款" % shelf_b.size())
		_hq_live_status.text = "%s  ·  %s" % [rd_s, sale_s]
		_hq_live_status.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_DARK)
	if _hq_mandate_pill != null and _hq_mandate_lbl != null:
		var m_id: String = state.strategic_mandate if V38StrategySim.MANDATE_DEFS.has(state.strategic_mandate) else "balanced"
		var m_def: Dictionary = V38StrategySim.MANDATE_DEFS[m_id] as Dictionary
		var is_default_m: bool = (m_id == "balanced")
		_hq_mandate_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(
			ThemeFactory.COL_MANDATE_BG if is_default_m else ThemeFactory.COL_MANDATE_ACTIVE_BG,
			ThemeFactory.COL_CARD_BORDER if is_default_m else ThemeFactory.COL_MANDATE_ACTIVE_FG,
			8, 1, 8, 4
		))
		if _hq_mandate_icon != null:
			_hq_mandate_icon.texture = ThemeFactory.get_v38_icon(String(m_def.get("icon_key", "mandate_balanced")))
		_hq_mandate_lbl.text = "季度总纲 · %s (%s)" % [String(m_def.get("title", "均衡稳健")), String(m_def.get("short_tag", "均衡基准"))]
		_hq_mandate_lbl.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_SUB if is_default_m else ThemeFactory.COL_MANDATE_ACTIVE_FG)
		_hq_mandate_pill.tooltip_text = "%s\n收益：%s\n代价：%s" % [String(m_def.get("title", "")), String(m_def.get("pros_text", "")), String(m_def.get("cons_text", ""))]
	_reposition_hq_badge()

	# 若已选员工已离职则自动收起浮卡
	if _selected_staff_id >= 0 and _find_staff(_selected_staff_id).is_empty():
		_selected_staff_id = -1

	# 先刷新员工站立立绘键，再重建右侧在编团队与弹卡，确保头像与楼层人物 100% 一致
	_refresh_draw_cache()
	_rebuild_staff_rail()
	_rebuild_staff_popover()


func _refresh_draw_cache() -> void:
	_draw_cache_dirty = false
	if state == null:
		_cached_zone_meta.clear()
		_cached_lab_staff.clear()
		_cached_sales_staff.clear()
		_cached_mgmt_staff.clear()
		_cached_staff_char_keys.clear()
		return
	var rd_open: bool = ProgressionSim.is_unlocked(state, "research")
	var shelf: Array = _collect_shelf()
	var zero_cnt: int = 0
	for s_it in shelf:
		if int(s_it["stock"]) <= 0:
			zero_cnt += 1
	var lab_fac_lv: int = clampi(int(state.office_facilities.get("lab", 0)), 0, 3)
	var sales_fac_lv: int = clampi(int(state.office_facilities.get("sales", 0)), 0, 6)
	var mgmt_fac_lv: int = clampi(int(state.office_facilities.get("mgmt", 0)), 0, 3)
	_cached_lab_staff = _staff_in_room("lab")
	_cached_sales_staff = _staff_in_room("sales")
	_cached_mgmt_staff = _staff_in_room("mgmt")
	_cached_staff_cap = EstateSim.total_staff_capacity(state)
	var used_keys: Dictionary = {}
	_cached_staff_char_keys.clear()
	for grp in [_cached_lab_staff, _cached_sales_staff, _cached_mgmt_staff]:
		for m_c in grp:
			var mid_c: int = int((m_c as Dictionary).get("id", -1))
			_cached_staff_char_keys[mid_c] = pick_staff_char_key(m_c as Dictionary, used_keys)
	var rd_tag: String = "3F 研发室"
	if rd_open and not state.active_projects.is_empty():
		var p0: Dictionary = state.active_projects[0]
		rd_tag = "3F 研发 %d%%" % int(round(float(p0.get("progress", 0))))
	elif _cached_lab_staff.size() > 0:
		rd_tag = "3F 研发·%d人" % _cached_lab_staff.size()
	var sales_tag: String = ("1F 展厅·缺%d" % zero_cnt) if zero_cnt > 0 else ("1F 展厅·%d款" % shelf.size())
	var mgmt_tag: String = ("2F 协作·%d人" % _cached_mgmt_staff.size()) if _cached_mgmt_staff.size() > 0 else "2F 协作层"
	_cached_zone_meta = {
		"boss": {"t": "4F 总裁室", "c": ThemeFactory.COL_GOLD, "stars": 0},
		"lab": {"t": rd_tag, "c": ThemeFactory.COL_AGENCY if rd_open else ThemeFactory.COL_MUTED, "stars": 0},
		"mgmt": {"t": mgmt_tag, "c": ThemeFactory.COL_GOLD, "stars": 0},
		"sales": {"t": sales_tag, "c": ThemeFactory.COL_RED if zero_cnt > 0 else ThemeFactory.COL_GREEN, "stars": 0},
		"city_table": {"t": "1F 沙盘 · 切地图", "c": Color("#38BDF8"), "stars": 0},
	}


func _rebuild_staff_rail() -> void:
	if _staff_rail == null or state == null:
		return
	var sig_parts: PackedStringArray = PackedStringArray([
		str(_selected_staff_id),
		"exec:%d,%d,%d" % [int(state.executives.get("cto", -1)), int(state.executives.get("coo", -1)), int(state.executives.get("cfo", -1))],
	])
	for m_sig in state.staff:
		var tid_s: int = int(m_sig.get("id", 0))
		var loy_b: int = int(round(float(clampi(int(m_sig.get("loyalty", 80)), 0, 100)) / 5.0))
		var ck_s: String = String(_cached_staff_char_keys.get(tid_s, ""))
		sig_parts.append("%d:%s:%d:%s:%s" % [tid_s, String(m_sig.get("room", "lab")), loy_b, String(m_sig.get("name", "")), ck_s])
	var sig: String = "|".join(sig_parts)
	if sig == _staff_rail_sig and _staff_rail.get_child_count() > 0:
		return
	_staff_rail_sig = sig
	UiWidgets.clear_children_safe(_staff_rail)

	var has_any_exec: bool = false
	for m in state.staff:
		var tid: int = int(m.get("id", 0))
		var loy: int = clampi(int(m.get("loyalty", 80)), 0, 100)
		var r_key: String = String(m.get("room", "lab"))
		var is_sel: bool = (_selected_staff_id == tid)
		var exec_role: String = TalentSim.executive_role_of(state, tid)
		var exec_code: String = String(_EXEC_CODES.get(exec_role, ""))
		if not exec_code.is_empty():
			has_any_exec = true

		var item_v: VBoxContainer = VBoxContainer.new()
		item_v.add_theme_constant_override("separation", 2)
		item_v.alignment = BoxContainer.ALIGNMENT_BEGIN
		item_v.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_staff_rail.add_child(item_v)

		var av_btn: TextureButton = TextureButton.new()
		av_btn.texture_normal = _get_ringed_portrait(_staff_portrait_tex(m), loy, _room_accent(r_key), is_sel or not exec_code.is_empty())
		av_btn.ignore_texture_size = true
		av_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		av_btn.custom_minimum_size = Vector2(46, 46)
		av_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		av_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var exec_tip: String = (" · ★ %s" % exec_code) if not exec_code.is_empty() else ""
		av_btn.tooltip_text = "%s（%s%s · 忠诚%d）\n点击展开调岗 / 交谈" % [String(m.get("name", "")), _short_room(r_key), exec_tip, loy]
		av_btn.pressed.connect(func() -> void:
			_selected_staff_id = -1 if _selected_staff_id == tid else tid
			_rebuild_staff_rail()
			_rebuild_staff_popover()
			queue_redraw()
		)
		item_v.add_child(av_btn)

		var nm_col: Color = ThemeFactory.COL_GOLD_DARK if (is_sel or not exec_code.is_empty()) else ThemeFactory.COL_TEXT
		var nm_l: Label = UiWidgets.make_label(String(m.get("name", "")), 11, nm_col, true)
		nm_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item_v.add_child(nm_l)

		if not exec_code.is_empty():
			var ex_b: PanelContainer = PanelContainer.new()
			ex_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ex_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ex_b.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GOLD, ThemeFactory.COL_GOLD_DARK, 5, 1, 5, 0))
			var ex_l: Label = UiWidgets.make_label(exec_code, 9, ThemeFactory.COL_BRAND_NAVY, true)
			ex_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ex_b.add_child(ex_l)
			item_v.add_child(ex_b)

	# 右端固定圆形「+ 招贤」快捷入口
	var hire_v: VBoxContainer = VBoxContainer.new()
	hire_v.add_theme_constant_override("separation", 2)
	hire_v.alignment = BoxContainer.ALIGNMENT_BEGIN
	_staff_rail.add_child(hire_v)

	var b_add: Button = Button.new()
	b_add.text = "+"
	b_add.custom_minimum_size = Vector2(46, 46)
	b_add.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_add.add_theme_font_size_override("font_size", 20)
	b_add.add_theme_font_override("font", ThemeFactory.get_bold_font())
	var add_n: StyleBoxFlat = StyleBoxFlat.new()
	add_n.bg_color = ThemeFactory.COL_AMBER_SOFT
	add_n.border_color = ThemeFactory.COL_GOLD
	add_n.set_border_width_all(2)
	add_n.set_corner_radius_all(23)
	var add_h: StyleBoxFlat = add_n.duplicate()
	add_h.bg_color = ThemeFactory.COL_GOLD
	add_h.border_color = ThemeFactory.COL_GOLD_DARK
	b_add.add_theme_stylebox_override("normal", add_n)
	b_add.add_theme_stylebox_override("hover", add_h)
	b_add.add_theme_stylebox_override("pressed", add_h)
	b_add.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_DARK)
	b_add.add_theme_color_override("font_hover_color", Color.WHITE)
	b_add.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b_add.tooltip_text = "前往海淀人才市场 / 名将录招贤纳士"
	b_add.pressed.connect(func() -> void: zone_clicked.emit("mgmt"))
	hire_v.add_child(b_add)

	var hire_l: Label = UiWidgets.make_label("招贤", 11, ThemeFactory.COL_GOLD_DARK, true)
	hire_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hire_v.add_child(hire_l)

	if _staff_scroll != null:
		var total_cells: int = state.staff.size() + 1
		var rows: int = maxi(1, int(ceili(float(total_cells) / 5.0)))
		var row_h: float = 84.0 if has_any_exec else 68.0
		var fit_h: float = clampf(float(rows) * row_h + float(rows - 1) * 8.0 + 4.0, 72.0, 168.0)
		_staff_scroll.custom_minimum_size = Vector2(0.0, fit_h)
		_reposition_hq_badge()


func has_open_staff_popover() -> bool:
	return _staff_popover != null and _staff_popover.visible


func close_staff_popover() -> bool:
	if _selected_staff_id < 0 and not has_open_staff_popover():
		return false
	_selected_staff_id = -1
	_rebuild_staff_popover()
	queue_redraw()
	return true


func _rebuild_staff_popover() -> void:
	if _staff_popover == null or _popover_body == null:
		return
	for ch in _popover_body.get_children():
		_popover_body.remove_child(ch)
		ch.queue_free()

	if _selected_staff_id < 0:
		_apply_side_panel_visibility()
		return

	var m: Dictionary = _find_staff(_selected_staff_id)
	if m.is_empty():
		_selected_staff_id = -1
		_apply_side_panel_visibility()
		return
	_apply_side_panel_visibility()

	var tid: int = int(m.get("id", 0))
	var loy: int = clampi(int(m.get("loyalty", 80)), 0, 100)
	var aff: int = clampi(int(m.get("affection", 40)), 0, 100)
	var r_key: String = String(m.get("room", "lab"))

	# 顶行：圆形肖像 + 姓名/部门 + 关闭按钮
	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 10)
	_popover_body.add_child(top_h)

	var av: TextureRect = TextureRect.new()
	av.texture = _get_ringed_portrait(_staff_portrait_tex(m), loy, _room_accent(r_key), true)
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	av.custom_minimum_size = Vector2(46, 46)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_h.add_child(av)

	var info_v: VBoxContainer = VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 2)
	top_h.add_child(info_v)

	var name_h: HBoxContainer = HBoxContainer.new()
	name_h.add_theme_constant_override("separation", 6)
	info_v.add_child(name_h)
	var exec_role_p: String = TalentSim.executive_role_of(state, tid) if state != null else ""
	var exec_code_p: String = String(_EXEC_CODES.get(exec_role_p, ""))
	if not exec_code_p.is_empty():
		name_h.add_child(UiWidgets.make_badge(exec_code_p, ThemeFactory.COL_GOLD, Color.WHITE))
	var star_s: String = " ★" if aff >= 80 else ""
	name_h.add_child(UiWidgets.make_label("%s · %s%s" % [String(m.get("name", "")), _short_room(r_key), star_s], 15, ThemeFactory.COL_TEXT, true))

	var eff_sal_p: int = TalentSim.effective_monthly_salary(state, m) if state != null else int(m.get("monthly_salary", 600))
	var sal_suf_p: String = " (+15%津贴)" if not exec_code_p.is_empty() else ""
	var details := UiWidgets.make_label("研发: %d · 商务: %d  |  满意度: %d%% · 月薪: ¥%d%s" % [
		int(m.get("tech_skill", 60)), int(m.get("biz_skill", 60)), loy, eff_sal_p, sal_suf_p
	], 11, ThemeFactory.COL_TEXT_SUB)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_v.add_child(details)

	var b_cls: Button = Button.new()
	b_cls.text = "✕"
	b_cls.custom_minimum_size = Vector2(26, 26)
	b_cls.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ThemeFactory.style_close_brass_button(b_cls)
	b_cls.pressed.connect(func() -> void:
		_selected_staff_id = -1
		_rebuild_staff_rail()
		_rebuild_staff_popover()
		queue_redraw()
	)
	top_h.add_child(b_cls)

	var p_div: ColorRect = ColorRect.new()
	p_div.color = ThemeFactory.COL_CARD_BORDER
	p_div.custom_minimum_size = Vector2(0, 1)
	_popover_body.add_child(p_div)

	# 对照设计图 #14：详情卡补齐「状态」与「当前攻坚」两行（全部取自真实 state 字段）
	var st_info: Dictionary = _staff_status_info(m)
	var fac_lv: int = int(state.office_facilities.get(r_key, 0)) if state != null else 0
	var st_col: Color = st_info.get("col", ThemeFactory.COL_TEXT)
	var st_lbl: Label = UiWidgets.make_label("状态：%s · %s Lv.%d" % [
		String(st_info.get("text", "")), _short_room(r_key), fac_lv,
	], 12, st_col, true)
	_popover_body.add_child(st_lbl)
	var proj_cur: Dictionary = st_info.get("project", {}) as Dictionary
	var proj_txt: String = "当前攻坚：暂无在研项目"
	if not proj_cur.is_empty():
		proj_txt = "当前攻坚：%s（%d%%）" % [
			String(proj_cur.get("name", "")),
			int(round(float(proj_cur.get("progress", 0.0)))),
		]
	var proj_lbl: Label = UiWidgets.make_label(proj_txt, 12, ThemeFactory.COL_TEXT_SUB)
	proj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popover_body.add_child(proj_lbl)

	var room_h: HBoxContainer = HBoxContainer.new()
	room_h.add_theme_constant_override("separation", 6)
	_popover_body.add_child(room_h)
	room_h.add_child(UiWidgets.make_label("所属部门:", 11, ThemeFactory.COL_TEXT_SUB, true))
	var reassigned_this_turn: bool = int(m.get("last_reassign_turn", -99)) == state.turn_index
	for rspec in [
		{"k": "lab", "t": "研发室", "c": ThemeFactory.COL_PRIMARY},
		{"k": "sales", "t": "销售展厅", "c": ThemeFactory.COL_AGENCY},
		{"k": "mgmt", "t": "行政协作", "c": ThemeFactory.COL_GOLD},
	]:
		var rk: String = String(rspec["k"])
		var active_r: bool = (rk == r_key)
		var rb: Button = Button.new()
		rb.text = ("✓ " if active_r else "") + String(rspec["t"])
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.custom_minimum_size = Vector2(0, 28)
		var rc: Color = rspec["c"]
		if active_r:
			UiWidgets.style_console_key(rb, true, rc, true)
		else:
			UiWidgets.style_console_key(rb, false, rc, true)
			if reassigned_this_turn:
				rb.disabled = true
				rb.tooltip_text = "本月已为该员工调岗，下月可再次调整"
		rb.pressed.connect(func() -> void:
			if rk != r_key:
				staff_reassigned.emit(tid, rk)
		)
		room_h.add_child(rb)

	var b_chat: Button = Button.new()
	b_chat.text = "一对一谈心 / 委派攻坚 →"
	b_chat.custom_minimum_size = Vector2(0, 34)
	b_chat.add_theme_font_size_override("font_size", 13)
	b_chat.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_role_button(b_chat, "positive", 7)
	UiWidgets.attach_button_juice(b_chat)
	b_chat.pressed.connect(func() -> void: staff_clicked.emit(tid))
	_popover_body.add_child(b_chat)
	if ThemeFactory.touch_mode_active:
		UiWidgets.enforce_touch_targets(_popover_body)


func _ensure_fx_pools() -> void:
	if _fx_pools_ready:
		return
	_fx_pools_ready = true
	_fl_active.resize(FLOATER_POOL_CAP)
	_fl_pos.resize(FLOATER_POOL_CAP)
	_fl_age.resize(FLOATER_POOL_CAP)
	_fl_ttl.resize(FLOATER_POOL_CAP)
	_fl_col.resize(FLOATER_POOL_CAP)
	_fl_text.resize(FLOATER_POOL_CAP)
	for i in range(FLOATER_POOL_CAP):
		_fl_active[i] = 0
		_fl_pos[i] = Vector2.ZERO
		_fl_age[i] = 0.0
		_fl_ttl[i] = 1.6
		_fl_col[i] = ThemeFactory.COL_GOLD
		_fl_text[i] = ""
	_fl_active_count = 0
	_fl_next_slot = 0

	_bp_active.resize(BURST_PARTICLE_CAP)
	_bp_pos.resize(BURST_PARTICLE_CAP)
	_bp_vel.resize(BURST_PARTICLE_CAP)
	_bp_age.resize(BURST_PARTICLE_CAP)
	_bp_ttl.resize(BURST_PARTICLE_CAP)
	_bp_size.resize(BURST_PARTICLE_CAP)
	_bp_col.resize(BURST_PARTICLE_CAP)
	for j in range(BURST_PARTICLE_CAP):
		_bp_active[j] = 0
		_bp_pos[j] = Vector2.ZERO
		_bp_vel[j] = Vector2.ZERO
		_bp_age[j] = 0.0
		_bp_ttl[j] = 1.0
		_bp_size[j] = 3.0
		_bp_col[j] = ThemeFactory.COL_GOLD_LIGHT
	_bp_active_count = 0
	_cheer_label = ""
	_cheer_age = 0.0
	_cheer_ttl = 0.0


func _push_pooled_floater(pos: Vector2, text: String, col: Color, ttl: float) -> void:
	if text.is_empty():
		return
	_ensure_fx_pools()
	var slot: int = -1
	for i in range(FLOATER_POOL_CAP):
		var cand: int = (_fl_next_slot + i) % FLOATER_POOL_CAP
		if _fl_active[cand] == 0:
			slot = cand
			break
	if slot < 0:
		slot = _fl_next_slot
	else:
		_fl_active_count += 1
	_fl_next_slot = (slot + 1) % FLOATER_POOL_CAP
	_fl_active[slot] = 1
	_fl_pos[slot] = pos
	_fl_age[slot] = 0.0
	_fl_ttl[slot] = maxf(0.2, ttl)
	_fl_col[slot] = col
	_fl_text[slot] = text
	queue_redraw()


func clear_floaters() -> void:
	_ensure_fx_pools()
	for i in range(FLOATER_POOL_CAP):
		_fl_active[i] = 0
	_fl_active_count = 0
	for j in range(BURST_PARTICLE_CAP):
		_bp_active[j] = 0
	_bp_active_count = 0
	_cheer_label = ""
	_cheer_age = 0.0
	_cheer_ttl = 0.0
	queue_redraw()


func spawn_floating_gain(text: String, col: Color, world_hint: String = "") -> void:
	if text.is_empty():
		return
	_ensure_fx_pools()
	var hint_room: String = "boss"
	if world_hint == "lab" or world_hint == "research":
		hint_room = "lab"
	elif world_hint == "sales" or world_hint == "mall" or world_hint == "distributor":
		hint_room = "sales"
	elif world_hint == "mgmt" or world_hint == "talent":
		hint_room = "mgmt"
	var stagger_y: float = float(_fl_active_count % 4) * 26.0
	var stagger_x: float = (float(_fl_active_count % 3) - 1.0) * 18.0
	var cheer_avoid_y: float = 28.0 if (_cheer_ttl > 0.0 and _cheer_age < _cheer_ttl) else 0.0
	var anchor: Vector2 = _zone_center(hint_room) + Vector2(stagger_x, -22.0 + cheer_avoid_y - stagger_y)
	_push_pooled_floater(anchor, text, col, 1.6)


func trigger_celebration_burst(label_text: String = "") -> void:
	_ensure_fx_pools()
	var origin: Vector2 = _zone_center("boss") + Vector2(0.0, -18.0)
	if not _staff_rects.is_empty():
		var sum_p: Vector2 = Vector2.ZERO
		var cnt_p: int = 0
		for sr_v in _staff_rects.values():
			var sr: Rect2 = sr_v as Rect2
			sum_p += Vector2(sr.get_center().x, sr.position.y - 8.0)
			cnt_p += 1
		if cnt_p > 0:
			origin = sum_p / float(cnt_p)
	_cheer_label = label_text if not label_text.is_empty() else "★ 全员欢呼！ ★"
	_cheer_age = 0.0
	_cheer_ttl = 2.1
	_cheer_pos = origin + Vector2(0.0, -56.0)
	var warm_ivory: Color = Color(1.0, 0.96, 0.80, 1.0)
	_bp_active_count = BURST_PARTICLE_CAP
	for j in range(BURST_PARTICLE_CAP):
		var ang: float = -PI * 0.88 + (float(j) / float(BURST_PARTICLE_CAP - 1)) * (PI * 0.76)
		var spd: float = 42.0 + float((j * 29) % 44)
		var jitter_x: float = (float((j * 17) % 11) - 5.0) * 7.0
		var jitter_y: float = (float((j * 13) % 7) - 3.0) * 4.0
		_bp_active[j] = 1
		_bp_pos[j] = origin + Vector2(jitter_x, jitter_y)
		_bp_vel[j] = Vector2(cos(ang) * spd, sin(ang) * spd - 22.0)
		_bp_age[j] = 0.0
		_bp_ttl[j] = 1.05 + float(j % 4) * 0.16
		_bp_size[j] = 2.6 + float(j % 3) * 1.1
		if j % 3 == 0:
			_bp_col[j] = ThemeFactory.COL_GOLD
		elif j % 3 == 1:
			_bp_col[j] = ThemeFactory.COL_GOLD_LIGHT
		else:
			_bp_col[j] = warm_ivory
	queue_redraw()


func spawn_turn_floaters(events: Array) -> void:
	_ensure_fx_pools()
	for i in range(FLOATER_POOL_CAP):
		_fl_active[i] = 0
	_fl_active_count = 0
	var idx: int = 0
	for ev in events:
		var t: String = String(ev.get("type", ""))
		var room: String = String(ev.get("room", "boss"))
		var anchor: Vector2 = _zone_center(room)
		if t == "store_sales":
			_push_pooled_floater(anchor + Vector2(0, -24), "+%s 门店回款" % ThemeFactory.fmt_money(int(ev.get("amount", 0))), ThemeFactory.COL_GREEN_DARK, 2.0)
		elif t == "research_completed":
			_push_pooled_floater(anchor + Vector2(0, -30), "自研上市 · %s" % String(ev.get("title", "")), ThemeFactory.COL_AGENCY_DARK, 2.4)
		elif t == "research_progress":
			_push_pooled_floater(anchor + Vector2(0, -14 - idx * 28), String(ev.get("text", "研发推进")), ThemeFactory.COL_PURPLE, 1.8)
			idx += 1
		elif t == "rd_breakthrough":
			_push_pooled_floater(anchor + Vector2(0, -34 - idx * 24), "★ 灵感暴击! 进度+7% 品质+2", ThemeFactory.COL_GOLD_DARK, 2.8)
			idx += 1
		elif t == "rd_hurdle":
			_push_pooled_floater(anchor + Vector2(0, -26 - idx * 24), "Bug! 工程卡壳 · 隐患+7%", ThemeFactory.COL_RED_DARK, 2.5)
			idx += 1
		elif t == "tenant_offer":
			_push_pooled_floater(_zone_center("boss") + Vector2(0, -28), "★ 友商上门求租!", ThemeFactory.COL_GOLD_DARK, 2.5)
		elif t == "fixed_expense":
			var amt: int = int(ev.get("amount", 0))
			if amt < 0:
				_push_pooled_floater(_zone_center("boss") + Vector2(0, -16), "%s 固定支出" % ThemeFactory.fmt_money(amt), ThemeFactory.COL_RED_DARK, 1.8)
		elif t == "staff_left":
			_push_pooled_floater(_zone_center("mgmt") + Vector2(0, -24), String(ev.get("title", "人才流失")), ThemeFactory.COL_RED_DARK, 2.4)


func _zone_center(room_key: String) -> Vector2:
	var k: String = "boss" if room_key == "finance" else room_key
	if _zone_rects.has(k):
		return (_zone_rects[k] as Rect2).get_center()
	return size * 0.5


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	# 恢复显示的第一帧会同步隐藏期间发生的尺寸变化。
	_sync_static_layer()
	if _overlay_dimmed and _dimmed_settled and _fl_active_count == 0 and _bp_active_count == 0 and _cheer_ttl <= 0.0:
		return
	_anim_t += delta
	_pending_anim_dt = minf(0.1, _pending_anim_dt + delta)
	if _fl_active_count > 0:
		for i in range(FLOATER_POOL_CAP):
			if _fl_active[i] == 0:
				continue
			var nxt_a: float = _fl_age[i] + delta
			if nxt_a >= _fl_ttl[i]:
				_fl_active[i] = 0
				_fl_active_count -= 1
			else:
				_fl_age[i] = nxt_a
	if _bp_active_count > 0:
		for j in range(BURST_PARTICLE_CAP):
			if _bp_active[j] == 0:
				continue
			var nxt_ba: float = _bp_age[j] + delta
			if nxt_ba >= _bp_ttl[j]:
				_bp_active[j] = 0
				_bp_active_count -= 1
			else:
				_bp_age[j] = nxt_ba
				var v_cur: Vector2 = _bp_vel[j]
				v_cur.y += 58.0 * delta
				v_cur.x *= maxf(0.0, 1.0 - 1.4 * delta)
				_bp_vel[j] = v_cur
				_bp_pos[j] = _bp_pos[j] + v_cur * delta
	if _cheer_ttl > 0.0:
		_cheer_age += delta
		if _cheer_age >= _cheer_ttl:
			_cheer_ttl = 0.0
			_cheer_label = ""
	_step_ambient_bubble(delta)
	_step_rd_semantic_floaters(delta)
	if visible:
		queue_redraw()
		if _overlay_dimmed:
			_dimmed_settled = true


func _step_ambient_bubble(delta: float) -> void:
	if state == null or state.staff.is_empty():
		_active_bubble.clear()
		return
	if not _active_bubble.is_empty():
		var nxt_age: float = float(_active_bubble.get("age", 0.0)) + delta
		if nxt_age >= float(_active_bubble.get("ttl", 2.6)):
			_active_bubble.clear()
			_bubble_cooldown = _bubble_rng.randf_range(6.0, 9.0)
		else:
			_active_bubble["age"] = nxt_age
		return
	_bubble_cooldown -= delta
	if _bubble_cooldown > 0.0:
		return
	var vis_members: Array = []
	for m in state.staff:
		var mid: int = int(m.get("id", -1))
		if _staff_rects.has(mid):
			vis_members.append(m)
	var pool: Array = vis_members if not vis_members.is_empty() else state.staff
	var pick: Dictionary = pool[_bubble_rng.randi_range(0, pool.size() - 1)]
	var line: String = NpcEventSim.random_office_bubble(state, pick, _bubble_rng)
	if not line.is_empty():
		_active_bubble = {
			"staff_id": int(pick.get("id", -1)),
			"text": line,
			"age": 0.0,
			"ttl": 2.6,
		}
	_bubble_cooldown = _bubble_rng.randf_range(6.0, 9.0)


func _step_rd_semantic_floaters(delta: float) -> void:
	if _overlay_dimmed or state == null or state.active_projects.is_empty() or _staff_rects.is_empty():
		return
	_rd_chip_cd -= delta
	if _rd_chip_cd > 0.0:
		return
	_rd_chip_cd = _bubble_rng.randf_range(2.8, 4.6)
	var lab_rects: Array = []
	for m in state.staff:
		var md: Dictionary = m as Dictionary
		if String(md.get("room", "")) == "lab":
			var mid: int = int(md.get("id", -1))
			if _staff_rects.has(mid):
				lab_rects.append(_staff_rects[mid])
	if lab_rects.is_empty():
		return
	var sr: Rect2 = lab_rects[_bubble_rng.randi_range(0, lab_rects.size() - 1)] as Rect2
	var proj: Dictionary = state.active_projects[0] as Dictionary
	var bug_risk: int = int(proj.get("bug_risk", 0))
	var roll: int = _bubble_rng.randi_range(0, 99)
	var tag: String = "架构+"
	var col: Color = ThemeFactory.COL_AGENCY_DARK
	if roll < 10:
		tag = "★ 灵感!"
		col = ThemeFactory.COL_GOLD_DARK
	elif roll < (36 if bug_risk >= 18 else 24):
		tag = "Bug!"
		col = ThemeFactory.COL_RED_DARK
	elif roll < 56:
		tag = "架构+"
		col = ThemeFactory.COL_AGENCY_DARK
	elif roll < 78:
		tag = "体验+"
		col = ThemeFactory.COL_GREEN_DARK
	else:
		tag = "口碑+"
		col = ThemeFactory.COL_PURPLE
	_push_pooled_floater(Vector2(sr.get_center().x, maxf(96.0, sr.position.y - 12.0)), tag, col, 1.8)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		var prev_z: String = _hovered_zone
		var prev_s: int = _hovered_staff_id
		var prev_a: String = String(_hovered_ambient.get("label", ""))
		var prev_e: int = _hovered_empty_desk
		_hovered_staff_id = _pick_staff(mm.position)
		_hovered_empty_desk = -1 if _hovered_staff_id >= 0 else _pick_empty_desk(mm.position)
		_hovered_ambient = {} if (_hovered_staff_id >= 0 or _hovered_empty_desk >= 0) else _pick_ambient(mm.position)
		_hovered_zone = "" if (_hovered_staff_id >= 0 or _hovered_empty_desk >= 0) else _pick_zone(mm.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (_hovered_staff_id >= 0 or _hovered_empty_desk >= 0 or not _hovered_zone.is_empty()) else Control.CURSOR_ARROW
		if prev_z != _hovered_zone or prev_s != _hovered_staff_id or prev_a != String(_hovered_ambient.get("label", "")) or prev_e != _hovered_empty_desk:
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			# 楼层标签绘制在人物上方，按同一顺序处理命中。
			for zone in _zone_pins:
				if (_zone_pins[zone] as Rect2).has_point(mb.position):
					close_staff_popover()
					zone_clicked.emit(String(zone))
					return
			var sid: int = _pick_staff(mb.position)
			if sid >= 0:
				if _selected_staff_id == sid:
					staff_clicked.emit(sid)
				else:
					_selected_staff_id = sid
					_rebuild_staff_rail()
					_rebuild_staff_popover()
					queue_redraw()
				return
			# 点非员工区若浮卡展开先收起，再响应空工位/房间点击
			if _selected_staff_id >= 0:
				_selected_staff_id = -1
				_rebuild_staff_rail()
				_rebuild_staff_popover()
				queue_redraw()
				return
			var ed_idx: int = _pick_empty_desk(mb.position)
			if ed_idx >= 0:
				zone_clicked.emit("mgmt")
				return
			var zid: String = _pick_zone(mb.position)
			if not zid.is_empty():
				zone_clicked.emit(zid)


func _pick_empty_desk(pos: Vector2) -> int:
	for i in range(_empty_desk_rects.size()):
		var item: Dictionary = _empty_desk_rects[i]
		if (item["rect"] as Rect2).has_point(pos):
			return i
	return -1


func _pick_staff(pos: Vector2) -> int:
	# 优先命中前景（脚部 Y 更大）的员工
	var best_id: int = -1
	var best_y: float = -1.0
	for k in _staff_rects.keys():
		var r: Rect2 = _staff_rects[k]
		if r.has_point(pos) and r.end.y > best_y:
			best_y = r.end.y
			best_id = int(k)
	return best_id


func _pick_ambient(pos: Vector2) -> Dictionary:
	for a in _ambient_rects:
		if (a["rect"] as Rect2).has_point(pos):
			return a
	return {}


func _pick_zone(pos: Vector2) -> String:
	for k in _zone_pins.keys():
		if (_zone_pins[k] as Rect2).has_point(pos):
			return String(k)
	for k in _zone_rects.keys():
		if (_zone_rects[k] as Rect2).has_point(pos):
			return String(k)
	return ""


func _norm_pt(bg: Rect2, n: Vector2) -> Vector2:
	return Vector2(bg.position.x + bg.size.x * n.x, bg.position.y + bg.size.y * n.y)


func _norm_rect(bg: Rect2, nr: Rect2) -> Rect2:
	return Rect2(
		bg.position.x + bg.size.x * nr.position.x,
		bg.position.y + bg.size.y * nr.position.y,
		bg.size.x * nr.size.x,
		bg.size.y * nr.size.y
	)


func _guide_bounds() -> Rect2:
	if is_instance_valid(guide_card) and guide_card.is_visible_in_tree():
		return guide_card.get_global_rect().grow(6.0)
	return Rect2(10 + _safe_pl, 68 + _safe_pt, 440, 146) if _guide_visible else Rect2()


func compute_zone_pin_rect(zid: String, bg_rect: Rect2, chip_w: float, chip_h: float, lift_y: float = 0.0) -> Rect2:
	var tier: int = _visual_tier()
	var layout: Dictionary = TIER_LAYOUTS.get(tier, TIER_LAYOUTS[1])
	var rooms_cfg: Dictionary = layout["rooms"]
	var rcfg: Dictionary = rooms_cfg.get(zid, {"pin": Vector2(0.055, 0.5)})
	var pin_c: Vector2 = _norm_pt(bg_rect, rcfg["pin"])
	var vp_w: float = size.x if size.x > 10.0 else bg_rect.size.x
	var chip_x := 10.0 + _safe_pl
	if zid == "city_table":
		chip_x = clampf(pin_c.x - chip_w * 0.5, chip_x, maxf(chip_x, vp_w - chip_w - 368.0 - _safe_pr))
	var vp_h := size.y if size.y > 10.0 else bg_rect.size.y
	var chip_y := clampf(pin_c.y - chip_h * 0.5 + lift_y, 76.0 + _safe_pt, vp_h - _safe_pb - 76.0 - chip_h)
	var guide := _guide_bounds()
	if guide.intersects(Rect2(chip_x, chip_y, chip_w, chip_h)):
		# 严禁把楼层铭牌向右推进建筑室内遮挡总裁/员工头部，始终留在左侧天空边栏紧贴引导卡下方顺排
		var stack_off: float = 4.0 if zid == "boss" else 36.0
		chip_y = clampf(guide.end.y + stack_off, 76.0 + _safe_pt, vp_h - _safe_pb - 76.0 - chip_h)
	return Rect2(chip_x, chip_y, chip_w, chip_h)


func _draw() -> void:
	if state == null:
		return
	var bold_font: Font = ThemeFactory.get_bold_font()
	var tier: int = _visual_tier()
	var layout: Dictionary = TIER_LAYOUTS.get(tier, TIER_LAYOUTS[1])
	_staff_rects.clear()
	_ambient_rects.clear()
	_empty_desk_rects.clear()
	_zone_rects.clear()
	_zone_pins.clear()

	# 1. 静态内容（底色 / 背景贴图 / 顶部底部柔光带）已搬到静态层 _static_layer，
	#    父层只保留全部动态绘制（人物 / 空间胶囊 / 悬停卡 / 忠诚红泡 / 飘字 / 选中地环）。
	#    背景贴图矩形仍要在父层算一遍：人物的落点依赖它。
	var bg_rect: Rect2 = _compute_bg_rect(size, tier)

	# 2. 按三档底图精确校准的 5 大房间热区（复用 refresh_drawer 缓存的经营摘要，避免 60 FPS 每帧重算）
	if _draw_cache_dirty or _cached_zone_meta.is_empty():
		_refresh_draw_cache()
	var rooms_cfg: Dictionary = layout["rooms"]
	var lab_staff: Array = _cached_lab_staff
	var sales_staff: Array = _cached_sales_staff
	var mgmt_staff: Array = _cached_mgmt_staff
	var zone_meta: Dictionary = _cached_zone_meta

	# 仅记录不可见房间点击热区，绝不在 2.5D 斜角建筑上叠加突兀平面矩形框
	for zid in rooms_cfg.keys():
		var rcfg: Dictionary = rooms_cfg[zid]
		_zone_rects[zid] = _norm_rect(bg_rect, rcfg["rect"])

	var dt_anim: float = _pending_anim_dt
	_pending_anim_dt = 0.0

	# 3. 收集全部 5.5 头身 3/4 轴测写实人物，严格按脚部 Y 轴深度排序绘制
	var actors: Array = []

	var lab_slots: Array = layout["lab_slots"]
	for i in range(mini(lab_slots.size(), lab_staff.size())):
		var m_l: Dictionary = lab_staff[i]
		var mid_l: int = int(m_l.get("id", i))
		actors.append({
			"kind": "staff",
			"actor_id": "staff:%d" % mid_l,
			"char_key": String(_cached_staff_char_keys.get(mid_l, "char_rd_m")),
			"feet": _norm_pt(bg_rect, lab_slots[i]),
			"member": m_l,
			"depth": 0.94,
			"pose": "work",
			"flip_h": (i % 2 == 1),
			"move_speed": 0.0,
			"dept_col": ThemeFactory.COL_AGENCY,
		})

	var sales_slots: Array = layout["sales_slots"]
	for i in range(mini(sales_slots.size(), sales_staff.size())):
		var m_s: Dictionary = sales_staff[i]
		var mid_s: int = int(m_s.get("id", i))
		actors.append({
			"kind": "staff",
			"actor_id": "staff:%d" % mid_s,
			"char_key": String(_cached_staff_char_keys.get(mid_s, "char_sales_m")),
			"feet": _norm_pt(bg_rect, sales_slots[i]),
			"member": m_s,
			"depth": 0.95,
			"pose": "pitch",
			"flip_h": (i == 1),
			"move_speed": 0.0,
			"dept_col": ThemeFactory.COL_GREEN,
		})

	var guest_slots: Array = layout["guest_slots"]
	var guest_keys: Array = ["char_guest_m", "char_guest_f"]
	for ci in range(mini(guest_slots.size(), guest_keys.size())):
		var base_g: Vector2 = _norm_pt(bg_rect, guest_slots[ci])
		var g_pat: Dictionary = _sample_patrol_state(_anim_t + float(ci) * 5.3, 15.0 + float(ci) * 2.4, 0.42, Vector2(18.0, 0.0))
		var gpos: Vector2 = base_g + (g_pat["offset"] as Vector2)
		var gspd: float = float(g_pat["speed"])
		actors.append({
			"kind": "ambient",
			"actor_id": "guest:%d" % ci,
			"feet": gpos,
			"char_key": guest_keys[ci],
			"label": "展厅访客",
			"short_role": "访客",
			"depth": 0.96,
			"pose": "walk" if gspd > 0.25 else "idle",
			"flip_h": bool(g_pat["flip_h"]),
			"move_speed": gspd,
			"phase": float(ci) * 1.7,
			"vip": false,
		})

	var mgmt_slots: Array = layout["mgmt_slots"]
	for i in range(mini(mgmt_slots.size(), mgmt_staff.size())):
		var m_pat: Dictionary = _sample_patrol_state(_anim_t + float(i) * 4.8, 16.5 + float(i) * 2.0, 0.48, Vector2(16.0, 0.0))
		var mp: Vector2 = _norm_pt(bg_rect, mgmt_slots[i]) + (m_pat["offset"] as Vector2)
		var mspd: float = float(m_pat["speed"])
		var mid_m: int = int(mgmt_staff[i].get("id", i))
		actors.append({
			"kind": "staff",
			"actor_id": "staff:%d" % mid_m,
			"char_key": String(_cached_staff_char_keys.get(mid_m, "char_mgmt_m")),
			"feet": mp,
			"member": mgmt_staff[i],
			"depth": 1.02,
			"pose": "walk" if mspd > 0.25 else "work",
			"flip_h": bool(m_pat["flip_h"]),
			"move_speed": mspd,
			"dept_col": ThemeFactory.COL_PURPLE,
		})

	# 行政前台（在协作层平层地面自然漫步）
	var a_pat: Dictionary = _sample_patrol_state(_anim_t + 2.1, 17.5, 0.50, Vector2(18.0, 0.0))
	var admin_p: Vector2 = _norm_pt(bg_rect, layout["admin_pos"]) + (a_pat["offset"] as Vector2)
	var admin_spd: float = float(a_pat["speed"])
	actors.append({
		"kind": "ambient",
		"actor_id": "admin",
		"feet": admin_p,
		"char_key": "char_admin_f",
		"label": "行政前台",
		"short_role": "前台",
		"depth": 1.01,
		"pose": "walk" if admin_spd > 0.25 else "idle",
		"flip_h": bool(a_pat["flip_h"]),
		"move_speed": admin_spd,
		"phase": 0.9,
		"vip": false,
	})

	# 总裁本人（严格立于总裁办公桌旁开阔地面，匹配门框真实比例）
	actors.append({
		"kind": "ambient",
		"actor_id": "boss",
		"feet": _norm_pt(bg_rect, layout["boss_pos"]),
		"char_key": "char_boss",
		"label": "总裁 · 本人",
		"short_role": "总裁",
		"depth": 1.04,
		"pose": "idle",
		"flip_h": false,
		"move_speed": 0.0,
		"phase": 0.0,
		"vip": true,
	})

	# 规划顾问（立于中关村沙盘左侧开阔地面，面向沙盘）
	actors.append({
		"kind": "ambient",
		"actor_id": "advisor",
		"feet": _norm_pt(bg_rect, layout["advisor_pos"]),
		"char_key": "char_advisor",
		"label": "规划顾问",
		"short_role": "顾问",
		"depth": 1.03,
		"pose": "idle",
		"flip_h": false,
		"move_speed": 0.0,
		"phase": 1.3,
		"vip": false,
	})

	actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["feet"] as Vector2).y < (b["feet"] as Vector2).y
	)

	var base_char_h: float = bg_rect.size.y * float(layout.get("char_scale", 0.160))
	for act in actors:
		var feet: Vector2 = act["feet"]
		var ch_h: float = base_char_h * float(act["depth"])
		var aid: String = String(act["actor_id"])
		var flip_t: float = step_actor_flip(aid, bool(act["flip_h"]), dt_anim)
		var move_spd: float = float(act.get("move_speed", 0.0))
		var walk_ph: float = step_walk_phase(aid, move_spd, dt_anim)
		if String(act["kind"]) == "staff":
			_draw_staff_actor(feet, ch_h, act["member"], String(act.get("char_key", "")), String(act["pose"]), flip_t, move_spd, walk_ph, act["dept_col"], bold_font)
		else:
			var r_amb: Rect2 = _draw_painterly_person(feet, ch_h, String(act["char_key"]), String(act["pose"]), flip_t, _anim_t + float(act["phase"]), bool(act["vip"]), false, false, move_spd, walk_ph)
			var a_lbl: String = String(act["label"])
			_ambient_rects.append({"rect": r_amb, "feet": feet, "label": a_lbl, "short_role": String(act.get("short_role", "")), "vip": bool(act["vip"])})
			if not _overlay_dimmed and String(_hovered_ambient.get("label", "")) != a_lbl:
				_draw_ambient_role_tag(feet, String(act.get("short_role", "")), bool(act["vip"]), bold_font)

	# 3b. 招贤入口已统一整合进右侧深海蓝管理栏「+ 招贤」，不再在楼层墙面堆叠杂乱虚线标签

	# 3c. 研发室首名在岗工程师头顶实时项目迷你进度条（直觉感知在研脉冲）
	if not _overlay_dimmed and not state.active_projects.is_empty() and not lab_staff.is_empty():
		var lead_id: int = -1
		var lead_loy: int = 80
		for lm in lab_staff:
			var lmid: int = int(lm.get("id", -1))
			if _staff_rects.has(lmid):
				lead_id = lmid
				lead_loy = int(lm.get("loyalty", 80))
				break
		if lead_id >= 0 and _hovered_staff_id != lead_id:
			var p_cur: Dictionary = state.active_projects[0]
			var pct_val: float = clampf(float(p_cur.get("progress", 0.0)), 0.0, 100.0)
			var sr_l: Rect2 = _staff_rects[lead_id]
			var pb_w: float = 78.0
			var pb_h: float = 18.0
			var pb_x: float = clampf(sr_l.get_center().x - pb_w * 0.5, 16.0, maxf(16.0, size.x - pb_w - 16.0))
			var pb_y: float = maxf(80.0, sr_l.position.y - (42.0 if lead_loy < 60 else 22.0))
			var pb_r: Rect2 = Rect2(pb_x, pb_y, pb_w, pb_h)
			_draw_name_box.border_color = ThemeFactory.COL_HUD_GOLD_BORDER
			draw_style_box(_draw_name_box, pb_r)
			var pt_txt: String = "研发 %d%%" % int(round(pct_val))
			var ptw: float = bold_font.get_string_size(pt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			draw_string(bold_font, Vector2(pb_r.position.x + (pb_r.size.x - ptw) * 0.5, pb_r.position.y + 10.5), pt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeFactory.COL_GOLD_DARK)
			var tr_w: float = pb_r.size.x - 12.0
			draw_rect(Rect2(pb_r.position.x + 6.0, pb_r.position.y + 13.0, tr_w, 2.5), ThemeFactory.COL_BAY_BG, true)
			draw_rect(Rect2(pb_r.position.x + 6.0, pb_r.position.y + 13.0, maxf(3.0, tr_w * pct_val / 100.0), 2.5), ThemeFactory.COL_GOLD, true)

	# 3d. 在研项目 3F 研发室桌面周期性金色灵感星点微动效（纯数学参数，零分配）
	if not _overlay_dimmed and not state.active_projects.is_empty() and rooms_cfg.has("lab"):
		var lab_r_fx: Rect2 = _zone_rects.get("lab", Rect2())
		if lab_r_fx.size.x > 40.0 and lab_r_fx.size.y > 20.0:
			var gold_c: Color = ThemeFactory.COL_GOLD_LIGHT
			for si in range(RD_SPARK_COUNT):
				var sp_phase: float = fposmod(_anim_t * 0.58 + float(si) * 0.173, 1.0)
				var sp_a: float = sin(sp_phase * PI)
				if sp_a <= 0.04:
					continue
				var sx_u: float = 0.16 + float(si) * 0.135 + sin(_anim_t * 1.1 + float(si) * 2.1) * 0.015
				var sy_base: float = lab_r_fx.position.y + lab_r_fx.size.y * 0.62
				var sp_pt: Vector2 = Vector2(lab_r_fx.position.x + lab_r_fx.size.x * sx_u, sy_base - sp_phase * 22.0)
				var sp_rad: float = 2.2 + sp_a * 2.0
				draw_circle(sp_pt, sp_rad * 2.1, Color(gold_c.r, gold_c.g, gold_c.b, 0.18 * sp_a))
				draw_line(sp_pt + Vector2(-sp_rad * 1.6, 0.0), sp_pt + Vector2(sp_rad * 1.6, 0.0), Color(gold_c.r, gold_c.g, gold_c.b, 0.78 * sp_a), 1.2, true)
				draw_line(sp_pt + Vector2(0.0, -sp_rad * 1.6), sp_pt + Vector2(0.0, sp_rad * 1.6), Color(gold_c.r, gold_c.g, gold_c.b, 0.78 * sp_a), 1.2, true)
				draw_circle(sp_pt, 1.5, Color(1.0, 0.98, 0.88, 0.92 * sp_a))

	# 3e. 2020+ AI智算时代 1F 全息城市沙盘微光脉冲环（零每帧对象分配）
	if not _overlay_dimmed and state.year >= 2020 and rooms_cfg.has("city_table"):
		var ct_cfg: Dictionary = rooms_cfg["city_table"] as Dictionary
		var ct_pt: Vector2 = _norm_pt(bg_rect, ct_cfg.get("pin", Vector2(0.58, 0.78))) + Vector2(0.0, 14.0)
		var holo_p: float = 0.5 + 0.5 * sin(_anim_t * 2.4)
		var r_h: float = 20.0 + holo_p * 8.0
		var holo_c: Color = Color(0.28, 0.84, 0.96, 0.28 * (1.0 - holo_p * 0.45))
		draw_arc(ct_pt, r_h, 0.0, TAU, 28, holo_c, 1.5, true)

	# 4. 建筑风房间铭牌置顶绘制（暖白博物纸底 + 2.5px 语义顶条 + 墨绿字，自动避让左上任务引导卡）
	for zid in rooms_cfg.keys():
		if _overlay_dimmed:
			break
		var zc: Color = zone_meta[zid]["c"]
		var hov: bool = (_hovered_zone == String(zid))
		var lift_y: float = -3.0 if hov else 0.0
		var stars: int = int(zone_meta[zid].get("stars", 0))
		var star_txt: String = (" " + "★".repeat(stars)) if stars > 0 else ""
		var lbl: String = String(zone_meta[zid]["t"]) + (" →" if hov else "")
		var lw: float = bold_font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var sw_star: float = bold_font.get_string_size(star_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if not star_txt.is_empty() else 0.0
		var pad_extra: float = 28.0 if hov else 24.0
		var chip_w: float = lw + sw_star + pad_extra
		var chip_h: float = 30.0 if hov else 28.0
		var chip: Rect2 = compute_zone_pin_rect(String(zid), bg_rect, chip_w, chip_h, lift_y)
		_zone_pins[zid] = chip
		if hov:
			_draw_pin_hover_box.border_color = ThemeFactory.COL_AGENCY
			draw_style_box(_draw_pin_hover_box, chip)
			var tip_cx: float = chip.get_center().x
			var tip_y: float = chip.end.y
			draw_colored_polygon(PackedVector2Array([
				Vector2(tip_cx - 5.0, tip_y - 1.0),
				Vector2(tip_cx + 5.0, tip_y - 1.0),
				Vector2(tip_cx, tip_y + 5.0),
			]), ThemeFactory.COL_AGENCY)
		else:
			_draw_pin_box.border_color = Color(zc.r, zc.g, zc.b, 0.65)
			draw_style_box(_draw_pin_box, chip)
			draw_rect(Rect2(chip.position.x + 2.0, chip.position.y + 5.0, 3.0, chip.size.y - 10.0), zc, true)
		var dot_r: float = (3.4 + sin(_anim_t * 6.0) * 0.4) if hov else 2.8
		draw_circle(chip.position + Vector2(12.0, chip_h * 0.5 + 0.5), dot_r, ThemeFactory.COL_AGENCY if hov else zc)
		var txt_col: Color = ThemeFactory.COL_AGENCY_DARK if hov else ThemeFactory.COL_TEXT
		var star_col: Color = ThemeFactory.COL_GOLD_DARK
		draw_string(bold_font, chip.position + Vector2(20.0, chip_h * 0.5 + 4.5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, txt_col)
		if not star_txt.is_empty():
			draw_string(bold_font, chip.position + Vector2(20.0 + lw, chip_h * 0.5 + 4.5), star_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, star_col)

	# 4b. 轻量员工环境气泡（严格绘制在动态父层，绝不触发静态层重绘）
	if not _active_bubble.is_empty() and _draw_bubble_box != null:
		var b_sid: int = int(_active_bubble.get("staff_id", -1))
		if _staff_rects.has(b_sid) and _hovered_staff_id != b_sid:
			var b_age: float = float(_active_bubble.get("age", 0.0))
			var b_ttl: float = maxf(0.1, float(_active_bubble.get("ttl", 2.6)))
			var b_alpha: float = clampf(minf(b_age / 0.22, (b_ttl - b_age) / 0.35), 0.0, 1.0)
			if b_alpha > 0.02:
				var b_txt: String = String(_active_bubble.get("text", ""))
				var b_ts: Vector2 = bold_font.get_string_size(b_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
				var b_w: float = b_ts.x + 18.0
				var b_h: float = 24.0
				var sr_b: Rect2 = _staff_rects[b_sid]
				var bx: float = clampf(sr_b.get_center().x - b_w * 0.5, 12.0, maxf(12.0, size.x - b_w - 12.0))
				var by: float = maxf(72.0, sr_b.position.y - b_h - 10.0 - (1.0 - b_alpha) * 4.0)
				var br_b: Rect2 = Rect2(bx, by, b_w, b_h)
				# 自动避让全部房间铭牌以及总部设施浮卡，绝不裁切或被卡片遮挡
				var avoid_rects: Array[Rect2] = []
				for zp_r in _zone_pins.values():
					avoid_rects.append((zp_r as Rect2).grow(4.0))
				if _guide_visible:
					avoid_rects.append(_guide_bounds())
				if _hq_badge != null and _hq_badge.visible and _hq_badge.modulate.a > 0.1:
					avoid_rects.append(_hq_badge.get_rect().grow(6.0))
				if _staff_popover != null and _staff_popover.visible and _staff_popover.modulate.a > 0.1:
					avoid_rects.append(_staff_popover.get_rect().grow(6.0))
				for zrect in avoid_rects:
					if br_b.intersects(zrect):
						if zrect.position.x > size.x * 0.5 and zrect.position.x - b_w - 8.0 >= 14.0:
							br_b.position.x = zrect.position.x - b_w - 8.0
						elif zrect.end.x + b_w + 8.0 <= size.x - 14.0:
							br_b.position.x = zrect.end.x + 8.0
						else:
							var try_above: float = zrect.position.y - b_h - 6.0
							if try_above >= 70.0:
								br_b.position.y = try_above
							else:
								br_b.position.y = zrect.end.y + 6.0
				br_b.position.x = clampf(br_b.position.x, 14.0, maxf(14.0, size.x - b_w - 14.0))
				br_b.position.y = clampf(br_b.position.y, 70.0, maxf(70.0, size.y - b_h - 92.0))
				_draw_bubble_box.bg_color = Color(0.988, 0.992, 0.998, 0.97 * b_alpha)
				_draw_bubble_box.border_color = Color(ThemeFactory.COL_AGENCY.r, ThemeFactory.COL_AGENCY.g, ThemeFactory.COL_AGENCY.b, 0.72 * b_alpha)
				draw_style_box(_draw_bubble_box, br_b)
				var tail_x: float = clampf(sr_b.get_center().x, br_b.position.x + 12.0, br_b.end.x - 12.0)
				draw_colored_polygon(PackedVector2Array([
					Vector2(tail_x - 5.0, br_b.end.y - 1.0),
					Vector2(tail_x + 5.0, br_b.end.y - 1.0),
					Vector2(tail_x, br_b.end.y + 5.5),
				]), Color(0.988, 0.992, 0.998, 0.97 * b_alpha))
				draw_string(bold_font, Vector2(br_b.position.x + 9.0, br_b.position.y + 16.0), b_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(ThemeFactory.COL_TEXT.r, ThemeFactory.COL_TEXT.g, ThemeFactory.COL_TEXT.b, b_alpha))

	# 5. 悬停环境角色时才浮现轻盈身份标签（常态保持画布纯粹干净）
	if not _hovered_ambient.is_empty():
		var a_feet: Vector2 = _hovered_ambient["feet"]
		var a_lbl: String = String(_hovered_ambient["label"])
		var a_col: Color = ThemeFactory.COL_GOLD if bool(_hovered_ambient.get("vip", false)) else ThemeFactory.COL_CARD_BORDER
		_draw_mini_nameplate(a_feet, a_lbl, a_col, -1, bold_font)

	# 6. 悬停在职员工时浮现精致头像快览卡
	if _hovered_staff_id >= 0 and _hovered_staff_id != _selected_staff_id:
		var m_hov: Dictionary = _find_staff(_hovered_staff_id)
		if not m_hov.is_empty() and _staff_rects.has(_hovered_staff_id):
			var hr: Rect2 = _staff_rects[_hovered_staff_id]
			_draw_staff_hover_card(Vector2(hr.get_center().x, hr.position.y - 6.0), m_hov, bold_font)

	# 7. 欢呼爆发暖金光晕微粒子 + 欢呼气泡（固定 16 槽预分配，零分配）
	if _bp_active_count > 0:
		for j in range(BURST_PARTICLE_CAP):
			if _bp_active[j] == 0:
				continue
			var bp_prog: float = clampf(_bp_age[j] / maxf(0.1, _bp_ttl[j]), 0.0, 1.0)
			var bp_a: float = clampf((1.0 - bp_prog) * 1.35, 0.0, 1.0)
			var bp_c: Color = _bp_col[j]
			var bp_pt: Vector2 = _bp_pos[j]
			var bp_r: float = _bp_size[j] * (1.0 - bp_prog * 0.35)
			draw_circle(bp_pt, bp_r * 2.4, Color(bp_c.r, bp_c.g, bp_c.b, 0.22 * bp_a))
			draw_circle(bp_pt, bp_r, Color(bp_c.r, bp_c.g, bp_c.b, 0.94 * bp_a))

	if _cheer_ttl > 0.0 and not _cheer_label.is_empty():
		var ch_prog: float = clampf(_cheer_age / _cheer_ttl, 0.0, 1.0)
		var ch_a: float = clampf(minf(_cheer_age / 0.16, (_cheer_ttl - _cheer_age) / 0.42), 0.0, 1.0)
		var ch_rise: float = (1.0 - (1.0 - ch_prog) * (1.0 - ch_prog)) * 28.0
		var ch_ts: Vector2 = bold_font.get_string_size(_cheer_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var ch_x: float = clampf(_cheer_pos.x - ch_ts.x * 0.5 - 14.0, 16.0, maxf(16.0, size.x - ch_ts.x - 44.0))
		var ch_y: float = maxf(76.0, _cheer_pos.y - ch_rise - ch_ts.y - 8.0)
		var ch_r: Rect2 = Rect2(ch_x, ch_y, ch_ts.x + 28.0, ch_ts.y + 14.0)
		_draw_floater_box.bg_color = Color(ThemeFactory.COL_HUD_BG.r, ThemeFactory.COL_HUD_BG.g, ThemeFactory.COL_HUD_BG.b, 0.96 * ch_a)
		_draw_floater_box.border_color = Color(ThemeFactory.COL_GOLD_LIGHT.r, ThemeFactory.COL_GOLD_LIGHT.g, ThemeFactory.COL_GOLD_LIGHT.b, ch_a)
		draw_style_box(_draw_floater_box, ch_r)
		draw_string(bold_font, Vector2(ch_r.position.x + 14.0, ch_r.position.y + ch_ts.y + 3.0), _cheer_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(ThemeFactory.COL_GOLD_LIGHT.r, ThemeFactory.COL_GOLD_LIGHT.g, ThemeFactory.COL_GOLD_LIGHT.b, ch_a))

	# 8. 回合经营飘字演出胶囊（固定容量对象池，零每帧分配）
	if _fl_active_count > 0:
		for i in range(FLOATER_POOL_CAP):
			if _fl_active[i] == 0:
				continue
			var prog: float = clampf(_fl_age[i] / maxf(0.1, _fl_ttl[i]), 0.0, 1.0)
			var ease_rise: float = (1.0 - (1.0 - prog) * (1.0 - prog)) * 52.0
			var fp: Vector2 = _fl_pos[i] + Vector2(0.0, -ease_rise)
			var col: Color = _fl_col[i]
			var a: float = clampf(minf(_fl_age[i] / 0.14, (1.0 - prog) * 1.45), 0.0, 1.0)
			var txt: String = _fl_text[i]
			var ts: Vector2 = bold_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
			var fr_x: float = clampf(fp.x - ts.x * 0.5 - 12.0, 14.0, maxf(14.0, size.x - ts.x - 38.0))
			var fr_y: float = maxf(72.0, fp.y - ts.y - 5.0)
			var fr: Rect2 = Rect2(fr_x, fr_y, ts.x + 24.0, ts.y + 12.0)
			_draw_floater_box.bg_color = Color(ThemeFactory.COL_HUD_BG.r, ThemeFactory.COL_HUD_BG.g, ThemeFactory.COL_HUD_BG.b, 0.96 * a)
			_draw_floater_box.border_color = Color(col.r, col.g, col.b, a)
			draw_style_box(_draw_floater_box, fr)
			draw_string(bold_font, Vector2(fr.position.x + 12.0, fr.position.y + ts.y + 2.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(col.r, col.g, col.b, a))


static func _sample_patrol_state(t: float, period: float, pause_frac: float, span: Vector2) -> Dictionary:
	# 自然「平滑漫步 → 从容驻足停顿 → 原地转身 → 缓步返回」周期（彻底替代 5px 原地高频来回抽动）
	var p: float = maxf(2.0, period)
	var u: float = fposmod(t, p) / p
	var half_walk: float = maxf(0.10, (1.0 - clampf(pause_frac, 0.15, 0.70)) * 0.5)
	var half_pause: float = (1.0 - half_walk * 2.0) * 0.5
	var t1: float = half_walk
	var t2: float = t1 + half_pause
	var t3: float = t2 + half_walk
	var s: float = 0.0
	var ds_du: float = 0.0
	var flip_h: bool = false
	if u < t1:
		var q: float = u / half_walk
		s = q * q * (3.0 - 2.0 * q)
		ds_du = (6.0 * q * (1.0 - q)) / half_walk
		flip_h = false
	elif u < t2:
		s = 1.0
		ds_du = 0.0
		flip_h = false
	elif u < t3:
		var q2: float = (u - t2) / half_walk
		s = 1.0 - q2 * q2 * (3.0 - 2.0 * q2)
		ds_du = -(6.0 * q2 * (1.0 - q2)) / half_walk
		flip_h = true
	else:
		s = 0.0
		ds_du = 0.0
		flip_h = true
	var off: Vector2 = span * (s - 0.5)
	var vel_px_s: float = absf(ds_du) * span.length() / p
	return {"offset": off, "speed": vel_px_s, "flip_h": flip_h}


func step_walk_phase(actor_id: String, move_speed: float, delta: float) -> float:
	# 逐帧相位积分：phase += dt * freq(spd)，并锁定自然办公步频区间（约 1.3~1.8 步/秒），
	# 杜绝 sin(t * freq(t)) 随运行时间 t 线性爆炸或缓慢踱步时高频快跑抽搐
	var cur: float = float(_actor_walk_phase.get(actor_id, 0.0))
	if delta > 0.0 and move_speed > 0.05:
		var spd: float = minf(move_speed, 14.0)
		var freq: float = GameFeelConfig.CHAR_WALK_BOB_FREQ_BASE + minf(spd * 0.14, 1.6)
		cur = fposmod(cur + delta * freq, TAU)
		_actor_walk_phase[actor_id] = cur
	return cur


func step_actor_flip(actor_id: String, flip_h: bool, delta: float) -> float:
	var target: float = -1.0 if flip_h else 1.0
	if not _actor_flip_t.has(actor_id):
		_actor_flip_t[actor_id] = target
		return target
	var cur: float = float(_actor_flip_t[actor_id])
	if delta <= 0.0 or is_equal_approx(cur, target):
		if is_equal_approx(cur, target):
			_actor_flip_t[actor_id] = target
		return float(_actor_flip_t[actor_id])
	var rate: float = 2.0 / maxf(0.001, GameFeelConfig.CHAR_FLIP_DURATION)
	var nxt: float = move_toward(cur, target, rate * delta)
	_actor_flip_t[actor_id] = nxt
	return nxt


func compute_select_ring_params(anim_t: float) -> Dictionary:
	var phase: float = fposmod(anim_t / GameFeelConfig.CHAR_SELECT_BREATH_PERIOD, 1.0)
	var wave: float = 0.5 + 0.5 * sin(phase * TAU)
	return {
		"phase": phase,
		"scale": lerpf(GameFeelConfig.CHAR_SELECT_RING_SCALE_MIN, GameFeelConfig.CHAR_SELECT_RING_SCALE_MAX, wave),
		"alpha": lerpf(GameFeelConfig.CHAR_SELECT_RING_ALPHA_MIN, GameFeelConfig.CHAR_SELECT_RING_ALPHA_MAX, wave),
	}


func compute_walk_bob(pose: String, t: float, move_speed: float) -> float:
	if pose == "walk":
		var spd: float = maxf(0.0, move_speed)
		if spd <= 0.0001:
			return 0.0
		var amp: float = minf(GameFeelConfig.CHAR_WALK_BOB_MAX_PX, spd * GameFeelConfig.CHAR_WALK_BOB_SPEED_SCALE)
		# 使用定频基波（不再把时变 spd 乘进 t），任何游戏时长下永不发生相位爆炸抖动
		return -absf(sin(t * GameFeelConfig.CHAR_WALK_BOB_FREQ_BASE)) * amp
	return 0.0


static func pick_staff_char_key(member: Dictionary, used_keys: Dictionary) -> String:
	var tid: int = absi(int(member.get("id", 0)))
	var g_str: String = String(member.get("gender", "男")).strip_edges().to_lower()
	var is_female: bool = (g_str == "女" or g_str == "f" or g_str == "female")
	var room_k: String = String(member.get("room", "lab"))
	if room_k != "lab" and room_k != "mgmt":
		room_k = "sales"
	var pool: Array = STAFF_CHAR_POOLS.get("%s_%s" % [room_k, "f" if is_female else "m"], STAFF_CHAR_POOLS["sales_m"])
	# 按员工 id 在本部门前 2 套主打外观间确定性轮换，并跳过当前屏幕已占用的外观
	var order: Array = pool.duplicate()
	if order.size() >= 2 and (tid % 2 == 1):
		var tmp: Variant = order[0]
		order[0] = order[1]
		order[1] = tmp
	for ck_v in order:
		var ck: String = String(ck_v)
		if not used_keys.has(ck):
			used_keys[ck] = true
			used_keys["%s:%s" % [room_k, ck]] = true
			return ck
	for ck_v2 in order:
		var ck2: String = String(ck_v2)
		var rk2: String = "%s:%s" % [room_k, ck2]
		if not used_keys.has(rk2):
			used_keys[rk2] = true
			return ck2
	var fb: String = String(order[tid % order.size()])
	used_keys["%s:%s" % [room_k, fb]] = true
	return fb


func _draw_staff_actor(feet: Vector2, ch_h: float, member: Dictionary, char_key_in: String, pose: String, flip_t: float, move_speed: float, walk_phase: float, dept_col: Color, bold_font: Font) -> void:
	var tid: int = int(member.get("id", 0))
	var is_hov: bool = (_hovered_staff_id == tid)
	var is_sel: bool = (_selected_staff_id == tid)
	var is_leg: bool = bool(member.get("legendary", false))
	var is_partner: bool = int(member.get("affection", 40)) >= 80
	var exec_role: String = TalentSim.executive_role_of(state, tid) if state != null else ""
	var exec_code: String = String(_EXEC_CODES.get(exec_role, ""))
	var is_exec: bool = not exec_code.is_empty()
	var loy: int = clampi(int(member.get("loyalty", 80)), 0, 100)
	var ring_c: Color = ThemeFactory.COL_GOLD if (is_hov or is_sel) else (ThemeFactory.COL_RED if loy < 60 else (ThemeFactory.COL_GOLD if (is_exec or is_leg or is_partner) else dept_col))

	var char_key: String = char_key_in if not char_key_in.is_empty() else pick_staff_char_key(member, {})
	var body_r: Rect2 = _draw_painterly_person(feet, ch_h, char_key, pose, flip_t, _anim_t + float(tid) * 1.1, is_exec or is_leg or is_partner, is_hov, is_sel, move_speed, walk_phase)

	# 仅在忠诚告警（<60）时显示醒目红泡，平时零冗余对话气泡遮挡建筑
	if loy < 60 and not is_hov:
		var tag: String = "忠诚告警!"
		var bw: float = bold_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var br: Rect2 = Rect2(feet.x - bw * 0.5 - 6.0, body_r.position.y - 22.0, bw + 12.0, 17.0)
		draw_style_box(_draw_alert_box, br)
		draw_string(bold_font, br.position + Vector2(6.0, 12.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

	var nr: Rect2 = _draw_mini_nameplate(feet, String(member.get("name", "")), ring_c, loy, bold_font, exec_code)
	_staff_rects[tid] = body_r.merge(nr)

	# 对照设计图 #14：员工状态气泡（研发灵感就绪 / 忠诚稳定）常态浮现于头顶，忠诚告警仍沿用红泡
	if not _overlay_dimmed and not is_hov:
		var st_info: Dictionary = _staff_status_info(member)
		var st_bubble: String = String(st_info.get("bubble", ""))
		if not st_bubble.is_empty():
			var st_col: Color = st_info.get("col", ThemeFactory.COL_PRIMARY)
			var is_lead_staff: bool = bool(st_info.get("is_lead", false))
			var bw2: float = bold_font.get_string_size(st_bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var bubble_dy: float = -48.0 if is_lead_staff else -30.0
			var bx: float = clampf(feet.x - bw2 * 0.5 - 10.0, 8.0, maxf(8.0, size.x - bw2 - 26.0))
			var by: float = maxf(92.0, body_r.position.y + bubble_dy)
			var brr: Rect2 = Rect2(bx, by, bw2 + 20.0, 22.0)
			_draw_status_box.border_color = st_col
			draw_style_box(_draw_status_box, brr)
			var tail_cx: float = clampf(feet.x, brr.position.x + 10.0, brr.end.x - 10.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(tail_cx - 4.5, brr.end.y - 1.0),
				Vector2(tail_cx + 4.5, brr.end.y - 1.0),
				Vector2(tail_cx, brr.end.y + 5.0),
			]), Color(0.975, 0.984, 0.996, 0.97))
			draw_circle(brr.position + Vector2(9.0, 11.0), 3.2, st_col)
			draw_string(bold_font, brr.position + Vector2(17.0, 15.5), st_bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_BRAND_NAVY)


func compute_integrated_walk_bob(move_speed: float, walk_phase: float) -> float:
	if move_speed <= 0.05:
		return 0.0
	var amp: float = minf(GameFeelConfig.CHAR_WALK_BOB_MAX_PX * 0.68, move_speed * 0.34)
	return -absf(sin(walk_phase)) * amp


func _draw_painterly_person(feet: Vector2, sh: float, char_key: String, pose: String, flip_t: float, t: float, is_vip: bool, is_hov: bool, is_sel: bool, move_speed: float = 0.0, walk_phase: float = -1.0) -> Rect2:
	# 5.5 头身 3/4 轴测手绘立绘渲染：
	# 1. 严格围绕 PNG 真实鞋底质心（CHAR_FOOT_U）缩放与转身，0px 横向瞬移、鞋底紧贴阴影；
	# 2. 行走采用逐帧积分相位 walk_phase 驱动轻盈步幅起伏与微倾，站立采用鞋底锚定自然呼吸微动（绝不悬空乱颤）；
	# 3. 转身保留平滑水平收窄但限制最小可视宽度 >= 0.18，绝不凭空消失闪烁。
	var is_walking: bool = (pose == "walk" and move_speed > 0.05)
	var bob: float = 0.0
	var tilt_rad: float = 0.0
	var breathe_sy: float = 1.0 + sin(t * 2.1) * 0.011
	if is_walking:
		var ph: float = walk_phase if walk_phase >= 0.0 else (t * GameFeelConfig.CHAR_WALK_BOB_FREQ_BASE)
		bob = compute_integrated_walk_bob(move_speed, ph)
		tilt_rad = sin(ph) * minf(0.022, move_speed * 0.0045)
	elif pose == "work" or pose == "pitch":
		tilt_rad = sin(t * 1.65) * 0.014
	var lift: float = -3.0 if (is_hov or is_sel) else 0.0

	var tex: Texture2D = ThemeFactory.get_office_char_tex(char_key)
	var aspect: float = 140.0 / 256.0
	if tex != null and tex.get_height() > 0:
		aspect = float(tex.get_width()) / float(tex.get_height())
	var sw: float = sh * aspect
	var foot_u: float = float(CHAR_FOOT_U.get(char_key, 0.5))
	if tex is AtlasTexture:
		foot_u = float(HD_FOOT_U.get(char_key, 0.5))

	# 选中呼吸金环 / 悬停脚下柔和鎏金地环（画在人物之前，绝不遮挡立绘）
	if _unit_circle_24.is_empty():
		_unit_circle_24.resize(24)
		for k24 in range(24):
			var a24: float = float(k24) / 24.0 * TAU
			_unit_circle_24[k24] = Vector2(cos(a24), sin(a24))
		_unit_circle_16.resize(16)
		for k16 in range(16):
			var a16: float = float(k16) / 16.0 * TAU
			_unit_circle_16[k16] = Vector2(cos(a16), sin(a16))
		_scratch_outer_24.resize(24)
		_scratch_inner_24.resize(24)
		_scratch_ring_25.resize(25)
		_scratch_shadow_16.resize(16)
	if is_sel:
		var rp: Dictionary = compute_select_ring_params(_anim_t)
		var r_scale: float = float(rp["scale"])
		var r_alpha: float = float(rp["alpha"])
		last_select_ring_scale = r_scale
		last_select_ring_alpha = r_alpha
		var rx: float = sw * 0.44 * r_scale
		var ry: float = rx * 0.38
		var rx_out: float = rx * 1.18
		var ry_out: float = ry * 1.18
		for k in range(24):
			var u24: Vector2 = _unit_circle_24[k]
			_scratch_outer_24[k] = Vector2(feet.x + u24.x * rx_out, feet.y + u24.y * ry_out + 1.0)
			var pt_in: Vector2 = Vector2(feet.x + u24.x * rx, feet.y + u24.y * ry + 1.0)
			_scratch_inner_24[k] = pt_in
			_scratch_ring_25[k] = pt_in
		_scratch_ring_25[24] = _scratch_inner_24[0]
		draw_colored_polygon(_scratch_outer_24, Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, r_alpha * 0.28))
		draw_colored_polygon(_scratch_inner_24, Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, r_alpha * 0.45))
		draw_polyline(_scratch_ring_25, Color(ThemeFactory.COL_GOLD_LIGHT.r, ThemeFactory.COL_GOLD_LIGHT.g, ThemeFactory.COL_GOLD_LIGHT.b, clampf(r_alpha + 0.28, 0.35, 1.0)), 2.2, true)
	elif is_hov:
		var rx_h: float = sw * 0.42 + sin(_anim_t * 5.0) * 1.6
		var ry_h: float = rx_h * 0.38
		for k in range(24):
			var u24h: Vector2 = _unit_circle_24[k]
			var pt_h: Vector2 = Vector2(feet.x + u24h.x * rx_h, feet.y + u24h.y * ry_h + 1.0)
			_scratch_inner_24[k] = pt_h
			_scratch_ring_25[k] = pt_h
		_scratch_ring_25[24] = _scratch_inner_24[0]
		draw_colored_polygon(_scratch_inner_24, Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.22))
		draw_polyline(_scratch_ring_25, ThemeFactory.COL_GOLD_LIGHT, 2.0, true)

	# 柔和暖褐接地椭圆阴影（精确锁定在真实鞋底正下方，转身与行走绝不分离）
	var foot_pt: Vector2 = feet + Vector2(0.0, 1.5)
	var sh_rx: float = sw * 0.29
	var sh_ry: float = sh_rx * 0.34
	for k in range(16):
		var u16: Vector2 = _unit_circle_16[k]
		_scratch_shadow_16[k] = Vector2(foot_pt.x + u16.x * sh_rx, foot_pt.y + u16.y * sh_ry)
	draw_colored_polygon(_scratch_shadow_16, Color(0.051, 0.090, 0.161, 0.24))

	var pivot_pt: Vector2 = Vector2(feet.x, feet.y + 3.0 + bob + lift)
	var local_rect: Rect2 = Rect2(-foot_u * sw, -0.98 * sh, sw, sh)
	var flip_sign: float = -1.0 if flip_t < 0.0 else 1.0
	var draw_sx: float = flip_sign * maxf(0.18, absf(flip_t))
	if tex != null:
		var mod_c: Color = Color(1.07, 1.07, 1.06, 1.0) if (is_hov or is_sel) else Color.WHITE
		draw_set_transform(pivot_pt, tilt_rad, Vector2(draw_sx, breathe_sy))
		draw_texture_rect(tex, local_rect, false, mod_c)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 屏幕空间包围盒按真实鞋底锚点换算，确保点击拾取与悬停卡精准对准人物身体
	var left_ext: float = (foot_u * sw) if flip_sign > 0.0 else ((1.0 - foot_u) * sw)
	var dst: Rect2 = Rect2(pivot_pt.x - left_ext, pivot_pt.y - 0.98 * sh, sw, sh)
	if is_vip and (is_hov or is_sel):
		var star_p: Vector2 = Vector2(feet.x + sw * 0.20, dst.position.y + 8.0)
		draw_circle(star_p, 4.5, ThemeFactory.COL_GOLD)
		draw_circle(star_p, 2.0, Color("#FFFBEB"))
	return dst


func _draw_ambient_role_tag(feet_pos: Vector2, role_s: String, is_vip: bool, bold_font: Font) -> void:
	if role_s.is_empty() or _draw_ambient_tag_box == null:
		return
	var tw: float = bold_font.get_string_size(role_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var dock_limit: float = size.y - (74.0 if ThemeFactory.touch_mode_active else 64.0)
	var tag_y: float = minf(feet_pos.y + 4.0, dock_limit - 15.0)
	var tr: Rect2 = Rect2(feet_pos.x - tw * 0.5 - 6.0, tag_y, tw + 12.0, 15.0)
	_draw_ambient_tag_box.border_color = Color(ThemeFactory.COL_HUD_GOLD_BORDER.r, ThemeFactory.COL_HUD_GOLD_BORDER.g, ThemeFactory.COL_HUD_GOLD_BORDER.b, 0.55) if is_vip else Color(0.72, 0.78, 0.88, 0.28)
	draw_style_box(_draw_ambient_tag_box, tr)
	var tc: Color = ThemeFactory.COL_GOLD_DARK if is_vip else ThemeFactory.COL_TEXT_SUB
	draw_string(bold_font, Vector2(tr.position.x + 6.0, tr.position.y + 11.0), role_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, tc)


func _draw_dashed_rect(r: Rect2, col: Color, width: float = 1.2, dash: float = 5.0, gap: float = 3.5) -> void:
	var step: float = dash + gap
	var x: float = r.position.x
	while x < r.end.x:
		var x2: float = minf(x + dash, r.end.x)
		draw_line(Vector2(x, r.position.y), Vector2(x2, r.position.y), col, width, true)
		draw_line(Vector2(x, r.end.y), Vector2(x2, r.end.y), col, width, true)
		x += step
	var y: float = r.position.y
	while y < r.end.y:
		var y2: float = minf(y + dash, r.end.y)
		draw_line(Vector2(r.position.x, y), Vector2(r.position.x, y2), col, width, true)
		draw_line(Vector2(r.end.x, y), Vector2(r.end.x, y2), col, width, true)
		y += step


func _draw_mini_nameplate(feet_pos: Vector2, nm: String, border_c: Color, loy: int, bold_font: Font, exec_code: String = "") -> Rect2:
	var has_bar: bool = loy >= 0
	var has_exec: bool = not exec_code.is_empty() and _draw_exec_tag_box != null
	var tag_w: float = (bold_font.get_string_size(exec_code, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 8.0) if has_exec else 0.0
	var nm_w: float = bold_font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var content_w: float = (tag_w + 4.0 + nm_w) if has_exec else nm_w
	var nw: float = maxf(44.0, content_w)
	var h_box: float = 20.0 if has_bar else 17.0
	var dock_limit: float = size.y - (74.0 if ThemeFactory.touch_mode_active else 64.0)
	var box_y: float = minf(feet_pos.y + 5.0, dock_limit - h_box)
	var nr: Rect2 = Rect2(feet_pos.x - nw * 0.5 - 8.0, box_y, nw + 16.0, h_box)
	_draw_name_box.border_color = border_c
	draw_style_box(_draw_name_box, nr)
	var start_x: float = nr.position.x + (nr.size.x - content_w) * 0.5
	if has_exec:
		draw_style_box(_draw_exec_tag_box, Rect2(start_x, nr.position.y + 2.0, tag_w, 12.0))
		draw_string(bold_font, Vector2(start_x + 4.0, nr.position.y + 11.0), exec_code, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
		draw_string(bold_font, Vector2(start_x + tag_w + 4.0, nr.position.y + 12.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_TEXT)
	else:
		draw_string(bold_font, Vector2(start_x, nr.position.y + 12.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_TEXT)
	if has_bar:
		var loy_col: Color = ThemeFactory.COL_GREEN if loy >= 80 else (ThemeFactory.COL_GOLD if loy >= 60 else ThemeFactory.COL_RED)
		var bw: float = nr.size.x - 14.0
		draw_rect(Rect2(nr.position.x + 7.0, nr.position.y + 15.5, bw, 2.5), ThemeFactory.COL_BAY_BG, true)
		draw_rect(Rect2(nr.position.x + 7.0, nr.position.y + 15.5, maxf(4.0, bw * float(loy) / 100.0), 2.5), loy_col, true)
	return nr


func _draw_staff_hover_card(anchor_top: Vector2, member: Dictionary, bold_font: Font) -> void:
	var card_w: float = 206.0
	var card_h: float = 62.0
	var cx: float = clampf(anchor_top.x - card_w * 0.5, 16.0, maxf(16.0, size.x - card_w - 16.0))
	var cy: float = maxf(76.0, anchor_top.y - card_h - 6.0)
	var r: Rect2 = Rect2(cx, cy, card_w, card_h)
	draw_style_box(_draw_hover_box, r)
	var ctex: Texture2D = _get_circle_portrait(_staff_portrait_tex(member))
	if ctex != null:
		draw_texture_rect(ctex, Rect2(r.position + Vector2(9.0, 11.0), Vector2(40.0, 40.0)), false)
	var r_key: String = String(member.get("room", "lab"))
	draw_string(bold_font, r.position + Vector2(56.0, 22.0), "%s · %s" % [String(member.get("name", "")), _short_room(r_key)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_TEXT)
	var exec_role_h: String = TalentSim.executive_role_of(state, int(member.get("id", 0))) if state != null else ""
	var exec_code_h: String = String(_EXEC_CODES.get(exec_role_h, ""))
	if not exec_code_h.is_empty() and _draw_exec_tag_box != null:
		var tag_r: Rect2 = Rect2(r.end.x - 36.0, r.position.y + 8.0, 28.0, 14.0)
		draw_style_box(_draw_exec_tag_box, tag_r)
		draw_string(bold_font, Vector2(tag_r.position.x + 4.0, tag_r.position.y + 10.5), exec_code_h, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
	draw_string(bold_font, r.position + Vector2(56.0, 38.0), "技%d · 商%d · 忠%d" % [int(member.get("tech_skill", 60)), int(member.get("biz_skill", 60)), int(member.get("loyalty", 80))], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT_SUB)
	draw_string(bold_font, r.position + Vector2(56.0, 53.0), "点击调岗 / 深度交谈 →", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_PRIMARY)


func _staff_portrait_tex(member: Dictionary) -> Texture2D:
	return ThemeFactory.get_staff_portrait(member)


static func _get_circle_portrait(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var key: int = tex.get_instance_id()
	if _circle_portrait_cache.has(key):
		return _circle_portrait_cache[key]
	var img: Image = tex.get_image()
	if img == null:
		return tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var sz: int = 128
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
	img.generate_mipmaps()
	var out_tex: ImageTexture = ImageTexture.create_from_image(img)
	_circle_portrait_cache[key] = out_tex
	return out_tex


static func _get_ringed_portrait(tex: Texture2D, loyalty: int, _room_col: Color, selected: bool) -> Texture2D:
	if tex == null:
		return null
	var loy_b: int = clampi(int(round(float(loyalty) / 5.0)) * 5, 0, 100)
	var ckey: String = "%d_%d_%s" % [tex.get_instance_id(), loy_b, "1" if selected else "0"]
	if _ring_portrait_cache.has(ckey):
		var old_idx: int = _ring_portrait_lru.find(ckey)
		if old_idx >= 0:
			_ring_portrait_lru.remove_at(old_idx)
		_ring_portrait_lru.append(ckey)
		return _ring_portrait_cache[ckey]
	# LRU 渐进逐出（每次仅淘汰最久未用 16 项），彻底消除整表清空导致的 80ms 卡顿
	if _ring_portrait_cache.size() >= 80:
		var evict_n: int = mini(16, _ring_portrait_lru.size())
		for _ei in range(evict_n):
			var oldest_k: String = _ring_portrait_lru[0]
			_ring_portrait_lru.remove_at(0)
			_ring_portrait_cache.erase(oldest_k)
	var src: Image = tex.get_image()
	if src == null:
		return tex
	src = src.duplicate()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var sz: int = 144
	var inner_sz: int = 120
	src.resize(inner_sz, inner_sz, Image.INTERPOLATE_LANCZOS)
	var out: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var half: float = float(sz) * 0.5
	var r_outer: float = half - 1.5
	var r_ring_in: float = half - 10.0
	var r_img: float = half - 12.5
	var loy_col: Color = ThemeFactory.COL_GREEN if loy_b >= 75 else (ThemeFactory.COL_GOLD_LIGHT if loy_b >= 55 else ThemeFactory.COL_RED)
	var ring_col: Color = ThemeFactory.COL_GOLD_LIGHT if selected else loy_col
	var frac: float = clampf(float(loy_b) / 100.0, 0.06, 1.0)
	var off: int = (sz - inner_sz) / 2

	for y in range(sz):
		for x in range(sz):
			var dx: float = float(x) + 0.5 - half
			var dy: float = float(y) + 0.5 - half
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > r_outer + 1.0:
				continue
			if dist <= r_img:
				var sx: int = clampi(x - off, 0, inner_sz - 1)
				var sy: int = clampi(y - off, 0, inner_sz - 1)
				out.set_pixel(x, y, src.get_pixel(sx, sy))
			elif dist < r_ring_in:
				out.set_pixel(x, y, Color(0.067, 0.114, 0.200, 1.0))
			else:
				# 顶部 -90° 顺时针绘制忠诚度环形进度弧
				var ang: float = fposmod(atan2(dy, dx) + PI * 0.5, TAU)
				var active_arc: bool = (ang / TAU) <= frac or selected
				var col: Color = ring_col if active_arc else Color(1.0, 1.0, 1.0, 0.18)
				var aa: float = clampf(r_outer + 1.0 - dist, 0.0, 1.0)
				out.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * aa))
	out.generate_mipmaps()
	var out_tex: ImageTexture = ImageTexture.create_from_image(out)
	_ring_portrait_cache[ckey] = out_tex
	_ring_portrait_lru.append(ckey)
	return out_tex


func _staff_status_info(member: Dictionary) -> Dictionary:
	# 员工真实状态（全部取自 state：忠诚度 loyalty、在研项目主程 lead_talent_id、灵感突破标记 lab_event_triggered）
	var tid: int = int(member.get("id", -1))
	var loy: int = clampi(int(member.get("loyalty", 80)), 0, 100)
	var proj: Dictionary = {}
	var triggered: bool = false
	if state != null:
		for pr in state.active_projects:
			var pd: Dictionary = pr as Dictionary
			if int(pd.get("lead_talent_id", -1)) == tid:
				proj = pd
				triggered = bool(pd.get("lab_event_triggered", false))
				break
	var is_lead: bool = not proj.is_empty()
	var txt: String = "在岗待命"
	var col: Color = ThemeFactory.COL_MUTED
	if loy < 60:
		txt = "忠诚告警"
		col = ThemeFactory.COL_RED
	elif triggered:
		txt = "灵感爆发中"
		col = ThemeFactory.COL_GOLD
	elif is_lead:
		txt = "研发灵感就绪"
		col = ThemeFactory.COL_GOLD
	elif loy >= 75:
		txt = "状态良好"
		col = ThemeFactory.COL_PRIMARY
	var bubble: String = ""
	if loy >= 60 and is_lead:
		bubble = "研发灵感就绪"
	return {
		"text": txt,
		"bubble": bubble,
		"col": col,
		"loyalty": loy,
		"is_lead": is_lead,
		"triggered": triggered,
		"project": proj,
	}


func _find_staff(tid: int) -> Dictionary:
	if state == null:
		return {}
	for m in state.staff:
		if int(m.get("id", -1)) == tid:
			return m
	return {}


func _tier_name(tier: int) -> String:
	var y_now: int = state.year if state != null else 1984
	if y_now <= 1990:
		if tier <= 1:
			return "红砖创业起步间"
		if tier == 2:
			return "红砖院所扩编楼"
		return "中关村实业老总部"
	if tier <= 1:
		return "创业起步间"
	if tier == 2:
		return "科技写字楼整层"
	return "海淀科创总部大厦" if y_now <= 2004 else "现代旗舰总部"


func _short_room(r_key: String) -> String:
	if r_key == "sales":
		return "展厅"
	if r_key == "mgmt":
		return "协作区"
	return "研发室"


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


func _staff_in_room(room: String) -> Array:
	var out: Array = []
	for m in state.staff:
		if String(m.get("room", "lab")) == room:
			out.append(m)
	return out
