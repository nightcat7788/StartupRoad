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
	print("=== ZGC V2 Complete: Full Unit & 43-Year Multi-Route Balance Suite ===")
	var data: DataLoader = DataLoader.load_all("res://data")
	_assert(data.protagonists.size() >= 5, "Expected >= 5 protagonists, got %d" % data.protagonists.size())
	_assert(data.categories.size() >= 20, "Expected >= 20 categories (classic + modern), got %d" % data.categories.size())
	_assert(data.catalog_products.size() >= 100, "Expected >= 100 catalog products, got %d" % data.catalog_products.size())
	_assert(data.landmarks.size() >= 22, "Expected >= 22 landmarks (towers + vacant land plots), got %d" % data.landmarks.size())
	_assert(data.city_cols >= 36 and data.city_rows >= 36 and data.city_grid.size() == data.city_rows, "Expected >= 36x36 Zhongguancun metropolis grid")
	_assert(data.talents.size() >= 55, "Expected >= 55 talents, got %d" % data.talents.size())
	_assert(data.stocks.size() >= 20, "Expected >= 20 industry stocks, got %d" % data.stocks.size())
	_assert(data.era_events.size() >= 19, "Expected >= 19 era events, got %d" % data.era_events.size())
	_assert(data.milestones.size() >= 10, "Expected >= 10 milestones, got %d" % data.milestones.size())
	var dead_grade_count: int = 0
	var missing_era_hints: int = 0
	for tal_d in data.talents:
		dead_grade_count += int((tal_d as Dictionary).has("grade"))
	for ms_d in data.milestones:
		missing_era_hints += int(String((ms_d as Dictionary).get("era_hint", "")).is_empty())
	_assert(dead_grade_count == 0, "E0-a: talent data must not retain dead grade fields")
	_assert(missing_era_hints == 0 and data.milestones.size() == 16, "F2: all 16 milestones include era_hint")
	var st_f1: GameState = TurnEngine.create_new_game(data, "speculator", "时代节点", 2027)
	ProgressionSim.sync_feature_unlocks(st_f1, [])
	_assert(not st_f1.unlocked_features.has("cat_internet"), "F1: internet notification stays locked before 2000")
	st_f1.year = 2020
	st_f1.month = 1
	st_f1.turn_index = 432
	ProgressionSim.sync_feature_unlocks(st_f1, [])
	var f1_all: bool = true
	for fk in ["ma", "cat_internet", "mega_chain", "cat_phone", "ecom", "cat_cloud", "xinchuang", "cat_ai"]:
		f1_all = f1_all and st_f1.unlocked_features.has(fk)
	_assert(f1_all, "F1: all eight late-era feature notifications unlock by 2020")
	var st_b3: GameState = TurnEngine.create_new_game(data, "speculator", "并购风险", 2028)
	st_b3.owned_sites = []
	st_b3.staff = []
	st_b3.cash = 100000
	_assert(bool(RivalryPanel.ma_cash_risk_info(st_b3, 50000)["risky"]), "B3: acquisition above 40% cash triggers warning")
	_assert(not bool(RivalryPanel.ma_cash_risk_info(st_b3, 10000)["risky"]), "B3: affordable acquisition stays clear")
	st_b3.cash = 20000
	st_b3.staff = [{"id": 9901, "name": "高薪员工", "monthly_salary": 6000, "room": "lab", "role": "software", "tech_skill": 70, "biz_skill": 50, "loyalty": 80}]
	_assert(bool(RivalryPanel.ma_cash_risk_info(st_b3, 1000)["risky"]), "B3: remaining cash below six months fixed cost triggers warning")
	var st_cb_rate: GameState = TurnEngine.create_new_game(data, "comeback", "相对利率", 2029)
	st_cb_rate.debt = 0
	st_cb_rate.debt_monthly_rate = 0.0
	var cb_loan: Dictionary = StockSim.take_bank_loan(st_cb_rate, data, 50000)
	_assert(bool(cb_loan.get("ok", false)) and is_equal_approx(st_cb_rate.debt_monthly_rate, 0.004875), "comeback: base loan rate receives 0.75 multiplier")
	var st_hold: GameState = TurnEngine.create_new_game(data, "speculator", "持有成本", 2030)
	st_hold.owned_sites = [
		{"landmark_id": 1, "mode": "owned"},
		{"landmark_id": 2, "mode": "owned"},
		{"landmark_id": 3, "mode": "owned"},
		{"landmark_id": 4, "mode": "rent"},
	]
	var hold_expect: int = int(round((float(EstateSim.site_market_value(data.landmarks_by_id[1], "owned", 1984)) + float(EstateSim.site_market_value(data.landmarks_by_id[2], "owned", 1984))) * 0.004 / 12.0 + maxf(0.0, float(EstateSim.site_market_value(data.landmarks_by_id[3], "owned", 1984)) - float(EstateSim.current_buy_price(data.landmarks_by_id[3], 1984))) * 0.014 / 12.0))
	_assert(EstateSim.monthly_holding_cost(st_hold, data) == hold_expect, "D8-a: first two properties use 0.4%% maintenance and third uses high holding rate")
	var st_premium: GameState = TurnEngine.create_new_game(data, "speculator", "精品存档", 2031)
	st_premium.total_own_products_launched = 4
	st_premium.total_premium_products = 2
	var premium_loaded: GameState = GameState.from_dict(st_premium.to_dict())
	_assert(premium_loaded.total_premium_products == 2, "A2: premium product history persists through save/load")
	st_premium.cash = 1000000
	st_premium.own_products = [{"id": 8801, "name": "临界精品", "weighted_score": 79, "base_price": 1000, "sell_price": 1000, "packaging_upgraded": false}]
	var premium_up: Dictionary = OperationsSim.upgrade_product_packaging(st_premium, 8801)
	_assert(bool(premium_up.get("ok", false)) and st_premium.total_premium_products == 3, "A2: post-launch upgrade crossing 80 increments premium history once")

	# 注册流程首处总部选型：默认路线不变，四种场地真实写入新局并随存档保留
	var st_start_default: GameState = TurnEngine.create_new_game(data, "speculator", "默认首址", 2032)
	var default_site: Dictionary = st_start_default.owned_sites[0]
	_assert(int(default_site.get("landmark_id", -1)) == 1 and String(default_site.get("role", "")) == "hq" and int(default_site.get("monthly_rent", 0)) == 2200, "Starter Office: default remains Haidian startup HQ at original rent")
	_assert(st_start_default.cash == int(data.protagonists_by_id["speculator"]["cash"]) and int(default_site.get("deposit", -1)) == 0, "Starter Office: default start keeps original cash and charges no deposit")
	var st_start_rd: GameState = TurnEngine.create_new_game(data, "researcher", "科研首址", 2033, 3)
	var rd_site: Dictionary = st_start_rd.owned_sites[0]
	_assert(int(rd_site.get("landmark_id", -1)) == 3 and int(rd_site.get("staff_capacity", 0)) == 95 and float(rd_site.get("rd_speed_bonus", 0.0)) >= 0.10, "Starter Office: research HQ applies staff and R&D bonuses")
	var st_start_rd_back: GameState = GameState.from_dict(st_start_rd.to_dict())
	_assert(int(st_start_rd_back.owned_sites[0].get("landmark_id", -1)) == 3 and int(st_start_rd_back.owned_sites[0].get("monthly_rent", 0)) == 5200, "Starter Office: selected HQ persists through save/load")
	var st_start_mall: GameState = TurnEngine.create_new_game(data, "heir", "商业首址", 2034, 0)
	_assert(int(st_start_mall.owned_sites[0].get("store_capacity", 0)) == 240 and float(EstateSim.district_bonus_summary(st_start_mall, data).get("mall_traffic_mult", 1.0)) > 1.0, "Starter Office: mall HQ activates capacity and commercial traffic")
	var st_start_big: GameState = TurnEngine.create_new_game(data, "tsinghua", "大空间首址", 2035, 4)
	_assert(int(st_start_big.owned_sites[0].get("staff_capacity", 0)) == 100 and int(st_start_big.owned_sites[0].get("store_capacity", 0)) == 195, "Starter Office: large HQ applies its actual scale")
	var st_start_invalid: GameState = TurnEngine.create_new_game(data, "heir", "非法首址", 2036, 14)
	_assert(int(st_start_invalid.owned_sites[0].get("landmark_id", -1)) == 1, "Starter Office: vacant or invalid HQ falls back to default")

	# 1. Progressive 1984 locks + post-unlock stock trading, bank credit, rivalry spy/lawsuit, era events & V2 save/load roundtrip
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "中关村先锋", 2026)
	_assert(st.stocks.size() == data.stocks.size(), "GameState should initialize all %d stocks (got %d)" % [data.stocks.size(), st.stocks.size()])
	_assert(not bool(StockSim.buy_stock(st, int(st.stocks[0]["id"]), 100)["ok"]), "1984-01 stock exchange must be closed")
	_assert(not bool(RivalrySim.toggle_legal_shield(st)["ok"]), "1984-01 IP legal shield must be locked")

	var loan_res: Dictionary = StockSim.take_bank_loan(st, data, 50000)
	_assert(bool(loan_res["ok"]) and st.debt == 50000, "Bank loan failed")
	var rep_res: Dictionary = TurnEngine.repay_debt(st, 20000)
	_assert(bool(rep_res["ok"]) and st.debt == 30000, "Repay debt failed")

	# 1b. 测试可拍购储备空地：禁止租赁 -> 拍下空地囤地(免月租+计入净资产) -> 自主选型开工自建大楼
	st.cash = 3500000
	var lease_vac: Dictionary = EstateSim.lease_landmark(st, data, 14, "store")
	_assert(not bool(lease_vac["ok"]), "Vacant land plot must not be leasable")
	var buy_land_r: Dictionary = EstateSim.buy_vacant_land(st, data, 14)
	_assert(bool(buy_land_r["ok"]), "Buy vacant land plot 14 failed: %s" % String(buy_land_r.get("msg", "")))
	var land_s: Dictionary = EstateSim.get_site_by_landmark(st, 14)
	_assert(String(land_s.get("mode", "")) == "land_only" and int(land_s.get("monthly_rent", -1)) == 0, "Bought vacant land must be land_only with 0 rent")
	var dev_r: Dictionary = EstateSim.develop_vacant_land(st, data, 14, "lab")
	_assert(bool(dev_r["ok"]), "Develop vacant land plot 14 into lab failed: %s" % String(dev_r.get("msg", "")))
	var con_s: Dictionary = EstateSim.get_site_by_landmark(st, 14)
	_assert(String(con_s.get("mode", "")) == "constructing" and int(con_s.get("build_months_left", 0)) == 9 and int(con_s.get("staff_capacity", -1)) == 0, "Developed plot must start constructing with 9-month duration and 0 active capacity")
	var rush_r: Dictionary = EstateSim.rush_constructing_site(st, data, 14)
	_assert(bool(rush_r["ok"]) and int(con_s.get("build_months_left", 9)) < 9, "Mid-construction rush must shorten remaining build months")
	var con_ev: Array = []
	var rem_guard: int = 12
	while String(EstateSim.get_site_by_landmark(st, 14).get("mode", "")) == "constructing" and rem_guard > 0:
		EstateSim.settle_monthly_construction(st, data, con_ev)
		rem_guard -= 1
	var built_s: Dictionary = EstateSim.get_site_by_landmark(st, 14)
	_assert(String(built_s.get("mode", "")) == "owned" and String(built_s.get("role", "")) == "lab" and int(built_s.get("staff_capacity", 0)) >= 80, "Completed construction plot must become owned lab with full capacity")
	# 1c. 测试自有大厦对外招租给中关村 NPC 友商：候选列表 -> 签约增收与外交+4 -> 月度收租与友好度+1 -> 提前清退与关系-12
	var base_rent_14: int = EstateSim.total_owned_rental_income(st, data)
	var cands_14: Array = EstateSim.available_npc_tenants(st, data, 14)
	_assert(not cands_14.is_empty(), "Owned building must expose available Zhongguancun NPC tenant applicants")
	if not cands_14.is_empty():
		var c0: Dictionary = cands_14[0] as Dictionary
		var c0_rid: int = int(c0["rival_id"])
		var rel_before: int = int(c0["relation"])
		var lease_out_r: Dictionary = EstateSim.lease_out_to_npc(st, data, 14, c0_rid)
		_assert(bool(lease_out_r["ok"]), "Leasing owned building floor to NPC company must succeed")
		_assert(EstateSim.total_owned_rental_income(st, data) > base_rent_14, "Signed NPC tenant must increase monthly owned rental income")
		var t_ev: Array = []
		var t_res: Dictionary = EstateSim.settle_monthly_tenants(st, data, t_ev)
		_assert(int(t_res.get("npc_rev", 0)) > 0 and int(t_res.get("tenant_count", 0)) >= 1, "Monthly tenant settlement must pay NPC tenant rent")
		var rel_after: int = rel_before
		for rv_chk in st.rivals:
			if int((rv_chk as Dictionary).get("id", -1)) == c0_rid:
				rel_after = int((rv_chk as Dictionary).get("relation", 0))
				break
		_assert(rel_after >= rel_before + 5, "Signing (+4) and 1 month leasing (+1) must boost NPC rival relation")
		var evict_r: Dictionary = EstateSim.evict_npc_tenant(st, 14, c0_rid)
		_assert(bool(evict_r["ok"]) and (EstateSim.get_site_by_landmark(st, 14).get("tenants", []) as Array).is_empty(), "Evicting NPC tenant must free tenant slot")

	# 推进到 1991 年（沪深交易所开市 & 版权暗战法务已解锁）测试股市与商战法务全流程
	st.year = 1991
	st.month = 1
	st.turn_index = 84
	ProgressionSim.sync_feature_unlocks(st, [])
	var b_res: Dictionary = StockSim.buy_stock(st, int(st.stocks[0]["id"]), 200)
	_assert(bool(b_res["ok"]) and int(st.stocks[0]["held_shares"]) == 200, "Buy stock failed")
	var s_res: Dictionary = StockSim.sell_stock(st, int(st.stocks[0]["id"]), 100)
	_assert(bool(s_res["ok"]) and int(st.stocks[0]["held_shares"]) == 100, "Sell stock failed")

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	var sh_res: Dictionary = RivalrySim.toggle_legal_shield(st)
	_assert(bool(sh_res["ok"]) and st.legal_shield_active, "Toggle legal shield failed")
	var spy_m: Dictionary = RivalrySim.run_spy_operation(st, data, "market_intel", rng)
	_assert(bool(spy_m["ok"]) and st.spy_ops_done == 1, "Market intel spy op failed")
	var spy_m_dup: Dictionary = RivalrySim.run_spy_operation(st, data, "market_intel", rng)
	_assert(not bool(spy_m_dup["ok"]), "Same-turn spy op cooldown must block duplicate spam")
	var spy_p: Dictionary = RivalrySim.run_spy_operation(st, data, "poach_infiltrate", rng)
	_assert(bool(spy_p["ok"]) and not st.poach_discount_ids.is_empty(), "Poach infiltrate failed")

	# Audit Regression Suite: Data integrity, exploit guards, deadlock guard & dual-occupancy guard
	_assert(data.block_defs.has("16") and data.block_defs.has("17") and int(data.block_defs["17"]["floors"]) == 17, "Missing block_defs 16/17 for 大众楼 & 中关村188大楼")
	var bad_tf: bool = false
	for co_d in data.companies:
		if int(co_d.get("tech_focus", 0)) == 14:
			bad_tf = true
	_assert(not bad_tf, "Companies must not reference nonexistent tech_focus 14")

	var st_aud: GameState = TurnEngine.create_new_game(data, "speculator", "合规测试", 2026)
	# 1. Loan/repay infinite reputation exploit blocked
	var rep0: int = st_aud.reputation
	StockSim.take_bank_loan(st_aud, data, 50000)
	TurnEngine.repay_debt(st_aud, 50000)
	var rep1: int = st_aud.reputation
	StockSim.take_bank_loan(st_aud, data, 50000)
	TurnEngine.repay_debt(st_aud, 50000)
	_assert(rep1 == rep0 + 5 and st_aud.reputation == rep1, "Loan/repay loop must only grant +5 rep once per year")

	# 2. Multi-tenant co-leasing rival-occupied tower succeeds & supports expansion; buy_landmark on vacant plot blocked
	var st_co: GameState = TurnEngine.create_new_game(data, "tsinghua", "合租测试", 2027)
	var rv_lid: int = int(st_co.rival_sites.keys()[0]) if not st_co.rival_sites.is_empty() else 3
	st_co.cash = 500000
	var co_role: String = String(EstateSim.allowed_roles_for_landmark(data.landmarks_by_id[rv_lid])[0])
	var co_lease: Dictionary = EstateSim.lease_landmark(st_co, data, rv_lid, co_role)
	var co_up: Dictionary = EstateSim.upgrade_site(st_co, rv_lid, data)
	_assert(bool(co_lease["ok"]) and bool(co_up["ok"]), "Multi-tenant office tower allows co-leasing & floor expansion")
	_assert(not bool(EstateSim.buy_landmark(st_aud, data, 14, "hq")["ok"]), "buy_landmark must reject vacant plot")

	# 3. Undeveloped land_only plot does NOT upgrade HQ tier (leave cash < Lv.2 threshold after ¥110万 land buy)
	st_aud.cash = 1200000
	var buy_v_aud: Dictionary = EstateSim.buy_vacant_land(st_aud, data, 14)
	_assert(bool(buy_v_aud["ok"]) and st_aud.office_tier == 1, "Undeveloped land_only plot must not upgrade HQ tier")

	# 3b. Macro Economy & Real-Estate Realism Regressions (1984-2026)
	var st_econ_h: GameState = TurnEngine.create_new_game(data, "heir", "物价校验", 198401)
	_assert(not bool(EstateSim.buy_landmark(st_econ_h, data, 1, "hq")["ok"]), "Economy: Turn-1 heir (¥20万) cannot buy out 8F starter building #1 (¥120万)")
	var p_ts_26: int = EstateSim.current_buy_price(data.landmarks_by_id[12], 2026)
	_assert(p_ts_26 >= 350000000 and p_ts_26 <= 600000000, "Economy: 2026 26F flagship #12 天枢科技广场 priced realistically at ¥3.5亿-¥6亿 (got %d)" % p_ts_26)
	var lm_king: Dictionary = data.landmarks_by_id[21]
	var k_land84: int = EstateSim.current_buy_price(lm_king, 1984)
	var k_bld84: int = EstateSim.current_build_cost(lm_king, 1984)
	var k_land26: int = EstateSim.current_buy_price(lm_king, 2026)
	var k_bld26: int = EstateSim.current_build_cost(lm_king, 2026)
	var share84: float = float(k_land84) / float(k_land84 + k_bld84)
	var share26: float = float(k_land26) / float(k_land26 + k_bld26)
	_assert(share84 < 0.50 and share26 > 0.65, "Economy: vacant plot land share evolves from <50%% in 1984 (%.1f%%) to >65%% in 2026 (%.1f%%)" % [share84 * 100.0, share26 * 100.0])
	var st_e26: GameState = TurnEngine.create_new_game(data, "speculator", "2026校验", 202601)
	st_e26.year = 2026
	st_e26.turn_index = 504
	var fac_s6_26: int = EstateSim.facility_upgrade_cost(st_e26, "sales", 6)
	var bld1_26: int = EstateSim.current_buy_price(data.landmarks_by_id[1], 2026)
	_assert(fac_s6_26 < bld1_26 / 5, "Economy: 2026 Lv.6 showroom (%d) must be far cheaper than 8F building (%d)" % [fac_s6_26, bld1_26])
	var rng_w26: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_w26.seed = 2026
	NpcEventSim.refresh_generic_candidates(st_e26, rng_w26)
	var gen_sal_26: int = int(st_e26.generic_candidates[0]["monthly_salary"]) if not st_e26.generic_candidates.is_empty() else 0
	var leg_sal_26: int = TalentSim._poach_scaled_salary(st_e26, data.talents[4])
	_assert(gen_sal_26 >= 18000 and leg_sal_26 >= 40000, "Economy: 2026 IT salaries realistic (gen=%d, leg=%d)" % [gen_sal_26, leg_sal_26])
	_assert(EstateSim.total_owned_rental_income(st_aud, data) == 0, "Economy: land_only plot earns 0 surplus-floor rent")
	st_aud.cash = 3000000
	EstateSim.develop_vacant_land(st_aud, data, 14, "hq", true)
	_assert(EstateSim.total_owned_rental_income(st_aud, data) == 0, "Economy: constructing building earns 0 rent until completed")
	for _cm in range(6):
		EstateSim.settle_monthly_construction(st_aud, data, [])
	_assert(EstateSim.total_owned_rental_income(st_aud, data) > 0, "Economy: completed owned building earns positive surplus-floor rental income")

	# 3c. P1-1 统一月账验收算例（期初10万/进货3万/卖2万成本得4万 -> 毛利2万、现金+1万、期末现金11万、期末库存1万；手动与托管完全一致；借款单列不改毛利）
	var st_acc: GameState = TurnEngine.create_new_game(data, "speculator", "月账验收", 26201)
	st_acc.owned_sites = []
	st_acc.staff = []
	st_acc.cash = 100000
	st_acc.reset_month_ledger()
	st_acc.own_products = [{
		"id": 501, "name": "对账软件 1.0", "category_id": 0, "kind": "software", "version": 1,
		"weighted_score": 80, "unit_cost": 500, "base_price": 1000, "sell_price": 1000,
		"stock": 0, "stock_cost": 0, "age_months": 0, "total_sold": 0, "total_revenue": 0, "awareness": 45.0,
	}]
	var rs_acc: Dictionary = OperationsSim.restock_own_product(st_acc, 501, 60)
	_assert(bool(rs_acc["ok"]) and st_acc.cash == 70000 and st_acc.total_inventory_cost() == 30000, "P1-1 Exact: 30k restock leaves 70k cash & 30k inventory cost")
	st_acc.pending_orders = [{
		"id": 9001, "kind": "order", "client_name": "审计客户", "product_key": "own:501",
		"product_name": "对账软件 1.0", "qty": 40, "unit_price": 1000, "expires_in": 2,
	}]
	var fo_acc: Dictionary = MarketSim.fulfill_order(st_acc, 9001)
	var gp_acc: int = int(st_acc.month_ledger.get("sales_revenue", 0)) - int(st_acc.month_ledger.get("sales_cogs", 0))
	var cd_acc: int = st_acc.cash - st_acc.month_cash_open
	_assert(bool(fo_acc["ok"]) and gp_acc == 20000 and cd_acc == 10000 and st_acc.cash == 110000 and st_acc.total_inventory_cost() == 10000,
		"P1-1 Exact: gross_profit=20k, cash_delta=+10k, cash_end=110k, inv_cost_end=10k (got gp=%d cd=%d c=%d inv=%d)" % [gp_acc, cd_acc, st_acc.cash, st_acc.total_inventory_cost()])

	# Paired Manual vs Auto-Restock equivalence through full TurnEngine.advance_month()
	var st_man: GameState = TurnEngine.create_new_game(data, "speculator", "手动对账", 26202)
	st_man.owned_sites = []
	st_man.staff = []
	st_man.cash = 100000
	st_man.agencies = [{
		"pid": 1, "name": "对账代理", "vendor": "测厂", "category_id": 0,
		"cost_price": 500, "wholesale_price": 650, "retail_price": 1000, "sell_price": 1000, "max_price": 1500,
		"stock": 5, "stock_cost": 2500, "quality": 45, "months_left": 12,
		"total_sold": 0, "total_revenue": 0, "last_month_sold": 40, "awareness": 50.0,
	}]
	st_man.reset_month_ledger()
	var st_auto: GameState = GameState.from_dict(st_man.to_dict())
	var bp_eq: Dictionary = MarketSim.bulk_restock_plan(st_man)
	var bp_it: Dictionary = (bp_eq["items"] as Array)[0]
	MarketSim.restock_agency(st_man, int(bp_it["id"]), int(bp_it["qty"]))
	st_auto.auto_restock_enabled = true
	TurnEngine.advance_month(st_man, data)
	TurnEngine.advance_month(st_auto, data)
	var sm_m: Dictionary = st_man.last_month_summary
	var sm_a: Dictionary = st_auto.last_month_summary
	_assert(int(sm_m["gross_profit"]) == int(sm_a["gross_profit"]) and int(sm_m["month_cash_delta"]) == int(sm_a["month_cash_delta"]) and int(sm_m["cash_end"]) == int(sm_a["cash_end"]) and int(sm_m["inventory_cost_end"]) == int(sm_a["inventory_cost_end"]),
		"P1-1 Equivalence: manual vs auto restock produce identical 4 ledger numbers (man=%s vs auto=%s)" % [
			str([sm_m["gross_profit"], sm_m["month_cash_delta"], sm_m["cash_end"], sm_m["inventory_cost_end"]]),
			str([sm_a["gross_profit"], sm_a["month_cash_delta"], sm_a["cash_end"], sm_a["inventory_cost_end"]]),
		])
	_assert(st_man.last_turn_breakdown.has("fixed_cost") and int(st_man.last_turn_breakdown.get("fixed_cost", -1)) == int(st_man.last_month_summary.get("fixed_cost", -2)),
		"CODE-1: TurnEngine publishes the exact monthly fixed_cost to stock valuation")
	st_man.last_turn_breakdown = {"gross_profit": 1000, "other_operating_rev": 100, "fixed_cost": 1500, "operating_expense": 200}
	_assert(StockSim.player_operating_profit(st_man) == -600, "CODE-1: loss-making month stays negative after fixed and operating expenses")
	var compound_trait: String = OperationsSim.format_focus_traits(5, 5, 0, 0.055, 1.04, 0)
	_assert(compound_trait.find("爆款易用") >= 0 and compound_trait.find("性能旗舰") >= 0 and compound_trait.find(" · ") >= 0,
		"CODE-4: multi-axis product focus displays every triggered trait")
	_assert(is_equal_approx(OperationsSim.expected_base_q(72.0, 2, 83) + OperationsSim.ITERATION_ALIGN_OFFSET, 86.5), "H1: iteration target preserves predecessor plus V2 step on base_q scale")
	_assert(OperationsSim.expected_base_q(45.0, 2, 83) < 72.0, "H1: gutted team does not receive free generational step bonus")
	var st_cap99: GameState = TurnEngine.create_new_game(data, "tsinghua", "封顶校验", 2037)
	st_cap99.staff = [{"id": 9951, "name": "顶配主程", "role": "software", "room": "lab", "tech_skill": 98, "biz_skill": 80, "loyalty": 95, "monthly_salary": 2000}]
	st_cap99.own_products = [{"id": 1, "name": "前代神作", "category_id": 0, "kind": "software", "version": 1, "weighted_score": 97, "total_sold": 5000, "stock": 10, "unit_cost": 100, "base_price": 900, "sell_price": 900}]
	st_cap99.category_max_version["0"] = 1
	var fc_cap: Dictionary = OperationsSim.project_launch_forecast(st_cap99, data, 0, [4, 3, 3], 9951, 2, 2)
	_assert(int(fc_cap.get("est_high", 100)) <= 99 and int(fc_cap.get("est_low", 100)) <= 97, "H1: V2+ forecast never exceeds 99 score cap")
	var st_a2_cap: GameState = TurnEngine.create_new_game(data, "heir", "终局满分", 2038)
	st_a2_cap.year = 2026
	st_a2_cap.completed_43_years = true
	st_a2_cap.total_own_products_launched = 20
	st_a2_cap.total_premium_products = 10
	_assert(int(ProgressionSim.evaluate_final_score(st_a2_cap, data).get("own_score", 0)) == 18, "A2: 2026 end-game own_score cap reaches full 18/18")
	# 审查回归：科研地标(store_capacity=0)作总部扩建与改业态不归零、持有税顺序无关、迟交亏本单不自动倾销、安全垫覆盖广宣/负债、批量调价保留领跑溢价
	var st_rd_up: GameState = TurnEngine.create_new_game(data, "researcher", "科研总部扩建", 2039, 3)
	st_rd_up.cash = 5000000
	var cap_b4_rd_up: int = int(st_rd_up.owned_sites[0].get("store_capacity", 0))
	var rd_up_res: Dictionary = EstateSim.upgrade_site(st_rd_up, 3, data)
	_assert(bool(rd_up_res.get("ok", false)) and int(st_rd_up.owned_sites[0].get("store_capacity", 0)) > cap_b4_rd_up, "HQ Zero-Cap Fix: upgrading research HQ (landmark 3) increases store_capacity")
	EstateSim.buy_landmark(st_rd_up, data, 9, "lab")
	var rep_to_hq: Dictionary = EstateSim.repurpose_owned_site(st_rd_up, data, 9, "hq")
	_assert(bool(rep_to_hq.get("ok", false)) and int(EstateSim.get_site_by_landmark(st_rd_up, 9).get("store_capacity", 0)) >= 95, "HQ Zero-Cap Fix: repurposing research tower to HQ keeps >=95 store_capacity")
	var st_hold_rev: GameState = TurnEngine.create_new_game(data, "speculator", "持有税逆序", 2040)
	st_hold_rev.year = 2018
	st_hold_rev.owned_sites = [
		{"landmark_id": 12, "mode": "owned"},
		{"landmark_id": 4, "mode": "owned"},
		{"landmark_id": 1, "mode": "owned"},
	]
	var h_cost_a: int = EstateSim.monthly_holding_cost(st_hold_rev, data)
	st_hold_rev.owned_sites.reverse()
	var h_cost_b: int = EstateSim.monthly_holding_cost(st_hold_rev, data)
	_assert(h_cost_a > 0 and h_cost_a == h_cost_b, "D8-a Order Invariance: monthly_holding_cost is independent of purchase order")
	var st_late_guard: GameState = TurnEngine.create_new_game(data, "heir", "迟交止损", 2041)
	st_late_guard.cash = 500000
	st_late_guard.set_auto_ops_mode(2)
	st_late_guard.agencies = [{"pid": 1, "name": "高成本代理", "cost_price": 750, "retail_price": 1000, "sell_price": 1000, "stock": 30, "stock_cost": 22500, "months_left": 10, "last_month_sold": 20, "retired": false}]
	st_late_guard.pending_orders = [{"id": 9801, "kind": "wholesale", "client_name": "七折迟交户", "product_key": "ag:1", "product_name": "高成本代理", "qty": 20, "unit_price": 650, "original_unit_price": 930, "late": true, "expires_in": 2}]
	var pv_loss: Dictionary = MarketSim.order_fulfill_preview(st_late_guard, st_late_guard.pending_orders[0])
	var ev_loss: Array = []
	MarketSim._run_auto_orders_if_enabled(st_late_guard, ev_loss, data)
	_assert(int(pv_loss.get("true_profit", 0)) < 0 and st_late_guard.pending_orders.size() == 1, "Auto-Orders Loss Guard: mode=2 skips below-cost 70% late orders")
	var res_base: int = MarketSim._auto_ops_safe_reserve(st_late_guard, data)
	st_late_guard.company_ad_tier = 3
	st_late_guard.debt = 5000000
	st_late_guard.debt_monthly_rate = 0.01
	_assert(MarketSim._auto_ops_safe_reserve(st_late_guard, data) > res_base + 50000, "Auto-Ops Reserve: safe reserve accounts for company ads and debt interest")
	var st_leader_opt: GameState = TurnEngine.create_new_game(data, "tsinghua", "领跑定价权", 2042)
	st_leader_opt.reputation = 90
	st_leader_opt.company_ad_tier = 2
	st_leader_opt.rival_products = []
	st_leader_opt.own_products = [{"id": 1, "name": "领跑旗舰", "category_id": 0, "kind": "software", "version": 3, "weighted_score": 95, "base_price": 1000, "sell_price": 1000, "unit_cost": 160, "stock": 200, "awareness": 95.0, "sales_channel": 0}]
	var opt_leader_r: Dictionary = MarketSim.optimize_all_prices(st_leader_opt, data)
	_assert(bool(opt_leader_r.get("ok", false)) and int(st_leader_opt.own_products[0]["sell_price"]) >= 1180, "Pricing Power: optimize_all_prices preserves category-leader premium (>=118% fair price)")

	# Bank loan increases cash & financing_in without changing gross_profit
	var st_ln: GameState = TurnEngine.create_new_game(data, "speculator", "借贷单列", 26203)
	st_ln.owned_sites = []
	st_ln.staff = []
	st_ln.cash = 100000
	st_ln.reset_month_ledger()
	var st_nl: GameState = GameState.from_dict(st_ln.to_dict())
	var ln_r: Dictionary = StockSim.take_bank_loan(st_ln, data, 50000)
	_assert(bool(ln_r["ok"]), "P1-1 Loan: take_bank_loan succeeds")
	TurnEngine.advance_month(st_ln, data)
	TurnEngine.advance_month(st_nl, data)
	_assert(int(st_ln.last_month_summary["gross_profit"]) == int(st_nl.last_month_summary["gross_profit"]) and int(st_ln.last_month_summary["financing_in"]) == 50000 and int(st_ln.last_month_summary["month_cash_delta"]) > int(st_nl.last_month_summary["month_cash_delta"]),
		"P1-1 Loan: financing inflow increases cash & financing_in without inflating gross_profit")

	# 3d. P2-2 首发铺货与 IPO 资产快照核对
	var st_p22: GameState = TurnEngine.create_new_game(data, "speculator", "资产透明", 26204)
	st_p22.cash = 500000
	st_p22.staff.append({"id": 7701, "name": "主程甲", "role": "software", "room": "lab", "tech_skill": 82, "biz_skill": 50, "loyalty": 85, "monthly_salary": 600})
	OperationsSim.start_project(st_p22, data, 0, "透明办公 1.0", [4, 3, 3], 7701)
	st_p22.active_projects[0]["progress"] = 85.0
	var nw_pre_l: int = st_p22.net_worth(data)
	var cash_pre_l: int = st_p22.cash
	var er_l: Dictionary = OperationsSim.early_release_project(st_p22, data, int(st_p22.active_projects[0]["id"]))
	var nw_post_l: int = st_p22.net_worth(data)
	_assert(bool(er_l["ok"]) and int(er_l.get("init_stock_cost", 0)) > 0 and st_p22.cash == cash_pre_l and (nw_post_l - nw_pre_l) == int(er_l["init_stock_cost"]),
		"P2-2 Launch Snapshot: initial stock value reconciles exact net_worth delta (%d == %d)" % [nw_post_l - nw_pre_l, int(er_l.get("init_stock_cost", 0))])
	st_p22.year = 1995
	st_p22.month = 6
	st_p22.turn_index = 137
	st_p22.cash = 5000000
	st_p22.reputation = 80
	st_p22.total_own_products_launched = 3
	st_p22.reset_month_ledger()
	var ab_pre_ipo: Dictionary = st_p22.asset_breakdown(data)
	var ipo_r: Dictionary = StockSim.execute_ipo(st_p22, data)
	var ab_post_ipo: Dictionary = st_p22.asset_breakdown(data)
	_assert(bool(ipo_r["ok"]) and (int(ab_post_ipo["cash"]) - int(ab_pre_ipo["cash"])) == int(ipo_r["raised"]) and (int(ab_post_ipo["stock_value"]) - int(ab_pre_ipo["stock_value"])) == int(ipo_r["founder_equity_val"]) and (int(ab_post_ipo["net_worth"]) - int(ab_pre_ipo["net_worth"])) == int(ipo_r["raised"]) + int(ipo_r["founder_equity_val"]) and int(st_p22.month_ledger.get("financing_in", 0)) == int(ipo_r["raised"]) and int(st_p22.month_ledger.get("sales_revenue", 0)) == 0,
		"P2-2 IPO Snapshot: cash raised & founder equity reconcile net_worth cleanly and record under financing_in")

	# 3e. P2-1 托管例外提示（普通月份无噪音；冲突/临期积货才提示）
	var st_ex: GameState = TurnEngine.create_new_game(data, "speculator", "托管例外", 26205)
	_assert(MarketSim.auto_restock_exceptions(st_ex, data).is_empty(), "P2-1 Exceptions: normal month produces zero alerts")
	st_ex.agencies.append({"pid": 99, "name": "临期滞销机", "cost_price": 500, "sell_price": 800, "stock": 60, "stock_cost": 30000, "months_left": 1, "last_month_sold": 8, "retired": false})
	var ex_res: Array = MarketSim.auto_restock_exceptions(st_ex, data)
	_assert(ex_res.size() == 1 and String((ex_res[0] as Dictionary)["kind"]) == "expiring_overstock", "P2-1 Exceptions: detects expiring overstock cleanly")

	# 3f. P2 读档 month_ledger 缺桶迁移（保留旧桶数值并补齐全部模板键）
	var partial_d: Dictionary = st_ex.to_dict()
	partial_d["month_ledger"] = {"sales_revenue": 12345}
	var st_mig: GameState = GameState.from_dict(partial_d)
	var tmpl_keys: Array = GameState.new_month_ledger().keys()
	var all_ledger_keys: bool = int(st_mig.month_ledger.get("sales_revenue", 0)) == 12345
	for lk in tmpl_keys:
		if not st_mig.month_ledger.has(lk) or not (st_mig.month_ledger[lk] is int):
			all_ledger_keys = false
			break
	_assert(all_ledger_keys, "P2 Ledger Migration: partial month_ledger save fills missing template keys as int")

	# 3g. 投资现金流账桶闭环（地产/股票归入 investing_in/out，不污染毛利且 other_cash_net == 0）
	var st_inv: GameState = TurnEngine.create_new_game(data, "speculator", "投资账桶", 26206)
	st_inv.cash = 500000
	st_inv.year = 1991
	st_inv.turn_index = 84
	st_inv.reset_month_ledger()
	var open_st_id: int = -1
	for sc in st_inv.stocks:
		if int(sc.get("unlock_year", 1984)) <= st_inv.year:
			open_st_id = int(sc.get("id", -1))
			break
	var buy_st_r: Dictionary = StockSim.buy_stock(st_inv, open_st_id, 100) if open_st_id >= 0 else {"ok": false}
	var up_fac_r: Dictionary = EstateSim.upgrade_office_facility(st_inv, "lab")
	TurnEngine.advance_month(st_inv, data)
	var sum_inv: Dictionary = st_inv.last_month_summary
	_assert(bool(buy_st_r.get("ok", false)) and bool(up_fac_r.get("ok", false)) and int(sum_inv.get("investing_out", 0)) > 0 and int(sum_inv.get("other_cash_net", -1)) == 0,
		"P2 Investing Ledger: stock buy + facility capex reconcile under investing_out with other_cash_net==0 (got out=%d other=%d)" % [int(sum_inv.get("investing_out", 0)), int(sum_inv.get("other_cash_net", -1))])

	# 3g2. 经营费用桶：签约金/猎头/培训/公关等日常支出必须进 operating_expense，不得污染 other_cash_net
	var st_opx: GameState = TurnEngine.create_new_game(data, "engineer", "经营费用桶", 26207)
	st_opx.cash = 800000
	st_opx.year = 1993
	st_opx.turn_index = 108
	var opx_cands: Array = TalentSim.market_candidates(st_opx, data)
	var opx_hire: Dictionary = TalentSim.hire_talent(st_opx, data, int(opx_cands[0]["id"]), "lab") if not opx_cands.is_empty() else {"ok": false}
	st_opx.reset_month_ledger()
	var opx_before: int = st_opx.cash
	var train_r: Dictionary = NpcEventSim.train_staff(st_opx, int(st_opx.staff[0]["id"])) if bool(opx_hire.get("ok", false)) else {"ok": false}
	var opx_paid: int = opx_before - st_opx.cash
	var opx_bucket: int = int(st_opx.month_ledger.get("operating_expense", 0))
	_assert(bool(train_r.get("ok", false)) and opx_paid > 0 and opx_bucket == opx_paid,
		"P2 Operating Expense Ledger: staff training cash outflow lands in operating_expense (paid=%d bucket=%d)" % [opx_paid, opx_bucket])

	# 3g2b. 评级阈值契约：满分 104，SSS 必须近乎满分（实测：只做主业 93 分，全力 101-102 分）
	# 阈值单调递增且留有缺口，否则评级会重新饱和（v2.6 旧阈值 SSS>=95 让 93 分也能 SSS）
	_assert(ProgressionSim.GRADE_SSS > ProgressionSim.GRADE_SS and ProgressionSim.GRADE_SS > ProgressionSim.GRADE_S and ProgressionSim.GRADE_S > ProgressionSim.GRADE_A and ProgressionSim.GRADE_A > ProgressionSim.GRADE_B,
		"P2 Grade Thresholds: SSS>SS>S>A>B strictly decreasing (%d>%d>%d>%d>%d)" % [ProgressionSim.GRADE_SSS, ProgressionSim.GRADE_SS, ProgressionSim.GRADE_S, ProgressionSim.GRADE_A, ProgressionSim.GRADE_B])
	# 关键区分度：主业 bot(92) 判 S、设施进阶(96) 判 SS、全力满生态(100+) 判 SSS —— 三档分明
	_assert(92 >= ProgressionSim.GRADE_S and 92 < ProgressionSim.GRADE_SS and 96 >= ProgressionSim.GRADE_SS and 96 < ProgressionSim.GRADE_SSS,
		"P2 Grade Distinction: basic(92)->S, partial(96)->SS, full(100+)->SSS (SSS>=%d SS>=%d S>=%d)" % [ProgressionSim.GRADE_SSS, ProgressionSim.GRADE_SS, ProgressionSim.GRADE_S])
	# 满分 104 的构成：34+26+18+8+8+10；SSS 门槛不得高于满分，否则 SSS 永不可达
	_assert(ProgressionSim.GRADE_SSS <= 104,
		"P2 Grade Reachability: SSS threshold must be reachable within the 104-point maximum (got %d)" % ProgressionSim.GRADE_SSS)

	# 3g3. 非经营损益桶：偶发流入/流出（诉讼获赔、峰会奖金等）必须进 non_operating，不得抬高 other_operating_rev（会影响股价估值）
	var st_nop: GameState = TurnEngine.create_new_game(data, "engineer", "非经营损益桶", 26208)
	st_nop.reset_month_ledger()
	var nop_before: int = st_nop.cash
	ProgressionSim.evaluate_annual_awards(st_nop, data, [])
	var nop_gain: int = st_nop.cash - nop_before
	var nop_bucket: int = int(st_nop.month_ledger.get("non_operating", 0))
	var nop_leak: int = int(st_nop.month_ledger.get("other_operating_rev", 0))
	_assert(nop_gain == 0 or (nop_bucket == nop_gain and nop_leak == 0),
		"P2 Non-Operating Ledger: annual award cash lands in non_operating only, never other_operating_rev (gain=%d bucket=%d leak=%d)" % [nop_gain, nop_bucket, nop_leak])

	# 3g4. 账桶全覆盖硬证明：长跑 18 个月，每个月 other_cash_net 必须恒为 0（任何 >0 都意味着有现金变动漏记账桶）
	var st_cov: GameState = TurnEngine.create_new_game(data, "trader", "账桶全覆盖", 26209)
	var cov_max_other: int = 0
	var cov_months: int = 0
	for _ci in range(18):
		TurnEngine.advance_month(st_cov, data)
		cov_months += 1
		cov_max_other = maxi(cov_max_other, absi(int(st_cov.last_month_summary.get("other_cash_net", 0))))
	_assert(cov_months == 18 and cov_max_other == 0,
		"P2 Ledger Coverage: 18-month run keeps other_cash_net residual at exactly 0 every month (max_abs=%d)" % cov_max_other)

	# 3h. 同种子连续跑 12 个月 vs 第 6 月存读档再跑 6 个月确定性等价验证
	var st_det_a: GameState = TurnEngine.create_new_game(data, "engineer", "确定性甲", 26299)
	var st_det_b: GameState = TurnEngine.create_new_game(data, "engineer", "确定性甲", 26299)
	for _dm in range(6):
		TurnEngine.advance_month(st_det_a, data)
		TurnEngine.advance_month(st_det_b, data)
	var det_path: String = "user://test_det_roundtrip.json"
	var det_saved: bool = st_det_b.save_to_file(det_path)
	var st_det_b2: GameState = GameState.load_from_file(det_path)
	if st_det_b2 != null:
		for _dm2 in range(6):
			TurnEngine.advance_month(st_det_a, data)
			TurnEngine.advance_month(st_det_b2, data)
	_assert(det_saved and st_det_b2 != null and st_det_a.cash == st_det_b2.cash and st_det_a.net_worth(data) == st_det_b2.net_worth(data) and st_det_a.reputation == st_det_b2.reputation and st_det_a.turn_index == st_det_b2.turn_index,
		"Save/Load Determinism: 6m+save/load+6m matches continuous 12m exactly (cash %d vs %d)" % [st_det_a.cash, st_det_b2.cash if st_det_b2 != null else -1])

	# 4. Retired agency restock blocked
	var avail0: Array = MarketSim.available_catalog(st_aud, data)
	var pid0: int = int(avail0[0]["pid"]) if not avail0.is_empty() else 0
	var s_ag: Dictionary = MarketSim.sign_agency(st_aud, data, pid0, 10)
	_assert(bool(s_ag["ok"]) and not st_aud.agencies.is_empty(), "Sign starter agency failed")
	st_aud.agencies[0]["retired"] = true
	_assert(not bool(MarketSim.restock_agency(st_aud, pid0, 50)["ok"]), "Retired agency must not allow restock")

	# 5. Zero-cost morale_proposal choice prevents <¥800 deadlock
	st_aud.cash = 100
	st_aud.pending_npc_event = {
		"kind": "morale_proposal", "staff_id": -1, "staff_name": "测试员",
		"choices": [
			{"label": "沙龙", "action": "team_salon", "cost": 3000},
			{"label": "慰问", "action": "personal_care", "cost": 800},
			{"label": "免费表彰", "action": "encourage_free", "cost": 0},
		],
	}
	var free_npc: Dictionary = NpcEventSim.apply_npc_choice(st_aud, 2)
	_assert(bool(free_npc["ok"]) and st_aud.pending_npc_event.is_empty(), "morale_proposal zero-cost choice must resolve cleanly at low cash")

	# Verify lawsuit resolution
	st.active_lawsuits.append({"id": 99, "kind": "plaintiff", "opponent": "山寨公司", "reason": "抄袭代码", "claim_amount": 80000, "months_left": 2})
	var law_res: Dictionary = RivalrySim.resolve_lawsuit(st, 99, "settle", rng)
	_assert(bool(law_res["ok"]) and st.lawsuits_won >= 1, "Lawsuit settle failed")

	# Verify V2 multi-slot save/load roundtrip preserves all new fields
	var sv_path: String = "user://test_v2_complete_slot.json"
	_assert(st.save_to_file(sv_path), "Save V2 state failed")
	var ld: GameState = GameState.load_from_file(sv_path)
	_assert(ld != null and ld.stocks.size() == st.stocks.size() and ld.legal_shield_active and ld.spy_ops_done == 2 and ld.lawsuits_won >= 1, "V2 save/load mismatch")
	var meta: Dictionary = GameState.slot_meta(sv_path)
	_assert(bool(meta.get("exists", false)) and String(meta.get("company_name", "")) == "中关村先锋", "Slot meta check failed")

	# Legacy v2.5/v2.6.0 save migration drill (no stock_cost / month_cash_open / month_ledger / init_stock)
	var leg_path: String = "user://test_legacy_v25_migration.json"
	var leg_dict: Dictionary = st.to_dict()
	leg_dict.erase("month_cash_open")
	leg_dict.erase("month_ledger")
	leg_dict.erase("last_expo_turn")
	leg_dict["cash"] = 250000
	leg_dict["agencies"] = [{
		"pid": 0, "name": "旧档代理机", "vendor": "老厂", "category_id": 0,
		"cost_price": 400, "wholesale_price": 520, "retail_price": 680, "sell_price": 680, "max_price": 900,
		"stock": 25, "quality": 35, "months_left": 8, "total_sold": 10, "total_revenue": 6800,
	}]
	leg_dict["own_products"] = [{
		"id": 1, "name": "旧档办公 1.0", "category_id": 0, "kind": "software", "version": 1,
		"weighted_score": 76, "unit_cost": 200, "base_price": 800, "sell_price": 800,
		"stock": 30, "age_months": 3, "total_sold": 20, "total_revenue": 16000,
	}]
	var lf: FileAccess = FileAccess.open(leg_path, FileAccess.WRITE)
	_assert(lf != null, "Legacy Migration: open legacy json file for write")
	if lf != null:
		lf.store_string(JSON.stringify(leg_dict, "\t"))
		lf.close()
	var st_leg: GameState = GameState.load_from_file(leg_path)
	_assert(st_leg != null and st_leg.month_cash_open == 250000 and st_leg.total_inventory_cost() == (25 * 400 + 30 * 200),
		"Legacy Migration: restores opening cash & falls back inventory cost accurately (%d)" % (st_leg.total_inventory_cost() if st_leg != null else -1))
	for _lm_i in range(3):
		if not st_leg.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st_leg, 0)
		if not st_leg.pending_npc_event.is_empty():
			NpcEventSim.apply_npc_choice(st_leg, 0)
		TurnEngine.advance_month(st_leg, data)
	_assert(st_leg.last_month_summary.has("gross_profit") and st_leg.last_month_summary.has("month_cash_delta") and st_leg.last_month_summary.has("inventory_cost_end"),
		"Legacy Migration: advancing 3 months emits complete unified ledger fields")
	_assert(st_leg.save_to_file(leg_path) and GameState.load_from_file(leg_path) != null, "Legacy Migration: re-saving migrated state roundtrips cleanly")
	for tmp_p in [sv_path, sv_path + ".bak", sv_path + ".tmp", sv_path + ".old", leg_path, leg_path + ".bak", leg_path + ".tmp", leg_path + ".old"]:
		var abs_p: String = ProjectSettings.globalize_path(tmp_p)
		if FileAccess.file_exists(tmp_p):
			DirAccess.remove_absolute(abs_p)

	# 1c. Stage 1 Targeted Fix Assertions:
	# (a) StockSim.buy_stock includes buy fee in avg_cost so immediate buy+sell realized profit reflects both fees
	var st_fee: GameState = TurnEngine.create_new_game(data, "heir", "手续费均价校验", 202605)
	st_fee.year = 1991
	st_fee.month = 1
	st_fee.turn_index = 84
	st_fee.cash = 500000
	ProgressionSim.sync_feature_unlocks(st_fee, [])
	var fee_stk: Dictionary = st_fee.stocks[0]
	var fee_sid: int = int(fee_stk["id"])
	fee_stk["price"] = 100.0
	var cash_pre_rt: int = st_fee.cash
	var buy_rt: Dictionary = StockSim.buy_stock(st_fee, fee_sid, 1000)
	_assert(bool(buy_rt["ok"]) and is_equal_approx(float(fee_stk["avg_cost"]), 100.20), "Stage 1: StockSim.buy_stock includes buy fee in avg_cost (got %.2f)" % float(fee_stk["avg_cost"]))
	var sell_rt: Dictionary = StockSim.sell_stock(st_fee, fee_sid, 1000)
	var cash_loss_rt: int = st_fee.cash - cash_pre_rt
	_assert(bool(sell_rt["ok"]) and st_fee.stock_realized_profit == -400 and st_fee.stock_realized_profit == cash_loss_rt, "Stage 1: immediate buy+sell realized profit reflects both buy & sell fees (pnl=%d cash_delta=%d)" % [st_fee.stock_realized_profit, cash_loss_rt])

	# (b) TurnEngine.advance_month aggregates multi-product catalog retires (turn 48) and unlocks (turn 108) without dropping
	var expected_ret_48: int = 0
	var expected_unl_108: int = 0
	for cp_item in data.catalog_products:
		if int(cp_item.get("retire_month", -1)) == 48:
			expected_ret_48 += 1
		if int(cp_item.get("release_month", -1)) == 108:
			expected_unl_108 += 1
	_assert(expected_ret_48 >= 2, "Stage 1 precondition: turn 48 has multi-product retirements (got %d)" % expected_ret_48)
	var st_agg: GameState = TurnEngine.create_new_game(data, "heir", "批量上下架验证", 202606)
	st_agg.cash = 500000
	st_agg.year = 1987
	st_agg.month = 12
	st_agg.turn_index = 47
	var evs_48: Array = TurnEngine.advance_month(st_agg, data)
	var ret_agg_ev: Dictionary = {}
	for ev_i in evs_48:
		if String(ev_i.get("type", "")) == "catalog_retired":
			ret_agg_ev = ev_i
	_assert(not ret_agg_ev.is_empty() and String(ret_agg_ev.get("text", "")).find("等 %d 款" % expected_ret_48) != -1, "Stage 1: turn 48 aggregates all %d retired products cleanly (%s)" % [expected_ret_48, String(ret_agg_ev.get("text", ""))])
	if expected_unl_108 >= 2:
		st_agg.year = 1992
		st_agg.month = 12
		st_agg.turn_index = 107
		var evs_108: Array = TurnEngine.advance_month(st_agg, data)
		var unl_agg_ev: Dictionary = {}
		for ev_u in evs_108:
			if String(ev_u.get("type", "")) == "catalog_unlock":
				unl_agg_ev = ev_u
		_assert(not unl_agg_ev.is_empty() and String(unl_agg_ev.get("text", "")).find("等 %d 款" % expected_unl_108) != -1, "Stage 1: turn 108 aggregates all %d unlocked products cleanly (%s)" % [expected_unl_108, String(unl_agg_ev.get("text", ""))])

	# (c) NpcEventSim.apply_npc_choice for boost_rd/boost_sales when staff already fired does NOT deduct cash and closes cleanly
	var st_fired: GameState = TurnEngine.create_new_game(data, "heir", "离职事件校验", 202607)
	st_fired.cash = 80000
	var f_cands: Array = TalentSim.available_candidates(st_fired, data)
	var f_tid: int = int(f_cands[0]["id"])
	TalentSim.hire_talent(st_fired, data, f_tid, "lab")
	TalentSim.fire_talent(st_fired, f_tid)
	var cash_f0: int = st_fired.cash
	var res_f0: int = st_fired.npc_events_resolved
	st_fired.pending_npc_event = {
		"kind": "rd_breakthrough", "staff_id": f_tid, "staff_name": "已离职研发",
		"choices": [{"label": "批准攻坚预算", "action": "boost_rd", "cost": 6000}],
	}
	var r_fired_rd: Dictionary = NpcEventSim.apply_npc_choice(st_fired, 0)
	_assert(bool(r_fired_rd["ok"]) and st_fired.cash == cash_f0 and st_fired.pending_npc_event.is_empty() and st_fired.npc_events_resolved == res_f0 + 1, "Stage 1: fired-staff boost_rd closes cleanly without deducting cash")
	st_fired.pending_npc_event = {
		"kind": "sales_opportunity", "staff_id": f_tid, "staff_name": "已离职销售",
		"choices": [{"label": "批准展台预算", "action": "boost_sales", "cost": 4500}],
	}
	var r_fired_sl: Dictionary = NpcEventSim.apply_npc_choice(st_fired, 0)
	_assert(bool(r_fired_sl["ok"]) and st_fired.cash == cash_f0 and st_fired.pending_npc_event.is_empty() and st_fired.npc_events_resolved == res_f0 + 2, "Stage 1: fired-staff boost_sales closes cleanly without deducting cash")

	# (d) NpcEventSim.rival_ceo_name maps renamed 博雅照排公司 to 王教授（首席顾问）
	_assert(NpcEventSim.rival_ceo_name({"id": 2, "name": "博雅照排公司"}) == "王教授（首席顾问）", "Stage 1: rival_ceo_name returns 王教授（首席顾问） for 博雅照排公司")

	# 1c. Audit regression tests (salvage 1x, winter arbitrage, ledger parity, flash-sale reset, pricing, rd_bonus cap, ProfileStore safety)
	# (1) Own-product auto-retirement salvage credits cash & ledger exactly once (not 2x)
	var st_sal: GameState = TurnEngine.create_new_game(data, "tsinghua", "残值校验", 7001)
	st_sal.auto_restock_enabled = false
	st_sal.own_products.append({
		"id": 901, "name": "旧版系统 1.0", "category_id": 0, "kind": "software",
		"sell_price": 500, "fair_price": 500, "unit_cost": 100, "stock": 20, "stock_cost": 2000,
		"weighted_score": 60, "age_months": 200, "awareness": 10.0, "ad_tier": 0, "channel": 0,
		"bug_risk": 0, "version": 1, "peak_monthly_sales": 0,
	})
	st_sal.reset_month_ledger()
	var sal_cash0: int = st_sal.cash
	var sal_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	sal_rng.seed = 7001
	var sal_ev: Array = []
	var sal_res: Dictionary = MarketSim.settle_monthly_market(st_sal, data, sal_rng, sal_ev)
	var sal_rev: int = int(sal_res.get("revenue", 0))
	var sal_cash_gain: int = st_sal.cash - sal_cash0
	_assert(st_sal.own_products.is_empty(), "Audit #1: expired own product auto-retires")
	_assert(sal_cash_gain == sal_rev, "Audit #1: own-product retirement salvage credits cash once (gain=%d rev=%d)" % [sal_cash_gain, sal_rev])
	_assert(int(st_sal.month_ledger.get("sales_revenue", 0)) == sal_rev, "Audit #1: sales_revenue ledger matches settled revenue")

	# (2) Winter buy/sell arbitrage impossible + purchase rep deduplicated
	var st_win: GameState = TurnEngine.create_new_game(data, "speculator", "寒冬校验", 7002)
	st_win.year = 2008
	st_win.month = 6
	st_win.cash = 100000000
	var lm_win: Dictionary = data.landmarks_by_id[2] as Dictionary
	var win_cash0: int = st_win.cash
	var win_rep0: int = st_win.reputation
	var r_buy1: Dictionary = EstateSim.buy_landmark(st_win, data, 2, "hq")
	var buy_spent: int = win_cash0 - st_win.cash
	var rep_after_b1: int = st_win.reputation
	var est_sale_w: int = EstateSim.estimate_sale_price(lm_win, "owned", 2008, 6)
	_assert(bool(r_buy1["ok"]) and est_sale_w < buy_spent, "Audit #2: winter sale price (%d) < winter buy price (%d)" % [est_sale_w, buy_spent])
	var r_sell1: Dictionary = EstateSim.sell_owned_site(st_win, data, 2)
	_assert(bool(r_sell1["ok"]) and st_win.cash < win_cash0, "Audit #2: winter buy->sell round-trip produces net loss (no arbitrage)")
	var r_buy2: Dictionary = EstateSim.buy_landmark(st_win, data, 2, "hq")
	_assert(bool(r_buy2["ok"]) and rep_after_b1 > win_rep0 and st_win.reputation == rep_after_b1, "Audit #2: repeat buy of same landmark awards +0 extra rep")

	# (3) Ledger parity: sign_agency, restock_and_fulfill_order, era-event debt split, rival_bid_sell COGS
	var st_led: GameState = TurnEngine.create_new_game(data, "speculator", "账本校验", 7003)
	st_led.cash = 500000
	st_led.reset_month_ledger()
	var c0_ag: int = st_led.cash
	var cat_avail: Array = MarketSim.available_catalog(st_led, data)
	var ag_pid: int = int(cat_avail[0]["pid"])
	var r_ag: Dictionary = MarketSim.sign_agency(st_led, data, ag_pid, 20)
	var spent_ag: int = c0_ag - st_led.cash
	var rec_ag: int = int(st_led.month_ledger.get("operating_expense", 0)) + int(st_led.month_ledger.get("inventory_purchase", 0))
	_assert(bool(r_ag["ok"]) and spent_ag == rec_ag, "Audit #6: sign_agency cash spent (%d) == opex+inv_purchase (%d)" % [spent_ag, rec_ag])

	st_led.reset_month_ledger()
	var ag_obj: Dictionary = st_led.agencies[0]
	ag_obj["stock"] = 0
	st_led.pending_orders = [{"id": 501, "product_key": "ag:%d" % ag_pid, "product_name": String(ag_obj["name"]), "qty": 10, "unit_price": int(ag_obj["sell_price"]), "client_name": "测试单位", "expires_in": 2}]
	var c0_ord: int = st_led.cash
	var r_ord: Dictionary = MarketSim.restock_and_fulfill_order(st_led, 501)
	var ord_inv: int = int(st_led.month_ledger.get("inventory_purchase", 0))
	var ord_rev: int = int(st_led.month_ledger.get("sales_revenue", 0))
	_assert(bool(r_ord["ok"]) and (st_led.cash - c0_ord) == (ord_rev - ord_inv), "Audit #6: restock_and_fulfill_order records inventory_purchase once")

	st_led.reset_month_ledger()
	st_led.pending_era_event = {"id": "test_loan_ev", "title": "测试信贷", "choices": [{"label": "借贷", "cash": 50000, "debt": 30000}]}
	var d0_era: int = st_led.debt
	var r_era: Dictionary = ProgressionSim.apply_era_choice(st_led, 0)
	_assert(bool(r_era["ok"]) and st_led.debt == d0_era + 30000 and st_led.debt_cycle_peak >= st_led.debt, "Audit #6/#17: era choice add_debt updates debt_cycle_peak")
	_assert(int(st_led.month_ledger.get("financing_in", 0)) == 30000 and int(st_led.month_ledger.get("non_operating", 0)) == 20000, "Audit #6: era choice splits financing_in and non_operating cleanly")

	# (4) Raising agency price clears flash_sale_months
	ag_obj["flash_sale_months"] = 2
	var cur_ag_p: int = int(ag_obj["sell_price"])
	var r_pr_up: Dictionary = MarketSim.set_agency_price(st_led, ag_pid, cur_ag_p + 100)
	_assert(bool(r_pr_up["ok"]) and int(ag_obj.get("flash_sale_months", -1)) == 0, "Audit #9a: raising agency price clears active flash_sale_months")

	# (5) best_price_ratio increases monotonically with cost_ratio and fee_rate
	var br_low_c: float = MarketSim.best_price_ratio(1.0, 0.20, 0.0)
	var br_hi_c: float = MarketSim.best_price_ratio(1.0, 0.70, 0.0)
	var br_no_fee: float = MarketSim.best_price_ratio(1.0, 0.40, 0.0)
	var br_hi_fee: float = MarketSim.best_price_ratio(1.0, 0.40, 0.15)
	_assert(br_hi_c > br_low_c, "Audit #13: best_price_ratio rises with cost_ratio (%.3f > %.3f)" % [br_hi_c, br_low_c])
	_assert(br_hi_fee > br_no_fee, "Audit #13: best_price_ratio rises with channel fee_rate (%.3f > %.3f)" % [br_hi_fee, br_no_fee])

	# (6) state.rd_bonus respects GameState.RD_BONUS_CAP
	var st_cap: GameState = TurnEngine.create_new_game(data, "tsinghua", "研发上限校验", 7004)
	st_cap.year = 1998
	st_cap.cash = 5000000
	st_cap.reputation = 80
	st_cap.rd_bonus = GameState.RD_BONUS_CAP - 0.01
	var r_sum: Dictionary = RivalrySim.host_industry_summit(st_cap)
	_assert(bool(r_sum["ok"]) and st_cap.rd_bonus <= GameState.RD_BONUS_CAP + 0.0001, "Audit #14: host_industry_summit caps rd_bonus at RD_BONUS_CAP (%.3f)" % st_cap.rd_bonus)

	# (7) ProfileStore sanitizes corrupted hall_of_fame and unlocks run achievements
	var tmp_prof: String = "user://_audit_test_profile.cfg"
	var bad_cfg: ConfigFile = ConfigFile.new()
	bad_cfg.set_value("profile", "hall_of_fame", ["corrupted_string", 12345, {"company_name": "正常科技", "score": 88}])
	bad_cfg.save(tmp_prof)
	var loaded_p: Dictionary = ProfileStore.load_profile(tmp_prof)
	var clean_hof: Array = loaded_p.get("hall_of_fame", []) as Array
	_assert(clean_hof.size() == 1 and String((clean_hof[0] as Dictionary).get("company_name", "")) == "正常科技", "Audit #15b: ProfileStore drops non-Dictionary hall_of_fame entries")
	var st_ach: GameState = TurnEngine.create_new_game(data, "speculator", "成就校验", 7005)
	st_ach.cash = 2000000
	st_ach.ipo_completed = true
	st_ach.total_own_products_launched = 1
	var new_achs: Array[String] = ProfileStore.evaluate_run_achievements(st_ach, data, {}, tmp_prof)
	_assert(new_achs.has("ach_first_million") and new_achs.has("ach_first_own_prod") and new_achs.has("ach_ipo_bell"), "Audit #16: ProfileStore evaluates core run achievements (%s)" % str(new_achs))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_prof))

	# 2. Multi-route 43-year (516 months, 1984 -> 2026) balance simulations!
	var routes: Array = [
		{"id": "speculator", "name": "实业+自研+IPO标准线", "seed": 1984},
		{"id": "tsinghua", "name": "高校极客研发冲刺线", "seed": 1988},
		{"id": "comeback", "name": "高利贷硬核逆袭线", "seed": 1992},
	]
	for rt in routes:
		var sim_st: GameState = _run_43_year_route(data, String(rt["id"]), int(rt["seed"]))
		var ev_final: Dictionary = ProgressionSim.evaluate_final_score(sim_st, data)
		var total_own_p: int = maxi(sim_st.own_products.size(), sim_st.total_own_products_launched)
		print("[43Y Route: %s] End=%s Completed43Y=%s Bankrupt=%s Cash=%s NetWorth=%s OwnProd=%d(Live=%d) IPO=%s Milestones=%d/%d Grade=%s" % [
			String(rt["name"]), sim_st.date_string(), str(sim_st.completed_43_years), str(sim_st.bankrupt),
			ThemeFactory.fmt_compact_money(sim_st.cash), ThemeFactory.fmt_compact_money(sim_st.net_worth(data)),
			total_own_p, sim_st.own_products.size(), str(sim_st.ipo_completed), sim_st.achieved_milestones.size(), data.milestones.size(), String(ev_final["grade"])
		])
		_assert(not sim_st.bankrupt, "Route %s went bankrupt!" % String(rt["name"]))
		_assert(sim_st.completed_43_years, "Route %s did not complete 43 years!" % String(rt["name"]))
		_assert(sim_st.ipo_completed, "Route %s should reach IPO within 43 years" % String(rt["name"]))
		_assert(total_own_p >= 6, "Route %s should develop multiple products across eras (got %d)" % [String(rt["name"]), total_own_p])
		_assert(sim_st.achieved_milestones.size() >= 7, "Route %s should unlock >=7 milestones (got %d)" % [String(rt["name"]), sim_st.achieved_milestones.size()])
		_assert(sim_st.triggered_event_ids.size() == data.era_events.size(), "Route %s should experience all %d era events (got %d)" % [String(rt["name"]), data.era_events.size(), sim_st.triggered_event_ids.size()])

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _run_43_year_route(data: DataLoader, protag_id: String, seed_v: int) -> GameState:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "测试科技", seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		# Handle era events automatically
		if not st.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st, 0 if st.cash > 250000 else 1)
		# Pay down high-interest debt aggressively
		if st.debt > 0 and st.cash > 45000:
			TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))
		# Hire initial core staff
		if st.staff.size() < 4 and st.cash > 12000:
			var cands: Array = TalentSim.available_candidates(st, data)
			if not cands.is_empty():
				TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales")
		# Keep loyalty healthy
		for emp in st.staff:
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15)
		# Sign early agency to generate cashflow
		if st.agencies.size() < 2:
			var avail: Array = MarketSim.available_catalog(st, data)
			for p in avail:
				if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.55:
					MarketSim.sign_agency(st, data, int(p["pid"]), 20)
					break
		# Restock & fulfill orders
		for od in st.pending_orders.duplicate():
			var pk: String = String(od["product_key"])
			if pk.begins_with("ag:"):
				MarketSim.restock_agency(st, int(pk.substr(3)), int(od["qty"]))
			MarketSim.fulfill_order(st, int(od["id"]))
		for ag in st.agencies:
			if int(ag["months_left"]) <= 2 and st.cash > 25000:
				MarketSim.renew_agency(st, data, int(ag["pid"]))
			if int(ag["stock"]) < 35 and st.cash > int(ag["cost_price"]) * 60:
				MarketSim.restock_agency(st, int(ag["pid"]), 50)
		for op in st.own_products:
			if int(op["stock"]) < 50 and st.cash > int(op["unit_cost"]) * 120:
				OperationsSim.restock_own_product(st, int(op["id"]), 100)
		# Develop new era products across 43 years
		if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash > 90000 and m % 28 == 2:
			var cats: Array = OperationsSim.available_categories(st, data)
			var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
			var dims: Array = pick_c.get("dims", [])
			var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
			OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
		# Expand estate & buy flagship tower
		if st.owned_sites.size() < 2 and st.cash > 120000:
			EstateSim.lease_landmark(st, data, 0, "store")
		if st.cash > 650000 and st.owned_sites.size() < 3:
			EstateSim.buy_landmark(st, data, 2, "hq")
		# Stock investment & IPO
		if m == 24 and st.cash > 150000:
			StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
		if m == 96 and int(st.stocks[0]["held_shares"]) > 0:
			StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"]))
		if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
			StockSim.execute_ipo(st, data)
		# Rivalry shield & lawsuits
		if not st.legal_shield_active and st.cash > 400000:
			RivalrySim.toggle_legal_shield(st)
		for lw in st.active_lawsuits.duplicate():
			RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
		TurnEngine.advance_month(st, data)
	return st
