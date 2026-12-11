class_name TurnEngine
extends RefCounted


static func create_new_game(
	data: DataLoader,
	protagonist_id: String = "speculator",
	company_name: String = "华德科技公司",
	seed_val: int = 19840101,
	starter_landmark_id: int = 1
) -> GameState:
	var st: GameState = GameState.new()
	st.rng_seed = seed_val
	st.company_name = company_name.strip_edges() if not company_name.strip_edges().is_empty() else "华德科技公司"
	var p: Dictionary = data.protagonists_by_id.get(protagonist_id, data.protagonists[0] if not data.protagonists.is_empty() else {})
	st.protagonist_id = String(p.get("id", protagonist_id))
	st.protagonist_title = String(p.get("title", "中关村创业者"))
	st.cash = int(p.get("cash", 100000))
	st.debt = int(p.get("debt", 0))
	st.debt_monthly_rate = float(p.get("debt_monthly_rate", 0.0))
	st.reputation = int(p.get("reputation", 14))
	st.rd_bonus = float(p.get("rd_bonus", 0.0))
	st.sales_bonus = float(p.get("sales_bonus", 0.0))
	st.peak_net_worth = st.cash - st.debt
	st.debt_cycle_peak = st.debt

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
		# 后期新锐巨头（found_year > 1984）按创立年代经济体量起步，避免 2010s-2020s 独角兽沦为末位小厂
		var scaled_rc: int = base_rc if fy <= 1984 else int(round(float(base_rc) * EstateSim.era_economy_mult(fy) * 1.6 / 10000.0)) * 10000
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
	FactorySim.spawn_monthly_oem_contracts(st, data, init_rng)
	st.reset_month_ledger()
	st.add_chronicle("创业启航", "以【%s】身世创立%s，正式踏入 1984 中关村电子一条街！" % [st.protagonist_title, st.company_name])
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

	# 3. 科创股市波动与年终分红
	StockSim.settle_monthly_stocks(state, data, rng, events)

	# 4. 固定运营支出（工资 + 写字楼月租 + 产品广告费 + 债务利息 + 法务防火墙；管理部与设施折减租金/广宣与部分薪酬杂费）
	var raw_payroll: int = TalentSim.total_monthly_payroll(state)
	var raw_rent: int = EstateSim.total_monthly_rent(state)
	var raw_ad_spend: int = MarketSim.total_monthly_ad_spend(state)
	var mgmt_b: Dictionary = TalentSim.mgmt_bonus_summary(state)
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var ops_disc: float = clampf(float(mgmt_b.get("cost_discount", 0.0)) + float(fac_b.get("fixed_cost_discount", 0.0)), 0.0, 0.28)
	var payroll_disc: float = minf(0.10, ops_disc * 0.40)
	var payroll: int = int(round(float(raw_payroll) * (1.0 - payroll_disc)))
	var rent: int = int(round(float(raw_rent) * (1.0 - ops_disc)))
	var ad_spend: int = int(round(float(raw_ad_spend) * (1.0 - ops_disc)))
	var cost_saved: int = (raw_payroll - payroll) + (raw_rent - rent) + (raw_ad_spend - ad_spend)
	var interest: int = int(round(float(state.debt) * state.debt_monthly_rate)) if state.debt > 0 else 0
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
	# 年度科技峰会评奖在 12 月结算末尾触发（确保 12 月上市新品也能参与当年度评奖）
	ProgressionSim.evaluate_annual_awards(state, data, events)

	# 先做本结算月资金链破产判定，杜绝 2026-12 资不抵债却靠 completed_43_years 蒙混通关
	var bk_ops_m: float = EstateSim.era_ops_mult(state.year)
	var bk_cash_bar: int = -int(round(200000.0 * bk_ops_m / 10000.0)) * 10000
	var bk_liq_bar: int = -int(round(100000.0 * bk_ops_m / 10000.0)) * 10000
	if state.cash < bk_cash_bar and (state.cash + state.stock_portfolio_value()) < bk_liq_bar:
		state.bankrupt = true
		events.append({
			"type": "bankrupt",
			"room": "boss",
			"title": "资金链断裂",
			"text": "公司流动资金严重资不抵债（现金跌破 −%s 且股票可变现市值无法覆盖缺口），中关村创业遗憾告终。" % ThemeFactory.fmt_compact_money(-bk_cash_bar),
		})

	# 6. 推进日期 & 先检时代大事件再检 NPC 敲门汇报（杜绝同回合两类强制弹窗叠加）
	var settled_turn: int = state.turn_index
	if not state.bankrupt:
		state.turn_index += 1
		state.month += 1
		if state.month > 12:
			state.month = 1
			state.year += 1

	if not state.bankrupt and state.year > 2026:
		state.year = 2026
		state.month = 12
		state.completed_43_years = true
		events.append({
			"type": "era_complete",
			"room": "boss",
			"title": "四十三载中关村传奇圆满收官！",
			"text": "1984—2026 完整四十三载中国科技史已走完，请查收名人堂终局评价！",
		})
	elif not state.bankrupt:
		MarketSim.sync_product_lifecycle_flags(state, data)
		ProgressionSim.check_era_events(state, data, events)
		ProgressionSim.sync_feature_unlocks(state, events)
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
			if int(p.get("release_month", -1)) == state.turn_index:
				unlocked_items.append(p)
			elif int(p.get("retire_month", -1)) == state.turn_index:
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
		ProgressionSim.check_milestones(state, data, events)
		if state.completed_43_years:
			state.add_chronicle("传奇收官", "完整跨越 1984—2026 四十三载中国科技创业史，公司净资产达 %s！" % ThemeFactory.fmt_compact_money(state.net_worth(data)))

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
	state.reset_month_ledger()
	RivalAiSim.publish_monthly_newspaper(state, data, mkt, events)
	return events
