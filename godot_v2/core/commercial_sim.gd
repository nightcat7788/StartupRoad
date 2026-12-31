class_name CommercialSim
extends RefCounted

# 商业现场与时代挑战：事件/剧本数据在 data/commercial_events.json、commercial_scenarios.json。
# 关键原则：展示用数据（数据文件）与执行用函数（现有 MarketSim/OperationsSim/TalentSim 等）共用一套语义，
# 预估直接调用现有成本、价格、进度和交付接口，避免「选项卡看着一个数、实际结算另一个数」。

const CHALLENGE_IDS: Array[String] = ["commercial_counter", "commercial_bubble", "commercial_supply"]
const EVENT_ORDER: Array[String] = ["stockout", "channel_price", "overstock", "rival_bid", "rd_delay", "staff_morale", "ad_roi", "distributor_due"]


static func is_challenge(state: GameState) -> bool:
	return state != null and String(state.scenario_id) in CHALLENGE_IDS


static func scenario_def(state: GameState, data: DataLoader) -> Dictionary:
	if not is_challenge(state):
		return {}
	for raw in data.commercial_scenarios:
		var sd: Dictionary = raw as Dictionary
		if String(sd.get("id", "")) == String(state.scenario_id):
			return sd
	return {"title": state.scenario_id, "subtitle": "", "goals": []}


static func _first_agency(state: GameState, max_stock: bool = false) -> Dictionary:
	var best: Dictionary = {}
	for raw in state.agencies:
		var ag: Dictionary = raw as Dictionary
		if best.is_empty():
			best = ag
		elif max_stock:
			if int(ag.get("stock", 0)) > int(best.get("stock", 0)):
				best = ag
		elif int(ag.get("stock", 0)) < int(best.get("stock", 0)):
			best = ag
	return best


static func _first_own(state: GameState, max_stock: bool = false) -> Dictionary:
	var best: Dictionary = {}
	for raw in state.own_products:
		var op: Dictionary = raw as Dictionary
		if bool(op.get("acquired_from_rival", false)):
			continue
		if best.is_empty():
			best = op
		elif max_stock:
			if int(op.get("stock", 0)) > int(best.get("stock", 0)):
				best = op
		elif int(op.get("stock", 0)) < int(best.get("stock", 0)):
			best = op
	return best


static func _first_project(state: GameState) -> Dictionary:
	return (state.active_projects[0] as Dictionary) if not state.active_projects.is_empty() else {}


static func _first_order(state: GameState) -> Dictionary:
	return (state.pending_orders[0] as Dictionary) if not state.pending_orders.is_empty() else {}


static func _first_low_staff(state: GameState) -> Dictionary:
	var lows: Array = TalentSim.low_loyalty_staff(state, 65)
	return (lows[0] as Dictionary) if not lows.is_empty() else {}


static func _eligible(kind: String, state: GameState, data: DataLoader) -> bool:
	match kind:
		"stockout":
			var a: Dictionary = _first_agency(state)
			var o: Dictionary = _first_own(state)
			return (not a.is_empty() and int(a.get("stock", 0)) < 35) or (not o.is_empty() and int(o.get("stock", 0)) < 60)
		"channel_price":
			return not state.agencies.is_empty()
		"overstock":
			var a2: Dictionary = _first_agency(state, true)
			var o2: Dictionary = _first_own(state, true)
			return (not a2.is_empty() and int(a2.get("stock", 0)) >= 70) or (not o2.is_empty() and int(o2.get("stock", 0)) >= 80)
		"rival_bid":
			return not state.rival_price_war.is_empty() and int(state.rival_price_war.get("months_left", 0)) > 0
		"rd_delay":
			for raw in state.active_projects:
				var p: Dictionary = raw as Dictionary
				if float(p.get("progress", 0.0)) < 90.0 and not bool(p.get("extra_funded", false)):
					return true
			return false
		"staff_morale":
			return not _first_low_staff(state).is_empty()
		"ad_roi":
			return state.company_ad_tier > 0 or not state.agencies.is_empty() or not state.own_products.is_empty()
		"distributor_due":
			return not state.pending_orders.is_empty()
	return false


static func _event_def(data: DataLoader, kind: String) -> Dictionary:
	for raw in data.commercial_events:
		var d: Dictionary = raw as Dictionary
		if String(d.get("kind", "")) == kind:
			return d
	return {}


static func _next_cycle(state: GameState) -> void:
	state.story_flags["commercial_cycle"] = int(state.story_flags.get("commercial_cycle", 0)) + 1


static func _event_desc(state: GameState, kind: String) -> String:
	var cash_s: String = ThemeFactory.fmt_compact_money(state.cash)
	match kind:
		"stockout":
			var a: Dictionary = _first_agency(state)
			var o: Dictionary = _first_own(state)
			if not a.is_empty():
				return "【%s】库存仅 %d 台，现金 %s。补货会占用现金，但缺货会让下月回款继续流失。" % [String(a.get("name", "代理产品")), int(a.get("stock", 0)), cash_s]
			if not o.is_empty():
				return "【%s】库存仅 %d 套，现金 %s。先保交付还是保留研发资金？" % [String(o.get("name", "自研产品")), int(o.get("stock", 0)), cash_s]
		"channel_price":
			var ag: Dictionary = _first_agency(state)
			return "【%s】渠道希望降价走量。当前售价 ¥%d、库存 %d 台，守价可能牺牲周转，降价会压缩单台毛利。" % [String(ag.get("name", "代理产品")), int(ag.get("sell_price", 0)), int(ag.get("stock", 0))]
		"overstock":
			var ag2: Dictionary = _first_agency(state, true)
			var op2: Dictionary = _first_own(state, true)
			var nm: String = String(ag2.get("name", op2.get("name", "产品")))
			var stk: int = int(ag2.get("stock", op2.get("stock", 0)))
			return "【%s】库存 %d 台，已明显超过近期销量。现金 %s，清仓回笼和等待行情各有代价。" % [nm, stk, cash_s]
		"rival_bid":
			var rw: Dictionary = state.rival_price_war
			return "【%s】正在针对【%s】发起价格战。你可以硬刚、用品牌护城河反击，或先观察一回合。" % [String(rw.get("rival_name", "友商")), String(rw.get("product_name", "主力产品"))]
		"rd_delay":
			var p: Dictionary = _first_project(state)
			return "【%s】研发进度 %.0f%%，追加经费可立刻推进 10%%，封测则优先降低品质隐患。现金 %s。" % [String(p.get("name", "在研项目")), float(p.get("progress", 0.0)), cash_s]
		"staff_morale":
			var m: Dictionary = _first_low_staff(state)
			return "【%s】忠诚 %d、情绪 %d，继续拖延会增加离职风险。加薪会提高月固定支出，但能换回团队稳定。" % [String(m.get("name", "核心员工")), int(m.get("loyalty", 0)), int(m.get("mood", 0))]
		"ad_roi":
			var info: Dictionary = MarketSim.company_ad_info(state, state.company_ad_tier)
			return "当前公司广宣「%s」，月费 ¥%d。库存与产品生命周期决定广告是助推还是浪费，升降档都先看清预算。" % [String(info.get("name", "未投放")), int(info.get("cost", 0))]
		"distributor_due":
			var od: Dictionary = _first_order(state)
			return "分销订单【%s】临近交付：%d 台、单价 ¥%d。立即回款能缓解现金压力，补货再交付则要承担新的采购支出。" % [String(od.get("product_key", "订单")), int(od.get("qty", 0)), int(od.get("unit_price", 0))]
	return "经营现场需要一个新的判断。"


static func _price_target(ag: Dictionary, op: Dictionary, factor: float) -> Dictionary:
	if not ag.is_empty():
		return {"pid": int(ag.get("pid", -1)), "price": int(round(float(int(ag.get("sell_price", 0))) * factor)), "name": String(ag.get("name", "代理产品")), "old": int(ag.get("sell_price", 0))}
	if not op.is_empty():
		return {"prod_id": int(op.get("id", -1)), "price": int(round(float(int(op.get("sell_price", 0))) * factor)), "name": String(op.get("name", "自研产品")), "old": int(op.get("sell_price", 0))}
	return {}


static func _restock_action(ag: Dictionary, op: Dictionary, state: GameState) -> Dictionary:
	var qty: int = 40 if not ag.is_empty() else 50
	var cost: int = 0
	if not ag.is_empty():
		cost = MarketSim.agency_restock_cost(state, ag, qty)
	elif not op.is_empty():
		cost = int(OperationsSim.restock_unit_cost(state, op).get("unit_cost", 0)) * qty
	return {"qty": qty, "cost": cost}


static func _build_choices(def: Dictionary, state: GameState, data: DataLoader) -> Array:
	var kind: String = String(def.get("kind", ""))
	var ag: Dictionary = _first_agency(state)
	var op: Dictionary = _first_own(state)
	if kind == "overstock":
		ag = _first_agency(state, true)
		op = _first_own(state, true)
	var target: Dictionary = _price_target(ag, op, 0.94 if kind != "overstock" else 0.90)
	var actions: Array = def.get("choices", []) as Array
	var out: Array = []
	for act_v in actions:
		var action: String = String(act_v)
		if action == "ad_down" and state.company_ad_tier <= 0:
			continue
		if action == "ad_up" and state.company_ad_tier >= 3:
			continue
		if action == "brand" and state.rival_price_war.is_empty() and state.company_ad_tier >= 3:
			continue
		var ch: Dictionary = {"action": action, "label": ""}
		match action:
			"restock":
				var rc: Dictionary = _restock_action(ag, op, state)
				ch["label"] = "补货 %d 台（预计 ¥%s）" % [int(rc.qty), ThemeFactory.fmt_compact_money(int(rc.cost))]
				if not ag.is_empty():
					ch["pid"] = int(ag.get("pid", -1))
				elif not op.is_empty():
					ch["prod_id"] = int(op.get("id", -1))
			"price_down":
				ch["label"] = "零售价 ¥%d → ¥%d（%s）" % [int(target.get("old", 0)), int(target.get("price", 0)), String(target.get("name", "产品"))]
				for k in ["pid", "prod_id", "price"]:
					if target.has(k):
						ch[k] = target[k]
			"clearance":
				if not ag.is_empty():
					ch["pid"] = int(ag.get("pid", -1))
					ch["label"] = "按进价 65 折清仓（回收 ¥%s）" % ThemeFactory.fmt_compact_money(int(ag.get("stock", 0)) * MarketSim.agency_salvage_unit(ag))
				elif not op.is_empty():
					ch["prod_id"] = int(op.get("id", -1))
					ch["label"] = "回收全部余货（预计 ¥%s）" % ThemeFactory.fmt_compact_money(int(op.get("stock", 0)) * maxi(1, int(round(float(int(op.get("unit_cost", 100))) * 0.5))))
			"brand":
				if not state.rival_price_war.is_empty():
					ch["strategy"] = "brand"
					var bcost: int = maxi(12000, int(round(16000.0 * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000)
					ch["label"] = "品牌护城河反击（费用 ¥%s）" % ThemeFactory.fmt_compact_money(bcost)
				else:
					ch["action"] = "ad_up"
					ch["tier"] = mini(3, state.company_ad_tier + 1)
					var bi: Dictionary = MarketSim.company_ad_info(state, int(ch["tier"]))
					ch["label"] = "公司广宣升至「%s」（月费 ¥%d）" % [String(bi.get("name", "广告")), int(bi.get("cost", 0))]
			"match":
				if not state.rival_price_war.is_empty():
					ch["strategy"] = "match"
					ch["label"] = "让利硬刚（未来 2 月全渠道 -5%%）"
				else:
					ch["action"] = "price_down"
					for k in ["pid", "prod_id", "price"]:
						if target.has(k):
							ch[k] = target[k]
					ch["label"] = "跟随调价 ¥%d → ¥%d（%s）" % [int(target.get("old", 0)), int(target.get("price", 0)), String(target.get("name", "产品"))]
			"rd_expedite":
				var p: Dictionary = _first_project(state)
				ch["proj_id"] = int(p.get("id", -1))
				var cost: int = maxi(4000, int(round(float(int(p.get("budget", 20000))) * 0.35 / 500.0)) * 500)
				ch["label"] = "追加研发攻坚经费 ¥%s（进度 +10%% · 品质 +3）" % ThemeFactory.fmt_compact_money(cost)
			"qa":
				var pq: Dictionary = _first_project(state)
				ch["proj_id"] = int(pq.get("id", -1))
				ch["label"] = "封测除虫（费用 %s · 品质隐患下降）" % ThemeFactory.fmt_compact_money(OperationsSim.project_qa_cost(pq))
			"salary_raise":
				var sm: Dictionary = _first_low_staff(state)
				ch["staff_id"] = int(sm.get("id", -1))
				var preview: Dictionary = TalentSim.salary_raise_preview(state, sm, 0.12)
				ch["label"] = "为【%s】加薪（月支出 +¥%d · 忠诚 +14）" % [String(sm.get("name", "核心员工")), int(preview.get("delta", 0))]
			"ad_up":
				ch["tier"] = mini(3, state.company_ad_tier + 1)
				var ai: Dictionary = MarketSim.company_ad_info(state, int(ch["tier"]))
				ch["label"] = "公司广宣升至「%s」（月费 ¥%d）" % [String(ai.get("name", "广告")), int(ai.get("cost", 0))]
			"ad_down":
				ch["tier"] = maxi(0, state.company_ad_tier - 1)
				var cur: Dictionary = MarketSim.company_ad_info(state, state.company_ad_tier)
				var nxt: Dictionary = MarketSim.company_ad_info(state, int(ch["tier"]))
				ch["label"] = "广宣降档（月省 %s）" % ThemeFactory.fmt_compact_money(maxi(0, int(cur.get("cost", 0)) - int(nxt.get("cost", 0))))
			"fulfill":
				var od: Dictionary = _first_order(state)
				ch["order_id"] = int(od.get("id", -1))
				ch["label"] = "立即交付订单（%s）" % String(od.get("product_key", "订单"))
			"restock_fulfill":
				var od2: Dictionary = _first_order(state)
				ch["order_id"] = int(od2.get("id", -1))
				var rp: Dictionary = MarketSim.order_fulfill_preview(state, od2)
				ch["label"] = "补货后交付（预计 ¥%s）" % ThemeFactory.fmt_compact_money(int(rp.get("restock_cost", 0)))
			"defer":
				ch["label"] = "暂缓处理（不产生费用）"
		if not String(ch.get("label", "")).is_empty():
			out.append(ch)
	return out


static func build_commercial_event(state: GameState, data: DataLoader) -> Dictionary:
	if state == null or state.pending_era_event.size() > 0 or state.pending_npc_event.size() > 0:
		return {}
	var cycle: int = int(state.story_flags.get("commercial_cycle", 0))
	for off in range(EVENT_ORDER.size()):
		var kind: String = EVENT_ORDER[(cycle + off) % EVENT_ORDER.size()]
		if not _eligible(kind, state, data):
			continue
		var def: Dictionary = _event_def(data, kind)
		if def.is_empty():
			continue
		var choices: Array = _build_choices(def, state, data)
		if choices.is_empty():
			continue
		var neutral_idx: int = 0
		for i in range(choices.size()):
			if String((choices[i] as Dictionary).get("action", "")) == "defer":
				neutral_idx = i
		return {
			"id": "commercial_%s_%d" % [kind, state.turn_index],
			"is_commercial": true,
			"commercial_kind": kind,
			"title": String(def.get("title", "商业现场")),
			"desc": _event_desc(state, kind),
			"year": state.year,
			"month": state.month,
			"neutral_idx": neutral_idx,
			"choices": choices,
		}
	return {}


static func pending_commercial(state: GameState) -> Dictionary:
	if state == null:
		return {}
	if bool(state.pending_era_event.get("is_commercial", false)):
		return state.pending_era_event
	var stored: Variant = state.story_flags.get("commercial_pending", {})
	return stored as Dictionary if stored is Dictionary else {}


static func open_commercial(state: GameState, on_open_panel: Callable) -> Dictionary:
	if state == null:
		return {"ok": false, "msg": "当前没有待处理的商业现场。"}
	# 商业现场是非阻断决策，不得覆盖主线时代事件或 NPC 强制对话。
	if (not state.pending_era_event.is_empty() and not bool(state.pending_era_event.get("is_commercial", false))) or not state.pending_npc_event.is_empty():
		return {"ok": false, "msg": "请先完成当前时代事件或员工对话。"}
	var ev: Dictionary = pending_commercial(state)
	if ev.is_empty():
		return {"ok": false, "msg": "当前没有待处理的商业现场。"}
	state.pending_era_event = ev
	on_open_panel.call("era_event")
	return {"ok": true}


static func apply_choice(state: GameState, choice_idx: int, data: DataLoader = null) -> Dictionary:
	if state == null or not bool(state.pending_era_event.get("is_commercial", false)):
		return {"ok": false, "msg": "当前没有待处理的商业现场。"}
	var choices: Array = state.pending_era_event.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false, "msg": "无效的商业现场选项。"}
	var ch: Dictionary = choices[choice_idx]
	var action: String = String(ch.get("action", ""))
	var res: Dictionary = {}
	match action:
		"defer":
			res = {"ok": true, "msg": "已暂缓处理本次商业现场，保留现金与经营节奏。"}
		"restock":
			if ch.has("pid"):
				res = MarketSim.restock_agency(state, int(ch.pid), int(ch.get("qty", 40)))
			elif ch.has("prod_id"):
				res = OperationsSim.restock_own_product(state, int(ch.prod_id), int(ch.get("qty", 50)))
		"price_down":
			if ch.has("pid"):
				res = MarketSim.set_agency_price(state, int(ch.pid), int(ch.get("price", 0)))
			elif ch.has("prod_id"):
				res = OperationsSim.set_own_product_price(state, int(ch.prod_id), int(ch.get("price", 0)))
		"clearance":
			if ch.has("pid"):
				res = MarketSim.clearance_liquidate_agency(state, int(ch.pid))
			elif ch.has("prod_id"):
				for raw in state.own_products:
					var op: Dictionary = raw as Dictionary
					if int(op.get("id", -1)) == int(ch.prod_id):
						var cash_back: int = OperationsSim.salvage_own_product_stock(state, op)
						res = {"ok": true, "msg": "已回收【%s】全部余货，返还 %s。" % [String(op.get("name", "自研产品")), ThemeFactory.fmt_compact_money(cash_back)]}
						break
		"brand":
			if not state.rival_price_war.is_empty():
				res = RivalrySim.counter_price_war(state, "brand")
			else:
				res = MarketSim.set_company_ad_tier(state, int(ch.get("tier", 0)))
		"match":
			if not state.rival_price_war.is_empty():
				res = RivalrySim.counter_price_war(state, "match")
			else:
				res = MarketSim.set_agency_price(state, int(ch.get("pid", -1)), int(ch.get("price", 0)))
		"rd_expedite":
			res = OperationsSim.inject_project_funding(state, int(ch.get("proj_id", -1)))
		"qa":
			res = OperationsSim.run_project_qa(state, int(ch.get("proj_id", -1)))
		"salary_raise":
			res = TalentSim.raise_salary(state, int(ch.get("staff_id", -1)), 0.12)
		"ad_up", "ad_down":
			res = MarketSim.set_company_ad_tier(state, int(ch.get("tier", 0)))
		"fulfill":
			res = MarketSim.fulfill_order(state, int(ch.get("order_id", -1)))
		"restock_fulfill":
			res = MarketSim.restock_and_fulfill_order(state, int(ch.get("order_id", -1)))
		_:
			res = {"ok": false, "msg": "该商业现场动作暂不支持。"}
	if not bool(res.get("ok", false)):
		return res
	# 只有真实执行成功才清现场；失败的现金/库存不足提示会保留卡片，允许换选项。
	_next_cycle(state)
	var msg: String = String(res.get("msg", "商业现场已处理。"))
	state.pending_era_event = {}
	state.story_flags.erase("commercial_pending")
	var log: Array = state.story_flags.get("commercial_log", []) as Array
	log.append("%s · %s" % [state.date_string(), msg])
	if log.size() > 8:
		log.remove_at(0)
	state.story_flags["commercial_log"] = log
	state.add_chronicle("商业现场", msg)
	var out: Dictionary = res.duplicate()
	out["ok"] = true
	out["msg"] = msg
	return out


static func tick_month(state: GameState, data: DataLoader, events: Array) -> void:
	if state == null:
		return
	# 挑战结算必须等本月经营汇总与连盈计数完成后再落档，避免末月结果少一个月。
	if state.bankrupt or state.completed_43_years:
		return
	if state.turn_index < 2 or state.turn_index % 3 != 2:
		return
	# 只挂到待处理商业现场，不占用 pending_era_event 的强制月结弹窗。
	# 玩家从 CommercialPanel 主动进入时才转入 pending_era_event，避免商业现场阻断正常推进。
	# 尚未处理的现场继续保留，不被下一张快照覆盖，避免丢失玩家正在权衡的决策。
	if not pending_commercial(state).is_empty():
		return
	var ev: Dictionary = build_commercial_event(state, data)
	if not ev.is_empty():
		state.story_flags["commercial_pending"] = ev
		events.append({"type": "commercial_event", "room": "market", "title": String(ev.get("title", "商业现场")), "text": String(ev.get("desc", ""))})


static func _goal_value(state: GameState, data: DataLoader, kind: String) -> float:
	match kind:
		"profit_streak":
			return float(state.profitable_streak_months)
		"own_products":
			return float(state.self_developed_product_count())
		"min_cash":
			return float(state.cash)
		"net_worth":
			return float(state.net_worth(data))
		"min_staff":
			return float(state.staff.size())
		"own_hardware":
			var n: int = 0
			for raw in state.own_products:
				var op: Dictionary = raw as Dictionary
				if String(op.get("kind", "software")) == "hardware" and not bool(op.get("acquired_from_rival", false)):
					n += 1
			return float(n)
		"factory_capacity":
			return float(EstateSim.total_factory_capacity(state))
		"export_nodes":
			# 多剧本预开的纯贸易通道不计作挑战成果；玩家主动开通或建成品牌/海外仓才计入。
			return float(state.overseas_markets.size())
		"supply_ready":
			return 1.0 if String(DomesticSimExt.supply_chain_pressure(state, 16).get("status", "normal")) in ["softened", "immune"] else 0.0
	return 0.0


static func scenario_goals(state: GameState, data: DataLoader) -> Array:
	var out: Array = []
	var sd: Dictionary = scenario_def(state, data)
	for raw in sd.get("goals", []) as Array:
		var g: Dictionary = raw as Dictionary
		var target: float = maxf(1.0, float(g.get("target", 1)))
		var kind: String = String(g.get("kind", ""))
		var value: float = _goal_value(state, data, kind)
		var ratio: float = clampf(value / target, 0.0, 1.0)
		var progress_text: String = "%d / %d" % [int(value), int(target)]
		match kind:
			"min_cash", "net_worth":
				progress_text = "%s / %s" % [ThemeFactory.fmt_compact_money(int(value)), ThemeFactory.fmt_compact_money(int(target))]
			"profit_streak":
				progress_text = "%d / %d 个月" % [int(value), int(target)]
			"own_products", "own_hardware":
				progress_text = "%d / %d 款" % [int(value), int(target)]
			"min_staff":
				progress_text = "%d / %d 人" % [int(value), int(target)]
			"factory_capacity":
				progress_text = "%d / %d 台/月" % [int(value), int(target)]
			"export_nodes":
				progress_text = "%d / %d 个节点" % [int(value), int(target)]
			"supply_ready":
				progress_text = "已达成" if value >= target else "未达成"
		out.append({
			"kind": kind,
			"label": String(g.get("label", "目标")),
			"target": target,
			"value": value,
			"done": value >= target,
			"ratio": ratio,
			"progress_text": progress_text,
		})
	return out


static func scenario_progress(state: GameState, data: DataLoader) -> Dictionary:
	var sd: Dictionary = scenario_def(state, data)
	var goals: Array = scenario_goals(state, data)
	var done_n: int = 0
	var ratio_sum: float = 0.0
	for g in goals:
		if bool(g.done):
			done_n += 1
		ratio_sum += float(g.ratio)
	var finished: bool = state.completed_43_years or state.bankrupt
	var won: bool = finished and not state.bankrupt and done_n == goals.size() and goals.size() > 0
	var ratio_avg: float = ratio_sum / float(maxi(1, goals.size()))
	var grade: String = "进行中"
	if state.bankrupt:
		grade = "F"
	elif finished:
		grade = "S" if won else ("A" if ratio_avg >= 0.75 else ("B" if ratio_avg >= 0.50 else "C"))
	var remaining_months: int = maxi(0, (int(sd.get("end_year", state.year)) - state.year) * 12 + (12 - state.month + 1))
	var result_text: String = "进行中 · 剩余 %d 月" % remaining_months if not finished else ("时代挑战达成 · %s级" % grade if won else "剧本收官 · %s级（%d/%d 项目标完成）" % [grade, done_n, goals.size()])
	return {
		"title": String(sd.get("title", "商业现场")),
		"subtitle": String(sd.get("subtitle", "")),
		"scenario_id": String(state.scenario_id),
		"goals": goals,
		"finished": finished,
		"won": won,
		"grade": grade,
		"result_text": result_text,
		"done_count": done_n,
	}


static func finalize_if_needed(state: GameState, data: DataLoader) -> void:
	if not is_challenge(state) or not (state.completed_43_years or state.bankrupt):
		return
	if state.story_flags.has("commercial_result"):
		return
	var result: Dictionary = scenario_progress(state, data)
	state.story_flags["commercial_result"] = result
	state.add_chronicle("时代挑战", String(result.get("result_text", "剧本收官")))
