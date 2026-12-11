class_name SettingsSavesPanel
extends RefCounted

# 存档管理、系统设置与终局名人堂评价面板


static func render_saves(box: VBoxContainer, state: GameState, on_save_slot: Callable, on_load_slot: Callable, on_retire: Callable) -> void:
	box.add_child(UiWidgets.make_section_header("多槽位本地存档与自动双备份", "支持滚动自动双备份（最新自动档 + 上一轮备份）与 3 个独立手动存档槽，原子写盘防崩溃丢档"))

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
	av.add_child(UiWidgets.make_label("最新自动存档 · %s" % (String(auto_meta.get("company_name", "自动备份")) if auto_ok else "尚无自动存档"), 15, ThemeFactory.COL_TEXT, true))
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
	if state != null and not state.bankrupt:
		var b_as_now: Button = Button.new()
		b_as_now.text = "立即自动存盘"
		ThemeFactory.style_ghost_button(b_as_now, ThemeFactory.COL_GOLD)
		b_as_now.pressed.connect(func() -> void: on_save_slot.call(0))
		ahb.add_child(b_as_now)
	var b_auto: Button = Button.new()
	b_auto.text = "载入自动存档"
	b_auto.disabled = not auto_ok
	ThemeFactory.style_accent_button(b_auto, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
	b_auto.pressed.connect(func() -> void: on_load_slot.call(0))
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
		bv.add_child(UiWidgets.make_label("上一轮自动备份 · %s" % String(bak_meta.get("company_name", "")), 14, ThemeFactory.COL_TEXT_SUB, true))
		var bts: String = String(bak_meta.get("saved_at", ""))
		bv.add_child(UiWidgets.make_label("%s  ·  现金 %s%s" % [
			String(bak_meta.get("date", "")),
			ThemeFactory.fmt_money(int(bak_meta.get("cash", 0))),
			("  ·  保存于 %s" % bts) if not bts.is_empty() else "",
		], 12, ThemeFactory.COL_MUTED))
		var b_bak: Button = Button.new()
		b_bak.text = "回退此备份"
		ThemeFactory.style_ghost_button(b_bak, ThemeFactory.COL_TEXT_SUB)
		b_bak.pressed.connect(func() -> void: on_load_slot.call(-1))
		bhb.add_child(b_bak)

	for slot in range(1, 4):
		var path: String = "user://zgc_v2_slot%d.json" % slot
		var meta: Dictionary = GameState.slot_meta(path)
		var exists: bool = bool(meta.get("exists", false))
		var sc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if exists else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
		box.add_child(sc)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		sc.add_child(hb)

		var info_v: VBoxContainer = VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info_v)
		info_v.add_child(UiWidgets.make_label("存档槽 %d · %s" % [slot, String(meta.get("company_name", "空槽位")) if exists else "空槽位"], 15, ThemeFactory.COL_TEXT, true))
		var ts_m: String = String(meta.get("saved_at", ""))
		var sub_s: String = "%s  ·  现金 %s%s%s" % [
			String(meta.get("date", "")),
			ThemeFactory.fmt_money(int(meta.get("cash", 0))),
			"  ·  已IPO上市" if bool(meta.get("ipo", false)) else "",
			("  ·  保存于 %s" % ts_m) if not ts_m.is_empty() else "",
		] if exists else "尚无存档记录"
		info_v.add_child(UiWidgets.make_label(sub_s, 12, ThemeFactory.COL_MUTED))

		var s_idx: int = slot
		var b_sv: Button = Button.new()
		b_sv.text = "保存到此槽"
		ThemeFactory.style_accent_button(b_sv, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		b_sv.pressed.connect(func() -> void: on_save_slot.call(s_idx))
		hb.add_child(b_sv)

		var b_ld: Button = Button.new()
		b_ld.text = "载入存档"
		b_ld.disabled = not exists
		ThemeFactory.style_ghost_button(b_ld, ThemeFactory.COL_GREEN_DARK)
		b_ld.pressed.connect(func() -> void: on_load_slot.call(s_idx))
		hb.add_child(b_ld)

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
	var is_mobile_s: bool = OS.has_feature("mobile")
	var col_left: VBoxContainer = box
	var col_right: VBoxContainer = box
	if not is_mobile_s:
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

	var disp_v: VBoxContainer = _make_setting_card(col_left, "显示与画面", "窗口、缩放、3D 画质与昼夜天光")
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
			ThemeFactory.style_role_button(b_wm, "navy" if cur_wm == wm_k else "secondary", 7)
			b_wm.pressed.connect(func() -> void:
				if audio != null:
					audio.set_window_mode(wm_k)
				on_sync_hud.call()
			)
			wm_ctrl.add_child(b_wm)

	var sc_ctrl: HBoxContainer = _add_setting_row(disp_v, "界面文字缩放", "2K / 4K 高分屏或小屏设备可按需调整", disp_has_row)
	disp_has_row = true
	var cur_sc: float = audio.ui_scale if audio != null else 1.0
	for sc_it in [
		{"v": 0.90, "t": "90%", "w": 46},
		{"v": 1.00, "t": "100%(推荐)", "w": 84},
		{"v": 1.15, "t": "115%", "w": 50},
		{"v": 1.30, "t": "130%", "w": 50},
	]:
		var sc_v: float = float(sc_it["v"])
		var is_sc_cur: bool = absf(cur_sc - sc_v) < 0.04
		var b_sc: Button = Button.new()
		b_sc.text = String(sc_it["t"])
		b_sc.custom_minimum_size = Vector2(int(sc_it["w"]), 28)
		ThemeFactory.style_role_button(b_sc, "navy" if is_sc_cur else "secondary", 7)
		b_sc.pressed.connect(func() -> void:
			if audio != null:
				audio.set_ui_scale(sc_v)
			on_sync_hud.call()
		)
		sc_ctrl.add_child(b_sc)

	var gq_ctrl: HBoxContainer = _add_setting_row(disp_v, "3D 沙盘画质", "轻薄本核显可切「流畅」关阴影", true)
	var cur_gq: String = audio.graphics_quality if audio != null else "high"
	for gq_it in [
		{"k": "low", "t": "流畅(核显)", "w": 82},
		{"k": "medium", "t": "标准", "w": 52},
		{"k": "high", "t": "高清(推荐)", "w": 84},
	]:
		var gq_k: String = String(gq_it["k"])
		var b_gq: Button = Button.new()
		b_gq.text = String(gq_it["t"])
		b_gq.custom_minimum_size = Vector2(int(gq_it["w"]), 28)
		ThemeFactory.style_role_button(b_gq, "navy" if cur_gq == gq_k else "secondary", 7)
		b_gq.pressed.connect(func() -> void:
			if audio != null:
				audio.set_graphics_quality(gq_k)
			on_sync_hud.call()
		)
		gq_ctrl.add_child(b_gq)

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
		ThemeFactory.style_role_button(b_sk, "navy" if cur_sky == sk_k else "secondary", 7)
		b_sk.pressed.connect(func() -> void:
			if audio != null:
				audio.set_sky_mode(sk_k)
			on_sync_hud.call()
		)
		sky_ctrl.add_child(b_sk)

	var av: VBoxContainer = _make_setting_card(col_right, "音频与音量", "四时代背景乐与交互音效")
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
	ThemeFactory.style_role_button(b_bm, "danger" if bm_off else "navy", 7)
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
	s_bgm.modulate.a = 0.42 if bm_off else 1.0
	r_bgm.add_child(s_bgm)
	var v_bgm: Label = UiWidgets.make_label("%d%%" % int(s_bgm.value), 12, ThemeFactory.COL_MUTED if bm_off else ThemeFactory.COL_TEXT, true)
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
	ThemeFactory.style_role_button(b_sx, "danger" if sx_off else "navy", 7)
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
	s_sfx.modulate.a = 0.42 if sx_off else 1.0
	r_sfx.add_child(s_sfx)
	var v_sfx: Label = UiWidgets.make_label("%d%%" % int(s_sfx.value), 12, ThemeFactory.COL_MUTED if sx_off else ThemeFactory.COL_TEXT, true)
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

	var ver_s: String = String(ProjectSettings.get_setting("application/config/version", "2.7.0"))
	var save_v: VBoxContainer = _make_setting_card(col_right, "存档与提醒", "v%s · %s" % [ver_s, PlatformBridge.get_platform_summary()])

	var sv_ctrl: HBoxContainer = _add_setting_row(save_v, "手动存读档与目录", "3 槽位手动存读（F5 快存）+ 双备份", false)
	if in_game and on_open_saves.is_valid():
		var b_sv: Button = UiWidgets.make_icon_button("存档 / 读档（F5）", "save")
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
	sv_ctrl.add_child(b_dir)

	var as_ctrl: HBoxContainer = _add_setting_row(save_v, "自动存盘频率", "双备份滚动防丢档，退出前自动存盘", true)
	var cur_iv: int = (audio.auto_save_interval_months if audio.auto_save_enabled else 0) if audio != null else 1
	for as_it in [
		{"iv": 1, "t": "每月(推荐)", "w": 84},
		{"iv": 3, "t": "每季", "w": 46},
		{"iv": 12, "t": "每年", "w": 46},
		{"iv": 0, "t": "关闭", "w": 46},
	]:
		var iv_val: int = int(as_it["iv"])
		var b_as_i: Button = Button.new()
		b_as_i.text = String(as_it["t"])
		b_as_i.custom_minimum_size = Vector2(int(as_it["w"]), 28)
		ThemeFactory.style_role_button(b_as_i, "navy" if cur_iv == iv_val else "secondary", 7)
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
		ThemeFactory.style_role_button(b_pm, "navy" if cur_pm == pm_k else "secondary", 7)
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
	var sky_tex: Texture2D = ThemeFactory.get_title_key_art_tex()
	if sky_tex != null:
		var sky_card: PanelContainer = PanelContainer.new()
		sky_card.custom_minimum_size = Vector2(0, 62)
		sky_card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		sky_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#1C2421"), ThemeFactory.COL_AMBER, 14, 2, 0, 0, 5))
		box.add_child(sky_card)
		var str_r: TextureRect = TextureRect.new()
		str_r.texture = sky_tex
		str_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		str_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		str_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		sky_card.add_child(str_r)

	var hero: PanelContainer = PanelContainer.new()
	hero.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER, 14, 1, 14, 8, 4))
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero.add_child(hh)

	var gbox: PanelContainer = PanelContainer.new()
	gbox.custom_minimum_size = Vector2(78, 78)
	gbox.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_HOVER, Color.WHITE, 16, 3, 0, 0, 6))
	hh.add_child(gbox)
	var gl: Label = UiWidgets.make_label(String(ev["grade"]), 34, Color.WHITE, true)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gbox.add_child(gl)

	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 3)
	hh.add_child(tv)
	var title_h_e: HBoxContainer = HBoxContainer.new()
	title_h_e.add_theme_constant_override("separation", 8)
	tv.add_child(title_h_e)
	title_h_e.add_child(UiWidgets.make_label("%s · %s" % [state.company_name, String(ev["rank_title"])], 18, ThemeFactory.COL_TEXT, true))
	var arch_s: String = String(ev.get("archetype_tag", ""))
	if not arch_s.is_empty():
		title_h_e.add_child(UiWidgets.make_badge("流派 · " + arch_s, ThemeFactory.COL_PRIMARY, Color.WHITE))
	var score_line: String = "经营历程：%s（共 %d 年） · 综合得分 %d / %d" % [
		state.date_string(), int(ev["years_played"]), int(ev["score"]), int(ev.get("score_max", ProgressionSim.SCORE_MAX)),
	]
	if state.bankrupt and int(ev.get("raw_score", int(ev["score"]))) > int(ev["score"]):
		score_line += "（破产折算前 %d 分）" % int(ev["raw_score"])
	tv.add_child(UiWidgets.make_label(score_line, 12, ThemeFactory.COL_AMBER_HOVER, true))
	var ep_txt: String = String(ev.get("epilogue", ""))
	var full_cmt: String = String(ev["comment"]) + ((" " + ep_txt) if not ep_txt.is_empty() else "")
	var cl: Label = UiWidgets.make_label(full_cmt, 11, ThemeFactory.COL_TEXT_SUB)
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(cl)

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("峰值净资产", ThemeFactory.fmt_compact_money(int(ev["peak_net_worth"])), ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("累计总营收", ThemeFactory.fmt_compact_money(int(ev["total_revenue"])), ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("自研上市产品", "%d 款" % int(ev["own_products"]), ThemeFactory.COL_PURPLE))
	krow.add_child(UiWidgets.make_kpi_tile("成就里程碑", "%d / %d" % [int(ev["milestones_done"]), int(ev["milestones_total"])], ThemeFactory.COL_AMBER_HOVER))

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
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
	brow.add_theme_constant_override("separation", 12)
	box.add_child(brow)
	if not state.bankrupt and not state.completed_43_years:
		var bc: Button = Button.new()
		bc.text = "返回中关村继续经营"
		bc.custom_minimum_size = Vector2(180, 40)
		ThemeFactory.style_ghost_button(bc, ThemeFactory.COL_PRIMARY)
		bc.pressed.connect(on_continue)
		brow.add_child(bc)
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
