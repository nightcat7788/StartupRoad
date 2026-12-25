extends "res://scenes/maquette/maquette_core.gd"

# 3D 城市沙盘程序化 PBR 材质与内联空间着色器层

func _create_hd_texture(img: Image, gen_mipmaps: bool = true) -> ImageTexture:
	if gen_mipmaps and not img.has_mipmaps():
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)



func _init_materials() -> void:
	# 1. 晴空深蓝反射玻璃幕墙塔楼（v3.0 现代晴空建筑色板：清透蓝绿高反光幕墙，无白粉发灰、无高频摩尔噪点）
	var glass_pair: Array = _make_curtain_wall_textures(Color("#1A4A72"), Color("#74B2DC"), Color("#133350"), Color("#C4ECFF"), Color("#FFE2AC"), 10, 10, 11, 0.13, 0.34, 0.12)
	_mat_glass_tower = StandardMaterial3D.new()
	_mat_glass_tower.albedo_texture = glass_pair[0]
	_mat_glass_tower.roughness = 1.0
	_mat_glass_tower.roughness_texture = glass_pair[3]
	_mat_glass_tower.metallic = 0.72
	_mat_glass_tower.normal_enabled = true
	_mat_glass_tower.normal_texture = glass_pair[2]
	_mat_glass_tower.normal_scale = 0.38
	_mat_glass_tower.clearcoat_enabled = true
	_mat_glass_tower.clearcoat = 0.84
	_mat_glass_tower.clearcoat_roughness = 0.04
	_mat_glass_tower.emission_enabled = true
	_mat_glass_tower.emission_operator = StandardMaterial3D.EMISSION_OP_MULTIPLY
	_mat_glass_tower.emission_texture = glass_pair[1]
	_mat_glass_tower.emission = Color("#C8E8FF")
	_mat_glass_tower.emission_energy_multiplier = 0.0
	_mat_glass_tower.uv1_triplanar = true
	_mat_glass_tower.uv1_scale = Vector3(0.044, 0.044, 0.044)
	_mat_glass_tower.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	# 2. 香槟砂金竖脊写字楼（缎面香槟金框架 + 烟熏深蓝棕玻璃，白昼清朗金属、入夜无缝衔接织网金肋）
	var bronze_pair: Array = _make_curtain_wall_textures(Color("#AD844C"), Color("#D2AE72"), Color("#24201A"), Color("#FFE4AA"), Color("#FFD286"), 12, 10, 19, 0.15, 0.36, 0.10)
	_mat_bronze_tower = StandardMaterial3D.new()
	_mat_bronze_tower.albedo_texture = bronze_pair[0]
	_mat_bronze_tower.roughness = 1.0
	_mat_bronze_tower.roughness_texture = bronze_pair[3]
	_mat_bronze_tower.metallic = 0.70
	_mat_bronze_tower.normal_enabled = true
	_mat_bronze_tower.normal_texture = bronze_pair[2]
	_mat_bronze_tower.normal_scale = 0.40
	_mat_bronze_tower.clearcoat_enabled = true
	_mat_bronze_tower.clearcoat = 0.62
	_mat_bronze_tower.clearcoat_roughness = 0.10
	_mat_bronze_tower.emission_enabled = true
	_mat_bronze_tower.emission_operator = StandardMaterial3D.EMISSION_OP_MULTIPLY
	_mat_bronze_tower.emission_texture = bronze_pair[1]
	_mat_bronze_tower.emission = Color("#FFE0A0")
	_mat_bronze_tower.emission_energy_multiplier = 0.0
	_mat_bronze_tower.uv1_triplanar = true
	_mat_bronze_tower.uv1_scale = Vector3(0.044, 0.044, 0.044)
	_mat_bronze_tower.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	# 3. 晴白浅灰干挂石材办公楼（柔光雪花石膏石材，去高光泛白）
	_mat_stone_tower = _make_pbr_mat(Color("#C4C9D0"), _make_surface_pbr_textures(Color("#C4C9D0"), 0.04, 0.010, 29, "stone"), 0.88, 0.02, 0.30, 0.088)

	# 4. 现代暖陶砖商业综合体（干净暖赤陶砂岩 + 浅灰勾缝，告别老旧沉闷暗褐）
	_mat_mall_brick = _make_pbr_mat(Color("#A8644E"), _make_surface_pbr_textures(Color("#A8644E"), 0.05, 0.010, 47, "brick"), 0.86, 0.0, 0.58, 0.11)
	_mat_mall_roof = _make_simple_mat(Color("#4A342E"), 0.80, 0.04)

	# 5. Opt1 柔和雪花石膏白退台与公建抹灰
	var plaster_pbr: Array = _make_surface_pbr_textures(Color("#C5CAD2"), 0.04, 0.010, 701, "plaster")
	var plaster_warm_pbr: Array = _make_surface_pbr_textures(Color("#C7CBD2"), 0.04, 0.010, 709, "plaster")
	var civic_pbr: Array = _make_surface_pbr_textures(Color("#C9CED5"), 0.04, 0.008, 719, "plaster")
	_mat_housing_plaster = _make_pbr_mat(Color("#C5CAD2"), plaster_pbr, 0.88, 0.02, 0.15, 0.065)
	_mat_housing_plaster_warm = _make_pbr_mat(Color("#C7CBD2"), plaster_warm_pbr, 0.88, 0.02, 0.15, 0.065)
	_mat_civic_cream = _make_pbr_mat(Color("#C9CED5"), civic_pbr, 0.86, 0.02, 0.14, 0.065)
	_mat_civic_roof_sage = _make_simple_mat(Color("#5C7874"), 0.84, 0.05)
	_mat_housing_wall = _mat_housing_plaster

	# 6. 精密洁净制造车间铝塑/压型钢板（明亮银灰现代科技厂房质感）
	_mat_factory_wall = _make_pbr_mat(Color("#C6C9CE"), _make_surface_pbr_textures(Color("#C6C9CE"), 0.04, 0.008, 91, "ribbed"), 0.56, 0.28, 0.42, 0.10)
	# 夜间墙面微弱暖色泛光（由 apply_atmosphere 按夜色调节），避免砖石立面入夜死黑
	for wall_m in [_mat_stone_tower, _mat_mall_brick, _mat_factory_wall]:
		(wall_m as StandardMaterial3D).emission_enabled = true
		(wall_m as StandardMaterial3D).emission_energy_multiplier = 0.0
	_mat_stone_tower.emission = Color("#3C342C")
	_mat_mall_brick.emission = Color("#5A3A2C")
	_mat_factory_wall.emission = Color("#363636")

	# 高清程序化建筑铺装与矿物表面纹理（Opt1 哑光建筑石材人行道 / 沉稳板岩沥青 / 低饱和鼠尾草建筑草坪 / 冷灰空地）
	var concrete_pbr: Array = _make_surface_pbr_textures(Color("#B4BCC6"), 0.06, 0.018, 101, "paving")
	var asphalt_pbr: Array = _make_surface_pbr_textures(Color("#5D6E7E"), 0.12, 0.032, 202, "asphalt")
	var turf_pbr: Array = _make_surface_pbr_textures(Color("#3A7954"), 0.14, 0.012, 303, "turf")
	var mint_pbr: Array = _make_surface_pbr_textures(Color("#80A8B4"), 0.05, 0.012, 404, "plaster")
	var roof_pbr: Array = _make_surface_pbr_textures(Color("#545C66"), 0.09, 0.025, 505, "roof")
	var earth_pbr: Array = _make_surface_pbr_textures(Color("#B2BCC6"), 0.10, 0.024, 606, "earth")

	_mat_concrete = _make_pbr_mat(Color("#B4BCC6"), concrete_pbr, 0.90, 0.0, 0.20, 0.062)
	_mat_mint_stone = _make_pbr_mat(Color("#80A8B4"), mint_pbr, 0.84, 0.04, 0.14, 0.065)
	_mat_roof_slate = _make_pbr_mat(Color("#545C66"), roof_pbr, 0.85, 0.05, 0.20, 0.09)
	_mat_vacant_earth = _make_pbr_mat(Color("#B2BCC6"), earth_pbr, 0.94, 0.0, 0.24, 0.09)
	_mat_hoarding_emerald = _make_simple_mat(Color("#28435C"), 0.70, 0.08)
	_mat_roof_warm = _make_simple_mat(Color("#6A7380"), 0.84, 0.02)
	_mat_asphalt = _make_pbr_mat(Color("#5D6E7E"), asphalt_pbr, 0.88, 0.02, 0.28, 0.07)
	_mat_road_mark = _make_simple_mat(Color("#DCE3EC"), 0.82, 0.0)
	_mat_foliage_b = _make_simple_mat(Color("#247256"), 0.94, 0.0)
	_mat_trunk = _make_simple_mat(Color("#4A4642"), 0.92, 0.0)
	_mat_red_flag = _make_simple_mat(Color("#C24A42"), 0.66, 0.0)
	_mat_hq_gold = _make_simple_mat(Color("#EBA036"), 0.32, 0.56)
	_mat_hq_gold.emission_enabled = true
	_mat_hq_gold.emission = Color("#E8B95C")
	_mat_hq_gold.emission_energy_multiplier = 0.0
	_mat_rival_red = _make_simple_mat(Color("#A3446B"), 0.48, 0.14)
	_mat_festive_red = _make_simple_mat(Color("#C94A3E"), 0.45, 0.10)
	_mat_track_terra = _make_simple_mat(Color("#96503E"), 0.88, 0.0)
	_mat_pitch_green = _make_pbr_mat(Color("#50724A"), turf_pbr, 0.94, 0.0, 0.20, 0.05)
	_mat_ghost_clay = _make_simple_mat(Color("#BEB9B0"), 0.94, 0.0)

	# 香槟金建筑细檐灯带（白昼缎面香槟金，入夜柔亮不冲白）
	_mat_led_gold = _make_simple_mat(Color("#D6B06C"), 0.30, 0.48)
	_mat_led_gold.emission_enabled = true
	_mat_led_gold.emission = Color("#F5CE82")
	_mat_led_gold.emission_energy_multiplier = 0.0

	# 冰蓝塔冠微光饰条
	_mat_canal_rim = _make_simple_mat(Color("#5CA4D0"), 0.26, 0.28)
	_mat_canal_rim.emission_enabled = true
	_mat_canal_rim.emission = Color("#74C8F2")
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

	# 建筑细部共享材质（v3.0 雪花石膏白饰条 / 香槟金金属肋 / 晴空蓝钢框架）
	_mat_trim_light = _make_simple_mat(Color("#D4D1CA"), 0.68, 0.06)
	_mat_trim_bronze = _make_simple_mat(Color("#C69A56"), 0.24, 0.74)
	_mat_trim_blue = _make_simple_mat(Color("#6EB0DC"), 0.24, 0.58)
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
	_mat_solar = _make_simple_mat(Color("#23323E"), 0.20, 0.46)
	_mat_solar.clearcoat_enabled = true
	_mat_solar.clearcoat = 0.48
	_mat_solar.clearcoat_roughness = 0.12
	_mat_beacon_red = _make_simple_mat(Color("#DC3B30"), 0.25, 0.0)
	_mat_beacon_red.emission_enabled = true
	_mat_beacon_red.emission = Color("#FF4E40")
	_mat_beacon_red.emission_energy_multiplier = 0.0

	# 精修特效材质：无光照防冲白宝蓝商场大屏 / 曲面环绕 LED 幕墙 / 织网香槟金塔与冰蓝塔夜景幕墙 / 柔和路灯光晕 / 摩天轮细圈
	_mat_mall_screen = _make_mall_screen_material()
	_mat_curved_led = _make_curved_led_material()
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
	# 沿街雨篷配色：适度提饱和的陶红/琥珀/湖蓝/草绿/暖棕/紫藤，远景俯瞰时仍能读出「电子一条街」商业色带
	for aw_col in [
		Color("#C2694F"), Color("#D8A244"), Color("#5B93AE"),
		Color("#7BA654"), Color("#B5764F"), Color("#8A7CBE"),
	]:
		_mat_awning_mats.append(_make_simple_mat(aw_col, 0.80, 0.0))

	_unit_box_mesh = BoxMesh.new()
	_unit_box_mesh.size = Vector3.ONE
	_unit_cyl_mesh = CylinderMesh.new()
	_unit_cyl_mesh.top_radius = 0.5
	_unit_cyl_mesh.bottom_radius = 0.5
	_unit_cyl_mesh.height = 1.0
	_unit_cyl_mesh.rings = 0
	_unit_cyl_mesh.radial_segments = 16
	_unit_sphere_mesh = SphereMesh.new()
	_unit_sphere_mesh.radius = 0.5
	_unit_sphere_mesh.height = 1.0
	_unit_sphere_mesh.radial_segments = 10
	_unit_sphere_mesh.rings = 5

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
	_build_sculptural_unit_meshes()


func _make_simple_mat(col: Color, rough: float = 0.75, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _make_surface_pbr_textures(base_col: Color, amp: float, pore_prob: float, seed_v: int, pattern_kind: String = "plaster") -> Array:
	# 桌面端：核心地面铺装/沥青 1024px 反照率 + 512px 法线，立面石材/面砖/草坪 512px，平滑抹灰/屋面/空地/钢板 256px（兼顾 2K-4K 锐度与 <450ms 首启）
	var is_mob_tex: bool = OS.has_feature("mobile")
	var sz: int = 256
	if pattern_kind in ["paving", "asphalt"]:
		sz = 512 if is_mob_tex else 1024
	elif pattern_kind in ["turf", "stone", "brick"]:
		sz = 256 if is_mob_tex else 512
	var grain_k: int = mini(sz / 256, 2)
	var dot_mul: int = maxi(1, sz / 512)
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
		for _gi in range(1400 * grain_k):
			var gx: int = r.randi_range(0, sz - 2 * dot_mul)
			var gy: int = r.randi_range(0, sz - 2 * dot_mul)
			var gs: int = (1 if r.randf() < 0.72 else 2) * dot_mul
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
		for _ti in range(900 * grain_k):
			var tx: int = r.randi_range(0, sz - 2)
			var ty: int = r.randi_range(0, sz - 2)
			var tc2: Color = base_col.lightened(0.11) if r.randf() < 0.5 else base_col.darkened(0.10)
			img_a.fill_rect(Rect2i(tx, ty, 2, 1), tc2)
			img_h.fill_rect(Rect2i(tx, ty, 2, 1), Color(0.62, 0.62, 0.62, 1.0))
	elif pattern_kind == "roof":
		# 建筑屋面防水卷材拼缝 + 细碎隔热砾石纹理（彻底告别单调大灰板）
		var seam_r: Color = base_col.darkened(0.18)
		var ridge_r: Color = base_col.lightened(0.07)
		for ri in range(sz / 32):
			var ry: int = ri * 32
			img_a.fill_rect(Rect2i(0, ry, sz, 2), seam_r)
			img_a.fill_rect(Rect2i(0, mini(sz - 1, ry + 2), sz, 1), ridge_r)
			img_h.fill_rect(Rect2i(0, ry, sz, 2), Color(0.24, 0.24, 0.24, 1.0))
		for ci in range(sz / 64):
			var cx: int = ci * 64
			img_a.fill_rect(Rect2i(cx, 0, 2, sz), seam_r)
			img_h.fill_rect(Rect2i(cx, 0, 2, sz), Color(0.28, 0.28, 0.28, 1.0))
		for _ri in range(950 * grain_k):
			var rx: int = r.randi_range(0, sz - 2)
			var ry2: int = r.randi_range(0, sz - 2)
			var rc: Color = base_col.lightened(0.08) if r.randf() < 0.5 else base_col.darkened(0.10)
			img_a.fill_rect(Rect2i(rx, ry2, 2, 2), rc)
			var rh: float = 0.62 if r.randf() < 0.5 else 0.38
			img_h.fill_rect(Rect2i(rx, ry2, 2, 2), Color(rh, rh, rh, 1.0))
	elif pattern_kind == "earth":
		# 整平夯实待开发建设用地（浅沙赭石平整土层 + 推土机压实细纹 + 级配碎石微粒）
		for band_e in range(sz / 16):
			var ey: int = band_e * 16
			var ec: Color = base_col.lightened(0.035) if (band_e & 1) == 0 else base_col.darkened(0.035)
			img_a.fill_rect(Rect2i(0, ey, sz, 16), ec)
			img_h.fill_rect(Rect2i(0, ey, sz, 16), Color(0.54 if (band_e & 1) == 0 else 0.46, 0.50, 0.50, 1.0))
		for _ei in range(1100 * grain_k):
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
		for row_s in range(sz / 32):
			var ys: int = row_s * 32
			var xo: int = 32 if (row_s & 1) == 1 else 0
			for col_s in range(sz / 64 + 1):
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
		for row_b in range(sz / 8):
			var yb: int = row_b * 8
			var xob: int = 12 if (row_b & 1) == 1 else 0
			for col_b in range(sz / 24 + 2):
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

	# 通用细腻矿物孔隙与微粒点缀（按线性封顶次数 + 比例微粒，避免 1024px 主线程长卡顿）
	var grain_cnt: int = int(clampf(360.0 + amp * 2600.0 + pore_prob * 4000.0, 320.0, 900.0)) * grain_k
	var g_sz: int = 2 * dot_mul
	for _mi in range(grain_cnt):
		var mx: int = r.randi_range(0, sz - g_sz)
		var my: int = r.randi_range(0, sz - g_sz)
		var delta_v: float = r.randf_range(-amp * 0.65, amp * 0.55)
		var mc: Color = base_col.lightened(delta_v) if delta_v >= 0.0 else base_col.darkened(-delta_v)
		var mh: float = clampf(0.5 + delta_v * 1.4, 0.15, 0.85)
		img_a.fill_rect(Rect2i(mx, my, g_sz, g_sz), mc)
		img_h.fill_rect(Rect2i(mx, my, g_sz, g_sz), Color(mh, mh, mh, 1.0))
	# 大尺度可平铺色斑（打散大面积铺装/草坪/沥青的机械重复感）
	_apply_mottle(img_a, r, sz, 0.075 if pattern_kind in ["paving", "asphalt", "turf", "earth"] else 0.04)

	if sz > 512:
		img_h.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	img_h.bump_map_to_normal_map(2.2)
	return [_create_hd_texture(img_a, true), _create_hd_texture(img_h, true)]


func _apply_mottle(img: Image, r: RandomNumberGenerator, sz: int, strength: float) -> void:
	# 6x6 随机明暗格点（首尾回绕保证可平铺）→ 双线性放大 → 半透明叠加（原生 C++，<2ms）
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
	g.resize(big, big, Image.INTERPOLATE_BILINEAR)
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
	# 512x512 幕墙 PBR（10x10 网格单窗 51px + 16x 各向异性过滤，兼顾 2K/4K 锐度与首启显存/CPU 开销）
	var w: int = 512
	var h: int = w
	var img_a: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var img_e: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var img_r: Image = Image.create(w, h, false, Image.FORMAT_L8)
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
	# Opt1 建筑级 512x256 深海蓝+香槟金高清 LED 品牌幕墙纹理（平滑对角渐变 + 建筑微格 + 居中柔光 + 精致双金细边）
	if _mat_ad_campaign_board != null:
		return _mat_ad_campaign_board
	var w: int = 512
	var h: int = 256
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var c_tl: Color = Color("#13233C")
	var c_br: Color = Color("#1E3E68")
	var c_glow: Color = Color("#2D6396")
	for y in range(h):
		var fy: float = float(y) / float(h - 1)
		var scan: float = 0.96 if (y % 4 == 0) else 1.0
		for x in range(w):
			var fx: float = float(x) / float(w - 1)
			var base: Color = c_tl.lerp(c_br, fx * 0.55 + fy * 0.45)
			var dx: float = (fx - 0.50) * 1.55
			var dy: float = (fy - 0.50) * 2.10
			var rad: float = clampf(1.0 - (dx * dx + dy * dy), 0.0, 1.0)
			var col: Color = base.lerp(c_glow, rad * rad * 0.42)
			var grid_f: float = 0.95 if (x % 32 == 0) else 1.0
			col = Color(col.r * scan * grid_f, col.g * scan * grid_f, col.b * scan * grid_f, 1.0)
			img.set_pixel(x, y, col)
	# 顶部与底部极细香槟金建筑镶边（4px 鎏金 + 1px 象牙高光）
	img.fill_rect(Rect2i(0, 0, w, 5), Color("#D8B162"))
	img.fill_rect(Rect2i(0, 5, w, 2), Color("#F4E2AC"))
	img.fill_rect(Rect2i(0, h - 5, w, 5), Color("#C69B49"))
	img.fill_rect(Rect2i(0, h - 7, w, 2), Color("#EAD392"))
	img.fill_rect(Rect2i(0, 0, 5, h), Color("#D8B162"))
	img.fill_rect(Rect2i(w - 5, 0, 5, h), Color("#D8B162"))
	# 内框细 hairline 装饰框（现代画廊感）
	img.fill_rect(Rect2i(14, 15, w - 28, 1), Color(0.86, 0.72, 0.42, 0.45))
	img.fill_rect(Rect2i(14, h - 16, w - 28, 1), Color(0.86, 0.72, 0.42, 0.45))
	# 左右两侧极简菱形金标点缀（不干扰居中 3D 品牌文字）
	img.fill_rect(Rect2i(24, h / 2 - 4, 8, 8), Color("#E8C97A"))
	img.fill_rect(Rect2i(w - 32, h / 2 - 4, 8, 8), Color("#E8C97A"))
	var tex: ImageTexture = _create_hd_texture(img, true)
	_mat_ad_campaign_board = StandardMaterial3D.new()
	_mat_ad_campaign_board.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_ad_campaign_board.albedo_texture = tex
	_mat_ad_campaign_board.albedo_color = Color(1.06, 1.05, 1.02, 1.0)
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



func _make_curved_led_material() -> ShaderMaterial:
	# 现代曲面环绕 LED 电子幕墙着色器（青蓝科技底色 + 琥珀金流光扫描带 + 暗金属上下边框，gl_compatibility 安全）
	var sh: Shader = Shader.new()
	_curved_led_shader = sh
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float u_night : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV;
	float border_y = smoothstep(0.0, 0.06, uv.y) * smoothstep(1.0, 0.94, uv.y);
	float border_x = smoothstep(0.0, 0.025, uv.x) * smoothstep(1.0, 0.975, uv.x);
	float mask = border_x * border_y;
	vec3 bg = mix(vec3(0.06, 0.16, 0.34), vec3(0.08, 0.38, 0.66), uv.y * 0.72 + 0.28 * sin(uv.x * 6.28318));
	float sweep = pow(max(0.0, sin((uv.x * 4.2 - uv.y * 1.4) * 3.14159 - TIME * 1.35)), 6.0);
	float grid_x = smoothstep(0.90, 0.98, abs(sin(uv.x * 42.0)));
	float grid_y = smoothstep(0.92, 0.99, abs(sin(uv.y * 18.0)));
	float ribbon = smoothstep(0.04, 0.0, abs(uv.y - 0.52 - 0.10 * sin(uv.x * 9.0 - TIME * 1.6)));
	vec3 accent_cyan = vec3(0.24, 0.78, 0.98);
	vec3 accent_gold = vec3(0.98, 0.74, 0.24);
	vec3 screen_col = bg + accent_cyan * (sweep * 0.42 + grid_x * 0.08 + grid_y * 0.06) + accent_gold * ribbon * 0.52;
	float luma = mix(0.88, 1.18, smoothstep(0.20, 0.85, u_night));
	vec3 frame_col = mix(vec3(0.14, 0.17, 0.22), vec3(0.76, 0.60, 0.34), smoothstep(0.92, 0.99, abs(uv.y * 2.0 - 1.0)));
	ALBEDO = mix(frame_col, screen_col * luma, mask);
}
"""
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("u_night", 0.0)
	return sm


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


