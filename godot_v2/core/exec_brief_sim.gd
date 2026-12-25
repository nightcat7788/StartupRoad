class_name ExecBriefSim
extends RefCounted

# 每席每月只处理一次事务。授权绑定在任者，交接时由玩家重新决定。

const ROLE_ORDER: Array[String] = ["cto", "coo", "cfo"]
const ROLE_TITLES: Dictionary = {
	"cto": "CTO · 首席技术官",
	"coo": "COO · 首席运营官",
	"cfo": "CFO · 首席财务官",
}
const DELEGATION_SCOPE := {
	"cto": "主力项目加急、隐患封测和上市后修补，不代立项。",
	"coo": "按托管名额补货、续签热销代理，跳过清仓品，不改价。",
	"cfo": "用余款偿还有息债务，或给低忠诚员工发一次性奖金。",
}


static func has_any_executive(state: GameState) -> bool:
	if state == null:
		return false
	for rk in ROLE_ORDER:
		if not TalentSim.executive_member(state, rk).is_empty():
			return true
	return false


static func is_acted(state: GameState, role_key: String) -> bool:
	if state == null:
		return false
	return int(state.exec_brief_acted.get(role_key, -99)) == state.turn_index


static func _grants(state: GameState) -> Dictionary:
	var grants: Variant = state.executive_office.get("delegation")
	return grants if grants is Dictionary else {}


static func is_delegated(state: GameState, role: String) -> bool:
	if state == null or not DELEGATION_SCOPE.has(role):
		return false
	var grant: Variant = _grants(state).get(role)
	if not grant is Dictionary:
		return false
	var holder := TalentSim.executive_member(state, role)
	return not holder.is_empty() and grant.get("holder") == holder["id"]


static func revoke_delegation(state: GameState, role: String) -> void:
	_grants(state).erase(role)


static func set_delegated(state: GameState, role: String, enabled: bool) -> Dictionary:
	if state == null or not DELEGATION_SCOPE.has(role):
		return {"ok": false, "msg": "高管席位无效。"}
	if not enabled:
		revoke_delegation(state, role)
		return {"ok": true, "msg": "%s 已改为手动审批。" % role.to_upper()}
	var holder := TalentSim.executive_member(state, role)
	if holder.is_empty():
		return {"ok": false, "msg": "请先任命该席高管。"}
	if not is_delegated(state, role):
		var grants := _grants(state)
		grants[role] = {"holder": holder["id"]}
		state.executive_office["delegation"] = grants
	return {"ok": true, "msg": "已授权 %s，每月结算时自动处理，可随时收回。" % role.to_upper()}


static func delegation_info(state: GameState, role: String) -> Dictionary:
	var last := ""
	if is_delegated(state, role):
		last = str(_grants(state)[role].get("last", "本月已批示，下月开始代办。" if is_acted(state, role) else "本月结算时开始代办。"))
	return {"scope": DELEGATION_SCOPE.get(role, ""), "last": last}


static func has_pending_brief(state: GameState, data: DataLoader) -> bool:
	if state == null or data == null:
		return false
	for brief in build_briefs(state, data):
		if not brief.acted and brief.actionable:
			return true
	return false


static func mandate_recommendation(state: GameState, data: DataLoader) -> Dictionary:
	return V38StrategySim.recommend_mandate(state, data)


static func build_briefs(state: GameState, data: DataLoader) -> Array:
	var out: Array = []
	if state == null or data == null:
		return out
	var rec_m: Dictionary = mandate_recommendation(state, data)
	var rec_speaker: String = String(rec_m.get("speaker", "")).to_lower()
	for rk in ROLE_ORDER:
		var m: Dictionary = TalentSim.executive_member(state, rk)
		if m.is_empty():
			continue
		var fit: Dictionary = TalentSim.executive_fit_info(m, rk)
		var delegated := is_delegated(state, rk)
		var base: Dictionary = {
			"role": rk,
			"role_title": String(ROLE_TITLES.get(rk, rk.to_upper())),
			"member": m,
			"member_name": String(m.get("name", "")),
			"fit_label": "专长契合" if fit.matched else "跨界暂代",
			"fit_pct": roundi(float(fit.scale) * 100.0),
			"acted": is_acted(state, rk),
			"cost": 0,
			"delegated": delegated,
			"actionable": not delegated,
			"can_afford": true,
			"cta": "采纳执行",
			"tag": "常规巡检",
			"mandate_hint": String(rec_m.get("reason", "")) if rk == rec_speaker else "",
			"mandate_rec_id": String(rec_m.get("id", "balanced")) if rk == rec_speaker else "",
		}
		match rk:
			"cto":
				_fill_cto_brief(base, state)
			"coo":
				_fill_coo_brief(base, state, data)
			"cfo":
				_fill_cfo_brief(base, state, data)
		out.append(base)
	return out


static func _fill_cto_brief(b: Dictionary, state: GameState) -> void:
	var ops_m: float = EstateSim.era_ops_mult(state.year)
	if not state.active_projects.is_empty():
		var proj: Dictionary = OperationsSim.primary_project(state)
		var pnm: String = String(proj.get("name", "主力研发项目"))
		var fee: int = maxi(8000, int(round(16000.0 * ops_m / 1000.0)) * 1000)
		b["kind"] = "cto_sprint"
		b["title"] = "主力项目加急冲刺 · %s" % pnm
		var gain := minf(12.0, 98.0 - float(proj.get("progress", 0.0)))
		if gain <= 0:
			b["desc"] = "《%s》正在收尾，无需加急。" % pnm
			b["actionable"] = false
			return
		b["desc"] = "投入 %s，立即推动《%s》进度 +%.1f%%。" % [ThemeFactory.fmt_compact_money(fee), pnm, gain]
		b["cost"] = fee
		b["can_afford"] = state.cash >= fee
		b["cta"] = "批准加急 · %s" % ThemeFactory.fmt_compact_money(fee)
		b["tag"] = "研发攻坚"
		return
	var risky: Dictionary = {}
	for op_v in state.own_products:
		var op: Dictionary = op_v as Dictionary
		if not bool(op.get("obsolete", false)) and int(op.get("bug_risk", 0)) >= 10:
			if risky.is_empty() or int(op.get("bug_risk", 0)) > int(risky.get("bug_risk", 0)):
				risky = op
	if not risky.is_empty():
		var fee_q: int = maxi(5000, int(round(10000.0 * ops_m / 1000.0)) * 1000)
		b["kind"] = "cto_qa"
		b["title"] = "紧急品质修补 · %s" % String(risky.get("name", "在售产品"))
		b["desc"] = "投入 %s 派遣核心工程师紧急排雷，将该产品故障风险减半（当前 %d%%），护住市场口碑。" % [ThemeFactory.fmt_compact_money(fee_q), int(risky.get("bug_risk", 0))]
		b["cost"] = fee_q
		b["can_afford"] = state.cash >= fee_q
		b["cta"] = "批准修补 · %s" % ThemeFactory.fmt_compact_money(fee_q)
		b["tag"] = "品质排雷"
		b["target_prod_id"] = int(risky.get("id", -1))
		return
	b["kind"] = "cto_patrol"
	b["title"] = "技术架构巡检与人才带教"
	b["desc"] = "本月无紧急研发瓶颈，CTO 将例行复盘技术路线，为研发室带教提振 +1 士气并保持产出稳定。"
	b["cost"] = 0
	b["cta"] = "确认巡检"
	b["tag"] = "常规巡检"


static func _fill_coo_brief(b: Dictionary, state: GameState, data: DataLoader) -> void:
	var plan: Dictionary = MarketSim.bulk_restock_plan(state, false, data)
	var low_cnt: int = int(plan.get("count", 0))
	var plan_cost: int = int(plan.get("total_cost", 0))
	if low_cnt > 0 and state.auto_restock_active():
		var auto_plan := MarketSim.bulk_restock_plan(state, true, data)
		var covered := true
		for item in plan["items"]:
			var key := "%s:%d" % [item["kind"], item["id"]]
			if auto_plan["status"].get(key, "unavailable") != "":
				covered = false
				break
		if covered:
			low_cnt = 0
	if low_cnt > 0:
		b["kind"] = "coo_restock"
		b["title"] = "一键补齐低库存（%d 款告急）" % low_cnt
		b["desc"] = "复用卖场批量补货方案（总计 %s），优先稳住畅销货架不断货，保住渠道转化。" % ThemeFactory.fmt_compact_money(plan_cost)
		b["cost"] = plan_cost
		b["can_afford"] = state.cash >= plan_cost
		b["cta"] = "一键补货 · %s" % ThemeFactory.fmt_compact_money(plan_cost)
		b["tag"] = "保供稳销"
		return
	var attn: Dictionary = MarketSim.agency_attention_summary(state, data)
	var exp_n: int = int(attn.get("expiring_count", 0))
	var exp_fee: int = int(attn.get("expiring_renew_cost", 0))
	if exp_n > 0:
		b["kind"] = "coo_renew"
		b["title"] = "一键续约临期代理（%d 款）" % exp_n
		b["desc"] = "批量续约即将到期的热销代理合约（合计 %s），避免下月货架突然空窗断流。" % ThemeFactory.fmt_compact_money(exp_fee)
		b["cost"] = exp_fee
		b["can_afford"] = state.cash >= exp_fee
		b["cta"] = "批量续约 · %s" % ThemeFactory.fmt_compact_money(exp_fee)
		b["tag"] = "渠道续约"
		return
	b["kind"] = "coo_price"
	if state.own_products.is_empty() and state.agencies.is_empty():
		b["actionable"] = false
		b["desc"] = "货架上还没有商品，暂时无需补货或调价。"
		return
	b["title"] = "全货架价格智能校准"
	b["desc"] = "COO 建议按市场弹性一键将全货架调至建议零售价，稳住毛利率。"
	b["cost"] = 0
	b["cta"] = "应用建议价"
	b["tag"] = "定价优化"


static func _fill_cfo_brief(b: Dictionary, state: GameState, data: DataLoader) -> void:
	var fixed_est: int = TurnEngine.estimate_monthly_fixed_cost(state, data)
	if state.debt > 0 and state.cash >= maxi(50000, fixed_est * 4):
		var pay_amt: int = mini(state.debt, mini(int(round(float(state.debt) * 0.20)), maxi(0, state.cash - fixed_est * 3)))
		if pay_amt >= 5000:
			var save_i: int = state.debt_interest() - state.debt_interest(maxi(0, state.debt - pay_amt))
			b["kind"] = "cfo_repay"
			b["title"] = "盈余现金稳健减债（还 %s）" % ThemeFactory.fmt_compact_money(pay_amt)
			b["desc"] = "在保留 3 个月安全垫前提下提前归还 20%% 负债，预计每月少付利息约 %s。" % ThemeFactory.fmt_compact_money(save_i)
			b["cost"] = pay_amt
			b["pay_amt"] = pay_amt
			b["can_afford"] = state.cash >= pay_amt
			b["cta"] = "批准还贷 · %s" % ThemeFactory.fmt_compact_money(pay_amt)
			b["tag"] = "降息减债"
			return
	var low_m: Dictionary = {}
	for m_v in state.staff:
		var md: Dictionary = m_v as Dictionary
		if int(md.get("loyalty", 80)) < 65:
			if low_m.is_empty() or int(md.get("loyalty", 80)) < int(low_m.get("loyalty", 80)):
				low_m = md
	if not low_m.is_empty():
		var bonus: int = maxi(2000, int(round(float(TalentSim.effective_monthly_salary(state, low_m)) * 1.2 / 100.0)) * 100)
		b["kind"] = "cfo_retain"
		b["title"] = "关键员工稳薪留才 · %s" % String(low_m.get("name", "骨干"))
		b["desc"] = "检测到【%s】忠诚度偏低（%d），建议发放稳岗奖金 %s，立刻提升忠诚 +12 防挖角。" % [String(low_m.get("name", "骨干")), int(low_m.get("loyalty", 60)), ThemeFactory.fmt_compact_money(bonus)]
		b["cost"] = bonus
		b["target_staff_id"] = int(low_m.get("id", -1))
		b["can_afford"] = state.cash >= bonus
		b["cta"] = "发放奖金 · %s" % ThemeFactory.fmt_compact_money(bonus)
		b["tag"] = "留才风控"
		return
	var runway: int = int(floor(float(maxi(0, state.cash)) / float(maxi(1, fixed_est)))) if fixed_est > 0 else 99
	b["kind"] = "cfo_audit"
	b["title"] = "月度现金流与资产负债体检"
	b["desc"] = "现金可覆盖约 %d 个月固定开支，负债 %s。%s" % [mini(99, runway), ThemeFactory.fmt_compact_money(state.debt), "建议优先回笼资金。" if runway < 3 else "本月没有待批支出。"]
	b["actionable"] = false
	b["cost"] = 0
	b["tag"] = "风控体检"


static func execute_brief(state: GameState, data: DataLoader, role_key: String) -> Dictionary:
	if state == null or data == null:
		return {"ok": false, "msg": "状态未就绪。"}
	if is_delegated(state, role_key):
		return {"ok": false, "msg": "该席已授权，收回授权后可手动审批。"}
	if is_acted(state, role_key):
		return {"ok": false, "msg": "本月已处理该高管建言。"}
	var target: Dictionary = {}
	for b_v in build_briefs(state, data):
		var bd: Dictionary = b_v as Dictionary
		if String(bd.get("role", "")) == role_key:
			target = bd
			break
	if target.is_empty():
		return {"ok": false, "msg": "该高管席位当前空缺。"}
	if not target.actionable:
		return {"ok": false, "msg": "本月无需审批。"}
	if not bool(target.get("can_afford", true)):
		return {"ok": false, "msg": "现金不足（需 %s），暂无法执行该高管建言。" % ThemeFactory.fmt_compact_money(int(target.get("cost", 0)))}
	return _apply_brief(state, data, role_key, target)


static func _apply_brief(state: GameState, data: DataLoader, role_key: String, target: Dictionary) -> Dictionary:
	var kind: String = String(target.get("kind", ""))
	var res: Dictionary = {"ok": false, "msg": "暂无可执行建言。"}
	match kind:
		"cto_sprint":
			var fee: int = int(target.get("cost", 0))
			if state.cash < fee:
				return {"ok": false, "msg": "现金不足，无法批准研发加急（需 %s）。" % ThemeFactory.fmt_compact_money(fee)}
			if state.active_projects.is_empty():
				return {"ok": false, "msg": "当前无在研项目。"}
			var proj: Dictionary = OperationsSim.primary_project(state)
			var gain := minf(12.0, 98.0 - float(proj.get("progress", 0.0)))
			if gain <= 0:
				return {"ok": false, "msg": "项目已进入收尾阶段，无需加急。"}
			state.cash -= fee
			state.record_ledger("operating_expense", fee)
			proj["progress"] = float(proj.get("progress", 0.0)) + gain
			res = {"ok": true, "msg": "已批准 CTO 加急攻坚，【%s】研发进度 +%.1f%%。" % [String(proj.get("name", "项目")), gain]}
		"cto_qa":
			var fee_q: int = int(target.get("cost", 0))
			if state.cash < fee_q:
				return {"ok": false, "msg": "现金不足，无法批准紧急修补。"}
			var pid_q: int = int(target.get("target_prod_id", -1))
			for op_v in state.own_products:
				var op: Dictionary = op_v as Dictionary
				if int(op.get("id", -1)) == pid_q:
					state.cash -= fee_q
					state.record_ledger("operating_expense", fee_q)
					var before_r: int = int(op.get("bug_risk", 0))
					op["bug_risk"] = int(floor(float(before_r) * 0.5))
					res = {"ok": true, "msg": "CTO 排雷完成：【%s】故障风险 %d%% → %d%%！" % [String(op.get("name", "")), before_r, int(op["bug_risk"])]}
					break
		"cto_patrol":
			var boosted: bool = false
			for m_v in state.staff:
				var md: Dictionary = m_v as Dictionary
				if String(md.get("room", "")) == "lab":
					md["loyalty"] = mini(100, int(md.get("loyalty", 75)) + 1)
					boosted = true
			res = {"ok": true, "msg": "CTO 已完成月度技术巡检%s。" % ("，研发团队士气 +1" if boosted else "")}
		"coo_restock":
			res = MarketSim.execute_bulk_restock(state, data)
		"coo_renew":
			res = MarketSim.renew_all_expiring_agencies(state, data)
		"coo_price":
			res = MarketSim.optimize_all_prices(state, data)
		"cfo_repay":
			res = TurnEngine.repay_debt(state, int(target.get("pay_amt", 0)))
		"cfo_retain":
			var bonus: int = int(target.get("cost", 0))
			if state.cash < bonus:
				return {"ok": false, "msg": "现金不足，无法发放稳岗奖金。"}
			var sid: int = int(target.get("target_staff_id", -1))
			for m_v in state.staff:
				var md: Dictionary = m_v as Dictionary
				if int(md.get("id", -1)) == sid:
					state.cash -= bonus
					state.record_ledger("operating_expense", bonus)
					md["loyalty"] = mini(100, int(md.get("loyalty", 60)) + 12)
					res = {"ok": true, "msg": "已发放稳岗奖金 %s，【%s】忠诚度 +12！" % [ThemeFactory.fmt_compact_money(bonus), String(md.get("name", ""))]}
					break
	if bool(res.get("ok", false)):
		state.exec_brief_acted[role_key] = state.turn_index
	return res


static func execute_all(state: GameState, data: DataLoader) -> Dictionary:
	var done_n: int = 0
	var skipped: Array[String] = []
	for b_v in build_briefs(state, data):
		var bd: Dictionary = b_v as Dictionary
		if bool(bd.get("acted", false)) or not bd.actionable:
			continue
		var rk: String = String(bd.get("role", ""))
		var r: Dictionary = execute_brief(state, data, rk)
		if bool(r.get("ok", false)):
			done_n += 1
		else:
			skipped.append(rk.to_upper())
	if done_n <= 0:
		return {"ok": false, "msg": "本月无更多可立即执行的高管建言%s。" % (("（跳过：%s）" % "/".join(skipped)) if not skipped.is_empty() else "")}
	return {"ok": true, "msg": "已一键采纳 %d 条高管建言%s！" % [done_n, ("（%s 资金不足跳过）" % "/".join(skipped)) if not skipped.is_empty() else ""]}


# 逐席按实时余额限额，支出由原业务接口记账。只记录最近一次结果，不添加待处理弹窗。
static func run_delegated(state: GameState, data: DataLoader, events: Array) -> void:
	var grants := _grants(state)
	if grants.is_empty() or state.bankrupt or state.completed_43_years:
		return
	var reserve := maxi(TurnEngine.estimate_monthly_fixed_cost(state, data) * 3, MarketSim._auto_ops_safe_reserve(state, data))
	for role in ROLE_ORDER:
		if not is_delegated(state, role):
			grants.erase(role)
			continue
		var grant: Dictionary = grants[role]
		if grant.get("turn", -1) == state.turn_index:
			continue
		grant["turn"] = state.turn_index
		var before := state.cash
		var budget := floori(float(maxi(0, before - reserve)) / 5.0)
		var report := "已手动批示，本月不重复执行。"
		if not is_acted(state, role):
			if budget <= 0:
				report = "预留运营资金后无余款，暂缓支出。"
			elif role == "coo":
				report = _delegate_supply(state, data, budget)
			else:
				report = _delegate_brief(state, data, role, budget)
		var spent := before - state.cash
		if spent > 0:
			state.exec_brief_acted[role] = state.turn_index
			report += " · 支出 %s" % ThemeFactory.fmt_money(spent)
			events.append({"type": "exec_delegated", "title": "%s 代办" % role.to_upper(), "room": "mgmt", "text": report, "amount": -spent})
		grant["last"] = "%s · %s" % [state.date_string(), report]


static func _delegate_brief(state: GameState, data: DataLoader, role: String, budget: int) -> String:
	var brief := {}
	var action: String
	if role == "cto":
		_fill_cto_brief(brief, state)
		if brief.kind == "cto_patrol":
			return "本月没有需要加急或修补的产品。"
		action = "修补在售产品隐患"
		if brief.kind == "cto_sprint":
			var proj := OperationsSim.primary_project(state)
			var progress := float(proj.get("progress", 0.0))
			var eta := OperationsSim.estimate_project_monthly_step(state, data, proj)
			if eta.step_pct <= 0.0:
				return "研发室暂无工程师，暂缓支出。"
			if progress >= 25.0 and progress < 99.0 and int(proj.get("bug_risk", 0)) >= 16 and int(proj.get("qa_passes", 0)) < 2:
				if OperationsSim.project_qa_cost(proj) > budget:
					return "封测费超出本月授权额度。"
				var qa := OperationsSim.run_project_qa(state, int(proj.id))
				return "【%s】封测后隐患 %d%%" % [proj.name, qa.bug_risk] if qa.ok else String(qa.msg)
			if int(proj.get("work_pace", 1)) == 0:
				return "按你的安排精雕打磨，暂不加急。"
			if progress > 86.0 or eta.months_left <= 1 or ceili((88.0 - progress) / float(eta.step_pct)) >= int(eta.months_left):
				return "预计加急收益有限，按计划开发。"
			action = "【%s】加急，进度 +12%%" % proj.name
	else:
		_fill_cfo_brief(brief, state, data)
		if brief.kind == "cfo_audit":
			return "完成现金流检查，无需干预。"
		if brief.kind == "cfo_repay":
			var pay := mini(budget, int(brief.pay_amt))
			if pay < 5000:
				return "可用预算不足 ¥5,000，暂缓提前还贷。"
			if state.debt_interest() <= state.debt_interest(state.debt - pay):
				return "当月还款不能节省利息，保留现金。"
			brief["pay_amt"] = pay
			brief["cost"] = pay
			action = "提前偿还有息负债"
		else:
			if state.auto_raise_active():
				return "全托管已负责稳岗，不另发奖金。"
			action = "发放稳岗奖金"
	if int(brief.cost) > budget:
		return "超过本月授权额度，暂缓支出。"
	var result := _apply_brief(state, data, role, brief)
	return action if result.ok else String(result.msg)


static func _delegate_supply(state: GameState, data: DataLoader, budget: int) -> String:
	if state.auto_renew_active() and state.auto_restock_active():
		return "卖场已托管补货和续约，不重复操作。"
	var actions := PackedStringArray()
	if not state.auto_renew_active():
		var managed: Dictionary = MarketSim.auto_ops_coverage(state)["keys"]
		var renewed := 0
		for ag in state.agencies:
			var pid := int(ag.get("pid", -1))
			var left := int(ag.get("months_left", 12))
			if left > 2 or left < 1 or not managed.has("ag:%d" % pid) or int(ag.get("flash_sale_months", 0)) > 0:
				continue
			if MarketSim.agency_restock_closed(state, data, ag):
				continue
			# 按上月销量和当前毛利估算，剩余可售期覆盖不了续约费就让合同自然到期。
			var window := mini(12, MarketSim._agency_sale_window(state, data, ag) - left)
			var margin := int(ag.get("sell_price", 0)) - int(ag.get("cost_price", 0))
			var fee := MarketSim.agency_renew_fee(data.catalog_by_pid.get(pid, {}), ag, state)
			if window <= 1 or margin * int(ag.get("last_month_sold", 0)) * window < fee or fee > budget:
				continue
			var res := MarketSim.renew_agency(state, data, pid)
			if res.ok:
				renewed += 1
				budget -= int(res.fee)
		if renewed > 0:
			actions.append("续约 %d 款" % renewed)
	if not state.auto_restock_active() and budget > 0:
		var plan := MarketSim.bulk_restock_plan(state, true, data, budget)
		var result := MarketSim._apply_restock_plan(state, plan)
		if int(result.count) > 0:
			actions.append("补货 %d 款" % result.count)
	if not actions.is_empty():
		return "、".join(actions)
	return "卖场已负责补货，无需另行续约。" if state.auto_restock_active() else "本月无额度内可执行的补货或续约。"
