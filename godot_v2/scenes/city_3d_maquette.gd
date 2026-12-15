class_name City3DMaquette
extends "res://scenes/maquette/maquette_traffic.gd"

# V2.8 真 3D 云海多岛沙盘顶层控制器（48 街区：核心中关村主岛 + 五道口科研岛 + 上地信息产业岛 + 永丰智造新城岛）
# 底层实现已模块化拆分至 res://scenes/maquette/ 五层架构（core / materials / terrain / buildings / traffic）


# V2.9 镜头预设表：key 为内部标识，label 为玩家可见名称，level 为镜头层级（全景/区域/街景/顶视）。
# 数值与原 set_camera_preset 的 match 分支逐项一致，仅把散落字面量集中成表，便于 UI 命名与层级提示。
const CAMERA_PRESETS: Dictionary = {
	"overview": {"target": Vector3(0.0, 26.0, -64.0), "yaw": -0.56, "pitch": 0.455, "dist": 920.0, "level": "overview", "label": "群岛全景"},
	"archipelago": {"target": Vector3(0.0, 14.0, -58.0), "yaw": -0.56, "pitch": 0.55, "dist": 625.0, "level": "overview", "label": "群岛"},
	"core": {"target": Vector3(0.0, 18.0, -18.0), "yaw": -0.58, "pitch": 0.50, "dist": 445.0, "level": "region", "label": "中关村主岛"},
	"wudaokou": {"target": Vector3(308.0, 14.0, -40.0), "yaw": -0.52, "pitch": 0.48, "dist": 285.0, "level": "region", "label": "五道口科研岛"},
	"shangdi": {"target": Vector3(0.0, 14.0, -372.0), "yaw": -0.35, "pitch": 0.48, "dist": 290.0, "level": "region", "label": "上地信息产业岛"},
	"yongfeng": {"target": Vector3(-308.0, 14.0, 40.0), "yaw": 0.52, "pitch": 0.48, "dist": 285.0, "level": "region", "label": "永丰智造新城"},
	"top": {"target": Vector3(0.0, 4.0, -45.0), "yaw": -0.05, "pitch": 1.22, "dist": 600.0, "level": "top", "label": "顶视图"},
	"low": {"target": Vector3(0.0, 22.0, -30.0), "yaw": -0.18, "pitch": 0.26, "dist": 248.0, "level": "street", "label": "低角度"},
	"street": {"target": Vector3(0.0, 5.0, -96.0), "yaw": -0.14, "pitch": 0.30, "dist": 90.0, "level": "street", "label": "街景"},
}

# 当前镜头层级追踪：预设镜头记 key，选中聚焦记 focus，玩家手动平移/旋转/缩放后记 free
var _camera_level_key: String = "overview"
var _camera_focus_active: bool = false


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


func get_inline_shaders() -> Dictionary:
	return {
		"sky": _sky_shader,
		"water": _water_shader,
		"waterfall": _waterfall_shader,
		"window_lit": _lit_shader,
		"lattice": _lattice_shader,
		"ferris_chaser": _ferris_shader,
		"contact_ao": _ao_shader,
		"selection_ring": _selection_ring_shader,
		"curved_led": _curved_led_shader,
	}


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state
	_active_filter = "all"
	set_selected_landmark(-1)
	set_hovered_landmark(-1)
	set_event_landmarks([])
	_last_build_sig = ""
	rebuild_buildings_if_needed(true)


func set_event_landmarks(ids: Array) -> void:
	# P0 事件地标高亮（朱砂红环）：由 CityMapView 在月结时按 landmark_opened 事件下发
	_event_ids = ids.duplicate()
	_update_event_rings(_event_ids)


func set_selected_landmark(lm_id: int) -> void:
	_selected_id = lm_id
	_update_ring_transform(_highlight_ring, _selected_id, 0.86)


func set_hovered_landmark(lm_id: int) -> void:
	if _hovered_id == lm_id:
		return
	_hovered_id = lm_id
	_update_ring_transform(_hover_ring, _hovered_id, 0.80)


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
	# 未知 key 一律回退到默认全景（对照设计稿 #31 的定稿主界面构图：机位拉远压低，
	# 让核心主岛与三座跨桥副岛同时入画，并露出浮岛悬崖与云海层次）
	var key: String = preset if CAMERA_PRESETS.has(preset) else "overview"
	var p: Dictionary = CAMERA_PRESETS[key]
	_goal_target = p["target"]
	_goal_yaw = float(p["yaw"])
	_goal_pitch = float(p["pitch"])
	_goal_dist = float(p["dist"])
	_camera_level_key = key
	_camera_focus_active = false
	if not smooth:
		_snap_camera_to_goal()


func get_camera_level() -> String:
	# 供 HUD 显示当前镜头层级：overview / region / street / top / focus（选中聚焦）/ free（玩家手动移动后）
	if _camera_focus_active:
		return "focus"
	if _camera_level_key.is_empty() or not CAMERA_PRESETS.has(_camera_level_key):
		return "free"
	return String((CAMERA_PRESETS[_camera_level_key] as Dictionary)["level"])


func get_camera_preset_key() -> String:
	return _camera_level_key


func get_camera_level_label() -> String:
	var lv: String = get_camera_level()
	match lv:
		"overview":
			return "全景"
		"region":
			return "区域"
		"street":
			return "街景"
		"top":
			return "顶视"
		"focus":
			return "聚焦"
	return "自由"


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
			_camera_level_key = ""
			_camera_focus_active = true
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
	_goal_dist = clampf(dist, 85.0, 960.0)
	_camera_level_key = ""
	_camera_focus_active = true
	if not smooth:
		_snap_camera_to_goal()


func pan_keyboard(right_input: float, fwd_input: float, yaw_input: float, delta: float) -> void:
	if absf(yaw_input) > 0.001:
		_goal_yaw += yaw_input * 1.35 * delta
		_camera_level_key = ""
		_camera_focus_active = false
	if absf(right_input) > 0.001 or absf(fwd_input) > 0.001:
		var spd: float = clampf(cam_dist * 0.42, 85.0, 220.0) * delta
		var fwd: Vector3 = Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
		var right: Vector3 = Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
		_goal_target += (right * right_input + fwd * fwd_input) * spd
		_goal_target.x = clampf(_goal_target.x, -435.0, 435.0)
		_goal_target.z = clampf(_goal_target.z, -485.0, 245.0)
		_camera_level_key = ""
		_camera_focus_active = false


func orbit_by(dx: float, dy: float) -> void:
	_goal_yaw -= dx * 0.0062
	_goal_pitch = clampf(_goal_pitch + dy * 0.0052, 0.20, 1.32)
	_camera_level_key = ""
	_camera_focus_active = false
	cam_yaw = _goal_yaw
	cam_pitch = _goal_pitch
	_apply_camera_immediate()


func pan_by(dx: float, dy: float) -> void:
	var fwd: Vector3 = Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var right: Vector3 = Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	var scale: float = cam_dist * 0.00145
	_goal_target += (-right * dx + fwd * dy) * scale
	_goal_target.x = clampf(_goal_target.x, -435.0, 435.0)
	_goal_target.z = clampf(_goal_target.z, -485.0, 245.0)
	_camera_level_key = ""
	_camera_focus_active = false
	cam_target = _goal_target
	_apply_camera_immediate()


func zoom_by(factor: float) -> void:
	_goal_dist = clampf(_goal_dist * factor, 72.0, 1080.0)
	_camera_level_key = ""
	_camera_focus_active = false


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
	var pulse_s: float = 1.0 + 0.009 * sin(anim_time * 3.6)
	if _highlight_ring != null and _highlight_ring.visible:
		_highlight_ring.scale = Vector3(pulse_s, 1.0, pulse_s)
	# 悬停环保持静止（只读提示，不与选中环抢注意力）；事件环用更慢的呼吸脉动区分两者
	var ev_pulse: float = 1.0 + 0.016 * sin(anim_time * 2.4)
	for er_i in _event_rings:
		if er_i != null and er_i.visible:
			er_i.scale = Vector3(ev_pulse, 1.0, ev_pulse)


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
	var ey: int = _era_year()
	for sa in _static_label_anchors:
		if sa.has("sub_84"):
			var copy_sa: Dictionary = sa.duplicate()
			copy_sa["sub"] = String(sa["sub_84"]) if ey < 1995 else (String(sa["sub_95"]) if ey < 2014 else String(sa["sub"]))
			out.append(copy_sa)
		else:
			out.append(sa)
	return out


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


