class_name ExecMeeting
extends RefCounted

# 议题按当前业务生成。只有董事长明确选定方案才花钱，三次月结后自动复盘。
const MONTHS := 3
const RD_BOOST := 0.20


static func plan(state: GameState) -> Dictionary:
	var p: Variant = state.executive_office.get("plan")
	if not p is Dictionary or p.get("kind") not in ["develop", "retail", "dealers", "mentor"]:
		return {}
	var start := GameState._safe_int(p.get("start"), -1, -1, 1000000)
	if start < 0 or p.get("start") != start or state.turn_index < start or state.turn_index >= start + MONTHS:
		return {}
	if not p.get("label") is String or not p.get("detail") is String:
		return {}
	if p.kind in ["mentor", "develop"] and GameState._safe_int(p.get("target"), -1, 0, 2147483647) != p.get("target"):
		return {}
	return p


static func research_months(state: GameState, proj: Dictionary) -> int:
	var p := plan(state)
	if p.get("kind") != "develop" or p.get("target") != proj.get("id", -1):
		return 0
	return MONTHS - (state.turn_index - int(p.start))


static func demand_factor(state: GameState, wholesale: bool) -> float:
	match plan(state).get("kind"):
		"retail":
			return 0.90 if wholesale else 1.15
		"dealers":
			return 1.18 if wholesale else 0.92
	return 1.0


static func _speaker(state: GameState, role: String, fallback: String) -> String:
	var member := TalentSim.executive_member(state, role)
	return fallback if member.is_empty() else "%s %s" % [role.to_upper(), member.name]


static func _proposal(state: GameState, kind: String, label: String, line: String, cost: int, target: int = -1) -> Dictionary:
	var detail := "%s\n%s" % [line, "本次 " + ThemeFactory.fmt_money(cost) if cost > 0 else "无需额外支出"]
	if state.cash < cost:
		detail += " · 现金不足"
	return {"id": kind, "label": label, "detail": detail, "cost": cost, "target": target, "enabled": state.cash >= cost}


static func _development(state: GameState, data: DataLoader) -> Dictionary:
	if int(TalentSim.room_power(state, "lab").count) == 0:
		return {}
	var speaker := _speaker(state, "cto", "研发组")
	var current := OperationsSim.primary_project(state)
	if not current.is_empty():
		var fee := maxi(500, roundi(float(current.get("budget", 0)) * 0.10 / 100.0) * 100)
		var line := "%s：把人手集中到《%s》，目前 %d%%，开发提速 20%%。" % [speaker, current.name, int(current.progress)]
		return _proposal(state, "develop", "主力攻坚", line, fee, int(current.id))

	# 已有客户优先升级畅销产品。没有合适的老产品时，挑选团队能负担的景气赛道。
	var candidate := {}
	var best := -INF
	for cat in OperationsSim.rd_open_categories(state, data):
		var cid := int(cat.id)
		var market := MarketSim.category_market_info(state, data, cid)
		if String(market.get("lifecycle", {}).get("phase", "")) == "decline":
			continue
		var cost := OperationsSim.estimate_project_cost(state, data, cid)
		var previous := {}
		var sales := 0
		for op in state.own_products:
			if int(op.get("category_id", -1)) == cid:
				sales += int(op.get("last_month_sold", 0))
				if previous.is_empty() or int(op.get("version", 1)) > int(previous.get("version", 1)):
					previous = op
		var score := float(market.mult) + minf(1.0, sales / 100.0) + (0.0 if previous.is_empty() else 1.0)
		if cost > state.cash:
			score -= 5.0
		if score <= best:
			continue
		best = score
		var ver := int(OperationsSim.predecessor_preview(state, cid).next_version)
		var name := OperationsSim.suggest_product_name(state, cat, ver) if previous.is_empty() else OperationsSim.suggest_upgrade_name(previous.name, ver)
		var line := "%s：%s行情%s，建议做《%s》。标准预算，前三个月提速 20%%。" % [speaker, cat.name, market.badge, name]
		candidate = _proposal(state, "develop", "立项 V%d" % ver, line, cost)
		candidate["category"] = cid
		candidate["product"] = name
	return candidate


static func _mentor(state: GameState) -> Dictionary:
	var pick := {}
	var lowest := 98
	for member in state.staff:
		var lab: bool = member.get("room") == "lab"
		var skill := "tech_skill" if lab else "biz_skill"
		var level := int(member.get(skill, 55))
		if level >= lowest:
			continue
		lowest = level
		var cost := maxi(500, TalentSim.effective_monthly_salary(state, member) * 2)
		var line := "%s：给%s安排实训。在职每月%s +1，当前 %d。" % [_speaker(state, "cfo", "团队"), member.name, "技术" if lab else "商务", level]
		pick = _proposal(state, "mentor", "培养骨干", line, cost, int(member.id))
		pick["skill"] = skill
	return pick


static func _options(state: GameState, data: DataLoader) -> Array:
	var choices := []
	var tech := _development(state, data)
	if not tech.is_empty():
		choices.append(tech)
	var last := state.last_month_summary
	var retail := int(last.retail.get("volume", 0)) if last.get("retail") is Dictionary else 0
	var dist := int(last.get("dist_units", maxi(0, int(last.get("units", 0)) - retail)))
	var own := state.own_products.any(func(op: Dictionary) -> bool: return not op.get("obsolete", false))
	var channel := own and not state.distributors.is_empty()
	if own or state.agencies.any(func(ag: Dictionary) -> bool: return not ag.get("retired", false)):
		var price := maxi(roundi(1500 * EstateSim.era_ops_mult(state.year)), roundi(float(last.get("revenue", 0)) * 0.04 / 100.0) * 100)
		var line := "%s：上月门店卖了 %d 件。我带队做演示，门店需求 +15%%，分销需求 −10%%。" % [_speaker(state, "coo", "销售组"), retail]
		choices.append(_proposal(state, "retail", "主攻门店", line, price))
		if channel:
			line = "%s：上月渠道提货 %d 件。让经销商先看样，分销需求 +18%%，门店需求 −8%%。" % [_speaker(state, "cfo", "渠道组"), dist]
			choices.append(_proposal(state, "dealers", "主攻分销", line, price))
	if choices.size() < 3:
		var mentor := _mentor(state)
		if not mentor.is_empty():
			choices.append(mentor)
	return choices


static func _result(p: Dictionary) -> String:
	var sales := "门店售出 %d 件，渠道提货 %d 件" % [GameState._safe_int(p.get("retail"), 0, 0, 1000000000), GameState._safe_int(p.get("dealers"), 0, 0, 1000000000)]
	var work := str(p.get("work", ""))
	return sales if work.is_empty() else work + " · " + sales


static func _can_meet(state: GameState) -> bool:
	if state.staff.is_empty() or state.bankrupt or state.completed_43_years or state.is_entering_endless():
		return false
	return state.endless_mode or (TurnEngine.scenario_end_year(state) - state.year) * 12 + 13 - state.month >= MONTHS


static func view(state: GameState, data: DataLoader) -> Dictionary:
	var p := plan(state)
	if not p.is_empty():
		return {"id": "", "title": "%s · 已执行 %d/3 月" % [p.label, state.turn_index - int(p.start)],
			"text": p.detail, "options": [], "note": _result(p) if int(p.start) < state.turn_index else "从本月开始执行，无需再确认。"}
	if not _can_meet(state):
		return {}
	var options := _options(state, data)
	if options.is_empty():
		return {}
	# 绑定报价和对象，过期按钮不能把资金投给另一款产品。
	var key := "%d" % state.turn_index
	for opt in options:
		key += "|%s:%d:%d:%d:%s" % [opt.id, opt.target, opt.cost, opt.get("category", -1), opt.get("product", opt.get("skill", ""))]
	return {"id": key, "title": "接下来三个月，团队先做什么？", "text": "只选一项，费用一次付清。也可以照常经营，随时再来。",
		"options": options, "note": str(state.executive_office.get("recap", ""))}


static func choose(state: GameState, data: DataLoader, id: String, option: String) -> Dictionary:
	var agenda := view(state, data)
	if id.is_empty() or agenda.get("id") != id:
		return {"ok": false, "msg": "议题已更新，请查看最新安排。"}
	for opt in agenda.options:
		if opt.id != option:
			continue
		if not opt.enabled:
			return {"ok": false, "msg": "可用现金不足，尚未执行。"}
		var target := int(opt.target)
		if opt.has("category"):
			var cid := int(opt.category)
			var pred := OperationsSim.predecessor_preview(state, cid)
			var focus := OperationsSim.recommended_focus_for_category(data.categories_by_id[cid], int(pred.focus_budget), int(pred.next_version))
			var res := OperationsSim.start_project(state, data, cid, opt.product, focus)
			if not res.ok:
				return res
			target = int(res.project.id)
		else:
			state.cash -= int(opt.cost)
			state.record_ledger("operating_expense", int(opt.cost))
		state.executive_office["introduced"] = true
		state.executive_office["plan"] = {"start": state.turn_index, "kind": option, "target": target,
			"label": opt.label, "detail": opt.detail.replace("\n本次 ", "\n已支付 "), "skill": opt.get("skill", "")}
		return {"ok": true, "msg": "会议通过「%s」，已支付 %s，三个月后复盘。" % [opt.label, ThemeFactory.fmt_money(opt.cost)]}
	return {"ok": false, "msg": "未找到该提议。"}


static func settle(state: GameState, market: Dictionary) -> void:
	var p := plan(state)
	if p.is_empty():
		if not state.executive_office.has("introduced") and _can_meet(state):
			state.executive_office["introduced"] = true
			state.add_inbox_message("biz", "经营", "团队想和你聊聊下一步", "到总裁办公室选定三个月的工作重点。任命高管后，还能授权他们处理日常事务。", "info", "exec_brief", 0, "召开会议 →")
		return
	if p.get("settled") == state.turn_index:
		return
	p["settled"] = state.turn_index
	p["retail"] = GameState._safe_int(p.get("retail"), 0, 0, 1000000000) + int(market.retail.volume)
	p["dealers"] = GameState._safe_int(p.get("dealers"), 0, 0, 1000000000) + int(market.dist_units)
	if p.kind == "mentor" and p.get("skill") in ["tech_skill", "biz_skill"]:
		p["work"] = "学员已离开，实训中止"
		for member in state.staff:
			if member.id == p.target:
				if int(member.get(p.skill, 55)) < 100:
					member[p.skill] = int(member.get(p.skill, 55)) + 1
				p["work"] = "%s的%s达到 %d" % [member.name, "技术" if p.skill == "tech_skill" else "商务", member[p.skill]]
				break
	elif p.kind == "develop" and not p.has("released"):
		p["work"] = "原研发项目已中止"
		for project in state.active_projects:
			if project.id == p.target:
				p["work"] = "《%s》进度 %d%%" % [project.name, int(project.progress)]
				break
	if state.turn_index == int(p.start) + MONTHS - 1:
		state.executive_office["recap"] = "上次「%s」 · %s" % [p.label, _result(p)]
		state.executive_office.erase("plan")
