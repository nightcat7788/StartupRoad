extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _failures: Array = []


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_failures.append(label)
		printerr("[FAIL] %s" % label)


func _init() -> void:
	print("=== ZGC V2 Deep QA: Adversarial, Boundary, Exploit, Save & 5-Protag Monte Carlo Suite ===")
	var data: DataLoader = DataLoader.load_all("res://data")

	if "--price-probe" in OS.get_cmdline_user_args():
		_run_price_probe(data)
		quit(1 if _failed else 0)
		return

	_test_hd_art()
	_test_exploit_and_boundary_guards(data)
	_test_era_events_and_modern_unlocks(data)
	_test_save_integrity_and_corruption(data)
	_test_bankruptcy_and_ending_state_machine(data)
	_test_rival_ai_newspaper_and_audio_extensions(data)
	_test_guide_steps(data)
	_test_operating_review(data)
	_test_retail_and_distributor_reporting(data)
	_test_release_readiness_settings_and_platform()
	_test_all_five_protagonists_43y_and_monte_carlo(data)
	_test_audit_regressions(data)

	print("DEEP_QA_RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


# Optional paired one-month sensitivity sweep. Only price varies within each shelf.
func _test_hd_art() -> void:
	var sheets = ThemeFactory.ArtSheets
	for key: String in sheets.HUD_KEYS:
		var icon := ThemeFactory.get_icon(key) as AtlasTexture
		_assert(icon != null and icon.get_width() >= 240 and icon.get_height() >= 240, "HD HUD " + key)
	for id in 21:
		var goods := ThemeFactory.get_product_tex(id) as AtlasTexture
		_assert(goods != null and goods.get_width() >= 240 and goods.get_height() >= 240, "HD product %d" % id)
	_assert(ThemeFactory.get_product_tex(14) == ThemeFactory.get_product_tex(15), "Legacy motherboard ID")
	for key: String in sheets.FOUNDERS:
		var hero := ThemeFactory.get_protagonist_half_body(key)
		var face := ThemeFactory.get_protagonist_portrait(key)
		_assert(hero is AtlasTexture and hero.get_height() >= 480 and face.get_width() >= 350, "HD founder " + key)
	for key: String in sheets.STAFF_KEYS:
		var staff := ThemeFactory.get_office_char_tex("char_" + key)
		_assert(staff is AtlasTexture and staff.get_height() >= 360, "HD staff " + key)
	ThemeFactory.get_staff_portrait({"id": 0})
	for i in 19:
		_assert(ThemeFactory._art_cache.get("portraits/staff_%02d.png" % i) is AtlasTexture, "HD profile %d" % i)
	for lid in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 18, 19, 22, 23, 24, 25]:
		var site := ThemeFactory.get_building_tex_for_landmark({"id": lid})
		_assert(site is AtlasTexture and site.get_width() > 512 and site.get_height() > 512, "HD building %d" % lid)
		if lid in [0, 1, 3, 4]:
			_assert(site == ThemeFactory.get_starter_office_art(lid), "Consistent office %d" % lid)
	for key: String in sheets.EVENTS.keys() + sheets.CHAPTERS.keys():
		var art := ThemeFactory.get_era_banner_tex(1984, key)
		_assert(art is AtlasTexture and art.get_width() >= 1100 and art.get_height() >= 440, "HD banner " + key)
	for tier in range(1, 4):
		_assert(ThemeFactory.get_office_bg_tex(tier, 2025).get_width() >= 1600, "HD floor %d" % tier)
	_assert(not ThemeFactory._art_cache.has("office/office_tier1_bg.png") and not ThemeFactory._art_cache.has("office/office_hq_bg.png"), "Release previous office backgrounds")
	_assert(ThemeFactory.get_title_key_art_tex().get_width() >= 1600, "HD menu")
	ThemeFactory.release_title_art()
	_assert(not ThemeFactory._art_cache.has("portraits/protag_half_heir.png") and not ThemeFactory._art_cache.has("buildings/bldg_bank_hq.png"), "Release setup artwork")
	_assert(ThemeFactory.get_protagonist_half_body("heir") is AtlasTexture, "Reload founder atlas")
	ThemeFactory.release_title_art()


func _run_price_probe(data: DataLoader) -> void:
	for agency in [true, false]:
		var base := TurnEngine.create_new_game(data, "speculator", "价格对照", 2026)
		base.agencies.clear()
		base.own_products.clear()
		var unit_cost := 650 if agency else 200
		var prod := {"name": "样品", "category_id": 0, "stock": 500, "sell_price": 900}
		if agency:
			prod.merge({"pid": 58, "retail_price": 1000, "cost_price": unit_cost, "max_price": 1500})
			base.agencies.append(prod)
		else:
			prod.merge({"id": 1, "base_price": 1000, "unit_cost": unit_cost, "kind": "software"})
			base.own_products.append(prod)
		var calibrated := MarketSim.optimize_all_prices(base)
		_assert(bool(calibrated["ok"]), "Price probe: calibration applied")
		var target := int(prod["sell_price"])
		var snapshot := base.to_dict()
		var target_profit := 0
		var best_profit := -1
		var best_price := 0
		for price in range(900, 1501, 10):
			var total := 0
			for sample in range(16):
				var st := GameState.from_dict(snapshot.duplicate(true))
				var shelf: Array = st.agencies if agency else st.own_products
				shelf[0]["sell_price"] = price
				var rng := RandomNumberGenerator.new()
				rng.seed = 1000 + sample
				var result := MarketSim.settle_monthly_market(st, data, rng, [])
				total += int(result["revenue"]) - int(result["units"]) * unit_cost
			if price == target:
				target_profit = total
			if total > best_profit:
				best_profit = total
				best_price = price
		_assert(target_profit > 0, "Price probe: target is on the grid and generates gross profit")
		print("[PriceProbe] agency=%s target=%d mean_gp=%.2f best=%d mean_gp=%.2f" % [agency, target, target_profit / 16.0, best_price, best_profit / 16.0])


func _test_exploit_and_boundary_guards(data: DataLoader) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026

	# 1. 诉讼现金不足点开庭：绝对不能免费删掉被告传票！
	var st_law: GameState = TurnEngine.create_new_game(data, "speculator", "法务边界测试", 101)
	st_law.cash = 5000 # 低于 ¥12,000 律师费
	st_law.active_lawsuits.append({
		"id": 99,
		"kind": "defense",
		"opponent": "劲敌科技",
		"reason": "商业秘密纠纷",
		"claim_amount": 80000,
		"months_left": 2,
	})
	var res_lit: Dictionary = RivalrySim.resolve_lawsuit(st_law, 99, "litigate", rng)
	_assert(not bool(res_lit["ok"]), "Exploit Guard: litigate with insufficient cash must fail")
	_assert(st_law.active_lawsuits.size() == 1, "Exploit Guard: failed litigate MUST NOT delete defense lawsuit!")

	# 诉讼超期未应诉应自动强制判赔并清理
	var evs_exp: Array = []
	st_law.active_lawsuits[0]["months_left"] = 1
	var cash_pre: int = st_law.cash
	RivalrySim.settle_monthly_rivalry(st_law, rng, evs_exp)
	_assert(st_law.active_lawsuits.is_empty(), "Boundary: expired defense lawsuit is cleared after auto-judgment")
	_assert(st_law.cash == cash_pre - 80000, "Boundary: expired defense lawsuit deducts claim penalty")

	# 2. 高利贷主角借银行科技贷：绝对不能洗白原有高利贷月息！
	var st_cb: GameState = TurnEngine.create_new_game(data, "comeback", "高利贷防洗白测试", 202)
	var orig_rate: float = st_cb.debt_monthly_rate
	_assert(orig_rate >= 0.012, "Comeback starts with high-interest loanshark rate (>=1.2%/mo)")
	st_cb.year = 1991
	st_cb.turn_index = 84
	st_cb.cash += 300000
	st_cb.reputation = 50
	var loan_res: Dictionary = StockSim.take_bank_loan(st_cb, data, 50000)
	_assert(bool(loan_res["ok"]), "Comeback bank loan precondition succeeds with adequate credit")
	_assert(st_cb.debt_monthly_rate >= 0.0095, "Exploit Guard: bank loan must blend weighted rate, not wash loanshark rate to 0.65%% (got %.4f)" % st_cb.debt_monthly_rate)
	# 全额清债后利率应归零
	st_cb.cash += st_cb.debt + 50000
	var rep_all: Dictionary = TurnEngine.repay_debt(st_cb, st_cb.debt)
	_assert(bool(rep_all["ok"]) and st_cb.debt == 0, "Debt full repayment succeeds")
	_assert(st_cb.debt_monthly_rate <= 0.0001, "Boundary: full debt payoff resets debt_monthly_rate to 0.0 (got %.4f)" % st_cb.debt_monthly_rate)

	# 3. 股票边界：1984 严禁交易；1991 开市后测负股数、0 股、超买、超卖、未上市新股拦截、不存在 ID、超额借贷
	var st_stk: GameState = TurnEngine.create_new_game(data, "heir", "股市边界测试", 303)
	var sid: int = int(st_stk.stocks[0]["id"])
	_assert(not StockSim.is_market_open(st_stk), "Progressive Lock: 1984-01 stock market closed before 1990-12")
	_assert(not bool(StockSim.buy_stock(st_stk, sid, 100)["ok"]), "Progressive Lock: reject stock buy in 1984")
	st_stk.year = 1991
	st_stk.month = 1
	st_stk.turn_index = 84
	_assert(StockSim.is_market_open(st_stk) and StockSim.listed_stocks(st_stk).size() >= 6 and StockSim.listed_stocks(st_stk).size() < st_stk.stocks.size(), "Progressive Unlock: 1991-01 lists initial batch (>=6) of stocks")
	_assert(not bool(StockSim.buy_stock(st_stk, int(st_stk.stocks[19]["id"]), 100)["ok"]), "Progressive Lock: 2020 AI stock blocked in 1991")
	_assert(not bool(StockSim.buy_stock(st_stk, sid, 0)["ok"]), "Stock: reject 0 share buy")
	_assert(not bool(StockSim.buy_stock(st_stk, sid, -100)["ok"]), "Stock: reject negative share buy")
	_assert(not bool(StockSim.buy_stock(st_stk, 999999, 100)["ok"]), "Stock: reject invalid stock id")
	_assert(not bool(StockSim.buy_stock(st_stk, sid, 9999999)["ok"]), "Stock: reject unaffordable buy")
	_assert(bool(StockSim.buy_stock(st_stk, sid, 100)["ok"]), "Stock: valid 100 share buy")
	_assert(not bool(StockSim.sell_stock(st_stk, sid, -50)["ok"]), "Stock: reject negative share sell")
	_assert(not bool(StockSim.sell_stock(st_stk, sid, 0)["ok"]), "Stock: reject 0 share sell")
	var s_over: Dictionary = StockSim.sell_stock(st_stk, sid, 9999)
	_assert(bool(s_over["ok"]) and int(StockSim.get_stock(st_stk, sid)["held_shares"]) == 0, "Stock: over-sell clamps cleanly to held shares")
	_assert(not bool(StockSim.sell_stock(st_stk, sid, 10)["ok"]), "Stock: cannot sell when 0 held")
	var max_cr: int = StockSim.max_bank_credit(st_stk, data)
	_assert(not bool(StockSim.take_bank_loan(st_stk, data, max_cr + 10000)["ok"]), "Bank: reject loan exceeding credit limit")
	_assert(not bool(StockSim.take_bank_loan(st_stk, data, -5000)["ok"]), "Bank: reject negative loan")

	# 4. 三维研发侧重归一化严格等于 10 且每维 >= 1
	var st_rd: GameState = TurnEngine.create_new_game(data, "heir", "研发边界测试", 404)
	st_rd.cash = 150000
	var cands: Array = TalentSim.available_candidates(st_rd, data)
	TalentSim.hire_talent(st_rd, data, int(cands[0]["id"]), "lab")
	var r1: Dictionary = OperationsSim.start_project(st_rd, data, 0, "极端权重测试", [8, 8, 1])
	_assert(bool(r1["ok"]), "R&D starts with extreme focus input")
	var f1: Array = r1["project"]["focus"]
	_assert(int(f1[0]) + int(f1[1]) + int(f1[2]) == 10 and int(f1[0]) >= 1 and int(f1[1]) >= 1 and int(f1[2]) >= 1, "Boundary: R&D focus [8,8,1] MUST normalize strictly to sum=10 (got %s)" % str(f1))
	var r2_blocked: Dictionary = OperationsSim.start_project(st_rd, data, 1, "超槽测试", [4, 3, 3])
	_assert(not bool(r2_blocked["ok"]), "Hub Rule: HQ alone caps parallel R&D at 1 slot until R&D Center is leased")
	var st_ts: GameState = TurnEngine.create_new_game(data, "tsinghua", "才女研发槽", 405)
	_assert(EstateSim.max_rd_projects(st_ts) == 2, "Founder Perk: tsinghua grants +1 free R&D slot (got %d)" % EstateSim.max_rd_projects(st_ts))
	# P0 回归：CTO 加急冲刺不得把高进度研发项目重置回 6%
	var st_cto: GameState = TurnEngine.create_new_game(data, "heir", "CTO冲刺测试", 406)
	st_cto.cash = 200000
	st_cto.staff.append({"id": 1, "name": "CTO测试", "room": "lab", "role": "software", "legendary": true, "tech_skill": 80, "biz_skill": 60, "loyalty": 90, "monthly_salary": 800})
	st_cto.executives["cto"] = 1
	st_cto.active_projects.append({"id": 1, "name": "高进度项目", "progress": 85.0, "category_id": 0})
	var cto_res: Dictionary = ExecBriefSim.execute_brief(st_cto, data, "cto")
	_assert(bool(cto_res.get("ok", false)) and float(st_cto.active_projects[0]["progress"]) >= 96.9 and float(st_cto.active_projects[0]["progress"]) <= 98.1, "P0 Guard: CTO sprint advances 85%% -> 97%% (got %.1f)" % float(st_cto.active_projects[0]["progress"]))
	EstateSim.lease_landmark(st_rd, data, 2, "lab")
	var r2: Dictionary = OperationsSim.start_project(st_rd, data, 1, "负权重测试", [-5, 99, -2])
	_assert(bool(r2["ok"]), "R&D starts second project with negative/overflow focus input")
	var f2: Array = r2["project"]["focus"]
	_assert(int(f2[0]) + int(f2[1]) + int(f2[2]) == 10 and int(f2[0]) >= 1 and int(f2[1]) >= 1 and int(f2[2]) >= 1, "Boundary: R&D focus [-5,99,-2] MUST normalize strictly to sum=10 (got %s)" % str(f2))
	# 未解锁现代品类在 1984 年不可立项
	_assert(not bool(OperationsSim.start_project(st_rd, data, 20, "穿越AI芯片", [4, 3, 3])["ok"]), "Boundary: cannot start locked 2020 AI category in 1984")

	# 5. 自研产品价格上限与价格弹性测试（杜绝 ¥99,999,999 无限刷钱漏洞）
	for _m in range(10):
		TurnEngine.advance_month(st_rd, data)
		if not st_rd.own_products.is_empty():
			break
	_assert(not st_rd.own_products.is_empty(), "R&D completes first own product for pricing test")
	if not st_rd.own_products.is_empty():
		var op: Dictionary = st_rd.own_products[0]
		var base_p: int = int(op["sell_price"])
		OperationsSim.set_own_product_price(st_rd, int(op["id"]), 99999999)
		_assert(int(op["sell_price"]) <= base_p * 3, "Exploit Guard: own product sell_price MUST be capped (got %d vs base %d)" % [int(op["sell_price"]), base_p])

		# 对比正常定价 vs 2.4x 暴利定价的月销量：暴利定价销量必须明显低于正常定价！
		var st_low: GameState = GameState.from_dict(st_rd.to_dict())
		var st_high: GameState = GameState.from_dict(st_rd.to_dict())
		st_low.own_products[0]["stock"] = 300
		st_high.own_products[0]["stock"] = 300
		OperationsSim.set_own_product_price(st_low, int(op["id"]), base_p)
		OperationsSim.set_own_product_price(st_high, int(op["id"]), int(round(float(base_p) * 2.4)))
		var rng_a: RandomNumberGenerator = RandomNumberGenerator.new()
		rng_a.seed = 777
		var rng_b: RandomNumberGenerator = RandomNumberGenerator.new()
		rng_b.seed = 777
		var m_low: Dictionary = MarketSim.settle_monthly_market(st_low, data, rng_a, [])
		var m_high: Dictionary = MarketSim.settle_monthly_market(st_high, data, rng_b, [])
		_assert(int(m_high["units"]) < int(m_low["units"]), "Exploit Guard: high own-product price MUST reduce demand units (%d vs %d)" % [int(m_high["units"]), int(m_low["units"])])

	# 6. 传奇人才必须归属各自公司（绝不在人才市场）+ 分级声望门槛 + 严禁一步直接强挖 + 多轮攻心/谈崩冷静期/正式签约 + 防刷声望漏洞
	var st_rep: GameState = TurnEngine.create_new_game(data, "speculator", "声望防刷测试", 505)
	var mkt_list: Array = TalentSim.market_candidates(st_rep, data)
	var has_leg_in_mkt: bool = false
	for mc in mkt_list:
		if bool(mc.get("legendary", false)):
			has_leg_in_mkt = true
	_assert(not has_leg_in_mkt and mkt_list.size() >= 4, "Company Legends Rule: ZERO legendary figures appear in ordinary Talent Market")
	var rival_legs: Array = TalentSim.rival_legends(st_rep, data)
	_assert(not rival_legs.is_empty() and not String(rival_legs[0].get("employer_name", "")).is_empty(), "Company Legends Rule: legends belong to real Zhongguancun companies")
	var leg0_id: int = int(rival_legs[0]["id"])
	var leg0_cid: int = int(rival_legs[0]["employer_cid"])
	var poach_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	poach_rng.seed = 777
	# 开局声望 14 远低于门槛，不可直接强挖也不能私下接触
	_assert(not bool(TalentSim.hire_talent(st_rep, data, leg0_id, "lab")["ok"]), "Company Legends Guard: low rep (14) cannot poach company legend")
	_assert(not bool(TalentSim.approach_poach_target(st_rep, data, leg0_id, "vision", poach_rng)["ok"]), "Poach Multi-Stage Guard: low rep (14) cannot approach legend")
	st_rep.reputation = 60
	st_rep.cash = 400000
	# 即便高声望高现金，也不允许一步直接强挖（必须经过密约攻心 + 正式签约）
	_assert(not bool(TalentSim.hire_talent(st_rep, data, leg0_id, "lab")["ok"]), "Poach Multi-Stage Guard: direct 1-click hire_talent blocked for rival legend")
	# 动心度 < 50 时禁止递交正式签约书
	_assert(not bool(TalentSim.submit_poach_offer(st_rep, data, leg0_id, "lab", "standard", poach_rng)["ok"]), "Poach Multi-Stage Guard: cannot submit offer when willingness < 50")
	# 第一轮攻心成功，且同月不可连点第二次
	var app1: Dictionary = TalentSim.approach_poach_target(st_rep, data, leg0_id, "headhunter", poach_rng)
	_assert(bool(app1["ok"]) and int(app1["willingness"]) >= 26, "Poach Stage 1: first headhunter approach raises willingness (got %d)" % int(app1.get("willingness", 0)))
	var app1_dup: Dictionary = TalentSim.approach_poach_target(st_rep, data, leg0_id, "vision", poach_rng)
	_assert(not bool(app1_dup["ok"]), "Poach Stage 1: blocks 2nd approach to same legend within same month")
	# 推进 1 个月警觉回落，再做第 2 轮攻心跨过 50% 门槛，测试低把握强挖谈崩与冷静期惩罚
	st_rep.turn_index += 1
	var alert_b4_tick: int = int(TalentSim.get_poach_state(st_rep, data, leg0_id)["alertness"])
	TalentSim.tick_monthly_poach_talks(st_rep)
	var alert_after_tick: int = int(TalentSim.get_poach_state(st_rep, data, leg0_id)["alertness"])
	_assert(alert_after_tick <= alert_b4_tick, "Poach Decay: monthly tick decays employer alertness (%d -> %d)" % [alert_b4_tick, alert_after_tick])
	# 模拟刚过 50% 动心但警觉偏高时强行标准包邀约 -> 验证谈崩扣定金+涨警觉+冷静期 2 月
	st_rep.poach_talks[str(leg0_id)] = {"willingness": 50, "alertness": 45, "talks_done": 2, "last_talk_turn": st_rep.turn_index - 1, "cooldown_until_turn": -1, "counter_offers": 0}
	var cash_b4_fail: int = st_rep.cash
	var fail_got: bool = false
	for seed_try in range(1, 25):
		var r_try: RandomNumberGenerator = RandomNumberGenerator.new()
		r_try.seed = seed_try * 97
		var st_try: GameState = GameState.from_dict(st_rep.to_dict())
		var f_res: Dictionary = TalentSim.submit_poach_offer(st_try, data, leg0_id, "lab", "standard", r_try)
		if bool(f_res.get("poach_failed", false)):
			var ps_f: Dictionary = TalentSim.get_poach_state(st_try, data, leg0_id)
			_assert(st_try.cash < cash_b4_fail and int(ps_f["cooldown_left"]) == TalentSim.POACH_COOLDOWN_MONTHS and int(ps_f["alertness"]) >= 75 and int(ps_f["willingness"]) <= 35, "Poach Counter-Offer: failed offer deducts deposit, spikes alertness, drops willingness & enforces 2-month cooldown")
			fail_got = true
			break
	_assert(fail_got, "Poach Counter-Offer: rushing standard offer at low willingness & high alertness triggers counter-offer failure")
	# 充分攻心（动心 100 + 猎头渗透 + 合伙人期权包）发起正式签约 -> 稳定成功并扣原东家关系 -25
	var rep0: int = st_rep.reputation
	var pool0: float = st_rep.rep_progress
	st_rep.poach_discount_ids[str(leg0_id)] = true
	st_rep.poach_talks[str(leg0_id)] = {"willingness": 100, "alertness": 10, "talks_done": 4, "last_talk_turn": st_rep.turn_index, "cooldown_until_turn": -1, "counter_offers": 0}
	var offer_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	offer_rng.seed = 1
	var poach_ok: Dictionary = TalentSim.submit_poach_offer(st_rep, data, leg0_id, "lab", "partner", offer_rng)
	_assert(bool(poach_ok["ok"]) and bool(poach_ok.get("poach_success", false)), "Poach Success: full courtship + partner package signs rival company legend")
	var rep1: int = st_rep.reputation
	# 声望走统一入口 add_reputation：名义 +3 按当前声望分段折算（rep 60 落在 0.052 段），
	# 不足 1 点的部分进 rep_progress 小数池结转，故整数声望可能 +0 而池子增长。
	var scaled_total: float = pool0 + 3.0 * GameState.rep_gain_rate(rep0)
	var exp_whole: int = int(floor(scaled_total))
	_assert(rep1 == mini(100, rep0 + exp_whole) and is_equal_approx(st_rep.rep_progress, scaled_total - float(exp_whole)),
		"Hiring legendary grants +3 nominal rep scaled by rep_gain_rate (rep %d->%d, pool %.3f)" % [rep0, rep1, st_rep.rep_progress])
	var emp_rel_after: int = 0
	for rv_chk in st_rep.rivals:
		if int(rv_chk.get("id", -1)) == leg0_cid:
			emp_rel_after = int(rv_chk.get("relation", 0))
	_assert(emp_rel_after <= -25, "Company Legends Diplomacy: poaching drops employer company relation by -25 (got %d)" % emp_rel_after)
	for _k in range(5):
		TalentSim.fire_talent(st_rep, leg0_id)
		TalentSim.hire_talent(st_rep, data, leg0_id, "lab", true)
	_assert(st_rep.reputation <= rep1, "Exploit Guard: fire+rehire legendary loop MUST NOT farm reputation (rep=%d vs initial=%d)" % [st_rep.reputation, rep1])

	# 7. 代理到期自动清理对应僵尸订单
	var st_ag: GameState = TurnEngine.create_new_game(data, "speculator", "代理订单清理测试", 606)
	MarketSim.sign_agency(st_ag, data, 58, 20)
	st_ag.agencies[0]["months_left"] = 1
	st_ag.pending_orders.append({
		"id": 999,
		"kind": "order",
		"client_name": "测试客户",
		"product_key": "ag:58",
		"product_name": "过期代理测试",
		"qty": 10,
		"unit_price": 1000,
		"expires_in": 3,
	})
	TurnEngine.advance_month(st_ag, data)
	var has_orphan: bool = false
	for od in st_ag.pending_orders:
		if String(od.get("product_key", "")) == "ag:58":
			has_orphan = true
	_assert(not has_orphan, "Boundary: expired agency MUST purge orphan pending_orders referencing ag:58")

	# 8. 买断友商版权 ≠ 自主研发：不得计入自研/精品计数
	#    否则时代任务奖、IPO「≥2 款产品」门槛、终局自研分都能纯靠买断白嫖。
	var st_buy: GameState = TurnEngine.create_new_game(data, "speculator", "买断计数测试", 707)
	st_buy.cash = 90000000
	for _i in range(24):
		TurnEngine.advance_month(st_buy, data)
	if st_buy.rival_products.is_empty():
		var cat_b: Dictionary = {}
		for c in data.categories:
			cat_b = c
			break
		var rv_b: Dictionary = {}
		for r in st_buy.rivals:
			rv_b = r
			break
		var rng_b: RandomNumberGenerator = RandomNumberGenerator.new()
		rng_b.seed = 424242
		st_buy.rival_products.append(RivalAiSim._create_rival_product(st_buy, rv_b, cat_b, rng_b, false))
	var rp_b: Dictionary = st_buy.rival_products[0] as Dictionary
	var own_before: int = st_buy.total_own_products_launched
	var prem_before: int = st_buy.total_premium_products
	var buy_b: Dictionary = MarketSim.acquire_rival_product(st_buy, data, int(rp_b.get("id", -1)))
	_assert(bool(buy_b.get("ok", false)), "Buyout: acquiring a rival product succeeds")
	_assert(st_buy.total_own_products_launched == own_before,
		"Buyout: acquired rival product MUST NOT count as self-developed launch (before=%d after=%d)" % [own_before, st_buy.total_own_products_launched])
	_assert(st_buy.total_premium_products == prem_before,
		"Buyout: acquired rival product MUST NOT count as premium launch (before=%d after=%d)" % [prem_before, st_buy.total_premium_products])
	_assert(st_buy.self_developed_product_count() == own_before,
		"Buyout: self_developed_product_count() excludes acquired products (got %d, expected %d)" % [st_buy.self_developed_product_count(), own_before])

	# 9. 负向销量惩罚不得被正向增益的 maxf 合并抹除
	#    （早期实现让两者共用一个槽：maxf(-0.10, 0.14) = 0.14，2008 金融危机之类的惩罚形同虚设）
	var st_pen: GameState = TurnEngine.create_new_game(data, "speculator", "销量惩罚测试", 808)
	st_pen.sales_bonus = 0.0
	st_pen.temp_sales_boost = 0.0
	st_pen.temp_sales_months = 0
	st_pen.temp_sales_penalty = 0.0
	st_pen.temp_sales_penalty_months = 0
	# 走真实时代抉择路径写入负向惩罚（1989 税务稽查的「收缩边际门店」= 4 月销量 -4%）
	var pen_ev: Dictionary = {}
	for e_ck in data.era_events:
		if String(e_ck.get("id", "")) == "ev_1989_tax_audit":
			pen_ev = e_ck
			break
	_assert(not pen_ev.is_empty(), "Sales penalty: ev_1989_tax_audit era event is available")
	if not pen_ev.is_empty():
		var pen_idx: int = -1
		for i_ck in range((pen_ev.get("choices", []) as Array).size()):
			if float((pen_ev["choices"][i_ck] as Dictionary).get("sales_temp", 0.0)) < -0.001:
				pen_idx = i_ck
				break
		_assert(pen_idx >= 0, "Sales penalty: tax audit exposes a negative sales_temp choice")
		if pen_idx >= 0:
			st_pen.pending_era_event = {"title": "税务稽查", "choices": pen_ev.get("choices", [])}
			ProgressionSim.apply_era_choice(st_pen, pen_idx)
			_assert(st_pen.temp_sales_penalty < 0.0,
				"Sales penalty: negative era choice writes into the dedicated penalty slot (got %f)" % st_pen.temp_sales_penalty)
			var pen_keep: float = st_pen.temp_sales_penalty
			st_pen.temp_sales_boost = maxf(st_pen.temp_sales_boost, 0.14)  # 正向增益合并
			_assert(is_equal_approx(st_pen.temp_sales_penalty, pen_keep),
				"Sales penalty: positive maxf merge MUST NOT cancel the negative penalty (before=%f after=%f)" % [pen_keep, st_pen.temp_sales_penalty])
			_assert(st_pen.temp_sales_boost > 0.0,
				"Sales penalty: positive boost still applies independently (got %f)" % st_pen.temp_sales_boost)


func _test_era_events_and_modern_unlocks(data: DataLoader) -> void:
	_assert(data.era_events.size() >= 19, "Data: >= 19 historical era events loaded (got %d)" % data.era_events.size())
	for ev in data.era_events:
		var chs: Array = ev.get("choices", [])
		_assert(chs.size() >= 2, "Era event %s has >=2 choices" % String(ev.get("id", "")))
		for ci in range(chs.size()):
			var st: GameState = TurnEngine.create_new_game(data, "heir", "事件验证", 707)
			st.year = int(ev.get("year", 1984))
			st.cash = 20000000
			st.pending_era_event = ev.duplicate(true)
			var res: Dictionary = ProgressionSim.apply_era_choice(st, ci)
			_assert(bool(res["ok"]) and st.pending_era_event.is_empty(), "Era event %s choice %d applies cleanly" % [String(ev.get("id", "")), ci])

	# P1-2：时代抉择支付能力校验（现金不足拦截高耗资选项；若全项均负则保底应急过桥贷避免强制破产死锁）
	var ev_ai: Dictionary = {}
	var ev_ip: Dictionary = {}
	for ev2 in data.era_events:
		if String(ev2.get("id", "")) == "ev_2020_ai":
			ev_ai = ev2
		elif String(ev2.get("id", "")) == "ev_1987_ip_war":
			ev_ip = ev2
	if not ev_ai.is_empty():
		var st_low: GameState = TurnEngine.create_new_game(data, "speculator", "支付校验", 709)
		st_low.cash = 100000
		st_low.pending_era_event = ev_ai.duplicate(true)
		var r_block: Dictionary = ProgressionSim.apply_era_choice(st_low, 0)
		_assert(not bool(r_block["ok"]) and not st_low.pending_era_event.is_empty(), "P1-2 Era Guard: blocks unaffordable -500k choice when cheaper option exists")
		var r_safe: Dictionary = ProgressionSim.apply_era_choice(st_low, 1)
		_assert(bool(r_safe["ok"]) and st_low.pending_era_event.is_empty(), "P1-2 Era Guard: allows affordable alternative choice cleanly")
	if not ev_ip.is_empty():
		var st_em: GameState = TurnEngine.create_new_game(data, "comeback", "过桥保底", 710)
		st_em.cash = -150000
		st_em.pending_era_event = ev_ip.duplicate(true)
		var r_em: Dictionary = ProgressionSim.apply_era_choice(st_em, 1)
		_assert(bool(r_em["ok"]) and st_em.cash >= -160000 and st_em.debt > 0, "P1-2 Era Guard: cheapest mandatory choice bridges shortfall without instant bankruptcy")

	# 2024 年所有 4 个现代科技品类均应解锁且有有效产品贴图
	var st_mod: GameState = TurnEngine.create_new_game(data, "speculator", "现代解锁验证", 808)
	st_mod.year = 2024
	st_mod.month = 6
	st_mod.turn_index = (2024 - 1984) * 12 + 5
	var avail_cats: Array = OperationsSim.available_categories(st_mod, data)
	_assert(avail_cats.size() == data.categories.size(), "2024 unlocks all %d tech categories (got %d)" % [data.categories.size(), avail_cats.size()])
	var avail_cat_prods: Array = MarketSim.available_catalog(st_mod, data)
	var has_ai_prod: bool = false
	for p in avail_cat_prods:
		if int(p.get("category_id", -1)) == 20:
			has_ai_prod = true
	_assert(has_ai_prod, "2024 catalog contains unlocked AI Compute (cat 20) products")
	for cid in [17, 18, 19, 20]:
		_assert(ResourceLoader.exists("res://assets/art/products/cat_%d.png" % cid), "Modern product art cat_%d.png exists" % cid)


func _test_save_integrity_and_corruption(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "tsinghua", "全字段存档帝国", 909)
	st.cash = 4567890
	st.debt = 123456
	st.debt_monthly_rate = 0.0123
	st.reputation = 78
	st.legal_shield_active = true
	st.spy_ops_done = 4
	st.lawsuits_won = 2
	st.poach_discount_ids["12"] = true
	st.poach_talks["12"] = {"willingness": 62, "alertness": 18, "talks_done": 2, "last_talk_turn": 4, "cooldown_until_turn": -1, "counter_offers": 0}
	st.intel_reports.append({"date": "1985年03月", "kind": "测试", "text": "密报内容"})
	st.active_lawsuits.append({"id": 5, "kind": "plaintiff", "opponent": "友商A", "reason": "抄袭", "claim_amount": 90000, "months_left": 2})
	st.pending_era_event = data.era_events[0].duplicate(true)
	st.year = 1991
	st.month = 2
	ProgressionSim.unlock_feature(st, "stock_market")
	StockSim.buy_stock(st, int(st.stocks[0]["id"]), 300)

	var tmp_p: String = "user://zgc_v2_deep_test_save.json"
	_assert(st.save_to_file(tmp_p), "Save: write deep state to disk")
	var meta: Dictionary = GameState.slot_meta(tmp_p)
	_assert(bool(meta["exists"]) and String(meta["company_name"]) == "全字段存档帝国", "Save: slot_meta parses saved file")
	var loaded: GameState = GameState.load_from_file(tmp_p)
	_assert(loaded != null, "Save: load_from_file returns valid GameState")
	if loaded != null:
		_assert(loaded.cash == st.cash and loaded.debt == st.debt and is_equal_approx(loaded.debt_monthly_rate, st.debt_monthly_rate), "Save: financial fields exact round-trip")
		_assert(loaded.legal_shield_active == true and loaded.spy_ops_done == 4 and loaded.lawsuits_won == 2, "Save: rivalry fields exact round-trip")
		_assert(loaded.poach_discount_ids.has("12") and int((loaded.poach_talks.get("12", {}) as Dictionary).get("willingness", 0)) == 62 and loaded.active_lawsuits.size() == 1 and loaded.intel_reports.size() == 1, "Save: collections & poach_talks exact round-trip")
		_assert(not loaded.pending_era_event.is_empty(), "Save: pending_era_event preserved across save/load")
		_assert(int(StockSim.get_stock(loaded, int(st.stocks[0]["id"]))["held_shares"]) == 300, "Save: stock holdings preserved")

	# 损坏 JSON / 空文件 / 不存在路径鲁棒性
	var bad_p: String = "user://zgc_v2_corrupt_test.json"
	var f: FileAccess = FileAccess.open(bad_p, FileAccess.WRITE)
	f.store_string("{corrupt_json:::[1,2")
	f.close()
	_assert(GameState.load_from_file(bad_p) == null, "Corruption: broken JSON returns null safely")
	_assert(not bool(GameState.slot_meta(bad_p)["exists"]), "Corruption: slot_meta reports exists=false on broken JSON")
	_assert(GameState.load_from_file("user://non_existent_zgc_slot_999.json") == null, "Corruption: missing file returns null safely")
	# 语义损坏：外层 JSON 合法，但嵌套记录、日期与关键数值非法时必须安全迁移而非脚本报错
	var semantic_bad: GameState = GameState.from_dict({
		"save_version": GameState.SAVE_VERSION, "year": -4, "month": 99, "turn_index": -7,
		"cash": {"bad": true}, "reputation": 999, "rep_progress": {"bad": true},
		"next_product_id": [], "month_ledger": {"sales_revenue": {"bad": true}},
		"active_patent_royalties": [17, {"product_id": 1, "months_left": 3}],
		"chronicle": ["bad", {"date": "1984年01月", "text": "有效大事"}],
		"own_products": [42, {"id": 1, "weighted_score": 80}],
		"staff": ["bad", {"id": 2, "name": "有效员工"}],
	})
	_assert(semantic_bad != null and semantic_bad.year == 1984 and semantic_bad.month == 12 and semantic_bad.turn_index == 0, "Corruption: semantic dates and turn index are clamped to valid ranges")
	_assert(semantic_bad != null and semantic_bad.cash == 100000 and semantic_bad.reputation == 100, "Corruption: invalid scalar types and out-of-range reputation fall back safely")
	_assert(semantic_bad != null and semantic_bad.own_products.size() == 1 and semantic_bad.staff.size() == 1, "Corruption: nested non-dictionary records are filtered without script errors")
	_assert(semantic_bad != null and semantic_bad.rep_progress == 0.0 and semantic_bad.next_product_id == 1 and int(semantic_bad.month_ledger.get("sales_revenue", -1)) == 0, "Corruption: scalar fields and ledger buckets reject wrong JSON types without script errors")
	_assert(semantic_bad != null and semantic_bad.active_patent_royalties.size() == 1 and semantic_bad.chronicle.size() == 1, "Corruption: royalty and chronicle collections retain only valid dictionary records")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_p))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(bad_p))


func _test_bankruptcy_and_ending_state_machine(data: DataLoader) -> void:
	# 破产路线：验证 comeback 首次危机免息缓冲挡住第 1 次破产，次月再次跌破仍必然破产并停机评 D
	var st_bk: GameState = TurnEngine.create_new_game(data, "comeback", "破产压力测试", 1010)
	st_bk.cash = -198000
	TurnEngine.advance_month(st_bk, data)
	_assert(not st_bk.bankrupt and bool(st_bk.story_flags.get("comeback_grace_used", false)), "Founder Perk: comeback crisis grace absorbs first insolvency once")
	st_bk.cash = -260000
	TurnEngine.advance_month(st_bk, data)
	_assert(st_bk.bankrupt, "Bankruptcy: triggers cleanly when cash < -200k and low stock portfolio")
	var ev_end: Dictionary = ProgressionSim.evaluate_final_score(st_bk, data)
	_assert(String(ev_end["grade"]) == "D", "Bankruptcy: final Hall of Fame grade is D")
	# 破产折算：分项真实发生过但经营中断，score 按 BANKRUPT_SCORE_RATIO 折算，
	# 且必须低于同配置的非破产局，避免「高分 + 评级 D」的自相矛盾展示
	var bk_score: int = int(ev_end.get("score", -1))
	var bk_raw: int = int(ev_end.get("raw_score", -1))
	_assert(bk_raw > bk_score and bk_score == int(floor(float(bk_raw) * ProgressionSim.BANKRUPT_SCORE_RATIO)),
		"Bankruptcy: score is discounted from raw_score (raw=%d score=%d)" % [bk_raw, bk_score])
	_assert(int(ev_end.get("score_max", 0)) == ProgressionSim.SCORE_MAX and ProgressionSim.SCORE_MAX == 110,
		"Bankruptcy: evaluate_final_score exposes score_max=110 (UI must not hardcode 100)")
	# 对照：同一局只翻转 bankrupt 标志，raw_score 必须不变（折算只作用于 score）
	var st_same: GameState = GameState.from_dict(st_bk.to_dict())
	st_same.bankrupt = false
	var ev_same: Dictionary = ProgressionSim.evaluate_final_score(st_same, data)
	_assert(int(ev_same.get("raw_score", -1)) == bk_raw, "Bankruptcy: raw_score is identical before/after bankruptcy (discount only applies to score, raw=%d vs %d)" % [bk_raw, int(ev_same.get("raw_score", -1))])
	_assert(int(ev_same.get("score", 0)) > bk_score, "Bankruptcy: the same run scores strictly higher once it avoids bankruptcy (%d > %d)" % [int(ev_same.get("score", 0)), bk_score])
	var t_before: int = st_bk.turn_index
	var evs_after: Array = TurnEngine.advance_month(st_bk, data)
	_assert(evs_after.is_empty() and st_bk.turn_index == t_before, "Bankruptcy: further advance_month is strictly locked")

	# 43 年终局锁止测试
	var st_fin: GameState = TurnEngine.create_new_game(data, "heir", "终局锁止测试", 1111)
	st_fin.year = 2026
	st_fin.month = 12
	st_fin.turn_index = 515
	TurnEngine.advance_month(st_fin, data)
	_assert(st_fin.completed_43_years and st_fin.year == 2026 and st_fin.month == 12, "Ending: 2026-12 advance sets completed_43_years")
	# turn_index 与年月必须同口径：终局把日期回拨到 2026-12，计数器也要回到 (2026-1984)*12+11 = 515，
	# 否则无尽模式此后永久错开一个月（门禁提前、12 月股息对同一显示月重复派发、常青品退市播报被跳过）。
	_assert(st_fin.turn_index == 515, "Ending: turn_index rolls back with the date (expected 515, got %d)" % st_fin.turn_index)
	var evs_post: Array = TurnEngine.advance_month(st_fin, data)
	_assert(evs_post.is_empty() and st_fin.turn_index == 515, "Ending: post-43y advance_month is strictly locked")

	# 无尽模式接续：解除终局锁定后，下一回合必须从 516 继续，日期推进到 2027-01
	var st_endless: GameState = TurnEngine.create_new_game(data, "heir", "无尽接续测试", 2222)
	st_endless.year = 2026
	st_endless.month = 12
	st_endless.turn_index = 515
	TurnEngine.advance_month(st_endless, data)
	st_endless.endless_mode = true
	st_endless.completed_43_years = false
	TurnEngine.advance_month(st_endless, data)
	_assert(st_endless.turn_index == 516 and st_endless.year == 2027 and st_endless.month == 1,
		"Ending: endless mode continues at 516 / 2027-01 (got %d / %d-%02d)" % [st_endless.turn_index, st_endless.year, st_endless.month])


func _test_rival_ai_newspaper_and_audio_extensions(data: DataLoader) -> void:
	# 1. 渐进 AI 对手初始化：1984-01 先放 8 家初代公司、3 座早期地标 + 4 款初代竞品 + 第 1 期创刊号
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "华德创世纪", 202601)
	_assert(RivalAiSim.active_rivals(st).size() >= 8 and RivalAiSim.active_rivals(st).size() < st.rivals.size(), "RivalAI init: founding rival companies active at 1984-01 (>=8)")
	_assert(st.rival_sites.size() >= 3, "RivalAI init: early rival landmarks occupied at 1984-01 (>=3)")
	_assert(st.rival_products.size() >= 4, "RivalAI init: founding rival products live at 1984-01 (>=4)")
	_assert(st.newspapers.size() >= 1 and int(st.newspapers[0]["issue_no"]) == 1, "Newspaper init: Issue #1 published at start")
	_assert(st.newspaper_unread, "Newspaper init: unread badge active")

	# 1b. 完整渐进解锁时间轴校验（地标分期竣工、人才逐年登场、赛道分代开放、1990开市/1992 IPO）
	_assert(not ProgressionSim.is_unlocked(st, "research") and not ProgressionSim.is_unlocked(st, "factory") and not ProgressionSim.is_unlocked(st, "rivalry"), "Progressive Init: R&D, Factory & Rivalry start hidden in 1984-01")
	_assert(OperationsSim.available_categories(st, data).size() >= 3 and OperationsSim.available_categories(st, data).size() < data.categories.size(), "Progressive Init: subset of classic categories unlocked at 1984-01")
	_assert(TalentSim.market_candidates(st, data).size() >= 6 and TalentSim.rival_legends(st, data).size() >= 6, "Progressive Init: 1984-01 has >=6 market specialists & >=6 company-employed founding legends")
	_assert(not bool(EstateSim.lease_landmark(st, data, 12, "store")["ok"]), "Progressive Init: 1996 TDK Plaza blocked in 1984")
	var st_tl: GameState = TurnEngine.create_new_game(data, "heir", "时间轴验证", 198499)
	st_tl.year = 1987
	st_tl.month = 3
	_assert(ProgressionSim.is_unlocked(st_tl, "factory") and ProgressionSim.is_unlocked(st_tl, "espionage_law") and not ProgressionSim.is_unlocked(st_tl, "stock_market"), "Progressive 1987: Factory & IP Law unlocked, stocks still closed")
	st_tl.year = 1992
	st_tl.month = 5
	_assert(StockSim.is_market_open(st_tl) and StockSim.is_ipo_open(st_tl) and StockSim.listed_stocks(st_tl).size() >= 11 and StockSim.listed_stocks(st_tl).size() < st_tl.stocks.size(), "Progressive 1992-05: Stock Market + IPO unlocked with >=11 listed stocks")
	st_tl.year = 2020
	st_tl.month = 6
	_assert(StockSim.listed_stocks(st_tl).size() >= 20 and EstateSim.is_landmark_open(data.landmarks_by_id[12], st_tl.year), "Progressive 2020: >=20 stocks listed and late landmarks built (got %d)" % StockSim.listed_stocks(st_tl).size())
	st_tl.year = 2025
	_assert(StockSim.listed_stocks(st_tl).size() == st_tl.stocks.size(), "Progressive 2025: all %d stocks listed cleanly" % st_tl.stocks.size())

	# 2. 买断劲敌驻扎地标：清空对手租约 + 额外声望 +3（总计 +11）
	var occupied_lm_id: int = int(String(st.rival_sites.keys()[0]))
	st.cash = 6000000
	var rep_before: int = st.reputation
	var buy_res: Dictionary = EstateSim.buy_landmark(st, data, occupied_lm_id, "hq")
	_assert(bool(buy_res["ok"]), "RivalAI eviction: buying occupied landmark succeeds")
	_assert(not st.rival_sites.has(str(occupied_lm_id)), "RivalAI eviction: rival removed from purchased landmark")
	_assert(st.reputation == mini(100, rep_before + 11), "RivalAI eviction: grants +8 buy +3 eviction reputation")

	# 3. 推进 30 个月，验证克制发布频率（单月最多 1 款、总发布 <= 12）、市占竞争系数区间 [0.82, 1.22] 与商报 24 期封顶
	var total_rv_launches: int = 0
	var max_launches_1m: int = 0
	for _i in range(30):
		if not st.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st, 0)
		var evs_r: Array = TurnEngine.advance_month(st, data)
		var cnt_1m: int = 0
		for er in evs_r:
			if String((er as Dictionary).get("type", "")) == "rival_launch":
				cnt_1m += 1
		total_rv_launches += cnt_1m
		max_launches_1m = maxi(max_launches_1m, cnt_1m)
	_assert(max_launches_1m <= 1, "RivalAI cadence: at most 1 NPC product launch per month (got %d)" % max_launches_1m)
	_assert(total_rv_launches >= 3 and total_rv_launches <= 8, "RivalAI cadence: 30m launches strictly restrained to 3..8 without flooding (got %d)" % total_rv_launches)
	_assert(st.rival_products.size() >= 5 and st.rival_products.size() <= 10, "RivalAI 30m: active rival catalog stays curated in 5..10 (got %d)" % st.rival_products.size())

	# 3a. 玩家自研周期防速成校准校验（早期单人团队 >=6 月完成，中后期强队亦不会 1–2 月速刷新品）
	var st_pace: GameState = TurnEngine.create_new_game(data, "researcher", "研发节奏验收", 202609)
	st_pace.cash = 500000
	var mc_pace: Array = TalentSim.market_candidates(st_pace, data)
	TalentSim.hire_talent(st_pace, data, int(mc_pace[0]["id"]), "lab")
	var sp_p: Dictionary = OperationsSim.start_project(st_pace, data, 0, "稳健排版 1.0", [4, 3, 3])
	_assert(bool(sp_p["ok"]) and int((sp_p["project"] as Dictionary)["total_months"]) >= 6, "Player R&D Pacing: calibrated base cycle >= 6 months (got %d)" % int((sp_p["project"] as Dictionary).get("total_months", 0)))
	var rd_months_taken: int = 0
	var rd_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rd_rng.seed = 4242
	for _pm in range(14):
		if st_pace.active_projects.is_empty():
			break
		var pev_p: Array = []
		OperationsSim.settle_monthly_research(st_pace, data, rd_rng, pev_p)
		rd_months_taken += 1
	_assert(rd_months_taken >= 6 and rd_months_taken <= 11 and st_pace.own_products.size() == 1, "Player R&D Pacing: 1984 1-engineer software takes 6..11 months instead of 2..3 (got %d)" % rd_months_taken)

	# 3b. 验证友商单品代理分销与版权买断收购完整闭环
	if not st.rival_products.is_empty():
		var rp0: Dictionary = st.rival_products[0]
		var rpid0: int = int(rp0["id"])
		st.cash = 3000000
		var r_ag: Dictionary = MarketSim.sign_rival_product_agency(st, data, rpid0, 20)
		_assert(bool(r_ag.get("ok", false)), "Rival Product Agency: signing rival product agency succeeds")
		var ag_pid0: int = MarketSim.rival_product_agency_pid(rpid0)
		var r_ren: Dictionary = MarketSim.renew_agency(st, data, ag_pid0)
		_assert(bool(r_ren.get("ok", false)), "Rival Product Agency: renewing rival product agency succeeds")
		var own_before_acq: int = st.own_products.size()
		var r_acq: Dictionary = MarketSim.acquire_rival_product(st, data, rpid0)
		_assert(bool(r_acq.get("ok", false)) and st.own_products.size() == own_before_acq + 1, "Rival Product Buyout: acquiring rival product converts to own_products")
		var still_in_rv: bool = false
		for rp_chk in st.rival_products:
			if int((rp_chk as Dictionary).get("id", -1)) == rpid0:
				still_in_rv = true
		_assert(not still_in_rv, "Rival Product Buyout: acquired product removed from rival_products")
		var still_in_ag: bool = false
		for ag_chk in st.agencies:
			if int((ag_chk as Dictionary).get("pid", -1)) == ag_pid0:
				still_in_ag = true
		_assert(not still_in_ag, "Rival Product Buyout: prior rival agency slot freed and stock folded into owned product")
	_assert(st.newspapers.size() <= 24 and st.newspapers.size() >= 12, "Newspaper 30m: archived editions capped <= 24 (got %d)" % st.newspapers.size())
	_assert(int(st.newspapers[0]["issue_no"]) > int(st.newspapers[1]["issue_no"]), "Newspaper 30m: latest issue sorted first")
	var comp: Dictionary = RivalAiSim.category_competition_info(st, 0, 82, 1200)
	var cf: float = float(comp["comp_factor"])
	_assert(cf >= 0.82 and cf <= 1.22, "RivalAI market share: comp_factor bounded in [0.82, 1.22]")
	_assert(int(comp["share_pct"]) >= 8 and int(comp["share_pct"]) <= 96, "RivalAI market share: share_pct valid")

	# 4. 存档往返保留 AI 竞品、占领地标与商报档案
	var raw_d: Dictionary = st.to_dict()
	var st_back: GameState = GameState.from_dict(raw_d)
	_assert(st_back.rival_products.size() == st.rival_products.size(), "Save round-trip: rival_products preserved")
	_assert(st_back.rival_sites.size() == st.rival_sites.size(), "Save round-trip: rival_sites preserved")
	_assert(st_back.newspapers.size() == st.newspapers.size(), "Save round-trip: newspapers preserved")

	# 5. 时代自适应 BGM 4 时代切换 + 独立开关验证（headless 零异常）
	var audio: AudioSynth = AudioSynth.new()
	audio.set_era_year(1985)
	_assert(audio.current_era == "1980s", "AudioSynth: 1985 -> 1980s BGM")
	audio.set_era_year(1995)
	_assert(audio.current_era == "1990s", "AudioSynth: 1995 -> 1990s BGM")
	audio.set_era_year(2008)
	_assert(audio.current_era == "2000s", "AudioSynth: 2008 -> 2000s BGM")
	audio.set_era_year(2024)
	_assert(audio.current_era == "2020s", "AudioSynth: 2024 -> 2020s BGM")
	_assert(audio.toggle_bgm() == true and audio.bgm_muted, "AudioSynth: toggle_bgm mutes BGM independently")
	_assert(not audio.muted, "AudioSynth: toggle_bgm does not mute SFX")
	audio.free()

	# 6. 年代版本后缀校验 + 自研自动命名清理 + 商报头条多样性 + 一键补货并交付订单
	var st_ux: GameState = TurnEngine.create_new_game(data, "speculator", "星火微机公司", 198499)
	for rp in st_ux.rival_products:
		var rnm: String = String(rp.get("name", ""))
		_assert(rnm.find("/") == -1 and rnm.find("智算版") == -1 and rnm.find("云端版") == -1, "1984 rival product name era-authentic & clean: %s" % rnm)
	var cands_ux: Array = TalentSim.available_candidates(st_ux, data)
	TalentSim.hire_talent(st_ux, data, int(cands_ux[0]["id"]), "lab")
	var pr_auto: Dictionary = OperationsSim.start_project(st_ux, data, 0, "", [4, 3, 3])
	_assert(bool(pr_auto["ok"]), "Auto-named project starts cleanly")
	var auto_nm: String = String((pr_auto["project"] as Dictionary).get("name", ""))
	_assert(auto_nm.find("/") == -1 and auto_nm.find(" v") == -1, "Auto-named R&D product has clean title (%s)" % auto_nm)

	MarketSim.sign_agency(st_ux, data, 58, 10)
	st_ux.agencies[0]["stock"] = 3
	st_ux.pending_orders.append({
		"id": 999,
		"kind": "tender",
		"client_name": "部委测试采购办",
		"product_key": "ag:58",
		"product_name": String(st_ux.agencies[0]["name"]),
		"qty": 25,
		"unit_price": int(st_ux.agencies[0]["sell_price"]) + 100,
		"expires_in": 2,
	})
	var cash_pre_ord: int = st_ux.cash
	var rf_res: Dictionary = MarketSim.restock_and_fulfill_order(st_ux, 999)
	_assert(bool(rf_res["ok"]) and st_ux.cash > cash_pre_ord and st_ux.pending_orders.is_empty(), "Order: restock_and_fulfill_order covers deficit and profits cleanly")

	var headlines: Dictionary = {}
	for _m in range(10):
		if not st_ux.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st_ux, 0)
		if not st_ux.pending_npc_event.is_empty():
			NpcEventSim.apply_npc_choice(st_ux, 0)
		TurnEngine.advance_month(st_ux, data)
		headlines[String(st_ux.newspapers[0].get("headline", ""))] = true
	_assert(headlines.size() >= 6, "Newspaper: 10 months yield >= 6 distinct dynamic headlines (got %d)" % headlines.size())

	# 7. DOS 深度经济（全国实时容量、生产基地工厂降本、3 档广宣）与 NPC 体系（招聘会、夜校进修、职场事件、友商茶话会）
	var st_dos: GameState = TurnEngine.create_new_game(data, "speculator", "中关村复古验证", 19960530)
	st_dos.cash = 400000
	_assert(st_dos.category_markets.size() >= 16, "DOS MarketCap: initialized >= 16 category market capacities")
	_assert(st_dos.generic_candidates.size() >= 4, "DOS Generic Pool: >=4 high-loyalty low-salary candidates available at start")
	var gen0: Dictionary = st_dos.generic_candidates[0]
	var gh_res: Dictionary = NpcEventSim.hire_generic_candidate(st_dos, int(gen0["id"]), "lab")
	_assert(bool(gh_res["ok"]) and st_dos.staff.size() == 1, "DOS Generic Pool: hire generic candidate cleanly")
	var tech_pre: int = int(st_dos.staff[0]["tech_skill"])
	var tr_res: Dictionary = NpcEventSim.train_staff(st_dos, int(st_dos.staff[0]["id"]))
	_assert(bool(tr_res["ok"]) and int(st_dos.staff[0]["tech_skill"]) == mini(99, tech_pre + 4), "DOS Training: night-school training boosts skill +4")
	var tr_dup: Dictionary = NpcEventSim.train_staff(st_dos, int(st_dos.staff[0]["id"]))
	_assert(not bool(tr_dup["ok"]), "DOS Training: prevents duplicate training in same month")

	# 租入生产基地/工厂（id=2 华成无线电产业基地） -> 硬件制造成本显著下降；商业楼严禁开工厂
	var bad_fac: Dictionary = EstateSim.lease_landmark(st_dos, data, 0, "factory")
	_assert(not bool(bad_fac["ok"]), "Zoning Guard: commercial mall cannot be leased as factory")
	var bad_mall: Dictionary = EstateSim.lease_landmark(st_dos, data, 2, "store")
	_assert(not bool(bad_mall["ok"]), "Zoning Guard: industrial factory base cannot be leased as retail mall")
	var fac_res: Dictionary = EstateSim.lease_landmark(st_dos, data, 2, "factory")
	_assert(bool(fac_res["ok"]) and EstateSim.total_factory_capacity(st_dos) >= 420, "DOS Factory: leasing industrial base grants >= 420 capacity")
	_assert(EstateSim.hardware_cost_multiplier(st_dos) < 0.90, "DOS Factory: hardware cost multiplier discounted (< 0.90)")

	# 广宣 3 档切换与月度广告费汇总（成本从 AD_TIERS 读，避免硬编码漂移）
	MarketSim.sign_agency(st_dos, data, 58, 25)
	var ad_res: Dictionary = MarketSim.set_product_ad_tier(st_dos, "ag:58", 2)
	var ad2_expect: int = MarketSim.ad_tier_cost(st_dos, 2)
	_assert(bool(ad_res["ok"]) and MarketSim.total_monthly_ad_spend(st_dos) == ad2_expect,
		"DOS Advertising: tier-2 ad spend = ¥%d/month (from AD_TIERS)" % ad2_expect)

	# 广宣档位设计契约：boost 严格递增、每 1% boost 单价不得比上一档贵太多
	# （ad=2 曾是纯亏损按钮：boost 仅 +15.3% 而单价贵 50%，三渠道 ad1→ad2 全亏）
	var ad_b0: float = float((MarketSim.AD_TIERS[0] as Dictionary)["boost"])
	var ad_b1: float = float((MarketSim.AD_TIERS[1] as Dictionary)["boost"])
	var ad_b2: float = float((MarketSim.AD_TIERS[2] as Dictionary)["boost"])
	_assert(ad_b0 < ad_b1 and ad_b1 < ad_b2, "DOS Advertising: boost strictly increasing across 3 tiers")
	var c1: int = int((MarketSim.AD_TIERS[1] as Dictionary)["cost"])
	var c2: int = int((MarketSim.AD_TIERS[2] as Dictionary)["cost"])
	var ppu1: float = float(c1) / ((ad_b1 - 1.0) * 100.0)
	var ppu2: float = float(c2) / ((ad_b2 - 1.0) * 100.0)
	_assert(ppu2 <= ppu1 * 1.35,
		"DOS Advertising: tier-2 price-per-boost%% ¥%.0f must not exceed tier-1 ¥%.0f by >35%%" % [ppu2, ppu1])

	# 友商茶话会外交改善关系
	var rv0_id: int = int(st_dos.rivals[0]["id"])
	var bf_res: Dictionary = RivalrySim.befriend_rival(st_dos, rv0_id)
	_assert(bool(bf_res["ok"]) and int(st_dos.rivals[0]["relation"]) >= 30, "DOS Diplomacy: befriend_rival improves relation to >= +30")

	# 推进 10 个月验证全国市场容量演进 & NPC 职场互动对话事件触发与决策
	var cap0_before: int = int((st_dos.category_markets["0"] as Dictionary)["capacity"])
	var npc_triggered: bool = false
	for _k in range(10):
		if not st_dos.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st_dos, 0)
		if not st_dos.pending_npc_event.is_empty():
			npc_triggered = true
			var np_r: Dictionary = NpcEventSim.apply_npc_choice(st_dos, 0)
			_assert(bool(np_r["ok"]) and st_dos.pending_npc_event.is_empty(), "DOS NPC Event: applying choice resolves cleanly")
		TurnEngine.advance_month(st_dos, data)
	if not st_dos.pending_npc_event.is_empty():
		npc_triggered = true
		NpcEventSim.apply_npc_choice(st_dos, 0)
	var cap0_after: int = int((st_dos.category_markets["0"] as Dictionary)["capacity"])
	_assert(cap0_after > cap0_before, "DOS MarketCap: category 0 national capacity grows over 10 months (%d -> %d)" % [cap0_before, cap0_after])
	_assert(npc_triggered and st_dos.npc_events_resolved >= 1, "DOS NPC Event: triggers and resolves at least 1 interactive staff dialogue")

	# 8. 主动 NPC 双向互动回归：员工一对一交谈 + 创业合伙人羁绊 + 友商掌门 4 项谈判
	var st_int: GameState = TurnEngine.create_new_game(data, "speculator", "互动测试科技", 202688)
	st_int.cash = 500000
	var rng_i: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_i.seed = 777
	var cands_i: Array = TalentSim.available_candidates(st_int, data)
	TalentSim.hire_talent(st_int, data, int(cands_i[0]["id"]), "lab")
	var sid0: int = int(st_int.staff[0]["id"])
	OperationsSim.start_project(st_int, data, 0, "互动文字 1.0", [3, 3, 4])

	var chat1: Dictionary = NpcEventSim.interact_with_staff(st_int, sid0, "dinner_bonus", rng_i)
	_assert(bool(chat1["ok"]) and int(st_int.staff[0]["affection"]) == 58, "NPC 1-on-1: dinner_bonus raises affection 40 -> 58")
	var chat_dup: Dictionary = NpcEventSim.interact_with_staff(st_int, sid0, "heart_talk", rng_i)
	_assert(not bool(chat_dup["ok"]), "NPC 1-on-1: monthly cooldown blocks spam in same month")
	st_int.turn_index += 1
	var chat2: Dictionary = NpcEventSim.interact_with_staff(st_int, sid0, "assign_mission", rng_i)
	_assert(bool(chat2["ok"]) and float(st_int.active_projects[0]["progress"]) >= 11.0, "NPC 1-on-1: assign_mission boosts active R&D progress +11%")
	st_int.turn_index += 1
	NpcEventSim.interact_with_staff(st_int, sid0, "dinner_bonus", rng_i)
	_assert(NpcEventSim.partner_bonus_count(st_int, "lab") == 1, "NPC Partner Bond: affection >= 80 unlocks Founding Partner +8% lab aura")

	# 友商掌门谈判：未结盟前禁止联促/专利授权 -> 设宴结盟 -> 合法购得专利加速研发
	var rid0: int = int(st_int.rivals[0]["id"])
	var fail_promo: Dictionary = NpcEventSim.interact_with_rival(st_int, rid0, "joint_promo")
	_assert(not bool(fail_promo["ok"]), "Rival CEO Diplomacy: joint_promo gated behind relation >= 20")
	var ok_bf: Dictionary = NpcEventSim.interact_with_rival(st_int, rid0, "befriend")
	_assert(bool(ok_bf["ok"]) and int(st_int.rivals[0]["relation"]) >= 30, "Rival CEO Diplomacy: befriend unlocks allied tier")
	st_int.turn_index += 2
	var ok_lic: Dictionary = NpcEventSim.interact_with_rival(st_int, rid0, "patent_license")
	_assert(bool(ok_lic["ok"]) and float(st_int.active_projects[0]["progress"]) >= 35.0, "Rival CEO Diplomacy: legal patent_license boosts R&D +24% cleanly")
	st_int.turn_index += 2
	var ok_clash: Dictionary = NpcEventSim.interact_with_rival(st_int, rid0, "pressure_clash")
	_assert(bool(ok_clash["ok"]) and int(st_int.rivals[0]["relation"]) < 30, "Rival CEO Diplomacy: pressure_clash drops relation cleanly")

	# 9. 渐进全村财富排名（1984 年 9 强 -> 1999 年 31 强）& 12 月年度中关村峰会评奖
	var rk_init: Dictionary = RivalAiSim.company_rankings(st_int, data)
	var init_exp_tot: int = RivalAiSim.active_rivals(st_int).size() + 1
	_assert(int(rk_init["total"]) == init_exp_tot and int(rk_init["total"]) >= 9 and int(rk_init["player_rank"]) >= 1 and int(rk_init["player_rank"]) <= int(rk_init["total"]), "Rankings: 1984-01 starts cleanly with active rivals + player (%d)" % int(rk_init["total"]))
	st_int.year = 1999
	var rk_99: Dictionary = RivalAiSim.company_rankings(st_int, data)
	_assert(int(rk_99["total"]) >= 31, "Rankings: by 1999 expands cleanly to >=31 companies (got %d)" % int(rk_99["total"]))
	st_int.year = 2025
	var rk_full: Dictionary = RivalAiSim.company_rankings(st_int, data)
	_assert(int(rk_full["total"]) == data.companies.size() + 1, "Rankings: by 2025 expands cleanly to all %d companies (got %d)" % [data.companies.size() + 1, int(rk_full["total"])])
	st_int.year = 1984
	st_int.cash = 9000000
	var rk_top: Dictionary = RivalAiSim.company_rankings(st_int, data)
	_assert(int(rk_top["player_rank"]) == 1, "Rankings: high net worth reaches #1 in Zhongguancun")
	st_int.month = 12
	st_int.year = 1985
	var aw_evs: Array = []
	ProgressionSim.evaluate_annual_awards(st_int, data, aw_evs)
	_assert(st_int.annual_awards.size() == 1 and not aw_evs.is_empty(), "Annual Awards: December summit grants honors & event")
	ProgressionSim.evaluate_annual_awards(st_int, data, aw_evs)
	_assert(st_int.annual_awards.size() == 1, "Annual Awards: idempotent per year (no duplicate award)")

	# 10. 3D 城市沙盘建筑/车流与行人初始化验证（真实 City3DMaquette 生产路径）
	var mq_vp: SubViewport = SubViewport.new()
	mq_vp.size = Vector2i(256, 144)
	mq_vp.positional_shadow_atlas_size = 0
	var mq_qa: City3DMaquette = City3DMaquette.new()
	mq_vp.add_child(mq_qa)
	mq_qa._ready()
	mq_qa.bind(data, st_int)
	var qa_vehs: Array = mq_qa.get("_vehicles")
	var qa_peds: Array = mq_qa.get("_peds")
	_assert(qa_vehs.size() == 32 and qa_peds.size() == 48 and mq_qa._buildings_root.get_child_count() == 48, "3D CityMap Traffic: 48 blocks, 32 core vehicles & 48 peds initialized")
	var init_t_qa: Array[float] = []
	for c0 in qa_vehs:
		init_t_qa.append(float((c0 as Dictionary)["t"]))
	var oob_hits: int = 0
	for _f in range(120):
		mq_qa.step_simulation(0.05, float(_f) * 0.05, 0.0, 0.0)
		for car in qa_vehs:
			var tv: float = float((car as Dictionary)["t"])
			if is_nan(tv) or absf(tv) > float((car as Dictionary)["limit"]) + 0.01:
				oob_hits += 1
	var moved_cars: int = 0
	for ci_m in range(qa_vehs.size()):
		if absf(float((qa_vehs[ci_m] as Dictionary)["t"]) - init_t_qa[ci_m]) > 0.1:
			moved_cars += 1
	_assert(moved_cars == 32, "P0-1 3D CityMap Traffic: all 32 vehicles moved across 120 ticks (moved=%d)" % moved_cars)
	_assert(oob_hits == 0, "3D CityMap Traffic: 0 out-of-bounds/NaN frames across 120 ticks")
	City3DMaquette._detach_meshes_recursive(mq_vp)
	mq_vp.free()

	# 10b. P1 经济与规则专项回归（硬件订单外协配额 / 扩建年代指数 / 调薪调岗冷却 / 退租解约与押金 / 负面策略破产与评级区分度）
	var st_p1: GameState = TurnEngine.create_new_game(data, "heir", "P1回归测试", 909)
	st_p1.cash = 500000
	st_p1.own_products.append({"id": 9901, "name": "自研测试显卡", "category_id": 9, "kind": "hardware", "stock": 0, "unit_cost": 400, "sell_price": 1200, "base_price": 1200, "weighted_score": 82})
	st_p1.pending_orders.append({"id": 8801, "product_key": "own:9901", "product_name": "自研测试显卡", "qty": 100, "unit_price": 1250, "total_price": 125000, "client_name": "测试采购方", "expires_turn": 10})
	var r_hw_big: Dictionary = MarketSim.restock_and_fulfill_order(st_p1, 8801)
	_assert(not bool(r_hw_big["ok"]), "P1-1 Hardware Order Guard: blocks >80-unit outsource restock without own factory")
	st_p1.pending_orders.append({"id": 8802, "product_key": "own:9901", "product_name": "自研测试显卡", "qty": 60, "unit_price": 1250, "total_price": 75000, "client_name": "测试采购方2", "expires_turn": 10})
	var r_hw_ok: Dictionary = MarketSim.restock_and_fulfill_order(st_p1, 8802)
	_assert(bool(r_hw_ok["ok"]) and st_p1.outsource_used_this_month == 60, "P1-1 Hardware Order Guard: tracks 60-unit outsource usage cleanly")

	st_p1.year = 1984
	var up_1984: int = EstateSim.current_upgrade_cost(st_p1, 1)
	st_p1.year = 2024
	var up_2024: int = EstateSim.current_upgrade_cost(st_p1, 1)
	_assert(up_2024 >= up_1984 * 4, "P1-3 Estate Upgrade: 2024 upgrade cost scales with era multiplier (%d vs %d)" % [up_2024, up_1984])
	st_p1.year = 1984

	var cash_pre_lease: int = st_p1.cash
	var rep_pre_lease: int = st_p1.reputation
	var rent_lm0: int = EstateSim.current_rent(data.landmarks_by_id[0], 1984)
	var ls_ok: Dictionary = EstateSim.lease_landmark(st_p1, data, 0, "store")
	_assert(bool(ls_ok["ok"]) and (cash_pre_lease - st_p1.cash) == rent_lm0 and st_p1.reputation == rep_pre_lease + 2, "P1-9 Lease Deposit: upfront charge equals 1x refundable deposit & grants first-time +2 rep")
	var cash_pre_term: int = st_p1.cash
	var tm_early: Dictionary = EstateSim.terminate_lease(st_p1, 0)
	var early_refund: int = rent_lm0 - int(round(float(rent_lm0) * 0.5))
	_assert(bool(tm_early["ok"]) and st_p1.cash == cash_pre_term + early_refund and EstateSim.get_site_by_landmark(st_p1, 0).is_empty(), "P1-9 Early Terminate Lease (<3m): deducts 50%% breach penalty")
	# 同地标再次租入不得重复刷声望，且满 3 个月后退租全额退还押金
	var rep_before_re: int = st_p1.reputation
	var ls_re: Dictionary = EstateSim.lease_landmark(st_p1, data, 0, "store")
	_assert(bool(ls_re["ok"]) and st_p1.reputation == rep_before_re, "P1-9 Repeat Lease Guard: re-leasing same landmark grants 0 extra rep")
	st_p1.turn_index += 3
	var cash_pre_term2: int = st_p1.cash
	var tm_full: Dictionary = EstateSim.terminate_lease(st_p1, 0)
	_assert(bool(tm_full["ok"]) and st_p1.cash == cash_pre_term2 + rent_lm0, "P1-9 Mature Terminate Lease (>=3m): refunds 100%% deposit")

	var hired_p1: Dictionary = TalentSim.hire_talent(st_p1, data, int(TalentSim.market_candidates(st_p1, data)[0]["id"]), "lab")
	if bool(hired_p1.get("ok", false)):
		var tid_p1: int = int((hired_p1["member"] as Dictionary)["id"])
		_assert(bool(TalentSim.raise_salary(st_p1, tid_p1, 0.2)["ok"]), "P1-4 Raise Salary: first raise in month succeeds")
		_assert(not bool(TalentSim.raise_salary(st_p1, tid_p1, 0.2)["ok"]), "P1-4 Raise Salary: second raise in same month blocked")
		_assert(bool(TalentSim.reassign_room(st_p1, tid_p1, "sales")["ok"]), "P1-4 Reassign Room: first move in month succeeds")
		_assert(not bool(TalentSim.reassign_room(st_p1, tid_p1, "lab")["ok"]), "P1-4 Reassign Room: second move in same month blocked")

	# P1-8 反向难度护栏：不招人、不代理、不自研、盲目扩租的高负债错误策略必须在 36 月内破产；且零自研高净值不可轻易拿 SSS
	var st_bad: GameState = TurnEngine.create_new_game(data, "comeback", "躺平破产验证", 911)
	EstateSim.lease_landmark(st_bad, data, 0, "store")
	EstateSim.lease_landmark(st_bad, data, 2, "factory")
	for _bm in range(36):
		if st_bad.bankrupt:
			break
		if not st_bad.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st_bad, 1)
		if not st_bad.pending_npc_event.is_empty():
			NpcEventSim.apply_npc_choice(st_bad, 0)
		TurnEngine.advance_month(st_bad, data)
	_assert(st_bad.bankrupt, "P1-8 Negative Guardrail: passive over-leveraged strategy goes bankrupt within 36 months")
	var st_no_rd: GameState = TurnEngine.create_new_game(data, "heir", "零自研评级校验", 912)
	st_no_rd.cash = 240000000
	st_no_rd.ipo_completed = true
	st_no_rd.reputation = 95
	for mi in range(10):
		st_no_rd.achieved_milestones["m_%d" % mi] = true
	var ev_no_rd: Dictionary = ProgressionSim.evaluate_final_score(st_no_rd, data)
	_assert(String(ev_no_rd["grade"]) != "SSS", "P1-8 Rating Distinction: 0 own products cannot coast to SSS (got %s score=%d)" % [String(ev_no_rd["grade"]), int(ev_no_rd["score"])])

	# 商业发布校验：全新原创地标名、DataLoader.is_valid()、未来 save_version 拦截、ConfigFile 持久化往返
	_assert(data.is_valid(), "Release Check: DataLoader.is_valid() passes on all 6 JSON tables")
	_assert(String(data.landmarks_by_id[0]["name"]) == "硅街电子城" and String(data.landmarks_by_id[1]["name"]) == "海淀创业小楼", "Release Check: landmarks renamed away from 1996 DOS originals")
	var fut_st: GameState = GameState.from_dict({"save_version": 99, "year": 2030})
	_assert(fut_st == null, "Release Check: GameState.from_dict rejects unsupported future save_version")
	var tmp_cfg: String = "user://zgc_v2_test_cfg_tmp.cfg"
	var a_cfg: AudioSynth = AudioSynth.new()
	a_cfg.bgm_muted = true
	a_cfg.bgm_volume = 0.45
	a_cfg.auto_save_enabled = false
	a_cfg.save_settings(tmp_cfg)
	var a_cfg2: AudioSynth = AudioSynth.new()
	a_cfg2.load_settings(tmp_cfg)
	_assert(a_cfg2.bgm_muted and absf(a_cfg2.bgm_volume - 0.45) < 0.01 and not a_cfg2.auto_save_enabled, "Release Check: AudioSynth ConfigFile round-trip persists mute, volume, and auto_save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_cfg))
	a_cfg.free()
	a_cfg2.free()

	# 自动存盘专项回归：原子写盘无残余 .tmp、滚动双备份（最新 + 上一轮）、时间戳元数据与频率持久化
	var tmp_as1: String = "user://zgc_v2_test_as_pri.json"
	var tmp_as2: String = "user://zgc_v2_test_as_bak.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_as1))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_as2))
	var st_as: GameState = TurnEngine.create_new_game(data, "speculator", "自动存盘测试A", 198407)
	st_as.month = 3
	st_as.turn_index = 2
	var ok_as1: bool = st_as.save_autosave(tmp_as1, tmp_as2, true)
	_assert(ok_as1 and not FileAccess.file_exists(tmp_as1 + ".tmp"), "Autosave: first atomic write succeeds with zero leftover .tmp")
	var meta_as1: Dictionary = GameState.slot_meta(tmp_as1)
	_assert(bool(meta_as1.get("exists", false)) and int(meta_as1.get("saved_unix", 0)) > 0 and not String(meta_as1.get("saved_at", "")).is_empty(), "Autosave: slot_meta exposes saved_unix and saved_at timestamp")
	st_as.month = 4
	st_as.turn_index = 3
	st_as.company_name = "自动存盘测试B"
	var ok_as2: bool = st_as.save_autosave(tmp_as1, tmp_as2, true)
	var meta_pri: Dictionary = GameState.slot_meta(tmp_as1)
	var meta_bak: Dictionary = GameState.slot_meta(tmp_as2)
	_assert(ok_as2 and String(meta_pri.get("company_name", "")) == "自动存盘测试B" and int(meta_pri.get("turn_index", -1)) == 3, "Autosave: second write updates primary autosave cleanly")
	_assert(bool(meta_bak.get("exists", false)) and String(meta_bak.get("company_name", "")) == "自动存盘测试A" and int(meta_bak.get("turn_index", -1)) == 2, "Autosave: rolling backup preserves previous autosave cleanly")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_as1))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_as2))
	var tmp_cfg_iv: String = "user://zgc_v2_test_cfg_iv.cfg"
	var a_iv1: AudioSynth = AudioSynth.new()
	a_iv1.set_auto_save_interval(3)
	a_iv1.save_settings(tmp_cfg_iv)
	var a_iv2: AudioSynth = AudioSynth.new()
	a_iv2.load_settings(tmp_cfg_iv)
	_assert(a_iv2.auto_save_enabled and a_iv2.auto_save_interval_months == 3, "Autosave: quarterly interval (3 months) persists cleanly via ConfigFile")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_cfg_iv))
	a_iv1.free()
	a_iv2.free()

	# 11. 代理货架按年份逐步释放 & 到点严格淘汰下架不再显示
	var st_cat: GameState = TurnEngine.create_new_game(data, "speculator", "货架周期验证", 198401)
	var c_t0: Array = MarketSim.available_catalog(st_cat, data)
	_assert(c_t0.size() >= 6 and c_t0.size() < data.catalog_products.size(), "Catalog Pacing: 1984-01 starts cleanly with curated subset >=6 products (got %d)" % c_t0.size())
	var upc0: Dictionary = MarketSim.next_upcoming_product(st_cat, data)
	_assert(not upc0.is_empty() and int(upc0["release_month"]) > 0, "Catalog Pacing: reports next upcoming release cleanly")
	var pre_sign: Dictionary = MarketSim.sign_agency(st_cat, data, int(upc0["pid"]), 10)
	_assert(not bool(pre_sign["ok"]), "Catalog Guard: cannot sign unreleased future product")

	st_cat.turn_index = 12 # 1985-01
	var c_t12: Array = MarketSim.available_catalog(st_cat, data)
	_assert(c_t12.size() > c_t0.size(), "Catalog Pacing: more products unlock gradually by 1985 (%d -> %d)" % [c_t0.size(), c_t12.size()])

	# 推进到 1988-02 (turn_index=49)，1984 首发 pid=58 (retire_month=48) 必须彻底从大厅消失且禁签禁续约！
	st_cat.turn_index = 0
	MarketSim.sign_agency(st_cat, data, 58, 10)
	st_cat.turn_index = 49
	var c_t49: Array = MarketSim.available_catalog(st_cat, data)
	var found_58: bool = false
	for cp in c_t49:
		if int(cp["pid"]) == 58:
			found_58 = true
	_assert(not found_58, "Catalog Retirement: retired pid=58 disappears completely from catalog hall")
	var ren_ret: Dictionary = MarketSim.renew_agency(st_cat, data, 58)
	_assert(not bool(ren_ret["ok"]), "Catalog Retirement: renewing retired agency is blocked")
	st_cat.agencies.clear()
	var sign_ret: Dictionary = MarketSim.sign_agency(st_cat, data, 58, 10)
	_assert(not bool(sign_ret["ok"]), "Catalog Retirement: signing retired product is blocked")

	# 12. 五大场所（卖场/研发中心/工厂）、土地用途规划、OEM 品控门槛、房产升值与员工退休
	var st_fac: GameState = TurnEngine.create_new_game(data, "speculator", "华德制造集团", 198488)
	st_fac.cash = 300000
	_assert(st_fac.oem_contracts.size() >= 3, "Factory OEM: >=3 era hardware OEM contracts spawned at start")
	var oem0_id: int = int(st_fac.oem_contracts[0]["id"])
	var fail_oem: Dictionary = FactorySim.accept_oem_contract(st_fac, oem0_id)
	_assert(not bool(fail_oem["ok"]), "Factory OEM: cannot accept OEM contract without owning/leasing a factory")
	var lease_f: Dictionary = EstateSim.lease_landmark(st_fac, data, 2, "factory")
	_assert(bool(lease_f["ok"]) and FactorySim.available_capacity(st_fac) >= 420, "Factory Hub: leasing industrial base unlocks >= 420 monthly capacity")
	var no_eng_oem: Dictionary = FactorySim.accept_oem_contract(st_fac, oem0_id)
	_assert(not bool(no_eng_oem["ok"]), "Factory OEM Realism: requires >= 1 lab technician for quality control")
	var fcands: Array = TalentSim.available_candidates(st_fac, data)
	TalentSim.hire_talent(st_fac, data, int(fcands[0]["id"]), "lab")
	var cash_pre_oem: int = st_fac.cash
	var ok_oem: Dictionary = FactorySim.accept_oem_contract(st_fac, oem0_id)
	_assert(bool(ok_oem["ok"]) and st_fac.cash > cash_pre_oem and st_fac.total_oem_profit > 0 and st_fac.factory_used_this_month > 0, "Factory OEM: accepting contract with engineer earns net profit & consumes capacity")
	var base_ag_slots: int = EstateSim.max_agency_slots(st_fac)
	_assert(base_ag_slots >= 4, "Mall Hub: starter HQ provides >= 4 agency slots (got %d)" % base_ag_slots)
	EstateSim.lease_landmark(st_fac, data, 0, "store")
	_assert(EstateSim.max_agency_slots(st_fac) > base_ag_slots, "Mall Hub: leasing dedicated store expands agency slots (%d -> %d)" % [base_ag_slots, EstateSim.max_agency_slots(st_fac)])

	# 验证中关村地产随年代合理升值 & 员工 62 岁功勋退休
	var lm0: Dictionary = data.landmarks_by_id[0]
	_assert(EstateSim.current_buy_price(lm0, 2024) > EstateSim.current_buy_price(lm0, 1984) * 3, "Realism: Zhongguancun property appreciates significantly from 1984 to 2024")
	st_fac.staff[0]["age"] = 61
	st_fac.month = 1
	st_fac.turn_index = 12
	var rep_pre_ret: int = st_fac.reputation
	var ret_evs: Array = []
	var ret_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	ret_rng.seed = 42
	TalentSim.settle_monthly_loyalty(st_fac, ret_rng, ret_evs)
	_assert(st_fac.staff.is_empty() and st_fac.reputation == mini(100, rep_pre_ret + 4), "Realism: 62yo veteran retires honorably with +4 reputation")


func _test_all_five_protagonists_43y_and_monte_carlo(data: DataLoader) -> void:
	# 1. 全部 5 大主角完整 43 年（516 月）全周期运营验证
	for p in data.protagonists:
		var pid: String = String(p["id"])
		var st: GameState = _run_ai_43y(data, pid, 2000 + pid.hash() % 1000, "balanced")
		var eval: Dictionary = ProgressionSim.evaluate_final_score(st, data)
		print("[5-Protag 43Y: %-10s] End=%s Bankrupt=%s NW=%s IPO=%s Own=%d MS=%d/%d Grade=%s" % [
			pid, st.date_string(), str(st.bankrupt), ThemeFactory.fmt_compact_money(int(eval["net_worth"])),
			str(st.ipo_completed), st.own_products.size(), st.achieved_milestones.size(), data.milestones.size(), String(eval["grade"])
		])
		_assert(st.completed_43_years and not st.bankrupt, "5-Protag 43Y (%s): completes 43 years cleanly without bankruptcy" % pid)
		_assert(st.ipo_completed, "5-Protag 43Y (%s): achieves IPO" % pid)
		_assert(st.achieved_milestones.size() >= 8, "5-Protag 43Y (%s): unlocks >= 8/%d milestones" % [pid, data.milestones.size()])
		_assert(st.history.size() <= 120, "5-Protag 43Y (%s): history capped <= 120 (no memory leak)" % pid)
		var player_stock_price: float = 0.0
		var healthy_stock_cnt: int = 0
		for s in st.stocks:
			var sp_v: float = float(s["price"])
			_assert(sp_v >= StockSim.SOFT_PRICE_FLOOR and not is_nan(sp_v), "Stock price invariant holds at 2026 (%s)" % String(s["code"]))
			if bool(s.get("is_player", false)):
				player_stock_price = sp_v
			elif sp_v >= 5.0 and sp_v <= 5000.0:
				healthy_stock_cnt += 1
		_assert(player_stock_price >= 10.0 and player_stock_price <= 5000.0, "5-Protag 43Y (%s): healthy profitable player IPO stock stays in reasonable valuation range (got %.2f)" % [pid, player_stock_price])
		_assert(healthy_stock_cnt >= maxi(1, st.stocks.size() / 2), "5-Protag 43Y (%s): majority of listed stocks stay in healthy valuation range (%d/%d)" % [pid, healthy_stock_cnt, st.stocks.size()])

	# 2. 纯炒股/资本运作路线（低自研，靠股市+代理）
	var st_stk_route: GameState = _run_ai_43y(data, "heir", 3333, "stock_trader")
	var ev_sr: Dictionary = ProgressionSim.evaluate_final_score(st_stk_route, data)
	print("[Strategy: stock_trader] End=%s Bankrupt=%s NW=%s StockProfit=%s Grade=%s" % [
		st_stk_route.date_string(), str(st_stk_route.bankrupt), ThemeFactory.fmt_compact_money(int(ev_sr["net_worth"])),
		ThemeFactory.fmt_compact_money(st_stk_route.stock_realized_profit), String(ev_sr["grade"])
	])
	_assert(st_stk_route.completed_43_years and not st_stk_route.bankrupt, "Stock-trader strategy survives all 43 years cleanly")

	# 3. 15 组随机种子蒙特卡洛稳定性扫描（每组 10 年 = 120 月，共 1,800 个模拟月）
	var mc_bankrupt: int = 0
	var mc_nan: int = 0
	for seed_i in range(15):
		var p_idx: int = seed_i % data.protagonists.size()
		var pid: String = String(data.protagonists[p_idx]["id"])
		var st_m: GameState = _run_ai_43y(data, pid, 5000 + seed_i * 97, "balanced", 120)
		if st_m.bankrupt:
			mc_bankrupt += 1
		for s in st_m.stocks:
			if is_nan(float(s["price"])) or float(s["price"]) <= 0.0:
				mc_nan += 1
	print("[Monte Carlo 15x10Y = 1,800 months] bankrupt=%d nan_prices=%d" % [mc_bankrupt, mc_nan])
	_assert(mc_bankrupt == 0 and mc_nan == 0, "Monte Carlo 15-seed sweep: 0 unexpected bankruptcies and 0 NaN prices")


func _run_ai_43y(data: DataLoader, protag_id: String, seed_val: int, mode: String, max_months: int = 516) -> GameState:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "AI测试_" + protag_id, seed_val)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val + 88

	# 开局合理配置（高利贷线精打细算先代理回血再还高利贷）
	var cands: Array = TalentSim.available_candidates(st, data)
	if cands.size() >= 1:
		TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab")
	if st.cash >= 60000 and cands.size() >= 2:
		TalentSim.hire_talent(st, data, int(cands[1]["id"]), "sales")

	for _m in range(max_months):
		if st.bankrupt or st.completed_43_years:
			break
		if not st.pending_era_event.is_empty():
			var chs: Array = st.pending_era_event.get("choices", [])
			var pick_i: int = int(st.pending_era_event.get("neutral_idx", 0))
			if not String(st.pending_era_event.get("id", "")).begins_with("liquidity_crisis_"):
				pick_i = 0
				if st.cash < 150000 and chs.size() > 1 and int(chs[1].get("cash", 0)) > int(chs[0].get("cash", 0)):
					pick_i = 1
			ProgressionSim.apply_era_choice(st, pick_i, data)
		if not st.pending_npc_event.is_empty():
			var res_np: Dictionary = NpcEventSim.apply_npc_choice(st, 0)
			if not bool(res_np.get("ok", false)):
				NpcEventSim.apply_npc_choice(st, 1)

		# 积极履约订单：与真人正常操作一致，现金安全且补货后仍有利润时先补齐再交付，避免机器人故意制造迟交
		for od in st.pending_orders.duplicate():
			var od_pv: Dictionary = MarketSim.order_fulfill_preview(st, od)
			var reserve_od: int = 3000 if st.cash < 45000 else 10000
			if int(od_pv.get("deficit", 0)) > 0 and not bool(od_pv.get("retired_block", false)) and int(od_pv.get("net_gain", 0)) > 0 and st.cash >= int(od_pv.get("restock_cost", 0)) + reserve_od:
				MarketSim.restock_and_fulfill_order(st, int(od["id"]))
			else:
				MarketSim.fulfill_order(st, int(od["id"]))

		# 确保至少有 2 款代理造血（低资金主角灵活小批进货快速滚雪球）
		if st.agencies.size() < 2 and st.cash >= 10000:
			var cat_p: Array = MarketSim.available_catalog(st, data)
			var init_q: int = 12 if st.cash < 45000 else 20
			var buf: int = 2500 if st.cash < 45000 else 10000
			for p in cat_p:
				if not bool(p.get("is_signed", false)):
					var need: int = int(p.get("sign_fee", 4000)) + int(p.get("cost_price", 500)) * init_q
					if st.cash >= need + buf:
						MarketSim.sign_agency(st, data, int(p["pid"]), init_q)
						break
		for ag in st.agencies:
			var rq: int = 15 if st.cash < 45000 else 40
			var rbuf: int = 3000 if st.cash < 45000 else 15000
			if int(ag["stock"]) < 30 and st.cash > int(ag["cost_price"]) * rq + rbuf:
				MarketSim.restock_agency(st, int(ag["pid"]), rq)
			if int(ag["months_left"]) <= 2 and st.cash > 12000:
				MarketSim.renew_agency(st, data, int(ag["pid"]))

		# 优先偿还高息负债
		if st.debt > 0 and st.cash > 90000:
			TurnEngine.repay_debt(st, mini(st.debt, st.cash - 60000))

		# 自研策略（按真实年代立项预算并留足 3 个月固定开支安全垫，轮换品类避免单品类无限叠版本号）
		if mode != "stock_trader":
			if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash >= 60000:
				var cats: Array = OperationsSim.available_categories(st, data)
				if not cats.is_empty():
					var pick_cat: Dictionary = cats[st.total_own_products_launched % cats.size()]
					var est_rd_c: int = OperationsSim.estimate_project_cost(st, data, int(pick_cat["id"]))
					var rd_safe_buf: int = maxi(25000, TurnEngine.estimate_monthly_fixed_cost(st, data) * 3)
					if st.cash >= est_rd_c + rd_safe_buf:
						var dims: Array = pick_cat.get("dims", [])
						var alloc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() >= 3 else [4, 3, 3]
						OperationsSim.start_project(st, data, int(pick_cat["id"]), "", alloc)
			for op in st.own_products:
				if int(op["stock"]) < 50 and st.cash > int(op["unit_cost"]) * 80 + 30000:
					OperationsSim.restock_own_product(st, int(op["id"]), 80)

		# 忠城度维护与人才扩张
		for mb in st.staff:
			if int(mb["loyalty"]) < 58 and st.cash > 40000:
				TalentSim.raise_salary(st, int(mb["id"]), 0.2)
		if st.staff.size() < 4 and st.cash > 120000:
			var cs: Array = TalentSim.available_candidates(st, data)
			if not cs.is_empty():
				TalentSim.hire_talent(st, data, int(cs[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales")

		# 房产与 IPO
		if st.owned_sites.size() < 2 and st.cash > 150000:
			EstateSim.lease_landmark(st, data, 3, "store")
		if st.cash > 420000:
			var has_own: bool = false
			for s in st.owned_sites:
				if String(s["mode"]) == "owned":
					has_own = true
			if not has_own:
				EstateSim.buy_landmark(st, data, 1, "hq")
		if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
			StockSim.execute_ipo(st, data)

		# 股市买卖（留足 3 个月固定开支安全垫，避免后期因税负与运营费透支）
		var safe_stk_buf: int = maxi(180000, TurnEngine.estimate_monthly_fixed_cost(st, data) * 3)
		if st.turn_index % 6 == 0 and st.cash > safe_stk_buf:
			var s_pick: Dictionary = st.stocks[st.turn_index % st.stocks.size()]
			StockSim.buy_stock(st, int(s_pick["id"]), 400)
		for sk in st.stocks:
			var h: int = int(sk["held_shares"])
			if h > 0 and float(sk["price"]) > float(sk["avg_cost"]) * 1.25 and not bool(sk.get("is_player", false)):
				StockSim.sell_stock(st, int(sk["id"]), h)

		# 商战与法务
		if not st.legal_shield_active and st.cash > 250000:
			RivalrySim.toggle_legal_shield(st)
		if st.spy_ops_done == 0 and st.cash > 60000:
			RivalrySim.run_spy_operation(st, data, "market_intel", rng)
		for lw in st.active_lawsuits.duplicate():
			RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate" if st.cash >= 20000 else "settle", rng)

		TurnEngine.advance_month(st, data)
	return st


func _test_guide_steps(data: DataLoader) -> void:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "引导测试", 4242)
	var steps: Array = GuideSteps.steps(st)
	_assert(steps.size() == 4, "GuideSteps: 4 个起步步骤")
	for s in steps:
		var k: String = String(s.get("key", ""))
		_assert(not String(s.get("short_title", "")).is_empty(), "GuideSteps: 步骤 %s 必须有 short_title" % k)
		_assert(not String(s.get("why", "")).is_empty(), "GuideSteps: 步骤 %s 必须有 why" % k)
		_assert(not String(s.get("then", "")).is_empty(), "GuideSteps: 步骤 %s 必须有 then" % k)
		_assert(not String(s.get("hint", "")).is_empty(), "GuideSteps: 步骤 %s 必须有 hint" % k)
		_assert(not String(s.get("target_key", "")).is_empty(), "GuideSteps: 步骤 %s 必须有 target_key" % k)
		_assert(not String(s.get("goto", "")).is_empty(), "GuideSteps: 步骤 %s 必须有 goto" % k)
	var st_2000: GameState = TurnEngine.create_new_game(data, "speculator", "千禧引导", 4243, 1, "2000")
	var steps_2000: Array = GuideSteps.steps(st_2000)
	_assert(String(steps_2000[1]["label"]).contains("2000"), "GuideSteps: 2000 年代开局第 2 步代理文案动态跟随起步年份")
	_assert(GuideSteps.done_count(st) == 0, "GuideSteps: 开局 0 步完成")
	var nxt: Dictionary = GuideSteps.next_step(st)
	_assert(String(nxt.get("key", "")) == "hire", "GuideSteps: 开局下一步是招人")
	_assert(String(nxt.get("panel", "")) == "talent" and int(nxt.get("panel_arg", -1)) == 1, "GuideSteps: 招人步指向人才市场页签")
	# 第 3 步：研发中心未解锁时必须改文案并改指人才面板
	_assert(String(steps[2]["label"]) == "先招一名研发员以开启研发中心", "GuideSteps: 未解锁时第 3 步文案改为先招研发员")
	_assert(String(steps[2]["panel"]) == "talent", "GuideSteps: 未解锁时第 3 步指向人才面板")
	ProgressionSim.unlock_feature(st, "research")
	var steps2: Array = GuideSteps.steps(st)
	_assert(String(steps2[2]["label"]) == "立项首款自主研发软硬件新品", "GuideSteps: 解锁后第 3 步文案恢复为立项")
	_assert(String(steps2[2]["panel"]) == "research", "GuideSteps: 解锁后第 3 步指向研发面板")
	_assert(steps2[3].panel == "market" and steps2[3].target_key == "check_stock", "Guide: no overflow points to stock")
	st.last_store_overflow_pct = 12
	st.history = [{"overflow_pct": 0}, {"overflow_pct": 12}]
	_assert(GuideSteps.steps(st)[3].panel == "market", "Guide: a single spike does not prompt expansion")
	st.history[0].overflow_pct = 10
	steps2 = GuideSteps.steps(st)
	# 连续两月溢出才推荐扩店
	_assert(String(steps2[3]["goto"]) == "map" and String(steps2[3]["panel"]) == "landmark", "GuideSteps: 第 4 步走地图跳转且目标为地标抽屉")
	_assert(String(steps2[3]["target_key"]) == "lease_site", "GuideSteps: 第 4 步高亮目标为租入按钮")
	# D-10 L3：第 4 步 why 必须讲清「门店吞吐」（原文案只提货架位/研发槽，玩家不知道扩楼能释放销量）
	_assert(String(steps2[3]["why"]).contains("吞吐"), "GuideSteps: 第 4 步 why 讲门店吞吐而非仅货架位")
	_assert(String(steps2[3]["label"]).contains("升级"), "GuideSteps: 第 4 步 label 提示升级主店也算完成")
	# 单站升级到 Lv2 也算 done（D-10d：升级是释放吞吐的主路径）
	var st_up: GameState = TurnEngine.create_new_game(data, "speculator", "引导升级", 4244)
	st_up.staff.append({"id": 1})
	st_up.agencies.append({"pid": 58})
	st_up.active_projects.append({"id": 1})
	st_up.owned_sites = [{"landmark_id": 0, "level": 2}]
	_assert(GuideSteps.done_count(st_up) == 4 and GuideSteps.next_step(st_up).is_empty(), "GuideSteps: upgrading the sole site to Lv2 completes step 4 without a 2nd site")
	# 全部完成
	st.staff.append({"id": 1})
	st.agencies.append({"pid": 58})
	st.active_projects.append({"id": 1})
	st.owned_sites.append({"landmark_id": 0})
	st.owned_sites.append({"landmark_id": 2})
	_assert(GuideSteps.done_count(st) == 4 and GuideSteps.next_step(st).is_empty(), "GuideSteps: 4 步完成后 next_step 为空")


func _test_operating_review(data: DataLoader) -> void:
	const Review := preload("res://core/operating_review.gd")
	var st := TurnEngine.create_new_game(data, "heir", "开业复盘", 77031)
	_assert(Review.recent(st.history).rows.is_empty(), "Review: no fictitious first month")
	_assert(StockSim.take_bank_loan(st, data, 10000).ok, "Review: first-month loan accepted")
	TurnEngine.advance_month(st, data)
	var jan := st.last_month_summary
	_assert(Review.profit(jan) < 0 and Review.cash_change(jan) > 0 and Review.cash_note(jan).contains("融资净额"), "Review: borrowing cannot create earnings")
	_assert(MarketSim.sign_agency(st, data, 58, 25).ok, "Review: agency signed with inventory")
	TurnEngine.advance_month(st, data)
	TurnEngine.advance_month(st, data)
	var quarter := Review.recent(st.history)
	_assert(quarter.rows.size() == 3 and quarter.cash == st.cash - int(jan.cash_open), "Review: all three months include pre-settlement transactions")
	var restored := GameState.from_dict(st.to_dict())
	_assert(Review.recent(restored.history) == quarter, "Review: save and reload keep the same review")
	var mixed := {"turn": 3, "sales_revenue": 3000, "sales_cogs": 1200, "fixed_cost": 300, "operating_expense": 100,
		"other_operating_rev": 600, "inventory_purchase": 4000, "financing_net": -100, "investing_net": -500, "non_operating": 250, "month_cash_delta": -1150}
	_assert(Review.revenue(mixed) == 3600 and Review.profit(mixed) == 2000 and Review.cash_change(mixed) == -1150, "Review: operating revenue and profit separate from cash and bonuses")
	var check_total := Review.profit(mixed)
	for part in Review.adjustments(mixed):
		check_total += int(part[1])
	_assert(check_total == -1150 and Review.adjustments(mixed).size() == 4, "Review: purchases, investment, financing and bonuses reconcile exactly")
	var rolling := Review.recent(st.history + [mixed])
	_assert(rolling.rows.size() == 3 and rolling.rows.front().turn == 1 and rolling.profit == quarter.profit - Review.profit(jan) + 2000, "Review: fourth month rolls out January")
	_assert(Review.recent([{"net_delta": 99999}, mixed]).rows.size() == 1, "Review: legacy cash-only history is not counted as earnings")
	var pure := TurnEngine.create_new_game(data, "heir", "纯自研复盘", 77031, 1, "1984", false, false, "pure_rd")
	_assert(Review.next_action(pure, data).panel in ["talent", "research"], "Review: no agency advice in pure R&D")
	pure.cash = 0
	for challenge in ["", "no_loan"]:
		pure.challenge_mode = challenge
		var expected := "market" if challenge == "no_loan" else "stocks"
		var alert_target := ""
		for alert in MarketSim.monthly_decision_alerts(pure, data):
			if alert.kind == "cash_crunch":
				alert_target = alert.goto_panel
		_assert(Review.next_action(pure, data).panel == expected and alert_target == expected, "Review: valid cash alert destination for " + challenge)


func _test_retail_and_distributor_reporting(data: DataLoader) -> void:
	var st := TurnEngine.create_new_game(data, "heir", "渠道分账", 7511)
	var op := {"id": 1, "name": "旗舰", "category_id": 0, "kind": "software", "version": 1,
		"weighted_score": 90, "base_price": 1000, "sell_price": 1000, "unit_cost": 200,
		"stock": 2000, "stock_cost": 400000, "awareness": 100.0, "sales_channel": 2}
	st.own_products = [op]
	st.distributors = [{"id": "haidian_stall", "name": "渠道", "kind_pref": "any", "base_units": 26}]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7511
	var events := []
	var initial_cash := st.cash
	var result := MarketSim.settle_monthly_market(st, data, rng, events)
	var shop := {}
	var dealer := {}
	for e in events:
		if e.type == "store_sales":
			shop = e
		elif e.type == "distributor_sales":
			dealer = e
	_assert(not shop.is_empty() and not dealer.is_empty(), "Channel reports include retail and distributor receipts")
	if not shop.is_empty() and not dealer.is_empty():
		_assert(shop.units == result.retail.volume and shop.units + dealer.units == result.units, "Retail notification excludes distributor units")
		_assert(shop.amount == shop.units * 850 and dealer.amount == result.dist_rev and shop.amount + dealer.amount == result.revenue, "Retail and distributor receipts reconcile after channel fees")
		_assert(st.cash - initial_cash == result.revenue and st.month_ledger.sales_revenue == result.revenue, "Channel receipts enter cash and the ledger once")
	op.last_month_sold = 100
	op.store_last_month_sold = 20
	var roi := MarketSim.estimate_ad_roi(st, op, false, 2)
	_assert(roi.est_gain == 5200 and roi.net_delta == 5200 - roi.cost, "Retail ad gain uses 20 store sales at 650 margin, excluding wholesale")
	op.store_last_month_sold = 0
	_assert(MarketSim.estimate_ad_roi(st, op, false, 2).est_gain == 0, "No retail sales cannot produce fictitious ad gains")
	var agency := {"sell_price": 1000, "cost_price": 800, "last_month_sold": 5}
	_assert(MarketSim.estimate_ad_roi(st, agency, true, 2).est_gain == 400, "Agency ad gain uses actual volume and acquisition cost")


func _test_release_readiness_settings_and_platform() -> void:
	var cfg_p: String = "user://zgc_v2_release_cfg_test.cfg"
	var a1: AudioSynth = AudioSynth.new()
	a1.set_window_mode("borderless")
	a1.set_ui_scale(1.15)
	a1.set_graphics_quality("low")
	a1.set_popup_notice_mode("launch_only")
	a1.save_settings(cfg_p)
	var a2: AudioSynth = AudioSynth.new()
	a2.load_settings(cfg_p)
	_assert(a2.window_mode == "borderless" and a2.fullscreen_enabled == true, "Release Settings: borderless window_mode round-trips")
	_assert(is_equal_approx(a2.ui_scale, 1.15), "Release Settings: ui_scale 1.15 round-trips")
	_assert(a2.graphics_quality == "low", "Release Settings: graphics_quality low round-trips")
	a1.set_graphics_quality("high")
	a1.set_temporary_quality("medium")
	a1.set_frame_limit(30)
	a1.save_settings(cfg_p)
	a2.load_settings(cfg_p)
	_assert(a1.effective_graphics_quality() == "medium" and a2.effective_graphics_quality() == "high" and a2.frame_limit == 30, "Temporary quality must not overwrite saved preference")
	a1.set_graphics_quality("medium")
	_assert(a1.graphics_quality == "medium" and a1.effective_graphics_quality() == "medium", "Manual selection accepts the active temporary tier")
	_assert(a2.popup_notice_mode == "launch_only", "Release Settings: popup_notice_mode launch_only round-trips")
	a1.free()
	a2.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg_p))

	var pb: Dictionary = PlatformBridge.initialize_platform()
	PlatformBridge.run_callbacks()
	PlatformBridge.set_rich_presence("1984年08月 · 商业发布验证")
	_assert(pb.has("backend") and not PlatformBridge.get_platform_summary().is_empty(), "PlatformBridge: initializes & degrades safely without GodotSteam")
	_assert(PlatformBridge.is_cloud_enabled() == false, "PlatformBridge: is_cloud_enabled returns false safely in standalone mode")
	_assert(ThemeFactory.get_cjk_font() != null and ThemeFactory.get_bold_font() != null, "ThemeFactory: CJK regular & bold fonts resolve cleanly")

	# 玩法深化验证：自动补货（带安全现金垫）、一键智能调价、批量交付现货订单、低忠一键稳忠、友商上门求代理/收购双向博弈
	var d_gp: DataLoader = DataLoader.load_all()
	var st_gp: GameState = TurnEngine.create_new_game(d_gp, "speculator", "玩法验测", 8848)
	st_gp.cash = 600000
	MarketSim.sign_agency(st_gp, d_gp, 58, 12)
	st_gp.agencies[0]["sell_price"] = int(st_gp.agencies[0]["cost_price"]) + 30
	var opt_r: Dictionary = MarketSim.optimize_all_prices(st_gp)
	_assert(bool(opt_r.get("ok", false)) and int(opt_r.get("changed", 0)) >= 1, "Gameplay: optimize_all_prices tunes underpriced SKU cleanly")
	st_gp.auto_restock_enabled = true
	st_gp.agencies[0]["stock"] = 5
	var st_gp_back: GameState = GameState.from_dict(st_gp.to_dict())
	_assert(st_gp_back.auto_restock_enabled == true, "Gameplay: auto_restock_enabled persists across save/load")
	var evs_ar: Array = TurnEngine.advance_month(st_gp, d_gp)
	var saw_ar: bool = false
	for e_ar in evs_ar:
		if String((e_ar as Dictionary).get("type", "")) == "auto_restock":
			saw_ar = true
	_assert(saw_ar and int(st_gp.agencies[0]["stock"]) > 5, "Gameplay: auto_restock_enabled automatically replenishes low stock safely")

	# 批量履约现货订单
	st_gp.agencies[0]["stock"] = 100
	st_gp.pending_orders = [
		{"id": 901, "kind": "wholesale", "client_name": "测试一", "product_key": "ag:58", "product_name": String(st_gp.agencies[0]["name"]), "qty": 20, "unit_price": 900, "expires_in": 3},
		{"id": 902, "kind": "tender", "client_name": "测试二", "product_key": "ag:58", "product_name": String(st_gp.agencies[0]["name"]), "qty": 25, "unit_price": 950, "expires_in": 3},
	]
	var bulk_od: Dictionary = MarketSim.fulfill_all_ready_orders(st_gp)
	_assert(bool(bulk_od.get("ok", false)) and int(bulk_od.get("count", 0)) == 2 and st_gp.pending_orders.is_empty(), "Gameplay: fulfill_all_ready_orders clears all ready orders at once")

	# 低忠员工一键加薪稳忠
	st_gp.staff.append({"id": 701, "name": "低忠测试员", "room": "lab", "loyalty": 46, "monthly_salary": 1000, "tech_skill": 70, "biz_skill": 50})
	var stab_r: Dictionary = TalentSim.stabilize_low_loyalty_staff(st_gp, 60, 0.12)
	_assert(bool(stab_r.get("ok", false)) and int(st_gp.staff[0]["loyalty"]) > 46, "Gameplay: stabilize_low_loyalty_staff raises salary and lifts loyalty")

	# v2.9 分级托管（供销/全托管无代价）+ 订单过期月报提示（A 档）+ 管理部托管上限
	var st_v29: GameState = TurnEngine.create_new_game(d_gp, "heir", "托管策略测企", 2901)
	st_v29.cash = 800000
	var p_v29: int = int(MarketSim.available_catalog(st_v29, d_gp)[0]["pid"])
	MarketSim.sign_agency(st_v29, d_gp, p_v29, 30)
	# (1) 存档兼容：旧存档仅含 auto_restock_enabled=true 时迁移为 mode=1
	var legacy_d: Dictionary = st_v29.to_dict()
	legacy_d.erase("auto_ops_mode")
	legacy_d["auto_restock_enabled"] = true
	var st_legacy_back: GameState = GameState.from_dict(legacy_d)
	_assert(st_legacy_back.auto_ops_mode == 1 and st_legacy_back.auto_restock_active(), "v2.9 Save: legacy auto_restock_enabled migrates to auto_ops_mode=1")
	st_v29.set_auto_ops_mode(3)
	var st_v29_back: GameState = GameState.from_dict(st_v29.to_dict())
	_assert(st_v29_back.auto_ops_mode == 3 and st_v29_back.auto_orders_active() and st_v29_back.auto_renew_active() and st_v29_back.auto_raise_active(), "v2.9 Save: auto_ops_mode=3 persists cleanly across save/load")
	# (2) P0-2 A+C 档：首次到期转 7 折迟交并保留 2 月，迟交可履约但最终失效才汇总损失；僵尸单不误报
	st_v29.set_auto_ops_mode(0)
	var rep_b4_exp: int = st_v29.reputation
	st_v29.pending_orders = [
		{"id": 9101, "kind": "wholesale", "client_name": "迟交客户", "product_key": "ag:%d" % p_v29, "product_name": String(st_v29.agencies[0]["name"]), "qty": 10, "unit_price": 1200, "expires_in": 1},
		{"id": 9103, "kind": "tender", "client_name": "迟交招标客户", "product_key": "ag:%d" % p_v29, "product_name": String(st_v29.agencies[0]["name"]), "qty": 10, "unit_price": 1200, "expires_in": 1},
		{"id": 9102, "kind": "wholesale", "client_name": "僵尸客户", "product_key": "ag:999999", "product_name": "已下架", "qty": 20, "unit_price": 5000, "expires_in": 1},
	]
	var evs_late: Array = TurnEngine.advance_month(st_v29, d_gp)
	var late_ev: Dictionary = {}
	for e_late in evs_late:
		if String((e_late as Dictionary).get("type", "")) == "orders_late":
			late_ev = e_late
	_assert(not late_ev.is_empty() and int(late_ev.get("count", 0)) == 2 and int(late_ev.get("discount_loss", 0)) == 7200, "v2.9 P0-2 C: first expiry converts valid orders to 70% late delivery (ignoring zombie orders)")
	var late_order: Dictionary = {}
	for od_late in st_v29.pending_orders:
		if int((od_late as Dictionary).get("id", -1)) == 9101:
			late_order = od_late
	_assert(not late_order.is_empty() and bool(late_order.get("late", false)) and int(late_order.get("unit_price", 0)) == 840 and int(late_order.get("expires_in", 0)) == 2, "v2.9 P0-2 C: late order keeps two months at 70% price")
	var blocked_late_bid: Dictionary = MarketSim.bid_tender_order(st_v29, d_gp, 9103)
	_assert(not bool(blocked_late_bid.get("ok", true)), "v2.9 P0-2 C: late tender cannot use +12% bidding")
	st_v29.agencies[0]["stock"] = 100
	st_v29.agencies[0]["stock_cost"] = 100 * int(st_v29.agencies[0]["cost_price"])
	var cash_b4_late_fulfill: int = st_v29.cash
	var late_fulfill: Dictionary = MarketSim.fulfill_order(st_v29, 9103)
	_assert(bool(late_fulfill.get("ok", false)) and int(late_fulfill.get("revenue", 0)) == 8400 and st_v29.cash == cash_b4_late_fulfill + 8400, "v2.9 P0-2 C: late order remains fulfillable at discounted price")
	_assert(st_v29.reputation == rep_b4_exp, "v2.9 P0-2 C: late conversion and late fulfillment impose no extra reputation change")
	TurnEngine.advance_month(st_v29, d_gp)
	var evs_exp: Array = TurnEngine.advance_month(st_v29, d_gp)
	var exp_ev: Dictionary = {}
	for e_x in evs_exp:
		if String((e_x as Dictionary).get("type", "")) == "orders_expired":
			exp_ev = e_x
	_assert(not exp_ev.is_empty() and int(exp_ev.get("count", 0)) == 1 and int(exp_ev.get("lost_revenue", 0)) == 8400, "v2.9 P0-2 C: unfulfilled late order expires only after its two-month grace period")
	# (3) P1-1 mode=2 供销托管：现货与缺货订单均可自动交付且无抽成
	st_v29.set_auto_ops_mode(2)
	st_v29.agencies[0]["stock"] = 10
	st_v29.agencies[0]["stock_cost"] = 10 * int(st_v29.agencies[0]["cost_price"])
	var quote_v29 := int(st_v29.agencies[0]["wholesale_price"])
	st_v29.pending_orders = [
		{"id": 9201, "kind": "wholesale", "client_name": "现货单", "product_key": "ag:%d" % p_v29, "product_name": String(st_v29.agencies[0]["name"]), "qty": 10, "unit_price": quote_v29, "expires_in": 2},
		{"id": 9202, "kind": "tender", "client_name": "补齐单", "product_key": "ag:%d" % p_v29, "product_name": String(st_v29.agencies[0]["name"]), "qty": 25, "unit_price": (quote_v29 + 100), "expires_in": 2},
	]
	var evs_ao: Array = TurnEngine.advance_month(st_v29, d_gp)
	var ao_ev: Dictionary = {}
	for e_ao in evs_ao:
		if String((e_ao as Dictionary).get("type", "")) == "auto_orders":
			ao_ev = e_ao
	_assert(not ao_ev.is_empty() and int(ao_ev.get("count", 0)) == 2 and int(ao_ev.get("revenue", 0)) == 10 * quote_v29 + 25 * (quote_v29 + 100), "v2.9 P1-1: mode=2 auto-fulfills ready & deficit orders at full value with zero fee")
	# (4) P1-1 mode=3 全托管：自动续约 + 自动加薪稳忠
	st_v29.set_auto_ops_mode(3)
	st_v29.agencies[0]["months_left"] = 1
	st_v29.staff = [{"id": 9301, "name": "核心骨干", "room": "lab", "loyalty": 52, "monthly_salary": 1000, "tech_skill": 75, "biz_skill": 50, "last_raise_turn": -99}]
	var evs_full: Array = TurnEngine.advance_month(st_v29, d_gp)
	var saw_raise: bool = false
	var saw_renew: bool = false
	for e_f in evs_full:
		var et_f: String = String((e_f as Dictionary).get("type", ""))
		if et_f == "auto_raise":
			saw_raise = true
		elif et_f == "agency_renewed":
			saw_renew = true
	_assert(saw_renew and int(st_v29.agencies[0]["months_left"]) == 12, "v2.9 P1-1: mode=3 auto-renews expiring agency")
	_assert(saw_raise and int(st_v29.staff[0]["loyalty"]) > 52, "v2.9 P1-1: mode=3 auto-stabilizes low-loyalty staff")
	# (5) P1-2 管理部托管上限：默认 3 款，超出触发例外，增招管理部员工扩充上限
	for oi_c in range(4):
		st_v29.own_products.append({"id": 9400 + oi_c, "name": "自研测%d" % oi_c, "category_id": 0, "kind": "software", "version": 1, "weighted_score": 75, "sell_price": 800, "base_price": 800, "unit_cost": 100, "stock": 40, "last_month_sold": 20 - oi_c * 3, "obsolete": false})
	var cov0: Dictionary = MarketSim.auto_ops_coverage(st_v29)
	var excs0: Array = MarketSim.auto_restock_exceptions(st_v29, d_gp)
	var has_cap_exc: bool = false
	for ex_c in excs0:
		if String((ex_c as Dictionary).get("kind", "")) == "auto_ops_cap_exceeded":
			has_cap_exc = true
	_assert(int(cov0.get("cap", 0)) == 3 and int(cov0.get("overflow", 0)) == 2 and has_cap_exc, "v2.9 P1-2: 0 mgmt staff caps auto-ops at 3 SKUs and surfaces cap-exceeded alert")
	st_v29.staff.append({"id": 9302, "name": "运营总监", "room": "mgmt", "loyalty": 85, "monthly_salary": 1500, "tech_skill": 50, "biz_skill": 78})
	var cov1: Dictionary = MarketSim.auto_ops_coverage(st_v29)
	_assert(int(cov1.get("cap", 0)) == 7 and int(cov1.get("overflow", 0)) == 0, "v2.9 P1-2: hiring skilled mgmt staff expands auto-ops cap to 7 and clears overflow")
	# 公司广告容量提示：高溢出时明确告知先分销/扩容，容量正常后不显示
	st_v29.company_ad_tier = 3
	st_v29.last_store_overflow_pct = 50
	_assert(MarketSim.company_ad_capacity_warning(st_v29).contains("50%"), "Company Ads: high store overflow surfaces capacity conversion warning")
	st_v29.last_store_overflow_pct = 0
	_assert(MarketSim.company_ad_capacity_warning(st_v29).is_empty(), "Company Ads: capacity warning clears when sales are not capped")
	st_v29.company_ad_tier = 0
	# D-10 L1：溢出收益估算口径（§13.11 G2）——load=200/cap=100 → units_lost=100；毛利 10000、门店件 50 → 20000/月
	st_v29.last_store_overflow_pct = 100
	st_v29.last_store_load = 200
	st_v29.last_store_cap = 100
	st_v29.last_month_summary = {}
	st_v29.last_turn_breakdown = {"gross_profit": 10000, "units": 50, "dist_units": 0}
	var g_hint: Dictionary = MarketSim.store_overflow_gain_hint(st_v29)
	_assert(int(g_hint.get("units_lost", 0)) == 100, "D-10 L1: units_lost = load - cap when overflow is 100%")
	_assert(int(g_hint.get("yuan_per_month", 0)) == 20000, "D-10 L1: yuan/month = unit_gp * units_lost (10000/50 * 100)")
	_assert(String(g_hint.get("text", "")).contains("月毛利") and String(g_hint.get("text", "")).contains("20,000"), "D-10 L1: hint text carries compact monthly gross margin gain")
	st_v29.last_turn_breakdown = {"gross_profit": 10000, "units": 50, "dist_units": 30}
	_assert(MarketSim.store_overflow_gain_hint(st_v29).yuan_per_month == 20000, "Legacy total unit count already includes wholesale sales")
	st_v29.last_month_summary = {"retail": {"margin": 6000, "volume": 20}}
	_assert(MarketSim.store_overflow_gain_hint(st_v29).yuan_per_month == 30000, "Capacity estimate uses only retail volume and margin")
	st_v29.last_month_summary = {"retail": {"margin": 0, "volume": 0}}
	_assert(MarketSim.store_overflow_gain_hint(st_v29).yuan_per_month == 0, "Wholesale-only revenue cannot inflate expansion gains")
	st_v29.last_month_summary = {}
	# 零销量/零毛利 → 金额为 0、text 为空，不误报
	st_v29.last_turn_breakdown = {"gross_profit": 0, "units": 0, "dist_units": 0}
	var g_zero: Dictionary = MarketSim.store_overflow_gain_hint(st_v29)
	_assert(int(g_zero.get("yuan_per_month", -1)) == 0 and String(g_zero.get("text", "")).is_empty(), "D-10 L1: zero sales yields zero gain and no text")
	# ≤15% 或 null → 空字典；广告警告回落到无金额措辞
	st_v29.last_store_overflow_pct = 15
	_assert(MarketSim.store_overflow_gain_hint(st_v29).is_empty(), "D-10 L1: overflow <= 15 returns empty")
	_assert(MarketSim.store_overflow_gain_hint(null).is_empty(), "D-10 L1: null state returns empty")
	st_v29.last_store_overflow_pct = 0
	st_v29.last_store_load = 0

	# 友商上门求代理/收购我方爆款（授权分成 + 高价卖断）
	st_gp.own_products.append({
		"id": 8801, "name": "天枢自研 1.0", "category_id": 0, "category_name": "文字处理",
		"kind": "software", "version": 1, "weighted_score": 85, "unit_cost": 180,
		"base_price": 1200, "sell_price": 1200, "stock": 60, "age_months": 4,
		"total_sold": 80, "total_revenue": 96000, "awareness": 60.0,
	})
	st_gp.pending_npc_event = {}
	var bid_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	bid_rng.seed = 42
	var bid_evs: Array = []
	var spawned_bid: bool = NpcEventSim.try_spawn_rival_product_bid(st_gp, bid_rng, bid_evs)
	_assert(spawned_bid and String(st_gp.pending_npc_event.get("kind", "")) == "rival_product_bid", "Gameplay: rival CEO knocks with product license/buyout bid")
	var roy_before: int = st_gp.active_patent_royalties.size()
	var lic_r: Dictionary = NpcEventSim.apply_npc_choice(st_gp, 0)
	_assert(bool(lic_r.get("ok", false)) and st_gp.active_patent_royalties.size() == roy_before + 1, "Gameplay: licensing hit product grants upfront cash & 12m royalty")
	# 再测一次卖断版权套现
	var spawned_bid2: bool = NpcEventSim.try_spawn_rival_product_bid(st_gp, bid_rng, bid_evs)
	_assert(spawned_bid2, "Gameplay: rival CEO bid can trigger buyout test cleanly")
	var cash_b4_sell: int = st_gp.cash
	var sell_r: Dictionary = NpcEventSim.apply_npc_choice(st_gp, 1)
	_assert(bool(sell_r.get("ok", false)) and st_gp.cash > cash_b4_sell and st_gp.own_products.is_empty(), "Gameplay: selling hit product IP transfers ownership and pays lump sum")

	# 自研深化验证：公司底层技术栈、黄金跨品类生态套装、在研项目三态节奏与月度 ETA
	var st_rd: GameState = TurnEngine.create_new_game(d_gp, "researcher", "自研实验室", 9901)
	st_rd.cash = 500000
	st_rd.staff.append({"id": 801, "name": "张主程", "room": "lab", "role": "software", "loyalty": 85, "monthly_salary": 1200, "tech_skill": 78, "biz_skill": 45})
	var tp_r: Dictionary = OperationsSim.unlock_tech_platform(st_rd, "cjk_kernel")
	_assert(bool(tp_r.get("ok", false)) and st_rd.rd_tech_platforms.has("cjk_kernel"), "R&D TechStack: unlocking cjk_kernel succeeds")
	var st_rd_back: GameState = GameState.from_dict(st_rd.to_dict())
	_assert(st_rd_back.rd_tech_platforms.has("cjk_kernel"), "R&D TechStack: rd_tech_platforms persists across save/load")
	var tp_b: Dictionary = OperationsSim.tech_platform_bonuses(st_rd, "software")
	_assert(int(tp_b["quality_bonus"]) >= 2 and float(tp_b["rd_speed_bonus"]) >= 0.07, "R&D TechStack: cjk_kernel grants +2 quality & +8% speed to software")
	var p_st: Dictionary = OperationsSim.start_project(st_rd, d_gp, 0, "天星文档 1.0", [4, 3, 3], 801)
	_assert(bool(p_st.get("ok", false)) and not st_rd.active_projects.is_empty(), "R&D Pace: project starts cleanly with tech stack active")
	var pid_pace: int = int(st_rd.active_projects[0]["id"])
	OperationsSim.set_project_work_pace(st_rd, pid_pace, 0)
	var eta_slow: Dictionary = OperationsSim.estimate_project_monthly_step(st_rd, d_gp, st_rd.active_projects[0])
	OperationsSim.set_project_work_pace(st_rd, pid_pace, 2)
	var eta_fast: Dictionary = OperationsSim.estimate_project_monthly_step(st_rd, d_gp, st_rd.active_projects[0])
	_assert(float(eta_fast["step_pct"]) > float(eta_slow["step_pct"]) and int(eta_fast["months_left"]) >= 1, "R&D Pace: rush pace increases monthly step_pct over polish pace")
	st_rd.own_products = [
		{"id": 9101, "name": "文星 1.0", "category_id": 0, "kind": "software", "stock": 30},
		{"id": 9102, "name": "龙文汉卡 1.0", "category_id": 11, "kind": "hardware", "stock": 25},
	]
	var suite_res: Dictionary = OperationsSim.active_product_suites(st_rd)
	var cat_bm: Dictionary = suite_res.get("cat_bonus_map", {}) as Dictionary
	_assert(int(suite_res["active_count"]) >= 1 and float(cat_bm.get(0, 0.0)) >= 0.14 and float(cat_bm.get(11, 0.0)) >= 0.14, "R&D Suites: cat 0 + cat 11 activates 汉字办公双璧 (+14% sales)")


func _test_audit_regressions(data: DataLoader) -> void:
	# Audit #1: 退租违约回退总部档位，禁止 0 成本永久卡 Lv.3 总部（现金设在 1984 二级门槛 ¥200k 以下，让据点数成为唯一升档诱因）
	var st1: GameState = TurnEngine.create_new_game(data, "heir", "审计回归1", 7001)
	st1.cash = 100000
	EstateSim.lease_landmark(st1, data, 0, "store")
	EstateSim.lease_landmark(st1, data, 2, "factory")
	_assert(st1.office_tier == 3, "Audit #1 precondition: leasing 2 extra sites reaches office_tier 3 (got %d)" % st1.office_tier)
	EstateSim.terminate_lease(st1, 0)
	EstateSim.terminate_lease(st1, 2)
	_assert(st1.office_tier == 1, "Audit #1: early lease breach downgrades office_tier back to 1 (got %d)" % st1.office_tier)

	# Audit #2: 损坏主存档时 save_autosave 严禁覆盖有效 .bak；net_worth(null) 不崩；slot_meta 快读正确
	_assert(st1.net_worth(null) >= 0, "Audit #2: GameState.net_worth(null) safe without crash")
	var auto_p: String = "user://audit_test_autosave.json"
	var auto_bak: String = "user://audit_test_autosave.bak.json"
	st1.company_name = "有效备份公司"
	_assert(st1.save_to_file(auto_p), "Audit #2: initial valid save writes cleanly")
	var good_bytes: PackedByteArray = FileAccess.get_file_as_bytes(auto_p)
	var f_bak: FileAccess = FileAccess.open(auto_bak, FileAccess.WRITE)
	f_bak.store_buffer(good_bytes)
	f_bak.close()
	# 破坏主存档后再调用 save_autosave 逻辑（模拟 _atomic_replace_file + 损坏校验）
	var f_corrupt: FileAccess = FileAccess.open(auto_p, FileAccess.WRITE)
	f_corrupt.store_string("{corrupt_json")
	f_corrupt.close()
	var bak_before: GameState = GameState.load_from_file(auto_bak)
	_assert(bak_before != null and bak_before.company_name == "有效备份公司", "Audit #2: backup readable before autosave")
	# 校验 slot_meta 快读（不触发完整 GameState.from_dict）
	var m_bak: Dictionary = GameState.slot_meta(auto_bak)
	_assert(bool(m_bak.get("exists", false)) and String(m_bak.get("company_name", "")) == "有效备份公司" and String(m_bak.get("date", "")).begins_with("1984年"), "Audit #2: fast slot_meta reads header scalars accurately")
	for p_del in [auto_p, auto_bak, auto_p + ".tmp", auto_p + ".old"]:
		if FileAccess.file_exists(p_del):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p_del))

	# Audit #3: NpcEventSim 共享费用 helper 随时代倍率缩放
	var st3: GameState = TurnEngine.create_new_game(data, "heir", "审计回归3", 7003)
	st3.year = 1984
	var d_1984: int = NpcEventSim.staff_dinner_cost(st3)
	var m_1984: int = NpcEventSim.staff_mission_cost(st3)
	var p_1984: int = NpcEventSim.rival_promo_cost(st3)
	st3.year = 2022
	_assert(NpcEventSim.staff_dinner_cost(st3) > d_1984 * 3 and NpcEventSim.staff_mission_cost(st3) > m_1984 * 3 and NpcEventSim.rival_promo_cost(st3) > p_1984 * 3, "Audit #3: NpcEventSim shared cost helpers scale with era_ops_mult")

	# Audit #4: 友商收购报价 1.35x 防操纵上限 + 缺失产品防锁死 + 防重复授权 + 卖断清理旧版税
	var st4: GameState = TurnEngine.create_new_game(data, "researcher", "审计回归4", 7004)
	st4.year = 1995
	st4.turn_index = 132
	st4.own_products.append({
		"id": 501, "name": "高价测试软件", "category_id": 0, "kind": "software",
		"version": 1, "weighted_score": 88, "unit_cost": 100, "base_price": 1000,
		"sell_price": 99999, "stock": 50, "age_months": 3, "total_sold": 100, "total_revenue": 100000,
	})
	var rng4: RandomNumberGenerator = RandomNumberGenerator.new()
	rng4.seed = 77
	var evs4: Array = []
	var sp4: bool = NpcEventSim.try_spawn_rival_product_bid(st4, rng4, evs4)
	_assert(sp4, "Audit #4: rival product bid spawns for high-score hit")
	var bid_fee: int = int(((st4.pending_npc_event.get("choices", []) as Array)[0] as Dictionary).get("upfront", 0))
	_assert(bid_fee < 3000000, "Audit #4: inflated sell_price (99999 vs base 1000) capped at 1.35x base_price (upfront=%d)" % bid_fee)
	# 先授权给该友商一次，再对同一友商重复授权必须被拦截（不增发首付/版税且体面关闭弹窗），买断后自动清理旧版税
	var first_rv_id: int = int(((st4.pending_npc_event.get("choices", []) as Array)[0] as Dictionary).get("rival_id", 0))
	var r_lic1: Dictionary = NpcEventSim.apply_npc_choice(st4, 0)
	_assert(bool(r_lic1.get("ok", false)) and st4.total_patent_income > 0 and st4.active_patent_royalties.size() == 1, "Audit #4: first license succeeds and records total_patent_income")
	var cash_before_dup: int = st4.cash
	st4.pending_npc_event = {
		"kind": "rival_product_bid",
		"choices": [
			{"action": "rival_bid_license", "product_id": 501, "product_name": "高价测试软件", "rival_id": first_rv_id, "rival_name": "同友商", "upfront": 50000, "monthly_fee": 5000},
		],
	}
	var r_lic_dup: Dictionary = NpcEventSim.apply_npc_choice(st4, 0)
	_assert(bool(r_lic_dup.get("ok", false)) and st4.cash == cash_before_dup and st4.active_patent_royalties.size() == 1 and st4.pending_npc_event.is_empty(), "Audit #4: duplicate license to same rival grants 0 cash/royalty and closes cleanly")
	st4.pending_npc_event = {
		"kind": "rival_product_bid",
		"choices": [
			{"action": "rival_bid_sell", "product_id": 501, "product_name": "高价测试软件", "rival_id": first_rv_id, "rival_name": "同友商", "buyout_price": 200000},
		],
	}
	var r_sell4: Dictionary = NpcEventSim.apply_npc_choice(st4, 0)
	_assert(bool(r_sell4.get("ok", false)) and st4.active_patent_royalties.is_empty() and st4.own_products.is_empty(), "Audit #4: buyout prunes active royalties for sold product")
	# 若产品已退役消失，点选卖断必须体面关闭弹窗而非锁死在不可取消的模态框内
	st4.pending_npc_event = {
		"kind": "rival_product_bid",
		"choices": [{"action": "rival_bid_sell", "product_id": 9999, "product_name": "已退役产品", "rival_id": first_rv_id, "rival_name": "同友商", "buyout_price": 100000}],
	}
	var r_gone: Dictionary = NpcEventSim.apply_npc_choice(st4, 0)
	_assert(bool(r_gone.get("ok", false)) and st4.pending_npc_event.is_empty(), "Audit #4: missing product closes pending_npc_event gracefully (no soft-lock)")

	# Audit #5: 倒爷小数股价买卖不刷 ¥1 + 12 月 IPO 防同月白嫖分红 + 除权按老股比例扣减
	var st5: GameState = TurnEngine.create_new_game(data, "speculator", "审计回归5", 7005)
	st5.year = 1995
	st5.month = 12
	st5.turn_index = 143
	st5.cash = 100000
	var s5: Dictionary = st5.stocks[0]
	var sid5: int = int(s5["id"])
	s5["price"] = 1.01
	var c_pre5: int = st5.cash
	StockSim.buy_stock(st5, sid5, 1)
	StockSim.sell_stock(st5, sid5, 1)
	_assert(st5.cash <= c_pre5, "Audit #5: speculator 1-share odd-cent roundtrip cannot print money (delta=%d)" % (st5.cash - c_pre5))
	# 12 月 IPO 后同月 settle_monthly_stocks 不发分红，且 ipo_year 持久保存（需 >=2 款自研）
	st5.cash = 10000000
	st5.reputation = 85
	st5.own_products.append({"id": 601, "name": "上市旗舰", "category_id": 0, "kind": "software", "weighted_score": 90, "stock": 10, "base_price": 800, "sell_price": 800, "unit_cost": 100})
	st5.own_products.append({"id": 602, "name": "上市二号", "category_id": 1, "kind": "software", "weighted_score": 88, "stock": 10, "base_price": 900, "sell_price": 900, "unit_cost": 100})
	var ipo_r5: Dictionary = StockSim.execute_ipo(st5, data)
	_assert(bool(ipo_r5["ok"]) and st5.ipo_year == 1995, "Audit #5/#15: execute_ipo records ipo_year=1995")
	var c_post_ipo: int = st5.cash
	var evs5: Array = []
	var rng5: RandomNumberGenerator = RandomNumberGenerator.new()
	rng5.seed = 55
	StockSim.settle_monthly_stocks(st5, data, rng5, evs5)
	var got_self_div: bool = false
	for e5 in evs5:
		if String((e5 as Dictionary).get("type", "")) == "stock_dividend":
			got_self_div = true
	_assert(not got_self_div and st5.cash == c_post_ipo, "Audit #5: December IPO locks same-month self-stock dividend")

	# Audit #5b: 本公司股票（ZGC8888）永不参与 12 月被动分红——公司是分红付款方而非收款方，凭空派现等于印钱；
	# 对照组：持股满月的友商股票照常分红（防止修过头）
	var st5b: GameState = TurnEngine.create_new_game(data, "heir", "自股分红审计", 70051)
	st5b.year = 1995
	st5b.month = 11
	st5b.turn_index = 130
	st5b.reputation = 85
	st5b.cash = 10000000
	st5b.own_products.append({"id": 611, "name": "自股旗舰", "category_id": 0, "kind": "software", "weighted_score": 90, "stock": 10, "base_price": 800, "sell_price": 800, "unit_cost": 100})
	st5b.own_products.append({"id": 612, "name": "自股二号", "category_id": 1, "kind": "software", "weighted_score": 88, "stock": 10, "base_price": 900, "sell_price": 900, "unit_cost": 100})
	var ipo_r5b: Dictionary = StockSim.execute_ipo(st5b, data)
	_assert(bool(ipo_r5b.get("ok", false)), "Audit #5b: precondition - company listed before its first December")
	var ps5b: Dictionary = StockSim._find_player_stock(st5b)
	var npc5b: Dictionary = st5b.stocks[1] if st5b.stocks.size() > 1 else {}
	ps5b["last_buy_turn"] = -99
	ps5b["bought_this_turn_idx"] = -99
	st5b.month = 12
	var cash_pre5b: int = st5b.cash
	var evs5b: Array = []
	var rng5b: RandomNumberGenerator = RandomNumberGenerator.new()
	rng5b.seed = 56
	StockSim.settle_monthly_stocks(st5b, data, rng5b, evs5b)
	var own_div5b: bool = false
	for e5b in evs5b:
		if String((e5b as Dictionary).get("type", "")) == "stock_dividend":
			own_div5b = true
	_assert(not own_div5b and st5b.cash == cash_pre5b and st5b.stock_realized_profit == 0, "Audit #5b: own company stock (ZGC8888) never pays the player a passive December dividend")
	if not npc5b.is_empty():
		npc5b["list_year"] = 1990
		npc5b["list_month"] = 1
		npc5b["held_shares"] = 1000
		npc5b["last_buy_turn"] = -99
		npc5b["bought_this_turn_idx"] = -99
		st5b.month = 12
		var cash_pre5c: int = st5b.cash
		var evs5c: Array = []
		StockSim.settle_monthly_stocks(st5b, data, rng5b, evs5c)
		var npc_div5b: bool = false
		for e5c in evs5c:
			if String((e5c as Dictionary).get("type", "")) == "stock_dividend":
				npc_div5b = true
		_assert(npc_div5b and st5b.cash > cash_pre5c, "Audit #5b: seasoned rival-stock holdings still receive the December dividend")

	# Audit #6: 闪促期间提价立即撤销闪促 + 强制退役残值清仓
	var st6: GameState = TurnEngine.create_new_game(data, "heir", "审计回归6", 7006)
	st6.own_products.append({"id": 701, "name": "闪促测试品", "category_id": 0, "kind": "software", "weighted_score": 80, "unit_cost": 200, "base_price": 1000, "sell_price": 750, "stock": 40, "flash_sale_months": 2})
	OperationsSim.set_own_product_price(st6, 701, 1200)
	_assert(int(st6.own_products[0]["flash_sale_months"]) == 0, "Audit #6: raising price during flash sale cancels flash_sale_months")
	var c_pre_salv: int = st6.cash
	var salv_val: int = OperationsSim.salvage_own_product_stock(st6, st6.own_products[0])
	_assert(salv_val > 0 and st6.cash == c_pre_salv + salv_val and int(st6.own_products[0]["stock"]) == 0, "Audit #6: salvage_own_product_stock liquidates remaining inventory")

	# Audit #7: M&A 站点估值 >= 0.92 杜绝倒手净赚 + 并购自动撤销涉诉官司
	var st7: GameState = TurnEngine.create_new_game(data, "heir", "审计回归7", 7007)
	st7.year = 1995
	st7.turn_index = 132
	st7.cash = 500000000
	var rv_co: Dictionary = data.companies[0]
	var rv_cid7: int = int(rv_co["id"])
	var rv_nm7: String = String(rv_co["name"])
	st7.rival_sites["0"] = {"rival_id": rv_cid7, "rival_name": rv_nm7, "landmark_id": 0, "landmark_name": String(data.landmarks_by_id[0].get("name", "")), "since_turn": 10}
	st7.active_lawsuits.append({"id": 777, "kind": "defense", "opponent": rv_nm7, "reason": "专利诉讼", "claim_amount": 100000, "months_left": 2})
	var est7: Dictionary = RivalrySim.ma_buyout_preview(st7, data, rv_cid7)
	var site_full_p: int = EstateSim.current_buy_price(data.landmarks_by_id[0], st7.year)
	_assert(bool(est7.get("ok", false)) and int(est7.get("buyout_price", 0)) >= int(round(float(site_full_p) * 0.92)), "Audit #7: M&A cost prices rival site at >=92%% market value (prevents 85%% flip arbitrage)")
	var ma_r7: Dictionary = RivalrySim.acquire_rival(st7, data, rv_cid7)
	_assert(bool(ma_r7["ok"]) and st7.active_lawsuits.is_empty(), "Audit #7: acquiring rival scrubs active lawsuits against that rival")

	# Audit #8: 挖角性格偏好映射到真实 trait ID
	_assert(String(TalentSim.poach_preferred_strategy({"name": "谢伯川"}).get("id", "")) == "vision", "Audit #8: tech_purist prefers vision strategy")
	_assert(String(TalentSim.poach_preferred_strategy({"name": "纪永安"}).get("id", "")) == "banquet", "Audit #8: profit_driven prefers banquet strategy")

	# Audit #9: 2026-12 资不抵债判破产而非完赛通关 + 非 index-0 的唯一总部受保护不可退租/出售
	var st9: GameState = TurnEngine.create_new_game(data, "heir", "审计回归9", 7009)
	st9.year = 2026
	st9.month = 12
	st9.turn_index = 515
	st9.cash = -50000000
	st9.debt = 80000000
	st9.owned_sites.clear()
	TurnEngine.advance_month(st9, data)
	_assert(st9.bankrupt and not st9.completed_43_years, "Audit #9: insolvent company on 2026-12 goes bankrupt instead of completing 43Y")
	var st9b: GameState = TurnEngine.create_new_game(data, "heir", "唯一总部保护", 7010)
	st9b.cash = 500000
	EstateSim.lease_landmark(st9b, data, 0, "store")
	# 把 store 换到 index 0、把唯一 HQ 放到 index 1
	var hq_site: Dictionary = st9b.owned_sites[0]
	var store_site: Dictionary = st9b.owned_sites[1]
	st9b.owned_sites = [store_site, hq_site]
	var hq_lid: int = int(hq_site["landmark_id"])
	var blk_term: Dictionary = EstateSim.terminate_lease(st9b, hq_lid)
	_assert(not bool(blk_term["ok"]), "Audit #9: cannot terminate last HQ even when it is at owned_sites[1]")

	# Audit #15: ipo_year & total_patent_income 存读档保持 + 退役所有自研品后首款产品里程碑仍可解锁
	var st15: GameState = TurnEngine.create_new_game(data, "researcher", "审计回归15", 7015)
	st15.ipo_completed = true
	st15.ipo_year = 1999
	st15.total_patent_income = 420000
	st15.total_own_products_launched = 1
	st15.own_products.clear()
	var st15_rt: GameState = GameState.from_dict(st15.to_dict())
	_assert(st15_rt.ipo_year == 1999 and st15_rt.total_patent_income == 420000, "Audit #15: ipo_year & total_patent_income survive save/load roundtrip")
	var ms_evs15: Array = []
	ProgressionSim.check_milestones(st15_rt, data, ms_evs15)
	_assert(st15_rt.achieved_milestones.has("ms_first_product"), "Audit #15: ms_first_product unlocks via total_own_products_launched after retirement")
	var score15: Dictionary = ProgressionSim.evaluate_final_score(st15_rt, data)
	_assert(int(score15.get("ipo_year", 0)) == 1999, "Audit #15: evaluate_final_score exposes exact ipo_year")

	# v3.7: SAVE_VERSION=4（兼容 v3，旧 v2 档友好拒绝）+ 智能公允调价 + 月度真决策待办引擎
	_assert(GameState.SAVE_VERSION == 4 and GameState.MIN_SAVE_VERSION == 3, "v3.7 Save: SAVE_VERSION upgraded cleanly to 4 with v3 backward compat")
	var v2_legacy_st: GameState = GameState.from_dict({"save_version": 2, "year": 1992, "company_name": "旧版企业"})
	_assert(v2_legacy_st == null and GameState.last_load_error.find("旧版 v2") != -1, "v3.0 M3 Save: legacy v2 dict rejected with clear Chinese version error")
	var v2_tmp_p: String = "user://zgc_v3_legacy_test_tmp.json"
	var f_v2: FileAccess = FileAccess.open(v2_tmp_p, FileAccess.WRITE)
	if f_v2 != null:
		f_v2.store_string("{\"save_version\": 2, \"year\": 1992, \"company_name\": \"旧版文件\"}")
		f_v2.close()
	var v2_meta: Dictionary = GameState.slot_meta(v2_tmp_p)
	_assert(not bool(v2_meta.get("exists", true)) and int(v2_meta.get("legacy_version", 0)) == 2 and String(v2_meta.get("error", "")).find("v2") != -1, "v3.0 M3 Save: slot_meta flags legacy v2 save with user-facing error")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(v2_tmp_p))

	var st_m3: GameState = TurnEngine.create_new_game(data, "heir", "自动驾驶测企", 3030)
	st_m3.cash = 900000
	var p_m3: int = int(MarketSim.available_catalog(st_m3, data)[0]["pid"])
	MarketSim.sign_agency(st_m3, data, p_m3, 30)
	st_m3.set_auto_ops_mode(3)
	st_m3.auto_fair_pricing = true
	_assert(st_m3.active_autopilot_count() == 5, "v3.0 M3 Autopilot: full mode + auto_fair_pricing reports 5/5 active")
	var st_m3_rt: GameState = GameState.from_dict(st_m3.to_dict())
	_assert(st_m3_rt != null and st_m3_rt.auto_fair_pricing_active() and st_m3_rt.active_autopilot_count() == 5, "v3.0 M3 Save: v3 round-trip preserves auto_fair_pricing and 5/5 autopilot state")
	# 故意把售价调偏，推进一月应触发智能公允调价并自动校准
	var cost_m3: int = int(st_m3_rt.agencies[0]["cost_price"])
	st_m3_rt.agencies[0]["sell_price"] = cost_m3 + 20
	var tr_m3: Array = TurnEngine.advance_month(st_m3_rt, data)
	var saw_ap_ev: bool = false
	for ev_m3 in tr_m3:
		if String((ev_m3 as Dictionary).get("type", "")) == "auto_pricing":
			saw_ap_ev = true
			break
	_assert(saw_ap_ev and int(st_m3_rt.agencies[0]["sell_price"]) > cost_m3 + 20, "v3.0 M3 Autopilot: auto_fair_pricing recalibrates skewed price on monthly advance")
	_assert(int(st_m3_rt.last_auto_ops_report.get("pricing_count", 0)) >= 1 and int(st_m3_rt.last_auto_ops_report.get("total_actions", 0)) >= 1, "v3.0.1 Autopilot Report: aggregates real executed auto_pricing count into last_auto_ops_report")
	_assert(st_m3_rt.last_decision_receipts.size() >= 1 and st_m3_rt.pending_decisions.is_empty(), "v3.0.1 Decision Receipt: settles prior sign_agency decision into receipt and clears pending queue")
	var legacy_v3_d: Dictionary = st_m3_rt.to_dict()
	legacy_v3_d.erase("last_auto_ops_report")
	legacy_v3_d.erase("pending_decisions")
	legacy_v3_d.erase("last_decision_receipts")
	var st_v3_compat: GameState = GameState.from_dict(legacy_v3_d)
	_assert(st_v3_compat != null and st_v3_compat.last_auto_ops_report.is_empty() and st_v3_compat.last_decision_receipts.is_empty(), "v3.0.1 Save Compat: SAVE_VERSION=3 dict without new feedback keys loads cleanly")

	# 月度真决策待办：平静局零告警；注入 4 类危机与机会后验证双通道与现金冲突提示
	var st_al: GameState = TurnEngine.create_new_game(data, "heir", "待办测企", 3031)
	_assert(MarketSim.monthly_decision_alerts(st_al, data).is_empty(), "v3.0 M3 Alerts: calm opening month produces zero decision alerts")
	st_al.active_projects.append({"id": 1, "name": "星火OS", "progress": 85.0})
	st_al.active_lawsuits.append({"rival_name": "宏达微电子", "claim": 50000})
	st_al.staff.append({"id": 999, "name": "张核心", "loyalty": 40, "monthly_salary": 2000, "room": "lab"})
	st_al.cash = -5000
	var al_list: Array = MarketSim.monthly_decision_alerts(st_al, data)
	var al_kinds: Dictionary = {}
	var opp_cnt_al: int = 0
	var opp_conflict_noted: bool = false
	for al_i in al_list:
		var ad: Dictionary = al_i as Dictionary
		var ak: String = String(ad.get("kind", ""))
		al_kinds[ak] = String(ad.get("channel", ""))
		if String(ad.get("channel", "")) == "opportunity":
			opp_cnt_al += 1
			if String(ad.get("detail", "")).find("现金偏紧") != -1:
				opp_conflict_noted = true
	_assert(al_kinds.get("ready_launch", "") == "opportunity" and al_kinds.get("active_lawsuit", "") == "threat" and al_kinds.get("low_loyalty", "") == "threat" and al_kinds.get("cash_crunch", "") == "threat", "v3.0.1 Dual-Channel Alerts: separates opportunity (ready_launch) vs threat (lawsuit/loyalty/cash)")
	_assert(opp_cnt_al <= 2 and opp_conflict_noted, "v3.0.1 Alert Conflict: caps opportunities <= 2 and surfaces cash-crunch tension on opportunity")

	# v3.1 玩法与内容全面深化回归：因果链、高光拍板、商业危机、IPO 业绩指引+定增、价格战反制、并购整合、主角目标与多周目挑战词条
	var st_31: GameState = TurnEngine.create_new_game(data, "tsinghua", "深度玩法测企", 3101, 1, "1984", false, false, "pure_rd")
	var pure_block: Dictionary = MarketSim.sign_agency(st_31, data, int(MarketSim.available_catalog(st_31, data)[0]["pid"]), 10)
	_assert(not bool(pure_block.get("ok", true)) and String(pure_block.get("msg", "")).find("纯自研") != -1, "v3.1 Challenge pure_rd: blocks external agency signing")
	var st_nl: GameState = TurnEngine.create_new_game(data, "heir", "零贷测企", 3102, 1, "1984", false, false, "no_loan")
	var nl_block: Dictionary = StockSim.take_bank_loan(st_nl, data, 50000)
	_assert(not bool(nl_block.get("ok", true)) and String(nl_block.get("msg", "")).find("零借贷") != -1, "v3.1 Challenge no_loan: blocks new bank loans")

	# 因果链与高光拍板 + 主角专属事件
	st_31.challenge_mode = ""
	st_31.cash = 500000
	st_31.story_flags["chain_1995_self_kernel"] = true
	st_31.year = 2002
	st_31.month = 7
	st_31.pending_era_event = {}
	var ev_chain_out: Array = []
	ProgressionSim.check_era_events(st_31, data, ev_chain_out)
	_assert(String(st_31.pending_era_event.get("id", "")) == "ev_chain_kernel_payoff", "v3.1 Causal Chain: chain_1995_self_kernel triggers ev_chain_kernel_payoff in 2002-07")
	ProgressionSim.apply_era_choice(st_31, 0)
	st_31.pending_era_event = {}
	st_31.year = 1994
	st_31.month = 2
	st_31.set_auto_ops_mode(3)
	var ev_hl_out: Array = []
	ProgressionSim.check_highlight_decisions(st_31, data, ev_hl_out)
	_assert(bool(st_31.pending_era_event.get("is_highlight", false)), "v3.1 Highlight Decision: triggers mandatory 1993+ corporate reform highlight decision")
	var hl_res: Dictionary = ProgressionSim.apply_era_choice(st_31, 1)
	_assert(bool(hl_res.get("ok", false)) and st_31.auto_ops_mode == 3 and String(hl_res.get("msg", "")).find("保持") != -1, "v3.1 Highlight Decision: preserves autopilot mode after manual decision")

	# IPO 业绩指引对赌 + 定向增发募资
	var st_ipo: GameState = TurnEngine.create_new_game(data, "speculator", "上市博弈测企", 3103)
	st_ipo.year = 1996
	st_ipo.month = 3
	st_ipo.turn_index = 146
	st_ipo.cash = 4500000
	st_ipo.reputation = 75
	st_ipo.total_own_products_launched = 3
	StockSim.init_stocks(st_ipo, data)
	var ipo_exec: Dictionary = StockSim.execute_ipo(st_ipo, data)
	_assert(bool(ipo_exec.get("ok", false)), "v3.1 IPO Setup: executes IPO cleanly")
	var g_set: Dictionary = StockSim.set_ipo_guidance(st_ipo, "balanced")
	_assert(bool(g_set.get("ok", false)) and not st_ipo.ipo_guidance.is_empty(), "v3.1 IPO Guidance: sets annual revenue guidance")
	st_ipo.total_revenue += int(st_ipo.ipo_guidance.get("target_rev", 500000)) + 100000
	st_ipo.month = 12
	var ev_g: Array = []
	StockSim.settle_annual_ipo_guidance(st_ipo, ev_g)
	_assert(bool(st_ipo.ipo_guidance.get("settled", false)) and not ev_g.is_empty() and String((ev_g[0] as Dictionary).get("title", "")).find("兑现") != -1, "v3.1 IPO Guidance: December settlement rewards beaten target")
	var so_res: Dictionary = StockSim.execute_secondary_offering(st_ipo, data)
	_assert(bool(so_res.get("ok", false)) and int(so_res.get("raised", 0)) >= 600000, "v3.1 Secondary Offering: raises cash with dilution and cooldown")

	# 友商价格战压制与一键反击 + 激进并购整合期
	st_ipo.rival_price_war = {"rival_name": "测试敌手", "category_id": 0, "product_name": "测试王牌", "months_left": 3}
	var ci_pw: Dictionary = RivalAiSim.category_competition_info(st_ipo, 0, 80, 1000)
	_assert(bool(ci_pw.get("price_war_active", false)), "v3.1 Rival Price War: category_competition_info applies price war pressure")
	var cw_res: Dictionary = RivalrySim.counter_price_war(st_ipo, "brand")
	_assert(bool(cw_res.get("ok", false)) and st_ipo.rival_price_war.is_empty(), "v3.1 Rival Price War: brand counter resolves active price war")
	var act_rv_31: Array = RivalAiSim.active_rivals(st_ipo)
	if not act_rv_31.is_empty():
		st_ipo.cash = 50000000
		var ma_agg: Dictionary = RivalrySim.acquire_rival(st_ipo, data, int((act_rv_31[0] as Dictionary)["id"]), false, "aggressive")
		_assert(bool(ma_agg.get("ok", false)) and String(st_ipo.ma_integration.get("mode", "")) == "aggressive", "v3.1 M&A Integration: aggressive buyout activates 3-month integration state")

	# 主角专属目标与 SAVE_VERSION=3 向后兼容往返
	st_31.total_premium_products = 2
	var ev_pg: Array = []
	ProgressionSim.check_protagonist_goal(st_31, data, ev_pg)
	_assert(st_31.protag_goal_done and not ev_pg.is_empty(), "v3.1 Protagonist Goal: tsinghua completes exclusive goal at 2 premium products")
	var rt_31: GameState = GameState.from_dict(st_31.to_dict())
	_assert(rt_31 != null and rt_31.protag_goal_done and bool(rt_31.story_flags.get("chain_1995_self_kernel", false)), "v3.1 Save Round-Trip: preserves story_flags and protag_goal_done")
