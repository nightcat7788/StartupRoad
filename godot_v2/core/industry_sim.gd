class_name IndustrySim
extends RefCounted

# Phase A 中期规则引擎：
# - A1-a 行业标准之战（1997.03 / 2003.06 / 2012.03 / 2019.09）
# - A1-b 技术断崖抉择（11->0 / 8->13 / 12->17 / 10->18 / 13->19）
# - A1-c 资本寒冬洗牌（2001 / 2008 / 2022 年 3 月）
# - 统一事件动作分发 apply_choice_action（std_* / cliff_* / winter_* / liquidity_*）
# - 月报幕与商战面板聚合查询 active_summary

const STANDARD_WAR_DEFS: Array = [
	{
		"id": "std_1997",
		"year": 1997,
		"month": 3,
		# 争夺品类必须在开战当年有产品可售，否则玩家在赛道无在售自研、该局必输。
		# 原 cat11 汉卡/排版卡 1995-12 已退市，1997-03 换成当时在售 5 款的 cat16 CPU 芯片与整机。
		"cats": [0, 3, 16],
		"name": "中文信息处理平台标准",
		"base_fund": 180000,
		"desc": "中文视窗化与办公工具全面换代之际，中关村各大厂商围绕国产处理器指令集、中文编码与办公文件格式展开行业标准争夺战。",
	},
	{
		"id": "std_2003",
		"year": 2003,
		"month": 6,
		"cats": [17, 12],
		"name": "即时通讯与移动互联协议",
		"base_fund": 220000,
		"desc": "宽带普及引爆即时通讯与网络接入大潮，谁主导底层通信协议与互联标准，谁就能在未来八年收取全行业生态授权红利。",
	},
	{
		"id": "std_2012",
		# 开战时点必须晚于争夺品类的首款上市：cat19 云计算首个产品 turn 354（2013-07），
		# 原定 2012-03 早于赛道起跑 16 个月，玩家在 cat19 无在售自研、prod_pts 恒 0。
		"year": 2013,
		"month": 9,
		"cats": [18, 19],
		"name": "移动云生态开放架构",
		"base_fund": 260000,
		"desc": "智能手机与云计算正重构产业底座，行业联盟正在遴选新一代移动云开放架构与终端互联标准。",
	},
	{
		"id": "std_2019",
		# cat20 大模型首个产品 turn 432（2020-01），原定 2019-09 早于赛道起跑 4 个月。
		"year": 2020,
		"month": 3,
		"cats": [19, 20],
		"name": "国产大模型与智算互联",
		"base_fund": 320000,
		"desc": "国产智算集群与大模型生态进入定标窗口期，算力互联协议与云端框架标准将决定未来十年的产业话语权。",
	},
]

const WINTER_YEARS: Array[int] = [2001, 2008, 2022]
const STANDARD_WAR_DURATION: int = 12
const STANDARD_HOLD_DURATION: int = 96
const STANDARD_ROYALTY_RATE: float = 0.04
const STANDARD_LOSER_DURATION: int = 36
const STANDARD_LOSER_DEMAND_DURATION: int = 24
const CLIFF_SUCCESS_WINDOW: int = 24
const CLIFF_BUYOUT_DURATION: int = 6
const WINTER_DISTRESS_DURATION: int = 6

# L1 · 平台开放生态（2014+）
const ECOSYSTEM_UNLOCK_YEAR: int = 2014
const ECOSYSTEM_TIERS: Array = [
	{
		"level": 1,
		"name": "开放 SDK 接口",
		"unlock_year": 2014,
		"req_rep": 55,
		"req_own_high": 1,
		"req_own_score": 75,
		"req_devs": 0,
		"base_cost": 180000,
		"maint_base": 14000,
		"shield": 0.06,
		"dev_cap": 360,
		"seed_devs": 50,
		"rev_per_dev": 1000,
		"rep_reward": 3,
		"desc": "向第三方开放核心产品 SDK 与 API 文档，自研需求与商战护城河 +6%，初步吸引外部开发者入驻。",
	},
	{
		"level": 2,
		"name": "云应用市场",
		"unlock_year": 2016,
		"req_rep": 68,
		"req_own_high": 2,
		"req_own_score": 78,
		"req_devs": 60,
		"base_cost": 360000,
		"maint_base": 28000,
		"shield": 0.12,
		"dev_cap": 1200,
		"seed_devs": 80,
		"rev_per_dev": 1400,
		"rep_reward": 4,
		"desc": "上线云端应用市场与生态分成体系，自研需求与商战护城河 +12%，开发者规模与分成收入跃升。",
	},
	{
		"level": 3,
		"name": "生态底座标准",
		"unlock_year": 2019,
		"req_rep": 78,
		"req_own_high": 3,
		"req_own_score": 82,
		"req_devs": 220,
		"base_cost": 650000,
		"maint_base": 50000,
		"shield": 0.18,
		"dev_cap": 3200,
		"seed_devs": 180,
		"rev_per_dev": 1900,
		"rep_reward": 5,
		"desc": "成为全行业默认开放平台底座，自研需求与商战护城河 +18%，构筑长期生态分成与壁垒。",
	},
]

# L2 · 全球化出海远征（2016+）
const OVERSEAS_REGIONS: Array = [
	{
		"id": "sea",
		"name": "东南亚新兴市场",
		"short_name": "东南亚",
		"unlock_year": 2016,
		"req_rep": 58,
		"req_own_count": 1,
		"req_own_score": 75,
		"base_cost": 66000,
		"maint_base": 9000,
		"margin_rate": 0.14,
		"tariff_risk": 0.08,
		"vol_lo": 0.88,
		"vol_hi": 1.18,
		"favored_cats": [2, 7, 9, 15, 17, 18],
		"affinity_hint": "偏消费硬件 / 智能手机 / 互联网应用",
		"rep_reward": 3,
		"desc": "一步到位开通全球贸易【东南亚品牌直营驻地 + 海外仓】（已通出口仅补差价），享受满额市场容量与保税减费。",
	},
	{
		"id": "eu",
		"name": "欧洲合规市场",
		"short_name": "欧洲",
		"unlock_year": 2018,
		"req_rep": 70,
		"req_own_count": 2,
		"req_own_score": 80,
		"base_cost": 113000,
		"maint_base": 18000,
		"margin_rate": 0.18,
		"tariff_risk": 0.12,
		"vol_lo": 0.84,
		"vol_hi": 1.16,
		"favored_cats": [0, 1, 3, 5, 6, 17, 19],
		"affinity_hint": "偏企业软件 / 系统工具 / 云计算合规",
		"rep_reward": 4,
		"desc": "一步到位开通全球贸易【欧洲品牌直营驻地 + 海外仓】（已通出口仅补差价），解锁高溢价品牌容量与零晚到仓配。",
	},
	{
		"id": "na",
		"name": "北美核心市场",
		"short_name": "北美",
		"unlock_year": 2020,
		"req_rep": 80,
		"req_own_count": 3,
		"req_own_score": 84,
		"base_cost": 143000,
		"maint_base": 26000,
		"margin_rate": 0.24,
		"tariff_risk": 0.20,
		"vol_lo": 0.76,
		"vol_hi": 1.26,
		"favored_cats": [6, 16, 19, 20],
		"affinity_hint": "偏 ≥82 分旗舰 / 芯片 / 云计算 / AI 算力",
		"rep_reward": 5,
		"desc": "一步到位开通全球贸易【北美品牌直营驻地 + 海外仓】（已通出口仅补差价），拉满全球最高溢价节点容量。",
	},
]


# L3 · 后期战略产业奇观（2016+ 亿级现金回收池与 3D 天际线升阶，按当代重置造价 80% 计入实业净资产）
const WONDER_ASSET_BOOK_RATIO: float = 0.80
const WONDER_DEFS: Array = [
	{
		"id": "chip_fab",
		"name": "国产先进芯片产线",
		"short_name": "先进芯片产线",
		"unlock_year": 2016,
		"req_rep": 70,
		"base_cost": 6500000,
		"maint_base": 23000,
		"rep_reward": 6,
		"effect_summary": "硬件制造成本 -10% · 自有工厂产能 +20% · 80%保值计入净资产 · 终局评分 +2",
		"desc": "投建自主可控先进制程晶圆产线，彻底摆脱外部卡脖子，重塑硬件成本壁垒。",
	},
	{
		"id": "ai_compute",
		"name": "超算大模型基地",
		"short_name": "超算大模型基地",
		"unlock_year": 2019,
		"req_rep": 78,
		"base_cost": 8500000,
		"maint_base": 31000,
		"rep_reward": 6,
		"effect_summary": "全司研发提速 +15% · 自研品质 +2 · 生态容量 +25% · 80%保值计入净资产 · 终局评分 +2",
		"desc": "兴建万卡智算集群与基础模型底座中心，为全产品矩阵注入代际研发加速度。",
	},
	{
		"id": "global_hq",
		"name": "全球科创地标总部",
		"short_name": "全球地标总部",
		"unlock_year": 2021,
		"req_rep": 84,
		"base_cost": 12000000,
		"maint_base": 40000,
		"rep_reward": 8,
		"effect_summary": "全线自研需求 +10% · 海外毛利率 +12% · 80%保值计入净资产 · 终局评分 +2",
		"desc": "在中关村中轴线落成全球研发与指挥中心，点亮金冠天际线并引领出海远征。",
	},
]


# ---------- 兼容独立工作区与合入后的 GameState 字段安全读写 ----------

static func _get_arr(state: GameState, prop: StringName) -> Array:
	if state == null:
		return []
	var raw: Variant = state.get(prop)
	if raw is Array:
		return raw as Array
	if state.has_meta(prop):
		var m: Variant = state.get_meta(prop)
		if m is Array:
			return m as Array
	var empty: Array = []
	state.set_meta(prop, empty)
	return empty


static func _set_arr(state: GameState, prop: StringName, val: Array) -> void:
	if state == null:
		return
	if state.get(prop) != null:
		state.set(prop, val)
	else:
		state.set_meta(prop, val)


static func _get_dict(state: GameState, prop: StringName) -> Dictionary:
	if state == null:
		return {}
	var raw: Variant = state.get(prop)
	if raw is Dictionary:
		return raw as Dictionary
	if state.has_meta(prop):
		var m: Variant = state.get_meta(prop)
		if m is Dictionary:
			return m as Dictionary
	var empty: Dictionary = {}
	state.set_meta(prop, empty)
	return empty


static func _set_dict(state: GameState, prop: StringName, val: Dictionary) -> void:
	if state == null:
		return
	if state.get(prop) != null:
		state.set(prop, val)
	else:
		state.set_meta(prop, val)


static func _get_int(state: GameState, prop: StringName, fallback: int = 0) -> int:
	if state == null:
		return fallback
	var raw: Variant = state.get(prop)
	if raw != null:
		return int(raw)
	if state.has_meta(prop):
		return int(state.get_meta(prop))
	return fallback


static func _set_int(state: GameState, prop: StringName, val: int) -> void:
	if state == null:
		return
	if state.get(prop) != null:
		state.set(prop, val)
	else:
		state.set_meta(prop, val)


static func get_standard_wars(state: GameState) -> Array:
	return _get_arr(state, &"standard_wars")


static func get_standards_held(state: GameState) -> Array:
	return _get_arr(state, &"standards_held")


static func get_cliff_decisions(state: GameState) -> Dictionary:
	return _get_dict(state, &"cliff_decisions")


static func get_cliff_buyout_discounts(state: GameState) -> Dictionary:
	return _get_dict(state, &"cliff_buyout_discounts")


static func get_winter_distressed_rivals(state: GameState) -> Dictionary:
	return _get_dict(state, &"winter_distressed_rivals")


static func get_winter_credit_penalty_year(state: GameState) -> int:
	return _get_int(state, &"winter_credit_penalty_year", 0)


static func _std_war_mult(state: GameState) -> float:
	if state == null:
		return 1.0
	var b: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	return maxf(0.5, float(b.get("std_war_mult", 1.0)))


static func recent_avg_gross_profit(state: GameState) -> int:
	if state == null:
		return 0
	var n: int = mini(3, state.history.size())
	if n > 0:
		var total: int = 0
		for i in range(state.history.size() - n, state.history.size()):
			var rec: Dictionary = state.history[i] as Dictionary
			total += maxi(0, int(rec.get("gross_profit", 0)))
		var avg_h: int = int(round(float(total) / float(n)))
		if avg_h > 0:
			return avg_h
	return maxi(0, int(state.last_turn_breakdown.get("gross_profit", 0)))


static func estimate_alliance_fund(state: GameState, base_fund: int) -> int:
	if state == null:
		return maxi(50000, base_fund)
	var econ_m: float = EstateSim.era_economy_mult(state.year)
	var gp3: int = recent_avg_gross_profit(state)
	var lo: int = maxi(50000, int(round(0.5 * float(base_fund) * econ_m / 10000.0)) * 10000)
	var hi: int = int(round(0.25 * float(maxi(0, state.cash)) / 10000.0)) * 10000
	if hi < lo:
		return lo
	var raw_f: int = int(round(float(maxi(0, 3 * gp3)) / 10000.0)) * 10000
	return clampi(raw_f, lo, hi)


static func _category_names_str(data: DataLoader, cats: Array) -> String:
	var names: PackedStringArray = PackedStringArray()
	for cid_v in cats:
		var cid: int = int(cid_v)
		var c: Dictionary = data.categories_by_id.get(cid, {}) if data != null else {}
		var nm: String = String(c.get("name", "赛道#%d" % cid))
		names.append(nm.split("/")[0].strip_edges())
	return " / ".join(names)


static func _median_rival_cash(active_rvs: Array) -> int:
	if active_rvs.is_empty():
		return 200000
	var vals: Array[int] = []
	for rv in active_rvs:
		vals.append(maxi(1, int((rv as Dictionary).get("cash", 200000))))
	vals.sort()
	var mid: int = vals.size() / 2
	if vals.size() % 2 == 1:
		return vals[mid]
	return (vals[mid - 1] + vals[mid]) / 2


static func _has_war_id(wars: Array, wid: String) -> bool:
	for w in wars:
		if String((w as Dictionary).get("id", "")) == wid:
			return true
	return false


static func _has_cat(cats: Array, cid: int) -> bool:
	for v in cats:
		if int(v) == cid:
			return true
	return false


# ---------- 月度统一推进入口（由 TurnEngine.advance_month 在友商演化后调用） ----------

static func step_monthly(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	if state == null:
		return
	var eff_data: DataLoader = EstateSim.resolve_data(data)
	var eff_rng: RandomNumberGenerator = rng
	if eff_rng == null:
		eff_rng = RandomNumberGenerator.new()
		eff_rng.seed = state.rng_seed + state.turn_index * 6131 + 29

	# 1. 推进进行中的行业标准之战 & 结算已持标的月度授权费
	_step_active_standard_wars(state, eff_data, eff_rng, events)
	_settle_standard_royalties(state, eff_data, events)

	# 2. 追踪技术断崖 24 月转型成功与清理过期并购折扣
	_step_tech_cliffs(state, eff_data, events)
	_cleanup_winter_distressed(state)

	# 2b. 后期（2014-2026）平台开放生态、全球化出海与 L3 产业奇观月度结算
	_step_ecosystem_monthly(state, eff_data, eff_rng, events)
	# v3.7 由 GlobalTradeSim.step_monthly 统一接管 6 节点月度结算，此处停算防双倍计算（_step_overseas_monthly 仍保留兼容单测直接调用）
	_step_wonders_monthly(state, events)

	# 3. 触发新的中期/后期规则弹窗（每次最多占位 1 个 pending_era_event，不覆盖已有事件）
	_check_standard_war_triggers(state, eff_data, events)
	_check_capital_winter_trigger(state, eff_data, events)
	_check_tech_cliff_triggers(state, eff_data, events)
	_check_late_game_decisions(state, eff_data, events)


# ---------- A1-a 行业标准之战 ----------

static func _check_standard_war_triggers(state: GameState, data: DataLoader, events: Array) -> void:
	if not state.pending_era_event.is_empty():
		return
	var wars: Array = _get_arr(state, &"standard_wars")
	var cur_ym: int = state.year * 12 + state.month
	for wdef_v in STANDARD_WAR_DEFS:
		var wdef: Dictionary = wdef_v as Dictionary
		var wid: String = String(wdef.get("id", ""))
		if wid.is_empty() or _has_war_id(wars, wid) or state.triggered_event_ids.has(wid):
			continue
		var target_ym: int = int(wdef.get("year", 9999)) * 12 + int(wdef.get("month", 1))
		if cur_ym < target_ym or cur_ym > target_ym + 3:
			continue
		state.triggered_event_ids[wid] = true
		var w_name: String = String(wdef.get("name", "行业技术标准"))
		var cats: Array = (wdef.get("cats", []) as Array).duplicate()
		var base_f: int = int(wdef.get("base_fund", 200000))
		var fund: int = estimate_alliance_fund(state, base_f)
		var cats_txt: String = _category_names_str(data, cats)
		var desc_txt: String = "%s\n竞争赛道：%s。为期 12 个月的标准制定角力正式打响：胜方持标 96 个月并按月抽取友商 4%% 标准授权费（声望+6）；若参战落败将面临 24 月品类需求 -10%% 与 36 月 2%% 授权费代价。" % [
			String(wdef.get("desc", "")),
			cats_txt,
		]
		var ev: Dictionary = {
			"id": wid,
			"is_highlight": true,
			"neutral_idx": 0,
			"year": state.year,
			"month": state.month,
			"chain_tag": "行业标准之战",
			"title": "【行业标准之战】%s" % w_name,
			"desc": desc_txt,
			"choices": [
				{
					"label": "袖手观望，专注主营业务（¥0 · 零成本不参战 · 胜负与己无关）",
					"action": "std_watch",
					"war_id": wid,
					"war_name": w_name,
					"cats": cats,
				},
				{
					"label": "牵头组建产业联盟基金（出资 %s · 一次性注入强力联盟积分）" % ThemeFactory.fmt_compact_money(fund),
					"action": "std_fund",
					"war_id": wid,
					"war_name": w_name,
					"cats": cats,
					"fund": fund,
					"base_fund": base_f,
				},
				{
					"label": "专利授权换取同业盟友（对外授权最多2家友商 · 关系+15 · 自销稀释-14%%/家）",
					"action": "std_ally",
					"war_id": wid,
					"war_name": w_name,
					"cats": cats,
					"base_fund": base_f,
				},
			],
		}
		state.pending_era_event = ev
		events.append({
			"type": "standard_war_start",
			"room": "boss",
			"title": String(ev["title"]),
			"text": desc_txt,
		})
		return


static func _step_active_standard_wars(state: GameState, _data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	var wars: Array = _get_arr(state, &"standard_wars")
	if wars.is_empty():
		return
	var active_rvs: Array = RivalAiSim.active_rivals(state)
	var med_cash: int = _median_rival_cash(active_rvs)
	var rv_cash_by_id: Dictionary = {}
	var ally_cnt: int = 0
	for rv_v in active_rvs:
		var rv: Dictionary = rv_v as Dictionary
		rv_cash_by_id[int(rv.get("id", -1))] = int(rv.get("cash", 200000))
		if int(rv.get("relation", 0)) >= 15:
			ally_cnt += 1
	var eff_allies: int = mini(6, ally_cnt)
	var std_mult: float = _std_war_mult(state)
	var changed: bool = false

	for i in range(wars.size()):
		var w: Dictionary = wars[i] as Dictionary
		if String(w.get("status", "")) != "active":
			continue
		changed = true
		var cats: Array = w.get("cats", []) as Array

		# 我方月度积分：在售自研 (score-60)/4 + 6*盟友数（技术流派乘 std_war_mult）
		var prod_pts: float = 0.0
		for op_v in state.own_products:
			var op: Dictionary = op_v as Dictionary
			if bool(op.get("obsolete", false)):
				continue
			if int(op.get("stock", 0)) <= 0 and int(op.get("last_month_sold", 0)) <= 0:
				continue
			if _has_cat(cats, int(op.get("category_id", -1))):
				prod_pts += maxf(0.0, float(int(op.get("weighted_score", 0)) - 60) / 4.0)
		var p_add: float = (prod_pts + 6.0 * float(eff_allies)) * std_mult

		# 对手阵营月度积分：同赛道友商竞品 (q-60)/4，乘领头友商现金/中位数开方（上限 1.6）
		var r_prod_pts: float = 0.0
		var leader_cash: int = med_cash
		for rp_v in state.rival_products:
			var rp: Dictionary = rp_v as Dictionary
			var rid: int = int(rp.get("rival_id", -1))
			if RivalrySim.is_rival_acquired(state, rid):
				continue
			if _has_cat(cats, int(rp.get("category_id", -1))):
				r_prod_pts += maxf(0.0, float(int(rp.get("quality", 60)) - 60) / 4.0)
				leader_cash = maxi(leader_cash, int(rv_cash_by_id.get(rid, med_cash)))
		if r_prod_pts <= 0.1:
			r_prod_pts = 4.5
		var cash_mult: float = clampf(sqrt(float(maxi(1, leader_cash)) / float(maxi(1, med_cash))), 0.85, 1.60)
		var r_add: float = r_prod_pts * cash_mult

		var p_score: float = float(w.get("p_score", 0.0)) + p_add
		var r_score: float = float(w.get("r_score", 0.0)) + r_add
		var share: float = clampf(p_score / maxf(1.0, p_score + r_score), 0.0, 1.0)
		w["p_score"] = snappedf(p_score, 0.01)
		w["r_score"] = snappedf(r_score, 0.01)
		w["share"] = snappedf(share, 0.001)

		if state.turn_index >= int(w.get("end_turn", 0)):
			var won: bool = false
			if share >= 0.55:
				won = true
			elif share <= 0.40:
				won = false
			else:
				won = rng.randf() < share
			var w_name: String = String(w.get("name", "行业标准"))
			var share_pct: int = int(round(share * 100.0))
			if won:
				w["status"] = "won"
				w["winner"] = "player"
				w["loser_until"] = -1
				var held: Array = _get_arr(state, &"standards_held")
				held.append({
					"id": String(w.get("id", "")),
					"name": w_name,
					"cats": cats.duplicate(),
					"until_turn": state.turn_index + STANDARD_HOLD_DURATION - 1,
					"royalty_rate": STANDARD_ROYALTY_RATE,
					"last_monthly_royalty": 0,
				})
				_set_arr(state, &"standards_held", held)
				state.add_reputation(6)
				state.add_chronicle("行业定标", "主导赢得【%s】行业标准之战（最终份额 %d%%），持标 96 个月享全行业 4%% 授权费！" % [w_name, share_pct])
				events.append({
					"type": "standard_war_won",
					"room": "boss",
					"title": "行业定标胜出 · %s" % w_name,
					"text": "我方以 %d%% 标准影响力赢得【%s】！未来 96 个月将按月向同赛道友商收取 4%% 标准授权费，产品竞争力 +6%%，声望 %s！" % [
						share_pct, w_name, GameState.fmt_rep_delta(state.rep_last_delta)
					],
				})
			else:
				w["status"] = "lost"
				w["winner"] = "rival"
				w["loser_until"] = state.turn_index + STANDARD_LOSER_DURATION
				w["demand_penalty_until"] = state.turn_index + STANDARD_LOSER_DEMAND_DURATION
				state.add_chronicle("标准落败", "在【%s】行业标准之战中落败（最终份额 %d%%），相关赛道需求承压且需缴纳 36 月授权费。" % [w_name, share_pct])
				events.append({
					"type": "standard_war_lost",
					"room": "boss",
					"title": "标准之战失利 · %s" % w_name,
					"text": "【%s】标准定型由对手阵营胜出（我方份额 %d%%）：未来 24 个月相关赛道需求 -10%%，且需连续 36 个月缴纳 2%% 营收授权费。" % [w_name, share_pct],
				})
		wars[i] = w

	if changed:
		_set_arr(state, &"standard_wars", wars)


static func _settle_standard_royalties(state: GameState, _data: DataLoader, events: Array) -> int:
	var held: Array = _get_arr(state, &"standards_held")
	if held.is_empty():
		return 0
	var era_s_mult: float = EstateSim.era_market_scale(state.year)
	var total_royalty: int = 0
	var active_names: PackedStringArray = PackedStringArray()
	var touched: bool = false

	for i in range(held.size()):
		var sh: Dictionary = held[i] as Dictionary
		if int(sh.get("until_turn", -1)) < state.turn_index:
			if int(sh.get("last_monthly_royalty", 0)) != 0:
				sh["last_monthly_royalty"] = 0
				held[i] = sh
				touched = true
			continue
		var cats: Array = sh.get("cats", []) as Array
		var rate: float = float(sh.get("royalty_rate", STANDARD_ROYALTY_RATE))
		var fee: int = 0
		var owed_by_rid: Dictionary = {}
		for rp_v in state.rival_products:
			var rp: Dictionary = rp_v as Dictionary
			var rp_rid: int = int(rp.get("rival_id", -1))
			if RivalrySim.is_rival_acquired(state, rp_rid):
				continue
			if _has_cat(cats, int(rp.get("category_id", -1))):
				var m_sales: int = maxi(10, int(rp.get("monthly_sales", 60)))
				var r_price: int = maxi(200, int(rp.get("price", 800)))
				var rp_fee: int = int(round(float(m_sales * r_price) * era_s_mult * rate))
				owed_by_rid[rp_rid] = int(owed_by_rid.get(rp_rid, 0)) + rp_fee
		for rv_v in state.rivals:
			var rv: Dictionary = rv_v as Dictionary
			var rvid: int = int(rv.get("id", -1))
			if not owed_by_rid.has(rvid):
				continue
			var paid_rv: int = mini(maxi(0, int(rv.get("cash", 0))), int(owed_by_rid[rvid]))
			if paid_rv > 0:
				rv["cash"] = int(rv.get("cash", 0)) - paid_rv
				fee += paid_rv
		sh["last_monthly_royalty"] = fee
		held[i] = sh
		touched = true
		if fee > 0:
			total_royalty += fee
			active_names.append(String(sh.get("name", "行业标准")))

	if touched:
		_set_arr(state, &"standards_held", held)

	if total_royalty > 0:
		state.cash += total_royalty
		state.total_revenue += total_royalty
		state.total_patent_income += total_royalty
		state.record_ledger("other_operating_rev", total_royalty)
		events.append({
			"type": "standard_royalty",
			"room": "finance",
			"title": "行业标准授权费入账",
			"amount": total_royalty,
			"text": "持标标准【%s】本月向同赛道友商收取 4%% 标准授权费，共入账 %s！" % [
				"、".join(active_names),
				ThemeFactory.fmt_compact_money(total_royalty),
			],
		})
	return total_royalty


# ---------- A1-b 技术断崖抉择 ----------

static func _player_cat_exposure(state: GameState, cid: int) -> Dictionary:
	var has_own: bool = false
	var has_ag: bool = false
	var cat_rev: int = 0
	var total_rev: int = 0
	var best_q: int = int((state.category_markets.get(str(cid), {}) as Dictionary).get("prev_best_q", 0))
	for op_v in state.own_products:
		var op: Dictionary = op_v as Dictionary
		if bool(op.get("obsolete", false)):
			continue
		var rev_o: int = int(op.get("last_month_sold", 0)) * int(op.get("sell_price", 0))
		total_rev += rev_o
		if int(op.get("category_id", -1)) == cid:
			has_own = true
			cat_rev += rev_o
			best_q = maxi(best_q, int(op.get("weighted_score", 0)))
	for ag_v in state.agencies:
		var ag: Dictionary = ag_v as Dictionary
		var rev_a: int = int(ag.get("last_month_sold", 0)) * int(ag.get("sell_price", 0))
		total_rev += rev_a
		if int(ag.get("category_id", -1)) == cid:
			has_ag = true
			cat_rev += rev_a
	var share: float = float(cat_rev) / float(total_rev) if total_rev > 0 else (1.0 if has_own else 0.0)
	return {
		"has_own": has_own,
		"has_ag": has_ag,
		"share": share,
		"best_q": maxi(62, best_q),
	}


static func _pick_successor_leader_rival(state: GameState, succ_id: int) -> Dictionary:
	var active_rvs: Array = RivalAiSim.active_rivals(state)
	if active_rvs.is_empty():
		return {}
	var score_by_rv: Dictionary = {}
	for rp_v in state.rival_products:
		var rp: Dictionary = rp_v as Dictionary
		var rid: int = int(rp.get("rival_id", -1))
		if RivalrySim.is_rival_acquired(state, rid):
			continue
		if int(rp.get("category_id", -1)) == succ_id:
			score_by_rv[rid] = int(score_by_rv.get(rid, 0)) + maxi(1, int(rp.get("quality", 60)))
	var best_rv: Dictionary = {}
	var best_score: int = -1
	for rv_v in active_rvs:
		var rv: Dictionary = rv_v as Dictionary
		if rv.get("regional_branch", false):
			continue
		var rid: int = int(rv.get("id", -1))
		var sc: int = int(score_by_rv.get(rid, 0)) * 10
		if int(rv.get("tech_focus", -1)) == succ_id:
			sc += 200
		sc += mini(150, int(rv.get("reputation", 25)) * 2)
		if sc > best_score or (sc == best_score and int(rv.get("cash", 0)) > int(best_rv.get("cash", 0))):
			best_score = sc
			best_rv = rv
	return best_rv


static func _check_tech_cliff_triggers(state: GameState, data: DataLoader, events: Array) -> void:
	if not state.pending_era_event.is_empty() or data == null:
		return
	var cliffs: Dictionary = _get_dict(state, &"cliff_decisions")
	for cat_v in data.categories:
		var cat: Dictionary = cat_v as Dictionary
		var peak_m: int = int(cat.get("peak_month", -1))
		var succ_id: int = int(cat.get("successor_id", -1))
		if peak_m < 0 or succ_id < 0:
			continue
		var cid: int = int(cat.get("id", -1))
		var ck: String = str(cid)
		var ev_id: String = "cliff_" + ck
		if cliffs.has(ck) or state.triggered_event_ids.has(ev_id):
			continue
		var sunset_m: int = int(cat.get("sunset_month", peak_m + 36))
		if state.turn_index < peak_m or state.turn_index > mini(sunset_m - 1, peak_m + 6):
			continue
		var exp: Dictionary = _player_cat_exposure(state, cid)
		var has_own: bool = bool(exp.get("has_own", false))
		var has_ag: bool = bool(exp.get("has_ag", false))
		var rev_share: float = float(exp.get("share", 0.0))
		if not (has_own or has_ag) or rev_share < 0.15:
			continue

		state.triggered_event_ids[ev_id] = true
		var cat_name: String = String(cat.get("name", "传统赛道"))
		var succ_cat: Dictionary = data.categories_by_id.get(succ_id, {})
		var succ_name: String = String(succ_cat.get("name", "继任赛道"))
		var old_best_q: int = int(exp.get("best_q", 68))
		var pivot_raw: float = 0.5 * float(OperationsSim.estimate_project_cost(state, data, succ_id, 1, 1))
		var pivot_step: float = 10000.0 if pivot_raw >= 100000.0 else 1000.0
		var pivot_cost: int = maxi(10000, int(round(pivot_raw / pivot_step)) * int(pivot_step))
		var leader_rv: Dictionary = _pick_successor_leader_rival(state, succ_id)
		var rv_id: int = int(leader_rv.get("id", -1))
		var rv_name: String = String(leader_rv.get("name", "继任赛道头部友商"))
		var months_left: int = maxi(1, sunset_m - state.turn_index)
		var note: String = String(cat.get("sunset_note", "新一代替代技术全面成熟"))
		var evolves_stay: bool = bool(cat.get("evolves_at_sunset", false))
		var desc_txt: String = (
			"【%s】步入代际演进节点（%s），%d 个月后旧架构红利消退并切换新形态（常青品类持续可售、不强制下架）。进阶赛道为【%s】，请在 24 个月内完成代际跨越（上市 ≥75 分继任自研计入生态转型成功）：" % [
				cat_name, note, months_left, succ_name
			]
			if evolves_stay else
			"【%s】已达产业巅峰并步入退潮（%s），预计 %d 个月后正式退市。继任赛道为【%s】，请在 24 个月内完成代际跨越（上市 ≥75 分继任自研计入生态转型成功）：" % [
				cat_name, note, months_left, succ_name
			]
		)
		var ev: Dictionary = {
			"id": ev_id,
			"is_highlight": true,
			"neutral_idx": 0,
			"year": state.year,
			"month": state.month,
			"chain_tag": "技术断崖抉择",
			"title": "【技术断崖】%s 退潮，代际转型如何抉择？" % cat_name,
			"desc": desc_txt,
			"choices": [
				{
					"label": "顺势收割存量现金牛（¥0 · 衰退期该品类价格容忍度+10%%）",
					"action": "cliff_harvest",
					"old_cat_id": cid,
					"old_cat_name": cat_name,
					"successor_id": succ_id,
					"successor_name": succ_name,
					"old_best_q": old_best_q,
				},
				{
					"label": "押注继任赛道【%s】（投入 %s · 跨品类继承口碑 %d 分 · 研发提速+20%%）" % [succ_name, ThemeFactory.fmt_compact_money(pivot_cost), maxi(50, old_best_q - 8)],
					"action": "cliff_pivot",
					"old_cat_id": cid,
					"old_cat_name": cat_name,
					"successor_id": succ_id,
					"successor_name": succ_name,
					"old_best_q": old_best_q,
					"pivot_cost": pivot_cost,
				},
				{
					"label": "并购继任赛道领头羊【%s】（¥0预付 · 6个月内并购享85折特惠）" % rv_name,
					"action": "cliff_buyout",
					"old_cat_id": cid,
					"old_cat_name": cat_name,
					"successor_id": succ_id,
					"successor_name": succ_name,
					"old_best_q": old_best_q,
					"rival_id": rv_id,
					"rival_name": rv_name,
				},
			],
		}
		if leader_rv.is_empty():
			ev.choices.pop_back()
		state.pending_era_event = ev
		events.append({
			"type": "tech_cliff_trigger",
			"room": "lab",
			"title": String(ev["title"]),
			"text": desc_txt,
		})
		return


static func _step_tech_cliffs(state: GameState, data: DataLoader, events: Array) -> void:
	var cliffs: Dictionary = _get_dict(state, &"cliff_decisions")
	var changed: bool = false
	for ck_v in cliffs.keys():
		var ck: String = String(ck_v)
		var cd: Dictionary = cliffs[ck] as Dictionary
		if bool(cd.get("resolved", false)):
			continue
		var trig_t: int = int(cd.get("trigger_turn", 0))
		var succ_id: int = int(cd.get("successor_id", -1))
		var succ_cat_w: Dictionary = data.categories_by_id.get(succ_id, {}) if data != null else {}
		var win_start: int = int(cd.get("window_start", maxi(trig_t, int(succ_cat_w.get("unlock_month", 0)))))
		if state.turn_index <= win_start + CLIFF_SUCCESS_WINDOW:
			var hit_name: String = ""
			var hit_score: int = 0
			for op_v in state.own_products:
				var op: Dictionary = op_v as Dictionary
				if bool(op.get("acquired_from_rival", false)):
					continue
				if int(op.get("category_id", -1)) != succ_id:
					continue
				var sc: int = int(op.get("weighted_score", 0))
				var launch_t: int = state.turn_index - int(op.get("age_months", 0))
				if sc >= 75 and launch_t >= trig_t:
					hit_name = String(op.get("name", "继任新品"))
					hit_score = sc
					break
			if not hit_name.is_empty():
				cd["resolved"] = true
				cd["success"] = true
				cliffs[ck] = cd
				changed = true
				var cur_cnt: int = _get_int(state, &"cliff_success_count", 0)
				_set_int(state, &"cliff_success_count", cur_cnt + 1)
				state.add_reputation(4)
				var succ_cat: Dictionary = data.categories_by_id.get(succ_id, {}) if data != null else {}
				var succ_nm: String = String(succ_cat.get("name", "继任赛道"))
				state.add_chronicle("跨越断崖", "24 个月内成功推出【%s】王牌自研《%s》（%d 分），圆满完成代际跨越！" % [succ_nm, hit_name, hit_score])
				events.append({
					"type": "tech_cliff_success",
					"room": "lab",
					"title": "技术断崖转型成功 · %s" % succ_nm,
					"text": "自研新品《%s》（%d 分）在 24 个月窗口内成功抢滩【%s】，生态转型得分 +1，声望 %s！" % [
						hit_name, hit_score, succ_nm, GameState.fmt_rep_delta(state.rep_last_delta)
					],
				})
		else:
			cd["resolved"] = true
			cd["success"] = false
			cliffs[ck] = cd
			changed = true
	if changed:
		_set_dict(state, &"cliff_decisions", cliffs)

	var disc: Dictionary = _get_dict(state, &"cliff_buyout_discounts")
	if not disc.is_empty():
		var disc_changed: bool = false
		for rk_v in disc.keys().duplicate():
			var rk: String = String(rk_v)
			if int(disc.get(rk, -1)) < state.turn_index or RivalrySim.is_rival_acquired(state, int(rk)):
				disc.erase(rk)
				disc_changed = true
		if disc_changed:
			_set_dict(state, &"cliff_buyout_discounts", disc)


# ---------- A1-c 资本寒冬洗牌 ----------

static func _check_capital_winter_trigger(state: GameState, data: DataLoader, events: Array) -> void:
	if state.year not in WINTER_YEARS:
		return
	if state.month < 3 or state.month > 5:
		return
	var ev_id: String = "winter_%d" % state.year
	if state.triggered_event_ids.has(ev_id):
		return
	if not state.pending_era_event.is_empty():
		return

	state.triggered_event_ids[ev_id] = true
	var active_rvs := RivalAiSim.active_rivals(state).filter(func(rv: Dictionary) -> bool: return not rv.get("regional_branch", false))
	var med_cash: int = _median_rival_cash(active_rvs)
	var distress_bar: int = int(round(float(med_cash) * 0.40))
	var distressed: Dictionary = _get_dict(state, &"winter_distressed_rivals")
	var distressed_names: PackedStringArray = PackedStringArray()
	for rv_v in active_rvs:
		var rv: Dictionary = rv_v as Dictionary
		var rv_cash: int = int(rv.get("cash", 0))
		var rv_rep: int = int(rv.get("reputation", 25))
		if rv_cash < distress_bar and rv_rep < 50:
			var rvid: int = int(rv.get("id", -1))
			if rvid >= 0:
				distressed[str(rvid)] = state.turn_index + WINTER_DISTRESS_DURATION
				distressed_names.append(String(rv.get("name", "友商")))
	_set_dict(state, &"winter_distressed_rivals", distressed)

	var fixed_c: int = TurnEngine.estimate_monthly_fixed_cost(state, data)
	var runway_m: float = float(state.cash) / float(maxi(1, fixed_c))
	var credit_hit: bool = runway_m < 6.0
	if credit_hit:
		_set_int(state, &"winter_credit_penalty_year", state.year)

	var rv_note: String = "【%s】等 %d 家弱势友商现金流告急，未来 6 个月开放 6 折并购抄底窗口！" % [
		"、".join(distressed_names.slice(0, mini(3, distressed_names.size()))),
		distressed_names.size(),
	] if not distressed_names.is_empty() else "行业融资骤冷，多家中小厂商被迫收缩扩张。"
	var cred_note: String = "⚠ 我方现金仅够覆盖 %.1f 个月固定支出（< 6 月安全线），%d 年银行授信额度收紧 -30%%！" % [runway_m, state.year] if credit_hit else "✓ 我方现金储备充裕（可覆盖 %.1f 个月固定支出），顺利通过寒冬流动性压力测试！" % runway_m
	var desc_txt: String = "%d 年资本寒冬席卷中关村！%s\n%s" % [state.year, rv_note, cred_note]
	var ev: Dictionary = {
		"id": ev_id,
		"is_highlight": true,
		"neutral_idx": 0,
		"year": state.year,
		"month": state.month,
		"chain_tag": "资本寒冬洗牌",
		"title": "【资本寒冬 · %d】行业大洗牌与逆周期抄底" % state.year,
		"desc": desc_txt,
		"choices": [
			{
				"label": "持币观望，严守现金流安全垫（¥0 · 稳健过冬）",
				"action": "winter_hold",
				"year": state.year,
			},
			{
				"label": "逆周期出手抄底，锁定 6 折待售友商（前往商战并购 · 声望+2）",
				"action": "winter_hunt",
				"year": state.year,
			},
		],
	}
	state.pending_era_event = ev
	events.append({
		"type": "capital_winter_shakeout",
		"room": "boss",
		"title": String(ev["title"]),
		"text": desc_txt,
	})


static func _cleanup_winter_distressed(state: GameState) -> void:
	var distressed: Dictionary = _get_dict(state, &"winter_distressed_rivals")
	if distressed.is_empty():
		return
	var changed: bool = false
	for rk_v in distressed.keys().duplicate():
		var rk: String = String(rk_v)
		if int(distressed.get(rk, -1)) < state.turn_index or RivalrySim.is_rival_acquired(state, int(rk)):
			distressed.erase(rk)
			changed = true
	if changed:
		_set_dict(state, &"winter_distressed_rivals", distressed)


# ---------- 统一动作分发执行器（供 ProgressionSim.apply_era_choice 转发） ----------

static func apply_choice_action(state: GameState, data: DataLoader, ch: Dictionary) -> Dictionary:
	if state == null or ch.is_empty():
		return {"ok": false, "msg": "无效的战略动作参数。"}
	var action: String = String(ch.get("action", ""))
	if action.is_empty():
		return {"ok": true, "msg": ""}
	var eff_data: DataLoader = EstateSim.resolve_data(data)

	match action:
		"std_watch":
			return _act_std_watch(state, ch)
		"std_fund":
			return _act_std_fund(state, ch)
		"std_ally":
			return _act_std_ally(state, eff_data, ch)
		"cliff_harvest":
			return _act_cliff_harvest(state, eff_data, ch)
		"cliff_pivot":
			return _act_cliff_pivot(state, eff_data, ch)
		"cliff_buyout":
			return _act_cliff_buyout(state, eff_data, ch)
		"winter_hold":
			return {"ok": true, "msg": "决定在 %d 年资本寒冬中持币观望，静待周期回暖。" % int(ch.get("year", state.year))}
		"winter_hunt":
			state.add_reputation(2)
			return {
				"ok": true,
				"msg": "启动逆周期抄底战略（声望 %s）！请前往【商战中心 → 战略并购 / 标准与洗牌】查看 6 折待售友商。" % GameState.fmt_rep_delta(state.rep_last_delta),
				"open_panel": "rivalry",
			}
		"liquidity_sell":
			return _act_liquidity_sell(state, eff_data, ch)
		"liquidity_bridge":
			return _act_liquidity_bridge(state, eff_data, ch)
		"liquidity_hold":
			return _act_liquidity_hold(state)
		"late_neutral":
			return _act_late_neutral(state, ch)
		"late_sea_jv":
			return _act_late_sea_jv(state, ch)
		"late_sea_direct":
			return _act_late_sea_direct(state, ch)
		"late_eco_steady":
			return _act_late_eco_steady(state, ch)
		"late_eco_open":
			return _act_late_eco_open(state, ch)
		"late_eco_closed":
			return _act_late_eco_closed(state, ch)
		"late_eu_compliance":
			return _act_late_eu_compliance(state, ch)
		"late_eu_oem":
			return _act_late_eu_oem(state, ch)
		"late_ai_open":
			return _act_late_ai_open(state, ch)
		"late_ai_gov":
			return _act_late_ai_gov(state, ch)
		"eco_clash_hold":
			return _act_eco_clash_hold(state, ch)
		"eco_clash_match":
			return _act_eco_clash_match(state, ch)
		"eco_clash_open_tools":
			return _act_eco_clash_open_tools(state, ch)
		"v37_hk_office":
			state.story_flags["hk_office_active"] = true
			return {"ok": true, "msg": "口岸联络处已启用，港深口岸淘货成本永久 -12%。"}
		"v37_hk_agent":
			state.trade_sourcing_buffs["hk_sz"] = {"until_turn": state.turn_index + 3, "disc": 0.08}
			return {"ok": true, "msg": "口岸贸易行已交付首批优惠板卡（持续 3 个月）。"}
		"v37_fx_unify_pro", "v37_fx_unify_lite":
			GlobalTradeSim.ensure_nodes(state)
			if state.trade_export_license.is_empty():
				state.trade_export_license = "proxy"
			var hk_n: Dictionary = state.global_trade_nodes.get("hk_sz", {}) as Dictionary
			if not hk_n.is_empty():
				var was_open: bool = bool(hk_n.get("export_open", false))
				hk_n["export_open"] = true
				if String(hk_n.get("tier", "none")) in ["", "none", "locked", "import"]:
					hk_n["tier"] = "proxy"
				# 免费试水选项仅开放港深小单试水，不白送海外生态与 SSS 支柱分
				if action == "v37_fx_unify_lite" and not was_open:
					hk_n["pre_unlocked"] = true
				elif action == "v37_fx_unify_pro":
					hk_n["pre_unlocked"] = false
			GlobalTradeSim.sync_overseas_markets(state)
			return {"ok": true, "msg": "汇率并轨完成，全球外贸出口通道现已正式开启。"}
		"v37_anti_smuggling":
			state.story_flags["anti_smuggling_1998"] = true
			if state.temp_sales_penalty < 0.0:
				state.temp_sales_penalty = 0.0
				state.temp_sales_penalty_months = 0
			return {"ok": true, "msg": "全国打私整顿到位，水货压价压力彻底清零，正规渠道需求回升。"}
		"v37_sv_vc_roadshow":
			state.story_flags["sv_vc_roadshow"] = true
			return {"ok": true, "msg": "湾区路演行程敲定，砂丘路战略风投通道现已激活。"}
		"v37_sv_open_heavy":
			return SiliconValleySim.open_silicon_valley(state, eff_data, "heavy")
		"v37_sv_open_garage":
			return SiliconValleySim.open_silicon_valley(state, eff_data, "garage")
		"v37_sv_defer":
			return SiliconValleySim.defer_silicon_valley(state)
		"v37_short_storm_audit":
			state.last_clean_audit_turn = state.turn_index
			state.inst_trust = mini(100, state.inst_trust + 8)
			return {"ok": true, "msg": "已完成独立审计摸底，机构信任提升至 %d。" % state.inst_trust}
		"v37_cross_border_wh":
			state.story_flags["overseas_wh_unlocked"] = true
			return {"ok": true, "msg": "跨境综试区海外仓资格获批，各节点现可升级海外仓。"}
		"v37_container_longterm":
			state.story_flags["container_longterm_2020"] = true
			return {"ok": true, "msg": "海运长约与双地合规底稿准备就绪，运价冲击减半。"}
	return {"ok": true, "msg": ""}


static func _act_std_watch(state: GameState, ch: Dictionary) -> Dictionary:
	var wars: Array = _get_arr(state, &"standard_wars")
	var wid: String = String(ch.get("war_id", "std_custom"))
	var w_name: String = String(ch.get("war_name", "行业标准"))
	if not _has_war_id(wars, wid):
		wars.append({
			"id": wid,
			"name": w_name,
			"cats": (ch.get("cats", []) as Array).duplicate(),
			"start_turn": state.turn_index,
			"end_turn": state.turn_index,
			"status": "watched",
			"mode": "watch",
			"fund": 0,
			"p_score": 0.0,
			"r_score": 0.0,
			"share": 0.0,
			"winner": "rival",
			"loser_until": -1,
		})
		_set_arr(state, &"standard_wars", wars)
	return {"ok": true, "msg": "选择在【%s】标准战中袖手观望，零成本零风险。" % w_name}


static func _act_std_fund(state: GameState, ch: Dictionary) -> Dictionary:
	var wars: Array = _get_arr(state, &"standard_wars")
	var wid: String = String(ch.get("war_id", "std_custom"))
	var w_name: String = String(ch.get("war_name", "行业标准"))
	var cats: Array = (ch.get("cats", []) as Array).duplicate()
	var fund: int = maxi(0, int(ch.get("fund", 0)))
	if fund > 0 and state.cash < fund:
		return {"ok": false, "msg": "现金不足，组建【%s】联盟基金需 %s（当前现金 %s），请先筹措资金或改选观望/专利授权。" % [w_name, ThemeFactory.fmt_compact_money(fund), ThemeFactory.fmt_compact_money(state.cash)]}
	var paid: int = fund
	if paid > 0:
		state.cash -= paid
		state.record_ledger("investing_out", paid)
	var econ_m: float = EstateSim.era_economy_mult(state.year)
	var base_f: float = float(maxi(50000, int(ch.get("base_fund", 200000))))
	var f_ref: float = maxf(50000.0, 0.5 * base_f * econ_m)
	var std_mult: float = _std_war_mult(state)
	var fund_pts: float = 25.0 * (log(1.0 + float(paid) / f_ref) / log(2.0)) * std_mult if paid > 0 else 0.0
	if not _has_war_id(wars, wid):
		wars.append({
			"id": wid,
			"name": w_name,
			"cats": cats,
			"start_turn": state.turn_index,
			"end_turn": state.turn_index + STANDARD_WAR_DURATION,
			"status": "active",
			"mode": "fund",
			"fund": paid,
			"p_score": snappedf(fund_pts, 0.01),
			"r_score": 10.0,
			"share": snappedf(fund_pts / maxf(1.0, fund_pts + 10.0), 0.001),
			"winner": "",
			"loser_until": -1,
		})
		_set_arr(state, &"standard_wars", wars)
	state.add_chronicle("标准之战", "斥资 %s 牵头组建【%s】产业联盟基金，12 个月标准角力打响！" % [ThemeFactory.fmt_compact_money(paid), w_name])
	return {"ok": true, "msg": "已出资 %s 牵头组建【%s】联盟基金（首期注入 %.1f 联盟积分），前往【商战中心→标准与洗牌】可追踪实时份额！" % [ThemeFactory.fmt_compact_money(paid), w_name, fund_pts]}


static func _act_std_ally(state: GameState, data: DataLoader, ch: Dictionary) -> Dictionary:
	var wars: Array = _get_arr(state, &"standard_wars")
	var wid: String = String(ch.get("war_id", "std_custom"))
	var w_name: String = String(ch.get("war_name", "行业标准"))
	var cats: Array = (ch.get("cats", []) as Array).duplicate()
	var allies_gained: int = 0
	var licensed_ids: Dictionary = {}

	# 优先复用 OperationsSim.license_out_product_patent 对外授权同品类在售自研产品
	var cand_prods: Array = []
	for op_v in state.own_products:
		var op: Dictionary = op_v as Dictionary
		if not bool(op.get("obsolete", false)) and _has_cat(cats, int(op.get("category_id", -1))):
			cand_prods.append(op)
	for op_v2 in state.own_products:
		var op2: Dictionary = op_v2 as Dictionary
		if not bool(op2.get("obsolete", false)) and not _has_cat(cats, int(op2.get("category_id", -1))):
			cand_prods.append(op2)

	for op_c in cand_prods:
		if allies_gained >= 2:
			break
		var op_d: Dictionary = op_c as Dictionary
		var res_lic: Dictionary = OperationsSim.license_out_product_patent(state, data, int(op_d.get("id", -1)))
		if bool(res_lic.get("ok", false)):
			allies_gained += 1
			for lrid in (op_d.get("patent_licensed_rivals", []) as Array):
				licensed_ids[int(lrid)] = true

	# 若常规专利冷却/数量不足 2 家，补签标准交叉授权盟约（关系 +15 并记入自研稀释列表）
	if allies_gained < 2:
		var active_rvs: Array = RivalAiSim.active_rivals(state)
		active_rvs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("relation", 0)) > int(b.get("relation", 0)))
		for rv_v in active_rvs:
			if allies_gained >= 2:
				break
			var rv: Dictionary = rv_v as Dictionary
			var rid: int = int(rv.get("id", -1))
			if rid < 0 or licensed_ids.has(rid):
				continue
			RivalrySim.adjust_rival_relation(state, rid, 15)
			licensed_ids[rid] = true
			if not cand_prods.is_empty():
				var p0: Dictionary = cand_prods[0] as Dictionary
				var pl: Array = (p0.get("patent_licensed_rivals", []) as Array)
				if not OperationsSim.has_patent_license(pl, rid) and pl.size() < 2:
					pl.append(rid)
					p0["patent_licensed_rivals"] = pl
			allies_gained += 1

	var std_mult: float = _std_war_mult(state)
	var init_p: float = 6.0 * float(allies_gained) * std_mult
	if not _has_war_id(wars, wid):
		wars.append({
			"id": wid,
			"name": w_name,
			"cats": cats,
			"start_turn": state.turn_index,
			"end_turn": state.turn_index + STANDARD_WAR_DURATION,
			"status": "active",
			"mode": "ally",
			"fund": 0,
			"p_score": snappedf(init_p, 0.01),
			"r_score": 10.0,
			"share": snappedf(init_p / maxf(1.0, init_p + 10.0), 0.001),
			"winner": "",
			"loser_until": -1,
		})
		_set_arr(state, &"standard_wars", wars)
	state.add_chronicle("专利结盟", "在【%s】标准战中通过专利交叉授权拉拢 %d 家友商入盟（关系+15）！" % [w_name, allies_gained])
	return {"ok": true, "msg": "已通过专利授权与 %d 家友商达成【%s】标准同盟（关系 +15），12 个月标准角力正式开启！" % [allies_gained, w_name]}


static func _cliff_window_start(state: GameState, data: DataLoader, succ_id: int) -> int:
	var succ_unlock: int = 0
	if data != null and data.categories_by_id.has(succ_id):
		succ_unlock = int((data.categories_by_id[succ_id] as Dictionary).get("unlock_month", 0))
	return maxi(state.turn_index, succ_unlock)


static func _act_cliff_harvest(state: GameState, data: DataLoader, ch: Dictionary) -> Dictionary:
	var cliffs: Dictionary = _get_dict(state, &"cliff_decisions")
	var cid: int = int(ch.get("old_cat_id", -1))
	var succ_id: int = int(ch.get("successor_id", -1))
	cliffs[str(cid)] = {
		"choice": 0,
		"successor_id": succ_id,
		"old_best_q": int(ch.get("old_best_q", 68)),
		"trigger_turn": state.turn_index,
		"window_start": _cliff_window_start(state, data, succ_id),
		"resolved": false,
	}
	_set_dict(state, &"cliff_decisions", cliffs)
	return {"ok": true, "msg": "拍板顺势收割【%s】存量红利：衰退期该品类价格容忍度 +10%%。" % String(ch.get("old_cat_name", "旧赛道"))}


static func _act_cliff_pivot(state: GameState, data: DataLoader, ch: Dictionary) -> Dictionary:
	var cliffs: Dictionary = _get_dict(state, &"cliff_decisions")
	var cid: int = int(ch.get("old_cat_id", -1))
	var succ_id: int = int(ch.get("successor_id", -1))
	var old_best_q: int = int(ch.get("old_best_q", 68))
	var pivot_cost: int = maxi(0, int(ch.get("pivot_cost", 0)))
	if pivot_cost > 0 and state.cash < pivot_cost:
		return {"ok": false, "msg": "现金不足，押注继任赛道需 %s（当前现金 %s），可改选顺势收割或并购路线。" % [ThemeFactory.fmt_compact_money(pivot_cost), ThemeFactory.fmt_compact_money(state.cash)]}
	var paid: int = pivot_cost
	if paid > 0:
		state.cash -= paid
		state.record_ledger("investing_out", paid)
	cliffs[str(cid)] = {
		"choice": 1,
		"successor_id": succ_id,
		"old_best_q": old_best_q,
		"trigger_turn": state.turn_index,
		"window_start": _cliff_window_start(state, data, succ_id),
		"resolved": false,
	}
	_set_dict(state, &"cliff_decisions", cliffs)
	var succ_nm: String = String(ch.get("successor_name", "继任赛道"))
	state.add_chronicle("押注转型", "面对【%s】技术断崖，投入 %s 押注继任赛道【%s】（跨品类口碑继承 +20%% 研速）！" % [
		String(ch.get("old_cat_name", "旧赛道")), ThemeFactory.fmt_compact_money(paid), succ_nm
	])
	return {"ok": true, "msg": "已投入 %s 押注继任赛道【%s】：下款继任自研将继承 %d 分口碑并享 +20%% 研速，继任解锁起 24 月内推出 ≥75 分新品即完成转型！" % [
		ThemeFactory.fmt_compact_money(paid), succ_nm, maxi(50, old_best_q - 8)
	]}


static func _act_cliff_buyout(state: GameState, data: DataLoader, ch: Dictionary) -> Dictionary:
	var cliffs: Dictionary = _get_dict(state, &"cliff_decisions")
	var cid: int = int(ch.get("old_cat_id", -1))
	var succ_id: int = int(ch.get("successor_id", -1))
	var rv_id: int = int(ch.get("rival_id", -1))
	var rv_name: String = String(ch.get("rival_name", "头部友商"))
	cliffs[str(cid)] = {
		"choice": 2,
		"successor_id": succ_id,
		"old_best_q": int(ch.get("old_best_q", 68)),
		"trigger_turn": state.turn_index,
		"window_start": _cliff_window_start(state, data, succ_id),
		"resolved": false,
		"rival_id": rv_id,
		"rival_name": rv_name,
	}
	_set_dict(state, &"cliff_decisions", cliffs)
	if rv_id >= 0:
		var disc: Dictionary = _get_dict(state, &"cliff_buyout_discounts")
		disc[str(rv_id)] = state.turn_index + CLIFF_BUYOUT_DURATION
		_set_dict(state, &"cliff_buyout_discounts", disc)
	return {
		"ok": true,
		"msg": "已锁定【%s】85 折并购窗口（有效 6 个月），请前往【商战中心 → 战略并购】发起收购！" % rv_name,
		"open_panel": "rivalry",
	}


static func _call_estate_method(method_name: String, args: Array) -> Variant:
	var est_scr: Script = load("res://core/estate_sim.gd") as Script
	if est_scr != null and est_scr.has_method(method_name):
		return est_scr.callv(method_name, args)
	return {}


static func _act_liquidity_sell(state: GameState, data: DataLoader, ch: Dictionary) -> Dictionary:
	var lc: Dictionary = _get_dict(state, &"liquidity_crisis")
	var fixed_c: int = int(ch.get("fixed_c", lc.get("fixed_c", TurnEngine.estimate_monthly_fixed_cost(state, data))))
	var target_cash: int = int(ch.get("target_cash", lc.get("target_cash", maxi(0, fixed_c * 3))))
	var sale_factor: float = float(ch.get("sale_factor", 0.80))
	var res_v: Variant = _call_estate_method("execute_emergency_liquidation", [state, data, target_cash, sale_factor])
	if res_v is Dictionary and not (res_v as Dictionary).is_empty():
		var res_d: Dictionary = res_v as Dictionary
		if bool(res_d.get("ok", false)):
			_set_dict(state, &"liquidity_crisis", {})
		return res_d
	return {"ok": false, "msg": "当前名下无可变卖的非总部自有资产或股票。"}


static func _act_liquidity_bridge(state: GameState, data: DataLoader, ch: Dictionary) -> Dictionary:
	var lc: Dictionary = _get_dict(state, &"liquidity_crisis")
	var fixed_c: int = int(ch.get("fixed_c", lc.get("fixed_c", TurnEngine.estimate_monthly_fixed_cost(state, data))))
	var deficit: int = int(ch.get("deficit", lc.get("deficit", maxi(0, -state.cash))))
	var bridge_cap: int = int(_call_estate_method("available_bridge_loan_cap", [state, data, deficit, fixed_c]))
	if bridge_cap <= 0:
		return {"ok": false, "msg": "当前无法申请过桥贷（零借贷挑战、冻结期或无足够抵押物），请改选紧急变卖或硬扛。"}
	var res_v: Variant = _call_estate_method("execute_bridge_loan", [state, data, deficit, fixed_c])
	if res_v is Dictionary and bool((res_v as Dictionary).get("ok", false)):
		_set_dict(state, &"liquidity_crisis", {})
		return res_v as Dictionary
	return res_v as Dictionary if (res_v is Dictionary and not (res_v as Dictionary).is_empty()) else {"ok": false, "msg": "过桥贷申请失败，请改选紧急变卖或硬扛。"}


static func _act_liquidity_hold(state: GameState) -> Dictionary:
	var lc: Dictionary = _get_dict(state, &"liquidity_crisis")
	lc["stage"] = 2
	lc["turn"] = state.turn_index
	_set_dict(state, &"liquidity_crisis", lc)
	return {"ok": true, "msg": "选择硬扛一个月：若下月现金仍低于警戒线，系统将按 65 折强制变卖资产止血（声望 -8）！"}


# ---------- 月报幕与商战面板聚合摘要 ----------

static func active_summary(state: GameState) -> Dictionary:
	if state == null:
		return {
			"active_war": {},
			"war_name": "",
			"war_share_pct": -1,
			"war_months_left": 0,
			"standards_held_count": 0,
			"standards_active_count": 0,
			"monthly_std_royalty": 0,
			"active_cliff_count": 0,
			"cliff_months_left": -1,
			"cliff_success_count": 0,
			"distressed_count": 0,
			"ecosystem_level": 0,
			"ecosystem_devs": 0,
			"ecosystem_revenue_total": 0,
			"ecosystem_shield_pct": 0,
			"overseas_count": 0,
			"overseas_markets": [],
			"overseas_revenue_total": 0,
			"curtain_line": "",
		}
	var wars: Array = _get_arr(state, &"standard_wars")
	var active_war: Dictionary = {}
	for w_v in wars:
		var w: Dictionary = w_v as Dictionary
		if String(w.get("status", "")) == "active":
			active_war = w
			break
	var war_name: String = String(active_war.get("name", ""))
	var war_share_pct: int = int(round(float(active_war.get("share", 0.0)) * 100.0)) if not active_war.is_empty() else -1
	var war_months_left: int = maxi(0, int(active_war.get("end_turn", state.turn_index)) - state.turn_index) if not active_war.is_empty() else 0

	var held: Array = _get_arr(state, &"standards_held")
	var held_active: int = 0
	var monthly_roy: int = 0
	for sh_v in held:
		var sh: Dictionary = sh_v as Dictionary
		if int(sh.get("until_turn", -1)) >= state.turn_index:
			held_active += 1
			monthly_roy += maxi(0, int(sh.get("last_monthly_royalty", 0)))

	var cliffs: Dictionary = _get_dict(state, &"cliff_decisions")
	var active_cliff_cnt: int = 0
	var min_cliff_m: int = -1
	for ck_v in cliffs.keys():
		var cd: Dictionary = cliffs[ck_v] as Dictionary
		if bool(cd.get("resolved", false)):
			continue
		var win_s: int = int(cd.get("window_start", int(cd.get("trigger_turn", 0))))
		var rem_m: int = maxi(0, win_s + CLIFF_SUCCESS_WINDOW - state.turn_index)
		active_cliff_cnt += 1
		if min_cliff_m < 0 or rem_m < min_cliff_m:
			min_cliff_m = rem_m

	var distressed: Dictionary = _get_dict(state, &"winter_distressed_rivals")
	var distressed_cnt: int = 0
	for rk_v in distressed.keys():
		var rk: String = String(rk_v)
		if int(distressed.get(rk, -1)) >= state.turn_index and not RivalrySim.is_rival_acquired(state, int(rk)):
			distressed_cnt += 1

	var parts: PackedStringArray = PackedStringArray()
	if war_share_pct >= 0:
		var trend_arrow: String = "↑" if war_share_pct >= 55 else ("↓" if war_share_pct <= 40 else "→")
		parts.append("标准份额 %d%% %s（剩%d月）" % [war_share_pct, trend_arrow, war_months_left])
	elif held_active > 0:
		parts.append("持标 %d 项（月授权 %s）" % [held_active, ThemeFactory.fmt_compact_money(monthly_roy)])
	if min_cliff_m >= 0:
		parts.append("断崖转型剩 %d 月" % min_cliff_m)
	if distressed_cnt > 0:
		parts.append("寒冬6折待购 %d 家" % distressed_cnt)
	var eco_lv: int = clampi(state.ecosystem_level, 0, 3)
	var eco_devs: int = maxi(0, state.ecosystem_devs)
	var ov_mkts: Array = state.overseas_markets.duplicate()
	var ov_cnt: int = ov_mkts.size()
	if eco_lv > 0:
		parts.append("开放生态 Lv%d（%d开发者）" % [eco_lv, eco_devs])
	if ov_cnt > 0:
		parts.append("海外出海 %d 区" % ov_cnt)

	return {
		"active_war": active_war,
		"war_name": war_name,
		"war_share_pct": war_share_pct,
		"war_months_left": war_months_left,
		"standards_held_count": held.size(),
		"standards_active_count": held_active,
		"monthly_std_royalty": monthly_roy,
		"active_cliff_count": active_cliff_cnt,
		"cliff_months_left": min_cliff_m,
		"cliff_success_count": _get_int(state, &"cliff_success_count", 0),
		"distressed_count": distressed_cnt,
		"ecosystem_level": eco_lv,
		"ecosystem_devs": eco_devs,
		"ecosystem_revenue_total": state.ecosystem_revenue_total,
		"ecosystem_shield_pct": int(round(ecosystem_demand_shield(state) * 100.0)),
		"overseas_count": ov_cnt,
		"overseas_markets": ov_mkts,
		"overseas_revenue_total": state.overseas_revenue_total,
		"curtain_line": " · ".join(parts),
	}


# ---------- L1 · 平台开放生态（2014+） ----------

static func ecosystem_demand_shield(state: GameState) -> float:
	if state == null:
		return 0.0
	var base_shield: float = 0.0
	match clampi(state.ecosystem_level, 0, 3):
		1:
			base_shield = 0.06
		2:
			base_shield = 0.12
		3:
			base_shield = 0.18
	if base_shield > 0.0 and int(state.story_flags.get("eco_shield_halved_until", -1)) > state.turn_index:
		return base_shield * 0.5
	return base_shield


static func _count_active_high_own(state: GameState, min_score: int) -> int:
	var cnt: int = 0
	for op_v in state.own_products:
		var op: Dictionary = op_v as Dictionary
		if bool(op.get("obsolete", false)):
			continue
		if int(op.get("weighted_score", 0)) >= min_score:
			cnt += 1
	return cnt


static func _active_own_count(state: GameState) -> int:
	var cnt: int = 0
	for op_v in state.own_products:
		var op: Dictionary = op_v as Dictionary
		if not bool(op.get("obsolete", false)):
			cnt += 1
	return cnt


static func _active_standards_count(state: GameState) -> int:
	var held: Array = _get_arr(state, &"standards_held")
	var cnt: int = 0
	for sh_v in held:
		if int((sh_v as Dictionary).get("until_turn", -1)) >= state.turn_index:
			cnt += 1
	return cnt


static func ecosystem_upgrade_info(state: GameState, _data: DataLoader = null) -> Dictionary:
	if state == null:
		return {"level": 0, "max_level": 3, "level_name": "未建平台生态", "unlocked": false, "can_upgrade": false, "is_max": false, "block_reason": "无有效存档状态"}
	var cur_lv: int = clampi(state.ecosystem_level, 0, 3)
	var lv_name: String = "未建平台生态" if cur_lv == 0 else String((ECOSYSTEM_TIERS[cur_lv - 1] as Dictionary).get("name", "开放生态"))
	var unlocked: bool = state.year >= ECOSYSTEM_UNLOCK_YEAR
	var shield_pct: int = int(round(ecosystem_demand_shield(state) * 100.0))
	if cur_lv >= 3:
		return {
			"level": cur_lv,
			"max_level": 3,
			"level_name": lv_name,
			"unlocked": unlocked,
			"devs": state.ecosystem_devs,
			"revenue_total": state.ecosystem_revenue_total,
			"shield_pct": shield_pct,
			"can_upgrade": false,
			"is_max": true,
			"next_level": 3,
			"next_name": lv_name,
			"next_cost": 0,
			"next_maint": 0,
			"next_shield_pct": shield_pct,
			"block_reason": "平台开放生态已臻行业最高底座标准（Lv3）。",
		}
	var nxt: Dictionary = ECOSYSTEM_TIERS[cur_lv] as Dictionary
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var cloud_disc: float = 0.85 if state.rd_tech_platforms.has("cloud_arch") else 1.0
	var cost: int = int(round(float(int(nxt["base_cost"])) * ops_m * cloud_disc / 10000.0)) * 10000
	var maint: int = int(round(float(int(nxt["maint_base"])) * ops_m / 1000.0)) * 1000
	var req_year: int = int(nxt["unlock_year"])
	var req_rep: int = int(nxt["req_rep"])
	var req_own_h: int = int(nxt["req_own_high"])
	var req_own_sc: int = int(nxt["req_own_score"])
	var req_devs: int = int(nxt["req_devs"])
	var cur_own_h: int = _count_active_high_own(state, req_own_sc)
	var high_75_n: int = mini(5, _count_active_high_own(state, 75))
	var mkt_s_est: float = maxf(1.0, EstateSim.era_market_scale(state.year) / 5.0)
	var unit_dev_rev: float = float(int(nxt["rev_per_dev"])) * mkt_s_est * (1.0 + 0.08 * float(high_75_n))
	var seed_d_est: int = mini(int(round(float(int(nxt["dev_cap"])) * wonder_dev_cap_mult(state))), state.ecosystem_devs + int(nxt.get("seed_devs", 50)))
	var first_gross_est: int = int(round(float(seed_d_est) * unit_dev_rev))
	var first_maint_est: int = int(round(float(int(nxt["maint_base"])) * ops_m * (1.0 + float(seed_d_est) / 2500.0)))
	var first_net_est: int = first_gross_est - first_maint_est
	var net_per_dev: float = maxf(1.0, unit_dev_rev - float(int(nxt["maint_base"])) * ops_m / 2500.0)
	var breakeven_devs: int = clampi(ceili(float(int(nxt["maint_base"])) * ops_m / net_per_dev), 1, int(nxt["dev_cap"]))
	var has_std_bypass: bool = (cur_lv + 1 == 3) and _active_standards_count(state) >= 1 and cur_own_h >= 2
	var own_ok: bool = cur_own_h >= req_own_h or has_std_bypass
	var reason: String = ""
	if state.year < req_year:
		reason = "需至 %d 年后解锁【%s】。" % [req_year, String(nxt["name"])]
	elif state.reputation < req_rep:
		reason = "企业声望不足（需 %d，当前 %d）。" % [req_rep, state.reputation]
	elif not own_ok:
		reason = "需至少 %d 款在售 ≥%d 分自研产品（当前 %d 款）。" % [req_own_h, req_own_sc, cur_own_h]
	elif state.ecosystem_devs < req_devs:
		reason = "第三方开发者规模不足（需 %d 人，当前 %d 人）。" % [req_devs, state.ecosystem_devs]
	elif state.cash < cost:
		reason = "现金不足（需 %s，当前 %s）。" % [ThemeFactory.fmt_compact_money(cost), ThemeFactory.fmt_compact_money(state.cash)]
	return {
		"level": cur_lv,
		"max_level": 3,
		"level_name": lv_name,
		"unlocked": unlocked,
		"devs": state.ecosystem_devs,
		"revenue_total": state.ecosystem_revenue_total,
		"shield_pct": shield_pct,
		"can_upgrade": reason.is_empty(),
		"is_max": false,
		"next_level": cur_lv + 1,
		"next_name": String(nxt["name"]),
		"next_desc": String(nxt["desc"]),
		"next_cost": cost,
		"next_maint": maint,
		"next_seed_devs": seed_d_est,
		"next_first_net": first_net_est,
		"next_breakeven_devs": breakeven_devs,
		"next_shield_pct": int(round(float(nxt["shield"]) * 100.0)),
		"req_year": req_year,
		"req_rep": req_rep,
		"req_own_high": req_own_h,
		"req_own_score": req_own_sc,
		"req_devs": req_devs,
		"cur_own_high": cur_own_h,
		"block_reason": reason,
	}


static func upgrade_ecosystem(state: GameState, data: DataLoader = null) -> Dictionary:
	var info: Dictionary = ecosystem_upgrade_info(state, data)
	if not bool(info.get("can_upgrade", false)):
		return {"ok": false, "msg": String(info.get("block_reason", "当前暂不满足平台生态升级条件。"))}
	var nxt_lv: int = int(info["next_level"])
	var tier: Dictionary = ECOSYSTEM_TIERS[clampi(nxt_lv - 1, 0, ECOSYSTEM_TIERS.size() - 1)] as Dictionary
	var cost: int = int(info["next_cost"])
	var nxt_name: String = String(info["next_name"])
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	state.ecosystem_level = nxt_lv
	var seed_devs: int = int(tier.get("seed_devs", 30))
	var dev_cap_up: int = int(round(float(int(tier["dev_cap"])) * wonder_dev_cap_mult(state)))
	state.ecosystem_devs = mini(dev_cap_up, state.ecosystem_devs + seed_devs)
	state.add_reputation(int(tier.get("rep_reward", 3)))
	state.add_chronicle("开放生态", "斥资 %s 将开放平台升级至 Lv%d【%s】，首批入驻 %d 名开发者，自研需求护城河 +%d%%！" % [
		ThemeFactory.fmt_compact_money(cost), nxt_lv, nxt_name, seed_devs, int(info["next_shield_pct"])
	])
	return {
		"ok": true,
		"level": state.ecosystem_level,
		"devs": state.ecosystem_devs,
		"cost": cost,
		"msg": "开放平台已升级至 Lv%d【%s】（投入 %s · 开发者 +%d · 护城河 +%d%% · 声望 %s）！" % [
			nxt_lv, nxt_name, ThemeFactory.fmt_compact_money(cost), seed_devs, int(info["next_shield_pct"]), GameState.fmt_rep_delta(state.rep_last_delta)
		],
	}


static func _step_ecosystem_monthly(state: GameState, _data: DataLoader, rng: RandomNumberGenerator, events: Array) -> int:
	if state == null or state.ecosystem_level <= 0:
		return 0
	var lv: int = clampi(state.ecosystem_level, 1, 3)
	var tier: Dictionary = ECOSYSTEM_TIERS[lv - 1] as Dictionary
	var active_own: int = _active_own_count(state)
	var high_own: int = _count_active_high_own(state, 75)
	var held_std: int = _active_standards_count(state)
	var has_recent_rd: bool = not state.active_projects.is_empty()
	if not has_recent_rd:
		for op_v in state.own_products:
			var op: Dictionary = op_v as Dictionary
			if not bool(op.get("obsolete", false)) and int(op.get("age_months", 99)) <= 36:
				has_recent_rd = true
				break

	var dev_cap: int = int(round(float(int(tier["dev_cap"])) * wonder_dev_cap_mult(state)))
	if active_own <= 0 or not has_recent_rd:
		# 无在售自研或长期缺研发迭代：开发者流失 10%
		var churn: int = maxi(1, int(ceil(float(state.ecosystem_devs) * 0.10))) if state.ecosystem_devs > 0 else 0
		state.ecosystem_devs = maxi(0, state.ecosystem_devs - churn)
	else:
		var base_gain: int = (6 + high_own * 4 + held_std * 6) * lv
		if bool(state.story_flags.get("late_eco_open", false)):
			base_gain = int(round(float(base_gain) * 1.25))
		if bool(state.story_flags.get("late_ai_open_base", false)):
			base_gain = int(round(float(base_gain) * 1.20))
		if bool(state.story_flags.get("eco_open_toolchain", false)):
			base_gain = int(round(float(base_gain) * 1.20))
		var eco_kit_m: float = float(OperationsSim.tech_platform_bonuses(state, "").get("eco_dev_mult", 1.0))
		if eco_kit_m > 1.01:
			base_gain = int(round(float(base_gain) * eco_kit_m))
		if state.ecosystem_devs < dev_cap:
			state.ecosystem_devs = mini(dev_cap, state.ecosystem_devs + maxi(2, base_gain))

	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var mkt_s: float = maxf(1.0, EstateSim.era_market_scale(state.year) / 5.0)
	var gross_rev: int = int(round(float(state.ecosystem_devs) * float(int(tier["rev_per_dev"])) * mkt_s * (1.0 + 0.08 * float(mini(5, high_own))) * rng.randf_range(0.94, 1.08)))
	if active_own <= 0:
		gross_rev = int(round(float(gross_rev) * 0.35))
	var rev_halved: bool = int(state.story_flags.get("eco_rev_halved_until", -1)) > state.turn_index
	if rev_halved:
		gross_rev = int(round(float(gross_rev) * 0.50))
	var maint_fee: int = int(round(float(int(tier["maint_base"])) * ops_m * (1.0 + float(state.ecosystem_devs) / 2500.0)))
	var net_eco: int = gross_rev - maint_fee

	state.cash += net_eco
	if gross_rev > 0:
		state.total_revenue += gross_rev
		state.record_ledger("other_operating_rev", gross_rev)
	if maint_fee > 0:
		state.record_ledger("operating_expense", maint_fee)
	if net_eco > 0:
		state.ecosystem_revenue_total += net_eco

	if net_eco != 0 and (state.month in [3, 6, 9, 12] or state.ecosystem_revenue_total == net_eco):
		events.append({
			"type": "ecosystem_revenue",
			"room": "finance",
			"title": "开放生态月度分成 · Lv%d" % lv,
			"amount": net_eco,
			"text": "平台入驻开发者 %d 人，本月生态分成 %s − 运维补贴 %s = 净收益 %s%s。" % [
				state.ecosystem_devs,
				ThemeFactory.fmt_compact_money(gross_rev),
				ThemeFactory.fmt_compact_money(maint_fee),
				ThemeFactory.fmt_compact_money(net_eco),
				"（缺自研迭代，开发者流失 10%%）" if (active_own <= 0 or not has_recent_rd) else "",
			],
		})
	return net_eco


# ---------- L2 · 全球化出海远征（2016+） ----------

static func _overseas_region_maint(state: GameState, rdef: Dictionary) -> int:
	var ops_m: float = EstateSim.era_ops_mult(state.year) if state != null else 1.0
	var base_m: int = int(rdef.get("maint_base", 15000))
	return maxi(1000, int(round(float(base_m) * ops_m / 1000.0)) * 1000)


static func _overseas_own_portfolio_stats(state: GameState) -> Dictionary:
	var active_own_cnt: int = 0
	var own_gp_base: int = 0
	var new_launches: int = 0
	var has_fresh: bool = false
	for op_v in state.own_products:
		var op: Dictionary = op_v as Dictionary
		if bool(op.get("obsolete", false)):
			continue
		active_own_cnt += 1
		if int(op.get("age_months", 99)) <= 36:
			has_fresh = true
		if int(op.get("age_months", -1)) == 0 and not op.has("last_month_sold"):
			new_launches += 1
		var sold_u: int = maxi(0, int(op.get("last_month_sold", 0)))
		var unit_m: int = maxi(0, int(op.get("sell_price", 0)) - int(op.get("unit_cost", 0)))
		own_gp_base += sold_u * unit_m
	if new_launches > 0:
		# 仅对尚未经历销售结算的新品提供首月保底，老产品卖出一件不应导致保底消失。
		var launch_floor := mini(new_launches, 4) * roundi(14000.0 * EstateSim.era_ops_mult(state.year))
		own_gp_base = maxi(own_gp_base, launch_floor)
	var is_stale: bool = active_own_cnt > 0 and not has_fresh
	var fresh_mult: float = 0.60 if is_stale else 1.0
	return {
		"active_own_cnt": active_own_cnt,
		"own_gp_base": own_gp_base,
		"has_fresh": has_fresh,
		"is_stale": is_stale,
		"fresh_mult": fresh_mult,
	}


static func _overseas_region_affinity(state: GameState, rdef: Dictionary) -> Dictionary:
	if state == null or rdef.is_empty():
		return {"mult": 1.0, "match_ratio": 0.0}
	var rid: String = String(rdef.get("id", ""))
	var fav_cats: Array = rdef.get("favored_cats", []) as Array
	var total_w: float = 0.0
	var match_w: float = 0.0
	for op_v in state.own_products:
		var op: Dictionary = op_v as Dictionary
		if bool(op.get("obsolete", false)):
			continue
		var sold_u: int = maxi(0, int(op.get("last_month_sold", 0)))
		var unit_m: int = maxi(0, int(op.get("sell_price", 0)) - int(op.get("unit_cost", 0)))
		var w: float = float(sold_u * unit_m) if (sold_u > 0 and unit_m > 0) else maxf(1000.0, float(op.get("base_price", 1000)))
		total_w += w
		var cid: int = int(op.get("category_id", -1))
		var sc: int = int(op.get("weighted_score", 0))
		var in_fav: bool = _has_cat(fav_cats, cid)
		var fit: float = 0.0
		if rid == "na":
			if in_fav and sc >= 82:
				fit = 1.0
			elif sc >= 82:
				fit = 0.85
			elif in_fav:
				fit = 0.65
		else:
			if in_fav:
				fit = 1.0
			elif rid == "eu" and String(op.get("kind", "")) == "software":
				fit = 0.65
		match_w += w * fit
	if total_w <= 0.0:
		return {"mult": 0.0, "match_ratio": 0.0}
	var ratio: float = clampf(match_w / total_w, 0.0, 1.0)
	var mult: float = lerpf(0.75, 1.20, ratio)
	return {"mult": snappedf(mult, 0.01), "match_ratio": snappedf(ratio, 0.01)}


static func _effective_overseas_rate(state: GameState, rdef: Dictionary) -> float:
	var rid: String = String(rdef.get("id", ""))
	var rate: float = float(rdef.get("margin_rate", 0.14))
	if state != null:
		if rid == "sea" and bool(state.story_flags.get("late_sea_direct", false)):
			rate += 0.03
		if rid == "eu" and bool(state.story_flags.get("late_eu_compliance", false)):
			rate += 0.02
		rate += wonder_overseas_bonus(state)
	return rate


# ---------- L3 · 后期战略产业奇观（2016+） ----------

static func has_wonder(state: GameState, wonder_id: String) -> bool:
	return state != null and state.wonders_built.has(wonder_id)


static func wonders_book_value(state: GameState) -> int:
	if state == null or state.wonders_built.is_empty():
		return 0
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var total_v: int = 0
	for w_v in WONDER_DEFS:
		var w: Dictionary = w_v as Dictionary
		if state.wonders_built.has(String(w["id"])):
			var cur_cost: int = int(round(float(int(w["base_cost"])) * ops_m / 100000.0)) * 100000
			total_v += int(round(float(cur_cost) * WONDER_ASSET_BOOK_RATIO / 100000.0)) * 100000
	return total_v


static func wonder_demand_bonus(state: GameState) -> float:
	return 0.10 if has_wonder(state, "global_hq") else 0.0


static func wonder_rd_speed_bonus(state: GameState) -> float:
	return 0.15 if has_wonder(state, "ai_compute") else 0.0


static func wonder_rd_quality_bonus(state: GameState) -> int:
	return 2 if has_wonder(state, "ai_compute") else 0


static func wonder_hw_discount(state: GameState) -> float:
	return 0.10 if has_wonder(state, "chip_fab") else 0.0


static func wonder_factory_cap_bonus(state: GameState) -> float:
	return 0.20 if has_wonder(state, "chip_fab") else 0.0


static func wonder_overseas_bonus(state: GameState) -> float:
	return 0.12 if has_wonder(state, "global_hq") else 0.0


static func wonder_dev_cap_mult(state: GameState) -> float:
	return 1.25 if has_wonder(state, "ai_compute") else 1.0


static func wonder_info(state: GameState, _data: DataLoader = null) -> Array:
	var out: Array = []
	if state == null:
		return out
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	for w_v in WONDER_DEFS:
		var w: Dictionary = w_v as Dictionary
		var wid: String = String(w["id"])
		var built: bool = has_wonder(state, wid)
		var req_yr: int = int(w["unlock_year"])
		var req_rep: int = int(w["req_rep"])
		var cost: int = int(round(float(int(w["base_cost"])) * ops_m / 100000.0)) * 100000
		var maint: int = int(round(float(int(w["maint_base"])) * ops_m / 10000.0)) * 10000
		var reason: String = ""
		if built:
			reason = "已竣工投产。"
		elif state.year < req_yr:
			reason = "需至 %d 年后解锁立项。" % req_yr
		elif state.reputation < req_rep:
			reason = "企业声望不足（需 %d，当前 %d）。" % [req_rep, state.reputation]
		elif state.cash < cost:
			reason = "现金不足（需 %s，当前 %s）。" % [ThemeFactory.fmt_compact_money(cost), ThemeFactory.fmt_compact_money(state.cash)]
		out.append({
			"id": wid,
			"name": String(w["name"]),
			"short_name": String(w["short_name"]),
			"unlock_year": req_yr,
			"req_rep": req_rep,
			"cost": cost,
			"maint": maint,
			"rep_reward": int(w["rep_reward"]),
			"effect_summary": String(w["effect_summary"]),
			"desc": String(w["desc"]),
			"built": built,
			"can_build": (not built) and reason.is_empty(),
			"block_reason": reason,
		})
	return out


static func build_wonder(state: GameState, data: DataLoader, wonder_id: String) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "状态未就绪。"}
	var info: Dictionary = {}
	for w_v in wonder_info(state, data):
		var wd: Dictionary = w_v as Dictionary
		if String(wd["id"]) == wonder_id:
			info = wd
			break
	if info.is_empty():
		return {"ok": false, "msg": "未找到对应战略产业奇观。"}
	if not bool(info.get("can_build", false)):
		return {"ok": false, "msg": String(info.get("block_reason", "当前暂不满足建造条件。"))}
	var cost: int = int(info["cost"])
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	state.wonders_built.append(wonder_id)
	state.add_reputation(int(info["rep_reward"]))
	state.add_chronicle("产业奇观", "斥资 %s 落成战略奇观【%s】！中关村天际线同步点亮专属光效！" % [
		ThemeFactory.fmt_compact_money(cost), String(info["name"])
	])
	return {
		"ok": true,
		"wonder_id": wonder_id,
		"cost": cost,
		"msg": "战略奇观【%s】圆满竣工！（投入 %s · 声望 %s · %s）" % [
			String(info["name"]), ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta), String(info["effect_summary"])
		],
	}


static func _step_wonders_monthly(state: GameState, _events: Array) -> void:
	if state == null or state.wonders_built.is_empty():
		return
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var total_maint: int = 0
	for w_v in WONDER_DEFS:
		var w: Dictionary = w_v as Dictionary
		if state.wonders_built.has(String(w["id"])):
			total_maint += int(round(float(int(w["maint_base"])) * ops_m / 10000.0)) * 10000
	if total_maint > 0:
		state.cash -= total_maint
		state.record_ledger("operating_expense", total_maint)


static func overseas_market_info(state: GameState, _data: DataLoader = null) -> Array:
	var out: Array = []
	if state == null:
		return out
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var pf: Dictionary = _overseas_own_portfolio_stats(state)
	var active_own_cnt: int = int(pf["active_own_cnt"])
	var own_gp_base: int = int(pf["own_gp_base"])
	var is_stale: bool = bool(pf["is_stale"])
	var fresh_mult: float = float(pf["fresh_mult"])
	var last_pnl_raw: Variant = state.story_flags.get("overseas_last_pnl", {})
	var last_pnl_map: Dictionary = (last_pnl_raw as Dictionary) if (last_pnl_raw is Dictionary) else {}
	for r_v in OVERSEAS_REGIONS:
		var r: Dictionary = r_v as Dictionary
		var rid: String = String(r["id"])
		var req_year: int = maxi(1984, int(r["unlock_year"]) - int(state.founder_talent().get("early_overseas_years", 0)))
		var req_rep: int = int(r["req_rep"])
		var req_cnt: int = int(r["req_own_count"])
		var req_sc: int = int(r["req_own_score"])
		var gnd_chk: Dictionary = GlobalTradeSim.ensure_nodes(state).get(rid, {}) as Dictionary
		var already_export: bool = bool(gnd_chk.get("export_open", false))
		var eff_base_cost: int = GlobalTradeSim.WAREHOUSE_BASE_COST if already_export else int(r["base_cost"])
		var cost: int = int(round(float(eff_base_cost) * ops_m / 1000.0)) * 1000
		var est_maint: int = _overseas_region_maint(state, r)
		var aff: Dictionary = _overseas_region_affinity(state, r)
		var aff_mult: float = float(aff["mult"])
		var eff_rate: float = _effective_overseas_rate(state, r)
		var est_gross: int = clampi(int(round(float(own_gp_base) * eff_rate * aff_mult * fresh_mult)), 0, int(round(float(own_gp_base) * 0.42))) if active_own_cnt > 0 else 0
		var est_net: int = est_gross - est_maint
		var last_rec: Dictionary = (last_pnl_map.get(rid, {}) as Dictionary) if last_pnl_map.has(rid) else {}
		var expanded: bool = state.overseas_markets.has(rid) and (String(gnd_chk.get("tier", "")) == "brand" or not bool(gnd_chk.get("pre_unlocked", false)))
		var last_net: int = int(last_rec.get("net", est_net)) if (expanded and not last_rec.is_empty()) else est_net
		var unlocked: bool = state.year >= req_year
		var cur_own: int = _count_active_high_own(state, req_sc)
		var reason: String = ""
		if expanded:
			reason = "已开拓该海外区域。"
		elif not unlocked:
			reason = "需至 %d 年后解锁出海远征。" % req_year
		elif state.reputation < req_rep:
			reason = "企业声望不足（需 %d，当前 %d）。" % [req_rep, state.reputation]
		elif cur_own < req_cnt:
			reason = "需至少 %d 款在售 ≥%d 分自研产品（当前 %d 款）。" % [req_cnt, req_sc, cur_own]
		elif state.cash < cost:
			reason = "现金不足（需 %s，当前 %s）。" % [ThemeFactory.fmt_compact_money(cost), ThemeFactory.fmt_compact_money(state.cash)]
		out.append({
			"id": rid,
			"name": String(r["name"]),
			"short_name": String(r["short_name"]),
			"unlock_year": req_year,
			"unlocked": unlocked,
			"expanded": expanded,
			"cost": cost,
			"est_monthly_maint": est_maint,
			"margin_rate": float(r["margin_rate"]),
			"tariff_risk": float(r["tariff_risk"]),
			"favored_cats": (r.get("favored_cats", []) as Array).duplicate(),
			"affinity_hint": String(r.get("affinity_hint", "")),
			"affinity_mult": aff_mult,
			"affinity_pct": int(round(aff_mult * 100.0)),
			"is_stale": is_stale,
			"est_monthly_gross": est_gross,
			"est_monthly_net": est_net,
			"last_monthly_net": last_net,
			"can_withdraw": expanded,
			"req_rep": req_rep,
			"req_own_count": req_cnt,
			"req_own_score": req_sc,
			"cur_own_high": cur_own,
			"can_expand": reason.is_empty(),
			"block_reason": reason,
			"desc": String(r["desc"]),
		})
	return out


static func _region_def_by_id(region_id: String) -> Dictionary:
	for r_v in OVERSEAS_REGIONS:
		var r: Dictionary = r_v as Dictionary
		if String(r["id"]) == region_id:
			return r
	return {}


static func expand_overseas_market(state: GameState, data: DataLoader, region_id: String) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "无有效存档状态。"}
	var info_list: Array = overseas_market_info(state, data)
	var target: Dictionary = {}
	for item_v in info_list:
		var item: Dictionary = item_v as Dictionary
		if String(item["id"]) == region_id:
			target = item
			break
	if target.is_empty():
		return {"ok": false, "msg": "未知的海外区域：%s。" % region_id}
	if not bool(target.get("can_expand", false)):
		return {"ok": false, "msg": String(target.get("block_reason", "暂不满足出海条件。"))}
	var rdef: Dictionary = _region_def_by_id(region_id)
	var cost: int = int(target["cost"])
	var r_name: String = String(target["name"])
	state.cash -= cost
	state.record_ledger("investing_out", cost)
	if not state.overseas_markets.has(region_id):
		state.overseas_markets.append(region_id)
	if GlobalTradeSim.NODES.has(region_id):
		var gnd: Dictionary = GlobalTradeSim.ensure_nodes(state)[region_id] as Dictionary
		gnd["export_open"] = true
		gnd["warehouse"] = true
		gnd["tier"] = "brand"
		gnd["pre_unlocked"] = false
		GlobalTradeSim.sync_overseas_markets(state)
	state.add_reputation(int(rdef.get("rep_reward", 3)))
	state.add_chronicle("全球出海", "斥资 %s 成功开拓【%s】，开启全球化增量营收通道！" % [ThemeFactory.fmt_compact_money(cost), r_name])
	return {
		"ok": true,
		"region_id": region_id,
		"cost": cost,
		"overseas_count": state.overseas_markets.size(),
		"msg": "已成功开拓【%s】（投入 %s · 声望 %s），自研产品将按月结算海外增量净营收！" % [
			r_name, ThemeFactory.fmt_compact_money(cost), GameState.fmt_rep_delta(state.rep_last_delta)
		],
	}


static func withdraw_overseas_market(state: GameState, region_id: String) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "无有效存档状态。"}
	var idx: int = state.overseas_markets.find(region_id)
	if idx < 0:
		return {"ok": false, "msg": "当前未在【%s】开展海外业务，无需撤出。" % region_id}
	var rdef: Dictionary = _region_def_by_id(region_id)
	var r_name: String = String(rdef.get("name", region_id))
	for odm_v in state.global_odm_active:
		if String((odm_v as Dictionary).get("node_id", "")) == region_id:
			return {"ok": false, "msg": "【%s】尚有履约中的跨境 ODM 合同，须待合同完结后再撤出该节点。" % r_name}
	for tb_v in state.trade_batches:
		if String((tb_v as Dictionary).get("node_id", "")) == region_id:
			return {"ok": false, "msg": "【%s】尚有在途外贸货批未到港，请待批次结算完毕后再撤出。" % r_name}
	state.overseas_markets.remove_at(idx)
	if GlobalTradeSim.NODES.has(region_id):
		var gnd_w: Dictionary = GlobalTradeSim.ensure_nodes(state)[region_id] as Dictionary
		gnd_w["export_open"] = false
		gnd_w["warehouse"] = false
		gnd_w["contract_ocean"] = false
		gnd_w["tier"] = "import" if bool(gnd_w.get("import_open", false)) else "none"
	var last_pnl_raw: Variant = state.story_flags.get("overseas_last_pnl", {})
	if last_pnl_raw is Dictionary:
		var pnl_d: Dictionary = (last_pnl_raw as Dictionary).duplicate(true)
		pnl_d.erase(region_id)
		state.story_flags["overseas_last_pnl"] = pnl_d
	state.add_chronicle("海外止损", "主动撤出【%s】海外运营，停缴月度合规与渠道支出（保留历史出海营收 %s，日后可重开）。" % [
		r_name, ThemeFactory.fmt_compact_money(state.overseas_revenue_total)
	])
	return {
		"ok": true,
		"region_id": region_id,
		"overseas_count": state.overseas_markets.size(),
		"msg": "已撤出【%s】海外市场止损（历史累计出海营收 %s 已保留，日后满足条件可重新开拓）。" % [
			r_name, ThemeFactory.fmt_compact_money(state.overseas_revenue_total)
		],
	}


static func _step_overseas_monthly(state: GameState, _data: DataLoader, rng: RandomNumberGenerator, events: Array) -> int:
	if state == null or state.overseas_markets.is_empty():
		return 0
	var pf: Dictionary = _overseas_own_portfolio_stats(state)
	var active_own_cnt: int = int(pf["active_own_cnt"])
	var own_gp_base: int = int(pf["own_gp_base"])
	var is_stale: bool = bool(pf["is_stale"])
	var fresh_mult: float = float(pf["fresh_mult"])

	var total_gross: int = 0
	var total_maint: int = 0
	var hit_tariff: bool = false
	var last_pnl: Dictionary = {}
	var loss_regions: PackedStringArray = PackedStringArray()

	for rid_v in state.overseas_markets:
		var rid: String = String(rid_v)
		var rdef: Dictionary = _region_def_by_id(rid)
		if rdef.is_empty():
			continue
		var rate: float = _effective_overseas_rate(state, rdef)
		var aff_mult: float = float(_overseas_region_affinity(state, rdef)["mult"])
		var wave: float = rng.randf_range(float(rdef["vol_lo"]), float(rdef["vol_hi"]))
		var risk: float = float(rdef["tariff_risk"])
		var tariff_m: float = 1.0
		var reg_tariff: bool = false
		if rng.randf() < risk:
			hit_tariff = true
			reg_tariff = true
			if (rid == "eu" and bool(state.story_flags.get("late_eu_compliance", false))) or (rid == "sea" and bool(state.story_flags.get("late_sea_direct", false))):
				tariff_m = 0.86
			else:
				tariff_m = 0.72
		var reg_gross: int = 0
		if active_own_cnt > 0 and own_gp_base > 0:
			reg_gross = int(round(float(own_gp_base) * rate * aff_mult * fresh_mult * wave * tariff_m))
			reg_gross = clampi(reg_gross, 0, int(round(float(own_gp_base) * 0.42)))
		var reg_maint: int = _overseas_region_maint(state, rdef)
		var reg_net: int = reg_gross - reg_maint
		total_gross += reg_gross
		total_maint += reg_maint
		if reg_net < 0:
			loss_regions.append(String(rdef.get("short_name", rid)))
		last_pnl[rid] = {
			"gross": reg_gross,
			"maint": reg_maint,
			"net": reg_net,
			"tariff_hit": reg_tariff,
			"stale": is_stale,
			"affinity": snappedf(aff_mult, 0.01),
		}

	state.story_flags["overseas_last_pnl"] = last_pnl
	var total_net: int = total_gross - total_maint
	state.cash += total_net
	if total_gross > 0:
		state.total_revenue += total_gross
		state.record_ledger("other_operating_rev", total_gross)
	if total_maint > 0:
		state.record_ledger("operating_expense", total_maint)
	if total_net > 0:
		state.overseas_revenue_total += total_net

	if total_net < 0:
		var reason_parts: PackedStringArray = PackedStringArray()
		if active_own_cnt <= 0:
			reason_parts.append("无在售自研产品")
		elif is_stale:
			reason_parts.append("36月无新品迭代毛利-40%")
		if hit_tariff:
			reason_parts.append("关税/汇率冲击")
		if reason_parts.is_empty():
			reason_parts.append("合规运营成本高于当月海外毛利")
		events.append({
			"type": "overseas_loss",
			"room": "finance",
			"title": "海外市场月度亏损（%d区）" % state.overseas_markets.size(),
			"amount": total_net,
			"text": "海外 %d 区本月毛利 %s − 合规运维 %s = 净亏损 %s（%s；亏损区：%s）。建议迭代适配新品或前往商战面板撤出止损！" % [
				state.overseas_markets.size(),
				ThemeFactory.fmt_compact_money(total_gross),
				ThemeFactory.fmt_compact_money(total_maint),
				ThemeFactory.fmt_compact_money(total_net),
				" / ".join(reason_parts),
				"、".join(loss_regions) if not loss_regions.is_empty() else "海外业务",
			],
		})
	elif total_net > 0 and (state.month in [3, 6, 9, 12] or state.overseas_revenue_total == total_net):
		var notes: PackedStringArray = PackedStringArray()
		if hit_tariff:
			notes.append("部分区域受汇率/关税波动承压")
		if is_stale:
			notes.append("产品老化毛利-40%")
		var note_str: String = "（%s）" % " · ".join(notes) if not notes.is_empty() else ""
		events.append({
			"type": "overseas_revenue",
			"room": "finance",
			"title": "全球出海月度净盈余（%d区）" % state.overseas_markets.size(),
			"amount": total_net,
			"text": "海外 %d 大市场本月毛利 %s − 合规运维 %s = 净收益 %s%s。" % [
				state.overseas_markets.size(),
				ThemeFactory.fmt_compact_money(total_gross),
				ThemeFactory.fmt_compact_money(total_maint),
				ThemeFactory.fmt_compact_money(total_net),
				note_str,
			],
		})
	return total_net


# ---------- 2016-2025 后段 4 场带 neutral_idx 规则型抉择 ----------

static func _check_late_game_decisions(state: GameState, _data: DataLoader, events: Array) -> void:
	if state == null or not state.pending_era_event.is_empty():
		return
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var ev: Dictionary = {}
	var ev_id: String = ""

	if state.year == 2016 and state.month >= 6 and state.month <= 9 and not state.triggered_event_ids.has("late_sea_2016"):
		ev_id = "late_sea_2016"
		var sea_nd: Dictionary = GlobalTradeSim.ensure_nodes(state).get("sea", {}) as Dictionary
		var sea_already: bool = bool(sea_nd.get("export_open", false))
		var cost_jv: int = int(round((70000.0 if sea_already else 110000.0) * ops_m / 10000.0)) * 10000
		var cost_dir: int = int(round((140000.0 if sea_already else 200000.0) * ops_m / 10000.0)) * 10000
		ev = {
			"id": ev_id,
			"is_highlight": true,
			"neutral_idx": 0,
			"year": state.year,
			"month": state.month,
			"art_key": "event_mobile_wave",
			"chain_tag": "全球化出海",
			"title": "【出海深耕 · 2016】东南亚移动互联网品牌升级战" if sea_already else "【出海破冰 · 2016】东南亚数字浪潮抢滩战",
			"desc": "东南亚移动互联网用户爆发式增长。我方早年已打通东南亚外贸航线，如今正是升级本地品牌直营驻地与海外仓枢纽的黄金窗口：" if sea_already else "东南亚移动互联网用户爆发式增长，国产软硬件出海迎来黄金窗口。你要如何布局公司海外第一站？",
			"choices": [
				{
					"label": "维持现有渠道稳健深耕（¥0 · 稳健保守 · 全员忠诚+3）",
					"action": "late_neutral",
					"loyalty_all": 3,
					"note": "选择维持稳健节奏深耕基本盘，团队军心更加稳定。",
				},
				{
					"label": ("升级东南亚合资海外仓驻地（投入 %s · 升阶品牌驻地+海外仓 · 声望+3）" if sea_already else "合资东南亚本地渠道（投入 %s · 立即开通东南亚品牌驻地 · 声望+3）") % ThemeFactory.fmt_compact_money(cost_jv),
					"action": "late_sea_jv",
					"late_cost": cost_jv,
				},
				{
					"label": ("重资升级东南亚直营旗舰网（投入 %s · 品牌驻地+区域定制+出海毛利+3%% · 声望+5）" if sea_already else "重资自建海外直营体系（投入 %s · 开拓东南亚直营仓且出海毛利+3%% · 声望+5）") % ThemeFactory.fmt_compact_money(cost_dir),
					"action": "late_sea_direct",
					"late_cost": cost_dir,
				},
			],
		}
	elif state.year == 2018 and state.month >= 5 and state.month <= 8 and not state.triggered_event_ids.has("late_eco_2018"):
		ev_id = "late_eco_2018"
		var cost_open: int = int(round(280000.0 * ops_m / 10000.0)) * 10000
		var harvest_gain: int = int(round(160000.0 * ops_m / 10000.0)) * 10000
		ev = {
			"id": ev_id,
			"is_highlight": true,
			"neutral_idx": 0,
			"year": state.year,
			"month": state.month,
			"art_key": "era_2010s",
			"chain_tag": "开放平台生态",
			"title": "【开放生态 · 2018】开源开发者生态大会",
			"desc": "云原生与开源社区成为科技巨头必争之地，数千名独立开发者期待你的平台路线表态：",
			"choices": [
				{
					"label": "稳健开放技术文档与接口（¥0 · 零风险稳步共建 · 声望+2）",
					"action": "late_eco_steady",
				},
				{
					"label": "重金补贴开源开发者生态（投入 %s · 生态升级/开发者+80 · 增速永久+25%% · 声望+5）" % ThemeFactory.fmt_compact_money(cost_open),
					"action": "late_eco_open",
					"late_cost": cost_open,
				},
				{
					"label": "闭源高毛利收割核心企业客（+%s · 短期变现 · 开发者-15%% · 声望-2）" % ThemeFactory.fmt_compact_money(harvest_gain),
					"action": "late_eco_closed",
					"harvest_gain": harvest_gain,
				},
			],
		}
	elif state.year == 2020 and state.month >= 7 and state.month <= 10 and not state.triggered_event_ids.has("late_eu_2020"):
		ev_id = "late_eu_2020"
		var eu_nd: Dictionary = GlobalTradeSim.ensure_nodes(state).get("eu", {}) as Dictionary
		var eu_already: bool = bool(eu_nd.get("export_open", false))
		var cost_eu: int = int(round((150000.0 if eu_already else 220000.0) * ops_m / 10000.0)) * 10000
		var cost_oem: int = int(round(120000.0 * ops_m / 10000.0)) * 10000
		ev = {
			"id": ev_id,
			"is_highlight": true,
			"neutral_idx": 0,
			"year": state.year,
			"month": state.month,
			"art_key": "era_2020s",
			"chain_tag": "全球合规出海",
			"title": "【全球供应链 · 2020】欧洲本地化合规中心升级" if eu_already else "【全球供应链 · 2020】欧洲合规与海外架构重构",
			"desc": "欧洲数据隐私法规全面收紧。我方既有欧洲出口业务亟待升级本地数据合规中心与品牌直营仓：" if eu_already else "全球供应链与数据隐私法规剧变，欧洲高端客户要求本地化数据合规认证。请拍板海外应对策略：",
			"choices": [
				{
					"label": "收缩聚焦国内大循环（¥0 · 严守现金流 · 在研进度+10%%）",
					"action": "late_neutral",
					"rd_progress": 10.0,
					"note": "选择聚焦国内大循环，确保现金流安全并加速主力项目攻关。",
				},
				{
					"label": ("升级欧洲本地数据合规中心与直营仓（投入 %s · 免隐私合规折损+抗关税 · 声望+5）" if eu_already else "投入欧洲本地合规中心（投入 %s · 开通欧洲品牌驻地且免隐私折损 · 声望+5）") % ThemeFactory.fmt_compact_money(cost_eu),
					"action": "late_eu_compliance",
					"late_cost": cost_eu,
				},
				{
					"label": "借壳海外代工曲线出海（投入 %s · 4月销量+8%% · 声望+2）" % ThemeFactory.fmt_compact_money(cost_oem),
					"action": "late_eu_oem",
					"late_cost": cost_oem,
				},
			],
		}
	elif (state.year == 2017 or state.year == 2021) and state.month >= 3 and state.month <= 11 and state.ecosystem_level >= 1:
		var clash_id: String = "eco_clash_%d" % state.year
		var active_rvs: Array = RivalAiSim.active_rivals(state)
		if not state.triggered_event_ids.has(clash_id) and not active_rvs.is_empty():
			ev_id = clash_id
			var lead_rv: Dictionary = active_rvs[0] as Dictionary
			for rv_v in active_rvs:
				var rv_d: Dictionary = rv_v as Dictionary
				if int(rv_d.get("cash", 0)) > int(lead_rv.get("cash", 0)):
					lead_rv = rv_d
			var rv_id: int = int(lead_rv.get("id", -1))
			var rv_name: String = String(lead_rv.get("name", "头部友商"))
			var match_cost: int = int(round((140000.0 + 40000.0 * float(clampi(state.ecosystem_level, 1, 3))) * ops_m / 10000.0)) * 10000
			ev = {
				"id": ev_id,
				"is_highlight": true,
				"neutral_idx": 0,
				"year": state.year,
				"month": state.month,
				"art_key": "event_ai_compute",
				"chain_tag": "生态补贴争夺战",
				"title": "【生态抢人大战 · %d】%s 重金补贴挖角我方开发者！" % [state.year, rv_name],
				"desc": "【%s】宣布推出亿元开发者迁移基金与首年零抽成计划，精准挖角我方 Lv%d 开放平台上的第三方开发者（当前 %d 人）。请你拍板应对方案：" % [
					rv_name, state.ecosystem_level, state.ecosystem_devs
				],
				"choices": [
					{
						"label": "坚守毛利不跟进补贴（¥0 · 开发者流失20%% · 生态护城河6个月临时减半）",
						"action": "eco_clash_hold",
						"rival_id": rv_id,
						"rival_name": rv_name,
					},
					{
						"label": "对等现金补贴稳住生态（投入 %s · 保住全员且开发者+15%% · 声望+2）" % ThemeFactory.fmt_compact_money(match_cost),
						"action": "eco_clash_match",
						"late_cost": match_cost,
						"rival_id": rv_id,
						"rival_name": rv_name,
					},
					{
						"label": "开源核心工具链破局（¥0 · 6个月生态分成减半 · 开发者+30%% · 永久开源增速+20%%）",
						"action": "eco_clash_open_tools",
						"rival_id": rv_id,
						"rival_name": rv_name,
					},
				],
			}
	elif state.year == 2023 and state.month >= 5 and state.month <= 8 and not state.triggered_event_ids.has("late_ai_2023"):
		ev_id = "late_ai_2023"
		var cost_ai: int = int(round(480000.0 * ops_m / 10000.0)) * 10000
		var cost_gov: int = int(round(260000.0 * ops_m / 10000.0)) * 10000
		ev = {
			"id": ev_id,
			"is_highlight": true,
			"neutral_idx": 0,
			"year": state.year,
			"month": state.month,
			"art_key": "event_ai_compute",
			"chain_tag": "AI 生态底座",
			"title": "【大模型决战 · 2023】开源底座还是政企私有云？",
			"desc": "通用大模型与智能算力重构所有软件入口，全行业进入最终生态卡位期。请你拍板公司 AI 战略：",
			"choices": [
				{
					"label": "务实跟随接入主流生态（¥0 · 低风险渐进演进 · 在研进度+12%%）",
					"action": "late_neutral",
					"rd_progress": 12.0,
					"note": "选择务实跟随，以最小投入完成 AI 能力平滑接入。",
				},
				{
					"label": "开源模型抢占生态底座（投入 %s · 生态升级/开发者+120 · 永久研发+3%% · 声望+6）" % ThemeFactory.fmt_compact_money(cost_ai),
					"action": "late_ai_open",
					"late_cost": cost_ai,
				},
				{
					"label": "政企私有云垂直深耕（投入 %s · 永久销量+3%% · 声望+5）" % ThemeFactory.fmt_compact_money(cost_gov),
					"action": "late_ai_gov",
					"late_cost": cost_gov,
				},
			],
		}

	if not ev.is_empty():
		state.triggered_event_ids[ev_id] = true
		state.pending_era_event = ev
		events.append({
			"type": "late_strategy_decision",
			"room": "boss",
			"title": String(ev["title"]),
			"text": String(ev["desc"]),
			"art_key": String(ev.get("art_key", "")),
			"chain_tag": String(ev.get("chain_tag", "")),
		})


static func _spend_late_cost(state: GameState, ch: Dictionary, action_label: String) -> Dictionary:
	var cost: int = maxi(0, int(ch.get("late_cost", 0)))
	if cost > 0 and state.cash < cost:
		return {
			"ok": false,
			"msg": "现金不足，执行【%s】需 %s（当前现金 %s），请先筹措资金或改选低成本方案。" % [
				action_label, ThemeFactory.fmt_compact_money(cost), ThemeFactory.fmt_compact_money(state.cash)
			],
		}
	if cost > 0:
		state.cash -= cost
		state.record_ledger("investing_out", cost)
	return {"ok": true, "cost": cost}


static func _act_late_neutral(_state: GameState, ch: Dictionary) -> Dictionary:
	return {"ok": true, "msg": String(ch.get("note", "已拍板稳健应对后期产业变局。"))}


static func _act_late_sea_jv(state: GameState, ch: Dictionary) -> Dictionary:
	var pay: Dictionary = _spend_late_cost(state, ch, "合资东南亚本地渠道")
	if not bool(pay["ok"]):
		return pay
	var gnd_jv: Dictionary = GlobalTradeSim.ensure_nodes(state)["sea"] as Dictionary
	gnd_jv["export_open"] = true
	gnd_jv["warehouse"] = true
	gnd_jv["tier"] = "brand"
	gnd_jv["pre_unlocked"] = false
	GlobalTradeSim.sync_overseas_markets(state)
	state.story_flags["late_sea_jv"] = true
	state.add_reputation(3)
	state.add_chronicle("出海破冰", "斥资 %s 合资东南亚本地渠道与海外仓，品牌驻地正式启用！" % ThemeFactory.fmt_compact_money(int(pay["cost"])))
	return {"ok": true, "msg": "合资东南亚本地渠道落地（投入 %s · 东南亚品牌驻地与海外仓已启用 · 声望 %s）！" % [ThemeFactory.fmt_compact_money(int(pay["cost"])), GameState.fmt_rep_delta(state.rep_last_delta)]}


static func _act_late_sea_direct(state: GameState, ch: Dictionary) -> Dictionary:
	var pay: Dictionary = _spend_late_cost(state, ch, "自建海外直营体系")
	if not bool(pay["ok"]):
		return pay
	var gnd_dir: Dictionary = GlobalTradeSim.ensure_nodes(state)["sea"] as Dictionary
	gnd_dir["export_open"] = true
	gnd_dir["warehouse"] = true
	gnd_dir["custom_done"] = true
	gnd_dir["tier"] = "brand"
	gnd_dir["pre_unlocked"] = false
	GlobalTradeSim.sync_overseas_markets(state)
	state.story_flags["late_sea_direct"] = true
	state.sales_bonus = minf(GameState.SALES_BONUS_CAP, state.sales_bonus + 0.02)
	state.add_reputation(5)
	state.add_chronicle("直营出海", "重资 %s 在东南亚建成海外直营网络与区域定制仓，锁定长期高毛利与抗关税优势！" % ThemeFactory.fmt_compact_money(int(pay["cost"])))
	return {"ok": true, "msg": "海外直营体系建成（投入 %s · 东南亚品牌驻地+区域定制启用且毛利+3%% · 永久销量+2%% · 声望 %s）！" % [ThemeFactory.fmt_compact_money(int(pay["cost"])), GameState.fmt_rep_delta(state.rep_last_delta)]}


static func _act_late_eco_steady(state: GameState, _ch: Dictionary) -> Dictionary:
	state.add_reputation(2)
	if state.ecosystem_level > 0:
		var cap: int = int(round(float(int((ECOSYSTEM_TIERS[clampi(state.ecosystem_level - 1, 0, 2)] as Dictionary)["dev_cap"])) * wonder_dev_cap_mult(state)))
		state.ecosystem_devs = mini(cap, state.ecosystem_devs + 20)
	return {"ok": true, "msg": "稳健开放技术文档与接口（声望 %s%s）。" % [GameState.fmt_rep_delta(state.rep_last_delta), " · 开发者+20" if state.ecosystem_level > 0 else ""]}


static func _act_late_eco_open(state: GameState, ch: Dictionary) -> Dictionary:
	var pay: Dictionary = _spend_late_cost(state, ch, "重金补贴开源生态")
	if not bool(pay["ok"]):
		return pay
	state.story_flags["late_eco_open"] = true
	if state.ecosystem_level < 2:
		state.ecosystem_level += 1
	var cap: int = int(round(float(int((ECOSYSTEM_TIERS[clampi(state.ecosystem_level - 1, 0, 2)] as Dictionary)["dev_cap"])) * wonder_dev_cap_mult(state)))
	state.ecosystem_devs = mini(cap, state.ecosystem_devs + 80)
	state.add_reputation(5)
	state.add_chronicle("开源大会", "投入 %s 补贴开源社区，开放生态跃升至 Lv%d（开发者 %d 人）！" % [ThemeFactory.fmt_compact_money(int(pay["cost"])), state.ecosystem_level, state.ecosystem_devs])
	return {"ok": true, "msg": "开源生态补贴落地（投入 %s · 生态 Lv%d · 开发者 %d 人 · 增速+25%% · 声望 %s）！" % [
		ThemeFactory.fmt_compact_money(int(pay["cost"])), state.ecosystem_level, state.ecosystem_devs, GameState.fmt_rep_delta(state.rep_last_delta)
	]}


static func _act_late_eco_closed(state: GameState, ch: Dictionary) -> Dictionary:
	var gain: int = maxi(0, int(ch.get("harvest_gain", 0)))
	if gain > 0:
		state.cash += gain
		state.total_revenue += gain
		state.record_ledger("other_operating_rev", gain)
	if state.ecosystem_devs > 0:
		state.ecosystem_devs = maxi(0, int(floor(float(state.ecosystem_devs) * 0.85)))
	state.add_reputation(-2)
	return {"ok": true, "msg": "选择闭源收割核心大客户，一次性落袋 %s（开发者规模-15%% · 声望 %s）。" % [ThemeFactory.fmt_compact_money(gain), GameState.fmt_rep_delta(state.rep_last_delta)]}


static func _act_late_eu_compliance(state: GameState, ch: Dictionary) -> Dictionary:
	var pay: Dictionary = _spend_late_cost(state, ch, "投入欧洲本地合规中心")
	if not bool(pay["ok"]):
		return pay
	var gnd_eu: Dictionary = GlobalTradeSim.ensure_nodes(state)["eu"] as Dictionary
	gnd_eu["export_open"] = true
	gnd_eu["warehouse"] = true
	gnd_eu["custom_done"] = true
	gnd_eu["tier"] = "brand"
	gnd_eu["pre_unlocked"] = false
	GlobalTradeSim.sync_overseas_markets(state)
	state.story_flags["late_eu_compliance"] = true
	state.add_reputation(5)
	state.add_chronicle("欧洲合规", "斥资 %s 建成欧洲本地数据合规中心与品牌直营仓，正式深耕欧洲高端市场！" % ThemeFactory.fmt_compact_money(int(pay["cost"])))
	return {"ok": true, "msg": "欧洲本地合规中心落成（投入 %s · 欧洲品牌驻地+合规认证已启用 · 声望 %s）！" % [ThemeFactory.fmt_compact_money(int(pay["cost"])), GameState.fmt_rep_delta(state.rep_last_delta)]}


static func _act_late_eu_oem(state: GameState, ch: Dictionary) -> Dictionary:
	var pay: Dictionary = _spend_late_cost(state, ch, "借壳海外代工出海")
	if not bool(pay["ok"]):
		return pay
	state.temp_sales_boost = maxf(state.temp_sales_boost, 0.08)
	state.temp_sales_months = maxi(state.temp_sales_months, 4)
	state.add_reputation(2)
	return {"ok": true, "msg": "通过海外代工渠道低成本试水国际市场（投入 %s · 4月销量+8%% · 声望 %s）！" % [ThemeFactory.fmt_compact_money(int(pay["cost"])), GameState.fmt_rep_delta(state.rep_last_delta)]}


static func _act_late_ai_open(state: GameState, ch: Dictionary) -> Dictionary:
	var pay: Dictionary = _spend_late_cost(state, ch, "开源大模型抢占生态底座")
	if not bool(pay["ok"]):
		return pay
	state.story_flags["late_ai_open_base"] = true
	if state.ecosystem_level < 3:
		state.ecosystem_level += 1
	var cap: int = int(round(float(int((ECOSYSTEM_TIERS[clampi(state.ecosystem_level - 1, 0, 2)] as Dictionary)["dev_cap"])) * wonder_dev_cap_mult(state)))
	state.ecosystem_devs = mini(cap, state.ecosystem_devs + 120)
	state.add_rd_bonus(0.03)
	state.add_reputation(6)
	state.add_chronicle("AI 底座", "斥资 %s 开源旗舰大模型，开放平台跃升至 Lv%d（开发者 %d 人）！" % [ThemeFactory.fmt_compact_money(int(pay["cost"])), state.ecosystem_level, state.ecosystem_devs])
	return {"ok": true, "msg": "开源大模型底座战略落地（投入 %s · 生态 Lv%d · 开发者+120 · 永久研发+3%% · 声望 %s）！" % [
		ThemeFactory.fmt_compact_money(int(pay["cost"])), state.ecosystem_level, GameState.fmt_rep_delta(state.rep_last_delta)
	]}


static func _act_late_ai_gov(state: GameState, ch: Dictionary) -> Dictionary:
	var pay: Dictionary = _spend_late_cost(state, ch, "政企私有云垂直深耕")
	if not bool(pay["ok"]):
		return pay
	state.story_flags["late_ai_gov_cloud"] = true
	state.sales_bonus = minf(GameState.SALES_BONUS_CAP, state.sales_bonus + 0.03)
	state.add_reputation(5)
	state.add_chronicle("政企智算", "投入 %s 深耕政企私有云与信创智算，筑牢大客户护城河！" % ThemeFactory.fmt_compact_money(int(pay["cost"])))
	return {"ok": true, "msg": "政企私有云深耕落地（投入 %s · 永久销量+3%% · 声望 %s）！" % [ThemeFactory.fmt_compact_money(int(pay["cost"])), GameState.fmt_rep_delta(state.rep_last_delta)]}


static func _act_eco_clash_hold(state: GameState, ch: Dictionary) -> Dictionary:
	var before_d: int = state.ecosystem_devs
	state.ecosystem_devs = maxi(0, int(floor(float(before_d) * 0.80)))
	state.story_flags["eco_shield_halved_until"] = state.turn_index + 6
	var lost_d: int = before_d - state.ecosystem_devs
	var rv_name: String = String(ch.get("rival_name", "友商"))
	return {
		"ok": true,
		"devs_lost": lost_d,
		"msg": "选择坚守毛利不跟进【%s】补贴战：免费稳住账面，但流失 %d 名开发者（剩余 %d 人），生态护城河未来 6 个月临时减半！" % [
			rv_name, lost_d, state.ecosystem_devs
		],
	}


static func _act_eco_clash_match(state: GameState, ch: Dictionary) -> Dictionary:
	var pay: Dictionary = _spend_late_cost(state, ch, "对等补贴稳住生态")
	if not bool(pay["ok"]):
		return pay
	var lv: int = clampi(state.ecosystem_level, 1, 3)
	var cap: int = int(round(float(int((ECOSYSTEM_TIERS[lv - 1] as Dictionary)["dev_cap"])) * wonder_dev_cap_mult(state)))
	var before_d: int = state.ecosystem_devs
	var gain_d: int = maxi(5, int(round(float(before_d) * 0.15)))
	state.ecosystem_devs = mini(cap, before_d + gain_d)
	state.add_reputation(2)
	var rv_id: int = int(ch.get("rival_id", -1))
	if rv_id >= 0:
		RivalrySim.adjust_rival_relation(state, rv_id, -6)
	var rv_name: String = String(ch.get("rival_name", "友商"))
	state.add_chronicle("生态反击", "斥资 %s 对等补贴击退【%s】挖角，平台开发者逆势增至 %d 人！" % [
		ThemeFactory.fmt_compact_money(int(pay["cost"])), rv_name, state.ecosystem_devs
	])
	return {
		"ok": true,
		"cost": int(pay["cost"]),
		"devs": state.ecosystem_devs,
		"msg": "对等补贴稳住生态防线（投入 %s · 开发者 +%d 至 %d 人 · 声望 %s）！" % [
			ThemeFactory.fmt_compact_money(int(pay["cost"])), state.ecosystem_devs - before_d, state.ecosystem_devs, GameState.fmt_rep_delta(state.rep_last_delta)
		],
	}


static func _act_eco_clash_open_tools(state: GameState, ch: Dictionary) -> Dictionary:
	var lv: int = clampi(state.ecosystem_level, 1, 3)
	var cap: int = int(round(float(int((ECOSYSTEM_TIERS[lv - 1] as Dictionary)["dev_cap"])) * wonder_dev_cap_mult(state)))
	var before_d: int = state.ecosystem_devs
	var gain_d: int = maxi(10, int(round(float(before_d) * 0.30)))
	state.ecosystem_devs = mini(cap, before_d + gain_d)
	state.story_flags["eco_rev_halved_until"] = state.turn_index + 6
	state.story_flags["eco_open_toolchain"] = true
	var rv_name: String = String(ch.get("rival_name", "友商"))
	state.add_chronicle("工具开源", "面对【%s】生态补贴攻势，果断开源核心工具链吸引开发者激增至 %d 人！" % [rv_name, state.ecosystem_devs])
	return {
		"ok": true,
		"devs": state.ecosystem_devs,
		"msg": "开源核心工具链破局成功（6个月生态分成减半 · 开发者 +%d 至 %d 人 · 获永久开源增速 +20%%）！" % [
			state.ecosystem_devs - before_d, state.ecosystem_devs
		],
	}
