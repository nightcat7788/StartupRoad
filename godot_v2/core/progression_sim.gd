class_name ProgressionSim
extends RefCounted


const FEATURE_META: Dictionary = {
	"research": {"name": "研发中心", "hint": "1984年04月 或 招募首位研发人才后解锁"},
	"rivalry": {"name": "商战外交", "hint": "1985年04月 或 声望达到 24 / 首款自研上市后解锁"},
	"factory": {"name": "生产工厂", "hint": "1986年01月 或 立项首款硬件 / 租建工业基地后解锁"},
	"espionage_law": {"name": "商战暗战与法务", "hint": "1987年03月【中关村版权暗战】事件后解锁"},
	"stock_market": {"name": "科创股市", "hint": "1990年12月【沪深交易所鸣锣开市】后解锁"},
	"ipo": {"name": "企业 IPO 上市", "hint": "1992年04月【南巡春风与股份制改造】后解锁"},
	"ma": {"name": "战略并购 M&A", "hint": "1992年04月 或完成 IPO / 声望达到 45 后解锁"},
	"cat_internet": {"name": "互联网与即时通讯研发", "hint": "2000年01月 互联网与即时通讯赛道解锁"},
	"mega_chain": {"name": "全国连锁数码大卖场", "hint": "2001年01月 中央商办大道与全国渠道扩张"},
	"cat_phone": {"name": "智能手机与移动终端研发", "hint": "2008年01月 智能手机与移动终端赛道解锁"},
	"ecom": {"name": "电商自营与全国分销", "hint": "2010年01月 电商渠道与自研分销网络"},
	"cat_cloud": {"name": "云计算与大数据平台研发", "hint": "2013年01月 云计算与大数据赛道解锁"},
	"xinchuang": {"name": "信创与政企自主生态", "hint": "2018年01月 信创政企合作与自主生态"},
	"cat_ai": {"name": "大模型与 AI 算力研发", "hint": "2020年01月 大模型与智能算力赛道解锁"},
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
			return state.year > 1985 or (state.year == 1985 and state.month >= 4) or state.reputation >= 24 or state.self_developed_product_count() >= 1
		"factory":
			if state.year >= 1986 or EstateSim.total_factory_capacity(state) > 0:
				return true
			for pr_f in state.active_projects:
				if String(pr_f.get("kind", "")) == "hardware":
					return true
			for op_f in state.own_products:
				if String(op_f.get("kind", "")) == "hardware":
					return true
			return false
		"espionage_law":
			return state.year > 1987 or (state.year == 1987 and state.month >= 3)
		"stock_market":
			return state.year > 1990 or (state.year == 1990 and state.month >= 12)
		"ipo":
			return state.year > 1992 or (state.year == 1992 and state.month >= 4)
		"ma":
			return RivalrySim.can_acquire_rivals(state)
		"cat_internet":
			return state.turn_index >= 192
		"mega_chain":
			return state.turn_index >= 204
		"cat_phone":
			return state.turn_index >= 288
		"ecom":
			return state.turn_index >= 312
		"cat_cloud":
			return state.turn_index >= 348
		"xinchuang":
			return state.turn_index >= 408
		"cat_ai":
			return state.turn_index >= 432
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
	for feat in ["research", "rivalry", "factory", "espionage_law", "stock_market", "ipo", "ma", "cat_internet", "mega_chain", "cat_phone", "ecom", "cat_cloud", "xinchuang", "cat_ai"]:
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
				# 同步作用于实体品类市场景气度，避免开市前/无股板块事件空放
				var ck_e: String = str(cat_id)
				if state.category_markets.has(ck_e):
					var rec_e: Dictionary = state.category_markets[ck_e]
					var cur_c_e: int = int(rec_e.get("capacity", 10000))
					var base_c_e: int = maxi(1000, int(rec_e.get("base", 10000)))
					rec_e["capacity"] = clampi(int(round(float(cur_c_e) * (1.0 + boost * 0.45))), int(round(float(base_c_e) * 0.45)), base_c_e * 12)
					rec_e["trend_pct"] = snappedf(float(rec_e.get("trend_pct", 0.0)) + boost * 10.0, 0.1)
					state.category_markets[ck_e] = rec_e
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
	var safe_floor: int = -int(round(120000.0 * EstateSim.era_ops_mult(state.year)))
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
		state.add_debt(bridge_debt, 0.008)
		state.record_ledger("financing_in", bridge_debt)
	else:
		state.cash += c_delta
	var add_ed: int = int(ch.get("debt", 0))
	if add_ed > 0:
		var ed_rate: float = float(ch.get("debt_rate", 0.0045))
		state.add_debt(add_ed, ed_rate)
	var fin_part: int = mini(c_delta, add_ed) if (c_delta > 0 and add_ed > 0) else 0
	var non_op_part: int = c_delta - fin_part
	if fin_part > 0:
		state.record_ledger("financing_in", fin_part)
	if non_op_part != 0:
		state.record_ledger("non_operating", non_op_part)
	state.add_reputation(r_delta)
	var rd_p: float = float(ch.get("rd_perm", 0.0)) + float(ch.get("rd_boost", 0.0))
	if rd_p > 0.0:
		state.rd_bonus = minf(GameState.RD_BONUS_CAP, state.rd_bonus + rd_p)
	if float(ch.get("sales_perm", 0.0)) > 0.0:
		# 与读档端同一上限（GameState.SALES_BONUS_CAP），运行时与存读往返保持对称
		state.sales_bonus = minf(GameState.SALES_BONUS_CAP, state.sales_bonus + float(ch["sales_perm"]))
	if absf(float(ch.get("sales_temp", 0.0))) > 0.001:
		var st_v: float = float(ch["sales_temp"])
		if st_v > 0.0:
			state.temp_sales_boost = maxf(state.temp_sales_boost, st_v)
			state.temp_sales_months = maxi(state.temp_sales_months, 4)
		else:
			# 负向惩罚写入独立槽位并用 minf 合并（取最重的一个），
			# 不再与正向增益共用一格——否则下一次正向 maxf 合并会把惩罚直接抹掉。
			state.temp_sales_penalty = minf(state.temp_sales_penalty, st_v)
			state.temp_sales_penalty_months = 4
	if int(ch.get("loyalty_all", 0)) != 0:
		var dl: int = int(ch["loyalty_all"])
		for m in state.staff:
			m["loyalty"] = clampi(int(m.get("loyalty", 75)) + dl, 10, 100)
	if float(ch.get("rd_progress", 0.0)) > 0.0 and not state.active_projects.is_empty():
		var pr_e: Dictionary = OperationsSim.primary_project(state)
		if not pr_e.is_empty():
			pr_e["progress"] = minf(98.0, float(pr_e.get("progress", 0.0)) + float(ch["rd_progress"]))
	if int(ch.get("rival_rel", 0)) != 0:
		var d_rel: int = int(ch["rival_rel"])
		for rv_e in RivalAiSim.active_rivals(state):
			rv_e["relation"] = clampi(int(rv_e.get("relation", 0)) + d_rel, -100, 100)
	state.pending_era_event = {}
	var ch_short: String = String(ch.get("label", "")).split("（")[0].split("(")[0].strip_edges()
	state.add_chronicle("时代抉择", "面对【%s】，拍板执行「%s」" % [title, ch_short])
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
	var has_patent_lic: bool = not state.active_patent_royalties.is_empty()
	var has_modern_flagship: bool = false
	for op in state.own_products:
		max_score = maxi(max_score, int(op.get("weighted_score", 0)))
		if int(op.get("patent_income_total", 0)) > 0 or not (op.get("patent_licensed_rivals", []) as Array).is_empty():
			has_patent_lic = true
		if int(op.get("category_id", 0)) in [18, 19, 20]:
			has_modern_flagship = true
	var has_partner: bool = false
	for st_p in state.staff:
		if int(st_p.get("affection", 40)) >= 80:
			has_partner = true
			break
	var cur_rank_ms: int = int(RivalAiSim.company_rankings(state, data).get("player_rank", 99))
	if cur_rank_ms == 1 and not state.achieved_milestones.has("ms_village_no1"):
		state.add_chronicle("问鼎中关村", "公司净资产登顶中关村全村财富榜第 1 名，成就一代科技霸主！")

	var conds: Dictionary = {
		"ms_first_team": state.staff.size() >= 2,
		"ms_first_product": state.self_developed_product_count() >= 1,
		"ms_million_club": nw >= 1000000,
		"ms_own_tower": has_owned_tower,
		"ms_ace_product": max_score >= 85,
		"ms_stock_profit": state.stock_realized_profit >= 100000,
		"ms_spy_law": (state.spy_ops_done >= 1 or state.lawsuits_won >= 1),
		"ms_ipo": state.ipo_completed,
		"ms_ten_million": nw >= 10000000,
		"ms_empire": (nw >= 100000000 or state.completed_43_years),
		"ms_oem_master": state.total_oem_profit >= 100000,
		"ms_patent_lord": has_patent_lic,
		"ms_ma_tycoon": state.ma_deals_done >= 1,
		"ms_founding_partner": has_partner,
		"ms_village_no1": cur_rank_ms == 1,
		"ms_modern_flagship": has_modern_flagship,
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
			state.record_ledger("non_operating", rc)
			state.add_reputation(rr)
			state.add_chronicle("里程碑", "达成创业里程碑【%s】（%s）" % [String(ms.get("title", "")), String(ms.get("desc", ""))])
			events.append({
				"type": "milestone_reached",
				"room": "boss",
				"title": "成就里程碑 · %s" % String(ms.get("title", "")),
				"amount": rc,
				"text": "达成【%s】！奖励资金 ¥%d、声望 %s！" % [String(ms.get("title", "")), rc, GameState.fmt_rep_delta(state.rep_last_delta)],
			})
	check_era_quests(state, data, events)


static func check_era_quests(state: GameState, data: DataLoader, events: Array) -> void:
	var v28_quests_active: bool = data != null and not data.era_quests.is_empty()
	for q in GuideSteps.era_quests(state, data):
		var qid: String = String(q.get("id", ""))
		if state.start_year > int(q.get("end_year", 2026)):
			continue
		if int(q.get("unlock_year", 1984)) > state.year or state.completed_era_quests.has(qid):
			continue
		if bool(q.get("done", false)):
			state.completed_era_quests[qid] = state.date_string()
			# V2.8 启用 QuestSim 四时代目标链时仅同步旧版完成键以兼容旧查询，声望、编年史与弹窗统一归口 QuestSim。
			if v28_quests_active:
				continue
			var rr: int = int(q.get("reward_rep", 2))
			state.add_reputation(rr)
			var honor: String = String(q.get("honor_title", ""))
			state.add_chronicle("时代主线", "完成【%s · %s】，获颁称号「%s」" % [String(q.get("era_label", "")), String(q.get("title", "")), honor])
			events.append({
				"type": "era_quest_done",
				"room": "boss",
				"title": "时代主线达成 · %s" % String(q.get("title", "")),
				"text": "完成【%s】主线目标！获颁称号「%s」、声望 %s！" % [String(q.get("era_label", "")), honor, GameState.fmt_rep_delta(state.rep_last_delta)],
			})


static func annual_award_thresholds(yr: int) -> Dictionary:
	return {
		"score_bar": clampi(75 + (yr - 1984) / 5, 75, 84),
		"min_emp": 3 if yr < 1995 else (5 if yr < 2008 else 8),
	}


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
	var era_m: float = EstateSim.era_ops_mult(yr)
	var thr: Dictionary = annual_award_thresholds(yr)
	var score_bar: int = int(thr["score_bar"])

	# 1. 年度最佳自研科技奖（评分门槛与奖金随年代动态提升）
	var best_own: Dictionary = {}
	for op in state.own_products:
		if int(op.get("weighted_score", 0)) >= score_bar and int(op.get("weighted_score", 0)) > int(best_own.get("weighted_score", 0)):
			best_own = op
	if not best_own.is_empty():
		won_titles.append("年度最佳自研科技奖（%s）" % String(best_own["name"]))
		bonus_cash += int(round(30000.0 * era_m / 1000.0)) * 1000
		bonus_rep += 4

	# 2. 中关村最佳雇主奖
	var min_emp: int = int(thr["min_emp"])
	if state.staff.size() >= min_emp:
		var loy_sum: int = 0
		for m in state.staff:
			loy_sum += int(m.get("loyalty", 75))
		if float(loy_sum) / float(state.staff.size()) >= 80.0:
			won_titles.append("中关村最佳雇主奖")
			bonus_rep += 2
			for m2 in state.staff:
				m2["loyalty"] = mini(100, int(m2.get("loyalty", 75)) + 5)
				m2["affection"] = mini(100, int(m2.get("affection", 40)) + 6)

	# 3. 中关村商业领航者奖（跻身全村前三或已完成 IPO）
	var rk: Dictionary = RivalAiSim.company_rankings(state, data)
	var my_rank: int = int(rk.get("player_rank", 31))
	if my_rank <= 3 or state.ipo_completed:
		won_titles.append("中关村商业领航者（全村第 %d 名）" % my_rank)
		bonus_cash += int(round(25000.0 * era_m / 1000.0)) * 1000
		bonus_rep += 4
	elif state.total_revenue >= int(round(250000.0 * era_m)) and won_titles.is_empty():
		won_titles.append("中关村年度新锐成长奖")
		bonus_cash += int(round(15000.0 * era_m / 1000.0)) * 1000
		bonus_rep += 2

	if won_titles.is_empty():
		return

	state.cash += bonus_cash
	# 年度峰会奖金属偶发非经营流入（刻意不进 other_operating_rev，避免抬高股价估值）
	state.record_ledger("non_operating", bonus_cash)
	state.add_reputation(bonus_rep)
	var rec: Dictionary = {
		"year": yr,
		"awards": won_titles,
		"rank": my_rank,
		"bonus_cash": bonus_cash,
	}
	state.annual_awards.insert(0, rec)
	if state.annual_awards.size() > 20:
		state.annual_awards.resize(20)
	state.add_chronicle("峰会荣誉", "%d 年度中关村科技峰会荣膺【%s】（全村第 %d 名）" % [yr, "、".join(won_titles), my_rank])

	events.append({
		"type": "annual_award",
		"room": "boss",
		"award_year": yr,
		"title": "%d 年度中关村峰会大奖" % yr,
		"amount": bonus_cash,
		"text": "荣膺【%s】！峰会颁发奖金 ¥%d、声望 %s（当前全村排名第 %d 名）！" % ["、".join(won_titles), bonus_cash, GameState.fmt_rep_delta(state.rep_last_delta), my_rank],
	})


static func milestone_score(done_count: int) -> int:
	# 前 8 项每项 2 分（16 分），第 9–16 项高难目标均分剩余 10 分（满 16 项封顶 26 分），消除第 9 项后零边际加分
	var n: int = clampi(done_count, 0, 16)
	if n <= 8:
		return n * 2
	return mini(26, 16 + int(round(float(n - 8) * 10.0 / 8.0)))


# 终局评级阈值。满分 104（净资产 34 + 里程碑 26 + 自研 18 + IPO 8 + 声望 8 + 生态 10）。
# 标定依据（tests/grade_distribution_probe.gd 实测 43 年长跑）：
#   · 只做主业（basic：代理+自研+IPO，不并购不升设施）稳定 92 分 → 落 S（海淀科技领军巨头）
#   · 升满三部门设施（partial）稳定 96–97 分 → 落 SS（中关村传奇教父）
#   · 全力 bot（full：并购 + 设施 + 峰会）可达 100–101 分 → SSS（中国科技时代缔造者）
# 改阈值前必须先跑 grade_distribution_probe.gd 重取分布，不要凭感觉调。
const GRADE_SSS: int = 100
const GRADE_SS: int = 94
const GRADE_S: int = 80
const GRADE_A: int = 62
const GRADE_B: int = 44

# 终局综合得分上限（净资产 34 + 里程碑 26 + 自研 18 + IPO 8 + 声望 8 + 生态 10）。
# UI 展示「得分 / SCORE_MAX」必须读这个常量，不要硬编码 100。
const SCORE_MAX: int = 104

# 破产局的得分折算系数。破产只代表现金断裂，地产、库存、股票与已完成的里程碑
# 都真实存在，所以 score 不清零；但这些资产要打折变现、经营也已中断，
# 不折算会出现「97 分 + 评级 D」这种自相矛盾的展示（实测 full bot 跑出 97 分）。
# 0.5 让破产局分数落在 D 评级应有的量级，同时保留破产局之间的相对次序。
const BANKRUPT_SCORE_RATIO: float = 0.5


static func evaluate_final_score(state: GameState, data: DataLoader) -> Dictionary:
	var nw: int = state.net_worth(data)
	var score: int = 0
	# 平衡多维度权重：净资产(20+14) + 里程碑(26) + 自研实业(18) + IPO(8) + 声望(8) + 生态(10)
	var nw_absolute: int = mini(20, int(round(log(maxf(10000.0, float(maxi(10000, nw)))) / log(10.0) * 2.5)))
	var rank_info: Dictionary = RivalAiSim.company_rankings(state, data)
	var rank_n: int = maxi(2, int(rank_info.get("total", 2)))
	var player_rank: int = clampi(int(rank_info.get("player_rank", rank_n)), 1, rank_n)
	var nw_rank: int = int(round(14.0 * float(rank_n - player_rank) / float(rank_n - 1)))
	var nw_pts: int = nw_absolute + nw_rank
	score += nw_pts
	var ms_pts: int = milestone_score(state.achieved_milestones.size())
	score += ms_pts
	var total_own_hist: int = state.self_developed_product_count()
	# 自研计分口径（数值优化 A · 方案 A2）：累计自研数 × 1 + 精品数 × 2，上限 18 分。
	# 累计自研数用历史累计口径（含已退市品）；精品数用 state.total_premium_products，
	# 即历史上 weighted_score ≥ 80 的自研品累计数（含已退市品与后期精装跨过 80 分的品）。
	var own_raw: int = mini(18, total_own_hist + state.total_premium_products * 2)
	var own_era_cap: int = 18 if state.completed_43_years else clampi(7 + int(round(float(state.year - 2010) * 0.6875)), 2, 18)
	var own_score: int = mini(own_raw, own_era_cap)
	score += own_score
	var ipo_pts: int = 8 if state.ipo_completed else 0
	score += ipo_pts
	var rep_pts: int = mini(8, int(round(float(state.reputation) * 0.08)))
	score += rep_pts
	var fac_sum: int = EstateSim.facility_level(state, "lab") + EstateSim.facility_level(state, "sales") + EstateSim.facility_level(state, "mgmt")
	var eco_pts: int = mini(10, state.ma_deals_done * 3 + mini(4, fac_sum / 2) + mini(3, state.annual_awards.size() / 2) + (1 if state.total_oem_profit >= 100000 else 0))
	score += eco_pts
	# 破产局的分数按 BANKRUPT_SCORE_RATIO 折算：分项都真实发生过，但经营中断、
	# 资产需打折变现，不折算会出现「97 分 + 评级 D」的自相矛盾展示。
	var raw_score: int = score
	if state.bankrupt:
		score = int(floor(float(score) * BANKRUPT_SCORE_RATIO))

	var grade: String = "C"
	var rank_title: String = "中关村拓荒行者"
	var comment: String = "你亲历了中关村电子一条街的风云变幻，留下了宝贵的创业足迹。"
	if state.bankrupt:
		grade = "D"
		rank_title = "折戟商海的追梦人"
		comment = "资金链的残酷考验让你遗憾止步，但中关村永远欢迎东山再起的创业者。"
	elif score >= GRADE_SSS:
		grade = "SSS"
		rank_title = "中国科技时代缔造者"
		comment = "从 1984 年中关村一间写字楼起步，你横跨 PC、互联网、移动互联与 AI 算力四代浪潮，铸就了载入史册的科技帝国！"
	elif score >= GRADE_SS:
		grade = "SS"
		rank_title = "中关村传奇教父"
		comment = "实业自研与资本运作双轮驱动，敲钟上市并打造多款现象级产品，你的名字已镌刻在中关村名人堂！"
	elif score >= GRADE_S:
		grade = "S"
		rank_title = "海淀科技领军巨头"
		comment = "稳扎稳打跨越时代周期，拥有强大的研发团队与地标资产，是一方科技霸主。"
	elif score >= GRADE_A:
		grade = "A"
		rank_title = "中关村实力实业家"
		comment = "经营稳健、盈利丰厚，在中关村激烈商战中站稳了脚跟。"
	elif score >= GRADE_B:
		grade = "B"
		rank_title = "中关村成长创业者"
		comment = "已经建立起健康的业务与团队，再多布局自研与资本市场即可实现跨越！"

	# 动态计算商业流派称号与专属终局评语，赋予多周目差异化叙事成就感
	var owned_towers: int = 0
	for s_e in state.owned_sites:
		if String(s_e.get("mode", "")) == "owned":
			owned_towers += 1
	var patent_total: int = state.total_patent_income
	var pat_active_sum: int = 0
	var high_q_cnt: int = 0
	for op_e in state.own_products:
		pat_active_sum += int(op_e.get("patent_income_total", 0))
		if int(op_e.get("weighted_score", 0)) >= 82:
			high_q_cnt += 1
	patent_total = maxi(patent_total, pat_active_sum)
	var archetype_tag: String = "稳健开拓派"
	var epilogue: String = ""
	if state.bankrupt:
		archetype_tag = "商海折戟者"
		epilogue = "中关村不以一次成败论英雄，复盘现金流与节奏即可再战 1984。"
	elif state.ipo_completed and total_own_hist >= 3 and owned_towers >= 2 and state.ma_deals_done >= 1:
		archetype_tag = "全能科技帝国"
		epilogue = "自研产品、地标产权、资本上市与并购整合四轮齐驱，成就教科书级中关村传奇！"
	elif state.ma_deals_done >= 2:
		archetype_tag = "产业并购巨擘"
		epilogue = "累计完成 %d 场重磅战略并购，整合中关村半壁江山，堪称资本与实业并重的整合大师！" % state.ma_deals_done
	elif state.stock_realized_profit >= 3000000:
		archetype_tag = "科创股海奇才"
		epilogue = "在科创股市累计落袋 %s，精准踩中中国科技股时代周期，以资本反哺实业扩张！" % ThemeFactory.fmt_compact_money(state.stock_realized_profit)
	elif total_own_hist >= 3 or high_q_cnt >= 2 or patent_total >= 100000:
		archetype_tag = "硬核自研宗师"
		epilogue = "坚持自主知识产权立身，累计发布 %d 款自研力作（专利授权创收 %s），用硬技术赢得全国尊重！" % [total_own_hist, ThemeFactory.fmt_compact_money(patent_total)]
	elif owned_towers >= 3:
		archetype_tag = "海淀地产霸主"
		epilogue = "坐拥 %d 座中关村自有产权大厦与自建地标，见证海淀地价百倍跃升，基业稳如磐石！" % owned_towers
	elif state.total_oem_profit >= 200000 and EstateSim.total_factory_capacity(state) > 0:
		archetype_tag = "中国制造实业家"
		epilogue = "深耕自有硬件产线与 OEM 制造基地（代工创利 %s），铸就扎实硬科技产业链护城河！" % ThemeFactory.fmt_compact_money(state.total_oem_profit)
	else:
		archetype_tag = "中关村渠道能手"
		epilogue = "依托敏锐的市场嗅觉与高效卖场周转，在时代浪潮中走出一条务实稳健的商业之路。"

	if not state.bankrupt:
		var origin_tail: String = ""
		match state.protagonist_id:
			"heir":
				origin_tail = "昔日归国投资人已将海外视野化作扎根海淀的百年实业根基。"
			"speculator":
				origin_tail = "当年南下搏击风口的大胆实业家，最终在中关村完成了从商贸到硬科技的华丽蜕变。"
			"tsinghua":
				origin_tail = "辞别部委机关投身中关村的技术才女，用一行行自主代码写就了中国软件的骄傲。"
			"researcher":
				origin_tail = "当年愤然辞职的院所骨干，以独立专利与硬核研发向整个时代证明了技术人的远见。"
			"comeback":
				origin_tail = "背负十万旧债背水一战的老商海，终以信用与魄力在中关村完成了荡气回肠的东山再起！"
		if not origin_tail.is_empty():
			epilogue += "\n" + origin_tail

	return {
		"score": score,
		"raw_score": raw_score,
		"score_max": SCORE_MAX,
		"grade": grade,
		"rank_title": rank_title,
		"archetype_tag": archetype_tag,
		"epilogue": epilogue,
		"comment": comment,
		"net_worth": nw,
		"peak_net_worth": maxi(nw, state.peak_net_worth),
		"total_revenue": state.total_revenue,
		"own_products": total_own_hist,
		"premium_products": state.total_premium_products,
		"nw_absolute": nw_absolute,
		"nw_rank": nw_rank,
		"own_score": own_score,
		"owned_towers": owned_towers,
		"ma_deals": state.ma_deals_done,
		"patent_income": patent_total,
		"stock_profit": state.stock_realized_profit,
		"milestones_done": state.achieved_milestones.size(),
		"milestones_total": data.milestones.size(),
		"ipo": state.ipo_completed,
		"ipo_year": state.ipo_year if state.ipo_year > 0 else (state.year if state.ipo_completed else 0),
		"years_played": maxi(1, state.year - state.start_year + (1 if state.month >= 12 else 0)),
		"breakdown": [
			{
				"id": "net_worth",
				"title": "净资产绝对值+排名",
				"subtitle": "净资产 %s · 排名 %d/%d" % [ThemeFactory.fmt_compact_money(nw), player_rank, rank_n],
				"score": nw_pts,
				"max": 34,
			},
			{
				"id": "milestones",
				"title": "时代里程碑",
				"subtitle": "已达成 %d / %d 项时代印记" % [state.achieved_milestones.size(), data.milestones.size()],
				"score": ms_pts,
				"max": 26,
			},
			{
				"id": "own_rd",
				"title": "自研实业与精品",
				"subtitle": "累计自研 %d 款 · 精品 %d 款" % [total_own_hist, state.total_premium_products],
				"score": own_score,
				"max": 18,
			},
			{
				"id": "ipo",
				"title": "敲钟上市IPO",
				"subtitle": ("已成功敲钟上市 (%d年)" % (state.ipo_year if state.ipo_year > 0 else state.year)) if state.ipo_completed else "尚未完成主板敲钟上市",
				"score": ipo_pts,
				"max": 8,
			},
			{
				"id": "reputation",
				"title": "企业声望",
				"subtitle": "当前行业声望 %d / 100" % state.reputation,
				"score": rep_pts,
				"max": 8,
			},
			{
				"id": "ecosystem",
				"title": "并购与制造生态",
				"subtitle": "战略并购 %d 家 · 设施总级 %d · 峰会大奖 %d" % [state.ma_deals_done, fac_sum, state.annual_awards.size()],
				"score": eco_pts,
				"max": 10,
			},
		],
	}
