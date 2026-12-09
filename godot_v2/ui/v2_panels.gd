class_name V2Panels
extends RefCounted


static func render_stocks(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	selected_stock_id: int,
	on_select: Callable,
	on_action: Callable
) -> void:
	FinancePanel.render_stocks(box, state, data, selected_stock_id, on_select, on_action)


# ==============================================================================
# 3. 时代大事件战略抉择弹窗
# ==============================================================================
static func render_era_event(box: VBoxContainer, state: GameState, on_choose: Callable) -> void:
	var ev: Dictionary = state.pending_era_event
	if ev.is_empty():
		return
	var ev_year: int = int(ev.get("year", state.year))
	var b_tex: Texture2D = ThemeFactory.get_era_banner_tex(ev_year)
	if b_tex != null:
		var art_frame: PanelContainer = PanelContainer.new()
		art_frame.custom_minimum_size = Vector2(0, 134)
		art_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		art_frame.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#1C2421"), ThemeFactory.COL_AMBER, 12, 2, 2, 2, 6))
		box.add_child(art_frame)
		var tr: TextureRect = TextureRect.new()
		tr.texture = b_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art_frame.add_child(tr)

	var banner: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
	box.add_child(banner)
	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 5)
	banner.add_child(bv)
	var era_badge: PanelContainer = UiWidgets.make_badge("%d年%02d月 · 中关村时代号外" % [int(ev.get("year", state.year)), int(ev.get("month", state.month))], ThemeFactory.COL_AMBER, Color.WHITE)
	era_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bv.add_child(era_badge)
	var era_ttl: Label = UiWidgets.make_label(String(ev.get("title", "")), 19, ThemeFactory.COL_TEXT, true)
	era_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	era_ttl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(era_ttl)
	var dl: Label = UiWidgets.make_label(String(ev.get("desc", "")), 13, ThemeFactory.COL_TEXT_SUB)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(dl)

	box.add_child(UiWidgets.make_label("请选择贵公司的时代应对战略：", 13, ThemeFactory.COL_TEXT, true))
	var choices: Array = ev.get("choices", [])
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var raw_lbl: String = String(ch.get("label", "确定")).replace("-¥", "−¥").replace("- ", "−")
		var accent_c: Color = ThemeFactory.COL_PRIMARY if i == 0 else ThemeFactory.COL_GREEN_DARK
		var main_title: String = raw_lbl
		var effect_chips: Array = []
		var lp: int = raw_lbl.find("（")
		var rp: int = raw_lbl.rfind("）")
		if lp < 0:
			lp = raw_lbl.find("(")
			rp = raw_lbl.rfind(")")
		if lp > 0 and rp > lp:
			main_title = raw_lbl.left(lp).strip_edges()
			var inner_s: String = raw_lbl.substr(lp + 1, rp - lp - 1)
			# 严禁按英文逗号分割（会拆断 ¥6,000 千分位！），仅按中文逗号/顿号/中点/分号分割
			for tok in inner_s.replace("，", "·").replace("、", "·").replace("；", "·").replace(", ", "·").split("·"):
				var ts: String = tok.strip_edges()
				if not ts.is_empty():
					effect_chips.append(ts)

		var dec_card: PanelContainer = UiWidgets.make_card(accent_c, ThemeFactory.COL_SURFACE)
		box.add_child(dec_card)
		var dh: HBoxContainer = HBoxContainer.new()
		dh.add_theme_constant_override("separation", 12)
		dec_card.add_child(dh)

		var dv: VBoxContainer = VBoxContainer.new()
		dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dv.add_theme_constant_override("separation", 5)
		dh.add_child(dv)
		var mt_lbl: Label = UiWidgets.make_label(main_title, 14, ThemeFactory.COL_TEXT, true)
		mt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(mt_lbl)
		if not effect_chips.is_empty():
			var chip_h: HFlowContainer = HFlowContainer.new()
			chip_h.add_theme_constant_override("h_separation", 6)
			chip_h.add_theme_constant_override("v_separation", 4)
			dv.add_child(chip_h)
			for cs in effect_chips:
				var c_str: String = String(cs)
				var is_cost: bool = c_str.contains("−") or c_str.contains("-")
				var bg_c: Color = ThemeFactory.COL_RED_SOFT if is_cost else (ThemeFactory.COL_AMBER_SOFT if c_str.contains("声望") else ThemeFactory.COL_PRIMARY_SOFT)
				var fg_c: Color = ThemeFactory.COL_RED_DARK if is_cost else (ThemeFactory.COL_AMBER_HOVER if c_str.contains("声望") else ThemeFactory.COL_PRIMARY)
				chip_h.add_child(UiWidgets.make_badge(c_str, bg_c, fg_c))

		var aff_era: Dictionary = ProgressionSim.era_choice_affordability(state, choices, i)
		var can_pick: bool = bool(aff_era.get("allowed", true))
		var em_debt: int = int(aff_era.get("emergency_debt", 0))
		if not can_pick:
			var wl1: Label = UiWidgets.make_label("⚠ " + String(aff_era.get("reason", "现金不足")), 11, ThemeFactory.COL_RED_DARK, true)
			wl1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wl1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dv.add_child(wl1)
		elif em_debt > 0:
			var wl2: Label = UiWidgets.make_label("当前现金 %s（不足部分自动转过桥贷 %s，避免破产）" % [ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.fmt_compact_money(em_debt)], 11, ThemeFactory.COL_AMBER_HOVER, true)
			wl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dv.add_child(wl2)

		var cb: Button = Button.new()
		cb.text = "现金不足" if not can_pick else "拍板执行 →"
		cb.disabled = not can_pick
		cb.custom_minimum_size = Vector2(124, 38)
		cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ThemeFactory.style_accent_button(cb, accent_c, accent_c.lightened(0.1), Color.WHITE, 10)
		if can_pick:
			UiWidgets.attach_button_juice(cb)
		var ci: int = i
		cb.pressed.connect(func() -> void: on_choose.call(ci))
		dh.add_child(cb)


static func render_saves(box: VBoxContainer, state: GameState, on_save_slot: Callable, on_load_slot: Callable, on_retire: Callable) -> void:
	SettingsSavesPanel.render_saves(box, state, on_save_slot, on_load_slot, on_retire)


static func render_settings(
	box: VBoxContainer,
	audio: AudioSynth,
	in_game: bool,
	on_sync_hud: Callable,
	on_replay_intro: Callable,
	on_return_title: Callable,
	on_quit_app: Callable,
	on_open_hof: Callable = Callable(),
	on_open_credits: Callable = Callable(),
	on_open_saves: Callable = Callable()
) -> void:
	SettingsSavesPanel.render_settings(box, audio, in_game, on_sync_hud, on_replay_intro, on_return_title, on_quit_app, on_open_hof, on_open_credits, on_open_saves)


static func render_ending(box: VBoxContainer, state: GameState, data: DataLoader, on_restart: Callable, on_continue: Callable, on_open_hof: Callable = Callable()) -> void:
	SettingsSavesPanel.render_ending(box, state, data, on_restart, on_continue, on_open_hof)


static func render_newspaper(
	box: VBoxContainer,
	state: GameState,
	_data: DataLoader,
	issue_idx: int,
	on_select_issue: Callable
) -> void:
	NewspaperPanel.render_newspaper(box, state, _data, issue_idx, on_select_issue)


# ==============================================================================
# 7. NPC 员工主动敲门汇报对话抉择弹窗（致敬 1996 DOS 人物个性互动）
# ==============================================================================
static func render_npc_event(box: VBoxContainer, state: GameState, on_choose: Callable) -> void:
	var ev: Dictionary = state.pending_npc_event
	if ev.is_empty():
		return
	var member: Dictionary = ev.get("staff_member", {})
	var ev_kind: String = String(ev.get("kind", ""))
	var is_crisis: bool = ev_kind == "poach_crisis"
	var is_rival_bid: bool = ev_kind == "rival_product_bid"
	var is_visitor: bool = ev_kind.begins_with("visitor_") or int(ev.get("staff_id", -1)) < 0
	var accent: Color = ThemeFactory.COL_RED if is_crisis else (ThemeFactory.COL_AMBER if is_rival_bid else ThemeFactory.COL_PRIMARY)

	var hero_card: PanelContainer = UiWidgets.make_card(accent, ThemeFactory.COL_RED_SOFT if is_crisis else (ThemeFactory.COL_AMBER_SOFT if is_rival_bid else ThemeFactory.COL_PRIMARY_SOFT))
	box.add_child(hero_card)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero_card.add_child(hh)

	hh.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(member), 80, accent, 14))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 6)
	hh.add_child(hv)

	var ttl_l: Label = UiWidgets.make_label(String(ev.get("title", "员工汇报")), 16, ThemeFactory.COL_TEXT, true)
	ttl_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(ttl_l)

	var meta_flow: HFlowContainer = HFlowContainer.new()
	meta_flow.add_theme_constant_override("h_separation", 8)
	meta_flow.add_theme_constant_override("v_separation", 4)
	hv.add_child(meta_flow)
	if is_rival_bid:
		meta_flow.add_child(UiWidgets.make_badge("友商掌门 · 代理与版权洽购", ThemeFactory.COL_AMBER, Color.WHITE))
		meta_flow.add_child(UiWidgets.make_badge("当前现金 %s" % ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.COL_SURFACE, ThemeFactory.COL_TEXT_SUB))
	elif is_visitor:
		meta_flow.add_child(UiWidgets.make_badge(NpcEventSim.personality_tag(member), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		meta_flow.add_child(UiWidgets.make_badge("外部商界贵宾 · 会客室洽谈", ThemeFactory.COL_SURFACE, ThemeFactory.COL_TEXT_SUB))
		meta_flow.add_child(UiWidgets.make_badge("当前现金 %s" % ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.COL_SURFACE, ThemeFactory.COL_TEXT_SUB))
	else:
		meta_flow.add_child(UiWidgets.make_badge(NpcEventSim.personality_tag(member), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		var st_lbl: Label = UiWidgets.make_label("技术 %d · 商务 %d · 忠诚 %d · 月薪 ¥%d" % [
			int(member.get("tech_skill", 65)),
			int(member.get("biz_skill", 65)),
			int(member.get("loyalty", 75)),
			int(member.get("monthly_salary", 600)),
		], 12, ThemeFactory.COL_MUTED, true)
		st_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		meta_flow.add_child(st_lbl)

	var dlg_box: PanelContainer = PanelContainer.new()
	dlg_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlg_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FFFDF7"), ThemeFactory.COL_CARD_BORDER, 10, 1, 12, 7))
	hv.add_child(dlg_box)
	var dlg_s: String = String(ev.get("dialogue", "")).strip_edges().trim_prefix("\"").trim_suffix("\"").trim_prefix("“").trim_suffix("”")
	var dlg: Label = UiWidgets.make_label("「%s」" % dlg_s, 13, ThemeFactory.COL_TEXT)
	dlg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_box.add_child(dlg)

	var choices: Array = ev.get("choices", [])
	var has_free_ch: bool = false
	for chk0 in choices:
		if int((chk0 as Dictionary).get("cost", 0)) <= 0:
			has_free_ch = true
			break
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var cc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if i == 0 else (ThemeFactory.COL_AMBER if (is_rival_bid and i == 1) else ThemeFactory.COL_BORDER), ThemeFactory.COL_SURFACE)
		box.add_child(cc)
		var ch_h: HBoxContainer = HBoxContainer.new()
		ch_h.add_theme_constant_override("separation", 12)
		cc.add_child(ch_h)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 3)
		ch_h.add_child(cv)
		var clbl: Label = UiWidgets.make_label(String(ch.get("label", "方案")), 14, ThemeFactory.COL_TEXT, true)
		clbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(clbl)
		var cd: Label = UiWidgets.make_label(String(ch.get("desc", "")), 12, ThemeFactory.COL_MUTED)
		cd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(cd)

		var ch_cost: int = int(ch.get("cost", 0))
		var btn: Button = Button.new()
		btn.text = "拍板执行 →"
		btn.custom_minimum_size = Vector2(122, 38)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if i == 0:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		elif is_rival_bid and i == 1:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		else:
			ThemeFactory.style_role_button(btn, "navy")
		if ch_cost > 0 and has_free_ch:
			UiWidgets.apply_affordability(btn, state.cash, ch_cost)
		if not btn.disabled:
			UiWidgets.attach_button_juice(btn)
		var ci: int = i
		btn.pressed.connect(func() -> void: on_choose.call(ci))
		ch_h.add_child(btn)


# ==============================================================================
# 8. 办公室一对一员工交谈与羁绊培养面板（点击实景员工头像或人才卡直达）
# ==============================================================================
static func render_staff_chat(
	box: VBoxContainer,
	state: GameState,
	talent_id: int,
	on_action: Callable
) -> void:
	var member: Dictionary = {}
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			member = m
			break
	if member.is_empty():
		box.add_child(UiWidgets.make_label("该员工当前不在办公室。", 13, ThemeFactory.COL_MUTED))
		return

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 131 + talent_id * 17 + int(member.get("affection", 40)) * 7

	var aff: int = int(member.get("affection", 40))
	var is_partner: bool = aff >= 80
	var chatted: bool = int(member.get("last_chat_turn", -99)) == state.turn_index
	var room_s: String = String(member.get("room", "lab"))
	var accent: Color = ThemeFactory.COL_AMBER if is_partner else ThemeFactory.COL_PRIMARY

	var hero: PanelContainer = UiWidgets.make_card(accent, ThemeFactory.COL_AMBER_SOFT if is_partner else ThemeFactory.COL_PRIMARY_SOFT)
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 16)
	hero.add_child(hh)
	hh.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(member), 84, accent, 16))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 5)
	hh.add_child(hv)

	var nh: HBoxContainer = HBoxContainer.new()
	nh.add_theme_constant_override("separation", 8)
	hv.add_child(nh)
	nh.add_child(UiWidgets.make_label("%s · %s" % [String(member["name"]), String(TalentSim.ROOM_LABELS.get(room_s, "研发室"))], 18, ThemeFactory.COL_TEXT, true))
	nh.add_child(UiWidgets.make_badge(NpcEventSim.personality_tag(member), Color.WHITE, accent.darkened(0.15)))
	if is_partner:
		nh.add_child(UiWidgets.make_badge("★ 创业合伙人 (+8%常驻)", ThemeFactory.COL_AMBER_HOVER, Color.WHITE))

	var raw_q: String = NpcEventSim.staff_dialogue_line(state, member).strip_edges()
	raw_q = raw_q.replace("“", "").replace("”", "").replace("\"", "").replace("「", "").replace("」", "")
	var quote_box: PanelContainer = PanelContainer.new()
	var q_sb: StyleBoxFlat = ThemeFactory.make_box(Color("#FFFDF9"), accent.lightened(0.45), 9, 1, 12, 7)
	q_sb.border_width_left = 3
	q_sb.border_color = accent
	quote_box.add_theme_stylebox_override("panel", q_sb)
	hv.add_child(quote_box)
	var dlg: Label = UiWidgets.make_label("「%s」" % raw_q, 13, ThemeFactory.COL_TEXT)
	dlg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote_box.add_child(dlg)

	var loy_v: int = int(member.get("loyalty", 75))
	var stat_h: HBoxContainer = HBoxContainer.new()
	stat_h.add_theme_constant_override("separation", 14)
	hv.add_child(stat_h)
	stat_h.add_child(UiWidgets.make_label("技术 %d · 商务 %d" % [
		int(member.get("tech_skill", 65)), int(member.get("biz_skill", 65))
	], 12, ThemeFactory.COL_TEXT, true))
	var sp_s: Control = Control.new()
	sp_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_h.add_child(sp_s)
	stat_h.add_child(UiWidgets.make_label("本月已互动（下月刷新）" if chatted else "本月可进行 1 次深度互动", 11, ThemeFactory.COL_MUTED if chatted else ThemeFactory.COL_GREEN_DARK, true))

	# 忠诚度 & 带金色 80 门槛刻度线的合伙默契进度条
	var bars_h: HBoxContainer = HBoxContainer.new()
	bars_h.add_theme_constant_override("separation", 16)
	hv.add_child(bars_h)
	var loy_bar: HBoxContainer = UiWidgets.make_stat_bar("忠诚度", loy_v, 100, ThemeFactory.COL_GREEN_DARK if loy_v >= 75 else (ThemeFactory.COL_AMBER_HOVER if loy_v >= 55 else ThemeFactory.COL_RED_DARK))
	loy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loy_bar.size_flags_vertical = Control.SIZE_SHRINK_END
	bars_h.add_child(loy_bar)
	var aff_bar: UiWidgets.MilestoneBar = UiWidgets.MilestoneBar.new("合伙默契", aff, 100, 80, "★80合伙人", ThemeFactory.COL_AMBER_HOVER if is_partner else Color("#6D28D9"))
	bars_h.add_child(aff_bar)

	# 2x2 老板主动互动选项卡片（主次分明：推荐免费谈心主推实色，付费项采用精致描边色块降噪）
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)

	var c_din: int = NpcEventSim.staff_dinner_cost(state)
	var c_mis: int = NpcEventSim.staff_mission_cost(state)
	var c_mis_s: String = ThemeFactory.fmt_money(c_mis)
	var mission_desc: String = "批 %s 攻坚补贴：主力研发进度立刻 +11%% 且技术 +1！" % c_mis_s if room_s == "lab" else ("批 %s 跑单费：立刻带回 1 张 1.12× 溢价大客户订单！" % c_mis_s if room_s == "sales" else "批 %s 内务统筹费：全员忠诚 +3、公司声望 +2！" % c_mis_s)
	var c_trn: int = NpcEventSim.train_cost(state)
	var room_mis_used: bool = int(state.mission_used_turns.get(String(member.get("room", "lab")), -99)) == state.turn_index
	var acts: Array = [
		{"id": "heart_talk", "title": "深入谈心 · 共话蓝图", "cost_val": 0, "cost": "免费 · 推荐", "desc": "倾听员工心声，忠诚 +6~10、默契 +12，有概率激发额外研发/口碑灵感。", "btn": "促膝长谈", "col": Color("#6D28D9"), "primary": true, "lock": chatted},
		{"id": "dinner_bonus", "title": "海淀涮羊肉 + 绩效红包", "cost_val": c_din, "cost": ThemeFactory.fmt_money(c_din), "desc": "拉近干群关系最快途径：忠诚大涨 +16、默契 +18，加速解锁创业合伙人！", "btn": "请客发红包", "col": ThemeFactory.COL_AMBER_HOVER, "primary": false, "lock": chatted},
		{"id": "assign_mission", "title": "委派专项攻坚任务", "cost_val": c_mis, "cost": ThemeFactory.fmt_money(c_mis), "desc": mission_desc + "（每部门每月限 1 次）", "btn": "下达攻坚令", "col": ThemeFactory.COL_GREEN_DARK, "primary": false, "lock": chatted or room_mis_used},
		{"id": "train", "title": "中关村夜校专项进修", "cost_val": c_trn, "cost": ThemeFactory.fmt_money(c_trn), "desc": "系统化进修提升核心专业能力 +4、忠诚 +6（独立于本月谈话次数）。", "btn": "安排进修", "col": ThemeFactory.COL_PRIMARY, "primary": false, "lock": int(member.get("last_trained_turn", -99)) == state.turn_index},
	]
	for ac in acts:
		var is_prim: bool = bool(ac.get("primary", false))
		var cc: PanelContainer = UiWidgets.make_card(ac["col"], Color("#FAF7FF") if is_prim else ThemeFactory.COL_SURFACE)
		cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cc)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		cc.add_child(cv)
		var th: HBoxContainer = HBoxContainer.new()
		cv.add_child(th)
		var tl: Label = UiWidgets.make_label(String(ac["title"]), 14, ThemeFactory.COL_TEXT, true)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(tl)
		th.add_child(UiWidgets.make_badge(String(ac["cost"]), Color("#EDE9FE") if is_prim else ThemeFactory.COL_SURFACE_SOFT, ac["col"]))
		var dl: Label = UiWidgets.make_label(String(ac["desc"]), 12, ThemeFactory.COL_MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(0, 34)
		cv.add_child(dl)
		var b: Button = Button.new()
		b.text = "本月已完成" if bool(ac["lock"]) else String(ac["btn"])
		b.disabled = bool(ac["lock"])
		if not b.disabled:
			if is_prim:
				ThemeFactory.style_accent_button(b, ac["col"], (ac["col"] as Color).lightened(0.1))
			else:
				ThemeFactory.style_ghost_button(b, ac["col"], 10)
			if int(ac["cost_val"]) > 0:
				UiWidgets.apply_affordability(b, state.cash, int(ac["cost_val"]))
		var aid: String = String(ac["id"])
		b.pressed.connect(func() -> void: on_action.call(NpcEventSim.interact_with_staff(state, talent_id, aid, rng), "fanfare"))
		cv.add_child(b)


# ==============================================================================
# 9. 中关村友商掌门登门谈判面板（黑白双路径商业外交）
# ==============================================================================
static func render_rival_interact(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	rival_id: int,
	on_action: Callable
) -> void:
	var rv: Dictionary = {}
	for r in state.rivals:
		if int(r.get("id", -1)) == rival_id:
			rv = r
			break
	if rv.is_empty():
		box.add_child(UiWidgets.make_label("未找到该中关村企业掌门。", 13, ThemeFactory.COL_MUTED))
		return

	var rel: int = int(rv.get("relation", 0))
	var rel_lbl: String = RivalrySim.relation_label(rel)
	var rel_col: Color = ThemeFactory.COL_GREEN_DARK if rel >= 15 else (ThemeFactory.COL_RED_DARK if rel <= -10 else ThemeFactory.COL_PRIMARY)
	var ceo_name: String = NpcEventSim.rival_ceo_name(rv)
	var rsign: String = "+" if rel > 0 else ""

	var hero: PanelContainer = UiWidgets.make_card(rel_col, ThemeFactory.COL_GREEN_SOFT if rel >= 15 else (ThemeFactory.COL_RED_SOFT if rel <= -10 else ThemeFactory.COL_SURFACE_ALT))
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero.add_child(hh)
	hh.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(NpcEventSim.rival_ceo_portrait_member(rv)), 72, rel_col, 14))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 4)
	hh.add_child(hv)

	var nh: HBoxContainer = HBoxContainer.new()
	nh.add_theme_constant_override("separation", 8)
	hv.add_child(nh)
	nh.add_child(UiWidgets.make_label("%s · %s" % [String(rv["name"]), ceo_name], 17, ThemeFactory.COL_TEXT, true))
	nh.add_child(UiWidgets.make_badge(String(rv.get("style", "稳健型")), ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB))
	nh.add_child(UiWidgets.make_badge("关系 %s%d · %s" % [rsign, rel, rel_lbl], rel_col, Color.WHITE))

	var dlg_box2: PanelContainer = PanelContainer.new()
	dlg_box2.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FFFDF7"), ThemeFactory.COL_CARD_BORDER, 9, 1, 10, 5))
	hv.add_child(dlg_box2)
	var dlg2_s: String = NpcEventSim.rival_dialogue_line(state, rv).strip_edges().trim_prefix("\"").trim_suffix("\"").trim_prefix("“").trim_suffix("”")
	var dlg: Label = UiWidgets.make_label("「%s」" % dlg2_s, 12, ThemeFactory.COL_TEXT)
	dlg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_box2.add_child(dlg)

	hv.add_child(UiWidgets.RelationSpectrumBar.new(rel))

	var rv_legs: Array = TalentSim.legends_for_company(state, data, rival_id)
	var leg_suffix: String = ""
	if not rv_legs.is_empty():
		var leg_names: Array = []
		for lg in rv_legs:
			leg_names.append("%s（%s）" % [String(lg["name"]), String(lg.get("employer_title", "核心高管"))])
		leg_suffix = "  ·  麾下名将：" + "、".join(leg_names)
	hv.add_child(UiWidgets.make_label("现金 %s · 声望 %d%s" % [
		ThemeFactory.fmt_compact_money(int(rv.get("cash", 200000))), int(rv.get("reputation", 25)), leg_suffix
	], 11, ThemeFactory.COL_AMBER_HOVER if not leg_suffix.is_empty() else ThemeFactory.COL_MUTED, true))

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)

	var c_bf: int = RivalrySim.current_befriend_cost(state)
	var c_pr: int = NpcEventSim.rival_promo_cost(state)
	var c_lc: int = NpcEventSim.rival_license_cost(state)
	var r_acts: Array = [
		{"id": "befriend", "title": "海淀茶话会 · 把酒结盟", "cost_val": c_bf, "cost": ThemeFactory.fmt_money(c_bf), "desc": "诚意拜访改善关系 +32、公司声望 +2，是打通渠道联促与专利合作的前提。", "btn": "设宴结盟", "col": ThemeFactory.COL_GREEN_DARK},
		{"id": "joint_promo", "title": "渠道互换 · 联合促销", "cost_val": c_pr, "cost": "%s (需关系≥20)" % ThemeFactory.fmt_compact_money(c_pr), "desc": "共享双方中关村专卖客流：未来 2 个月全渠道销量 +15%，关系再 +8！", "btn": "签署联促", "col": ThemeFactory.COL_PRIMARY},
		{"id": "patent_license", "title": "合法技术专利授权", "cost_val": c_lc, "cost": "%s (需关系≥10)" % ThemeFactory.fmt_compact_money(c_lc), "desc": "走白道合法购买底层专利：主力在研项目进度立刻 +24%，零诉讼风险！", "btn": "洽购专利", "col": ThemeFactory.COL_PURPLE},
		{"id": "pressure_clash", "title": "媒体喊话 · 正面叫板", "cost_val": 0, "cost": "免费 (关系−22)", "desc": "实力占优时震慑对手夺取声望 +3；若对手更强则可能反遭舆论反噬。", "btn": "公开叫板", "col": ThemeFactory.COL_RED_DARK},
	]
	for ra in r_acts:
		var rc: PanelContainer = UiWidgets.make_card(ra["col"], ThemeFactory.COL_SURFACE)
		rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(rc)
		var rvv: VBoxContainer = VBoxContainer.new()
		rvv.add_theme_constant_override("separation", 4)
		rc.add_child(rvv)
		var rth: HBoxContainer = HBoxContainer.new()
		rvv.add_child(rth)
		var rtl: Label = UiWidgets.make_label(String(ra["title"]), 14, ThemeFactory.COL_TEXT, true)
		rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rth.add_child(rtl)
		rth.add_child(UiWidgets.make_badge(String(ra["cost"]), ThemeFactory.COL_SURFACE_SOFT, ra["col"]))
		var rdl: Label = UiWidgets.make_label(String(ra["desc"]), 11, ThemeFactory.COL_MUTED)
		rdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rdl.custom_minimum_size = Vector2(0, 28)
		rvv.add_child(rdl)
		var rb: Button = Button.new()
		rb.text = String(ra["btn"])
		rb.custom_minimum_size = Vector2(0, 32)
		ThemeFactory.style_accent_button(rb, ra["col"], (ra["col"] as Color).lightened(0.1))
		if int(ra["cost_val"]) > 0:
			UiWidgets.apply_affordability(rb, state.cash, int(ra["cost_val"]))
		var raid: String = String(ra["id"])
		rb.pressed.connect(func() -> void: on_action.call(NpcEventSim.interact_with_rival(state, rival_id, raid), "fanfare"))
		rvv.add_child(rb)

	# 该友商在售新品列表：支持直接洽谈代理分销或单品版权收购
	var rv_prods: Array = []
	for rp_it in state.rival_products:
		if int((rp_it as Dictionary).get("rival_id", -1)) == rival_id:
			rv_prods.append(rp_it)
	box.add_child(UiWidgets.make_section_header(
		"%s 在售新品 · 代理与单品版权收购（%d 款）" % [String(rv["name"]), rv_prods.size()],
		"关系友好(≥25)享进货 94 折、授权费 8 折与版权收购 88 折；买断产品后将直接并入我方自主产品线"
	))
	if rv_prods.is_empty():
		var emp_rp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(emp_rp)
		emp_rp.add_child(UiWidgets.make_label("该公司当前暂无在售独立新品（亦可在【卖场 → 友商新品】查看全村其他友商产品）。", 12, ThemeFactory.COL_MUTED))
	else:
		var max_ag_ri: int = EstateSim.max_agency_slots(state)
		var full_ag_ri: bool = state.agencies.size() >= max_ag_ri
		for raw_rp2 in rv_prods:
			var rp2: Dictionary = raw_rp2 as Dictionary
			var rpid2: int = int(rp2.get("id", -1))
			var t2: Dictionary = MarketSim.rival_product_terms(state, data, rp2)
			var signed2: bool = bool(t2["is_signed"])
			var blocked2: bool = bool(t2["agency_blocked_hostile"])
			var ag_tot2: int = int(t2["agency_total"])
			var buy2: int = int(t2["buyout_price"])
			var rpc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if signed2 else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_GREEN_SOFT if signed2 else ThemeFactory.COL_SURFACE)
			box.add_child(rpc)
			var rph: HBoxContainer = HBoxContainer.new()
			rph.add_theme_constant_override("separation", 10)
			rpc.add_child(rph)
			rph.add_child(UiWidgets.make_product_thumb(int(rp2.get("category_id", 0)), 44, ThemeFactory.COL_SURFACE_ALT))
			var rpv: VBoxContainer = VBoxContainer.new()
			rpv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rpv.add_theme_constant_override("separation", 2)
			rph.add_child(rpv)
			rpv.add_child(UiWidgets.make_label("%s（%s · 评分 %d）" % [String(rp2.get("name", "")), String(t2["cat_name"]).split("/")[0], int(rp2.get("quality", 60))], 13, ThemeFactory.COL_TEXT, true))
			rpv.add_child(UiWidgets.make_label("进价 ¥%d → 零售 ¥%d · 授权费 %s · 版权买断价 %s" % [int(t2["cost_price"]), int(t2["retail_price"]), ThemeFactory.fmt_compact_money(int(t2["sign_fee"])), ThemeFactory.fmt_compact_money(buy2)], 11, ThemeFactory.COL_MUTED))
			var rpa: HFlowContainer = HFlowContainer.new()
			rpa.add_theme_constant_override("h_separation", 6)
			rpa.add_theme_constant_override("v_separation", 6)
			rph.add_child(rpa)
			var b_ag2: Button = Button.new()
			b_ag2.custom_minimum_size = Vector2(138, 30)
			if signed2:
				b_ag2.text = "已代理在售"
				b_ag2.disabled = true
			elif blocked2:
				b_ag2.text = "敌对拒签(需缓和)"
				b_ag2.disabled = true
			elif full_ag_ri:
				b_ag2.text = "卖场柜位已满"
				b_ag2.disabled = true
			else:
				b_ag2.text = "代理 (%s)" % ThemeFactory.fmt_compact_money(ag_tot2)
				ThemeFactory.style_accent_button(b_ag2, Color("#0F766E"), Color("#0D9488"), Color.WHITE, 8)
				UiWidgets.apply_affordability(b_ag2, state.cash, ag_tot2)
				var cap_rpid_a: int = rpid2
				b_ag2.pressed.connect(func() -> void: on_action.call(MarketSim.sign_rival_product_agency(state, data, cap_rpid_a), "cash"))
			rpa.add_child(b_ag2)
			var b_buy2: Button = Button.new()
			b_buy2.text = "收购版权 (%s)" % ThemeFactory.fmt_compact_money(buy2)
			b_buy2.custom_minimum_size = Vector2(138, 30)
			ThemeFactory.style_accent_button(b_buy2, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 8)
			UiWidgets.apply_affordability(b_buy2, state.cash, buy2)
			var cap_rpid_b: int = rpid2
			b_buy2.pressed.connect(func() -> void: on_action.call(MarketSim.acquire_rival_product(state, data, cap_rpid_b), "fanfare"))
			rpa.add_child(b_buy2)


static func render_factory(
	box: VBoxContainer,
	state: GameState,
	_data: DataLoader,
	on_action: Callable,
	on_goto_map: Callable,
	on_goto_research: Callable = Callable(),
	selected_foundry_id: String = "",
	on_select_foundry: Callable = Callable()
) -> void:
	FinancePanel.render_factory(box, state, _data, on_action, on_goto_map, on_goto_research, selected_foundry_id, on_select_foundry)


# ==============================================================================
# 10. 自研新品发布喜报专享弹窗（含三维评分、媒体首评、规格参数与一键办发布会）
# ==============================================================================
static func render_product_launch(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	payload: Dictionary,
	on_action: Callable,
	on_open_panel: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	var prod_id: int = int(payload.get("product_id", -1))
	var prod: Dictionary = {}
	for op in state.own_products:
		if int(op.get("id", -1)) == prod_id:
			prod = op
			break
	if prod.is_empty() and (payload.get("product", null) is Dictionary):
		prod = payload["product"] as Dictionary

	var p_name: String = String(prod.get("name", payload.get("product_name", "自研新品")))
	var cat_id: int = int(prod.get("category_id", payload.get("category_id", 0)))
	var cat_name: String = String(prod.get("category_name", String((data.categories_by_id.get(cat_id, {}) as Dictionary).get("name", "自研科技"))))
	var ver: int = int(prod.get("version", payload.get("version", 1)))
	var score: int = int(prod.get("weighted_score", payload.get("weighted_score", 70)))
	var early_ship: bool = bool(payload.get("early_ship", prod.get("early_shipped", prod.get("early_ship", false))))
	var lead_nm: String = String(prod.get("lead_name", payload.get("lead_name", "")))
	var sell_p: int = int(prod.get("sell_price", 0))
	var unit_c: int = int(prod.get("unit_cost", 0))
	var margin_p: int = maxi(0, sell_p - unit_c)
	var stock_n: int = int(prod.get("stock", 0))
	var bug_risk: int = int(prod.get("bug_risk", 0))
	var focus_trait: String = String(prod.get("focus_trait", ""))
	var wave_m: int = int(prod.get("upgrade_wave_months", 0))
	var wave_pct: int = int(round(float(prod.get("upgrade_wave_boost", 0.0)) * 100.0))
	var media_rating: String = String(prod.get("media_rating", "行业首测推荐"))
	var media_review: String = String(prod.get("media_review", "研发团队攻克关键瓶颈，顺利推向中关村市场！"))
	var retired_names: Array = payload.get("retired_old_names", [])

	var tier_label: String = "S 级殿堂神作" if score >= 88 else ("A 级口碑力作" if score >= 78 else ("B 级实用良品" if score >= 65 else "C 级尝鲜初版"))
	var score_bg: Color = ThemeFactory.COL_AMBER_HOVER if score >= 88 else (ThemeFactory.COL_GREEN_DARK if score >= 78 else (ThemeFactory.COL_PRIMARY if score >= 65 else ThemeFactory.COL_MUTED))

	var hero: PanelContainer = PanelContainer.new()
	hero.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER, 14, 2, 16, 12, 4))
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero.add_child(hh)

	var thumb_w: Control = UiWidgets.make_product_thumb(cat_id, 66, ThemeFactory.COL_SURFACE)
	thumb_w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(thumb_w)

	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 5)
	hh.add_child(tv)

	var badges: HFlowContainer = HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 6)
	badges.add_theme_constant_override("v_separation", 4)
	tv.add_child(badges)
	badges.add_child(UiWidgets.make_badge("%s · 正式上市" % state.date_string(), ThemeFactory.COL_PRIMARY, Color.WHITE))
	badges.add_child(UiWidgets.make_badge("%s · V%d" % [cat_name, ver], ThemeFactory.COL_SURFACE, ThemeFactory.COL_TEXT))
	var acq_from: String = String(prod.get("acquired_from", payload.get("acquired_from", "")))
	if not acq_from.is_empty():
		badges.add_child(UiWidgets.make_badge("收购自 %s" % acq_from, ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
	elif early_ship:
		badges.add_child(UiWidgets.make_badge("RC 抢先发售", ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
	if not lead_nm.is_empty():
		badges.add_child(UiWidgets.make_badge("主程 %s" % lead_nm, ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))
	if not focus_trait.is_empty():
		badges.add_child(UiWidgets.make_badge(focus_trait, ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	if wave_m > 0 and wave_pct > 0:
		badges.add_child(UiWidgets.make_badge("V%d 换机潮 %d月+%d%%" % [ver, wave_m, wave_pct], ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
	for ps_pl in OperationsSim.potential_suites_for_category(state, cat_id):
		if bool(ps_pl.get("already_active", false)):
			badges.add_child(UiWidgets.make_badge("生态套装·%s +%d%%销量" % [String(ps_pl["name"]), int(ps_pl["bonus_pct"])], ThemeFactory.COL_PURPLE, Color.WHITE))
	var launch_rep_gain: int = 2 if not acq_from.is_empty() else (3 if early_ship else 5)
	badges.add_child(UiWidgets.make_badge("行业声望 +%d" % launch_rep_gain, ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))

	var title_l: Label = UiWidgets.make_label("【%s】" % p_name, 20, ThemeFactory.COL_TEXT, true)
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(title_l)
	var is_hw_launch: bool = String(prod.get("kind", "software")) == "hardware"
	var sub_txt_pl: String = "%s · 首批试产已铺货至中关村卖场，后续扩产可前往【制造中心】委托外部代工或自建产线。" % tier_label if is_hw_launch else "%s · 已自动铺货至中关村卖场开启零售，可直接定价、补货或举办新品发布会引爆热度。" % tier_label
	var sub_l: Label = UiWidgets.make_label(sub_txt_pl, 12, ThemeFactory.COL_TEXT_SUB)
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(sub_l)

	var sc_box: PanelContainer = PanelContainer.new()
	sc_box.custom_minimum_size = Vector2(88, 82)
	sc_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sc_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(score_bg, Color.WHITE, 14, 2, 8, 6, 4))
	hh.add_child(sc_box)
	var sc_v: VBoxContainer = VBoxContainer.new()
	sc_v.alignment = BoxContainer.ALIGNMENT_CENTER
	sc_v.add_theme_constant_override("separation", 0)
	sc_box.add_child(sc_v)
	var sc_num: Label = UiWidgets.make_label("%d" % score, 30, Color.WHITE, true)
	sc_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc_v.add_child(sc_num)
	var sc_cap: Label = UiWidgets.make_label("三维加权分", 10, Color(1, 1, 1, 0.90), true)
	sc_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc_v.add_child(sc_cap)

	# 三维性能分拆条
	var dim_names: Array = prod.get("dim_names", [])
	var dim_scores: Array = prod.get("dim_scores", [])
	if not dim_scores.is_empty():
		var dim_row: HBoxContainer = HBoxContainer.new()
		dim_row.add_theme_constant_override("separation", 10)
		box.add_child(dim_row)
		for di in range(mini(3, dim_scores.size())):
			var dn: String = String(dim_names[di]) if di < dim_names.size() else "核心指标 %d" % (di + 1)
			var ds: int = int(dim_scores[di])
			var d_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_CARD_BORDER, ThemeFactory.COL_SURFACE)
			d_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dim_row.add_child(d_card)
			var dv_b: VBoxContainer = VBoxContainer.new()
			dv_b.add_theme_constant_override("separation", 4)
			d_card.add_child(dv_b)
			var dh_b: HBoxContainer = HBoxContainer.new()
			dv_b.add_child(dh_b)
			var dnl: Label = UiWidgets.make_label(dn, 12, ThemeFactory.COL_TEXT_SUB, true)
			dnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dh_b.add_child(dnl)
			var dcol: Color = ThemeFactory.COL_AMBER_HOVER if ds >= 88 else (ThemeFactory.COL_GREEN_DARK if ds >= 75 else ThemeFactory.COL_PRIMARY)
			dh_b.add_child(UiWidgets.make_label("%d 分" % ds, 13, dcol, true))
			var pb: ProgressBar = ProgressBar.new()
			pb.min_value = 0.0
			pb.max_value = 100.0
			pb.value = float(ds)
			pb.show_percentage = false
			pb.custom_minimum_size = Vector2(0, 8)
			dv_b.add_child(pb)

	# 权威媒体首批评测引语卡
	var rev_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_SOFT)
	box.add_child(rev_card)
	var rv_v: VBoxContainer = VBoxContainer.new()
	rv_v.add_theme_constant_override("separation", 4)
	rev_card.add_child(rv_v)
	var rv_h: HFlowContainer = HFlowContainer.new()
	rv_h.add_theme_constant_override("h_separation", 8)
	rv_h.add_theme_constant_override("v_separation", 4)
	rv_v.add_child(rv_h)
	rv_h.add_child(UiWidgets.make_badge("媒体首测", ThemeFactory.COL_PRIMARY, Color.WHITE))
	rv_h.add_child(UiWidgets.make_label(media_rating, 13, ThemeFactory.COL_PRIMARY_HOVER, true))
	var rv_txt: Label = UiWidgets.make_label("「%s」" % media_review, 13, ThemeFactory.COL_TEXT)
	rv_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv_v.add_child(rv_txt)

	# 商业上市规格 KPI
	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("建议零售价", ThemeFactory.fmt_money(sell_p), ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("单套成本 / 毛利", "%s / +%s" % [ThemeFactory.fmt_compact_money(unit_c), ThemeFactory.fmt_compact_money(margin_p)], ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("初始铺货库存", "%d 套" % stock_n, ThemeFactory.COL_TEAL))
	var bug_txt: String = "零隐患 · 稳定" if bug_risk <= 0 else ("%d%% · 良好" % bug_risk if bug_risk < 18 else "%d%% · 建议打补丁" % bug_risk)
	var bug_col: Color = ThemeFactory.COL_GREEN_DARK if bug_risk < 12 else (ThemeFactory.COL_AMBER_HOVER if bug_risk < 18 else ThemeFactory.COL_RED_DARK)
	krow.add_child(UiWidgets.make_kpi_tile("质量隐患状态", bug_txt, bug_col))

	if not retired_names.is_empty():
		var ret_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(ret_card)
		var ret_l: Label = UiWidgets.make_label("代际换代：前代产品【%s】已按设定自动退役下架，老客口碑已传承至本作。" % "、".join(retired_names), 12, ThemeFactory.COL_TEXT_SUB)
		ret_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ret_card.add_child(ret_l)

	# 底部直达行动栏
	var act_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE)
	box.add_child(act_card)
	var act_flow: HFlowContainer = HFlowContainer.new()
	act_flow.add_theme_constant_override("h_separation", 8)
	act_flow.add_theme_constant_override("v_separation", 8)
	act_card.add_child(act_flow)

	if not prod.is_empty():
		var last_promo: int = int(prod.get("last_launch_promo_turn", -99))
		if state.turn_index - last_promo >= 12:
			var lcost: int = MarketSim.launch_event_cost(state, prod)
			var b_evt: Button = Button.new()
			b_evt.text = "举办新品发布会 (%s)" % ThemeFactory.fmt_compact_money(lcost)
			b_evt.tooltip_text = "举办中关村媒体新品发布会：知名度 +30、触发 3 个月 +16%% 热销、声望 +2 并现场签下渠道意向大单"
			b_evt.custom_minimum_size = Vector2(184, 36)
			ThemeFactory.style_accent_button(b_evt, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 9)
			UiWidgets.apply_affordability(b_evt, state.cash, lcost)
			UiWidgets.attach_button_juice(b_evt)
			var pid_cap: int = int(prod.get("id", prod_id))
			b_evt.pressed.connect(func() -> void:
				on_action.call(MarketSim.run_product_launch_event(state, data, pid_cap), "fanfare")
			)
			act_flow.add_child(b_evt)
		else:
			var done_b: Control = UiWidgets.make_badge("✓ 已举办新品发布会 · 热度 %d · 3月热销 +16%%" % int(round(float(prod.get("awareness", 75.0)))), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK)
			act_flow.add_child(done_b)

	var b_mkt: Button = Button.new()
	b_mkt.text = "前往卖场定价 / 补货 →"
	b_mkt.custom_minimum_size = Vector2(166, 36)
	ThemeFactory.style_ghost_button(b_mkt, ThemeFactory.COL_PRIMARY, 9)
	b_mkt.pressed.connect(func() -> void: on_open_panel.call("market", 0))
	act_flow.add_child(b_mkt)

	if is_hw_launch:
		var b_fac: Button = Button.new()
		b_fac.text = "前往制造中心代工/扩产 →"
		b_fac.custom_minimum_size = Vector2(180, 36)
		ThemeFactory.style_ghost_button(b_fac, ThemeFactory.COL_AMBER_HOVER, 9)
		b_fac.pressed.connect(func() -> void: on_open_panel.call("factory", -1))
		act_flow.add_child(b_fac)

	if bug_risk >= 18:
		var b_patch: Button = Button.new()
		b_patch.text = "前往自研图鉴打补丁 →"
		b_patch.custom_minimum_size = Vector2(166, 36)
		ThemeFactory.style_ghost_button(b_patch, ThemeFactory.COL_RED_DARK, 9)
		b_patch.pressed.connect(func() -> void: on_open_panel.call("research", 1))
		act_flow.add_child(b_patch)

	var b_ok: Button = Button.new()
	b_ok.text = "查看下一条通知 (%d) →" % remaining_count if remaining_count > 0 else "知晓并继续经营"
	b_ok.custom_minimum_size = Vector2(168, 36)
	ThemeFactory.style_role_button(b_ok, "navy", 9)
	UiWidgets.attach_button_juice(b_ok)
	b_ok.pressed.connect(on_continue)
	act_flow.add_child(b_ok)


# ==============================================================================
# 11. 重大经营快报与突发警报汇总弹窗（法务、间谍、人才、里程碑、峰会、系统解锁）
# ==============================================================================
static func render_important_notice(
	box: VBoxContainer,
	state: GameState,
	payload: Dictionary,
	on_open_panel: Callable,
	on_goto_map: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	var items: Array = payload.get("items", [])
	var date_s: String = String(payload.get("date", state.date_string()))
	var danger_cnt: int = 0
	var gold_cnt: int = 0
	for it0 in items:
		var sev0: String = String((it0 as Dictionary).get("severity", "info"))
		if sev0 == "danger":
			danger_cnt += 1
		elif sev0 == "gold":
			gold_cnt += 1

	var top_sub: String = "当月共有 %d 项重要经营动态（含 %d 项突发警报），可直接点右侧按钮前往处置或关闭继续。" % [items.size(), danger_cnt] if danger_cnt > 0 else "当月共有 %d 项重大经营喜讯与时代机遇，可直接点右侧按钮前往查看。" % items.size()
	box.add_child(UiWidgets.make_section_header("%s · 重要经营快报（共 %d 项）" % [date_s, items.size()], top_sub))

	for raw_it in items:
		var it: Dictionary = raw_it as Dictionary
		var sev: String = String(it.get("severity", "info"))
		var border_c: Color = ThemeFactory.COL_RED if sev == "danger" else (ThemeFactory.COL_AMBER if sev == "gold" else ThemeFactory.COL_PRIMARY)
		var bg_c: Color = ThemeFactory.COL_RED_SOFT if sev == "danger" else (ThemeFactory.COL_AMBER_SOFT if sev == "gold" else ThemeFactory.COL_PRIMARY_SOFT)
		var badge_bg: Color = ThemeFactory.COL_RED_DARK if sev == "danger" else (ThemeFactory.COL_AMBER_HOVER if sev == "gold" else ThemeFactory.COL_PRIMARY)
		var tag_txt: String = String(it.get("category_tag", "重要警报" if sev == "danger" else ("重大喜讯" if sev == "gold" else "时代机遇")))

		var card: PanelContainer = UiWidgets.make_card(border_c, bg_c)
		box.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var lv: VBoxContainer = VBoxContainer.new()
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lv.add_theme_constant_override("separation", 5)
		row.add_child(lv)

		var th: HFlowContainer = HFlowContainer.new()
		th.add_theme_constant_override("h_separation", 8)
		th.add_theme_constant_override("v_separation", 4)
		lv.add_child(th)
		th.add_child(UiWidgets.make_badge(tag_txt, badge_bg, Color.WHITE))
		th.add_child(UiWidgets.make_label(String(it.get("title", "重要通知")), 15, ThemeFactory.COL_TEXT, true))

		var body_l: Label = UiWidgets.make_label(String(it.get("text", "")), 13, ThemeFactory.COL_TEXT_SUB)
		body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(body_l)

		var act_lbl: String = String(it.get("action_label", ""))
		var act_panel: String = String(it.get("action_panel", ""))
		var act_arg: int = int(it.get("action_arg", -1))
		if not act_lbl.is_empty() and not act_panel.is_empty():
			var b_go: Button = Button.new()
			b_go.text = act_lbl
			b_go.custom_minimum_size = Vector2(132, 34)
			b_go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if sev == "danger":
				ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED, Color.WHITE, 8)
			elif sev == "gold":
				ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 8)
			else:
				ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
			UiWidgets.attach_button_juice(b_go)
			var p_cap: String = act_panel
			var a_cap: int = act_arg
			b_go.pressed.connect(func() -> void:
				if p_cap == "__map__":
					on_goto_map.call("已切回中关村 3D 沙盘大地图，可点选新竣工地标查看。")
				else:
					on_open_panel.call(p_cap, a_cap)
			)
			row.add_child(b_go)

	var foot: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
	box.add_child(foot)
	var fh: HBoxContainer = HBoxContainer.new()
	fh.add_theme_constant_override("separation", 10)
	foot.add_child(fh)

	var b_news: Button = Button.new()
	b_news.text = "查阅《中关村商报》完整版"
	b_news.custom_minimum_size = Vector2(174, 36)
	ThemeFactory.style_ghost_button(b_news, ThemeFactory.COL_PRIMARY, 9)
	b_news.pressed.connect(func() -> void: on_open_panel.call("newspaper", 0))
	fh.add_child(b_news)

	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.add_child(sp)

	var b_done: Button = Button.new()
	b_done.text = "查看下一条通知 (%d) →" % remaining_count if remaining_count > 0 else "我已知晓，继续经营"
	b_done.custom_minimum_size = Vector2(176, 36)
	ThemeFactory.style_role_button(b_done, "navy", 9)
	UiWidgets.attach_button_juice(b_done)
	b_done.pressed.connect(on_continue)
	fh.add_child(b_done)


static func render_monthly_gazette(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	payload: Dictionary,
	on_open_panel: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	NewspaperPanel.render_monthly_gazette(box, state, data, payload, on_open_panel, on_continue, remaining_count)


# ==============================================================================
# 13. 中关村名将多轮挖角谈判面板（攻心公关 + 警觉博弈 + 三档筹码签约）
# ==============================================================================
static func render_poach_negotiate(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	talent_id: int,
	target_room: String,
	on_select_room: Callable,
	on_action: Callable,
	on_back: Callable
) -> void:
	if state == null or data == null or not data.talents_by_id.has(talent_id):
		box.add_child(UiWidgets.make_label("未找到该友商名将档案。", 13, ThemeFactory.COL_MUTED))
		return
	var t: Dictionary = data.talents_by_id[talent_id] as Dictionary
	var ps: Dictionary = TalentSim.get_poach_state(state, data, talent_id)
	var emp: Dictionary = ps["employer"] as Dictionary
	var pref: Dictionary = ps["preferred"] as Dictionary
	var will_v: int = int(ps["willingness"])
	var alert_v: int = int(ps["alertness"])
	var cd_left: int = int(ps["cooldown_left"])
	var talked_now: bool = bool(ps["talked_this_month"])
	var is_acq: bool = bool(emp.get("is_acquired", false))
	var emp_nm: String = String(emp.get("employer_name", "中关村友商"))
	var def_lbl: String = String(emp.get("defense_label", "防守稳固"))
	var def_score: int = int(emp.get("defense_score", 15))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 2399 + talent_id * 131 + will_v * 17 + alert_v * 7

	# 1. 顶部名将密约档案与实时心声卡
	var def_col: Color = ThemeFactory.COL_GREEN_DARK if is_acq else (ThemeFactory.COL_RED_DARK if def_score >= 22 else (ThemeFactory.COL_AMBER_HOVER if def_score >= 13 else ThemeFactory.COL_GREEN_DARK))
	var hero: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE_ALT)
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 12)
	hero.add_child(hh)
	hh.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(t), 64, ThemeFactory.COL_AMBER, 12))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 3)
	hh.add_child(hv)

	var tr_row: HFlowContainer = HFlowContainer.new()
	tr_row.add_theme_constant_override("h_separation", 8)
	tr_row.add_theme_constant_override("v_separation", 4)
	hv.add_child(tr_row)
	tr_row.add_child(UiWidgets.make_label("%s（%d岁）" % [String(t.get("name", "")), int(t.get("age", 30))], 16, ThemeFactory.COL_TEXT, true))
	tr_row.add_child(UiWidgets.make_badge("现任：%s · %s" % [emp_nm, String(t.get("employer_title", "核心高管"))], ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB))
	tr_row.add_child(UiWidgets.make_badge(def_lbl, ThemeFactory.COL_GREEN_SOFT if is_acq else (ThemeFactory.COL_RED_SOFT if def_score >= 22 else ThemeFactory.COL_AMBER_SOFT), def_col))
	if bool(emp.get("infiltrated", false)):
		tr_row.add_child(UiWidgets.make_badge("猎头渗透 · 5折/+15%把握", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	tr_row.add_child(UiWidgets.make_badge(NpcEventSim.staff_archetype_label(t), ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))

	var prof_p: Dictionary = TalentSim.talent_profile(t)
	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	hv.add_child(meta_row)
	meta_row.add_child(UiWidgets.make_label("专攻：%s" % String(prof_p.get("specialty_label", "核心业务")), 11, ThemeFactory.COL_TEXT_SUB))
	var pref_lbl: Label = UiWidgets.make_label("攻心偏好：%s（%s）" % [String(pref.get("label", "")), String(pref.get("hint", ""))], 11, ThemeFactory.COL_AMBER_HOVER, true)
	pref_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pref_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_row.add_child(pref_lbl)

	var dlg_box: PanelContainer = PanelContainer.new()
	dlg_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FFFDF7"), ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 4))
	hv.add_child(dlg_box)
	var dlg_l: Label = UiWidgets.make_label(String(ps.get("dialogue", "")), 13, ThemeFactory.COL_TEXT)
	dlg_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_box.add_child(dlg_l)

	var bars_h: HBoxContainer = HBoxContainer.new()
	bars_h.add_theme_constant_override("separation", 16)
	hv.add_child(bars_h)
	var will_bar: UiWidgets.MilestoneBar = UiWidgets.MilestoneBar.new(
		"跳槽动心度", will_v, 100, TalentSim.POACH_OFFER_MIN_WILLINGNESS, "★50可递约",
		ThemeFactory.COL_GREEN_DARK if will_v >= TalentSim.POACH_OFFER_MIN_WILLINGNESS else ThemeFactory.COL_AMBER_HOVER
	)
	bars_h.add_child(will_bar)
	var alert_col: Color = ThemeFactory.COL_RED_DARK if alert_v >= 50 else (ThemeFactory.COL_AMBER_HOVER if alert_v >= 25 else Color("#8C7A62"))
	var alert_bar: UiWidgets.MilestoneBar = UiWidgets.MilestoneBar.new(
		"原东家警觉", alert_v, 100, 50, "▲50高危", alert_col
	)
	bars_h.add_child(alert_bar)

	# 2. 第一阶段：每月攻心公关（四选一）
	var stage1_sub: String = "原东家已被我司并购，可直接于下方发签约书归编" if is_acq else (
		"原东家刚加薪截胡，须等待 %d 个月冷静期后才可再约（期间警觉每月回落 -12）" % cd_left if cd_left > 0 else (
			"本月已私下接触过 1 次（下月刷新）；若动心度已达 50% 可直接于下方发起正式签约" if talked_now else "每月限选 1 项精准攻心：匹配名将性格偏好可额外 +10 动心，注意控制原东家警觉度"
		)
	)
	box.add_child(UiWidgets.make_section_header("第一阶段 · 私下攻心公关（已接触 %d 轮 · 推进下月警觉 -12）" % int(ps.get("talks_done", 0)), stage1_sub))

	var s_grid: GridContainer = GridContainer.new()
	s_grid.columns = 2
	s_grid.add_theme_constant_override("h_separation", 10)
	s_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(s_grid)

	var opts: Array = TalentSim.poach_approach_preview(state, data, talent_id)
	for raw_o in opts:
		var opt: Dictionary = raw_o as Dictionary
		var is_pref: bool = bool(opt.get("preferred", false))
		var o_cost: int = int(opt.get("cost", 0))
		var o_col: Color = ThemeFactory.COL_AMBER_HOVER if is_pref else ThemeFactory.COL_PRIMARY
		var oc: PanelContainer = UiWidgets.make_card(o_col if is_pref else ThemeFactory.COL_BORDER, Color("#FFFBEB") if is_pref else ThemeFactory.COL_SURFACE)
		oc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_grid.add_child(oc)
		var ov: VBoxContainer = VBoxContainer.new()
		ov.add_theme_constant_override("separation", 3)
		oc.add_child(ov)

		var oh: HBoxContainer = HBoxContainer.new()
		oh.add_theme_constant_override("separation", 6)
		ov.add_child(oh)
		var otl: Label = UiWidgets.make_label(String(opt["title"]), 13, ThemeFactory.COL_TEXT, true)
		otl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		oh.add_child(otl)
		if is_pref:
			oh.add_child(UiWidgets.make_badge("★ 投其所好 +10", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		oh.add_child(UiWidgets.make_badge(ThemeFactory.fmt_compact_money(o_cost), ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT))

		var om: Label = UiWidgets.make_label("%s · 原东家警觉 +%d" % [String(opt["gain_hint"]), int(opt["alert_delta"])], 11, ThemeFactory.COL_GREEN_DARK if int(opt["alert_delta"]) <= 8 else ThemeFactory.COL_AMBER_HOVER, true)
		ov.add_child(om)
		var od: Label = UiWidgets.make_label(String(opt["desc"]), 11, ThemeFactory.COL_MUTED)
		od.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ov.add_child(od)

		var ob: Button = Button.new()
		var o_locked: bool = is_acq or cd_left > 0 or talked_now
		ob.text = "已并购无需攻心" if is_acq else ("冷静期余 %d 月" % cd_left if cd_left > 0 else ("本月已接触（下月刷新）" if talked_now else String(opt["btn"])))
		ob.custom_minimum_size = Vector2(0, 27)
		if o_locked:
			ob.disabled = true
		else:
			if is_pref:
				ThemeFactory.style_accent_button(ob, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			else:
				ThemeFactory.style_accent_button(ob, ThemeFactory.COL_PRIMARY_SOFT, Color("#D6E4E8"), ThemeFactory.COL_PRIMARY, 8)
			UiWidgets.apply_affordability(ob, state.cash, o_cost)
			var sid_cap: String = String(opt["id"])
			ob.pressed.connect(func() -> void:
				on_action.call(TalentSim.approach_poach_target(state, data, talent_id, sid_cap, rng), "click")
			)
		ov.add_child(ob)

	# 3. 第二阶段：正式递交挖角签约书（选目标部门 + 三档筹码包）
	var s2_hdr: HBoxContainer = HBoxContainer.new()
	s2_hdr.add_theme_constant_override("separation", 8)
	box.add_child(s2_hdr)
	var s2_bar: ColorRect = ColorRect.new()
	s2_bar.color = ThemeFactory.COL_GOLD
	s2_bar.custom_minimum_size = Vector2(3, 16)
	s2_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s2_hdr.add_child(s2_bar)
	var s2_ttl: Label = UiWidgets.make_label("第二阶段 · 正式递交挖角签约书（动心 ≥ 50% 可尝试 · 警觉 ≥ 50 易触发竞业和解费）", 14, ThemeFactory.COL_TEXT, true)
	s2_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s2_hdr.add_child(s2_ttl)
	s2_hdr.add_child(UiWidgets.make_label("拟分配部门：", 12, ThemeFactory.COL_MUTED, true))
	for rk in ["lab", "sales", "mgmt"]:
		var rk_s: String = String(rk)
		var rb: Button = Button.new()
		rb.text = "研发室" if rk_s == "lab" else ("销售展厅" if rk_s == "sales" else "管理部")
		rb.custom_minimum_size = Vector2(76, 28)
		ThemeFactory.style_role_button(rb, "navy" if target_room == rk_s else "secondary", 7)
		rb.pressed.connect(func() -> void: on_select_room.call(rk_s))
		s2_hdr.add_child(rb)

	var pkg_row: HBoxContainer = HBoxContainer.new()
	pkg_row.add_theme_constant_override("separation", 10)
	box.add_child(pkg_row)
	for tier_k in ["standard", "premium", "partner"]:
		var tk: String = String(tier_k)
		var pv: Dictionary = TalentSim.poach_offer_preview(state, data, talent_id, tk)
		var pct: int = int(pv.get("success_pct", 0))
		var can_o: bool = bool(pv.get("can_offer", false))
		var pct_col: Color = ThemeFactory.COL_GREEN_DARK if pct >= 75 else (ThemeFactory.COL_AMBER_HOVER if pct >= 50 else ThemeFactory.COL_RED_DARK)
		var pct_bg: Color = ThemeFactory.COL_GREEN_SOFT if pct >= 75 else (ThemeFactory.COL_AMBER_SOFT if pct >= 50 else ThemeFactory.COL_RED_SOFT)
		var pc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD if tk == "partner" else ThemeFactory.COL_BORDER, Color("#FFFDF5") if tk == "partner" else ThemeFactory.COL_SURFACE)
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pkg_row.add_child(pc)
		var pvb: VBoxContainer = VBoxContainer.new()
		pvb.add_theme_constant_override("separation", 4)
		pc.add_child(pvb)

		var ph: HBoxContainer = HBoxContainer.new()
		ph.add_theme_constant_override("separation", 6)
		pvb.add_child(ph)
		var ptl: Label = UiWidgets.make_label(String(pv.get("title", "")), 13, ThemeFactory.COL_TEXT, true)
		ptl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ph.add_child(ptl)
		ph.add_child(UiWidgets.make_badge("把握 %d%%" % pct, pct_bg, pct_col))

		pvb.add_child(UiWidgets.make_label("转会违约金：%s · 月薪 ¥%d" % [ThemeFactory.fmt_compact_money(int(pv.get("fee", 0))), int(pv.get("new_salary", 600))], 12, ThemeFactory.COL_TEXT, true))
		var pkl: Label = UiWidgets.make_label(String(pv.get("perk", "")), 11, ThemeFactory.COL_TEXT_SUB)
		pkl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pvb.add_child(pkl)
		var rkl: Label = UiWidgets.make_label(
			"并购接管：100% 稳签归编" if is_acq else "若谈崩：损定金 %s · 警觉+35 · 冷静2月" % ThemeFactory.fmt_compact_money(int(pv.get("deposit_if_fail", 0))),
			11, ThemeFactory.COL_GREEN_DARK if is_acq else ThemeFactory.COL_RED_DARK
		)
		rkl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rkl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pvb.add_child(rkl)

		var pb: Button = Button.new()
		pb.custom_minimum_size = Vector2(0, 30)
		if not can_o:
			pb.text = String(pv.get("reason", "条件未满"))
			pb.disabled = true
		else:
			pb.text = "立即签下归编" if is_acq else "递交签约书（%d%%把握）" % pct
			if tk == "partner":
				ThemeFactory.style_accent_button(pb, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			elif tk == "premium":
				ThemeFactory.style_accent_button(pb, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			else:
				ThemeFactory.style_accent_button(pb, ThemeFactory.COL_GREEN_SOFT, Color("#CBE8DA"), ThemeFactory.COL_GREEN_DARK, 8)
			UiWidgets.attach_button_juice(pb)
			var tk_cap: String = tk
			pb.pressed.connect(func() -> void:
				var res: Dictionary = TalentSim.submit_poach_offer(state, data, talent_id, target_room, tk_cap, rng)
				on_action.call(res, "fanfare" if bool(res.get("ok", false)) else "alert")
			)
		pvb.add_child(pb)

	# 4. 底栏返回按钮与策略提示
	var frow: HBoxContainer = HBoxContainer.new()
	frow.add_theme_constant_override("separation", 10)
	box.add_child(frow)
	var b_bk: Button = Button.new()
	b_bk.text = "← 返回友商名将录"
	b_bk.custom_minimum_size = Vector2(148, 30)
	ThemeFactory.style_ghost_button(b_bk, ThemeFactory.COL_PRIMARY, 8)
	b_bk.pressed.connect(on_back)
	frow.add_child(b_bk)
	var hint_f: Label = UiWidgets.make_label("当前现金 %s · 连续 2 月不联系动心 -6，法务防火墙可免高警觉竞业费。" % ThemeFactory.fmt_money(state.cash), 11, ThemeFactory.COL_MUTED)
	hint_f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_f.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	frow.add_child(hint_f)


