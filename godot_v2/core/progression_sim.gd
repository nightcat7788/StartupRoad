class_name ProgressionSim
extends RefCounted


static func check_era_events(state: GameState, data: DataLoader, events: Array) -> void:
	if not state.pending_era_event.is_empty():
		return
	for ev in data.era_events:
		var eid: String = String(ev.get("id", ""))
		if state.triggered_event_ids.has(eid):
			continue
		if int(ev.get("year", 0)) == state.year and int(ev.get("month", 0)) == state.month:
			state.triggered_event_ids[eid] = true
			state.pending_era_event = ev.duplicate(true)
			var cat_id: int = int(ev.get("category_id", 0))
			var boost: float = float(ev.get("sector_boost", 0.0))
			if absf(boost) > 0.01:
				StockSim.boost_sector(state, cat_id, boost)
			events.append({
				"type": "era_event",
				"room": "boss",
				"title": String(ev.get("title", "时代大事件")),
				"text": String(ev.get("desc", "")),
			})
			break


static func apply_era_choice(state: GameState, choice_idx: int) -> Dictionary:
	if state.pending_era_event.is_empty():
		return {"ok": false, "msg": "当前无待处理的时代事件。"}
	var choices: Array = state.pending_era_event.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false, "msg": "无效的抉择项。"}
	var ch: Dictionary = choices[choice_idx]
	var title: String = String(state.pending_era_event.get("title", "时代事件"))
	var c_delta: int = int(ch.get("cash", 0))
	var r_delta: int = int(ch.get("rep", 0))
	state.cash += c_delta
	state.reputation = clampi(state.reputation + r_delta, 0, 100)
	if float(ch.get("rd_perm", 0.0)) > 0.0:
		state.rd_bonus += float(ch["rd_perm"])
	if float(ch.get("sales_perm", 0.0)) > 0.0:
		state.sales_bonus += float(ch["sales_perm"])
	if absf(float(ch.get("sales_temp", 0.0))) > 0.001:
		state.temp_sales_boost = float(ch["sales_temp"])
		state.temp_sales_months = 4
	if int(ch.get("loyalty_all", 0)) != 0:
		var dl: int = int(ch["loyalty_all"])
		for m in state.staff:
			m["loyalty"] = clampi(int(m.get("loyalty", 75)) + dl, 10, 100)
	state.pending_era_event = {}
	return {"ok": true, "msg": "【%s】战略决策已落地生效！" % title}


static func check_milestones(state: GameState, data: DataLoader, events: Array) -> void:
	var nw: int = state.net_worth(data)
	state.peak_net_worth = maxi(state.peak_net_worth, nw)

	var has_owned_tower: bool = false
	for s in state.owned_sites:
		if String(s.get("mode", "")) == "owned":
			has_owned_tower = true
			break
	var max_score: int = 0
	for op in state.own_products:
		max_score = maxi(max_score, int(op.get("weighted_score", 0)))

	var conds: Dictionary = {
		"ms_first_team": state.staff.size() >= 2,
		"ms_first_product": state.own_products.size() >= 1,
		"ms_million_club": nw >= 1000000,
		"ms_own_tower": has_owned_tower,
		"ms_ace_product": max_score >= 85,
		"ms_stock_profit": state.stock_realized_profit >= 100000,
		"ms_spy_law": (state.spy_ops_done >= 1 or state.lawsuits_won >= 1),
		"ms_ipo": state.ipo_completed,
		"ms_ten_million": nw >= 10000000,
		"ms_empire": (nw >= 100000000 or state.completed_43_years),
	}

	for ms in data.milestones:
		var mid: String = String(ms.get("id", ""))
		if state.achieved_milestones.has(mid):
			continue
		if bool(conds.get(mid, false)):
			state.achieved_milestones[mid] = state.date_string()
			var rc: int = int(ms.get("reward_cash", 0))
			var rr: int = int(ms.get("reward_rep", 0))
			state.cash += rc
			state.reputation = mini(100, state.reputation + rr)
			events.append({
				"type": "milestone_reached",
				"room": "boss",
				"title": "成就里程碑 · %s" % String(ms.get("title", "")),
				"amount": rc,
				"text": "达成【%s】！奖励资金 ¥%d、声望 +%d！" % [String(ms.get("title", "")), rc, rr],
			})


static func evaluate_final_score(state: GameState, data: DataLoader) -> Dictionary:
	var nw: int = state.net_worth(data)
	var score: int = 0
	score += mini(45, int(round(log(maxf(10000.0, float(maxi(10000, nw)))) / log(10.0) * 5.0)))
	score += state.achieved_milestones.size() * 4
	score += mini(15, state.own_products.size() * 2)
	score += 12 if state.ipo_completed else 0
	score += mini(10, int(round(float(state.reputation) * 0.1)))

	var grade: String = "C"
	var rank_title: String = "中关村拓荒行者"
	var comment: String = "你亲历了中关村电子一条街的风云变幻，留下了宝贵的创业足迹。"
	if state.bankrupt:
		grade = "D"
		rank_title = "折戟商海的追梦人"
		comment = "资金链的残酷考验让你遗憾止步，但中关村永远欢迎东山再起的创业者。"
	elif score >= 95:
		grade = "SSS"
		rank_title = "中国科技时代缔造者"
		comment = "从 1984 年中关村一间写字楼起步，你横跨 PC、互联网、移动互联与 AI 算力四代浪潮，铸就了载入史册的科技帝国！"
	elif score >= 82:
		grade = "SS"
		rank_title = "中关村传奇教父"
		comment = "实业自研与资本运作双轮驱动，敲钟上市并打造多款现象级产品，你的名字已镌刻在中关村名人堂！"
	elif score >= 68:
		grade = "S"
		rank_title = "海淀科技领军巨头"
		comment = "稳扎稳打跨越时代周期，拥有强大的研发团队与地标资产，是一方科技霸主。"
	elif score >= 52:
		grade = "A"
		rank_title = "中关村实力实业家"
		comment = "经营稳健、盈利丰厚，在中关村激烈商战中站稳了脚跟。"
	elif score >= 38:
		grade = "B"
		rank_title = "中关村成长创业者"
		comment = "已经建立起健康的业务与团队，再多布局自研与资本市场即可实现跨越！"

	return {
		"score": score,
		"grade": grade,
		"rank_title": rank_title,
		"comment": comment,
		"net_worth": nw,
		"peak_net_worth": maxi(nw, state.peak_net_worth),
		"total_revenue": state.total_revenue,
		"own_products": state.own_products.size(),
		"milestones_done": state.achieved_milestones.size(),
		"milestones_total": data.milestones.size(),
		"ipo": state.ipo_completed,
		"years_played": maxi(1, int(floor(float(state.turn_index) / 12.0)) + 1),
	}
