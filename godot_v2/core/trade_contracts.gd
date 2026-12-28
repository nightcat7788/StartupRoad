class_name TradeContracts
extends RefCounted

# 每份合约锁定签约年代和报价。货款走原销售账，合作方另付一次达标奖金。
const TERM := 3
const ROUTES := ["volume", "margin", "original"]
const ERAS := [
	{"year": 1984, "label": "电子一条街", "fee": 1000, "targets": [60, 30000, 45],
		"clients": ["海淀柜台联销", "机房配套专柜", "高校软件试用季"]},
	{"year": 1993, "label": "电脑城", "fee": 5000, "targets": [285, 330000, 180],
		"clients": ["电脑城开学季", "企业装机联盟", "国产软件推广周"]},
	{"year": 2001, "label": "移动互联", "fee": 12000, "targets": [360, 450000, 220],
		"clients": ["数码广场路演", "商务终端体验店", "移动应用孵化营"]},
	{"year": 2013, "label": "硬科技", "fee": 25000, "targets": [600, 1000000, 330],
		"clients": ["智慧生活快闪店", "高端设备联盟", "自主品牌展厅"]},
	{"year": 2018, "label": "智算云端", "fee": 35000, "targets": [760, 1750000, 410],
		"clients": ["政企云生态峰会", "国产超算体验周", "全场景旗舰联展"]},
	{"year": 2023, "label": "大模型时代", "fee": 45000, "targets": [920, 2600000, 500],
		"clients": ["端侧智能首发季", "算力中心联营会", "AI原生应用市集"]},
	{"year": 2028, "label": "全域智能", "fee": 58000, "targets": [1100, 3600000, 600],
		"clients": ["具身智能体验馆", "低空智联示范展", "全球旗舰直营季"]},
]
const TERMS := {
	"volume": {"label": "零售冲量", "cost": 1, "bonus": 3, "tip": "补足热销库存，客流溢出时再升级卖场。"},
	"margin": {"label": "零售毛利", "cost": 2, "bonus": 7, "tip": "比较售价与库存成本，折扣会压低单件毛利。"},
	"original": {"label": "自主品牌销量", "cost": 1, "bonus": 5, "tip": "先推出自主产品并备货。收购的产品不计入。"},
}


static func era_index(year: int) -> int:
	for i in range(ERAS.size() - 1, -1, -1):
		if year >= ERAS[i].year:
			return i
	return 0


static func month_label(turn: int) -> String:
	return "%d年%d月" % [1984 + floori(turn / 12.0), turn % 12 + 1]


static func amount(route: String, value: int) -> String:
	return ThemeFactory.fmt_money(value) if route == "margin" else "%d 件" % value


static func offer(era: int, route: String) -> Dictionary:
	var def: Dictionary = ERAS[era]
	var idx := ROUTES.find(route)
	var terms: Dictionary = TERMS[route]
	return {
		"key": str(def.year) + "_" + route, "era": era, "route": route,
		"name": def.clients[idx], "label": terms.label, "tip": terms.tip,
		"floor": def.targets[idx], "fee": int(def.fee) * int(terms.cost),
		"bonus": int(def.fee) * int(terms.bonus),
	}


static func active(state: GameState) -> Dictionary:
	if state.contract_book.is_empty():
		return {}
	for record: Dictionary in state.contract_book.values():
		if record.samples.size() < TERM and not state.bankrupt:
			return record
	return {}


static func total(record: Dictionary) -> int:
	var result := 0
	for sample in record.samples:
		result += int(sample)
	return result


static func won(record: Dictionary) -> bool:
	return not record.is_empty() and record.samples.size() == TERM and total(record) >= int(record.target)


const PARTNERS := {"channel": "渠道联营 · 门店吞吐 +5%", "supplier": "供应商合作 · 目录授权费九折"}


static func partner(state: GameState) -> String:
	return String(state.story_flags.get("trade_partner_%d" % era_index(state.year), ""))


static func all_won(state: GameState) -> bool:
	for route in ROUTES:
		var q := offer(era_index(state.year), route)
		if not won(state.contract_book.get(q.key, {})):
			return false
	return true


static func choose_partner(state: GameState, choice: String) -> Dictionary:
	if not PARTNERS.has(choice) or not partner(state).is_empty() or not all_won(state) or state.bankrupt or state.completed_43_years:
		return {"ok": false, "msg": "本时代暂无可选权益"}
	if choice == "supplier" and state.challenge_mode == "pure_rd":
		return {"ok": false, "msg": "纯自研无法签代理，请选择渠道联营"}
	state.story_flags["trade_partner_%d" % era_index(state.year)] = choice
	var note := "本时代生效 · %s" % PARTNERS[choice]
	state.add_chronicle("季度合约", note)
	return {"ok": true, "msg": note}


static func _effective_bonus(q: Dictionary, target: int) -> int:
	var base_b: int = int(q.bonus)
	if String(q.route) == "margin" and int(q.era) >= 2:
		return maxi(base_b, mini(int(q.fee) * 24, roundi(float(target) * 0.035 / 1000.0) * 1000))
	return base_b


static func quote(state: GameState, route: String) -> Dictionary:
	var q := offer(era_index(state.year), route)
	# 使用最近三次实际零售作为参考。老存档没有分项时从基础目标起步。
	var recent := 0
	var count := 0
	for i in range(maxi(0, state.history.size() - TERM), state.history.size()):
		var sales: Variant = state.history[i].get("retail", {})
		if sales is Dictionary and sales.has(route):
			recent += GameState._safe_int(sales[route], 0, -1000000000000, 1000000000000)
			count += 1
	var scaled_recent: int = int(ceil(float(recent) * float(TERM) / float(maxi(1, count)))) if count > 0 else 0
	q.recent = recent if count == TERM else (scaled_recent if count > 0 else null)
	var dyn_floor: int = int(q.floor)
	if route == "margin":
		dyn_floor = maxi(dyn_floor, int(round(30000.0 * EstateSim.era_economy_mult(state.year) * 0.45)))
	q.target = maxi(dyn_floor, scaled_recent + ceili(scaled_recent / 20.0)) if count > 0 else dyn_floor
	q.bonus = _effective_bonus(q, int(q.target))
	q.reason = ""
	if state.bankrupt or state.completed_43_years or state.is_entering_endless():
		q.reason = "当前无法签约"
	elif not state.endless_mode and state.turn_index + TERM > (TurnEngine.scenario_end_year(state) - 1984 + 1) * 12:
		q.reason = "距离收官不足三个月"
	elif not active(state).is_empty():
		q.reason = "已有合约执行中"
	elif won(state.contract_book.get(q.key, {})):
		q.reason = "本时代已履约"
	elif route == "original" and state.self_developed_product_count() == 0:
		q.reason = "先推出一款自主产品"
	elif state.cash < int(q.fee):
		q.reason = "现金不足"
	return q


static func sign_contract(state: GameState, route: String) -> Dictionary:
	if route not in ROUTES:
		return {"ok": false, "msg": "未知合作项目"}
	var q := quote(state, route)
	if not q.reason.is_empty():
		return {"ok": false, "msg": q.reason}
	state.cash -= int(q.fee)
	state.record_ledger("operating_expense", q.fee)
	state.contract_book[q.key] = {"start": state.turn_index, "route": route, "era": q.era, "target": q.target, "samples": []}
	return {"ok": true, "msg": "已签约「%s」，推广费 %s，%s 底结算。" % [
		q.name, ThemeFactory.fmt_money(q.fee), month_label(state.turn_index + TERM - 1)]}


static func settle(state: GameState, retail: Dictionary, events: Array) -> void:
	var record := active(state)
	if record.is_empty() or int(record.start) + record.samples.size() != state.turn_index:
		return
	var route: String = record.route
	record.samples.append(int(retail.get(route, 0)))
	if record.samples.size() != TERM:
		return
	var q := offer(record.era, route)
	var success := won(record)
	var bonus := _effective_bonus(q, int(record.target)) if success else 0
	if success:
		state.cash += bonus
		state.record_ledger("non_operating", bonus)
	var title := "%s · %s" % [q.name, "履约成功" if success else "未达标"]
	var detail := "%s %s，目标 %s。%s" % [q.label, amount(route, total(record)), amount(route, record.target),
		"奖金 %s 已入账。" % ThemeFactory.fmt_money(bonus) if success else "推广费不退，无额外扣款。%s" % q.tip]
	if success and all_won(state) and partner(state).is_empty():
		detail += " 三类合约已达成，可到季度合约页选择本时代合作权益。"
	events.append({"type": "trade_contract", "room": "sales", "title": title, "text": detail, "amount": bonus})
	state.add_inbox_message("biz", "季度合约", title, detail, "gold" if success else "info", "report", 4, "查看履约明细 →")
	if success:
		state.add_chronicle("季度履约", title + " · " + detail, false)


# 不信任存档中的费用、奖励或完成标记。只保留可以还原出合法报价的签约记录。
static func restore(state: GameState, book: Dictionary) -> void:
	state.contract_book.clear()
	var found_active := false
	for key in book:
		var raw: Variant = book[key]
		if not raw is Dictionary or not raw.get("samples") is Array:
			continue
		var route: String = str(raw.get("route", ""))
		var start := GameState._safe_int(raw.get("start"), -1, -1, 1000000)
		if route not in ROUTES or start < (state.start_year - 1984) * 12 or start > state.turn_index:
			continue
		var era := era_index(1984 + floori(start / 12.0))
		var q := offer(era, route)
		if key != q.key and era > 3 and key == "2013_" + route:
			era = 3
			q = offer(3, route)
		var target := GameState._safe_int(raw.get("target"), 0, 0, 1000000000000000)
		var samples: Array = raw.samples
		if key != q.key or target < int(q.floor) or samples.size() > TERM:
			continue
		var elapsed := state.turn_index - start + (1 if state.final_month_settled or state.bankrupt else 0)
		if samples.size() != mini(TERM, elapsed) or (samples.size() < TERM and found_active):
			continue
		var clean := []
		for value in samples:
			if value is int or value is float:
				clean.append(GameState._safe_int(value, 0, -1000000000000 if route == "margin" else 0, 1000000000000))
		if clean.size() != samples.size():
			continue
		state.contract_book[key] = {"start": start, "route": route, "era": era, "target": target, "samples": clean}
		found_active = found_active or samples.size() < TERM
