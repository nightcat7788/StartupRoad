class_name CityMapView
extends Control

signal landmark_clicked(landmark_id: int)
signal landmark_hovered(landmark_id: int)
signal ad_banner_clicked

# 懒加载 3D 沙盘脚本缓存：避免标题页冷启动 load(main.tscn) 时强制解析 5 层 3D 脚本链（省 ~880ms）
static var _maquette_script_cache: GDScript = null
var defer_3d_init: bool = false

# V2.9 地图标签显隐统一规则（替代旧的 SHOW_MAP_LABELS 总开关）：
#   · 默认全景且无筛选/无悬停/无选中 → 不画任何铭牌（保留沙盘观感，且跳过每帧脏签名计算）
#   · 筛选态 → 只画当前筛选相关地标，硬上限 MAX_MAP_LABELS 个
#   · 悬停/选中 → 始终画该地标铭牌（不受上限约束）
#   · 新玩家首次进入地图 → 短时间显示关键地标（FIRST_ENTRY_LABEL_SEC，PLACEHOLDER 待 playtest）
# 关闭时仍保留覆盖层与命中逻辑，地产抽屉、悬停提示和经营面板不受影响。
const MAX_MAP_LABELS: int = 8
const FIRST_ENTRY_LABEL_SEC: float = 6.0
const LOD_CLOSE_MAX_DIST: float = 235.0
const LOD_MID_MAX_DIST: float = 480.0
const FAR_BADGE_SIZE: float = 22.0
const FLOATER_STAGGER_SEC: float = 0.06
const LABEL_TRY_OFFSETS: Array[Vector2] = [
	Vector2(0.0, -26.0), Vector2(0.0, 26.0),
	Vector2(0.0, -52.0), Vector2(0.0, 52.0),
	Vector2(84.0, -16.0), Vector2(-84.0, -16.0),
	Vector2(84.0, 16.0), Vector2(-84.0, 16.0),
	Vector2(0.0, -78.0), Vector2(0.0, 78.0),
]

# 触屏双指手势参数。
# 新手实测：捏合缩放时手指的微小角度变化会带着镜头乱转（老死区只有 0.004 弧度 ≈ 0.23°）。
# 现在改成「双指稳定同向转动」才允许旋转：单帧抖动先被死区滤掉，
# 再要求连续若干帧同向、且同向累计角度超过约 0.05 弧度（≈3°）才启动，启动后按 1:1 跟手保持平滑。
const TOUCH_ROT_DEADZONE: float = 0.01     # 单帧角度死区（约 0.6°）：滤掉捏合时的角度抖动
const TOUCH_ROT_ARM_ACCUM: float = 0.05   # 同向累计阈值（约 3°）：低于它完全不带动镜头
const TOUCH_ROT_ARM_STREAK: int = 4       # 需要的连续同向帧数（双指是否稳定的判据）
const TOUCH_ROT_PINCH_FACTOR: float = 2.5 # 正在捏合时阈值放大，避免缩放途中被误判成旋转
const TOUCH_ROT_GAIN: float = 240.0       # 手指角度 → 镜头偏航的增益（沿用既有手感）

var data: DataLoader = null
var state: GameState = null

var _dragging: bool = false
var _drag_moved: bool = false
var _drag_button: int = MOUSE_BUTTON_LEFT
var _drag_start_pos: Vector2 = Vector2.ZERO
var _last_mouse: Vector2 = Vector2.ZERO
var _touch_points: Dictionary = {}
var _single_touch_id := -1
var _touch_origin := Vector2.ZERO
var _touch_moved := false
const TOUCH_SLOP := 7.0
var _pan_previous := Vector2.ZERO
var _touch_pending := false
var _pinch_a := -1
var _pinch_b := -1
var _multi_touch_active: bool = false
var _pinch_prev_dist: float = 0.0
var _pinch_prev_mid: Vector2 = Vector2.ZERO
var _pinch_prev_angle: float = 0.0
var _rot_accum: float = 0.0
var _rot_dir: float = 0.0
var _rot_streak: int = 0
var _rot_armed: bool = false
var _hovered_landmark_id: int = -1
var _selected_landmark_id: int = -1

# 观景氛围模式（auto=自动昼夜循环 / day=暖阳日景 / dusk=海淀黄昏 / night=科创月夜）
var sky_mode: String = "auto"
var use_system_clock_sky: bool = false
var diorama_mode: bool = false
var active_filter: String = "all"
var keyboard_nav_enabled: bool = true

const FLOATER_POOL_CAP: int = 12

var _anim_t: float = 0.0
var _fl_pool_ready: bool = false
var _fl_active: PackedByteArray = PackedByteArray()
var _fl_age: PackedFloat32Array = PackedFloat32Array()
var _fl_ttl: PackedFloat32Array = PackedFloat32Array()
var _fl_dy: PackedFloat32Array = PackedFloat32Array()
var _fl_col: PackedColorArray = PackedColorArray()
var _fl_text: PackedStringArray = PackedStringArray()
var _fl_lm_id: PackedInt32Array = PackedInt32Array()
var _fl_active_count: int = 0
var _fl_next_slot: int = 0
var _vp_rect: TextureRect = null
var _sub_vp: SubViewport = null
var _maquette: Node3D = null
var _graphics_quality: String = "high"
var _mobile_rendering := AudioSynth.is_mobile_platform()
var _last_subvp_size: Vector2i = Vector2i.ZERO
var _map_labels_overlay: Control = null
var _label_hit_rects: Array[Dictionary] = []
var _label_draw_items: Array[Dictionary] = []
var _label_placed_rects: Array[Rect2] = []
var _label_occluder_rects: Array[Rect2] = []
var _hud_occluders: Array[Control] = []
var _last_label_state: Array = []
var _labels_dirty: bool = true
var _labels_hint_left: float = 0.0
var labels_draw_count: int = 0
var _cached_sys_phase: float = 0.0
var _cached_sys_phase_msec: int = -10000
var _idle_only := false
var _modal_paused: bool = false
var _modal_pause_countdown: int = 0
var _background_paused := false

var _hd_pill_hq: StyleBoxFlat = null
var _hd_pill_owned: StyleBoxFlat = null
var _hd_pill_rival: StyleBoxFlat = null
var _hd_pill_vacant: StyleBoxFlat = null
var _hd_pill_neutral: StyleBoxFlat = null
var _hd_pill_hover: StyleBoxFlat = null
var _hd_pill_public: StyleBoxFlat = null
var _hd_pill_street: StyleBoxFlat = null
var _hd_pill_ad: StyleBoxFlat = null
var _hover_tip: PanelContainer = null
var _hover_tip_title: Label = null
var _hover_tip_badge: PanelContainer = null
var _hover_tip_badge_lbl: Label = null
var _hover_tip_meta: Label = null
var _hover_tip_sub: Label = null
var _floater_overlay: Control = null
var _floater_3d_box: StyleBoxFlat = null


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	# 晴空晨光 3D 沙盘瓷白浮标牌（半透瓷白底 + 语义色细描边，彻底去除黑底补丁）
	_floater_3d_box = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.96), ThemeFactory.COL_CARD_BORDER, 12, 1, 0, 0, 5)
	_hd_pill_hq = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.96), ThemeFactory.COL_GOLD, 12, 2, 0, 0, 7)
	_hd_pill_owned = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.94), ThemeFactory.COL_POSITIVE_BORDER, 12, 2, 0, 0, 5)
	_hd_pill_rival = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.94), ThemeFactory.COL_DANGER_BORDER, 12, 2, 0, 0, 5)
	_hd_pill_vacant = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.94), ThemeFactory.COL_WARNING_BORDER, 12, 2, 0, 0, 5)
	_hd_pill_neutral = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.92), ThemeFactory.COL_CARD_BORDER, 11, 1, 0, 0, 4)
	_hd_pill_hover = ThemeFactory.make_box(Color(0.91, 0.95, 1.0, 0.98), ThemeFactory.COL_AGENCY, 12, 2, 0, 0, 9)
	_hd_pill_public = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.90), ThemeFactory.COL_AGENCY_BORDER, 11, 1, 0, 0, 4)
	_hd_pill_street = ThemeFactory.make_box(Color(0.96, 0.98, 1.0, 0.86), ThemeFactory.COL_BORDER_LIGHT, 8, 1, 0, 0, 2)
	_hd_pill_ad = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.95), ThemeFactory.COL_GOLD, 10, 2, 0, 0, 8)
	_ensure_floater_pool()
	mouse_exited.connect(func() -> void:
		# 模拟光标移入 HUD 不应中断已由地图捕获的手指。
		_dragging = false
		if _hover_tip != null:
			_hover_tip.visible = false
		if _maquette != null:
			_maquette.set_hovered_landmark(-1)
		if _hovered_landmark_id >= 0:
			_hovered_landmark_id = -1
			mouse_default_cursor_shape = Control.CURSOR_ARROW
			_mark_labels_dirty()
	)
	get_viewport().size_changed.connect(_on_vp_size_changed)
	resized.connect(_on_vp_size_changed)
	_build_2d_overlays()
	if not defer_3d_init:
		ensure_3d_maquette_ready()


func _on_vp_size_changed() -> void:
	# 折叠切换后旧坐标不能继续参与拖动或双指缩放。
	if not _touch_points.is_empty():
		_reset_touch_state()
		_dragging = false
	_sync_3d_viewport_resolution()
	_mark_labels_dirty()


func ensure_3d_maquette_ready() -> void:
	if _sub_vp != null and _maquette != null:
		return
	if _maquette_script_cache == null:
		_maquette_script_cache = load("res://scenes/city_3d_maquette.gd") as GDScript
	# 原生实机物理像素 SubViewport + TextureRect 渲染管线（实机与无头测试统一走同一 3D 沙盘）
	_sub_vp = SubViewport.new()
	_sub_vp.own_world_3d = true
	_sub_vp.handle_input_locally = false
	_sub_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	# 场景零点光源/聚光灯，关闭 positional shadow atlas 省去 16~64MB 闲置显存
	_sub_vp.positional_shadow_atlas_size = 0
	_sync_render_activity()
	add_child(_sub_vp)
	move_child(_sub_vp, 0)

	_maquette = _maquette_script_cache.new()
	_sub_vp.add_child(_maquette)

	_vp_rect = TextureRect.new()
	_vp_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vp_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_vp_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_vp_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp_rect.texture = _sub_vp.get_texture()
	add_child(_vp_rect)
	move_child(_vp_rect, 1)

	set_graphics_quality(_graphics_quality)
	set_sky_mode(sky_mode)
	_sync_3d_viewport_resolution()
	call_deferred("_sync_3d_viewport_resolution")


func _build_2d_overlays() -> void:
	# 3D 高清矢量 2D 地标铭牌与路标覆盖层（按显示器原生 DPI 实时投影渲染，静默态脏检查零重绘）
	_map_labels_overlay = Control.new()
	_map_labels_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_map_labels_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	# 地标铭牌可见性由 _labels_should_draw() 在每帧统一判定（默认隐藏，筛选/悬停/选中/新手首入时才显示）
	_map_labels_overlay.visible = false
	_map_labels_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_labels_overlay.draw.connect(_draw_3d_map_labels_overlay)
	add_child(_map_labels_overlay)

	# 3D 顶层结算飘字覆盖层（将每月营收/自研上市飘字实时投影到 3D 总部楼顶）
	_floater_overlay = Control.new()
	_floater_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_floater_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floater_overlay.draw.connect(_draw_3d_floaters_overlay)
	add_child(_floater_overlay)

	# PC 策略大亨级建筑悬停富信息卡（楼名 + 状态徽章 + 楼层/租金/估值 + 操作提示）
	_hover_tip = PanelContainer.new()
	_hover_tip.visible = false
	_hover_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_tip.custom_minimum_size = Vector2(264, 0)
	var ht_sb: StyleBoxFlat = ThemeFactory.make_box(Color(1.0, 1.0, 1.0, 0.97), ThemeFactory.COL_AGENCY, 11, 1, 12, 9, 12)
	ht_sb.border_width_top = 2
	_hover_tip.add_theme_stylebox_override("panel", ht_sb)
	add_child(_hover_tip)
	var htv: VBoxContainer = VBoxContainer.new()
	htv.add_theme_constant_override("separation", 4)
	htv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_tip.add_child(htv)

	var ht_hdr: HBoxContainer = HBoxContainer.new()
	ht_hdr.add_theme_constant_override("separation", 8)
	ht_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	htv.add_child(ht_hdr)
	_hover_tip_title = UiWidgets.make_label("", 14, ThemeFactory.COL_TEXT, true)
	_hover_tip_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hover_tip_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ht_hdr.add_child(_hover_tip_title)
	_hover_tip_badge = PanelContainer.new()
	_hover_tip_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_tip_badge.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 4, 1, 6, 1))
	_hover_tip_badge_lbl = UiWidgets.make_label("", 10, ThemeFactory.COL_GOLD_DARK, true)
	_hover_tip_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_tip_badge.add_child(_hover_tip_badge_lbl)
	ht_hdr.add_child(_hover_tip_badge)

	_hover_tip_meta = UiWidgets.make_label("", 11, ThemeFactory.COL_GOLD_DARK, true)
	_hover_tip_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	htv.add_child(_hover_tip_meta)
	_hover_tip_sub = UiWidgets.make_label("", 11, ThemeFactory.COL_TEXT_SUB)
	_hover_tip_sub.custom_minimum_size = Vector2(240, 0)
	_hover_tip_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hover_tip_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	htv.add_child(_hover_tip_sub)


func _mark_labels_dirty() -> void:
	_labels_dirty = true


# 大尺寸视口对 3D 成像做边缘抗锯齿。HUD 和文字仍直接画在窗口上。
var _edge_aa: ShaderMaterial


func _sync_antialiasing(target: Vector2i) -> void:
	var use_edges := _graphics_quality != "low" and (target.x * target.y >= 5000000 or (_graphics_quality == "medium" and _mobile_rendering))
	var samples := Viewport.MSAA_DISABLED if use_edges or _graphics_quality == "low" else Viewport.MSAA_2X
	if _sub_vp.msaa_3d != samples:
		_sub_vp.msaa_3d = samples
	if _vp_rect == null:
		return
	if use_edges and _edge_aa == null:
		var shader := Shader.new()
		shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform bool mobile_detail = false;
float luminance(vec3 rgb) {
	return dot(rgb, vec3(0.299, 0.587, 0.114));
}
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 center = texture(TEXTURE, UV).rgb;
	float l = luminance(center);
	vec3 a = texture(TEXTURE, UV - px * 0.5).rgb;
	vec3 b = texture(TEXTURE, UV + vec2(0.5, -0.5) * px).rgb;
	vec3 c = texture(TEXTURE, UV + vec2(-0.5, 0.5) * px).rgb;
	vec3 d = texture(TEXTURE, UV + px * 0.5).rgb;
	float nw = luminance(a);
	float ne = luminance(b);
	float sw = luminance(c);
	float se = luminance(d);
	float contrast = max(max(nw, ne), max(sw, se)) - min(min(nw, ne), min(sw, se));
	if (mobile_detail) {
		// 沿差异较小的对角线消锯齿，并对中低反差的纹理做限幅补偿。复用上面四个采样。
		vec3 mean = (a+b+c+d) * 0.25;
		float delta = abs(nw-se) - abs(ne-sw);
		vec3 along = mix(a+d, b+c, smoothstep(-0.04, 0.04, delta)) * 0.5;
		float weight = smoothstep(0.05, 0.22, abs(delta)) * 0.48;
		float detail = clamp((l - luminance(mean)) * 0.48, -0.028, 0.028);
		center = mix(center + detail * (1.0 - smoothstep(0.12, 0.35, contrast)), along, weight);
	} else if (contrast > max(0.045, 0.10 * l)) {
		vec2 edge = vec2(nw + ne - sw - se, sw + nw - ne - se);
		edge *= px * (0.8 / max(0.001, max(abs(edge.x), abs(edge.y))));
		vec3 adjacent = 0.5 * (texture(TEXTURE, UV - edge).rgb + texture(TEXTURE, UV + edge).rgb);
		// 主要沿轮廓混合，保护孤立的窗框、高光和细线。
		float weight = 0.65 * (1.0 - smoothstep(0.15, 0.55, abs(luminance(adjacent) - l)));
		center = mix(center, adjacent, weight);
	}
	COLOR = vec4(center, 1.0);
}
"""
		_edge_aa = ShaderMaterial.new()
		_edge_aa.shader = shader
	if use_edges:
		_edge_aa.set_shader_parameter("mobile_detail", _mobile_rendering)
	_vp_rect.material = _edge_aa if use_edges else null


func _sync_3d_viewport_resolution() -> void:
	if _sub_vp == null:
		return
	var ctrl_sz: Vector2 = size
	if ctrl_sz.x < 16.0 or ctrl_sz.y < 16.0:
		ctrl_sz = Vector2(1366.0, 820.0)
	var phys_w: float = ctrl_sz.x
	var phys_h: float = ctrl_sz.y
	var root_vp: Viewport = get_viewport()
	if root_vp != null:
		var xf_scale: Vector2 = root_vp.get_final_transform().get_scale()
		if xf_scale.x > 0.1 and xf_scale.y > 0.1:
			phys_w = ctrl_sz.x * xf_scale.x
			phys_h = ctrl_sz.y * xf_scale.y
		var vis_sz: Vector2 = root_vp.get_visible_rect().size
		if vis_sz.x > 16.0 and vis_sz.y > 16.0:
			var fb_sz: Vector2 = Vector2(root_vp.size)
			var fb_w: float = fb_sz.x * (ctrl_sz.x / vis_sz.x)
			var fb_h: float = fb_sz.y * (ctrl_sz.y / vis_sz.y)
			if fb_w > phys_w:
				phys_w = fb_w
				phys_h = fb_h
	var target_sz := _map_render_size(phys_w, phys_h, _graphics_quality, _mobile_rendering)
	var old_samples := _sub_vp.msaa_3d
	_sync_antialiasing(target_sz)
	var needs_redraw := target_sz != _last_subvp_size or old_samples != _sub_vp.msaa_3d
	if target_sz != _last_subvp_size:
		_last_subvp_size = target_sz
		_sub_vp.size = target_sz
		_labels_dirty = true
	# 修改分辨率或 MSAA 会重建缓冲。弹窗下只补绘一帧，随后恢复暂停。
	if _modal_paused and needs_redraw:
		_modal_pause_countdown = 1
		_sync_render_activity()


static func _map_render_size(phys_w: float, phys_h: float, quality: String, is_mobile: bool) -> Vector2i:
	var mult: float = 1.0
	var max_w: int = 3840
	var max_h: int = 2160
	var hard_pixel_cap := 0
	match quality:
		"low":
			mult = 0.72 if is_mobile else 0.85
			max_w = 1280 if is_mobile else 1920
			max_h = 720 if is_mobile else 1080
		"medium":
			# 标准档在预算内逐像素渲染，避免原图先缩到 90% 再插值放大。
			max_w = 2560
			max_h = 1440
			if is_mobile:
				# 按总像素给超宽屏分配预算，避免 20:9 手机被 1920 宽度硬性压到 864 行。
				mult = minf(1.0, sqrt(2073600.0 / maxf(1.0, phys_w * phys_h)))
		_:
			# 高画质直接匹配物理像素，避免额外超采样和缩放模糊。
			if is_mobile:
				# 展开的折叠屏需要更多行。沿用原 2400×1200 的像素总量，按屏幕比例分配。
				max_w = 2400
				max_h = 2400
				hard_pixel_cap = 2400 * 1200
				mult = minf(1.0, sqrt(float(hard_pixel_cap) / maxf(1.0, phys_w * phys_h)))
	# 统一等比缩放封顶，确保超宽屏/竖屏下 SubViewport 宽高比与 TextureRect 严格一致
	var scale_f: float = minf(mult, minf(float(max_w) / maxf(1.0, phys_w), float(max_h) / maxf(1.0, phys_h)))
	var target_sz: Vector2i = Vector2i(
		maxi(320, int(round(phys_w * scale_f))),
		maxi(180, int(round(phys_h * scale_f)))
	)
	# 两边分别四舍五入后仍须满足总像素上限。
	if hard_pixel_cap > 0 and target_sz.x * target_sz.y > hard_pixel_cap:
		target_sz.y = floori(float(hard_pixel_cap) / target_sz.x)
	return target_sz


func _local_to_subvp_pos(local_pos: Vector2) -> Vector2:
	if _sub_vp == null or size.x < 1.0 or size.y < 1.0:
		return local_pos
	return Vector2(
		local_pos.x * float(_sub_vp.size.x) / size.x,
		local_pos.y * float(_sub_vp.size.y) / size.y
	)


func _subvp_to_local_pos(vp_pos: Vector2) -> Vector2:
	if _sub_vp == null or _sub_vp.size.x < 1 or _sub_vp.size.y < 1:
		return vp_pos
	return Vector2(
		vp_pos.x * size.x / float(_sub_vp.size.x),
		vp_pos.y * size.y / float(_sub_vp.size.y)
	)


func set_hud_occluder_controls(ctrls: Array) -> void:
	_hud_occluders.clear()
	for c in ctrls:
		if c is Control:
			_hud_occluders.append(c as Control)
	_mark_labels_dirty()


func _pick_3d_landmark(local_pos: Vector2) -> int:
	# 优先命中高清 2D 地标铭牌，再命中飞行中的广告飞艇横幅，最后回退 3D 建筑体包围盒射线拾取
	var nearest_id := -1
	var nearest_dist := INF
	for i in range(_label_hit_rects.size() - 1, -1, -1):
		var item: Dictionary = _label_hit_rects[i]
		var rect: Rect2 = item["rect"]
		if rect.has_point(local_pos):
			return int(item["id"])
		# 扩展触控热区时优先真实命中，边缘重叠则取最近的标记。
		if ThemeFactory.touch_mode_active:
			var margin := (Vector2(44, 44) - rect.size).max(Vector2.ZERO) * 0.5
			if Rect2(rect.position - margin, rect.size + margin * 2.0).has_point(local_pos):
				var d := rect.get_center().distance_squared_to(local_pos)
				if d < nearest_dist:
					nearest_dist = d
					nearest_id = int(item["id"])
	if nearest_id != -1:
		return nearest_id
	if _maquette != null:
		var awp: Vector3 = _maquette.get_airship_world_pos()
		if awp.length_squared() > 1.0:
			var a_vp: Vector2 = _maquette.project_world_pos(awp + Vector3(0.0, 4.5, 0.0))
			if a_vp.x > -9000.0:
				var a_scr: Vector2 = _subvp_to_local_pos(a_vp)
				var s_hit: float = clampf(size.x / 1366.0, 0.75, 1.50)
				var a_edge: Vector2 = _maquette.project_world_pos(awp + Vector3(10.0, 4.5, 0.0))
				if a_edge.x > -9000.0:
					s_hit = clampf(absf(_subvp_to_local_pos(a_edge).x - a_scr.x) / 56.0, 0.35, 1.50)
				var hit_rx: float = (135.0 if _maquette.is_airship_ad_active() else 72.0) * s_hit
				var hit_ry: float = (38.0 if _maquette.is_airship_ad_active() else 28.0) * s_hit
				if absf(local_pos.x - a_scr.x) <= hit_rx and absf(local_pos.y - a_scr.y) <= hit_ry:
					return -100
	if _maquette != null:
		return _maquette.pick_landmark_at(_local_to_subvp_pos(local_pos), not diorama_mode)
	return -1


# 相机和 HUD 可独立移动。直接比较投影与遮挡区域，绘制时复用同一批矩形。
func _sync_label_layout() -> void:
	var bounds: Array[Rect2] = []
	var origin := get_global_position()
	for oc in _hud_occluders:
		if is_instance_valid(oc) and oc.is_visible_in_tree():
			var rect := oc.get_global_rect()
			if rect.size.x > 4.0 and rect.size.y > 4.0:
				bounds.append(Rect2(rect.position - origin, rect.size).grow(8.0))
	var current := [
		_maquette.camera.global_transform, size, _sub_vp.size, _maquette._last_build_sig,
		state.turn_index if state != null else 0,
		int(state.last_month_summary.get("net_delta", 0)) if state != null else 0,
	]
	if _labels_dirty or current != _last_label_state or bounds != _label_occluder_rects:
		_last_label_state = current
		_label_occluder_rects = bounds
		_labels_dirty = false
		_map_labels_overlay.queue_redraw()


func _labels_should_draw() -> bool:
	if active_filter != "all":
		return true
	if _hovered_landmark_id >= 0 or _selected_landmark_id >= 0:
		return true
	return _labels_hint_left > 0.0


func _draw_3d_map_labels_overlay() -> void:
	labels_draw_count += 1
	_label_hit_rects.clear()
	if _map_labels_overlay == null or _maquette == null or size.x < 100.0:
		return
	var anchors: Array[Dictionary] = _maquette._idle_signs if _idle_only else _maquette.get_map_label_anchors()
	if anchors.is_empty():
		return
	var cam_dist: float = float(_maquette.cam_dist)
	var is_closeup: bool = cam_dist <= LOD_CLOSE_MAX_DIST
	var is_far: bool = cam_dist > LOD_MID_MAX_DIST
	var is_mid: bool = not is_closeup and not is_far
	var is_far_archipelago: bool = cam_dist > 590.0
	var street_alpha: float = clampf((315.0 - cam_dist) / 55.0, 0.0, 1.0)
	var public_alpha: float = clampf((695.0 - cam_dist) / 75.0, 0.0, 1.0)
	var bold_font: Font = ThemeFactory.get_bold_font()
	var reg_font: Font = ThemeFactory.get_cjk_font()
	var canvas_xf := _map_labels_overlay.get_screen_transform()
	var canvas_inv := canvas_xf.affine_inverse()
	var brand_color: Color = _maquette._brand_material.albedo_color if _maquette._brand_material != null else ThemeFactory.COL_PRIMARY
	var brand_name := state.company_name.strip_edges().left(6) if state != null else ""

	var candidates: Array[Dictionary] = []
	for a in anchors:
		var kind: String = String(a.get("kind", "landmark"))
		var lid: int = int(a.get("id", -1))
		var is_hl: bool = (kind == "landmark" and lid >= 0 and (lid == _hovered_landmark_id or lid == _selected_landmark_id))
		if diorama_mode and not is_hl:
			continue
		if kind == "landmark" and active_filter != "all" and not is_hl:
			if active_filter == "vacant" and not (bool(a.get("is_vacant", false)) and not bool(a.get("is_owned", false))):
				continue
			if active_filter == "own" and not bool(a.get("is_owned", false)):
				continue
			if active_filter == "rival" and not bool(a.get("is_rival", false)):
				continue
			if active_filter in ["store", "lab", "factory"]:
				# V2.9 业态筛选（#31 D1）：只画当前年代已开放且允许该业态的地标铭牌
				var lm_f: Dictionary = data.landmarks_by_id.get(lid, {}) if data != null else {}
				if lm_f.is_empty() or not (EstateSim.allowed_roles_for_landmark(lm_f) as Array).has(active_filter):
					continue
		if kind == "street" and (street_alpha < 0.05 or active_filter != "all"):
			continue
		if kind == "landmark_public":
			var is_isl_banner: bool = a.has("island_key")
			if not is_isl_banner and (public_alpha < 0.05 or active_filter != "all"):
				continue
			if is_isl_banner and active_filter != "all" and active_filter != "vacant":
				continue
		if kind == "ad_banner" and active_filter != "all" and active_filter != "own":
			continue
		var vp_pt: Vector2 = _maquette.project_world_pos(a["world_pos"] as Vector3)
		var scr: Vector2 = _subvp_to_local_pos(vp_pt) if vp_pt.x >= -200.0 else Vector2(-9999.0, -9999.0)
		# 超高建筑（如我方总部金塔、电子城）在放大近景时若楼顶锚点滚出顶栏，自动回退至建筑上中段立面锚点保持铭牌常驻清晰
		if (scr.y < 76.0 or scr.x < -200.0) and a.has("mid_pos"):
			var vp_mid: Vector2 = _maquette.project_world_pos(a["mid_pos"] as Vector3)
			if vp_mid.x >= -200.0:
				scr = _subvp_to_local_pos(vp_mid)
		if scr.x < 24.0 or scr.x > size.x - 24.0 or scr.y < 36.0 or scr.y > size.y - 68.0:
			continue
		var prio: int = int(a.get("priority", 1)) * 10
		if is_hl:
			prio = 100
		elif kind == "ad_banner":
			prio = 88
		elif kind == "landmark":
			if bool(a.get("flagship", false)):
				prio = 86
			elif bool(a.get("is_hq", false)):
				prio = 85
			elif a.get("mode") == "owned":
				prio = 78 if not String(a.get("district", "")).is_empty() else 76
			elif bool(a.get("is_owned", false)):
				prio = 75
			elif bool(a.get("is_nemesis", false)):
				prio = 70
			elif bool(a.get("is_rival", false)):
				prio = 65
			elif String(a.get("zone_type", "")) == "mall" and not bool(a.get("is_vacant", false)):
				prio = 60 if lid == 0 else 56
			elif bool(a.get("is_vacant", false)):
				prio = 80 if active_filter == "vacant" else 64
			else:
				prio = 38
		elif kind == "landmark_public":
			prio = 76 if a.has("island_key") else (60 if int(a.get("priority", 1)) >= 4 else 22)
		else:
			prio = 12
		if is_far_archipelago and active_filter == "all" and not is_hl and prio < 50:
			continue
		candidates.append({
			"anchor": a,
			"scr": scr,
			"prio": prio,
			"hl": is_hl,
			"kind": kind,
			"id": lid,
		})

	candidates.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var px: int = int(x["prio"])
		var py: int = int(y["prio"])
		if px != py:
			return px > py
		return (x["scr"] as Vector2).y < (y["scr"] as Vector2).y
	)

	_label_placed_rects.assign(_label_occluder_rects)
	_label_draw_items.clear()
	var drawn_n: int = 0
	var top_safe: float = 72.0
	var bot_safe: float = size.y - 82.0

	var eff_label_cap: int = 16 if (is_far or active_filter == "vacant") else MAX_MAP_LABELS
	var marked_districts := {}
	var brand_count := 0
	for cand in candidates:
		# 标签硬上限：近中景严格 MAX_MAP_LABELS 防文字墙；远景紧凑圆标与空地筛选态放宽至 16 让「拍」标牌稳定可见
		if drawn_n >= eff_label_cap and not bool(cand["hl"]):
			continue
		var a: Dictionary = cand["anchor"]
		var scr: Vector2 = cand["scr"]
		var kind: String = cand["kind"]
		var is_hl: bool = bool(cand["hl"])
		var prio: int = int(cand["prio"])
		var lid: int = int(cand["id"])
		var branded: bool = kind == "landmark" and a.get("mode") == "owned"
		var district := String(a.get("district", "")) if branded else ""
		var district_sign := not district.is_empty() and (is_hl or not marked_districts.has(district))
		if _idle_only and branded and brand_count >= 4:
			continue

		var title: String = String(a.get("title", ""))
		var tag_txt: String = ""
		var sub_txt: String = ""
		var style: StyleBoxFlat = _hd_pill_neutral
		var title_col: Color = ThemeFactory.COL_TEXT
		var tag_col: Color = ThemeFactory.COL_TEXT_SUB
		var tag_bg: Color = ThemeFactory.COL_AGENCY_SOFT
		var ptr_col: Color = Color(ThemeFactory.COL_AGENCY_BORDER.r, ThemeFactory.COL_AGENCY_BORDER.g, ThemeFactory.COL_AGENCY_BORDER.b, 0.85)
		var alpha_m: float = 1.0
		var is_badge: bool = false
		var badge_glyph: String = ""
		var badge_bg: Color = ThemeFactory.COL_SURFACE_RAISED
		var badge_bd: Color = ThemeFactory.COL_CARD_BORDER
		var badge_tx: Color = ThemeFactory.COL_TEXT

		if kind == "street":
			alpha_m = street_alpha
			style = _hd_pill_street
			title_col = Color(ThemeFactory.COL_TEXT.r, ThemeFactory.COL_TEXT.g, ThemeFactory.COL_TEXT.b, alpha_m)
			ptr_col = Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.78 * alpha_m)
			if is_closeup:
				sub_txt = String(a.get("sub", ""))
		elif kind == "ad_banner":
			style = _hd_pill_ad
			title_col = ThemeFactory.COL_TEXT
			ptr_col = ThemeFactory.COL_GOLD
			# 投放标语可以含空格、间隔号，不能从展示文案反推或截成首个词。
			var caption := String(a.get("caption", title)).strip_edges()
			title = ("广宣 · " + caption) if a.has("spot") else caption
			tag_txt = String(a.get("tag", "广宣")).left(8)
			tag_col = ThemeFactory.COL_GOLD_DARK
			tag_bg = ThemeFactory.COL_AMBER_SOFT
			sub_txt = ""
		elif kind == "landmark_public":
			var is_isl_b: bool = a.has("island_key")
			alpha_m = 0.96 if is_isl_b else public_alpha
			style = _hd_pill_public
			if is_isl_b:
				var isl_locked: bool = bool(a.get("island_locked", false))
				title_col = ThemeFactory.COL_MUTED if isl_locked else ThemeFactory.COL_TEXT
				ptr_col = ThemeFactory.COL_BORDER if isl_locked else ThemeFactory.COL_GOLD
				tag_txt = String(a.get("tag", ""))
				tag_col = ThemeFactory.COL_MUTED if isl_locked else ThemeFactory.COL_GOLD_DARK
				tag_bg = ThemeFactory.COL_SURFACE_MUTED if isl_locked else ThemeFactory.COL_AMBER_SOFT
				if is_closeup:
					sub_txt = String(a.get("sub", ""))
			else:
				title_col = Color(ThemeFactory.COL_AGENCY_DARK.r, ThemeFactory.COL_AGENCY_DARK.g, ThemeFactory.COL_AGENCY_DARK.b, alpha_m)
				ptr_col = Color(ThemeFactory.COL_AGENCY_BORDER.r, ThemeFactory.COL_AGENCY_BORDER.g, ThemeFactory.COL_AGENCY_BORDER.b, 0.86 * alpha_m)
				if is_far and not is_hl:
					is_badge = true
					badge_glyph = "公"
					badge_bg = ThemeFactory.COL_AGENCY_SOFT
					badge_bd = ThemeFactory.COL_AGENCY
					badge_tx = ThemeFactory.COL_AGENCY_DARK
				elif is_closeup:
					sub_txt = String(a.get("sub", ""))
		else:
			var is_hq_a: bool = bool(a.get("is_hq", false))
			var is_own_a: bool = bool(a.get("is_owned", false))
			var is_riv_a: bool = bool(a.get("is_rival", false))
			var is_vac_a: bool = bool(a.get("is_vacant", false))
			var is_land_a: bool = bool(a.get("is_land_only", false))
			var is_con_a: bool = bool(a.get("is_constructing", false))
			var role_k: String = String(a.get("role", ""))
			var fl_i: int = int(a.get("floors", 12))
			var show_kpi: bool = not _idle_only and (is_closeup or (not is_far and is_hl) or (_selected_landmark_id == lid))
			var first_sign := branded and _idle_only and brand_count == 0
			if is_far and not is_hl and not district_sign and not first_sign and not bool(a.get("flagship", false)):
				is_badge = true
				badge_bg = ThemeFactory.COL_SURFACE_RAISED
				if is_hq_a:
					badge_glyph = "总"
					badge_bg = ThemeFactory.COL_GOLD
					badge_bd = ThemeFactory.COL_GOLD_DARK
					badge_tx = ThemeFactory.COL_BRAND_NAVY
					ptr_col = ThemeFactory.COL_GOLD
				elif is_own_a:
					if is_con_a:
						badge_glyph = "建"
						badge_bg = ThemeFactory.COL_AMBER_SOFT
						badge_bd = ThemeFactory.COL_GOLD_DARK
						badge_tx = ThemeFactory.COL_GOLD_DARK
					elif is_land_a:
						badge_glyph = "地"
						badge_bg = ThemeFactory.COL_PRIMARY_SOFT
						badge_bd = ThemeFactory.COL_GREEN
						badge_tx = ThemeFactory.COL_GREEN_DARK
					elif role_k == "store":
						badge_glyph = "店"
						badge_bg = ThemeFactory.COL_PRIMARY_SOFT
						badge_bd = ThemeFactory.COL_GREEN
						badge_tx = ThemeFactory.COL_GREEN_DARK
					elif role_k == "lab":
						badge_glyph = "研"
						badge_bg = ThemeFactory.COL_AGENCY_SOFT
						badge_bd = ThemeFactory.COL_AGENCY
						badge_tx = ThemeFactory.COL_AGENCY_DARK
					elif role_k == "factory":
						badge_glyph = "厂"
						badge_bg = ThemeFactory.COL_AMBER_SOFT
						badge_bd = ThemeFactory.COL_GOLD_DARK
						badge_tx = ThemeFactory.COL_GOLD_DARK
					else:
						badge_glyph = "己"
						badge_bg = ThemeFactory.COL_PRIMARY_SOFT
						badge_bd = ThemeFactory.COL_GREEN
						badge_tx = ThemeFactory.COL_GREEN_DARK
					ptr_col = badge_bd
				elif is_riv_a:
					var is_nem_b: bool = bool(a.get("is_nemesis", false))
					badge_glyph = "敌" if is_nem_b else "竞"
					badge_bg = ThemeFactory.COL_RED if is_nem_b else ThemeFactory.COL_RIVAL_SOFT
					badge_bd = ThemeFactory.COL_GOLD_DARK if is_nem_b else ThemeFactory.COL_RIVAL
					badge_tx = Color.WHITE if is_nem_b else ThemeFactory.COL_RIVAL
					ptr_col = ThemeFactory.COL_RED if is_nem_b else ThemeFactory.COL_RIVAL
				elif is_vac_a:
					var zt_v: String = String(a.get("zone_type", "mixed"))
					badge_glyph = "拍"
					badge_bg = ThemeFactory.COL_AMBER_SOFT
					badge_bd = ThemeFactory.COL_GREEN if zt_v == "mall" else (ThemeFactory.COL_AGENCY if zt_v == "rd_office" else (ThemeFactory.COL_GOLD_DARK if zt_v == "factory" else ThemeFactory.COL_GOLD_DARK))
					badge_tx = ThemeFactory.COL_GOLD_DARK
					ptr_col = badge_bd
				else:
					badge_glyph = "商" if (lid == 0 or String(a.get("zone_type", "")) == "mall") else "楼"
					badge_bg = ThemeFactory.COL_PRIMARY_SOFT if badge_glyph == "商" else ThemeFactory.COL_AGENCY_SOFT
					badge_bd = ThemeFactory.COL_GREEN if badge_glyph == "商" else ThemeFactory.COL_AGENCY
					badge_tx = ThemeFactory.COL_GREEN_DARK if badge_glyph == "商" else ThemeFactory.COL_AGENCY_DARK
					ptr_col = Color(badge_bd.r, badge_bd.g, badge_bd.b, 0.86)
			else:
				if is_hl:
					style = _hd_pill_hover
					title_col = ThemeFactory.COL_AGENCY_DARK
					ptr_col = ThemeFactory.COL_AGENCY
				if is_hq_a:
					if not is_hl:
						style = _hd_pill_hq
						title_col = ThemeFactory.COL_TEXT
						ptr_col = ThemeFactory.COL_GOLD
					tag_txt = "总部"
					tag_col = ThemeFactory.COL_GOLD_DARK
					tag_bg = ThemeFactory.COL_AMBER_SOFT
				elif is_own_a:
					if not is_hl:
						style = _hd_pill_owned
						title_col = ThemeFactory.COL_TEXT
						ptr_col = ThemeFactory.COL_GREEN
					if is_con_a:
						tag_txt = "在建·%d月" % int(a.get("build_months_left", 1))
					elif is_land_a:
						tag_txt = "我方囤地"
					elif role_k == "lab":
						tag_txt = "研发"
					elif role_k == "store":
						tag_txt = "卖场"
					elif role_k == "factory":
						tag_txt = "工厂"
					else:
						tag_txt = "我方"
					tag_col = ThemeFactory.COL_AMBER if is_con_a else (ThemeFactory.COL_GREEN_DARK if (String(a.get("mode", "")) == "owned" or is_land_a) else ThemeFactory.COL_GOLD_DARK)
					tag_bg = ThemeFactory.COL_AMBER_SOFT if is_con_a else (ThemeFactory.COL_PRIMARY_SOFT if (String(a.get("mode", "")) == "owned" or is_land_a) else ThemeFactory.COL_AMBER_SOFT)
				elif is_riv_a:
					var is_nem_p: bool = bool(a.get("is_nemesis", false))
					if not is_hl:
						style = _hd_pill_rival
						title_col = ThemeFactory.COL_RED_DARK if is_nem_p else ThemeFactory.COL_TEXT
						ptr_col = ThemeFactory.COL_RED if is_nem_p else Color(ThemeFactory.COL_RIVAL.r, ThemeFactory.COL_RIVAL.g, ThemeFactory.COL_RIVAL.b, 0.90)
					var rnm: String = String(a.get("rival_name", "友商"))
					var rnm_s: String = rnm.left(4) if rnm.length() > 4 else rnm
					var nem_s: String = String(a.get("nemesis_short", "宿敌"))
					tag_txt = ("★宿敌·%s" % nem_s) if is_nem_p else rnm_s
					tag_col = Color.WHITE if is_nem_p else ThemeFactory.COL_RIVAL
					tag_bg = ThemeFactory.COL_RED if is_nem_p else ThemeFactory.COL_RIVAL_SOFT
				elif is_vac_a:
					if not is_hl:
						style = _hd_pill_vacant
						title_col = ThemeFactory.COL_TEXT
						ptr_col = ThemeFactory.COL_GOLD
					var bp_v: int = int(a.get("buy_price", 0))
					tag_txt = ("待拍 %s" % ThemeFactory.fmt_compact_money(bp_v)) if bp_v > 0 else "待拍空地"
					tag_col = ThemeFactory.COL_GOLD_DARK
					tag_bg = ThemeFactory.COL_AMBER_SOFT
				else:
					if not is_hl:
						style = _hd_pill_neutral
						title_col = ThemeFactory.COL_TEXT
						ptr_col = Color(ThemeFactory.COL_AGENCY_BORDER.r, ThemeFactory.COL_AGENCY_BORDER.g, ThemeFactory.COL_AGENCY_BORDER.b, 0.85)
					if is_mid or is_closeup or is_hl:
						tag_txt = "旗舰" if lid == 0 else "招商"
						tag_col = ThemeFactory.COL_AGENCY_DARK
						tag_bg = ThemeFactory.COL_AGENCY_SOFT
				if show_kpi:
					sub_txt = _format_closeup_kpi(a, lid, is_hq_a, is_own_a, is_riv_a, is_vac_a, is_land_a, is_con_a, role_k, fl_i)
			if branded:
				# 已买断的楼才带企业标。每个商圈只在一栋可见楼上标出主导权。
				ptr_col = brand_color
				if is_badge:
					badge_bg = brand_color
					badge_bd = ThemeFactory.COL_GOLD if not district.is_empty() else Color.WHITE
					badge_tx = Color.WHITE
				else:
					if _idle_only or is_hq_a:
						title = brand_name
					elif not brand_name.is_empty():
						title = "%s · %s" % [brand_name.left(4), title.left(7)]
					if bool(a.get("flagship", false)):
						tag_txt = "旗舰总部"
					elif district_sign:
						tag_txt = "主导 · %s" % district
					if not district.is_empty() or bool(a.get("flagship", false)):
						tag_col = ThemeFactory.COL_BRAND_NAVY
						tag_bg = ThemeFactory.COL_GOLD_LIGHT
					else:
						tag_col = Color.WHITE
						tag_bg = brand_color

		var fsize: int = 12 if kind == "street" else (12 if kind == "landmark_public" else (14 if (is_hl or is_closeup or prio >= 75) else 12))
		if ThemeFactory.touch_mode_active:
			fsize += 2
			if kind == "ad_banner":
				fsize = 18
		var use_fnt: Font = bold_font if (kind != "street" or is_closeup) else reg_font
		var t_sz: Vector2 = Vector2.ZERO
		var tag_w: float = 0.0
		var tag_h: float = 0.0
		var tag_fsize: int = maxi(11, fsize - 1)
		var sub_sz: Vector2 = Vector2.ZERO
		var sub_fsize: int = maxi(11, fsize - 2)
		var pad_x: float = 9.0 if kind == "landmark" else 7.0
		var pad_y: float = 4.0 if kind == "landmark" else 3.0
		var box_w: float = 30.0 if ThemeFactory.touch_mode_active else FAR_BADGE_SIZE
		var box_h: float = box_w
		var stem_h: float = 8.0 if is_badge else (11.0 if kind == "landmark" else 6.0)
		if not is_badge:
			t_sz = use_fnt.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
			if not tag_txt.is_empty():
				var tgsz: Vector2 = bold_font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fsize)
				tag_w = tgsz.x + 10.0
				tag_h = tgsz.y + 2.0
			if not sub_txt.is_empty():
				sub_sz = reg_font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_fsize)
			var top_row_w: float = t_sz.x + ((6.0 + tag_w) if tag_w > 0.0 else 0.0) + (fsize + 5.0 if branded else 0.0)
			box_w = maxf(top_row_w, sub_sz.x) + pad_x * 2.0
			box_h = t_sz.y + pad_y * 2.0 + ((sub_sz.y + 2.0) if not sub_txt.is_empty() else 0.0)
		var pill: Rect2 = Rect2(scr.x - box_w * 0.5, scr.y - stem_h - box_h, box_w, box_h)
		pill.position.x = clampf(pill.position.x, 14.0, maxf(14.0, size.x - box_w - 14.0))

		if pill.position.y < top_safe:
			if is_hl or prio >= 50:
				pill.position.y = top_safe
			else:
				continue
		elif pill.end.y > bot_safe:
			if not is_hl:
				continue
			pill.position.y = maxf(top_safe, bot_safe - box_h)

		# 智能防重叠与 HUD 避让（优先纵向微移再横向避让，杜绝高密度建筑群铭牌堆叠与引线交叉）
		var overlaps: bool = false
		for pr in _label_placed_rects:
			if pr.grow(4.0).intersects(pill):
				overlaps = true
				break
		if overlaps and (is_hl or prio >= 20):
			for off_v in LABEL_TRY_OFFSETS:
				var cx_p: float = clampf(pill.position.x + off_v.x, 14.0, maxf(14.0, size.x - pill.size.x - 14.0))
				var cy_p: float = pill.position.y + off_v.y
				var cand_r: Rect2 = Rect2(cx_p, cy_p, pill.size.x, pill.size.y)
				if cand_r.position.y < top_safe or cand_r.end.y > bot_safe:
					continue
				var hit2: bool = false
				for pr2 in _label_placed_rects:
					if pr2.grow(4.0).intersects(cand_r):
						hit2 = true
						break
				if not hit2:
					pill = cand_r
					overlaps = false
					break
		if overlaps and not is_hl:
			continue

		# 若非总部/非悬停建筑的原始锚点被引导卡等 HUD 面板直接挡住，跳过绘制避免在卡片下方伸出无源引线
		var anchor_occluded: bool = false
		for ocr in _label_occluder_rects:
			if ocr.has_point(scr):
				anchor_occluded = true
				break
		if anchor_occluded and not is_hl and prio < 80:
			continue

		if branded:
			brand_count += 1
			if district_sign and not bool(a.get("flagship", false)):
				marked_districts[district] = true
		if kind == "ad_banner" or (branded and not is_badge):
			# 将广告和企业招牌标题的基线对齐到屏幕像素。
			var text_start := pill.position + Vector2(pad_x + (fsize + 5.0 if branded else 0.0), pad_y + use_fnt.get_ascent(fsize))
			pill.position += canvas_inv * (canvas_xf * text_start).round() - text_start
		_label_placed_rects.append(pill)
		if not is_hl:
			drawn_n += 1
		_label_draw_items.append({
			"pill": pill,
			"scr": scr,
			"kind": kind,
			"id": lid,
			"hl": is_hl,
			"branded": branded,
			"is_badge": is_badge,
			"badge_glyph": badge_glyph,
			"badge_bg": badge_bg,
			"badge_bd": badge_bd,
			"badge_tx": badge_tx,
			"anchor_occluded": anchor_occluded,
			"style": style,
			"title": title,
			"title_col": title_col,
			"tag_txt": tag_txt,
			"tag_col": tag_col,
			"tag_bg": tag_bg,
			"tag_w": tag_w,
			"tag_h": tag_h,
			"tag_fsize": tag_fsize,
			"sub_txt": sub_txt,
			"sub_fsize": sub_fsize,
			"ptr_col": ptr_col,
			"alpha_m": alpha_m,
			"fsize": fsize,
			"use_fnt": use_fnt,
			"t_sz": t_sz,
			"pad_x": pad_x,
			"pad_y": pad_y,
		})

	# 确定性屏幕空间垂直退让（最多 6 轮，gap=6px，严格钳制在视口安全区内，消除副岛标题与图钉叠压）
	var n_draw: int = _label_draw_items.size()
	var de_gap: float = 6.0
	for _de_iter in range(6):
		var moved_any: bool = false
		for i in range(n_draw):
			var ri: Rect2 = _label_draw_items[i]["pill"] as Rect2
			for j in range(i + 1, n_draw):
				var rj: Rect2 = _label_draw_items[j]["pill"] as Rect2
				if ri.position.x >= rj.end.x + de_gap or rj.position.x >= ri.end.x + de_gap:
					continue
				if ri.position.y >= rj.end.y + de_gap or rj.position.y >= ri.end.y + de_gap:
					continue
				var top_is_i: bool = (ri.position.y + ri.size.y * 0.5) <= (rj.position.y + rj.size.y * 0.5)
				var top_r: Rect2 = ri if top_is_i else rj
				var bot_r: Rect2 = rj if top_is_i else ri
				var pen: float = (top_r.end.y + de_gap) - bot_r.position.y
				if pen <= 0.0:
					continue
				var half_p: float = pen * 0.5 + 0.5
				top_r.position.y = clampf(top_r.position.y - half_p, top_safe, maxf(top_safe, bot_safe - top_r.size.y))
				bot_r.position.y = clampf(bot_r.position.y + half_p, top_safe, maxf(top_safe, bot_safe - bot_r.size.y))
				var rem_p: float = (top_r.end.y + de_gap) - bot_r.position.y
				if rem_p > 0.0:
					if bot_r.end.y + rem_p <= bot_safe:
						bot_r.position.y += rem_p
					elif top_r.position.y - rem_p >= top_safe:
						top_r.position.y -= rem_p
				if top_is_i:
					ri = top_r
					rj = bot_r
				else:
					rj = top_r
					ri = bot_r
				_label_draw_items[i]["pill"] = ri
				_label_draw_items[j]["pill"] = rj
				moved_any = true
		if not moved_any:
			break

	# Pass 1：统一先画所有精准引线（底层，防跨卡穿插：若中点落入他卡则缩短引线或抑制）
	for stem_i in range(_label_draw_items.size()):
		var st_d: Dictionary = _label_draw_items[stem_i]
		var s_kind: String = String(st_d["kind"])
		var s_occ: bool = bool(st_d["anchor_occluded"])
		if s_kind == "street" or s_occ:
			continue
		var s_pill: Rect2 = st_d["pill"] as Rect2
		var s_scr: Vector2 = st_d["scr"] as Vector2
		var s_ptr_col: Color = st_d["ptr_col"] as Color
		var s_alpha_m: float = float(st_d["alpha_m"])
		var anchor_pt: Vector2 = Vector2(clampf(s_scr.x, 14.0, size.x - 14.0), clampf(s_scr.y, top_safe - 8.0, bot_safe + 12.0))
		var start_x: float = s_pill.get_center().x if bool(st_d["is_badge"]) else clampf(anchor_pt.x, s_pill.position.x + 8.0, s_pill.end.x - 8.0)
		var start_y: float = s_pill.end.y if anchor_pt.y >= s_pill.get_center().y else s_pill.position.y
		var start_pt: Vector2 = Vector2(start_x, start_y)
		var end_pt: Vector2 = start_pt + (anchor_pt - start_pt).limit_length(46.0)
		var mid_pt: Vector2 = (start_pt + end_pt) * 0.5
		var stem_blocked: bool = false
		for ocr2 in _label_occluder_rects:
			if ocr2.has_point(end_pt) or ocr2.has_point(mid_pt):
				stem_blocked = true
				break
		if not stem_blocked:
			for other_i in range(_label_draw_items.size()):
				if other_i == stem_i:
					continue
				var other_pill: Rect2 = (_label_draw_items[other_i] as Dictionary)["pill"] as Rect2
				if other_pill.has_point(mid_pt) or other_pill.has_point(end_pt):
					stem_blocked = true
					break
		if not stem_blocked:
			_map_labels_overlay.draw_line(start_pt, end_pt, s_ptr_col, 1.5, true)
			_map_labels_overlay.draw_circle(end_pt, 3.2, Color(0.05, 0.08, 0.07, 0.88 * s_alpha_m))
			_map_labels_overlay.draw_circle(end_pt, 2.1, s_ptr_col)

	# Pass 2：再画所有铭牌卡片本体，确保铭牌永远清晰压在引线之上
	for item_d in _label_draw_items:
		var d_pill: Rect2 = item_d["pill"] as Rect2
		var d_kind: String = String(item_d["kind"])
		var d_lid: int = int(item_d["id"])
		var d_hl: bool = bool(item_d["hl"])
		var d_is_badge: bool = bool(item_d["is_badge"])
		var d_style: StyleBoxFlat = item_d["style"] as StyleBoxFlat
		var d_title: String = String(item_d["title"])
		var d_title_col: Color = item_d["title_col"] as Color
		var d_tag_txt: String = String(item_d["tag_txt"])
		var d_tag_col: Color = item_d["tag_col"] as Color
		var d_tag_bg: Color = item_d["tag_bg"] as Color
		var d_tag_w: float = float(item_d["tag_w"])
		var d_tag_h: float = float(item_d["tag_h"])
		var d_tag_fsize: int = int(item_d["tag_fsize"])
		var d_sub_txt: String = String(item_d["sub_txt"])
		var d_sub_fsize: int = int(item_d["sub_fsize"])
		var d_alpha_m: float = float(item_d["alpha_m"])
		var d_fsize: int = int(item_d["fsize"])
		var d_use_fnt: Font = item_d["use_fnt"] as Font
		var d_t_sz: Vector2 = item_d["t_sz"] as Vector2
		var d_pad_x: float = float(item_d["pad_x"])
		var d_pad_y: float = float(item_d["pad_y"])

		if (d_kind == "landmark" or d_kind == "landmark_public") and d_lid >= 0:
			_label_hit_rects.append({"id": d_lid, "rect": d_pill.grow(3.0) if d_is_badge else d_pill})
		elif d_kind == "ad_banner":
			_label_hit_rects.append({"id": -100, "rect": d_pill})

		if d_is_badge:
			var c_pt: Vector2 = d_pill.get_center()
			var rad: float = d_pill.size.x * 0.5
			var b_bg: Color = item_d["badge_bg"] as Color
			var b_bd: Color = item_d["badge_bd"] as Color
			var b_tx: Color = item_d["badge_tx"] as Color
			var b_gl: String = String(item_d["badge_glyph"])
			_map_labels_overlay.draw_circle(c_pt + Vector2(0.0, 1.5), rad, Color(ThemeFactory.COL_SHADOW.r, ThemeFactory.COL_SHADOW.g, ThemeFactory.COL_SHADOW.b, 0.45 * d_alpha_m))
			_map_labels_overlay.draw_circle(c_pt, rad, Color(b_bg.r, b_bg.g, b_bg.b, 0.94 * d_alpha_m))
			_map_labels_overlay.draw_arc(c_pt, rad - 0.8, 0.0, TAU, 24, Color(b_bd.r, b_bd.g, b_bd.b, d_alpha_m), 1.6, true)
			var glyph_size := 16 if ThemeFactory.touch_mode_active else 12
			var g_sz := bold_font.get_string_size(b_gl, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size)
			var g_pos := c_pt + Vector2(-g_sz.x * 0.5, bold_font.get_ascent(glyph_size) - g_sz.y * 0.5)
			_map_labels_overlay.draw_string(bold_font, g_pos, b_gl, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size, Color(b_tx.r, b_tx.g, b_tx.b, d_alpha_m))
			continue

		if d_alpha_m < 0.99:
			_map_labels_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var bg_c: Color = d_style.bg_color
			var bd_c: Color = d_style.border_color
			d_style.bg_color = Color(bg_c.r, bg_c.g, bg_c.b, bg_c.a * d_alpha_m)
			d_style.border_color = Color(bd_c.r, bd_c.g, bd_c.b, bd_c.a * d_alpha_m)
			_map_labels_overlay.draw_style_box(d_style, d_pill)
			d_style.bg_color = bg_c
			d_style.border_color = bd_c
		else:
			_map_labels_overlay.draw_style_box(d_style, d_pill)

		var baseline_y: float = d_pill.position.y + d_pad_y + d_use_fnt.get_ascent(d_fsize)
		var cur_x: float = d_pill.position.x + d_pad_x
		var title_x := cur_x
		if item_d.branded:
			# 三柱标与旗舰总部轮廓相同，直接绘制在高清覆盖层。
			var step_x := d_fsize / 3.0
			for i in 3:
				var h := d_fsize * (0.50 + 0.25 * i)
				_map_labels_overlay.draw_rect(Rect2(cur_x + step_x * i, baseline_y - h, step_x - 1.0, h), brand_color)
			title_x += d_fsize + 5.0
		_map_labels_overlay.draw_string(d_use_fnt, Vector2(title_x, baseline_y), d_title, HORIZONTAL_ALIGNMENT_LEFT, -1, d_fsize, d_title_col)
		if d_tag_w > 0.0:
			var tag_x: float = title_x + d_t_sz.x + 6.0
			var tag_y: float = d_pill.position.y + d_pad_y + maxf(0.0, (d_t_sz.y - d_tag_h) * 0.5)
			var tag_r: Rect2 = Rect2(tag_x, tag_y, d_tag_w, d_tag_h)
			_map_labels_overlay.draw_rect(tag_r, d_tag_bg, true)
			var tag_base: float = tag_y + bold_font.get_ascent(d_tag_fsize) + 0.5
			_map_labels_overlay.draw_string(bold_font, Vector2(tag_x + 5.0, tag_base), d_tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, d_tag_fsize, d_tag_col)
		if not d_sub_txt.is_empty():
			var sub_y: float = d_pill.position.y + d_pad_y + d_t_sz.y + 2.0 + reg_font.get_ascent(d_sub_fsize)
			var sub_col: Color = Color(ThemeFactory.COL_TEXT_SUB.r, ThemeFactory.COL_TEXT_SUB.g, ThemeFactory.COL_TEXT_SUB.b, 0.96 * d_alpha_m) if not d_hl else ThemeFactory.COL_AGENCY_DARK
			_map_labels_overlay.draw_string(reg_font, Vector2(cur_x, sub_y), d_sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, d_sub_fsize, sub_col)


func _format_closeup_kpi(a: Dictionary, lid: int, is_hq_a: bool, is_own_a: bool, is_riv_a: bool, is_vac_a: bool, is_land_a: bool, is_con_a: bool, role_k: String, fl_i: int) -> String:
	if is_hq_a:
		if state != null and state.turn_index > 0 and not state.last_month_summary.is_empty():
			var sm_hq: Dictionary = state.last_month_summary
			var gp_hq: int = int(sm_hq.get("gross_profit", int(sm_hq.get("sales_revenue", 0)) - int(sm_hq.get("sales_cogs", 0))))
			var net_op_hq: int = gp_hq + int(sm_hq.get("other_operating_rev", 0)) - int(sm_hq.get("fixed_cost", 0)) - int(sm_hq.get("operating_expense", 0)) - int(sm_hq.get("equipment_depreciation", 0))
			var sign_s: String = "+" if net_op_hq >= 0 else ""
			return "上月营业净利 %s%s" % [sign_s, ThemeFactory.fmt_compact_money(net_op_hq)]
		var hq_site: Dictionary = EstateSim.get_site_by_landmark(state, lid) if state != null else {}
		var hq_cap: int = int(round(float(hq_site.get("store_capacity", 85)) * (EstateSim.era_capacity_scale(state.year) if state != null else 1.0)))
		return "柜位吞吐 %d · Lv.%d" % [hq_cap, int(a.get("level", 1))]
	if is_own_a:
		if is_con_a:
			var b_tot_a: int = maxi(1, int(a.get("build_months_total", 9)))
			var b_rem_a: int = int(a.get("build_months_left", 1))
			return "施工 %d/%d月 · 剩%d月" % [maxi(0, b_tot_a - b_rem_a), b_tot_a, b_rem_a]
		if is_land_a:
			return "自有净地 · 可开工自建"
		var site_d: Dictionary = EstateSim.get_site_by_landmark(state, lid) if state != null else {}
		if role_k == "store":
			var st_cap: int = int(round(float(site_d.get("store_capacity", 60)) * (EstateSim.era_capacity_scale(state.year) if state != null else 1.0)))
			if state != null and state.last_store_overflow_pct > 0:
				return "柜位 %d · 客流溢出 %d%%" % [st_cap, state.last_store_overflow_pct]
			if String(a.get("mode", "")) == "owned":
				return "柜位吞吐 %d · 自有免租" % st_cap
			var rent_m: int = int(site_d.get("monthly_rent", 0))
			return ("柜位吞吐 %d · 月租%s" % [st_cap, ThemeFactory.fmt_compact_money(rent_m)]) if rent_m > 0 else ("柜位吞吐 %d · Lv.%d" % [st_cap, int(a.get("level", 1))])
		if role_k == "lab":
			var proj_n: int = state.active_projects.size() if state != null else 0
			var staff_l: int = int(site_d.get("staff_capacity", 16))
			return ("在研 %d 项 · 容员 %d" % [proj_n, staff_l]) if proj_n > 0 else ("待立项 · 容员 %d" % staff_l)
		if role_k == "factory":
			var raw_fac: int = int(site_d.get("factory_capacity", 60))
			var fac_c: int = EstateSim.site_factory_capacity(state, raw_fac) if state != null else raw_fac
			return "月产能 %d 台 · Lv.%d" % [fac_c, int(a.get("level", 1))]
		return "%s · Lv.%d" % ["自有免租" if String(a.get("mode", "")) == "owned" else "租用中", int(a.get("level", 1))]
	if is_riv_a:
		return "竞品【%s】驻扎 · %dF" % [String(a.get("rival_name", "友商")), fl_i]
	if is_vac_a:
		var bp_v: int = int(a.get("buy_price", 0))
		return ("拍地报价 %s" % ThemeFactory.fmt_compact_money(bp_v)) if bp_v > 0 else "待拍空地 · 可自建"
	return "%dF · 旗舰商业" % fl_i if lid == 0 else ("%dF · %s" % [fl_i, String(a.get("zone_label", "开放招商"))])


static func _first_overlapping_rect(r: Rect2, avoid_a: Array[Rect2], avoid_b: Array[Rect2]) -> Rect2:
	for ar in avoid_a:
		if ar.intersects(r):
			return ar
	for br in avoid_b:
		if br.intersects(r):
			return br
	return Rect2()


static func _resolve_floater_rect(rect: Rect2, avoid_labels: Array[Rect2], placed_floaters: Array[Rect2], view_sz: Vector2) -> Rect2:
	var min_x: float = 14.0
	var max_x: float = maxf(min_x, view_sz.x - rect.size.x - 14.0)
	var min_y: float = 142.0
	var max_y: float = maxf(min_y + rect.size.y, view_sz.y - 84.0)
	var base_pos: Vector2 = Vector2(
		clampf(rect.position.x, min_x, max_x),
		clampf(rect.position.y, min_y, maxf(min_y, max_y - rect.size.y))
	)
	rect.position = base_pos
	if _first_overlapping_rect(rect, avoid_labels, placed_floaters).size.x <= 0.0:
		return rect
	var step_y: float = rect.size.y + 8.0
	var step_x: float = rect.size.x + 12.0
	var best_rect: Rect2 = rect
	var best_dist: float = 1e12
	var found: bool = false
	var y_offs: Array[float] = [0.0, -step_y, -step_y * 2.0, -step_y * 3.0, step_y, step_y * 2.0, step_y * 3.0]
	var x_offs: Array[float] = [0.0, -step_x * 0.65, step_x * 0.65, -step_x * 1.25, step_x * 1.25, -step_x * 1.9, step_x * 1.9]
	for dy in y_offs:
		for dx in x_offs:
			var cx: float = clampf(base_pos.x + dx, min_x, max_x)
			var cy: float = clampf(base_pos.y + dy, min_y, maxf(min_y, max_y - rect.size.y))
			var cand: Rect2 = Rect2(Vector2(cx, cy), rect.size)
			if _first_overlapping_rect(cand, avoid_labels, placed_floaters).size.x <= 0.0:
				var d: float = (cand.position - base_pos).length_squared()
				if dy <= 0.0:
					d *= 0.72
				if d < best_dist:
					best_dist = d
					best_rect = cand
					found = true
	if found:
		return best_rect
	return rect


func _draw_3d_floaters_overlay() -> void:
	if _floater_overlay == null or _maquette == null or _fl_active_count <= 0:
		return
	var hq_id: int = _resolve_hint_landmark_id("hq")
	var fnt: Font = ThemeFactory.get_bold_font()
	var avoid_labels := _label_occluder_rects.duplicate()
	if _map_labels_overlay != null and _map_labels_overlay.visible:
		for item_d in _label_draw_items:
			avoid_labels.append(((item_d as Dictionary)["pill"] as Rect2).grow(4.0))
	var placed_floaters: Array[Rect2] = []
	var vis_idx: int = 0
	for idx in range(FLOATER_POOL_CAP):
		if _fl_active[idx] == 0:
			continue
		var age: float = _fl_age[idx]
		if age < 0.0:
			continue
		var target_lm: int = _fl_lm_id[idx] if _fl_lm_id[idx] >= 0 else hq_id
		var vp_scr: Vector2 = _maquette.project_landmark_screen_pos(target_lm)
		var base_scr: Vector2 = (_subvp_to_local_pos(vp_scr) + Vector2(0.0, -38.0)) if vp_scr.x >= -100.0 else (size * Vector2(0.45, 0.36))
		var ttl: float = maxf(0.1, _fl_ttl[idx])
		var prog: float = clampf(age / ttl, 0.0, 1.0)
		var ease_rise: float = (1.0 - (1.0 - prog) * (1.0 - prog)) * 54.0
		var alpha: float = clampf(minf(age / 0.14, (1.0 - prog) * 1.45), 0.0, 1.0)
		var txt: String = _fl_text[idx]
		var col: Color = _fl_col[idx]
		if col == ThemeFactory.COL_GREEN_DARK or col == ThemeFactory.COL_GREEN_SOFT:
			col = ThemeFactory.COL_GREEN_DARK
		elif col == ThemeFactory.COL_RED_DARK or col == ThemeFactory.COL_RED_SOFT:
			col = ThemeFactory.COL_RED_DARK
		elif col == ThemeFactory.COL_PRIMARY:
			col = ThemeFactory.COL_AGENCY_DARK
		elif col == ThemeFactory.COL_GOLD_LIGHT:
			col = ThemeFactory.COL_GOLD_DARK
		var sz: Vector2 = fnt.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var p: Vector2 = base_scr + Vector2(-sz.x * 0.5, -62.0 + _fl_dy[idx] - float(vis_idx) * 34.0 - ease_rise)
		p.x = clampf(p.x, 18.0, maxf(18.0, size.x - sz.x - 24.0))
		p.y = maxf(68.0, p.y)
		var rect: Rect2 = Rect2(p - Vector2(11.0, 15.0), sz + Vector2(22.0, 11.0))
		rect = _resolve_floater_rect(rect, avoid_labels, placed_floaters, size)
		p = rect.position + Vector2(11.0, 15.0)
		placed_floaters.append(rect.grow(4.0))
		_floater_3d_box.bg_color = Color(1.0, 1.0, 1.0, 0.96 * alpha)
		_floater_3d_box.border_color = Color(col.r, col.g, col.b, 0.62 * alpha)
		_floater_overlay.draw_style_box(_floater_3d_box, rect)
		_floater_overlay.draw_string(fnt, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col.r, col.g, col.b, alpha))
		vis_idx += 1


func zoom_in_3d() -> void:
	if _maquette != null:
		_maquette.zoom_by(0.84)
		_mark_labels_dirty()


func zoom_out_3d() -> void:
	if _maquette != null:
		_maquette.zoom_by(1.19)
		_mark_labels_dirty()


func reset_north_3d() -> void:
	if _maquette != null:
		_maquette.set_camera_preset("overview", true)
		_mark_labels_dirty()


func set_camera_preset(preset: String, smooth: bool = true) -> void:
	if _maquette != null:
		_maquette.set_camera_preset(preset, smooth)
		_mark_labels_dirty()


func focus_story_lens(lens_key: String, smooth: bool = true) -> void:
	if _maquette != null:
		_maquette.focus_story_lens(lens_key, smooth)
		_mark_labels_dirty()


func focus_ad_showcase() -> void:
	if _maquette == null or state == null:
		return
	var ad_info: Dictionary = MarketSim.active_ad_summary(state)
	var has_ship: bool = bool(ad_info.get("has_airship", false))
	var target_id: int = 0 if bool(ad_info.get("has_mall_screen_and_arch", false)) else 1
	if target_id == 1:
		for s in state.owned_sites:
			if String(s.get("role", "")) == "hq":
				target_id = int(s.get("landmark_id", 1))
				break
	if has_ship and _maquette.has_method("snap_airship_for_showcase"):
		_maquette.call("snap_airship_for_showcase")
	var foc_dist: float = 355.0 if has_ship else 295.0
	_maquette.focus_landmark(target_id, true, foc_dist, false)
	_mark_labels_dirty()


func set_map_filter(fkey: String) -> void:
	_set_map_filter(fkey)


func refresh_3d_buildings() -> void:
	if _maquette != null:
		_maquette.rebuild_buildings_if_needed(false)
		_mark_labels_dirty()


func set_active_city(city_id: String) -> void:
	if _maquette != null:
		_maquette.set_city(city_id)
		_maquette.set_camera_preset("overview", true)
		_mark_labels_dirty()


func get_living_city_stats() -> Dictionary:
	if _maquette != null:
		return _maquette.get_living_city_stats()
	return {"vehicles": 0, "walkers": 0, "seated": 0, "cyclists": 0, "launch_crowd": 0, "total_people": 0}


func set_graphics_quality(tier: String) -> void:
	_graphics_quality = tier
	if _sub_vp != null:
		_sync_3d_viewport_resolution()
	if _maquette != null:
		_maquette.set_graphics_quality(tier, _mobile_rendering)


func set_controls_visible(on: bool) -> void:
	if not on and _hover_tip != null:
		_hover_tip.visible = false


func set_sky_mode(mode: String) -> void:
	if mode in ["auto", "day", "dusk", "night"]:
		sky_mode = mode
		if _maquette != null:
			var ph: float = get_day_phase()
			_maquette.apply_atmosphere(get_night_intensity_for_phase(ph), ph)


func set_diorama_mode(on: bool) -> void:
	diorama_mode = on
	_mark_labels_dirty()
	if _map_labels_overlay != null:
		_map_labels_overlay.queue_redraw()


func _set_map_filter(fkey: String) -> void:
	active_filter = "all" if (active_filter == fkey and fkey != "all") else fkey
	if _maquette != null:
		_maquette.set_filter(active_filter)
	_mark_labels_dirty()
	if _map_labels_overlay != null:
		_map_labels_overlay.queue_redraw()


func _reset_touch_state() -> void:
	_touch_points.clear()
	_single_touch_id = -1
	_touch_moved = false
	_multi_touch_active = false
	_pinch_prev_dist = 0.0
	_pinch_prev_angle = 0.0
	_touch_pending = false
	_reset_touch_rotation()


func _reset_touch_rotation() -> void:
	_rot_accum = 0.0
	_rot_dir = 0.0
	_rot_streak = 0
	_rot_armed = false


func _sync_render_activity() -> void:
	if _sub_vp == null:
		return
	var active := not _background_paused and is_visible_in_tree() and (not _modal_paused or _modal_pause_countdown > 0)
	_sub_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if active else SubViewport.UPDATE_DISABLED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_background_paused = true
		_sync_render_activity()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_background_paused = false
		_sync_render_activity()
	elif what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_render_activity()
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_dragging = false
		_reset_touch_state()


func set_modal_paused(paused: bool) -> void:
	if _modal_paused == paused:
		return
	_modal_paused = paused
	if paused:
		_dragging = false
		_reset_touch_state()
		# 留 1 帧让毛玻璃背景完成采样，之后暂停底层 3D SubViewport 重绘以省 GPU/电耗
		_modal_pause_countdown = 1
	else:
		_modal_pause_countdown = 0
	_sync_render_activity()


func bind(p_data: DataLoader, p_state: GameState) -> void:
	ensure_3d_maquette_ready()
	data = p_data
	state = p_state
	_selected_landmark_id = -1
	_hovered_landmark_id = -1
	_dragging = false
	_reset_touch_state()
	set_modal_paused(false)
	active_filter = "all"
	sky_mode = "auto"
	diorama_mode = false
	clear_floaters()
	if _hover_tip != null:
		_hover_tip.visible = false
	if _floater_overlay != null:
		_floater_overlay.queue_redraw()
	if _maquette != null:
		_maquette.bind(p_data, p_state)
		_maquette.set_camera_preset("overview", false)
	# 新玩家首次进入地图：短时间显示关键地标铭牌，帮助建立「地图可交互」的心智
	_labels_hint_left = FIRST_ENTRY_LABEL_SEC
	_mark_labels_dirty()
	if _map_labels_overlay != null:
		_map_labels_overlay.queue_redraw()


func set_selected_landmark(lm_id: int) -> void:
	_selected_landmark_id = lm_id
	if _maquette != null:
		_maquette.set_selected_landmark(lm_id)
		if lm_id >= 0:
			_maquette.focus_landmark(lm_id, true, 198.0, true)
	_mark_labels_dirty()
	if _map_labels_overlay != null:
		_map_labels_overlay.queue_redraw()


func get_camera_level() -> String:
	return _maquette.get_camera_level() if _maquette != null else "free"


func get_camera_level_label() -> String:
	return _maquette.get_camera_level_label() if _maquette != null else "自由"


func get_camera_preset_key() -> String:
	return _maquette.get_camera_preset_key() if _maquette != null else ""


func set_event_landmarks(ids: Array) -> void:
	if _maquette != null:
		_maquette.set_event_landmarks(ids)


func _ensure_floater_pool() -> void:
	if _fl_pool_ready:
		return
	_fl_pool_ready = true
	_fl_active.resize(FLOATER_POOL_CAP)
	_fl_age.resize(FLOATER_POOL_CAP)
	_fl_ttl.resize(FLOATER_POOL_CAP)
	_fl_dy.resize(FLOATER_POOL_CAP)
	_fl_col.resize(FLOATER_POOL_CAP)
	_fl_text.resize(FLOATER_POOL_CAP)
	_fl_lm_id.resize(FLOATER_POOL_CAP)
	for i in range(FLOATER_POOL_CAP):
		_fl_active[i] = 0
		_fl_age[i] = 0.0
		_fl_ttl[i] = 1.6
		_fl_dy[i] = -128.0
		_fl_col[i] = ThemeFactory.COL_GOLD_LIGHT
		_fl_text[i] = ""
		_fl_lm_id[i] = 1
	_fl_active_count = 0
	_fl_next_slot = 0


func _resolve_primary_store_landmark_id(ev: Dictionary = {}) -> int:
	if not ev.is_empty():
		var ev_lid: int = int(ev.get("landmark_id", -1))
		if ev_lid >= 0:
			return ev_lid
	var hq_id: int = _resolve_hint_landmark_id("hq")
	if state == null or state.owned_sites.is_empty():
		return hq_id
	var best_store_id: int = -1
	var best_store_score: int = -1
	var best_sales_fallback_id: int = -1
	var best_sales_score: int = -1
	for s in state.owned_sites:
		var sd: Dictionary = s as Dictionary
		var mode_s: String = String(sd.get("mode", ""))
		if EstateSim.is_site_inactive(mode_s):
			continue
		var lid: int = int(sd.get("landmark_id", -1))
		if lid < 0:
			continue
		var role_s: String = String(sd.get("role", ""))
		var cap_i: int = int(sd.get("store_capacity", 0))
		var lvl_i: int = int(sd.get("level", 1))
		# 按在营门店吞吐量与等级综合排序，锁定主力旗舰店作为销售回款浮字落点
		var score: int = cap_i * 100 + lvl_i * 10 + lid
		if role_s == "store":
			if score > best_store_score:
				best_store_score = score
				best_store_id = lid
		elif role_s == "hq" or cap_i > 0:
			if score > best_sales_score:
				best_sales_score = score
				best_sales_fallback_id = lid
	if best_store_id >= 0:
		return best_store_id
	if best_sales_fallback_id >= 0:
		return best_sales_fallback_id
	return hq_id


func get_store_screen_pos() -> Vector2:
	var global_origin: Vector2 = get_global_position()
	if _maquette == null:
		return global_origin + size * Vector2(0.5, 0.55)
	var lm_id: int = _resolve_primary_store_landmark_id()
	var local_pt: Vector2 = Vector2(-999.0, -999.0)
	var anchors: Array[Dictionary] = _maquette.get_map_label_anchors()
	for a in anchors:
		if String(a.get("kind", "")) == "landmark" and int(a.get("id", -1)) == lm_id:
			var wp: Variant = a.get("world_pos", null)
			if wp is Vector3:
				var vp_w: Vector2 = _maquette.project_world_pos(wp as Vector3)
				if vp_w.x >= -100.0:
					local_pt = _subvp_to_local_pos(vp_w)
			break
	if local_pt.x < -100.0:
		var vp_b: Vector2 = _maquette.project_landmark_screen_pos(lm_id)
		if vp_b.x >= -100.0:
			local_pt = _subvp_to_local_pos(vp_b)
	if local_pt.x < -100.0:
		local_pt = size * Vector2(0.5, 0.55)
	else:
		local_pt.x = clampf(local_pt.x, 24.0, maxf(24.0, size.x - 24.0))
		local_pt.y = clampf(local_pt.y, 64.0, maxf(64.0, size.y - 96.0))
	return global_origin + local_pt


func _resolve_hint_landmark_id(world_hint: String) -> int:
	var hq_id: int = 1
	if state != null and not state.owned_sites.is_empty():
		hq_id = int(state.owned_sites[0].get("landmark_id", 1))
		for s in state.owned_sites:
			var sd: Dictionary = s as Dictionary
			var role_s: String = String(sd.get("role", ""))
			if role_s == "hq":
				hq_id = int(sd.get("landmark_id", hq_id))
				break
	if world_hint == "store" or world_hint == "sales" or world_hint == "mall" or world_hint == "distributor":
		if state != null:
			var best_lid: int = -1
			var best_score: int = -1
			for s2 in state.owned_sites:
				var sd2: Dictionary = s2 as Dictionary
				if EstateSim.is_site_inactive(String(sd2.get("mode", ""))):
					continue
				if String(sd2.get("role", "")) == "store":
					var lid2: int = int(sd2.get("landmark_id", 0))
					var sc2: int = int(sd2.get("store_capacity", 0)) * 100 + int(sd2.get("level", 1)) * 10 + lid2
					if sc2 > best_score:
						best_score = sc2
						best_lid = lid2
			if best_lid >= 0:
				return best_lid
		return 0 if world_hint == "mall" else hq_id
	if world_hint == "lab" or world_hint == "research":
		if state != null:
			for s3 in state.owned_sites:
				var sd3: Dictionary = s3 as Dictionary
				if String(sd3.get("role", "")) == "lab":
					return int(sd3.get("landmark_id", hq_id))
	elif world_hint == "factory":
		if state != null:
			for s4 in state.owned_sites:
				var sd4: Dictionary = s4 as Dictionary
				if String(sd4.get("role", "")) == "factory":
					return int(sd4.get("landmark_id", hq_id))
	return hq_id


func _push_pooled_floater(text: String, col: Color, ttl: float, lm_id: int, delay_sec: float = 0.0) -> void:
	if text.is_empty():
		return
	_ensure_floater_pool()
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
	_fl_age[slot] = -maxf(0.0, delay_sec)
	_fl_ttl[slot] = maxf(0.2, ttl)
	_fl_dy[slot] = -52.0
	_fl_col[slot] = col
	_fl_text[slot] = text
	_fl_lm_id[slot] = lm_id
	if _floater_overlay != null:
		_floater_overlay.queue_redraw()


func clear_floaters() -> void:
	_ensure_floater_pool()
	for i in range(FLOATER_POOL_CAP):
		_fl_active[i] = 0
	_fl_active_count = 0
	if _floater_overlay != null:
		_floater_overlay.queue_redraw()


func spawn_floating_gain(text: String, col: Color, world_hint: String = "") -> void:
	if state == null or state.owned_sites.is_empty() or text.is_empty():
		return
	var lm_id: int = _resolve_hint_landmark_id(world_hint)
	_push_pooled_floater(text, col, 1.6, lm_id)


func spawn_celebration_floater(text: String, col: Color = ThemeFactory.COL_PRIMARY) -> void:
	if state == null or state.owned_sites.is_empty() or text.is_empty():
		return
	_push_pooled_floater(text, col, 2.9, _resolve_hint_landmark_id("hq"))


func spawn_turn_floaters(events: Array) -> void:
	clear_floaters()
	# P0 事件地标高亮：每次月结按事件重置（新地标竣工 → 朱砂红环，最多 3 个，不叠加不残留）
	var ev_ids: Array = []
	for ev_l in events:
		if String(ev_l.get("type", "")) == "landmark_opened":
			var lid_ev: int = int(ev_l.get("landmark_id", -1))
			if lid_ev >= 0 and not ev_ids.has(lid_ev) and ev_ids.size() < 3:
				ev_ids.append(lid_ev)
	set_event_landmarks(ev_ids)
	if state == null or state.owned_sites.is_empty():
		return
	var hq_id: int = _resolve_hint_landmark_id("hq")
	var lab_id: int = _resolve_hint_landmark_id("lab")
	var stagger_idx: int = 0
	for ev in events:
		var ev_d: Dictionary = ev as Dictionary if ev is Dictionary else {}
		var t: String = String(ev_d.get("type", ""))
		var delay_s: float = float(stagger_idx) * FLOATER_STAGGER_SEC
		if t == "store_sales":
			var amt: int = int(ev_d.get("amount", 0))
			var target_store_id: int = _resolve_primary_store_landmark_id(ev_d)
			_push_pooled_floater("+%s 门店回款" % ThemeFactory.fmt_money(amt), ThemeFactory.COL_GREEN_DARK, 2.2, target_store_id, delay_s)
			stagger_idx += 1
		elif t == "research_completed":
			_push_pooled_floater("自研上市 · %s" % String(ev_d.get("title", "")), ThemeFactory.COL_PRIMARY, 2.5, lab_id, delay_s)
			stagger_idx += 1
		elif t == "own_blockbuster":
			var bb_store_id: int = _resolve_primary_store_landmark_id(ev_d)
			_push_pooled_floater("★ 爆款大卖 · %s" % String(ev_d.get("title", "现象级爆款")), ThemeFactory.COL_GOLD, 3.0, bb_store_id, delay_s)
			stagger_idx += 1
		elif t == "own_roi_break_even":
			var roi_store_id: int = _resolve_primary_store_landmark_id(ev_d)
			_push_pooled_floater("✓ %s" % String(ev_d.get("title", "自研回本")), ThemeFactory.COL_GREEN_DARK, 2.5, roi_store_id, delay_s)
			stagger_idx += 1
		elif t == "milestone" or t == "annual_award":
			_push_pooled_floater("★ %s" % String(ev_d.get("title", "")), ThemeFactory.COL_PRIMARY, 2.7, hq_id, delay_s)
			stagger_idx += 1
		elif t == "fixed_expense":
			var amt2: int = int(ev_d.get("amount", 0))
			if amt2 < 0:
				_push_pooled_floater("%s 固定支出" % ThemeFactory.fmt_money(amt2), ThemeFactory.COL_RED_DARK, 1.9, hq_id, delay_s)
				stagger_idx += 1
	if _floater_overlay != null:
		_floater_overlay.queue_redraw()


func _process(delta: float) -> void:
	if _background_paused or not is_visible_in_tree() or _maquette == null:
		return
	if _modal_paused:
		if _modal_pause_countdown > 0:
			_modal_pause_countdown -= 1
		elif _sub_vp != null and _sub_vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_sub_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_flush_touch_motion()
	_anim_t += delta
	# PC 键盘 WASD / 方向键平移与 Q/E 旋转 3D 城市镜头（弹窗打开或输入框聚焦时禁用）
	# 走 InputMap 逻辑动作（city_pan_* / city_yaw_*），玩家可在设置中重映射
	if visible and keyboard_nav_enabled:
		var foc_c: Control = get_viewport().gui_get_focus_owner()
		if not (foc_c is LineEdit or foc_c is TextEdit):
			var r_in: float = Input.get_axis("city_pan_left", "city_pan_right")
			var f_in: float = Input.get_axis("city_pan_back", "city_pan_forward")
			var y_in: float = Input.get_axis("city_yaw_left", "city_yaw_right")
			if absf(r_in) > 0.0 or absf(f_in) > 0.0 or absf(y_in) > 0.0:
				_maquette.pan_keyboard(r_in, f_in, y_in, delta)
	var phase: float = get_day_phase()
	_maquette.step_simulation(delta, _anim_t, get_night_intensity_for_phase(phase), phase)
	if _labels_hint_left > 0.0:
		_labels_hint_left = maxf(0.0, _labels_hint_left - delta)
	if _map_labels_overlay != null:
		var want_labels: bool = _labels_should_draw()
		var idle: bool = not want_labels and not diorama_mode and not _maquette._idle_signs.is_empty()
		if idle != _idle_only:
			_idle_only = idle
			_labels_dirty = true
		want_labels = want_labels or idle
		if _map_labels_overlay.visible != want_labels:
			_map_labels_overlay.visible = want_labels
			if not want_labels:
				_label_hit_rects.clear()
				_label_draw_items.clear()
			_labels_dirty = true
		if want_labels:
			_sync_label_layout()
	if _fl_active_count > 0:
		for fi in range(FLOATER_POOL_CAP):
			if _fl_active[fi] == 0:
				continue
			var nxt_a: float = _fl_age[fi] + delta
			if nxt_a >= _fl_ttl[fi]:
				_fl_active[fi] = 0
				_fl_active_count -= 1
			else:
				_fl_age[fi] = nxt_a
		if _floater_overlay != null:
			_floater_overlay.queue_redraw()


static func system_clock_day_phase(dt: Dictionary = {}) -> float:
	# 将本地 24 小时系统时钟映射到 [0, 1) 昼夜相位：12:00 正午=0.00(白昼)、18:00 日落=0.25(黄昏)、00:00 子夜=0.50(夜景)、06:00 黎明=0.75(晨曦)
	var now: Dictionary = dt if not dt.is_empty() else Time.get_datetime_dict_from_system()
	var h_f: float = float(int(now.get("hour", 12))) + float(int(now.get("minute", 0))) / 60.0
	return fposmod((h_f - 12.0) / 24.0, 1.0)


func get_day_phase() -> float:
	if use_system_clock_sky and sky_mode == "auto":
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _cached_sys_phase_msec >= 2000:
			_cached_sys_phase_msec = now_ms
			_cached_sys_phase = system_clock_day_phase()
		return _cached_sys_phase
	return fposmod(_anim_t / GameFeelConfig.DAY_CYCLE_SEC, 1.0)


func get_night_intensity_for_phase(phase: float) -> float:
	if sky_mode == "day":
		return 0.0
	if sky_mode == "dusk":
		return 0.52
	if sky_mode == "night":
		return 1.0
	return 0.5 - 0.5 * cos(phase * TAU)


func get_night_intensity() -> float:
	return get_night_intensity_for_phase(get_day_phase())


# 双指旋转判定：只有「双指稳定同向转动」才带动镜头。
# 捏合缩放时手指角度的漂移方向是随机的（方向一翻转就重新累计），因此不会被误判成旋转；
# 一旦锁定（armed）就按 1:1 跟手旋转，方向被噪声打断时立刻解除锁定、重新累计。
func _update_touch_rotation(cur_ang: float, is_pinching: bool) -> void:
	if _maquette == null:
		return
	var dang: float = wrapf(cur_ang - _pinch_prev_angle, -PI, PI)
	if absf(dang) <= TOUCH_ROT_DEADZONE:
		return
	var sgn: float = 1.0 if dang > 0.0 else -1.0
	if sgn == _rot_dir:
		_rot_streak += 1
		_rot_accum += dang
	else:
		_rot_dir = sgn
		_rot_streak = 1
		_rot_accum = dang
	if _rot_armed:
		if _rot_streak < 2:
			# 同向性被打断（多为抖动）：立即解除锁定，不应用该反向抖动帧
			_rot_armed = false
			_rot_accum = 0.0
			return
		_maquette.orbit_by(-dang * TOUCH_ROT_GAIN, 0.0)
		return
	var need: float = TOUCH_ROT_ARM_ACCUM * (TOUCH_ROT_PINCH_FACTOR if is_pinching else 1.0)
	if _rot_streak >= TOUCH_ROT_ARM_STREAK and absf(_rot_accum) >= need:
		_rot_armed = true
		_rot_accum = 0.0
		_maquette.orbit_by(-dang * TOUCH_ROT_GAIN, 0.0)


func _activate_map_target(pos: Vector2) -> void:
	var hit_id := _pick_3d_landmark(pos)
	if hit_id == -1:
		return
	if _hover_tip != null:
		_hover_tip.visible = false
	if hit_id == -100:
		ad_banner_clicked.emit()
	elif hit_id >= 0:
		_selected_landmark_id = hit_id
		if _maquette != null:
			_maquette.set_selected_landmark(hit_id)
		_mark_labels_dirty()
		landmark_clicked.emit(hit_id)


# 同一帧可能收到多组两指事件。按完整的一对坐标计算，避免先动一指造成瞬时缩放。
func _flush_touch_motion() -> void:
	if not _touch_pending:
		return
	_touch_pending = false
	if _maquette == null:
		return
	if _single_touch_id >= 0:
		var pos: Vector2 = _touch_points[_single_touch_id]
		if pos != _pan_previous:
			_maquette.move_touch_camera(_local_to_subvp_pos(_pan_previous), _local_to_subvp_pos(pos), 1.0)
			_pan_previous = pos
			_mark_labels_dirty()
		return
	var a: Vector2 = _touch_points[_pinch_a]
	var b: Vector2 = _touch_points[_pinch_b]
	var dist := a.distance_to(b)
	var mid := (a + b) * 0.5
	var angle := (b - a).angle()
	# 两指靠拢或交叉时保留平移，重新建立缩放和旋转基准。
	var stable := minf(_pinch_prev_dist, dist) > 24.0 and absf(wrapf(angle - _pinch_prev_angle, -PI, PI)) < PI * 0.5
	var factor := 1.0
	if stable:
		if absf(dist - _pinch_prev_dist) >= 0.55:
			factor = clampf(_pinch_prev_dist / dist, 0.5, 2.0)
			_pinch_prev_dist = dist
	else:
		_pinch_prev_dist = dist
		_reset_touch_rotation()
	if mid != _pinch_prev_mid or factor != 1.0:
		_maquette.move_touch_camera(_local_to_subvp_pos(_pinch_prev_mid), _local_to_subvp_pos(mid), factor)
		_mark_labels_dirty()
	if stable:
		_update_touch_rotation(angle, absf(factor - 1.0) > 0.012)
	_pinch_prev_mid = mid
	_pinch_prev_angle = angle


func _handle_touch(st: InputEventScreenTouch) -> void:
	if st.canceled:
		if _touch_points.has(st.index):
			_reset_touch_state()
		return
	if st.pressed:
		if _touch_points.size() >= 2 or _touch_points.has(st.index):
			return
		_flush_touch_motion()
		_dragging = false
		_touch_points[st.index] = st.position
		if _touch_points.size() == 1:
			_single_touch_id = st.index
			_touch_origin = st.position
			_pan_previous = st.position
			_touch_moved = false
		else:
			_pinch_a = _single_touch_id
			_pinch_b = st.index
			_single_touch_id = -1
			_multi_touch_active = true
			var a: Vector2 = _touch_points[_pinch_a]
			_pinch_prev_dist = a.distance_to(st.position)
			_pinch_prev_mid = (a + st.position) * 0.5
			_pinch_prev_angle = (st.position - a).angle()
			_reset_touch_rotation()
		if _hover_tip != null:
			_hover_tip.visible = false
		return
	if not _touch_points.has(st.index):
		return
	# 抬指时先提交上一帧以来的移动，换指不跳回旧坐标。
	_flush_touch_motion()
	var is_tap := st.index == _single_touch_id and not _touch_moved and _touch_origin.distance_to(st.position) <= TOUCH_SLOP
	_touch_points.erase(st.index)
	if _touch_points.is_empty():
		_reset_touch_state()
	else:
		_multi_touch_active = false
		_single_touch_id = _pinch_b if st.index == _pinch_a else _pinch_a
		_pan_previous = _touch_points[_single_touch_id]
		_touch_moved = true
	if is_tap:
		_activate_map_target(st.position)


func _gui_input(event: InputEvent) -> void:
	# 地图独立处理原生触摸。普通按钮仍由 Godot 的触摸转鼠标机制处理。
	if event.device == -1 and (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if event is InputEventScreenTouch:
		accept_event()
		_handle_touch(event)
		return
	if event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		if not _touch_points.has(sd.index):
			return
		accept_event()
		_touch_points[sd.index] = sd.position
		if sd.index == _single_touch_id and not _touch_moved:
			if sd.position.distance_squared_to(_touch_origin) <= TOUCH_SLOP * TOUCH_SLOP:
				return
			_touch_moved = true
		_touch_pending = true
		return
	if not _touch_points.is_empty():
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if _maquette != null:
				_maquette.zoom_by(0.88)
				_mark_labels_dirty()
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if _maquette != null:
				_maquette.zoom_by(1.13)
				_mark_labels_dirty()
			accept_event()
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				_dragging = true
				_drag_button = mb.button_index
				_drag_moved = false
				_drag_start_pos = mb.position
				_last_mouse = mb.position
			else:
				if not _dragging or mb.button_index != _drag_button:
					return
				var was_click: bool = not _drag_moved and mb.button_index == MOUSE_BUTTON_LEFT
				_dragging = false
				if was_click:
					_activate_map_target(mb.position)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _dragging:
			var dv: Vector2 = mm.position - _last_mouse
			var drag_thresh: float = 5.0
			if not _drag_moved:
				if mm.position.distance_to(_drag_start_pos) <= drag_thresh:
					return
				_drag_moved = true
			if _maquette != null:
				if _drag_button == MOUSE_BUTTON_LEFT:
					_maquette.orbit_by(dv.x, dv.y)
				else:
					_maquette.pan_by(dv.x, dv.y)
			_last_mouse = mm.position
			if _hover_tip != null:
				_hover_tip.visible = false
			_mark_labels_dirty()
		elif not _mobile_rendering:
			var prev: int = _hovered_landmark_id
			var raw_hit: int = _pick_3d_landmark(mm.position)
			var is_ad_hit: bool = (raw_hit == -100)
			_hovered_landmark_id = -1 if is_ad_hit else raw_hit
			if _maquette != null:
				_maquette.set_hovered_landmark(_hovered_landmark_id)
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (is_ad_hit or _hovered_landmark_id >= 0) else Control.CURSOR_ARROW
			if is_ad_hit:
				_update_ad_hover_tip(mm.position)
			else:
				_update_hover_tip(_hovered_landmark_id, mm.position)
			if prev != _hovered_landmark_id:
				_mark_labels_dirty()
				landmark_hovered.emit(_hovered_landmark_id)


func _update_hover_tip(lid: int, pos: Vector2) -> void:
	if _hover_tip == null:
		return
	if lid < 0 or data == null or state == null or not data.landmarks_by_id.has(lid):
		_hover_tip.visible = false
		return
	var lm: Dictionary = data.landmarks_by_id[lid]
	var site: Dictionary = EstateSim.get_site_by_landmark(state, lid)
	var rv: Dictionary = RivalAiSim.get_rival_site(state, lid)
	var fl: int = int(lm.get("floors", 12))
	var rent_v: int = EstateSim.current_rent(lm, state.year)
	var buy_v := EstateSim.property_quote(state, lm, site)
	_hover_tip_title.text = String(lm.get("name", ""))
	if not EstateSim.is_landmark_open(lm, state.year):
		var oy_tip: int = int(lm.get("open_year", 1992))
		var r_tip_lock: PackedStringArray = PackedStringArray()
		for rk_tl in EstateSim.allowed_roles_for_landmark(lm):
			r_tip_lock.append(String(EstateSim.ROLE_LABELS.get(String(rk_tl), String(rk_tl))))
		_hover_tip_badge_lbl.text = "%d年开放" % oy_tip
		_hover_tip_meta.text = "规划：%s · 可建：%s" % [String(lm.get("zone_label", "储备地块")), "/".join(r_tip_lock)]
		_hover_tip_sub.text = "随年代渐进开发，预计 %d 年正式%s" % [oy_tip, "挂牌拍卖" if bool(lm.get("is_vacant_plot", false)) else "落成招商"]
	elif not site.is_empty():
		var mode_s: String = String(site.get("mode", ""))
		if mode_s == "constructing":
			var tot_b: int = maxi(1, int(site.get("build_months_total", 9)))
			var rem_b: int = int(site.get("build_months_left", 1))
			var tgt_lbl: String = String(EstateSim.ROLE_LABELS.get(String(site.get("target_role", "hq")), "自建大楼"))
			_hover_tip_badge_lbl.text = "在建中"
			_hover_tip_meta.text = "进度 %d/%d 月（剩 %d 月）· 目标：%s" % [maxi(0, tot_b - rem_b), tot_b, rem_b, tgt_lbl]
			_hover_tip_sub.text = "%s 自建工程 · 点击查看进度或赶工提速" % state.company_name
		elif mode_s == "land_only":
			_hover_tip_badge_lbl.text = "我方囤地"
			_hover_tip_meta.text = "自有净地 · 地价估值 %s · 免月租" % ThemeFactory.fmt_compact_money(buy_v)
			_hover_tip_sub.text = "%s 储备地块 · 点击开工自建大楼" % state.company_name
		else:
			var role_s: String = String(site.get("role", ""))
			var is_hq_s: bool = (role_s == "hq")
			var cap_sc: float = EstateSim.era_capacity_scale(state.year)
			var staff_c: int = int(site.get("staff_capacity", 16))
			_hover_tip_badge_lbl.text = "我方总部" if is_hq_s else ("我方 Lv.%d" % int(site.get("level", 1)))
			if role_s == "factory":
				var fac_c: int = EstateSim.site_factory_capacity(state, int(site.get("factory_capacity", 60)))
				_hover_tip_meta.text = "%dF · 容纳 %d 人 · 工厂产能 %d/月" % [fl, staff_c, fac_c]
			else:
				var st_c: int = int(round(float(site.get("store_capacity", 60)) * cap_sc))
				_hover_tip_meta.text = "%dF · 容纳 %d 人 · 货架吞吐 %d" % [fl, staff_c, st_c]
			var t_list: Array = site.get("tenants", []) as Array if mode_s == "owned" else []
			if not t_list.is_empty():
				var t_nms: PackedStringArray = PackedStringArray()
				for t_it in t_list:
					t_nms.append(String((t_it as Dictionary).get("name", "")))
				var r_bd: Dictionary = EstateSim.site_monthly_rental_breakdown(state, data, site)
				_hover_tip_sub.text = "入驻 NPC 租客：%s · 月收租 +%s" % ["、".join(t_nms), ThemeFactory.fmt_compact_money(int(r_bd["total"]))]
			elif not rv.is_empty():
				_hover_tip_sub.text = "%s 与【%s】同楼合租 · 点击扩建或买断清场" % [state.company_name, String(rv.get("rival_name", "友商"))]
			else:
				_hover_tip_sub.text = "%s 驻扎中 · 点击管理扩建或对外招租" % state.company_name if mode_s == "owned" else "%s 驻扎中 · 点击管理扩建或升级" % state.company_name
	elif not rv.is_empty():
		var rv_id_ht: int = int(rv.get("rival_id", -1))
		var is_nem_ht: bool = RivalAiSim.is_nemesis(state, rv_id_ht)
		var nem_arch_ht: String = ""
		if is_nem_ht:
			for rv_h in state.rivals:
				if int((rv_h as Dictionary).get("id", -1)) == rv_id_ht:
					nem_arch_ht = String(RivalAiSim.nemesis_archetype(rv_h as Dictionary).get("label", "宿敌"))
					break
		_hover_tip_badge_lbl.text = "★ 宿敌据点" if is_nem_ht else "同楼可租"
		_hover_tip_meta.text = "%dF · 余层月租 %s · 买断 %s" % [fl, ThemeFactory.fmt_money(rent_v), ThemeFactory.fmt_compact_money(buy_v)]
		_hover_tip_sub.text = ("核心宿敌【%s · %s】驻扎中 · 点击租入余层或买断清场" % [String(rv.get("rival_name", "宿敌")), nem_arch_ht]) if is_nem_ht else ("【%s】驻扎中 · 点击租入余层或买断清场" % String(rv.get("rival_name", "友商")))
	elif bool(lm.get("is_vacant_plot", false)):
		var r_tip_v: PackedStringArray = PackedStringArray()
		for rk_tv in EstateSim.allowed_roles_for_landmark(lm):
			r_tip_v.append(String(EstateSim.ROLE_LABELS.get(String(rk_tv), String(rk_tv))))
		_hover_tip_badge_lbl.text = "待拍空地"
		_hover_tip_meta.text = "拍地报价 %s · 可建：%s" % [ThemeFactory.fmt_compact_money(buy_v), "/".join(r_tip_v)]
		_hover_tip_sub.text = "%s · 点击进入土地竞拍与建楼规划" % String(lm.get("zone_label", "储备地块"))
	else:
		_hover_tip_badge_lbl.text = "开放招商"
		_hover_tip_meta.text = "%dF · 月租 %s · 买断 %s" % [fl, ThemeFactory.fmt_money(rent_v), ThemeFactory.fmt_compact_money(buy_v)]
		_hover_tip_sub.text = "%s · 左键点击查看入驻方案" % String(lm.get("zone_label", "商办地标"))
	_hover_tip.visible = true
	_hover_tip.reset_size()
	var tip_sz: Vector2 = _hover_tip.get_combined_minimum_size()
	var px: float = clampf(pos.x + 18.0, 14.0, maxf(14.0, size.x - maxf(276.0, tip_sz.x + 14.0)))
	var py: float = clampf(pos.y - 16.0, 74.0, maxf(74.0, size.y - maxf(96.0, tip_sz.y + 86.0)))
	_hover_tip.position = Vector2(px, py)


func _update_ad_hover_tip(pos: Vector2) -> void:
	if _hover_tip == null or state == null:
		return
	var ad_s: Dictionary = MarketSim.active_ad_summary(state)
	var has_ship_ad: bool = bool(ad_s.get("has_airship", false))
	var has_any_ad: bool = has_ship_ad or int(ad_s.get("company_ad_tier", 0)) > 0 or int(ad_s.get("active_count", 0)) > 0 or bool(ad_s.get("has_expo", false))
	if not has_any_ad:
		_hover_tip_title.text = "中关村城市巡航飞艇"
		_hover_tip_badge_lbl.text = "招商待租"
		_hover_tip_meta.text = "全城天际线广告位 · 投放即展红金拖尾横幅"
		_hover_tip_sub.text = "左键点击打开品牌广宣面板，自定义飞艇空中标语"
	else:
		var slogan: String = String(ad_s.get("company_ad_slogan", "")).strip_edges()
		var ad_txt: String = _maquette.get_airship_ad_text() if _maquette != null else ""
		if ad_txt.is_empty():
			ad_txt = slogan if not slogan.is_empty() else state.company_name
		var co_tier: int = int(ad_s.get("company_ad_tier", 0))
		var feat_nm: String = String(ad_s.get("featured_name", ""))
		var feat_lbl: String = String(ad_s.get("featured_tier_label", ""))
		var feat_pct: int = int(ad_s.get("featured_boost_pct", 0))
		var cost_m: int = int(ad_s.get("monthly_cost", 0))
		_hover_tip_title.text = ad_txt
		_hover_tip_badge_lbl.text = "飞艇广宣" if has_ship_ad else "全城大牌"
		# 口径同 _sync_airship_ad_visuals：公司级品牌广告看全线销量；只投了单品广宣/仅展销会时，
		# 横幅挂的是主推单品，提示也要跟着展示该品加成，不能落回“未投放 · +0%”
		if co_tier > 0:
			_hover_tip_meta.text = "%s · 全线销量 +%d%% · 月费 %s" % [String(ad_s.get("company_ad_name", "城市广宣")), int(ad_s.get("company_ad_sales_pct", 0)), ThemeFactory.fmt_compact_money(cost_m)]
		elif not feat_nm.is_empty():
			_hover_tip_meta.text = "【%s】%s · 该品销量 +%d%% · 月费 %s" % [feat_nm, feat_lbl, feat_pct, ThemeFactory.fmt_compact_money(cost_m)]
		else:
			_hover_tip_meta.text = "%s · 全线客流 +%d%% · 月费 %s" % [feat_lbl if not feat_lbl.is_empty() else "展销会", feat_pct, ThemeFactory.fmt_compact_money(cost_m)]
		_hover_tip_sub.text = "左键点击管理品牌飞艇档位或自定义空中标语"
	_hover_tip.visible = true
	_hover_tip.reset_size()
	var tip_sz2: Vector2 = _hover_tip.get_combined_minimum_size()
	var px: float = clampf(pos.x + 18.0, 14.0, maxf(14.0, size.x - maxf(276.0, tip_sz2.x + 14.0)))
	var py: float = clampf(pos.y - 16.0, 74.0, maxf(74.0, size.y - maxf(96.0, tip_sz2.y + 86.0)))
	_hover_tip.position = Vector2(px, py)
