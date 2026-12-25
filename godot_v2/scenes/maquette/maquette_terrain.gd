extends "res://scenes/maquette/maquette_materials.gd"

# 3D 城市沙盘天空光影、核心主岛运河、三座云海副岛与四座跨云金拱大桥地形层

# 将每个周期网格的四个角打包进 RGBA，云层采样一次就能同时求高度与坡度。
func _cloud_noise_texture() -> ImageTexture:
	const SIDE := 64
	var rng := RandomNumberGenerator.new()
	rng.seed = 198406
	var heights := PackedByteArray()
	heights.resize(SIDE * SIDE)
	for i in heights.size():
		heights[i] = rng.randi() & 255
	var cells := PackedByteArray()
	cells.resize(heights.size() * 4)
	for y in SIDE:
		var row := y * SIDE
		var next_row := ((y + 1) % SIDE) * SIDE
		for x in SIDE:
			var k := (row + x) * 4
			var nx := (x + 1) % SIDE
			cells[k] = heights[row + x]
			cells[k + 1] = heights[row + nx]
			cells[k + 2] = heights[next_row + x]
			cells[k + 3] = heights[next_row + nx]
	return ImageTexture.create_from_image(Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, cells))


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
uniform float u_era : hint_range(0.0, 2.0) = 0.0;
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

// 每个云海网格用一次采样取得四角高度。
uniform sampler2D cloud_cells : repeat_enable, filter_nearest;

// 各通道依次为高度、x 偏导、z 偏导。
vec3 cloud_sample(vec2 p) {
	vec4 corners = textureLod(cloud_cells, (floor(p) + 0.5) / vec2(textureSize(cloud_cells, 0)), 0.0);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	vec2 rows = mix(corners.xz, corners.yw, s.x);
	vec2 slope = vec2(mix(corners.y - corners.x, corners.w - corners.z, s.y), rows.y - rows.x);
	return vec3(mix(rows.x, rows.y, s.y), slope * 6.0 * f * (1.0 - f));
}

// 低频与中频控制云顶受光，细节层仅影响云量。
vec4 cloud_field(vec2 xz, float t) {
	vec3 a = cloud_sample(xz * 0.0062 + vec2(t * 0.0040, t * 0.0024));
	vec3 b = cloud_sample(xz * 0.0155 - vec2(t * 0.0031, 0.0));
	float c = cloud_sample(xz * 0.0380 + vec2(0.0, t * 0.0062)).x;
	return vec4(dot(vec3(a.x, b.x, c), vec3(0.60, 0.30, 0.10)),
		a.yz * (0.80 * 0.0062) + b.yz * (0.20 * 0.0155), c - 0.5);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = max(d.y, 0.0);
	vec3 sun_d = normalize(u_sun_dir);
	vec3 moon_d = normalize(vec3(-0.48, 0.44, -0.76));

	// 三年代晴空色温演进：1984 暖阳麦金复古晨光 -> 2000 千禧晴空蓝灰 -> 2020 智算晶透晨蓝
	float era_01 = clamp(u_era, 0.0, 1.0);
	float era_12 = clamp(u_era - 1.0, 0.0, 1.0);
	vec3 day_hor = mix(mix(vec3(0.97, 0.90, 0.79), vec3(0.84, 0.89, 0.93), era_01), vec3(0.80, 0.90, 0.96), era_12);
	vec3 day_zen = mix(mix(vec3(0.38, 0.66, 0.85), vec3(0.52, 0.68, 0.82), era_01), vec3(0.41, 0.66, 0.87), era_12);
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
		float crater = moon_disc > 0.0 ? 0.84 + 0.16 * vnoise(d * 58.0) : 1.0;
		float halo = exp((m_dot - 1.0) / 0.0075) * 0.11 + exp((m_dot - 1.0) / 0.0020) * 0.10;
		col += vec3(0.68, 0.78, 1.0) * halo * moon_vis;
		col = mix(col, vec3(0.95, 0.96, 0.90) * crater * 1.25, moon_disc * moon_vis);
	}

	// 悬岛下方蓬松象牙色云海（位移云顶面 + 太阳向明暗 + 空气透视）
	float sea_vis = clamp(1.0 - 0.72 * smoothstep(0.45, 0.85, u_night), 0.0, 1.0);
	if (d.y < -0.010 && sea_vis > 0.01) {
		// 三年代云海天底色温：1984 湖蓝 -> 2000 深蓝 -> 2020 亮青
		vec3 day_abyss = mix(mix(vec3(0.37, 0.65, 0.83), vec3(0.32, 0.61, 0.81), era_01), vec3(0.28, 0.64, 0.87), era_12);
		vec3 abyss = mix(day_abyss, vec3(0.05, 0.08, 0.14), u_night);
		col = mix(col, abyss, (1.0 - smoothstep(-0.45, -0.02, d.y)) * 0.80);
		if (u_clouds_enabled > 0.5) {
			// 以相机位置为射线原点（云海随镜头平移，浮岛真正「悬」在一层云毯之上）
			vec3 ro = POSITION;
			float base_y = -46.0;
			float amp = 70.0;
			// 视线与起伏云顶面的交点（2 次定点迭代求交，取代体积步进）
			float t = (base_y - ro.y) / d.y;
			vec2 xz = ro.xz + d.xz * t;
			// 用两次采样修正交点，再复用最终采样的解析梯度，省去四次中心差分。
			for (int k = 0; k < 2; k++) {
				float h0 = cloud_field(xz, TIME).x;
				t = (base_y + amp * (h0 - 0.5) - ro.y) / d.y;
				xz = ro.xz + d.xz * t;
			}
			vec4 field = cloud_field(xz, TIME);
			float h = field.x;
			vec2 grad = clamp(field.yz * amp, vec2(-0.85), vec2(0.85));
			vec3 nrm = normalize(vec3(-grad.x, 1.0, -grad.y));
			// 云顶正对太阳的程度（云为次表面散射体，暗部保留柔蓝不压死）
			float sun_face = clamp(dot(nrm, sun_d), 0.0, 1.0);
			// 隆起高度提亮（团块感）+ 高频蓬松细节微调
			float lift = smoothstep(0.26, 0.82, h);
			float puff = field.w;
			float lit = clamp(pow(sun_face, 0.72) * 0.74 + 0.28 * lift + 0.10 * puff, 0.0, 1.0);
			vec3 cl_sh = mix(mix(vec3(0.44, 0.67, 0.82), vec3(0.28, 0.22, 0.32), u_dusk), vec3(0.04, 0.06, 0.11), smoothstep(0.5, 0.9, u_night));
			vec3 cl_lt = mix(mix(vec3(0.98, 0.98, 0.94), vec3(1.42, 0.72, 0.38), u_dusk), vec3(0.18, 0.23, 0.34), smoothstep(0.5, 0.9, u_night));
			// 蓬松柔白积云与淡蓝晴空间自然过渡（对齐 Opt1 参考图静谧建筑晴空）
			float cloud_cov = smoothstep(0.43, 0.76, h + 0.10 * puff);
			vec3 sky_gap = mix(abyss, hor_c, smoothstep(-0.35, -0.02, d.y) * 0.65);
			vec3 c = mix(sky_gap, mix(cl_sh, cl_lt, lit), cloud_cov);
			// 远处云海融入地平线晴空雾
			float fog = smoothstep(1300.0, 5600.0, t);
			c = mix(c, mix(abyss, hor_c, 0.60), fog * 0.88);
			float horizon_fade = 1.0 - smoothstep(-0.075, -0.010, d.y);
			col = mix(col, c, horizon_fade * sea_vis);
		}
	}

	COLOR = col;
}
"""
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = sky_sh
	_sky_mat.set_shader_parameter("cloud_cells", _cloud_noise_texture())
	# 渲染开销 A/B 探针：ZGC_SKY_CLOUDS_OFF=1 时关闭云海层，用于单独量化天空着色器的每像素成本
	if OS.get_environment("ZGC_SKY_CLOUDS_OFF").strip_edges() == "1":
		_sky_mat.set_shader_parameter("u_clouds_enabled", 0.0)
	sky.sky_material = _sky_mat
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	# 关键修复：将环境光与夜空解耦 + ACES 高光宽容度 white=6.0，彻底根治白昼高光冲白与夜景墙体死黑
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#D3DEE9")
	_env.ambient_light_energy = 0.44
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.94
	_env.tonemap_white = 6.0
	# 博物馆沙盘级远景空气透视景深雾（仅柔和晕化 500m 外的浮岛与云海天际，近中景建筑 100% 锐利清透）
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Color("#CFE2F2")
	_env.fog_light_energy = 1.0
	_env.fog_density = 0.36
	_env.fog_depth_begin = 500.0
	_env.fog_depth_end = 1580.0
	_env.fog_depth_curve = 1.25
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
	_sun.light_color = Color("#F8F6F0")
	_sun.light_energy = 1.02
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 0.95
	# 2 分割级联阴影：全岛阴影画质无损，GPU 每帧阴影渲染通道减半 (-50%)
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_split_1 = 0.28
	_sun.directional_shadow_blend_splits = true
	_sun.directional_shadow_max_distance = 680.0
	_sun.rotation_degrees = Vector3(-46.0, 34.0, 0.0)
	add_child(_sun)

	_fill_light = DirectionalLight3D.new()
	_fill_light.light_color = Color("#C6DCF0")
	_fill_light.light_energy = 0.24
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
	var era_idx: int = _map_era()
	var dec_era: int = _city_decade_era()
	var era_key: int = era_idx * 10 + dec_era
	if absf(n - _last_night_val) < 0.004 and _last_night_val >= 0.0 and era_key == _last_map_era and active_city == _last_atmosphere_city:
		return
	_last_night_val = n
	_last_map_era = era_key
	_last_atmosphere_city = active_city
	var dusk: float = clampf(1.0 - absf(n - 0.5) * 2.1, 0.0, 1.0)
	var daylight: float = clampf(1.0 - n * 1.45, 0.0, 1.0)
	var moonlight: float = smoothstep(0.56, 0.94, n)
	var night_glow: float = smoothstep(0.24, 0.80, n)

	# 日落阴影夹角锁（<= -17.2°）；白天仰角随年代微调（1984 暖斜阳 -38° / 2000 -46° / 2014+ -50°）
	var base_elev: float = -38.0 if dec_era == 0 else (-46.0 if dec_era <= 2 else -50.0)
	var elev_deg: float = minf(-17.2, lerpf(base_elev, -17.2, dusk))
	var azim_deg: float = 34.0 + day_phase * 42.0
	var elev_rad: float = deg_to_rad(-elev_deg)
	var azim_rad: float = deg_to_rad(azim_deg)
	var sun_dir: Vector3 = Vector3(sin(azim_rad) * cos(elev_rad), sin(elev_rad), cos(azim_rad) * cos(elev_rad)).normalized()

	if _sky_mat != null:
		_sky_mat.set_shader_parameter("u_night", n)
		_sky_mat.set_shader_parameter("u_dusk", dusk)
		_sky_mat.set_shader_parameter("u_era", float(dec_era) * 0.6667)
		_sky_mat.set_shader_parameter("u_sun_dir", sun_dir)
	if _env != null:
		# Opus 5.5 商业三代光照色温拉开：1984 暖胶片 -> 1993/2003 清澈蓝白 -> 2014+ 冷静银青，提亮消除泥塑感
		var day_amb_arr: Array[Color] = [Color("#C0D9E9"), Color("#D7DFE6"), Color("#D3DEE9"), Color("#C6DCEC")]
		var day_amb: Color = day_amb_arr[clampi(dec_era, 0, 3)]
		_env.ambient_light_color = day_amb.lerp(Color("#C99E80"), dusk * 0.60).lerp(Color("#556A88"), n)
		_env.ambient_light_energy = lerpf(0.42 if dec_era >= 3 else 0.44, 0.36, n)
		var day_exp: float = 0.91 if dec_era == 0 else (0.93 if dec_era <= 2 else 0.92)
		_env.tonemap_exposure = lerpf(day_exp, 0.96, n)
		_env.tonemap_white = 5.0 if dec_era == 0 else 6.0
		var fog_day_arr: Array[Color] = [Color("#D4E6EF"), Color("#DCE4EC"), Color("#D6E4F0"), Color("#C2DEEE")]
		_env.fog_light_color = fog_day_arr[clampi(dec_era, 0, 3)].lerp(Color("#C98A68"), dusk * 0.65).lerp(Color("#121D30"), n)
		_env.fog_depth_begin = 520.0 if dec_era == 0 else (600.0 if dec_era <= 2 else 660.0)
		_env.fog_density = lerpf(0.15, 0.42, maxf(n, dusk * 0.5))
		_env.glow_intensity = lerpf(0.06 if dec_era >= 3 else (0.03 if dec_era == 2 else 0.0), 0.24 if dec_era >= 3 else 0.22, maxf(night_glow, dusk * 0.45))
		_env.glow_bloom = lerpf(0.02 if dec_era >= 2 else 0.0, 0.08, maxf(night_glow, dusk * 0.35))
	if _sun != null:
		if moonlight > 0.02:
			_sun.light_color = Color("#A8C0E0")
			_sun.light_energy = 0.42 * moonlight
			_sun.shadow_opacity = 0.62
			_sun.rotation_degrees = Vector3(-42.0, 128.0, 0.0)
		else:
			var day_sun_arr: Array[Color] = [Color("#FFF1D9"), Color("#FFF8EE"), Color("#F5F9FE"), Color("#EEF6FF")]
			var day_sun_col: Color = day_sun_arr[clampi(dec_era, 0, 3)]
			_sun.light_color = day_sun_col.lerp(Color("#FFA668"), dusk * 0.88)
			_sun.light_energy = (1.10 if dec_era == 0 else (1.18 if dec_era <= 2 else 1.15)) * daylight * (1.0 - 0.24 * dusk)
			_sun.shadow_opacity = 0.90
			_sun.rotation_degrees = Vector3(elev_deg, azim_deg, 0.0)
	if _fill_light != null:
		var fill_arr: Array[Color] = [Color("#A9D4ED"), Color("#D0DFEC"), Color("#C9DDF0"), Color("#A9D6F2")]
		var fill_day: Color = fill_arr[clampi(dec_era, 0, 3)]
		_fill_light.light_color = fill_day.lerp(Color("#7C94B8"), n)
		_fill_light.light_energy = lerpf(0.22 if dec_era == 0 else (0.24 if dec_era <= 2 else 0.28), 0.16, n)
		_fill_light.rotation_degrees = Vector3(-34.0, -142.0, 0.0)
	if active_city == "sv":
		MaquetteSvParams.apply_sv_atmosphere(_env, _sun, _fill_light, _sky_mat, n, dusk, day_phase)

	# 四时代共享地景与建筑基础材质实时色板演进（拉开 1984 暖胶片 / 2000 蓝白 / 2020 银青对比度）
	if _mat_concrete != null:
		var conc_arr: Array[Color] = [Color("#C2C3BD"), Color("#C7C9CC"), Color("#C9CCD0"), Color("#B7C6D3")]
		_mat_concrete.albedo_color = conc_arr[clampi(dec_era, 0, 3)]
	if _mat_housing_plaster != null:
		var pl_arr: Array[Color] = [Color("#D4CCB9"), Color("#C8C7C4"), Color("#C6CDD5"), Color("#D0DAE4")]
		_mat_housing_plaster.albedo_color = pl_arr[clampi(dec_era, 0, 3)]
	if _mat_housing_plaster_warm != null:
		var plw_arr: Array[Color] = [Color("#BA6749"), Color("#C6A68C"), Color("#C6CCD4"), Color("#C6D3E0")]
		_mat_housing_plaster_warm.albedo_color = plw_arr[clampi(dec_era, 0, 3)]
	if _mat_civic_cream != null:
		var cc_arr: Array[Color] = [Color("#DBD0B5"), Color("#CECBBF"), Color("#CAD0D8"), Color("#D4DFE8")]
		_mat_civic_cream.albedo_color = cc_arr[clampi(dec_era, 0, 3)]
	if _mat_stone_tower != null:
		var st_arr: Array[Color] = [Color("#A5B2B7"), Color("#C0C4C8"), Color("#C6CFD8"), Color("#CFD9E3")]
		_mat_stone_tower.albedo_color = st_arr[clampi(dec_era, 0, 3)]
	if _mat_trim_blue != null:
		var tb_arr: Array[Color] = [Color("#29788B"), Color("#4B7490"), Color("#3973A8"), Color("#2E82C6")]
		_mat_trim_blue.albedo_color = tb_arr[clampi(dec_era, 0, 3)]
	if _mat_pitch_green != null:
		var pg_arr: Array[Color] = [Color("#48835D"), Color("#567A4B"), Color("#4D7953"), Color("#448464")]
		_mat_pitch_green.albedo_color = pg_arr[clampi(dec_era, 0, 3)]
	if _mat_track_terra != null:
		# 1984-1992 煤渣黄土操场 -> 1993-2002 早期砖红跑道 -> 2003+ 现代塑胶红跑道
		var tr_arr: Array[Color] = [Color("#AC8063"), Color("#A66750"), Color("#B65742"), Color("#BA5540")]
		_mat_track_terra.albedo_color = tr_arr[clampi(dec_era, 0, 3)]
	if _mat_vacant_earth != null:
		# 1984-1992 暖黄海淀农田土 -> 2003+ 城市规划平整地基
		var ve_arr: Array[Color] = [Color("#B6AA8D"), Color("#B8B0A0"), Color("#B2BCC6"), Color("#B2BCC6")]
		_mat_vacant_earth.albedo_color = ve_arr[clampi(dec_era, 0, 3)]
	if _mat_asphalt != null:
		var as_arr: Array[Color] = [Color("#495762"), Color("#43535E"), Color("#4F555D"), Color("#38434F")]
		_mat_asphalt.albedo_color = as_arr[clampi(dec_era, 0, 3)]
	if _fountain_arch_root != null:
		_fountain_arch_root.visible = (_era_year() >= 1995)

	# 白昼零自发光、入夜克制精准分级点亮（所有材质严守 < 1.35 不冲白，还原博物馆级沙盘色彩）
	if _mat_glass_tower == null:
		return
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
	_mat_led_gold.emission_energy_multiplier = lerpf(0.18 if era_idx == 2 else 0.0, 1.02 if era_idx == 2 else 0.94, night_glow)
	_mat_hq_gold.emission_energy_multiplier = lerpf(0.10 if era_idx == 2 else 0.0, 0.46, night_glow)
	if _mat_skylight_glass != null:
		_mat_skylight_glass.emission_energy_multiplier = 0.34 * night_glow
	if _mat_lobby_glow != null:
		_mat_lobby_glow.emission_energy_multiplier = 0.88 * night_glow
	if _mat_sign_panel != null:
		_mat_sign_panel.emission_energy_multiplier = 0.42 * night_glow
	if _mat_canal_rim != null:
		_mat_canal_rim.emission_energy_multiplier = lerpf(0.45 if era_idx == 2 else 0.0, 1.05 if era_idx == 2 else 0.76, night_glow)
	if _mat_mall_screen != null:
		var scr_luma: float = lerpf(0.92, 1.12, night_glow)
		_mat_mall_screen.albedo_color = Color(scr_luma, scr_luma * 1.02, scr_luma * 1.05, 1.0)
	if _mat_curved_led != null:
		_mat_curved_led.set_shader_parameter("u_night", n)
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
		# 与夜景洗墙灯同理：白昼关闭该点光，减少全城受光像素的点光累加开销
		_fountain_light.visible = night_glow > 0.004
	var uplight_f: float = smoothstep(0.24, 0.82, n)
	for nl in _night_lights:
		if is_instance_valid(nl):
			nl.light_energy = float(nl.get_meta("base_energy", 2.0)) * uplight_f
			# 白昼洗墙灯能量恒为 0，直接整盏关闭：Compatibility 渲染器按「可见灯数」特化片元着色器，
			# 8 盏常驻点光会让白昼每一个受光像素多跑 8 次点光累加；关灯后白昼全城片元开销显著下降。
			nl.visible = uplight_f > 0.004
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
	var mat_slab_side: StandardMaterial3D = _make_simple_mat(Color("#5C6876"), 0.88, 0.04)
	var mat_plinth_rim: StandardMaterial3D = _make_simple_mat(Color("#384352"), 0.82, 0.10)
	var mat_embank: StandardMaterial3D = _make_simple_mat(Color("#6C7886"), 0.88, 0.0)
	var mat_wet_line: StandardMaterial3D = _make_simple_mat(Color("#2D4A54"), 0.36, 0.06)
	var mat_walk: StandardMaterial3D = _make_simple_mat(Color("#BAC3CD"), 0.92, 0.0)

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
	// 深水偏青，浅水反射浅绿，保留夜间的蓝色倒影。
	vec3 col_day = mix(vec3(0.035, 0.302, 0.354), vec3(0.096, 0.478, 0.465), rip * 0.55 + shallow * 0.45);
	vec3 col_dusk = mix(vec3(0.09, 0.19, 0.25), vec3(0.16, 0.26, 0.31), rip);
	vec3 col_night = mix(vec3(0.048, 0.105, 0.165), vec3(0.075, 0.150, 0.220), rip);
	vec3 c = u_night < 0.5 ? mix(col_day, col_dusk, u_night * 2.0) : mix(col_dusk, col_night, (u_night - 0.5) * 2.0);
	c *= bank_ao;
	float f_r = length(vec2((UV.x - 0.5) * 35.0, (UV.y - 0.5) * 490.0));
	float f_ring = sin(f_r * 1.6 - TIME * 2.2) * exp(-f_r * 0.085) * 0.5 + 0.5;
	float f_foam = smoothstep(13.0, 9.2, f_r) * (0.38 + 0.36 * rip);
	c = mix(c, vec3(0.78, 0.92, 0.96), f_foam * (1.0 - u_night * 0.65));
	float edge_rim = smoothstep(0.39, 0.50, abs(UV.x - 0.5));
	float n_mask = smoothstep(0.24, 0.84, u_night);
	float warm_band = pow(max(0.0, sin(UV.y * 36.0 + sin(TIME * 0.95 + UV.x * 12.0) * 0.85)), 4.0) * smoothstep(0.10, 0.46, abs(UV.x - 0.5));
	vec3 refl_glow = vec3(0.95, 0.66, 0.30) * warm_band * 0.30 + vec3(0.28, 0.64, 0.82) * f_ring * exp(-f_r * 0.07) * 0.30;
	vec3 sub_blue = vec3(0.10, 0.26, 0.40) * edge_rim * 0.30 + vec3(0.02, 0.05, 0.09);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	float shimmer = pow(clamp(rip * 1.18 - 0.22, 0.0, 1.0), 3.0) * (1.0 - far_k);
	vec3 sky_fres_col = mix(vec3(0.74, 0.89, 0.97), vec3(0.98, 0.72, 0.44), u_dusk);
	c = mix(c, sky_fres_col, fres * (1.0 - 0.72 * n_mask) * 0.34);
	c += vec3(0.16, 0.22, 0.24) * shimmer * (1.0 - 0.65 * n_mask) * (0.35 + 0.65 * u_dusk);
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
	ROUGHNESS = mix(0.08, 0.24, n_mask) + far_k * 0.10;
	METALLIC = mix(0.24, 0.08, n_mask);
	SPECULAR = mix(0.64, 0.18, n_mask);
	// 夜间菲涅尔边光 + 黄昏微光波纹，让上游河道轮廓与湾港波光更具层次
	float dusk_glint = shimmer * u_dusk * 0.22 + fres * u_dusk * 0.14;
	sub_blue += vec3(0.035, 0.060, 0.095) + vec3(0.06, 0.10, 0.16) * fres;
	EMISSION = (sub_blue + refl_glow) * (n_mask * 0.95 + u_dusk * 0.32) + vec3(0.96, 0.68, 0.36) * dusk_glint;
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
	vec3 col = mix(vec3(0.045, 0.41, 0.50), vec3(0.68, 0.92, 0.95), streak * 0.62 + foam_top * 0.65);
	vec3 night_col = mix(vec3(0.04, 0.14, 0.30), vec3(0.20, 0.40, 0.64), streak * 0.55 + foam_top * 0.45);
	float n_k = smoothstep(0.28, 0.86, u_night);
	ALBEDO = mix(col, night_col, n_k * 0.68);
	EMISSION = night_col * n_k * 0.18;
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
	var star_mesh: SphereMesh = SphereMesh.new()
	star_mesh.radius = 0.5
	star_mesh.height = 1.0
	star_mesh.radial_segments = 6
	star_mesh.rings = 3
	star_mm.mesh = star_mesh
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
		{"kind": "landmark_public", "id": -10, "title": "白石桥街心水岸岛", "sub": "中关村滨水绿心", "world_pos": Vector3(0.0, 6.4, 0.0), "mid_pos": Vector3(0.0, 2.2, 0.0), "priority": 1},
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

	_build_expansion_islands_and_cloud_bridges(base, pool_pts)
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

	# 科技城数字水幕双交叉银灰弧形拱环（1995 年起建成，1984-1994 保留朴素石砌水池）
	_fountain_arch_root = Node3D.new()
	_fountain_arch_root.set_meta("no_batch", true)
	_fountain_arch_root.visible = (_era_year() >= 1995)
	f_root.add_child(_fountain_arch_root)
	var arch_r: float = 10.2
	for arch_idx in range(2):
		var yaw_a: float = float(arch_idx) * (PI * 0.5) + PI * 0.25
		for seg_a in range(11):
			var t0: float = float(seg_a) / 10.0
			var phi: float = lerpf(-0.92, 0.92, t0)
			var r_h: float = sin(phi) * arch_r
			var r_y: float = 1.2 + cos(phi) * arch_r
			var p_arch: Vector3 = Vector3(cos(yaw_a) * r_h, r_y, sin(yaw_a) * r_h)
			_tbs(_fountain_arch_root, Vector3(0.44, 0.44, 2.15), p_arch, _mat_metal_bright if seg_a % 2 == 0 else _mat_canal_rim, false, Vector3(phi, yaw_a + PI * 0.5, 0.0))

	_fountain_light = OmniLight3D.new()
	_fountain_light.position = Vector3(0.0, 6.5, 0.0)
	_fountain_light.light_color = Color("#78D2F0")
	_fountain_light.omni_range = 34.0
	_fountain_light.light_energy = 0.0
	f_root.add_child(_fountain_light)


# ==============================================================================
# 24 个高密度街区建筑动态构建（随年代、我方入驻/升级、友商与筛选实时更新）
# ==============================================================================

func _apply_atmosphere_era() -> void:
	# 1. 同步四时代天空色温、日光、共享地面/绿植材质、车队/服饰/单车与 2020 智慧微光
	var era_now: int = _map_era()
	var dec_now: int = _city_decade_era()
	var era_key: int = era_now * 10 + dec_now
	if era_key != _last_map_era:
		apply_atmosphere(maxf(0.0, _last_night_val), 0.25)
		if has_method("_sync_traffic_era"):
			call("_sync_traffic_era")
	# 2. 城市巡航飞艇全年代常驻中关村天际线（保留用户显式要求：点开地图随时可见飞艇）
	if _airship != null:
		if not _airship.visible:
			_airship.visible = true
		_sync_airship_ad_visuals()
	# 3. 2020+ 智算未来城低空自主巡航无人机群显隐
	if _drone_body_mmi != null:
		_drone_body_mmi.visible = (era_now >= 2)
	if _drone_glow_mmi != null:
		_drone_glow_mmi.visible = (era_now >= 2)



func _build_ferris_wheel(root_n: Node3D) -> void:
	# 中关村科创展示穹顶 & 旋转双星轨科技光环（2002+ 东南象限独立落位，与 DNA 雕塑/算力之门保持 >34m 等轴横向净距零叠影）
	var dome_base: Node3D = Node3D.new()
	dome_base.position = Vector3(11.5, 1.0, 5.5)
	root_n.add_child(dome_base)
	# 双层圆形石阶展台 + 玻璃钢架科创穹顶馆
	_cyl(dome_base, 8.8, 0.85, Vector3(0.0, 0.42, 0.0), _mat_concrete, true)
	_cyl(dome_base, 7.6, 2.8, Vector3(0.0, 2.25, 0.0), _mat_skylight_glass, true)
	_cyl(dome_base, 8.1, 0.36, Vector3(0.0, 3.72, 0.0), _mat_metal_bright, false)
	_cyl(dome_base, 8.25, 0.18, Vector3(0.0, 3.98, 0.0), _mat_canal_rim, false)
	# 玻璃网格穹顶壳 + 8 道放射金属肋拱
	var dome_r: float = 6.8
	_sph(dome_base, dome_r, Vector3(0.0, 3.6, 0.0), _mat_skylight_glass)
	for ri in range(8):
		var ra: float = float(ri) * PI / 4.0
		_tbs(dome_base, Vector3(0.28, dome_r * 1.05, dome_r * 2.02), Vector3(0.0, 7.0, 0.0), _mat_metal_bright, false, Vector3(0.0, ra, 0.0))
	# 穹顶中央发光塔冠柱
	_cyl(dome_base, 0.50, 5.8, Vector3(0.0, 11.4, 0.0), _mat_metal_bright, false)
	_sph(dome_base, 0.95, Vector3(0.0, 14.5, 0.0), _mat_canal_rim)

	# 悬浮旋转双星轨科技光环（全部合批为 3 个 MultiMesh，复用 _ferris_chaser_mat 追逐流光）
	_ferris_rotor = Node3D.new()
	_ferris_rotor.set_meta("no_batch", true)
	_ferris_rotor.position = Vector3(0.0, 13.0, 0.0)
	dome_base.add_child(_ferris_rotor)
	var r_out: float = 9.0
	var r_in: float = 7.0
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

func _build_expansion_islands_and_cloud_bridges(base: Node3D, pool_pts: Array[Vector3]) -> void:
	# V2.8 云海多岛跨桥扩区：在保留核心中关村主岛 100% 原始材质风格的前提下，
	# 向东（五道口科研岛）、向北（上地信息产业岛）、向西（永丰智造新城岛）延伸 3 座悬浮暖石副岛与 4 座跨云海金拱公路大桥！
	var mat_slab_side: StandardMaterial3D = _make_simple_mat(Color("#7A6E60"), 0.88, 0.04)
	var mat_plinth_rim: StandardMaterial3D = _make_simple_mat(Color("#4E4A44"), 0.82, 0.10)
	var mat_cliff_rock: StandardMaterial3D = _make_simple_mat(Color("#685D51"), 0.92, 0.02)

	var islands: Array[Dictionary] = [
		{
			"key": "wudaokou", "open_year": 1992,
			"ctr": EAST_ISLAND_CENTER, "w": EAST_ISLAND_W, "d": EAST_ISLAND_D, "h": 13.5,
			"title": "东翼 · 五道口科研岛", "sub": "智算AI与高校科研扩建新区",
			"sub_84": "学院路高校与院所协作区", "sub_95": "五道口科研与产学研新区",
			"road_xs": [238.0, 314.0, 390.0], "road_zs": [-200.0, -120.0, -40.0, 40.0, 120.0],
			"wf_pos": Vector3(EAST_ISLAND_CENTER.x + EAST_ISLAND_W * 0.5 - 0.5, -1.2, -40.0), "wf_rot": PI * 0.5,
		},
		{
			"key": "shangdi", "open_year": 2000,
			"ctr": NORTH_ISLAND_CENTER, "w": NORTH_ISLAND_W, "d": NORTH_ISLAND_D, "h": 13.5,
			"title": "北翼 · 上地科创扩建区", "sub": "软件园、数码港与互联网总部基地",
			"sub_84": "海淀北郊规划储备区", "sub_95": "上地信息产业与软件园区",
			"road_xs": [-164.0, -85.0, 0.0, 85.0, 164.0], "road_zs": [-454.0, -376.0, -298.0],
			"wf_pos": Vector3(0.0, -1.2, NORTH_ISLAND_CENTER.z - NORTH_ISLAND_D * 0.5 + 0.5), "wf_rot": PI,
		},
		{
			"key": "yongfeng", "open_year": 2010,
			"ctr": WEST_ISLAND_CENTER, "w": WEST_ISLAND_W, "d": WEST_ISLAND_D, "h": 13.5,
			"title": "西翼 · 永丰智造新区", "sub": "晶圆芯片、车联工场与高端智造基地",
			"sub_84": "西郊工业规划储备地", "sub_95": "永丰科技产业制造基地",
			"road_xs": [-390.0, -314.0, -238.0], "road_zs": [-120.0, -40.0, 40.0, 120.0, 200.0],
			"wf_pos": Vector3(WEST_ISLAND_CENTER.x - WEST_ISLAND_W * 0.5 + 0.5, -1.2, 40.0), "wf_rot": -PI * 0.5,
		},
	]

	for isl in islands:
		var ic: Vector3 = isl["ctr"]
		var iw: float = float(isl["w"])
		var idp: float = float(isl["d"])
		var ih: float = float(isl["h"])
		# 1. 悬浮岛石材台面 + 倒角深灰外包边 + 底部阶梯山岩底座（强化真 3D 云海浮岛立体厚度）
		_add_box(base, Vector3(iw, ih, idp), Vector3(ic.x, -ih * 0.5, ic.z), _mat_concrete)
		_add_box(base, Vector3(iw - 10.0, 3.4, idp - 10.0), Vector3(ic.x, -ih - 1.7, ic.z), mat_plinth_rim)
		_add_box(base, Vector3(iw * 0.72, 6.2, idp * 0.72), Vector3(ic.x, -ih - 6.2, ic.z), mat_cliff_rock)
		_add_box(base, Vector3(iw * 0.42, 5.4, idp * 0.42), Vector3(ic.x, -ih - 11.6, ic.z), mat_slab_side)
		for sx_r in [-1.0, 1.0]:
			_tbs(base, Vector3(2.0, 1.15, idp + 2.0), Vector3(ic.x + sx_r * (iw * 0.5 + 0.4), -0.22, ic.z), mat_plinth_rim, false)
		for sz_r in [-1.0, 1.0]:
			_tbs(base, Vector3(iw + 2.0, 1.15, 2.0), Vector3(ic.x, -0.22, ic.z + sz_r * (idp * 0.5 + 0.4)), mat_plinth_rim, false)

		# 2. 副岛外缘云海飞瀑（呼应主岛标志性云海瀑布）
		if _waterfall_mat != null:
			var wf_mi: MeshInstance3D = MeshInstance3D.new()
			wf_mi.mesh = _make_parabolic_waterfall_mesh(16.0, 26.0, 7.5, 14)
			wf_mi.material_override = _waterfall_mat
			wf_mi.position = isl["wf_pos"]
			wf_mi.rotation.y = float(isl["wf_rot"])
			wf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			base.add_child(wf_mi)

		# 3. 副岛沥青大道网格、金色虚线分道线与暖光街灯
		var rxs: Array = isl["road_xs"]
		var rzs: Array = isl["road_zs"]
		for rx_v in rxs:
			var rx: float = float(rx_v)
			_tbs(base, Vector3(11.6, 0.22, idp - 8.0), Vector3(rx, 0.11, ic.z), _mat_asphalt, false)
			var z_cur: float = ic.z - idp * 0.5 + 16.0
			while z_cur < ic.z + idp * 0.5 - 16.0:
				_tbs(base, Vector3(0.32, 0.04, 4.2), Vector3(rx, 0.24, z_cur), _mat_road_mark, false)
				z_cur += 14.0
		for rz_v in rzs:
			var rz: float = float(rz_v)
			_tbs(base, Vector3(iw - 8.0, 0.22, 11.6), Vector3(ic.x, 0.12, rz), _mat_asphalt, false)
			var x_cur: float = ic.x - iw * 0.5 + 16.0
			while x_cur < ic.x + iw * 0.5 - 16.0:
				_tbs(base, Vector3(4.2, 0.04, 0.32), Vector3(x_cur, 0.25, rz), _mat_road_mark, false)
				x_cur += 14.0
		# 交叉口暖光路灯与地面光晕
		for li_x in range(rxs.size()):
			for li_z in range(rzs.size()):
				if (li_x + li_z) % 2 == 0:
					var lx: float = float(rxs[li_x]) + 6.4
					var lz: float = float(rzs[li_z]) + 6.4
					if absf(lx - ic.x) < iw * 0.5 - 4.0 and absf(lz - ic.z) < idp * 0.5 - 4.0:
						_cyl(base, 0.16, 5.4, Vector3(lx, 2.7, lz), _mat_dark_iron, false)
						_sph(base, 0.36, Vector3(lx, 5.55, lz), _mat_lamp_bulb)
						pool_pts.append(Vector3(lx, 0.26, lz))

		# 4. 副岛区域铭牌锚点（附带年代开放年份，支持全景态实时显示锁定/可拍空地数）
		_static_label_anchors.append({
			"kind": "landmark_public",
			"id": -50,
			"island_key": String(isl["key"]),
			"open_year": int(isl["open_year"]),
			"title": String(isl["title"]),
			"sub": String(isl["sub"]),
			"sub_84": String(isl["sub_84"]),
			"sub_95": String(isl["sub_95"]),
			"world_pos": Vector3(ic.x, 12.0, ic.z),
			"priority": 4,
		})

	# 5. 四座跨云海钢拱高架公路大桥（东：五道口跨云桥 · 北：上地东西双翼高架桥 · 西：永丰智造跨云桥）
	var cloud_bridges: Array[Dictionary] = [
		{"pos": Vector3(202.0, 0.0, -80.0), "len": 46.0, "ew": true, "title": "五道口跨云大桥"},
		{"pos": Vector3(-96.0, 0.0, -264.0), "len": 46.0, "ew": false, "title": "上地西翼跨云桥"},
		{"pos": Vector3(96.0, 0.0, -264.0), "len": 46.0, "ew": false, "title": "上地东翼跨云桥"},
		{"pos": Vector3(-202.0, 0.0, 40.0), "len": 46.0, "ew": true, "title": "永丰产业跨云大桥"},
	]
	for br in cloud_bridges:
		var bp: Vector3 = br["pos"]
		var blen: float = float(br["len"])
		var is_ew: bool = bool(br["ew"])
		var deck_w: float = 15.6
		var deck_sz: Vector3 = Vector3(blen, 1.35, deck_w) if is_ew else Vector3(deck_w, 1.35, blen)
		var road_sz: Vector3 = Vector3(blen + 4.0, 0.24, 11.4) if is_ew else Vector3(11.4, 0.24, blen + 4.0)
		# 桥面箱梁 + 沥青路面 + 双黄中心线
		_tbs(base, deck_sz, Vector3(bp.x, -0.45, bp.z), _mat_trim_light, true)
		_tbs(base, road_sz, Vector3(bp.x, 0.24, bp.z), _mat_asphalt, false)
		var line_sz: Vector3 = Vector3(blen + 2.0, 0.05, 0.42) if is_ew else Vector3(0.42, 0.05, blen + 2.0)
		_tbs(base, line_sz, Vector3(bp.x, 0.38, bp.z), _mat_led_gold, false)
		# 双侧古铜护栏、抛物线钢拱肋、吊杆与暖金桥灯串
		for side_b in [-1.0, 1.0]:
			var off_lat: float = side_b * (deck_w * 0.5 - 0.65)
			var rail_pos: Vector3 = Vector3(bp.x, 0.95, bp.z + off_lat) if is_ew else Vector3(bp.x + off_lat, 0.95, bp.z)
			var rail_sz: Vector3 = Vector3(blen, 0.85, 0.52) if is_ew else Vector3(0.52, 0.85, blen)
			_tbs(base, rail_sz, rail_pos, _mat_trim_bronze, true)
			# 两端桥头石塔门柱
			for end_s in [-1.0, 1.0]:
				var u_end: float = end_s * (blen * 0.5 - 2.2)
				var py_pos: Vector3 = Vector3(bp.x + u_end, 4.2, bp.z + off_lat) if is_ew else Vector3(bp.x + off_lat, 4.2, bp.z + u_end)
				_tbs(base, Vector3(2.1, 8.4, 2.1), py_pos, _mat_stone_tower, true)
				_tbs(base, Vector3(2.4, 0.55, 2.4), py_pos + Vector3(0.0, 4.3, 0.0), _mat_trim_bronze, false)
				_sph(base, 0.48, py_pos + Vector3(0.0, 5.0, 0.0), _mat_led_gold)
			# 抛物线跨海拱肋与竖向吊索（7 段精密拟合）
			var arch_segs: int = 8
			for si in range(arch_segs):
				var f0: float = float(si) / float(arch_segs) - 0.5
				var f1: float = float(si + 1) / float(arch_segs) - 0.5
				var fm: float = (f0 + f1) * 0.5
				var u_m: float = fm * (blen - 8.0)
				var arch_h: float = 1.6 + 11.5 * (1.0 - 4.0 * fm * fm)
				var dy_a: float = (11.5 * (1.0 - 4.0 * f1 * f1)) - (11.5 * (1.0 - 4.0 * f0 * f0))
				var dx_a: float = (blen - 8.0) / float(arch_segs)
				var seg_len: float = sqrt(dx_a * dx_a + dy_a * dy_a) + 0.35
				var tilt: float = atan2(dy_a, dx_a)
				var a_pos: Vector3 = Vector3(bp.x + u_m, arch_h, bp.z + off_lat) if is_ew else Vector3(bp.x + off_lat, arch_h, bp.z + u_m)
				var a_rot: Vector3 = Vector3(0.0, 0.0, tilt) if is_ew else Vector3(-tilt, 0.0, 0.0)
				var a_sz: Vector3 = Vector3(seg_len, 0.72, 0.72) if is_ew else Vector3(0.72, 0.72, seg_len)
				_tbs(base, a_sz, a_pos, _mat_trim_blue, true, a_rot)
				# 竖向金色吊索 + 桥栏串灯球
				if arch_h > 2.4:
					var cab_pos: Vector3 = Vector3(bp.x + u_m, (arch_h + 1.2) * 0.5, bp.z + off_lat) if is_ew else Vector3(bp.x + off_lat, (arch_h + 1.2) * 0.5, bp.z + u_m)
					_cyl(base, 0.10, arch_h - 1.2, cab_pos, _mat_trim_bronze, false)
					var bulb_pos: Vector3 = Vector3(bp.x + u_m, 2.25, bp.z + off_lat) if is_ew else Vector3(bp.x + off_lat, 2.25, bp.z + u_m)
					_sph(base, 0.28, bulb_pos, _mat_string_bulb)
		# 桥底深入云海的双桥墩柱
		for pier_s in [-0.26, 0.26]:
			var pu: float = pier_s * blen
			var pier_p: Vector3 = Vector3(bp.x + pu, -11.5, bp.z) if is_ew else Vector3(bp.x, -11.5, bp.z + pu)
			var pier_sz: Vector3 = Vector3(3.6, 22.0, deck_w - 2.4) if is_ew else Vector3(deck_w - 2.4, 22.0, 3.6)
			_tbs(base, pier_sz, pier_p, mat_slab_side, true)

