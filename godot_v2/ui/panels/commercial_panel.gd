class_name CommercialPanel
extends RefCounted

# 商业现场面板：挑战目标与实时商业决策统一展示，按钮直接打开现有时代抉择弹窗。
static func _label(text: String, size: int = 13, color: Color = ThemeFactory.COL_TEXT_SUB, bold: bool = false) -> Label:
	var l: Label = UiWidgets.make_label(text, size, color, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func _button(text: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(36))
	ThemeFactory.style_accent_button(b, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
	b.tooltip_text = "打开商业现场，查看当前可选动作与实际成本"
	b.pressed.connect(on_press)
	UiWidgets.attach_button_juice(b)
	return b


static func find_button_text(root_node: Node, substr: String) -> Button:
	if root_node is Button and String((root_node as Button).text).find(substr) >= 0:
		return root_node as Button
	for ch in root_node.get_children():
		var found: Button = find_button_text(ch, substr)
		if found != null:
			return found
	return null


static func render(body: VBoxContainer, state: GameState, data: DataLoader, on_open_panel: Callable, _on_close: Callable = Callable()) -> void:
	if state == null or data == null:
		return
	var challenge: bool = CommercialSim.is_challenge(state)
	var sp: Dictionary = CommercialSim.scenario_progress(state, data) if challenge else {}
	var pending: Dictionary = CommercialSim.pending_commercial(state)
	var has_commercial: bool = not pending.is_empty()

	var head: VBoxContainer = UiWidgets.make_section_header("商业现场", "每月经营抉择 · 成本、库存、销量与结果可回看")
	body.add_child(head)
	if challenge:
		var sc_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE)
		body.add_child(sc_card)
		var sc_v: VBoxContainer = VBoxContainer.new()
		sc_v.add_theme_constant_override("separation", 5)
		sc_card.add_child(sc_v)
		sc_v.add_child(_label(String(sp.get("title", "时代挑战")), 18, ThemeFactory.COL_TEXT, true))
		sc_v.add_child(_label(String(sp.get("subtitle", ""))))
		var grade_text: String = String(sp.get("grade", "进行中"))
		var result_text: String = String(sp.get("result_text", ""))
		var badge: PanelContainer = UiWidgets.make_badge(grade_text, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK)
		sc_v.add_child(badge)
		sc_v.add_child(_label(result_text, 13, ThemeFactory.COL_TEXT_SUB))
		for raw in sp.get("goals", []) as Array:
			var g: Dictionary = raw as Dictionary
			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.add_child(_label(String(g.get("label", "目标")), 12, ThemeFactory.COL_TEXT))
			var done: bool = bool(g.get("done", false))
			row.add_child(UiWidgets.make_badge("已达成" if done else "进行中", ThemeFactory.COL_GREEN_SOFT if done else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN_DARK if done else ThemeFactory.COL_TEXT_SUB))
			var pct: int = int(round(float(g.get("ratio", 0.0)) * 100.0))
			row.add_child(UiWidgets.make_stat_bar("进度", pct, 100, ThemeFactory.COL_PRIMARY if done else ThemeFactory.COL_AGENCY))
			sc_v.add_child(row)
			sc_v.add_child(_label("当前 %s" % String(g.get("progress_text", "")), 12, ThemeFactory.COL_MUTED))
	else:
		var intro_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE)
		body.add_child(intro_card)
		var intro_v: VBoxContainer = VBoxContainer.new()
		intro_v.add_theme_constant_override("separation", 5)
		intro_card.add_child(intro_v)
		intro_v.add_child(_label("每月可能遇到一次商业现场", 16, ThemeFactory.COL_TEXT, true))
		intro_v.add_child(_label("系统会根据当前库存、现金、研发、员工、广告和订单状态生成决策。每个选项都先显示实际成本与影响，处理后再看真实结果。"))

	if has_commercial:
		var ev_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_WARM)
		body.add_child(ev_card)
		var ev_v: VBoxContainer = VBoxContainer.new()
		ev_v.add_theme_constant_override("separation", 5)
		ev_card.add_child(ev_v)
		ev_v.add_child(_label("当前待处理：" + String(pending.get("title", "商业现场")), 16, ThemeFactory.COL_TEXT, true))
		ev_v.add_child(_label(String(pending.get("desc", ""))))
		ev_v.add_child(_button("处理本月商业现场 →", func() -> void: CommercialSim.open_commercial(state, on_open_panel)))
	else:
		body.add_child(_label("当前没有待处理的商业现场。推进月份后，系统会在合适的经营节点给出下一次决策。", 13, ThemeFactory.COL_MUTED))

	var result: Variant = state.story_flags.get("commercial_result", null)
	if result is Dictionary:
		var res_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_WARM)
		body.add_child(res_card)
		var res_v: VBoxContainer = VBoxContainer.new()
		res_v.add_theme_constant_override("separation", 5)
		res_card.add_child(res_v)
		res_v.add_child(_label("剧本结算", 16, ThemeFactory.COL_TEXT, true))
		res_v.add_child(_label(String(result.get("result_text", "已收官")), 13, ThemeFactory.COL_TEXT_SUB))
		for rg in (result.get("goals", []) as Array):
			var gd: Dictionary = rg as Dictionary
			res_v.add_child(_label("%s · %s（%s）" % [String(gd.get("label", "目标")), String(gd.get("progress_text", "")), "已达成" if bool(gd.get("done", false)) else "未达成"], 12, ThemeFactory.COL_TEXT_SUB))

	var log: Array = state.story_flags.get("commercial_log", []) as Array
	if not log.is_empty():
		body.add_child(UiWidgets.make_section_header("最近商业现场复盘", "保留最近 8 条处理结果，便于核对选择与实际后果"))
		for i in range(maxi(0, log.size() - 5), log.size()):
			body.add_child(_label("· " + String(log[i]), 12, ThemeFactory.COL_TEXT_SUB))
