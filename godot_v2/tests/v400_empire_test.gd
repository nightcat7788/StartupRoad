extends SceneTree

var passed := 0
var failed := 0


func _check(success: bool, message: String) -> void:
	if success:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", message)


func _init() -> void:
	var data := DataLoader.load_all()
	_test_city(data)
	_test_bids(data)
	_test_dealer(data)
	print("V400_EMPIRE_RESULTS: passed=%d failed=%d" % [passed, failed])
	print("[SUITE_COMPLETE]")
	quit(1 if failed else 0)


func _test_city(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "开拓", 4001)
	var legacy := st.to_dict()
	legacy.erase("empire")
	_check(GameState.from_dict(legacy).empire.is_empty(), "Legacy saves do not invent previous awards")
	var seen := {}
	for zone in EmpireSim.DISTRICTS:
		for id in zone.ids:
			_check(not seen.has(id) and data.landmarks_by_id.has(id), "Each local property has one district")
			seen[id] = true
	_check(seen.size() == 36, "All Zhongguancun landmarks are covered")
	st.owned_sites = [{"landmark_id":1,"mode":"rent","role":"hq","level":5}, {"landmark_id":5,"mode":"constructing"},
		{"landmark_id":8,"mode":"land_only"}, {"landmark_id":1001,"city":"sv","mode":"owned","role":"hq","level":5}]
	var city := EmpireSim.city(st, data)
	_check(city.owned == 0 and city.controlled == 0 and not city.flagship, "Tenancy, construction and foreign sites grant no local control")
	st.year = 2026
	st.month = 12
	st.turn_index = 515
	st.reputation = 100
	st.owned_sites.clear()
	for id in [1, 5, 8, 2, 13, 0, 6, 7]:
		st.owned_sites.append({"landmark_id":id,"mode":"owned","role":"hq" if id == 1 else "store","level":5})
	for i in 10:
		st.acquired_rival_ids[str(1000 + i)] = true
	for i in 12:
		st.history.append({"sales_revenue":30000000, "empire_savings":2000})
	city = EmpireSim.city(st, data)
	_check(city.owned == 8 and city.controlled == 3 and city.flagship and city.influence == 100 and city.title == "城市之王", "Commercial empire is reachable with three districts")
	var saved := EmpireSim.savings(city, 10000, 20000, 30000, 40000)
	_check(saved.maintenance == 200 and saved.rent == 1000 and saved.ads == 0 and saved.sales == 800 and saved.total == 2000, "Each benefit applies only to its actual expense")
	_check(EmpireSim.savings(city, 0, 0, 0, 0).total == 0, "No cash credit for an idle network")
	EmpireSim.settle(st, data, st.history.back())
	var size := st.chronicle.size()
	EmpireSim.settle(st, data, st.history.back())
	_check(st.empire.annual.saved == 24000 and st.chronicle.size() == size, "Annual record and milestones cannot be counted twice")
	st.owned_sites.pop_back()
	city = EmpireSim.city(st, data)
	_check(city.controlled == 2 and city.influence < 100 and st.empire.record == 100, "Selling restores competition and preserves history")
	_check(EmpireSim.savings(city, 0, 0, 0, 40000).total == 0, "No residual discount after sale")
	_check(EmpireView.takeover_note(st, [{"landmark_id":7,"name":"标的"}]).contains("接管即主导"), "Buyout previews show the district about to be won")
	_check(EmpireSim.city(st, data).controlled == 2, "Preview cannot change control")
	var rt := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	_check(rt.empire.annual.saved == 24000 and EmpireSim.city(rt, data).controlled == 2, "Control is re-evaluated on reload")
	_test_preview_matches_settle(data)


# 预览与实算必须同口径：商圈折扣的「销售渠道费」项在预估侧不得整段缺失。
# 回归背景：estimate_monthly_fixed_cost 曾把 sales 写死 0，导致控「电子一条街」时
# 现金跑道 / 还款预览 / 破产门限全部漏算渠道费折扣（实测差 10000/月）。
func _test_preview_matches_settle(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "商圈口径", 4002)
	st.owned_sites = []
	# 电子一条街 ids [0,6,7,11,17,18,19,21] need 3 -> 渠道费 −2%
	for id in [0, 6, 7]:
		st.owned_sites.append({"landmark_id": id, "mode": "owned", "role": "store", "level": 2,
			"bought_turn": 0, "monthly_rent": 0, "staff_capacity": 16,
			"store_capacity": 0, "factory_capacity": 0})
	var city := EmpireSim.city(st, data)
	_check(city.controlled >= 1, "A local district is controlled for the channel discount test")
	# 上月有销售额时，预估侧必须算出渠道费折扣项
	st.history.append({"own_rev": 1000000, "agency_rev": 500000, "sm_var_cost": 82500})
	_check(EmpireSim.last_month_channel_fee(st) == 82500, "Channel fee is recomputed with the settlement formula")
	var with_sales := EmpireSim.savings(city, 10000, 20000, 30000, 82500)
	var without_sales := EmpireSim.savings(city, 10000, 20000, 30000, 0)
	_check(with_sales.sales > 0 and without_sales.sales == 0, "Channel discount only applies to actual channel fees")
	# 预估入口必须走 sales=上月值，而不是写死 0
	var preview := EmpireSim.savings_preview(st, data, 10000, 20000, 30000)
	_check(preview.sales == with_sales.sales, "Preview keeps the channel discount that settlement applies")
	_check(preview.total > without_sales.total, "Preview total is not reduced by dropping the channel discount")
	# 无历史时不报错，折扣退化为 0
	var empty := GameState.new()
	_check(EmpireSim.last_month_channel_fee(empty) == 0, "A game without history has no channel fee to preview")
	_check(EmpireSim.savings_preview(empty, data, 10000, 20000, 30000).total == 0, "Preview without history grants no discount")


func _test_bids(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "并购", 4002)
	st.cash = 500000000
	st.reputation = 90
	st.rival_sites.clear()
	for id in [1, 2, 5, 8]:
		_check(EstateSim.buy_landmark(st, data, id).ok, "Initial acquisition")
	var lm: Dictionary = data.landmarks_by_id[0]
	var quiet := EstateSim.property_quote(st, lm)
	var rv: Dictionary = RivalAiSim.active_rivals(st)[0]
	rv.cash = 20000000
	st.rival_sites["0"] = {"rival_id":rv.id,"rival_name":rv.name,"landmark_id":0,"landmark_name":lm.name}
	var competitive := EstateSim.property_quote(st, lm)
	_check(competitive > quiet and EstateSim.property_bid_hint(st, lm, {}).contains(rv.name), "Only real rival bids increase the price")
	_check(EstateSim.property_competition(st, lm, 0, rv.id).pct < EstateSim.property_competition(st, lm).pct, "Seller cannot bid against buyer")
	var hq := EstateSim.get_site_by_landmark(st, 1)
	hq.level = 2
	var normal := RivalrySim.ma_buyout_preview(st, data, int(rv.id))
	hq.level = 5
	var premium := RivalrySim.ma_buyout_preview(st, data, int(rv.id))
	_check(premium.integration_fee == roundi(normal.integration_fee * 0.7) and premium.buyout_price == normal.buyout_price, "Flagship reduces only integration fees")
	var cash := st.cash
	_check(EstateSim.buy_landmark(st, data, 0).ok and cash - st.cash == competitive, "Displayed contested price equals actual debit")


func _test_dealer(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "渠道", 4003)
	st.cash = 10000000
	st.reset_month_ledger()
	var product := {"pid":401,"vendor":"测试厂商","cost_price":1000,"total_sold":0,"months_left":12,"sign_fee":60000}
	var cost := MarketSim.agency_restock_cost(st, product, 50)
	var fee := MarketSim.agency_renew_fee({}, product, st)
	var exclusive := MarketSim.agency_exclusive_cost(st, product)
	AgencyCareer.record_sale(st, product, 200000, 50000000, 60000000)
	_check(AgencyCareer.tier(st) == 0 and st.month_ledger.agency_cogs == 60000000, "Loss-making clearance gives no career points")
	var before := st.cash
	for i in 6:
		product.vendor = "原厂%d" % i
		AgencyCareer.record_sale(st, product, 20000, 40000000, 20000000)
	_check(AgencyCareer.tier(st) == 3 and st.cash == before, "Earned nationwide status does not directly grant cash")
	_check(MarketSim.agency_restock_cost(st, product, 50) == roundi(cost * 0.97), "National rebate applied once")
	_check(MarketSim.agency_renew_fee({}, product, st) == roundi(fee * 0.85) and MarketSim.agency_exclusive_cost(st, product) == roundi(exclusive * 0.7), "National contract terms")
	var rt := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	_check(AgencyCareer.tier(rt) == 3 and AgencyCareer.summary(rt).contains("全国总代理"), "Agency career survives reload")
	_check(AgencyCareer.summary(rt).contains(String.chr(0xA0) + "亿"), "Agency summary keeps amount and 亿 unit on the same line")
	var st_nb := TurnEngine.create_new_game(data, "heir", "金额单位", 4005)
	st_nb.empire["agency"] = {"sold": 0, "gross": 18000, "vendors": {}}
	_check(AgencyCareer.summary(st_nb).contains("毛利 ¥28.2" + String.chr(0xA0) + "万"), "Agency next-tier goal uses non-breaking space before 万")
	for i in 3:
		st.agencies.append({"pid":i,"months_left":6,"total_sold":150})
	for i in 12:
		st.history.append({"sales_revenue":1000000,"agency_rev":900000,"agency_cogs":700000})
	_check(EmpireSim.channel_value(st, 5000000) == 2400000 and EmpireSim.channel_value(st, -10) == 0, "Channel goodwill capped at profit and excluded during losses")
	st.agencies.clear()
	_check(EmpireSim.channel_value(st, 5000000) == 0, "No channel premium for expired contracts")
	var pure := TurnEngine.create_new_game(data, "heir", "专研", 4004, 1, "1984", false, false, "pure_rd")
	_check(not MarketSim.sign_agency(pure, data, int(data.catalog_by_pid.keys()[0])).ok, "Pure R&D remains exclusive")
