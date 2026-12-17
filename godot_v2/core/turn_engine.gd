class_name TurnEngine
extends RefCounted


const SCENARIO_DEFS: Dictionary = {
	"1984": {"year": 1984, "title": "1984 中关村拓荒", "cash_mult": 1.0, "rep_add": 0, "starter_staff": 0, "sales_fac": 0},
	"2000": {"year": 2000, "title": "2000 互联网浪潮", "cash_mult": 16.0, "rep_add": 18, "starter_staff": 3, "sales_fac": 1},
	"2010": {"year": 2010, "title": "2010 移动互联网", "cash_mult": 55.0, "rep_add": 30, "starter_staff": 4, "sales_fac": 2},
}
const NW_LADDER_THRESHOLDS: Array[int] = [10000000, 100000000, 1000000000, 5000000000, 10000000000]
const NW_LADDER_LABELS: Array[String] = ["千万级新锐", "亿元级巨头", "十亿科技龙头", "五十亿产业帝国", "百亿科技帝国"]


static func create_new_game(
	data: DataLoader,
	protagonist_id: String = "speculator",
	company_name: String = "华德科技公司",
	seed_val: int = 19840101,
	starter_landmark_id: int = 1,
	scenario_id: String = "1984",
	hardcore_mode: bool = false,
	endless_mode: bool = false,
	challenge_mode: String = ""
) -> GameState:
	var st: GameState = GameState.new()
	var scen_key: String = scenario_id if SCENARIO_DEFS.has(scenario_id) else "1984"
	var scen: Dictionary = SCENARIO_DEFS[scen_key]
	st.scenario_id = scen_key
	st.start_year = int(scen["year"])
	st.year = st.start_year
	st.month = 1
	st.turn_index = (st.year - 1984) * 12
	st.hardcore_mode = hardcore_mode
	st.endless_mode = endless_mode
	st.challenge_mode = challenge_mode if challenge_mode in ["", "pure_rd", "no_loan"] else ""
	st.rng_seed = seed_val
	st.company_name = company_name.strip_edges() if not company_name.strip_edges().is_empty() else "华德科技公司"
	var p: Dictionary = data.protagonists_by_id.get(protagonist_id, data.protagonists[0] if not data.protagonists.is_empty() else {})
	st.protagonist_id = String(p.get("id", protagonist_id))
	st.protagonist_title = String(p.get("title", "中关村创业者"))
	var base_cash: int = int(round(float(int(p.get("cash", 100000))) * float(scen["cash_mult"])))
	if hardcore_mode:
		base_cash = maxi(15000, int(round(float(base_cash) * 0.80)))
	st.cash = base_cash
	st.debt = int(round(float(int(p.get("debt", 0))) * (1.0 if scen_key == "1984" else float(scen["cash_mult"]) * 0.55)))
	st.debt_monthly_rate = float(p.get("debt_monthly_rate", 0.0)) * (StockSim.HARDCORE_LOAN_MULT if hardcore_mode else 1.0)
	st.reputation = mini(65, int(p.get("reputation", 14)) + int(scen["rep_add"]))
	st.rd_bonus = minf(GameState.RD_BONUS_CAP, float(p.get("rd_bonus", 0.0)))
	st.sales_bonus = minf(GameState.SALES_BONUS_CAP, float(p.get("sales_bonus", 0.0)))
	st.office_facilities["sales"] = int(scen["sales_fac"])
	st.peak_net_worth = st.cash - st.debt
	st.debt_cycle_peak = st.debt
	st.highest_grade_rank = 2
	if st.get("nw_ladder_rank") != null:
		st.set("nw_ladder_rank", 0)

	# 创建公司时选择首处总部；缺省仍是海淀创业小楼，完整保留旧路线。
	# 创业扶持首址免收押金，月租仍在月末结算；空地、未开放或不允许总部的地标回退默认楼。
	var starter_lm: Dictionary = data.landmarks_by_id.get(starter_landmark_id, {})
	if starter_lm.is_empty() or EstateSim.is_vacant_plot(starter_lm) or not EstateSim.is_landmark_open(starter_lm, st.year) or not EstateSim.allowed_roles_for_landmark(starter_lm).has("hq"):
		starter_lm = data.landmarks_by_id.get(1, data.landmarks[0] if not data.landmarks.is_empty() else {})
	if not starter_lm.is_empty():
		var starter_lid: int = int(starter_lm.get("id", 1))
		st.leased_rep_awarded[str(starter_lid)] = true
		st.owned_sites.append({
			"landmark_id": starter_lid,
			"name": String(starter_lm.get("name", "中关村起步楼")),
			"zone_type": String(starter_lm.get("zone_type", "mixed")),
			"col": int(starter_lm.get("col", 14)),
			"row": int(starter_lm.get("row", 8)),
			"mode": "rent",
			"role": "hq",
			"level": 1,
			"monthly_rent": EstateSim.current_rent(starter_lm, st.year),
			"deposit": 0,
			"leased_turn": 0,
			"staff_capacity": int(starter_lm.get("staff_capacity", 16)),
			"store_capacity": 85 if starter_lid == 1 else maxi(65, int(starter_lm.get("store_capacity", 0))),
			"rd_speed_bonus": 0.10 if String(starter_lm.get("zone_type", "")) == "rd_office" else 0.05,
		})

	var styles: Array = ["扩张型", "研发型", "价格战型", "稳健型"]
	for i in range(data.companies.size()):
		var c: Dictionary = data.companies[i]
		var fy: int = int(c.get("found_year", 1984))
		var base_rc: int = int(c.get("initial_cash", 200000))
		# 中后期剧本（2000/2010）下，老牌友商按开局年份经济体量 + 资历溢价起步，避免 1984 巨头反比 2010 新创矮 85 倍
		var eff_yr: int = maxi(st.start_year, fy)
		var scaled_rc: int = base_rc
		if eff_yr > 1984:
			var seniority_m: float = 1.6 + (minf(0.85, float(st.start_year - fy) * 0.04) if fy < st.start_year else 0.0)
			scaled_rc = int(round(float(base_rc) * EstateSim.era_economy_mult(eff_yr) * seniority_m / 10000.0)) * 10000
		st.rivals.append({
			"id": int(c.get("id", 0)),
			"name": String(c.get("name", "")),
			"cash": scaled_rc,
			"reputation": int(c.get("reputation", 25)),
			"tech_focus": int(c.get("tech_focus", 0)),
			"found_year": fy,
			"style": String(styles[i % styles.size()]),
			"relation": 0,
		})

	MarketSim.init_category_markets(st, data)
	StockSim.init_stocks(st, data)
	RivalAiSim.init_rivals(st, data)
	var init_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	init_rng.seed = seed_val + 909
	NpcEventSim.refresh_generic_candidates(st, init_rng)
	# 中后期剧本（2000/2010）开局自动配备初创班底并同步历史时代解锁
	var init_staff_n: int = int(scen.get("starter_staff", 0))
	for si in range(mini(init_staff_n, st.generic_candidates.size())):
		var cand: Dictionary = (st.generic_candidates[si] as Dictionary).duplicate(true)
		var role_s: String = String(cand.get("role", "software"))
		cand["room"] = "sales" if role_s == "sales" else ("mgmt" if role_s == "management" else "lab")
		cand["loyalty"] = maxi(78, int(cand.get("loyalty", 78)))
		st.staff.append(cand)
	if init_staff_n > 0:
		NpcEventSim.refresh_generic_candidates(st, init_rng)
		var dummy_ev: Array = []
		ProgressionSim.sync_feature_unlocks(st, dummy_ev)
	EstateSim.refresh_office_tier(st)
	FactorySim.spawn_monthly_oem_contracts(st, data, init_rng)
	st.reset_month_ledger()
	var mode_tag: String = (" · 硬核挑战" if hardcore_mode else "") + (" · 无尽模式" if endless_mode else "")
	st.add_chronicle("创业启航", "以【%s】身世创立%s，正式踏入 %d %s%s！" % [st.protagonist_title, st.company_name, st.year, String(scen["title"]), mode_tag])
	PlatformBridge.update_game_rich_presence(st, data)
	return st


static func repay_debt(state: GameState, amount: int) -> Dictionary:
	if state.debt <= 0:
		return {"ok": false, "msg": "当前无任何未还债务。"}
	var pay: int = mini(state.debt, mini(amount, state.cash))
	if pay <= 0:
		return {"ok": false, "msg": "现金不足，暂无法还款。"}
	var was_debt: int = state.debt
	var peak_debt: int = maxi(was_debt, state.debt_cycle_peak)
	state.cash -= pay
	state.debt -= pay
	state.record_ledger("financing_out", pay)
	var rep_note: String = ""
	if state.debt == 0:
		state.debt_monthly_rate = 0.0
		state.debt_cycle_peak = 0
		# 防借贷-秒还无限刷声望：每年最多触发 1 次清债声望奖，且本轮负债峰值须 >= ¥10,000（避免分期尾款不足1万漏奖）
		if state.last_debt_rep_year != state.year and peak_debt >= 10000:
			state.last_debt_rep_year = state.year
			state.add_reputation(5)
			rep_note = "（信用清零，行业声望 %s！）" % GameState.fmt_rep_delta(state.rep_last_delta)
	return {"ok": true, "msg": "成功偿还债务 ¥%d，剩余负债 ¥%d。%s" % [pay, state.debt, rep_note]}


static func cash_runway_info(state: GameState, data: DataLoader = null) -> Dictionary:
	var fixed_m: int = estimate_monthly_fixed_cost(state, data)
	var months: int = 99 if fixed_m <= 0 else (0 if state.cash <= 0 else int(floor(float(state.cash) / float(fixed_m))))
	var status: String = "danger" if (state.cash < 0 or months < 2) else ("warn" if months < 4 else "safe")
	var label: String = "现金告急" if state.cash < 0 else ("可撑%d月" % months if months < 36 else "资金充裕")
	return {"fixed_cost": fixed_m, "months": months, "status": status, "label": label}


static func estimate_monthly_fixed_cost(state: GameState, data: DataLoader = null) -> int:
	var raw_payroll: int = TalentSim.total_monthly_payroll(state)
	var raw_rent: int = EstateSim.total_monthly_rent(state)
	var raw_ad_spend: int = MarketSim.total_monthly_ad_spend(state)
	var mgmt_b: Dictionary = TalentSim.mgmt_bonus_summary(state)
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var ops_disc: float = clampf(float(mgmt_b.get("cost_discount", 0.0)) + float(fac_b.get("fixed_cost_discount", 0.0)) + float(ProgressionSim.era_and_strategy_bonuses(state).get("ops_cost_discount", 0.0)), 0.0, 0.32)
	var payroll_disc: float = minf(0.10, ops_disc * 0.40)
	var payroll: int = int(round(float(raw_payroll) * (1.0 - payroll_disc)))
	var rent: int = int(round(float(raw_rent) * (1.0 - ops_disc)))
	var ad_spend: int = int(round(float(raw_ad_spend) * (1.0 - ops_disc)))
	if state.hardcore_mode:
		rent = int(round(float(rent) * 1.12))
		ad_spend = int(round(float(ad_spend) * 1.12))
	var interest: int = int(round(float(state.debt) * state.debt_monthly_rate)) if state.debt > 0 else 0
	var overdraft_fee: int = int(round(float(-state.cash) * 0.025)) if state.cash < 0 else 0
	interest += overdraft_fee
	var holding_cost: int = EstateSim.monthly_holding_cost(state, EstateSim.resolve_data(data))
	var shield_cost: int = int(round(float(RivalrySim.current_shield_fee(state)) * (1.0 - ops_disc))) if state.legal_shield_active else 0
	return payroll + rent + ad_spend + interest + holding_cost + shield_cost


static func advance_month(state: GameState, data: DataLoader) -> Array:
	if state.bankrupt or state.completed_43_years:
		return []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 7919 + 17

	var cash_before: int = state.cash
	var events: Array = []

	# 1. 市场销售与订单生成（含时代/情报临时景气加成）
	var mkt: Dictionary = MarketSim.settle_monthly_market(state, data, rng, events)
	if state.temp_sales_months > 0:
		state.temp_sales_months -= 1
		if state.temp_sales_months <= 0:
			state.temp_sales_boost = 0.0
	# 负向销量惩罚独立到期（与正向增益互不干扰）
	if state.temp_sales_penalty_months > 0:
		state.temp_sales_penalty_months -= 1
		if state.temp_sales_penalty_months <= 0:
			state.temp_sales_penalty = 0.0

	# 2. 研发项目推进、在建大楼施工推进、新品上市、对外专利版税与自有大厦物业/NPC租客收租结算
	OperationsSim.settle_monthly_research(state, data, rng, events)
	EstateSim.settle_monthly_construction(state, data, events)
	var patent_rev: int = OperationsSim.settle_monthly_patent_royalties(state, events)
	var prop_res: Dictionary = EstateSim.settle_monthly_tenants(state, data, events)
	var property_rev: int = int(prop_res.get("total_rev", 0))
	if property_rev > 0:
		state.cash += property_rev
		state.total_revenue += property_rev
		state.record_ledger("other_operating_rev", property_rev)
		var npc_rev_m: int = int(prop_res.get("npc_rev", 0))
		var t_cnt_m: int = int(prop_res.get("tenant_count", 0))
		var npc_note_m: String = "（含 %d 家入驻 NPC 友商月租 +%s）" % [t_cnt_m, ThemeFactory.fmt_compact_money(npc_rev_m)] if t_cnt_m > 0 else ""
		events.append({
			"type": "property_rent_income",
			"room": "finance",
			"title": "自有物业余层收租",
			"amount": property_rev,
			"text": "旗下自有产权大厦富余楼层对外招租，本月净收物业租金 %s%s！" % [ThemeFactory.fmt_compact_money(property_rev), npc_note_m],
		})

	# 3. 固定运营支出（工资 + 写字楼月租 + 产品广告费 + 债务利息 + 法务防火墙；管理部与设施折减租金/广宣与部分薪酬杂费）
	var raw_payroll: int = TalentSim.total_monthly_payroll(state)
	var raw_rent: int = EstateSim.total_monthly_rent(state)
	var raw_ad_spend: int = MarketSim.total_monthly_ad_spend(state)
	var mgmt_b: Dictionary = TalentSim.mgmt_bonus_summary(state)
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var ops_disc: float = clampf(float(mgmt_b.get("cost_discount", 0.0)) + float(fac_b.get("fixed_cost_discount", 0.0)) + float(ProgressionSim.era_and_strategy_bonuses(state).get("ops_cost_discount", 0.0)), 0.0, 0.32)
	var payroll_disc: float = minf(0.10, ops_disc * 0.40)
	var payroll: int = int(round(float(raw_payroll) * (1.0 - payroll_disc)))
	var rent: int = int(round(float(raw_rent) * (1.0 - ops_disc)))
	var ad_spend: int = int(round(float(raw_ad_spend) * (1.0 - ops_disc)))
	var cost_saved: int = (raw_payroll - payroll) + (raw_rent - rent) + (raw_ad_spend - ad_spend)
	if state.hardcore_mode:
		# 硬核挑战持续经营压力：物业房租与渠道广宣成本上浮 12%，使硬核难度贯穿全周期而非仅限开局现金折扣
		rent = int(round(float(rent) * 1.12))
		ad_spend = int(round(float(ad_spend) * 1.12))
	var interest: int = int(round(float(state.debt) * state.debt_monthly_rate)) if state.debt > 0 else 0
	var overdraft_fee: int = int(round(float(-state.cash) * 0.025)) if state.cash < 0 else 0
	interest += overdraft_fee
	var holding_cost: int = EstateSim.monthly_holding_cost(state, data)
	var fixed_cost: int = payroll + rent + ad_spend + interest + holding_cost
	state.cash -= fixed_cost

	var raw_shield_t: int = RivalrySim.current_shield_fee(state) if state.legal_shield_active else 0
	var shield_cost: int = RivalrySim.settle_monthly_rivalry(state, rng, events, ops_disc)
	cost_saved += maxi(0, raw_shield_t - shield_cost)
	fixed_cost += shield_cost

	state.last_turn_breakdown = {
		"revenue": int(mkt.get("revenue", 0)),
		"dist_rev": int(mkt.get("dist_rev", 0)),
		"dist_units": int(mkt.get("dist_units", 0)),
		"patent_rev": patent_rev,
		"property_rev": property_rev,
		"units": int(mkt.get("units", 0)),
		"payroll": payroll,
		"rent": rent,
		"ad_spend": ad_spend,
		"interest": interest,
		"holding_cost": holding_cost,
		"shield_cost": shield_cost,
		"fixed_cost": fixed_cost,
		"cost_saved": cost_saved,
		"ops_disc_pct": int(round(ops_disc * 100.0)),
		"sales_mult": float(mkt.get("sales_mult", 1.0)),
		"district_mult": float(mkt.get("district_mult", 1.0)),
		"biz_bonus": float(mkt.get("biz_bonus", 0.0)),
		"fac_sales_bonus": float(mkt.get("fac_sales_bonus", 0.0)),
		"overflow_pct": int(mkt.get("overflow_pct", 0)),
	}
	# 股价必须读取本结算月经营结果；此时销售账与固定支出均已齐备，不再滞后一个月。
	state.last_turn_breakdown["gross_profit"] = int(state.month_ledger.get("sales_revenue", 0)) - int(state.month_ledger.get("sales_cogs", 0))
	state.last_turn_breakdown["other_operating_rev"] = int(state.month_ledger.get("other_operating_rev", 0))
	state.last_turn_breakdown["operating_expense"] = int(state.month_ledger.get("operating_expense", 0))
	StockSim.settle_monthly_stocks(state, data, rng, events)

	var save_note: String = "（管理部/设施降本省 ¥%d）" % cost_saved if cost_saved > 0 else ""
	events.append({
		"type": "fixed_expense",
		"room": "finance",
		"title": "月度固定支出",
		"amount": -fixed_cost,
		"cost_saved": cost_saved,
		"text": "工资 ¥%d + 房租 ¥%d + 广宣 ¥%d + 利息/法务 ¥%d + 地产持有 ¥%d = -¥%d%s" % [payroll, rent, ad_spend, interest + shield_cost, holding_cost, fixed_cost, save_note],
	})

	# 5. 全国 20 品类市场容量演进、工厂/外协产能复位与新月 OEM 代工池刷新、员工与 AI 演进
	state.factory_used_this_month = 0
	state.outsource_used_this_month = 0
	state.outsource_used_by_foundry.clear()
	FactorySim.spawn_monthly_oem_contracts(state, data, rng)
	MarketSim.step_category_markets(state, data, rng, events)
	MarketSim.settle_company_ad_monthly(state, events)
	TalentSim.run_auto_stabilize_if_enabled(state, events)
	TalentSim.settle_monthly_loyalty(state, rng, events)
	TalentSim.tick_monthly_poach_talks(state)
	RivalAiSim.step_monthly_rivals(state, data, rng, events)
	var ind_scr: Script = load("res://core/industry_sim.gd") if ResourceLoader.exists("res://core/industry_sim.gd") else null
	if ind_scr != null:
		ind_scr.call("step_monthly", state, data, rng, events)
	# 年度科技峰会评奖在 12 月结算末尾触发（确保 12 月上市新品也能参与当年度评奖）
	ProgressionSim.evaluate_annual_awards(state, data, events)

	# 先做本结算月资金链濒危救命与破产判定，杜绝 2026-12 资不抵债却靠 completed_43_years 蒙混通关，也根除有可变现资产直接破产
	var bk_ops_m: float = EstateSim.era_ops_mult(state.year)
	var bk_cash_base: float = 45000.0 if state.hardcore_mode else 80000.0
	var bk_liq_base: float = 25000.0 if state.hardcore_mode else 45000.0
	var bk_cash_bar: int = -int(round(bk_cash_base * bk_ops_m / 5000.0)) * 5000
	var bk_liq_bar: int = -int(round(bk_liq_base * bk_ops_m / 5000.0)) * 5000
	var ab_bk: Dictionary = state.asset_breakdown(data)
	var stock_val: int = int(ab_bk.get("stock_value", state.stock_portfolio_value()))
	var estate_val: int = int(ab_bk.get("estate_value", 0))
	var estate_salvage: int = int(round(float(estate_val) * 0.70))
	var liq_cover: int = state.cash + stock_val + estate_salvage
	var fixed_c_bk: int = maxi(10000, estimate_monthly_fixed_cost(state, data))
	var liq_crisis_raw: Variant = state.get("liquidity_crisis")
	var liq_crisis: Dictionary = liq_crisis_raw as Dictionary if (liq_crisis_raw is Dictionary) else {}
	var lc_stage: int = int(liq_crisis.get("stage", 0))

	if state.cash >= bk_cash_bar:
		if not liq_crisis.is_empty() and state.get("liquidity_crisis") != null:
			state.set("liquidity_crisis", {})
	elif lc_stage == 2:
		# 上月选择「硬扛」且本月仍低于警戒线：65 折强制变卖、声望 -8、清空危机后重算破产线
		var forced_res: Dictionary = EstateSim.execute_emergency_liquidation(state, data, fixed_c_bk * 2, 0.65)
		state.add_reputation(-8)
		if state.get("liquidity_crisis") != null:
			state.set("liquidity_crisis", {})
		if int(forced_res.get("proceeds", 0)) > 0:
			events.append({
				"type": "liquidity_forced_sale",
				"room": "finance",
				"title": "资金链违约 · 系统强制清算资产",
				"text": "硬扛一月后现金仍未回正，债权方已按 65 折强制变卖名下资产回笼 %s（当前现金 %s · 声望 %s）。" % [
					ThemeFactory.fmt_compact_money(int(forced_res.get("proceeds", 0))),
					ThemeFactory.fmt_compact_money(state.cash),
					GameState.fmt_rep_delta(state.rep_last_delta),
				],
			})
		ab_bk = state.asset_breakdown(data)
		stock_val = int(ab_bk.get("stock_value", state.stock_portfolio_value()))
		estate_val = int(ab_bk.get("estate_value", 0))
		estate_salvage = int(round(float(estate_val) * 0.70))
		liq_cover = state.cash + stock_val + estate_salvage
		if state.cash < bk_cash_bar and liq_cover < bk_liq_bar:
			state.bankrupt = true
			events.append({
				"type": "bankrupt",
				"room": "boss",
				"title": "资金链断裂",
				"text": "强制变卖资产后公司流动资金仍严重资不抵债（现金跌破 −%s 且股票与不动产七折变现无法覆盖缺口），中关村创业遗憾告终。" % ThemeFactory.fmt_compact_money(-bk_cash_bar),
			})
	else:
		var has_salvage: bool = (stock_val + estate_salvage) > 0
		var deficit_bk: int = maxi(0, -state.cash)
		var target_cash_bk: int = fixed_c_bk * 3
		var liq_plan: Dictionary = EstateSim.emergency_liquidation_plan(state, data, target_cash_bk, 0.80) if has_salvage else {}
		var plan_proceeds: int = int(liq_plan.get("proceeds", 0))
		var bridge_cap_bk: int = EstateSim.available_bridge_loan_cap(state, data, deficit_bk, fixed_c_bk)
		var is_final_non_endless: bool = (state.year == 2026 and state.month == 12 and not state.endless_mode)
		var can_cover_crisis: bool = plan_proceeds > 0 or bridge_cap_bk > 0
		var can_trigger_rescue: bool = (not is_final_non_endless) and has_salvage and can_cover_crisis and liq_crisis.is_empty() and state.pending_era_event.is_empty()
		if liq_cover < bk_liq_bar and plan_proceeds <= 0 and bridge_cap_bk <= 0:
			can_trigger_rescue = false
		if can_trigger_rescue:
			var crisis_rec: Dictionary = {
				"stage": 1,
				"deficit": deficit_bk,
				"target_cash": target_cash_bk,
				"fixed_c": fixed_c_bk,
				"turn": state.turn_index,
			}
			if state.get("liquidity_crisis") != null:
				state.set("liquidity_crisis", crisis_rec)
			var list_parts: Array[String] = []
			var p_stocks: Array = liq_plan.get("stocks", []) as Array
			var p_sites: Array = liq_plan.get("sites", []) as Array
			if not p_stocks.is_empty():
				var st_names: Array[String] = []
				for st_i in range(mini(3, p_stocks.size())):
					st_names.append(String((p_stocks[st_i] as Dictionary).get("name", "股票")))
				list_parts.append("清仓 %s 等 %d 只股票" % ["、".join(st_names), p_stocks.size()] if p_stocks.size() > 3 else "清仓股票【%s】" % "、".join(st_names))
			if not p_sites.is_empty():
				var site_names: Array[String] = []
				for si_i in range(mini(3, p_sites.size())):
					site_names.append(String((p_sites[si_i] as Dictionary).get("name", "物业")))
				list_parts.append("8折变卖【%s】等 %d 处物业" % ["、".join(site_names), p_sites.size()] if p_sites.size() > 3 else "8折变卖物业【%s】" % "、".join(site_names))
			var plan_desc_line: String = "、".join(list_parts) if not list_parts.is_empty() else "名下暂无可售非总部物业（可申请抵押过桥贷）"
			var after_cash_est: int = int(liq_plan.get("after_cash", state.cash))
			var bridge_label: String = ("资产抵押过桥贷（额度 %s · 月息 1.6%% · 冻结银行新贷 12 月 · 声望 −4）" % ThemeFactory.fmt_compact_money(bridge_cap_bk)) if bridge_cap_bk > 0 else "资产抵押过桥贷（当前无可抵押不动产或受零借贷限制）"
			state.pending_era_event = {
				"id": "liquidity_crisis_%d" % state.turn_index,
				"year": state.year,
				"title": "资金链告急 · 流动性生死抉择",
				"desc": "公司现金（%s）已击穿警戒线 −%s！若不立即处置，高额透支息将触发破产清算。\n紧急变卖清单：%s，预计回笼 %s（处置后现金 %s）；或可申请不动产抵押过桥贷 %s（月息 1.6%% · 12 月期）。" % [
					ThemeFactory.fmt_compact_money(state.cash),
					ThemeFactory.fmt_compact_money(-bk_cash_bar),
					plan_desc_line,
					ThemeFactory.fmt_compact_money(plan_proceeds),
					ThemeFactory.fmt_compact_money(after_cash_est),
					ThemeFactory.fmt_compact_money(bridge_cap_bk),
				],
				"chain_tag": "财务危急",
				"theme": "danger",
				"neutral_idx": 0,
				"choices": [
					{
						"label": "紧急变卖资产止血（回笼 %s · 变卖后现金 %s · 声望 −2）" % [ThemeFactory.fmt_compact_money(plan_proceeds), ThemeFactory.fmt_compact_money(after_cash_est)],
						"action": "liquidity_sell",
						"target_cash": target_cash_bk,
						"sale_factor": 0.80,
						"rep": -2,
						"cash": 0,
					},
					{
						"label": bridge_label,
						"action": "liquidity_bridge",
						"deficit": deficit_bk,
						"fixed_c": fixed_c_bk,
						"target_cash": target_cash_bk,
						"rep": 0,
						"cash": 0,
					},
					{
						"label": "硬扛一个月（下月若仍低于警戒线，系统按 65 折强制变卖 · 声望 −8）",
						"action": "liquidity_hold",
						"deficit": deficit_bk,
						"fixed_c": fixed_c_bk,
						"target_cash": target_cash_bk,
						"rep": 0,
						"cash": 0,
					},
				],
			}
		elif liq_cover < bk_liq_bar:
			state.bankrupt = true
			events.append({
				"type": "bankrupt",
				"room": "boss",
				"title": "资金链断裂",
				"text": "公司流动资金严重资不抵债（现金跌破 −%s 且股票与不动产七折变现仍无法覆盖缺口），中关村创业遗憾告终。" % ThemeFactory.fmt_compact_money(-bk_cash_bar),
			})
		elif estate_salvage > 0 or stock_val > 0:
			state.add_inbox_message("biz", "流动性告急", "现金击穿警戒线 · 速变卖资产止血", "现金已跌破 −%s，当前仅靠名下股票与不动产估值（%s）暂免破产清算，请立即变卖闲置物业或抛售股票回笼现金！" % [ThemeFactory.fmt_compact_money(-bk_cash_bar), ThemeFactory.fmt_compact_money(stock_val + estate_salvage)], "danger", "finance", 0, "前往筹资 →")

	# 6. 推进日期 & 先检时代大事件再检 NPC 敲门汇报（杜绝同回合两类强制弹窗叠加）
	var settled_turn: int = state.turn_index
	if not state.bankrupt:
		state.turn_index += 1
		state.month += 1
		if state.month > 12:
			state.month = 1
			state.year += 1

	if not state.bankrupt and state.year > 2026 and not state.endless_mode:
		# 终局回合：此刻年份已推进到 2027，先跑一次时代目标结算再回拨年份。
		# 否则 step-5 整段被跳过，quest_sim 的「防漏领」自动补发（要求 state.year > end_year）
		# 在标准 43 年流程里永远触发不了，era_2013_ai 等最后一个时代的主线奖励拿不到补发。
		QuestSim.step_monthly_quests(state, data, events)
		state.year = 2026
		state.month = 12
		# turn_index 必须与日期一起回拨：它是「距 1984-01 的月数」口径的全局计数器，
		# 品类/功能解锁门禁、商品上市与退市月、股息年度、租约持有月数全部按它判定。
		# 只回拨年月而留下 turn_index = 516 会让无尽模式此后永久错开一个月：
		# 门禁提前一月生效、retire_month=516 的常青商品退市播报被跳过、12 月股息对同一显示月重复派发。
		state.turn_index = (state.year - 1984) * 12 + (state.month - 1)
		state.completed_43_years = true
		var full_history: bool = state.start_year <= 1984
		events.append({
			"type": "era_complete",
			"room": "boss",
			"title": "四十三载中关村传奇圆满收官！" if full_history else "%d—2026 时代剧本圆满收官！" % state.start_year,
			"text": "1984—2026 完整四十三载中国科技史已走完，请查收名人堂终局评价（亦可开启 2027+ 无尽经营模式）！" if full_history else "从 %d 到 2026 的时代经营征程已完成，请查收名人堂终局评价（亦可开启 2027+ 无尽经营模式）！" % state.start_year,
		})
	elif not state.bankrupt:
		if state.year == 2027 and state.month == 1 and not state.hof_43y_recorded:
			state.hof_43y_recorded = true
			events.append({
				"type": "endless_milestone",
				"room": "boss",
				"title": "迈入 2027+ 无尽未来科技纪元！",
				"text": "贵公司已跨越 2026 历史节点进入无尽经营模式，现代常青科技货架与市场竞争将持续运转！",
			})
		MarketSim.sync_product_lifecycle_flags(state, data)
		ProgressionSim.check_era_events(state, data, events)
		ProgressionSim.sync_feature_unlocks(state, events)
		QuestSim.step_monthly_quests(state, data, events)
		NpcEventSim.step_monthly_growth_and_events(state, rng, events)

		# 时代渐进播报：新地标竣工、商圈红利迁移专题、新友商创立、传奇人物登场、新研发赛道与新股 IPO 挂牌
		if state.month == 1:
			if state.year > 1984 and (state.year - 1984) % 5 == 0:
				EstateSim.reindex_leased_rents(state, data, events)
			if state.year == 1996:
				events.append({
					"type": "district_hotspot",
					"room": "mgmt",
					"title": "学院路科研园步入软硬件自主研发潮",
					"text": "1996 年起，中关村重心由单一电子卖场向自主研发跃迁！【学院路科研园】进入 1996–2012 黄金红利期，单座自研品质加成跃升至 +5！",
				})
			elif state.year == 2001:
				events.append({
					"type": "district_hotspot",
					"room": "mgmt",
					"title": "中央商办大道迎来互联网与资本热潮",
					"text": "2001 年起，【中央商办大道】步入 2001–2016 黄金红利期，入驻企业享政企大单溢价 +6%、银行授信额度 +15%！",
				})
			elif state.year == 2013:
				events.append({
					"type": "district_hotspot",
					"room": "mgmt",
					"title": "西区制造基地步入智能硬件与算力制造期",
					"text": "2013 年起，【西区制造基地】步入 2013–2026 黄金红利期，自有硬件工厂月产能额外提升 +18%！",
				})
			for lm in data.landmarks:
				if int(lm.get("open_year", 1984)) == state.year:
					events.append({
						"type": "landmark_opened",
						"room": "mgmt",
						"landmark_id": int(lm.get("id", -1)),
						"title": "中关村新地标竣工",
						"text": "【%s】（%s · %d层）今日正式落成招商，可前往大地图查看！" % [String(lm.get("name", "")), String(lm.get("zone_label", "写字楼")), int(lm.get("floors", 12))],
					})
			var new_rvs: Array = []
			for rv in state.rivals:
				if int(rv.get("found_year", 1984)) == state.year:
					new_rvs.append(String(rv.get("name", "")))
			if not new_rvs.is_empty():
				events.append({
					"type": "rival_founded",
					"room": "mgmt",
					"title": "新锐企业挂牌中关村",
					"text": "%d 年新年，%s 等 %d 家科技企业在中关村正式挂牌成立，竞争格局进一步扩大！" % [state.year, "、".join(new_rvs.slice(0, 3)), new_rvs.size()],
				})
			var leg_arrived: int = 0
			for t in data.talents:
				if int(t.get("appear_year", 1984)) == state.year and bool(t.get("legendary", false)) and leg_arrived < 2:
					var emp_nm: String = String(t.get("employer_name", "")).strip_edges()
					var leg_txt: String = "传奇人物【%s】正式出任【%s】%s，已录入中关村友商名将录！" % [String(t.get("name", "")), emp_nm, String(t.get("employer_title", "核心高管"))] if not emp_nm.is_empty() else "传奇人物【%s】现身中关村自由人才市场，可前往【求职市场】直接延揽！" % String(t.get("name", ""))
					events.append({
						"type": "talent_arrived",
						"room": "mgmt",
						"title": "中关村名将履新" if not emp_nm.is_empty() else "中关村名将登场",
						"text": leg_txt,
					})
					leg_arrived += 1

		for cat in data.categories:
			if int(cat.get("unlock_month", 0)) == state.turn_index and state.turn_index > 0:
				events.append({
					"type": "category_unlocked",
					"room": "lab",
					"title": "新研发赛道解锁",
					"text": "技术代际突破！【%s】现已开放自主研发立项！" % String(cat.get("name", "")),
				})

		if StockSim.is_market_open(state) and state.year >= 1992:
			var new_ipos: Array = []
			for s in state.stocks:
				if not bool(s.get("is_player", false)) and int(s.get("list_year", 1990)) == state.year and int(s.get("list_month", 12)) == state.month:
					new_ipos.append(String(s.get("name", "")))
			if not new_ipos.is_empty():
				events.append({
					"type": "stock_ipo",
					"room": "boss",
					"title": "科创板新股挂牌",
					"text": "%s 等 %d 只科技新股今日鸣锣上市，可在【科创股市】申购交易！" % ["、".join(new_ipos.slice(0, 3)), new_ipos.size()],
				})

	if not state.completed_43_years and not state.bankrupt:
		var unlocked_items: Array = []
		var retired_names: Array = []
		for p in data.catalog_products:
			var p_retire_m: int = int(p.get("retire_month", -1))
			if int(p.get("release_month", -1)) == state.turn_index:
				unlocked_items.append(p)
			elif p_retire_m == state.turn_index and MarketSim.is_catalog_retired(state, p_retire_m):
				# 无尽模式下的常青现代货架（retire_month >= 516）到月仍在售：不播「停产退市」，与结算/签约/选品同口径
				retired_names.append(String(p.get("name", "")))
		if unlocked_items.size() == 1:
			var p0: Dictionary = unlocked_items[0]
			events.append({
				"type": "catalog_unlock",
				"room": "sales",
				"title": "时代新品上架",
				"text": "新产品【%s】（进货价 ¥%d）已登陆中关村代理大厅！" % [String(p0.get("name", "")), int(p0.get("cost_price", 0))],
			})
		elif unlocked_items.size() > 1:
			var u_names: Array = []
			for ui in range(mini(3, unlocked_items.size())):
				u_names.append("【%s】" % String(unlocked_items[ui].get("name", "")))
			events.append({
				"type": "catalog_unlock",
				"room": "sales",
				"title": "时代新品批量上架",
				"text": "本月 %s 等 %d 款时代新品已登陆中关村代理大厅！" % ["、".join(u_names), unlocked_items.size()],
			})
		if retired_names.size() == 1:
			events.append({
				"type": "catalog_retired",
				"room": "sales",
				"title": "老品停产退市",
				"text": "【%s】因技术更新换代已从代理大厅正式停产下架。" % String(retired_names[0]),
			})
		elif retired_names.size() > 1:
			var r_names: Array = []
			for ri in range(mini(3, retired_names.size())):
				r_names.append("【%s】" % String(retired_names[ri]))
			events.append({
				"type": "catalog_retired",
				"room": "sales",
				"title": "多款老品停产退市",
				"text": "本月 %s 等 %d 款老品因技术更新换代已从代理大厅停产下架。" % ["、".join(r_names), retired_names.size()],
			})

	EstateSim.refresh_office_tier(state)
	if not state.bankrupt:
		_check_a4_hooks(state, data, events)
		ProgressionSim.check_milestones(state, data, events)
		ProgressionSim.check_protagonist_goal(state, data, events)
		ProgressionSim.check_grade_promotion(state, data, events)
		if state.completed_43_years:
			var history_txt: String = "完整跨越 1984—2026 四十三载中国科技创业史" if state.start_year <= 1984 else "完成 %d—2026 时代剧本" % state.start_year
			state.add_chronicle("传奇收官", "%s，公司净资产达 %s！" % [history_txt, ThemeFactory.fmt_compact_money(state.net_worth(data))])

	# 高位声望自然维护放在评奖与里程碑之后判定，确保当季新品/获奖/里程碑都能正确抵消衰减
	if not state.bankrupt and state.reputation > 84 and settled_turn % 3 == 2:
		var has_pr_ev: bool = false
		for ev_r in events:
			var et_r: String = String(ev_r.get("type", ""))
			if et_r in ["research_completed", "annual_award", "milestone_reached"]:
				has_pr_ev = true
				break
		if not has_pr_ev:
			# 走统一入口以保证口径唯一；下限 80 是「高位需持续维护但不会跌穿」的刻意设计
			state.add_reputation(-mini(1, state.reputation - 80))

	var net_delta: int = state.cash - cash_before
	# 统一整月分类账：期初现金 = 上次月结后现金，同月涵盖推进前手动交易与推进中自动结算（原 net_delta 保持不变以兼容股价与既有玩法）
	var cash_open: int = state.month_cash_open
	var month_cash_delta: int = state.cash - cash_open
	var led: Dictionary = state.month_ledger if not state.month_ledger.is_empty() else GameState.new_month_ledger()
	var sales_rev: int = int(led.get("sales_revenue", 0))
	var sales_cogs: int = int(led.get("sales_cogs", 0))
	var gross_profit: int = sales_rev - sales_cogs
	var other_op_rev: int = int(led.get("other_operating_rev", 0))
	var op_exp: int = int(led.get("operating_expense", 0))
	var non_op: int = int(led.get("non_operating", 0))
	var inv_buy: int = int(led.get("inventory_purchase", 0))
	var inv_cost_end: int = state.total_inventory_cost()
	var inv_in: int = int(led.get("investing_in", 0))
	var inv_out: int = int(led.get("investing_out", 0))
	var inv_net: int = inv_in - inv_out
	var fin_in: int = int(led.get("financing_in", 0))
	var fin_out: int = int(led.get("financing_out", 0))
	var fin_net: int = fin_in - fin_out
	# other_cash_net 现在是纯残差校验项：理想值恒为 0（任何 >0 都意味着有现金变动漏记账桶）
	var other_cash_net: int = month_cash_delta - (sales_rev + other_op_rev - fixed_cost - op_exp + non_op - inv_buy + inv_net + fin_net)

	state.last_turn_breakdown["fixed_cost"] = fixed_cost
	state.last_turn_breakdown["cash_open"] = cash_open
	state.last_turn_breakdown["month_cash_delta"] = month_cash_delta
	state.last_turn_breakdown["sales_revenue"] = sales_rev
	state.last_turn_breakdown["sales_cogs"] = sales_cogs
	state.last_turn_breakdown["gross_profit"] = gross_profit
	state.last_turn_breakdown["other_operating_rev"] = other_op_rev
	state.last_turn_breakdown["operating_expense"] = op_exp
	state.last_turn_breakdown["non_operating"] = non_op
	state.last_turn_breakdown["inventory_purchase"] = inv_buy
	state.last_turn_breakdown["inventory_cost_end"] = inv_cost_end
	state.last_turn_breakdown["investing_in"] = inv_in
	state.last_turn_breakdown["investing_out"] = inv_out
	state.last_turn_breakdown["investing_net"] = inv_net
	state.last_turn_breakdown["financing_in"] = fin_in
	state.last_turn_breakdown["financing_out"] = fin_out
	state.last_turn_breakdown["financing_net"] = fin_net
	state.last_turn_breakdown["other_cash_net"] = other_cash_net
	state.last_turn_breakdown["ecosystem_level"] = state.ecosystem_level
	state.last_turn_breakdown["ecosystem_devs"] = state.ecosystem_devs
	state.last_turn_breakdown["overseas_count"] = state.overseas_markets.size()

	var summary: Dictionary = {
		"date": state.date_string(),
		"turn": state.turn_index,
		"revenue": int(mkt.get("revenue", 0)) + patent_rev + property_rev,
		"units": int(mkt.get("units", 0)),
		"overflow_pct": int(mkt.get("overflow_pct", 0)),
		"payroll": payroll,
		"rent": rent,
		"cost_saved": cost_saved,
		"interest": interest + shield_cost,
		"holding_cost": holding_cost,
		"fixed_cost": fixed_cost,
		"net_delta": net_delta,
		"cash_open": cash_open,
		"month_cash_delta": month_cash_delta,
		"sales_revenue": sales_rev,
		"sales_cogs": sales_cogs,
		"gross_profit": gross_profit,
		"other_operating_rev": other_op_rev,
		"operating_expense": op_exp,
		"non_operating": non_op,
		"inventory_purchase": inv_buy,
		"inventory_cost_end": inv_cost_end,
		"investing_in": inv_in,
		"investing_out": inv_out,
		"investing_net": inv_net,
		"financing_in": fin_in,
		"financing_out": fin_out,
		"financing_net": fin_net,
		"other_cash_net": other_cash_net,
		"cash_end": state.cash,
		"debt_end": state.debt,
		"reputation": state.reputation,
	}
	state.last_month_summary = summary
	state.history.append(summary)
	if state.history.size() > 120:
		state.history.remove_at(0)
	_build_last_auto_ops_report(state, events)
	_settle_decision_receipts(state, events)
	state.reset_month_ledger()
	RivalAiSim.publish_monthly_newspaper(state, data, mkt, events)
	PlatformBridge.update_game_rich_presence(state, data)
	return events


static func _build_last_auto_ops_report(state: GameState, events: Array) -> void:
	# 汇总本月真实执行的托管动作硬数字（绝不编造反事实估算），打破托管黑箱
	var rep: Dictionary = {
		"date": state.date_string(),
		"active_count": state.active_autopilot_count(),
		"restock_count": 0,
		"restock_cost": 0,
		"orders_count": 0,
		"orders_rev": 0,
		"orders_net": 0,
		"renew_count": 0,
		"renew_cost": 0,
		"raise_count": 0,
		"raise_add_payroll": 0,
		"pricing_count": 0,
		"total_actions": 0,
	}
	for ev_raw in events:
		if not (ev_raw is Dictionary):
			continue
		var ev: Dictionary = ev_raw as Dictionary
		match String(ev.get("type", "")):
			"auto_restock":
				rep["restock_count"] = int(rep["restock_count"]) + int(ev.get("count", 1))
				rep["restock_cost"] = int(rep["restock_cost"]) + int(ev.get("cost", absi(int(ev.get("amount", 0)))))
			"auto_orders":
				rep["orders_count"] = int(rep["orders_count"]) + int(ev.get("count", 1))
				rep["orders_rev"] = int(rep["orders_rev"]) + int(ev.get("revenue", 0))
				rep["orders_net"] = int(rep["orders_net"]) + int(ev.get("amount", 0))
			"agency_renewed":
				rep["renew_count"] = int(rep["renew_count"]) + 1
				rep["renew_cost"] = int(rep["renew_cost"]) + int(ev.get("cost", 0))
			"auto_raise":
				rep["raise_count"] = int(rep["raise_count"]) + int(ev.get("count", 1))
				rep["raise_add_payroll"] = int(rep["raise_add_payroll"]) + int(ev.get("add_payroll", 0))
			"auto_pricing":
				rep["pricing_count"] = int(rep["pricing_count"]) + int(ev.get("count", 1))
	rep["total_actions"] = int(rep["restock_count"]) + int(rep["orders_count"]) + int(rep["renew_count"]) + int(rep["raise_count"]) + int(rep["pricing_count"])
	state.last_auto_ops_report = rep


static func _settle_decision_receipts(state: GameState, events: Array) -> void:
	# 将上月玩家拍板的战略决策与本月实际结算结果配对，形成闭环回执（最多保留 3 条）
	var receipts: Array = []
	if state.pending_decisions.is_empty():
		state.last_decision_receipts = receipts
		return
	var launched_names: Dictionary = {}
	for ev_raw in events:
		if ev_raw is Dictionary and String((ev_raw as Dictionary).get("type", "")) == "product_launched":
			var pnm: String = String((ev_raw as Dictionary).get("name", ""))
			if not pnm.is_empty():
				launched_names[pnm] = true
	var start_idx: int = maxi(0, state.pending_decisions.size() - 3)
	for i in range(start_idx, state.pending_decisions.size()):
		var dec: Dictionary = state.pending_decisions[i] as Dictionary
		var dk: String = String(dec.get("kind", ""))
		var target: String = String(dec.get("target", ""))
		var act: String = String(dec.get("action", "战略决策"))
		var meta: Dictionary = dec.get("meta", {}) if dec.get("meta", {}) is Dictionary else {}
		var outcome: String = ""
		var tone: String = "neutral"
		match dk:
			"launch_own":
				var pid_o: int = int(meta.get("prod_id", -1))
				var sold_o: int = 0
				var rev_o: int = 0
				for op_r in state.own_products:
					var op: Dictionary = op_r as Dictionary
					if int(op.get("id", -2)) == pid_o or String(op.get("name", "")) == target:
						sold_o = int(op.get("last_month_sold", 0))
						rev_o = sold_o * int(op.get("sell_price", 0))
						break
				outcome = "首月售出 %d 套 · 入账约 %s" % [sold_o, ThemeFactory.fmt_compact_money(rev_o)] if sold_o > 0 else "已上架铺货，待口碑爬坡（下月续看销量）"
				tone = "good" if sold_o > 0 else "neutral"
			"sign_agency":
				var pid_a: int = int(meta.get("pid", -1))
				var sold_a: int = 0
				var rev_a: int = 0
				for ag_r in state.agencies:
					var ag: Dictionary = ag_r as Dictionary
					if int(ag.get("pid", -2)) == pid_a or String(ag.get("name", "")) == target:
						sold_a = int(ag.get("last_month_sold", 0))
						rev_a = sold_a * int(ag.get("sell_price", 0))
						break
				var cost_a: int = int(meta.get("cost", 0))
				outcome = "首月售出 %d 台 · 回款约 %s（签约投入 %s）" % [sold_a, ThemeFactory.fmt_compact_money(rev_a), ThemeFactory.fmt_compact_money(cost_a)] if sold_a > 0 else "已上柜铺货，首月销量平淡，建议检查定价或广宣"
				tone = "good" if sold_a > 0 else "warn"
			"start_rd", "rd_sprint", "rd_qa":
				var proj_id: int = int(meta.get("proj_id", -1))
				var found_p: Dictionary = {}
				for pr_r in state.active_projects:
					var pr: Dictionary = pr_r as Dictionary
					if int(pr.get("id", -2)) == proj_id or String(pr.get("name", "")) == target:
						found_p = pr
						break
				if not found_p.is_empty():
					var now_p: int = int(round(float(found_p.get("progress", 0.0))))
					outcome = "进行中（当前进度 %d%%），下月继续回执" % now_p
					tone = "good" if now_p >= 80 else "neutral"
				elif launched_names.has(target):
					outcome = "已于本月正式完工上市！"
					tone = "good"
				else:
					outcome = "项目已结项/变更，请查看自研产品列表"
			"lawsuit", "buyout":
				outcome = String(meta.get("summary", "已于上月落地执行"))
				tone = String(meta.get("tone", "neutral"))
			"expand_estate":
				var role_e: String = String(meta.get("role", "store"))
				if role_e == "store" or role_e == "hq":
					var ov: int = state.last_store_overflow_pct
					outcome = "新柜位/吞吐已生效 · 本月客流溢流 %d%%" % ov
					tone = "good" if ov <= 15 else "warn"
				else:
					outcome = "设施已投入运营（投入 %s），团队与产能上限同步生效" % ThemeFactory.fmt_compact_money(int(meta.get("cost", 0)))
					tone = "good"
			_:
				outcome = "决策已落地执行"
		receipts.append({
			"kind": dk,
			"target": target,
			"action": act,
			"outcome": outcome,
			"tone": tone,
		})
	state.last_decision_receipts = receipts
	state.pending_decisions.clear()


static func _check_a4_hooks(state: GameState, data: DataLoader, events: Array) -> void:
	# A4 爽感钩子：1) 净资产阶梯（1千万/1亿/10亿/50亿/100亿，旧档 -1 静默初始化） 2) 首次反超连霸 >=12 月巨头或首次登顶第 1
	var player_nw: int = state.net_worth(data)
	var cur_tier: int = 0
	for idx_l in range(NW_LADDER_THRESHOLDS.size()):
		if player_nw >= NW_LADDER_THRESHOLDS[idx_l]:
			cur_tier = idx_l + 1

	var nw_rank_raw: Variant = state.get("nw_ladder_rank")
	var is_legacy_silent: bool = (nw_rank_raw != null and int(nw_rank_raw) < 0)
	if nw_rank_raw != null:
		var prev_rank: int = int(nw_rank_raw)
		if prev_rank < 0:
			# save/backwards-compat：旧存档静默校准当前档位，不误发庆典与编年史
			state.set("nw_ladder_rank", cur_tier)
		elif cur_tier > prev_rank:
			state.set("nw_ladder_rank", cur_tier)
			for r in range(prev_rank + 1, cur_tier + 1):
				var lbl_r: String = NW_LADDER_LABELS[r - 1]
				var th_r: int = NW_LADDER_THRESHOLDS[r - 1]
				var is_major_r: bool = (r == 3 or r == 5)
				events.append({
					"type": "nw_ladder_up",
					"room": "boss",
					"rank": r,
					"label": lbl_r,
					"threshold": th_r,
					"major": is_major_r,
					"title": "净资产跃升 · %s！" % lbl_r,
					"text": "%s 净资产正式突破 %s，迈入【%s】新纪元！" % [state.company_name, ThemeFactory.fmt_compact_money(th_r), lbl_r],
				})
				if is_major_r:
					state.add_chronicle(lbl_r, "公司净资产突破 %s，正式跻身【%s】行列！" % [ThemeFactory.fmt_compact_money(th_r), lbl_r])

	var ov_raw: Variant = state.get("overtaken_rivals")
	if not (ov_raw is Array):
		return
	var overtaken: Array = ov_raw as Array
	var rk_info: Dictionary = RivalAiSim.company_rankings(state, data)
	var rk_list: Array = rk_info.get("list", []) as Array
	var player_rank: int = int(rk_info.get("player_rank", 99))

	if is_legacy_silent:
		if (player_rank == 1 or state.achieved_milestones.has("ms_village_no1")) and not overtaken.has("__top1__"):
			overtaken.append("__top1__")
			state.set("overtaken_rivals", overtaken)
		return

	var dominant_by_id: Dictionary = {}
	for rv_raw in state.rivals:
		var rv: Dictionary = rv_raw as Dictionary
		if bool(rv.get("ever_dominant_top1", false)) or int(rv.get("top1_streak", 0)) >= 12:
			dominant_by_id[int(rv.get("id", -1))] = rv

	var fired_top_ev: bool = false
	if player_rank == 1 and rk_list.size() > 1 and not overtaken.has("__top1__"):
		overtaken.append("__top1__")
		for j in range(1, rk_list.size()):
			var r_ent: Dictionary = rk_list[j] as Dictionary
			var d_rid: int = int(r_ent.get("rival_id", -1))
			if dominant_by_id.has(d_rid) and not overtaken.has(str(d_rid)):
				overtaken.append(str(d_rid))
		state.set("overtaken_rivals", overtaken)
		var runner_up: String = String((rk_list[1] as Dictionary).get("name", "昔日霸主"))
		events.append({
			"type": "rival_overtaken_top",
			"room": "boss",
			"major": true,
			"rival_name": runner_up,
			"title": "登顶中关村！财富榜首易主",
			"text": "%s 净资产达 %s，力压【%s】首次登顶中关村科技企业财富榜第 1 名！" % [state.company_name, ThemeFactory.fmt_compact_money(player_nw), runner_up],
		})
		state.add_chronicle("登顶中关村", "公司净资产达 %s，力压【%s】首次登顶中关村财富榜第 1 名！" % [ThemeFactory.fmt_compact_money(player_nw), runner_up])
		fired_top_ev = true

	if not fired_top_ev and player_rank < rk_list.size() and not dominant_by_id.is_empty():
		for j in range(player_rank, rk_list.size()):
			var r_below: Dictionary = rk_list[j] as Dictionary
			var d_rid2: int = int(r_below.get("rival_id", -1))
			if d_rid2 < 0 or not dominant_by_id.has(d_rid2):
				continue
			var key_rid: String = str(d_rid2)
			if overtaken.has(key_rid):
				continue
			overtaken.append(key_rid)
			state.set("overtaken_rivals", overtaken)
			var rv_nm: String = String(r_below.get("name", "行业巨头"))
			events.append({
				"type": "rival_overtaken_top",
				"room": "boss",
				"major": true,
				"rival_id": d_rid2,
				"rival_name": rv_nm,
				"title": "反超巨头！%s 超越【%s】" % [state.company_name, rv_nm],
				"text": "历史性时刻！%s 净资产达 %s，正式反超曾长期霸榜中关村第 1 的巨头【%s】！" % [state.company_name, ThemeFactory.fmt_compact_money(player_nw), rv_nm],
			})
			state.add_chronicle("反超巨头", "公司净资产达 %s，首次反超曾长期领跑中关村的巨头【%s】！" % [ThemeFactory.fmt_compact_money(player_nw), rv_nm])
			break
