extends "res://scenes/maquette/maquette_buildings.gd"

# 3D 城市沙盘活城交通层（主岛 32 辆零碰撞车流 + 12 辆跨云大桥穿梭车流 + 48 行人 + 巡航飞艇）
var _veh_arr_ns: PackedByteArray = PackedByteArray()
var _veh_arr_hide: PackedByteArray = PackedByteArray()
var _veh_arr_dir: PackedFloat32Array = PackedFloat32Array()
var _veh_arr_axis: PackedFloat32Array = PackedFloat32Array()
var _veh_arr_off: PackedFloat32Array = PackedFloat32Array()
var _veh_arr_t: PackedFloat32Array = PackedFloat32Array()
var _veh_arr_spd: PackedFloat32Array = PackedFloat32Array()
var _veh_arr_cspd: PackedFloat32Array = PackedFloat32Array()
var _veh_arr_hl: PackedFloat32Array = PackedFloat32Array()
var _veh_arr_hw: PackedFloat32Array = PackedFloat32Array()
var _veh_arr_lim: PackedFloat32Array = PackedFloat32Array()
var _veh_hide_era: int = -1
var _veh_hide_count: int = -1
# 低画质档的背景交通时间分片：只在 low 档以 30Hz 更新车辆与行人，减少弱设备上的每帧 GDScript 提交。
# 中/高画质保持原有逐帧更新；累计 delta 保证低速/位置轨迹与逐帧一致。
var _sim_quality_tier: String = "high"
var _traffic_dt_accum: float = 0.0

static var _SC_BODY: Basis = Basis.from_scale(Vector3(0.76, 1.04, 0.42))
static var _SC_HEAD: Basis = Basis.from_scale(Vector3(0.58, 0.64, 0.56))
static var _SC_HAIR: Basis = Basis.from_scale(Vector3(0.64, 0.48, 0.62))
static var _SC_LEG: Basis = Basis.from_scale(Vector3(0.26, 1.08, 0.28))
static var _SC_ARM: Basis = Basis.from_scale(Vector3(0.21, 0.90, 0.22))
static var _SC_SHIN: Basis = Basis.from_scale(Vector3(0.24, 0.72, 0.26))
static var _SC_PROP: Basis = Basis.from_scale(Vector3(0.14, 0.44, 0.56))
static var _SC_SHADOW_SIT: Basis = Basis.from_scale(Vector3(0.95, 0.04, 0.95))
static var _SC_SHADOW_BIKE: Basis = Basis.from_scale(Vector3(0.92, 0.04, 2.25))
static var _SC_SHADOW_WALK: Basis = Basis.from_scale(Vector3(1.06, 0.04, 1.06))
static var _ZERO_XF: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)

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
	_init_drones()
	_sync_traffic_era()
	_step_vehicles(0.0)
	_step_pedestrians(0.0)
	_init_bridge_vehicles()


func _sync_traffic_era() -> void:
	# 按 4 时代演进实时更新车队涂装、居民服饰色板、中关村单车（80s 凤凰黑绿 -> 2014+ 共享单车彩车）与低空无人机显隐
	var era_idx: int = _map_era()
	var dec_era: int = _city_decade_era()
	if _veh_body_mm != null and not _vehicles.is_empty():
		var pal_84: Array[Color] = [
			Color("#6B8468"), Color("#3A76A8"), Color("#D6C69C"),
			Color("#964E48"), Color("#647482"), Color("#DCD5C2"),
		]
		var pal_93: Array[Color] = [
			Color("#EEF3F8"), Color("#2B7CB3"), Color("#F2C94C"),
			Color("#C95B48"), Color("#5C7388"), Color("#E6EAEF"),
		]
		var pal_03: Array[Color] = [
			Color("#F4F8FB"), Color("#1E88A8"), Color("#E6B43C"),
			Color("#D66853"), Color("#3A4F63"), Color("#DCE5EE"),
		]
		var pal_14: Array[Color] = [
			Color("#F6FAFE"), Color("#1E689A"), Color("#4CC5F0"),
			Color("#C6D4E2"), Color("#DFC285"), Color("#E4F3FC"),
		]
		var pals: Array = [pal_84, pal_93, pal_03, pal_14]
		var pal: Array[Color] = pals[clampi(dec_era, 0, 3)]
		for vi in range(_vehicles.size()):
			var v: Dictionary = _vehicles[vi]
			var i: int = int(v["idx"])
			var is_bus: bool = int(v["bus_idx"]) >= 0
			var is_taxi: bool = int(v["taxi_idx"]) >= 0
			var col_b: Color = pal[1] if is_bus else (pal[2] if is_taxi else pal[i % pal.size()])
			_veh_body_mm.set_instance_color(i, col_b)
		if _bridge_veh_body_mm != null and not _bridge_vehicles.is_empty():
			for bi in range(_bridge_vehicles.size()):
				_bridge_veh_body_mm.set_instance_color(bi, pal[bi % pal.size()])
	if _ped_body_mm != null and _ped_arm_l_mm != null and _ped_arm_r_mm != null:
		# 居民服饰四时代变迁：80s 蓝绿工装 -> 90s 商旅西装 -> 00s 现代通勤 -> 10s-20s 科创潮服
		var coats_84: Array[Color] = [Color("#2B4962"), Color("#4B6448"), Color("#6E6A58"), Color("#3E5469"), Color("#8C6D4C"), Color("#4A5D5E")]
		var coats_93: Array[Color] = [Color("#2E485E"), Color("#B9634B"), Color("#3B7A75"), Color("#C59142"), Color("#4D6B57"), Color("#7E5A68")]
		var coats_03: Array[Color] = [Color("#365470"), Color("#E6DFD1"), Color("#2E7D87"), Color("#C86452"), Color("#56667A"), Color("#D4A14C")]
		var coats_14: Array[Color] = [Color("#E9EEF4"), Color("#3B82A6"), Color("#3AA688"), Color("#475569"), Color("#59B8D8"), Color("#E2C686")]
		var coat_pals: Array = [coats_84, coats_93, coats_03, coats_14]
		var cp_sel: Array[Color] = coat_pals[clampi(dec_era, 0, 3)]
		var total_p: int = _ped_body_mm.instance_count
		for ri in range(total_p):
			var c_coat: Color = cp_sel[(ri * 3 + (ri / 5)) % cp_sel.size()]
			var c_arm: Color = c_coat.darkened(0.06)
			_ped_body_mm.set_instance_color(ri, c_coat)
			_ped_arm_l_mm.set_instance_color(ri, c_arm)
			_ped_arm_r_mm.set_instance_color(ri, c_arm)
	if _bike_frame_mm != null and not _cyclists.is_empty():
		var bikes_84: Array[Color] = [Color("#20262A"), Color("#23493B"), Color("#2C3E4A"), Color("#33383C")]
		var bikes_03: Array[Color] = [Color("#3C627A"), Color("#8E4239"), Color("#2F5A4B"), Color("#C9A255")]
		var bikes_14: Array[Color] = [Color("#FACC15"), Color("#38BDF8"), Color("#34D399"), Color("#FB923C")]
		var bpal: Array[Color] = bikes_84 if dec_era <= 1 else (bikes_03 if dec_era == 2 else bikes_14)
		for ci in range(_cyclists.size()):
			var bcol: Color = bpal[ci % bpal.size()]
			_bike_frame_mm.set_instance_color(ci * 2, bcol)
			_bike_frame_mm.set_instance_color(ci * 2 + 1, bcol)
	if _drone_body_mmi != null:
		_drone_body_mmi.visible = (era_idx >= 2)
	if _drone_glow_mmi != null:
		_drone_glow_mmi.visible = (era_idx >= 2)


func _init_drones() -> void:
	# 2020+ 智算未来城低空自主巡航无人机群（8 架合批为 2 个 MultiMesh，仅 +2 Draw Calls）
	_drones.clear()
	if _vehicles_root == null:
		return
	var drone_cnt: int = 8
	_drone_body_mm = _make_dyn_mmi(_vehicles_root, _unit_box_mesh, _mat_trim_light, drone_cnt, false, false)
	_drone_body_mmi = _vehicles_root.get_child(_vehicles_root.get_child_count() - 1) as MultiMeshInstance3D
	_drone_glow_mm = _make_dyn_mmi(_vehicles_root, _unit_sphere_mesh, _mat_canal_rim, drone_cnt, false, false)
	_drone_glow_mmi = _vehicles_root.get_child(_vehicles_root.get_child_count() - 1) as MultiMeshInstance3D
	var drone_routes: Array = [
		{"cx": 0.0, "cz": -40.0, "rx": 115.0, "rz": 165.0, "alt": 38.0, "spd": 0.34, "ph": 0.0},
		{"cx": 0.0, "cz": 40.0, "rx": 92.0, "rz": 135.0, "alt": 46.0, "spd": -0.28, "ph": 1.4},
		{"cx": 140.0, "cz": -60.0, "rx": 145.0, "rz": 95.0, "alt": 34.0, "spd": 0.31, "ph": 2.6},
		{"cx": -130.0, "cz": 20.0, "rx": 140.0, "rz": 105.0, "alt": 40.0, "spd": -0.26, "ph": 3.8},
		{"cx": 0.0, "cz": -210.0, "rx": 120.0, "rz": 140.0, "alt": 42.0, "spd": 0.30, "ph": 4.9},
		{"cx": 30.0, "cz": 10.0, "rx": 65.0, "rz": 120.0, "alt": 31.0, "spd": -0.38, "ph": 5.5},
		{"cx": -60.0, "cz": -90.0, "rx": 90.0, "rz": 80.0, "alt": 49.0, "spd": 0.33, "ph": 0.9},
		{"cx": 85.0, "cz": 75.0, "rx": 88.0, "rz": 92.0, "alt": 36.0, "spd": -0.32, "ph": 2.1},
	]
	for di in range(drone_cnt):
		_drones.append(drone_routes[di] as Dictionary)
	var show_d: bool = _map_era() >= 2
	_drone_body_mmi.visible = show_d
	_drone_glow_mmi.visible = show_d
	_step_drones(0.0)


func _step_drones(t: float) -> void:
	if _drone_body_mm == null or _drone_glow_mm == null or _drones.is_empty():
		return
	if _drone_body_mmi != null and not _drone_body_mmi.visible:
		return
	var body_sc: Basis = Basis.from_scale(Vector3(2.4, 0.42, 2.4))
	var glow_sc: Basis = Basis.from_scale(Vector3(0.85, 0.42, 0.85))
	for di in range(_drones.size()):
		var dr: Dictionary = _drones[di]
		var ang: float = t * float(dr["spd"]) + float(dr["ph"])
		var rx: float = float(dr["rx"])
		var rz: float = float(dr["rz"])
		var px: float = float(dr["cx"]) + cos(ang) * rx
		var pz: float = float(dr["cz"]) + sin(ang) * rz
		var py: float = float(dr["alt"]) + sin(t * 1.6 + float(di)) * 2.2
		var vx: float = -sin(ang) * rx * float(dr["spd"])
		var vz: float = cos(ang) * rz * float(dr["spd"])
		var yaw: float = atan2(vx, vz)
		var rot_b: Basis = Basis(Vector3.UP, yaw)
		_drone_body_mm.set_instance_transform(di, Transform3D(rot_b * body_sc, Vector3(px, py, pz)))
		_drone_glow_mm.set_instance_transform(di, Transform3D(rot_b * glow_sc, Vector3(px, py - 0.32, pz)))

func get_living_city_stats() -> Dictionary:
	var launch_cnt: int = _launch_peds.size() if (_launch_ped_body_mmi != null and _launch_ped_body_mmi.visible) else 0
	var vis_veh: int = _vehicles.size() + _bridge_vehicles.size()
	if _map_era() == 0:
		vis_veh = 0
		for v_s in _vehicles:
			if not ((int(v_s["idx"]) % 2 == 1) and (int(v_s["bus_idx"]) < 0)):
				vis_veh += 1
		for bi_s in range(_bridge_vehicles.size()):
			if bi_s % 2 == 0:
				vis_veh += 1
	return {
		"vehicles": vis_veh,
		"walkers": _peds.size() + _street_peds.size(),
		"seated": _seated_peds.size(),
		"cyclists": _cyclists.size(),
		"launch_crowd": launch_cnt,
		"total_people": _peds.size() + _street_peds.size() + _seated_peds.size() + _cyclists.size() + launch_cnt,
	}

func get_airship_world_pos() -> Vector3:
	return _airship.global_position if _airship != null else Vector3.ZERO

func is_airship_ad_active() -> bool:
	return _airship != null and _airship.visible and bool(_ad_summary.get("has_airship", false))

func get_airship_ad_text() -> String:
	return _airship_ad_text

func _make_airship_label3d(font_sz: int, px_sz: float, is_billboard: bool = false, is_fixed: bool = false) -> Label3D:
	var lbl: Label3D = Label3D.new()
	lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	lbl.font = _get_sign_font()
	lbl.font_size = font_sz
	lbl.pixel_size = px_sz
	lbl.modulate = Color("#FFFDF6")
	lbl.outline_size = 4 if is_billboard else 5
	lbl.outline_modulate = Color("#0D1B2E")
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
	_mat_airship_idle = _make_simple_mat(Color("#E6E2D8"), 0.38, 0.12)
	_mat_airship_gold = _make_simple_mat(Color("#EFE2C4"), 0.26, 0.36)
	_mat_airship_gold.emission_enabled = true
	_mat_airship_gold.emission = Color("#D8B872")
	_mat_airship_gold.emission_energy_multiplier = 0.14
	hull.material_override = _mat_airship_idle
	_airship_hull_mesh = hull
	_airship.add_child(hull)
	_tbs(_airship, Vector3(7.25, 0.48, 6.8), Vector3(0.0, 0.0, 0.0), _mat_led_gold, false)
	# 双舷侧精致蓝金品牌广告屏（Opt1 深海蓝香槟金视觉）
	var ad_hull_mat: Material = _make_ad_campaign_material()
	_tbs(_airship, Vector3(0.22, 1.90, 8.6), Vector3(3.56, 0.08, 0.0), ad_hull_mat, false)
	_tbs(_airship, Vector3(0.22, 1.90, 8.6), Vector3(-3.56, 0.08, 0.0), ad_hull_mat, false)
	_airship_hull_lbl_r = _make_airship_label3d(30, 0.048, false, false)
	_airship_hull_lbl_r.position = Vector3(3.76, 0.10, 0.0)
	_airship_hull_lbl_r.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	_airship.add_child(_airship_hull_lbl_r)
	_airship_hull_lbl_l = _make_airship_label3d(30, 0.048, false, false)
	_airship_hull_lbl_l.position = Vector3(-3.76, 0.10, 0.0)
	_airship_hull_lbl_l.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	_airship.add_child(_airship_hull_lbl_l)
	# 尾部牵引轻盈蓝金空气动力广告尾旗（纤细比例随风轻摆）
	_airship_banner_node = Node3D.new()
	_airship_banner_node.position = Vector3(0.0, -0.20, -8.8)
	_airship_banner_node.visible = false
	_airship.add_child(_airship_banner_node)
	_tbs(_airship_banner_node, Vector3(0.09, 0.09, 3.6), Vector3(0.0, 0.95, -1.8), _mat_led_gold, false)
	_tbs(_airship_banner_node, Vector3(0.09, 0.09, 3.6), Vector3(0.0, -0.95, -1.8), _mat_led_gold, false)
	_tbs(_airship_banner_node, Vector3(0.18, 2.90, 14.8), Vector3(0.0, 0.0, -11.0), ad_hull_mat, false)
	_tbs(_airship_banner_node, Vector3(0.24, 0.18, 15.1), Vector3(0.0, 1.52, -11.0), _mat_led_gold, false)
	_tbs(_airship_banner_node, Vector3(0.24, 0.18, 15.1), Vector3(0.0, -1.52, -11.0), _mat_led_gold, false)
	_airship_banner_lbl_r = _make_airship_label3d(26, 0.044, false, false)
	_airship_banner_lbl_r.position = Vector3(0.18, 0.0, -11.0)
	_airship_banner_lbl_r.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	_airship_banner_node.add_child(_airship_banner_lbl_r)
	_airship_banner_lbl_l = _make_airship_label3d(26, 0.044, false, false)
	_airship_banner_lbl_l.position = Vector3(-0.18, 0.0, -11.0)
	_airship_banner_lbl_l.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	_airship_banner_node.add_child(_airship_banner_lbl_l)
	# 飞艇底部柔边羽化俯射光幕（3 档激活，去硬底盖+柔边渐隐）
	_ensure_ad_beam_resources()
	var ship_cone: CylinderMesh = CylinderMesh.new()
	ship_cone.top_radius = 1.1
	ship_cone.bottom_radius = 6.2
	ship_cone.height = 28.0
	ship_cone.radial_segments = 16
	ship_cone.cap_top = false
	ship_cone.cap_bottom = false
	_airship_spotlight = MeshInstance3D.new()
	_airship_spotlight.mesh = ship_cone
	_airship_spotlight.position = Vector3(0.0, -17.5, 0.0)
	_airship_spotlight.material_override = _mat_launch_beam
	_airship_spotlight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_airship_spotlight.visible = false
	_airship.add_child(_airship_spotlight)
	# 飞艇上方自适应尺寸空中标语（贴近艇顶且避开顶部 HUD 与尾部横幅）
	_airship_sky_lbl = _make_airship_label3d(26, 0.00028, true, true)
	_airship_sky_lbl.position = Vector3(0.0, 8.2, 1.5)
	_airship_sky_lbl.visible = false
	_airship.add_child(_airship_sky_lbl)
	# 十字形空气动力学尾翼稳定板 + 观光客舱窗带 + 底部航行灯
	_tbs(_airship, Vector3(5.8, 0.22, 2.6), Vector3(0.0, 0.0, -7.2), _mat_trim_bronze, false)
	_tbs(_airship, Vector3(0.22, 5.2, 2.6), Vector3(0.0, 0.0, -7.2), _mat_trim_bronze, false)
	_tbs(_airship, Vector3(1.6, 1.2, 4.2), Vector3(0.0, -3.5, 0.3), _mat_roof_slate, false)
	_tbs(_airship, Vector3(1.72, 0.42, 3.2), Vector3(0.0, -3.45, 0.3), _mat_lobby_glow, false)
	_tbs(_airship, Vector3(0.42, 0.42, 0.42), Vector3(0.0, -4.25, 0.3), _mat_beacon_red, false)
	_fx_root.add_child(_airship)

func _step_background_traffic(delta: float, anim_time: float) -> void:
	# 低画质档只把背景交通降到 30Hz；用累计 delta 保持速度、位置和首发人流轨迹不变。
	# 中/高画质仍逐帧更新。
	var traffic_dt: float = delta
	if _sim_quality_tier == "low":
		_traffic_dt_accum += delta
		if _traffic_dt_accum < (1.0 / 30.0):
			traffic_dt = -1.0
		else:
			traffic_dt = _traffic_dt_accum
			_traffic_dt_accum = 0.0
	if traffic_dt < 0.0:
		return
	_step_vehicles(traffic_dt)
	_step_pedestrians(traffic_dt)
	_step_launch_crowd_and_fx(traffic_dt, anim_time)


func _step_vehicles(delta: float) -> void:
	if _veh_body_mm == null:
		return
	var rot_0: Basis = Basis.IDENTITY
	var rot_pi: Basis = Basis(Vector3.UP, PI)
	var rot_p90: Basis = Basis(Vector3.UP, PI * 0.5)
	var rot_n90: Basis = Basis(Vector3.UP, -PI * 0.5)
	var dt_s: float = clampf(delta, 0.0, 0.06)
	var v_cnt: int = _vehicles.size()
	# O(N) 预提取类型化标量快照（复用实例级缓冲数组，零每帧分配）
	# 年代隐藏标记只在跨年代或车辆数变化时重算，避免每帧重复写同一份布尔数组。
	var era_now: int = _map_era()
	if era_now != _veh_hide_era or _veh_hide_count != v_cnt:
		_veh_hide_era = era_now
		_veh_hide_count = v_cnt
		if _veh_arr_hide.size() != v_cnt:
			_veh_arr_hide.resize(v_cnt)
		for kh in range(v_cnt):
			var vkh: Dictionary = _vehicles[kh]
			_veh_arr_hide[kh] = 1 if (era_now == 0 and (int(vkh["idx"]) % 2 == 1) and (int(vkh["bus_idx"]) < 0)) else 0
	var hidden_xf: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -200.0, 0.0))
	if dt_s > 0.0 and v_cnt > 0:
		if _veh_arr_ns.size() != v_cnt:
			_veh_arr_ns.resize(v_cnt)
			_veh_arr_dir.resize(v_cnt)
			_veh_arr_axis.resize(v_cnt)
			_veh_arr_off.resize(v_cnt)
			_veh_arr_t.resize(v_cnt)
			_veh_arr_spd.resize(v_cnt)
			_veh_arr_cspd.resize(v_cnt)
			_veh_arr_hl.resize(v_cnt)
			_veh_arr_hw.resize(v_cnt)
			_veh_arr_lim.resize(v_cnt)
		for k in range(v_cnt):
			var vk: Dictionary = _vehicles[k]
			_veh_arr_ns[k] = 1 if bool(vk["ns"]) else 0
			_veh_arr_dir[k] = float(vk["dir"])
			_veh_arr_axis[k] = float(vk["axis"])
			_veh_arr_off[k] = float(vk["off"])
			_veh_arr_t[k] = float(vk["t"])
			var bs_k: float = float(vk["speed"])
			_veh_arr_spd[k] = bs_k
			_veh_arr_cspd[k] = float(vk.get("cur_speed", bs_k))
			_veh_arr_hl[k] = float(vk.get("half_len", 2.2))
			_veh_arr_hw[k] = float(vk.get("half_w", 1.05))
			_veh_arr_lim[k] = float(vk["limit"])
	var arr_ns: PackedByteArray = _veh_arr_ns
	var arr_hide: PackedByteArray = _veh_arr_hide
	var arr_dir: PackedFloat32Array = _veh_arr_dir
	var arr_axis: PackedFloat32Array = _veh_arr_axis
	var arr_off: PackedFloat32Array = _veh_arr_off
	var arr_t: PackedFloat32Array = _veh_arr_t
	var arr_spd: PackedFloat32Array = _veh_arr_spd
	var arr_cspd: PackedFloat32Array = _veh_arr_cspd
	var arr_hl: PackedFloat32Array = _veh_arr_hl
	var arr_hw: PackedFloat32Array = _veh_arr_hw
	var arr_lim: PackedFloat32Array = _veh_arr_lim
	for vi in range(v_cnt):
		var v: Dictionary = _vehicles[vi]
		var i: int = int(v["idx"])
		var v_hidden: bool = (arr_hide[vi] == 1)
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
				# 可见车绝不为 1984 隐身车让行（杜绝空路口刹停）；隐身车仍避让真实车辆以防切年代显现时叠车
				if oi == vi or (not v_hidden and arr_hide[oi] == 1):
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
		if v_hidden:
			_veh_body_mm.set_instance_transform(i, hidden_xf)
			_veh_hl_mm.set_instance_transform(i, hidden_xf)
			_veh_tl_mm.set_instance_transform(i, hidden_xf)
			_veh_pool_mm.set_instance_transform(i, hidden_xf)
			var w_base_h: int = i * 4
			for wi_h in range(4):
				_veh_wheel_mm.set_instance_transform(w_base_h + wi_h, hidden_xf)
			var si_h: int = int(v["sedan_idx"])
			if si_h >= 0:
				_veh_cabin_mm.set_instance_transform(si_h, hidden_xf)
			var ti_h: int = int(v["taxi_idx"])
			if ti_h >= 0:
				_veh_taxi_sign_mm.set_instance_transform(ti_h, hidden_xf)
			continue
		var t_draw: float = float(v["t"])
		var car_xf: Transform3D
		if v_ns:
			car_xf = Transform3D(rot_0 if v_dir > 0.0 else rot_pi, Vector3(v_lane_coord, 0.22, t_draw))
		else:
			car_xf = Transform3D(rot_p90 if v_dir > 0.0 else rot_n90, Vector3(t_draw, 0.22, v_lane_coord))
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
	_step_bridge_vehicles(delta)

func _write_resident_pose(slot: int, base_p: Vector3, yaw: float, swing: float, bob: float, pose_mode: int, has_prop: bool) -> void:
	# pose_mode: 0=步行, 1=候车亭/长椅落座, 2=单车骑行
	var rot_y: Basis = Basis(Vector3.UP, yaw)

	if pose_mode == 1:
		# 落座姿态（端坐木椅 + 小腿自然垂直着地 + 轻微左右转头张望，消除斜直僵硬长腿）
		_ped_shadow_mm.set_instance_transform(slot, Transform3D(_SC_SHADOW_SIT, Vector3(base_p.x, base_p.y + 0.03, base_p.z)))
		_ped_leg_l_mm.set_instance_transform(slot, Transform3D(rot_y * _SC_SHIN, base_p + rot_y * Vector3(-0.19, 0.42, 0.34)))
		_ped_leg_r_mm.set_instance_transform(slot, Transform3D(rot_y * _SC_SHIN, base_p + rot_y * Vector3(0.19, 0.42, 0.34)))
		_ped_body_mm.set_instance_transform(slot, Transform3D(rot_y * _SC_BODY, base_p + rot_y * Vector3(0.0, 1.12, 0.04)))
		var arm_s: Basis = rot_y * Basis(Vector3.RIGHT, -0.42)
		_ped_arm_l_mm.set_instance_transform(slot, Transform3D(arm_s * _SC_ARM, base_p + rot_y * Vector3(-0.48, 1.50, 0.06) + arm_s * Vector3(0.0, -0.36, 0.0)))
		_ped_arm_r_mm.set_instance_transform(slot, Transform3D(arm_s * _SC_ARM, base_p + rot_y * Vector3(0.48, 1.50, 0.06) + arm_s * Vector3(0.0, -0.36, 0.0)))
		var head_rot: Basis = rot_y * Basis(Vector3.UP, swing * 0.24)
		_ped_head_mm.set_instance_transform(slot, Transform3D(head_rot * _SC_HEAD, base_p + rot_y * Vector3(0.0, 1.94, 0.06)))
		_ped_hair_mm.set_instance_transform(slot, Transform3D(head_rot * _SC_HAIR, base_p + rot_y * Vector3(0.0, 2.08, 0.01)))
		_ped_prop_mm.set_instance_transform(slot, _ZERO_XF)
		return

	if pose_mode == 2:
		# 骑行姿态（躯干前倾 + 双臂前伸握把 + 双腿交替踩踏）
		_ped_shadow_mm.set_instance_transform(slot, Transform3D(_SC_SHADOW_BIKE, Vector3(base_p.x, base_p.y + 0.04, base_p.z)))
		var leg_cl: Basis = rot_y * Basis(Vector3.RIGHT, -0.42 + swing * 0.48)
		var leg_cr: Basis = rot_y * Basis(Vector3.RIGHT, -0.42 - swing * 0.48)
		_ped_leg_l_mm.set_instance_transform(slot, Transform3D(leg_cl * _SC_LEG, base_p + rot_y * Vector3(-0.20, 1.18, -0.14) + leg_cl * Vector3(0.0, -0.48, 0.0)))
		_ped_leg_r_mm.set_instance_transform(slot, Transform3D(leg_cr * _SC_LEG, base_p + rot_y * Vector3(0.20, 1.18, -0.14) + leg_cr * Vector3(0.0, -0.48, 0.0)))
		var torso_c: Basis = rot_y * Basis(Vector3.RIGHT, 0.26)
		_ped_body_mm.set_instance_transform(slot, Transform3D(torso_c * _SC_BODY, base_p + rot_y * Vector3(0.0, 1.66 + bob, -0.02)))
		var arm_c: Basis = rot_y * Basis(Vector3.RIGHT, -0.96)
		_ped_arm_l_mm.set_instance_transform(slot, Transform3D(arm_c * _SC_ARM, base_p + rot_y * Vector3(-0.44, 2.00 + bob, 0.12) + arm_c * Vector3(0.0, -0.42, 0.0)))
		_ped_arm_r_mm.set_instance_transform(slot, Transform3D(arm_c * _SC_ARM, base_p + rot_y * Vector3(0.44, 2.00 + bob, 0.12) + arm_c * Vector3(0.0, -0.42, 0.0)))
		_ped_head_mm.set_instance_transform(slot, Transform3D(rot_y * _SC_HEAD, base_p + rot_y * Vector3(0.0, 2.44 + bob, 0.18)))
		_ped_hair_mm.set_instance_transform(slot, Transform3D(rot_y * _SC_HAIR, base_p + rot_y * Vector3(0.0, 2.58 + bob, 0.13)))
		_ped_prop_mm.set_instance_transform(slot, _ZERO_XF)
		return

	# 默认步行姿态（接触投影 + 异相摆腿 + 反向摆臂 + 选配公文包）
	_ped_shadow_mm.set_instance_transform(slot, Transform3D(_SC_SHADOW_WALK, Vector3(base_p.x, base_p.y + 0.03, base_p.z)))
	var leg_l: Basis = rot_y * Basis(Vector3.RIGHT, swing)
	var leg_r: Basis = rot_y * Basis(Vector3.RIGHT, -swing)
	_ped_leg_l_mm.set_instance_transform(slot, Transform3D(leg_l * _SC_LEG, base_p + rot_y * Vector3(-0.19, 1.10, 0.0) + leg_l * Vector3(0.0, -0.52, 0.0)))
	_ped_leg_r_mm.set_instance_transform(slot, Transform3D(leg_r * _SC_LEG, base_p + rot_y * Vector3(0.19, 1.10, 0.0) + leg_r * Vector3(0.0, -0.52, 0.0)))
	_ped_body_mm.set_instance_transform(slot, Transform3D(rot_y * _SC_BODY, base_p + rot_y * Vector3(0.0, 1.62 + bob, 0.0)))
	var arm_l: Basis = rot_y * Basis(Vector3.RIGHT, -swing * 0.78)
	var arm_r: Basis = rot_y * Basis(Vector3.RIGHT, 0.08 if has_prop else (swing * 0.78))
	_ped_arm_l_mm.set_instance_transform(slot, Transform3D(arm_l * _SC_ARM, base_p + rot_y * Vector3(-0.49, 2.04 + bob, 0.0) + arm_l * Vector3(0.0, -0.40, 0.0)))
	_ped_arm_r_mm.set_instance_transform(slot, Transform3D(arm_r * _SC_ARM, base_p + rot_y * Vector3(0.49, 2.04 + bob, 0.0) + arm_r * Vector3(0.0, -0.40, 0.0)))
	_ped_head_mm.set_instance_transform(slot, Transform3D(rot_y * _SC_HEAD, base_p + rot_y * Vector3(0.0, 2.46 + bob, 0.0)))
	_ped_hair_mm.set_instance_transform(slot, Transform3D(rot_y * _SC_HAIR, base_p + rot_y * Vector3(0.0, 2.60 + bob, -0.05)))
	if has_prop:
		_ped_prop_mm.set_instance_transform(slot, Transform3D(rot_y * _SC_PROP, base_p + rot_y * Vector3(0.56, 1.06 + bob, 0.06)))
	else:
		_ped_prop_mm.set_instance_transform(slot, _ZERO_XF)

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

	# 3. 12 位公交候车亭与沿河长椅落座居民（躯干/四肢仅首帧写入，后续每帧仅更新头部与发型微转）
	for qp in _seated_peds:
		var look_w: float = sin(_anim_t * 0.75 + float(qp["phase"]))
		var q_slot: int = int(qp["slot"])
		var q_pos: Vector3 = Vector3(float(qp["x"]), float(qp["y"]), float(qp["z"]))
		var q_yaw: float = float(qp["yaw"])
		if not bool(qp.get("inited", false)):
			qp["inited"] = true
			_write_resident_pose(q_slot, q_pos, q_yaw, look_w, 0.0, 1, false)
		else:
			var rot_yq: Basis = Basis(Vector3.UP, q_yaw)
			var head_rot_q: Basis = rot_yq * Basis(Vector3.UP, look_w * 0.24)
			_ped_head_mm.set_instance_transform(q_slot, Transform3D(head_rot_q * _SC_HEAD, q_pos + rot_yq * Vector3(0.0, 1.94, 0.06)))
			_ped_hair_mm.set_instance_transform(q_slot, Transform3D(head_rot_q * _SC_HAIR, q_pos + rot_yq * Vector3(0.0, 2.08, 0.01)))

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

func snap_airship_for_showcase() -> void:
	# 切到飞艇霸屏或定位广告区时，把鎏金飞艇立即拉至中轴运河南侧开放空域（避开顶部 HUD 与建筑铭牌，正侧身满幅展示艇体 + 尾标 + 金光柱）
	var target_ang: float = -0.68
	var base_ang: float = _last_anim_time * 0.16 + 0.65
	_airship_phase_offset = target_ang - base_ang
	_step_fountain_and_airship(_last_anim_time, _last_night_val)


func _step_fountain_and_airship(t: float, _night: float) -> void:
	_last_anim_time = t
	for i in range(_fountain_jets.size()):
		var jet: MeshInstance3D = _fountain_jets[i]
		var pulse: float = 0.82 + 0.24 * sin(t * 2.8 + float(i) * 0.7)
		jet.scale.y = pulse
	if _airship != null:
		var ad_ship: bool = bool(_ad_summary.get("has_airship", false))
		var ang: float = t * 0.16 + (_airship_phase_offset + 0.65 if ad_ship else 0.45)
		var rx: float = 52.0 if ad_ship else 82.0
		var rz: float = 48.0 if ad_ship else 96.0
		var alt_y: float = (66.0 + sin(t * 0.6) * 2.5) if ad_ship else (68.0 + sin(t * 0.6) * 3.0)
		var ax: float = cos(ang) * rx
		var az: float = sin(ang) * rz
		_airship.position = Vector3(ax, alt_y, az)
		_airship.rotation.y = atan2(-sin(ang) * rx, cos(ang) * rz)
		var sc_v: float = 1.56 if ad_ship else 1.12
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
		# 告别廉价彩虹迪厅循环：按年代固定克制灯色（1984 暖金 / 2000 晴蓝 / 2014+ 银青）配柔和呼吸
		var f_base: Color = Color("#FFD394")
		match _map_era():
			1: f_base = Color("#9CD2FA")
			2: f_base = Color("#6CE0DE")
		var f_pulse: float = 0.88 + 0.12 * sin(t * 1.4)
		_fountain_light.light_color = Color(f_base.r * f_pulse, f_base.g * f_pulse, f_base.b * f_pulse, 1.0)
	_step_drones(t)

func _init_bridge_vehicles() -> void:
	_bridge_vehicles.clear()
	if _vehicles_root == null:
		return
	var b_mesh: BoxMesh = BoxMesh.new()
	b_mesh.size = Vector3(1.85, 0.92, 3.8)
	var c_mesh: BoxMesh = BoxMesh.new()
	c_mesh.size = Vector3(1.55, 0.62, 1.95)
	var l_mesh: BoxMesh = BoxMesh.new()
	l_mesh.size = Vector3(0.32, 0.22, 0.14)
	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.vertex_color_use_as_albedo = true
	body_mat.roughness = 0.36
	body_mat.metallic = 0.18
	var cab_mat: StandardMaterial3D = _make_simple_mat(Color("#263542"), 0.18, 0.35)

	var routes: Array[Dictionary] = [
		# East Wudaokou Cloud Bridge (Z=-80, X in [98..314])
		{"ew": true, "axis": -80.0, "off": 2.4, "dir": 1.0, "min_t": 98.0, "max_t": 312.0, "spd": 25.0, "col": Color("#D89B3C")},
		{"ew": true, "axis": -80.0, "off": 2.4, "dir": 1.0, "min_t": 98.0, "max_t": 312.0, "spd": 25.0, "col": Color("#3C7088"), "phase": 0.5},
		{"ew": true, "axis": -80.0, "off": -2.4, "dir": -1.0, "min_t": 98.0, "max_t": 312.0, "spd": 24.0, "col": Color("#EAE3D2")},
		# West Yongfeng Cloud Bridge (Z=+40, X in [-314..-98])
		{"ew": true, "axis": 40.0, "off": 2.4, "dir": 1.0, "min_t": -312.0, "max_t": -98.0, "spd": 24.0, "col": Color("#487864")},
		{"ew": true, "axis": 40.0, "off": -2.4, "dir": -1.0, "min_t": -312.0, "max_t": -98.0, "spd": 26.0, "col": Color("#C2594B")},
		{"ew": true, "axis": 40.0, "off": -2.4, "dir": -1.0, "min_t": -312.0, "max_t": -98.0, "spd": 26.0, "col": Color("#D89B3C"), "phase": 0.5},
		# North Shangdi Twin Cloud Bridges (X=-96 and X=+96, Z in [-376..-162])
		{"ew": false, "axis": -96.0, "off": -2.4, "dir": -1.0, "min_t": -374.0, "max_t": -162.0, "spd": 26.0, "col": Color("#3F6D85")},
		{"ew": false, "axis": -96.0, "off": -2.4, "dir": -1.0, "min_t": -374.0, "max_t": -162.0, "spd": 26.0, "col": Color("#F0ECE1"), "phase": 0.5},
		{"ew": false, "axis": -96.0, "off": 2.4, "dir": 1.0, "min_t": -374.0, "max_t": -162.0, "spd": 25.0, "col": Color("#B88430")},
		{"ew": false, "axis": 96.0, "off": -2.4, "dir": -1.0, "min_t": -374.0, "max_t": -162.0, "spd": 25.0, "col": Color("#C2594B")},
		{"ew": false, "axis": 96.0, "off": 2.4, "dir": 1.0, "min_t": -374.0, "max_t": -162.0, "spd": 27.0, "col": Color("#3B6E5C")},
		{"ew": false, "axis": 96.0, "off": 2.4, "dir": 1.0, "min_t": -374.0, "max_t": -162.0, "spd": 27.0, "col": Color("#EAE3D2"), "phase": 0.5},
	]
	var cnt: int = routes.size()
	_bridge_veh_body_mm = _make_dyn_mmi(_vehicles_root, b_mesh, body_mat, cnt, true, true)
	_bridge_veh_cabin_mm = _make_dyn_mmi(_vehicles_root, c_mesh, cab_mat, cnt, false, false)
	_bridge_veh_hl_mm = _make_dyn_mmi(_vehicles_root, l_mesh, _mat_car_headlight, cnt * 2, false, false)
	_bridge_veh_tl_mm = _make_dyn_mmi(_vehicles_root, l_mesh, _mat_car_taillight, cnt * 2, false, false)

	for i in range(cnt):
		var rd: Dictionary = routes[i]
		var span: float = float(rd["max_t"]) - float(rd["min_t"])
		var ph: float = float(rd.get("phase", float(i) * 0.19))
		var t0: float = float(rd["min_t"]) + fposmod(ph, 1.0) * span
		_bridge_vehicles.append({
			"ew": bool(rd["ew"]),
			"axis": float(rd["axis"]),
			"off": float(rd["off"]),
			"dir": float(rd["dir"]),
			"min_t": float(rd["min_t"]),
			"max_t": float(rd["max_t"]),
			"spd": float(rd["spd"]),
			"t": t0,
		})
		_bridge_veh_body_mm.set_instance_color(i, rd["col"])
	_step_bridge_vehicles(0.0)

func _step_bridge_vehicles(delta: float) -> void:
	if _bridge_vehicles.is_empty() or _bridge_veh_body_mm == null:
		return
	var is_era0: bool = (_map_era() == 0)
	var hidden_xf: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -200.0, 0.0))
	for i in range(_bridge_vehicles.size()):
		if is_era0 and (i % 2 == 1):
			_bridge_veh_body_mm.set_instance_transform(i, hidden_xf)
			_bridge_veh_cabin_mm.set_instance_transform(i, hidden_xf)
			_bridge_veh_hl_mm.set_instance_transform(i * 2, hidden_xf)
			_bridge_veh_hl_mm.set_instance_transform(i * 2 + 1, hidden_xf)
			_bridge_veh_tl_mm.set_instance_transform(i * 2, hidden_xf)
			_bridge_veh_tl_mm.set_instance_transform(i * 2 + 1, hidden_xf)
			continue
		var bv: Dictionary = _bridge_vehicles[i]
		var min_t: float = float(bv["min_t"])
		var max_t: float = float(bv["max_t"])
		var span: float = maxf(1.0, max_t - min_t)
		var nt: float = float(bv["t"]) + float(bv["dir"]) * float(bv["spd"]) * delta
		if nt > max_t:
			nt = min_t + fposmod(nt - min_t, span)
		elif nt < min_t:
			nt = max_t - fposmod(max_t - nt, span)
		bv["t"] = nt
		var is_ew: bool = bool(bv["ew"])
		var d_sign: float = float(bv["dir"])
		var pos: Vector3 = Vector3(nt, 0.82, float(bv["axis"]) + float(bv["off"])) if is_ew else Vector3(float(bv["axis"]) + float(bv["off"]), 0.82, nt)
		var yaw: float = (PI * 0.5 if d_sign > 0.0 else -PI * 0.5) if is_ew else (0.0 if d_sign > 0.0 else PI)
		var bas: Basis = Basis(Vector3.UP, yaw)
		_bridge_veh_body_mm.set_instance_transform(i, Transform3D(bas, pos))
		_bridge_veh_cabin_mm.set_instance_transform(i, Transform3D(bas, pos + Vector3(0.0, 0.72, 0.0)))
		var fwd_v: Vector3 = bas.z * 1.92
		var side_v: Vector3 = bas.x * 0.58
		_bridge_veh_hl_mm.set_instance_transform(i * 2, Transform3D(bas, pos + fwd_v + side_v))
		_bridge_veh_hl_mm.set_instance_transform(i * 2 + 1, Transform3D(bas, pos + fwd_v - side_v))
		_bridge_veh_tl_mm.set_instance_transform(i * 2, Transform3D(bas, pos - fwd_v + side_v))
		_bridge_veh_tl_mm.set_instance_transform(i * 2 + 1, Transform3D(bas, pos - fwd_v - side_v))

