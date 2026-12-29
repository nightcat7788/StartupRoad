class_name RivalAiSim
extends RefCounted

# 中关村竞争对手自主经营、研发、全国批发与《中关村商报》月刊编排

# 按真实历史年代分池的产品版本后缀（杜绝 1980s-2010s 提前出现“智算版/AI Pro”等穿越词汇）
const EDITION_TAGS_80S_90S: Array = ["标准版", "加强版", "专业版", "汉化版", "普及版", "豪华版"]
const EDITION_TAGS_00S: Array = ["标准版", "专业版", "企业版", "旗舰版", "网络版", "黄金版"]
const EDITION_TAGS_10S: Array = ["专业版", "旗舰版", "企业版", "云端版", "移动版", "生态版"]
const EDITION_TAGS_20S: Array = ["专业版", "旗舰版", "企业版", "云端版", "智算版", "AI Pro"]

# P0 动态核心宿敌三类经营性格（由友商 id / tech_focus 确定性映射，驱动差异化商战与地图徽标）
const NEMESIS_ARCHETYPES: Array = [
	{
		"key": "price_butcher",
		"label": "价格屠夫",
		"short": "屠价",
		"desc": "善打同品类补贴价格战，专盯我方高市占爆款狙击毛利",
	},
	{
		"key": "patent_sniper",
		"label": "专利狙击",
		"short": "专利",
		"desc": "频频挑起版权与专利维权摩擦，同时研发对标紧逼",
	},
	{
		"key": "capital_hunter",
		"label": "资本猎手",
		"short": "资本",
		"desc": "热衷抢滩中关村黄金地标、渗透挖角与资本扩张",
	},
]
const NEMESIS_MAX_COUNT: int = 3
# 经营风格长期跟随公司，和成为宿敌后的商战手段分开。新赛道指近八年解锁的品类。
const STRATEGIES := {
	"研发型": {"modern": 0.82, "warehouse_units": [4000, 18000, 52000],
		"hint": "抢先布局新技术，品质领先时提价。可用成熟产品的性价比争取客户。"},
	"价格战型": {"modern": 0.34, "warehouse_units": [3600, 15000, 46000],
		"hint": "倾向在成熟市场压价。守住毛利，优先争取看重品质的技术订单。"},
	"扩张型": {"modern": 0.55, "warehouse_units": [3000, 12000, 36000],
		"hint": "抢占空白市场，提早建仓铺货。可用稳定供货争取下游优先权。"},
	"稳健型": {"modern": 0.45, "warehouse_units": [4800, 20000, 60000],
		"hint": "深耕熟悉的品类，贴近市场均价。可抢先进入新兴市场。"},
}


static func strategy_for(rv: Dictionary) -> Dictionary:
	return STRATEGIES.get(String(rv.get("style", "")), STRATEGIES["稳健型"])


const CASH_LIMIT := 100000000000
# 分公司与本地企业使用不同的固定编号，读档之后仍是同一批经营者。
const REGIONAL_BRANCHES := [
	{"id": 9001, "name": "江帆电子分公司", "style": "研发型", "share": 1.0},
	{"id": 9002, "name": "南岭科技分公司", "style": "价格战型", "share": 0.76},
	{"id": 9003, "name": "滨城实业分公司", "style": "扩张型", "share": 0.58},
]
const CHANNEL_ROUNDS := [
	{"name": "技术选型", "key": "prod_idx", "hint": "上市未满 6 个月 +2 分，满 18 个月起每 3 个月减 1 分，最多减 8 分"},
	{"name": "采购比价", "key": "value_idx", "hint": "重赏冲量 +9 分，严格控价 -5 分"},
	{"name": "品牌招标", "key": "brand_idx", "hint": "单品累计售出 500 件 +2 分，广告与铺货渠道也影响品牌分"},
]


static func nemesis_archetype(rv: Dictionary) -> Dictionary:
	var rid: int = int(rv.get("id", 0))
	var tf: int = int(rv.get("tech_focus", 0))
	var idx: int = absi(rid * 3 + tf) % NEMESIS_ARCHETYPES.size()
	return (NEMESIS_ARCHETYPES[idx] as Dictionary).duplicate()


static func is_nemesis(state: GameState, rival_id: int) -> bool:
	if state == null or rival_id < 0:
		return false
	for nid in state.nemesis_ids:
		if int(nid) == rival_id:
			return true
	return false


static func get_nemeses(state: GameState, data: DataLoader = null) -> Array:
	if state == null:
		return []
	if state.nemesis_ids.is_empty() and data != null:
		refresh_nemeses(state, data, [])
	var out: Array = []
	var by_id: Dictionary = {}
	for rv in active_rivals(state):
		by_id[int((rv as Dictionary).get("id", -1))] = rv
	for nid_v in state.nemesis_ids:
		var nid: int = int(nid_v)
		if by_id.has(nid):
			var rv_copy: Dictionary = (by_id[nid] as Dictionary).duplicate()
			rv_copy["archetype"] = nemesis_archetype(rv_copy)
			out.append(rv_copy)
	return out


static func _player_focus_categories(state: GameState) -> Dictionary:
	var cats: Dictionary = {}
	if state == null:
		return cats
	for pr in state.active_projects:
		cats[int((pr as Dictionary).get("category_id", -1))] = true
	for op in state.own_products:
		if not bool((op as Dictionary).get("obsolete", false)):
			cats[int((op as Dictionary).get("category_id", -1))] = true
	for ag in state.agencies:
		cats[int((ag as Dictionary).get("category_id", -1))] = true
	return cats


static func _rival_matches_cats(state: GameState, rv: Dictionary, focus_cats: Dictionary) -> bool:
	if focus_cats.is_empty():
		return false
	var rid: int = int(rv.get("id", -1))
	for rp in state.rival_products:
		var rpd: Dictionary = rp as Dictionary
		if int(rpd.get("rival_id", -1)) == rid and focus_cats.has(int(rpd.get("category_id", -1))):
			return true
	var tf: int = int(rv.get("tech_focus", -1))
	return focus_cats.has(tf) or focus_cats.has(tf % 10)


static func refresh_nemeses(state: GameState, data: DataLoader, events: Array) -> void:
	if state == null:
		return
	var act_rvs: Array = active_rivals(state)
	var act_by_id: Dictionary = {}
	for rv_a in act_rvs:
		act_by_id[int((rv_a as Dictionary).get("id", -1))] = rv_a
	var player_nw: int = state.net_worth(data) if data != null else maxi(0, state.cash - state.debt)
	var had_existing: bool = not state.nemesis_ids.is_empty()
	var kept_ids: Array = []
	var overtaken_names: Array[String] = []
	for raw_nid in state.nemesis_ids:
		var nid: int = int(raw_nid)
		var nid_k: String = str(nid)
		if state.acquired_rival_ids.has(nid_k) or not act_by_id.has(nid):
			if state.acquired_rival_ids.has(nid_k) and not state.defeated_nemesis_ids.has(nid_k):
				state.defeated_nemesis_ids[nid_k] = state.date_string()
			continue
		var rv_cur: Dictionary = act_by_id[nid] as Dictionary
		var rv_cash: int = maxi(1, int(rv_cur.get("cash", 0)))
		# 进京时就落后两倍的分公司，必须先追近，再被玩家甩开才算赢下一场对决。
		var outpaced := player_nw >= maxi(800000, rv_cash * 2)
		if not outpaced:
			rv_cur.erase("behind_at_entry")
		elif bool(rv_cur.get("behind_at_entry", false)):
			if state.turn_index % 3 != 0:
				kept_ids.append(nid)
			continue
		# 当玩家净资产反超并拉开 2× 差距且自身规模达到 ¥80万+ 时，判定彻底击败该阶段宿敌并晋升更强对手
		if state.turn_index >= 12 and outpaced and not state.defeated_nemesis_ids.has(nid_k):
			state.defeated_nemesis_ids[nid_k] = state.date_string()
			state.add_reputation(4)
			var r_nm: String = String(rv_cur.get("name", "宿敌"))
			overtaken_names.append(r_nm)
			state.add_chronicle("宿敌落幕", "公司净资产以 2 倍优势彻底甩开核心宿敌【%s】，中关村江湖座次洗牌！" % r_nm)
			continue
		# 落幕后临时递补的企业每季重新参选，不得长期挤掉新崛起的同行。
		if state.turn_index % 3 == 0 and state.defeated_nemesis_ids.has(nid_k):
			continue
		if not kept_ids.has(nid):
			kept_ids.append(nid)

	var target_n: int = mini(NEMESIS_MAX_COUNT, act_rvs.size())
	if kept_ids.size() < target_n:
		var focus_cats: Dictionary = _player_focus_categories(state)
		var site_rids: Dictionary = {}
		for rs_v in state.rival_sites.values():
			site_rids[int((rs_v as Dictionary).get("rival_id", -1))] = true
		var cands: Array = []
		for rv_c in act_rvs:
			var rvd: Dictionary = rv_c as Dictionary
			var cid: int = int(rvd.get("id", -1))
			if kept_ids.has(cid) or state.defeated_nemesis_ids.has(str(cid)):
				continue
			if state.turn_index >= 12 and player_nw >= maxi(800000, int(rvd.get("cash", 0)) * 2):
				continue
			var sc: float = 0.0
			if _rival_matches_cats(state, rvd, focus_cats):
				sc += 45.0
			var c_val: float = float(maxi(10000, int(rvd.get("cash", 10000))))
			var p_ref: float = float(maxi(100000, player_nw))
			var ratio_log: float = absf(log(c_val / p_ref))
			sc += maxf(0.0, 32.0 - ratio_log * 12.0)
			if c_val >= p_ref * 0.75:
				sc += 10.0
			if site_rids.has(cid):
				sc += 10.0
			var rel_v: int = int(rvd.get("relation", 0))
			if rel_v < 0:
				sc += minf(18.0, float(-rel_v) * 0.4)
			sc += float(int(rvd.get("reputation", 20))) * 0.12
			cands.append({"id": cid, "score": sc, "name": String(rvd.get("name", "")), "rv": rvd})
		cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a.score) > float(b.score)
		)
		# 已被甩开的企业只填空缺，现金与候选评分不可跨池比较。
		if cands.size() + kept_ids.size() < target_n:
			var fallback := []
			for rv_c2 in act_rvs:
				var rvd2: Dictionary = rv_c2 as Dictionary
				var cid2: int = int(rvd2.get("id", -1))
				if kept_ids.has(cid2):
					continue
				var dup_c: bool = false
				for ex_c in cands:
					if int((ex_c as Dictionary)["id"]) == cid2:
						dup_c = true
						break
				if not dup_c:
					fallback.append({"id": cid2, "name": String(rvd2.get("name", "")), "rv": rvd2})
			fallback.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return int(a.rv.cash) > int(b.rv.cash)
			)
			cands.append_array(fallback)
		var added_names: Array[String] = []
		for ci_n in cands:
			if kept_ids.size() >= target_n:
				break
			var new_id: int = int((ci_n as Dictionary)["id"])
			kept_ids.append(new_id)
			var arch_d: Dictionary = nemesis_archetype((ci_n as Dictionary)["rv"] as Dictionary)
			if not state.nemesis_ids.has(new_id):
				added_names.append("【%s（%s）】" % [String((ci_n as Dictionary)["name"]), String(arch_d["label"])])
		if had_existing and not overtaken_names.is_empty():
			var next_txt: String = ("新晋宿敌 %s 已锁定贵司为核心对手！" % "、".join(added_names)) if not added_names.is_empty() else ""
			events.append({
				"type": "nemesis_shift",
				"room": "mgmt",
				"title": "宿敌落幕 · 新劲敌浮现",
				"text": "我方以绝对实力甩开核心宿敌【%s】（声望 +4）！%s" % ["、".join(overtaken_names), next_txt],
			})
	state.nemesis_ids = kept_ids


static func active_rivals(state: GameState) -> Array:
	var out: Array = []
	for rv in state.rivals:
		if state.acquired_rival_ids.has(str(int(rv.get("id", -1)))):
			continue
		if int(rv.get("found_year", 1984)) <= state.year:
			out.append(rv)
	return out


static func init_rivals(state: GameState, data: DataLoader) -> void:
	state.rival_products.clear()
	state.rival_sites.clear()
	state.newspapers.clear()
	state.newspaper_unread = true
	var active_rvs: Array = active_rivals(state)
	if active_rvs.is_empty():
		return

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + 198401

	# 1. 1984 开局 5 家初代领军友商入驻早期写字楼（为玩家保留起步楼 id=1、首座卖场 id=0 与首座工厂 id=2）
	var candidate_lms: Array = []
	for lm in data.landmarks:
		var lid: int = int(lm.get("id", -1))
		if lid not in [0, 1, 2] and not EstateSim.is_vacant_plot(lm) and EstateSim.is_landmark_open(lm, state.year):
			candidate_lms.append(lm)
	for i in range(mini(5, mini(active_rvs.size(), candidate_lms.size()))):
		var rv: Dictionary = active_rvs[i]
		var lm: Dictionary = candidate_lms[i % candidate_lms.size()]
		var lid_s: String = str(int(lm["id"]))
		if not state.rival_sites.has(lid_s):
			state.rival_sites[lid_s] = {
				"rival_id": int(rv["id"]),
				"rival_name": String(rv["name"]),
				"landmark_id": int(lm["id"]),
				"landmark_name": String(lm["name"]),
				"since_date": state.date_string(),
				"level": 1,
				"co_tenants": [],
			}

	# 2. 开局 6 款 1984 在售竞品构成初代中关村创业格局（随年代再逐步扩张）
	var avail_cats: Array = OperationsSim.rd_open_categories(state, data)
	for i in range(mini(6, active_rvs.size())):
		var rv2: Dictionary = active_rvs[i]
		var cat: Dictionary = _pick_rival_category(rv2, avail_cats, rng, state.turn_index)
		if not cat.is_empty():
			var prod: Dictionary = _create_rival_product(state, rv2, cat, rng, true)
			state.rival_products.append(prod)

	# 2.5 初始化 1984 首批 3 家动态核心宿敌（不发弹窗，供商战面板与地图即时展示）
	refresh_nemeses(state, data, [])

	# 3. 发行创刊号《中关村商报 · 第 1 期》
	var init_events: Array = [
		{
			"type": "rival_news",
			"title": "电子一条街创刊号",
			"text": "%d 年初春，%s 正式在中关村挂牌启航，与首批 %d 家科技创业企业同台角逐中国信息技术大潮。" % [state.year, state.company_name, active_rvs.size()],
		}
	]
	publish_monthly_newspaper(state, data, {"revenue": 0, "units": 0}, init_events)


static var _rankings_cache_sig: String = ""
static var _rankings_cache_val: Dictionary = {}


# 企业估值只用于榜单与荣誉。现金、偿债、收购和净资产全部沿用账面口径。
static func company_valuation(state: GameState, data: DataLoader) -> Dictionary:
	var assets := state.asset_breakdown(data)
	var nw := int(assets.net_worth)
	var stake := float(assets.founder_equity_pct)
	# 近三年营业净利，保留亏损月，不将融资、资产处置和一次性奖励当作盈利。
	var profit := 0
	for i in range(maxi(0, state.history.size() - 36), state.history.size()):
		var row: Dictionary = state.history[i]
		profit += int(row.get("gross_profit", 0)) + int(row.get("other_operating_rev", 0)) - int(row.get("operating_expense", 0)) - int(row.get("fixed_cost", 0)) - int(row.get("equipment_depreciation", 0))
	var earnings := roundi(maxi(0, profit) * 0.08 * stake)
	var channel := roundi(EmpireSim.channel_value(state, profit) * stake)
	var brand := roundi(state.reputation * 3000.0 * EstateSim.era_ops_mult(state.year) * stake) + channel
	# 上市后试产库存已在资产中，只评估扣除首批库存后的技术投入。
	# 经过市场检验的产品有更长的剩余技术价值，亏损和滞销产品的价值快速衰减。
	var technology := 0.0
	var proven := {}
	for product in state.own_products:
		if bool(product.get("acquired_from_rival", false)) or bool(product.get("obsolete", false)):
			continue
		var cost := maxi(0, int(product.get("dev_cost", 0)))
		var age := maxi(0, int(product.get("age_months", 0)))
		if cost == 0 or age >= 48:
			continue
		var gross := maxi(0, int(product.get("total_gross_profit", 0)))
		var quality := clampf((float(product.get("weighted_score", 50)) - 50.0) / 35.0, 0.0, 1.0)
		var earned := minf(float(cost), float(gross)) * (0.75 + 0.25 * quality)
		var residual := cost * 0.90 * maxf(0.0, 1.0 - age / 12.0)
		technology += maxf(residual, earned * (1.0 - age / 48.0))
		var cat := int(product.get("category_id", -1))
		if cat >= 0:
			proven[cat] = maxf(float(proven.get(cat, 0.0)), earned * minf(1.0, (48 - age) / 18.0))

	# 只有真实推进的项目才确认价值。刚立项、继承进度和中止项目不会白拿估值。
	# 同品类的前代必须已有毛利，才按验证过的技术基础确认后续迭代价值。
	var pipeline := 0.0
	for project in state.active_projects:
		var work := maxf(0.0, float(project.get("pace_q_weight", 0.0)))
		var budget := maxi(0, int(project.get("budget", 0)))
		if work <= 0.0 or budget <= 0:
			continue
		var idle := maxi(0, state.turn_index - 1 - int(project.get("last_progress_turn", state.turn_index - 1)))
		var progress := clampf(float(project.get("progress", 0.0)) / 100.0, 0.0, 1.0)
		var confidence := minf(1.0, work / 12.0) * maxf(0.0, 1.0 - idle / 6.0)
		pipeline += budget * (0.66 + 0.30 * progress) * confidence
		var previous := float(proven.get(int(project.get("category_id", -1)), 0.0))
		technology += minf(previous, budget) * 0.52 * confidence
		proven.erase(int(project.get("category_id", -1)))  # 兼容旧档的重复在研项目，每类只认一次前代技术。
	var tech_value := roundi(technology * stake)
	var project_value := roundi(pipeline * stake)
	# 账面净资产保留物业市价，企业榜单只计可变现价值。抵押已包含在总债务内。
	var realization := 0
	if data != null:
		for site in state.owned_sites:
			var mode := String(site.get("mode", "rent"))
			if mode not in ["owned", "land_only", "constructing"]:
				continue
			var lm: Dictionary = data.landmarks_by_id.get(int(site.get("landmark_id", -1)), {})
			if not lm.is_empty():
				var book := EstateSim.site_market_value(lm, mode, state.year, state.month)
				realization += mini(0, EstateSim.site_sale_price(state, lm, site) - book)
	realization = roundi(realization * stake)
	var subsidiary := roundi(RivalrySim.subsidiary_value(state) * stake)
	return {"value": nw + earnings + brand + tech_value + project_value + subsidiary + realization, "net_worth": nw,
		"subsidiary": subsidiary, "estate_adjustment": realization,
		"earnings": earnings, "brand": brand, "channel": channel, "technology": tech_value, "pipeline": project_value}


# 友商没有玩家的逐件库存账。以月度经营积累的平滑值估计其持续经营价值，
# 受经营规模与行业成熟度约束，不取玩家资金、名次或本局进度。
static func _rival_business_value(rv: Dictionary, market_scale: float) -> int:
	var operating := maxf(0.0, float(rv.get("monthly_operating_gain", 0)))
	var balance := maxf(0.0, float(rv.get("cash", 0)))
	# 自营出货并建仓的企业，持续经营回报高时才享受成长溢价。成熟后自然收敛。
	var expansion := 0.0
	if int(rv.get("warehouse_level", 0)) > 0:
		expansion = clampf((operating / maxf(1.0, balance) - 0.006) * 24.0, 0.0, 0.085)
	var limit := balance * (0.075 + 0.024 * market_scale + expansion)
	return roundi(minf(limit, operating * 56.0))


static func company_rankings(state: GameState, data: DataLoader) -> Dictionary:
	var valuation := company_valuation(state, data)
	var player_value := int(valuation.value)
	var market_scale := EstateSim.era_market_scale(state.year)
	var rivals := active_rivals(state)
	var rv_sum_sig: int = 0
	for rv_s in rivals:
		var rvd_s: Dictionary = rv_s as Dictionary
		rv_sum_sig = hash([rv_sum_sig, rvd_s.get("id"), rvd_s.get("name"), rvd_s.get("cash"), rvd_s.get("reputation"), rvd_s.get("style"), rvd_s.get("monthly_operating_gain", 0), rvd_s.get("warehouse_level", 0)])
	# 估值已包含库存、地产和股权。以估值明细作键，兼顾同月调价、完工、售楼和读档。
	var rk_sig := "%d:%d:%d:%d:%d:%d:%d:%s" % [state.get_instance_id(), state.year, state.turn_index,
		state.reputation, int(state.ipo_completed), rv_sum_sig, valuation.hash(), state.company_name]
	if rk_sig == _rankings_cache_sig and not _rankings_cache_val.is_empty():
		return _rankings_cache_val.duplicate(true)
	var list: Array = []
	list.append({
		"name": state.company_name,
		"value": player_value,
		"reputation": state.reputation,
		"is_player": true,
		"style": "玩家企业",
		"ipo": state.ipo_completed,
	})
	var ops_rk: float = EstateSim.era_ops_mult(state.year)
	var ipo_bar_rk: int = int(round(8000000.0 * maxf(1.0, ops_rk * 0.5)))
	for rv in rivals:
		var rv_val: int = int(rv.get("cash", 200000)) + int(round(float(int(rv.get("reputation", 25))) * 3000.0 * ops_rk)) + _rival_business_value(rv, market_scale)
		list.append({
			"rival_id": int(rv.get("id", -1)),
			"name": String(rv.get("name", "友商")),
			"value": rv_val,
			"reputation": int(rv.get("reputation", 25)),
			"is_player": false,
			"style": String(rv.get("style", "稳健型")),
			"ipo": rv_val >= ipo_bar_rk,
		})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va: int = int(a.get("value", 0))
		var vb: int = int(b.get("value", 0))
		if va != vb:
			return va > vb
		return int(a.get("reputation", 0)) > int(b.get("reputation", 0))
	)
	var player_rank: int = list.size()
	var gap_to_next: int = 0
	for i in range(list.size()):
		if bool(list[i].get("is_player", false)):
			player_rank = i + 1
			if i > 0:
				gap_to_next = maxi(0, int(list[i - 1]["value"]) - player_value)
			break
	var out_rk: Dictionary = {
		"list": list,
		"total": list.size(),
		"player_rank": player_rank,
		"player_value": player_value,
		"valuation": valuation,
		"gap_to_next": gap_to_next,
		"leader_name": String(list[0]["name"]) if not list.is_empty() else state.company_name,
	}
	_rankings_cache_sig = rk_sig
	_rankings_cache_val = out_rk
	return out_rk.duplicate(true)


static func get_rival_site(state: GameState, landmark_id: int) -> Dictionary:
	return state.rival_sites.get(str(landmark_id), {})


static func rival_site_occupants(state: GameState, landmark_id: int) -> Array:
	var out: Array = []
	var rs: Dictionary = get_rival_site(state, landmark_id)
	if rs.is_empty():
		return out
	var seen: Dictionary = {}
	var anchor_id: int = int(rs.get("rival_id", -1))
	if anchor_id >= 0 and not state.acquired_rival_ids.has(str(anchor_id)):
		seen[anchor_id] = true
		out.append({
			"rival_id": anchor_id,
			"rival_name": String(rs.get("rival_name", "友商")),
			"since_date": String(rs.get("since_date", "")),
			"is_anchor": true,
		})
	var cos: Array = rs.get("co_tenants", []) as Array if (rs.get("co_tenants", []) is Array) else []
	for co_raw in cos:
		var cd: Dictionary = co_raw as Dictionary
		var cid: int = int(cd.get("rival_id", -1))
		if cid < 0 or seen.has(cid) or state.acquired_rival_ids.has(str(cid)):
			continue
		seen[cid] = true
		out.append({
			"rival_id": cid,
			"rival_name": String(cd.get("rival_name", "友商")),
			"since_date": String(cd.get("since_date", "")),
			"is_anchor": false,
		})
	return out


static func has_rival_in_landmark(state: GameState, landmark_id: int, rival_id: int) -> bool:
	for occ in rival_site_occupants(state, landmark_id):
		if int((occ as Dictionary).get("rival_id", -1)) == rival_id:
			return true
	return false


static func category_competition_info(
	state: GameState,
	category_id: int,
	player_quality: int,
	player_price: int
) -> Dictionary:
	var rival_power_sum: float = 0.0
	var rival_qual_sum: float = 0.0
	var rival_price_sum: float = 0.0
	var top_rival_name: String = ""
	var top_rival_prod: String = ""
	var top_rival_power: float = 0.0
	var top_rival_quality: int = 0
	var top_rival_price: int = 0
	var count: int = 0

	for rp in state.rival_products:
		if int(rp.get("category_id", -1)) != category_id:
			continue
		count += 1
		var rq_i: int = int(rp.get("quality", 60))
		var rq: float = float(rq_i)
		var rp_price_i: int = int(rp.get("price", 800))
		var rp_price: float = maxf(100.0, float(rp_price_i))
		rival_qual_sum += rq
		rival_price_sum += rp_price
		var age_f: float = clampf(1.05 - float(int(rp.get("age_months", 0))) * 0.015, 0.45, 1.05)
		var pwr: float = (rq / sqrt(rp_price / 600.0)) * age_f
		rival_power_sum += pwr
		if pwr > top_rival_power:
			top_rival_power = pwr
			top_rival_name = String(rp.get("rival_name", "友商"))
			top_rival_prod = String(rp.get("name", "竞品"))
			top_rival_quality = rq_i
			top_rival_price = rp_price_i

	var p_price_f: float = maxf(100.0, float(player_price))
	# 真实市场演进：早期仅保留微弱先发优势 1.05，2000 年后收窄至 1.02，2010 年后完全同台公平竞争 1.00
	var player_edge: float = 1.05 if state.year < 2000 else (1.02 if state.year < 2010 else 1.00)
	var player_power: float = (float(maxi(35, player_quality)) / sqrt(p_price_f / 600.0)) * player_edge
	var total_power: float = player_power + rival_power_sum
	var share_pct: int = clampi(int(round((player_power / maxf(1.0, total_power)) * 100.0)), 8, 96)

	# 常规竞争系数介于 0.82 和 1.12 之间，价格战另计。
	var comp_factor: float = 1.0
	if count == 0:
		comp_factor = 1.12
	else:
		var pressure := top_rival_power + 0.15 * (rival_power_sum - top_rival_power)
		var rel := player_power / maxf(1.0, pressure)
		comp_factor = clampf(0.82 + (rel - 0.80) * 0.38, 0.82, 1.12)

	var price_war_hit: bool = (
		not state.rival_price_war.is_empty()
		and int(state.rival_price_war.get("months_left", 0)) > 0
		and int(state.rival_price_war.get("category_id", -1)) == category_id
	)
	if price_war_hit:
		comp_factor *= 0.86

	return {
		"comp_factor": comp_factor,
		"share_pct": share_pct,
		"rival_count": count,
		"top_rival_name": top_rival_name,
		"top_rival_prod": top_rival_prod,
		"top_rival_quality": top_rival_quality,
		"top_rival_price": top_rival_price,
		"avg_rival_quality": int(round(rival_qual_sum / float(count))) if count > 0 else 0,
		"avg_rival_price": int(round(rival_price_sum / float(count))) if count > 0 else 0,
		"price_war_active": price_war_hit,
	}


static func channel_bid(ci: Dictionary, focus: int, policy: int, op: Dictionary = {}) -> int:
	var specialty := int(ci[CHANNEL_ROUNDS[focus].key])
	var bonus := 0
	var age := int(op.get("age_months", 12))
	if focus == 0:
		bonus = 2 if age < 6 else -clampi((age - 15) / 3, 0, 8)
	elif focus == 1:
		bonus = 9 if policy == 1 else (-5 if policy == 2 else 0)
	elif int(op.get("total_sold", 0)) >= 500:
		bonus = 2
	return clampi(roundi(0.5 * (int(ci.index) + specialty)) + bonus, 0, 100)


static func channel_volume_factor(state: GameState) -> float:
	var race := state.channel_race
	if race.is_empty() or state.acquired_rival_ids.has(str(race.rival_id)):
		return 1.0
	return float(race.factor)


# 成熟市场保留一席资金龙头，另一席按当季选品、实际销量和仓网竞标。
# 挑战者需能用四分之一现金备足常规副单的货。交付时仍受当月成本和现金上限约束。
static func _national_volume(market: float) -> float:
	# 全国铺货期扩大采购量，成熟后回归常规订单。资金门槛和实际备货共用同一需求。
	var growth := clampf((market - 1.25) / 0.75, 0.0, 1.0) * clampf((5.6 - market) / 2.6, 0.0, 1.0)
	return minf(1550.0 * market, 3150.0 + 65.0 * market) * (1.0 + 0.32 * growth)


static func _channel_bidders(state: GameState, active: Array, focus: int) -> Array:
	var firms := active.duplicate()
	firms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.cash) > int(b.cash) if int(a.cash) != int(b.cash) else int(a.id) < int(b.id)
	)
	var bids := []
	var open_bid := state.year >= 2000 and state.turn_index - (state.start_year - 1984) * 12 >= 60
	var reserve := 4.0 * 0.70 * _national_volume(EstateSim.era_market_scale(state.year)) * 1080.0 * EstateSim.era_ops_mult(state.year)
	var runner_score := -100
	for i in firms.size():
		var rv: Dictionary = firms[i]
		if i >= 2 and (not open_bid or int(rv.cash) < reserve):
			break
		var style := String(rv.get("style", ""))
		var fit := 3 if style == ["研发型", "价格战型", "扩张型"][focus] else 0
		var best := {"id": int(rv.id), "name": String(rv.name), "product": "联合代理", "pid": -1, "quality": 65, "edge": fit - 2,
			"seat": "资金龙头" if i == 0 else ("常规供货" if i == 1 else "产品挑战者"), "monthly_sales": 0}
		for p in state.rival_products:
			if int(p.rival_id) != int(rv.id) or int(p.get("age_months", 0)) > 29:
				continue
			var sales := int(p.get("monthly_sales", 0))
			if i >= 2 and (int(p.get("total_sold", 0)) < 250 or sales <= 0):
				continue
			var q := int(p.get("quality", 60))
			var edge := fit + clampi(roundi((q - 76) / 6.0), -2, 3)
			if focus == 0:
				edge += 2 if int(p.get("age_months", 0)) < 9 else 0
			elif focus == 1:
				edge += clampi(roundi((1.0 - float(p.get("price_ratio", 1.0))) * 12.0), -2, 3)
			else:
				edge += mini(3, int(p.get("total_sold", 0)) / 500)
			if int(best.pid) < 0 or edge > int(best.edge) or (edge == int(best.edge) and sales > int(best.monthly_sales)):
				best.merge({"product": String(p.name), "pid": int(p.id), "quality": q, "edge": edge, "monthly_sales": sales}, true)
		if i == 0:
			bids.append(best)
			continue
		if i >= 2 and int(best.pid) < 0:
			continue
		var score := int(best.edge) + mini(2, int(best.monthly_sales) / 50)
		if focus == 2:
			score += clampi(int(rv.get("warehouse_level", 0)), 0, 3)
		# 同分时周转金更充足者优先，不增加全国订单总量和名额。
		if i == 1:
			bids.append(best)
		elif score > runner_score:
			bids[1] = best
		else:
			continue
		runner_score = score
	if bids.size() == 2 and (int(bids[1].edge) > int(bids[0].edge) or (bids[1].edge == bids[0].edge and int(state.channel_race.get("rival_id", -1)) == int(bids[0].id))):
		bids.reverse()
	return bids


static func _open_channel_round(state: GameState, active: Array, events: Array) -> void:
	var race := state.channel_race
	if active.is_empty():
		race.clear()
		return
	var rounds := int(race.get("completed", 0))
	var focus := rounds % CHANNEL_ROUNDS.size()
	var bids := _channel_bidders(state, active, focus)
	var leader: Dictionary = bids[0]
	# 连冠后渠道商加严验收，失冠即回到常规要求。每季开标后门槛锁定。
	var defense := mini(10, 2 * int(race.get("streak", 0)))
	var age := state.turn_index - (state.start_year - 1984) * 12 + 1
	var maturity := clampi((age - 18) / 3, 0, 10)
	var target := mini(98, 69 + maturity + clampi(int(leader.edge), -2, 6) + defense + (6 if state.hardcore_mode else 0))
	var capacity := 0
	for dist in state.distributors:
		capacity += int(dist.get("base_units", 0))
	var minimum := maxi(1, roundi(clampf(capacity * 0.18, 12.0, 44.0) * EstateSim.era_market_scale(state.year)))
	race.merge({"rival_id": int(leader.id), "rival_name": String(leader.name), "focus": focus,
		"bids": bids,
		"minimum": minimum, "defense": defense, "maturity": maturity,
		"target": target, "played": 0, "wins": 0, "factor": race.get("factor", 1.0),
		"completed": rounds, "titles": race.get("titles", 0)}, true)
	var topic: Dictionary = CHANNEL_ROUNDS[focus]
	events.append({"type": "channel_round", "title": "渠道争夺 · " + String(topic.name), "room": "sales",
		"text": "%s%s%s以【%s】参与%s，每月交付至少 %d 件且达到 %d 分即胜。三个月赢两次可获下季优先供货。%s。详见卖场 → 下游分销。" % [
			race.get("result", ""), leader.seat, leader.name, leader.product, topic.name, minimum, target, topic.hint]})


# 连锁扩张期，建成区域仓的批发商可承接更多大宗采购。线上采购普及后回归常规吞吐。
static func warehouse_bonus(year: int, level: int) -> float:
	var expansion := clampf((year - 1994) / 6.0, 0.0, 1.0) * clampf((2013 - year) / 8.0, 0.0, 1.0)
	return (0.07 + 0.30 * expansion) * clampi(level, 0, 3)


static func _wholesale_order(state: GameState, rival: Dictionary, bid: Dictionary, demand: float) -> Dictionary:
	# 各企业独立备货，最多投入现金的四分之一。退市、被买断或无可用产品时改走低毛利代理。
	var own := false
	if int(bid.get("pid", -1)) >= 0:
		for rp in state.rival_products:
			if int(rp.id) == int(bid.pid) and int(rp.rival_id) == int(rival.id):
				own = true
				break
	var premium := clampf((int(bid.get("quality", 65)) - 75) * 0.006, -0.10, 0.12) if own else 0.0
	var price := roundi(1800.0 * EstateSim.era_ops_mult(state.year) * (1.0 + premium))
	var cost := roundi(price * (0.60 if own else 0.70))
	var level := clampi(int(rival.get("warehouse_level", 0)), 0, 3)
	var capacity := demand * (1.0 + warehouse_bonus(state.year, level))
	var volume := mini(roundi(capacity), maxi(0, int(rival.cash) / 4 / cost))
	# 全国仓网成熟后，批发商承担跨区履约及售后。只按实际交货收取。
	var market := EstateSim.era_market_scale(state.year)
	var reach := clampf((market - 2.0) / 4.0, 0.0, 1.0)
	var service := roundi(volume * price * 0.10 * reach)
	# v3.7 对称运营成本与税负摩擦（基层人力、S&M/G&A 与所得税），避免头部两家批发友商零成本膨胀锁死排名第 1-2 位
	var ws_diff_g: float = float(TurnEngine.difficulty_profile(state.npc_difficulty).get("npc_growth", 1.0))
	var ws_damp: float = 1.0 / (1.0 + float(maxi(0, int(rival.cash))) / maxf(1.0, _damp_base(state) * 0.5))
	var raw_net := maxi(0, volume * (price - cost) - service)
	# 成熟仓网用实际吞吐摊薄分拣与交付成本。代理单只能利用通用仓储，自研还可共用售后。
	var automation := clampf((market - 7.25) / 0.5, 0.0, 1.0)
	var retained := float(raw_net) * 0.04 * ws_diff_g * ws_damp
	if automation > 0.0 and level > 0:
		# 跨区网络过大后，边际履约收益随行业容量饱和而递减。
		var saturation := maxf(0.0, float(rival.cash) / (7500000.0 * EstateSim.era_economy_mult(state.year)) - 1.0)
		retained += raw_net * automation * level * (0.0105 if own else 0.005) / (1.0 + 13.0 * saturation)
	var profit := mini(roundi(retained), maxi(0, CASH_LIMIT - int(rival.cash)))
	rival["cash"] = int(rival.cash) + profit
	# 只有自有产品的实际出货可以支持新仓。先支付扩建成本，下月才有额外吞吐。
	var spent := 0
	if own and volume > 0:
		rival["wholesale_units"] = int(rival.get("wholesale_units", 0)) + volume
		if level < 3 and int(rival.wholesale_units) >= int(strategy_for(rival).warehouse_units[level]):
			var budget := roundi(60000.0 * (level + 1) * EstateSim.era_ops_mult(state.year))
			if int(rival.cash) >= budget * 5:
				spent = budget
				rival["cash"] = int(rival.cash) - spent
				rival["warehouse_level"] = level + 1
	return {"volume": volume, "profit": profit, "spent": spent, "warehouse_level": level}


# 全国批发先看市场规模和仓配能力，再用实际周转金限制出货。未参赛时不记录输赢。
static func _settle_national_orders(state: GameState, by_id: Dictionary, bids: Array, age: int, race: Dictionary = {}) -> void:
	var market := EstateSim.era_market_scale(state.year)
	var reach := lerpf(0.14, 1.10, clampf(float(age - 18) / 42.0, 0.0, 1.0))
	# 早期铺设全国网点能迅速拓宽销路，市场成熟后新增需求受到仓网吞吐约束。
	var cycle := float(EstateSim.macro_cycle_info(state.year, state.month).demand_mult)
	var demand := _national_volume(market) * reach * cycle
	var share := 0.80
	if not race.is_empty():
		share = 0.70 if race.last_won else 1.0
		race["last_secondary"] = {}
	for i in mini(2, bids.size()):
		var bid: Dictionary = bids[i]
		var rv: Dictionary = by_id.get(int(bid.id), {})
		if rv.is_empty() or int(rv.get("wholesale_turn", -1)) == state.turn_index:
			continue
		rv["wholesale_turn"] = state.turn_index
		var order := _wholesale_order(state, rv, bid, demand * (share if i == 0 else 0.70))
		if race.is_empty():
			continue
		if i == 0:
			race["last_profit"] = order.profit
			race["last_spent"] = order.spent
			race["last_warehouse"] = order.warehouse_level
			race["last_rival"] = String(rv.name)
			race["last_volume"] = order.volume
		else:
			order["name"] = String(rv.name)
			race["last_secondary"] = order


static func _settle_channel_race(state: GameState, data: DataLoader, active: Array, by_id: Dictionary, events: Array) -> void:
	var race := state.channel_race
	var age := state.turn_index - (state.start_year - 1984) * 12 + 1
	if active.is_empty() or age < 18 or int(race.get("settled_turn", -1)) == state.turn_index:
		return
	var participating := not state.distributors.is_empty() and not state.own_products.is_empty()
	# 玩家未签约、尚未入围或上季对手被并购时，市场照常下单，不向玩家发出比赛通知。
	if not participating or race.is_empty() or not by_id.has(int(race.rival_id)):
		var focus := ((age - 18) / 3) % CHANNEL_ROUNDS.size()
		_settle_national_orders(state, by_id, _channel_bidders(state, active, focus), age)
	if not participating:
		return
	var lifetime := 0
	var delivered := 0
	var points := 0
	for dist in state.distributors:
		lifetime += int(dist.get("total_sold", 0))
		if int(dist.get("last_trade_turn", -1)) == state.turn_index:
			var units := int(dist.last_month_sold)
			delivered += units
			points += units * int(dist.get("bid_score", 0))
	# 首轮只发预告。老存档也从下一次真实提货开始，绝不追溯计费。
	if race.is_empty():
		if lifetime < 350 or delivered == 0:
			return
		_rankings_cache_sig = ""
		if int(company_rankings(state, data).player_rank) > 3:
			return
		_open_channel_round(state, active, events)
		race["settled_turn"] = state.turn_index
		return
	race["settled_turn"] = state.turn_index
	var rival: Dictionary = by_id.get(int(race.rival_id), {})
	if rival.is_empty():
		race["result"] = "原对手退出，本轮作废。"
		race["factor"] = 1.0
		race["streak"] = 0
		_open_channel_round(state, active, events)
		return
	# 按真实提货量加权。零提货不得分，不能拿一件高分样品代表低分货盘。
	var score := roundi(float(points) / maxi(1, delivered))
	var won := delivered >= int(race.minimum) and score >= int(race.target)
	race["last_won"] = won
	race["last_target"] = race.target
	race["last_minimum"] = race.minimum
	race["last_score"] = score
	race["last_units"] = delivered
	race["played"] = int(race.played) + 1
	race["wins"] = int(race.wins) + int(won)
	# 副供货商被收购时只补空席，主标、分数门槛和本季已取得的胜场不变。
	var bids: Array = race.get("bids", [{"id": int(rival.id)}])
	if bids.size() == 2 and not by_id.has(int(bids[1].id)):
		bids.pop_back()
	if bids.size() == 1 and active.size() > 1:
		for replacement in _channel_bidders(state, active, int(race.focus)):
			if int(replacement.id) != int(rival.id):
				bids.append(replacement)
				break
	_settle_national_orders(state, by_id, bids, age, race)
	if int(race.played) == 3:
		var secured := int(race.wins) >= 2
		race["completed"] = int(race.completed) + 1
		race["titles"] = int(race.titles) + int(secured)
		race["streak"] = int(race.get("streak", 0)) + 1 if secured else 0
		if int(race.streak) > int(race.get("record", 0)):
			race["record"] = race.streak
			if int(race.streak) in [3, 6]:
				var honor := "渠道大满贯" if int(race.streak) == 3 else "渠道双冠王"
				state.add_chronicle(honor, "连续 %d 季拿下渠道优先供货权，横扫技术选型、采购比价和品牌招标。" % race.streak)
				events.append({"type": "channel_honor", "room": "sales", "title": honor, "text": "连续 %d 季获得优先供货权，已载入公司大事记。" % race.streak})
		race["factor"] = 1.10 if secured else 0.78
		race["result"] = "上季 %d 胜 %d 负，%s。" % [race.wins, 3 - int(race.wins), "优先供货，提货量 +10%" if secured else "失去部分份额，提货量 -22%"]
		_open_channel_round(state, active, events)


# 挑战者优先进入有实际销量、尚未拥挤的品类。只使用本月公开销量，不读取玩家现金。
static func _contested_category(state: GameState, available: Array, counts: Dictionary, firm: Dictionary = {}) -> Dictionary:
	var sales := {}
	for op in state.own_products:
		if not bool(op.get("obsolete", false)):
			var cid := int(op.get("category_id", -1))
			sales[cid] = int(sales.get(cid, 0)) + int(op.get("last_month_sold", 0))
	var best := {}
	var highest := 0.0
	for cat in available:
		var cid := int(cat.id)
		var rivals := int(counts.get(cid, 0))
		var potential := float(sales.get(cid, 0)) / (1.0 + rivals)
		# 先看真实需求，再让风格影响相近的机会。无销量和已饱和的品类仍不追击。
		var recent := state.turn_index - int(cat.get("unlock_month", 0)) <= 96
		match String(firm.get("style", "")):
			"研发型":
				if recent:
					potential *= 1.25
			"价格战型":
				if not recent:
					potential *= 1.20
			"扩张型":
				if rivals == 0:
					potential *= 1.20
			"稳健型":
				if cid == int(firm.get("tech_focus", -1)):
					potential *= 1.25
		if rivals < 2 and potential > highest:
			highest = potential
			best = cat
	return best


# 外埠厂商随本地市场集中逐步入驻。旧存档清场时优先恢复至少三家对手。
static func _regional_openings(state: GameState, active: Array) -> int:
	if state.acquired_rival_ids.is_empty():
		return 0
	var openings := maxi(0, NEMESIS_MAX_COUNT - active.size())
	var acquired := state.ma_deals_done
	if acquired < 12 or state.turn_index - (state.start_year - 1984) * 12 < 60:
		return openings
	var branches := 0
	for rv in active:
		branches += int(rv.get("regional_branch", false))
	var remaining := active.size() - branches
	# 本地并购占比达到 2/3、3/4、4/5 时，各有一家外埠厂商愿意进场。
	var target := clampi(acquired / maxi(1, remaining) - 1, 0, REGIONAL_BRANCHES.size())
	return maxi(openings, target - branches)


static func _enter_regional_branches(state: GameState, data: DataLoader, active: Array, categories: Array, rng: RandomNumberGenerator, events: Array, openings: int) -> void:
	var occupied := {}
	var peer_cash := 0
	for rv in state.rivals:
		occupied[int(rv.get("id", -1))] = true
		if int(rv.get("found_year", 1984)) <= state.year and not bool(rv.get("regional_branch", false)):
			peer_cash = maxi(peer_cash, int(rv.get("cash", 0)))
	# 总部只在开业时拨款一次，历史并购对象也可作参照，但不计未来企业和其他分公司。
	var scale := EstateSim.era_economy_mult(state.year)
	var entry_worth := state.net_worth(data)
	var budget := clampf(peer_cash * 0.80, 6000000.0 * scale, 36000000.0 * scale)
	var counts := {}
	for prod in state.rival_products:
		if not state.acquired_rival_ids.has(str(int(prod.get("rival_id", -1)))):
			var cid := int(prod.get("category_id", -1))
			counts[cid] = int(counts.get(cid, 0)) + 1
	# 首家优先跟进玩家热销产品，其他厂商选择不同赛道，避免同时挤压同一品类。
	var choices := categories.duplicate()
	var focus := _contested_category(state, choices, counts)
	if focus.is_empty():
		var own := {}
		for op in state.own_products:
			if not bool(op.get("obsolete", false)):
				own[int(op.get("category_id", -1))] = true
		for cat in choices:
			if own.has(int(cat.id)) and int(counts.get(int(cat.id), 0)) < 2:
				focus = cat
				break
	var arrivals := PackedStringArray()
	for spec in REGIONAL_BRANCHES:
		if arrivals.size() >= openings or choices.is_empty():
			break
		var rid := int(spec.id)
		if occupied.has(rid) or state.acquired_rival_ids.has(str(rid)):
			continue
		var category := focus if rid == REGIONAL_BRANCHES[0].id else {}
		if category.is_empty():
			var open := choices.filter(func(c: Dictionary) -> bool: return not counts.has(int(c.id)))
			category = _pick_rival_category(spec, open if not open.is_empty() else choices, rng, state.turn_index, counts)
		choices.erase(category)
		var funding := roundi(budget * float(spec.share))
		var branch := {"id": rid, "name": spec.name, "style": spec.style, "regional_branch": true,
			"found_year": state.year, "cash": funding, "behind_at_entry": entry_worth >= 2 * funding, "reputation": 68,
			"tech_focus": int(category.id), "relation": 0}
		state.rivals.append(branch)
		active.append(branch)
		state.rival_products.append(_create_rival_product(state, branch, category, rng, true))
		arrivals.append(spec.name)
	if not arrivals.is_empty():
		events.append({"type": "rival_news", "room": "mgmt", "title": "外埠厂商进京",
			"text": "%s带着自有产品进驻中关村，参与渠道争夺。分公司由外地总部控股，不单独出售。" % "、".join(arrivals)})


static func step_monthly_rivals(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	var active_rvs: Array = active_rivals(state)
	if active_rvs.is_empty() and state.acquired_rival_ids.is_empty():
		return

	var avail_cats: Array = OperationsSim.rd_open_categories(state, data)
	var openings := _regional_openings(state, active_rvs)
	if openings > 0:
		_enter_regional_branches(state, data, active_rvs, avail_cats, rng, events, openings)
	if active_rvs.is_empty():
		return
	var rival_by_id: Dictionary = {}
	var opening_cash := {}
	for rv in active_rvs:
		rival_by_id[int(rv["id"])] = rv
		opening_cash[int(rv["id"])] = int(rv.get("cash", 0))

	# 1. 结算所有在售 AI 竞品的月度出货、营收与生命周期淘汰（自动剔除已被并购友商的产品）
	# 玩家在某品类拥有现货「品类领跑」自研王牌时，真实压制同品类友商销量 -24%
	var player_leader_cats: Dictionary = {}
	for op_ld in state.own_products:
		if int(op_ld.get("stock", 0)) <= 0 or bool(op_ld.get("obsolete", false)):
			continue
		var ci_ld: Dictionary = OperationsSim.own_product_competitiveness(state, data, op_ld)
		if String(ci_ld.get("tier", "")) == "leader":
			player_leader_cats[int(op_ld.get("category_id", -1))] = true

	var cycle_demand := float(EstateSim.macro_cycle_info(state.year, state.month).demand_mult)
	var diff_p: Dictionary = TurnEngine.difficulty_profile(state.npc_difficulty)
	var diff_growth := float(diff_p.get("npc_growth", 1.0))
	var era_ops_m: float = EstateSim.era_ops_mult(state.year)
	var era_s_mult: float = EstateSim.era_market_scale(state.year)
	var channel_scale := _channel_scale(state.year)
	var kept_prods: Array = []
	for rp in state.rival_products:
		if state.acquired_rival_ids.has(str(int(rp.get("rival_id", -1)))):
			continue
		rp["age_months"] = int(rp.get("age_months", 0)) + 1
		var age: int = int(rp["age_months"])
		var qual: int = int(rp.get("quality", 62))
		var base_u: float = 28.0 + float(qual) * 0.85
		var age_decay: float = clampf(1.12 - float(age) * 0.022, 0.25, 1.12)
		var player_press: float = 0.76 if player_leader_cats.has(int(rp.get("category_id", -1))) else 1.0
		var hc_rival_press: float = 1.12 if state.hardcore_mode else 1.0
		var m_sales: int = maxi(5, int(round(base_u * age_decay * player_press * hc_rival_press * cycle_demand * rng.randf_range(0.82, 1.24))))
		rp["monthly_sales"] = m_sales
		rp["total_sold"] = int(rp.get("total_sold", 0)) + m_sales
		var rv_owner: Dictionary = rival_by_id.get(int(rp.get("rival_id", -1)), {})
		if not rv_owner.is_empty():
			var reach := _funded_reach(channel_scale, int(rv_owner.get("cash", 0)), era_ops_m)
			var margin_rev: int = int(round(float(m_sales * int(rp.get("price", 800))) * 0.13 * era_s_mult * diff_growth * reach))
			rv_owner["cash"] = mini(CASH_LIMIT, int(rv_owner.get("cash", 200000)) + margin_rev)
		if age <= 32:
			kept_prods.append(rp)
	state.rival_products = kept_prods

	# 2. 已成立活跃公司随年代复利成长（v3.7 A2：声望异质化权重 + OPS 口径增长 + 单旋钮 RIVAL_FLAT_K 标定）
	var era_m: float = EstateSim.era_economy_mult(state.year)
	var damp_base := _damp_base(state)
	# 大型企业额外扩张的回报随资本占用下降。行业容量随经济增长，不取玩家资产或排名。
	var expansion_budget := era_m * lerpf(6500000.0, 6000000.0, clampf((state.year - 2003) / 9.0, 0.0, 1.0))
	for rv in active_rvs:
		var cur_c: int = int(rv.get("cash", 200000))
		var style: String = String(rv.get("style", "稳健型"))
		var growth_rate: float = 0.0132 if style == "扩张型" else (0.0116 if style == "研发型" else (0.0086 if style == "价格战型" else 0.0100))
		var style_damp_m: float = 1.18 if style == "扩张型" else (1.10 if style == "研发型" else (0.84 if style == "价格战型" else 0.96))
		var size_damp: float = 1.0 / (1.0 + float(cur_c) / (damp_base * style_damp_m))
		var saturation := maxf(0.0, float(cur_c) / expansion_budget - 1.0)
		var eff_rate: float = growth_rate * size_damp * diff_growth / (1.0 + saturation)
		var compound_gain: int = int(round(float(cur_c) * rng.randf_range(-0.0025, eff_rate * 2.0)))
		var w_i: float = float(rv.get("scale_w", clampf(pow(float(int(rv.get("reputation", 25))) / 50.0, 1.5), 0.16, 1.60)))
		var funded := _funded_reach(channel_scale, cur_c, era_ops_m)
		var flat_delta: int = int(round(float(rng.randi_range(-6000, 34000)) * era_ops_m * RIVAL_FLAT_K * w_i * diff_growth * funded))
		var delta: int = compound_gain + flat_delta
		rv["cash"] = clampi(cur_c + delta, 80000, CASH_LIMIT)
		if delta > int(round(20000.0 * era_m)):
			rv["reputation"] = mini(99, int(rv.get("reputation", 25)) + 1)

	# 3. 自主新品研发与发布（随 72 家友商池同步适度抬高在售区间，前期 6–11 款、2000+ 扩容至 12–15 款，仍严格节流防泛滥）
	var target_min: int = mini(12 if state.year >= 2000 else 8, 6 + active_rvs.size() / (8 if state.year >= 2000 else 10))
	var target_max: int = mini(15 if state.year >= 2000 else 11, 8 + active_rvs.size() / (6 if state.year >= 2000 else 8))
	var last_rel_turn: int = -99
	var rv_last_launch: Dictionary = {}
	var rv_prod_cnt: Dictionary = {}
	var cat_prod_cnt: Dictionary = {}
	for rp_ck in state.rival_products:
		var rt_v: int = int(rp_ck.get("release_turn", -99))
		if rt_v > last_rel_turn:
			last_rel_turn = rt_v
		var rid_ck: int = int(rp_ck.get("rival_id", -1))
		if rid_ck >= 0:
			rv_prod_cnt[rid_ck] = int(rv_prod_cnt.get(rid_ck, 0)) + 1
			if rt_v > int(rv_last_launch.get(rid_ck, -999)):
				rv_last_launch[rid_ck] = rt_v
		var cid_ck: int = int(rp_ck.get("category_id", -1))
		if cid_ck >= 0:
			cat_prod_cnt[cid_ck] = int(cat_prod_cnt.get(cid_ck, 0)) + 1
	var turns_since_launch: int = state.turn_index - last_rel_turn
	var launches_this_month: int = 0
	var mature := state.turn_index - (state.start_year - 1984) * 12 >= 30
	var diff_pace: float = float(diff_p.get("rival_pace_mult", 1.0))
	var pace_min_m: int = maxi(1, roundi(float(2 if state.year >= 2000 else 3) * diff_pace))
	if mature and state.rival_products.size() < target_min:
		launches_this_month = int(turns_since_launch >= pace_min_m)
	elif state.rival_products.size() < target_min:
		if turns_since_launch >= maxi(2, roundi(4.0 * diff_pace)) or (turns_since_launch >= pace_min_m and rng.randf() < 0.50):
			launches_this_month = 1
	elif state.rival_products.size() < target_max:
		if turns_since_launch >= maxi(3, roundi(6.0 * diff_pace)) and rng.randf() < 0.65:
			launches_this_month = 1
		elif turns_since_launch >= maxi(3, roundi(5.0 * diff_pace)) and rng.randf() < 0.38:
			launches_this_month = 1
	if launches_this_month > 0 and not avail_cats.is_empty():
		var elig_rvs: Array = []
		for rv_c in active_rvs:
			var rcid: int = int(rv_c.get("id", -1))
			if int(rv_prod_cnt.get(rcid, 0)) >= 2:
				continue
			if state.turn_index - int(rv_last_launch.get(rcid, -999)) < 12:
				continue
			elig_rvs.append(rv_c)
		if not elig_rvs.is_empty():
			var rv_pick: Dictionary = elig_rvs[rng.randi_range(0, elig_rvs.size() - 1)]
			var cat := {}
			var investment := 0
			# 两家全国供货商也受行业上新总量、单企冷却与持有量约束。
			if mature:
				# 先按冷却和在售数量确定供货商，再按其实际经营风格选品。
				var suppliers := []
				var oldest := state.turn_index - 19
				for bid in _channel_bidders(state, active_rvs, 0):
					var rid := int(bid.id)
					var last := int(rv_last_launch.get(rid, -999))
					if last >= state.turn_index - 19 or int(rv_prod_cnt.get(rid, 0)) >= 2:
						continue
					if last < oldest:
						suppliers.push_front(rival_by_id[rid])
						oldest = last
					else:
						suppliers.append(rival_by_id[rid])
				var investor: Dictionary = suppliers[0] if not suppliers.is_empty() else rv_pick
				var target := _contested_category(state, avail_cats, cat_prod_cnt, investor)
				if target.is_empty():
					target = _pick_rival_category(investor, avail_cats, rng, state.turn_index, cat_prod_cnt)
				if not target.is_empty():
					var cost := roundi(float(target.get("dev_cost", 20000)) * EstateSim.era_rd_cost_mult(state.year))
					for candidate in suppliers:
						if int(candidate.cash) >= cost * 4:
							rv_pick = candidate
							cat = target
							investment = cost
							break
			if cat.is_empty():
				cat = _pick_rival_category(rv_pick, avail_cats, rng, state.turn_index, cat_prod_cnt)
			if not cat.is_empty():
				var new_p: Dictionary = _create_rival_product(state, rv_pick, cat, rng, false, investment)
				if investment > 0:
					rv_pick["cash"] = int(rv_pick.cash) - investment
					new_p["rd_spend"] = investment
				state.rival_products.append(new_p)
				events.append({
					"type": "rival_launch",
					"room": "mgmt",
					"title": "劲敌新品发布",
					"rival_name": String(new_p["rival_name"]),
					"product_name": String(new_p["name"]),
					"category_name": String(cat.get("name", "科技")).split("/")[0],
					"text": "%s（%s）推出【%s】新品《%s》（评分 %d · 定价 ¥%d），可在【卖场→友商新品】洽谈代理或版权收购。" % [
						String(new_p["rival_name"]),
						String(rv_pick.get("style", "稳健型")),
						String(cat.get("name", "科技")),
						String(new_p["name"]),
						int(new_p["quality"]),
						int(new_p["price"]),
					],
				})

	# 4. 动态地标争夺与多层合租（每 5 月一次：保留至少 3 座全空写字楼给玩家，其余友商可合租进已入驻大厦）
	if state.turn_index > 0 and state.turn_index % 5 == 0 and not data.landmarks.is_empty():
		var player_owned_lms: Dictionary = {}
		for ps in state.owned_sites:
			if String(ps.get("mode", "")) == "owned":
				player_owned_lms[int(ps.get("landmark_id", -1))] = true
		var free_lms: Array = []
		var share_lms: Array = []
		for lm in data.landmarks:
			var lid: int = int(lm["id"])
			if EstateSim.is_vacant_plot(lm) or not EstateSim.is_landmark_open(lm, state.year) or player_owned_lms.has(lid):
				continue
			if not state.rival_sites.has(str(lid)) and EstateSim.get_site_by_landmark(state, lid).is_empty():
				free_lms.append(lm)
			elif state.rival_sites.has(str(lid)):
				if rival_site_occupants(state, lid).size() < EstateSim.max_tenant_slots(lm):
					share_lms.append(lm)
		var pick_rv: Dictionary = active_rvs[rng.randi_range(0, active_rvs.size() - 1)]
		var nem_list_lm: Array = get_nemeses(state, data)
		if not nem_list_lm.is_empty() and rng.randf() < 0.55:
			pick_rv = nem_list_lm[rng.randi_range(0, nem_list_lm.size() - 1)] as Dictionary
			for n_cand in nem_list_lm:
				if String(((n_cand as Dictionary).get("archetype", {}) as Dictionary).get("key", "")) == "capital_hunter":
					pick_rv = n_cand as Dictionary
					break
		else:
			for _t in range(4):
				var cand_rv: Dictionary = active_rvs[rng.randi_range(0, active_rvs.size() - 1)]
				if int(cand_rv.get("cash", 0)) > int(pick_rv.get("cash", 0)):
					pick_rv = cand_rv
		var grab_empty: bool = free_lms.size() >= 4 and (share_lms.is_empty() or rng.randf() < 0.60)
		if grab_empty:
			var target_lm: Dictionary = free_lms[rng.randi_range(0, free_lms.size() - 1)]
			var tlid: int = int(target_lm["id"])
			state.rival_sites[str(tlid)] = {
				"rival_id": int(pick_rv["id"]),
				"rival_name": String(pick_rv["name"]),
				"landmark_id": tlid,
				"landmark_name": String(target_lm["name"]),
				"since_date": state.date_string(),
				"level": 1,
				"co_tenants": [],
			}
			events.append({
				"type": "rival_site",
				"room": "mgmt",
				"title": "友商抢滩地标",
				"rival_name": String(pick_rv["name"]),
				"landmark_name": String(target_lm["name"]),
				"text": "%s 宣布重金入驻【%s】，在中关村黄金地段布下新据点！" % [String(pick_rv["name"]), String(target_lm["name"])],
			})
		elif not share_lms.is_empty():
			var s_lm: Dictionary = share_lms[rng.randi_range(0, share_lms.size() - 1)]
			var slid: int = int(s_lm["id"])
			var s_rid: int = int(pick_rv["id"])
			if not has_rival_in_landmark(state, slid, s_rid):
				var rs_sh: Dictionary = state.rival_sites[str(slid)] as Dictionary
				if not rs_sh.has("co_tenants") or not (rs_sh["co_tenants"] is Array):
					rs_sh["co_tenants"] = []
				(rs_sh["co_tenants"] as Array).append({
					"rival_id": s_rid,
					"rival_name": String(pick_rv["name"]),
					"since_date": state.date_string(),
					"level": 1,
				})
				var occ_n: int = rival_site_occupants(state, slid).size()
				events.append({
					"type": "rival_site",
					"room": "mgmt",
					"title": "友商合租扩张",
					"rival_name": String(pick_rv["name"]),
					"landmark_name": String(s_lm["name"]),
					"text": "%s 承租【%s】富余楼层，与同栋企业形成产业集聚（现共 %d/%d 家入驻）！" % [
						String(pick_rv["name"]), String(s_lm["name"]), occ_n, EstateSim.max_tenant_slots(s_lm)
					],
				})

	_settle_channel_race(state, data, active_rvs, rival_by_id, events)
	for rv in active_rvs:
		var earned := int(rv.get("cash", 0)) - int(opening_cash[int(rv.id)])
		rv["monthly_operating_gain"] = lerpf(float(rv.get("monthly_operating_gain", 0)), float(earned), 2.0 / 37.0)
	# 5. A4 追踪各友商连续霸榜第 1 名月数（>=12 月记 ever_dominant_top1 供 TurnEngine 触发反超巨头事件）
	_rankings_cache_sig = ""
	var rk_after: Dictionary = company_rankings(state, data)
	var rk_list_after: Array = rk_after.get("list", []) as Array
	var leader_rid: int = -1
	if not rk_list_after.is_empty():
		var top0: Dictionary = rk_list_after[0] as Dictionary
		if not bool(top0.get("is_player", false)):
			leader_rid = int(top0.get("rival_id", -1))
	for rv_s in state.rivals:
		var rvd: Dictionary = rv_s as Dictionary
		var rvid: int = int(rvd.get("id", -1))
		if rvid >= 0 and rvid == leader_rid and not state.acquired_rival_ids.has(str(rvid)):
			var st_cnt: int = int(rvd.get("top1_streak", 0)) + 1
			rvd["top1_streak"] = st_cnt
			if st_cnt >= 12:
				rvd["ever_dominant_top1"] = true
		else:
			rvd["top1_streak"] = 0

	# 6. P0 动态核心宿敌检查与递补（淘汰被并购或已被 2× 净资产甩开的宿敌，晋升同赛道新宿敌）
	refresh_nemeses(state, data, events)


static func generate_monthly_newspaper(state: GameState, data: DataLoader, mkt: Dictionary, events: Array) -> Dictionary:
	return publish_monthly_newspaper(state, data, mkt, events)


static func publish_monthly_newspaper(state: GameState, data: DataLoader, mkt: Dictionary, events: Array) -> Dictionary:
	var issue_no: int = state.turn_index + 1
	var headline: String = ""
	var lead_story: String = ""
	var rival_news: Array = []
	var court_wire: Array = []
	var featured_launch: Dictionary = {}
	var featured_site: Dictionary = {}

	for ev in events:
		var et: String = String(ev.get("type", ""))
		var txt: String = String(ev.get("text", ""))
		var ttl: String = String(ev.get("title", ""))
		if et in ["era_complete", "bankrupt"]:
			headline = ttl
			lead_story = txt
		elif et == "rival_overtaken_top" and headline.is_empty():
			headline = ttl
			lead_story = txt
		elif et == "nw_ladder_up" and bool(ev.get("major", false)) and headline.is_empty():
			headline = ttl
			lead_story = txt
		elif et == "annual_award" and headline.is_empty():
			var aw_yr: int = int(ev.get("award_year", state.year))
			headline = "%d 年度中关村科技峰会颁奖：%s 载誉而归！" % [aw_yr, state.company_name]
			lead_story = txt
		elif et == "milestone_reached" and headline.is_empty():
			headline = "商业里程碑：%s" % ttl
			lead_story = txt
		elif et == "era_event" and headline.is_empty():
			headline = "时代风口：%s" % ttl
			lead_story = txt
		elif et == "district_hotspot" and headline.is_empty():
			headline = "中关村商圈风口迁移：%s" % ttl
			lead_story = txt
		elif et == "research_completed" and headline.is_empty():
			var lead_nm: String = String(ev.get("lead_name", ""))
			headline = "%s 重磅自研新品震撼上市！" % state.company_name
			lead_story = ("%s 主程 %s 接受本报专访表示：“咱们把核心指标全打磨到极致，就是要在中关村靠真功夫说话！”" % [txt, lead_nm]) if not lead_nm.is_empty() else txt
		elif et == "staff_left":
			rival_news.append("%s：%s（中关村同行议论纷纷，人才争夺战愈演愈烈）" % [ttl, txt])
		elif et in ["channel_round", "rival_news"]:
			rival_news.push_front("%s：%s" % [ttl, txt])
		elif et in ["rival_launch", "rival_site", "landmark_opened", "rival_founded", "talent_arrived", "rd_breakthrough", "agency_tier_up"]:
			rival_news.append("%s：%s" % [ttl, txt])
			if et == "rival_launch" and featured_launch.is_empty():
				featured_launch = ev
			elif et == "rival_site" and featured_site.is_empty():
				featured_site = ev
		elif et in ["lawsuit_alert", "spy_blocked", "spy_hit", "catalog_unlock", "tender_arrived", "feature_unlocked", "category_unlocked", "stock_ipo", "piracy_alert", "rd_hurdle", "own_product_retired"]:
			court_wire.append("%s · %s" % [ttl, txt])

	# 先计算当月已挂牌股市龙虎榜（1990年12月开市前为空，绝不穿越）
	var stock_rows_pre: Array = []
	for s in StockSim.listed_stocks(state):
		var pr0: float = float(s.get("price", 10.0))
		var prv0: float = maxf(0.01, float(s.get("prev_price", pr0)))
		stock_rows_pre.append({
			"code": String(s.get("code", "")),
			"name": String(s.get("name", "")),
			"price": pr0,
			"change_pct": snappedf(((pr0 - prv0) / prv0) * 100.0, 0.1),
		})
	stock_rows_pre.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("change_pct", 0.0)) > float(b.get("change_pct", 0.0))
	)

	var active_cnt: int = active_rivals(state).size()
	if headline.is_empty():
		var rev: int = int(mkt.get("revenue", 0))
		# 营收头条阈值随年代经济规模动态抬升，并每 3 月限报一次，避免后期 30 年复读“科技新星”
		var rev_bar: int = int(round(150000.0 * EstateSim.era_economy_mult(state.year)))
		var allow_rev_headline: bool = rev >= rev_bar and (state.turn_index % 3 == 0)
		if state.turn_index == 0:
			headline = "1984 电子一条街启航：%s 挂牌中关村！" % state.company_name
			lead_story = "随着国家信息技术浪潮初起，海淀中关村首批 %d 家创业企业相继挂牌。本报将每月追踪新品上市、新地标竣工与时代风云。" % (active_cnt + 1)
		elif allow_rev_headline:
			var star_mgr_name: String = ""
			for s_m in state.owned_sites:
				var mgr_d: Dictionary = EstateSim.get_site_manager(state, s_m)
				if not mgr_d.is_empty():
					star_mgr_name = String(mgr_d.get("name", ""))
					break
			var stage_tag: String = "科技巨头" if (state.ipo_completed or state.year >= 2002) else ("行业龙头" if state.year >= 1993 else "科技新星")
			var h_idx: int = (state.turn_index / 3) % 3
			if h_idx == 0:
				headline = "%s 单月大卖 %s，领跑中关村核心商圈" % [state.company_name, ThemeFactory.fmt_compact_money(rev)]
			elif h_idx == 1:
				headline = "产销两旺！%s 月度营收冲上 %s 刷新纪录" % [state.company_name, ThemeFactory.fmt_compact_money(rev)]
			else:
				headline = "%s 稳居渠道前列，单月交付 %d 台创佳绩" % [state.company_name, int(mkt.get("units", 0))]
			var mgr_quote: String = " 门店王牌店长 %s 笑道：“海淀客流一波接一波，咱货架都快不够摆了！”" % star_mgr_name if not star_mgr_name.is_empty() else ""
			lead_story = "据本报渠道监测，%s 本月共交付 %d 台/套产品，行业声望达 %d，稳居海淀备受瞩目的%s阵营。%s" % [state.company_name, int(mkt.get("units", 0)), state.reputation, stage_tag, mgr_quote]
		elif not featured_site.is_empty():
			var rv_nm_s: String = String(featured_site.get("rival_name", "头部友商"))
			var ceo_s: String = _ceo_name_for_company(state, rv_nm_s)
			headline = "%s 重金抢滩【%s】，中关村写字楼再起争夺战" % [rv_nm_s, String(featured_site.get("landmark_name", "核心地标"))]
			lead_story = "%s %s 放话：“占住黄金地段，就占住了未来五年的中关村流量入口。”" % [String(featured_site.get("text", "")), ceo_s]
		elif not featured_launch.is_empty():
			var rv_nm_l: String = String(featured_launch.get("rival_name", "友商"))
			var ceo_l: String = _ceo_name_for_company(state, rv_nm_l)
			headline = "%s 发布《%s》，正面角逐%s赛道" % [rv_nm_l, String(featured_launch.get("product_name", "新品")), String(featured_launch.get("category_name", "科技"))]
			lead_story = "%s %s 对本报直言：“技术迭代不等人，这一代新品我们势在必得！”" % [String(featured_launch.get("text", "")), ceo_l]
		elif not stock_rows_pre.is_empty() and float(stock_rows_pre[0]["change_pct"]) >= 7.5:
			var star: Dictionary = stock_rows_pre[0]
			var board_s: String = ProgressionSim.listing_board_label(state.year, state.month)
			headline = "%s焦点：%s 单月飙涨 +%.1f%% 引爆市场人气" % [board_s, String(star["name"]), float(star["change_pct"])]
			lead_story = "本月【%s (%s)】收报 ¥%.2f，领涨%s科技板块；目前共有 %d 款科技产品在中关村同台竞技。" % [String(star["name"]), String(star["code"]), float(star["price"]), board_s, state.rival_products.size()]
		else:
			headline = "%s 商圈观察：%d 款在售竞品与 %d 座地标格局速览" % [state.date_string(), state.rival_products.size(), state.rival_sites.size() + state.owned_sites.size()]
			lead_story = "本月%s保持稳健运营，中关村 %d 家活跃科技企业正围绕核心软硬件赛道展开新一轮角逐。" % [state.company_name, active_cnt + 1]

	# 组装本月热销与市占榜 Top 5（玩家产品与 AI 竞品同台排序）
	var board: Array = []
	for op in state.own_products:
		var cat_o: Dictionary = data.categories_by_id.get(int(op.get("category_id", 0)), {})
		board.append({
			"name": String(op.get("name", "")),
			"company": state.company_name,
			"category": String(cat_o.get("name", "自研")),
			"sales": int(op.get("last_month_sold", maxi(1, int(op.get("total_sold", 0))))),
			"price": int(op.get("sell_price", 0)),
			"score": int(op.get("weighted_score", 70)),
			"share_pct": int(op.get("market_share_pct", 35)),
			"is_player": true,
		})
	for ag in state.agencies:
		var cat_a: Dictionary = data.categories_by_id.get(int(ag.get("category_id", 0)), {})
		board.append({
			"name": String(ag.get("name", "")),
			"company": "%s(代理)" % state.company_name,
			"category": String(cat_a.get("name", "代理")),
			"sales": int(ag.get("last_month_sold", maxi(1, int(ag.get("total_sold", 0))))),
			"price": int(ag.get("sell_price", 0)),
			"score": int(ag.get("quality", 55)),
			"share_pct": int(ag.get("market_share_pct", 25)),
			"is_player": true,
		})
	for rp in state.rival_products:
		var cat_r: Dictionary = data.categories_by_id.get(int(rp.get("category_id", 0)), {})
		board.append({
			"name": String(rp.get("name", "")),
			"company": String(rp.get("rival_name", "友商")),
			"category": String(cat_r.get("name", "科技")),
			"sales": int(rp.get("monthly_sales", 30)),
			"price": int(rp.get("price", 800)),
			"score": int(rp.get("quality", 62)),
			"share_pct": 0,
			"is_player": false,
		})
	board.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a.get("sales", 0))
		var sb: int = int(b.get("sales", 0))
		if sa != sb:
			return sa > sb
		return int(a.get("score", 0)) > int(b.get("score", 0))
	)
	if board.size() > 5:
		board.resize(5)

	# 复用已排序的科创股市龙虎榜（1990年12月开市前为空）
	var stock_board: Array = []
	for i in range(mini(2, stock_rows_pre.size())):
		stock_board.append(stock_rows_pre[i])
	if stock_rows_pre.size() >= 4:
		for j in range(stock_rows_pre.size() - 2, stock_rows_pre.size()):
			stock_board.append(stock_rows_pre[j])

	if rival_news.is_empty():
		var rv_pool: Array = []
		if state.year >= 2020:
			rv_pool = [
				"海淀科学城 %d 家科技企业激战国产算力与大模型应用赛道，万卡集群与端侧 AI 成为资本焦点。" % active_cnt,
				"本月 %d 家中关村硬科技巨头加快自主芯片与工业软件替代布局，多款旗舰研发进入冲刺期。" % active_cnt,
				"中关村科创观察：开源生态与私有化政企部署双轨并进，头部厂商研发投入屡创新高。",
			]
		elif state.year >= 2010:
			rv_pool = [
				"中关村软件园 %d 家活跃企业发力移动互联与企业上云，渠道加速从线下柜台向线上生态迁移。" % active_cnt,
				"海淀创业大街资本活跃，%d 家同业围绕智能手机供应链与云服务展开新一轮人才争夺战。" % active_cnt,
				"行业速递：手游、SaaS 与固态存储需求持续放量，多家头部厂商正加紧筹备换代旗舰。",
			]
		elif state.year >= 1998:
			rv_pool = [
				"宽带与门户浪潮席卷海淀，%d 家中关村科技公司加速布局互联网软件、宽带外设与网游业务。" % active_cnt,
				"中关村电子卖场进入品牌化与研发转型深水区，%d 家活跃同业紧盯企业 ERP 与多媒体市场。" % active_cnt,
				"产业观察：图形视窗与千兆网络换机潮持续释放，兼具自主研发与渠道纵深的厂商优势尽显。",
			]
		else:
			rv_pool = [
				"白颐路电子一条街客流如织，本月 %d 家活跃中关村同业保持平稳出货，多家头部厂商筹备换代新品。" % active_cnt,
				"海淀高校与院所技术转化提速，汉卡、微机与办公软件成为 %d 家创业企业角逐核心赛道。" % active_cnt,
				"中关村商情：国企与部委办公自动化采购持续升温，代理走量与自主立项正形成两条分化路线。",
			]
		rival_news.append(String(rv_pool[issue_no % rv_pool.size()]))
	if court_wire.is_empty():
		var cw_pool: Array = []
		if state.year >= 2015:
			cw_pool = [
				"北京知识产权法院通报：芯片架构与开源合规纠纷审理提速，高分自研企业建议常态化开启法务防火墙。",
				"%s与监管部门强化商业秘密与数据安全审查，规范化研发文档将成为维权胜诉关键凭证。" % ProgressionSim.listing_board_label(state.year, state.month),
			]
		elif state.year >= 1998:
			cw_pool = [
				"海淀知识产权法庭加大软件著作权与域名商标保护力度，鼓励自主研发企业积极开展专利授权。",
				"中关村行业协会发布反恶性挖角自律公约，建议核心研发骨干保持高忠诚度与默契培养。",
			]
		else:
			cw_pool = [
				"海淀知识产权法庭本月运行平稳，建议高分自研企业及时开启企业法务防火墙防范盗版抄袭。",
				"海淀工商与科委联合提醒：规范签约代理与自研版权登记，谨防商业间谍渗透核心项目。",
			]
		court_wire.append(String(cw_pool[issue_no % cw_pool.size()]))

	var edition: Dictionary = {
		"issue_no": issue_no,
		"year": state.year,
		"date": state.date_string(),
		"era": state.era_label(),
		"headline": headline,
		"lead_story": lead_story,
		"market_board": board,
		"stock_board": stock_board,
		"rival_news": rival_news.slice(0, 3),
		"court_wire": court_wire.slice(0, 3),
		"rival_site_count": state.rival_sites.size(),
		"rival_prod_count": state.rival_products.size(),
	}
	state.newspapers.insert(0, edition)
	if state.newspapers.size() > 24:
		state.newspapers.resize(24)
	state.newspaper_unread = true
	return edition


static func _ceo_name_for_company(state: GameState, company_name: String) -> String:
	for rv in state.rivals:
		if String(rv.get("name", "")) == company_name:
			return NpcEventSim.rival_ceo_name(rv)
	return NpcEventSim.rival_ceo_name({"id": absi(company_name.hash()) % 30, "name": company_name})


static func _pick_rival_category(rv: Dictionary, avail_cats: Array, rng: RandomNumberGenerator, turn_idx: int = 0, cat_counts: Dictionary = {}) -> Dictionary:
	if avail_cats.is_empty():
		return {}
	# 防单一赛道扎堆：优先从未饱和赛道（同品类竞品 <= 1 款）中立项
	var pool: Array = avail_cats
	if not cat_counts.is_empty():
		var under_cap: Array = []
		for c0 in avail_cats:
			if int(cat_counts.get(int(c0.get("id", -1)), 0)) <= 1:
				under_cap.append(c0)
		if not under_cap.is_empty():
			pool = under_cap
	var pref: int = int(rv.get("tech_focus", -1))
	for c in pool:
		if int(c.get("id", -2)) == pref and rng.randf() < 0.65:
			return c
	# 优先选择近 8 年解锁的新赛道，体现时代演进
	var modern_pool: Array = []
	for c in pool:
		if int(c.get("unlock_month", 0)) >= maxi(0, turn_idx - 96):
			modern_pool.append(c)
	if not modern_pool.is_empty() and rng.randf() < float(strategy_for(rv).modern):
		return modern_pool[rng.randi_range(0, modern_pool.size() - 1)]
	return pool[rng.randi_range(0, pool.size() - 1)]


# 仅在新品上市时响应在售竞品。以本品类当期正常价锚定折扣下限，避免连环竞价。
static func _launch_price(state: GameState, rv: Dictionary, cid: int, quality: int, reference: float, quote: float) -> int:
	var low := INF
	var total := 0.0
	var count := 0
	var best := 0
	for p in state.rival_products:
		var owner := int(p.get("rival_id", -1))
		var price := int(p.get("price", 0))
		if int(p.get("category_id", -1)) != cid or owner == int(rv.get("id", -1)) or price <= 0 or state.acquired_rival_ids.has(str(owner)):
			continue
		low = minf(low, price)
		total += price
		count += 1
		best = maxi(best, int(p.get("quality", 60)))
	if count > 0:
		match String(rv.get("style", "稳健型")):
			"价格战型":
				quote = maxf(reference * 0.74, minf(quote, low * 0.96))
			"研发型":
				if quality >= best + 3:
					quote = minf(reference * 1.26, quote * 1.05)
			"扩张型":
				quote *= 1.0 - 0.01 * clampi(int(rv.get("warehouse_level", 0)), 0, 3)
			"稳健型":
				quote = lerpf(quote, clampf(total / count, reference * 0.90, reference * 1.12), 0.5)
	return maxi(260, roundi(quote / 10.0) * 10)


static func _create_rival_product(
	state: GameState,
	rv: Dictionary,
	cat: Dictionary,
	rng: RandomNumberGenerator,
	is_initial: bool,
	investment: int = 0
) -> Dictionary:
	var rv_name: String = String(rv.get("name", "友商科技"))
	var prefix: String = rv_name.left(2)
	var cat_name: String = String(cat.get("name", "科技系统"))
	var clean_cat: String = cat_name.split("/")[0].strip_edges().left(4)
	var ver_num: int = 1 + (state.turn_index / 48) + rng.randi_range(0, 1)
	var tag_pool: Array = EDITION_TAGS_80S_90S if state.year < 2000 else (EDITION_TAGS_00S if state.year < 2010 else (EDITION_TAGS_10S if state.year < 2021 else EDITION_TAGS_20S))
	var tag_idx: int = rng.randi_range(0, tag_pool.size() - 1)
	var existing_names: Dictionary = {}
	for ep in state.rival_products:
		existing_names[String(ep.get("name", ""))] = true
	var prod_name: String = ""
	for attempt in range(tag_pool.size() * 3):
		var cand_tag: String = String(tag_pool[(tag_idx + attempt) % tag_pool.size()])
		var cand_ver: int = ver_num + int(attempt / tag_pool.size())
		var cand_name: String = "%s%s %d.0 %s" % [prefix, clean_cat, cand_ver, cand_tag]
		if not existing_names.has(cand_name):
			prod_name = cand_name
			break
	if prod_name.is_empty():
		prod_name = "%s%s %d.0 #%d" % [prefix, clean_cat, ver_num, state.next_rival_prod_id]
	var rv_style: String = String(rv.get("style", "稳健型"))
	var era_bonus: int = mini(22, state.turn_index / 24)
	var rep_bonus: int = int(rv.get("reputation", 25)) / 5
	var style_q_bonus: int = 4 if rv_style == "研发型" else (1 if rv_style == "稳健型" else (-1 if rv_style == "价格战型" else 0))
	var diff_q_off: int = int(TurnEngine.difficulty_profile(state.npc_difficulty).get("rival_quality_offset", 0))
	var quality: int = clampi((53 if is_initial else 58) + era_bonus + rep_bonus + style_q_bonus + diff_q_off + rng.randi_range(-5, 10), 48, 96)
	if investment > 0:
		quality = mini(96, quality + 4)
	var base_p: int = int(cat.get("base_unit_price", 800))
	var cpi_rv: float = EstateSim.era_product_price_mult(state.year, int(cat.get("unlock_month", 0)), String(cat.get("kind", "software")))
	var p_lo: float = 0.78 if rv_style == "价格战型" else (0.84 if rv_style == "扩张型" else (0.94 if rv_style == "研发型" else 0.88))
	var p_hi: float = 0.96 if rv_style == "价格战型" else (1.08 if rv_style == "扩张型" else (1.26 if rv_style == "研发型" else 1.18))
	var reference := float(base_p) * cpi_rv
	var price := _launch_price(state, rv, int(cat.get("id", 0)), quality, reference, reference * rng.randf_range(p_lo, p_hi))
	var prod: Dictionary = {
		"id": state.next_rival_prod_id,
		"rival_id": int(rv.get("id", 0)),
		"rival_name": rv_name,
		"name": prod_name,
		"category_id": int(cat.get("id", 0)),
		"quality": quality,
		"price": price,
		"price_ratio": float(price) / maxf(1.0, float(base_p) * cpi_rv),
		"release_turn": state.turn_index,
		"age_months": rng.randi_range(1, 6) if is_initial else 0,
		"monthly_sales": rng.randi_range(35, 78),
		"total_sold": rng.randi_range(80, 260) if is_initial else 0,
	}
	state.next_rival_prod_id += 1
	return prod


static func cheapest_ma_target(state: GameState, data: DataLoader) -> Dictionary:
	# v3.7 成就进度 O(N) helper：先找账面现金最低的 1 家活跃友商再做单次估值，避免每月 O(N²) 全量预览
	if state == null:
		return {}
	var best_rv: Dictionary = {}
	var min_c: int = 9223372036854775807
	for rv in active_rivals(state):
		var rvd: Dictionary = rv as Dictionary
		var c_v: int = int(rvd.get("cash", 0))
		if c_v > 0 and c_v < min_c:
			min_c = c_v
			best_rv = rvd
	if best_rv.is_empty():
		return {}
	var rid: int = int(best_rv.get("id", -1))
	var prev: Dictionary = RivalrySim.ma_buyout_preview(state, data, rid)
	var price: int = int(prev.get("buyout_price", 0))
	if price <= 0:
		return {}
	return {"id": rid, "name": String(best_rv.get("name", "")), "price": price}


const RIVAL_FLAT_K: float = 1.30


# 早期渠道稀缺，能备足货的企业收益更高。连锁和线上市场普及后渠道溢价消退。
static func _channel_scale(year: int) -> float:
	if year < 1994:
		return lerpf(4.4, 3.2, clampf((year - 1988) / 6.0, 0.0, 1.0))
	if year < 2001:
		return lerpf(3.2, 1.80, (year - 1994) / 7.0)
	if year < 2008:
		return lerpf(1.80, 1.08, (year - 2001) / 7.0)
	return lerpf(1.08, 0.76, clampf((year - 2008) / 6.0, 0.0, 1.0))


static func _funded_reach(scale: float, cash: int, ops: float) -> float:
	if scale <= 1.0:
		return scale
	return lerpf(1.0, scale, clampf(float(cash) / (350000.0 * ops), 0.0, 1.0))


# 友商成长空间按行业体量和开局年限逐步放开。
static func _damp_base(state: GameState) -> float:
	var elapsed := state.turn_index - (state.start_year - 1984) * 12
	var maturity := clampf(float(elapsed) / 48.0, 0.0, 1.0)
	return lerpf(4500000.0, 18000000.0, maturity) * EstateSim.era_economy_mult(state.year) * 0.19
