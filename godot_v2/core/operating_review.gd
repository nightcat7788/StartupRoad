extends RefCounted

# 只读月结快照。月结前的采购和融资已计入整月现金，不能用推进按钮前后的余额差代替。
static func revenue(rec: Dictionary) -> int:
	return int(rec.get("sales_revenue", rec.get("revenue", 0))) + int(rec.get("other_operating_rev", 0))


static func operating_cost(rec: Dictionary) -> int:
	return int(rec.get("operating_expense", 0)) + int(rec.get("equipment_depreciation", 0))


static func profit(rec: Dictionary) -> int:
	if not rec.has("gross_profit") and not rec.has("sales_cogs") and rec.has("net_profit"):
		return int(rec.net_profit)
	var gross := int(rec.get("gross_profit", int(rec.get("sales_revenue", rec.get("revenue", 0))) - int(rec.get("sales_cogs", 0))))
	return gross + int(rec.get("other_operating_rev", 0)) - int(rec.get("fixed_cost", 0)) - operating_cost(rec)


static func has_profit(rec: Dictionary) -> bool:
	return rec.has("gross_profit") or rec.has("net_profit") or (rec.has("sales_cogs") and rec.has("sales_revenue"))


static func cash_change(rec: Dictionary) -> int:
	if rec.has("cash_open") and rec.has("cash_end"):
		return int(rec.cash_end) - int(rec.cash_open)
	return int(rec.get("month_cash_delta", rec.get("net_delta", 0)))


static func recent(history: Array) -> Dictionary:
	var rows: Array[Dictionary] = []
	var total := 0
	var cash := 0
	var wins := 0
	for i in range(history.size() - 1, maxi(-1, history.size() - 4), -1):
		var rec: Dictionary = history[i]
		if not rec.has("sales_revenue") or not rec.has("sales_cogs") or not rec.has("month_cash_delta"):
			break
		if not rows.is_empty() and rec.has("turn") and rows[0].has("turn") and int(rec.turn) + 1 != int(rows[0].turn):
			break
		var earned := profit(rec)
		total += earned
		cash += cash_change(rec)
		wins += int(earned > 0)
		rows.push_front(rec)
	return {"rows": rows, "profit": total, "cash": cash, "wins": wins}


# 瀑布图的营业净利加上这些差额，恰好等于整月现金变动。
static func adjustments(rec: Dictionary) -> Array:
	var stock := int(rec.get("sales_cogs", 0)) - int(rec.get("inventory_purchase", 0))
	var parts: Array = []
	var remainder := cash_change(rec) - profit(rec)
	for item in [
		["采购与销货成本差额", stock],
		["加回设备折旧", int(rec.get("equipment_depreciation", 0))],
		["企业所得税", -int(rec.get("income_tax", 0))],
		["物业增值税", -int(rec.get("property_tax", 0))],
		["融资净额", int(rec.get("financing_net", 0))],
		["投资净额", int(rec.get("investing_net", 0))],
		["营业外收支", int(rec.get("non_operating", 0))],
	]:
		if item[1] != 0:
			remainder -= int(item[1])
			parts.append(item)
	if remainder != 0:
		parts.append(["其他差额", remainder])
	return parts


# 按实际现金支出归因。试产转入库存时只重分类，同月不重复付款。
static func largest_cash_outflow(rec: Dictionary) -> Dictionary:
	var pilot := int(rec.get("pilot_stock_transfer", 0))
	var support := int(rec.get("service_cost", 0))
	var group := int(rec.get("ma_integration_cost", 0)) + int(rec.get("ma_operating_cost", 0)) + int(rec.get("group_admin_cost", 0))
	var equipment := int(rec.get("renewal_cost", 0))
	var costs := {
		"团队与一线工资": int(rec.get("payroll", 0)) + int(rec.get("frontline_payroll", 0)),
		"地标房租": int(rec.get("rent", 0)),
		"广宣投放": int(rec.get("ad_spend", 0)),
		"利息与法务": int(rec.get("interest", 0)) + int(rec.get("shield_cost", 0)),
		"进货补库": int(rec.get("inventory_purchase", 0)) - pilot,
		"研发与经营费用": int(rec.get("operating_expense", 0)) + pilot - support - group,
		"子公司与集团管理": group,
		"售后与技术支持": support,
		"物业持有费": int(rec.get("holding_cost", 0)),
		"企业所得税": int(rec.get("income_tax", 0)),
		"物业增值税": int(rec.get("property_tax", 0)),
		"投资支出": int(rec.get("investing_out", 0)) - equipment,
		"售后设备投资": equipment,
		"还款与融资支出": int(rec.get("financing_out", 0)),
		"营业外净支出": -int(rec.get("non_operating", 0)),
	}
	var total := 0
	var biggest := 0
	var label := ""
	for key in costs:
		var amount := maxi(0, int(costs[key]))
		total += amount
		if amount > biggest:
			biggest = amount
			label = key
	if total == 0:
		return {}
	return {"label": label, "amount": biggest, "percent": roundi(100.0 * biggest / total)}


static func cash_note(rec: Dictionary) -> String:
	if not has_profit(rec) or not rec.has("month_cash_delta"):
		return ""
	var delta := cash_change(rec)
	var gap := delta - profit(rec)
	var summary := "现金%s %s" % ["增加" if delta > 0 else "减少", ThemeFactory.fmt_compact_money(absi(delta))] if delta != 0 else "现金持平"
	if gap == 0:
		return summary + "，与营业净利一致"
	var reason := ""
	var biggest := 0
	for part in adjustments(rec):
		var amount := int(part[1])
		if signi(amount) == signi(gap) and absi(amount) > absi(biggest):
			biggest = amount
			reason = String(part[0])
	if reason == "采购与销货成本差额":
		return "%s · 本月采购付款比已售商品成本%s %s" % [summary, "少" if biggest > 0 else "多", ThemeFactory.fmt_compact_money(absi(biggest))]
	return "%s · %s %s%s" % [summary, reason, "+" if biggest > 0 else "", ThemeFactory.fmt_compact_money(biggest)]


static func next_action(state: GameState, data: DataLoader) -> Dictionary:
	var runway := TurnEngine.cash_runway_info(state, data)
	var fixed := int(runway.fixed_cost)
	if runway.status == "danger":
		if state.challenge_mode == "no_loan":
			return {"copy": "现金不足两个月固定支出。零借贷模式下，先查库存和可交付订单。", "button": "检查卖场", "panel": "market", "tab": 0}
		return {"copy": "现金不足两个月固定支出。每月预计 %s，先核对还款和周转需求。" % ThemeFactory.fmt_compact_money(fixed), "button": "查看资金", "panel": "stocks", "tab": 0}
	if state.own_products.is_empty() and state.agencies.is_empty():
		if not state.active_projects.is_empty():
			var project: Dictionary = state.active_projects[0]
			return {"copy": "暂无商品在售。%s 已完成 %d%%，上市前请留足工资和租金。" % [project.get("name", "首款产品"), int(project.get("progress", 0))], "button": "查看研发", "panel": "research", "tab": 0}
		if state.challenge_mode == "pure_rd":
			if not ProgressionSim.is_unlocked(state, "research"):
				return {"copy": "纯自研需要先招到研发员，才能立项第一款产品。", "button": "招研发员", "panel": "talent", "tab": 1}
			return {"copy": "纯自研不能签代理。先选预算合适的项目，预留上市前的开销。", "button": "去立项", "panel": "research", "tab": 0}
		return {"copy": "暂无在售商品。比较首批进货款和授权费，给房租和工资留出余量。", "button": "挑选代理", "panel": "market", "tab": 2}
	if state.last_store_overflow_pct > 15:
		return {"copy": "上月客流溢出 %d%%。先核对门店吞吐量，再决定是否扩店。" % state.last_store_overflow_pct, "button": "查看门店", "panel": "estate", "tab": 0}
	var blocked := MarketSim.stockout_hints(state, data)
	if not blocked.is_empty():
		var key: String = blocked.keys()[0]
		var item := MarketSim._find_product_by_key(state, key)
		return {"copy": "「%s」库存已空。%s。" % [item.get("name", "商品"), blocked[key]], "button": "检查库存", "panel": "market", "tab": 0}
	if profit(state.last_month_summary) < 0:
		return {"copy": "上月经营亏损。先查单品毛利和库存，核对一次性投入后再调价。", "button": "检查定价", "panel": "market", "tab": 0}
	return {"copy": "对照最近的零售实绩与合约目标，先算推广费是否值得。", "button": "季度合约", "panel": "report", "tab": 4}
