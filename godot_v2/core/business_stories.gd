class_name BusinessStories
extends RefCounted

# 一次只留一封来信。按游戏月和实际经营情况选题，不消耗月结共用的随机序列。
const WINDOW := 3
const STORIES := {
	"school": {
		"title": "夜校的第一堂课", "text": "老同学林老师搬来两台旧电脑。“学生想跟真工程师学，你能派个人来吗？”",
		"bid": "承办实训", "goal": "开课时研发室至少有 1 人", "alt": "赞助机房",
		"win": "第一排的学生把程序跑通了。林老师寄来了全班的签名。", "loss": "开课那天没等到工程师，林老师只好改上理论课。",
		"reply": "机房挂上了公司的名字。林老师说，晚上也有学生来排队了。",
	},
	"expo": {
		"title": "空出的主展台", "text": "筹展的韩姐来电。“主展台空了一个，敢把《%s》的首发交给我吗？”",
		"bid": "押注首发", "goal": "这代自研新品已上市并在售", "alt": "请行家试用",
		"win": "韩姐把最后一张入场券留给了研发组，台下已经坐满了采购商。", "loss": "展会开幕时新品还没上架，主展台换了招牌。",
		"reply": "试用团送回一摞故障记录，研发组连夜修好了一批问题。",
	},
	"dealer": {
		"title": "末班货车", "text": "【%s】的老魏想包一条新货运线。“你敢保货量，我就把空车留给你。”",
		"bid": "包下专线", "goal": "该分销商累计新提货 %d 件", "alt": "合办推介会",
		"win": "老魏传来最后一张签收单，返程车上也排满了下一批货。", "loss": "老魏没凑够一车货，专线并回了普通班次。",
		"reply": "老魏把样品带进了沿线几个县城，第一拨店主已经记住了你的招牌。",
	},
	"counter": {
		"title": "隔壁的降价牌", "text": "隔壁又降价了。柜台小秦指着《%s》说，“咱们敢不敢当场演示，卖完再收摊？”",
		"bid": "办演示赛", "goal": "这款代理商品仍在售且再卖出 %d 件", "alt": "印试用手册",
		"win": "小秦的演示吸引了不少顾客。厂家拿走了现场录像，准备给其他店员上课。", "loss": "演示赛没达到厂家的销量要求，赞助落了空。",
		"reply": "小秦把顾客最常问的十个问题印成小册子，成了柜台的招牌。",
	},
	"service": {
		"title": "最后一批老用户", "text": "客户周工抱着《%s》的旧包装上门。“下一代再好，我们也想把这批用完。”",
		"bid": "承诺维护", "goal": "该版本仍在售，故障隐患不超过 5%", "alt": "办答疑日",
		"win": "周工发来感谢信。老用户不用连夜换系统了。", "loss": "验收时旧版已下架或隐患超标，周工找了别家。",
		"reply": "周工把答疑笔记传给同行，老产品又被人提起。",
	},
}


static func _draw(state: GameState, last: String) -> Dictionary:
	var pool := {"school": {}}
	var project := OperationsSim.primary_project(state)
	if int(project.get("id", -1)) >= 0 and float(project.get("progress", 0)) >= 35.0:
		pool["expo"] = project
	for d in state.distributors:
		if d.has("id") and int(d.get("last_month_sold", 0)) > 0:
			pool["dealer"] = d
			break
	for item in state.agencies:
		if item.has("pid") and int(item.get("months_left", 0)) >= 3 and not item.get("retired", false):
			pool["counter"] = item
			break
	for p in state.own_products:
		if p.has("id") and int(p.get("total_sold", 0)) > 0 and not p.get("obsolete", false):
			pool["service"] = p
			break
	pool.erase(last)
	if pool.is_empty():
		return {}
	var kind: String = pool.keys()[posmod(hash([state.rng_seed, state.turn_index]), pool.size())]
	var target: Dictionary = pool[kind]
	return {"kind": kind, "turn": state.turn_index, "name": target.get("name", ""),
		"key": str(target.id) if kind == "dealer" else str(int(target.get("pid" if kind == "counter" else "id", -1))),
		"quota": maxi(10, ceili(float(target.get("last_month_sold", 0)) * 1.75))}


static func _target(state: GameState, s: Dictionary) -> Dictionary:
	var key := str(s.get("key", ""))
	match s.kind:
		"expo":
			for p in state.active_projects:
				if str(int(p.get("id", -1))) == key:
					return p
			for p in state.own_products:
				if str(int(p.get("source_project_id", -1))) == key and not p.get("acquired_from_rival", false) and not p.get("obsolete", false):
					return p
		"dealer":
			for d in state.distributors:
				if str(d.get("id", "")) == key and int(d.get("joined_turn", 0)) <= int(s.turn):
					return d
		"counter":
			for item in state.agencies:
				if str(int(item.get("pid", -1))) == key and not item.get("retired", false):
					return item
		"service":
			for p in state.own_products:
				if str(int(p.get("id", -1))) == key and not p.get("obsolete", false):
					return p
	return {}


static func _fee(s: Dictionary) -> int:
	# 按发信年份锁价，存档不保存可篡改的奖金金额；2005+ 融合经济规模乘数防后期奖金脱节。
	var yr: int = 1984 + floori(float(s.turn) / 12.0)
	var mult: float = EstateSim.era_ops_mult(yr) if yr < 2005 else maxf(EstateSim.era_ops_mult(yr), EstateSim.era_economy_mult(yr) * 0.45)
	return roundi(10.0 * mult) * 100


static func _term(kind: String) -> int:
	return 3 if kind in ["expo", "service"] else 2


static func _goal(s: Dictionary) -> String:
	var goal: String = STORIES[s.kind].goal
	return goal % int(s.quota) if s.kind in ["dealer", "counter"] else goal


static func _success(state: GameState, s: Dictionary, target: Dictionary) -> bool:
	if s.kind == "school":
		return state.staff.any(func(m: Dictionary) -> bool: return m.get("room") == "lab")
	if target.is_empty():
		return false
	match s.kind:
		"expo": return not target.has("progress")
		"service": return int(target.get("bug_risk", 0)) <= 5
		_: return int(target.get("total_sold", 0)) - int(s.baseline) >= int(s.quota)


static func _finish(state: GameState, s: Dictionary, events: Array) -> void:
	var def: Dictionary = STORIES[s.kind]
	var target := _target(state, s)
	var amount := 0
	var result: String = def.reply
	if s.choice == "bid":
		if _success(state, s, target):
			amount = _fee(s) * 4
			state.cash += amount
			state.record_ledger("non_operating", amount)
			result = "%s 奖金 %s 已到账。" % [def.win, ThemeFactory.fmt_money(amount)]
		else:
			result = "%s 没有奖金，投入不退。" % def.loss
	elif s.kind in ["counter", "service", "expo"]:
		if target.is_empty():
			result = "合作对象已下架或撤项，活动未能办成，投入不退。"
		elif s.kind == "expo":
			var risk := int(target.get("bug_risk", 0))
			target["bug_risk"] = maxi(0, risk - 12)
			result += " 隐患 %d%% → %d%%。" % [risk, target.bug_risk]
		else:
			var old := float(target.get("awareness", 45.0))
			target["awareness"] = minf(100.0, old + 15.0)
			result += " 知名度 %.1f → %.1f。" % [old, target.awareness]
	else:
		state.add_reputation(2)
		result += " 声望 %s。" % GameState.fmt_rep_delta(state.rep_last_delta)
	s["result"] = result
	state.add_inbox_message("biz", "故事回音", def.title, result, "gold" if amount > 0 else "info")
	events.append({"type": "business_story", "title": def.title, "text": result, "amount": amount})


static func _current(state: GameState) -> Dictionary:
	var raw: Variant = state.executive_office.get("story")
	if not raw is Dictionary or not STORIES.has(raw.get("kind")):
		return {}
	var turn := GameState._safe_int(raw.get("turn"), -1, -1, state.turn_index)
	if turn < 0 or turn != raw.get("turn") or state.turn_index - turn > 7:
		return {}
	if raw.kind in ["dealer", "counter"] and GameState._safe_int(raw.get("quota"), -1, 10, 100000000) != raw.get("quota"):
		return {}
	if raw.has("choice"):
		var earliest := turn + _term(raw.kind)
		if raw.choice not in ["alt", "bid"] or GameState._safe_int(raw.get("due"), -1, earliest, earliest + WINDOW - 1) != raw.get("due"):
			return {}
		if GameState._safe_int(raw.get("baseline"), -1, 0, 1000000000000) != raw.get("baseline"):
			return {}
	if raw.has("result") and not raw.result is String:
		return {}
	return raw


static func step(state: GameState, data: DataLoader, events: Array) -> void:
	if state.bankrupt or state.completed_43_years or state.is_entering_endless():
		return
	var office := state.executive_office
	var s := _current(state)
	if not s.is_empty():
		if s.has("choice"):
			if state.turn_index >= int(s.due) and not s.has("result"):
				_finish(state, s, events)
			if state.turn_index < int(s.due) + 2:
				return
		elif state.turn_index < int(s.turn) + WINDOW:
			return
		office.erase("story")
	var first := (state.start_year - 1984) * 12 + 2
	if state.turn_index < GameState._safe_int(office.get("story_next"), first, first, 1000000):
		return
	if not state.endless_mode and state.turn_index + 5 > (TurnEngine.scenario_end_year(state) - 1984) * 12 + 11:
		return
	s = _draw(state, str(office.get("story_last", "")))
	office["story_next"] = state.turn_index + 7 + posmod(hash([state.turn_index, state.rng_seed, "delay"]), 3)
	if s.is_empty():
		return
	office["story_last"] = s.kind
	office["story"] = s
	var offer := view(state, data)
	if not offer.is_empty():
		state.add_inbox_message("biz", "商业来信", offer.title, offer.text + " " + offer.note, "info", "exec_brief", 0, "查看来信 →")


static func view(state: GameState, _data: DataLoader) -> Dictionary:
	var s := _current(state)
	if s.is_empty() or state.bankrupt or state.completed_43_years or state.is_entering_endless():
		return {}
	var def: Dictionary = STORIES[s.kind]
	var out := {"id": "%s_%d" % [s.kind, s.turn], "title": def.title, "text": "", "options": [], "note": ""}
	if s.has("result"):
		out.text = s.result
		out.note = "已结案 · 回信已存入收件箱"
		return out
	var fee := _fee(s)
	var months := _term(s.kind)
	var goal := _goal(s)
	var alt := "提升公司声望"
	if s.kind == "expo":
		alt = "研发或上市后隐患降低 12 个百分点"
	elif s.kind in ["counter", "service"]:
		alt = "商品知名度 +15"
	if s.has("choice"):
		var who := "" if s.kind == "school" else "【%s】" % s.get("name", "")
		out.text = who + ("%s · %s" % [def.bid, goal] if s.choice == "bid" else "%s · %s" % [def.alt, alt])
		if s.choice == "bid" and s.kind in ["dealer", "counter"]:
			var sold := int(_target(state, s).get("total_sold", 0)) - int(s.baseline)
			out.text += "（已完成 %d 件）" % maxi(0, sold)
		out.note = "%s来信告知结果" % TradeContracts.month_label(int(s.due))
		return out
	if state.turn_index >= int(s.turn) + WINDOW:
		return {}
	var target := _target(state, s)
	if s.kind != "school" and (target.is_empty() or (s.kind == "expo" and not target.has("progress"))):
		return {}
	out.text = def.text if s.kind == "school" else def.text % str(s.get("name", ""))
	out.note = "%s底前可回复 · %d 个月后见分晓 · 投入不退" % [TradeContracts.month_label(int(s.turn) + WINDOW - 1), months]
	out.options = [
		{"id": "bid", "label": def.bid, "enabled": state.cash >= 2 * fee,
			"detail": "投 %s，%s，可获 %s 奖金" % [ThemeFactory.fmt_money(2 * fee), goal, ThemeFactory.fmt_money(4 * fee)]},
		{"id": "alt", "label": def.alt, "enabled": state.cash >= fee, "detail": "投 %s，%s" % [ThemeFactory.fmt_money(fee), alt]},
		{"id": "pass", "label": "婉拒", "enabled": true, "detail": "也可不回复，均无损失"},
	]
	return out


static func choose(state: GameState, data: DataLoader, id: String, option: String) -> Dictionary:
	var offer := view(state, data)
	if offer.get("id") != id or offer.options.is_empty() or option not in ["bid", "alt", "pass"]:
		return {"ok": false, "msg": "这封信已处理或过期。"}
	if option == "pass":
		state.executive_office.erase("story")
		return {"ok": true, "msg": "已婉拒，未产生费用。"}
	var s := _current(state)
	var cost := _fee(s) * (2 if option == "bid" else 1)
	if state.cash < cost:
		return {"ok": false, "msg": "现金不足，可稍后回复。"}
	state.cash -= cost
	state.record_ledger("operating_expense", cost)
	s["choice"] = option
	s["baseline"] = int(_target(state, s).get("total_sold", 0))
	s["due"] = state.turn_index + _term(s.kind)
	return {"ok": true, "msg": "已投入 %s，%s等回信。" % [ThemeFactory.fmt_money(cost), TradeContracts.month_label(int(s.due))]}
