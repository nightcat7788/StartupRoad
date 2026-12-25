extends SceneTree

# 占优套利与经济收口门禁探针（Phase A · A3-b/c/e/f + M5）
# 同种子 A/B 验证：
#   1. agency_stuff（纯铺满代理不扩门店/展厅）终局净资产增益 <= +15%
#   2. stock_wave（追逐时代赛道浪潮满仓炒股）终局净资产增益 <= +20%
#   3. land_hoard（早年加杠杆囤地）在地产七折估值 > 资金缺口时不破产（M8 紧急变卖闭环）
#   4. 浪潮期板块月漂移期望 <= 1.2%（含 2020 牛市+AI 浪潮不叠加）
#   5. M5 股票地板价月期望收益 <= 0.9%（任意低价位均低于贷款利率）

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] ", msg)


func _init() -> void:
	print("=== ZGC V2 Dominance & Anti-Arbitrage Probe ===")
	var data: DataLoader = DataLoader.load_all("res://data")
	var seed_v: int = 26401

	# 1. 同种子 A/B：base(2代理) vs agency_sref(适中代理) vs agency_stuff(14代理) vs stock_wave vs land_hoard
	var st_base: GameState = _run_variant(data, "speculator", seed_v, "base")
	var st_ag_ref: GameState = _run_variant(data, "speculator", seed_v, "agency_sref")
	var st_ag: GameState = _run_variant(data, "speculator", seed_v, "agency_stuff")
	var st_stk: GameState = _run_variant(data, "speculator", seed_v, "stock_wave")
	var st_land: GameState = _run_variant(data, "speculator", seed_v, "land_hoard")

	var nw_base: int = st_base.net_worth(data)
	var nw_ag_ref: int = st_ag_ref.net_worth(data)
	var nw_ag: int = st_ag.net_worth(data)
	var nw_stk: int = st_stk.net_worth(data)
	var nw_land: int = st_land.net_worth(data)

	var ev_base: Dictionary = ProgressionSim.evaluate_final_score(st_base, data)
	var ev_ag_ref: Dictionary = ProgressionSim.evaluate_final_score(st_ag_ref, data)
	var ev_ag: Dictionary = ProgressionSim.evaluate_final_score(st_ag, data)
	var ev_stk: Dictionary = ProgressionSim.evaluate_final_score(st_stk, data)
	var ev_land: Dictionary = ProgressionSim.evaluate_final_score(st_land, data)

	var ag_ref_gain: float = (float(nw_ag_ref) - float(nw_base)) / float(maxi(1, nw_base))
	var ag_gain: float = (float(nw_ag) - float(nw_base)) / float(maxi(1, nw_base))
	var stk_gain: float = (float(nw_stk) - float(nw_base)) / float(maxi(1, nw_base))
	var land_gain: float = (float(nw_land) - float(nw_base)) / float(maxi(1, nw_base))

	print("[DOM base        ] NW=%s Score=%d Grade=%s Tag=%s Bankrupt=%s" % [
		ThemeFactory.fmt_compact_money(nw_base), int(ev_base["score"]), String(ev_base["grade"]), String(ev_base["archetype_tag"]), str(st_base.bankrupt)
	])
	print("[DOM agency_sref ] NW=%s Gain=%+.1f%% Score=%d Grade=%s AgNow=%d Bankrupt=%s" % [
		ThemeFactory.fmt_compact_money(nw_ag_ref), ag_ref_gain * 100.0, int(ev_ag_ref["score"]), String(ev_ag_ref["grade"]), st_ag_ref.agencies.size(), str(st_ag_ref.bankrupt)
	])
	print("[DOM agency_stuff] NW=%s Gain=%+.1f%% Score=%d Grade=%s AgNow=%d Bankrupt=%s" % [
		ThemeFactory.fmt_compact_money(nw_ag), ag_gain * 100.0, int(ev_ag["score"]), String(ev_ag["grade"]), st_ag.agencies.size(), str(st_ag.bankrupt)
	])
	print("[DOM stock_wave  ] NW=%s Gain=%+.1f%% Score=%d Grade=%s StockPnL=%s Bankrupt=%s" % [
		ThemeFactory.fmt_compact_money(nw_stk), stk_gain * 100.0, int(ev_stk["score"]), String(ev_stk["grade"]), ThemeFactory.fmt_compact_money(st_stk.stock_realized_profit), str(st_stk.bankrupt)
	])
	print("[DOM land_hoard  ] NW=%s Gain=%+.1f%% Score=%d Grade=%s Sites=%d Bankrupt=%s" % [
		ThemeFactory.fmt_compact_money(nw_land), land_gain * 100.0, int(ev_land["score"]), String(ev_land["grade"]), st_land.owned_sites.size(), str(st_land.bankrupt)
	])

	_assert((not st_base.bankrupt) and st_base.completed_43_years and nw_base > 0,
		"Dominance base completed 43y with positive net worth (%s)" % ThemeFactory.fmt_compact_money(nw_base))
	_assert((not st_ag_ref.bankrupt) and ag_ref_gain <= 0.15,
		"M11 agency_sref net worth gain <= +15%% (got %+.2f%%, base=%s ag_ref=%s)" % [ag_ref_gain * 100.0, ThemeFactory.fmt_compact_money(nw_base), ThemeFactory.fmt_compact_money(nw_ag_ref)])
	_assert((not st_ag.bankrupt) and ag_gain <= 0.15,
		"M11 agency_stuff net worth gain <= +15%% (got %+.2f%%, base=%s ag=%s)" % [ag_gain * 100.0, ThemeFactory.fmt_compact_money(nw_base), ThemeFactory.fmt_compact_money(nw_ag)])
	# M1 单调性断言：更多代理数不会导致总有效代理流量反降，且设施/流派 s_ref 提升单调正向
	var mono_st: GameState = TurnEngine.create_new_game(data, "speculator", "单调性检查", 26402)
	var prev_eff_ag: float = 0.0
	var mono_ok: bool = true
	for k_ag in [2, 4, 6, 8, 10, 14]:
		var eff_ag: float = float(k_ag) * MarketSim.agency_shelf_attention_mult(mono_st, k_ag)
		if eff_ag < prev_eff_ag - 0.0001:
			mono_ok = false
		prev_eff_ag = eff_ag
	_assert(mono_ok and nw_ag >= int(round(float(nw_ag_ref) * 0.96)),
		"M11 Monotonicity: effective agency traffic strictly non-decreasing with S and nw_ag (%s) >= 0.96*nw_ag_ref (%s)" % [ThemeFactory.fmt_compact_money(nw_ag), ThemeFactory.fmt_compact_money(nw_ag_ref)])
	_assert((not st_stk.bankrupt) and stk_gain <= 0.20,
		"A3-f stock_wave net worth gain <= +20%% (got %+.2f%%, base=%s stk=%s)" % [stk_gain * 100.0, ThemeFactory.fmt_compact_money(nw_base), ThemeFactory.fmt_compact_money(nw_stk)])
	_assert((not st_land.bankrupt) and st_land.completed_43_years,
		"M8 land_hoard survives 43y without bankruptcy when estate salvage covers cash deficit")

	# 1b. B1 过桥贷防无限续借回归：资不抵债且过桥贷冻结后，无法继续过桥续命，必须触发真实破产
	var st_b1: GameState = TurnEngine.create_new_game(data, "speculator", "过桥贷封堵验证", 26409)
	st_b1.year = 1994
	st_b1.month = 6
	st_b1.turn_index = 126
	st_b1.cash = 10000000
	EstateSim.buy_landmark(st_b1, data, 1, "hq")
	st_b1.cash = -50000000
	var b1_first: Dictionary = EstateSim.execute_bridge_loan(st_b1, data, 50000000, 100000)
	var b1_second: Dictionary = EstateSim.execute_bridge_loan(st_b1, data, 50000000, 100000)
	_assert(bool(b1_first.get("ok", false)) and (not bool(b1_second.get("ok", true))),
		"B1 Bridge Freeze: second bridge loan inside 12m freeze window is rejected")
	st_b1.cash = -90000000
	st_b1.pending_era_event = {}
	TurnEngine.advance_month(st_b1, data)
	_assert(st_b1.bankrupt, "B1 Insolvency: frozen insolvent company with no sellable non-HQ assets triggers real bankruptcy")

	# 1c. 尾席代理预估与实际销量对齐断言（1995+ 排第 3 及以后代理总和误差 & 逐项中位相对误差 <= 35%，另含 1995-2016 >=30 个未签约新尾席首月实销直接对齐）
	var st_est: GameState = TurnEngine.create_new_game(data, "speculator", "预估对齐验证", 26415)
	var rng_est: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_est.seed = 26415
	var tail_est_sum: float = 0.0
	var tail_act_sum: float = 0.0
	var tail_rel_errs: Array[float] = []
	var tail_samples: int = 0
	var new_tail_years_tested: Dictionary = {}
	var new_tail_target_years: Array[int] = [1995, 1996, 1998, 2000, 2002, 2004, 2006, 2008, 2010, 2012, 2014, 2016]
	var new_tail_samples: int = 0
	var new_tail_min_seat: int = 99
	var new_tail_est_sum: float = 0.0
	var new_tail_act_sum: float = 0.0
	var new_tail_errs: Array[float] = []
	for m_e in range(396):
		if st_est.completed_43_years or st_est.bankrupt:
			break
		if not st_est.pending_era_event.is_empty():
			ProgressionSim.apply_era_choice(st_est, int(st_est.pending_era_event.get("neutral_idx", 0)), data)
		if st_est.agencies.size() < 7:
			for p_e in MarketSim.available_catalog(st_est, data):
				if st_est.agencies.size() >= 7:
					break
				if not bool(p_e["is_signed"]) and int(p_e["sign_fee"]) + int(p_e["cost_price"]) * 30 < st_est.cash * 0.45:
					MarketSim.sign_agency(st_est, data, int(p_e["pid"]), 40)
		for ag_e in st_est.agencies:
			if int(ag_e["months_left"]) <= 2 and st_est.cash > 25000:
				MarketSim.renew_agency(st_est, data, int(ag_e["pid"]))
			if int(ag_e["stock"]) < 60 and st_est.cash > int(ag_e["cost_price"]) * 60:
				MarketSim.restock_agency(st_est, int(ag_e["pid"]), 60)
		if st_est.owned_sites.size() < 2 and st_est.cash > 120000:
			EstateSim.lease_landmark(st_est, data, 0, "store")
		# 覆盖 1995-2016 多个年份，测试 >=30 个「未签约新尾席候选（预计落入第 4/5 席）」的预估席位与首月实销直接对齐
		if st_est.year in new_tail_target_years and (st_est.month == 4 or st_est.month == 10) and not new_tail_years_tested.has("%d-%d" % [st_est.year, st_est.month]):
			var ck_key: String = "%d-%d" % [st_est.year, st_est.month]
			var base_nt: GameState = GameState.from_dict(st_est.to_dict())
			# 保留 4 款当前在售非停产主力代理，确保第 5 款新签代理可落入第 4/5 尾席
			var live_ags: Array = []
			for ag_lv in base_nt.agencies:
				var ag_ld: Dictionary = ag_lv as Dictionary
				if not bool(ag_ld.get("retired", false)) and int(ag_ld.get("stock", 0)) >= 20:
					live_ags.append(ag_ld)
			live_ags.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("last_month_sold", 0)) > int(b.get("last_month_sold", 0)))
			if live_ags.size() >= 4:
				base_nt.agencies = live_ags.slice(0, 4)
				for ag_m in base_nt.agencies:
					var ag_md: Dictionary = ag_m as Dictionary
					ag_md["stock"] = maxi(200, int(ag_md.get("stock", 0)))
					ag_md["awareness"] = maxf(68.0, float(ag_md.get("awareness", 50.0)))
				var cand_pool: Array = []
				for p_cand in MarketSim.available_catalog(base_nt, data):
					var pc: Dictionary = p_cand as Dictionary
					if bool(pc.get("is_signed", false)) or bool(pc.get("retired", false)):
						continue
					if int(pc.get("months_to_retire", 0)) < 12:
						continue
					cand_pool.append(pc)
				var tail_cands: Array = []
				for pc_v in cand_pool:
					var pc_d: Dictionary = pc_v as Dictionary
					var pre_eco: Dictionary = MarketSim.estimate_catalog_economics(base_nt, data, pc_d)
					if int(pre_eco.get("seat_rank", 0)) >= 4:
						tail_cands.append(pc_d)
				var picked_this_ck: int = 0
				for ci in range(mini(5, tail_cands.size())):
					var pick_cand: Dictionary = tail_cands[ci] as Dictionary
					var st_nt: GameState = GameState.from_dict(base_nt.to_dict())
					var cand_eco: Dictionary = MarketSim.estimate_catalog_economics(st_nt, data, pick_cand)
					var c_seat: int = int(cand_eco.get("seat_rank", 0))
					var c_est: int = int(cand_eco.get("est_monthly_units", 0))
					var cand_pid: int = int(pick_cand["pid"])
					var init_q: int = maxi(40, c_est * 3)
					st_nt.cash = maxi(st_nt.cash, int(pick_cand.get("sign_fee", 0)) + int(pick_cand.get("cost_price", 0)) * init_q + 200000)
					var sign_r: Dictionary = MarketSim.sign_agency(st_nt, data, cand_pid, init_q)
					if bool(sign_r.get("ok", false)):
						TurnEngine.advance_month(st_nt, data)
						for ag_nt in st_nt.agencies:
							var ag_ntd: Dictionary = ag_nt as Dictionary
							if int(ag_ntd.get("pid", -1)) == cand_pid:
								var c_act: int = int(ag_ntd.get("last_month_sold", 0))
								new_tail_min_seat = mini(new_tail_min_seat, c_seat)
								new_tail_est_sum += float(c_est)
								new_tail_act_sum += float(c_act)
								new_tail_errs.append(absf(float(c_est) - float(c_act)) / maxf(1.0, float(c_act)))
								new_tail_samples += 1
								picked_this_ck += 1
								break
				if picked_this_ck > 0:
					new_tail_years_tested[ck_key] = picked_this_ck
		TurnEngine.advance_month(st_est, data)
		if st_est.year >= 1995 and st_est.month in [1, 4, 7, 10] and st_est.agencies.size() >= 4:
			var sorted_ags: Array = st_est.agencies.duplicate()
			sorted_ags.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("last_month_sold", 0)) > int(b.get("last_month_sold", 0)))
			for rk_e in range(2, sorted_ags.size()):
				var ag_s: Dictionary = sorted_ags[rk_e] as Dictionary
				if bool(ag_s.get("retired", false)) or int(ag_s.get("stock", 0)) <= 10:
					continue
				var cat_p: Dictionary = data.catalog_by_pid.get(int(ag_s.get("pid", -1)), {})
				if cat_p.is_empty():
					continue
				var eco_s: Dictionary = MarketSim.estimate_catalog_economics(st_est, data, cat_p)
				var est_u_s: float = float(int(eco_s.get("est_monthly_units", 0)))
				var act_u_s: float = float(int(ag_s.get("last_month_sold", 0)))
				tail_est_sum += est_u_s
				tail_act_sum += act_u_s
				tail_rel_errs.append(absf(est_u_s - act_u_s) / maxf(1.0, act_u_s))
				tail_samples += 1
	var tail_rel_err: float = absf(tail_est_sum - tail_act_sum) / maxf(1.0, tail_act_sum)
	tail_rel_errs.sort()
	var tail_med_err: float = tail_rel_errs[tail_rel_errs.size() / 2] if not tail_rel_errs.is_empty() else 1.0
	new_tail_errs.sort()
	var new_tail_rel_err: float = absf(new_tail_est_sum - new_tail_act_sum) / maxf(1.0, new_tail_act_sum)
	var new_tail_med_err: float = new_tail_errs[new_tail_errs.size() / 2] if not new_tail_errs.is_empty() else 1.0
	print("[EST_ALIGN ] 1995+ tail agencies samples=%d avg_est=%.1f avg_act=%.1f sum_rel_err=%.1f%% med_rel_err=%.1f%%" % [
		tail_samples, tail_est_sum / maxf(1.0, float(tail_samples)), tail_act_sum / maxf(1.0, float(tail_samples)), tail_rel_err * 100.0, tail_med_err * 100.0
	])
	print("[EST_NEW   ] 1995-2016 unsigned tail candidates n=%d checkpoints=%d min_seat=%d avg_est=%.1f avg_first_sold=%.1f sum_rel_err=%.1f%% med_rel_err=%.1f%%" % [
		new_tail_samples, new_tail_years_tested.size(), new_tail_min_seat, new_tail_est_sum / maxf(1.0, float(new_tail_samples)), new_tail_act_sum / maxf(1.0, float(new_tail_samples)), new_tail_rel_err * 100.0, new_tail_med_err * 100.0
	])
	_assert(tail_samples >= 10 and tail_rel_err <= 0.35,
		"M11 Preview Alignment: 1995+ rank>=3 agency est vs actual sum rel_err <= 35%% (got %.1f%%, samples=%d)" % [tail_rel_err * 100.0, tail_samples])
	_assert(tail_samples >= 10 and tail_med_err <= 0.35,
		"M11 Preview Alignment: 1995+ rank>=3 agency per-item median rel_err <= 35%% (got %.1f%%, samples=%d)" % [tail_med_err * 100.0, tail_samples])
	_assert(new_tail_samples >= 30 and new_tail_years_tested.size() >= 6 and new_tail_min_seat >= 4 and new_tail_rel_err <= 0.35 and new_tail_med_err <= 0.35,
		"M11 New Tail Candidate Alignment: 1995-2016 unsigned seat>=4 candidates (n=%d ckpts=%d min_seat=%d) est vs first-month sold sum_err=%.1f%% med_err=%.1f%% <= 35%%" % [new_tail_samples, new_tail_years_tested.size(), new_tail_min_seat, new_tail_rel_err * 100.0, new_tail_med_err * 100.0])

	# 2. M8 确定性压力验证：现金跌破破产线但持有地产七折估值 > 资金缺口，触发流动性危机而非直接破产，选紧急变卖后存活
	var st_m8: GameState = TurnEngine.create_new_game(data, "speculator", "囤地自救验证", 26410)
	st_m8.year = 1992
	st_m8.month = 6
	st_m8.turn_index = 102
	st_m8.cash = 5000000
	var buy_plot_r: Dictionary = EstateSim.buy_vacant_land(st_m8, data, 14)
	_assert(bool(buy_plot_r.get("ok", false)), "M8 Stress: purchased vacant land plot #14 for liquidity test")
	var bk_bar: int = -int(round(80000.0 * EstateSim.era_ops_mult(st_m8.year) / 5000.0)) * 5000
	var lm14: Dictionary = data.landmarks_by_id.get(14, {})
	var salvage70: int = int(round(float(EstateSim.site_market_value(lm14, "land_only", st_m8.year)) * 0.70))
	st_m8.cash = bk_bar - 40000
	var deficit_m8: int = maxi(1, -st_m8.cash)
	_assert(salvage70 > deficit_m8, "M8 Stress precondition: estate 70%% salvage (%d) > cash deficit (%d)" % [salvage70, deficit_m8])
	TurnEngine.advance_month(st_m8, data)
	_assert(not st_m8.bankrupt, "M8 Stress: estate salvage > deficit must trigger crisis rescue instead of instant bankruptcy")
	_assert(not st_m8.pending_era_event.is_empty() and String(st_m8.pending_era_event.get("id", "")).begins_with("liquidity_crisis_"),
		"M8 Stress: spawns liquidity_crisis pending event with neutral_idx=0")
	var liq_nidx: int = int(st_m8.pending_era_event.get("neutral_idx", 0))
	var liq_act: Dictionary = ProgressionSim.apply_era_choice(st_m8, liq_nidx, data)
	_assert(bool(liq_act.get("ok", false)) and st_m8.cash >= 0 and not st_m8.bankrupt,
		"M8 Stress: executing neutral emergency liquidation restores positive cash (%d) and prevents bankruptcy" % st_m8.cash)

	# 3. M7 闲置地费验证：land_only 超过 36 个月加收 2%/年土地闲置费
	var st_m7: GameState = TurnEngine.create_new_game(data, "speculator", "闲置地费验证", 26411)
	st_m7.year = 1995
	st_m7.month = 1
	st_m7.turn_index = 132
	st_m7.owned_sites = [{"landmark_id": 14, "name": "海淀北路储备地", "mode": "land_only", "role": "land", "bought_turn": 110}]
	var hold_fresh: int = EstateSim.monthly_holding_cost(st_m7, data)
	st_m7.owned_sites[0]["bought_turn"] = 80 # 52 months idle (>36)
	var hold_idle: int = EstateSim.monthly_holding_cost(st_m7, data)
	var val14: float = float(EstateSim.site_market_value(lm14, "land_only", 1995))
	var exp_idle_add: int = int(round(val14 * 0.02 / 12.0))
	_assert(hold_idle > hold_fresh and absi((hold_idle - hold_fresh) - exp_idle_add) <= 2,
		"M7 Idle Land Fee: land_only idle >36m adds 2%%/yr fee (fresh=%d idle=%d delta=%d exp=%d)" % [hold_fresh, hold_idle, hold_idle - hold_fresh, exp_idle_add])

	# 4. 浪潮期板块月漂移验证（<= 1.2%/月）：测试四大浪潮期含牛市叠加年（2006/2014/2020）
	var wave_cases: Array = [
		{"year": 2006, "month": 6, "cat": 17, "label": "2006牛市+互联网浪潮(cat17)"},
		{"year": 2014, "month": 6, "cat": 18, "label": "2014牛市+移动浪潮(cat18)"},
		{"year": 2014, "month": 6, "cat": 19, "label": "2014牛市+云计算浪潮(cat19)"},
		{"year": 2020, "month": 6, "cat": 20, "label": "2020牛市+AI浪潮(cat20)"},
	]
	for wc_v in wave_cases:
		var wc: Dictionary = wc_v as Dictionary
		var yr_w: int = int(wc["year"])
		var mo_w: int = int(wc["month"])
		var cid_w: int = int(wc["cat"])
		var mean_w: float = _mc_stock_monthly_return(data, yr_w, mo_w, cid_w, -1.0, 2500, 31000 + cid_w * 100 + yr_w)
		print("[WAVE_DRIFT] %-26s mean_monthly=%+.3f%% (cap <= +1.200%%)" % [String(wc["label"]), mean_w * 100.0])
		_assert(mean_w <= 0.012, "Wave drift %s monthly mean <= 1.2%% (got %.3f%%)" % [String(wc["label"]), mean_w * 100.0])

	# 5. M5 股票地板价月期望验证（<= 0.9%/月）：任意低价位（0.6x / 0.75x / 0.9x / 1.0x / 1.15x low）
	var low_mults: Array = [0.60, 0.75, 0.90, 1.00, 1.15]
	for lm_v in low_mults:
		var lmult: float = float(lm_v)
		var mean_f: float = _mc_stock_monthly_return(data, 2005, 6, 0, lmult, 3000, 42000 + int(round(lmult * 100.0)))
		print("[M5_FLOOR  ] price=%.2fx*low mean_monthly=%+.3f%% (cap <= +0.900%%)" % [lmult, mean_f * 100.0])
		_assert(mean_f <= 0.009, "M5 floor monthly expectation at %.2fx*low <= 0.9%% (got %.3f%%)" % [lmult, mean_f * 100.0])

	# 6. v3.7 防套利与跨洋经营红线（2.5x 改价刷出口、私有化股权套利、硅谷物业估值/收租一致性）
	var st_v37: GameState = TurnEngine.create_new_game(data, "heir", "v37防套利", 51001, 1, "2010")
	st_v37.cash = 120000000
	st_v37.reputation = 85
	st_v37.own_products.append({"id": 901, "name": "远洋旗舰", "category_id": 18, "kind": "hardware", "weighted_score": 86, "unit_cost": 1000, "base_price": 3000, "sell_price": 3000, "stock": 500, "last_month_sold": 120, "last_month_gross_profit": 240000, "total_sold": 600, "age_months": 5, "obsolete": false})
	var q_v0: int = int(((GlobalTradeSim.quote_all_lanes(st_v37, 901, "eu", 50)["lanes"] as Array)[0] as Dictionary)["est_gross"])
	st_v37.own_products[0]["sell_price"] = 7500
	var q_v1: int = int(((GlobalTradeSim.quote_all_lanes(st_v37, 901, "eu", 50)["lanes"] as Array)[0] as Dictionary)["est_gross"])
	_assert(q_v1 == q_v0, "v3.7 export_price_spike: 2.5x sell_price spike yields 0 extra overseas est_gross (%d == %d)" % [q_v1, q_v0])
	st_v37.offshore_structure = true
	st_v37.total_own_products_launched = 3
	st_v37.own_products.append({"id": 902, "name": "云平台", "category_id": 19, "kind": "software", "weighted_score": 86, "acquired_from_rival": false})
	CapitalShortSim.sign_strategic_vc(st_v37, data, "vc_redpine")
	CapitalShortSim.execute_na_ipo(st_v37, data)
	st_v37.cash = 600000000
	var nw_b_pr: int = st_v37.net_worth(data)
	var pr_r: Dictionary = CapitalShortSim.privatize_delist(st_v37, data)
	_assert(bool(pr_r.get("ok", false)) and st_v37.net_worth(data) <= nw_b_pr, "v3.7 privatize_arb: privatizing never jumps founder net_worth (after=%d <= before=%d)" % [st_v37.net_worth(data), nw_b_pr])
	st_v37.year = 2001
	st_v37.month = 4
	var lm100: Dictionary = data.landmarks_by_id.get(100, {})
	var buy_sv_nb: int = EstateSim.current_buy_price(lm100, 2001, 4)
	var val_sv_nb: int = EstateSim.site_market_value(lm100, "owned", 2001, 4)
	_assert(val_sv_nb == buy_sv_nb, "v3.7 SV site_market_value passes month (non-bubble buy=%d == val=%d)" % [buy_sv_nb, val_sv_nb])

	print("RESULTS: passed=%d failed=%d" % [_passed, _failed])
	print("[SUITE_COMPLETE]")
	quit(0 if _failed == 0 else 1)


func _mc_stock_monthly_return(data: DataLoader, year: int, month: int, cat_id: int, low_mult: float, trials: int, rng_seed: int) -> float:
	var st: GameState = TurnEngine.create_new_game(data, "speculator", "股市漂移测企", rng_seed)
	st.year = year
	st.month = month
	st.turn_index = (year - 1984) * 12 + (month - 1)
	var target_idx: int = -1
	for i in range(st.stocks.size()):
		var s: Dictionary = st.stocks[i] as Dictionary
		if int(s.get("category_id", -1)) == cat_id and not bool(s.get("is_player", false)):
			target_idx = i
			break
	if target_idx < 0:
		target_idx = 0
	var s0: Dictionary = st.stocks[target_idx] as Dictionary
	var lo_b: float = maxf(4.0, float(s0.get("low", 6.0)))
	var hi_b: float = maxf(lo_b * 5.0, float(s0.get("high", 260.0)) * (1.0 + float(st.turn_index) / 300.0))
	var start_p: float = sqrt(lo_b * hi_b) if low_mult < 0.0 else (lo_b * low_mult)
	# 确保该股票在测试年份已上市
	s0["list_year"] = mini(int(s0.get("list_year", 1990)), year)
	s0["list_month"] = 1
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed
	var sum_ret: float = 0.0
	for _t in range(trials):
		s0["price"] = start_p
		s0["prev_price"] = start_p
		s0["sector_boost"] = 0.0
		StockSim.settle_monthly_stocks(st, data, rng, [])
		var end_p: float = float(s0.get("price", start_p))
		sum_ret += (end_p - start_p) / maxf(0.01, start_p)
	return sum_ret / float(maxi(1, trials))


func _run_variant(data: DataLoader, protag_id: String, seed_v: int, variant: String) -> GameState:
	var st: GameState = TurnEngine.create_new_game(data, protag_id, "占优测试_" + variant, seed_v)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v + 123
	for m in range(520):
		if st.completed_43_years or st.bankrupt:
			break
		if not st.pending_era_event.is_empty():
			var n_idx: int = int(st.pending_era_event.get("neutral_idx", -1))
			var pick_i: int = n_idx if n_idx >= 0 else (0 if st.cash > 250000 else 1)
			var res_ev: Dictionary = ProgressionSim.apply_era_choice(st, pick_i, data)
			if not bool(res_ev.get("ok", false)):
				ProgressionSim.apply_era_choice(st, 0, data)
		if st.debt > 0 and st.cash > 45000:
			if variant != "land_hoard" or st.year >= 1997:
				TurnEngine.repay_debt(st, mini(st.debt, st.cash - 35000))
		if st.staff.size() < 4 and st.cash > 12000:
			var cands: Array = TalentSim.available_candidates(st, data)
			if not cands.is_empty():
				TalentSim.hire_talent(st, data, int(cands[0]["id"]), "lab" if st.staff.size() % 2 == 0 else "sales")
		for emp in st.staff:
			if int(emp["loyalty"]) < 62:
				TalentSim.raise_salary(st, int(emp["id"]), 0.15)
		var ag_target: int = 14 if variant == "agency_stuff" else (MarketSim.agency_attention_capacity(st) if variant == "agency_sref" else 2)
		if st.agencies.size() < ag_target:
			var avail: Array = MarketSim.available_catalog(st, data)
			var max_signs_this_turn: int = 3 if (variant == "agency_stuff" or variant == "agency_sref") else 1
			var signed_now: int = 0
			for p in avail:
				if signed_now >= max_signs_this_turn or st.agencies.size() >= ag_target:
					break
				if not bool(p["is_signed"]) and int(p["sign_fee"]) + int(p["cost_price"]) * 20 < st.cash * 0.50:
					var sr: Dictionary = MarketSim.sign_agency(st, data, int(p["pid"]), 20)
					if bool(sr.get("ok", false)):
						signed_now += 1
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
		if st.active_projects.is_empty() and st.own_products.size() < 12 and st.cash > 90000 and m % 28 == 2:
			var cats: Array = OperationsSim.available_categories(st, data)
			if not cats.is_empty():
				var pick_c: Dictionary = cats[cats.size() - 1] if m > 180 else cats[st.own_products.size() % cats.size()]
				var dims: Array = pick_c.get("dims", [])
				var foc: Array = [int(dims[0]["weight"]), int(dims[1]["weight"]), int(dims[2]["weight"])] if dims.size() == 3 else [4, 3, 3]
				OperationsSim.start_project(st, data, int(pick_c["id"]), "", foc)
		if st.owned_sites.size() < 2 and st.cash > 120000:
			EstateSim.lease_landmark(st, data, 0, "store")
		if st.cash > 650000 and st.owned_sites.size() < 3:
			EstateSim.buy_landmark(st, data, 2, "hq")

		# 变体特有策略
		if variant == "stock_wave" and StockSim.is_market_open(st):
			for sk_v in st.stocks:
				var sk: Dictionary = sk_v as Dictionary
				if bool(sk.get("is_player", false)) or not StockSim.is_stock_listed(st, sk):
					continue
				var sid: int = int(sk.get("id", -1))
				var scid: int = int(sk.get("category_id", -1))
				var in_wave: bool = StockSim.is_stock_in_wave(st.year, scid)
				var held: int = int(sk.get("held_shares", 0))
				var pr: float = maxf(1.0, float(sk.get("price", 10.0)))
				if in_wave and st.cash > 500000:
					var cap_v: int = StockSim.max_position_value_per_stock(st, sk)
					var cur_v: float = float(held) * pr
					var room_v: float = maxf(0.0, float(cap_v) - cur_v)
					var spend_v: float = minf(room_v * 0.95, float(st.cash - 350000) * 0.40)
					var buy_sh: int = int(floor(spend_v / (pr * 1.01)))
					if buy_sh >= 100:
						StockSim.buy_stock(st, sid, buy_sh)
				elif (not in_wave) and held > 0 and int(sk.get("bought_this_turn_idx", -99)) != st.turn_index:
					StockSim.sell_stock(st, sid, held)
		elif variant == "land_hoard" and st.year >= 1988 and st.year <= 1996:
			# 激进加杠杆囤地：借贷买储备空地，逼近流动性危机以验证 M8 紧急变卖自救
			var max_cr: int = StockSim.max_bank_credit(st, data)
			if st.cash < 1800000 and max_cr - st.debt > 300000:
				StockSim.take_bank_loan(st, data, mini(1200000, max_cr - st.debt))
			for lid_h in [14, 15, 16, 17]:
				var already_h: bool = false
				for os_h in st.owned_sites:
					if int((os_h as Dictionary).get("landmark_id", -1)) == lid_h:
						already_h = true
						break
				if not already_h:
					var lm_h: Dictionary = data.landmarks_by_id.get(lid_h, {})
					var bp_h: int = EstateSim.current_buy_price(lm_h, st.year)
					if st.cash > bp_h:
						EstateSim.buy_vacant_land(st, data, lid_h)
						break
		else:
			if m == 24 and st.cash > 150000 and not st.stocks.is_empty():
				StockSim.buy_stock(st, int(st.stocks[0]["id"]), 500)
			if m == 96 and not st.stocks.is_empty() and int(st.stocks[0]["held_shares"]) > 0:
				StockSim.sell_stock(st, int(st.stocks[0]["id"]), int(st.stocks[0]["held_shares"]))

		if not st.ipo_completed and bool(StockSim.ipo_requirements(st, data)["eligible"]):
			StockSim.execute_ipo(st, data)
		if not st.legal_shield_active and st.cash > 400000:
			RivalrySim.toggle_legal_shield(st)
		for lw in st.active_lawsuits.duplicate():
			RivalrySim.resolve_lawsuit(st, int(lw["id"]), "litigate", rng)
		TurnEngine.advance_month(st, data)
	return st
