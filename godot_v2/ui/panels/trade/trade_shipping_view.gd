class_name TradeShippingView
extends RefCounted

# 出货与档期子视图：未来 4 月档期轴 + 产品/节点选卡 + 步进器数量（零滑条）+ 单源通道对比卡 + 在途批次列表


static func render(
	body: VBoxContainer,
	state: GameState,
	_data: DataLoader,
	sel_prod_id: int,
	sel_node_id: String,
	sel_qty: int,
	on_pick_prod: Callable,
	on_pick_node: Callable,
	on_set_qty: Callable,
	on_notify: Callable,
	on_open_panel: Callable
) -> void:
	if state == null:
		return
	if state.year < 1994:
		var lock_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		body.add_child(lock_c)
		var lvb: VBoxContainer = VBoxContainer.new()
		lvb.add_theme_constant_override("separation", 6)
		lock_c.add_child(lvb)
		lvb.add_child(UiWidgets.make_label("出口通道将于 1994 年 1 月外汇并轨后开放", 14, ThemeFactory.COL_TEXT, true))
		var ld: Label = UiWidgets.make_label("1984–1993 年期间请切换至「反向淘货」页签，从港深口岸或日韩台供应链采购核心器件，降低国内生产与代理进货成本。", 12, ThemeFactory.COL_TEXT_SUB)
		ld.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lvb.add_child(ld)
		return

	# 1. 未来 4 月档期轴（标注 10-12 月欧美黑五/圣诞旺季）
	var cal_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AGENCY, ThemeFactory.COL_SURFACE_RAISED)
	body.add_child(cal_card)
	var cal_hb: HFlowContainer = HFlowContainer.new()
	cal_hb.add_theme_constant_override("h_separation", 8)
	cal_hb.add_theme_constant_override("v_separation", 6)
	cal_card.add_child(cal_hb)
	cal_hb.add_child(UiWidgets.make_label("未来 4 月到港档期：", 12, ThemeFactory.COL_TEXT_SUB, true))
	for off in range(4):
		var t_m: int = state.turn_index + off
		var y_m: int = 1984 + t_m / 12
		var m_m: int = (t_m % 12) + 1
		var is_q4: bool = m_m in [10, 11, 12]
		var txt: String = "%d年%02d月%s" % [y_m, m_m, " · Q4旺季(+20%/25%)" if is_q4 else ""]
		cal_hb.add_child(UiWidgets.make_badge(txt, ThemeFactory.COL_AMBER_SOFT if is_q4 else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_AMBER if is_q4 else ThemeFactory.COL_TEXT_SUB))

	# 2. 筛选在售自研产品与已开通出口节点
	var active_prods: Array = []
	for op_v in state.own_products:
		var op: Dictionary = op_v as Dictionary
		if not bool(op.get("obsolete", false)):
			active_prods.append(op)
	var open_nodes: Array[String] = []
	var nodes_d: Dictionary = GlobalTradeSim.ensure_nodes(state)
	for nid in GlobalTradeSim.NODE_ORDER:
		if bool((nodes_d[nid] as Dictionary).get("export_open", false)):
			open_nodes.append(nid)

	if active_prods.is_empty():
		var emp_p: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp_p)
		emp_p.add_child(UiWidgets.make_label("暂无在售自研产品。请先在研发中心立项并上市至少一款自有软硬件产品，再安排海外发运。", 12, ThemeFactory.COL_MUTED))
		_render_in_transit_list(body, state, on_open_panel)
		return
	if open_nodes.is_empty():
		var emp_n: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		body.add_child(emp_n)
		emp_n.add_child(UiWidgets.make_label("尚未开通任何出口节点。请前往「6 大全球节点」页签开通港深口岸或海外枢纽。", 12, ThemeFactory.COL_TEXT))
		return

	var eff_pid: int = sel_prod_id
	var cur_prod: Dictionary = {}
	for op_v in active_prods:
		if int((op_v as Dictionary).get("id", -1)) == eff_pid:
			cur_prod = op_v as Dictionary
			break
	if cur_prod.is_empty():
		cur_prod = active_prods[0] as Dictionary
		eff_pid = int(cur_prod["id"])
	var eff_nid: String = sel_node_id if open_nodes.has(sel_node_id) else open_nodes[0]

	# 产品与节点选择胶囊行
	var pick_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_RAISED)
	body.add_child(pick_card)
	var pvb: VBoxContainer = VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 8)
	pick_card.add_child(pvb)

	var p_row: HFlowContainer = HFlowContainer.new()
	p_row.add_theme_constant_override("h_separation", 6)
	p_row.add_theme_constant_override("v_separation", 6)
	pvb.add_child(p_row)
	p_row.add_child(UiWidgets.make_label("发运产品：", 12, ThemeFactory.COL_TEXT_SUB, true))
	for op_v in active_prods:
		var op: Dictionary = op_v as Dictionary
		var pid_i: int = int(op["id"])
		var is_sw: bool = String(op.get("kind", "software")) == "software"
		var b_p: Button = Button.new()
		b_p.text = "%s (%s)" % [String(op.get("name", "")), "数字" if is_sw else ("库%d" % int(op.get("stock", 0)))]
		b_p.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
		b_p.mouse_filter = Control.MOUSE_FILTER_PASS
		if pid_i == eff_pid:
			ThemeFactory.style_accent_button(b_p, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
		else:
			ThemeFactory.style_ghost_button(b_p, ThemeFactory.COL_TEXT_SUB, 8)
		b_p.pressed.connect(func() -> void: on_pick_prod.call(pid_i))
		p_row.add_child(b_p)

	var n_row: HFlowContainer = HFlowContainer.new()
	n_row.add_theme_constant_override("h_separation", 6)
	n_row.add_theme_constant_override("v_separation", 6)
	pvb.add_child(n_row)
	n_row.add_child(UiWidgets.make_label("目的节点：", 12, ThemeFactory.COL_TEXT_SUB, true))
	for nid_s in open_nodes:
		var def_n: Dictionary = GlobalTradeSim.NODES[nid_s] as Dictionary
		var b_n: Button = Button.new()
		b_n.text = String(def_n["short"])
		b_n.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
		b_n.mouse_filter = Control.MOUSE_FILTER_PASS
		if nid_s == eff_nid:
			ThemeFactory.style_accent_button(b_n, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_HOVER, Color.WHITE, 8)
		else:
			ThemeFactory.style_ghost_button(b_n, ThemeFactory.COL_TEXT_SUB, 8)
		var nid_cap: String = nid_s
		b_n.pressed.connect(func() -> void: on_pick_node.call(nid_cap))
		n_row.add_child(b_n)

	# 单源报价试算
	var quote: Dictionary = GlobalTradeSim.quote_all_lanes(state, eff_pid, eff_nid, sel_qty)
	var lanes: Array = quote.get("lanes", []) as Array
	var ref_lane: Dictionary = lanes[0] as Dictionary if not lanes.is_empty() else {}
	var cur_q: int = int(ref_lane.get("qty", 20))
	var cap_q: int = maxi(10, int(ref_lane.get("cap_qty", 100)))
	var opt_q: int = maxi(5, int(ref_lane.get("saturation_cap", 40)))
	var step_q: int = maxi(5, int(round(float(cap_q) / 10.0)))

	# 数量步进器（严禁 HSlider / SpinBox）
	var q_row: HFlowContainer = HFlowContainer.new()
	q_row.add_theme_constant_override("h_separation", 6)
	q_row.add_theme_constant_override("v_separation", 6)
	pvb.add_child(q_row)
	q_row.add_child(UiWidgets.make_label("发运数量：", 12, ThemeFactory.COL_TEXT_SUB, true))
	var b_minus: Button = Button.new()
	b_minus.text = "－"
	b_minus.custom_minimum_size = Vector2(36, ThemeFactory.eff_btn_height(30))
	b_minus.mouse_filter = Control.MOUSE_FILTER_PASS
	ThemeFactory.style_ghost_button(b_minus, ThemeFactory.COL_TEXT, 8)
	b_minus.pressed.connect(func() -> void: on_set_qty.call(maxi(5, cur_q - step_q)))
	q_row.add_child(b_minus)
	q_row.add_child(UiWidgets.make_badge("%d 件" % cur_q, ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT))
	var b_plus: Button = Button.new()
	b_plus.text = "＋"
	b_plus.custom_minimum_size = Vector2(36, ThemeFactory.eff_btn_height(30))
	b_plus.mouse_filter = Control.MOUSE_FILTER_PASS
	ThemeFactory.style_ghost_button(b_plus, ThemeFactory.COL_TEXT, 8)
	b_plus.pressed.connect(func() -> void: on_set_qty.call(mini(cap_q, cur_q + step_q)))
	q_row.add_child(b_plus)
	for preset_d in [{"lbl": "建议均衡(%d)" % opt_q, "v": opt_q}, {"lbl": "满载上限(%d)" % cap_q, "v": cap_q}]:
		var bp: Button = Button.new()
		bp.text = String(preset_d["lbl"])
		bp.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
		bp.mouse_filter = Control.MOUSE_FILTER_PASS
		ThemeFactory.style_ghost_button(bp, ThemeFactory.COL_AGENCY_DARK, 8)
		var pv: int = int(preset_d["v"])
		bp.pressed.connect(func() -> void: on_set_qty.call(pv))
		q_row.add_child(bp)

	# 3. 通道对比卡（每卡限 5 行；软件自动只出单卡无集装箱）
	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = 1 if (lanes.size() <= 1 or vp_w < 960.0) else mini(3, lanes.size())
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)

	for le_v in lanes:
		var le: Dictionary = le_v as Dictionary
		var lid: String = String(le["lane"])
		var unlocked: bool = bool(le["unlocked"])
		var est_net: int = int(le["est_net"])
		var is_rec: bool = bool(le["recommended"])
		var is_neg: bool = est_net < 0
		var acc_col: Color = ThemeFactory.COL_RED if is_neg else (ThemeFactory.COL_PRIMARY if is_rec else ThemeFactory.COL_BORDER)
		var bg_col: Color = ThemeFactory.COL_RED_SOFT if is_neg else (ThemeFactory.COL_PRIMARY_SOFT if is_rec else ThemeFactory.COL_SURFACE_RAISED)
		var lcard: PanelContainer = UiWidgets.make_card(acc_col, bg_col)
		lcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(lcard)
		var lvb: VBoxContainer = VBoxContainer.new()
		lvb.add_theme_constant_override("separation", 5)
		lcard.add_child(lvb)

		var lh: HFlowContainer = HFlowContainer.new()
		lh.add_theme_constant_override("h_separation", 6)
		lvb.add_child(lh)
		lh.add_child(UiWidgets.make_label(String(le["label"]), 14, ThemeFactory.COL_TEXT, true))
		if is_rec:
			lh.add_child(UiWidgets.make_badge("推荐", ThemeFactory.COL_PRIMARY, Color.WHITE))
		if bool(le["q4_window"]):
			lh.add_child(UiWidgets.make_badge("命中 Q4 旺季", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER))

		# 5 行核心试算指标
		var eta_s: String = "当月直结" if int(le["eta_months"]) <= 0 else ("%d 个月（预计 %d年%02d月到港）" % [int(le["eta_months"]), int(le["arrive_year"]), int(le["arrive_month"])])
		lvb.add_child(UiWidgets.make_label("到港时效：%s" % eta_s, 12, ThemeFactory.COL_TEXT_SUB))
		var upfront_c: int = int(le["fixed_fee"]) + int(le["freight_cost"])
		lvb.add_child(UiWidgets.make_label("运费与报关：%s（关税 %.0f%%）" % [ThemeFactory.fmt_compact_money(upfront_c), float(le["tariff_rate"]) * 100.0], 12, ThemeFactory.COL_TEXT_SUB))
		var delay_p: int = int(le["delay_pct"])
		var delay_txt: String = "零延误" if delay_p <= 0 else ("极低延误(%d%%)" % delay_p if delay_p <= 5 else ("偶尔晚船(%d%%)" % delay_p if delay_p <= 12 else "旺季易堵(%d%%)" % delay_p))
		lvb.add_child(UiWidgets.make_label("风险与饱和：%s · 节点水位 %d%%（实销 %d/%d）" % [delay_txt, int(le["saturation_pct"]), int(le["est_units_sold"]), int(le["qty"])], 12, ThemeFactory.COL_AMBER if int(le["saturation_pct"]) >= 90 else ThemeFactory.COL_TEXT_SUB))
		var net_col: Color = ThemeFactory.COL_RED if is_neg else ThemeFactory.COL_GREEN_DARK
		lvb.add_child(UiWidgets.make_label("预计净赚：%s（毛利比 ρ=%.2f%s）" % [ThemeFactory.fmt_compact_money(est_net), float(le["rho"]), " · 亏损警示" if is_neg else ""], 13, net_col, true))

		var b_go: Button = Button.new()
		b_go.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
		b_go.mouse_filter = Control.MOUSE_FILTER_PASS
		if not unlocked:
			b_go.text = String(le.get("block_reason", "暂未解锁"))
			b_go.disabled = true
			ThemeFactory.style_ghost_button(b_go, ThemeFactory.COL_MUTED, 8)
		else:
			b_go.text = "发运 %d 件 (%s)" % [int(le["qty"]), ThemeFactory.fmt_compact_money(upfront_c)]
			ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_RED if is_neg else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_RED_DARK if is_neg else ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
			UiWidgets.apply_affordability(b_go, state.cash, upfront_c)
			var lid_cap: String = lid
			var q_cap: int = int(le["qty"])
			b_go.pressed.connect(func() -> void: on_notify.call(GlobalTradeSim.dispatch_shipment(state, eff_pid, eff_nid, lid_cap, q_cap, false), "cash"))
		lvb.add_child(b_go)

	# 4. 在途批次列表
	_render_in_transit_list(body, state, on_open_panel)


static func _render_in_transit_list(body: VBoxContainer, state: GameState, on_open_panel: Callable) -> void:
	body.add_child(UiWidgets.make_section_header("在途硬件批次（%d 批）" % state.trade_batches.size(), "到港当月按锁汇与实时饱和度结算入账"))
	if state.trade_batches.is_empty():
		var emp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp)
		emp.add_child(UiWidgets.make_label("当前无在途跨洋货柜。", 12, ThemeFactory.COL_MUTED))
		return
	for b_v in state.trade_batches:
		var b: Dictionary = b_v as Dictionary
		var eta_t: int = int(b.get("eta_turn", state.turn_index))
		var left_m: int = maxi(0, eta_t - state.turn_index)
		var nid: String = String(b.get("node_id", "hk_sz"))
		var n_nm: String = String((GlobalTradeSim.NODES.get(nid, {}) as Dictionary).get("short", nid))
		var lane_nm: String = String(GlobalTradeSim.LANE_LABELS.get(String(b.get("lane", "ocean")), "海运"))
		var has_inc: bool = not String(b.get("incident_id", "")).is_empty()
		var bc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED if has_inc else ThemeFactory.COL_IN_TRANSIT, ThemeFactory.COL_SURFACE_RAISED)
		body.add_child(bc)
		var bh: HBoxContainer = HBoxContainer.new()
		bh.add_theme_constant_override("separation", 8)
		bc.add_child(bh)
		var bl: Label = UiWidgets.make_label("%s · 《%s》 %d 台 → %s（%s · 剩 %d 月 · 预估 %s）" % [
			String(b.get("label", "")), String(b.get("product_name", "")), int(b.get("qty", 0)), n_nm, lane_nm, left_m, ThemeFactory.fmt_compact_money(int(b.get("est_net", 0)))
		], 12, ThemeFactory.COL_TEXT)
		bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bh.add_child(bl)
		if has_inc:
			var bi: Button = Button.new()
			bi.text = "处置突发 →"
			bi.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
			bi.mouse_filter = Control.MOUSE_FILTER_PASS
			ThemeFactory.style_accent_button(bi, ThemeFactory.COL_RED, ThemeFactory.COL_RED_DARK, Color.WHITE, 8)
			bi.pressed.connect(func() -> void: on_open_panel.call("trade_incident"))
			bh.add_child(bi)
