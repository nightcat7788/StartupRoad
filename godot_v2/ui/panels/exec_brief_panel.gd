class_name ExecBriefPanel
extends RefCounted

const Review := preload("res://core/operating_review.gd")


static func modal_size(vp: Vector2, state: GameState) -> Vector2:
	# 按开窗时的团队规模留出空间，批示后不挪动固定按钮。
	var height := 860.0
	if not ExecBriefSim.has_any_executive(state):
		height = 490.0 if state.staff.is_empty() and not state.executive_office.has("story") else 610.0
	return Vector2(UiWidgets.modal_span_width(vp.x, 1100.0, 60.0, 24.0), minf(height, vp.y - 28.0))


static func add_shortcut(row: Control, state: GameState, data: DataLoader, on_open: Callable, overview: Control = null) -> void:
	var story := BusinessStories.view(state, data)
	var pending: bool = not story.get("options", []).is_empty()
	var btn := _button(row, "OpenExecMeeting", "总裁办公室", "gold" if pending else "navy")
	btn.tooltip_text = "高管会议、智能授权和商业故事"
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(on_open.bind("exec_brief", 0), CONNECT_DEFERRED)
	if overview != null:
		var tips := PackedStringArray()
		if pending:
			tips.append("来信 · " + str(story.title))
		var plan := ExecMeeting.plan(state)
		if not plan.is_empty():
			tips.append("会议决定 · %s（剩余 %d 个月）" % [plan.label, int(plan.start) + ExecMeeting.MONTHS - state.turn_index])
		if not tips.is_empty():
			var strip := PanelContainer.new()
			strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			strip.mouse_filter = Control.MOUSE_FILTER_PASS
			strip.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT if pending else ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_WARNING_BORDER if pending else ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 5))
			overview.add_child(strip)
			_text(strip, "    ".join(tips), ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER if pending else ThemeFactory.COL_PRIMARY, true)


static func render(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	on_open: Callable,
	on_close: Callable
) -> void:
	V38StrategyWidgets.render_mandate_strip(box, state, data, on_action, true)
	var story := BusinessStories.view(state, data)
	var meeting := ExecMeeting.view(state, data)
	var briefs := ExecBriefSim.build_briefs(state, data)
	var agenda := _grid(box, 2, 425, true)
	agenda.name = "OfficeAgenda"
	# 窄屏优先展示限时来信，回复后保留原位，避免下一次触摸落到别的议题上。
	if not story.is_empty():
		_agenda(agenda, state, data, story, true, on_action)
	_agenda(agenda, state, data, meeting, false, on_action, on_open)
	if story.is_empty():
		_agenda(agenda, state, data, story, true, on_action)
	var team := _column(box)
	team.name = "OfficeTeam"
	_delegation(team, state, data, briefs, on_action, on_open)
	_footer(box, team, state, on_open, on_close)


static func _footer(box: VBoxContainer, team: Control, state: GameState, on_open: Callable, on_close: Callable) -> void:
	var foot := _row(box)
	foot.name = "ExecBriefFooter"
	var cash := UiWidgets.make_label("现金 " + ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
	cash.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cash.clip_text = true
	cash.tooltip_text = ThemeFactory.fmt_money(state.cash)
	foot.add_child(cash)
	var last := state.last_month_summary
	if Review.has_profit(last):
		var profit := Review.profit(last)
		var note := UiWidgets.make_label("上月净利 " + ThemeFactory.fmt_compact_money(profit), ThemeFactory.FONT_BODY,
			ThemeFactory.COL_RED_DARK if profit < 0 else ThemeFactory.COL_GREEN_DARK, true)
		foot.add_child(note)
		foot.resized.connect(func() -> void: note.visible = foot.size.x >= 690)
	var report := _button(foot, "ExecOpenReport", "总裁看板", "neutral")
	report.pressed.connect(on_open.bind("report", -1), CONNECT_DEFERRED)
	var scroll := box.get_parent() as ScrollContainer
	if scroll != null:
		var jump := TeamJump.new()
		jump.name = "OfficeJump"
		_style_button(jump, "navy")
		foot.add_child(jump)
		jump.bind_sections(scroll, team)
	var close := _button(foot, "ExecClose", "返回经营", "primary")
	close.pressed.connect(on_close, CONNECT_DEFERRED)


# 页脚会被移出滚动区。用节点方法连接滚动条，重绘后随按钮自动解绑。
class TeamJump extends Button:
	var scroller: ScrollContainer
	var team: Control
	var at_team := false

	func bind_sections(host: ScrollContainer, target: Control) -> void:
		scroller = host
		team = target
		var bar := host.get_v_scroll_bar()
		bar.changed.connect(_sync)
		bar.value_changed.connect(_sync.unbind(1))
		pressed.connect(_jump)
		_sync()

	func _sync() -> void:
		if not is_instance_valid(team) or not is_instance_valid(scroller):
			return
		var bar := scroller.get_v_scroll_bar()
		visible = bar.max_value > bar.page + 2.0
		at_team = bar.value > 0 and (bar.value + bar.page >= bar.max_value - 2.0 or bar.value >= team.position.y - 4.0)
		text = "回到议题" if at_team else "智能授权"

	func _jump() -> void:
		if not is_instance_valid(team) or not is_instance_valid(scroller):
			return
		scroller.scroll_vertical = 0 if at_team else int(team.position.y)


static func _agenda(parent: Control, state: GameState, data: DataLoader, item: Dictionary, story: bool, on_action: Callable, on_open := Callable()) -> void:
	var accent := ThemeFactory.COL_GOLD if story else ThemeFactory.COL_AGENCY
	var ink := ThemeFactory.COL_AMBER_HOVER if story else ThemeFactory.COL_AGENCY_DARK
	var panel := UiWidgets.make_stage_card(accent, ThemeFactory.COL_SURFACE_RAISED)
	panel.name = "OfficeStory" if story else "OfficeMeeting"
	parent.add_child(panel)
	var body := _column(panel)
	var heading := _row(body)
	heading.add_child(UiWidgets.make_icon_badge("mail" if story else "projects", 28))
	_text(heading, "商业故事" if story else "高管会议", ThemeFactory.FONT_SECTION, ink, true)
	var options: Array = item.get("options", [])
	if item.is_empty():
		if story:
			_illustration(body, state.year)
			_text(body, "信箱里暂时没有新信。", ThemeFactory.FONT_CARD_TITLE, ink, true)
			_text(body, "新机会会送到消息中心。忙的时候可以不回复，没有损失。")
		elif state.staff.is_empty():
			var welcome := _row(body)
			welcome.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_protagonist_portrait(state.protagonist_id), 80, accent))
			var invite := _column(welcome)
			_text(invite, "创始人 · " + state.founder_name, ThemeFactory.FONT_HERO, ThemeFactory.COL_TEXT, true)
			_text(invite, "先招一位搭档，一起商量接下来三个月做什么。", ThemeFactory.FONT_BODY)
			var hire := _button(body, "ExecOpenTalent", "招聘第一位员工", "primary")
			hire.pressed.connect(on_open.bind("talent", 1), CONNECT_DEFERRED)
		else:
			_text(body, "本月没有新提案", ThemeFactory.FONT_HERO, ThemeFactory.COL_TEXT, true)
			_text(body, "有合适的研发、销售或培养计划时，团队会在这里提议。", ThemeFactory.FONT_BODY)
		return
	var status := "可回信" if story else "选一项"
	if options.is_empty():
		status = ("已结案" if state.executive_office.story.has("result") else "等待回音") if story else "执行中"
	heading.add_child(UiWidgets.make_badge(status, ThemeFactory.COL_AMBER_SOFT if story else ThemeFactory.COL_AGENCY_SOFT, ink))
	_text(body, String(item.title), ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true)
	_text(body, String(item.text), ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT)
	_text(body, String(item.get("note", "")), ThemeFactory.FONT_META, ink)
	if options.is_empty():
		if not story:
			var elapsed := state.turn_index - int(ExecMeeting.plan(state).start)
			var progress := _row(body)
			for i in ExecMeeting.MONTHS:
				var step := ColorRect.new()
				step.color = accent if i < elapsed else ThemeFactory.COL_AGENCY_SOFT
				step.custom_minimum_size.y = 5
				step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				step.mouse_filter = Control.MOUSE_FILTER_IGNORE
				progress.add_child(step)
		return
	var grid := _grid(body, options.size(), 330)
	var item_id := String(item.id)
	for i in options.size():
		var option: Dictionary = options[i]
		var id := String(option.id)
		var line := PanelContainer.new()
		line.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER_LIGHT, 8, 1, 8, 5))
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(line)
		var row := _row(line)
		var enabled := bool(option.get("enabled", true))
		var detail := String(option.detail)
		if not enabled and not detail.contains("现金不足"):
			detail += " · 现金不足"
		_text(row, detail, ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT if enabled else ThemeFactory.COL_RED_DARK)
		var key := ("ExecStoryChoice" if story else "ExecMeetingChoice") + str(i)
		var style := ("neutral" if id == "pass" else "gold") if story else "agency"
		var btn := _button(row, key, String(option.label), style)
		btn.custom_minimum_size.x = 100
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.set_meta("option_id", id)
		btn.disabled = not enabled
		if enabled:
			_connect_action(btn, on_action, func() -> Dictionary:
				if story:
					return BusinessStories.choose(state, data, item_id, id)
				return ExecMeeting.choose(state, data, item_id, id)
			)


static func _illustration(parent: Control, year: int) -> void:
	var art := TextureRect.new()
	var board_tex: Texture2D = ThemeFactory.get_era_banner_tex(year, "v38_boardroom")
	art.texture = board_tex if board_tex != null else ThemeFactory.get_era_banner_tex(year)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.custom_minimum_size.y = 88
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(art)


static func _delegation(box: VBoxContainer, state: GameState, data: DataLoader, briefs: Array, on_action: Callable, on_open: Callable) -> void:
	var head := _row(box)
	head.add_child(UiWidgets.make_icon_badge("talent", 28))
	var delegated := 0
	var pending := 0
	var cost := 0
	for brief: Dictionary in briefs:
		if brief.delegated:
			delegated += 1
		elif not brief.acted and brief.actionable:
			pending += 1
			cost += int(brief.cost)
	_text(head, "智能授权", ThemeFactory.FONT_SECTION, ThemeFactory.COL_BRAND_NAVY, true)
	if not briefs.is_empty():
		head.add_child(UiWidgets.make_badge("%d / %d 已授权" % [delegated, briefs.size()], ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_GREEN_DARK))
	if not state.staff.is_empty():
		var hire := _button(head, "ExecOpenTalent", "管理团队", "primary" if briefs.is_empty() else "neutral")
		hire.pressed.connect(on_open.bind("talent", 0), CONNECT_DEFERRED)
	if briefs.is_empty():
		_text(box, "在人才中心任命传奇员工后，可以把研发、补货或财务交给高管。会议和回信仍由你决定。", ThemeFactory.FONT_BODY)
		return
	_text(box, "月末自动处理，至少留足 3 个月固定开支。每位高管最多花当时余款的 20%，可随时收回授权。")
	var cards := _grid(box, briefs.size(), 280)
	for brief: Dictionary in briefs:
		_executive(cards, state, data, brief, on_action)
	if pending > 1:
		var bulk := _row(box)
		_text(bulk, "仅采纳以上手动建议，预计支出 " + ThemeFactory.fmt_money(cost), ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT, true)
		var accept := _button(bulk, "ExecAcceptAll", "采纳 %d 条建议" % pending if cost <= state.cash else "请分项审批", "navy")
		accept.disabled = cost > state.cash
		if not accept.disabled:
			_connect_action(accept, on_action, func() -> Dictionary: return ExecBriefSim.execute_all(state, data))


static func _executive(parent: Control, state: GameState, data: DataLoader, brief: Dictionary, on_action: Callable) -> void:
	var role := String(brief.role)
	var delegated := bool(brief.delegated)
	var info := ExecBriefSim.delegation_info(state, role)
	var accent := ThemeFactory.COL_PRIMARY if delegated else ThemeFactory.COL_BORDER
	var panel := UiWidgets.make_stage_card(accent, ThemeFactory.COL_SURFACE_RAISED, false, 12, 8)
	parent.add_child(panel)
	var content := _column(panel)
	var row := _row(content)
	row.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(brief.member), 48, accent))
	var person := _column(row, 2)
	_text(person, "%s · %s" % [role.to_upper(), brief.member_name], ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
	var status := "手动审批" if brief.actionable else "无需审批"
	if brief.acted:
		status = "本月已批"
	_text(person, "%s %d%% · %s" % [brief.fit_label, brief.fit_pct, "代办中" if delegated else status], ThemeFactory.FONT_META,
		ThemeFactory.COL_GREEN_DARK if delegated else ThemeFactory.COL_TEXT_SUB)
	var toggle := _button(row, "ExecDelegate_" + role, "收回授权" if delegated else "开启代办", "neutral" if delegated else "primary")
	toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toggle.tooltip_text = String(brief.role_title) + " · " + String(info.scope)
	_connect_action(toggle, on_action, func() -> Dictionary: return ExecBriefSim.set_delegated(state, role, not delegated))
	_text(content, "自动代办  " + String(info.scope))
	if delegated:
		_text(content, String(info.last), ThemeFactory.FONT_BODY, ThemeFactory.COL_GREEN_DARK, true)
		return
	if brief.acted:
		return
	_text(content, ("本月建议  " if brief.actionable else "") + String(brief.desc), ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT)
	if not brief.actionable:
		return
	var label := String(brief.cta) if brief.can_afford else "现金不足"
	var manual := _button(content, "ExecManual_" + role, label, "agency")
	manual.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	manual.disabled = not brief.can_afford
	if not manual.disabled:
		_connect_action(manual, on_action, func() -> Dictionary: return ExecBriefSim.execute_brief(state, data, role))


# 手机展开后面板可能仍处于同一宽度上限，因此同时监听窗口和内容宽度。
class OfficeGrid extends GridContainer:
	var slots: int
	var min_span: int
	var is_agenda: bool

	func _ready() -> void:
		add_theme_constant_override("h_separation", 10)
		add_theme_constant_override("v_separation", 8)
		resized.connect(_fit)
		if is_agenda:
			get_viewport().size_changed.connect(_fit)
		_fit()

	func _fit() -> void:
		if not is_inside_tree():
			return
		var phone := is_agenda and ThemeFactory.touch_mode_active and get_viewport_rect().size.aspect() > 1.8
		columns = slots if not phone and size.x >= slots * min_span else 1


static func _grid(parent: Control, count: int, span: int, agenda := false) -> GridContainer:
	var grid := OfficeGrid.new()
	grid.slots = count
	grid.min_span = span
	grid.is_agenda = agenda
	parent.add_child(grid)
	return grid


static func _column(parent: Control, gap := 6) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", gap)
	parent.add_child(col)
	return col


static func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	return row


static func _text(parent: Control, text: String, size: int = ThemeFactory.FONT_META, color: Color = ThemeFactory.COL_TEXT_SUB, bold: bool = false) -> void:
	if text.is_empty():
		return
	var label := UiWidgets.make_label(text, size, color, bold)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)


static func _button(parent: Control, key: String, label: String, style: String) -> Button:
	var button := Button.new()
	button.name = key
	button.text = label
	_style_button(button, style)
	parent.add_child(button)
	return button


static func _style_button(button: Button, style: String) -> void:
	button.custom_minimum_size.y = ThemeFactory.eff_btn_height(34.0)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ThemeFactory.style_role_button(button, style, 8)
	button.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(ThemeFactory.FONT_BODY))


static func _connect_action(button: Button, on_action: Callable, execute: Callable) -> void:
	# 等触控事件分发结束再重绘面板，已离树的旧控件不能再次发起操作。
	button.pressed.connect(func() -> void:
		if button.disabled or not button.is_visible_in_tree():
			return
		button.disabled = true
		var result: Dictionary = execute.call()
		if on_action.is_valid():
			on_action.call(result, "stamp" if result.get("ok", false) else "alert")
	, CONNECT_DEFERRED)
