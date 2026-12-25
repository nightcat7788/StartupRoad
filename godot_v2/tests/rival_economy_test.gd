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
	var st := TurnEngine.create_new_game(data, "heir", "连锁扩张", 1984)
	var firm := {"cash": 100000000, "warehouse_level": 3}
	for year in [1994, 2013]:
		st.year = year
		check(RivalAiSim._wholesale_order(st, firm.duplicate(), {}, 1000.0).volume == 1210, "扩张期前后仓库恢复常规吞吐 %d" % year)
	st.year = 2003
	check(RivalAiSim._wholesale_order(st, firm.duplicate(), {}, 1000.0).volume == 1720, "连锁扩张提高已建区域仓的供货量")
	check(RivalAiSim._wholesale_order(st, {"cash": 100000000}, {}, 1000.0).volume == 1000, "没有区域仓不享受连锁扩张收益")
	firm.cash = 100
	var limited := RivalAiSim._wholesale_order(st, firm, {}, 1000.0)
	check(limited.volume == 0 and firm.cash == 100, "扩张期仍需自备周转金才能接单")


func _init() -> void:
	var data := DataLoader.load_all()
	test_national_orders(data)
	test_warehouse_capacity(data)
	test_product_competition(data)
	test_regional_entry(data)
	print("RESULTS: passed=%d failed=%d" % [passed, failed])
	print("[SUITE_COMPLETE]")
	quit(1 if failed else 0)
