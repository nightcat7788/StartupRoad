extends SceneTree

var passed := 0
var failed := 0


func check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] " + label)


func settle(st: GameState, data: DataLoader, events: Array) -> void:
	var active := RivalAiSim.active_rivals(st)
	var firms := {}
	for firm in active:
		firms[int(firm.id)] = firm
	RivalAiSim._settle_channel_race(st, data, active, firms, events)


func test_national_orders(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "全国供货", 8080)
	st.rivals = [
		{"id": 101, "name": "甲", "cash": 8000000},
		{"id": 102, "name": "乙", "cash": 6000000},
		{"id": 103, "name": "丙", "cash": 3000000},
	]
	st.rival_products.clear()
	st.turn_index = 16
	st.year = 1985
	st.month = 5
	var before := st.cash
	var events := []
	settle(st, data, events)
	check(st.rivals[0].cash == 8000000, "开局前 17 个月保留保护期")
	st.turn_index += 1
	st.month += 1
	settle(st, data, events)
	check(st.rivals[0].cash > 8000000 and st.rivals[1].cash > 6000000 and st.rivals[2].cash == 3000000, "未入围时仅两家头部公司自主供货")
	check(st.channel_race.is_empty() and events.is_empty() and st.cash == before, "无下游不生成比赛、弹窗和玩家扣款")
	var first := int(st.rivals[0].cash)
	var second := int(st.rivals[1].cash)
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	settle(st, data, events)
	check(st.rivals[0].cash == first and st.rivals[1].cash == second, "存读档后同月不重复结算独立批发")
	st.turn_index += 1
	st.acquired_rival_ids["101"] = true
	st.distributors = [{"id": "d", "total_sold": 0}]
	st.own_products = [{"id": 11, "category_id": 1}]
	settle(st, data, events)
	check(st.rivals[0].cash == first and st.rivals[2].cash > 3000000, "退出者停单，空位由活跃企业接手")
	check(st.channel_race.is_empty() and events.is_empty(), "签约未达标不会被判输")
	RivalAiSim._open_channel_round(st, RivalAiSim.active_rivals(st), events)
	events.clear()
	st.distributors.clear()
	st.turn_index += 1
	var saved := st.channel_race.duplicate(true)
	var balance := int(st.rivals[1].cash)
	settle(st, data, events)
	check(st.channel_race == saved and events.is_empty() and st.rivals[1].cash > balance, "已开赛后暂停签约不改变比赛进度，友商仍有收入")


func test_product_competition(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "新品测试", 19840101)
	st.turn_index = 61
	st.year = 1989
	st.month = 2
	var growth := RivalAiSim._damp_base(st)
	st.cash += 100000000
	check(RivalAiSim._damp_base(st) == growth, "友商成长空间不随玩家财富膨胀")
	st.rival_products.clear()
	st.rivals[0].cash = 50000000
	st.rivals[1].cash = 40000000
	var target := int(OperationsSim.rd_open_categories(st, data)[0].id)
	st.own_products = [{"id": 11, "category_id": target, "stock": 0, "last_month_sold": 600}]
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	RivalAiSim.step_monthly_rivals(st, data, rng, [])
	check(st.channel_race.is_empty() and st.rival_products.size() == 1, "自主研发不要求渠道比赛")
	if not st.rival_products.is_empty():
		var prod: Dictionary = st.rival_products[0]
		check(prod.category_id == target and int(prod.get("rd_spend", 0)) > 0, "全国供货商自费追击畅销品类")
	var normal := RivalAiSim.category_competition_info(st, target, 80, 1200)
	st.rival_price_war = {"category_id": target, "months_left": 2}
	var war := RivalAiSim.category_competition_info(st, target, 80, 1200)
	check(is_equal_approx(war.comp_factor, normal.comp_factor * 0.86), "价格战减幅与界面 14% 一致")


func test_regional_entry(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "市场准入", 8080)
	st.turn_index = 60
	st.ma_deals_done = 12
	for i in 12:
		st.acquired_rival_ids[str(i)] = true
	var active := [{}, {}, {}, {}, {}, {}]
	check(RivalAiSim._regional_openings(st, active) == 1, "本地企业集中到三分之二时一家外埠厂商入驻")
	active.append({"regional_branch": true})
	check(RivalAiSim._regional_openings(st, active) == 0, "已进场分公司不重复入驻")
	active.remove_at(0)
	active.remove_at(0)
	check(RivalAiSim._regional_openings(st, active) == 1, "本地企业进一步集中时第二家入驻")


func test_warehouse_capacity(data: DataLoader) -> void:
	check(is_equal_approx(RivalAiSim._national_volume(1.25), 1937.5), "全国铺货前维持原有订单规模")
	check(is_equal_approx(RivalAiSim._national_volume(3.0), 3345.0 * 1.32), "渠道扩张带来增量实单")
	check(is_equal_approx(RivalAiSim._national_volume(5.6), 3514.0), "市场成熟后增量订单退出")
	var st := TurnEngine.create_new_game(data, "heir", "连锁扩张", 1984)
	var firm := {"cash": 100000000, "warehouse_level": 3}
	for year in [1994, 2013]:
		st.year = year
		check(RivalAiSim._wholesale_order(st, firm.duplicate(), {}, 1000.0).volume == 1210, "扩张期前后仓库恢复常规吞吐 %d" % year)
	st.year = 2003
	check(RivalAiSim._wholesale_order(st, firm.duplicate(), {}, 1000.0).volume == 2110, "连锁扩张提高已建区域仓的供货量")
	check(RivalAiSim._wholesale_order(st, {"cash": 100000000}, {}, 1000.0).volume == 1000, "没有区域仓不享受连锁扩张收益")
	firm.cash = 100
	var limited := RivalAiSim._wholesale_order(st, firm, {}, 1000.0)
	check(limited.volume == 0 and firm.cash == 100, "扩张期仍需自备周转金才能接单")


func test_rival_strategies(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "个性测试", 8080)
	st.year = 2003
	st.turn_index = 228
	var lab := {"id": 11, "style": "研发型"}
	var cuts := {"id": 12, "style": "价格战型"}
	var chain := {"id": 13, "style": "扩张型", "warehouse_level": 3}
	var stable := {"id": 14, "style": "稳健型", "tech_focus": 1}
	var pool := [{"id": 0, "unlock_month": 0}, {"id": 1, "unlock_month": 204}]
	st.own_products = [{"category_id": 0, "last_month_sold": 100}, {"category_id": 1, "last_month_sold": 95}]
	check(RivalAiSim._contested_category(st, pool, {}, lab).id == 1, "研发型愿意布局销量略少的新赛道")
	check(RivalAiSim._contested_category(st, pool, {}, stable).id == 1, "稳健型更愿意守住自己的主营品类")
	st.own_products[1].last_month_sold = 105
	check(RivalAiSim._contested_category(st, pool, {}, cuts).id == 0, "价格战型优先跟进成熟市场")
	st.own_products[1].last_month_sold = 210
	check(RivalAiSim._contested_category(st, pool, {1: 1}, chain).id == 0, "扩张型优先开辟尚无竞争的市场")
	check(RivalAiSim._contested_category(st, pool, {0: 2, 1: 2}, chain).is_empty(), "风格不突破同类竞品上限")
	st.rival_products = [{"id": 7, "rival_id": 77, "category_id": 0, "quality": 80, "price": 900}]
	check(RivalAiSim._launch_price(st, cuts, 0, 70, 1000, 920) == 860, "价格战型按同类最低价再打折")
	check(RivalAiSim._launch_price(st, lab, 0, 83, 1000, 1000) == 1050 and RivalAiSim._launch_price(st, lab, 0, 82, 1000, 1000) == 1000, "研发领先才有溢价")
	check(RivalAiSim._launch_price(st, stable, 0, 80, 1000, 1000) == 950 and RivalAiSim._launch_price(st, chain, 0, 80, 1000, 1000) == 970, "稳健型靠近均价，扩张型随仓网让利")
	st.rival_products[0].price = 200
	check(RivalAiSim._launch_price(st, cuts, 0, 70, 1000, 920) == 740, "破价不引发无限连降")
	st.acquired_rival_ids["77"] = true
	check(RivalAiSim._launch_price(st, cuts, 0, 70, 1000, 920) == 920, "已收购企业报价不再参与比价")
	for rv in [chain, stable]:
		rv.cash = 10000000
		rv.warehouse_level = 0
		rv.wholesale_units = 2999
		st.rival_products.append({"id": rv.id, "rival_id": rv.id})
		var order := RivalAiSim._wholesale_order(st, rv, {"pid": rv.id}, 1)
		check((order.spent > 0) == (rv.id == chain.id) and int(rv.cash) == 10000000 + order.profit - order.spent, "扩张型提前建仓且按实际投入扣款 " + String(rv.style))
	st.rivals = [chain, stable]
	var restored := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	check(restored.rivals[0].warehouse_level == 1 and RivalAiSim.strategy_for(restored.rivals[0]).hint == RivalAiSim.strategy_for(chain).hint, "读档保留经营风格与仓库投入")
	check(RivalAiSim.strategy_for({}).hint == RivalAiSim.strategy_for(stable).hint, "旧档无风格时按稳健型处理")


func test_market_leaders(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "龙头换代", 8080)
	st.year = 2020
	st.turn_index = 432
	st.rivals = [
		{"id": 101, "name": "甲", "style": "稳健型", "cash": 500000000},
		{"id": 102, "name": "乙", "style": "扩张型", "cash": 480000000, "warehouse_level": 3},
		{"id": 103, "name": "丙", "style": "研发型", "cash": 320000000},
		{"id": 104, "name": "丁", "style": "价格战型", "cash": 280000000},
	]
	st.rival_products = [
		{"id": 2, "rival_id": 102, "name": "老款", "quality": 82, "age_months": 20, "total_sold": 1700, "monthly_sales": 65},
		{"id": 3, "rival_id": 103, "name": "新品", "quality": 96, "age_months": 3, "total_sold": 320, "monthly_sales": 110},
		{"id": 4, "rival_id": 104, "name": "平价款", "quality": 87, "price_ratio": 0.78, "age_months": 10, "total_sold": 760, "monthly_sales": 90},
	]
	var bids := RivalAiSim._channel_bidders(st, st.rivals, 0)
	check(bids.size() == 2 and bids[0].id == 103 and bids[0].seat == "产品挑战者" and bids[1].id == 101, "技术标让有销量的研发企业挑战资金龙头，不加设订单")
	check(RivalAiSim._channel_bidders(st, st.rivals, 1)[0].id == 104, "比价标允许低价企业胜出")
	check(RivalAiSim._channel_bidders(st, st.rivals, 2)[0].id == 102, "品牌标考虑仓网覆盖与实际出货")
	st.rival_products[1].total_sold = 0
	st.rivals[3].cash = 100
	check(RivalAiSim._channel_bidders(st, st.rivals, 0)[0].id == 102, "未出货或无周转金的挑战者不得入围")
	st.rival_products[1].total_sold = 320
	st.rivals[3].cash = 280000000
	st.start_year = 2020
	check(RivalAiSim._channel_bidders(st, st.rivals, 0)[0].id == 102, "后期年份开局也保留首五年保护期")
	st.start_year = 1984
	st.own_products = [{"id": 11, "category_id": 1}]
	st.distributors = [{"id": "d", "total_sold": 800}]
	RivalAiSim._open_channel_round(st, st.rivals, [])
	var target := int(st.channel_race.target)
	st.channel_race.played = 1
	st.channel_race.wins = 1
	st.acquired_rival_ids["101"] = true
	st = GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	var events := []
	settle(st, data, events)
	check(st.channel_race.bids.size() == 2 and int(st.channel_race.bids[1].id) == 102 and int(st.rivals[1].wholesale_turn) == st.turn_index, "收购副供货商后读档，次席即刻有人履约")
	check(int(st.channel_race.target) == target and st.channel_race.played == 2 and st.channel_race.wins == 1 and events.is_empty(), "次席更替不重置胜场、不改门槛、不弹窗")
	check(not st.rivals[0].has("wholesale_turn") and not st.rivals[3].has("wholesale_turn"), "已收购和未中标企业不能分单")
	st.turn_index += 1
	st.acquired_rival_ids["103"] = true
	settle(st, data, events)
	check(st.channel_race.rival_id == 104 and st.channel_race.bids[1].id == 102 and st.channel_race.played == 0, "收购主供货商后由下一家递补重新开标")


func _init() -> void:
	var data := DataLoader.load_all()
	test_national_orders(data)
	test_warehouse_capacity(data)
	test_product_competition(data)
	test_regional_entry(data)
	test_rival_strategies(data)
	test_market_leaders(data)
	print("RESULTS: passed=%d failed=%d" % [passed, failed])
	print("[SUITE_COMPLETE]")
	quit(1 if failed else 0)
