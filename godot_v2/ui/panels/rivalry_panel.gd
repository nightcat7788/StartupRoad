class_name RivalryPanel
extends RefCounted

# 商业情报 (SPY)、法务外交 (LAW) 与战略并购 (M&A) 商战中心面板


static func ma_cash_risk_info(state: GameState, price: int, data: DataLoader = null) -> Dictionary:
	var monthly_fixed: int = TalentSim.total_monthly_payroll(state) + EstateSim.total_monthly_rent(state) + MarketSim.total_monthly_ad_spend(state)
	if state.debt > 0:
		monthly_fixed += int(round(float(state.debt) * state.debt_monthly_rate))
	if state.legal_shield_active:
		monthly_fixed += RivalrySim.current_shield_fee(state)
	if data != null:
		monthly_fixed += EstateSim.monthly_holding_cost(state, data)
	var remaining: int = state.cash - maxi(0, price)
	var spend_ratio: float = float(maxi(0, price)) / float(maxi(1, state.cash))
	var remaining_ratio: float = float(maxi(0, remaining)) / float(maxi(1, state.cash))
	var risky: bool = state.cash <= 0 or spend_ratio > 0.40 or remaining < monthly_fixed * 6
	return {
		"remaining": remaining,
		"remaining_ratio": remaining_ratio,
		"monthly_fixed": monthly_fixed,
		"risky": risky,
	}


static func render(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	on_visit_rival: Callable = Callable(),
	rivalry_tab: int = 0,
	on_tab: Callable = Callable()
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 3571 + state.spy_ops_done * 97 + state.lawsuits_won * 53

	var law_open: bool = ProgressionSim.is_unlocked(state, "espionage_law")
	var ma_open: bool = RivalrySim.can_acquire_rivals(state)
	var eff_tab: int = 0 if (rivalry_tab == 2 and not ma_open) else rivalry_tab
	var active_rvs: Array = RivalAiSim.active_rivals(state)
	var active_rv_cnt: int = active_rvs.size()
	var ma_done: int = state.ma_deals_done

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	if law_open:
		krow.add_child(UiWidgets.make_kpi_tile("法务防火墙", "已开启 (防窃密)" if state.legal_shield_active else "未开启", ThemeFactory.COL_GREEN_DARK if state.legal_shield_active else ThemeFactory.COL_MUTED))
		krow.add_child(UiWidgets.make_kpi_tile("待处理诉讼", "%d 起案件" % state.active_lawsuits.size(), ThemeFactory.COL_RED_DARK if not state.active_lawsuits.is_empty() else ThemeFactory.COL_TEXT))
	krow.add_child(UiWidgets.make_kpi_tile("累计情报行动", "%d 次" % state.spy_ops_done, ThemeFactory.COL_PURPLE))
	var rv_kpi_val: String = ("%d 家 · 已并购 %d" % [active_rv_cnt, ma_done]) if ma_done > 0 else ("%d 家" % active_rv_cnt)
	krow.add_child(UiWidgets.make_kpi_tile("活跃中关村友商", rv_kpi_val, ThemeFactory.COL_AMBER_HOVER))

	# 顶部页签分流胶囊（仅展示已解锁模块：情报商战 / 外交法务 / 已解锁时展示战略并购 M&A）
	var tab_bar: PanelContainer = PanelContainer.new()
	tab_bar.add_theme_stylebox_override("panel", ThemeFactory.make_tab_track_box())
	box.add_child(tab_bar)
	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 6)
	tab_bar.add_child(thb)
	var tabs_r: Array = [
		{"idx": 0, "lbl": "商业情报与商战 (SPY)"},
		{"idx": 1, "lbl": ("友商外交与法务 (%d家 · %d案)" % [active_rv_cnt, state.active_lawsuits.size()]) if law_open else ("友商外交 (%d家)" % active_rv_cnt)},
	]
	if ma_open:
		var ma_tab_lbl: String = ("战略并购 M&A (已收%d家)" % ma_done) if ma_done > 0 else "战略并购 (M&A)"
		tabs_r.append({"idx": 2, "lbl": ma_tab_lbl})
	for td in tabs_r:
		var tb: Button = Button.new()
		tb.text = String(td["lbl"])
		var tidx: int = int(td["idx"])
		ThemeFactory.style_pill_tab(tb, eff_tab == tidx, Color("#B45309"))
		tb.pressed.connect(func() -> void:
			if on_tab.is_valid():
				on_tab.call(tidx)
		)
		thb.add_child(tb)

	if eff_tab == 0:
		_render_spy_tab(box, state, data, on_action, rng, law_open)
		return
	if eff_tab == 2:
		_render_ma_tab(box, state, data, on_action, active_rvs)
		return
	_render_diplomacy_law_tab(box, state, on_action, on_visit_rival, rng, law_open, active_rvs)


static func _render_spy_tab(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	rng: RandomNumberGenerator,
	law_open: bool
) -> void:
	if law_open:
		var sh_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if state.legal_shield_active else ThemeFactory.COL_BORDER, ThemeFactory.COL_GREEN_SOFT if state.legal_shield_active else ThemeFactory.COL_SURFACE)
		box.add_child(sh_card)
		var shb: HBoxContainer = HBoxContainer.new()
		shb.add_theme_constant_override("separation", 12)
		sh_card.add_child(shb)
		var sh_fee: int = RivalrySim.current_shield_fee(state)
		var shl: Label = UiWidgets.make_label("企业反间谍与知识产权防火墙（当季月费 %s）：拦截敌对窃密反获赔偿、诉讼胜率 +18%%" % ThemeFactory.fmt_money(sh_fee), 13, ThemeFactory.COL_TEXT, true)
		shl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shb.add_child(shl)
		var b_sh: Button = Button.new()
		b_sh.text = "关闭防火墙" if state.legal_shield_active else "开启防火墙"
		if state.legal_shield_active:
			ThemeFactory.style_ghost_button(b_sh, ThemeFactory.COL_RED_DARK)
		else:
			ThemeFactory.style_accent_button(b_sh, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
		b_sh.pressed.connect(func() -> void: on_action.call(RivalrySim.toggle_legal_shield(state), "click"))
		shb.add_child(b_sh)

	# 中后期战略玩法：行业技术标准峰会与生态联盟（1995 年或 IPO 后可见）
	var sm_info: Dictionary = RivalrySim.industry_summit_info(state)
	if bool(sm_info["unlocked"]):
		var sm_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if bool(sm_info["can_host"]) else ThemeFactory.COL_BORDER, Color("#FFF9EB") if bool(sm_info["can_host"]) else ThemeFactory.COL_SURFACE)
		box.add_child(sm_card)
		var sm_hb: HBoxContainer = HBoxContainer.new()
		sm_hb.add_theme_constant_override("separation", 12)
		sm_card.add_child(sm_hb)
		var sm_vb: VBoxContainer = VBoxContainer.new()
		sm_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sm_vb.add_theme_constant_override("separation", 3)
		sm_hb.add_child(sm_vb)
		var sm_hosted: int = int(sm_info["hosted_count"])
		sm_vb.add_child(UiWidgets.make_label("行业技术标准峰会与生态联盟（已主办 %d 届 · 年度战略）" % sm_hosted, 13, ThemeFactory.COL_AMBER_HOVER, true))
		var sm_desc: Label = UiWidgets.make_label("经费 %s（预计回收生态会费 %s）：永久研发 +3%%、全线销量 +2.5%%、3月热销 +20%%、声望 +8、全员忠诚 +6！" % [
			ThemeFactory.fmt_compact_money(int(sm_info["cost"])),
			ThemeFactory.fmt_compact_money(int(sm_info["est_dues"])),
		], 11, ThemeFactory.COL_TEXT_SUB)
		sm_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sm_vb.add_child(sm_desc)
		var b_sm: Button = Button.new()
		b_sm.custom_minimum_size = Vector2(148, 32)
		if bool(sm_info["can_host"]):
			b_sm.text = "主办生态标准峰会"
			ThemeFactory.style_accent_button(b_sm, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 8)
			b_sm.pressed.connect(func() -> void: on_action.call(RivalrySim.host_industry_summit(state), "milestone"))
		else:
			b_sm.text = String(sm_info["reason"]).left(14)
			b_sm.tooltip_text = String(sm_info["reason"])
			b_sm.disabled = true
			ThemeFactory.style_ghost_button(b_sm, ThemeFactory.COL_MUTED, 8)
		sm_hb.add_child(b_sm)

	box.add_child(UiWidgets.make_section_header("商业情报与商战行动（SPY）", "善用市场刺探掌握风口；1987年版权暗战开启后可启用技术逆向与猎头渗透"))
	var ops_row: HBoxContainer = HBoxContainer.new()
	ops_row.add_theme_constant_override("separation", 12)
	box.add_child(ops_row)

	var c_mi: int = RivalrySim.spy_op_cost(state, "market_intel")
	var c_te: int = RivalrySim.spy_op_cost(state, "tech_espionage")
	var c_pi: int = RivalrySim.spy_op_cost(state, "poach_infiltrate")
	var spy_defs: Array = [
		{"id": "market_intel", "title": "市场景气刺探", "cost_val": c_mi, "cost": ThemeFactory.fmt_money(c_mi), "risk": "合法 · 零风险", "desc": "探明下季热门科技赛道，同步拉升相关板块与己方 3 个月渠道销量 +14%。", "btn": "执行市场刺探", "col": ThemeFactory.COL_PRIMARY},
	]
	if law_open:
		spy_defs.append({"id": "tech_espionage", "title": "技术逆向情报", "cost_val": c_te, "cost": ThemeFactory.fmt_money(c_te), "risk": "中风险 · 进度+28%", "desc": "为主力在研项目注入架构参考，进度立刻 +28%（低概率暴露引发声望与诉讼风险）。", "btn": "执行技术刺探", "col": ThemeFactory.COL_PURPLE})
		spy_defs.append({"id": "poach_infiltrate", "title": "友商高管渗透", "cost_val": c_pi, "cost": ThemeFactory.fmt_money(c_pi), "risk": "低风险 · 动心+35/5折", "desc": "私下接洽友商核心高管，直赠 +35% 跳槽动心度、违约金打 5 折、签约把握 +15% 并免声望门槛！", "btn": "执行猎头渗透", "col": ThemeFactory.COL_AMBER_HOVER})
	for sd in spy_defs:
		var sc: PanelContainer = UiWidgets.make_card(sd["col"], ThemeFactory.COL_SURFACE)
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ops_row.add_child(sc)
		var sv: VBoxContainer = VBoxContainer.new()
		sv.add_theme_constant_override("separation", 8)
		sc.add_child(sv)
		var th: HBoxContainer = HBoxContainer.new()
		sv.add_child(th)
		var tl: Label = UiWidgets.make_label(String(sd["title"]), 15, ThemeFactory.COL_TEXT, true)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(tl)
		th.add_child(UiWidgets.make_badge(String(sd["cost"]), ThemeFactory.COL_SURFACE_SOFT, sd["col"]))
		var r_badge: PanelContainer = UiWidgets.make_badge(String(sd["risk"]), (sd["col"] as Color).lightened(0.86), sd["col"])
		r_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		sv.add_child(r_badge)
		var dl: Label = UiWidgets.make_label(String(sd["desc"]), 12, ThemeFactory.COL_MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sv.add_child(dl)
		var sb: Button = Button.new()
		sb.text = String(sd["btn"])
		sb.custom_minimum_size = Vector2(0, 36)
		ThemeFactory.style_role_button(sb, "navy")
		var cost_v: int = int(sd["cost_val"])
		UiWidgets.apply_affordability(sb, state.cash, cost_v)
		var op_id: String = String(sd["id"])
		sb.pressed.connect(func() -> void: on_action.call(RivalrySim.run_spy_operation(state, data, op_id, rng), "alert"))
		sv.add_child(sb)

	# 机密情报简报栏（深底精致密报风格）
	box.add_child(UiWidgets.make_section_header("机密情报简报", "近期情报行动回传与竞争动向摘要"))
	if state.intel_reports.is_empty():
		var emp_i: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
		box.add_child(emp_i)
		emp_i.add_child(UiWidgets.make_label("暂无回传密报。点击上方「执行市场刺探」即可获知下季领涨赛道并激活 3 个月全渠道销量增益。", 12, ThemeFactory.COL_MUTED))
	else:
		for i in range(mini(4, state.intel_reports.size())):
			var rep: Dictionary = state.intel_reports[i]
			var rc: PanelContainer = PanelContainer.new()
			rc.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#1C2421"), ThemeFactory.COL_HUD_GOLD_BORDER, 10, 1, 14, 9, 4))
			box.add_child(rc)
			var rh_i: HBoxContainer = HBoxContainer.new()
			rh_i.add_theme_constant_override("separation", 10)
			rc.add_child(rh_i)
			rh_i.add_child(UiWidgets.make_badge(String(rep["kind"]), Color(0.85, 0.61, 0.17, 0.25), ThemeFactory.COL_GOLD_LIGHT))
			var rl_i: Label = UiWidgets.make_label(String(rep["text"]), 12, Color("#F1F5F9"))
			rl_i.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rl_i.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rh_i.add_child(rl_i)


static func _render_diplomacy_law_tab(
	box: VBoxContainer,
	state: GameState,
	on_action: Callable,
	on_visit_rival: Callable,
	rng: RandomNumberGenerator,
	law_open: bool,
	active_rvs: Array
) -> void:
	if law_open:
		box.add_child(UiWidgets.make_section_header("海淀法院 · 知识产权与商战诉讼（LAW）", "高分自研产品若遭友商山寨可起诉索赔；若收到传票请在期限内应诉"))
		if state.active_lawsuits.is_empty():
			var lc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
			box.add_child(lc)
			lc.add_child(UiWidgets.make_label("当前无待决法律纠纷。研发出 72 分以上爆款产品后，如遇友商盗版侵权可在此发起维权索赔。", 12, ThemeFactory.COL_MUTED))
		else:
			for lw in state.active_lawsuits:
				var lwid: int = int(lw["id"])
				var is_pl: bool = String(lw["kind"]) == "plaintiff"
				var lc2: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if is_pl else ThemeFactory.COL_RED, ThemeFactory.COL_AMBER_SOFT if is_pl else ThemeFactory.COL_RED_SOFT)
				box.add_child(lc2)
				var lhb: HBoxContainer = HBoxContainer.new()
				lhb.add_theme_constant_override("separation", 10)
				lc2.add_child(lhb)
				var lvb: VBoxContainer = VBoxContainer.new()
				lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lhb.add_child(lvb)
				lvb.add_child(UiWidgets.make_label("%s · 对手：%s · 标的 %s（剩 %d 月）" % ["维权起诉" if is_pl else "应诉抗辩", String(lw["opponent"]), ThemeFactory.fmt_money(int(lw["claim_amount"])), int(lw["months_left"])], 14, ThemeFactory.COL_TEXT, true))
				var est_law: Dictionary = RivalrySim.estimate_lawsuit_outcome(state, int(lw["claim_amount"]))
				var law_fee: int = int(est_law["lawyer_fee"])
				var settle_amt: int = int(round(float(int(lw["claim_amount"])) * (0.48 if is_pl else 0.55)))
				lvb.add_child(UiWidgets.make_label("案由：%s · 预估开庭胜率 %d%%" % [String(lw["reason"]), int(est_law["win_pct"])], 12, ThemeFactory.COL_TEXT_SUB))

				var b_lit: Button = Button.new()
				b_lit.text = "律师开庭 (%s·胜%d%%)" % [ThemeFactory.fmt_compact_money(law_fee), int(est_law["win_pct"])]
				ThemeFactory.style_accent_button(b_lit, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
				UiWidgets.apply_affordability(b_lit, state.cash, law_fee)
				b_lit.pressed.connect(func() -> void: on_action.call(RivalrySim.resolve_lawsuit(state, lwid, "litigate", rng), "fanfare"))
				lhb.add_child(b_lit)

				var b_set: Button = Button.new()
				b_set.text = ("和解获%s" if is_pl else "和解赔%s") % ThemeFactory.fmt_compact_money(settle_amt)
				ThemeFactory.style_ghost_button(b_set, ThemeFactory.COL_AMBER_HOVER)
				b_set.pressed.connect(func() -> void: on_action.call(RivalrySim.resolve_lawsuit(state, lwid, "settle", rng), "cash"))
				lhb.add_child(b_set)

	var top_dip: Array = active_rvs.duplicate()
	box.add_child(UiWidgets.make_section_header("中关村头部友商掌门外交（当前活跃 %d 家）" % top_dip.size(), "举办茶话会结盟可打通渠道联促与合法专利授权，避免敌对偷袭；已并购友商自动移出竞争名单"))
	var dip_grid: GridContainer = GridContainer.new()
	dip_grid.columns = 2
	dip_grid.add_theme_constant_override("h_separation", 10)
	dip_grid.add_theme_constant_override("v_separation", 8)
	box.add_child(dip_grid)
	top_dip.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("cash", 0)) > int(b.get("cash", 0)))
	for ri in range(mini(8, top_dip.size())):
		var rv: Dictionary = top_dip[ri]
		var rvid: int = int(rv.get("id", -1))
		var rel: int = int(rv.get("relation", 0))
		var rel_lbl: String = RivalrySim.relation_label(rel)
		var rel_col: Color = ThemeFactory.COL_GREEN_DARK if rel >= 15 else (ThemeFactory.COL_RED_DARK if rel <= -10 else ThemeFactory.COL_MUTED)
		var dc: PanelContainer = UiWidgets.make_card(rel_col, ThemeFactory.COL_SURFACE)
		dc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dip_grid.add_child(dc)
		var dh: HBoxContainer = HBoxContainer.new()
		dh.add_theme_constant_override("separation", 8)
		dc.add_child(dh)
		var dv: VBoxContainer = VBoxContainer.new()
		dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dv.add_theme_constant_override("separation", 2)
		dh.add_child(dv)
		var nt: HBoxContainer = HBoxContainer.new()
		nt.add_theme_constant_override("separation", 6)
		dv.add_child(nt)
		nt.add_child(UiWidgets.make_label(String(rv.get("name", "")), 13, ThemeFactory.COL_TEXT, true))
		nt.add_child(UiWidgets.make_badge(String(rv.get("style", "稳健型")), ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB))
		var rsign_u: String = "+" if rel > 0 else ("−" if rel < 0 else "")
		dv.add_child(UiWidgets.make_label("现金 %s · 关系 %s%d（%s）" % [ThemeFactory.fmt_compact_money(int(rv.get("cash", 0))), rsign_u, absi(rel), rel_lbl], 11, rel_col, true))
		var b_bf: Button = Button.new()
		b_bf.text = "登门谈判 →"
		ThemeFactory.style_accent_button(b_bf, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
		b_bf.pressed.connect(func() -> void:
			if on_visit_rival.is_valid():
				on_visit_rival.call(rvid)
			else:
				on_action.call(RivalrySim.befriend_rival(state, rvid), "fanfare")
		)
		dh.add_child(b_bf)

	_append_acquired_recap(box, state)


static func _render_ma_tab(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	active_rvs: Array
) -> void:
	var fin_hint: String = "已 IPO：可用「60%现金 + 40%并购贷」杠杆并购" if state.ipo_completed else "完成 IPO 后将额外解锁「60%现金 + 40%并购贷」杠杆并购"
	box.add_child(UiWidgets.make_section_header(
		"中关村战略并购与资产整合（M&A · 已完成 %d 宗）" % state.ma_deals_done,
		"整体收购友商公司可接收地标、研发提速与传奇名将 · 若只需代理或单独收购某款友商新品，请前往【卖场 → 友商新品】或【掌门外交】 · %s" % fin_hint
	))

	var previews: Array = []
	for rv in active_rvs:
		var rvid: int = int(rv.get("id", -1))
		if RivalrySim.is_rival_acquired(state, rvid):
			continue
		var pv: Dictionary = RivalrySim.ma_buyout_preview(state, data, rvid)
		if bool(pv.get("ok", false)):
			previews.append(pv)
	previews.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("buyout_price", 0)) < int(b.get("buyout_price", 0))
	)

	if previews.is_empty():
		var emp_ma: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_AMBER_SOFT)
		box.add_child(emp_ma)
		emp_ma.add_child(UiWidgets.make_label("当前中关村已无待并购的活跃友商，贵司已一统江湖！", 13, ThemeFactory.COL_TEXT, true))
	else:
		var grid: GridContainer = GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		box.add_child(grid)

		for pv in previews:
			var rvid: int = int(pv["rival_id"])
			var price: int = int(pv["buyout_price"])
			var prem: float = float(pv.get("premium", 1.35))
			var tier_lbl: String = String(pv.get("tier_label", "公允溢价"))
			var prem_col: Color = ThemeFactory.COL_GREEN_DARK if prem <= 1.20 else (ThemeFactory.COL_RED_DARK if prem >= 1.50 else ThemeFactory.COL_AMBER_HOVER)

			var mc: PanelContainer = UiWidgets.make_card(prem_col, ThemeFactory.COL_SURFACE)
			mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(mc)
			var mv: VBoxContainer = VBoxContainer.new()
			mv.add_theme_constant_override("separation", 6)
			mc.add_child(mv)

			var hdr: HBoxContainer = HBoxContainer.new()
			hdr.add_theme_constant_override("separation", 6)
			mv.add_child(hdr)
			var nm_l: Label = UiWidgets.make_label(String(pv["rival_name"]), 14, ThemeFactory.COL_TEXT, true)
			nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hdr.add_child(nm_l)
			hdr.add_child(UiWidgets.make_badge(tier_lbl, prem_col.lightened(0.86), prem_col))

			mv.add_child(UiWidgets.make_label(
				"掌门：%s · 收购总价 %s（基准估值 %s）" % [
					String(pv.get("ceo_name", "掌门")),
					ThemeFactory.fmt_compact_money(price),
					ThemeFactory.fmt_compact_money(int(pv.get("valuation", price))),
				],
				12, ThemeFactory.COL_TEXT_SUB, true
			))

			var site_names: PackedStringArray = PackedStringArray()
			for sp in pv.get("sites", []):
				site_names.append(String(sp.get("name", "写字楼")))
			var site_txt: String = "、".join(site_names) if not site_names.is_empty() else "对方暂无可移交地标"

			var leg_names: PackedStringArray = PackedStringArray()
			for lg in pv.get("legends", []):
				leg_names.append(String(lg.get("name", "")))
			var leg_txt: String = "、".join(leg_names) if not leg_names.is_empty() else "无待整合传奇名将"
			var rd_pct: int = int(round(float(pv.get("rd_boost", 0.02)) * 100.0))

			var gain_l: Label = UiWidgets.make_label(
				"接收资产：%s\n技术专利：全局研发提速 +%d%% · 团队整合：%s" % [site_txt, rd_pct, leg_txt],
				11, ThemeFactory.COL_MUTED
			)
			gain_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			mv.add_child(gain_l)

			var risk: Dictionary = ma_cash_risk_info(state, price, data)
			var is_risky: bool = bool(risk.get("risky", false))
			var risk_txt: String = "全现金并购后剩余现金 %s（占当前 %d%%）" % [
				ThemeFactory.fmt_compact_money(int(risk["remaining"])), int(round(float(risk["remaining_ratio"]) * 100.0))
			]
			if is_risky:
				risk_txt += " · 高风险：支出超 40% 或不足 6 个月固定成本"
			var risk_l: Label = UiWidgets.make_label(risk_txt, 11, ThemeFactory.COL_RED_DARK if is_risky else ThemeFactory.COL_GREEN_DARK, is_risky)
			risk_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			risk_l.tooltip_text = "现金安全线：并购支出不超过当前现金 40%%，且剩余现金至少覆盖 6 个月固定成本（当前估算 %s/月）" % ThemeFactory.fmt_compact_money(int(risk["monthly_fixed"]))
			mv.add_child(risk_l)

			var btn_row: HBoxContainer = HBoxContainer.new()
			btn_row.add_theme_constant_override("separation", 8)
			mv.add_child(btn_row)

			var b_cash: Button = Button.new()
			b_cash.text = "全现金并购 (%s)" % ThemeFactory.fmt_compact_money(price)
			b_cash.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_cash.custom_minimum_size = Vector2(0, 32)
			ThemeFactory.style_accent_button(b_cash, ThemeFactory.COL_GOLD, ThemeFactory.COL_GOLD_LIGHT, Color("#17201C"), 8)
			UiWidgets.apply_affordability(b_cash, state.cash, price)
			b_cash.pressed.connect(func() -> void:
				on_action.call(RivalrySim.acquire_rival(state, data, rvid, false), "fanfare")
			)
			btn_row.add_child(b_cash)

			if bool(pv.get("can_finance", false)):
				var f_cash: int = int(pv.get("finance_cash", price))
				var f_loan: int = int(pv.get("finance_loan", 0))
				var b_fin: Button = Button.new()
				b_fin.text = "60%%现金+并购贷 (%s)" % ThemeFactory.fmt_compact_money(f_cash)
				b_fin.tooltip_text = "IPO 上市公司专属杠杆：首付现金 %s + 并购贷 %s" % [ThemeFactory.fmt_money(f_cash), ThemeFactory.fmt_money(f_loan)]
				b_fin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_fin.custom_minimum_size = Vector2(0, 32)
				ThemeFactory.style_accent_button(b_fin, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
				UiWidgets.apply_affordability(b_fin, state.cash, f_cash)
				b_fin.pressed.connect(func() -> void:
					on_action.call(RivalrySim.acquire_rival(state, data, rvid, true), "fanfare")
				)
				btn_row.add_child(b_fin)

	_append_acquired_recap(box, state)


static func _append_acquired_recap(box: VBoxContainer, state: GameState) -> void:
	if state.acquired_rival_ids.is_empty():
		return
	var acq_names: PackedStringArray = PackedStringArray()
	for rv in state.rivals:
		if RivalrySim.is_rival_acquired(state, int(rv.get("id", -1))):
			acq_names.append(String(rv.get("name", "友商")))
	if acq_names.is_empty():
		return
	var ac: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_SOFT)
	box.add_child(ac)
	var ah: HBoxContainer = HBoxContainer.new()
	ah.add_theme_constant_override("separation", 8)
	ac.add_child(ah)
	ah.add_child(UiWidgets.make_badge("已并入旗下 (%d家)" % acq_names.size(), Color(0.85, 0.61, 0.17, 0.22), ThemeFactory.COL_AMBER_HOVER))
	var al: Label = UiWidgets.make_label(" · ".join(acq_names), 12, ThemeFactory.COL_TEXT_SUB, true)
	al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ah.add_child(al)
