class_name HofProgressView
extends RefCounted

# 名人堂 23 项商业成就四段渐进视图（谜面 / 风声 / 临门 / 铭文 + 5 档筛选胶囊）

static var _filter_key: String = "all"


static func reset_view_state() -> void:
	_filter_key = "all"


static func render_achievements_tab(
	body: VBoxContainer,
	unlocked_map: Dictionary,
	unlocked_cnt: int,
	total_ach: int,
	state: GameState = null,
	data: DataLoader = null,
	on_refresh: Callable = Callable(),
	profile_full: Dictionary = {}
) -> void:
	var pct: int = int(round(float(unlocked_cnt) * 100.0 / float(maxi(1, total_ach))))
	var prog_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE)
	body.add_child(prog_card)
	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	prog_card.add_child(pv)

	var ph: HBoxContainer = HBoxContainer.new()
	ph.add_theme_constant_override("separation", 8)
	pv.add_child(ph)
	var pl: Label = UiWidgets.make_label("商业传奇成就收集进度", 14, ThemeFactory.COL_TEXT, true)
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(pl)
	var st_lbl_ach: String = "Steam 成就已同步" if PlatformBridge.is_steam_active() else "本地档案已就绪"
	ph.add_child(UiWidgets.make_badge(st_lbl_ach, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))
	ph.add_child(UiWidgets.make_badge("成就同步: %d/%d" % [unlocked_cnt, total_ach], ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	ph.add_child(UiWidgets.make_label("%d / %d（%d%%）" % [unlocked_cnt, total_ach, pct], 13, ThemeFactory.COL_GOLD_DARK, true))

	var pb: ProgressBar = ProgressBar.new()
	pb.max_value = float(maxi(1, total_ach))
	pb.value = float(unlocked_cnt)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 10)
	pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 5, 0, 0, 0))
	pv.add_child(pb)

	# 5 档筛选胶囊（全部 / 进度 / 故事 / 隐藏 / 已解锁）
	if on_refresh.is_valid():
		var f_row: HFlowContainer = HFlowContainer.new()
		f_row.add_theme_constant_override("h_separation", 6)
		f_row.add_theme_constant_override("v_separation", 6)
		body.add_child(f_row)
		for fd in [{"k": "all", "l": "全部"}, {"k": "progress", "l": "进度"}, {"k": "story", "l": "故事"}, {"k": "hidden", "l": "隐藏"}, {"k": "done", "l": "已解锁"}]:
			var fk: String = String(fd["k"])
			var bf: Button = Button.new()
			bf.text = String(fd["l"])
			bf.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28))
			bf.mouse_filter = Control.MOUSE_FILTER_PASS
			if _filter_key == fk:
				ThemeFactory.style_accent_button(bf, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
			else:
				ThemeFactory.style_ghost_button(bf, ThemeFactory.COL_TEXT_SUB, 8)
			bf.pressed.connect(func() -> void: _filter_key = fk; on_refresh.call())
			f_row.add_child(bf)

	var prof_stub: Dictionary = profile_full.duplicate(true) if not profile_full.is_empty() else {}
	prof_stub["achievements"] = unlocked_map
	var prog_map: Dictionary = ProfileStore.achievement_progress(state, data, prof_stub) if state != null else {}

	var vp_w_hof: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w_hof, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)

	for ach_v in ProfileStore.ACHIEVEMENTS:
		var ach: Dictionary = ach_v as Dictionary
		var aid: String = String(ach.get("id", ""))
		var atype: String = String(ach.get("type", "progress"))
		var done: bool = unlocked_map.has(aid) and (bool(unlocked_map[aid]) if unlocked_map[aid] is bool else not String(unlocked_map[aid]).is_empty())
		if _filter_key == "done" and not done:
			continue
		if _filter_key in ["progress", "story", "hidden"] and atype != _filter_key:
			continue

		var pr: Dictionary = prog_map.get(aid, {"pct": 1.0 if done else 0.0, "stage": 3 if done else 0, "vars": {}}) as Dictionary
		var stg: int = 3 if done else int(pr.get("stage", 0))
		var card_bg: Color = ThemeFactory.COL_AMBER_SOFT if done else (ThemeFactory.COL_HINT_RUMOR_SOFT if stg >= 2 else ThemeFactory.COL_SURFACE_ALT)
		var card_acc: Color = ThemeFactory.COL_GOLD if done else (ThemeFactory.COL_HINT_RUMOR if stg >= 2 else (ThemeFactory.COL_AGENCY if stg == 1 else ThemeFactory.COL_BORDER))
		var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(card_acc, card_bg, done, 12, 9)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var icon_name: String = String(ach.get("icon", "report"))
		var tex: Texture2D = ThemeFactory.get_icon(icon_name)
		if tex == null:
			tex = ThemeFactory.get_icon("projects")
		row.add_child(HallOfFamePanel.MetalMedal.new(done, tex, ThemeFactory.COL_GOLD))

		var tv: VBoxContainer = VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 4)
		row.add_child(tv)

		var top_r: HBoxContainer = HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		tv.add_child(top_r)
		var show_title: String = String(ach.get("hidden_title", "？？？")) if (atype == "hidden" and not done) else String(ach.get("title", aid))
		var tl: Label = UiWidgets.make_label(show_title, 14, ThemeFactory.COL_TEXT if (done or stg >= 1) else ThemeFactory.COL_MUTED, true)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(tl)

		var stg_badge_txt: String = "未触发"
		var stg_bg: Color = ThemeFactory.COL_SURFACE_SOFT
		var stg_fg: Color = ThemeFactory.COL_MUTED
		if done:
			var raw_v: Variant = unlocked_map.get(aid, true)
			stg_badge_txt = String(raw_v) if (raw_v is String and not String(raw_v).is_empty() and String(raw_v) != "true") else "已解锁"
			stg_bg = ThemeFactory.COL_GOLD
			stg_fg = Color.WHITE
		elif stg == 2:
			stg_badge_txt = "临门 %d%%" % int(round(float(pr.get("pct", 0.75)) * 100.0))
			stg_bg = ThemeFactory.COL_HINT_RUMOR
			stg_fg = Color.WHITE
		elif stg == 1:
			stg_badge_txt = "风声 %d%%" % int(round(float(pr.get("pct", 0.40)) * 100.0))
			stg_bg = ThemeFactory.COL_AGENCY_SOFT
			stg_fg = ThemeFactory.COL_AGENCY_DARK
		top_r.add_child(UiWidgets.make_badge(stg_badge_txt, stg_bg, stg_fg))

		var line_txt: String = ProfileStore.format_achievement_line(ach, pr)
		var dl: Label = UiWidgets.make_label(line_txt, 12, ThemeFactory.COL_TEXT_SUB if (done or stg >= 1) else ThemeFactory.COL_MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(dl)

		if not done and stg >= 1:
			var apb: ProgressBar = ProgressBar.new()
			apb.max_value = 100.0
			apb.value = float(clampi(int(round(float(pr.get("pct", 0.0)) * 100.0)), 0, 99))
			apb.show_percentage = false
			apb.custom_minimum_size = Vector2(0, 6)
			apb.add_theme_stylebox_override("fill", ThemeFactory.make_box(card_acc, Color(0, 0, 0, 0), 3, 0, 0, 0))
			tv.add_child(apb)
