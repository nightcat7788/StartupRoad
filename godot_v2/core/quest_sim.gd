class_name QuestSim
extends RefCounted

# v2.8 分年代阶段目标链（A 方案）：
# 每个时代包含「双路径主线（完成任一即达标，兼顾自研流与代理/资本流）」+「3 项支线目标」。
# 奖励以行业声望、阶段称号与展销会免单权益为主，适度现金为辅，不破坏终局 104 分制评级分布。


static func active_era_def(state: GameState, data: DataLoader) -> Dictionary:
	if state == null or data == null or data.era_quests.is_empty():
		return {}
	for raw_q in data.era_quests:
		var q: Dictionary = raw_q as Dictionary
		var sy: int = int(q.get("start_year", 1984))
		var ey: int = int(q.get("end_year", 2026))
		if state.year >= sy and state.year <= ey:
			return q
	return data.era_quests[data.era_quests.size() - 1] as Dictionary


static func _player_net_worth_rank(state: GameState, data: DataLoader) -> int:
	# 与城市榜单 / 峰会评奖 / 名人堂共用同一口径（RivalAiSim.company_rankings：
	# 玩家 = 净资产，友商 = 现金 + 声望 × 3000 × era_ops_mult）。
	# 原实现只比较友商现金、丢掉声望项（2026 年 era_ops_mult = 16.0，声望 70 的友商凭空多出约 336 万），
	# 导致任务排名被系统性放宽，且任务面板显示的名次与榜单互相矛盾。
	return int(RivalAiSim.company_rankings(state, data).get("player_rank", 1))


static func _era_carryover_ready(state: GameState, era_start_year: int) -> bool:
	if state == null or state.year < era_start_year:
		return false
	if state.start_year >= era_start_year or state.year >= era_start_year + 2:
		return true
	for op in state.own_products:
		var od: Dictionary = op as Dictionary
		if not bool(od.get("acquired_from_rival", false)) and int(od.get("launch_year", 0)) >= era_start_year:
			return true
	return false


static func _eval_condition(state: GameState, data: DataLoader, cond: Dictionary, era_start_year: int = 1984, era_end_year: int = 2026) -> Dictionary:
	var kind: String = String(cond.get("kind", ""))
	match kind:
		"own_score_and_cash":
			var tgt_sc: int = int(cond.get("target_score", 75))
			var min_c: int = int(cond.get("min_cash", 50000))
			var best_sc: int = 0
			for op in state.own_products:
				var op_d: Dictionary = op as Dictionary
				if bool(op_d.get("acquired_from_rival", false)):
					continue
				best_sc = maxi(best_sc, int(op_d.get("weighted_score", 0)))
			var ok_sc: bool = best_sc >= tgt_sc and state.cash >= min_c
			var prog_s: String = "最高%d/%d分" % [best_sc, tgt_sc]
			var ratio_s: float = clampf(float(best_sc) / float(maxi(1, tgt_sc)), 0.0, 1.0)
			if best_sc >= tgt_sc and state.cash < min_c:
				prog_s = "最高%d/%d分 · 现金需≥%s" % [best_sc, tgt_sc, ThemeFactory.fmt_compact_money(min_c)]
				ratio_s = 0.95
			return {
				"done": ok_sc,
				"progress_text": prog_s,
				"ratio": ratio_s,
			}
		"total_revenue":
			var tgt_rev: int = maxi(1, int(cond.get("target", 1500000)))
			return {
				"done": state.total_revenue >= tgt_rev,
				"progress_text": "%s / %s" % [ThemeFactory.fmt_compact_money(state.total_revenue), ThemeFactory.fmt_compact_money(tgt_rev)],
				"ratio": clampf(float(state.total_revenue) / float(tgt_rev), 0.0, 1.0),
			}
		"staff_count":
			var tgt_st: int = maxi(1, int(cond.get("target", 5)))
			var cur_st: int = state.staff.size()
			return {
				"done": cur_st >= tgt_st,
				"progress_text": "%d / %d人" % [cur_st, tgt_st],
				"ratio": clampf(float(cur_st) / float(tgt_st), 0.0, 1.0),
			}
		"facility_or_sites":
			var fac_sum: int = int(state.office_facilities.get("lab", 0)) + int(state.office_facilities.get("sales", 0)) + int(state.office_facilities.get("mgmt", 0))
			var site_up: int = 0
			var active_sites: int = 0
			for s in state.owned_sites:
				var sd: Dictionary = s as Dictionary
				if not EstateSim.is_site_inactive(String(sd.get("mode", ""))):
					active_sites += 1
					if int(sd.get("level", 1)) > 1:
						site_up += 1
			var ok_fs: bool = fac_sum >= 1 or site_up >= 1 or active_sites >= 2
			return {
				"done": ok_fs,
				"progress_text": "已达标" if ok_fs else "设施%d级·网点%d处" % [fac_sum, active_sites],
				"ratio": 1.0 if ok_fs else 0.4,
			}
		"agency_tier2_or_own":
			var best_tier: int = 0
			for ag in state.agencies:
				best_tier = maxi(best_tier, int(MarketSim.agency_tier_info(ag as Dictionary).get("tier", 1)))
			var ok_ag: bool = best_tier >= 2 or state.self_developed_product_count() >= 1
			return {
				"done": ok_ag,
				"progress_text": "已达标" if ok_ag else "最高代理Lv.%d" % maxi(1, best_tier),
				"ratio": 1.0 if ok_ag else (0.5 if not state.agencies.is_empty() else 0.0),
			}
		"ipo_completed":
			return {
				"done": state.ipo_completed,
				"progress_text": "已上市 ✓" if state.ipo_completed else "筹备中",
				"ratio": 1.0 if state.ipo_completed else clampf(float(state.reputation) / 60.0 * 0.7, 0.0, 0.85),
			}
		"net_worth_rank":
			var tgt_rk: int = maxi(1, int(cond.get("target_rank", 10)))
			var rk: int = _player_net_worth_rank(state, data)
			# 相对排名目标必须等到玩家进入该年代且在新年代持续经营满 2 年或推出本时代自研新品，避免跨时代首月靠旧积累秒通
			var era_reached: bool = state.year >= era_start_year
			var active_ok: bool = _era_carryover_ready(state, era_start_year)
			var raw_rk_ok: bool = era_reached and rk <= tgt_rk
			var rk_txt: String = ("全村第 %d 名 (目标≤%d)" % [rk, tgt_rk]) if era_reached else ("%d 年开启·目标≤%d 名" % [era_start_year, tgt_rk])
			if raw_rk_ok and not active_ok:
				rk_txt += " · 需发本时代新品或经营满2年"
			return {
				"done": raw_rk_ok and active_ok,
				"progress_text": rk_txt,
				"ratio": ((1.0 if active_ok else 0.90) if rk <= tgt_rk else clampf(float(tgt_rk) / float(maxi(1, rk)), 0.1, 0.95)) if era_reached else 0.0,
			}
		"owned_property_count":
			var tgt_op: int = maxi(1, int(cond.get("target", 1)))
			var cnt_op: int = 0
			for s in state.owned_sites:
				var m: String = String((s as Dictionary).get("mode", ""))
				if m == "owned" or m == "constructing":
					cnt_op += 1
			return {
				"done": cnt_op >= tgt_op,
				"progress_text": "%d / %d座" % [cnt_op, tgt_op],
				"ratio": clampf(float(cnt_op) / float(tgt_op), 0.0, 1.0),
			}
		"distributor_or_agencies":
			var ok_da: bool = not state.distributors.is_empty() or state.agencies.size() >= 3
			return {
				"done": ok_da,
				"progress_text": "分销%d家·代理%d款" % [state.distributors.size(), state.agencies.size()],
				"ratio": 1.0 if ok_da else clampf(float(state.agencies.size()) / 3.0, 0.0, 0.9),
			}
		"own2_or_exclusive1":
			var has_excl: bool = false
			for ag in state.agencies:
				if bool((ag as Dictionary).get("exclusive", false)):
					has_excl = true
					break
			var own_n: int = state.self_developed_product_count()
			var ok_oe: bool = own_n >= 2 or has_excl
			return {
				"done": ok_oe,
				"progress_text": "独家已签" if has_excl else ("自研 %d/2款" % own_n),
				"ratio": 1.0 if ok_oe else clampf(float(own_n) / 2.0, 0.0, 0.9),
			}
		"premium_own_count":
			var tgt_pm: int = maxi(1, int(cond.get("target", 2)))
			var cur_pm: int = state.total_premium_products
			var active_pm: bool = _era_carryover_ready(state, era_start_year)
			var raw_pm_ok: bool = cur_pm >= tgt_pm
			var pm_txt: String = "%d / %d款精品" % [cur_pm, tgt_pm]
			if raw_pm_ok and not active_pm and state.year >= era_start_year:
				pm_txt += " · 需发本时代新品或经营满2年"
			return {
				"done": raw_pm_ok and active_pm,
				"progress_text": pm_txt,
				"ratio": (1.0 if active_pm else 0.90) if raw_pm_ok else clampf(float(cur_pm) / float(tgt_pm), 0.0, 0.95),
			}
		"ma_or_net_worth":
			var t_ma: int = maxi(1, int(cond.get("target_ma", 1)))
			var t_nw: int = maxi(1, int(cond.get("target_nw", 30000000)))
			if era_start_year == 2001 and state.start_year >= 2010:
				t_nw = mini(t_nw, 15000000)
			elif era_start_year == 2001 and state.start_year >= 2000:
				t_nw = mini(t_nw, 24000000)
			var cur_nw: int = state.net_worth(data)
			var active_mn: bool = _era_carryover_ready(state, era_start_year)
			var ok_mn: bool = state.ma_deals_done >= t_ma or cur_nw >= t_nw
			var mn_txt: String = "并购%d家 · 净资%s/%s" % [state.ma_deals_done, ThemeFactory.fmt_compact_money(cur_nw), ThemeFactory.fmt_compact_money(t_nw)]
			if ok_mn and not active_mn and state.year >= era_start_year:
				mn_txt += " · 需发本时代新品或经营满2年"
			return {
				"done": ok_mn and active_mn,
				"progress_text": mn_txt,
				"ratio": (1.0 if active_mn else 0.90) if ok_mn else clampf(float(cur_nw) / float(t_nw), 0.0, 0.95),
			}
		"stores2_or_sales3":
			var st_n: int = EstateSim.sites_by_role(state, "store").size()
			var sl_lv: int = int(state.office_facilities.get("sales", 0))
			var ok_ss: bool = st_n >= 2 or sl_lv >= 3
			return {
				"done": ok_ss,
				"progress_text": "卖场%d座 · 展厅Lv.%d" % [st_n, sl_lv],
				"ratio": 1.0 if ok_ss else maxf(float(st_n) / 2.0, float(sl_lv) / 3.0),
			}
		"stock_or_oem":
			var ts: int = maxi(1, int(cond.get("target_stock", 1000000)))
			var to: int = maxi(1, int(cond.get("target_oem", 300000)))
			if era_start_year == 2001 and state.start_year >= 2010:
				ts = mini(ts, 400000)
				to = mini(to, 120000)
			var ok_so: bool = state.stock_realized_profit >= ts or state.total_oem_profit >= to
			return {
				"done": ok_so,
				"progress_text": "股利%s · 代工%s" % [ThemeFactory.fmt_compact_money(maxi(0, state.stock_realized_profit)), ThemeFactory.fmt_compact_money(state.total_oem_profit)],
				"ratio": 1.0 if ok_so else clampf(maxf(float(maxi(0, state.stock_realized_profit)) / float(ts), float(state.total_oem_profit) / float(to)), 0.0, 0.95),
			}
		"tech_platform_count":
			var tgt_tp: int = maxi(1, int(cond.get("target", 1)))
			var cur_tp: int = state.rd_tech_platforms.size()
			return {
				"done": cur_tp >= tgt_tp,
				"progress_text": "%d / %d项平台" % [cur_tp, tgt_tp],
				"ratio": clampf(float(cur_tp) / float(tgt_tp), 0.0, 1.0),
			}
		"nw_and_premium":
			var t_nw2: int = maxi(1, int(cond.get("target_nw", 150000000)))
			var t_pm2: int = maxi(1, int(cond.get("target_premium", 3)))
			var nw2: int = state.net_worth(data)
			var pm2: int = state.total_premium_products
			var active_np: bool = _era_carryover_ready(state, era_start_year)
			var ok_np: bool = nw2 >= t_nw2 and pm2 >= t_pm2
			var np_txt: String = "%s · 精品%d/%d" % [ThemeFactory.fmt_compact_money(nw2), pm2, t_pm2]
			if ok_np and not active_np and state.year >= era_start_year:
				np_txt += " · 需发本时代新品或经营满2年"
			return {
				"done": ok_np and active_np,
				"progress_text": np_txt,
				"ratio": (1.0 if active_np else 0.90) if ok_np else clampf(0.5 * minf(1.0, float(nw2) / float(t_nw2)) + 0.5 * minf(1.0, float(pm2) / float(t_pm2)), 0.0, 0.98),
			}
		"facility_total_level":
			var tgt_fl: int = maxi(1, int(cond.get("target", 8)))
			var cur_fl: int = int(state.office_facilities.get("lab", 0)) + int(state.office_facilities.get("sales", 0)) + int(state.office_facilities.get("mgmt", 0))
			return {
				"done": cur_fl >= tgt_fl,
				"progress_text": "%d / %d级" % [cur_fl, tgt_fl],
				"ratio": clampf(float(cur_fl) / float(tgt_fl), 0.0, 1.0),
			}
		"annual_awards_count":
			var tgt_aw: int = maxi(1, int(cond.get("target", 1)))
			var cur_aw: int = state.annual_awards.size()
			return {
				"done": cur_aw >= tgt_aw,
				"progress_text": "%d / %d座奖杯" % [cur_aw, tgt_aw],
				"ratio": clampf(float(cur_aw) / float(tgt_aw), 0.0, 1.0),
			}
	return {"done": false, "progress_text": "进行中", "ratio": 0.0}


static func _scaled_quest_label(state: GameState, era_sy: int, raw_label: String, kind: String) -> String:
	if state == null or era_sy != 2001:
		return raw_label
	if kind == "ma_or_net_worth":
		if state.start_year >= 2010:
			return raw_label.replace("¥3,000万", "¥1,500万")
		if state.start_year >= 2000:
			return raw_label.replace("¥3,000万", "¥2,400万")
	elif kind == "stock_or_oem" and state.start_year >= 2010:
		return raw_label.replace("¥100万", "¥40万").replace("¥30万", "¥12万")
	return raw_label


static func evaluate_era_status(state: GameState, data: DataLoader, era_def: Dictionary) -> Dictionary:
	var eid: String = String(era_def.get("id", ""))
	var saved: Dictionary = state.era_quest_progress.get(eid, {}) as Dictionary
	var already_done: bool = state.completed_era_quests.has(eid) or bool(saved.get("main_done", false))
	var claimed: bool = bool(saved.get("claimed", false))

	var paths_out: Array = []
	var any_path_done: bool = already_done
	var best_ratio: float = 1.0 if already_done else 0.0
	var era_sy: int = int(era_def.get("start_year", 1984))
	var era_ey: int = int(era_def.get("end_year", 2026))
	for raw_p in era_def.get("main_paths", []):
		var pd: Dictionary = raw_p as Dictionary
		var ev_p: Dictionary = _eval_condition(state, data, pd, era_sy, era_ey)
		var p_done: bool = bool(ev_p["done"])
		if p_done:
			any_path_done = true
		best_ratio = maxf(best_ratio, float(ev_p["ratio"]))
		paths_out.append({
			"id": String(pd.get("id", "")),
			"label": _scaled_quest_label(state, era_sy, String(pd.get("label", "")), String(pd.get("kind", ""))),
			"done": p_done,
			"progress_text": String(ev_p["progress_text"]),
			"ratio": float(ev_p["ratio"]),
		})

	var sides_out: Array = []
	var sides_done_cnt: int = 0
	for raw_s in era_def.get("side_quests", []):
		var sd: Dictionary = raw_s as Dictionary
		var ev_s: Dictionary = _eval_condition(state, data, sd, era_sy, era_ey)
		var s_done: bool = bool(ev_s["done"])
		if s_done:
			sides_done_cnt += 1
		sides_out.append({
			"id": String(sd.get("id", "")),
			"label": _scaled_quest_label(state, era_sy, String(sd.get("label", "")), String(sd.get("kind", ""))),
			"done": s_done,
			"progress_text": String(ev_s["progress_text"]),
			"ratio": float(ev_s["ratio"]),
		})

	# 开局年份 >= 时代截止年时跳过该旧时代（如 2000 剧本跳过 1993-2000 阶段，避免 12 个月被迫完成 IPO 死局）
	var skipped_scen: bool = state.start_year >= era_ey or (not state.endless_mode and era_sy > TurnEngine.scenario_end_year(state))
	var locked_future: bool = state.year < era_sy
	return {
		"id": eid,
		"era_label": String(era_def.get("era_label", "")),
		"title": String(era_def.get("title", "")),
		"start_year": era_sy,
		"end_year": era_ey,
		"badge_title": String(era_def.get("badge_title", "")),
		"reward_rep": int(era_def.get("reward_rep", 4)),
		"reward_cash": int(era_def.get("reward_cash", 0)),
		"reward_free_expo": bool(era_def.get("reward_free_expo", false)),
		"main_done": any_path_done and not skipped_scen,
		"skipped_by_scenario": skipped_scen,
		"claimed": claimed,
		"can_claim": (not skipped_scen) and (not locked_future) and any_path_done and (not claimed),
		"best_ratio": 1.0 if (any_path_done and not skipped_scen) else best_ratio,
		"paths": paths_out,
		"sides": sides_out,
		"sides_done": sides_done_cnt,
		"sides_total": sides_out.size(),
	}


static func step_monthly_quests(state: GameState, data: DataLoader, events: Array = [], closing: bool = false) -> void:
	if state == null or data == null or data.era_quests.is_empty():
		return
	for raw_q in data.era_quests:
		var q: Dictionary = raw_q as Dictionary
		var eid: String = String(q.get("id", ""))
		var sy: int = int(q.get("start_year", 1984))
		# 若开局剧本晚于或刚好落在时代末年（如 2000 剧本跳过 1993-2000 阶段），不追溯且避免 12 月死局
		if state.start_year >= int(q.get("end_year", 2026)):
			continue
		if state.year < sy:
			continue
		var st_q: Dictionary = evaluate_era_status(state, data, q)
		var rec: Dictionary = (state.era_quest_progress.get(eid, {}) as Dictionary).duplicate(true)
		var was_done: bool = bool(rec.get("main_done", false)) or state.completed_era_quests.has(eid)
		var past_era: bool = closing or state.year > int(q.get("end_year", 2026))
		if bool(st_q["main_done"]) and not was_done:
			rec["main_done"] = true
			rec["done_date"] = state.date_string()
			state.completed_era_quests[eid] = state.date_string()
			state.era_quest_progress[eid] = rec
			if not past_era:
				events.append({
					"type": "era_quest_ready",
					"room": "boss",
					"title": "时代主线达成 · %s" % String(q.get("title", "")),
					"text": "已达成【%s】阶段主线目标！可在右上主线浮岛或【总裁驾驶舱 → 时代目标链】领取称号「%s」与阶段奖励。" % [
						String(q.get("era_label", "")), String(q.get("badge_title", ""))
					],
				})
		# 跨过该年代末年时，若已达成但玩家忘记手动点领奖，自动补发防漏领
		if past_era and bool(st_q["main_done"]) and not bool(rec.get("claimed", false)):
			claim_era_reward(state, data, eid)


static func claim_era_reward(state: GameState, data: DataLoader, era_id: String) -> Dictionary:
	if state == null or data == null:
		return {"ok": false, "msg": "状态未就绪。"}
	var q: Dictionary = data.era_quests_by_id.get(era_id, {})
	if q.is_empty():
		return {"ok": false, "msg": "未找到对应时代目标。"}
	if state.start_year >= int(q.get("end_year", 2026)):
		return {"ok": false, "msg": "当前开局剧本已跳过该历史年代阶段。"}
	if state.year < int(q.get("start_year", 1984)):
		return {"ok": false, "msg": "该历史年代阶段尚未开启。"}
	var st_q: Dictionary = evaluate_era_status(state, data, q)
	if not bool(st_q["main_done"]):
		return {"ok": false, "msg": "尚未达成【%s】的任一主线路径。" % String(q.get("title", ""))}
	var rec: Dictionary = (state.era_quest_progress.get(era_id, {}) as Dictionary).duplicate(true)
	if bool(rec.get("claimed", false)):
		return {"ok": false, "msg": "该阶段主线奖励已领取。"}
	var rep_add: int = int(q.get("reward_rep", 4))
	var cash_add: int = int(q.get("reward_cash", 0))
	var side_bonus_cash: int = int(st_q["sides_done"]) * maxi(10000, cash_add / 5)
	var tot_cash: int = cash_add + side_bonus_cash
	if tot_cash > 0:
		state.cash += tot_cash
		# 阶段扶持奖金属一次性非经营奖补（同里程碑与年度峰会奖金），不计入主营累计营收或股价经营漂移
		state.record_ledger("non_operating", tot_cash)
	state.add_reputation(rep_add)
	if bool(q.get("reward_free_expo", false)):
		state.last_expo_turn = -99
	rec["main_done"] = true
	rec["claimed"] = true
	rec["claimed_date"] = state.date_string()
	state.era_quest_progress[era_id] = rec
	if not state.completed_era_quests.has(era_id):
		state.completed_era_quests[era_id] = state.date_string()
	var badge: String = String(q.get("badge_title", "时代先锋"))
	state.add_chronicle("时代主线", "圆满达成【%s】主线，荣膺「%s」（声望 %s，阶段奖金 %s）！" % [
		String(q.get("era_label", "")), badge, GameState.fmt_rep_delta(state.rep_last_delta), ThemeFactory.fmt_compact_money(tot_cash)
	])
	var expo_s: String = "，并重置展销订货会冷却" if bool(q.get("reward_free_expo", false)) else ""
	return {
		"ok": true,
		"msg": "荣膺阶段称号【%s】！获得行业声望 %s、扶持奖金 %s（含 %d 项支线加成）%s！" % [
			badge, GameState.fmt_rep_delta(state.rep_last_delta), ThemeFactory.fmt_compact_money(tot_cash), int(st_q["sides_done"]), expo_s
		],
	}


static func current_hud_summary(state: GameState, data: DataLoader) -> Dictionary:
	if state == null or data == null or data.era_quests.is_empty():
		return {}
	# 若有已完成但未领奖的阶段，优先在 HUD 提醒领奖
	# 门槛：只提示「玩家实际进入过的年代」。否则像「净资产跻身前 10」这类相对排名目标
	# 会在开局（新手净资产即排第 9）被提前判定达成，使尚未开始的未来阶段抢占 HUD，
	# 把玩家当前应推进的时代目标链整段屏蔽。
	for raw_q in data.era_quests:
		var q: Dictionary = raw_q as Dictionary
		if state.start_year > int(q.get("end_year", 2026)):
			continue
		if state.year < int(q.get("start_year", 1984)):
			continue
		var st_c: Dictionary = evaluate_era_status(state, data, q)
		if bool(st_c["can_claim"]):
			return st_c
	var cur_def: Dictionary = active_era_def(state, data)
	return evaluate_era_status(state, data, cur_def) if not cur_def.is_empty() else {}


static func all_eras_report(state: GameState, data: DataLoader) -> Array:
	var out: Array = []
	if state == null or data == null:
		return out
	for raw_q in data.era_quests:
		var q: Dictionary = raw_q as Dictionary
		var st_q: Dictionary = evaluate_era_status(state, data, q)
		st_q["is_current_era"] = state.year >= int(q.get("start_year", 1984)) and state.year <= int(q.get("end_year", 2026))
		out.append(st_q)
	return out
