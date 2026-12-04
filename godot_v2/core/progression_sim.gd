class_name ProgressionSim
extends RefCounted


const FEATURE_META: Dictionary = {
	"research": {"name": "研发中心", "hint": "1984年04月 或 招募首位研发人才后解锁"},
	"rivalry": {"name": "商战外交", "hint": "1985年04月 或 声望达到 24 / 首款自研上市后解锁"},
	"factory": {"name": "生产工厂", "hint": "1986年01月 或 立项首款硬件 / 租建工业基地后解锁"},
	"espionage_law": {"name": "商战暗战与法务", "hint": "1987年03月【中关村版权暗战】事件后解锁"},
	"stock_market": {"name": "科创股市", "hint": "1990年12月【沪深交易所鸣锣开市】后解锁"},
	"ipo": {"name": "企业 IPO 上市", "hint": "1992年04月【南巡春风与股份制改造】后解锁"},
}


static func is_unlocked(state: GameState, feat: String) -> bool:
	if state == null:
		return false
	if state.unlocked_features.has(feat):
		return true
	match feat:
		"research":
			if state.turn_index >= 3 or state.year > 1984 or (state.year == 1984 and state.month >= 4):
				return true
			if not state.active_projects.is_empty() or not state.own_products.is_empty():
				return true
			for m in state.staff:
				if String(m.get("room", "")) == "lab":
					return true
			return false
		"rivalry":
			return state.year > 1985 or (state.year == 1985 and state.month >= 4) or state.reputation >= 24 or state.total_own_products_launched >= 1
		"factory":
			if state.year >= 1986 or EstateSim.total_factory_capacity(state) > 0:
				return true
			return false
		"espionage_law":
			return state.year > 1987 or (state.year == 1987 and state.month >= 3)
		"stock_market":
			return state.year > 1990 or (state.year == 1990 and state.month >= 12)
		"ipo":
			return state.year > 1992 or (state.year == 1992 and state.month >= 4)
	return true


static func unlock_feature(state: GameState, feat: String) -> bool:
	if state == null or feat.is_empty():
		return false
	if state.unlocked_features.has(feat):
		return false
	state.unlocked_features[feat] = state.date_string()
	return true


static func sync_feature_unlocks(state: GameState, events: Array) -> Array:
	var newly: Array = []
	for feat in ["research", "rivalry", "factory", "espionage_law", "stock_market", "ipo"]:
		if not state.unlocked_features.has(feat) and is_unlocked(state, feat):
			state.unlocked_features[feat] = state.date_string()
			newly.append(feat)
			var fm: Dictionary = FEATURE_META.get(feat, {})
			events.append({
				"type": "feature_unlocked",
				"room": "boss",
				"feature": feat,
				"title": "新系统解锁 · %s" % String(fm.get("name", feat)),
				"text": "随着时代演进与公司成长，【%s】现已正式开放！" % String(fm.get("name", feat)),
			})
	return newly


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
			var ufeat: String = String(ev.get("unlock_feature", ""))
			if not ufeat.is_empty():
				unlock_feature(state, ufeat)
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


static func era_choice_affordability(state: GameState, choices: Array, choice_idx: int) -> Dictionary:
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"allowed": false, "emergency_debt": 0, "reason": "无效抉择项"}
	var ch: Dictionary = choices[choice_idx]
	var c_delta: int = int(ch.get("cash", 0))
	if c_delta >= 0:
		return {"allowed": true, "emergency_debt": 0, "reason": ""}
	var need: int = -c_delta
	var min_need: int = need
	for other in choices:
		var oc: int = int((other as Dictionary).get("cash", 0))
		min_need = mini(min_need, maxi(0, -oc))
	if state.cash >= need:
		return {"allowed": true, "emergency_debt": 0, "reason": ""}
	if need > min_need:
		return {
			"allowed": false,
			"emergency_debt": 0,
			"reason": "现金不足（需 %s · 当前 %s），请改选低成本方案" % [ThemeFactory.fmt_compact_money(need), ThemeFactory.fmt_compact_money(state.cash)],
		}
	# 若所有选项均需支出且现金均不足：允许最低成本保底方案，缺口自动转为应急过桥贷款以防强制弹窗死锁或直接破产
	var safe_floor: int = -120000
	var max_cash_pay: int = maxi(0, state.cash - safe_floor)
	var bridge: int = maxi(0, need - max_cash_pay)
	return {"allowed": true, "emergency_debt": bridge, "reason": ""}


static func apply_era_choice(state: GameState, choice_idx: int) -> Dictionary:
	if state.pending_era_event.is_empty():
		return {"ok": false, "msg": "当前无待处理的时代事件。"}
	var choices: Array = state.pending_era_event.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false, "msg": "无效的抉择项。"}
	var aff: Dictionary = era_choice_affordability(state, choices, choice_idx)
	if not bool(aff.get("allowed", false)):
		return {"ok": false, "msg": String(aff.get("reason", "当前现金不足，无法执行该高成本战略！"))}
	var ch: Dictionary = choices[choice_idx]
	var title: String = String(state.pending_era_event.get("title", "时代事件"))
	var c_delta: int = int(ch.get("cash", 0))
	var r_delta: int = int(ch.get("rep", 0))
	var bridge_debt: int = int(aff.get("emergency_debt", 0))
	if bridge_debt > 0:
		state.cash += c_delta + bridge_debt
		state.debt += bridge_debt
	else:
		state.cash += c_delta
	state.reputation = clampi(state.reputation + r_delta, 0, 100)
	if float(ch.get("rd_perm", 0.0)) > 0.0:
		state.rd_bonus += float(ch["rd_perm"])
	if float(ch.get("sales_perm", 0.0)) > 0.0:
		state.sales_bonus += float(ch["sales_perm"])
	if absf(float(ch.get("sales_temp", 0.0))) > 0.001:
		var st_v: float = float(ch["sales_temp"])
		if st_v > 0.0:
			state.temp_sales_boost = maxf(state.temp_sales_boost, st_v)
			state.temp_sales_months = maxi(state.temp_sales_months, 4)
		else:
			state.temp_sales_boost = st_v
			state.temp_sales_months = 4
	if int(ch.get("loyalty_all", 0)) != 0:
		var dl: int = int(ch["loyalty_all"])
		for m in state.staff:
			m["loyalty"] = clampi(int(m.get("loyalty", 75)) + dl, 10, 100)
	state.pending_era_event = {}
	if bridge_debt > 0:
		return {"ok": true, "msg": "【%s】已启动应急过桥贷 %s 渡过资金缺口，决策落地生效！" % [title, ThemeFactory.fmt_compact_money(bridge_debt)]}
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


static func evaluate_annual_awards(state: GameState, data: DataLoader, events: Array) -> void:
	# 每年 12 月举办“中关村年度科技峰会评奖”，赋予长线经营极强仪式感与荣誉目标
	if state.month != 12:
		return
	var yr: int = state.year
	for existing in state.annual_awards:
		if int(existing.get("year", 0)) == yr:
			return

	var won_titles: Array = []
	var bonus_cash: int = 0
	var bonus_rep: int = 0

	# 1. 年度最佳自研科技奖
	var best_own: Dictionary = {}
	for op in state.own_products:
		if int(op.get("weighted_score", 0)) >= 75 and int(op.get("weighted_score", 0)) > int(best_own.get("weighted_score", 0)):
			best_own = op
	if not best_own.is_empty():
		won_titles.append("年度最佳自研科技奖（%s）" % String(best_own["name"]))
		bonus_cash += 30000
		bonus_rep += 4

	# 2. 中关村最佳雇主奖
	if state.staff.size() >= 3:
		var loy_sum: int = 0
		for m in state.staff:
			loy_sum += int(m.get("loyalty", 75))
		if float(loy_sum) / float(state.staff.size()) >= 80.0:
			won_titles.append("中关村最佳雇主奖")
			bonus_rep += 2
			for m2 in state.staff:
				m2["loyalty"] = mini(100, int(m2.get("loyalty", 75)) + 5)
				m2["affection"] = mini(100, int(m2.get("affection", 40)) + 6)

	# 3. 中关村商业领航者奖（跻身全村 31 强前三或已完成 IPO）
	var rk: Dictionary = RivalAiSim.company_rankings(state, data)
	var my_rank: int = int(rk.get("player_rank", 31))
	if my_rank <= 3 or state.ipo_completed:
		won_titles.append("中关村商业领航者（全村第 %d 名）" % my_rank)
		bonus_cash += 25000
		bonus_rep += 4
	elif state.total_revenue >= 250000 and won_titles.is_empty():
		won_titles.append("中关村年度新锐成长奖")
		bonus_cash += 15000
		bonus_rep += 2

	if won_titles.is_empty():
		return

	state.cash += bonus_cash
	state.reputation = mini(100, state.reputation + bonus_rep)
	var rec: Dictionary = {
		"year": yr,
		"awards": won_titles,
		"rank": my_rank,
		"bonus_cash": bonus_cash,
	}
	state.annual_awards.insert(0, rec)
	if state.annual_awards.size() > 20:
		state.annual_awards.resize(20)

	events.append({
		"type": "annual_award",
		"room": "boss",
		"title": "%d 年度中关村峰会大奖" % yr,
		"amount": bonus_cash,
		"text": "荣膺【%s】！峰会颁发奖金 ¥%d、声望 +%d（当前全村排名第 %d 名）！" % ["、".join(won_titles), bonus_cash, bonus_rep, my_rank],
	})


static func evaluate_final_score(state: GameState, data: DataLoader) -> Dictionary:
	var nw: int = state.net_worth(data)
	var score: int = 0
	# 平衡四大维度权重：净资产(38) + 里程碑(30) + 自研实业(20) + IPO(10) + 声望(10)，杜绝零自研也能轻松 SSS
	score += mini(38, int(round(log(maxf(10000.0, float(maxi(10000, nw)))) / log(10.0) * 4.4)))
	score += mini(30, state.achieved_milestones.size() * 3)
	var total_own_hist: int = maxi(state.own_products.size(), state.total_own_products_launched)
	score += mini(20, total_own_hist * 3)
	score += 10 if state.ipo_completed else 0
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
		"own_products": total_own_hist,
		"milestones_done": state.achieved_milestones.size(),
		"milestones_total": data.milestones.size(),
		"ipo": state.ipo_completed,
		"years_played": clampi(state.year - 1984 + (1 if state.month >= 12 else 0), 1, 43),
	}
