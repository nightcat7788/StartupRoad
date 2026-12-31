extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _opened_panel: String = ""


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _new_game(data: DataLoader, scenario: String = "1984", seed: int = 12345) -> GameState:
	var st := TurnEngine.create_new_game(data, "speculator", "商业现场测试", seed, 1, scenario)
	st.cash = 100000000
	return st


func _sign_first_agency(st: GameState, data: DataLoader) -> Dictionary:
	var p: Dictionary = {}
	for raw in MarketSim.available_catalog(st, data):
		var cand: Dictionary = raw as Dictionary
		if not bool(cand.get("is_signed", false)) and int(cand.get("release_month", 0)) <= st.turn_index:
			p = cand
			break
	if p.is_empty():
		_check(false, "commercial setup: no available agency")
		return {}
	var res: Dictionary = MarketSim.sign_agency(st, data, int(p["pid"]), 20)
	_check(bool(res.get("ok", false)), "commercial setup: sign first agency (%s)" % String(res.get("msg", "")))
	return st.agencies[0] as Dictionary


func _own_hardware(st: GameState, stock: int = 40) -> void:
	st.own_products.append({
		"id": 9001, "name": "测试硬件", "category_id": 16, "category_name": "国产CPU", "kind": "hardware",
		"version": 1, "weighted_score": 82, "unit_cost": 800, "base_price": 2400, "sell_price": 2400,
		"stock": stock, "age_months": 1, "total_sold": 0,
	})


func _init() -> void:
	var data: DataLoader = DataLoader.load_all("res://data")
	_check(data.commercial_events.size() == 8, "commercial events: eight configured archetypes")
	_check(data.commercial_scenarios.size() == 3, "commercial scenarios: three configured challenges")

	# 1. 商业现场生成与真实补货
	var st := _new_game(data)
	var ag: Dictionary = _sign_first_agency(st, data)
	ag["stock"] = 4
	st.turn_index = 2
	st.pending_era_event = {}
	st.pending_npc_event = {}
	CommercialSim.tick_month(st, data, [])
	_check(not CommercialSim.pending_commercial(st).is_empty(), "commercial event: generated on every third month")
	_check(st.pending_era_event.is_empty(), "commercial event: staging does not block monthly turn")
	var staged: Dictionary = CommercialSim.pending_commercial(st)
	_check(staged.get("choices", []).size() >= 2, "commercial event: at least two choices")
	_check(not String(staged.get("desc", "")).is_empty(), "commercial event: dynamic description present")
	_opened_panel = ""
	var open_res: Dictionary = CommercialSim.open_commercial(st, func(pid: String) -> void: _opened_panel = pid)
	_check(bool(open_res.get("ok", false)) and _opened_panel == "era_event", "commercial event: panel opens staged decision")
	var cash_before: int = st.cash
	var res: Dictionary = ProgressionSim.apply_era_choice(st, 0, data)
	_check(bool(res.get("ok", false)), "commercial event: apply first executable action")
	_check(st.pending_era_event.is_empty() and not st.story_flags.has("commercial_pending"), "commercial event: cleared after successful action")
	_check(st.cash < cash_before, "commercial event: actual restock spends cash")
	_check(int(ag.get("stock", 0)) > 4, "commercial event: actual stock increased")
	_check((st.story_flags.get("commercial_log", []) as Array).size() > 0, "commercial event: result log persisted")

	# 2. 渠道压价
	var st_ch := _new_game(data, "1984", 12346)
	var ag_ch: Dictionary = _sign_first_agency(st_ch, data)
	ag_ch["stock"] = 40
	st_ch.story_flags["commercial_cycle"] = 1
	st_ch.pending_era_event = CommercialSim.build_commercial_event(st_ch, data)
	_check(String(st_ch.pending_era_event.get("commercial_kind", "")) == "channel_price", "channel event: correct kind")
	var old_price: int = int(ag_ch.get("sell_price", 0))
	var ch_res: Dictionary = ProgressionSim.apply_era_choice(st_ch, 0, data)
	_check(bool(ch_res.get("ok", false)) and int(ag_ch.get("sell_price", 0)) < old_price, "channel event: actual price reduced")

	# 3. 积压清仓
	var st_over := _new_game(data, "1984", 12347)
	var ag_over: Dictionary = _sign_first_agency(st_over, data)
	ag_over["stock"] = 120
	st_over.story_flags["commercial_cycle"] = 2
	st_over.pending_era_event = CommercialSim.build_commercial_event(st_over, data)
	_check(String(st_over.pending_era_event.get("commercial_kind", "")) == "overstock", "overstock event: correct kind")
	var over_cash: int = st_over.cash
	var over_res: Dictionary = ProgressionSim.apply_era_choice(st_over, 0, data)
	_check(bool(over_res.get("ok", false)) and st_over.cash > over_cash, "overstock event: liquidation returns cash")
	_check(st_over.agencies.is_empty(), "overstock event: cleared agency is removed")
	var st_own := _new_game(data, "1984", 12354)
	_own_hardware(st_own, 120)
	st_own.story_flags["commercial_cycle"] = 2
	st_own.pending_era_event = CommercialSim.build_commercial_event(st_own, data)
	var own_cash: int = st_own.cash
	var own_res: Dictionary = ProgressionSim.apply_era_choice(st_own, 0, data)
	_check(bool(own_res.get("ok", false)) and st_own.cash > own_cash and int(st_own.own_products[0].get("stock", -1)) == 0, "overstock event: own-product salvage executes without format errors")

	# 4. 友商价格战
	var st_rv := _new_game(data, "1984", 12348)
	st_rv.story_flags["commercial_cycle"] = 3
	st_rv.rival_price_war = {"rival_name": "测试友商", "product_name": "测试产品", "months_left": 2}
	st_rv.pending_era_event = CommercialSim.build_commercial_event(st_rv, data)
	_check(String(st_rv.pending_era_event.get("commercial_kind", "")) == "rival_bid", "rival event: correct kind")
	var rv_res: Dictionary = ProgressionSim.apply_era_choice(st_rv, 0, data)
	_check(bool(rv_res.get("ok", false)) and st_rv.rival_price_war.is_empty(), "rival event: counter-price-war executed")
	_check(st_rv.temp_sales_penalty < 0.0, "rival event: short-term sales penalty applied")

	# 5. 研发延期注资
	var st_rd := _new_game(data, "1984", 12349)
	st_rd.story_flags["commercial_cycle"] = 4
	st_rd.active_projects.append({"id": 77, "name": "延期项目", "category_id": 0, "progress": 40.0, "budget": 20000, "extra_funded": false})
	st_rd.pending_era_event = CommercialSim.build_commercial_event(st_rd, data)
	_check(String(st_rd.pending_era_event.get("commercial_kind", "")) == "rd_delay", "rd event: correct kind")
	var rd_res: Dictionary = ProgressionSim.apply_era_choice(st_rd, 0, data)
	_check(bool(rd_res.get("ok", false)) and float(st_rd.active_projects[0].get("progress", 0.0)) > 40.0, "rd event: funding advances progress")
	_check(bool(st_rd.active_projects[0].get("extra_funded", false)), "rd event: funding flag recorded")
	var st_qa := _new_game(data, "1984", 12353)
	st_qa.story_flags["commercial_cycle"] = 4
	st_qa.active_projects.append({"id": 78, "name": "封测项目", "category_id": 0, "progress": 40.0, "budget": 20000, "bug_risk": 50})
	st_qa.pending_era_event = CommercialSim.build_commercial_event(st_qa, data)
	var qa_res: Dictionary = ProgressionSim.apply_era_choice(st_qa, 1, data)
	_check(bool(qa_res.get("ok", false)) and int(st_qa.active_projects[0].get("bug_risk", 50)) < 50 and int(st_qa.active_projects[0].get("qa_passes", 0)) == 1, "rd event: QA choice executes real bug-fix pass")

	# 6. 员工忠诚
	var st_staff := _new_game(data, "1984", 12350)
	st_staff.story_flags["commercial_cycle"] = 5
	st_staff.staff.append({"id": 9002, "name": "低忠诚员工", "loyalty": 42, "mood": 40, "monthly_salary": 500, "last_raise_turn": -99, "role": "software", "room": "lab"})
	st_staff.pending_era_event = CommercialSim.build_commercial_event(st_staff, data)
	_check(String(st_staff.pending_era_event.get("commercial_kind", "")) == "staff_morale", "staff event: correct kind")
	var staff_res: Dictionary = ProgressionSim.apply_era_choice(st_staff, 0, data)
	_check(bool(staff_res.get("ok", false)) and int(st_staff.staff[0].get("loyalty", 0)) > 42, "staff event: salary raises loyalty")
	_check(int(st_staff.staff[0].get("last_raise_turn", -1)) == st_staff.turn_index, "staff event: raise turn recorded")

	# 7. 广告升降档
	var st_ad := _new_game(data, "1984", 12351)
	st_ad.story_flags["commercial_cycle"] = 6
	st_ad.company_ad_tier = 1
	st_ad.pending_era_event = CommercialSim.build_commercial_event(st_ad, data)
	_check(String(st_ad.pending_era_event.get("commercial_kind", "")) == "ad_roi", "ad event: correct kind")
	var ad_res: Dictionary = ProgressionSim.apply_era_choice(st_ad, 0, data)
	_check(bool(ad_res.get("ok", false)) and st_ad.company_ad_tier == 2, "ad event: upgrade applies tier")
	st_ad.pending_era_event = CommercialSim.build_commercial_event(st_ad, data)
	var ad_down_res: Dictionary = ProgressionSim.apply_era_choice(st_ad, 1, data)
	_check(bool(ad_down_res.get("ok", false)) and st_ad.company_ad_tier == 1, "ad event: downgrade applies tier")
	st_ad.company_ad_tier = 3
	st_ad.pending_era_event = CommercialSim.build_commercial_event(st_ad, data)
	var max_ad_choices: Array = st_ad.pending_era_event.get("choices", []) as Array
	_check(max_ad_choices.size() == 2 and String((max_ad_choices[0] as Dictionary).get("action", "")) == "ad_down", "ad event: max tier removes no-op upgrade")

	# 8. 分销交付
	var st_od := _new_game(data, "1984", 12352)
	var ag_od: Dictionary = _sign_first_agency(st_od, data)
	ag_od["stock"] = 4
	st_od.story_flags["commercial_cycle"] = 7
	st_od.pending_orders.append({"id": 12345, "client_name": "测试分销商", "product_name": "测试商品", "product_key": "ag:%d" % int(ag_od["pid"]), "qty": 2, "unit_price": 1500})
	st_od.pending_era_event = CommercialSim.build_commercial_event(st_od, data)
	_check(String(st_od.pending_era_event.get("commercial_kind", "")) == "distributor_due", "distributor event: correct kind")
	var od_res: Dictionary = ProgressionSim.apply_era_choice(st_od, 0, data)
	_check(bool(od_res.get("ok", false)) and st_od.pending_orders.is_empty(), "distributor event: order fulfilled")
	_check(int(ag_od.get("stock", 0)) == 2, "distributor event: delivered stock consumed")

	# 9. 失败重试不丢现场
	var st_bad := _new_game(data)
	st_bad.pending_era_event = {"is_commercial": true, "choices": [{"action": "unsupported_action", "label": "不支持"}]}
	var bad_res: Dictionary = ProgressionSim.apply_era_choice(st_bad, 0, data)
	_check(not bool(bad_res.get("ok", false)) and not st_bad.pending_era_event.is_empty(), "commercial event: failed action keeps card for retry")

	# 10. 剧本字段、目标与结果
	var st_sc := _new_game(data, "commercial_counter", 12360)
	_check(CommercialSim.is_challenge(st_sc), "challenge: scenario id recognized")
	_check(TurnEngine.scenario_end_year(st_sc) == 1986, "challenge: 36-month end year")
	var progress: Dictionary = CommercialSim.scenario_progress(st_sc, data)
	_check(progress.get("goals", []).size() == 3, "challenge: counter has three goals")
	_check(String(progress.get("title", "")) == "1984 柜台求生", "challenge: title loaded from data")
	_check(String(progress.get("result_text", "")).contains("进行中"), "challenge: live progress shown")
	_check(String(progress.get("result_text", "")).contains("剩余 36 月"), "challenge: counter initial countdown is 36 months")
	_check(String((progress.get("goals", []) as Array)[0].get("progress_text", "")) == "0 / 6 个月", "challenge: profit streak uses month units")
	st_sc.profitable_streak_months = 6
	_own_hardware(st_sc)
	st_sc.completed_43_years = true
	CommercialSim.finalize_if_needed(st_sc, data)
	var result: Variant = st_sc.story_flags.get("commercial_result", null)
	_check(result is Dictionary and bool(result.get("won", false)), "challenge: successful result is stored")
	_check(String((result as Dictionary).get("grade", "")) == "S", "challenge: successful grade is S")
	var st_bub := _new_game(data, "commercial_bubble", 12361)
	_check(String(CommercialSim.scenario_progress(st_bub, data).get("result_text", "")).contains("剩余 48 月"), "challenge: bubble initial countdown is 48 months")
	st_bub.completed_43_years = true
	CommercialSim.finalize_if_needed(st_bub, data)
	_check(TurnEngine.scenario_end_year(st_bub) == 2003 and st_bub.story_flags.has("commercial_result"), "challenge: bubble result stored")
	var st_sup := _new_game(data, "commercial_supply", 12362)
	_check(TurnEngine.scenario_end_year(st_sup) == 2021, "challenge: supply end year")
	var sup_progress: Dictionary = CommercialSim.scenario_progress(st_sup, data)
	_check(String(sup_progress.get("result_text", "")).contains("剩余 48 月"), "challenge: supply initial countdown is 48 months")
	var sup_goals: Array = sup_progress.get("goals", []) as Array
	_check(String(sup_goals[0].get("progress_text", "")) == "0 / 2 款" and String(sup_goals[1].get("progress_text", "")).ends_with("台/月") and String(sup_goals[3].get("progress_text", "")) == "未达成", "challenge: hardware and capacity goals use correct units")
	_check(int(sup_goals[2].get("value", -1)) == 0, "challenge: pre-opened trade routes do not count as player-operated nodes")
	var wh_res: Dictionary = GlobalTradeSim.build_overseas_warehouse(st_sup, "sea")
	_check(bool(wh_res.get("ok", false)) and st_sup.overseas_markets.has("sea") and int(CommercialSim.scenario_goals(st_sup, data)[2].get("value", 0)) == 1, "challenge: overseas warehouse becomes a real operating node")
	st_sup.completed_43_years = true
	CommercialSim.finalize_if_needed(st_sup, data)
	_check(st_sup.story_flags.has("commercial_result"), "challenge: supply result stored")

	# 10b. 最后一个经营月必须进入连盈与已保存挑战结果
	var st_final := _new_game(data, "commercial_counter", 12363)
	var ag_final: Dictionary = _sign_first_agency(st_final, data)
	ag_final["stock"] = 100
	ag_final["quality"] = 100
	ag_final["sell_price"] = int(ag_final.get("max_price", ag_final.get("sell_price", 1000)))
	_own_hardware(st_final, 100)
	st_final.reputation = 80
	st_final.office_facilities["sales"] = 2
	st_final.profitable_streak_months = 5
	st_final.year = 1986
	st_final.month = 12
	st_final.turn_index = 35
	TurnEngine.advance_month(st_final, data)
	_check(st_final.completed_43_years and st_final.profitable_streak_months == 6, "challenge: final-month fixture reaches sixth consecutive profit")
	var final_saved: Variant = st_final.story_flags.get("commercial_result", null)
	_check(final_saved is Dictionary and float((final_saved as Dictionary).get("goals", [])[0].get("value", -1)) == 6.0 and bool((final_saved as Dictionary).get("won", false)), "challenge: stored result includes final month's profit streak")

	# 11. 存读档保留非阻断现场、日志与结果
	var st_save := _new_game(data, "commercial_counter", 12370)
	var ag_save: Dictionary = _sign_first_agency(st_save, data)
	ag_save["stock"] = 4
	st_save.turn_index = 2
	CommercialSim.tick_month(st_save, data, [])
	st_save.story_flags["commercial_log"] = ["1984年01月 · 已测试"]
	var loaded: GameState = GameState.from_dict(JSON.parse_string(JSON.stringify(st_save.to_dict())))
	_check(not CommercialSim.pending_commercial(loaded).is_empty(), "save/load: staged commercial event preserved")
	_check(loaded.pending_era_event.is_empty(), "save/load: staged event stays nonblocking")
	_check((loaded.story_flags.get("commercial_log", []) as Array).size() == 1, "save/load: commercial log preserved")
	_opened_panel = ""
	var loaded_open: Dictionary = CommercialSim.open_commercial(loaded, func(pid: String) -> void: _opened_panel = pid)
	_check(bool(loaded_open.get("ok", false)) and bool(loaded.pending_era_event.get("is_commercial", false)), "save/load: staged event opens after reload")
	_check(_opened_panel == "era_event", "save/load: restored event uses era event panel")

	# 12. 面板渲染与按钮回调
	var body := VBoxContainer.new()
	CommercialPanel.render(body, loaded, data, func(pid: String) -> void: _opened_panel = pid)
	_check(body.get_child_count() > 0, "commercial panel: renders content")
	var action_btn: Button = CommercialPanel.find_button_text(body, "处理本月商业现场")
	_check(action_btn != null, "commercial panel: action button exists")
	if action_btn != null:
		action_btn.pressed.emit()
		_check(_opened_panel == "era_event", "commercial panel: action opens era event")
	body.queue_free()

	# 13. 1984 短剧本不得误领完整 43 年亿元传奇奖励；真正完整剧本保留奖励
	var st_short_ms := _new_game(data, "commercial_counter", 12380)
	st_short_ms.cash = 21800
	st_short_ms.completed_43_years = true
	ProgressionSim.check_milestones(st_short_ms, data, [])
	CommercialSim.finalize_if_needed(st_short_ms, data)
	_check(not st_short_ms.achieved_milestones.has("ms_empire") and st_short_ms.cash == 21800 and not bool(CommercialSim.scenario_progress(st_short_ms, data).get("won", false)), "challenge: short 1984 run does not grant full-history million reward")
	var st_full_ms := _new_game(data, "1984", 12381)
	st_full_ms.cash = 21800
	st_full_ms.completed_43_years = true
	ProgressionSim.check_milestones(st_full_ms, data, [])
	_check(st_full_ms.achieved_milestones.has("ms_empire") and st_full_ms.cash == 1021800, "challenge: full 1984-2026 run keeps million milestone reward")

	# 14. 非阻断现场不得覆盖主线弹窗，也不得被下一次月结覆盖
	var st_guard := _new_game(data)
	st_guard.story_flags["commercial_pending"] = {"is_commercial": true, "id": "commercial_guard", "choices": [{"action": "defer", "label": "暂缓"}]}
	st_guard.pending_era_event = data.era_events[0].duplicate(true)
	var mandatory_before: Dictionary = st_guard.pending_era_event.duplicate(true)
	var blocked_era: Dictionary = CommercialSim.open_commercial(st_guard, func(_pid: String) -> void: _opened_panel = "unexpected")
	_check(not bool(blocked_era.get("ok", false)) and st_guard.pending_era_event == mandatory_before, "commercial guard: main era event is never overwritten")
	st_guard.pending_era_event = {}
	st_guard.pending_npc_event = {"id": "npc_guard"}
	var blocked_npc: Dictionary = CommercialSim.open_commercial(st_guard, func(_pid: String) -> void: _opened_panel = "unexpected")
	_check(not bool(blocked_npc.get("ok", false)) and not st_guard.pending_npc_event.is_empty(), "commercial guard: NPC event is never overwritten")
	st_guard.pending_npc_event = {}
	st_guard.turn_index = 2
	CommercialSim.tick_month(st_guard, data, [])
	_check(String(CommercialSim.pending_commercial(st_guard).get("id", "")) == "commercial_guard", "commercial guard: unresolved event survives next scheduled month")

	print("COMMERCIAL_VERTICAL_RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)
