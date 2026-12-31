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
	_sync_landmark_to_lot()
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
	active_city = state.active_city if (state != null and state.sv_opened and state.active_city == "sv") else "zgc"
	_sync_landmark_to_lot()
	set_selected_landmark(-1)
	set_hovered_landmark(-1)
	set_event_landmarks([])
	_last_build_sig = ""
	rebuild_buildings_if_needed(true)


func set_city(city_id: String) -> void:
	_apply_city_swap(city_id)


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
	_switch_filter_layer(fkey)


var _high_detail: bool = true


# 共享网格只在跨过距离阈值时切换，避免缩放临界点反复上传几何体。
func _sync_mesh_detail() -> void:
	var near_detail := _high_detail and cam_dist < (320.0 if _near_detail else 280.0)
	if _near_detail == near_detail or _unit_sphere_mesh == null:
		return
	_near_detail = near_detail
	_sync_canopy_detail(near_detail)
	_unit_sphere_mesh.radial_segments = 20 if near_detail else 10
	_unit_sphere_mesh.rings = 12 if near_detail else 5
	_unit_cyl_mesh.radial_segments = 28 if near_detail else 16
	if _sun != null:
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if near_detail and not OS.has_feature("mobile") else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_shadow_fit_far = -1.0


func set_graphics_quality(tier: String, mobile := AudioSynth.is_mobile_platform()) -> void:
	_high_detail = tier == "high"
	_sim_quality_tier = tier
	_traffic_dt_accum = 0.0
	_sync_mesh_detail()
	var is_low: bool = (tier == "low")
	if _sun != null:
		_sun.shadow_enabled = not is_low
		# 手机标准档只绘制一次阴影，减少全景拖动时的重复提交。
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if mobile and tier == "medium" else (
			DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if _near_detail and not mobile else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	if _env != null:
		_env.glow_enabled = not is_low
	if _sky_mat != null:
		var clouds_off := is_low or OS.get_environment("ZGC_SKY_CLOUDS_OFF").strip_edges() == "1"
		_sky_mat.set_shader_parameter("u_clouds_enabled", 0.0 if clouds_off else 1.0)
	_shadow_fit_far = -1.0
	_update_shadow_fit()


func get_landmark_lot_center(lm_id: int) -> Vector3:
	if _landmark_boxes.has(lm_id):
		return (_landmark_boxes[lm_id] as Dictionary)["center"]
	if _landmark_to_lot.has(lm_id):
		return _lot_center(int(_landmark_to_lot[lm_id]))
	return Vector3.ZERO


func set_camera_preset(preset: String, smooth: bool = true) -> void:
	var key: String = preset if CAMERA_PRESETS.has(preset) else "overview"
	var p: Dictionary = MaquetteSvParams.resolve_sv_preset(preset) if active_city == "sv" else (CAMERA_PRESETS[key] as Dictionary)
	_goal_target = p["target"]
	_goal_yaw = float(p["yaw"])
	_goal_pitch = float(p["pitch"])
	_goal_dist = float(p["dist"])
	_camera_level_key = preset if (active_city == "sv" and MaquetteSvParams.SV_CAMERA_PRESETS.has(preset)) else key
	_camera_focus_active = false
	if not smooth:
		_snap_camera_to_goal()


func get_camera_level() -> String:
	if _camera_focus_active:
		return "focus"
	if active_city == "sv":
		return String(MaquetteSvParams.resolve_sv_preset(_camera_level_key).get("level", "free")) if not _camera_level_key.is_empty() else "free"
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


# 触摸坐标以 3D 视口像素计。让手指下方的地面点跟着指尖移动，捏合中心不漂移。
func move_touch_camera(previous: Vector2, current: Vector2, factor: float) -> void:
	if camera == null:
		return
	var from_ray := camera.project_ray_normal(previous)
	var to_ray := camera.project_ray_normal(current)
	var next_dist := clampf(cam_dist * factor, 72.0, 1080.0)
	var altitude := camera.global_position.y - cam_target.y
	var offset := camera.global_position - cam_target
	# 贴近地平线时射线近乎平行，限制交点距离，避免轻扫跨过整张地图。
	var before := offset + from_ray * (altitude / maxf(-from_ray.y, 0.18))
	var after := (offset + to_ray * (altitude / maxf(-to_ray.y, 0.18))) * (next_dist / cam_dist)
	var shift := before - after
	cam_target.x = clampf(cam_target.x + shift.x, -435.0, 435.0)
	cam_target.z = clampf(cam_target.z + shift.z, -485.0, 245.0)
	cam_dist = next_dist
	_goal_target = cam_target
	_goal_dist = cam_dist
	_goal_yaw = cam_yaw
	_goal_pitch = cam_pitch
	_camera_level_key = ""
	_camera_focus_active = false
	_apply_camera_immediate()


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
	# 交通时间分片在 traffic 模块内完成；水面、飞艇、摩天轮和事件环保持每帧动画。
	_step_background_traffic(delta, anim_time)
	_step_fountain_and_airship(anim_time, night_intensity)
	var pulse_s: float = 1.0 + 0.009 * sin(anim_time * 3.6)
	if _highlight_ring != null and _highlight_ring.visible:
		_highlight_ring.scale = Vector3(pulse_s, 1.0, pulse_s)
	# 悬停环保持静止（只读提示，不与选中环抢注意力）；事件环用更慢的呼吸脉动区分两者
	var ev_pulse: float = 1.0 + 0.016 * sin(anim_time * 2.4)
	for er_i in _event_rings:
		if er_i != null and er_i.visible:
			er_i.scale = Vector3(ev_pulse, 1.0, ev_pulse)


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


func has_campaign_signs() -> bool:
	return not _ad_surfaces.is_empty()


func get_map_label_anchors(campaign_only: bool = false) -> Array[Dictionary]:
	# 仅相机移动时复用地块与岛屿信息，仍每帧按新视角投影。
	if _anchor_cache.has(campaign_only):
		return _anchor_cache[campaign_only]
	var out: Array[Dictionary] = []
	_anchor_cache[campaign_only] = out
	if campaign_only:
		for anchor in _map_label_anchors:
			if anchor.has("spot") and anchor.kind == "ad_banner":
				out.append(anchor)
		return out
	var bit := int(FILTER_BITS.get(_active_filter, 0))
	if bit == 0:
		out.append_array(_map_label_anchors)
	else:
		for anchor in _map_label_anchors:
			if (int(anchor.get("filter_mask", ALWAYS_VISIBLE)) & bit) != 0:
				out.append(anchor)
	var ey: int = _era_year()
	if active_city == "sv":
		out.append_array(MaquetteSvParams.sv_static_label_anchors())
		return out
	var island_vac_counts: Dictionary = {}
	if data != null and state != null:
		for lm_i in data.landmarks:
			var ik_l: String = String(lm_i.get("expansion_island", ""))
			if ik_l.is_empty():
				continue
			var lid_i: int = int(lm_i.get("id", -1))
			if EstateSim.is_vacant_plot(lm_i) and EstateSim.is_landmark_open(lm_i, ey) and EstateSim.get_site_by_landmark(state, lid_i).is_empty():
				island_vac_counts[ik_l] = int(island_vac_counts.get(ik_l, 0)) + 1
	for sa in _static_label_anchors:
		if sa.has("island_key"):
			var copy_sa: Dictionary = sa.duplicate()
			var ik_s: String = String(sa.get("island_key", ""))
			var oy_s: int = int(sa.get("open_year", 1992))
			var locked_s: bool = ey < oy_s
			var vac_n: int = int(island_vac_counts.get(ik_s, 0))
			copy_sa["island_locked"] = locked_s
			copy_sa["island_vacant_count"] = vac_n
			if locked_s:
				copy_sa["tag"] = "%d年开放" % oy_s
				copy_sa["sub"] = String(sa["sub_84"]) if ey < 1995 else ("预计 %d 年跨桥通车 · 储备规划中" % oy_s)
			else:
				copy_sa["tag"] = ("%d空地可拍" % vac_n) if vac_n > 0 else "已开放"
				copy_sa["sub"] = String(sa["sub_84"]) if ey < 1995 else (String(sa["sub_95"]) if ey < 2014 else String(sa["sub"]))
			out.append(copy_sa)
		elif sa.has("sub_84"):
			var copy_sa2: Dictionary = sa.duplicate()
			copy_sa2["sub"] = String(sa["sub_84"]) if ey < 1995 else (String(sa["sub_95"]) if ey < 2014 else String(sa["sub"]))
			out.append(copy_sa2)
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
	_sync_mesh_detail()
	_update_shadow_fit()


