extends SceneTree

# v3.7 通知预算与 23 项成就四段线索自动化测试套件。

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("ASSERT FAILED: " + msg)
		print("  [FAIL] " + msg)


func _init() -> void:
	print("=== ZGC V2 v3.7 Notice Budget & 23-Achievement Suite ===")
	var data: DataLoader = DataLoader.load_all("res://data")
	_assert(data.is_valid(), "DataLoader loads all 9 files cleanly")

	_test_notice_budget_unit(data)
	_test_43y_notice_budget(data)
	_test_preunlocked_profile_zero_toasts(data)
	_test_achievement_stages_and_short_run(data)

	print("NOTICE_BUDGET_RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _test_notice_budget_unit(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "tsinghua", "预算科技", 101, 1, "1984")
	# 单月超过 2 条 T1 自动合并
	var raw_ev: Array = [
		{"type": "trade_notice", "tier": 1, "title": "到港1", "text": "a"},
		{"type": "trade_notice", "tier": 1, "title": "到港2", "text": "b"},
		{"type": "trade_notice", "tier": 1, "title": "到港3", "text": "c"},
		{"type": "tech_completed", "tier": 1, "title": "科技完成", "text": "d"},
		{"type": "trade_incident", "tier": 2, "title": "在途突发", "text": "e"},
		{"type": "era_v37", "tier": 4, "title": "事件1", "text": "f"},
		{"type": "era_v37", "tier": 4, "title": "事件2", "text": "g"},
	]
	var res: Dictionary = NoticeFlowController.apply_v37_notice_budget(st, raw_ev)
	_assert(int(res.get("merged_t1_extra", 0)) == 3, "4 raw T1 events keep 1 + merge 3 extra into summary (<= 2 total)")
	_assert((res.get("t1_list", []) as Array).size() == 2, "T1 list strictly capped at <= 2 (1 + 1 merged summary card)")
	_assert((res.get("t2_list", []) as Array).size() == 1, "T2 trade_incident stays in drawer, never promoted to T4")
	_assert((res.get("t4_list", []) as Array).size() == 1, "Monthly T4 strictly capped at <= 1")

	# 托管档 >= 1 屏蔽常规 trade_notice
	st.trade_autopilot_tier = 1
	var res_ap: Dictionary = NoticeFlowController.apply_v37_notice_budget(st, [
		{"type": "trade_notice", "tier": 1, "title": "常规到港", "text": "x"},
		{"type": "trade_notice", "tier": 1, "title": "在途突发提醒", "text": "y"},
	])
	_assert((res_ap.get("t1_list", []) as Array).size() == 1, "Autopilot suppresses routine trade_notice but keeps incident alert")

	# 整局 T4 上限 <= 13（每月推进 1 回合检验累计封顶）
	st.trade_autopilot_tier = 0
	var run_t4_accepted: int = 1
	for _i in range(20):
		st.turn_index += 1
		var r_loop: Dictionary = NoticeFlowController.apply_v37_notice_budget(st, [
			{"type": "era_v37", "tier": 4, "title": "大事件", "text": "z"},
		])
		run_t4_accepted += (r_loop.get("t4_list", []) as Array).size()
	_assert(run_t4_accepted == NoticeFlowController.V37_T4_RUN_CAP, "Run-wide v3.7 T4 strictly capped at 13 (got %d)" % run_t4_accepted)


func _test_43y_notice_budget(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "四十三载科技", 2026, 1, "1984")
	var v37_t4_total: int = 0
	var max_v37_t4_month: int = 0
	for _m in range(516):
		if st.cash < 500000:
			st.cash += 500000
		var evs_m: Array = TurnEngine.advance_month(st, data)
		var m_t4: int = 0
		if not st.pending_era_event.is_empty():
			var eid: String = String(st.pending_era_event.get("id", ""))
			if eid.begins_with("ev_v37_"):
				m_t4 += 1
				v37_t4_total += 1
			var n_idx: int = int(st.pending_era_event.get("neutral_idx", -1))
			var chs: Array = st.pending_era_event.get("choices", []) as Array
			if n_idx < 0 or n_idx >= chs.size():
				n_idx = 0
				for ci in range(chs.size()):
					if int((chs[ci] as Dictionary).get("cash", 0)) >= 0:
						n_idx = ci
						break
			var ar: Dictionary = ProgressionSim.apply_era_choice(st, n_idx, data)
			if not bool(ar.get("ok", true)):
				st.cash += 5000000
				ProgressionSim.apply_era_choice(st, n_idx, data)
		for ev_v in evs_m:
			var et: String = String((ev_v as Dictionary).get("type", ""))
			if et == "short_war_started" or et == "short_war_defeat":
				m_t4 += 1
				v37_t4_total += 1
		max_v37_t4_month = maxi(max_v37_t4_month, m_t4)
		if st.bankrupt or st.completed_43_years:
			break
	_assert(v37_t4_total <= 13, "43-year run v3.7 T4 total <= 13 (got %d)" % v37_t4_total)
	_assert(v37_t4_total == 9, "All 9 zero-collision v3.7 historical events fired cleanly in 43y run (got %d)" % v37_t4_total)
	_assert(max_v37_t4_month <= 1, "No month fired > 1 v3.7 T4 event (max=%d)" % max_v37_t4_month)


func _test_preunlocked_profile_zero_toasts(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "满成就科技", 77, 1, "1984")
	var full_prof: Dictionary = {"achievements": {}, "completed_protags": {}}
	for a_def in ProfileStore.ACHIEVEMENTS:
		(full_prof["achievements"] as Dictionary)[String((a_def as Dictionary)["id"])] = "2026-12"
	_assert(ProfileStore.ACHIEVEMENTS.size() == 26, "ProfileStore has exactly 26 achievements")
	var prog: Dictionary = ProfileStore.achievement_progress(st, data, full_prof)
	var all_stage3: bool = true
	for k in prog.keys():
		if int((prog[k] as Dictionary).get("stage", 0)) != 3:
			all_stage3 = false
			break
	_assert(all_stage3, "Pre-unlocked profile maps all 26 achievements to stage 3")
	var tmp_p: String = "user://_tmp_notice_budget_full_prof.json"
	var fw: FileAccess = FileAccess.open(tmp_p, FileAccess.WRITE)
	if fw != null:
		fw.store_string(JSON.stringify(full_prof))
		fw.close()
	var evs: Array = []
	ProfileStore.check_achievement_hints(st, data, evs, tmp_p)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_p))
	_assert(evs.is_empty(), "Pre-unlocked profile emits 0 achievement hint toasts on new run")


func _test_achievement_stages_and_short_run(data: DataLoader) -> void:
	var st_short: GameState = TurnEngine.create_new_game(data, "tsinghua", "短剧本科技", 88, 1, "2000")
	var empty_prof: Dictionary = {"achievements": {}, "completed_protags": {}}
	var p_short: Dictionary = ProfileStore.achievement_progress(st_short, data, empty_prof)
	_assert(int((p_short["ach_full_43_years"] as Dictionary).get("stage", -1)) == 0, "Short scenario keeps ach_full_43_years at stage 0")
	_assert(int((p_short["ach_lone_summit"] as Dictionary).get("stage", -1)) == 0, "Short scenario keeps ach_lone_summit at stage 0")

	var st_1984: GameState = TurnEngine.create_new_game(data, "tsinghua", "线索科技", 99, 1, "1984")
	st_1984.trade_settled_batches = 8
	st_1984.sv_opened = true
	st_1984.sv_blueprints_done = 1
	var p_84: Dictionary = ProfileStore.achievement_progress(st_1984, data, empty_prof)
	_assert(int((p_84["ach_ocean_freight_10"] as Dictionary).get("stage", -1)) == 2, "8/10 settled batches reaches stage 2 (near)")
	_assert(int((p_84["ach_twin_cities"] as Dictionary).get("stage", -1)) == 2, "SV blueprint ready reaches stage 2 (near)")
