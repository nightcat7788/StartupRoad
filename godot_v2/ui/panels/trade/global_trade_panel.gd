class_name GlobalTradePanel
extends RefCounted

# 全球贸易调度台外壳：风向/汇率/净利水位顶条 + 3 档托管菜单 + 4 页签路由（全合法零走私）


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	active_tab: int,
	sel_prod_id: int,
	sel_node_id: String,
	sel_qty: int,
	on_tab: Callable,
	on_pick_prod: Callable,
	on_pick_node: Callable,
	on_set_qty: Callable,
	on_notify: Callable,
	on_open_panel: Callable
) -> void:
	if state == null:
		return
	GlobalTradeSim.ensure_nodes(state)

	# 1. 顶部总览条：风向/汇率 + 全司出口净利水位 + 外贸资质 + 3 档智能托管
	var top_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_IN_TRANSIT, ThemeFactory.COL_SURFACE_RAISED)
	body.add_child(top_card)
	var tv: VBoxContainer = VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	top_card.add_child(tv)

	var top_row: HFlowContainer = HFlowContainer.new()
	top_row.add_theme_constant_override("h_separation", 8)
	top_row.add_theme_constant_override("v_separation", 6)
	tv.add_child(top_row)

	var open_n: int = GlobalTradeSim.export_open_count(state)
	var in_tr: int = state.trade_batches.size()
	var fx_r: float = GlobalTradeSim.usd_cny_rate(state.year)
	var lic: String = GlobalTradeSim.effective_export_license(state)
	var lic_lbl: String = "未开放出口(1994+)" if state.year < 1994 else ("自营进出口(0%佣金)" if lic == "self" else "外贸代理出口(8%佣金)")
	top_row.add_child(UiWidgets.make_badge("已通出口 %d / 6 节点" % open_n, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))
	top_row.add_child(UiWidgets.make_badge("在途批次 %d" % in_tr, ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_IN_TRANSIT))
	top_row.add_child(UiWidgets.make_badge("1 USD ≈ ¥%.2f" % fx_r, ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_TEXT_SUB))
	top_row.add_child(UiWidgets.make_badge(lic_lbl, ThemeFactory.COL_GREEN_SOFT if lic == "self" else ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GREEN_DARK if lic == "self" else ThemeFactory.COL_AMBER))

	# 1999-2004-06 自营进出口权申领按钮
	if state.year >= 1999 and lic == "proxy":
		var lic_cost: int = int(round(float(GlobalTradeSim.SELF_EXPORT_LICENSE_BASE_COST) * EstateSim.era_ops_mult(state.year) / 1000.0)) * 1000
		var b_lic: Button = Button.new()
		b_lic.text = "申领自营出口权 (%s)" % ThemeFactory.fmt_compact_money(lic_cost)
		b_lic.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(32))
		b_lic.mouse_filter = Control.MOUSE_FILTER_PASS
		ThemeFactory.style_accent_button(b_lic, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
		UiWidgets.apply_affordability(b_lic, state.cash, lic_cost, state.reputation < 40)
		b_lic.pressed.connect(func() -> void: on_notify.call(GlobalTradeSim.apply_self_export_license(state), "fanfare"))
		top_row.add_child(b_lic)

	# 待处理在途突发快捷入口（T2 抽屉）
	if not state.trade_incidents.is_empty():
		var b_inc: Button = Button.new()
		b_inc.text = "待处理在途突发 (%d) →" % state.trade_incidents.size()
		b_inc.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(32))
		b_inc.mouse_filter = Control.MOUSE_FILTER_PASS
		ThemeFactory.style_accent_button(b_inc, ThemeFactory.COL_RED, ThemeFactory.COL_RED_DARK, Color.WHITE, 8)
		b_inc.pressed.connect(func() -> void: on_open_panel.call("trade_incident"))
		top_row.add_child(b_inc)

	# 出口净利水位条（相对国内自研毛利 85% 总闸，>=90% 转琥珀，100% 提示已到上限）
	var dom_gp: int = GlobalTradeSim._domestic_own_monthly_gp(state)
	var cap_gp: int = maxi(1, int(round(float(dom_gp) * GlobalTradeSim.MAX_COMPANY_EXPORT_GP_RATIO)))
	var cur_ov: int = maxi(0, state.trade_last_month_gross)
	var gauge_pct: int = clampi(int(round(float(cur_ov) / float(cap_gp) * 100.0)), 0, 100) if dom_gp > 0 else 0
	var gauge_col: Color = ThemeFactory.COL_AMBER if gauge_pct >= 90 else ThemeFactory.COL_IN_TRANSIT
	var gauge_row: HBoxContainer = HBoxContainer.new()
	gauge_row.add_theme_constant_override("separation", 8)
	tv.add_child(gauge_row)
	var g_txt: String = "上月海外净结 %s（占海外总闸 %d%%%s）" % [
		ThemeFactory.fmt_compact_money(cur_ov), gauge_pct, " · 已到上限" if gauge_pct >= 100 else ""
	]
	var g_lbl: Label = UiWidgets.make_label(g_txt, 12, gauge_col, gauge_pct >= 90)
	g_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauge_row.add_child(g_lbl)
	var g_pb: ProgressBar = ProgressBar.new()
	g_pb.max_value = 100.0
	g_pb.value = float(gauge_pct)
	g_pb.show_percentage = false
	g_pb.custom_minimum_size = Vector2(140, 10)
	g_pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(gauge_col, Color(0, 0, 0, 0), 5, 0, 0, 0))
	gauge_row.add_child(g_pb)

	# 3 档智能托管切换条
	var ap_row: HFlowContainer = HFlowContainer.new()
	ap_row.add_theme_constant_override("h_separation", 6)
	ap_row.add_theme_constant_override("v_separation", 6)
	tv.add_child(ap_row)
	ap_row.add_child(UiWidgets.make_label("贸易托管：", 12, ThemeFactory.COL_TEXT_SUB, true))
	var ap_defs: Array = [
		{"tier": 0, "label": "全手动 (100%)"},
		{"tier": 1, "label": "常规补船 (85%)"},
		{"tier": 2, "label": "全球全托管 (95%)"},
	]
	for ad_v in ap_defs:
		var ad: Dictionary = ad_v as Dictionary
		var t_i: int = int(ad["tier"])
		var b_ap: Button = Button.new()
		b_ap.text = String(ad["label"])
		b_ap.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
		b_ap.mouse_filter = Control.MOUSE_FILTER_PASS
		var is_cur: bool = state.trade_autopilot_tier == t_i
		if is_cur:
			ThemeFactory.style_accent_button(b_ap, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_HOVER, Color.WHITE, 8)
		else:
			ThemeFactory.style_ghost_button(b_ap, ThemeFactory.COL_TEXT_SUB, 8)
		b_ap.pressed.connect(func() -> void: on_notify.call(GlobalTradeSim.set_autopilot_tier(state, t_i), "click"))
		ap_row.add_child(b_ap)
	V37DomesticWidgets.render_wind_rumors_strip(tv, state, 2)

	# 2. 四页签分段导航（1994 前默认引导至反向淘货）
	var eff_tab: int = clampi(active_tab, 0, 3)
	body.add_child(UiWidgets.make_segmented_tab_bar([
		{"id": 0, "label": "出货与档期", "icon": "projects"},
		{"id": 1, "label": "6 大全球节点 (%d/6)" % open_n, "icon": "estate"},
		{"id": 2, "label": "反向淘货", "icon": "market"},
		{"id": 3, "label": "硅谷与资本", "icon": "finance"},
	], eff_tab, on_tab, ThemeFactory.COL_AGENCY))

	match eff_tab:
		0:
			TradeShippingView.render(body, state, data, sel_prod_id, sel_node_id, sel_qty, on_pick_prod, on_pick_node, on_set_qty, on_notify, on_open_panel)
		1:
			TradeNodesView.render(body, state, on_notify)
		2:
			TradeSourcingView.render(body, state, on_notify)
		3:
			_render_capital_tab(body, state, data, on_notify, on_open_panel)


static func _render_capital_tab(body: VBoxContainer, state: GameState, data: DataLoader, on_notify: Callable, on_open_panel: Callable) -> void:
	TradeCapitalView.render(body, state, data, on_notify, on_open_panel)
