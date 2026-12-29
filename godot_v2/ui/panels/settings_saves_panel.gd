class_name SettingsSavesPanel
extends RefCounted

# 存档管理、系统设置与终局名人堂评价面板


static func _slot_heading(title: String, meta: Dictionary, backup: bool = false) -> Label:
	if meta.has("founder_name"):
		var talent := EstateSim.protagonist_perk_info(meta.founder_talent_id)
		title += "  ·  %s  ·  %s" % [meta.founder_name, talent.title]
	var heading := UiWidgets.make_label(title, 14 if backup else 15, ThemeFactory.COL_TEXT_SUB if backup else ThemeFactory.COL_TEXT, true)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return heading


static func render_saves(box: VBoxContainer, state: GameState, on_save_slot: Callable, on_load_slot: Callable, on_retire: Callable) -> void:
	box.add_child(UiWidgets.make_section_header("多槽位存档、自动双备份与云同步", "支持滚动自动双备份（最新自动档 + 上一轮备份）、3 个独立手动存档槽与 Steam Cloud 状态检测"))
	var cloud_st: Dictionary = PlatformBridge.cloud_sync_status_summary()
	var cloud_bar: PanelContainer = PanelContainer.new()
	var is_st_cloud: bool = String(cloud_st.get("mode", "")) == "steam_cloud"
	cloud_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(
		ThemeFactory.COL_GREEN_SOFT if is_st_cloud else ThemeFactory.COL_SURFACE_WARM,
		ThemeFactory.COL_POSITIVE_BORDER if is_st_cloud else ThemeFactory.COL_CARD_BORDER,
		9, 1, 12, 6
	))
	box.add_child(cloud_bar)
	var cl_hb: HBoxContainer = HBoxContainer.new()
	cl_hb.add_theme_constant_override("separation", 8)
	cloud_bar.add_child(cl_hb)
	var cloud_txt: String = String(cloud_st.get("label", "")).replace("本地原子双备份", "本地双备份")
	var cl_lbl: Label = UiWidgets.make_label(cloud_txt, ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK if is_st_cloud else ThemeFactory.COL_TEXT_SUB, true)
	cl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cl_hb.add_child(cl_lbl)
	cl_hb.add_child(UiWidgets.make_badge(PlatformBridge.get_platform_summary(), ThemeFactory.COL_AGENCY_SOFT if PlatformBridge.is_steam_active() else ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_AGENCY_DARK if PlatformBridge.is_steam_active() else ThemeFactory.COL_TEXT_SUB))

	var auto_meta: Dictionary = GameState.slot_meta(GameState.AUTOSAVE_PATH)
	var auto_ok: bool = bool(auto_meta.get("exists", false))
	var auto_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD if auto_ok else ThemeFactory.COL_BORDER, ThemeFactory.COL_AMBER_SOFT if auto_ok else ThemeFactory.COL_SURFACE_ALT)
	box.add_child(auto_c)
	var ahb: HBoxContainer = HBoxContainer.new()
	ahb.add_theme_constant_override("separation", 10)
	auto_c.add_child(ahb)
	var av: VBoxContainer = VBoxContainer.new()
	av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ahb.add_child(av)
	av.add_child(_slot_heading("最新自动存档 · %s" % (String(auto_meta.get("company_name", "自动备份")) if auto_ok else "尚无自动存档"), auto_meta))
	var ats: String = String(auto_meta.get("saved_at", ""))
	var asub: String = "%s  ·  现金 %s%s%s" % [
		String(auto_meta.get("date", "")),
		ThemeFactory.fmt_money(int(auto_meta.get("cash", 0))),
		"  ·  已IPO" if bool(auto_meta.get("ipo", false)) else "",
		("  ·  保存于 %s" % ats) if not ats.is_empty() else "",
	] if auto_ok else "默认每月结算及关闭窗口/返回标题前自动存盘防丢档（可在【系统设置】调整频率）"
	var albl_sub: Label = UiWidgets.make_label(asub, 12, ThemeFactory.COL_MUTED)
	albl_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av.add_child(albl_sub)
	const SAVE_BTN_W: float = 128.0
	const LOAD_BTN_W: float = 116.0
	if state != null and not state.bankrupt:
		var b_as_now: Button = Button.new()
		b_as_now.text = "立即自动存盘"
		b_as_now.custom_minimum_size = Vector2(SAVE_BTN_W, 30)
		ThemeFactory.style_ghost_button(b_as_now, ThemeFactory.COL_GOLD)
		b_as_now.pressed.connect(func() -> void: on_save_slot.call(0))
		ahb.add_child(b_as_now)
	var b_auto: Button = null
	if auto_ok:
		b_auto = UiWidgets.make_confirm_action_button("载入自动存档", "确认载入？未存进度将丢失", func() -> void: on_load_slot.call(0), "secondary", 3.0, 30.0, false)
	else:
		b_auto = Button.new()
		b_auto.text = "载入自动存档"
		b_auto.disabled = true
		ThemeFactory.style_role_button(b_auto, "secondary", 7)
	b_auto.custom_minimum_size = Vector2(LOAD_BTN_W, ThemeFactory.eff_btn_height(30.0))
	ahb.add_child(b_auto)

	var bak_meta: Dictionary = GameState.slot_meta(GameState.AUTOSAVE_BACKUP_PATH)
	if bool(bak_meta.get("exists", false)):
		var bak_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(bak_c)
		var bhb: HBoxContainer = HBoxContainer.new()
		bhb.add_theme_constant_override("separation", 10)
		bak_c.add_child(bhb)
		var bv: VBoxContainer = VBoxContainer.new()
		bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bhb.add_child(bv)
		bv.add_child(_slot_heading("上一轮自动备份 · %s" % String(bak_meta.get("company_name", "")), bak_meta, true))
		var bts: String = String(bak_meta.get("saved_at", ""))
		bv.add_child(UiWidgets.make_label("%s  ·  现金 %s%s" % [
			String(bak_meta.get("date", "")),
			ThemeFactory.fmt_money(int(bak_meta.get("cash", 0))),
			("  ·  保存于 %s" % bts) if not bts.is_empty() else "",
		], 12, ThemeFactory.COL_MUTED))
		var b_bak: Button = UiWidgets.make_confirm_action_button("回退此备份", "确认回退？未存进度将丢失", func() -> void: on_load_slot.call(-1), "secondary", 3.0, 30.0, false)
		b_bak.custom_minimum_size = Vector2(LOAD_BTN_W, ThemeFactory.eff_btn_height(30.0))
		bhb.add_child(b_bak)

	for slot in range(1, 4):
		var path: String = "user://zgc_v2_slot%d.json" % slot
		var meta: Dictionary = GameState.slot_meta(path)
		var exists: bool = bool(meta.get("exists", false))
		# 文件在但读不出（存档版本不兼容 / 写坏）：不是空槽位，覆盖前必须两步确认
		var unreadable: bool = not exists and FileAccess.file_exists(path)
		var sc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if exists else (ThemeFactory.COL_AMBER if unreadable else ThemeFactory.COL_BORDER), ThemeFactory.COL_SURFACE)
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(sc)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		sc.add_child(hb)

		var info_v: VBoxContainer = VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info_v)
		info_v.add_child(_slot_heading("存档槽 %d · %s" % [slot, String(meta.get("company_name", "空槽位")) if exists else ("无法读取的存档" if unreadable else "空槽位")], meta))
		var ts_m: String = String(meta.get("saved_at", ""))
		var err_m: String = String(meta.get("error", ""))
		var sub_s: String = "%s  ·  现金 %s%s%s" % [
			String(meta.get("date", "")),
			ThemeFactory.fmt_money(int(meta.get("cash", 0))),
			"  ·  已IPO上市" if bool(meta.get("ipo", false)) else "",
			("  ·  保存于 %s" % ts_m) if not ts_m.is_empty() else "",
		] if exists else ((err_m if not err_m.is_empty() else "文件存在但无法读取（存档版本不兼容或已损坏）") if unreadable else "尚无存档记录")
		info_v.add_child(UiWidgets.make_label(sub_s, 12, ThemeFactory.COL_MUTED))

		var s_idx: int = slot
		var b_sv: Button = null
		var sv_disabled: bool = (state == null or state.bankrupt)
		if exists or unreadable:
			# 覆盖唯一一份手动存档必须两步确认；禁用态去掉 ⚠
			b_sv = UiWidgets.make_confirm_action_button(
				"覆盖存档槽 %d" % slot, "确认覆盖该存档？" if exists else "该槽位存档无法读取（版本不兼容或已损坏），确认用当前进度覆盖？",
				func() -> void: on_save_slot.call(s_idx), "ghost_danger", 3.0, 30.0)
			if sv_disabled:
				b_sv.text = "覆盖存档槽 %d" % slot
		else:
			b_sv = Button.new()
			b_sv.text = "保存到此槽"
			ThemeFactory.style_accent_button(b_sv, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			b_sv.pressed.connect(func() -> void: on_save_slot.call(s_idx))
		b_sv.custom_minimum_size = Vector2(SAVE_BTN_W, ThemeFactory.eff_btn_height(30.0))
		b_sv.disabled = sv_disabled
		if state == null:
			b_sv.tooltip_text = "进入游戏经营后可保存到此槽位"
		hb.add_child(b_sv)

		var b_ld: Button = null
		if exists:
			b_ld = UiWidgets.make_confirm_action_button("载入存档", "确认载入？未存进度将丢失", func() -> void: on_load_slot.call(s_idx), "secondary", 3.0, 30.0, false)
		else:
			b_ld = Button.new()
			b_ld.text = "载入存档"
			b_ld.disabled = true
			ThemeFactory.style_role_button(b_ld, "secondary", 7)
		b_ld.custom_minimum_size = Vector2(LOAD_BTN_W, ThemeFactory.eff_btn_height(30.0))
		hb.add_child(b_ld)

	if state != null:
		var end_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		box.add_child(end_card)
		var ehb: HBoxContainer = HBoxContainer.new()
		end_card.add_child(ehb)
		var el: Label = UiWidgets.make_label("随时可提前功成身退，查看【中关村名人堂】完整经营评分与历史地位评语。", 13, ThemeFactory.COL_TEXT, true)
		el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ehb.add_child(el)
		var b_ret: Button = Button.new()
		b_ret.text = "查看终局名人堂评价"
		ThemeFactory.style_accent_button(b_ret, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		b_ret.pressed.connect(on_retire)
		ehb.add_child(b_ret)


static func _add_setting_divider(parent: VBoxContainer) -> void:
	var sep: ColorRect = ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color(ThemeFactory.COL_BORDER.r, ThemeFactory.COL_BORDER.g, ThemeFactory.COL_BORDER.b, 0.55)
	parent.add_child(sep)


static func _make_setting_card(parent: Control, title: String, subtitle: String = "") -> VBoxContainer:
	var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	var bar: ColorRect = ColorRect.new()
	bar.custom_minimum_size = Vector2(3, 15)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.color = ThemeFactory.COL_GOLD
	hdr.add_child(bar)
	hdr.add_child(UiWidgets.make_label(title, 14, ThemeFactory.COL_TEXT, true))
	if not subtitle.is_empty():
		var sub: Label = UiWidgets.make_label(subtitle, 11, ThemeFactory.COL_MUTED)
		sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hdr.add_child(sub)
	_add_setting_divider(vb)
	return vb


static func _add_setting_row(parent: VBoxContainer, title: String, hint: String, add_divider: bool) -> HBoxContainer:
	if add_divider:
		_add_setting_divider(parent)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.add_theme_constant_override("separation", 2)
	row.add_child(lv)
	lv.add_child(UiWidgets.make_label(title, 13, ThemeFactory.COL_TEXT, true))
	if not hint.is_empty():
		var hl: Label = UiWidgets.make_label(hint, 11, ThemeFactory.COL_MUTED)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(hl)
	var ctrl: HBoxContainer = HBoxContainer.new()
	ctrl.add_theme_constant_override("separation", 6)
	ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ctrl)
	return ctrl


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
	var is_mobile_s: bool = AudioSynth.is_mobile_platform()
	var col_left: VBoxContainer = box
	var col_right: VBoxContainer = box
	var touch := ThemeFactory.touch_mode_active
	var single_column := is_mobile_s or (touch and box.is_inside_tree() and box.get_viewport_rect().size.x < 1200.0)
	if not single_column:
		var top_cols: HBoxContainer = HBoxContainer.new()
		top_cols.add_theme_constant_override("separation", 10)
		box.add_child(top_cols)
		col_left = VBoxContainer.new()
		col_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_left.add_theme_constant_override("separation", 10)
		top_cols.add_child(col_left)
		col_right = VBoxContainer.new()
		col_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_right.add_theme_constant_override("separation", 10)
		top_cols.add_child(col_right)

	var disp_v: VBoxContainer = _make_setting_card(col_left, "显示与画面", "缩放、画质、帧率与触控")
	var disp_card: PanelContainer = disp_v.get_parent() as PanelContainer
	if disp_card != null:
		disp_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var disp_has_row: bool = false

	if not is_mobile_s:
		var wm_ctrl: HBoxContainer = _add_setting_row(disp_v, "窗口显示模式", "切换窗口化、无边框全屏或独占全屏", disp_has_row)
		disp_has_row = true
		var cur_wm: String = audio.window_mode if audio != null else "windowed"
		for wm_it in [
			{"k": "windowed", "t": "窗口化", "w": 62},
			{"k": "borderless", "t": "无边框全屏", "w": 86},
			{"k": "fullscreen", "t": "独占全屏", "w": 74},
		]:
			var wm_k: String = String(wm_it["k"])
			var b_wm: Button = Button.new()
			b_wm.text = String(wm_it["t"])
			b_wm.custom_minimum_size = Vector2(int(wm_it["w"]), 28)
			ThemeFactory.style_role_button(b_wm, "agency" if cur_wm == wm_k else "secondary", 7)
			b_wm.pressed.connect(func() -> void:
				if audio != null:
					audio.set_window_mode(wm_k)
				on_sync_hud.call()
			)
			wm_ctrl.add_child(b_wm)

	var scale_hint := "自动适配折叠与展开，手动比例保持固定" if is_mobile_s else "2K / 4K 高分屏或小屏设备可按需调整"
	var sc_ctrl: HBoxContainer = _add_setting_row(disp_v, "界面缩放" if is_mobile_s else "界面文字缩放", scale_hint, disp_has_row)
	disp_has_row = true
	var cur_sc: float = audio.ui_scale if audio != null else 1.0
	for sc_it in [
		{"v": 0.90, "t": "90%", "w": 46},
		{"v": 1.00, "t": "自动适配" if is_mobile_s else "100%(推荐)", "w": 84},
		{"v": 1.15, "t": "115%", "w": 50},
		{"v": 1.30, "t": "130%", "w": 50},
	]:
		var sc_v: float = float(sc_it["v"])
		var is_sc_cur: bool = absf(cur_sc - sc_v) < 0.04
		var b_sc: Button = Button.new()
		b_sc.text = String(sc_it["t"])
		b_sc.custom_minimum_size = Vector2(int(sc_it["w"]), 28)
		ThemeFactory.style_role_button(b_sc, "agency" if is_sc_cur else "secondary", 7)
		b_sc.pressed.connect(func() -> void:
			if audio != null:
				audio.set_ui_scale(sc_v)
			on_sync_hud.call()
		)
		sc_ctrl.add_child(b_sc)

	var cur_gq := audio.effective_graphics_quality() if audio != null else "high"
	var quality_hint := "流畅关闭阴影，高清最多 288 万像素" if is_mobile_s else "标准最高 2K，高清最高 4K"
	if audio != null and cur_gq != audio.graphics_quality:
		quality_hint = "本次临时降档。点选画质后锁定并保存。"
	var gq_ctrl: HBoxContainer = _add_setting_row(disp_v, "3D 沙盘画质", quality_hint, true)
	for gq_it in [
		{"k": "low", "t": "流畅(核显)", "w": 82},
		{"k": "medium", "t": "标准", "w": 52},
		{"k": "high", "t": "高清(推荐)", "w": 84},
	]:
		var gq_k: String = String(gq_it["k"])
		var b_gq: Button = Button.new()
		b_gq.text = String(gq_it["t"])
		b_gq.custom_minimum_size = Vector2(int(gq_it["w"]), 28)
		ThemeFactory.style_role_button(b_gq, "agency" if cur_gq == gq_k else "secondary", 7)
		b_gq.pressed.connect(func() -> void:
			if audio != null:
				audio.set_graphics_quality(gq_k)
			on_sync_hud.call()
		)
		gq_ctrl.add_child(b_gq)

	var fps_ctrl := _add_setting_row(disp_v, "帧率上限", "降低帧率可减少发热与耗电", true)
	var cur_limit := audio.frame_limit if audio != null else 60
	for fps: int in [30, 60, 120]:
		var limit_btn := Button.new()
		limit_btn.text = {30: "节能 30", 60: "均衡 60", 120: "高刷 120"}[fps]
		limit_btn.custom_minimum_size = Vector2(72, 28)
		ThemeFactory.style_role_button(limit_btn, "agency" if fps == cur_limit else "secondary", 7)
		limit_btn.pressed.connect(func() -> void:
			if audio != null:
				audio.set_frame_limit(fps)
			on_sync_hud.call()
		)
		fps_ctrl.add_child(limit_btn)

	var sky_ctrl: HBoxContainer = _add_setting_row(disp_v, "城市天空昼夜", "默认跟随系统时间流转昼夜", true)
	var cur_sky: String = audio.sky_mode if audio != null else "auto"
	for sk_it in [
		{"k": "auto", "t": "自动(系统时间)", "w": 100},
		{"k": "day", "t": "白昼", "w": 46},
		{"k": "dusk", "t": "黄昏", "w": 46},
		{"k": "night", "t": "夜景", "w": 46},
	]:
		var sk_k: String = String(sk_it["k"])
		var b_sk: Button = Button.new()
		b_sk.text = String(sk_it["t"])
		b_sk.custom_minimum_size = Vector2(int(sk_it["w"]), 28)
		ThemeFactory.style_role_button(b_sk, "agency" if cur_sky == sk_k else "secondary", 7)
		b_sk.pressed.connect(func() -> void:
			if audio != null:
				audio.set_sky_mode(sk_k)
			on_sync_hud.call()
		)
		sky_ctrl.add_child(b_sk)

	var cur_tm: String = audio.touch_ui_mode if audio != null else "auto"
	var tm_hint := "使用大按钮，窄屏单列显示" if touch else "使用紧凑按钮"
	if cur_tm == "auto":
		tm_hint = "已识别为触屏 · 大按钮" if touch else "当前为桌面布局 · 触摸后自动切换"
	var tm_ctrl: HBoxContainer = _add_setting_row(disp_v, "触控布局", tm_hint, true)
	for tm_it in [
		{"k": "auto", "t": "自动识别", "w": 74},
		{"k": "off", "t": "桌面紧凑", "w": 74},
		{"k": "on", "t": "触屏大按钮", "w": 88},
	]:
		var tm_k: String = String(tm_it["k"])
		var b_tm: Button = Button.new()
		b_tm.text = String(tm_it["t"])
		b_tm.custom_minimum_size = Vector2(int(tm_it["w"]), 28)
		ThemeFactory.style_role_button(b_tm, "agency" if cur_tm == tm_k else "secondary", 7)
		b_tm.pressed.connect(func() -> void:
			if audio != null:
				audio.set_touch_ui_mode(tm_k)
			on_sync_hud.call()
		)
		tm_ctrl.add_child(b_tm)

	var av: VBoxContainer = _make_setting_card(col_right, "音频与音量", "五个时代的配乐与音效")
	var r_bgm: HBoxContainer = HBoxContainer.new()
	r_bgm.add_theme_constant_override("separation", 8)
	av.add_child(r_bgm)
	var bm_lbl: Label = UiWidgets.make_label("背景音乐（BGM）", 13, ThemeFactory.COL_TEXT, true)
	bm_lbl.custom_minimum_size = Vector2(114, 0)
	r_bgm.add_child(bm_lbl)
	var b_bm: Button = Button.new()
	var bm_off: bool = audio != null and audio.bgm_muted
	b_bm.text = "音乐关" if bm_off else "音乐开"
	b_bm.custom_minimum_size = Vector2(70, 28)
	ThemeFactory.style_role_button(b_bm, "secondary" if bm_off else "agency", 7)
	b_bm.pressed.connect(func() -> void:
		if audio != null:
			audio.toggle_bgm()
		on_sync_hud.call()
	)
	r_bgm.add_child(b_bm)
	var s_bgm: HSlider = HSlider.new()
	s_bgm.min_value = 0.0
	s_bgm.max_value = 100.0
	s_bgm.step = 5.0
	s_bgm.value = round((audio.bgm_volume if audio != null else 0.8) * 100.0)
	s_bgm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_bgm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s_bgm.modulate.a = 0.45 if bm_off else 1.0
	r_bgm.add_child(s_bgm)
	var v_bgm: Label = UiWidgets.make_label("%d%%" % int(s_bgm.value), 12, ThemeFactory.COL_MUTED if bm_off else ThemeFactory.COL_TEXT, true)
	v_bgm.modulate.a = 0.45 if bm_off else 1.0
	v_bgm.custom_minimum_size = Vector2(38, 0)
	v_bgm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r_bgm.add_child(v_bgm)
	s_bgm.value_changed.connect(func(val: float) -> void:
		if is_instance_valid(v_bgm):
			v_bgm.text = "%d%%" % int(val)
		if audio != null:
			audio.set_bgm_volume(val / 100.0, false)
	)
	s_bgm.drag_ended.connect(func(_changed: bool) -> void:
		if audio != null and DisplayServer.get_name() != "headless":
			audio.save_settings()
	)

	_add_setting_divider(av)
	var r_sfx: HBoxContainer = HBoxContainer.new()
	r_sfx.add_theme_constant_override("separation", 8)
	av.add_child(r_sfx)
	var sx_lbl: Label = UiWidgets.make_label("交互音效（SFX）", 13, ThemeFactory.COL_TEXT, true)
	sx_lbl.custom_minimum_size = Vector2(114, 0)
	r_sfx.add_child(sx_lbl)
	var b_sx: Button = Button.new()
	var sx_off: bool = audio != null and audio.sfx_muted
	b_sx.text = "音效关" if sx_off else "音效开"
	b_sx.custom_minimum_size = Vector2(70, 28)
	ThemeFactory.style_role_button(b_sx, "secondary" if sx_off else "agency", 7)
	b_sx.pressed.connect(func() -> void:
		if audio != null:
			audio.toggle_sfx()
		on_sync_hud.call()
	)
	r_sfx.add_child(b_sx)
	var s_sfx: HSlider = HSlider.new()
	s_sfx.min_value = 0.0
	s_sfx.max_value = 100.0
	s_sfx.step = 5.0
	s_sfx.value = round((audio.sfx_volume if audio != null else 0.85) * 100.0)
	s_sfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_sfx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s_sfx.modulate.a = 0.45 if sx_off else 1.0
	r_sfx.add_child(s_sfx)
	var v_sfx: Label = UiWidgets.make_label("%d%%" % int(s_sfx.value), 12, ThemeFactory.COL_MUTED if sx_off else ThemeFactory.COL_TEXT, true)
	v_sfx.modulate.a = 0.45 if sx_off else 1.0
	v_sfx.custom_minimum_size = Vector2(38, 0)
	v_sfx.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r_sfx.add_child(v_sfx)
	s_sfx.value_changed.connect(func(val: float) -> void:
		if is_instance_valid(v_sfx):
			v_sfx.text = "%d%%" % int(val)
		if audio != null:
			audio.set_sfx_volume(val / 100.0, false)
			audio.play_sfx("click")
	)
	s_sfx.drag_ended.connect(func(_changed: bool) -> void:
		if audio != null and DisplayServer.get_name() != "headless":
			audio.save_settings()
	)

	var ver_s: String = String(ProjectSettings.get_setting("application/config/version", "4.0.0"))
	var save_v: VBoxContainer = _make_setting_card(col_right, "存档与提醒", "v%s · %s" % [ver_s, PlatformBridge.get_platform_summary()])

	# F5 在面板关闭时直接把当前进度写入存档槽 1（无二次确认），文案必须如实说明
	var sv_ctrl: HBoxContainer = _add_setting_row(save_v, "手动存读档" if is_mobile_s else "手动存读档与目录", "3 个存档槽，每槽保留双备份" if touch else "3 槽双备份，F5 快存会覆盖槽 1", false)
	if in_game and on_open_saves.is_valid():
		var b_sv: Button = UiWidgets.make_icon_button("存档 / 读档", "save")
		b_sv.custom_minimum_size = Vector2(142, 28)
		ThemeFactory.style_role_button(b_sv, "gold", 7)
		b_sv.pressed.connect(on_open_saves)
		sv_ctrl.add_child(b_sv)
	var b_dir: Button = Button.new()
	b_dir.text = "打开存档与日志目录"
	b_dir.custom_minimum_size = Vector2(138, 28)
	ThemeFactory.style_ghost_button(b_dir, ThemeFactory.COL_PRIMARY, 7)
	b_dir.pressed.connect(func() -> void:
		if DisplayServer.get_name() != "headless":
			OS.shell_open(ProjectSettings.globalize_path("user://"))
	)
	if is_mobile_s:
		b_dir.free()
	else:
		sv_ctrl.add_child(b_dir)

	var as_ctrl: HBoxContainer = _add_setting_row(save_v, "自动存盘频率", "双备份防丢档，退出自动存盘", true)
	var cur_iv: int = (audio.auto_save_interval_months if audio.auto_save_enabled else 0) if audio != null else 3
	for as_it in [
		{"iv": 1, "t": "每月", "w": 46},
		{"iv": 3, "t": "每3月(推荐)", "w": 88},
		{"iv": 12, "t": "每年", "w": 46},
		{"iv": 0, "t": "关闭", "w": 46},
	]:
		var iv_val: int = int(as_it["iv"])
		var b_as_i: Button = Button.new()
		b_as_i.text = String(as_it["t"])
		b_as_i.custom_minimum_size = Vector2(int(as_it["w"]), 28)
		ThemeFactory.style_role_button(b_as_i, "agency" if cur_iv == iv_val else "secondary", 7)
		b_as_i.pressed.connect(func() -> void:
			if audio != null:
				audio.set_auto_save_interval(iv_val)
			on_sync_hud.call()
		)
		as_ctrl.add_child(b_as_i)

	var pop_ctrl: HBoxContainer = _add_setting_row(save_v, "月度商报与弹框", "控制商报、警报与新品自动弹出", true)
	var cur_pm: String = audio.popup_notice_mode if audio != null else "all"
	for pm_it in [
		{"k": "all", "t": "每月商报+重要快报(推荐)", "w": 164},
		{"k": "launch_only", "t": "仅自研发布", "w": 84},
	]:
		var pm_k: String = String(pm_it["k"])
		var b_pm: Button = Button.new()
		b_pm.text = String(pm_it["t"])
		b_pm.custom_minimum_size = Vector2(int(pm_it["w"]), 28)
		ThemeFactory.style_role_button(b_pm, "agency" if cur_pm == pm_k else "secondary", 7)
		b_pm.pressed.connect(func() -> void:
			if audio != null:
				audio.set_popup_notice_mode(pm_k)
			on_sync_hud.call()
		)
		pop_ctrl.add_child(b_pm)

	var act_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
	box.add_child(act_card)
	var act_v: VBoxContainer = VBoxContainer.new()
	act_v.add_theme_constant_override("separation", 8)
	act_card.add_child(act_v)
	var hk_lbl: Label = UiWidgets.make_label("键盘快捷键指南：1–5 视图 · Tab 切地图/总部 · Space / Shift+Space 推进 1/3 月 · N 商报 · R 月报 · T 人才 · B 股市 · V 商战 · H 观景 · F5 快存 · Esc 关闭", 11, ThemeFactory.COL_MUTED)
	if touch:
		hk_lbl.text = "单指拖动地图，双指捏合缩放、旋转视角。点建筑查看详情，点弹窗外侧返回地图。"
	hk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	act_v.add_child(hk_lbl)
	_add_setting_divider(act_v)
	var act_h: HBoxContainer = HBoxContainer.new()
	act_h.add_theme_constant_override("separation", 8)
	act_v.add_child(act_h)
	var b_intro2: Button = Button.new()
	b_intro2.text = "重播开场历史画卷"
	b_intro2.custom_minimum_size = Vector2(134, 34)
	ThemeFactory.style_ghost_button(b_intro2, ThemeFactory.COL_GOLD_DARK, 7)
	b_intro2.pressed.connect(on_replay_intro)
	act_h.add_child(b_intro2)
	if on_open_hof.is_valid():
		var b_hof2: Button = Button.new()
		b_hof2.text = "创业名人堂"
		b_hof2.custom_minimum_size = Vector2(96, 34)
		ThemeFactory.style_ghost_button(b_hof2, ThemeFactory.COL_GOLD_DARK, 7)
		b_hof2.pressed.connect(on_open_hof)
		act_h.add_child(b_hof2)
	if on_open_credits.is_valid():
		var b_cred2: Button = Button.new()
		b_cred2.text = "关于致谢"
		b_cred2.custom_minimum_size = Vector2(84, 34)
		ThemeFactory.style_ghost_button(b_cred2, ThemeFactory.COL_PRIMARY, 7)
		b_cred2.pressed.connect(on_open_credits)
		act_h.add_child(b_cred2)
	var sp_q: Control = Control.new()
	sp_q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_h.add_child(sp_q)
	if in_game:
		var b_title: Button = Button.new()
		b_title.text = "返回标题界面"
		b_title.custom_minimum_size = Vector2(114, 34)
		ThemeFactory.style_ghost_button(b_title, ThemeFactory.COL_PRIMARY, 7)
		b_title.pressed.connect(on_return_title)
		act_h.add_child(b_title)
	var b_quit: Button = Button.new()
	b_quit.text = "退出游戏到桌面"
	b_quit.custom_minimum_size = Vector2(126, 34)
	ThemeFactory.style_accent_button(b_quit, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED, Color.WHITE, 7)
	b_quit.pressed.connect(on_quit_app)
	act_h.add_child(b_quit)


static func render_ending(box: VBoxContainer, state: GameState, data: DataLoader, on_restart: Callable, on_continue: Callable, on_open_hof: Callable = Callable()) -> void:
	var ev: Dictionary = ProgressionSim.evaluate_final_score(state, data)
	box.add_child(UiWidgets.GoldenRibbonBanner.new("✦ 终局成就殿堂 · 创业 %d 年荣光评定 (%d-%d) ✦" % [int(ev["years_played"]), state.start_year, state.year], true))

	var hero: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_WARM, true, 12, 8)
	box.add_child(hero)
	var vp_w_end: float = box.get_viewport_rect().size.x if box.is_inside_tree() else 1280.0
	var two_col_end: bool = ThemeFactory.responsive_grid_columns(vp_w_end, 2, 430.0) >= 2
	var hh: BoxContainer = HBoxContainer.new() if two_col_end else VBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero.add_child(hh)

	# 对照设计稿 #15 左栏：镀金月桂盾章 + 企业称号/流派徽章 + 结语
	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(288, 0)
	left_v.alignment = BoxContainer.ALIGNMENT_CENTER
	left_v.add_theme_constant_override("separation", 4)
	hh.add_child(left_v)

	var crest_wrap: HBoxContainer = HBoxContainer.new()
	crest_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	left_v.add_child(crest_wrap)
	var end_crest: UiWidgets.GoldenLaunchCrest = UiWidgets.GoldenLaunchCrest.new(
		"%s级" % String(ev["grade"]),
		"%d / %d分" % [int(ev["score"]), int(ev.get("score_max", ProgressionSim.SCORE_MAX))],
		String(ev["rank_title"]),
		"成就殿堂级荣光"
	)
	crest_wrap.add_child(end_crest)

	var co_lbl: Label = UiWidgets.make_label("%s · %s" % [state.company_name, String(ev["rank_title"])], 15, ThemeFactory.COL_TEXT, true)
	co_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	co_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_v.add_child(co_lbl)

	var badge_flow: HFlowContainer = HFlowContainer.new()
	badge_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	badge_flow.add_theme_constant_override("h_separation", 6)
	badge_flow.add_theme_constant_override("v_separation", 4)
	left_v.add_child(badge_flow)
	badge_flow.add_child(UiWidgets.make_badge("创始人 " + state.founder_name, ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
	badge_flow.add_child(UiWidgets.make_badge("★ " + String(state.founder_talent().title), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	var arch_s: String = String(ev.get("archetype_tag", ""))
	var arch_ex: String = String(ev.get("archetype_ex_tag", ""))
	var promote_ex: bool = bool(ev.get("headline_promote", false))
	var main_arch: String = arch_ex if (promote_ex and not arch_ex.is_empty()) else arch_s
	if not main_arch.is_empty():
		badge_flow.add_child(UiWidgets.make_badge("流派 · " + main_arch, ThemeFactory.COL_PRIMARY, Color.WHITE))
	if not arch_ex.is_empty() and arch_ex != main_arch:
		badge_flow.add_child(UiWidgets.make_badge("★ " + arch_ex, ThemeFactory.COL_GOLD_DARK, Color.WHITE))
	if state.start_year > 1984:
		badge_flow.add_child(UiWidgets.make_badge("%d时代剧本" % state.start_year, ThemeFactory.COL_AGENCY, Color.WHITE))
	if state.npc_difficulty == "hardcore" or state.hardcore_mode:
		badge_flow.add_child(UiWidgets.make_badge("★ 硬核难度", ThemeFactory.COL_RED_DARK, Color.WHITE))
	elif state.npc_difficulty == "challenge":
		badge_flow.add_child(UiWidgets.make_badge("◆ 挑战难度", ThemeFactory.COL_AGENCY_DARK, Color.WHITE))
	elif state.npc_difficulty == "easy":
		badge_flow.add_child(UiWidgets.make_badge("○ 轻松难度", ThemeFactory.COL_GREEN_DARK, Color.WHITE))
	if state.endless_mode:
		badge_flow.add_child(UiWidgets.make_badge("∞ 无尽长青", ThemeFactory.COL_GOLD_DARK, Color.WHITE))

	var score_line: String = "历程 %s（%d年） · 得分 %d/%d" % [
		state.date_string(), int(ev["years_played"]), int(ev["score"]), int(ev.get("score_max", ProgressionSim.SCORE_MAX)),
	]
	if state.bankrupt and int(ev.get("raw_score", int(ev["score"]))) > int(ev["score"]):
		score_line += "（破产折算前%d分）" % int(ev["raw_score"])
	var sc_l: Label = UiWidgets.make_label(score_line, 12, ThemeFactory.COL_AMBER_HOVER, true)
	sc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_v.add_child(sc_l)

	var ep_txt: String = String(ev.get("epilogue", ""))
	var ex_line: String = String(ev.get("archetype_ex_line", ""))
	var cmt_parts: PackedStringArray = PackedStringArray()
	cmt_parts.append(String(ev["comment"]))
	if not ex_line.is_empty():
		cmt_parts.append(ex_line)
	if not ep_txt.is_empty():
		cmt_parts.append(ep_txt)
	var cl: Label = UiWidgets.make_label("\n\n".join(cmt_parts), 12, ThemeFactory.COL_TEXT_SUB)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_v.add_child(cl)

	# 对照设计稿 #15 右栏：各维度分项进度条明细
	var bd_bay: PanelContainer = PanelContainer.new()
	bd_bay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bd_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 10, 10))
	hh.add_child(bd_bay)
	var bd_arr: Array = ev.get("breakdown", [])
	bd_bay.add_child(UiWidgets.make_score_breakdown_rows(bd_arr, false))

	# 对照设计稿 #15：评分条下方的「N/16 商业成就已同步至 Steamworks」联动脉标
	var ach_map_end: Dictionary = ProfileStore.get_unlocked_map()
	var ach_unlocked_end: int = 0
	for ach_end in ProfileStore.ACHIEVEMENTS:
		if _ending_ach_unlocked(ach_map_end, String(ach_end.get("id", ""))):
			ach_unlocked_end += 1
	var steam_row: HBoxContainer = HBoxContainer.new()
	steam_row.add_theme_constant_override("separation", 8)
	box.add_child(steam_row)
	EmpireView.add_summary(box, state, data, true)
	steam_row.add_child(UiWidgets.make_badge("✓ %d/%d 商业成就已同步至 Steamworks" % [ach_unlocked_end, ProfileStore.ACHIEVEMENTS.size()], ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	steam_row.add_child(UiWidgets.make_badge("Steam成就联动" if PlatformBridge.is_steam_active() else "本地档案 · Steam 映射就绪", ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))
	steam_row.add_child(UiWidgets.make_badge("v4.0.0", ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("峰值净资产", ThemeFactory.fmt_compact_money(int(ev["peak_net_worth"])), ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("累计总营收", ThemeFactory.fmt_compact_money(int(ev["total_revenue"])), ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("自研上市产品", "%d 款" % int(ev["own_products"]), ThemeFactory.COL_PURPLE))
	krow.add_child(UiWidgets.make_kpi_tile("成就里程碑", "%d / %d" % [int(ev["milestones_done"]), int(ev["milestones_total"])], ThemeFactory.COL_AMBER_HOVER))

	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w_end, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 5)
	box.add_child(grid)
	for ms in data.milestones:
		var mid: String = String(ms["id"])
		var done: bool = state.achieved_milestones.has(mid)
		var mc: PanelContainer = PanelContainer.new()
		mc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if done else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN if done else ThemeFactory.COL_BORDER, 10, 1, 10, 5, 1))
		mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(mc)
		var mh: HBoxContainer = HBoxContainer.new()
		mc.add_child(mh)
		var era_ms: String = String(ms.get("era_hint", ""))
		var title_ms: String = ("【%s】" % era_ms) if not era_ms.is_empty() else ""
		var ml: Label = UiWidgets.make_label("%s%s — %s" % [title_ms, String(ms["title"]), String(ms["desc"])], 12, ThemeFactory.COL_TEXT if done else ThemeFactory.COL_MUTED, done)
		ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mh.add_child(ml)
		mh.add_child(UiWidgets.make_badge(String(state.achieved_milestones.get(mid, "未达成")) if done else "未达成", ThemeFactory.COL_GREEN if done else ThemeFactory.COL_SURFACE_SOFT, Color.WHITE if done else ThemeFactory.COL_MUTED))

	if not state.chronicle.is_empty():
		var chr_card: PanelContainer = PanelContainer.new()
		chr_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 10, 1, 10, 6))
		box.add_child(chr_card)
		var chv: VBoxContainer = VBoxContainer.new()
		chv.add_theme_constant_override("separation", 3)
		chr_card.add_child(chv)
		chv.add_child(UiWidgets.make_label("企业创业编年史高光（共记录 %d 项大事）" % state.chronicle.size(), 11, ThemeFactory.COL_PRIMARY_HOVER, true))
		var chr_parts: Array = []
		for ci_e in range(mini(4, state.chronicle.size())):
			var ce: Dictionary = state.chronicle[ci_e]
			chr_parts.append("%s【%s】%s" % [String(ce.get("date", "")), String(ce.get("tag", "")), String(ce.get("text", ""))])
		var cl_chr: Label = UiWidgets.make_label("  ·  ".join(chr_parts), 11, ThemeFactory.COL_TEXT_SUB)
		cl_chr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		chv.add_child(cl_chr)

	var brow: HBoxContainer = HBoxContainer.new()
	brow.name = "EndingActions"
	brow.add_theme_constant_override("separation", 12)
	box.add_child(brow)
	if not state.bankrupt and (not state.completed_43_years or state.endless_mode):
		var bc: Button = Button.new()
		bc.text = "返回中关村继续经营"
		bc.custom_minimum_size = Vector2(180, 40)
		ThemeFactory.style_ghost_button(bc, ThemeFactory.COL_PRIMARY)
		bc.pressed.connect(on_continue)
		brow.add_child(bc)
	elif not state.bankrupt and state.completed_43_years and not state.endless_mode:
		var b_endless: Button = Button.new()
		var end_year := TurnEngine.scenario_end_year(state)
		b_endless.text = "开启 %d+ 无尽长青模式 →" % (end_year + 1)
		b_endless.tooltip_text = "保留 %d 年名人堂战绩，从 %d 年 1 月继续经营。" % [end_year, end_year + 1]
		b_endless.custom_minimum_size = Vector2(216, 40)
		ThemeFactory.style_role_button(b_endless, "positive", 7)
		b_endless.pressed.connect(func() -> void:
			state.final_month_settled = true
			state.endless_mode = true
			# completed_43_years 同时承担普通回合锁定职责；无尽模式必须先解除锁定，
			# 否则主界面会再次打开终局面板，无法进入次年。
			state.completed_43_years = false
			state.add_chronicle("无尽征途", "完成 %d 年收官，从 %d 年起继续经营。" % [end_year, end_year + 1])
			on_continue.call()
		)
		brow.add_child(b_endless)
	if on_open_hof.is_valid():
		var bhof: Button = Button.new()
		bhof.text = "查看名人堂荣耀榜"
		bhof.custom_minimum_size = Vector2(168, 40)
		ThemeFactory.style_ghost_button(bhof, ThemeFactory.COL_GOLD_DARK)
		bhof.pressed.connect(on_open_hof)
		brow.add_child(bhof)
	var br: Button = Button.new()
	br.text = "开启新一局中关村传奇"
	br.custom_minimum_size = Vector2(220, 44)
	ThemeFactory.style_role_button(br, "gold")
	br.add_theme_font_size_override("font_size", 16)
	br.add_theme_font_override("font", ThemeFactory.get_bold_font())
	br.pressed.connect(on_restart)
	brow.add_child(br)
	var end_pad: Control = Control.new()
	end_pad.custom_minimum_size = Vector2(0, 8)
	box.add_child(end_pad)


# Steam 商业成就解锁判定（与名人堂同一口径：布尔 / 非空字符串 / 非空值）
static func _ending_ach_unlocked(unlocked_map: Dictionary, ach_id: String) -> bool:
	if not unlocked_map.has(ach_id):
		return false
	var val: Variant = unlocked_map[ach_id]
	if val is bool:
		return bool(val)
	if val is String:
		return not String(val).is_empty()
	return val != null
