extends SceneTree

# 仅测交割与排期，不把满资金、满关系的上界当成正常经营结果。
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

	var neutral := integration_limit(data, 0)
	var allied := integration_limit(data, 100)
	check(neutral >= 30 and allied <= 45, "43 年仍可扩张，不能靠关系收完本地企业")
	check(allied > neutral and allied - neutral <= 5, "结盟略微加速，未拜访仍可竞争")
	print("M&A 1984–2026 neutral=", neutral, " allied=", allied, " failures=", failures)
	print("RESULTS: passed=%d failed=%d" % [checks - failures, failures])
	print("[SUITE_COMPLETE]")
	quit(1 if failures else 0)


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
