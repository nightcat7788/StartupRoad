class_name ShortDefenseView
extends RefCounted

# v3.7 海外做空保卫战反击面板（静态渲染，零裸 Hex，字体 >= 12px，全走 CapitalShortSim.short_war_card_preview 单源接口）。


static func render(body: VBoxContainer, state: GameState, data: DataLoader, on_notify: Callable) -> void:
	if state == null:
		return
	var sw: Dictionary = state.short_war
	if not bool(sw.get("active", false)):
		return

	var hdr: PanelContainer = PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SHORT_ALERT_SOFT, ThemeFactory.COL_SHORT_ALERT, 10, 1, 12, 10))
	body.add_child(hdr)
	var hv: VBoxContainer = VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	hdr.add_child(hv)
	var p_now: int = int(sw.get("pressure", 100))
	var p_max: int = maxi(1, int(sw.get("max_pressure", 100)))
	var rem_m: int = maxi(0, int(sw.get("months_limit", 3)) - int(sw.get("months_elapsed", 0)))
	hv.add_child(UiWidgets.make_label("%s · %s" % [String(sw.get("seller_name", "做空机构")), String(sw.get("report_title", "沽空报告"))], 14, ThemeFactory.COL_SHORT_ALERT, true))
	hv.add_child(UiWidgets.make_label("空头压制值：%d / %d · 剩余 %d 个月 · 战前 60 日均价 ¥%.2f（胜后收复至 1.00×）" % [p_now, p_max, rem_m, float(sw.get("pre60_price", 50.0))], 12, ThemeFactory.COL_TEXT))
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = float(p_max)
	bar.value = float(p_now)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	hv.add_child(bar)

	var acc_box: PanelContainer = PanelContainer.new()
	acc_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 8))
	body.add_child(acc_box)
	var av: VBoxContainer = VBoxContainer.new()
	av.add_theme_constant_override("separation", 4)
	acc_box.add_child(av)
	av.add_child(UiWidgets.make_label("做空报告指控核查（逐条标明真实度）", 13, ThemeFactory.COL_BRAND_NAVY, true))
	for a_v in (sw.get("accusations", []) as Array):
		var ad: Dictionary = a_v as Dictionary
		var verd: String = String(ad.get("verdict", "不实"))
		var vc_col: Color = ThemeFactory.COL_SHORT_ALERT if verd == "属实" else (ThemeFactory.COL_GOLD_DARK if verd == "部分属实" else ThemeFactory.COL_GREEN)
		var line_l: Label = UiWidgets.make_label("[%s %d%%] %s" % [verd, int(ad.get("truth_pct", 0)), String(ad.get("text", ""))], 12, vc_col)
		line_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		av.add_child(line_l)

	var vp_w_sd: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w_sd, 2, 410.0)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for cid in ["buyback", "audit", "earnings", "vc_boost"]:
		var pv: Dictionary = CapitalShortSim.short_war_card_preview(state, data, cid)
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var is_risk: bool = bool(pv.get("audit_backfire_risk", false))
		card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARNING if is_risk else ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_SHORT_ALERT if is_risk else ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 8))
		grid.add_child(card)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		cv.add_child(UiWidgets.make_label(String(pv.get("title", cid)), 13, ThemeFactory.COL_BRAND_NAVY, true))
		var cost_i: int = int(pv.get("cost", 0))
		var cost_s: String = ThemeFactory.fmt_compact_money(cost_i) if cost_i > 0 else "无现金支出"
		var eff_l: Label = UiWidgets.make_label("压制 %s · %s" % [String(pv.get("suppress_range", "")), cost_s], 12, ThemeFactory.COL_SHORT_ALERT if is_risk else ThemeFactory.COL_TEXT_SUB)
		eff_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(eff_l)
		if not bool(pv.get("available", false)) and not String(pv.get("reason", "")).is_empty():
			var rl: Label = UiWidgets.make_label(String(pv["reason"]), 12, ThemeFactory.COL_TEXT_SUB)
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cv.add_child(rl)
		var card_id_c: String = cid
		if is_risk and bool(pv.get("available", false)):
			var b_risk: Button = UiWidgets.make_confirm_action_button(
				"高风险审计（可能反噬）",
				"确认冒反噬风险审计?",
				func() -> void: on_notify.call(CapitalShortSim.play_short_war_card(state, data, card_id_c), "warn"),
				"danger", 3.2, 34.0
			)
			b_risk.mouse_filter = Control.MOUSE_FILTER_PASS
			cv.add_child(b_risk)
		else:
			var btn: Button = Button.new()
			btn.text = "执行反击"
			btn.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
			btn.mouse_filter = Control.MOUSE_FILTER_PASS
			btn.disabled = not bool(pv.get("available", false))
			btn.add_theme_font_size_override("font_size", 12)
			ThemeFactory.style_role_button(btn, "danger" if is_risk else "primary", 6)
			btn.pressed.connect(func() -> void:
				on_notify.call(CapitalShortSim.play_short_war_card(state, data, card_id_c), "fanfare")
			)
			cv.add_child(btn)

	# 底部退场说明：做空交锋期间不可私有化逃逸；结案后可在资本页按 1.10 倍外部股本要约退市
	var fb: PanelContainer = PanelContainer.new()
	fb.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 8))
	body.add_child(fb)
	var fv: VBoxContainer = VBoxContainer.new()
	fv.add_theme_constant_override("separation", 5)
	fb.add_child(fv)
	var hint_p: Label = UiWidgets.make_label("合规退场提示：做空交锋期间暂停私有化摘牌，请先击退空头或结案；常态下可按外部权益 1.10 倍要约发起私有化退市。", 12, ThemeFactory.COL_TEXT_SUB)
	hint_p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fv.add_child(hint_p)
