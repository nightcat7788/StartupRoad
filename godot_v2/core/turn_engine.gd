class_name TurnEngine
extends RefCounted


static func create_new_game(
	data: DataLoader,
	protagonist_id: String = "speculator",
	company_name: String = "华德科技公司",
	seed_val: int = 19840101
) -> GameState:
	var st: GameState = GameState.new()
	st.rng_seed = seed_val
	st.company_name = company_name.strip_edges() if not company_name.strip_edges().is_empty() else "华德科技公司"
	var p: Dictionary = data.protagonists_by_id.get(protagonist_id, data.protagonists[0] if not data.protagonists.is_empty() else {})
	st.protagonist_id = String(p.get("id", protagonist_id))
	st.protagonist_title = String(p.get("title", "中关村创业者"))
	st.cash = int(p.get("cash", 100000))
	st.debt = int(p.get("debt", 0))
	st.debt_monthly_rate = float(p.get("debt_monthly_rate", 0.0))
	st.reputation = int(p.get("reputation", 14))
	st.rd_bonus = float(p.get("rd_bonus", 0.0))
	st.sales_bonus = float(p.get("sales_bonus", 0.0))

	# 开局默认在中关村租下起步初创点（刘氏写字楼或第 1 座地标楼，免押金赠送首月）
	var starter_lm: Dictionary = data.landmarks_by_id.get(1, data.landmarks[0] if not data.landmarks.is_empty() else {})
	if not starter_lm.is_empty():
		st.owned_sites.append({
			"landmark_id": int(starter_lm.get("id", 1)),
			"name": String(starter_lm.get("name", "中关村起步楼")),
			"col": int(starter_lm.get("col", 14)),
			"row": int(starter_lm.get("row", 8)),
			"mode": "rent",
			"role": "hq",
			"level": 1,
			"monthly_rent": int(starter_lm.get("monthly_rent", 1800)),
			"staff_capacity": int(starter_lm.get("staff_capacity", 16)),
			"store_capacity": 85,
			"rd_speed_bonus": 0.05,
		})

	# 初始化 30 家中关村竞品状态
	for c in data.companies:
		st.rivals.append({
			"id": int(c.get("id", 0)),
			"name": String(c.get("name", "")),
			"cash": int(c.get("initial_cash", 200000)),
			"reputation": int(c.get("reputation", 25)),
			"tech_focus": int(c.get("tech_focus", 0)),
		})
	return st


static func repay_debt(state: GameState, amount: int) -> Dictionary:
	if state.debt <= 0:
		return {"ok": false, "msg": "当前无任何未还债务。"}
	var pay: int = mini(state.debt, mini(amount, state.cash))
	if pay <= 0:
		return {"ok": false, "msg": "现金不足，暂无法还款。"}
	state.cash -= pay
	state.debt -= pay
	if state.debt == 0:
		state.reputation = mini(100, state.reputation + 5)
	return {"ok": true, "msg": "成功偿还债务 ¥%d，剩余负债 ¥%d。" % [pay, state.debt]}


static func advance_month(state: GameState, data: DataLoader) -> Array:
	if state.bankrupt:
		return []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 7919 + 17

	var cash_before: int = state.cash
	var events: Array = []

	# 1. 市场销售与订单生成
	var mkt: Dictionary = MarketSim.settle_monthly_market(state, data, rng, events)

	# 2. 研发项目推进与新品上市
	OperationsSim.settle_monthly_research(state, data, rng, events)

	# 3. 固定运营支出（工资 + 写字楼月租 + 债务利息）
	var payroll: int = TalentSim.total_monthly_payroll(state)
	var rent: int = EstateSim.total_monthly_rent(state)
	var interest: int = int(round(float(state.debt) * state.debt_monthly_rate)) if state.debt > 0 else 0
	var fixed_cost: int = payroll + rent + interest
	state.cash -= fixed_cost

	events.append({
		"type": "fixed_expense",
		"room": "finance",
		"title": "月度固定支出",
		"amount": -fixed_cost,
		"text": "工资 ¥%d + 房租 ¥%d + 利息 ¥%d = -¥%d" % [payroll, rent, interest, fixed_cost],
	})

	# 4. 员工忠诚度与竞品演进
	TalentSim.settle_monthly_loyalty(state, rng, events)
	_step_rivals(state, data, rng, events)

	# 5. 推进日期 & 检查新品货架解锁提示
	state.turn_index += 1
	state.month += 1
	if state.month > 12:
		state.month = 1
		state.year += 1

	for p in data.catalog_products:
		if int(p.get("release_month", -1)) == state.turn_index:
			events.append({
				"type": "catalog_unlock",
				"room": "sales",
				"title": "时代新品上架",
				"text": "新硬件/软件【%s】（进货价 ¥%d）已登陆中关村货架！" % [String(p.get("name", "")), int(p.get("cost_price", 0))],
			})
			break

	EstateSim.refresh_office_tier(state)

	var net_delta: int = state.cash - cash_before
	state.total_profit += net_delta
	if state.cash < -120000:
		state.bankrupt = true
		events.append({
			"type": "bankrupt",
			"room": "boss",
			"title": "资金链断裂",
			"text": "公司现金跌破 ¥-120,000，中关村创业遗憾告终。",
		})

	var summary: Dictionary = {
		"date": state.date_string(),
		"turn": state.turn_index,
		"revenue": int(mkt.get("revenue", 0)),
		"units": int(mkt.get("units", 0)),
		"payroll": payroll,
		"rent": rent,
		"interest": interest,
		"fixed_cost": fixed_cost,
		"net_delta": net_delta,
		"cash_end": state.cash,
		"debt_end": state.debt,
		"reputation": state.reputation,
	}
	state.last_month_summary = summary
	state.last_turn_events = events
	state.history.append(summary)
	if state.history.size() > 120:
		state.history.remove_at(0)
	return events


static func _step_rivals(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	if state.rivals.is_empty():
		return
	var active_idx: int = rng.randi_range(0, state.rivals.size() - 1)
	var rv: Dictionary = state.rivals[active_idx]
	var delta: int = rng.randi_range(-15000, 42000)
	rv["cash"] = maxi(50000, int(rv.get("cash", 200000)) + delta)
	if state.turn_index % 4 == 0 and delta > 20000:
		var cat: Dictionary = data.categories_by_id.get(int(rv.get("tech_focus", 0)), {})
		events.append({
			"type": "rival_news",
			"room": "mgmt",
			"title": "中关村商报快讯",
			"text": "%s 在【%s】赛道持续放量，引发市场热议。" % [String(rv.get("name", "友商")), String(cat.get("name", "科技产品"))],
		})
