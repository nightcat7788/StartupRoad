class_name EmpireSim
extends RefCounted

# 按地图街区而非建筑用途划分。待开发地块只在竣工后参与，门槛不会因新地标解锁而反复变化。
const DISTRICTS := [
	{"name":"西郊制造带", "ids":[2,13,16], "need":2, "bonus":"物业维护费 −2%"},
	{"name":"海淀创业街", "ids":[1,5,8,10,14], "need":3, "bonus":"租金 −5%"},
	{"name":"学院路科技园", "ids":[3,4,9,12,15,20], "need":3, "bonus":"广宣费 −8%"},
	{"name":"电子一条街", "ids":[0,6,7,11,17,18,19,21], "need":3, "bonus":"销售渠道费 −2%"},
	{"name":"五道口", "ids":[22,23,26,27,28], "need":2, "bonus":"租金 −6%"},
	{"name":"上地信息港", "ids":[24,29,30,31,32,35], "need":3, "bonus":"销售渠道费 −3%"},
	{"name":"永丰智造园", "ids":[25,33,34], "need":2, "bonus":"物业维护费 −6%"},
]
const TIERS := [0, 5, 15, 30, 50, 70, 90, 100]
const TITLES := ["初入中关村", "创业新秀", "商界新贵", "区域巨头", "城市领军者", "商业霸主", "科技帝王", "城市之王"]


static func is_flagship(state: GameState, site: Dictionary) -> bool:
	return state != null and site.get("mode") == "owned" and site.get("city", "zgc") == "zgc" and site.get("role") == "hq" and int(site.get("level", 1)) >= 3


static func flagship_level(state: GameState) -> int:
	var level := 0
	for site in state.owned_sites:
		if is_flagship(state, site):
			level = maxi(level, mini(5, int(site.level)))
	return level


# 渠道品牌是持续盈利的合同组合带来的非现金价值。未分项记账的老月份不给虚构毛利。
static func channel_value(state: GameState, profit_36: int) -> int:
	if profit_36 <= 0 or state.agencies.is_empty():
		return 0
	var proven := 0
	for ag in state.agencies:
		if not bool(ag.get("retired", false)) and int(ag.get("months_left", 0)) > 0 and int(ag.get("total_sold", 0)) >= 120:
			proven += 1
	if proven == 0:
		return 0
	var sales := 0
	var gross := 0
	var active := 0
	for i in range(maxi(0, state.history.size() - 12), state.history.size()):
		var row: Dictionary = state.history[i]
		if not row.has("agency_cogs"):
			continue
		var revenue := mini(int(row.get("sales_revenue", 0)), int(row.get("agency_rev", 0)))
		sales += revenue
		gross += revenue - int(row.agency_cogs)
		active += int(revenue > 0)
	# 以半年代理销售、实际年度代理毛利、集团两倍三年利润中最低者封顶。
	var ceiling := maxi(0, mini(sales / 2, mini(gross, 2 * profit_36)))
	return roundi(ceiling * (active / 12.0) * minf(1.0, proven / 3.0))


static func district_index(lid: int) -> int:
	for i in DISTRICTS.size():
		if lid in DISTRICTS[i].ids:
			return i
	return -1


static func title_index(influence: int) -> int:
	for i in range(TIERS.size() - 1, -1, -1):
		if influence >= TIERS[i]:
			return i
	return 0


static func city(state: GameState, data: DataLoader) -> Dictionary:
	var held := {}
	var flagship := 0
	for site in state.owned_sites:
		if site.get("mode") != "owned" or site.get("city", "zgc") != "zgc":
			continue
		var lid := int(site.get("landmark_id", -1))
		if data != null and not data.landmarks_by_id.has(lid):
			continue
		held[lid] = true
		if is_flagship(state, site):
			flagship = maxi(flagship, mini(5, int(site.level)))
	var districts := []
	var controlled := 0
	var owned := 0
	for d in DISTRICTS:
		var count := 0
		for lid in d.ids:
			count += int(held.has(lid))
		var won := count >= int(d.need)
		districts.append({"name":d.name, "ids":d.ids, "owned":count, "total":d.ids.size(), "need":d.need, "controlled":won, "bonus":d.bonus})
		controlled += int(won)
		owned += count
	# 最近一年的真实成交对研发与代理一视同仁。只按覆盖面计分，买卖同一楼不会叠加。
	var revenue := 0
	for i in range(maxi(0, state.history.size() - 12), state.history.size()):
		revenue += int(state.history[i].get("sales_revenue", 0))
	var market := clampi(floori(20.0 * revenue / (24000000.0 * EstateSim.era_market_scale(state.year))), 0, 20)
	var brand := clampi(state.reputation / 10, 0, 10)
	var reach := mini(10, state.acquired_rival_ids.size() + state.distributors.size() + AgencyCareer.tier(state) * 3)
	var territory := mini(30, owned * 5) + mini(18, controlled * 6) + maxi(0, flagship - 2) * 4
	var influence := territory + market + brand + reach
	return {"influence":influence, "title":TITLES[title_index(influence)], "owned":owned,
		"territory":territory, "market":market, "brand":brand, "reach":reach,
		"districts":districts, "controlled":controlled, "flagship":flagship >= 3, "flagship_level":flagship}


# 仅冲减当月确实发生的相应费用，不发补贴，不改变资产残值。
static func savings(snapshot: Dictionary, maintenance: int, rent: int, ads: int, sales: int) -> Dictionary:
	var d: Array = snapshot.districts
	var upkeep := roundi(maintenance * (0.02 * int(d[0].controlled) + 0.06 * int(d[6].controlled)))
	var rental := roundi(rent * (0.05 * int(d[1].controlled) + 0.06 * int(d[4].controlled)))
	var ad := roundi(ads * 0.08) if d[2].controlled else 0
	var channel := roundi(sales * (0.02 * int(d[3].controlled) + 0.03 * int(d[5].controlled)))
	return {"maintenance":upkeep, "rent":rental, "ads":ad, "sales":channel, "total":upkeep + rental + ad + channel}


# 预估与实算共用的商圈折扣入口：sales 口径统一为「销售渠道变动费 sm_var_cost」。
# 月结当月才能算出真实销售额，预估改用上月实际销售额复算 sm_var_cost——与月结同一条公式，
# 只把输入换成历史值。两侧都走这里，保证「销售渠道费 −2%/−3%」两项不会在预览里整段缺失。
static func savings_preview(state: GameState, data: DataLoader, maintenance: int, rent: int, ads: int) -> Dictionary:
	return savings_for(state, data, maintenance, rent, ads, last_month_channel_fee(state))


# 月结实算入口：sales 传当月真实销售渠道变动费。参数组装集中在 empire_sim，
# 避免 turn_engine 两处各拼一份、各自漂移。
static func savings_for(state: GameState, data: DataLoader, maintenance: int, rent: int, ads: int, sales: int) -> Dictionary:
	return savings(city(state, data), maintenance, rent, ads, sales)


# 上月实际销售渠道变动费：与月结同公式（自研营收 6% + 代理营收 4.5%），输入取上月历史值。
static func last_month_channel_fee(state: GameState) -> int:
	if state == null or state.history.is_empty():
		return 0
	var row: Dictionary = state.history[state.history.size() - 1]
	# 旧档可能没有 own_rev/agency_rev，退回直接读 sm_var_cost。
	if not row.has("own_rev") and not row.has("agency_rev"):
		return int(row.get("sm_var_cost", 0))
	var own_rev := int(row.get("own_rev", 0))
	var agency_rev := int(row.get("agency_rev", 0))
	return roundi(float(own_rev) * 0.06 + float(agency_rev) * 0.045)


# 用既有大事记和月报记下首次达成，不弹窗，不因卖掉重买而重复庆祝。
static func settle(state: GameState, data: DataLoader, row: Dictionary) -> void:
	var snapshot := city(state, data)
	var score := int(snapshot.influence)
	row["city_influence"] = score
	row["district_count"] = snapshot.controlled
	var record := int(state.empire.get("record", 0))
	if score > record:
		state.empire["record"] = score
		if title_index(score) > title_index(record):
			state.add_chronicle("城市影响力", "中关村影响力达到 %d%%，获得「%s」。" % [score, snapshot.title], false)
	var firsts: Dictionary = state.empire.get("district_firsts", {}) if state.empire.get("district_firsts") is Dictionary else {}
	for d in snapshot.districts:
		if d.controlled and not firsts.has(d.name):
			firsts[d.name] = state.date_string()
			state.add_chronicle("商圈主导", "首次主导%s，%s。" % [d.name, d.bonus], false)
	state.empire["district_firsts"] = firsts
	if state.month != 12:
		return
	var year_sales := 0
	var saved := 0
	for i in range(maxi(0, state.history.size() - 12), state.history.size()):
		var month: Dictionary = state.history[i]
		year_sales += int(month.get("sales_revenue", 0))
		saved += int(month.get("empire_savings", 0))
	state.empire["annual"] = {"year":state.year, "sales":year_sales, "saved":saved, "influence":score,
		"owned":snapshot.owned, "controlled":snapshot.controlled, "title":snapshot.title}
