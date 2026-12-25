class_name TradeNodesView
extends RefCounted

# 6 大全球贸易节点视图：开通出口、海外仓升级（2015-03+）、海运长约与区域正向定制


static func render(body: VBoxContainer, state: GameState, on_notify: Callable) -> void:
	if state == null:
		return
	var list: Array = GlobalTradeSim.node_overview_list(state)
	body.add_child(UiWidgets.make_section_header(
		"全球 6 大合法贸易节点（已通出口 %d / 6）" % GlobalTradeSim.export_open_count(state),
		"各节点随历史年代开放出口；开通后 1:1 同步全球商网进度，满 4 节点可点亮「全球商网」成就"
	))

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w, 2, 440.0)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)

	for row_v in list:
		var row: Dictionary = row_v as Dictionary
		var nid: String = String(row["id"])
		var exp_open: bool = bool(row["export_open"])
		var can_open: bool = bool(row["can_open_export"])
		var acc_c: Color = ThemeFactory.COL_PRIMARY if exp_open else (ThemeFactory.COL_AGENCY if can_open else ThemeFactory.COL_BORDER)
		var bg_c: Color = ThemeFactory.COL_PRIMARY_SOFT if exp_open else ThemeFactory.COL_SURFACE_RAISED
		var card: PanelContainer = UiWidgets.make_card(acc_c, bg_c)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var hdr: HFlowContainer = HFlowContainer.new()
		hdr.add_theme_constant_override("h_separation", 6)
		vb.add_child(hdr)
		hdr.add_child(UiWidgets.make_label(String(row["name"]), 14, ThemeFactory.COL_TEXT, true))
		if exp_open:
			hdr.add_child(UiWidgets.make_badge("出口已通", ThemeFactory.COL_GREEN_DARK, Color.WHITE))
		else:
			hdr.add_child(UiWidgets.make_badge("%d年+ · 声望≥%d" % [int(row["unlock_year"]), int(row["req_rep"])], ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
		if bool(row["warehouse"]):
			hdr.add_child(UiWidgets.make_badge("海外仓", ThemeFactory.COL_AGENCY, Color.WHITE))
		if bool(row["custom_done"]):
			hdr.add_child(UiWidgets.make_badge("已区域定制", ThemeFactory.COL_GOLD, ThemeFactory.COL_TEXT))

		vb.add_child(UiWidgets.make_label("溢价 %.2f× · 吸纳 %.0f%% · 关税 海运%.0f%% / 保税%.0f%%" % [
			float(row["pi"]), float(row["mu"]) * 100.0, float(row["tariff_ocean"]) * 100.0, float(row["tariff_bonded"]) * 100.0
		], 12, ThemeFactory.COL_TEXT_SUB))
		vb.add_child(UiWidgets.make_label("航程：海运 %d 月 · 空运 %d 月 · 保税 %d 月 · 上月净结 %s" % [
			int(row["eta_ocean"]), int(row["eta_air"]), int(row["eta_bonded"]), ThemeFactory.fmt_compact_money(int(row["last_net"]))
		], 12, ThemeFactory.COL_TEXT_SUB))
		var sat_row: HBoxContainer = HBoxContainer.new()
		sat_row.add_theme_constant_override("separation", 8)
		vb.add_child(sat_row)
		var mu_pct_i: int = clampi(int(round(float(row["mu"]) * 100.0)), 5, 100)
		var last_u_i: int = int(row.get("last_units", 0))
		var sat_lbl: Label = UiWidgets.make_label("节点吸纳水位 %.0f%% · 上月出货 %d 件" % [float(row["mu"]) * 100.0, last_u_i], 12, ThemeFactory.COL_IN_TRANSIT)
		sat_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sat_row.add_child(sat_lbl)
		var sat_pb: ProgressBar = ProgressBar.new()
		sat_pb.max_value = 40.0
		sat_pb.value = minf(40.0, float(mu_pct_i))
		sat_pb.show_percentage = false
		sat_pb.custom_minimum_size = Vector2(96, 8)
		sat_pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sat_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_IN_TRANSIT if exp_open else ThemeFactory.COL_BORDER, Color(0, 0, 0, 0), 4, 0, 0, 0))
		sat_row.add_child(sat_pb)
		var dl: Label = UiWidgets.make_label(String(row["desc"]), 12, ThemeFactory.COL_MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(dl)

		var act_row: HFlowContainer = HFlowContainer.new()
		act_row.add_theme_constant_override("h_separation", 6)
		act_row.add_theme_constant_override("v_separation", 6)
		vb.add_child(act_row)
		var nid_cap: String = nid
		if not exp_open:
			var b_open: Button = Button.new()
			b_open.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(32))
			b_open.mouse_filter = Control.MOUSE_FILTER_PASS
			if can_open:
				b_open.text = "开通出口 (%s)" % ThemeFactory.fmt_compact_money(int(row["open_cost"]))
				ThemeFactory.style_accent_button(b_open, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
				b_open.pressed.connect(func() -> void: on_notify.call(GlobalTradeSim.open_export_node(state, nid_cap), "fanfare"))
			else:
				b_open.text = String(row["block_reason"])
				b_open.disabled = true
				ThemeFactory.style_ghost_button(b_open, ThemeFactory.COL_MUTED, 8)
			act_row.add_child(b_open)
		else:
			if bool(row["warehouse_unlocked"]) and not bool(row["warehouse"]):
				var b_wh: Button = Button.new()
				var wh_c: int = int(row["warehouse_cost"])
				b_wh.text = "建海外仓 (%s)" % ThemeFactory.fmt_compact_money(wh_c)
				b_wh.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
				b_wh.mouse_filter = Control.MOUSE_FILTER_PASS
				ThemeFactory.style_accent_button(b_wh, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_HOVER, Color.WHITE, 8)
				UiWidgets.apply_affordability(b_wh, state.cash, wh_c)
				b_wh.pressed.connect(func() -> void: on_notify.call(GlobalTradeSim.build_overseas_warehouse(state, nid_cap), "fanfare"))
				act_row.add_child(b_wh)
			if not bool(row["custom_done"]):
				var b_cu: Button = Button.new()
				var cu_c: int = int(row["custom_cost"])
				b_cu.text = "区域定制 (%s)" % ThemeFactory.fmt_compact_money(cu_c)
				b_cu.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
				b_cu.mouse_filter = Control.MOUSE_FILTER_PASS
				ThemeFactory.style_ghost_button(b_cu, ThemeFactory.COL_AMBER, 8)
				UiWidgets.apply_affordability(b_cu, state.cash, cu_c)
				b_cu.pressed.connect(func() -> void: on_notify.call(GlobalTradeSim.customize_node(state, nid_cap), "click"))
				act_row.add_child(b_cu)
			var b_ct: Button = Button.new()
			b_ct.text = "海运长约：已签" if bool(row["contract_ocean"]) else "签海运长约"
			b_ct.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
			b_ct.mouse_filter = Control.MOUSE_FILTER_PASS
			ThemeFactory.style_ghost_button(b_ct, ThemeFactory.COL_GREEN_DARK if bool(row["contract_ocean"]) else ThemeFactory.COL_TEXT_SUB, 8)
			b_ct.pressed.connect(func() -> void: on_notify.call(GlobalTradeSim.toggle_ocean_contract(state, nid_cap), "click"))
			act_row.add_child(b_ct)
