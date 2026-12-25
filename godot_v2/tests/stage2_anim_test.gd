extends SceneTree

var _step: int = 0
var _passed: int = 0
var _failed: int = 0

var _data: DataLoader = null
var _state: GameState = null
var _city_day: CityMapView = null
var _city_night: CityMapView = null
var _office: OfficeInteriorView = null
var _intro: IntroScrollOverlay = null


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[STAGE2 FAIL] %s" % label)


func _process(_delta: float) -> bool:
	_step += 1
	if _step == 1:
		print("=== ZGC V2 Stage 2 Animation Polish + Intro + ProfileStore/PlatformBridge Suite ===")
		_data = DataLoader.load_all("res://data")
		_state = TurnEngine.create_new_game(_data, "speculator", "动画验证科技", 19840530)

		# 1. OfficeInteriorView: character flip, select ring, velocity-coupled walk bob
		_office = OfficeInteriorView.new()
		_office.size = Vector2(1366, 768)
		_office.bind(_data, _state)
		root.add_child(_office)
		_test_office_character_polish(_office)

		# 2. CityMapView (real 3D maquette in daytime)
		_city_day = CityMapView.new()
		_city_day.size = Vector2(1366, 768)
		root.add_child(_city_day)
		_city_day.bind(_data, _state)
		_test_city_3d_vehicles_and_peds(_city_day)
		_city_day._anim_t = 0.0
		_city_day.set_process(false)

		# 3. Second CityMapView at midnight (phase=0.5, night=1.0)
		_city_night = CityMapView.new()
		_city_night.size = Vector2(1366, 768)
		root.add_child(_city_night)
		_city_night.bind(_data, _state)
		_city_night._anim_t = GameFeelConfig.DAY_CYCLE_SEC * 0.5
		var mq_n: Node3D = _city_night.get("_maquette")
		if mq_n != null:
			mq_n.call("apply_atmosphere", _city_night.get_night_intensity(), _city_night.get_day_phase())

		# 4. IntroScrollOverlay
		_intro = IntroScrollOverlay.new()
		_intro.size = Vector2(1366, 768)
		root.add_child(_intro)
		return false

	if _step == 3:
		_test_day_night_and_3d_invariants(_city_day, _city_night)
		_test_mobile_map_resolution()
		_test_mobile_touch_and_safe_area(_city_day)
		_test_map_ad_campaigns(_city_day)
		_test_intro_scroll_fixes(_intro)
		_test_commercial_foley_sfx()
		_test_era_transition_overlay()
		_test_celebration_clips()
		_test_event_dialog_and_era3_skyline(_city_day)
		_test_profile_store_and_platform_bridge(_data)
		return false

	if _step == 4:
		# Clean up all scene nodes before exit to guarantee 0 ObjectDB leaks
		for n in [_office, _city_day, _city_night, _intro]:
			if n != null and is_instance_valid(n):
				n.get_parent().remove_child(n)
				n.free()
		_office = null
		_city_day = null
		_city_night = null
		_intro = null
		print("STAGE2_ANIM_RESULTS: passed=%d failed=%d" % [_passed, _failed])
		print("[SUITE_COMPLETE]")
		quit(0 if _failed == 0 else 1)
		return true
	return false


func _test_office_character_polish(office: OfficeInteriorView) -> void:
	# Smooth flip_t intermediate state, convergence, and < 0.08 skip band
	var f0: float = office.step_actor_flip("test_emp", false, 0.0)
	_assert(is_equal_approx(f0, 1.0), "Office Flip: initial unflipped actor starts at +1.0")
	var f_mid: float = office.step_actor_flip("test_emp", true, 0.05)
	_assert(f_mid > -1.0 and f_mid < 1.0, "Office Flip: intermediate flip_t in (-1, 1) after 0.05s (got %.3f)" % f_mid)
	var hit_skip_band: bool = false
	var f_cur: float = f_mid
	for _i in range(20):
		f_cur = office.step_actor_flip("test_emp", true, 0.015)
		if absf(f_cur) < GameFeelConfig.CHAR_FLIP_MIN_ABS:
			hit_skip_band = true
	_assert(hit_skip_band, "Office Flip: turn trajectory passes through < %.2f min-width skip guard band" % GameFeelConfig.CHAR_FLIP_MIN_ABS)
	_assert(is_equal_approx(f_cur, -1.0), "Office Flip: converges cleanly to -1.0 after > CHAR_FLIP_DURATION (got %.3f)" % f_cur)
	_assert(GameFeelConfig.CHAR_FLIP_MIN_ABS == 0.08, "Office Flip: CHAR_FLIP_MIN_ABS pinned at 0.08")

	# Select breathing gold ring phase progression & bounds
	var rp0: Dictionary = office.compute_select_ring_params(0.0)
	var rp1: Dictionary = office.compute_select_ring_params(GameFeelConfig.CHAR_SELECT_BREATH_PERIOD * 0.25)
	var rp2: Dictionary = office.compute_select_ring_params(GameFeelConfig.CHAR_SELECT_BREATH_PERIOD * 0.75)
	_assert(float(rp1["phase"]) > float(rp0["phase"]) and float(rp2["phase"]) > float(rp1["phase"]), "Office Select Ring: phase progresses across breath period")
	_assert(float(rp1["scale"]) > float(rp2["scale"]) and float(rp1["alpha"]) > float(rp2["alpha"]), "Office Select Ring: scale & alpha oscillate smoothly")
	_assert(float(rp1["scale"]) <= GameFeelConfig.CHAR_SELECT_RING_SCALE_MAX + 0.001 and float(rp2["scale"]) >= GameFeelConfig.CHAR_SELECT_RING_SCALE_MIN - 0.001, "Office Select Ring: scale stays within configured min/max")

	# Velocity-coupled walk bob: 0 at speed 0, non-zero & capped at speed > 0
	var bob_zero_max: float = 0.0
	for k in range(10):
		bob_zero_max = maxf(bob_zero_max, absf(office.compute_walk_bob("walk", float(k) * 0.17, 0.0)))
	_assert(bob_zero_max == 0.0, "Office Walk Bob: walk bob is strictly 0.0 when move_speed == 0.0")
	var bob_fast_max: float = 0.0
	for k2 in range(40):
		bob_fast_max = maxf(bob_fast_max, absf(office.compute_walk_bob("walk", float(k2) * 0.05, 50.0)))
	_assert(bob_fast_max > 0.5 and bob_fast_max <= GameFeelConfig.CHAR_WALK_BOB_MAX_PX + 0.001, "Office Walk Bob: non-zero and capped <= %.1fpx at high speed (got %.3f)" % [GameFeelConfig.CHAR_WALK_BOB_MAX_PX, bob_fast_max])

	# Regression guard: late-session t=300s varying speed must NEVER explode frame-to-frame bob jump
	var max_late_jump: float = 0.0
	var prev_late_b: float = 0.0
	for fk in range(60):
		var tt: float = 300.0 + float(fk) * 0.016
		var v_spd: float = absf(cos(tt * 0.42) * 7.0 * 0.42)
		var b_late: float = office.compute_walk_bob("walk", tt, v_spd)
		if fk > 0:
			max_late_jump = maxf(max_late_jump, absf(b_late - prev_late_b))
		prev_late_b = b_late
	_assert(max_late_jump < 0.25, "Office Walk Bob: zero phase explosion at t=300s (max 16ms jump=%.3fpx)" % max_late_jump)

	# Regression guard: integrated walk phase advances smoothly without jumping
	var ph0: float = office.step_walk_phase("phase_test", 10.0, 0.016)
	var ph1: float = office.step_walk_phase("phase_test", 10.0, 0.016)
	var ph_idle: float = office.step_walk_phase("phase_test", 0.0, 0.016)
	_assert(ph1 > ph0 and is_equal_approx(ph_idle, ph1), "Office Walk Phase: monotonically advances while walking and freezes while paused")

	# Regression guard: patrol cycle includes smooth walk and calm pause legs
	var p_walk: Dictionary = OfficeInteriorView._sample_patrol_state(1.0, 16.0, 0.45, Vector2(18.0, 4.0))
	var p_pause: Dictionary = OfficeInteriorView._sample_patrol_state(6.0, 16.0, 0.45, Vector2(18.0, 4.0))
	_assert(float(p_walk["speed"]) > 0.5 and is_equal_approx(float(p_pause["speed"]), 0.0), "Office Patrol: alternates smooth walking and calm stationary pause")

	# Regression guard: all 16 character sprites load cleanly & staff sprite assignment avoids ambient clones/same-room twins
	var loaded_chars: int = 0
	for ck in OfficeInteriorView.CHAR_FOOT_U.keys():
		if ThemeFactory.get_office_char_tex(String(ck)) != null:
			loaded_chars += 1
	_assert(loaded_chars == OfficeInteriorView.CHAR_FOOT_U.size() and loaded_chars >= 16, "Office Characters: all %d sprites load cleanly" % OfficeInteriorView.CHAR_FOOT_U.size())
	var used_ck: Dictionary = {}
	var sample_staff: Array = [
		{"id": 1, "room": "lab", "gender": "女"}, {"id": 2, "room": "lab", "gender": "女"},
		{"id": 3, "room": "lab", "gender": "男"}, {"id": 4, "room": "sales", "gender": "女"},
		{"id": 5, "room": "sales", "gender": "男"}, {"id": 6, "room": "sales", "gender": "男"},
		{"id": 7, "room": "mgmt", "gender": "男"}, {"id": 8, "room": "mgmt", "gender": "女"},
	]
	var amb_set: Dictionary = {"char_boss": true, "char_advisor": true, "char_admin_f": true, "char_guest_m": true, "char_guest_f": true}
	var picked_set: Dictionary = {}
	var hit_ambient: bool = false
	for sm in sample_staff:
		var pk: String = OfficeInteriorView.pick_staff_char_key(sm, used_ck)
		picked_set[pk] = true
		if amb_set.has(pk):
			hit_ambient = true
	_assert(picked_set.size() == sample_staff.size(), "Office Characters: 8 diverse staff receive 8 distinct sprites (got %d)" % picked_set.size())
	_assert(not hit_ambient, "Office Characters: staff sprite pool never clones fixed ambient NPCs")
	var used_ov: Dictionary = {}
	var mgmt_m_keys: Dictionary = {}
	for ov_m in [
		{"id": 9001, "room": "lab", "gender": "男"}, {"id": 9102, "room": "lab", "gender": "男"},
		{"id": 9104, "room": "sales", "gender": "男"}, {"id": 9106, "room": "sales", "gender": "男"},
		{"id": 9108, "room": "mgmt", "gender": "男"}, {"id": 9110, "room": "mgmt", "gender": "男"},
	]:
		var ov_k: String = OfficeInteriorView.pick_staff_char_key(ov_m, used_ov)
		if String(ov_m["room"]) == "mgmt":
			mgmt_m_keys[ov_k] = true
	_assert(mgmt_m_keys.size() == 2, "Office Characters: 6 males across 3 rooms still avoid same-room clones in mgmt")


func _test_city_3d_vehicles_and_peds(city_v: CityMapView) -> void:
	var mq: Node3D = city_v.get("_maquette")
	_assert(mq != null, "3D City Traffic: City3DMaquette initialized in headless")
	if mq == null:
		return
	var vehs: Array = mq.get("_vehicles")
	var peds: Array = mq.get("_peds")
	_assert(vehs.size() == 32 and peds.size() == 48, "3D City Traffic: 32 vehicles & 48 pedestrians initialized (got %d/%d)" % [vehs.size(), peds.size()])
	var init_ts: Array[float] = []
	for v0 in vehs:
		init_ts.append(float((v0 as Dictionary)["t"]))
	var out_of_bounds: int = 0
	for fi in range(120):
		mq.call("step_simulation", 0.05, float(fi) * 0.05, 0.0, 0.0)
		for v in vehs:
			var vd: Dictionary = v
			var tv: float = float(vd["t"])
			var lim: float = float(vd["limit"])
			if is_nan(tv) or absf(tv) > lim + 0.01:
				out_of_bounds += 1
	var moved_cnt: int = 0
	for vi in range(vehs.size()):
		if absf(float((vehs[vi] as Dictionary)["t"]) - init_ts[vi]) > 0.1:
			moved_cnt += 1
	_assert(moved_cnt == 32, "3D City Traffic: all 32 vehicles moved cleanly across 120 ticks (moved=%d)" % moved_cnt)
	_assert(out_of_bounds == 0, "3D City Traffic: 0 out-of-bounds/NaN positions across 120 ticks (got %d)" % out_of_bounds)
	var ped_bob_ok: bool = true
	for p in peds:
		var py: float = float((p as Dictionary).get("y", 0.0))
		if py < 0.44 or py > 0.85:
			ped_bob_ok = false
	_assert(ped_bob_ok, "3D City Traffic: all 48 canal pedestrians stay within valid walkway bob height")
	# 防穿模压力测试：连续 300 帧检验全部 32 辆车任意两车 2D 包围盒零重叠，且南北/东西双方向均有车流
	var overlap_hits: int = 0
	var has_ns_pos: bool = false
	var has_ns_neg: bool = false
	var has_ew_pos: bool = false
	var has_ew_neg: bool = false
	for v_ck in vehs:
		var vd_ck: Dictionary = v_ck
		if bool(vd_ck["ns"]):
			if float(vd_ck["dir"]) > 0.0:
				has_ns_pos = true
			else:
				has_ns_neg = true
		else:
			if float(vd_ck["dir"]) > 0.0:
				has_ew_pos = true
			else:
				has_ew_neg = true
	for _t_col in range(300):
		mq.call("_step_vehicles", 0.05)
		for a_i in range(vehs.size()):
			var va: Dictionary = vehs[a_i]
			var ax: float = (float(va["axis"]) + float(va["off"])) if bool(va["ns"]) else float(va["t"])
			var az: float = float(va["t"]) if bool(va["ns"]) else (float(va["axis"]) + float(va["off"]))
			var ahx: float = float(va.get("half_w", 1.05)) if bool(va["ns"]) else float(va.get("half_len", 2.2))
			var ahz: float = float(va.get("half_len", 2.2)) if bool(va["ns"]) else float(va.get("half_w", 1.05))
			for b_i in range(a_i + 1, vehs.size()):
				var vb: Dictionary = vehs[b_i]
				var bx: float = (float(vb["axis"]) + float(vb["off"])) if bool(vb["ns"]) else float(vb["t"])
				var bz: float = float(vb["t"]) if bool(vb["ns"]) else (float(vb["axis"]) + float(vb["off"]))
				var bhx: float = float(vb.get("half_w", 1.05)) if bool(vb["ns"]) else float(vb.get("half_len", 2.2))
				var bhz: float = float(vb.get("half_len", 2.2)) if bool(vb["ns"]) else float(vb.get("half_w", 1.05))
				if absf(ax - bx) < (ahx + bhx - 0.15) and absf(az - bz) < (ahz + bhz - 0.15):
					overlap_hits += 1
	_assert(has_ns_pos and has_ns_neg and has_ew_pos and has_ew_neg, "3D City Traffic: true two-way traffic active on both NS roads and EW bridges")
	_assert(overlap_hits == 0, "3D City Traffic: zero vehicle-to-vehicle collisions across 300 ticks (hits=%d)" % overlap_hits)

	# 新品发布卖场人流暴涨与 3D 发布气氛验证
	var st_ln: GameState = city_v.state
	var saved_own_ln: Array = st_ln.own_products.duplicate(true)
	st_ln.own_products.clear()
	mq.rebuild_buildings_if_needed(true)
	var lp_mmi_off: MultiMeshInstance3D = mq.get("_launch_ped_body_mmi")
	_assert(lp_mmi_off != null and not lp_mmi_off.visible, "Launch Atmosphere: mall launch crowd hidden when no new product is launching")
	st_ln.own_products.append({"id": 7771, "name": "天枢汉卡 1.0", "category_id": 0, "kind": "hardware", "version": 1, "weighted_score": 82, "sell_price": 1200, "base_price": 1200, "unit_cost": 420, "stock": 60, "age_months": 0, "launch_hype_months": 3, "obsolete": false})
	mq.rebuild_buildings_if_needed(true)
	mq.call("_step_launch_crowd_and_fx", 0.05, 1.2)
	var lp_mmi_on: MultiMeshInstance3D = mq.get("_launch_ped_body_mmi")
	var lp_arr: Array = mq.get("_launch_peds")
	var sp_arr: Array = mq.get("_launch_spotlights")
	var bl_arr: Array = mq.get("_launch_balloons")
	var anchors_ln: Array = mq.get("_map_label_anchors")
	var saw_ln_banner: bool = false
	for anc in anchors_ln:
		if String((anc as Dictionary).get("tag", "")) == "新品首发":
			saw_ln_banner = true
	_assert(lp_mmi_on != null and lp_mmi_on.visible and lp_arr.size() == 64, "Launch Atmosphere: 64-shopper mall launch crowd activates on new product launch")
	_assert(sp_arr.size() >= 2 and bl_arr.size() >= 6 and saw_ln_banner, "Launch Atmosphere: renders spotlights, celebration balloons, and '新品首发' banner at launch mall")
	st_ln.own_products = saved_own_ln
	mq.rebuild_buildings_if_needed(true)
	var batch_r: Node3D = mq.get("_batch_root")
	_assert(batch_r != null and batch_r.get_child_count() > 0 and batch_r.get_child_count() <= 80, "3D MultiMesh Batching: cross-lot global merge keeps building batches <= 80 (got %d)" % (batch_r.get_child_count() if batch_r != null else -1))


func _test_day_night_and_3d_invariants(city_day: CityMapView, city_night: CityMapView) -> void:
	# Day/night phase & night intensity math
	city_day._anim_t = 0.0
	_assert(is_equal_approx(city_day.get_day_phase(), 0.0) and is_equal_approx(city_day.get_night_intensity(), 0.0), "Day/Night: t=0 -> phase=0, night=0")
	city_day._anim_t = GameFeelConfig.DAY_CYCLE_SEC * 0.25
	_assert(is_equal_approx(city_day.get_day_phase(), 0.25) and is_equal_approx(city_day.get_night_intensity(), 0.5), "Day/Night: t=T/4 -> phase=0.25, night=0.5")
	city_day._anim_t = GameFeelConfig.DAY_CYCLE_SEC * 0.5
	_assert(is_equal_approx(city_day.get_day_phase(), 0.5) and is_equal_approx(city_day.get_night_intensity(), 1.0), "Day/Night: t=T/2 -> phase=0.5, night=1.0")

	# 3D Sky shader & night building emission shift
	var mq_d: Node3D = city_day.get("_maquette")
	var mq_n: Node3D = city_night.get("_maquette")
	var sky_d: ShaderMaterial = mq_d.get("_sky_mat")
	var sky_n: ShaderMaterial = mq_n.get("_sky_mat")
	var mat_gd: StandardMaterial3D = mq_d.get("_mat_glass_tower")
	var mat_gn: StandardMaterial3D = mq_n.get("_mat_glass_tower")
	_assert(sky_d != null and sky_n != null and float(sky_n.get_shader_parameter("u_night")) > 0.95 and float(sky_d.get_shader_parameter("u_night")) < 0.05, "Day/Night 3D Sky: u_night transitions 0.0 -> 1.0")
	_assert(mat_gd.emission_energy_multiplier < 0.01 and mat_gn.emission_energy_multiplier > 0.80, "Day/Night 3D Glow: glass tower unlit by day (%.2f) and lit at night (%.2f)" % [mat_gd.emission_energy_multiplier, mat_gn.emission_energy_multiplier])

	# Hard constraint: SubViewport positional shadow atlas disabled (0) & 0 building rebuilds across 60s day/night cycle
	var svp_d: SubViewport = city_day.get("_sub_vp")
	_assert(svp_d != null and svp_d.positional_shadow_atlas_size == 0, "3D VRAM Guard: positional_shadow_atlas_size == 0")
	var sig0: String = String(mq_d.get("_last_build_sig"))
	var br_d: Node3D = mq_d.get("_buildings_root")
	var first_child_id: int = br_d.get_child(0).get_instance_id() if br_d.get_child_count() > 0 else 0
	for s_i in range(60):
		city_day._anim_t = float(s_i) * (GameFeelConfig.DAY_CYCLE_SEC / 60.0)
		var ph_i: float = city_day.get_day_phase()
		mq_d.call("apply_atmosphere", city_day.get_night_intensity_for_phase(ph_i), ph_i)
		mq_d.call("rebuild_buildings_if_needed", false)
	var first_child_after: int = br_d.get_child(0).get_instance_id() if br_d.get_child_count() > 0 else -1
	_assert(String(mq_d.get("_last_build_sig")) == sig0 and first_child_after == first_child_id, "Day/Night 3D Invariant: 0 building rebuilds across full 60s cycle")


func _test_intro_scroll_fixes(intro: IntroScrollOverlay) -> void:
	# First child is background ColorRect -> must be MOUSE_FILTER_IGNORE so clicking anywhere advances chapters
	var bg_node: ColorRect = null
	for ch in intro.get_children():
		if ch is ColorRect:
			bg_node = ch as ColorRect
			break
	_assert(bg_node != null and bg_node.mouse_filter == Control.MOUSE_FILTER_IGNORE, "IntroScroll: bg ColorRect has MOUSE_FILTER_IGNORE")

	# restore_era_year preservation (must restore caller's era instead of hardcoding 1984)
	var audio: AudioSynth = AudioSynth.new()
	audio.set_era_year(2005)
	_assert(audio.current_era == "2000s", "IntroScroll precondition: audio starts in 2000s")
	intro.start_playback(audio, 2008)
	audio.set_era_year(1984)
	_assert(audio.current_era == "1980s", "IntroScroll: playback switches to 1980s")
	intro._finish()
	_assert(intro._era_textures.is_empty(), "Release intro chapter artwork after playback")
	_assert(audio.current_era == "2000s", "IntroScroll: _finish() restores 2008 (2000s) instead of hardcoded 1984 (got %s)" % audio.current_era)

	# Explicit restore_era_year property assignment also works
	intro.restore_era_year = 2022
	intro.start_playback(audio)
	_assert(intro._era_textures.size() == 4 and intro._era_textures[0].get_width() >= 1600, "Reload HD chapter artwork on replay")
	audio.set_era_year(1984)
	intro._finish()
	_assert(audio.current_era == "2020s", "IntroScroll: explicit restore_era_year=2022 restores 2020s (got %s)" % audio.current_era)
	audio.free()


func _test_commercial_foley_sfx() -> void:
	var expected_keys: Array = [
		"click", "hover", "cash", "unlock", "fanfare",
		"launch_hit", "ipo_bell", "advance", "alert",
		"stamp", "paper", "build", "spark", "gavel", "toast",
		"era_shift", "era_shift_1993", "era_shift_2003", "era_shift_2014",
		"era_headline", "std_war_horn", "overseas_bell",
	]
	_assert(AudioSynth.SFX_KEYS.size() == 22, "Foley SFX: AudioSynth.SFX_KEYS defines 22 commercial SFX keys (got %d)" % AudioSynth.SFX_KEYS.size())
	var audio: AudioSynth = AudioSynth.new()
	audio.allow_headless_audio = true
	audio.muted = false
	audio.sfx_muted = false
	var sp: AudioStreamPlayer = AudioStreamPlayer.new()
	audio.add_child(sp)
	var players: Array = audio.get("_sfx_players")
	players.append(sp)

	# Override hook fallback: missing external wav/ogg returns null and falls back to procedural DSP
	_assert(audio._load_sfx_override("nonexistent_probe_key") == null, "Foley SFX: _load_sfx_override returns null when no external wav/ogg exists")
	_assert(audio._get_sfx_stream("unknown_sfx_key_xyz") == null, "Foley SFX: unknown SFX key returns null without crashing")

	var peak_limit: int = int(ceil(AudioSynth.SFX_PEAK_CEILING * 32767.0)) + 1
	var all_ok: bool = true
	var bad_detail: String = ""
	for k_v in expected_keys:
		var k: String = String(k_v)
		_assert(audio._load_sfx_override(k) == null, "Foley SFX: %s cleanly falls back when no external wav/ogg override is installed" % k)
		audio.play_sfx(k)
		var cache: Dictionary = audio.get("_sfx_cache")
		if not cache.has(k) or not (cache[k] is AudioStreamWAV):
			all_ok = false
			bad_detail = "%s missing AudioStreamWAV in _sfx_cache" % k
			break
		var wav: AudioStreamWAV = cache[k] as AudioStreamWAV
		var pcm: PackedByteArray = wav.data
		var frames: int = pcm.size() / 2
		if wav.format != AudioStreamWAV.FORMAT_16_BITS or wav.mix_rate != AudioSynth.SAMPLE_RATE or wav.stereo or wav.loop_mode != AudioStreamWAV.LOOP_DISABLED or frames < 100:
			all_ok = false
			bad_detail = "%s invalid WAV header/length (frames=%d)" % [k, frames]
			break
		var peak_abs: int = 0
		for fi in range(frames):
			peak_abs = maxi(peak_abs, absi(pcm.decode_s16(fi * 2)))
		if peak_abs <= 500 or peak_abs > peak_limit:
			all_ok = false
			bad_detail = "%s peak out of safe range (peak=%d, limit=%d)" % [k, peak_abs, peak_limit]
			break
	_assert(all_ok, "Foley SFX: all 22 SFX keys synthesize non-zero peak-safe (|s|<=0.92) 16-bit PCM cached in _sfx_cache (%s)" % ("ok" if bad_detail.is_empty() else bad_detail))
	_assert((audio.get("_sfx_cache") as Dictionary).size() == 22, "Foley SFX: _sfx_cache holds exact 22 canonical keys (got %d)" % (audio.get("_sfx_cache") as Dictionary).size())
	_assert(sp.stream != null, "Foley SFX: play_sfx attaches synthesized stream to AudioStreamPlayer")
	_assert(audio._get_sfx_stream("warn") == audio._get_sfx_stream("alert"), "Foley SFX: warn alias maps identically to alert stream")

	# Deterministic seeded RNG verification for noise-heavy Foley keys
	var p1: AudioStreamWAV = AudioSynth._synth_sfx_wav("paper")
	var p2: AudioStreamWAV = AudioSynth._synth_sfx_wav("paper")
	_assert(p1 != null and p2 != null and p1.data == p2.data, "Foley SFX: deterministic seeded RNG produces bit-identical PCM across runs")
	audio.free()


func _test_celebration_clips() -> void:
	var ov := CelebrationOverlay.new()
	ov.allow_headless_preview = true
	root.add_child(ov)
	for clip in ["launch", "ipo"]:
		if clip == "launch":
			ov.play_launch_gala({"name": "首发测试"})
		else:
			ov.play_ipo_bell({"company": "上市测试"})
		var bg := ov._stage.get_child(0) as TextureRect
		_assert(bg != null and bg.texture != null and bg.texture.get_size().x >= 960.0 and bg.texture.get_size().y >= 540.0, "HD clip " + clip)
		ov.stop()
		_assert(ov._stage.get_child_count() == 0, "Skip and release " + clip)
	ov.queue_free()


func _test_era_transition_overlay() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 18
	root.add_child(layer)
	var ov: CelebrationOverlay = CelebrationOverlay.new()
	var audio: AudioSynth = AudioSynth.new()
	audio.allow_headless_audio = true
	audio.muted = false
	audio.sfx_muted = false
	var sp: AudioStreamPlayer = AudioStreamPlayer.new()
	audio.add_child(sp)
	(audio.get("_sfx_players") as Array).append(sp)
	ov.audio = audio
	layer.add_child(ov)

	var long_highlights: Array = [
		"3D 街区升级：现代玻璃幕墙写字楼与电子卖场霓虹招牌点亮海淀天际线",
		"后期新引擎：解锁【平台开放生态（Lv1–3）】与【全球化出海远征（2016+）】",
		"时代主旋律：云计算、政企信创与大模型算力生态决战终局榜单，绝不被截断省略",
	]
	var sample_payload: Dictionary = {
		"era_idx": 1,
		"from_year": 1992,
		"to_year": 1993,
		"title": "城市风貌跃迁 · 1993 电脑城崛起",
		"subtitle": "中关村步入 PC 与电子卖场黄金十年：玻璃幕墙拔地而起，黄的士与商旅车流穿梭街头！",
		"highlights": long_highlights,
		"art_key": "era_1990s",
	}

	# 1. Default headless guard: safely returns without starting or leaking nodes
	ov.play_era_transition(sample_payload)
	var stage_n: Control = ov.get("_stage") as Control
	_assert(not ov.is_playing() and not ov.visible and stage_n != null and stage_n.get_child_count() == 0,
		"Era Transition: headless default safely no-ops without starting or leaking stage children")

	# 2. Preview mode: builds full visual hierarchy, obeys MAX_SHOW_SECONDS, zero truncation on long highlights, supports ESC & click skip
	ov.allow_headless_preview = true
	_assert(CelebrationOverlay.SHOW_ERA_TRANSITION <= CelebrationOverlay.MAX_SHOW_SECONDS + 0.001,
		"Era Transition: SHOW_ERA_TRANSITION (%.2fs) obeys MAX_SHOW_SECONDS (%.2fs)" % [CelebrationOverlay.SHOW_ERA_TRANSITION, CelebrationOverlay.MAX_SHOW_SECONDS])
	ov.play_era_transition(sample_payload)
	_assert(ov.is_playing() and ov.visible and stage_n.get_child_count() >= 7,
		"Era Transition: preview builds full stage hierarchy (children=%d)" % stage_n.get_child_count())
	var saw_year_lbl: bool = false
	var saw_skip_lbl: bool = false
	var saw_dust: bool = false
	var dust_full_width: bool = false
	var hl_card_cnt: int = 0
	var hl_zero_trunc: bool = true
	var hl_autowrap_ok: bool = true
	for ch in stage_n.get_children():
		if ch is Label:
			var lt: String = (ch as Label).text
			if lt.find("1992") >= 0 and lt.find("1993") >= 0:
				saw_year_lbl = true
			if lt.find("ESC") >= 0 or lt.find("跳过") >= 0:
				saw_skip_lbl = true
		elif ch is CelebrationOverlay.GoldenDust:
			saw_dust = true
			dust_full_width = absf((ch as Control).size.x - ov.get_viewport_rect().size.x) <= 2.0
		elif ch is PanelContainer:
			if ch.get_child_count() > 0 and ch.get_child(0) is Label:
				var slt: String = (ch.get_child(0) as Label).text
				if slt.find("ESC") >= 0 or slt.find("跳过") >= 0:
					saw_skip_lbl = true
			elif ch.get_child_count() > 0 and ch.get_child(0) is VBoxContainer:
				var vb_h: VBoxContainer = ch.get_child(0) as VBoxContainer
				if vb_h.get_child_count() >= 2 and vb_h.get_child(1) is Label:
					var bl: Label = vb_h.get_child(1) as Label
					if bl.text.find("…") >= 0 or bl.text.find("...") >= 0 or bl.text != String(long_highlights[hl_card_cnt]):
						hl_zero_trunc = false
					if bl.autowrap_mode != TextServer.AUTOWRAP_WORD_SMART:
						hl_autowrap_ok = false
				hl_card_cnt += 1
	_assert(saw_year_lbl and saw_skip_lbl and saw_dust and dust_full_width and hl_card_cnt == 3,
		"Era Transition: renders year arrow, skip hint, full-width GoldenDust, and 3 highlight cards (cards=%d)" % hl_card_cnt)
	_assert(hl_zero_trunc and hl_autowrap_ok,
		"Era Transition A1: all 3 long highlight cards render 100% verbatim with AUTOWRAP_WORD_SMART and zero ellipsis truncation")
	_assert(CelebrationOverlay.era_shift_sfx_for_year(1993) == "era_shift_1993"
		and CelebrationOverlay.era_shift_sfx_for_year(2003) == "era_shift_2003"
		and CelebrationOverlay.era_shift_sfx_for_year(2014) == "era_shift_2014",
		"Era Transition A2: maps 1993/2003/2014 to era-specific shift SFX keys")
	# ESC skip immediately terminates show and clears stage
	var esc_ev: InputEventKey = InputEventKey.new()
	esc_ev.pressed = true
	esc_ev.keycode = KEY_ESCAPE
	ov._input(esc_ev)
	_assert(not ov.is_playing() and not ov.visible and stage_n.get_child_count() == 0,
		"Era Transition: ESC immediately skips and clears stage cleanly")

	# 3. 2014 Era 3 fallback art_key + left-click skip
	ov.play_era_transition({
		"era_idx": 3,
		"from_year": 2013,
		"to_year": 2014,
		"title": "移动互联与云智算纪元",
		"subtitle": "4G 超级应用与云算力重构中关村天际线",
		"highlights": ["移动支付与超级应用井喷", "云智算与无人机低空航线启用"],
	})
	_assert(ov.is_playing(), "Era Transition: 2014 Era 3 transition plays with automatic banner fallback")
	var clk_ev: InputEventMouseButton = InputEventMouseButton.new()
	clk_ev.pressed = true
	clk_ev.button_index = MOUSE_BUTTON_LEFT
	ov._input(clk_ev)
	_assert(not ov.is_playing() and not ov.visible, "Era Transition: left click immediately skips transition")
	for ek_s in ["era_shift", "era_shift_1993", "era_shift_2003", "era_shift_2014"]:
		ov._play_sfx(String(ek_s))
		_assert((audio.get("_sfx_cache") as Dictionary).has(String(ek_s)), "Era Transition: %s SFX synthesizes and caches cleanly" % String(ek_s))

	ov.stop()
	root.remove_child(layer)
	layer.free()
	audio.free()


func _test_event_dialog_and_era3_skyline(city: CityMapView) -> void:
	# 1. EventDialogPanel smart art_key & stamp derivation
	_assert(EventDialogPanel._resolve_era_art_key({}, "winter_hunt_2000", "资本寒冬", "互联网泡沫") == "event_dotcom_winter", "EventDialog Art: winter -> event_dotcom_winter")
	_assert(EventDialogPanel._resolve_era_art_key({}, "ev_2009_3g_mobile", "", "3G 牌照发放 · 移动互联") == "event_mobile_wave", "EventDialog Art: mobile/3G -> event_mobile_wave")
	_assert(EventDialogPanel._resolve_era_art_key({}, "std_war_2018", "", "芯片光刻标准突围") == "event_chip_breakthrough", "EventDialog Art: chip/std -> event_chip_breakthrough")
	_assert(EventDialogPanel._resolve_era_art_key({}, "ev_2020_ai", "", "大模型与算力纪元") == "event_ai_compute", "EventDialog Art: AI/compute -> event_ai_compute")
	_assert(EventDialogPanel._resolve_era_art_key({}, "ev_2019_star_market", "", "科创板鸣锣上市") == "event_ipo_gong", "EventDialog Art: IPO -> event_ipo_gong")
	_assert(EventDialogPanel._resolve_era_art_key({"art_key": "era_2010s"}, "ev_any", "", "任意") == "era_2010s", "EventDialog Art: explicit art_key preserved")
	for ak in ["event_dotcom_winter", "event_mobile_wave", "event_chip_breakthrough", "event_ai_compute", "event_ipo_gong"]:
		_assert(ThemeFactory.get_era_banner_tex(2016, String(ak)) != null, "EventDialog Art: banner texture loads for %s" % String(ak))

	_assert(String(EventDialogPanel._resolve_era_stamp("liquidity_crisis_1", "财务危急", "现金告急", true)["text"]) == "⚠ 危急", "EventDialog Stamp: danger -> ⚠ 危急")
	_assert(String(EventDialogPanel._resolve_era_stamp("std_bus", "", "行业标准之战", false)["text"]) == "⚡ 标准之战", "EventDialog Stamp: std -> ⚡ 标准之战")
	_assert(String(EventDialogPanel._resolve_era_stamp("winter_2008", "", "资本寒冬", false)["text"]) == "❄ 资本寒冬", "EventDialog Stamp: winter -> ❄ 资本寒冬")
	_assert(String(EventDialogPanel._resolve_era_stamp("ev_overseas_1", "", "硬科技出海远征", false)["text"]) == "🌏 出海远征", "EventDialog Stamp: overseas -> 🌏 出海远征")
	_assert(String(EventDialogPanel._resolve_era_stamp("ev_eco_1", "", "平台生态升级", false)["text"]) == "🌐 平台生态", "EventDialog Stamp: eco -> 🌐 平台生态")
	_assert(String(EventDialogPanel._resolve_era_stamp("ev_1984_street", "", "中关村电子一条街", false)["text"]) == "★ 时代号外", "EventDialog Stamp: default -> ★ 时代号外")

	var ev_box: VBoxContainer = VBoxContainer.new()
	var prev_ev: Dictionary = _state.pending_era_event
	_state.pending_era_event = {
		"id": "std_chip_2018",
		"year": 2018,
		"title": "国产芯片标准之战",
		"desc": "上下游联合制定开放接口规范。",
		"choices": [{"label": "牵头制定标准（声望+3）", "action": "none"}],
	}
	EventDialogPanel.render_era_event(ev_box, _state, func(_i: int) -> void: pass)
	var stamps_found: Array = ev_box.find_children("*", "", true, false)
	var has_angled_stamp: bool = false
	for sn in stamps_found:
		if sn is UiWidgets.AngledClearStamp:
			has_angled_stamp = true
			break
	_assert(has_angled_stamp, "EventDialog Stamp: render_era_event mounts non-overlapping AngledClearStamp")
	_state.pending_era_event = prev_ev
	ev_box.free()

	# 2. Night waterfall subdued emission & Era 3 (2014+) skyline evolution
	var mq: Node3D = city.get("_maquette")
	if mq != null:
		var wf_sh: Shader = mq.get("_waterfall_shader") as Shader
		_assert(wf_sh != null and wf_sh.code.find("EMISSION = night_col * n_k * 0.18") >= 0 and wf_sh.code.find("EMISSION = col * smoothstep(0.28, 0.86, u_night) * 0.62") < 0,
			"Night Waterfall: emission subdued from 0.62 to 0.18 deep-sea blue")
		var saved_yr: int = _state.year
		_state.year = 1984
		mq.rebuild_buildings_if_needed(true)
		var boxes_84: Dictionary = mq.get("_landmark_boxes") as Dictionary
		var hq_h_84: float = (boxes_84.get(1, {}) as Dictionary).get("aabb", AABB()).size.y
		_state.year = 2016
		mq.rebuild_buildings_if_needed(true)
		var boxes_16: Dictionary = mq.get("_landmark_boxes") as Dictionary
		var hq_h_16: float = (boxes_16.get(1, {}) as Dictionary).get("aabb", AABB()).size.y
		var batch_r16: Node3D = mq.get("_batch_root")
		var drone_mmi: MultiMeshInstance3D = mq.get("_drone_body_mmi")
		_assert(hq_h_16 > hq_h_84 + 30.0, "3D Era 3 Skyline: 2016 flagship HQ rises markedly above 1984 (%.1f vs %.1f)" % [hq_h_16, hq_h_84])
		_assert(drone_mmi != null and drone_mmi.visible, "3D Era 3 Skyline: low-altitude drones visible in 2016")
		_assert(batch_r16 != null and batch_r16.get_child_count() <= 105, "3D Era 3 Skyline: full-city MultiMesh batches stay lean <= 105 (got %d)" % (batch_r16.get_child_count() if batch_r16 != null else -1))
		_state.year = saved_yr
		mq.rebuild_buildings_if_needed(true)


func _test_profile_store_and_platform_bridge(data: DataLoader) -> void:
	# PlatformBridge safe no-op checks
	_assert(not PlatformBridge.is_steam_active(), "PlatformBridge: is_steam_active() == false without Steam singleton")
	_assert(not PlatformBridge.unlock_achievement("ach_first_million"), "PlatformBridge: unlock_achievement() safely returns false")
	PlatformBridge.sync_all_achievements({"ach_first_million": "2026-12-05"})
	_assert(PlatformBridge.get_save_dir() == "user://", "PlatformBridge: get_save_dir() == user://")
	_assert(not PlatformBridge.is_steam_overlay_active(), "PlatformBridge: is_steam_overlay_active() == false")

	# ProfileStore 26 canonical achievements (16 legacy + 7 v3.7 + 3 v3.8)
	_assert(ProfileStore.ACHIEVEMENTS.size() == 26, "ProfileStore: defines 26 canonical ach_* entries (got %d)" % ProfileStore.ACHIEVEMENTS.size())
	var seen_ids: Dictionary = {}
	var valid_defs: bool = true
	for a in ProfileStore.ACHIEVEMENTS:
		var aid: String = String(a.get("id", ""))
		if not aid.begins_with("ach_") or seen_ids.has(aid) or String(a.get("title", "")).is_empty() or String(a.get("desc", "")).is_empty():
			valid_defs = false
		seen_ids[aid] = true
	_assert(valid_defs and seen_ids.size() == 26, "ProfileStore: all 26 achievement definitions have unique ach_* IDs & labels")

	# Persistence + unlock + Top 10 Hall of Fame sorting + cleanup
	var tmp_prof: String = "user://zgc_v2_stage2_test_profile.cfg"
	var tmp_abs: String = ProjectSettings.globalize_path(tmp_prof)
	if FileAccess.file_exists(tmp_abs):
		DirAccess.remove_absolute(tmp_abs)

	_assert(ProfileStore.unlock_achievement("ach_first_million", tmp_prof), "ProfileStore: first unlock returns true")
	_assert(not ProfileStore.unlock_achievement("ach_first_million", tmp_prof), "ProfileStore: duplicate unlock returns false")
	_assert(not ProfileStore.unlock_achievement("ach_unknown_xyz", tmp_prof), "ProfileStore: unknown achievement id rejected")
	_assert(ProfileStore.get_unlocked_map(tmp_prof).has("ach_first_million"), "ProfileStore: unlocked achievement persisted to disk")

	# 提前功成身退不算完整通关；正式终局应替换同一局的阶段成绩，而非重复计数。
	var early_prof: String = tmp_prof + ".early"
	var st_early: GameState = TurnEngine.create_new_game(data, "speculator", "提前结算回归", 4999)
	st_early.turn_index = 12
	ProfileStore.record_hall_of_fame_run(st_early, {"score": 12, "grade": "C", "net_worth": st_early.cash}, early_prof)
	var early_data: Dictionary = ProfileStore.load_profile(early_prof)
	_assert((early_data["completed_protags"] as Dictionary).is_empty() and not (early_data["achievements"] as Dictionary).has("ach_all_five_protags"), "ProfileStore: early retirement never counts as protagonist completion")
	st_early.year = 2026
	st_early.month = 12
	st_early.completed_43_years = true
	ProfileStore.record_hall_of_fame_run(st_early, {"score": 66, "grade": "A", "net_worth": 3000000}, early_prof)
	var final_data: Dictionary = ProfileStore.load_profile(early_prof)
	var final_hof: Array = final_data["hall_of_fame"] as Array
	_assert(final_hof.size() == 1 and int(final_data["runs_completed"]) == 1 and not bool((final_hof[0] as Dictionary).get("early_retirement", true)), "ProfileStore: terminal result replaces early snapshot without double-counting run")
	_assert((final_data["completed_protags"] as Dictionary).has("speculator") and (final_data["achievements"] as Dictionary).has("ach_full_43_years"), "ProfileStore: genuine 1984—2026 completion records protagonist and full-history achievement")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(early_prof))

	var protags: Array = ["speculator", "heir", "tsinghua", "researcher", "comeback"]
	for i in range(12):
		var st_r: GameState = TurnEngine.create_new_game(data, String(protags[i % 5]), "荣耀公司_%d" % i, 5000 + i)
		st_r.year = 2026
		st_r.month = 12
		st_r.completed_43_years = true
		var sc: int = 40 + ((i * 13) % 60)
		var er: Dictionary = {"score": sc, "grade": "SSS" if sc >= 95 else "S", "net_worth": 2000000 * (i + 1), "own_products": 4}
		ProfileStore.record_hall_of_fame_run(st_r, er, tmp_prof)

	var hof: Array = ProfileStore.get_hall_of_fame(tmp_prof)
	_assert(hof.size() == 10, "ProfileStore: Hall of Fame keeps Top 10 runs (got %d)" % hof.size())
	var sorted_ok: bool = true
	for hi in range(hof.size() - 1):
		var a_s: int = int(hof[hi].get("score", 0))
		var b_s: int = int(hof[hi + 1].get("score", 0))
		if a_s < b_s or (a_s == b_s and int(hof[hi].get("net_worth", 0)) < int(hof[hi + 1].get("net_worth", 0))):
			sorted_ok = false
	_assert(sorted_ok, "ProfileStore: Hall of Fame strictly sorted by score desc, then net_worth desc")

	# 破产分层：高分破产局不得压过任何通关局（否则荣耀榜第一名会是评级 D）。
	# 用独立 profile 验证，避免与上面已满 10 条的榜单互相干扰（Top 10 截断会丢掉末位）。
	var tmp_bk: String = tmp_prof + ".bk"
	var st_bk_hof: GameState = TurnEngine.create_new_game(data, "tsinghua", "破产高分局", 5999)
	st_bk_hof.bankrupt = true
	st_bk_hof.cash = -3800000
	# 破产局 score 故意给到 104（满分），仍必须排在所有通关局之后
	ProfileStore.record_hall_of_fame_run(st_bk_hof, {"score": 104, "grade": "D", "net_worth": 74166982, "own_products": 14}, tmp_bk)
	var st_ok_hof: GameState = TurnEngine.create_new_game(data, "tsinghua", "通关低分局", 5998)
	ProfileStore.record_hall_of_fame_run(st_ok_hof, {"score": 40, "grade": "B", "net_worth": 100000, "own_products": 1}, tmp_bk)
	var hof2: Array = ProfileStore.get_hall_of_fame(tmp_bk)
	_assert(hof2.size() == 2, "ProfileStore: bankrupt-tier probe board keeps both runs (got %d)" % hof2.size())
	_assert(not bool(hof2[0].get("bankrupt", false)), "ProfileStore: a 104-point bankrupt run must NOT outrank a 40-point survivor")
	_assert(bool(hof2[1].get("bankrupt", false)), "ProfileStore: the bankrupt run is kept (not dropped) and ranked last")
	var bk_all_last: bool = true
	var seen_bk: bool = false
	for e_h in hof2:
		var is_b: bool = bool(e_h.get("bankrupt", false))
		if is_b:
			seen_bk = true
		elif seen_bk:
			bk_all_last = false
	_assert(bk_all_last, "ProfileStore: all bankrupt runs sort after every non-bankrupt run")
	if FileAccess.file_exists(ProjectSettings.globalize_path(tmp_bk)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_bk))
	# 旧存档缺 bankrupt 字段时按未破产处理，不得因缺字段而误判为破产
	var legacy_a: Dictionary = {"score": 90, "net_worth": 100}
	var legacy_b: Dictionary = {"score": 95, "net_worth": 200, "bankrupt": true}
	_assert(ProfileStore._hof_ranks_before(legacy_a, legacy_b), "ProfileStore: legacy entry without bankrupt field ranks before a bankrupt entry")
	_assert(ProfileStore.get_unlocked_map(tmp_prof).has("ach_all_five_protags"), "ProfileStore: completing all 5 protagonists unlocks ach_all_five_protags")

	if FileAccess.file_exists(tmp_abs):
		DirAccess.remove_absolute(tmp_abs)
	_assert(not FileAccess.file_exists(tmp_abs), "ProfileStore: cleaned up temporary test profile cleanly")


func _test_mobile_map_resolution() -> void:
	for screen: Vector2i in [Vector2i(3184, 2232), Vector2i(2232, 2048), Vector2i(3840, 2160)]:
		var standard := CityMapView._map_render_size(screen.x, screen.y, "medium", true)
		var high := CityMapView._map_render_size(screen.x, screen.y, "high", true)
		_assert(high.x > standard.x and high.y > standard.y, "Mobile Map %s: high %s exceeds standard %s" % [screen, high, standard])
		_assert(high.x <= 2400 and high.x * high.y <= 2880000, "Mobile Map %s: high stays within pixel budget" % screen)
		_assert(absf(high.y - float(high.x) * screen.y / screen.x) <= 1.0, "Mobile Map %s: preserves aspect ratio" % screen)
	_assert(CityMapView._map_render_size(2400, 1080, "high", true) == Vector2i(2400, 1080), "Mobile Map: native ultrawide phone resolution")
	_assert(CityMapView._map_render_size(3200, 1440, "high", true) == Vector2i(2400, 1080), "Mobile Map: ultrawide width cap")


func _test_mobile_touch_and_safe_area(city: CityMapView) -> void:
	var mq: Node3D = city.get("_maquette")
	_assert(mq != null, "Mobile Touch: maquette present")
	if mq != null:
		var dist0: float = float(mq.get("_goal_dist"))
		var target0: Vector3 = mq.get("_goal_target")
		var t0: InputEventScreenTouch = InputEventScreenTouch.new()
		t0.index = 0
		t0.pressed = true
		t0.position = Vector2(500, 400)
		city._gui_input(t0)
		var t1: InputEventScreenTouch = InputEventScreenTouch.new()
		t1.index = 1
		t1.pressed = true
		t1.position = Vector2(700, 400)
		city._gui_input(t1)
		_assert(bool(city.get("_multi_touch_active")), "Mobile Touch: 2-finger touch activates multi-touch mode")
		var d1: InputEventScreenDrag = InputEventScreenDrag.new()
		d1.index = 1
		d1.position = Vector2(820, 460)
		city._gui_input(d1)
		_assert(is_equal_approx(float(mq.get("_goal_dist")), dist0), "Mobile Touch: defer until both fingers updated")
		city._flush_touch_motion()
		var dist1: float = float(mq.get("_goal_dist"))
		var target1: Vector3 = mq.get("_goal_target")
		_assert(dist1 < dist0, "Mobile Touch: 2-finger pinch spread zooms camera closer (%.1f < %.1f)" % [dist1, dist0])
		_assert(target1.distance_to(target0) > 0.1, "Mobile Touch: 2-finger drag pans camera target")
		t0.pressed = false
		t1.pressed = false
		city._gui_input(t0)
		city._gui_input(t1)
		_assert(not bool(city.get("_multi_touch_active")), "Mobile Touch: releasing all fingers exits multi-touch mode")

	var main_script: GDScript = load("res://scenes/main.gd")
	var pad: Dictionary = main_script.call("compute_safe_area_insets", Rect2i(96, 0, 2304, 1032), Rect2i(0, 0, 2400, 1080), Vector2(1822.0, 820.0))
	_assert(absf(float(pad["left"]) - 72.88) < 1.0, "Mobile SafeArea: left punch-hole inset scales to UI units (got %.2f)" % float(pad["left"]))
	_assert(absf(float(pad["bottom"]) - 36.44) < 1.0, "Mobile SafeArea: bottom gesture-bar inset scales to UI units (got %.2f)" % float(pad["bottom"]))
	_assert(is_zero_approx(float(pad["right"])) and is_zero_approx(float(pad["top"])), "Mobile SafeArea: unaffected edges stay 0")


func _test_map_ad_campaigns(city: CityMapView) -> void:
	var mq: Node3D = city.get("_maquette")
	_assert(mq != null and _state != null, "Map Ads: maquette and state ready")
	if mq == null or _state == null:
		return
	var airship: Node3D = mq.get("_airship")
	var sum0: Dictionary = MarketSim.active_ad_summary(_state)
	_assert(int(sum0["active_count"]) == 0, "Map Ads: initial active_count == 0")
	_assert(airship != null and airship.visible and not bool(mq.call("is_airship_ad_active")), "Map Ads: 1984 city airship always cruises visibly in idle state before ads")

	# Pick first agency (or sign one) and toggle Tier 1 -> Tier 2 -> clear
	if _state.agencies.is_empty():
		var cand: Array = MarketSim.available_catalog(_state, _data)
		if not cand.is_empty():
			MarketSim.sign_agency(_state, _data, int((cand[0] as Dictionary)["pid"]))
	_assert(not _state.agencies.is_empty(), "Map Ads: has at least 1 agency product to advertise")
	var pkey: String = "ag:%d" % int(_state.agencies[0]["pid"])
	var r1: Dictionary = MarketSim.set_product_ad_tier(_state, pkey, 1)
	_assert(bool(r1["ok"]), "Map Ads: Tier 1 ad activation succeeds")
	city.refresh_3d_buildings()
	var sum1: Dictionary = MarketSim.active_ad_summary(_state)
	var anchors1: Array[Dictionary] = mq.call("get_map_label_anchors")
	var ad_a1: Dictionary = {}
	for a in anchors1:
		if String(a.get("kind", "")) == "ad_banner":
			ad_a1 = a
	_assert(int(sum1["active_count"]) == 1 and int(sum1["max_tier"]) == 1, "Map Ads: Tier 1 summary accurate")
	_assert(String(ad_a1.get("spot", "")) == "hq", "Map Ads: Tier 1 mounts HQ rooftop ad banner anchor")
	_assert(airship.visible and not bool(mq.call("is_airship_ad_active")), "Map Ads: Tier 1 keeps airship in idle cruise without ad banner")

	var r2: Dictionary = MarketSim.set_product_ad_tier(_state, pkey, 2)
	_assert(bool(r2["ok"]), "Map Ads: Tier 2 ad activation succeeds")
	city.refresh_3d_buildings()
	var anchors2: Array[Dictionary] = mq.call("get_map_label_anchors")
	var ad_a2: Dictionary = {}
	for a in anchors2:
		if String(a.get("kind", "")) == "ad_banner":
			ad_a2 = a
	_assert(String(ad_a2.get("spot", "")) == "mall", "Map Ads: Tier 2 upgrades primary banner to Electronics Mall screen")
	_assert(airship.visible and bool(mq.call("is_airship_ad_active")), "Map Ads: Tier 2 activates advertising airship banner even in 1984")

	var rc: Dictionary = MarketSim.clear_all_ads(_state)
	_assert(bool(rc["ok"]), "Map Ads: clear_all_ads clears active campaigns")
	city.refresh_3d_buildings()
	var anchors3: Array[Dictionary] = mq.call("get_map_label_anchors")
	var has_ad_after: bool = false
	for a in anchors3:
		if String(a.get("kind", "")) == "ad_banner":
			has_ad_after = true
	_assert(not has_ad_after and airship.visible and not bool(mq.call("is_airship_ad_active")), "Map Ads: clearing ads removes banner and returns airship to idle cruise")

	# Company-level map brand ad tiers (1=canal, 2=mall screen, 3=airship + custom slogan + monthly rep + save round-trip)
	var saved_cash: int = _state.cash
	_state.cash = 1000
	var r_poor: Dictionary = MarketSim.set_company_ad_tier(_state, 2, "中关村之光")
	_assert(not bool(r_poor["ok"]) and _state.company_ad_tier == 0, "Company Ads: insufficient cash blocks activating Tier 2")
	_state.cash = maxi(saved_cash, 200000)
	var r_co3: Dictionary = MarketSim.set_company_ad_tier(_state, 3, "科技改变世界")
	_assert(bool(r_co3["ok"]) and _state.company_ad_tier == 3 and _state.company_ad_slogan == "科技改变世界", "Company Ads: Tier 3 + slogan activates cleanly")
	_assert(MarketSim.total_monthly_ad_spend(_state) >= MarketSim.company_ad_cost(_state, 3), "Company Ads: total_monthly_ad_spend includes company ad cost")
	city.refresh_3d_buildings()
	var anchors_co: Array[Dictionary] = mq.call("get_map_label_anchors")
	var co_banner: Dictionary = {}
	for a in anchors_co:
		if String(a.get("kind", "")) == "ad_banner" and String(a.get("spot", "")) == "mall":
			co_banner = a
	_assert(String(co_banner.get("title", "")).find("科技改变世界") >= 0, "Company Ads: custom slogan renders on Electronics Mall map banner")
	_assert(airship.visible and String(mq.call("get_airship_ad_text")).find("科技改变世界") >= 0, "Company Ads: Tier 3 launches advertising airship with visible slogan in 1984")
	var hull_mi: MeshInstance3D = mq.get("_airship_hull_mesh") as MeshInstance3D
	var ship_sp: MeshInstance3D = mq.get("_airship_spotlight") as MeshInstance3D
	_assert(hull_mi != null and hull_mi.material_override == mq.get("_mat_airship_gold") and ship_sp != null and ship_sp.visible, "Company Ads: Tier 3 switches airship hull to gilded gold material and enables downward spotlight beam")
	# Automated 36-angle orbit visibility & click hit-test regression guard
	mq.call("set_camera_preset", "overview", false)
	var svp_ad: SubViewport = city.get("_sub_vp")
	var in_scr_36: int = 0
	var last_air_scr: Vector2 = Vector2(-9999.0, -9999.0)
	if svp_ad != null and svp_ad.size.x > 0 and svp_ad.size.y > 0:
		for ang_i in range(36):
			mq.call("_step_fountain_and_airship", float(ang_i), 0.0)
			var awp_t: Vector3 = mq.call("get_airship_world_pos")
			var avp_t: Vector2 = mq.call("project_world_pos", awp_t)
			if avp_t.x > -200.0:
				var u_a: float = avp_t.x / float(svp_ad.size.x)
				var v_a: float = avp_t.y / float(svp_ad.size.y)
				if u_a > 0.05 and u_a < 0.95 and v_a > 0.12 and v_a < 0.88:
					in_scr_36 += 1
				var avp_hit: Vector2 = mq.call("project_world_pos", awp_t + Vector3(0.0, 4.5, 0.0))
				last_air_scr = city.call("_subvp_to_local_pos", avp_hit)
	_assert(in_scr_36 == 36, "Airship Orbit: 36/36 full-circle angles remain inside safe overview viewport (got %d/36)" % in_scr_36)
	var air_pick: int = int(city.call("_pick_3d_landmark", last_air_scr))
	_assert(air_pick == -100, "Airship HitTest: clicking projected airship position returns -100 without error (got %d)" % air_pick)
	var rep_before: int = _state.reputation
	var co_ev: Array = []
	MarketSim.settle_company_ad_monthly(_state, co_ev)
	_assert(_state.reputation == mini(98, rep_before + 2), "Company Ads: monthly settlement grants +2 reputation for Tier 3")
	var rt_st: GameState = GameState.from_dict(_state.to_dict())
	_assert(rt_st.company_ad_tier == 3 and rt_st.company_ad_slogan == "科技改变世界", "Company Ads: tier & slogan round-trip through save dict")
	MarketSim.set_company_ad_tier(_state, 0, "")
	_state.cash = saved_cash
	_state.reputation = rep_before
	city.refresh_3d_buildings()

	# Smooth 16-milestone scoring + Own ROI break-even/blockbuster + Industry Standard Summit + Expanded content
	_assert(ProgressionSim.milestone_score(0) == 0 and ProgressionSim.milestone_score(8) == 16, "Milestone Score: first 8 milestones grant 2 pts each")
	_assert(ProgressionSim.milestone_score(13) > ProgressionSim.milestone_score(9), "Milestone Score: 13 milestones strictly beats 9 milestones (%d > %d)" % [ProgressionSim.milestone_score(13), ProgressionSim.milestone_score(9)])
	_assert(ProgressionSim.milestone_score(16) == 26 and ProgressionSim.milestone_score(16) > ProgressionSim.milestone_score(15), "Milestone Score: 16/16 hits 26 cap with marginal gain")
	var mock_op: Dictionary = {"dev_cost": 40000, "total_gross_profit": 42000, "patent_income_total": 0}
	var roi_be: Dictionary = MarketSim.own_product_roi(mock_op)
	_assert(bool(roi_be["broken_even"]) and not bool(roi_be["blockbuster"]) and int(roi_be["roi_pct"]) == 105, "Own ROI: detects break-even accurately")
	mock_op["total_gross_profit"] = 128000
	var roi_bb: Dictionary = MarketSim.own_product_roi(mock_op)
	_assert(bool(roi_bb["blockbuster"]), "Own ROI: detects 3x blockbuster hit")
	var st_sm: GameState = TurnEngine.create_new_game(_data, "heir", "生态标准科技", 202611)
	_assert(not bool(RivalrySim.industry_summit_info(st_sm)["unlocked"]), "Industry Summit: locked in 1984 before IPO")
	st_sm.year = 2002
	st_sm.turn_index = 216
	st_sm.reputation = 72
	st_sm.rep_progress = 0.0
	st_sm.cash = 1000000
	var sm_r1: Dictionary = RivalrySim.host_industry_summit(st_sm)
	# 声望走统一入口：名义 +8 按当前声望折算（rep 72 落在 0.041 段 → 0.328），
	# 不足 1 点进 rep_progress 小数池结转，故整数声望此处不变。
	var sm_scaled: float = 8.0 * GameState.rep_gain_rate(72)
	_assert(bool(sm_r1["ok"]) and int(st_sm.mission_used_turns.get("summits_hosted", 0)) == 1
		and st_sm.reputation == 72 and is_equal_approx(st_sm.rep_progress, sm_scaled),
		"Industry Summit: hosts cleanly; nominal +8 rep scaled to pool (rep=%d pool=%.3f)" % [st_sm.reputation, st_sm.rep_progress])
	var sm_r2: Dictionary = RivalrySim.host_industry_summit(st_sm)
	_assert(not bool(sm_r2["ok"]), "Industry Summit: 12-month cooldown blocks immediate repeat")
	_assert(_data.era_events.size() >= 46 and _data.catalog_products.size() >= 157 and _data.talents.size() >= 81, "Expanded Content: 46+ era events, 157+ products, 81+ talents loaded")

	# Price realism & Macro Economy Cycle regressions
	var max_raw_sal: int = 0
	for td_s in _data.talents:
		max_raw_sal = maxi(max_raw_sal, int(td_s.get("monthly_salary", 0)))
	_assert(max_raw_sal <= 1200, "Price Audit: all 81 talents use 1984 base salary scale <= 1200 (got %d)" % max_raw_sal)
	var sw_cpi_26: float = EstateSim.era_product_price_mult(2026, 0, "software")
	var ai_cpi_20: float = EstateSim.era_product_price_mult(2020, 432, "software")
	_assert(sw_cpi_26 >= 1.8 and sw_cpi_26 <= 2.25 and is_equal_approx(ai_cpi_20, 1.0), "Price Audit: tech CPI lifts 1984 software gently (%.2fx) while 2020 AI starts at 1.0x" % sw_cpi_26)
	var cyc_win: Dictionary = EstateSim.macro_cycle_info(2008, 6)
	var cyc_boom: Dictionary = EstateSim.macro_cycle_info(2024, 6)
	_assert(String(cyc_win["code"]) == "winter" and float(cyc_win["property_mult"]) < 0.90, "Macro Cycle: 2008 winter offers counter-cyclical property discount")
	_assert(String(cyc_boom["code"]) == "boom" and float(cyc_boom["demand_mult"]) > 1.08, "Macro Cycle: 2024 boom boosts consumer demand")
	var lm14: Dictionary = _data.landmarks_by_id[14]
	_assert(EstateSim.effective_buy_price(lm14, 2008, 6) < EstateSim.current_buy_price(lm14, 2008), "Macro Cycle: effective_buy_price applies 2008 winter bargain discount")
