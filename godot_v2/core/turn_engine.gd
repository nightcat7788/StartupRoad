class_name TurnEngine
extends RefCounted


const SCENARIO_DEFS: Dictionary = {
	"1984": {"year": 1984, "end_year": 2026, "title": "1984 中关村拓荒", "cash_mult": 1.0, "rep_add": 0, "starter_staff": 0, "sales_fac": 0},
	"1995": {"year": 1995, "end_year": 2010, "title": "1995—2010 黄金年代（192 个月）", "cash_mult": 6.5, "rep_add": 12, "starter_staff": 2, "sales_fac": 1, "starter_product": true},
	"2000": {"year": 2000, "end_year": 2026, "title": "2000 互联网浪潮", "cash_mult": 16.0, "rep_add": 18, "starter_staff": 3, "sales_fac": 1},
	"2010": {"year": 2010, "end_year": 2026, "title": "2010 移动互联网", "cash_mult": 55.0, "rep_add": 30, "starter_staff": 4, "sales_fac": 2},
	"commercial_counter": {"year": 1984, "end_year": 1986, "title": "1984 柜台求生（36 个月）", "cash_mult": 1.0, "rep_add": 0, "starter_staff": 0, "sales_fac": 0},
	"commercial_bubble": {"year": 2000, "end_year": 2003, "title": "2000 互联网泡沫（48 个月）", "cash_mult": 16.0, "rep_add": 18, "starter_staff": 3, "sales_fac": 1},
	"commercial_supply": {"year": 2018, "end_year": 2021, "title": "2018 供应链大考（48 个月）", "cash_mult": 45.0, "rep_add": 24, "starter_staff": 4, "sales_fac": 2},
}


static func scenario_end_year(state: GameState) -> int:
	if state == null:
		return 2026
	var sdef: Dictionary = SCENARIO_DEFS.get(state.scenario_id, {}) as Dictionary
	return int(sdef.get("end_year", 2026))


static func _try_comeback_crisis_grace(state: GameState, fixed_c: int, events: Array) -> bool:
	if not bool(state.founder_talent().get("crisis_grace_once", false)) or bool(state.story_flags.get("comeback_grace_used", false)):
		return false
	state.story_flags["comeback_grace_used"] = true
	var grace_amt: int = maxi(fixed_c, -state.cash + fixed_c)
	state.cash += grace_amt
	state.record_ledger("non_operating", grace_amt)
	# 触发月已扣息。跨到下月后，连续六次结算免债息，透支费另计。
	var resume_turn := state.turn_index + 7
	state.story_flags["comeback_interest_until"] = resume_turn
	state.bridge_loan_freeze_until = maxi(state.bridge_loan_freeze_until, resume_turn)
	var note := "获赠 %s 应急金。接下来 6 个月免债务利息，透支费照计。银行与过桥新贷暂停至 %s 恢复。" % [ThemeFactory.fmt_money(grace_amt), TradeContracts.month_label(state.bridge_loan_freeze_until)]
	state.add_chronicle("人脉护航", note)
	events.append({
		"type": "crisis_grace",
		"room": "boss",
		"title": "老商海人脉 · 绝境免息缓冲！",
		"text": note,
	})
	return true
const NW_LADDER_THRESHOLDS: Array[int] = [10000000, 100000000, 1000000000, 5000000000, 10000000000]
const NW_LADDER_LABELS: Array[String] = ["千万级新锐", "亿元级巨头", "十亿科技龙头", "五十亿产业帝国", "百亿科技帝国"]


const DIFFICULTY_PROFILES: Dictionary = {
	"easy": {
		"id": "easy", "label": "轻松", "npc_growth": 0.85, "rival_quality_offset": -4,
		"rival_pace_mult": 1.35, "aggression_mult": 0.65, "grey_freq": 0.5, "grey_depth": 0.04,
		"loan_monthly_rate": 0.0080, "short_triggers": 3, "short_drop": 0.18, "short_init_p": 80,
		"badge": "",
	},
	"standard": {
		"id": "standard", "label": "标准", "npc_growth": 1.00, "rival_quality_offset": 0,
		"rival_pace_mult": 1.00, "aggression_mult": 1.00, "grey_freq": 1.0, "grey_depth": 0.08,
		"loan_monthly_rate": 0.0090, "short_triggers": 2, "short_drop": 0.22, "short_init_p": 100,
		"badge": "",
	},
	"challenge": {
		"id": "challenge", "label": "挑战", "npc_growth": 1.045, "rival_quality_offset": 3,
		"rival_pace_mult": 0.85, "aggression_mult": 1.25, "grey_freq": 1.3, "grey_depth": 0.10,
		"loan_monthly_rate": 0.0095, "short_triggers": 2, "short_drop": 0.24, "short_init_p": 115,
		"badge": "挑战",
	},
	"hardcore": {
		"id": "hardcore", "label": "硬核", "npc_growth": 1.085, "rival_quality_offset": 6,
		"rival_pace_mult": 0.75, "aggression_mult": 1.50, "grey_freq": 1.6, "grey_depth": 0.12,
		"loan_monthly_rate": 0.0100, "short_triggers": 2, "short_drop": 0.26, "short_init_p": 130,
		"badge": "★硬核",
	},
}


static func difficulty_profile(diff_id: String) -> Dictionary:
	return (DIFFICULTY_PROFILES.get(diff_id, DIFFICULTY_PROFILES["standard"]) as Dictionary)


static func create_new_game(
	data: DataLoader,
	protagonist_id: String = "speculator",
	company_name: String = "华德科技公司",
	seed_val: int = 19840101,
	starter_landmark_id: int = 1,
	scenario_id: String = "1984",
	hardcore_mode: bool = false,
	endless_mode: bool = false,
	challenge_mode: String = "",
	founder_name: String = "",
	founder_talent_id: String = "",
	preview: bool = false,
	npc_difficulty: String = ""
) -> GameState:
	var st: GameState = GameState.new()
	var scen_key: String = scenario_id if SCENARIO_DEFS.has(scenario_id) else "1984"
	var scen: Dictionary = SCENARIO_DEFS[scen_key]
	st.scenario_id = scen_key
	st.start_year = int(scen["year"])
	st.year = st.start_year
	st.month = 1
	st.turn_index = (st.year - 1984) * 12
	var eff_diff: String = npc_difficulty if DIFFICULTY_PROFILES.has(npc_difficulty) else ("hardcore" if hardcore_mode else "standard")
	st.npc_difficulty = eff_diff
	# v3.7 难度契约：4 档 npc_difficulty 仅调 NPC/借贷/做空，不扣玩家破产线或叠加旧 hardcore_mode 惩罚
	st.hardcore_mode = hardcore_mode
	st.endless_mode = endless_mode
	st.challenge_mode = challenge_mode if challenge_mode in ["", "pure_rd", "no_loan"] else ""
	st.rng_seed = seed_val
	st.company_name = company_name.strip_edges() if not company_name.strip_edges().is_empty() else "华德科技公司"
	var p: Dictionary = data.protagonists_by_id.get(protagonist_id, data.protagonists[0] if not data.protagonists.is_empty() else {})
	st.protagonist_id = String(p.get("id", protagonist_id))
	st.protagonist_title = String(p.get("title", "中关村创业者"))
	st.configure_founder(founder_name, founder_talent_id)
	var base_cash: int = int(round(float(int(p.get("cash", 100000))) * float(scen["cash_mult"])))
	st.set_cash_initial(base_cash)
	st.debt = int(round(float(int(p.get("debt", 0))) * (1.0 if scen_key == "1984" else float(scen["cash_mult"]) * 0.55)))
	st.debt_monthly_rate = float(p.get("debt_monthly_rate", 0.0))
	if st.protagonist_id == "comeback" and st.debt > 0 and scen_key == "1984":
		st.story_flags["comeback_opening_waiver_until"] = st.turn_index + 6
	st.reputation = mini(65, int(p.get("reputation", 14)) + int(scen["rep_add"]))
	st.rd_bonus = minf(GameState.RD_BONUS_CAP, float(p.get("rd_bonus", 0.0)))
	st.sales_bonus = minf(GameState.SALES_BONUS_CAP, float(p.get("sales_bonus", 0.0)))
	st.office_facilities["sales"] = int(scen["sales_fac"])
	st.peak_net_worth = st.cash - st.debt
	st.debt_cycle_peak = st.debt
	st.highest_grade_rank = 2
	if st.get("nw_ladder_rank") != null:
		st.set("nw_ladder_rank", 0)

	# 创建公司时选择首处总部；缺省仍是海淀创业小楼，租金与选址不变，容量与租买/扩建共用同一公式。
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
			"leased_turn": st.turn_index,
			"staff_capacity": int(starter_lm.get("staff_capacity", 16)),
			"store_capacity": EstateSim.hq_store_capacity_for_level(starter_lm, 1),
			"rd_speed_bonus": 0.10 if String(starter_lm.get("zone_type", "")) == "rd_office" else 0.05,
		})

	var styles: Array = ["扩张型", "研发型", "价格战型", "稳健型"]
	for i in range(data.companies.size()):
		var c: Dictionary = data.companies[i]
		var fy: int = int(c.get("found_year", 1984))
		var base_rc: int = int(c.get("initial_cash", 200000))
		var init_rep: int = int(c.get("reputation", 25))
		var scale_w: float = clampf(pow(float(init_rep) / 50.0, 1.5), 0.16, 1.60)
		# v3.7 A1：未来成立友商改用 OPS 口径注资，避免 2025 新创一出生即 ¥5.6 亿压死玩家排名分
		var scaled_rc: int = base_rc
		if fy > st.start_year:
			scaled_rc = int(round(float(base_rc) * EstateSim.era_ops_mult(fy) * 1.6 / 10000.0)) * 10000
		elif st.start_year > 1984:
			var seniority_m: float = 1.6 + minf(0.85, float(st.start_year - fy) * 0.04)
			scaled_rc = int(round(float(base_rc) * EstateSim.era_economy_mult(st.start_year) * seniority_m / 10000.0)) * 10000
		st.rivals.append({
			"id": int(c.get("id", 0)),
			"name": String(c.get("name", "")),
			"cash": scaled_rc,
			"reputation": init_rep,
			"scale_w": scale_w,
			"tech_focus": int(c.get("tech_focus", 0)),
			"found_year": fy,
			"style": String(styles[i % styles.size()]),
			"relation": 0,
		})

	MarketSim.init_category_markets(st, data)
	StockSim.init_stocks(st, data)
	RivalAiSim.init_rivals(st, data)
	GlobalTradeSim.init_for_scenario(st)
	var init_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	init_rng.seed = seed_val + 909
	NpcEventSim.refresh_generic_candidates(st, init_rng)
	# 中后期剧本（2000/2010）开局自动配备初创班底并同步历史时代解锁
	var init_staff_n: int = int(scen.get("starter_staff", 0))
	for si in range(mini(init_staff_n, st.generic_candidates.size())):
		var cand: Dictionary = (st.generic_candidates[si] as Dictionary).duplicate(true)
		var role_s: String = String(cand.get("role", "software"))
		cand["room"] = "sales" if role_s == "sales" else ("mgmt" if (role_s == "management" or role_s == "mgmt") else "lab")
		cand["loyalty"] = maxi(78, int(cand.get("loyalty", 78)))
		st.staff.append(cand)
	if init_staff_n > 0:
		NpcEventSim.refresh_generic_candidates(st, init_rng)
		var dummy_ev: Array = []
		ProgressionSim.sync_feature_unlocks(st, dummy_ev)
	# 短剧本（1995—2010）开局赠 1 款起步自研软件，首月即可进入迭代、渠道与商战循环
	if bool(scen.get("starter_product", false)) and st.own_products.is_empty():
		var cid_s: int = 0
		var u_cost_s: int = 1800
		var s_price_s: int = 3600
		var starter_pid: int = st.next_product_id
		st.next_product_id += 1
		st.own_products.append({
			"id": starter_pid,
			"name": "启航办公 1.0",
			"category_id": cid_s,
			"kind": "software",
			"version": 1,
			"weighted_score": 74,
			"quality": 74,
			"unit_cost": u_cost_s,
			"sell_price": s_price_s,
			"suggested_price": s_price_s,
			"stock": 80,
			"units_sold": 0,
			"total_sold": 0,
			"monthly_sales": 0,
			"age_months": 2,
			"launch_turn": maxi(0, st.turn_index - 2),
			"obsolete": false,
			"retired": false,
			"hype": 18,
			"awareness": 36,
			"focus": [3, 4, 3],
			"bug_risk": 4,
			"launch_stance": "value",
		})
		st.total_own_products_launched += 1
	EstateSim.refresh_office_tier(st)
	FactorySim.spawn_monthly_oem_contracts(st, data, init_rng)
	st.reset_month_ledger()
	var mode_tag: String = (" · 硬核挑战" if hardcore_mode else "") + (" · 无尽模式" if endless_mode else "")
	st.add_chronicle("创业启航", "%s以【%s】身世创立%s，凭借【%s】天赋踏入 %d %s%s！" % [st.founder_name, st.protagonist_title, st.company_name, st.founder_talent().title, st.year, String(scen["title"]), mode_tag])
	if not preview:
		PlatformBridge.update_game_rich_presence(st, data)
	return st


static func repayment_preview(state: GameState, data: DataLoader, amount: int) -> Dictionary:
	var payment := clampi(amount, 0, maxi(0, mini(state.debt, state.cash)))
	var after := state.cash - payment
	var interest_saved := state.debt_interest() - state.debt_interest(state.debt - payment)
	var next_cost := maxi(0, estimate_monthly_fixed_cost(state, data) - interest_saved)
	return {"remaining": after, "interest_saved": interest_saved, "fixed": next_cost,
		"months": floori(float(after) / next_cost) if next_cost > 0 else 99,
		"risk": payment > 0 and after >= 0 and after < next_cost * 3}


static func repay_debt(state: GameState, amount: int) -> Dictionary:
	if state.debt <= 0:
		return {"ok": false, "msg": "当前无任何未还债务。"}
	var pay: int = mini(state.debt, mini(amount, state.cash))
	if pay <= 0:
		return {"ok": false, "msg": "现金不足，暂无法还款。"}
	state.cash -= pay
	state.debt_monthly_rate = state.rate_for_remaining_debt(state.debt - pay)
	state.debt -= pay
	EstateSim.sync_mortgages_to_total_debt(state)
	state.record_ledger("financing_out", pay)
	var rep_note: String = ""
	if state.finish_debt_cycle(true):
		rep_note = "（按期清偿，行业声望 %s）" % GameState.fmt_rep_delta(state.rep_last_delta)
	return {"ok": true, "msg": "成功偿还债务 ¥%d，剩余负债 ¥%d。%s" % [pay, state.debt, rep_note]}


static func cash_runway_info(state: GameState, data: DataLoader = null) -> Dictionary:
	var fixed_m: int = estimate_monthly_fixed_cost(state, data)
	var months: int = 99 if fixed_m <= 0 else (0 if state.cash <= 0 else int(floor(float(state.cash) / float(fixed_m))))
	var status: String = "danger" if (state.cash < 0 or months < 2) else ("warn" if months < 4 else "safe")
	var label: String = "现金告急" if state.cash < 0 else ("可撑%d月" % months if months < 36 else "资金充裕")
	return {"fixed_cost": fixed_m, "months": months, "status": status, "label": label}


static func _effective_payroll_with_mandate(state: GameState, payroll_disc: float, payroll_mult: float) -> Dictionary:
	var raw_lab: int = 0
	var raw_other: int = 0
	for m in state.staff:
		var md: Dictionary = m as Dictionary
		var sal: int = TalentSim.effective_monthly_salary(state, md)
		if String(md.get("room", "")) == "lab":
			raw_lab += sal
		else:
			raw_other += sal
	var raw_payroll: int = raw_lab + raw_other
	var base_payroll: int = int(round(float(raw_payroll) * (1.0 - payroll_disc)))
	var payroll: int = base_payroll
	if absf(payroll_mult - 1.0) > 0.0001 and raw_lab > 0:
		var lab_eff: int = int(round(float(raw_lab) * (1.0 - payroll_disc) * payroll_mult))
		var other_eff: int = int(round(float(raw_other) * (1.0 - payroll_disc)))
		payroll = lab_eff + other_eff
	return {"raw_payroll": raw_payroll, "payroll": payroll, "cost_saved_base": base_payroll}


static func estimate_monthly_fixed_cost(state: GameState, data: DataLoader = null, rent_override: int = -1) -> int:
	var raw_rent: int = rent_override if rent_override >= 0 else EstateSim.total_monthly_rent(state)
	var raw_ad_spend: int = MarketSim.total_monthly_ad_spend(state)
	var mgmt_b: Dictionary = TalentSim.mgmt_bonus_summary(state)
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var ops_disc: float = clampf(float(mgmt_b.get("cost_discount", 0.0)) + float(fac_b.get("fixed_cost_discount", 0.0)) + float(ProgressionSim.era_and_strategy_bonuses(state).get("ops_cost_discount", 0.0)), 0.0, 0.32)
	var payroll_disc: float = minf(0.10, ops_disc * 0.40)
	var mand_m: Dictionary = V38StrategySim.mandate_modifiers(state)
	var payroll_mult: float = float(mand_m.get("payroll_mult", 1.0))
	var pay_info: Dictionary = _effective_payroll_with_mandate(state, payroll_disc, payroll_mult)
	var payroll: int = int(pay_info["payroll"])
	var frontline_payroll: int = int(round(float(int(OperationsSim.frontline_staffing(state).get("monthly_cost", 0))) * payroll_mult))
	var rent: int = int(round(float(raw_rent) * (1.0 - ops_disc)))
	var ad_spend: int = int(round(float(raw_ad_spend) * (1.0 - ops_disc)))
	var interest: int = state.debt_interest()
	var in_opening_grace: bool = (state.turn_index - (state.start_year - 1984) * 12) < 6
	var overdraft_rate: float = 0.012 if in_opening_grace else 0.025
	if state.strategic_mandate == "cash_discipline":
		overdraft_rate *= 0.85
	var overdraft_fee: int = int(round(float(-state.cash) * overdraft_rate)) if state.cash < 0 else 0
	interest += overdraft_fee
	var holding_cost: int = EstateSim.monthly_holding_cost(state, EstateSim.resolve_data(data))
	var shield_cost: int = int(round(float(RivalrySim.current_shield_fee(state)) * (1.0 - ops_disc))) if state.legal_shield_active else 0
	var discount := 0
	if state.owned_sites.size() >= 2:
		# 与 advance_month 同口径：商圈折扣按上月销售额复算，rent 基数同样是折后净租（不含门店营业额抽成）。
		discount = int(EmpireSim.savings_preview(state, data, holding_cost, rent, ad_spend).total)
	return payroll + frontline_payroll + rent + ad_spend + interest + holding_cost + shield_cost - discount


# v3.7 B7 后期服务刹车改为年代相对口径（随市场规模演进），纳入 SaaS 净 MRR 与海外毛利。
static func service_allowance(year: int) -> int:
	return int(round(600000.0 * EstateSim.era_market_scale(year)))


static func product_service_cost(state: GameState, gross_profit: int) -> int:
	var allowance := service_allowance(state.year)
	if gross_profit <= allowance:
		return 0
	var extra := gross_profit - allowance
	return roundi(0.25 * mini(extra, allowance) + 0.65 * maxi(0, extra - allowance))


# 远程诊断、网点联网和跨品牌核算在 2021 至 2023 年逐步普及。
static func network_maturity(year: int) -> float:
	return clampf((EstateSim.era_market_scale(year) - 7.0) / 0.75, 0.0, 1.0)


static func service_network_savings(state: GameState, service: int, extra_units: int = 0) -> int:
	if service <= 0 or state.service_equipment <= 0:
		return 0
	var maturity := network_maturity(state.year)
	var rate := 0.004
	if maturity > 0:
		var sites := 0
		var plants := 0
		for site in state.owned_sites:
			if site.get("mode") != "owned":
				continue
			if int(site.get("store_capacity", 0)) > 0:
				sites += 1
			elif int(site.get("factory_capacity", 0)) > 0:
				plants += 1
		# 工厂共用基础收件渠道。增设自有销售网点才能支持更多工厂独立返修。
		var coverage := mini(4, sites + mini(plants, 1 + sites))
		var units := state.acquired_rival_ids.size() + extra_units
		# 即使全部租用场地，多品牌也仍然共用一套售后调度。
		var overlap := RivalrySim._group_overhead(state, units) if units > 2 else 0.0
		var sharing := (0.006 + 0.0007 * coverage) * maxf(0.12, 1.0 - 0.45 * maxi(1, coverage) * overlap)
		rate += maturity * (0.001 + sharing)
	return mini(roundi(state.service_equipment * rate), floori(service * (0.04 + maturity * 0.09)))


# 成熟企业按最近一年实际销售额布置售后网点。设备从下月开始节省外包费。
# 折旧影响账面资产与计税利润，不重复扣现金。投资不挤占工资、研发与年末缴税。
static func _renew_service_network(state: GameState, fixed: int, profit: int) -> int:
	if state.year < 2000 or state.history.size() < 12 or profit <= 0:
		return 0
	var sales := 0
	var service := 0
	for i in range(state.history.size() - 12, state.history.size()):
		var row: Dictionary = state.history[i]
		sales += int(row.get("sales_revenue", 0))
		service += int(row.get("service_cost", 0)) + int(row.get("network_savings", 0))
	var average := sales / 12.0
	var maturity := network_maturity(state.year)
	var demand := maxf(0.0, average - 3.0 * service_allowance(state.year))
	# 新增设备还须有真实售后需求，低毛利走量或外包需求萎缩时不追投。
	var capacity := mini(roundi(demand * 8.4), roundi(service * 1.5))
	var target := roundi(lerpf(demand * 5.6, float(capacity), maturity))
	var tax := ceili(maxi(0, state.tax_year_profit + profit) * 0.33)
	var protected := maxi(6 * fixed, roundi(average * 1.5)) + tax
	var gap := target - state.service_equipment
	if gap <= 0 or state.cash <= protected:
		return 0
	# 留足基本周转和税款后，每多出一个月销售额，逐步加快更新，最多按四个月计。
	var headroom := clampf((state.cash - protected) / maxf(1.0, 4.0 * average), 0.0, 1.0)
	var limit := mini(floori(average * lerpf(0.04, 0.10, headroom)), floori(profit * lerpf(0.35, 0.65, headroom)))
	# 补投仅动用留存资金，另留足债务和两个月销售周转，不改变常规预算。
	var reserve := maxi(6 * fixed, roundi(average * 2.0)) + tax + state.debt
	if maturity > 0.0 and capacity > state.service_equipment + limit:
		var surplus := maxi(0, state.cash - limit - reserve)
		limit += mini(capacity - state.service_equipment - limit, floori(surplus * 0.10 * maturity))
	var investment := mini(mini(gap, state.cash - protected), limit)
	state.service_equipment += investment
	state.cash -= investment
	state.record_ledger("investing_out", investment)
	return investment


# 新购楼、空地与海外物业不能立即提供本地经营支持。
static func established_sites(state: GameState) -> int:
	var count := 0
	for site in state.owned_sites:
		if site.get("mode") != "owned" or site.get("city", "zgc") == "sv":
			continue
		if state.turn_index - int(site.get("bought_turn", state.turn_index)) < 60:
			continue
		if int(site.get("store_capacity", 0)) > 0 or int(site.get("factory_capacity", 0)) > 0:
			count += 1
	return count


# 多品牌并表后由总部承担统一渠道、法务和审计。只对有经营结余的月份分摊。
static func group_admin_rate(state: GameState, new_sites: int = 0, new_units: int = 0, new_factories: int = 0) -> float:
	var sites := new_sites
	var factories := new_factories
	for site in state.owned_sites:
		# 硅谷属海外分部：既不占国内网点名额，也不参与国内工厂调度分摊。
		if site.get("city", "zgc") == "sv":
			continue
		if int(site.get("factory_capacity", 0)) > 0:
			factories += 1
		if site.get("mode") == "owned":
			sites += 1
	var units := new_units
	if not state.acquired_rival_ids.is_empty():
		for rv in state.rivals:
			if rv.has("subsidiary") and state.acquired_rival_ids.has(str(int(rv.id))):
				units += 1
	if sites <= 1 and units <= 2 and factories <= 1:
		return 0.0
	var managers := int(TalentSim.room_power(state, "mgmt").count)
	# 首处自用免分摊。多厂共享同一套总部，跨厂调度与园区管理取高，不重复收费。
	var network_rate := 0.11 + 0.07 * (sites - 2) if sites >= 2 else 0.0
	# 规模化仓配逐步降低跨区成本。园区管理与多厂调度共用后台，按较高的一项分摊。
	var coordination := clampf((5.6 - EstateSim.era_market_scale(state.year)) / 3.6, 0.0, 1.0) if sites >= 4 or factories >= 2 else 0.0
	if sites >= 4:
		network_rate = minf(0.45, network_rate + 0.04 * (sites - 3))
		network_rate += minf(0.10, 0.07 * (sites - 3)) * coordination
	if factories >= 2:
		# 跨厂基础调度按自有园区数分档。第四处起与区域管理层对应，之后由园区费率接管。
		const DISPATCH_RATES := [0.18, 0.215, 0.25, 0.27, 0.34]
		var dispatch := float(DISPATCH_RATES[clampi(sites, 0, DISPATCH_RATES.size() - 1)]) + 0.085 * (factories - 2)
		dispatch = minf(0.45, dispatch) + 0.0675 * mini(sites, 2) * coordination
		network_rate = maxf(network_rate, dispatch)
	network_rate = minf(0.50, network_rate)
	# 高息市场的成熟自营网点可共用周转资金，按基准年利差冲减区域分摊。
	# 用市场牌价，避免创始人或财务总监的贷款优惠反而提高管理成本。
	if sites >= 4 and state.year > 2020:
		var spread := float(difficulty_profile(state.npc_difficulty).loan_monthly_rate) - float(DIFFICULTY_PROFILES.standard.loan_monthly_rate)
		if spread > 0.0:
			var shared := clampi(established_sites(state) - 3, 0, 2)
			network_rate -= minf(0.012, 12.0 * spread) * shared * network_maturity(state.year)
	var legal_rate := minf(0.015, 0.001 * maxi(0, units - 2 - mini(8, managers)))
	var discount := float(V38StrategySim.mandate_modifiers(state).get("ga_mult", 1.0))
	return (network_rate + legal_rate) * discount


static func _expansion_ga_rate(state: GameState) -> float:
	# v3.7 B3 扩张复杂度摩擦（G&A）：产品线 >6、网点 >2、运营城市 >1 逐步递增，上限 8%
	if state == null:
		return 0.0
	var active_own: int = 0
	for op in state.own_products:
		if not bool((op as Dictionary).get("obsolete", false)):
			active_own += 1
	var lines_n: int = active_own + mini(state.agencies.size(), 8)
	var sites_n: int = EstateSim.active_site_count(state)
	var cities_n: int = EstateSim.active_city_count(state)
	var ga_mult: float = float(V38StrategySim.mandate_modifiers(state).get("ga_mult", 1.0))
	return minf(0.08, 0.008 * float(maxi(0, lines_n - 6)) + 0.015 * float(maxi(0, sites_n - 2)) + 0.03 * float(maxi(0, cities_n - 1))) * ga_mult


# 备货前只估计已实现利润对应的税款，不冻结资金或消耗结转亏损。
static func expansion_tax_reserve(state: GameState) -> int:
	if state.month < 10 or state.tax_year_profit <= 0:
		return 0
	return int(_annual_tax_forecast(state, false).tax)


static func _annual_tax_forecast(state: GameState, include_current: bool) -> Dictionary:
	var elapsed_m := state.turn_index - (state.start_year - 1984) * 12 + 1 + (12 - state.month)
	var taxable := maxi(0, state.tax_year_profit)
	# 清理超过 5 年的亏损结转桶
	var final_buckets: Array = []
	for b_v in state.tax_loss_buckets:
		var bd: Dictionary = b_v as Dictionary
		var loss := int(bd.get("loss", 0))
		if state.year - int(bd.get("year", 1984)) > 5 or loss <= 0:
			continue
		var used := mini(taxable, loss)
		taxable -= used
		if loss > used:
			final_buckets.append({"year": int(bd.get("year", 1984)), "loss": loss - used})
	if state.tax_year_profit <= 0:
		if state.tax_year_profit < 0:
			final_buckets.append({"year": state.year, "loss": -state.tax_year_profit})
		return {"year": state.year, "taxable": 0, "rate": 0.0, "tax": 0, "hitech": false, "holiday": "亏损结转", "buckets": final_buckets}
	var base_rate: float = 0.33 if state.year <= 2007 else 0.25
	# 高新技术企业 15%（1991-03 起，近 12 月自研营收占比 >= 30% 且历史自研 >= 2 款；计入当月 12 月自身实绩）
	var own_12m: int = int(state.last_turn_breakdown.get("own_rev", 0)) if include_current else 0
	var tot_12m: int = int(state.month_ledger.get("sales_revenue", 0)) if include_current else 0
	var n_h: int = mini(11 if include_current else 12, state.history.size())
	for hi in range(state.history.size() - n_h, state.history.size()):
		var hrow: Dictionary = state.history[hi] as Dictionary
		own_12m += int(hrow.get("own_rev", 0))
		tot_12m += int(hrow.get("sales_revenue", 0))
	var is_hitech: bool = (state.year > 1991 or (state.year == 1991 and state.month >= 3)) and state.self_developed_product_count() >= 2 and tot_12m > 0 and float(own_12m) / float(tot_12m) >= 0.30
	var eff_rate: float = 0.15 if is_hitech else base_rate
	var holiday_lbl: String = ""
	if elapsed_m <= 36:
		eff_rate = 0.0
		holiday_lbl = "三免期免征"
	elif elapsed_m <= 72:
		eff_rate *= 0.5
		holiday_lbl = "三减半优惠"
	var tax_due: int = maxi(0, roundi(float(taxable) * eff_rate))
	return {"year": state.year, "taxable": taxable, "rate": eff_rate, "tax": tax_due, "hitech": is_hitech,
		"holiday": holiday_lbl, "exempt_months_left": maxi(0, 36 - elapsed_m), "half_months_left": maxi(0, 72 - elapsed_m),
		"buckets": final_buckets}


static func _settle_annual_income_tax(state: GameState, events: Array) -> Dictionary:
	var res_info := _annual_tax_forecast(state, true)
	state.tax_loss_buckets = res_info.buckets
	res_info.erase("buckets")
	state.tax_year_profit = 0
	state.last_income_tax_info = res_info
	var tax_due := int(res_info.tax)
	if tax_due > 0:
		state.cash -= tax_due
		state.record_ledger("income_tax", tax_due)
		var rate_pct := roundi(float(res_info.rate) * 100.0)
		var tag_s := "高新 15%" if res_info.hitech else ("33% 基准" if state.year <= 2007 else "25% 基准")
		if not String(res_info.holiday).is_empty():
			tag_s += " · " + String(res_info.holiday)
		events.append({
			"type": "income_tax",
			"room": "finance",
			"title": "%d 年度企业所得税汇算" % state.year,
			"amount": -tax_due,
			"text": "全年应税利润 %s，按 %d%%（%s）缴纳企业所得税 %s。" % [ThemeFactory.fmt_compact_money(res_info.taxable), rate_pct, tag_s, ThemeFactory.fmt_compact_money(tax_due)],
		})
	return res_info


static func advance_month(state: GameState, data: DataLoader) -> Array:
	if state.bankrupt or state.completed_43_years:
		return []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 7919 + 17

	var events: Array = []
	# 终局已结清 12 月。解锁无尽后的首次推进只办理次月开局，不重复结算或追加月报。
	if state.is_entering_endless():
		state.final_month_settled = false
		_advance_calendar(state, data, rng, events)
		PlatformBridge.update_game_rich_presence(state, data)
		return events
	var cash_before: int = state.cash
	ExecBriefSim.run_delegated(state, data, events)

	# 1. 市场销售与订单生成（含时代/情报临时景气加成）
	var war_at_sale := state.rival_price_war.duplicate()
	# 结算时商品可能退市，广告按本月参与销售的商品计费。
	var raw_ad_spend: int = MarketSim.total_monthly_ad_spend(state)
	var mkt: Dictionary = MarketSim.settle_monthly_market(state, data, rng, events)
	ProductLegacy.settle(state)
	# 交单时已入账，月报仅合并来源，避免重复收款或再扣渠道费。
	var own_sw_rev := int(mkt.get("own_sw_rev", 0)) + int(state.month_ledger.get("own_sw_order_rev", 0))
	var own_hw_rev := int(mkt.get("own_hw_rev", 0)) + int(state.month_ledger.get("own_hw_order_rev", 0))
	TradeContracts.settle(state, mkt["retail"], events)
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
	var reuse_savings := OperationsSim.settle_monthly_research(state, data, rng, events)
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
	var raw_rent: int = EstateSim.total_monthly_rent(state)
	var mgmt_b: Dictionary = TalentSim.mgmt_bonus_summary(state)
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var ops_disc: float = clampf(float(mgmt_b.get("cost_discount", 0.0)) + float(fac_b.get("fixed_cost_discount", 0.0)) + float(ProgressionSim.era_and_strategy_bonuses(state).get("ops_cost_discount", 0.0)), 0.0, 0.32)
	var payroll_disc: float = minf(0.10, ops_disc * 0.40)
	var mand_m_adv: Dictionary = V38StrategySim.mandate_modifiers(state)
	var payroll_mult_adv: float = float(mand_m_adv.get("payroll_mult", 1.0))
	var pay_info_adv: Dictionary = _effective_payroll_with_mandate(state, payroll_disc, payroll_mult_adv)
	var raw_payroll: int = int(pay_info_adv["raw_payroll"])
	var payroll: int = int(pay_info_adv["payroll"])
	var frontline_info: Dictionary = OperationsSim.frontline_staffing(state)
	var frontline_payroll: int = int(round(float(int(frontline_info.get("monthly_cost", 0))) * payroll_mult_adv))
	var frontline_hc: int = int(frontline_info.get("headcount", 0))
	var store_turnover_fee: int = EstateSim.store_turnover_rent_adjustment(state, int(mkt.get("store_retail_rev", 0)))
	var rent: int = int(round(float(raw_rent) * (1.0 - ops_disc))) + store_turnover_fee
	var ad_spend: int = int(round(float(raw_ad_spend) * (1.0 - ops_disc)))
	var cost_saved: int = (raw_payroll - int(pay_info_adv["cost_saved_base"])) + (raw_rent - (rent - store_turnover_fee)) + (raw_ad_spend - ad_spend)
	var interest: int = state.debt_interest()
	if interest > 0:
		state.serviced_principal = maxi(state.serviced_principal, state.debt)
	var in_opening_grace: bool = (state.turn_index - (state.start_year - 1984) * 12) < 6
	var overdraft_rate: float = 0.012 if in_opening_grace else 0.025
	if state.strategic_mandate == "cash_discipline":
		overdraft_rate *= 0.85
	var overdraft_fee: int = int(round(float(-state.cash) * overdraft_rate)) if state.cash < 0 else 0
	interest += overdraft_fee
	var holding_cost: int = EstateSim.monthly_holding_cost(state, data)
	var sm_var_cost: int = roundi(float(int(mkt.get("own_rev", 0))) * 0.06 + float(int(mkt.get("agency_rev", 0))) * 0.045)
	var empire_savings := 0
	if state.owned_sites.size() >= 2:
		var shared := EmpireSim.savings_for(state, data, holding_cost, rent - store_turnover_fee, ad_spend, sm_var_cost)
		holding_cost -= int(shared.maintenance)
		rent -= int(shared.rent)
		ad_spend -= int(shared.ads)
		sm_var_cost -= int(shared.sales)
		empire_savings = int(shared.total)
	var fixed_cost: int = payroll + frontline_payroll + rent + ad_spend + interest + holding_cost
	state.cash -= fixed_cost
	# v3.7 B2/B3 销售渠道变动费（自研 6% / 代理 4.5%）与扩张复杂度摩擦（G&A 上限 8%）
	var ga_rate: float = _expansion_ga_rate(state)
	var ga_cost: int = roundi(ga_rate * float(maxi(0, int(frontline_info.get("rev_avg", 0)))))
	if sm_var_cost + ga_cost > 0:
		state.cash -= (sm_var_cost + ga_cost)
		state.record_ledger("operating_expense", sm_var_cost + ga_cost)

	var raw_shield_t: int = RivalrySim.current_shield_fee(state) if state.legal_shield_active else 0
	var shield_cost: int = RivalrySim.settle_monthly_rivalry(state, rng, events, ops_disc)
	cost_saved += maxi(0, raw_shield_t - shield_cost)
	fixed_cost += shield_cost

	state.last_turn_breakdown = {
		"revenue": int(mkt.get("revenue", 0)),
		"own_rev": own_sw_rev + own_hw_rev,
		"sales_revenue": int(state.month_ledger.get("sales_revenue", 0)),
		"dist_rev": int(mkt.get("dist_rev", 0)),
		"dist_units": int(mkt.get("dist_units", 0)),
		"patent_rev": patent_rev,
		"property_rev": property_rev,
		"units": int(mkt.get("units", 0)),
		"payroll": payroll,
		"frontline_payroll": frontline_payroll,
		"frontline_hc": frontline_hc,
		"rent": rent,
		"store_turnover_fee": store_turnover_fee,
		"sm_var_cost": sm_var_cost,
		"ga_cost": ga_cost,
		"ga_rate": ga_rate,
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
	var stock_moves := StockSim.sample_stock_moves(state, data, rng)
	var save_note: String = "（管理部/设施降本省 ¥%d）" % cost_saved if cost_saved > 0 else ""
	if empire_savings > 0:
		save_note += " 商圈协同共节省 %s，已从相应费用扣减。" % ThemeFactory.fmt_compact_money(empire_savings)
	events.append({
		"type": "fixed_expense",
		"room": "finance",
		"title": "月度固定支出",
		"amount": -fixed_cost,
		"cost_saved": cost_saved,
		"text": "工资 ¥%d + 房租 ¥%d + 广宣 ¥%d + 利息/法务 ¥%d + 地产持有 ¥%d = -¥%d%s" % [payroll + frontline_payroll, rent, ad_spend, interest + shield_cost, holding_cost, fixed_cost, save_note],
	})

	# 5. 结算本月在约跨境 ODM 与政企硬件集采（必须在重置 factory_used_this_month 前执行以共享同一物理产能池）与产能复位
	V38StrategySim.settle_monthly_odm_contracts(state, data, events)
	DomesticSimExt.settle_active_tender_monthly(state)
	state.factory_used_this_month = 0
	state.outsource_used_this_month = 0
	state.outsource_used_by_foundry.clear()
	FactorySim.spawn_monthly_oem_contracts(state, data, rng)
	V38StrategySim.refresh_global_odm_offers(state, data, rng)
	MarketSim.step_category_markets(state, data, rng, events)
	MarketSim.settle_company_ad_monthly(state, events)
	TalentSim.run_auto_stabilize_if_enabled(state, events)
	TalentSim.settle_monthly_loyalty(state, rng, events)
	TalentSim.run_auto_staffing(state, data, events)
	TalentSim.tick_monthly_poach_talks(state)
	RivalAiSim.step_monthly_rivals(state, data, rng, events)
	OperationsSim.step_monthly_tech_projects(state, events)
	IndustrySim.step_monthly(state, data, rng, events)
	GlobalTradeSim.step_monthly(state, data, rng, events)
	SiliconValleySim.step_monthly_blueprints(state, data, events)
	DomesticSimExt.step_monthly_domestic(state, data, rng, events)
	CapitalShortSim.step_monthly_capital_short(state, data, rng, events)
	EndgameChronicle.step_monthly_narrative(state, events)
	# 股价必须读取本结算月经营结果；待标准授权、平台分成、海外收入及运维成本全部入账后再计算股价与年度分红。
	var sales_gp_m: int = int(state.month_ledger.get("sales_revenue", 0)) - int(state.month_ledger.get("sales_cogs", 0))
	var other_income := int(state.month_ledger.get("other_operating_rev", 0))
	var ma_income := int(state.month_ledger.get("ma_operating_income", 0))
	var product_income := maxi(0, other_income - property_rev - ma_income)
	state.last_turn_breakdown["gross_profit"] = sales_gp_m
	var standard_service := product_service_cost(state, sales_gp_m + product_income)
	var support_savings := mini(reuse_savings, floori(standard_service * 0.04))
	var network_savings := service_network_savings(state, standard_service)
	var service_cost := standard_service - support_savings - network_savings
	state.last_turn_breakdown["support_savings"] = support_savings
	if service_cost > 0:
		state.cash -= service_cost
		state.record_ledger("operating_expense", service_cost)
	state.last_turn_breakdown["service_cost"] = service_cost
	var depreciation := mini(state.service_equipment, ceili(state.service_equipment * 0.005))
	state.service_equipment -= depreciation
	state.last_turn_breakdown["equipment_depreciation"] = depreciation
	var operating_profit := sales_gp_m + other_income - fixed_cost - int(state.month_ledger.get("operating_expense", 0)) - depreciation
	var group_rate := group_admin_rate(state)
	var group_cost := roundi(maxi(0, operating_profit) * group_rate)
	state.cash -= group_cost
	state.record_ledger("operating_expense", group_cost)
	var network_investment := _renew_service_network(state, fixed_cost, operating_profit - group_cost)
	state.last_turn_breakdown["other_operating_rev"] = other_income
	state.last_turn_breakdown["operating_expense"] = int(state.month_ledger.get("operating_expense", 0))
	# v3.7 B5 应税利润月度累计与 12 月年结企业所得税
	var month_taxable_delta := operating_profit - group_cost
	state.tax_year_profit += month_taxable_delta
	var annual_tax_paid: int = 0
	if state.month == 12:
		annual_tax_paid = int(_settle_annual_income_tax(state, events).get("tax", 0))
	state.last_turn_breakdown["income_tax"] = annual_tax_paid
	StockSim.settle_stock_results(state, stock_moves, events)

	# 年度科技峰会评奖在 12 月结算末尾触发（确保 12 月上市新品也能参与当年度评奖）
	ProgressionSim.evaluate_annual_awards(state, data, events)

	# 先做本结算月资金链濒危救命与破产判定，杜绝 2026-12 资不抵债却靠 completed_43_years 蒙混通关，也根除有可变现资产直接破产
	var bk_ops_m: float = EstateSim.era_ops_mult(state.year)
	var bk_cash_base: float = 45000.0 if state.hardcore_mode else 80000.0
	var bk_liq_base: float = 25000.0 if state.hardcore_mode else 45000.0
	var bk_cash_bar: int = -int(round(bk_cash_base * bk_ops_m / 5000.0)) * 5000
	var bk_liq_bar: int = -int(round(bk_liq_base * bk_ops_m / 5000.0)) * 5000
	var fixed_c_bk: int = maxi(10000, estimate_monthly_fixed_cost(state, data))
	var liq_crisis_raw: Variant = state.get("liquidity_crisis")
	var liq_crisis: Dictionary = liq_crisis_raw as Dictionary if (liq_crisis_raw is Dictionary) else {}
	var lc_stage: int = int(liq_crisis.get("stage", 0))

	# v3.7 D2 开业前 6 月区科委创业贷保护（不触发强制清算，整局限 1 次；若老商海绝境缓冲未用且 3 万仍救不回，则直接交由绝境缓冲兜底免增死债）
	var rescue_amt: int = maxi(30000, int(round(30000.0 * bk_ops_m / 1000.0)) * 1000)
	var defer_to_comeback_grace: bool = bool(state.founder_talent().get("crisis_grace_once", false)) and not bool(state.story_flags.get("comeback_grace_used", false)) and (state.cash + rescue_amt < bk_cash_bar)
	if in_opening_grace and state.cash < bk_cash_bar and not state.startup_rescue_loan_used and state.challenge_mode != "no_loan" and not defer_to_comeback_grace:
		state.startup_rescue_loan_used = true
		state.cash += rescue_amt
		state.add_debt(rescue_amt, 0.006)
		state.record_ledger("financing_in", rescue_amt)
		state.add_chronicle("创业扶助", "开业保护期获批区科委低息创业贷 %s（月息 0.6%%）。" % ThemeFactory.fmt_compact_money(rescue_amt))
		events.append({
			"type": "startup_rescue_loan",
			"room": "finance",
			"title": "区科委创业贷护航",
			"amount": rescue_amt,
			"text": "开业前 6 个月现金告急，海淀区科委批复一次性低息创业贷 %s（月息 0.6%%），助公司渡过起步难关。" % ThemeFactory.fmt_compact_money(rescue_amt),
		})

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
		# 强制处置已尝试筹足两个月的固定开支。仍低于警戒线，说明可出售资产已用尽。
		if state.cash < bk_cash_bar:
			if not _try_comeback_crisis_grace(state, fixed_c_bk, events):
				state.bankrupt = true
				events.append({
					"type": "bankrupt",
					"room": "boss",
					"title": "资金链断裂",
					"text": "强制变卖资产后公司流动资金仍严重资不抵债（现金跌破 −%s 且可变卖资产已耗尽），中关村创业遗憾告终。" % ThemeFactory.fmt_compact_money(-bk_cash_bar),
				})
	else:
		var deficit_bk: int = maxi(0, -state.cash)
		var target_cash_bk: int = fixed_c_bk * 3
		var liq_plan: Dictionary = EstateSim.emergency_liquidation_plan(state, data, target_cash_bk, 0.80)
		var plan_proceeds: int = int(liq_plan.get("proceeds", 0))
		var bridge_cap_bk: int = EstateSim.available_bridge_loan_cap(state, data, deficit_bk, fixed_c_bk)
		var end_yr_f: int = scenario_end_year(state)
		var is_final_non_endless: bool = (state.year == end_yr_f and state.month == 12 and not state.endless_mode)
		var can_cover_crisis: bool = plan_proceeds > 0 or bridge_cap_bk > 0
		# 只计算实际可出售的头寸和物业，不把唯一总部或本公司股票当成现金。
		var can_trigger_rescue: bool = not is_final_non_endless and can_cover_crisis and liq_crisis.is_empty()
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
			if not state.pending_era_event.is_empty():
				var displaced_id: String = String(state.pending_era_event.get("id", ""))
				if not displaced_id.is_empty() and not displaced_id.begins_with("liquidity_crisis_"):
					state.triggered_event_ids.erase(displaced_id)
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
				"neutral_idx": 0 if plan_proceeds > 0 else 1,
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
		elif state.cash + plan_proceeds < bk_liq_bar:
			if int(liq_crisis.get("stage", 0)) == 1 and plan_proceeds > 0:
				EstateSim.execute_emergency_liquidation(state, data, target_cash_bk, 0.65)
			if state.cash < bk_cash_bar and not _try_comeback_crisis_grace(state, fixed_c_bk, events):
				state.bankrupt = true
				events.append({
					"type": "bankrupt",
					"room": "boss",
					"title": "资金链断裂",
					"text": "公司流动资金严重资不抵债（现金跌破 −%s 且可变卖资产仍无法覆盖缺口），中关村创业遗憾告终。" % ThemeFactory.fmt_compact_money(-bk_cash_bar),
				})
		elif plan_proceeds > 0:
			state.add_inbox_message("biz", "流动性告急", "现金击穿警戒线 · 速变卖资产止血", "现金已跌破 −%s，当前仅靠可变卖资产预计回款（%s）暂免破产清算，请立即变卖闲置物业或抛售股票回笼现金！" % [ThemeFactory.fmt_compact_money(-bk_cash_bar), ThemeFactory.fmt_compact_money(plan_proceeds)], "danger", "finance", 0, "前往筹资 →")

	# 6. 推进日期 & 先检时代大事件再检 NPC 敲门汇报（杜绝同回合两类强制弹窗叠加）
	var settled_turn: int = state.turn_index
	var settled_date := state.date_string()
	var settled_year := state.year
	ExecMeeting.settle(state, mkt)
	_advance_calendar(state, data, rng, events)
	if not state.bankrupt and not state.completed_43_years:
		BusinessStories.step(state, data, events)
	# 商业现场只在上月所有经营结算与时代事件都完成后生成；挑战剧本的结算也在这里落档。
	CommercialSim.tick_month(state, data, events)

	EstateSim.refresh_office_tier(state)
	if not state.bankrupt:
		_check_a4_hooks(state, data, events)
		ProgressionSim.check_milestones(state, data, events)
		ProgressionSim.check_protagonist_goal(state, data, events)
		if state.completed_43_years:
			var end_yr_b: int = scenario_end_year(state)
			var history_txt: String = "完整跨越 1984—2026 四十三载中国科技创业史" if (state.start_year <= 1984 and end_yr_b >= 2026) else "完成 %d—%d 时代剧本" % [state.start_year, end_yr_b]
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
	var income_tax_led: int = int(led.get("income_tax", 0))
	var non_op: int = int(led.get("non_operating", 0))
	var inv_buy: int = int(led.get("inventory_purchase", 0))
	var pilot_transfer := int(led.get("pilot_stock_transfer", 0))
	var inv_cost_end: int = state.total_inventory_cost()
	var inv_in: int = int(led.get("investing_in", 0))
	var inv_out: int = int(led.get("investing_out", 0))
	var inv_net: int = inv_in - inv_out
	var fin_in: int = int(led.get("financing_in", 0))
	var fin_out: int = int(led.get("financing_out", 0))
	var fin_net: int = fin_in - fin_out
	# other_cash_net 现在是纯残差校验项：理想值恒为 0（任何 >0 都意味着有现金变动漏记账桶）
	# 卖楼增值税单列 property_tax 桶：investing_in 记成交总额、property_tax 记税额，
	# 两者相抵后才是净回款，故残差公式里要同时减去 property_tax。
	var property_tax_led: int = int(led.get("property_tax", 0))
	var other_cash_net: int = month_cash_delta - (sales_rev + other_op_rev - fixed_cost - op_exp - income_tax_led - property_tax_led + non_op - inv_buy + inv_net + fin_net)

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
	state.last_turn_breakdown["pilot_stock_transfer"] = pilot_transfer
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
		"date": settled_date,
		"price_war": war_at_sale,
		"retail": mkt["retail"],
		"dist_units": mkt["dist_units"],
		"turn": settled_turn,
		"settled_year": settled_year,
		"revenue": int(mkt.get("revenue", 0)) + patent_rev + property_rev + ma_income,
		"units": int(mkt.get("units", 0)),
		"overflow_pct": int(mkt.get("overflow_pct", 0)),
		"payroll": payroll,
		"frontline_payroll": frontline_payroll,
		"frontline_hc": frontline_hc,
		"rent": rent,
		"store_turnover_fee": store_turnover_fee,
		"sm_var_cost": sm_var_cost,
		"ga_cost": ga_cost,
		"ga_rate": ga_rate,
		"income_tax": income_tax_led,
		"own_sw_rev": own_sw_rev,
		"own_hw_rev": own_hw_rev,
		"own_rev": own_sw_rev + own_hw_rev,
		"agency_rev": int(mkt.get("agency_rev", 0)) + int(state.month_ledger.get("agency_order_rev", 0)),
		"agency_cogs": int(led.get("agency_cogs", 0)),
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
		"service_cost": service_cost,
		"support_savings": support_savings,
		"network_savings": network_savings,
		"equipment_depreciation": depreciation,
		"renewal_cost": network_investment,
		"ma_integration_cost": int(led.get("ma_integration_cost", 0)),
		"ma_operating_cost": int(led.get("ma_operating_cost", 0)),
		"ma_operating_income": ma_income,
		"group_admin_cost": group_cost,
		"group_admin_rate": group_rate,
		"empire_savings": empire_savings,
		"non_operating": non_op,
		"inventory_purchase": inv_buy,
		"pilot_stock_transfer": pilot_transfer,
		"recent_product_sales": int(mkt.get("recent_product_sales", 0)),
		"saturated_categories": int(mkt.get("saturated_categories", 0)),
		"property_rev": property_rev,
		"inventory_cost_end": inv_cost_end,
		"investing_in": inv_in,
		"property_tax": property_tax_led,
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
	for key in ["renewal_cost", "ma_integration_cost", "ma_operating_cost", "ma_operating_income", "group_admin_cost", "network_savings"]:
		state.last_turn_breakdown[key] = summary[key]
	state.last_month_summary = summary
	state.history.append(summary)
	if state.history.size() > 120:
		state.history.remove_at(0)
	EmpireSim.settle(state, data, summary)
	V38StrategySim.step_post_summary_v38(state, summary, events)
	# 商业挑战收官使用本月最终经营净利、连盈计数与现金；早于这里会少算最后一个月。
	CommercialSim.finalize_if_needed(state, data)
	# 升级提示与当月结算后的评分使用同一窗口，含本月，尤其是最后一个十二月。
	ProgressionSim.check_grade_promotion(state, data, events)
	ProfileStore.check_achievement_hints(state, data, events)
	_build_last_auto_ops_report(state, events)
	_settle_decision_receipts(state, events)
	state.reset_month_ledger()
	RivalAiSim.publish_monthly_newspaper(state, data, mkt, events)
	PlatformBridge.update_game_rich_presence(state, data)
	return events


static func _advance_calendar(state: GameState, data: DataLoader, rng: RandomNumberGenerator, events: Array) -> void:
	if not state.bankrupt:
		state.turn_index += 1
		state.month += 1
		if state.month > 12:
			state.month = 1
			state.year += 1

	var end_yr: int = scenario_end_year(state)
	if not state.bankrupt and state.year > end_yr and not state.endless_mode:
		state.year = end_yr
		state.month = 12
		# turn_index 必须与日期一起回拨：它是「距 1984-01 的月数」口径的全局计数器，
		# 品类/功能解锁门禁、商品上市与退市月、股息年度、租约持有月数全部按它判定。
		state.turn_index = (state.year - 1984) * 12 + (state.month - 1)
		# 以本局最后一个实际月份补领，短剧本不等到自然时代结束。
		QuestSim.step_monthly_quests(state, data, events, true)
		state.completed_43_years = true
		state.final_month_settled = true
		var full_history: bool = state.start_year <= 1984 and end_yr >= 2026
		var short_scenario: bool = state.scenario_id == "1995"
		events.append({
			"type": "era_complete",
			"room": "boss",
			"title": "四十三载中关村传奇圆满收官！" if full_history else ("1995—2010 黄金年代（192 个月）圆满收官！" if short_scenario else "%d—%d 时代剧本圆满收官！" % [state.start_year, end_yr]),
			"text": "1984—2026 完整四十三载中国科技史已走完，请查收名人堂终局评价（亦可开启 %d+ 无尽经营模式）！" % (end_yr + 1) if full_history else "从 %d 到 %d 的时代经营征程已完成，请查收名人堂终局评价（亦可开启 %d+ 无尽经营模式）！" % [state.start_year, end_yr, end_yr + 1],
		})
	elif not state.bankrupt:
		if state.year == end_yr + 1 and state.month == 1 and not state.hof_43y_recorded:
			state.hof_43y_recorded = true
			events.append({
				"type": "endless_milestone",
				"room": "boss",
				"title": "迈入 %d 年，开启无尽经营！" % (end_yr + 1),
				"text": "贵公司已完成 %d 年收官，现有库存、团队和经营进度将保留。" % end_yr,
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
			if state.year == 1992:
				events.append({
					"type": "district_hotspot",
					"room": "mgmt",
					"title": "东翼·五道口科研岛通车挂牌",
					"text": "1992 年南巡春风吹拂海淀！五道口跨云大桥正式通车，东翼科研与商业储备空地陆续挂牌出让，可前往大地图拍地建楼！",
				})
			elif state.year == 2000:
				events.append({
					"type": "district_hotspot",
					"room": "mgmt",
					"title": "北翼·上地科创扩建区通车挂牌",
					"text": "2000 年跨世纪软件园开园！上地信息产业基地跨云双桥通车，科研与互联网总部储备地块分批挂牌出让！",
				})
			elif state.year == 2010:
				events.append({
					"type": "district_hotspot",
					"room": "mgmt",
					"title": "西翼·永丰智造新区通车挂牌",
					"text": "2010 年高新制造战略升级！永丰智造跨云大桥通车，大型精密工业与 AI 总部园区储备用地陆续挂牌！",
				})
			for lm in data.landmarks:
				if int(lm.get("open_year", 1984)) == state.year:
					if EstateSim.is_vacant_plot(lm):
						var r_nms: PackedStringArray = PackedStringArray()
						for rk_v in EstateSim.allowed_roles_for_landmark(lm):
							r_nms.append(String(EstateSim.ROLE_LABELS.get(String(rk_v), String(rk_v))))
						var base_p_v := EstateSim.property_quote(state, lm)
						events.append({
							"type": "landmark_opened",
							"room": "mgmt",
							"landmark_id": int(lm.get("id", -1)),
							"title": "储备空地挂牌出让",
							"text": "【%s】（%s · 拍地报价 %s）今日正式挂牌出让，可前往大地图拍地囤地或自建（可建：%s）！" % [
								String(lm.get("name", "")),
								String(lm.get("zone_label", "储备空地")),
								ThemeFactory.fmt_compact_money(base_p_v),
								"/".join(r_nms),
							],
						})
					else:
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
					"title": "%s新股挂牌" % ProgressionSim.listing_board_label(state.year, state.month),
					"text": "%s 等 %d 只科技新股今日鸣锣上市，可在【证券股市】申购交易！" % ["、".join(new_ipos.slice(0, 3)), new_ipos.size()],
				})

	if not state.completed_43_years and not state.bankrupt:
		var unlocked_items: Array = []
		var retired_names: Array = []
		var products: Array = data.catalog_products if data.catalog_events_by_month.is_empty() else data.catalog_events_by_month.get(state.turn_index, [])
		for p in products:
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


static func _build_last_auto_ops_report(state: GameState, events: Array) -> void:
	# 汇总本月真实执行的托管动作硬数字（绝不编造反事实估算），打破托管黑箱
	var rep: Dictionary = {
		"date": state.last_month_summary.get("date", state.date_string()),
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
		"staffing_count": 0,
		"staffing_cost": 0,
		"staffing_pending": 0,
		"staffing_text": "",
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
			"auto_staffing":
				rep["staffing_count"] = int(ev.get("count", 0))
				rep["staffing_cost"] = maxi(0, -int(ev.get("amount", 0)))
				rep["staffing_pending"] = int(ev.get("pending", 0))
				rep["staffing_text"] = String(ev.get("text", ""))
			"auto_raise":
				rep["raise_count"] = int(rep["raise_count"]) + int(ev.get("count", 1))
				rep["raise_add_payroll"] = int(rep["raise_add_payroll"]) + int(ev.get("add_payroll", 0))
			"auto_pricing":
				rep["pricing_count"] = int(rep["pricing_count"]) + int(ev.get("count", 1))
	rep["total_actions"] = int(rep["restock_count"]) + int(rep["orders_count"]) + int(rep["renew_count"]) + int(rep["raise_count"]) + int(rep["pricing_count"]) + int(rep["staffing_count"])
	state.last_auto_ops_report = rep


static func _settle_decision_receipts(state: GameState, events: Array) -> void:
	# 将上月玩家拍板的战略决策与本月实际结算结果配对，形成闭环回执（最多保留 3 条）
	var receipts: Array = []
	if state.pending_decisions.is_empty():
		state.last_decision_receipts = receipts
		return
	var launched_names: Dictionary = {}
	for ev_raw in events:
		if ev_raw is Dictionary and String((ev_raw as Dictionary).get("type", "")) == "research_completed":
			var pnm: String = String((ev_raw as Dictionary).get("product_name", ""))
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
				outcome = String(meta.get("summary", "决策已落地执行"))
				tone = String(meta.get("tone", "neutral"))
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
	var player_value := int(rk_info.get("player_value", player_nw))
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
			"text": "%s 企业估值达 %s，力压【%s】首次登顶中关村科技企业财富榜第 1 名！" % [state.company_name, ThemeFactory.fmt_compact_money(player_value), runner_up],
		})
		state.add_chronicle("登顶中关村", "公司估值达 %s，力压【%s】首次登顶中关村财富榜第 1 名！" % [ThemeFactory.fmt_compact_money(player_value), runner_up])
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
				"text": "历史性时刻！%s 企业估值达 %s，正式反超曾长期霸榜中关村第 1 的巨头【%s】！" % [state.company_name, ThemeFactory.fmt_compact_money(player_value), rv_nm],
			})
			state.add_chronicle("反超巨头", "公司估值达 %s，首次反超曾长期领跑中关村的巨头【%s】！" % [ThemeFactory.fmt_compact_money(player_value), rv_nm])
			break
