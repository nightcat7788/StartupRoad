extends Node3D

# 3D 城市沙盘底层核心状态、48 街区云海群岛坐标网格与 MultiMesh 几何合批原语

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
# 三座云海跨桥扩建副岛坐标网格（东：五道口科研岛 · 北：上地信息产业岛 · 西：永丰智造新城岛）
const EAST_ISLAND_CENTER: Vector3 = Vector3(314.0, 0.0, -40.0)
const EAST_ISLAND_W: float = 188.0
const EAST_ISLAND_D: float = 344.0
const EAST_LOT_XS: Array[float] = [274.0, 354.0]
const EAST_LOT_ZS: Array[float] = [-160.0, -80.0, 0.0, 80.0]

const NORTH_ISLAND_CENTER: Vector3 = Vector3(0.0, 0.0, -376.0)
const NORTH_ISLAND_W: float = 348.0
const NORTH_ISLAND_D: float = 188.0
const NORTH_LOT_XS: Array[float] = [-126.0, -44.0, 44.0, 126.0]
const NORTH_LOT_ZS: Array[float] = [-416.0, -336.0]

const WEST_ISLAND_CENTER: Vector3 = Vector3(-314.0, 0.0, 40.0)
const WEST_ISLAND_W: float = 188.0
const WEST_ISLAND_D: float = 344.0
const WEST_LOT_XS: Array[float] = [-354.0, -274.0]
const WEST_LOT_ZS: Array[float] = [-80.0, 0.0, 80.0, 160.0]

# 48 街区完整云海群岛映射（0..23 中关村核心主岛 + 24..31 五道口科研岛 + 32..39 上地科创岛 + 40..47 永丰智造岛）
# 覆盖全部 36 座地标（含 16 块可拍购自建储备空地 + 4 座 2015+ 现代科技新地标）及生态绿廊公园（-4）
const LOT_TO_LANDMARK: Array[int] = [
	# Core Zhongguancun Island (24 lots: 0..23)
	10, 4, 3, 15,      # Row 0 (Z=-200) 学院路科研带
	14, 1, 12, 9,      # Row 1 (Z=-120) 总部与创新核心
	2, 5, 0, 7,        # Row 2 (Z=-40)  运河中轴双卖场
	18, 8, 17, 6,      # Row 3 (Z=+40)  运河中轴南段
	19, -2, 11, 20,    # Row 4 (Z=+120) 数码大市场 + 中关村广场 + 凌云商业广场
	13, 16, 21, -3,    # Row 5 (Z=+200) 工业园 + 未来城地王 + 校园运动场
	# East Expansion Island — 五道口科研岛 (8 lots: 24..31)
	22, 27,            # Row E0 (Z=-160) 中关村智算大厦(22) + 清华南路科研空地(27)
	26, -4,            # Row E1 (Z=-80)  五道口东翼商业地(26) + 五道口创客林荫花园(-4)
	23, 28,            # Row E2 (Z=0)    燕北量子科创塔(23) + 知春东路综合储备地(28)
	-4, -4,            # Row E3 (Z=+80)  学院观云生态绿廊(-4)
	# North Expansion Island — 上地科创扩建区 (8 lots: 32..39)
	29, 24, 30, 31,    # Row N0 (Z=-456) 上地01号地(29) + 上地云谷数码港(24) + 上地软件园02号地(30) + 创业大道商业地(31)
	-4, 32, -4, 35,    # Row N1 (Z=-376) 云端中央公园(-4) + 西二旗互联总部空地(32) + 绿廊(-4) + 海淀北部AI总部园区(35)
	# West Expansion Island — 永丰智造新区 (8 lots: 40..47)
	33, 25,            # Row W0 (Z=-80)  永丰高新智造01号地(33) + 永丰智能车联工场(25)
	-4, 34,            # Row W1 (Z=0)    永丰生态科技公园(-4) + 永丰精密工业02号地(34)
	-4, -4,            # Row W2 (Z=+80)  西山观云草坪广场(-4)
	-4, -4,            # Row W3 (Z=+160) 翠湖湿地景观林地(-4)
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
var _pl_trim_meshes: Array[MeshInstance3D] = []
var _launch_summary: Dictionary = {}
var _launch_mall_centers: Array[Vector3] = []
var _highlight_ring: MeshInstance3D = null
var _hover_ring: MeshInstance3D = null
# V2.9 事件高亮环（朱砂红）：用于「新地标竣工」等需要玩家处理的 P0 事件地标，最多同时 3 个
var _event_rings: Array[MeshInstance3D] = []
var _event_ids: Array = []
var _water_mat: ShaderMaterial = null
var _airship: Node3D = null
var _airship_hull_mesh: MeshInstance3D = null
var _airship_spotlight: MeshInstance3D = null
var _mat_airship_idle: StandardMaterial3D = null
var _mat_airship_gold: StandardMaterial3D = null
var _airship_phase_offset: float = 0.0
var _last_anim_time: float = 0.0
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
var _fountain_arch_root: Node3D = null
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
var _mat_festive_red: StandardMaterial3D = null
var _mat_track_terra: StandardMaterial3D = null
var _mat_pitch_green: StandardMaterial3D = null
var _mat_ghost_clay: StandardMaterial3D = null
var _mat_trim_light: StandardMaterial3D = null
var _mat_trim_bronze: StandardMaterial3D = null
var _mat_trim_blue: StandardMaterial3D = null
var _mat_skylight_glass: StandardMaterial3D = null
var _mat_lobby_glow: StandardMaterial3D = null
# 首发盛典探照光柱：共享材质与共享锥体网格（此前每次举办盛典都新建一份材质 + 网格）
var _mat_launch_beam: StandardMaterial3D = null
var _mesh_launch_beam_cone: CylinderMesh = null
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
var _unit_prism_mesh: PrismMesh = null
var _mesh_diamond_crown: ArrayMesh = null
var _mesh_curved_led_arc: ArrayMesh = null
var _mesh_ring_campus: ArrayMesh = null
var _selection_ring_shader: Shader = null
var _curved_led_shader: Shader = null
var _mat_curved_led: ShaderMaterial = null
var _glb_scene_cache: Dictionary = {}
var _glb_missing_cache: Dictionary = {}

# 细部合批（MultiMesh）、真 3D 窗体材质、接触暗影与动态阴影贴合
var _batch: Dictionary = {}
var _batch_active: bool = false
var _batch_scope: Node3D = null
var _batch_target: Node3D = null
# 同种材质按可见筛选条件合批。地形和公共广场不参与地图筛选。
const FILTER_BITS := {"own": 1, "rival": 2, "vacant": 4, "store": 8, "lab": 16, "factory": 32}
const ALWAYS_VISIBLE := -1
var _batch_mask := ALWAYS_VISIBLE

var _full_batch_root: Node3D


class FilterGroup:
	var solid := Node3D.new()
	var ghost := Node3D.new()
	var dimmed := false
	var meshes: Array[GeometryInstance3D] = []
	var materials: Array[Material] = []
	var shadows: Array[int] = []
	var decorations: Array[Node3D] = []

	func register_mesh(mesh: GeometryInstance3D) -> void:
		meshes.append(mesh)
		materials.append(mesh.material_override)
		shadows.append(mesh.cast_shadow)

	func set_dimmed(value: bool, clay: Material) -> void:
		if dimmed == value:
			return
		dimmed = value
		for i in meshes.size():
			meshes[i].material_override = clay if value else materials[i]
			meshes[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if value else shadows[i]
		for node in decorations:
			node.visible = not value


var _filter_groups: Dictionary = {}


func _filter_group(mask: int) -> FilterGroup:
	if not _filter_groups.has(mask):
		var group := FilterGroup.new()
		group.solid.hide()
		group.ghost.hide()
		_batch_root.add_child(group.solid)
		_batch_root.add_child(group.ghost)
		_filter_groups[mask] = group
	return _filter_groups[mask]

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
var _near_detail: bool = false
var _canopy_near: ArrayMesh = null
var _canopy_instances: Array[MultiMeshInstance3D] = []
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
var active_city: String = "zgc"
var _last_atmosphere_city: String = "zgc"
var _last_night_val: float = -1.0
var _last_map_era: int = -1
var _anim_t: float = 0.0

var _vehicles: Array[Dictionary] = []
var _drones: Array[Dictionary] = []
var _drone_body_mm: MultiMesh = null
var _drone_glow_mm: MultiMesh = null
var _drone_body_mmi: MultiMeshInstance3D = null
var _drone_glow_mmi: MultiMeshInstance3D = null
var _peds: Array[Dictionary] = []
var _street_peds: Array[Dictionary] = []
var _seated_peds: Array[Dictionary] = []
var _cyclists: Array[Dictionary] = []
var _launch_peds: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


var _bridge_vehicles: Array[Dictionary] = []
var _bridge_veh_body_mm: MultiMesh = null
var _bridge_veh_cabin_mm: MultiMesh = null
var _bridge_veh_hl_mm: MultiMesh = null
var _bridge_veh_tl_mm: MultiMesh = null


func _active_lot_map() -> Array[int]:
	return MaquetteSvParams.LOT_TO_LANDMARK_SV if active_city == "sv" else LOT_TO_LANDMARK


func _sync_landmark_to_lot() -> void:
	_landmark_to_lot.clear()
	var lmap: Array[int] = _active_lot_map()
	for i in range(lmap.size()):
		var lid: int = lmap[i]
		if lid >= 0:
			_landmark_to_lot[lid] = i


func _lot_center(lot_idx: int) -> Vector3:
	if lot_idx < 24:
		var col: int = lot_idx % 4
		var row: int = lot_idx / 4
		return Vector3(LOT_XS[col], 0.0, LOT_ZS[row])
	elif lot_idx < 32:
		var idx_e: int = lot_idx - 24
		return Vector3(EAST_LOT_XS[idx_e % 2], 0.0, EAST_LOT_ZS[idx_e / 2])
	elif lot_idx < 40:
		var idx_n: int = lot_idx - 32
		return Vector3(NORTH_LOT_XS[idx_n % 4], 0.0, NORTH_LOT_ZS[idx_n / 4])
	else:
		var idx_w: int = clampi(lot_idx - 40, 0, 7)
		return Vector3(WEST_LOT_XS[idx_w % 2], 0.0, WEST_LOT_ZS[idx_w / 2])


static func _detach_meshes_recursive(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).mesh = null
	elif n is MultiMeshInstance3D:
		(n as MultiMeshInstance3D).multimesh = null
	for ch in n.get_children():
		_detach_meshes_recursive(ch)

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


func _add_street_shop_row(parent: Node3D, ctr: Vector3, face_len: float, base_y: float, seed_v: int, nrm: Vector3, bays: int = 5, u_center: float = 0.0) -> void:
	# 沿街店面层（商办/科研/卖场通用底商）：外挑彩色斜雨棚 + 暗底发光店招灯箱 + 深凹暖光橱窗 + 石材门槛 + 连续挑檐眉板
	# nrm 为立面外法线，面内切向自动推导；bays 个开间；seed_v 决定雨棚配色与灯箱色相，避免整街同色
	var lrot: Basis = Basis(Vector3.UP, atan2(nrm.x, nrm.z))
	var bay_n: int = maxi(1, bays)
	var span: float = maxf(5.0, face_len - 2.6)
	var bay_w: float = span / float(bay_n)
	var glow_pick: Array[Material] = [_mat_led_gold, _mat_canal_rim]
	for bi in range(bay_n):
		var u: float = u_center - span * 0.5 + (float(bi) + 0.5) * bay_w
		var awn_mat: StandardMaterial3D = _mat_awning_mats[absi(seed_v * 7 + bi * 5) % _mat_awning_mats.size()]
		var glow_mat: Material = glow_pick[absi(seed_v * 3 + bi) % glow_pick.size()]
		var bp: Vector3 = ctr + lrot * Vector3(u, 0.0, 0.0)
		# 石材门槛 + 深凹橱窗洞 + 室内暖光 + 木质营业柜台
		_sbo(parent, lrot, Vector3(bay_w - 0.8, 0.40, 0.48), bp + lrot * Vector3(0.0, base_y + 0.20, 0.16), _mat_concrete, false)
		_sbo(parent, lrot, Vector3(bay_w - 1.05, 2.20, 0.28), bp + lrot * Vector3(0.0, base_y + 1.45, 0.11), _mat_window_reveal, false)
		_sbo(parent, lrot, Vector3(bay_w - 1.55, 1.80, 0.24), bp + lrot * Vector3(0.0, base_y + 1.42, 0.22), _mat_lobby_glow, false)
		_sbo(parent, lrot, Vector3(bay_w - 2.10, 0.70, 0.20), bp + lrot * Vector3(0.0, base_y + 0.78, 0.38), _mat_timber, false)
		# 外挑彩色斜雨棚（绕切向倾斜 0.26rad）+ 下沿垂帘
		_sbo(parent, lrot, Vector3(bay_w - 0.60, 0.18, 1.95), bp + lrot * Vector3(0.0, base_y + 2.80, 1.02), awn_mat, true, 0.26)
		_sbo(parent, lrot, Vector3(bay_w - 0.60, 0.34, 0.14), bp + lrot * Vector3(0.0, base_y + 2.46, 1.90), awn_mat, false)
		# 暗底店招灯箱 + 发光灯带
		_sbo(parent, lrot, Vector3(bay_w - 0.95, 0.72, 0.32), bp + lrot * Vector3(0.0, base_y + 3.44, 0.26), _mat_dark_iron, false)
		_sbo(parent, lrot, Vector3(bay_w - 1.45, 0.26, 0.36), bp + lrot * Vector3(0.0, base_y + 3.44, 0.30), glow_mat, false)
		# 开间间壁石柱
		_sbo(parent, lrot, Vector3(0.44, 3.50, 0.46), bp + lrot * Vector3(-bay_w * 0.5, base_y + 1.75, 0.20), _mat_trim_light, true)
	# 连续挑檐眉板：统合整排店面的商业唇线
	_sbo(parent, lrot, Vector3(span + 0.70, 0.34, 1.30), ctr + lrot * Vector3(u_center, base_y + 3.92, 0.54), _mat_trim_light, true)


func _add_entrance_porch(parent: Node3D, ctr: Vector3, face_len: float, base_y: float, nrm: Vector3, canopy_mat: Material, trim_mat: Material) -> void:
	# 主入口门廊：三级迎宾石阶 + 深凹暖光玻璃门厅 + 双石墩门柱 + 外挑雨棚 + 檐下暖光灯带 + 檐板压顶
	# ctr 精确落在门厅所在的墙面点上（可偏离地块中心，用于错位体量），nrm 为立面外法线
	var lrot: Basis = Basis(Vector3.UP, atan2(nrm.x, nrm.z))
	var pw: float = clampf(face_len, 7.0, 15.0)
	# 三级迎宾石阶（自外向内逐级抬高，最下一级最宽）
	for st_i in range(3):
		var st_h: float = 0.63 - float(st_i) * 0.21
		var st_d: float = 1.2 + float(st_i) * 0.9
		_sbo(parent, lrot, Vector3(pw + 0.6 + float(st_i) * 0.6, st_h, st_d), ctr + lrot * Vector3(0.0, base_y + st_h * 0.5, 0.34 + st_d * 0.5), _mat_trim_light, false)
	# 深凹暗框门厅 + 双层高暖光玻璃门 + 竖梃横梁
	_sbo(parent, lrot, Vector3(pw * 0.92, 3.50, 0.90), ctr + lrot * Vector3(0.0, base_y + 1.90, 0.18), _mat_window_reveal, false)
	_sbo(parent, lrot, Vector3(pw * 0.82, 3.05, 0.76), ctr + lrot * Vector3(0.0, base_y + 1.95, 0.30), _mat_lobby_glow, false)
	_sbo(parent, lrot, Vector3(pw * 0.86, 0.18, 0.86), ctr + lrot * Vector3(0.0, base_y + 3.28, 0.36), _mat_dark_iron, false)
	for mx_e in [-pw * 0.24, 0.0, pw * 0.24]:
		_sbo(parent, lrot, Vector3(0.22, 3.12, 0.86), ctr + lrot * Vector3(mx_e, base_y + 1.95, 0.34), _mat_dark_iron, false)
	for hdl_s in [-0.34, 0.34]:
		_sbo(parent, lrot, Vector3(0.10, 0.72, 0.14), ctr + lrot * Vector3(hdl_s, 0.0, 0.78) + Vector3(0.0, base_y + 1.30, 0.0), trim_mat, false)
	# 双侧石材门墩柱 + 柱帽
	for sx in [-1.0, 1.0]:
		_sbo(parent, lrot, Vector3(1.05, 3.90, 1.15), ctr + lrot * Vector3(sx * pw * 0.5, 0.0, 0.62) + Vector3(0.0, base_y + 1.95, 0.0), _mat_trim_light, true)
		_sbo(parent, lrot, Vector3(1.28, 0.32, 1.38), ctr + lrot * Vector3(sx * pw * 0.5, 0.0, 0.62) + Vector3(0.0, base_y + 4.00, 0.0), trim_mat, false)
	# 外挑雨棚 + 檐板压顶 + 檐下暖光灯带 + 两根金属支承柱
	_sbo(parent, lrot, Vector3(pw + 1.7, 0.52, 3.20), ctr + lrot * Vector3(0.0, base_y + 4.02, 2.35), canopy_mat, true)
	_sbo(parent, lrot, Vector3(pw + 2.0, 0.20, 3.45), ctr + lrot * Vector3(0.0, base_y + 4.32, 2.35), trim_mat, false)
	_sbo(parent, lrot, Vector3(pw * 0.84, 0.16, 0.40), ctr + lrot * Vector3(0.0, base_y + 3.70, 3.70), _mat_led_gold, false)
	for sx in [-1.0, 1.0]:
		_cyl(parent, 0.30, 3.80, ctr + lrot * Vector3(sx * pw * 0.42, 0.0, 3.45) + Vector3(0.0, base_y + 1.95, 0.0), trim_mat, true)


func _add_roof_equipment_kit(parent: Node3D, kit_c: Vector3, deck_y: float, kit_id: int, seed_v: int) -> void:
	# 屋顶设备组合（空调外机 / 水箱 / 天线 / 局部停机坪），按 kit_id 分派 4 套不同套组，避免全城楼顶一个样
	# 全部构件复用单位立方体与单位圆柱网格 + 既有材质，按材质合批进既有 MultiMesh，不新增批次数
	match absi(kit_id) % 4:
		0:
			# 成组空调外机（混凝土底座 + 银白机组 + 深色风机格栅）+ 双排风管 + 细天线
			for gi in range(2):
				var gx: float = kit_c.x + (float(gi) - 0.5) * 4.4
				var gz: float = kit_c.z + (float(gi) - 0.5) * 2.4
				_tbs(parent, Vector3(4.0, 0.26, 2.4), Vector3(gx, deck_y + 0.13, gz), _mat_concrete, false)
				for ui in range(2):
					var ux: float = gx + (float(ui) - 0.5) * 1.9
					_tbs(parent, Vector3(1.90, 1.28, 1.48), Vector3(ux, deck_y + 0.90, gz), _mat_metal_bright, true)
					_tbs(parent, Vector3(1.50, 0.46, 0.10), Vector3(ux, deck_y + 0.90, gz + 0.78), _mat_dark_iron, false)
			for vi in range(2):
				var vx: float = kit_c.x + (float(vi) - 0.5) * 3.0
				_cyl(parent, 0.32, 1.65, Vector3(vx, deck_y + 0.83, kit_c.z + 2.6), _mat_dark_iron, false)
				_cyl(parent, 0.44, 0.18, Vector3(vx, deck_y + 1.72, kit_c.z + 2.6), _mat_dark_iron, false)
			_cyl(parent, 0.14, 4.40, Vector3(kit_c.x - 3.2, deck_y + 2.20, kit_c.z - 2.4), _mat_dark_iron, false)
			_tbs(parent, Vector3(1.5, 0.12, 0.12), Vector3(kit_c.x - 3.2, deck_y + 3.40, kit_c.z - 2.4), _mat_dark_iron, false)
		1:
			# 出屋面楼梯机房（挑檐 + 深色铁门）+ 双不锈钢水箱（钢支架 + 深色底座）
			_tbs(parent, Vector3(5.0, 2.55, 3.9), Vector3(kit_c.x - 1.8, deck_y + 1.28, kit_c.z - 1.0), _mat_trim_light, true)
			_tbs(parent, Vector3(5.6, 0.32, 4.5), Vector3(kit_c.x - 1.8, deck_y + 2.66, kit_c.z - 1.0), _mat_roof_slate, false)
			_tbs(parent, Vector3(1.1, 1.90, 0.22), Vector3(kit_c.x - 1.8, deck_y + 1.05, kit_c.z + 0.95), _mat_dark_iron, false)
			for wt_i in range(2):
				var wx_t: float = kit_c.x + 1.6 + float(wt_i) * 2.5
				_cyl(parent, 1.05, 2.05, Vector3(wx_t, deck_y + 1.68, kit_c.z + 1.2), _mat_metal_bright, true)
				_cyl(parent, 1.14, 0.22, Vector3(wx_t, deck_y + 0.55, kit_c.z + 1.2), _mat_dark_iron, false)
				for lg in range(4):
					var la: float = float(lg) * PI * 0.5 + PI * 0.25
					_tbs(parent, Vector3(0.14, 0.50, 0.14), Vector3(wx_t + cos(la) * 0.68, deck_y + 0.25, kit_c.z + 1.2 + sin(la) * 0.68), _mat_dark_iron, false)
		2:
			# 高耸天线桅杆（三道横担 + 顶端航空障碍灯）+ 三根高低不一排风管
			_cyl(parent, 0.17, 6.00, Vector3(kit_c.x, deck_y + 3.0, kit_c.z), _mat_dark_iron, false)
			for ar_i in range(3):
				var ar_y: float = deck_y + 2.2 + float(ar_i) * 1.15
				var ar_w: float = 2.4 - float(ar_i) * 0.55
				_tbs(parent, Vector3(ar_w, 0.12, 0.12), Vector3(kit_c.x, ar_y, kit_c.z), _mat_dark_iron, false)
				_tbs(parent, Vector3(0.12, 0.12, ar_w), Vector3(kit_c.x, ar_y, kit_c.z), _mat_dark_iron, false)
			_tbs(parent, Vector3(0.52, 0.52, 0.52), Vector3(kit_c.x, deck_y + 6.20, kit_c.z), _mat_beacon_red, false)
			for vi in range(3):
				var vh: float = 1.4 + float(vi % 2) * 0.9
				var vx2: float = kit_c.x + 2.2 + float(vi) * 0.9
				_cyl(parent, 0.32, vh, Vector3(vx2, deck_y + vh * 0.5, kit_c.z - 1.9), _mat_dark_iron, false)
				_cyl(parent, 0.42, 0.16, Vector3(vx2, deck_y + vh + 0.08, kit_c.z - 1.9), _mat_dark_iron, false)
		_:
			# 屋顶冷却塔组（银白筒身 + 深色顶盖 + 侧面百叶）+ 三根排风管 + 检修马道
			for ct_i in range(2):
				var ct_x: float = kit_c.x + (float(ct_i) - 0.5) * 3.4
				_cyl(parent, 1.25, 2.60, Vector3(ct_x, deck_y + 1.30, kit_c.z), _mat_metal_bright, true)
				_cyl(parent, 1.38, 0.24, Vector3(ct_x, deck_y + 2.68, kit_c.z), _mat_dark_iron, false)
				_tbs(parent, Vector3(2.55, 0.46, 0.16), Vector3(ct_x, deck_y + 1.95, kit_c.z + 1.18), _mat_dark_iron, false)
				_tbs(parent, Vector3(2.55, 0.46, 0.16), Vector3(ct_x, deck_y + 1.05, kit_c.z + 1.18), _mat_dark_iron, false)
				_tbs(parent, Vector3(2.90, 0.20, 2.90), Vector3(ct_x, deck_y + 0.10, kit_c.z), _mat_concrete, false)
			for vi in range(3):
				var vh3: float = 1.2 + float(vi % 2) * 0.8
				var vx3: float = kit_c.x + 2.2 + float(vi) * 0.85
				_cyl(parent, 0.32, vh3, Vector3(vx3, deck_y + vh3 * 0.5, kit_c.z - 1.9), _mat_dark_iron, false)
				_cyl(parent, 0.42, 0.16, Vector3(vx3, deck_y + vh3 + 0.08, kit_c.z - 1.9), _mat_dark_iron, false)
			_tbs(parent, Vector3(4.20, 0.22, 1.10), Vector3(kit_c.x, deck_y + 0.11, kit_c.z - 2.9), _mat_dark_iron, false)


func _add_facade_base_band(parent: Node3D, ctr: Vector3, w: float, d: float, base_y: float, band_h: float = 4.0, glass_kind: bool = false, face_mask: int = 15) -> void:
	# 底层材质分区：玻璃幕墙楼用反光玻璃 + 银白竖梃，砖石楼用石材基座 + 深色勒脚带
	# 四面沿周长排布（face_mask 位 0=+Z 1=-Z 2=+X 3=-X），复用既有共享网格与既有材质，按材质合批进既有 MultiMesh
	var hw: float = maxf(4.0, w) * 0.5
	var hd: float = maxf(4.0, d) * 0.5
	var panel_m: Material = _mat_skylight_glass if glass_kind else _mat_trim_light
	var mull_m: Material = _mat_metal_bright if glass_kind else _mat_dark_iron
	for side_i in range(4):
		if (face_mask & (1 << side_i)) == 0:
			continue
		var nrm: Vector3 = Vector3(0.0, 0.0, 1.0)
		var fc: Vector3 = Vector3(0.0, 0.0, hd)
		var flen: float = hw * 2.0
		match side_i:
			1:
				nrm = Vector3(0.0, 0.0, -1.0)
				fc = Vector3(0.0, 0.0, -hd)
			2:
				nrm = Vector3(1.0, 0.0, 0.0)
				fc = Vector3(hw, 0.0, 0.0)
				flen = hd * 2.0
			3:
				nrm = Vector3(-1.0, 0.0, 0.0)
				fc = Vector3(-hw, 0.0, 0.0)
				flen = hd * 2.0
		var lrot: Basis = Basis(Vector3.UP, atan2(nrm.x, nrm.z))
		var fp: Vector3 = ctr + fc
		# 幕墙/基座面板 + 上下压边线脚
		_sbo(parent, lrot, Vector3(flen - 0.4, band_h, 0.26), fp + lrot * Vector3(0.0, base_y + band_h * 0.5, 0.10), panel_m, false)
		_sbo(parent, lrot, Vector3(flen - 0.2, 0.22, 0.40), fp + lrot * Vector3(0.0, base_y + band_h + 0.10, 0.14), _mat_trim_light, false)
		_sbo(parent, lrot, Vector3(flen - 0.2, 0.26, 0.44), fp + lrot * Vector3(0.0, base_y + 0.13, 0.16), _mat_trim_light, false)
		# 竖向分格铝梃（玻璃幕墙）/ 深色勒脚竖缝（砖石基座）
		var n_mull: int = maxi(2, int(flen / 3.2))
		for mi_x in range(n_mull + 1):
			var mu: float = -flen * 0.5 + flen * float(mi_x) / float(n_mull)
			_sbo(parent, lrot, Vector3(0.20, band_h, 0.34), fp + lrot * Vector3(mu, 0.0, 0.16) + Vector3(0.0, base_y + band_h * 0.5, 0.0), mull_m, false)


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


func _map_era() -> int:
	# 统一年代阈值：1993 / 2014 与 _city_decade_era 及音频四时代锁步
	var y: int = _era_year()
	if y >= 2014:
		return 2
	if y >= 1993:
		return 1
	return 0


func _city_decade_era() -> int:
	# 4 阶段历史城市风貌演进：0=1984-1992 电子一条街 / 1=1993-2002 电脑城崛起 / 2=2003-2013 移动互联 / 3=2014-2026 AI 科创城
	var y: int = _era_year()
	if y >= 2014:
		return 3
	if y >= 2003:
		return 2
	if y >= 1993:
		return 1
	return 0



func _batch_begin(scope: Node3D, target: Node3D = null) -> void:
	_batch.clear()
	_batch_scope = scope
	_batch_target = target if target != null else scope
	_batch_mask = ALWAYS_VISIBLE
	_batch_active = true


func _batch_end() -> void:
	_batch_flush()
	_batch_active = false
	_batch_scope = null
	_batch_target = null
	_batch_mask = ALWAYS_VISIBLE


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
	var key := "%d|%d|%d|%d" % [_batch_mask, mesh.get_instance_id(), mat.get_instance_id(), 1 if shadow else 0]
	var b: Dictionary = _batch.get(key, {})
	if b.is_empty():
		b = {"mesh": mesh, "mask": _batch_mask, "mat": mat, "shadow": shadow, "xf": [], "col": []}
		_batch[key] = b
	(b["xf"] as Array).append(t * xf)
	(b["col"] as Array).append(col)
	return true


func _batch_flush() -> void:
	if _batch_target == null or not is_instance_valid(_batch_target):
		_batch.clear()
		return
	# 仅将极少量（<=32）非投射同材质实例并入投射阴影批次，避免把上万个免阴影细窗框塞进 4 级 4096 级联阴影
	for key in _batch.keys():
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
	# 地形直接提交。建筑全景按材质合并，筛选视图按条件分段，
	# 未命中的楼宇只需要每种网格一批白模。切换时无需重新上传任何实例缓冲。
	var full := {}
	var clay := {}
	if _batch_target == _batch_root:
		_full_batch_root = Node3D.new()
		_batch_root.add_child(_full_batch_root)
	for b: Dictionary in _batch.values():
		var mask := int(b.mask)
		if _batch_target != _batch_root:
			_submit_batch(_batch_target, b)
			continue
		var key := "%d|%d|%d" % [b.mesh.get_instance_id(), b.mat.get_instance_id(), int(b.shadow)]
		_merge_batch(full, key, b)
		var group := _filter_group(mask)
		# 尚未开放的楼宇不会被任何筛选选中，省掉这部分分段。
		if mask != 0:
			_submit_batch(group.solid, b)
		if mask != ALWAYS_VISIBLE and b.mat != _ao_mat and b.mat != _ao_soft_mat:
			_merge_batch(clay, "%d|%d" % [mask, b.mesh.get_instance_id()], b)
	for b: Dictionary in full.values():
		_submit_batch(_full_batch_root, b)
	for b: Dictionary in clay.values():
		_submit_batch(_filter_group(b.mask).ghost, b, true)
	_batch.clear()


static func _merge_batch(batches: Dictionary, key: String, source: Dictionary) -> void:
	if not batches.has(key):
		batches[key] = source.duplicate()
		batches[key].xf = []
		batches[key].col = []
	var dest: Dictionary = batches[key]
	dest.xf.append_array(source.xf)
	dest.col.append_array(source.col)


func _submit_batch(parent: Node3D, batch: Dictionary, clay: bool = false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not clay
	mm.mesh = batch.mesh
	var xfs: Array = batch.xf
	var colors: Array = batch.col
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if not clay:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat_ghost_clay if clay else batch.mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if batch.shadow and not clay else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	if mm.mesh == _canopy_mesh:
		_canopy_instances.append(mmi)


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


func _prism(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, cast_shadow: bool = false, rot: Vector3 = Vector3.ZERO) -> void:
	if _unit_prism_mesh == null:
		return
	var bs: Basis = Basis.from_scale(sz) if rot == Vector3.ZERO else (Basis.from_euler(rot) * Basis.from_scale(sz))
	if not _batch_add(parent, _unit_prism_mesh, mat, Transform3D(bs, pos), Color.WHITE, cast_shadow):
		var mi_p: MeshInstance3D = MeshInstance3D.new()
		mi_p.mesh = _unit_prism_mesh
		mi_p.transform = Transform3D(bs, pos)
		mi_p.material_override = mat
		mi_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi_p)


func _batch_mesh(parent: Node3D, mesh: Mesh, sz: Vector3, pos: Vector3, mat: Material, cast_shadow: bool = false, rot: Vector3 = Vector3.ZERO) -> void:
	if mesh == null:
		return
	var bs: Basis = Basis.from_scale(sz) if rot == Vector3.ZERO else (Basis.from_euler(rot) * Basis.from_scale(sz))
	if not _batch_add(parent, mesh, mat, Transform3D(bs, pos), Color.WHITE, cast_shadow):
		var mi_m: MeshInstance3D = MeshInstance3D.new()
		mi_m.mesh = mesh
		mi_m.transform = Transform3D(bs, pos)
		mi_m.material_override = mat
		mi_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi_m)


func _build_sculptural_unit_meshes() -> void:
	# 1. 锯齿采光/折面体通用三角棱柱
	_unit_prism_mesh = PrismMesh.new()
	_unit_prism_mesh.size = Vector3.ONE
	_unit_prism_mesh.left_to_right = 0.5

	# 2. 八面切角钻石塔冠（高度 1.0，底部半径 0.50，腰线外扩 0.54，顶收斜切峰顶）
	var st_d: SurfaceTool = SurfaceTool.new()
	st_d.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides_d: int = 8
	var y_bot: float = -0.5
	var y_mid: float = 0.08
	var y_top: float = 0.50
	var r_bot: float = 0.50
	var r_mid: float = 0.54
	var apex: Vector3 = Vector3(0.0, y_top, 0.0)
	for i in range(sides_d):
		var a0: float = float(i) * TAU / float(sides_d) + PI / 8.0
		var a1: float = float(i + 1) * TAU / float(sides_d) + PI / 8.0
		var b0: Vector3 = Vector3(cos(a0) * r_bot, y_bot, sin(a0) * r_bot)
		var b1: Vector3 = Vector3(cos(a1) * r_bot, y_bot, sin(a1) * r_bot)
		var m0: Vector3 = Vector3(cos(a0) * r_mid, y_mid, sin(a0) * r_mid)
		var m1: Vector3 = Vector3(cos(a1) * r_mid, y_mid, sin(a1) * r_mid)
		var u0: float = float(i) / float(sides_d)
		var u1: float = float(i + 1) / float(sides_d)
		# Lower facet quad (outward winding)
		st_d.set_uv(Vector2(u0, 0.0)); st_d.add_vertex(b0)
		st_d.set_uv(Vector2(u0, 0.58)); st_d.add_vertex(m0)
		st_d.set_uv(Vector2(u1, 0.58)); st_d.add_vertex(m1)
		st_d.set_uv(Vector2(u0, 0.0)); st_d.add_vertex(b0)
		st_d.set_uv(Vector2(u1, 0.58)); st_d.add_vertex(m1)
		st_d.set_uv(Vector2(u1, 0.0)); st_d.add_vertex(b1)
		# Upper tapered crystal facet to apex
		st_d.set_uv(Vector2(u0, 0.58)); st_d.add_vertex(m0)
		st_d.set_uv(Vector2((u0 + u1) * 0.5, 1.0)); st_d.add_vertex(apex)
		st_d.set_uv(Vector2(u1, 0.58)); st_d.add_vertex(m1)
	st_d.generate_normals()
	_mesh_diamond_crown = st_d.commit()

	# 3. 12 段外凸曲面 90° 环绕 LED 幕墙弧面（半径 0.5，高 1.0，朝 +X/+Z 象限外凸）
	var st_a: SurfaceTool = SurfaceTool.new()
	st_a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_a: int = 12
	for i in range(segs_a):
		var t0: float = float(i) / float(segs_a)
		var t1: float = float(i + 1) / float(segs_a)
		var ang0: float = lerpf(-PI * 0.25, PI * 0.25, t0)
		var ang1: float = lerpf(-PI * 0.25, PI * 0.25, t1)
		var p00: Vector3 = Vector3(sin(ang0) * 0.5, -0.5, cos(ang0) * 0.5)
		var p01: Vector3 = Vector3(sin(ang0) * 0.5, 0.5, cos(ang0) * 0.5)
		var p10: Vector3 = Vector3(sin(ang1) * 0.5, -0.5, cos(ang1) * 0.5)
		var p11: Vector3 = Vector3(sin(ang1) * 0.5, 0.5, cos(ang1) * 0.5)
		st_a.set_uv(Vector2(t0, 0.0)); st_a.add_vertex(p00)
		st_a.set_uv(Vector2(t1, 1.0)); st_a.add_vertex(p11)
		st_a.set_uv(Vector2(t0, 1.0)); st_a.add_vertex(p01)
		st_a.set_uv(Vector2(t0, 0.0)); st_a.add_vertex(p00)
		st_a.set_uv(Vector2(t1, 0.0)); st_a.add_vertex(p10)
		st_a.set_uv(Vector2(t1, 1.0)); st_a.add_vertex(p11)
	st_a.generate_normals()
	_mesh_curved_led_arc = st_a.commit()

	# 4. 24 段中空圆环科技总部大楼主体（外径 1.0，内径 0.62，高 1.0，含外立面/内庭院立面/屋顶环面）
	var st_r: SurfaceTool = SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_r: int = 24
	var r_out: float = 0.50
	var r_in: float = 0.31
	for i in range(segs_r):
		var a0: float = float(i) * TAU / float(segs_r)
		var a1: float = float(i + 1) * TAU / float(segs_r)
		var u0: float = float(i) / float(segs_r)
		var u1: float = float(i + 1) / float(segs_r)
		var ob0: Vector3 = Vector3(cos(a0) * r_out, -0.5, sin(a0) * r_out)
		var ob1: Vector3 = Vector3(cos(a1) * r_out, -0.5, sin(a1) * r_out)
		var ot0: Vector3 = Vector3(cos(a0) * r_out, 0.5, sin(a0) * r_out)
		var ot1: Vector3 = Vector3(cos(a1) * r_out, 0.5, sin(a1) * r_out)
		var ib0: Vector3 = Vector3(cos(a0) * r_in, -0.5, sin(a0) * r_in)
		var ib1: Vector3 = Vector3(cos(a1) * r_in, -0.5, sin(a1) * r_in)
		var it0: Vector3 = Vector3(cos(a0) * r_in, 0.5, sin(a0) * r_in)
		var it1: Vector3 = Vector3(cos(a1) * r_in, 0.5, sin(a1) * r_in)
		# Outer wall
		st_r.set_uv(Vector2(u0, 0.0)); st_r.add_vertex(ob0)
		st_r.set_uv(Vector2(u0, 1.0)); st_r.add_vertex(ot0)
		st_r.set_uv(Vector2(u1, 1.0)); st_r.add_vertex(ot1)
		st_r.set_uv(Vector2(u0, 0.0)); st_r.add_vertex(ob0)
		st_r.set_uv(Vector2(u1, 1.0)); st_r.add_vertex(ot1)
		st_r.set_uv(Vector2(u1, 0.0)); st_r.add_vertex(ob1)
		# Inner courtyard wall (inward-facing)
		st_r.set_uv(Vector2(u0, 0.0)); st_r.add_vertex(ib0)
		st_r.set_uv(Vector2(u1, 1.0)); st_r.add_vertex(it1)
		st_r.set_uv(Vector2(u0, 1.0)); st_r.add_vertex(it0)
		st_r.set_uv(Vector2(u0, 0.0)); st_r.add_vertex(ib0)
		st_r.set_uv(Vector2(u1, 0.0)); st_r.add_vertex(ib1)
		st_r.set_uv(Vector2(u1, 1.0)); st_r.add_vertex(it1)
		# Flat roof deck ring
		st_r.set_uv(Vector2(u0, 0.0)); st_r.add_vertex(ot0)
		st_r.set_uv(Vector2(u0, 1.0)); st_r.add_vertex(it0)
		st_r.set_uv(Vector2(u1, 1.0)); st_r.add_vertex(it1)
		st_r.set_uv(Vector2(u0, 0.0)); st_r.add_vertex(ot0)
		st_r.set_uv(Vector2(u1, 1.0)); st_r.add_vertex(it1)
		st_r.set_uv(Vector2(u1, 0.0)); st_r.add_vertex(ot1)
	st_r.generate_normals()
	_mesh_ring_campus = st_r.commit()


func _collect_subtree_aabb(node: Node, parent_xf: Transform3D, out_aabb: Array) -> void:
	var cur_xf: Transform3D = parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var local_b: AABB = mi.mesh.get_aabb()
			var corners: Array[Vector3] = [
				local_b.position,
				local_b.position + Vector3(local_b.size.x, 0.0, 0.0),
				local_b.position + Vector3(0.0, local_b.size.y, 0.0),
				local_b.position + Vector3(0.0, 0.0, local_b.size.z),
				local_b.position + Vector3(local_b.size.x, local_b.size.y, 0.0),
				local_b.position + Vector3(local_b.size.x, 0.0, local_b.size.z),
				local_b.position + Vector3(0.0, local_b.size.y, local_b.size.z),
				local_b.position + local_b.size,
			]
			for c in corners:
				var wc: Vector3 = cur_xf * c
				if out_aabb.is_empty():
					out_aabb.append(AABB(wc, Vector3.ZERO))
				else:
					out_aabb[0] = (out_aabb[0] as AABB).expand(wc)
	for ch in node.get_children():
		_collect_subtree_aabb(ch, cur_xf, out_aabb)


func _try_mount_glb_building(ctx: LandmarkBuildContext, archetype_id: String, target_h: float = 0.0) -> bool:
	# 外包/美术 .glb 建筑热插拔挂载器：目录存在 res://assets/models/buildings/<archetype_id>.glb 时自动替换程序化几何
	if archetype_id.is_empty() or _glb_missing_cache.has(archetype_id):
		return false
	var path: String = "res://assets/models/buildings/%s.glb" % archetype_id
	var packed: PackedScene = _glb_scene_cache.get(archetype_id, null) as PackedScene
	if packed == null:
		if not ResourceLoader.exists(path):
			_glb_missing_cache[archetype_id] = true
			return false
		var loaded: Resource = ResourceLoader.load(path)
		if not (loaded is PackedScene):
			_glb_missing_cache[archetype_id] = true
			return false
		packed = loaded as PackedScene
		_glb_scene_cache[archetype_id] = packed
	var inst: Node = packed.instantiate()
	if not (inst is Node3D):
		inst.free()
		return false
	var glb_root: Node3D = inst as Node3D
	glb_root.name = "Glb_%s" % archetype_id
	var holder: Node3D = Node3D.new()
	holder.name = "GlbHolder_%s" % archetype_id
	holder.add_child(glb_root)
	ctx.root_n.add_child(holder)
	var aabb_box: Array = []
	_collect_subtree_aabb(glb_root, Transform3D.IDENTITY, aabb_box)
	if not aabb_box.is_empty():
		var b: AABB = aabb_box[0] as AABB
		var max_w: float = LOT_W - 8.0
		var max_d: float = LOT_D - 8.0
		var sx: float = max_w / maxf(0.1, b.size.x)
		var sz: float = max_d / maxf(0.1, b.size.z)
		var s: float = minf(sx, sz)
		if target_h > 1.0 and b.size.y > 0.1:
			s = minf(s, target_h / b.size.y)
		glb_root.scale = Vector3.ONE * s
		var center_xz: Vector3 = b.position + b.size * 0.5
		glb_root.position = Vector3(-center_xz.x * s, 0.72 - b.position.y * s, -center_xz.z * s)
		ctx.top_h = 0.72 + b.size.y * s
	else:
		ctx.top_h = maxf(24.0, target_h)
	return true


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


func _sbo(parent: Node3D, rot: Basis, sz: Vector3, pos: Vector3, mat: Material, shadow: bool = false, tilt: float = 0.0) -> void:
	# 定向盒体：rot 的局部 X 为立面切向、局部 Z 为立面外法线；tilt 为绕局部 X 轴的额外倾斜（雨棚斜面）
	# 与 _face_box 同走 _batch_add 全局合批，只落在既有单位立方体网格与既有材质分组内，不新增 MultiMesh 批次
	var bs: Basis = rot * Basis(Vector3(1.0, 0.0, 0.0), tilt) * Basis.from_scale(sz)
	if not _batch_add(parent, _unit_box_mesh, mat, Transform3D(bs, pos), Color.WHITE, shadow):
		var mi_sbo: MeshInstance3D = _add_trim_box(parent, Vector3.ONE, pos, mat, shadow)
		mi_sbo.transform = Transform3D(bs, pos)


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
				# 窗框线（加厚加深外挑）+ 深色窗洞 + 玻璃 + 外挑窗台：四层套叠形成真实凹凸立面
				_face_box(parent, rot, face_c, u, wy, 0.08, Vector3(ww + 0.46, wh + 0.46, 0.18), frame_m)
				_face_box(parent, rot, face_c, u, wy, 0.15, Vector3(ww + 0.16, wh + 0.16, 0.10), _mat_window_reveal)
				if lit_on:
					var lc: Color = warm_cols[(hv + hu) % warm_cols.size()]
					var lb: float = 0.62 + float((hv * 7) % 7) * 0.08
					_face_box(parent, rot, face_c, u, wy, 0.20, Vector3(ww, wh, 0.08), _bm_lit, Color(lc.r * lb, lc.g * lb, lc.b * lb, 1.0))
				else:
					_face_box(parent, rot, face_c, u, wy, 0.20, Vector3(ww, wh, 0.08), _bm_glass, Color(tint, tint, tint * 1.02, 1.0))
				_face_box(parent, rot, face_c, u, wy - wh * 0.5 - 0.12, 0.19, Vector3(ww + 0.66, 0.20, 0.44), frame_m)
				if ww >= 1.7:
					_face_box(parent, rot, face_c, u, wy, 0.26, Vector3(0.09, wh, 0.06), _mat_dark_iron)
				if wh >= 1.6:
					_face_box(parent, rot, face_c, u, wy + wh * 0.20, 0.26, Vector3(ww, 0.08, 0.06), _mat_dark_iron)


func _sync_canopy_detail(close: bool) -> void:
	var detailed := close and not OS.has_feature("mobile")
	if detailed and _canopy_near == null:
		_canopy_near = _make_canopy_mesh(2)
	for mmi in _canopy_instances:
		if is_instance_valid(mmi):
			mmi.multimesh.mesh = _canopy_near if detailed else _canopy_mesh


func _make_canopy_mesh(subdivisions: int = 1) -> ArrayMesh:
	# 正二十面体加扰动顶点，移动端少细分一次。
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
	for _sub in range(subdivisions):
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



func _update_shadow_fit() -> void:
	# 按相机距离动态调整两级或四级阴影分层。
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
	# 复用共享单位立方体网格 + 节点缩放：此前每个楼体/路面都新建一个 BoxMesh，
	# 一次建城要生成数百个各自独立的 GL 网格缓冲；复用后全场只保留 1 份顶点缓冲。
	mi.mesh = _unit_box_mesh
	mi.scale = sz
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




# ==============================================================================
# MultiMesh 合批原语（自上层脚本上移：基类需可被子类与父层共同解析）
# ==============================================================================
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



# ==============================================================================
# MultiMesh 合批原语（自上层脚本上移：基类需可被子类与父层共同解析）
# ==============================================================================
func _pack_mmi(parent: Node3D, mesh: Mesh, mat: Material, xfs: Array[Transform3D], cast_shadow: bool = false) -> void:
	if xfs.is_empty():
		return
	var mm: MultiMesh = _make_dyn_mmi(parent, mesh, mat, xfs.size(), false, cast_shadow)
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])



# ==============================================================================
# 发布会人群与道具动效（自上层脚本上移：基类需可被子类与父层共同解析）
# ==============================================================================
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



# ==============================================================================
# 发布会人群与道具动效（自上层脚本上移：基类需可被子类与父层共同解析）
# ==============================================================================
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



# ==============================================================================
# 巡航飞艇广告视觉同步（自上层脚本上移：基类需可被子类与父层共同解析）
# ==============================================================================
func _ad_brand_short_text() -> String:
	if state == null:
		return "品牌广告"
	var slogan: String = String(_ad_summary.get("company_ad_slogan", "")).strip_edges()
	if not slogan.is_empty() and int(_ad_summary.get("company_ad_tier", 0)) > 0:
		return slogan.left(16)
	var co_t: int = int(_ad_summary.get("company_ad_tier", 0))
	if co_t > 0:
		return state.company_name.left(8)
	var feat_nm: String = String(_ad_summary.get("featured_name", "")).strip_edges()
	if not feat_nm.is_empty():
		return feat_nm.left(9)
	return state.company_name.left(8)


func _ensure_ad_beam_resources() -> void:
	if _mat_launch_beam == null:
		# 纵向羽化渐隐体积光贴图：两端完全归零，彻底消除生硬塑料锥边
		var bw_i: int = 8
		var bh_i: int = 64
		var bimg: Image = Image.create(bw_i, bh_i, false, Image.FORMAT_RGBA8)
		for by_i in range(bh_i):
			var v: float = float(by_i) / float(bh_i - 1)
			var fade: float = pow(sin(v * PI), 1.75) * (0.45 + 0.55 * (1.0 - v))
			var col_b: Color = Color(1.0, 0.94, 0.76, clampf(fade * 0.14, 0.0, 0.16))
			for bx_i in range(bw_i):
				bimg.set_pixel(bx_i, by_i, col_b)
		var btex: ImageTexture = ImageTexture.create_from_image(bimg)
		_mat_launch_beam = StandardMaterial3D.new()
		_mat_launch_beam.albedo_texture = btex
		_mat_launch_beam.albedo_color = Color(1.0, 0.95, 0.80, 1.0)
		_mat_launch_beam.emission_enabled = true
		_mat_launch_beam.emission = Color("#F5E2AC")
		_mat_launch_beam.emission_energy_multiplier = 0.55
		_mat_launch_beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_launch_beam.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mat_launch_beam.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_launch_beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if _mesh_launch_beam_cone == null:
		_mesh_launch_beam_cone = CylinderMesh.new()
		_mesh_launch_beam_cone.top_radius = 1.75
		_mesh_launch_beam_cone.bottom_radius = 0.28
		_mesh_launch_beam_cone.height = 20.0
		_mesh_launch_beam_cone.radial_segments = 16
		_mesh_launch_beam_cone.cap_top = false
		_mesh_launch_beam_cone.cap_bottom = false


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
	if _airship_hull_mesh != null:
		var target_hull_mat: Material = _mat_airship_gold if ad_airship else _mat_airship_idle
		if target_hull_mat != null:
			_airship_hull_mesh.material_override = target_hull_mat
	if _airship_spotlight != null:
		_airship_spotlight.visible = ad_airship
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
		# 关闭裸白浮空 3D 大字避免压住 2D 蓝金铭牌与顶部 HUD（悬停提示与单测仍读 _airship_ad_text）
		_airship_sky_lbl.visible = false



# ==============================================================================
# 行道树合批（自上层脚本上移：基类需可被子类与父层共同解析）
# ==============================================================================
func _scatter_lot_trees(parent: Node3D, pts: Array) -> void:
	# 千人小镇式行道树：石材树池 + 土壤面 + 树干 + 4 簇环形 + 1 簇顶冠扰动二十面体树冠（实例色差）+ 树下接触暗影，全部合批
	var palette: Array[Color] = [Color("#547849"), Color("#5E8250"), Color("#486B41"), Color("#678A56"), Color("#51724A"), Color("#5B7D4E")]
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
