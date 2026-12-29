extends SceneTree

# v4.0.0 ("聚链成局 · 智造远航") Black-Box Acceptance & Regression Suite
# Written against SPEC.md §5.2 and docs/design/v3.8-*.md:
# 1. Quarterly Strategic Mandate (parity, unlock gates, quarter-lock/rollover, G&A, R&D speed, float acc, payroll, export cap, inst_trust cap 80 & recovery, quarter-end tracking)
# 2. Product Service Pack (SP cost, one-time v38_free_sp_voucher, score cap 99, bug_risk cut, 6m cooldown, sp_life_bonus <= 12 in product_max_life + MarketSim, SaaS churn, legacy sp_patched migration, release_maintenance_patch delegation, sv_joint_signed)
# 3. Cross-Border Global ODM Contracts (1996+ & factory & export gate, node filtering on overseas_companies, max 2 concurrent, Month-T reservation BEFORE factory_used_this_month reset, shortage ledger other_cash_net==0, completion & chronicle)
# 4. 7 Historical Events (1991-04..2023-10), 6 set_flag effects, 3 new achievements (23 -> 26, 4-stage progress, zero !/banned trademarks)
# 5. Save/Load Round-Trip & v3.7.0 Backward Compatibility
# 6. Art (7 v38 SVG icons, 2 v38 banners, ThemeFactory tokens, GameFeelConfig, 3D factory_yield_level >= 2 signature), Responsive Desktop & Mobile UI Layout (ReportPanel, ExecBriefPanel, FinancePanel, ResearchPanel), and perf-baseline.json 4.0.0 check

const SAFE_INSETS := Vector4(44, 32, 18, 28)
const BANNED_TRADEMARKS := [
	"金山文稿", "WordStar", "CCDOS", "昇腾", "方正园", "方正激光",
	"海龙大厦", "鼎好电子", "科贸电子城", "太平洋数码", "英特微电子",
	"奔腾", "DirectX", "超微半导体", "速龙", "贺士", "海思特",
	"剑侠情缘", "西山文稿", "爱国者", "龙芯", "千问", "海淀智谱",
	"飞天企业云", "声霸", "纳斯达克", "中科院", "微电脑世界", "大众软件",
	"段永基", "王志东", "沈南鹏", "裘伯钧", "雷君", "柳志远",
	"倪光华", "万润涛", "任正衡", "GoldenGate", "Asahi", "Formosa",
	"Redwood", "Raj Patel",
]

var _passed: int = 0
var _failed: int = 0
var _data: DataLoader = null


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("ASSERT FAILED: " + msg)
		print("  [FAIL] " + msg)


func _init() -> void:
	_run.call_deferred()


func _settle(frames: int = 8) -> void:
	for _i in range(frames):
		await process_frame


func _run() -> void:
	print("=== ZGC V2 v4.0.0 Black-Box Acceptance Suite ===")
	_data = DataLoader.load_all("res://data")
	_assert(_data.is_valid(), "DataLoader valid for v4.0.0")

	_test_strategic_mandate()
	_test_service_pack_and_sv_joint()
	_test_global_odm_contracts()
	_test_events_flags_and_achievements()
	_test_save_roundtrip_and_compat()
	_test_audit_regressions()
	_test_settlement_sources()
	_test_competition_curve()
	_test_business_valuation()
	_test_consolidated_finance()
	_test_expansion_limits()
	_test_factory_network()
	_test_mature_market()
	_test_expansion_finance()
	await _test_art_3d_and_responsive_ui()

	print("V38_ITERATION_RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _test_expansion_finance() -> void:
	var st := _new_game_at("heir", "长期经营", 39501, 2026, 12)
	st.staff.clear()
	st.owned_sites.clear()
	for i in 5:
		st.owned_sites.append({"mode": "owned", "bought_turn": st.turn_index - 60, "store_capacity": 100})
	_assert(is_equal_approx(TurnEngine.group_admin_rate(st), 0.40), "No change to standard property costs")
	st.npc_difficulty = "hardcore"
	_assert(is_equal_approx(TurnEngine.group_admin_rate(st), 0.376), "Five established local sites share at most 2.4 points in expensive credit markets")
	st.owned_sites[4].bought_turn += 1
	_assert(is_equal_approx(TurnEngine.group_admin_rate(st), 0.388), "A property held 59 months has no working capital benefit")
	st.owned_sites[3].city = "sv"
	st.owned_sites[2].store_capacity = 0
	st.owned_sites[1].erase("bought_turn")
	# 硅谷自有产权不占国内网点名额：海外分部既不替代中关村主址，也不抬高国内集团分摊。
	# 该处退出分摊基数后只剩 3 处国内自有，费率回落到 0.29（与「国内空置不计入」同口径）。
	_assert(TurnEngine.established_sites(st) == 1 and is_equal_approx(TurnEngine.group_admin_rate(st), 0.29), "Overseas, idle and undated properties grant no network credit")
	st.owned_sites.clear()
	st.rivals.clear()
	st.reset_month_ledger()
	for i in 12:
		st.rivals.append({"id": i, "subsidiary": {"basis": 1000000, "strength": 1.0, "value": 1000000}})
		st.acquired_rival_ids[str(i)] = true
	var start_cash := st.cash
	RivalrySim._settle_subsidiaries(st)
	var marked := RivalrySim.subsidiary_value(st)
	_assert(marked < 12000000 and marked > 11800000, "Overloaded businesses converge gradually to a lower valuation")
	_assert(st.cash > start_cash and st.cash - start_cash == st.month_ledger.ma_operating_income - st.month_ledger.ma_operating_cost, "Risk adjustment does not charge a second operating cost")
	var end_cash := st.cash
	RivalrySim._settle_subsidiaries(st)
	_assert(RivalrySim.subsidiary_value(st) == marked and st.cash == end_cash, "Duplicate settlement cannot apply another discount or cash flow")
	st.acquired_rival_ids = {"0": true, "1": true}
	st.turn_index += 1
	RivalrySim._settle_subsidiaries(st)
	_assert(RivalrySim.subsidiary_value(st) * 6 > marked, "Positive performance restores value when the group is within capacity")


func _test_mature_market() -> void:
	var st := _new_game_at("heir", "联网售后", 39401, 2026, 12)
	st.owned_sites.clear()
	st.staff.clear()
	st.cash = 300000000
	st.tax_year_profit = 9000000
	st.reset_month_ledger()
	for i in 12:
		st.history.append({"sales_revenue": 30000000, "service_cost": 0})
	_assert(TurnEngine._renew_service_network(st, 1000000, 1000000) == 0, "Large turnover alone cannot justify remote service investment")
	for row in st.history:
		row.service_cost = 10000000
	var before := st.net_worth(_data)
	var invested := TurnEngine._renew_service_network(st, 1000000, 1000000)
	_assert(invested == 650000 + 23605000 and invested == st.service_equipment, "Retained funds exclude the ordinary budget, sales reserve and accrued tax")
	_assert(st.net_worth(_data) == before and st.month_ledger.investing_out == invested, "Reinvestment booked once, with no instant gain")
	st.debt = 250000000
	_assert(TurnEngine._renew_service_network(st, 1000000, 1000000) <= 650000, "Borrowed funds are unavailable for additional investment")
	st.debt = 0
	_assert(TurnEngine._renew_service_network(st, 1000000, 0) == 0, "No extra investment in break-even months")
	st.cash = 300000000
	st.service_equipment = 100000000
	for row in st.history:
		row.service_cost = 5000000
	_assert(TurnEngine._renew_service_network(st, 1000000, 5000000) == 0, "Trailing service volume caps investment even when sales are high")
	_assert(TurnEngine.service_network_savings(st, 0) == 0 and TurnEngine.service_network_savings(st, 1000000) == 130000, "No cash rebate on idle equipment and no savings beyond actual outsourcing")
	var single := TurnEngine.service_network_savings(st, 30000000)
	st.owned_sites.append({"mode":"owned", "factory_capacity":600})
	var workshop := TurnEngine.service_network_savings(st, 30000000)
	st.owned_sites.append({"mode":"owned", "factory_capacity":850})
	_assert(workshop > single and TurnEngine.service_network_savings(st, 30000000) == workshop, "Extra factories share the original intake channel until a customer-facing site opens")
	st.owned_sites.append({"mode":"owned", "store_capacity":150})
	_assert(TurnEngine.service_network_savings(st, 30000000) > workshop, "Customer-facing sites enable additional repair throughput")
	st.owned_sites.clear()
	_assert(TurnEngine.service_network_savings(st, 30000000, 10) < single, "Overloaded brands still coordinate service across leased locations")
	st.owned_sites.append({"mode":"rent", "store_capacity":200})
	st.owned_sites.append({"mode":"owned", "role":"lab"})
	_assert(TurnEngine.service_network_savings(st, 30000000) == single, "Renting or owning idle space cannot create a repair network")
	st.owned_sites[0].mode = "owned"
	var connected := TurnEngine.service_network_savings(st, 30000000)
	_assert(connected > single and single > ceili(st.service_equipment * 0.005), "Mature self-service recovers depreciation when actually used")
	st.acquired_rival_ids = {"10":true, "11":true}
	st.last_month_summary = {"service_cost":30000000}
	var expected := connected - TurnEngine.service_network_savings(st, 30000000, 1)
	_assert(expected > 0 and RivalrySim.ma_extra_coordination_cost(st) == expected, "Acquisition quote includes diminished service capacity of existing sites")
	st.year = 2020
	_assert(TurnEngine.service_network_savings(st, 30000000) == 400000, "Historical equipment economics unchanged before rollout")

	var firm := {"id":7, "cash":600000000, "warehouse_level":3}
	st.rival_products = [{"id":8, "rival_id":7}]
	var offer := {"pid":8, "quality":90}
	var mature := _new_game_at("heir", "仓配结算", 39402, 2026)
	mature.rival_products = st.rival_products
	var own := RivalAiSim._wholesale_order(mature, firm.duplicate(), offer, 2000.0)
	var agent := RivalAiSim._wholesale_order(mature, firm.duplicate(), {}, 2000.0)
	var idle := RivalAiSim._wholesale_order(mature, firm.duplicate(), offer, 0.0)
	_assert(own.volume == agent.volume and own.profit > agent.profit and idle.profit == 0, "Warehouse efficiency needs shipments and distinguishes own service from agency")
	var huge := firm.duplicate()
	huge.cash *= 2
	var saturated := RivalAiSim._wholesale_order(mature, huge, offer, 2000.0)
	_assert(saturated.volume == own.volume and saturated.profit < own.profit, "Warehouse returns diminish beyond market capacity")
	mature.cash = 1000000000
	_assert(RivalAiSim._wholesale_order(mature, firm.duplicate(), offer, 2000.0).profit == own.profit, "NPC orders do not depend on player wealth")
	mature.year = 2021
	var old := RivalAiSim._wholesale_order(mature, firm.duplicate(), offer, 2000.0)
	_assert(old.volume == own.volume and old.profit < own.profit, "Warehouse productivity improves without invented demand")


func _test_factory_network() -> void:
	var st := _new_game_at("heir", "采购网络", 39302, 2000)
	st.owned_sites.clear()
	st.owned_sites.append({"landmark_id": 2, "mode": "owned", "role": "factory", "factory_capacity": 600})
	var single := EstateSim.hardware_cost_multiplier(st)
	_assert(is_equal_approx(single, 0.86 - 600.0 / 11000.0 - 0.06), "Single plant keeps its existing volume and district discounts")
	st.owned_sites.append({"landmark_id": 13, "mode": "owned", "role": "factory", "factory_capacity": 850})
	var early := EstateSim.hardware_cost_multiplier(st)
	var early_rate := TurnEngine.group_admin_rate(st)
	_assert(is_equal_approx(early_rate, 0.385) and is_equal_approx(TurnEngine.group_admin_rate(st, 1), 0.405) and is_equal_approx(TurnEngine.group_admin_rate(st, 2), 0.475), "Early two-plant and multi-site dispatch take the higher rate without stacking")
	var full := EstateSim.site_factory_capacity(st, 1450)
	_assert(is_equal_approx(early, 0.86 - 910.0 / 11000.0 - 0.10) and early < single, "Only a portion of a second plant shares procurement savings")
	_assert(EstateSim.total_factory_capacity(st) == full, "Cross-plant procurement does not cut manufacturing capacity")
	st.owned_sites.reverse()
	_assert(is_equal_approx(early, EstateSim.hardware_cost_multiplier(st)), "Factory order cannot change unit costs")
	st.owned_sites.append({"city": "sv", "landmark_id": 100, "mode": "rent", "role": "factory", "factory_capacity": 5000})
	_assert(is_equal_approx(early, EstateSim.hardware_cost_multiplier(st)) and full == EstateSim.total_factory_capacity(st) and is_equal_approx(early_rate, TurnEngine.group_admin_rate(st)), "Silicon Valley properties do not grant domestic procurement or dispatch credit")
	# 硅谷自有产权同样不占国内网点名额：SV 总部只是海外分部，不替代中关村主址。
	var sv_owned: Dictionary = {"city": "sv", "landmark_id": 101, "mode": "owned", "role": "hq", "factory_capacity": 0, "staff_capacity": 24}
	st.owned_sites.append(sv_owned)
	_assert(is_equal_approx(early_rate, TurnEngine.group_admin_rate(st)), "Silicon Valley owned property does not raise the domestic group admin rate")
	st.owned_sites.remove_at(st.owned_sites.size() - 1)
	st.year = 2015
	var mature := EstateSim.hardware_cost_multiplier(st)
	_assert(is_equal_approx(mature, 0.86 - 1270.0 / 11000.0 - 0.10) and mature < early and mature >= 0.64, "Procurement savings grow with distribution maturity, within the discount cap")
	_assert(early_rate > TurnEngine.group_admin_rate(st) and early_rate < 0.50, "Multi-plant dispatch costs ease over time")
	st.owned_sites[0].mode = "rent"
	st.owned_sites[1].mode = "rent"
	_assert(is_equal_approx(TurnEngine.group_admin_rate(st), 0.18), "Leased production does not carry the property coordination surcharge")


func _test_expansion_limits() -> void:
	var st := _new_game_at("heir", "营运资金保护", 39201, 2018, 12)
	st.cash = 300000000
	st.tax_year_profit = 9000000
	st.reset_month_ledger()
	for i in 11:
		st.history.append({"sales_revenue": 30000000})
	_assert(TurnEngine._renew_service_network(st, 1000000, 1000000) == 0, "No extrapolation from a partial sales year")
	st.history.append({"sales_revenue": 30000000})
	_assert(TurnEngine._renew_service_network(st, 1000000, 1000000) == 650000, "Cash-rich service spending cannot consume more than 65% of profit")
	st.cash = 45000000 + 3300000 + 1200
	_assert(TurnEngine._renew_service_network(st, 1000000, 1000000) == 1200 and st.cash == 48300000, "Sales reserve and accrued tax have priority over service spending")
	st.cash = 60000000 + 3300000
	_assert(TurnEngine._renew_service_network(st, 10000000, 1000000) == 0, "Six months of fixed costs override the sales buffer")
	st.cash = 300000000
	st.service_equipment = roundi((30000000 - 3 * TurnEngine.service_allowance(st.year)) * 5.6) - 300
	_assert(TurnEngine._renew_service_network(st, 1000000, 1000000) == 300, "Capex never exceeds remaining service capacity needs")
	st.owned_sites.clear()
	var values := []
	for lid in [1, 2, 3, 5, 6, 8, 9, 12, 13]:
		var lm: Dictionary = _data.landmarks_by_id[lid]
		var value := EstateSim.site_market_value(lm, "owned", st.year, st.month)
		values.append([value, EstateSim.current_buy_price(lm, 1984)])
		st.owned_sites.append({"landmark_id": lid, "mode": "owned", "bought_turn": 0})
	values.sort_custom(func(a, b): return a[0] < b[0])
	var expected := 0.0
	var rates := [0.004, 0.004, 0.014, 0.020, 0.026, 0.032, 0.038, 0.038, 0.038]
	for i in values.size():
		var base := int(values[i][0]) if i < 2 else maxi(0, int(values[i][0]) - int(values[i][1]))
		expected += base * float(rates[i]) / 12.0
	var charge := EstateSim.monthly_holding_cost(st, _data)
	st.owned_sites.reverse()
	_assert(charge == roundi(expected) and charge == EstateSim.monthly_holding_cost(st, _data), "Portfolio maintenance uses marginal rates on appreciation, independent of purchase order")


func _test_consolidated_finance() -> void:
	const Review := preload("res://core/operating_review.gd")
	var st := _new_game_at("heir", "集团现金流", 39102, 2018, 6)
	st.cash = 300000000
	st.reset_month_ledger()
	for i in 12:
		st.history.append({"sales_revenue": 30000000})
	var worth := st.net_worth(_data)
	var paid := TurnEngine._renew_service_network(st, 1000000, 6000000)
	_assert(paid == 3000000 and st.service_equipment == paid and st.month_ledger.investing_out == paid and st.net_worth(_data) == worth, "Service capex transfers cash into equipment without immediate net worth or expense")
	_assert(TurnEngine._renew_service_network(st, 1000000, -1) == 0 and TurnEngine._renew_service_network(st, 100000000, 1000000) == 0, "Unprofitable or cash-tight months skip equipment expansion")
	var rt := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	_assert(rt.service_equipment == paid, "Service equipment survives a mid-month save")
	var legacy := st.to_dict()
	legacy.erase("service_equipment")
	_assert(GameState.from_dict(legacy).service_equipment == 0, "Old saves start with no invented equipment")
	rt.cash += 40000000
	rt.record_ledger("sales_revenue", 40000000)
	_assert(EstateSim.buy_landmark(rt, _data, 2, "factory").ok, "Buy an operating building")
	var start_tax := rt.tax_year_profit
	TurnEngine.advance_month(rt, _data)
	var rec := rt.last_month_summary
	_assert(rec.property_rev > 0 and rt.tax_year_profit - start_tax == Review.profit(rec), "Rent included once in tax base, along with actual depreciation")
	_assert(rec.equipment_depreciation == ceili(paid * 0.005) and rec.network_savings > 0 and rt.service_equipment == paid + rec.renewal_cost - rec.equipment_depreciation, "Only opening equipment depreciates and earns service savings")
	_assert(rec.other_cash_net == 0 and Review.adjustments(rec).has(["加回设备折旧", rec.equipment_depreciation]), "Noncash depreciation reconciles in the cash bridge")
	_assert(StockSim.player_operating_profit(rt) == Review.profit(rec), "Stock profit and reports agree")
	var site := EstateSim.get_site_by_landmark(rt, 2)
	var lm: Dictionary = _data.landmarks_by_id[2]
	site.buy_cost = 2000000
	site.bought_turn = rt.turn_index - 48
	var before_levy := EstateSim.estimate_sale_price(lm, "owned", rt.year, rt.month)
	var proceeds := EstateSim.site_sale_price(rt, lm, site)
	_assert(proceeds == before_levy - roundi((before_levy - 2000000) * 0.30), "Only sale appreciation bears a levy")
	_assert(EstateSim.sale_levy({}, 2000000) == 0 and EstateSim.sale_levy(site, 1200000) == 0, "No levy on disposals below cost or undocumented legacy bases")
	var quote := RivalAiSim.company_valuation(rt, _data)
	_assert(quote.estate_adjustment == proceeds - rt.asset_breakdown(_data).estate_value, "Enterprise ranking marks property to realizable value")
	var old_cash := rt.cash
	var sale := EstateSim.sell_owned_site(rt, _data, 2)
	_assert(sale.ok and rt.cash - old_cash == proceeds and RivalAiSim.company_valuation(rt, _data).value == quote.value, "Sale matches quote without double levy or a jump in ranking value")
	_assert(TurnEngine.group_admin_rate(rt, 1) == 0 and is_equal_approx(TurnEngine.group_admin_rate(rt, 2), 0.11) and is_equal_approx(TurnEngine.group_admin_rate(rt, 3), 0.18), "The first property is exempt and the third no longer triggers a 25 point jump")
	_assert(TurnEngine.group_admin_rate(rt, 36, 72, 5) <= 0.4651, "Multi-factory and legal shares are capped")
	var mature_four := TurnEngine.group_admin_rate(rt, 4)
	var mature_five := TurnEngine.group_admin_rate(rt, 5, 0, 2)
	_assert(is_equal_approx(mature_four, 0.29) and is_equal_approx(mature_five, 0.40), "Mature portfolios retain regional costs even without a second factory")
	var year_before := rt.year
	rt.year = 2000
	_assert(is_equal_approx(TurnEngine.group_admin_rate(rt, 4), 0.36) and is_equal_approx(TurnEngine.group_admin_rate(rt, 5, 0, 2), 0.50), "Early cross-region management is higher but capped")
	rt.year = 2008
	_assert(TurnEngine.group_admin_rate(rt, 4) > mature_four and TurnEngine.group_admin_rate(rt, 4) < 0.36, "Regional costs taper as the market matures")
	rt.year = year_before
	var site_before := rt.owned_sites.duplicate(true)
	rt.owned_sites = [{"mode": "owned", "factory_capacity": 600}]
	var projected := TurnEngine.group_admin_rate(rt, 1, 0, 1)
	var hint := EstatePanel.purchase_hint(rt, _data.landmarks_by_id[13], {})
	_assert(hint.contains("%.1f%%" % (100 * projected)) and hint.contains("租作工厂"), "Factory preview covers both buying and leasing")
	rt.owned_sites.append({"mode": "rent", "factory_capacity": 680})
	_assert(is_equal_approx(TurnEngine.group_admin_rate(rt, 1), projected) and projected > TurnEngine.group_admin_rate(rt), "Converting a leased plant to ownership does not add a third plant")
	rt.owned_sites[1].mode = "owned"
	_assert(is_equal_approx(projected, TurnEngine.group_admin_rate(rt)) and is_equal_approx(projected, 0.25), "Shared dispatch and site overhead are not added twice")
	rt.owned_sites = site_before
	var leader := {"cash": 10000000, "monthly_operating_gain": 110000, "warehouse_level": 0}
	var base := RivalAiSim._rival_business_value(leader, 3)
	leader.warehouse_level = 1
	_assert(RivalAiSim._rival_business_value(leader, 3) > base, "Sustained gains with a paid distribution network can earn a growth premium")
	leader.monthly_operating_gain = 0
	_assert(RivalAiSim._rival_business_value(leader, 3) == 0, "A warehouse alone earns no valuation premium")


func _test_business_valuation() -> void:
	var st := _new_game_at("heir", "迭代与估值", 39001, 2010)
	st.cash = 2000000
	var cash := st.cash
	var assets := st.net_worth(_data)
	var stock := st.total_inventory_cost()
	var first := RivalAiSim.company_valuation(st, _data)
	_assert(first.value == assets + first.brand and first.brand > 0, "Opening value only adds brand to book assets")
	st.history.append({"gross_profit": 9999999})
	for month in 36:
		st.history.append({"gross_profit": 15000, "other_operating_rev": 2000, "operating_expense": 3000,
			"fixed_cost": 4000, "financing_in": 5000000, "non_operating": 6000000})
	var proven := RivalAiSim.company_valuation(st, _data)
	_assert(proven.earnings == roundi(360000 * 0.08), "Only last 36 months of operating profits support earnings")
	st.history[-1].operating_expense += 370000
	_assert(RivalAiSim.company_valuation(st, _data).earnings == 0, "Losses count and negative profits do not add a premium")
	st.history.clear()
	var item := {"category_id": 3, "version": 1, "age_months": 15, "weighted_score": 88,
		"total_gross_profit": 210000, "last_month_gross_profit": 30000, "dev_cost": 100000}
	st.own_products.append(item)
	var supported := RivalAiSim.company_valuation(st, _data)
	_assert(supported.technology > 0 and supported.technology <= item.dev_cost, "Technology value backed by gross profit")
	var pr := {"id": 109, "category_id": 3, "version": 2, "budget": 120000, "progress": 35.0, "pace_q_weight": 0.0}
	st.active_projects.append(pr)
	var opening := RivalAiSim.company_rankings(st, _data)
	_assert(opening.valuation == supported and opening.player_value == supported.value, "Inherited progress and signing alone cannot add value")
	pr.pace_q_weight = 15.0
	pr.last_progress_turn = st.turn_index
	var current := RivalAiSim.company_rankings(st, _data)
	var v: Dictionary = current.valuation
	_assert(v.pipeline > 0 and v.pipeline < pr.budget and v.technology > supported.technology, "Actual iteration changes the ranking snapshot within the same month")
	_assert(v.value == assets + v.pipeline + v.technology + v.brand + v.earnings and current.list[int(current.player_rank)-1].value == v.value, "All valuation components reconcile with ranking")
	_assert(st.cash == cash and st.net_worth(_data) == assets and st.total_inventory_cost() == stock, "Ranking never changes liquidity, inventory or book equity")
	var rt := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	_assert(RivalAiSim.company_valuation(rt, _data) == v, "Valuation survives a JSON round trip")
	_assert(OperationsSim._support_reuse(st, pr, 10.0) == 600 and OperationsSim._support_reuse(st, pr, 1.0) == 120, "Reuse limited by the earlier generation margin and real work")
	_assert(OperationsSim._support_reuse(st, pr, 0.0) == 0, "No savings on stalled work")
	pr.last_progress_turn = st.turn_index - 8
	_assert(RivalAiSim.company_valuation(st, _data) == supported, "Stale research loses pipeline and continuity premium")
	pr.erase("last_progress_turn")
	rt = GameState.from_dict(st.to_dict())
	rt.turn_index += 8
	_assert(RivalAiSim.company_valuation(rt, _data).pipeline == 0, "Stalled legacy projects also depreciate")
	item.acquired_from_rival = true
	_assert(RivalAiSim.company_valuation(st, _data).technology == 0 and OperationsSim._support_reuse(st, pr, 5.0) == 0, "Acquired products cannot duplicate own technology or support savings")
	item.acquired_from_rival = false
	item.age_months = 49
	_assert(RivalAiSim.company_valuation(st, _data).technology == 0, "Aged technology expires")
	st.active_projects.clear()
	_assert(RivalAiSim.company_valuation(st, _data).pipeline == 0, "Cancelled projects leave no residual value")
	var rival := {"cash": 2000000, "monthly_operating_gain": 1000000}
	_assert(RivalAiSim._rival_business_value(rival, 1.0) < 2000000, "Outsize NPC earnings cannot bypass the industry ceiling")
	rival.monthly_operating_gain = -200000
	_assert(RivalAiSim._rival_business_value(rival, 1.0) == 0, "NPC losses add no premium")


func _test_competition_curve() -> void:
	var prior_growth := 0.0
	var prior_rate := 0.0
	var initial_cash := -1
	for mode in ["easy", "standard", "challenge", "hardcore"]:
		var st := TurnEngine.create_new_game(_data, "heir", "研发企业", 8080, 1, "1984", false, false, "pure_rd", "", "tsinghua", false, mode)
		if initial_cash < 0:
			initial_cash = st.cash
		var profile := TurnEngine.difficulty_profile(mode)
		_assert(st.cash == initial_cash and st.npc_difficulty == mode and not st.hardcore_mode, "Difficulty does not alter starting cash or enable legacy penalties: " + mode)
		_assert(profile.npc_growth > prior_growth and profile.loan_monthly_rate > prior_rate, "Difficulty preserves tier order: " + mode)
		prior_growth = profile.npc_growth
		prior_rate = profile.loan_monthly_rate
	var early := RivalAiSim._channel_scale(1984)
	_assert(RivalAiSim._funded_reach(early, 80000, 1.0) < RivalAiSim._funded_reach(early, 500000, 1.0), "Early expansion needs working capital")
	var prev := early
	for year in range(1985, 2030):
		var reach := RivalAiSim._channel_scale(year)
		_assert(reach <= prev and reach > 0.0, "Channel premium declines with market maturity: %d" % year)
		prev = reach


func _test_settlement_sources() -> void:
	# 两份代工分别在首月、末月交货，集采只消耗真实缺口。生产不足时仍只处罚一次。
	for shortage in [false, true]:
		var st := _new_game_at("heir", "排产测试", 38107, 2010)
		_give_factory_and_node(st)
		var cap := FactorySim.raw_available_capacity(st)
		var units := maxi(1, cap / 5)
		st.global_odm_active = [
			{"id": 1, "monthly_units": units, "monthly_net": 5000, "months_left": 1},
			{"id": 2, "monthly_units": units, "monthly_net": 6000, "months_left": 3, "penalty_fee": 2000},
		]
		var need := maxi(1, units / 2)
		st.factory_used_this_month = cap - units * (1 if shortage else 2) - need
		st.domestic_tender_active = {"kind": "hardware", "monthly_units": need, "unit_cost": 1000, "monthly_net": 90000, "months_left": 6}
		_assert(FactorySim.odm_reserved_capacity(st) == units * 2, "Reserve both open ODM contracts")
		var before := st.cash
		V38StrategySim.settle_monthly_odm_contracts(st, _data, [])
		_assert(FactorySim.available_capacity(st) == need, "Completed and missed orders release this month's reservation")
		DomesticSimExt.settle_active_tender_monthly(st)
		V38StrategySim.settle_monthly_odm_contracts(st, _data, [])
		DomesticSimExt.settle_active_tender_monthly(st)
		_assert(st.cash == before + 95000 + (-2000 if shortage else 6000) and st.outsource_used_this_month == 0 and st.factory_used_this_month == cap, "Joint settlement never bills or reserves twice")
		st.turn_index += 1
		_assert(FactorySim.odm_reserved_capacity(st) == units, "Only ongoing agreements reserve next month")

	var sales := _new_game_at("heir", "订单汇算", 4411, 2018, 12)
	sales.set_auto_ops_mode(0)
	sales.cash = 50000000
	sales.total_own_products_launched = 2
	sales.tax_year_profit = 1000000
	sales.own_products = [{"id": 710, "category_id": 0, "name": "软件", "kind": "software", "business_model": "buyout",
		"version": 1, "weighted_score": 88, "unit_cost": 100, "base_price": 1000, "sell_price": 1000,
		"stock": 10, "stock_cost": 1000, "age_months": 1, "awareness": 80, "sales_channel": 0}]
	sales.pending_orders = [{"id": 1, "qty": 10, "unit_price": 1000, "product_key": "own:710", "client_name": "客户", "product_name": "软件", "expires_in": 3, "quoted_channel": 0}]
	sales.reset_month_ledger()
	_assert(bool(MarketSim.fulfill_order(sales, 1).get("ok", false)), "Deliver own software order in December")
	sales = GameState.from_dict(JSON.parse_string(JSON.stringify(sales.to_dict())))
	TurnEngine.advance_month(sales, _data)
	var rec := sales.last_month_summary
	var tax := sales.last_income_tax_info
	_assert(rec.sales_revenue == 10000 and rec.own_rev == 10000 and rec.own_sw_rev == 10000 and rec.other_cash_net == 0, "Direct customer orders survive reload, count once")
	_assert(tax.hitech and tax.tax > 0 and tax.tax == roundi(float(tax.taxable) * 0.15), "Own order qualifies for high-tech rate")
	const Review := preload("res://core/operating_review.gd")
	_assert(Review.adjustments(rec).has(["企业所得税", -int(tax.tax)]) and Review.largest_cash_outflow(sales.last_turn_breakdown).label == "企业所得税", "Tax appears in cash reconciliation and largest expense")
	_assert(Review.largest_cash_outflow({"payroll": 3, "frontline_payroll": 4, "financing_out": 6, "investing_out": 5}).amount == 7, "Payroll includes frontline wages")
	_assert(Review.largest_cash_outflow({"financing_out": 6, "investing_out": 5}).amount == 6 and Review.largest_cash_outflow({"investing_out": 9}).amount == 9, "Financing and investment outflows included")

	var ad := _new_game_at("heir", "末月广告", 777, 1984)
	ad.set_auto_ops_mode(0)
	_assert(bool(MarketSim.sign_agency(ad, _data, 55, 175).ok), "Sign agency for last-month ad test")
	ad.agencies[0].months_left = 1
	MarketSim.set_product_ad_tier(ad, "ag:55", 2)
	var ad_quote := MarketSim.total_monthly_ad_spend(ad)
	TurnEngine.advance_month(ad, _data)
	_assert(ad_quote > 0 and ad.agencies.is_empty() and ad.last_turn_breakdown.ad_spend == ad_quote, "Final month advertising is billed before expiry")

	var short := _new_game_at("heir", "做空文案", 4411, 2013)
	short.ipo_completed = true
	short.listing_venue = "na"
	CapitalShortSim.start_short_war(short, _data)
	short.short_war["months_elapsed"] = 2
	var short_events := []
	CapitalShortSim.step_monthly_capital_short(short, _data, RandomNumberGenerator.new(), short_events)
	_assert(short_events.any(func(e): return e.type == "short_war_defeat" and "10%" in e.text and "12 个月" in e.text), "Short defeat notice shows loss and freeze duration")


func _new_game_at(protag: String, cname: String, seed_val: int, yr: int, mo: int = 1) -> GameState:
	var scen: String = "2010" if yr >= 2010 else ("2000" if yr >= 2000 else ("1992" if yr >= 1992 else "1984"))
	var st: GameState = TurnEngine.create_new_game(_data, protag, cname, seed_val, 1, scen)
	st.year = yr
	st.month = mo
	st.turn_index = (yr - 1984) * 12 + (mo - 1)
	return st


func _give_factory_and_node(st: GameState, node_id: String = "eu", exclusive_node: bool = false) -> void:
	st.cash = maxi(st.cash, 50000000)
	st.reputation = maxi(st.reputation, 85)
	if EstateSim.total_factory_capacity(st) <= 0:
		for lm_v in _data.landmarks:
			var lm: Dictionary = lm_v as Dictionary
			if String(lm.get("city", "zgc")) != "sv":
				var lid: int = int(lm.get("id", -1))
				if lid >= 0:
					var br: Dictionary = EstateSim.buy_landmark(st, _data, lid, "factory")
					if bool(br.get("ok", false)):
						break
	if EstateSim.total_factory_capacity(st) <= 0:
		st.owned_sites.append({
			"id": 901, "name": "昌平制造基地", "city": "zgc", "role": "factory",
			"level": 1, "factory_capacity": 800, "monthly_rent": 0, "owned": true,
		})
	if st.year >= 1994:
		var nodes_d: Dictionary = GlobalTradeSim.ensure_nodes(st)
		if exclusive_node:
			for k in nodes_d.keys():
				(nodes_d[k] as Dictionary)["export_open"] = false
			st.overseas_markets.clear()
		var open_r: Dictionary = GlobalTradeSim.open_export_node(st, node_id)
		if not bool(open_r.get("ok", false)):
			var nd: Dictionary = nodes_d.get(node_id, {}) as Dictionary
			nd["export_open"] = true
			nd["pre_unlocked"] = false
			nodes_d[node_id] = nd
			GlobalTradeSim.sync_overseas_markets(st)
	if int(TalentSim.room_power(st, "lab").get("count", 0)) < 3:
		for ei in range(3):
			st.staff.append({
				"id": 9800 + ei, "name": "品控工程%d" % (ei + 1), "role": "hardware",
				"room": "lab", "tech_skill": 80, "biz_skill": 50, "loyalty": 85, "monthly_salary": 800,
			})


func _test_strategic_mandate() -> void:
	print("--- 1. Testing Quarterly Strategic Mandate ---")
	var st: GameState = TurnEngine.create_new_game(_data, "tsinghua", "战略总纲科技", 3801, 1, "1984")
	_assert(V38StrategySim.MANDATE_ORDER.size() == 5, "MANDATE_ORDER defines 5 mandates")
	_assert(st.strategic_mandate == "balanced", "Default mandate is 'balanced'")

	# Neutral parity under 'balanced'
	var mod_bal: Dictionary = V38StrategySim.mandate_modifiers(st)
	_assert(is_equal_approx(float(mod_bal.get("ga_mult", 0.0)), 1.0), "balanced ga_mult == 1.00")
	_assert(is_equal_approx(float(mod_bal.get("rd_speed_mult", 0.0)), 1.0), "balanced rd_speed_mult == 1.00")
	_assert(is_equal_approx(float(mod_bal.get("bug_growth_mult", 0.0)), 1.0), "balanced bug_growth_mult == 1.00")
	_assert(is_equal_approx(float(mod_bal.get("patent_val_mult", 0.0)), 1.0), "balanced patent_val_mult == 1.00")
	_assert(is_equal_approx(float(mod_bal.get("payroll_mult", 0.0)), 1.0), "balanced payroll_mult == 1.00")
	_assert(is_equal_approx(float(mod_bal.get("export_sat_mult", 0.0)), 1.0), "balanced export_sat_mult == 1.00")
	_assert(is_zero_approx(float(mod_bal.get("q4_extra_bonus", 1.0))), "balanced q4_extra_bonus == 0.00")
	_assert(is_zero_approx(float(mod_bal.get("overseas_fee_add", 1.0))), "balanced overseas_fee_add == 0.00")
	_assert(is_equal_approx(float(mod_bal.get("store_load_mult", 0.0)), 1.0), "balanced store_load_mult == 1.00")
	_assert(int(mod_bal.get("trust_qtr_bonus", -1)) == 0, "balanced trust_qtr_bonus == 0")
	_assert(int(mod_bal.get("trust_mo_bonus", -1)) == 0, "balanced trust_mo_bonus == 0")
	_assert(is_equal_approx(float(mod_bal.get("buyback_eff_mult", 0.0)), 1.0), "balanced buyback_eff_mult == 1.00")
	_assert(is_equal_approx(float(mod_bal.get("short_drop_mult", 0.0)), 1.0), "balanced short_drop_mult == 1.00")
	_assert(is_equal_approx(float(mod_bal.get("retail_hype_mult", 0.0)), 1.0), "balanced retail_hype_mult == 1.00")

	# Unlock gates
	_assert(bool(V38StrategySim.is_mandate_unlocked(st, "balanced").get("unlocked", false)), "balanced unlocked at start")
	_assert(bool(V38StrategySim.is_mandate_unlocked(st, "cash_discipline").get("unlocked", false)), "cash_discipline unlocked at start")
	if not ProgressionSim.is_unlocked(st, "research"):
		_assert(not bool(V38StrategySim.is_mandate_unlocked(st, "rd_surge").get("unlocked", true)), "rd_surge locked before research unlock")
	ProgressionSim.unlock_feature(st, "research")
	_assert(bool(V38StrategySim.is_mandate_unlocked(st, "rd_surge").get("unlocked", false)), "rd_surge unlocks once research is unlocked")

	_assert(not bool(V38StrategySim.is_mandate_unlocked(st, "global_blitz").get("unlocked", true)), "global_blitz locked in 1984")
	st.year = 1995
	st.month = 1
	st.turn_index = (1995 - 1984) * 12
	_assert(not bool(V38StrategySim.is_mandate_unlocked(st, "global_blitz").get("unlocked", true)), "global_blitz still locked without open export node")
	_give_factory_and_node(st, "na")
	_assert(bool(V38StrategySim.is_mandate_unlocked(st, "global_blitz").get("unlocked", false)), "global_blitz unlocks in 1995 with open export node")

	_assert(not bool(V38StrategySim.is_mandate_unlocked(st, "capital_steward").get("unlocked", true)), "capital_steward locked before listing/IPO")
	st.ipo_completed = true
	st.listing_venue = "zgc"
	_assert(bool(V38StrategySim.is_mandate_unlocked(st, "capital_steward").get("unlocked", false)), "capital_steward unlocks after IPO")

	# Quarter lock & rollover unlock
	_assert(V38StrategySim.current_quarter_index(st) == 1995 * 4 + 0, "current_quarter_index matches year*4 + q")
	_assert(V38StrategySim.can_switch_mandate(st), "Can switch mandate initially")
	var sw1: Dictionary = V38StrategySim.set_strategic_mandate(st, "cash_discipline")
	_assert(bool(sw1.get("ok", false)) and st.strategic_mandate == "cash_discipline", "Switch to cash_discipline succeeds")
	_assert(not V38StrategySim.can_switch_mandate(st), "Mandate locked for rest of Q1 after switch")
	var sw_block: Dictionary = V38StrategySim.set_strategic_mandate(st, "rd_surge")
	_assert(not bool(sw_block.get("ok", true)) and st.strategic_mandate == "cash_discipline", "Second switch in same quarter blocked")

	st.month = 3
	_assert(not V38StrategySim.can_switch_mandate(st), "Still locked in month 3 of same quarter")
	st.month = 4
	_assert(V38StrategySim.can_switch_mandate(st), "Quarter rollover (month 4) unlocks mandate switching")
	var sw2: Dictionary = V38StrategySim.set_strategic_mandate(st, "rd_surge")
	_assert(bool(sw2.get("ok", false)) and st.strategic_mandate == "rd_surge", "Switch to rd_surge succeeds after quarter rollover")

	var rec: Dictionary = V38StrategySim.recommend_mandate(st, _data)
	_assert(not String(rec.get("id", "")).is_empty() and not String(rec.get("reason", "")).is_empty(), "recommend_mandate returns structured advice")

	# G&A rate & frontline staffing & overdraft parity
	var st_fx: GameState = _new_game_at("heir", "费率对照", 3802, 1995)
	st_fx.owned_sites.append({"id": 801, "name": "分部A", "city": "zgc", "role": "office", "monthly_rent": 1000})
	st_fx.owned_sites.append({"id": 802, "name": "分部B", "city": "zgc", "role": "office", "monthly_rent": 1000})
	st_fx.owned_sites.append({"id": 803, "name": "分部C", "city": "zgc", "role": "office", "monthly_rent": 1000})
	var ga_bal: float = TurnEngine._expansion_ga_rate(st_fx)
	_assert(ga_bal > 0.0, "G&A rate > 0 with > 2 sites")
	var fl_bal: float = float(OperationsSim.frontline_staffing(st_fx).get("eff", 0.0))
	st_fx.cash = -100000
	var est_bal_od: int = TurnEngine.estimate_monthly_fixed_cost(st_fx, _data)
	st_fx.cash = 100000
	var est_bal_pos: int = TurnEngine.estimate_monthly_fixed_cost(st_fx, _data)
	var od_fee_bal: int = est_bal_od - est_bal_pos

	st_fx.strategic_mandate = "cash_discipline"
	var ga_cash: float = TurnEngine._expansion_ga_rate(st_fx)
	_assert(is_equal_approx(ga_cash, ga_bal * 0.88), "cash_discipline scales _expansion_ga_rate by 0.88x (%.4f vs %.4f)" % [ga_cash, ga_bal * 0.88])
	var fl_cash: float = float(OperationsSim.frontline_staffing(st_fx).get("eff", 0.0))
	_assert(fl_cash >= minf(1.0, fl_bal + 0.059), "cash_discipline adds +0.06 frontline efficiency")
	st_fx.cash = -100000
	var est_cd_od: int = TurnEngine.estimate_monthly_fixed_cost(st_fx, _data)
	st_fx.cash = 100000
	var est_cd_pos: int = TurnEngine.estimate_monthly_fixed_cost(st_fx, _data)
	var od_fee_cd: int = est_cd_od - est_cd_pos
	_assert(od_fee_cd < od_fee_bal and absf(float(od_fee_cd) - float(od_fee_bal) * 0.85) <= 2.0, "cash_discipline reduces overdraft fee by 0.85x (%d vs %d)" % [od_fee_cd, od_fee_bal])

	# Verify advance_month overdraft fee matches estimate_monthly_fixed_cost parity
	var st_adv_cd: GameState = _new_game_at("heir", "透支一致", 3803, 1995)
	st_adv_cd.strategic_mandate = "cash_discipline"
	st_adv_cd.cash = -200000
	var expected_fc_cd: int = TurnEngine.estimate_monthly_fixed_cost(st_adv_cd, _data)
	TurnEngine.advance_month(st_adv_cd, _data)
	var sum_cd: Dictionary = st_adv_cd.last_month_summary
	if st_adv_cd.pending_era_event.is_empty():
		_assert(int(sum_cd.get("fixed_cost", -1)) == expected_fc_cd, "advance_month fixed_cost matches estimate_monthly_fixed_cost under cash_discipline (%d == %d)" % [int(sum_cd.get("fixed_cost", -1)), expected_fc_cd])

	# rd_surge payroll scope: ONLY lab staff + frontline_payroll get 1.10x; sales/mgmt untouched
	var st_pay: GameState = _new_game_at("tsinghua", "薪酬口径", 3804, 1995)
	st_pay.cash = 5000000
	st_pay.staff = [
		{"id": 9101, "name": "张研发", "role": "software", "room": "lab", "monthly_salary": 2000, "tech_skill": 70, "biz_skill": 40, "loyalty": 80},
		{"id": 9102, "name": "李销售", "role": "sales", "room": "sales", "monthly_salary": 2000, "tech_skill": 40, "biz_skill": 70, "loyalty": 80},
	]
	var fc_pay_bal: int = TurnEngine.estimate_monthly_fixed_cost(st_pay, _data)
	st_pay.strategic_mandate = "rd_surge"
	var fc_pay_rd: int = TurnEngine.estimate_monthly_fixed_cost(st_pay, _data)
	var fl_cost_base: int = int(OperationsSim.frontline_staffing(st_pay).get("monthly_cost", 0))
	var expected_delta_min: int = int(round(0.10 * float(2000 + fl_cost_base) * 0.90))
	var expected_delta_max: int = int(round(0.10 * float(2000 + fl_cost_base) * 1.05)) + 5
	var actual_delta: int = fc_pay_rd - fc_pay_bal
	_assert(actual_delta >= expected_delta_min and actual_delta <= expected_delta_max, "rd_surge 1.10x payroll applies ONLY to lab+frontline, not sales (delta=%d)" % actual_delta)

	# Tech tree float accumulator under cash_discipline (0.92) vs rd_surge (1.14)
	var st_t_cd: GameState = _new_game_at("researcher", "科技慢", 3805, 1995)
	st_t_cd.cash = 10000000
	st_t_cd.strategic_mandate = "cash_discipline"
	st_t_cd.active_tech_projects.append({"id": "dos_kernel", "name": "内核", "total_months": 4, "remaining_months": 4, "progress": 0.0})
	var dummy_evs: Array = []
	OperationsSim.step_monthly_tech_projects(st_t_cd, dummy_evs)
	_assert(st_t_cd.active_tech_projects.size() == 1, "Under cash_discipline (0.92), step 1 leaves progress_acc=0.92 < 1.0 so remaining_months stays 4")
	var rem_after_1: int = int((st_t_cd.active_tech_projects[0] as Dictionary).get("remaining_months", 0))
	var acc_after_1: float = float((st_t_cd.active_tech_projects[0] as Dictionary).get("progress_acc", -1.0))
	_assert(rem_after_1 == 4 and is_equal_approx(acc_after_1, 0.92), "Tech float accumulator retains 0.92 without losing fractional progress (rem=%d, acc=%.2f)" % [rem_after_1, acc_after_1])
	OperationsSim.step_monthly_tech_projects(st_t_cd, dummy_evs)
	var rem_after_2: int = int((st_t_cd.active_tech_projects[0] as Dictionary).get("remaining_months", 0))
	_assert(rem_after_2 == 3, "Tech step 2 under cash_discipline (0.92+0.92=1.84) advances 1 month")

	var st_t_rd: GameState = _new_game_at("researcher", "科技快", 3806, 1995)
	st_t_rd.cash = 10000000
	st_t_rd.strategic_mandate = "rd_surge"
	st_t_rd.active_tech_projects.append({"id": "dos_kernel", "name": "内核", "total_months": 4, "remaining_months": 4, "progress": 0.0})
	for _k in range(4):
		OperationsSim.step_monthly_tech_projects(st_t_rd, dummy_evs)
	_assert(st_t_rd.rd_tech_platforms.has("dos_kernel"), "Under rd_surge (1.14*4=4.56), 4-month tech finishes within 4 months")

	# global_blitz export saturation cap & Q4 bonus while respecting MAX_UNIT_RHO = 0.85
	var st_gb: GameState = TurnEngine.create_new_game(_data, "heir", "出海抢滩", 3807, 1, "2010")
	_give_factory_and_node(st_gb, "eu")
	st_gb.month = 11
	st_gb.own_products.append({"id": 710, "name": "远航终端 1.0", "category_id": 18, "kind": "hardware", "weighted_score": 84, "unit_cost": 1000, "sell_price": 3200, "stock": 600, "last_month_sold": 100, "age_months": 1, "obsolete": false})
	var cap_bal: float = GlobalTradeSim._node_saturation_cap(st_gb, "eu", st_gb.own_products[0])
	var q_gb_bal: Dictionary = GlobalTradeSim.quote_all_lanes(st_gb, 710, "eu", 50)
	st_gb.strategic_mandate = "global_blitz"
	var cap_gb: float = GlobalTradeSim._node_saturation_cap(st_gb, "eu", st_gb.own_products[0])
	_assert(is_equal_approx(cap_gb, cap_bal * 1.12), "global_blitz increases _node_saturation_cap by 1.12x")
	var q_gb_act: Dictionary = GlobalTradeSim.quote_all_lanes(st_gb, 710, "eu", 50)
	for ln_v in (q_gb_act.get("lanes", []) as Array):
		var ln: Dictionary = ln_v as Dictionary
		_assert(float(ln.get("rho", 0.0)) <= 0.851, "global_blitz Q4 bonus still obeys MAX_UNIT_RHO <= 0.85")
	_assert(not (q_gb_bal.get("lanes", []) as Array).is_empty(), "Baseline quote non-empty")

	# capital_steward inst_trust cap 80 & recovery + short war buffer
	var st_cs: GameState = _new_game_at("speculator", "市值护航", 3808, 2012)
	st_cs.cash = 80000000
	st_cs.ipo_completed = true
	st_cs.listing_venue = "na"
	st_cs.inst_trust = 73
	st_cs.strategic_mandate = "capital_steward"
	var cs_evs: Array = []
	var cs_rng := RandomNumberGenerator.new()
	cs_rng.seed = 3808
	CapitalShortSim.step_monthly_capital_short(st_cs, _data, cs_rng, cs_evs)
	_assert(st_cs.inst_trust >= 75 and st_cs.inst_trust <= 80, "capital_steward recovers inst_trust toward 80 cap (got %d)" % st_cs.inst_trust)
	st_cs.inst_trust = 76
	CapitalShortSim.step_monthly_capital_short(st_cs, _data, cs_rng, cs_evs)
	_assert(st_cs.inst_trust >= 76, "capital_steward sustains inst_trust >= 76 without decaying down to 70 (got %d)" % st_cs.inst_trust)

	# Quarter-end post_summary_v38 tracking
	var st_qe: GameState = _new_game_at("tsinghua", "季结追踪", 3809, 1995, 3)
	st_qe.month = 3
	st_qe.strategic_mandate = "cash_discipline"
	st_qe.inst_trust = 60
	var qe_evs: Array = []
	V38StrategySim.step_post_summary_v38(st_qe, {"net_profit": 10000}, qe_evs)
	_assert(st_qe.inst_trust == 62, "cash_discipline grants +2 inst_trust on quarter end (60 -> %d)" % st_qe.inst_trust)
	_assert(st_qe.mandate_non_default_quarters == 1, "Non-default mandate increments mandate_non_default_quarters on quarter end")
	_assert(st_qe.profitable_streak_months == 1, "Profitable month increments profitable_streak_months")
	V38StrategySim.step_post_summary_v38(st_qe, {"net_profit": -5000}, qe_evs)
	_assert(st_qe.profitable_streak_months == 0, "Loss month resets profitable_streak_months to 0")


func _test_service_pack_and_sv_joint() -> void:
	print("--- 2. Testing Product Service Pack (SP) & SV Joint Signing ---")
	var st: GameState = _new_game_at("researcher", "微迭代科技", 3810, 2005)
	st.cash = 10000000
	st.reputation = 75
	st.turn_index = (2005 - 1984) * 12 + 3
	st.own_products.append({
		"id": 801, "name": "清瓷办公", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 78, "quality": 78, "unit_cost": 100, "sell_price": 1200,
		"stock": 500, "age_months": 6, "bug_risk": 14, "hype": 50, "obsolete": false,
		"acquired_from_rival": false, "last_patch_turn": -99, "sp_count": 0, "sp_life_bonus": 0,
	})
	st.own_products.append({
		"id": 802, "name": "并购软件", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 75, "unit_cost": 100, "sell_price": 1200,
		"stock": 200, "age_months": 4, "bug_risk": 8, "hype": 40, "obsolete": false,
		"acquired_from_rival": true, "last_patch_turn": -99,
	})

	# Acquired product blocked
	var pv_acq: Dictionary = V38StrategySim.sp_preview(st, _data, st.own_products[1])
	_assert(not bool(pv_acq.get("eligible", true)), "Acquired rival product is ineligible for SP")

	# Cost derived from cat.dev_cost + one-time v38_free_sp_voucher
	var pv_norm: Dictionary = V38StrategySim.sp_preview(st, _data, st.own_products[0])
	_assert(bool(pv_norm.get("eligible", false)) and int(pv_norm.get("cost", 0)) >= 6000, "SP preview eligible with dev_cost-scaled cost >= 6000 (got %d)" % int(pv_norm.get("cost", 0)))

	st.story_flags["v38_free_sp_voucher"] = true
	var pv_free: Dictionary = V38StrategySim.sp_preview(st, _data, st.own_products[0])
	_assert(int(pv_free.get("cost", -1)) == 0, "v38_free_sp_voucher waives SP cost to 0")
	var cash_pre: int = st.cash
	var prem_pre: int = st.total_premium_products
	var sp1: Dictionary = V38StrategySim.release_service_pack(st, _data, 801)
	_assert(bool(sp1.get("ok", false)) and int(sp1.get("cost", -1)) == 0 and st.cash == cash_pre, "Free voucher SP succeeds at 0 cost")
	_assert(not bool(st.story_flags.get("v38_free_sp_voucher", true)), "v38_free_sp_voucher cleared immediately after 1 use")
	_assert(bool(sp1.get("crossed_premium", false)) and st.total_premium_products == prem_pre + 1, "Crossing 80 score records premium threshold once (78 -> %d)" % int(sp1.get("new_score", 0)))
	_assert(int((st.own_products[0] as Dictionary).get("bug_risk", 99)) == 6, "bug_risk 14 reduced by 55%% to floor(14*0.45)=6")
	_assert(int((st.own_products[0] as Dictionary).get("sp_count", 0)) == 1 and st.sp_releases_count == 1, "sp_count and sp_releases_count increment to 1")
	_assert(int((st.own_products[0] as Dictionary).get("sp_life_bonus", 0)) == 4, "First SP sets sp_life_bonus=4")
	_assert(int((st.own_products[0] as Dictionary).get("last_patch_turn", -1)) == st.turn_index, "last_patch_turn updated to turn_index")

	# 6-month cooldown enforcement
	var pv_cool: Dictionary = V38StrategySim.sp_preview(st, _data, st.own_products[0])
	_assert(not bool(pv_cool.get("eligible", true)) and int(pv_cool.get("cooldown_left", 0)) == 6, "6m cooldown active immediately after SP")
	st.turn_index += 5
	_assert(not bool(V38StrategySim.sp_preview(st, _data, st.own_products[0]).get("eligible", true)), "Still in cooldown at +5 months")
	st.turn_index += 1
	_assert(bool(V38StrategySim.sp_preview(st, _data, st.own_products[0]).get("eligible", false)), "Cooldown clears at +6 months")

	# Release SP #2 via legacy release_maintenance_patch delegation
	var sp2: Dictionary = OperationsSim.release_maintenance_patch(st, 801)
	_assert(bool(sp2.get("ok", false)) and int(sp2.get("cost", 0)) >= 6000, "release_maintenance_patch delegates to SP and deducts cost")
	_assert(int((st.own_products[0] as Dictionary).get("sp_life_bonus", 0)) == 8, "Second SP sets sp_life_bonus=8")

	# Release SP #3 and #4 -> sp_life_bonus capped at 12, score soft-capped <= 92 & cumulative <= 6, rep capped after 2 SPs
	var rep_before_sp3: int = st.reputation
	(st.own_products[0] as Dictionary)["weighted_score"] = 92
	st.turn_index += 6
	V38StrategySim.release_service_pack(st, _data, 801)
	_assert(int((st.own_products[0] as Dictionary).get("weighted_score", 0)) == 92, "SP respects 92 score soft-cap and does not inflate to 99")
	_assert(st.reputation == rep_before_sp3, "3rd+ SP on same product grants 0 extra reputation (anti-farming)")
	_assert(int((st.own_products[0] as Dictionary).get("sp_life_bonus", 0)) == 12, "Third SP reaches sp_life_bonus=12")
	st.turn_index += 6
	V38StrategySim.release_service_pack(st, _data, 801)
	_assert(int((st.own_products[0] as Dictionary).get("sp_life_bonus", 0)) == 12, "Fourth SP caps sp_life_bonus <= 12")

	# product_max_life & MarketSim aging use sp_life_bonus
	var base_l: int = OperationsSim.product_base_life(st.own_products[0], st.year)
	var max_l: int = OperationsSim.product_max_life(st.own_products[0], st.year)
	_assert(max_l == base_l + 12, "OperationsSim.product_max_life includes sp_life_bonus=%d" % (max_l - base_l))
	var obs_base: int = OperationsSim.product_obsolete_age(base_l)
	(st.own_products[0] as Dictionary)["age_months"] = obs_base
	(st.own_products[0] as Dictionary)["obsolete"] = false
	var m_evs: Array = []
	MarketSim.settle_monthly_market(st, _data, RandomNumberGenerator.new(), m_evs)
	_assert(not bool((st.own_products[0] as Dictionary).get("obsolete", true)), "MarketSim honors sp_life_bonus so product at base obsolete age stays active")

	# Legacy sp_patched migration without double-stacking +8 life
	st.own_products.append({
		"id": 803, "name": "旧档产品", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 76, "unit_cost": 100, "sell_price": 1200,
		"stock": 200, "age_months": 6, "bug_risk": 6, "hype": 50, "obsolete": false,
		"acquired_from_rival": false, "sp_patched": true, "focus_extra_life": 8,
		"last_patch_turn": st.turn_index - 10,
	})
	var pv_leg: Dictionary = V38StrategySim.sp_preview(st, _data, st.own_products[2])
	_assert(bool(pv_leg.get("eligible", false)) and String(pv_leg.get("version_label", "")).contains("V1.2"), "Legacy sp_patched=true migrates as sp_count=1 -> next preview V1.2")
	var sp_leg: Dictionary = V38StrategySim.release_service_pack(st, _data, 803)
	_assert(bool(sp_leg.get("ok", false)) and int((st.own_products[2] as Dictionary).get("sp_count", 0)) == 2, "Legacy product advances to sp_count=2")
	_assert(int((st.own_products[2] as Dictionary).get("sp_life_bonus", 0)) == 4, "Legacy product sp_life_bonus starts at 0 and gains +4 without double-stacking")

	# SaaS churn protection (last_patch_turn reset)
	st.year = 2015
	st.turn_index = (2015 - 1984) * 12
	st.own_products.append({
		"id": 804, "name": "云端SaaS", "category_id": 0, "kind": "software", "business_model": "saas",
		"version": 1, "weighted_score": 85, "unit_cost": 100, "sell_price": 1500,
		"stock": 0, "age_months": 20, "bug_risk": 4, "hype": 60, "obsolete": false,
		"acquired_from_rival": false, "last_patch_turn": st.turn_index - 22, "sp_count": 0, "sp_life_bonus": 0,
		"saas_cohorts": [{"subs": 100.0, "age": 1}], "saas_paying_subs": 100.0,
	})
	var sp_saas: Dictionary = V38StrategySim.release_service_pack(st, _data, 804)
	_assert(bool(sp_saas.get("ok", false)) and int((st.own_products[3] as Dictionary).get("last_patch_turn", -1)) == st.turn_index, "SP resets SaaS last_patch_turn to current turn_index, clearing >18m churn penalty")

	# sv_joint_signed via _launch_finished_project
	var st_sv: GameState = _new_game_at("tsinghua", "双城署名", 3811, 2005)
	_give_factory_and_node(st_sv, "na")
	var rng_sv := RandomNumberGenerator.new()
	rng_sv.seed = 42
	var proj_sv: Dictionary = {
		"name": "联合旗舰", "category_id": 18, "kind": "hardware", "version": 1,
		"budget_tier": 1, "rd_route": 1, "business_model": "buyout",
		"progress": 100.0, "bug_risk": 5, "sv_q_bonus": 4, "focus_alloc": [4, 3, 3],
	}
	var l_evs: Array = []
	var launched: Dictionary = OperationsSim._launch_finished_project(st_sv, _data, proj_sv, 75.0, 2, rng_sv, l_evs, false)
	_assert(bool(launched.get("sv_joint_signed", false)), "sv_q_bonus > 0 sets sv_joint_signed=true on launched product")
	launched["last_month_sold"] = 200
	var cap_na_joint: float = GlobalTradeSim._node_saturation_cap(st_sv, "na", launched)
	launched["sv_joint_signed"] = false
	var cap_na_plain: float = GlobalTradeSim._node_saturation_cap(st_sv, "na", launched)
	_assert(is_equal_approx(cap_na_joint, cap_na_plain * 1.10), "sv_joint_signed grants +10%% saturation cap on NA node (%.2f vs %.2f)" % [cap_na_joint, cap_na_plain * 1.10])


func _test_global_odm_contracts() -> void:
	print("--- 3. Testing Cross-Border Global ODM Contracts ---")
	var st: GameState = _new_game_at("heir", "智造代工", 3820, 1995)
	_assert(not V38StrategySim.odm_unlocked(st), "ODM locked before 1996")

	st.year = 1996
	st.month = 1
	st.turn_index = (1996 - 1984) * 12
	_assert(not V38StrategySim.odm_unlocked(st), "ODM locked in 1996 without factory or export node")

	_give_factory_and_node(st, "eu", true)
	_assert(V38StrategySim.odm_unlocked(st), "ODM unlocks in 1996 with factory + open export node")

	# Spawn deterministic offers filtered by open node ('eu'), hardware-only & active companies, clean naming
	var rng1 := RandomNumberGenerator.new()
	rng1.seed = 9001
	V38StrategySim.spawn_global_odm_contracts(st, _data, rng1)
	_assert(st.global_odm_offers.size() >= 1 and st.global_odm_offers.size() <= 2, "spawn_global_odm_contracts generates 1-2 offers")
	for off_v in st.global_odm_offers:
		var off: Dictionary = off_v as Dictionary
		_assert(String(off.get("node_id", "")) == "eu", "ODM offer node_id matches open export node 'eu' (got %s)" % String(off.get("node_id", "")))
		var nm_s: String = String(off.get("item_name", ""))
		_assert(not nm_s.contains("代工代工") and not nm_s.contains("代工线代工"), "ODM item_name has no duplicated suffix (%s)" % nm_s)

	# P0 Anti-Exploit: 2026 maxed ODM unit_margin stays realistic (<= 450, never quadratic 1500+)
	var st_26: GameState = _new_game_at("heir", "防通胀检验", 3824, 2026)
	_give_factory_and_node(st_26, "na")
	st_26.factory_yield_level = 3
	st_26.story_flags["v38_odm_priority"] = true
	var q_max: Dictionary = V38StrategySim.quote_odm_contract(st_26, {"id": 103, "name": "果园个人电脑", "node": "na", "tech_focus": 18, "era_products": [{"year": 2007, "name": "果园口袋智能手机"}]}, 2, 0.45, 6)
	var m_26: int = int(q_max.get("unit_margin", 0))
	_assert(m_26 >= 200 and m_26 <= 450, "2026 maxed ODM unit_margin stays bounded in [200, 450] (got %d)" % m_26)

	# P1 Buyer filter: liquidated (110/111 after 2002) & software firms (102/118/120) excluded, duplicate suffix cleaned for 112
	var co110: Dictionary = {"id": 110, "name": "星帆浏览器工场", "tech_focus": 17, "exit_note": "2002-09 清盘"}
	var co102: Dictionary = {"id": 102, "name": "雨城桌面软件", "tech_focus": 0}
	var co112: Dictionary = {"id": 112, "name": "海峡精密代工", "tech_focus": 15, "node": "jp_kr_tw", "era_products": [{"year": 1991, "name": "海峡主板代工线"}, {"year": 2010, "name": "海峡手机代工"}]}
	_assert(not V38StrategySim._is_hardware_odm_buyer(co110, _data, 2005), "Liquidated company excluded from ODM buyers")
	_assert(not V38StrategySim._is_hardware_odm_buyer(co102, _data, 2005), "Pure software company excluded from ODM buyers")
	_assert(V38StrategySim._is_hardware_odm_buyer(co112, _data, 2015), "Hardware ODM firm included")
	var q112: Dictionary = V38StrategySim.quote_odm_contract(st_26, co112, 1, 0.30, 4)
	_assert(String(q112.get("item_name", "")) == "海峡手机代工专线", "Company 112 item_name avoids duplicated '代工代工' (got %s)" % String(q112.get("item_name", "")))

	# Also verify open node 'na' + accept max 2 concurrent + capacity reservation & same-month guard & lab QC gate
	_give_factory_and_node(st, "na")
	st.global_odm_offers.clear()
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 9002
	V38StrategySim.spawn_global_odm_contracts(st, _data, rng2)
	_assert(st.global_odm_offers.size() == 2, "Spawns 2 ODM offers")
	var id0: int = int((st.global_odm_offers[0] as Dictionary).get("id", -1))
	var id1: int = int((st.global_odm_offers[1] as Dictionary).get("id", -1))
	# Force req_yield = 0 for clean acceptance test
	(st.global_odm_offers[0] as Dictionary)["req_yield"] = 0
	(st.global_odm_offers[1] as Dictionary)["req_yield"] = 0
	var tot_cap: int = EstateSim.total_factory_capacity(st)
	var u0: int = maxi(25, int(tot_cap * 0.25))
	(st.global_odm_offers[0] as Dictionary)["monthly_units"] = u0
	(st.global_odm_offers[1] as Dictionary)["monthly_units"] = u0
	# Verify 0 lab engineers blocks ODM acceptance
	var saved_staff: Array = st.staff.duplicate(true)
	st.staff.clear()
	_assert(not bool(V38StrategySim.accept_global_odm(st, id0).get("ok", true)), "0 lab engineers blocks ODM acceptance")
	st.staff = saved_staff
	# Verify same-month overscheduled factory blocks ODM acceptance
	st.factory_used_this_month = tot_cap - 5
	_assert(not bool(V38StrategySim.accept_global_odm(st, id0).get("ok", true)), "Same-month insufficient free capacity blocks ODM acceptance")
	st.factory_used_this_month = 0
	_assert(bool(V38StrategySim.accept_global_odm(st, id0).get("ok", false)), "Accept 1st ODM contract succeeds")
	_assert(FactorySim.odm_reserved_capacity(st) == u0 and FactorySim.available_capacity(st) == tot_cap - u0, "FactorySim.available_capacity deducts active ODM reservation")
	_assert(bool(V38StrategySim.accept_global_odm(st, id1).get("ok", false)), "Accept 2nd ODM contract succeeds")
	st.global_odm_offers.append({
		"id": 9999, "company_name": "第三买家", "node": "na", "req_yield": 0,
		"monthly_units": 30, "unit_margin": 100, "monthly_net": 3000, "penalty_fee": 800,
		"months_total": 3, "months_left": 3, "missed_months": 0,
	})
	_assert(not bool(V38StrategySim.accept_global_odm(st, 9999).get("ok", true)), "Max 2 concurrent ODM contracts enforced")

	# Case A: Month-T sufficient capacity settlement & completion
	var st_ok: GameState = _new_game_at("heir", "履约完成", 3821, 1996)
	_give_factory_and_node(st_ok, "eu")
	var cap_ok: int = EstateSim.total_factory_capacity(st_ok)
	st_ok.global_odm_active.append({
		"id": 5001, "company_name": "莱茵精密", "node": "eu", "req_yield": 0,
		"monthly_units": maxi(25, int(cap_ok * 0.25)), "unit_margin": 120,
		"monthly_net": maxi(25, int(cap_ok * 0.25)) * 120, "penalty_fee": 1000,
		"months_total": 2, "months_left": 2, "missed_months": 0,
	})
	var oem_before: int = st_ok.total_oem_profit
	var batches_before: int = st_ok.trade_settled_batches
	for _m in range(2):
		TurnEngine.advance_month(st_ok, _data)
		if not st_ok.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st_ok, int(st_ok.pending_era_event.get("neutral_idx", 0)), _data)
	_assert(st_ok.odm_contracts_completed == 1, "2-month ODM contract completes and increments odm_contracts_completed")
	_assert(st_ok.trade_settled_batches >= batches_before + 1, "ODM completion increments trade_settled_batches")
	_assert(st_ok.total_oem_profit > oem_before, "ODM monthly profit adds to total_oem_profit")
	_assert(st_ok.global_odm_active.is_empty(), "Completed ODM contract removed from global_odm_active")
	_assert(int(st_ok.last_turn_breakdown.get("other_cash_net", 999)) == 0, "other_cash_net == 0 after ODM settlement")

	# Case B: Overscheduled capacity in Month T BEFORE factory_used_this_month = 0 reset
	var st_short: GameState = _new_game_at("heir", "产能违约", 3822, 1996)
	_give_factory_and_node(st_short, "eu")
	var cap_s: int = EstateSim.total_factory_capacity(st_short)
	var need_u: int = maxi(40, int(cap_s * 0.40))
	st_short.global_odm_active.append({
		"id": 5002, "company_name": "慕尼黑工控", "node": "eu", "req_yield": 0,
		"monthly_units": need_u, "unit_margin": 120,
		"monthly_net": need_u * 120, "penalty_fee": 2500,
		"months_total": 4, "months_left": 4, "missed_months": 0,
	})
	# Consume capacity in Month T before advance_month!
	st_short.reset_month_ledger()
	st_short.factory_used_this_month = maxi(0, cap_s - 10)
	var sh_evs: Array = TurnEngine.advance_month(st_short, _data)
	if not st_short.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st_short, int(st_short.pending_era_event.get("neutral_idx", 0)), _data)
	var has_short_ev: bool = false
	for ev_v in sh_evs:
		if String((ev_v as Dictionary).get("type", "")) == "global_odm_shortage":
			has_short_ev = true
			break
	_assert(has_short_ev and st_short.global_odm_active.size() == 1 and int((st_short.global_odm_active[0] as Dictionary).get("missed_months", 0)) == 1, "Overscheduling Month-T factory capacity triggers ODM shortage BEFORE factory_used_this_month reset")
	_assert(int(st_short.last_turn_breakdown.get("other_cash_net", 999)) == 0, "ODM shortage penalty deducts cash AND operating_expense ledger (other_cash_net=%d)" % int(st_short.last_turn_breakdown.get("other_cash_net", 999)))

	# Exact -2 reputation check in isolation from unrelated milestone bonuses
	var st_rep_iso: GameState = _new_game_at("heir", "违约声望", 3823, 1996)
	_give_factory_and_node(st_rep_iso, "eu")
	st_rep_iso.reputation = 60
	st_rep_iso.factory_used_this_month = EstateSim.total_factory_capacity(st_rep_iso)
	st_rep_iso.global_odm_active.append({
		"id": 5003, "company_name": "声望扣减单", "node": "eu", "req_yield": 0,
		"monthly_units": 50, "unit_margin": 100, "monthly_net": 5000, "penalty_fee": 1000,
		"months_total": 3, "months_left": 3, "missed_months": 0,
	})
	var iso_evs: Array = []
	V38StrategySim.settle_monthly_odm_contracts(st_rep_iso, _data, iso_evs)
	_assert(st_rep_iso.reputation == 58, "ODM shortage penalizes reputation by -2 (60 -> %d)" % st_rep_iso.reputation)

	# Second consecutive shortage cancels contract
	st_short.factory_used_this_month = maxi(0, cap_s - 10)
	TurnEngine.advance_month(st_short, _data)
	if not st_short.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st_short, int(st_short.pending_era_event.get("neutral_idx", 0)), _data)
	_assert(st_short.global_odm_active.is_empty() and st_short.odm_contracts_completed == 0, "2 consecutive ODM shortages cancel contract without incrementing completed count")


func _check_copy_clean(txt: String) -> bool:
	if txt.contains("!") or txt.contains("！"):
		return false
	for term in BANNED_TRADEMARKS:
		if txt.contains(String(term)):
			return false
	return true


func _test_events_flags_and_achievements() -> void:
	print("--- 4. Testing 7 New Events, 6 set_flag Effects & 3 New Achievements ---")
	var expected_events: Dictionary = {
		"ev_v38_1991_shareware_boom": [1991, 4, ""],
		"ev_v38_1996_odm_window": [1996, 3, "v38_odm_factory"],
		"ev_v38_2004_oss_community": [2004, 4, ""],
		"ev_v38_2007_sp_lifecycle": [2007, 11, "v38_boardroom"],
		"ev_v38_2012_supply_ecosystem": [2012, 7, "v38_odm_factory"],
		"ev_v38_2017_edge_compute": [2017, 3, ""],
		"ev_v38_2023_copilot_era": [2023, 10, "v38_boardroom"],
	}
	var by_id: Dictionary = {}
	for ev_v in _data.era_events:
		var ev: Dictionary = ev_v as Dictionary
		by_id[String(ev.get("id", ""))] = ev

	for eid in expected_events.keys():
		var spec: Array = expected_events[eid] as Array
		_assert(by_id.has(eid), "events_milestones.json contains %s" % eid)
		if by_id.has(eid):
			var ev: Dictionary = by_id[eid] as Dictionary
			_assert(int(ev.get("year", 0)) == int(spec[0]) and int(ev.get("month", 0)) == int(spec[1]), "%s triggers on %d-%02d" % [eid, int(spec[0]), int(spec[1])])
			_assert(ev.has("neutral_idx"), "%s defines neutral_idx" % eid)
			var chs: Array = ev.get("choices", []) as Array
			_assert(chs.size() >= 2, "%s has >= 2 choices" % eid)
			if not String(spec[2]).is_empty():
				_assert(String(ev.get("art_key", "")) == String(spec[2]), "%s art_key == %s" % [eid, String(spec[2])])
			var text_ok: bool = _check_copy_clean(String(ev.get("title", ""))) and _check_copy_clean(String(ev.get("desc", "")))
			for ch_v in chs:
				var ch: Dictionary = ch_v as Dictionary
				text_ok = text_ok and _check_copy_clean(String(ch.get("label", ""))) and _check_copy_clean(String(ch.get("hint", "")))
			_assert(text_ok, "%s copy has zero ! and zero banned trademarks" % eid)

	# Trigger all 7 events on exact dates & apply option 0 to verify all 6 set_flag values
	var st_ev: GameState = TurnEngine.create_new_game(_data, "tsinghua", "历史事件验证", 3830, 1, "1984")
	st_ev.cash = 100000000
	for eid in expected_events.keys():
		var spec: Array = expected_events[eid] as Array
		st_ev.year = int(spec[0])
		st_ev.month = int(spec[1])
		st_ev.turn_index = (st_ev.year - 1984) * 12 + (st_ev.month - 1)
		st_ev.pending_era_event.clear()
		st_ev.deferred_era_ids.clear()
		var cevs: Array = []
		ProgressionSim.check_era_events(st_ev, _data, cevs)
		_assert(String(st_ev.pending_era_event.get("id", "")) == eid, "check_era_events surfaces %s on %d-%02d" % [eid, st_ev.year, st_ev.month])
		var ar: Dictionary = ProgressionSim.apply_era_choice(st_ev, 0, _data)
		_assert(bool(ar.get("ok", false)), "apply_era_choice(0) succeeds for %s" % eid)

	for flag_k in ["v38_odm_priority", "v38_oss_boost", "v38_free_sp_voucher", "v38_module_discount", "v38_edge_boost", "v38_copilot_saas"]:
		_assert(bool(st_ev.story_flags.get(flag_k, false)), "Option A sets story_flag '%s'" % flag_k)

	# Verify set_flag gameplay effects:
	# (a) v38_odm_priority: +10% unit_margin
	var st_flag: GameState = _new_game_at("heir", "旗标数值", 3831, 2015)
	_give_factory_and_node(st_flag, "eu")
	var r_a := RandomNumberGenerator.new()
	r_a.seed = 777
	V38StrategySim.spawn_global_odm_contracts(st_flag, _data, r_a)
	var m_base: int = int((st_flag.global_odm_offers[0] as Dictionary).get("unit_margin", 0))
	st_flag.global_odm_offers.clear()
	st_flag.story_flags["v38_odm_priority"] = true
	var r_b := RandomNumberGenerator.new()
	r_b.seed = 777
	V38StrategySim.spawn_global_odm_contracts(st_flag, _data, r_b)
	var m_prio: int = int((st_flag.global_odm_offers[0] as Dictionary).get("unit_margin", 0))
	_assert(m_prio > m_base, "v38_odm_priority boosts ODM unit_margin (%d > %d)" % [m_prio, m_base])

	# (b) v38_oss_boost: -8% software dev_cost & +10% tech tree speed
	var dev_plain: int = OperationsSim.estimate_project_cost(st_flag, _data, 0, 1, 1)
	st_flag.story_flags["v38_oss_boost"] = true
	var dev_oss: int = OperationsSim.estimate_project_cost(st_flag, _data, 0, 1, 1)
	_assert(dev_oss < dev_plain, "v38_oss_boost reduces software dev_cost (%d < %d)" % [dev_oss, dev_plain])
	st_flag.active_tech_projects.append({"id": "dos_kernel", "name": "内核", "total_months": 4, "remaining_months": 4, "progress": 0.0})
	var t_evs: Array = []
	OperationsSim.step_monthly_tech_projects(st_flag, t_evs)
	_assert(float((st_flag.active_tech_projects[0] as Dictionary).get("progress_acc", 0.0)) >= 0.09, "v38_oss_boost applies 1.10x to tech tree accumulator (rem=3, acc~0.10)")

	# (c) v38_module_discount: -8% factory yield upgrade cost & -5% hardware restock cost
	var y_plain: int = int(FactorySim.factory_yield_info(st_flag).get("next_cost", 0))
	var hw_prod: Dictionary = {"id": 880, "category_id": 18, "kind": "hardware", "weighted_score": 80, "base_price": 3000, "unit_cost": 1200}
	var rc_plain: int = int(OperationsSim.restock_unit_cost(st_flag, hw_prod).get("unit_cost", 0))
	st_flag.story_flags["v38_module_discount"] = true
	var y_disc: int = int(FactorySim.factory_yield_info(st_flag).get("next_cost", 0))
	var rc_disc: int = int(OperationsSim.restock_unit_cost(st_flag, hw_prod).get("unit_cost", 0))
	_assert(y_disc < y_plain, "v38_module_discount lowers factory yield upgrade cost (%d < %d)" % [y_disc, y_plain])
	_assert(rc_disc < rc_plain, "v38_module_discount lowers hardware restock_unit_cost (%d < %d)" % [rc_disc, rc_plain])

	# (d) v38_edge_boost: +12% R&D speed for cat_id in [5, 6, 20]
	var st_edge: GameState = _new_game_at("researcher", "端侧加速", 3832, 2018)
	st_edge.staff.append({"id": 9201, "name": "边端主程", "role": "software", "room": "lab", "tech_skill": 80, "biz_skill": 50, "loyalty": 85, "monthly_salary": 1000})
	var edge_proj: Dictionary = {"category_id": 20, "kind": "software", "rd_route": 1, "budget_tier": 1, "work_pace": 1, "total_months": 10, "progress": 0.0}
	var step_plain: float = float(OperationsSim.estimate_project_monthly_step(st_edge, _data, edge_proj).get("step_pct", 0.0))
	st_edge.story_flags["v38_edge_boost"] = true
	var step_edge: float = float(OperationsSim.estimate_project_monthly_step(st_edge, _data, edge_proj).get("step_pct", 0.0))
	_assert(step_plain > 0.0 and step_edge > step_plain * 1.10, "v38_edge_boost accelerates cat 20 R&D speed by ~12%% (%.2f vs %.2f)" % [step_edge, step_plain])

	# (e) v38_copilot_saas: -1.0pp SaaS monthly churn (floor 0.04)
	var st_cop: GameState = _new_game_at("tsinghua", "智能体留存", 3833, 2023)
	st_cop.own_products.append({
		"id": 890, "name": "智能体云", "category_id": 0, "kind": "software", "business_model": "saas",
		"version": 1, "weighted_score": 88, "unit_cost": 100, "sell_price": 2000, "stock": 0,
		"age_months": 5, "bug_risk": 2, "hype": 80, "obsolete": false, "last_patch_turn": st_cop.turn_index,
		"saas_cohorts": [{"subs": 1000.0, "age": 1}], "saas_paying_subs": 1000.0,
	})
	var m_e: Array = []
	MarketSim.settle_monthly_market(st_cop, _data, RandomNumberGenerator.new(), m_e)
	var subs_no_cop: float = float((st_cop.own_products[0] as Dictionary).get("saas_paying_subs", 0.0))
	(st_cop.own_products[0] as Dictionary)["saas_cohorts"] = [{"subs": 1000.0, "age": 1}]
	(st_cop.own_products[0] as Dictionary)["saas_paying_subs"] = 1000.0
	(st_cop.own_products[0] as Dictionary)["last_patch_turn"] = st_cop.turn_index
	st_cop.story_flags["v38_copilot_saas"] = true
	MarketSim.settle_monthly_market(st_cop, _data, RandomNumberGenerator.new(), m_e)
	var subs_cop: float = float((st_cop.own_products[0] as Dictionary).get("saas_paying_subs", 0.0))
	_assert(subs_cop > subs_no_cop, "v38_copilot_saas reduces SaaS monthly churn (subs retained %.2f > %.2f)" % [subs_cop, subs_no_cop])

	# 3 New Achievements (23 -> 26)
	_assert(ProfileStore.ACHIEVEMENTS.size() == 26, "ProfileStore.ACHIEVEMENTS has 26 entries (got %d)" % ProfileStore.ACHIEVEMENTS.size())
	var ach_ids: Dictionary = {}
	for a_v in ProfileStore.ACHIEVEMENTS:
		var a: Dictionary = a_v as Dictionary
		ach_ids[String(a.get("id", ""))] = a
	for nid in ["ach_service_master", "ach_global_odm_king", "ach_board_strategist"]:
		_assert(ach_ids.has(nid), "ProfileStore includes %s" % nid)
		_assert(PlatformBridge.STEAM_ACHIEVEMENT_MAP.has(nid), "PlatformBridge.STEAM_ACHIEVEMENT_MAP includes %s" % nid)
		if ach_ids.has(nid):
			var ad: Dictionary = ach_ids[nid] as Dictionary
			for k in ["riddle", "clue", "near", "epitaph"]:
				_assert(not String(ad.get(k, "")).is_empty() and _check_copy_clean(String(ad.get(k, ""))), "%s.%s non-empty and clean" % [nid, k])

	# 4-stage achievement_progress & unlock conditions
	var st_ach: GameState = TurnEngine.create_new_game(_data, "heir", "成就测试", 3834, 1, "2010")
	var prof_empty: Dictionary = {"achievements": {}, "completed_protags": {}}
	var p0: Dictionary = ProfileStore.achievement_progress(st_ach, _data, prof_empty)
	_assert(int((p0["ach_service_master"] as Dictionary).get("stage", -1)) == 0, "ach_service_master stage 0 at 0/5")
	st_ach.sp_releases_count = 2
	var p1: Dictionary = ProfileStore.achievement_progress(st_ach, _data, prof_empty)
	_assert(int((p1["ach_service_master"] as Dictionary).get("stage", -1)) == 1, "ach_service_master stage 1 at 2/5 (40%%)")
	st_ach.sp_releases_count = 4
	var p2: Dictionary = ProfileStore.achievement_progress(st_ach, _data, prof_empty)
	_assert(int((p2["ach_service_master"] as Dictionary).get("stage", -1)) == 2, "ach_service_master stage 2 at 4/5 (80%%)")
	st_ach.odm_contracts_completed = 1
	var po1: Dictionary = ProfileStore.achievement_progress(st_ach, _data, prof_empty)
	_assert(int((po1["ach_global_odm_king"] as Dictionary).get("stage", -1)) == 1, "ach_global_odm_king reaches stage 1 (clue) at 1/3")
	st_ach.odm_contracts_completed = 2
	var po2: Dictionary = ProfileStore.achievement_progress(st_ach, _data, prof_empty)
	_assert(int((po2["ach_global_odm_king"] as Dictionary).get("stage", -1)) == 2, "ach_global_odm_king reaches stage 2 (near) at 2/3")

	st_ach.sp_releases_count = 5
	st_ach.odm_contracts_completed = 3
	# Partial board_strategist (missing inst_trust >= 75) must NOT unlock yet
	st_ach.mandate_non_default_quarters = 4
	st_ach.profitable_streak_months = 12
	st_ach.inst_trust = 70
	var tmp_prof: String = "user://_tmp_v38_ach_test.cfg"
	if FileAccess.file_exists(ProjectSettings.globalize_path(tmp_prof)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_prof))
	ProfileStore.evaluate_run_achievements(st_ach, _data, {"score": 80, "grade": "S"}, tmp_prof)
	var umap1: Dictionary = ProfileStore.get_unlocked_map(tmp_prof)
	_assert(umap1.has("ach_service_master"), "ach_service_master unlocks at sp_releases_count >= 5")
	_assert(umap1.has("ach_global_odm_king"), "ach_global_odm_king unlocks at odm_contracts_completed >= 3")
	_assert(not umap1.has("ach_board_strategist"), "ach_board_strategist does NOT unlock when inst_trust < 75")

	st_ach.inst_trust = 75
	ProfileStore.evaluate_run_achievements(st_ach, _data, {"score": 80, "grade": "S"}, tmp_prof)
	var umap2: Dictionary = ProfileStore.get_unlocked_map(tmp_prof)
	_assert(umap2.has("ach_board_strategist"), "ach_board_strategist unlocks once all 3 conditions met")
	var p3: Dictionary = ProfileStore.achievement_progress(st_ach, _data, ProfileStore.load_profile(tmp_prof))
	_assert(int((p3["ach_board_strategist"] as Dictionary).get("stage", -1)) == 3, "Unlocked ach_board_strategist reports stage 3 (epitaph)")
	if FileAccess.file_exists(ProjectSettings.globalize_path(tmp_prof)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_prof))


func _test_save_roundtrip_and_compat() -> void:
	print("--- 5. Testing Save/Load Round-Trip & v3.7.0 Backward Compatibility ---")
	_assert(GameState.SAVE_VERSION == 4 and GameState.MIN_SAVE_VERSION == 3, "SAVE_VERSION=4 and MIN_SAVE_VERSION=3 preserved")
	var st: GameState = TurnEngine.create_new_game(_data, "speculator", "存档测试", 3840, 1, "2010")
	st.strategic_mandate = "global_blitz"
	st.mandate_locked_quarter = 2010 * 4 + 2
	st.mandate_non_default_quarters = 3
	st.profitable_streak_months = 9
	st.sp_releases_count = 4
	st.odm_contracts_completed = 2
	st.global_odm_offers = [{"id": 11, "node": "eu", "monthly_units": 50}]
	st.global_odm_active = [{"id": 12, "node": "na", "monthly_units": 60, "months_left": 3}]
	st.own_products.append({
		"id": 910, "name": "存盘产品", "category_id": 0, "sp_count": 2,
		"last_patch_turn": 120, "sp_life_bonus": 8, "sv_joint_signed": true,
	})
	var d: Dictionary = st.to_dict()
	var rt: GameState = GameState.from_dict(d)
	_assert(rt != null, "Round-trip from_dict succeeds")
	_assert(rt.strategic_mandate == "global_blitz", "strategic_mandate round-trips")
	_assert(rt.mandate_locked_quarter == 2010 * 4 + 2, "mandate_locked_quarter round-trips")
	_assert(rt.mandate_non_default_quarters == 3, "mandate_non_default_quarters round-trips")
	_assert(rt.profitable_streak_months == 9, "profitable_streak_months round-trips")
	_assert(rt.sp_releases_count == 4, "sp_releases_count round-trips")
	_assert(rt.odm_contracts_completed == 2, "odm_contracts_completed round-trips")
	_assert(rt.global_odm_offers.size() == 1 and rt.global_odm_active.size() == 1, "global_odm arrays round-trip")
	_assert(bool((rt.own_products[0] as Dictionary).get("sv_joint_signed", false)) and int((rt.own_products[0] as Dictionary).get("sp_life_bonus", 0)) == 8, "own_products v3.8 fields round-trip")

	# Mock v3.7.0 save (all v3.8 keys stripped)
	var v37_d: Dictionary = d.duplicate(true)
	for k in ["strategic_mandate", "mandate_locked_quarter", "mandate_non_default_quarters", "profitable_streak_months", "sp_releases_count", "global_odm_offers", "global_odm_active", "odm_contracts_completed"]:
		v37_d.erase(k)
	var rt37: GameState = GameState.from_dict(v37_d)
	_assert(rt37 != null and rt37.strategic_mandate == "balanced" and rt37.global_odm_active.is_empty() and rt37.sp_releases_count == 0, "v3.7.0 save restores cleanly with safe v3.8 defaults")

	# Invalid strategic_mandate falls back to 'balanced'
	var bad_d: Dictionary = d.duplicate(true)
	bad_d["strategic_mandate"] = "nonexistent_mandate_xyz"
	var rt_bad: GameState = GameState.from_dict(bad_d)
	_assert(rt_bad.strategic_mandate == "balanced", "Unknown strategic_mandate falls back to 'balanced'")


func _test_audit_regressions() -> void:
	print("--- 5b. Testing Deep-Audit Bug-Fix Regressions ---")
	# 1. StartFlowController.select_difficulty & no legacy hardcore cash cut
	var sf := StartFlowController.new()
	sf.select_difficulty("hardcore")
	_assert(sf.npc_difficulty == "hardcore" and not sf.hardcore_mode, "Audit #1: select_difficulty sets npc_difficulty without enabling legacy hardcore_mode")

	# 2. ProfileStore .old recovery when primary file missing
	var p_base: String = "user://audit_prof_rec_%d.cfg" % Time.get_ticks_msec()
	var abs_p: String = ProjectSettings.globalize_path(p_base)
	var abs_old: String = abs_p + ".old"
	var seed_prof: Dictionary = {"achievements": {"ach_first_million": {"unlocked_at": "1990-01"}}, "hall_of_fame": [], "completed_protags": {}, "runs_completed": 1}
	ProfileStore.save_profile(seed_prof, p_base)
	DirAccess.rename_absolute(abs_p, abs_old)
	var rec_prof: Dictionary = ProfileStore.load_profile(p_base)
	_assert((rec_prof.get("achievements", {}) as Dictionary).has("ach_first_million"), "Audit #6: ProfileStore.load_profile recovers backup .old file cleanly")
	for fp_rm in [abs_p, abs_old]:
		if FileAccess.file_exists(fp_rm):
			DirAccess.remove_absolute(fp_rm)

	# 3. Endless mode scenario completion helper (1984 -> 2027)
	var st_end: GameState = TurnEngine.create_new_game(_data, "tsinghua", "无尽通关测", 4101, 1, "1984")
	st_end.endless_mode = true
	st_end.completed_43_years = false
	st_end.hof_43y_recorded = true
	st_end.year = 2027
	st_end.month = 2
	_assert(st_end.has_completed_scenario(), "Audit #7: Endless mode past 2026 reports has_completed_scenario() == true")
	var sv_eo_d: Dictionary = st_end.to_dict()
	sv_eo_d["ever_owned_landmarks"] = {}
	sv_eo_d["owned_sites"] = [
		{"landmark_id": 100, "city": "sv", "mode": "owned", "role": "lab", "name": "车库"},
		{"landmark_id": 1, "city": "zgc", "mode": "owned", "role": "hq", "name": "中关村总部"},
	]
	var st_sv_eo: GameState = GameState.from_dict(sv_eo_d)
	_assert(st_sv_eo != null and st_sv_eo.ever_owned_landmarks.has("1") and not st_sv_eo.ever_owned_landmarks.has("100"), "Audit #7b: SV owned site does NOT leak into ever_owned_landmarks on load")

	# 4. Annual income tax includes Dec own_rev (hi-tech 15% vs 33%) + loss carryforward
	var st_tax: GameState = TurnEngine.create_new_game(_data, "heir", "税务测试", 4102, 1, "1984")
	st_tax.year = 2005
	st_tax.month = 12
	st_tax.turn_index = (2005 - 1984) * 12 + 11
	st_tax.cash = 2000000
	st_tax.total_own_products_launched = 2
	st_tax.tax_year_profit = 500000
	st_tax.tax_loss_buckets = [{"year": 2004, "loss": 100000}]
	st_tax.history = []
	for mi in range(11):
		st_tax.history.append({"year": 2005, "month": mi + 1, "own_rev": 0, "sales_revenue": 60000})
	st_tax.reset_month_ledger()
	st_tax.last_turn_breakdown = {"own_rev": 400000}
	st_tax.record_ledger("sales_revenue", 400000)
	var tax_evs: Array = []
	var cash_pre_tax: int = st_tax.cash
	var tax_res: Dictionary = TurnEngine._settle_annual_income_tax(st_tax, tax_evs)
	_assert(bool(tax_res.get("hitech", false)) and int(tax_res.get("taxable", 0)) == 400000 and int(tax_res.get("tax", 0)) == 60000 and st_tax.cash == cash_pre_tax - 60000, "Audit #11: Annual income tax includes Dec own_rev for 15%% hi-tech rate and deducts loss carryforward (res=%s)" % [str(tax_res)])

	# 5. VC buyback under overdraft (cash < 0 -> converts shortfall to debt, other_cash_net == 0)
	var st_vc: GameState = _new_game_at("tsinghua", "回购测试", 4103, 2006, 6)
	st_vc.cash = -50000
	st_vc.reset_month_ledger()
	st_vc.strategic_vc = {"id": "vc_pacific", "name": "太平洋资本", "status": "active", "buyback_amount": 600000, "equity_pct": 0.10, "due_turn": st_vc.turn_index}
	var debt_pre_vc: int = st_vc.debt
	var vc_res: Dictionary = CapitalShortSim.resolve_vc_buyback(st_vc, "buyback")
	_assert(bool(vc_res.get("ok", false)) and st_vc.cash == -50000 and st_vc.debt == debt_pre_vc + 600000 and int(st_vc.month_ledger.get("financing_out", -1)) == 0, "Audit #4: VC buyback under overdraft converts full shortfall to debt with 0 cash/ledger drift")

	# 6. GlobalTradeSim: digital same-turn/dom_gp==0 cap, hardware inventory conservation, rival pressure, wonder/late flags, withdraw guard
	var st_gt: GameState = _new_game_at("heir", "外贸守恒", 4104, 2018, 5)
	_give_factory_and_node(st_gt, "na")
	_give_factory_and_node(st_gt, "eu")
	_give_factory_and_node(st_gt, "sea")
	st_gt.own_products.append({"id": 701, "name": "零销软件", "category_id": 0, "kind": "software", "weighted_score": 88, "base_price": 2000, "sell_price": 2000, "unit_cost": 100, "stock": 500, "stock_cost": 0, "last_month_sold": 0, "last_month_gross_profit": 0, "total_sold": 0, "age_months": 1, "obsolete": false})
	var r_zero_gp: Dictionary = GlobalTradeSim.dispatch_shipment(st_gt, 701, "na", "digital", 40, false)
	_assert(not bool(r_zero_gp.get("ok", true)), "Audit #2: 0-ETA digital dispatch blocked when domestic monthly GP == 0")
	(st_gt.own_products[0] as Dictionary)["last_month_sold"] = 100
	(st_gt.own_products[0] as Dictionary)["last_month_gross_profit"] = 190000
	var r_dig1: Dictionary = GlobalTradeSim.dispatch_shipment(st_gt, 701, "na", "digital", 40, false)
	var r_dig2: Dictionary = GlobalTradeSim.dispatch_shipment(st_gt, 701, "na", "digital", 40, false)
	_assert(bool(r_dig1.get("ok", false)) and not bool(r_dig2.get("ok", true)), "Audit #2: 0-ETA digital dispatch allowed once per (prod, node) per turn")
	# Hardware saturation inventory conservation
	st_gt.own_products.append({"id": 702, "name": "饱和硬件", "category_id": 18, "kind": "hardware", "weighted_score": 88, "base_price": 3000, "sell_price": 3000, "unit_cost": 1000, "stock": 300, "stock_cost": 300000, "last_month_sold": 100, "last_month_gross_profit": 200000, "total_sold": 400, "age_months": 4, "obsolete": false})
	var q_hw_c: Dictionary = GlobalTradeSim.quote_all_lanes(st_gt, 702, "eu", 200)
	var ocean_q: Dictionary = (q_hw_c["lanes"] as Array)[0] as Dictionary
	var est_sold_hw: int = int(ocean_q["est_units_sold"])
	var disp_hw: Dictionary = GlobalTradeSim.dispatch_shipment(st_gt, 702, "eu", "ocean", 200, false)
	_assert(bool(disp_hw.get("ok", false)) and st_gt.trade_batches.size() == 1, "Audit #3: Hardware batch dispatched")
	var wd_blocked: Dictionary = IndustrySim.withdraw_overseas_market(st_gt, "eu")
	_assert(not bool(wd_blocked.get("ok", true)), "Audit #12: withdraw_overseas_market blocked while trade_batches in transit")
	var hw_b: Dictionary = st_gt.trade_batches[0] as Dictionary
	GlobalTradeSim._settle_single_batch(st_gt, hw_b, [])
	var hw_p: Dictionary = st_gt.own_products[1] as Dictionary
	_assert(int(hw_p["stock"]) == 300 - est_sold_hw and int(hw_p["stock_cost"]) == (300 - est_sold_hw) * 1000, "Audit #3: Unsold hardware returns to warehouse stock & stock_cost without destruction (stock=%d expected=%d)" % [int(hw_p["stock"]), 300 - est_sold_hw])
	_assert(GlobalTradeSim._overseas_rival_pressure_mult(st_gt, "na") < 1.0, "Audit #13a: _overseas_rival_pressure_mult matches overseas_companies node/found_year")
	var t_eu_pre: float = GlobalTradeSim.node_effective_tariff(st_gt, "eu", "ocean")
	st_gt.story_flags["late_eu_compliance"] = true
	_assert(GlobalTradeSim.node_effective_tariff(st_gt, "eu", "ocean") < t_eu_pre, "Audit #12: late_eu_compliance lowers EU effective tariff")

	# 7. MarketSim: SaaS MRR price cap, SaaS COGS, no_renew agency
	var st_mk: GameState = _new_game_at("tsinghua", "SaaS守恒", 4105, 2020, 4)
	st_mk.own_products.append({
		"id": 710, "name": "云协同", "category_id": 0, "kind": "software", "business_model": "saas",
		"version": 1, "weighted_score": 88, "unit_cost": 100, "base_price": 1000, "sell_price": 2500,
		"stock": 50, "stock_cost": 5000, "age_months": 14, "bug_risk": 2, "hype": 80, "obsolete": false,
		"last_patch_turn": st_mk.turn_index, "saas_cohorts": [], "saas_paying_subs": 200.0,
	})
	st_mk.agencies.append({"pid": 99901, "name": "停续代理", "category_id": 0, "vendor": "测试厂", "months_left": 1, "stock": 5, "cost": 100, "no_renew": true})
	var rn_blk: Dictionary = MarketSim.renew_agency(st_mk, _data, 99901)
	_assert(not bool(rn_blk.get("ok", true)), "Audit #13d: renew_agency rejects no_renew agency")
	st_mk.reset_month_ledger()
	var mk_evs: Array = []
	MarketSim.settle_monthly_market(st_mk, _data, RandomNumberGenerator.new(), mk_evs)
	var saas_p: Dictionary = st_mk.own_products[0] as Dictionary
	var max_mrr_exp: int = int(round(200.0 * 0.050 * 1000.0))
	_assert(int(saas_p.get("saas_mrr_last", 999999)) <= max_mrr_exp, "Audit #5a: SaaS MRR anchored to base_price (%d <= %d)" % [int(saas_p.get("saas_mrr_last", 0)), max_mrr_exp])
	_assert(int(st_mk.month_ledger.get("sales_cogs", 0)) > 0, "Audit #5b: SaaS store sales record consumed inventory COGS")

	# 8. TalentSim SV/expat raise + age>=62 guard + acquire_rival tenant/royalty cleanup
	var st_tl: GameState = _new_game_at("heir", "薪酬审计", 4106, 2015, 6)
	st_tl.cash = 50000000
	st_tl.sv_opened = true
	st_tl.staff.clear()
	var sv_m: Dictionary = {"id": 201, "name": "湾区架构师", "role": "software", "room": "lab", "tech_skill": 90, "biz_skill": 70, "loyalty": 70, "monthly_salary": 4000, "region": "sv", "sv_base_salary": 900, "sv_salary_mult": 1.0}
	var ex_m: Dictionary = {"id": 9801, "name": "外派老将", "role": "software", "room": "lab", "tech_skill": 85, "biz_skill": 70, "loyalty": 80, "monthly_salary": 5000, "region": "zgc", "expat_sv": true}
	st_tl.staff.append(sv_m)
	st_tl.staff.append(ex_m)
	var sv_eff0: int = TalentSim.effective_monthly_salary(st_tl, sv_m)
	var r_sv: Dictionary = TalentSim.raise_salary(st_tl, 201, 0.20)
	var sv_eff1: int = TalentSim.effective_monthly_salary(st_tl, sv_m)
	_assert(bool(r_sv.get("ok", false)) and sv_eff1 > sv_eff0 and int(r_sv.get("delta", 0)) == sv_eff1 - sv_eff0, "Audit #8: SV talent raise_salary increases effective_monthly_salary accurately (%d -> %d)" % [sv_eff0, sv_eff1])
	var ex_eff0: int = TalentSim.effective_monthly_salary(st_tl, ex_m)
	var ex_prev: Dictionary = TalentSim.salary_raise_preview(st_tl, ex_m, 0.20)
	var r_ex: Dictionary = TalentSim.raise_salary(st_tl, 9801, 0.20)
	var ex_eff1: int = TalentSim.effective_monthly_salary(st_tl, ex_m)
	_assert(bool(r_ex.get("ok", false)) and int(ex_prev.get("delta", -1)) == ex_eff1 - ex_eff0 and int(ex_prev.get("delta", 0)) > 0, "Audit #8: expat_sv raise preview delta matches real 1.15x payroll delta")
	var old_tid: int = -1
	for t_v in _data.talents:
		var td: Dictionary = t_v as Dictionary
		if TalentSim.current_talent_age(st_tl, td) >= 62 and int(td.get("appear_year", 1984)) <= st_tl.year:
			old_tid = int(td["id"])
			break
	if old_tid >= 0:
		var r_old_h: Dictionary = TalentSim.hire_talent(st_tl, _data, old_tid, "lab")
		_assert(not bool(r_old_h.get("ok", true)), "Audit #18: hire_talent rejects retired talent (age >= 62)")
	# acquire_rival clears tenants, pending_tenant_offers, active_patent_royalties
	if not st_tl.rivals.is_empty():
		var rv_t: Dictionary = st_tl.rivals[0] as Dictionary
		var rv_id: int = int(rv_t["id"])
		(st_tl.owned_sites[0] as Dictionary)["tenants"] = [{"rival_id": rv_id, "name": String(rv_t["name"]), "monthly_rent": 2000, "months_left": 10}]
		st_tl.pending_tenant_offers.append({"landmark_id": 0, "rival_id": rv_id, "monthly_rent": 2000, "expires_turn": st_tl.turn_index + 3})
		st_tl.active_patent_royalties.append({"product_id": 1, "rival_id": rv_id, "monthly_fee": 1000, "months_left": 6})
		st_tl.reputation = 95
		st_tl.cash = 900000000
		var acq_r: Dictionary = RivalrySim.acquire_rival(st_tl, _data, rv_id)
		_assert(bool(acq_r.get("ok", false)) and ((st_tl.owned_sites[0] as Dictionary).get("tenants", []) as Array).is_empty() and st_tl.pending_tenant_offers.is_empty() and st_tl.active_patent_royalties.is_empty(), "Audit #18: acquire_rival immediately purges tenants, tenant offers & patent royalties")

	# 9. Cliff pivot cancel, SV dev_cost, endless tender & standard_wars, SV half rent
	var st_misc: GameState = _new_game_at("tsinghua", "综合回归", 4107, 2002, 4)
	st_misc.cliff_decisions["0"] = {"choice": 1, "successor_id": 17, "old_best_q": 85, "resolved": false, "inherit_consumed": true}
	st_misc.active_projects.append({"id": 501, "name": "转轨测试", "category_id": 17, "cliff_pivot": true, "budget": 50000, "progress": 20.0})
	OperationsSim.cancel_project(st_misc, 501)
	_assert(not bool((st_misc.cliff_decisions["0"] as Dictionary).get("inherit_consumed", true)), "Audit #13f: cancel_project resets cliff_decisions inherit_consumed to false")
	var bp_a: Dictionary = SiliconValleySim.estimate_blueprint_cost(st_misc, _data, 0)
	var bp_b: Dictionary = SiliconValleySim.estimate_blueprint_cost(st_misc, _data, 16)
	_assert(int(bp_a.get("cost", 0)) != int(bp_b.get("cost", 0)), "Audit #13b: SiliconValleySim.estimate_blueprint_cost reads category dev_cost instead of flat 36000")
	_assert(not DomesticSimExt.pick_tender_for_date(_data, 2028, 4).is_empty(), "Audit #13c: pick_tender_for_date returns tenders in endless mode (2028)")
	st_misc.owned_sites.append({"landmark_id": 101, "city": "sv", "mode": "rent", "role": "lab", "monthly_rent": 10000, "staff_capacity": 20})
	var r_full: int = EstateSim.total_monthly_rent(st_misc)
	st_misc.story_flags["bubble_sv_rent_half_until"] = st_misc.turn_index + 24
	var r_half: int = EstateSim.total_monthly_rent(st_misc)
	_assert(r_half == r_full - 5000, "Audit #13e: bubble_sv_rent_half_until halves SV landmark 101 rent (%d vs %d)" % [r_half, r_full])

	# 10. V38StrategyWidgets.reset_view_state & IPO venue tag parity
	V38StrategyWidgets._pending_confirm_mandate = "global_blitz"
	V38StrategyWidgets.reset_view_state()
	_assert(V38StrategyWidgets._pending_confirm_mandate.is_empty(), "Audit #14: V38StrategyWidgets.reset_view_state clears pending confirmation")
	var st_sec: GameState = _new_game_at("heir", "增发测试", 4108, 2012, 5)
	st_sec.ipo_completed = true
	st_sec.listing_venue = "zgc"
	st_sec.reputation = 80
	st_sec.stocks.append({"id": 999, "name": "增发测试", "code": "ZGC8888", "price": 50.0, "base_price": 40.0, "held_shares": 0})
	var sec_res: Dictionary = StockSim.execute_secondary_offering(st_sec, _data)
	_assert(bool(sec_res.get("ok", false)) and not sec_res.has("ipo_venue"), "Audit #10: execute_secondary_offering does NOT set ipo_venue")

	# 11. Commercial tower tenant slots scaling, era rental yield balance & strict anti-arbitrage ceiling
	var lm_8f: Dictionary = _data.landmarks_by_id.get(1, {})
	var lm_20f: Dictionary = _data.landmarks_by_id.get(4, {})
	var lm_26f: Dictionary = _data.landmarks_by_id.get(12, {})
	var lm_30f: Dictionary = _data.landmarks_by_id.get(35, {})
	_assert(EstateSim.max_tenant_slots(lm_8f, 1) == 3 and EstateSim.max_tenant_slots(lm_8f, 3) == 4 and EstateSim.max_tenant_slots(lm_8f, 5) == 5,
		"Tenant slots 8F scales 3 -> 4 (Lv.3) -> 5 (Lv.5)")
	_assert(EstateSim.max_tenant_slots(lm_20f, 1) == 6 and EstateSim.max_tenant_slots(lm_20f, 3) == 7 and EstateSim.max_tenant_slots(lm_20f, 5) == 8,
		"Tenant slots 20F scales 6 -> 7 (Lv.3) -> 8 (Lv.5)")
	_assert(EstateSim.max_tenant_slots(lm_26f, 1) == 8 and EstateSim.max_tenant_slots(lm_26f, 5) == 10,
		"Tenant slots 26F scales 8 -> 10 (Lv.5)")
	_assert(EstateSim.max_tenant_slots(lm_30f, 1) == 10 and EstateSim.max_tenant_slots(lm_30f, 5) == 12,
		"Tenant slots 30F scales 10 -> 12 (Lv.5)")
	# Anti-arbitrage invariant across all ZGC landmarks x eras x Lv.1..Lv.5: net cash yield < 6.12%/yr min loan floor
	var max_net_yield: float = 0.0
	for lm_v in _data.landmarks:
		var lm_d: Dictionary = lm_v as Dictionary
		for yr_chk in [1984, 1995, 2005, 2015, 2024]:
			var val_chk: int = EstateSim.site_market_value(lm_d, "owned", yr_chk, 6)
			for lv_chk in [1, 2, 5]:
				var est_chk: Dictionary = EstateSim.estimated_full_rental_income(lm_d, yr_chk, lv_chk, 6)
				var gross_yr: float = float(int(est_chk["full_total"]) * 12) / float(maxi(1, val_chk))
				var net_yr: float = gross_yr - 0.004 # minimum first-2-site holding cost 0.4%/yr
				if net_yr > max_net_yield:
					max_net_yield = net_yr
	_assert(max_net_yield < 0.0612 and max_net_yield >= 0.045 and max_net_yield <= 0.047,
		"Commercial tower full-occupancy net cash yield stays rewarding yet strictly below min bank loan 6.12%% (peak=%.2f%%)" % (max_net_yield * 100.0))
	# Era convergence: 1984 yield > 2024 yield & batch fill_available_npc_tenants + Lv.3 upgrade unlock
	var y_1984: float = float(EstateSim.estimated_full_rental_income(lm_20f, 1984, 2, 6)["annual_yield_pct"])
	var y_2024: float = float(EstateSim.estimated_full_rental_income(lm_20f, 2024, 2, 6)["annual_yield_pct"])
	_assert(y_1984 > y_2024 and is_equal_approx(y_1984, 4.2) and is_equal_approx(y_2024, 3.2),
		"Commercial rent yield converges across eras (1984=%.1f%% > 2024=%.1f%%)" % [y_1984, y_2024])
	var st_tn: GameState = _new_game_at("heir", "招商测试", 4109, 1996, 6)
	st_tn.cash = 100000000
	var buy_4: Dictionary = EstateSim.buy_landmark(st_tn, _data, 4, "hq")
	var fill_r: Dictionary = EstateSim.fill_available_npc_tenants(st_tn, _data, 4)
	var site_4: Dictionary = EstateSim.get_site_by_landmark(st_tn, 4)
	_assert(bool(buy_4.get("ok", false)) and bool(fill_r.get("ok", false)) and (site_4.get("tenants", []) as Array).size() == 6,
		"Batch fill_available_npc_tenants fills all 6 Lv.2 slots on 20F tower")
	var rent_lv2: int = EstateSim.npc_tenant_monthly_rent(lm_20f, 1996, 0, 2, 6)
	var up_4: Dictionary = EstateSim.upgrade_site(st_tn, 4, _data)
	var fill_r2: Dictionary = EstateSim.fill_available_npc_tenants(st_tn, _data, 4)
	_assert(bool(up_4.get("ok", false)) and bool(fill_r2.get("ok", false)) and (site_4.get("tenants", []) as Array).size() == 7,
		"Upgrading 20F tower Lv.2->Lv.3 unlocks 7th tenant slot and allows immediate leasing")
	_assert(EstateSim.total_owned_rental_income(st_tn, _data) > EstateSim.owned_site_monthly_rental_income(lm_20f, "owned", 1996, 6) * 2,
		"Full-occupancy 20F tower generates >2x passive base rent (unit_lv2=%d)" % rent_lv2)

	# 12. Property mortgage loan, redemption, sale payoff, repay_debt sync & anti-arbitrage rate floor
	var st_mg: GameState = _new_game_at("heir", "抵押融资测试", 4110, 1992, 5)
	st_mg.cash = 60000000
	EstateSim.buy_landmark(st_mg, _data, 4, "hq")
	EstateSim.buy_landmark(st_mg, _data, 7, "store")
	var mq0: Dictionary = EstateSim.mortgage_quote(st_mg, _data, 4)
	var bank_r0: float = StockSim.effective_bank_loan_monthly_rate(st_mg)
	_assert(bool(mq0.get("can_mortgage", false)) and int(mq0.get("max_loan", 0)) > 0 and float(mq0.get("monthly_rate", 1.0)) < bank_r0 and float(mq0.get("monthly_rate", 0.0)) >= 0.0055,
		"Mortgage quote offers discounted rate below bank loan yet >= 0.55%%/mo anti-arbitrage floor")
	var cash_b_mg: int = st_mg.cash
	var mr0: Dictionary = EstateSim.mortgage_owned_site(st_mg, _data, 4)
	var loaned_4: int = int(mr0.get("amount", 0))
	var s4_mg: Dictionary = EstateSim.get_site_by_landmark(st_mg, 4)
	_assert(bool(mr0.get("ok", false)) and st_mg.cash == cash_b_mg + loaned_4 and st_mg.debt == loaned_4 and int(s4_mg.get("mortgage_debt", 0)) == loaned_4,
		"Mortgage loan credits cash, adds to state.debt & records site mortgage_debt")
	var mr_dup: Dictionary = EstateSim.mortgage_owned_site(st_mg, _data, 4)
	_assert(not bool(mr_dup.get("ok", true)), "Cannot double-mortgage an already mortgaged building")
	# Redeeming mortgage clears lien and restores debt=0
	var red_r: Dictionary = EstateSim.redeem_site_mortgage(st_mg, 4)
	_assert(bool(red_r.get("ok", false)) and st_mg.debt == 0 and int(s4_mg.get("mortgage_debt", 0)) == 0,
		"Redeeming mortgage clears site lien and reduces state.debt to 0")
	# Selling mortgaged building auto-clears mortgage from sale proceeds
	var mr7: Dictionary = EstateSim.mortgage_owned_site(st_mg, _data, 7)
	var loaned_7: int = int(mr7.get("amount", 0))
	var cash_b_sell: int = st_mg.cash
	var sell7: Dictionary = EstateSim.sell_owned_site(st_mg, _data, 7)
	_assert(bool(sell7.get("ok", false)) and int(sell7.get("mortgage_cleared", 0)) == loaned_7 and st_mg.debt == 0 and st_mg.cash == cash_b_sell + int(sell7.get("payout", 0)),
		"Selling mortgaged building automatically deducts mortgage principal from proceeds and zeroes debt")
	# General TurnEngine.repay_debt syncs site mortgage_debt down when total debt is paid off
	EstateSim.mortgage_owned_site(st_mg, _data, 4)
	TurnEngine.repay_debt(st_mg, st_mg.debt)
	_assert(st_mg.debt == 0 and int(s4_mg.get("mortgage_debt", 0)) == 0,
		"Paying off debt via TurnEngine.repay_debt automatically releases site mortgage lien")
	# no_loan challenge & extreme easy+comeback+CFO rate floor >= 0.55%/mo
	var st_nl: GameState = _new_game_at("comeback", "零借贷抵押", 4111, 1992, 5)
	st_nl.npc_difficulty = "easy"
	_assert(EstateSim.mortgage_monthly_rate(st_nl) >= 0.0055, "Mortgage rate floor >= 0.55%%/mo even for easy+comeback")
	st_nl.challenge_mode = "no_loan"
	st_nl.cash = 40000000
	EstateSim.buy_landmark(st_nl, _data, 4, "hq")
	_assert(not bool(EstateSim.mortgage_owned_site(st_nl, _data, 4).get("ok", true)), "no_loan challenge blocks property mortgage")

	# 13. Iterative V2/V3 R&D base duration discount, preview init progress & exact launch ETA alignment
	var cat_0: Dictionary = _data.categories_by_id.get(0, {})
	var cat_15: Dictionary = _data.categories_by_id.get(15, {})
	var m_v1_0: int = OperationsSim.effective_base_dev_months(cat_0, 1, false)
	var m_v2_0: int = OperationsSim.effective_base_dev_months(cat_0, 2, true)
	var m_v1_15: int = OperationsSim.effective_base_dev_months(cat_15, 1, false)
	var m_v2_15: int = OperationsSim.effective_base_dev_months(cat_15, 2, true)
	var m_v3_15: int = OperationsSim.effective_base_dev_months(cat_15, 3, true)
	_assert(m_v1_0 >= 6 and m_v2_0 < m_v1_0 and m_v2_0 >= 4, "Iterative V2 shortens software base dev months (%d -> %d)" % [m_v1_0, m_v2_0])
	_assert(m_v3_15 < m_v2_15 and m_v2_15 < m_v1_15 and m_v3_15 >= 4, "Heavy category shortens progressively V1=%d -> V2=%d -> V3=%d" % [m_v1_15, m_v2_15, m_v3_15])
	var st_it: GameState = _new_game_at("researcher", "迭代工期测试", 4112, 1990, 3)
	st_it.cash = 5000000
	var it_cands: Array = TalentSim.available_candidates(st_it, _data)
	if not it_cands.is_empty():
		TalentSim.hire_talent(st_it, _data, int((it_cands[0] as Dictionary)["id"]), "lab")
	st_it.category_max_version["0"] = 2
	st_it.sv_blueprints.append({"category_id": 0, "ready": true, "init_progress_bonus": 15, "quality_cap_bonus": 3})
	var pred_it: Dictionary = OperationsSim.predecessor_preview(st_it, 0)
	var prev_prog: float = OperationsSim.preview_project_init_progress(st_it, 0, pred_it)
	_assert(is_equal_approx(prev_prog, 35.0), "Preview init progress includes V3 (+20%%) + ready SV blueprint (+15%%) = 35%% (got %.1f%%)" % prev_prog)
	var preview_proj: Dictionary = {
		"category_id": 0, "kind": String(cat_0.get("kind", "software")), "version": int(pred_it["next_version"]),
		"progress": prev_prog, "total_months": OperationsSim.effective_base_dev_months(cat_0, int(pred_it["next_version"]), true),
		"budget_tier": 1, "rd_route": 1, "work_pace": 1, "is_priority": true, "cliff_pivot": false,
	}
	var eta_before_start: Dictionary = OperationsSim.estimate_project_monthly_step(st_it, _data, preview_proj, 1)
	var sp_v3: Dictionary = OperationsSim.start_project(st_it, _data, 0, "迭代V3", [5, 5, 4])
	_assert(bool(sp_v3.get("ok", false)) and int(sp_v3.get("est_months", -1)) == int(eta_before_start.get("months_left", -2)),
		"start_project est_months (%s) matches pre-launch ETA preview (%s)" % [str(sp_v3.get("est_months", -1)), str(eta_before_start.get("months_left", -2))])
	_assert(String(sp_v3.get("msg", "")).find(String(sp_v3.get("est_launch_date", "NONE"))) >= 0 and int((sp_v3["project"] as Dictionary).get("total_months", 99)) == OperationsSim.effective_base_dev_months(cat_0, 3, true),
		"start_project toast displays exact calculated launch date and stores discounted V3 total_months")

	# 14. Content & Numerical Deep Audit (1..14) regressions
	# (a) Wonders 80% book value in net_worth + SSS pillar
	var st_wd: GameState = _new_game_at("heir", "奇观保值测试", 4120, 2022, 6)
	st_wd.cash = 500000000
	st_wd.reputation = 90
	var nw_pre_wd: int = st_wd.net_worth(_data)
	var bw_hq: Dictionary = IndustrySim.build_wonder(st_wd, _data, "global_hq")
	var hq_cost: int = int(bw_hq.get("cost", 0))
	_assert(bool(bw_hq.get("ok", false)) and IndustrySim.wonders_book_value(st_wd) == int(round(float(hq_cost) * 0.80 / 100000.0)) * 100000,
		"Wonder book value retains 80% of replacement cost in asset_breakdown")
	_assert(nw_pre_wd - st_wd.net_worth(_data) <= int(round(float(hq_cost) * 0.25)),
		"Building global_hq loses only ~20% CAPEX friction instead of 100% net worth drop")

	# (b) cat 10 & cat 13 evolve after sunset_month (open for modern routers & NVMe SSD R&D)
	var st_mod_hw: GameState = _new_game_at("researcher", "现代存储路由", 4121, 2021, 5)
	var open_cids: Array = []
	for oc in OperationsSim.rd_open_categories(st_mod_hw, _data):
		open_cids.append(int((oc as Dictionary)["id"]))
	_assert(open_cids.has(10) and open_cids.has(13) and not open_cids.has(11) and not open_cids.has(12),
		"2021 rd_open_categories keeps reborn cat 10/13 open while legacy cat 11/12 stay retired")

	# (c) GlobalTradeSim autopilot picks highest est_net product/node (NA flagship over HK old product)
	var st_ap: GameState = _new_game_at("heir", "智能排船排序", 4122, 2018, 10)
	st_ap.cash = 50000000
	st_ap.trade_autopilot_tier = 1
	for nid_ap in ["hk_sz", "jp_kr_tw", "eu", "na"]:
		var nd_ap: Dictionary = GlobalTradeSim.ensure_nodes(st_ap)[nid_ap] as Dictionary
		nd_ap["export_open"] = true
		nd_ap["tier"] = "brand"
	st_ap.own_products.clear()
	st_ap.own_products.append({"id": 910, "name": "旧小工具", "category_id": 3, "kind": "software", "weighted_score": 74, "unit_cost": 120, "base_price": 1800, "sell_price": 1800, "stock": 800, "last_month_sold": 320, "total_sold": 1200, "last_month_gross_profit": 450000, "age_months": 30, "obsolete": false})
	st_ap.own_products.append({"id": 911, "name": "旗舰云底座", "category_id": 19, "kind": "software", "weighted_score": 92, "unit_cost": 180, "base_price": 5200, "sell_price": 5200, "stock": 800, "last_month_sold": 380, "total_sold": 1140, "last_month_gross_profit": 1850000, "age_months": 2, "obsolete": false})
	var ap_evs: Array = []
	var ap_rng := RandomNumberGenerator.new()
	ap_rng.seed = 4122
	GlobalTradeSim.step_monthly(st_ap, _data, ap_rng, ap_evs)
	var dig_keys: Dictionary = st_ap.story_flags.get("trade_turn_digital_keys", {}) as Dictionary
	_assert(dig_keys.has("911:na"), "Trade autopilot prioritizes highest-profit flagship product 911 to North America over oldest product/HK")

	# (d) SV Palo Alto 4m blueprint & sv_compiler_os +2 software cap & SV fair salary fx
	var st_sv_b: GameState = _new_game_at("tsinghua", "硅谷蓝图校验", 4123, 2002, 6)
	st_sv_b.cash = 30000000
	SiliconValleySim.open_silicon_valley(st_sv_b, _data, "garage")
	var bp_palo: Dictionary = SiliconValleySim.estimate_blueprint_cost(st_sv_b, _data, 0)
	st_sv_b.rd_tech_platforms.append("sv_compiler_os")
	var bp_comp: Dictionary = SiliconValleySim.estimate_blueprint_cost(st_sv_b, _data, 0)
	_assert(int(bp_palo["months"]) <= 4 and int(bp_comp["quality_cap_bonus"]) >= int(bp_palo["quality_cap_bonus"]) + 2,
		"Palo Alto shortens SV blueprint to <=4m (%d) and sv_compiler_os adds +2 software cap (%d -> %d)" % [int(bp_palo["months"]), int(bp_palo["quality_cap_bonus"]), int(bp_comp["quality_cap_bonus"])])
	var sv_emp := {"name": "湾区工程师", "city": "sv", "region": "sv", "tech_skill": 85, "biz_skill": 70, "sv_base_salary": 650}
	var zgc_emp := {"name": "海淀工程师", "city": "zgc", "region": "zgc", "tech_skill": 85, "biz_skill": 70}
	_assert(TalentSim.expected_fair_salary(st_sv_b, sv_emp) > TalentSim.expected_fair_salary(st_sv_b, zgc_emp) * 2,
		"SV staff expected_fair_salary reflects sv_wage_conv USD multiplier")

	# (e) Overseas ODM buyer pool covers all 6 nodes & 0 April/October domestic tender gaps 1990-2026
	for nid_odm in ["hk_sz", "jp_kr_tw", "sea", "latam_me", "eu", "na"]:
		var st_odm_n: GameState = _new_game_at("heir", "代工覆盖_" + nid_odm, 4124, 2012, 6)
		_give_factory_and_node(st_odm_n, nid_odm)
		var r_odm_n := RandomNumberGenerator.new()
		r_odm_n.seed = 4124
		V38StrategySim.spawn_global_odm_contracts(st_odm_n, _data, r_odm_n)
		_assert(not st_odm_n.global_odm_offers.is_empty(), "Global ODM spawns valid hardware buyer offer for node '%s'" % nid_odm)
	var tender_gaps: int = 0
	for yr_t in range(1990, 2027):
		if DomesticSimExt.pick_tender_for_date(_data, yr_t, 4).is_empty() or DomesticSimExt.pick_tender_for_date(_data, yr_t, 10).is_empty():
			tender_gaps += 1
	_assert(tender_gaps == 0, "Zero April/October domestic tender calendar gaps across 1990-2026 (gaps=%d)" % tender_gaps)

	# (f) Short-scenario score calibration & multi-scenario milestone threshold scaling
	var st_2010_ms: GameState = TurnEngine.create_new_game(_data, "speculator", "千禧起步", 4125, 1, "2010")
	var ms_evs: Array = []
	ProgressionSim.check_milestones(st_2010_ms, _data, ms_evs)
	_assert(not st_2010_ms.achieved_milestones.has("ms_million_club"), "2010 scenario (start NW ~5M) does not auto-unlock 1984 1M milestone on turn 1")
	_assert(ProgressionSim.net_worth_absolute_score(80000000, 2010) > ProgressionSim.net_worth_absolute_score(80000000, 2026),
		"1995-2010 short scenario scales 2010 purchasing-power net worth score above unscaled 2026 bar")
	_assert(ProgressionSim.own_rd_score(10, 8, 192) > ProgressionSim.own_rd_score(10, 8, 516),
		"Short scenario scales R&D output density fairly vs 516-month full campaign")


func _check_ui_panel(panels: GamePanels, key: String, tab: int, touch_mode: bool, label: String) -> void:
	var shell: Control = panels._modal_card
	var scroll: ScrollContainer = panels._modal_scroll
	var body: Control = panels._modal_body
	var vp_size: Vector2 = panels.get_viewport_rect().size
	var safe: Rect2 = Rect2(Vector2.ZERO, vp_size)
	if touch_mode:
		var inset := Vector2(SAFE_INSETS.x, SAFE_INSETS.y)
		safe = Rect2(inset, vp_size - inset - Vector2(SAFE_INSETS.z, SAFE_INSETS.w))
		safe.size.y -= maxf(0.0, -panels._modal_center.offset_bottom - SAFE_INSETS.w)
	var card: Rect2 = shell.get_global_rect()
	_assert(shell.is_visible_in_tree() and safe.grow(1.5).encloses(card), "%s %s/%d card %s fits inside safe %s" % [label, key, tab, card, safe])
	var vbar := scroll.get_v_scroll_bar()
	var avail_w: float = scroll.size.x - (vbar.size.x if vbar.visible else 0.0)
	_assert(body.size.x <= avail_w + 1.5, "%s %s/%d body width %.1f <= scroll %.1f" % [label, key, tab, body.size.x, avail_w])

	# Single ScrollContainer discipline (excluding master-detail factory split) & no HSlider/SpinBox inside scrolls
	if key != "factory":
		var nested_scrolls: Array = body.find_children("*", "ScrollContainer", true, false)
		_assert(nested_scrolls.is_empty(), "%s %s/%d has no nested ScrollContainer inside _modal_body (got %d)" % [label, key, tab, nested_scrolls.size()])
	var sliders: Array = scroll.find_children("*", "HSlider", true, false)
	var spins: Array = scroll.find_children("*", "SpinBox", true, false)
	_assert(sliders.is_empty() and spins.is_empty(), "%s %s/%d has zero HSlider/SpinBox inside scroll" % [label, key, tab])

	# Touch target >= 44dp & font floor >= 12px
	if touch_mode:
		for node in shell.find_children("*", "BaseButton", true, false):
			var btn := node as BaseButton
			if not btn.is_visible_in_tree() or btn.disabled:
				continue
			if btn is Button and not UiWidgets._is_touch_exempt(btn, shell):
				_assert(btn.size.y >= 44.0 and btn.size.x >= 44.0, "%s %s/%d button '%s' touch target >= 44dp (got %s)" % [label, key, tab, (btn as Button).text.left(14), btn.size])
	for lbl_v in body.find_children("*", "Label", true, false):
		var lbl := lbl_v as Label
		if lbl.is_visible_in_tree() and lbl.has_theme_font_size_override("font_size"):
			_assert(lbl.get_theme_font_size("font_size") >= 12, "%s %s/%d label font_size >= 12 (got %d)" % [label, key, tab, lbl.get_theme_font_size("font_size")])


func _test_art_3d_and_responsive_ui() -> void:
	print("--- 6. Testing Art Assets, 3D Maquette, perf-baseline & Responsive Desktop/Mobile UI ---")
	# 7 SVG icons
	for ik in ["mandate_balanced", "mandate_cash", "mandate_rd", "mandate_global", "mandate_capital", "sp_patch", "odm_export"]:
		var tex: Texture2D = ThemeFactory.get_v38_icon(ik)
		_assert(tex != null and tex.get_width() > 0, "ThemeFactory.get_v38_icon('%s') loads non-null Texture2D" % ik)

	# 2 PNG banners
	for bk in ["v38_boardroom", "v38_odm_factory"]:
		var btex: Texture2D = ThemeFactory.get_era_banner_tex(2000, bk)
		_assert(btex != null and btex.get_width() >= 1120 and btex.get_height() >= 450, "ThemeFactory.get_era_banner_tex(2000, '%s') loads 1120x450 banner" % bk)

	# ThemeFactory semantic tokens & GameFeelConfig constants
	_assert(ThemeFactory.COL_MANDATE_BG.a > 0.0 and ThemeFactory.COL_ODM_ACCENT.a > 0.0 and ThemeFactory.COL_SP_BADGE_BG.a > 0.0, "ThemeFactory exposes v3.8 semantic color tokens")
	_assert(GameFeelConfig.SP_FLASH_DURATION > 0.0 and GameFeelConfig.MANDATE_PULSE_DURATION > 0.0, "GameFeelConfig defines SP_FLASH_DURATION & MANDATE_PULSE_DURATION")

	# Zero raw hex in ui/panels/v38/*.gd
	var v38_dir := DirAccess.open("res://ui/panels/v38")
	_assert(v38_dir != null, "res://ui/panels/v38 directory exists")
	if v38_dir != null:
		v38_dir.list_dir_begin()
		var fn := v38_dir.get_next()
		while not fn.is_empty():
			if fn.ends_with(".gd"):
				var f := FileAccess.open("res://ui/panels/v38/" + fn, FileAccess.READ)
				if f != null:
					var src := f.get_as_text()
					f.close()
					_assert(not src.contains("Color(\"#") and not src.contains("Color('#"), "Zero raw hex Color literals in ui/panels/v38/" + fn)
			fn = v38_dir.get_next()
		v38_dir.list_dir_end()

	# perf-baseline.json version == 4.0.0 & budgets intact
	var pb_f := FileAccess.open("res://perf-baseline.json", FileAccess.READ)
	_assert(pb_f != null, "res://perf-baseline.json readable")
	if pb_f != null:
		var pb: Variant = JSON.parse_string(pb_f.get_as_text())
		pb_f.close()
		_assert(pb is Dictionary and String((pb as Dictionary).get("version", "")) == "4.0.0", "perf-baseline.json version == 4.0.0")
		var bud: Dictionary = (pb as Dictionary).get("budgets", {}) as Dictionary
		_assert(int(bud.get("max_3d_multimesh_batches", 999)) <= 80 and int(bud.get("max_labels_draws_in_probe", 999)) <= 32 and int(bud.get("max_office_static_redraws", 999)) <= 4 and int(bud.get("max_layout_violations", 1)) == 0, "perf-baseline.json budgets preserved")

	# 3D Maquette factory_yield_level >= 2 signature update & batch budget
	var st_3d: GameState = TurnEngine.create_new_game(_data, "heir", "3D良率测试", 3850, 1, "2010")
	_give_factory_and_node(st_3d, "eu")
	st_3d.factory_yield_level = 0
	var mq := City3DMaquette.new()
	root.add_child(mq)
	mq.bind(_data, st_3d)
	var sig0: String = String(mq.get("_last_build_sig"))
	var br0: Node3D = mq.get("_batch_root")
	var batch_cnt0: int = br0.get_child_count() if br0 != null else -1
	st_3d.factory_yield_level = 2
	mq.rebuild_buildings_if_needed(false)
	var sig2: String = String(mq.get("_last_build_sig"))
	var br2: Node3D = mq.get("_batch_root")
	var batch_cnt2: int = br2.get_child_count() if br2 != null else -1
	_assert(sig2 != sig0 and sig2.contains("fy2"), "3D Maquette build signature updates on factory_yield_level=2 (%s -> %s)" % [sig0, sig2])
	_assert(br2 != null and batch_cnt2 <= batch_cnt0 and batch_cnt2 <= 105, "3D factory_yield_level=2 adds zero extra MultiMesh batches (%d <= %d)" % [batch_cnt2, batch_cnt0])
	root.remove_child(mq)
	mq.free()

	# Wave-2 Deep Audit & 1984-2026 Playtest Regression Checks
	var st_w2: GameState = TurnEngine.create_new_game(_data, "heir", "二轮深审科技", 3877, 1, "2000")
	st_w2.cash = 120000000
	st_w2.reputation = 82
	st_w2.total_own_products_launched = 3
	st_w2.own_products.append({"id": 981, "name": "旗舰甲", "category_id": 0, "weighted_score": 88, "launch_year": 1999, "acquired_from_rival": false})
	st_w2.own_products.append({"id": 982, "name": "旗舰乙", "category_id": 5, "weighted_score": 86, "launch_year": 2000, "acquired_from_rival": false})
	var ipo_w2: Dictionary = StockSim.execute_ipo(st_w2, _data)
	var ps_w2: Dictionary = StockSim._find_player_stock(st_w2)
	_assert(bool(ipo_w2.get("ok", false)) and bool(ps_w2.get("float_scoped", false)) and int(ps_w2.get("total_shares", 100000)) < 25000,
		"Wave-2: IPO float_scoped avoids 9x phantom public float (total_shares=%d)" % int(ps_w2.get("total_shares", -1)))
	var val_pre_p: int = st_w2.ipo_valuation
	var nw_pre_w2: int = st_w2.net_worth(_data)
	var priv_w2: Dictionary = CapitalShortSim.privatize_delist(st_w2, _data)
	_assert(bool(priv_w2.get("ok", false)) and int(priv_w2.get("cost", 0)) < int(round(float(val_pre_p) * 0.55)) and st_w2.net_worth(_data) <= nw_pre_w2,
		"Wave-2: Privatization pays fair public float buyout without free net worth jump")
	var q_v9_raw: float = OperationsSim.expected_base_q(110.0, 9, 92, 5.0, false, 7.0, true, 0.0)
	var q_v9_rel: float = OperationsSim.expected_base_q(110.0, 9, 92, 5.0, false, 7.0, true, 12.0)
	var cat0_w2: Dictionary = _data.categories_by_id.get(0, {}) as Dictionary
	_assert(q_v9_rel > q_v9_raw + 6.0 and OperationsSim.effective_base_dev_months(cat0_w2, 8, true) > OperationsSim.effective_base_dev_months(cat0_w2, 3, true),
		"Wave-2: Tech foundation relieves V9 quality collapse and V8+ restores full refactor dev cycle")
	var st_odm_i: GameState = _new_game_at("heir", "制造对比", 3878, 2012)
	_give_factory_and_node(st_odm_i, "na")
	var odm_cli: Dictionary = {"id": 103, "name": "果园个人电脑", "node": "na", "tech_focus": 18, "era_products": [{"year": 2007, "name": "果园口袋智能手机"}]}
	var q_odm_base: Dictionary = V38StrategySim.quote_odm_contract(st_odm_i, odm_cli, 2, 0.35, 6)
	st_odm_i.doctrine = "industrial"
	var q_odm_ind: Dictionary = V38StrategySim.quote_odm_contract(st_odm_i, odm_cli, 2, 0.35, 6)
	_assert(int(q_odm_ind.get("unit_margin", 0)) > int(q_odm_base.get("unit_margin", 0)),
		"Wave-2: Industrial doctrine increases global ODM unit_margin")
	var st_q_gate: GameState = TurnEngine.create_new_game(_data, "tsinghua", "跨代防秒通", 3879, 1, "1984")
	st_q_gate.year = 2001
	st_q_gate.month = 1
	st_q_gate.total_premium_products = 3
	st_q_gate.own_products.append({"id": 1, "name": "旧代精品", "weighted_score": 88, "launch_year": 1998, "acquired_from_rival": false})
	var era_mob: Dictionary = _data.era_quests_by_id.get("era_2001_mobile", {}) as Dictionary
	_assert(not bool(QuestSim.evaluate_era_status(st_q_gate, _data, era_mob).get("main_done", true)),
		"Wave-2: Carryover player does NOT instant-clear 2001 era quest on 2001-01 without new-era launch")
	st_q_gate.own_products.append({"id": 2, "name": "新代精品", "weighted_score": 86, "launch_year": 2001, "acquired_from_rival": false})
	_assert(bool(QuestSim.evaluate_era_status(st_q_gate, _data, era_mob).get("main_done", false)),
		"Wave-2: Launching a 2001+ own product unlocks era_2001_mobile completion")
	_assert(TradeContracts.era_index(2019) > TradeContracts.era_index(2014) and TradeContracts.era_index(2024) > TradeContracts.era_index(2019),
		"Wave-2: TradeContracts continues progressing through 2018 and 2023 eras")

	# Sales Expansion A/B Check: Adding stores + hiring >4 sales staff + running product/brand ads yields >= 2.0x sales surge
	var st_ab0: GameState = _new_game_at("speculator", "扩销基线", 3888, 1995)
	st_ab0.cash = 30000000
	st_ab0.staff = [
		{"id": 1, "name": "资深销售", "room": "sales", "role": "sales", "biz_skill": 78, "tech_skill": 45, "loyalty": 90, "monthly_salary": 2000},
		{"id": 2, "name": "普通销售", "room": "sales", "role": "sales", "biz_skill": 60, "tech_skill": 45, "loyalty": 90, "monthly_salary": 1800},
	]
	st_ab0.own_products = [{
		"id": 991, "name": "主力微机 2.0", "category_id": 15, "kind": "hardware", "version": 2,
		"weighted_score": 86, "base_price": 4500, "sell_price": 4500, "unit_cost": 1800,
		"stock": 5000, "stock_cost": 9000000, "awareness": 55.0, "ad_tier": 0, "sales_channel": 1,
		"age_months": 4, "launch_year": 1995, "obsolete": false,
	}]
	st_ab0.distributors = [
		{"id": "haidian_stall", "name": "海淀联销", "kind_pref": "any", "base_units": 40, "total_sold": 300},
		{"id": "huanan_prd", "name": "华南外贸", "kind_pref": "hardware", "base_units": 82, "total_sold": 300},
	]
	EstateSim.lease_landmark(st_ab0, _data, 0, "store")
	var st_ab1: GameState = GameState.from_dict(st_ab0.to_dict())
	var added_stores: int = 0
	for lm_v in _data.landmarks:
		var lm_d: Dictionary = lm_v as Dictionary
		var lid_s: int = int(lm_d.get("id", -1))
		if EstateSim.is_landmark_open(lm_d, 1995) and not EstateSim.is_vacant_plot(lm_d) and EstateSim.get_site_by_landmark(st_ab1, lid_s).is_empty():
			if bool(EstateSim.lease_landmark(st_ab1, _data, lid_s, "store").get("ok", false)):
				added_stores += 1
				if added_stores >= 2:
					break
	for extra_i in range(5):
		st_ab1.staff.append({"id": 10 + extra_i, "name": "扩编销售%d" % extra_i, "room": "sales", "role": "sales", "biz_skill": 58, "tech_skill": 40, "loyalty": 85, "monthly_salary": 1800})
	st_ab1.own_products[0]["ad_tier"] = 2
	st_ab1.company_ad_tier = 2
	var rng_ab0 := RandomNumberGenerator.new(); rng_ab0.seed = 9001
	var rng_ab1 := RandomNumberGenerator.new(); rng_ab1.seed = 9001
	var res_ab0: Dictionary = MarketSim.settle_monthly_market(st_ab0, _data, rng_ab0, [])
	var res_ab1: Dictionary = MarketSim.settle_monthly_market(st_ab1, _data, rng_ab1, [])
	_assert(int(res_ab1.get("units", 0)) >= int(round(float(maxi(1, int(res_ab0.get("units", 0)))) * 2.0)),
		"Sales Expansion: +2 stores +5 sales reps + Tier-2 product/brand ads more than doubles monthly units (%d vs %d)" % [int(res_ab1.get("units", 0)), int(res_ab0.get("units", 0))])
	var sp_ab1: Dictionary = MarketSim.sales_power_breakdown(st_ab1, _data)
	_assert(int(sp_ab1.get("total_lift_pct", 0)) > 80 and int(sp_ab1.get("store_pct", 0)) >= 22 and int(sp_ab1.get("brand_ad_pct", 0)) == 20,
		"UI/Sim Sync: sales_power_breakdown reports live store + team + brand ad lift")
	var ad_roi_d: Dictionary = MarketSim.estimate_ad_roi(st_ab1, st_ab1.own_products[0] as Dictionary, false, 2)
	_assert(int(ad_roi_d.get("dist_est_gain", 0)) > 0 and int(ad_roi_d.get("total_est_gain", 0)) > int(ad_roi_d.get("est_gain", 0)),
		"UI/Sim Sync: estimate_ad_roi exposes downstream distributor ad gain alongside retail gain")
	var st_p_pv: GameState = _new_game_at("heir", "退市预览", 3889, 2002)
	st_p_pv.cash = 90000000
	st_p_pv.reputation = 80
	st_p_pv.total_own_products_launched = 2
	st_p_pv.own_products = [{"id": 1, "name": "甲", "category_id": 0, "weighted_score": 85}, {"id": 2, "name": "乙", "category_id": 5, "weighted_score": 84}]
	StockSim.execute_ipo(st_p_pv, _data)
	var pv_priv: Dictionary = CapitalShortSim.privatize_delist_preview(st_p_pv, _data)
	var do_priv: Dictionary = CapitalShortSim.privatize_delist(st_p_pv, _data)
	_assert(bool(pv_priv.get("available", false)) and int(pv_priv.get("cost", -1)) == int(do_priv.get("cost", -2)),
		"UI/Sim Sync: privatize_delist_preview matches exact privatize_delist buyout cost")
	var st_q2010: GameState = TurnEngine.create_new_game(_data, "heir", "短剧本文案", 3890, 1, "2010")
	var q_st_2010: Dictionary = QuestSim.evaluate_era_status(st_q2010, _data, _data.era_quests_by_id["era_2001_mobile"] as Dictionary)
	var p_lbls_2010: String = JSON.stringify(q_st_2010.get("paths", [])) + JSON.stringify(q_st_2010.get("sides", []))
	_assert(p_lbls_2010.contains("¥1,500万") and p_lbls_2010.contains("¥40万"),
		"UI/Sim Sync: 2010 short scenario dynamically updates era_2001_mobile quest target labels")

	# Responsive UI verification across desktop & mobile viewports
	var st_ui: GameState = TurnEngine.create_new_game(_data, "tsinghua", "响应式面板测试科技有限公司", 3860, 1, "2010")
	_give_factory_and_node(st_ui, "eu")
	_give_factory_and_node(st_ui, "na")
	st_ui.ipo_completed = true
	st_ui.listing_venue = "na"
	st_ui.own_products.append({
		"id": 950, "name": "清瓷平台 V1", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 82, "quality": 82, "unit_cost": 120, "sell_price": 1800,
		"stock": 400, "age_months": 5, "bug_risk": 8, "hype": 70, "obsolete": false,
		"acquired_from_rival": false, "last_patch_turn": -99, "sp_count": 0, "sp_life_bonus": 0,
	})
	var r_ui := RandomNumberGenerator.new()
	r_ui.seed = 3860
	V38StrategySim.spawn_global_odm_contracts(st_ui, _data, r_ui)
	if not st_ui.global_odm_offers.is_empty():
		(st_ui.global_odm_offers[0] as Dictionary)["req_yield"] = 0
		V38StrategySim.accept_global_odm(st_ui, int((st_ui.global_odm_offers[0] as Dictionary).get("id", -1)))
	TurnEngine.advance_month(st_ui, _data)
	if not st_ui.pending_era_event.is_empty():
		ProgressionSim.apply_era_choice(st_ui, int(st_ui.pending_era_event.get("neutral_idx", 0)), _data)

	var panels := GamePanels.new()
	panels.theme = ThemeFactory.build_app_theme()
	root.add_child(panels)
	panels.bind(_data, st_ui)

	var viewports: Array = [
		[1366, 820, 1.0, false, "desktop_1366x820"],
		[1920, 1080, 1.0, false, "desktop_1920x1080"],
		[1920, 1080, 1.25, true, "mobile_1920x1080_1.25"],
		[2400, 1080, 1.35, true, "mobile_2400x1080_1.35"],
	]
	var target_panels: Array = [
		["report", 0],
		["exec_brief", 0],
		["factory", 0],
		["factory", 2],
		["research", 1],
	]
	var saved_touch: bool = ThemeFactory.touch_mode_active
	for vp in viewports:
		var touch_m: bool = bool(vp[3])
		ThemeFactory.set_touch_mode(touch_m)
		panels.set_safe_insets(SAFE_INSETS if touch_m else Vector4.ZERO)
		root.size = Vector2i(int(vp[0]), int(vp[1]))
		root.content_scale_factor = float(vp[2])
		await _settle()
		for tp in target_panels:
			var pk: String = String(tp[0])
			var pt: int = int(tp[1])
			if pk == "factory":
				FinancePanel.factory_tab = pt
			panels.open_panel(pk, pt)
			await _settle()
			_check_ui_panel(panels, pk, pt, touch_m, String(vp[4]))

	ThemeFactory.set_touch_mode(saved_touch)
	panels.set_safe_insets(Vector4.ZERO)
	panels.close_panel(true)
	panels.queue_free()
	await _settle(2)
