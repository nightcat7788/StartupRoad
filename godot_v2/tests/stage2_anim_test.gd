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

		# 2. CityMapView (daytime + braking setup BEFORE first headless _draw)
		_city_day = CityMapView.new()
		_city_day.size = Vector2(1366, 768)
		_city_day.bind(_data, _state)
		_test_city_vehicles_physics(_city_day)
		# Step the visible 1984 car pool (indices 0..7) until one is actively braking, then focus camera on it
		var found_brake: bool = false
		var brake_car_pos: Vector2 = Vector2(12.0, 12.0)
		var vis_cars: int = mini(8, _city_day._cars.size())
		for _bt in range(600):
			for ci in range(vis_cars):
				var car: Dictionary = _city_day._cars[ci]
				_city_day._step_road_agent(car, 0.05)
				if bool(car.get("braking", false)):
					found_brake = true
					brake_car_pos = _city_day.sample_road_agent_pose(car, 0.16)["pos"]
			if found_brake:
				break
		_assert(found_brake, "Vehicle Polish: braking state triggers during corner deceleration")
		_city_day.focus_on_grid(brake_car_pos.x, brake_car_pos.y, false)
		_city_day._anim_t = 0.0
		_city_day.set_process(false)
		root.add_child(_city_day)

		# 3. Second CityMapView at midnight (phase=0.5, night=1.0) so headless executes real night sky _draw()
		_city_night = CityMapView.new()
		_city_night.size = Vector2(1366, 768)
		_city_night.bind(_data, _state)
		_city_night._anim_t = GameFeelConfig.DAY_CYCLE_SEC * 0.5
		root.add_child(_city_night)

		# 4. IntroScrollOverlay
		_intro = IntroScrollOverlay.new()
		_intro.size = Vector2(1366, 768)
		root.add_child(_intro)
		return false

	if _step == 3:
		# Verify real _draw() outputs from headless first frame
		var ag_layer: Control = _city_day.get("_layer_agents")
		_assert(ag_layer != null and int(ag_layer.get("brake_light_draw_count")) > 0, "Vehicle Polish: brake_light_draw_count > 0 when braking car renders (got %d)" % (int(ag_layer.get("brake_light_draw_count")) if ag_layer != null else -1))

		_test_day_night_and_static_invariants(_city_day, _city_night)
		_test_intro_scroll_fixes(_intro)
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


func _test_city_vehicles_physics(city_v: CityMapView) -> void:
	_assert(city_v._cars.size() >= 6 and city_v._road_cells.size() >= 120, "Vehicle Polish: road graph & cars initialized")
	var dt: float = 0.05
	var max_v_step: float = maxf(GameFeelConfig.VEH_ACCEL_RATE, GameFeelConfig.VEH_DECEL_RATE) * dt + 0.001
	var max_ang_step: float = GameFeelConfig.VEH_MAX_ANGULAR_SPEED * dt + 0.001
	var v_jumps: int = 0
	var ang_jumps: int = 0
	var offroad_samples: int = 0
	var braking_events: int = 0

	# Prime initial v & angle on first tick
	for car0 in city_v._cars:
		city_v._step_road_agent(car0, dt)

	for _f in range(260):
		for car in city_v._cars:
			var v_prev: float = float(car.get("v", 1.0))
			var ang_prev: float = float(car.get("angle", 0.0))
			city_v._step_road_agent(car, dt)
			var v_now: float = float(car.get("v", 1.0))
			var ang_now: float = float(car.get("angle", 0.0))
			if absf(v_now - v_prev) > max_v_step:
				v_jumps += 1
			if absf(wrapf(ang_now - ang_prev, -PI, PI)) > max_ang_step:
				ang_jumps += 1
			if bool(car.get("braking", false)):
				braking_events += 1
			var pose: Dictionary = city_v.sample_road_agent_pose(car)
			var pos: Vector2 = pose["pos"]
			var cell: Vector2i = Vector2i(roundi(pos.x), roundi(pos.y))
			if not city_v._road_cells.has(cell):
				offroad_samples += 1

	_assert(v_jumps == 0, "Vehicle Polish: smooth velocity continuity across 260 ticks (jumps=%d)" % v_jumps)
	_assert(ang_jumps == 0, "Vehicle Polish: smooth heading angular velocity continuity across 260 ticks (jumps=%d)" % ang_jumps)
	_assert(offroad_samples == 0, "Vehicle Polish: Bezier corner sampling has 0 offroad hits across 260 ticks (hits=%d)" % offroad_samples)
	_assert(braking_events > 0, "Vehicle Polish: deceleration triggers braking flag (%d frames)" % braking_events)


func _test_day_night_and_static_invariants(city_day: CityMapView, city_night: CityMapView) -> void:
	# Day/night phase & night intensity math
	city_day._anim_t = 0.0
	_assert(is_equal_approx(city_day.get_day_phase(), 0.0) and is_equal_approx(city_day.get_night_intensity(), 0.0), "Day/Night: t=0 -> phase=0, night=0")
	city_day._anim_t = GameFeelConfig.DAY_CYCLE_SEC * 0.25
	_assert(is_equal_approx(city_day.get_day_phase(), 0.25) and is_equal_approx(city_day.get_night_intensity(), 0.5), "Day/Night: t=T/4 -> phase=0.25, night=0.5")
	city_day._anim_t = GameFeelConfig.DAY_CYCLE_SEC * 0.5
	_assert(is_equal_approx(city_day.get_day_phase(), 0.5) and is_equal_approx(city_day.get_night_intensity(), 1.0), "Day/Night: t=T/2 -> phase=0.5, night=1.0")

	# Sky palette shift verified on actual headless _draw() outputs
	var sky_day: Control = city_day.get("_layer_sky")
	var sky_night: Control = city_night.get("_layer_sky")
	var day_top: Color = sky_day.get("last_sky_top_color")
	var night_top: Color = sky_night.get("last_sky_top_color")
	_assert(day_top != night_top and night_top.v < day_top.v, "Day/Night Sky: midnight sky_top darker than daytime (day_v=%.2f night_v=%.2f)" % [day_top.v, night_top.v])

	# Hard constraint: 0 extra static_redraw_requests on ground & buildings across full 60s day/night cycle
	var g_layer: Control = city_day.get("_layer_ground")
	var b_layer: Control = city_day.get("_layer_buildings")
	g_layer.call("request_redraw_if_key_changed")
	b_layer.call("request_redraw_if_key_changed")
	var g_req0: int = int(g_layer.get("static_redraw_requests"))
	var b_req0: int = int(b_layer.get("static_redraw_requests"))
	for s_i in range(60):
		city_day._anim_t = float(s_i) * (GameFeelConfig.DAY_CYCLE_SEC / 60.0)
		g_layer.call("request_redraw_if_key_changed")
		b_layer.call("request_redraw_if_key_changed")
	_assert(int(g_layer.get("static_redraw_requests")) == g_req0, "Day/Night Static Invariant: 0 extra ground static_redraw_requests across 60s cycle (%d -> %d)" % [g_req0, int(g_layer.get("static_redraw_requests"))])
	_assert(int(b_layer.get("static_redraw_requests")) == b_req0, "Day/Night Static Invariant: 0 extra buildings static_redraw_requests across 60s cycle (%d -> %d)" % [b_req0, int(b_layer.get("static_redraw_requests"))])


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
	_assert(audio.current_era == "2000s", "IntroScroll: _finish() restores 2008 (2000s) instead of hardcoded 1984 (got %s)" % audio.current_era)

	# Explicit restore_era_year property assignment also works
	intro.restore_era_year = 2022
	intro.start_playback(audio)
	audio.set_era_year(1984)
	intro._finish()
	_assert(audio.current_era == "2020s", "IntroScroll: explicit restore_era_year=2022 restores 2020s (got %s)" % audio.current_era)
	audio.free()


func _test_profile_store_and_platform_bridge(data: DataLoader) -> void:
	# PlatformBridge safe no-op checks
	_assert(not PlatformBridge.is_steam_active(), "PlatformBridge: is_steam_active() == false without Steam singleton")
	_assert(not PlatformBridge.unlock_achievement("ach_first_million"), "PlatformBridge: unlock_achievement() safely returns false")
	PlatformBridge.sync_all_achievements({"ach_first_million": "2026-12-05"})
	_assert(PlatformBridge.get_save_dir() == "user://", "PlatformBridge: get_save_dir() == user://")
	_assert(not PlatformBridge.is_steam_overlay_active(), "PlatformBridge: is_steam_overlay_active() == false")

	# ProfileStore 16 canonical achievements
	_assert(ProfileStore.ACHIEVEMENTS.size() == 16, "ProfileStore: defines 16 canonical ach_* entries (got %d)" % ProfileStore.ACHIEVEMENTS.size())
	var seen_ids: Dictionary = {}
	var valid_defs: bool = true
	for a in ProfileStore.ACHIEVEMENTS:
		var aid: String = String(a.get("id", ""))
		if not aid.begins_with("ach_") or seen_ids.has(aid) or String(a.get("title", "")).is_empty() or String(a.get("desc", "")).is_empty():
			valid_defs = false
		seen_ids[aid] = true
	_assert(valid_defs and seen_ids.size() == 16, "ProfileStore: all 16 achievement definitions have unique ach_* IDs & labels")

	# Persistence + unlock + Top 10 Hall of Fame sorting + cleanup
	var tmp_prof: String = "user://zgc_v2_stage2_test_profile.cfg"
	var tmp_abs: String = ProjectSettings.globalize_path(tmp_prof)
	if FileAccess.file_exists(tmp_abs):
		DirAccess.remove_absolute(tmp_abs)

	_assert(ProfileStore.unlock_achievement("ach_first_million", tmp_prof), "ProfileStore: first unlock returns true")
	_assert(not ProfileStore.unlock_achievement("ach_first_million", tmp_prof), "ProfileStore: duplicate unlock returns false")
	_assert(not ProfileStore.unlock_achievement("ach_unknown_xyz", tmp_prof), "ProfileStore: unknown achievement id rejected")
	_assert(ProfileStore.get_unlocked_map(tmp_prof).has("ach_first_million"), "ProfileStore: unlocked achievement persisted to disk")

	var protags: Array = ["speculator", "heir", "tsinghua", "researcher", "comeback"]
	for i in range(12):
		var st_r: GameState = TurnEngine.create_new_game(data, String(protags[i % 5]), "荣耀公司_%d" % i, 5000 + i)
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
	_assert(ProfileStore.get_unlocked_map(tmp_prof).has("ach_all_five_protags"), "ProfileStore: completing all 5 protagonists unlocks ach_all_five_protags")

	if FileAccess.file_exists(tmp_abs):
		DirAccess.remove_absolute(tmp_abs)
	_assert(not FileAccess.file_exists(tmp_abs), "ProfileStore: cleaned up temporary test profile cleanly")
