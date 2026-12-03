class_name RivalrySim
extends RefCounted

const SHIELD_MONTHLY_FEE: int = 8000
const BEFRIEND_COST: int = 10000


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
	if state.cash < BEFRIEND_COST:
		return {"ok": false, "msg": "举办中关村行业茶话会与拜访公关需 ¥%d，现金不足。" % BEFRIEND_COST}
	for rv in state.rivals:
		if int(rv.get("id", -1)) != rival_id:
			continue
		if int(rv.get("found_year", 1984)) > state.year:
			return {"ok": false, "msg": "该企业尚未成立，暂不可拜访。"}
		if int(rv.get("relation", 0)) >= 80:
			return {"ok": false, "msg": "与【%s】已是铁杆战略盟友，无需重复公关。" % String(rv["name"])}
		state.cash -= BEFRIEND_COST
		var next_rel: int = clampi(int(rv.get("relation", 0)) + 32, -100, 100)
		rv["relation"] = next_rel
		state.reputation = mini(100, state.reputation + 2)
		var rsign: String = "+" if next_rel > 0 else ""
		return {"ok": true, "msg": "与【%s】掌门把酒言欢！双方关系提升至 %s%d（%s），大幅降低商战摩擦，声望 +2！" % [String(rv["name"]), rsign, next_rel, relation_label(next_rel)]}
	return {"ok": false, "msg": "未找到该友商。"}


static func toggle_legal_shield(state: GameState) -> Dictionary:
	if not ProgressionSim.is_unlocked(state, "espionage_law"):
		return {"ok": false, "msg": "知识产权法务防火墙将于 1987年03月【中关村版权暗战】后正式开放。"}
	state.legal_shield_active = not state.legal_shield_active
	if state.legal_shield_active:
		return {"ok": true, "msg": "已开启企业反间谍与法务防火墙（月维护费 ¥%d，大幅防御窃密与诉讼）。" % SHIELD_MONTHLY_FEE}
	return {"ok": true, "msg": "已关闭企业法务防火墙，下月停止扣费。"}


static func run_spy_operation(state: GameState, data: DataLoader, op_type: String, rng: RandomNumberGenerator) -> Dictionary:
	if int(state.spy_last_turn_by_op.get(op_type, -99)) == state.turn_index:
		return {"ok": false, "msg": "本月已执行过该商战情报行动，请推进下月后再派人手！"}
	if op_type == "market_intel":
		if not ProgressionSim.is_unlocked(state, "rivalry"):
			return {"ok": false, "msg": "行业情报渠道将于 1985年04月【海淀企业家茶话会】后开放。"}
		var cost: int = 8000
		if state.cash < cost:
			return {"ok": false, "msg": "商业情报刺探需 ¥%d，现金不足。" % cost}
		state.cash -= cost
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
		var cost2: int = 24000
		if state.cash < cost2:
			return {"ok": false, "msg": "逆向技术情报行动需 ¥%d，现金不足。" % cost2}
		state.cash -= cost2
		state.spy_ops_done += 1
		state.spy_last_turn_by_op[op_type] = state.turn_index
		var proj: Dictionary = state.active_projects[0]
		proj["progress"] = minf(98.0, float(proj.get("progress", 0.0)) + 28.0)
		var caught_prob: float = 0.12 if state.legal_shield_active else 0.24
		if rng.randf() < caught_prob:
			state.reputation = maxi(0, state.reputation - 8)
			_spawn_lawsuit(state, "defense", "友商联合法务部", "商业技术秘密纠纷", 65000)
			return {"ok": true, "msg": "【%s】研发进度飙升 +28%%，但行动暴露！声望 -8 并收到友商法院传票，请尽快在法务区应诉。" % String(proj["name"])}
		var txt2: String = "%s 机密：成功获取友商架构参考，【%s】研发进度跃升 +28%%！" % [state.date_string(), String(proj["name"])]
		state.intel_reports.insert(0, {"date": state.date_string(), "kind": "技术情报", "text": txt2})
		if state.intel_reports.size() > 8:
			state.intel_reports.resize(8)
		return {"ok": true, "msg": txt2}

	if op_type == "poach_infiltrate":
		if not ProgressionSim.is_unlocked(state, "espionage_law"):
			return {"ok": false, "msg": "友商高管猎头渗透将于 1987年03月【中关村版权暗战】后解锁。"}
		var cost3: int = 16000
		if state.cash < cost3:
			return {"ok": false, "msg": "定向挖角渗透需 ¥%d，现金不足。" % cost3}
		var locked: Array = []
		for t in data.talents:
			var tid: int = int(t["id"])
			if int(t.get("appear_year", 1984)) <= state.year and not bool(t.get("free_agent", true)) and not state.hired_talent_ids.has(str(tid)) and not state.poach_discount_ids.has(str(tid)):
				locked.append(t)
		if locked.is_empty():
			return {"ok": false, "msg": "暂无可渗透的友商在职高管。"}
		state.cash -= cost3
		state.spy_ops_done += 1
		state.spy_last_turn_by_op[op_type] = state.turn_index
		var target: Dictionary = locked[rng.randi_range(0, mini(5, locked.size() - 1))]
		state.poach_discount_ids[str(int(target["id"]))] = true
		var txt3: String = "%s 猎头线报：已成功接洽友商高管【%s】，其挖角签约费直降 50%%！" % [state.date_string(), String(target["name"])]
		state.intel_reports.insert(0, {"date": state.date_string(), "kind": "猎头渗透", "text": txt3})
		if state.intel_reports.size() > 8:
			state.intel_reports.resize(8)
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
			state.active_lawsuits.remove_at(i)
			if kind == "plaintiff":
				var got: int = int(round(float(claim) * 0.48))
				state.cash += got
				state.lawsuits_won += 1
				state.reputation = mini(100, state.reputation + 2)
				return {"ok": true, "msg": "与 %s 庭外和解，快速收回版权授权费 ¥%d！" % [opp, got]}
			else:
				var pay: int = int(round(float(claim) * 0.55))
				state.cash -= pay
				return {"ok": true, "msg": "与 %s 达成庭外和解，赔付 ¥%d 结案止损。" % [opp, pay]}

		# 聘请金牌律师强硬开庭（必须先校验现金，禁止现金不足时删案！）
		var lawyer_fee: int = 12000
		if state.cash < lawyer_fee:
			return {"ok": false, "msg": "聘请金牌律师团诉讼费需 ¥%d，现金不足。" % lawyer_fee}
		state.active_lawsuits.remove_at(i)
		state.cash -= lawyer_fee
		var win_rate: float = 0.62 + (0.22 if state.legal_shield_active else 0.0) + clampf(float(state.reputation) / 400.0, 0.0, 0.14)
		var won: bool = rng.randf() < win_rate
		if kind == "plaintiff":
			if won:
				state.cash += claim
				state.lawsuits_won += 1
				state.reputation = mini(100, state.reputation + 6)
				return {"ok": true, "msg": "海淀法院一审胜诉！%s 须赔偿我方侵权损失 ¥%d，行业声望 +6！" % [opp, claim]}
			return {"ok": true, "msg": "因取证不足未能全额获赔，但震慑了 %s（律师费 ¥%d）。" % [opp, lawyer_fee]}
		else:
			if won:
				state.lawsuits_won += 1
				state.reputation = mini(100, state.reputation + 4)
				return {"ok": true, "msg": "金牌律师抗辩大获全胜！驳回 %s 全部诉讼请求，免赔结案！" % opp}
			state.cash -= claim
			state.reputation = maxi(0, state.reputation - 4)
			return {"ok": true, "msg": "败诉赔付 %s ¥%d（已从现金扣除），建议开启企业法务防火墙。" % [opp, claim]}
	return {"ok": false, "msg": "案件已结案。"}


static func settle_monthly_rivalry(state: GameState, rng: RandomNumberGenerator, events: Array) -> int:
	var shield_cost: int = SHIELD_MONTHLY_FEE if state.legal_shield_active else 0
	if shield_cost > 0:
		state.cash -= shield_cost

	# 处理过期未应诉案件（自动判赔）
	var kept: Array = []
	for lw in state.active_lawsuits:
		var left: int = int(lw.get("months_left", 2)) - 1
		if left <= 0:
			if String(lw.get("kind", "")) == "defense":
				var pen: int = int(lw.get("claim_amount", 50000))
				state.cash -= pen
				events.append({"type": "lawsuit_alert", "room": "boss", "title": "缺席败诉", "text": "未及时应诉 %s，自动强制划扣赔偿 ¥%d！" % [String(lw["opponent"]), pen]})
		else:
			lw["months_left"] = left
			kept.append(lw)
	state.active_lawsuits = kept

	if not ProgressionSim.is_unlocked(state, "espionage_law"):
		return shield_cost

	# 偶发知识产权维权商机（我方有高分自研产品时，友商盗版山寨 -> 起诉赢大钱！）
	var active_rvs: Array = RivalAiSim.active_rivals(state)
	if state.active_lawsuits.size() < 2 and not state.own_products.is_empty() and rng.randf() < 0.08:
		var top_p: Dictionary = state.own_products[rng.randi_range(0, state.own_products.size() - 1)]
		if int(top_p.get("weighted_score", 0)) >= 72:
			var rv_name: String = String(active_rvs[rng.randi_range(0, active_rvs.size() - 1)]["name"]) if not active_rvs.is_empty() else "中关村某科技公司"
			var fair_law_p: int = mini(int(top_p.get("sell_price", 800)), int(round(float(int(top_p.get("base_price", top_p.get("sell_price", 800)))) * 1.35)))
			var claim_v: int = maxi(45000, fair_law_p * 55)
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
			state.cash += 18000
			events.append({"type": "spy_blocked", "room": "mgmt", "title": "拦截商业间谍", "text": "企业法务防火墙截获%s窃密企图，反获赔偿 ¥18,000！" % attacker_name})
		elif not state.active_projects.is_empty():
			var pr: Dictionary = state.active_projects[0]
			pr["progress"] = maxf(5.0, float(pr.get("progress", 20.0)) - 12.0)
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
