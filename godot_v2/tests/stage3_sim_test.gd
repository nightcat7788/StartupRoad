extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _init() -> void:
	print("=== ZGC V2 Stage 3 (v2.3) Core Simulation Test Suite ===")
	var data: DataLoader = DataLoader.load_all("res://data")

	_test_gamestate_backward_compat(data)
	_test_districts_and_hotspots(data)
	_test_office_tier_and_facilities(data)
	_test_market_no_dilution_soft_cap_trends_clearance(data)
	_test_talent_mgmt_managers_traits(data)
	_test_operations_lead_antidilution_and_v2v3_wave(data)
	_test_upgrade_lock(data)
	_test_dos_rd_mechanics(data)
	_test_commercial_chronicle_events_endings(data)
	_test_strategic_ma(data)
	_test_npc_immersion_and_newspaper_quotes(data)
	_test_optimized_vs_naive_balance(data)
	_test_code_audit_bugfix_regressions(data)
	_test_balance_and_content_upgrades(data)
	_test_three_pillars_realworld_design(data)
	_test_dos_rd_and_sales_deep_upgrade(data)
	_test_distributor_pricing(data)
	_test_order_channel_lock(data)
	_test_category_lifecycle_realworld_sunset(data)
	_test_legend_c_suite_executives(data)
	_test_executive_story_arcs(data)

	print("STAGE3_SIM_RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _test_order_channel_lock(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "订单渠道测试", 7512)
	st.own_products = [{"id": 71, "name": "试销软件", "category_id": 0, "kind": "software", "version": 1,
		"stock": 100, "stock_cost": 20000, "unit_cost": 200, "sell_price": 1000, "base_price": 1000, "sales_channel": 2}]
	# 旧档里的总代招标单、改直销后新接的订单，第二次改渠道时须分别保留原报价。
	var old := {"id": 81, "kind": "tender", "client_name": "招标客户", "product_key": "own:71", "product_name": "试销软件", "qty": 10, "unit_price": 1000, "expires_in": 3}
	st.pending_orders = [old]
	MarketSim.set_own_product_channel(st, 71, 0)
	_assert(MarketSim.order_fulfill_preview(st, old).gross_rev == 8500 and MarketSim.tender_bid_preview(st, data, old).bid_total == 9520,
		"Order channels: switching to direct keeps the original fee on delivery and counteroffers")
	var direct := {"id": 82, "kind": "order", "client_name": "直销客户", "product_key": "own:71", "product_name": "试销软件", "qty": 10, "unit_price": 1000, "expires_in": 3}
	st.pending_orders.append(direct)
	MarketSim.set_own_product_channel(st, 71, 1)
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	_assert(MarketSim.order_payout(st, st.pending_orders[0]) == 8500 and MarketSim.order_payout(st, st.pending_orders[1]) == 10000,
		"Order channels: two orders for one product keep distinct quotes after save/load")
	var before := st.cash
	var manual := MarketSim.fulfill_order(st, 81)
	st.set_auto_ops_mode(3)
	MarketSim._run_auto_orders_if_enabled(st, [], data)
	_assert(manual.get("revenue", 0) == 8500 and st.pending_orders.is_empty() and st.cash == before + 18500,
		"Order channels: manual and automatic delivery each pay the locked amount")


func _test_distributor_pricing(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "渠道核价", 7511)
	st.rival_products = []
	var product := {"id": 1, "name": "旗舰", "category_id": 0, "kind": "software", "version": 4,
		"weighted_score": 98, "base_price": 1000, "sell_price": 1000, "unit_cost": 220,
		"stock": 2000, "stock_cost": 380000, "awareness": 100.0, "protection_level": 2, "sales_channel": 2, "bug_risk": 0}
	var partner := {"id": "haidian_stall", "name": "测试渠道", "kind_pref": "any", "base_units": 26}
	var rng := RandomNumberGenerator.new()
	for demand in [26, 50000]:
		var baseline := {}
		var forecast := 0
		for price in [1000, 1100, 2500]:
			st.own_products = [product.duplicate()]
			st.distributors = [partner.duplicate()]
			st.distributors[0].base_units = demand
			OperationsSim.set_own_product_price(st, 1, price)
			var quote: Dictionary = MarketSim.distributor_offers(st, data)[0].quote
			var est := int(MarketSim.available_distributors(st, data)[0].est_monthly_units)
			rng.seed = 7511
			var actual := MarketSim._settle_distributors_monthly(st, data, rng, [], 1.0)
			_assert(actual.units > 0 and actual.revenue == actual.units * quote.net_unit and st.own_products[0].sell_price == price, "Distributor pays quoted net amount without overriding retail price")
			if price == 1000:
				baseline = actual
				forecast = est
				_assert(quote.net_unit == 860 and actual.cogs == actual.units * 190, "Standard rebate and booked inventory costs apply")
			elif price == 1100:
				_assert(quote.net_unit == 946 and not quote.overpriced and quote.demand_mult == 1.0, "Ordinary premium keeps its full settlement price")
			else:
				_assert(quote.overpriced and est < forecast and actual.revenue - actual.cogs <= baseline.revenue - baseline.cogs, "2.5x markup never beats fair distributor margin, including tight bandwidth")
				_assert(actual.units < baseline.units if demand == 26 else actual.units == baseline.units, "Overpricing cuts demand even when a binding cap can mask it")
	var other := product.duplicate()
	other.merge({"id": 2, "name": "标准版", "weighted_score": 76}, true)
	st.own_products = [product.duplicate(), other]
	st.distributors = [partner.duplicate()]
	OperationsSim.set_own_product_price(st, 1, 2500)
	MarketSim._settle_distributors_monthly(st, data, rng, [], 1.0)
	_assert(st.distributors[0].last_product == "标准版", "Distributor prefers fair stock to an overpriced flagship")
	st.own_products = [product.duplicate()]
	var sales := MarketSim.settle_monthly_market(st, data, rng, [])
	var op: Dictionary = st.own_products[0]
	OperationsSim.set_own_product_price(st, 1, 2500)
	var net := MarketSim.product_last_month_net(st, op, false)
	_assert(sales.dist_units > 0 and op.store_last_month_sold > 0 and net.gross_profit == op.total_gross_profit, "Historical retail and distributor margins survive repricing")
	_assert(MarketSim.own_product_roi({"dev_cost": 100, "total_gross_profit": -30, "total_revenue": 500}).total_return == -30, "Losses cannot unlock profit milestones")


func _test_gamestate_backward_compat(data: DataLoader) -> void:
	# Partial v3 dict lacking optional fields must load cleanly with safe defaults
	var old_v2: Dictionary = {
		"save_version": GameState.SAVE_VERSION,
		"year": 1990,
		"month": 5,
		"company_name": "旧档科技",
		"cash": 250000,
	}
	var st_old: GameState = GameState.from_dict(old_v2)
	_assert(st_old != null, "GameState: old v2 save loads without error")
	_assert(int(st_old.office_facilities.get("lab", -1)) == 0 and int(st_old.office_facilities.get("sales", -1)) == 0 and int(st_old.office_facilities.get("mgmt", -1)) == 0, "GameState: old save defaults office_facilities to {lab:0,sales:0,mgmt:0}")
	_assert(st_old.acquired_rival_ids.is_empty() and st_old.ma_deals_done == 0 and st_old.last_store_overflow_pct == 0, "GameState: old save defaults Stage 3 fields safely")

	# Full Stage 3 round-trip
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "新档科技", 3001)
	st.office_facilities = {"lab": 2, "sales": 3, "mgmt": 1}
	st.acquired_rival_ids["2"] = true
	st.ma_deals_done = 2
	st.last_store_overflow_pct = 27
	var rt: GameState = GameState.from_dict(st.to_dict())
	_assert(rt != null and int(rt.office_facilities["lab"]) == 2 and int(rt.office_facilities["sales"]) == 3 and int(rt.office_facilities["mgmt"]) == 1, "GameState: round-trip preserves office_facilities")
	_assert(rt.acquired_rival_ids.has("2") and rt.ma_deals_done == 2 and rt.last_store_overflow_pct == 27, "GameState: round-trip preserves M&A and overflow fields")


func _test_districts_and_hotspots(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "商圈测试", 3002)
	st.cash = 3000000
	# Starter Lv.1 rented HQ (id=1) does NOT free-ride mixed CBD perks until upgraded to Lv.2+ or owned
	var d0: Dictionary = EstateSim.district_bonus_summary(st, data)
	_assert(is_equal_approx(float(d0["mall_traffic_mult"]), 1.0), "District 1984: 0 malls -> traffic mult 1.0")
	_assert(is_equal_approx(float(d0["office_tender_bonus"]), 0.0), "District 1984: Lv.1 rented starter HQ does not free-ride CBD tender bonus")
	_assert(is_equal_approx(float(d0["office_credit_bonus"]), 0.0), "District 1984: mixed hotspot inactive before 2001")
	EstateSim.upgrade_site(st, int(st.owned_sites[0]["landmark_id"]), data)
	var d0_up: Dictionary = EstateSim.district_bonus_summary(st, data)
	_assert(is_equal_approx(float(d0_up["office_tender_bonus"]), 0.16), "District 1984: upgraded Lv.2 mixed HQ activates +16% CBD tender rate")

	# Lease mall (id=0 硅街电子城) during 1984-1997 hotspot -> +16%
	_assert(bool(EstateSim.lease_landmark(st, data, 0, "store")["ok"]), "District: lease mall landmark 0")
	var d_mall_hot: Dictionary = EstateSim.district_bonus_summary(st, data)
	_assert(is_equal_approx(float(d_mall_hot["mall_traffic_mult"]), 1.16), "District 1984 mall hotspot: 1 mall -> 1.16x (got %.3f)" % float(d_mall_hot["mall_traffic_mult"]))

	# Out of mall hotspot (year 2000) -> +10%
	st.year = 2000
	var d_mall_norm: Dictionary = EstateSim.district_bonus_summary(st, data)
	_assert(is_equal_approx(float(d_mall_norm["mall_traffic_mult"]), 1.10), "District 2000 non-hotspot: 1 mall -> 1.10x (got %.3f)" % float(d_mall_norm["mall_traffic_mult"]))

	# Multiple malls cap at +24%
	st.year = 1996
	EstateSim.lease_landmark(st, data, 6, "store")
	var d_mall_cap: Dictionary = EstateSim.district_bonus_summary(st, data)
	_assert(is_equal_approx(float(d_mall_cap["mall_traffic_mult"]), 1.24), "District: 2 hotspot malls cap at 1.24x (got %.3f)" % float(d_mall_cap["mall_traffic_mult"]))

	# RD Office (id=9 学院路创新中心) in 1996-2012 hotspot -> +5 quality, 2020 -> +3, 2 sites capped at +7
	st.rival_sites.erase("3")
	st.rival_sites.erase("9")
	_assert(bool(EstateSim.lease_landmark(st, data, 3, "lab")["ok"]), "District: lease rd_office 3")
	var d_rd_hot: Dictionary = EstateSim.district_bonus_summary(st, data)
	_assert(int(d_rd_hot["rd_quality_bonus"]) == 5, "District 1996 rd_office hotspot: 1 site -> +5 quality (got %d)" % int(d_rd_hot["rd_quality_bonus"]))
	EstateSim.lease_landmark(st, data, 9, "lab")
	var d_rd_cap: Dictionary = EstateSim.district_bonus_summary(st, data)
	_assert(int(d_rd_cap["rd_quality_bonus"]) == 7, "District 1996 rd_office: 2 sites cap at +7 quality (got %d)" % int(d_rd_cap["rd_quality_bonus"]))
	st.year = 2020
	var d_rd_late: Dictionary = EstateSim.district_bonus_summary(st, data)
	_assert(int(d_rd_late["rd_quality_bonus"]) == 6, "District 2020 non-hotspot: 2 rd_office sites -> +6 quality")

	# Mixed 2001-2016 hotspot: +6% tender price, +15% credit
	st.year = 2008
	var d_mix_hot: Dictionary = EstateSim.district_bonus_summary(st, data)
	_assert(is_equal_approx(float(d_mix_hot["office_tender_price_bonus"]), 0.06) and is_equal_approx(float(d_mix_hot["office_credit_bonus"]), 0.15), "District 2008 mixed hotspot: +6% tender price and +15% credit")

	# Factory (id=2) extra -6% discount (cap -32% -> 0.68) and 2013-2026 +18% factory capacity
	st.year = 2010
	_assert(bool(EstateSim.lease_landmark(st, data, 2, "factory")["ok"]), "District: lease factory 2")
	var fac_cap_2010: int = EstateSim.total_factory_capacity(st)
	var hw_mult: float = EstateSim.hardware_cost_multiplier(st)
	_assert(hw_mult <= 0.79 and hw_mult >= 0.68, "District factory: hardware cost multiplier gets extra -6%% discount (got %.3f)" % hw_mult)
	st.year = 2018
	var fac_cap_2018: int = EstateSim.total_factory_capacity(st)
	_assert(fac_cap_2018 > int(round(float(fac_cap_2010) * 1.15)), "District 2018 factory hotspot: +18%% factory capacity (%d -> %d)" % [fac_cap_2010, fac_cap_2018])

	# Undeveloped vacant land MUST NOT count for district bonus
	var st_vac: GameState = TurnEngine.create_new_game(data, "heir", "空地隔离测试", 3003)
	st_vac.cash = 1000000
	st_vac.year = 1990
	EstateSim.buy_vacant_land(st_vac, data, 17) # mall vacant land
	var d_vac: Dictionary = EstateSim.district_bonus_summary(st_vac, data)
	_assert(int(d_vac["mall_count"]) == 0 and is_equal_approx(float(d_vac["mall_traffic_mult"]), 1.0), "District: undeveloped land_only plot grants 0 district bonus")

	# Landmark district info helper
	var lmi_hot: Dictionary = EstateSim.landmark_district_info(data.landmarks_by_id[0], 1988)
	var lmi_cool: Dictionary = EstateSim.landmark_district_info(data.landmarks_by_id[0], 2010)
	_assert(bool(lmi_hot["is_hotspot"]) and not bool(lmi_cool["is_hotspot"]), "District: landmark_district_info tracks era hotspot window accurately")
	_assert(not String(d_mix_hot["hotspot_label"]).is_empty(), "District: hotspot_label populated")


func _test_office_tier_and_facilities(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "总部设施测试", 3004)
	st.office_tier = 1
	var seats_t1: int = EstateSim.total_staff_capacity(st)
	_assert(TalentSim.effective_poach_min_rep(st) == 28, "Office Tier 1: poach min rep = 28")

	st.office_tier = 2
	var tb2: Dictionary = EstateSim.office_tier_bonuses(st)
	_assert(int(tb2["loyalty_shield"]) == 1 and int(tb2["extra_seats"]) == 2 and TalentSim.effective_poach_min_rep(st) == 24, "Office Tier 2: loyalty_shield=1, extra_seats=2, poach rep=24")
	_assert(EstateSim.total_staff_capacity(st) == seats_t1 + 2, "Office Tier 2: total_staff_capacity reflects +2 seats")

	st.office_tier = 3
	var tb3: Dictionary = EstateSim.office_tier_bonuses(st)
	_assert(int(tb3["loyalty_shield"]) == 2 and is_equal_approx(float(tb3["tender_price_bonus"]), 0.04) and TalentSim.effective_poach_min_rep(st) == 20, "Office Tier 3: loyalty_shield=2, tender +4%, poach rep=20")

	# Upgrade all 3 department facilities to their max levels (lab/mgmt Lv.3, sales Lv.6), verify costs & bonuses
	st.cash = 3000000
	var store_cap_0: int = EstateSim.total_store_capacity(st)
	var rd_b_0: float = EstateSim.total_rd_bonus(st)
	for dept in ["lab", "sales", "mgmt"]:
		var max_l: int = EstateSim.facility_max_level(dept)
		for lvl in range(1, max_l + 1):
			var expected_c: int = EstateSim.facility_upgrade_cost(st, dept, lvl)
			var cash_pre: int = st.cash
			var ur: Dictionary = EstateSim.upgrade_office_facility(st, dept)
			_assert(bool(ur["ok"]) and int(st.office_facilities[dept]) == lvl and (cash_pre - st.cash) == expected_c, "Facility %s Lv.%d upgrade succeeds and deducts exact cost" % [dept, lvl])
		var over: Dictionary = EstateSim.upgrade_office_facility(st, dept)
		_assert(not bool(over["ok"]), "Facility %s blocks upgrade past Lv.%d" % [dept, max_l])

	var fb: Dictionary = EstateSim.facility_bonuses(st)
	_assert(is_equal_approx(float(fb["rd_speed_bonus"]), 0.18) and int(fb["rd_quality_bonus"]) == 6, "Facility lab Lv.3: +18% rd speed, +6 quality")
	_assert(is_equal_approx(float(fb["sales_demand_bonus"]), 0.30) and int(fb["extra_store_capacity"]) == 110 and int(fb["extra_agency_slots"]) == 18, "Facility sales Lv.6: +30% demand, +110 store cap, +18 agency slots")
	_assert(is_equal_approx(float(fb["fixed_cost_discount"]), 0.12) and int(fb["affection_bonus"]) == 6, "Facility mgmt Lv.3: -12% fixed cost, +6 affection")
	_assert(EstateSim.total_store_capacity(st) == store_cap_0 + 110, "Facility sales Lv.6 adds +110 to total_store_capacity")
	# Base 4 + office_tier Lv.3 (+4) + sales facility Lv.6 (+18) + speculator perk (+2) = 28
	_assert(EstateSim.max_agency_slots(st) == 28, "Facility sales Lv.6 + Tier 3 + speculator expands agency slots -> 28 (got %d)" % EstateSim.max_agency_slots(st))
	_assert(is_equal_approx(EstateSim.total_rd_bonus(st), rd_b_0 + 0.18), "Facility lab Lv.3 adds +0.18 to total_rd_bonus")

	# Multi-path agency slot expansion: HQ upgrade (+1) + store lease (+2) / upgrade (+2) / buyout (+1) + cap 38
	var hq_id: int = int(st.owned_sites[0]["landmark_id"])
	var up_hq: Dictionary = EstateSim.upgrade_site(st, hq_id, data)
	_assert(bool(up_hq["ok"]) and EstateSim.max_agency_slots(st) == 29, "Agency slots: HQ Lv.1->2 adds +1 slot (28 -> 29, got %d)" % EstateSim.max_agency_slots(st))
	var mall_lm_id: int = -1
	for lm_s in data.landmarks:
		if String(lm_s.get("zone_type", "")) == "mall" and EstateSim.is_landmark_open(lm_s, st.year) and EstateSim.get_site_by_landmark(st, int(lm_s["id"])).is_empty():
			mall_lm_id = int(lm_s["id"])
			break
	if mall_lm_id >= 0:
		var lr_s: Dictionary = EstateSim.lease_landmark(st, data, mall_lm_id, "store")
		_assert(bool(lr_s["ok"]) and EstateSim.max_agency_slots(st) == 31, "Agency slots: leasing store adds +2 slots (29 -> 31, got %d)" % EstateSim.max_agency_slots(st))
		var up_st: Dictionary = EstateSim.upgrade_site(st, mall_lm_id, data)
		_assert(bool(up_st["ok"]) and EstateSim.max_agency_slots(st) == 33, "Agency slots: upgrading store Lv.1->2 adds +2 slots (31 -> 33, got %d)" % EstateSim.max_agency_slots(st))
		st.cash = 5000000
		var buy_st: Dictionary = EstateSim.buy_landmark(st, data, mall_lm_id, "store")
		_assert(bool(buy_st["ok"]) and EstateSim.max_agency_slots(st) == 34, "Agency slots: buying out Lv.2 store adds +1 owned slot (33 -> 34, got %d)" % EstateSim.max_agency_slots(st))
	# Verify store expansion scales past old 38 wall up to AGENCY_SLOT_CAP (60), SV yields 0, and expand_ready alert excludes own_products
	var st_cap60: GameState = GameState.from_dict(st.to_dict())
	st_cap60.owned_sites.append({"landmark_id": 900, "name": "旗舰卖场A", "role": "store", "mode": "owned", "level": 5})
	_assert(EstateSim.max_agency_slots(st_cap60) > 38 and EstateSim.max_agency_slots(st_cap60) <= EstateSim.AGENCY_SLOT_CAP, "Agency slots: expanding flagship stores scales cleanly past 38 (got %d)" % EstateSim.max_agency_slots(st_cap60))
	_assert(EstateSim.effective_slot_gain(st_cap60, 2, "sv") == 0, "Agency slots: SV landmark reports 0 ZGC agency slot gain")
	for k in range(1, 5):
		st_cap60.owned_sites.append({"landmark_id": 900 + k, "name": "旗舰卖场%d" % k, "role": "store", "mode": "owned", "level": 5})
	_assert(EstateSim.max_agency_slots(st_cap60) == EstateSim.AGENCY_SLOT_CAP and EstateSim.effective_slot_gain(st_cap60, 2, "zgc") == 0, "Agency slots: hard cap clamps cleanly at %d and reports 0 further gain (got %d)" % [EstateSim.AGENCY_SLOT_CAP, EstateSim.max_agency_slots(st_cap60)])
	st_cap60.turn_index = 24
	st_cap60.cash = 50000000
	st_cap60.agencies.clear()
	for oi in range(65):
		st_cap60.own_products.append({"id": 9000 + oi, "name": "自研%d" % oi, "obsolete": false, "stock": 100})
	var exp_alerts: Array = MarketSim.monthly_decision_alerts(st_cap60, data)
	var has_fake_exp: bool = false
	for ea in exp_alerts:
		if String((ea as Dictionary).get("kind", "")) == "expand_ready":
			has_fake_exp = true
	_assert(not has_fake_exp, "Agency slots: own_products & at-cap state do NOT trigger fake expand_ready alert")

	# Verify TurnEngine fixed cost discount actually reduces monthly rent
	var raw_rent: int = EstateSim.total_monthly_rent(st)
	var evs: Array = TurnEngine.advance_month(st, data)
	var paid_rent: int = int(st.last_month_summary.get("rent", raw_rent))
	_assert(paid_rent < raw_rent and int(st.last_month_summary.get("cost_saved", 0)) > 0, "TurnEngine: mgmt facility reduces monthly rent (%d -> %d)" % [raw_rent, paid_rent])
	_assert(evs.size() > 0, "TurnEngine: advance_month returns events")


func _test_market_no_dilution_soft_cap_trends_clearance(data: DataLoader) -> void:
	# 1. Anti-SKU-dilution test: 1 SKU vs 3 SKUs well below store_cap -> SKU #1 sells the SAME volume!
	var st1: GameState = TurnEngine.create_new_game(data, "heir", "单品对照", 3005)
	st1.cash = 500000
	st1.owned_sites[0]["store_capacity"] = 250
	var avail: Array = MarketSim.available_catalog(st1, data)
	var p0: int = int(avail[0]["pid"])
	var p1: int = int(avail[1]["pid"])
	var p2: int = int(avail[2]["pid"])
	MarketSim.sign_agency(st1, data, p0, 100)

	var st3: GameState = GameState.from_dict(st1.to_dict())
	MarketSim.sign_agency(st3, data, p1, 100)
	MarketSim.sign_agency(st3, data, p2, 100)

	var rng1: RandomNumberGenerator = RandomNumberGenerator.new()
	rng1.seed = 4242
	var rng3: RandomNumberGenerator = RandomNumberGenerator.new()
	rng3.seed = 4242
	MarketSim.settle_monthly_market(st1, data, rng1, [])
	MarketSim.settle_monthly_market(st3, data, rng3, [])
	var sold_solo: int = int(st1.agencies[0]["last_month_sold"])
	var sold_trio: int = int(st3.agencies[0]["last_month_sold"])
	_assert(sold_trio == sold_solo and sold_solo >= 5, "Market 3.3 Anti-Dilution: adding 2 more SKUs does NOT dilute SKU #1 (%d vs %d)" % [sold_trio, sold_solo])

	# 2. Soft store_cap ceiling & overflow pct
	var st_ov: GameState = TurnEngine.create_new_game(data, "heir", "客流溢出测试", 3006)
	st_ov.cash = 600000
	st_ov.owned_sites[0]["store_capacity"] = 65
	st_ov.sales_bonus = 1.8
	for i in range(4):
		MarketSim.sign_agency(st_ov, data, int(avail[i]["pid"]), 100)
	var rng_ov: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_ov.seed = 999
	var m_ov: Dictionary = MarketSim.settle_monthly_market(st_ov, data, rng_ov, [])
	_assert(int(m_ov["units"]) <= 65 and st_ov.last_store_overflow_pct > 0, "Market 3.3 Soft Ceiling: units capped <= store_cap (%d/65) and overflow_pct=%d%% recorded" % [int(m_ov["units"]), st_ov.last_store_overflow_pct])

	# 3. Trend tags: hotspot, fading, clearance
	var p_sample: Dictionary = data.catalog_by_pid[p0]
	var ret_m: int = int(p_sample["retire_month"])
	st_ov.turn_index = int(p_sample["release_month"]) + 2
	st_ov.category_markets[str(int(p_sample["category_id"]))] = {"capacity": 35000, "base": 10000, "trend_pct": 3.0}
	var tag_hot: Dictionary = MarketSim.catalog_trend_tag(st_ov, data, p_sample)
	_assert(String(tag_hot["code"]) == "hotspot" and String(tag_hot["label"]).find("风口") != -1, "Market 3.3 Trend Tag: detects 🔥 时代风口 (got %s)" % String(tag_hot["label"]))
	st_ov.turn_index = ret_m - 3
	var tag_fade: Dictionary = MarketSim.catalog_trend_tag(st_ov, data, p_sample)
	_assert(String(tag_fade["code"]) == "fading" and String(tag_fade["label"]).find("退潮") != -1, "Market 3.3 Trend Tag: detects ⏳ 临近退潮")
	st_ov.turn_index = ret_m + 1
	var tag_clr: Dictionary = MarketSim.catalog_trend_tag(st_ov, data, p_sample)
	_assert(String(tag_clr["code"]) == "clearance" and String(tag_clr["label"]).find("清仓") != -1, "Market 3.3 Trend Tag: detects 🏷️ 清仓期")

	# 4. One-click 65% clearance liquidation
	var ag_to_clr: Dictionary = st_ov.agencies[0]
	var clr_pid: int = int(ag_to_clr["pid"])
	var clr_stock: int = int(ag_to_clr["stock"])
	var clr_cost: int = int(ag_to_clr["cost_price"])
	var expected_pay: int = clr_stock * maxi(1, int(round(float(clr_cost) * 0.65)))
	st_ov.pending_orders.append({"id": 777, "product_key": "ag:%d" % clr_pid, "qty": 5, "unit_price": 1000, "client_name": "测试", "product_name": "测试", "expires_in": 2})
	var cash_pre_clr: int = st_ov.cash
	var ag_cnt_pre: int = st_ov.agencies.size()
	var clr_res: Dictionary = MarketSim.clearance_liquidate_agency(st_ov, clr_pid)
	var has_clr_order: bool = false
	for od_c in st_ov.pending_orders:
		if String(od_c.get("product_key", "")) == "ag:%d" % clr_pid:
			has_clr_order = true
	_assert(bool(clr_res["ok"]) and (st_ov.cash - cash_pre_clr) == expected_pay and st_ov.agencies.size() == ag_cnt_pre - 1 and not has_clr_order, "Market 3.3 Clearance: pays exact 65% salvage, removes slot & clears orders")
	# Verify zero-stock voluntary removal at full months_left (12 months) frees slot cleanly
	if not st_ov.agencies.is_empty():
		var z_pid: int = int(st_ov.agencies[0]["pid"])
		st_ov.agencies[0]["months_left"] = 12
		st_ov.agencies[0]["stock"] = 0
		var z_res: Dictionary = MarketSim.clearance_liquidate_agency(st_ov, z_pid)
		_assert(bool(z_res["ok"]) and int(z_res["payout"]) == 0 and String(z_res["msg"]).find("下架") != -1, "Market 3.3 Zero-Stock Clearance: frees slot immediately with clean delist message")


func _test_talent_mgmt_managers_traits(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "人才协同测试", 3007)
	st.cash = 1000000
	st.year = 1995
	st.reputation = 50
	var credit_base: int = StockSim.max_bank_credit(st, data)

	# Hire 顾明涛 (id=4, mgmt legend, biz=78) into mgmt room (fixture bypass)
	var h_mgmt: Dictionary = TalentSim.hire_talent(st, data, 4, "mgmt", true)
	_assert(bool(h_mgmt["ok"]), "Talent 3.4: hire mgmt legend 顾明涛")
	var mg_b: Dictionary = TalentSim.mgmt_bonus_summary(st)
	_assert(float(mg_b["cost_discount"]) > 0.05 and float(mg_b["cost_discount"]) <= 0.15, "Talent 3.4: mgmt cost_discount active with 1.5x elder mult (got %.3f)" % float(mg_b["cost_discount"]))
	_assert(is_equal_approx(float(mg_b["loyalty_shield_mult"]), 0.5), "Talent 3.4: mgmt avg_biz>=70 activates 0.5x loyalty_shield_mult")
	_assert(float(mg_b["credit_bonus"]) > 0.04 and float(mg_b["tender_bonus"]) > 0.04, "Talent 3.4: mgmt activates credit_bonus & tender_bonus")
	_assert(StockSim.max_bank_credit(st, data) > credit_base, "Talent 3.4: StockSim.max_bank_credit increases with mgmt staff (%d -> %d)" % [credit_base, StockSim.max_bank_credit(st, data)])

	# Legend trait hooks check
	var tb_qiu: Dictionary = TalentSim.legend_trait_bonus({"name": "谢伯川", "legendary": true, "role": "software"}, "software")
	var tb_ni: Dictionary = TalentSim.legend_trait_bonus({"name": "严光华", "legendary": true, "role": "hardware"}, "hardware")
	var tb_liu: Dictionary = TalentSim.legend_trait_bonus({"name": "陆承远", "legendary": true, "role": "hardware"}, "sales")
	var tb_wan: Dictionary = TalentSim.legend_trait_bonus({"name": "顾明涛", "legendary": true, "role": "management"}, "mgmt")
	_assert(int(tb_qiu["rd_quality"]) == 5, "Legend Trait: 谢伯川 software lead +5 quality")
	_assert(int(tb_ni["rd_quality"]) == 6 and is_equal_approx(float(tb_ni["hw_cost_discount"]), 0.05), "Legend Trait: 严光华 hardware lead +6 quality & -5% hw cost")
	_assert(is_equal_approx(float(tb_liu["sales_mult_bonus"]), 0.10), "Legend Trait: 陆承远 channel +10%")
	_assert(is_equal_approx(float(tb_wan["mgmt_cost_mult"]), 1.5), "Legend Trait: 顾明涛 mgmt 1.5x cost reduction")

	# Store manager assignment & biz_skill sales impact & auto-cleanup
	var h_sales: Dictionary = TalentSim.hire_talent(st, data, 12, "sales", true) # 孙致和 biz=92, sales legend +10%
	_assert(bool(h_sales["ok"]), "Talent 3.4: hire sales legend 孙致和")
	var best_mgr: Dictionary = TalentSim.best_store_manager(st)
	_assert(int(best_mgr.get("id", -1)) == 12, "Talent 3.4: best_store_manager recommends 孙致和")
	var asg_bad: Dictionary = EstateSim.assign_site_manager(st, 1, 4) # 顾明涛 is in mgmt, not sales
	_assert(not bool(asg_bad["ok"]), "Store Manager: rejects non-sales staff")
	var asg_ok: Dictionary = EstateSim.assign_site_manager(st, 1, 12)
	_assert(bool(asg_ok["ok"]) and int(EstateSim.get_site_manager(st, st.owned_sites[0]).get("id", -1)) == 12, "Store Manager: assigns 孙致和 to HQ cleanly")

	# Compare sales with high-biz manager (孙致和) vs low-biz sales staff (biz=45, unassigned)
	var st_hi: GameState = GameState.from_dict(st.to_dict())
	var st_lo: GameState = GameState.from_dict(st.to_dict())
	st_hi.owned_sites[0]["store_capacity"] = 300
	st_lo.owned_sites[0]["store_capacity"] = 300
	for m in st_lo.staff:
		if int(m["id"]) == 12:
			m["name"] = "普通销售员"
			m["legendary"] = false
			m["biz_skill"] = 45
	EstateSim.assign_site_manager(st_lo, 1, -1)
	var p0: int = int(MarketSim.available_catalog(st_hi, data)[0]["pid"])
	MarketSim.sign_agency(st_hi, data, p0, 100)
	MarketSim.sign_agency(st_lo, data, p0, 100)
	var r_hi: RandomNumberGenerator = RandomNumberGenerator.new()
	r_hi.seed = 555
	var r_lo: RandomNumberGenerator = RandomNumberGenerator.new()
	r_lo.seed = 555
	var m_hi: Dictionary = MarketSim.settle_monthly_market(st_hi, data, r_hi, [])
	var m_lo: Dictionary = MarketSim.settle_monthly_market(st_lo, data, r_lo, [])
	_assert(int(m_hi["units"]) > int(m_lo["units"]), "Talent 3.4: star biz_skill store manager sells more units than low-biz staff (%d vs %d)" % [int(m_hi["units"]), int(m_lo["units"])])

	# Reassigning manager away from sales auto-clears site["manager_talent_id"]
	TalentSim.reassign_room(st, 12, "lab")
	_assert(not st.owned_sites[0].has("manager_talent_id") and EstateSim.get_site_manager(st, st.owned_sites[0]).is_empty(), "Talent 3.4: reassigning manager out of sales clears manager_talent_id")


func _test_upgrade_lock(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "自研迭代锁", 7512)
	st.cash = 2000000
	st.staff.append({"id": 7512, "name": "主程", "room": "lab", "role": "software", "tech_skill": 80, "loyalty": 90})
	st.owned_sites.append({"landmark_id": 99, "mode": "leased", "role": "lab", "level": 1})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7512
	var first := OperationsSim.start_project(st, data, 0, "星火 1.0")
	_assert(first.ok and first.project.version == 1, "Upgrade lock fixture starts a new V1")
	if not first.ok:
		return
	first.project.progress = 100.0
	OperationsSim.settle_monthly_research(st, data, rng, [])
	var upgrade := OperationsSim.start_project(st, data, 0, "星火 2.0", [4, 4, 4], -1, true)
	_assert(upgrade.ok and upgrade.project.version == 2 and EstateSim.max_rd_projects(st) >= 2, "Upgrade lock fixture has V2 in progress and a free slot")
	if not upgrade.ok:
		return
	_assert(OperationsSim.predecessor_preview(st, 0).next_version == 2, "An unfinished V2 cannot advance the version preview to V3")
	var saved := st.to_dict()
	var duplicate := OperationsSim.start_project(st, data, 0, "星火 2.0", [4, 4, 4], -1, true)
	_assert(not duplicate.ok and st.cash == saved.cash and st.month_ledger == saved.month_ledger, "Repeated V2 cannot charge a second fee")
	_assert(st.next_project_id == saved.next_project_id and st.active_projects == saved.active_projects, "Repeated V2 leaves the project, slots and IDs unchanged")
	st = GameState.from_dict(saved)
	var renamed := OperationsSim.start_project(st, data, 0, "换名立项")
	_assert(not renamed.ok and st.cash == saved.cash and st.active_projects.size() == 1, "Reloading, renaming and changing retirement options cannot bypass the upgrade lock")
	var legacy := GameState.from_dict(saved)
	var old_duplicate: Dictionary = legacy.active_projects[0].duplicate(true)
	old_duplicate.id = legacy.next_project_id
	old_duplicate.version = 3
	legacy.active_projects.append(old_duplicate)
	legacy.next_project_id += 1
	legacy = GameState.from_dict(legacy.to_dict())
	OperationsSim.cancel_project(legacy, int(upgrade.project.id))
	_assert(legacy.active_projects.size() == 1 and not OperationsSim.start_project(legacy, data, 0).ok, "Old saves keep existing projects and remain locked until the last one leaves")
	var other := OperationsSim.start_project(st, data, 1, "并行研发")
	_assert(other.ok and st.active_projects.size() == 2, "Other categories can still use the free lab")
	OperationsSim.cancel_project(st, int(upgrade.project.id))
	var retry := OperationsSim.start_project(st, data, 0, "星火 2.0")
	_assert(retry.ok and retry.project.version == 2, "Cancellation reopens V2 without skipping a generation")
	if not retry.ok:
		return
	retry.project.progress = 100.0
	OperationsSim.settle_monthly_research(st, data, rng, [])
	var next := OperationsSim.start_project(st, data, 0, "星火 3.0")
	_assert(st.own_products.size() == 2 and next.ok and next.project.version == 3, "Shipping V2 unlocks V3 even when V1 stays on sale")


func _test_operations_lead_antidilution_and_v2v3_wave(data: DataLoader) -> void:
	# 1. Anti-dilution proof: solo star lead (谢伯川 tech=97) vs star lead + 2 junior engineers (tech=48)
	var st_solo: GameState = TurnEngine.create_new_game(data, "heir", "主程防稀释_单人", 3008)
	st_solo.cash = 500000
	st_solo.year = 1990
	st_solo.reputation = 50
	TalentSim.hire_talent(st_solo, data, 28, "lab", true) # 谢伯川 tech=97, software
	var st_team: GameState = GameState.from_dict(st_solo.to_dict())
	st_team.staff.append({"id": 9001, "name": "初级新人A", "role": "software", "room": "lab", "tech_skill": 48, "biz_skill": 50, "loyalty": 90, "monthly_salary": 300, "legendary": false})
	st_team.staff.append({"id": 9002, "name": "初级新人B", "role": "software", "room": "lab", "tech_skill": 48, "biz_skill": 50, "loyalty": 90, "monthly_salary": 300, "legendary": false})

	var pr_s: Dictionary = OperationsSim.start_project(st_solo, data, 0, "独狼文字", [4, 3, 3])
	var pr_t: Dictionary = OperationsSim.start_project(st_team, data, 0, "带队文字", [4, 3, 3])
	_assert(bool(pr_s["ok"]) and int((pr_s["project"] as Dictionary)["lead_talent_id"]) == 28, "Operations 3.4: auto-selects best_rd_lead 谢伯川")
	_assert(bool(pr_t["ok"]) and int((pr_t["project"] as Dictionary)["lead_talent_id"]) == 28, "Operations 3.4: team auto-selects 谢伯川 over juniors")

	# Finalize both with identical RNG
	var r1: RandomNumberGenerator = RandomNumberGenerator.new()
	r1.seed = 12345
	var r2: RandomNumberGenerator = RandomNumberGenerator.new()
	r2.seed = 12345
	var prod_solo: Dictionary = OperationsSim._finalize_product(st_solo, data, st_solo.active_projects[0], 97.0, 1, r1)
	var prod_team: Dictionary = OperationsSim._finalize_product(st_team, data, st_team.active_projects[0], 64.3, 3, r2)
	_assert(int(prod_team["weighted_score"]) >= int(prod_solo["weighted_score"]), "Operations 3.4 Anti-Dilution: adding 2 junior engineers NEVER drops quality (%d vs solo %d)" % [int(prod_team["weighted_score"]), int(prod_solo["weighted_score"])])

	# Firing project lead clears lead_talent_id cleanly
	TalentSim.fire_talent(st_team, 28)
	_assert(int(st_team.active_projects[0].get("lead_talent_id", -99)) == -1, "Operations 3.4: firing project lead clears lead_talent_id")

	# 2. V2 / V3 inheritance, quality floor, 4-month upgrade wave & auto-retire predecessor
	var st_v: GameState = TurnEngine.create_new_game(data, "heir", "代际换机测试", 3009)
	st_v.cash = 800000
	st_v.year = 1990
	st_v.reputation = 50
	TalentSim.hire_talent(st_v, data, 28, "lab", true)
	# Launch V1
	st_v.own_products.append({
		"id": st_v.next_product_id, "name": "代际文字 1.0", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 88, "unit_cost": 200, "base_price": 900, "sell_price": 900,
		"stock": 50, "age_months": 12, "total_sold": 1800, "total_revenue": 1620000,
	})
	st_v.next_product_id += 1
	st_v.category_max_version["0"] = 1

	var pv2: Dictionary = OperationsSim.predecessor_preview(st_v, 0)
	_assert(bool(pv2["has_predecessor"]) and int(pv2["next_version"]) == 2 and is_equal_approx(float(pv2["init_progress"]), 10.0), "Operations 3.5: V2 predecessor_preview shows 10% start progress")
	_assert(int(pv2["quality_floor"]) == 82, "Operations 3.5: Opus M2 V2 quality floor applies prev_best_q-6 anti-ratchet floor (got %d)" % int(pv2["quality_floor"]))

	var st_v2_res: Dictionary = OperationsSim.start_project(st_v, data, 0, "代际文字 2.0", [4, 3, 3], -1, true)
	_assert(bool(st_v2_res["ok"]) and is_equal_approx(float((st_v2_res["project"] as Dictionary)["progress"]), 10.0), "Operations 3.5: V2 project starts at 10% progress")

	# Advance until V2 launches
	for _m in range(8):
		TurnEngine.advance_month(st_v, data)
		if st_v.active_projects.is_empty():
			break
	_assert(st_v.own_products.size() == 1 and int(st_v.own_products[0]["version"]) == 2, "Operations 3.5: retire_predecessor=true auto-retires V1 upon V2 launch")
	var v2_prod: Dictionary = st_v.own_products[0]
	_assert(int(v2_prod.get("upgrade_wave_months", 0)) == 4 and float(v2_prod.get("upgrade_wave_boost", 0.0)) >= 0.16 and float(v2_prod.get("upgrade_wave_boost", 0.0)) <= 0.34, "Operations 3.5: V2 launches with 4-month upgrade wave boost (m=%d boost=%.2f)" % [int(v2_prod.get("upgrade_wave_months", 0)), float(v2_prod.get("upgrade_wave_boost", 0.0))])
	_assert(int(v2_prod["weighted_score"]) >= int(pv2["quality_floor"]), "Operations 3.5: V2 respects quality floor")

	# 2b. 买断品（acquired_from_rival）不算「正式上市前代」：下一代不得白拿品质保底 / 换机潮 / 前代底蕴
	var st_bq: GameState = TurnEngine.create_new_game(data, "heir", "买断前代测试", 3021)
	st_bq.cash = 2000000
	st_bq.staff.append({"id": 7771, "name": "买断测试主程", "room": "lab", "role": "software", "tech_skill": 45, "biz_skill": 40, "monthly_salary": 3000, "loyalty": 80})
	st_bq.own_products.append({
		"id": 9901, "name": "买断劲品 1.0", "category_id": 0, "kind": "software", "version": 1, "acquired_from_rival": true,
		"weighted_score": 92, "total_sold": 8000, "unit_cost": 100, "stock": 40, "stock_cost": 4000,
		"base_price": 900, "sell_price": 900, "age_months": 3, "launch_year": st_bq.year, "bug_risk": 4,
		"protection_level": 0, "sales_channel": 0, "awareness": 60.0,
	})
	var pv_bq: Dictionary = OperationsSim.predecessor_preview(st_bq, 0)
	_assert(not bool(pv_bq["has_predecessor"]) and int(pv_bq["quality_floor"]) == 0 and int(pv_bq["wave_months"]) == 0 and int(pv_bq["next_version"]) == 2, "Operations 3.5: bought rival product is not a shipped predecessor in preview (no floor / no wave, version stays continuous)")
	var rng_bq: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_bq.seed = 777
	MarketSim.settle_monthly_market(st_bq, data, rng_bq, [])
	_assert(int((st_bq.category_markets.get("0", {}) as Dictionary).get("prev_best_q", 0)) < 92, "Operations 3.5: monthly settlement never books a bought product's score as category heritage")
	var res_bq: Dictionary = OperationsSim.start_project(st_bq, data, 0, "自研二代", [4, 3, 3], 7771, true)
	_assert(bool(res_bq["ok"]) and is_zero_approx(float((res_bq["project"] as Dictionary)["progress"])), "Operations 3.5: own project after a buyout starts without inherited progress")
	(res_bq["project"] as Dictionary)["progress"] = 100.0
	OperationsSim.settle_monthly_research(st_bq, data, rng_bq, [])
	var own_bq: Dictionary = {}
	for p_bq in st_bq.own_products:
		if not bool((p_bq as Dictionary).get("acquired_from_rival", false)):
			own_bq = p_bq
	var bq_score: int = int(own_bq.get("weighted_score", -1))
	_assert(not own_bq.is_empty() and int(own_bq.get("version", 0)) == 2 and bq_score > 0 and bq_score < 80, "Operations 3.5: launch after a buyout gets no bought-product quality floor (got %d)" % bq_score)
	_assert(int(own_bq.get("upgrade_wave_months", -1)) == 0 and is_zero_approx(float(own_bq.get("upgrade_wave_boost", -1.0))), "Operations 3.5: no upgrade wave without a shipped predecessor")
	var her_bq: Dictionary = st_bq.category_markets.get("0", {})
	_assert(int(her_bq.get("prev_best_q", 0)) == bq_score and int(her_bq.get("prev_units", 8000)) < 8000, "Operations 3.5: retire-on-launch never books the bought product as heritage")
	# 主动下架买断品同样不写前代底蕴
	st_bq.own_products.append({
		"id": 9902, "name": "买断劲品 2.0", "category_id": 0, "kind": "software", "version": 1, "acquired_from_rival": true,
		"weighted_score": 95, "total_sold": 9000, "unit_cost": 100, "stock": 10, "stock_cost": 1000,
		"base_price": 900, "sell_price": 900, "age_months": 3, "launch_year": st_bq.year, "bug_risk": 4,
		"protection_level": 0, "sales_channel": 0, "awareness": 60.0,
	})
	var ret_bq: Dictionary = OperationsSim.retire_own_product(st_bq, 9902)
	_assert(bool(ret_bq["ok"]) and int((st_bq.category_markets.get("0", {}) as Dictionary).get("prev_best_q", 0)) == bq_score, "Operations 3.5: retiring a bought product leaves category heritage untouched")

	# 2c. 追加攻坚经费：临近完工时不得倒扣进度
	var st_inj: GameState = TurnEngine.create_new_game(data, "heir", "追加经费测试", 3022)
	st_inj.cash = 3000000
	st_inj.staff.append({"id": 7791, "name": "经费测试主程", "room": "lab", "role": "software", "tech_skill": 55, "biz_skill": 50, "monthly_salary": 3000, "loyalty": 80})
	var res_inj: Dictionary = OperationsSim.start_project(st_inj, data, 0, "临门一脚", [4, 3, 3], 7791)
	var proj_inj: Dictionary = res_inj["project"]
	proj_inj["progress"] = 99.0
	var cash_inj: int = st_inj.cash
	var inj_r: Dictionary = OperationsSim.inject_project_funding(st_inj, int(proj_inj["id"]))
	_assert(bool(inj_r["ok"]) and st_inj.cash == cash_inj - int(inj_r["cost"]) and float(proj_inj["progress"]) >= 99.0, "DOS R&D: inject_project_funding never lowers progress of a near-complete project")

	# Verify upgrade_wave_months decrements monthly in MarketSim
	var rng_w: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_w.seed = 777
	MarketSim.settle_monthly_market(st_v, data, rng_w, [])
	_assert(int(v2_prod.get("upgrade_wave_months", -1)) == 3, "Operations 3.5: upgrade_wave_months decrements monthly (4 -> 3)")

	# V3 starts at 20% progress
	var pr_v3: Dictionary = OperationsSim.start_project(st_v, data, 0, "代际文字 3.0", [4, 3, 3])
	_assert(bool(pr_v3["ok"]) and is_equal_approx(float((pr_v3["project"] as Dictionary)["progress"]), 20.0), "Operations 3.5: V3 project starts at 20% progress")


func _test_strategic_ma(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "并购巨鳄", 3010)
	_assert(not RivalrySim.can_acquire_rivals(st), "M&A 3.6: locked in 1984 with low rep and no IPO")

	# Unlock via year >= 1992
	st.year = 1993
	st.reputation = 55
	st.cash = 50000000
	_assert(RivalrySim.can_acquire_rivals(st), "M&A 3.6: unlocked in 1993")

	# Target rival id=2 (五通科技公司 — has legends 顾明涛 & 纪永安)
	var target_rid: int = 2
	# Ensure rival occupies a landmark and has a product
	st.rival_sites["5"] = {"rival_id": target_rid, "rival_name": "五通科技公司", "landmark_id": 5, "landmark_name": "知春商办中心", "since_date": "1985年01月", "level": 1}
	for rv in st.rivals:
		if int(rv["id"]) == target_rid:
			rv["cash"] = 220000 # distressed -> 1.15x
			rv["reputation"] = 22
	var pv_dist: Dictionary = RivalrySim.ma_buyout_preview(st, data, target_rid)
	_assert(bool(pv_dist["ok"]) and is_equal_approx(float(pv_dist["premium"]), 1.15), "M&A 3.6: distressed rival priced at 1.15x buyout premium")

	# Financing blocked before IPO
	var fin_blocked: Dictionary = RivalrySim.acquire_rival(st, data, target_rid, true)
	_assert(not bool(fin_blocked["ok"]), "M&A 3.6: 60/40 financing blocked before IPO")

	# Execute cash M&A
	var sites_before: int = st.owned_sites.size()
	var rd_before: float = st.rd_bonus
	var news_before: int = st.newspapers.size()
	var acq_res: Dictionary = RivalrySim.acquire_rival(st, data, target_rid, false)
	_assert(bool(acq_res["ok"]), "M&A 3.6: cash acquisition succeeds (%s)" % String(acq_res.get("msg", "")))
	_assert(RivalrySim.is_rival_acquired(st, target_rid) and st.ma_deals_done == 1, "M&A 3.6: marks rival acquired and increments ma_deals_done")
	_assert(st.owned_sites.size() > sites_before and not st.rival_sites.has("5"), "M&A 3.6: transfers rival landmark to owned_sites")
	_assert(st.rd_bonus > rd_before, "M&A 3.6: grants patent R&D boost")
	_assert((acq_res["recruited_legends"] as Array).size() >= 1, "M&A 3.6: recruits rival company legends")
	_assert(st.newspapers.size() >= news_before and String(st.newspapers[0]["headline"]).find("并购号外") != -1, "M&A 3.6: publishes M&A Extra newspaper headline")

	# Verify acquired rival excluded from active_rivals, rankings & monthly stepping
	for act_r in RivalAiSim.active_rivals(st):
		_assert(int(act_r["id"]) != target_rid, "M&A 3.6: acquired rival excluded from active_rivals")
	var rk: Dictionary = RivalAiSim.company_rankings(st, data)
	for row in rk["list"]:
		_assert(String(row["name"]) != "五通科技公司", "M&A 3.6: acquired rival excluded from rankings")

	# Test IPO 60% cash + 40% loan M&A on rival id=3 (思维发展公司)
	st.ipo_completed = true
	var pv3: Dictionary = RivalrySim.ma_buyout_preview(st, data, 3)
	var cash_pre3: int = st.cash
	var debt_pre3: int = st.debt
	var acq3: Dictionary = RivalrySim.acquire_rival(st, data, 3, true)
	_assert(bool(acq3["ok"]) and (cash_pre3 - st.cash) == int(pv3["finance_cash"]) and (st.debt - debt_pre3) == int(pv3["finance_loan"]), "M&A 3.6: IPO financing pays 60% cash + 40% loan")


func _test_npc_immersion_and_newspaper_quotes(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "代入感测试", 3011)

	# 4 archetypes
	_assert(NpcEventSim.staff_archetype({"name": "谢伯川", "tech_skill": 97, "biz_skill": 91}) == "tech_purist", "NPC 3.7: 谢伯川 -> tech_purist")
	_assert(NpcEventSim.staff_archetype({"name": "方凌霄", "tech_skill": 93, "biz_skill": 89, "loyalty": 62, "legendary": true}) == "ambitious_star", "NPC 3.7: 方凌霄 -> ambitious_star")
	_assert(NpcEventSim.staff_archetype({"name": "顾明涛", "tech_skill": 91, "biz_skill": 78, "loyalty": 99}) == "loyal_veteran", "NPC 3.7: 顾明涛 -> loyal_veteran")
	_assert(NpcEventSim.staff_archetype({"name": "纪永安", "tech_skill": 92, "biz_skill": 75, "loyalty": 90}) == "profit_driven", "NPC 3.7: 纪永安 -> profit_driven")
	_assert(NpcEventSim.staff_archetype_label("tech_purist") == "技术偏执", "NPC 3.7: archetype Chinese label")

	# 10+ distinct benchmark rival CEO names (博雅 not 方正)
	var ceo_set: Dictionary = {}
	for rv in st.rivals:
		var cname: String = NpcEventSim.rival_ceo_name(rv)
		_assert(cname.find("方正") == -1, "NPC 3.7: no legacy 方正 in CEO names")
		ceo_set[cname] = true
	_assert(ceo_set.size() >= 10, "NPC 3.7: >= 10 distinct rival CEO names (got %d)" % ceo_set.size())
	_assert(NpcEventSim.rival_ceo_name({"id": 4, "name": "博雅照排公司"}) == "王教授（首席顾问）", "NPC 3.7: 博雅 CEO preserved")

	# Rival contextual dialogues (M&A & price war)
	var d_ma: String = NpcEventSim.rival_dialogue_line(st, st.rivals[0], "ma_negotiation")
	var d_pw: String = NpcEventSim.rival_dialogue_line(st, st.rivals[0], "price_war")
	_assert(not d_ma.is_empty() and d_ma != d_pw, "NPC 3.7: rival_dialogue_line supports ma_negotiation & price_war contexts")

	# 每条友商专属台词都必须是完整台词（非空、含引号、含公司名）。
	# 判据说明：格式串缺占位符却仍 % cname 时，Godot 报 "not all arguments converted" 并把结果回退为参数本身，
	# 台词会退化成裸公司名（无引号、无正文），因此额外断言必须以「引号开头」且长度足够。
	for rv_dl in st.rivals:
		var d_rel: String = NpcEventSim.rival_dialogue_line(st, rv_dl)
		var rv_nm: String = String(rv_dl.get("name", "?"))
		_assert(not d_rel.is_empty() and d_rel.begins_with("“"), "NPC 3.7: rival_dialogue_line is a full quoted line for %s" % rv_nm)
		_assert(d_rel.find(st.company_name) != -1, "NPC 3.7: rival_dialogue_line carries company name for %s" % rv_nm)
	# 定向覆盖 2021 年后才成立的 AI 时代友商（开局 rivals 里不存在，须显式构造）
	for late_nm in ["灵境智能算力", "启元智能科技"]:
		var d_late: String = NpcEventSim.rival_dialogue_line(st, {"name": late_nm, "relation": 20, "style": "研发型", "cash": 3200000})
		_assert(d_late.begins_with("“") and d_late.length() > 30 and d_late.find(st.company_name) != -1, "NPC 3.7: %s AI-era dialogue is a full line with company name" % late_nm)

	# Staff situational dialogues + legend dialogue + office bubbles
	var m_qiu: Dictionary = {"id": 28, "name": "谢伯川", "room": "lab", "loyalty": 90, "affection": 50, "tech_skill": 97, "biz_skill": 91}
	var line_leg: String = NpcEventSim.staff_dialogue_line(st, m_qiu)
	_assert(line_leg.find("代码") != -1, "NPC 3.7: 谢伯川 custom legend line")
	st.cash = 5000
	var line_crunch: String = NpcEventSim.staff_dialogue_line(st, m_qiu)
	_assert(line_crunch.find("现金") != -1 or line_crunch.find("紧") != -1, "NPC 3.7: cash crunch situational line")
	st.cash = 500000
	m_qiu["loyalty"] = 45
	var line_poach: String = NpcEventSim.staff_dialogue_line(st, m_qiu)
	_assert(line_poach.find("猎头") != -1, "NPC 3.7: poaching warning situational line")
	m_qiu["loyalty"] = 90
	m_qiu["affection"] = 65
	st.ma_deals_done = 1
	var line_ma: String = NpcEventSim.staff_dialogue_line(st, m_qiu)
	_assert(line_ma.find("并购") != -1, "NPC 3.7: post-M&A situational line")
	st.ma_deals_done = 0
	st.ipo_completed = true
	var line_ipo: String = NpcEventSim.staff_dialogue_line(st, m_qiu)
	_assert(line_ipo.find("IPO") != -1, "NPC 3.7: post-IPO situational line")

	var rng_b: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_b.seed = 42
	for rm in ["lab", "sales", "mgmt"]:
		var bub: String = NpcEventSim.random_office_bubble(st, {"id": 1, "name": "测试员", "room": rm, "loyalty": 80}, rng_b)
		_assert(not bub.is_empty() and bub.length() <= 28, "NPC 3.7: random_office_bubble concise for room %s (%s)" % [rm, bub])

	# Newspaper quotes real lead name & rival CEO name
	st.turn_index = 12
	var ed_lead: Dictionary = RivalAiSim.generate_monthly_newspaper(st, data, {"revenue": 20000, "units": 20}, [
		{"type": "research_completed", "title": "自研新品发布！", "lead_name": "谢伯川", "text": "【超级文字 1.0】正式上市！"}
	])
	_assert(String(ed_lead["lead_story"]).find("谢伯川") != -1, "Newspaper 3.7: quotes real project lead name in lead story")
	var ed_rv: Dictionary = RivalAiSim.generate_monthly_newspaper(st, data, {"revenue": 20000, "units": 20}, [
		{"type": "rival_launch", "title": "劲敌新品发布", "rival_name": "博雅照排公司", "product_name": "博雅排版 2.0", "category_name": "桌面出版", "text": "博雅照排公司推出新品。"}
	])
	_assert(String(ed_rv["lead_story"]).find("王教授") != -1, "Newspaper 3.7: quotes real rival CEO name in lead story")

	# v2.5 Deep Optimization Guards: assign_mission room cap, mgmt biz training, protagonist perks, bulk restock, repurpose/sell
	var st_v25: GameState = TurnEngine.create_new_game(data, "researcher", "深度护栏科技", 2525)
	st_v25.cash = 1000000
	var cands_v25: Array = TalentSim.available_candidates(st_v25, data)
	if cands_v25.size() >= 2:
		TalentSim.hire_talent(st_v25, data, int(cands_v25[0]["id"]), "mgmt")
		TalentSim.hire_talent(st_v25, data, int(cands_v25[1]["id"]), "mgmt")
		var m_a: Dictionary = st_v25.staff[0]
		var m_b: Dictionary = st_v25.staff[1]
		var biz_pre: int = int(m_a.get("biz_skill", 60))
		var tr_m: Dictionary = NpcEventSim.train_staff(st_v25, int(m_a["id"]))
		_assert(bool(tr_m["ok"]) and int(m_a["biz_skill"]) > biz_pre, "v2.5 Guard: mgmt staff training raises biz_skill (%d -> %d)" % [biz_pre, int(m_a["biz_skill"])])
		var rng_m: RandomNumberGenerator = RandomNumberGenerator.new()
		rng_m.seed = 99
		var mis1: Dictionary = NpcEventSim.interact_with_staff(st_v25, int(m_a["id"]), "assign_mission", rng_m)
		var mis2: Dictionary = NpcEventSim.interact_with_staff(st_v25, int(m_b["id"]), "assign_mission", rng_m)
		_assert(bool(mis1["ok"]) and not bool(mis2["ok"]), "v2.5 Guard: assign_mission capped at 1 per room per turn (anti-spam)")
	var perk_res: Dictionary = EstateSim.protagonist_perk_info("researcher")
	_assert(is_equal_approx(float(perk_res.get("rd_v1_cost_disc", 0.0)), 0.30), "v2.5 Guard: researcher protagonist V1 R&D -30% perk active")
	_assert(data.catalog_products.size() >= 120 and data.companies.size() >= 36 and data.talents.size() >= 65 and data.stocks.size() >= 26 and data.era_events.size() >= 25, "v2.5 Content Pool: expanded 2000-2026 catalogs/rivals/talents/stocks/events verified")


func _test_optimized_vs_naive_balance(data: DataLoader) -> void:
	# Compare 36 months of Optimized setup (matched districts + facilities + star lead/manager + mgmt) vs Naive setup
	var st_opt: GameState = TurnEngine.create_new_game(data, "heir", "精耕科技", 8888)
	var st_nav: GameState = TurnEngine.create_new_game(data, "heir", "粗放科技", 8888)
	st_opt.cash = 600000
	st_nav.cash = 600000
	st_opt.reputation = 30
	st_nav.reputation = 30
	st_opt.rival_sites.erase("3")
	st_nav.rival_sites.erase("3")

	# Optimized: lease mall (0) + rd_office (3), upgrade lab/sales/mgmt Lv.1, hire strong matched staff + assign store manager + mgmt
	EstateSim.lease_landmark(st_opt, data, 0, "store")
	EstateSim.lease_landmark(st_opt, data, 3, "lab")
	EstateSim.upgrade_office_facility(st_opt, "lab")
	EstateSim.upgrade_office_facility(st_opt, "sales")
	EstateSim.upgrade_office_facility(st_opt, "mgmt")
	st_opt.staff.append({"id": 8001, "name": "谢伯川", "role": "software", "room": "lab", "tech_skill": 97, "biz_skill": 85, "loyalty": 92, "affection": 60, "monthly_salary": 900, "legendary": true})
	st_opt.staff.append({"id": 8002, "name": "孙致和", "role": "sales", "room": "sales", "tech_skill": 75, "biz_skill": 92, "loyalty": 90, "affection": 60, "monthly_salary": 700, "legendary": true})
	st_opt.staff.append({"id": 8003, "name": "顾明涛", "role": "management", "room": "mgmt", "tech_skill": 85, "biz_skill": 82, "loyalty": 96, "affection": 60, "monthly_salary": 760, "legendary": true})
	EstateSim.assign_site_manager(st_opt, 0, 8002)

	# Naive: same staff count (3) but weak mismatched roles, no facilities, no manager, no mgmt, no rd_office/mall
	st_nav.staff.append({"id": 8101, "name": "新人甲", "role": "hardware", "room": "lab", "tech_skill": 60, "biz_skill": 52, "loyalty": 85, "affection": 40, "monthly_salary": 900, "legendary": false})
	st_nav.staff.append({"id": 8102, "name": "新人乙", "role": "software", "room": "sales", "tech_skill": 60, "biz_skill": 50, "loyalty": 85, "affection": 40, "monthly_salary": 700, "legendary": false})
	st_nav.staff.append({"id": 8103, "name": "新人丙", "role": "hardware", "room": "lab", "tech_skill": 58, "biz_skill": 50, "loyalty": 85, "affection": 40, "monthly_salary": 760, "legendary": false})

	var avail_p: Array = MarketSim.available_catalog(st_opt, data)
	for st_i in [st_opt, st_nav]:
		MarketSim.sign_agency(st_i, data, int(avail_p[0]["pid"]), 40)
		MarketSim.sign_agency(st_i, data, int(avail_p[1]["pid"]), 40)
		OperationsSim.start_project(st_i, data, 0, "", [4, 3, 3])

	for _m in range(36):
		for st_i in [st_opt, st_nav]:
			if not st_i.pending_era_event.is_empty():
				ProgressionSim.apply_era_choice(st_i, 1)
			if not st_i.pending_npc_event.is_empty():
				NpcEventSim.apply_npc_choice(st_i, 0)
			for ag in st_i.agencies:
				if int(ag["stock"]) < 30 and st_i.cash > 40000:
					MarketSim.restock_agency(st_i, int(ag["pid"]), 40)
				if int(ag["months_left"]) <= 2 and st_i.cash > 15000:
					MarketSim.renew_agency(st_i, data, int(ag["pid"]))
			for op in st_i.own_products:
				if int(op["stock"]) < 50 and st_i.cash > 40000:
					OperationsSim.restock_own_product(st_i, int(op["id"]), 80)
			if st_i.active_projects.is_empty() and st_i.own_products.size() < 2 and int(st_i.category_max_version.get("0", 0)) < 2 and st_i.cash > 80000:
				OperationsSim.start_project(st_i, data, 0, "", [4, 3, 3], -1, true)
			TurnEngine.advance_month(st_i, data)

	var opt_q: int = int(st_opt.own_products[0]["weighted_score"]) if not st_opt.own_products.is_empty() else 0
	var nav_q: int = int(st_nav.own_products[0]["weighted_score"]) if not st_nav.own_products.is_empty() else 0
	print("[Balance 3.8: 36M Optimized vs Naive] Opt: Q=%d Rev=%s NW=%s | Naive: Q=%d Rev=%s NW=%s" % [
		opt_q, ThemeFactory.fmt_compact_money(st_opt.total_revenue), ThemeFactory.fmt_compact_money(st_opt.net_worth(data)),
		nav_q, ThemeFactory.fmt_compact_money(st_nav.total_revenue), ThemeFactory.fmt_compact_money(st_nav.net_worth(data)),
	])
	_assert(opt_q >= nav_q + 10, "Balance 3.8: Optimized lead+rd_office+lab facility produces significantly higher quality (%d vs %d)" % [opt_q, nav_q])
	_assert(st_opt.total_revenue > int(round(float(st_nav.total_revenue) * 1.20)), "Balance 3.8: Optimized setup achieves >= +20%% higher 36M revenue (%d vs %d)" % [st_opt.total_revenue, st_nav.total_revenue])


func _test_dos_rd_mechanics(data: DataLoader) -> void:
	# 1. DOS category_tech_req & 3-tier budget_tier cost scaling
	var cat0: Dictionary = data.categories_by_id.get(0, {})
	var cat_hi: Dictionary = data.categories_by_id.get(15, data.categories[data.categories.size() - 1])
	var req0: int = OperationsSim.category_tech_req(cat0)
	var req_hi: int = OperationsSim.category_tech_req(cat_hi)
	_assert(req0 >= 18 and req0 <= 86 and req_hi > req0, "DOS R&D: category_tech_req scales with coeff (%d -> %d)" % [req0, req_hi])

	var st_a: GameState = TurnEngine.create_new_game(data, "tsinghua", "重金测试", 4101)
	var st_b: GameState = TurnEngine.create_new_game(data, "tsinghua", "精简测试", 4101)
	st_a.cash = 2000000
	st_b.cash = 2000000
	var c_low: int = OperationsSim.estimate_project_cost(st_a, data, 0, 0)
	var c_mid: int = OperationsSim.estimate_project_cost(st_a, data, 0, 1)
	var c_hi: int = OperationsSim.estimate_project_cost(st_a, data, 0, 2)
	_assert(c_low < c_mid and c_mid < c_hi, "DOS R&D: budget tier costs strictly ordered (%d < %d < %d)" % [c_low, c_mid, c_hi])

	# 2. Tier 2 heavy funding vs Tier 0 lean funding: faster progress & higher quality
	st_a.staff.append({"id": 701, "name": "主程甲", "role": "software", "room": "lab", "tech_skill": 78, "biz_skill": 40, "loyalty": 85, "monthly_salary": 1000})
	st_b.staff.append({"id": 701, "name": "主程甲", "role": "software", "room": "lab", "tech_skill": 78, "biz_skill": 40, "loyalty": 85, "monthly_salary": 1000})
	var r_hi: Dictionary = OperationsSim.start_project(st_a, data, 0, "重金字处理 1.0", [4, 3, 3], 701, false, 2)
	var r_lo: Dictionary = OperationsSim.start_project(st_b, data, 0, "精简字处理 1.0", [4, 3, 3], 701, false, 0)
	_assert(bool(r_hi["ok"]) and bool(r_lo["ok"]), "DOS R&D: start_project succeeds for tier 2 and tier 0")
	var ev_a: Array = []
	var ev_b: Array = []
	var rng_a: RandomNumberGenerator = RandomNumberGenerator.new()
	var rng_b: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_a.seed = 999
	rng_b.seed = 999
	OperationsSim.settle_monthly_research(st_a, data, rng_a, ev_a)
	OperationsSim.settle_monthly_research(st_b, data, rng_b, ev_b)
	var p_a1: float = float(st_a.active_projects[0]["progress"]) if not st_a.active_projects.is_empty() else 100.0
	var p_b1: float = float(st_b.active_projects[0]["progress"]) if not st_b.active_projects.is_empty() else 100.0
	_assert(p_a1 > p_b1, "DOS R&D: Tier 2 heavy funding advances faster than Tier 0 (%.1f%% vs %.1f%%)" % [p_a1, p_b1])
	for _m in range(10):
		if st_a.own_products.is_empty():
			OperationsSim.settle_monthly_research(st_a, data, rng_a, ev_a)
		if st_b.own_products.is_empty():
			OperationsSim.settle_monthly_research(st_b, data, rng_b, ev_b)
	_assert(not st_a.own_products.is_empty() and not st_b.own_products.is_empty(), "DOS R&D: both projects finalize into own_products")
	var q_hi: int = int(st_a.own_products[0]["weighted_score"])
	var q_lo: int = int(st_b.own_products[0]["weighted_score"])
	_assert(q_hi > q_lo, "DOS R&D: Tier 2 heavy funding yields higher quality than Tier 0 (%d vs %d)" % [q_hi, q_lo])
	_assert(not String(st_a.own_products[0].get("media_rating", "")).is_empty() and not String(st_a.own_products[0].get("media_review", "")).is_empty(), "DOS R&D: finalized product includes media_rating and media_review")

	# 3. Priority project, mid-dev funding boost (once/project), and cancel refund
	st_a.owned_sites.append({"landmark_id": 99, "name": "独立研发楼", "mode": "rent", "role": "lab", "level": 2, "staff_capacity": 16, "monthly_rent": 3000})
	var p1_res: Dictionary = OperationsSim.start_project(st_a, data, 0, "项目一", [4, 3, 3], 701, false, 1)
	var p2_res: Dictionary = OperationsSim.start_project(st_a, data, 1, "项目二", [4, 3, 3], 701, false, 1)
	_assert(bool(p1_res["ok"]) and bool(p2_res["ok"]) and st_a.active_projects.size() == 2, "DOS R&D: 2 parallel active projects created")
	var pid1: int = int(st_a.active_projects[0]["id"])
	var pid2: int = int(st_a.active_projects[1]["id"])
	_assert(bool(OperationsSim.set_priority_project(st_a, pid2)["ok"]), "DOS R&D: set_priority_project switches priority to project 2")
	_assert(not bool(st_a.active_projects[0]["is_priority"]) and bool(st_a.active_projects[1]["is_priority"]), "DOS R&D: only project 2 is marked priority")
	# Priority project advances faster than non-priority in parallel settle (normalize by total_months since p1 is V2 iterative and p2 is V1)
	st_a.active_projects[0]["lab_event_triggered"] = true
	st_a.active_projects[1]["lab_event_triggered"] = true
	var p1_pre_s: float = float(st_a.active_projects[0]["progress"])
	var p2_pre_s: float = float(st_a.active_projects[1]["progress"])
	OperationsSim.settle_monthly_research(st_a, data, rng_a, ev_a)
	if st_a.active_projects.size() == 2:
		var p1_work: float = (float(st_a.active_projects[0]["progress"]) - p1_pre_s) * float(st_a.active_projects[0]["total_months"])
		var p2_work: float = (float(st_a.active_projects[1]["progress"]) - p2_pre_s) * float(st_a.active_projects[1]["total_months"])
		_assert(p2_work > p1_work, "DOS R&D: priority project advances faster in parallel mode (%.1f vs %.1f)" % [p2_work, p1_work])
	var prog_before_boost: float = float(st_a.active_projects[0]["progress"])
	var boost1: Dictionary = OperationsSim.inject_project_funding(st_a, pid1)
	var boost2: Dictionary = OperationsSim.inject_project_funding(st_a, pid1)
	_assert(bool(boost1["ok"]) and float(st_a.active_projects[0]["progress"]) >= minf(96.0, prog_before_boost + 9.9), "DOS R&D: inject_project_funding adds +10%% progress")
	_assert(not bool(boost2["ok"]), "DOS R&D: inject_project_funding enforces once-per-project cap")
	var cash_before_cancel: int = st_a.cash
	var can_res: Dictionary = OperationsSim.cancel_project(st_a, pid1)
	_assert(bool(can_res["ok"]) and st_a.active_projects.size() == 1 and st_a.cash > cash_before_cancel, "DOS R&D: cancel_project removes project and refunds cash (%d -> %d)" % [cash_before_cancel, st_a.cash])

	# 4. Patent out-licensing (score gate, upfront + 12m royalties, cooldown, max-2, acquired cleanup) & packaging upgrade
	var op0: Dictionary = st_a.own_products[0]
	var op0_id: int = int(op0["id"])
	op0["weighted_score"] = 68
	_assert(not bool(OperationsSim.license_out_product_patent(st_a, data, op0_id)["ok"]), "DOS R&D: patent licensing rejected below 72 score")
	op0["weighted_score"] = 84
	var cash_pre_pat: int = st_a.cash
	var lic1: Dictionary = OperationsSim.license_out_product_patent(st_a, data, op0_id)
	_assert(bool(lic1["ok"]) and st_a.cash > cash_pre_pat and st_a.active_patent_royalties.size() == 1, "DOS R&D: patent licensing pays upfront and registers 6m royalty")
	_assert(not bool(OperationsSim.license_out_product_patent(st_a, data, op0_id)["ok"]), "DOS R&D: patent licensing enforces 3-month cooldown")
	st_a.turn_index += 3
	var lic2: Dictionary = OperationsSim.license_out_product_patent(st_a, data, op0_id)
	_assert(bool(lic2["ok"]) and st_a.active_patent_royalties.size() == 2, "DOS R&D: second patent license succeeds after cooldown")
	st_a.turn_index += 4
	_assert(not bool(OperationsSim.license_out_product_patent(st_a, data, op0_id)["ok"]), "DOS R&D: patent licensing enforces max 2 licensees per product")

	var roy_events: Array = []
	var cash_pre_roy: int = st_a.cash
	var paid_roy: int = OperationsSim.settle_monthly_patent_royalties(st_a, roy_events)
	_assert(paid_roy > 0 and st_a.cash == cash_pre_roy + paid_roy and int(st_a.active_patent_royalties[0]["months_left"]) == 5, "DOS R&D: settle_monthly_patent_royalties pays monthly fee and decrements months_left")
	# Save/load round-trip preserves active_patent_royalties
	var rt_pat: GameState = GameState.from_dict(st_a.to_dict())
	_assert(rt_pat != null and rt_pat.active_patent_royalties.size() == 2, "DOS R&D: GameState save/load preserves active_patent_royalties")

	# Packaging upgrade (once/product, +3 score, +8 life, 3m hype)
	var sc_pre_pkg: int = int(op0["weighted_score"])
	var life_pre_pkg: int = int(op0.get("focus_extra_life", 0))
	var pkg1: Dictionary = OperationsSim.upgrade_product_packaging(st_a, op0_id)
	var pkg2: Dictionary = OperationsSim.upgrade_product_packaging(st_a, op0_id)
	_assert(bool(pkg1["ok"]) and int(op0["weighted_score"]) == mini(99, sc_pre_pkg + 3) and int(op0["focus_extra_life"]) == life_pre_pkg + 8 and int(op0["launch_hype_months"]) >= 3, "DOS R&D: upgrade_product_packaging boosts score +3, life +8, hype 3m")
	_assert(not bool(pkg2["ok"]), "DOS R&D: upgrade_product_packaging enforces once-per-product cap")
	_assert(OperationsSim.suggest_upgrade_name("星火字处理 1.0", 2) == "星火字处理 2.0", "DOS R&D: suggest_upgrade_name cleanly increments version")


func _test_commercial_chronicle_events_endings(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "tsinghua", "商业化测企", 5201)
	_assert(st.chronicle.size() == 1 and String(st.chronicle[0]["tag"]) == "创业启航", "Commercial: new game seeds founding chronicle entry")
	st.add_chronicle("自研发布", "发布首款神作")
	st.add_chronicle("自研发布", "发布首款神作")
	_assert(st.chronicle.size() == 2, "Commercial: add_chronicle deduplicates identical consecutive entries")
	var rt: GameState = GameState.from_dict(st.to_dict())
	_assert(rt != null and rt.chronicle.size() == 2, "Commercial: GameState save/load round-trip preserves chronicle")

	# New visitor & workplace event actions
	st.cash = 500000
	st.staff.append({"id": 801, "name": "核心主程", "role": "software", "room": "lab", "tech_skill": 80, "biz_skill": 50, "loyalty": 80, "monthly_salary": 800})
	st.staff.append({"id": 802, "name": "金牌销冠", "role": "sales", "room": "sales", "tech_skill": 50, "biz_skill": 80, "loyalty": 80, "monthly_salary": 800})
	st.own_products.append({"id": 501, "name": "旗舰测试 1.0", "category_id": 0, "kind": "software", "version": 1, "weighted_score": 80, "sell_price": 1000, "unit_cost": 200, "stock": 50, "focus_extra_life": 0})

	var rd_pre: float = st.rd_bonus
	st.pending_npc_event = {"kind": "visitor_univ", "staff_id": -1, "staff_name": "孙教授", "choices": [{"action": "visitor_univ_lab", "cost": 12000}]}
	var res_u: Dictionary = NpcEventSim.apply_npc_choice(st, 0)
	_assert(bool(res_u["ok"]) and st.rd_bonus > rd_pre and int(st.staff[0]["tech_skill"]) == 81, "Commercial: visitor_univ_lab boosts permanent rd_bonus and lab tech_skill")

	var cash_pre_b: int = st.cash
	st.pending_npc_event = {"kind": "visitor_buyer", "staff_id": -1, "staff_name": "赵总", "choices": [{"action": "visitor_buyer_cash", "cost": 0, "deal_amount": 30000}]}
	var res_b: Dictionary = NpcEventSim.apply_npc_choice(st, 0)
	_assert(bool(res_b["ok"]) and st.cash == cash_pre_b + 30000, "Commercial: visitor_buyer_cash credits deal cash")

	var rep_pre_vc: int = st.reputation
	st.pending_npc_event = {"kind": "visitor_vc", "staff_id": -1, "staff_name": "沈合伙人", "choices": [{"action": "visitor_vc_decline", "cost": 0}]}
	var res_vc: Dictionary = NpcEventSim.apply_npc_choice(st, 0)
	_assert(bool(res_vc["ok"]) and st.reputation == mini(100, rep_pre_vc + 5), "Commercial: visitor_vc_decline grants +5 reputation")

	st.pending_npc_event = {"kind": "patent_eureka", "staff_id": 801, "staff_name": "核心主程", "choices": [{"action": "patch_own_prod", "cost": 5000, "product_id": 501}]}
	var res_p: Dictionary = NpcEventSim.apply_npc_choice(st, 0)
	_assert(bool(res_p["ok"]) and int(st.own_products[0]["weighted_score"]) == 82 and int(st.own_products[0]["focus_extra_life"]) == 4, "Commercial: patch_own_prod raises own product score +2 and life +4")

	var ord_pre: int = st.pending_orders.size()
	st.pending_npc_event = {"kind": "key_account_bid", "staff_id": 802, "staff_name": "金牌销冠", "choices": [{"action": "spawn_vip_order", "cost": 3500}]}
	var res_o: Dictionary = NpcEventSim.apply_npc_choice(st, 0)
	_assert(bool(res_o["ok"]) and st.pending_orders.size() == ord_pre + 1, "Commercial: spawn_vip_order creates 1.18x VIP tender order")

	# Multi-archetype dynamic ending evaluation (synced with Phase A raised thresholds)
	st.total_own_products_launched = 8
	st.total_premium_products = 8
	var ev_rd: Dictionary = ProgressionSim.evaluate_final_score(st, data)
	_assert(String(ev_rd.get("archetype_tag", "")) == "硬核自研宗师" and not String(ev_rd.get("epilogue", "")).is_empty(), "Commercial: R&D-heavy run receives '硬核自研宗师' archetype")
	st.stock_realized_profit = 5000000
	var ev_stk: Dictionary = ProgressionSim.evaluate_final_score(st, data)
	_assert(String(ev_stk.get("archetype_tag", "")) == "科创股海奇才", "Commercial: Stock-heavy run receives '科创股海奇才' archetype")
	st.ma_deals_done = 2
	var ev_ma: Dictionary = ProgressionSim.evaluate_final_score(st, data)
	_assert(String(ev_ma.get("archetype_tag", "")) == "产业并购巨擘", "Commercial: M&A-heavy run receives '产业并购巨擘' archetype")
	st.ipo_completed = true
	st.standards_held.append({"id": "std_1997", "name": "中文信息处理平台标准", "cats": [0, 3, 11], "until_turn": 999, "royalty_rate": 0.04})
	st.owned_sites.append({"landmark_id": 0, "name": "自持A", "mode": "owned", "role": "store", "level": 2})
	st.owned_sites.append({"landmark_id": 3, "name": "自持B", "mode": "owned", "role": "lab", "level": 2})
	st.owned_sites.append({"landmark_id": 4, "name": "自持C", "mode": "owned", "role": "hq", "level": 2})
	var ev_all: Dictionary = ProgressionSim.evaluate_final_score(st, data)
	_assert(String(ev_all.get("archetype_tag", "")) == "全能科技帝国", "Commercial: balanced IPO+Standards+M&A+Estate run receives '全能科技帝国' archetype")


func _test_code_audit_bugfix_regressions(data: DataLoader) -> void:
	# 1. GameState.from_dict() survives null / wrong-type container fields
	var bad_save: Dictionary = {
		"save_version": GameState.SAVE_VERSION,
		"year": 1995,
		"month": 6,
		"agencies": null,
		"staff": "corrupted",
		"owned_sites": 42,
		"own_products": null,
		"spy_last_turn_by_op": null,
		"category_max_version": "oops",
		"office_facilities": null,
	}
	var st_bad: GameState = GameState.from_dict(bad_save)
	_assert(st_bad != null and st_bad.agencies.is_empty() and st_bad.staff.is_empty() and st_bad.owned_sites.is_empty() and st_bad.spy_last_turn_by_op.is_empty() and st_bad.category_max_version.is_empty(), "Audit Regression 1: GameState.from_dict handles null/corrupted container fields safely")

	# 2. V1->V2->V3 cancel-loop exploit blocked (version only bumps on launch)
	var st_v: GameState = TurnEngine.create_new_game(data, "heir", "版本防刷测企", 9101)
	st_v.cash = 500000
	st_v.staff.append({"id": 9101, "name": "研发测试员", "role": "software", "room": "lab", "tech_skill": 78, "biz_skill": 50, "loyalty": 85, "monthly_salary": 500})
	var p_v1: Dictionary = OperationsSim.start_project(st_v, data, 0, "测试V1", [4, 3, 3])
	_assert(bool(p_v1["ok"]) and int(st_v.category_max_version.get("0", 0)) == 0, "Audit Regression 2a: start_project does not prematurely bump category_max_version")
	var pid_v1: int = int(st_v.active_projects[0]["id"])
	OperationsSim.cancel_project(st_v, pid_v1)
	var p_v1_again: Dictionary = OperationsSim.start_project(st_v, data, 0, "测试重立", [4, 3, 3])
	_assert(bool(p_v1_again["ok"]) and int(st_v.active_projects[0].get("version", 0)) == 1, "Audit Regression 2b: canceling V1 keeps next start at V1 (no cancel-loop)")

	# 3. Priority project auto-promotion on cancel
	st_v.owned_sites.append({"landmark_id": 99, "name": "研发楼", "mode": "leased", "role": "lab", "level": 1, "staff_capacity": 8, "store_capacity": 0, "factory_capacity": 0, "monthly_rent": 1000})
	var p_v2: Dictionary = OperationsSim.start_project(st_v, data, 1, "次级项目", [4, 3, 3])
	_assert(bool(p_v2["ok"]) and st_v.active_projects.size() == 2, "Audit Regression 3a: two parallel projects active")
	st_v.active_projects[0]["is_priority"] = true
	st_v.active_projects[1]["is_priority"] = false
	OperationsSim.cancel_project(st_v, int(st_v.active_projects[0]["id"]))
	var prim: Dictionary = OperationsSim.primary_project(st_v)
	_assert(not prim.is_empty() and bool(prim.get("is_priority", false)), "Audit Regression 3b: canceling priority project promotes remaining project")

	# 4. Unified restock_unit_cost matches bulk_restock_plan & order_fulfill_preview
	var st_r: GameState = TurnEngine.create_new_game(data, "heir", "进价统一测企", 9102)
	st_r.cash = 1000000
	st_r.year = 1995
	st_r.owned_sites.append({"landmark_id": 98, "name": "自建厂", "mode": "owned", "role": "factory", "level": 2, "staff_capacity": 10, "store_capacity": 0, "factory_capacity": 600, "monthly_rent": 0})
	TalentSim.hire_talent(st_r, data, 5, "lab", true) # 严光华 hardware legend (-5% hw cost)
	var hw_op: Dictionary = {"id": 701, "name": "国产主机", "category_id": 1, "kind": "hardware", "version": 1, "weighted_score": 82, "sell_price": 2000, "base_price": 2000, "unit_cost": 1000, "stock": 5, "last_month_sold": 30, "obsolete": false}
	st_r.own_products.append(hw_op)
	var ucost: int = int(OperationsSim.restock_unit_cost(st_r, hw_op)["unit_cost"])
	var bulk_p: Dictionary = MarketSim.bulk_restock_plan(st_r)
	var ord_prev: Dictionary = MarketSim.order_fulfill_preview(st_r, {"product_key": "own:701", "qty": 15, "unit_price": 2200})
	_assert(ucost < 1000 and int(ord_prev["restock_cost"]) == 10 * ucost, "Audit Regression 4a: order_fulfill_preview uses OperationsSim.restock_unit_cost (%d)" % ucost)
	var bulk_items: Array = bulk_p.get("items", [])
	_assert(not bulk_items.is_empty() and int((bulk_items[0] as Dictionary)["cost"]) == int((bulk_items[0] as Dictionary)["qty"]) * ucost, "Audit Regression 4b: bulk_restock_plan matches OperationsSim.restock_unit_cost")

	# 5. Retiring own product purges orphaned pending orders
	st_r.pending_orders.append({"id": 888, "product_key": "own:701", "qty": 10, "unit_price": 2200, "client_name": "测试户", "product_name": "国产主机", "expires_in": 3})
	var ret_res: Dictionary = OperationsSim.retire_own_product(st_r, 701)
	_assert(bool(ret_res["ok"]) and st_r.pending_orders.is_empty(), "Audit Regression 5: retire_own_product purges orphaned own:<id> pending orders")

	# 6. Monthly market settle credits revenue BEFORE auto-renew & renews to exact 12 months
	var st_m: GameState = TurnEngine.create_new_game(data, "heir", "续约顺序测企", 9103)
	st_m.cash = 500000
	st_m.owned_sites[0]["store_capacity"] = 250
	var p0_id: int = int(MarketSim.available_catalog(st_m, data)[0]["pid"])
	MarketSim.sign_agency(st_m, data, p0_id, 80)
	st_m.agencies[0]["months_left"] = 1
	st_m.auto_renew_agencies = true
	st_m.cash = 0 # Zero cash before settlement; monthly sales revenue should fund auto-renew
	var rng_m: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_m.seed = 9103
	var m_ev: Array = []
	MarketSim.settle_monthly_market(st_m, data, rng_m, m_ev)
	_assert(st_m.agencies.size() == 1 and int(st_m.agencies[0]["months_left"]) == 12, "Audit Regression 6: monthly revenue credits before auto-renew and renews to exact 12 months (got %d)" % (int(st_m.agencies[0]["months_left"]) if not st_m.agencies.is_empty() else -1))

	# 7. VIP order fair-price cap + publish_whitepaper / keep_bid_relation + target guard before cost
	var st_n: GameState = TurnEngine.create_new_game(data, "heir", "事件修复测企", 9104)
	st_n.cash = 200000
	var s_lab: Dictionary = {"id": 911, "name": "研发甲", "role": "software", "room": "lab", "tech_skill": 75, "biz_skill": 50, "loyalty": 70, "monthly_salary": 600}
	var s_sales: Dictionary = {"id": 912, "name": "销售乙", "role": "sales", "room": "sales", "tech_skill": 45, "biz_skill": 70, "loyalty": 70, "monthly_salary": 600}
	st_n.staff.append(s_lab)
	st_n.staff.append(s_sales)
	st_n.own_products.append({"id": 710, "name": "高价测品", "category_id": 0, "kind": "software", "version": 1, "weighted_score": 80, "sell_price": 999999, "base_price": 1000, "unit_cost": 200, "stock": 50, "obsolete": false})
	st_n.pending_npc_event = {"kind": "key_account_bid", "staff_id": 912, "staff_name": "销售乙", "choices": [{"action": "spawn_vip_order", "cost": 3000}]}
	NpcEventSim.apply_npc_choice(st_n, 0)
	_assert(not st_n.pending_orders.is_empty() and int(st_n.pending_orders[0]["unit_price"]) <= int(round(1350.0 * 1.18)) + 1, "Audit Regression 7a: spawn_vip_order caps unit_price at 1.35x base_price * 1.18 VIP mult (got %d)" % (int(st_n.pending_orders[0]["unit_price"]) if not st_n.pending_orders.is_empty() else -1))

	var rep_pre: int = st_n.reputation
	st_n.pending_npc_event = {"kind": "patent_eureka", "staff_id": 911, "staff_name": "研发甲", "choices": [{"action": "publish_whitepaper", "cost": 0}]}
	var wp_res: Dictionary = NpcEventSim.apply_npc_choice(st_n, 0)
	_assert(bool(wp_res["ok"]) and st_n.reputation == rep_pre + 2 and int(s_lab["loyalty"]) == 74, "Audit Regression 7b: publish_whitepaper grants rep +2 and loyalty +4")

	var biz_pre_kb: int = int(s_sales["biz_skill"])
	var loy_pre_kb: int = int(s_sales["loyalty"])
	st_n.pending_npc_event = {"kind": "key_account_bid", "staff_id": 912, "staff_name": "销售乙", "choices": [{"action": "keep_bid_relation", "cost": 0}]}
	var kb_res: Dictionary = NpcEventSim.apply_npc_choice(st_n, 0)
	_assert(bool(kb_res["ok"]) and int(s_sales["biz_skill"]) == biz_pre_kb + 1 and int(s_sales["loyalty"]) == loy_pre_kb + 4, "Audit Regression 7c: keep_bid_relation grants biz_skill +1 and loyalty +4")

	var cash_before_missing: int = st_n.cash
	st_n.pending_npc_event = {"kind": "patent_eureka", "staff_id": 911, "staff_name": "研发甲", "choices": [{"action": "patch_own_prod", "cost": 5000, "product_id": 99999}]}
	var miss_res: Dictionary = NpcEventSim.apply_npc_choice(st_n, 0)
	_assert(bool(miss_res["ok"]) and st_n.cash == cash_before_missing and st_n.pending_npc_event.is_empty(), "Audit Regression 7d: patch_own_prod safely closes missing target without deducting cash")

	# 8. Acquired rival diplomacy rejected + sole HQ repurpose blocked
	var rv_id0: int = int(st_n.rivals[0]["id"])
	st_n.acquired_rival_ids[str(rv_id0)] = true
	_assert(not bool(NpcEventSim.interact_with_rival(st_n, rv_id0, "visit")["ok"]), "Audit Regression 8a: interact_with_rival blocks acquired rival")
	_assert(not bool(RivalrySim.befriend_rival(st_n, rv_id0)["ok"]), "Audit Regression 8b: befriend_rival blocks acquired rival")
	st_n.owned_sites[0]["mode"] = "owned"
	var rep_hq: Dictionary = EstateSim.repurpose_owned_site(st_n, data, int(st_n.owned_sites[0]["landmark_id"]), "store")
	_assert(not bool(rep_hq["ok"]), "Audit Regression 8c: repurpose_owned_site blocks converting sole HQ away from hq")

	# 9. StockSim same-turn sell decrements bought_this_turn_shares so old shares keep dividends
	var st_s: GameState = TurnEngine.create_new_game(data, "heir", "股票分红测企", 9105)
	st_s.year = 1995
	st_s.month = 11
	st_s.turn_index = 130
	st_s.cash = 1000000
	ProgressionSim.unlock_feature(st_s, "stock_market")
	var sid0: int = int(st_s.stocks[0]["id"])
	StockSim.buy_stock(st_s, sid0, 200)
	st_s.turn_index += 1
	StockSim.buy_stock(st_s, sid0, 100)
	StockSim.sell_stock(st_s, sid0, 100)
	var pos0: Dictionary = StockSim.get_stock(st_s, sid0)
	_assert(int(pos0.get("held_shares", 0)) == 200 and int(pos0.get("bought_this_turn_shares", -1)) == 0, "Audit Regression 9: same-turn sell decrements bought_this_turn_shares so old shares keep dividends")

	# 10. Annual award event carries exact award_year (no Jan +1 year headline bug)
	var st_aw: GameState = TurnEngine.create_new_game(data, "heir", "峰会年份测企", 9106)
	st_aw.year = 1992
	st_aw.month = 12
	st_aw.own_products.append({"id": 720, "name": "峰会旗舰", "category_id": 0, "kind": "software", "version": 1, "weighted_score": 90, "sell_price": 1000, "unit_cost": 200, "stock": 50})
	var aw_ev: Array = []
	ProgressionSim.evaluate_annual_awards(st_aw, data, aw_ev)
	_assert(not aw_ev.is_empty() and int((aw_ev[0] as Dictionary).get("award_year", 0)) == 1992, "Audit Regression 10: annual_award event records exact award_year=1992")

	# 11. Generic candidate salaries scale with era_wage_mult
	var st_w84: GameState = TurnEngine.create_new_game(data, "heir", "薪资84", 9107)
	st_w84.year = 1984
	var st_w20: GameState = TurnEngine.create_new_game(data, "heir", "薪资20", 9108)
	st_w20.year = 2020
	var rng_w1: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_w1.seed = 42
	var rng_w2: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_w2.seed = 42
	NpcEventSim.refresh_generic_candidates(st_w84, rng_w1)
	NpcEventSim.refresh_generic_candidates(st_w20, rng_w2)
	var sal_84: int = int(st_w84.generic_candidates[0]["monthly_salary"])
	var sal_20: int = int(st_w20.generic_candidates[0]["monthly_salary"])
	_assert(sal_20 > sal_84 * 5, "Audit Regression 11: generic candidate salaries scale with era_wage_mult (1984=%d vs 2020=%d)" % [sal_84, sal_20])


func _test_balance_and_content_upgrades(data: DataLoader) -> void:
	# 1. Realistic Beijing commercial CPI era_ops_mult keeps 1984 exact and 2026 ads/espionage scaled to modern revenue
	_assert(is_equal_approx(EstateSim.era_ops_mult(1984), 1.0), "Balance 1a: era_ops_mult(1984) == 1.0")
	_assert(EstateSim.era_ops_mult(2026) >= 12.0 and EstateSim.era_ops_mult(2026) <= 20.0 and EstateSim.era_ops_mult(2026) < EstateSim.era_wage_mult(2026), "Balance 1b: era_ops_mult(2026) follows CPI (~16x < wage, got %.2f)" % EstateSim.era_ops_mult(2026))
	var st26: GameState = TurnEngine.create_new_game(data, "speculator", "平衡2026", 9201)
	st26.year = 2026
	st26.turn_index = 504
	var tv_ad_26: int = MarketSim.ad_tier_cost(st26, 2)
	var poach_26: int = RivalrySim.spy_op_cost(st26, "poach_infiltrate")
	_assert(tv_ad_26 >= 100000 and tv_ad_26 <= 300000 and poach_26 >= 40000 and poach_26 <= 120000, "Balance 1c: 2026 full-net ad (%d) & poach op (%d) scaled to 2026 CPI" % [tv_ad_26, poach_26])

	# 2. Patent licensing capped reasonably against era R&D budget + researcher +20% patent bonus
	var st_res: GameState = TurnEngine.create_new_game(data, "researcher", "院所专利", 9202)
	st_res.year = 2024
	var st_spc: GameState = TurnEngine.create_new_game(data, "speculator", "商海对照", 9203)
	st_spc.year = 2024
	var ai_prod: Dictionary = {"id": 901, "name": "启明星 1.0", "category_id": 20, "kind": "hardware", "weighted_score": 90, "base_price": 18000, "sell_price": 18000, "patent_licensed_rivals": []}
	var off_spc: Dictionary = OperationsSim.estimate_patent_license_offer(st_spc, data, ai_prod)
	var off_res: Dictionary = OperationsSim.estimate_patent_license_offer(st_res, data, ai_prod)
	_assert(int(off_spc["upfront"]) >= 3000000 and int(off_spc["upfront"]) <= 15000000 and int(off_res["upfront"]) > int(off_spc["upfront"]), "Balance 2: 2024 AI patent upfront capped (%d) & researcher gets +20%% bonus (%d)" % [int(off_spc["upfront"]), int(off_res["upfront"])])

	# 3. Heir -8% agency restock discount
	var st_h: GameState = TurnEngine.create_new_game(data, "heir", "海外进货", 9204)
	var st_s: GameState = TurnEngine.create_new_game(data, "speculator", "普通进货", 9205)
	st_h.cash = 1000000
	st_s.cash = 1000000
	var p0_id: int = int(MarketSim.available_catalog(st_s, data)[0]["pid"])
	MarketSim.sign_agency(st_h, data, p0_id, 20)
	MarketSim.sign_agency(st_s, data, p0_id, 20)
	var ch_pre: int = st_h.cash
	var cs_pre: int = st_s.cash
	MarketSim.restock_agency(st_h, p0_id, 50)
	MarketSim.restock_agency(st_s, p0_id, 50)
	_assert((ch_pre - st_h.cash) < (cs_pre - st_s.cash), "Balance 3: heir protagonist pays less for agency restock (%d vs %d)" % [ch_pre - st_h.cash, cs_pre - st_s.cash])

	# 4. OEM monthly reputation capped at +1 per month across multiple contracts
	var st_oem: GameState = TurnEngine.create_new_game(data, "heir", "工厂控声望", 9206)
	st_oem.owned_sites.append({"landmark_id": 2, "name": "工厂", "mode": "rent", "role": "factory", "level": 2, "staff_capacity": 12, "store_capacity": 0, "factory_capacity": 1000, "monthly_rent": 2000})
	st_oem.staff.append({"id": 9206, "name": "工艺师", "role": "hardware", "room": "lab", "tech_skill": 75, "biz_skill": 50, "loyalty": 85, "monthly_salary": 500})
	var rep_oem0: int = st_oem.reputation
	FactorySim.accept_oem_contract(st_oem, int(st_oem.oem_contracts[0]["id"]))
	FactorySim.accept_oem_contract(st_oem, int(st_oem.oem_contracts[0]["id"]))
	_assert(st_oem.reputation == rep_oem0 + 1, "Balance 4: OEM reputation gain caps at +1/month across multiple contracts (%d -> %d)" % [rep_oem0, st_oem.reputation])

	# 5. 5-year lease rent re-indexing adjusts frozen 1984 rent gently upward
	var st_rent: GameState = TurnEngine.create_new_game(data, "heir", "租约随行", 9207)
	var r84: int = int(st_rent.owned_sites[0]["monthly_rent"])
	st_rent.year = 1994
	var rent_ev: Array = []
	EstateSim.reindex_leased_rents(st_rent, data, rent_ev)
	var r94: int = int(st_rent.owned_sites[0]["monthly_rent"])
	var mkt94: int = EstateSim.current_rent(data.landmarks_by_id[1], 1994)
	_assert(r94 > r84 and r94 < mkt94 and not rent_ev.is_empty(), "Balance 5: 5-year rent reindex blends gently (%d -> %d < market %d)" % [r84, r94, mkt94])

	# 6. Content expansion counts & coverage (events, milestones, catalog cat 4/15 & 2015 depth, rivals, talents, stocks)
	_assert(data.era_events.size() >= 36 and data.milestones.size() >= 16, "Content 6a: expanded era_events (%d) and milestones (%d)" % [data.era_events.size(), data.milestones.size()])
	_assert(data.catalog_products.size() >= 146 and data.companies.size() >= 40 and data.talents.size() >= 75 and data.stocks.size() >= 31, "Content 6b: expanded catalog(%d)/companies(%d)/talents(%d)/stocks(%d)" % [data.catalog_products.size(), data.companies.size(), data.talents.size(), data.stocks.size()])
	var has_cat4: bool = false
	var has_cat15: bool = false
	for cp in data.catalog_products:
		if int(cp.get("category_id", -1)) == 4:
			has_cat4 = true
		elif int(cp.get("category_id", -1)) == 15:
			has_cat15 = true
	var st15: GameState = TurnEngine.create_new_game(data, "heir", "2015货架", 9208)
	st15.year = 2015
	st15.turn_index = 372
	var avail15: Array = MarketSim.available_catalog(st15, data)
	_assert(has_cat4 and has_cat15 and avail15.size() >= 16, "Content 6c: cat 4 & cat 15 populated and 2015 active catalog >= 16 (got %d)" % avail15.size())

	# 7. Rich era choice effects (debt, rd_progress, rival_rel)
	var st_ec: GameState = TurnEngine.create_new_game(data, "heir", "时代抉择测", 9209)
	st_ec.staff.append({"id": 9209, "name": "主程", "role": "software", "room": "lab", "tech_skill": 80, "biz_skill": 50, "loyalty": 80, "monthly_salary": 600})
	OperationsSim.start_project(st_ec, data, 0, "测研", [4, 3, 3])
	var rel0: int = int(st_ec.rivals[0]["relation"])
	st_ec.pending_era_event = {"id": "test_ec", "title": "测试事件", "choices": [{"label": "全效测试", "cash": 50000, "debt": 50000, "debt_rate": 0.004, "rd_progress": 20.0, "rival_rel": 10}]}
	var ec_res: Dictionary = ProgressionSim.apply_era_choice(st_ec, 0)
	_assert(bool(ec_res["ok"]) and st_ec.debt == 50000 and float(st_ec.active_projects[0]["progress"]) >= 20.0 and int(st_ec.rivals[0]["relation"]) == rel0 + 10, "Content 7: apply_era_choice supports debt, rd_progress, and rival_rel")

	# 8. Modern visitor actions, category product presets, new milestones & protagonist epilogue
	var st_mv: GameState = TurnEngine.create_new_game(data, "researcher", "现代访客测", 9210)
	st_mv.year = 2024
	st_mv.cash = 500000
	st_mv.staff.append({"id": 9210, "name": "AI主程", "role": "software", "room": "lab", "tech_skill": 85, "biz_skill": 60, "loyalty": 90, "affection": 85, "monthly_salary": 900})
	st_mv.pending_npc_event = {"kind": "visitor_ai_alliance", "staff_id": -1, "staff_name": "韩院长", "choices": [{"action": "visitor_ai_compute", "cost": 20000}]}
	var mv_res: Dictionary = NpcEventSim.apply_npc_choice(st_mv, 0)
	_assert(bool(mv_res["ok"]) and int(st_mv.staff[0]["tech_skill"]) == 87, "Content 8a: visitor_ai_compute boosts lab tech_skill +2")
	var pname_24: String = OperationsSim.suggest_product_name(st_mv, data.categories_by_id[20], 1)
	_assert(pname_24.find("1.0") != -1 and pname_24.find("现代") == -1, "Content 8b: OperationsSim.suggest_product_name uses category-authentic preset (%s)" % pname_24)
	st_mv.total_oem_profit = 150000
	st_mv.ma_deals_done = 1
	st_mv.own_products.append({"id": 920, "name": "启明星 1.0", "category_id": 20, "weighted_score": 88, "patent_income_total": 50000})
	var ms_ev: Array = []
	ProgressionSim.check_milestones(st_mv, data, ms_ev)
	_assert(st_mv.achieved_milestones.has("ms_oem_master") and st_mv.achieved_milestones.has("ms_patent_lord") and st_mv.achieved_milestones.has("ms_ma_tycoon") and st_mv.achieved_milestones.has("ms_founding_partner") and st_mv.achieved_milestones.has("ms_modern_flagship"), "Content 8c: all new progression milestones trigger cleanly")
	var ev_ep: Dictionary = ProgressionSim.evaluate_final_score(st_mv, data)
	_assert(String(ev_ep.get("epilogue", "")).find("院所骨干") != -1, "Content 8d: ending epilogue includes protagonist-origin flavor")


func _test_three_pillars_realworld_design(data: DataLoader) -> void:
	# Pillar 1: Agency tiers, seasonality, real-world briefs, and Trade->R&D expertise synergy
	var st_a: GameState = TurnEngine.create_new_game(data, "speculator", "贸工技测企", 9301)
	st_a.cash = 800000
	var p0: Dictionary = MarketSim.available_catalog(st_a, data)[0]
	var pid0: int = int(p0["pid"])
	var cid0: int = int(p0["category_id"])
	MarketSim.sign_agency(st_a, data, pid0, 20)
	var ag0: Dictionary = st_a.agencies[0]
	_assert(int(MarketSim.agency_tier_info(ag0)["tier"]) == 1, "Pillar 1a: fresh agency starts at Lv.1 普通经销")
	var c_lv1_pre: int = st_a.cash
	MarketSim.restock_agency(st_a, pid0, 50)
	var spent_lv1: int = c_lv1_pre - st_a.cash
	ag0["total_sold"] = 360
	_assert(int(MarketSim.agency_tier_info(ag0)["tier"]) == 3 and String(MarketSim.agency_tier_info(ag0)["label"]) == "区域总代", "Pillar 1b: >=350 sold upgrades agency to Lv.3 区域总代")
	var c_lv3_pre: int = st_a.cash
	MarketSim.restock_agency(st_a, pid0, 50)
	var spent_lv3: int = c_lv3_pre - st_a.cash
	_assert(spent_lv3 < spent_lv1 and MarketSim.agency_renew_fee(p0, ag0) < MarketSim.agency_renew_fee(p0), "Pillar 1c: 区域总代 grants -12% restock rebate & -50% renew discount")
	_assert(float(MarketSim.seasonal_demand_info(11)["mult"]) > 1.05 and float(MarketSim.seasonal_demand_info(2)["mult"]) < 1.0, "Pillar 1d: realistic seasonal demand peaks in Nov/Dec and dips in Jan/Feb")
	var rwb: Dictionary = MarketSim.catalog_realworld_brief(p0, data.categories_by_id.get(cid0, {}))
	_assert(not String(rwb["channel_tag"]).is_empty() and not String(rwb["brief"]).is_empty(), "Pillar 1e: catalog_realworld_brief provides channel positioning & era context")

	# Trade -> R&D synergy ("贸工技反哺")
	var exp_info: Dictionary = MarketSim.agency_category_expertise(st_a, cid0)
	_assert(int(exp_info["tier"]) == 2 and float(exp_info["init_progress"]) >= 14.0, "Pillar 1f: agency sales >=240 unlocks 深度渠道反哺 (+14% init progress)")

	# Pillar 2: Self-R&D routes, era benchmarks, specialist lead, and SP/OTA maintenance patch
	st_a.staff.append({"id": 9301, "name": "谢伯川", "role": "software", "room": "lab", "tech_skill": 97, "biz_skill": 88, "loyalty": 90, "age": 30, "monthly_salary": 900, "legendary": true})
	var c_mass: int = OperationsSim.estimate_project_cost(st_a, data, 0, 1, 0)
	var c_core: int = OperationsSim.estimate_project_cost(st_a, data, 0, 1, 2)
	_assert(c_mass < c_core, "Pillar 2a: 实用量产 route costs less than 底层硬核 route (%d vs %d)" % [c_mass, c_core])
	var pr_res: Dictionary = OperationsSim.start_project(st_a, data, cid0, "", [4, 3, 3], 9301, false, 1, 2)
	_assert(bool(pr_res["ok"]) and float(st_a.active_projects[0]["progress"]) >= 14.0 and int(st_a.active_projects[0]["rd_route"]) == 2, "Pillar 2b: start_project applies 贸工技反哺 init_progress and stores rd_route")
	_assert(TalentSim.is_lead_category_specialist(st_a.staff[0], 0), "Pillar 2c: 谢伯川 recognized as category 0 specialist lead")
	var bench84: String = OperationsSim.category_era_benchmark(0, 1984)
	var bench24: String = OperationsSim.category_era_benchmark(0, 2024)
	_assert(bench84 != bench24 and bench24.find("AI") != -1, "Pillar 2d: category_era_benchmark adapts across decades")
	var op_sp: Dictionary = {"id": 930, "name": "鸿文 1.0", "category_id": 0, "kind": "software", "version": 1, "weighted_score": 80, "base_price": 800, "sell_price": 800, "focus_extra_life": 0, "patent_mult": 1.25}
	st_a.own_products.append(op_sp)
	st_a.year = 2020
	var sp1: Dictionary = OperationsSim.release_maintenance_patch(st_a, 930)
	var sp2: Dictionary = OperationsSim.release_maintenance_patch(st_a, 930)
	_assert(bool(sp1["ok"]) and not bool(sp2["ok"]) and int(op_sp["weighted_score"]) == 82 and int(op_sp.get("sp_life_bonus", 0)) == 4 and String(sp1["msg"]).find("OTA") != -1, "Pillar 2e: OTA maintenance patch boosts score +2, sp_life_bonus +4, 6m cooldown")

	# Pillar 3: Talent real-world alma mater & specialty, new 2020s legend traits, mentorship, ESOP
	var missing_prof: int = 0
	for td in data.talents:
		var pf: Dictionary = TalentSim.talent_profile(td)
		if String(pf.get("alma_mater", "")).is_empty() or String(pf.get("specialty_label", "")).is_empty():
			missing_prof += 1
	_assert(missing_prof == 0, "Pillar 3a: all %d talents have real-world alma_mater & specialty_label" % data.talents.size())
	var tb_lxh: Dictionary = TalentSim.legend_trait_bonus({"name": "陆星河", "legendary": true, "role": "software"}, "software")
	var tb_xcf: Dictionary = TalentSim.legend_trait_bonus({"name": "谢长风", "legendary": true, "role": "hardware"}, "hardware")
	_assert(int(tb_lxh["rd_quality"]) == 6 and int(tb_xcf["rd_quality"]) == 6, "Pillar 3b: modern legends 陆星河 & 谢长风 have bespoke traits")
	st_a.staff.append({"id": 9302, "name": "新人小陈", "role": "software", "room": "lab", "tech_skill": 66, "biz_skill": 50, "loyalty": 70, "affection": 40, "age": 24, "monthly_salary": 500, "legendary": false})
	var ms_p: Dictionary = TalentSim.mentorship_summary(st_a)
	_assert(int(ms_p["mentor_count"]) >= 1 and int(ms_p["mentee_count"]) >= 1, "Pillar 3c: mentorship_summary pairs senior mentor with junior staff")
	var esop_r: Dictionary = TalentSim.grant_equity_incentive(st_a, 9302)
	var esop_dup: Dictionary = TalentSim.grant_equity_incentive(st_a, 9302)
	_assert(bool(esop_r["ok"]) and not bool(esop_dup["ok"]) and int(st_a.staff[1]["loyalty"]) == 90 and int(st_a.staff[1]["affection"]) == 55, "Pillar 3d: ESOP equity incentive grants loyalty +20, affection +15, and 12m lock")


func _test_dos_rd_and_sales_deep_upgrade(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "researcher", "DOS深度测试", 9401)
	st.cash = 1500000
	st.year = 1996
	st.turn_index = 144
	st.staff.append({"id": 9401, "name": "资深主程", "role": "software", "room": "lab", "tech_skill": 86, "biz_skill": 55, "loyalty": 90, "monthly_salary": 1000})

	# 1. R&D bug_risk init, QA pass, RC early release, and SP patch curing residual bugs
	var pr: Dictionary = OperationsSim.start_project(st, data, 0, "星澜办公 1.0", [4, 3, 3], 9401, false, 0, 0)
	_assert(bool(pr["ok"]) and int(st.active_projects[0].get("bug_risk", 0)) >= 14, "DOS R&D QA 1: mass/lean project starts with measurable bug_risk")
	var pid_proj: int = int(st.active_projects[0]["id"])
	var qa_too_early: Dictionary = OperationsSim.run_project_qa(st, pid_proj)
	_assert(not bool(qa_too_early["ok"]), "DOS R&D QA 2: run_project_qa blocked below 25% progress")
	st.active_projects[0]["progress"] = 50.0
	var bugs_before: int = int(st.active_projects[0]["bug_risk"])
	var qa1: Dictionary = OperationsSim.run_project_qa(st, pid_proj)
	_assert(bool(qa1["ok"]) and int(st.active_projects[0]["bug_risk"]) < bugs_before and int(st.active_projects[0]["qa_passes"]) == 1, "DOS R&D QA 3: run_project_qa lowers bug_risk and increments qa_passes")
	var rc_too_early: Dictionary = OperationsSim.early_release_project(st, data, pid_proj)
	_assert(not bool(rc_too_early["ok"]), "DOS R&D RC 1: early_release_project blocked below 80% progress")
	st.active_projects[0]["progress"] = 85.0
	st.active_projects[0]["bug_risk"] = 12
	var rc_ok: Dictionary = OperationsSim.early_release_project(st, data, pid_proj)
	_assert(bool(rc_ok["ok"]) and st.active_projects.is_empty() and st.own_products.size() == 1, "DOS R&D RC 2: early_release_project launches product immediately at >=80%")
	var op_sw: Dictionary = st.own_products[0]
	var op_id: int = int(op_sw["id"])
	_assert(bool(op_sw.get("early_shipped", false)) and int(op_sw.get("bug_risk", 0)) >= 20, "DOS R&D RC 3: early-shipped product carries residual bug_risk >=20")
	var score_pre_sp: int = int(op_sw["weighted_score"])
	var bugs_pre_sp: int = int(op_sw["bug_risk"])
	st.turn_index += 6
	var sp_fix: Dictionary = OperationsSim.release_maintenance_patch(st, op_id)
	_assert(bool(sp_fix["ok"]) and int(op_sw["bug_risk"]) == int(floor(float(bugs_pre_sp) * 0.45)) and int(op_sw["weighted_score"]) == mini(99, score_pre_sp + 3), "DOS R&D SP: maintenance patch cuts bug_risk by 55%% and rebounds score +3")

	# 2. Software anti-piracy protection Lv.0 -> Lv.1 -> Lv.2
	op_sw["age_months"] = 6
	op_sw["total_sold"] = 120
	op_sw["weighted_score"] = 84
	var drag0: Dictionary = OperationsSim.product_piracy_and_defect_drag(st, op_sw)
	_assert(float(drag0["piracy_pct"]) >= 0.08, "DOS Piracy 1: popular unprotected 1996 software suffers piracy drag >=8%% (got %.2f)" % float(drag0["piracy_pct"]))
	var up1: Dictionary = OperationsSim.upgrade_product_protection(st, op_id)
	var drag1: Dictionary = OperationsSim.product_piracy_and_defect_drag(st, op_sw)
	var up2: Dictionary = OperationsSim.upgrade_product_protection(st, op_id)
	var drag2: Dictionary = OperationsSim.product_piracy_and_defect_drag(st, op_sw)
	var up3: Dictionary = OperationsSim.upgrade_product_protection(st, op_id)
	_assert(bool(up1["ok"]) and bool(up2["ok"]) and not bool(up3["ok"]), "DOS Piracy 2: anti-piracy upgrades Lv.0->1->2 and caps at Lv.2")
	_assert(float(drag1["piracy_pct"]) < float(drag0["piracy_pct"]) and float(drag2["piracy_pct"]) < 0.02 and float(drag2["tender_bonus"]) >= 0.07, "DOS Piracy 3: Lv.2 硬件加密狗 cuts piracy drag <2% and grants tender bonus")

	# 3. Hardware QA certification Lv.0 -> Lv.2
	var op_hw: Dictionary = {"id": 9450, "name": "龙跃主板 1.0", "category_id": 15, "kind": "hardware", "version": 1, "weighted_score": 82, "base_price": 1800, "sell_price": 1800, "unit_cost": 600, "stock": 200, "bug_risk": 22, "protection_level": 0, "sales_channel": 0, "awareness": 45.0}
	st.own_products.append(op_hw)
	var hdrag0: Dictionary = OperationsSim.product_piracy_and_defect_drag(st, op_hw)
	OperationsSim.upgrade_product_protection(st, 9450)
	OperationsSim.upgrade_product_protection(st, 9450)
	var hdrag2: Dictionary = OperationsSim.product_piracy_and_defect_drag(st, op_hw)
	_assert(float(hdrag0["defect_pct"]) > 0.0 and float(hdrag2["defect_pct"]) == 0.0 and float(hdrag2["trust_bonus"]) >= 0.09, "DOS HW Cert: Lv.2 全国联保认证 zeroes defect drag and adds +10% channel trust")

	# 4. Awareness momentum (ads build, no-ads decay) & Launch Event / Expo Campaign
	op_sw["stock"] = 300
	op_sw["awareness"] = 40.0
	MarketSim.set_product_ad_tier(st, "own:%d" % op_id, 2)
	var rng_m: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_m.seed = 9402
	MarketSim.settle_monthly_market(st, data, rng_m, [])
	var aw_after_ad: float = float(op_sw["awareness"])
	MarketSim.set_product_ad_tier(st, "own:%d" % op_id, 0)
	MarketSim.settle_monthly_market(st, data, rng_m, [])
	var aw_after_decay: float = float(op_sw["awareness"])
	_assert(aw_after_ad > 50.0 and aw_after_decay < aw_after_ad and aw_after_decay >= 45.0, "DOS Awareness: ads build awareness (%.1f) and pausing decays gently (%.1f)" % [aw_after_ad, aw_after_decay])

	var od_before: int = st.pending_orders.size()
	var promo1: Dictionary = MarketSim.run_product_launch_event(st, data, op_id)
	var promo2: Dictionary = MarketSim.run_product_launch_event(st, data, op_id)
	_assert(bool(promo1["ok"]) and not bool(promo2["ok"]) and float(op_sw["awareness"]) >= 75.0 and st.pending_orders.size() >= od_before, "DOS Launch Event: boosts awareness +30, enforces 12m cooldown, spawns institutional order")

	var expo1: Dictionary = MarketSim.run_expo_campaign(st, data)
	var expo2: Dictionary = MarketSim.run_expo_campaign(st, data)
	_assert(bool(expo1["ok"]) and not bool(expo2["ok"]) and st.temp_sales_boost >= 0.14 and st.last_expo_turn == st.turn_index, "DOS Expo Campaign: grants 2m +14% sales boost, raises awareness, enforces 6m cooldown")

	# 5. Three-tier sales channel: volume boost, channel fee, and store overflow relief
	var st_ch0: GameState = TurnEngine.create_new_game(data, "speculator", "直销对比", 9410)
	var st_ch2: GameState = TurnEngine.create_new_game(data, "speculator", "分销对比", 9410)
	var prod_tpl: Dictionary = {"id": 1, "name": "测试旗舰 1.0", "category_id": 0, "kind": "software", "version": 1, "weighted_score": 88, "base_price": 1000, "sell_price": 1000, "unit_cost": 200, "stock": 600, "awareness": 60.0, "protection_level": 2, "bug_risk": 0, "sales_channel": 0}
	st_ch0.own_products.append(prod_tpl.duplicate(true))
	st_ch2.own_products.append(prod_tpl.duplicate(true))
	var ch_res: Dictionary = MarketSim.set_own_product_channel(st_ch2, 1, 2)
	_assert(bool(ch_res["ok"]) and int(st_ch2.own_products[0]["sales_channel"]) == 2, "DOS Channel 1: set_own_product_channel switches to 全国总代分销")
	var rc0: RandomNumberGenerator = RandomNumberGenerator.new()
	var rc2: RandomNumberGenerator = RandomNumberGenerator.new()
	rc0.seed = 9411
	rc2.seed = 9411
	var mk0: Dictionary = MarketSim.settle_monthly_market(st_ch0, data, rc0, [])
	var mk2: Dictionary = MarketSim.settle_monthly_market(st_ch2, data, rc2, [])
	_assert(int(mk2["units"]) > int(mk0["units"]), "DOS Channel 2: 全国总代分销 sells more units than 总部直销 (%d vs %d)" % [int(mk2["units"]), int(mk0["units"])])
	var net_ch2: Dictionary = MarketSim.product_last_month_net(st_ch2, st_ch2.own_products[0], false)
	_assert(float(net_ch2["channel_fee_rate"]) > 0.14 and int(net_ch2["unit_margin"]) == 650, "DOS Channel 3: product_last_month_net deducts 15% channel fee transparently")

	# 6. Pricing advice & save/load roundtrip
	var pa_lo: Dictionary = MarketSim.pricing_advice({"sell_price": 800, "base_price": 1000, "unit_cost": 200, "sales_channel": 0}, false)
	var pa_hi: Dictionary = MarketSim.pricing_advice({"sell_price": 1300, "base_price": 1000, "unit_cost": 200, "sales_channel": 0}, false)
	_assert(String(pa_lo["code"]) == "low" and String(pa_hi["code"]) == "high", "DOS Pricing: pricing_advice distinguishes 薄利抢市 vs 溢价滞销预警")
	var rt_st: GameState = GameState.from_dict(st.to_dict())
	_assert(rt_st != null and rt_st.last_expo_turn == st.last_expo_turn and int(rt_st.own_products[0].get("protection_level", 0)) == 2, "DOS Save Compat: last_expo_turn and own_product DOS fields roundtrip cleanly")

	# 7. Phase 2 DOS R&D & Sales: Launch Forecast, Era Ads, Ecosystem Synergy, Flash Sale, Newspaper Wire
	# 注：forecast 的预算/路线差异需在「团队实力尚未超越前代基准」时观察——
	# 当团队已超越前代时，V2+ 代际品质保底（quality_floor，前代 score 托底）会按设计抹平该差异，
	# 此时各档位 mid_score 同为保底值属预期行为（见 operations_sim.gd:952 / :1328）。
	var fc_lo: Dictionary = OperationsSim.project_launch_forecast(st, data, 0, [4, 3, 3], 9401, 0, 0)
	var fc_hi: Dictionary = OperationsSim.project_launch_forecast(st, data, 0, [4, 3, 3], 9401, 2, 2)
	_assert(not fc_lo.is_empty() and int(fc_hi["est_high"]) >= int(fc_hi["est_low"]), "DOS Forecast: estimate interval is well-ordered")
	# 构造「团队未超越前代」的独立场景，验证重金攻坚+底层硬核确实预测出更高评分
	var st_fc: GameState = TurnEngine.create_new_game(data, "researcher", "Forecast差异校验", 9421)
	st_fc.year = 1996
	st_fc.turn_index = 144
	st_fc.staff.append({"id": 9421, "name": "资深主程", "role": "software", "room": "lab", "tech_skill": 86, "biz_skill": 55, "loyalty": 90, "monthly_salary": 1000})
	st_fc.own_products.append({"id": 1, "name": "前代普通品", "category_id": 0, "version": 1, "weighted_score": 55, "quality": 55, "unit_cost": 200, "sell_price": 980, "stock": 200, "awareness": 80.0})
	st_fc.category_max_version["0"] = 1
	var fc_lo2: Dictionary = OperationsSim.project_launch_forecast(st_fc, data, 0, [4, 3, 3], 9421, 0, 0)
	var fc_hi2: Dictionary = OperationsSim.project_launch_forecast(st_fc, data, 0, [4, 3, 3], 9421, 2, 2)
	_assert(not fc_lo2.is_empty() and int(fc_hi2["mid_score"]) > int(fc_lo2["mid_score"]), "DOS Forecast: heavy/core route predicts higher score than lean/mass (%d vs %d)" % [int(fc_hi2.get("mid_score", 0)), int(fc_lo2.get("mid_score", 0))])
	st.year = 1988
	var ad88: String = MarketSim.ad_tier_label(st, 2, false)
	st.year = 2005
	var ad05: String = MarketSim.ad_tier_label(st, 2, false)
	st.year = 2022
	var ad22: String = MarketSim.ad_tier_label(st, 2, false)
	_assert(ad88 != ad05 and ad05 != ad22 and ad22.find("全网") != -1, "DOS Era Ads: ad_tier_label evolves across 1988/2005/2022 (%s / %s / %s)" % [ad88, ad05, ad22])
	var eco_both: Dictionary = MarketSim.ecosystem_synergy_info(st)
	_assert(bool(eco_both["active"]) and float(eco_both["bonus"]) >= 0.08, "DOS Ecosystem: active in-stock SW+HW triggers +8%% ecosystem synergy")
	var eco_only_sw: Dictionary = MarketSim.ecosystem_synergy_info(st_ch0)
	_assert(not bool(eco_only_sw["active"]), "DOS Ecosystem: software-only shelf does not trigger SW+HW synergy")
	var fls_r1: Dictionary = MarketSim.start_own_flash_sale(st, 9450)
	var fls_r2: Dictionary = MarketSim.start_own_flash_sale(st, 9450)
	_assert(bool(fls_r1["ok"]) and not bool(fls_r2["ok"]) and int(op_hw.get("flash_sale_months", 0)) == 2 and int(op_hw["sell_price"]) < 1800, "DOS Flash Sale: 75%% clearance promo discounts price and sets 2m duration without duplicate trigger")
	var np_dos: Dictionary = RivalAiSim.publish_monthly_newspaper(st, data, {"revenue": 50000, "units": 50}, [
		{"type": "rd_breakthrough", "title": "研发灵感突破", "text": "主程攻关取得架构突破"},
		{"type": "piracy_alert", "title": "盗版分流预警", "text": "海淀街头出现盗版拷贝"},
	])
	var rn_str: String = " ".join(np_dos.get("rival_news", []))
	var cw_str: String = " ".join(np_dos.get("court_wire", []))
	_assert(rn_str.find("研发灵感突破") != -1 and cw_str.find("盗版分流预警") != -1, "DOS Newspaper Wire: rd_breakthrough and piracy_alert appear in monthly newspaper")

	# 8. v2.6.3 竞争力引擎 + 双向代理商（厂商返点/区域独家/下游分销代理）+ 重点招标 +12% 冲标
	var st_c: GameState = TurnEngine.create_new_game(data, "speculator", "竞争力与渠道测试", 9501)
	st_c.cash = 1500000
	st_c.reputation = 55
	var op_lead: Dictionary = {
		"id": 9501, "name": "龙芯办公旗舰 2.0", "category_id": 0, "kind": "software", "version": 2,
		"weighted_score": 92, "base_price": 1200, "sell_price": 1200, "unit_cost": 220, "stock": 400,
		"awareness": 86.0, "protection_level": 2, "sales_channel": 2, "bug_risk": 0,
		"packaging_upgraded": true, "sp_patched": true, "age_months": 4, "dev_cost": 80000, "total_gross_profit": 0,
	}
	var op_weak: Dictionary = {
		"id": 9502, "name": "老化工具 1.0", "category_id": 1, "kind": "software", "version": 1,
		"weighted_score": 48, "base_price": 800, "sell_price": 1150, "unit_cost": 220, "stock": 100,
		"awareness": 26.0, "protection_level": 0, "sales_channel": 0, "bug_risk": 30, "age_months": 58, "obsolete": true,
	}
	st_c.own_products.append(op_lead)
	st_c.own_products.append(op_weak)
	var ci_lead: Dictionary = OperationsSim.own_product_competitiveness(st_c, data, op_lead)
	var ci_weak: Dictionary = OperationsSim.own_product_competitiveness(st_c, data, op_weak)
	_assert(String(ci_lead["tier"]) == "leader" and int(ci_lead["index"]) >= 82 and float(ci_lead["price_tol_bonus"]) > 0.05, "Competitiveness 1: flagship reaches leader tier with pricing tolerance (%s %d)" % [String(ci_lead["label"]), int(ci_lead["index"])])
	_assert(String(ci_weak["tier"]) == "under_pressure" and int(ci_weak["index"]) < int(ci_lead["index"]), "Competitiveness 2: obsolete overpriced product drops to under_pressure (%d)" % int(ci_weak["index"]))

	# 友商跨年代定价校准 + 品类领跑压制友商销量
	var st_rv15: GameState = TurnEngine.create_new_game(data, "speculator", "竞品物价测试", 9502)
	st_rv15.year = 2015
	st_rv15.turn_index = (2015 - 1984) * 12
	var rng_rv15: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_rv15.seed = 9503
	var rv_cat0: Dictionary = data.categories_by_id[0]
	var rv_p15: Dictionary = RivalAiSim._create_rival_product(st_rv15, st_rv15.rivals[0], rv_cat0, rng_rv15, false)
	var cpi_expected: float = EstateSim.era_product_price_mult(2015, int(rv_cat0.get("unlock_month", 0)), String(rv_cat0.get("kind", "software")))
	_assert(int(rv_p15["price"]) >= int(round(float(int(rv_cat0["base_unit_price"])) * cpi_expected * 0.85)), "Competitiveness 3: 2015 rival product price scales with era tech CPI (%d, cpi=%.2f)" % [int(rv_p15["price"]), cpi_expected])

	# 上游代理：厂商老牌折扣 + 区域独家总代 + 限时促销
	var avail_ag_c: Array = MarketSim.available_catalog(st_c, data)
	var cat_p0: Dictionary = avail_ag_c[0]
	var sf_base: int = MarketSim.effective_sign_fee(st_c, cat_p0)
	st_c.vendor_sales_history[String(cat_p0.get("vendor", ""))] = 350
	var sf_loyal: int = MarketSim.effective_sign_fee(st_c, cat_p0)
	_assert(sf_loyal < sf_base, "Upstream Agency 1: strategic vendor loyalty discounts sign_fee (%d -> %d)" % [sf_base, sf_loyal])
	var sign_ag_r: Dictionary = MarketSim.sign_agency(st_c, data, int(cat_p0["pid"]), 30)
	_assert(bool(sign_ag_r["ok"]), "Upstream Agency 2: signs test agency cleanly")
	var ag_test: Dictionary = st_c.agencies[0]
	var ex_fail: Dictionary = MarketSim.upgrade_agency_exclusive(st_c, int(ag_test["pid"]))
	_assert(not bool(ex_fail["ok"]), "Upstream Agency 3: blocks exclusive upgrade before Core Agency (120 sold)")
	ag_test["total_sold"] = 140
	var ex_ok: Dictionary = MarketSim.upgrade_agency_exclusive(st_c, int(ag_test["pid"]))
	_assert(bool(ex_ok["ok"]) and bool(ag_test.get("exclusive", false)), "Upstream Agency 4: unlocks exclusive agency rights at >=120 sold")
	var ag_fls_r: Dictionary = MarketSim.start_agency_flash_sale(st_c, int(ag_test["pid"]))
	_assert(bool(ag_fls_r["ok"]) and int(ag_test.get("flash_sale_months", 0)) == 2, "Upstream Agency 5: agency flash sale activates 2m promo")

	# 下游代理商网络：返利政策 + 招募 + 自动提货结算 + 存档回环
	st_c.year = 1990
	var pol_r: Dictionary = MarketSim.set_distributor_policy(st_c, 1)
	_assert(bool(pol_r["ok"]) and st_c.distributor_policy == 1, "Downstream Dist 1: switches rebate policy to 重赏冲量 16%%")
	var rec_r: Dictionary = MarketSim.recruit_distributor(st_c, data, "haidian_stall")
	_assert(bool(rec_r["ok"]) and st_c.distributors.size() == 1, "Downstream Dist 2: recruits 海淀电子城联销行 cleanly")
	var rng_d: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_d.seed = 9505
	var mkt_d: Dictionary = MarketSim.settle_monthly_market(st_c, data, rng_d, [])
	_assert(int(mkt_d.get("dist_units", 0)) > 0 and int(mkt_d.get("dist_rev", 0)) > 0 and int(st_c.distributors[0].get("total_sold", 0)) > 0, "Downstream Dist 3: monthly settlement pulls own-product stock via distributor (%d units, ¥%d)" % [int(mkt_d.get("dist_units", 0)), int(mkt_d.get("dist_rev", 0))])
	var rt_c: GameState = GameState.from_dict(st_c.to_dict())
	_assert(rt_c != null and rt_c.distributors.size() == 1 and rt_c.distributor_policy == 1 and int(rt_c.vendor_sales_history.get(String(cat_p0.get("vendor", "")), 0)) >= 350, "Downstream Dist 4: distributors, policy, and vendor_sales_history roundtrip cleanly")

	# 重点招标 +12% 冲标（胜率与成交）
	op_lead["stock"] = 300
	st_c.pending_orders.append({
		"id": 9599, "kind": "tender", "client_name": "重点部委集中招标",
		"product_key": "own:9501", "product_name": "龙芯办公旗舰 2.0",
		"qty": 40, "unit_price": 1200, "comp_score": 90, "expires_in": 2,
	})
	var bpv_c: Dictionary = MarketSim.tender_bid_preview(st_c, data, st_c.pending_orders[st_c.pending_orders.size() - 1])
	_assert(int(bpv_c["win_pct"]) >= 70 and int(bpv_c["bid_unit_price"]) > 1200, "Tender Bid 1: high competitiveness yields high bid win chance (%d%%)" % int(bpv_c["win_pct"]))
	var cash_pre_bid: int = st_c.cash
	var rng_win: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_win.seed = 1
	var bid_r: Dictionary = MarketSim.bid_tender_order(st_c, data, 9599, rng_win)
	if bool(bid_r.get("ok", false)):
		_assert(st_c.cash == cash_pre_bid + int(bpv_c["bid_total"]), "Tender Bid 2: winning bid pays full +12%% premium")
	else:
		_assert(st_c.cash == cash_pre_bid, "Tender Bid 2: losing bid cancels tender without cash change")
	var term_r: Dictionary = MarketSim.terminate_distributor(st_c, "haidian_stall")
	_assert(bool(term_r["ok"]) and st_c.distributors.is_empty(), "Downstream Dist 5: terminate_distributor removes partner cleanly")

	# 外部合作代工厂委托生产（无自有工厂时先选厂代工，后期自建工厂更具成本优势）
	var st_ef: GameState = TurnEngine.create_new_game(data, "tsinghua", "中关村智造", 9601)
	st_ef.cash = 500000
	st_ef.reputation = 15
	_assert(not ProgressionSim.is_unlocked(st_ef, "factory"), "External Foundry 1: 1984-01 without hardware keeps factory locked")
	var hw_op: Dictionary = {
		"id": 9601, "name": "汉卡主板 1.0", "kind": "hardware", "category_id": 11,
		"weighted_score": 82, "unit_cost": 400, "base_price": 900, "sell_price": 900,
		"stock": 20, "obsolete": false, "awareness": 50.0, "age_months": 0,
	}
	st_ef.own_products.append(hw_op)
	_assert(ProgressionSim.is_unlocked(st_ef, "factory"), "External Foundry 2: owning hardware unlocks Factory hub immediately in 1984")
	var f_lock: Dictionary = FactorySim.commission_external_foundry(st_ef, 9601, "jingjin_smt", 60)
	_assert(not bool(f_lock["ok"]), "External Foundry 3: rep-gated foundry blocks commission below min_rep")
	st_ef.reputation = 25
	var c_coop: int = int(FactorySim.foundry_unit_cost(st_ef, hw_op, "haidian_coop")["unit_cost"])
	var c_jj: int = int(FactorySim.foundry_unit_cost(st_ef, hw_op, "jingjin_smt")["unit_cost"])
	var f_ok: Dictionary = FactorySim.commission_external_foundry(st_ef, 9601, "jingjin_smt", 100)
	var c_restock_unified: int = int(OperationsSim.restock_unit_cost(st_ef, hw_op)["unit_cost"])
	var lim_unified: Dictionary = OperationsSim.outsource_limits(st_ef)
	_assert(bool(f_ok["ok"]) and c_jj < c_coop and int(hw_op["stock"]) == 120 and st_ef.outsource_used_this_month == 100, "External Foundry 4: unlocked tier-2 foundry produces stock cheaper than default outsource (%d < %d)" % [c_jj, c_coop])
	_assert(c_restock_unified == c_jj and int(lim_unified["monthly_cap"]) >= 200, "External Foundry 4b: restock_unit_cost & outsource_limits unify with unlocked external foundry (%d == %d, cap=%d)" % [c_restock_unified, c_jj, int(lim_unified["monthly_cap"])])
	EstateSim.lease_landmark(st_ef, data, 2, "factory")
	var c_own: int = int(OperationsSim.restock_unit_cost(st_ef, hw_op)["unit_cost"])
	_assert(c_own < c_jj, "External Foundry 5: own factory remains cheaper than external foundry (%d < %d)" % [c_own, c_jj])

	# 6. 跨代工厂配额不混算：每厂按自身接单量记账，共享池为总产能上限（各自真实、不超发）
	var st_q: GameState = TurnEngine.create_new_game(data, "tsinghua", "配额测试", 9602)
	st_q.cash = 50000000
	st_q.year = 2026
	st_q.reputation = 60
	var hw_q: Dictionary = {
		"id": 9602, "name": "配额主板", "kind": "hardware", "category_id": 11,
		"weighted_score": 82, "unit_cost": 400, "base_price": 900, "sell_price": 900,
		"stock": 0, "obsolete": false, "awareness": 50.0, "age_months": 0,
	}
	st_q.own_products.append(hw_q)
	var rows_q: Array = FactorySim.external_foundries_for_state(st_q)
	var coop_q: Dictionary = {}
	var wafer_q: Dictionary = {}
	for r_q in rows_q:
		if String(r_q["id"]) == "haidian_coop":
			coop_q = r_q
		elif String(r_q["id"]) == "wafer_pack":
			wafer_q = r_q
	var pool_cap_q: int = FactorySim.shared_outsource_pool_cap(st_q)
	_assert(pool_cap_q == int(wafer_q["monthly_cap"]) and pool_cap_q > int(coop_q["monthly_cap"]), "Foundry Quota 1: shared pool cap equals highest unlocked tier capacity (%d)" % pool_cap_q)
	FactorySim.commission_external_foundry(st_q, 9602, "haidian_coop", 500)
	var coop_after: Dictionary = {}
	var wafer_after: Dictionary = {}
	for r_q2 in FactorySim.external_foundries_for_state(st_q):
		if String(r_q2["id"]) == "haidian_coop":
			coop_after = r_q2
		elif String(r_q2["id"]) == "wafer_pack":
			wafer_after = r_q2
	# 海淀自己只接了 500 台，自身剩余必须 > 0；晶圆一单没接，剩余必须等于自身产能（不受海淀影响）
	_assert(int(coop_after["own_remaining_cap"]) == int(coop_q["monthly_cap"]) - 500 and int(coop_after["used_this_month"]) == 500, "Foundry Quota 2: each foundry tracks its own monthly bookings (coop used=%d rem=%d)" % [int(coop_after["used_this_month"]), int(coop_after["own_remaining_cap"])])
	_assert(int(wafer_after["own_remaining_cap"]) == int(wafer_q["monthly_cap"]) and int(wafer_after["pool_remaining_cap"]) == pool_cap_q - 500, "Foundry Quota 3: untouched foundry keeps full own capacity while shared pool shrinks (own=%d pool=%d)" % [int(wafer_after["own_remaining_cap"]), int(wafer_after["pool_remaining_cap"])])
	# 共享池耗尽后总产量不得超过池上限，且四厂同时归零
	var exhaust_q: int = pool_cap_q - 500
	var guard_q: int = 0
	while exhaust_q > 0 and guard_q < 12:
		var r_e: Dictionary = FactorySim.commission_external_foundry(st_q, 9602, "wafer_pack", exhaust_q)
		if not bool(r_e["ok"]):
			break
		exhaust_q -= int(r_e["qty"])
		guard_q += 1
	var total_q: int = int(hw_q["stock"])
	_assert(total_q == pool_cap_q, "Foundry Quota 4: shared pool fully consumed without overshoot (%d == %d)" % [total_q, pool_cap_q])
	var all_zero_q: bool = true
	for r_q3 in FactorySim.external_foundries_for_state(st_q):
		if int(r_q3["remaining_cap"]) != 0:
			all_zero_q = false
	_assert(all_zero_q and not bool(FactorySim.commission_external_foundry(st_q, 9602, "haidian_coop", 100)["ok"]), "Foundry Quota 5: pool exhausted blocks every foundry and shows zero remaining everywhere")
	# 跨月重置：按厂账本与总池同时清零
	TurnEngine.advance_month(st_q, data)
	_assert(st_q.outsource_used_this_month == 0 and st_q.outsource_used_by_foundry.is_empty(), "Foundry Quota 6: monthly advance resets both shared pool and per-foundry ledgers")
	# 存读档往返：按厂账本必须完整保留
	var st_q2: GameState = TurnEngine.create_new_game(data, "tsinghua", "配额测试", 9602)
	st_q2.cash = 50000000
	st_q2.year = 2026
	st_q2.reputation = 60
	st_q2.own_products.append(hw_q.duplicate(true))
	FactorySim.commission_external_foundry(st_q2, 9602, "huanan_oem", 300)
	var qd: Dictionary = st_q2.to_dict()
	var st_q3: GameState = GameState.from_dict(qd)
	_assert(int(st_q3.outsource_used_by_foundry.get("huanan_oem", 0)) == 300 and st_q3.outsource_used_this_month == 300, "Foundry Quota 7: per-foundry ledger survives save/load roundtrip (got %d)" % int(st_q3.outsource_used_by_foundry.get("huanan_oem", 0)))

	# ---- 渠道溢出推演（UI「升级渠道可降至 N%」提示的正确性）----
	# 推演必须与真实结算一致：切换渠道同时改 store_load_ratio（降负载）与
	# vol_mult（升销量），只算前者会把溢出低估一半以上。
	var st_ov: GameState = TurnEngine.create_new_game(data, "heir", "溢出推演", 779)
	st_ov.year = 2010
	st_ov.turn_index = 312
	st_ov.cash = 50000000
	st_ov.owned_sites = []
	var ov_prods: Array = []
	for i in range(6):
		ov_prods.append({
			"id": 9100 + i, "name": "瓶颈机型%d" % i, "kind": "hardware", "category_id": 1,
			"weighted_score": 72, "base_price": 3000, "sell_price": 3000,
			"unit_cost": 1500, "stock": 100000, "age_months": 6, "awareness": 60.0,
			"sales_channel": 0, "ad_tier": 0, "version": 1, "protection_level": 0,
		})
	st_ov.own_products = ov_prods
	var ov_actual: Dictionary = {}
	for ch_i in [0, 1, 2]:
		for op_i in st_ov.own_products:
			op_i["sales_channel"] = ch_i
			op_i["stock"] = 100000
			op_i["awareness"] = 60.0
			op_i["age_months"] = 6
		var rng_ov: RandomNumberGenerator = RandomNumberGenerator.new()
		rng_ov.seed = 4242
		var ev_ov: Array = []
		MarketSim.settle_monthly_market(st_ov, data, rng_ov, ev_ov)
		ov_actual[ch_i] = int(st_ov.last_store_overflow_pct)
	_assert(int(ov_actual[0]) > 0, "Overflow Preview 1: baseline channel-0 scenario overflows (got %d%%)" % int(ov_actual[0]))
	# 回到 ch=0 基准，再推演升级
	for op_j in st_ov.own_products:
		op_j["sales_channel"] = 0
	var rng_b: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_b.seed = 4242
	var ev_b: Array = []
	MarketSim.settle_monthly_market(st_ov, data, rng_b, ev_b)
	for tgt in [1, 2]:
		var pred: int = MarketSim.preview_overflow_after_channel(st_ov, tgt)
		var act: int = int(ov_actual[tgt])
		# 允许 ±8 个百分点误差（推演用库存近似销量权重）
		_assert(absi(pred - act) <= 8,
			"Overflow Preview: upgrade to ch%d predicted %d%% vs actual %d%% (tolerance ±8)" % [tgt, pred, act])


# 品类生命周期（现实科技史）：汉卡 1994 巅峰 → 1996 退市；软驱 2007；Modem 2008；长青品类不受影响
func _test_category_lifecycle_realworld_sunset(data: DataLoader) -> void:
	var cat_hk: Dictionary = data.categories_by_id[11]
	var cat_floppy: Dictionary = data.categories_by_id[8]
	var cat_modem: Dictionary = data.categories_by_id[12]
	var cat_ai: Dictionary = data.categories_by_id[20]
	# 数据契约：三条早死赛道均声明 peak/sunset，且巅峰严格早于退市
	for c in [cat_hk, cat_floppy, cat_modem]:
		_assert(int(c.get("sunset_month", -1)) > int(c.get("peak_month", -1)) and int(c.get("peak_month", -1)) >= int(c.get("unlock_month", 0)),
			"Lifecycle data: %s has peak_month >= unlock and sunset > peak" % String(c.get("name", "")))
	_assert(int(cat_hk.get("sunset_month", -1)) == 144, "Lifecycle data: 汉卡 sunset_month=144 → 1996 年退出市场（史实：联想汉卡 1996 年销售基本结束）")
	_assert(not cat_ai.has("sunset_month"), "Lifecycle data: AI 算力芯片等长青品类不声明 sunset（转型不死）")

	# 1993 年：汉卡仍处巅峰，乘数恒为 1.0，不干扰既有数值基线
	var st93: GameState = TurnEngine.create_new_game(data, "heir", "汉卡巅峰", 9301)
	st93.year = 1993
	st93.month = 6
	st93.turn_index = (1993 - 1984) * 12 + 5
	var lc93: Dictionary = OperationsSim.category_lifecycle(st93, cat_hk)
	_assert(String(lc93["phase"]) == "alive" and is_equal_approx(float(lc93["mult"]), 1.0), "Lifecycle 1993: 汉卡 alive ×1.0 (got %s %s)" % [String(lc93["phase"]), str(lc93["mult"])])
	_assert(OperationsSim.rd_open_categories(st93, data).size() == OperationsSim.available_categories(st93, data).size(), "Lifecycle 1993: no retired category yet")

	# 1995 年中：退潮期，乘数介于 1.0 与 0.25 之间并逐月单调下滑（史实：1995 年销量约为 1994 年一半）
	var st95a: GameState = TurnEngine.create_new_game(data, "heir", "汉卡退潮A", 9501)
	st95a.year = 1995
	st95a.month = 1
	st95a.turn_index = (1995 - 1984) * 12
	var st95b: GameState = TurnEngine.create_new_game(data, "heir", "汉卡退潮B", 9502)
	st95b.year = 1995
	st95b.month = 7
	st95b.turn_index = (1995 - 1984) * 12 + 6
	var lc95a: Dictionary = OperationsSim.category_lifecycle(st95a, cat_hk)
	var lc95b: Dictionary = OperationsSim.category_lifecycle(st95b, cat_hk)
	_assert(String(lc95a["phase"]) == "decline" and float(lc95a["mult"]) < 1.0 and float(lc95a["mult"]) > 0.25, "Lifecycle 1995-01: 汉卡 declining between 1.0 and 0.25 (got %.3f)" % float(lc95a["mult"]))
	_assert(float(lc95b["mult"]) < float(lc95a["mult"]), "Lifecycle: decline multiplier is monotonic month over month (%.3f -> %.3f)" % [float(lc95a["mult"]), float(lc95b["mult"])])
	# 1995 全年均值应接近史实腰斩（0.45–0.55 区间），验证滑落斜率与联想汉卡销量曲线吻合
	var sum_95: float = 0.0
	for m_i in range(12):
		st95a.turn_index = (1995 - 1984) * 12 + m_i
		sum_95 += float(OperationsSim.category_lifecycle(st95a, cat_hk)["mult"])
	var avg_95: float = sum_95 / 12.0
	_assert(avg_95 > 0.40 and avg_95 < 0.65, "Lifecycle 1995: yearly average %.3f matches historical halving (18500/40700≈0.45)" % avg_95)

	# 1997 年：汉卡已退市——禁止立项、从可立项卡槽移除、但仍保留在 available_categories（科技树/图鉴完整性）
	var st97: GameState = TurnEngine.create_new_game(data, "heir", "汉卡退市", 9701)
	st97.cash = 500000
	st97.year = 1997
	st97.month = 3
	st97.turn_index = (1997 - 1984) * 12 + 2
	TalentSim.hire_talent(st97, data, 28, "lab", true)
	var lc97: Dictionary = OperationsSim.category_lifecycle(st97, cat_hk)
	_assert(String(lc97["phase"]) == "sunset" and is_equal_approx(float(lc97["mult"]), 0.25), "Lifecycle 1997: 汉卡 sunset ×0.25")
	var pr_hk: Dictionary = OperationsSim.start_project(st97, data, 11, "穿越汉卡", [4, 3, 3])
	_assert(not bool(pr_hk["ok"]) and String(pr_hk["msg"]).contains("退出市场"), "Lifecycle: cannot start 汉卡 project after 1996 sunset (msg=%s)" % String(pr_hk.get("msg", "")))
	var open_ids: Array = []
	for c in OperationsSim.rd_open_categories(st97, data):
		open_ids.append(int(c["id"]))
	var avail_ids: Array = []
	for c in OperationsSim.available_categories(st97, data):
		avail_ids.append(int(c["id"]))
	_assert(11 in avail_ids and not (11 in open_ids), "Lifecycle: 汉卡 stays in available_categories but is removed from rd_open_categories")
	_assert(OperationsSim.retired_categories(st97, data).size() == 1, "Lifecycle 1997: exactly one retired category (汉卡)")
	_assert(8 in open_ids and 12 in open_ids, "Lifecycle 1997: 软驱/Modem still open (2007/2008 sunset)")

	# 退市品类存量自研品视同技术老化：停自动补货、退出广告/招标池，仅余温清仓
	var st_obs: GameState = GameState.from_dict(st97.to_dict())
	st_obs.own_products.append({"id": 9701, "name": "老汉卡", "category_id": 11, "kind": "hardware", "version": 1, "weighted_score": 82, "sell_price": 1200, "base_price": 1200, "unit_cost": 420, "stock": 60, "age_months": 3, "last_month_sold": 20, "obsolete": false})
	MarketSim.sync_product_lifecycle_flags(st_obs, data)
	_assert(bool(st_obs.own_products[0]["obsolete"]), "Lifecycle: own product in sunset category is flagged obsolete (age 3 months, otherwise healthy)")
	var bulk: Dictionary = MarketSim.bulk_restock_plan(st_obs)
	var in_plan: bool = false
	for it in bulk.get("items", []):
		if int((it as Dictionary).get("prod_id", -1)) == 9701 or int((it as Dictionary).get("id", -1)) == 9701:
			in_plan = true
	_assert(not in_plan, "Lifecycle: auto-restock plan skips sunset-category own product")

	# 退市 / 老化的存量品退出广告：广宣月费不再计提，且不能再对它新开广告（否则广告面板显示 ¥0 而账上照扣）
	var st_ad: GameState = GameState.from_dict(st97.to_dict())
	st_ad.own_products.append({"id": 9702, "name": "老汉卡二代", "category_id": 11, "kind": "hardware", "version": 1, "weighted_score": 82, "sell_price": 1200, "base_price": 1200, "unit_cost": 420, "stock": 30, "age_months": 3, "ad_tier": 2, "obsolete": false})
	var dead_pid_ad: int = -1
	for cp_ad in data.catalog_products:
		if int(cp_ad.get("retire_month", 9999)) <= st_ad.turn_index:
			dead_pid_ad = int(cp_ad["pid"])
			break
	_assert(dead_pid_ad >= 0, "Lifecycle ads: precondition - a catalog product already retired in 1997")
	if dead_pid_ad >= 0:
		st_ad.agencies.append({"id": 9703, "name": "退市代理", "pid": dead_pid_ad, "ad_tier": 1, "retired": false, "months_left": 6, "stock": 20})
	MarketSim.sync_product_lifecycle_flags(st_ad, data)
	var ag_dead_ad: Dictionary = {}
	for ag_ad in st_ad.agencies:
		if int((ag_ad as Dictionary).get("id", -1)) == 9703:
			ag_dead_ad = ag_ad
	_assert(int(st_ad.own_products[0].get("ad_tier", -1)) == 0 and not ag_dead_ad.is_empty() and bool(ag_dead_ad.get("retired", false)) and int(ag_dead_ad.get("ad_tier", -1)) == 0, "Lifecycle ads: retired / obsolete stock exits advertising when its lifecycle flags sync")
	_assert(MarketSim.total_monthly_ad_spend(st_ad) == 0, "Lifecycle ads: total_monthly_ad_spend no longer bills ads on retired / obsolete stock")
	var ad_dead_r: Dictionary = MarketSim.set_product_ad_tier(st_ad, "own:9702", 1)
	_assert(not bool(ad_dead_r.get("ok", false)) and int(st_ad.own_products[0].get("ad_tier", -1)) == 0, "Lifecycle ads: set_product_ad_tier refuses retired / obsolete targets")

	# 景气乘数叠加：退市后 category_market_info.mult 应低于原 0.88 下限（生命周期乘数不受景气窄带钳制）
	var mkt97: Dictionary = MarketSim.category_market_info(st97, data, 11)
	_assert(float(mkt97["mult"]) < 0.5 and String(mkt97["badge"]).contains("退市"), "Lifecycle: market mult %.3f < 0.5 with 退市 badge (got %s)" % [float(mkt97["mult"]), String(mkt97["badge"])])
	var mkt93_ai: Dictionary = MarketSim.category_market_info(st93, data, 0)
	_assert(float(mkt93_ai["mult"]) >= 0.88, "Lifecycle: 文字处理 (evergreen) market mult unchanged at ≥0.88 (got %.3f)" % float(mkt93_ai["mult"]))

	# 一次性事件：进入退潮期（peak_month 当月）与正式退市当月各推送一条 lab 事件，其余月份不刷屏
	var st_ev: GameState = TurnEngine.create_new_game(data, "heir", "汉卡事件", 9601)
	var rng_ev: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_ev.seed = 1996
	var fired_peak: int = 0
	var fired_sunset: int = 0
	var stray: int = 0
	for t_i in range(100, 160):
		st_ev.year = 1984 + t_i / 12
		st_ev.month = t_i % 12 + 1
		st_ev.turn_index = t_i
		var ev_arr: Array = []
		MarketSim.step_category_markets(st_ev, data, rng_ev, ev_arr)
		for e in ev_arr:
			if String(e.get("type", "")) == "category_decline":
				fired_peak += 1
				_assert(t_i == 120, "Lifecycle event: decline warning fires exactly at peak_month 120 (got t=%d)" % t_i)
			elif String(e.get("type", "")) == "category_sunset":
				fired_sunset += 1
				_assert(t_i == 144, "Lifecycle event: sunset notice fires exactly at sunset_month 144 (got t=%d)" % t_i)
			else:
				stray += 1
	_assert(fired_peak == 1 and fired_sunset == 1 and stray == 0, "Lifecycle events: exactly one decline + one sunset notice across 1992-1997 (peak=%d sunset=%d stray=%d)" % [fired_peak, fired_sunset, stray])

	# 友商不再在退市赛道立项：1997 年起推进 60 个月，友商新品的品类不得为汉卡（旧竞品靠 36 月自然到期）
	var st_rv: GameState = TurnEngine.create_new_game(data, "heir", "友商退市", 9702)
	st_rv.year = 1997
	st_rv.month = 1
	st_rv.turn_index = (1997 - 1984) * 12
	var rng_rv: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_rv.seed = 1997
	var hk_launch: int = 0
	var total_launch: int = 0
	for t_r in range(60):
		st_rv.year = 1984 + ((1997 - 1984) * 12 + t_r) / 12
		st_rv.month = ((1997 - 1984) * 12 + t_r) % 12 + 1
		st_rv.turn_index = (1997 - 1984) * 12 + t_r
		var before_n: int = st_rv.rival_products.size()
		var ev_rv: Array = []
		RivalAiSim.step_monthly_rivals(st_rv, data, rng_rv, ev_rv)
		if st_rv.rival_products.size() > before_n:
			total_launch += 1
			if int(st_rv.rival_products[st_rv.rival_products.size() - 1].get("category_id", -1)) == 11:
				hk_launch += 1
	_assert(hk_launch == 0, "Rivals: no rival launches 汉卡 after 1996 sunset (got %d in 60 months)" % hk_launch)
	_assert(total_launch > 0, "Rivals: rival launches still happen in other categories after sunset (%d in 60 months)" % total_launch)

	# 软驱 2007 / Modem 2008：同样按史实退市
	var st08: GameState = TurnEngine.create_new_game(data, "heir", "存储退市", 8001)
	st08.year = 2008
	st08.month = 1
	st08.turn_index = (2008 - 1984) * 12
	_assert(String(OperationsSim.category_lifecycle(st08, cat_floppy)["phase"]) == "sunset", "Lifecycle 2008-01: 软驱 sunset (2007)")
	_assert(String(OperationsSim.category_lifecycle(st08, cat_modem)["phase"]) == "sunset", "Lifecycle 2008-01: Modem sunset (2008)")
	_assert(String(OperationsSim.category_lifecycle(st08, cat_ai)["phase"]) == "alive" and is_equal_approx(float(OperationsSim.category_lifecycle(st08, cat_ai)["mult"]), 1.0), "Lifecycle 2008: AI 芯片 alive ×1.0")

	# 批次 5（P1-a/b）：年代化自研寿命冻结 + 旧档回推 + 后期友商竞争压力收窄
	_assert(OperationsSim.product_max_life({"kind": "hardware", "launch_year": 1988}, 2020) == 60, "Era life: 1988 hw frozen at 60m even in 2020")
	_assert(OperationsSim.product_max_life({"kind": "hardware", "launch_year": 2018, "focus_extra_life": 8}, 2018) == 56, "Era life: 2018 hw 48m + 8m extra = 56m")
	_assert(OperationsSim.product_max_life({"kind": "software", "launch_year": 2018}, 2018) == 56, "Era life: 2018 sw 56m")
	_assert(OperationsSim.product_max_life({"kind": "hardware", "age_months": 12}, 2016) == 48, "Era life legacy fallback: age 12m in 2016 -> launch 2015 -> 48m")
	_assert(OperationsSim.product_obsolete_age(60) == 48 and OperationsSim.product_obsolete_age(48) == 38, "Era obsolete age: 60->48m (1980s unchanged), 48->38m (2014+ proportional)")
	var st_c84: GameState = TurnEngine.create_new_game(data, "heir", "竞争84", 8411)
	st_c84.year = 1988
	st_c84.rival_products = [{"id": 1, "rival_id": 1, "rival_name": "劲敌", "name": "竞品1", "category_id": 0, "quality": 80, "price": 1000, "age_months": 3}]
	var c84: Dictionary = RivalAiSim.category_competition_info(st_c84, 0, 80, 1000)
	st_c84.year = 2018
	var c18: Dictionary = RivalAiSim.category_competition_info(st_c84, 0, 80, 1000)
	_assert(float(c18["comp_factor"]) < float(c84["comp_factor"]) and int(c18["share_pct"]) <= int(c84["share_pct"]), "Era competition: 2018 player hidden edge narrower than 1988 (%.3f < %.3f)" % [float(c18["comp_factor"]), float(c84["comp_factor"])])

	# F-02 时代主线任务线：双路径达成 + 未到年代不触发 + 存档往返
	var st_q: GameState = TurnEngine.create_new_game(data, "heir", "时代主线", 9801)
	_assert(String(GuideSteps.active_era_quest(st_q, data).get("id", "")) == "q_pc_era", "Era quest 1984: active quest starts at q_pc_era")
	st_q.own_products.append({"id": 9811, "name": "先锋字处理", "category_id": 0, "kind": "software", "weighted_score": 78, "sell_price": 800, "base_price": 800, "unit_cost": 120, "stock": 30})
	var ev_q1: Array = []
	ProgressionSim.check_milestones(st_q, data, ev_q1)
	_assert(st_q.completed_era_quests.has("q_pc_era") and not st_q.completed_era_quests.has("q_net_era"), "Era quest 1984: q_pc_era completes via >=75 product while future q_net_era stays locked")
	_assert(GuideSteps.active_era_quest(st_q, data).is_empty(), "Era quest 1984: no future-era quest shown before 1993")
	st_q.year = 1995
	_assert(String(GuideSteps.active_era_quest(st_q, data).get("id", "")) == "q_net_era", "Era quest 1995: unlocks q_net_era once era arrives")
	st_q.ipo_completed = true
	var ev_q2: Array = []
	ProgressionSim.check_milestones(st_q, data, ev_q2)
	_assert(st_q.completed_era_quests.has("q_net_era"), "Era quest 1995: q_net_era completes via IPO path")
	var st_q_rt: GameState = GameState.from_dict(st_q.to_dict())
	_assert(st_q_rt.completed_era_quests.has("q_pc_era") and st_q_rt.completed_era_quests.has("q_net_era"), "Era quest save round-trip preserves completed_era_quests")

	# 数值与内容回归：时代事件 rd_perm 生效、20/20 品类全股票覆盖、S/SS/SSS 三档分层阈值
	var st_rdb: GameState = TurnEngine.create_new_game(data, "heir", "研发加速", 9812)
	var rd_b4: float = st_rdb.rd_bonus
	st_rdb.pending_era_event = {"id": "test_rd", "title": "测试事件", "choices": [{"label": "研发投入", "cash": 0, "rep": 1, "rd_perm": 0.05}]}
	ProgressionSim.apply_era_choice(st_rdb, 0)
	_assert(st_rdb.rd_bonus >= rd_b4 + 0.049, "Era choice rd_perm boosts state.rd_bonus cleanly (%.3f -> %.3f)" % [rd_b4, st_rdb.rd_bonus])
	var stk_cat_set: Dictionary = {}
	for sk_c in data.stocks:
		stk_cat_set[int(sk_c.get("category_id", -1))] = true
	_assert(stk_cat_set.size() == data.categories.size(), "Stocks cover all %d tech categories (got %d)" % [data.categories.size(), stk_cat_set.size()])
	_assert(ProgressionSim.GRADE_B < ProgressionSim.GRADE_A and ProgressionSim.GRADE_A < ProgressionSim.GRADE_S and ProgressionSim.GRADE_S + 2 <= ProgressionSim.GRADE_SS and ProgressionSim.GRADE_SS + 2 <= ProgressionSim.GRADE_SSS and ProgressionSim.GRADE_SSS < ProgressionSim.SCORE_MAX, "Grade thresholds cleanly separate S(%d) / SS(%d) / SSS(%d) < SCORE_MAX(%d)" % [ProgressionSim.GRADE_S, ProgressionSim.GRADE_SS, ProgressionSim.GRADE_SSS, ProgressionSim.SCORE_MAX])

	# 数值口径回归：界面展示的数字必须与模拟层实际结算同源（2.9 深度审查修正）
	# (1) 单厂月产能走工厂专用扩产曲线（同 total_factory_capacity），不能用卖场吞吐的 era_capacity_scale
	var st_fc: GameState = TurnEngine.create_new_game(data, "heir", "产能口径测企", 9813)
	var sites_bak_fc: Array = st_fc.owned_sites
	st_fc.owned_sites = [{"landmark_id": 777, "name": "口径测试工厂", "mode": "owned", "role": "factory", "level": 1, "factory_capacity": 1000, "staff_capacity": 30, "store_capacity": 0, "monthly_rent": 0}]
	st_fc.year = 2026
	var fac_mult_fc: float = float(EstateSim.district_bonus_summary(st_fc).get("factory_cap_mult", 1.0))
	var one_fac_cap: int = EstateSim.site_factory_capacity(st_fc, 1000)
	_assert(EstateSim.era_factory_capacity_scale(2026) > EstateSim.era_capacity_scale(2026) * 1.3, "Factory Capacity 1: precondition - by 2026 the factory curve outruns the store curve (%.2fx vs %.2fx)" % [EstateSim.era_factory_capacity_scale(2026), EstateSim.era_capacity_scale(2026)])
	_assert(one_fac_cap == int(round(1000.0 * fac_mult_fc * EstateSim.era_factory_capacity_scale(2026))) and one_fac_cap != int(round(1000.0 * fac_mult_fc * EstateSim.era_capacity_scale(2026))), "Factory Capacity 2: single-factory monthly capacity follows the factory curve (%d vs store-curve %d)" % [one_fac_cap, int(round(1000.0 * fac_mult_fc * EstateSim.era_capacity_scale(2026)))])
	_assert(EstateSim.total_factory_capacity(st_fc) == one_fac_cap, "Factory Capacity 3: per-site capacity equals total_factory_capacity for a lone factory")
	st_fc.year = 1984
	_assert(EstateSim.site_factory_capacity(st_fc, 1000) == 1000, "Factory Capacity 4: 1984 capacity stays at the 1.0x base")
	st_fc.owned_sites = sites_bak_fc

	# (2) 订单回款口径：自研品按销售渠道让利后的净价结算——履约预览、冲标预览、迟交事件都不得再报毛额
	var st_on: GameState = TurnEngine.create_new_game(data, "heir", "订单口径测企", 9814)
	var op_on: Dictionary = {
		"id": 9701, "name": "渠道让利测试品", "category_id": 0, "kind": "software", "version": 1,
		"weighted_score": 70, "base_price": 1000, "sell_price": 1000, "unit_cost": 200, "stock": 500,
		"awareness": 60.0, "protection_level": 0, "sales_channel": 2, "bug_risk": 0, "age_months": 1,
	}
	st_on.own_products.append(op_on)
	var od_on: Dictionary = {"id": 9702, "kind": "wholesale", "client_name": "口径客户", "product_key": "own:9701", "product_name": "渠道让利测试品", "qty": 40, "unit_price": 1000, "expires_in": 3}
	var pv_on: Dictionary = MarketSim.order_fulfill_preview(st_on, od_on)
	_assert(int(pv_on.get("net_unit_price", -1)) == 850 and int(pv_on.get("gross_rev", -1)) == 34000, "Order Payout 1: own-product order preview reports net unit price and net revenue (850 x 40 = 34000, not 40000)")
	_assert(MarketSim.order_payout(st_on, od_on) == 34000, "Order Payout 2: order_payout returns the net amount")
	st_on.pending_orders.append(od_on)
	var cash_on: int = st_on.cash
	var ful_on: Dictionary = MarketSim.fulfill_order(st_on, 9702)
	_assert(bool(ful_on.get("ok", false)) and int(ful_on.get("revenue", 0)) == 34000 and st_on.cash == cash_on + 34000, "Order Payout 3: fulfilling the order pays exactly the previewed net amount")
	var od_tb: Dictionary = {"id": 9703, "kind": "tender", "client_name": "冲标客户", "product_key": "own:9701", "product_name": "渠道让利测试品", "qty": 40, "unit_price": 1000, "expires_in": 3}
	var bpv_on: Dictionary = MarketSim.tender_bid_preview(st_on, data, od_tb)
	_assert(int(bpv_on.get("bid_unit_price", 0)) == 1120 and int(bpv_on.get("bid_total", -1)) == 38080 and int(bpv_on.get("extra_rev", -1)) == 4080, "Order Payout 4: tender bid preview nets out the channel fee (bid %d / extra %d, not 44800 / 4800)" % [int(bpv_on.get("bid_total", -1)), int(bpv_on.get("extra_rev", -1))])
	var ag_sig_on: Dictionary = MarketSim.sign_agency(st_on, data, int(MarketSim.available_catalog(st_on, data)[0]["pid"]), 20)
	var ag_on: Dictionary = st_on.agencies[0] if not st_on.agencies.is_empty() else {}
	var od_ag: Dictionary = {"id": 9704, "kind": "wholesale", "client_name": "代理客户", "product_key": "ag:%d" % int(ag_on.get("pid", -1)), "product_name": String(ag_on.get("name", "代理品")), "qty": 10, "unit_price": 1000, "expires_in": 3}
	_assert(bool(ag_sig_on.get("ok", false)) and MarketSim.order_payout(st_on, od_ag) == 10000, "Order Payout 5: agency products keep the full contract price (no channel fee)")

	# (3) 迟交 7 折事件里的「仍可回款」与折让同样按净额
	var st_lt: GameState = TurnEngine.create_new_game(data, "heir", "迟交口径测企", 9815)
	var op_lt: Dictionary = {
		"id": 9711, "name": "迟交口径测试品", "category_id": 0, "kind": "software", "version": 1,
		"weighted_score": 70, "base_price": 1000, "sell_price": 1000, "unit_cost": 200, "stock": 500,
		"awareness": 60.0, "protection_level": 0, "sales_channel": 2, "bug_risk": 0, "age_months": 1,
	}
	st_lt.own_products.append(op_lt)
	st_lt.set_auto_ops_mode(0)
	st_lt.pending_orders = [{"id": 9712, "kind": "wholesale", "client_name": "迟交客户", "product_key": "own:9711", "product_name": "迟交口径测试品", "qty": 10, "unit_price": 1000, "expires_in": 1}]
	MarketSim.set_own_product_channel(st_lt, 9711, 0)
	var late_ev_on: Dictionary = {}
	for ev_lt in TurnEngine.advance_month(st_lt, data):
		if String((ev_lt as Dictionary).get("type", "")) == "orders_late":
			late_ev_on = ev_lt
	_assert(not late_ev_on.is_empty() and int(late_ev_on.get("recoverable_revenue", -1)) == 5950 and int(late_ev_on.get("discount_loss", -1)) == 2550, "Order Payout 6: late-delivery event reports net recoverable 5950 and net discount 2550 (15%% fee product, got %s / %s)" % [str(late_ev_on.get("recoverable_revenue", "none")), str(late_ev_on.get("discount_loss", "none"))])

	# (4) 新项目工期预估把「立项后多 1 个并行项目」的分摊算进去（同 settle_monthly_research 的共享除数）
	var st_eta: GameState = TurnEngine.create_new_game(data, "heir", "工期预估测企", 9816)
	st_eta.cash = 3000000
	var cands_eta: Array = TalentSim.available_candidates(st_eta, data)
	if not cands_eta.is_empty():
		TalentSim.hire_talent(st_eta, data, int(cands_eta[0]["id"]), "lab")
	EstateSim.lease_landmark(st_eta, data, 2, "lab")
	var sp1: Dictionary = OperationsSim.start_project(st_eta, data, 0, "预估甲", [4, 3, 3])
	var sp2: Dictionary = OperationsSim.start_project(st_eta, data, 1, "预估乙", [4, 3, 3])
	if bool(sp1.get("ok", false)) and bool(sp2.get("ok", false)) and st_eta.active_projects.size() == 2:
		var p_new: Dictionary = st_eta.active_projects[1]
		var eta_launched: Dictionary = OperationsSim.estimate_project_monthly_step(st_eta, data, p_new)
		st_eta.active_projects.pop_back()
		var eta_plain: Dictionary = OperationsSim.estimate_project_monthly_step(st_eta, data, p_new)
		var eta_extra: Dictionary = OperationsSim.estimate_project_monthly_step(st_eta, data, p_new, 1)
		_assert(int(eta_plain.get("months_left", 0)) < int(eta_launched.get("months_left", 0)), "Project ETA 1: precondition - ignoring the incoming project understates the real duration (%d vs %d months)" % [int(eta_plain.get("months_left", 0)), int(eta_launched.get("months_left", 0))])
		_assert(int(eta_extra.get("months_left", -1)) == int(eta_launched.get("months_left", -2)) and is_equal_approx(float(eta_extra.get("step_pct", 0.0)), float(eta_launched.get("step_pct", 1.0))), "Project ETA 2: preview with count_extra=1 matches the estimate once the project is really launched")
	else:
		_assert(false, "Project ETA 0: precondition - two projects can be launched for the estimate check (%s / %s)" % [str(sp1.get("msg", "")), str(sp2.get("msg", ""))])

	# =====================================================================
	# Phase 1 Commercial P0 Economy & Scenario Anti-Exploit Regressions
	# =====================================================================
	# (A) Overdraft penalty interest (v3.7 D2 opening grace 1.2%/mo -> post-grace 2.5%/mo) & tightened bankruptcy floor
	var st_od: GameState = TurnEngine.create_new_game(data, "speculator", "透支测试", 9901)
	st_od.cash = -20000
	var fc_grace_neg: int = TurnEngine.estimate_monthly_fixed_cost(st_od, data)
	st_od.cash = 20000
	var fc_grace_pos: int = TurnEngine.estimate_monthly_fixed_cost(st_od, data)
	_assert(fc_grace_neg - fc_grace_pos == 240, "v3.7 D2 Opening Grace Overdraft: first 6m (-20k) incurs 1.2%% monthly interest (+240, got +%d)" % (fc_grace_neg - fc_grace_pos))
	st_od.turn_index = 6
	st_od.cash = -20000
	var fc_neg: int = TurnEngine.estimate_monthly_fixed_cost(st_od, data)
	st_od.cash = 20000
	var fc_pos: int = TurnEngine.estimate_monthly_fixed_cost(st_od, data)
	_assert(fc_neg - fc_pos == 500, "P0-1 Overdraft: post-grace negative cash (-20k) incurs 2.5%% monthly penalty interest (+500, got +%d)" % (fc_neg - fc_pos))
	var st_od_hc: GameState = TurnEngine.create_new_game(data, "speculator", "硬核破产线", 9902, 1, "1984", true)
	st_od_hc.turn_index = 6
	st_od_hc.cash = -50000
	TurnEngine.advance_month(st_od_hc, data)
	_assert(st_od_hc.bankrupt, "P0-1 Bankruptcy Floor: post-grace hardcore mode triggers bankruptcy below -45k cash")

	# (B) Secondary offering dilutes real founder net worth (no 346:1 cash printer) + 3-use cap
	var st_so: GameState = TurnEngine.create_new_game(data, "speculator", "定增防刷测企", 9903)
	st_so.year = 2020
	st_so.turn_index = 432
	st_so.cash = 500000000
	st_so.reputation = 85
	st_so.total_own_products_launched = 4
	StockSim.init_stocks(st_so, data)
	StockSim.execute_ipo(st_so, data)
	var nw_before_so: int = st_so.net_worth(data)
	var so_r1: Dictionary = StockSim.execute_secondary_offering(st_so, data)
	var nw_after_so: int = st_so.net_worth(data)
	_assert(bool(so_r1.get("ok", false)) and nw_after_so <= nw_before_so, "P0-2 Secondary Offering: dilutes founder equity so net worth cannot jump from thin air (%d -> %d)" % [nw_before_so, nw_after_so])
	st_so.ipo_offering_count = StockSim.MAX_SECONDARY_OFFERINGS
	st_so.last_offering_turn = -99
	var so_cap_blk: Dictionary = StockSim.execute_secondary_offering(st_so, data)
	_assert(not bool(so_cap_blk.get("ok", true)), "P0-2 Secondary Offering: blocks beyond lifetime cap (%d)" % StockSim.MAX_SECONDARY_OFFERINGS)

	# (C) Patent vintage anchoring & buyer rival cash deduction
	var st_pat: GameState = TurnEngine.create_new_game(data, "speculator", "专利防套利", 9904)
	st_pat.year = 2024
	st_pat.turn_index = 480
	var old_84_prod: Dictionary = {"id": 991, "name": "1984老软件", "category_id": 0, "kind": "software", "weighted_score": 85, "base_price": 800, "sell_price": 800, "dev_cost": 22200, "launch_year": 1984, "patent_licensed_rivals": []}
	st_pat.own_products.append(old_84_prod)
	var off_84_in_24: Dictionary = OperationsSim.estimate_patent_license_offer(st_pat, data, old_84_prod)
	_assert(int(off_84_in_24["upfront"]) <= 20000 and int(off_84_in_24["months"]) == 6, "P0-3 Patent Vintage: 1984 product held to 2024 stays anchored to 1984 dev_cost (upfront=%d, months=%d)" % [int(off_84_in_24["upfront"]), int(off_84_in_24["months"])])
	var rv_rich0: Dictionary = RivalAiSim.active_rivals(st_pat)[0]
	var rv_cash_pre: int = int(rv_rich0.get("cash", 0))
	for rv_k in RivalAiSim.active_rivals(st_pat):
		if int(rv_k.get("cash", 0)) > rv_cash_pre:
			rv_rich0 = rv_k
			rv_cash_pre = int(rv_k.get("cash", 0))
	var pat_exec: Dictionary = OperationsSim.license_out_product_patent(st_pat, data, 991)
	_assert(bool(pat_exec.get("ok", false)) and int(rv_rich0.get("cash", 0)) == rv_cash_pre - int(pat_exec.get("upfront", 0)), "P0-3 Patent Buyer Cash: deducts upfront license fee from buyer rival")

	# (D) R&D pace weighted accrual prevents last-month polish exploit
	var st_pw: GameState = TurnEngine.create_new_game(data, "tsinghua", "节奏防切测企", 9905)
	st_pw.cash = 500000
	var c_pw: Array = TalentSim.market_candidates(st_pw, data)
	TalentSim.hire_talent(st_pw, data, int(c_pw[0]["id"]), "lab")
	OperationsSim.start_project(st_pw, data, 0, "冲刺切精雕", [4, 3, 3])
	var pr_pw: Dictionary = st_pw.active_projects[0]
	pr_pw["work_pace"] = 2
	var rng_pw: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_pw.seed = 9905
	for _mi in range(4):
		if not st_pw.active_projects.is_empty():
			OperationsSim.settle_monthly_research(st_pw, data, rng_pw, [])
	if not st_pw.active_projects.is_empty():
		pr_pw["work_pace"] = 0
		var avg_pace_q: float = float(pr_pw.get("pace_q_weighted_sum", 0.0)) / maxf(0.01, float(pr_pw.get("pace_q_weight", 0.0)))
		_assert(avg_pace_q < 0.0, "P0-6 R&D Pace Accrual: sprinting accrues negative weighted quality (%.2f), blocking last-month polish switch" % avg_pace_q)

	# (E) 2000/2010 scenario parity, RD_BONUS_CAP=0.75 overflow & challenge mode loopholes
	var st_2010: GameState = TurnEngine.create_new_game(data, "heir", "千禧后测企", 9906, 1, "2010")
	var old_giant_cash: int = 0
	var new_startup_cash: int = 0
	for rv_10 in st_2010.rivals:
		if int(rv_10.get("found_year", 1984)) == 1984 and old_giant_cash == 0:
			old_giant_cash = int(rv_10.get("cash", 0))
		if int(rv_10.get("found_year", 1984)) == 2010 and new_startup_cash == 0:
			new_startup_cash = int(rv_10.get("cash", 0))
	_assert(old_giant_cash >= new_startup_cash / 2 and old_giant_cash >= 5000000, "P0 Scenario 2010: 1984 incumbents scaled to 2010 economy (%d vs 2010 startup %d)" % [old_giant_cash, new_startup_cash])
	_assert(String((st_2010.newspapers[0] as Dictionary).get("rival_news", [""])[0]).find("2010 年初春") != -1, "P0 Scenario 2010: inaugural newspaper uses start year instead of hardcoded 1984")
	var ipo_10: Dictionary = StockSim.ipo_requirements(st_2010, data)
	_assert(int(ipo_10.get("need_net_worth", 0)) > 10000000, "P0 Scenario 2010: IPO net-worth bar scales with start year (need=%d)" % int(ipo_10.get("need_net_worth", 0)))
	var st_2000: GameState = TurnEngine.create_new_game(data, "speculator", "千禧测企", 9907, 1, "2000")
	var q_93: Dictionary = QuestSim.evaluate_era_status(st_2000, data, data.era_quests_by_id["era_1993_web"])
	_assert(not bool(q_93.get("can_claim", true)) and not bool(q_93.get("main_done", true)), "P0 Scenario 2000: skips era_1993_web instead of 12-month IPO trap")
	var st_cap_ov: GameState = TurnEngine.create_new_game(data, "tsinghua", "研发满帽", 9908)
	st_cap_ov.rd_bonus = GameState.RD_BONUS_CAP
	var cash_ov_pre: int = st_cap_ov.cash
	var ov_res: Dictionary = st_cap_ov.add_rd_bonus(0.05)
	_assert(GameState.RD_BONUS_CAP >= 0.74 and int(ov_res.get("overflow_cash", 0)) > 0 and st_cap_ov.cash > cash_ov_pre, "P0 RD_BONUS_CAP: raised to 0.75 and overflow converts into rebate instead of +0.0%%")
	var st_pr: GameState = TurnEngine.create_new_game(data, "tsinghua", "纯研严守", 9909, 1, "1984", false, false, "pure_rd")
	if not st_pr.rival_products.is_empty():
		var pr_rv_blk: Dictionary = MarketSim.sign_rival_product_agency(st_pr, data, int((st_pr.rival_products[0] as Dictionary)["id"]), 10)
		_assert(not bool(pr_rv_blk.get("ok", true)), "P0 Challenge pure_rd: blocks rival product agency loophole")
	var st_nl2: GameState = TurnEngine.create_new_game(data, "heir", "零贷严守", 9910, 1, "1984", false, false, "no_loan")
	st_nl2.pending_npc_event = {"id": "test_bank", "title": "银行", "choices": [{"label": "贷", "action": "visitor_bank_loan", "loan_amount": 50000}]}
	var nl_v_blk: Dictionary = NpcEventSim.apply_npc_choice(st_nl2, 0)
	_assert(not bool(nl_v_blk.get("ok", true)) and st_nl2.debt == 0 and not st_nl2.pending_npc_event.is_empty(), "P0 Challenge no_loan: blocks visitor low-interest bank loan bypass and preserves modal")
	var nl_era_aff: Dictionary = ProgressionSim.era_choice_affordability(st_nl2, [{"label": "借贷", "cash": 50000, "debt": 50000}], 0)
	_assert(not bool(nl_era_aff.get("allowed", true)), "P0 Challenge no_loan: blocks era event debt choices")

	# =====================================================================
	# Phase 2A 1993-2026 Era Mechanics, Highlight Flags & Strategy Rebalance
	# =====================================================================
	var st_p2a: GameState = TurnEngine.create_new_game(data, "speculator", "后半程测企", 9920)
	st_p2a.year = 2019
	st_p2a.turn_index = 420
	st_p2a.owned_sites.append({"landmark_id": 6, "name": "二号卖场", "mode": "rent", "role": "store", "level": 1, "staff_capacity": 12, "store_capacity": 120, "monthly_rent": 4000})
	var eb_2019: Dictionary = ProgressionSim.era_and_strategy_bonuses(st_p2a)
	_assert(bool(eb_2019.get("mega_chain_active", false)) and is_equal_approx(float(eb_2019.get("store_cap_mult", 1.0)), 1.15), "Phase 2A mega_chain: active in 2001+ with >=2 commercial sites (+15%% store cap)")
	_assert(bool(eb_2019.get("ecom_active", false)) and float(eb_2019.get("ecom_store_load_mult", 1.0)) < 0.70 and float(eb_2019.get("dist_bw_mult", 1.0)) >= 1.14, "Phase 2A ecom: cuts physical store load -35%% and boosts distributor bandwidth +15%%")
	_assert(bool(eb_2019.get("xinchuang_active", false)) and float(eb_2019.get("tender_qty_mult", 1.0)) >= 1.24 and float(eb_2019.get("tender_price_bonus", 0.0)) >= 0.15, "Phase 2A xinchuang: boosts government tender frequency, qty, and price")
	for fl_k in ["route_capital_ipo", "route_industrial_steady", "ipo_roadshow_done", "strategy_ma_focus", "strategy_organic_rd", "crown_eco_expansion", "crown_tech_moat", "sprint_allin", "sprint_legacy"]:
		st_p2a.story_flags[fl_k] = true
	var eb_flags: Dictionary = ProgressionSim.era_and_strategy_bonuses(st_p2a)
	_assert(int(eb_flags.get("rd_quality_bonus", 0)) == 7 and float(eb_flags.get("ma_discount", 0.0)) >= 0.079 and float(eb_flags.get("ops_cost_discount", 0.0)) >= 0.069 and float(eb_flags.get("ipo_raise_mult", 1.0)) >= 1.13, "Phase 2A Highlight Flags: all 9 strategic decision flags produce active gameplay payoffs")

	# Dynamic recall boomerang window (triggers in 2005 even past 1998-10 + 18m) & 2007/2012 blank-year coverage
	var st_rb: GameState = TurnEngine.create_new_game(data, "speculator", "动态反噬测企", 9921)
	st_rb.year = 2005
	st_rb.month = 3
	st_rb.story_flags["covered_recall"] = true
	st_rb.pending_era_event = {}
	var ev_rb_out: Array = []
	ProgressionSim.check_era_events(st_rb, data, ev_rb_out)
	_assert(String(st_rb.pending_era_event.get("id", "")) == "ev_chain_recall_boomerang", "Phase 2A Dynamic Recall: ev_chain_recall_boomerang triggers in 2005 after late cover-up")
	var has_2007_ev: bool = false
	var has_2012_ev: bool = false
	for ev_y_chk in data.era_events:
		var yy_c: int = int((ev_y_chk as Dictionary).get("year", 0))
		if yy_c == 2007:
			has_2007_ev = true
		elif yy_c == 2012:
			has_2012_ev = true
	_assert(has_2007_ev and has_2012_ev, "Phase 2A Blank Years: both 2007 and 2012 now have historical era events")

	# Stock single-position cap (v3.7 B1-B7 calibrated to 1.15M * 16 = 18.4M in 2026) & espionage cheaper than legal patent_license
	var st_stk26: GameState = TurnEngine.create_new_game(data, "speculator", "股市上限测企", 9922)
	st_stk26.year = 2026
	var cap_26: int = StockSim.max_position_value_per_stock(st_stk26)
	_assert(cap_26 >= 16000000 and cap_26 <= 22000000, "v3.7 Stock Cap: 2026 single-stock cap matches ~18.4M B1-B7 spec (got %d)" % cap_26)
	var st_sp88: GameState = TurnEngine.create_new_game(data, "speculator", "间谍平衡测企", 9923)
	st_sp88.year = 1988
	_assert(RivalrySim.spy_op_cost(st_sp88, "tech_espionage") < NpcEventSim.rival_license_cost(st_sp88), "Phase 2A Espionage Rebalance: tech_espionage costs less than legal patent_license (%d < %d)" % [RivalrySim.spy_op_cost(st_sp88, "tech_espionage"), NpcEventSim.rival_license_cost(st_sp88)])

	# v3.2 Late protagonist arcs (2010–2024): every protagonist has >= 2 late events & 2010 scenario fires them
	var late_protag_counts: Dictionary = {}
	for ev_p in data.era_events:
		var epd: Dictionary = ev_p as Dictionary
		var rpid: String = String(epd.get("protagonist_id", ""))
		if not rpid.is_empty() and int(epd.get("year", 0)) >= 2010:
			late_protag_counts[rpid] = int(late_protag_counts.get(rpid, 0)) + 1
	var all_protags_covered: bool = true
	for pr_d in data.protagonists:
		var pid_c: String = String((pr_d as Dictionary).get("id", ""))
		if int(late_protag_counts.get(pid_c, 0)) < 2:
			all_protags_covered = false
	_assert(all_protags_covered, "v3.2 Late Protagonist Arcs: all 5 protagonists have >= 2 exclusive events in 2010-2024 (%s)" % str(late_protag_counts))
	var st_p10: GameState = TurnEngine.create_new_game(data, "tsinghua", "后期剧情测企", 9924, 1, "2010")
	st_p10.year = 2011
	st_p10.month = 5
	st_p10.pending_era_event = {}
	var ev_p10: Array = []
	ProgressionSim.check_era_events(st_p10, data, ev_p10)
	_assert(String(st_p10.pending_era_event.get("id", "")) == "ev_protag_tsinghua_3", "v3.2 Late Protagonist Arc: 2010 scenario triggers ev_protag_tsinghua_3 in 2011-05")

	# v3.2 Late talent legendary scarcity calibration (2014-2026 ratio in 45%..70%, no 93% inflation)
	var late_tal_total: int = 0
	var late_tal_leg: int = 0
	for td_l in data.talents:
		var t_dict: Dictionary = td_l as Dictionary
		if int(t_dict.get("appear_year", 1984)) >= 2014:
			late_tal_total += 1
			if bool(t_dict.get("legendary", false)):
				late_tal_leg += 1
	var late_leg_ratio: float = float(late_tal_leg) / float(maxi(1, late_tal_total))
	_assert(late_tal_total >= 20 and late_leg_ratio >= 0.45 and late_leg_ratio <= 0.70, "v3.2 Talent Scarcity: 2014+ legendary ratio calibrated in 45%%..70%% (got %d/%d = %.1f%%)" % [late_tal_leg, late_tal_total, late_leg_ratio * 100.0])

	# v3.2 NoticeFlowController.classify_important_event extraction sanity
	var nc_danger: Dictionary = NoticeFlowController.classify_important_event({"type": "lawsuit_alert", "title": "法务警报", "text": "test"})
	var nc_gold: Dictionary = NoticeFlowController.classify_important_event({"type": "era_quest_ready", "title": "时代主线", "text": "test"})
	var nc_info: Dictionary = NoticeFlowController.classify_important_event({"type": "stock_ipo", "title": "新股上市", "text": "test"})
	_assert(String(nc_danger.get("severity", "")) == "danger" and String(nc_gold.get("severity", "")) == "gold" and String(nc_info.get("severity", "")) == "info", "v3.2 NoticeFlowController: classify_important_event routes danger/gold/info cleanly")


func _test_legend_c_suite_executives(data: DataLoader) -> void:
	# 1. Backward compatibility & save sanitization
	var old_dict: Dictionary = {
		"save_version": GameState.SAVE_VERSION,
		"year": 1992,
		"month": 3,
		"company_name": "旧档高管测企",
		"cash": 300000,
	}
	var st_old: GameState = GameState.from_dict(old_dict)
	_assert(
		st_old != null
		and int(st_old.executives.get("cto", 0)) == -1
		and int(st_old.executives.get("coo", 0)) == -1
		and int(st_old.executives.get("cfo", 0)) == -1,
		"C-Suite Save 1: old save lacking executives initializes to {-1,-1,-1}"
	)

	var st: GameState = TurnEngine.create_new_game(data, "heir", "内阁测企", 9951)
	st.cash = 5000000
	st.reputation = 60
	var leg_cto: Dictionary = {
		"id": 9001, "name": "谢伯川", "gender": "男", "age": 30, "role": "software", "room": "lab",
		"tech_skill": 95, "biz_skill": 65, "loyalty": 70, "affection": 45, "monthly_salary": 2000, "legendary": true,
	}
	var leg_coo: Dictionary = {
		"id": 9002, "name": "孙致和", "gender": "男", "age": 34, "role": "sales", "room": "sales",
		"tech_skill": 60, "biz_skill": 92, "loyalty": 70, "affection": 45, "monthly_salary": 2200, "legendary": true,
	}
	var leg_cfo: Dictionary = {
		"id": 9003, "name": "顾明涛", "gender": "男", "age": 38, "role": "mgmt", "room": "mgmt",
		"tech_skill": 62, "biz_skill": 90, "loyalty": 70, "affection": 45, "monthly_salary": 2400, "legendary": true,
	}
	var normal_emp: Dictionary = {
		"id": 9004, "name": "普通员工甲", "gender": "男", "age": 26, "role": "software", "room": "lab",
		"tech_skill": 80, "biz_skill": 60, "loyalty": 80, "affection": 40, "monthly_salary": 1000, "legendary": false,
	}
	st.staff = [leg_cto, leg_coo, leg_cfo, normal_emp]

	# 2. Eligibility & fit info
	var bad_app: Dictionary = TalentSim.appoint_executive(st, 9004, "cto")
	_assert(not bool(bad_app.get("ok", true)), "C-Suite Eligibility: non-legendary staff cannot be appointed")

	var fit_cto_m: Dictionary = TalentSim.executive_fit_info(leg_cto, "cto")
	var fit_cto_x: Dictionary = TalentSim.executive_fit_info(leg_cto, "coo")
	var fit_cfo_m: Dictionary = TalentSim.executive_fit_info(leg_cfo, "cfo")
	_assert(bool(fit_cto_m.get("matched", false)) and is_equal_approx(float(fit_cto_m.get("scale", 0.0)), 1.0), "C-Suite Fit: software legend matches CTO at 1.0x")
	_assert(not bool(fit_cto_x.get("matched", true)) and is_equal_approx(float(fit_cto_x.get("scale", 0.0)), 0.6), "C-Suite Fit: software/low-biz legend cross-fits COO at 0.6x")
	_assert(bool(fit_cfo_m.get("matched", false)) and is_equal_approx(float(fit_cfo_m.get("scale", 0.0)), 1.0), "C-Suite Fit: mgmt legend matches CFO at 1.0x")

	# 3. Appointment, stipend (+15%), loyalty (+12 once per turn), chronicle, save round-trip & sanitization
	var base_payroll: int = TalentSim.total_monthly_payroll(st)
	_assert(base_payroll == 7600, "C-Suite Payroll 1: baseline payroll without executives is 7600 (got %d)" % base_payroll)
	var chron_before: int = st.chronicle.size()
	var app_cto: Dictionary = TalentSim.appoint_executive(st, 9001, "cto")
	_assert(bool(app_cto.get("ok", false)) and TalentSim.executive_role_of(st, 9001) == "cto", "C-Suite Appoint 1: CTO appointed cleanly")
	_assert(int(leg_cto["loyalty"]) == 82, "C-Suite Appoint 2: first appointment boosts loyalty +12 (70 -> 82, got %d)" % int(leg_cto["loyalty"]))
	_assert(st.chronicle.size() == chron_before + 1, "C-Suite Appoint 3: first CTO appointment records chronicle")
	_assert(TalentSim.effective_monthly_salary(st, leg_cto) == 2300, "C-Suite Payroll 2: CTO effective salary gets +15%% stipend (2000 -> 2300, got %d)" % TalentSim.effective_monthly_salary(st, leg_cto))
	_assert(TalentSim.total_monthly_payroll(st) == 7900, "C-Suite Payroll 3: total_monthly_payroll includes +15%% stipend (7900, got %d)" % TalentSim.total_monthly_payroll(st))

	# Room reassignment keeps executive seat
	var mv_room: Dictionary = TalentSim.reassign_room(st, 9001, "mgmt")
	_assert(bool(mv_room.get("ok", false)) and TalentSim.executive_role_of(st, 9001) == "cto", "C-Suite Room: reassigning room preserves executive role")
	leg_cto["room"] = "lab"

	# Auto-move + same-turn anti-farm
	var move_coo: Dictionary = TalentSim.appoint_executive(st, 9001, "coo")
	_assert(bool(move_coo.get("ok", false)) and int(st.executives["cto"]) == -1 and int(st.executives["coo"]) == 9001, "C-Suite Move: appointing CTO to COO vacates CTO and fills COO")
	_assert(int(leg_cto["loyalty"]) == 82, "C-Suite Anti-Farm: moving seat in same turn does not re-grant +12 loyalty (got %d)" % int(leg_cto["loyalty"]))

	# Replacement drops outgoing executive loyalty by -6 (floor 20)
	leg_cto["loyalty"] = 24
	var rep_coo: Dictionary = TalentSim.appoint_executive(st, 9002, "coo")
	_assert(bool(rep_coo.get("ok", false)) and int(st.executives["coo"]) == 9002 and int(leg_cto["loyalty"]) == 20, "C-Suite Replace: displaced exec loses -6 loyalty floored at 20 (got %d)" % int(leg_cto["loyalty"]))

	# Dismiss restores salary & drops loyalty -6
	var dis_coo: Dictionary = TalentSim.dismiss_executive(st, "coo")
	_assert(bool(dis_coo.get("ok", false)) and int(st.executives["coo"]) == -1 and TalentSim.effective_monthly_salary(st, leg_coo) == 2200, "C-Suite Dismiss: dismissing COO clears seat and restores base salary")
	_assert(int(leg_coo["loyalty"]) == 76, "C-Suite Dismiss Loyalty: 82 -> 76 (got %d)" % int(leg_coo["loyalty"]))

	# Re-appoint CTO (no duplicate chronicle) & test save round-trip + malformed save sanitization
	var chron_before2: int = st.chronicle.size()
	TalentSim.appoint_executive(st, 9001, "cto")
	_assert(st.chronicle.size() == chron_before2, "C-Suite Chronicle: second CTO appointment does not duplicate first-time chronicle")
	TalentSim.appoint_executive(st, 9002, "coo")
	TalentSim.appoint_executive(st, 9003, "cfo")
	var rt_d: Dictionary = st.to_dict()
	var st_rt: GameState = GameState.from_dict(rt_d)
	_assert(
		st_rt != null
		and int(st_rt.executives["cto"]) == 9001
		and int(st_rt.executives["coo"]) == 9002
		and int(st_rt.executives["cfo"]) == 9003,
		"C-Suite Save 2: round-trip preserves all 3 executive seats"
	)
	var bad_d: Dictionary = st.to_dict()
	bad_d["executives"] = {"cto": 9004, "coo": 999999, "cfo": 9001}
	var st_san: GameState = GameState.from_dict(bad_d)
	_assert(
		st_san != null
		and int(st_san.executives["cto"]) == -1
		and int(st_san.executives["coo"]) == -1
		and int(st_san.executives["cfo"]) == 9001,
		"C-Suite Save 3: from_dict strips non-legendary and missing executive ids while keeping valid legend"
	)

	# 4. CTO Simulation Hooks (RD speed, RD quality, own factory & external foundry HW cost)
	var st_cto: GameState = TurnEngine.create_new_game(data, "heir", "CTO测企", 9952)
	st_cto.cash = 5000000
	st_cto.reputation = 40
	var cto_leg: Dictionary = leg_cto.duplicate(true)
	var cto_cross: Dictionary = leg_coo.duplicate(true)
	cto_cross["room"] = "sales"
	st_cto.staff = [cto_leg, cto_cross]
	var hw_proj: Dictionary = {"id": 1, "name": "汉卡测试", "category_id": 11, "kind": "hardware", "version": 1, "total_months": 8, "progress": 10.0, "budget_tier": 1, "rd_route": 1, "work_pace": 1, "lead_talent_id": 9001, "is_priority": true}
	st_cto.active_projects = [hw_proj]
	var step_no_cto: float = float(OperationsSim.estimate_project_monthly_step(st_cto, data, hw_proj)["step_pct"])
	var fc_no_cto: int = int(OperationsSim.project_launch_forecast(st_cto, data, 11, [4, 3, 3], 9001, 1, 1)["mid_score"])
	var hw_prod: Dictionary = {"id": 1, "name": "汉卡硬件", "category_id": 11, "kind": "hardware", "unit_cost": 1000, "sell_price": 2000, "stock": 10}
	var fnd_no_cto: int = int(FactorySim.foundry_unit_cost(st_cto, hw_prod, "haidian_coop")["unit_cost"])
	EstateSim.lease_landmark(st_cto, data, 2, "factory")
	var own_hw_no_cto: int = int(OperationsSim.restock_unit_cost(st_cto, hw_prod)["unit_cost"])

	TalentSim.appoint_executive(st_cto, 9002, "cto")
	var step_cross_cto: float = float(OperationsSim.estimate_project_monthly_step(st_cto, data, hw_proj)["step_pct"])
	var fnd_cross_cto: int = int(FactorySim.foundry_unit_cost(st_cto, hw_prod, "haidian_coop")["unit_cost"])

	TalentSim.appoint_executive(st_cto, 9001, "cto")
	var step_full_cto: float = float(OperationsSim.estimate_project_monthly_step(st_cto, data, hw_proj)["step_pct"])
	var fc_full_cto: int = int(OperationsSim.project_launch_forecast(st_cto, data, 11, [4, 3, 3], 9001, 1, 1)["mid_score"])
	var fnd_full_cto: int = int(FactorySim.foundry_unit_cost(st_cto, hw_prod, "haidian_coop")["unit_cost"])
	var own_hw_full_cto: int = int(OperationsSim.restock_unit_cost(st_cto, hw_prod)["unit_cost"])
	_assert(step_full_cto > step_cross_cto and step_cross_cto > step_no_cto, "C-Suite CTO Speed: full (%.2f) > cross (%.2f) > none (%.2f)" % [step_full_cto, step_cross_cto, step_no_cto])
	_assert(fc_full_cto > fc_no_cto, "C-Suite CTO Quality: launch forecast rises with CTO (%d -> %d)" % [fc_no_cto, fc_full_cto])
	_assert(fnd_full_cto < fnd_cross_cto and fnd_cross_cto < fnd_no_cto, "C-Suite CTO Foundry Cost: full (%d) < cross (%d) < none (%d)" % [fnd_full_cto, fnd_cross_cto, fnd_no_cto])
	_assert(own_hw_full_cto < own_hw_no_cto, "C-Suite CTO Own Factory Cost: drops with CTO (%d -> %d)" % [own_hw_no_cto, own_hw_full_cto])

	# 5. COO Simulation Hooks (auto_ops_cap, sales_mult, distributor bandwidth)
	var st_coo: GameState = TurnEngine.create_new_game(data, "heir", "COO测企", 9953)
	st_coo.cash = 5000000
	st_coo.reputation = 50
	st_coo.staff = [leg_coo.duplicate(true), leg_cto.duplicate(true)]
	var cap_no_coo: int = int(TalentSim.mgmt_bonus_summary(st_coo)["auto_ops_cap"])
	var rng_m1: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_m1.seed = 4242
	var mkt_no_coo: Dictionary = MarketSim.settle_monthly_market(st_coo, data, rng_m1, [])
	var sm_no_coo: float = float(mkt_no_coo["sales_mult"])

	TalentSim.appoint_executive(st_coo, 9001, "coo")
	var cap_cross_coo: int = int(TalentSim.mgmt_bonus_summary(st_coo)["auto_ops_cap"])
	TalentSim.appoint_executive(st_coo, 9002, "coo")
	var cap_full_coo: int = int(TalentSim.mgmt_bonus_summary(st_coo)["auto_ops_cap"])
	var rng_m2: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_m2.seed = 4242
	var mkt_full_coo: Dictionary = MarketSim.settle_monthly_market(st_coo, data, rng_m2, [])
	var sm_full_coo: float = float(mkt_full_coo["sales_mult"])
	_assert(cap_cross_coo == cap_no_coo + 2 and cap_full_coo == cap_no_coo + 3, "C-Suite COO AutoOps: base=%d cross=%d full=%d" % [cap_no_coo, cap_cross_coo, cap_full_coo])
	_assert(sm_full_coo >= sm_no_coo + 0.075, "C-Suite COO SalesMult: increases +0.08 (%.2f -> %.2f)" % [sm_no_coo, sm_full_coo])

	# Distributor bandwidth check under tight bandwidth cap
	var st_dbw: GameState = TurnEngine.create_new_game(data, "heir", "带宽测企", 9954)
	st_dbw.staff = [leg_coo.duplicate(true)]
	st_dbw.own_products = [{
		"id": 1, "name": "爆款软件", "category_id": 0, "kind": "software", "version": 1,
		"weighted_score": 95, "base_price": 600, "sell_price": 600, "unit_cost": 100, "stock": 5000,
		"awareness": 95.0, "protection_level": 1, "sales_channel": 0, "bug_risk": 0, "age_months": 1,
	}]
	st_dbw.distributors = [
		{"id": "d1", "name": "总代A", "kind_pref": "software", "base_units": 600, "total_sold": 0},
		{"id": "d2", "name": "总代B", "kind_pref": "software", "base_units": 600, "total_sold": 0},
	]
	var rng_d1: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_d1.seed = 777
	var d_res_none: Dictionary = MarketSim._settle_distributors_monthly(st_dbw, data, rng_d1, [], 1.0)
	st_dbw.own_products[0]["stock"] = 5000
	TalentSim.appoint_executive(st_dbw, 9002, "coo")
	var rng_d2: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_d2.seed = 777
	var d_res_coo: Dictionary = MarketSim._settle_distributors_monthly(st_dbw, data, rng_d2, [], 1.0)
	_assert(int(d_res_coo["units"]) > int(d_res_none["units"]), "C-Suite COO DistBW: distributor pulled units expand +20%% under cap (%d -> %d)" % [int(d_res_none["units"]), int(d_res_coo["units"])])

	# 6. CFO Simulation Hooks (mgmt cost_discount/credit_bonus, max_bank_credit, loan monthly rate)
	var st_cfo: GameState = TurnEngine.create_new_game(data, "heir", "CFO测企", 9955)
	st_cfo.cash = 1000000
	st_cfo.reputation = 50
	st_cfo.staff = [leg_cfo.duplicate(true), leg_cto.duplicate(true)]
	var mg_no_cfo: Dictionary = TalentSim.mgmt_bonus_summary(st_cfo)
	var cred_no_cfo: int = StockSim.max_bank_credit(st_cfo, data)
	var rate_no_cfo: float = StockSim.effective_bank_loan_monthly_rate(st_cfo)

	TalentSim.appoint_executive(st_cfo, 9001, "cfo")
	var mg_cross_cfo: Dictionary = TalentSim.mgmt_bonus_summary(st_cfo)
	var rate_cross_cfo: float = StockSim.effective_bank_loan_monthly_rate(st_cfo)

	TalentSim.appoint_executive(st_cfo, 9003, "cfo")
	var mg_full_cfo: Dictionary = TalentSim.mgmt_bonus_summary(st_cfo)
	var cred_full_cfo: int = StockSim.max_bank_credit(st_cfo, data)
	var rate_full_cfo: float = StockSim.effective_bank_loan_monthly_rate(st_cfo)
	_assert(is_equal_approx(float(mg_full_cfo["cost_discount"]), float(mg_no_cfo["cost_discount"]) + 0.06), "C-Suite CFO CostDisc: +6%% added cleanly (%.3f -> %.3f)" % [float(mg_no_cfo["cost_discount"]), float(mg_full_cfo["cost_discount"])])
	_assert(is_equal_approx(float(mg_cross_cfo["cost_discount"]), float(mg_no_cfo["cost_discount"]) + 0.04), "C-Suite CFO Cross CostDisc: +4%% added cleanly")
	_assert(cred_full_cfo > cred_no_cfo, "C-Suite CFO BankCredit: max_bank_credit rises (%d -> %d)" % [cred_no_cfo, cred_full_cfo])
	_assert(is_equal_approx(rate_cross_cfo, rate_no_cfo * 0.91) and is_equal_approx(rate_full_cfo, rate_no_cfo * 0.85), "C-Suite CFO LoanRate: cross=-9%% full=-15%% (%.5f / %.5f / %.5f)" % [rate_no_cfo, rate_cross_cfo, rate_full_cfo])

	# 7. Loyalty immunity & poach crisis threshold (<58 vs <72) & zero dangling IDs on fire/retire/spinoff
	var st_loy: GameState = TurnEngine.create_new_game(data, "speculator", "稳忠测企", 9956)
	st_loy.cash = 100000
	st_loy.turn_index = 10
	st_loy.year = 1986
	st_loy.month = 5
	var m_loy: Dictionary = {
		"id": 9101, "name": "方凌霄", "gender": "男", "age": 30, "role": "software", "room": "lab",
		"tech_skill": 92, "biz_skill": 75, "loyalty": 65, "affection": 40, "monthly_salary": 2000, "legendary": true,
	}
	st_loy.staff = [m_loy]
	# Non-exec at loyalty 65 (<72) triggers poach_crisis
	var rng_ev1: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_ev1.seed = 123
	NpcEventSim.step_monthly_growth_and_events(st_loy, rng_ev1, [])
	_assert(String(st_loy.pending_npc_event.get("kind", "")) == "poach_crisis", "C-Suite Poach 1: non-exec legend at loyalty 65 triggers poach_crisis")
	st_loy.pending_npc_event = {}
	# Appoint executive -> loyalty 65 (>=58) does NOT trigger poach_crisis, and immune to natural decay
	TalentSim.appoint_executive(st_loy, 9101, "cto")
	m_loy["loyalty"] = 65
	st_loy.quiet_visitors = true
	var rng_ev2: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_ev2.seed = 123
	NpcEventSim.step_monthly_growth_and_events(st_loy, rng_ev2, [])
	_assert(st_loy.pending_npc_event.is_empty(), "C-Suite Poach 2: active exec at loyalty 65 (>=58) avoids poach_crisis")
	m_loy["loyalty"] = 55
	var rng_ev3: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_ev3.seed = 123
	NpcEventSim.step_monthly_growth_and_events(st_loy, rng_ev3, [])
	_assert(String(st_loy.pending_npc_event.get("kind", "")) == "poach_crisis", "C-Suite Poach 3: active exec at loyalty 55 (<58) still triggers poach_crisis")
	st_loy.pending_npc_event = {}

	# Monthly natural loyalty decay immunity
	m_loy["loyalty"] = 65
	var rng_ld: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_ld.seed = 999
	TalentSim.settle_monthly_loyalty(st_loy, rng_ld, [])
	_assert(int(m_loy["loyalty"]) >= 65, "C-Suite Loyalty Immunity: executive does not suffer natural monthly decay (got %d)" % int(m_loy["loyalty"]))

	# Fire clears executive seat
	TalentSim.fire_talent(st_loy, 9101)
	_assert(int(st_loy.executives["cto"]) == -1, "C-Suite Cleanup 1: fire_talent clears executive seat")

	# Retirement clears executive seat
	var m_ret: Dictionary = {
		"id": 9102, "name": "秦怀先", "gender": "男", "age": 61, "role": "software", "room": "lab",
		"tech_skill": 95, "biz_skill": 70, "loyalty": 90, "affection": 50, "monthly_salary": 2000, "legendary": true,
	}
	st_loy.staff = [m_ret]
	TalentSim.appoint_executive(st_loy, 9102, "cto")
	st_loy.month = 1
	st_loy.turn_index = 12
	var rng_ret: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_ret.seed = 555
	TalentSim.settle_monthly_loyalty(st_loy, rng_ret, [])
	_assert(int(st_loy.executives["cto"]) == -1 and st_loy.staff.is_empty(), "C-Suite Cleanup 2: retirement clears executive seat with zero dangling id")

	# Spinoff departure clears executive seat
	var m_sp: Dictionary = {
		"id": 9103, "name": "严光华", "gender": "男", "age": 40, "role": "hardware", "room": "lab",
		"tech_skill": 96, "biz_skill": 72, "loyalty": 75, "affection": 50, "monthly_salary": 2000, "legendary": true,
	}
	st_loy.staff = [m_sp]
	TalentSim.appoint_executive(st_loy, 9103, "cto")
	st_loy.pending_npc_event = {
		"kind": "crisis_spinoff",
		"staff_id": 9103,
		"staff_name": "严光华",
		"choices": [{"action": "crisis_spinoff_bless", "cost": 0}],
	}
	var sp_res: Dictionary = NpcEventSim.apply_npc_choice(st_loy, 0)
	_assert(bool(sp_res.get("ok", false)) and int(st_loy.executives["cto"]) == -1, "C-Suite Cleanup 3: spinoff leave clears executive seat with zero dangling id")


func _test_executive_story_arcs(data: DataLoader) -> void:
	# Helper closures via inline fixtures for deterministic testing of all 3 executive 2-act arcs
	var make_exec_state: Callable = func(seed_v: int, yr: int = 1990) -> GameState:
		var st_e: GameState = TurnEngine.create_new_game(data, "heir", "高管剧情测企", seed_v)
		st_e.year = yr
		st_e.month = 1
		st_e.turn_index = (yr - 1984) * 12
		st_e.cash = 5000000
		st_e.reputation = 40
		st_e.staff = [
			{"id": 9201, "name": "谢伯川", "gender": "男", "age": 31, "role": "software", "room": "lab", "tech_skill": 90, "biz_skill": 65, "loyalty": 72, "affection": 45, "monthly_salary": 2000, "legendary": true},
			{"id": 9202, "name": "孙致和", "gender": "男", "age": 34, "role": "sales", "room": "sales", "tech_skill": 60, "biz_skill": 90, "loyalty": 72, "affection": 45, "monthly_salary": 2200, "legendary": true},
			{"id": 9203, "name": "顾明涛", "gender": "男", "age": 38, "role": "mgmt", "room": "mgmt", "tech_skill": 62, "biz_skill": 88, "loyalty": 72, "affection": 45, "monthly_salary": 2400, "legendary": true},
			{"id": 9204, "name": "研发助手", "gender": "男", "age": 26, "role": "software", "room": "lab", "tech_skill": 70, "biz_skill": 55, "loyalty": 75, "affection": 40, "monthly_salary": 800, "legendary": false},
		]
		return st_e

	var has_zero_cost_choice: Callable = func(ev: Dictionary) -> bool:
		for c_raw in (ev.get("choices", []) as Array):
			if int((c_raw as Dictionary).get("cost", -1)) == 0:
				return true
		return false

	# 1. CTO Branch A (overhaul -> tech-moat breakthrough), tenure pacing (>=3m), era-event gate, save round-trip, no re-trigger
	var st_cto_a: GameState = make_exec_state.call(9961, 1990)
	TalentSim.appoint_executive(st_cto_a, 9201, "cto")
	var base_turn: int = st_cto_a.turn_index
	var ev_buf: Array = []
	# Turn 0, 1, 2 after appointment must NOT fire Act 1
	_assert(not NpcEventSim.try_spawn_executive_arc(st_cto_a, ev_buf), "ExecArc CTO: tenure 0m records seen_turn without firing")
	_assert(int(st_cto_a.story_flags.get("exec_arc_seen_turn_cto", -1)) == base_turn, "ExecArc CTO: stores exec_arc_seen_turn_cto in story_flags")
	st_cto_a.turn_index = base_turn + 2
	_assert(not NpcEventSim.try_spawn_executive_arc(st_cto_a, ev_buf), "ExecArc CTO: tenure 2m (<3m) does not fire Act 1")
	# Era event open at tenure 3m blocks spawning
	st_cto_a.turn_index = base_turn + 3
	st_cto_a.pending_era_event = {"id": "dummy_era"}
	_assert(not NpcEventSim.try_spawn_executive_arc(st_cto_a, ev_buf), "ExecArc CTO: blocked while pending_era_event is open")
	st_cto_a.pending_era_event = {}
	# Now Act 1 fires cleanly
	var fired_cto1: bool = NpcEventSim.try_spawn_executive_arc(st_cto_a, ev_buf)
	var ev_cto1: Dictionary = st_cto_a.pending_npc_event
	_assert(
		fired_cto1
		and String(ev_cto1.get("kind", "")) == "exec_arc_cto_1"
		and String(ev_cto1.get("exec_role", "")) == "cto"
		and String(ev_cto1.get("exec_code", "")) == "CTO"
		and String(ev_cto1.get("exec_role_label", "")) == "首席技术官"
		and int(ev_cto1.get("arc_step", 0)) == 1
		and int(ev_cto1.get("staff_id", -1)) == 9201
		and not (ev_cto1.get("staff_member", {}) as Dictionary).is_empty()
		and bool(has_zero_cost_choice.call(ev_cto1)),
		"ExecArc CTO Act1: payload keys match EventDialogPanel contract and include zero-cost option"
	)
	var cto1_cost: int = int(((ev_cto1["choices"] as Array)[0] as Dictionary).get("cost", 0))
	var cash_pre_c1: int = st_cto_a.cash
	var chron_pre_c1: int = st_cto_a.chronicle.size()
	var res_c1: Dictionary = NpcEventSim.apply_npc_choice(st_cto_a, 0)
	_assert(
		bool(res_c1.get("ok", false))
		and st_cto_a.cash == cash_pre_c1 - cto1_cost
		and bool(st_cto_a.story_flags.get("exec_arc_cto_act1_done", false))
		and String(st_cto_a.story_flags.get("exec_arc_cto_branch", "")) == "overhaul"
		and st_cto_a.chronicle.size() == chron_pre_c1 + 1,
		"ExecArc CTO Act1 overhaul: deducts cost, records story_flags & chronicle"
	)
	var cto_delay: int = int(st_cto_a.story_flags.get("exec_arc_cto_act2_delay", 0))
	_assert(cto_delay >= 6 and cto_delay <= 10, "ExecArc CTO: Act 2 delay in 6..10 months (got %d)" % cto_delay)

	# Save round-trip between Act 1 and Act 2 preserves story_flags cleanly
	var st_cto_rt: GameState = GameState.from_dict(st_cto_a.to_dict())
	st_cto_rt.turn_index = int(st_cto_rt.story_flags["exec_arc_cto_act1_turn"]) + cto_delay - 1
	_assert(not NpcEventSim.try_spawn_executive_arc(st_cto_rt, ev_buf), "ExecArc CTO Act2: does not fire 1 month early")
	st_cto_rt.turn_index = int(st_cto_rt.story_flags["exec_arc_cto_act1_turn"]) + cto_delay
	var fired_cto2: bool = NpcEventSim.try_spawn_executive_arc(st_cto_rt, ev_buf)
	var ev_cto2: Dictionary = st_cto_rt.pending_npc_event
	_assert(
		fired_cto2
		and String(ev_cto2.get("kind", "")) == "exec_arc_cto_2"
		and int(ev_cto2.get("arc_step", 0)) == 2
		and bool(has_zero_cost_choice.call(ev_cto2)),
		"ExecArc CTO Act2 overhaul: spawns after save round-trip at exact delay with zero-cost choice"
	)
	var rd_pre_c2: float = st_cto_rt.rd_bonus
	var rep_pre_c2: float = st_cto_rt.rep_value()
	var chron_pre_c2: int = st_cto_rt.chronicle.size()
	var res_c2: Dictionary = NpcEventSim.apply_npc_choice(st_cto_rt, 0)
	_assert(
		bool(res_c2.get("ok", false))
		and st_cto_rt.rd_bonus > rd_pre_c2 + 0.015
		and st_cto_rt.rep_value() > rep_pre_c2
		and bool(st_cto_rt.story_flags.get("exec_arc_cto_act2_done", false))
		and st_cto_rt.chronicle.size() == chron_pre_c2 + 1,
		"ExecArc CTO Act2 moat: grants permanent rd_bonus, rep, chronicle & marks act2_done"
	)
	st_cto_rt.turn_index += 24
	_assert(not NpcEventSim.try_spawn_executive_arc(st_cto_rt, ev_buf), "ExecArc CTO: never re-triggers after Act 2 completion")

	# 2. CTO Branch B (rush -> technical debt fire-fighting with zero-cost recovery)
	var st_cto_b: GameState = make_exec_state.call(9962, 1990)
	st_cto_b.active_projects = [{"id": 1, "name": "自研内核", "progress": 20.0, "is_priority": true}]
	TalentSim.appoint_executive(st_cto_b, 9201, "cto")
	NpcEventSim.try_spawn_executive_arc(st_cto_b, ev_buf)
	st_cto_b.turn_index += 3
	NpcEventSim.try_spawn_executive_arc(st_cto_b, ev_buf)
	var cash_pre_cb1: int = st_cto_b.cash
	var res_cb1: Dictionary = NpcEventSim.apply_npc_choice(st_cto_b, 1)
	_assert(
		bool(res_cb1.get("ok", false))
		and st_cto_b.cash == cash_pre_cb1
		and is_equal_approx(float((st_cto_b.active_projects[0] as Dictionary)["progress"]), 34.0)
		and String(st_cto_b.story_flags.get("exec_arc_cto_branch", "")) == "rush",
		"ExecArc CTO Act1 rush: zero-cost option accelerates active project +14%"
	)
	st_cto_b.turn_index = int(st_cto_b.story_flags["exec_arc_cto_act1_turn"]) + int(st_cto_b.story_flags["exec_arc_cto_act2_delay"])
	_assert(NpcEventSim.try_spawn_executive_arc(st_cto_b, ev_buf), "ExecArc CTO Act2 rush: spawns tech-debt fire-fighting event")
	var ev_cb2: Dictionary = st_cto_b.pending_npc_event
	_assert(
		String(((ev_cb2["choices"] as Array)[1] as Dictionary).get("action", "")) == "exec_arc_cto_2_debt_patch"
		and bool(has_zero_cost_choice.call(ev_cb2)),
		"ExecArc CTO Act2 rush: offers realistic zero-cost debt recovery option"
	)
	var cash_pre_cb2: int = st_cto_b.cash
	var res_cb2: Dictionary = NpcEventSim.apply_npc_choice(st_cto_b, 1)
	_assert(bool(res_cb2.get("ok", false)) and st_cto_b.cash == cash_pre_cb2 and bool(st_cto_b.story_flags.get("exec_arc_cto_act2_done", false)), "ExecArc CTO Act2 debt_patch: resolves cleanly at zero cash cost")

	# 3. COO Arc — Branch A (blitz -> channel surge) & Branch B (steady -> lean inventory consolidation)
	var st_coo_a: GameState = make_exec_state.call(9963, 1994)
	TalentSim.appoint_executive(st_coo_a, 9202, "coo")
	NpcEventSim.try_spawn_executive_arc(st_coo_a, ev_buf)
	st_coo_a.turn_index += 3
	_assert(NpcEventSim.try_spawn_executive_arc(st_coo_a, ev_buf), "ExecArc COO Act1: fires after 3m tenure")
	var ev_coo1: Dictionary = st_coo_a.pending_npc_event
	_assert(
		String(ev_coo1.get("kind", "")) == "exec_arc_coo_1"
		and String(ev_coo1.get("exec_code", "")) == "COO"
		and String(ev_coo1.get("exec_role_label", "")) == "首席运营官"
		and bool(has_zero_cost_choice.call(ev_coo1)),
		"ExecArc COO Act1: metadata & zero-cost guard verified"
	)
	var res_coo1: Dictionary = NpcEventSim.apply_npc_choice(st_coo_a, 0)
	_assert(bool(res_coo1.get("ok", false)) and st_coo_a.temp_sales_boost >= 0.10 and String(st_coo_a.story_flags.get("exec_arc_coo_branch", "")) == "blitz", "ExecArc COO Act1 blitz: grants temp sales boost")
	st_coo_a.turn_index = int(st_coo_a.story_flags["exec_arc_coo_act1_turn"]) + int(st_coo_a.story_flags["exec_arc_coo_act2_delay"])
	_assert(NpcEventSim.try_spawn_executive_arc(st_coo_a, ev_buf) and String(st_coo_a.pending_npc_event.get("kind", "")) == "exec_arc_coo_2", "ExecArc COO Act2 blitz: fires channel surge event")
	var cash_pre_coo2: int = st_coo_a.cash
	var res_coo2: Dictionary = NpcEventSim.apply_npc_choice(st_coo_a, 1) # dividend choice
	_assert(bool(res_coo2.get("ok", false)) and st_coo_a.cash > cash_pre_coo2 and bool(st_coo_a.story_flags.get("exec_arc_coo_act2_done", false)), "ExecArc COO Act2 dividend: pays cash dividend & completes arc")

	var st_coo_b: GameState = make_exec_state.call(9964, 1994)
	TalentSim.appoint_executive(st_coo_b, 9202, "coo")
	NpcEventSim.try_spawn_executive_arc(st_coo_b, ev_buf)
	st_coo_b.turn_index += 3
	NpcEventSim.try_spawn_executive_arc(st_coo_b, ev_buf)
	NpcEventSim.apply_npc_choice(st_coo_b, 1) # steady
	st_coo_b.turn_index = int(st_coo_b.story_flags["exec_arc_coo_act1_turn"]) + int(st_coo_b.story_flags["exec_arc_coo_act2_delay"])
	_assert(NpcEventSim.try_spawn_executive_arc(st_coo_b, ev_buf), "ExecArc COO Act2 steady: fires inventory consolidation")
	var cash_pre_coob2: int = st_coo_b.cash
	var res_coob2: Dictionary = NpcEventSim.apply_npc_choice(st_coo_b, 1) # lean salvage
	_assert(bool(res_coob2.get("ok", false)) and st_coo_b.cash > cash_pre_coob2 and bool(st_coo_b.story_flags.get("exec_arc_coo_act2_done", false)), "ExecArc COO Act2 lean consolidation: recovers salvage cash cleanly")

	# 4. CFO Arc — Branch A (warchest -> capital harvest) & Branch B (audit -> compliance victory)
	var st_cfo_a: GameState = make_exec_state.call(9965, 2002)
	TalentSim.appoint_executive(st_cfo_a, 9203, "cfo")
	NpcEventSim.try_spawn_executive_arc(st_cfo_a, ev_buf)
	st_cfo_a.turn_index += 3
	_assert(NpcEventSim.try_spawn_executive_arc(st_cfo_a, ev_buf), "ExecArc CFO Act1: fires after 3m tenure")
	var ev_cfo1: Dictionary = st_cfo_a.pending_npc_event
	_assert(
		String(ev_cfo1.get("kind", "")) == "exec_arc_cfo_1"
		and String(ev_cfo1.get("exec_code", "")) == "CFO"
		and String(ev_cfo1.get("exec_role_label", "")) == "首席财务官"
		and bool(has_zero_cost_choice.call(ev_cfo1)),
		"ExecArc CFO Act1: metadata & zero-cost guard verified"
	)
	var cfo1_cost_2002: int = int(((ev_cfo1["choices"] as Array)[0] as Dictionary).get("cost", 0))
	NpcEventSim.apply_npc_choice(st_cfo_a, 0) # warchest
	st_cfo_a.turn_index = int(st_cfo_a.story_flags["exec_arc_cfo_act1_turn"]) + int(st_cfo_a.story_flags["exec_arc_cfo_act2_delay"])
	_assert(NpcEventSim.try_spawn_executive_arc(st_cfo_a, ev_buf) and String(st_cfo_a.pending_npc_event.get("kind", "")) == "exec_arc_cfo_2", "ExecArc CFO Act2 warchest: fires capital harvest")
	var cash_pre_cfo2: int = st_cfo_a.cash
	var res_cfo2: Dictionary = NpcEventSim.apply_npc_choice(st_cfo_a, 0)
	_assert(bool(res_cfo2.get("ok", false)) and st_cfo_a.cash > cash_pre_cfo2 and bool(st_cfo_a.story_flags.get("exec_arc_cfo_act2_done", false)), "ExecArc CFO Act2 harvest: delivers capital dividend")

	var st_cfo_b: GameState = make_exec_state.call(9966, 2018)
	TalentSim.appoint_executive(st_cfo_b, 9203, "cfo")
	NpcEventSim.try_spawn_executive_arc(st_cfo_b, ev_buf)
	st_cfo_b.turn_index += 3
	NpcEventSim.try_spawn_executive_arc(st_cfo_b, ev_buf)
	var cfo1_cost_2018: int = int(((st_cfo_b.pending_npc_event["choices"] as Array)[0] as Dictionary).get("cost", 0))
	_assert(cfo1_cost_2018 > cfo1_cost_2002, "ExecArc Era Scaling: 2018 CFO cost (%d) > 2002 cost (%d)" % [cfo1_cost_2018, cfo1_cost_2002])
	NpcEventSim.apply_npc_choice(st_cfo_b, 1) # audit
	st_cfo_b.turn_index = int(st_cfo_b.story_flags["exec_arc_cfo_act1_turn"]) + int(st_cfo_b.story_flags["exec_arc_cfo_act2_delay"])
	_assert(NpcEventSim.try_spawn_executive_arc(st_cfo_b, ev_buf), "ExecArc CFO Act2 audit: fires compliance victory")
	var cfo_loy_pre: int = int((st_cfo_b.staff[2] as Dictionary)["loyalty"])
	var other_loy_pre: int = int((st_cfo_b.staff[3] as Dictionary)["loyalty"])
	var res_cfob2: Dictionary = NpcEventSim.apply_npc_choice(st_cfo_b, 1) # prestige
	_assert(
		bool(res_cfob2.get("ok", false))
		and int((st_cfo_b.staff[2] as Dictionary)["loyalty"]) == mini(100, cfo_loy_pre + 10)
		and int((st_cfo_b.staff[3] as Dictionary)["loyalty"]) == mini(100, other_loy_pre + 6)
		and bool(st_cfo_b.story_flags.get("exec_arc_cfo_act2_done", false)),
		"ExecArc CFO Act2 audit prestige: boosts CFO loyalty +10 and other staff +6 without double-add"
	)

	# 5. Dismissed-executive guard: Act 2 safely skipped if executive dismissed/fired, AND open modal closes without cost
	var st_dis: GameState = make_exec_state.call(9967, 1992)
	TalentSim.appoint_executive(st_dis, 9201, "cto")
	NpcEventSim.try_spawn_executive_arc(st_dis, ev_buf)
	st_dis.turn_index += 3
	NpcEventSim.try_spawn_executive_arc(st_dis, ev_buf)
	# Dismiss CTO while Act 1 modal is STILL open -> resolving closes safely with 0 cash deducted
	TalentSim.dismiss_executive(st_dis, "cto")
	var cash_pre_dis1: int = st_dis.cash
	var res_dis1: Dictionary = NpcEventSim.apply_npc_choice(st_dis, 0)
	_assert(
		bool(res_dis1.get("ok", false))
		and st_dis.cash == cash_pre_dis1
		and st_dis.pending_npc_event.is_empty()
		and not bool(st_dis.story_flags.get("exec_arc_cto_act1_done", false)),
		"ExecArc Guard 1: dismissing executive while Act 1 open closes modal with zero cash deducted"
	)
	# Now re-appoint, finish Act 1, then dismiss BEFORE Act 2 -> Act 2 safely skipped without error
	TalentSim.appoint_executive(st_dis, 9201, "cto")
	st_dis.turn_index += 2
	NpcEventSim.try_spawn_executive_arc(st_dis, ev_buf)
	st_dis.turn_index += 3
	_assert(NpcEventSim.try_spawn_executive_arc(st_dis, ev_buf), "ExecArc Guard 2a: re-appointed executive triggers Act 1 after 3m")
	NpcEventSim.apply_npc_choice(st_dis, 0)
	TalentSim.dismiss_executive(st_dis, "cto")
	st_dis.turn_index = int(st_dis.story_flags["exec_arc_cto_act1_turn"]) + 10
	_assert(
		not NpcEventSim.try_spawn_executive_arc(st_dis, ev_buf) and st_dis.pending_npc_event.is_empty(),
		"ExecArc Guard 2b: dismissed executive safely skips Act 2 with zero error"
	)

	# 6. Old save lacking story_flags & executives runs try_spawn_executive_arc safely
	var st_legacy: GameState = GameState.from_dict({"save_version": GameState.SAVE_VERSION, "year": 1995, "month": 6, "company_name": "老档科技", "cash": 500000})
	_assert(st_legacy != null and not NpcEventSim.try_spawn_executive_arc(st_legacy, ev_buf), "ExecArc Legacy Save: old save without story_flags/executives skips cleanly")

	# 7. Integration via step_monthly_growth_and_events (triggers off regular cadence after 3m tenure)
	var st_step: GameState = make_exec_state.call(9968, 1998)
	TalentSim.appoint_executive(st_step, 9202, "coo")
	var rng_step: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_step.seed = 42
	st_step.turn_index = 171 # 171 % 6 == 3 (off regular cadence)
	NpcEventSim.step_monthly_growth_and_events(st_step, rng_step, ev_buf)
	_assert(st_step.pending_npc_event.is_empty(), "ExecArc Monthly Step: tenure 0m records seen_turn without firing")
	st_step.turn_index = 174 # +3m, still off regular cadence (174 % 6 == 0)
	NpcEventSim.step_monthly_growth_and_events(st_step, rng_step, ev_buf)
	_assert(String(st_step.pending_npc_event.get("kind", "")) == "exec_arc_coo_1", "ExecArc Monthly Step: step_monthly_growth_and_events fires COO Act 1 at +3m")
