class_name City3DMaquette
extends Node3D

# 悬浮 4x6 建筑模型沙盘（复刻千人小镇风格：中央镜面运河 + 4座跨河桥 + 喷泉广场 + 24高密度街区）
const SLAB_W: float = 372.0
const SLAB_D: float = 496.0
const SLAB_H: float = 16.0
const CANAL_HALF_W: float = 17.5
const LOT_W: float = 54.0
const LOT_D: float = 64.0

const LOT_XS: Array[float] = [-131.0, -61.0, 61.0, 131.0]
const LOT_ZS: Array[float] = [-200.0, -120.0, -40.0, 40.0, 120.0, 200.0]
const ROAD_XS: Array[float] = [-166.0, -96.0, 96.0, 166.0]
const ROAD_ZS: Array[float] = [-240.0, -160.0, -80.0, 0.0, 80.0, 160.0, 240.0]
const BRIDGE_ZS: Array[float] = [-160.0, -80.0, 80.0, 160.0]

# 22 座中关村地标 + 2 处公共地标（-2 科创广场, -3 校园运动场）映射到 24 个街区格（row * 4 + col）
# 开局 1984 东西两岸共 5 座独立造型实景卖场（东岸 id=0/6/7 + 西岸 id=18/19）与 4 块待拍空地（14/15/16/17）！
const LOT_TO_LANDMARK: Array[int] = [
	10, 4, 3, 15,      # Row 0 (Z=-200) 学院路科研带（id=15 学院路科研储备地 1984 开放）
	14, 1, 12, 9,      # Row 1 (Z=-120) 总部与创新核心（id=1 海淀创业小楼，西侧 id=14 海淀北路储备地 1984 开放）
	2, 5, 0, 7,        # Row 2 (Z=-40)  运河中轴（id=0 硅街电子城 + id=7 京华科技商厦 1984 双卖场）
	18, 8, 17, 6,      # Row 3 (Z=+40)  运河中轴南段（西岸 id=18 知春数码大世界 + 东岸 id=6 星火数码广场 + id=17 商业空地）
	19, -2, 11, 20,    # Row 4 (Z=+120) 西岸 id=19 白颐路数码大市场 + 中关村广场 + 凌云商业广场
	13, 16, 21, -3,    # Row 5 (Z=+200) 南区工业园（id=13 永丰制造园 + id=16 储备地）+ 未来城储备地 + 校园运动场
]

var data: DataLoader = null
var state: GameState = null

var camera: Camera3D = null
var _env: Environment = null
var _sky_mat: ShaderMaterial = null
var _sun: DirectionalLight3D = null
var _fill_light: DirectionalLight3D = null
var _night_lights: Array[OmniLight3D] = []
var _ferris_chaser_mat: ShaderMaterial = null
var _tower_lightshow_mat: ShaderMaterial = null
var _gold_lattice_upper_mat: ShaderMaterial = null
var _blue_lattice_mat: ShaderMaterial = null
var _lattice_shader: Shader = null
var _car_headlight_pool_mat: StandardMaterial3D = null
var _fountain_jet_mat: StandardMaterial3D = null

var _buildings_root: Node3D = null
var _batch_root: Node3D = null
var _vehicles_root: Node3D = null
var _peds_root: Node3D = null
var _fx_root: Node3D = null
var _veh_body_mm: MultiMesh = null
var _veh_bus_win_mm: MultiMesh = null
var _veh_cabin_mm: MultiMesh = null
var _veh_taxi_sign_mm: MultiMesh = null
var _veh_wheel_mm: MultiMesh = null
var _veh_hl_mm: MultiMesh = null
var _veh_tl_mm: MultiMesh = null
var _veh_pool_mm: MultiMesh = null
var _ped_shadow_mm: MultiMesh = null
var _ped_leg_l_mm: MultiMesh = null
var _ped_leg_r_mm: MultiMesh = null
var _ped_body_mm: MultiMesh = null
var _ped_arm_l_mm: MultiMesh = null
var _ped_arm_r_mm: MultiMesh = null
var _ped_head_mm: MultiMesh = null
var _ped_hair_mm: MultiMesh = null
var _ped_prop_mm: MultiMesh = null
var _bike_wheel_mm: MultiMesh = null
var _bike_frame_mm: MultiMesh = null
var _bike_bar_mm: MultiMesh = null
var _launch_ped_body_mm: MultiMesh = null
var _launch_ped_head_mm: MultiMesh = null
var _launch_ped_hair_mm: MultiMesh = null
var _launch_ped_leg_l_mm: MultiMesh = null
var _launch_ped_leg_r_mm: MultiMesh = null
var _launch_ped_arm_l_mm: MultiMesh = null
var _launch_ped_arm_r_mm: MultiMesh = null
var _launch_ped_body_mmi: MultiMeshInstance3D = null
var _launch_ped_head_mmi: MultiMeshInstance3D = null
var _launch_ped_extra_mmis: Array[MultiMeshInstance3D] = []
var _launch_spotlights: Array[Node3D] = []
var _launch_balloons: Array[Node3D] = []
var _launch_summary: Dictionary = {}
var _launch_mall_centers: Array[Vector3] = []
var _highlight_ring: MeshInstance3D = null
var _hover_ring: MeshInstance3D = null
var _water_mat: ShaderMaterial = null
var _airship: Node3D = null
var _airship_banner_node: Node3D = null
var _airship_hull_lbl_l: Label3D = null
var _airship_hull_lbl_r: Label3D = null
var _airship_banner_lbl_l: Label3D = null
var _airship_banner_lbl_r: Label3D = null
var _airship_sky_lbl: Label3D = null
var _airship_ad_text: String = ""
var _ferris_rotor: Node3D = null
var _starfield_mi: MultiMeshInstance3D = null
var _fountain_jets: Array[MeshInstance3D] = []
var _fountain_light: OmniLight3D = null
var _waterfall_mat: ShaderMaterial = null

# 共享程序化建筑材质（1:1 对齐千人小镇暖石/赭褐/古铜金/深钴蓝建筑色板）
var _mat_glass_tower: StandardMaterial3D = null
var _mat_bronze_tower: StandardMaterial3D = null
var _mat_stone_tower: StandardMaterial3D = null
var _mat_mall_brick: StandardMaterial3D = null
var _mat_mall_roof: StandardMaterial3D = null
var _mat_housing_wall: StandardMaterial3D = null
var _mat_housing_plaster: StandardMaterial3D = null
var _mat_housing_plaster_warm: StandardMaterial3D = null
var _mat_civic_cream: StandardMaterial3D = null
var _mat_civic_roof_sage: StandardMaterial3D = null
var _mat_factory_wall: StandardMaterial3D = null
var _mat_concrete: StandardMaterial3D = null
var _mat_roof_slate: StandardMaterial3D = null
var _mat_roof_warm: StandardMaterial3D = null
var _mat_asphalt: StandardMaterial3D = null
var _mat_road_mark: StandardMaterial3D = null
var _mat_foliage_b: StandardMaterial3D = null
var _mat_trunk: StandardMaterial3D = null
var _mat_led_gold: StandardMaterial3D = null
var _mat_canal_rim: StandardMaterial3D = null
var _mat_lamp_bulb: StandardMaterial3D = null
var _mat_red_flag: StandardMaterial3D = null
var _mat_car_headlight: StandardMaterial3D = null
var _mat_car_taillight: StandardMaterial3D = null
var _mat_hq_gold: StandardMaterial3D = null
var _mat_rival_red: StandardMaterial3D = null
var _mat_track_terra: StandardMaterial3D = null
var _mat_pitch_green: StandardMaterial3D = null
var _mat_ghost_clay: StandardMaterial3D = null
var _mat_trim_light: StandardMaterial3D = null
var _mat_trim_bronze: StandardMaterial3D = null
var _mat_trim_blue: StandardMaterial3D = null
var _mat_skylight_glass: StandardMaterial3D = null
var _mat_lobby_glow: StandardMaterial3D = null
var _mat_sign_panel: StandardMaterial3D = null
var _mat_helipad_deck: StandardMaterial3D = null
var _mat_hedge: StandardMaterial3D = null
var _mat_solar: StandardMaterial3D = null
var _mat_beacon_red: StandardMaterial3D = null
var _mat_mall_screen: StandardMaterial3D = null
var _mat_ad_campaign_board: StandardMaterial3D = null
var _ad_summary: Dictionary = {}
var _mat_lamp_pool: StandardMaterial3D = null
var _mat_mint_glow: StandardMaterial3D = null
var _mat_string_bulb: StandardMaterial3D = null
var _mat_star: StandardMaterial3D = null
var _mat_dark_iron: StandardMaterial3D = null
var _mat_metal_bright: StandardMaterial3D = null
var _mat_timber: StandardMaterial3D = null
var _mat_window_reveal: StandardMaterial3D = null
var _mat_window_glass_tint: StandardMaterial3D = null
var _mat_win_lit_warm: StandardMaterial3D = null
var _mat_mint_stone: StandardMaterial3D = null
var _mat_safety_yellow: StandardMaterial3D = null
var _mat_vacant_earth: StandardMaterial3D = null
var _mat_hoarding_emerald: StandardMaterial3D = null
var _mat_awning_mats: Array[StandardMaterial3D] = []
var _unit_box_mesh: BoxMesh = null
var _unit_cyl_mesh: CylinderMesh = null
var _unit_sphere_mesh: SphereMesh = null

# 细部合批（MultiMesh）、真 3D 窗体材质、接触暗影与动态阴影贴合
var _batch: Dictionary = {}
var _batch_active: bool = false
var _batch_scope: Node3D = null
var _batch_target: Node3D = null
var _batch_ghost: bool = false
var _ao_shader: Shader = null
var _sky_shader: Shader = null
var _water_shader: Shader = null
var _waterfall_shader: Shader = null
var _lit_shader: Shader = null
var _ferris_shader: Shader = null
var _ao_mat: ShaderMaterial = null
var _ao_soft_mat: ShaderMaterial = null
var _ao_plane: PlaneMesh = null
var _bm_glass: StandardMaterial3D = null
var _bm_lit: ShaderMaterial = null
var _canopy_mesh: ArrayMesh = null
var _mat_foliage_vc: StandardMaterial3D = null
var _shadow_fit_far: float = -1.0
var _mat_poster: StandardMaterial3D = null

# 相机轨道状态（支持平滑阻尼与预设镜头）
var cam_target: Vector3 = Vector3(0.0, 20.0, -14.0)
var cam_yaw: float = -0.60
var cam_pitch: float = 0.48
var cam_dist: float = 418.0
var _goal_target: Vector3 = Vector3(0.0, 20.0, -14.0)
var _goal_yaw: float = -0.60
var _goal_pitch: float = 0.48
var _goal_dist: float = 418.0

# 地标 3D 命中盒（landmark_id -> {aabb: AABB, center: Vector3, lot: int, open: bool}）
var _landmark_boxes: Dictionary = {}
var _landmark_to_lot: Dictionary = {}
var _map_label_anchors: Array[Dictionary] = []
var _static_label_anchors: Array[Dictionary] = []
var _current_lot_meta: Dictionary = {}
var _selected_id: int = -1
var _hovered_id: int = -1
var _active_filter: String = "all"
var _last_build_sig: String = ""
var _last_night_val: float = -1.0
var _anim_t: float = 0.0

var _vehicles: Array[Dictionary] = []
var _peds: Array[Dictionary] = []
var _street_peds: Array[Dictionary] = []
var _seated_peds: Array[Dictionary] = []
var _cyclists: Array[Dictionary] = []
var _launch_peds: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 19840818
	for i in range(LOT_TO_LANDMARK.size()):
		var lid: int = LOT_TO_LANDMARK[i]
		if lid >= 0:
			_landmark_to_lot[lid] = i
	_init_materials()
	_setup_environment_and_camera()
	_build_static_island_and_canal()
	_buildings_root = Node3D.new()
	_buildings_root.name = "BuildingsRoot"
	add_child(_buildings_root)
	_batch_root = Node3D.new()
	_batch_root.name = "BatchRoot"
	add_child(_batch_root)
	_vehicles_root = Node3D.new()
	_vehicles_root.name = "VehiclesRoot"
	add_child(_vehicles_root)
	_peds_root = Node3D.new()
	_peds_root.name = "PedsRoot"
	add_child(_peds_root)
	_fx_root = Node3D.new()
	_fx_root.name = "FxRoot"
	add_child(_fx_root)
	_build_selection_rings()
	_build_vehicles_and_pedestrians()
	_build_airship()
	_apply_camera_immediate()
	apply_atmosphere(0.0, 0.0)


func _exit_tree() -> void:
	# Godot 4.3 dummy 渲染器在无头释放非空 PrimitiveMesh 时会误报 mesh_get_surface_count 空指针；退出前先解绑网格引用
	if DisplayServer.get_name() == "headless":
		_detach_meshes_recursive(self)


static func _detach_meshes_recursive(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).mesh = null
	elif n is MultiMeshInstance3D:
		(n as MultiMeshInstance3D).multimesh = null
	for ch in n.get_children():
		_detach_meshes_recursive(ch)


func get_inline_shaders() -> Dictionary:
	return {
		"sky": _sky_shader,
		"water": _water_shader,
		"waterfall": _waterfall_shader,
		"window_lit": _lit_shader,
		"lattice": _lattice_shader,
		"ferris_chaser": _ferris_shader,
		"contact_ao": _ao_shader,
	}


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	_active_filter = "all"
	set_selected_landmark(-1)
	set_hovered_landmark(-1)
	_last_build_sig = ""
	rebuild_buildings_if_needed(true)


func set_selected_landmark(lm_id: int) -> void:
	_selected_id = lm_id
	_update_ring_transform(_highlight_ring, _selected_id, 0.35)


func set_hovered_landmark(lm_id: int) -> void:
	if _hovered_id == lm_id:
		return
	_hovered_id = lm_id
	_update_ring_transform(_hover_ring, _hovered_id, 0.28)


func set_filter(fkey: String) -> void:
	if _active_filter == fkey:
		return
	_active_filter = fkey
	rebuild_buildings_if_needed(true)


func set_graphics_quality(tier: String) -> void:
	var is_low: bool = (tier == "low")
	if _sun != null:
		_sun.shadow_enabled = not is_low
		if tier == "medium":
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		elif not is_low:
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	if _env != null:
		_env.glow_enabled = not is_low
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("u_clouds_enabled", 0.0 if is_low else 1.0)
	_shadow_fit_far = -1.0
	_update_shadow_fit()


func get_landmark_lot_center(lm_id: int) -> Vector3:
	if _landmark_boxes.has(lm_id):
		return (_landmark_boxes[lm_id] as Dictionary)["center"]
	if _landmark_to_lot.has(lm_id):
		return _lot_center(int(_landmark_to_lot[lm_id]))
	return Vector3.ZERO


func set_camera_preset(preset: String, smooth: bool = true) -> void:
	match preset:
		"top":
			_goal_target = Vector3(0.0, 4.0, 0.0)
			_goal_yaw = -0.05
			_goal_pitch = 1.22
			_goal_dist = 445.0
		"low":
			_goal_target = Vector3(0.0, 22.0, -30.0)
			_goal_yaw = -0.18
			_goal_pitch = 0.26
			_goal_dist = 248.0
		"street":
			# 千人小镇式无遮挡低角度河岸街景：沿中央运河走廊直望跨河桥串灯、步道行人、单车架与两岸天际线
			_goal_target = Vector3(0.0, 5.0, -96.0)
			_goal_yaw = -0.14
			_goal_pitch = 0.30
			_goal_dist = 90.0
		_:
			_goal_target = Vector3(0.0, 18.0, -8.0)
			_goal_yaw = -0.60
			_goal_pitch = 0.48
			_goal_dist = 418.0
	if not smooth:
		_snap_camera_to_goal()


func focus_story_lens(lens_key: String, smooth: bool = true) -> void:
	match lens_key:
		"hq":
			var hq_id: int = 1
			if state != null:
				for s in state.owned_sites:
					if String(s.get("role", "")) == "hq":
						hq_id = int(s.get("landmark_id", 1))
						break
			focus_landmark(hq_id, smooth, 175.0)
		"mall":
			focus_landmark(0, smooth, 185.0)
		"canal":
			_goal_target = Vector3(0.0, 14.0, -18.0)
			_goal_yaw = -0.16
			_goal_pitch = 0.34
			_goal_dist = 235.0
			if not smooth:
				_snap_camera_to_goal()
		"campus":
			focus_landmark(3, smooth, 210.0)
		"factory":
			focus_landmark(2, smooth, 200.0)
		_:
			set_camera_preset("overview", smooth)


func focus_landmark(lm_id: int, smooth: bool = true, dist: float = 195.0, drawer_offset: bool = false) -> void:
	var c: Vector3 = get_landmark_lot_center(lm_id)
	var tgt: Vector3 = Vector3(c.x, maxf(10.0, c.y * 0.5), c.z)
	if drawer_offset:
		# 右侧详情抽屉占右 32% 宽度，把镜头焦点微向右移，让选中建筑正好居中于左侧开阔区
		var right_v: Vector3 = Vector3(cos(_goal_yaw), 0.0, -sin(_goal_yaw))
		tgt += right_v * 34.0
	_goal_target = tgt
	_goal_pitch = 0.50
	_goal_dist = clampf(dist, 85.0, 480.0)
	if not smooth:
		_snap_camera_to_goal()


func pan_keyboard(right_input: float, fwd_input: float, yaw_input: float, delta: float) -> void:
	if absf(yaw_input) > 0.001:
		_goal_yaw += yaw_input * 1.35 * delta
	if absf(right_input) > 0.001 or absf(fwd_input) > 0.001:
		var spd: float = clampf(cam_dist * 0.42, 85.0, 220.0) * delta
		var fwd: Vector3 = Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
		var right: Vector3 = Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
		_goal_target += (right * right_input + fwd * fwd_input) * spd
		_goal_target.x = clampf(_goal_target.x, -170.0, 170.0)
		_goal_target.z = clampf(_goal_target.z, -230.0, 230.0)


func orbit_by(dx: float, dy: float) -> void:
	_goal_yaw -= dx * 0.0062
	_goal_pitch = clampf(_goal_pitch + dy * 0.0052, 0.20, 1.32)
	cam_yaw = _goal_yaw
	cam_pitch = _goal_pitch
	_apply_camera_immediate()


func pan_by(dx: float, dy: float) -> void:
	var fwd: Vector3 = Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var right: Vector3 = Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	var scale: float = cam_dist * 0.00145
	_goal_target += (-right * dx + fwd * dy) * scale
	_goal_target.x = clampf(_goal_target.x, -170.0, 170.0)
	_goal_target.z = clampf(_goal_target.z, -230.0, 230.0)
	cam_target = _goal_target
	_apply_camera_immediate()


func zoom_by(factor: float) -> void:
	_goal_dist = clampf(_goal_dist * factor, 72.0, 560.0)


func step_simulation(delta: float, anim_time: float, night_intensity: float, day_phase: float) -> void:
	_anim_t = anim_time
	# 平滑轨道相机阻尼（静默收敛后跳过每帧 look_at 重算，供 2D 铭牌脏检查零重绘）
	if cam_target.distance_squared_to(_goal_target) > 0.0004 or absf(cam_yaw - _goal_yaw) > 0.0002 or absf(cam_pitch - _goal_pitch) > 0.0002 or absf(cam_dist - _goal_dist) > 0.01:
		var k: float = 1.0 - exp(-minf(delta, 0.05) * 9.5)
		cam_target = cam_target.lerp(_goal_target, k)
		cam_yaw = lerpf(cam_yaw, _goal_yaw, k)
		cam_pitch = lerpf(cam_pitch, _goal_pitch, k)
		cam_dist = lerpf(cam_dist, _goal_dist, k)
		if cam_target.distance_squared_to(_goal_target) <= 0.0004:
			cam_target = _goal_target
		if absf(cam_yaw - _goal_yaw) <= 0.0002:
			cam_yaw = _goal_yaw
		if absf(cam_pitch - _goal_pitch) <= 0.0002:
			cam_pitch = _goal_pitch
		if absf(cam_dist - _goal_dist) <= 0.01:
			cam_dist = _goal_dist
		_apply_camera_immediate()

	apply_atmosphere(night_intensity, day_phase)
	_step_vehicles(delta)
	_step_pedestrians(delta)
	_step_launch_crowd_and_fx(delta, anim_time)
	_step_fountain_and_airship(anim_time, night_intensity)
	var pulse_s: float = 1.0 + 0.018 * sin(anim_time * 4.2)
	if _highlight_ring != null and _highlight_ring.visible:
		_highlight_ring.scale = Vector3(pulse_s, 1.0, pulse_s)
	if _hover_ring != null and _hover_ring.visible:
		_hover_ring.scale = Vector3(1.0 + 0.012 * sin(anim_time * 5.6), 1.0, 1.0 + 0.012 * sin(anim_time * 5.6))


func pick_landmark_at(local_pos: Vector2) -> int:
	if camera == null:
		return -1
	var ro: Vector3 = camera.project_ray_origin(local_pos)
	var rd: Vector3 = camera.project_ray_normal(local_pos)
	var best_id: int = -1
	var best_t: float = 1e12
	for lid_v in _landmark_boxes.keys():
		var lid: int = int(lid_v)
		var info: Dictionary = _landmark_boxes[lid]
		if not bool(info.get("open", false)):
			continue
		var aabb: AABB = info["aabb"]
		if aabb.has_point(ro):
			continue
		var hit: Variant = aabb.intersects_ray(ro, rd)
		if hit != null:
			var t: float = ro.distance_to(hit as Vector3)
			if t < best_t:
				best_t = t
				best_id = lid
	return best_id


func project_landmark_screen_pos(lm_id: int) -> Vector2:
	if camera == null or not _landmark_boxes.has(lm_id):
		return Vector2(-999.0, -999.0)
	var info: Dictionary = _landmark_boxes[lm_id]
	var aabb: AABB = info["aabb"]
	var pt: Vector3 = aabb.position + aabb.size * Vector3(0.5, 0.45, 0.5)
	if camera.is_position_behind(pt):
		return Vector2(-999.0, -999.0)
	return camera.unproject_position(pt)


func project_world_pos(world_pt: Vector3) -> Vector2:
	if camera == null or camera.is_position_behind(world_pt):
		return Vector2(-9999.0, -9999.0)
	return camera.unproject_position(world_pt)


func get_map_label_anchors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(_map_label_anchors)
	out.append_array(_static_label_anchors)
	return out


func _create_hd_texture(img: Image, gen_mipmaps: bool = true) -> ImageTexture:
	if gen_mipmaps and not img.has_mipmaps():
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _snap_camera_to_goal() -> void:
	cam_target = _goal_target
	cam_yaw = _goal_yaw
	cam_pitch = _goal_pitch
	cam_dist = _goal_dist
	_apply_camera_immediate()


func _apply_camera_immediate() -> void:
	if camera == null:
		return
	var cp: float = cos(cam_pitch)
	var sp: float = sin(cam_pitch)
	var sy: float = sin(cam_yaw)
	var cy: float = cos(cam_yaw)
	var offset: Vector3 = Vector3(sy * cp, sp, cy * cp) * cam_dist
	camera.look_at_from_position(cam_target + offset, cam_target, Vector3.UP)
	_update_shadow_fit()


func _lot_center(lot_idx: int) -> Vector3:
	var col: int = lot_idx % 4
	var row: int = lot_idx / 4
	return Vector3(LOT_XS[col], 0.0, LOT_ZS[row])


# ==============================================================================
# 程序化建筑纹理与共享材质（1:1 复刻千人小镇：深钴蓝塔 / 古铜金塔 / 暖石退台楼 / 赭褐金边商场）
# ==============================================================================
func _init_materials() -> void:
	# 1. 深钴蓝反射玻璃幕墙塔楼（干净高反光深蓝幕墙，无白粉发灰、无高频摩尔噪点）
	var glass_pair: Array = _make_curtain_wall_textures(Color("#1A3F68"), Color("#6898C4"), Color("#132E4D"), Color("#B8E4FF"), Color("#FFE0A8"), 10, 10, 11, 0.13, 0.34, 0.12)
	_mat_glass_tower = StandardMaterial3D.new()
	_mat_glass_tower.albedo_texture = glass_pair[0]
	_mat_glass_tower.roughness = 1.0
	_mat_glass_tower.roughness_texture = glass_pair[3]
	_mat_glass_tower.metallic = 0.48
	_mat_glass_tower.normal_enabled = true
	_mat_glass_tower.normal_texture = glass_pair[2]
	_mat_glass_tower.normal_scale = 0.35
	_mat_glass_tower.clearcoat_enabled = true
	_mat_glass_tower.clearcoat = 0.50
	_mat_glass_tower.clearcoat_roughness = 0.12
	_mat_glass_tower.emission_enabled = true
	_mat_glass_tower.emission_operator = StandardMaterial3D.EMISSION_OP_MULTIPLY
	_mat_glass_tower.emission_texture = glass_pair[1]
	_mat_glass_tower.emission = Color("#C8E8FF")
	_mat_glass_tower.emission_energy_multiplier = 0.0
	_mat_glass_tower.uv1_triplanar = true
	_mat_glass_tower.uv1_scale = Vector3(0.044, 0.044, 0.044)
	_mat_glass_tower.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	# 2. 古铜砂金竖脊写字楼（缎面金属古铜框架 + 深烟熏暖棕玻璃，白昼细腻拉丝、入夜无缝衔接织网金肋）
	var bronze_pair: Array = _make_curtain_wall_textures(Color("#9A7142"), Color("#BE9662"), Color("#291F16"), Color("#FFE0A2"), Color("#FFD080"), 12, 10, 19, 0.15, 0.36, 0.10)
	_mat_bronze_tower = StandardMaterial3D.new()
	_mat_bronze_tower.albedo_texture = bronze_pair[0]
	_mat_bronze_tower.roughness = 1.0
	_mat_bronze_tower.roughness_texture = bronze_pair[3]
	_mat_bronze_tower.metallic = 0.52
	_mat_bronze_tower.normal_enabled = true
	_mat_bronze_tower.normal_texture = bronze_pair[2]
	_mat_bronze_tower.normal_scale = 0.38
	_mat_bronze_tower.clearcoat_enabled = true
	_mat_bronze_tower.clearcoat = 0.34
	_mat_bronze_tower.clearcoat_roughness = 0.18
	_mat_bronze_tower.emission_enabled = true
	_mat_bronze_tower.emission_operator = StandardMaterial3D.EMISSION_OP_MULTIPLY
	_mat_bronze_tower.emission_texture = bronze_pair[1]
	_mat_bronze_tower.emission = Color("#FFE0A0")
	_mat_bronze_tower.emission_energy_multiplier = 0.0
	_mat_bronze_tower.uv1_triplanar = true
	_mat_bronze_tower.uv1_scale = Vector3(0.044, 0.044, 0.044)
	_mat_bronze_tower.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	# 3. 暖石灰干挂石材办公楼（纯石材错缝墙面；窗户改由 _add_facade_windows 生成真 3D 凹窗）
	_mat_stone_tower = _make_pbr_mat(Color("#B6AB98"), _make_surface_pbr_textures(Color("#B6AB98"), 0.05, 0.012, 29, "stone"), 0.86, 0.03, 0.34, 0.088)

	# 4. 赭褐红砖旗舰商业综合体（错缝面砖 + 浅色灰缝；窗户为真 3D 凹窗）
	_mat_mall_brick = _make_pbr_mat(Color("#8A5646"), _make_surface_pbr_textures(Color("#8A5646"), 0.05, 0.010, 47, "brick"), 0.88, 0.02, 0.42, 0.11)
	_mat_mall_roof = _make_simple_mat(Color("#4E2E24"), 0.80, 0.04)

	# 5. 社区退台与公建哑光暖石灰抹灰（严控 sRGB 0.68-0.75，彻底根治白昼高光冲白，保留高清石板拼缝与石膏微粒质感）
	var plaster_pbr: Array = _make_surface_pbr_textures(Color("#BAB3A7"), 0.05, 0.012, 701, "plaster")
	var plaster_warm_pbr: Array = _make_surface_pbr_textures(Color("#BFAF9B"), 0.05, 0.012, 709, "plaster")
	var civic_pbr: Array = _make_surface_pbr_textures(Color("#C2B8A6"), 0.04, 0.010, 719, "plaster")
	_mat_housing_plaster = _make_pbr_mat(Color("#BAB3A7"), plaster_pbr, 0.90, 0.02, 0.16, 0.065)
	_mat_housing_plaster_warm = _make_pbr_mat(Color("#BFAF9B"), plaster_warm_pbr, 0.90, 0.02, 0.16, 0.065)
	_mat_civic_cream = _make_pbr_mat(Color("#C2B8A6"), civic_pbr, 0.88, 0.02, 0.15, 0.065)
	_mat_civic_roof_sage = _make_simple_mat(Color("#5E6F68"), 0.86, 0.04)
	_mat_housing_wall = _mat_housing_plaster

	# 6. 精密制造车间压型钢板（竖向波纹肋；高侧采光窗为真 3D）
	_mat_factory_wall = _make_pbr_mat(Color("#B4AEA4"), _make_surface_pbr_textures(Color("#B4AEA4"), 0.04, 0.008, 91, "ribbed"), 0.62, 0.22, 0.46, 0.10)
	# 夜间墙面微弱暖色泛光（由 apply_atmosphere 按夜色调节），避免砖石立面入夜死黑
	for wall_m in [_mat_stone_tower, _mat_mall_brick, _mat_factory_wall]:
		(wall_m as StandardMaterial3D).emission_enabled = true
		(wall_m as StandardMaterial3D).emission_energy_multiplier = 0.0
	_mat_stone_tower.emission = Color("#3C342C")
	_mat_mall_brick.emission = Color("#5A3A2C")
	_mat_factory_wall.emission = Color("#363636")

	# 高清程序化建筑铺装与矿物表面纹理（石板拼缝人行道 / 细粒沥青路面 / 修剪条纹球场草坪 / 屋面油毡分缝 / 建筑抹灰，全带 Mipmap 与 16x 各向异性）
	var concrete_pbr: Array = _make_surface_pbr_textures(Color("#ACA59A"), 0.07, 0.020, 101, "paving")
	var asphalt_pbr: Array = _make_surface_pbr_textures(Color("#4A545B"), 0.12, 0.035, 202, "asphalt")
	var turf_pbr: Array = _make_surface_pbr_textures(Color("#526C44"), 0.14, 0.012, 303, "turf")
	var mint_pbr: Array = _make_surface_pbr_textures(Color("#8AB49E"), 0.05, 0.012, 404, "plaster")
	var roof_pbr: Array = _make_surface_pbr_textures(Color("#5B5E60"), 0.09, 0.025, 505, "roof")
	var earth_pbr: Array = _make_surface_pbr_textures(Color("#B29E80"), 0.12, 0.028, 606, "earth")

	_mat_concrete = _make_pbr_mat(Color("#ACA59A"), concrete_pbr, 0.90, 0.0, 0.22, 0.062)
	_mat_mint_stone = _make_pbr_mat(Color("#8AB49E"), mint_pbr, 0.86, 0.03, 0.14, 0.065)
	_mat_roof_slate = _make_pbr_mat(Color("#5B5E60"), roof_pbr, 0.86, 0.04, 0.20, 0.09)
	_mat_vacant_earth = _make_pbr_mat(Color("#B29E80"), earth_pbr, 0.94, 0.0, 0.24, 0.09)
	_mat_hoarding_emerald = _make_simple_mat(Color("#23493B"), 0.70, 0.08)
	_mat_roof_warm = _make_simple_mat(Color("#6E4B3E"), 0.84, 0.02)
	_mat_asphalt = _make_pbr_mat(Color("#4A545B"), asphalt_pbr, 0.88, 0.02, 0.28, 0.07)
	_mat_road_mark = _make_simple_mat(Color("#C8CCCE"), 0.84, 0.0)
	_mat_foliage_b = _make_simple_mat(Color("#406837"), 0.95, 0.0)
	_mat_trunk = _make_simple_mat(Color("#4F3B2C"), 0.92, 0.0)
	_mat_red_flag = _make_simple_mat(Color("#BF3B30"), 0.68, 0.0)
	_mat_hq_gold = _make_simple_mat(Color("#B88838"), 0.36, 0.50)
	_mat_hq_gold.emission_enabled = true
	_mat_hq_gold.emission = Color("#D8A852")
	_mat_hq_gold.emission_energy_multiplier = 0.0
	_mat_rival_red = _make_simple_mat(Color("#8F382E"), 0.54, 0.10)
	_mat_track_terra = _make_simple_mat(Color("#8E4B3A"), 0.88, 0.0)
	_mat_pitch_green = _make_pbr_mat(Color("#526C44"), turf_pbr, 0.94, 0.0, 0.20, 0.05)
	_mat_ghost_clay = _make_simple_mat(Color("#B8B3AA"), 0.94, 0.0)

	# 香槟金建筑细檐灯带（白昼缎面香槟金，入夜柔亮不冲白）
	_mat_led_gold = _make_simple_mat(Color("#C6A46E"), 0.34, 0.42)
	_mat_led_gold.emission_enabled = true
	_mat_led_gold.emission = Color("#F2C87E")
	_mat_led_gold.emission_energy_multiplier = 0.0

	# 冰蓝塔冠微光饰条
	_mat_canal_rim = _make_simple_mat(Color("#5E92B6"), 0.28, 0.22)
	_mat_canal_rim.emission_enabled = true
	_mat_canal_rim.emission = Color("#74BCE6")
	_mat_canal_rim.emission_energy_multiplier = 0.0

	_mat_lamp_bulb = _make_simple_mat(Color("#FFEEC2"), 0.30, 0.0)
	_mat_lamp_bulb.emission_enabled = true
	_mat_lamp_bulb.emission = Color("#FFD07A")
	_mat_lamp_bulb.emission_energy_multiplier = 0.0

	_mat_car_headlight = _make_simple_mat(Color("#FFF2D0"), 0.20, 0.0)
	_mat_car_headlight.emission_enabled = true
	_mat_car_headlight.emission = Color("#FFEAA4")
	_mat_car_headlight.emission_energy_multiplier = 0.0

	_mat_car_taillight = _make_simple_mat(Color("#D9423A"), 0.25, 0.0)
	_mat_car_taillight.emission_enabled = true
	_mat_car_taillight.emission = Color("#F44C40")
	_mat_car_taillight.emission_energy_multiplier = 0.0

	# 建筑细部共享材质（日景中明度暖石/拉丝古铜金属/深蓝灰光伏，杜绝纯白过曝与哑光泥塑感）
	_mat_trim_light = _make_simple_mat(Color("#B8B1A4"), 0.72, 0.06)
	_mat_trim_bronze = _make_simple_mat(Color("#B2874E"), 0.26, 0.72)
	_mat_trim_blue = _make_simple_mat(Color("#7AA2C6"), 0.28, 0.56)
	_mat_skylight_glass = _make_simple_mat(Color("#1F3340"), 0.14, 0.38)
	_mat_skylight_glass.clearcoat_enabled = true
	_mat_skylight_glass.clearcoat = 0.45
	_mat_skylight_glass.clearcoat_roughness = 0.12
	_mat_skylight_glass.emission_enabled = true
	_mat_skylight_glass.emission = Color("#E4B26A")
	_mat_skylight_glass.emission_energy_multiplier = 0.0
	_mat_lobby_glow = _make_simple_mat(Color("#2A3840"), 0.18, 0.22)
	_mat_lobby_glow.emission_enabled = true
	_mat_lobby_glow.emission = Color("#FFCC7E")
	_mat_lobby_glow.emission_energy_multiplier = 0.0
	_mat_sign_panel = _make_simple_mat(Color("#C2BAA8"), 0.62, 0.04)
	_mat_sign_panel.emission_enabled = true
	_mat_sign_panel.emission = Color("#EED8B0")
	_mat_sign_panel.emission_energy_multiplier = 0.0
	_mat_helipad_deck = _make_simple_mat(Color("#3C4248"), 0.88, 0.04)
	_mat_hedge = _make_simple_mat(Color("#35522F"), 0.95, 0.0)
	_mat_solar = _make_simple_mat(Color("#23323E"), 0.26, 0.38)
	_mat_solar.clearcoat_enabled = true
	_mat_solar.clearcoat = 0.36
	_mat_solar.clearcoat_roughness = 0.18
	_mat_beacon_red = _make_simple_mat(Color("#DC3B30"), 0.25, 0.0)
	_mat_beacon_red.emission_enabled = true
	_mat_beacon_red.emission = Color("#FF4E40")
	_mat_beacon_red.emission_energy_multiplier = 0.0

	# 精修特效材质：无光照防冲白宝蓝商场大屏 / 织网香槟金塔与冰蓝塔夜景幕墙 / 柔和路灯光晕 / 摩天轮细圈
	_mat_mall_screen = _make_mall_screen_material()
	_tower_lightshow_mat = _make_lattice_shader_material(Color("#C98E42"), Color("#F5C36A"), 34.0, 44.0, 14.0, true, 0.90)
	_gold_lattice_upper_mat = _make_lattice_shader_material(Color("#C48A3E"), Color("#EDBA64"), 26.0, 28.0, 7.0, false, 0.88)
	_blue_lattice_mat = _make_lattice_shader_material(Color("#2D6BA8"), Color("#68B6EE"), 28.0, 40.0, 13.0, false, 0.70)
	_mat_lamp_pool = _make_lamp_pool_material()
	_car_headlight_pool_mat = _make_lamp_pool_material()
	_car_headlight_pool_mat.albedo_color = Color(1.0, 0.86, 0.58, 0.0)
	_ferris_chaser_mat = _make_ferris_chaser_material()
	_mat_mint_glow = _make_simple_mat(Color("#367C64"), 0.42, 0.10)
	_mat_mint_glow.emission_enabled = true
	_mat_mint_glow.emission = Color("#6EC9AC")
	_mat_mint_glow.emission_energy_multiplier = 0.0
	_mat_string_bulb = _make_simple_mat(Color("#FFF0CC"), 0.24, 0.0)
	_mat_string_bulb.emission_enabled = true
	_mat_string_bulb.emission = Color("#FFD074")
	_mat_string_bulb.emission_energy_multiplier = 0.0
	_mat_star = StandardMaterial3D.new()
	_mat_star.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_star.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_star.albedo_color = Color(0.90, 0.94, 1.0, 0.0)
	_mat_dark_iron = _make_simple_mat(Color("#2B323A"), 0.52, 0.54)
	_mat_metal_bright = _make_simple_mat(Color("#BCC4CA"), 0.34, 0.58)
	_mat_timber = _make_simple_mat(Color("#8A6240"), 0.82, 0.0)
	_mat_window_reveal = _make_simple_mat(Color("#242B30"), 0.95, 0.0)
	_mat_window_glass_tint = _make_simple_mat(Color("#364D58"), 0.18, 0.22)
	_mat_window_glass_tint.clearcoat_enabled = true
	_mat_window_glass_tint.clearcoat = 0.36
	_mat_window_glass_tint.clearcoat_roughness = 0.14
	_mat_win_lit_warm = _make_simple_mat(Color("#443D34"), 0.22, 0.12)
	_mat_win_lit_warm.emission_enabled = true
	_mat_win_lit_warm.emission = Color("#FFE0A2")
	_mat_win_lit_warm.emission_energy_multiplier = 0.0
	_mat_safety_yellow = _make_simple_mat(Color("#D6A02E"), 0.64, 0.06)
	_mat_awning_mats.clear()
	for aw_col in [
		Color("#B4705F"), Color("#C69A5C"), Color("#7F9AA6"),
		Color("#8FA477"), Color("#A9836F"), Color("#948EAE"),
	]:
		_mat_awning_mats.append(_make_simple_mat(aw_col, 0.80, 0.0))

	_unit_box_mesh = BoxMesh.new()
	_unit_box_mesh.size = Vector3.ONE
	_unit_cyl_mesh = CylinderMesh.new()
	_unit_cyl_mesh.top_radius = 0.5
	_unit_cyl_mesh.bottom_radius = 0.5
	_unit_cyl_mesh.height = 1.0
	_unit_cyl_mesh.radial_segments = 28
	_unit_sphere_mesh = SphereMesh.new()
	_unit_sphere_mesh.radius = 0.5
	_unit_sphere_mesh.height = 1.0
	_unit_sphere_mesh.radial_segments = 20
	_unit_sphere_mesh.rings = 12

	# 接触暗影（墙根 3.2u / 树下 2.6u 柔和渐隐）
	_ao_mat = _make_contact_ao_material(2.8, 0.58)
	_ao_soft_mat = _make_contact_ao_material(2.6, 0.30)
	_ao_plane = PlaneMesh.new()
	_ao_plane.size = Vector2.ONE
	# 真 3D 窗玻璃（实例色差灰度让每扇窗反光略有不同）
	_bm_glass = StandardMaterial3D.new()
	_bm_glass.albedo_color = Color("#5A747E")
	_bm_glass.vertex_color_use_as_albedo = true
	_bm_glass.roughness = 0.16
	_bm_glass.metallic = 0.30
	_bm_glass.clearcoat_enabled = true
	_bm_glass.clearcoat = 0.40
	_bm_glass.clearcoat_roughness = 0.10
	_bm_glass.emission_enabled = true
	_bm_glass.emission = Color("#2E4052")
	_bm_glass.emission_energy_multiplier = 0.0
	# 夜景亮窗（白昼与玻璃同色，入夜按实例暖色自发光）
	var lit_sh: Shader = Shader.new()
	_lit_shader = lit_sh
	lit_sh.code = """
shader_type spatial;
uniform float u_glow = 0.0;
uniform vec3 u_glass : source_color = vec3(0.35, 0.45, 0.49);
void fragment() {
	ALBEDO = mix(u_glass, COLOR.rgb * 0.28, u_glow);
	ROUGHNESS = 0.18;
	METALLIC = 0.30 * (1.0 - u_glow);
	EMISSION = COLOR.rgb * u_glow * 0.95;
}
"""
	_bm_lit = ShaderMaterial.new()
	_bm_lit.shader = lit_sh
	_bm_lit.set_shader_parameter("u_glass", Color("#55707A"))
	_bm_lit.set_shader_parameter("u_glow", 0.0)
	# 多簇扰动树冠（实例色低饱和橄榄绿色板）
	_canopy_mesh = _make_canopy_mesh()
	_mat_foliage_vc = StandardMaterial3D.new()
	_mat_foliage_vc.albedo_color = Color.WHITE
	_mat_foliage_vc.vertex_color_use_as_albedo = true
	_mat_foliage_vc.vertex_color_is_srgb = true
	_mat_foliage_vc.roughness = 0.92


func _make_simple_mat(col: Color, rough: float = 0.75, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _make_surface_pbr_textures(base_col: Color, amp: float, pore_prob: float, seed_v: int, pattern_kind: String = "plaster") -> Array:
	# 256x256 原生 C++ Image.fill_rect + bump_map_to_normal_map 极速高清铺装/沥青/草坪/屋面 PBR 贴图（全 Mipmap，耗时 < 2ms）
	# 铺装/沥青/草坪用 512px（更细的单元 + 更大的重复周期），其余 256px；全 Mipmap
	var sz: int = 512 if pattern_kind in ["paving", "asphalt", "turf"] else 256
	var area_k: int = (sz / 256) * (sz / 256)
	var img_a: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var img_h: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img_a.fill(base_col)
	img_h.fill(Color(0.50, 0.50, 0.50, 1.0))
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = seed_v

	if pattern_kind == "paving":
		# 交错工字形建筑石材铺装板（清晰石砖微色差 + 凹缝 + 倒角高光）
		var seam_c: Color = base_col.darkened(0.16)
		var bevel_c: Color = base_col.lightened(0.06)
		for row_i in range(sz / 32):
			var y0: int = row_i * 32
			var x_off: int = 16 if (row_i & 1) == 1 else 0
			for col_i in range(sz / 32 + 1):
				var x0: int = col_i * 32 - x_off
				var j_v: float = r.randf_range(-0.045, 0.045)
				var tc: Color = base_col.lightened(j_v) if j_v >= 0.0 else base_col.darkened(-j_v)
				var hv: float = 0.52 + j_v * 0.8
				var rx0: int = maxi(0, x0)
				var rx1: int = mini(sz, x0 + 32)
				if rx1 > rx0:
					img_a.fill_rect(Rect2i(rx0, y0, rx1 - rx0, 32), tc)
					img_h.fill_rect(Rect2i(rx0, y0, rx1 - rx0, 32), Color(hv, hv, hv, 1.0))
			img_a.fill_rect(Rect2i(0, y0, sz, 2), seam_c)
			img_a.fill_rect(Rect2i(0, mini(sz - 1, y0 + 2), sz, 1), bevel_c)
			img_h.fill_rect(Rect2i(0, y0, sz, 2), Color(0.22, 0.22, 0.22, 1.0))
			img_h.fill_rect(Rect2i(0, mini(sz - 1, y0 + 2), sz, 1), Color(0.68, 0.68, 0.68, 1.0))
			for col_j in range(sz / 32 + 1):
				var vx: int = col_j * 32 - x_off
				if vx >= 0 and vx < sz - 1:
					img_a.fill_rect(Rect2i(vx, y0, 2, 32), seam_c)
					img_h.fill_rect(Rect2i(vx, y0, 2, 32), Color(0.24, 0.24, 0.24, 1.0))
	elif pattern_kind == "asphalt":
		# 高级深炭灰柏油路面（含细密浅灰/深黑骨料微粒 + 柔和车辙磨光带，黄昏与夜景永不发黑死寂）
		for band_i in range(sz / 64):
			var bx: int = band_i * 64 + 14
			img_a.fill_rect(Rect2i(bx, 0, 18, sz), base_col.lightened(0.05))
			img_a.fill_rect(Rect2i(bx + 24, 0, 14, sz), base_col.darkened(0.04))
		for _gi in range(1400 * area_k):
			var gx: int = r.randi_range(0, sz - 2)
			var gy: int = r.randi_range(0, sz - 2)
			var gs: int = 1 if r.randf() < 0.72 else 2
			var bright: bool = r.randf() < 0.52
			var gc: Color = base_col.lightened(r.randf_range(0.06, 0.16)) if bright else base_col.darkened(r.randf_range(0.06, 0.18))
			var gh: float = 0.66 if bright else 0.34
			img_a.fill_rect(Rect2i(gx, gy, gs, gs), gc)
			img_h.fill_rect(Rect2i(gx, gy, gs, gs), Color(gh, gh, gh, 1.0))
	elif pattern_kind == "turf":
		# 球场与绿地修剪条纹草皮 + 细腻草丛微粒
		var stripe_hi: Color = base_col.lightened(0.075)
		var stripe_lo: Color = base_col.darkened(0.055)
		for si in range(sz / 32):
			img_a.fill_rect(Rect2i(0, si * 32, sz, 32), stripe_hi if (si & 1) == 0 else stripe_lo)
			var sh: float = 0.56 if (si & 1) == 0 else 0.44
			img_h.fill_rect(Rect2i(0, si * 32, sz, 32), Color(sh, sh, sh, 1.0))
		for _ti in range(900 * area_k):
			var tx: int = r.randi_range(0, sz - 2)
			var ty: int = r.randi_range(0, sz - 2)
			var tc2: Color = base_col.lightened(0.11) if r.randf() < 0.5 else base_col.darkened(0.10)
			img_a.fill_rect(Rect2i(tx, ty, 2, 1), tc2)
			img_h.fill_rect(Rect2i(tx, ty, 2, 1), Color(0.62, 0.62, 0.62, 1.0))
	elif pattern_kind == "roof":
		# 建筑屋面防水卷材拼缝 + 细碎隔热砾石纹理（彻底告别单调大灰板）
		var seam_r: Color = base_col.darkened(0.18)
		var ridge_r: Color = base_col.lightened(0.07)
		for ri in range(8):
			var ry: int = ri * 32
			img_a.fill_rect(Rect2i(0, ry, sz, 2), seam_r)
			img_a.fill_rect(Rect2i(0, mini(sz - 1, ry + 2), sz, 1), ridge_r)
			img_h.fill_rect(Rect2i(0, ry, sz, 2), Color(0.24, 0.24, 0.24, 1.0))
		for ci in range(4):
			var cx: int = ci * 64
			img_a.fill_rect(Rect2i(cx, 0, 2, sz), seam_r)
			img_h.fill_rect(Rect2i(cx, 0, 2, sz), Color(0.28, 0.28, 0.28, 1.0))
		for _ri in range(950):
			var rx: int = r.randi_range(0, sz - 2)
			var ry2: int = r.randi_range(0, sz - 2)
			var rc: Color = base_col.lightened(0.08) if r.randf() < 0.5 else base_col.darkened(0.10)
			img_a.fill_rect(Rect2i(rx, ry2, 2, 2), rc)
			var rh: float = 0.62 if r.randf() < 0.5 else 0.38
			img_h.fill_rect(Rect2i(rx, ry2, 2, 2), Color(rh, rh, rh, 1.0))
	elif pattern_kind == "earth":
		# 整平夯实待开发建设用地（浅沙赭石平整土层 + 推土机压实细纹 + 级配碎石微粒）
		for band_e in range(16):
			var ey: int = band_e * 16
			var ec: Color = base_col.lightened(0.035) if (band_e & 1) == 0 else base_col.darkened(0.035)
			img_a.fill_rect(Rect2i(0, ey, sz, 16), ec)
			img_h.fill_rect(Rect2i(0, ey, sz, 16), Color(0.54 if (band_e & 1) == 0 else 0.46, 0.50, 0.50, 1.0))
		for _ei in range(1100):
			var ex: int = r.randi_range(0, sz - 3)
			var ey2: int = r.randi_range(0, sz - 3)
			var ew: int = 2 if r.randf() < 0.7 else 3
			var ec2: Color = base_col.lightened(0.10) if r.randf() < 0.48 else base_col.darkened(0.12)
			img_a.fill_rect(Rect2i(ex, ey2, ew, 2), ec2)
			var eh: float = 0.68 if r.randf() < 0.5 else 0.34
			img_h.fill_rect(Rect2i(ex, ey2, ew, 2), Color(eh, eh, eh, 1.0))
	elif pattern_kind == "stone":
		# 干挂石材错缝分格（行高 32px、板长 64px，每块微色差 + 凹缝）
		var st_seam: Color = base_col.darkened(0.13)
		for row_s in range(8):
			var ys: int = row_s * 32
			var xo: int = 32 if (row_s & 1) == 1 else 0
			for col_s in range(5):
				var xs: int = col_s * 64 - xo
				var jv: float = r.randf_range(-0.04, 0.04)
				var sc_c: Color = base_col.lightened(jv) if jv >= 0.0 else base_col.darkened(-jv)
				var x0s: int = maxi(0, xs)
				var x1s: int = mini(sz, xs + 64)
				if x1s > x0s:
					img_a.fill_rect(Rect2i(x0s, ys, x1s - x0s, 32), sc_c)
					img_h.fill_rect(Rect2i(x0s, ys, x1s - x0s, 32), Color(0.52 + jv, 0.52 + jv, 0.52 + jv, 1.0))
				if xs >= 0 and xs < sz:
					img_a.fill_rect(Rect2i(xs, ys, 2, 32), st_seam)
					img_h.fill_rect(Rect2i(xs, ys, 2, 32), Color(0.26, 0.26, 0.26, 1.0))
			img_a.fill_rect(Rect2i(0, ys, sz, 2), st_seam)
			img_h.fill_rect(Rect2i(0, ys, sz, 2), Color(0.24, 0.24, 0.24, 1.0))
	elif pattern_kind == "brick":
		# 错缝面砖（砖高 7px + 1px 浅灰缝，砖长 24px，逐块色差）
		var mortar: Color = base_col.lerp(Color("#CFC3B2"), 0.55)
		img_a.fill(mortar)
		img_h.fill(Color(0.30, 0.30, 0.30, 1.0))
		for row_b in range(32):
			var yb: int = row_b * 8
			var xob: int = 12 if (row_b & 1) == 1 else 0
			for col_b in range(12):
				var xb: int = col_b * 24 - xob
				var jb: float = r.randf_range(-0.07, 0.07)
				var bc: Color = base_col.lightened(jb) if jb >= 0.0 else base_col.darkened(-jb)
				var bx0: int = maxi(0, xb + 1)
				var bx1: int = mini(sz, xb + 24)
				if bx1 > bx0:
					img_a.fill_rect(Rect2i(bx0, yb + 1, bx1 - bx0, 7), bc)
					img_h.fill_rect(Rect2i(bx0, yb + 1, bx1 - bx0, 7), Color(0.60, 0.60, 0.60, 1.0))
	elif pattern_kind == "ribbed":
		# 压型钢板竖向波纹肋（8px 周期：亮面 + 暗槽）
		for xr in range(0, sz, 8):
			img_a.fill_rect(Rect2i(xr, 0, 3, sz), base_col.lightened(0.07))
			img_a.fill_rect(Rect2i(xr + 5, 0, 2, sz), base_col.darkened(0.10))
			img_h.fill_rect(Rect2i(xr, 0, 3, sz), Color(0.72, 0.72, 0.72, 1.0))
			img_h.fill_rect(Rect2i(xr + 5, 0, 2, sz), Color(0.28, 0.28, 0.28, 1.0))
		for yr in range(0, sz, 128):
			img_a.fill_rect(Rect2i(0, yr, sz, 2), base_col.darkened(0.14))
			img_h.fill_rect(Rect2i(0, yr, sz, 2), Color(0.25, 0.25, 0.25, 1.0))
	else:
		# 建筑干挂石板/暖石灰抹灰分缝与微粒
		var pl_seam: Color = base_col.darkened(0.085)
		for py in range(0, sz, 64):
			img_a.fill_rect(Rect2i(0, py, sz, 1), pl_seam)
			img_h.fill_rect(Rect2i(0, py, sz, 1), Color(0.32, 0.32, 0.32, 1.0))
		for px in range(0, sz, 64):
			img_a.fill_rect(Rect2i(px, 0, 1, sz), pl_seam)
			img_h.fill_rect(Rect2i(px, 0, 1, sz), Color(0.36, 0.36, 0.36, 1.0))

	# 通用细腻矿物孔隙与微粒点缀
	var grain_cnt: int = int(clampf(360.0 + amp * 2600.0 + pore_prob * 4000.0, 320.0, 900.0)) * area_k
	for _mi in range(grain_cnt):
		var mx: int = r.randi_range(0, sz - 2)
		var my: int = r.randi_range(0, sz - 2)
		var delta_v: float = r.randf_range(-amp * 0.65, amp * 0.55)
		var mc: Color = base_col.lightened(delta_v) if delta_v >= 0.0 else base_col.darkened(-delta_v)
		var mh: float = clampf(0.5 + delta_v * 1.4, 0.15, 0.85)
		img_a.fill_rect(Rect2i(mx, my, 2, 2), mc)
		img_h.fill_rect(Rect2i(mx, my, 2, 2), Color(mh, mh, mh, 1.0))
	# 大尺度可平铺色斑（打散大面积铺装/草坪/沥青的机械重复感）
	_apply_mottle(img_a, r, sz, 0.075 if pattern_kind in ["paving", "asphalt", "turf", "earth"] else 0.04)

	img_h.bump_map_to_normal_map(2.2)
	return [_create_hd_texture(img_a, true), _create_hd_texture(img_h, true)]


func _apply_mottle(img: Image, r: RandomNumberGenerator, sz: int, strength: float) -> void:
	# 6x6 随机明暗格点（首尾回绕保证可平铺）→ 三次插值放大 → 半透明叠加（原生 C++，<2ms）
	var n: int = 6
	var vals: PackedFloat32Array = PackedFloat32Array()
	vals.resize(n * n)
	for i in range(n * n):
		vals[i] = r.randf_range(-1.0, 1.0)
	var g: Image = Image.create(n + 1, n + 1, false, Image.FORMAT_RGBA8)
	for y in range(n + 1):
		for x in range(n + 1):
			var v: float = vals[(y % n) * n + (x % n)]
			g.set_pixel(x, y, Color(1.0, 1.0, 1.0, v * strength) if v >= 0.0 else Color(0.0, 0.0, 0.0, -v * strength))
	var big: int = sz + sz / n
	g.resize(big, big, Image.INTERPOLATE_CUBIC)
	img.blend_rect(g.get_region(Rect2i(0, 0, sz, sz)), Rect2i(0, 0, sz, sz), Vector2i.ZERO)


func _make_pbr_mat(_col: Color, tex_pair: Array, rough: float, metal: float, norm_scale: float, uv_scale: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.albedo_texture = tex_pair[0]
	m.roughness = rough
	m.metallic = metal
	m.normal_enabled = true
	m.normal_texture = tex_pair[1]
	m.normal_scale = norm_scale
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _make_curtain_wall_textures(frame_col: Color, band_col: Color, glass_col: Color, glow_warm: Color, glow_cool: Color, cols: int, rows: int, seed_v: int, glass_rough: float = 0.14, frame_rough: float = 0.34, lit_prob: float = 0.12) -> Array:
	# 512x512 原生 C++ fill_rect 超清摩天幕墙 PBR 贴图（斜角拉丝竖梃 + 橡胶压条 + 4 阶天光玻璃反射 + 室内百叶与灯带 + bump 法线，耗时 < 4ms）
	var w: int = 512
	var h: int = 512
	var img_a: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var img_e: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var img_r: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var img_h: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img_a.fill(glass_col)
	img_e.fill(Color(0.0, 0.0, 0.0, 1.0))
	var f_r_col: Color = Color(frame_rough, frame_rough, frame_rough, 1.0)
	var g_r_col: Color = Color(glass_rough, glass_rough, glass_rough, 1.0)
	img_r.fill(g_r_col)
	img_h.fill(Color(0.18, 0.18, 0.18, 1.0))

	var cell_w: int = w / cols
	var cell_h: int = h / rows
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = seed_v
	var gasket_col: Color = frame_col.darkened(0.46)
	var frame_hi: Color = band_col.lightened(0.14)
	var sky_hi: Color = glass_col.lerp(Color("#A8D2F0"), 0.28)

	for ry in range(rows):
		var y0: int = ry * cell_h
		var y1: int = h if ry == rows - 1 else (y0 + cell_h)
		var ch: int = y1 - y0
		var sp_h: int = maxi(8, ch / 4)
		var py0: int = y0 + sp_h
		var ph: int = maxi(4, y1 - py0)
		# 水平层间金属装饰带 + 顶部高光倒角 + 底部暗影橡胶压条
		img_a.fill_rect(Rect2i(0, y0, w, sp_h), frame_col)
		img_a.fill_rect(Rect2i(0, y0, w, 2), frame_hi)
		img_a.fill_rect(Rect2i(0, y0 + sp_h - 3, w, 2), band_col)
		img_a.fill_rect(Rect2i(0, y0 + sp_h - 1, w, 1), gasket_col)
		img_r.fill_rect(Rect2i(0, y0, w, sp_h), f_r_col)
		img_h.fill_rect(Rect2i(0, y0, w, sp_h), Color(0.76, 0.76, 0.76, 1.0))
		img_h.fill_rect(Rect2i(0, y0, w, 2), Color(0.92, 0.92, 0.92, 1.0))
		img_h.fill_rect(Rect2i(0, y0 + sp_h - 1, w, 1), Color(0.32, 0.32, 0.32, 1.0))

		for cx in range(cols):
			var x0: int = cx * cell_w
			var x1: int = w if cx == cols - 1 else (x0 + cell_w)
			var cw: int = x1 - x0
			var px0: int = x0 + 3
			var pw: int = maxi(4, cw - 5)
			var lit: bool = r.randf() < lit_prob
			var has_blind: bool = r.randf() < 0.36
			var blind_h: int = int(float(ph) * r.randf_range(0.24, 0.48))
			var lit_c: Color = glow_warm if r.randf() < 0.78 else glow_cool
			var lit_s: float = r.randf_range(0.58, 0.96)
			var tint: float = r.randf_range(0.90, 1.12)

			# 4 阶玻璃天光反射渐变（日景通透反光，杜绝单色塑料感）
			var band_h: int = maxi(2, ph / 4)
			for bi in range(4):
				var by: int = py0 + bi * band_h
				var bh: int = (y1 - by) if bi == 3 else band_h
				var sky_t: float = 1.0 - float(bi) * 0.28
				var gc: Color = glass_col.lerp(sky_hi, sky_t * 0.55)
				gc = Color(clampf(gc.r * tint, 0.0, 1.0), clampf(gc.g * tint, 0.0, 1.0), clampf(gc.b * tint, 0.0, 1.0), 1.0)
				if bi == 3:
					gc = gc.darkened(0.14)
				img_a.fill_rect(Rect2i(px0, by, pw, bh), gc)
			if has_blind and blind_h >= 4:
				for sl_y in range(py0, mini(y1, py0 + blind_h), 3):
					img_a.fill_rect(Rect2i(px0, sl_y, pw, 2), glass_col.lerp(band_col, 0.28))
			if lit:
				var e_main: Color = Color(lit_c.r * lit_s * 0.92, lit_c.g * lit_s * 0.92, lit_c.b * lit_s * 0.92, 1.0)
				var e_ceil: Color = Color(minf(1.0, lit_c.r * lit_s * 1.15), minf(1.0, lit_c.g * lit_s * 1.15), minf(1.0, lit_c.b * lit_s * 1.15), 1.0)
				var e_desk: Color = Color(lit_c.r * lit_s * 0.42, lit_c.g * lit_s * 0.42, lit_c.b * lit_s * 0.42, 1.0)
				img_e.fill_rect(Rect2i(px0, py0, pw, ph), e_main)
				img_e.fill_rect(Rect2i(px0 + 2, py0 + 2, maxi(2, pw - 4), maxi(2, ph / 6)), e_ceil)
				img_e.fill_rect(Rect2i(px0, py0 + ph - maxi(3, ph / 4), pw, maxi(3, ph / 4)), e_desk)
				if has_blind and blind_h >= 4:
					img_e.fill_rect(Rect2i(px0, py0, pw, blind_h), Color(e_main.r * 0.28, e_main.g * 0.28, e_main.b * 0.28, 1.0))

			# 竖向精致金属竖梃 + 压条
			img_a.fill_rect(Rect2i(x0, py0, 1, ph), frame_hi)
			img_a.fill_rect(Rect2i(x0 + 1, py0, 1, ph), frame_col)
			img_a.fill_rect(Rect2i(x0 + 2, py0, 1, ph), gasket_col)
			img_a.fill_rect(Rect2i(x1 - 2, py0, 1, ph), gasket_col)
			img_a.fill_rect(Rect2i(x1 - 1, py0, 1, ph), frame_col)
			img_r.fill_rect(Rect2i(x0, py0, 3, ph), f_r_col)
			img_r.fill_rect(Rect2i(x1 - 2, py0, 2, ph), f_r_col)
			img_h.fill_rect(Rect2i(x0, py0, 2, ph), Color(0.84, 0.84, 0.84, 1.0))
			img_h.fill_rect(Rect2i(x0 + 2, py0, 1, ph), Color(0.36, 0.36, 0.36, 1.0))
			img_h.fill_rect(Rect2i(x1 - 2, py0, 2, ph), Color(0.74, 0.74, 0.74, 1.0))

	img_h.bump_map_to_normal_map(2.2)
	return [
		_create_hd_texture(img_a, true),
		_create_hd_texture(img_e, true),
		_create_hd_texture(img_h, true),
		_create_hd_texture(img_r, true),
	]


func _make_mall_screen_material() -> StandardMaterial3D:
	# 512x256 极速原生 C++ fill_rect 高清数码大屏（彻底移除乱码假字，呈现精致深宝蓝科创天际线柱图 + 几何芯片徽章 + 金蓝双边框）
	var w: int = 512
	var h: int = 256
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 202609

	# 16 阶平滑深宝蓝科技渐变背景
	for bi in range(16):
		var fy: float = float(bi) / 15.0
		img.fill_rect(Rect2i(0, bi * 16, w, 16), Color("#082356").lerp(Color("#1B58AE"), fy))
	# 精致科技经纬参考细网格
	for gx in range(32, w - 16, 32):
		img.fill_rect(Rect2i(gx, 16, 1, h - 32), Color(0.28, 0.58, 0.88, 0.30))
	for gy in range(32, h - 16, 32):
		img.fill_rect(Rect2i(16, gy, w - 32, 1), Color(0.28, 0.58, 0.88, 0.25))

	# 中上部：居中中关村科技芯片几何双环徽标 + 两侧流光导流条（无任何乱码像素块！）
	var cx: int = w / 2
	img.fill_rect(Rect2i(56, 54, 152, 3), Color("#E4BE72"))
	img.fill_rect(Rect2i(w - 208, 54, 152, 3), Color("#E4BE72"))
	img.fill_rect(Rect2i(84, 65, 118, 2), Color("#7EC8F4"))
	img.fill_rect(Rect2i(w - 202, 65, 118, 2), Color("#7EC8F4"))
	# 中心芯片方徽（外金框 + 内冰蓝核 + 8 引脚）
	img.fill_rect(Rect2i(cx - 26, 32, 52, 52), Color("#E6C278"))
	img.fill_rect(Rect2i(cx - 22, 36, 44, 44), Color("#0C3170"))
	img.fill_rect(Rect2i(cx - 14, 44, 28, 28), Color("#6CC6F6"))
	img.fill_rect(Rect2i(cx - 8, 50, 16, 16), Color("#E8F7FF"))
	for pin_o in [-14, -5, 5, 14]:
		img.fill_rect(Rect2i(cx + pin_o - 1, 24, 3, 8), Color("#E6C278"))
		img.fill_rect(Rect2i(cx + pin_o - 1, 84, 3, 8), Color("#E6C278"))

	# 下半部：44 柱中关村天际线数据柱状图（带底部高亮基线与顶部冰白冠灯）
	for i in range(44):
		var edge_d: float = 1.0 - absf((float(i) - 21.5) / 22.0)
		var bh: int = int(round(lerpf(22.0, 118.0, edge_d) * r.randf_range(0.58, 1.05)))
		var bx: int = 24 + i * 10 + 2
		var by: int = h - 22 - bh
		var top_c: Color = Color("#6DC6F4") if i % 4 != 0 else Color("#F2CB78")
		var bot_c: Color = Color("#1F5FA8")
		img.fill_rect(Rect2i(bx, by + bh / 2, 6, bh - bh / 2), bot_c)
		img.fill_rect(Rect2i(bx, by, 6, bh / 2), bot_c.lerp(top_c, 0.72))
		img.fill_rect(Rect2i(bx, by, 6, 4), Color("#E8F7FF") if i % 4 != 0 else Color("#FFF2C8"))
	img.fill_rect(Rect2i(20, h - 22, w - 40, 2), Color("#8CD0F5"))

	# 外圈冰蓝 + 内圈香槟金锐利双层屏幕框
	img.fill_rect(Rect2i(0, 0, w, 5), Color("#8CC4EE"))
	img.fill_rect(Rect2i(0, h - 5, w, 5), Color("#8CC4EE"))
	img.fill_rect(Rect2i(0, 0, 5, h), Color("#8CC4EE"))
	img.fill_rect(Rect2i(w - 5, 0, 5, h), Color("#8CC4EE"))
	img.fill_rect(Rect2i(6, 6, w - 12, 3), Color("#DFB668"))
	img.fill_rect(Rect2i(6, h - 9, w - 12, 3), Color("#DFB668"))
	img.fill_rect(Rect2i(6, 6, 3, h - 12), Color("#DFB668"))
	img.fill_rect(Rect2i(w - 9, 6, 3, h - 12), Color("#DFB668"))

	var tex: ImageTexture = _create_hd_texture(img, true)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.albedo_color = Color(0.92, 0.94, 0.98, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _make_ad_campaign_material() -> StandardMaterial3D:
	# 玩家广告投放专属 512x256 暖金绯红品牌广告幕墙纹理（无乱码文字：金框 + 品牌星芒勋章 + 聚光灯柱 + 双色丝带）
	if _mat_ad_campaign_board != null:
		return _mat_ad_campaign_board
	var w: int = 512
	var h: int = 256
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for bi in range(16):
		var fy: float = float(bi) / 15.0
		img.fill_rect(Rect2i(0, bi * 16, w, 16), Color("#5E1216").lerp(Color("#A82422"), fy))
	# 顶部与底部香槟金光柱装饰线
	img.fill_rect(Rect2i(14, 16, w - 28, 22), Color("#C98E2E"))
	img.fill_rect(Rect2i(14, 20, w - 28, 4), Color("#FFE9A8"))
	img.fill_rect(Rect2i(14, h - 38, w - 28, 22), Color("#1A3B31"))
	img.fill_rect(Rect2i(14, h - 38, w - 28, 3), Color("#F2CB78"))
	# 左侧品牌圆环勋章与星芒块
	img.fill_rect(Rect2i(36, 62, 128, 128), Color("#F2CB78"))
	img.fill_rect(Rect2i(44, 70, 112, 112), Color("#18362D"))
	img.fill_rect(Rect2i(64, 90, 72, 72), Color("#E6B95E"))
	img.fill_rect(Rect2i(80, 106, 40, 40), Color("#FFF3C8"))
	# 右侧高对比宣传视觉条（模拟黄金广告主视觉构图，零乱码）
	img.fill_rect(Rect2i(192, 68, 276, 30), Color("#FFF2C8"))
	img.fill_rect(Rect2i(192, 112, 226, 18), Color("#F2CB78"))
	img.fill_rect(Rect2i(192, 142, 252, 14), Color("#E6A04C"))
	img.fill_rect(Rect2i(192, 170, 148, 22), Color("#1E6B52"))
	img.fill_rect(Rect2i(352, 170, 116, 22), Color("#D89B34"))
	# 双层香槟金发光外框
	img.fill_rect(Rect2i(0, 0, w, 6), Color("#FFE294"))
	img.fill_rect(Rect2i(0, h - 6, w, 6), Color("#FFE294"))
	img.fill_rect(Rect2i(0, 0, 6, h), Color("#FFE294"))
	img.fill_rect(Rect2i(w - 6, 0, 6, h), Color("#FFE294"))
	var tex: ImageTexture = _create_hd_texture(img, true)
	_mat_ad_campaign_board = StandardMaterial3D.new()
	_mat_ad_campaign_board.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_ad_campaign_board.albedo_texture = tex
	_mat_ad_campaign_board.albedo_color = Color(0.96, 0.94, 0.90, 1.0)
	_mat_ad_campaign_board.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _mat_ad_campaign_board


func _make_lattice_shader_material(base_col: Color, hi_col: Color, cols_f: float, rows_f: float, floors_f: float, has_text: bool, alpha_max: float) -> ShaderMaterial:
	# 复刻参考图「织网香槟金塔 / 通透钴蓝玻璃塔」核心着色器：
	# Alpha Blend（非 Additive 防止冲白）+ 34 条 fwidth 抗锯齿超密竖向金属肋 + 水平层缝 + 下至上建筑洗墙光 + 高清建筑几何灯幕
	if _lattice_shader == null:
		_lattice_shader = Shader.new()
		_lattice_shader.code = """
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never;
uniform sampler2D u_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 u_base_col : source_color = vec3(0.79, 0.56, 0.26);
uniform vec3 u_hi_col : source_color = vec3(0.96, 0.76, 0.42);
uniform float u_cols = 34.0;
uniform float u_rows = 44.0;
uniform float u_floors = 14.0;
uniform float u_has_text = 0.0;
uniform float u_alpha_max = 0.90;
uniform float u_night : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float col = UV.x * u_cols;
	float aa = max(fwidth(col), 0.012);
	// 46% 细密竖向发光肋条 + 54% 透出幕墙深色玻璃与层板缝隙
	float strip = 1.0 - smoothstep(0.23 - aa, 0.23 + aa, abs(fract(col) - 0.5));
	float fl_frac = fract(UV.y * u_floors);
	float spandrel = 0.76 + 0.24 * smoothstep(0.0, 0.14, fl_frac) * (1.0 - smoothstep(0.86, 1.0, fl_frac));
	float diode = 0.90 + 0.10 * (1.0 - smoothstep(0.32, 0.48, abs(fract(UV.y * u_rows) - 0.5)));
	float uplight = mix(1.06, 0.80, clamp(UV.y, 0.0, 1.0));
	float wave = 0.95 + 0.05 * sin(UV.y * 6.28318 - TIME * 0.65);
	vec3 col_rib = mix(u_base_col, u_hi_col, clamp(uplight * 0.65 + (1.0 - UV.y) * 0.25, 0.0, 1.0)) * spandrel * diode * wave;
	if (u_has_text > 0.5) {
		vec4 tx = texture(u_tex, UV);
		col_rib = mix(col_rib, u_hi_col * 1.24, tx.a * 0.72);
	}
	float vis = smoothstep(0.24, 0.78, u_night);
	ALBEDO = col_rib;
	ALPHA = strip * vis * u_alpha_max;
}
"""
	var w: int = 128
	var h: int = 256
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	if has_text:
		# 原生 fill_rect 绘制简洁高雅的建筑几何竖向光带与对称折线徽章（< 0.5ms）
		img.fill_rect(Rect2i(62, 30, 4, 196), Color(1.0, 0.92, 0.66, 0.72))
		for bi in range(4):
			var cy: int = 48 + bi * 46
			for step_i in range(18):
				var lx: int = 62 - step_i * 2
				var rx: int = 64 + step_i * 2
				var py: int = cy + step_i
				if lx >= 12 and py < h - 8:
					img.fill_rect(Rect2i(lx, py, 3, 3), Color(1.0, 0.92, 0.64, 0.88))
					img.fill_rect(Rect2i(rx, py, 3, 3), Color(1.0, 0.92, 0.64, 0.88))
	var tex: ImageTexture = _create_hd_texture(img, true)
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _lattice_shader
	sm.set_shader_parameter("u_tex", tex)
	sm.set_shader_parameter("u_base_col", base_col)
	sm.set_shader_parameter("u_hi_col", hi_col)
	sm.set_shader_parameter("u_cols", cols_f)
	sm.set_shader_parameter("u_rows", rows_f)
	sm.set_shader_parameter("u_floors", floors_f)
	sm.set_shader_parameter("u_has_text", 1.0 if has_text else 0.0)
	sm.set_shader_parameter("u_alpha_max", alpha_max)
	sm.set_shader_parameter("u_night", 0.0)
	return sm


func _make_ferris_chaser_material() -> ShaderMaterial:
	# 克制雅致的摩天轮细金属圈（白昼银灰钢架，入夜柔和点状微光，绝不冲成刺眼白环）
	var sh: Shader = Shader.new()
	_ferris_shader = sh
	sh.code = """
shader_type spatial;
render_mode unshaded;
uniform float u_night : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float w = 0.5 + 0.5 * sin(UV.x * 16.0 - TIME * 2.4);
	vec3 day_steel = vec3(0.62, 0.66, 0.70);
	vec3 night_ring = mix(vec3(0.46, 0.48, 0.52), vec3(0.95, 0.78, 0.46), 0.35 + 0.50 * w);
	ALBEDO = mix(day_steel, night_ring, smoothstep(0.24, 0.82, u_night));
}
"""
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("u_night", 0.0)
	return sm


func _make_lamp_pool_material() -> StandardMaterial3D:
	# 128x128 顺滑径向暖蜜黄地面光晕贴片（全 Mipmap，极速构建）
	var sz: int = 128
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(sz * sz * 4)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		var dy: float = (float(y) + 0.5 - half) / half
		var dy2: float = dy * dy
		var row_off: int = y * sz
		for x in range(sz):
			var dx: float = (float(x) + 0.5 - half) / half
			var a: float = pow(clampf(1.0 - (dx * dx + dy2), 0.0, 1.0), 1.85) * 0.62
			var p_idx: int = (row_off + x) * 4
			bytes[p_idx] = 255
			bytes[p_idx + 1] = 204
			bytes[p_idx + 2] = 118
			bytes[p_idx + 3] = clampi(int(a * 255.0), 0, 255)
	var tex: ImageTexture = _create_hd_texture(Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, bytes), true)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_texture = tex
	m.albedo_color = Color(1.0, 0.82, 0.50, 0.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


# ==============================================================================
# 灯光、天空与相机
# ==============================================================================
func _setup_environment_and_camera() -> void:
	var we: WorldEnvironment = WorldEnvironment.new()
	_env = Environment.new()
	var sky: Sky = Sky.new()
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	# 参考千人小镇 createSky + seaAt：自定义程序化天空（深曜石夜空星河 + 方向性金橘夕阳薄雾 + 环形山明月双晕 + 悬岛下方立体云海）
	var sky_sh: Shader = Shader.new()
	_sky_shader = sky_sh
	sky_sh.code = """
shader_type sky;
uniform float u_night : hint_range(0.0, 1.0) = 0.0;
uniform float u_dusk : hint_range(0.0, 1.0) = 0.0;
uniform vec3 u_sun_dir = vec3(0.55, 0.65, 0.52);
uniform float u_clouds_enabled = 1.0;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
	           mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

float cloud_density(vec3 p, float t) {
	float h_band = smoothstep(-160.0, -90.0, p.y) * smoothstep(-28.0, -68.0, p.y);
	float n1 = vnoise(p * 0.0085 + vec3(t * 0.015, 0.0, t * 0.008));
	float n2 = vnoise(p * 0.022 - vec3(t * 0.02, 0.0, 0.0));
	return clamp((n1 * 0.65 + n2 * 0.35 - 0.31) * 2.4 * h_band, 0.0, 1.0);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = max(d.y, 0.0);
	vec3 sun_d = normalize(u_sun_dir);
	vec3 moon_d = normalize(vec3(-0.48, 0.44, -0.76));

	vec3 day_hor = vec3(0.76, 0.85, 0.90);
	vec3 day_zen = vec3(0.24, 0.48, 0.74);
	vec3 dusk_hor = vec3(0.86, 0.56, 0.38);
	vec3 dusk_zen = vec3(0.18, 0.25, 0.42);
	vec3 night_hor = vec3(0.012, 0.022, 0.042);
	vec3 night_zen = vec3(0.003, 0.006, 0.015);

	vec3 hor_c = u_night < 0.5 ? mix(day_hor, dusk_hor, u_night * 2.0) : mix(dusk_hor, night_hor, (u_night - 0.5) * 2.0);
	vec3 zen_c = u_night < 0.5 ? mix(day_zen, dusk_zen, u_night * 2.0) : mix(dusk_zen, night_zen, (u_night - 0.5) * 2.0);
	vec3 col = mix(hor_c, zen_c, pow(up, 0.58));
	// 夜间地平线城市光晕（暖琥珀 + 冷青两层，告别纯黑天幕）
	col += (vec3(0.16, 0.10, 0.06) * exp(-abs(d.y) / 0.07) + vec3(0.03, 0.06, 0.09) * exp(-abs(d.y) / 0.22)) * smoothstep(0.35, 0.85, u_night);

	// 夕阳方向性金橘地平线光带
	float toward_sun = pow(max(dot(normalize(vec2(d.x, d.z) + 1e-4), normalize(vec2(sun_d.x, sun_d.z) + 1e-4)), 0.0), 4.0);
	float hor_haze = exp(-abs(d.y) / 0.10) * (0.28 + 0.72 * toward_sun);
	col += vec3(1.25, 0.48, 0.16) * hor_haze * u_dusk * 0.75;

	// 柔光太阳盘与晕轮
	float s_dot = max(dot(d, sun_d), 0.0);
	float sun_vis = clamp(1.0 - u_night * 1.4, 0.0, 1.0);
	col += mix(vec3(1.0, 0.94, 0.84), vec3(1.4, 0.65, 0.26), u_dusk) * (exp((s_dot - 1.0) / 0.0012) * 1.8 + exp((s_dot - 1.0) / 0.03) * 0.25) * sun_vis;

	// 夜景程序化圆月 + 双层冷蓝月晕
	float m_dot = dot(d, moon_d);
	float moon_vis = smoothstep(0.38, 0.88, u_night);
	if (moon_vis > 0.01) {
		float moon_disc = smoothstep(0.9982, 0.9989, m_dot);
		float crater = 0.84 + 0.16 * vnoise(d * 58.0);
		float halo = exp((m_dot - 1.0) / 0.0075) * 0.11 + exp((m_dot - 1.0) / 0.0020) * 0.10;
		col += vec3(0.68, 0.78, 1.0) * halo * moon_vis;
		col = mix(col, vec3(0.95, 0.96, 0.90) * crater * 1.25, moon_disc * moon_vis);
	}

	// 悬岛下方体积云海（日景厚实云顶、入夜转为月光暗蓝薄云；反射 Cubemap 跳过 8 步云海步进以省 GPU）
	float sea_vis = clamp(1.0 - 0.72 * smoothstep(0.45, 0.85, u_night), 0.0, 1.0);
	if (d.y < -0.025 && sea_vis > 0.01) {
		// 云层之下的深空渐变（越往下越深的蓝灰，岛体悬浮感更强）
		vec3 abyss = mix(vec3(0.50, 0.60, 0.70), vec3(0.06, 0.08, 0.13), u_night);
		col = mix(col, abyss, smoothstep(-0.05, -0.55, d.y) * 0.75);
		if (!AT_CUBEMAP_PASS && u_clouds_enabled > 0.5) {
			float t_near = (-32.0 - 155.0) / d.y;
			float t_far = (-150.0 - 155.0) / d.y;
			float dt = (t_far - t_near) / 8.0;
			float acc_a = 0.0;
			vec3 acc_c = vec3(0.0);
			vec3 cl_sh = mix(mix(vec3(0.46, 0.56, 0.68), vec3(0.28, 0.24, 0.34), u_dusk), vec3(0.03, 0.045, 0.08), smoothstep(0.5, 0.9, u_night));
			vec3 cl_lt = mix(mix(vec3(0.98, 0.99, 1.0), vec3(1.38, 0.70, 0.36), u_dusk), vec3(0.16, 0.20, 0.30), smoothstep(0.5, 0.9, u_night));
			for (int i = 0; i < 8; i++) {
				float tt = t_near + (float(i) + 0.5) * dt;
				vec3 wp = vec3(0.0, 155.0, 0.0) + d * tt;
				float dens = cloud_density(wp, TIME);
				if (dens > 0.01) {
					float lit = clamp(0.55 + (dens - cloud_density(wp + sun_d * 28.0, TIME)) * 0.85, 0.15, 1.0);
					vec3 c_step = mix(cl_sh, cl_lt, lit);
					float a_step = dens * 0.46 * (1.0 - acc_a);
					acc_c += c_step * a_step;
					acc_a += a_step;
				}
			}
			float dist_fade = smoothstep(-0.025, -0.14, d.y);
			col = mix(col, mix(col, acc_c / max(acc_a, 0.001), acc_a), dist_fade * sea_vis);
		}
	}

	COLOR = col;
}
"""
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = sky_sh
	sky.sky_material = _sky_mat
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	# 关键修复：将环境光与夜空解耦 + ACES 高光宽容度 white=6.0，彻底根治白昼高光冲白与夜景墙体死黑
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#B8C8D8")
	_env.ambient_light_energy = 0.34
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.72
	_env.tonemap_white = 6.0
	# 极克制丝滑光学泛光（日景归零、夜景仅轻吻高光灯点）
	_env.glow_enabled = true
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env.glow_hdr_threshold = 1.65
	_env.glow_intensity = 0.0
	_env.glow_strength = 0.65
	_env.glow_bloom = 0.0
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("#FFE6C8")
	_sun.light_energy = 0.96
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 0.95
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.directional_shadow_split_1 = 0.14
	_sun.directional_shadow_split_2 = 0.34
	_sun.directional_shadow_split_3 = 0.62
	_sun.directional_shadow_blend_splits = true
	_sun.directional_shadow_max_distance = 760.0
	_sun.rotation_degrees = Vector3(-46.0, 34.0, 0.0)
	add_child(_sun)

	_fill_light = DirectionalLight3D.new()
	_fill_light.light_color = Color("#B2D0EA")
	_fill_light.light_energy = 0.15
	_fill_light.shadow_enabled = false
	_fill_light.rotation_degrees = Vector3(-36.0, -142.0, 0.0)
	add_child(_fill_light)

	camera = Camera3D.new()
	camera.fov = 32.5
	camera.near = 1.5
	camera.far = 2100.0
	camera.current = true
	add_child(camera)


func apply_atmosphere(night: float, day_phase: float) -> void:
	var n: float = clampf(night, 0.0, 1.0)
	if absf(n - _last_night_val) < 0.004 and _last_night_val >= 0.0:
		return
	_last_night_val = n
	var dusk: float = clampf(1.0 - absf(n - 0.5) * 2.1, 0.0, 1.0)
	var daylight: float = clampf(1.0 - n * 1.45, 0.0, 1.0)
	var moonlight: float = smoothstep(0.56, 0.94, n)
	var night_glow: float = smoothstep(0.24, 0.80, n)

	# 日落阴影夹角锁（<= -17.2°）；入夜主方向光平滑接力为清冷月光投影主灯，为全城建筑与树木投射柔和接地月影！
	var elev_deg: float = minf(-17.2, lerpf(-46.0, -17.2, dusk))
	var azim_deg: float = 34.0 + day_phase * 42.0
	var elev_rad: float = deg_to_rad(-elev_deg)
	var azim_rad: float = deg_to_rad(azim_deg)
	var sun_dir: Vector3 = Vector3(sin(azim_rad) * cos(elev_rad), sin(elev_rad), cos(azim_rad) * cos(elev_rad)).normalized()

	if _sky_mat != null:
		_sky_mat.set_shader_parameter("u_night", n)
		_sky_mat.set_shader_parameter("u_dusk", dusk)
		_sky_mat.set_shader_parameter("u_sun_dir", sun_dir)
	if _env != null:
		# 日景曝光 0.72 彻底消除冲白；夜景降低冷灰环境光至 0.32，让暖金路灯光晕与建筑洗墙立体分层！
		_env.ambient_light_color = Color("#B8C8D8").lerp(Color("#C99E80"), dusk * 0.60).lerp(Color("#556A88"), n)
		_env.ambient_light_energy = lerpf(0.34, 0.32, n)
		_env.tonemap_exposure = lerpf(0.72, 0.94, n)
		_env.glow_intensity = lerpf(0.0, 0.26, maxf(night_glow, dusk * 0.45))
		_env.glow_bloom = lerpf(0.0, 0.08, maxf(night_glow, dusk * 0.35))
	if _sun != null:
		if moonlight > 0.02:
			_sun.light_color = Color("#A8C0E0")
			_sun.light_energy = 0.42 * moonlight
			_sun.shadow_opacity = 0.62
			_sun.rotation_degrees = Vector3(-42.0, 128.0, 0.0)
		else:
			_sun.light_color = Color("#FFE6C8").lerp(Color("#FFA668"), dusk * 0.88)
			_sun.light_energy = 0.96 * daylight * (1.0 - 0.24 * dusk)
			_sun.shadow_opacity = 0.88
			_sun.rotation_degrees = Vector3(elev_deg, azim_deg, 0.0)
	if _fill_light != null:
		_fill_light.light_color = Color("#B2D0EA").lerp(Color("#7C94B8"), n)
		_fill_light.light_energy = lerpf(0.15, 0.16, n)
		_fill_light.rotation_degrees = Vector3(-34.0, -142.0, 0.0)

	# 白昼零自发光、入夜克制精准分级点亮（所有材质严守 < 1.35 不冲白，还原博物馆级沙盘色彩）
	var win_e: float = 0.98 * night_glow
	_mat_glass_tower.emission_energy_multiplier = win_e * 0.95
	_mat_bronze_tower.emission_energy_multiplier = win_e * 0.86
	_mat_stone_tower.emission_energy_multiplier = win_e * 0.92
	_mat_mall_brick.emission_energy_multiplier = 0.80 * night_glow
	if _mat_factory_wall != null:
		_mat_factory_wall.emission_energy_multiplier = win_e * 0.78
	if _mat_win_lit_warm != null:
		_mat_win_lit_warm.emission_energy_multiplier = 1.08 * night_glow
	if _bm_lit != null:
		_bm_lit.set_shader_parameter("u_glow", night_glow)
	if _bm_glass != null:
		_bm_glass.emission_energy_multiplier = 0.55 * night_glow
	if _mat_poster != null:
		_mat_poster.emission_energy_multiplier = 0.32 * night_glow
	_mat_led_gold.emission_energy_multiplier = 0.94 * night_glow
	_mat_hq_gold.emission_energy_multiplier = 0.42 * night_glow
	if _mat_skylight_glass != null:
		_mat_skylight_glass.emission_energy_multiplier = 0.34 * night_glow
	if _mat_lobby_glow != null:
		_mat_lobby_glow.emission_energy_multiplier = 0.88 * night_glow
	if _mat_sign_panel != null:
		_mat_sign_panel.emission_energy_multiplier = 0.42 * night_glow
	if _mat_canal_rim != null:
		_mat_canal_rim.emission_energy_multiplier = 0.76 * night_glow
	if _mat_mall_screen != null:
		var scr_luma: float = lerpf(0.92, 1.12, night_glow)
		_mat_mall_screen.albedo_color = Color(scr_luma, scr_luma * 1.02, scr_luma * 1.05, 1.0)
	if _mat_ad_campaign_board != null:
		var ad_luma: float = lerpf(0.94, 1.16, night_glow)
		_mat_ad_campaign_board.albedo_color = Color(ad_luma * 1.04, ad_luma, ad_luma * 0.95, 1.0)
	if _tower_lightshow_mat != null:
		_tower_lightshow_mat.set_shader_parameter("u_night", n)
	if _gold_lattice_upper_mat != null:
		_gold_lattice_upper_mat.set_shader_parameter("u_night", n)
	if _blue_lattice_mat != null:
		_blue_lattice_mat.set_shader_parameter("u_night", n)
	if _ferris_chaser_mat != null:
		_ferris_chaser_mat.set_shader_parameter("u_night", n)
	if _mat_lamp_pool != null:
		var lp_a: float = maxf(night_glow, dusk * 0.62) * 0.96
		_mat_lamp_pool.albedo_color = Color(1.0, 0.76, 0.40, lp_a)
	if _car_headlight_pool_mat != null:
		var cp_a: float = maxf(night_glow, dusk * 0.55) * 0.68
		_car_headlight_pool_mat.albedo_color = Color(1.0, 0.90, 0.68, cp_a)
	if _mat_mint_glow != null:
		_mat_mint_glow.emission_energy_multiplier = 0.28 + 1.35 * night_glow
	if _mat_string_bulb != null:
		_mat_string_bulb.emission_energy_multiplier = 1.45 * night_glow
	if _mat_star != null:
		_mat_star.albedo_color = Color(0.92, 0.95, 1.0, smoothstep(0.45, 0.92, n) * 0.86)
	_mat_lamp_bulb.emission_energy_multiplier = 2.05 * night_glow
	_mat_car_headlight.emission_energy_multiplier = 2.65 * night_glow
	_mat_car_taillight.emission_energy_multiplier = 2.25 * night_glow
	if _fountain_jet_mat != null:
		_fountain_jet_mat.emission_energy_multiplier = 0.34 * night_glow
	if _fountain_light != null:
		_fountain_light.light_energy = 1.55 * night_glow
	var uplight_f: float = smoothstep(0.24, 0.82, n)
	for nl in _night_lights:
		if is_instance_valid(nl):
			nl.light_energy = float(nl.get_meta("base_energy", 2.0)) * uplight_f
	if _water_mat != null:
		_water_mat.set_shader_parameter("u_night", n)
		_water_mat.set_shader_parameter("u_dusk", dusk)
	if _waterfall_mat != null:
		_waterfall_mat.set_shader_parameter("u_night", n)


# ==============================================================================
# 悬浮城市底座、中央镜面运河、4 座跨河桥、中央喷泉与道路网
# ==============================================================================
func _build_static_island_and_canal() -> void:
	var base: Node3D = Node3D.new()
	base.name = "IslandBase"
	add_child(base)
	_batch_begin(base, base)

	var mat_slab_top: StandardMaterial3D = _mat_concrete
	var mat_slab_side: StandardMaterial3D = _make_simple_mat(Color("#54524E"), 0.88, 0.04)
	var mat_plinth_rim: StandardMaterial3D = _make_simple_mat(Color("#393E44"), 0.82, 0.10)
	var mat_embank: StandardMaterial3D = _make_simple_mat(Color("#7C766D"), 0.88, 0.0)
	var mat_wet_line: StandardMaterial3D = _make_simple_mat(Color("#36403C"), 0.36, 0.06)
	var mat_walk: StandardMaterial3D = _make_simple_mat(Color("#B6AFA2"), 0.92, 0.0)

	# 东西两岸主基座 + 悬浮沙盘外缘深灰倒角包边（杜绝白昼人行道边缘融进天空）
	var bank_w: float = SLAB_W * 0.5 - CANAL_HALF_W
	for side in [-1.0, 1.0]:
		var bx: float = side * (CANAL_HALF_W + bank_w * 0.5)
		_add_box(base, Vector3(bank_w, SLAB_H, SLAB_D), Vector3(bx, -SLAB_H * 0.5, 0.0), mat_slab_top)
		_add_box(base, Vector3(9.0, 0.38, SLAB_D - 6.0), Vector3(side * (CANAL_HALF_W + 4.5), 0.19, 0.0), mat_walk)
		_add_box(base, Vector3(1.6, 4.6, SLAB_D), Vector3(side * (CANAL_HALF_W + 0.8), -2.1, 0.0), mat_embank)
		_tbs(base, Vector3(0.32, 0.65, SLAB_D - 2.0), Vector3(side * (CANAL_HALF_W - 0.04), -0.82, 0.0), mat_wet_line, false)
		# 河岸压顶条在 4 座跨河桥口分段收口，绝不横切桥面双黄线
		for cp_seg in [[-242.0, -167.2], [-152.8, -87.2], [-72.8, 72.8], [87.2, 152.8], [167.2, 242.0]]:
			var za_c: float = float(cp_seg[0])
			var zb_c: float = float(cp_seg[1])
			_tbs(base, Vector3(0.52, 0.42, zb_c - za_c), Vector3(side * (CANAL_HALF_W + 0.35), 0.52, (za_c + zb_c) * 0.5), _mat_trim_light, false)
		# 沙盘外侧深灰包边路缘
		_tbs(base, Vector3(2.2, 1.2, SLAB_D + 2.0), Vector3(side * (SLAB_W * 0.5 + 0.5), -0.25, 0.0), mat_plinth_rim, false)
	for z_end in [-1.0, 1.0]:
		for s_end in [-1.0, 1.0]:
			var bx_e: float = s_end * (CANAL_HALF_W + bank_w * 0.5)
			_tbs(base, Vector3(bank_w + 1.2, 1.2, 2.2), Vector3(bx_e, -0.25, z_end * (SLAB_D * 0.5 + 0.5)), mat_plinth_rim, false)

	# 运河底托板（封闭底部形成完整悬浮体块）
	_add_box(base, Vector3(CANAL_HALF_W * 2.0 + 4.0, SLAB_H - 4.6, SLAB_D), Vector3(0.0, -(SLAB_H + 4.6) * 0.5, 0.0), mat_slab_side)
	# 悬浮基座底部暗色收边裙座
	_add_box(base, Vector3(SLAB_W - 8.0, 3.2, SLAB_D - 8.0), Vector3(0.0, -SLAB_H - 1.6, 0.0), mat_plinth_rim)

	# 中央镜面运河水体（根治右下月光镜面炫白：提高粗糙度、限制高光、深邃靛蓝夜水 + 白昼浅滩渐变与波纹）
	var water_mesh: PlaneMesh = PlaneMesh.new()
	water_mesh.size = Vector2(CANAL_HALF_W * 2.0, SLAB_D - 2.0)
	water_mesh.subdivide_width = 8
	water_mesh.subdivide_depth = 32
	var water_mi: MeshInstance3D = MeshInstance3D.new()
	water_mi.mesh = water_mesh
	water_mi.position = Vector3(0.0, -0.88, 0.0)
	var sh: Shader = Shader.new()
	_water_shader = sh
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform float u_night : hint_range(0.0, 1.0) = 0.0;
uniform float u_dusk : hint_range(0.0, 1.0) = 0.0;
float w_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float w_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(w_hash(i), w_hash(i + vec2(1.0, 0.0)), f.x), mix(w_hash(i + vec2(0.0, 1.0)), w_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec2 w_rot(vec2 p, float a) {
	return vec2(cos(a) * p.x - sin(a) * p.y, sin(a) * p.x + cos(a) * p.y);
}
void fragment() {
	// 世界尺度坐标（运河 35 × 494）+ 三层旋转值噪声水波（17°/61°/113°、无理数比例），彻底消除远景规则人字纹
	vec2 wp = UV * vec2(35.0, 494.0);
	float far_k = clamp(length(fwidth(wp)) * 0.55 - 0.15, 0.0, 1.0);
	float n1 = w_noise(w_rot(wp, 0.297) * 0.42 + vec2(TIME * 0.21, TIME * 0.13));
	float n2 = w_noise(w_rot(wp, 1.065) * 0.68 - vec2(TIME * 0.17, TIME * 0.26));
	float n3 = w_noise(w_rot(wp, 1.972) * 1.01 + vec2(TIME * 0.31, -TIME * 0.09));
	float rip = mix(n1 * 0.45 + n2 * 0.33 + n3 * 0.22, 0.5, far_k);
	float bank_dist = 0.5 - abs(UV.x - 0.5);
	float bank_ao = mix(0.70, 1.0, smoothstep(0.015, 0.14, bank_dist));
	float shallow = 1.0 - smoothstep(0.04, 0.24, bank_dist);
	// 低饱和岩青水色（sRGB ≈ #688F92 → #82A6A6）
	vec3 col_day = mix(vec3(0.130, 0.275, 0.290), vec3(0.200, 0.365, 0.370), rip * 0.55 + shallow * 0.45);
	vec3 col_dusk = mix(vec3(0.09, 0.17, 0.21), vec3(0.15, 0.23, 0.27), rip);
	vec3 col_night = mix(vec3(0.050, 0.100, 0.155), vec3(0.075, 0.140, 0.205), rip);
	vec3 c = u_night < 0.5 ? mix(col_day, col_dusk, u_night * 2.0) : mix(col_dusk, col_night, (u_night - 0.5) * 2.0);
	c *= bank_ao;
	float f_r = length(vec2((UV.x - 0.5) * 35.0, (UV.y - 0.5) * 490.0));
	float f_ring = sin(f_r * 1.6 - TIME * 2.2) * exp(-f_r * 0.085) * 0.5 + 0.5;
	float f_foam = smoothstep(13.0, 9.2, f_r) * (0.35 + 0.35 * rip);
	c = mix(c, vec3(0.72, 0.86, 0.90), f_foam * (1.0 - u_night * 0.65));
	float edge_rim = smoothstep(0.39, 0.50, abs(UV.x - 0.5));
	float n_mask = smoothstep(0.24, 0.84, u_night);
	float warm_band = pow(max(0.0, sin(UV.y * 36.0 + sin(TIME * 0.95 + UV.x * 12.0) * 0.85)), 4.0) * smoothstep(0.10, 0.46, abs(UV.x - 0.5));
	vec3 refl_glow = vec3(0.95, 0.66, 0.30) * warm_band * 0.30 + vec3(0.28, 0.64, 0.82) * f_ring * exp(-f_r * 0.07) * 0.30;
	vec3 sub_blue = vec3(0.10, 0.26, 0.40) * edge_rim * 0.30 + vec3(0.02, 0.05, 0.09);
	ALBEDO = c;
	// 程序化双频波纹法线扰动（近景运河水面呈现真实微光水波，告别死板镜面烤漆感）
	float e = 0.35;
	vec2 rp1 = w_rot(wp, 0.297) * 0.42 + vec2(TIME * 0.21, TIME * 0.13);
	vec2 rp2 = w_rot(wp, 1.065) * 0.68 - vec2(TIME * 0.17, TIME * 0.26);
	float gx = (w_noise(rp1 + vec2(e, 0.0)) - n1) * 0.55 + (w_noise(rp2 + vec2(e, 0.0)) - n2) * 0.45;
	float gz = (w_noise(rp1 + vec2(0.0, e)) - n1) * 0.55 + (w_noise(rp2 + vec2(0.0, e)) - n2) * 0.45;
	float nx_w = gx * 0.55 * (1.0 - far_k) * (1.0 - 0.55 * n_mask);
	float nz_w = gz * 0.55 * (1.0 - far_k) * (1.0 - 0.55 * n_mask);
	NORMAL = normalize(NORMAL + TANGENT * nx_w + BINORMAL * nz_w);
	ROUGHNESS = mix(0.13, 0.30, n_mask) + far_k * 0.10;
	METALLIC = mix(0.20, 0.08, n_mask);
	SPECULAR = mix(0.48, 0.15, n_mask);
	// 夜间菲涅尔边光 + 月光底色，让上游河道轮廓可辨
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	sub_blue += vec3(0.035, 0.060, 0.095) + vec3(0.06, 0.09, 0.14) * fres;
	EMISSION = (sub_blue + refl_glow) * (n_mask * 0.95 + u_dusk * 0.28);
}
"""
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = sh
	water_mi.material_override = _water_mat
	base.add_child(water_mi)

	# 24 段抛物线悬岛双端飞瀑 + 水雾幕帘（克制通透蓝白水丝）
	var wf_sh: Shader = Shader.new()
	_waterfall_shader = wf_sh
	wf_sh.code = """
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
uniform float u_night : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float s1 = sin(UV.x * 42.0 + sin(UV.y * 10.0 - TIME * 4.4) * 1.1) * 0.5 + 0.5;
	float s2 = sin(UV.x * 74.0 - UV.y * 14.0 + TIME * 6.0) * 0.5 + 0.5;
	float streak = s1 * 0.60 + s2 * 0.40;
	float edge_fade = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float bot_fade = 1.0 - smoothstep(0.52, 1.0, UV.y);
	float foam_top = pow(clamp(1.0 - UV.y, 0.0, 1.0), 18.0);
	vec3 col = mix(vec3(0.08, 0.38, 0.64), vec3(0.68, 0.88, 0.96), streak * 0.62 + foam_top * 0.65);
	ALBEDO = col;
	EMISSION = col * smoothstep(0.28, 0.86, u_night) * 0.62;
	ALPHA = clamp((0.24 + streak * 0.48 + foam_top * 0.38) * edge_fade * bot_fade, 0.0, 0.84);
}
"""
	_waterfall_mat = ShaderMaterial.new()
	_waterfall_mat.shader = wf_sh
	var wf_curved: ArrayMesh = _make_parabolic_waterfall_mesh(CANAL_HALF_W * 1.92, 128.0, 15.0, 24)
	var mist_mat: StandardMaterial3D = StandardMaterial3D.new()
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.albedo_color = Color(0.66, 0.86, 0.96, 0.11)
	mist_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mist_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for wf_side in [-1.0, 1.0]:
		var wf_mi: MeshInstance3D = MeshInstance3D.new()
		wf_mi.mesh = wf_curved
		wf_mi.position = Vector3(0.0, -0.88, wf_side * (SLAB_D * 0.5 - 0.5))
		if wf_side < 0.0:
			wf_mi.rotation.y = PI
		wf_mi.material_override = _waterfall_mat
		wf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base.add_child(wf_mi)
		var mist_mi: MeshInstance3D = MeshInstance3D.new()
		mist_mi.mesh = wf_curved
		mist_mi.position = Vector3(0.0, -0.88, wf_side * (SLAB_D * 0.5 - 2.0))
		if wf_side < 0.0:
			mist_mi.rotation.y = PI
		mist_mi.scale = Vector3(1.06, 0.90, 0.86)
		mist_mi.material_override = mist_mat
		mist_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base.add_child(mist_mi)

	# 夜景深空精细星辰穹顶（680 颗细腻微星，告别稀疏大白点）
	var star_mm: MultiMesh = MultiMesh.new()
	star_mm.transform_format = MultiMesh.TRANSFORM_3D
	star_mm.mesh = _unit_sphere_mesh
	var star_cnt: int = 680
	star_mm.instance_count = star_cnt
	var srng: RandomNumberGenerator = RandomNumberGenerator.new()
	srng.seed = 987654
	for si in range(star_cnt):
		var theta: float = srng.randf_range(0.0, TAU)
		var elev_y: float = srng.randf_range(-200.0, 480.0)
		var rad: float = srng.randf_range(580.0, 880.0)
		var sc: float = srng.randf_range(0.42, 1.18)
		var xf: Transform3D = Transform3D(Basis().scaled(Vector3(sc, sc, sc)), Vector3(cos(theta) * rad, elev_y, sin(theta) * rad))
		star_mm.set_instance_transform(si, xf)
	_starfield_mi = MultiMeshInstance3D.new()
	_starfield_mi.multimesh = star_mm
	_starfield_mi.material_override = _mat_star
	_starfield_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.add_child(_starfield_mi)

	# 道路网：4 条南北主干道 + 7 条东西横街（跨运河段通过桥梁衔接，配备路缘石、分段双黄中线、车道虚线与外侧道口斑马线）
	for rx in ROAD_XS:
		_add_box(base, Vector3(11.0, 0.22, SLAB_D - 8.0), Vector3(rx, 0.11, 0.0), _mat_asphalt)
		# 两侧精致石材路缘石边条
		_tbs(base, Vector3(0.45, 0.30, SLAB_D - 8.0), Vector3(rx - 5.65, 0.15, 0.0), _mat_trim_light, false)
		_tbs(base, Vector3(0.45, 0.30, SLAB_D - 8.0), Vector3(rx + 5.65, 0.15, 0.0), _mat_trim_light, false)
		# 分段中轴双黄线（精准止于每个十字路口停止线外，绝不在路口中央交叉！）
		if absf(rx) < 120.0:
			for seg_i in range(ROAD_ZS.size() - 1):
				var z_a: float = ROAD_ZS[seg_i] + 10.6
				var z_b: float = ROAD_ZS[seg_i + 1] - 10.6
				var seg_len: float = z_b - z_a
				if seg_len > 4.0:
					var z_mid: float = (z_a + z_b) * 0.5
					for ys in [-0.24, 0.24]:
						_tbs(base, Vector3(0.16, 0.05, seg_len), Vector3(rx + ys, 0.24, z_mid), _mat_safety_yellow, false)
		else:
			for z_dash in range(-228, 232, 18):
				var in_cross: bool = false
				for cz_chk in ROAD_ZS:
					if absf(float(z_dash) - cz_chk) < 11.0:
						in_cross = true
						break
				if not in_cross:
					_tbs(base, Vector3(0.46, 0.05, 7.2), Vector3(rx, 0.24, float(z_dash)), _mat_road_mark, false)

	for rz in ROAD_ZS:
		var is_bridge: bool = rz in BRIDGE_ZS
		if is_bridge:
			_add_box(base, Vector3(SLAB_W - 12.0, 0.26, 11.0), Vector3(0.0, 0.28, rz), _mat_asphalt)
			# 分段东西跨河大桥双黄中线（在南北大道交叉口自动断开，抬高至桥面沥青上沿 0.43 绝不被步道遮断）
			for x_span in [[-155.0, -106.6], [-85.4, 85.4], [106.6, 155.0]]:
				var xa: float = float(x_span[0])
				var xb: float = float(x_span[1])
				for ys_b in [-0.22, 0.22]:
					_tbs(base, Vector3(xb - xa, 0.05, 0.16), Vector3((xa + xb) * 0.5, 0.43, rz + ys_b), _mat_safety_yellow, false)
			# 跨河白色桥体护栏、发光桥柱灯与桥墩
			_add_box(base, Vector3(CANAL_HALF_W * 2.0 + 4.0, 1.4, 14.0), Vector3(0.0, -0.55, rz), mat_walk)
			for rail_s in [-1.0, 1.0]:
				_add_box(base, Vector3(CANAL_HALF_W * 2.0 + 4.0, 1.3, 0.7), Vector3(0.0, 0.85, rz + rail_s * 6.6), mat_walk)
				for bx_p in [-18.0, -6.0, 6.0, 18.0]:
					_tbs(base, Vector3(0.45, 2.2, 0.45), Vector3(bx_p, 1.8, rz + rail_s * 6.6), _mat_dark_iron, false)
					_sph(base, 0.55, Vector3(bx_p, 3.1, rz + rail_s * 6.6), _mat_lamp_bulb)
			for pier_x in [-11.0, 11.0]:
				_add_box(base, Vector3(2.4, 4.5, 11.0), Vector3(pier_x, -2.9, rz), mat_embank)
		else:
			# 东西两岸各自断开于运河边
			var seg_w: float = SLAB_W * 0.5 - CANAL_HALF_W - 8.0
			for side in [-1.0, 1.0]:
				var cx: float = side * (CANAL_HALF_W + 4.0 + seg_w * 0.5)
				_add_box(base, Vector3(seg_w, 0.22, 10.5), Vector3(cx, 0.11, rz), _mat_asphalt)
				for x_dash in range(-int(seg_w * 0.44), int(seg_w * 0.45), 18):
					_tbs(base, Vector3(6.8, 0.05, 0.42), Vector3(cx + float(x_dash), 0.24, rz), _mat_road_mark, false)

	# 沿河亲水石柱铁艺护栏（在 4 座跨河桥口精准断开，绝不横穿桥面阻挡车流与行人）
	var rail_spans: Array = [[-242.0, -167.2], [-152.8, -87.2], [-72.8, 72.8], [87.2, 152.8], [167.2, 242.0]]
	for rail_side in [-1.0, 1.0]:
		var rail_x: float = rail_side * (CANAL_HALF_W + 0.52)
		for rs_seg in rail_spans:
			var za_r: float = float(rs_seg[0])
			var zb_r: float = float(rs_seg[1])
			var rlen: float = zb_r - za_r
			var zmid_r: float = (za_r + zb_r) * 0.5
			_tbs(base, Vector3(0.14, 0.12, rlen), Vector3(rail_x, 1.48, zmid_r), _mat_dark_iron, false)
			_tbs(base, Vector3(0.12, 0.10, rlen), Vector3(rail_x, 1.02, zmid_r), _mat_dark_iron, false)
		for pz_r in range(-232, 236, 16):
			var on_bridge: bool = false
			for br_z in BRIDGE_ZS:
				if absf(float(pz_r) - br_z) < 8.5:
					on_bridge = true
					break
			if not on_bridge:
				_tbs(base, Vector3(0.46, 1.32, 0.46), Vector3(rail_x, 0.96, float(pz_r)), _mat_trim_light, false)

	# 斑马线与红绿灯信号杆（覆盖全部核心与外环路口）
	for rx in [-96.0, 96.0]:
		for rz in [-160.0, -80.0, 0.0, 80.0, 160.0]:
			for stripe in range(-3, 4):
				_tbs(base, Vector3(0.85, 0.08, 3.2), Vector3(rx + float(stripe) * 1.45, 0.24, rz + 7.4), _mat_road_mark, false)
				_tbs(base, Vector3(0.85, 0.08, 3.2), Vector3(rx + float(stripe) * 1.45, 0.24, rz - 7.4), _mat_road_mark, false)
				_tbs(base, Vector3(3.2, 0.08, 0.85), Vector3(rx + 7.4, 0.24, rz + float(stripe) * 1.45), _mat_road_mark, false)
				_tbs(base, Vector3(3.2, 0.08, 0.85), Vector3(rx - 7.4, 0.24, rz + float(stripe) * 1.45), _mat_road_mark, false)
			_tbs(base, Vector3(10.0, 0.07, 0.45), Vector3(rx, 0.24, rz + 9.8), _mat_road_mark, false)
			_tbs(base, Vector3(10.0, 0.07, 0.45), Vector3(rx, 0.24, rz - 9.8), _mat_road_mark, false)
			# 精致十字路口信号灯悬臂杆 + 微光红/绿信号灯箱
			var sig_x: float = rx + (6.6 if rx < 0.0 else -6.6)
			var sig_z: float = rz + 6.6
			_tbs(base, Vector3(0.24, 5.4, 0.24), Vector3(sig_x, 2.7, sig_z), _mat_dark_iron, false)
			_tbs(base, Vector3(2.8, 0.20, 0.20), Vector3(sig_x + (-1.3 if rx < 0.0 else 1.3), 5.2, sig_z), _mat_dark_iron, false)
			var is_green_phase: bool = (int(absf(rz)) / 80) % 2 == 0
			_tbs(base, Vector3(0.58, 1.05, 0.36), Vector3(sig_x + (-2.2 if rx < 0.0 else 2.2), 5.05, sig_z), _mat_dark_iron, false)
			_tbs(base, Vector3(0.32, 0.32, 0.42), Vector3(sig_x + (-2.2 if rx < 0.0 else 2.2), 5.24 if is_green_phase else 4.86, sig_z), _mat_mint_glow if is_green_phase else _mat_beacon_red, false)

	for rx_o in [-166.0, 166.0]:
		for rz_o in [-160.0, -80.0, 80.0, 160.0]:
			for stripe_o in range(-2, 3):
				_tbs(base, Vector3(0.82, 0.07, 2.8), Vector3(rx_o + float(stripe_o) * 1.65, 0.24, rz_o + 7.2), _mat_road_mark, false)
				_tbs(base, Vector3(0.82, 0.07, 2.8), Vector3(rx_o + float(stripe_o) * 1.65, 0.24, rz_o - 7.2), _mat_road_mark, false)

	# 静态高清路标与水系标识锚点（中关村科技城真实地理轴线，精准贴合桥面/路口/水心中心线）
	_static_label_anchors = [
		{"kind": "landmark_public", "id": -10, "title": "中关村数字水幕岛", "sub": "白石桥科创中轴", "world_pos": Vector3(0.0, 6.4, 0.0), "mid_pos": Vector3(0.0, 2.2, 0.0), "priority": 1},
		{"kind": "street", "id": -11, "title": "白石桥运河", "sub": "创业大街滨水廊", "world_pos": Vector3(0.0, 0.6, -42.0), "priority": 0},
		{"kind": "street", "id": -12, "title": "中关村大街", "sub": "科创总部中轴 · 天桥", "world_pos": Vector3(-96.0, 1.0, 0.0), "priority": 0},
		{"kind": "street", "id": -13, "title": "海淀电子一条街", "sub": "电子城商贸大道 · 天桥", "world_pos": Vector3(96.0, 1.0, 0.0), "priority": 0},
		{"kind": "street", "id": -14, "title": "学院路科研桥", "sub": "高校院所创新带", "world_pos": Vector3(14.0, 1.4, -160.0), "priority": 0},
		{"kind": "street", "id": -15, "title": "知春路科创桥", "sub": "软件与智算南环", "world_pos": Vector3(0.0, 1.4, 160.0), "priority": 0},
	]

	# 沿河亲水步道长椅（靠背明确置于外侧、座面朝向运河水景）+ 下沉式地下车库/隧道斜坡入口
	for bz_bench in range(-196, 200, 48):
		for b_side in [-1.0, 1.0]:
			_tbs(base, Vector3(0.95, 0.36, 3.2), Vector3(b_side * (CANAL_HALF_W + 4.75), 0.58, float(bz_bench)), _mat_timber, false)
			_tbs(base, Vector3(0.22, 0.78, 3.2), Vector3(b_side * (CANAL_HALF_W + 5.28), 1.12, float(bz_bench)), _mat_dark_iron, false)
	# 下沉式地下通道/车库入口（东岸运河大道 Z=+120 路旁）
	var ramp_x: float = 34.0
	var ramp_z: float = 122.0
	_tbs(base, Vector3(8.6, 0.4, 20.0), Vector3(ramp_x, 0.16, ramp_z), _mat_asphalt, false)
	_tbs(base, Vector3(7.4, 0.35, 16.0), Vector3(ramp_x, -1.2, ramp_z + 1.0), _mat_asphalt, false, Vector3(0.22, 0.0, 0.0))
	for rsx in [-1.0, 1.0]:
		_tbs(base, Vector3(0.65, 1.6, 19.5), Vector3(ramp_x + rsx * 4.2, 0.85, ramp_z), mat_walk, true)
	_tbs(base, Vector3(9.2, 2.2, 5.0), Vector3(ramp_x, 1.2, ramp_z - 7.5), mat_walk, true)
	_tbs(base, Vector3(7.2, 0.32, 0.45), Vector3(ramp_x, 1.8, ramp_z - 4.9), _mat_led_gold, false)
	_tbs(base, Vector3(0.45, 0.32, 12.0), Vector3(ramp_x, 0.35, ramp_z + 1.0), _mat_led_gold, false)

	# 沿河与全城大道双臂红旗路灯 + 茂密多簇林荫行道树 + 温暖地面光晕圈
	var pool_quad: PlaneMesh = PlaneMesh.new()
	pool_quad.size = Vector2(24.0, 24.0)
	var pool_pts: Array[Vector3] = []
	var curb_tree_pts: Array = []
	var kiosk_zs_lamp: Array[float] = [-116.0, -40.0, 40.0, 116.0]
	for rz_l in range(-218, 222, 32):
		for lx in [-22.5, 22.5, -89.5, 89.5, -159.0, 159.0]:
			var skip_lamp: bool = false
			if absf(lx) < 30.0:
				for kz_chk in kiosk_zs_lamp:
					if absf(float(rz_l) - kz_chk) <= 8.0:
						skip_lamp = true
						break
				for bz_chk in BRIDGE_ZS:
					if absf(float(rz_l) - bz_chk) < 10.0:
						skip_lamp = true
						break
			if skip_lamp:
				continue
			_tbs(base, Vector3(0.36, 7.6, 0.36), Vector3(lx, 3.8, float(rz_l)), _mat_dark_iron, false)
			_tbs(base, Vector3(2.2, 0.22, 0.22), Vector3(lx, 7.45, float(rz_l)), _mat_dark_iron, false)
			_sph(base, 0.56, Vector3(lx - 1.05, 7.4, float(rz_l)), _mat_lamp_bulb)
			_sph(base, 0.56, Vector3(lx + 1.05, 7.4, float(rz_l)), _mat_lamp_bulb)
			# 中关村智慧路灯双面科创道旗（科研与总部主轴为科技青蓝+香槟金，告别文旅小镇满街大红旗）
			var flag_m_a: Material = _mat_trim_blue if (lx < 0.0 or rz_l < -60) else _mat_trim_bronze
			var flag_m_b: Material = _mat_canal_rim if (lx < 0.0 or rz_l < -60) else _mat_led_gold
			_tbs(base, Vector3(1.18, 2.10, 0.12), Vector3(lx + 0.82, 5.25, float(rz_l)), flag_m_a, false)
			_tbs(base, Vector3(1.18, 2.10, 0.12), Vector3(lx - 0.82, 5.25, float(rz_l)), flag_m_a, false)
			_tbs(base, Vector3(1.22, 0.24, 0.16), Vector3(lx + 0.82, 6.22, float(rz_l)), flag_m_b, false)
			_tbs(base, Vector3(1.22, 0.24, 0.16), Vector3(lx - 0.82, 6.22, float(rz_l)), flag_m_b, false)
			pool_pts.append(Vector3(lx, 0.28, float(rz_l)))
			# 路灯中点错落种植茂密行道树（避开东西横街路口）
			var tree_z: float = float(rz_l) + 16.0
			var near_cross: bool = false
			for cr_z in ROAD_ZS:
				if absf(tree_z - cr_z) < 12.0:
					near_cross = true
					break
			if not near_cross and absf(tree_z) < 226.0:
				var tx_off: float = (3.4 if lx > 0.0 else -3.4) if absf(lx) < 30.0 else (0.0)
				curb_tree_pts.append(Vector3(lx + tx_off, 0.32, tree_z))
	_scatter_lot_trees(base, curb_tree_pts)

	# 参考千人小镇 4 座主干道十字路口高杆泛光灯塔（18.5u 铁塔 + 8 头放射灯盘 + 42x42 大型路口光晕）
	var hm_pool_quad: PlaneMesh = PlaneMesh.new()
	hm_pool_quad.size = Vector2(42.0, 42.0)
	for hmx in [-96.0, 96.0]:
		for hmz in [-80.0, 80.0]:
			var px_m: float = hmx + (7.5 if hmx < 0.0 else -7.5)
			var pz_m: float = hmz + (7.5 if hmz < 0.0 else -7.5)
			_cyl(base, 0.36, 18.5, Vector3(px_m, 9.25, pz_m), _mat_dark_iron, true)
			_cyl(base, 1.65, 0.45, Vector3(px_m, 18.6, pz_m), _mat_dark_iron, false)
			for hi in range(8):
				var ha: float = float(hi) * TAU / 8.0
				_sph(base, 0.46, Vector3(px_m + cos(ha) * 1.55, 18.4, pz_m + sin(ha) * 1.55), _mat_lamp_bulb)
			var hmp: MeshInstance3D = MeshInstance3D.new()
			hmp.mesh = hm_pool_quad
			hmp.position = Vector3(hmx, 0.30, hmz)
			hmp.material_override = _mat_lamp_pool
			hmp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			base.add_child(hmp)

	# 中关村大街 & 海淀电子街 2 座钢架玻璃过街天桥（标志性海龙/鼎好/中关村桥立体人行连廊）
	_build_zgc_skybridges(base)

	# 参考千人小镇：路面导向箭头、4 座带暖光雨棚与长椅的公交候车亭、运河桥暖光串灯与街道微家具（单车停放架/花箱/邮筒）
	_build_road_arrows(base)
	_build_bus_shelters(base, pool_pts)
	_build_bridge_string_lights(base)
	_build_street_furniture(base)

	# 运河两岸创业大街玻璃创客展廊 + 夜景建筑实光洗墙
	_build_river_night_market(base, pool_pts)
	_build_night_uplights(base)

	var pool_mm: MultiMesh = MultiMesh.new()
	pool_mm.transform_format = MultiMesh.TRANSFORM_3D
	pool_mm.mesh = pool_quad
	pool_mm.instance_count = pool_pts.size()
	for pi in range(pool_pts.size()):
		pool_mm.set_instance_transform(pi, Transform3D(Basis.IDENTITY, pool_pts[pi]))
	var pool_mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	pool_mi.multimesh = pool_mm
	pool_mi.material_override = _mat_lamp_pool
	pool_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.add_child(pool_mi)

	# 中央运河音乐喷泉岛（X=0, Z=0）
	_build_central_fountain(base)
	_batch_end()


func _add_road_arrow(parent: Node3D, cx: float, cz: float, heading: float, y_pos: float = 0.25) -> void:
	# 参考千人小镇 city-transit.js：路面白色导向箭头（箭杆 + 双侧 38° 翼片）
	var c: float = cos(heading)
	var s: float = sin(heading)
	_tbs(parent, Vector3(0.32, 0.04, 3.1), Vector3(cx, y_pos, cz), _mat_road_mark, false, Vector3(0.0, heading, 0.0))
	for wing_s in [-1.0, 1.0]:
		var lx: float = wing_s * 0.42
		var lz: float = 0.96
		var wx: float = cx + lx * c + lz * s
		var wz: float = cz - lx * s + lz * c
		_tbs(parent, Vector3(0.28, 0.04, 1.35), Vector3(wx, y_pos, wz), _mat_road_mark, false, Vector3(0.0, heading - wing_s * 0.64, 0.0))


func _build_road_arrows(parent: Node3D) -> void:
	# 严格匹配中国右侧通行规则：南行(+Z)走西侧车道(-2.4)，北行(-Z)走东侧车道(+2.4)，东行(+X)走南侧车道(+2.4)，西行(-X)走北侧车道(-2.4)
	for rx in [-96.0, 96.0]:
		for rz in [-160.0, -80.0, 0.0, 80.0, 160.0]:
			_add_road_arrow(parent, rx - 2.4, rz - 15.5, 0.0, 0.25)
			_add_road_arrow(parent, rx + 2.4, rz + 15.5, PI, 0.25)
	for bz in BRIDGE_ZS:
		for rx_b in [-96.0, 96.0]:
			_add_road_arrow(parent, rx_b - 16.0, bz + 2.4, PI * 0.5, 0.43)
			_add_road_arrow(parent, rx_b + 16.0, bz - 2.4, -PI * 0.5, 0.43)


func _build_bus_shelters(parent: Node3D, pool_pts: Array[Vector3]) -> void:
	# 4 座千人小镇风格有顶公交/出租候车亭（分布在南北主干道中段无遮挡人行道：暖木顶棚 + 檐底照明条 + 实木候车长椅 + 站牌灯箱 + 黄色 BUS 停靠框）
	var spots: Array = [
		{"x": -102.8, "z": -120.0, "face": 1.0},
		{"x": -102.8, "z": 120.0, "face": 1.0},
		{"x": 102.8, "z": -120.0, "face": -1.0},
		{"x": 102.8, "z": 120.0, "face": -1.0},
	]
	for sp in spots:
		var sx: float = float(sp["x"])
		var sz: float = float(sp["z"])
		var face: float = float(sp["face"])
		# 抬升象牙石候车站台 + 4 根深铁支承柱与石墩
		_tbs(parent, Vector3(2.25, 0.28, 10.6), Vector3(sx, 0.28, sz), _mat_trim_light, false)
		for pz_c in [-4.5, -1.5, 1.5, 4.5]:
			_tbs(parent, Vector3(0.18, 3.65, 0.18), Vector3(sx - face * 0.78, 2.22, sz + pz_c), _mat_dark_iron, true)
			_tbs(parent, Vector3(0.36, 0.22, 0.36), Vector3(sx - face * 0.78, 0.52, sz + pz_c), _mat_trim_light, false)
		# 悬挑象牙顶棚 + 暖木底衬 + 檐前青蓝饰带 + 顶底夜间高可见暖光灯条（入夜照亮站台与长椅）
		_tbs(parent, Vector3(2.35, 0.28, 11.0), Vector3(sx + face * 0.08, 4.12, sz), _mat_trim_light, true)
		_tbs(parent, Vector3(2.15, 0.10, 10.6), Vector3(sx + face * 0.08, 3.94, sz), _mat_timber, false)
		_tbs(parent, Vector3(0.14, 0.24, 11.05), Vector3(sx + face * 1.24, 4.12, sz), _mat_canal_rim, false)
		_tbs(parent, Vector3(0.16, 0.14, 10.2), Vector3(sx + face * 1.18, 3.92, sz), _mat_lamp_bulb, false)
		_tbs(parent, Vector3(0.28, 0.10, 9.6), Vector3(sx + face * 0.25, 3.86, sz), _mat_lamp_bulb, false)
		# 后侧挡风玻璃板 + 实木候车长椅 + 北侧路线灯箱立牌
		_tbs(parent, Vector3(0.12, 2.45, 7.6), Vector3(sx - face * 0.86, 1.92, sz - 0.6), _mat_skylight_glass, false)
		_tbs(parent, Vector3(0.76, 0.42, 5.2), Vector3(sx - face * 0.28, 0.64, sz - 0.6), _mat_timber, false)
		_tbs(parent, Vector3(0.14, 0.58, 5.2), Vector3(sx - face * 0.62, 1.05, sz - 0.6), _mat_dark_iron, false)
		_tbs(parent, Vector3(0.36, 2.75, 1.65), Vector3(sx - face * 0.15, 1.82, sz + 3.8), _mat_dark_iron, true)
		_tbs(parent, Vector3(0.42, 1.68, 1.28), Vector3(sx - face * 0.15, 2.08, sz + 3.8), _mat_lobby_glow, false)
		# 紧邻车道的黄色公交停靠框标线
		var bay_x: float = sx + face * 2.55
		_tbs(parent, Vector3(2.4, 0.05, 0.18), Vector3(bay_x, 0.25, sz - 6.2), _mat_safety_yellow, false)
		_tbs(parent, Vector3(2.4, 0.05, 0.18), Vector3(bay_x, 0.25, sz + 6.2), _mat_safety_yellow, false)
		for b_dash in range(-5, 6, 2):
			_tbs(parent, Vector3(0.16, 0.05, 1.2), Vector3(bay_x + face * 1.15, 0.25, sz + float(b_dash)), _mat_safety_yellow, false)
		pool_pts.append(Vector3(sx + face * 1.4, 0.30, sz))


func _build_bridge_string_lights(parent: Node3D) -> void:
	# 4 座跨河桥双侧弧垂暖光串灯（补齐暗铁悬链缆线 + 精准挂接至每根桥柱灯颈 y=2.84，零悬空漂移）
	var post_xs: Array[float] = [-18.0, -6.0, 6.0, 18.0]
	for bz in BRIDGE_ZS:
		for rail_s in [-1.0, 1.0]:
			var rz_l: float = bz + rail_s * 6.6
			for span_i in range(post_xs.size() - 1):
				var xa: float = post_xs[span_i]
				var xb: float = post_xs[span_i + 1]
				var prev_pt: Vector3 = Vector3(xa, 2.84, rz_l)
				for bi in range(1, 6):
					var f: float = float(bi) / 5.0
					var bx: float = lerpf(xa, xb, f)
					var sag: float = sin(f * PI) * 0.56
					var cur_pt: Vector3 = Vector3(bx, 2.84 - sag, rz_l)
					var seg_d: Vector3 = cur_pt - prev_pt
					var seg_len: float = seg_d.length()
					var seg_ang: float = atan2(seg_d.y, seg_d.x)
					_tbs(parent, Vector3(seg_len + 0.06, 0.06, 0.06), (prev_pt + cur_pt) * 0.5, _mat_dark_iron, false, Vector3(0.0, 0.0, seg_ang))
					if bi < 5:
						_sph(parent, 0.18, cur_pt - Vector3(0.0, 0.14, 0.0), _mat_string_bulb)
					prev_pt = cur_pt


func _build_street_furniture(parent: Node3D) -> void:
	# 6 组中关村停放单车架（每组 4 辆停放自行车 + U 型铁架）、路旁花箱、复古邮筒与垃圾桶
	var bike_rack_spots: Array = [
		Vector3(-29.8, 0.0, -124.0),
		Vector3(29.8, 0.0, -124.0),
		Vector3(-29.8, 0.0, -36.0),
		Vector3(29.8, 0.0, -36.0),
		Vector3(-29.8, 0.0, 44.0),
		Vector3(29.8, 0.0, 44.0),
	]
	var bike_mats: Array[Material] = [_mat_dark_iron, _mat_trim_blue, _mat_roof_warm, _mat_civic_roof_sage]
	for ri in range(bike_rack_spots.size()):
		var rp: Vector3 = bike_rack_spots[ri] as Vector3
		_tbs(parent, Vector3(2.8, 0.14, 7.6), Vector3(rp.x, 0.07, rp.z), _mat_trim_light, false)
		for bi in range(4):
			var bz_r: float = rp.z - 2.4 + float(bi) * 1.6
			# U 型停放铁架 + 停放自行车（双轮 + 斜车架 + 车把）
			_tbs(parent, Vector3(0.08, 0.65, 0.08), Vector3(rp.x - 0.95, 0.44, bz_r), _mat_metal_bright, false)
			_tbs(parent, Vector3(0.08, 0.65, 0.08), Vector3(rp.x + 0.95, 0.44, bz_r), _mat_metal_bright, false)
			_tbs(parent, Vector3(1.96, 0.08, 0.08), Vector3(rp.x, 0.76, bz_r), _mat_metal_bright, false)
			var bm: Material = bike_mats[(ri + bi) % bike_mats.size()]
			_cyl(parent, 0.36, 0.10, Vector3(rp.x - 0.62, 0.48, bz_r + 0.22), _mat_dark_iron, false, Vector3(PI * 0.5, 0.0, 0.0))
			_cyl(parent, 0.36, 0.10, Vector3(rp.x + 0.62, 0.48, bz_r + 0.22), _mat_dark_iron, false, Vector3(PI * 0.5, 0.0, 0.0))
			_tbs(parent, Vector3(1.24, 0.12, 0.10), Vector3(rp.x, 0.78, bz_r + 0.22), bm, false, Vector3(0.0, 0.0, 0.12))
			_tbs(parent, Vector3(0.10, 0.10, 0.66), Vector3(rp.x + 0.54, 1.12, bz_r + 0.22), _mat_metal_bright, false)

	# 沿河步道与主干道花箱 + 邮筒/分类垃圾桶（每处 3 件低模微景）
	for pz_f in [-172.0, -96.0, -24.0, 24.0, 96.0, 172.0]:
		for side_f in [-1.0, 1.0]:
			var fx: float = side_f * (CANAL_HALF_W + 7.2)
			_tbs(parent, Vector3(1.5, 0.62, 2.2), Vector3(fx, 0.68, pz_f), _mat_roof_warm, false)
			_tbs(parent, Vector3(1.22, 0.52, 1.92), Vector3(fx, 1.14, pz_f), _mat_hedge, false)
			_tbs(parent, Vector3(0.54, 0.96, 0.54), Vector3(fx, 0.86, pz_f + 1.85), _mat_civic_roof_sage, false)
			_tbs(parent, Vector3(0.58, 0.14, 0.58), Vector3(fx, 1.38, pz_f + 1.85), _mat_dark_iron, false)
	for post_pt in [Vector3(-102.6, 0.0, -112.8), Vector3(102.6, 0.0, -112.8), Vector3(-102.6, 0.0, 112.8), Vector3(102.6, 0.0, 112.8)]:
		var pp: Vector3 = post_pt as Vector3
		_cyl(parent, 0.34, 1.48, Vector3(pp.x, 0.96, pp.z), _mat_civic_roof_sage, false)
		_cyl(parent, 0.40, 0.18, Vector3(pp.x, 1.72, pp.z), _mat_safety_yellow, false)


func _make_parabolic_waterfall_mesh(width: float, drop_h: float, throw_z: float, segs: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var w0: float = float(i) / float(segs)
		var w1: float = float(i + 1) / float(segs)
		var y0: float = -drop_h * pow(w0, 1.55)
		var y1: float = -drop_h * pow(w1, 1.55)
		var z0: float = throw_z * sin(w0 * PI * 0.5)
		var z1: float = throw_z * sin(w1 * PI * 0.5)
		var hw0: float = width * 0.5 * (1.0 + 0.18 * w0 * w0)
		var hw1: float = width * 0.5 * (1.0 + 0.18 * w1 * w1)
		var p00: Vector3 = Vector3(-hw0, y0, z0)
		var p10: Vector3 = Vector3(hw0, y0, z0)
		var p01: Vector3 = Vector3(-hw1, y1, z1)
		var p11: Vector3 = Vector3(hw1, y1, z1)
		st.set_uv(Vector2(0.0, w0)); st.add_vertex(p00)
		st.set_uv(Vector2(1.0, w0)); st.add_vertex(p10)
		st.set_uv(Vector2(1.0, w1)); st.add_vertex(p11)
		st.set_uv(Vector2(0.0, w0)); st.add_vertex(p00)
		st.set_uv(Vector2(1.0, w1)); st.add_vertex(p11)
		st.set_uv(Vector2(0.0, w1)); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


func _build_zgc_skybridges(parent: Node3D) -> void:
	# 中关村标志性双座现代钢架玻璃过街天桥：净空 6.9u（远高于大巴 2.9u），错落分布于西大街中段与东电子街南段（俯瞰双桥皆清晰无遮挡）
	for sb in [{"x": -96.0, "z": -40.0, "accent": _mat_canal_rim}, {"x": 96.0, "z": 40.0, "accent": _mat_led_gold}]:
		var sx: float = float(sb["x"])
		var sz: float = float(sb["z"])
		var acc_m: Material = sb["accent"] as Material
		var span_w: float = 16.4
		var deck_y: float = 6.9
		# 主桥钢箱梁底板 + 银灰钢结构桁架护墙 + 通透蓝玻护栏 + 弧顶轻钢雨棚
		_tbs(parent, Vector3(span_w, 0.65, 4.4), Vector3(sx, deck_y, sz), _mat_dark_iron, true)
		_tbs(parent, Vector3(span_w + 0.4, 0.22, 4.65), Vector3(sx, deck_y + 0.36, sz), acc_m, false)
		for sz_side in [-1.0, 1.0]:
			var rail_z: float = sz + sz_side * 2.05
			_tbs(parent, Vector3(span_w - 0.6, 1.95, 0.22), Vector3(sx, deck_y + 1.32, rail_z), _mat_skylight_glass, false)
			_tbs(parent, Vector3(span_w, 0.26, 0.34), Vector3(sx, deck_y + 2.38, rail_z), _mat_metal_bright, false)
			for rib_i in range(-3, 4):
				_tbs(parent, Vector3(0.24, 3.35, 0.28), Vector3(sx + float(rib_i) * 2.4, deck_y + 2.02, rail_z), _mat_metal_bright, false)
		# 顶部流线遮雨檐 + 中央科技光带
		_tbs(parent, Vector3(span_w + 0.6, 0.32, 4.9), Vector3(sx, deck_y + 3.75, sz), _mat_dark_iron, true)
		_tbs(parent, Vector3(span_w - 0.8, 0.18, 0.42), Vector3(sx, deck_y + 3.96, sz), acc_m, false)
		# 双侧落地支撑墩与紧凑折返步梯塔（贴合人行道外缘，绝不侵入主干道车行线）
		for side_x in [-1.0, 1.0]:
			var px: float = sx + side_x * 7.55
			_tbs(parent, Vector3(1.15, deck_y, 3.6), Vector3(px, deck_y * 0.5, sz), _mat_trim_light, true)
			_tbs(parent, Vector3(1.45, deck_y + 1.2, 1.45), Vector3(px, (deck_y + 1.2) * 0.5, sz + 3.4), _mat_skylight_glass, true)
			_tbs(parent, Vector3(1.65, 0.32, 4.8), Vector3(px, deck_y + 0.3, sz + 1.8), _mat_metal_bright, false)
			_tbs(parent, Vector3(1.55, 0.28, 7.2), Vector3(px, deck_y * 0.52, sz + 6.4), _mat_trim_light, true, Vector3(0.68, 0.0, 0.0))


func _build_river_night_market(parent: Node3D, pool_pts: Array[Vector3]) -> void:
	# 中关村创业大街滨水创客展廊：现代深铁玻璃硬件体验舱 + 极客咖啡亭 + 科技蓝/琥珀金顶檐光带（取代古镇红灯笼夜市）
	var stall_zs: Array[float] = [-116.0, -40.0, 40.0, 116.0]
	for si in range(stall_zs.size()):
		var sz: float = stall_zs[si]
		for side in [-1.0, 1.0]:
			var sx: float = side * (CANAL_HALF_W + 4.4)
			var is_tech_blue: bool = (side < 0.0) or (si % 2 == 0)
			var accent_m: Material = _mat_canal_rim if is_tech_blue else _mat_led_gold
			# 简洁石材基台 + 深铁玻璃创客展示亭 + 悬挑铝塑平顶 + 发光科技顶眉
			_tbs(parent, Vector3(3.8, 0.42, 6.2), Vector3(sx, 0.60, sz), _mat_trim_light, false)
			_tbs(parent, Vector3(3.1, 2.75, 5.2), Vector3(sx, 2.18, sz), _mat_skylight_glass, true)
			_tbs(parent, Vector3(3.25, 1.55, 4.4), Vector3(sx - side * 0.08, 2.08, sz), _mat_lobby_glow, false)
			_tbs(parent, Vector3(4.2, 0.34, 6.4), Vector3(sx, 3.72, sz), _mat_dark_iron, true)
			_tbs(parent, Vector3(4.32, 0.20, 6.52), Vector3(sx, 3.92, sz), accent_m, false)
			for cx_s in [-1.65, 1.65]:
				for cz_s in [-2.65, 2.65]:
					_tbs(parent, Vector3(0.20, 3.25, 0.20), Vector3(sx + cx_s, 2.12, sz + cz_s), _mat_metal_bright, false)
			# 亭侧智慧电子导视灯箱柱（中关村创业大街标志性信息屏）
			var info_z: float = sz + 4.1
			_tbs(parent, Vector3(0.55, 2.85, 1.35), Vector3(sx - side * 0.4, 1.85, info_z), _mat_dark_iron, true)
			_tbs(parent, Vector3(0.62, 1.65, 1.05), Vector3(sx - side * 0.4, 2.15, info_z), accent_m, false)
			pool_pts.append(Vector3(sx, 0.32, sz))


func _build_night_uplights(parent: Node3D) -> void:
	# 8 组宽范围柔和夜景建筑洗墙灯（温暖照亮双子金塔、星河电子城、住宅石墙、广场与体育场）
	_night_lights.clear()
	var light_specs: Array = [
		{"pos": Vector3(-61.0, 26.0, -145.0), "col": Color("#FFCE86"), "range": 105.0, "e": 2.4}, # 双子金塔暖金洗墙
		{"pos": Vector3(61.0, 18.0, -40.0), "col": Color("#FFD6A0"), "range": 86.0, "e": 2.1},   # 硅街电子城暖橘外墙洗墙
		{"pos": Vector3(-61.0, 18.0, 120.0), "col": Color("#FFE0B0"), "range": 92.0, "e": 2.0},  # 科创广场纪念碑与摩天轮
		{"pos": Vector3(131.0, 22.0, 200.0), "col": Color("#E4F0FF"), "range": 88.0, "e": 2.2},  # 校园体育场泛光
		{"pos": Vector3(61.0, 28.0, -170.0), "col": Color("#9EC8F2"), "range": 96.0, "e": 1.9},  # 学院路蓝塔科研区
		{"pos": Vector3(-72.0, 20.0, 0.0), "col": Color("#FFE0B8"), "range": 96.0, "e": 1.8},    # 西岸中层暖石灰组团洗墙
		{"pos": Vector3(72.0, 20.0, 80.0), "col": Color("#FFE0B8"), "range": 96.0, "e": 1.7},    # 东岸商业与住宅暖光
		{"pos": Vector3(-118.0, 18.0, 40.0), "col": Color("#FFDAA8"), "range": 86.0, "e": 1.6},  # 西区工业园与社区暖光
	]
	for ls in light_specs:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.position = ls["pos"]
		ol.light_color = ls["col"]
		ol.omni_range = float(ls["range"])
		ol.omni_attenuation = 1.15
		ol.light_energy = 0.0
		ol.shadow_enabled = false
		ol.set_meta("base_energy", float(ls["e"]))
		parent.add_child(ol)
		_night_lights.append(ol)


func _build_central_fountain(parent: Node3D) -> void:
	var f_root: Node3D = Node3D.new()
	f_root.position = Vector3(0.0, -0.75, 0.0)
	parent.add_child(f_root)

	var mat_basin: StandardMaterial3D = _make_simple_mat(Color("#CFC8BC"), 0.80, 0.04)
	var mat_pool_dark: StandardMaterial3D = _make_simple_mat(Color("#1A3C4C"), 0.14, 0.25)
	_fountain_jet_mat = StandardMaterial3D.new()
	_fountain_jet_mat.albedo_color = Color(0.74, 0.90, 0.96, 0.56)
	_fountain_jet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fountain_jet_mat.roughness = 0.15
	_fountain_jet_mat.emission_enabled = true
	_fountain_jet_mat.emission = Color("#74D2EE")
	_fountain_jet_mat.emission_energy_multiplier = 0.0

	_cylb(f_root, 10.5, 1.1, Vector3(0.0, 0.35, 0.0), mat_basin)
	_cylb(f_root, 8.6, 1.22, Vector3(0.0, 0.42, 0.0), mat_pool_dark)
	_cylb(f_root, 4.2, 1.8, Vector3(0.0, 0.85, 0.0), mat_basin)
	# 水下环状柔光灯带（入夜映射出流光音乐喷泉水环）
	for li_f in range(16):
		var la_f: float = float(li_f) * TAU / 16.0
		_sph(f_root, 0.34, Vector3(cos(la_f) * 6.4, 0.95, sin(la_f) * 6.4), _mat_canal_rim if li_f % 2 == 0 else _mat_led_gold)

	# 锥形渐变水柱 + 雾化水花冠顶（告别平直短蓝圆柱）
	var plume_center: CylinderMesh = CylinderMesh.new()
	plume_center.top_radius = 0.22
	plume_center.bottom_radius = 0.95
	plume_center.height = 12.2
	plume_center.radial_segments = 20
	var plume_outer: CylinderMesh = CylinderMesh.new()
	plume_outer.top_radius = 0.12
	plume_outer.bottom_radius = 0.52
	plume_outer.height = 7.4
	plume_outer.radial_segments = 16

	_fountain_jets.clear()
	var c_jet: MeshInstance3D = MeshInstance3D.new()
	c_jet.mesh = plume_center
	c_jet.position = Vector3(0.0, 6.8, 0.0)
	c_jet.material_override = _fountain_jet_mat
	c_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f_root.add_child(c_jet)
	_fountain_jets.append(c_jet)
	_sph(f_root, 1.35, Vector3(0.0, 12.6, 0.0), _fountain_jet_mat)
	for i in range(12):
		var a: float = float(i) * TAU / 12.0
		var j: MeshInstance3D = MeshInstance3D.new()
		j.mesh = plume_outer
		j.position = Vector3(cos(a) * 5.0, 4.2, sin(a) * 5.0)
		j.rotation.z = -cos(a) * 0.32
		j.rotation.x = sin(a) * 0.32
		j.material_override = _fountain_jet_mat
		j.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f_root.add_child(j)
		_fountain_jets.append(j)

	# 科技城数字水幕双交叉银灰弧形拱环（环抱中央喷泉，强化中关村科技地标感）
	var arch_r: float = 10.2
	for arch_idx in range(2):
		var yaw_a: float = float(arch_idx) * (PI * 0.5) + PI * 0.25
		for seg_a in range(11):
			var t0: float = float(seg_a) / 10.0
			var phi: float = lerpf(-0.92, 0.92, t0)
			var r_h: float = sin(phi) * arch_r
			var r_y: float = 1.2 + cos(phi) * arch_r
			var p_arch: Vector3 = Vector3(cos(yaw_a) * r_h, r_y, sin(yaw_a) * r_h)
			_tbs(f_root, Vector3(0.44, 0.44, 2.15), p_arch, _mat_metal_bright if seg_a % 2 == 0 else _mat_canal_rim, false, Vector3(phi, yaw_a + PI * 0.5, 0.0))

	_fountain_light = OmniLight3D.new()
	_fountain_light.position = Vector3(0.0, 6.5, 0.0)
	_fountain_light.light_color = Color("#78D2F0")
	_fountain_light.omni_range = 34.0
	_fountain_light.light_energy = 0.0
	f_root.add_child(_fountain_light)


# ==============================================================================
# 24 个高密度街区建筑动态构建（随年代、我方入驻/升级、友商与筛选实时更新）
# ==============================================================================
func _compute_launch_hype_summary() -> Dictionary:
	if state == null:
		return {"active": false, "product_name": "", "mall_ids": [], "sig": "lh0", "count": 0}
	var hyped_names: Array[String] = []
	var best_name: String = ""
	var best_turn: int = -999
	for raw_p in state.own_products:
		var p: Dictionary = raw_p as Dictionary
		if bool(p.get("obsolete", false)):
			continue
		var hype_m: int = int(p.get("launch_hype_months", 0))
		var age_m: int = int(p.get("age_months", 99))
		var promo_t: int = int(p.get("last_launch_promo_turn", -99))
		var is_hot: bool = hype_m > 0 or age_m <= 2 or (state.turn_index - promo_t <= 2)
		if is_hot:
			var pnm: String = String(p.get("name", "自研新品"))
			hyped_names.append(pnm)
			var score_t: int = maxi(promo_t, state.turn_index - age_m)
			if best_name.is_empty() or score_t >= best_turn:
				best_turn = score_t
				best_name = pnm
	var has_expo: bool = (state.turn_index - state.last_expo_turn) < 2
	if hyped_names.is_empty() and not has_expo:
		return {"active": false, "product_name": "", "mall_ids": [], "sig": "lh0", "count": 0}
	if best_name.is_empty():
		best_name = "%s 展销盛典" % state.company_name
	var mall_ids: Array[int] = []
	for raw_s in state.owned_sites:
		var s: Dictionary = raw_s as Dictionary
		var mode_s: String = String(s.get("mode", ""))
		if mode_s == "land_only" or mode_s == "constructing":
			continue
		var r_s: String = String(s.get("role", ""))
		var z_s: String = String(s.get("zone_type", ""))
		var lid_s: int = int(s.get("landmark_id", -1))
		if lid_s >= 0 and (r_s == "store" or z_s == "mall"):
			if not mall_ids.has(lid_s):
				mall_ids.append(lid_s)
	if mall_ids.is_empty():
		mall_ids.append(0)
	mall_ids.sort()
	var mid_strs: PackedStringArray = PackedStringArray()
	for mid_v in mall_ids:
		mid_strs.append(str(mid_v))
	return {
		"active": true,
		"product_name": best_name,
		"mall_ids": mall_ids,
		"count": maxi(1, hyped_names.size()),
		"sig": "lh1:%s:%s:%d" % [best_name, ",".join(mid_strs), hyped_names.size() + (1 if has_expo else 0)],
	}


func _compute_build_signature() -> String:
	if state == null:
		return "none"
	var ad_sig: String = String(MarketSim.active_ad_summary(state).get("sig", "ad0"))
	var lh_sig: String = String(_compute_launch_hype_summary().get("sig", "lh0"))
	var parts: PackedStringArray = PackedStringArray([
		str(state.year),
		str(state.office_tier),
		state.company_name,
		_active_filter,
		ad_sig,
		lh_sig,
	])
	for s in state.owned_sites:
		var t_arr: Array = s.get("tenants", []) as Array
		parts.append("%d:%s:%s:%d:%d:%d" % [
			int(s.get("landmark_id", -1)), String(s.get("mode", "")), String(s.get("role", "")),
			int(s.get("level", 1)), int(s.get("build_months_left", 0)), t_arr.size()
		])
	var rkeys: Array = state.rival_sites.keys()
	rkeys.sort()
	for rk in rkeys:
		var rinfo: Dictionary = state.rival_sites.get(rk, {}) as Dictionary
		parts.append("rv:%s:%s" % [String(rk), String(rinfo.get("rival_name", ""))])
	return "|".join(parts)


func rebuild_buildings_if_needed(force: bool = false) -> void:
	if _buildings_root == null or data == null or state == null:
		return
	var sig: String = _compute_build_signature()
	if not force and sig == _last_build_sig:
		return
	_last_build_sig = sig

	_ferris_rotor = null
	_launch_spotlights.clear()
	_launch_balloons.clear()
	_launch_mall_centers.clear()
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for ch in _buildings_root.get_children():
		_buildings_root.remove_child(ch)
		if is_headless:
			_detach_meshes_recursive(ch)
		ch.free()
	if _batch_root != null:
		for chb in _batch_root.get_children():
			_batch_root.remove_child(chb)
			if is_headless:
				_detach_meshes_recursive(chb)
			chb.free()
	_landmark_boxes.clear()
	_map_label_anchors.clear()
	_ad_summary = MarketSim.active_ad_summary(state)
	_launch_summary = _compute_launch_hype_summary()

	var lm_by_id: Dictionary = {}
	for lm in data.landmarks:
		lm_by_id[int(lm["id"])] = lm

	var owned_by_id: Dictionary = {}
	for s in state.owned_sites:
		owned_by_id[int(s.get("landmark_id", -1))] = s

	var rival_by_id: Dictionary = {}
	for rk in state.rival_sites.keys():
		var rv_lid: int = int(rk)
		var rinfo: Dictionary = state.rival_sites.get(rk, {}) as Dictionary
		var rnm: String = String(rinfo.get("rival_name", "")).strip_edges()
		if rv_lid >= 0 and not rnm.is_empty():
			rival_by_id[rv_lid] = rnm

	_batch_begin(_buildings_root, _batch_root)
	for lot_i in range(LOT_TO_LANDMARK.size()):
		var lid: int = LOT_TO_LANDMARK[lot_i]
		var center: Vector3 = _lot_center(lot_i)
		if lid == -2:
			_batch_ghost = false
			_build_civic_plaza_lot(center)
			continue
		if lid == -3:
			_batch_ghost = false
			_build_campus_playground_lot(center)
			continue
		var lm: Dictionary = lm_by_id.get(lid, {})
		if lm.is_empty():
			continue
		var is_open: bool = EstateSim.is_landmark_open(lm, state.year)
		var owned_site: Dictionary = owned_by_id.get(lid, {})
		var is_owned: bool = not owned_site.is_empty()
		var is_land_only: bool = is_owned and String(owned_site.get("mode", "")) == "land_only"
		var is_constructing: bool = is_owned and String(owned_site.get("mode", "")) == "constructing"
		var is_vacant: bool = bool(lm.get("is_vacant_plot", false))
		var rival_name: String = String(rival_by_id.get(lid, ""))
		var tenant_names: PackedStringArray = PackedStringArray()
		if is_owned:
			var t_raw: Variant = owned_site.get("tenants", [])
			if t_raw is Array:
				for raw_tn in (t_raw as Array):
					tenant_names.append(String((raw_tn as Dictionary).get("name", "")).left(5))
		var dimmed: bool = false
		if _active_filter == "own" and not is_owned:
			dimmed = true
		elif _active_filter == "vacant" and not (is_vacant and not is_owned):
			dimmed = true
		elif _active_filter == "rival" and rival_name.is_empty():
			dimmed = true
		_batch_ghost = dimmed if is_open else (_active_filter != "all")

		var top_y: float = 16.0
		_current_lot_meta = {
			"id": lid,
			"full_name": String(lm.get("name", "")),
			"floors": int(lm.get("floors", 12)),
			"role": String(owned_site.get("role", "")),
			"mode": String(owned_site.get("mode", "")),
			"level": int(owned_site.get("level", 1)),
			"zone_type": String(lm.get("zone_type", "mixed")),
			"zone_label": String(lm.get("zone_label", "")),
			"buy_price": EstateSim.current_buy_price(lm, state.year),
			"rival_name": rival_name,
			"is_owned": is_owned,
			"is_hq": is_owned and String(owned_site.get("role", "")) == "hq",
			"is_vacant": is_vacant,
			"is_land_only": is_land_only,
			"is_constructing": is_constructing,
			"build_months_left": int(owned_site.get("build_months_left", 0)),
			"build_months_total": int(owned_site.get("build_months_total", 0)),
			"target_role": String(owned_site.get("target_role", "")),
			"tenant_names": "、".join(tenant_names),
			"open": is_open,
			"dimmed": dimmed,
		}
		if not is_open:
			if is_vacant:
				# 未来年代即将挂牌的储备地块：平整围栏生态储备绿地（不伪装成已建高楼）
				top_y = _build_future_reserve_lot(center, lot_i, _active_filter != "all")
			else:
				# 未竣工地标在早期年代呈现千人小镇式暖石灰多翼退台社区组团（干净石膏墙 + 真 3D 深窗洞与阳台）
				top_y = _build_terraced_community_lot(center, lot_i, _active_filter != "all")
		elif is_constructing:
			top_y = _build_constructing_lot(center, String(lm.get("name", "")), lm, owned_site, lot_i, dimmed)
		elif (is_vacant and not is_owned) or is_land_only:
			top_y = _build_vacant_reserve_lot(center, String(lm.get("name", "")), lot_i, dimmed, is_land_only)
		else:
			top_y = _build_landmark_architecture(center, lm, owned_site, rival_name, lot_i, dimmed)
		_current_lot_meta = {}

		var aabb: AABB = AABB(
			Vector3(center.x - LOT_W * 0.48, 0.0, center.z - LOT_D * 0.48),
			Vector3(LOT_W * 0.96, maxf(14.0, top_y + 4.0), LOT_D * 0.96)
		)
		_landmark_boxes[lid] = {
			"aabb": aabb,
			"center": Vector3(center.x, top_y * 0.5, center.z),
			"lot": lot_i,
			"open": is_open,
		}

	_build_city_ad_displays(_ad_summary)
	_build_zgc_metro_hubs()
	_batch_end()
	_refresh_launch_crowd_layout()
	_apply_atmosphere_era()
	_update_ring_transform(_highlight_ring, _selected_id, 0.35)
	_update_ring_transform(_hover_ring, _hovered_id, 0.28)


func _build_landmark_architecture(center: Vector3, lm: Dictionary, owned_site: Dictionary, rival_name: String, lot_i: int, dimmed: bool) -> float:
	var ctx: LandmarkBuildContext = LandmarkBuildContext.new()
	ctx.root_n = Node3D.new()
	ctx.root_n.position = center
	_buildings_root.add_child(ctx.root_n)
	ctx.center = center
	ctx.lid = int(lm.get("id", 0))
	ctx.zt = String(lm.get("zone_type", "mixed"))
	ctx.floors = int(lm.get("floors", 12))
	ctx.is_owned = not owned_site.is_empty()
	ctx.role = String(owned_site.get("role", ""))
	ctx.is_hq = (ctx.role == "hq")
	if ctx.is_hq:
		ctx.floors = maxi(ctx.floors, 14 + state.office_tier * 5)
	ctx.h_main = clampf(float(ctx.floors) * 3.15, 22.0, 92.0)
	ctx.sign_name = String(lm.get("name", ""))
	if ctx.is_hq and state != null:
		ctx.sign_name = state.company_name
	ctx.era_y = _era_year()
	ctx.glass_era = ctx.era_y >= 1998
	ctx.is_custom_dev = ctx.lid >= 14 and ctx.lid != 18 and ctx.lid != 19
	ctx.rival_name = rival_name
	ctx.lot_i = lot_i
	ctx.dimmed = dimmed

	# 街区石材基座垫层
	_add_box(ctx.root_n, Vector3(LOT_W - 2.0, 0.72, LOT_D - 2.0), Vector3(0.0, 0.36, 0.0), _mat_concrete)

	if ctx.lid in [0, 6, 18, 19, 12, 7, 11]:
		_build_landmark_mall_architecture(ctx)
	elif ctx.lid in [1, 4, 3, 9]:
		_build_landmark_tower_architecture(ctx)
	elif ctx.lid in [5, 8, 10]:
		_build_landmark_office_architecture(ctx)
	elif ctx.lid == 2 or ctx.lid == 13 or (ctx.is_custom_dev and ctx.role == "factory"):
		_build_landmark_factory_architecture(ctx)
	elif ctx.role == "store" or ctx.zt == "mall":
		_build_custom_store_architecture(ctx)
	elif ctx.role == "lab" or ctx.zt == "rd_office":
		_build_custom_lab_architecture(ctx)
	else:
		_build_custom_office_architecture(ctx)

	if ctx.dimmed:
		_apply_ghost_clay_to_subtree(ctx.root_n)
	if ctx.is_owned and not bool(_current_lot_meta.get("is_land_only", false)) and bool(_ad_summary.get("has_rooftop_and_canal", false)):
		if ctx.is_hq or ctx.role == "store":
			_add_rooftop_ad_billboard(ctx.root_n, ctx.top_h, ctx.center, ctx.is_hq, ctx.dimmed)
	if bool(_launch_summary.get("active", false)) and not ctx.dimmed:
		var l_malls: Array = _launch_summary.get("mall_ids", [])
		if l_malls.has(ctx.lid):
			_launch_mall_centers.append(ctx.center)
			_add_mall_launch_celebration(ctx.root_n, ctx.center, ctx.top_h, String(_launch_summary.get("product_name", "新品首发")))
	return ctx.top_h


func _build_landmark_mall_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.lid == 0:
		# ======================================================================
		# 卖场 1：硅街电子城（暖赭赤陶珠宝盒 + 精致古铜壁柱 + 宝蓝天际线巨幕 + 双装机玻璃体验舱）
		# ======================================================================
		var mall_w: float = 44.0
		var mall_h: float = 15.6
		var mall_d: float = 48.0
		_tbs(ctx.root_n, Vector3(mall_w + 2.8, 0.85, mall_d + 2.8), Vector3(0.0, 1.15, 0.0), _mat_trim_light, true)
		var mall_base: float = 1.58
		_add_box(ctx.root_n, Vector3(mall_w, mall_h, mall_d), Vector3(0.0, mall_base + mall_h * 0.5, 0.0), _mat_mall_brick)
		for fi_m in range(1, 5):
			var fy_m: float = mall_base + float(fi_m) * (mall_h / 4.0)
			_tbs(ctx.root_n, Vector3(mall_w + 1.15, 0.44, mall_d + 1.15), Vector3(0.0, fy_m, 0.0), _mat_trim_light if fi_m < 4 else _mat_trim_bronze, true)
			_tbs(ctx.root_n, Vector3(mall_w + 0.72, 0.16, mall_d + 0.72), Vector3(0.0, fy_m - 0.28, 0.0), _mat_led_gold, false)
		for csx in [-1.0, 1.0]:
			for csz in [-1.0, 1.0]:
				_tbs(ctx.root_n, Vector3(1.35, mall_h + 0.6, 1.35), Vector3(csx * (mall_w * 0.5 - 0.05), mall_base + mall_h * 0.5, csz * (mall_d * 0.5 - 0.05)), _mat_trim_bronze, true)
		var screen_dir_x: float = -1.0 if ctx.center.x > 0.0 else 1.0
		var screen_x: float = screen_dir_x * (mall_w * 0.5 + 0.48)
		var mall_ctr: Vector3 = Vector3(0.0, mall_base + mall_h * 0.5, 0.0)
		_add_facade_windows(ctx.root_n, mall_w, mall_h, mall_d, mall_ctr, ctx.lid * 13 + 3, {"style": "brick", "fl_h": 3.9, "skip_bottom": 3.9, "skip_top": 0.0, "faces": 3, "pitch": 4.2, "bands": false, "lit_pct": 46})
		_add_facade_windows(ctx.root_n, mall_w, mall_h, mall_d, mall_ctr, ctx.lid * 13 + 7, {"style": "brick", "fl_h": 3.9, "skip_bottom": 7.8, "skip_top": 0.0, "faces": (4 if screen_dir_x < 0.0 else 8), "pitch": 4.2, "bands": false, "lit_pct": 46})
		_add_facade_windows(ctx.root_n, mall_w, mall_h, mall_d, mall_ctr, ctx.lid * 13 + 11, {"style": "brick", "fl_h": 3.9, "skip_bottom": 3.9, "skip_top": 0.0, "faces": (8 if screen_dir_x < 0.0 else 4), "pitch": 4.2, "bands": false, "lit_pct": 46, "gap_x": 13.4})
		_tbs(ctx.root_n, Vector3(0.55, 3.4, mall_d - 6.0), Vector3(screen_dir_x * (mall_w * 0.5 + 0.10), mall_base + 1.75, 0.0), _mat_lobby_glow, false)
		for mz in range(-20, 21, 8):
			_tbs(ctx.root_n, Vector3(1.02, 3.65, 0.68), Vector3(screen_dir_x * (mall_w * 0.5 + 0.28), mall_base + 1.85, float(mz)), _mat_trim_bronze, true)
		_add_shopfront_podium(ctx.root_n, mall_w, mall_d, mall_base, ctx.lid + 5, -screen_dir_x)
		_add_entrance_canopy(ctx.root_n, mall_w, mall_d, mall_base, 1.0, _mat_trim_bronze, _mat_led_gold)
		for kz in [-14.0, 14.0]:
			var kx: float = screen_dir_x * (mall_w * 0.5 + 4.2)
			_tbs(ctx.root_n, Vector3(3.0, 2.35, 4.6), Vector3(kx, mall_base + 1.15, kz), _mat_skylight_glass, true)
			_tbs(ctx.root_n, Vector3(3.12, 1.15, 3.7), Vector3(kx + screen_dir_x * 0.10, mall_base + 1.25, kz), _mat_lobby_glow, false)
			_tbs(ctx.root_n, Vector3(3.6, 0.34, 5.2), Vector3(kx, mall_base + 2.48, kz), _mat_dark_iron, true)
			_tbs(ctx.root_n, Vector3(3.72, 0.18, 5.32), Vector3(kx, mall_base + 2.68, kz), _mat_canal_rim, false)
		_tbs(ctx.root_n, Vector3(0.95, 9.0, 25.4), Vector3(screen_x - screen_dir_x * 0.14, mall_base + 8.6, 0.0), _mat_dark_iron, true)
		var scr_q: QuadMesh = QuadMesh.new()
		scr_q.size = Vector2(23.8, 7.8)
		var scr_mi: MeshInstance3D = MeshInstance3D.new()
		scr_mi.mesh = scr_q
		scr_mi.position = Vector3(screen_x + screen_dir_x * 0.36, mall_base + 8.6, 0.0)
		scr_mi.rotation.y = (-PI * 0.5) if screen_dir_x < 0.0 else (PI * 0.5)
		var mall_ad_active: bool = bool(_ad_summary.get("has_mall_screen_and_arch", false))
		scr_mi.material_override = _make_ad_campaign_material() if mall_ad_active else (_mat_mall_screen if _era_year() >= 2003 else _make_poster_material())
		scr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ctx.root_n.add_child(scr_mi)
		if mall_ad_active and not ctx.dimmed:
			_tbs(ctx.root_n, Vector3(1.18, 0.52, 26.4), Vector3(screen_x, mall_base + 13.45, 0.0), _mat_led_gold, false)
			_tbs(ctx.root_n, Vector3(1.18, 0.40, 26.4), Vector3(screen_x, mall_base + 3.92, 0.0), _mat_led_gold, false)
			_register_ad_banner_anchor(ctx.center + Vector3(screen_x + screen_dir_x * 2.5, mall_base + 15.2, 0.0), "mall")
		_tbs(ctx.root_n, Vector3(1.05, 0.36, 25.8), Vector3(screen_x, mall_base + 13.25, 0.0), _mat_trim_bronze, false)
		_tbs(ctx.root_n, Vector3(1.05, 0.24, 25.8), Vector3(screen_x, mall_base + 4.05, 0.0), _mat_trim_bronze, false)
		_tbs(ctx.root_n, Vector3(0.88, 2.6, 16.5), Vector3(screen_dir_x * (mall_w * 0.5 - 0.9), mall_base + mall_h + 2.1, 0.0), _mat_mall_roof, true)
		_tbs(ctx.root_n, Vector3(0.96, 0.26, 17.0), Vector3(screen_dir_x * (mall_w * 0.5 - 0.9), mall_base + mall_h + 3.45, 0.0), _mat_trim_bronze, false)
		_tbs(ctx.root_n, Vector3(0.96, 0.22, 17.0), Vector3(screen_dir_x * (mall_w * 0.5 - 0.9), mall_base + mall_h + 0.85, 0.0), _mat_led_gold, false)
		var mall_roof_y: float = mall_base + mall_h
		_add_parapet_roof(ctx.root_n, mall_w, mall_d, mall_roof_y, Vector2.ZERO, _mat_mall_roof, _mat_roof_slate, "skylight")
		ctx.top_h = mall_roof_y + 4.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.6, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(21.0, 0.72, 24.0), Vector3(-21.0, 0.72, 24.0), Vector3(21.0, 0.72, -24.0)])

	elif ctx.lid == 6:
		# ======================================================================
		# 卖场 2：星火数码广场（东岸中南段 1984 特色穹顶数码商城：通透双层橱窗裙房 + 屋顶玻璃采光中庭穹顶 + 转角霓虹数码塔柱）
		# ======================================================================
		var m6_w: float = 42.0
		var m6_h: float = 11.4
		var m6_d: float = 44.0
		var m6_b: float = 1.45
		_tbs(ctx.root_n, Vector3(m6_w + 2.6, 0.75, m6_d + 2.6), Vector3(0.0, 1.08, 0.0), _mat_trim_light, true)
		_add_box(ctx.root_n, Vector3(m6_w, m6_h, m6_d), Vector3(0.0, m6_b + m6_h * 0.5, 0.0), _mat_civic_cream)
		# 底层通透暖光商业大橱窗 + 深铁柱廊 + 彩篷商铺
		_tbs(ctx.root_n, Vector3(m6_w + 0.36, 3.8, m6_d - 6.0), Vector3(0.0, m6_b + 2.0, 0.0), _mat_lobby_glow, false)
		_tbs(ctx.root_n, Vector3(m6_w - 6.0, 3.8, m6_d + 0.36), Vector3(0.0, m6_b + 2.0, 0.0), _mat_lobby_glow, false)
		_add_vertical_fins(ctx.root_n, m6_w + 0.3, 4.4, m6_d + 0.3, Vector3(0.0, m6_b + 2.2, 0.0), 7, 8, 0.68, 0.45, _mat_dark_iron)
		_add_horizontal_bands(ctx.root_n, m6_w, m6_h, m6_d, Vector3(0.0, m6_b + m6_h * 0.5, 0.0), 2, 0.42, 0.48, _mat_trim_blue, _mat_canal_rim)
		_add_facade_windows(ctx.root_n, m6_w, m6_h, m6_d, Vector3(0.0, m6_b + m6_h * 0.5, 0.0), ctx.lid * 41 + 9, {"style": "plaster", "fl_h": 3.8, "skip_bottom": 4.2, "skip_top": 0.4, "pitch": 4.0, "lit_pct": 54})
		_add_shopfront_podium(ctx.root_n, m6_w, m6_d, m6_b, ctx.lid + 19, -1.0)
		_add_entrance_canopy(ctx.root_n, m6_w, m6_d, m6_b, 1.0, _mat_trim_blue, _mat_canal_rim)
		var m6_roof: float = m6_b + m6_h
		_add_parapet_roof(ctx.root_n, m6_w, m6_d, m6_roof, Vector2.ZERO, _mat_trim_blue, _mat_roof_slate, "none")
		# 标志性中央阶梯玻璃采光穹顶（双级玻璃天窗 + 金属桁架 + 暖金灯环）
		_add_box(ctx.root_n, Vector3(24.0, 4.8, 26.0), Vector3(0.0, m6_roof + 2.4, 0.0), _mat_skylight_glass)
		_add_vertical_fins(ctx.root_n, 24.2, 4.8, 26.2, Vector3(0.0, m6_roof + 2.4, 0.0), 5, 5, 0.42, 0.32, _mat_dark_iron)
		_tbs(ctx.root_n, Vector3(24.8, 0.36, 26.8), Vector3(0.0, m6_roof + 4.9, 0.0), _mat_led_gold, false)
		_add_box(ctx.root_n, Vector3(14.5, 3.2, 15.5), Vector3(0.0, m6_roof + 6.5, 0.0), _mat_skylight_glass)
		_tbs(ctx.root_n, Vector3(15.2, 0.32, 16.2), Vector3(0.0, m6_roof + 8.2, 0.0), _mat_canal_rim, false)
		_sph(ctx.root_n, 4.6, Vector3(0.0, m6_roof + 8.4, 0.0), _mat_sign_panel)
		# 西南角标志性竖向数码霓虹塔柱（一眼辨识数码卖场）
		_tbs(ctx.root_n, Vector3(3.4, 21.5, 3.4), Vector3(-19.5, m6_b + 10.75, 20.5), _mat_dark_iron, true)
		_tbs(ctx.root_n, Vector3(3.65, 16.0, 1.1), Vector3(-19.5, m6_b + 12.2, 21.8), _mat_canal_rim, false)
		_tbs(ctx.root_n, Vector3(1.1, 16.0, 3.65), Vector3(-20.8, m6_b + 12.2, 20.5), _mat_led_gold, false)
		_tbs(ctx.root_n, Vector3(4.0, 0.45, 4.0), Vector3(-19.5, m6_b + 21.6, 20.5), _mat_led_gold, false)
		ctx.top_h = m6_roof + 12.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.2, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(21.0, 0.72, -23.0), Vector3(-21.0, 0.72, -23.0), Vector3(21.0, 0.72, 23.0)])

	elif ctx.lid == 18:
		# ======================================================================
		# 卖场 3：知春数码大世界（西岸首座 1984 实景电脑卖场：双翼电脑城走廊 + 跨街玻璃连廊 + 悬挑电子门楼 + 步行街装机摊位）
		# ======================================================================
		var b18: float = 1.2
		_tbs(ctx.root_n, Vector3(LOT_W - 4.0, 0.5, LOT_D - 4.0), Vector3(0.0, 0.95, 0.0), _mat_trim_light, true)
		# 西翼主展销馆（3层 12.6u）
		var w18_ctr: Vector3 = Vector3(-13.8, b18 + 6.3, 0.0)
		_add_box(ctx.root_n, Vector3(16.4, 12.6, 44.0), w18_ctr, _mat_housing_plaster_warm)
		_tbs(ctx.root_n, Vector3(16.7, 3.6, 40.0), Vector3(-13.8, b18 + 1.9, 0.0), _mat_lobby_glow, false)
		_add_horizontal_bands(ctx.root_n, 16.4, 12.6, 44.0, w18_ctr, 3, 0.38, 0.42, _mat_trim_bronze, _mat_led_gold)
		_add_facade_windows(ctx.root_n, 16.4, 12.6, 44.0, w18_ctr, ctx.lid * 23 + 3, {"style": "warm", "fl_h": 4.0, "skip_bottom": 4.0, "skip_top": 0.4, "pitch": 4.0, "lit_pct": 52})
		_add_parapet_roof(ctx.root_n, 16.4, 44.0, b18 + 12.6, Vector2(-13.8, 0.0), _mat_roof_warm, _mat_roof_slate, "skylight")
		# 东翼数码配件馆（低错落 10.2u，面对运河方向）
		var e18_ctr: Vector3 = Vector3(13.8, b18 + 5.1, 2.0)
		_add_box(ctx.root_n, Vector3(16.0, 10.2, 40.0), e18_ctr, _mat_civic_cream)
		_tbs(ctx.root_n, Vector3(16.3, 3.5, 36.0), Vector3(13.8, b18 + 1.85, 2.0), _mat_lobby_glow, false)
		_add_horizontal_bands(ctx.root_n, 16.0, 10.2, 40.0, e18_ctr, 2, 0.36, 0.40, _mat_trim_bronze)
		_add_facade_windows(ctx.root_n, 16.0, 10.2, 40.0, e18_ctr, ctx.lid * 23 + 11, {"style": "plaster", "fl_h": 3.8, "skip_bottom": 3.8, "skip_top": 0.4, "pitch": 4.0, "lit_pct": 50})
		_add_parapet_roof(ctx.root_n, 16.0, 40.0, b18 + 10.2, Vector2(13.8, 2.0), _mat_trim_bronze, _mat_concrete, "garden")
		# 中央跨街通透玻璃天桥连廊 + 金蓝灯眉
		_tbs(ctx.root_n, Vector3(13.2, 3.8, 12.5), Vector3(0.0, b18 + 7.6, -2.0), _mat_skylight_glass, true)
		_tbs(ctx.root_n, Vector3(13.6, 0.45, 13.0), Vector3(0.0, b18 + 9.65, -2.0), _mat_dark_iron, true)
		_tbs(ctx.root_n, Vector3(13.8, 0.24, 13.2), Vector3(0.0, b18 + 9.95, -2.0), _mat_led_gold, false)
		_tbs(ctx.root_n, Vector3(13.6, 0.42, 13.0), Vector3(0.0, b18 + 5.55, -2.0), _mat_trim_bronze, true)
		# 南北入口跨街发光商业门楼牌坊 + 步行街装机体验亭与彩篷
		for pz18 in [-21.0, 21.0]:
			_tbs(ctx.root_n, Vector3(1.1, 7.6, 1.1), Vector3(-5.2, b18 + 3.8, pz18), _mat_dark_iron, true)
			_tbs(ctx.root_n, Vector3(1.1, 7.6, 1.1), Vector3(5.2, b18 + 3.8, pz18), _mat_dark_iron, true)
			_tbs(ctx.root_n, Vector3(13.4, 2.1, 1.4), Vector3(0.0, b18 + 7.6, pz18), _mat_mall_roof, true)
			_tbs(ctx.root_n, Vector3(13.6, 0.28, 1.55), Vector3(0.0, b18 + 8.75, pz18), _mat_canal_rim, false)
			_tbs(ctx.root_n, Vector3(13.6, 0.24, 1.55), Vector3(0.0, b18 + 6.50, pz18), _mat_led_gold, false)
		for bz18 in [-11.5, 9.5]:
			_tbs(ctx.root_n, Vector3(4.2, 2.3, 4.6), Vector3(0.0, b18 + 1.15, bz18), _mat_skylight_glass, true)
			_tbs(ctx.root_n, Vector3(4.8, 0.36, 5.2), Vector3(0.0, b18 + 2.48, bz18), _mat_awning_mats[int(absf(bz18)) % _mat_awning_mats.size()], true)
			_sph(ctx.root_n, 0.28, Vector3(0.0, b18 + 3.3, bz18 + 2.8), _mat_string_bulb)
		ctx.top_h = b18 + 16.5
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-4.0, ctx.top_h + 2.5, -2.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-22.0, 0.72, 24.0), Vector3(22.0, 0.72, -24.0), Vector3(22.0, 0.72, 24.0)])

	elif ctx.lid == 19:
		# ======================================================================
		# 卖场 7：白颐路数码大市场（西岸 1984 实景数码大市场：赤陶双层挑空步廊 + 临街半圆柱玻璃旋转展厅 + 屋顶鎏金霓虹环冠）
		# ======================================================================
		var b19: float = 1.3
		_tbs(ctx.root_n, Vector3(44.0, 0.65, 46.0), Vector3(0.0, 0.98, 0.0), _mat_trim_light, true)
		# 后段暖赤陶双层主力卖场体量
		var h19_m: float = 12.8
		var c19_m: Vector3 = Vector3(-4.0, b19 + h19_m * 0.5, -4.5)
		_add_box(ctx.root_n, Vector3(34.0, h19_m, 33.0), c19_m, _mat_housing_plaster_warm)
		_tbs(ctx.root_n, Vector3(34.4, 3.8, 33.4), Vector3(-4.0, b19 + 2.0, -4.5), _mat_lobby_glow, false)
		_add_horizontal_bands(ctx.root_n, 34.4, h19_m, 33.4, c19_m, 3, 0.42, 0.48, _mat_mall_roof, _mat_led_gold)
		_add_facade_windows(ctx.root_n, 34.0, h19_m, 33.0, c19_m, ctx.lid * 29 + 5, {"style": "warm", "fl_h": 4.0, "skip_bottom": 4.0, "skip_top": 0.4, "pitch": 4.0, "lit_pct": 54})
		_add_shopfront_podium(ctx.root_n, 34.0, 33.0, b19, ctx.lid + 7, 1.0)
		_add_parapet_roof(ctx.root_n, 34.0, 33.0, b19 + h19_m, Vector2(-4.0, -4.5), _mat_mall_roof, _mat_roof_slate, "skylight")
		# 东南角标志性圆柱玻璃旋转展厅（面向运河主街，辨识度极高）
		var rot19_h: float = 17.8
		var rot19_p: Vector3 = Vector3(11.5, b19 + rot19_h * 0.5, 11.5)
		_cyl(ctx.root_n, 9.6, rot19_h, rot19_p, _mat_skylight_glass, true)
		for r19_i in range(1, 5):
			_cyl(ctx.root_n, 10.1, 0.42, Vector3(11.5, b19 + float(r19_i) * 4.2, 11.5), _mat_trim_bronze, false)
		_cyl(ctx.root_n, 10.4, 0.46, Vector3(11.5, b19 + rot19_h + 0.25, 11.5), _mat_led_gold, false)
		_cyl(ctx.root_n, 7.2, 2.2, Vector3(11.5, b19 + rot19_h + 1.5, 11.5), _mat_mall_roof, true)
		_cyl(ctx.root_n, 7.5, 0.30, Vector3(11.5, b19 + rot19_h + 2.7, 11.5), _mat_canal_rim, false)
		# 南侧主入口金红双柱雨棚
		_add_entrance_canopy(ctx.root_n, 28.0, 38.0, b19, 1.0, _mat_mall_roof, _mat_led_gold)
		ctx.top_h = b19 + rot19_h + 4.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(2.0, ctx.top_h + 2.4, 2.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-21.0, 0.72, 23.0), Vector3(21.0, 0.72, -23.0), Vector3(-21.0, 0.72, -23.0)])

	elif ctx.lid == 12:
		# ======================================================================
		# 卖场 6：天枢科技广场（旗舰外凸蓝玻体验魔方商城：通透大玻璃中庭大幅外凸 + 退后纤细洞石翼柱 + 镂空发光霓虹天篷框）
		# ======================================================================
		var p12_h: float = 7.6
		_add_box(ctx.root_n, Vector3(39.0, p12_h, 43.0), Vector3(0.0, 0.72 + p12_h * 0.5, 0.0), _mat_civic_cream)
		_tbs(ctx.root_n, Vector3(39.4, 4.4, 43.4), Vector3(0.0, 0.72 + 2.3, 0.0), _mat_lobby_glow, false)
		_add_shopfront_podium(ctx.root_n, 39.0, 43.0, 0.72, ctx.lid + 13)
		_add_entrance_canopy(ctx.root_n, 39.0, 43.0, 0.72, 1.0, _mat_trim_blue, _mat_canal_rim)
		_add_parapet_roof(ctx.root_n, 39.0, 43.0, 0.72 + p12_h, Vector2.ZERO, _mat_trim_blue, _mat_concrete, "none")
		_add_terrace_planters(ctx.root_n, 37.2, 41.2, 0.72 + p12_h + 0.25, Vector2.ZERO, _mat_trim_light)
		var m12_h: float = 25.0
		var y12_base: float = 0.72 + p12_h
		# 外凸旗舰蓝玻展厅魔方（深 33u 突出于侧翼之外，四面清晰可见）
		var cube12_ctr: Vector3 = Vector3(0.0, y12_base + m12_h * 0.5, 0.0)
		_add_box(ctx.root_n, Vector3(21.0, m12_h, 33.0), cube12_ctr, _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 21.2, m12_h, 33.2, cube12_ctr, 6, 9, 0.28, 0.36, _mat_metal_bright)
		_add_horizontal_bands(ctx.root_n, 21.2, m12_h, 33.2, cube12_ctr, 3, 0.34, 0.42, _mat_trim_blue, _mat_canal_rim)
		# 左右退后纤细洞石翼柱（不遮挡主玻璃魔方）
		for wx12 in [-13.4, 13.4]:
			var w12_ctr: Vector3 = Vector3(wx12, y12_base + (m12_h - 6.0) * 0.5, -2.5)
			_add_box(ctx.root_n, Vector3(5.6, m12_h - 6.0, 20.0), w12_ctr, _mat_stone_tower)
			_add_3d_punched_windows(ctx.root_n, 5.6, m12_h - 6.0, 20.0, w12_ctr, 1, 3, ctx.lid * 19 + int(absf(wx12)), false, 15, 3)
		# 屋顶镂空金属与青金光环天篷框（告别呆板整块平顶盖）
		var r12_y: float = y12_base + m12_h
		_add_parapet_roof(ctx.root_n, 21.0, 33.0, r12_y, Vector2.ZERO, _mat_trim_blue, _mat_roof_slate, "skylight")
		_tbs(ctx.root_n, Vector3(22.4, 0.34, 0.6), Vector3(0.0, r12_y + 1.8, 16.6), _mat_canal_rim, false)
		_tbs(ctx.root_n, Vector3(22.4, 0.34, 0.6), Vector3(0.0, r12_y + 1.8, -16.6), _mat_canal_rim, false)
		_tbs(ctx.root_n, Vector3(0.6, 0.34, 33.6), Vector3(10.8, r12_y + 1.8, 0.0), _mat_led_gold, false)
		_tbs(ctx.root_n, Vector3(0.6, 0.34, 33.6), Vector3(-10.8, r12_y + 1.8, 0.0), _mat_led_gold, false)
		ctx.top_h = r12_y + 4.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.8, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(20.0, 0.72, -23.0)])

	elif ctx.lid == 7:
		# ======================================================================
		# 卖场 4：京华科技商厦（Art-Deco 暖砂岩阶梯商业总汇：双层发光橱窗裙房 + 陶土竖肋商业塔 + 屋顶霓虹冠框）
		# ======================================================================
		var p7_h: float = 8.4
		_add_box(ctx.root_n, Vector3(40.0, p7_h, 44.0), Vector3(0.0, 0.72 + p7_h * 0.5, 0.0), _mat_housing_plaster_warm)
		_tbs(ctx.root_n, Vector3(40.4, 4.4, 44.4), Vector3(0.0, 0.72 + 2.3, 0.0), _mat_lobby_glow, false)
		_add_vertical_fins(ctx.root_n, 40.4, p7_h, 44.4, Vector3(0.0, 0.72 + p7_h * 0.5, 0.0), 8, 9, 0.62, 0.40, _mat_trim_bronze)
		_add_shopfront_podium(ctx.root_n, 40.0, 44.0, 0.72, ctx.lid + 7)
		_add_entrance_canopy(ctx.root_n, 40.0, 44.0, 0.72, 1.0, _mat_roof_warm, _mat_led_gold)
		_add_parapet_roof(ctx.root_n, 40.0, 44.0, 0.72 + p7_h, Vector2.ZERO, _mat_roof_warm, _mat_concrete, "none")
		_add_terrace_planters(ctx.root_n, 38.4, 42.4, 0.72 + p7_h + 0.25, Vector2.ZERO, _mat_trim_light)
		var m7_h: float = 24.5
		var m7_ctr: Vector3 = Vector3(0.0, 0.72 + p7_h + m7_h * 0.5, -2.0)
		_add_box(ctx.root_n, Vector3(26.0, m7_h, 28.0), m7_ctr, _mat_stone_tower)
		_add_vertical_fins(ctx.root_n, 26.0, m7_h, 28.0, m7_ctr, 6, 6, 0.58, 0.46, _mat_roof_warm)
		_add_facade_windows(ctx.root_n, 26.0, m7_h, 28.0, m7_ctr, ctx.lid * 19 + 5, {"fins_x": 6, "fins_z": 6, "style": "warm"})
		var r7_y: float = 0.72 + p7_h + m7_h
		_add_parapet_roof(ctx.root_n, 26.0, 28.0, r7_y, Vector2(0.0, -2.0), _mat_roof_warm, _mat_concrete, "garden")
		# Art-Deco 退台玻璃商业灯冠
		_add_box(ctx.root_n, Vector3(15.0, 5.2, 16.0), Vector3(0.0, r7_y + 2.6, -2.0), _mat_skylight_glass)
		_tbs(ctx.root_n, Vector3(15.8, 0.34, 16.8), Vector3(0.0, r7_y + 5.3, -2.0), _mat_led_gold, false)
		ctx.top_h = r7_y + 6.4
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.5, -2.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, -23.0), Vector3(0.0, 0.72, 22.0)])

	elif ctx.lid == 11:
		# ======================================================================
		# 卖场 5：凌云商业广场（开放式双翼精品潮流商业街 + 空中木格栅玻璃观景桥 + 咖啡广场串灯）
		# ======================================================================
		_tbs(ctx.root_n, Vector3(LOT_W - 6.0, 0.22, LOT_D - 6.0), Vector3(0.0, 0.84, 0.0), _mat_trim_light, false)
		var w_a_ctr: Vector3 = Vector3(-11.5, 0.72 + 13.0, -6.0)
		_add_box(ctx.root_n, Vector3(16.0, 26.0, 34.0), w_a_ctr, _mat_housing_plaster_warm)
		_tbs(ctx.root_n, Vector3(16.3, 3.8, 30.0), Vector3(-11.5, 0.72 + 2.0, -6.0), _mat_lobby_glow, false)
		_add_horizontal_bands(ctx.root_n, 16.0, 26.0, 34.0, w_a_ctr, 5, 0.36, 0.40, _mat_trim_light)
		_add_3d_punched_windows(ctx.root_n, 16.0, 26.0, 34.0, w_a_ctr, 3, 5, ctx.lid * 29 + 3, false, 15, 5)
		_add_parapet_roof(ctx.root_n, 16.0, 34.0, 0.72 + 26.0, Vector2(-11.5, -6.0), _mat_trim_bronze, _mat_roof_slate, "service")
		var w_b_ctr: Vector3 = Vector3(12.0, 0.72 + 8.5, 8.0)
		_add_box(ctx.root_n, Vector3(15.5, 17.0, 28.0), w_b_ctr, _mat_civic_cream)
		_tbs(ctx.root_n, Vector3(15.8, 3.8, 24.0), Vector3(12.0, 0.72 + 2.0, 8.0), _mat_lobby_glow, false)
		_add_horizontal_bands(ctx.root_n, 15.5, 17.0, 28.0, w_b_ctr, 3, 0.34, 0.38, _mat_trim_light)
		_add_3d_punched_windows(ctx.root_n, 15.5, 17.0, 28.0, w_b_ctr, 3, 4, ctx.lid * 29 + 11, false, 15, 3)
		_add_parapet_roof(ctx.root_n, 15.5, 28.0, 0.72 + 17.0, Vector2(12.0, 8.0), _mat_roof_warm, _mat_concrete, "garden")
		# 空中商业连廊观景桥
		_tbs(ctx.root_n, Vector3(10.5, 3.0, 7.6), Vector3(0.2, 11.8, 1.5), _mat_skylight_glass, true)
		_tbs(ctx.root_n, Vector3(10.8, 0.38, 8.0), Vector3(0.2, 13.4, 1.5), _mat_timber, false)
		_tbs(ctx.root_n, Vector3(10.8, 0.34, 8.0), Vector3(0.2, 10.2, 1.5), _mat_trim_bronze, false)
		for kz_b in [-8.0, 4.0]:
			_tbs(ctx.root_n, Vector3(4.2, 2.2, 4.2), Vector3(0.5, 1.85, kz_b), _mat_trim_light, true)
			_tbs(ctx.root_n, Vector3(4.8, 0.35, 4.8), Vector3(0.5, 3.15, kz_b), _mat_awning_mats[int(absf(kz_b)) % _mat_awning_mats.size()], true)
			_sph(ctx.root_n, 0.28, Vector3(0.5, 3.85, kz_b + 2.4), _mat_string_bulb)
		ctx.top_h = 0.72 + 26.0 + 4.0
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-11.5, ctx.top_h + 2.5, -6.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, -23.0), Vector3(0.0, 0.72, 22.0)])



func _build_landmark_tower_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.lid == 1:
		# ======================================================================
		# 总部 1：海淀创业小楼（早期：红砖四合院式U形创业大楼+钟楼门头与旗杆 / 1998+：香槟金织网摩天旗舰尖塔）
		# ======================================================================
		if not ctx.glass_era:
			var e1_fl: int = maxi(8, ctx.floors)
			var e1_h: float = clampf(float(e1_fl) * 2.85, 22.0, 48.0)
			var b1_y: float = 1.5
			_tbs(ctx.root_n, Vector3(40.0, 0.85, 40.0), Vector3(0.0, 1.1, 0.0), _mat_trim_light, true)
			# U 形对称侧翼 + 主红砖中楼（带白石角柱与坡顶门头钟楼，绝不与昆仑/科研楼撞脸）
			var c1_ctr: Vector3 = Vector3(0.0, b1_y + e1_h * 0.5, -5.0)
			_add_box(ctx.root_n, Vector3(28.0, e1_h, 20.0), c1_ctr, _mat_mall_brick)
			_add_facade_windows(ctx.root_n, 28.0, e1_h, 20.0, c1_ctr, ctx.lid * 29 + 3, {"style": "brick", "fl_h": 3.1, "skip_bottom": 3.4, "skip_top": 0.8, "pitch": 3.4, "lit_pct": 42})
			for wx1 in [-13.5, 13.5]:
				var w1_h: float = e1_h * 0.62
				var w1_ctr: Vector3 = Vector3(wx1, b1_y + w1_h * 0.5, 9.0)
				_add_box(ctx.root_n, Vector3(11.0, w1_h, 18.0), w1_ctr, _mat_mall_brick)
				_add_3d_punched_windows(ctx.root_n, 11.0, w1_h, 18.0, w1_ctr, 2, 3, ctx.lid * 29 + int(absf(wx1)), false, 15, 3)
				_add_parapet_roof(ctx.root_n, 11.0, 18.0, b1_y + w1_h, Vector2(wx1, 9.0), _mat_trim_light, _mat_roof_slate, "none")
			_add_entrance_canopy(ctx.root_n, 16.0, 16.0, b1_y, 1.0, _mat_hq_gold if ctx.is_owned else _mat_roof_warm, _mat_trim_light)
			var r1_y: float = b1_y + e1_h
			var c1_crown: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
			_add_parapet_roof(ctx.root_n, 28.0, 20.0, r1_y, Vector2(0.0, -5.0), c1_crown, _mat_roof_slate, "service")
			# 屋顶红砖阁楼与旗杆
			_add_box(ctx.root_n, Vector3(11.0, 4.8, 9.0), Vector3(0.0, r1_y + 2.4, -5.0), _mat_civic_cream)
			_tbs(ctx.root_n, Vector3(11.8, 0.5, 9.8), Vector3(0.0, r1_y + 4.9, -5.0), c1_crown, false)
			_cyl(ctx.root_n, 0.24, 7.5, Vector3(0.0, r1_y + 8.6, -5.0), _mat_hq_gold, false)
			_tbs(ctx.root_n, Vector3(2.8, 1.5, 0.18), Vector3(1.5, r1_y + 11.4, -5.0), _mat_red_flag, false)
			ctx.top_h = r1_y + 11.8
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.2, -5.0), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(0.0, 0.72, 16.5), Vector3(-20.5, 0.72, 22.5), Vector3(20.5, 0.72, 22.5)])
		else:
			var tw_h: float = clampf(ctx.h_main * (1.06 if ctx.is_hq else 1.02), 54.0, 96.0)
			if not ctx.is_hq:
				tw_h = clampf(54.0 + float(state.office_tier) * 10.0, 54.0, 92.0)
			var base_w: float = 32.0
			var base_d: float = 36.0
			var pod_h_g: float = 5.6
			_tbs(ctx.root_n, Vector3(base_w + 3.0, 1.0, base_d + 3.0), Vector3(0.0, 1.2, 0.0), _mat_trim_light, true)
			var b_y: float = 1.7
			_add_box(ctx.root_n, Vector3(base_w, pod_h_g, base_d), Vector3(0.0, b_y + pod_h_g * 0.5, 0.0), _mat_stone_tower)
			_tbs(ctx.root_n, Vector3(base_w + 0.35, 3.8, base_d + 0.35), Vector3(0.0, b_y + 2.1, 0.0), _mat_lobby_glow, false)
			_add_vertical_fins(ctx.root_n, base_w + 0.2, 4.6, base_d + 0.2, Vector3(0.0, b_y + 2.4, 0.0), 7, 8, 0.92, 0.65, _mat_trim_light)
			_tbs(ctx.root_n, Vector3(base_w + 1.4, 0.52, base_d + 1.4), Vector3(0.0, b_y + pod_h_g, 0.0), _mat_trim_bronze, true)
			_add_shopfront_podium(ctx.root_n, base_w, base_d, b_y, ctx.lid + 3)
			_add_entrance_canopy(ctx.root_n, base_w, base_d, b_y, 1.0, _mat_trim_bronze, _mat_led_gold)
			var low_y0: float = b_y + pod_h_g
			var low_h: float = tw_h * 0.68
			var low_w: float = 25.0
			var low_d: float = 28.0
			var low_ctr: Vector3 = Vector3(0.0, low_y0 + low_h * 0.5, -1.5)
			_add_box(ctx.root_n, Vector3(low_w, low_h, low_d), low_ctr, _mat_bronze_tower)
			_add_vertical_fins(ctx.root_n, low_w, low_h, low_d, low_ctr, 9, 10, 0.28, 0.36, _mat_trim_bronze)
			_add_horizontal_bands(ctx.root_n, low_w, low_h, low_d, low_ctr, 5, 0.32, 0.40, _mat_trim_bronze)
			_add_tower_lattice_wrap(ctx.root_n, low_w, low_h, low_d, low_ctr, _tower_lightshow_mat, 0.40)
			var set_y: float = low_y0 + low_h
			_tbs(ctx.root_n, Vector3(low_w + 1.0, 0.44, low_d + 1.0), Vector3(0.0, set_y + 0.16, -1.5), _mat_trim_bronze, true)
			_tbs(ctx.root_n, Vector3(low_w + 0.65, 0.14, low_d + 0.65), Vector3(0.0, set_y + 0.42, -1.5), _mat_led_gold, false)
			var up_w: float = 20.2
			var up_d: float = 22.8
			var up_h: float = tw_h * 0.32
			var up_ctr: Vector3 = Vector3(0.0, set_y + 0.45 + up_h * 0.5, -1.5)
			_add_box(ctx.root_n, Vector3(up_w, up_h, up_d), up_ctr, _mat_bronze_tower)
			_add_vertical_fins(ctx.root_n, up_w, up_h, up_d, up_ctr, 7, 8, 0.24, 0.32, _mat_trim_bronze)
			_add_horizontal_bands(ctx.root_n, up_w, up_h, up_d, up_ctr, 2, 0.28, 0.34, _mat_trim_bronze)
			_add_tower_lattice_wrap(ctx.root_n, up_w, up_h, up_d, up_ctr, _gold_lattice_upper_mat, 0.36)
			_add_crown_office_windows(ctx.root_n, up_w, up_h, up_d, up_ctr, ctx.lid * 17 + 5)
			var roof_yg: float = set_y + 0.5 + up_h
			var crown_g: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
			_add_parapet_roof(ctx.root_n, up_w, up_d, roof_yg, Vector2(0.0, -1.5), crown_g, _mat_roof_slate, "helipad")
			_tbs(ctx.root_n, Vector3(up_w + 0.75, 0.22, up_d + 0.75), Vector3(0.0, roof_yg + 0.12, -1.5), _mat_led_gold, false)
			if ctx.is_hq:
				_cyl(ctx.root_n, 0.32, 8.5, Vector3(-6.2, roof_yg + 5.2, -8.2), _mat_hq_gold, false)
				_tbs(ctx.root_n, Vector3(0.56, 0.56, 0.56), Vector3(-6.2, roof_yg + 9.8, -8.2), _mat_beacon_red, false)
			ctx.top_h = roof_yg + (7.5 if ctx.is_hq else 3.8)
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, roof_yg + (11.2 if ctx.is_hq else 5.8), -1.5), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(-20.0, 0.72, -23.0), Vector3(20.0, 0.72, -23.0)])

	elif ctx.lid == 4:
		# ======================================================================
		# 大厦 2：昆仑实业大厦（早期：Art-Deco 暖砂岩三段阶梯古铜金冠塔 / 1998+：银钢深玻错落双片板式摩天双塔）
		# ======================================================================
		if not ctx.glass_era:
			var p4_h: float = 7.4
			_tbs(ctx.root_n, Vector3(42.0, 0.9, 40.0), Vector3(0.0, 1.15, 0.0), _mat_trim_light, true)
			_add_box(ctx.root_n, Vector3(40.0, p4_h, 38.0), Vector3(0.0, 1.6 + p4_h * 0.5, 0.0), _mat_housing_plaster_warm)
			_add_vertical_fins(ctx.root_n, 40.2, p4_h, 38.2, Vector3(0.0, 1.6 + p4_h * 0.5, 0.0), 8, 7, 0.95, 0.72, _mat_trim_bronze)
			_add_entrance_canopy(ctx.root_n, 40.0, 38.0, 1.6, 1.0, _mat_trim_bronze, _mat_led_gold)
			_add_parapet_roof(ctx.root_n, 40.0, 38.0, 1.6 + p4_h, Vector2.ZERO, _mat_trim_bronze, _mat_concrete, "none")
			# 中段退台砂岩竖肋塔身 + 左右对称阶梯肩翼（Art-Deco 强烈阶梯轮廓）
			var y4_m: float = 1.6 + p4_h
			var m4_h: float = clampf(ctx.h_main * 0.44, 22.0, 30.0)
			var m4_ctr: Vector3 = Vector3(0.0, y4_m + m4_h * 0.5, -1.5)
			_add_box(ctx.root_n, Vector3(26.0, m4_h, 24.0), m4_ctr, _mat_stone_tower)
			_add_vertical_fins(ctx.root_n, 26.2, m4_h, 24.2, m4_ctr, 6, 6, 0.55, 0.48, _mat_trim_bronze)
			_add_facade_windows(ctx.root_n, 26.0, m4_h, 24.0, m4_ctr, ctx.lid * 31 + 5, {"style": "warm", "fl_h": 3.4, "skip_bottom": 1.0, "skip_top": 1.0, "pitch": 3.6, "lit_pct": 42})
			for sx4 in [-14.2, 14.2]:
				var sh4_h: float = m4_h * 0.58
				_add_box(ctx.root_n, Vector3(6.4, sh4_h, 18.0), Vector3(sx4, y4_m + sh4_h * 0.5, -1.5), _mat_housing_plaster_warm)
				_add_parapet_roof(ctx.root_n, 6.4, 18.0, y4_m + sh4_h, Vector2(sx4, -1.5), _mat_trim_bronze, _mat_roof_slate, "none")
			# 顶段二次退台玻璃灯冠 + 古铜尖塔针
			var r4_y: float = y4_m + m4_h
			var cr4: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
			_add_parapet_roof(ctx.root_n, 26.0, 24.0, r4_y, Vector2(0.0, -1.5), cr4, _mat_roof_slate, "none")
			_add_box(ctx.root_n, Vector3(15.5, 9.2, 15.5), Vector3(0.0, r4_y + 4.6, -1.5), _mat_bronze_tower)
			_tbs(ctx.root_n, Vector3(16.4, 0.55, 16.4), Vector3(0.0, r4_y + 9.4, -1.5), _mat_led_gold, false)
			_add_box(ctx.root_n, Vector3(8.2, 4.4, 8.2), Vector3(0.0, r4_y + 11.8, -1.5), _mat_skylight_glass)
			_cyl(ctx.root_n, 0.36, 7.6, Vector3(0.0, r4_y + 17.6, -1.5), _mat_hq_gold, false)
			ctx.top_h = r4_y + 20.5
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.5, -1.5), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(-20.0, 0.72, -23.0)])
		else:
			# 现代银钢深玻错落双片板式摩天双塔 + 空中连桥大堂
			var p4m_h: float = 6.4
			_add_box(ctx.root_n, Vector3(38.0, p4m_h, 42.0), Vector3(0.0, 0.72 + p4m_h * 0.5, 0.0), _mat_stone_tower)
			_tbs(ctx.root_n, Vector3(38.4, 3.8, 42.4), Vector3(0.0, 0.72 + 2.0, 0.0), _mat_lobby_glow, false)
			_add_vertical_fins(ctx.root_n, 38.4, 5.2, 42.4, Vector3(0.0, 0.72 + 2.8, 0.0), 8, 9, 0.65, 0.45, _mat_metal_bright)
			_add_parapet_roof(ctx.root_n, 38.0, 42.0, 0.72 + p4m_h, Vector2.ZERO, _mat_metal_bright, _mat_roof_slate, "none")
			var b4a_h: float = clampf(ctx.h_main * 0.96, 56.0, 86.0)
			var b4a_ctr: Vector3 = Vector3(-9.2, 0.72 + p4m_h + b4a_h * 0.5, -4.5)
			_add_box(ctx.root_n, Vector3(14.0, b4a_h, 24.0), b4a_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 14.0, b4a_h, 24.0, b4a_ctr, 6, 10, 0.30, 0.42, _mat_metal_bright)
			_add_horizontal_bands(ctx.root_n, 14.0, b4a_h, 24.0, b4a_ctr, 5, 0.34, 0.42, _mat_dark_iron)
			_add_tower_lattice_wrap(ctx.root_n, 14.0, b4a_h, 24.0, b4a_ctr, _blue_lattice_mat, 0.40)
			var r4a: float = 0.72 + p4m_h + b4a_h
			var cr4m: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_metal_bright)
			_add_parapet_roof(ctx.root_n, 14.0, 24.0, r4a, Vector2(-9.2, -4.5), cr4m, _mat_roof_slate, "helipad")
			_tbs(ctx.root_n, Vector3(14.6, 4.2, 1.2), Vector3(-9.2, r4a + 2.1, -16.0), cr4m, false)
			var b4b_h: float = b4a_h * 0.76
			var b4b_ctr: Vector3 = Vector3(9.4, 0.72 + p4m_h + b4b_h * 0.5, 5.5)
			_add_box(ctx.root_n, Vector3(13.6, b4b_h, 21.0), b4b_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 13.6, b4b_h, 21.0, b4b_ctr, 6, 9, 0.28, 0.38, _mat_metal_bright)
			_add_tower_lattice_wrap(ctx.root_n, 13.6, b4b_h, 21.0, b4b_ctr, _blue_lattice_mat, 0.38)
			var r4b: float = 0.72 + p4m_h + b4b_h
			_add_parapet_roof(ctx.root_n, 13.6, 21.0, r4b, Vector2(9.4, 5.5), cr4m, _mat_roof_slate, "garden")
			# 空中云端大堂连廊
			var sl4_y: float = 0.72 + p4m_h + b4b_h * 0.66
			_tbs(ctx.root_n, Vector3(11.0, 4.4, 8.8), Vector3(0.0, sl4_y, 0.5), _mat_skylight_glass, true)
			_tbs(ctx.root_n, Vector3(11.4, 0.44, 9.2), Vector3(0.0, sl4_y + 2.35, 0.5), _mat_metal_bright, true)
			_tbs(ctx.root_n, Vector3(11.4, 0.44, 9.2), Vector3(0.0, sl4_y - 2.35, 0.5), _mat_metal_bright, true)
			ctx.top_h = r4a + 5.2
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-4.0, ctx.top_h + 2.4, -4.5), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, -23.0), Vector3(20.0, 0.72, 23.0)])

	elif ctx.lid == 3:
		# ======================================================================
		# 科研 1：燕园智研大厦（早期：学府青檐三翼合院科研馆+巨型洁白天象天文穹顶 / 1998+：深钴蓝主塔+唯一青碧实验翼楼+雷达球穹）
		# ======================================================================
		if not ctx.glass_era:
			_add_courtyard_wall(ctx.root_n, LOT_W - 4.0, LOT_D - 4.0, 0.72)
			_tbs(ctx.root_n, Vector3(18.0, 0.20, 14.0), Vector3(0.0, 0.82, 15.0), _mat_pitch_green, false)
			var e3_h: float = 16.5
			var e3_ctr: Vector3 = Vector3(0.0, 1.5 + e3_h * 0.5, -7.0)
			_tbs(ctx.root_n, Vector3(38.0, 0.85, 24.0), Vector3(0.0, 1.1, -7.0), _mat_trim_light, true)
			_add_box(ctx.root_n, Vector3(36.0, e3_h, 21.0), e3_ctr, _mat_civic_cream)
			_add_horizontal_bands(ctx.root_n, 36.4, e3_h, 21.4, e3_ctr, 3, 0.45, 0.55, _mat_civic_roof_sage)
			_add_facade_windows(ctx.root_n, 36.0, e3_h, 21.0, e3_ctr, ctx.lid * 37 + 1, {"style": "plaster", "fl_h": 3.8, "skip_bottom": 3.4, "skip_top": 0.6, "pitch": 3.5, "lit_pct": 44})
			# 左右前伸对称低翼学府合院（宽大低矮校园轮廓，彻底区别于高瘦塔楼）
			for wx3 in [-14.0, 14.0]:
				var w3_h: float = 11.2
				var w3_ctr: Vector3 = Vector3(wx3, 1.5 + w3_h * 0.5, 11.0)
				_add_box(ctx.root_n, Vector3(10.0, w3_h, 18.0), w3_ctr, _mat_civic_cream)
				_add_3d_punched_windows(ctx.root_n, 10.0, w3_h, 18.0, w3_ctr, 2, 3, ctx.lid * 37 + int(absf(wx3)), false, 15, 2)
				_add_parapet_roof(ctx.root_n, 10.0, 18.0, 1.5 + w3_h, Vector2(wx3, 11.0), _mat_civic_roof_sage, _mat_roof_slate, "none")
			_add_entrance_canopy(ctx.root_n, 16.0, 21.0, 1.5, 1.0, _mat_civic_roof_sage, _mat_trim_light)
			var r3_e: float = 1.5 + e3_h
			_add_parapet_roof(ctx.root_n, 36.0, 21.0, r3_e, Vector2(0.0, -7.0), _mat_civic_roof_sage, _mat_civic_roof_sage, "none")
			# 巨型标志性学府天文圆穹顶 + 深铁观星缝环
			_cyl(ctx.root_n, 8.2, 4.2, Vector3(0.0, r3_e + 2.1, -7.0), _mat_trim_light, true)
			_cyl(ctx.root_n, 8.6, 0.48, Vector3(0.0, r3_e + 4.3, -7.0), _mat_civic_roof_sage, false)
			_sph(ctx.root_n, 7.8, Vector3(0.0, r3_e + 5.0, -7.0), _mat_sign_panel)
			_tbs(ctx.root_n, Vector3(1.4, 8.2, 16.0), Vector3(0.0, r3_e + 8.6, -7.0), _mat_dark_iron, false)
			ctx.top_h = r3_e + 13.5
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.0, -7.0), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-6.0, 0.72, 16.0), Vector3(6.0, 0.72, 16.0), Vector3(-20.0, 0.72, -22.0), Vector3(20.0, 0.72, -22.0)])
		else:
			var pod_h: float = 6.2
			_add_box(ctx.root_n, Vector3(38.0, pod_h, 42.0), Vector3(0.0, 0.72 + pod_h * 0.5, 0.0), _mat_civic_cream)
			_add_horizontal_bands(ctx.root_n, 38.0, pod_h, 42.0, Vector3(0.0, 0.72 + pod_h * 0.5, 0.0), 1, 0.40, 0.46, _mat_trim_light)
			_add_parapet_roof(ctx.root_n, 38.0, 42.0, 0.72 + pod_h, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
			_add_terrace_planters(ctx.root_n, 36.2, 40.2, 0.72 + pod_h + 0.25, Vector2.ZERO, _mat_trim_light)
			_add_shopfront_podium(ctx.root_n, 38.0, 42.0, 0.72, ctx.lid + 11)
			_add_entrance_canopy(ctx.root_n, 38.0, 42.0, 0.72, 1.0, _mat_skylight_glass, _mat_trim_blue)
			var t1_h: float = clampf(ctx.h_main * 0.96, 56.0, 86.0)
			var t1_w: float = 20.0
			var t1_d: float = 23.0
			var t1_ctr: Vector3 = Vector3(-8.2, 0.72 + pod_h + t1_h * 0.5, -5.5)
			_add_box(ctx.root_n, Vector3(t1_w, t1_h, t1_d), t1_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, t1_w, t1_h, t1_d, t1_ctr, 11, 12, 0.22, 0.42, _mat_trim_blue)
			_add_horizontal_bands(ctx.root_n, t1_w, t1_h, t1_d, t1_ctr, 5, 0.40, 0.44, _mat_trim_blue)
			_add_tower_lattice_wrap(ctx.root_n, t1_w, t1_h, t1_d, t1_ctr, _blue_lattice_mat, 0.44)
			for s_sp in [-1.0, 1.0]:
				_tbs(ctx.root_n, Vector3(0.76, t1_h, 0.62), Vector3(t1_ctr.x, t1_ctr.y, t1_ctr.z + s_sp * (t1_d * 0.5 + 0.24)), _mat_metal_bright, true)
				_tbs(ctx.root_n, Vector3(0.62, t1_h, 0.76), Vector3(t1_ctr.x + s_sp * (t1_w * 0.5 + 0.24), t1_ctr.y, t1_ctr.z), _mat_metal_bright, true)
			var t2_h: float = 26.0
			var t2_ctr: Vector3 = Vector3(9.5, 0.72 + pod_h + t2_h * 0.5, 7.5)
			_add_box(ctx.root_n, Vector3(17.0, t2_h, 20.0), t2_ctr, _mat_mint_stone)
			_add_horizontal_bands(ctx.root_n, 17.0, t2_h, 20.0, t2_ctr, 4, 0.36, 0.42, _mat_trim_light)
			_add_3d_punched_windows(ctx.root_n, 17.0, t2_h, 20.0, t2_ctr, 3, 4, ctx.lid * 31 + 7, true, 15, 4)
			for csx in [-1.0, 1.0]:
				for csz in [-1.0, 1.0]:
					_tbs(ctx.root_n, Vector3(0.82, t2_h + 0.3, 0.82), Vector3(t2_ctr.x + csx * 8.2, t2_ctr.y, t2_ctr.z + csz * 9.7), _mat_mint_glow, false)
			_tbs(ctx.root_n, Vector3(17.6, 1.0, 20.6), Vector3(9.5, 0.72 + pod_h + t2_h - 0.60, 7.5), _mat_mint_glow, false)
			_add_parapet_roof(ctx.root_n, 17.0, 20.0, 0.72 + pod_h + t2_h, Vector2(9.5, 7.5), _mat_trim_light, _mat_roof_slate, "helipad")
			var br_y: float = 0.72 + pod_h + t2_h * 0.58
			_tbs(ctx.root_n, Vector3(10.0, 3.0, 5.2), Vector3(0.8, br_y, 1.2), _mat_skylight_glass, true)
			_tbs(ctx.root_n, Vector3(10.4, 0.46, 5.7), Vector3(0.8, br_y - 1.6, 1.2), _mat_metal_bright, true)
			_tbs(ctx.root_n, Vector3(10.4, 0.46, 5.7), Vector3(0.8, br_y + 1.6, 1.2), _mat_trim_blue, true)
			var roof1_y: float = 0.72 + pod_h + t1_h
			_add_parapet_roof(ctx.root_n, t1_w, t1_d, roof1_y, Vector2(t1_ctr.x, t1_ctr.z), _mat_trim_blue, _mat_roof_slate, "service")
			var crown_glow: Material = _mat_hq_gold if ctx.is_owned else _mat_canal_rim
			for csx in [-1.0, 1.0]:
				for csz in [-1.0, 1.0]:
					_tbs(ctx.root_n, Vector3(0.64, 4.0, 0.64), Vector3(t1_ctr.x + csx * 9.5, roof1_y + 2.0, t1_ctr.z + csz * 11.0), _mat_trim_blue, true)
			_tbs(ctx.root_n, Vector3(t1_w + 0.4, 0.32, 0.48), Vector3(t1_ctr.x, roof1_y + 3.8, t1_ctr.z + 11.1), crown_glow, false)
			_tbs(ctx.root_n, Vector3(t1_w + 0.4, 0.32, 0.48), Vector3(t1_ctr.x, roof1_y + 3.8, t1_ctr.z - 11.1), crown_glow, false)
			_tbs(ctx.root_n, Vector3(0.48, 0.32, t1_d + 0.4), Vector3(t1_ctr.x + 9.6, roof1_y + 3.8, t1_ctr.z), crown_glow, false)
			_tbs(ctx.root_n, Vector3(0.48, 0.32, t1_d + 0.4), Vector3(t1_ctr.x - 9.6, roof1_y + 3.8, t1_ctr.z), crown_glow, false)
			_cyl(ctx.root_n, 2.2, 1.6, Vector3(t1_ctr.x + 4.2, roof1_y + 1.2, t1_ctr.z - 5.2), _mat_trim_light, true)
			_sph(ctx.root_n, 2.6, Vector3(t1_ctr.x + 4.2, roof1_y + 3.2, t1_ctr.z - 5.2), _mat_sign_panel)
			_cyl(ctx.root_n, 0.32, 3.4, Vector3(t1_ctr.x - 4.8, roof1_y + 2.1, t1_ctr.z + 5.0), _mat_metal_bright, false)
			_cyl(ctx.root_n, 2.1, 0.32, Vector3(t1_ctr.x - 4.8, roof1_y + 4.0, t1_ctr.z + 5.0), _mat_metal_bright, false, Vector3(0.55, 0.4, 0.0))
			ctx.top_h = roof1_y + 5.8
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(t1_ctr.x, roof1_y + 6.8, t1_ctr.z), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(19.5, 0.72, -21.0), Vector3(-19.5, 0.72, 21.0), Vector3(19.5, 0.72, 21.0)])

	elif ctx.lid == 9:
		# ======================================================================
		# 科研 2：学院路创新中心（早期：薄荷青石材悬挑实验室+深蓝玻璃报告厅+双卫星天线与银塔 / 1998+：错落双子蓝玻尖塔+光伏阵）
		# ======================================================================
		if not ctx.glass_era:
			var m9_h: float = 21.2
			var m9_ctr: Vector3 = Vector3(-5.0, 1.4 + m9_h * 0.5, -7.5)
			_tbs(ctx.root_n, Vector3(36.0, 0.75, 26.0), Vector3(-5.0, 1.05, -7.5), _mat_trim_light, true)
			_add_box(ctx.root_n, Vector3(33.0, m9_h, 22.0), m9_ctr, _mat_mint_stone)
			# 标志性深出挑水平蓝银遮阳百叶带
			_add_horizontal_bands(ctx.root_n, 33.8, m9_h, 22.8, m9_ctr, 6, 0.44, 0.92, _mat_trim_blue, _mat_metal_bright)
			_add_facade_windows(ctx.root_n, 33.0, m9_h, 22.0, m9_ctr, ctx.lid * 43 + 3, {"style": "factory", "fl_h": 3.4, "skip_bottom": 3.4, "skip_top": 0.4, "pitch": 3.2, "lit_pct": 50})
			_add_parapet_roof(ctx.root_n, 33.0, 22.0, 1.4 + m9_h, Vector2(-5.0, -7.5), _mat_trim_blue, _mat_roof_slate, "none")
			# 东南悬挑深蓝玻璃阶梯学术报告厅（底层架空银柱）
			for spx9 in [3.0, 16.0]:
				for spz9 in [9.5, 20.5]:
					_cyl(ctx.root_n, 0.85, 3.6, Vector3(spx9, 2.5, spz9), _mat_metal_bright, true)
			var l9_ctr: Vector3 = Vector3(9.5, 9.6, 15.0)
			_add_box(ctx.root_n, Vector3(21.0, 10.6, 16.0), l9_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 21.2, 10.6, 16.2, l9_ctr, 6, 4, 0.36, 0.36, _mat_metal_bright)
			_tbs(ctx.root_n, Vector3(21.8, 0.36, 16.8), Vector3(9.5, 15.0, 15.0), _mat_canal_rim, false)
			_add_parapet_roof(ctx.root_n, 21.0, 16.0, 15.0, Vector2(9.5, 15.0), _mat_metal_bright, _mat_roof_slate, "none")
			# 屋顶双卫星通信碟阵 + 高耸银色微波通信桅杆
			for dx9 in [-11.5, 1.5]:
				_cyl(ctx.root_n, 0.36, 4.0, Vector3(dx9, 1.4 + m9_h + 2.0, -7.5), _mat_metal_bright, false)
				_cyl(ctx.root_n, 2.6, 0.36, Vector3(dx9, 1.4 + m9_h + 4.3, -7.5), _mat_sign_panel, false, Vector3(0.5, 0.35, 0.0))
			_cyl(ctx.root_n, 0.42, 11.5, Vector3(-5.0, 1.4 + m9_h + 5.8, -12.5), _mat_metal_bright, false)
			_tbs(ctx.root_n, Vector3(0.62, 0.62, 0.62), Vector3(-5.0, 1.4 + m9_h + 11.8, -12.5), _mat_beacon_red, false)
			ctx.top_h = 1.4 + m9_h + 12.0
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-5.0, ctx.top_h + 2.2, -7.5), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(-19.0, 0.72, 20.0), Vector3(-9.0, 0.72, 22.0), Vector3(20.0, 0.72, -21.0)])
		else:
			var pod9_h: float = 6.2
			_add_box(ctx.root_n, Vector3(38.0, pod9_h, 42.0), Vector3(0.0, 0.72 + pod9_h * 0.5, 0.0), _mat_civic_cream)
			_add_horizontal_bands(ctx.root_n, 38.0, pod9_h, 42.0, Vector3(0.0, 0.72 + pod9_h * 0.5, 0.0), 1, 0.40, 0.46, _mat_trim_light)
			_add_parapet_roof(ctx.root_n, 38.0, 42.0, 0.72 + pod9_h, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
			_add_terrace_planters(ctx.root_n, 36.2, 40.2, 0.72 + pod9_h + 0.25, Vector2.ZERO, _mat_trim_light)
			_add_entrance_canopy(ctx.root_n, 38.0, 42.0, 0.72, 1.0, _mat_skylight_glass, _mat_trim_blue)
			var sh1_h: float = clampf(ctx.h_main * 0.90, 52.0, 78.0)
			var sh1_ctr: Vector3 = Vector3(-7.0, 0.72 + pod9_h + sh1_h * 0.5, -5.0)
			_add_box(ctx.root_n, Vector3(19.0, sh1_h, 21.0), sh1_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 19.0, sh1_h, 21.0, sh1_ctr, 10, 11, 0.22, 0.38, _mat_trim_blue)
			_add_horizontal_bands(ctx.root_n, 19.0, sh1_h, 21.0, sh1_ctr, 4, 0.38, 0.42, _mat_metal_bright)
			_add_tower_lattice_wrap(ctx.root_n, 19.0, sh1_h, 21.0, sh1_ctr, _blue_lattice_mat, 0.42)
			var sh1_roof: float = 0.72 + pod9_h + sh1_h
			_add_parapet_roof(ctx.root_n, 19.0, 21.0, sh1_roof, Vector2(sh1_ctr.x, sh1_ctr.z), _mat_metal_bright, _mat_roof_slate, "service")
			_add_box(ctx.root_n, Vector3(12.5, 8.5, 13.5), Vector3(sh1_ctr.x, sh1_roof + 4.25, sh1_ctr.z), _mat_glass_tower)
			_cyl(ctx.root_n, 0.32, 9.5, Vector3(sh1_ctr.x, sh1_roof + 13.0, sh1_ctr.z), _mat_metal_bright, false)
			_tbs(ctx.root_n, Vector3(0.55, 0.55, 0.55), Vector3(sh1_ctr.x, sh1_roof + 18.0, sh1_ctr.z), _mat_beacon_red, false)
			var sh2_h: float = sh1_h * 0.62
			var sh2_ctr: Vector3 = Vector3(9.5, 0.72 + pod9_h + sh2_h * 0.5, 7.5)
			_add_box(ctx.root_n, Vector3(15.5, sh2_h, 18.0), sh2_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 15.5, sh2_h, 18.0, sh2_ctr, 8, 9, 0.22, 0.34, _mat_trim_blue)
			_add_tower_lattice_wrap(ctx.root_n, 15.5, sh2_h, 18.0, sh2_ctr, _blue_lattice_mat, 0.38)
			_add_parapet_roof(ctx.root_n, 15.5, 18.0, 0.72 + pod9_h + sh2_h, Vector2(sh2_ctr.x, sh2_ctr.z), _mat_trim_blue, _mat_roof_slate, "garden")
			var sh2_roof: float = 0.72 + pod9_h + sh2_h
			for pv_i in range(-1, 2):
				_tbs(ctx.root_n, Vector3(3.2, 0.24, 9.6), Vector3(sh2_ctr.x + float(pv_i) * 4.0, sh2_roof + 1.0, sh2_ctr.z), _mat_solar, false, Vector3(0.0, 0.0, 0.26))
			var br2_y: float = 0.72 + pod9_h + sh2_h * 0.68
			_tbs(ctx.root_n, Vector3(9.5, 3.2, 5.2), Vector3(1.5, br2_y, 1.5), _mat_skylight_glass, true)
			_tbs(ctx.root_n, Vector3(9.8, 0.42, 5.6), Vector3(1.5, br2_y - 1.7, 1.5), _mat_metal_bright, true)
			_tbs(ctx.root_n, Vector3(9.8, 0.42, 5.6), Vector3(1.5, br2_y + 1.7, 1.5), _mat_metal_bright, true)
			ctx.top_h = sh1_roof + 14.5
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(sh1_ctr.x, sh1_roof + 12.0, sh1_ctr.z), ctx.is_owned, not ctx.rival_name.is_empty())
			_scatter_lot_trees(ctx.root_n, [Vector3(19.5, 0.72, -21.0), Vector3(-19.5, 0.72, 21.0), Vector3(19.5, 0.72, 21.0)])



func _build_landmark_factory_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.lid == 2 or (ctx.is_custom_dev and ctx.role == "factory" and ctx.lid % 2 == 0):
		# ======================================================================
		# 工厂 1：西郊微电子工场（经典 5 跨锯齿北光天窗厂房 + 3 联卸货月台 + 双银储罐 + 红白烟囱）
		# ======================================================================
		_add_courtyard_wall(ctx.root_n, LOT_W - 4.0, LOT_D - 4.0, 0.72)
		_add_box(ctx.root_n, Vector3(41.0, 10.2, 31.0), Vector3(0.0, 5.82, -8.0), _mat_factory_wall)
		_add_vertical_fins(ctx.root_n, 41.0, 10.2, 31.0, Vector3(0.0, 5.82, -8.0), 6, 5, 0.44, 0.38, _mat_metal_bright)
		_add_facade_windows(ctx.root_n, 41.0, 10.2, 31.0, Vector3(0.0, 5.82, -8.0), ctx.lid * 19 + 9, {"style": "factory", "fins_x": 6, "fins_z": 5, "skip_bottom": 5.6, "skip_top": 0.9, "fl_h": 3.4, "bands": false, "lit_pct": 52})
		for si in range(-2, 3):
			var sx_f: float = float(si) * 7.8
			_tbs(ctx.root_n, Vector3(7.7, 0.52, 31.0), Vector3(sx_f, 12.2, -8.0), _mat_roof_warm, true, Vector3(0.0, 0.0, 0.28))
			_tbs(ctx.root_n, Vector3(0.38, 2.2, 30.4), Vector3(sx_f + 3.55, 11.95, -8.0), _mat_skylight_glass, false)
			_cyl(ctx.root_n, 0.65, 1.05, Vector3(sx_f - 1.4, 13.1, -14.0), _mat_metal_bright, false)
			_cyl(ctx.root_n, 0.65, 1.05, Vector3(sx_f - 1.4, 13.1, -2.0), _mat_metal_bright, false)
		_tbs(ctx.root_n, Vector3(19.5, 1.05, 3.2), Vector3(-4.0, 1.25, 9.2), _mat_concrete, true)
		_tbs(ctx.root_n, Vector3(19.7, 0.30, 0.32), Vector3(-4.0, 1.72, 10.8), _mat_safety_yellow, false)
		_tbs(ctx.root_n, Vector3(19.0, 0.45, 4.4), Vector3(-4.0, 5.4, 9.8), _mat_metal_bright, true)
		for bi_d in range(-1, 2):
			var dx_b: float = -4.0 + float(bi_d) * 6.0
			_tbs(ctx.root_n, Vector3(4.4, 3.4, 0.35), Vector3(dx_b, 3.5, 7.65), _mat_dark_iron, false)
			for rib_y in [2.3, 3.1, 3.9, 4.7]:
				_tbs(ctx.root_n, Vector3(4.1, 0.14, 0.42), Vector3(dx_b, rib_y, 7.72), _mat_metal_bright, false)
		var anx_ctr: Vector3 = Vector3(-8.0, 8.2, 17.5)
		_add_box(ctx.root_n, Vector3(25.0, 14.8, 14.5), anx_ctr, _mat_civic_cream)
		_add_horizontal_bands(ctx.root_n, 25.0, 14.8, 14.5, anx_ctr, 3, 0.42, 0.44, _mat_trim_light)
		_add_3d_punched_windows(ctx.root_n, 25.0, 14.8, 14.5, anx_ctr, 4, 2, ctx.lid * 17 + 3, false, 15, 3)
		_add_entrance_canopy(ctx.root_n, 25.0, 14.5, 0.72, 1.0, _mat_roof_warm, _mat_metal_bright)
		_add_parapet_roof(ctx.root_n, 25.0, 14.5, 15.6, Vector2(-8.0, 17.5), _mat_roof_warm, _mat_roof_slate, "service")
		for silo in [{"x": 12.8, "r": 2.9, "h": 11.0}, {"x": 18.8, "r": 2.5, "h": 9.4}]:
			var sx_s: float = float(silo["x"])
			var sr_s: float = float(silo["r"])
			var sh_s: float = float(silo["h"])
			_cyl(ctx.root_n, sr_s, sh_s, Vector3(sx_s, 0.72 + sh_s * 0.5, 17.2), _mat_metal_bright, true)
			_sph(ctx.root_n, sr_s * 0.96, Vector3(sx_s, 0.72 + sh_s, 17.2), _mat_trim_light)
			_cyl(ctx.root_n, sr_s + 0.32, 0.30, Vector3(sx_s, 0.72 + sh_s * 0.65, 17.2), _mat_dark_iron, false)
		_tbs(ctx.root_n, Vector3(7.6, 0.85, 1.05), Vector3(15.8, 9.2, 17.2), _mat_trim_bronze, true)
		_cyl(ctx.root_n, 1.7, 21.0, Vector3(17.8, 11.2, 9.6), _mat_concrete, true)
		_cyl(ctx.root_n, 1.88, 1.4, Vector3(17.8, 16.5, 9.6), _mat_rival_red, false)
		_tbs(ctx.root_n, Vector3(0.62, 0.62, 0.62), Vector3(17.8, 22.1, 9.6), _mat_beacon_red, false)
		_scatter_lot_trees(ctx.root_n, [Vector3(-21.0, 0.72, 22.0), Vector3(21.0, 0.72, 23.0)])
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-5.0, 21.0, 10.0), ctx.is_owned, not ctx.rival_name.is_empty())
		ctx.top_h = 22.5

	elif ctx.lid == 13 or (ctx.is_custom_dev and ctx.role == "factory"):
		# ======================================================================
		# 工厂 2：永丰精密制造园（全新现代洁净室芯片/精密制造园区：银白洁净主厂房 + 光伏顶棚 + 3联冷却塔 + 高架银色管廊 + 蓝玻中控楼）
		# ======================================================================
		_add_courtyard_wall(ctx.root_n, LOT_W - 4.0, LOT_D - 4.0, 0.72)
		var fab_ctr: Vector3 = Vector3(0.0, 0.72 + 6.2, -9.5)
		_add_box(ctx.root_n, Vector3(42.0, 12.4, 26.0), fab_ctr, _mat_civic_cream)
		_add_vertical_fins(ctx.root_n, 42.2, 12.4, 26.2, fab_ctr, 9, 5, 0.45, 0.42, _mat_trim_blue)
		_add_horizontal_bands(ctx.root_n, 42.2, 12.4, 26.2, fab_ctr, 2, 0.42, 0.46, _mat_metal_bright)
		_add_parapet_roof(ctx.root_n, 42.0, 26.0, 13.12, Vector2(0.0, -9.5), _mat_trim_blue, _mat_roof_slate, "none")
		# 屋顶光伏发电阵 + 3 联洁净室银色冷却塔
		for pv13 in range(-3, 2):
			_tbs(ctx.root_n, Vector3(4.2, 0.24, 15.0), Vector3(float(pv13) * 5.2 - 3.0, 14.0, -9.5), _mat_solar, false, Vector3(0.0, 0.0, 0.22))
		for ct13 in [-16.0, -9.5, -3.0]:
			_cyl(ctx.root_n, 2.3, 4.4, Vector3(15.5, 15.3, ct13), _mat_metal_bright, true)
			_cyl(ctx.root_n, 2.45, 0.4, Vector3(15.5, 17.6, ct13), _mat_dark_iron, false)
		# 南侧蓝玻研发中控楼
		var ctl13_ctr: Vector3 = Vector3(6.0, 0.72 + 5.8, 16.0)
		_add_box(ctx.root_n, Vector3(26.0, 11.6, 13.0), ctl13_ctr, _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 26.2, 11.6, 13.2, ctl13_ctr, 7, 3, 0.28, 0.34, _mat_metal_bright)
		_add_parapet_roof(ctx.root_n, 26.0, 13.0, 12.32, Vector2(6.0, 16.0), _mat_metal_bright, _mat_roof_slate, "none")
		# 高架银色工艺管廊连桥 + 白色球形液氮储罐
		_tbs(ctx.root_n, Vector3(3.2, 2.4, 15.0), Vector3(4.0, 9.0, 4.5), _mat_metal_bright, true)
		_tbs(ctx.root_n, Vector3(3.5, 0.32, 15.2), Vector3(4.0, 10.35, 4.5), _mat_canal_rim, false)
		_cyl(ctx.root_n, 1.2, 3.6, Vector3(-14.5, 2.5, 15.5), _mat_dark_iron, false)
		_sph(ctx.root_n, 4.4, Vector3(-14.5, 6.8, 15.5), _mat_sign_panel)
		_cyl(ctx.root_n, 4.6, 0.32, Vector3(-14.5, 6.8, 15.5), _mat_dark_iron, false)
		_scatter_lot_trees(ctx.root_n, [Vector3(-21.0, 0.72, 22.0), Vector3(21.0, 0.72, 23.0)])
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, 19.5, -5.0), ctx.is_owned, not ctx.rival_name.is_empty())
		ctx.top_h = 19.8



func _build_landmark_office_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.lid == 5:
		# ======================================================================
		# 商办 1：知春商办中心（三翼暖石灰花园商办组团 + 中央绿化庭院与阳台）
		# ======================================================================
		_add_courtyard_wall(ctx.root_n, LOT_W - 3.6, LOT_D - 3.6, 0.72)
		_tbs(ctx.root_n, Vector3(16.0, 0.22, 20.0), Vector3(10.0, 0.84, 8.0), _mat_pitch_green, false)
		var n_h: float = 27.0
		var n_ctr: Vector3 = Vector3(-6.5, 1.7 + n_h * 0.5, -14.5)
		_tbs(ctx.root_n, Vector3(31.8, 1.0, 17.8), Vector3(-6.5, 1.2, -14.5), _mat_trim_light, true)
		_add_box(ctx.root_n, Vector3(31.0, n_h, 17.0), n_ctr, _mat_housing_plaster)
		_add_horizontal_bands(ctx.root_n, 31.0, n_h, 17.0, n_ctr, 5, 0.34, 0.40, _mat_trim_light)
		_add_3d_punched_windows(ctx.root_n, 31.0, n_h, 17.0, n_ctr, 5, 3, ctx.lid * 37 + 1, false, 14, 5)
		_add_apartment_balconies(ctx.root_n, 31.0, n_h, 17.0, n_ctr, 1.0, ctx.lid * 37 + 2)
		_add_parapet_roof(ctx.root_n, 31.0, 17.0, 1.7 + n_h, Vector2(-6.5, -14.5), _mat_trim_light, _mat_roof_slate, "service")
		var w_h: float = 19.5
		var w_ctr: Vector3 = Vector3(-11.5, 1.7 + w_h * 0.5, 11.5)
		_tbs(ctx.root_n, Vector3(18.8, 1.0, 24.8), Vector3(-11.5, 1.2, 11.5), _mat_trim_light, true)
		_add_box(ctx.root_n, Vector3(18.0, w_h, 24.0), w_ctr, _mat_civic_cream)
		_add_horizontal_bands(ctx.root_n, 18.0, w_h, 24.0, w_ctr, 4, 0.32, 0.38, _mat_trim_light)
		_add_3d_punched_windows(ctx.root_n, 18.0, w_h, 24.0, w_ctr, 3, 4, ctx.lid * 37 + 5, false, 15, 4)
		_add_parapet_roof(ctx.root_n, 18.0, 24.0, 1.7 + w_h, Vector2(-11.5, 11.5), _mat_trim_light, _mat_concrete, "service")
		var e_h: float = 12.8
		var e_ctr: Vector3 = Vector3(12.5, 1.7 + e_h * 0.5, -9.0)
		_add_box(ctx.root_n, Vector3(14.5, e_h, 18.0), e_ctr, _mat_housing_plaster)
		_add_3d_punched_windows(ctx.root_n, 14.5, e_h, 18.0, e_ctr, 2, 3, ctx.lid * 37 + 9, false)
		_add_parapet_roof(ctx.root_n, 14.5, 18.0, 1.7 + e_h, Vector2(12.5, -9.0), _mat_roof_warm, _mat_concrete, "none")
		_scatter_lot_trees(ctx.root_n, [Vector3(9.5, 0.72, 6.0), Vector3(14.5, 0.72, 14.0), Vector3(4.0, 0.72, 16.0)])
		ctx.top_h = 1.7 + n_h + 3.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-6.5, ctx.top_h + 2.4, -14.5), ctx.is_owned, not ctx.rival_name.is_empty())

	elif ctx.lid == 8:
		# ======================================================================
		# 商办 2：海淀科贸大楼（告别与 5 号楼重复！全新转角圆柱玻璃穹顶科贸大厦 + 环绕古铜遮阳百叶 + L形石材裙楼）
		# ======================================================================
		var p8_h: float = 6.2
		_add_box(ctx.root_n, Vector3(36.0, p8_h, 38.0), Vector3(0.0, 0.72 + p8_h * 0.5, 0.0), _mat_housing_plaster_warm)
		_add_shopfront_podium(ctx.root_n, 36.0, 38.0, 0.72, ctx.lid + 5)
		_add_entrance_canopy(ctx.root_n, 36.0, 38.0, 0.72, 1.0, _mat_trim_bronze, _mat_trim_light)
		_add_parapet_roof(ctx.root_n, 36.0, 38.0, 0.72 + p8_h, Vector2.ZERO, _mat_trim_bronze, _mat_concrete, "none")
		var y8_b: float = 0.72 + p8_h
		# 主石材商办方塔（偏西北）
		var t8_h: float = 25.0
		var t8_ctr: Vector3 = Vector3(-4.5, y8_b + t8_h * 0.5, -5.0)
		_add_box(ctx.root_n, Vector3(23.0, t8_h, 23.0), t8_ctr, _mat_stone_tower)
		_add_horizontal_bands(ctx.root_n, 23.2, t8_h, 23.2, t8_ctr, 5, 0.38, 0.45, _mat_trim_bronze)
		_add_facade_windows(ctx.root_n, 23.0, t8_h, 23.0, t8_ctr, ctx.lid * 29 + 7, {"style": "warm", "fl_h": 3.5, "skip_bottom": 1.0, "skip_top": 0.6, "pitch": 3.5, "lit_pct": 44})
		_add_parapet_roof(ctx.root_n, 23.0, 23.0, y8_b + t8_h, Vector2(-4.5, -5.0), _mat_trim_bronze, _mat_roof_slate, "service")
		# 标志性东南转角通高圆柱玻璃旋转厅（环绕深铁/金属圆环与顶穹）
		var rot_h: float = 30.0
		_cyl(ctx.root_n, 8.8, rot_h, Vector3(8.5, y8_b + rot_h * 0.5, 7.5), _mat_metal_bright, true)
		for ri8 in range(1, 6):
			_cyl(ctx.root_n, 9.25, 0.42, Vector3(8.5, y8_b + float(ri8) * 5.6, 7.5), _mat_dark_iron, false)
		_cyl(ctx.root_n, 9.4, 0.55, Vector3(8.5, y8_b + rot_h + 0.1, 7.5), _mat_hq_gold if ctx.is_owned else _mat_dark_iron, false)
		_sph(ctx.root_n, 6.2, Vector3(8.5, y8_b + rot_h + 1.0, 7.5), _mat_sign_panel)
		ctx.top_h = y8_b + rot_h + 7.2
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(2.0, ctx.top_h + 2.0, 1.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 22.0), Vector3(20.0, 0.72, -22.0), Vector3(-20.0, 0.72, -22.0)])

	elif ctx.lid == 10:
		# ======================================================================
		# 商办 3：环宇科创中心（错位悬挑三叠空中花园魔方塔：每层错角退台形成空中绿洲露台 + 白石竖肋 + 顶部古铜花架）
		# ======================================================================
		var p10_h: float = 6.6
		_add_box(ctx.root_n, Vector3(36.0, p10_h, 40.0), Vector3(0.0, 0.72 + p10_h * 0.5, 0.0), _mat_civic_cream)
		_add_shopfront_podium(ctx.root_n, 36.0, 40.0, 0.72, ctx.lid + 17)
		_add_entrance_canopy(ctx.root_n, 36.0, 40.0, 0.72, 1.0, _mat_trim_blue, _mat_trim_light)
		_add_parapet_roof(ctx.root_n, 36.0, 40.0, 0.72 + p10_h, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
		var y10: float = 0.72 + p10_h
		# 第一叠（偏西）
		var c10a_h: float = 17.5
		var c10a_ctr: Vector3 = Vector3(-4.2, y10 + c10a_h * 0.5, -2.5)
		_add_box(ctx.root_n, Vector3(25.0, c10a_h, 28.0), c10a_ctr, _mat_stone_tower)
		_add_vertical_fins(ctx.root_n, 25.0, c10a_h, 28.0, c10a_ctr, 6, 7, 0.42, 0.36, _mat_trim_light)
		_add_facade_windows(ctx.root_n, 25.0, c10a_h, 28.0, c10a_ctr, ctx.lid * 19 + 1, {"fins_x": 6, "fins_z": 7})
		_add_parapet_roof(ctx.root_n, 25.0, 28.0, y10 + c10a_h, Vector2(-4.2, -2.5), _mat_trim_light, _mat_concrete, "none")
		_add_terrace_planters(ctx.root_n, 23.2, 26.2, y10 + c10a_h + 0.25, Vector2(-4.2, -2.5), _mat_trim_light)
		# 第二叠（偏东北错位悬挑）
		var y10b: float = y10 + c10a_h
		var c10b_h: float = 16.0
		var c10b_ctr: Vector3 = Vector3(3.6, y10b + c10b_h * 0.5, -5.0)
		_add_box(ctx.root_n, Vector3(22.0, c10b_h, 23.0), c10b_ctr, _mat_mint_stone)
		_add_vertical_fins(ctx.root_n, 22.0, c10b_h, 23.0, c10b_ctr, 5, 5, 0.36, 0.32, _mat_trim_light)
		_add_facade_windows(ctx.root_n, 22.0, c10b_h, 23.0, c10b_ctr, ctx.lid * 19 + 7, {"fins_x": 5, "fins_z": 5})
		_add_parapet_roof(ctx.root_n, 22.0, 23.0, y10b + c10b_h, Vector2(3.6, -5.0), _mat_trim_bronze, _mat_concrete, "none")
		_add_terrace_planters(ctx.root_n, 20.4, 21.4, y10b + c10b_h + 0.25, Vector2(3.6, -5.0), _mat_trim_bronze)
		# 第三叠（偏南收冠玻璃盒 + 古铜顶架）
		var y10c: float = y10b + c10b_h
		var c10c_h: float = 13.5
		var c10c_ctr: Vector3 = Vector3(-1.0, y10c + c10c_h * 0.5, -2.0)
		_add_box(ctx.root_n, Vector3(16.5, c10c_h, 17.5), c10c_ctr, _mat_glass_tower)
		_add_vertical_fins(ctx.root_n, 16.5, c10c_h, 17.5, c10c_ctr, 4, 4, 0.30, 0.32, _mat_trim_bronze)
		var r10_y: float = y10c + c10c_h
		var cr10: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
		_add_parapet_roof(ctx.root_n, 16.5, 17.5, r10_y, Vector2(-1.0, -2.0), cr10, _mat_roof_slate, "garden")
		ctx.top_h = r10_y + 4.8
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-1.0, ctx.top_h + 2.4, -2.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(-20.0, 0.72, -23.0)])



func _build_custom_store_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.role == "store" or ctx.zt == "mall":
		# ======================================================================
		# 玩家自建商业卖场（按地块号分 2 套独立旗舰商城造型，告别套用办公楼）
		# ======================================================================
		var sb: float = 1.4
		if ctx.lid % 2 == 0:
			# 变体 A：星光玻璃中庭旗舰卖场 + 悬挑发光展厅层 + 转角数码灯柱
			_tbs(ctx.root_n, Vector3(42.0, 0.7, 44.0), Vector3(0.0, 1.05, 0.0), _mat_trim_light, true)
			_add_box(ctx.root_n, Vector3(39.0, 8.8, 41.0), Vector3(0.0, sb + 4.4, 0.0), _mat_civic_cream)
			_tbs(ctx.root_n, Vector3(39.4, 4.2, 41.4), Vector3(0.0, sb + 2.2, 0.0), _mat_lobby_glow, false)
			_add_shopfront_podium(ctx.root_n, 39.0, 41.0, sb, ctx.lid + 23)
			_add_entrance_canopy(ctx.root_n, 39.0, 41.0, sb, 1.0, _mat_trim_bronze, _mat_led_gold)
			_add_box(ctx.root_n, Vector3(34.0, 7.6, 36.0), Vector3(0.0, sb + 8.8 + 3.8, 0.0), _mat_skylight_glass)
			_add_vertical_fins(ctx.root_n, 34.2, 7.6, 36.2, Vector3(0.0, sb + 12.6, 0.0), 7, 7, 0.34, 0.34, _mat_trim_bronze)
			var rm_a: float = sb + 16.4
			_tbs(ctx.root_n, Vector3(35.4, 0.65, 37.4), Vector3(0.0, rm_a + 0.3, 0.0), _mat_hq_gold if ctx.is_owned else _mat_trim_bronze, false)
			_tbs(ctx.root_n, Vector3(35.8, 0.24, 37.8), Vector3(0.0, rm_a + 0.75, 0.0), _mat_led_gold, false)
			_add_parapet_roof(ctx.root_n, 34.0, 36.0, rm_a + 0.6, Vector2.ZERO, _mat_trim_bronze, _mat_roof_slate, "skylight")
			ctx.top_h = rm_a + 5.2
		else:
			# 变体 B：三阶梯退台数码商业中心 + 发光霓虹环带 + 屋顶露天展演台
			_tbs(ctx.root_n, Vector3(43.0, 0.7, 45.0), Vector3(0.0, 1.05, 0.0), _mat_trim_light, true)
			_add_box(ctx.root_n, Vector3(40.0, 6.2, 42.0), Vector3(0.0, sb + 3.1, 0.0), _mat_housing_plaster_warm)
			_tbs(ctx.root_n, Vector3(40.4, 3.6, 42.4), Vector3(0.0, sb + 1.9, 0.0), _mat_lobby_glow, false)
			_add_shopfront_podium(ctx.root_n, 40.0, 42.0, sb, ctx.lid + 31)
			_add_entrance_canopy(ctx.root_n, 40.0, 42.0, sb, 1.0, _mat_trim_blue, _mat_canal_rim)
			_add_box(ctx.root_n, Vector3(32.0, 5.8, 34.0), Vector3(0.0, sb + 6.2 + 2.9, -1.0), _mat_stone_tower)
			_tbs(ctx.root_n, Vector3(32.6, 0.34, 34.6), Vector3(0.0, sb + 12.1, -1.0), _mat_canal_rim, false)
			_add_terrace_planters(ctx.root_n, 38.0, 40.0, sb + 6.45, Vector2.ZERO, _mat_trim_light)
			_add_box(ctx.root_n, Vector3(22.0, 5.4, 24.0), Vector3(0.0, sb + 12.0 + 2.7, -2.0), _mat_skylight_glass)
			_tbs(ctx.root_n, Vector3(22.8, 0.32, 24.8), Vector3(0.0, sb + 17.5, -2.0), _mat_led_gold, false)
			_add_parapet_roof(ctx.root_n, 22.0, 24.0, sb + 17.4, Vector2(0.0, -2.0), _mat_trim_bronze, _mat_roof_slate, "garden")
			ctx.top_h = sb + 21.5
		_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.4, 0.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(20.0, 0.72, -23.0)])



func _build_custom_lab_architecture(ctx: LandmarkBuildContext) -> void:
	if ctx.role == "lab" or ctx.zt == "rd_office":
		# ======================================================================
		# 玩家自建科研大楼（按地块号分 2 套独立科研外观：悬挑蓝玻科研魔方 / 青碧退台创新中心）
		# ======================================================================
		var pl_h: float = 6.0
		_add_box(ctx.root_n, Vector3(37.0, pl_h, 40.0), Vector3(0.0, 0.72 + pl_h * 0.5, 0.0), _mat_civic_cream)
		_add_entrance_canopy(ctx.root_n, 37.0, 40.0, 0.72, 1.0, _mat_skylight_glass, _mat_trim_blue)
		_add_parapet_roof(ctx.root_n, 37.0, 40.0, 0.72 + pl_h, Vector2.ZERO, _mat_trim_blue, _mat_concrete, "none")
		var yl_b: float = 0.72 + pl_h
		if ctx.lid % 2 == 0:
			var lh_a: float = clampf(ctx.h_main * 0.68, 30.0, 56.0)
			var l_ctr: Vector3 = Vector3(-4.0, yl_b + lh_a * 0.5, -3.0)
			_add_box(ctx.root_n, Vector3(23.0, lh_a, 24.0), l_ctr, _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 23.0, lh_a, 24.0, l_ctr, 8, 8, 0.24, 0.36, _mat_metal_bright)
			_add_tower_lattice_wrap(ctx.root_n, 23.0, lh_a, 24.0, l_ctr, _blue_lattice_mat, 0.40)
			var rl_a: float = yl_b + lh_a
			_add_parapet_roof(ctx.root_n, 23.0, 24.0, rl_a, Vector2(-4.0, -3.0), _mat_trim_blue, _mat_roof_slate, "service")
			for pv_l in range(-1, 2):
				_tbs(ctx.root_n, Vector3(4.2, 0.24, 10.0), Vector3(11.0, yl_b + 1.0, float(pv_l) * 10.5), _mat_solar, false, Vector3(0.0, 0.0, 0.24))
			ctx.top_h = rl_a + 4.8
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(-4.0, ctx.top_h + 2.2, -3.0), ctx.is_owned, not ctx.rival_name.is_empty())
		else:
			var lh_b1: float = 20.0
			var lh_b2: float = 16.0
			_add_box(ctx.root_n, Vector3(28.0, lh_b1, 28.0), Vector3(0.0, yl_b + lh_b1 * 0.5, -2.0), _mat_mint_stone)
			_add_horizontal_bands(ctx.root_n, 28.2, lh_b1, 28.2, Vector3(0.0, yl_b + lh_b1 * 0.5, -2.0), 4, 0.36, 0.42, _mat_trim_light)
			_add_3d_punched_windows(ctx.root_n, 28.0, lh_b1, 28.0, Vector3(0.0, yl_b + lh_b1 * 0.5, -2.0), 5, 5, ctx.lid * 23 + 3, true, 15, 4)
			_add_box(ctx.root_n, Vector3(18.0, lh_b2, 18.0), Vector3(3.0, yl_b + lh_b1 + lh_b2 * 0.5, -4.0), _mat_glass_tower)
			_add_vertical_fins(ctx.root_n, 18.0, lh_b2, 18.0, Vector3(3.0, yl_b + lh_b1 + lh_b2 * 0.5, -4.0), 6, 6, 0.24, 0.32, _mat_mint_glow)
			var rl_b: float = yl_b + lh_b1 + lh_b2
			_add_parapet_roof(ctx.root_n, 18.0, 18.0, rl_b, Vector2(3.0, -4.0), _mat_mint_glow, _mat_roof_slate, "helipad")
			ctx.top_h = rl_b + 4.8
			_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(3.0, ctx.top_h + 2.2, -4.0), ctx.is_owned, not ctx.rival_name.is_empty())
		_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 22.0), Vector3(20.0, 0.72, 22.0), Vector3(20.0, 0.72, -22.0)])



func _build_custom_office_architecture(ctx: LandmarkBuildContext) -> void:
	# ======================================================================
	# 玩家自建综合总部/写字楼（4 套独立建筑变体，按 lid % 4 分配绝不重复）
	# ======================================================================
	var pod_h2: float = 6.6
	var style_v: int = ctx.lid % 4
	_add_box(ctx.root_n, Vector3(36.0, pod_h2, 40.0), Vector3(0.0, 0.72 + pod_h2 * 0.5, 0.0), _mat_civic_cream if style_v % 2 == 0 else _mat_housing_plaster_warm)
	_add_shopfront_podium(ctx.root_n, 36.0, 40.0, 0.72, ctx.lid)
	_add_entrance_canopy(ctx.root_n, 36.0, 40.0, 0.72, 1.0, _mat_trim_bronze if style_v < 2 else _mat_trim_blue, _mat_trim_light)
	_add_parapet_roof(ctx.root_n, 36.0, 40.0, 0.72 + pod_h2, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
	var base_top: float = 0.72 + pod_h2
	var crown_c3: Material = _mat_hq_gold if ctx.is_owned else (_mat_rival_red if not ctx.rival_name.is_empty() else _mat_trim_bronze)
	if style_v == 0:
		# 变体 0：古铜尖冠阶梯总部塔
		var m0_h: float = clampf(ctx.h_main * 0.62, 28.0, 50.0)
		var m0_ctr: Vector3 = Vector3(0.0, base_top + m0_h * 0.5, -1.5)
		_add_box(ctx.root_n, Vector3(25.0, m0_h, 27.0), m0_ctr, _mat_bronze_tower)
		_add_vertical_fins(ctx.root_n, 25.0, m0_h, 27.0, m0_ctr, 7, 8, 0.30, 0.36, _mat_trim_bronze)
		_add_tower_lattice_wrap(ctx.root_n, 25.0, m0_h, 27.0, m0_ctr, _gold_lattice_upper_mat, 0.38)
		var r0_y: float = base_top + m0_h
		_add_box(ctx.root_n, Vector3(16.0, 11.0, 17.0), Vector3(0.0, r0_y + 5.5, -1.5), _mat_bronze_tower)
		_add_parapet_roof(ctx.root_n, 16.0, 17.0, r0_y + 11.0, Vector2(0.0, -1.5), crown_c3, _mat_roof_slate, "helipad")
		ctx.top_h = r0_y + 15.0
	elif style_v == 1:
		# 变体 1：双子弧廊玻璃大厦
		var m1_h: float = clampf(ctx.h_main * 0.60, 28.0, 48.0)
		_add_box(ctx.root_n, Vector3(13.5, m1_h, 24.0), Vector3(-8.5, base_top + m1_h * 0.5, -2.0), _mat_glass_tower)
		_add_box(ctx.root_n, Vector3(13.5, m1_h * 0.82, 22.0), Vector3(8.5, base_top + m1_h * 0.41, 2.0), _mat_glass_tower)
		_tbs(ctx.root_n, Vector3(10.0, 3.6, 8.0), Vector3(0.0, base_top + m1_h * 0.58, 0.0), _mat_skylight_glass, true)
		_add_parapet_roof(ctx.root_n, 13.5, 24.0, base_top + m1_h, Vector2(-8.5, -2.0), crown_c3, _mat_roof_slate, "service")
		ctx.top_h = base_top + m1_h + 4.8
	elif style_v == 2:
		# 变体 2：错层空中花园石材大厦
		var m2_h: float = clampf(ctx.h_main * 0.54, 24.0, 42.0)
		var m2_ctr: Vector3 = Vector3(-3.0, base_top + m2_h * 0.5, -2.0)
		_add_box(ctx.root_n, Vector3(25.0, m2_h, 28.0), m2_ctr, _mat_stone_tower)
		_add_vertical_fins(ctx.root_n, 25.0, m2_h, 28.0, m2_ctr, 6, 7, 0.48, 0.40, _mat_trim_light)
		_add_facade_windows(ctx.root_n, 25.0, m2_h, 28.0, m2_ctr, ctx.lid * 19 + 11, {"fins_x": 6, "fins_z": 7})
		_add_terrace_planters(ctx.root_n, 23.4, 26.4, base_top + m2_h + 0.25, Vector2(-3.0, -2.0), _mat_trim_light)
		var u3_h: float = clampf(ctx.h_main * 0.28, 14.0, 22.0)
		_add_box(ctx.root_n, Vector3(18.0, u3_h, 20.0), Vector3(3.0, base_top + m2_h + u3_h * 0.5, -4.0), _mat_mint_stone)
		_add_parapet_roof(ctx.root_n, 18.0, 20.0, base_top + m2_h + u3_h, Vector2(3.0, -4.0), crown_c3, _mat_roof_slate, "garden")
		ctx.top_h = base_top + m2_h + u3_h + 4.4
	else:
		# 变体 3：圆柱玻璃角楼现代总部
		var m3_h: float = clampf(ctx.h_main * 0.62, 28.0, 48.0)
		_add_box(ctx.root_n, Vector3(24.0, m3_h, 24.0), Vector3(-3.5, base_top + m3_h * 0.5, -3.5), _mat_stone_tower)
		_add_facade_windows(ctx.root_n, 24.0, m3_h, 24.0, Vector3(-3.5, base_top + m3_h * 0.5, -3.5), ctx.lid * 23 + 9, {"style": "plaster", "fl_h": 3.4, "pitch": 3.4, "lit_pct": 46})
		_cyl(ctx.root_n, 8.2, m3_h + 5.0, Vector3(7.5, base_top + (m3_h + 5.0) * 0.5, 6.5), _mat_metal_bright, true)
		_cyl(ctx.root_n, 8.6, 0.5, Vector3(7.5, base_top + m3_h + 5.1, 6.5), _mat_dark_iron, false)
		_add_parapet_roof(ctx.root_n, 24.0, 24.0, base_top + m3_h, Vector2(-3.5, -3.5), crown_c3, _mat_roof_slate, "service")
		ctx.top_h = base_top + m3_h + 6.8
	_add_roof_sign(ctx.root_n, ctx.sign_name, Vector3(0.0, ctx.top_h + 2.4, -1.5), ctx.is_owned, not ctx.rival_name.is_empty())
	_scatter_lot_trees(ctx.root_n, [Vector3(-20.0, 0.72, 23.0), Vector3(20.0, 0.72, 23.0), Vector3(-20.0, 0.72, -23.0)])



func _add_mall_launch_celebration(parent: Node3D, lot_center: Vector3, top_h: float, prod_name: String) -> void:
	# 新品首发/发布会卖场庆典布置：迎宾红毯 + 盛典金红拱门 + 户外发布舞台 + 升空气球 + 扫射探照光柱 + 首发横幅
	var front_z: float = 25.4
	# 1. 迎宾红毯与金边导流带
	_tbs(parent, Vector3(7.6, 0.14, 10.5), Vector3(0.0, 0.80, front_z), _mat_rival_red, false)
	_tbs(parent, Vector3(8.1, 0.10, 10.8), Vector3(0.0, 0.78, front_z), _mat_led_gold, false)
	# 2. 卖场入口新品发布盛典拱门（双红金立柱 + 发光金蓝横梁）
	var arch_z: float = front_z + 2.8
	for sx_a in [-4.4, 4.4]:
		_tbs(parent, Vector3(0.95, 7.2, 0.95), Vector3(sx_a, 4.3, arch_z), _mat_rival_red, false)
		_tbs(parent, Vector3(1.15, 0.5, 1.15), Vector3(sx_a, 8.0, arch_z), _mat_led_gold, false)
	_tbs(parent, Vector3(10.8, 1.6, 1.1), Vector3(0.0, 8.2, arch_z), _mat_rival_red, false)
	_tbs(parent, Vector3(11.1, 0.28, 1.25), Vector3(0.0, 9.1, arch_z), _mat_led_gold, false)
	_tbs(parent, Vector3(11.1, 0.24, 1.25), Vector3(0.0, 7.3, arch_z), _mat_canal_rim, false)
	# 3. 户外新品发布展示台（外移避开卖场入口雨棚：高台 + 发光背板屏幕 + 双侧音箱柱）
	var stg_x: float = -15.6 if lot_center.x > 0.0 else 15.6
	var stg_z: float = front_z + 1.8
	_tbs(parent, Vector3(9.4, 1.0, 5.4), Vector3(stg_x, 1.2, stg_z), _mat_dark_iron, false)
	_tbs(parent, Vector3(9.6, 0.22, 5.6), Vector3(stg_x, 1.75, stg_z), _mat_led_gold, false)
	_tbs(parent, Vector3(7.8, 4.2, 0.45), Vector3(stg_x, 3.9, stg_z - 2.1), _mat_dark_iron, false)
	_tbs(parent, Vector3(7.1, 3.4, 0.52), Vector3(stg_x, 3.9, stg_z - 2.02), _mat_lobby_glow, false)
	_tbs(parent, Vector3(8.0, 0.24, 0.60), Vector3(stg_x, 6.1, stg_z - 2.1), _mat_canal_rim, false)
	for spx in [-4.2, 4.2]:
		_tbs(parent, Vector3(0.85, 3.2, 0.95), Vector3(stg_x + spx, 3.2, stg_z - 1.6), _mat_dark_iron, false)
	# 4. 6 枚喜庆升空气球（独立动画节点，零合批开销，随风轻摆）
	var b_cols: Array[Color] = [Color("#E63946"), Color("#F4C44E"), Color("#38BDF8"), Color("#F97316"), Color("#F4C44E"), Color("#E63946")]
	var b_pts: Array[Vector3] = [
		Vector3(-9.5, 13.5, arch_z), Vector3(-5.8, 15.2, arch_z + 1.2),
		Vector3(5.8, 15.0, arch_z + 1.0), Vector3(9.5, 13.8, arch_z),
		Vector3(stg_x - 3.8, 12.8, stg_z), Vector3(stg_x + 3.8, 13.4, stg_z),
	]
	for bi in range(b_pts.size()):
		var bp: Vector3 = b_pts[bi]
		_tbs(parent, Vector3(0.10, bp.y - 1.0, 0.10), Vector3(bp.x, bp.y * 0.5, bp.z), _mat_dark_iron, false)
		var b_node: Node3D = Node3D.new()
		b_node.position = bp
		b_node.set_meta("no_batch", true)
		b_node.set_meta("base_y", bp.y)
		b_node.set_meta("phase", float(bi) * 1.15)
		var b_mi: MeshInstance3D = MeshInstance3D.new()
		b_mi.mesh = _unit_sphere_mesh
		b_mi.scale = Vector3(2.3, 2.7, 2.3)
		var b_mat: StandardMaterial3D = _make_simple_mat(b_cols[bi], 0.25, 0.15)
		b_mat.emission_enabled = true
		b_mat.emission = b_cols[bi]
		b_mat.emission_energy_multiplier = 0.45
		b_mi.material_override = b_mat
		b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_node.add_child(b_mi)
		parent.add_child(b_node)
		_launch_balloons.append(b_node)
	# 5. 双束扫射庆祝探照光柱（半透明柔和金光，在 _step_launch_crowd_and_fx 中优雅摇摆）
	var beam_mat: StandardMaterial3D = StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.88, 0.48, 0.16)
	beam_mat.emission_enabled = true
	beam_mat.emission = Color("#FFE28A")
	beam_mat.emission_energy_multiplier = 0.9
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for sbi in range(2):
		var sx_sp: float = -7.8 if sbi == 0 else 7.8
		var sp_pivot: Node3D = Node3D.new()
		sp_pivot.position = Vector3(sx_sp, 1.4, arch_z + 1.4)
		sp_pivot.set_meta("no_batch", true)
		sp_pivot.set_meta("side", -1.0 if sbi == 0 else 1.0)
		var cone_m: CylinderMesh = CylinderMesh.new()
		cone_m.top_radius = 2.6
		cone_m.bottom_radius = 0.35
		cone_m.height = 28.0
		cone_m.radial_segments = 10
		var cone_mi: MeshInstance3D = MeshInstance3D.new()
		cone_mi.mesh = cone_m
		cone_mi.position = Vector3(0.0, 14.0, 0.0)
		cone_mi.material_override = beam_mat
		cone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp_pivot.add_child(cone_mi)
		parent.add_child(sp_pivot)
		_launch_spotlights.append(sp_pivot)
	# 6. 首发盛典高优横幅铭牌（位于卖场前广场上方）
	_map_label_anchors.append({
		"kind": "ad_banner",
		"id": -200 - _launch_mall_centers.size(),
		"tag": "新品首发",
		"title": "%s · 卖场首发盛典" % prod_name.left(12),
		"sub": "人流暴涨 · 新品热销中",
		"world_pos": lot_center + Vector3(0.0, maxf(14.5, top_h * 0.62), front_z + 1.5),
		"priority": 3,
	})


func _add_rooftop_ad_billboard(parent: Node3D, top_h: float, lot_center: Vector3, is_hq: bool, dimmed: bool) -> void:
	# 我方总部与专卖卖场楼顶品牌灯箱广告牌（随公司级/单品广宣与展销会即时竖起，全部走合批零额外 DrawCall）
	var dir_x: float = -1.0 if lot_center.x > 0.0 else 1.0
	var bw: float = 15.6 if is_hq else 12.2
	var bh: float = 5.2 if is_hq else 4.2
	var by: float = top_h + 1.4
	var bx: float = dir_x * 4.5
	var frame_mat: Material = _mat_led_gold if bool(_ad_summary.get("has_mall_screen_and_arch", false)) else _mat_trim_bronze
	# 双钢构支腿 + 底座横梁
	_tbs(parent, Vector3(0.55, 2.4, 0.55), Vector3(bx, by - 0.6, -bw * 0.34), _mat_dark_iron, false)
	_tbs(parent, Vector3(0.55, 2.4, 0.55), Vector3(bx, by - 0.6, bw * 0.34), _mat_dark_iron, false)
	# 双面发光广告牌背板与香槟金边框
	_tbs(parent, Vector3(0.70, bh + 0.55, bw + 0.65), Vector3(bx, by + bh * 0.5, 0.0), _mat_dark_iron, false)
	_tbs(parent, Vector3(0.84, 0.32, bw + 0.90), Vector3(bx, by + bh + 0.25, 0.0), frame_mat, false)
	_tbs(parent, Vector3(0.84, 0.26, bw + 0.90), Vector3(bx, by - 0.12, 0.0), frame_mat, false)
	var ad_mat: Material = _make_ad_campaign_material()
	_tbs(parent, Vector3(0.14, bh - 0.25, bw - 0.25), Vector3(bx + 0.42, by + bh * 0.5, 0.0), ad_mat, false)
	_tbs(parent, Vector3(0.14, bh - 0.25, bw - 0.25), Vector3(bx - 0.42, by + bh * 0.5, 0.0), ad_mat, false)
	# 仅当电子城巨幕未接管（即 1 档广宣）时在总部楼顶挂出主广告横幅铭牌，避免与电子城巨幕横幅重复堆叠
	if is_hq and not dimmed and not bool(_ad_summary.get("has_mall_screen_and_arch", false)):
		_register_ad_banner_anchor(lot_center + Vector3(bx, by + bh + 2.6, 0.0), "hq")


func _build_city_ad_displays(ad_info: Dictionary) -> void:
	# 运河主干道街头灯箱与跨河金拱（1 档点亮 2 组桥头灯箱，2/3 档或展销会升级为 4 组全岸灯箱 + 跨河金拱横幅）
	var has_rooftop: bool = bool(ad_info.get("has_rooftop_and_canal", false))
	var has_mall: bool = bool(ad_info.get("has_mall_screen_and_arch", false))
	if not has_rooftop:
		return
	var prev_ghost: bool = _batch_ghost
	_batch_ghost = (_active_filter != "all" and _active_filter != "own")
	var ad_mat: Material = _make_ad_campaign_material()
	var frame_mat: Material = _mat_led_gold if has_mall else _mat_trim_bronze
	var spots: Array[Vector3] = [
		Vector3(CANAL_HALF_W + 7.5, 0.0, -70.0),
		Vector3(-(CANAL_HALF_W + 7.5), 0.0, -70.0),
	]
	if has_mall:
		spots.append(Vector3(CANAL_HALF_W + 7.5, 0.0, 70.0))
		spots.append(Vector3(-(CANAL_HALF_W + 7.5), 0.0, 70.0))
	for sp in spots:
		# 街头独立双面高柱广告灯箱（T 型钢柱 + 金边发光看板 + 顶部灯条）
		_tbs(_buildings_root, Vector3(1.1, 6.4, 1.1), sp + Vector3(0.0, 3.2, 0.0), _mat_dark_iron, true)
		_tbs(_buildings_root, Vector3(0.85, 4.4, 9.6), sp + Vector3(0.0, 8.2, 0.0), _mat_dark_iron, true)
		_tbs(_buildings_root, Vector3(0.98, 0.30, 9.9), sp + Vector3(0.0, 10.48, 0.0), frame_mat, false)
		_tbs(_buildings_root, Vector3(0.98, 0.24, 9.9), sp + Vector3(0.0, 5.98, 0.0), frame_mat, false)
		_tbs(_buildings_root, Vector3(0.16, 3.9, 9.0), sp + Vector3(0.46, 8.2, 0.0), ad_mat, false)
		_tbs(_buildings_root, Vector3(0.16, 3.9, 9.0), sp + Vector3(-0.46, 8.2, 0.0), ad_mat, false)
	if has_mall:
		# 运河中轴大桥跨街金拱广告牌（面向中关村大道主视觉，俯瞰一眼可见）
		var arch_z: float = -80.0
		var span_x: float = CANAL_HALF_W + 5.0
		_tbs(_buildings_root, Vector3(1.25, 13.5, 1.25), Vector3(-span_x, 6.75, arch_z), _mat_dark_iron, true)
		_tbs(_buildings_root, Vector3(1.25, 13.5, 1.25), Vector3(span_x, 6.75, arch_z), _mat_dark_iron, true)
		_tbs(_buildings_root, Vector3(span_x * 2.0 + 1.8, 3.8, 1.1), Vector3(0.0, 13.2, arch_z), _mat_dark_iron, true)
		_tbs(_buildings_root, Vector3(span_x * 2.0 + 2.2, 0.34, 1.35), Vector3(0.0, 15.25, arch_z), _mat_led_gold, false)
		_tbs(_buildings_root, Vector3(span_x * 2.0 + 2.2, 0.28, 1.35), Vector3(0.0, 11.20, arch_z), _mat_led_gold, false)
		_tbs(_buildings_root, Vector3(span_x * 2.0 - 1.2, 3.2, 0.16), Vector3(0.0, 13.2, arch_z + 0.62), ad_mat, false)
		_tbs(_buildings_root, Vector3(span_x * 2.0 - 1.2, 3.2, 0.16), Vector3(0.0, 13.2, arch_z - 0.62), ad_mat, false)
		# 3 档公司全城飞艇霸屏且同时有单品广宣时，跨河金拱额外挂出产品热推副横幅
		if int(ad_info.get("company_ad_tier", 0)) >= 3 and int(ad_info.get("active_count", 0)) > 0 and not _batch_ghost:
			_register_ad_banner_anchor(Vector3(0.0, 17.5, arch_z), "arch")
	_batch_ghost = prev_ghost


func _build_zgc_metro_hubs() -> void:
	# 北京海淀「中关村站 / 知春路站」现代玻璃拱棚交通枢纽（2009年地铁4号线开通起升级发光玻璃地铁站，此前为海淀公交快速站台）
	var metro_open: bool = _era_year() >= 2009
	var prev_ghost: bool = _batch_ghost
	_batch_ghost = (_active_filter != "all")
	var hubs: Array = [
		{"pos": Vector3(-29.8, 0.22, -100.0), "name": "中关村地铁站", "sub": "4号线 · 科创枢纽"},
		{"pos": Vector3(29.8, 0.22, 54.0), "name": "知春路地铁站", "sub": "10号线 · 电子城口"},
	]
	for hi in range(hubs.size()):
		var h_d: Dictionary = hubs[hi]
		var p: Vector3 = h_d["pos"]
		# 紧凑玻璃钢构候车/地铁进站罩棚（宽 4.2u，长 10.6u，严格贴合运河步道外缘不压车道与建筑）
		_tbs(_buildings_root, Vector3(4.4, 0.35, 10.8), p + Vector3(0.0, 0.18, 0.0), _mat_trim_light, false)
		_tbs(_buildings_root, Vector3(3.6, 2.9, 9.2), p + Vector3(0.0, 1.80, 0.0), _mat_skylight_glass, true)
		_tbs(_buildings_root, Vector3(4.3, 0.34, 10.2), p + Vector3(0.0, 3.38, 0.0), _mat_metal_bright, true)
		var bar_m: Material = _mat_mint_glow if metro_open else _mat_trim_blue
		_tbs(_buildings_root, Vector3(4.46, 0.24, 10.35), p + Vector3(0.0, 3.60, 0.0), bar_m, false)
		# 标志性北京地铁高标立柱灯箱（立于罩棚外角，绝不挡门或穿插顶棚檐口）
		var sign_x: float = p.x + (-1.9 if p.x < 0.0 else 1.9)
		var sign_z: float = p.z + (-6.8 if hi == 0 else 6.8)
		_tbs(_buildings_root, Vector3(0.38, 8.4, 0.38), Vector3(sign_x, 4.4, sign_z), _mat_dark_iron, false)
		_tbs(_buildings_root, Vector3(2.05, 1.55, 0.52), Vector3(sign_x, 8.55, sign_z), _mat_dark_iron, true)
		_tbs(_buildings_root, Vector3(1.85, 1.28, 0.62), Vector3(sign_x, 8.55, sign_z), bar_m, false)
		_tbs(_buildings_root, Vector3(2.15, 0.20, 0.60), Vector3(sign_x, 9.42, sign_z), bar_m, false)
		if metro_open and hi == 0 and not _batch_ghost:
			_map_label_anchors.append({
				"kind": "landmark_public",
				"id": -16,
				"title": String(h_d["name"]),
				"sub": String(h_d["sub"]),
				"world_pos": Vector3(sign_x, 10.6, sign_z),
				"mid_pos": Vector3(sign_x, 6.2, sign_z),
				"priority": 1,
			})
	_batch_ghost = prev_ghost


func _register_ad_banner_anchor(world_pos: Vector3, spot: String) -> void:
	if state == null:
		return
	var cnt: int = int(_ad_summary.get("active_count", 0))
	var co_t: int = int(_ad_summary.get("company_ad_tier", 0))
	var has_expo: bool = bool(_ad_summary.get("has_expo", false))
	if cnt <= 0 and co_t <= 0 and not has_expo:
		return
	var feat_nm: String = String(_ad_summary.get("featured_name", ""))
	var feat_lbl: String = String(_ad_summary.get("featured_tier_label", ""))
	var feat_pct: int = int(_ad_summary.get("featured_boost_pct", 0))
	var co_short: String = String(_ad_summary.get("company_ad_short", ""))
	var co_pct: int = int(_ad_summary.get("company_ad_sales_pct", 0))
	var slogan: String = String(_ad_summary.get("company_ad_slogan", ""))
	var title_txt: String = ""
	var tag_s: String = ""
	var sub_s: String = ""
	if co_t > 0 and spot != "arch":
		var co_lbl: String = state.company_name.left(7)
		title_txt = ("%s · %s" % [co_lbl, slogan]) if not slogan.is_empty() else ("品牌广告 · %s" % co_lbl)
		tag_s = "%s+%d%%" % [co_short, co_pct]
		if cnt > 0:
			sub_s = "全线销量+%d%% · 叠加%d款单品广宣（点击调广告）" % [co_pct, cnt]
		else:
			sub_s = "全城品牌曝光中 · 月增声望（点击调广告）"
	elif not feat_nm.is_empty():
		var short_nm: String = feat_nm.left(9) + ("…" if feat_nm.length() > 9 else "")
		title_txt = "广告 · %s" % short_nm
		tag_s = "%s+%d%%" % [feat_lbl, feat_pct]
		sub_s = "%s · 共%d款在投（点击调广告）" % [state.company_name.left(8), cnt] if cnt > 1 else ("%s 品牌曝光中（点击调广告）" % state.company_name.left(8))
	else:
		title_txt = "%s 展销热卖" % state.company_name.left(6)
		tag_s = "展销会+14%"
		sub_s = "%s 展销订货会热卖中（点击调广告）" % state.company_name.left(8)
	_map_label_anchors.append({
		"kind": "ad_banner",
		"id": -100,
		"spot": spot,
		"title": title_txt,
		"tag": tag_s,
		"sub": sub_s,
		"world_pos": world_pos,
		"mid_pos": world_pos - Vector3(0.0, 4.0, 0.0),
		"priority": 4 if spot != "arch" else 3,
	})


func _apply_ghost_clay_to_subtree(node: Node) -> void:
	for ch in node.get_children():
		if ch is MeshInstance3D:
			var mi: MeshInstance3D = ch as MeshInstance3D
			if mi.has_meta("ghost_hide") and bool(mi.get_meta("ghost_hide")):
				mi.visible = false
			else:
				mi.material_override = _mat_ghost_clay
		_apply_ghost_clay_to_subtree(ch)


func _build_terraced_community_lot(center: Vector3, lot_i: int, dimmed: bool) -> float:
	# 早期未开发高层地块：千人小镇式精修海淀住宅社区（多进退体量 + 石材勒脚 + 棋盘式 3D 凹凸阳台/窗框 + 外凸竖向楼梯间玻璃塔 + 庭院木椅灯柱 + 围墙牌坊门楼）
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.7, LOT_D - 2.0), Vector3(0.0, 0.35, 0.0), _mat_concrete)
	_add_courtyard_wall(root_n, LOT_W - 3.6, LOT_D - 3.6, 0.7)

	# 6 套互不重复的海淀社区/校园生活街区变体（覆盖 1984 全部 5 处未开盘非空地，绝无相邻撞脸）
	var variant: int = (lot_i * 5 + (lot_i / 4)) % 6
	var res_h: float = 20.0
	if variant == 0:
		# 双排精修花园板楼 + 中央绿地庭院步道与长椅（参考图运河两岸双栋住宅组团）
		_tbs(root_n, Vector3(36.0, 0.24, 12.0), Vector3(0.0, 0.82, 0.0), _mat_pitch_green, false)
		_tbs(root_n, Vector3(5.2, 0.28, 12.2), Vector3(0.0, 0.84, 0.0), _mat_trim_light, false)
		for bx_c in [-8.5, 8.5]:
			_tbs(root_n, Vector3(3.2, 0.45, 0.95), Vector3(bx_c, 1.15, 2.2), _mat_timber, false)
			_tbs(root_n, Vector3(3.2, 0.45, 0.95), Vector3(bx_c, 1.15, -2.2), _mat_timber, false)

		# 北排高层板楼（1.2u 石材勒脚 + 中部微凸体量 + 前后双面棋盘阳台与 3D 凹窗 + 外凸楼梯间 + 屋顶水箱机房）
		var n_ctr: Vector3 = Vector3(0.0, 0.7 + 1.2 + 8.0, -16.8)
		_tbs(root_n, Vector3(40.8, 1.25, 15.2), Vector3(0.0, 1.32, -16.8), _mat_trim_light, true)
		_add_box(root_n, Vector3(40.0, 16.0, 14.5), n_ctr, _mat_housing_wall)
		_tbs(root_n, Vector3(13.6, 16.2, 15.4), Vector3(0.0, n_ctr.y, -16.8), _mat_housing_wall, true)
		_add_horizontal_bands(root_n, 40.0, 16.0, 14.5, n_ctr, 4, 0.34, 0.42, _mat_trim_light)
		_add_apartment_balconies(root_n, 40.0, 16.0, 14.5, n_ctr, 1.0, lot_i * 19 + 1)
		_add_apartment_balconies(root_n, 40.0, 16.0, 14.5, n_ctr, -1.0, lot_i * 19 + 2)
		_add_3d_punched_windows(root_n, 40.0, 16.0, 14.5, n_ctr, 1, 3, lot_i * 19 + 5, false, 12, 4)
		_add_stair_core_and_entry(root_n, 40.0, 16.0, 14.5, n_ctr, 1.0, 0.7)
		_add_parapet_roof(root_n, 40.0, 14.5, 0.7 + 1.2 + 16.0, Vector2(0.0, -16.8), _mat_roof_warm, _mat_concrete, "service")

		# 南排错落板楼
		var s_ctr: Vector3 = Vector3(0.0, 0.7 + 1.2 + 6.4, 16.8)
		_tbs(root_n, Vector3(40.8, 1.25, 15.2), Vector3(0.0, 1.32, 16.8), _mat_trim_light, true)
		_add_box(root_n, Vector3(40.0, 12.8, 14.5), s_ctr, _mat_housing_wall)
		_add_horizontal_bands(root_n, 40.0, 12.8, 14.5, s_ctr, 3, 0.34, 0.42, _mat_trim_light)
		_add_apartment_balconies(root_n, 40.0, 12.8, 14.5, s_ctr, 1.0, lot_i * 19 + 3)
		_add_apartment_balconies(root_n, 40.0, 12.8, 14.5, s_ctr, -1.0, lot_i * 19 + 4)
		_add_3d_punched_windows(root_n, 40.0, 12.8, 14.5, s_ctr, 1, 3, lot_i * 19 + 6, false, 12, 3)
		_add_stair_core_and_entry(root_n, 40.0, 12.8, 14.5, s_ctr, 1.0, 0.7)
		_add_parapet_roof(root_n, 40.0, 14.5, 0.7 + 1.2 + 12.8, Vector2(0.0, 16.8), _mat_roof_warm, _mat_concrete, "service")
		_scatter_lot_trees(root_n, [Vector3(-13.5, 0.8, 0.0), Vector3(-4.5, 0.8, 0.0), Vector3(13.5, 0.8, 0.0)])
		res_h = 21.0
	elif variant == 1:
		# 阶梯退台花园公寓（三层错落露台 + 棋盘阳台 + 3D 凹窗 + 木格栅雨棚入口 + 屋顶花园）
		var b1_ctr: Vector3 = Vector3(0.0, 5.1, 0.0)
		_tbs(root_n, Vector3(40.8, 1.2, 40.8), Vector3(0.0, 1.3, 0.0), _mat_trim_light, true)
		_add_box(root_n, Vector3(40.0, 8.8, 40.0), b1_ctr, _mat_housing_wall)
		_add_horizontal_bands(root_n, 40.0, 8.8, 40.0, b1_ctr, 2, 0.36, 0.44, _mat_trim_light)
		_add_3d_punched_windows(root_n, 40.0, 8.8, 40.0, b1_ctr, 5, 2, lot_i * 23 + 5, false, 15, 2)
		_add_parapet_roof(root_n, 40.0, 40.0, 9.5, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
		_add_terrace_planters(root_n, 38.4, 38.4, 9.8, Vector2.ZERO, _mat_trim_light)
		_add_entrance_canopy(root_n, 40.0, 40.0, 0.7, 1.0, _mat_roof_warm, _mat_trim_light)

		var b2_ctr: Vector3 = Vector3(-2.0, 14.0, -4.0)
		_add_box(root_n, Vector3(30.0, 9.0, 28.0), b2_ctr, _mat_housing_wall)
		_add_horizontal_bands(root_n, 30.0, 9.0, 28.0, b2_ctr, 2, 0.36, 0.42, _mat_trim_light)
		_add_apartment_balconies(root_n, 30.0, 9.0, 28.0, b2_ctr, 1.0, lot_i * 23 + 9)
		_add_3d_punched_windows(root_n, 30.0, 9.0, 28.0, b2_ctr, 4, 4, lot_i * 23 + 10, false, 14, 2)
		_add_parapet_roof(root_n, 30.0, 28.0, 18.5, Vector2(-2.0, -4.0), _mat_trim_light, _mat_concrete, "none")
		_add_terrace_planters(root_n, 28.4, 26.4, 18.8, Vector2(-2.0, -4.0), _mat_trim_light)

		var b3_ctr: Vector3 = Vector3(-4.0, 22.75, -7.0)
		_add_box(root_n, Vector3(20.0, 8.5, 18.0), b3_ctr, _mat_stone_tower)
		_add_3d_punched_windows(root_n, 20.0, 8.5, 18.0, b3_ctr, 3, 2, lot_i * 23 + 13, false)
		_add_parapet_roof(root_n, 20.0, 18.0, 27.0, Vector2(-4.0, -7.0), _mat_roof_warm, _mat_concrete, "service")
		_scatter_lot_trees(root_n, [Vector3(13.0, 9.8, 13.0), Vector3(-18.0, 0.7, 22.0), Vector3(18.0, 0.7, -22.0)])
		res_h = 29.0
	elif variant == 2:
		# 围合庭院社区（L形低层花园公寓 + 拐角小高层点楼 + 中心草坪与木椅 + 楼梯玻璃核心筒）
		_tbs(root_n, Vector3(19.0, 0.25, 19.0), Vector3(6.0, 0.82, -2.0), _mat_pitch_green, false)
		_tbs(root_n, Vector3(3.4, 0.45, 1.0), Vector3(6.0, 1.15, -2.0), _mat_timber, false)

		var w1_ctr: Vector3 = Vector3(0.0, 6.7, -18.5)
		_tbs(root_n, Vector3(40.8, 1.1, 14.2), Vector3(0.0, 1.25, -18.5), _mat_trim_light, true)
		_add_box(root_n, Vector3(40.0, 11.2, 13.5), w1_ctr, _mat_housing_wall)
		_add_horizontal_bands(root_n, 40.0, 11.2, 13.5, w1_ctr, 2, 0.34, 0.40, _mat_trim_light)
		_add_apartment_balconies(root_n, 40.0, 11.2, 13.5, w1_ctr, 1.0, lot_i * 29 + 1)
		_add_3d_punched_windows(root_n, 40.0, 11.2, 13.5, w1_ctr, 5, 2, lot_i * 29 + 2, false, 14, 2)
		_add_stair_core_and_entry(root_n, 40.0, 11.2, 13.5, w1_ctr, 1.0, 0.7)
		_add_parapet_roof(root_n, 40.0, 13.5, 12.3, Vector2(0.0, -18.5), _mat_roof_warm, _mat_concrete, "service")

		var w2_ctr: Vector3 = Vector3(-13.8, 6.7, 4.5)
		_add_box(root_n, Vector3(13.5, 11.2, 33.0), w2_ctr, _mat_housing_wall)
		_add_horizontal_bands(root_n, 13.5, 11.2, 33.0, w2_ctr, 2, 0.34, 0.40, _mat_trim_light)
		_add_3d_punched_windows(root_n, 13.5, 11.2, 33.0, w2_ctr, 2, 3, lot_i * 29 + 5, false, 15, 2)
		_add_parapet_roof(root_n, 13.5, 33.0, 12.3, Vector2(-13.8, 4.5), _mat_roof_warm, _mat_concrete, "none")

		var pt_ctr: Vector3 = Vector3(11.0, 11.85, 12.0)
		_tbs(root_n, Vector3(18.8, 1.2, 18.8), Vector3(11.0, 1.3, 12.0), _mat_trim_light, true)
		_add_box(root_n, Vector3(18.0, 21.5, 18.0), pt_ctr, _mat_stone_tower)
		_add_horizontal_bands(root_n, 18.0, 21.5, 18.0, pt_ctr, 5, 0.38, 0.46, _mat_trim_light)
		_add_apartment_balconies(root_n, 18.0, 21.5, 18.0, pt_ctr, 1.0, lot_i * 29 + 9)
		_add_apartment_balconies(root_n, 18.0, 21.5, 18.0, pt_ctr, -1.0, lot_i * 29 + 11)
		_add_3d_punched_windows(root_n, 18.0, 21.5, 18.0, pt_ctr, 3, 3, lot_i * 29 + 12, false, 12, 5)
		_add_stair_core_and_entry(root_n, 18.0, 21.5, 18.0, pt_ctr, 1.0, 0.7)
		_add_parapet_roof(root_n, 18.0, 18.0, 22.6, Vector2(11.0, 12.0), _mat_roof_warm, _mat_concrete, "service")
		_scatter_lot_trees(root_n, [Vector3(2.0, 0.8, -1.0), Vector3(11.0, 0.8, -5.0), Vector3(2.0, 0.8, 8.0)])
		res_h = 26.0
	elif variant == 3:
		# 变体 3：海淀红砖院所家属院四合庭院（4 栋错落暖砖小楼围合中心林荫读书亭）
		_tbs(root_n, Vector3(22.0, 0.24, 24.0), Vector3(0.0, 0.82, 0.0), _mat_pitch_green, false)
		_tbs(root_n, Vector3(4.8, 2.8, 4.8), Vector3(0.0, 2.2, 0.0), _mat_timber, false)
		_tbs(root_n, Vector3(6.0, 0.5, 6.0), Vector3(0.0, 3.85, 0.0), _mat_roof_warm, false)
		for zp3 in [-19.5, 19.5]:
			var h3_n: float = 11.4 if zp3 < 0.0 else 9.2
			var c3_n: Vector3 = Vector3(0.0, 0.7 + h3_n * 0.5, zp3)
			_add_box(root_n, Vector3(36.0, h3_n, 11.5), c3_n, _mat_mall_brick)
			_add_3d_punched_windows(root_n, 36.0, h3_n, 11.5, c3_n, 5, 2, lot_i * 31 + int(absf(zp3)), false, 15, 2)
			_add_parapet_roof(root_n, 36.0, 11.5, 0.7 + h3_n, Vector2(0.0, zp3), _mat_civic_roof_sage, _mat_roof_slate, "none")
		for xp3 in [-16.5, 16.5]:
			var c3_s: Vector3 = Vector3(xp3, 0.7 + 4.4, 0.0)
			_add_box(root_n, Vector3(10.0, 8.8, 22.0), c3_s, _mat_housing_plaster_warm)
			_add_3d_punched_windows(root_n, 10.0, 8.8, 22.0, c3_s, 2, 3, lot_i * 31 + int(absf(xp3)), false, 15, 2)
			_add_parapet_roof(root_n, 10.0, 22.0, 9.5, Vector2(xp3, 0.0), _mat_roof_warm, _mat_concrete, "none")
		_scatter_lot_trees(root_n, [Vector3(-6.5, 0.8, -6.5), Vector3(6.5, 0.8, 6.5), Vector3(-6.5, 0.8, 6.5), Vector3(6.5, 0.8, -6.5)])
		res_h = 15.0
	elif variant == 4:
		# 变体 4：对角双点式高层公寓 + 临街便民商业底商群
		_add_box(root_n, Vector3(40.0, 4.4, 42.0), Vector3(0.0, 2.9, 0.0), _mat_civic_cream)
		_add_shopfront_podium(root_n, 40.0, 42.0, 0.7, lot_i + 17)
		_add_parapet_roof(root_n, 40.0, 42.0, 5.1, Vector2.ZERO, _mat_trim_light, _mat_concrete, "none")
		var d4a_ctr: Vector3 = Vector3(-9.5, 5.1 + 10.0, -9.5)
		_add_box(root_n, Vector3(16.5, 20.0, 17.0), d4a_ctr, _mat_housing_plaster)
		_add_apartment_balconies(root_n, 16.5, 20.0, 17.0, d4a_ctr, 1.0, lot_i * 37 + 3)
		_add_3d_punched_windows(root_n, 16.5, 20.0, 17.0, d4a_ctr, 3, 3, lot_i * 37 + 5, false, 15, 4)
		_add_parapet_roof(root_n, 16.5, 17.0, 25.1, Vector2(-9.5, -9.5), _mat_civic_roof_sage, _mat_roof_slate, "service")
		var d4b_ctr: Vector3 = Vector3(10.0, 5.1 + 7.6, 10.0)
		_add_box(root_n, Vector3(15.5, 15.2, 16.0), d4b_ctr, _mat_stone_tower)
		_add_apartment_balconies(root_n, 15.5, 15.2, 16.0, d4b_ctr, -1.0, lot_i * 37 + 9)
		_add_3d_punched_windows(root_n, 15.5, 15.2, 16.0, d4b_ctr, 3, 3, lot_i * 37 + 11, false, 15, 3)
		_add_parapet_roof(root_n, 15.5, 16.0, 20.3, Vector2(10.0, 10.0), _mat_trim_bronze, _mat_roof_slate, "garden")
		_scatter_lot_trees(root_n, [Vector3(10.0, 5.2, -10.0), Vector3(-10.0, 5.2, 10.0)])
		res_h = 27.5
	else:
		# 变体 5：开口向南 U 形叠翠步行社区 + 阳光口袋公园与长椅
		_tbs(root_n, Vector3(24.0, 0.24, 24.0), Vector3(0.0, 0.82, 10.0), _mat_pitch_green, false)
		_tbs(root_n, Vector3(4.0, 0.45, 1.0), Vector3(-5.0, 1.15, 12.0), _mat_timber, false)
		_tbs(root_n, Vector3(4.0, 0.45, 1.0), Vector3(5.0, 1.15, 12.0), _mat_timber, false)
		var u5_n: Vector3 = Vector3(0.0, 0.7 + 8.6, -16.5)
		_add_box(root_n, Vector3(40.0, 17.2, 15.0), u5_n, _mat_housing_plaster_warm)
		_add_horizontal_bands(root_n, 40.0, 17.2, 15.0, u5_n, 4, 0.34, 0.42, _mat_trim_light)
		_add_apartment_balconies(root_n, 40.0, 17.2, 15.0, u5_n, 1.0, lot_i * 41 + 1)
		_add_parapet_roof(root_n, 40.0, 15.0, 17.9, Vector2(0.0, -16.5), _mat_roof_warm, _mat_concrete, "service")
		for ux5 in [-15.5, 15.5]:
			var uh5: float = 12.6 if ux5 < 0.0 else 10.4
			var uc5: Vector3 = Vector3(ux5, 0.7 + uh5 * 0.5, 6.0)
			_add_box(root_n, Vector3(11.0, uh5, 28.0), uc5, _mat_civic_cream if ux5 < 0.0 else _mat_housing_wall)
			_add_3d_punched_windows(root_n, 11.0, uh5, 28.0, uc5, 2, 4, lot_i * 41 + int(absf(ux5)), false, 15, 3)
			_add_parapet_roof(root_n, 11.0, 28.0, 0.7 + uh5, Vector2(ux5, 6.0), _mat_civic_roof_sage if ux5 < 0.0 else _mat_roof_warm, _mat_concrete, "none")
		_scatter_lot_trees(root_n, [Vector3(0.0, 0.8, 4.0), Vector3(-6.0, 0.8, 17.5), Vector3(6.0, 0.8, 17.5)])
		res_h = 20.5
	if dimmed:
		_apply_ghost_clay_to_subtree(root_n)
	return res_h


func _build_future_reserve_lot(center: Vector3, lot_i: int, dimmed: bool) -> float:
	# 未来年代待挂牌的市政土地储备绿地（清晰区分于已建成商办与当期可拍净地，无杂乱高楼占位）
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.72, LOT_D - 2.0), Vector3(0.0, 0.36, 0.0), _mat_concrete)
	_tbs(root_n, Vector3(LOT_W - 7.0, 0.24, LOT_D - 7.0), Vector3(0.0, 0.84, 0.0), _mat_pitch_green, false)
	# 低矮白色测绘界桩 + 简易绿地石板小径
	var hw: float = LOT_W * 0.5 - 3.4
	var hd: float = LOT_D * 0.5 - 3.4
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_tbs(root_n, Vector3(0.65, 1.4, 0.65), Vector3(sx * hw, 1.4, sz * hd), _mat_trim_light, false)
	_tbs(root_n, Vector3(3.4, 0.28, LOT_D - 8.0), Vector3(0.0, 0.86, 0.0), _mat_trim_light, false)
	var tree_off: float = 2.0 if (lot_i % 2 == 0) else -2.0
	_scatter_lot_trees(root_n, [
		Vector3(-16.0, 0.88, -20.0 + tree_off), Vector3(16.0, 0.88, -18.0),
		Vector3(-15.0, 0.88, 19.0), Vector3(16.0, 0.88, 20.0 - tree_off),
		Vector3(-17.0, 0.88, 0.0), Vector3(17.0, 0.88, 2.0),
	])
	if dimmed:
		_apply_ghost_clay_to_subtree(root_n)
	return 8.0


func _build_vacant_reserve_lot(center: Vector3, lot_name: String, lot_i: int, dimmed: bool, is_land_only: bool = false) -> float:
	# 真正一眼可辨的可拍购待建净地（vs 我方已拍囤地待开工私产工地）：
	# 1. 平整夯实建设用地（沙赭压实土坪 + 建筑放线网格 + 四周低矮工地安全围挡与发光金边界标）
	# 2. 临街双柱土地出让规划公示牌 + 测绘界桩旗 + 少量预制建材/活动板房（绝不伪装成已建高楼或停车场！）
	# 3. 玩家拍下囤地（is_land_only）后立即升级为「深墨绿+香槟金私产围墙 + 我方金旗 + 迷你待工塔吊 + 放线基坑」
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.72, LOT_D - 2.0), Vector3(0.0, 0.36, 0.0), _mat_concrete)

	var pad_w: float = LOT_W - 7.6
	var pad_d: float = LOT_D - 7.6
	var hw: float = pad_w * 0.5 + 0.6
	var hd: float = pad_d * 0.5 + 0.6
	var kind: int = lot_i % 3

	# 1. 地块平整净地地表（主区夯实建设黄土坪 + 周围保留整洁石材人行道缘）
	if kind == 1 and not is_land_only:
		# 草地退边 + 中央大片平整可建土坪
		_tbs(root_n, Vector3(LOT_W - 5.2, 0.20, LOT_D - 5.2), Vector3(0.0, 0.82, 0.0), _mat_pitch_green, false)
		_tbs(root_n, Vector3(pad_w - 3.6, 0.28, pad_d - 3.6), Vector3(0.0, 0.88, 0.0), _mat_vacant_earth, false)
	else:
		_tbs(root_n, Vector3(pad_w, 0.26, pad_d), Vector3(0.0, 0.85, 0.0), _mat_vacant_earth, false)

	# 2. 清晰建筑测绘放线网格（白色石灰定位线 + 中央建筑红线框，俯瞰与近景一眼识出“可盖楼的空地”！）
	var grid_w: float = pad_w - 11.0
	var grid_d: float = pad_d - 13.0
	var line_mat: Material = _mat_led_gold if is_land_only else _mat_road_mark
	for sz_l in [-1.0, 1.0]:
		_tbs(root_n, Vector3(grid_w, 0.06, 0.42), Vector3(0.0, 1.03, sz_l * grid_d * 0.5), line_mat, false)
	for sx_l in [-1.0, 1.0]:
		_tbs(root_n, Vector3(0.42, 0.06, grid_d), Vector3(sx_l * grid_w * 0.5, 1.03, 0.0), line_mat, false)
	# 内部十字测绘轴线 + 中心红线标点
	_tbs(root_n, Vector3(grid_w * 0.88, 0.05, 0.24), Vector3(0.0, 1.02, 0.0), _mat_road_mark, false)
	_tbs(root_n, Vector3(0.24, 0.05, grid_d * 0.88), Vector3(0.0, 1.02, 0.0), _mat_road_mark, false)
	_cyl(root_n, 1.5, 0.08, Vector3(0.0, 1.04, 0.0), _mat_hq_gold if is_land_only else _mat_safety_yellow, false)

	# 3. 四周工地安全围挡（待拍：浅石白板+警示琥珀金顶梁；已拍囤地：深墨绿私产围墙+香槟金压顶）
	var fence_mat: Material = _mat_hoarding_emerald if is_land_only else _mat_trim_light
	var cap_mat: Material = _mat_hq_gold if is_land_only else _mat_safety_yellow
	var post_mat: Material = _mat_hq_gold if is_land_only else _mat_dark_iron
	var f_h: float = 1.65 if is_land_only else 1.25
	# 东西围挡
	for sx in [-1.0, 1.0]:
		_tbs(root_n, Vector3(0.44, f_h, pad_d + 0.8), Vector3(sx * hw, 0.72 + f_h * 0.5, 0.0), fence_mat, true)
		_tbs(root_n, Vector3(0.56, 0.24, pad_d + 1.0), Vector3(sx * hw, 0.72 + f_h + 0.08, 0.0), cap_mat, false)
		for pz in range(-int(hd) + 4, int(hd), 11):
			_tbs(root_n, Vector3(0.68, f_h + 0.48, 0.68), Vector3(sx * hw, 0.72 + (f_h + 0.48) * 0.5, float(pz)), post_mat, false)
	# 北围挡（完整）+ 南围挡（中间留出宽阔施工车辆出入口）
	_tbs(root_n, Vector3(pad_w + 1.2, f_h, 0.44), Vector3(0.0, 0.72 + f_h * 0.5, -hd), fence_mat, true)
	_tbs(root_n, Vector3(pad_w + 1.4, 0.24, 0.56), Vector3(0.0, 0.72 + f_h + 0.08, -hd), cap_mat, false)
	for side_g in [-1.0, 1.0]:
		var seg_x_len: float = pad_w * 0.34
		var seg_x_pos: float = side_g * (pad_w * 0.5 - seg_x_len * 0.5 + 0.5)
		_tbs(root_n, Vector3(seg_x_len, f_h, 0.44), Vector3(seg_x_pos, 0.72 + f_h * 0.5, hd), fence_mat, true)
		_tbs(root_n, Vector3(seg_x_len + 0.12, 0.24, 0.56), Vector3(seg_x_pos, 0.72 + f_h + 0.08, hd), cap_mat, false)
	# 入口双立柱 + 夜间微光警示灯球（让待拍空地在黄昏和夜晚也极其醒目！）
	for gx in [-5.8, 5.8]:
		_tbs(root_n, Vector3(0.88, 2.8, 0.88), Vector3(gx, 2.12, hd), post_mat, true)
		_sph(root_n, 0.42, Vector3(gx, 3.72, hd), _mat_led_gold if is_land_only else _mat_lamp_bulb)
	# 四角高亮边界灯标柱
	for csx in [-1.0, 1.0]:
		for csz in [-1.0, 1.0]:
			_tbs(root_n, Vector3(0.84, 2.4, 0.84), Vector3(csx * hw, 1.92, csz * hd), post_mat, false)
			_sph(root_n, 0.36, Vector3(csx * hw, 3.25, csz * hd), _mat_led_gold)

	# 4. 临街《中关村土地出让公示牌》（双钢柱 + 深墨绿/深铁板面 + 香槟金双横条 + 顶灯）
	var board_x: float = -12.5 if kind != 2 else 12.5
	var board_z: float = hd - 3.2
	_tbs(root_n, Vector3(0.32, 6.2, 0.32), Vector3(board_x - 3.6, 3.8, board_z), _mat_dark_iron, true)
	_tbs(root_n, Vector3(0.32, 6.2, 0.32), Vector3(board_x + 3.6, 3.8, board_z), _mat_dark_iron, true)
	_tbs(root_n, Vector3(8.4, 3.8, 0.36), Vector3(board_x, 5.2, board_z), _mat_hoarding_emerald if is_land_only else _mat_dark_iron, true)
	_tbs(root_n, Vector3(8.6, 0.28, 0.44), Vector3(board_x, 7.15, board_z), _mat_hq_gold if is_land_only else _mat_safety_yellow, false)
	_tbs(root_n, Vector3(8.6, 0.22, 0.44), Vector3(board_x, 3.25, board_z), _mat_led_gold, false)
	_tbs(root_n, Vector3(6.4, 0.48, 0.44), Vector3(board_x, 5.8, board_z), _mat_led_gold, false)
	_tbs(root_n, Vector3(4.8, 0.34, 0.44), Vector3(board_x, 4.7, board_z), _mat_sign_panel, false)

	var flag_x: float = 14.2 if board_x < 0.0 else -14.2
	var flag_dir: float = 1.0 if flag_x > 0.0 else -1.0
	if is_land_only:
		# 玩家已拍囤地专属细节：与公示牌左右对称的企业金旗杆 + 带吊钩与斜拉索的迷你金色塔吊 + 项目部板房
		_cyl(root_n, 0.20, 12.5, Vector3(flag_x, 7.0, hd - 3.6), _mat_hq_gold, true)
		_tbs(root_n, Vector3(4.2, 2.2, 0.16), Vector3(flag_x + flag_dir * 2.1, 11.8, hd - 3.6), _mat_red_flag, false)
		_add_tower_crane_and_shed(root_n, -12.0, -15.0, 16.5, false, Vector3(11.0, 2.4, -17.5), _mat_hoarding_emerald)
	else:
		# 待拍空地轻量化细节（保持大片开阔平整净地感，仅在角落点缀测绘亭与少量预制管道）
		_tbs(root_n, Vector3(6.2, 2.6, 3.6), Vector3(12.5, 2.2, -18.5), _mat_trim_light, true)
		_tbs(root_n, Vector3(6.6, 0.30, 4.0), Vector3(12.5, 3.6, -18.5), _mat_civic_roof_sage, false)
		_tbs(root_n, Vector3(3.8, 0.95, 3.72), Vector3(12.5, 2.35, -18.5), _mat_window_glass_tint, false)
		# 角落整齐堆放 3 根浅灰预制水泥管与测绘旗杆
		for pi_c in range(3):
			_cyl(root_n, 0.62, 4.4, Vector3(-13.5 + float(pi_c) * 1.45, 1.55, -17.5), _mat_concrete, false, Vector3(PI * 0.5, 0.0, 0.0))
		_cyl(root_n, 0.16, 8.2, Vector3(flag_x, 4.9, hd - 3.6), _mat_metal_bright, false)
		_tbs(root_n, Vector3(3.0, 1.6, 0.14), Vector3(flag_x + flag_dir * 1.5, 7.9, hd - 3.6), _mat_safety_yellow, false)

	# 仅在围挡外四角种 4 棵整齐行道树，确保地块中央 100% 视野开阔无遮挡
	_scatter_lot_trees(root_n, [
		Vector3(-23.0, 0.72, -27.5), Vector3(23.0, 0.72, -27.5),
		Vector3(-23.0, 0.72, 27.5), Vector3(23.0, 0.72, 27.5),
	])

	var sign_y: float = 13.5 if is_land_only else 7.6
	_add_roof_sign(root_n, lot_name, Vector3(0.0, sign_y, 0.0), is_land_only, false, true)
	if dimmed:
		_apply_ghost_clay_to_subtree(root_n)
	return 16.0 if is_land_only else 9.0


func _build_constructing_lot(center: Vector3, lot_name: String, lm: Dictionary, site: Dictionary, _lot_i: int, dimmed: bool) -> float:
	# 在建自建大楼专属 3D 工地：随工期逐月拔高的混凝土主体骨架 + 墨绿防尘脚手架 + 高耸黄黑工程塔吊 + 航空警示灯
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)

	var tot_m: int = maxi(1, int(site.get("build_months_total", 9)))
	var left_m: int = clampi(int(site.get("build_months_left", 1)), 1, tot_m)
	var prog: float = clampf(float(tot_m - left_m) / float(tot_m), 0.12, 0.92)
	var floors_tgt: int = clampi(int(lm.get("floors", 16)), 8, 36)
	var max_h: float = clampf(12.0 + float(floors_tgt) * 1.15, 22.0, 48.0)
	var cur_h: float = maxf(9.0, max_h * (0.28 + prog * 0.66))

	# 1. 工地硬化底板 + 墨绿鎏金围挡
	var hw: float = LOT_W * 0.5 - 1.6
	var hd: float = LOT_D * 0.5 - 1.6
	_tbs(root_n, Vector3(LOT_W - 1.2, 0.85, LOT_D - 1.2), Vector3(0.0, 0.42, 0.0), _mat_concrete, false)
	_tbs(root_n, Vector3(hw * 2.0, 1.8, 0.40), Vector3(0.0, 1.75, -hd), _mat_hoarding_emerald, true)
	_tbs(root_n, Vector3(0.40, 1.8, hd * 2.0), Vector3(-hw, 1.75, 0.0), _mat_hoarding_emerald, true)
	_tbs(root_n, Vector3(0.40, 1.8, hd * 2.0), Vector3(hw, 1.75, 0.0), _mat_hoarding_emerald, true)
	_tbs(root_n, Vector3(hw * 0.72, 1.8, 0.40), Vector3(-hw * 0.64, 1.75, hd), _mat_hoarding_emerald, true)
	_tbs(root_n, Vector3(hw * 0.72, 1.8, 0.40), Vector3(hw * 0.64, 1.75, hd), _mat_hoarding_emerald, true)
	_tbs(root_n, Vector3(hw * 2.0, 0.24, 0.48), Vector3(0.0, 2.72, -hd), _mat_safety_yellow, false)

	# 2. 逐月拔高的混凝土核心筒 + 层间楼板 + 墨绿安全防护网 + 顶部外露钢柱
	var core_w: float = 22.0
	var core_d: float = 20.0
	_tbs(root_n, Vector3(core_w, cur_h, core_d), Vector3(0.0, 0.85 + cur_h * 0.5, -1.5), _mat_concrete, true)
	var net_h: float = cur_h * 0.64
	_tbs(root_n, Vector3(core_w + 0.75, net_h, core_d + 0.75), Vector3(0.0, 0.85 + cur_h - net_h * 0.5 - 1.2, -1.5), _mat_hoarding_emerald, true)
	var slab_cnt: int = clampi(int(floor(cur_h / 3.8)), 2, 10)
	for si in range(1, slab_cnt + 1):
		var sy: float = 0.85 + float(si) * (cur_h / float(slab_cnt))
		_tbs(root_n, Vector3(core_w + 1.15, 0.36, core_d + 1.15), Vector3(0.0, sy, -1.5), _mat_trim_light, false)
	for cx in [-core_w * 0.46, 0.0, core_w * 0.46]:
		for cz in [-core_d * 0.46, core_d * 0.46]:
			_tbs(root_n, Vector3(0.62, 3.2, 0.62), Vector3(cx, 0.85 + cur_h + 1.6, -1.5 + cz), _mat_dark_iron, false)

	# 3. 高耸施工塔吊 + 现场项目部板房（共用工地组件）
	var cr_h: float = cur_h + 10.5
	_add_tower_crane_and_shed(root_n, -13.5, -14.5, cr_h, true, Vector3(13.0, 2.35, 16.5), _mat_safety_yellow)

	var top_h: float = 1.0 + cr_h + 5.5
	_add_roof_sign(root_n, lot_name, Vector3(0.0, cur_h + 5.5, -1.5), true, false, false)
	if dimmed:
		_apply_ghost_clay_to_subtree(root_n)
	return top_h


func _add_tower_crane_and_shed(root_n: Node3D, cr_x: float, cr_z: float, cr_h: float, heavy: bool, shed_pos: Vector3, shed_roof_mat: StandardMaterial3D) -> void:
	var base_s: float = 3.6 if heavy else 3.4
	var mast_w: float = 1.35 if heavy else 1.15
	var cab_s: float = 2.2 if heavy else 1.85
	var jib_y: float = (1.0 + cr_h + 1.2) if heavy else 18.4
	_tbs(root_n, Vector3(base_s, 1.0 if heavy else 0.9, base_s), Vector3(cr_x, 1.35, cr_z), _mat_concrete, true)
	_tbs(root_n, Vector3(mast_w, cr_h, mast_w), Vector3(cr_x, (1.0 + cr_h * 0.5) if heavy else 9.8, cr_z), _mat_safety_yellow, true)
	_tbs(root_n, Vector3(cab_s, 1.7 if heavy else 1.45, cab_s), Vector3(cr_x, (1.0 + cr_h + 0.5) if heavy else 17.5, cr_z), _mat_dark_iron, false)
	_tbs(root_n, Vector3(0.65 if heavy else 0.56, 3.8 if heavy else 3.2, 0.65 if heavy else 0.56), Vector3(cr_x, (1.0 + cr_h + 3.2) if heavy else 20.0, cr_z), _mat_safety_yellow, false)
	_tbs(root_n, Vector3(23.0 if heavy else 17.5, 0.88 if heavy else 0.72, 0.92 if heavy else 0.78), Vector3(cr_x + (7.2 if heavy else 4.8), jib_y, cr_z + (3.8 if heavy else 2.2)), _mat_safety_yellow, true, Vector3(0.0, -0.45 if heavy else -0.35, 0.0))
	if not heavy:
		_tbs(root_n, Vector3(10.8, 0.12, 0.12), Vector3(cr_x + 4.4, 19.9, cr_z + 1.8), _mat_dark_iron, false, Vector3(0.0, -0.35, -0.26))
	_tbs(root_n, Vector3(2.8 if heavy else 2.4, 1.5 if heavy else 1.3, 1.6 if heavy else 1.4), Vector3(cr_x - (3.8 if heavy else 3.2), jib_y - 0.2, cr_z - (1.8 if heavy else 1.4)), _mat_concrete, false)
	_tbs(root_n, Vector3(0.16 if heavy else 0.14, 7.6 if heavy else 7.2, 0.16 if heavy else 0.14), Vector3(cr_x + (14.5 if heavy else 10.6), jib_y - (4.0 if heavy else 3.6), cr_z + (7.8 if heavy else 4.4)), _mat_dark_iron, false)
	_tbs(root_n, Vector3(0.88 if heavy else 0.68, 1.0 if heavy else 0.85, 0.88 if heavy else 0.68), Vector3(cr_x + (14.5 if heavy else 10.6), jib_y - (8.0 if heavy else 7.3), cr_z + (7.8 if heavy else 4.4)), _mat_hq_gold, false)
	_tbs(root_n, Vector3(0.65 if heavy else 0.45, 0.65 if heavy else 0.45, 0.65 if heavy else 0.45), Vector3(cr_x, (1.0 + cr_h + 5.2) if heavy else 21.8, cr_z), _mat_beacon_red, false)
	_tbs(root_n, Vector3(8.5, 3.0, 4.2), shed_pos, _mat_trim_light, true)
	_tbs(root_n, Vector3(8.8, 0.34, 4.5), Vector3(shed_pos.x, shed_pos.y + 1.6, shed_pos.z), shed_roof_mat, false)
	_tbs(root_n, Vector3(5.6, 1.1, 4.32), Vector3(shed_pos.x, shed_pos.y + 0.15, shed_pos.z), _mat_lobby_glow, false)


func _build_civic_plaza_lot(center: Vector3) -> void:
	# 中关村广场核心设计：标志性「生命」双螺旋 DNA 雕塑 + 科创展示穹顶旋转星环（2002+）+ 创业大街车库咖啡展亭
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.8, LOT_D - 2.0), Vector3(0.0, 0.4, 0.0), _mat_concrete)
	# 现代浅灰花岗岩广场铺装 + 科技中轴微光引导线 + 周边生态绿带
	_tbs(root_n, Vector3(LOT_W - 6.0, 0.25, LOT_D - 6.0), Vector3(0.0, 0.92, 0.0), _mat_trim_light, false)
	_tbs(root_n, Vector3(LOT_W - 10.0, 0.08, 0.42), Vector3(0.0, 1.07, 2.0), _mat_canal_rim, false)
	_tbs(root_n, Vector3(0.42, 0.08, LOT_D - 12.0), Vector3(-9.5, 1.07, 0.0), _mat_canal_rim, false)
	for gz_c in [-24.0, 24.0]:
		_tbs(root_n, Vector3(14.0, 0.45, 5.0), Vector3(-16.0, 1.15, gz_c), _mat_pitch_green, false)

	# 1. 中关村广场灵魂图腾：「生命」双螺旋 DNA 科创雕塑（三层圆形石阶 + 连续缠绕香槟金/科技青蓝双螺旋丝带 + 银色碱基连杆 + 顶部光核）
	var mon_pos: Vector3 = Vector3(-9.5, 1.0, 3.0)
	_cyl(root_n, 7.2, 0.65, mon_pos + Vector3(0.0, 0.32, 0.0), _mat_concrete, true)
	_cyl(root_n, 5.4, 0.95, mon_pos + Vector3(0.0, 0.95, 0.0), _mat_trim_light, true)
	_cyl(root_n, 4.2, 0.28, mon_pos + Vector3(0.0, 1.50, 0.0), _mat_canal_rim, false)
	_cyl(root_n, 2.8, 0.42, mon_pos + Vector3(0.0, 1.75, 0.0), _mat_dark_iron, true)
	var helix_steps: int = 34
	var helix_r: float = 3.0
	var helix_h: float = 21.6
	for hi in range(helix_steps):
		var frac: float = float(hi) / float(helix_steps - 1)
		var ang: float = frac * TAU * 1.90
		var hy: float = 2.2 + frac * helix_h
		var r_cur: float = helix_r * (1.0 - frac * 0.20)
		var p_a: Vector3 = mon_pos + Vector3(cos(ang) * r_cur, hy, sin(ang) * r_cur)
		var p_b: Vector3 = mon_pos + Vector3(cos(ang + PI) * r_cur, hy, sin(ang + PI) * r_cur)
		# 加密连续丝带节段（贴合切向微倾，形成流线型双螺旋雕塑而非零散圆珠串）
		_tbs(root_n, Vector3(0.86, 0.98, 0.64), p_a, _mat_hq_gold, true, Vector3(0.28, -ang, 0.18))
		_tbs(root_n, Vector3(0.86, 0.98, 0.64), p_b, _mat_canal_rim, true, Vector3(-0.28, -ang, -0.18))
		if hi % 3 == 0:
			_tbs(root_n, Vector3(r_cur * 2.0, 0.24, 0.24), mon_pos + Vector3(0.0, hy, 0.0), _mat_metal_bright, false, Vector3(0.0, -ang, 0.0))
	# 螺旋冠顶：双螺旋汇聚托座与发光香槟金科创星核（无笨重中轴粗柱）
	_cyl(root_n, 1.85, 0.28, mon_pos + Vector3(0.0, 24.0, 0.0), _mat_metal_bright, false)
	_sph(root_n, 1.25, mon_pos + Vector3(0.0, 25.0, 0.0), _mat_led_gold)

	# 2. 广场东北部「中关村科创展示穹顶 & 旋转星轨光环」（2002 年起建成，此前为开阔学术广场）
	if _era_year() >= 2002:
		_build_ferris_wheel(root_n)

	# 3. 广场南侧「车库咖啡 & 创业大街极客玻璃展亭」（浅石吧台底座 + 三面通透暖光玻璃窗格与银灰竖框 + 悬挑平顶 + 露天咖啡座）
	for bi in range(3):
		var bx_m: float = -12.0 + float(bi) * 12.0
		var bz_m: float = 20.5
		var accent_cf: Material = _mat_canal_rim if bi % 2 == 0 else _mat_led_gold
		# 暖石基座围台 + 退进暖光玻璃展厅核心
		_tbs(root_n, Vector3(6.4, 0.95, 4.0), Vector3(bx_m, 1.48, bz_m), _mat_trim_light, true)
		_tbs(root_n, Vector3(5.9, 2.05, 3.5), Vector3(bx_m, 2.85, bz_m), _mat_lobby_glow, false)
		# 精致竖向金属玻璃幕墙窗梃 + 顶部横框（告别僵硬黑块）
		for mx_c in [-2.85, -1.42, 0.0, 1.42, 2.85]:
			_tbs(root_n, Vector3(0.18, 2.25, 0.22), Vector3(bx_m + mx_c, 2.88, bz_m - 1.82), _mat_metal_bright, false)
			_tbs(root_n, Vector3(0.18, 2.25, 0.22), Vector3(bx_m + mx_c, 2.88, bz_m + 1.82), _mat_metal_bright, false)
		for mz_c in [-1.72, 0.0, 1.72]:
			_tbs(root_n, Vector3(0.22, 2.25, 0.18), Vector3(bx_m - 3.02, 2.88, bz_m + mz_c), _mat_metal_bright, false)
			_tbs(root_n, Vector3(0.22, 2.25, 0.18), Vector3(bx_m + 3.02, 2.88, bz_m + mz_c), _mat_metal_bright, false)
		# 轻薄悬挑深灰雨棚 + 科技青蓝/香槟金细眉光带
		_tbs(root_n, Vector3(7.0, 0.30, 4.8), Vector3(bx_m, 4.08, bz_m - 0.15), _mat_dark_iron, true)
		_tbs(root_n, Vector3(7.12, 0.16, 4.92), Vector3(bx_m, 4.28, bz_m - 0.15), accent_cf, false)
		# 亭前极客露天咖啡小圆桌与遮阳伞（复用已合批材质，零新增 DrawCall 批次）
		_cyl(root_n, 0.95, 0.18, Vector3(bx_m, 1.92, bz_m - 4.8), _mat_trim_light, true)
		_cyl(root_n, 0.14, 1.0, Vector3(bx_m, 1.45, bz_m - 4.8), _mat_dark_iron, false)
		_cyl(root_n, 1.85, 0.42, Vector3(bx_m, 3.45, bz_m - 4.8), _mat_roof_warm, true)
		_cyl(root_n, 0.10, 1.55, Vector3(bx_m, 2.68, bz_m - 4.8), _mat_dark_iron, false)

	_scatter_lot_trees(root_n, [
		Vector3(-21.0, 1.0, -21.0), Vector3(-21.0, 1.0, 22.0),
		Vector3(21.0, 1.0, 22.0), Vector3(-21.0, 1.0, -4.0),
	])
	_map_label_anchors.append({
		"kind": "landmark_public",
		"id": -2,
		"title": "中关村广场",
		"sub": "「生命」双螺旋 · 科创穹顶 · 创业咖啡" if _era_year() >= 2002 else "「生命」双螺旋雕塑 · 创业街广场",
		"world_pos": center + Vector3(-9.5, 29.8, 1.0),
		"mid_pos": center + Vector3(-9.5, 16.0, 1.0),
		"priority": 1,
	})


func _build_campus_playground_lot(center: Vector3) -> void:
	# 复刻参考图右下经典红胶跑道体育场：双端半圆弧环形跑道 + 完整足球场白线 + 立体球门 + 4 座高杆泛光灯塔 + 观众看台 + 自行车架
	var root_n: Node3D = Node3D.new()
	root_n.position = center
	_buildings_root.add_child(root_n)
	_add_box(root_n, Vector3(LOT_W - 2.0, 0.8, LOT_D - 2.0), Vector3(0.0, 0.4, 0.0), _mat_concrete)
	# 操场四周绿篱低墙
	_add_courtyard_wall(root_n, LOT_W - 3.6, LOT_D - 3.6, 0.8)

	# 1. 双端半圆弧红胶环形跑道（外圈红胶 + 白色分道线 + 内场翠绿草坪）
	var tr_r: float = 18.2
	var tr_len: float = 20.0
	_tbs(root_n, Vector3(tr_r * 2.0, 0.32, tr_len), Vector3(0.0, 0.96, 0.0), _mat_track_terra, false)
	_cyl(root_n, tr_r, 0.32, Vector3(0.0, 0.96, -tr_len * 0.5), _mat_track_terra, false)
	_cyl(root_n, tr_r, 0.32, Vector3(0.0, 0.96, tr_len * 0.5), _mat_track_terra, false)
	# 白色跑道中环分道线
	var ln_r: float = 15.6
	_tbs(root_n, Vector3(ln_r * 2.0, 0.36, tr_len), Vector3(0.0, 0.98, 0.0), _mat_road_mark, false)
	_cyl(root_n, ln_r, 0.36, Vector3(0.0, 0.98, -tr_len * 0.5), _mat_road_mark, false)
	_cyl(root_n, ln_r, 0.36, Vector3(0.0, 0.98, tr_len * 0.5), _mat_road_mark, false)
	_tbs(root_n, Vector3((ln_r - 0.38) * 2.0, 0.39, tr_len), Vector3(0.0, 1.00, 0.0), _mat_track_terra, false)
	_cyl(root_n, ln_r - 0.38, 0.39, Vector3(0.0, 1.00, -tr_len * 0.5), _mat_track_terra, false)
	_cyl(root_n, ln_r - 0.38, 0.39, Vector3(0.0, 1.00, tr_len * 0.5), _mat_track_terra, false)
	# 内场翠绿足球草坪（带半圆端头）
	var pt_r: float = 12.6
	_tbs(root_n, Vector3(pt_r * 2.0, 0.44, tr_len), Vector3(0.0, 1.03, 0.0), _mat_pitch_green, false)
	_cyl(root_n, pt_r, 0.44, Vector3(0.0, 1.03, -tr_len * 0.5), _mat_pitch_green, false)
	_cyl(root_n, pt_r, 0.44, Vector3(0.0, 1.03, tr_len * 0.5), _mat_pitch_green, false)

	# 2. 完整白色足球场标线（外框 + 中线 + 中圈 + 双侧大禁区 + 2 座立体白色球门）
	var pw_f: float = 21.0
	var pd_f: float = 32.0
	var py_l: float = 1.28
	_tbs(root_n, Vector3(pw_f, 0.06, 0.35), Vector3(0.0, py_l, 0.0), _mat_road_mark, false)
	_tbs(root_n, Vector3(pw_f, 0.06, 0.35), Vector3(0.0, py_l, -pd_f * 0.5), _mat_road_mark, false)
	_tbs(root_n, Vector3(pw_f, 0.06, 0.35), Vector3(0.0, py_l, pd_f * 0.5), _mat_road_mark, false)
	_tbs(root_n, Vector3(0.35, 0.06, pd_f), Vector3(-pw_f * 0.5, py_l, 0.0), _mat_road_mark, false)
	_tbs(root_n, Vector3(0.35, 0.06, pd_f), Vector3(pw_f * 0.5, py_l, 0.0), _mat_road_mark, false)
	_cyl(root_n, 4.2, 0.06, Vector3(0.0, py_l, 0.0), _mat_road_mark, false)
	_cyl(root_n, 3.85, 0.08, Vector3(0.0, py_l + 0.01, 0.0), _mat_pitch_green, false)
	_cyl(root_n, 0.45, 0.09, Vector3(0.0, py_l + 0.02, 0.0), _mat_road_mark, false)
	for gz_s in [-1.0, 1.0]:
		var goal_z: float = gz_s * (pd_f * 0.5)
		_tbs(root_n, Vector3(11.0, 0.06, 0.32), Vector3(0.0, py_l, goal_z - gz_s * 5.2), _mat_road_mark, false)
		_tbs(root_n, Vector3(0.32, 0.06, 5.2), Vector3(-5.5, py_l, goal_z - gz_s * 2.6), _mat_road_mark, false)
		_tbs(root_n, Vector3(0.32, 0.06, 5.2), Vector3(5.5, py_l, goal_z - gz_s * 2.6), _mat_road_mark, false)
		# 小禁区线 + 点球点
		_tbs(root_n, Vector3(6.4, 0.06, 0.24), Vector3(0.0, py_l, goal_z - gz_s * 2.1), _mat_road_mark, false)
		_tbs(root_n, Vector3(0.24, 0.06, 2.1), Vector3(-3.2, py_l, goal_z - gz_s * 1.05), _mat_road_mark, false)
		_tbs(root_n, Vector3(0.24, 0.06, 2.1), Vector3(3.2, py_l, goal_z - gz_s * 1.05), _mat_road_mark, false)
		_cyl(root_n, 0.32, 0.08, Vector3(0.0, py_l + 0.01, goal_z - gz_s * 3.6), _mat_road_mark, false)
		# 立体球门框与后撑杆
		_tbs(root_n, Vector3(0.28, 2.2, 0.28), Vector3(-2.8, py_l + 1.1, goal_z), _mat_sign_panel, false)
		_tbs(root_n, Vector3(0.28, 2.2, 0.28), Vector3(2.8, py_l + 1.1, goal_z), _mat_sign_panel, false)
		_tbs(root_n, Vector3(5.8, 0.28, 0.28), Vector3(0.0, py_l + 2.2, goal_z), _mat_sign_panel, false)
		_tbs(root_n, Vector3(5.6, 0.16, 0.16), Vector3(0.0, py_l + 1.9, goal_z + gz_s * 1.25), _mat_sign_panel, false)
		_tbs(root_n, Vector3(0.16, 1.9, 0.16), Vector3(-2.75, py_l + 0.95, goal_z + gz_s * 1.25), _mat_sign_panel, false)
		_tbs(root_n, Vector3(0.16, 1.9, 0.16), Vector3(2.75, py_l + 0.95, goal_z + gz_s * 1.25), _mat_sign_panel, false)

	# 3. 四角高杆球场泛光灯塔（复刻参考图 4 座黑色球场高杆灯 + 多联暖白发光灯头）
	for fl_x in [-21.5, 21.5]:
		for fl_z in [-23.0, 23.0]:
			_tbs(root_n, Vector3(0.65, 15.0, 0.65), Vector3(fl_x, 8.3, fl_z), _mat_dark_iron, true)
			_tbs(root_n, Vector3(3.6, 1.1, 0.9), Vector3(fl_x * 0.95, 15.8, fl_z * 0.95), _mat_dark_iron, false, Vector3(0.0, atan2(-fl_x, -fl_z), 0.0))
			_tbs(root_n, Vector3(3.1, 0.72, 0.45), Vector3(fl_x * 0.94, 15.6, fl_z * 0.94), _mat_lamp_bulb, false)

	# 西侧观众看台风雨棚 + 南口自行车停放架
	_tbs(root_n, Vector3(3.4, 3.8, 18.0), Vector3(-22.5, 2.7, 0.0), _mat_trim_light, true)
	_tbs(root_n, Vector3(4.2, 0.45, 19.0), Vector3(-22.2, 4.8, 0.0), _mat_roof_slate, true)
	for bk_x in range(-8, 9, 4):
		_tbs(root_n, Vector3(0.22, 1.1, 2.2), Vector3(float(bk_x), 1.45, 28.5), _mat_dark_iron, false)

	_scatter_lot_trees(root_n, [Vector3(-23.5, 0.8, -16.0), Vector3(23.5, 0.8, -16.0), Vector3(-23.5, 0.8, 16.0), Vector3(23.5, 0.8, 16.0)])
	_map_label_anchors.append({
		"kind": "landmark_public",
		"id": -3,
		"title": "海淀校园运动场",
		"sub": "标准田径跑道 · 足球场",
		"world_pos": center + Vector3(0.0, 11.5, 0.0),
		"priority": 1,
	})


func _add_roof_sign(parent: Node3D, text_s: String, pos: Vector3, is_owned: bool, is_rival: bool, is_vacant: bool = false) -> void:
	# 彻底废除低分辨率易发糊的 3D Label3D，改为向 2D 高清矢量铭牌覆盖层注册精准三维楼顶锚点
	if text_s.is_empty():
		return
	var meta: Dictionary = _current_lot_meta
	var lid: int = int(meta.get("id", -1))
	var is_hq: bool = bool(meta.get("is_hq", false))
	var role_s: String = String(meta.get("role", ""))
	var mode_s: String = String(meta.get("mode", ""))
	var lvl_i: int = int(meta.get("level", 1))
	var floors_i: int = int(meta.get("floors", 12))
	var rival_nm: String = String(meta.get("rival_name", ""))
	var zone_lbl: String = String(meta.get("zone_label", ""))
	var buy_p: int = int(meta.get("buy_price", 0))
	var prio: int = 3 if (is_hq or is_owned) else (2 if is_rival else (2 if is_vacant else (2 if lid == 0 else 1)))
	_map_label_anchors.append({
		"kind": "landmark",
		"id": lid,
		"title": text_s,
		"full_name": String(meta.get("full_name", text_s)),
		"world_pos": parent.position + pos,
		"mid_pos": parent.position + Vector3(pos.x, maxf(6.0, pos.y * 0.52), pos.z),
		"is_owned": is_owned,
		"is_hq": is_hq,
		"is_rival": is_rival,
		"is_vacant": is_vacant,
		"is_land_only": bool(meta.get("is_land_only", false)),
		"is_constructing": bool(meta.get("is_constructing", false)),
		"build_months_left": int(meta.get("build_months_left", 0)),
		"build_months_total": int(meta.get("build_months_total", 0)),
		"target_role": String(meta.get("target_role", "")),
		"tenant_names": String(meta.get("tenant_names", "")),
		"role": role_s,
		"mode": mode_s,
		"level": lvl_i,
		"floors": floors_i,
		"buy_price": buy_p,
		"rival_name": rival_nm,
		"zone_type": String(meta.get("zone_type", "")),
		"zone_label": zone_lbl,
		"open": bool(meta.get("open", true)),
		"priority": prio,
	})


func _scatter_lot_trees(parent: Node3D, pts: Array) -> void:
	# 千人小镇式行道树：石材树池 + 土壤面 + 树干 + 4 簇环形 + 1 簇顶冠扰动二十面体树冠（实例色差）+ 树下接触暗影，全部合批
	var palette: Array[Color] = [Color("#5F8A43"), Color("#71984D"), Color("#49763B"), Color("#88A958"), Color("#5C7F48"), Color("#6E8F4E")]
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var seed_t: int = absi(int(round(p.x * 13.0 + p.z * 7.0)) + i * 29)
		var sc: float = 0.88 + float(seed_t % 5) * 0.06
		var rot_a: float = float(seed_t % 12) * (TAU / 12.0)
		_add_ground_ao(parent, p + Vector3(0.0, 0.26, 0.0), Vector2(6.2 * sc, 6.2 * sc), true)
		_tb(parent, Vector3(1.55 * sc, 0.24, 1.55 * sc), p + Vector3(0.0, 0.12, 0.0), _mat_trim_light)
		_tb(parent, Vector3(1.22 * sc, 0.05, 1.22 * sc), p + Vector3(0.0, 0.265, 0.0), _mat_vacant_earth)
		var trunk_xf: Transform3D = Transform3D(Basis.from_scale(Vector3(0.62 * sc, 3.0 * sc, 0.62 * sc)), p + Vector3(0.0, 1.5 * sc, 0.0))
		if not _batch_add(parent, _unit_cyl_mesh, _mat_trunk, trunk_xf, Color.WHITE, true):
			_cylb(parent, 0.31 * sc, 3.0 * sc, p + Vector3(0.0, 1.5 * sc, 0.0), _mat_trunk)
		var r_main: float = 1.78 * sc
		for k in range(5):
			var ang: float = rot_a + float(k) * (TAU / 4.0)
			var off: Vector3 = Vector3(0.0, 4.55 * sc, 0.0)
			var cr: float = r_main * 0.98
			if k < 4:
				off = Vector3(cos(ang) * r_main * 0.50, 3.30 * sc + float(k % 2) * 0.38 * sc, sin(ang) * r_main * 0.50)
				cr = r_main * (1.02 + float((seed_t + k) % 3) * 0.06)
			var cb: Basis = Basis(Vector3.UP, ang) * Basis.from_scale(Vector3(cr * 2.0, cr * 2.0 * 0.94, cr * 2.0))
			var col: Color = palette[(seed_t + k * 2) % palette.size()]
			if not _batch_add(parent, _canopy_mesh, _mat_foliage_vc, Transform3D(cb, p + off), col, true):
				var mi: MeshInstance3D = MeshInstance3D.new()
				mi.mesh = _canopy_mesh
				mi.transform = Transform3D(cb, p + off)
				mi.material_override = _mat_foliage_b
				parent.add_child(mi)


# ==============================================================================
# 选中与悬停 3D 发光线框（极简建筑蓝图高亮，零杂乱贴片）
# ==============================================================================
func _build_selection_rings() -> void:
	_highlight_ring = _make_ring_mesh(Color("#147F9D"), Color("#4CE1FF"))
	_highlight_ring.visible = false
	_fx_root.add_child(_highlight_ring)

	_hover_ring = _make_ring_mesh(Color("#E3A83B"), Color("#FFD978"))
	_hover_ring.visible = false
	_fx_root.add_child(_hover_ring)


func _make_ring_mesh(col: Color, emit_c: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(LOT_W + 1.5, 0.55, LOT_D + 1.5)
	mi.mesh = bm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, 0.34)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = emit_c
	m.emission_energy_multiplier = 1.4
	mi.material_override = m
	return mi


func _update_ring_transform(ring: MeshInstance3D, lid: int, y_pos: float) -> void:
	if ring == null:
		return
	if lid < 0 or not _landmark_to_lot.has(lid):
		ring.visible = false
		return
	var c: Vector3 = _lot_center(int(_landmark_to_lot[lid]))
	ring.position = Vector3(c.x, y_pos, c.z)
	ring.visible = true


# ==============================================================================
# 32 辆 3D 车流（公交/出租/轿车）、48 位运河步道行人、夜间巡航发光飞艇
# ==============================================================================
func _build_vehicles_and_pedestrians() -> void:
	_vehicles.clear()
	_peds.clear()
	var body_colors: Array[Color] = [
		Color("#F4F8FB"), Color("#1E88A8"), Color("#E6B43C"),
		Color("#D66853"), Color("#567085"), Color("#E8EEF2"),
	]
	var car_vc_mat: StandardMaterial3D = _make_simple_mat(Color.WHITE, 0.24, 0.28)
	car_vc_mat.vertex_color_use_as_albedo = true
	car_vc_mat.vertex_color_is_srgb = true
	var cabin_glass: StandardMaterial3D = StandardMaterial3D.new()
	cabin_glass.albedo_color = Color(0.55, 0.72, 0.80, 0.45)
	cabin_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cabin_glass.roughness = 0.14
	cabin_glass.metallic = 0.20
	var hl_pool_q: PlaneMesh = PlaneMesh.new()
	hl_pool_q.size = Vector2(3.6, 5.8)

	# 32 辆车流全部合批为共享 MultiMesh（零每帧 Node3D 树更新，293 独立网格压至 8 个 MultiMesh）
	var bus_count: int = 0
	var sedan_count: int = 0
	var taxi_count: int = 0
	for i in range(32):
		var is_bus: bool = (i % 6 == 0)
		var is_taxi: bool = (not is_bus) and (i % 5 == 2)
		if is_bus:
			bus_count += 1
		else:
			sedan_count += 1
			if is_taxi:
				taxi_count += 1

	_veh_body_mm = _make_dyn_mmi(_vehicles_root, _unit_box_mesh, car_vc_mat, 32, true, true)
	_veh_bus_win_mm = _make_dyn_mmi(_vehicles_root, _unit_box_mesh, _mat_lobby_glow, bus_count, false, false)
	_veh_cabin_mm = _make_dyn_mmi(_vehicles_root, _unit_box_mesh, cabin_glass, sedan_count, false, false)
	_veh_taxi_sign_mm = _make_dyn_mmi(_vehicles_root, _unit_box_mesh, _mat_led_gold, taxi_count, false, false)
	_veh_wheel_mm = _make_dyn_mmi(_vehicles_root, _unit_box_mesh, _mat_dark_iron, 32 * 4, false, false)
	_veh_hl_mm = _make_dyn_mmi(_vehicles_root, _unit_box_mesh, _mat_car_headlight, 32, false, false)
	_veh_tl_mm = _make_dyn_mmi(_vehicles_root, _unit_box_mesh, _mat_car_taillight, 32, false, false)
	_veh_pool_mm = _make_dyn_mmi(_vehicles_root, hl_pool_q, _car_headlight_pool_mat, 32, false, false)

	var bus_idx: int = 0
	var sedan_idx: int = 0
	var taxi_idx: int = 0
	for i in range(32):
		var is_ns: bool = i < 16
		var is_bus: bool = (i % 6 == 0)
		var is_taxi: bool = (not is_bus) and (i % 5 == 2)
		var v_len: float = 7.4 if is_bus else 4.4
		var v_w: float = 2.5 if is_bus else 2.1
		var v_h: float = 2.55 if is_bus else 1.25
		var col_b: Color = body_colors[1] if is_bus else (body_colors[2] if is_taxi else body_colors[i % body_colors.size()])
		_veh_body_mm.set_instance_color(i, col_b)
		var wh_xfs: Array[Transform3D] = []
		for wx in [-v_w * 0.48, v_w * 0.48]:
			for wz in [-v_len * 0.32, v_len * 0.32]:
				wh_xfs.append(Transform3D(Basis.from_scale(Vector3(0.32, 0.65, 0.65)), Vector3(wx, 0.38, wz)))
		# 双向分道 + 避开所有十字路口的均匀起始排布（每条道路/桥梁双方向各 2 辆车，零初始重叠）
		var local_i: int = i if is_ns else (i - 16)
		var road_idx: int = local_i % 4
		var dir_bit: int = (local_i / 4) % 2
		var slot_idx: int = (local_i / 8) % 2
		var lane_dir: float = 1.0 if dir_bit == 0 else -1.0
		var axis_coord: float = ROAD_XS[road_idx] if is_ns else BRIDGE_ZS[road_idx]
		# 严格遵循右侧通行：南北道南行(+Z)走西侧(-2.4)/北行(-Z)走东侧(+2.4)，东西桥东行(+X)走南侧(+2.4)/西行(-X)走北侧(-2.4)
		var lane_off: float = (-lane_dir * 2.4) if is_ns else (lane_dir * 2.4)
		var pos_along: float = 0.0
		if is_ns:
			var ns_b: float = (-120.0 if slot_idx == 0 else 120.0) if dir_bit == 0 else (-40.0 if slot_idx == 0 else 200.0)
			pos_along = ns_b + float(road_idx) * 6.5 - 9.75
		else:
			var ew_b: float = (-131.0 if slot_idx == 0 else 61.0) if dir_bit == 0 else (-61.0 if slot_idx == 0 else 131.0)
			pos_along = ew_b + float(road_idx) * 5.5 - 8.25
		var base_spd: float = _rng.randf_range(18.0, 30.0) * (0.80 if is_bus else 1.0)
		var entry: Dictionary = {
			"idx": i,
			"ns": is_ns,
			"dir": lane_dir,
			"axis": axis_coord,
			"off": lane_off,
			"t": pos_along,
			"speed": base_spd,
			"cur_speed": base_spd,
			"half_len": v_len * 0.5,
			"half_w": v_w * 0.5,
			"limit": 232.0 if is_ns else 178.0,
			"xf_body": Transform3D(Basis.from_scale(Vector3(v_w, v_h, v_len)), Vector3(0.0, v_h * 0.5 + 0.35, 0.0)),
			"xf_hl": Transform3D(Basis.from_scale(Vector3(v_w * 0.86, 0.44, 0.36)), Vector3(0.0, 0.92, v_len * 0.5 + 0.14)),
			"xf_tl": Transform3D(Basis.from_scale(Vector3(v_w * 0.86, 0.44, 0.36)), Vector3(0.0, 0.92, -v_len * 0.5 - 0.14)),
			"xf_pool": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.24, v_len * 0.5 + 3.0)),
			"xf_wheels": wh_xfs,
			"bus_idx": -1,
			"sedan_idx": -1,
			"taxi_idx": -1,
		}
		if is_bus:
			entry["bus_idx"] = bus_idx
			entry["xf_bus_win"] = Transform3D(Basis.from_scale(Vector3(v_w + 0.06, 0.75, v_len * 0.82)), Vector3(0.0, 2.05, 0.0))
			bus_idx += 1
		else:
			entry["sedan_idx"] = sedan_idx
			entry["xf_cabin"] = Transform3D(Basis.from_scale(Vector3(v_w * 0.82, 0.82, v_len * 0.52)), Vector3(0.0, v_h + 0.72, -0.2))
			sedan_idx += 1
			if is_taxi:
				entry["taxi_idx"] = taxi_idx
				entry["xf_taxi"] = Transform3D(Basis.from_scale(Vector3(0.95, 0.35, 0.42)), Vector3(0.0, v_h + 1.30, -0.15))
				taxi_idx += 1
		_vehicles.append(entry)

	# 参考千人小镇 resident-character-kit.js：96 位多部件低模人物（48 运河步行 + 24 街区/跨桥通勤 + 12 候车亭/长椅落座 + 12 中关村单车骑行）
	# 全部共享 9 个 MultiMesh（接触投影 + 左右摆动双腿 + 躯干 + 摆动双臂 + 头部 + 贴合发壳 + 公文包）与 3 个单车 MultiMesh
	_street_peds.clear()
	_seated_peds.clear()
	_cyclists.clear()
	var total_residents: int = 96
	var coat_cols: Array[Color] = [
		Color("#2E485E"), Color("#B9634B"), Color("#3B7A75"), Color("#6C7A82"),
		Color("#C59142"), Color("#4D6B57"), Color("#E6DFD1"), Color("#7E5A68"),
	]
	var pant_cols: Array[Color] = [
		Color("#2A333B"), Color("#3B454E"), Color("#4A463E"), Color("#2E3E4F"), Color("#564E44"),
	]
	var skin_cols: Array[Color] = [
		Color("#E8C3A4"), Color("#DCAE8C"), Color("#F0D2B8"), Color("#CFA07E"),
	]
	var hair_cols: Array[Color] = [
		Color("#262220"), Color("#342B26"), Color("#49382C"), Color("#2F2D2C"), Color("#6E6B64"),
	]
	var bike_cols: Array[Color] = [
		Color("#262E32"), Color("#2F5A4B"), Color("#3C627A"), Color("#8E4239"), Color("#C9A255"),
	]
	var ped_vc_mat: StandardMaterial3D = _make_simple_mat(Color.WHITE, 0.80, 0.0)
	ped_vc_mat.vertex_color_use_as_albedo = true
	ped_vc_mat.vertex_color_is_srgb = true
	var ped_shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	ped_shadow_mat.albedo_color = Color(0.06, 0.08, 0.09, 0.40)
	ped_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ped_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ped_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var brief_mat: StandardMaterial3D = _make_simple_mat(Color("#3C2D22"), 0.72, 0.08)

	_ped_shadow_mm = _make_dyn_mmi(_peds_root, _unit_cyl_mesh, ped_shadow_mat, total_residents, false, false)
	_ped_leg_l_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, total_residents, true, false)
	_ped_leg_r_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, total_residents, true, false)
	_ped_body_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, total_residents, true, true)
	_ped_arm_l_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, total_residents, true, false)
	_ped_arm_r_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, total_residents, true, false)
	_ped_head_mm = _make_dyn_mmi(_peds_root, _unit_sphere_mesh, ped_vc_mat, total_residents, true, false)
	_ped_hair_mm = _make_dyn_mmi(_peds_root, _unit_sphere_mesh, ped_vc_mat, total_residents, true, false)
	_ped_prop_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, brief_mat, total_residents, false, false)

	for ri in range(total_residents):
		var c_coat: Color = coat_cols[(ri * 3 + (ri / 5)) % coat_cols.size()]
		var c_pant: Color = pant_cols[(ri * 2 + 1) % pant_cols.size()]
		var c_skin: Color = skin_cols[ri % skin_cols.size()]
		var c_hair: Color = hair_cols[(ri * 5 + 2) % hair_cols.size()]
		var c_arm: Color = c_coat.darkened(0.06)
		_ped_body_mm.set_instance_color(ri, c_coat)
		_ped_leg_l_mm.set_instance_color(ri, c_pant)
		_ped_leg_r_mm.set_instance_color(ri, c_pant)
		_ped_arm_l_mm.set_instance_color(ri, c_arm)
		_ped_arm_r_mm.set_instance_color(ri, c_arm)
		_ped_head_mm.set_instance_color(ri, c_skin)
		_ped_hair_mm.set_instance_color(ri, c_hair)

	# (1) 0..47：48 位沿河亲水步道步行居民（保持 _peds.size()==48 与高度包络契约）
	for pi in range(48):
		var bank_x: float = (-19.8 if pi % 2 == 0 else 19.8) + _rng.randf_range(-0.9, 0.9)
		_peds.append({
			"idx": pi,
			"x": bank_x,
			"y": 0.45,
			"z": _rng.randf_range(-220.0, 220.0),
			"dir": 1.0 if (pi % 3 != 0) else -1.0,
			"speed": _rng.randf_range(3.2, 6.0),
			"phase": _rng.randf_range(0.0, TAU),
			"prop": (pi % 4 == 0),
		})

	# (2) 48..71：24 位主干道人行道通勤者（12 人）与 4 座跨河桥行人（12 人）
	var ave_xs: Array[float] = [-102.5, -89.2, 89.2, 102.5]
	for si in range(12):
		var slot_s: int = 48 + si
		_street_peds.append({
			"slot": slot_s,
			"axis": "z",
			"fixed": ave_xs[si % ave_xs.size()] + _rng.randf_range(-0.35, 0.35),
			"t": _rng.randf_range(-215.0, 215.0),
			"lim": 220.0,
			"dir": 1.0 if (si % 2 == 0) else -1.0,
			"speed": _rng.randf_range(3.6, 5.8),
			"phase": _rng.randf_range(0.0, TAU),
			"prop": (si % 2 == 0),
			"base_y": 0.22,
		})
	for bi in range(12):
		var slot_b: int = 60 + bi
		var bz_w: float = BRIDGE_ZS[bi % BRIDGE_ZS.size()]
		var rail_off: float = 5.65 if (bi % 2 == 0) else -5.65
		_street_peds.append({
			"slot": slot_b,
			"axis": "x",
			"fixed": bz_w + rail_off,
			"t": _rng.randf_range(-80.0, 80.0),
			"lim": 86.0,
			"dir": 1.0 if ((bi / 2) % 2 == 0) else -1.0,
			"speed": _rng.randf_range(3.2, 5.2),
			"phase": _rng.randf_range(0.0, TAU),
			"prop": (bi % 3 == 0),
			"base_y": 0.24,
		})

	# (3) 72..83：12 位落座候车亭长椅（8 人）与运河长椅（4 人）的休憩居民
	var seat_specs: Array = [
		{"x": -103.05, "y": 0.42, "z": -121.8, "yaw": PI * 0.5},
		{"x": -103.05, "y": 0.42, "z": -119.4, "yaw": PI * 0.5},
		{"x": -103.05, "y": 0.42, "z": 118.2, "yaw": PI * 0.5},
		{"x": -103.05, "y": 0.42, "z": 120.6, "yaw": PI * 0.5},
		{"x": 103.05, "y": 0.42, "z": -121.8, "yaw": -PI * 0.5},
		{"x": 103.05, "y": 0.42, "z": -119.4, "yaw": -PI * 0.5},
		{"x": 103.05, "y": 0.42, "z": 118.2, "yaw": -PI * 0.5},
		{"x": 103.05, "y": 0.42, "z": 120.6, "yaw": -PI * 0.5},
		{"x": -22.25, "y": 0.42, "z": -52.6, "yaw": PI * 0.5},
		{"x": -22.25, "y": 0.42, "z": 43.4, "yaw": PI * 0.5},
		{"x": 22.25, "y": 0.42, "z": -51.4, "yaw": -PI * 0.5},
		{"x": 22.25, "y": 0.42, "z": 44.6, "yaw": -PI * 0.5},
	]
	for qi in range(seat_specs.size()):
		var sq: Dictionary = seat_specs[qi] as Dictionary
		_seated_peds.append({
			"slot": 72 + qi,
			"x": float(sq["x"]),
			"y": float(sq["y"]),
			"z": float(sq["z"]),
			"yaw": float(sq["yaw"]),
			"phase": float(qi) * 1.13,
		})

	# (4) 84..95：12 位中关村大道非机动车道单车骑行流（零穿模独立慢行道 x = ±96 ± 4.45）
	_bike_wheel_mm = _make_dyn_mmi(_peds_root, _unit_cyl_mesh, _mat_dark_iron, 24, false, false)
	_bike_frame_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, 24, true, false)
	_bike_bar_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, _mat_metal_bright, 12, false, false)
	var bike_lanes: Array = [
		{"x": -96.0 - 4.45, "dir": 1.0},
		{"x": -96.0 + 4.45, "dir": -1.0},
		{"x": 96.0 - 4.45, "dir": 1.0},
		{"x": 96.0 + 4.45, "dir": -1.0},
	]
	for ci in range(12):
		var lane_b: Dictionary = bike_lanes[ci % bike_lanes.size()] as Dictionary
		var bcol: Color = bike_cols[ci % bike_cols.size()]
		_bike_frame_mm.set_instance_color(ci * 2, bcol)
		_bike_frame_mm.set_instance_color(ci * 2 + 1, bcol)
		_cyclists.append({
			"slot": 84 + ci,
			"bike_idx": ci,
			"x": float(lane_b["x"]),
			"dir": float(lane_b["dir"]),
			"z": -190.0 + float(ci / 4) * 138.0 + float(ci % 4) * 21.0,
			"speed": _rng.randf_range(9.5, 13.5),
			"phase": float(ci) * 0.91,
		})

	# 独立 64 人新品发布卖场人流池（同步升级为多部件欢呼/逛展人物，保持 _launch_ped_body_mmi 显隐契约）
	var fest_cols: Array[Color] = [
		Color("#D6493E"), Color("#DDA43C"), Color("#2E9E95"), Color("#3E74B8"),
		Color("#DF8B2E"), Color("#CF684C"), Color("#4A9972"), Color("#EFECE3"),
	]
	_launch_ped_extra_mmis.clear()
	_launch_ped_body_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, 64, true, false)
	_launch_ped_body_mmi = _peds_root.get_child(_peds_root.get_child_count() - 1) as MultiMeshInstance3D
	_launch_ped_head_mm = _make_dyn_mmi(_peds_root, _unit_sphere_mesh, ped_vc_mat, 64, true, false)
	_launch_ped_head_mmi = _peds_root.get_child(_peds_root.get_child_count() - 1) as MultiMeshInstance3D
	_launch_ped_hair_mm = _make_dyn_mmi(_peds_root, _unit_sphere_mesh, ped_vc_mat, 64, true, false)
	_launch_ped_extra_mmis.append(_peds_root.get_child(_peds_root.get_child_count() - 1) as MultiMeshInstance3D)
	_launch_ped_leg_l_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, 64, true, false)
	_launch_ped_extra_mmis.append(_peds_root.get_child(_peds_root.get_child_count() - 1) as MultiMeshInstance3D)
	_launch_ped_leg_r_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, 64, true, false)
	_launch_ped_extra_mmis.append(_peds_root.get_child(_peds_root.get_child_count() - 1) as MultiMeshInstance3D)
	_launch_ped_arm_l_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, 64, true, false)
	_launch_ped_extra_mmis.append(_peds_root.get_child(_peds_root.get_child_count() - 1) as MultiMeshInstance3D)
	_launch_ped_arm_r_mm = _make_dyn_mmi(_peds_root, _unit_box_mesh, ped_vc_mat, 64, true, false)
	_launch_ped_extra_mmis.append(_peds_root.get_child(_peds_root.get_child_count() - 1) as MultiMeshInstance3D)
	if _launch_ped_body_mmi != null:
		_launch_ped_body_mmi.visible = false
	if _launch_ped_head_mmi != null:
		_launch_ped_head_mmi.visible = false
	for emmi in _launch_ped_extra_mmis:
		if emmi != null:
			emmi.visible = false
	_launch_peds.clear()
	for lpi in range(64):
		var lc_c: Color = fest_cols[lpi % fest_cols.size()]
		var lc_p: Color = pant_cols[lpi % pant_cols.size()]
		_launch_ped_body_mm.set_instance_color(lpi, lc_c)
		_launch_ped_head_mm.set_instance_color(lpi, skin_cols[lpi % skin_cols.size()])
		_launch_ped_hair_mm.set_instance_color(lpi, hair_cols[lpi % hair_cols.size()])
		_launch_ped_leg_l_mm.set_instance_color(lpi, lc_p)
		_launch_ped_leg_r_mm.set_instance_color(lpi, lc_p)
		_launch_ped_arm_l_mm.set_instance_color(lpi, lc_c.darkened(0.06))
		_launch_ped_arm_r_mm.set_instance_color(lpi, lc_c.darkened(0.06))
		var is_cheer: bool = lpi >= 36
		_launch_peds.append({
			"idx": lpi,
			"cheer": is_cheer,
			"mall_slot": lpi,
			"ang": float(lpi) * 0.41,
			"rad": 4.2 + float(lpi % 5) * 2.1,
			"t": float(lpi % 18) / 18.0,
			"side": -1.0 if (lpi % 2 == 0) else 1.0,
			"speed": 0.16 + float(lpi % 7) * 0.025,
			"phase": float(lpi) * 0.67,
		})
	# 首帧立即将全部 32 辆车与 96 位居民/骑行者就位至道路、公交亭与运河步道，彻底消除零点堆叠穿帮
	_step_vehicles(0.0)
	_step_pedestrians(0.0)


func get_living_city_stats() -> Dictionary:
	var launch_cnt: int = _launch_peds.size() if (_launch_ped_body_mmi != null and _launch_ped_body_mmi.visible) else 0
	return {
		"vehicles": _vehicles.size(),
		"walkers": _peds.size() + _street_peds.size(),
		"seated": _seated_peds.size(),
		"cyclists": _cyclists.size(),
		"launch_crowd": launch_cnt,
		"total_people": _peds.size() + _street_peds.size() + _seated_peds.size() + _cyclists.size() + launch_cnt,
	}


func _make_dyn_mmi(parent: Node3D, mesh: Mesh, mat: Material, count: int, use_colors: bool, cast_shadow: bool) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.mesh = mesh
	mm.instance_count = count
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mm


func _pack_mmi(parent: Node3D, mesh: Mesh, mat: Material, xfs: Array[Transform3D], cast_shadow: bool = false) -> void:
	if xfs.is_empty():
		return
	var mm: MultiMesh = _make_dyn_mmi(parent, mesh, mat, xfs.size(), false, cast_shadow)
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])


func get_airship_world_pos() -> Vector3:
	return _airship.global_position if _airship != null else Vector3.ZERO


func is_airship_ad_active() -> bool:
	return _airship != null and _airship.visible and bool(_ad_summary.get("has_airship", false))


func get_airship_ad_text() -> String:
	return _airship_ad_text


func _make_airship_label3d(font_sz: int, px_sz: float, is_billboard: bool = false, is_fixed: bool = false) -> Label3D:
	var lbl: Label3D = Label3D.new()
	lbl.font = ThemeFactory.get_bold_font()
	lbl.font_size = font_sz
	lbl.pixel_size = px_sz
	lbl.modulate = Color("#FFF4CE")
	lbl.outline_size = 5 if is_billboard else 6
	lbl.outline_modulate = Color("#5A1412")
	lbl.shaded = false
	lbl.double_sided = false
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if is_billboard:
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.fixed_size = is_fixed
		lbl.render_priority = 4
	return lbl


func _build_airship() -> void:
	_airship = Node3D.new()
	_airship.position = Vector3(0.0, 128.0, 0.0)
	var hull_m: SphereMesh = SphereMesh.new()
	hull_m.radius = 3.6
	hull_m.height = 7.2
	hull_m.radial_segments = 32
	hull_m.rings = 16
	var hull: MeshInstance3D = MeshInstance3D.new()
	hull.mesh = hull_m
	hull.scale = Vector3(1.0, 0.85, 2.5)
	hull.material_override = _make_simple_mat(Color("#D8D2C6"), 0.42, 0.14)
	_airship.add_child(hull)
	_tbs(_airship, Vector3(7.4, 0.95, 7.2), Vector3(0.0, 0.0, 0.0), _mat_led_gold, false)
	# 双舷侧品牌广告屏（玩家投放广告飞艇时高亮绯红鎏金主视觉 + 真实 3D 品牌文字）
	var ad_hull_mat: Material = _make_ad_campaign_material()
	_tbs(_airship, Vector3(0.28, 2.35, 9.2), Vector3(3.62, 0.10, 0.0), ad_hull_mat, false)
	_tbs(_airship, Vector3(0.28, 2.35, 9.2), Vector3(-3.62, 0.10, 0.0), ad_hull_mat, false)
	_airship_hull_lbl_r = _make_airship_label3d(32, 0.052, false, false)
	_airship_hull_lbl_r.position = Vector3(3.84, 0.12, 0.0)
	_airship_hull_lbl_r.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	_airship.add_child(_airship_hull_lbl_r)
	_airship_hull_lbl_l = _make_airship_label3d(32, 0.052, false, false)
	_airship_hull_lbl_l.position = Vector3(-3.84, 0.12, 0.0)
	_airship_hull_lbl_l.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	_airship.add_child(_airship_hull_lbl_l)
	# 尾部牵引红金空中广告横幅（投放飞艇广告时展开并随风轻摆）
	_airship_banner_node = Node3D.new()
	_airship_banner_node.position = Vector3(0.0, -0.35, -8.5)
	_airship_banner_node.visible = false
	_airship.add_child(_airship_banner_node)
	_tbs(_airship_banner_node, Vector3(0.10, 0.10, 4.2), Vector3(0.0, 0.95, -2.1), _mat_led_gold, false)
	_tbs(_airship_banner_node, Vector3(0.10, 0.10, 4.2), Vector3(0.0, -0.95, -2.1), _mat_led_gold, false)
	_tbs(_airship_banner_node, Vector3(0.22, 3.20, 15.2), Vector3(0.0, 0.0, -11.6), ad_hull_mat, false)
	_tbs(_airship_banner_node, Vector3(0.32, 0.24, 15.6), Vector3(0.0, 1.66, -11.6), _mat_led_gold, false)
	_tbs(_airship_banner_node, Vector3(0.32, 0.24, 15.6), Vector3(0.0, -1.66, -11.6), _mat_led_gold, false)
	_airship_banner_lbl_r = _make_airship_label3d(34, 0.062, false, false)
	_airship_banner_lbl_r.position = Vector3(0.20, 0.0, -11.6)
	_airship_banner_lbl_r.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	_airship_banner_node.add_child(_airship_banner_lbl_r)
	_airship_banner_lbl_l = _make_airship_label3d(34, 0.062, false, false)
	_airship_banner_lbl_l.position = Vector3(-0.20, 0.0, -11.6)
	_airship_banner_lbl_l.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	_airship_banner_node.add_child(_airship_banner_lbl_l)
	# 飞艇上方自适应尺寸空中标语（按 32.5° 视场角精确校准 ~16-18px 屏高，清晰可读且不遮挡艇体/横幅）
	_airship_sky_lbl = _make_airship_label3d(26, 0.00030, true, true)
	_airship_sky_lbl.position = Vector3(0.0, 9.8, -1.5)
	_airship_sky_lbl.visible = false
	_airship.add_child(_airship_sky_lbl)
	# 十字形空气动力学尾翼稳定板 + 观光客舱窗带 + 底部航行灯
	_tbs(_airship, Vector3(5.8, 0.22, 2.6), Vector3(0.0, 0.0, -7.2), _mat_trim_bronze, false)
	_tbs(_airship, Vector3(0.22, 5.2, 2.6), Vector3(0.0, 0.0, -7.2), _mat_trim_bronze, false)
	_tbs(_airship, Vector3(1.6, 1.2, 4.2), Vector3(0.0, -3.5, 0.3), _mat_roof_slate, false)
	_tbs(_airship, Vector3(1.72, 0.42, 3.2), Vector3(0.0, -3.45, 0.3), _mat_lobby_glow, false)
	_tbs(_airship, Vector3(0.42, 0.42, 0.42), Vector3(0.0, -4.25, 0.3), _mat_beacon_red, false)
	_fx_root.add_child(_airship)


func _step_vehicles(delta: float) -> void:
	if _veh_body_mm == null:
		return
	var rot_0: Basis = Basis.IDENTITY
	var rot_pi: Basis = Basis(Vector3.UP, PI)
	var rot_p90: Basis = Basis(Vector3.UP, PI * 0.5)
	var rot_n90: Basis = Basis(Vector3.UP, -PI * 0.5)
	var dt_s: float = clampf(delta, 0.0, 0.06)
	var v_cnt: int = _vehicles.size()
	# O(N) 预提取类型化标量快照，消除 O(N^2) 内层循环约 8,000 次/帧字符串字典寻键开销
	var arr_ns: PackedByteArray = PackedByteArray()
	var arr_dir: PackedFloat32Array = PackedFloat32Array()
	var arr_axis: PackedFloat32Array = PackedFloat32Array()
	var arr_off: PackedFloat32Array = PackedFloat32Array()
	var arr_t: PackedFloat32Array = PackedFloat32Array()
	var arr_spd: PackedFloat32Array = PackedFloat32Array()
	var arr_cspd: PackedFloat32Array = PackedFloat32Array()
	var arr_hl: PackedFloat32Array = PackedFloat32Array()
	var arr_hw: PackedFloat32Array = PackedFloat32Array()
	var arr_lim: PackedFloat32Array = PackedFloat32Array()
	if dt_s > 0.0 and v_cnt > 0:
		arr_ns.resize(v_cnt)
		arr_dir.resize(v_cnt)
		arr_axis.resize(v_cnt)
		arr_off.resize(v_cnt)
		arr_t.resize(v_cnt)
		arr_spd.resize(v_cnt)
		arr_cspd.resize(v_cnt)
		arr_hl.resize(v_cnt)
		arr_hw.resize(v_cnt)
		arr_lim.resize(v_cnt)
		for k in range(v_cnt):
			var vk: Dictionary = _vehicles[k]
			arr_ns[k] = 1 if bool(vk["ns"]) else 0
			arr_dir[k] = float(vk["dir"])
			arr_axis[k] = float(vk["axis"])
			arr_off[k] = float(vk["off"])
			arr_t[k] = float(vk["t"])
			var bs_k: float = float(vk["speed"])
			arr_spd[k] = bs_k
			arr_cspd[k] = float(vk.get("cur_speed", bs_k))
			arr_hl[k] = float(vk.get("half_len", 2.2))
			arr_hw[k] = float(vk.get("half_w", 1.05))
			arr_lim[k] = float(vk["limit"])
	for vi in range(v_cnt):
		var v: Dictionary = _vehicles[vi]
		var v_ns: bool = (arr_ns[vi] == 1) if dt_s > 0.0 else bool(v["ns"])
		var v_dir: float = arr_dir[vi] if dt_s > 0.0 else float(v["dir"])
		var v_axis: float = arr_axis[vi] if dt_s > 0.0 else float(v["axis"])
		var v_off: float = arr_off[vi] if dt_s > 0.0 else float(v["off"])
		var v_lane_coord: float = v_axis + v_off
		var t_cur: float = arr_t[vi] if dt_s > 0.0 else float(v["t"])
		var base_spd: float = arr_spd[vi] if dt_s > 0.0 else float(v["speed"])
		var cur_spd: float = arr_cspd[vi] if dt_s > 0.0 else float(v.get("cur_speed", base_spd))
		var v_hl: float = arr_hl[vi] if dt_s > 0.0 else float(v.get("half_len", 2.2))
		var v_hw: float = arr_hw[vi] if dt_s > 0.0 else float(v.get("half_w", 1.05))
		var lim: float = arr_lim[vi] if dt_s > 0.0 else float(v["limit"])
		var span: float = lim * 2.0
		var desired_spd: float = base_spd
		var hard_stop: bool = false
		var stop_cap_dist: float = 9999.0
		if dt_s > 0.0:
			var v_ns_b: int = arr_ns[vi]
			for oi in range(v_cnt):
				if oi == vi:
					continue
				var o_ns_b: int = arr_ns[oi]
				var o_dir: float = arr_dir[oi]
				var o_axis: float = arr_axis[oi]
				var o_off: float = arr_off[oi]
				var o_t: float = arr_t[oi]
				var o_hl: float = arr_hl[oi]
				var o_hw: float = arr_hw[oi]
				if o_ns_b == v_ns_b:
					# 同车道安全跟车（含环回边界距离），彻底杜绝追尾穿模
					if absf(o_axis - v_axis) < 0.5 and o_dir == v_dir:
						var ahead_same: float = fposmod((o_t - t_cur) * v_dir, span)
						var min_gap: float = v_hl + o_hl + 5.2
						if ahead_same > 0.01 and ahead_same < min_gap + 20.0:
							stop_cap_dist = minf(stop_cap_dist, maxf(0.0, ahead_same - min_gap))
							if ahead_same <= min_gap + 0.5:
								desired_spd = 0.0
								hard_stop = true
							else:
								var fg: float = clampf((ahead_same - min_gap) / 20.0, 0.0, 1.0)
								var lead_spd: float = arr_cspd[oi]
								desired_spd = minf(desired_spd, lerpf(0.0, minf(base_spd, lead_spd), fg))
				else:
					# 十字路口防横向碰撞让行：已进路口车辆优先清场，双方同临近按 ETA + idx 严全序仲裁，加硬停线钳位零穿模零死锁
					var cross_t: float = o_axis + o_off
					var o_cross_t: float = v_lane_coord
					var v_clear_h: float = v_hl + o_hw + 3.6
					var o_clear_h: float = o_hl + v_hw + 3.6
					var v_signed: float = (cross_t - t_cur) * v_dir
					var v_to_box: float = v_signed - v_clear_h
					if v_to_box > -0.2 and v_to_box < 22.0:
						var o_signed: float = (o_cross_t - o_t) * o_dir
						var o_to_box: float = o_signed - o_clear_h
						var o_inside: bool = (o_to_box <= 0.0 and o_signed >= -o_clear_h)
						var must_yield: bool = o_inside
						if not must_yield and o_to_box > 0.0 and o_to_box < 21.0:
							var v_eta: float = maxf(0.0, v_to_box) / maxf(8.0, base_spd)
							var o_eta: float = o_to_box / maxf(8.0, arr_spd[oi])
							if o_eta + 0.08 < v_eta or (absf(o_eta - v_eta) <= 0.08 and oi < vi):
								must_yield = true
						if must_yield:
							stop_cap_dist = minf(stop_cap_dist, maxf(0.0, v_to_box))
							if v_to_box <= 1.6:
								desired_spd = 0.0
								hard_stop = true
							else:
								desired_spd = minf(desired_spd, base_spd * clampf((v_to_box - 1.6) / 18.0, 0.0, 1.0))
			if hard_stop:
				cur_spd = 0.0
			elif desired_spd < cur_spd:
				cur_spd = maxf(desired_spd, cur_spd - 160.0 * dt_s)
			else:
				cur_spd = minf(desired_spd, cur_spd + 48.0 * dt_s)
			v["cur_speed"] = cur_spd
			arr_cspd[vi] = cur_spd
			var step_d: float = minf(cur_spd * dt_s, stop_cap_dist)
			var t_next: float = t_cur + v_dir * step_d
			if t_next > lim:
				t_next -= span
			elif t_next < -lim:
				t_next += span
			v["t"] = t_next
			arr_t[vi] = t_next
		var t_draw: float = float(v["t"])
		var car_xf: Transform3D
		if v_ns:
			car_xf = Transform3D(rot_0 if v_dir > 0.0 else rot_pi, Vector3(v_lane_coord, 0.22, t_draw))
		else:
			car_xf = Transform3D(rot_p90 if v_dir > 0.0 else rot_n90, Vector3(t_draw, 0.22, v_lane_coord))
		var i: int = int(v["idx"])
		_veh_body_mm.set_instance_transform(i, car_xf * (v["xf_body"] as Transform3D))
		_veh_hl_mm.set_instance_transform(i, car_xf * (v["xf_hl"] as Transform3D))
		_veh_tl_mm.set_instance_transform(i, car_xf * (v["xf_tl"] as Transform3D))
		_veh_pool_mm.set_instance_transform(i, car_xf * (v["xf_pool"] as Transform3D))
		var wh_xfs: Array = v["xf_wheels"]
		var w_base: int = i * 4
		for wi in range(4):
			_veh_wheel_mm.set_instance_transform(w_base + wi, car_xf * (wh_xfs[wi] as Transform3D))
		var bi: int = int(v["bus_idx"])
		if bi >= 0:
			_veh_bus_win_mm.set_instance_transform(bi, car_xf * (v["xf_bus_win"] as Transform3D))
		else:
			var si: int = int(v["sedan_idx"])
			if si >= 0:
				_veh_cabin_mm.set_instance_transform(si, car_xf * (v["xf_cabin"] as Transform3D))
			var ti: int = int(v["taxi_idx"])
			if ti >= 0:
				_veh_taxi_sign_mm.set_instance_transform(ti, car_xf * (v["xf_taxi"] as Transform3D))


func _refresh_launch_crowd_layout() -> void:
	var is_on: bool = bool(_launch_summary.get("active", false)) and not _launch_mall_centers.is_empty()
	if _launch_ped_body_mmi != null:
		_launch_ped_body_mmi.visible = is_on
	if _launch_ped_head_mmi != null:
		_launch_ped_head_mmi.visible = is_on
	for emmi in _launch_ped_extra_mmis:
		if emmi != null:
			emmi.visible = is_on
	if is_on:
		_step_launch_crowd_and_fx(0.0, _anim_t)


func _step_launch_crowd_and_fx(delta: float, t: float) -> void:
	for b_n in _launch_balloons:
		if is_instance_valid(b_n):
			var by0: float = float(b_n.get_meta("base_y", 14.0))
			var ph: float = float(b_n.get_meta("phase", 0.0))
			b_n.position.y = by0 + sin(t * 2.1 + ph) * 0.65
			b_n.rotation.z = sin(t * 1.4 + ph) * 0.08
	for sp_n in _launch_spotlights:
		if is_instance_valid(sp_n):
			var side_s: float = float(sp_n.get_meta("side", 1.0))
			sp_n.rotation.z = side_s * (0.18 + 0.14 * sin(t * 1.65 + side_s))
			# 保持光柱朝广场外侧高空 (+Z) 倾角，绝不后扫穿透大楼外墙或屋顶
			sp_n.rotation.x = 0.24 + 0.08 * cos(t * 1.15)
	if _launch_ped_body_mm == null or _launch_ped_body_mmi == null or not _launch_ped_body_mmi.visible or _launch_mall_centers.is_empty():
		return
	var sc_body: Basis = Basis.from_scale(Vector3(0.76, 1.04, 0.42))
	var sc_head: Basis = Basis.from_scale(Vector3(0.58, 0.64, 0.56))
	var sc_hair: Basis = Basis.from_scale(Vector3(0.64, 0.48, 0.62))
	var sc_leg: Basis = Basis.from_scale(Vector3(0.26, 1.08, 0.28))
	var sc_arm: Basis = Basis.from_scale(Vector3(0.21, 0.90, 0.22))
	var m_cnt: int = _launch_mall_centers.size()
	for lp in _launch_peds:
		var lpi: int = int(lp["idx"])
		var m_ctr: Vector3 = _launch_mall_centers[int(lp["mall_slot"]) % m_cnt]
		var px: float = m_ctr.x
		var pz: float = m_ctr.z + 25.0
		var py: float = 0.40
		var yaw: float = PI
		var ph: float = float(lp["phase"])
		var is_cheer: bool = bool(lp["cheer"])
		var swing: float = 0.0
		if is_cheer:
			var ang: float = float(lp["ang"])
			var rad: float = float(lp["rad"])
			var stg_off_x: float = -6.0 if m_ctr.x > 0.0 else 6.0
			px = m_ctr.x + stg_off_x + cos(ang) * rad
			pz = m_ctr.z + 27.2 + absf(sin(ang)) * (rad * 0.55)
			py = 0.40 + absf(sin(t * 6.8 + ph)) * 0.36
			yaw = atan2((m_ctr.x + stg_off_x) - px, (m_ctr.z + 24.0) - pz)
		else:
			var prog: float = fposmod(float(lp["t"]) + float(lp["speed"]) * delta, 1.0)
			lp["t"] = prog
			var sd: float = float(lp["side"])
			if prog < 0.65:
				var f0: float = prog / 0.65
				px = m_ctr.x + sd * lerpf(24.5, 2.2, f0)
				pz = m_ctr.z + 28.8 + sin(f0 * PI) * 2.2 * sd
				yaw = -PI * 0.5 if sd > 0.0 else PI * 0.5
			else:
				var f1: float = (prog - 0.65) / 0.35
				px = m_ctr.x + sd * lerpf(2.2, 0.6, f1)
				pz = m_ctr.z + lerpf(28.8, 21.0, f1)
				yaw = PI
			swing = sin(t * 7.2 + ph) * 0.46
			py = 0.40 + absf(sin(t * 7.2 + ph)) * 0.12
		var rot_y: Basis = Basis(Vector3.UP, yaw)
		var base_p: Vector3 = Vector3(px, py, pz)
		var leg_l_r: Basis = rot_y * Basis(Vector3.RIGHT, swing)
		var leg_r_r: Basis = rot_y * Basis(Vector3.RIGHT, -swing)
		_launch_ped_leg_l_mm.set_instance_transform(lpi, Transform3D(leg_l_r * sc_leg, base_p + rot_y * Vector3(-0.19, 1.08, 0.0) + leg_l_r * Vector3(0.0, -0.52, 0.0)))
		_launch_ped_leg_r_mm.set_instance_transform(lpi, Transform3D(leg_r_r * sc_leg, base_p + rot_y * Vector3(0.19, 1.08, 0.0) + leg_r_r * Vector3(0.0, -0.52, 0.0)))
		_launch_ped_body_mm.set_instance_transform(lpi, Transform3D(rot_y * sc_body, base_p + rot_y * Vector3(0.0, 1.60, 0.0)))
		var arm_l_r: Basis = (rot_y * Basis(Vector3.RIGHT, -2.35 + sin(t * 8.4 + ph) * 0.35)) if is_cheer else (rot_y * Basis(Vector3.RIGHT, -swing * 0.78))
		var arm_r_r: Basis = (rot_y * Basis(Vector3.RIGHT, -2.35 - sin(t * 8.4 + ph) * 0.35)) if is_cheer else (rot_y * Basis(Vector3.RIGHT, swing * 0.78))
		_launch_ped_arm_l_mm.set_instance_transform(lpi, Transform3D(arm_l_r * sc_arm, base_p + rot_y * Vector3(-0.49, 2.02, 0.0) + arm_l_r * Vector3(0.0, -0.40, 0.0)))
		_launch_ped_arm_r_mm.set_instance_transform(lpi, Transform3D(arm_r_r * sc_arm, base_p + rot_y * Vector3(0.49, 2.02, 0.0) + arm_r_r * Vector3(0.0, -0.40, 0.0)))
		_launch_ped_head_mm.set_instance_transform(lpi, Transform3D(rot_y * sc_head, base_p + rot_y * Vector3(0.0, 2.44, 0.0)))
		_launch_ped_hair_mm.set_instance_transform(lpi, Transform3D(rot_y * sc_hair, base_p + rot_y * Vector3(0.0, 2.58, -0.05)))


func _write_resident_pose(slot: int, base_p: Vector3, yaw: float, swing: float, bob: float, pose_mode: int, has_prop: bool) -> void:
	# pose_mode: 0=步行, 1=候车亭/长椅落座, 2=单车骑行
	var rot_y: Basis = Basis(Vector3.UP, yaw)
	var sc_body: Basis = Basis.from_scale(Vector3(0.76, 1.04, 0.42))
	var sc_head: Basis = Basis.from_scale(Vector3(0.58, 0.64, 0.56))
	var sc_hair: Basis = Basis.from_scale(Vector3(0.64, 0.48, 0.62))
	var sc_leg: Basis = Basis.from_scale(Vector3(0.26, 1.08, 0.28))
	var sc_arm: Basis = Basis.from_scale(Vector3(0.21, 0.90, 0.22))
	var zero_xf: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)

	if pose_mode == 1:
		# 落座姿态（端坐木椅 + 小腿自然垂直着地 + 轻微左右转头张望，消除斜直僵硬长腿）
		_ped_shadow_mm.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3(0.95, 0.04, 0.95)), Vector3(base_p.x, base_p.y + 0.03, base_p.z)))
		var sc_shin: Basis = Basis.from_scale(Vector3(0.24, 0.72, 0.26))
		_ped_leg_l_mm.set_instance_transform(slot, Transform3D(rot_y * sc_shin, base_p + rot_y * Vector3(-0.19, 0.42, 0.34)))
		_ped_leg_r_mm.set_instance_transform(slot, Transform3D(rot_y * sc_shin, base_p + rot_y * Vector3(0.19, 0.42, 0.34)))
		_ped_body_mm.set_instance_transform(slot, Transform3D(rot_y * sc_body, base_p + rot_y * Vector3(0.0, 1.12, 0.04)))
		var arm_s: Basis = rot_y * Basis(Vector3.RIGHT, -0.42)
		_ped_arm_l_mm.set_instance_transform(slot, Transform3D(arm_s * sc_arm, base_p + rot_y * Vector3(-0.48, 1.50, 0.06) + arm_s * Vector3(0.0, -0.36, 0.0)))
		_ped_arm_r_mm.set_instance_transform(slot, Transform3D(arm_s * sc_arm, base_p + rot_y * Vector3(0.48, 1.50, 0.06) + arm_s * Vector3(0.0, -0.36, 0.0)))
		var head_rot: Basis = rot_y * Basis(Vector3.UP, swing * 0.24)
		_ped_head_mm.set_instance_transform(slot, Transform3D(head_rot * sc_head, base_p + rot_y * Vector3(0.0, 1.94, 0.06)))
		_ped_hair_mm.set_instance_transform(slot, Transform3D(head_rot * sc_hair, base_p + rot_y * Vector3(0.0, 2.08, 0.01)))
		_ped_prop_mm.set_instance_transform(slot, zero_xf)
		return

	if pose_mode == 2:
		# 骑行姿态（躯干前倾 + 双臂前伸握把 + 双腿交替踩踏）
		_ped_shadow_mm.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3(0.92, 0.04, 2.25)), Vector3(base_p.x, base_p.y + 0.04, base_p.z)))
		var leg_cl: Basis = rot_y * Basis(Vector3.RIGHT, -0.42 + swing * 0.48)
		var leg_cr: Basis = rot_y * Basis(Vector3.RIGHT, -0.42 - swing * 0.48)
		_ped_leg_l_mm.set_instance_transform(slot, Transform3D(leg_cl * sc_leg, base_p + rot_y * Vector3(-0.20, 1.18, -0.14) + leg_cl * Vector3(0.0, -0.48, 0.0)))
		_ped_leg_r_mm.set_instance_transform(slot, Transform3D(leg_cr * sc_leg, base_p + rot_y * Vector3(0.20, 1.18, -0.14) + leg_cr * Vector3(0.0, -0.48, 0.0)))
		var torso_c: Basis = rot_y * Basis(Vector3.RIGHT, 0.26)
		_ped_body_mm.set_instance_transform(slot, Transform3D(torso_c * sc_body, base_p + rot_y * Vector3(0.0, 1.66 + bob, -0.02)))
		var arm_c: Basis = rot_y * Basis(Vector3.RIGHT, -0.96)
		_ped_arm_l_mm.set_instance_transform(slot, Transform3D(arm_c * sc_arm, base_p + rot_y * Vector3(-0.44, 2.00 + bob, 0.12) + arm_c * Vector3(0.0, -0.42, 0.0)))
		_ped_arm_r_mm.set_instance_transform(slot, Transform3D(arm_c * sc_arm, base_p + rot_y * Vector3(0.44, 2.00 + bob, 0.12) + arm_c * Vector3(0.0, -0.42, 0.0)))
		_ped_head_mm.set_instance_transform(slot, Transform3D(rot_y * sc_head, base_p + rot_y * Vector3(0.0, 2.44 + bob, 0.18)))
		_ped_hair_mm.set_instance_transform(slot, Transform3D(rot_y * sc_hair, base_p + rot_y * Vector3(0.0, 2.58 + bob, 0.13)))
		_ped_prop_mm.set_instance_transform(slot, zero_xf)
		return

	# 默认步行姿态（接触投影 + 异相摆腿 + 反向摆臂 + 选配公文包）
	_ped_shadow_mm.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3(1.06, 0.04, 1.06)), Vector3(base_p.x, base_p.y + 0.03, base_p.z)))
	var leg_l: Basis = rot_y * Basis(Vector3.RIGHT, swing)
	var leg_r: Basis = rot_y * Basis(Vector3.RIGHT, -swing)
	_ped_leg_l_mm.set_instance_transform(slot, Transform3D(leg_l * sc_leg, base_p + rot_y * Vector3(-0.19, 1.10, 0.0) + leg_l * Vector3(0.0, -0.52, 0.0)))
	_ped_leg_r_mm.set_instance_transform(slot, Transform3D(leg_r * sc_leg, base_p + rot_y * Vector3(0.19, 1.10, 0.0) + leg_r * Vector3(0.0, -0.52, 0.0)))
	_ped_body_mm.set_instance_transform(slot, Transform3D(rot_y * sc_body, base_p + rot_y * Vector3(0.0, 1.62 + bob, 0.0)))
	var arm_l: Basis = rot_y * Basis(Vector3.RIGHT, -swing * 0.78)
	var arm_r: Basis = rot_y * Basis(Vector3.RIGHT, 0.08 if has_prop else (swing * 0.78))
	_ped_arm_l_mm.set_instance_transform(slot, Transform3D(arm_l * sc_arm, base_p + rot_y * Vector3(-0.49, 2.04 + bob, 0.0) + arm_l * Vector3(0.0, -0.40, 0.0)))
	_ped_arm_r_mm.set_instance_transform(slot, Transform3D(arm_r * sc_arm, base_p + rot_y * Vector3(0.49, 2.04 + bob, 0.0) + arm_r * Vector3(0.0, -0.40, 0.0)))
	_ped_head_mm.set_instance_transform(slot, Transform3D(rot_y * sc_head, base_p + rot_y * Vector3(0.0, 2.46 + bob, 0.0)))
	_ped_hair_mm.set_instance_transform(slot, Transform3D(rot_y * sc_hair, base_p + rot_y * Vector3(0.0, 2.60 + bob, -0.05)))
	if has_prop:
		_ped_prop_mm.set_instance_transform(slot, Transform3D(rot_y * Basis.from_scale(Vector3(0.14, 0.44, 0.56)), base_p + rot_y * Vector3(0.56, 1.06 + bob, 0.06)))
	else:
		_ped_prop_mm.set_instance_transform(slot, zero_xf)


func _step_pedestrians(delta: float) -> void:
	if _ped_body_mm == null:
		return
	# 1. 48 位沿河亲水步道多部件居民
	for p in _peds:
		var d: float = float(p["dir"])
		var z: float = float(p["z"]) + d * float(p["speed"]) * delta
		if z > 224.0:
			z = -224.0
		elif z < -224.0:
			z = 224.0
		p["z"] = z
		var ph: float = float(p["phase"])
		var wave: float = sin(_anim_t * 5.2 + ph)
		var bob: float = absf(wave) * 0.10
		p["y"] = 0.45 + bob
		var yaw: float = 0.0 if d > 0.0 else PI
		_write_resident_pose(int(p["idx"]), Vector3(float(p["x"]), 0.38, z), yaw, wave * 0.46, bob, 0, bool(p.get("prop", false)))

	# 2. 24 位主干道与跨河桥通勤行人
	for sp in _street_peds:
		var d_s: float = float(sp["dir"])
		var lim_s: float = float(sp["lim"])
		var t_s: float = float(sp["t"]) + d_s * float(sp["speed"]) * delta
		if t_s > lim_s:
			t_s = -lim_s
		elif t_s < -lim_s:
			t_s = lim_s
		sp["t"] = t_s
		var ph_s: float = float(sp["phase"])
		var w_s: float = sin(_anim_t * 5.4 + ph_s)
		var bob_s: float = absf(w_s) * 0.09
		var is_z_ax: bool = String(sp["axis"]) == "z"
		var pos_s: Vector3 = Vector3(float(sp["fixed"]), float(sp["base_y"]), t_s) if is_z_ax else Vector3(t_s, float(sp["base_y"]), float(sp["fixed"]))
		var yaw_s: float = (0.0 if d_s > 0.0 else PI) if is_z_ax else (PI * 0.5 if d_s > 0.0 else -PI * 0.5)
		_write_resident_pose(int(sp["slot"]), pos_s, yaw_s, w_s * 0.46, bob_s, 0, bool(sp.get("prop", false)))

	# 3. 12 位公交候车亭与沿河长椅落座居民
	for qp in _seated_peds:
		var look_w: float = sin(_anim_t * 0.75 + float(qp["phase"]))
		_write_resident_pose(int(qp["slot"]), Vector3(float(qp["x"]), float(qp["y"]), float(qp["z"])), float(qp["yaw"]), look_w, 0.0, 1, false)

	# 4. 12 位中关村单车骑行流（双轮 + 车架 + 车把 + 前倾踩踏骑手）
	var wheel_rot_z: Basis = Basis(Vector3.FORWARD, PI * 0.5)
	var sc_wheel: Basis = Basis.from_scale(Vector3(0.84, 0.13, 0.84))
	var sc_top_bar: Basis = Basis.from_scale(Vector3(0.10, 0.12, 1.38))
	var sc_seat_tube: Basis = Basis.from_scale(Vector3(0.10, 0.82, 0.10))
	var sc_handle: Basis = Basis.from_scale(Vector3(0.84, 0.09, 0.10))
	for cp in _cyclists:
		var d_c: float = float(cp["dir"])
		var z_c: float = float(cp["z"]) + d_c * float(cp["speed"]) * delta
		if z_c > 228.0:
			z_c = -228.0
		elif z_c < -228.0:
			z_c = 228.0
		cp["z"] = z_c
		var ph_c: float = float(cp["phase"])
		var pedal: float = sin(_anim_t * 8.6 + ph_c)
		var yaw_c: float = 0.0 if d_c > 0.0 else PI
		var base_c: Vector3 = Vector3(float(cp["x"]), 0.22, z_c)
		_write_resident_pose(int(cp["slot"]), base_c, yaw_c, pedal, absf(pedal) * 0.04, 2, false)
		var bi: int = int(cp["bike_idx"])
		var rot_c: Basis = Basis(Vector3.UP, yaw_c)
		var wh_b: Basis = rot_c * wheel_rot_z * sc_wheel
		_bike_wheel_mm.set_instance_transform(bi * 2, Transform3D(wh_b, base_c + rot_c * Vector3(0.0, 0.44, -0.74)))
		_bike_wheel_mm.set_instance_transform(bi * 2 + 1, Transform3D(wh_b, base_c + rot_c * Vector3(0.0, 0.44, 0.74)))
		_bike_frame_mm.set_instance_transform(bi * 2, Transform3D(rot_c * Basis(Vector3.RIGHT, -0.14) * sc_top_bar, base_c + rot_c * Vector3(0.0, 0.92, 0.02)))
		_bike_frame_mm.set_instance_transform(bi * 2 + 1, Transform3D(rot_c * sc_seat_tube, base_c + rot_c * Vector3(0.0, 0.78, -0.22)))
		_bike_bar_mm.set_instance_transform(bi, Transform3D(rot_c * sc_handle, base_c + rot_c * Vector3(0.0, 1.38, 0.58)))


func _step_fountain_and_airship(t: float, _night: float) -> void:
	for i in range(_fountain_jets.size()):
		var jet: MeshInstance3D = _fountain_jets[i]
		var pulse: float = 0.82 + 0.24 * sin(t * 2.8 + float(i) * 0.7)
		jet.scale.y = pulse
	if _airship != null:
		var ad_ship: bool = bool(_ad_summary.get("has_airship", false))
		var ang: float = t * 0.18 + (0.65 if ad_ship else 0.45)
		var rx: float = 76.0 if ad_ship else 80.0
		var rz: float = 95.0 if ad_ship else 96.0
		var alt_y: float = (66.0 + sin(t * 0.6) * 3.0) if ad_ship else (68.0 + sin(t * 0.6) * 3.0)
		var ax: float = cos(ang) * rx
		var az: float = sin(ang) * rz
		_airship.position = Vector3(ax, alt_y, az)
		_airship.rotation.y = atan2(-sin(ang) * rx, cos(ang) * rz)
		var sc_v: float = 1.38 if ad_ship else 1.15
		_airship.scale = Vector3(sc_v, sc_v, sc_v)
		if _airship_banner_node != null and _airship_banner_node.visible:
			_airship_banner_node.rotation.y = sin(t * 2.4) * 0.08
			_airship_banner_node.rotation.z = cos(t * 1.9) * 0.03
	if _ferris_rotor != null and is_instance_valid(_ferris_rotor):
		_ferris_rotor.rotation.y = t * 0.32
		_ferris_rotor.rotation.z = 0.28 + sin(t * 0.45) * 0.06
	# 1.7s 航空双闪红灯 + 缓慢轮转彩光喷泉（零每帧分配）
	if _mat_beacon_red != null:
		var cyc: float = fposmod(t, 1.7)
		var pulse_on: bool = (cyc < 0.11) or (cyc >= 0.22 and cyc < 0.33)
		_mat_beacon_red.emission_energy_multiplier = 2.85 if pulse_on else 0.18
	if _fountain_light != null and _last_night_val > 0.25:
		_fountain_light.light_color = Color.from_hsv(fposmod(t * 0.035, 1.0), 0.52, 1.0)


func _add_trim_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, cast_shadow: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _unit_box_mesh
	mi.scale = sz
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_trim_cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, cast_shadow: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _unit_cyl_mesh
	mi.scale = Vector3(radius * 2.0, height, radius * 2.0)
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_parapet_roof(parent: Node3D, w: float, d: float, top_y: float, pos_xz: Vector2, wall_mat: Material, deck_mat: Material, roof_kind: String = "service") -> void:
	# 停机坪 2000 年起才出现在写字楼顶
	if roof_kind == "helipad" and _era_year() < 2000:
		roof_kind = "service"
	# 外挑檐口挑板 + 凹陷屋顶防水层 + 四周 3D 女儿墙与压顶盖板（精修屋顶建筑细部）
	var pw: float = 0.88
	var ph: float = 1.25
	# 外挑屋顶檐口线脚
	_tbs(parent, Vector3(w + 1.05, 0.36, d + 1.05), Vector3(pos_xz.x, top_y - 0.14, pos_xz.y), wall_mat, false)
	# 凹陷屋顶板
	_tbs(parent, Vector3(w - pw * 1.4, 0.32, d - pw * 1.4), Vector3(pos_xz.x, top_y + 0.16, pos_xz.y), deck_mat, false)
	# 四周女儿墙 + 顶面浅色压顶条
	_tbs(parent, Vector3(w + 0.45, ph, pw), Vector3(pos_xz.x, top_y + ph * 0.5, pos_xz.y + d * 0.5 - pw * 0.35), wall_mat, true)
	_tbs(parent, Vector3(w + 0.45, ph, pw), Vector3(pos_xz.x, top_y + ph * 0.5, pos_xz.y - d * 0.5 + pw * 0.35), wall_mat, true)
	_tbs(parent, Vector3(pw, ph, maxf(1.0, d - pw * 1.2)), Vector3(pos_xz.x + w * 0.5 - pw * 0.35, top_y + ph * 0.5, pos_xz.y), wall_mat, true)
	_tbs(parent, Vector3(pw, ph, maxf(1.0, d - pw * 1.2)), Vector3(pos_xz.x - w * 0.5 + pw * 0.35, top_y + ph * 0.5, pos_xz.y), wall_mat, true)
	_tbs(parent, Vector3(w + 0.62, 0.18, pw + 0.18), Vector3(pos_xz.x, top_y + ph + 0.08, pos_xz.y + d * 0.5 - pw * 0.35), _mat_trim_light, false)
	_tbs(parent, Vector3(w + 0.62, 0.18, pw + 0.18), Vector3(pos_xz.x, top_y + ph + 0.08, pos_xz.y - d * 0.5 + pw * 0.35), _mat_trim_light, false)

	if roof_kind == "skylight":
		# 精准三角几何双坡人字采光玻璃天窗（所有青铜斜梁严格贴合坡面零悬空，配精致暗色分隔桁架与精细屋顶风机机组）
		var sw: float = w * 0.52
		var sd: float = d * 0.52
		var curb_top: float = top_y + 1.15
		_tbs(parent, Vector3(sw + 1.2, 1.05, sd + 1.2), Vector3(pos_xz.x, top_y + 0.65, pos_xz.y), wall_mat, true)
		_tbs(parent, Vector3(sw - 0.8, 0.45, sd - 0.8), Vector3(pos_xz.x, top_y + 0.98, pos_xz.y), _mat_lobby_glow, false)
		var run_x: float = sw * 0.5
		var slp_ang: float = 0.24
		var rise_y: float = run_x * tan(slp_ang)
		var slope_len: float = run_x / cos(slp_ang)
		var mid_y: float = curb_top + rise_y * 0.5
		for side_s in [-1.0, 1.0]:
			var mid_x: float = pos_xz.x + side_s * (run_x * 0.5)
			var rot_slp: Vector3 = Vector3(0.0, 0.0, -side_s * slp_ang)
			_tbs(parent, Vector3(slope_len, 0.18, sd), Vector3(mid_x, mid_y, pos_xz.y), _mat_skylight_glass, false, rot_slp)
			# 中腰纵向水平玻璃分格压条
			_tbs(parent, Vector3(0.22, 0.22, sd + 0.1), Vector3(mid_x, mid_y + 0.10, pos_xz.y), _mat_dark_iron, false, rot_slp)
			# 5 道严格贴合玻璃坡面的青铜人字斜梁（起止精准对齐檐口与屋脊，零穿帮）
			for rz_i in range(-2, 3):
				var rz_p: float = pos_xz.y + float(rz_i) * (sd * 0.24)
				_tbs(parent, Vector3(slope_len + 0.08, 0.22, 0.28), Vector3(mid_x, mid_y + 0.11, rz_p), _mat_trim_bronze, false, rot_slp)
		# 精准落位于人字屋脊顶点的青铜屋脊主梁
		_tbs(parent, Vector3(0.42, 0.36, sd + 0.4), Vector3(pos_xz.x, curb_top + rise_y + 0.08, pos_xz.y), _mat_trim_bronze, false)
		# 四角精细屋顶空调机组（带深色混凝土底座、顶部双圆形散热风扇格栅与侧面百叶）
		for hv_p in [
			Vector2(-w * 0.36, -d * 0.34), Vector2(w * 0.36, d * 0.34),
			Vector2(-w * 0.36, d * 0.32), Vector2(w * 0.36, -d * 0.32),
		]:
			var hx: float = pos_xz.x + hv_p.x
			var hz: float = pos_xz.y + hv_p.y
			_tbs(parent, Vector3(3.1, 0.24, 2.5), Vector3(hx, top_y + 0.34, hz), _mat_concrete, false)
			_tbs(parent, Vector3(2.7, 1.15, 2.1), Vector3(hx, top_y + 1.02, hz), _mat_metal_bright, true)
			_tbs(parent, Vector3(2.76, 0.48, 1.6), Vector3(hx, top_y + 1.02, hz), _mat_dark_iron, false)
			_cyl(parent, 0.56, 0.16, Vector3(hx - 0.58, top_y + 1.66, hz), _mat_dark_iron, false)
			_cyl(parent, 0.56, 0.16, Vector3(hx + 0.58, top_y + 1.66, hz), _mat_dark_iron, false)
	elif roof_kind == "service":
		# 精修设备屋顶：出屋面电梯/楼梯机房（带挑檐与深色铁门）+ 双不锈钢冷水机组（带顶部风扇格栅）+ 双圆柱屋顶水箱 + 百叶遮挡屏 + 支架倾斜光伏阵列
		var core_w: float = clampf(w * 0.28, 3.8, 8.6)
		var core_d: float = clampf(d * 0.28, 3.6, 7.8)
		var cx_core: float = pos_xz.x - w * 0.18
		var cz_core: float = pos_xz.y - d * 0.14
		_tbs(parent, Vector3(core_w, 2.8, core_d), Vector3(cx_core, top_y + 1.55, cz_core), _mat_trim_light, true)
		_tbs(parent, Vector3(core_w + 0.65, 0.36, core_d + 0.65), Vector3(cx_core, top_y + 3.05, cz_core), wall_mat, false)
		# 机房出入口金属门与顶部排风百叶
		_tbs(parent, Vector3(1.15, 1.95, 0.25), Vector3(cx_core, top_y + 1.15, cz_core + core_d * 0.5 + 0.08), _mat_dark_iron, false)
		# 双金属空调冷水机组 + 顶面深色风机圈
		for ci_u in range(2):
			var ux_c: float = pos_xz.x + w * 0.22
			var uz_c: float = pos_xz.y - d * 0.16 + float(ci_u) * 3.0
			_tbs(parent, Vector3(2.8, 1.35, 2.1), Vector3(ux_c, top_y + 0.88, uz_c), _mat_metal_bright, true)
			_cyl(parent, 0.62, 0.18, Vector3(ux_c - 0.55, top_y + 1.62, uz_c), _mat_dark_iron, false)
			_cyl(parent, 0.62, 0.18, Vector3(ux_c + 0.55, top_y + 1.62, uz_c), _mat_dark_iron, false)
		# 双圆柱形不锈钢屋顶水箱 + 钢支架
		if w >= 14.0:
			for wt_i in range(2):
				var wx_t: float = pos_xz.x - w * 0.24 + float(wt_i) * 2.7
				var wz_t: float = pos_xz.y + d * 0.22
				_cyl(parent, 1.05, 1.95, Vector3(wx_t, top_y + 1.42, wz_t), _mat_metal_bright, true)
				_cyl(parent, 1.12, 0.22, Vector3(wx_t, top_y + 0.42, wz_t), _mat_dark_iron, false)
		# 倾斜光伏电池板阵列（2008 年起普及）（带金属支撑架）+ 侧向木/金属遮挡百叶屏
		if w >= 16.0 and _era_year() >= 2008:
			var sol_w: float = clampf(w * 0.30, 4.8, 10.5)
			var sol_x: float = pos_xz.x + w * 0.12
			var sol_z: float = pos_xz.y + d * 0.22
			_tbs(parent, Vector3(sol_w * 0.82, 0.58, 0.28), Vector3(sol_x, top_y + 0.52, sol_z - 0.8), _mat_dark_iron, false)
			_tbs(parent, Vector3(sol_w, 0.20, 3.2), Vector3(sol_x, top_y + 1.08, sol_z), _mat_solar, false, Vector3(0.20, 0.0, 0.0))
			_tbs(parent, Vector3(sol_w + 0.2, 0.14, 0.18), Vector3(sol_x, top_y + 1.24, sol_z), _mat_metal_bright, false)
		# 设备区百叶遮挡格栅屏
		for sl_r in range(3):
			_tbs(parent, Vector3(0.24, 0.32, clampf(d * 0.38, 4.0, 8.0)), Vector3(pos_xz.x + w * 0.36, top_y + 0.72 + float(sl_r) * 0.56, pos_xz.y - d * 0.04), _mat_timber, false)
	elif roof_kind == "helipad":
		# 旗舰摩天大厦停机坪（参考 city-helipad.js：高台圆盘 + 16 段白金环线 + H 标 + 8 向放射刻度线 + 四角航空警示灯 + 红白三段风向袋杆 + 四层百叶设备屏）
		var pad_r: float = clampf(minf(w, d) * 0.34, 4.8, 7.8)
		_cyl(parent, pad_r, 0.68, Vector3(pos_xz.x, top_y + 0.56, pos_xz.y), _mat_helipad_deck, true)
		for seg in range(16):
			var ang: float = float(seg) * TAU / 16.0
			var rx: float = pos_xz.x + cos(ang) * (pad_r - 0.62)
			var rz: float = pos_xz.y + sin(ang) * (pad_r - 0.62)
			_tbs(parent, Vector3(0.42, 0.10, pad_r * 0.34), Vector3(rx, top_y + 0.94, rz), _mat_led_gold, false, Vector3(0.0, -ang, 0.0))
		# 8 向边缘定位刻度短线
		for tick in range(8):
			var ta: float = float(tick) * TAU / 8.0
			var tx: float = pos_xz.x + cos(ta) * (pad_r - 1.35)
			var tz: float = pos_xz.y + sin(ta) * (pad_r - 1.35)
			_tbs(parent, Vector3(0.85, 0.10, 0.28), Vector3(tx, top_y + 0.94, tz), _mat_road_mark, false, Vector3(0.0, -ta, 0.0))
		var h_len: float = pad_r * 0.86
		_tbs(parent, Vector3(0.68, 0.12, h_len), Vector3(pos_xz.x - pad_r * 0.28, top_y + 0.96, pos_xz.y), _mat_road_mark, false)
		_tbs(parent, Vector3(0.68, 0.12, h_len), Vector3(pos_xz.x + pad_r * 0.28, top_y + 0.96, pos_xz.y), _mat_road_mark, false)
		_tbs(parent, Vector3(pad_r * 0.56, 0.12, 0.68), Vector3(pos_xz.x, top_y + 0.96, pos_xz.y), _mat_road_mark, false)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_tbs(parent, Vector3(0.58, 0.48, 0.58), Vector3(pos_xz.x + sx * (w * 0.42), top_y + 1.45, pos_xz.y + sz * (d * 0.42)), _mat_beacon_red, false)
		# 红白三段停机坪风向袋立杆
		var ws_x: float = pos_xz.x + w * 0.36
		var ws_z: float = pos_xz.y + d * 0.34
		_cyl(parent, 0.18, 4.8, Vector3(ws_x, top_y + 2.6, ws_z), _mat_metal_bright, false)
		for wb in range(3):
			var w_mat: Material = _mat_rival_red if wb % 2 == 0 else _mat_sign_panel
			_cyl(parent, 0.44 - float(wb) * 0.08, 0.82, Vector3(ws_x + 0.55 + float(wb) * 0.78, top_y + 4.75, ws_z), w_mat, false, Vector3(0.0, 0.0, PI * 0.5))
		# 4 层金属设备百叶屏
		for sl in range(4):
			_tbs(parent, Vector3(w * 0.90, 0.36, 0.42), Vector3(pos_xz.x, top_y + 1.25 + float(sl) * 0.66, pos_xz.y - d * 0.5 + 0.52), _mat_trim_bronze, false)
	elif roof_kind == "garden":
		# 空中屋顶花园：翠绿草坪 + 石材绿篱花池 + 玻璃采光亭 + 木构凉棚格栅
		_tbs(parent, Vector3(w - 3.6, 0.22, d - 3.6), Vector3(pos_xz.x, top_y + 0.38, pos_xz.y), _mat_pitch_green, false)
		_add_terrace_planters(parent, w - 1.6, d - 1.6, top_y + 0.35, pos_xz, _mat_trim_light)
		_tbs(parent, Vector3(w * 0.34, 2.0, d * 0.32), Vector3(pos_xz.x, top_y + 1.2, pos_xz.y), _mat_skylight_glass, true)
		_tbs(parent, Vector3(w * 0.40, 0.28, d * 0.38), Vector3(pos_xz.x, top_y + 2.35, pos_xz.y), _mat_trim_bronze, false)
		for pg_i in range(-2, 3):
			_tbs(parent, Vector3(w * 0.42, 0.22, 0.24), Vector3(pos_xz.x, top_y + 2.65, pos_xz.y + float(pg_i) * (d * 0.08)), _mat_timber, false)


func _add_vertical_fins(parent: Node3D, w: float, h: float, d: float, ctr: Vector3, cols_x: int, cols_z: int, fin_w: float, proj: float, mat: Material) -> void:
	# 四面外挑 3D 竖向幕墙肋条/壁柱（赋予摩天大厦真实立体光影层次）
	var sx_step: float = (w - 2.6) / float(maxi(1, cols_x - 1))
	for i in range(cols_x):
		var ux: float = ctr.x - (w - 2.6) * 0.5 + float(i) * sx_step
		_tbs(parent, Vector3(fin_w, h, proj), Vector3(ux, ctr.y, ctr.z + d * 0.5 + proj * 0.45), mat, false)
		_tbs(parent, Vector3(fin_w, h, proj), Vector3(ux, ctr.y, ctr.z - d * 0.5 - proj * 0.45), mat, false)
	var sz_step: float = (d - 2.6) / float(maxi(1, cols_z - 1))
	for j in range(cols_z):
		var uz: float = ctr.z - (d - 2.6) * 0.5 + float(j) * sz_step
		_tbs(parent, Vector3(proj, h, fin_w), Vector3(ctr.x + w * 0.5 + proj * 0.45, ctr.y, uz), mat, false)
		_tbs(parent, Vector3(proj, h, fin_w), Vector3(ctr.x - w * 0.5 - proj * 0.45, ctr.y, uz), mat, false)


func _add_tower_lattice_wrap(parent: Node3D, w: float, h: float, d: float, ctr: Vector3, lat_mat: ShaderMaterial, offset_out: float = 0.40) -> void:
	# 四面超密织网金肋 / 冰蓝幕墙光幕贴片（略外挑于 3D 肋条外缘，夜间赋予整座塔楼丝滑细腻的建筑洗墙格栅光感）
	var q_fb: QuadMesh = QuadMesh.new()
	q_fb.size = Vector2(w + 0.35, h - 0.6)
	for sz in [-1.0, 1.0]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = q_fb
		mi.position = Vector3(ctr.x, ctr.y, ctr.z + sz * (d * 0.5 + offset_out))
		if sz < 0.0:
			mi.rotation.y = PI
		mi.material_override = lat_mat
		mi.set_meta("ghost_hide", true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
	var q_lr: QuadMesh = QuadMesh.new()
	q_lr.size = Vector2(d + 0.35, h - 0.6)
	for sx in [-1.0, 1.0]:
		var mi2: MeshInstance3D = MeshInstance3D.new()
		mi2.mesh = q_lr
		mi2.position = Vector3(ctr.x + sx * (w * 0.5 + offset_out), ctr.y, ctr.z)
		mi2.rotation.y = (PI * 0.5) if sx > 0.0 else (-PI * 0.5)
		mi2.material_override = lat_mat
		mi2.set_meta("ghost_hide", true)
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi2)


func _add_crown_office_windows(parent: Node3D, w: float, h: float, d: float, ctr: Vector3, seed_v: int) -> void:
	# 复刻参考图双子金塔最辨识度细节：塔顶最高 2 层稀疏暖奶油高亮办公方窗
	var y_top: float = ctr.y + h * 0.5
	var row_ys: Array[float] = [y_top - 2.6, y_top - 6.0]
	for ri in range(row_ys.size()):
		var wy: float = row_ys[ri]
		if wy < ctr.y - h * 0.35:
			continue
		for sz in [-1.0, 1.0]:
			var fz: float = ctr.z + sz * (d * 0.5 + 0.08)
			for ci in range(5):
				var h_v: int = absi((seed_v * 29 + ri * 17 + ci * 13 + (5 if sz > 0.0 else 2)) % 100)
				if h_v < 34:
					var wx: float = ctr.x + ((float(ci) + 0.5) / 5.0 - 0.5) * (w - 4.2)
					_tb(parent, Vector3(2.2, 2.0, 0.12), Vector3(wx, wy, fz), _bm_lit, Color("#FFD49C"))
		for sx in [-1.0, 1.0]:
			var fx: float = ctr.x + sx * (w * 0.5 + 0.08)
			for cj in range(5):
				var h_v2: int = absi((seed_v * 37 + ri * 19 + cj * 11 + (7 if sx > 0.0 else 3)) % 100)
				if h_v2 < 34:
					var wz: float = ctr.z + ((float(cj) + 0.5) / 5.0 - 0.5) * (d - 4.2)
					_tb(parent, Vector3(0.12, 2.0, 2.2), Vector3(fx, wy, wz), _bm_lit, Color("#FFD49C"))


func _add_horizontal_bands(parent: Node3D, w: float, h: float, d: float, ctr: Vector3, band_count: int, band_h: float, proj: float, mat: Material, inlay_mat: Material = null) -> void:
	var y_start: float = ctr.y - h * 0.5
	for bi in range(1, band_count + 1):
		var by: float = y_start + h * (float(bi) / float(band_count + 1))
		_tbs(parent, Vector3(w + proj * 2.0, band_h, d + proj * 2.0), Vector3(ctr.x, by, ctr.z), mat, false)
		if inlay_mat != null and bi % 2 == 0:
			_tbs(parent, Vector3(w + proj * 2.15, 0.24, d + proj * 2.15), Vector3(ctr.x, by - band_h * 0.65, ctr.z), inlay_mat, false)


func _add_shopfront_podium(parent: Node3D, w: float, d: float, base_y: float, seed_v: int, only_side_x: float = 0.0) -> void:
	# 参考千人小镇 city-frontage.js：三层纵深沿街商铺裙房（间壁石柱 + 石材踢脚 + 深凹透明橱窗 + 室内暖光柜台 + 带垂帘彩篷 + 暗底发光门头 + 人行道暖光斑）
	var bays: int = 4
	var span_z: float = d - 12.0
	var step_z: float = span_z / float(bays)
	var sides_x: Array[float] = [-1.0, 1.0]
	if not is_zero_approx(only_side_x):
		sides_x = [only_side_x]
	for sx in sides_x:
		var fx: float = sx * (w * 0.5 + 0.16)
		# 商铺连续挑檐眉板
		_tbs(parent, Vector3(1.15, 0.44, d - 6.0), Vector3(fx + sx * 0.35, base_y + 5.15, 0.0), _mat_trim_light, true)
		for bi in range(bays):
			var bz: float = -span_z * 0.5 + (float(bi) + 0.5) * step_z
			var aw_m: StandardMaterial3D = _mat_awning_mats[(seed_v + bi + (0 if sx < 0.0 else 2)) % maxi(1, _mat_awning_mats.size())]
			# 间壁立柱分隔 + 底部石材踢脚槛墙
			_tbs(parent, Vector3(0.68, 4.9, 0.62), Vector3(fx + sx * 0.18, base_y + 2.5, bz - step_z * 0.5), _mat_trim_light, true)
			_tbs(parent, Vector3(0.56, 0.72, step_z - 0.8), Vector3(fx + sx * 0.12, base_y + 0.36, bz), _mat_concrete, false)
			# 内凹暗框橱窗 + 暖光室内背墙 + 木质营业柜台
			_tbs(parent, Vector3(0.46, 3.05, step_z - 1.25), Vector3(fx, base_y + 2.25, bz), _mat_window_reveal, false)
			_tbs(parent, Vector3(0.32, 2.55, step_z - 1.65), Vector3(fx + sx * 0.12, base_y + 2.25, bz), _mat_lobby_glow, false)
			_tbs(parent, Vector3(0.38, 0.95, step_z - 2.3), Vector3(fx + sx * 0.16, base_y + 1.25, bz), _mat_timber, false)
			# 外挑彩色斜雨篷 + 垂帘下沿
			_tbs(parent, Vector3(1.75, 0.22, step_z - 1.0), Vector3(fx + sx * 0.86, base_y + 3.88, bz), aw_m, true, Vector3(0.0, 0.0, -sx * 0.22))
			_tbs(parent, Vector3(0.14, 0.42, step_z - 1.0), Vector3(fx + sx * 1.68, base_y + 3.52, bz), aw_m, false)
			# 暗底招牌门头灯箱（不刺眼的深色底 + 暖金发光字带）
			_tbs(parent, Vector3(0.36, 0.82, step_z - 1.5), Vector3(fx + sx * 0.24, base_y + 4.58, bz), _mat_dark_iron, false)
			_tbs(parent, Vector3(0.42, 0.22, step_z - 2.5), Vector3(fx + sx * 0.28, base_y + 4.58, bz), _mat_led_gold, false)
		# 末尾收口间壁柱
		_tbs(parent, Vector3(0.68, 4.9, 0.62), Vector3(fx + sx * 0.18, base_y + 2.5, span_z * 0.5), _mat_trim_light, true)
		# 商铺前夜间人行道暖光晕
		var sp_q: QuadMesh = QuadMesh.new()
		sp_q.size = Vector2(7.5, span_z * 0.88)
		var sp_mi: MeshInstance3D = MeshInstance3D.new()
		sp_mi.mesh = sp_q
		sp_mi.position = Vector3(fx + sx * 3.4, base_y + 0.08, 0.0)
		sp_mi.rotation.x = -PI * 0.5
		sp_mi.material_override = _mat_lamp_pool
		sp_mi.set_meta("ghost_hide", true)
		sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(sp_mi)


func _add_entrance_canopy(parent: Node3D, w: float, d: float, base_y: float, face_z_sign: float, canopy_mat: Material, trim_mat: Material) -> void:
	# 仪式感大厦主入口：三级宽石阶 + 深凹双高玻璃门厅 + 双侧石材门墩柱 + 多层悬挑雨棚与檐下暖光带 + 花钵绿植
	var cw: float = clampf(w * 0.38, 7.6, 16.0)
	var fz: float = face_z_sign * (d * 0.5)
	# 三级迎宾台阶
	for st_i in range(3):
		var st_d: float = 3.2 - float(st_i) * 0.75
		_tbs(parent, Vector3(cw + 1.8 - float(st_i) * 0.6, 0.24, st_d), Vector3(0.0, base_y + 0.12 + float(st_i) * 0.22, fz + face_z_sign * (st_d * 0.5 + 0.1)), _mat_trim_light, false)
	# 深凹暗框与双层高暖光玻璃门厅 + 双开玻璃推门竖梃、横梁与金属门把手（放大近看可见完整大堂入口细节）
	_tbs(parent, Vector3(cw * 0.92, 4.4, 0.92), Vector3(0.0, base_y + 2.35, fz + face_z_sign * 0.18), _mat_window_reveal, false)
	_tbs(parent, Vector3(cw * 0.82, 3.85, 0.78), Vector3(0.0, base_y + 2.42, fz + face_z_sign * 0.30), _mat_lobby_glow, false)
	_tbs(parent, Vector3(cw * 0.84, 0.20, 0.88), Vector3(0.0, base_y + 3.25, fz + face_z_sign * 0.36), _mat_dark_iron, false)
	for mx_e in [-cw * 0.22, 0.0, cw * 0.22]:
		_tbs(parent, Vector3(0.24, 3.95, 0.88), Vector3(mx_e, base_y + 2.42, fz + face_z_sign * 0.34), _mat_dark_iron, false)
	for hdl_s in [-0.36, 0.36]:
		_tbs(parent, Vector3(0.10, 0.82, 0.14), Vector3(hdl_s, base_y + 1.55, fz + face_z_sign * 0.82), _mat_trim_bronze, false)
	# 两侧厚重石材门墩柱 + 柱帽
	for sx in [-1.0, 1.0]:
		_tbs(parent, Vector3(1.15, 5.2, 1.25), Vector3(sx * (cw * 0.50), base_y + 2.6, fz + face_z_sign * 0.65), _mat_trim_light, true)
		_tbs(parent, Vector3(1.38, 0.35, 1.48), Vector3(sx * (cw * 0.50), base_y + 5.28, fz + face_z_sign * 0.65), trim_mat, false)
	# 外挑多层雨棚 + 檐下暖光灯带 + 4 根金属支承柱
	_tbs(parent, Vector3(cw + 1.8, 0.62, 4.2), Vector3(0.0, base_y + 4.55, fz + face_z_sign * 2.05), canopy_mat, true)
	_tbs(parent, Vector3(cw + 2.1, 0.24, 4.45), Vector3(0.0, base_y + 4.92, fz + face_z_sign * 2.05), trim_mat, false)
	_tbs(parent, Vector3(cw * 0.86, 0.18, 0.42), Vector3(0.0, base_y + 4.20, fz + face_z_sign * 3.45), _mat_led_gold, false)
	for sx in [-1.0, 1.0]:
		_cyl(parent, 0.34, 4.35, Vector3(sx * (cw * 0.44), base_y + 2.25, fz + face_z_sign * 3.55), trim_mat, true)
		_tbs(parent, Vector3(1.65, 0.82, 1.65), Vector3(sx * (cw * 0.62), base_y + 0.42, fz + face_z_sign * 2.1), _mat_trim_light, false)
		_tbs(parent, Vector3(1.32, 0.78, 1.32), Vector3(sx * (cw * 0.62), base_y + 1.12, fz + face_z_sign * 2.1), _mat_hedge, false)


func _add_terrace_planters(parent: Node3D, w: float, d: float, top_y: float, pos_xz: Vector2, planter_mat: Material) -> void:
	var bw: float = 1.25
	for s in [-1.0, 1.0]:
		_tbs(parent, Vector3(w - 2.4, 0.72, bw), Vector3(pos_xz.x, top_y + 0.36, pos_xz.y + s * (d * 0.5 - bw * 0.5)), planter_mat, false)
		_tbs(parent, Vector3(w - 2.9, 0.80, bw * 0.78), Vector3(pos_xz.x, top_y + 1.02, pos_xz.y + s * (d * 0.5 - bw * 0.5)), _mat_hedge, false)
		_tbs(parent, Vector3(bw, 0.72, d - 2.4), Vector3(pos_xz.x + s * (w * 0.5 - bw * 0.5), top_y + 0.36, pos_xz.y), planter_mat, false)
		_tbs(parent, Vector3(bw * 0.78, 0.80, d - 2.9), Vector3(pos_xz.x + s * (w * 0.5 - bw * 0.5), top_y + 1.02, pos_xz.y), _mat_hedge, false)


func _add_courtyard_wall(parent: Node3D, w: float, d: float, base_y: float) -> void:
	# 参考千人小镇 city-housing.js：精修院落围墙（石材墙裙 + 间距石垛柱与柱帽 + 双横杆深色铁艺栅栏 + 院内绿篱 + 南侧牌坊门柱与发光门匾）
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	for sx in [-1.0, 1.0]:
		_tbs(parent, Vector3(0.58, 0.82, d - 6.0), Vector3(sx * hw, base_y + 0.41, 0.0), _mat_trim_light, false)
		_tbs(parent, Vector3(0.18, 0.14, d - 6.2), Vector3(sx * hw, base_y + 1.28, 0.0), _mat_dark_iron, false)
		_tbs(parent, Vector3(0.18, 0.14, d - 6.2), Vector3(sx * hw, base_y + 2.02, 0.0), _mat_dark_iron, false)
		_tbs(parent, Vector3(0.78, 0.65, d - 8.5), Vector3(sx * (hw - 0.82), base_y + 0.45, 0.0), _mat_hedge, false)
		# 每隔 10 单位立石材垛柱与柱帽
		for pz in range(-int(hd) + 5, int(hd), 10):
			_tbs(parent, Vector3(0.88, 2.35, 0.88), Vector3(sx * hw, base_y + 1.18, float(pz)), _mat_trim_light, true)
			_tbs(parent, Vector3(1.06, 0.24, 1.06), Vector3(sx * hw, base_y + 2.44, float(pz)), _mat_roof_warm, false)
	for sz in [-1.0, 1.0]:
		for seg_x in [-hw * 0.58, hw * 0.58]:
			_tbs(parent, Vector3(w * 0.34, 0.82, 0.58), Vector3(seg_x, base_y + 0.41, sz * hd), _mat_trim_light, false)
			_tbs(parent, Vector3(w * 0.33, 0.14, 0.18), Vector3(seg_x, base_y + 1.28, sz * hd), _mat_dark_iron, false)
			_tbs(parent, Vector3(w * 0.33, 0.14, 0.18), Vector3(seg_x, base_y + 2.02, sz * hd), _mat_dark_iron, false)
		# 四角垛柱
		for cx_p in [-hw, hw]:
			_tbs(parent, Vector3(1.02, 2.55, 1.02), Vector3(cx_p, base_y + 1.28, sz * hd), _mat_trim_light, true)
			_tbs(parent, Vector3(1.22, 0.26, 1.22), Vector3(cx_p, base_y + 2.66, sz * hd), _mat_roof_warm, false)
	# 南侧主大门牌坊双柱 + 过梁 + 暖金发光社区匾额 + 门前花钵
	for gx in [-4.2, 4.2]:
		_tbs(parent, Vector3(1.10, 4.2, 1.10), Vector3(gx, base_y + 2.1, hd), _mat_trim_light, true)
		_tbs(parent, Vector3(1.36, 0.32, 1.36), Vector3(gx, base_y + 4.35, hd), _mat_roof_warm, false)
		_tbs(parent, Vector3(1.25, 0.65, 1.25), Vector3(gx * 1.48, base_y + 0.35, hd + 1.0), _mat_trim_light, false)
		_tbs(parent, Vector3(1.0, 0.65, 1.0), Vector3(gx * 1.48, base_y + 0.92, hd + 1.0), _mat_hedge, false)
	_tbs(parent, Vector3(10.0, 0.68, 1.75), Vector3(0.0, base_y + 4.72, hd), _mat_roof_warm, true)
	_tbs(parent, Vector3(5.8, 0.38, 0.36), Vector3(0.0, base_y + 4.35, hd + 0.78), _mat_led_gold, false)


func _add_3d_punched_windows(parent: Node3D, w: float, h: float, d: float, ctr: Vector3, cols_x: int, cols_z: int, seed_v: int, cool_bias: bool = false, faces: int = 15, band_n: int = -1) -> void:
	# 真实多平面 3D 凹凸窗洞阵列（统一由 _add_facade_windows 合批生成；按外墙横带数 band_n 对齐楼层，窗位均匀加密）
	var fx: int = maxi(cols_x, int(round((w - 2.6) / 3.6))) + 1
	var fz: int = maxi(cols_z, int(round((d - 2.6) / 3.6))) + 1
	var opts: Dictionary = {"fins_x": fx, "fins_z": fz, "faces": faces, "skip_bottom": 0.9, "skip_top": 1.0, "lit_pct": 46, "style": ("cool" if cool_bias else "plaster")}
	if band_n >= 0:
		opts["fl_h"] = h / float(band_n + 1)
		opts["skip_bottom"] = 0.0
		opts["skip_top"] = 0.0
		opts["bands"] = false
	_add_facade_windows(parent, w, h, d, ctr, seed_v, opts)


func _add_stair_core_and_entry(parent: Node3D, w: float, h: float, d: float, ctr: Vector3, face_z_sign: float, ground_y: float) -> void:
	# 参考千人小镇 city-housing.js：外凸通高竖向楼梯间玻璃采光塔 + 三级台阶单元门厅 + 木构/石材门棚 + 暖光门灯
	var fz: float = ctr.z + face_z_sign * (d * 0.5)
	var stair_x: float = ctr.x - w * 0.24
	# 外凸楼梯间竖筒 + 通高竖向玻璃条 + 层间横框
	_tbs(parent, Vector3(2.9, h + 0.6, 0.72), Vector3(stair_x, ctr.y + 0.2, fz + face_z_sign * 0.32), _mat_trim_light, true)
	# 楼梯间采光窗按层分段（不再是通高白亮灯条）：夜间暖光约为普通亮窗 60%
	var bars: int = clampi(int(h / 4.0), 2, 5)
	var seg_h: float = h / float(bars)
	for si in range(bars):
		var sy: float = (ctr.y - h * 0.5) + (float(si) + 0.5) * seg_h + 0.3
		if sy + seg_h * 0.3 > ctr.y + h * 0.5 - 0.6:
			continue
		var st_lit: bool = absi(int(stair_x * 7.0) + si * 13 + int(h)) % 4 != 0
		if st_lit:
			_tb(parent, Vector3(1.45, seg_h - 1.1, 0.24), Vector3(stair_x, sy, fz + face_z_sign * 0.66), _bm_lit, Color(0.62, 0.48, 0.30, 1.0))
		else:
			_tb(parent, Vector3(1.45, seg_h - 1.1, 0.24), Vector3(stair_x, sy, fz + face_z_sign * 0.66), _bm_glass, Color(0.92, 0.92, 0.94, 1.0))
	for bi in range(1, bars):
		var by: float = (ctr.y - h * 0.5) + h * (float(bi) / float(bars))
		_tbs(parent, Vector3(1.65, 0.24, 0.36), Vector3(stair_x, by, fz + face_z_sign * 0.70), _mat_dark_iron, false)
	# 单元主入口（位于楼梯间旁 +0.16w）
	var ent_x: float = ctr.x + w * 0.14
	for st_i in range(3):
		var sd: float = 2.1 - float(st_i) * 0.52
		_tbs(parent, Vector3(5.6 - float(st_i) * 0.4, 0.22, sd), Vector3(ent_x, ground_y + 0.12 + float(st_i) * 0.20, fz + face_z_sign * (sd * 0.5 + 0.05)), _mat_trim_light, false)
	_tbs(parent, Vector3(4.6, 3.1, 0.55), Vector3(ent_x, ground_y + 2.1, fz + face_z_sign * 0.16), _mat_window_reveal, false)
	_tbs(parent, Vector3(3.8, 2.7, 0.48), Vector3(ent_x, ground_y + 2.05, fz + face_z_sign * 0.28), _mat_lobby_glow, false)
	_tbs(parent, Vector3(5.8, 0.42, 2.2), Vector3(ent_x, ground_y + 3.92, fz + face_z_sign * 1.05), _mat_roof_warm, true)
	# 单元门顶暖光壁灯 + 两侧绿化小花槽
	_tbs(parent, Vector3(1.2, 0.24, 0.28), Vector3(ent_x, ground_y + 3.55, fz + face_z_sign * 0.55), _mat_string_bulb, false)
	for sx in [-1.0, 1.0]:
		_tbs(parent, Vector3(1.1, 0.58, 1.1), Vector3(ent_x + sx * 2.9, ground_y + 0.32, fz + face_z_sign * 0.95), _mat_trim_light, false)
		_tbs(parent, Vector3(0.86, 0.52, 0.86), Vector3(ent_x + sx * 2.9, ground_y + 0.84, fz + face_z_sign * 0.95), _mat_hedge, false)


func _add_apartment_balconies(parent: Node3D, w: float, h: float, d: float, ctr: Vector3, face_z_sign: float, seed_v: int = 11) -> void:
	# 参考千人小镇 city-housing.js：棋盘式交错 3D 凹凸生活阳台（双侧隐私翼墙 + 玻璃/暖墙交替护栏 + 金属扶手 + 室内亮灯推拉门 + 空调外机 + 阳台花盆）+ 交替 3D 凹凸窗
	var fz: float = ctr.z + face_z_sign * (d * 0.5)
	var cols: int = clampi(int(round((w - 5.4) / 6.2)), 2, 6)
	var floors_b: int = clampi(int((h - 5.3) / 3.85) + 1, 2, 8)
	var y_base: float = ctr.y - h * 0.5 + 3.4
	var span_x: float = w - 5.4
	for fi in range(floors_b):
		var by: float = y_base + float(fi) * 3.85
		if by > ctr.y + h * 0.5 - 1.9:
			break
		for ci in range(cols):
			var frac: float = (float(ci) + 0.5) / float(cols) - 0.5
			var bx: float = ctr.x + frac * span_x
			var h_val: int = absi((seed_v * 37 + fi * 23 + ci * 17) % 100)
			var is_lit: bool = (h_val < 27)
			var door_mat: Material = _mat_win_lit_warm if is_lit else _mat_window_glass_tint
			if (ci + fi) % 2 == 0:
				# 棋盘格 3D 立体生活阳台
				var bw: float = clampf(span_x / float(cols) * 0.62, 3.6, 5.2)
				# 室内推拉门凹槽 + 门玻
				_tb(parent, Vector3(bw - 0.6, 2.55, 0.45), Vector3(bx, by + 1.38, fz + face_z_sign * 0.08), _mat_window_reveal)
				_tb(parent, Vector3(bw - 0.9, 2.30, 0.35), Vector3(bx, by + 1.35, fz + face_z_sign * 0.18), door_mat)
				# 挑出阳台楼板 + 左右隐私翼墙
				_tb(parent, Vector3(bw + 0.35, 0.26, 1.65), Vector3(bx, by, fz + face_z_sign * 0.80), _mat_trim_light, Color.WHITE, true)
				for s_pk in [-1.0, 1.0]:
					_tb(parent, Vector3(0.24, 1.25, 1.48), Vector3(bx + s_pk * (bw * 0.5 + 0.04), by + 0.68, fz + face_z_sign * 0.76), _mat_trim_light)
				# 交替护栏：2/3 深色玻璃栏板 + 1/3 暖赭实体挡板 + 顶面金属细扶手
				var rail_mat: Material = _mat_roof_warm if ((fi + ci) % 3 == 0) else _mat_window_glass_tint
				_tb(parent, Vector3(bw, 0.96, 0.16), Vector3(bx, by + 0.56, fz + face_z_sign * 1.54), rail_mat)
				_tb(parent, Vector3(bw + 0.25, 0.12, 0.24), Vector3(bx, by + 1.10, fz + face_z_sign * 1.54), _mat_dark_iron)
				# 侧面空调外机（带深色风扇格栅）+ 偶发阳台角花盆
				_tb(parent, Vector3(0.84, 0.64, 0.52), Vector3(bx + bw * 0.5 + 0.56, by + 0.82, fz + face_z_sign * 0.32), _mat_metal_bright)
				_tb(parent, Vector3(0.50, 0.50, 0.06), Vector3(bx + bw * 0.5 + 0.56, by + 0.82, fz + face_z_sign * 0.59), _mat_dark_iron)
				if (fi + ci + seed_v) % 3 == 0:
					_tb(parent, Vector3(0.92, 0.48, 0.55), Vector3(bx - bw * 0.30, by + 0.36, fz + face_z_sign * 1.05), _mat_hedge)
			else:
				# 交错 3D 凹凸双扇窗洞（窗套 + 突出窗台 + 中央竖梃 + 夜景暖光）
				_tb(parent, Vector3(3.15, 2.30, 0.24), Vector3(bx, by + 1.32, fz + face_z_sign * 0.08), _mat_trim_light)
				_tb(parent, Vector3(2.92, 2.08, 0.20), Vector3(bx, by + 1.32, fz + face_z_sign * 0.12), _mat_window_reveal)
				_tb(parent, Vector3(2.80, 1.98, 0.22), Vector3(bx, by + 1.32, fz + face_z_sign * 0.16), door_mat)
				_tb(parent, Vector3(3.35, 0.18, 0.48), Vector3(bx, by + 0.24, fz + face_z_sign * 0.22), _mat_trim_light)
				_tb(parent, Vector3(0.14, 2.02, 0.28), Vector3(bx, by + 1.32, fz + face_z_sign * 0.22), _mat_dark_iron)


# ==============================================================================
# 细部合批 + 真 3D 立面 + 接触暗影
# 技术思路参考「千人小镇 · Thousand Town」（仪绘士 YiHuiShiBY，https://github.com/YiHuiShiBY/thousand-town，CC BY 4.0）：
# InstancedMesh 合批、逐层外凸窗套/暗窗洞/玻璃/窗台、实例色差、多簇扰动树冠。本项目以 GDScript 重新实现，未复制原代码。
# ==============================================================================
func _era_year() -> int:
	return state.year if state != null else 2026


func _sync_airship_ad_visuals() -> void:
	if _airship == null:
		return
	var ad_airship: bool = bool(_ad_summary.get("has_airship", false))
	var sky_txt: String = ""
	var hull_txt: String = "中关村科技城"
	var banner_txt: String = ""
	if ad_airship and state != null:
		var co_t: int = int(_ad_summary.get("company_ad_tier", 0))
		var co_lbl: String = state.company_name.left(7)
		var slogan: String = String(_ad_summary.get("company_ad_slogan", "")).strip_edges()
		var co_short: String = String(_ad_summary.get("company_ad_short", "品牌飞艇"))
		var co_pct: int = int(_ad_summary.get("company_ad_sales_pct", 0))
		var feat_nm: String = String(_ad_summary.get("featured_name", ""))
		var feat_lbl: String = String(_ad_summary.get("featured_tier_label", ""))
		var feat_pct: int = int(_ad_summary.get("featured_boost_pct", 0))
		if co_t > 0:
			var main_line: String = ("%s · %s" % [co_lbl, slogan]) if not slogan.is_empty() else ("%s 品牌巡航" % co_lbl)
			sky_txt = "【%s】%s +%d%%" % [main_line, co_short, co_pct]
			hull_txt = slogan.left(7) if not slogan.is_empty() else co_lbl.left(6)
			banner_txt = main_line.left(14)
		elif not feat_nm.is_empty():
			var snm: String = feat_nm.left(9) + ("…" if feat_nm.length() > 9 else "")
			sky_txt = "【热销广告】%s · %s+%d%%" % [snm, feat_lbl, feat_pct]
			hull_txt = feat_nm.left(6)
			banner_txt = "%s · %s" % [co_lbl.left(5), feat_nm.left(7)]
		else:
			sky_txt = "【%s 展销热卖】全线客流 +14%%" % co_lbl
			hull_txt = co_lbl.left(6)
			banner_txt = "%s 展销热卖" % co_lbl
	_airship_ad_text = sky_txt
	if _airship_hull_lbl_l != null:
		_airship_hull_lbl_l.text = hull_txt
	if _airship_hull_lbl_r != null:
		_airship_hull_lbl_r.text = hull_txt
	if _airship_banner_lbl_l != null:
		_airship_banner_lbl_l.text = banner_txt
	if _airship_banner_lbl_r != null:
		_airship_banner_lbl_r.text = banner_txt
	if _airship_banner_node != null:
		_airship_banner_node.visible = ad_airship
	if _airship_sky_lbl != null:
		_airship_sky_lbl.text = sky_txt
		_airship_sky_lbl.visible = ad_airship and not sky_txt.is_empty()


func _apply_atmosphere_era() -> void:
	# 城市巡航飞艇全年代常驻中关村天际线（未投放时为银金招商飞艇，开启 3 档品牌飞艇/2 档单品广告/展销会时展开红金拖尾横幅与空中标语）
	if _airship != null:
		if not _airship.visible:
			_airship.visible = true
		_sync_airship_ad_visuals()


func _make_poster_material() -> StandardMaterial3D:
	# 2003 年前的手绘电脑广告牌（红色眉头 + 蓝色电脑插画块 + 抽象文案条，无乱码文字）
	if _mat_poster != null:
		return _mat_poster
	var img: Image = Image.create(512, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color("#E9DFC8"))
	img.fill_rect(Rect2i(0, 0, 512, 54), Color("#B8322A"))
	for i in range(6):
		img.fill_rect(Rect2i(30 + i * 78, 20, 48, 14), Color("#F3E6C8"))
	img.fill_rect(Rect2i(24, 76, 210, 150), Color("#2F5D8A"))
	img.fill_rect(Rect2i(44, 94, 170, 98), Color("#C9DDEB"))
	img.fill_rect(Rect2i(56, 106, 146, 74), Color("#7FA6C6"))
	img.fill_rect(Rect2i(96, 196, 66, 14), Color("#24425F"))
	for i in range(5):
		img.fill_rect(Rect2i(262, 84 + i * 28, 220 - i * 22, 14), Color("#3A3530"))
	img.fill_rect(Rect2i(262, 226, 140, 18), Color("#B8322A"))
	img.fill_rect(Rect2i(0, 248, 512, 8), Color("#8E7C62"))
	var tex: ImageTexture = _create_hd_texture(img, true)
	_mat_poster = StandardMaterial3D.new()
	_mat_poster.albedo_texture = tex
	_mat_poster.roughness = 0.82
	_mat_poster.emission_enabled = true
	_mat_poster.emission_texture = tex
	_mat_poster.emission = Color.WHITE
	_mat_poster.emission_energy_multiplier = 0.32 * smoothstep(0.24, 0.80, maxf(0.0, _last_night_val))
	_mat_poster.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _mat_poster


func _batch_begin(scope: Node3D, target: Node3D = null) -> void:
	_batch.clear()
	_batch_scope = scope
	_batch_target = target if target != null else scope
	_batch_ghost = false
	_batch_active = true


func _batch_end() -> void:
	_batch_flush()
	_batch_active = false
	_batch_scope = null
	_batch_target = null
	_batch_ghost = false


func _batch_add(parent: Node3D, mesh: Mesh, mat: Material, xf: Transform3D, col: Color = Color.WHITE, shadow: bool = false) -> bool:
	# 跨全城街区按「网格 × 最终材质 × 阴影」全局合批，重建结束一次性生成 MultiMeshInstance3D（大幅压低 Draw Call）
	if not _batch_active or parent == null or _batch_scope == null or _batch_target == null:
		return false
	var t: Transform3D = Transform3D.IDENTITY
	var n: Node = parent
	while n != null and n != _batch_scope:
		if n.has_meta("no_batch"):
			return false
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	if n != _batch_scope:
		return false
	if _batch_ghost and (mat == _ao_mat or mat == _ao_soft_mat):
		return true
	var eff_mat: Material = _mat_ghost_clay if _batch_ghost else mat
	var eff_shadow: bool = shadow and not _batch_ghost
	var key: String = "%d|%d|%d" % [mesh.get_instance_id(), eff_mat.get_instance_id(), 1 if eff_shadow else 0]
	var b: Dictionary = _batch.get(key, {})
	if b.is_empty():
		b = {"mesh": mesh, "mat": eff_mat, "shadow": eff_shadow, "xf": [], "col": []}
		_batch[key] = b
	(b["xf"] as Array).append(t * xf)
	(b["col"] as Array).append(Color.WHITE if _batch_ghost else col)
	return true


func _batch_flush() -> void:
	if _batch_target == null or not is_instance_valid(_batch_target):
		_batch.clear()
		return
	# 仅将极少量（<=32）非投射同材质实例并入投射阴影批次，避免把上万个免阴影细窗框塞进 4 级 4096 级联阴影
	for key in _batch.keys().duplicate():
		if not String(key).ends_with("|0"):
			continue
		var sh_key: String = String(key).substr(0, String(key).length() - 1) + "1"
		if _batch.has(sh_key):
			var src: Dictionary = _batch[key]
			if (src["xf"] as Array).size() > 32:
				continue
			var dst: Dictionary = _batch[sh_key]
			(dst["xf"] as Array).append_array(src["xf"] as Array)
			(dst["col"] as Array).append_array(src["col"] as Array)
			_batch.erase(key)
	for key in _batch.keys():
		var b: Dictionary = _batch[key]
		var xfs: Array = b["xf"]
		var cols: Array = b["col"]
		if xfs.is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = b["mesh"]
		mm.instance_count = xfs.size()
		for i in range(xfs.size()):
			mm.set_instance_transform(i, xfs[i])
			mm.set_instance_color(i, cols[i])
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = b["mat"] as Material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(b["shadow"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_batch_target.add_child(mmi)
	_batch.clear()


func _tb(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, col: Color = Color.WHITE, shadow: bool = false) -> void:
	# 合批版细部盒体（窗套/窗台/阳台/树池等海量小件）；合批未开启时退回独立节点
	if not _batch_add(parent, _unit_box_mesh, mat, Transform3D(Basis.from_scale(sz), pos), col, shadow):
		var _mi_tb: MeshInstance3D = _add_trim_box(parent, sz, pos, mat, shadow)


func _tbs(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, cast_shadow: bool = false, rot: Vector3 = Vector3.ZERO) -> void:
	# 与 _add_trim_box 同签名的合批版（支持可选欧拉旋转）；动画节点下自动退回独立节点
	var bs: Basis = Basis.from_scale(sz) if rot == Vector3.ZERO else (Basis.from_euler(rot) * Basis.from_scale(sz))
	if not _batch_add(parent, _unit_box_mesh, mat, Transform3D(bs, pos), Color.WHITE, cast_shadow):
		var mi_tbs: MeshInstance3D = _add_trim_box(parent, sz, pos, mat, cast_shadow)
		if rot != Vector3.ZERO:
			mi_tbs.rotation = rot


func _sph(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> void:
	if not _batch_add(parent, _unit_sphere_mesh, mat, Transform3D(Basis.from_scale(Vector3.ONE * radius * 2.0), pos), Color.WHITE, false):
		var _mi_s: MeshInstance3D = _add_sphere(parent, radius, pos, mat)


func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, cast_shadow: bool = false, rot: Vector3 = Vector3.ZERO) -> void:
	var sc: Vector3 = Vector3(radius * 2.0, height, radius * 2.0)
	var bs: Basis = Basis.from_scale(sc) if rot == Vector3.ZERO else (Basis.from_euler(rot) * Basis.from_scale(sc))
	if not _batch_add(parent, _unit_cyl_mesh, mat, Transform3D(bs, pos), Color.WHITE, cast_shadow):
		var mi_c: MeshInstance3D = _add_trim_cyl(parent, radius, height, pos, mat, cast_shadow)
		if rot != Vector3.ZERO:
			mi_c.rotation = rot


func _cylb(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> void:
	if not _batch_add(parent, _unit_cyl_mesh, mat, Transform3D(Basis.from_scale(Vector3(radius * 2.0, height, radius * 2.0)), pos), Color.WHITE, true):
		var _mi_cb: MeshInstance3D = _add_cylinder(parent, radius, height, pos, mat)


func _add_ground_ao(parent: Node3D, pos: Vector3, size: Vector2, soft: bool = false) -> void:
	# 乘法混合接触暗影片：墙根/树下由深到浅柔和渐隐（Compatibility 无 SSAO，用几何贴片补足落地感）
	var m: Material = _ao_soft_mat if soft else _ao_mat
	if m == null:
		return
	_batch_add(parent, _ao_plane, m, Transform3D(Basis.from_scale(Vector3(size.x, 1.0, size.y)), pos), Color.WHITE, false)


func _face_box(parent: Node3D, rot: Basis, face_c: Vector3, u: float, y: float, out: float, sz: Vector3, mat: Material, col: Color = Color.WHITE) -> void:
	var p: Vector3 = Vector3(face_c.x, y, face_c.z) + rot * Vector3(u, 0.0, out)
	var xf: Transform3D = Transform3D(rot * Basis.from_scale(sz), p)
	if not _batch_add(parent, _unit_box_mesh, mat, xf, col, false):
		var mi: MeshInstance3D = _add_trim_box(parent, Vector3.ONE, p, mat, false)
		mi.transform = xf


func _add_facade_windows(parent: Node3D, w: float, h: float, d: float, ctr: Vector3, seed_v: int, opts: Dictionary = {}) -> void:
	# 真 3D 分层外凸窗：浅色窗套 → 深色窗洞 → 带实例色差的玻璃（或夜景暖光窗）→ 外挑窗台 → 竖梃/横档，按楼层对齐、按竖肋分跨
	var style: String = String(opts.get("style", "stone"))
	var fl_target: float = float(opts.get("fl_h", 3.15))
	var skip_b: float = float(opts.get("skip_bottom", 0.5))
	var skip_t: float = float(opts.get("skip_top", 0.9))
	var faces: int = int(opts.get("faces", 15))
	var fins_x: int = int(opts.get("fins_x", 0))
	var fins_z: int = int(opts.get("fins_z", 0))
	var pitch: float = float(opts.get("pitch", 3.4))
	var lit_pct: int = int(opts.get("lit_pct", 44))
	var bands: bool = bool(opts.get("bands", true))
	var gap_z: float = float(opts.get("gap_z", 0.0))
	var gap_x: float = float(opts.get("gap_x", 0.0))
	var usable: float = h - skip_b - skip_t
	var n_fl: int = int(floor(usable / fl_target))
	if n_fl < 1:
		return
	var fl_h: float = usable / float(n_fl)
	var y_bot: float = ctr.y - h * 0.5 + skip_b
	var frame_m: Material = _mat_trim_light
	var band_m: Material = _mat_trim_light
	var wf: float = 0.56
	var hf: float = 0.60
	match style:
		"brick":
			band_m = _mat_trim_bronze
			wf = 0.62
			hf = 0.62
		"factory":
			frame_m = _mat_metal_bright
			band_m = _mat_metal_bright
			wf = 0.78
			hf = 0.56
		"warm":
			band_m = _mat_roof_warm
		"cool":
			frame_m = _mat_trim_light
			band_m = _mat_mint_glow
	var warm_cols: Array[Color] = [Color("#FFC98A"), Color("#FFB978"), Color("#FFD49C"), Color("#F7C186"), Color("#FFCF92"), Color("#FFC07E")]
	for fi in range(4):
		if (faces & (1 << fi)) == 0:
			continue
		var nrm: Vector3 = Vector3(0.0, 0.0, 1.0)
		var flen: float = w
		var half_n: float = d * 0.5
		var nfins: int = fins_x
		match fi:
			1:
				nrm = Vector3(0.0, 0.0, -1.0)
			2:
				nrm = Vector3(1.0, 0.0, 0.0)
				flen = d
				half_n = w * 0.5
				nfins = fins_z
			3:
				nrm = Vector3(-1.0, 0.0, 0.0)
				flen = d
				half_n = w * 0.5
				nfins = fins_z
		var rot: Basis = Basis(Vector3.UP, atan2(nrm.x, nrm.z))
		var face_c: Vector3 = ctr + nrm * half_n
		var centres: Array[float] = []
		var bay: float = pitch
		if nfins >= 2:
			var span: float = flen - 2.6
			bay = span / float(nfins - 1)
			for k in range(nfins - 1):
				centres.append(-span * 0.5 + (float(k) + 0.5) * bay)
		else:
			var n_bay: int = maxi(1, int(floor((flen - 1.6) / pitch)))
			bay = (flen - 1.6) / float(n_bay)
			for k in range(n_bay):
				centres.append(-(flen - 1.6) * 0.5 + (float(k) + 0.5) * bay)
		var ww: float = clampf(bay * wf, 0.9, 3.4)
		var wh: float = clampf(fl_h * hf, 0.9, 2.6)
		for f in range(n_fl):
			if bands and f > 0:
				_face_box(parent, rot, face_c, 0.0, y_bot + float(f) * fl_h, 0.06, Vector3(flen + 0.10, 0.20, 0.16), band_m)
			var wy: float = y_bot + (float(f) + 0.5) * fl_h + fl_h * 0.05
			for k in range(centres.size()):
				var u: float = centres[k]
				if gap_z > 0.0 and fi < 2 and absf(u) - (ww + 0.42) * 0.5 < gap_z:
					continue
				if gap_x > 0.0 and fi >= 2 and absf(u) - (ww + 0.42) * 0.5 < gap_x:
					continue
				var hv: int = absi(seed_v * 131 + fi * 977 + f * 71 + k * 37 + int(u * 13.0)) % 100
				# 夜景按「户」成组亮灯（每 2 跨一户，15% 单窗随机翻转），告别均匀撒点
				var hu: int = absi(seed_v * 197 + fi * 389 + f * 113 + (k / 2) * 59) % 100
				var lit_on: bool = (hu < lit_pct) != (hv < 15)
				var tint: float = 0.82 + float(hv % 9) * 0.03
				_face_box(parent, rot, face_c, u, wy, 0.05, Vector3(ww + 0.42, wh + 0.42, 0.10), frame_m)
				_face_box(parent, rot, face_c, u, wy, 0.11, Vector3(ww + 0.16, wh + 0.16, 0.10), _mat_window_reveal)
				if lit_on:
					var lc: Color = warm_cols[(hv + hu) % warm_cols.size()]
					var lb: float = 0.62 + float((hv * 7) % 7) * 0.08
					_face_box(parent, rot, face_c, u, wy, 0.16, Vector3(ww, wh, 0.08), _bm_lit, Color(lc.r * lb, lc.g * lb, lc.b * lb, 1.0))
				else:
					_face_box(parent, rot, face_c, u, wy, 0.16, Vector3(ww, wh, 0.08), _bm_glass, Color(tint, tint, tint * 1.02, 1.0))
				_face_box(parent, rot, face_c, u, wy - wh * 0.5 - 0.10, 0.15, Vector3(ww + 0.56, 0.16, 0.30), frame_m)
				if ww >= 1.7:
					_face_box(parent, rot, face_c, u, wy, 0.22, Vector3(0.09, wh, 0.06), _mat_dark_iron)
				if wh >= 1.6:
					_face_box(parent, rot, face_c, u, wy + wh * 0.20, 0.22, Vector3(ww, 0.08, 0.06), _mat_dark_iron)


func _make_canopy_mesh() -> ArrayMesh:
	# 二次细分正二十面体 + 正弦扰动顶点（多簇有机树冠，告别 7 段低模圆球）
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var verts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	for i in range(verts.size()):
		verts[i] = verts[i].normalized()
	var faces: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	for _sub in range(2):
		var cache: Dictionary = {}
		var nf: Array = []
		for fc in faces:
			var mids: Array[int] = []
			for e in [[fc[0], fc[1]], [fc[1], fc[2]], [fc[2], fc[0]]]:
				var a: int = mini(int(e[0]), int(e[1]))
				var b: int = maxi(int(e[0]), int(e[1]))
				var ek: int = a * 100000 + b
				if not cache.has(ek):
					verts.append(((verts[a] + verts[b]) * 0.5).normalized())
					cache[ek] = verts.size() - 1
				mids.append(int(cache[ek]))
			nf.append([fc[0], mids[0], mids[2]])
			nf.append([fc[1], mids[1], mids[0]])
			nf.append([fc[2], mids[2], mids[1]])
			nf.append([mids[0], mids[1], mids[2]])
		faces = nf
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in verts:
		var k: float = 1.0 + 0.10 * sin(11.0 * v.x + 6.0 * v.y) * cos(9.0 * v.z - 3.0 * v.y) + 0.055 * sin(18.0 * v.y + 7.0 * v.z)
		st.set_normal(v)
		st.add_vertex(v * 0.5 * k)
	for fc in faces:
		st.add_index(int(fc[0]))
		st.add_index(int(fc[2]))
		st.add_index(int(fc[1]))
	return st.commit()


func _make_contact_ao_material(spread: float, strength: float) -> ShaderMaterial:
	if _ao_shader == null:
		_ao_shader = Shader.new()
		_ao_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform float u_spread = 3.2;
uniform float u_strength = 0.42;
varying vec2 v_half;
void vertex() {
	v_half = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz)) * 0.5;
}
void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0 * v_half;
	vec2 inner = max(v_half - vec2(u_spread), vec2(0.0));
	vec2 q = p - inner;
	float dist = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
	float t = clamp(1.0 - dist / u_spread, 0.0, 1.0);
	// 标准透明混合替代乘法混合：结果 = 底色 × (1 - a)，兼容渲染器稳定可用
	ALBEDO = vec3(0.03, 0.035, 0.04);
	ALPHA = t * t * u_strength;
}
"""
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _ao_shader
	sm.set_shader_parameter("u_spread", spread)
	sm.set_shader_parameter("u_strength", strength)
	sm.render_priority = -1
	return sm


func _update_shadow_fit() -> void:
	# 按相机距离动态贴合 4 级阴影分层：沙盘近/中/远三段各占一张 2048 子图（原固定分层前两级落在空中被浪费）
	if _sun == null or not _sun.shadow_enabled:
		return
	var far_d: float = cam_dist + 340.0
	if absf(far_d - _shadow_fit_far) < 4.0:
		return
	_shadow_fit_far = far_d
	_sun.directional_shadow_max_distance = far_d
	var s1: float = clampf((cam_dist - 90.0) / far_d, 0.10, 0.62)
	var s2: float = clampf((cam_dist + 15.0) / far_d, s1 + 0.04, 0.80)
	var s3: float = clampf((cam_dist + 135.0) / far_d, s2 + 0.04, 0.92)
	if _sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS:
		_sun.directional_shadow_split_1 = s2
	else:
		_sun.directional_shadow_split_1 = s1
		_sun.directional_shadow_split_2 = s2
		_sun.directional_shadow_split_3 = s3


# ==============================================================================
# 基础 3D 几何体构建辅助函数
# ==============================================================================
func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var m: BoxMesh = BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	# 建筑体块墙根接触暗影（仅街区合批阶段、仅地面层；退台/裙房屋面不加，避免悬挑黑边）
	var bottom_y: float = pos.y - sz.y * 0.5
	if _batch_active and sz.y >= 3.0 and sz.x >= 5.0 and sz.z >= 5.0 and bottom_y > -0.5 and bottom_y < 2.3:
		_add_ground_ao(parent, Vector3(pos.x, bottom_y + 0.05, pos.z), Vector2(sz.x + 5.6, sz.z + 5.6))
	return mi


func _add_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _unit_cyl_mesh
	mi.scale = Vector3(radius * 2.0, height, radius * 2.0)
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _unit_sphere_mesh
	mi.scale = Vector3(radius * 2.0, radius * 2.0, radius * 2.0)
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _build_ferris_wheel(root_n: Node3D) -> void:
	# 中关村科创展示穹顶 & 旋转双星轨科技光环（2002+ 取代违和游乐场摩天轮，复用 _ferris_chaser_mat 零多余着色器）
	var dome_base: Node3D = Node3D.new()
	dome_base.position = Vector3(10.5, 1.0, -10.5)
	root_n.add_child(dome_base)
	# 双层圆形石阶展台 + 玻璃钢架科创穹顶馆
	_cyl(dome_base, 11.2, 0.85, Vector3(0.0, 0.42, 0.0), _mat_concrete, true)
	_cyl(dome_base, 9.6, 2.8, Vector3(0.0, 2.25, 0.0), _mat_skylight_glass, true)
	_cyl(dome_base, 10.1, 0.36, Vector3(0.0, 3.72, 0.0), _mat_metal_bright, false)
	_cyl(dome_base, 10.25, 0.18, Vector3(0.0, 3.98, 0.0), _mat_canal_rim, false)
	# 玻璃网格穹顶壳 + 8 道放射金属肋拱
	var dome_r: float = 8.4
	_sph(dome_base, dome_r, Vector3(0.0, 3.6, 0.0), _mat_skylight_glass)
	for ri in range(8):
		var ra: float = float(ri) * PI / 4.0
		_tbs(dome_base, Vector3(0.28, dome_r * 1.05, dome_r * 2.02), Vector3(0.0, 7.6, 0.0), _mat_metal_bright, false, Vector3(0.0, ra, 0.0))
	# 穹顶中央发光塔冠柱
	_cyl(dome_base, 0.55, 6.5, Vector3(0.0, 12.6, 0.0), _mat_metal_bright, false)
	_sph(dome_base, 1.05, Vector3(0.0, 16.0, 0.0), _mat_canal_rim)

	# 悬浮旋转双星轨科技光环（全部合批为 3 个 MultiMesh，复用 _ferris_chaser_mat 追逐流光）
	_ferris_rotor = Node3D.new()
	_ferris_rotor.set_meta("no_batch", true)
	_ferris_rotor.position = Vector3(0.0, 14.5, 0.0)
	dome_base.add_child(_ferris_rotor)
	var r_out: float = 11.4
	var r_in: float = 8.8
	var seg_out: float = TAU * r_out / 36.0 + 0.14
	var seg_in: float = TAU * r_in / 32.0 + 0.12
	var xfs_outer: Array[Transform3D] = []
	var xfs_steel: Array[Transform3D] = []
	var xfs_nodes: Array[Transform3D] = []
	var b_out_sc: Basis = Basis.from_scale(Vector3(seg_out, 0.30, 0.36))
	var b_in_sc: Basis = Basis.from_scale(Vector3(seg_in, 0.22, 0.26))
	var b_node_sc: Basis = Basis.from_scale(Vector3.ONE * 0.92)
	for s1 in range(36):
		var a1: float = float(s1) * TAU / 36.0
		var rot1: Basis = Basis(Vector3.UP, -a1 + PI * 0.5)
		xfs_outer.append(Transform3D(rot1 * b_out_sc, Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out)))
		if s1 % 6 == 0:
			xfs_nodes.append(Transform3D(b_node_sc, Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out)))
	var tilt_b: Basis = Basis(Vector3.RIGHT, 0.52)
	for s2 in range(32):
		var a2: float = float(s2) * TAU / 32.0
		var p2: Vector3 = tilt_b * Vector3(cos(a2) * r_in, 0.0, sin(a2) * r_in)
		var rot2: Basis = tilt_b * Basis(Vector3.UP, -a2 + PI * 0.5)
		xfs_steel.append(Transform3D(rot2 * b_in_sc, p2))
		if s2 % 8 == 0:
			xfs_nodes.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.72), p2))
	_pack_mmi(_ferris_rotor, _unit_box_mesh, _ferris_chaser_mat, xfs_outer, false)
	_pack_mmi(_ferris_rotor, _unit_box_mesh, _mat_metal_bright, xfs_steel, false)
	_pack_mmi(_ferris_rotor, _unit_sphere_mesh, _mat_led_gold, xfs_nodes, false)
