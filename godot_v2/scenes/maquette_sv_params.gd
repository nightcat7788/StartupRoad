class_name MaquetteSvParams
extends RefCounted

# v3.7 硅谷 36 地标 3D 沙盘参数表：48 街区映射 + 五分区建筑外观参数 + 湾区黄昏暖色光照（零裸 Hex）。

const LOT_TO_LANDMARK_SV: Array[int] = [
	# Core Bay Island (24 lots: 0..23) -> Palo Alto (8) + Mountain View (8) + Bay Port Core (6) + Civic (-2, -3)
	100, 101, 102, 103,   # Row 0 帕洛阿托学术走廊北
	104, 105, 106, 107,   # Row 1 帕洛阿托学术走廊南
	108, 109, 110, 111,   # Row 2 山景城花园园区北
	112, 113, 114, 115,   # Row 3 山景城花园园区南
	128, -2,  129, 130,   # Row 4 旧金山湾港与广场
	131, 132, 133, -3,    # Row 5 太平洋交易所塔楼 + 湾岸园区
	# East Island (8 lots: 24..31) -> Sand Hill Capital Avenue (7 + 1 park)
	116, 117,
	118, 119,
	120, 121,
	122, -4,
	# North Island (8 lots: 32..39) -> Bay Port Waterfront Expansion (2 + 6 parks)
	-4, 134, 135, -4,
	-4, -4,  -4,  -4,
	# West Island (8 lots: 40..47) -> San Jose Precision Manufacturing Valley (5 + 3 parks)
	123, 124,
	125, -4,
	126, 127,
	-4,  -4,
]

const SV_ZONE_PARAMS: Dictionary = {
	"sv_palo_alto": {
		"label": "帕洛阿托学术走廊",
		"roof": "tile_gable",
		"facade": "sandstone_brick",
		"floor_h": 2.40,
		"night": "warm",
	},
	"sv_mountain_view": {
		"label": "山景城花园园区",
		"roof": "flat_garden",
		"facade": "glass_white_fin",
		"floor_h": 2.55,
		"night": "cool",
	},
	"sv_sand_hill": {
		"label": "砂丘资本大道",
		"roof": "low_eave_timber",
		"facade": "timber_stone",
		"floor_h": 2.60,
		"night": "dim",
	},
	"sv_san_jose": {
		"label": "圣何塞精密制造谷",
		"roof": "sawtooth",
		"facade": "metal_panel",
		"floor_h": 2.85,
		"night": "plant",
	},
	"sv_bay_port": {
		"label": "旧金山湾港与金融展示区",
		"roof": "flat_crown_led",
		"facade": "stone_glass_brick",
		"floor_h": 2.95,
		"night": "ledwall",
	},
}

const SV_CAMERA_PRESETS: Dictionary = {
	"overview": {"target": Vector3(0.0, 22.0, -52.0), "yaw": -0.52, "pitch": 0.44, "dist": 900.0, "level": "overview", "label": "硅谷湾区全景"},
	"palo_alto": {"target": Vector3(0.0, 14.0, -160.0), "yaw": -0.48, "pitch": 0.48, "dist": 310.0, "level": "region", "label": "帕洛阿托学术走廊"},
	"mountain_view": {"target": Vector3(0.0, 14.0, 0.0), "yaw": -0.54, "pitch": 0.48, "dist": 310.0, "level": "region", "label": "山景城花园园区"},
	"sand_hill": {"target": Vector3(308.0, 14.0, -40.0), "yaw": -0.52, "pitch": 0.48, "dist": 285.0, "level": "region", "label": "砂丘资本大道"},
	"san_jose": {"target": Vector3(-308.0, 14.0, 40.0), "yaw": 0.52, "pitch": 0.48, "dist": 285.0, "level": "region", "label": "圣何塞制造谷"},
	"bay_port": {"target": Vector3(0.0, 22.0, 160.0), "yaw": -0.35, "pitch": 0.42, "dist": 320.0, "level": "region", "label": "湾港金融区"},
}

const SV_HUD_PRESET_MAP: Dictionary = {
	"core": "palo_alto",
	"overview": "overview",
	"wudaokou": "sand_hill",
	"shangdi": "bay_port",
	"yongfeng": "san_jose",
}


static func resolve_sv_preset(preset: String) -> Dictionary:
	var k: String = String(SV_HUD_PRESET_MAP.get(preset, preset))
	if SV_CAMERA_PRESETS.has(k):
		return SV_CAMERA_PRESETS[k] as Dictionary
	return SV_CAMERA_PRESETS["overview"] as Dictionary


static func sv_static_label_anchors() -> Array[Dictionary]:
	return [
		{"kind": "landmark_public", "id": -50, "island_key": "sv_palo_alto", "island_locked": false, "title": "帕洛阿托学术走廊", "tag": "硅谷片区", "sub": "湾区研发孵化与高校走廊", "world_pos": Vector3(0.0, 32.0, -155.0), "priority": 4},
		{"kind": "landmark_public", "id": -51, "island_key": "sv_mountain_view", "island_locked": false, "title": "山景城花园园区", "tag": "硅谷片区", "sub": "软件云服务与开源技术集群", "world_pos": Vector3(0.0, 32.0, 0.0), "priority": 4},
		{"kind": "landmark_public", "id": -52, "island_key": "sv_sand_hill", "island_locked": false, "title": "砂丘资本大道", "tag": "硅谷片区", "sub": "战略风投机构聚集区", "world_pos": Vector3(308.0, 32.0, -40.0), "priority": 4},
		{"kind": "landmark_public", "id": -53, "island_key": "sv_san_jose", "island_locked": false, "title": "圣何塞精密制造谷", "tag": "硅谷片区", "sub": "芯片封装与硬件测试产线", "world_pos": Vector3(-308.0, 32.0, 40.0), "priority": 4},
		{"kind": "landmark_public", "id": -54, "island_key": "sv_bay_port", "island_locked": false, "title": "旧金山湾港与交易所", "tag": "硅谷片区", "sub": "太平洋交易所敲钟与北美港", "world_pos": Vector3(0.0, 36.0, 155.0), "priority": 4},
	]


static func sv_height_for_landmark(lm: Dictionary) -> float:
	var floors: int = int(lm.get("floors", 6))
	var dist_k: String = String(lm.get("district", "sv_palo_alto"))
	var zinfo: Dictionary = SV_ZONE_PARAMS.get(dist_k, SV_ZONE_PARAMS["sv_palo_alto"]) as Dictionary
	var fh: float = float(zinfo.get("floor_h", 2.5))
	if floors <= 2:
		return 10.5
	if floors >= 40:
		return clampf(float(floors) * 2.05, 76.0, 96.0)
	return clampf(float(floors) * fh, 13.5, 72.0)


static func resolve_sv_archetype(lm: Dictionary, facade_key: String) -> String:
	match facade_key:
		"garage_rollup", "loft_brick", "lowrise_timber":
			return "hq_stepped_green"
		"campus_sandstone", "campus_courtyard", "campus_lawn", "lab_cleanroom":
			return "rd_stepped_eco"
		"ring_plaza", "dome_glass", "glass_cooling", "glass_curtain":
			return "rd_ring_campus"
		"sawtooth_fab", "oldshed_steel":
			return "factory_sawtooth"
		"bigbox_robot":
			return "factory_wafer_fab"
		"tower_ledwall":
			return "hq_diamond_tower"
		"tower_stone", "stone_columns", "glass_lobby":
			return "hq_twin_skybridge"
		"glass_cube", "bigbox_glass", "port_crane", "pier_shed", "warehouse_brick":
			return "mall_glass_pavilion"
		_:
			var zt: String = String(lm.get("zone_type", "mixed"))
			if zt == "factory":
				return "factory_sawtooth"
			if zt == "mall":
				return "mall_glass_pavilion"
			if zt == "rd_office":
				return "rd_stepped_eco"
			return "hq_stepped_green"


static func apply_sv_atmosphere(
	env: Environment,
	sun: DirectionalLight3D,
	fill_light: DirectionalLight3D,
	sky_mat: ShaderMaterial,
	night: float,
	dusk: float,
	day_phase: float
) -> void:
	# 湾区暖色黄昏沙盘：沿用 ThemeFactory 既有语义色混合（零裸 Hex），低角度暖阳拉长园区阴影。
	var warm_amber: Color = ThemeFactory.COL_AMBER_SOFT.lerp(ThemeFactory.COL_GOLD, 0.52)
	var bay_cool: Color = ThemeFactory.COL_CITY_SV_SOFT.lerp(ThemeFactory.COL_TEAL, 0.28)
	var n: float = clampf(night, 0.0, 1.0)
	var sv_dusk: float = maxf(dusk, 0.42 * (1.0 - n))
	var elev_sv: float = minf(-18.5, -28.0 + sv_dusk * 9.5)
	var azim_sv: float = 48.0 + day_phase * 36.0
	if env != null:
		env.ambient_light_color = env.ambient_light_color.lerp(warm_amber, 0.36 * (1.0 - n))
		env.fog_light_color = env.fog_light_color.lerp(warm_amber, 0.34 * (1.0 - n))
		env.glow_intensity = maxf(env.glow_intensity, lerpf(0.08, 0.28, sv_dusk))
	if sun != null and n < 0.60:
		sun.light_color = sun.light_color.lerp(warm_amber, 0.48)
		sun.rotation_degrees = Vector3(elev_sv, azim_sv, 0.0)
	if fill_light != null:
		fill_light.light_color = fill_light.light_color.lerp(bay_cool, 0.38)
	if sky_mat != null:
		sky_mat.set_shader_parameter("u_dusk", maxf(dusk, 0.46 * (1.0 - n)))
		var elev_r: float = deg_to_rad(-elev_sv)
		var azim_r: float = deg_to_rad(azim_sv)
		sky_mat.set_shader_parameter("u_sun_dir", Vector3(sin(azim_r) * cos(elev_r), sin(elev_r), cos(azim_r) * cos(elev_r)).normalized())


static func _sv_zone_mat(cache: Dictionary, key: String, albedo: Color, rough: float, metal: float = 0.05, emit_e: float = 0.0) -> StandardMaterial3D:
	if cache.has(key):
		return cache[key] as StandardMaterial3D
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.01:
		m.emission_enabled = true
		m.emission = albedo
		m.emission_energy_multiplier = emit_e
	cache[key] = m
	return m


static func build_sv_signature_overlay(root_n: Node3D, lm: Dictionary, facade_key: String, top_h: float, mat_cache: Dictionary) -> void:
	# 真正消费 SV_ZONE_PARAMS（roof / facade / night），赋予硅谷五片区清晰视觉辨识度（帕洛阿托红瓦/车库雨棚、砂丘木檐、山景城白鳍绿顶、圣何塞锯齿脊、湾港龙门吊/交易所灯冠）
	if root_n == null or lm.is_empty():
		return
	var dist_k: String = String(lm.get("district", "sv_palo_alto"))
	var zinfo: Dictionary = SV_ZONE_PARAMS.get(dist_k, SV_ZONE_PARAMS["sv_palo_alto"]) as Dictionary
	var roof_k: String = String(zinfo.get("roof", "tile_gable"))
	var night_k: String = String(zinfo.get("night", "warm"))
	var clay_mat: StandardMaterial3D = _sv_zone_mat(mat_cache, "sv_clay", ThemeFactory.COL_CITY_SV.lerp(ThemeFactory.COL_RED, 0.35), 0.72)
	var timber_mat: StandardMaterial3D = _sv_zone_mat(mat_cache, "sv_timber", ThemeFactory.COL_AMBER_HOVER.darkened(0.22), 0.78)
	var fin_mat: StandardMaterial3D = _sv_zone_mat(mat_cache, "sv_fin", ThemeFactory.COL_SURFACE_RAISED, 0.42, 0.15)
	var garden_mat: StandardMaterial3D = _sv_zone_mat(mat_cache, "sv_garden", ThemeFactory.COL_GREEN.darkened(0.15), 0.85)
	var crane_mat: StandardMaterial3D = _sv_zone_mat(mat_cache, "sv_crane", ThemeFactory.COL_AMBER, 0.45, 0.35)
	var crown_mat: StandardMaterial3D = _sv_zone_mat(mat_cache, "sv_crown", ThemeFactory.COL_GOLD if night_k == "ledwall" else ThemeFactory.COL_CITY_SV_SOFT, 0.30, 0.25, 0.55 if night_k == "ledwall" else 0.18)

	var y_roof: float = maxf(8.0, top_h)
	if facade_key == "port_crane" or facade_key == "pier_shed":
		var mast: MeshInstance3D = MeshInstance3D.new()
		var bm1: BoxMesh = BoxMesh.new()
		bm1.size = Vector3(2.4, 16.0, 2.4)
		mast.mesh = bm1
		mast.material_override = crane_mat
		mast.position = Vector3(14.0, 8.5, -10.0)
		root_n.add_child(mast)
		var boom: MeshInstance3D = MeshInstance3D.new()
		var bm2: BoxMesh = BoxMesh.new()
		bm2.size = Vector3(22.0, 1.8, 2.0)
		boom.mesh = bm2
		boom.material_override = crane_mat
		boom.position = Vector3(6.0, 16.2, -10.0)
		root_n.add_child(boom)
	elif bool(lm.get("listing_bell", false)) or roof_k == "flat_crown_led":
		var crown: MeshInstance3D = MeshInstance3D.new()
		var bm_c: BoxMesh = BoxMesh.new()
		bm_c.size = Vector3(24.0, 2.2, 24.0)
		crown.mesh = bm_c
		crown.material_override = crown_mat
		crown.position = Vector3(0.0, y_roof + 1.1, 0.0)
		root_n.add_child(crown)
	elif roof_k == "tile_gable" or facade_key == "garage_rollup":
		var cap: MeshInstance3D = MeshInstance3D.new()
		var bm_g: BoxMesh = BoxMesh.new()
		bm_g.size = Vector3(24.0, 1.8, 20.0)
		cap.mesh = bm_g
		cap.material_override = clay_mat
		cap.position = Vector3(0.0, y_roof + 0.9, 0.0)
		root_n.add_child(cap)
	elif roof_k == "low_eave_timber":
		var eave: MeshInstance3D = MeshInstance3D.new()
		var bm_t: BoxMesh = BoxMesh.new()
		bm_t.size = Vector3(28.0, 1.3, 24.0)
		eave.mesh = bm_t
		eave.material_override = timber_mat
		eave.position = Vector3(0.0, y_roof + 0.65, 0.0)
		root_n.add_child(eave)
	elif roof_k == "flat_garden":
		var deck: MeshInstance3D = MeshInstance3D.new()
		var bm_d: BoxMesh = BoxMesh.new()
		bm_d.size = Vector3(26.0, 0.9, 22.0)
		deck.mesh = bm_d
		deck.material_override = fin_mat
		deck.position = Vector3(0.0, y_roof + 0.45, 0.0)
		root_n.add_child(deck)
		var lawn: MeshInstance3D = MeshInstance3D.new()
		var bm_l: BoxMesh = BoxMesh.new()
		bm_l.size = Vector3(20.0, 0.7, 16.0)
		lawn.mesh = bm_l
		lawn.material_override = garden_mat
		lawn.position = Vector3(0.0, y_roof + 1.1, 0.0)
		root_n.add_child(lawn)
	else:
		var ridge: MeshInstance3D = MeshInstance3D.new()
		var bm_r: BoxMesh = BoxMesh.new()
		bm_r.size = Vector3(24.0, 1.4, 18.0)
		ridge.mesh = bm_r
		ridge.material_override = fin_mat
		ridge.position = Vector3(0.0, y_roof + 0.7, 0.0)
		root_n.add_child(ridge)
