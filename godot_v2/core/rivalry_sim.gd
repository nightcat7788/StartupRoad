class_name RivalrySim
extends RefCounted

const SHIELD_MONTHLY_FEE: int = 8000
const BEFRIEND_COST: int = 10000


static func current_shield_fee(state: GameState) -> int:
	return int(round(float(SHIELD_MONTHLY_FEE) * EstateSim.era_ops_mult(state.year) / 500.0)) * 500


static func current_befriend_cost(state: GameState) -> int:
	return int(round(float(BEFRIEND_COST) * EstateSim.era_ops_mult(state.year) / 500.0)) * 500


static func spy_op_cost(state: GameState, op_type: String) -> int:
	# 逆向技术情报调低于合法专利许可（¥15k vs ¥18k）并给更高进度爆发，形成“低价高风险 vs 合规稳健”的真实策略博弈
	var base_c: int = 8000 if op_type == "market_intel" else (15000 if op_type == "tech_espionage" else 4500)
	return int(round(float(base_c) * EstateSim.era_ops_mult(state.year) / 500.0)) * 500


static func estimate_lawsuit_outcome(state: GameState, claim_amount: int) -> Dictionary:
	var base_fee: int = int(round(12000.0 * EstateSim.era_ops_mult(state.year) / 500.0)) * 500
	var lawyer_fee: int = maxi(base_fee, int(round(float(claim_amount) * 0.08 / 500.0)) * 500)
	var protag_w: float = float(EstateSim.protagonist_perk_info(state.protagonist_id).get("lawsuit_win_bonus", 0.0))
	var win_rate: float = clampf(0.54 + (0.18 if state.legal_shield_active else 0.0) + clampf(float(state.reputation) / 600.0, 0.0, 0.10) + protag_w, 0.40, 0.84)
	return {"lawyer_fee": lawyer_fee, "win_rate": win_rate, "win_pct": int(round(win_rate * 100.0))}


static func adjust_rival_relation(state: GameState, rival_id: int, delta: int) -> void:
	for rv in state.rivals:
		if int(rv.get("id", -1)) == rival_id:
			rv["relation"] = clampi(int(rv.get("relation", 0)) + delta, -100, 100)
			return


static func relation_label(rel: int) -> String:
	if rel >= 40:
		return "战略盟友"
	if rel >= 15:
		return "行业友好"
	if rel <= -30:
		return "激烈敌对"
	if rel <= -10:
		return "竞争摩擦"
	return "中立观望"


static func befriend_rival(state: GameState, rival_id: int) -> Dictionary:
	var cost: int = current_befriend_cost(state)
	if state.cash < cost:
		return {"ok": false, "msg": "举办中关村行业茶话会与拜访公关需 ¥%d，现金不足。" % cost}
	for rv in state.rivals:
		if int(rv.get("id", -1)) != rival_id:
			continue
		if is_rival_acquired(state, rival_id):
			return {"ok": false, "msg": "【%s】已被我方战略并购整合，无需公关拜访。" % String(rv["name"])}
		if int(rv.get("found_year", 1984)) > state.year:
			return {"ok": false, "msg": "该企业尚未成立，暂不可拜访。"}
		if int(rv.get("relation", 0)) >= 80:
			return {"ok": false, "msg": "与【%s】已是铁杆战略盟友，无需重复公关。" % String(rv["name"])}
		if int(rv.get("last_befriend_turn", -99)) == state.turn_index:
			return {"ok": false, "msg": "本月已拜访过【%s】，下月可再次设宴深化关系。" % String(rv["name"])}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		rv["last_befriend_turn"] = state.turn_index
		var next_rel: int = clampi(int(rv.get("relation", 0)) + 32, -100, 100)
		rv["relation"] = next_rel
		state.add_reputation(2)
		var rsign: String = "+" if next_rel > 0 else ""
		return {"ok": true, "msg": "与【%s】掌门把酒言欢！双方关系提升至 %s%d（%s），大幅降低商战摩擦，声望 %s！" % [String(rv["name"]), rsign, next_rel, relation_label(next_rel), GameState.fmt_rep_delta(state.rep_last_delta)]}
	return {"ok": false, "msg": "未找到该友商。"}


static func toggle_legal_shield(state: GameState) -> Dictionary:
	if not ProgressionSim.is_unlocked(state, "espionage_law"):
		return {"ok": false, "msg": "知识产权法务防火墙将于 1987年03月【中关村版权暗战】后正式开放。"}
	state.legal_shield_active = not state.legal_shield_active
	if state.legal_shield_active:
		return {"ok": true, "msg": "已开启企业反间谍与法务防火墙（当季月维护费 ¥%d，大幅防御窃密与诉讼）。" % current_shield_fee(state)}
	return {"ok": true, "msg": "已关闭企业法务防火墙，下月停止扣费。"}


static func run_spy_operation(state: GameState, data: DataLoader, op_type: String, rng: RandomNumberGenerator) -> Dictionary:
	if int(state.spy_last_turn_by_op.get(op_type, -99)) == state.turn_index:
		return {"ok": false, "msg": "本月已执行过该商战情报行动，请推进下月后再派人手！"}
	if op_type == "market_intel":
		if not ProgressionSim.is_unlocked(state, "rivalry"):
			return {"ok": false, "msg": "行业情报渠道将于 1985年04月【海淀企业家茶话会】后开放。"}
		var cost: int = spy_op_cost(state, "market_intel")
		if state.cash < cost:
			return {"ok": false, "msg": "商业情报刺探需 ¥%d，现金不足。" % cost}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		state.spy_ops_done += 1
		state.spy_last_turn_by_op[op_type] = state.turn_index
		var cats: Array = OperationsSim.available_categories(state, data)
		var pick: Dictionary = cats[rng.randi_range(0, cats.size() - 1)] if not cats.is_empty() else {"id": 0, "name": "办公软件"}
		StockSim.boost_sector(state, int(pick["id"]), 0.14)
		state.temp_sales_boost = maxf(state.temp_sales_boost, 0.14)
		state.temp_sales_months = maxi(state.temp_sales_months, 3)
		var rep_txt: String = "%s 情报：【%s】赛道下季需求走强，已同步锁定渠道加价策略（3个月销量+14%%）！" % [state.date_string(), String(pick["name"])]
		state.intel_reports.insert(0, {"date": state.date_string(), "kind": "市场刺探", "text": rep_txt})
		if state.intel_reports.size() > 8:
			state.intel_reports.resize(8)
		return {"ok": true, "msg": rep_txt}

	if op_type == "tech_espionage":
		if not ProgressionSim.is_unlocked(state, "espionage_law"):
			return {"ok": false, "msg": "技术逆向情报将于 1987年03月【中关村版权暗战】后解锁。"}
		if state.active_projects.is_empty():
			return {"ok": false, "msg": "当前无在研项目，无法定向注入逆向技术情报。"}
		var cost2: int = spy_op_cost(state, "tech_espionage")
		if state.cash < cost2:
			return {"ok": false, "msg": "逆向技术情报行动需 ¥%d，现金不足。" % cost2}
		state.cash -= cost2
		state.record_ledger("operating_expense", cost2)
		state.spy_ops_done += 1
		state.spy_last_turn_by_op[op_type] = state.turn_index
		var proj: Dictionary = OperationsSim.primary_project(state)
		proj["progress"] = minf(98.0, float(proj.get("progress", 0.0)) + 34.0)
		var caught_prob: float = 0.12 if state.legal_shield_active else 0.24
		if rng.randf() < caught_prob:
			state.add_reputation(-8)
			var fine_v: int = int(round(65000.0 * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000
			_spawn_lawsuit(state, "defense", "友商联合法务部", "商业技术秘密纠纷", fine_v)
			return {"ok": true, "msg": "【%s】研发进度飙升 +34%%，但行动暴露！声望 -8 并收到友商法院传票，请尽快在法务区应诉。" % String(proj["name"])}
		var txt2: String = "%s 机密：成功获取友商架构参考，【%s】研发进度跃升 +34%%！" % [state.date_string(), String(proj["name"])]
		state.intel_reports.insert(0, {"date": state.date_string(), "kind": "技术情报", "text": txt2})
		if state.intel_reports.size() > 8:
			state.intel_reports.resize(8)
		return {"ok": true, "msg": txt2}

	if op_type == "poach_infiltrate":
		if not ProgressionSim.is_unlocked(state, "espionage_law"):
			return {"ok": false, "msg": "友商高管猎头渗透将于 1987年03月【中关村版权暗战】后解锁。"}
		var cost3: int = spy_op_cost(state, "poach_infiltrate")
		if state.cash < cost3:
			return {"ok": false, "msg": "定向挖角渗透需 ¥%d，现金不足。" % cost3}
		var locked: Array = []
		for t in data.talents:
			var tid: int = int(t["id"])
			var emp_cid_t: int = int(t.get("employer_cid", 0))
			if emp_cid_t > 0 and state.acquired_rival_ids.has(str(emp_cid_t)):
				continue
			if int(t.get("appear_year", 1984)) <= state.year and not bool(t.get("free_agent", true)) and not state.hired_talent_ids.has(str(tid)) and not state.poach_discount_ids.has(str(tid)):
				locked.append(t)
		if locked.is_empty():
			return {"ok": false, "msg": "暂无可渗透的友商在职高管。"}
		state.cash -= cost3
		state.record_ledger("operating_expense", cost3)
		state.spy_ops_done += 1
		state.spy_last_turn_by_op[op_type] = state.turn_index
		locked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var la: int = (1000 if bool(a.get("legendary", false)) else 0) + maxi(int(a.get("tech_skill", 50)), int(a.get("biz_skill", 50)))
			var lb: int = (1000 if bool(b.get("legendary", false)) else 0) + maxi(int(b.get("tech_skill", 50)), int(b.get("biz_skill", 50)))
			return la > lb
		)
		var target: Dictionary = locked[rng.randi_range(0, mini(3, locked.size() - 1))]
		var tid_p: int = int(target["id"])
		var tkey_p: String = str(tid_p)
		state.poach_discount_ids[tkey_p] = true
		var pt_rec: Dictionary = (state.poach_talks.get(tkey_p, {}) as Dictionary).duplicate(true)
		var old_w: int = int(pt_rec.get("willingness", 0))
		pt_rec["willingness"] = maxi(old_w, mini(80, old_w + 35))
		pt_rec["cooldown_until_turn"] = -1
		if int(pt_rec.get("last_talk_turn", -99)) < state.turn_index - 1:
			pt_rec["last_talk_turn"] = state.turn_index - 1
		pt_rec["last_feedback"] = "“猎头朋友已帮您递过话了，我对贵司颇有兴趣，不妨详谈条件。”"
		state.poach_talks[tkey_p] = pt_rec
		# 猎头渗透不再零风险白嫖：有概率被原雇主察觉导致外交关系恶化与轻微口碑受损（法务防火墙可降险）
		var poach_risk: float = 0.12 if state.legal_shield_active else 0.22
		var exposed_note: String = ""
		if rng.randf() < poach_risk:
			var emp_cid_ex: int = int(target.get("employer_cid", 0))
			if emp_cid_ex > 0:
				adjust_rival_relation(state, emp_cid_ex, -18)
			state.add_reputation(-3)
			exposed_note = "（注意：走漏风声遭原雇主抗议，对方关系 -18、声望 -3）"
		var txt3: String = "%s 猎头线报：已秘密接洽友商高管【%s】，跳槽动心度直涨 +35%%、挖角违约金享 5 折且免声望门槛！%s" % [state.date_string(), String(target["name"]), exposed_note]
		state.intel_reports.insert(0, {"date": state.date_string(), "kind": "猎头渗透", "text": txt3})
		if state.intel_reports.size() > 8:
			state.intel_reports.resize(8)
		state.add_inbox_message("talent", "猎头渗透", "猎头渗透 %s" % String(target["name"]), txt3, "gold")
		return {"ok": true, "msg": txt3}

	return {"ok": false, "msg": "未知商战行动。"}


static func resolve_lawsuit(state: GameState, lawsuit_id: int, strategy: String, rng: RandomNumberGenerator) -> Dictionary:
	for i in range(state.active_lawsuits.size()):
		var lw: Dictionary = state.active_lawsuits[i]
		if int(lw.get("id", -1)) != lawsuit_id:
			continue
		var kind: String = String(lw.get("kind", "plaintiff")) # plaintiff=我方维权起诉, defense=我方应诉
		var claim: int = int(lw.get("claim_amount", 50000))
		var opp: String = String(lw.get("opponent", "友商"))

		if strategy == "settle":
			if kind == "plaintiff":
				state.active_lawsuits.remove_at(i)
				var got: int = int(round(float(claim) * 0.48))
				state.cash += got
				state.record_ledger("non_operating", got)
				state.lawsuits_won += 1
				state.add_reputation(2)
				state.record_decision("lawsuit", opp, "维权和解", {"net": got, "summary": "收回授权费 %s，声望 +2" % ThemeFactory.fmt_compact_money(got), "tone": "good"})
				return {"ok": true, "msg": "与 %s 庭外和解，快速收回版权授权费 ¥%d！" % [opp, got]}
			else:
				var pay: int = int(round(float(claim) * 0.55))
				# 应诉和解是真金白银的赔付：现金不足必须拒绝，否则一次点击即可把现金扣穿并触发破产终局
				if state.cash < pay:
					return {"ok": false, "msg": "庭外和解需赔付 ¥%d，当前现金不足，无法和解（可先筹资或改选强硬开庭）。" % pay}
				state.active_lawsuits.remove_at(i)
				state.cash -= pay
				state.record_ledger("non_operating", -pay)
				state.record_decision("lawsuit", opp, "应诉和解止损", {"net": -pay, "summary": "赔付 %s 结案止损，未伤声望" % ThemeFactory.fmt_compact_money(pay), "tone": "neutral"})
				return {"ok": true, "msg": "与 %s 达成庭外和解，赔付 ¥%d 结案止损。" % [opp, pay]}

		# 聘请金牌律师强硬开庭（律师费按年代与标的额浮动，胜率封顶 84% 保持博弈张力）
		var est_l: Dictionary = estimate_lawsuit_outcome(state, claim)
		var lawyer_fee: int = int(est_l["lawyer_fee"])
		if state.cash < lawyer_fee:
			return {"ok": false, "msg": "聘请金牌律师团诉讼费需 ¥%d，现金不足。" % lawyer_fee}
		state.active_lawsuits.remove_at(i)
		state.cash -= lawyer_fee
		state.record_ledger("operating_expense", lawyer_fee)
		var win_rate: float = float(est_l["win_rate"])
		var won: bool = rng.randf() < win_rate
		if kind == "plaintiff":
			if won:
				state.cash += claim
				state.record_ledger("non_operating", claim)
				state.lawsuits_won += 1
				state.add_reputation(6)
				state.record_decision("lawsuit", opp, "维权开庭胜诉", {"net": claim - lawyer_fee, "summary": "获赔 %s（净 +%s），声望大涨" % [ThemeFactory.fmt_compact_money(claim), ThemeFactory.fmt_compact_money(claim - lawyer_fee)], "tone": "good"})
				return {"ok": true, "won": true, "msg": "海淀法院一审胜诉！%s 须赔偿我方侵权损失 ¥%d，行业声望 %s！" % [opp, claim, GameState.fmt_rep_delta(state.rep_last_delta)]}
			state.record_decision("lawsuit", opp, "维权开庭未获赔", {"net": -lawyer_fee, "summary": "支出律师费 %s，已形成震慑" % ThemeFactory.fmt_compact_money(lawyer_fee), "tone": "warn"})
			return {"ok": true, "won": false, "msg": "因取证不足未能全额获赔，但震慑了 %s（律师费 ¥%d）。" % [opp, lawyer_fee]}
		else:
			if won:
				state.lawsuits_won += 1
				state.add_reputation(4)
				state.record_decision("lawsuit", opp, "强硬应诉胜诉", {"net": -lawyer_fee, "summary": "驳回索赔 %s，仅支律师费 %s" % [ThemeFactory.fmt_compact_money(claim), ThemeFactory.fmt_compact_money(lawyer_fee)], "tone": "good"})
				return {"ok": true, "won": true, "msg": "金牌律师抗辩大获全胜！驳回 %s 全部诉讼请求，免赔结案！" % opp}
			state.cash -= claim
			state.record_ledger("non_operating", -claim)
			state.add_reputation(-4)
			state.record_decision("lawsuit", opp, "开庭抗辩败诉", {"net": -(claim + lawyer_fee), "summary": "败诉赔付 %s，声望 -4" % ThemeFactory.fmt_compact_money(claim), "tone": "bad"})
			return {"ok": true, "won": false, "msg": "败诉赔付 %s ¥%d（已从现金扣除），建议开启企业法务防火墙。" % [opp, claim]}
	return {"ok": false, "msg": "案件已结案。"}


static func settle_monthly_rivalry(state: GameState, rng: RandomNumberGenerator, events: Array, shared_ops_disc: float = -1.0) -> int:
	var raw_shield: int = current_shield_fee(state) if state.legal_shield_active else 0
	var mgmt_disc_s: float = clampf(shared_ops_disc, 0.0, 0.28) if shared_ops_disc >= 0.0 else clampf(float(TalentSim.mgmt_bonus_summary(state).get("cost_discount", 0.0)) + float(EstateSim.facility_bonuses(state).get("fixed_cost_discount", 0.0)), 0.0, 0.28)
	var shield_cost: int = int(round(float(raw_shield) * (1.0 - mgmt_disc_s)))
	if shield_cost > 0:
		state.cash -= shield_cost
		# 刻意不记账：turn_engine 已把 shield_cost 并入 fixed_cost（line 153），
		# 这里再 record_ledger 会双扣，让 other_cash_net 恒正。

	# 处理过期未应诉案件（自动判赔）
	var kept: Array = []
	for lw in state.active_lawsuits:
		var left: int = int(lw.get("months_left", 2)) - 1
		if left <= 0:
			if String(lw.get("kind", "")) == "defense":
				var pen: int = int(lw.get("claim_amount", 50000))
				state.cash -= pen
				state.record_ledger("non_operating", -pen)
				events.append({"type": "lawsuit_alert", "room": "boss", "title": "缺席败诉", "text": "未及时应诉 %s，自动强制划扣赔偿 ¥%d！" % [String(lw["opponent"]), pen]})
		else:
			lw["months_left"] = left
			kept.append(lw)
	state.active_lawsuits = kept

	# v3.1 并购整合期步进（平稳融合圆满加忠诚与声望 / 激进吸收消化文化摩擦）
	if not state.ma_integration.is_empty():
		var m_left: int = int(state.ma_integration.get("months_left", 0)) - 1
		var ma_mode: String = String(state.ma_integration.get("mode", "steady"))
		var ma_rn: String = String(state.ma_integration.get("rival_name", "并购团队"))
		if ma_mode == "aggressive":
			for m_ma in state.staff:
				m_ma["loyalty"] = clampi(int(m_ma.get("loyalty", 75)) - 2, 20, 100)
		if m_left <= 0:
			state.ma_integration = {}
			if ma_mode == "steady":
				state.add_reputation(2)
				for m_ok in state.staff:
					m_ok["loyalty"] = mini(100, int(m_ok.get("loyalty", 75)) + 4)
				events.append({"type": "ma_integrated", "room": "mgmt", "title": "并购整合圆满收官", "text": "原【%s】业务与研发团队已顺利融合，全员忠诚 +4、声望 %s！" % [ma_rn, GameState.fmt_rep_delta(state.rep_last_delta)]})
			else:
				events.append({"type": "ma_integrated", "room": "mgmt", "title": "激进并购整合结束", "text": "【%s】激进吸收阵痛期结束，内部团队秩序恢复正常。" % ma_rn})
		else:
			state.ma_integration["months_left"] = m_left

	# v3.1 友商定向价格战步进与触发（当我方自研爆款市占 >= 62% 时，友商可发起 3 个月价格狙击）
	if not state.rival_price_war.is_empty():
		var pw_left: int = int(state.rival_price_war.get("months_left", 0)) - 1
		if pw_left <= 0:
			var pw_rn: String = String(state.rival_price_war.get("rival_name", "友商"))
			state.rival_price_war = {}
			events.append({"type": "price_war_end", "room": "sales", "title": "定向价格战收兵", "text": "【%s】的补贴战无力维继，品类价格秩序恢复正常。" % pw_rn})
		else:
			state.rival_price_war["months_left"] = pw_left
	elif state.turn_index >= 18 and not state.own_products.is_empty() and rng.randf() < 0.09:
		var act_rvs_pw: Array = RivalAiSim.active_rivals(state)
		if not act_rvs_pw.is_empty():
			for op_pw in state.own_products:
				var op_d: Dictionary = op_pw as Dictionary
				if int(op_d.get("stock", 0)) <= 0 or bool(op_d.get("obsolete", false)) or int(op_d.get("weighted_score", 0)) < 76:
					continue
				var cid_pw: int = int(op_d.get("category_id", -1))
				var ci_pw: Dictionary = RivalAiSim.category_competition_info(state, cid_pw, int(op_d.get("weighted_score", 76)), int(op_d.get("sell_price", 1000)))
				if int(ci_pw.get("share_pct", 0)) >= 62 and int(ci_pw.get("rival_count", 0)) > 0:
					var attacker_pw: String = String(ci_pw.get("top_rival_name", ""))
					if attacker_pw.is_empty():
						attacker_pw = String((act_rvs_pw[0] as Dictionary).get("name", "中关村友商"))
					state.rival_price_war = {
						"rival_name": attacker_pw,
						"category_id": cid_pw,
						"product_name": String(op_d.get("name", "主力产品")),
						"months_left": 3,
					}
					events.append({
						"type": "rival_price_war",
						"room": "sales",
						"title": "友商发起定向价格战！",
						"text": "【%s】针对我方高市占爆款【%s】发动 3 个月补贴价格战（该品类需求 -14%%），可前往【商战法务】一键反击！" % [attacker_pw, String(op_d.get("name", "主力产品"))],
					})
					break

	if not ProgressionSim.is_unlocked(state, "espionage_law"):
		return shield_cost

	# 偶发知识产权维权商机（我方有高分自研产品时，友商盗版山寨 -> 起诉赢大钱！）
	var active_rvs: Array = RivalAiSim.active_rivals(state)
	if state.active_lawsuits.size() < 2 and not state.own_products.is_empty() and rng.randf() < 0.08:
		var top_p: Dictionary = state.own_products[rng.randi_range(0, state.own_products.size() - 1)]
		if int(top_p.get("weighted_score", 0)) >= 72:
			var rv_name: String = String(active_rvs[rng.randi_range(0, active_rvs.size() - 1)]["name"]) if not active_rvs.is_empty() else "中关村某科技公司"
			var fair_law_p: int = mini(int(top_p.get("sell_price", 800)), int(round(float(int(top_p.get("base_price", top_p.get("sell_price", 800)))) * 1.35)))
			var ops_m_law: float = EstateSim.era_ops_mult(state.year)
			var claim_v: int = maxi(int(round(45000.0 * ops_m_law / 1000.0)) * 1000, int(round(float(fair_law_p * 55) * ops_m_law / 1000.0)) * 1000)
			_spawn_lawsuit(state, "plaintiff", rv_name, "抄袭盗版【%s】核心代码/设计" % String(top_p["name"]), claim_v)
			events.append({
				"type": "lawsuit_alert",
				"room": "boss",
				"title": "发现友商侵权盗版！",
				"text": "%s 涉嫌抄袭【%s】，可在【商战法务】起诉索赔 ¥%d！" % [rv_name, String(top_p["name"]), claim_v],
			})

	# 偶发友商商业间谍试探（与敌对友商数量联动；战略盟友不会对你下手）
	var hostile_rivals: Array = []
	for rv in active_rvs:
		if int(rv.get("relation", 0)) <= -25:
			hostile_rivals.append(rv)
	var spy_chance: float = 0.05 + minf(0.06, float(hostile_rivals.size()) * 0.015)
	if state.turn_index >= 6 and rng.randf() < spy_chance:
		var attacker_name: String = String(hostile_rivals[rng.randi_range(0, hostile_rivals.size() - 1)]["name"]) if not hostile_rivals.is_empty() else "中关村竞争对手"
		if state.legal_shield_active:
			var comp_v: int = int(round(22000.0 * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000
			state.cash += comp_v
			state.record_ledger("non_operating", comp_v)
			events.append({"type": "spy_blocked", "room": "mgmt", "title": "拦截商业间谍", "text": "企业法务防火墙截获%s窃密企图，反获赔偿 ¥%d！" % [attacker_name, comp_v]})
		elif not state.active_projects.is_empty():
			var pr: Dictionary = OperationsSim.primary_project(state)
			pr["progress"] = maxf(0.0, float(pr.get("progress", 20.0)) - 12.0)
			events.append({"type": "spy_hit", "room": "lab", "title": "遭商业间谍渗透", "text": "%s 暗中渗透研发室，【%s】进度受挫 -12%%（建议开启法务防火墙或缓和关系）。" % [attacker_name, String(pr["name"])]})

	return shield_cost


static func _spawn_lawsuit(state: GameState, kind: String, opponent: String, reason: String, claim_amount: int) -> void:
	state.active_lawsuits.append({
		"id": state.next_lawsuit_id,
		"kind": kind,
		"opponent": opponent,
		"reason": reason,
		"claim_amount": claim_amount,
		"months_left": 3,
	})
	state.next_lawsuit_id += 1


static func is_rival_acquired(state: GameState, rival_id: int) -> bool:
	return state.acquired_rival_ids.has(str(rival_id))


static func can_acquire_rivals(state: GameState) -> bool:
	return state.year >= 1992 or state.ipo_completed or state.reputation >= 45


static func ma_buyout_preview(state: GameState, data: DataLoader, rival_id: int) -> Dictionary:
	var rv: Dictionary = {}
	for r in state.rivals:
		if int(r.get("id", -1)) == rival_id:
			rv = r
			break
	if rv.is_empty():
		return {"ok": false, "msg": "未找到该友商公司。"}
	if is_rival_acquired(state, rival_id):
		return {"ok": false, "msg": "【%s】已被贵司完成战略并购。" % String(rv.get("name", "友商"))}
	if int(rv.get("found_year", 1984)) > state.year:
		return {"ok": false, "msg": "该企业尚未成立，暂不可并购。"}

	var site_previews: Array = []
	var site_asset_val: int = 0
	for lid_k in state.rival_sites.keys():
		var rs: Dictionary = state.rival_sites[lid_k]
		if int(rs.get("rival_id", -1)) == rival_id:
			var lid: int = int(rs.get("landmark_id", int(lid_k)))
			if EstateSim.get_site_by_landmark(state, lid).is_empty():
				site_previews.append({"landmark_id": lid, "name": String(rs.get("landmark_name", "写字楼"))})
				if data != null and data.landmarks_by_id.has(lid):
					# 地标按 92% 现值计入并购对价，确保折让后总对价仍高于 85% 变现价，杜绝即买即卖套利
					site_asset_val += int(round(float(EstateSim.current_buy_price(data.landmarks_by_id[lid], state.year)) * 0.92))
			if site_previews.size() >= 2:
				break

	var rv_prods: int = 0
	for rp in state.rival_products:
		if int(rp.get("rival_id", -1)) == rival_id:
			rv_prods += 1
	var rd_boost: float = clampf(0.02 + float(rv_prods) * 0.01, 0.02, 0.05)

	var leg_previews: Array = []
	var legs: Array = TalentSim.legends_for_company(state, data, rival_id)
	for i in range(mini(2, legs.size())):
		leg_previews.append({
			"id": int(legs[i].get("id", -1)),
			"name": String(legs[i].get("name", "")),
			"role": String(legs[i].get("role", "software")),
		})
	var leg_asset_val: int = leg_previews.size() * int(round(20000.0 * EstateSim.era_wage_mult(state.year)))

	var rv_cash: int = int(rv.get("cash", 200000))
	var rv_rep: int = int(rv.get("reputation", 25))
	var rel: int = int(rv.get("relation", 0))
	var era_m_ma: float = EstateSim.era_economy_mult(state.year)
	# 并购净对价计入可划转地标现值（75%）、传奇人才溢价与已抵扣目标现金后的净商誉估值
	var cash_component: int = mini(int(round(float(rv_cash) * 0.25)), int(round(8000000.0 * era_m_ma)))
	var base_val: int = maxi(int(round(250000.0 * EstateSim.era_ops_mult(state.year))), cash_component + rv_rep * int(round(4000.0 * EstateSim.era_ops_mult(state.year))) + site_asset_val + leg_asset_val)
	var premium: float = 1.35
	var tier_label: String = "公允溢价（1.35×）"
	# 强势 / 失血抄底阈值随年代经济倍率缩放，中后期弱势友商仍可触发真实抄底窗口
	var strong_bar: int = int(round(900000.0 * era_m_ma))
	var distress_bar: int = int(round(300000.0 * era_m_ma))
	if rv_cash >= strong_bar or rv_rep >= 65:
		premium = 1.55
		tier_label = "强势溢价（1.55×）"
	elif rv_cash < distress_bar and rv_rep < 35:
		premium = 1.15
		tier_label = "失血抄底（1.15×）"
	if rel >= 40:
		premium = maxf(1.08, premium - 0.08)
		tier_label += " · 盟友折让"
	var ma_disc: float = float(EstateSim.protagonist_perk_info(state.protagonist_id).get("ma_disc", 0.0))
	if ma_disc > 0.0:
		premium = maxf(1.02, snappedf(premium * (1.0 - ma_disc), 0.01))
		tier_label += " · 老商海9折"
	var era_b_ma: Dictionary = ProgressionSim.era_and_strategy_bonuses(state)
	var strat_ma_disc: float = float(era_b_ma.get("ma_discount", 0.0))
	if strat_ma_disc > 0.0:
		premium = maxf(1.00, snappedf(premium * (1.0 - strat_ma_disc), 0.01))
		tier_label += " · 战投部折让"

	# A1-c 寒冬 6 折 / A1-b 断崖 85 折 / A2-a 资本流派并购折扣依次叠加在并购对价末尾
	var rid_key: String = str(rival_id)
	var discount_mult: float = 1.0
	var winter_distressed: bool = false
	var cliff_discounted: bool = false
	var wd_raw: Variant = state.get("winter_distressed_rivals")
	if wd_raw is Dictionary:
		var wd_dict: Dictionary = wd_raw as Dictionary
		if wd_dict.has(rid_key) and int(wd_dict.get(rid_key, -1)) >= state.turn_index:
			discount_mult *= 0.60
			winter_distressed = true
			tier_label += " · 寒冬6折待售"
	var cd_raw: Variant = state.get("cliff_buyout_discounts")
	if cd_raw is Dictionary:
		var cd_dict: Dictionary = cd_raw as Dictionary
		if cd_dict.has(rid_key) and int(cd_dict.get(rid_key, -1)) >= state.turn_index:
			discount_mult *= 0.85
			cliff_discounted = true
			tier_label += " · 断崖85折"
	var ma_cost_mult: float = float(era_b_ma.get("ma_cost_mult", 1.0))
	if ma_cost_mult > 0.0 and not is_equal_approx(ma_cost_mult, 1.0):
		discount_mult *= ma_cost_mult
		if ma_cost_mult < 0.999:
			tier_label += " · 资本流派-%d%%" % int(round((1.0 - ma_cost_mult) * 100.0))

	var buyout_price: int = maxi(100000, int(round(float(base_val) * premium * discount_mult / 10000.0)) * 10000)
	var finance_cash: int = int(round(float(buyout_price) * 0.60))
	var finance_loan: int = buyout_price - finance_cash

	return {
		"ok": true,
		"can_acquire": can_acquire_rivals(state),
		"rival_id": rival_id,
		"rival_name": String(rv.get("name", "友商")),
		"ceo_name": NpcEventSim.rival_ceo_name(rv),
		"valuation": base_val,
		"premium": premium,
		"discount_mult": discount_mult,
		"winter_distressed": winter_distressed,
		"cliff_discounted": cliff_discounted,
		"tier_label": tier_label,
		"relation": rel,
		"buyout_price": buyout_price,
		"can_finance": state.ipo_completed,
		"finance_cash": finance_cash,
		"finance_loan": finance_loan,
		"sites": site_previews,
		"rd_boost": rd_boost,
		"legends": leg_previews,
	}


static func counter_price_war(state: GameState, strategy: String) -> Dictionary:
	if state.rival_price_war.is_empty() or int(state.rival_price_war.get("months_left", 0)) <= 0:
		return {"ok": false, "msg": "当前并无活跃的友商价格战。"}
	var rv_nm: String = String(state.rival_price_war.get("rival_name", "友商"))
	var prod_nm: String = String(state.rival_price_war.get("product_name", "主力产品"))
	if strategy == "brand":
		var cost: int = maxi(12000, int(round(16000.0 * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000)
		if state.cash < cost:
			return {"ok": false, "msg": "发起品牌护城河反击需 ¥%d，当前现金不足。" % cost}
		state.cash -= cost
		state.record_ledger("operating_expense", cost)
		state.rival_price_war = {}
		state.add_reputation(3)
		state.record_decision("price_war", rv_nm, "品牌护城河反击", {"summary": "斥资 %s 瓦解针对【%s】的价格战，声望 +3" % [ThemeFactory.fmt_compact_money(cost), prod_nm], "tone": "good"})
		return {"ok": true, "msg": "投入 %s 升级售后质保与渠道返利，成功击退【%s】价格战（声望 %s）！" % [ThemeFactory.fmt_compact_money(cost), rv_nm, GameState.fmt_rep_delta(state.rep_last_delta)]}
	# match: 让利硬刚，零现金投入但短期毛利承压
	state.rival_price_war = {}
	state.temp_sales_penalty = minf(state.temp_sales_penalty, -0.05)
	state.temp_sales_penalty_months = maxi(state.temp_sales_penalty_months, 2)
	state.record_decision("price_war", rv_nm, "让利硬刚平息价格战", {"summary": "零现金逼退【%s】，短期全渠道承压 -5%%（2月）" % rv_nm, "tone": "warn"})
	return {"ok": true, "msg": "跟进限时促销硬刚【%s】，迫使对方停止价格战（未来 2 月全渠道短期承压 -5%%）。" % rv_nm}


static func acquire_rival(state: GameState, data: DataLoader, rival_id: int, use_financing: bool = false, integration_mode: String = "steady") -> Dictionary:
	if not can_acquire_rivals(state):
		return {"ok": false, "msg": "战略并购需进入 1992 年后、或已完成 IPO 上市、或行业声望达到 45！"}
	var pv: Dictionary = ma_buyout_preview(state, data, rival_id)
	if not bool(pv.get("ok", false)):
		return pv
	if use_financing and state.challenge_mode == "no_loan":
		return {"ok": false, "msg": "【零借贷纯净挑战】已开启：本局禁止使用并购配套贷款，请改用全现金交割！"}
	if use_financing and not state.ipo_completed:
		return {"ok": false, "msg": "「60% 现金 + 40% 并购贷」仅在公司完成 IPO 上市后开放！"}

	var buyout_price: int = int(pv["buyout_price"])
	var pay_cash: int = int(pv["finance_cash"]) if use_financing else buyout_price
	var add_loan: int = int(pv["finance_loan"]) if use_financing else 0
	if state.cash < pay_cash:
		return {"ok": false, "msg": "并购交割需支付现金 ¥%d，当前流动资金不足。" % pay_cash}
	if add_loan > 0:
		var credit_avail: int = StockSim.max_bank_credit(state, data)
		if add_loan > credit_avail:
			return {"ok": false, "msg": "并购贷款 ¥%d 超出当前中关村银行可用授信额度（¥%d），请先偿还旧债或改用全现金并购！" % [add_loan, credit_avail]}

	state.cash -= pay_cash
	# 并购交割是资本性支出（换取友商资产/产权），归投资流出而非经营费用
	state.record_ledger("investing_out", pay_cash)
	if add_loan > 0:
		state.add_debt(add_loan, 0.0070)

	var rname: String = String(pv["rival_name"])
	var ceo_name: String = String(pv["ceo_name"])
	state.acquired_rival_ids[str(rival_id)] = true
	state.ma_deals_done += 1
	state.add_chronicle("战略并购", "完成对【%s】的战略并购整合（成交价 %s），行业版图大幅扩张！" % [rname, ThemeFactory.fmt_compact_money(buyout_price)])
	for r in state.rivals:
		if int(r.get("id", -1)) == rival_id:
			r["acquired"] = true
			break

	# 1. 最多 2 处友商地标产权划转至我方
	var transferred_sites: Array = []
	for lid_k in state.rival_sites.keys().duplicate():
		var rs: Dictionary = state.rival_sites[lid_k]
		if int(rs.get("rival_id", -1)) != rival_id:
			continue
		var lid: int = int(rs.get("landmark_id", int(lid_k)))
		state.rival_sites.erase(lid_k)
		if transferred_sites.size() < 2 and EstateSim.get_site_by_landmark(state, lid).is_empty() and data.landmarks_by_id.has(lid):
			var lm: Dictionary = data.landmarks_by_id[lid]
			var allowed: Array = EstateSim.allowed_roles_for_landmark(lm)
			var eff_role: String = String(allowed[0]) if not allowed.is_empty() else "hq"
			var base_fc: int = int(lm.get("factory_capacity", 0))
			state.owned_sites.append({
				"landmark_id": lid,
				"name": String(lm.get("name", "中关村大楼")),
				"zone_type": String(lm.get("zone_type", "mixed")),
				"col": int(lm.get("col", 10)),
				"row": int(lm.get("row", 10)),
				"mode": "owned",
				"role": eff_role,
				"level": 2,
				"monthly_rent": 0,
				"staff_capacity": int(lm.get("staff_capacity", 24)) + 8,
				"store_capacity": int(lm.get("store_capacity", 120)) if eff_role == "store" else (EstateSim.hq_store_capacity_for_level(lm, 2) if eff_role == "hq" else 0),
				"rd_speed_bonus": 0.25 if eff_role == "lab" else 0.0,
				"factory_capacity": maxi(560, int(round(float(base_fc) * 1.25))) if eff_role == "factory" else 0,
			})
			state.record_owned_landmark(lid)
			transferred_sites.append(String(lm.get("name", "写字楼")))

	# 2. 清空被并购友商竞品与未结诉讼，并将专利沉淀为封顶研发经验加成
	var kept_lw: Array = []
	for lw_ma in state.active_lawsuits:
		if String((lw_ma as Dictionary).get("opponent", "")) != rname:
			kept_lw.append(lw_ma)
	state.active_lawsuits = kept_lw
	var kept_rp: Array = []
	for rp in state.rival_products:
		if int(rp.get("rival_id", -1)) != rival_id:
			kept_rp.append(rp)
	state.rival_products = kept_rp
	var rd_boost: float = float(pv["rd_boost"])
	var rd_ma_res: Dictionary = state.add_rd_bonus(rd_boost)
	var actual_rd_gain: float = maxf(0.0, float(rd_ma_res.get("added", 0.0)))

	# 3. 留任或半价解锁最多 2 名原友商传奇名将
	EstateSim.refresh_office_tier(state)
	var recruited_names: Array = []
	var unlocked_names: Array = []
	var legs_raw: Array = TalentSim.legends_for_company(state, data, rival_id)
	for i in range(mini(2, legs_raw.size())):
		var lt: Dictionary = legs_raw[i]
		var tid: int = int(lt.get("id", -1))
		if state.hired_talent_ids.has(str(tid)):
			continue
		if state.staff.size() < EstateSim.total_staff_capacity(state):
			var assigned_r: String = TalentSim.default_room_for_role(String(lt.get("role", "software")))
			var scaled_sal: int = TalentSim.era_scaled_salary(state, lt)
			var ma_member: Dictionary = {
				"id": tid,
				"name": String(lt.get("name", "名将")),
				"gender": String(lt.get("gender", "男")),
				"age": int(lt.get("age", 30)),
				"role": String(lt.get("role", "software")),
				"room": assigned_r,
				"tech_skill": int(lt.get("tech_skill", 85)),
				"biz_skill": int(lt.get("biz_skill", 80)),
				"loyalty": 82,
				"affection": 50,
				"monthly_salary": scaled_sal,
				"legendary": true,
				"former_company": rname,
			}
			var ma_prof: Dictionary = TalentSim.talent_profile(ma_member)
			ma_member["alma_mater"] = String(ma_prof.get("alma_mater", ""))
			ma_member["specialty_cats"] = ma_prof.get("specialty_cats", [])
			ma_member["specialty_label"] = String(ma_prof.get("specialty_label", ""))
			state.staff.append(ma_member)
			state.hired_talent_ids[str(tid)] = true
			state.poach_talks.erase(str(tid))
			recruited_names.append(String(lt.get("name", "")))
		else:
			state.poach_discount_ids[str(tid)] = true
			unlocked_names.append(String(lt.get("name", "")))

	state.add_reputation(6)
	EstateSim.refresh_office_tier(state)

	# 4. 刊发《中关村商报》并购号外头版
	var ma_headline: String = "【并购号外】%s 斥资 %s 完成对【%s】战略并购！" % [state.company_name, ThemeFactory.fmt_compact_money(buyout_price), rname]
	var asset_parts: Array = []
	if not transferred_sites.is_empty():
		asset_parts.append("划转地标【%s】" % "、".join(transferred_sites))
	if actual_rd_gain > 0.001:
		asset_parts.append("专利研发沉淀 +%d%%" % int(round(actual_rd_gain * 100.0)))
	if not recruited_names.is_empty():
		asset_parts.append("传奇名将 %s 留任加盟" % "、".join(recruited_names))
	elif not unlocked_names.is_empty():
		asset_parts.append("名将 %s 享半价邀约通道" % "、".join(unlocked_names))
	var asset_desc: String = "，".join(asset_parts) if not asset_parts.is_empty() else "全面整合其渠道与技术资产"
	var ma_story: String = "中关村再现重磅资本整合！%s 正式将【%s】收入囊中（%s）。原掌门 %s 表示：“中关村讲究大势所趋，交到 %s 手里，这块牌子能走得更远。”" % [
		state.company_name, rname, asset_desc, ceo_name, state.company_name
	]
	var ma_edition: Dictionary = {
		"issue_no": state.turn_index + 1,
		"year": state.year,
		"date": state.date_string(),
		"era": state.era_label(),
		"headline": ma_headline,
		"lead_story": ma_story,
		"market_board": [],
		"stock_board": [],
		"rival_news": ["战略并购落地：%s 已并入 %s 科技版图，行业声望 %s。" % [rname, state.company_name, GameState.fmt_rep_delta(state.rep_last_delta)]],
		"court_wire": ["海淀工商与证券监管部门已核准本次并购产权交割。"],
		"rival_site_count": state.rival_sites.size(),
		"rival_prod_count": state.rival_products.size(),
	}
	state.newspapers.insert(0, ma_edition)
	if state.newspapers.size() > 24:
		state.newspapers.resize(24)
	state.newspaper_unread = true

	var fin_note: String = "（60% 现金 + 40% 并购贷）" if use_financing else "（全现金交割）"
	var eff_int_mode: String = "aggressive" if integration_mode == "aggressive" else "steady"
	var int_note: String = ""
	if eff_int_mode == "aggressive":
		var synergy_cash: int = int(round(float(buyout_price) * 0.10 / 1000.0)) * 1000
		state.cash += synergy_cash
		state.record_ledger("investing_in", synergy_cash)
		state.add_rd_bonus(0.01)
		state.ma_integration = {"rival_name": rname, "months_left": 3, "mode": "aggressive"}
		int_note = "（激进吸收：立即回笼资产 %s + 额外研发 +1%%，进入 3 月团队磨合期）" % ThemeFactory.fmt_compact_money(synergy_cash)
	else:
		state.ma_integration = {"rival_name": rname, "months_left": 3, "mode": "steady"}
		int_note = "（平稳融合：3 月后圆满收官再获全员忠诚 +4、声望 +2）"
	state.record_decision("buyout", rname, "战略并购·%s" % ("激进吸收" if eff_int_mode == "aggressive" else "平稳融合"), {"price": buyout_price, "summary": "%s，成交价 %s%s" % [asset_desc, ThemeFactory.fmt_compact_money(buyout_price), int_note], "tone": "good"})
	return {
		"ok": true,
		"msg": "战略并购【%s】圆满交割%s！%s%s，声望 %s！" % [rname, fin_note, asset_desc, int_note, GameState.fmt_rep_delta(state.rep_last_delta)],
		"buyout_price": buyout_price,
		"acquired_sites": transferred_sites,
		"recruited_legends": recruited_names,
		"unlocked_legends": unlocked_names,
		"rd_boost": actual_rd_gain,
	}


static func industry_summit_info(state: GameState) -> Dictionary:
	# 中后期战略玩法：行业技术标准峰会 / 生态开发者大会（1995 年或 IPO 后开放，12 个月冷却）
	if state == null:
		return {"unlocked": false, "can_host": false, "cost": 200000, "cd_left": 0, "hosted_count": 0, "reason": ""}
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	var cost: int = maxi(180000, int(round(220000.0 * ops_m / 10000.0)) * 10000)
	var has_ace: bool = false
	for op in state.own_products:
		if int(op.get("weighted_score", 0)) >= 82:
			has_ace = true
			break
	var era_ok: bool = state.year >= 1995 or state.ipo_completed
	var qual_ok: bool = has_ace or state.reputation >= 65 or state.ipo_completed
	var last_t: int = int(state.mission_used_turns.get("last_summit_turn", -99))
	var cd_left: int = maxi(0, 12 - (state.turn_index - last_t))
	var hosted: int = int(state.mission_used_turns.get("summits_hosted", 0))
	var active_rivals: int = RivalAiSim.active_rivals(state).size()
	var est_dues: int = int(round(float(cost) * clampf(0.18 + float(mini(12, active_rivals)) * 0.015 + float(state.reputation) * 0.0012, 0.18, 0.45) / 5000.0)) * 5000
	var reason: String = ""
	if not era_ok:
		reason = "需进入 1995 年后或完成 IPO 上市"
	elif not qual_ok:
		reason = "需拥有 ≥82 分王牌自研产品或声望达到 65"
	elif cd_left > 0:
		reason = "年度峰会冷却中（还需 %d 个月）" % cd_left
	elif state.cash < cost:
		reason = "主办经费需 %s，现金不足" % ThemeFactory.fmt_compact_money(cost)
	return {
		"unlocked": era_ok,
		"qualified": qual_ok,
		"can_host": era_ok and qual_ok and cd_left == 0 and state.cash >= cost,
		"cost": cost,
		"est_dues": est_dues,
		"cd_left": cd_left,
		"hosted_count": hosted,
		"reason": reason,
	}


static func host_industry_summit(state: GameState) -> Dictionary:
	var info: Dictionary = industry_summit_info(state)
	if not bool(info["unlocked"]) or not bool(info["qualified"]) or int(info["cd_left"]) > 0:
		return {"ok": false, "msg": "暂无法主办行业标准峰会：%s。" % String(info["reason"])}
	var cost: int = int(info["cost"])
	if state.cash < cost:
		return {"ok": false, "msg": "主办行业标准峰会需经费 ¥%d，现金不足。" % cost}
	var dues: int = int(info["est_dues"])
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	state.cash += dues
	state.total_revenue += dues
	state.record_ledger("other_operating_rev", dues)
	state.mission_used_turns["last_summit_turn"] = state.turn_index
	var hosted: int = int(state.mission_used_turns.get("summits_hosted", 0)) + 1
	state.mission_used_turns["summits_hosted"] = hosted
	var rd_sum_res: Dictionary = state.add_rd_bonus(0.03)
	var rd_gain: float = maxf(0.0, float(rd_sum_res.get("added", 0.0)))
	var prev_sl_s: float = state.sales_bonus
	var sl_gain: float = 0.025 if state.sales_bonus < 0.85 else 0.01
	state.sales_bonus = minf(GameState.SALES_BONUS_CAP, state.sales_bonus + sl_gain)
	var sl_real: float = maxf(0.0, state.sales_bonus - prev_sl_s)
	state.add_reputation(8)
	state.temp_sales_boost = maxf(state.temp_sales_boost, 0.20)
	state.temp_sales_months = maxi(state.temp_sales_months, 3)
	for m in state.staff:
		m["loyalty"] = mini(100, int(m.get("loyalty", 80)) + 6)
	for op in state.own_products:
		op["awareness"] = snappedf(minf(100.0, float(op.get("awareness", 45.0)) + 15.0), 0.5)
	state.add_chronicle("行业标准", "成功主办第 %d 届【%s 中关村技术标准与生态大会】，确立行业话语权！" % [hosted, state.company_name])
	var sum_ed: Dictionary = {
		"issue_no": state.turn_index + 1,
		"year": state.year,
		"date": state.date_string(),
		"era": state.era_label(),
		"headline": "生态定标！%s 主办第 %d 届中关村技术标准峰会引爆全城！" % [state.company_name, hosted],
		"lead_story": "来自海淀及全国的合作伙伴齐聚一堂，共签署生态标准共建协议；%s 现场收取联盟会费 %s，研发与渠道壁垒全面跃升。" % [state.company_name, ThemeFactory.fmt_compact_money(dues)],
		"market_board": [],
		"stock_board": [],
		"rival_news": ["行业标准峰会落幕：多家友商跟进兼容 %s 技术规范。" % state.company_name],
		"court_wire": [],
		"rival_site_count": state.rival_sites.size(),
		"rival_prod_count": state.rival_products.size(),
	}
	state.newspapers.insert(0, sum_ed)
	if state.newspapers.size() > 24:
		state.newspapers.resize(24)
	state.newspaper_unread = true
	return {
		"ok": true,
		"msg": "第 %d 届行业标准与生态大会圆满落幕！投入 %s / 回收联盟会费 %s，永久研发 +%d%% · 销量 +%.1f%% · 3月客流 +20%% · 声望 %s！" % [
			hosted,
			ThemeFactory.fmt_compact_money(cost),
			ThemeFactory.fmt_compact_money(dues),
			int(round(rd_gain * 100.0)),
			sl_real * 100.0,
			GameState.fmt_rep_delta(state.rep_last_delta),
		],
		"cost": cost,
		"dues": dues,
		"hosted": hosted,
	}
