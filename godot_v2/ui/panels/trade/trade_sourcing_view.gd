class_name TradeSourcingView
extends RefCounted

# 反向进口淘货视图：港深口岸 / 日韩台供应链（含 1984-1993 声望批文额度与调剂汇率、1992-08 直采）


static func render(body: VBoxContainer, state: GameState, on_notify: Callable) -> void:
	if state == null:
		return
	body.add_child(UiWidgets.make_section_header(
		"港深与日韩台反向淘货（全合法正规口岸）",
		"每口岸每月限采 1 批，生效 3 个月硬件生产与外协降本（合并所有折扣严守自有 0.50 / 外协 0.68 底线）"
	))
	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)

	for nid in ["hk_sz", "jp_kr_tw"]:
		var info: Dictionary = GlobalTradeSim.import_sourcing_info(state, nid)
		var active_left: int = int(info.get("active_months_left", 0))
		var can_buy: bool = bool(info.get("can_buy", false))
		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if active_left > 0 else ThemeFactory.COL_AGENCY, ThemeFactory.COL_PRIMARY_SOFT if active_left > 0 else ThemeFactory.COL_SURFACE_RAISED)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var hdr: HFlowContainer = HFlowContainer.new()
		hdr.add_theme_constant_override("h_separation", 6)
		vb.add_child(hdr)
		hdr.add_child(UiWidgets.make_label(String(info.get("name", nid)), 14, ThemeFactory.COL_TEXT, true))
		hdr.add_child(UiWidgets.make_badge(String(info.get("quota_mode", "")), ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_TEXT_SUB))
		if active_left > 0:
			hdr.add_child(UiWidgets.make_badge("降本生效中 · 剩 %d 月" % active_left, ThemeFactory.COL_GREEN_DARK, Color.WHITE))

		vb.add_child(UiWidgets.make_label("本批器件降本：-%d%%（持续 3 个月 · 外协减半）" % int(info.get("disc_pct", 6)), 12, ThemeFactory.COL_GREEN_DARK, true))
		var note_txt: String = "1984–1993 期间声望达标可按外汇批文官价采购，未达标走外汇调剂中心（+22%）。" if state.year <= 1993 else ("1992-08 中韩建交后直采，省去经港转口加价。" if nid == "jp_kr_tw" else "口岸联络渠道稳定，适合常年锁价压低硬件物料单价。")
		var nl: Label = UiWidgets.make_label(note_txt, 12, ThemeFactory.COL_TEXT_SUB)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(nl)

		var cost_i: int = int(info.get("cost", 12000))
		var b_buy: Button = Button.new()
		b_buy.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
		b_buy.mouse_filter = Control.MOUSE_FILTER_PASS
		if can_buy:
			b_buy.text = "执行口岸采购 (%s)" % ThemeFactory.fmt_compact_money(cost_i)
			ThemeFactory.style_accent_button(b_buy, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
			var nid_cap: String = nid
			b_buy.pressed.connect(func() -> void: on_notify.call(GlobalTradeSim.execute_import_sourcing(state, nid_cap), "cash"))
		else:
			b_buy.text = String(info.get("block_reason", "暂不可采购"))
			b_buy.disabled = true
			ThemeFactory.style_ghost_button(b_buy, ThemeFactory.COL_MUTED, 8)
		vb.add_child(b_buy)
