class_name InboxPanel
extends RefCounted

# 重要消息中心：留存挖角、员工跳槽、时代大事件与重大经营快报，支持分类筛选、单条删除与一键清空（Opt1 零裸色值）

static var filter_mode: String = "all"


static func reset_view_state() -> void:
	filter_mode = "all"


static func render(
	body: VBoxContainer,
	state: GameState,
	on_refresh: Callable,
	on_changed: Callable = Callable(),
	on_open_panel: Callable = Callable()
) -> void:
	if state == null:
		body.add_child(UiWidgets.make_empty_state("暂无消息记录", "进入游戏后将自动归档重要情报。"))
		return

	var all_msgs: Array = state.inbox_messages
	var cnt_talent: int = 0
	var cnt_event: int = 0
	var cnt_biz: int = 0
	for m_raw in all_msgs:
		var cat_k: String = String((m_raw as Dictionary).get("category", "biz"))
		if cat_k == "talent":
			cnt_talent += 1
		elif cat_k == "event":
			cnt_event += 1
		else:
			cnt_biz += 1

	# 顶部筛选与批量清理栏
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 10, 6))
	body.add_child(top_bar)
	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 8)
	top_bar.add_child(thb)

	var pills: Array = [
		{"id": "all", "label": "全部 (%d)" % all_msgs.size(), "accent": ThemeFactory.COL_PRIMARY},
		{"id": "talent", "label": "挖角/跳槽 (%d)" % cnt_talent, "accent": ThemeFactory.COL_RED},
		{"id": "event", "label": "时代大事件 (%d)" % cnt_event, "accent": ThemeFactory.COL_GOLD},
		{"id": "biz", "label": "经营快报 (%d)" % cnt_biz, "accent": ThemeFactory.COL_AGENCY},
	]
	var pill_bar: Control = UiWidgets.make_filter_pill_bar(pills, filter_mode, func(sel_f: Variant) -> void:
		filter_mode = String(sel_f)
		if on_refresh.is_valid():
			on_refresh.call()
	, ThemeFactory.COL_PRIMARY, true)
	pill_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thb.add_child(pill_bar)

	var filtered: Array = []
	for m_raw2 in all_msgs:
		var md: Dictionary = m_raw2 as Dictionary
		if filter_mode == "all" or String(md.get("category", "biz")) == filter_mode:
			filtered.append(md)

	if not filtered.is_empty():
		var clr_lbl: String = "清空全部" if filter_mode == "all" else "清空此类"
		var b_clr: Button = UiWidgets.make_confirm_action_button(
			clr_lbl,
			"确认清空?",
			func() -> void:
				state.clear_inbox_messages(filter_mode)
				if on_changed.is_valid():
					on_changed.call()
				if on_refresh.is_valid():
					on_refresh.call(),
			"ghost_danger",
			3.0,
			28.0
		)
		b_clr.name = "InboxClearBtn"
		b_clr.tooltip_text = "删除当前视图下的全部 %d 条消息（再次点击确认）" % filtered.size()
		b_clr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		thb.add_child(b_clr)

	if filtered.is_empty():
		var empty_t: String = "暂无重要消息记录" if all_msgs.is_empty() else "当前分类下暂无消息"
		var empty_s: String = "后续发生挖角谈判、员工跳槽、时代大事件或重大经营快报时，将自动归档在此供随时查阅与删除。" if all_msgs.is_empty() else "可切换「全部」查看其他类别的重要消息。"
		body.add_child(UiWidgets.make_empty_state(empty_t, empty_s))
		return

	# 消息列表卡片（最新在前，支持单条删除）
	for item_raw in filtered:
		var it: Dictionary = item_raw as Dictionary
		var msg_id: int = int(it.get("id", -1))
		var sev: String = String(it.get("severity", "info"))
		var is_unread: bool = not bool(it.get("read", true))
		var accent_c: Color = ThemeFactory.COL_RED if sev == "danger" else (ThemeFactory.COL_GOLD if sev == "gold" else ThemeFactory.COL_AGENCY)
		var bg_c: Color = ThemeFactory.COL_SURFACE_DANGER if sev == "danger" else (ThemeFactory.COL_SURFACE_WARNING if sev == "gold" else ThemeFactory.COL_SURFACE_RAISED)
		var tag_bg: Color = ThemeFactory.COL_RED_SOFT if sev == "danger" else (ThemeFactory.COL_AMBER_SOFT if sev == "gold" else ThemeFactory.COL_AGENCY_SOFT)
		var tag_fg: Color = ThemeFactory.COL_RED_DARK if sev == "danger" else (ThemeFactory.COL_AMBER_HOVER if sev == "gold" else ThemeFactory.COL_AGENCY_DARK)

		var card: PanelContainer = UiWidgets.make_card(accent_c, bg_c)
		card.name = "InboxMsgCard_%d" % msg_id
		body.add_child(card)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 5)
		card.add_child(cv)

		var hdr: HBoxContainer = HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 8)
		cv.add_child(hdr)

		var tag_s: String = String(it.get("tag", "消息"))
		hdr.add_child(UiWidgets.make_badge(tag_s, tag_bg, tag_fg))
		if is_unread:
			hdr.add_child(UiWidgets.make_badge("新", ThemeFactory.COL_RED, Color.WHITE))

		var title_l: Label = UiWidgets.make_label(String(it.get("title", tag_s)), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_l.clip_text = true
		title_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hdr.add_child(title_l)

		var date_l: Label = UiWidgets.make_label(String(it.get("date", "")), ThemeFactory.FONT_META, ThemeFactory.COL_MUTED)
		date_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hdr.add_child(date_l)

		var act_p: String = String(it.get("action_panel", ""))
		if not act_p.is_empty() and on_open_panel.is_valid():
			var act_a: int = int(it.get("action_arg", -1))
			var act_l: String = String(it.get("action_label", "前往处理 →"))
			var b_go: Button = Button.new()
			b_go.name = "InboxJumpBtn_%d" % msg_id
			b_go.text = act_l if not act_l.is_empty() else "前往处理 →"
			b_go.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(26.0))
			b_go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b_go.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			ThemeFactory.style_ghost_button(b_go, accent_c, 6)
			UiWidgets.attach_button_juice(b_go)
			var p_cap: String = act_p
			var a_cap: int = act_a
			b_go.pressed.connect(func() -> void:
				state.mark_all_inbox_read()
				if on_changed.is_valid():
					on_changed.call()
				on_open_panel.call(p_cap, a_cap)
			)
			hdr.add_child(b_go)

		var b_del: Button = Button.new()
		b_del.name = "InboxDelBtn_%d" % msg_id
		b_del.text = "删除"
		b_del.tooltip_text = "删除此条消息记录"
		b_del.custom_minimum_size = Vector2(54, ThemeFactory.eff_btn_height(26.0))
		b_del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b_del.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		ThemeFactory.style_ghost_button(b_del, ThemeFactory.COL_RED, 6)
		UiWidgets.attach_button_juice(b_del)
		var id_cap: int = msg_id
		b_del.pressed.connect(func() -> void:
			state.delete_inbox_message(id_cap)
			if on_changed.is_valid():
				on_changed.call()
			if on_refresh.is_valid():
				on_refresh.call()
		)
		hdr.add_child(b_del)

		var txt_s: String = String(it.get("text", "")).strip_edges()
		if not txt_s.is_empty() and txt_s != String(it.get("title", "")):
			var body_l: Label = UiWidgets.make_label(txt_s, ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
			body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cv.add_child(body_l)
