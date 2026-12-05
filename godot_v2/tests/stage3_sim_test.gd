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
	_test_strategic_ma(data)
	_test_npc_immersion_and_newspaper_quotes(data)
	_test_optimized_vs_naive_balance(data)

	print("STAGE3_SIM_RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _test_gamestate_backward_compat(data: DataLoader) -> void:
	# Old v2 dict lacking Stage 3 fields must load cleanly with safe defaults
	var old_v2: Dictionary = {
		"save_version": 2,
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
	# Starter HQ (id=1) is mixed zone
	var d0: Dictionary = EstateSim.district_bonus_summary(st, data)
	_assert(is_equal_approx(float(d0["mall_traffic_mult"]), 1.0), "District 1984: 0 malls -> traffic mult 1.0")
	_assert(is_equal_approx(float(d0["office_tender_bonus"]), 0.18), "District 1984: starter mixed HQ gives +18% tender rate")
	_assert(is_equal_approx(float(d0["office_credit_bonus"]), 0.0), "District 1984: mixed hotspot inactive before 2001")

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
	_assert(TalentSim.effective_poach_min_rep(st) == 20, "Office Tier 1: poach min rep = 20")

	st.office_tier = 2
	var tb2: Dictionary = EstateSim.office_tier_bonuses(st)
	_assert(int(tb2["loyalty_shield"]) == 1 and int(tb2["extra_seats"]) == 2 and TalentSim.effective_poach_min_rep(st) == 16, "Office Tier 2: loyalty_shield=1, extra_seats=2, poach rep=16")
	_assert(EstateSim.total_staff_capacity(st) == seats_t1 + 2, "Office Tier 2: total_staff_capacity reflects +2 seats")

	st.office_tier = 3
	var tb3: Dictionary = EstateSim.office_tier_bonuses(st)
	_assert(int(tb3["loyalty_shield"]) == 2 and is_equal_approx(float(tb3["tender_price_bonus"]), 0.04) and TalentSim.effective_poach_min_rep(st) == 12, "Office Tier 3: loyalty_shield=2, tender +4%, poach rep=12")

	# Upgrade all 3 department facilities Lv.0 -> Lv.3, verify costs & bonuses
	st.cash = 1000000
	var store_cap_0: int = EstateSim.total_store_capacity(st)
	var rd_b_0: float = EstateSim.total_rd_bonus(st)
	for dept in ["lab", "sales", "mgmt"]:
		for lvl in [1, 2, 3]:
			var expected_c: int = EstateSim.facility_upgrade_cost(st, dept, lvl)
			var cash_pre: int = st.cash
			var ur: Dictionary = EstateSim.upgrade_office_facility(st, dept)
			_assert(bool(ur["ok"]) and int(st.office_facilities[dept]) == lvl and (cash_pre - st.cash) == expected_c, "Facility %s Lv.%d upgrade succeeds and deducts exact cost" % [dept, lvl])
		var over: Dictionary = EstateSim.upgrade_office_facility(st, dept)
		_assert(not bool(over["ok"]), "Facility %s blocks upgrade past Lv.3" % dept)

	var fb: Dictionary = EstateSim.facility_bonuses(st)
	_assert(is_equal_approx(float(fb["rd_speed_bonus"]), 0.18) and int(fb["rd_quality_bonus"]) == 6, "Facility lab Lv.3: +18% rd speed, +6 quality")
	_assert(is_equal_approx(float(fb["sales_demand_bonus"]), 0.15) and int(fb["extra_store_capacity"]) == 45, "Facility sales Lv.3: +15% demand, +45 store cap")
	_assert(is_equal_approx(float(fb["fixed_cost_discount"]), 0.12) and int(fb["affection_bonus"]) == 6, "Facility mgmt Lv.3: -12% fixed cost, +6 affection")
	_assert(EstateSim.total_store_capacity(st) == store_cap_0 + 45, "Facility sales Lv.3 adds +45 to total_store_capacity")
	_assert(is_equal_approx(EstateSim.total_rd_bonus(st), rd_b_0 + 0.18), "Facility lab Lv.3 adds +0.18 to total_rd_bonus")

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
	_assert(sold_trio == sold_solo and sold_solo >= 10, "Market 3.3 Anti-Dilution: adding 2 more SKUs does NOT dilute SKU #1 (%d vs %d)" % [sold_trio, sold_solo])

	# 2. Soft store_cap ceiling & overflow pct
	var st_ov: GameState = TurnEngine.create_new_game(data, "heir", "客流溢出测试", 3006)
	st_ov.cash = 600000
	st_ov.owned_sites[0]["store_capacity"] = 65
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


func _test_talent_mgmt_managers_traits(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "heir", "人才协同测试", 3007)
	st.cash = 1000000
	st.year = 1995
	st.reputation = 50
	var credit_base: int = StockSim.max_bank_credit(st, data)

	# Hire 万润涛 (id=4, mgmt legend, biz=78) into mgmt room
	var h_mgmt: Dictionary = TalentSim.hire_talent(st, data, 4, "mgmt")
	_assert(bool(h_mgmt["ok"]), "Talent 3.4: hire mgmt legend 万润涛")
	var mg_b: Dictionary = TalentSim.mgmt_bonus_summary(st)
	_assert(float(mg_b["cost_discount"]) > 0.05 and float(mg_b["cost_discount"]) <= 0.15, "Talent 3.4: mgmt cost_discount active with 1.5x elder mult (got %.3f)" % float(mg_b["cost_discount"]))
	_assert(is_equal_approx(float(mg_b["loyalty_shield_mult"]), 0.5), "Talent 3.4: mgmt avg_biz>=70 activates 0.5x loyalty_shield_mult")
	_assert(float(mg_b["credit_bonus"]) > 0.04 and float(mg_b["tender_bonus"]) > 0.04, "Talent 3.4: mgmt activates credit_bonus & tender_bonus")
	_assert(StockSim.max_bank_credit(st, data) > credit_base, "Talent 3.4: StockSim.max_bank_credit increases with mgmt staff (%d -> %d)" % [credit_base, StockSim.max_bank_credit(st, data)])

	# Legend trait hooks check
	var tb_qiu: Dictionary = TalentSim.legend_trait_bonus({"name": "裘伯钧", "legendary": true, "role": "software"}, "software")
	var tb_ni: Dictionary = TalentSim.legend_trait_bonus({"name": "倪光华", "legendary": true, "role": "hardware"}, "hardware")
	var tb_liu: Dictionary = TalentSim.legend_trait_bonus({"name": "柳志远", "legendary": true, "role": "hardware"}, "sales")
	var tb_wan: Dictionary = TalentSim.legend_trait_bonus({"name": "万润涛", "legendary": true, "role": "management"}, "mgmt")
	_assert(int(tb_qiu["rd_quality"]) == 5, "Legend Trait: 裘伯钧 software lead +5 quality")
	_assert(int(tb_ni["rd_quality"]) == 6 and is_equal_approx(float(tb_ni["hw_cost_discount"]), 0.05), "Legend Trait: 倪光华 hardware lead +6 quality & -5% hw cost")
	_assert(is_equal_approx(float(tb_liu["sales_mult_bonus"]), 0.10), "Legend Trait: 柳志远 channel +10%")
	_assert(is_equal_approx(float(tb_wan["mgmt_cost_mult"]), 1.5), "Legend Trait: 万润涛 mgmt 1.5x cost reduction")

	# Store manager assignment & biz_skill sales impact & auto-cleanup
	var h_sales: Dictionary = TalentSim.hire_talent(st, data, 12, "sales") # 孙水车 biz=92, sales legend +10%
	_assert(bool(h_sales["ok"]), "Talent 3.4: hire sales legend 孙水车")
	var best_mgr: Dictionary = TalentSim.best_store_manager(st)
	_assert(int(best_mgr.get("id", -1)) == 12, "Talent 3.4: best_store_manager recommends 孙水车")
	var asg_bad: Dictionary = EstateSim.assign_site_manager(st, 1, 4) # 万润涛 is in mgmt, not sales
	_assert(not bool(asg_bad["ok"]), "Store Manager: rejects non-sales staff")
	var asg_ok: Dictionary = EstateSim.assign_site_manager(st, 1, 12)
	_assert(bool(asg_ok["ok"]) and int(EstateSim.get_site_manager(st, st.owned_sites[0]).get("id", -1)) == 12, "Store Manager: assigns 孙水车 to HQ cleanly")

	# Compare sales with high-biz manager (孙水车) vs low-biz sales staff (biz=45, unassigned)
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


func _test_operations_lead_antidilution_and_v2v3_wave(data: DataLoader) -> void:
	# 1. Anti-dilution proof: solo star lead (裘伯钧 tech=97) vs star lead + 2 junior engineers (tech=48)
	var st_solo: GameState = TurnEngine.create_new_game(data, "heir", "主程防稀释_单人", 3008)
	st_solo.cash = 500000
	st_solo.year = 1990
	st_solo.reputation = 50
	TalentSim.hire_talent(st_solo, data, 28, "lab") # 裘伯钧 tech=97, software
	var st_team: GameState = GameState.from_dict(st_solo.to_dict())
	st_team.staff.append({"id": 9001, "name": "初级新人A", "role": "software", "room": "lab", "tech_skill": 48, "biz_skill": 50, "loyalty": 90, "monthly_salary": 300, "legendary": false})
	st_team.staff.append({"id": 9002, "name": "初级新人B", "role": "software", "room": "lab", "tech_skill": 48, "biz_skill": 50, "loyalty": 90, "monthly_salary": 300, "legendary": false})

	var pr_s: Dictionary = OperationsSim.start_project(st_solo, data, 0, "独狼文字", [4, 3, 3])
	var pr_t: Dictionary = OperationsSim.start_project(st_team, data, 0, "带队文字", [4, 3, 3])
	_assert(bool(pr_s["ok"]) and int((pr_s["project"] as Dictionary)["lead_talent_id"]) == 28, "Operations 3.4: auto-selects best_rd_lead 裘伯钧")
	_assert(bool(pr_t["ok"]) and int((pr_t["project"] as Dictionary)["lead_talent_id"]) == 28, "Operations 3.4: team auto-selects 裘伯钧 over juniors")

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
	TalentSim.hire_talent(st_v, data, 28, "lab")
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
	_assert(int(pv2["quality_floor"]) == int(round(88.0 * 0.75 + 4.0)), "Operations 3.5: V2 quality floor = prev_best_q*0.75 + 4 (got %d)" % int(pv2["quality_floor"]))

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
	st.cash = 8000000
	_assert(RivalrySim.can_acquire_rivals(st), "M&A 3.6: unlocked in 1993")

	# Target rival id=2 (五通科技公司 — has legends 万润涛 & 段永基)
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
	_assert(NpcEventSim.staff_archetype({"name": "裘伯钧", "tech_skill": 97, "biz_skill": 91}) == "tech_purist", "NPC 3.7: 裘伯钧 -> tech_purist")
	_assert(NpcEventSim.staff_archetype({"name": "雷君", "tech_skill": 93, "biz_skill": 89, "loyalty": 62, "legendary": true}) == "ambitious_star", "NPC 3.7: 雷君 -> ambitious_star")
	_assert(NpcEventSim.staff_archetype({"name": "万润涛", "tech_skill": 91, "biz_skill": 78, "loyalty": 99}) == "loyal_veteran", "NPC 3.7: 万润涛 -> loyal_veteran")
	_assert(NpcEventSim.staff_archetype({"name": "段永基", "tech_skill": 92, "biz_skill": 75, "loyalty": 90}) == "profit_driven", "NPC 3.7: 段永基 -> profit_driven")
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

	# Staff situational dialogues + legend dialogue + office bubbles
	var m_qiu: Dictionary = {"id": 28, "name": "裘伯钧", "room": "lab", "loyalty": 90, "affection": 50, "tech_skill": 97, "biz_skill": 91}
	var line_leg: String = NpcEventSim.staff_dialogue_line(st, m_qiu)
	_assert(line_leg.find("代码") != -1, "NPC 3.7: 裘伯钧 custom legend line")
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
		{"type": "research_completed", "title": "自研新品发布！", "lead_name": "裘伯钧", "text": "【超级文字 1.0】正式上市！"}
	])
	_assert(String(ed_lead["lead_story"]).find("裘伯钧") != -1, "Newspaper 3.7: quotes real project lead name in lead story")
	var ed_rv: Dictionary = RivalAiSim.generate_monthly_newspaper(st, data, {"revenue": 20000, "units": 20}, [
		{"type": "rival_launch", "title": "劲敌新品发布", "rival_name": "博雅照排公司", "product_name": "博雅排版 2.0", "category_name": "桌面出版", "text": "博雅照排公司推出新品。"}
	])
	_assert(String(ed_rv["lead_story"]).find("王教授") != -1, "Newspaper 3.7: quotes real rival CEO name in lead story")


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
	st_opt.staff.append({"id": 8001, "name": "裘伯钧", "role": "software", "room": "lab", "tech_skill": 97, "biz_skill": 85, "loyalty": 92, "affection": 60, "monthly_salary": 900, "legendary": true})
	st_opt.staff.append({"id": 8002, "name": "孙水车", "role": "sales", "room": "sales", "tech_skill": 75, "biz_skill": 92, "loyalty": 90, "affection": 60, "monthly_salary": 700, "legendary": true})
	st_opt.staff.append({"id": 8003, "name": "万润涛", "role": "management", "room": "mgmt", "tech_skill": 85, "biz_skill": 82, "loyalty": 96, "affection": 60, "monthly_salary": 760, "legendary": true})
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
