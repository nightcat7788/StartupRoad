extends RefCounted


static func run(data: DataLoader, check: Callable) -> void:
	_check_tenant_group(data, check)
	_check_network(data, check)
	_check_support(data, check)
	var op := {"base_price": 1000, "sell_price": 1200, "age_months": 12, "unit_cost": 250}
	check.call(MarketSim.market_reference_price(op) == 1000, "新品首年维持首发参考价")
	op.age_months = 48
	check.call(MarketSim.pricing_advice(op, false).ref_price == 720 and op.base_price == 1000,
		"旧款定价跟随市场且不复利扣减首发基价")
	var st := TurnEngine.create_new_game(data, "heir", "经营复核", 517)
	var quote := MarketSim.distributor_quote(st, op, {})
	check.call(quote.overpriced and int(quote.max_price) == 828, "下游报价同样反映旧款降价")
	check.call(MarketSim.category_reach_ratio(3000, 1.0, 18) == 1.0 and MarketSim.category_reach_ratio(150, 1.0, 48) == 1.0,
		"小企业和起步期保留全部需求")
	var mid := 400 * MarketSim.category_reach_ratio(400, 1.0, 48)
	var high := 800 * MarketSim.category_reach_ratio(800, 1.0, 48)
	check.call(high > mid and high < 2 * mid and MarketSim.category_reach_ratio(800, 5.0, 48) == 1.0,
		"同类客户共享，增量递减，市场扩张后仍能恢复")
	check.call(EstateSim.macro_cycle_info(2008).demand_mult == 0.72, "寒冬抑制市场需求")
	var book: Array = []
	for i in 36:
		book.append({"sales_revenue": 12000, "recent_product_sales": 4000, "other_operating_rev": 0,
			"inventory_purchase": 3000, "fixed_cost": 4000, "operating_expense": 1000})
	check.call(not ProgressionSim.recent_operations(book.slice(1), 10000000).ready, "不追扣不足三年的新局")
	var now := ProgressionSim.recent_operations(book, 10000000)
	check.call(now.sustained and now.cash_12 == 48000 and now.cash_36 == 144000, "近三年有持续正回款及新产品")
	for row in book:
		row.recent_product_sales = 0
	check.call(not ProgressionSim.recent_operations(book, 10000000).sustained, "单靠巨额资产不能锁死经营分")
	for row in book:
		row.sales_revenue = 0
		row.other_operating_rev = 12000
		row.financing_net = 100000000
		row.investing_net = 300000000
	check.call(ProgressionSim.recent_operations(book, 900000).sustained, "有实际租赁净回报的企业同样有资格")
	for i in range(24, 36):
		book[i].other_operating_rev = 0
	now = ProgressionSim.recent_operations(book, 900000)
	check.call(not now.sustained and now.cash_12 == -96000, "借款、出售资产不抵消近期经营亏损")
	st.history = book
	st.cash = 6000000000
	st.reputation = 100
	st.ipo_completed = true
	st.total_own_products_launched = 50
	st.total_premium_products = 30
	st.ma_deals_done = 4
	for ms in data.milestones:
		st.achieved_milestones[String(ms.id)] = "2024年01月"
	var final := ProgressionSim.evaluate_final_score(st, data)
	check.call(final.grade != "SSS" and final.recent_operations.deduction > 0, "现金充裕、历史满分但长期亏损不能获得最高评级")
	var hq := TurnEngine.create_new_game(data, "heir", "唯一总部", 521, 1, "1984", false, false, "no_loan")
	hq.owned_sites[0].mode = "owned"
	hq.cash = -200000
	hq.reset_month_ledger()
	TurnEngine.advance_month(hq, data)
	check.call(hq.bankrupt, "唯一总部既不能变卖也不能借贷时不可虚增清偿能力")


static func _check_tenant_group(data: DataLoader, check: Callable) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "租赁核算", 429)
	st.cash = 100000000
	for lid in [0, 1, 2, 3]:
		check.call(EstateSim.buy_landmark(st, data, lid).ok, "集团招租准备地标 %d" % lid)
	var rv: Dictionary = RivalAiSim.active_rivals(st)[0]
	var rid := int(rv.id)
	rv.cash = 300000
	rv.relation = 0
	st.pending_tenant_offers.append({"landmark_id": 2, "rival_id": rid, "expires_turn": 3})
	check.call(EstateSim.lease_out_to_npc(st, data, 0, rid).ok and st.pending_tenant_offers.is_empty(), "首租占用唯一需求并撤回其他楼报价")
	check.call(not EstateSim.lease_out_to_npc(st, data, 1, rid).ok, "直接招租也校验集团总需求")
	for cand in EstateSim.available_npc_tenants(st, data, 1):
		check.call(int(cand.rival_id) != rid, "已满足租赁需求的企业不会重复询价")
	rv.cash = 3000000
	rv.reputation = 64
	check.call(EstateSim.lease_out_to_npc(st, data, 1, rid).ok and not EstateSim.lease_out_to_npc(st, data, 2, rid).ok, "资金充足允许增租一处")
	rv.reputation = 65
	check.call(EstateSim.lease_out_to_npc(st, data, 2, rid).ok and not EstateSim.lease_out_to_npc(st, data, 3, rid).ok, "资金声望双达标后最多承租三栋")
	check.call(rv.relation == 4, "同一企业多楼签约不重复获得关系")
	rv.cash = 100000
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	var first := EstateSim.settle_monthly_tenants(st, data, [])
	check.call(first.tenant_count == 3 and first.npc_rev > 0, "既有合同超限时仍然履约收租")
	for other in st.rivals:
		if int(other.id) == rid:
			check.call(int(other.relation) == 5, "多份租约的月度关系增益只结算一次")
	for lid in [0, 1, 2]:
		EstateSim.get_site_by_landmark(st, lid).tenants[0].months_left = 1
	var expiry := EstateSim.settle_monthly_tenants(st, data, [])
	var renewed := EstateSim.settle_monthly_tenants(st, data, [])
	check.call(expiry.npc_rev == first.npc_rev and renewed.tenant_count == 1, "最后一期照付，到期后按真实需求续租")
	st.acquired_rival_ids[str(rid)] = true
	var forecast := EstateSim.total_owned_rental_income(st, data)
	var final := EstateSim.settle_monthly_tenants(st, data, [])
	check.call(final.npc_rev == 0 and final.tenant_count == 0 and forecast == final.total_rev, "已收购子公司不贡献外部租金，预览与月账一致")


static func _check_network(data: DataLoader, check: Callable) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "跨区经营", 533)
	var op := {"id": 91, "base_price": 1000, "sell_price": 1000, "unit_cost": 155, "sales_channel": 0}
	var direct := int(MarketSim.distributor_quote(st, op, {}).net_unit)
	check.call(direct == 860, "初创直销没有额外跨区费用")
	for i in 8:
		st.distributors.append({"id": str(i)})
		var net := int(MarketSim.distributor_quote(st, op, {}).net_unit)
		check.call(net <= direct and net >= 730, "拓展下游网络的仓配让利有上限")
		direct = net
	op.sales_channel = 1
	var local := int(MarketSim.distributor_quote(st, op, {}).net_unit)
	op.sales_channel = 2
	var national := int(MarketSim.distributor_quote(st, op, {}).net_unit)
	check.call(direct < local and local < national and national == 860, "直销、联销、总代的下游净价分档且不重复扣费")
	check.call(op.sell_price == 1000, "跨区报价不改变门店标价")
	var discounts := [0.0]
	var bids := [0.0]
	for i in 5:
		st.staff.append({"id": 1100 + i, "name": "管理", "room": "mgmt", "loyalty": 80, "monthly_salary": 1200, "tech_skill": 55, "biz_skill": 82})
		var mgmt := TalentSim.mgmt_bonus_summary(st)
		check.call(mgmt.auto_ops_cap == 3 + 4 * (i + 1), "管理部托管名额按人数完整增长")
		if i > 0:
			check.call(mgmt.cost_discount - discounts[-1] < discounts[-1] - discounts[-2] and mgmt.tender_bonus - bids[-1] < bids[-1] - bids[-2], "重复议价和招标资源边际收益递减")
		discounts.append(mgmt.cost_discount)
		bids.append(mgmt.tender_bonus)
		op.sales_channel = 0
		var team := mini(i + 1, 3)
		check.call(MarketSim.distributor_quote(st, op, {}).net_unit == 730 + 15 * team, "直销合并发货按前三名管理人员节省跨区仓配")
		check.call(is_equal_approx(MarketSim.sales_channel_info(st, 0).vol_mult, 1.0 + 0.02 * team), "直销派单需求加成最多 6%")
	st.set_auto_ops_mode(3)
	check.call(MarketSim.distributor_quote(st, op, {}).net_unit == 775 and MarketSim.sales_channel_info(null, 0).vol_mult == 1.0, "开启托管不叠加直销加成，默认渠道不受污染")
	op.sales_channel = 1
	check.call(MarketSim.distributor_quote(st, op, {}).net_unit == local, "联销不叠加直销仓配优惠")
	op.sales_channel = 2
	check.call(MarketSim.distributor_quote(st, op, {}).net_unit == national, "总代不叠加直销仓配优惠")

	st.office_tier = 3
	st.year = 2000
	check.call(TalentSim.mgmt_bonus_summary(st).auto_ops_cap == 29, "成熟的三级总部共享六个基础托管名额")
	st.office_tier = 1
	check.call(TalentSim.mgmt_bonus_summary(st).auto_ops_cap == 23, "小型总部仍享管理部全额名额")


static func _check_support(data: DataLoader, check: Callable) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "售后核算", 611)
	for year in [1984, 2000, 2008, 2010, 2012, 2016, 2020, 2026, 2030]:
		var expected_allow: int = int(round(600000.0 * EstateSim.era_market_scale(year)))
		check.call(TurnEngine.service_allowance(year) == expected_allow, "基础售后服务额度随市场规模演变 %d" % year)
	var threshold := TurnEngine.service_allowance(st.year)
	var profit := threshold * 3
	var cost := TurnEngine.product_service_cost(st, profit)
	check.call(TurnEngine.product_service_cost(st, -100) == 0 and TurnEngine.product_service_cost(st, threshold) == 0, "低于基础服务额度或亏损不计售后扩容支出")
	check.call(TurnEngine.product_service_cost(st, threshold * 2) == threshold / 4 and cost == roundi(threshold * 0.90), "超额部分分段计提，跨档保留前档成本")
	check.call(cost > TurnEngine.product_service_cost(st, threshold * 2) and cost < profit - threshold, "超额毛利仍有正向增量")
	st.cash += 3000000000
	st.set_auto_ops_mode(3)
	check.call(TurnEngine.product_service_cost(st, profit) == cost, "现金余额与托管开关不参与售后定价")
	st.reset_month_ledger()
	st.cash += profit
	st.record_ledger("sales_revenue", profit)
	TurnEngine.advance_month(st, data)
	var row := st.last_month_summary
	check.call(row.service_cost == cost and row.operating_expense >= cost and row.other_cash_net == 0, "售后费用只进运营支出且账款勾稽")
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	check.call(st.last_month_summary.service_cost == cost and st.history[-1].service_cost == cost, "重载后保留售后费用明细")
	TurnEngine.advance_month(st, data)
	check.call(st.last_month_summary.service_cost == 0, "没有新成交不重复收费")
