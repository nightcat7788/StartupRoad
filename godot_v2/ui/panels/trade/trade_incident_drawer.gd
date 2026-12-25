class_name TradeIncidentDrawer
extends RefCounted

# 在途突发 T2 右侧非模态抽屉：承接 8 条在途突发事件（超时 3 月按默认稳妥项自动结案，永不升 T4）


static func render(body: VBoxContainer, state: GameState, on_notify: Callable, on_close: Callable) -> void:
	if state == null:
		return
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	body.add_child(hdr)
	var title_l: Label = UiWidgets.make_label("在途突发处置 (%d)" % state.trade_incidents.size(), 15, ThemeFactory.COL_TEXT, true)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_l)
	var b_cls: Button = Button.new()
	b_cls.text = "收起"
	b_cls.custom_minimum_size = Vector2(56, ThemeFactory.eff_btn_height(30))
	b_cls.mouse_filter = Control.MOUSE_FILTER_PASS
	ThemeFactory.style_ghost_button(b_cls, ThemeFactory.COL_TEXT_SUB, 8)
	b_cls.pressed.connect(on_close)
	hdr.add_child(b_cls)

	if state.trade_incidents.is_empty():
		var emp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_SOFT)
		body.add_child(emp)
		emp.add_child(UiWidgets.make_label("当前无待处理的在途突发事件。", 12, ThemeFactory.COL_TEXT_SUB))
		return

	for inc_v in state.trade_incidents:
		var inc: Dictionary = inc_v as Dictionary
		var inc_id: String = String(inc.get("id", ""))
		var rem_m: int = maxi(1, int(inc.get("settle_turn", state.turn_index + 1)) - state.turn_index)
		var def_idx: int = int(inc.get("default_idx", 0))
		var nid: String = String(inc.get("node_id", "hk_sz"))
		var n_nm: String = String((GlobalTradeSim.NODES.get(nid, {}) as Dictionary).get("name", nid))

		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE_RAISED)
		body.add_child(card)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var top_r: HFlowContainer = HFlowContainer.new()
		top_r.add_theme_constant_override("h_separation", 6)
		vb.add_child(top_r)
		top_r.add_child(UiWidgets.make_badge(n_nm, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))
		top_r.add_child(UiWidgets.make_badge("剩 %d 月自动按默认结案" % rem_m, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER))

		vb.add_child(UiWidgets.make_label(String(inc.get("title", "在途突发")), 14, ThemeFactory.COL_TEXT, true))
		var bl: Label = UiWidgets.make_label(String(inc.get("body", "")), 12, ThemeFactory.COL_TEXT_SUB)
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(bl)

		var choices: Array = inc.get("choices", []) as Array
		for ci in range(choices.size()):
			var ch: Dictionary = choices[ci] as Dictionary
			var ch_box: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if ci == def_idx else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_WARM)
			vb.add_child(ch_box)
			var cvb: VBoxContainer = VBoxContainer.new()
			cvb.add_theme_constant_override("separation", 4)
			ch_box.add_child(cvb)

			var b_ch: Button = Button.new()
			var def_tag: String = "（默认稳妥）" if ci == def_idx else ""
			b_ch.text = "%s%s" % [String(ch.get("label", "执行")), def_tag]
			b_ch.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
			b_ch.mouse_filter = Control.MOUSE_FILTER_PASS
			if ci == def_idx:
				ThemeFactory.style_accent_button(b_ch, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
			else:
				ThemeFactory.style_ghost_button(b_ch, ThemeFactory.COL_AGENCY_DARK, 8)
			var iid_cap: String = inc_id
			var ci_cap: int = ci
			b_ch.pressed.connect(func() -> void: on_notify.call(GlobalTradeSim.resolve_trade_incident(state, iid_cap, ci_cap), "click"))
			cvb.add_child(b_ch)

			var eff_s: String = String(ch.get("effect_note", ""))
			if not eff_s.is_empty():
				cvb.add_child(UiWidgets.make_badge(eff_s, ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_TEXT))
			var hint_s: String = String(ch.get("hint", ""))
			if not hint_s.is_empty():
				var hl: Label = UiWidgets.make_label(hint_s, 12, ThemeFactory.COL_MUTED)
				hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cvb.add_child(hl)
