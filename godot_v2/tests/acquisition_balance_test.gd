extends SceneTree

# 测并购、物业交割和贷款结算，不把满资金、满关系的上界当成正常经营结果。
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", label)


func _init() -> void:
	var data := DataLoader.load_all()
	var st := TurnEngine.create_new_game(data, "heir", "留任工资", 8080)
	st.year = 2022
	st.month = 9
	st.turn_index = 464
	st.cash = 10000000000
	var preview := RivalrySim.ma_buyout_preview(st, data, 41)
	var deal := RivalrySim.acquire_rival(st, data, 41)
	check(deal.ok and deal.buyout_price == preview.buyout_price, "交割与报价一致")
	var matched := false
	for member in st.staff:
		if int(member.id) == 73:
			matched = true
			check(member.monthly_salary == 72400, "2022 年 9 月陆星河月薪只换算一次")
			check(preview.legends.any(func(leg): return leg.id == member.id and leg.monthly_salary == member.monthly_salary), "候选月薪与实际工资一致")
	check(matched, "并购启元智能科技留任陆星河")
	st.owned_sites = [{"landmark_id": 1, "mode": "owned"}]
	var fixed := TurnEngine.estimate_monthly_fixed_cost(st, data)
	var risk := RivalryPanel.ma_cash_risk_info(st, 100000, data)
	check(EstateSim.monthly_holding_cost(st, data) > 0 and risk.monthly_fixed == fixed, "收购风险提示只计一次持有费")
	check_concentration(data)
	check_subsidiaries(data)
	check_group_margin(data)
	check_growth_premium(data)
	check_mortgages(data)
	check_overseas_hq(data)
	check_disposal_seats(data)

	var neutral := integration_limit(data, 0)
	var allied := integration_limit(data, 100)
	check(neutral >= 30 and allied <= 45, "43 年仍可扩张，不能靠关系收完本地企业")
	check(allied > neutral and allied - neutral <= 5, "结盟略微加速，未拜访仍可竞争")
	print("M&A 1984–2026 neutral=", neutral, " allied=", allied, " failures=", failures)
	print("RESULTS: passed=%d failed=%d" % [checks - failures, failures])
	print("[SUITE_COMPLETE]")
	quit(1 if failures else 0)


func check_growth_premium(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "估价连续性", 39303, 1, "2000")
	var target: Dictionary = RivalAiSim.active_rivals(st)[0]
	var rid := int(target.id)
	var scale := EstateSim.era_economy_mult(st.year)
	target.reputation = 30
	target.relation = 0
	target.cash = roundi(300000 * scale) - 1
	var distressed := RivalrySim.ma_buyout_preview(st, data, rid)
	target.cash += 1
	var threshold := RivalrySim.ma_buyout_preview(st, data, rid)
	target.cash = roundi(600000 * scale)
	var growth := RivalrySim.ma_buyout_preview(st, data, rid)
	target.reputation = 60
	var branded := RivalrySim.ma_buyout_preview(st, data, rid)
	target.reputation = 65
	var strong := RivalrySim.ma_buyout_preview(st, data, rid)
	check(is_equal_approx(threshold.premium, distressed.premium), "脱离困境不跳涨，过渡报价连续")
	check(threshold.premium < growth.premium and growth.premium < branded.premium and branded.premium < strong.premium, "流动资金、品牌及强势溢价分层")
	check(strong.buyout_price > branded.buyout_price, "成长折价不降低强企报价")


func check_group_margin(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "并表成本", 39301, 1, "2017")
	st.rival_sites.clear()
	st.staff.clear()
	var firms := RivalAiSim.active_rivals(st)
	var first: Dictionary = firms[0]
	var second: Dictionary = firms[1]
	var candidate: Dictionary = firms[2]
	# 两家已有子公司占满基础承载力。第三家带来的新增协调成本只由超出部分分摊。
	for rv in [first, second]:
		st.acquired_rival_ids[str(int(rv.id))] = true
		rv["subsidiary"] = {"basis": 12000000, "strength": 0.8}
	check(RivalrySim._group_overhead(st, 2) == 0.0 and is_equal_approx(RivalrySim._group_overhead(st, 3), 1.0 / 7.0), "无管理人员时仅有两家基础承载力，第三家承担协调成本")
	var staffed := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	staffed.staff.append({"room": "mgmt", "biz_skill": 90})
	check(is_equal_approx(RivalrySim._group_overhead(staffed, 8), (3.0 / 9.0) * (5.0 / 8.0)), "管理部覆盖的业务免超载分摊，仍保留超出部分的费用")
	var prev := RivalrySim.ma_buyout_preview(st, data, int(candidate.id), true)
	var extra := RivalrySim.ma_extra_coordination_cost(st)
	var fast := RivalrySim.ma_buyout_preview(st, data, int(candidate.id), true, extra)
	check(extra > 0 and prev.subsidiary_incremental_net == fast.subsidiary_incremental_net and prev.subsidiary_incremental_net == prev.subsidiary_net - extra, "批量报价与单笔边际贡献一致")
	var expanded := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	var added: Dictionary = {}
	for rv in expanded.rivals:
		if int(rv.id) == int(candidate.id):
			added = rv
			break
	expanded.acquired_rival_ids[str(int(added.id))] = true
	added["subsidiary"] = {"basis": prev.subsidiary_basis, "strength": prev.subsidiary_strength}
	st.reset_month_ledger()
	expanded.reset_month_ledger()
	RivalrySim._settle_subsidiaries(st)
	RivalrySim._settle_subsidiaries(expanded)
	check(expanded.cash - st.cash == prev.subsidiary_incremental_net, "同月集团增量与平稳整合报价一致")
	st.history.clear()
	st.history.append({"sales_revenue": 3200000, "other_operating_rev": 500000})
	var staffing := OperationsSim.frontline_staffing(st)
	st.history[0]["other_operating_rev"] += 2000000
	st.history[0]["ma_operating_income"] = 2000000
	var merged := OperationsSim.frontline_staffing(st)
	check(merged.rev_avg == 3700000 and merged.monthly_cost == staffing.monthly_cost, "子公司收入不重复计入总部人力与渠道费用，其他收入照常保留")
	st.history[0]["ma_operating_income"] = 4000000
	check(OperationsSim.frontline_staffing(st).rev_avg == 3200000, "异常历史数据不抵减主营销售额")


func check_subsidiaries(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "子公司经营", 8080, 1, "2000")
	st.cash = 1000000000
	st.rival_sites.clear()
	st.rival_products.clear()
	var target: Dictionary = RivalAiSim.active_rivals(st)[0]
	target.cash = 12000000
	target.monthly_operating_gain = 45000
	var rid := int(target.id)
	var preview := RivalrySim.ma_buyout_preview(st, data, rid)
	var fast := GameState.from_dict(st.to_dict())
	check(preview.integration_fee > 0 and preview.subsidiary_net > 0, "整合费与期满贡献签约前可知")
	check(RivalrySim.acquire_rival(st, data, rid).ok and RivalrySim.acquire_rival(fast, data, rid, false, "aggressive").ok, "两种整合方式均可交割")
	var initial := RivalrySim.subsidiary_value(st)
	check(initial < preview.buyout_price and RivalrySim.subsidiary_value(fast) < initial, "交割不能直接套利，返现减少剩余业务价值")
	var charged := 0
	for i in int(preview.integration_months):
		st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
		var before := st.cash
		RivalrySim._settle_subsidiaries(st)
		RivalrySim._settle_subsidiaries(st)
		charged += before - st.cash
		check(before - st.cash == preview.integration_fee and st.month_ledger.get("ma_operating_income", 0) == 0, "交割磨合月仅收一次预告费用")
		RivalrySim._settle_ma_integrations(st, [])
		st.turn_index += 1
	check(st.ma_integration.is_empty() and charged == st.month_ledger.ma_integration_cost and charged == st.month_ledger.operating_expense, "整合各月费用原额入账")
	st.reset_month_ledger()
	var before_ops := st.cash
	RivalrySim._settle_subsidiaries(st)
	check(st.cash - before_ops == preview.subsidiary_net and st.month_ledger.ma_operating_income == st.month_ledger.other_operating_rev and st.month_ledger.ma_operating_cost == st.month_ledger.operating_expense, "同一景气下首月净额与预览一致，不重收整合费")
	check(RivalrySim.subsidiary_value(st) > initial and RivalrySim.subsidiary_value(st) <= preview.subsidiary_basis, "经营改善逐步计入，设业务价值上限")
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	var paid := st.cash
	RivalrySim._settle_subsidiaries(st)
	check(st.cash == paid, "读档不会重复派发")
	var old := GameState.from_dict(st.to_dict())
	for rv in old.rivals:
		rv.erase("subsidiary")
	old.turn_index += 1
	RivalrySim._settle_subsidiaries(old)
	check(old.cash == paid and RivalrySim.subsidiary_value(old) == 0, "无业务记录的旧收购不追溯")
	st.turn_index += 1
	st.year = 2001
	st.staff.clear()
	for n in range(10):
		st.acquired_rival_ids[str(500 + n)] = true
	var managed := GameState.from_dict(st.to_dict())
	for n in range(4):
		managed.staff.append({"room": "mgmt", "biz_skill": 90})
	RivalrySim._settle_subsidiaries(st)
	RivalrySim._settle_subsidiaries(managed)
	check(st.cash < paid and managed.cash > st.cash, "寒冬叠加过快扩张会亏损，管理团队可降低协调成本")
	var carry := RivalrySim.subsidiary_value(st)
	for n in range(24):
		st.turn_index += 1
		RivalrySim._settle_subsidiaries(st)
	check(RivalrySim.subsidiary_value(st) < carry, "持续亏损自动收缩业务")
	fast.reset_month_ledger()
	TurnEngine.advance_month(fast, data)
	check(fast.last_month_summary.other_cash_net == 0 and fast.last_month_summary.operating_expense >= preview.integration_fee, "真实月结并入费用，现金收支一致")


func check_mortgages(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "抵押结算", 4110, 1, "1992")
	st.month = 5
	st.turn_index = 100
	st.cash = 60000000
	check(EstateSim.buy_landmark(st, data, 7, "store").ok and EstateSim.mortgage_owned_site(st, data, 7).ok, "京华科技商厦办理抵押")
	var principal := st.debt
	var interest := st.debt_interest()
	var bank_rate := StockSim.effective_bank_loan_monthly_rate(st)
	for cycle in 3:
		check(StockSim.take_bank_loan(st, data, 500000).ok, "叠加科技贷")
		for part in 2:
			var preview := TurnEngine.repayment_preview(st, data, 250000)
			var before := st.debt_interest()
			check(TurnEngine.repay_debt(st, 250000).ok and preview.interest_saved == before - st.debt_interest(), "混合贷分期实扣与预览一致")
			check(st.debt_interest() == interest + roundi((1 - part) * 250000 * bank_rate), "先冲普通贷，抵押合同利率不变")
		check(st.debt == principal and EstateSim.total_mortgage_debt(st) == principal, "混合贷还清普通贷后本金不变")
	var legacy := st.to_dict()
	legacy.debt_monthly_rate = 0.012
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(legacy)))
	TurnEngine.advance_month(st, data)
	check(st.last_month_summary.interest == interest and st.serviced_principal == principal, "纯抵押旧档按原合同计息，月报与报价一致")
	var direct := GameState.from_dict(st.to_dict())
	check(EstateSim.redeem_site_mortgage(direct, 7).ok and direct.last_debt_rep_year == direct.year and direct.serviced_principal == 0, "主动赎楼仍享真实付息奖励")
	var forced := GameState.from_dict(st.to_dict())
	forced.cash = -1
	EstateSim.execute_emergency_liquidation(forced, data, 0)
	check(forced.debt == 0 and forced.serviced_principal == 0 and forced.last_debt_rep_year != forced.year, "强制变现清空信用记录，不发主动还款奖励")
	check(EstateSim.sell_owned_site(st, data, 7).ok and st.debt == 0 and st.serviced_principal == 0 and st.debt_cycle_peak == 0, "售楼代偿结清本轮贷款")
	for company in [st, GameState.from_dict(st.to_dict())]:
		var rep_before: float = company.reputation + company.rep_progress
		check(StockSim.take_bank_loan(company, data, 500000).ok and TurnEngine.repay_debt(company, 500000).ok, "售楼后同月借还")
		check(is_equal_approx(company.reputation + company.rep_progress, rep_before), "同月借还不继承售楼前的计息记录，读档前后一致")

	# 两栋楼的合同利率不同，普通还款跨过普通贷与第二笔抵押时，仍按物业逆序归还。
	var mixed := GameState.new()
	mixed.cash = 1000000
	for rate in [0.006, 0.008]:
		mixed.owned_sites.append({"mortgage_debt": 400000, "mortgage_rate": rate})
		mixed.add_debt(400000, rate)
	mixed.add_debt(200000, 0.01)
	check(mixed.debt_interest(500000) == 3200 and TurnEngine.repay_debt(mixed, 500000).ok, "还款可跨多个不同利率的债种")
	check(mixed.owned_sites[1].mortgage_debt == 100000 and mixed.debt_interest() == 3200, "逆序冲抵押后按剩余两份合同计息")
	check(TurnEngine.repay_debt(mixed, 200000).ok and not mixed.owned_sites[1].has("mortgage_debt") and mixed.debt_interest() == 1800, "跨楼还款清除后栋抵押")


func check_overseas_hq(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "跨城总部", 4110, 1, "2010")
	st.cash = 4000000000
	check(SiliconValleySim.open_silicon_valley(st, data, "later").ok, "开通硅谷")
	var domestic := int(EstateSim.sites_by_role(st, "hq")[0].landmark_id)
	check(EstateSim.lease_landmark(st, data, 101, "hq").ok and EstateSim.terminate_lease(st, 101).ok, "硅谷总部允许退租")
	for lid in [101, 108]:
		check(EstateSim.buy_landmark(st, data, lid, "hq").ok, "购置硅谷总部")
	check(not EstateSim.terminate_lease(st, domestic).ok, "海外总部不替代中关村主址")
	check(EstateSim.buy_landmark(st, data, domestic, "hq").ok and not EstateSim.sell_owned_site(st, data, domestic).ok and not EstateSim.repurpose_owned_site(st, data, domestic, "lab").ok, "买断后仍保护国内唯一总部")
	var crisis := GameState.from_dict(st.to_dict())
	crisis.cash = -2000000
	var plan := EstateSim.emergency_liquidation_plan(crisis, data, 0)
	var result := EstateSim.execute_emergency_liquidation(crisis, data, 0)
	check(plan.proceeds >= 2000000 and plan.sites[0].landmark_id == 101 and result.proceeds == plan.proceeds, "应急处置按预览出售硅谷总部，保留国内主址")
	check(EstateSim.sites_by_role(crisis, "hq").size() == 1, "应急处置后保有国内主址")
	var remodel := GameState.from_dict(st.to_dict())
	for lid in [101, 108]:
		check(EstateSim.sell_owned_site(st, data, lid).ok, "允许挂牌出售硅谷总部")
		check(EstateSim.repurpose_owned_site(remodel, data, lid, "lab").ok, "允许改造硅谷总部")


func check_disposal_seats(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "工位上限", 4110, 1, "1992")
	check(EstateSim.lease_landmark(st, data, 0, "store").ok and EstateSim.lease_landmark(st, data, 4, "store").ok, "三处租赁据点升至三级总部")
	var last := EstateSim.get_site_by_landmark(st, 4)
	var seats := EstateSim.total_staff_capacity(st) - int(last.staff_capacity)
	while st.staff.size() < seats:
		st.staff.append({})
	check(not EstateSim.terminate_lease(st, 4).ok and st.owned_sites.size() == 3, "满员退租预计降档少两席，禁止退租")
	st.cash = int(EstateSim.office_tier_requirements(st).tier3_cash) - 1
	check(EstateSim.terminate_lease(st, 4).ok and EstateSim.total_staff_capacity(st) == seats, "退押金后现金足够保级，允许退租")

	st.cash = 60000000
	check(EstateSim.buy_landmark(st, data, 7, "store").ok and EstateSim.mortgage_owned_site(st, data, 7).ok, "购置并抵押第三处物业")
	var gross := EstateSim.site_sale_price(st, data.landmarks_by_id[7], EstateSim.get_site_by_landmark(st, 7))
	st.cash = st.debt - gross + 100000
	var before := st.cash
	check(not EstateSim.sell_owned_site(st, data, 7).ok and st.cash == before and st.debt > 0, "出售扣除抵押后无法保级，满员时不成交、不销债")
	check(EstateSim.emergency_liquidation_plan(st, data, 0).sites.is_empty(), "应急变现同样保护降档后工位")
	var chained := GameState.from_dict(st.to_dict())
	chained.cash = 60000000
	check(EstateSim.buy_landmark(chained, data, 4, "store").ok, "增购一处用于连续变卖")
	chained.cash = -100000000
	var liquidation := EstateSim.execute_emergency_liquidation(chained, data, 0)
	check(liquidation.sites.size() == 1 and chained.office_tier == 3, "连续变卖逐笔重算，保留足以避免超员的最后一处自有物业")
	st.staff.resize(seats - 2)
	check(EstateSim.emergency_liquidation_plan(st, data, 0).sites.size() == 1, "工位刚好时允许应急变现")
	check(EstateSim.sell_owned_site(st, data, 7).ok and st.office_tier == 2 and EstateSim.total_staff_capacity(st) == st.staff.size(), "刚好容纳员工时售楼成功，降档后不超员")


func check_concentration(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "集中溢价", 8080)
	st.rival_sites.clear()
	st.reputation = 95
	var firms := RivalAiSim.active_rivals(st)
	var target: Dictionary = firms[3]
	target.reputation = 80
	target.cash = 10000000
	var first := RivalrySim.ma_buyout_preview(st, data, target.id)
	for i in 3:
		st.acquired_rival_ids[str(firms[i].id)] = true
	st.ma_deals_done = 3
	var concentrated := RivalrySim.ma_buyout_preview(st, data, target.id)
	check(concentrated.valuation == first.valuation and concentrated.buyout_price > first.buyout_price, "集中收购增加报价，不抬高目标本身的估值")
	st.winter_distressed_rivals[str(target.id)] = st.turn_index + 2
	var winter := RivalrySim.ma_buyout_preview(st, data, target.id)
	check(winter.buyout_price < concentrated.buyout_price and not winter.can_fast_track, "寒冬折价保留，免去强企交接")
	check(winter.integration_months == RivalrySim.ma_capacity(st).base_months, "寒冬不免除集团整合和集中审查")


func integration_limit(data: DataLoader, relation: int) -> int:
	var st := TurnEngine.create_new_game(data, "heir", "整合压力", 8080)
	st.cash = 100000000000
	st.reputation = 95
	for rv in st.rivals:
		rv.relation = relation
		rv.reputation = 80
	for turn in range(18, 516):
		st.turn_index = turn
		st.year = 1984 + floori(turn / 12.0)
		st.month = 1 + turn % 12
		for rv in RivalAiSim.active_rivals(st):
			var cap := RivalrySim.ma_capacity(st)
			if cap.wait > 0:
				break
			var pv := RivalrySim.ma_buyout_preview(st, data, rv.id)
			if st.ma_deals_done >= 2:
				check(cap.limit == 1 and pv.integration_months > cap.base_months, "关系不能免去强企交接")
				check(pv.can_fast_track == (relation < 40), "关系优惠条件与剩余工期一致")
			if cap.concentrated:
				check(cap.concentration_pct >= 5 and cap.concentration_pct <= 25, "集中度溢价在有效范围内")
			var result := RivalrySim.acquire_rival(st, data, rv.id)
			check(result.ok and st.ma_integration.months_left == pv.integration_months, "按预览期整合")
			if not result.ok:
				return st.ma_deals_done
		RivalrySim._settle_ma_integrations(st, [])
	return st.ma_deals_done
