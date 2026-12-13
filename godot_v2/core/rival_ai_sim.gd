class_name RivalAiSim
extends RefCounted

# 30 家中关村 AI 竞争对手自主演化（研发新品 + 动态争地 + 共享品类市占竞争）+ 《中关村商报》月刊编排

# 按真实历史年代分池的产品版本后缀（杜绝 1980s-2010s 提前出现“智算版/AI Pro”等穿越词汇）
const EDITION_TAGS_80S_90S: Array = ["标准版", "加强版", "专业版", "汉化版", "普及版", "豪华版"]
const EDITION_TAGS_00S: Array = ["标准版", "专业版", "企业版", "旗舰版", "网络版", "黄金版"]
const EDITION_TAGS_10S: Array = ["专业版", "旗舰版", "企业版", "云端版", "移动版", "生态版"]
const EDITION_TAGS_20S: Array = ["专业版", "旗舰版", "企业版", "云端版", "智算版", "AI Pro"]

# 并购预览风险提示的红色阈值（文档 NUMERIC-OPTIMIZATION-B §3 方案 B3：占净资产超过 40% 转红）
const MA_RISK_WARN_PCT: float = 40.0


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

	# 1. 1984 开局 3 家初代领军友商入驻早期写字楼（为玩家保留起步楼 id=1、首座卖场 id=0 与首座工厂 id=2）
	var candidate_lms: Array = []
	for lm in data.landmarks:
		var lid: int = int(lm.get("id", -1))
		if lid not in [0, 1, 2] and not EstateSim.is_vacant_plot(lm) and EstateSim.is_landmark_open(lm, state.year):
			candidate_lms.append(lm)
	for i in range(mini(3, mini(active_rvs.size(), candidate_lms.size()))):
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
			}

	# 2. 开局 4 款 1984 在售竞品构成初代中关村创业格局（随年代再逐步扩张）
	var avail_cats: Array = OperationsSim.rd_open_categories(state, data)
	for i in range(mini(4, active_rvs.size())):
		var rv2: Dictionary = active_rvs[i]
		var cat: Dictionary = _pick_rival_category(rv2, avail_cats, rng, state.turn_index)
		if not cat.is_empty():
			var prod: Dictionary = _create_rival_product(state, rv2, cat, rng, true)
			state.rival_products.append(prod)

	# 3. 发行创刊号《中关村商报 · 第 1 期 · 1984年01月》
	var init_events: Array = [
		{
			"type": "rival_news",
			"title": "电子一条街创刊号",
			"text": "1984 年初春，%s 正式在中关村挂牌启航，与首批 %d 家科技创业企业同台角逐中国信息技术大潮。" % [state.company_name, active_rvs.size()],
		}
	]
	publish_monthly_newspaper(state, data, {"revenue": 0, "units": 0}, init_events)


static func company_rankings(state: GameState, data: DataLoader) -> Dictionary:
	var list: Array = []
	var player_nw: int = state.net_worth(data)
	list.append({
		"name": state.company_name,
		"value": player_nw,
		"reputation": state.reputation,
		"is_player": true,
		"style": "玩家企业",
		"ipo": state.ipo_completed,
	})
	var ops_rk: float = EstateSim.era_ops_mult(state.year)
	var ipo_bar_rk: int = int(round(8000000.0 * maxf(1.0, ops_rk * 0.5)))
	for rv in active_rivals(state):
		var rv_val: int = int(rv.get("cash", 200000)) + int(round(float(int(rv.get("reputation", 25))) * 3000.0 * ops_rk))
		list.append({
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
				gap_to_next = maxi(0, int(list[i - 1]["value"]) - player_nw)
			break
	return {
		"list": list,
		"total": list.size(),
		"player_rank": player_rank,
		"gap_to_next": gap_to_next,
		"leader_name": String(list[0]["name"]) if not list.is_empty() else state.company_name,
	}


static func get_rival_site(state: GameState, landmark_id: int) -> Dictionary:
	return state.rival_sites.get(str(landmark_id), {})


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
	# 早期保留 1.12 创业护航；2000 年后随市场成熟收窄至 1.09 -> 1.06，增强后期友商新品真实竞争压力
	var player_edge: float = 1.12 if state.year < 2000 else (1.09 if state.year < 2010 else 1.06)
	var player_power: float = (float(maxi(35, player_quality)) / sqrt(p_price_f / 600.0)) * player_edge
	var total_power: float = player_power + rival_power_sum
	var share_pct: int = clampi(int(round((player_power / maxf(1.0, total_power)) * 100.0)), 8, 96)

	# 温和平衡的竞争系数（0.82 ~ 1.22）：奖励高分自研与合理定价，绝不破坏新玩家开局存活率
	var comp_factor: float = 1.0
	if count == 0:
		comp_factor = 1.12
	else:
		var avg_rival: float = rival_power_sum / float(count)
		var rel: float = player_power / maxf(1.0, avg_rival)
		comp_factor = clampf(0.84 + (rel - 0.72) * 0.34, 0.82, 1.22)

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
	}


static func step_monthly_rivals(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	var active_rvs: Array = active_rivals(state)
	if active_rvs.is_empty():
		return

	var avail_cats: Array = OperationsSim.rd_open_categories(state, data)
	var rival_by_id: Dictionary = {}
	for rv in active_rvs:
		rival_by_id[int(rv["id"])] = rv

	# 1. 结算所有在售 AI 竞品的月度出货、营收与生命周期淘汰（自动剔除已被并购友商的产品）
	# 玩家在某品类拥有现货「品类领跑」自研王牌时，真实压制同品类友商销量 -24%
	var player_leader_cats: Dictionary = {}
	for op_ld in state.own_products:
		if int(op_ld.get("stock", 0)) <= 0 or bool(op_ld.get("obsolete", false)):
			continue
		var ci_ld: Dictionary = OperationsSim.own_product_competitiveness(state, data, op_ld)
		if String(ci_ld.get("tier", "")) == "leader":
			player_leader_cats[int(op_ld.get("category_id", -1))] = true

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
		var m_sales: int = maxi(5, int(round(base_u * age_decay * player_press * hc_rival_press * rng.randf_range(0.82, 1.24))))
		rp["monthly_sales"] = m_sales
		rp["total_sold"] = int(rp.get("total_sold", 0)) + m_sales
		var rv_owner: Dictionary = rival_by_id.get(int(rp.get("rival_id", -1)), {})
		if not rv_owner.is_empty():
			var era_s_mult: float = EstateSim.era_market_scale(state.year)
			var margin_rev: int = int(round(float(m_sales * int(rp.get("price", 800))) * 0.42 * era_s_mult))
			rv_owner["cash"] = mini(3000000000, int(rv_owner.get("cash", 200000)) + margin_rev)
		if age <= 36:
			kept_prods.append(rp)
	state.rival_products = kept_prods

	# 2. 已成立活跃公司随年代复利成长（随年代经济规模扩容，后期头部巨头可达 10–25 亿级，与玩家实业同步博弈）
	var era_m: float = EstateSim.era_economy_mult(state.year)
	# 阻尼基准 damp_base：数值优化 B 文档 §3 方案 B1 / §4 数值表的唯一变量；
	# 口径统一由 _damp_base() 提供，仿真与界面提示共用同一实现，避免两份公式漂移。
	var damp_base: float = _damp_base(state, data)
	for rv in active_rvs:
		var cur_c: int = int(rv.get("cash", 200000))
		var style: String = String(rv.get("style", "稳健型"))
		var growth_rate: float = 0.0112 if style == "扩张型" else (0.0098 if style == "研发型" else (0.0072 if style == "价格战型" else 0.0085))
		var size_damp: float = 1.0 / (1.0 + float(cur_c) / damp_base)
		var eff_rate: float = growth_rate * size_damp * (1.12 if state.hardcore_mode else 1.0)
		var compound_gain: int = int(round(float(cur_c) * rng.randf_range(-0.0025, eff_rate * 2.0)))
		var flat_delta: int = int(round(float(rng.randi_range(-6000, 34000)) * era_m))
		var delta: int = compound_gain + flat_delta
		rv["cash"] = clampi(cur_c + delta, 80000, 3000000000)
		if delta > int(round(20000.0 * era_m)):
			rv["reputation"] = mini(99, int(rv.get("reputation", 25)) + 1)

	# 3. 自主新品研发与发布（前期克制 6–10 款防泛滥，2000 年后赛道扩容同步提至 9–12 款减少空赛道）
	var target_min: int = mini(9 if state.year >= 2000 else 7, 4 + active_rvs.size() / (8 if state.year >= 2000 else 10))
	var target_max: int = mini(12 if state.year >= 2000 else 10, 6 + active_rvs.size() / (6 if state.year >= 2000 else 8))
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
	if state.rival_products.size() < target_min:
		if turns_since_launch >= 5 or (turns_since_launch >= 4 and rng.randf() < 0.45):
			launches_this_month = 1
	elif state.rival_products.size() < target_max:
		if turns_since_launch >= 8 and rng.randf() < 0.60:
			launches_this_month = 1
		elif turns_since_launch >= 6 and rng.randf() < 0.35:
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
			var cat: Dictionary = _pick_rival_category(rv_pick, avail_cats, rng, state.turn_index, cat_prod_cnt)
			if not cat.is_empty():
				var new_p: Dictionary = _create_rival_product(state, rv_pick, cat, rng, false)
				state.rival_products.append(new_p)
				events.append({
					"type": "rival_launch",
					"room": "mgmt",
					"title": "劲敌新品发布",
					"rival_name": String(new_p["rival_name"]),
					"product_name": String(new_p["name"]),
					"category_name": String(cat.get("name", "科技")).split("/")[0],
					"text": "%s 推出【%s】新品《%s》（评分 %d · 定价 ¥%d），可在【卖场→友商新品】洽谈代理或版权收购。" % [
						String(new_p["rival_name"]),
						String(cat.get("name", "科技")),
						String(new_p["name"]),
						int(new_p["quality"]),
						int(new_p["price"]),
					],
				})

	# 4. 动态地标争夺（仅抢驻已竣工的空地标，且始终为玩家保留至少 3 座全空写字楼）
	if state.turn_index > 0 and state.turn_index % 8 == 0 and not data.landmarks.is_empty():
		var player_owned_lms: Dictionary = {}
		for ps in state.owned_sites:
			if String(ps.get("mode", "")) == "owned":
				player_owned_lms[int(ps.get("landmark_id", -1))] = true
		var free_lms: Array = []
		for lm in data.landmarks:
			var lid: int = int(lm["id"])
			if not EstateSim.is_vacant_plot(lm) and EstateSim.is_landmark_open(lm, state.year) and not player_owned_lms.has(lid) and not state.rival_sites.has(str(lid)) and EstateSim.get_site_by_landmark(state, lid).is_empty():
				free_lms.append(lm)
		if free_lms.size() >= 4:
			var rich_rv: Dictionary = active_rvs[rng.randi_range(0, active_rvs.size() - 1)]
			for _t in range(4):
				var cand_rv: Dictionary = active_rvs[rng.randi_range(0, active_rvs.size() - 1)]
				if int(cand_rv.get("cash", 0)) > int(rich_rv.get("cash", 0)):
					rich_rv = cand_rv
			var target_lm: Dictionary = free_lms[rng.randi_range(0, free_lms.size() - 1)]
			var tlid: int = int(target_lm["id"])
			state.rival_sites[str(tlid)] = {
				"rival_id": int(rich_rv["id"]),
				"rival_name": String(rich_rv["name"]),
				"landmark_id": tlid,
				"landmark_name": String(target_lm["name"]),
				"since_date": state.date_string(),
				"level": 1,
			}
			events.append({
				"type": "rival_site",
				"room": "mgmt",
				"title": "友商抢滩地标",
				"rival_name": String(rich_rv["name"]),
				"landmark_name": String(target_lm["name"]),
				"text": "%s 宣布重金入驻【%s】，在中关村黄金地段布下新据点！" % [String(rich_rv["name"]), String(target_lm["name"])],
			})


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
		elif et in ["rival_launch", "rival_site", "rival_news", "landmark_opened", "rival_founded", "talent_arrived", "rd_breakthrough", "agency_tier_up"]:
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
			headline = "科创板焦点：%s 单月飙涨 +%.1f%% 引爆市场人气" % [String(star["name"]), float(star["change_pct"])]
			lead_story = "本月【%s (%s)】收报 ¥%.2f，领涨中关村科创板块；目前共有 %d 款科技产品在中关村同台竞技。" % [String(star["name"]), String(star["code"]), float(star["price"]), state.rival_products.size()]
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
				"科创板与监管部门强化商业秘密与数据安全审查，规范化研发文档将成为维权胜诉关键凭证。",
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
	if not modern_pool.is_empty() and rng.randf() < 0.55:
		return modern_pool[rng.randi_range(0, modern_pool.size() - 1)]
	return pool[rng.randi_range(0, pool.size() - 1)]


static func _create_rival_product(
	state: GameState,
	rv: Dictionary,
	cat: Dictionary,
	rng: RandomNumberGenerator,
	is_initial: bool
) -> Dictionary:
	var rv_name: String = String(rv.get("name", "友商科技"))
	var prefix: String = rv_name.left(2)
	var cat_name: String = String(cat.get("name", "科技系统"))
	var clean_cat: String = cat_name.split("/")[0].strip_edges().left(4)
	var ver_num: int = 1 + (state.turn_index / 48) + rng.randi_range(0, 1)
	var tag_pool: Array = EDITION_TAGS_80S_90S if state.year < 2000 else (EDITION_TAGS_00S if state.year < 2010 else (EDITION_TAGS_10S if state.year < 2018 else EDITION_TAGS_20S))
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
	var era_bonus: int = mini(18, state.turn_index / 28)
	var rep_bonus: int = int(rv.get("reputation", 25)) / 5
	var quality: int = clampi((52 if is_initial else 56) + era_bonus + rep_bonus + rng.randi_range(-6, 10), 46, 94)
	var base_p: int = int(cat.get("base_unit_price", 800))
	var cpi_rv: float = EstateSim.era_product_price_mult(state.year, int(cat.get("unlock_month", 0)), String(cat.get("kind", "software")))
	var price: int = maxi(260, int(round(float(base_p) * cpi_rv * rng.randf_range(0.88, 1.24) / 10.0)) * 10)
	var prod: Dictionary = {
		"id": state.next_rival_prod_id,
		"rival_id": int(rv.get("id", 0)),
		"rival_name": rv_name,
		"name": prod_name,
		"category_id": int(cat.get("id", 0)),
		"quality": quality,
		"price": price,
		"release_turn": state.turn_index,
		"age_months": rng.randi_range(1, 6) if is_initial else 0,
		"monthly_sales": rng.randi_range(35, 78),
		"total_sold": rng.randi_range(80, 260) if is_initial else 0,
	}
	state.next_rival_prod_id += 1
	return prod


# 友商复利阻尼基准（数值优化 B 文档 §3 方案 B1 / §4 数值表：本方案唯一变量 damp_base）
# 玩家领先时基准随净资产上调（size_damp 更接近 1，竞争压迫感保持）；
# 玩家落后时基准下调，放缓头部复利。0.70 系数经 2 主角 × 6 种子回归：
# basic 终局 lead 中位数约 1.03×、均值约 0.98×，保留落后种子的追赶空间。
# 年代上下限：400 万 × era_economy_mult ≤ damp_base ≤ 1400 万 × era_economy_mult。
static func _damp_base(state: GameState, data: DataLoader) -> float:
	var era_m: float = EstateSim.era_economy_mult(state.year)
	var era_cap: float = 14000000.0 * era_m
	var era_floor: float = 4000000.0 * era_m
	var player_nw: float = float(maxi(1, state.net_worth(data)))
	return minf(era_cap, maxf(era_floor, player_nw * 0.70))


# 后期竞争压力提示（数值优化 B 文档 §2 归因一 / §3 方案 B1 / §6 验收门）
# 只读算术：把「玩家 vs 榜首友商」的三种口径与当前阻尼基准一次算好交给界面，
# 不参与月结结算，不改变友商既有行为。
# 三种口径（文档 §2 归因一）：
#   榜单口径   玩家 = 净资产（现金 - 负债 + 股票 + 地产 + 库存）；友商 = 现金 + 声望 × 3000 × era_ops_mult
#   同口径对比 玩家改用「现金 + 声望项」，剔除地产/股票带来的口径不对称
#   现金口径   玩家净资产 ÷ 榜首友商现金
static func late_game_pressure_hint(state: GameState, data: DataLoader) -> Dictionary:
	var ops: float = EstateSim.era_ops_mult(state.year)
	var era_m: float = EstateSim.era_economy_mult(state.year)
	var nw: int = state.net_worth(data)
	var player_rep_term: int = int(round(float(state.reputation) * 3000.0 * ops))
	var top_name: String = "—"
	var top_value: int = 0
	var top_cash: int = 0
	var top_rep: int = 0
	var max_cash: int = 0
	for rv in active_rivals(state):
		var rv_cash: int = int(rv.get("cash", 200000))
		var rv_rep: int = int(rv.get("reputation", 25))
		var rv_value: int = rv_cash + int(round(float(rv_rep) * 3000.0 * ops))
		max_cash = maxi(max_cash, rv_cash)
		if rv_value > top_value:
			top_value = rv_value
			top_cash = rv_cash
			top_rep = rv_rep
			top_name = String(rv.get("name", "友商"))
	var lead_nw: float = float(nw) / float(maxi(1, top_value))
	var lead_cash: float = float(nw) / float(maxi(1, top_cash))
	var player_same_basis: int = state.cash + player_rep_term
	var lead_same_basis: float = float(player_same_basis) / float(maxi(1, top_value))
	# 文档 §6 验收带：2026 lead 目标 0.95×–1.35×，低于 0.90× 判为落后警戒
	var band: String = "达标"
	if lead_nw < 0.90:
		band = "严重落后"
	elif lead_nw < 0.95:
		band = "落后"
	elif lead_nw > 1.35:
		band = "大幅领先"
	var rk: Dictionary = company_rankings(state, data)
	return {
		"year": state.year,
		"date": state.date_string(),
		"player_net_worth": nw,
		"player_cash": state.cash,
		"player_debt": state.debt,
		"player_reputation": state.reputation,
		"player_rank": int(rk.get("player_rank", 0)),
		"rival_total": int(rk.get("total", 0)),
		"top_rival_name": top_name,
		"top_rival_cash": top_cash,
		"top_rival_reputation": top_rep,
		"top_rival_value": top_value,
		"max_rival_cash": max_cash,
		"lead_nw": lead_nw,
		"lead_cash": lead_cash,
		"lead_same_basis": lead_same_basis,
		"player_same_basis": player_same_basis,
		"gap_to_leader": maxi(0, top_value - nw),
		"damp_base": _damp_base(state, data),
		"era_cap": 14000000.0 * era_m,
		"era_floor": 4000000.0 * era_m,
		"era_economy_mult": era_m,
		"band": band,
		"hint_text": "你的净资产为榜首友商【%s】评估值的 %.2f 倍（文档 §6 目标带 0.95–1.35×）；按友商同口径为 %.2f 倍，仅按现金口径为 %.2f 倍。" % [
			top_name, lead_nw, lead_same_basis, lead_cash,
		],
	}


# 并购现金风险提示（数值优化 B 文档 §3 方案 B3）
# 文档要求在并购预览面板补一条硬提示：「并购后现金将降至 X，占净资产 Y%」，且 Y > 40% 时转红色。
# 本函数只做算术，不改并购定价；preview 即 RivalrySim.ma_buyout_preview() 的返回值。
# 文档未写死 Y 的口径（字面读法＝剩余现金占净资产比；风险读法＝并购支出占净资产比），
# 故两种口径都算好交给界面取用，danger 统一按「并购支出占净资产比」判定（支出越大越危险）。
static func ma_cash_risk_hint(
	state: GameState,
	data: DataLoader,
	preview: Dictionary,
	use_financing: bool = false
) -> Dictionary:
	var nw: int = maxi(1, state.net_worth(data))
	var price: int = maxi(0, int(preview.get("buyout_price", 0)))
	var fin_cash: int = maxi(0, int(preview.get("finance_cash", 0)))
	var fin_loan: int = maxi(0, int(preview.get("finance_loan", 0)))
	var all_cash: Dictionary = _ma_cash_scenario(state, nw, price, 0)
	var financed: Dictionary = _ma_cash_scenario(state, nw, fin_cash, fin_loan)
	var current: Dictionary = financed if (use_financing and fin_cash > 0) else all_cash
	return {
		"ok": bool(preview.get("ok", false)),
		"buyout_price": price,
		"net_worth": nw,
		"cash_before": state.cash,
		"warn_threshold_pct": MA_RISK_WARN_PCT,
		"all_cash": all_cash,
		"financed": financed,
		"pay_cash": int(current.get("pay_cash", 0)),
		"cash_after": int(current.get("cash_after", 0)),
		"cost_ratio_pct": float(current.get("cost_ratio_pct", 0.0)),
		"cash_ratio_pct": float(current.get("cash_ratio_pct", 0.0)),
		"danger": bool(current.get("danger", false)),
		"text": String(current.get("text", "")),
	}


# 单个并购付款方案的现金与净资产测算（全现金 / 60% 现金 + 40% 并购贷）
static func _ma_cash_scenario(state: GameState, nw: int, pay_cash: int, add_loan: int) -> Dictionary:
	var cash_after: int = state.cash - pay_cash
	var nw_after: int = nw - pay_cash + add_loan
	var cost_ratio: float = float(pay_cash) / float(nw) * 100.0
	var cash_ratio: float = float(maxi(0, cash_after)) / float(nw) * 100.0
	return {
		"pay_cash": pay_cash,
		"add_loan": add_loan,
		"cash_after": cash_after,
		"net_worth_after": nw_after,
		"cost_ratio_pct": cost_ratio,
		"cash_ratio_pct": cash_ratio,
		"danger": cost_ratio > MA_RISK_WARN_PCT,
		"text": "并购后现金将降至 %s（本次并购支出占净资产 %.1f%%，超过 %.0f%% 需警惕现金流断裂）。" % [
			ThemeFactory.fmt_compact_money(maxi(0, cash_after)), cost_ratio, MA_RISK_WARN_PCT,
		],
	}
