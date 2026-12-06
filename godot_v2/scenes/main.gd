extends Control

const SAVE_PATH: String = "user://zgc_v2_slot1.json"
const INTRO_FLAG_PATH: String = "user://zgc_v2_intro_seen.flag"

var data: DataLoader = null
var state: GameState = null
var active_view: String = "city"
var selected_protagonist: String = "speculator"

var _start_screen: Control = null
var _intro_overlay: IntroScrollOverlay = null
var _game_layer: Control = null
var _city_view: CityMapView = null
var _office_view: OfficeInteriorView = null
var _panels: GamePanels = null
var _audio: AudioSynth = null

var _lbl_company: Label = null
var _lbl_rank_badge: Label = null
var _lbl_era: Label = null
var _lbl_date: Label = null
var _year_prog_bar: ProgressBar = null
var _lbl_cash: Label = null
var _net_delta_pill: PanelContainer = null
var _lbl_net_delta: Label = null
var _lbl_debt: Label = null
var _debt_wrap: Control = null
var _lbl_rep: Label = null
var _btn_city: Button = null
var _btn_office: Button = null
var _btn_mute: Button = null
var _btn_bgm: Button = null
var _btn_market: Button = null
var _btn_research: Button = null
var _btn_factory: Button = null
var _btn_talent: Button = null
var _btn_stocks: Button = null
var _btn_rivalry: Button = null
var _btn_newspaper: Button = null
var _dot_market: PanelContainer = null
var _dot_talent: PanelContainer = null
var _dot_rivalry: PanelContainer = null
var _dot_newspaper: PanelContainer = null
var _company_name_idx: int = 0
const PRESET_COMPANY_NAMES: Array = [
	"华德科技公司",
	"海淀微机实业",
	"科海电子技术",
	"京华电脑公司",
	"燕园软件开发",
	"曙光计算技术",
	"昆仑数码实业",
	"信通汉卡科技",
]

var _guide_wrap: Control = null
var _guide_card: PanelContainer = null
var _guide_box: VBoxContainer = null
var _guide_collapsed: bool = false
var _onboarding_done_shown: bool = false
var _onboarding_done_hidden: bool = false
var _onboarding_done_card: PanelContainer = null
var _guide_first_pulse_done: bool = false
var _hof_recorded_for_run: bool = false
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _toast_timer: float = 0.0
var _banner_panel: PanelContainer = null
var _banner_title: Label = null
var _banner_sub: Label = null
var _banner_timer: float = 0.0
var _displayed_cash: int = 0
var _cash_initialized: bool = false
var _cash_tween: Tween = null
var _company_input: LineEdit = null
var _btn_load_start: Button = null
var _protag_cards: Dictionary = {}


func _ready() -> void:
	theme = ThemeFactory.build_app_theme()
	data = DataLoader.load_all("res://data")
	_audio = AudioSynth.new()
	add_child(_audio)
	_build_game_layer()
	_build_start_screen()
	_build_intro_overlay()
	_build_toast()
	_build_milestone_banner()
	_sync_audio_hud_buttons()
	if not data.is_valid():
		_show_toast("核心数据表加载异常（缺失或损坏 %d 项），请检查 godot_v2/data/ 文件完整性！" % data.load_errors.size())
	_show_start_screen()
	if _should_auto_play_intro():
		_mark_intro_seen()
		_show_intro_scroll()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false
			if state != null and _game_layer != null and _game_layer.visible:
				_refresh_guide_card()
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and _banner_panel != null:
			_banner_panel.visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _intro_overlay != null and _intro_overlay.visible:
		return
	if _start_screen != null and _start_screen.visible:
		return
	var kc: int = event.keycode
	var foc: Control = get_viewport().gui_get_focus_owner()
	var is_mand: bool = _panels != null and _panels.visible and _panels.is_mandatory_panel()
	if kc == KEY_ESCAPE and _panels != null and _panels.visible:
		if foc != null:
			foc.release_focus()
		if not is_mand:
			_panels.close_panel()
		get_viewport().set_input_as_handled()
		return
	if foc is LineEdit or foc is TextEdit:
		return
	if is_mand:
		return
	elif kc == KEY_N:
		if _panels.visible and _panels.get("_current_panel") == "newspaper":
			_panels.close_panel()
		elif not _panels.visible:
			_open_ui_panel("newspaper")
		get_viewport().set_input_as_handled()
	elif kc == KEY_R:
		if _panels.visible and _panels.get("_current_panel") == "report":
			_panels.close_panel()
		elif not _panels.visible:
			_open_ui_panel("report")
		get_viewport().set_input_as_handled()
	elif kc == KEY_T:
		if _panels.visible and _panels.get("_current_panel") == "talent":
			_panels.close_panel()
		elif not _panels.visible:
			_open_ui_panel("talent")
		get_viewport().set_input_as_handled()
	elif kc == KEY_B:
		if _panels.visible and _panels.get("_current_panel") == "stocks":
			_panels.close_panel()
		elif not _panels.visible:
			_open_ui_panel("stocks")
		get_viewport().set_input_as_handled()
	elif kc == KEY_D:
		if _panels.visible and _panels.get("_current_panel") == "rivalry":
			_panels.close_panel()
		elif not _panels.visible:
			if state != null and ProgressionSim.is_unlocked(state, "rivalry"):
				_open_ui_panel("rivalry")
			else:
				_show_toast("【商战外交】尚未解锁：1985年04月或声望达 24 / 首款自研上市后开启！")
		get_viewport().set_input_as_handled()
	elif kc == KEY_F5 and state != null and not _panels.visible:
		_on_save_slot(1)
		get_viewport().set_input_as_handled()
	elif kc == KEY_TAB and not _panels.visible:
		_switch_main_view("office" if active_view == "city" else "city")
		get_viewport().set_input_as_handled()
	elif kc == KEY_1:
		if _panels.visible:
			_panels.close_panel()
		_switch_main_view("city")
		get_viewport().set_input_as_handled()
	elif kc == KEY_2:
		if _panels.visible:
			_panels.close_panel()
		_switch_main_view("office")
		get_viewport().set_input_as_handled()
	elif kc == KEY_3:
		_open_ui_panel("market")
		get_viewport().set_input_as_handled()
	elif kc == KEY_4:
		if state != null and ProgressionSim.is_unlocked(state, "research"):
			_open_ui_panel("research")
		else:
			_show_toast("【研发中心】尚未解锁：招募首位研发人才或推进至 1984年04月 自动开启！")
		get_viewport().set_input_as_handled()
	elif kc == KEY_5:
		if state != null and ProgressionSim.is_unlocked(state, "factory"):
			_open_ui_panel("factory")
		else:
			_show_toast("【生产工厂】尚未解锁：1986年01月产业基地招商或立项首款硬件后开启！")
		get_viewport().set_input_as_handled()
	elif kc == KEY_SPACE and not _panels.visible:
		if event.shift_pressed:
			_on_advance_quarter()
		else:
			_on_advance_month()
		get_viewport().set_input_as_handled()


# ==============================================================================
# Steam 商业大亨级 5 档开局选人画面（顶部开放主视觉 + 底部深海蓝金玻璃托盘）
# ==============================================================================
func _build_start_screen() -> void:
	_start_screen = Control.new()
	_start_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_start_screen)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#0B1324")
	_start_screen.add_child(bg)

	var key_tex: Texture2D = ThemeFactory.get_title_key_art_tex()
	if key_tex != null:
		var tex: TextureRect = TextureRect.new()
		tex.texture = key_tex
		tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.modulate = Color(1, 1, 1, 0.98)
		_start_screen.add_child(tex)

	# 平滑全屏垂直渐变暗角（顶部完全通透零接缝，底部柔和承托深蓝玻璃选角托盘）
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.05, 0.09, 0.17, 0.0),
		Color(0.05, 0.09, 0.17, 0.04),
		Color(0.05, 0.09, 0.17, 0.24),
		Color(0.05, 0.09, 0.17, 0.56),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.52, 1.0])
	var gtex: GradientTexture2D = GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	var lower_shade: TextureRect = TextureRect.new()
	lower_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	lower_shade.texture = gtex
	lower_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lower_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_start_screen.add_child(lower_shade)

	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 40)
	root_margin.add_theme_constant_override("margin_right", 40)
	root_margin.add_theme_constant_override("margin_top", 22)
	root_margin.add_theme_constant_override("margin_bottom", 22)
	_start_screen.add_child(root_margin)

	var outer_vb: VBoxContainer = VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 14)
	root_margin.add_child(outer_vb)

	# 顶部悬浮品牌抬头（左右分离，中央留白完整呈现中关村主视觉画卷）
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 16)
	outer_vb.add_child(hdr)

	var brand_plaque: PanelContainer = PanelContainer.new()
	var bp_sb: StyleBoxFlat = ThemeFactory.make_box(Color(0.052, 0.088, 0.168, 0.88), ThemeFactory.COL_GOLD, 16, 1, 20, 12, 18)
	bp_sb.border_width_bottom = 3
	bp_sb.shadow_color = Color(0.04, 0.07, 0.14, 0.42)
	brand_plaque.add_theme_stylebox_override("panel", bp_sb)
	hdr.add_child(brand_plaque)

	var bp_hb: HBoxContainer = HBoxContainer.new()
	bp_hb.add_theme_constant_override("separation", 14)
	brand_plaque.add_child(bp_hb)

	var emb_tex: Texture2D = ThemeFactory.get_brand_emblem_tex()
	if emb_tex != null:
		var emb_tr: TextureRect = TextureRect.new()
		emb_tr.texture = emb_tex
		emb_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emb_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emb_tr.custom_minimum_size = Vector2(54, 54)
		emb_tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bp_hb.add_child(emb_tr)

	var tb: VBoxContainer = VBoxContainer.new()
	tb.add_theme_constant_override("separation", 4)
	bp_hb.add_child(tb)
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	tb.add_child(title_row)
	title_row.add_child(UiWidgets.make_label("创业之路", 36, Color("#F6E7C1"), true))
	# 复古朱砂印章质感方章
	var ed_seal: PanelContainer = PanelContainer.new()
	ed_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ed_seal.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_BRAND_CINNABAR, ThemeFactory.COL_BRAND_GOLD_HI, 3, 1, 9, 4, 2))
	ed_seal.add_child(UiWidgets.make_label("1984 典藏版", 11, Color("#FFF7ED"), true))
	title_row.add_child(ed_seal)
	tb.add_child(UiWidgets.make_label("1984 — 2026  ·  中关村科技商业模拟经营", 13, Color("#CDBF98")))

	var top_spc: Control = Control.new()
	top_spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(top_spc)

	var hdr_right: HBoxContainer = HBoxContainer.new()
	hdr_right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hdr_right.add_theme_constant_override("separation", 10)
	hdr.add_child(hdr_right)
	var b_intro: Button = Button.new()
	b_intro.text = "观赏开场画卷"
	b_intro.custom_minimum_size = Vector2(126, 38)
	ThemeFactory.style_hud_button(b_intro, ThemeFactory.COL_GOLD, 11)
	UiWidgets.attach_button_juice(b_intro)
	b_intro.pressed.connect(_show_intro_scroll)
	hdr_right.add_child(b_intro)

	var b_hof_s: Button = Button.new()
	b_hof_s.text = "创业名人堂"
	b_hof_s.custom_minimum_size = Vector2(104, 38)
	ThemeFactory.style_hud_button(b_hof_s, ThemeFactory.COL_GOLD_LIGHT, 11)
	UiWidgets.attach_button_juice(b_hof_s)
	b_hof_s.pressed.connect(func() -> void: _open_ui_panel("hall_of_fame", 0))
	hdr_right.add_child(b_hof_s)

	var b_cred_s: Button = Button.new()
	b_cred_s.text = "关于致谢"
	b_cred_s.custom_minimum_size = Vector2(88, 38)
	ThemeFactory.style_hud_button(b_cred_s, ThemeFactory.COL_PRIMARY, 11)
	UiWidgets.attach_button_juice(b_cred_s)
	b_cred_s.pressed.connect(func() -> void: _open_ui_panel("credits"))
	hdr_right.add_child(b_cred_s)

	var b_cfg_s: Button = Button.new()
	b_cfg_s.text = "系统设置"
	b_cfg_s.custom_minimum_size = Vector2(92, 38)
	ThemeFactory.style_hud_button(b_cfg_s, ThemeFactory.COL_PRIMARY, 11)
	UiWidgets.attach_button_juice(b_cfg_s)
	b_cfg_s.pressed.connect(func() -> void: _open_ui_panel("settings"))
	hdr_right.add_child(b_cfg_s)

	var b_quit_s: Button = Button.new()
	b_quit_s.text = "退出"
	b_quit_s.custom_minimum_size = Vector2(68, 38)
	ThemeFactory.style_hud_button(b_quit_s, ThemeFactory.COL_RED, 11)
	UiWidgets.attach_button_juice(b_quit_s)
	b_quit_s.pressed.connect(func() -> void: get_tree().quit())
	hdr_right.add_child(b_quit_s)

	# 中部留白呼吸带，充分展示背景建筑与天空画卷
	var sky_window: Control = Control.new()
	sky_window.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sky_window.custom_minimum_size = Vector2(0, 74)
	outer_vb.add_child(sky_window)

	# 底部停靠深海蓝金磨砂选角托盘
	var shell: PanelContainer = PanelContainer.new()
	shell.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.063, 0.106, 0.188, 0.92), ThemeFactory.COL_HUD_GOLD_BORDER, 20, 1, 24, 18, 22))
	outer_vb.add_child(shell)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	shell.add_child(vb)

	var tray_hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(tray_hdr)
	tray_hdr.add_child(UiWidgets.make_label("选择你的 1984 创业身世", 15, ThemeFactory.COL_GOLD_LIGHT, true))
	var th_spc: Control = Control.new()
	th_spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray_hdr.add_child(th_spc)
	tray_hdr.add_child(UiWidgets.make_label("不同身世决定初始资金、债务压力、行业声望与专属经营天赋", 12, ThemeFactory.COL_HUD_MUTED))

	# 5 张精致暖白人设卡片（72px 商业肖像 + 紧凑财务条 + 清晰选态）
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	for p in data.protagonists:
		var pid: String = String(p["id"])
		var acc: Color = Color(String(p.get("accent_color", "#2563EB")))
		var card_wrap: MarginContainer = MarginContainer.new()
		card_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_wrap.add_theme_constant_override("margin_top", 6)
		card_wrap.add_theme_constant_override("margin_bottom", 0)
		row.add_child(card_wrap)

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 326)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_select_protagonist(pid)
		)
		card_wrap.add_child(card)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)

		# 顶部 4px 人设主色标识条
		var top_bar: ColorRect = ColorRect.new()
		top_bar.color = acc
		top_bar.custom_minimum_size = Vector2(0, 4)
		cv.add_child(top_bar)

		# 难度徽章 + 初始声望
		var top_r: HBoxContainer = HBoxContainer.new()
		cv.add_child(top_r)
		top_r.add_child(UiWidgets.make_badge(String(p["tag"]), acc.lightened(0.84), acc.darkened(0.18)))
		var spc: Control = Control.new()
		spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(spc)
		top_r.add_child(UiWidgets.make_label("声望 %d" % int(p["reputation"]), 12, ThemeFactory.COL_MUTED, true))

		# 角色 72px 高清商业肖像 + 标题
		var av_r: HBoxContainer = HBoxContainer.new()
		av_r.add_theme_constant_override("separation", 10)
		cv.add_child(av_r)
		var av_box: PanelContainer = UiWidgets.make_portrait_box(ThemeFactory.get_protagonist_portrait(pid), 72, acc, 14)
		av_r.add_child(av_box)
		var tl: Label = UiWidgets.make_label(String(p["title"]), 14, ThemeFactory.COL_TEXT, true)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		av_r.add_child(tl)

		# 紧凑双列启动财务条（替代冗长双层 KPI 灰盒）
		var fin_strip: PanelContainer = PanelContainer.new()
		fin_strip.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_MODAL_CANVAS, ThemeFactory.COL_CARD_BORDER, 10, 1, 10, 7))
		cv.add_child(fin_strip)
		var fhb: HBoxContainer = HBoxContainer.new()
		fhb.add_theme_constant_override("separation", 8)
		fin_strip.add_child(fhb)

		var fv1: VBoxContainer = VBoxContainer.new()
		fv1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fv1.add_theme_constant_override("separation", 1)
		fhb.add_child(fv1)
		fv1.add_child(UiWidgets.make_label("启动资金", 10, ThemeFactory.COL_MUTED, true))
		fv1.add_child(UiWidgets.make_label(ThemeFactory.fmt_money(int(p["cash"])), 15, ThemeFactory.COL_GREEN_DARK, true))

		var debt_v: int = int(p["debt"])
		var fv2: VBoxContainer = VBoxContainer.new()
		fv2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fv2.add_theme_constant_override("separation", 1)
		fhb.add_child(fv2)
		fv2.add_child(UiWidgets.make_label("初始债务", 10, ThemeFactory.COL_MUTED, true))
		fv2.add_child(UiWidgets.make_label(ThemeFactory.fmt_money(debt_v) if debt_v > 0 else "无债务", 14, ThemeFactory.COL_RED_DARK if debt_v > 0 else ThemeFactory.COL_MUTED, true))

		# 天赋加成与专属特权标签
		var perks: Array = []
		if float(p.get("rd_bonus", 0.0)) > 0.0:
			perks.append("研发提速 +%d%%" % int(round(float(p["rd_bonus"]) * 100.0)))
		if float(p.get("sales_bonus", 0.0)) > 0.0:
			perks.append("渠道销量 +%d%%" % int(round(float(p["sales_bonus"]) * 100.0)))
		var p_perk: Dictionary = EstateSim.protagonist_perk_info(pid)
		if not String(p_perk.get("title", "")).is_empty():
			perks.append("★ " + String(p_perk["title"]))
		if not perks.is_empty():
			cv.add_child(UiWidgets.make_badge(" · ".join(perks), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))

		var bio: Label = UiWidgets.make_label(String(p["bio"]), 12, ThemeFactory.COL_TEXT_SUB)
		bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bio.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(bio)

		# 底部选中态徽章与跨局通关徽章（激励五主角全收集重玩）
		var sel_row: HBoxContainer = HBoxContainer.new()
		sel_row.add_theme_constant_override("separation", 6)
		cv.add_child(sel_row)
		var clear_badge: PanelContainer = UiWidgets.make_badge("★ 已通关", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK)
		clear_badge.visible = false
		sel_row.add_child(clear_badge)
		var sel_spc: Control = Control.new()
		sel_spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sel_row.add_child(sel_spc)
		var sel_badge: PanelContainer = UiWidgets.make_badge("✓ 已选身世", ThemeFactory.COL_GOLD, Color.WHITE)
		sel_badge.visible = false
		sel_row.add_child(sel_badge)
		_protag_cards[pid] = {"card": card, "wrap": card_wrap, "badge": sel_badge, "clear_badge": clear_badge, "accent": acc}

	# 底部公司命名与旗舰启航行动栏
	var bot: HBoxContainer = HBoxContainer.new()
	bot.add_theme_constant_override("separation", 12)
	vb.add_child(bot)

	bot.add_child(UiWidgets.make_label("创立公司名称", 14, Color("#F1F5F9"), true))
	_company_input = LineEdit.new()
	_company_input.text = "华德科技公司"
	_company_input.custom_minimum_size = Vector2(246, 44)
	_company_input.add_theme_stylebox_override("normal", ThemeFactory.make_box(Color("#FAF8F3"), ThemeFactory.COL_HUD_GOLD_BORDER, 10, 1, 14, 8))
	_company_input.add_theme_stylebox_override("focus", ThemeFactory.make_box(Color.WHITE, ThemeFactory.COL_GOLD, 10, 2, 14, 8))
	bot.add_child(_company_input)

	var b_rand: Button = Button.new()
	b_rand.text = "换个名号"
	b_rand.custom_minimum_size = Vector2(92, 44)
	b_rand.tooltip_text = "随机切换经典 1984 中关村创业公司名号"
	ThemeFactory.style_hud_button(b_rand, ThemeFactory.COL_GOLD_LIGHT, 10, 10, 7)
	UiWidgets.attach_button_juice(b_rand)
	b_rand.pressed.connect(func() -> void:
		_company_name_idx = (_company_name_idx + 1) % PRESET_COMPANY_NAMES.size()
		_company_input.text = String(PRESET_COMPANY_NAMES[_company_name_idx])
		if _audio != null:
			_audio.play_sfx("click")
	)
	bot.add_child(b_rand)

	var sp2: Control = Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot.add_child(sp2)

	_btn_load_start = UiWidgets.make_icon_button("继续上次存档", "save", 156)
	_btn_load_start.custom_minimum_size = Vector2(156, 46)
	ThemeFactory.style_hud_button(_btn_load_start, ThemeFactory.COL_GOLD, 11)
	_btn_load_start.pressed.connect(_on_load_game)
	bot.add_child(_btn_load_start)

	var b_start: Button = Button.new()
	b_start.text = "▶  踏入 1984 中关村"
	b_start.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_start.custom_minimum_size = Vector2(236, 48)
	b_start.add_theme_font_size_override("font_size", 16)
	b_start.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_accent_button(b_start, Color("#D97706"), Color("#F59E0B"), Color.WHITE, 12)
	UiWidgets.attach_button_juice(b_start)
	b_start.pressed.connect(_on_start_new_game)
	bot.add_child(b_start)

	_select_protagonist("speculator")


func _select_protagonist(pid: String) -> void:
	selected_protagonist = pid
	for k in _protag_cards.keys():
		var info: Dictionary = _protag_cards[k]
		var card: PanelContainer = info["card"]
		var wrap: MarginContainer = info["wrap"]
		var badge: PanelContainer = info["badge"]
		var is_sel: bool = String(k) == pid
		badge.visible = is_sel
		wrap.add_theme_constant_override("margin_top", 0 if is_sel else 7)
		wrap.add_theme_constant_override("margin_bottom", 7 if is_sel else 0)
		if is_sel:
			var sb_sel: StyleBoxFlat = ThemeFactory.make_box(Color("#FFFBF1"), ThemeFactory.COL_GOLD, 12, 2, 14, 12, 20)
			sb_sel.border_width_bottom = 4
			sb_sel.shadow_color = Color(0.89, 0.66, 0.24, 0.42)
			card.add_theme_stylebox_override("panel", sb_sel)
			card.modulate = Color.WHITE
		else:
			card.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#F4EEE2"), Color("#C9B999"), 12, 1, 14, 12, 2))
			card.modulate = Color(0.96, 0.95, 0.93, 0.96)


func _find_first_save_path() -> String:
	if bool(GameState.slot_meta(GameState.AUTOSAVE_PATH).get("exists", false)):
		return GameState.AUTOSAVE_PATH
	for slot in range(1, 4):
		var p: String = "user://zgc_v2_slot%d.json" % slot
		if bool(GameState.slot_meta(p).get("exists", false)):
			return p
	return ""


func _show_start_screen() -> void:
	_start_screen.visible = true
	_game_layer.visible = false
	if _btn_load_start != null:
		_btn_load_start.visible = not _find_first_save_path().is_empty()
	var cpro: Dictionary = ProfileStore.load_profile().get("completed_protags", {})
	for pk in _protag_cards.keys():
		var cb_n: PanelContainer = (_protag_cards[pk] as Dictionary).get("clear_badge", null)
		if cb_n != null:
			cb_n.visible = bool(cpro.get(String(pk), false))
	if _audio != null:
		_audio.set_era_year(1984)


func _build_intro_overlay() -> void:
	var intro_layer: CanvasLayer = CanvasLayer.new()
	intro_layer.layer = 20
	add_child(intro_layer)
	_intro_overlay = IntroScrollOverlay.new()
	_intro_overlay.theme = theme
	_intro_overlay.finished.connect(func() -> void:
		_mark_intro_seen()
		if state == null:
			_show_start_screen()
	)
	intro_layer.add_child(_intro_overlay)


func _show_intro_scroll() -> void:
	if _company_input != null and _company_input.has_focus():
		_company_input.release_focus()
	if _intro_overlay != null:
		var restore_yr: int = int(state.year) if state != null else 1984
		_intro_overlay.restore_era_year = restore_yr
		_intro_overlay.start_playback(_audio, restore_yr)


func _should_auto_play_intro() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	for arg in OS.get_cmdline_args():
		if String(arg) == "--script" or String(arg).ends_with(".gd"):
			return false
	return not FileAccess.file_exists(INTRO_FLAG_PATH)


func _mark_intro_seen() -> void:
	var f: FileAccess = FileAccess.open(INTRO_FLAG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string("1")
		f.close()


# ==============================================================================
# 主游戏全屏双视图舞台 + 悬浮玻璃大亨 HUD + 底部 Dock + 右侧引导目标卡
# ==============================================================================
func _build_game_layer() -> void:
	_game_layer = Control.new()
	_game_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_layer.visible = false
	add_child(_game_layer)

	# 底层全屏双主视图舞台
	_city_view = CityMapView.new()
	_city_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_city_view.landmark_clicked.connect(func(lm_id: int) -> void:
		_city_view.set_selected_landmark(lm_id)
		_open_ui_panel("landmark", lm_id)
	)
	_game_layer.add_child(_city_view)

	_office_view = OfficeInteriorView.new()
	_office_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_office_view.zone_clicked.connect(_on_office_zone_clicked)
	_office_view.staff_clicked.connect(func(tid: int) -> void: _open_ui_panel("staff_chat", tid))
	_office_view.staff_reassigned.connect(_on_office_staff_reassigned)
	_game_layer.add_child(_office_view)

	# 顶部悬浮行政级深海蓝金磨砂 HUD 栏
	var top_margin: MarginContainer = MarginContainer.new()
	top_margin.anchor_left = 0.0
	top_margin.anchor_right = 1.0
	top_margin.anchor_top = 0.0
	top_margin.offset_bottom = 68
	top_margin.add_theme_constant_override("margin_left", 8)
	top_margin.add_theme_constant_override("margin_right", 8)
	top_margin.add_theme_constant_override("margin_top", 10)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(top_margin)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 5)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_row)

	# 左上：公司品牌 + 鎏金实时全村财富排名胶囊
	var brand_pill: PanelContainer = PanelContainer.new()
	brand_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_GOLD_BORDER, 14, 1, 10, 6, 10))
	top_row.add_child(brand_pill)
	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 1)
	brand_pill.add_child(bv)
	var b_top: HBoxContainer = HBoxContainer.new()
	b_top.add_theme_constant_override("separation", 7)
	bv.add_child(b_top)
	_lbl_company = UiWidgets.make_label("华德科技公司", 14, ThemeFactory.COL_HUD_TEXT, true)
	b_top.add_child(_lbl_company)
	var rk_wrap: PanelContainer = PanelContainer.new()
	rk_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.85, 0.61, 0.17, 0.24), ThemeFactory.COL_GOLD, 9, 1, 7, 1))
	b_top.add_child(rk_wrap)
	_lbl_rank_badge = UiWidgets.make_label("#15/31", 11, ThemeFactory.COL_GOLD_LIGHT, true)
	rk_wrap.add_child(_lbl_rank_badge)
	_lbl_era = UiWidgets.make_label("1984-1989 · 中关村起步", 11, Color("#D5E1F0"))
	bv.add_child(_lbl_era)

	# 居中：三段式精密时代财务仪表盘（日历+年进度 | 现金+变动胶囊 | 声望+总部等级）
	var stat_pill: PanelContainer = PanelContainer.new()
	stat_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sp_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, Color("#3B557C"), 14, 1, 10, 6, 10)
	sp_sb.border_width_bottom = 2
	stat_pill.add_theme_stylebox_override("panel", sp_sb)
	top_row.add_child(stat_pill)
	var shb: HBoxContainer = HBoxContainer.new()
	shb.add_theme_constant_override("separation", 8)
	shb.alignment = BoxContainer.ALIGNMENT_CENTER
	stat_pill.add_child(shb)

	# 段1：时代日历与年度进度微条
	var seg_date: HBoxContainer = HBoxContainer.new()
	seg_date.add_theme_constant_override("separation", 5)
	shb.add_child(seg_date)
	var ic_date: TextureRect = TextureRect.new()
	ic_date.texture = ThemeFactory.get_icon("advance")
	ic_date.custom_minimum_size = Vector2(14, 14)
	ic_date.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic_date.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic_date.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic_date.modulate = ThemeFactory.COL_GOLD_LIGHT
	seg_date.add_child(ic_date)
	var dv_col: VBoxContainer = VBoxContainer.new()
	dv_col.add_theme_constant_override("separation", 2)
	dv_col.alignment = BoxContainer.ALIGNMENT_CENTER
	seg_date.add_child(dv_col)
	_lbl_date = UiWidgets.make_label("1984年01月", 15, ThemeFactory.COL_GOLD_LIGHT, true)
	dv_col.add_child(_lbl_date)
	_year_prog_bar = ProgressBar.new()
	_year_prog_bar.max_value = 12.0
	_year_prog_bar.value = 1.0
	_year_prog_bar.show_percentage = false
	_year_prog_bar.custom_minimum_size = Vector2(76, 3)
	_year_prog_bar.add_theme_stylebox_override("background", ThemeFactory.make_box(Color(1, 1, 1, 0.14), Color(0, 0, 0, 0), 2, 0, 0, 0))
	_year_prog_bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 2, 0, 0, 0))
	dv_col.add_child(_year_prog_bar)

	var div1: ColorRect = ColorRect.new()
	div1.color = Color(0.85, 0.61, 0.17, 0.34)
	div1.custom_minimum_size = Vector2(1, 26)
	div1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shb.add_child(div1)

	# 段2：流动资金 + 月度盈亏徽标胶囊 + 负债提示
	var cash_hb: HBoxContainer = HBoxContainer.new()
	cash_hb.add_theme_constant_override("separation", 4)
	shb.add_child(cash_hb)
	var ic_cash: TextureRect = TextureRect.new()
	ic_cash.texture = ThemeFactory.get_icon("finance")
	ic_cash.custom_minimum_size = Vector2(15, 15)
	ic_cash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic_cash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic_cash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic_cash.modulate = Color("#34D399")
	cash_hb.add_child(ic_cash)
	cash_hb.add_child(UiWidgets.make_label("现金", 11, Color("#C6D5E8")))
	_lbl_cash = UiWidgets.make_label("¥100,000", 18, Color("#34D399"), true)
	cash_hb.add_child(_lbl_cash)
	_net_delta_pill = PanelContainer.new()
	_net_delta_pill.visible = false
	_net_delta_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_net_delta_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.06, 0.72, 0.50, 0.22), Color(0.20, 0.83, 0.60, 0.55), 9, 1, 7, 2))
	_lbl_net_delta = UiWidgets.make_label("", 11, Color("#6EE7B7"), true)
	_net_delta_pill.add_child(_lbl_net_delta)
	cash_hb.add_child(_net_delta_pill)

	_debt_wrap = HBoxContainer.new()
	_debt_wrap.add_theme_constant_override("separation", 4)
	shb.add_child(_debt_wrap)
	_debt_wrap.add_child(UiWidgets.make_label("负债", 11, Color("#FCA5A5")))
	_lbl_debt = UiWidgets.make_label("¥0", 14, Color("#F87171"), true)
	_debt_wrap.add_child(_lbl_debt)

	var div2: ColorRect = ColorRect.new()
	div2.color = Color(0.85, 0.61, 0.17, 0.34)
	div2.custom_minimum_size = Vector2(1, 26)
	div2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shb.add_child(div2)

	# 段3：行业声望与总部阶位
	var rep_hb: HBoxContainer = HBoxContainer.new()
	rep_hb.add_theme_constant_override("separation", 4)
	shb.add_child(rep_hb)
	var ic_rep: TextureRect = TextureRect.new()
	ic_rep.texture = ThemeFactory.get_icon("report")
	ic_rep.custom_minimum_size = Vector2(14, 14)
	ic_rep.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic_rep.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic_rep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic_rep.modulate = ThemeFactory.COL_GOLD_LIGHT
	rep_hb.add_child(ic_rep)
	_lbl_rep = UiWidgets.make_label("声望 14 · Lv.1总部", 12, Color("#E6EEF8"), true)
	rep_hb.add_child(_lbl_rep)

	# 右上：五大实业核心场所主导航（地图 · 公司 · 卖场 · 研发中心 · 工厂，快捷键 1–5）
	var sw_pill: PanelContainer = PanelContainer.new()
	sw_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_BORDER, 21, 1, 4, 4, 10))
	top_row.add_child(sw_pill)
	var swh: HBoxContainer = HBoxContainer.new()
	swh.add_theme_constant_override("separation", 2)
	sw_pill.add_child(swh)

	_btn_city = UiWidgets.make_icon_button("地图", "estate")
	_btn_city.add_theme_font_size_override("font_size", 13)
	_btn_city.add_theme_constant_override("h_separation", 5)
	_btn_city.tooltip_text = "中关村实景大地图：选址租买卖场、研发中心与工厂 (1 / Tab)"
	_btn_city.pressed.connect(func() -> void:
		if _panels.visible:
			_panels.close_panel()
		_switch_main_view("city")
	)
	swh.add_child(_btn_city)

	_btn_office = UiWidgets.make_icon_button("公司", "dashboard")
	_btn_office.add_theme_font_size_override("font_size", 13)
	_btn_office.add_theme_constant_override("h_separation", 5)
	_btn_office.tooltip_text = "公司总部实景：点击员工头像一对一交谈派任务 (2 / Tab)"
	_btn_office.pressed.connect(func() -> void:
		if _panels.visible:
			_panels.close_panel()
		_switch_main_view("office")
	)
	swh.add_child(_btn_office)

	_btn_market = UiWidgets.make_icon_button("卖场代理", "market")
	_btn_market.add_theme_font_size_override("font_size", 13)
	_btn_market.add_theme_constant_override("h_separation", 5)
	_btn_market.tooltip_text = "中关村卖场与代理签约大厅：签约时代代理产品、在售货架、广宣与招标大单 (快捷键 3)"
	_dot_market = UiWidgets.attach_hud_badge_dot(_btn_market, ThemeFactory.COL_RED)
	_btn_market.pressed.connect(func() -> void: _open_ui_panel("market"))
	swh.add_child(_btn_market)

	_btn_research = UiWidgets.make_icon_button("研发中心", "research")
	_btn_research.add_theme_font_size_override("font_size", 13)
	_btn_research.add_theme_constant_override("h_separation", 5)
	_btn_research.tooltip_text = "自研产品研发中心：并行研发槽位与三维权重工坊 (4)"
	_btn_research.pressed.connect(func() -> void: _open_ui_panel("research"))
	swh.add_child(_btn_research)

	_btn_factory = UiWidgets.make_icon_button("工厂", "factory")
	_btn_factory.add_theme_font_size_override("font_size", 13)
	_btn_factory.add_theme_constant_override("h_separation", 5)
	_btn_factory.tooltip_text = "生产工厂：自有硬件低成本量产与承接中关村 OEM 硬件代工赚钱 (5)"
	_btn_factory.pressed.connect(func() -> void: _open_ui_panel("factory"))
	swh.add_child(_btn_factory)

	var save_pill: PanelContainer = PanelContainer.new()
	save_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_BORDER, 14, 1, 4, 4, 10))
	top_row.add_child(save_pill)
	var sv_h: HBoxContainer = HBoxContainer.new()
	sv_h.add_theme_constant_override("separation", 3)
	save_pill.add_child(sv_h)
	var b_save: Button = UiWidgets.make_icon_button("存档", "save")
	b_save.add_theme_font_size_override("font_size", 12)
	b_save.add_theme_constant_override("h_separation", 4)
	ThemeFactory.style_hud_button(b_save, ThemeFactory.COL_GOLD, 9, 7, 6)
	b_save.pressed.connect(func() -> void: _open_ui_panel("saves"))
	sv_h.add_child(b_save)
	var b_set: Button = Button.new()
	b_set.text = "设置"
	b_set.tooltip_text = "系统设置：全屏显示、独立音量滑块、自动存档与退出游戏"
	b_set.add_theme_font_size_override("font_size", 12)
	ThemeFactory.style_hud_button(b_set, ThemeFactory.COL_GOLD_LIGHT, 9, 7, 6)
	UiWidgets.attach_button_juice(b_set)
	b_set.pressed.connect(func() -> void: _open_ui_panel("settings"))
	sv_h.add_child(b_set)
	_btn_bgm = Button.new()
	_btn_bgm.text = "音乐开"
	_btn_bgm.add_theme_font_size_override("font_size", 12)
	ThemeFactory.style_hud_button(_btn_bgm, ThemeFactory.COL_PRIMARY, 9, 6, 6)
	UiWidgets.attach_button_juice(_btn_bgm)
	_btn_bgm.pressed.connect(func() -> void:
		var is_bm: bool = _audio.toggle_bgm()
		_btn_bgm.text = "音乐关" if is_bm else "音乐开"
	)
	sv_h.add_child(_btn_bgm)
	_btn_mute = Button.new()
	_btn_mute.text = "音效开"
	_btn_mute.add_theme_font_size_override("font_size", 12)
	ThemeFactory.style_hud_button(_btn_mute, ThemeFactory.COL_TEAL, 9, 6, 6)
	UiWidgets.attach_button_juice(_btn_mute)
	_btn_mute.pressed.connect(func() -> void:
		var is_sm: bool = _audio.toggle_sfx()
		_btn_mute.text = "音效关" if is_sm else "音效开"
	)
	sv_h.add_child(_btn_mute)

	# 顶部靠边停靠“创业引导胶囊”（地图停靠左上避开中央总部楼，公司视图停靠右上避开左上总部徽章与中央房间铭牌）
	_guide_wrap = VBoxContainer.new()
	_guide_wrap.anchor_left = 0.0
	_guide_wrap.anchor_right = 0.0
	_guide_wrap.anchor_top = 0.0
	_guide_wrap.anchor_bottom = 0.0
	_guide_wrap.offset_left = 14
	_guide_wrap.offset_right = 538
	_guide_wrap.offset_top = 74
	_guide_wrap.offset_bottom = 168
	_guide_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(_guide_wrap)

	_guide_card = PanelContainer.new()
	_guide_card.custom_minimum_size = Vector2(520, 0)
	_guide_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_guide_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.067, 0.114, 0.200, 0.96), ThemeFactory.COL_HUD_GOLD_BORDER, 14, 1, 12, 5, 8))
	_guide_wrap.add_child(_guide_card)

	_guide_box = VBoxContainer.new()
	_guide_card.add_child(_guide_box)

	# 底部居中行政级深海蓝金指挥坞（独立居中，不再随按钮显隐牵动右侧「下一月」推进舱）
	var dock_center: CenterContainer = CenterContainer.new()
	dock_center.anchor_left = 0.0
	dock_center.anchor_right = 1.0
	dock_center.anchor_top = 1.0
	dock_center.anchor_bottom = 1.0
	dock_center.offset_left = 180
	dock_center.offset_right = -230
	dock_center.offset_top = -76
	dock_center.offset_bottom = -8
	dock_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(dock_center)

	var dock: PanelContainer = PanelContainer.new()
	dock.size_flags_vertical = Control.SIZE_SHRINK_END
	var dock_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, Color("#3D5880"), 15, 1, 10, 6, 16)
	dock_sb.border_width_top = 1
	dock_sb.border_width_bottom = 2
	dock.add_theme_stylebox_override("panel", dock_sb)
	dock_center.add_child(dock)

	var dhb: HBoxContainer = HBoxContainer.new()
	dhb.add_theme_constant_override("separation", 6)
	dock.add_child(dhb)

	var b_est: Button = UiWidgets.make_icon_button("地标房产", "estate", 94)
	b_est.tooltip_text = "36×36 中关村 14 座地标大厦 + 8 块可拍购储备空地（囤地升值与自建大楼）"
	ThemeFactory.style_hud_button(b_est, ThemeFactory.COL_TEAL, 10)
	b_est.pressed.connect(func() -> void: _open_ui_panel("estate"))
	dhb.add_child(b_est)

	_btn_talent = UiWidgets.make_icon_button("传奇人才", "talent", 96)
	_btn_talent.tooltip_text = "团队管理、海淀招聘会与传奇名将招募/互动"
	ThemeFactory.style_hud_button(_btn_talent, ThemeFactory.COL_PURPLE, 10)
	_dot_talent = UiWidgets.attach_hud_badge_dot(_btn_talent, ThemeFactory.COL_AMBER)
	_btn_talent.pressed.connect(func() -> void: _open_ui_panel("talent"))
	dhb.add_child(_btn_talent)

	_btn_stocks = UiWidgets.make_icon_button("科创股市", "finance", 94)
	_btn_stocks.tooltip_text = "20 只行业联动科技股、银行信贷与敲钟 IPO"
	ThemeFactory.style_hud_button(_btn_stocks, ThemeFactory.COL_RED, 10)
	_btn_stocks.pressed.connect(func() -> void: _open_ui_panel("stocks"))
	dhb.add_child(_btn_stocks)

	_btn_rivalry = UiWidgets.make_icon_button("商战法务", "projects", 94)
	_btn_rivalry.tooltip_text = "商业情报、海淀法院诉讼与 30 家友商掌门谈判"
	ThemeFactory.style_hud_button(_btn_rivalry, ThemeFactory.COL_AMBER, 10)
	_dot_rivalry = UiWidgets.attach_hud_badge_dot(_btn_rivalry, ThemeFactory.COL_RED)
	_btn_rivalry.pressed.connect(func() -> void: _open_ui_panel("rivalry"))
	dhb.add_child(_btn_rivalry)

	_btn_newspaper = UiWidgets.make_icon_button("中关村商报", "news", 102)
	_btn_newspaper.tooltip_text = "每月《中关村商报》头条、热销榜与股市龙虎榜 (快捷键 N)"
	ThemeFactory.style_hud_button(_btn_newspaper, Color("#F87171"), 10)
	_dot_newspaper = UiWidgets.attach_hud_badge_dot(_btn_newspaper, Color("#EF4444"))
	_btn_newspaper.pressed.connect(func() -> void: _open_ui_panel("newspaper"))
	dhb.add_child(_btn_newspaper)

	var b_rep: Button = UiWidgets.make_icon_button("总裁看板", "report", 94)
	b_rep.tooltip_text = "现金流趋势图、中关村全村财富榜、峰会荣誉柜与成就"
	ThemeFactory.style_hud_button(b_rep, ThemeFactory.COL_PRIMARY, 10)
	b_rep.pressed.connect(func() -> void: _open_ui_panel("report"))
	dhb.add_child(b_rep)

	# 固定锚定右下角鎏金回合推进控制舱（形成稳定肌肉记忆，不随底栏按钮增减漂移）
	var turn_pod: PanelContainer = PanelContainer.new()
	turn_pod.anchor_left = 1.0
	turn_pod.anchor_right = 1.0
	turn_pod.anchor_top = 1.0
	turn_pod.anchor_bottom = 1.0
	turn_pod.offset_left = -212
	turn_pod.offset_right = -14
	turn_pod.offset_top = -68
	turn_pod.offset_bottom = -8
	var tp_sb: StyleBoxFlat = ThemeFactory.make_box(Color(0.08, 0.13, 0.22, 0.96), ThemeFactory.COL_GOLD, 15, 1, 7, 6, 18)
	tp_sb.border_width_top = 2
	tp_sb.border_width_bottom = 3
	tp_sb.shadow_color = Color(0.85, 0.61, 0.17, 0.26)
	turn_pod.add_theme_stylebox_override("panel", tp_sb)
	_game_layer.add_child(turn_pod)
	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 6)
	turn_pod.add_child(thb)

	var b_adv: Button = Button.new()
	b_adv.text = "▶ 下一月"
	b_adv.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_adv.custom_minimum_size = Vector2(124, 46)
	b_adv.add_theme_font_size_override("font_size", 16)
	b_adv.add_theme_font_override("font", ThemeFactory.get_bold_font())
	b_adv.focus_mode = Control.FOCUS_NONE
	b_adv.tooltip_text = "推进下 1 个经营月度 (快捷键 Space)"
	ThemeFactory.style_role_button(b_adv, "gold", 10)
	UiWidgets.attach_button_juice(b_adv)
	b_adv.pressed.connect(_on_advance_month)
	thb.add_child(b_adv)

	var b_qtr: Button = Button.new()
	b_qtr.text = "+3月"
	b_qtr.focus_mode = Control.FOCUS_NONE
	b_qtr.custom_minimum_size = Vector2(58, 46)
	b_qtr.add_theme_font_size_override("font_size", 13)
	b_qtr.add_theme_font_override("font", ThemeFactory.get_bold_font())
	b_qtr.tooltip_text = "智能连推 1 季度（遇时代抉择/NPC 汇报/新品上市自动暂停，Shift+Space）"
	ThemeFactory.style_hud_button(b_qtr, ThemeFactory.COL_GOLD_LIGHT, 11, 8, 7)
	b_qtr.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_LIGHT)
	UiWidgets.attach_button_juice(b_qtr)
	b_qtr.pressed.connect(_on_advance_quarter)
	thb.add_child(b_qtr)

	# 弹窗与抽屉管理层放在独立高优先级 CanvasLayer（彻底盖住 HUD、引导条与 Toast）
	var modal_layer: CanvasLayer = CanvasLayer.new()
	modal_layer.layer = 10
	add_child(modal_layer)
	_panels = GamePanels.new()
	_panels.theme = theme
	_panels.audio = _audio
	_panels.state_changed.connect(func(msg: String) -> void:
		_sync_all_views()
		if not msg.is_empty():
			_show_toast(msg)
	)
	_panels.sfx_requested.connect(func(sk: String) -> void: _audio.play_sfx(sk))
	_panels.save_slot_requested.connect(_on_save_slot)
	_panels.load_slot_requested.connect(_on_load_slot)
	_panels.settings_changed.connect(_sync_audio_hud_buttons)
	_panels.replay_intro_requested.connect(_show_intro_scroll)
	_panels.quit_app_requested.connect(func() -> void: get_tree().quit())
	_panels.restart_requested.connect(func() -> void:
		_panels.close_panel(true)
		_show_start_screen()
	)
	_panels.map_landmark_requested.connect(func(lm_id: int, hint_msg: String) -> void:
		_switch_main_view("city")
		if lm_id >= 0:
			_city_view.set_selected_landmark(lm_id)
			_open_ui_panel("landmark", lm_id)
		else:
			_panels.close_panel()
		if not hint_msg.is_empty():
			_show_toast(hint_msg)
	)
	_panels.office_view_requested.connect(func() -> void:
		_panels.close_panel()
		_switch_main_view("office")
	)
	_panels.panel_closed.connect(func() -> void:
		_city_view.set_selected_landmark(-1)
		_reposition_toast()
		_refresh_hub_pills()
		_refresh_guide_card()
	)
	modal_layer.add_child(_panels)
	_panels.visibility_changed.connect(func() -> void:
		var is_lm_drawer: bool = _panels.visible and String(_panels.get("_current_panel")) == "landmark"
		if _office_view != null:
			_office_view.set_overlay_dimmed(_panels.visible and not is_lm_drawer)
		if _city_view != null:
			_city_view.set_controls_visible(not is_lm_drawer)
	)


func _open_ui_panel(pid: String, arg: int = -1) -> void:
	if _audio != null:
		_audio.play_sfx("click")
	if _toast_panel != null:
		_toast_panel.visible = false
	if _banner_panel != null:
		_banner_panel.visible = false
		_banner_timer = 0.0
	if _guide_card != null:
		_guide_card.visible = false
	if pid == "ending" and state != null and (state.bankrupt or state.completed_43_years) and not _hof_recorded_for_run:
		_hof_recorded_for_run = true
		var eval_res: Dictionary = ProgressionSim.evaluate_final_score(state, data)
		ProfileStore.record_hall_of_fame_run(state, eval_res)
	_panels.open_panel(pid, arg)
	_refresh_hub_pills()
	if pid == "newspaper" and _dot_newspaper != null:
		_dot_newspaper.visible = false


func _refresh_hub_pills() -> void:
	var cur_p: String = String(_panels.get("_current_panel")) if (_panels != null and _panels.visible) else ""
	ThemeFactory.style_hud_pill_tab(_btn_city, cur_p.is_empty() and active_view == "city")
	ThemeFactory.style_hud_pill_tab(_btn_office, cur_p.is_empty() and active_view == "office")
	ThemeFactory.style_hud_pill_tab(_btn_market, cur_p == "market")
	ThemeFactory.style_hud_pill_tab(_btn_research, cur_p == "research")
	ThemeFactory.style_hud_pill_tab(_btn_factory, cur_p == "factory")


func _sync_audio_hud_buttons() -> void:
	if _audio == null:
		return
	if _btn_bgm != null:
		_btn_bgm.text = "音乐关" if _audio.bgm_muted else "音乐开"
	if _btn_mute != null:
		_btn_mute.text = "音效关" if _audio.sfx_muted else "音效开"


func _maybe_autosave() -> void:
	if state == null or state.bankrupt or _audio == null or not _audio.auto_save_enabled:
		return
	if state.month == 1 and state.turn_index > 0:
		state.save_to_file(GameState.AUTOSAVE_PATH)


func _on_save_slot(slot: int) -> void:
	var path: String = "user://zgc_v2_slot%d.json" % slot
	if state != null and state.save_to_file(path):
		_audio.play_sfx("cash")
		_panels.refresh()
		_show_toast("已保存至本地存档槽 %d（%s）。" % [slot, state.date_string()])


func _on_load_slot(slot: int) -> void:
	var path: String = GameState.AUTOSAVE_PATH if slot == 0 else ("user://zgc_v2_slot%d.json" % slot)
	var loaded: GameState = GameState.load_from_file(path)
	if loaded == null:
		_audio.play_sfx("alert")
		_show_toast("该存档文件无效或版本不兼容，无法载入。")
		return
	state = loaded
	_hof_recorded_for_run = false
	_panels.close_panel(true)
	_enter_game()
	_audio.play_sfx("fanfare")
	var label_s: String = "自动存档" if slot == 0 else ("存档槽 %d" % slot)
	_show_toast("已载入%s：%s · %s" % [label_s, state.company_name, state.date_string()])


func _build_toast() -> void:
	# 独立最高层 CanvasLayer（layer=16 > modal_layer=10），确保弹窗内外的所有操作反馈与报错 100% 可见！
	var t_layer: CanvasLayer = CanvasLayer.new()
	t_layer.layer = 16
	add_child(t_layer)

	var t_wrap: CenterContainer = CenterContainer.new()
	t_wrap.anchor_left = 0.0
	t_wrap.anchor_right = 1.0
	t_wrap.anchor_top = 0.0
	t_wrap.offset_top = 12
	t_wrap.offset_bottom = 52
	t_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_layer.add_child(t_wrap)

	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.custom_minimum_size = Vector2(360, 0)
	_toast_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.067, 0.114, 0.200, 0.96), ThemeFactory.COL_GOLD_LIGHT, 20, 1, 20, 8, 14))
	_toast_lbl = UiWidgets.make_label("", 13, Color.WHITE, true)
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(_toast_lbl)
	t_wrap.add_child(_toast_panel)


func _reposition_toast() -> void:
	if _toast_panel == null:
		return
	var wrap: Control = _toast_panel.get_parent() as Control
	if wrap == null:
		return
	var in_modal: bool = _panels != null and _panels.visible
	# 弹窗内停靠顶部 12px；弹窗外严禁压盖主 HUD（74px 起），若喜讯横幅可见则顺移至 184px 杜绝叠字
	var top_y: float = 12.0 if in_modal else (184.0 if (_banner_panel != null and _banner_panel.visible) else 74.0)
	wrap.offset_top = top_y
	wrap.offset_bottom = top_y + 40.0


func _show_toast(msg: String) -> void:
	if msg.strip_edges().is_empty():
		return
	var in_modal: bool = _panels != null and _panels.visible
	_reposition_toast()
	if not in_modal and _guide_card != null:
		_guide_card.visible = false
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_timer = 3.0
	UiWidgets.animate_fade_in(_toast_panel)


func _build_milestone_banner() -> void:
	var b_layer: CanvasLayer = CanvasLayer.new()
	b_layer.layer = 8
	add_child(b_layer)

	var wrap: CenterContainer = CenterContainer.new()
	wrap.anchor_left = 0.0
	wrap.anchor_right = 1.0
	wrap.anchor_top = 0.0
	wrap.offset_top = 114
	wrap.offset_bottom = 178
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_layer.add_child(wrap)

	_banner_panel = PanelContainer.new()
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.08, 0.13, 0.24, 0.94), ThemeFactory.COL_AMBER, 16, 2, 22, 10, 14))
	wrap.add_child(_banner_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(vb)

	_banner_title = UiWidgets.make_label("", 15, Color("#FDE68A"), true)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_banner_title)
	_banner_sub = UiWidgets.make_label("", 12, Color("#E2E8F0"))
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_banner_sub)


func _show_milestone_banner(title_txt: String, sub_txt: String) -> void:
	if _banner_panel == null or (_panels != null and _panels.visible):
		return
	_banner_title.text = "★ " + title_txt
	_banner_sub.text = sub_txt
	_banner_panel.visible = true
	_banner_timer = GameFeelConfig.MILESTONE_BANNER_DURATION
	UiWidgets.animate_fade_in(_banner_panel)


func _animate_cash_display(target_cash: int, instant: bool = false) -> void:
	if _lbl_cash == null:
		return
	if instant or not _cash_initialized or DisplayServer.get_name() == "headless":
		if _cash_tween != null and _cash_tween.is_valid():
			_cash_tween.kill()
		_displayed_cash = target_cash
		_cash_initialized = true
		_lbl_cash.text = ThemeFactory.fmt_money(_displayed_cash)
		return
	if _displayed_cash == target_cash:
		return
	if _cash_tween != null and _cash_tween.is_valid():
		_cash_tween.kill()
	var start_v: int = _displayed_cash
	_cash_tween = create_tween()
	_cash_tween.tween_method(func(v: int) -> void:
		_displayed_cash = v
		if _lbl_cash != null:
			_lbl_cash.text = ThemeFactory.fmt_money(v)
	, start_v, target_cash, GameFeelConfig.CASH_ROLL_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_start_new_game() -> void:
	var cname: String = _company_input.text.strip_edges() if _company_input != null else "华德科技公司"
	state = TurnEngine.create_new_game(data, selected_protagonist, cname, Time.get_ticks_msec())
	# 新开局必须重置引导的一次性状态，否则第二局完成 4 步后完成反馈卡再也不会出现
	_onboarding_done_shown = false
	_onboarding_done_hidden = false
	if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
		_onboarding_done_card.queue_free()
	_onboarding_done_card = null
	_guide_first_pulse_done = false
	_hof_recorded_for_run = false
	_enter_game()
	if _toast_panel != null:
		_toast_panel.visible = false
		_toast_timer = 0.0
	_refresh_guide_card()


func _on_load_game() -> void:
	var target_path: String = _find_first_save_path()
	if target_path.is_empty():
		target_path = SAVE_PATH
	var loaded: GameState = GameState.load_from_file(target_path)
	if loaded == null:
		_show_toast("未找到有效存档。")
		return
	state = loaded
	_hof_recorded_for_run = false
	if _panels != null:
		_panels.close_panel(true)
	_enter_game()
	_show_toast("已载入存档：%s · %s" % [state.company_name, state.date_string()])


func _enter_game() -> void:
	_start_screen.visible = false
	_game_layer.visible = true
	if _cash_tween != null and _cash_tween.is_valid():
		_cash_tween.kill()
	_cash_initialized = false
	_city_view.bind(data, state)
	_office_view.bind(data, state)
	_panels.bind(data, state)
	_switch_main_view("city")
	_sync_all_views()


func _switch_main_view(v: String) -> void:
	active_view = v
	_city_view.clear_floaters()
	_office_view.clear_floaters()
	_city_view.visible = (v == "city")
	_office_view.visible = (v == "office")
	if _guide_wrap != null:
		if v == "city":
			_guide_wrap.anchor_left = 0.0
			_guide_wrap.anchor_right = 0.0
			_guide_wrap.offset_left = 14
			_guide_wrap.offset_right = 538
		else:
			_guide_wrap.anchor_left = 1.0
			_guide_wrap.anchor_right = 1.0
			_guide_wrap.offset_left = -538
			_guide_wrap.offset_right = -14
	_reposition_toast()
	_refresh_hub_pills()
	var target_ctrl: Control = _city_view if v == "city" else _office_view
	target_ctrl.modulate.a = 0.0
	var tw: Tween = target_ctrl.create_tween()
	tw.tween_property(target_ctrl, "modulate:a", 1.0, 0.16)
	_sync_all_views()


func _on_office_staff_reassigned(tid: int, new_room: String) -> void:
	if state == null:
		return
	var res: Dictionary = TalentSim.reassign_room(state, tid, new_room)
	if bool(res.get("ok", false)):
		_show_toast(String(res.get("msg", "调岗完成")))
		_sync_all_views()


func _on_office_zone_clicked(zone_id: String) -> void:
	match zone_id:
		"lab":
			if state != null and ProgressionSim.is_unlocked(state, "research"):
				_open_ui_panel("research")
			else:
				_show_toast("【研发中心】尚未开放：请先在【人才招聘】招募研发员或推进至 1984年04月！")
		"sales":
			_open_ui_panel("market")
		"mgmt":
			_open_ui_panel("talent")
		"boss":
			_open_ui_panel("report")
		"estate":
			_open_ui_panel("estate")
		"factory_or_map":
			if state != null and ProgressionSim.is_unlocked(state, "factory"):
				_open_ui_panel("factory")
			else:
				_switch_main_view("city")
		"city_table":
			_switch_main_view("city")


func _check_new_achievements() -> bool:
	if state == null or data == null:
		return false
	var newly: Array[String] = ProfileStore.evaluate_run_achievements(state, data)
	if newly.is_empty():
		return false
	var titles: PackedStringArray = PackedStringArray()
	for aid in newly:
		var title_s: String = aid
		for item in ProfileStore.ACHIEVEMENTS:
			if String(item.get("id", "")) == aid:
				title_s = String(item.get("title", aid))
				break
		titles.append(title_s)
	_show_milestone_banner("🏆 成就解锁", "已解锁商业成就：%s" % "、".join(titles))
	if _audio != null:
		_audio.play_sfx("unlock")
	return true


func _on_advance_month() -> void:
	if state == null:
		return
	if state.bankrupt or state.completed_43_years:
		_open_ui_panel("ending")
		return
	if not state.pending_era_event.is_empty():
		_open_ui_panel("era_event")
		return
	if not state.pending_npc_event.is_empty():
		_open_ui_panel("npc_event")
		return
	var events: Array = TurnEngine.advance_month(state, data)
	_maybe_autosave()
	_sync_all_views()
	_city_view.spawn_turn_floaters(events)
	_office_view.spawn_turn_floaters(events)

	var has_unlock: bool = false
	var has_fanfare: bool = false
	var has_alert: bool = false
	var banner_ev: Dictionary = {}
	for ev in events:
		var et: String = String(ev.get("type", ""))
		if et in ["feature_unlocked", "landmark_opened"]:
			has_unlock = true
			if banner_ev.is_empty():
				banner_ev = ev
		elif et in ["research_completed", "milestone_reached", "era_complete", "annual_award"]:
			has_fanfare = true
			if banner_ev.is_empty():
				banner_ev = ev
		elif et in ["lawsuit_alert", "spy_hit", "staff_left", "bankrupt"]:
			has_alert = true
	if _audio != null:
		_audio.play_sfx("unlock" if has_unlock else ("fanfare" if has_fanfare else ("alert" if has_alert else "advance")))
	if _lbl_date != null:
		_lbl_date.pivot_offset = _lbl_date.size * 0.5
		var dtw: Tween = _lbl_date.create_tween()
		dtw.tween_property(_lbl_date, "scale", Vector2(1.06, 1.06), 0.08)
		dtw.tween_property(_lbl_date, "scale", Vector2.ONE, 0.12)

	if state.bankrupt or state.completed_43_years:
		_open_ui_panel("ending")
		return
	if not state.pending_era_event.is_empty():
		_open_ui_panel("era_event")
		return
	if not state.pending_npc_event.is_empty():
		_open_ui_panel("npc_event")
		return
	if not banner_ev.is_empty():
		_show_milestone_banner(String(banner_ev.get("title", "重大喜讯")), String(banner_ev.get("text", "")))
	_check_new_achievements()

	var sum: Dictionary = state.last_month_summary
	var net_v: int = int(sum.get("net_delta", 0))
	if net_v > 0 and _lbl_cash != null:
		_lbl_cash.pivot_offset = _lbl_cash.size * 0.5
		var ctw: Tween = _lbl_cash.create_tween()
		ctw.tween_property(_lbl_cash, "scale", Vector2(1.08, 1.08), 0.10)
		ctw.tween_property(_lbl_cash, "scale", Vector2(1.0, 1.0), 0.14)
	var sign_s: String = "+" if net_v >= 0 else ""
	_show_toast("%s 结算完成 · 营收 %s · 净变动 %s%s" % [
		state.date_string(), ThemeFactory.fmt_money(int(sum.get("revenue", 0))), sign_s, ThemeFactory.fmt_money(net_v)
	])


func _on_advance_quarter() -> void:
	if state == null:
		return
	var stepped: int = 0
	var rev_sum: int = 0
	var cash_start: int = state.cash
	for _q in range(3):
		if state.bankrupt or state.completed_43_years:
			_open_ui_panel("ending")
			return
		if not state.pending_era_event.is_empty():
			_open_ui_panel("era_event")
			return
		if not state.pending_npc_event.is_empty():
			_open_ui_panel("npc_event")
			return
		var evs: Array = TurnEngine.advance_month(state, data)
		_maybe_autosave()
		stepped += 1
		rev_sum += int(state.last_month_summary.get("revenue", 0))
		_sync_all_views()
		_city_view.spawn_turn_floaters(evs)
		_office_view.spawn_turn_floaters(evs)
		var stop_now: bool = false
		var stop_ev: Dictionary = {}
		for ev in evs:
			var et: String = String(ev.get("type", ""))
			if et in ["research_completed", "annual_award", "milestone_reached", "era_complete", "bankrupt", "feature_unlocked"]:
				stop_now = true
				stop_ev = ev
				break
		if state.bankrupt or state.completed_43_years:
			if _audio != null:
				_audio.play_sfx("fanfare" if state.completed_43_years else "alert")
			_open_ui_panel("ending")
			return
		if not state.pending_era_event.is_empty():
			if _audio != null:
				_audio.play_sfx("fanfare")
			_open_ui_panel("era_event")
			return
		if not state.pending_npc_event.is_empty():
			if _audio != null:
				_audio.play_sfx("advance")
			_open_ui_panel("npc_event")
			return
		if stop_now:
			if _audio != null:
				_audio.play_sfx("fanfare")
			if not stop_ev.is_empty():
				_show_milestone_banner(String(stop_ev.get("title", "经营喜讯")), String(stop_ev.get("text", "")))
			_check_new_achievements()
			_show_toast("季推在第 %d 月遇到重磅喜讯自动暂停（当前 %s）！" % [stepped, state.date_string()])
			return
	var got_ach: bool = _check_new_achievements()
	if not got_ach and _audio != null:
		_audio.play_sfx("advance")
	var q_net: int = state.cash - cash_start
	_show_toast("季度连推 %d 个月完成（至 %s）· 累计营收 %s · 净变动 %s%s" % [
		stepped, state.date_string(), ThemeFactory.fmt_compact_money(rev_sum), "+" if q_net >= 0 else "", ThemeFactory.fmt_compact_money(q_net)
	])


func _sync_all_views() -> void:
	if state == null:
		return
	_lbl_company.text = state.company_name
	if _lbl_rank_badge != null:
		var rk_hud: Dictionary = RivalAiSim.company_rankings(state, data)
		var prk: int = int(rk_hud.get("player_rank", 9))
		var tot_co: int = int(rk_hud.get("total", 9))
		_lbl_rank_badge.text = "行业 #1 榜首" if prk == 1 else "行业排名 #%d/%d" % [prk, tot_co]
	_lbl_era.text = state.era_label()
	_lbl_date.text = state.date_string()
	if _year_prog_bar != null:
		_year_prog_bar.value = float(clampi(state.month, 1, 12))
	_animate_cash_display(state.cash)
	if not state.last_month_summary.is_empty():
		var nd: int = int(state.last_month_summary.get("net_delta", 0))
		var is_pos: bool = nd >= 0
		_lbl_net_delta.text = "%s%s%s" % ["▲ " if is_pos else "▼ ", "+" if is_pos else "", ThemeFactory.fmt_compact_money(nd)]
		_lbl_net_delta.add_theme_color_override("font_color", Color("#6EE7B7") if is_pos else Color("#FCA5A5"))
		if _net_delta_pill != null:
			_net_delta_pill.visible = true
			_net_delta_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(
				Color(0.06, 0.72, 0.50, 0.22) if is_pos else Color(0.94, 0.27, 0.27, 0.24),
				Color(0.20, 0.83, 0.60, 0.52) if is_pos else Color(0.97, 0.44, 0.44, 0.55),
				9, 1, 7, 2
			))
	else:
		_lbl_net_delta.text = ""
		if _net_delta_pill != null:
			_net_delta_pill.visible = false
	_debt_wrap.visible = state.debt > 0
	_lbl_debt.text = ThemeFactory.fmt_compact_money(state.debt)
	_lbl_rep.text = "声望 %d · %s" % [state.reputation, "已上市" if state.ipo_completed else "Lv.%d总部" % state.office_tier]

	var rd_open: bool = ProgressionSim.is_unlocked(state, "research")
	var fac_open: bool = ProgressionSim.is_unlocked(state, "factory")
	var riv_open: bool = ProgressionSim.is_unlocked(state, "rivalry")
	var law_open: bool = ProgressionSim.is_unlocked(state, "espionage_law")
	var stk_open: bool = StockSim.is_market_open(state)

	var mkt_lbl: String = "卖场" if fac_open else "卖场·代理"
	_btn_market.text = "卖场(%d)" % state.pending_orders.size() if not state.pending_orders.is_empty() else mkt_lbl
	if _btn_research != null:
		_btn_research.visible = rd_open
		var rd_lbl: String = "研发" if fac_open else "研发中心"
		_btn_research.text = "研发(%d)" % state.active_projects.size() if not state.active_projects.is_empty() else rd_lbl
	if _btn_factory != null:
		_btn_factory.visible = fac_open
		var fcap_now: int = EstateSim.total_factory_capacity(state)
		_btn_factory.text = "工厂(%d)" % state.oem_contracts.size() if (fcap_now > 0 and not state.oem_contracts.is_empty()) else "工厂"
	_btn_talent.text = ("人才招聘 (%d)" if state.year < 1988 else "传奇人才 (%d)") % state.staff.size()
	if _btn_stocks != null:
		_btn_stocks.text = "科创股市" if stk_open else "银行信贷"
		_btn_stocks.tooltip_text = "行业联动科技股、银行信贷与敲钟 IPO" if stk_open else "中关村银行科技贷与还贷（沪深交易所 1990年12月 开市）"
	if _btn_rivalry != null:
		_btn_rivalry.visible = riv_open
		if law_open:
			_btn_rivalry.text = "商战法务 (%d)" % state.active_lawsuits.size() if not state.active_lawsuits.is_empty() else "商战法务"
		else:
			_btn_rivalry.text = "商战外交"
	if _btn_newspaper != null:
		_btn_newspaper.text = "中关村商报"
	if _dot_market != null:
		var has_stockout: bool = false
		for ag_ck in state.agencies:
			if int(ag_ck.get("stock", 0)) <= 0:
				has_stockout = true
				break
		if not has_stockout:
			for op_ck in state.own_products:
				if int(op_ck.get("stock", 0)) <= 0:
					has_stockout = true
					break
		var need_mkt_attn: bool = has_stockout or (not state.pending_orders.is_empty()) or state.last_store_overflow_pct > 0
		_dot_market.visible = need_mkt_attn
		if has_stockout:
			_btn_market.tooltip_text = "【断货提醒】有在售商品库存归零，请尽快补货！ (快捷键 3)"
		elif state.last_store_overflow_pct > 0:
			_btn_market.tooltip_text = "【客流溢出 +%d%%】卖场吞吐饱和，建议前往地图扩建卖场！ (快捷键 3)" % state.last_store_overflow_pct
		elif not state.pending_orders.is_empty():
			_btn_market.tooltip_text = "有 %d 笔待履约机构大单，点击交付回款！ (快捷键 3)" % state.pending_orders.size()
		else:
			_btn_market.tooltip_text = "中关村卖场与代理签约大厅：签约时代代理产品、在售货架、广宣与招标大单 (快捷键 3)"
	if _dot_newspaper != null:
		_dot_newspaper.visible = state.newspaper_unread
	if _dot_talent != null:
		_dot_talent.visible = state.staff.is_empty()
	if _dot_rivalry != null:
		_dot_rivalry.visible = riv_open and not state.active_lawsuits.is_empty()
	_refresh_hub_pills()
	if _audio != null:
		_audio.set_era_year(state.year)

	_refresh_guide_card()
	_city_view.queue_redraw()
	_office_view.refresh_drawer()
	_office_view.queue_redraw()


func _refresh_guide_card() -> void:
	for ch in _guide_box.get_children():
		_guide_box.remove_child(ch)
		ch.queue_free()
	if state == null:
		_guide_card.visible = false
		return
	# 「当前目标」细条会渲染在面板内部，因此必须先更新目标，再按可见性规则决定引导卡去留，
	# 否则面板开着时做完一步，目标仍停留在旧的那一步。
	var next_step: Dictionary = GuideSteps.next_step(state)
	if _panels != null:
		_panels.set_guide_goal(String(next_step.get("label", "")), String(next_step.get("panel", "")), String(next_step.get("target_key", "")))
	if (_panels != null and _panels.visible) or (_toast_panel != null and _toast_panel.visible):
		_guide_card.visible = false
		return
	_guide_card.visible = not next_step.is_empty()
	if not _guide_first_pulse_done and not next_step.is_empty():
		_guide_first_pulse_done = true
		# 引导卡刚入树时容器还没布局，锚点要等一次布局后再定，否则放大从左上角生长
		UiWidgets.set_center_pivot(_guide_card)
		var ptw: Tween = create_tween()
		ptw.tween_property(_guide_card, "scale", Vector2(1.05, 1.05), 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		ptw.tween_property(_guide_card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if next_step.is_empty():
		_show_onboarding_done_card()
		return

	# 引导回退（退租 / 解聘后某一步重新变成未完成）：内容盒必须恢复可见，并清掉已过期的完成反馈卡，
	# 否则引导卡会显示出来却是空的、「立即前往」点不到。
	_guide_box.visible = true
	if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
		_onboarding_done_card.queue_free()
		_onboarding_done_card = null

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_guide_box.add_child(row)
	row.add_child(UiWidgets.make_badge("起步 %d/4" % GuideSteps.done_count(state), Color(0.85, 0.61, 0.17, 0.25), ThemeFactory.COL_GOLD_LIGHT))
	var step_lbl: Label = UiWidgets.make_label("下一步：%s" % String(next_step["label"]), 12, Color("#F6EEDC"), true)
	step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(step_lbl)
	var go_b: Button = Button.new()
	go_b.text = "立即前往 →"
	go_b.custom_minimum_size = Vector2(92, 26)
	ThemeFactory.style_role_button(go_b, "gold", 8)
	UiWidgets.attach_button_juice(go_b)
	var g_mode: String = String(next_step["goto"])
	var p_open: String = String(next_step["panel"])
	var p_arg: int = int(next_step["panel_arg"])
	go_b.pressed.connect(func() -> void: _guide_goto(g_mode, p_open, p_arg))
	row.add_child(go_b)

	var b_fold: Button = Button.new()
	b_fold.text = "▾" if _guide_collapsed else "▴"
	b_fold.tooltip_text = "展开/收起引导说明"
	b_fold.custom_minimum_size = Vector2(24, 24)
	ThemeFactory.style_hud_button(b_fold, ThemeFactory.COL_GOLD, 6, 4, 2)
	b_fold.pressed.connect(func() -> void:
		_guide_collapsed = not _guide_collapsed
		_refresh_guide_card()
	)
	row.add_child(b_fold)

	if not _guide_collapsed:
		var why_lbl: Label = UiWidgets.make_label("为什么：%s" % String(next_step["why"]), 11, Color("#D6CCB6"))
		why_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_guide_box.add_child(why_lbl)
		var then_lbl: Label = UiWidgets.make_label("做完会怎样：%s" % String(next_step["then"]), 11, Color("#B5AA92"))
		then_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_guide_box.add_child(then_lbl)


func _guide_goto(goto_mode: String, panel_id: String, panel_arg: int) -> void:
	if goto_mode == "map":
		if _panels != null:
			_panels.request_map_for_role("store", true)
		return
	_open_ui_panel(panel_id, panel_arg)


func _show_onboarding_done_card() -> void:
	# 4 步全部完成后的一次性反馈：确认起步完成，并预告下一个强制弹窗，避免新手被突然打断
	if _onboarding_done_shown:
		# 已经显示过：3 秒展示窗口内的刷新不该把反馈卡重新藏回去；
		# 但完成卡节点若已被回退逻辑释放，就绝不能把引导卡设为可见（否则玩家看到一张空卡）
		if not _onboarding_done_hidden and _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
			_guide_card.visible = true
		else:
			_guide_card.visible = false
		return
	_onboarding_done_shown = true
	_onboarding_done_hidden = false
	if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
		_onboarding_done_card.queue_free()
	var box: PanelContainer = PanelContainer.new()
	var empty_sb: StyleBoxEmpty = StyleBoxEmpty.new()
	empty_sb.content_margin_left = 4
	empty_sb.content_margin_right = 4
	empty_sb.content_margin_top = 3
	empty_sb.content_margin_bottom = 3
	box.add_theme_stylebox_override("panel", empty_sb)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	box.add_child(vb)
	vb.add_child(UiWidgets.make_label("✓ 起步完成", 14, ThemeFactory.COL_GOLD_LIGHT, true))
	var hint_s: String = "1984 年 4 月会有一次时代事件弹窗，需要你二选一。" if (state.year == 1984 and state.month < 4) else "后续各年代将陆续触发时代事件弹窗，把握风口抉择。"
	var hint: Label = UiWidgets.make_label(hint_s, 12, Color("#D6CCB6"))
	# 这里刻意不开启 autowrap：控件刚建好时宽度还是 0，自动换行会把最小高度算成几十行，
	# 把完成反馈卡拉成一个巨大的空盒子（一行文案放得下 520px 宽的引导卡）
	vb.add_child(hint)
	# 完成反馈卡挂在引导卡上而不是引导内容盒里：引导内容每次刷新都会重建，
	# 挂进去会被一起清掉，反馈卡就一闪而过。
	_guide_card.add_child(box)
	_onboarding_done_card = box
	_guide_box.visible = false
	_guide_card.visible = true
	var tw: Tween = create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(_hide_done_card_if_still_done)


func _hide_done_card_if_still_done() -> void:
	# 完成反馈卡的 3 秒窗口到点：只有在仍然「4 步全部完成」时才把引导卡藏掉。
	# 若这期间发生了引导回退（退租 / 解聘），引导卡必须留着，否则「立即前往」又点不到。
	_onboarding_done_hidden = true
	if state != null and GuideSteps.next_step(state).is_empty():
		_guide_card.visible = false
