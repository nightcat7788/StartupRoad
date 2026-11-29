extends RefCounted

const Content = preload("res://scripts/era_content.gd")
const Gameplay = preload("res://scripts/gameplay_content.gd")

const AGENCY_FEE := 10000
const AGENCY_COST := 420
const AGENCY_PRICE := 680

var state: Dictionary = {}
var rng := RandomNumberGenerator.new()
var career_archive_file := "user://zgc_career_archive.json"

func new_game(difficulty_id: String = "standard", strategy_id: String = "balanced") -> void:
	if not Content.difficulty_defs().has(difficulty_id):
		difficulty_id = "standard"
	if not Content.strategy_defs().has(strategy_id):
		strategy_id = "balanced"
	var legacy := career_profile()
	if int(Content.strategy_defs()[strategy_id].get("unlock_level", 0)) > int(legacy.level):
		strategy_id = "balanced"
	var difficulty: Dictionary = Content.difficulty_defs()[difficulty_id]
	var strategy: Dictionary = Content.strategy_defs()[strategy_id]
	rng.seed = 1984
	state = {
		"company": "新中关村科技",
		"ceo": "创业者",
		"difficulty": difficulty_id,
		"strategy": strategy_id,
		"automation_preset": "manual",
		"legacy_level": int(legacy.level), "legacy_fame": int(legacy.fame),
		"legacy_quarterly_streak": int(legacy.get("quarterlyStreak", 0)), "legacy_quarterly_bonus": int(legacy.get("quarterlyCashBonus", 0)),
		"legacy_competition_rate": int(legacy.get("competitionWinRate", 0)), "legacy_competition_bonus": int(legacy.get("competitionBrandBonus", 0)),
		"legacy_counter_rate": int(legacy.get("counterSuccessRate", 0)), "legacy_counter_discount": int(legacy.get("counterDiscount", 0)),
		"legacy_championships": int(legacy.get("seasonChampionships", 0)), "legacy_champion_streak": int(legacy.get("seasonStreak", 0)),
		"legacy_champion_cash": int(legacy.get("championCashBonus", 0)),
		"legacy_sponsor_fulfilled": legacy.get("sponsorFulfilled", {"techfund": 0, "media": 0}).duplicate(true),
		"year": 1984,
		"month": 1,
		"months": 0,
		"cash": int(difficulty.cash) + int(legacy.cashBonus) + int(legacy.get("quarterlyCashBonus", 0)) + int(legacy.get("championCashBonus", 0)),
		"rep": 10,
		"brand": mini(100, int(strategy.brand) + int(legacy.brandBonus) + int(legacy.get("competitionBrandBonus", 0))),
		"staff": 2,
		"departments": {"engineering": 2, "production": 0, "sales": 0, "unassigned": 0},
		"department_budgets": {"engineering": 0, "production": 0, "sales": 0, "maintenance": 0},
		"department_budget_preset": "custom",
		"ability": mini(100, int(strategy.ability) + int(legacy.abilityBonus)),
		"morale": mini(100, int(strategy.morale) + int(legacy.moraleBonus)),
		"awareness": mini(100, int(strategy.awareness) + int(legacy.awarenessBonus)),
		"share": 0.0,
		"office": "初创办公室",
		"office_id": "startup",
		"settings": {"auto_save": true, "show_tips": true, "sound_enabled": true, "sound_volume": 0.7, "music_enabled": true, "music_volume": 0.35, "cash_warnings": true, "order_warnings": true, "auto_advance": false, "auto_interval": 3.0, "auto_fulfill": false, "auto_maintenance": false},
		"project": {},
		"research": {},
		"patents": {},
		"specialty": "balanced",
		"specialty_year": 0,
		"products": [],
		"orders": [],
		"customer_relations": {},
		"agency": {"signed": false, "inventory": 0, "sold": 0, "revenue": 0},
		"supply_contract": {},
		"order_seq": 1,
		"product_seq": 1,
		"properties": [],
		"property_seq": 1,
		"loan": {},
		"route_stats": {"loansBorrowed": 0, "loansRepaid": 0},
		"distress_months": 0,
		"receivables": [],
		"bad_debt": 0,
		"achievements": [],
		"achievement_claims": [],
		"competition_actions": 0,
		"career_ended": false,
		"career_result": {},
		"career_recorded": false,
		"logs": [],
		"ledger": [],
		"metrics_history": [],
		"operating_history": [],
		"budget_performance_history": [],
		"current_budget_stats": {"researchGain": 0, "budgetResearchGain": 0, "productionUnits": 0, "productionSavings": 0, "orderRevenue": 0, "audits": 0, "qualityIncidents": 0},
		"auto_run_stats": {"months": 0, "cashDelta": 0, "revenue": 0, "orders": 0},
		"last_automation": {},
		"last_maintenance": {},
		"automation_log": [],
		"game_over": false,
		"last_net": 0,
		"total_revenue": 0,
		"total_projects": 0,
		"orders_completed": 0,
		"total_quality_audits": 0,
		"quarterly_active": {},
		"quarterly_options": [],
		"quarterly_history": [],
		"quarterly_streak": 0,
		"quarterly_best_streak": 0,
		"quarterly_recommendation_stats": {"shown": 0, "adopted": 0, "adoptedCompleted": 0},
		"quarterly_recommendation_outcomes": {},
		"quarterly_competition_history": [], "quarterly_rival_history": {}, "quarterly_counter": {}, "season_preparation": {}, "season_reward_choice": {}, "season_sponsor": {}, "season_sponsor_negotiation": {},
		"annual_goal": {},
		"annual_reports": [],
		"year_start_revenue": 0,
		"year_start_projects": 0,
		"pending_event": {},
		"seen_events": [],
		"business_event_seq": 0,
		"next_business_event_month": 6,
		"business_event_history": [],
		"market_modifier": {"months": 0, "factor": 1.0, "label": ""},
		"retired_products": [],
		"rivals": Gameplay.rivals(),
		"npc_pressure": {"months": 0, "factor": 1.0, "source": ""}
	}
	start_quarterly_challenge()
	record_metrics_snapshot()
	record_operating_snapshot()
	log_event("公司成立：两万元旧电脑、一间办公室，以及改变中关村的想法。", "里程碑")
	log_event("经营模式：%s · 开局策略：%s。" % [difficulty.name, strategy.name], "模式")
	log_event("本月建议：先承接商业项目，再启动第一款自研产品。", "引导")

func difficulty_info() -> Dictionary:
	return Content.difficulty_defs().get(String(state.get("difficulty", "standard")), Content.difficulty_defs()["standard"])

func strategy_info() -> Dictionary:
	return Content.strategy_defs().get(String(state.get("strategy", "balanced")), Content.strategy_defs()["balanced"])

func strategy_is_unlocked(id: String) -> bool:
	if not Content.strategy_defs().has(id):
		return false
	return int(career_profile().level) >= int(Content.strategy_defs()[id].get("unlock_level", 0))

func start_company(company_name: String, ceo_name: String, difficulty_id: String = "standard", strategy_id: String = "balanced") -> Dictionary:
	var company := company_name.strip_edges()
	var ceo := ceo_name.strip_edges()
	if company.length() < 2 or company.length() > 24:
		return fail("公司名称需要 2—24 个字符。")
	if ceo.is_empty() or ceo.length() > 16:
		return fail("CEO 姓名需要 1—16 个字符。")
	if not Content.difficulty_defs().has(difficulty_id):
		return fail("经营难度不存在。")
	if not Content.strategy_defs().has(strategy_id):
		return fail("开局策略不存在。")
	if not strategy_is_unlocked(strategy_id):
		return fail("该开局策略需要生涯 Lv.%d 解锁。" % int(Content.strategy_defs()[strategy_id].unlock_level))
	new_game(difficulty_id, strategy_id)
	state.company = company
	state.ceo = ceo
	return ok("公司创建成功。")

func set_setting(key: String, enabled: bool) -> Dictionary:
	if key not in ["auto_save", "show_tips", "sound_enabled", "music_enabled", "cash_warnings", "order_warnings", "auto_advance", "auto_fulfill", "auto_maintenance"]:
		return fail("设置项不存在。")
	state.settings[key] = enabled
	if key in ["auto_advance", "auto_fulfill", "auto_maintenance"]:
		state.automation_preset = "custom"
	return ok("设置已更新。")

func set_sound_volume(value: float) -> Dictionary:
	state.settings.sound_volume = clampf(value, 0.0, 1.0)
	return ok("音量已更新。")

func set_music_volume(value: float) -> Dictionary:
	state.settings.music_volume = clampf(value, 0.0, 1.0)
	return ok("音乐音量已更新。")

func set_auto_interval(value: float) -> Dictionary:
	if value not in [1.0, 3.0, 5.0]:
		return fail("自动月结速度仅支持 1、3、5 秒。")
	state.settings.auto_interval = value
	return ok("自动月结速度已更新。")

func automation_preset_info() -> Dictionary:
	var definitions := {
		"manual": {"name": "全手动", "desc": "全部自动策略暂停"},
		"balanced": {"name": "均衡自动", "desc": "3 秒月结＋备货交付＋维护"},
		"fast": {"name": "快速自动", "desc": "1 秒月结＋全部策略"},
		"careful": {"name": "维护优先", "desc": "5 秒月结＋维护，不自动交付"},
		"custom": {"name": "自定义", "desc": "玩家单独调整自动化开关"}
	}
	return definitions.get(String(state.get("automation_preset", "manual")), definitions["custom"])

func apply_automation_preset(id: String) -> Dictionary:
	if id not in ["manual", "balanced", "fast", "careful"]:
		return fail("自动化预设不存在。")
	if id == "manual":
		state.settings.auto_advance = false
		state.settings.auto_fulfill = false
		state.settings.auto_maintenance = false
	else:
		state.settings.auto_advance = true
		state.settings.auto_fulfill = id != "careful"
		state.settings.auto_maintenance = true
		state.settings.auto_interval = 3.0 if id == "balanced" else 1.0 if id == "fast" else 5.0
		reset_auto_run_stats()
	state.automation_preset = id
	record_automation_event("system", "preset", "应用自动化预设：" + String(automation_preset_info().name))
	return ok("自动化预设已应用：" + String(automation_preset_info().name))

func money(value: float) -> String:
	return "¥" + format_number(int(round(value)))

func format_number(value: int) -> String:
	var text := str(abs(value))
	var output := ""
	while text.length() > 3:
		output = "," + text.right(3) + output
		text = text.left(text.length() - 3)
	return ("-" if value < 0 else "") + text + output

func date_label() -> String:
	return "%d 年 %02d 月" % [state.year, state.month]

func reset_auto_run_stats() -> void:
	state.auto_run_stats = {"months": 0, "cashDelta": 0, "revenue": 0, "orders": 0}

func record_auto_run(before: Dictionary) -> void:
	var month_delta := int(state.months) - int(before.get("months", state.months))
	if month_delta <= 0:
		return
	state.auto_run_stats.months = int(state.auto_run_stats.months) + month_delta
	state.auto_run_stats.cashDelta = int(state.auto_run_stats.cashDelta) + int(state.cash) - int(before.cash)
	state.auto_run_stats.revenue = int(state.auto_run_stats.revenue) + int(state.total_revenue) - int(before.revenue)
	state.auto_run_stats.orders = int(state.auto_run_stats.orders) + int(state.orders_completed) - int(before.orders)

func auto_run_summary() -> Dictionary:
	var months := int(state.auto_run_stats.months)
	return {"months": months, "cashDelta": int(state.auto_run_stats.cashDelta), "revenue": int(state.auto_run_stats.revenue), "orders": int(state.auto_run_stats.orders), "averageCash": int(round(float(state.auto_run_stats.cashDelta) / maxi(1, months)))}

func quarterly_challenge_defs() -> Dictionary:
	return {
		"delivery": {"name": "交付冲刺", "desc": "季度内完成 2 笔客户订单。", "target": 2, "reward": 10000, "unit": "笔"},
		"research": {"name": "研发突破", "desc": "季度内新增 1 级技术专利。", "target": 1, "reward": 15000, "unit": "级"},
		"cash": {"name": "现金积累", "desc": "季度现金比期初增加 ¥20,000。", "target": 20000, "reward": 8000, "unit": "元"},
		"quality": {"name": "品质提升", "desc": "季度内完成 2 次品控审核。", "target": 2, "reward": 9000, "unit": "次"}
	}

func quarterly_scaling() -> Dictionary:
	var year_tier := mini(4, int(state.months / 12))
	var legacy_tier := clampi(int(state.get("legacy_level", 0)), 0, 3)
	var difficulty_id := String(state.get("difficulty", "standard"))
	var target_difficulty := 1.15 if difficulty_id == "hard" else 0.9 if difficulty_id == "story" else 1.0
	var reward_difficulty := 1.2 if difficulty_id == "hard" else 0.9 if difficulty_id == "story" else 1.0
	var target_factor := minf(2.0, (1.0 + float(year_tier) * 0.2 + float(legacy_tier) * 0.08) * target_difficulty)
	var reward_factor := clampf(1.0 + float(year_tier) * 0.15 + float(legacy_tier) * 0.1 + (0.2 if difficulty_id == "hard" else -0.1 if difficulty_id == "story" else 0.0), 0.8, 2.25)
	var challenge_level := maxi(1, 1 + year_tier + legacy_tier + (1 if difficulty_id == "hard" else -1 if difficulty_id == "story" else 0))
	return {"yearTier": year_tier, "legacyTier": legacy_tier, "difficulty": difficulty_id, "targetFactor": target_factor, "rewardFactor": reward_factor, "challengeLevel": challenge_level}

func quarterly_metric(id: String) -> int:
	match id:
		"delivery": return int(state.orders_completed)
		"research":
			var total := 0
			for level in state.patents.values():
				total += int(level)
			return total
		"cash": return int(state.cash)
		"quality": return int(state.get("total_quality_audits", 0))
	return 0

func _build_quarterly_challenge(id: String) -> Dictionary:
	var definition: Dictionary = quarterly_challenge_defs()[id]
	var scaling := quarterly_scaling()
	var target := maxi(1, int(ceil(float(definition.target) * float(scaling.targetFactor))))
	var reward := maxi(1000, int(round(float(definition.reward) * float(scaling.rewardFactor) / 1000.0)) * 1000)
	var desc := ""
	match id:
		"delivery": desc = "季度内完成 %d 笔客户订单。" % target
		"research": desc = "季度内新增 %d 级技术专利。" % target
		"cash": desc = "季度现金比期初增加 %s。" % money(target)
		"quality": desc = "季度内完成 %d 次品控审核。" % target
	return {
		"id": id, "name": definition.name, "desc": desc, "unit": definition.unit,
		"target": target, "reward": reward,
		"challengeLevel": int(scaling.challengeLevel), "targetFactor": float(scaling.targetFactor), "rewardFactor": float(scaling.rewardFactor),
		"startValue": quarterly_metric(id), "startMonth": int(state.months), "quarter": int(state.months / 3) + 1,
		"selectionLocked": false
	}

func start_quarterly_challenge() -> void:
	var ids := ["delivery", "research", "cash", "quality"]
	var start_index := int(state.months / 3) % ids.size()
	state.quarterly_options = []
	for offset in range(3):
		state.quarterly_options.append(ids[(start_index + offset) % ids.size()])
	state.quarterly_active = _build_quarterly_challenge(String(ids[start_index]))
	var recommendation := quarterly_recommendation()
	state.quarterly_active["recommendedId"] = String(recommendation.get("id", ""))
	state.quarterly_active["recommendationScore"] = int(recommendation.get("score", 0))

func quarterly_challenge_options() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id in state.get("quarterly_options", []):
		rows.append(_build_quarterly_challenge(String(id)))
	return rows

func quarterly_type_performance(id: String) -> Dictionary:
	var total := 0
	var completed := 0
	for entry in state.quarterly_history:
		if String(entry.get("id", "")) != id:
			continue
		total += 1
		if bool(entry.get("complete", false)):
			completed += 1
	return {"id": id, "total": total, "completed": completed, "successRate": int(round(100.0 * float(completed) / maxi(1, total))) if total > 0 else 0}

func quarterly_adoption_adjustment(id: String) -> int:
	var outcome: Dictionary = state.get("quarterly_recommendation_outcomes", {}).get(id, {})
	var adopted := int(outcome.get("adopted", 0))
	if adopted < 2:
		return 0
	var rate := float(outcome.get("completed", 0)) / adopted
	return 10 if rate >= 0.7 else -10 if rate <= 0.3 else 0

func quarterly_recommendation_effectiveness() -> Dictionary:
	var stats: Dictionary = state.get("quarterly_recommendation_stats", {})
	var shown := int(stats.get("shown", 0))
	var adopted := int(stats.get("adopted", 0))
	var completed := int(stats.get("adoptedCompleted", 0))
	return {
		"shown": shown, "adopted": adopted, "adoptedCompleted": completed,
		"adoptionRate": int(round(100.0 * float(adopted) / maxi(1, shown))) if shown > 0 else 0,
		"adoptedCompletionRate": int(round(100.0 * float(completed) / maxi(1, adopted))) if adopted > 0 else 0
	}

func quarterly_recommendation_type_stats() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id in ["delivery", "research", "cash", "quality"]:
		var outcome: Dictionary = state.get("quarterly_recommendation_outcomes", {}).get(id, {})
		var adopted := int(outcome.get("adopted", 0))
		var completed := int(outcome.get("completed", 0))
		rows.append({
			"id": id, "name": String(quarterly_challenge_defs()[id].name),
			"adopted": adopted, "completed": completed,
			"completionRate": int(round(100.0 * float(completed) / maxi(1, adopted))) if adopted > 0 else 0,
			"adjustment": quarterly_adoption_adjustment(id)
		})
	return rows

func quarterly_recommendation_trend() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var history: Array = state.quarterly_history.duplicate(true)
	history.reverse()
	for entry in history:
		if String(entry.get("recommendedId", "")).is_empty():
			continue
		rows.append({
			"label": "Q%d" % int(entry.get("quarter", 0)),
			"adoption": 100 if bool(entry.get("recommendationAdopted", false)) else 0,
			"outcome": 100 if bool(entry.get("adoptedCompleted", false)) else 0,
			"recommendedId": String(entry.get("recommendedId", "")), "selectedId": String(entry.get("id", ""))
		})
	return rows

func quarterly_recommendation() -> Dictionary:
	var options := quarterly_challenge_options()
	if options.is_empty():
		return {"available": false, "reason": "本季没有可选挑战。"}
	var drivers: Array = health_attribution().current
	var driver_id := "morale"
	var driver_label := "团队士气"
	var impact := 0
	if not drivers.is_empty():
		driver_id = String(drivers[0].id)
		driver_label = String(drivers[0].label)
		impact = int(drivers[0].impact)
	var mapped_id := "research" if driver_id == "morale" else driver_id
	var mapped_available := false
	for option in options:
		if String(option.id) == mapped_id:
			mapped_available = true
			break
	var selected: Dictionary = {}
	var selected_performance := {"total": 0, "successRate": 0}
	var selected_adjustment := 0
	var best_score := -1
	for option in options:
		var performance := quarterly_type_performance(String(option.id))
		var health_score := mini(60, impact * 2) if String(option.id) == mapped_id else 0
		var history_score := int(round(float(performance.successRate) * 0.4)) if int(performance.total) > 0 else 20
		var adoption_adjustment := quarterly_adoption_adjustment(String(option.id))
		var score := health_score + history_score + adoption_adjustment
		var active_tie := String(option.id) == String(state.quarterly_active.get("id", "")) and String(selected.get("id", "")) != String(state.quarterly_active.get("id", ""))
		if score > best_score or (score == best_score and active_tie):
			selected = option
			selected["score"] = score
			selected_performance = performance
			selected_adjustment = adoption_adjustment
			best_score = score
	var matched := String(selected.id) == mapped_id
	var history_text := "该类暂无历史记录" if int(selected_performance.total) == 0 else "该类历史成功率 %d%%" % int(selected_performance.successRate)
	var reason := ""
	if not mapped_available:
		reason = "%s是当前主要扣分项，本季无对应挑战；建议选择%s保持经营节奏，%s。" % [driver_label, selected.name, history_text]
	elif not matched:
		var mapped_performance := quarterly_type_performance(mapped_id)
		reason = "%s扣分 %d，但%s历史成功率 %d%%，高于对应挑战的 %d%%；建议选择%s。" % [driver_label, impact, selected.name, selected_performance.successRate, mapped_performance.successRate, selected.name]
	elif driver_id == "morale":
		reason = "团队士气扣分 %d；先组织培训，季度推荐研发突破积累技术优势，%s。" % [impact, history_text]
	else:
		reason = "%s扣分 %d，优先选择%s，%s。" % [driver_label, impact, selected.name, history_text]
	if selected_adjustment != 0:
		reason += " 采纳效果校正 %+d 分。" % selected_adjustment
	return {"available": true, "id": String(selected.id), "name": String(selected.name), "target": int(selected.target), "reward": int(selected.reward), "unit": String(selected.unit), "reason": reason, "driver": driver_id, "matched": matched, "option": selected, "historyRate": int(selected_performance.successRate), "historyTotal": int(selected_performance.total), "adoptionAdjustment": selected_adjustment, "score": int(selected.get("score", 0))}

func choose_quarterly_challenge(id: String) -> Dictionary:
	if not quarterly_challenge_defs().has(id) or id not in state.get("quarterly_options", []):
		return fail("该挑战不在本季度选项中。")
	var current := quarterly_challenge_info()
	if bool(current.get("selectionLocked", false)):
		return fail("当前挑战已有进度，不能更换。")
	if String(current.id) == id:
		return ok("当前已选择该挑战。")
	var recommended_id := String(current.get("recommendedId", ""))
	var recommendation_score := int(current.get("recommendationScore", 0))
	if recommended_id.is_empty():
		var before_choice := quarterly_recommendation()
		recommended_id = String(before_choice.get("id", ""))
		recommendation_score = int(before_choice.get("score", 0))
	state.quarterly_active = _build_quarterly_challenge(id)
	state.quarterly_active["recommendedId"] = recommended_id
	state.quarterly_active["recommendationScore"] = recommendation_score
	log_event("第 %d 季度选择%s。" % [state.quarterly_active.quarter, state.quarterly_active.name], "季度挑战")
	return ok("季度挑战已切换为%s。" % state.quarterly_active.name)

func quarterly_challenge_info() -> Dictionary:
	if state.quarterly_active.is_empty():
		start_quarterly_challenge()
	var info: Dictionary = state.quarterly_active.duplicate(true)
	var current := maxi(0, quarterly_metric(String(info.id)) - int(info.startValue))
	if current > 0 and not bool(state.quarterly_active.get("selectionLocked", false)):
		state.quarterly_active["selectionLocked"] = true
		info["selectionLocked"] = true
	info["current"] = current
	info["progress"] = mini(100, int(round(100.0 * float(current) / maxi(1, int(info.target)))))
	info["complete"] = current >= int(info.target)
	info["remainingMonths"] = 3 - int(state.months) % 3
	return info

func quarterly_streak_bonus(streak: int) -> int:
	return 0 if streak < 2 else mini(10000, (streak - 1) * 2000)

func quarterly_statistics() -> Dictionary:
	var completed := 0
	var total_bonus := 0
	for entry in state.quarterly_history:
		if bool(entry.get("complete", false)):
			completed += 1
		total_bonus += int(entry.get("streakBonus", 0))
	var total: int = state.quarterly_history.size()
	return {
		"total": total, "completed": completed,
		"completionRate": int(round(100.0 * float(completed) / maxi(1, total))) if total > 0 else 0,
		"currentStreak": int(state.get("quarterly_streak", 0)), "bestStreak": int(state.get("quarterly_best_streak", 0)),
		"totalBonus": total_bonus, "nextBonus": quarterly_streak_bonus(int(state.get("quarterly_streak", 0)) + 1)
	}

func quarterly_review() -> Dictionary:
	if state.quarterly_history.is_empty():
		return {"available": false, "title": "等待首次结算", "detail": "首个季度结束后生成复盘。"}
	var entry: Dictionary = state.quarterly_history[0]
	var current := int(entry.get("current", 0))
	var target := int(entry.get("target", 1))
	var title := "已达成"
	if bool(entry.get("complete", false)) and current > target:
		title = "超额完成"
	elif not bool(entry.get("complete", false)):
		title = "未达成"
	var detail := "第 %d 季度%s：%d/%d %s" % [entry.quarter, entry.name, current, target, entry.unit]
	if bool(entry.get("complete", false)):
		detail += "，获得奖励 " + money(entry.get("reward", 0))
	else:
		detail += "，还差 %d %s" % [maxi(0, target - current), entry.unit]
	return {"available": true, "title": title, "detail": detail, "entry": entry.duplicate(true)}

func quarterly_trend() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var history: Array = state.quarterly_history.duplicate(true)
	history.reverse()
	for entry in history:
		rows.append({
			"label": "Q%d" % int(entry.get("quarter", 0)), "date": String(entry.get("date", "")),
			"completion": 100 if bool(entry.get("complete", false)) else 0,
			"reward": int(entry.get("reward", 0)), "streak": int(entry.get("streak", 0))
		})
	return rows

func quarterly_rival_stats(id: String) -> Dictionary:
	var wins := 0
	var history: Array = state.get("quarterly_rival_history", {}).get(id, [])
	for entry in history:
		if bool(entry.get("won", false)):
			wins += 1
	var total := history.size()
	return {"total": total, "wins": wins, "winRate": int(round(100.0 * float(wins) / maxi(1, total))) if total > 0 else 0}

func quarterly_rival_scaling(id: String) -> Dictionary:
	var stats := quarterly_rival_stats(id)
	var adjustment := 0
	if int(stats.total) >= 4:
		adjustment = 10 if int(stats.winRate) >= 75 else -10 if int(stats.winRate) <= 25 else 0
	var label := "胜率适应 %+d" % adjustment if int(stats.total) >= 4 else "满 4 轮后动态调整"
	return {"rounds": int(stats.total), "winRate": int(stats.winRate), "adjustment": adjustment, "label": label}

func quarterly_rival_action(id: String, quarter: int) -> Dictionary:
	var definitions := {
		"xinghe": {
			"style": "渠道扩张", "cost": 4000, "counterName": "渠道联合拦截",
			"actions": [
				{"id": "channel_rollout", "name": "渠道铺货", "bonus": 2},
				{"id": "promotion", "name": "促销联动", "bonus": 3},
				{"id": "customer_care", "name": "客户深耕", "bonus": 4}
			]
		},
		"yuandong": {
			"style": "技术突破", "cost": 5000, "counterName": "技术路线反制",
			"actions": [
				{"id": "tech_push", "name": "技术攻坚", "bonus": 4},
				{"id": "hardware_update", "name": "硬件迭代", "bonus": 3},
				{"id": "patent_layout", "name": "专利布局", "bonus": 5}
			]
		},
		"beichen": {
			"style": "品质防守", "cost": 4000, "counterName": "品质标杆反制",
			"actions": [
				{"id": "software_opt", "name": "软件优化", "bonus": 3},
				{"id": "quality_audit", "name": "品质审查", "bonus": 5},
				{"id": "service_renewal", "name": "服务续约", "bonus": 4}
			]
		}
	}
	if not definitions.has(id):
		return {}
	var definition: Dictionary = definitions[id]
	var actions: Array = definition.actions
	var action: Dictionary = actions[(maxi(1, quarter) - 1) % actions.size()].duplicate(true)
	var base_cost := int(definition.cost)
	var discount := clampi(int(state.get("legacy_counter_discount", 0)), 0, 20)
	action["styleName"] = String(definition.style)
	action["baseCounterCost"] = base_cost
	action["counterDiscount"] = discount
	action["counterCost"] = maxi(0, int(round(float(base_cost) * float(100 - discount) / 100.0)))
	action["counterName"] = String(definition.counterName)
	return action

func quarterly_counter_plans(id: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var action := quarterly_rival_action(id, int(quarterly_challenge_info().quarter))
	if action.is_empty():
		return rows
	var experienced := int(quarterly_counter_stats().successes) >= 1 or int(state.get("legacy_counter_discount", 0)) > 0
	var definitions := [
		{"id": "standard", "name": "稳妥反制", "multiplier": 1.0, "reward": 2000, "brandReward": 1, "lossBrandPenalty": 0, "desc": "完整抵消行动加成，无额外风险"},
		{"id": "economy", "name": "节约反制", "multiplier": 0.6, "reward": 1000, "brandReward": 0, "lossBrandPenalty": 0, "desc": "抵消约一半行动加成，成功奖励较低"},
		{"id": "overdrive", "name": "强攻反制", "multiplier": 1.5, "reward": 3000, "brandReward": 2, "lossBrandPenalty": 2, "desc": "额外压低 2 分，失败额外损失品牌 2"}
	]
	for definition in definitions:
		var plan_id := String(definition.id)
		var unlocked := plan_id != "overdrive" or experienced
		var cost := maxi(0, int(round(float(action.counterCost) * float(definition.multiplier))))
		var reduction := int(action.bonus)
		if plan_id == "economy":
			reduction = int(ceil(float(action.bonus) * 0.5))
		elif plan_id == "overdrive":
			reduction = int(action.bonus) + 2
		var cash_after := int(state.cash) - cost
		var reserve := monthly_cost()
		var affordable := cash_after >= 0
		rows.append({
			"id": plan_id, "name": String(definition.name), "desc": String(definition.desc),
			"cost": cost, "baseCost": maxi(0, int(round(float(action.baseCounterCost) * float(definition.multiplier)))),
			"discount": int(action.counterDiscount), "reduction": reduction,
			"reward": int(definition.reward), "brandReward": int(definition.brandReward),
			"lossBrandPenalty": int(definition.lossBrandPenalty), "unlocked": unlocked,
			"unlockReason": "本局成功克制 1 次或拥有反制传承后解锁" if not unlocked else "",
			"cashAfter": cash_after, "affordable": affordable, "monthlyReserve": reserve,
			"reserveSafe": cash_after >= reserve, "reserveMonths": maxi(0, cash_after) / maxi(1, reserve)
		})
	return rows

func quarterly_counter_plan(id: String, plan_id: String) -> Dictionary:
	for plan in quarterly_counter_plans(id):
		if String(plan.id) == plan_id:
			return plan
	return {}

func quarterly_counter_recommendation() -> Dictionary:
	var info := quarterly_competition_info()
	if info.rivals.is_empty():
		return {"available": false, "reason": "暂无季度对手"}
	var existing: Dictionary = state.get("quarterly_counter", {})
	if int(existing.get("quarter", -1)) == int(info.quarter):
		return {"available": false, "reason": "本季已执行克制"}
	var id := String(info.leader.id)
	var standard_plan := quarterly_counter_plan(id, "standard")
	var economy_plan := quarterly_counter_plan(id, "economy")
	var overdrive_plan := quarterly_counter_plan(id, "overdrive")
	var gap := maxi(0, int(info.leader.score) - int(info.playerScore) + 1)
	var projected_win := bool(info.projectedWin)
	var chosen: Dictionary = {}
	var reason := ""
	if not projected_win and gap > 4 and bool(overdrive_plan.unlocked) and bool(overdrive_plan.affordable) and bool(overdrive_plan.reserveSafe):
		chosen = overdrive_plan
		reason = "当前差距 %d 分且现金安全，强攻可额外压低 2 分" % gap
	elif not projected_win and (not bool(standard_plan.affordable) or not bool(standard_plan.reserveSafe)) and bool(economy_plan.affordable):
		chosen = economy_plan
		reason = "稳妥方案超出预算或固定支出安全线，先控制成本"
	elif projected_win and bool(economy_plan.affordable):
		chosen = economy_plan
		reason = "当前已可获胜，优先用较低成本争取克制奖励"
	elif bool(standard_plan.affordable) and bool(standard_plan.reserveSafe):
		chosen = standard_plan
		reason = "现金安全，完整抵消行动加成且无额外风险"
	elif bool(economy_plan.affordable):
		chosen = economy_plan
		reason = "所有安全方案均不可用时，选择可负担的最低成本方案"
	elif bool(standard_plan.affordable):
		chosen = standard_plan
		reason = "仅稳妥方案可负担，但需关注固定支出"
	elif bool(overdrive_plan.unlocked) and bool(overdrive_plan.affordable):
		chosen = overdrive_plan
		reason = "仅强攻方案可负担，需注意失败品牌风险"
	else:
		return {"available": false, "reason": "当前现金无法承担任何已解锁方案", "rivalId": id, "gap": gap}
	return {
		"available": true, "rivalId": id, "targetRival": String(info.leader.name),
		"planId": String(chosen.id), "planName": String(chosen.name), "cost": int(chosen.cost),
		"cashAfter": int(chosen.cashAfter), "reserveSafe": bool(chosen.reserveSafe),
		"reward": int(chosen.reward), "lossBrandPenalty": int(chosen.lossBrandPenalty),
		"gap": gap, "reason": reason
	}

func counter_quarterly_rival(id: String, plan_id: String = "standard") -> Dictionary:
	if bool(state.get("game_over", false)):
		return fail("本局已结束，请重新开始。")
	var info := quarterly_competition_info()
	var target: Dictionary = {}
	for rival in info.rivals:
		if String(rival.id) == id:
			target = rival
			break
	if target.is_empty():
		return fail("季度对手不存在。")
	var plan := quarterly_counter_plan(id, plan_id)
	if plan.is_empty():
		return fail("克制方案不存在。")
	var existing: Dictionary = state.get("quarterly_counter", {})
	if int(existing.get("quarter", -1)) == int(info.quarter):
		return fail("本季已经执行过针对性克制。")
	if not bool(plan.unlocked):
		return fail(String(plan.unlockReason) + "。")
	var cost := int(plan.cost)
	if not bool(plan.affordable):
		return fail("针对性克制预算不足，需要 " + money(cost) + "。")
	record_cash("季度对手克制", -cost)
	state.quarterly_counter = {
		"quarter": int(info.quarter), "rivalId": id, "rivalName": String(target.name),
		"actionId": String(target.actionId), "counterName": String(target.counterName),
		"planId": String(plan.id), "planName": String(plan.name), "reduction": int(plan.reduction),
		"successReward": int(plan.reward), "brandReward": int(plan.brandReward),
		"lossBrandPenalty": int(plan.lossBrandPenalty),
		"cost": cost, "baseCost": int(plan.baseCost), "discount": int(plan.discount),
		"targetWasLeader": String(info.leader.id) == id
	}
	log_event("第 %d 季度对%s执行%s（%s），修正%s的 %d 分行动加成。" % [info.quarter, target.name, target.counterName, plan.name, target.actionName, plan.reduction], "季度比拼")
	return ok("%s已生效，%s。" % [plan.name, plan.desc])

func season_sponsor_offers() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var challenge := quarterly_challenge_info()
	var active := int(challenge.quarter) % 4 == 0
	var current: Dictionary = state.get("season_sponsor", {})
	var definitions := [
		{"id": "techfund", "name": "技术基金", "upfront": 8000, "contractCash": 4000, "contractBrand": 0, "prepDiscount": 50, "desc": "备战费用减半"},
		{"id": "media", "name": "媒体合约", "upfront": 5000, "contractCash": 2000, "contractBrand": 4, "prepDiscount": 0, "desc": "冠军品牌 +4"}
	]
	for definition in definitions:
		var row: Dictionary = definition.duplicate(true)
		row["active"] = active
		row["selected"] = int(current.get("quarter", -1)) == int(challenge.quarter) and String(current.get("id", "")) == String(definition.id)
		rows.append(row)
	return rows

func season_sponsor_recommendation() -> Dictionary:
	var challenge := quarterly_challenge_info()
	if int(challenge.quarter) % 4 != 0:
		return {"available": false, "reason": "非决赛季无需赞助"}
	var current: Dictionary = state.get("season_sponsor", {})
	if int(current.get("quarter", -1)) == int(challenge.quarter):
		return {"available": false, "reason": "本赛季已签赞助"}
	var info := quarterly_competition_info()
	var season: Dictionary = info.season
	var projected_win := bool(info.projectedWin)
	var id := "techfund"
	var reason := "技术基金提供更高签约款、尾款和备战折扣"
	if not projected_win and int(season.bonus) > 0:
		id = "techfund"
		reason = "当前尚未获胜，技术基金可降低备战成本并提高尾款"
	elif int(state.brand) < 30 or (projected_win and int(state.brand) < 60):
		id = "media"
		reason = "当前品牌较低，媒体合约可额外增加冠军品牌"
	for offer in season_sponsor_offers():
		if String(offer.id) == id:
			return {
				"available": true, "id": id, "name": String(offer.name), "upfront": int(offer.upfront),
				"contractCash": int(offer.contractCash), "reason": reason
			}
	return {"available": false, "reason": "暂无赞助方案"}

func season_sponsor_renewal_info(id: String) -> Dictionary:
	var challenge := quarterly_challenge_info()
	if int(challenge.quarter) % 4 != 0:
		return {"available": false, "reason": "非决赛季不能续约"}
	var current: Dictionary = state.get("season_sponsor", {})
	if int(current.get("quarter", -1)) == int(challenge.quarter):
		return {"available": false, "reason": "本赛季已签赞助"}
	if String(current.get("id", "")) != id:
		return {"available": false, "reason": "上一份合约不是该赞助商"}
	var fulfilled := false
	for entry in state.quarterly_competition_history:
		if String(entry.get("sponsorId", "")) == id:
			fulfilled = int(entry.get("sponsorReward", 0)) > 0
			break
	if not fulfilled:
		return {"available": false, "reason": "上一份合约未履约，不能优惠续约"}
	var negotiation: Dictionary = state.get("season_sponsor_negotiation", {})
	if int(negotiation.get("quarter", -1)) == int(challenge.quarter):
		return {"available": false, "reason": "本赛季已经完成续约谈判"}
	return {
		"available": true, "id": id, "name": String(current.get("name", "赞助商")),
		"upfrontBonus": 2000, "tailBonus": 1000
	}

func negotiate_season_sponsor(id: String) -> Dictionary:
	var info := season_sponsor_renewal_info(id)
	if not bool(info.get("available", false)):
		return fail(String(info.get("reason", "当前不能续约")))
	state.season_sponsor_negotiation = {
		"quarter": int(quarterly_challenge_info().quarter), "id": id,
		"upfrontBonus": int(info.upfrontBonus), "tailBonus": int(info.tailBonus)
	}
	log_event("第 %d 季度与%s完成续约谈判：签约款 +¥2,000、尾款 +¥1,000。" % [quarterly_challenge_info().quarter, info.name], "赛季赞助")
	return ok("续约谈判成功，签约款和夺冠尾款已提高。")

func season_sponsor_loyalty(id: String) -> Dictionary:
	var contracts := 0
	var fulfilled := 0
	var renewals := 0
	for entry in state.quarterly_competition_history:
		if String(entry.get("sponsorId", "")) != id:
			continue
		contracts += 1
		if int(entry.get("sponsorReward", 0)) > 0:
			fulfilled += 1
		if bool(entry.get("sponsorRenewed", false)):
			renewals += 1
	var points := fulfilled + renewals * 2
	var legacy_fulfilled := int(state.get("legacy_sponsor_fulfilled", {}).get(id, 0))
	var legacy_partner := legacy_fulfilled >= 2
	var tier := 2 if fulfilled >= 2 or legacy_partner else 1 if contracts >= 1 else 0
	var tier_name := "长期伙伴" if fulfilled >= 2 else "传承伙伴" if legacy_partner else "合作赞助" if tier == 1 else "尚未合作"
	return {
		"id": id, "contracts": contracts, "fulfilled": fulfilled, "renewals": renewals,
		"points": points, "tier": tier, "tierName": tier_name,
		"legacyFulfilled": legacy_fulfilled, "legacyPartner": legacy_partner
	}

func sign_season_sponsor(id: String) -> Dictionary:
	var challenge := quarterly_challenge_info()
	if int(challenge.quarter) % 4 != 0:
		return fail("只有赛季决赛期间可以签署赞助。")
	var current: Dictionary = state.get("season_sponsor", {})
	if int(current.get("quarter", -1)) == int(challenge.quarter):
		return fail("本赛季已经签署赞助合约。")
	for offer in season_sponsor_offers():
		if String(offer.id) != id:
			continue
		var upfront := int(offer.upfront)
		var contract_cash := int(offer.contractCash)
		var renewed := false
		var negotiation: Dictionary = state.get("season_sponsor_negotiation", {})
		if int(negotiation.get("quarter", -1)) == int(challenge.quarter) and String(negotiation.get("id", "")) == id:
			upfront += int(negotiation.get("upfrontBonus", 0))
			contract_cash += int(negotiation.get("tailBonus", 0))
			renewed = true
		var loyalty := season_sponsor_loyalty(id)
		var legacy_partner := bool(loyalty.get("legacyPartner", false))
		var long_term := int(loyalty.fulfilled) >= 2 or legacy_partner
		if long_term:
			upfront += 3000
		state.season_sponsor = {
			"quarter": int(challenge.quarter), "id": id, "name": String(offer.name),
			"upfront": upfront, "contractCash": contract_cash,
			"contractBrand": int(offer.contractBrand), "prepDiscount": int(offer.prepDiscount),
			"renewed": renewed, "longTerm": long_term, "legacyPartner": legacy_partner
		}
		record_cash("赛季赞助签约", upfront)
		if long_term:
			change_brand(2)
			log_event("与%s建立长期合作，签约款 +¥3,000、品牌 +2。" % offer.name, "赛季赞助")
		if legacy_partner:
			log_event("生涯赞助传承生效：%s 已获传承伙伴待遇。" % offer.name, "生涯传承")
		log_event("第 %d 季度签署%s，签约款 %s，夺冠尾款 %s。" % [challenge.quarter, offer.name, money(upfront), money(contract_cash)], "赛季赞助")
		return ok("赞助已签署，签约款 " + money(upfront) + " 已到账。")
	return fail("赞助方案不存在。")

func season_preparation_options() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var challenge := quarterly_challenge_info()
	var active := int(challenge.quarter) % 4 == 0
	var current: Dictionary = state.get("season_preparation", {})
	var sponsor: Dictionary = state.get("season_sponsor", {})
	var discount := int(sponsor.get("prepDiscount", 0)) if int(sponsor.get("quarter", -1)) == int(challenge.quarter) else 0
	var definitions := [
		{"id": "training", "name": "技术备战", "cost": 6000, "desc": "赛季阶段压力 -2"},
		{"id": "marketing", "name": "品牌备战", "cost": 4000, "desc": "冠军品牌奖励 +3"}
	]
	for definition in definitions:
		var base_cost := int(definition.cost)
		var cost := maxi(0, int(round(float(base_cost) * float(100 - discount) / 100.0)))
		rows.append({
			"id": String(definition.id), "name": String(definition.name), "cost": cost, "baseCost": base_cost,
			"discount": discount, "desc": String(definition.desc), "active": active, "affordable": int(state.cash) >= cost,
			"selected": int(current.get("quarter", -1)) == int(challenge.quarter) and String(current.get("id", "")) == String(definition.id)
		})
	return rows

func season_preparation_recommendation() -> Dictionary:
	var challenge := quarterly_challenge_info()
	if int(challenge.quarter) % 4 != 0:
		return {"available": false, "reason": "非决赛季无需备战"}
	var current: Dictionary = state.get("season_preparation", {})
	if int(current.get("quarter", -1)) == int(challenge.quarter):
		return {"available": false, "reason": "本赛季已完成备战"}
	var training: Dictionary = {}
	var marketing: Dictionary = {}
	for option in season_preparation_options():
		if String(option.id) == "training":
			training = option
		elif String(option.id) == "marketing":
			marketing = option
	var info := quarterly_competition_info()
	var season: Dictionary = info.season
	var projected_win := bool(info.projectedWin)
	var chosen: Dictionary = {}
	var reason := ""
	if not projected_win and int(season.bonus) > 0 and bool(training.affordable):
		chosen = training
		reason = "当前尚未获胜，降低 2 分阶段压力可直接改善比分"
	elif bool(marketing.affordable):
		chosen = marketing
		reason = "当前已可获胜，优先放大冠军品牌收益" if projected_win else "当前无阶段压力或技术备战预算不足，选择品牌收益"
	elif bool(training.affordable):
		chosen = training
		reason = "仅技术备战可负担，可降低阶段压力"
	else:
		return {"available": false, "reason": "当前现金无法承担任何备战方案"}
	return {
		"available": true, "id": String(chosen.id), "name": String(chosen.name),
		"cost": int(chosen.cost), "cashAfter": int(state.cash) - int(chosen.cost), "reason": reason
	}

func choose_season_preparation(id: String) -> Dictionary:
	var challenge := quarterly_challenge_info()
	if int(challenge.quarter) % 4 != 0:
		return fail("只有赛季决赛期间可以备战。")
	var current: Dictionary = state.get("season_preparation", {})
	if int(current.get("quarter", -1)) == int(challenge.quarter):
		return fail("本赛季已经完成备战。")
	for option in season_preparation_options():
		if String(option.id) != id:
			continue
		if not bool(option.affordable):
			return fail("赛季备战预算不足，需要 " + money(option.cost) + "。")
		record_cash("赛季备战", -int(option.cost))
		state.season_preparation = {"quarter": int(challenge.quarter), "id": id, "name": String(option.name), "cost": int(option.cost)}
		log_event("第 %d 季度完成%s（%s）。" % [challenge.quarter, option.name, option.desc], "赛季决赛")
		return ok(String(option.name) + "已生效：" + String(option.desc))
	return fail("备战方案不存在。")

func choose_season_reward(id: String) -> Dictionary:
	var challenge := quarterly_challenge_info()
	if int(challenge.quarter) % 4 != 0:
		return fail("只有赛季决赛期间可以选择冠军奖励。")
	var current: Dictionary = state.get("season_reward_choice", {})
	if int(current.get("quarter", -1)) == int(challenge.quarter):
		return fail("本赛季冠军奖励已经选定。")
	var definitions := {
		"cash": {"name": "现金扩张", "reward": 10000, "brandReward": 5},
		"brand": {"name": "品牌跃升", "reward": 5000, "brandReward": 10}
	}
	if not definitions.has(id):
		return fail("冠军奖励方案不存在。")
	var definition: Dictionary = definitions[id]
	state.season_reward_choice = {"quarter": int(challenge.quarter), "id": id, "name": String(definition.name)}
	log_event("第 %d 季度冠军奖励选择为%s。" % [challenge.quarter, definition.name], "赛季决赛")
	return ok("冠军奖励已选择：" + String(definition.name))

func season_final_info() -> Dictionary:
	var challenge := quarterly_challenge_info()
	var active := int(challenge.quarter) % 4 == 0
	if not active:
		return {"active": false, "stage": 0, "stageName": "常规赛季", "bonus": 0, "reward": 0, "brandReward": 0}
	var stage := clampi(4 - int(challenge.remainingMonths), 1, 3)
	var names := ["", "入围赛", "淘汰赛", "冠军战"]
	var bonuses := [0, 0, 2, 4]
	var reward := 10000
	var brand_reward := 5
	var choice_id := "cash"
	var choice_name := "现金扩张"
	var choice: Dictionary = state.get("season_reward_choice", {})
	if int(choice.get("quarter", -1)) == int(challenge.quarter) and String(choice.get("id", "")) == "brand":
		reward = 5000
		brand_reward = 10
		choice_id = "brand"
		choice_name = "品牌跃升"
	var preparation_id := ""
	var preparation_name := ""
	var preparation: Dictionary = state.get("season_preparation", {})
	if int(preparation.get("quarter", -1)) == int(challenge.quarter):
		preparation_id = String(preparation.get("id", ""))
		preparation_name = String(preparation.get("name", ""))
		if preparation_id == "training":
			bonuses[stage] = maxi(0, int(bonuses[stage]) - 2)
		elif preparation_id == "marketing":
			brand_reward += 3
	var sponsor_id := ""
	var sponsor_name := ""
	var sponsor_cash := 0
	var sponsor_brand := 0
	var sponsor_discount := 0
	var sponsor: Dictionary = state.get("season_sponsor", {})
	if int(sponsor.get("quarter", -1)) == int(challenge.quarter):
		sponsor_id = String(sponsor.get("id", ""))
		sponsor_name = String(sponsor.get("name", ""))
		sponsor_cash = int(sponsor.get("contractCash", 0))
		sponsor_brand = int(sponsor.get("contractBrand", 0))
		sponsor_discount = int(sponsor.get("prepDiscount", 0))
		brand_reward += sponsor_brand
	return {
		"active": true, "stage": stage, "stageName": String(names[stage]),
		"bonus": int(bonuses[stage]), "reward": reward, "brandReward": brand_reward,
		"remainingMonths": int(challenge.remainingMonths),
		"preparationId": preparation_id, "preparationName": preparation_name,
		"preparationCost": int(preparation.get("cost", 0)) if not preparation_id.is_empty() else 0,
		"rewardChoiceId": choice_id, "rewardChoiceName": choice_name,
		"sponsorId": sponsor_id, "sponsorName": sponsor_name, "sponsorCash": sponsor_cash,
		"sponsorBrand": sponsor_brand, "sponsorPrepDiscount": sponsor_discount,
		"sponsorUpfront": int(sponsor.get("upfront", 0)) if not sponsor_id.is_empty() else 0,
		"sponsorRenewed": bool(sponsor.get("renewed", false)), "sponsorLongTerm": bool(sponsor.get("longTerm", false)),
		"sponsorLegacyPartner": bool(sponsor.get("legacyPartner", false)),
		"desc": "每 4 季举行一次；淘汰赛对手 +2，冠军战对手 +4"
	}

func season_champion_stats() -> Dictionary:
	var finals := 0
	var championships := 0
	var total_rewards := 0
	var streak := 0
	var best_streak := 0
	var history: Array = state.quarterly_competition_history.duplicate(true)
	history.reverse()
	for entry in history:
		if not bool(entry.get("seasonFinal", false)):
			continue
		finals += 1
		var won := int(entry.get("seasonReward", 0)) > 0
		if won:
			championships += 1
			total_rewards += int(entry.get("seasonReward", 0))
			streak += 1
			best_streak = maxi(best_streak, streak)
		else:
			streak = 0
	var current_streak := 0
	for entry in state.quarterly_competition_history:
		if not bool(entry.get("seasonFinal", false)):
			continue
		if int(entry.get("seasonReward", 0)) <= 0:
			break
		current_streak += 1
	return {
		"finals": finals, "championships": championships, "totalRewards": total_rewards,
		"winRate": int(round(100.0 * float(championships) / maxi(1, finals))) if finals > 0 else 0,
		"currentStreak": current_streak, "bestStreak": best_streak
	}

func annual_league_info() -> Dictionary:
	var current_quarter := int(quarterly_challenge_info().quarter)
	var year := 1984 + int((current_quarter - 1) / 4)
	var first_quarter := (year - 1984) * 4 + 1
	var last_quarter := first_quarter + 3
	var rows: Array[Dictionary] = []
	var player_points := 0
	var completed := 0
	for entry in state.quarterly_competition_history:
		var quarter := int(entry.get("quarter", 0))
		if quarter < first_quarter or quarter > last_quarter:
			continue
		completed += 1
		if bool(entry.get("won", false)):
			player_points += 3
		elif int(entry.get("rank", 4)) <= 2:
			player_points += 1
		if int(entry.get("seasonReward", 0)) > 0:
			player_points += 2
	rows.append({"id": "player", "name": String(state.company), "points": player_points, "isPlayer": true})
	for rival in state.rivals:
		var id := String(rival.id)
		var points := 0
		var history: Array = state.get("quarterly_rival_history", {}).get(id, [])
		for entry in history:
			var quarter := int(entry.get("quarter", 0))
			if quarter < first_quarter or quarter > last_quarter:
				continue
			points += 1 if bool(entry.get("won", false)) else 3
		rows.append({"id": id, "name": String(rival.name), "points": points, "isPlayer": false})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.points) == int(b.points):
			return bool(a.isPlayer) and not bool(b.isPlayer)
		return int(a.points) > int(b.points)
	)
	var player_rank := 1
	for index in range(rows.size()):
		if bool(rows[index].isPlayer):
			player_rank = index + 1
			break
	return {
		"year": year, "completedQuarters": completed, "quarterInYear": current_quarter - first_quarter + 1,
		"rows": rows, "playerPoints": player_points, "playerRank": player_rank,
		"leader": rows[0] if not rows.is_empty() else {},
		"projectedChampion": completed >= 4 and player_rank == 1
	}

func season_history_preparation_cost(entry: Dictionary) -> int:
	var id := String(entry.get("seasonPreparationId", ""))
	return int(entry.get("seasonPreparationCost", 6000 if id == "training" else 4000 if id == "marketing" else 0))

func season_preparation_analytics() -> Dictionary:
	var attempts := 0
	var successes := 0
	var total_cost := 0
	var total_rewards := 0
	var by_type := {
		"training": {"uses": 0, "wins": 0, "cost": 0, "rewards": 0, "brandRewards": 0},
		"marketing": {"uses": 0, "wins": 0, "cost": 0, "rewards": 0, "brandRewards": 0}
	}
	for entry in state.quarterly_competition_history:
		if not bool(entry.get("seasonFinal", false)):
			continue
		var id := String(entry.get("seasonPreparationId", ""))
		if not by_type.has(id):
			continue
		attempts += 1
		var cost := season_history_preparation_cost(entry)
		var reward := int(entry.get("seasonReward", 0))
		var brand_reward := int(entry.get("seasonBrandReward", 0))
		total_cost += cost
		total_rewards += reward
		if reward > 0:
			successes += 1
		var row: Dictionary = by_type[id]
		row.uses = int(row.uses) + 1
		row.cost = int(row.cost) + cost
		row.rewards = int(row.rewards) + reward
		row.brandRewards = int(row.brandRewards) + brand_reward
		if reward > 0:
			row.wins = int(row.wins) + 1
		by_type[id] = row
	for id in by_type:
		var row: Dictionary = by_type[id]
		row["netReward"] = int(row.rewards) - int(row.cost)
		row["successRate"] = int(round(100.0 * float(row.wins) / maxi(1, int(row.uses)))) if int(row.uses) > 0 else 0
		row["roi"] = int(round(100.0 * float(int(row.rewards) - int(row.cost)) / maxi(1, int(row.cost)))) if int(row.cost) > 0 else 0
		by_type[id] = row
	return {
		"attempts": attempts, "successes": successes, "totalCost": total_cost, "totalRewards": total_rewards,
		"netReward": total_rewards - total_cost,
		"successRate": int(round(100.0 * float(successes) / maxi(1, attempts))) if attempts > 0 else 0,
		"roi": int(round(100.0 * float(total_rewards - total_cost) / maxi(1, total_cost))) if total_cost > 0 else 0,
		"byType": by_type
	}

func season_history_sponsor_upfront(entry: Dictionary) -> int:
	var id := String(entry.get("sponsorId", ""))
	return int(entry.get("sponsorUpfront", 8000 if id == "techfund" else 5000 if id == "media" else 0))

func season_history_sponsor_savings(entry: Dictionary) -> int:
	if String(entry.get("sponsorId", "")).is_empty():
		return 0
	var prep_id := String(entry.get("seasonPreparationId", ""))
	var base_cost := 6000 if prep_id == "training" else 4000 if prep_id == "marketing" else 0
	return maxi(0, base_cost - season_history_preparation_cost(entry))

func season_sponsor_analytics() -> Dictionary:
	var contracts := 0
	var fulfilled := 0
	var upfront := 0
	var tail := 0
	var savings := 0
	var brand_bonus := 0
	var by_type := {
		"techfund": {"uses": 0, "fulfilled": 0, "upfront": 0, "tail": 0, "savings": 0, "brandBonus": 0},
		"media": {"uses": 0, "fulfilled": 0, "upfront": 0, "tail": 0, "savings": 0, "brandBonus": 0}
	}
	for entry in state.quarterly_competition_history:
		var id := String(entry.get("sponsorId", ""))
		if not bool(entry.get("seasonFinal", false)) or not by_type.has(id):
			continue
		contracts += 1
		var sign_value := season_history_sponsor_upfront(entry)
		var tail_value := int(entry.get("sponsorReward", 0))
		var saving_value := season_history_sponsor_savings(entry)
		var brand_value := int(entry.get("sponsorBrandReward", 0))
		upfront += sign_value
		tail += tail_value
		savings += saving_value
		brand_bonus += brand_value
		if tail_value > 0:
			fulfilled += 1
		var row: Dictionary = by_type[id]
		row.uses = int(row.uses) + 1
		row.upfront = int(row.upfront) + sign_value
		row.tail = int(row.tail) + tail_value
		row.savings = int(row.savings) + saving_value
		row.brandBonus = int(row.brandBonus) + brand_value
		if tail_value > 0:
			row.fulfilled = int(row.fulfilled) + 1
		by_type[id] = row
	return {
		"contracts": contracts, "fulfilled": fulfilled,
		"fulfillmentRate": int(round(100.0 * float(fulfilled) / maxi(1, contracts))) if contracts > 0 else 0,
		"upfront": upfront, "tail": tail, "savings": savings, "brandBonus": brand_bonus,
		"totalIncome": upfront + tail, "netValue": upfront + tail + savings, "byType": by_type
	}

func season_sponsor_trend() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var history: Array = state.quarterly_competition_history.duplicate(true)
	history.reverse()
	var cumulative_value := 0
	var cumulative_renewals := 0
	for entry in history:
		if not bool(entry.get("seasonFinal", false)) or String(entry.get("sponsorId", "")).is_empty():
			continue
		var upfront := season_history_sponsor_upfront(entry)
		var tail := int(entry.get("sponsorReward", 0))
		var savings := season_history_sponsor_savings(entry)
		var total_value := upfront + tail + savings
		cumulative_value += total_value
		var renewed := bool(entry.get("sponsorRenewed", false))
		if renewed:
			cumulative_renewals += 1
		rows.append({
			"label": "Q%d" % int(entry.get("quarter", 0)), "id": String(entry.get("sponsorId", "")),
			"totalValue": total_value, "cumulativeValue": cumulative_value,
			"renewal": 100 if renewed else 0, "cumulativeRenewals": cumulative_renewals,
			"longTerm": 100 if bool(entry.get("sponsorLongTerm", false)) else 0
		})
	return rows

func season_champion_trend() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var history: Array = state.quarterly_competition_history.duplicate(true)
	history.reverse()
	var finals := 0
	var championships := 0
	var total_rewards := 0
	var streak := 0
	for entry in history:
		if not bool(entry.get("seasonFinal", false)):
			continue
		finals += 1
		var reward := int(entry.get("seasonReward", 0))
		var won := reward > 0
		if won:
			championships += 1
			total_rewards += reward
			streak += 1
		else:
			streak = 0
		rows.append({
			"label": "Q%d" % int(entry.get("quarter", 0)), "championship": 100 if won else 0,
			"winRate": int(round(100.0 * float(championships) / maxi(1, finals))),
			"finals": finals, "championships": championships, "streak": streak,
			"reward": reward, "totalRewards": total_rewards
		})
	return rows

func season_final_review() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry in state.quarterly_competition_history:
		if not bool(entry.get("seasonFinal", false)):
			continue
		var reward := int(entry.get("seasonReward", 0))
		rows.append({
			"quarter": int(entry.get("quarter", 0)), "title": "夺冠" if reward > 0 else "未夺冠",
			"stageName": String(entry.get("seasonStageName", "冠军战")),
			"playerScore": int(entry.get("playerScore", 0)), "rivalName": String(entry.get("rivalName", "未知对手")),
			"rivalScore": int(entry.get("rivalScore", 0)),
			"difference": int(entry.get("playerScore", 0)) - int(entry.get("rivalScore", 0)),
			"reward": reward, "brandReward": int(entry.get("seasonBrandReward", 0))
		})
		if rows.size() >= 3:
			break
	return rows

func season_route_review() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry in state.quarterly_competition_history:
		if not bool(entry.get("seasonFinal", false)):
			continue
		var reward := int(entry.get("seasonReward", 0))
		var cost := season_history_preparation_cost(entry)
		var preparation_name := String(entry.get("seasonPreparationName", ""))
		if preparation_name.is_empty():
			preparation_name = "未备战"
		rows.append({
			"quarter": int(entry.get("quarter", 0)), "title": "夺冠" if reward > 0 else "未夺冠",
			"choiceId": String(entry.get("seasonRewardChoice", "cash")),
			"choiceName": String(entry.get("seasonRewardChoiceName", "现金扩张")),
			"preparationId": String(entry.get("seasonPreparationId", "")), "preparationName": preparation_name,
			"cost": cost, "reward": reward, "netReward": reward - cost,
			"brandReward": int(entry.get("seasonBrandReward", 0))
		})
		if rows.size() >= 3:
			break
	return rows

func season_sponsor_review() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry in state.quarterly_competition_history:
		var id := String(entry.get("sponsorId", ""))
		if not bool(entry.get("seasonFinal", false)) or id.is_empty():
			continue
		var upfront := season_history_sponsor_upfront(entry)
		var tail := int(entry.get("sponsorReward", 0))
		var savings := season_history_sponsor_savings(entry)
		rows.append({
			"quarter": int(entry.get("quarter", 0)), "id": id, "name": String(entry.get("sponsorName", "赞助商")),
			"fulfilled": tail > 0, "upfront": upfront, "tail": tail, "savings": savings,
			"brandBonus": int(entry.get("sponsorBrandReward", 0)),
			"totalValue": upfront + tail + savings
		})
		if rows.size() >= 3:
			break
	return rows

func quarterly_competition_info() -> Dictionary:
	var challenge := quarterly_challenge_info()
	var player_score := mini(150, int(round(100.0 * float(challenge.current) / maxi(1, int(challenge.target)))))
	var counter: Dictionary = state.get("quarterly_counter", {})
	var season := season_final_info()
	var rivals: Array[Dictionary] = []
	for index in range(state.rivals.size()):
		var rival: Dictionary = state.rivals[index]
		var id := String(rival.id)
		var scaling := quarterly_rival_scaling(id)
		var action := quarterly_rival_action(id, int(challenge.quarter))
		var countered := int(counter.get("quarter", -1)) == int(challenge.quarter) and String(counter.get("rivalId", "")) == id and String(counter.get("actionId", "")) == String(action.id)
		var reduction := int(counter.get("reduction", action.bonus)) if countered else 0
		var action_bonus := int(action.bonus) - reduction
		var score := 45 + (int(challenge.quarter) * 17 + index * 19) % 45 + mini(20, int(rival.get("tech", 0)) / 10) + int(scaling.adjustment) + action_bonus + int(season.bonus)
		rivals.append({
			"id": id, "name": String(rival.name), "score": score, "tech": int(rival.get("tech", 0)),
			"strengthAdjustment": int(scaling.adjustment), "strengthLabel": String(scaling.label),
			"strengthRounds": int(scaling.rounds), "strengthWinRate": int(scaling.winRate),
			"styleName": String(action.styleName), "actionId": String(action.id), "actionName": String(action.name),
			"actionBonus": int(action.bonus), "effectiveActionBonus": action_bonus, "countered": countered,
			"counterReduction": reduction, "counterPlanId": String(counter.get("planId", "standard")) if countered else "",
			"counterPlanName": String(counter.get("planName", "稳妥反制")) if countered else "",
			"counterCost": int(action.counterCost), "baseCounterCost": int(action.baseCounterCost),
			"counterDiscount": int(action.counterDiscount), "counterName": String(action.counterName),
			"seasonFinal": bool(season.active), "seasonStageName": String(season.stageName), "seasonBonus": int(season.bonus)
		})
	rivals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.score) > int(b.score))
	var rank := 1
	for rival in rivals:
		if int(rival.score) > player_score:
			rank += 1
	var leader: Dictionary = rivals[0] if not rivals.is_empty() else {"name": "暂无对手", "score": 0}
	return {
		"quarter": int(challenge.quarter), "playerScore": player_score, "playerComplete": bool(challenge.complete),
		"rank": rank, "rivals": rivals, "leader": leader, "scalingMode": "individual", "season": season,
		"projectedWin": bool(challenge.complete) and not rivals.is_empty() and player_score >= int(leader.score)
	}

func season_reward_preview() -> Dictionary:
	var info := quarterly_competition_info()
	var season: Dictionary = info.season
	if not bool(season.active):
		return {"available": false, "nextFinalQuarter": (int(info.quarter) / 4 + 1) * 4}
	var counter: Dictionary = state.get("quarterly_counter", {})
	var counter_eligible := int(counter.get("quarter", -1)) == int(info.quarter) and bool(counter.get("targetWasLeader", false))
	var counter_reward := int(counter.get("successReward", 2000)) if counter_eligible else 0
	var counter_brand := int(counter.get("brandReward", 1)) if counter_eligible else 0
	var sponsor_cash := int(season.get("sponsorCash", 0))
	var potential_cash := 3000 + int(season.reward) + counter_reward + sponsor_cash
	var potential_brand := 2 + int(season.brandReward) + counter_brand
	var projected_win := bool(info.projectedWin)
	return {
		"available": true, "projectedWin": projected_win,
		"potentialCash": potential_cash, "potentialBrand": potential_brand,
		"cashReward": potential_cash if projected_win else 0, "brandReward": potential_brand if projected_win else 0,
		"seasonCash": int(season.reward), "seasonBrand": int(season.brandReward),
		"counterReward": counter_reward, "counterBrandReward": counter_brand,
		"sponsorCash": sponsor_cash, "sponsorBrand": int(season.get("sponsorBrand", 0)),
		"stageName": String(season.stageName)
	}

func season_reward_comparison() -> Dictionary:
	var info := quarterly_competition_info()
	var season: Dictionary = info.season
	if not bool(season.active):
		return {"available": false, "rows": []}
	var counter: Dictionary = state.get("quarterly_counter", {})
	var counter_eligible := int(counter.get("quarter", -1)) == int(info.quarter) and bool(counter.get("targetWasLeader", false))
	var counter_reward := int(counter.get("successReward", 2000)) if counter_eligible else 0
	var counter_brand := int(counter.get("brandReward", 1)) if counter_eligible else 0
	var extra_brand := (3 if String(season.get("preparationId", "")) == "marketing" else 0) + int(season.get("sponsorBrand", 0))
	var sponsor_cash := int(season.get("sponsorCash", 0))
	var rows: Array[Dictionary] = [
		{
			"id": "cash", "name": "现金扩张", "seasonCash": 10000, "seasonBrand": 5 + extra_brand,
			"totalCash": 3000 + 10000 + counter_reward + sponsor_cash, "totalBrand": 2 + 5 + extra_brand + counter_brand
		},
		{
			"id": "brand", "name": "品牌跃升", "seasonCash": 5000, "seasonBrand": 10 + extra_brand,
			"totalCash": 3000 + 5000 + counter_reward + sponsor_cash, "totalBrand": 2 + 10 + extra_brand + counter_brand
		}
	]
	return {
		"available": true, "rows": rows, "cashDifference": 5000, "brandDifference": 5,
		"currentChoiceId": String(season.get("rewardChoiceId", "cash")),
		"recommendedChoice": "brand" if int(state.brand) < 30 and int(state.cash) >= monthly_cost() else "cash"
	}

func quarterly_rival_forecast(id: String) -> Dictionary:
	var info := quarterly_competition_info()
	var target: Dictionary = {}
	for rival in info.rivals:
		if String(rival.id) == id:
			target = rival
			break
	if target.is_empty():
		return {"available": false}
	var projected_won := bool(info.playerComplete) and int(info.playerScore) >= int(target.score)
	var history: Array = state.get("quarterly_rival_history", {}).get(id, []).duplicate(true)
	if history.size() >= 12:
		history.resize(11)
	history.push_front({"won": projected_won})
	var wins := 0
	for entry in history:
		if bool(entry.get("won", false)):
			wins += 1
	var rounds := history.size()
	var win_rate := int(round(100.0 * float(wins) / maxi(1, rounds)))
	var next_adjustment := 0
	if rounds >= 4:
		next_adjustment = 10 if win_rate >= 75 else -10 if win_rate <= 25 else 0
	var current_adjustment := int(target.get("strengthAdjustment", 0))
	return {
		"available": true, "id": id, "name": String(target.name), "projectedWon": projected_won,
		"projectedRounds": rounds, "projectedWinRate": win_rate,
		"currentAdjustment": current_adjustment, "nextAdjustment": next_adjustment,
		"delta": next_adjustment - current_adjustment
	}

func quarterly_counterstrategy() -> Dictionary:
	var info := quarterly_competition_info()
	if info.rivals.is_empty():
		return {"available": false}
	var challenge := quarterly_challenge_info()
	var forecast := quarterly_rival_forecast(String(info.leader.id))
	var remaining := maxi(0, int(challenge.target) - int(challenge.current))
	var action := "report"
	var action_label := "查看季度趋势"
	var task := "保持当前经营节奏"
	match String(challenge.id):
		"delivery":
			action = "market"
			action_label = "前往市场订单"
			task = "再交付 %d 笔订单" % remaining if remaining > 0 else "继续交付订单可超额提高比分"
		"research":
			action = "research"
			action_label = "前往自研产品"
			task = "再发布 %d 款产品" % remaining if remaining > 0 else "继续发布产品可超额提高比分"
		"cash":
			action = "finance"
			action_label = "前往财务融资"
			task = "再增加现金 %s" % money(remaining) if remaining > 0 else "继续增加现金可超额提高比分"
		"quality":
			action = "research"
			action_label = "前往品质管理"
			task = "再完成 %d 次品质审查" % remaining if remaining > 0 else "继续品质审查可超额提高比分"
	var gap := maxi(0, int(info.leader.score) - int(info.playerScore) + 1)
	var projected_win := bool(info.projectedWin)
	var title := "巩固比拼优势" if projected_win else "追赶" + String(info.leader.name)
	var detail := "%s；%s。按当前结果，对方下季强度 %+d。" % [
		"当前可击败" + String(info.leader.name) if projected_win else "当前需要再缩小 %d 分差距" % gap,
		task, int(forecast.nextAdjustment)
	]
	return {
		"available": true, "title": title, "detail": detail, "action": action, "actionLabel": action_label,
		"targetRival": String(info.leader.name), "gap": gap, "challengeId": String(challenge.id),
		"projectedWin": projected_win, "nextAdjustment": int(forecast.nextAdjustment)
	}

func quarterly_competition_stats() -> Dictionary:
	var wins := 0
	for entry in state.quarterly_competition_history:
		if bool(entry.get("won", false)):
			wins += 1
	var total: int = state.quarterly_competition_history.size()
	return {"total": total, "wins": wins, "winRate": int(round(100.0 * float(wins) / maxi(1, total))) if total > 0 else 0}

func quarterly_counter_stats() -> Dictionary:
	var attempts := 0
	var eligible_attempts := 0
	var successes := 0
	var total_rewards := 0
	var total_cost := 0
	for entry in state.quarterly_competition_history:
		if not bool(entry.get("counterUsed", false)):
			continue
		attempts += 1
		var reward := int(entry.get("counterReward", 0))
		if bool(entry.get("counterTargetWasLeader", reward > 0)):
			eligible_attempts += 1
		if reward > 0:
			successes += 1
		total_rewards += reward
		total_cost += int(entry.get("counterCost", 0))
	return {
		"attempts": attempts, "eligibleAttempts": eligible_attempts, "successes": successes,
		"successRate": int(round(100.0 * float(successes) / maxi(1, attempts))) if attempts > 0 else 0,
		"totalRewards": total_rewards, "totalCost": total_cost, "netReward": total_rewards - total_cost
	}

func quarterly_counter_review() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry in state.quarterly_competition_history:
		if not bool(entry.get("counterUsed", false)):
			continue
		var reward := int(entry.get("counterReward", 0))
		var won := bool(entry.get("won", false))
		var eligible := bool(entry.get("counterTargetWasLeader", reward > 0))
		var title := "克制成功" if reward > 0 else "比拼未获胜" if not won else "目标非当季最强" if not eligible else "未获奖励"
		var rival_name := String(entry.get("counterRivalName", ""))
		if rival_name.is_empty():
			var rival := rival_by_id(String(entry.get("counterRivalId", "")))
			rival_name = String(rival.get("name", entry.get("counterRivalId", "未知对手")))
		var brand_reward := int(entry.get("counterBrandReward", 1 if reward > 0 else 0))
		var success_detail := "获得额外奖励 %s%s" % [money(reward), "＋品牌 %d" % brand_reward if brand_reward > 0 else ""]
		rows.append({
			"quarter": int(entry.get("quarter", 0)), "rivalName": rival_name,
			"counterName": String(entry.get("counterName", "针对性克制")),
			"planId": String(entry.get("counterPlanId", "standard")), "planName": String(entry.get("counterPlanName", "稳妥反制")),
			"won": won, "eligible": eligible, "reward": reward, "cost": int(entry.get("counterCost", 0)),
			"brandReward": brand_reward, "lossBrandPenalty": int(entry.get("counterLossBrandPenalty", 0)),
			"title": title,
			"detail": success_detail if reward > 0 else "行动加成已修正，但未满足最强目标并获胜的奖励条件"
		})
		if rows.size() >= 3:
			break
	return rows

func quarterly_counter_trend() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var history: Array = state.quarterly_competition_history.duplicate(true)
	history.reverse()
	var attempts := 0
	var successes := 0
	for entry in history:
		var attempted := bool(entry.get("counterUsed", false))
		var succeeded := int(entry.get("counterReward", 0)) > 0
		if attempted:
			attempts += 1
		if succeeded:
			successes += 1
		rows.append({
			"label": "Q%d" % int(entry.get("quarter", 0)),
			"attempted": 100 if attempted else 0, "success": 100 if succeeded else 0,
			"attempts": attempts, "successes": successes,
			"successRate": int(round(100.0 * float(successes) / maxi(1, attempts))) if attempts > 0 else 0,
			"reward": int(entry.get("counterReward", 0)) if attempted else 0,
			"cost": int(entry.get("counterCost", 0)) if attempted else 0
		})
	return rows

func quarterly_rival_wins(id: String) -> int:
	var wins := 0
	for entry in state.quarterly_competition_history:
		if String(entry.get("rivalId", "")) == id and bool(entry.get("won", false)):
			wins += 1
	return wins

func quarterly_competition_trend() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var history: Array = state.quarterly_competition_history.duplicate(true)
	history.reverse()
	for entry in history:
		rows.append({
			"label": "Q%d" % int(entry.get("quarter", 0)),
			"difference": int(entry.get("playerScore", 0)) - int(entry.get("rivalScore", 0)),
			"won": 100 if bool(entry.get("won", false)) else 0,
			"playerScore": int(entry.get("playerScore", 0)), "rivalScore": int(entry.get("rivalScore", 0)),
			"strengthAdjustment": int(entry.get("strengthAdjustment", 0))
		})
	return rows

func quarterly_rival_strength_trend(id: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var history: Array = state.get("quarterly_rival_history", {}).get(id, []).duplicate(true)
	history.reverse()
	for entry in history:
		rows.append({
			"label": "Q%d" % int(entry.get("quarter", 0)),
			"adjustment": int(entry.get("nextAdjustment", entry.get("appliedAdjustment", 0))),
			"won": 100 if bool(entry.get("won", false)) else 0,
			"playerScore": int(entry.get("playerScore", 0)), "rivalScore": int(entry.get("rivalScore", 0))
		})
	return rows

func record_quarterly_rival_results(info: Dictionary) -> void:
	if not state.has("quarterly_rival_history"):
		state["quarterly_rival_history"] = {}
	for rival in info.rivals:
		var id := String(rival.id)
		var history: Array = state.quarterly_rival_history.get(id, [])
		history.push_front({
			"quarter": int(info.quarter), "playerScore": int(info.playerScore), "rivalScore": int(rival.score),
			"won": bool(info.playerComplete) and int(info.playerScore) >= int(rival.score),
			"appliedAdjustment": int(rival.get("strengthAdjustment", 0)), "nextAdjustment": 0,
			"actionId": String(rival.get("actionId", "")), "actionBonus": int(rival.get("actionBonus", 0)),
			"countered": bool(rival.get("countered", false))
		})
		state.quarterly_rival_history[id] = history
		history[0]["nextAdjustment"] = int(quarterly_rival_scaling(id).adjustment)
		if history.size() > 12:
			history.resize(12)

func close_quarterly_competition(summary: Array[String]) -> void:
	var info := quarterly_competition_info()
	var won := bool(info.projectedWin)
	var counter: Dictionary = state.get("quarterly_counter", {})
	var counter_used := int(counter.get("quarter", -1)) == int(info.quarter)
	var counter_eligible := counter_used and bool(counter.get("targetWasLeader", false))
	var success_reward := int(counter.get("successReward", 2000))
	var counter_reward := success_reward if won and counter_eligible else 0
	var counter_brand_reward := int(counter.get("brandReward", 1)) if counter_reward > 0 else 0
	var loss_brand_penalty := int(counter.get("lossBrandPenalty", 0)) if counter_used and not won else 0
	var season: Dictionary = info.season
	var season_reward := int(season.reward) if won and bool(season.active) else 0
	var season_brand_reward := int(season.brandReward) if season_reward > 0 else 0
	var sponsor_reward := int(season.get("sponsorCash", 0)) if won and bool(season.active) else 0
	state.quarterly_competition_history.push_front({
		"quarter": int(info.quarter), "playerScore": int(info.playerScore), "rank": int(info.rank),
		"rivalId": String(info.leader.get("id", "")), "rivalName": String(info.leader.name), "rivalScore": int(info.leader.score),
		"strengthAdjustment": int(info.leader.get("strengthAdjustment", 0)),
		"rivalActionId": String(info.leader.get("actionId", "")), "counterUsed": counter_used,
		"counterRivalId": String(counter.get("rivalId", "")) if counter_used else "",
		"counterRivalName": String(counter.get("rivalName", "")) if counter_used else "",
		"counterName": String(counter.get("counterName", "")) if counter_used else "",
		"counterPlanId": String(counter.get("planId", "standard")) if counter_used else "",
		"counterPlanName": String(counter.get("planName", "稳妥反制")) if counter_used else "",
		"counterTargetWasLeader": counter_eligible,
		"counterCost": int(counter.get("cost", 0)) if counter_used else 0,
		"counterReward": counter_reward, "counterBrandReward": counter_brand_reward,
		"counterLossBrandPenalty": loss_brand_penalty,
		"seasonFinal": bool(season.active), "seasonStage": int(season.stage), "seasonStageName": String(season.stageName),
		"seasonBonus": int(season.bonus), "seasonReward": season_reward, "seasonBrandReward": season_brand_reward,
		"seasonPreparationId": String(season.get("preparationId", "")), "seasonPreparationName": String(season.get("preparationName", "")),
		"seasonPreparationCost": int(season.get("preparationCost", 0)),
		"seasonRewardChoice": String(season.get("rewardChoiceId", "cash")), "seasonRewardChoiceName": String(season.get("rewardChoiceName", "现金扩张")),
		"sponsorId": String(season.get("sponsorId", "")), "sponsorName": String(season.get("sponsorName", "")),
		"sponsorUpfront": int(season.get("sponsorUpfront", 0)), "sponsorReward": sponsor_reward,
		"sponsorBrandReward": int(season.get("sponsorBrand", 0)) if season_reward > 0 else 0,
		"sponsorRenewed": bool(season.get("sponsorRenewed", false)), "sponsorLongTerm": bool(season.get("sponsorLongTerm", false)),
		"sponsorLegacyPartner": bool(season.get("sponsorLegacyPartner", false)),
		"won": won, "reward": 3000 if won else 0
	})
	record_quarterly_rival_results(info)
	var league := annual_league_info()
	var grand_champion := won and bool(season.active) and bool(league.projectedChampion)
	var grand_reward := 20000 if grand_champion else 0
	var grand_brand_reward := 10 if grand_champion else 0
	state.quarterly_competition_history[0]["annualLeagueRank"] = int(league.playerRank)
	state.quarterly_competition_history[0]["annualLeaguePoints"] = int(league.playerPoints)
	state.quarterly_competition_history[0]["grandChampion"] = grand_champion
	state.quarterly_competition_history[0]["grandReward"] = grand_reward
	state.quarterly_competition_history[0]["grandBrandReward"] = grand_brand_reward
	if state.quarterly_competition_history.size() > 12:
		state.quarterly_competition_history.resize(12)
	if won:
		record_cash("季度比拼奖励", 3000)
		change_brand(2)
		summary.append("季度比拼获胜，奖励 ¥3,000")
		log_event("第 %d 季度击败%s（%d:%d），奖励 ¥3,000、品牌 +2。" % [info.quarter, info.leader.name, info.playerScore, info.leader.score], "季度比拼")
		if counter_reward > 0:
			record_cash("季度克制奖励", counter_reward)
			if counter_brand_reward > 0:
				change_brand(counter_brand_reward)
			var brand_text := "、品牌 +%d" % counter_brand_reward if counter_brand_reward > 0 else ""
			summary.append("%s成功，额外奖励 %s%s" % [counter.get("planName", "稳妥反制"), money(counter_reward), brand_text])
			log_event("第 %d 季度%s成功，额外奖励 %s%s。" % [info.quarter, counter.get("planName", "稳妥反制"), money(counter_reward), brand_text], "季度比拼")
		if season_reward > 0:
			record_cash("赛季冠军奖励", season_reward)
			change_brand(season_brand_reward)
			summary.append("赛季夺冠，额外奖励 %s、品牌 +%d" % [money(season_reward), season_brand_reward])
			log_event("第 %d 季度赛季夺冠，额外奖励 %s、品牌 +%d。" % [info.quarter, money(season_reward), season_brand_reward], "赛季决赛")
		if sponsor_reward > 0:
			record_cash("赛季赞助合约", sponsor_reward)
			summary.append("赞助合约尾款 " + money(sponsor_reward))
			log_event("第 %d 季度%s支付夺冠尾款 %s。" % [info.quarter, season.get("sponsorName", "赞助商"), money(sponsor_reward)], "赛季赞助")
		if grand_champion:
			record_cash("年度联赛冠军", grand_reward)
			change_brand(grand_brand_reward)
			summary.append("年度联赛总冠军，额外奖励 %s、品牌 +%d" % [money(grand_reward), grand_brand_reward])
			log_event("第 %d 季度赢得年度联赛总冠军，奖励 %s、品牌 +%d。" % [info.quarter, money(grand_reward), grand_brand_reward], "年度联赛")
	else:
		log_event("第 %d 季度比拼未获胜：玩家 %d，%s %d。" % [info.quarter, info.playerScore, info.leader.name, info.leader.score], "季度比拼")
	if loss_brand_penalty > 0:
		change_brand(-loss_brand_penalty)
		summary.append("强攻反制失败，品牌 -%d" % loss_brand_penalty)
		log_event("第 %d 季度强攻反制失败，品牌 -%d。" % [info.quarter, loss_brand_penalty], "季度比拼")

func close_quarterly_challenge(summary: Array[String]) -> void:
	var info := quarterly_challenge_info()
	var completed := bool(info.complete)
	var streak_bonus := 0
	if completed:
		state.quarterly_streak = int(state.get("quarterly_streak", 0)) + 1
		state.quarterly_best_streak = maxi(int(state.get("quarterly_best_streak", 0)), int(state.quarterly_streak))
		streak_bonus = quarterly_streak_bonus(int(state.quarterly_streak))
	else:
		state.quarterly_streak = 0
	var total_reward: int = int(info.reward) + streak_bonus if completed else 0
	var recommended_id := String(info.get("recommendedId", ""))
	var tracked := not recommended_id.is_empty()
	var adopted := tracked and String(info.id) == recommended_id
	if tracked:
		state.quarterly_recommendation_stats.shown = int(state.quarterly_recommendation_stats.get("shown", 0)) + 1
		if adopted:
			state.quarterly_recommendation_stats.adopted = int(state.quarterly_recommendation_stats.get("adopted", 0)) + 1
			if completed:
				state.quarterly_recommendation_stats.adoptedCompleted = int(state.quarterly_recommendation_stats.get("adoptedCompleted", 0)) + 1
			if not state.quarterly_recommendation_outcomes.has(info.id):
				state.quarterly_recommendation_outcomes[info.id] = {"adopted": 0, "completed": 0}
			state.quarterly_recommendation_outcomes[info.id].adopted = int(state.quarterly_recommendation_outcomes[info.id].adopted) + 1
			if completed:
				state.quarterly_recommendation_outcomes[info.id].completed = int(state.quarterly_recommendation_outcomes[info.id].completed) + 1
	state.quarterly_history.push_front({
		"date": date_label(), "quarter": int(info.quarter), "id": String(info.id), "name": String(info.name),
		"current": int(info.current), "target": int(info.target), "unit": String(info.unit),
		"challengeLevel": int(info.get("challengeLevel", 1)), "targetFactor": float(info.get("targetFactor", 1.0)),
		"complete": completed, "baseReward": int(info.reward), "streakBonus": streak_bonus,
		"recommendedId": recommended_id, "recommendationAdopted": adopted, "adoptedCompleted": adopted and completed,
		"streak": int(state.quarterly_streak), "reward": total_reward
	})
	if state.quarterly_history.size() > 12:
		state.quarterly_history.resize(12)
	if completed:
		record_cash("季度挑战奖励", total_reward)
		state.rep = min(100, int(state.rep) + 2)
		summary.append("季度挑战完成，奖励 " + money(total_reward))
		var bonus_text := "，含连胜奖金 " + money(streak_bonus) if streak_bonus > 0 else ""
		log_event("第 %d 季度%s完成，奖励%s、声望 +2%s。" % [info.quarter, info.name, money(total_reward), bonus_text], "季度挑战")
	else:
		summary.append("季度挑战未达成")
		log_event("第 %d 季度%s未达成：%d/%d%s。" % [info.quarter, info.name, info.current, info.target, info.unit], "季度挑战")
	close_quarterly_competition(summary)
	start_quarterly_challenge()

func record_metrics_snapshot() -> void:
	state.metrics_history.append({
		"label": date_label(), "year": int(state.year), "month": int(state.month),
		"cash": int(state.cash), "revenue": int(state.total_revenue),
		"orders": int(state.orders_completed), "net": int(state.last_net)
	})
	if state.metrics_history.size() > 36:
		state.metrics_history = state.metrics_history.slice(state.metrics_history.size() - 36)

func annual_metrics() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var by_year: Dictionary = {}
	var previous: Dictionary = {}
	for snapshot in state.metrics_history:
		var year := int(snapshot.get("year", String(snapshot.label).left(4).to_int()))
		if not by_year.has(year):
			var row := {"year": year, "cash": int(snapshot.cash), "revenue": 0, "orders": 0, "net": 0, "points": 0}
			by_year[year] = row
			rows.append(row)
		var annual: Dictionary = by_year[year]
		if not previous.is_empty():
			annual.revenue += max(0, int(snapshot.revenue) - int(previous.revenue))
			annual.orders += max(0, int(snapshot.orders) - int(previous.orders))
		annual.net += int(snapshot.net)
		annual.cash = int(snapshot.cash)
		annual.points += 1
		previous = snapshot
	return rows

func log_event(text: String, category: String = "经营") -> void:
	state.logs.push_front({"date": date_label(), "category": category, "text": text})
	if state.logs.size() > 80:
		state.logs.resize(80)

func record_cash(category: String, amount: int) -> void:
	state.cash += amount
	state.ledger.push_front({"date": date_label(), "category": category, "amount": amount, "closing": state.cash})
	if state.ledger.size() > 60:
		state.ledger.resize(60)

func payroll() -> int:
	var base: int = 220 + max(0, state.staff - 1) * 420
	return int(round(float(base) * float(difficulty_info().cost_factor)))

func office_index() -> int:
	for index in range(Gameplay.offices().size()):
		if Gameplay.offices()[index].id == state.office_id:
			return index
	return 0

func office_info() -> Dictionary:
	return Gameplay.offices()[office_index()]

func office_capacity() -> int:
	return int(office_info().capacity)

func office_rent() -> int:
	return int(round(float(office_info().rent) * float(difficulty_info().cost_factor)))

func upgrade_office() -> Dictionary:
	var next_index := office_index() + 1
	if next_index >= Gameplay.offices().size():
		return fail("当前已经是最高级企业总部。")
	var next_office: Dictionary = Gameplay.offices()[next_index]
	if state.cash < next_office.upgrade_cost:
		return fail("办公室升级预算不足。")
	record_cash("办公室升级", -next_office.upgrade_cost)
	state.office_id = next_office.id
	state.office = next_office.name
	state.rep = min(100, state.rep + 2)
	state.awareness = min(100, state.awareness + 3)
	log_event("办公室升级为%s，容量 %d 人、月租 %s。" % [next_office.name, next_office.capacity, money(next_office.rent)], "办公室")
	return ok("办公室升级完成，新容量已生效。")

func loan_offers() -> Dictionary:
	return {
		"small": {"name": "周转贷款", "principal": 50000, "term": 12, "desc": "12 个月，适合短期订单备货。"},
		"growth": {"name": "成长贷款", "principal": 150000, "term": 24, "desc": "24 个月，适合研发与办公室扩张。"},
		"expansion": {"name": "扩张贷款", "principal": 300000, "term": 24, "desc": "24 个月，需要更高声望或地产担保。"}
	}

func property_value_total() -> int:
	var total := 0
	for property in state.properties:
		total += int(property.value)
	return total

func credit_limit() -> int:
	var base := 100000 + int(state.rep) * 2000 + int(property_value_total() * 0.5)
	return int(round(float(base) * float(strategy_info().get("credit_factor", 1.0))))

func loan_payment_due() -> int:
	if state.loan.is_empty():
		return 0
	return int(state.loan.monthly_payment) + int(state.loan.arrears)

func cash_runway() -> int:
	if state.cash <= 0:
		return 0
	return int(state.cash / max(1, monthly_cost()))

func monthly_risk_checks() -> Array[Dictionary]:
	var risks: Array[Dictionary] = []
	var after_cost := int(state.cash) - monthly_cost()
	if after_cost < 0 and bool(state.settings.get("cash_warnings", true)):
		risks.append({"severity": "critical", "text": "本月固定支出后现金将为 %s，可能进入现金危机。" % money(after_cost), "target": "finance", "action": "检查资金"})
	for order in state.orders:
		if not bool(state.settings.get("order_warnings", true)):
			break
		if order.get("status", "") != "open" or int(order.get("months_left", 99)) > 1:
			continue
		var missing := 0
		if String(order.source) == "agency":
			missing = maxi(0, int(order.qty) - int(state.agency.inventory))
		else:
			var product := find_product(String(order.product_id))
			missing = int(order.qty) if product.is_empty() else maxi(0, int(order.qty) - int(product.inventory))
		if missing > 0:
			risks.append({"severity": "critical", "text": "%s 的订单剩余 %d 个月，仍缺 %d 件库存。" % [order.customer, int(order.months_left), missing], "target": "market", "action": "备货交付"})
	var recall_count := 0
	for product in state.products:
		if bool(product.get("recall_required", false)):
			recall_count += 1
	if recall_count > 0:
		risks.append({"severity": "warning", "text": "%d 款产品仍待召回，继续月结会损失声望与品牌。" % recall_count, "target": "research", "action": "处理召回"})
	if not state.research.is_empty() and int(state.research.get("progress", 0)) >= 100:
		risks.append({"severity": "warning", "text": "《%s》已具备发布条件，尚未命名上市。" % state.research.name, "target": "research", "action": "发布产品"})
	var route_reward := route_achievement_status()
	if bool(route_reward.get("complete", false)) and not bool(route_reward.get("claimed", false)):
		risks.append({"severity": "warning", "text": "路线奖励 %s 尚未领取。" % money(route_reward.reward), "target": "report", "action": "领取奖励"})
	return risks

func monthly_critical_risks() -> Array[Dictionary]:
	var risks: Array[Dictionary] = []
	for risk in monthly_risk_checks():
		if String(risk.severity) == "critical":
			risks.append(risk)
	return risks

func route_stat_value(key: String) -> int:
	return int(state.get("route_stats", {}).get(key, 0))

func change_route_stat(key: String, amount: int = 1) -> void:
	if not state.has("route_stats"):
		state["route_stats"] = {}
	state.route_stats[key] = route_stat_value(key) + amount

func borrow_loan(id: String) -> Dictionary:
	if not loan_offers().has(id):
		return fail("贷款方案不存在。")
	if not state.loan.is_empty():
		return fail("已有贷款未结清，请先提前还款或继续按月偿还。")
	var offer: Dictionary = loan_offers()[id]
	if offer.principal > credit_limit():
		return fail("当前授信额度为 %s，不足以申请该方案。" % money(credit_limit()))
	var total_due := int(round(float(offer.principal) * (1.0 + 0.01 * offer.term)))
	state.loan = {
		"id": id, "name": offer.name, "principal": offer.principal,
		"remaining": total_due, "months_left": offer.term,
		"monthly_payment": int(round(float(total_due) / offer.term)), "arrears": 0
	}
	record_cash("银行放款", offer.principal)
	change_route_stat("loansBorrowed")
	log_event("获得%s %s，分 %d 个月偿还。" % [offer.name, money(offer.principal), offer.term], "银行")
	return ok("贷款已到账，月供已计入现金支出预览。")

func repay_loan() -> Dictionary:
	if state.loan.is_empty():
		return fail("当前没有未结清贷款。")
	var amount := int(state.loan.remaining)
	if state.cash < amount:
		return fail("提前结清需要 %s，当前现金不足。" % money(amount))
	record_cash("提前结清贷款", -amount)
	log_event("提前结清%s，支付 %s。" % [state.loan.name, money(amount)], "银行")
	state.loan = {}
	change_route_stat("loansRepaid")
	state.rep = min(100, state.rep + 2)
	return ok("贷款已全部结清，现金压力解除。")

func monthly_cost() -> int:
	return office_rent() + payroll() + loan_payment_due() + department_budget_total()

func project_defs() -> Dictionary:
	return {
		"repair": {"name": "电子设备维修网点", "months": 2, "cost": 6500, "reward": 23000, "ability": 2, "desc": "现金流稳定，适合开局积累。"},
		"assembly": {"name": "微机装机与培训", "months": 3, "cost": 14500, "reward": 46000, "ability": 3, "desc": "兼顾回款、团队成长与品牌。"},
		"network": {"name": "园区网络改造", "months": 4, "cost": 28000, "reward": 82000, "ability": 5, "desc": "周期更长，但声望与能力收益更高。"}
	}

func research_defs() -> Dictionary:
	return {
		"software": {"name": "办公软件", "months": 5, "cost": 30000, "price": 1200, "unit_cost": 90, "quality": 72, "desc": "复制成本低，需求稳定。"},
		"hardware": {"name": "兼容个人电脑", "months": 7, "cost": 48000, "price": 6800, "unit_cost": 3900, "quality": 78, "desc": "单笔收入高，需要备货现金。"},
		"game": {"name": "原创电脑游戏", "months": 6, "cost": 36000, "price": 360, "unit_cost": 35, "quality": 82, "desc": "品牌成长快，订单量更大。"}
	}

func start_project(id: String) -> Dictionary:
	if not project_defs().has(id):
		return fail("项目不存在。")
	if not state.project.is_empty():
		return fail("已有商业项目在执行，请先完成当前合同。")
	var definition: Dictionary = project_defs()[id]
	if state.cash < definition.cost:
		return fail("项目启动资金不足。")
	record_cash("商业项目启动", -definition.cost)
	state.project = {"id": id, "name": definition.name, "months_left": definition.months, "total_months": definition.months, "reward": definition.reward, "ability": definition.ability}
	log_event("承接《%s》，预计 %d 个月交付。" % [definition.name, definition.months], "项目")
	return ok("项目已启动，按月推进后会自动交付。")

func start_research(id: String) -> Dictionary:
	if not research_defs().has(id):
		return fail("产品路线不存在。")
	if not state.research.is_empty():
		return fail("已有自研项目，请先完成发布。")
	var definition: Dictionary = research_defs()[id]
	if state.cash < definition.cost:
		return fail("研发启动资金不足。")
	record_cash("研发立项", -definition.cost)
	state.research = {"id": id, "name": definition.name, "progress": 0, "months": definition.months, "price": definition.price, "unit_cost": definition.unit_cost, "quality": definition.quality}
	log_event("自研《%s》正式立项。" % definition.name, "研发")
	return ok("研发已立项，每月自动推进。")

func specialty_defs() -> Dictionary:
	return {
		"balanced": {"name": "综合研发", "desc": "每级专利提供品质 +2、同类产品需求 +4%。"},
		"quality": {"name": "品质优先", "desc": "新品品质 +6，每级专利品质 +4、需求 +4%。"},
		"agile": {"name": "快速迭代", "desc": "每月研发进度额外 +4，专利效果与综合研发相同。"},
		"market": {"name": "市场转化", "desc": "新品知名度额外 +4，每级专利需求 +6%、品质 +2。"}
	}

func patent_level(product_type: String) -> int:
	return int(state.patents.get(product_type, 0))

func patent_quality_bonus(product_type: String, level_override: int = -1) -> int:
	var level := patent_level(product_type) if level_override < 0 else level_override
	var per_level := 4 if state.specialty == "quality" else 2
	return max(0, level) * per_level

func patent_demand_factor(product_type: String) -> float:
	var per_level := 0.06 if state.specialty == "market" else 0.04
	return minf(1.30, 1.0 + float(patent_level(product_type)) * per_level)

func choose_specialty(id: String) -> Dictionary:
	if not specialty_defs().has(id):
		return fail("研发专长不存在。")
	if int(state.year) <= int(state.specialty_year):
		return fail("本年度已经确定研发专长，请等待下一年。")
	if id == state.specialty:
		return fail("当前已经采用该研发专长。")
	state.specialty = id
	state.specialty_year = int(state.year)
	var definition: Dictionary = specialty_defs()[id]
	log_event("研发专长调整为“%s”：%s" % [definition.name, definition.desc], "研发")
	return ok("研发专长已调整为“%s”。" % definition.name)

func product_name_taken(product_name: String) -> bool:
	for product in state.products + state.retired_products:
		if String(product.name) == product_name:
			return true
	return false

func release_product(custom_name: String = "") -> Dictionary:
	if state.research.is_empty():
		return fail("当前没有可发布的自研项目。")
	if state.research.progress < 100:
		return fail("研发尚未完成，还需继续推进。")
	var requested_name := custom_name.strip_edges()
	var product_name := requested_name if not requested_name.is_empty() else String(state.research.name)
	if product_name.length() < 2 or product_name.length() > 20:
		return fail("产品名称需要 2—20 个字符。")
	if product_name_taken(product_name):
		if not requested_name.is_empty():
			return fail("已有同名产品，请使用新的产品名称。")
		product_name = "%s %d" % [state.research.name, state.product_seq]
	var product_type := String(state.research.id)
	var patent_before := patent_level(product_type)
	var specialty_quality := 6 if state.specialty == "quality" else 0
	var release_quality := mini(100, int(state.research.quality) + int((state.ability - 60) / 10) + specialty_quality + patent_quality_bonus(product_type, patent_before))
	var product := {
		"id": "P%d" % state.product_seq,
		"name": product_name,
		"type": product_type,
		"price": state.research.price,
		"base_price": state.research.price,
		"unit_cost": state.research.unit_cost,
		"quality": release_quality,
		"inventory": 0,
		"sold": 0,
		"revenue": 0,
		"age_months": 0,
		"generation": 1,
		"status": "active",
		"update_cooldown": 0,
		"promo_months": 0,
		"promo_cooldown": 0,
		"recall_required": false,
		"audit_cooldown": 0
	}
	state.product_seq += 1
	state.products.append(product)
	state.research = {}
	state.patents[product_type] = patent_before + 1
	state.awareness = min(100, state.awareness + 8 + (4 if state.specialty == "market" else 0))
	state.rep = min(100, state.rep + 3)
	change_brand(5)
	record_cash("产品发布", -6000)
	log_event("《%s》上市，技术专利升至 %d 级，品牌 +5。" % [product.name, patent_before + 1], "发布")
	update_annual_goal()
	return ok("《%s》发布成功，专利升至 %d 级、品牌 +5！" % [product.name, patent_before + 1])

func change_brand(amount: int) -> void:
	state.brand = clampi(int(state.get("brand", 0)) + amount, 0, 100)

func brand_factor() -> float:
	return 1.0 + float(state.get("brand", 0)) * 0.002

func lifecycle_info(product: Dictionary) -> Dictionary:
	return Gameplay.lifecycle(int(product.get("age_months", 0)))

func pricing_info(product: Dictionary) -> Dictionary:
	var base_price := int(product.get("base_price", product.price))
	var current_price := int(product.price)
	var minimum_price := maxi(1, int(ceil(float(product.unit_cost) * 1.2)))
	var maximum_price := maxi(minimum_price, base_price * 2)
	var price_factor := clampf(pow(float(base_price) / maxi(1, current_price), 0.55), 0.65, 1.35)
	var promotion_active := int(product.get("promo_months", 0)) > 0
	var promotion_factor := 1.6 if promotion_active else 1.0
	var effective_price := int(round(current_price * 0.8)) if promotion_active else current_price
	return {
		"base_price": base_price, "minimum_price": minimum_price, "maximum_price": maximum_price,
		"price_factor": price_factor, "promotion_factor": promotion_factor,
		"effective_price": effective_price, "promotion_active": promotion_active,
		"combined_factor": price_factor * promotion_factor
	}

func set_product_price(id: String, new_price: int) -> Dictionary:
	var product := find_product(id)
	if product.is_empty() or product.get("status", "active") != "active":
		return fail("当前产品不在在售目录。")
	var info := pricing_info(product)
	if new_price < int(info.minimum_price) or new_price > int(info.maximum_price):
		return fail("定价需在 %s—%s 之间。" % [money(info.minimum_price), money(info.maximum_price)])
	product.price = new_price
	var updated := pricing_info(product)
	log_event("《%s》定价调整为 %s，价格需求系数 ×%.2f。" % [product.name, money(new_price), updated.price_factor], "定价")
	return ok("定价已更新为 %s，仅影响后续订单。" % money(new_price))

func start_promotion(id: String) -> Dictionary:
	var product := find_product(id)
	if product.is_empty() or product.get("status", "active") != "active":
		return fail("当前产品不在在售目录。")
	if int(product.get("promo_months", 0)) > 0:
		return fail("渠道促销正在进行，剩余 %d 个月。" % product.promo_months)
	if int(product.get("promo_cooldown", 0)) > 0:
		return fail("促销准备冷却中，剩余 %d 个月。" % product.promo_cooldown)
	if state.cash < 6000:
		return fail("促销预算不足，需要 ¥6,000。")
	record_cash("渠道促销", -6000)
	product.promo_months = 3
	product.promo_cooldown = 8
	log_event("《%s》启动 3 个月渠道促销：成交价 80%%，需求 ×1.60。" % product.name, "促销")
	return ok("促销已启动：未来 3 个月成交价 80%、需求 ×1.60。")

func settle_product_promotions(summary: Array[String]) -> void:
	for product in state.products:
		if int(product.get("promo_months", 0)) > 0:
			product.promo_months = int(product.promo_months) - 1
			if product.promo_months <= 0:
				summary.append(product.name + "促销结束")
				log_event("《%s》渠道促销结束，恢复标准成交价。" % product.name, "促销")
		product.promo_cooldown = max(0, int(product.get("promo_cooldown", 0)) - 1)

func quality_control_info(product: Dictionary) -> Dictionary:
	var risk := clampf((78.0 - float(product.quality)) * 0.0025, 0.0, 0.12) * float(department_effects().maintenance_risk_factor)
	var recall_cost := maxi(5000, int(round(float(product.sold) * float(product.unit_cost) * 0.12)))
	return {
		"risk": risk,
		"recall_demand_factor": 0.65 if bool(product.get("recall_required", false)) else 1.0,
		"recall_cost": recall_cost,
		"inventory_loss": int(ceil(float(product.inventory) * 0.25)),
		"audit_cost": 4000
	}

func audit_product(id: String) -> Dictionary:
	var product := find_product(id)
	if product.is_empty() or product.get("status", "active") != "active":
		return fail("当前产品不在在售目录。")
	if int(product.get("audit_cooldown", 0)) > 0:
		return fail("品控审核冷却中，剩余 %d 个月。" % product.audit_cooldown)
	if state.cash < 4000:
		return fail("品控审核预算不足，需要 ¥4,000。")
	record_cash("品控审核", -4000)
	product.quality = min(100, int(product.quality) + 4)
	product.audit_cooldown = 6
	state.total_quality_audits = int(state.get("total_quality_audits", 0)) + 1
	change_budget_stat("audits", 1)
	log_event("《%s》完成品控审核，品质 +4。" % product.name, "品控")
	return ok("品控审核完成，品质 +4；召回事件仍需单独处理。")

func recall_product(id: String) -> Dictionary:
	var product := find_product(id)
	if product.is_empty() or product.get("status", "active") != "active":
		return fail("当前产品不在在售目录。")
	if not bool(product.get("recall_required", false)):
		return fail("当前产品没有待处理的召回事件。")
	var info := quality_control_info(product)
	if state.cash < int(info.recall_cost):
		return fail("召回资金不足，需要 %s。" % money(info.recall_cost))
	record_cash("售后召回", -int(info.recall_cost))
	product.inventory = max(0, int(product.inventory) - int(info.inventory_loss))
	product.quality = min(100, int(product.quality) + 5)
	product.recall_required = false
	state.rep = max(0, state.rep - 4)
	change_brand(-3)
	log_event("《%s》完成售后召回，支出 %s，库存损失 %d，品质 +5。" % [product.name, money(info.recall_cost), info.inventory_loss], "召回")
	return ok("召回处理完成，库存损失 %d，品质 +5。" % info.inventory_loss)

func settle_quality_control(summary: Array[String]) -> void:
	for product in state.products:
		product.audit_cooldown = max(0, int(product.get("audit_cooldown", 0)) - 1)
		if bool(product.get("recall_required", false)):
			state.rep = max(0, state.rep - 2)
			change_brand(-2)
			summary.append(product.name + "召回待处理")
			log_event("《%s》召回仍未处理，声望 -2、品牌 -2。" % product.name, "风险")
			continue
		if int(product.sold) <= 0:
			continue
		var risk := float(quality_control_info(product).risk)
		if risk > 0.0 and rng.randf() < risk:
			product.recall_required = true
			change_budget_stat("qualityIncidents", 1)
			summary.append(product.name + "出现质量事故")
			log_event("《%s》出现质量事故，需要安排售后召回。" % product.name, "召回")

func update_product(id: String) -> Dictionary:
	var product := find_product(id)
	if product.is_empty() or product.get("status", "active") != "active":
		return fail("当前产品不在在售目录。")
	if product.update_cooldown > 0:
		return fail("版本更新仍在冷却，剩余 %d 个月。" % product.update_cooldown)
	var cost: int = 12000 + int(product.generation) * 6000
	if state.cash < cost:
		return fail("版本更新预算不足。")
	record_cash("产品版本更新", -cost)
	product.age_months = max(0, int(product.age_months) - 18)
	product.generation += 1
	product.quality = min(100, int(product.quality) + 4)
	product.update_cooldown = 12
	state.awareness = min(100, state.awareness + 2)
	change_brand(2)
	log_event("《%s》第 %d 代版本发布，品质提升、生命周期恢复，品牌 +2。" % [product.name, product.generation], "产品")
	return ok("版本更新完成，品牌 +2；未来 12 个月不能再次更新。")

func retire_product(id: String) -> Dictionary:
	for order in state.orders:
		if order.product_id == id and order.status == "open":
			return fail("仍有未交付订单，请先交付后再退市。")
	for index in range(state.products.size()):
		var product: Dictionary = state.products[index]
		if product.id != id:
			continue
		product.status = "retired"
		state.retired_products.push_front(product)
		state.products.remove_at(index)
		state.rep = max(0, state.rep - 1)
		log_event("《%s》主动退市，库存与销售记录已归档。" % product.name, "产品")
		return ok("产品已退市，不再生成新订单。")
	return fail("产品不存在。")

func supply_defs() -> Dictionary:
	return {
		"software": {"name": "软件授权", "base": 1.0, "amplitude": 0.12, "period": 12.0, "phase": 0.0},
		"hardware": {"name": "硬件元器件", "base": 1.05, "amplitude": 0.25, "period": 18.0, "phase": 4.0},
		"game": {"name": "游戏物料", "base": 1.0, "amplitude": 0.18, "period": 9.0, "phase": -2.0}
	}

func supply_factor(product_type: String, month_offset: int = 0) -> float:
	var definition: Dictionary = supply_defs().get(product_type, supply_defs()["software"])
	var wave := sin(TAU * (float(state.months + month_offset) + float(definition.phase)) / float(definition.period))
	return clampf(float(definition.base) + float(definition.amplitude) * wave, 0.65, 1.40)

func effective_supply_factor(product_type: String) -> float:
	if not state.supply_contract.is_empty() and state.supply_contract.get("type", "") == product_type and int(state.supply_contract.get("months", 0)) > 0:
		return float(state.supply_contract.factor)
	return supply_factor(product_type)

func production_quote(product: Dictionary) -> Dictionary:
	var quantity := 100 if product.type != "hardware" else 20
	var department_factor := float(department_effects().production_cost_factor)
	var supply := effective_supply_factor(String(product.type))
	var contracted: bool = not state.supply_contract.is_empty() and state.supply_contract.get("type", "") == product.type and int(state.supply_contract.get("months", 0)) > 0
	return {
		"quantity": quantity, "department_factor": department_factor, "supply_factor": supply,
		"contracted": contracted,
		"cost": int(round(float(product.unit_cost * quantity) * department_factor * supply))
	}

func production_block_reason(product: Dictionary) -> String:
	if product.is_empty():
		return "产品不存在。"
	var cost := int(production_quote(product).cost)
	return "备货资金不足，需要 %s。" % money(cost) if state.cash < cost else ""

func delivery_block_reason(order: Dictionary) -> String:
	if order.is_empty() or order.get("status", "") != "open":
		return "订单已处理或不存在。"
	if order.source == "agency":
		var missing := int(order.qty) - int(state.agency.inventory)
		return "代理库存不足，还差 %d 件。" % maxi(0, missing) if missing > 0 else ""
	var product := find_product(String(order.product_id))
	if product.is_empty():
		return "自研产品不存在或已退市。"
	var missing := int(order.qty) - int(product.inventory)
	return "自研库存不足，还差 %d 件。" % maxi(0, missing) if missing > 0 else ""

func start_supply_contract(product_type: String) -> Dictionary:
	if not supply_defs().has(product_type):
		return fail("供应类别不存在。")
	if not state.supply_contract.is_empty() and int(state.supply_contract.get("months", 0)) > 0:
		return fail("已有供应锁价合同，剩余 %d 个月。" % state.supply_contract.months)
	if not state.supply_contract.is_empty() and int(state.supply_contract.get("cooldown", 0)) > 0:
		return fail("供应合同冷却中，剩余 %d 个月。" % state.supply_contract.cooldown)
	if state.cash < 3000:
		return fail("锁价服务费不足，需要 ¥3,000。")
	record_cash("供应锁价", -3000)
	state.supply_contract = {"type": product_type, "months": 6, "factor": maxf(0.65, supply_factor(product_type) * 0.95), "cooldown": 10}
	log_event("锁定%s价格 6 个月，供应系数 ×%.2f。" % [supply_defs()[product_type].name, state.supply_contract.factor], "供应")
	return ok("供应价格已锁定 6 个月，系数 ×%.2f。" % state.supply_contract.factor)

func settle_supply_contract(summary: Array[String]) -> void:
	if state.supply_contract.is_empty():
		return
	if int(state.supply_contract.get("months", 0)) > 0:
		state.supply_contract.months = int(state.supply_contract.months) - 1
		if state.supply_contract.months <= 0:
			summary.append("供应锁价结束")
			log_event("供应锁价合同结束，生产成本恢复随行就市。", "供应")
	state.supply_contract.cooldown = max(0, int(state.supply_contract.get("cooldown", 0)) - 1)

func produce_product(id: String) -> Dictionary:
	var product := find_product(id)
	if product.is_empty():
		return fail("产品不存在。")
	var quote := production_quote(product)
	if state.cash < int(quote.cost):
		return fail("备货资金不足。")
	record_cash("生产备货", -int(quote.cost))
	product.inventory += int(quote.quantity)
	change_budget_stat("productionUnits", int(quote.quantity))
	var staff_factor := maxf(0.80, 1.0 - float(state.departments.get("production", 0)) * 0.04)
	var without_budget_cost := int(round(float(product.unit_cost * int(quote.quantity)) * staff_factor * float(quote.supply_factor)))
	change_budget_stat("productionSavings", maxi(0, without_budget_cost - int(quote.cost)))
	log_event("《%s》新增库存 %d 件，成本 %s，供应系数 ×%.2f。" % [product.name, quote.quantity, money(quote.cost), quote.supply_factor], "生产")
	return ok("生产完成，成本 %s，库存已入库。" % money(quote.cost))

func sign_agency() -> Dictionary:
	if state.agency.signed:
		return fail("当前代理合同仍在执行。")
	if state.cash < AGENCY_FEE:
		return fail("代理签约费不足。")
	record_cash("代理签约", -AGENCY_FEE)
	state.agency = {"signed": true, "inventory": 0, "sold": 0, "revenue": 0}
	log_event("签约代理《学习微机》，代理期长期有效。", "市场")
	return ok("代理签约成功，请采购库存。")

func restock_agency() -> Dictionary:
	if not state.agency.signed:
		return fail("请先签订代理合同。")
	var cost := int(round(float(AGENCY_COST * 30) * effective_supply_factor("hardware")))
	if state.cash < cost:
		return fail("采购资金不足。")
	record_cash("代理采购", -cost)
	state.agency.inventory += 30
	return ok("30 件代理商品已入库。")

func department_name(role: String) -> String:
	return {"engineering": "研发部", "production": "生产部", "sales": "销售部", "unassigned": "待分配"}.get(role, "未知部门")

func department_effects() -> Dictionary:
	var engineering := int(state.departments.get("engineering", 0))
	var production := int(state.departments.get("production", 0))
	var sales := int(state.departments.get("sales", 0))
	var engineering_level := department_budget_level("engineering")
	var production_level := department_budget_level("production")
	var sales_level := department_budget_level("sales")
	var maintenance_level := department_budget_level("maintenance")
	return {
		"research_bonus": max(0, engineering - 2) * 2 + engineering_level * 2,
		"production_cost_factor": maxf(0.72, maxf(0.80, 1.0 - float(production) * 0.04) * (1.0 - float(production_level) * 0.02)),
		"sales_factor": 1.0 + minf(0.30, float(sales) * 0.03) + float(sales_level) * 0.03,
		"negotiation_bonus": minf(0.10, float(sales) * 0.01),
		"maintenance_risk_factor": maxf(0.80, 1.0 - float(maintenance_level) * 0.05)
	}

func department_budget_level(role: String) -> int:
	return clampi(int(state.get("department_budgets", {}).get(role, 0)) / 3000, 0, 4)

func department_budget_total() -> int:
	var total := 0
	for role in ["engineering", "production", "sales", "maintenance"]:
		total += int(state.get("department_budgets", {}).get(role, 0))
	return total

func next_department_budget(role: String) -> int:
	var levels := [0, 3000, 6000, 9000, 12000]
	var current := int(state.get("department_budgets", {}).get(role, 0))
	var index := levels.find(current)
	return levels[(index + 1) % levels.size()] if index >= 0 else 0

func department_budget_presets() -> Dictionary:
	return {
		"steady": {"name": "稳健均衡", "desc": "四项各 ¥3,000", "budgets": {"engineering": 3000, "production": 3000, "sales": 3000, "maintenance": 3000}},
		"research": {"name": "研发优先", "desc": "研发 ¥12,000 · 生产与维护各 ¥3,000", "budgets": {"engineering": 12000, "production": 3000, "sales": 0, "maintenance": 3000}},
		"production": {"name": "扩产优先", "desc": "生产 ¥12,000 · 销售与维护各 ¥3,000", "budgets": {"engineering": 0, "production": 12000, "sales": 3000, "maintenance": 3000}},
		"market": {"name": "市场扩张", "desc": "销售 ¥12,000 · 生产与维护各 ¥3,000", "budgets": {"engineering": 0, "production": 3000, "sales": 12000, "maintenance": 3000}}
	}

func apply_department_budget_preset(id: String) -> Dictionary:
	var presets := department_budget_presets()
	if not presets.has(id):
		return fail("预算预设不存在。")
	var preset: Dictionary = presets[id]
	var next_budgets: Dictionary = preset.budgets.duplicate(true)
	var total := 0
	for amount in next_budgets.values():
		total += int(amount)
	var base_cost := monthly_cost() - department_budget_total()
	if base_cost + total > int(state.cash):
		return fail("现金不足，%s需要每月预算%s。" % [preset.name, money(total)])
	state.department_budgets = next_budgets
	state.department_budget_preset = id
	log_event("应用%s预算预设，四项预算合计%s。" % [preset.name, money(total)], "预算")
	return ok("已应用%s，下次月结生效。" % preset.name)

func set_department_budget(role: String, amount: int) -> Dictionary:
	if role not in ["engineering", "production", "sales", "maintenance"] or amount not in [0, 3000, 6000, 9000, 12000]:
		return fail("部门或预算档位无效。")
	var current := int(state.department_budgets.get(role, 0))
	var base_cost := monthly_cost() - department_budget_total()
	var next_total := department_budget_total() - current + amount
	if base_cost + next_total > int(state.cash):
		return fail("预算总额与固定支出不能超过当前现金。")
	state.department_budgets[role] = amount
	state.department_budget_preset = "custom"
	log_event("%s月度预算调整为%s，四项预算合计%s。" % [department_name(role) if role != "maintenance" else "维护预算", money(amount), money(next_total)], "预算")
	return ok("月度预算已调整，下次月结生效。")

func settle_department_budgets(summary: Array[String]) -> void:
	var total := department_budget_total()
	if total <= 0:
		return
	record_cash("部门月度预算", -total)
	summary.append("部门预算支出 " + money(total))

func change_budget_stat(key: String, amount: int) -> void:
	if not state.current_budget_stats.has(key):
		return
	state.current_budget_stats[key] = int(state.current_budget_stats[key]) + amount

func record_budget_performance() -> void:
	var stats: Dictionary = state.current_budget_stats.duplicate(true)
	stats["date"] = date_label()
	stats["months"] = int(state.months)
	stats["preset"] = String(state.get("department_budget_preset", "custom"))
	stats["budgets"] = state.department_budgets.duplicate(true)
	stats["spend"] = department_budget_total()
	stats["maintenanceRiskFactor"] = float(department_effects().maintenance_risk_factor)
	state.budget_performance_history.append(stats)
	if state.budget_performance_history.size() > 12:
		state.budget_performance_history = state.budget_performance_history.slice(state.budget_performance_history.size() - 12)
	for key in state.current_budget_stats:
		state.current_budget_stats[key] = 0

func latest_budget_performance() -> Dictionary:
	return state.budget_performance_history.back() if not state.budget_performance_history.is_empty() else {}

func budget_performance_comparison() -> Dictionary:
	var history: Array = state.budget_performance_history
	if history.size() < 2:
		return {"available": false, "deltas": {}}
	var current: Dictionary = history.back()
	var previous: Dictionary = history[history.size() - 2]
	var deltas := {}
	for key in ["spend", "researchGain", "budgetResearchGain", "productionUnits", "productionSavings", "orderRevenue", "audits", "qualityIncidents"]:
		deltas[key] = int(current.get(key, 0)) - int(previous.get(key, 0))
	return {"available": true, "currentDate": String(current.date), "previousDate": String(previous.date), "deltas": deltas}

func budget_preset_performance() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for preset_id in ["steady", "research", "production", "market"]:
		var definition: Dictionary = department_budget_presets()[preset_id]
		var row := {"id": preset_id, "name": definition.name, "months": 0, "spend": 0, "researchGain": 0, "budgetResearchGain": 0, "productionUnits": 0, "productionSavings": 0, "orderRevenue": 0, "audits": 0, "qualityIncidents": 0}
		for entry in state.budget_performance_history:
			if String(entry.get("preset", "custom")) != preset_id:
				continue
			row.months = int(row.months) + 1
			for key in ["spend", "researchGain", "budgetResearchGain", "productionUnits", "productionSavings", "orderRevenue", "audits", "qualityIncidents"]:
				row[key] = int(row[key]) + int(entry.get(key, 0))
		var months := maxi(1, int(row.months))
		row["averageSpend"] = int(round(float(row.spend) / months)) if int(row.months) > 0 else 0
		row["averageResearch"] = int(round(float(row.researchGain) / months)) if int(row.months) > 0 else 0
		row["averageSavings"] = int(round(float(row.productionSavings) / months)) if int(row.months) > 0 else 0
		row["averageRevenue"] = int(round(float(row.orderRevenue) / months)) if int(row.months) > 0 else 0
		rows.append(row)
	return rows

func change_department(role: String, delta: int) -> Dictionary:
	if role not in ["engineering", "production", "sales"] or delta not in [-1, 1]:
		return fail("无效的部门调岗操作。")
	if delta > 0:
		if int(state.departments.get("unassigned", 0)) <= 0:
			return fail("没有待分配员工，请先从其他部门调出。")
		state.departments.unassigned = int(state.departments.unassigned) - 1
		state.departments[role] = int(state.departments.get(role, 0)) + 1
	else:
		if int(state.departments.get(role, 0)) <= 0:
			return fail("该部门没有可调出的员工。")
		state.departments[role] = int(state.departments[role]) - 1
		state.departments.unassigned = int(state.departments.get("unassigned", 0)) + 1
	log_event("%s%s 1 人，待分配 %d 人。" % [department_name(role), "调入" if delta > 0 else "调出", state.departments.unassigned], "组织")
	return ok("部门调岗完成，员工总人数与工资不变。")

func hire() -> Dictionary:
	return hire_role("engineering")

func hire_role(role: String) -> Dictionary:
	if role not in ["engineering", "production", "sales"]:
		return fail("招聘岗位不存在。")
	if state.staff >= office_capacity():
		return fail("当前办公室最多容纳 %d 人，请先升级办公室。" % office_capacity())
	var cost: int = 1800 + state.staff * 300
	if state.cash < cost:
		return fail("招聘与安置资金不足。")
	record_cash("招聘", -cost)
	state.staff += 1
	state.departments[role] = int(state.departments.get(role, 0)) + 1
	if role == "engineering":
		state.ability = min(100, state.ability + 1)
	elif role == "sales":
		state.awareness = min(100, state.awareness + 1)
	state.morale = max(0, state.morale - 2)
	log_event("一名新员工加入%s。" % department_name(role), "人才")
	return ok("%s招聘完成，每月工资增加。" % department_name(role))

func train() -> Dictionary:
	var cost: int = 2400 + state.staff * 500
	if state.cash < cost:
		return fail("培训预算不足。")
	record_cash("培训", -cost)
	state.ability = min(100, state.ability + 4)
	state.morale = min(100, state.morale + 5)
	log_event("团队完成技术与服务培训，能力 +4、士气 +5。", "人才")
	return ok("培训完成。")

func advertise() -> Dictionary:
	if state.cash < 8000:
		return fail("广告预算不足。")
	record_cash("广告投放", -8000)
	state.awareness = min(100, state.awareness + 7)
	state.rep = min(100, state.rep + 1)
	change_brand(3)
	log_event("投放行业报刊与门店广告，知名度提升，品牌 +3。", "市场")
	return ok("广告已投放，品牌 +3，后续自研订单需求提高。")

func rival_by_id(id: String) -> Dictionary:
	for rival in state.rivals:
		if rival.id == id:
			return rival
	return {}

func advance_rivals(summary: Array[String]) -> void:
	if state.npc_pressure.months > 0:
		state.npc_pressure.months -= 1
		if state.npc_pressure.months <= 0:
			state.npc_pressure = {"months": 0, "factor": 1.0, "source": ""}
	for index in range(state.rivals.size()):
		var rival: Dictionary = state.rivals[index]
		rival.cooldown = max(0, int(rival.cooldown) - 1)
		rival.monthly_revenue = int((float(rival.share) * 1000.0 + float(rival.tech) * 120.0) * float(era_info().demand))
		rival.asset += rival.monthly_revenue
		if (state.months + index) % 12 == 11:
			rival.tech = min(100, rival.tech + 1)
	if state.months > 0 and state.months % 6 == 5:
		var rival: Dictionary = state.rivals[int(state.months / 6) % state.rivals.size()]
		rival.tech = min(100, rival.tech + 1)
		rival.awareness = min(100, rival.awareness + 2)
		rival.asset = max(0, rival.asset - 20000)
		state.npc_pressure = {"months": 2, "factor": 0.88, "source": rival.name + "新品"}
		summary.append(rival.name + "新品施压")
		log_event("%s 发布新品，未来 2 个月公司订单需求 ×0.88。" % rival.name, "竞争")

func counter_rival(id: String) -> Dictionary:
	var rival := rival_by_id(id)
	if rival.is_empty():
		return fail("竞争企业不存在。")
	if rival.cooldown > 0:
		return fail("该企业应对方案冷却中，剩余 %d 个月。" % rival.cooldown)
	if state.cash < 8000:
		return fail("竞争应对预算不足。")
	record_cash("竞争应对", -8000)
	state.awareness = min(100, state.awareness + 4)
	state.rep = min(100, state.rep + 1)
	state.share = min(60.0, state.share + 0.2)
	rival.awareness = max(0, rival.awareness - 2)
	rival.asset = max(0, rival.asset - 5000)
	rival.cooldown = 3
	state.competition_actions += 1
	state.npc_pressure = {"months": 0, "factor": 1.0, "source": ""}
	log_event("针对 %s 的联合营销与技术回应生效，竞争压力解除。" % rival.name, "竞争")
	return ok("竞争应对完成，公司知名度与份额提升。")

func property_by_id(id: String) -> Dictionary:
	for property in state.properties:
		if property.id == id:
			return property
	return {}

func buy_property(definition_id: String) -> Dictionary:
	if not Gameplay.property_defs().has(definition_id):
		return fail("地产项目不存在。")
	var definition: Dictionary = Gameplay.property_defs()[definition_id]
	if state.cash < definition.price:
		return fail("地产购置预算不足。")
	record_cash("购置地产", -definition.price)
	var property := {
		"id": "RE%d" % state.property_seq, "definition_id": definition_id,
		"name": definition.name, "purchase_price": definition.price,
		"value": definition.price, "base_rent": definition.rent,
		"condition": 100, "months": 0
	}
	state.property_seq += 1
	state.properties.append(property)
	log_event("购入%s，月租 %s。" % [definition.name, money(definition.rent)], "地产")
	return ok("地产购置完成，下个月开始产生租金。")

func settle_properties(summary: Array[String]) -> void:
	for property in state.properties:
		property.months += 1
		property.condition = max(0, int(property.condition) - 1)
		var rent_factor := 0.75 if property.condition < 50 else 1.0
		var rent := int(round(float(property.base_rent) * rent_factor))
		record_cash("地产租金", rent)
		state.total_revenue += rent
		if property.months % 12 == 0:
			property.value = int(round(float(property.value) * 1.02))
	if not state.properties.is_empty():
		summary.append("地产租金已到账")

func settle_loan(summary: Array[String]) -> void:
	if state.loan.is_empty():
		return
	var due := loan_payment_due()
	if state.cash >= due:
		record_cash("贷款还款", -due)
		state.loan.remaining = max(0, int(state.loan.remaining) - int(state.loan.monthly_payment))
		state.loan.arrears = 0
	else:
		state.loan.arrears += int(state.loan.monthly_payment)
		state.rep = max(0, state.rep - 2)
		summary.append("贷款逾期未付")
		log_event("本月贷款未足额支付，累计逾期 %s，声望 -2。" % money(state.loan.arrears), "银行")
	state.loan.months_left = max(0, int(state.loan.months_left) - 1)
	if state.loan.remaining <= 0:
		log_event("银行贷款已全部还清。", "银行")
		state.loan = {}
		change_route_stat("loansRepaid")
	elif state.loan.months_left <= 0:
		summary.append("贷款已过合同期")

func maintain_property(id: String) -> Dictionary:
	var property := property_by_id(id)
	if property.is_empty():
		return fail("地产不存在。")
	if property.condition >= 100:
		return fail("当前房屋状况良好，无需维护。")
	var cost: int = 3000 + (100 - int(property.condition)) * 60
	if state.cash < cost:
		return fail("地产维护预算不足。")
	record_cash("地产维护", -cost)
	property.condition = min(100, int(property.condition) + 25)
	log_event("%s 完成维护，状况提升至 %d。" % [property.name, property.condition], "地产")
	return ok("维护完成，租金系数已按新状况重新计算。")

func sell_property(id: String) -> Dictionary:
	for index in range(state.properties.size()):
		var property: Dictionary = state.properties[index]
		if property.id != id:
			continue
		var payout := int(round(float(property.value) * 0.95))
		record_cash("出售地产", payout)
		log_event("出售%s，回款 %s。" % [property.name, money(payout)], "地产")
		state.properties.remove_at(index)
		return ok("地产出售完成，回款已到账。")
	return fail("地产不存在。")

func find_product(id: String) -> Dictionary:
	for product in state.products + state.retired_products:
		if product.id == id:
			return product
	return {}

func deliver_order(id: String) -> Dictionary:
	for order in state.orders:
		if order.id != id:
			continue
		if order.status != "open":
			return fail("该订单已处理。")
		if order.source == "agency":
			if state.agency.inventory < order.qty:
				return fail("代理库存不足，请先采购。")
			state.agency.inventory -= order.qty
			state.agency.sold += order.qty
			state.agency.revenue += order.total
		else:
			var product := find_product(order.product_id)
			if product.is_empty() or product.inventory < order.qty:
				return fail("自研产品库存不足，请先生产。")
			product.inventory -= order.qty
			product.sold += order.qty
			product.revenue += order.total
		order.status = "delivered"
		var result_message := ""
		if int(order.get("due_months", 0)) > 0:
			state.receivables.push_front({
				"id": "AR-" + order.id, "customer": order.customer, "amount": order.total,
				"due_months": order.due_months, "reliability": order.reliability,
				"overdue_months": 0, "status": "pending"
			})
			log_event("交付 %s，形成应收 %s，客户信用 %d。" % [order.customer, money(order.total), order.reliability], "应收")
			result_message = "订单已交付，货款进入应收账款。"
		else:
			record_cash("订单回款", order.total)
			log_event("交付 %s，即时回款 %s。" % [order.customer, money(order.total)], "订单")
			result_message = "订单已交付，货款已到账。"
		state.total_revenue += order.total
		state.orders_completed += 1
		change_budget_stat("orderRevenue", int(order.total))
		var relation := customer_info(String(order.customer))
		relation.completed = int(relation.completed) + 1
		change_customer_trust(String(order.customer), 4 + (2 if bool(order.get("bulk", false)) else 0))
		state.rep = min(100, state.rep + 1)
		state.share = min(60.0, state.share + 0.3)
		if order.source == "own":
			change_brand(1)
			result_message += " 准时交付自研产品，品牌 +1。"
		update_annual_goal()
		return ok(result_message)
	return fail("订单不存在。")

func negotiation_info(order: Dictionary) -> Dictionary:
	var price_ratio := 1.0
	if order.get("source", "") == "own":
		var product := find_product(String(order.product_id))
		if not product.is_empty():
			price_ratio = float(product.price) / maxi(1, int(product.get("base_price", product.price)))
	var chance := 0.55 + float(state.rep) * 0.002 + float(state.get("brand", 0)) * 0.0015
	chance += float(department_effects().negotiation_bonus)
	chance += (float(order.get("reliability", 85)) - 85.0) * 0.003
	chance -= maxf(0.0, price_ratio - 1.0) * 0.25
	chance += maxf(0.0, 1.0 - price_ratio) * 0.10
	return {
		"chance": clampf(chance, 0.25, 0.90),
		"premium_total": int(round(float(order.total) * 1.1))
	}

func negotiate_order(id: String) -> Dictionary:
	for order in state.orders:
		if order.id != id:
			continue
		if order.status != "open":
			return fail("该订单已处理，无法议价。")
		if bool(order.get("negotiation_used", false)):
			return fail("该订单已经完成谈判。")
		var info := negotiation_info(order)
		order.negotiation_used = true
		if rng.randf() < float(info.chance):
			order.total = int(info.premium_total)
			order.unit_price = int(round(float(order.total) / maxi(1, int(order.qty))))
			order.negotiated = "premium"
			state.rep = min(100, state.rep + 1)
			log_event("%s 接受溢价，订单货款提升至 %s。" % [order.customer, money(order.total)], "谈判")
			return ok("客户接受溢价，订单货款调整为 %s。" % money(order.total))
		order.negotiated = "rejected"
		change_customer_trust(String(order.customer), -2)
		state.rep = max(0, state.rep - 1)
		log_event("%s 拒绝加价，维持原货款 %s。" % [order.customer, money(order.total)], "谈判")
		return ok("客户拒绝加价，原货款不变；本次谈判已结束。")
	return fail("订单不存在。")

func bulk_contract(id: String) -> Dictionary:
	for order in state.orders:
		if order.id != id:
			continue
		if order.status != "open":
			return fail("该订单已处理，无法签订批量合同。")
		if order.source != "own":
			return fail("批量合同仅适用于自研产品订单。")
		if bool(order.get("negotiation_used", false)):
			return fail("该订单已经完成谈判。")
		if int(order.qty) < 5:
			return fail("订单数量至少为 5 才能签订批量合同。")
		for existing in state.orders:
			if existing.id != id and existing.status == "open" and bool(existing.get("bulk", false)):
				return fail("已有一笔进行中的批量合同，请先交付。")
		var original_total := int(order.total)
		order.qty = int(order.qty) * 3
		order.total = int(round(float(original_total) * 2.7))
		order.unit_price = int(round(float(order.total) / order.qty))
		order.months_left = maxi(5, int(order.months_left))
		order.due_months = maxi(2, int(order.get("due_months", 0)))
		order.reliability = mini(99, int(order.get("reliability", 85)) + 5)
		order.negotiation_used = true
		order.bulk = true
		order.negotiated = "bulk"
		change_customer_trust(String(order.customer), 3)
		log_event("与 %s 签订批量合同：数量 ×3、九折货款、交付期至少 5 个月。" % order.customer, "合同")
		return ok("批量合同已签订：数量 ×3、九折货款，请提前备货。")
	return fail("订单不存在。")

func customer_info(customer: String) -> Dictionary:
	if not state.has("customer_relations"):
		state["customer_relations"] = {}
	if not state.customer_relations.has(customer):
		state.customer_relations[customer] = {
			"trust": 50, "completed": 0, "overdue": 0,
			"renewals": 0, "renewal_cooldown": 0
		}
	return state.customer_relations[customer]

func change_customer_trust(customer: String, amount: int) -> void:
	var relation := customer_info(customer)
	relation.trust = clampi(int(relation.trust) + amount, 0, 100)

func latest_delivered_order(customer: String) -> Dictionary:
	for order in state.orders:
		if order.customer == customer and order.status == "delivered":
			return order
	return {}

func renew_customer_order(customer: String) -> Dictionary:
	var relation := customer_info(customer)
	if int(relation.trust) < 55:
		return fail("客户信任达到 55 后才能续约。")
	if int(relation.renewal_cooldown) > 0:
		return fail("续约冷却中，剩余 %d 个月。" % relation.renewal_cooldown)
	var open_count := 0
	for order in state.orders:
		if order.status == "open":
			open_count += 1
	if open_count >= 3:
		return fail("待交付订单已达到 3 笔，请先完成现有订单。")
	var previous := latest_delivered_order(customer)
	if previous.is_empty():
		return fail("该客户还没有已交付订单，无法续约。")
	if previous.source == "own":
		var product := find_product(String(previous.product_id))
		if product.is_empty() or product.get("status", "active") != "active":
			return fail("原产品已退市，无法续约。")
	elif not bool(state.agency.get("signed", false)):
		return fail("代理合同已失效，无法续约。")
	var quantity := maxi(1, int(ceil(float(previous.qty) * 0.6)))
	var unit_price := int(previous.get("unit_price", int(float(previous.total) / maxi(1, int(previous.qty)))))
	create_order(String(previous.product_name), String(previous.product_id), String(previous.source), quantity, unit_price, customer)
	var renewed: Dictionary = state.orders[0]
	renewed.months_left = 3
	renewed.renewal = true
	relation.renewals = int(relation.renewals) + 1
	relation.renewal_cooldown = 6
	change_customer_trust(customer, 2)
	log_event("%s 签订续约订单：《%s》× %d，交付期 3 个月。" % [customer, renewed.product_name, renewed.qty], "续约")
	return ok("续约订单已签订：%s × %d，信任 +2。" % [renewed.product_name, renewed.qty])

func advance_customer_relations() -> void:
	for relation in state.customer_relations.values():
		relation.renewal_cooldown = max(0, int(relation.get("renewal_cooldown", 0)) - 1)

func receivable_by_id(id: String) -> Dictionary:
	for receivable in state.receivables:
		if receivable.id == id:
			return receivable
	return {}

func pending_receivables() -> int:
	var total := 0
	for receivable in state.receivables:
		if receivable.status == "pending":
			total += int(receivable.amount)
	return total

func collect_receivable(id: String) -> Dictionary:
	var receivable := receivable_by_id(id)
	if receivable.is_empty() or receivable.status != "pending":
		return fail("应收账款不存在或已经处理。")
	var received := int(round(float(receivable.amount) * 0.9))
	record_cash("应收折价回款", received)
	receivable.status = "collected_discount"
	log_event("%s 应收折价回款 %s，折价损失 %s。" % [receivable.customer, money(received), money(receivable.amount - received)], "应收")
	return ok("应收已提前回收 90%，现金立即到账。")

func receivable_dun_definitions() -> Array[Dictionary]:
	return [
		{"id": "gentle", "name": "温和催收", "cost": 500, "dueReduction": 0, "reliabilityBonus": 5, "trustDelta": 2, "desc": "账期不变 · 信用 +5 · 信任 +2"},
		{"id": "standard", "name": "标准催收", "cost": 1000, "dueReduction": 1, "reliabilityBonus": 10, "trustDelta": 0, "desc": "账期 -1 月 · 信用 +10 · 信任不变"},
		{"id": "legal", "name": "法务催收", "cost": 2500, "dueReduction": 2, "reliabilityBonus": 20, "trustDelta": -8, "desc": "账期 -2 月 · 信用 +20 · 信任 -8"}
	]

func receivable_dun_options(id: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var receivable := receivable_by_id(id)
	var active: bool = not receivable.is_empty() and receivable.status == "pending" and not bool(receivable.get("collection_attempted", false))
	for definition in receivable_dun_definitions():
		var row: Dictionary = definition.duplicate(true)
		var affordable: bool = int(state.cash) >= int(row.cost)
		row["enabled"] = active and affordable
		row["reason"] = "当前不能催收。" if not active else "催收费用不足。" if not affordable else ""
		rows.append(row)
	return rows

func dun_receivable(id: String, strategy_id: String = "standard") -> Dictionary:
	var receivable := receivable_by_id(id)
	if receivable.is_empty() or receivable.status != "pending":
		return fail("只有待回应收可以催收。")
	if bool(receivable.get("collection_attempted", false)):
		return fail("该应收已经完成催收，不能重复操作。")
	var selected: Dictionary = {}
	for option in receivable_dun_options(id):
		if String(option.id) == strategy_id:
			selected = option
			break
	if selected.is_empty():
		return fail("催收策略不存在。")
	var cost := int(selected.cost)
	if int(state.cash) < cost:
		return fail("%s需要 %s，当前现金不足。" % [selected.name, money(cost)])
	record_cash("应收催收", -cost)
	receivable.collection_attempted = true
	receivable.collection_strategy = strategy_id
	receivable.collectionTrustDelta = int(selected.trustDelta)
	receivable.due_months = maxi(0, int(receivable.due_months) - int(selected.dueReduction))
	receivable.reliability = mini(100, int(receivable.reliability) + int(selected.reliabilityBonus))
	if int(selected.trustDelta) != 0:
		change_customer_trust(String(receivable.customer), int(selected.trustDelta))
	log_event("%s 应收%s完成：%s。" % [receivable.customer, selected.name, selected.desc], "应收")
	return ok("%s完成：%s。" % [selected.name, selected.desc])

func receivable_dun_analytics() -> Dictionary:
	var by_type: Dictionary = {}
	for definition in receivable_dun_definitions():
		by_type[definition.id] = {"id": definition.id, "name": definition.name, "uses": 0, "collected": 0, "pending": 0, "bad": 0, "resolved": 0, "successRate": 0, "spent": 0, "trustDelta": 0}
	var attempts := 0
	var collected := 0
	var pending := 0
	var bad := 0
	var resolved := 0
	var spent := 0
	for receivable in state.receivables:
		if not bool(receivable.get("collection_attempted", false)):
			continue
		var id := String(receivable.get("collection_strategy", "standard"))
		if id.is_empty():
			id = "standard"
		if not by_type.has(id):
			continue
		var definition: Dictionary = {}
		for candidate in receivable_dun_definitions():
			if String(candidate.id) == id:
				definition = candidate
				break
		var row: Dictionary = by_type[id]
		row.uses = int(row.uses) + 1
		row.spent = int(row.spent) + int(definition.cost)
		row.trustDelta = int(row.trustDelta) + int(receivable.get("collectionTrustDelta", 0))
		attempts += 1
		spent += int(definition.cost)
		var status := String(receivable.status)
		if status in ["collected", "collected_discount"]:
			row.collected = int(row.collected) + 1
			row.resolved = int(row.resolved) + 1
			collected += 1
			resolved += 1
		elif status in ["bad_debt", "recovered"]:
			row.bad = int(row.bad) + 1
			row.resolved = int(row.resolved) + 1
			bad += 1
			resolved += 1
		elif status == "pending":
			row.pending = int(row.pending) + 1
			pending += 1
	for id in by_type:
		var row: Dictionary = by_type[id]
		row.successRate = int(round(100.0 * float(row.collected) / maxi(1, int(row.resolved)))) if int(row.resolved) > 0 else 0
	return {
		"attempts": attempts, "collected": collected, "pending": pending, "bad": bad,
		"resolved": resolved, "spent": spent,
		"successRate": int(round(100.0 * float(collected) / maxi(1, resolved))) if resolved > 0 else 0,
		"byType": by_type
	}

func receivable_dun_recommendation(id: String) -> Dictionary:
	var receivable := receivable_by_id(id)
	if receivable.is_empty() or receivable.status != "pending" or bool(receivable.get("collection_attempted", false)):
		return {"available": false, "reason": "当前应收无需催收。"}
	if int(state.cash) < monthly_cost() * 2:
		var received := int(round(float(receivable.amount) * 0.9))
		return {
			"available": true, "id": "discount", "name": "折价回款", "cost": 0,
			"costLabel": "立即到账 " + money(received), "reason": "现金不足以覆盖两个月支出，优先立即回收 90% 货款。",
			"historyUsed": false, "enabled": true, "disabledReason": ""
		}
	if int(receivable.amount) <= 6000:
		return {
			"available": true, "id": "none", "name": "暂不催收", "cost": 0,
			"costLabel": "无费用", "reason": "单笔金额不超过 ¥6,000，催收费用可能超过增量回款，保留原账期。",
			"historyUsed": false, "enabled": true, "disabledReason": ""
		}
	var analytics := receivable_dun_analytics()
	var best: Dictionary = {}
	for definition in receivable_dun_definitions():
		var row: Dictionary = analytics.byType[definition.id]
		if int(row.resolved) < 2:
			continue
		if best.is_empty() or int(row.successRate) > int(best.successRate) or (int(row.successRate) == int(best.successRate) and int(definition.cost) < int(best.cost)):
			best = row.duplicate(true)
			best["cost"] = int(definition.cost)
	var strategy_id := ""
	var reason := ""
	var history_used := false
	if not best.is_empty() and int(state.cash) >= int(best.cost):
		strategy_id = String(best.id)
		reason = "历史已结算 %d 次，回款成功率 %d%%，优先采用实际表现。" % [int(best.resolved), int(best.successRate)]
		history_used = true
	else:
		var trust := int(customer_info(String(receivable.customer)).trust)
		if trust < 50:
			strategy_id = "gentle"
			reason = "客户信任低于 50，样本不足时优先修复关系。"
		elif int(receivable.amount) <= 15000:
			strategy_id = "gentle"
			reason = "中小额应收优先控制催收费用，并保留客户关系收益。"
		elif int(receivable.amount) >= 40000:
			strategy_id = "legal"
			reason = "高额应收的信用增益更容易覆盖法务费用。"
		elif int(receivable.due_months) >= 2 and int(receivable.reliability) < 60:
			strategy_id = "legal"
			reason = "账期较长且回款信用偏低，样本不足时优先加速回款。"
		else:
			strategy_id = "standard"
			reason = "历史样本不足，标准催收在费用与账期间较均衡。"
	for option in receivable_dun_options(id):
		if String(option.id) == strategy_id:
			return {
				"available": true, "id": strategy_id, "name": option.name, "cost": option.cost,
				"costLabel": money(option.cost), "reason": reason, "historyUsed": history_used,
				"enabled": option.enabled, "disabledReason": option.reason
			}
	return {"available": false, "reason": "暂无可用催收策略。"}

func bad_debt_recovery_info(id: String) -> Dictionary:
	var receivable := receivable_by_id(id)
	if receivable.is_empty():
		return {"available": false, "cost": 2000, "recovery": 0, "net": -2000}
	var recovered := int(receivable.get("recoveredAmount", 0)) if receivable.status == "recovered" else int(round(float(receivable.amount) * 0.5))
	return {
		"available": receivable.status == "bad_debt", "cost": 2000,
		"recovery": recovered, "net": recovered - 2000
	}

func recover_bad_debt(id: String) -> Dictionary:
	var receivable := receivable_by_id(id)
	if receivable.is_empty() or receivable.status != "bad_debt":
		return fail("只有已形成的坏账可以追回。")
	if int(state.cash) < 2000:
		return fail("坏账追回需要 ¥2,000，当前现金不足。")
	var recovered := int(round(float(receivable.amount) * 0.5))
	record_cash("坏账追回", recovered)
	record_cash("坏账追回费用", -2000)
	state.bad_debt = maxi(0, int(state.bad_debt) - recovered)
	receivable.status = "recovered"
	receivable.recoveredAmount = recovered
	receivable.recoveryCost = 2000
	log_event("%s 坏账追回 %s，费用 %s，剩余未收坏账 %s。" % [receivable.customer, money(recovered), money(2000), money(state.bad_debt)], "应收")
	return ok("坏账追回完成，50% 款项已到账，未重复计入累计营收。")

func settle_receivables(summary: Array[String]) -> void:
	for receivable in state.receivables:
		if receivable.status != "pending":
			continue
		receivable.due_months -= 1
		if receivable.due_months > 0:
			continue
		var roll: int = abs(hash("%s:%d" % [receivable.id, state.months])) % 100
		if roll < int(receivable.reliability):
			record_cash("应收回款", receivable.amount)
			receivable.status = "collected"
			log_event("%s 应收到账 %s。" % [receivable.customer, money(receivable.amount)], "应收")
		else:
			receivable.overdue_months += 1
			if receivable.overdue_months >= 3:
				receivable.status = "bad_debt"
				state.bad_debt += int(receivable.amount)
				state.rep = max(0, state.rep - 2)
				log_event("%s 应收形成坏账 %s，声望 -2。" % [receivable.customer, money(receivable.amount)], "风险")
			else:
				receivable.due_months = 1
				log_event("%s 暂未回款，进入第 %d 次逾期。" % [receivable.customer, receivable.overdue_months], "应收")
	if pending_receivables() > 0:
		summary.append("仍有应收未回")

func total_patent_levels() -> int:
	var total := 0
	for level in state.patents.values():
		total += int(level)
	return total

func total_renewals() -> int:
	var total := 0
	for relation in state.customer_relations.values():
		total += int(relation.get("renewals", 0))
	return total

func route_challenge() -> Dictionary:
	var product_count: int = state.products.size() + state.retired_products.size()
	match String(state.get("strategy", "balanced")):
		"balanced":
			return {"name": "稳健起步", "desc": "完成 5 个商业项目、发布 1 款产品并交付 10 笔订单", "current": mini(5, int(state.total_projects)), "target": 5, "secondaryLabel": "自研产品", "secondaryCurrent": mini(1, product_count), "secondaryTarget": 1, "tertiaryLabel": "客户订单", "tertiaryCurrent": mini(10, int(state.orders_completed)), "tertiaryTarget": 10, "complete": achievement_value("balanced_diversified") >= 1}
		"technical":
			return {"name": "技术驱动", "desc": "累计发布 2 款自研产品", "current": mini(2, product_count), "target": 2, "secondaryLabel": "", "secondaryCurrent": 0, "secondaryTarget": 0, "complete": achievement_value("technical_innovation") >= 1}
		"merchant":
			return {"name": "市场先行", "desc": "累计完成 20 笔客户订单", "current": mini(20, int(state.orders_completed)), "target": 20, "secondaryLabel": "", "secondaryCurrent": 0, "secondaryTarget": 0, "complete": achievement_value("merchant_network") >= 1}
		"capital":
			return {"name": "资本运作", "desc": "完成 2 次借款并全部结清", "current": mini(2, route_stat_value("loansRepaid")), "target": 2, "secondaryLabel": "借款次数", "secondaryCurrent": mini(2, route_stat_value("loansBorrowed")), "secondaryTarget": 2, "complete": achievement_value("capital_leverage") >= 1}
		"incubator":
			return {"name": "技术孵化", "desc": "软件、硬件与游戏专利总等级达到 6", "current": mini(6, total_patent_levels()), "target": 6, "secondaryLabel": "", "secondaryCurrent": 0, "secondaryTarget": 0, "complete": achievement_value("incubator_patents") >= 1}
		"franchise":
			return {"name": "连锁经营", "desc": "代理累计销售 500 件，并完成 5 次客户续约", "current": mini(500, int(state.agency.get("sold", 0))), "target": 500, "secondaryLabel": "客户续约", "secondaryCurrent": mini(5, total_renewals()), "secondaryTarget": 5, "complete": achievement_value("franchise_network") >= 1}
	return {}

func route_challenge_action() -> Dictionary:
	match String(state.get("strategy", "balanced")):
		"balanced":
			if int(state.total_projects) < 5:
				return {"label": "承接商业项目", "target": "projects"}
			if state.products.size() + state.retired_products.size() < 1:
				return {"label": "启动自研产品", "target": "research"}
			return {"label": "检查客户订单", "target": "market"}
		"technical", "incubator":
			return {"label": "推进自研与专利", "target": "research"}
		"merchant", "franchise":
			return {"label": "备货并交付订单", "target": "market"}
		"capital":
			return {"label": "管理贷款与授信", "target": "finance"}
	return {"label": "查看经营报表", "target": "report"}

func route_achievement_id() -> String:
	var ids := {"balanced": "balanced_diversified", "technical": "technical_innovation", "merchant": "merchant_network", "capital": "capital_leverage", "incubator": "incubator_patents", "franchise": "franchise_network"}
	return String(ids.get(String(state.get("strategy", "balanced")), ""))

func route_achievement_status() -> Dictionary:
	var id := route_achievement_id()
	if id.is_empty():
		return {}
	var definition: Dictionary = achievement_defs()[id]
	return {"id": id, "name": definition.name, "reward": int(definition.reward), "complete": achievement_value(definition.metric) >= int(definition.target), "unlocked": state.achievements.has(id), "claimed": state.achievement_claims.has(id)}

func mode_achievement_defs() -> Dictionary:
	return {
		"story_growth": {"name": "轻松历练", "desc": "轻松创业模式持续经营 36 个月", "metric": "story_growth", "target": 1, "reward": 6000, "mode": "story"},
		"hard_survivor": {"name": "逆境突围", "desc": "硬核竞争模式经营 60 个月且现金非负", "metric": "hard_survivor", "target": 1, "reward": 15000, "mode": "hard"},
		"balanced_diversified": {"name": "稳健多元经营", "desc": "稳健起步完成 5 个项目、发布 1 款产品并交付 10 笔订单", "metric": "balanced_diversified", "target": 1, "reward": 8000, "mode": "balanced"},
		"technical_innovation": {"name": "技术立身", "desc": "技术驱动策略累计发布 2 款自研产品", "metric": "technical_innovation", "target": 1, "reward": 10000, "mode": "technical"},
		"merchant_network": {"name": "渠道先锋", "desc": "市场先行策略完成 20 笔客户订单", "metric": "merchant_network", "target": 1, "reward": 10000, "mode": "merchant"},
		"capital_leverage": {"name": "资本杠杆", "desc": "资本运作策略完成 2 次借款并全部结清", "metric": "capital_leverage", "target": 1, "reward": 12000, "mode": "capital"},
		"incubator_patents": {"name": "孵化专利矩阵", "desc": "技术孵化策略专利总等级达到 6", "metric": "incubator_patents", "target": 1, "reward": 12000, "mode": "incubator"},
		"franchise_network": {"name": "连锁经营网络", "desc": "连锁经营策略代理销售 500 件且完成 5 次续约", "metric": "franchise_network", "target": 1, "reward": 18000, "mode": "franchise"}
	}

func achievement_defs() -> Dictionary:
	var definitions := Gameplay.achievements().duplicate(true)
	definitions.merge(mode_achievement_defs(), true)
	definitions.merge({
		"quarterly_first": {"name": "季度首秀", "desc": "完成任意 1 个季度经营挑战", "metric": "quarterly_completed", "target": 1, "reward": 5000},
		"quarterly_streak_four": {"name": "四季连胜", "desc": "季度挑战最佳连胜达到 4", "metric": "quarterly_best_streak", "target": 4, "reward": 12000},
		"rival_xinghe": {"name": "超越星河", "desc": "季度比拼击败作为最强对手的星河电子", "metric": "rival_xinghe", "target": 1, "reward": 8000},
		"rival_yuandong": {"name": "决胜远东", "desc": "季度比拼击败作为最强对手的远东电脑", "metric": "rival_yuandong", "target": 1, "reward": 10000},
		"rival_beichen": {"name": "突围北辰", "desc": "季度比拼击败作为最强对手的北辰软件", "metric": "rival_beichen", "target": 1, "reward": 9000},
		"quarterly_counter_first": {"name": "初次反制", "desc": "获得 1 次季度克制奖励", "metric": "quarterly_counter_success", "target": 1, "reward": 5000},
		"quarterly_counter_mastery": {"name": "精准反制", "desc": "累计获得 3 次季度克制奖励且近 12 季克制成功率不低于 60%", "metric": "quarterly_counter_mastery", "target": 1, "reward": 12000},
		"season_champion_first": {"name": "赛季首冠", "desc": "获得 1 次赛季冠军", "metric": "season_championships", "target": 1, "reward": 8000},
		"season_champion_streak": {"name": "卫冕成功", "desc": "赛季最佳连冠达到 2", "metric": "season_best_streak", "target": 2, "reward": 15000},
		"sponsor_legacy_first": {"name": "跨代信任", "desc": "履约 1 次传承伙伴赞助合约", "metric": "sponsor_legacy_fulfilled", "target": 1, "reward": 10000}
	}, true)
	return definitions

func achievement_mode_active(definition: Dictionary) -> bool:
	if not definition.has("mode"):
		return true
	var mode := String(definition.mode)
	return String(state.get("difficulty", "standard")) == mode or String(state.get("strategy", "balanced")) == mode

func achievement_value(metric: String) -> int:
	match metric:
		"projects": return int(state.total_projects)
		"products": return state.products.size() + state.retired_products.size()
		"orders": return int(state.orders_completed)
		"revenue": return int(state.total_revenue)
		"staff": return int(state.staff)
		"properties": return state.properties.size()
		"debt_free": return 1 if state.months >= 12 and state.total_revenue >= 100000 and state.loan.is_empty() else 0
		"competition": return int(state.competition_actions)
		"months": return int(state.months)
		"year": return int(state.year)
		"story_growth": return 1 if String(state.get("difficulty", "")) == "story" and int(state.months) >= 36 else 0
		"hard_survivor": return 1 if String(state.get("difficulty", "")) == "hard" and int(state.months) >= 60 and int(state.cash) >= 0 else 0
		"balanced_diversified": return 1 if String(state.get("strategy", "")) == "balanced" and int(state.total_projects) >= 5 and state.products.size() + state.retired_products.size() >= 1 and int(state.orders_completed) >= 10 else 0
		"technical_innovation": return 1 if String(state.get("strategy", "")) == "technical" and state.products.size() + state.retired_products.size() >= 2 else 0
		"merchant_network": return 1 if String(state.get("strategy", "")) == "merchant" and int(state.orders_completed) >= 20 else 0
		"capital_leverage": return 1 if String(state.get("strategy", "")) == "capital" and route_stat_value("loansBorrowed") >= 2 and route_stat_value("loansRepaid") >= 2 else 0
		"incubator_patents": return 1 if String(state.get("strategy", "")) == "incubator" and total_patent_levels() >= 6 else 0
		"franchise_network": return 1 if String(state.get("strategy", "")) == "franchise" and int(state.agency.get("sold", 0)) >= 500 and total_renewals() >= 5 else 0
		"quarterly_completed": return int(quarterly_statistics().completed)
		"quarterly_best_streak": return int(state.get("quarterly_best_streak", 0))
		"rival_xinghe": return quarterly_rival_wins("xinghe")
		"rival_yuandong": return quarterly_rival_wins("yuandong")
		"rival_beichen": return quarterly_rival_wins("beichen")
		"quarterly_counter_success": return int(quarterly_counter_stats().successes)
		"quarterly_counter_mastery": return 1 if int(quarterly_counter_stats().successes) >= 3 and int(quarterly_counter_stats().successRate) >= 60 else 0
		"season_championships": return int(season_champion_stats().championships)
		"season_best_streak": return int(season_champion_stats().bestStreak)
		"sponsor_legacy_fulfilled": return int(sponsor_career_score().legacyFulfilled)
	return 0

func update_achievements() -> void:
	for id in achievement_defs():
		var definition: Dictionary = achievement_defs()[id]
		if state.achievements.has(id):
			continue
		if achievement_value(definition.metric) >= definition.target:
			state.achievements.append(id)
			log_event("成就达成：%s，可在经营报表中领取奖励。" % definition.name, "成就")

func achievement_list() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id in achievement_defs():
		var definition: Dictionary = achievement_defs()[id]
		if not achievement_mode_active(definition):
			continue
		rows.append({
			"id": id, "name": definition.name, "desc": definition.desc,
			"reward": definition.reward, "complete": achievement_value(definition.metric) >= definition.target,
			"unlocked": state.achievements.has(id), "claimed": state.achievement_claims.has(id),
			"mode": definition.get("mode", "")
		})
	return rows

func achievement_overview() -> Dictionary:
	var rows := achievement_list()
	var unlocked := 0
	var claimed := 0
	var pending_reward := 0
	for row in rows:
		if bool(row.unlocked):
			unlocked += 1
			if not bool(row.claimed):
				pending_reward += int(row.reward)
		if bool(row.claimed):
			claimed += 1
	return {
		"total": rows.size(), "unlocked": unlocked, "claimed": claimed,
		"completionRate": int(round(100.0 * float(unlocked) / maxi(1, rows.size()))) if not rows.is_empty() else 0,
		"pendingReward": pending_reward
	}

func claim_achievement(id: String) -> Dictionary:
	update_achievements()
	if not achievement_defs().has(id):
		return fail("成就不存在。")
	if not state.achievements.has(id):
		return fail("成就尚未达成。")
	if state.achievement_claims.has(id):
		return fail("成就奖励已经领取。")
	var definition: Dictionary = achievement_defs()[id]
	record_cash("成就奖励", definition.reward)
	state.achievement_claims.append(id)
	state.rep = min(100, state.rep + 2)
	log_event("领取成就“%s”：%s、声望 +2。" % [definition.name, money(definition.reward)], "成就")
	return ok("成就奖励已领取。")

func sponsor_career_score() -> Dictionary:
	var fulfilled := 0
	var legacy_signings := 0
	var legacy_fulfilled := 0
	for entry in state.quarterly_competition_history:
		if not bool(entry.get("seasonFinal", false)) or String(entry.get("sponsorId", "")).is_empty():
			continue
		var sponsor_fulfilled := int(entry.get("sponsorReward", 0)) > 0
		if sponsor_fulfilled:
			fulfilled += 1
		if bool(entry.get("sponsorLegacyPartner", false)):
			legacy_signings += 1
			if sponsor_fulfilled:
				legacy_fulfilled += 1
	return {
		"fulfilled": fulfilled, "legacySignings": legacy_signings, "legacyFulfilled": legacy_fulfilled,
		"points": mini(300, fulfilled * 40 + legacy_signings * 20)
	}

func career_score_breakdown() -> Dictionary:
	var product_count: int = state.products.size() + state.retired_products.size()
	var quarter_stats := quarterly_statistics()
	var competition_stats := quarterly_competition_stats()
	var sponsor_score := sponsor_career_score()
	var rows: Array[Dictionary] = [
		{"label": "现金资产", "points": int(max(0, state.cash) / 100000)},
		{"label": "累计营收", "points": int(state.total_revenue / 100000)},
		{"label": "客户订单", "points": int(state.orders_completed) * 2},
		{"label": "产品组合", "points": product_count * 200},
		{"label": "成就奖励", "points": state.achievement_claims.size() * 100},
		{"label": "公司声望", "points": int(state.rep) * 5},
		{"label": "品牌价值", "points": int(state.get("brand", 0)) * 2},
		{"label": "季度完成", "points": int(quarter_stats.completed) * 50},
		{"label": "季度完成率", "points": int(quarter_stats.completionRate)},
		{"label": "最佳连胜", "points": int(quarter_stats.bestStreak) * 100},
		{"label": "比拼胜场", "points": int(competition_stats.wins) * 75},
		{"label": "比拼胜率", "points": int(competition_stats.winRate)},
		{"label": "赞助合作", "points": int(sponsor_score.points)},
		{"label": "坏账扣减", "points": -int(state.bad_debt / 50000)}
	]
	var raw_total := 0
	for row in rows:
		raw_total += int(row.points)
	var multiplier := float(difficulty_info().score_factor)
	return {
		"rows": rows, "rawTotal": raw_total, "multiplier": multiplier,
		"difficulty": difficulty_info().name,
		"total": max(0, int(round(float(raw_total) * multiplier)))
	}

func career_score() -> int:
	return int(career_score_breakdown().total)

func career_summary() -> Dictionary:
	var score := career_score()
	var rating := "C"
	var title := "创业实践者"
	var description := "公司已经建立经营基础，仍有较大的成长空间。"
	if score >= 2000:
		rating = "S"
		title = "中关村行业领军者"
		description = "公司跨越多个技术周期，形成了持续经营与创新能力。"
	elif score >= 1200:
		rating = "A"
		title = "优秀科技企业经营者"
		description = "公司拥有稳定业务、团队与良好的市场认可。"
	elif score >= 600:
		rating = "B"
		title = "稳健经营者"
		description = "公司已经建立可持续的业务与资产基础。"
	return {"score": score, "rating": rating, "title": title, "description": description}

func empty_career_archive() -> Dictionary:
	return {
		"version": 1, "careers": [], "bestByMode": {}, "lifetimeFame": 0,
		"bestQuarterlyStreak": 0, "bestCompetitionWinRate": 0, "bestCompetitionRounds": 0,
		"bestCounterSuccessRate": 0, "bestCounterAttempts": 0, "bestCounterSuccesses": 0,
		"bestSeasonChampionships": 0, "bestSeasonStreak": 0,
		"bestSponsorFulfilled": {"techfund": 0, "media": 0}
	}

func career_mode_key() -> String:
	return "%s:%s" % [String(state.get("difficulty", "standard")), String(state.get("strategy", "balanced"))]

func load_career_archive() -> Dictionary:
	if not FileAccess.file_exists(career_archive_file):
		return empty_career_archive()
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(career_archive_file)) != OK:
		var invalid := empty_career_archive()
		invalid["loadError"] = "生涯档案格式无效。"
		return invalid
	var parsed = parser.data
	if typeof(parsed) != TYPE_DICTIONARY or typeof(parsed.get("careers", [])) != TYPE_ARRAY or typeof(parsed.get("bestByMode", {})) != TYPE_DICTIONARY:
		var invalid := empty_career_archive()
		invalid["loadError"] = "生涯档案格式无效。"
		return invalid
	var lifetime_fame := int(parsed.get("lifetimeFame", 0))
	if not parsed.has("lifetimeFame"):
		for entry in parsed.careers:
			lifetime_fame += int(entry.get("score", 0))
	var best_sponsor_fulfilled := {"techfund": 0, "media": 0}
	var parsed_sponsors = parsed.get("bestSponsorFulfilled", {})
	if typeof(parsed_sponsors) == TYPE_DICTIONARY:
		for id in best_sponsor_fulfilled:
			best_sponsor_fulfilled[id] = maxi(0, int(parsed_sponsors.get(id, 0)))
	return {
		"version": 1, "careers": parsed.careers, "bestByMode": parsed.bestByMode, "lifetimeFame": lifetime_fame,
		"bestQuarterlyStreak": int(parsed.get("bestQuarterlyStreak", 0)),
		"bestCompetitionWinRate": int(parsed.get("bestCompetitionWinRate", 0)), "bestCompetitionRounds": int(parsed.get("bestCompetitionRounds", 0)),
		"bestCounterSuccessRate": int(parsed.get("bestCounterSuccessRate", 0)),
		"bestCounterAttempts": int(parsed.get("bestCounterAttempts", 0)), "bestCounterSuccesses": int(parsed.get("bestCounterSuccesses", 0)),
		"bestSeasonChampionships": int(parsed.get("bestSeasonChampionships", 0)), "bestSeasonStreak": int(parsed.get("bestSeasonStreak", 0)),
		"bestSponsorFulfilled": best_sponsor_fulfilled
	}

func career_profile() -> Dictionary:
	var archive := load_career_archive()
	var fame := int(archive.get("lifetimeFame", 0))
	var levels: Array[Dictionary] = Content.legacy_levels()
	var level := 0
	for index in range(levels.size()):
		if fame >= int(levels[index].threshold):
			level = index
	var profile: Dictionary = levels[level].duplicate(true)
	profile["fame"] = fame
	profile["nextThreshold"] = -1
	profile["nextName"] = "已达最高等级"
	profile["remaining"] = 0
	profile["loadError"] = archive.get("loadError", "")
	if level + 1 < levels.size():
		profile.nextThreshold = int(levels[level + 1].threshold)
		profile.nextName = String(levels[level + 1].name)
		profile.remaining = maxi(0, int(profile.nextThreshold) - fame)
	profile["quarterlyStreak"] = int(archive.get("bestQuarterlyStreak", 0))
	profile["quarterlyCashBonus"] = mini(30000, int(int(profile.quarterlyStreak) / 4) * 10000)
	if int(profile.quarterlyCashBonus) > 0:
		profile.bonusDesc = String(profile.bonusDesc) + "；季度最佳连胜 %d，启动资金 +%s" % [profile.quarterlyStreak, money(profile.quarterlyCashBonus)]
	profile["competitionWinRate"] = int(archive.get("bestCompetitionWinRate", 0))
	profile["competitionRounds"] = int(archive.get("bestCompetitionRounds", 0))
	profile["competitionBrandBonus"] = 0
	if int(profile.competitionRounds) >= 4:
		profile.competitionBrandBonus = 10 if int(profile.competitionWinRate) >= 100 else 5 if int(profile.competitionWinRate) >= 75 else 0
	if int(profile.competitionBrandBonus) > 0:
		profile.bonusDesc = String(profile.bonusDesc) + "；季度比拼胜率 %d%%，初始品牌 +%d" % [profile.competitionWinRate, profile.competitionBrandBonus]
	profile["counterSuccessRate"] = int(archive.get("bestCounterSuccessRate", 0))
	profile["counterAttempts"] = int(archive.get("bestCounterAttempts", 0))
	profile["counterSuccesses"] = int(archive.get("bestCounterSuccesses", 0))
	profile["counterDiscount"] = 0
	if int(profile.counterAttempts) >= 4 and int(profile.counterSuccesses) >= 3:
		profile.counterDiscount = 20 if int(profile.counterSuccessRate) >= 80 else 10 if int(profile.counterSuccessRate) >= 60 else 0
	if int(profile.counterDiscount) > 0:
		profile.bonusDesc = String(profile.bonusDesc) + "；克制成功率 %d%%，克制成本 -%d%%" % [profile.counterSuccessRate, profile.counterDiscount]
	profile["seasonChampionships"] = int(archive.get("bestSeasonChampionships", 0))
	profile["seasonStreak"] = int(archive.get("bestSeasonStreak", 0))
	profile["championCashBonus"] = 20000 if int(profile.seasonStreak) >= 2 else 10000 if int(profile.seasonChampionships) >= 1 else 0
	if int(profile.championCashBonus) > 0:
		profile.bonusDesc = String(profile.bonusDesc) + "；赛季冠军 %d，最佳连冠 %d，启动资金 +%s" % [profile.seasonChampionships, profile.seasonStreak, money(profile.championCashBonus)]
	profile["sponsorFulfilled"] = archive.get("bestSponsorFulfilled", {"techfund": 0, "media": 0}).duplicate(true)
	var sponsor_partner_names: Array[String] = []
	for id in ["techfund", "media"]:
		if int(profile.sponsorFulfilled.get(id, 0)) >= 2:
			sponsor_partner_names.append("技术基金" if id == "techfund" else "媒体合约")
	profile["sponsorPartners"] = sponsor_partner_names
	if not sponsor_partner_names.is_empty():
		profile.bonusDesc = String(profile.bonusDesc) + "；赞助传承：%s，签约 +¥3,000、品牌 +2" % "、".join(sponsor_partner_names)
	return profile

func legacy_info() -> Dictionary:
	var levels: Array[Dictionary] = Content.legacy_levels()
	var info: Dictionary = levels[clampi(int(state.get("legacy_level", 0)), 0, levels.size() - 1)].duplicate(true)
	if int(state.get("legacy_quarterly_bonus", 0)) > 0:
		info.bonusDesc = String(info.bonusDesc) + "；季度最佳连胜 %d，启动资金 +%s" % [state.get("legacy_quarterly_streak", 0), money(state.get("legacy_quarterly_bonus", 0))]
	if int(state.get("legacy_competition_bonus", 0)) > 0:
		info.bonusDesc = String(info.bonusDesc) + "；季度比拼胜率 %d%%，初始品牌 +%d" % [state.get("legacy_competition_rate", 0), state.get("legacy_competition_bonus", 0)]
	if int(state.get("legacy_counter_discount", 0)) > 0:
		info.bonusDesc = String(info.bonusDesc) + "；克制成功率 %d%%，克制成本 -%d%%" % [state.get("legacy_counter_rate", 0), state.get("legacy_counter_discount", 0)]
	if int(state.get("legacy_champion_cash", 0)) > 0:
		info.bonusDesc = String(info.bonusDesc) + "；赛季冠军 %d，最佳连冠 %d，启动资金 +%s" % [state.get("legacy_championships", 0), state.get("legacy_champion_streak", 0), money(state.get("legacy_champion_cash", 0))]
	var sponsor_partner_names: Array[String] = []
	for id in ["techfund", "media"]:
		if int(state.get("legacy_sponsor_fulfilled", {}).get(id, 0)) >= 2:
			sponsor_partner_names.append("技术基金" if id == "techfund" else "媒体合约")
	if not sponsor_partner_names.is_empty():
		info.bonusDesc = String(info.bonusDesc) + "；赞助传承：%s，签约 +¥3,000、品牌 +2" % "、".join(sponsor_partner_names)
	return info

func career_archive_view() -> Dictionary:
	var archive := load_career_archive()
	var current_best: Dictionary = archive.bestByMode.get(career_mode_key(), {})
	var overall_best := 0
	for entry in archive.bestByMode.values():
		overall_best = maxi(overall_best, int(entry.get("score", 0)))
	return {
		"count": archive.careers.size(), "currentBest": current_best,
		"overallBest": overall_best, "recent": archive.careers.slice(0, 3),
		"loadError": archive.get("loadError", ""), "profile": career_profile()
	}

func record_career_archive(reason: String) -> Dictionary:
	if bool(state.get("career_recorded", false)):
		return ok("本局已经写入生涯档案。")
	var archive := load_career_archive()
	if archive.has("loadError"):
		return fail(String(archive.loadError))
	var summary := career_summary()
	var quarter_stats := quarterly_statistics()
	var competition_stats := quarterly_competition_stats()
	var counter_stats := quarterly_counter_stats()
	var season_stats := season_champion_stats()
	var sponsor_fulfilled := {"techfund": 0, "media": 0}
	for id in sponsor_fulfilled:
		sponsor_fulfilled[id] = int(season_sponsor_loyalty(id).fulfilled)
	var entry := {
		"endedUtc": Time.get_datetime_string_from_system(true), "reason": reason,
		"company": String(state.company), "ceo": String(state.ceo),
		"difficulty": String(state.get("difficulty", "standard")), "difficultyName": difficulty_info().name,
		"strategy": String(state.get("strategy", "balanced")), "strategyName": strategy_info().name,
		"months": int(state.months), "cash": int(state.cash), "revenue": int(state.total_revenue),
		"orders": int(state.orders_completed), "score": int(summary.score),
		"quarterlyCompleted": int(quarter_stats.completed), "quarterlyCompletionRate": int(quarter_stats.completionRate),
		"quarterlyBestStreak": int(quarter_stats.bestStreak),
		"competitionRounds": int(competition_stats.total), "competitionWins": int(competition_stats.wins), "competitionWinRate": int(competition_stats.winRate),
		"counterAttempts": int(counter_stats.attempts), "counterSuccesses": int(counter_stats.successes),
		"counterSuccessRate": int(counter_stats.successRate), "counterNetReward": int(counter_stats.netReward),
		"seasonFinals": int(season_stats.finals), "seasonChampionships": int(season_stats.championships),
		"seasonWinRate": int(season_stats.winRate), "seasonBestStreak": int(season_stats.bestStreak),
		"seasonRewards": int(season_stats.totalRewards), "sponsorFulfilled": sponsor_fulfilled.duplicate(true),
		"rating": String(summary.rating), "title": String(summary.title)
	}
	archive.lifetimeFame = int(archive.get("lifetimeFame", 0)) + int(entry.score)
	archive.bestQuarterlyStreak = maxi(int(archive.get("bestQuarterlyStreak", 0)), int(quarter_stats.bestStreak))
	if int(competition_stats.total) >= 4 and int(competition_stats.winRate) > int(archive.get("bestCompetitionWinRate", 0)):
		archive.bestCompetitionWinRate = int(competition_stats.winRate)
		archive.bestCompetitionRounds = int(competition_stats.total)
	var counter_rate := int(counter_stats.successRate)
	var counter_successes := int(counter_stats.successes)
	var best_counter_rate := int(archive.get("bestCounterSuccessRate", 0))
	var best_counter_successes := int(archive.get("bestCounterSuccesses", 0))
	if int(counter_stats.attempts) >= 4 and (counter_rate > best_counter_rate or (counter_rate == best_counter_rate and counter_successes > best_counter_successes)):
		archive.bestCounterSuccessRate = counter_rate
		archive.bestCounterAttempts = int(counter_stats.attempts)
		archive.bestCounterSuccesses = counter_successes
	archive.bestSeasonChampionships = maxi(int(archive.get("bestSeasonChampionships", 0)), int(season_stats.championships))
	archive.bestSeasonStreak = maxi(int(archive.get("bestSeasonStreak", 0)), int(season_stats.bestStreak))
	for id in sponsor_fulfilled:
		archive.bestSponsorFulfilled[id] = maxi(int(archive.bestSponsorFulfilled.get(id, 0)), int(sponsor_fulfilled[id]))
	archive.careers.push_front(entry)
	if archive.careers.size() > 12:
		archive.careers.resize(12)
	var key := career_mode_key()
	var previous: Dictionary = archive.bestByMode.get(key, {})
	if previous.is_empty() or int(entry.score) > int(previous.get("score", 0)):
		archive.bestByMode[key] = entry.duplicate(true)
	var file := FileAccess.open(career_archive_file, FileAccess.WRITE)
	if file == null:
		return fail("无法写入生涯档案文件。")
	file.store_string(JSON.stringify(archive, "\t"))
	file.close()
	state.career_recorded = true
	log_event("生涯档案已记录：%d 分（%s）。" % [entry.score, entry.rating], "生涯档案")
	return ok("生涯档案已保存。")

func retire_career() -> Dictionary:
	if state.game_over:
		return fail("本局已经结束，无法再次收官。")
	if state.months < 12:
		return fail("至少经营满 12 个月才能进行生涯收官。")
	state.career_result = career_summary()
	state.career_ended = true
	state.game_over = true
	var archived := record_career_archive("active")
	log_event("主动生涯收官：%s，评分 %d（%s）。" % [state.career_result.title, state.career_result.score, state.career_result.rating], "生涯")
	if not archived.ok:
		return ok("生涯总结已生成，但档案保存失败：" + String(archived.message))
	return ok("生涯总结与生涯档案已生成。")

func era_info() -> Dictionary:
	return Content.era_for_year(int(state.year))

func era_index() -> int:
	var index := 0
	var eras: Array[Dictionary] = Content.eras()
	for era_position in range(eras.size()):
		if int(state.year) >= int(eras[era_position].from):
			index = era_position
	return index

func goal_progress_text() -> String:
	if state.annual_goal.is_empty():
		return "本年度尚未选择目标"
	var goal: Dictionary = state.annual_goal
	var definition: Dictionary = Content.goal_defs()[goal.id]
	return "%s · %d/%d%s%s" % [definition.name, int(goal.progress), definition.target, definition.unit, " · 已完成" if goal.completed else ""]

func choose_annual_goal(id: String) -> Dictionary:
	if not Content.goal_defs().has(id):
		return fail("年度目标不存在。")
	if not state.annual_goal.is_empty():
		return fail("本年度已经选择过目标，请等待下一年。")
	var definition: Dictionary = Content.goal_defs()[id]
	state.annual_goal = {
		"id": id, "year": state.year, "progress": 0, "completed": false,
		"baseline_revenue": state.total_revenue,
		"baseline_orders": state.orders_completed,
		"baseline_products": state.products.size()
	}
	log_event("设定年度目标：%s。" % definition.desc, "年度目标")
	return ok("年度目标已设定，达成后会自动发放奖励。")

func update_annual_goal() -> void:
	if state.annual_goal.is_empty() or state.annual_goal.completed:
		return
	var goal: Dictionary = state.annual_goal
	var definition: Dictionary = Content.goal_defs()[goal.id]
	var progress := 0.0
	match goal.id:
		"revenue": progress = float(state.total_revenue) - float(goal.baseline_revenue)
		"orders": progress = float(state.orders_completed) - float(goal.baseline_orders)
		"products": progress = float(state.products.size()) - float(goal.baseline_products)
	goal.progress = max(0, progress)
	if goal.progress < definition.target:
		return
	goal.completed = true
	record_cash("年度目标奖励", definition.reward)
	state.rep = min(100, state.rep + 4)
	log_event("年度目标达成：%s，奖励 %s、声望 +4。" % [definition.name, money(definition.reward)], "年度目标")

func close_year(closed_year: int) -> void:
	var goal_name := "未设定年度目标"
	var completed := false
	if not state.annual_goal.is_empty():
		update_annual_goal()
		var goal: Dictionary = state.annual_goal
		var definition: Dictionary = Content.goal_defs()[goal.id]
		goal_name = definition.name
		completed = goal.completed
		if not completed:
			state.rep = max(0, state.rep - 1)
			log_event("年度目标未达成，声望 -1；下一年可重新选择。", "年度目标")
	state.annual_reports.push_front({
		"year": closed_year, "goal": goal_name, "completed": completed,
		"revenue": state.total_revenue - state.year_start_revenue,
		"projects": state.total_projects - state.year_start_projects,
		"cash": state.cash, "rep": state.rep
	})
	if state.annual_reports.size() > 43:
		state.annual_reports.resize(43)
	state.annual_goal = {}
	state.year_start_revenue = state.total_revenue
	state.year_start_projects = state.total_projects

func check_scheduled_event() -> void:
	for id in Content.events():
		if state.seen_events.has(id):
			continue
		var event: Dictionary = Content.events()[id]
		if event.year == state.year and event.month == state.month:
			state.pending_event = event.duplicate(true)
			state.pending_event["id"] = id
			state.pending_event["kind"] = "era"
			log_event("时代事件：%s，请作出经营选择。" % event.title, "时代事件")
			return

func business_event_countdown() -> int:
	return maxi(0, int(state.next_business_event_month) - int(state.months))

func business_event_weights() -> Dictionary:
	if int(state.business_event_seq) == 0 and state.business_event_history.is_empty():
		return {"supplier_shortage": 1.0}
	var has_hardware := false
	var has_low_quality := false
	var recall_count := 0
	var total_sold := 0
	for product in state.products:
		has_hardware = has_hardware or String(product.get("type", "")) == "hardware"
		has_low_quality = has_low_quality or int(product.get("quality", 100)) < 70
		total_sold += int(product.get("sold", 0))
		if bool(product.get("recall_required", false)):
			recall_count += 1
	var customer_count: int = state.customer_relations.size()
	var has_supply_contract: bool = not state.supply_contract.is_empty() and int(state.supply_contract.get("months", 0)) > 0
	var weights := {}
	for event in Content.business_events():
		var weight := 1.0
		match String(event.id):
			"supplier_shortage":
				weight += 2.0 if has_hardware else 0.0
				weight += 1.0 if has_supply_contract else 0.0
			"enterprise_bulk":
				weight += 2.0 if customer_count > 0 else 0.0
				weight += 1.0 if not state.products.is_empty() or bool(state.agency.get("signed", false)) else 0.0
			"engineer_retention":
				weight += 1.5 if int(state.staff) >= 3 else 0.0
				weight += 2.0 if not state.research.is_empty() else 0.0
			"customer_data":
				weight = 0.0 if customer_count == 0 and total_sold == 0 else 1.0 + minf(2.0, float(customer_count) * 0.25) + (1.0 if total_sold > 0 else 0.0)
			"quality_crisis":
				weight = 0.0 if state.products.is_empty() else 1.0 + float(recall_count) * 4.0 + (2.0 if has_low_quality else 0.0) + (1.0 if total_sold > 0 else 0.0)
		if weight > 0.0:
			weights[event.id] = weight
	if not state.business_event_history.is_empty():
		var last_id := String(state.business_event_history[0].get("id", ""))
		if weights.has(last_id):
			weights[last_id] = maxf(0.1, float(weights[last_id]) * 0.35)
	return weights

func next_business_event_hint() -> String:
	var weights := business_event_weights()
	var best_title := "暂无适用事件"
	var highest := 0.0
	for event in Content.business_events():
		var weight := float(weights.get(event.id, 0.0))
		if weight > highest:
			highest = weight
			best_title = String(event.title)
	return best_title

func business_event_year(entry: Dictionary) -> int:
	return int(entry.get("year", String(entry.get("date", "")).left(4).to_int()))

func business_event_annual_stats() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var by_year := {}
	for entry in state.business_event_history:
		var year := business_event_year(entry)
		if not by_year.has(year):
			by_year[year] = {"year": year, "events": 0, "recalls": 0, "qualityCrises": 0, "dataIncidents": 0}
			rows.append(by_year[year])
		var row: Dictionary = by_year[year]
		row.events = int(row.events) + 1
		row.recalls = int(row.recalls) + int(entry.get("recalls", 0))
		if String(entry.get("id", "")) == "quality_crisis":
			row.qualityCrises = int(row.qualityCrises) + 1
		if String(entry.get("id", "")) == "customer_data":
			row.dataIncidents = int(row.dataIncidents) + 1
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.year) > int(b.year))
	return rows

func business_event_review() -> Dictionary:
	var title_counts := {}
	var year_events := 0
	var year_recalls := 0
	var total_recalls := 0
	for entry in state.business_event_history:
		var title := String(entry.get("title", "未命名事件"))
		title_counts[title] = int(title_counts.get(title, 0)) + 1
		var recalls := int(entry.get("recalls", 0))
		total_recalls += recalls
		if business_event_year(entry) == int(state.year):
			year_events += 1
			year_recalls += recalls
	var most_common := "暂无"
	var most_common_count := 0
	for title in title_counts:
		if int(title_counts[title]) > most_common_count:
			most_common = String(title)
			most_common_count = int(title_counts[title])
	return {
		"total": state.business_event_history.size(), "year": int(state.year),
		"yearEvents": year_events, "yearRecalls": year_recalls, "totalRecalls": total_recalls,
		"mostCommon": most_common, "mostCommonCount": most_common_count,
		"recent": state.business_event_history.slice(0, 6)
	}

func select_business_event() -> Dictionary:
	var weights := business_event_weights()
	var total := 0.0
	for weight in weights.values():
		total += float(weight)
	if total <= 0.0:
		return {}
	var picker := RandomNumberGenerator.new()
	picker.seed = 1984 + int(state.business_event_seq) * 7919 + int(state.months) * 31
	var roll := picker.randf() * total
	var cursor := 0.0
	var fallback: Dictionary = {}
	for event in Content.business_events():
		if not weights.has(event.id):
			continue
		fallback = event
		cursor += float(weights[event.id])
		if roll <= cursor:
			return event.duplicate(true)
	return fallback.duplicate(true)

func check_business_event() -> void:
	if not state.pending_event.is_empty() or int(state.months) < int(state.next_business_event_month):
		return
	var sequence := int(state.business_event_seq)
	var weights := business_event_weights()
	var event := select_business_event()
	if event.is_empty():
		state.next_business_event_month = int(state.months) + 12
		return
	event["kind"] = "business"
	event["sequence"] = sequence
	event["weight"] = float(weights.get(event.id, 0.0))
	state.pending_event = event
	state.business_event_seq = sequence + 1
	state.next_business_event_month = int(state.months) + 12
	log_event("商业事件：%s，请作出经营选择。" % event.title, "商业事件")

func resolve_event(choice_id: String) -> Dictionary:
	if state.pending_event.is_empty():
		return fail("当前没有待处理的经营事件。")
	var event: Dictionary = state.pending_event
	var kind := String(event.get("kind", "era"))
	var kind_label := "商业事件" if kind == "business" else "时代事件"
	for choice in event.choices:
		if choice.id != choice_id:
			continue
		var effects: Dictionary = choice.effects
		var cash_effect := int(effects.get("cash", 0))
		var recall_ids: Array[String] = []
		var recall_cost := 0
		if bool(effects.get("recall_all", false)):
			for product in state.products:
				if bool(product.get("recall_required", false)):
					recall_ids.append(String(product.id))
					recall_cost += int(quality_control_info(product).recall_cost)
		if state.cash + cash_effect - recall_cost < 0:
			return fail("现金不足，需要 %s（含事件与召回费用）。" % money(-cash_effect + recall_cost))
		for id in recall_ids:
			var recall_result := recall_product(id)
			if not recall_result.ok:
				return fail(String(recall_result.message))
		if cash_effect != 0:
			record_cash(kind_label, cash_effect)
		state.awareness = clampi(int(state.awareness) + int(effects.get("awareness", 0)), 0, 100)
		state.rep = clampi(int(state.rep) + int(effects.get("rep", 0)), 0, 100)
		state.morale = clampi(int(state.morale) + int(effects.get("morale", 0)), 0, 100)
		state.ability = clampi(int(state.ability) + int(effects.get("ability", 0)), 0, 100)
		state.staff = clampi(int(state.staff) + int(effects.get("staff", 0)), 1, office_capacity())
		if effects.has("brand"):
			change_brand(int(effects.brand))
		if effects.has("customer_trust"):
			for customer in state.customer_relations:
				change_customer_trust(String(customer), int(effects.customer_trust))
		if effects.has("product_quality"):
			for product in state.products:
				product.quality = clampi(int(product.quality) + int(effects.product_quality), 0, 100)
		if effects.has("supply_contract"):
			state.supply_contract = effects.supply_contract.duplicate(true)
			log_event("商业事件形成%s应急合同：%d 个月供应系数 ×%.2f。" % [supply_defs()[state.supply_contract.type].name, int(state.supply_contract.months), float(state.supply_contract.factor)], "供应")
		if effects.has("factor"):
			state.market_modifier = {"months": int(effects.get("months", 1)), "factor": float(effects.factor), "label": event.title}
		if kind == "business":
			state.business_event_history.push_front({
				"date": date_label(), "year": int(state.year), "month": int(state.month),
				"id": event.id, "title": event.title,
				"choice": choice.id, "choice_name": choice.name, "recalls": recall_ids.size()
			})
			if state.business_event_history.size() > 24:
				state.business_event_history.resize(24)
		else:
			state.seen_events.append(event.id)
		state.pending_event = {}
		log_event("%s：选择“%s”。" % [event.title, choice.name], kind_label)
		var message := kind_label + "已处理，经营影响已经生效。"
		if not recall_ids.is_empty():
			message += " 完成 %d 款产品召回。" % recall_ids.size()
		return ok(message)
	return fail("事件方案不存在。")

func migrate_state() -> void:
	var import_rival_history := not state.has("quarterly_rival_history")
	var defaults := {
		"difficulty": "standard", "strategy": "balanced", "automation_preset": "manual",
		"legacy_level": 0, "legacy_fame": 0, "legacy_quarterly_streak": 0, "legacy_quarterly_bonus": 0, "legacy_competition_rate": 0, "legacy_competition_bonus": 0, "legacy_counter_rate": 0, "legacy_counter_discount": 0, "legacy_championships": 0, "legacy_champion_streak": 0, "legacy_champion_cash": 0, "legacy_sponsor_fulfilled": {"techfund": 0, "media": 0},
		"brand": 0, "customer_relations": {}, "departments": {}, "department_budgets": {"engineering": 0, "production": 0, "sales": 0, "maintenance": 0}, "department_budget_preset": "custom",
		"patents": {}, "specialty": "balanced", "specialty_year": 0, "supply_contract": {}, "metrics_history": [], "operating_history": [],
		"budget_performance_history": [],
		"current_budget_stats": {"researchGain": 0, "budgetResearchGain": 0, "productionUnits": 0, "productionSavings": 0, "orderRevenue": 0, "audits": 0, "qualityIncidents": 0},
		"auto_run_stats": {"months": 0, "cashDelta": 0, "revenue": 0, "orders": 0},
		"last_automation": {},
		"last_maintenance": {},
		"automation_log": [],
		"orders_completed": 0, "total_quality_audits": 0, "quarterly_active": {}, "quarterly_options": [], "quarterly_history": [], "quarterly_streak": 0, "quarterly_best_streak": 0,
		"quarterly_recommendation_stats": {"shown": 0, "adopted": 0, "adoptedCompleted": 0}, "quarterly_recommendation_outcomes": {}, "quarterly_competition_history": [], "quarterly_rival_history": {}, "quarterly_counter": {}, "season_preparation": {}, "season_reward_choice": {}, "season_sponsor": {}, "season_sponsor_negotiation": {}, "annual_goal": {}, "annual_reports": [],
		"year_start_revenue": state.total_revenue, "year_start_projects": state.total_projects,
		"pending_event": {}, "seen_events": [],
		"business_event_seq": 0, "next_business_event_month": 6, "business_event_history": [],
		"market_modifier": {"months": 0, "factor": 1.0, "label": ""},
		"retired_products": [], "rivals": Gameplay.rivals(),
		"npc_pressure": {"months": 0, "factor": 1.0, "source": ""},
		"office_id": "startup", "properties": [], "property_seq": 1,
		"settings": {"auto_save": true, "show_tips": true, "sound_enabled": true, "sound_volume": 0.7, "music_enabled": true, "music_volume": 0.35, "cash_warnings": true, "order_warnings": true, "auto_advance": false, "auto_interval": 3.0, "auto_fulfill": false, "auto_maintenance": false},
		"loan": {}, "route_stats": {"loansBorrowed": 0, "loansRepaid": 0}, "distress_months": 0,
		"receivables": [], "bad_debt": 0,
		"achievements": [], "achievement_claims": [], "competition_actions": 0,
		"career_ended": false, "career_result": {}, "career_recorded": false
	}
	for key in defaults:
		if not state.has(key):
			state[key] = defaults[key]
	if import_rival_history:
		for entry in state.quarterly_competition_history:
			var id := String(entry.get("rivalId", ""))
			if id.is_empty():
				continue
			var history: Array = state.quarterly_rival_history.get(id, [])
			history.append({
				"quarter": int(entry.get("quarter", 0)), "playerScore": int(entry.get("playerScore", 0)),
				"rivalScore": int(entry.get("rivalScore", 0)), "won": bool(entry.get("won", false)),
				"appliedAdjustment": int(entry.get("strengthAdjustment", 0)), "nextAdjustment": 0
			})
			state.quarterly_rival_history[id] = history
	var setting_defaults := {"auto_save": true, "show_tips": true, "sound_enabled": true, "sound_volume": 0.7, "music_enabled": true, "music_volume": 0.35, "cash_warnings": true, "order_warnings": true, "auto_advance": false, "auto_interval": 3.0, "auto_fulfill": false, "auto_maintenance": false}
	for key in setting_defaults:
		if not state.settings.has(key):
			state.settings[key] = setting_defaults[key]
	for role in ["engineering", "production", "sales", "maintenance"]:
		var amount := int(state.department_budgets.get(role, 0))
		state.department_budgets[role] = amount if amount in [0, 3000, 6000, 9000, 12000] else 0
	for key in ["researchGain", "budgetResearchGain", "productionUnits", "productionSavings", "orderRevenue", "audits", "qualityIncidents"]:
		if not state.current_budget_stats.has(key):
			state.current_budget_stats[key] = 0
	state.office = office_info().name
	for product in state.products + state.retired_products:
		if not product.has("age_months"): product["age_months"] = 0
		if not product.has("generation"): product["generation"] = 1
		if not product.has("status"): product["status"] = "active"
		if not product.has("update_cooldown"): product["update_cooldown"] = 0
		if not product.has("base_price"): product["base_price"] = int(product.get("price", 0))
		if not product.has("promo_months"): product["promo_months"] = 0
		if not product.has("promo_cooldown"): product["promo_cooldown"] = 0
		if not product.has("recall_required"): product["recall_required"] = false
		if not product.has("audit_cooldown"): product["audit_cooldown"] = 0
	for order in state.orders:
		if not order.has("unit_price"): order["unit_price"] = int(int(order.get("total", 0)) / maxi(1, int(order.get("qty", 1))))
		if not order.has("negotiation_used"): order["negotiation_used"] = false
		if not order.has("negotiated"): order["negotiated"] = ""
		if not order.has("bulk"): order["bulk"] = false
		if not order.has("renewal"): order["renewal"] = false
	for receivable in state.receivables:
		if not receivable.has("collection_attempted"): receivable["collection_attempted"] = false
		if not receivable.has("collection_strategy"): receivable["collection_strategy"] = "standard" if bool(receivable.collection_attempted) else ""
		if not receivable.has("collectionTrustDelta"): receivable["collectionTrustDelta"] = 0
		if not receivable.has("recoveredAmount"): receivable["recoveredAmount"] = 0
		if not receivable.has("recoveryCost"): receivable["recoveryCost"] = 0
	var role_total := 0
	for role in ["engineering", "production", "sales", "unassigned"]:
		role_total += int(state.departments.get(role, 0))
	if state.departments.is_empty() or role_total != int(state.staff):
		state.departments = {"engineering": int(state.staff), "production": 0, "sales": 0, "unassigned": 0}
	if state.metrics_history.is_empty():
		record_metrics_snapshot()
	if state.operating_history.is_empty():
		record_operating_snapshot()
	if state.quarterly_active.is_empty():
		start_quarterly_challenge()
	else:
		if not state.quarterly_active.has("selectionLocked"):
			state.quarterly_active["selectionLocked"] = false
		if state.quarterly_options.is_empty():
			var ids := ["delivery", "research", "cash", "quality"]
			var start_index := int(int(state.quarterly_active.get("startMonth", state.months)) / 3) % ids.size()
			for offset in range(3):
				state.quarterly_options.append(ids[(start_index + offset) % ids.size()])

func advance_month() -> Dictionary:
	if state.game_over:
		return fail("本局已结束，请读取存档或重新开始。")
	if not state.pending_event.is_empty():
		return fail("请先处理时代事件，再推进月份。")
	var previous_era_name: String = era_info().name
	var summary: Array[String] = []
	if not state.project.is_empty():
		state.project.months_left -= 1
		if state.project.months_left <= 0:
			var definition: Dictionary = project_defs()[state.project.id]
			record_cash("项目回款", state.project.reward)
			state.total_revenue += state.project.reward
			state.total_projects += 1
			state.ability = min(100, state.ability + state.project.ability)
			state.rep = min(100, state.rep + 2)
			summary.append("项目回款 " + money(state.project.reward))
			log_event("《%s》按期交付，团队能力 +%d。" % [state.project.name, definition.ability], "项目")
			state.project = {}
			update_annual_goal()
	if not state.research.is_empty():
		var gain := 12 + int(state.ability / 12) + int(state.morale / 35) + int(department_effects().research_bonus) + int(strategy_info().research_bonus) + (4 if state.specialty == "agile" else 0)
		var previous_progress := int(state.research.progress)
		state.research.progress = min(100, state.research.progress + gain)
		var actual_gain := int(state.research.progress) - previous_progress
		change_budget_stat("researchGain", actual_gain)
		change_budget_stat("budgetResearchGain", mini(actual_gain, department_budget_level("engineering") * 2))
		summary.append("研发进度 %d%%" % state.research.progress)
		if state.research.progress >= 100:
			log_event("《%s》已具备发布条件。" % state.research.name, "研发")
	for product in state.products:
		product.age_months = int(product.get("age_months", 0)) + 1
		product.update_cooldown = max(0, int(product.get("update_cooldown", 0)) - 1)
	generate_orders(summary)
	settle_product_promotions(summary)
	settle_supply_contract(summary)
	settle_quality_control(summary)
	advance_rivals(summary)
	if state.market_modifier.months > 0:
		state.market_modifier.months -= 1
		if state.market_modifier.months <= 0:
			state.market_modifier = {"months": 0, "factor": 1.0, "label": ""}
	settle_properties(summary)
	settle_receivables(summary)
	settle_loan(summary)
	settle_department_budgets(summary)
	record_cash("办公租赁", -office_rent())
	record_cash("团队工资", -payroll())
	state.morale = max(0, state.morale - 1)
	for order in state.orders:
		if order.status == "open":
			order.months_left -= 1
			if order.months_left < 0:
				order.status = "overdue"
				var relation := customer_info(String(order.customer))
				relation.overdue = int(relation.overdue) + 1
				change_customer_trust(String(order.customer), -10)
				state.rep = max(0, state.rep - 2)
				if order.source == "own":
					change_brand(-2)
					log_event("%s 自研订单逾期，声望 -2、品牌 -2、客户信任 -10。" % order.customer, "风险")
				else:
					log_event("%s 订单逾期，声望 -2、客户信任 -10。" % order.customer, "风险")
	advance_customer_relations()
	state.last_net = net_this_month()
	state.months += 1
	state.month += 1
	if state.month > 12:
		close_year(state.year)
		state.month = 1
		state.year += 1
		state.awareness = max(0, state.awareness - 2)
		summary.append("年度总结已生成")
		if era_info().name != previous_era_name:
			log_event("进入“%s”阶段：%s" % [era_info().name, era_info().desc], "时代")
	if int(state.months) % 3 == 0:
		close_quarterly_challenge(summary)
	check_scheduled_event()
	check_business_event()
	if state.cash < 0:
		state.distress_months += 1
		summary.append("现金危机 %d/3 个月" % state.distress_months)
	else:
		state.distress_months = 0
	if state.cash < -50000 or state.distress_months >= 3:
		state.game_over = true
		state.career_result = career_summary()
		log_event("现金流断裂，本局经营结束。", "终局")
		var archived := record_career_archive("bankruptcy")
		if not archived.ok:
			log_event("生涯档案保存失败：" + String(archived.message), "生涯档案")
	update_achievements()
	var result := "；".join(summary)
	if result.is_empty():
		result = "本月经营平稳"
	log_event(result + "。", "月结")
	record_budget_performance()
	record_metrics_snapshot()
	record_operating_snapshot()
	return ok(result)

func monthly_health() -> Dictionary:
	var cash_score := clampi(cash_runway() * 20, 0, 100)
	var overdue := 0
	for order in state.orders:
		if order.get("status", "") == "overdue":
			overdue += 1
	var order_risks := 0
	for risk in monthly_critical_risks():
		if String(risk.target) == "market":
			order_risks += 1
	var delivery_score := clampi(100 - overdue * 20 - order_risks * 15, 0, 100)
	var recall_count := 0
	var low_quality := 0
	for product in state.products:
		if bool(product.get("recall_required", false)):
			recall_count += 1
		if int(product.get("quality", 100)) < 70:
			low_quality += 1
	var quality_score := clampi(100 - recall_count * 25 - low_quality * 10, 0, 100)
	var morale_score := clampi(int(state.morale), 0, 100)
	var score := int(round(float(cash_score) * 0.3 + float(delivery_score) * 0.3 + float(quality_score) * 0.2 + float(morale_score) * 0.2))
	var grade := "稳健" if score >= 80 else "良好" if score >= 65 else "承压" if score >= 45 else "危险"
	return {"score": score, "grade": grade, "cash": cash_score, "delivery": delivery_score, "quality": quality_score, "morale": morale_score, "riskCount": monthly_risk_checks().size()}

func automation_efficiency() -> Dictionary:
	var last: Dictionary = state.get("last_automation", {})
	if last.is_empty():
		return {"available": false, "score": 0, "grade": "暂无", "delivery": 0, "cash": 0, "maintenance": 0}
	var attempts := int(last.delivered) + int(last.skipped)
	var delivery := int(round(100.0 * float(last.delivered) / maxi(1, attempts)))
	var cash := clampi(cash_runway() * 20, 0, 100)
	var maintenance_info: Dictionary = state.get("last_maintenance", {})
	var maintenance := mini(100, int(maintenance_info.get("audits", 0)) * 20 + int(maintenance_info.get("renewals", 0)) * 25)
	var score := int(round(float(delivery) * 0.5 + float(cash) * 0.3 + float(maintenance) * 0.2))
	var grade := "A" if score >= 85 else "B" if score >= 70 else "C" if score >= 50 else "D"
	return {"available": true, "score": score, "grade": grade, "delivery": delivery, "cash": cash, "maintenance": maintenance}

func record_operating_snapshot() -> void:
	var health := monthly_health()
	var efficiency := automation_efficiency()
	state.operating_history.append({
		"label": date_label(), "year": int(state.year), "month": int(state.month), "months": int(state.months),
		"healthScore": int(health.score), "healthGrade": String(health.grade),
		"cash": int(health.cash), "delivery": int(health.delivery), "quality": int(health.quality), "morale": int(health.morale), "riskCount": int(health.riskCount),
		"efficiencyAvailable": bool(efficiency.available), "efficiencyScore": int(efficiency.score), "efficiencyGrade": String(efficiency.grade)
	})
	if state.operating_history.size() > 36:
		state.operating_history = state.operating_history.slice(state.operating_history.size() - 36)

func health_trend() -> Dictionary:
	var history: Array = state.get("operating_history", [])
	if history.is_empty():
		record_operating_snapshot()
		history = state.operating_history
	var current: Dictionary = history.back()
	var previous: Dictionary = history[history.size() - 2] if history.size() > 1 else {}
	var delta := int(current.healthScore) - int(previous.get("healthScore", current.healthScore))
	return {
		"available": history.size() > 1, "score": int(current.healthScore), "delta": delta,
		"direction": "上升" if delta > 0 else "下降" if delta < 0 else "持平",
		"points": history.slice(maxi(0, history.size() - 12))
	}

func health_attribution() -> Dictionary:
	var definitions := {
		"cash": {"label": "现金安全", "weight": 0.3, "target": "finance", "action": "检查资金"},
		"delivery": {"label": "交付稳定", "weight": 0.3, "target": "market", "action": "检查订单"},
		"quality": {"label": "产品品质", "weight": 0.2, "target": "research", "action": "改善品质"},
		"morale": {"label": "团队士气", "weight": 0.2, "target": "talent", "action": "调整团队"}
	}
	var health := monthly_health()
	var current_drivers: Array[Dictionary] = []
	for key in definitions:
		var definition: Dictionary = definitions[key]
		var impact := int(round((100.0 - float(health[key])) * float(definition.weight)))
		if impact <= 0:
			continue
		current_drivers.append({"id": key, "label": definition.label, "score": int(health[key]), "impact": impact, "target": definition.target, "action": definition.action})
	current_drivers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.impact) > int(b.impact) if int(a.impact) != int(b.impact) else String(a.label) < String(b.label))
	var history: Array = state.get("operating_history", [])
	var change_drivers: Array[Dictionary] = []
	if history.size() > 1:
		var current: Dictionary = history.back()
		var previous: Dictionary = history[history.size() - 2]
		for key in definitions:
			var definition: Dictionary = definitions[key]
			var impact := int(round((float(previous.get(key, 100)) - float(current.get(key, 100))) * float(definition.weight)))
			if impact <= 0:
				continue
			change_drivers.append({"id": key, "label": definition.label, "impact": impact, "previousScore": int(previous.get(key, 100)), "score": int(current.get(key, 100)), "target": definition.target, "action": definition.action})
		change_drivers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.impact) > int(b.impact) if int(a.impact) != int(b.impact) else String(a.label) < String(b.label))
	return {"current": current_drivers, "changes": change_drivers, "changeAvailable": history.size() > 1}

func health_recovery_plans() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for driver in health_attribution().current:
		rows.append(_health_recovery_plan_for(driver))
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.available) != bool(b.available):
			return bool(a.available)
		if not bool(a.available) and not bool(b.available) and int(a.driverImpact) != int(b.driverImpact):
			return int(a.driverImpact) > int(b.driverImpact)
		if int(a.delta) != int(b.delta):
			return int(a.delta) > int(b.delta)
		if int(a.cashDelta) != int(b.cashDelta):
			return int(a.cashDelta) > int(b.cashDelta)
		return int(a.longTermCost) < int(b.longTermCost)
	)
	for index in range(rows.size()):
		rows[index]["rank"] = index + 1
	return rows

func health_recovery_plan() -> Dictionary:
	var plans := health_recovery_plans()
	if plans.is_empty():
		return {"available": false, "id": "", "name": "无需处理", "reason": "四项健康指标均为满分。", "beforeScore": int(monthly_health().score), "afterScore": int(monthly_health().score), "delta": 0}
	return plans[0]

func _health_recovery_plan_for(driver: Dictionary) -> Dictionary:
	var plan := {
		"id": "recover_" + String(driver.id), "driver": String(driver.id), "driverImpact": int(driver.impact), "name": "", "costText": "",
		"action": "", "payload": "", "target": String(driver.target), "available": true, "reason": "",
		"beforeScore": int(monthly_health().score), "afterScore": int(monthly_health().score), "delta": 0, "cashDelta": 0, "longTermCost": 0
	}
	match String(driver.id):
		"cash":
			plan.name = "申请周转贷款"
			plan.action = "borrow_loan"
			plan.payload = "small"
			var offer: Dictionary = loan_offers().small
			var total_due := int(round(float(offer.principal) * 1.12))
			plan.longTermCost = total_due - int(offer.principal)
			plan.costText = "到账 %s · 总利息 %s · 月供 %s" % [money(offer.principal), money(total_due - int(offer.principal)), money(int(round(float(total_due) / int(offer.term))))]
			if not state.loan.is_empty():
				plan.available = false
				plan.reason = "已有贷款未结清。"
			elif int(offer.principal) > credit_limit():
				plan.available = false
				plan.reason = "当前授信额度不足。"
		"delivery":
			plan.name = "执行备货交付"
			plan.action = "run_automation_policy"
			plan.costText = "按实际备货结算 · 保留现金安全垫"
			var has_open := false
			for order in state.orders:
				if order.get("status", "") == "open":
					has_open = true
					break
			if not has_open:
				plan.available = false
				plan.reason = "没有可自动备货的在途订单；逾期订单请在市场页检查。"
		"quality":
			var selected: Dictionary = {}
			for product in state.products:
				if bool(product.get("recall_required", false)):
					selected = product
					plan.action = "recall_product"
					break
			if selected.is_empty():
				for product in state.products:
					if int(product.get("quality", 100)) < 70:
						selected = product
						plan.action = "audit_product"
						break
			if selected.is_empty():
				plan.available = false
				plan.reason = "没有可审核或召回的在售产品。"
			else:
				plan.payload = String(selected.id)
				if plan.action == "recall_product":
					var info := quality_control_info(selected)
					plan.name = "召回《" + String(selected.name) + "》"
					plan.longTermCost = int(info.recall_cost)
					plan.costText = "支出 %s · 库存损失 %d 件 · 品质 +5" % [money(info.recall_cost), int(info.inventory_loss)]
					if int(state.cash) < int(info.recall_cost):
						plan.available = false
						plan.reason = "召回资金不足。"
				else:
					plan.name = "审核《" + String(selected.name) + "》"
					plan.longTermCost = 4000
					plan.costText = "支出 ¥4,000 · 品质 +4 · 冷却 6 个月"
					if int(selected.get("audit_cooldown", 0)) > 0:
						plan.available = false
						plan.reason = "品控审核仍在冷却。"
					elif int(state.cash) < 4000:
						plan.available = false
						plan.reason = "品控审核预算不足。"
		"morale":
			var cost := 2400 + int(state.staff) * 500
			plan.name = "组织团队培训"
			plan.action = "train"
			plan.longTermCost = cost
			plan.costText = "支出 %s · 能力 +4 · 士气 +5" % money(cost)
			if int(state.cash) < cost:
				plan.available = false
				plan.reason = "培训预算不足。"
	if bool(plan.available):
		var preview = get_script().new()
		preview.state = state.duplicate(true)
		var result: Dictionary = preview.call(String(plan.action)) if String(plan.payload).is_empty() else preview.call(String(plan.action), String(plan.payload))
		plan.available = bool(result.get("ok", false))
		plan.reason = String(result.get("message", "")) if not plan.available else ""
		if plan.available:
			plan.afterScore = int(preview.monthly_health().score)
			plan.delta = int(plan.afterScore) - int(plan.beforeScore)
			plan.cashDelta = int(preview.state.cash) - int(state.cash)
			var loan_offer: Dictionary = loan_offers().small
			plan.longTermCost = int(round(float(loan_offer.principal) * 0.12)) if String(driver.id) == "cash" else maxi(0, -int(plan.cashDelta))
	return plan

func execute_health_recovery(id: String) -> Dictionary:
	var plan: Dictionary = {}
	for candidate in health_recovery_plans():
		if String(candidate.id) == id:
			plan = candidate
			break
	if plan.is_empty():
		return fail("处理方案已变化，请重新预览。")
	if not bool(plan.available):
		return fail(String(plan.get("reason", "当前方案不可执行。")))
	var result: Dictionary = call(String(plan.action)) if String(plan.payload).is_empty() else call(String(plan.action), String(plan.payload))
	if bool(result.get("ok", false)):
		log_event("健康风险处理：%s，健康度 %d → %d。" % [plan.name, int(plan.beforeScore), int(monthly_health().score)], "健康度")
	return result

func automation_efficiency_comparison() -> Dictionary:
	var history: Array = state.get("operating_history", [])
	if history.size() < 2:
		return {"available": false, "delta": 0, "direction": "暂无", "previousScore": 0}
	var current: Dictionary = history.back()
	var previous: Dictionary = history[history.size() - 2]
	if not bool(current.get("efficiencyAvailable", false)) or not bool(previous.get("efficiencyAvailable", false)):
		return {"available": false, "delta": 0, "direction": "暂无", "previousScore": int(previous.get("efficiencyScore", 0))}
	var delta := int(current.efficiencyScore) - int(previous.efficiencyScore)
	return {"available": true, "delta": delta, "direction": "上升" if delta > 0 else "下降" if delta < 0 else "持平", "previousScore": int(previous.efficiencyScore)}

func record_automation_event(kind: String, action: String, text: String, reason: String = "") -> void:
	state.automation_log.push_front({"date": date_label(), "kind": kind, "action": action, "text": text, "reason": reason})
	if state.automation_log.size() > 40:
		state.automation_log.resize(40)

func automation_log_entries(kind_filter: String = "all", reason_filter: String = "") -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry in state.automation_log:
		if kind_filter != "all" and String(entry.kind) != kind_filter:
			continue
		if not reason_filter.is_empty() and String(entry.get("reason", "")) != reason_filter:
			continue
		rows.append(entry)
	return rows

func automation_skip_reasons() -> Array[String]:
	var reasons: Array[String] = []
	for entry in state.automation_log:
		var reason := String(entry.get("reason", ""))
		if not reason.is_empty() and not reasons.has(reason):
			reasons.append(reason)
	reasons.sort()
	return reasons

func automation_log_summary() -> Dictionary:
	var summary := {"total": state.automation_log.size(), "skipped": 0, "fulfill": 0, "maintenance": 0, "system": 0}
	for entry in state.automation_log:
		if not String(entry.get("reason", "")).is_empty():
			summary.skipped = int(summary.skipped) + 1
		var kind := String(entry.kind)
		if summary.has(kind):
			summary[kind] = int(summary[kind]) + 1
	return summary

func automation_reason_summary() -> Array[Dictionary]:
	var by_reason := {}
	for entry in state.automation_log:
		var reason := String(entry.get("reason", ""))
		if reason.is_empty():
			continue
		if not by_reason.has(reason):
			by_reason[reason] = {"reason": reason, "count": 0, "latestDate": entry.date, "latestText": entry.text}
		by_reason[reason].count = int(by_reason[reason].count) + 1
	var rows: Array[Dictionary] = []
	for row in by_reason.values():
		rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.count) > int(b.count) if int(a.count) != int(b.count) else String(a.reason) < String(b.reason))
	return rows

func export_budget_performance(path: String) -> Dictionary:
	if path.strip_edges().is_empty() or not path.to_lower().ends_with(".json"):
		return fail("预算绩效必须使用 .json 扩展名。")
	var payload := {
		"company": String(state.company), "date": date_label(),
		"currentPreset": String(state.get("department_budget_preset", "custom")),
		"currentBudgets": state.department_budgets,
		"latest": latest_budget_performance(), "comparison": budget_performance_comparison(),
		"presetSummary": budget_preset_performance(), "history": state.budget_performance_history
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return fail("无法写入预算绩效文件。")
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return ok("预算绩效已导出：" + path)

func export_automation_log(path: String) -> Dictionary:
	if path.strip_edges().is_empty() or not path.to_lower().ends_with(".json"):
		return fail("自动化日志必须使用 .json 扩展名。")
	var payload := {
		"company": String(state.company), "date": date_label(),
		"difficulty": String(state.get("difficulty", "standard")), "strategy": String(state.get("strategy", "balanced")),
		"preset": String(state.get("automation_preset", "manual")),
		"summary": automation_log_summary(), "reasonSummary": automation_reason_summary(),
		"efficiency": automation_efficiency(), "health": monthly_health(),
		"healthTrend": health_trend(), "efficiencyComparison": automation_efficiency_comparison(),
		"healthAttribution": health_attribution(),
		"recoveryPlan": health_recovery_plan(),
		"recoveryPlans": health_recovery_plans(),
		"operatingHistory": state.operating_history,
		"entries": state.automation_log
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return fail("无法写入自动化日志文件。")
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return ok("自动化日志已导出：" + path)

func run_maintenance_policy() -> Dictionary:
	var audits := 0
	var renewals := 0
	var spent := 0
	var skipped_audits := 0
	for product in state.products:
		if bool(product.get("recall_required", false)) or int(product.get("quality", 100)) >= 80 or int(product.get("audit_cooldown", 0)) > 0:
			continue
		if int(state.cash) - 4000 < monthly_cost():
			skipped_audits += 1
			record_automation_event("maintenance", "audit_skip", "《%s》品控审核跳过" % product.name, "保留现金安全垫")
			continue
		var audit_result := audit_product(String(product.id))
		if audit_result.ok:
			audits += 1
			spent += 4000
			record_automation_event("maintenance", "audit", "《%s》完成品控审核，品质 +4" % product.name)
	var open_count := 0
	for order in state.orders:
		if order.get("status", "") == "open":
			open_count += 1
	for customer in state.customer_relations:
		if open_count >= 3:
			break
		var relation: Dictionary = state.customer_relations[customer]
		if int(relation.get("trust", 0)) < 55 or int(relation.get("renewal_cooldown", 0)) > 0:
			continue
		if latest_delivered_order(String(customer)).is_empty():
			continue
		var renewal_result := renew_customer_order(String(customer))
		if renewal_result.ok:
			renewals += 1
			open_count += 1
			record_automation_event("maintenance", "renewal", "%s 自动签订续约订单" % customer)
	state.last_maintenance = {"date": date_label(), "audits": audits, "renewals": renewals, "spent": spent, "skippedAudits": skipped_audits}
	log_event("自动维护：品控审核 %d 次、客户续约 %d 笔、预算跳过 %d 款。" % [audits, renewals, skipped_audits], "自动化")
	return ok("自动维护完成：审核 %d 款、续约 %d 笔，支出 %s。" % [audits, renewals, money(spent)])

func run_automation_policy() -> Dictionary:
	var pending: Array[Dictionary] = []
	for order in state.orders:
		if order.get("status", "") == "open":
			pending.append(order)
	pending.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("months_left", 99)) < int(b.get("months_left", 99)))
	var delivered := 0
	var production_runs := 0
	var restocks := 0
	var spent := 0
	var skipped := 0
	for order in pending:
		var attempts := 0
		var skip_reason := ""
		while attempts < 4 and not delivery_block_reason(order).is_empty():
			var cost := 0
			if String(order.source) == "agency":
				if not bool(state.agency.signed):
					skip_reason = "代理合同未签订"
					break
				cost = int(round(float(AGENCY_COST * 30) * effective_supply_factor("hardware")))
				if int(state.cash) - cost < monthly_cost():
					skip_reason = "保留现金安全垫"
					break
				var restock_result := restock_agency()
				if not restock_result.ok:
					skip_reason = String(restock_result.message)
					break
				restocks += 1
			else:
				var product := find_product(String(order.product_id))
				if product.is_empty():
					skip_reason = "原产品不存在或已退市"
					break
				var quote := production_quote(product)
				cost = int(quote.cost)
				if int(state.cash) - cost < monthly_cost():
					skip_reason = "保留现金安全垫"
					break
				var production_result := produce_product(String(product.id))
				if not production_result.ok:
					skip_reason = String(production_result.message)
					break
				production_runs += 1
			spent += cost
			attempts += 1
		var order_text := "%s · %s ×%d" % [order.customer, order.product_name, int(order.qty)]
		if delivery_block_reason(order).is_empty():
			var delivery_result := deliver_order(String(order.id))
			if delivery_result.ok:
				delivered += 1
				record_automation_event("fulfill", "delivery", order_text + " 已自动交付")
			else:
				skipped += 1
				skip_reason = String(delivery_result.message)
		else:
			skipped += 1
			if skip_reason.is_empty():
				skip_reason = delivery_block_reason(order) if attempts < 4 else "超过最大补货轮次"
		if not skip_reason.is_empty():
			record_automation_event("fulfill", "skip", order_text + " 跳过", skip_reason)
	state.last_automation = {"date": date_label(), "delivered": delivered, "productionRuns": production_runs, "restocks": restocks, "spent": spent, "skipped": skipped}
	log_event("自动备货交付：交付 %d 笔、生产 %d 次、代理采购 %d 次、跳过 %d 笔。" % [delivered, production_runs, restocks, skipped], "自动化")
	return ok("自动策略完成：交付 %d 笔，支出 %s，跳过 %d 笔。" % [delivered, money(spent), skipped])

func generate_orders(summary: Array[String]) -> void:
	var open_count := 0
	for order in state.orders:
		if order.status == "open":
			open_count += 1
	if open_count >= 3:
		return
	var demand: float = (1.0 + float(state.awareness) / 100.0 + float(state.ability) / 200.0) * float(era_info().demand)
	demand *= float(department_effects().sales_factor)
	demand *= float(difficulty_info().demand_factor)
	demand *= float(strategy_info().sales_factor)
	if state.market_modifier.months > 0:
		demand *= float(state.market_modifier.factor)
	if state.npc_pressure.months > 0:
		demand *= float(state.npc_pressure.factor)
	if not state.products.is_empty():
		var product: Dictionary = state.products[rng.randi_range(0, state.products.size() - 1)]
		var pricing := pricing_info(product)
		demand *= brand_factor()
		demand *= patent_demand_factor(String(product.type))
		demand *= float(quality_control_info(product).recall_demand_factor)
		demand *= float(lifecycle_info(product).factor)
		demand *= float(pricing.combined_factor)
		var base := 12 if product.type == "game" else 4 if product.type == "hardware" else 8
		var qty: int = max(1, int(round(base * demand * rng.randf_range(0.75, 1.2))))
		create_order(product.name, product.id, "own", qty, int(pricing.effective_price))
		summary.append("收到自研订单")
	elif state.agency.signed:
		var qty: int = max(1, int(round(5 * demand)))
		create_order("学习微机", "agency", "agency", qty, AGENCY_PRICE)
		summary.append("收到代理订单")

func create_order(product_name: String, product_id: String, source: String, qty: int, unit_price: int, customer_override: String = "") -> void:
	var customers := ["京华培训学校", "未来书店", "园区机关", "新星电脑城", "远山设计院"]
	var customer := customer_override if not customer_override.is_empty() else String(customers[(state.order_seq - 1) % customers.size()])
	var relation := customer_info(customer)
	var trust_bonus := int((int(relation.trust) - 50) / 5)
	var reliability := clampi(70 + (int(state.order_seq) * 17) % 30 + trust_bonus, 60, 100)
	var due_months: int = 0 if reliability >= 90 else 1 if reliability >= 80 else 2
	var order := {
		"id": "SO%d" % state.order_seq,
		"customer": customer,
		"product_name": product_name,
		"product_id": product_id,
		"source": source,
		"qty": qty,
		"total": qty * unit_price,
		"unit_price": unit_price,
		"months_left": 2,
		"reliability": reliability,
		"due_months": due_months,
		"negotiation_used": false,
		"negotiated": "",
		"bulk": false,
		"renewal": false,
		"status": "open"
	}
	state.order_seq += 1
	state.orders.push_front(order)

func net_this_month() -> int:
	var total := 0
	for row in state.ledger:
		if row.date == date_label():
			total += row.amount
	return total

func export_save(path: String) -> Dictionary:
	if path.strip_edges().is_empty() or not path.to_lower().ends_with(".json"):
		return fail("备份文件必须使用 .json 扩展名。")
	return save_game(path)

func import_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return fail("备份文件不存在。")
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return fail("无法读取备份文件。")
	if file.get_length() > 8388608:
		file.close()
		return fail("备份文件超过 8 MB，无法导入。")
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return fail("备份 JSON 无法解析，现有存档未改动。")
	var parsed = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return fail("备份不是有效的 JSON 存档。")
	if not parsed.has("company") or not parsed.has("cash") or not parsed.has("year") or not parsed.has("month"):
		return fail("备份缺少必要的经营字段。")
	if typeof(parsed.company) != TYPE_STRING or parsed.company.strip_edges().length() < 2:
		return fail("备份中的公司名称无效。")
	if typeof(parsed.cash) not in [TYPE_INT, TYPE_FLOAT]:
		return fail("备份中的现金字段无效。")
	if int(parsed.year) < 1984 or int(parsed.month) < 1 or int(parsed.month) > 12:
		return fail("备份中的经营日期无效。")
	state = parsed
	if not state.has("ceo") or typeof(state.ceo) != TYPE_STRING:
		state.ceo = "创业者"
	migrate_state()
	log_event("外部备份导入成功。", "备份")
	return ok("备份校验通过，已恢复到当前公司经营状态。")

func save_game(path: String = "user://zgc_save.json") -> Dictionary:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return fail("无法写入存档。")
	file.store_string(JSON.stringify(state))
	file.close()
	return ok("游戏已保存。")

func load_game(path: String = "user://zgc_save.json") -> Dictionary:
	if not FileAccess.file_exists(path):
		return fail("没有找到存档。")
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return fail("无法读取存档。")
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("cash") or not parsed.has("year"):
		return fail("存档格式无效。")
	state = parsed
	migrate_state()
	log_event("存档已载入。", "系统")
	return ok("存档读取成功。")

func ok(message: String) -> Dictionary:
	return {"ok": true, "message": message}

func fail(message: String) -> Dictionary:
	return {"ok": false, "message": message}
