extends Control

const SAVE_PATH: String = "user://zgc_v2_slot1.json"
const INTRO_FLAG_PATH: String = "user://zgc_v2_intro_seen.flag"

var data: DataLoader = null
var state: GameState = null
var active_view: String = "city"
var selected_protagonist: String = "speculator"
var selected_starter_landmark: int = 1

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
var _btn_market: Button = null
var _btn_research: Button = null
var _btn_factory: Button = null
var _btn_talent: Button = null
var _btn_stocks: Button = null
var _btn_rivalry: Button = null
var _btn_newspaper: Button = null
var _btn_hide_ui: Button = null
var _city_pulse_pill: PanelContainer = null
var _lbl_city_pulse: Label = null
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
const STARTER_OFFICE_OPTIONS: Array = [
	{"id": 1, "tag": "低租均衡", "desc": "月租最低、85 台门店吞吐，适合稳健起步"},
	{"id": 3, "tag": "科研办公", "desc": "95 个工位、研发速度 +10%，科研商圈提升产品品质"},
	{"id": 0, "tag": "商业客流", "desc": "240 台门店吞吐，电子城商圈带来额外客流"},
	{"id": 4, "tag": "大空间", "desc": "100 个工位、195 台门店吞吐，扩建后激活商办红利"},
]

var _guide_wrap: Control = null
var _guide_card: PanelContainer = null
var _guide_box: VBoxContainer = null
var _guide_collapsed: bool = false
var _onboarding_done_shown: bool = false
var _onboarding_done_hidden: bool = false
var _onboarding_done_card: PanelContainer = null
var _done_card_tween: Tween = null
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
var _btn_start_main: Button = null
var _btn_advance_month: Button = null
var _season_pill: PanelContainer = null
var _lbl_season_badge: Label = null
var _protag_cards: Dictionary = {}
var _starter_office_cards: Dictionary = {}
var _diorama_mode: bool = false
var _top_hud_margin: Control = null
var _dock_center: Control = null
var _turn_pod: Control = null
var _diorama_exit_btn: Button = null
var _zoom_pod: Control = null
var _map_filter_bar: PanelContainer = null
var _map_filter_btns: Dictionary = {}
var _map_ad_btn_wrap: PanelContainer = null
var _map_ad_btn: Button = null
var _map_ad_popover: PanelContainer = null
var _map_ad_status_lbl: Label = null
var _map_ad_slogan_edit: LineEdit = null
var _map_ad_tier_btns: Array = []
var _autosave_path_override: String = ""
var _autosave_backup_override: String = ""
var _last_autosave_turn: int = -1
var _notice_queue: Array = []
var _seen_ipo_celebration: bool = false
var _seen_ma_count: int = 0
var _seen_summit_count: int = 0


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		get_tree().set_auto_accept_quit(false)
		PlatformBridge.initialize_platform()
	theme = ThemeFactory.build_app_theme()
	data = DataLoader.load_all("res://data")
	_audio = AudioSynth.new()
	add_child(_audio)
	_build_game_layer()
	_build_start_screen()
	_build_intro_overlay()
	_build_toast()
	_build_milestone_banner()
	if not data.is_valid():
		_show_toast("核心数据表加载异常（缺失或损坏 %d 项），请检查 godot_v2/data/ 文件完整性！" % data.load_errors.size())
	_show_start_screen()
	if _should_auto_play_intro():
		_mark_intro_seen()
		_show_intro_scroll()
	get_viewport().size_changed.connect(_apply_mobile_safe_area)
	_apply_mobile_safe_area()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_autosave_before_exit()
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_autosave_before_exit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_mobile_back()


func _handle_mobile_back() -> void:
	if _intro_overlay != null and _intro_overlay.visible:
		_intro_overlay._finish()
		return
	if _panels != null and _panels.visible:
		if not _panels.is_mandatory_panel():
			_panels.close_panel()
		return
	if _map_ad_popover != null and _map_ad_popover.visible:
		_map_ad_popover.visible = false
		return
	if _diorama_mode:
		_set_diorama_mode(false)
		return
	if _start_screen != null and _start_screen.visible:
		get_tree().quit()
		return
	if state != null:
		_open_ui_panel("settings")


static func compute_safe_area_insets(safe_rect: Rect2i, win_rect: Rect2i, ui_size: Vector2) -> Dictionary:
	if win_rect.size.x <= 0 or win_rect.size.y <= 0 or safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	var safe_f: Rect2 = Rect2(safe_rect)
	var win_f: Rect2 = Rect2(win_rect)
	var inner: Rect2 = safe_f.intersection(win_f)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	var sx: float = ui_size.x / win_f.size.x
	var sy: float = ui_size.y / win_f.size.y
	return {
		"left": maxf(0.0, (inner.position.x - win_f.position.x) * sx),
		"top": maxf(0.0, (inner.position.y - win_f.position.y) * sy),
		"right": maxf(0.0, (win_f.end.x - inner.end.x) * sx),
		"bottom": maxf(0.0, (win_f.end.y - inner.end.y) * sy),
	}


func _apply_mobile_safe_area() -> void:
	if not OS.has_feature("mobile"):
		return
	var win_rect: Rect2i = Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	var pad: Dictionary = compute_safe_area_insets(DisplayServer.get_display_safe_area(), win_rect, get_viewport_rect().size)
	var pl: int = int(round(float(pad["left"])))
	var pt: int = int(round(float(pad["top"])))
	var pr: int = int(round(float(pad["right"])))
	var pb: int = int(round(float(pad["bottom"])))
	if _top_hud_margin != null:
		_top_hud_margin.offset_bottom = 58 + pt
		_top_hud_margin.add_theme_constant_override("margin_left", 14 + pl)
		_top_hud_margin.add_theme_constant_override("margin_right", 14 + pr)
		_top_hud_margin.add_theme_constant_override("margin_top", 10 + pt)
	if _guide_wrap != null:
		_guide_wrap.offset_left = 14 + pl
		_guide_wrap.offset_right = 434 + pl
		_guide_wrap.offset_top = 74 + pt
		_guide_wrap.offset_bottom = 176 + pt
	if _map_filter_bar != null:
		_map_filter_bar.offset_left = -336 - pr
		_map_filter_bar.offset_right = -14 - pr
		_map_filter_bar.offset_top = 64 + pt
		_map_filter_bar.offset_bottom = 96 + pt
	if _map_ad_btn_wrap != null:
		_map_ad_btn_wrap.offset_left = -216 - pr
		_map_ad_btn_wrap.offset_right = -14 - pr
		_map_ad_btn_wrap.offset_top = 102 + pt
		_map_ad_btn_wrap.offset_bottom = 136 + pt
	if _map_ad_popover != null:
		_map_ad_popover.offset_left = -364 - pr
		_map_ad_popover.offset_right = -14 - pr
		_map_ad_popover.offset_top = 142 + pt
		_map_ad_popover.offset_bottom = 446 + pt
	if _zoom_pod != null:
		_zoom_pod.offset_left = -48 - pr
		_zoom_pod.offset_right = -14 - pr
		_zoom_pod.offset_top = -208 - pb
		_zoom_pod.offset_bottom = -68 - pb
	if _dock_center != null:
		_dock_center.offset_left = 14 + pl
		_dock_center.offset_right = -212 - pr
		_dock_center.offset_top = -56 - pb
		_dock_center.offset_bottom = -10 - pb
	if _turn_pod != null:
		_turn_pod.offset_left = -200 - pr
		_turn_pod.offset_right = -14 - pr
		_turn_pod.offset_top = -58 - pb
		_turn_pod.offset_bottom = -10 - pb
	if _diorama_exit_btn != null:
		_diorama_exit_btn.offset_left = -124 - pr
		_diorama_exit_btn.offset_right = -16 - pr
		_diorama_exit_btn.offset_top = -48 - pb
		_diorama_exit_btn.offset_bottom = -14 - pb
	if _office_view != null:
		_office_view.apply_safe_area(pl, pt, pr, pb)


func _process(delta: float) -> void:
	if DisplayServer.get_name() != "headless":
		PlatformBridge.run_callbacks()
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
	if kc in [KEY_ENTER, KEY_KP_ENTER] and _panels != null and _panels.visible:
		var cur_p_ent: String = String(_panels.get("_current_panel"))
		if cur_p_ent in ["product_launch", "important_notice", "monthly_gazette"] and not (foc is LineEdit or foc is TextEdit):
			_panels.close_panel()
			get_viewport().set_input_as_handled()
			return
	if _start_screen != null and _start_screen.visible:
		return
	if kc == KEY_ESCAPE and _map_ad_popover != null and _map_ad_popover.visible:
		if foc != null:
			foc.release_focus()
		_map_ad_popover.visible = false
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_ESCAPE and _diorama_mode:
		_set_diorama_mode(false)
		get_viewport().set_input_as_handled()
		return
	if foc is LineEdit or foc is TextEdit:
		return
	if is_mand:
		return
	elif kc == KEY_H and not _panels.visible and (_diorama_mode or active_view == "city"):
		_set_diorama_mode(not _diorama_mode)
		get_viewport().set_input_as_handled()
		return
	elif kc == KEY_N:
		if _panels.visible and _panels.get("_current_panel") == "newspaper":
			_panels.close_panel()
		elif _panels.visible and _panels.get("_current_panel") == "monthly_gazette":
			_open_ui_panel("newspaper")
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
	elif kc == KEY_V:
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
	bg.color = Color("#141B18")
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

	# 平滑全屏垂直渐变暗角（暖炭橄榄微晕，顶部通透、底部承托选角托盘）
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.06, 0.08, 0.07, 0.0),
		Color(0.06, 0.08, 0.07, 0.04),
		Color(0.06, 0.08, 0.07, 0.24),
		Color(0.06, 0.08, 0.07, 0.58),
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
	var bp_sb: StyleBoxFlat = ThemeFactory.make_hud_island_box(true, 16, 20, 12, 18)
	bp_sb.bg_color = Color(0.095, 0.122, 0.112, 0.90)
	bp_sb.border_width_bottom = 3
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
	tb.add_child(UiWidgets.make_label("1984 — 2026  ·  中关村科技商业模拟经营", 13, Color("#E4D8B4")))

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
	b_quit_s.add_theme_stylebox_override("normal", ThemeFactory.make_box(Color(0.32, 0.13, 0.11, 0.90), Color(0.88, 0.45, 0.40, 0.72), 10, 1, 10, 5, 0))
	b_quit_s.add_theme_stylebox_override("hover", ThemeFactory.make_box(Color(0.48, 0.17, 0.14, 0.96), Color("#F4A49A"), 10, 1, 10, 5, 0))
	b_quit_s.add_theme_stylebox_override("pressed", ThemeFactory.make_box(Color(0.24, 0.09, 0.08, 0.96), Color("#E57368"), 10, 1, 10, 5, 0))
	b_quit_s.add_theme_color_override("font_color", Color("#FFE5E2"))
	b_quit_s.add_theme_color_override("font_hover_color", Color.WHITE)
	UiWidgets.attach_button_juice(b_quit_s)
	b_quit_s.pressed.connect(func() -> void: get_tree().quit())
	hdr_right.add_child(b_quit_s)

	# 中部留白呼吸带，充分展示背景建筑与天空画卷
	var sky_window: Control = Control.new()
	sky_window.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sky_window.custom_minimum_size = Vector2(0, 24)
	outer_vb.add_child(sky_window)

	# 底部停靠磨砂炭橄榄古金选角托盘（与游戏内 PC 浮岛 HUD 一脉相承）
	var shell: PanelContainer = PanelContainer.new()
	var sh_sb: StyleBoxFlat = ThemeFactory.make_hud_island_box(true, 18, 22, 16, 22)
	sh_sb.bg_color = Color(0.098, 0.124, 0.115, 0.93)
	shell.add_theme_stylebox_override("panel", sh_sb)
	outer_vb.add_child(shell)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	shell.add_child(vb)

	var tray_hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(tray_hdr)
	tray_hdr.add_child(UiWidgets.make_label("01 选择你的 1984 创业身世", 15, ThemeFactory.COL_GOLD_LIGHT, true))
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
		card.custom_minimum_size = Vector2(0, 300)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_select_protagonist(pid)
		)
		card_wrap.add_child(card)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)

		# 顶部 4px 人设主色标识条（确保灰暗色自动提亮为古铜金）
		var top_bar: ColorRect = ColorRect.new()
		top_bar.color = ThemeFactory.COL_GOLD if acc.s < 0.25 else acc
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
		# 专属特权已在下方独立说明，不再塞入单行徽章，避免长文本把五张人设卡撑出屏幕。
		if not perks.is_empty():
			cv.add_child(UiWidgets.make_badge(" · ".join(perks), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))

		var raw_bio: String = String(p["bio"])
		var bio_parts: PackedStringArray = raw_bio.split("【专属特权】")
		var bio: Label = UiWidgets.make_label(bio_parts[0].strip_edges(), 12, ThemeFactory.COL_TEXT_SUB)
		bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bio.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(bio)
		if bio_parts.size() > 1:
			var perk_box: PanelContainer = PanelContainer.new()
			var pk_sb: StyleBoxFlat = ThemeFactory.make_box(Color("#F6EFE0"), Color("#DEC99B"), 7, 1, 8, 5)
			pk_sb.border_width_left = 3
			pk_sb.border_color = ThemeFactory.COL_GOLD
			perk_box.add_theme_stylebox_override("panel", pk_sb)
			cv.add_child(perk_box)
			var pk_lbl: Label = UiWidgets.make_label("★ 专属特权：" + bio_parts[1].strip_edges(), 11, Color("#7A5212"), true)
			pk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			perk_box.add_child(pk_lbl)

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

	# 第二步：注册时选定首处总部办公场地，而非进游戏后补选
	var office_row: HBoxContainer = HBoxContainer.new()
	office_row.add_theme_constant_override("separation", 10)
	vb.add_child(office_row)
	var office_label_box: VBoxContainer = VBoxContainer.new()
	office_label_box.custom_minimum_size = Vector2(172, 0)
	office_label_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	office_row.add_child(office_label_box)
	office_label_box.add_child(UiWidgets.make_label("02 选择初创办公场地", 14, ThemeFactory.COL_GOLD_LIGHT, true))
	office_label_box.add_child(UiWidgets.make_label("首址免押金 · 月租月末结算", 10, ThemeFactory.COL_HUD_MUTED))
	_starter_office_cards.clear()
	for opt in STARTER_OFFICE_OPTIONS:
		var lid: int = int(opt["id"])
		var lm: Dictionary = data.landmarks_by_id.get(lid, {})
		if lm.is_empty():
			continue
		var rent: int = EstateSim.current_rent(lm, 1984)
		var b_office: Button = Button.new()
		b_office.text = "%s\n%s/月 · %s" % [String(lm.get("name", "初创办公楼")), ThemeFactory.fmt_money(rent), String(opt["tag"])]
		b_office.tooltip_text = "%s\n%s\n月租 %s，首址免押金，选择后随新公司创建生效" % [String(lm.get("name", "")), String(opt["desc"]), ThemeFactory.fmt_money(rent)]
		b_office.custom_minimum_size = Vector2(0, 54)
		b_office.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_office.add_theme_font_size_override("font_size", 11)
		b_office.toggle_mode = true
		ThemeFactory.style_hud_button(b_office, ThemeFactory.COL_PRIMARY, 9, 7, 5)
		UiWidgets.attach_button_juice(b_office)
		b_office.pressed.connect(func() -> void:
			_select_starter_office(lid)
			if _audio != null:
				_audio.play_sfx("click")
		)
		office_row.add_child(b_office)
		_starter_office_cards[lid] = b_office
	_select_starter_office(1)

	# 底部公司命名与旗舰启航行动栏
	var bot: HBoxContainer = HBoxContainer.new()
	bot.add_theme_constant_override("separation", 12)
	vb.add_child(bot)

	bot.add_child(UiWidgets.make_label("03 公司命名", 14, Color("#F1F5F9"), true))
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
	_btn_start_main = b_start
	b_start.text = "▶  踏入 1984 中关村"
	b_start.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_start.custom_minimum_size = Vector2(236, 48)
	b_start.add_theme_font_size_override("font_size", 16)
	b_start.add_theme_font_override("font", ThemeFactory.get_bold_font())
	var st_n: StyleBoxFlat = ThemeFactory.make_bevel_box(Color("#D49B38"), Color("#F2CE82"), 10, 3, 14, 7, 5)
	var st_h: StyleBoxFlat = ThemeFactory.make_bevel_box(Color("#E3AE4C"), Color("#FFF0C4"), 10, 3, 14, 7, 7)
	var st_p: StyleBoxFlat = ThemeFactory.make_box(Color("#B68024"), Color("#D49B38"), 10, 1, 14, 7, 0)
	b_start.add_theme_stylebox_override("normal", st_n)
	b_start.add_theme_stylebox_override("hover", st_h)
	b_start.add_theme_stylebox_override("pressed", st_p)
	b_start.add_theme_color_override("font_color", Color("#17201C"))
	b_start.add_theme_color_override("font_hover_color", Color("#0E1512"))
	b_start.add_theme_color_override("font_pressed_color", Color("#17201C"))
	UiWidgets.attach_button_juice(b_start)
	b_start.pressed.connect(_on_start_new_game)
	bot.add_child(b_start)

	_select_protagonist("speculator")


func _select_starter_office(lid: int) -> void:
	if not _starter_office_cards.has(lid):
		return
	selected_starter_landmark = lid
	for office_id in _starter_office_cards.keys():
		var b: Button = _starter_office_cards[office_id] as Button
		var is_sel: bool = int(office_id) == lid
		b.button_pressed = is_sel
		b.modulate = Color.WHITE if is_sel else Color(0.82, 0.86, 0.84, 0.94)
		b.add_theme_stylebox_override("normal", ThemeFactory.make_box(
			Color("#3B3425") if is_sel else Color("#202B27"),
			ThemeFactory.COL_GOLD if is_sel else Color("#58655F"),
			9, 2 if is_sel else 1, 7, 5, 0
		))
		b.add_theme_color_override("font_color", Color("#F6E7C1") if is_sel else Color("#D4DED8"))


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
	var best_path: String = ""
	var best_unix: int = -1
	var candidates: Array[String] = [
		GameState.AUTOSAVE_PATH,
		GameState.AUTOSAVE_BACKUP_PATH,
		"user://zgc_v2_slot1.json",
		"user://zgc_v2_slot2.json",
		"user://zgc_v2_slot3.json",
	]
	for p in candidates:
		var m: Dictionary = GameState.slot_meta(p)
		if not bool(m.get("exists", false)):
			continue
		var ux: int = int(m.get("saved_unix", 0))
		if best_path.is_empty() or ux > best_unix:
			best_path = p
			best_unix = ux
	return best_path


func _show_start_screen() -> void:
	state = null
	if _diorama_mode:
		_set_diorama_mode(false)
	if _map_ad_popover != null:
		_map_ad_popover.visible = false
	if _panels != null:
		_panels.bind(data, null)
	if _cash_tween != null and _cash_tween.is_valid():
		_cash_tween.kill()
	if _done_card_tween != null and _done_card_tween.is_valid():
		_done_card_tween.kill()
	if _toast_panel != null:
		_toast_panel.visible = false
		_toast_timer = 0.0
	if _banner_panel != null:
		_banner_panel.visible = false
		_banner_timer = 0.0
	_start_screen.visible = true
	_game_layer.visible = false
	if _btn_load_start != null:
		var latest_p: String = _find_first_save_path()
		_btn_load_start.visible = not latest_p.is_empty()
		if not latest_p.is_empty():
			var lm_s: Dictionary = GameState.slot_meta(latest_p)
			var tag_s: String = "自动存档" if (latest_p == GameState.AUTOSAVE_PATH or latest_p == GameState.AUTOSAVE_BACKUP_PATH) else "手动存档"
			var ts_s: String = String(lm_s.get("saved_at", ""))
			_btn_load_start.tooltip_text = "继续最新%s：%s · %s · 现金 %s%s" % [
				tag_s,
				String(lm_s.get("company_name", "")),
				String(lm_s.get("date", "")),
				ThemeFactory.fmt_money(int(lm_s.get("cash", 0))),
				(" · 保存于 %s" % ts_s) if not ts_s.is_empty() else "",
			]
	var cpro: Dictionary = ProfileStore.load_profile().get("completed_protags", {})
	for pk in _protag_cards.keys():
		var cb_n: PanelContainer = (_protag_cards[pk] as Dictionary).get("clear_badge", null)
		if cb_n != null:
			cb_n.visible = bool(cpro.get(String(pk), false))
	if _audio != null:
		_audio.set_era_year(1984)
	if _btn_start_main != null and (_intro_overlay == null or not _intro_overlay.visible):
		_btn_start_main.call_deferred("grab_focus")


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
	var foc_now: Control = get_viewport().gui_get_focus_owner()
	if foc_now != null:
		foc_now.release_focus()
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
# PC 商业大亨级 100% 全屏沉浸式 3D 沙盘 + 边缘磨砂炭绿浮岛 HUD（零网页边栏/零画框）
# ==============================================================================
func _build_game_layer() -> void:
	_game_layer = Control.new()
	_game_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_layer.visible = false
	add_child(_game_layer)

	# 1. 100% 全屏满铺 3D 城市沙盘与办公室实景（完全占据整个窗口，无任何网页留白与边框）
	_city_view = CityMapView.new()
	_city_view.use_system_clock_sky = true
	_city_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_city_view.landmark_clicked.connect(func(lm_id: int) -> void:
		if _diorama_mode:
			_set_diorama_mode(false)
		_city_view.set_selected_landmark(lm_id)
		_open_ui_panel("landmark", lm_id)
	)
	_city_view.ad_banner_clicked.connect(func() -> void:
		if _diorama_mode:
			_set_diorama_mode(false)
		_toggle_map_ad_popover(true)
	)
	_game_layer.add_child(_city_view)

	_office_view = OfficeInteriorView.new()
	_office_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_office_view.zone_clicked.connect(_on_office_zone_clicked)
	_office_view.staff_clicked.connect(func(tid: int) -> void: _open_ui_panel("staff_chat", tid))
	_office_view.staff_reassigned.connect(_on_office_staff_reassigned)
	_game_layer.add_child(_office_view)

	_build_top_hud()
	_build_map_overlays()
	_build_bottom_dock_and_turn_pod()
	_build_modal_panels_layer()


func _build_top_hud() -> void:
	# 2. 顶部悬浮三段式 PC 战略浮岛栏（左：公司与财务 | 中：五大实业场所 | 右：视角/昼夜/设置）
	var top_margin: MarginContainer = MarginContainer.new()
	_top_hud_margin = top_margin
	top_margin.anchor_left = 0.0
	top_margin.anchor_right = 1.0
	top_margin.anchor_top = 0.0
	top_margin.offset_bottom = 58
	top_margin.add_theme_constant_override("margin_left", 14)
	top_margin.add_theme_constant_override("margin_right", 14)
	top_margin.add_theme_constant_override("margin_top", 10)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(top_margin)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_row)

	# 浮岛 1（左上）：雕琢式 PC 大亨仪表舱（徽标 + 排名 + 季节日历 + 可点击现金舱 + 声望总部）
	var status_island: PanelContainer = PanelContainer.new()
	status_island.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(true, 11, 11, 5, 14))
	top_row.add_child(status_island)

	var st_hb: HBoxContainer = HBoxContainer.new()
	st_hb.add_theme_constant_override("separation", 9)
	st_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	status_island.add_child(st_hb)

	var emb_top: Texture2D = ThemeFactory.get_brand_emblem_tex()
	if emb_top != null:
		var emb_tr2: TextureRect = TextureRect.new()
		emb_tr2.texture = emb_top
		emb_tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emb_tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emb_tr2.custom_minimum_size = Vector2(26, 26)
		emb_tr2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		st_hb.add_child(emb_tr2)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 0)
	st_hb.add_child(bv)
	var b_top: HBoxContainer = HBoxContainer.new()
	b_top.add_theme_constant_override("separation", 6)
	bv.add_child(b_top)
	_lbl_company = UiWidgets.make_label("华德科技公司", 13, ThemeFactory.COL_HUD_TEXT, true)
	b_top.add_child(_lbl_company)
	var rk_wrap: PanelContainer = PanelContainer.new()
	rk_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.84, 0.65, 0.28, 0.24), ThemeFactory.COL_HUD_GOLD_BORDER, 4, 1, 5, 1))
	b_top.add_child(rk_wrap)
	_lbl_rank_badge = UiWidgets.make_label("#9/9", 10, Color("#F3D084"), true)
	rk_wrap.add_child(_lbl_rank_badge)
	_lbl_era = UiWidgets.make_label("1984-1989 · 中关村起步", 10, ThemeFactory.COL_HUD_MUTED)
	bv.add_child(_lbl_era)

	var div_s1: ColorRect = ColorRect.new()
	div_s1.color = ThemeFactory.COL_HUD_BORDER
	div_s1.custom_minimum_size = Vector2(1, 22)
	div_s1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	st_hb.add_child(div_s1)

	var dv_col: VBoxContainer = VBoxContainer.new()
	dv_col.add_theme_constant_override("separation", 2)
	dv_col.alignment = BoxContainer.ALIGNMENT_CENTER
	st_hb.add_child(dv_col)
	var date_row: HBoxContainer = HBoxContainer.new()
	date_row.add_theme_constant_override("separation", 5)
	dv_col.add_child(date_row)
	_season_pill = PanelContainer.new()
	_season_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_season_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.24, 0.34, 0.36, 0.65), Color(0.75, 0.84, 0.88, 0.45), 3, 1, 4, 0))
	_lbl_season_badge = UiWidgets.make_label("冬", 9, Color("#E4F0F4"), true)
	_season_pill.add_child(_lbl_season_badge)
	date_row.add_child(_season_pill)
	_lbl_date = UiWidgets.make_label("1984年01月", 13, Color("#F3D084"), true)
	date_row.add_child(_lbl_date)
	_year_prog_bar = ProgressBar.new()
	_year_prog_bar.max_value = 12.0
	_year_prog_bar.value = 1.0
	_year_prog_bar.show_percentage = false
	_year_prog_bar.custom_minimum_size = Vector2(82, 3)
	_year_prog_bar.add_theme_stylebox_override("background", ThemeFactory.make_box(Color(1, 1, 1, 0.14), Color(0, 0, 0, 0), 1, 0, 0, 0))
	_year_prog_bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(Color("#DFB462"), Color(0, 0, 0, 0), 1, 0, 0, 0))
	dv_col.add_child(_year_prog_bar)

	var div_s2: ColorRect = ColorRect.new()
	div_s2.color = ThemeFactory.COL_HUD_BORDER
	div_s2.custom_minimum_size = Vector2(1, 22)
	div_s2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	st_hb.add_child(div_s2)

	var cash_cap: PanelContainer = PanelContainer.new()
	cash_cap.tooltip_text = "点击打开【总裁看板】查看现金流归因与财务报表 (R)"
	cash_cap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cash_cap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.06, 0.085, 0.078, 0.72), Color(0.42, 0.80, 0.62, 0.28), 6, 1, 7, 3))
	cash_cap.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_open_ui_panel("report")
	)
	st_hb.add_child(cash_cap)
	var cash_hb: HBoxContainer = HBoxContainer.new()
	cash_hb.add_theme_constant_override("separation", 5)
	cash_cap.add_child(cash_hb)
	_lbl_cash = UiWidgets.make_label("¥100,000", 15, Color("#7CE3AF"), true)
	cash_hb.add_child(_lbl_cash)
	_net_delta_pill = PanelContainer.new()
	_net_delta_pill.visible = false
	_net_delta_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_net_delta_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.14, 0.56, 0.38, 0.28), Color(0.42, 0.85, 0.65, 0.50), 4, 1, 5, 1))
	_lbl_net_delta = UiWidgets.make_label("", 10, Color("#8CECC0"), true)
	_net_delta_pill.add_child(_lbl_net_delta)
	cash_hb.add_child(_net_delta_pill)

	_debt_wrap = HBoxContainer.new()
	_debt_wrap.add_theme_constant_override("separation", 3)
	st_hb.add_child(_debt_wrap)
	_debt_wrap.add_child(UiWidgets.make_label("债", 10, Color("#F59E96")))
	_lbl_debt = UiWidgets.make_label("¥0", 12, Color("#FCA5A5"), true)
	_debt_wrap.add_child(_lbl_debt)

	var div_s3: ColorRect = ColorRect.new()
	div_s3.color = ThemeFactory.COL_HUD_BORDER
	div_s3.custom_minimum_size = Vector2(1, 22)
	div_s3.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	st_hb.add_child(div_s3)

	var rep_cap: PanelContainer = PanelContainer.new()
	rep_cap.tooltip_text = "点击进入【公司总部】查看团队、总部等级与部门脉搏 (快捷键 2)"
	rep_cap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	rep_cap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.06, 0.085, 0.078, 0.62), ThemeFactory.COL_HUD_BORDER, 6, 1, 7, 3))
	rep_cap.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if _panels.visible:
				_panels.close_panel()
			_switch_main_view("office")
	)
	st_hb.add_child(rep_cap)
	_lbl_rep = UiWidgets.make_label("★ 声望 14 · Lv.1总部", 11, ThemeFactory.COL_HUD_TEXT, true)
	rep_cap.add_child(_lbl_rep)

	var top_spc_l: Control = Control.new()
	top_spc_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spc_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_spc_l)

	# 浮岛 2（中右）：五大核心经营场所切换（地图 / 公司 / 卖场 / 研发 / 工厂）
	var sw_pill: PanelContainer = PanelContainer.new()
	sw_pill.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 11, 5, 4, 14))
	top_row.add_child(sw_pill)
	var swh: HBoxContainer = HBoxContainer.new()
	swh.add_theme_constant_override("separation", 2)
	sw_pill.add_child(swh)

	_btn_city = UiWidgets.make_icon_button("地图", "estate")
	_btn_city.add_theme_font_size_override("font_size", 12)
	_btn_city.add_theme_constant_override("h_separation", 4)
	_btn_city.tooltip_text = "中关村 3D 实景大地图：旋转缩放、选址入驻与地标管理 (1 / Tab)"
	_btn_city.pressed.connect(func() -> void:
		if _panels.visible:
			_panels.close_panel()
		_switch_main_view("city")
	)
	swh.add_child(_btn_city)

	_btn_office = UiWidgets.make_icon_button("公司", "dashboard")
	_btn_office.add_theme_font_size_override("font_size", 12)
	_btn_office.add_theme_constant_override("h_separation", 4)
	_btn_office.tooltip_text = "公司总部实景：点击员工头像一对一交谈派任务 (2 / Tab)"
	_btn_office.pressed.connect(func() -> void:
		if _panels.visible:
			_panels.close_panel()
		_switch_main_view("office")
	)
	swh.add_child(_btn_office)

	_btn_market = UiWidgets.make_icon_button("卖场·代理", "market")
	_btn_market.add_theme_font_size_override("font_size", 12)
	_btn_market.add_theme_constant_override("h_separation", 4)
	_btn_market.tooltip_text = "中关村卖场与代理签约大厅：签约时代代理产品、在售货架、广宣与招标大单 (快捷键 3)"
	_dot_market = UiWidgets.attach_hud_badge_dot(_btn_market, ThemeFactory.COL_RED)
	_btn_market.pressed.connect(func() -> void: _open_ui_panel("market"))
	swh.add_child(_btn_market)

	_btn_research = UiWidgets.make_icon_button("研发中心", "research")
	_btn_research.add_theme_font_size_override("font_size", 12)
	_btn_research.add_theme_constant_override("h_separation", 4)
	_btn_research.tooltip_text = "自研产品研发中心：三档预算、优先项目、专利授权与三维权重工坊 (4)"
	_btn_research.pressed.connect(func() -> void: _open_ui_panel("research"))
	swh.add_child(_btn_research)

	_btn_factory = UiWidgets.make_icon_button("工厂", "factory")
	_btn_factory.add_theme_font_size_override("font_size", 12)
	_btn_factory.add_theme_constant_override("h_separation", 4)
	_btn_factory.tooltip_text = "生产工厂：自有硬件低成本量产与承接中关村 OEM 硬件代工赚钱 (5)"
	_btn_factory.pressed.connect(func() -> void: _open_ui_panel("factory"))
	swh.add_child(_btn_factory)

	# 浮岛 3（右上）：纯享观景 + 系统设置（保证 1280px 后期全功能解锁也绝不挤出顶栏）
	var sys_island: PanelContainer = PanelContainer.new()
	sys_island.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 11, 6, 4, 14))
	top_row.add_child(sys_island)
	var sys_hb: HBoxContainer = HBoxContainer.new()
	sys_hb.add_theme_constant_override("separation", 3)
	sys_island.add_child(sys_hb)

	_btn_hide_ui = Button.new()
	_btn_hide_ui.text = "观景"
	_btn_hide_ui.tooltip_text = "隐藏全部 HUD 纯享 3D 中关村城景（快捷键 H）"
	_btn_hide_ui.custom_minimum_size = Vector2(40, 26)
	_btn_hide_ui.add_theme_font_size_override("font_size", 11)
	ThemeFactory.style_hud_pill_tab(_btn_hide_ui, false)
	_btn_hide_ui.pressed.connect(func() -> void: _set_diorama_mode(true))
	sys_hb.add_child(_btn_hide_ui)

	var b_set: Button = UiWidgets.make_icon_button("", "settings")
	b_set.tooltip_text = "系统设置：存档/读档 (F5)、音乐音量、全屏与退出"
	b_set.custom_minimum_size = Vector2(30, 26)
	ThemeFactory.style_hud_pill_tab(b_set, false)
	b_set.pressed.connect(func() -> void: _open_ui_panel("settings"))
	sys_hb.add_child(b_set)

	# 3. 左上角紧凑型 PC 战略任务追踪卡（不占侧栏，随引导完成自动退场）
	_guide_wrap = VBoxContainer.new()
	_guide_wrap.anchor_left = 0.0
	_guide_wrap.anchor_right = 0.0
	_guide_wrap.anchor_top = 0.0
	_guide_wrap.anchor_bottom = 0.0
	_guide_wrap.offset_left = 14
	_guide_wrap.offset_right = 434
	_guide_wrap.offset_top = 74
	_guide_wrap.offset_bottom = 176
	_guide_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(_guide_wrap)

	_guide_card = PanelContainer.new()
	_guide_card.custom_minimum_size = Vector2(416, 0)
	_guide_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var gc_sb: StyleBoxFlat = ThemeFactory.make_box(Color(0.102, 0.125, 0.118, 0.96), ThemeFactory.COL_HUD_GOLD_BORDER, 9, 1, 11, 6, 12)
	gc_sb.border_width_left = 3
	_guide_card.add_theme_stylebox_override("panel", gc_sb)
	_guide_wrap.add_child(_guide_card)

	_guide_box = VBoxContainer.new()
	_guide_box.add_theme_constant_override("separation", 4)
	_guide_card.add_child(_guide_box)


func _build_map_overlays() -> void:
	# 4. 右下角紧凑 3D 缩放与罗盘微条（紧贴回合舱正上方，照顾触控板用户，开抽屉或切办公视图时自动隐藏）
	var zoom_island: PanelContainer = PanelContainer.new()
	_zoom_pod = zoom_island
	zoom_island.anchor_left = 1.0
	zoom_island.anchor_right = 1.0
	zoom_island.anchor_top = 1.0
	zoom_island.anchor_bottom = 1.0
	zoom_island.offset_left = -48
	zoom_island.offset_right = -14
	zoom_island.offset_top = -242
	zoom_island.offset_bottom = -68
	zoom_island.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 9, 4, 5, 12))
	_game_layer.add_child(zoom_island)
	var zvb: VBoxContainer = VBoxContainer.new()
	zvb.add_theme_constant_override("separation", 4)
	zvb.alignment = BoxContainer.ALIGNMENT_CENTER
	zoom_island.add_child(zvb)
	for zspec in [
		{"k": "in", "t": "+", "sz": 14, "tip": "放大 3D 视野（滚轮上滚）"},
		{"k": "out", "t": "−", "sz": 14, "tip": "缩小 3D 视野（滚轮下滚）"},
		{"k": "street", "t": "街", "sz": 12, "tip": "低角度街景特写：近看公交候车亭、骑行流与运河行人"},
		{"k": "hq", "t": "⌂", "sz": 14, "tip": "镜头飞向我方公司总部"},
		{"k": "rst", "t": "↻", "sz": 14, "tip": "重置全景正北视角"},
	]:
		var zb: Button = Button.new()
		zb.text = String(zspec["t"])
		zb.tooltip_text = String(zspec["tip"])
		zb.custom_minimum_size = Vector2(26, 28)
		zb.add_theme_font_size_override("font_size", int(zspec["sz"]))
		zb.add_theme_font_override("font", ThemeFactory.get_bold_font())
		ThemeFactory.style_hud_pill_tab(zb, false)
		var zk: String = String(zspec["k"])
		zb.pressed.connect(func() -> void: _on_zoom_pod_action(zk))
		zvb.add_child(zb)

	# 4a-2. 左下角活城脉搏微胶囊（参考千人小镇实时居民/车流指示，点击直切低角度街景）
	_city_pulse_pill = PanelContainer.new()
	_city_pulse_pill.anchor_left = 0.0
	_city_pulse_pill.anchor_right = 0.0
	_city_pulse_pill.anchor_top = 1.0
	_city_pulse_pill.anchor_bottom = 1.0
	_city_pulse_pill.offset_left = 14
	_city_pulse_pill.offset_right = 204
	_city_pulse_pill.offset_top = -44
	_city_pulse_pill.offset_bottom = -14
	_city_pulse_pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_city_pulse_pill.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 9, 9, 4, 10))
	_city_pulse_pill.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_on_zoom_pod_action("street")
	)
	_game_layer.add_child(_city_pulse_pill)
	_lbl_city_pulse = UiWidgets.make_label("实况 · 32车 · 96人", 11, ThemeFactory.COL_HUD_TEXT, true)
	_lbl_city_pulse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_city_pulse.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_city_pulse_pill.add_child(_lbl_city_pulse)

	# 4b. 右上角精简 3D 沙盘图层筛选浮条（一键高亮全部可拍空地 / 我方据点 / 友商版图，零遮挡）
	_map_filter_bar = PanelContainer.new()
	_map_filter_bar.anchor_left = 1.0
	_map_filter_bar.anchor_right = 1.0
	_map_filter_bar.anchor_top = 0.0
	_map_filter_bar.anchor_bottom = 0.0
	_map_filter_bar.offset_left = -336
	_map_filter_bar.offset_right = -14
	_map_filter_bar.offset_top = 64
	_map_filter_bar.offset_bottom = 96
	_map_filter_bar.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 9, 5, 3, 10))
	_game_layer.add_child(_map_filter_bar)
	var fhb: HBoxContainer = HBoxContainer.new()
	fhb.add_theme_constant_override("separation", 4)
	fhb.alignment = BoxContainer.ALIGNMENT_CENTER
	_map_filter_bar.add_child(fhb)
	_map_filter_btns.clear()
	for fspec in [
		{"k": "all", "t": "全部", "tip": "显示完整中关村 3D 沙盘"},
		{"k": "vacant", "t": "待拍空地", "tip": "一键高亮地图上全部可拍购自建的储备空地"},
		{"k": "own", "t": "我方", "tip": "高亮我方已入驻或已拍下的地块"},
		{"k": "rival", "t": "友商", "tip": "高亮中关村友商企业总部版图"},
	]:
		var fb: Button = Button.new()
		var fk: String = String(fspec["k"])
		fb.text = String(fspec["t"])
		fb.tooltip_text = String(fspec["tip"])
		fb.custom_minimum_size = Vector2(0, 24)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.add_theme_font_size_override("font_size", 11)
		fb.add_theme_font_override("font", ThemeFactory.get_bold_font())
		ThemeFactory.style_hud_pill_tab(fb, fk == "all")
		fb.pressed.connect(func() -> void: _on_map_filter_clicked(fk))
		fhb.add_child(fb)
		_map_filter_btns[fk] = fb

	# 4c. 右上角地图直达「公司广告投放」浮钮 + 实时 3D 联动投放浮卡（点选即在地图上立刻点亮广告牌/巨幕/金拱/飞艇）
	_map_ad_btn_wrap = PanelContainer.new()
	_map_ad_btn_wrap.anchor_left = 1.0
	_map_ad_btn_wrap.anchor_right = 1.0
	_map_ad_btn_wrap.anchor_top = 0.0
	_map_ad_btn_wrap.anchor_bottom = 0.0
	_map_ad_btn_wrap.offset_left = -216
	_map_ad_btn_wrap.offset_right = -14
	_map_ad_btn_wrap.offset_top = 102
	_map_ad_btn_wrap.offset_bottom = 136
	_map_ad_btn_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(true, 9, 4, 3, 10))
	_game_layer.add_child(_map_ad_btn_wrap)
	_map_ad_btn = Button.new()
	_map_ad_btn.text = "公司广告投放"
	_map_ad_btn.tooltip_text = "在中关村 3D 地图上直接投放公司级全城品牌广告（灯箱 / 电子城巨幕 / 广告飞艇）"
	_map_ad_btn.custom_minimum_size = Vector2(0, 26)
	_map_ad_btn.add_theme_font_size_override("font_size", 12)
	_map_ad_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_hud_pill_tab(_map_ad_btn, false)
	_map_ad_btn.pressed.connect(func() -> void: _toggle_map_ad_popover())
	_map_ad_btn_wrap.add_child(_map_ad_btn)

	_map_ad_popover = PanelContainer.new()
	_map_ad_popover.visible = false
	_map_ad_popover.anchor_left = 1.0
	_map_ad_popover.anchor_right = 1.0
	_map_ad_popover.anchor_top = 0.0
	_map_ad_popover.anchor_bottom = 0.0
	_map_ad_popover.offset_left = -364
	_map_ad_popover.offset_right = -14
	_map_ad_popover.offset_top = 142
	_map_ad_popover.offset_bottom = 446
	var mad_sb: StyleBoxFlat = ThemeFactory.make_box(Color(0.086, 0.116, 0.106, 0.96), ThemeFactory.COL_HUD_GOLD_BORDER, 11, 1, 12, 10, 14)
	mad_sb.border_width_top = 2
	_map_ad_popover.add_theme_stylebox_override("panel", mad_sb)
	_game_layer.add_child(_map_ad_popover)
	var mad_v: VBoxContainer = VBoxContainer.new()
	mad_v.add_theme_constant_override("separation", 7)
	_map_ad_popover.add_child(mad_v)
	var mad_hdr: HBoxContainer = HBoxContainer.new()
	mad_hdr.add_theme_constant_override("separation", 6)
	mad_v.add_child(mad_hdr)
	var mad_t: Label = UiWidgets.make_label("公司级地图广告投放", 14, Color("#FFE7A8"), true)
	mad_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mad_hdr.add_child(mad_t)
	var mad_close: Button = Button.new()
	mad_close.text = "×"
	mad_close.custom_minimum_size = Vector2(26, 24)
	ThemeFactory.style_hud_pill_tab(mad_close, false)
	mad_close.pressed.connect(func() -> void: _toggle_map_ad_popover(false))
	mad_hdr.add_child(mad_close)

	_map_ad_status_lbl = UiWidgets.make_label("", 11, ThemeFactory.COL_HUD_MUTED)
	_map_ad_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mad_v.add_child(_map_ad_status_lbl)

	var sl_row: HBoxContainer = HBoxContainer.new()
	sl_row.add_theme_constant_override("separation", 6)
	mad_v.add_child(sl_row)
	_map_ad_slogan_edit = LineEdit.new()
	_map_ad_slogan_edit.placeholder_text = "地图广告标语（留空显示公司名）"
	_map_ad_slogan_edit.max_length = 16
	_map_ad_slogan_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_ad_slogan_edit.custom_minimum_size = Vector2(0, 28)
	_map_ad_slogan_edit.add_theme_font_size_override("font_size", 12)
	_map_ad_slogan_edit.add_theme_color_override("font_color", ThemeFactory.COL_HUD_TEXT)
	_map_ad_slogan_edit.add_theme_color_override("font_placeholder_color", ThemeFactory.COL_HUD_MUTED)
	_map_ad_slogan_edit.add_theme_color_override("caret_color", Color("#FFE294"))
	_map_ad_slogan_edit.add_theme_stylebox_override("normal", ThemeFactory.make_box(Color(0.055, 0.082, 0.074, 0.95), ThemeFactory.COL_HUD_BORDER, 6, 1, 8, 4))
	_map_ad_slogan_edit.add_theme_stylebox_override("focus", ThemeFactory.make_box(Color(0.068, 0.100, 0.090, 0.98), ThemeFactory.COL_HUD_GOLD_BORDER, 6, 1, 8, 4))
	_map_ad_slogan_edit.text_submitted.connect(func(_t: String) -> void: _on_apply_company_ad_slogan())
	sl_row.add_child(_map_ad_slogan_edit)
	var sl_btn: Button = Button.new()
	sl_btn.text = "设标语"
	sl_btn.custom_minimum_size = Vector2(62, 28)
	sl_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.style_hud_button(sl_btn, ThemeFactory.COL_GOLD, 6, 6, 4)
	sl_btn.pressed.connect(_on_apply_company_ad_slogan)
	sl_row.add_child(sl_btn)

	_map_ad_tier_btns.clear()
	for ti_co in range(4):
		var tb_co: Button = Button.new()
		tb_co.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb_co.custom_minimum_size = Vector2(0, 34)
		tb_co.add_theme_font_size_override("font_size", 11)
		var tier_cap: int = ti_co
		tb_co.pressed.connect(func() -> void: _on_pick_company_ad_tier(tier_cap))
		mad_v.add_child(tb_co)
		_map_ad_tier_btns.append(tb_co)

	var mad_ft: HBoxContainer = HBoxContainer.new()
	mad_ft.add_theme_constant_override("separation", 6)
	mad_v.add_child(mad_ft)
	var b_focus_ad: Button = Button.new()
	b_focus_ad.text = "定位广告区"
	b_focus_ad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_focus_ad.custom_minimum_size = Vector2(0, 28)
	b_focus_ad.add_theme_font_size_override("font_size", 11)
	ThemeFactory.style_hud_button(b_focus_ad, ThemeFactory.COL_GOLD, 6, 6, 4)
	b_focus_ad.pressed.connect(func() -> void:
		if _city_view != null:
			_city_view.focus_ad_showcase()
	)
	mad_ft.add_child(b_focus_ad)
	var b_go_mkt: Button = Button.new()
	b_go_mkt.text = "单品广宣（去卖场）"
	b_go_mkt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_go_mkt.custom_minimum_size = Vector2(0, 28)
	b_go_mkt.add_theme_font_size_override("font_size", 11)
	ThemeFactory.style_hud_button(b_go_mkt, ThemeFactory.COL_PRIMARY, 6, 6, 4)
	b_go_mkt.pressed.connect(func() -> void:
		_toggle_map_ad_popover(false)
		_open_ui_panel("market")
	)
	mad_ft.add_child(b_go_mkt)

	_city_view.set_hud_occluder_controls([_guide_card, _zoom_pod, _city_pulse_pill, _map_filter_bar, _map_ad_btn_wrap, _map_ad_popover])


func _build_bottom_dock_and_turn_pod() -> void:
	# 5. 底部居中悬浮经营功能指挥坞（标准 PC 大亨底栏 · 三段业务分组）
	var dock_center: CenterContainer = CenterContainer.new()
	_dock_center = dock_center
	dock_center.anchor_left = 0.0
	dock_center.anchor_right = 1.0
	dock_center.anchor_top = 1.0
	dock_center.anchor_bottom = 1.0
	dock_center.offset_left = 14
	dock_center.offset_right = -212
	dock_center.offset_top = -56
	dock_center.offset_bottom = -10
	dock_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(dock_center)

	var dock: PanelContainer = PanelContainer.new()
	dock.size_flags_vertical = Control.SIZE_SHRINK_END
	dock.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 12, 8, 5, 16))
	dock_center.add_child(dock)

	var dhb: HBoxContainer = HBoxContainer.new()
	dhb.add_theme_constant_override("separation", 5)
	dock.add_child(dhb)

	var b_est: Button = UiWidgets.make_icon_button("地标房产", "estate", 82)
	b_est.add_theme_font_size_override("font_size", 12)
	b_est.tooltip_text = "中关村 14 座地标大厦 + 8 块可拍购储备空地（囤地升值与自建大楼）"
	ThemeFactory.style_hud_button(b_est, ThemeFactory.COL_PRIMARY, 6, 8, 5)
	b_est.pressed.connect(func() -> void: _open_ui_panel("estate"))
	dhb.add_child(b_est)

	_btn_talent = UiWidgets.make_icon_button("人才招聘", "talent", 86)
	_btn_talent.add_theme_font_size_override("font_size", 12)
	_btn_talent.tooltip_text = "团队管理、海淀招聘会与传奇名将招募/互动 (快捷键 T)"
	ThemeFactory.style_hud_button(_btn_talent, ThemeFactory.COL_PRIMARY, 6, 8, 5)
	_dot_talent = UiWidgets.attach_hud_badge_dot(_btn_talent, ThemeFactory.COL_AMBER)
	_btn_talent.pressed.connect(func() -> void: _open_ui_panel("talent"))
	dhb.add_child(_btn_talent)

	var d_sep1: ColorRect = ColorRect.new()
	d_sep1.color = ThemeFactory.COL_HUD_BORDER
	d_sep1.custom_minimum_size = Vector2(1, 20)
	d_sep1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dhb.add_child(d_sep1)

	_btn_stocks = UiWidgets.make_icon_button("银行信贷", "finance", 82)
	_btn_stocks.add_theme_font_size_override("font_size", 12)
	_btn_stocks.tooltip_text = "科技股交易、银行信贷与敲钟 IPO (快捷键 B)"
	ThemeFactory.style_hud_button(_btn_stocks, ThemeFactory.COL_PRIMARY, 6, 8, 5)
	_btn_stocks.pressed.connect(func() -> void: _open_ui_panel("stocks"))
	dhb.add_child(_btn_stocks)

	_btn_rivalry = UiWidgets.make_icon_button("商战外交", "projects", 82)
	_btn_rivalry.add_theme_font_size_override("font_size", 12)
	_btn_rivalry.tooltip_text = "商业情报、海淀法院诉讼与友商掌门谈判 (快捷键 V)"
	ThemeFactory.style_hud_button(_btn_rivalry, ThemeFactory.COL_PRIMARY, 6, 8, 5)
	_dot_rivalry = UiWidgets.attach_hud_badge_dot(_btn_rivalry, ThemeFactory.COL_RED)
	_btn_rivalry.pressed.connect(func() -> void: _open_ui_panel("rivalry"))
	dhb.add_child(_btn_rivalry)

	var d_sep2: ColorRect = ColorRect.new()
	d_sep2.color = ThemeFactory.COL_HUD_BORDER
	d_sep2.custom_minimum_size = Vector2(1, 20)
	d_sep2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dhb.add_child(d_sep2)

	_btn_newspaper = UiWidgets.make_icon_button("中关村商报", "news", 90)
	_btn_newspaper.add_theme_font_size_override("font_size", 12)
	_btn_newspaper.tooltip_text = "每月《中关村商报》头条、热销榜与股市龙虎榜 (快捷键 N)"
	ThemeFactory.style_hud_button(_btn_newspaper, ThemeFactory.COL_PRIMARY, 6, 8, 5)
	_dot_newspaper = UiWidgets.attach_hud_badge_dot(_btn_newspaper, ThemeFactory.COL_RED)
	_btn_newspaper.pressed.connect(func() -> void: _open_ui_panel("newspaper"))
	dhb.add_child(_btn_newspaper)

	var b_rep: Button = UiWidgets.make_icon_button("总裁看板", "report", 82)
	b_rep.add_theme_font_size_override("font_size", 12)
	b_rep.tooltip_text = "现金流趋势图、全村财富榜、公司编年史与成就 (快捷键 R)"
	ThemeFactory.style_hud_button(b_rep, ThemeFactory.COL_PRIMARY, 6, 8, 5)
	b_rep.pressed.connect(func() -> void: _open_ui_panel("report"))
	dhb.add_child(b_rep)

	# 6. 右下角锚定回合推进控制舱（策略模拟游戏黄金肌肉记忆位）
	var turn_pod: PanelContainer = PanelContainer.new()
	_turn_pod = turn_pod
	turn_pod.anchor_left = 1.0
	turn_pod.anchor_right = 1.0
	turn_pod.anchor_top = 1.0
	turn_pod.anchor_bottom = 1.0
	turn_pod.offset_left = -200
	turn_pod.offset_right = -14
	turn_pod.offset_top = -58
	turn_pod.offset_bottom = -10
	turn_pod.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(true, 12, 6, 5, 16))
	_game_layer.add_child(turn_pod)

	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 5)
	turn_pod.add_child(thb)

	var b_adv: Button = UiWidgets.make_icon_button("下一月", "advance", 114.0)
	_btn_advance_month = b_adv
	b_adv.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_adv.custom_minimum_size = Vector2(114, 36)
	b_adv.add_theme_font_size_override("font_size", 14)
	b_adv.add_theme_font_override("font", ThemeFactory.get_bold_font())
	b_adv.focus_mode = Control.FOCUS_NONE
	b_adv.tooltip_text = "推进下 1 个经营月度 (快捷键 Space)"
	b_adv.add_theme_stylebox_override("normal", ThemeFactory.make_bevel_box(Color("#D49B38"), Color("#F2CE82"), 7, 3, 10, 4, 3))
	b_adv.add_theme_stylebox_override("hover", ThemeFactory.make_bevel_box(Color("#E3AE4C"), Color("#FFF0C4"), 7, 3, 10, 4, 5))
	b_adv.add_theme_stylebox_override("pressed", ThemeFactory.make_box(Color("#B88228"), Color("#D49B38"), 7, 1, 10, 4, 0))
	b_adv.add_theme_color_override("font_color", Color("#17201C"))
	b_adv.add_theme_color_override("font_hover_color", Color("#101714"))
	b_adv.add_theme_color_override("font_pressed_color", Color("#17201C"))
	b_adv.add_theme_color_override("icon_normal_color", Color.WHITE)
	b_adv.add_theme_color_override("icon_hover_color", Color(1.10, 1.10, 1.10, 1.0))
	b_adv.pressed.connect(_on_advance_month)
	thb.add_child(b_adv)

	var b_qtr: Button = Button.new()
	b_qtr.text = "+3月"
	b_qtr.focus_mode = Control.FOCUS_NONE
	b_qtr.custom_minimum_size = Vector2(54, 36)
	b_qtr.add_theme_font_size_override("font_size", 12)
	b_qtr.add_theme_font_override("font", ThemeFactory.get_bold_font())
	b_qtr.tooltip_text = "智能连推 1 季度（遇时代抉择/NPC 汇报/新品上市自动暂停，Shift+Space）"
	ThemeFactory.style_hud_button(b_qtr, ThemeFactory.COL_GOLD_LIGHT, 7, 6, 5)
	b_qtr.add_theme_color_override("font_color", Color("#F3D084"))
	UiWidgets.attach_button_juice(b_qtr)
	b_qtr.pressed.connect(_on_advance_quarter)
	thb.add_child(b_qtr)

	# 纯享观景模式退出浮钮（按 H 隐藏全部界面后右下浮现）
	_diorama_exit_btn = Button.new()
	_diorama_exit_btn.text = "退出观景 (H)"
	_diorama_exit_btn.visible = false
	_diorama_exit_btn.anchor_left = 1.0
	_diorama_exit_btn.anchor_right = 1.0
	_diorama_exit_btn.anchor_top = 1.0
	_diorama_exit_btn.anchor_bottom = 1.0
	_diorama_exit_btn.offset_left = -124
	_diorama_exit_btn.offset_right = -16
	_diorama_exit_btn.offset_top = -48
	_diorama_exit_btn.offset_bottom = -14
	_diorama_exit_btn.add_theme_font_size_override("font_size", 12)
	_diorama_exit_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_hud_button(_diorama_exit_btn, ThemeFactory.COL_GOLD, 8, 10, 5)
	_diorama_exit_btn.pressed.connect(func() -> void: _set_diorama_mode(false))
	_game_layer.add_child(_diorama_exit_btn)


func _build_modal_panels_layer() -> void:
	# 弹窗与抽屉管理层放在独立高优先级 CanvasLayer
	var modal_layer: CanvasLayer = CanvasLayer.new()
	modal_layer.layer = 10
	add_child(modal_layer)
	_panels = GamePanels.new()
	_panels.theme = theme
	_panels.audio = _audio
	_panels.state_changed.connect(func(msg: String) -> void:
		_sync_all_views()
		_check_major_celebrations()
		if not msg.is_empty():
			_show_toast(msg)
	)
	_panels.sfx_requested.connect(func(sk: String) -> void: _audio.play_sfx(sk))
	_panels.settings_changed.connect(func() -> void:
		if _city_view != null and _audio != null:
			_city_view.set_sky_mode(_audio.sky_mode)
			_city_view.set_graphics_quality(_audio.graphics_quality)
	)
	_panels.save_slot_requested.connect(_on_save_slot)
	_panels.load_slot_requested.connect(_on_load_slot)
	_panels.replay_intro_requested.connect(_show_intro_scroll)
	_panels.quit_app_requested.connect(func() -> void:
		_autosave_before_exit()
		get_tree().quit()
	)
	_panels.restart_requested.connect(func() -> void:
		_autosave_before_exit()
		_notice_queue.clear()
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
	_panels.map_view_requested.connect(func(hint_msg: String) -> void:
		_panels.close_panel(true)
		_switch_main_view("city")
		if hint_msg == "ad_showcase":
			_city_view.refresh_3d_buildings()
			_city_view.focus_ad_showcase()
			var ad_s: Dictionary = MarketSim.active_ad_summary(state)
			if int(ad_s["active_count"]) > 0 or bool(ad_s["has_expo"]):
				_show_toast("已定位中关村广告曝光区（%s），点击地图广告横幅可随时调整广宣！" % (String(ad_s["featured_name"]) if not String(ad_s["featured_name"]).is_empty() else "展销订货会"))
			else:
				_show_toast("已定位硅街电子城与运河核心广告位，在卖场开启产品广宣即可即时点亮！")
		elif not hint_msg.is_empty():
			_show_toast(hint_msg)
	)
	_panels.product_launched_in_ui.connect(func(prod_dict: Dictionary, early_ship: bool) -> void:
		var pl_payload: Dictionary = {
			"type": "research_completed",
			"product_id": int(prod_dict.get("id", -1)),
			"product_name": String(prod_dict.get("name", "自研新品")),
			"category_id": int(prod_dict.get("category_id", 0)),
			"version": int(prod_dict.get("version", 1)),
			"weighted_score": int(prod_dict.get("weighted_score", 70)),
			"lead_name": String(prod_dict.get("lead_name", "")),
			"acquired_from": String(prod_dict.get("acquired_from", "")),
			"early_ship": early_ship,
			"product": prod_dict.duplicate(true),
		}
		_panels.open_notice_panel("product_launch", pl_payload, _notice_queue.size())
	)
	_panels.ipo_completed_in_ui.connect(func(raised_cash: int) -> void:
		var ipo_payload: Dictionary = {
			"date": state.date_string() if state != null else "",
			"items": [{
				"type": "ipo_completed",
				"severity": "gold",
				"category_tag": "敲钟上市",
				"title": "恭喜！%s 成功登陆科创板 IPO" % (state.company_name if state != null else "本公司"),
				"text": "股票代码 ZGC8888 正式挂牌交易，募集发展资金 %s，公司声望 +15，迈入资本领航时代！" % ThemeFactory.fmt_money(raised_cash),
				"action_label": "查看科创股市 →",
				"action_panel": "stocks",
				"action_arg": -1,
			}],
		}
		_panels.open_notice_panel("important_notice", ipo_payload, _notice_queue.size())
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
		_drain_notice_queue()
	)
	modal_layer.add_child(_panels)
	_panels.panel_opened.connect(func(opened_pid: String) -> void:
		_sync_panel_overlay_state()
		_refresh_hub_pills()
		if opened_pid == "ending":
			_record_hof_if_eligible()
	)
	_panels.visibility_changed.connect(_sync_panel_overlay_state)


func _on_zoom_pod_action(action: String) -> void:
	if _city_view == null:
		return
	match action:
		"in":
			_city_view.zoom_in_3d()
		"out":
			_city_view.zoom_out_3d()
		"street":
			_city_view.set_camera_preset("street", true)
		"hq":
			_city_view.focus_story_lens("hq", true)
		_:
			_city_view.reset_north_3d()


func _on_map_filter_clicked(fkey: String) -> void:
	if _city_view == null:
		return
	_audio.play_sfx("click")
	_city_view.set_map_filter(fkey)
	_refresh_map_filter_bar()


func _refresh_map_filter_bar() -> void:
	if _map_filter_btns.is_empty():
		return
	var vac_cnt: int = 0
	if data != null and state != null:
		for lm in data.landmarks:
			if EstateSim.is_vacant_plot(lm) and EstateSim.is_landmark_open(lm, state.year) and EstateSim.get_site_by_landmark(state, int(lm["id"])).is_empty():
				vac_cnt += 1
	var cur_f: String = _city_view.active_filter if _city_view != null else "all"
	for fk in _map_filter_btns.keys():
		var fb: Button = _map_filter_btns[fk] as Button
		if fb == null:
			continue
		if String(fk) == "vacant":
			fb.text = "待拍空地(%d)" % vac_cnt if vac_cnt > 0 else "待拍空地"
		ThemeFactory.style_hud_pill_tab(fb, String(fk) == cur_f)


func _sync_map_overlay_visibility() -> void:
	var is_lm_drawer: bool = _panels != null and _panels.visible and String(_panels.get("_current_panel")) == "landmark"
	var show_map_tools: bool = (active_view == "city") and (not _diorama_mode) and (not is_lm_drawer)
	if _btn_hide_ui != null:
		_btn_hide_ui.visible = (active_view == "city")
	if _zoom_pod != null:
		_zoom_pod.visible = show_map_tools
	if _city_pulse_pill != null:
		_city_pulse_pill.visible = show_map_tools
	if _map_filter_bar != null:
		_map_filter_bar.visible = show_map_tools
	if _map_ad_btn_wrap != null:
		_map_ad_btn_wrap.visible = show_map_tools
	if _map_ad_popover != null and not show_map_tools:
		_map_ad_popover.visible = false


func _toggle_map_ad_popover(force_state: Variant = null) -> void:
	if _map_ad_popover == null:
		return
	var next_vis: bool = (not _map_ad_popover.visible) if force_state == null else bool(force_state)
	_map_ad_popover.visible = next_vis
	if next_vis:
		_refresh_map_ad_ui()
		if _map_ad_slogan_edit != null and state != null:
			_map_ad_slogan_edit.text = state.company_ad_slogan
	if _city_view != null:
		_city_view.call("_mark_labels_dirty")


func _on_apply_company_ad_slogan() -> void:
	if state == null or _map_ad_slogan_edit == null:
		return
	state.company_ad_slogan = _map_ad_slogan_edit.text.strip_edges().left(16)
	_audio.play_sfx("click")
	_sync_all_views()
	_show_toast("地图品牌广告标语已更新：%s" % (state.company_ad_slogan if not state.company_ad_slogan.is_empty() else "（默认公司名）"))


func _on_pick_company_ad_tier(tier: int) -> void:
	if state == null:
		return
	var sl_txt: Variant = _map_ad_slogan_edit.text if _map_ad_slogan_edit != null else null
	var res: Dictionary = MarketSim.set_company_ad_tier(state, tier, sl_txt)
	_audio.play_sfx("unlock" if (bool(res.get("ok", false)) and tier > 0) else ("click" if bool(res.get("ok", false)) else "warn"))
	_sync_all_views()
	if bool(res.get("ok", false)) and tier > 0 and _city_view != null:
		_city_view.focus_ad_showcase()
	_show_toast(String(res.get("msg", "")))


func _refresh_map_ad_ui() -> void:
	if state == null:
		return
	var ad_s: Dictionary = MarketSim.active_ad_summary(state)
	var co_t: int = int(ad_s["company_ad_tier"])
	if _map_ad_btn != null:
		if co_t > 0:
			_map_ad_btn.text = "公司广告 · %s" % String(ad_s["company_ad_short"])
			ThemeFactory.style_hud_pill_tab(_map_ad_btn, true)
		else:
			var p_cnt: int = int(ad_s["active_count"])
			_map_ad_btn.text = ("公司广告（单品%d款）" % p_cnt) if p_cnt > 0 else "公司广告投放"
			ThemeFactory.style_hud_pill_tab(_map_ad_btn, false)
	if _map_ad_status_lbl != null:
		if co_t > 0:
			_map_ad_status_lbl.text = "当前：%s（月费 %s · 全线销量 +%d%% · 地图实时可见）" % [
				String(ad_s["company_ad_name"]),
				ThemeFactory.fmt_compact_money(int(ad_s["company_ad_cost"])),
				int(ad_s["company_ad_sales_pct"]),
			]
		else:
			_map_ad_status_lbl.text = "开启公司级全城广告：立即在 3D 地图点亮专属品牌广告位，全线提销量涨声望！"
	for ti in range(_map_ad_tier_btns.size()):
		var b: Button = _map_ad_tier_btns[ti] as Button
		if b == null:
			continue
		var info: Dictionary = MarketSim.company_ad_info(state, ti)
		var c_str: String = ThemeFactory.fmt_compact_money(int(info["cost"]))
		if ti == 0:
			b.text = "0档 · 停投公司广告（¥0/月）"
		else:
			var pct: int = int(round(float(info["sales_bonus"]) * 100.0))
			var rep_s: String = "声望+0.5/月" if ti == 1 else ("声望+%d/月" % int(info["rep_gain"]))
			b.text = "%d档 · %s（%s/月 · +%d%% · %s）" % [ti, String(info["short"]), c_str, pct, rep_s]
		b.tooltip_text = String(info["spots"])
		if co_t == ti:
			ThemeFactory.style_hud_pill_tab(b, true)
		else:
			ThemeFactory.style_hud_button(b, ThemeFactory.COL_HUD_BORDER, 7, 10, 5)
			b.add_theme_color_override("font_color", Color("#DCE3DC"))


func _set_diorama_mode(on: bool) -> void:
	_diorama_mode = on
	if _top_hud_margin != null:
		_top_hud_margin.visible = not on
	if _dock_center != null:
		_dock_center.visible = not on
	if _turn_pod != null:
		_turn_pod.visible = not on
	if _guide_wrap != null:
		_guide_wrap.visible = not on
	_sync_map_overlay_visibility()
	if _city_view != null:
		_city_view.set_diorama_mode(on)
		_city_view.set_controls_visible(not on)
	if _diorama_exit_btn != null:
		_diorama_exit_btn.visible = on
	if not on and state != null:
		_refresh_guide_card()


func _sync_panel_overlay_state() -> void:
	if _panels == null:
		return
	var is_lm_drawer: bool = _panels.visible and String(_panels.get("_current_panel")) == "landmark"
	if _office_view != null:
		_office_view.set_overlay_dimmed(_panels.visible and not is_lm_drawer)
	if _city_view != null:
		_city_view.set_controls_visible(not is_lm_drawer and not _diorama_mode)
		_city_view.keyboard_nav_enabled = not _panels.visible
		_city_view.set_modal_paused(_panels.visible and not is_lm_drawer)
	_sync_map_overlay_visibility()


func _record_hof_if_eligible() -> void:
	if state == null or data == null or _hof_recorded_for_run or state.hof_recorded:
		return
	# 通关、破产或经营满 1 年主动“功成身退”均可记入历代名人堂，并由 state.hof_recorded 防读档重复入榜
	if state.bankrupt or state.completed_43_years or state.turn_index >= 12:
		_hof_recorded_for_run = true
		state.hof_recorded = true
		var eval_res: Dictionary = ProgressionSim.evaluate_final_score(state, data)
		ProfileStore.record_hall_of_fame_run(state, eval_res)


func _open_ui_panel(pid: String, arg: int = -1) -> void:
	if _diorama_mode:
		_set_diorama_mode(false)
	if _audio != null:
		_audio.play_sfx("click")
	if _toast_panel != null:
		_toast_panel.visible = false
	if _banner_panel != null:
		_banner_panel.visible = false
		_banner_timer = 0.0
	if _guide_card != null:
		_guide_card.visible = false
		if _office_view != null:
			_office_view.set_guide_visible(false)
	_panels.open_panel(pid, arg)
	_refresh_hub_pills()
	if pid == "newspaper":
		if _dot_newspaper != null:
			_dot_newspaper.visible = false
		_notice_queue = _notice_queue.filter(func(q: Variant) -> bool:
			return String((q as Dictionary).get("panel", "")) != "monthly_gazette"
		)


func _refresh_hub_pills() -> void:
	var cur_p: String = String(_panels.get("_current_panel")) if (_panels != null and _panels.visible) else ""
	ThemeFactory.style_hud_pill_tab(_btn_city, cur_p.is_empty() and active_view == "city")
	ThemeFactory.style_hud_pill_tab(_btn_office, cur_p.is_empty() and active_view == "office")
	ThemeFactory.style_hud_pill_tab(_btn_market, cur_p == "market")
	ThemeFactory.style_hud_pill_tab(_btn_research, cur_p == "research")
	ThemeFactory.style_hud_pill_tab(_btn_factory, cur_p == "factory")


func _perform_autosave(rotate_backup: bool = true) -> bool:
	if state == null or state.bankrupt:
		return false
	# 自动化无头测试期间若未显式指定临时路径，不覆写玩家本机真实自动存档
	if DisplayServer.get_name() == "headless" and _autosave_path_override.is_empty():
		return false
	var pri_p: String = _autosave_path_override if not _autosave_path_override.is_empty() else GameState.AUTOSAVE_PATH
	var bak_p: String = _autosave_backup_override if not _autosave_backup_override.is_empty() else GameState.AUTOSAVE_BACKUP_PATH
	var ok: bool = state.save_autosave(pri_p, bak_p, rotate_backup)
	if ok:
		_last_autosave_turn = state.turn_index
	return ok


func _autosave_before_exit() -> void:
	if state == null or state.bankrupt or _game_layer == null or not _game_layer.visible:
		return
	if _audio != null and (not _audio.auto_save_enabled or not _audio.auto_save_on_exit):
		return
	_perform_autosave(state.turn_index != _last_autosave_turn)


func _maybe_autosave() -> bool:
	if state == null or state.bankrupt or _audio == null or not _audio.auto_save_enabled:
		return false
	var iv: int = int(_audio.auto_save_interval_months)
	if iv <= 0 or state.turn_index <= 0:
		return false
	var should_save: bool = false
	if iv == 1:
		should_save = true
	elif iv == 3:
		should_save = (state.turn_index % 3 == 0)
	elif iv == 12:
		should_save = (state.month == 1)
	else:
		should_save = (state.turn_index % iv == 0)
	if not should_save:
		return false
	return _perform_autosave(true)


func _on_save_slot(slot: int) -> void:
	if slot == 0:
		if _perform_autosave(true):
			_audio.play_sfx("cash")
			_panels.refresh()
			_show_toast("已手动刷新自动存档（%s），上一份已滚存为备份。" % state.date_string())
		return
	var path: String = "user://zgc_v2_slot%d.json" % slot
	if state != null and state.save_to_file(path):
		_audio.play_sfx("cash")
		_panels.refresh()
		_show_toast("已保存至本地存档槽 %d（%s）。" % [slot, state.date_string()])


func _on_load_slot(slot: int) -> void:
	var path: String = GameState.AUTOSAVE_PATH if slot == 0 else (GameState.AUTOSAVE_BACKUP_PATH if slot == -1 else ("user://zgc_v2_slot%d.json" % slot))
	var loaded: GameState = GameState.load_from_file(path)
	if loaded == null:
		_audio.play_sfx("alert")
		_show_toast("该存档文件无效或版本不兼容，无法载入。")
		return
	state = loaded
	_reset_session_ui_state()
	_panels.close_panel(true)
	_enter_game()
	_audio.play_sfx("fanfare")
	var label_s: String = "自动存档" if slot == 0 else ("上一轮自动备份" if slot == -1 else ("存档槽 %d" % slot))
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
	_toast_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.984, 0.992, 1.0, 0.97), ThemeFactory.COL_PRIMARY, 4, 1, 18, 8, 8))
	_toast_lbl = UiWidgets.make_label("", 12, ThemeFactory.COL_TEXT, true)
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
	# 弹窗内优先停靠顶部 12px；若超高弹窗（如 784px 挖角谈判）顶缘已贴近顶部，则顺移至底缘悬浮，绝不压盖弹窗标题栏
	var vp_h: float = get_viewport_rect().size.y
	if vp_h < 100.0:
		vp_h = 820.0
	var top_y: float = 12.0 if in_modal else (184.0 if (_banner_panel != null and _banner_panel.visible) else 74.0)
	if in_modal and _panels.get("_modal_card") != null:
		var mc: Control = _panels.get("_modal_card") as Control
		if mc != null and (vp_h - mc.custom_minimum_size.y) * 0.5 < 56.0:
			top_y = vp_h - 52.0
	wrap.offset_top = top_y
	wrap.offset_bottom = top_y + 40.0


func _show_toast(msg: String) -> void:
	if msg.strip_edges().is_empty():
		return
	var in_modal: bool = _panels != null and _panels.visible
	_reposition_toast()
	if not in_modal and _guide_card != null:
		_guide_card.visible = false
		if _office_view != null:
			_office_view.set_guide_visible(false)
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
	_banner_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.984, 0.992, 1.0, 0.97), ThemeFactory.COL_PRIMARY, 4, 2, 22, 10, 10))
	wrap.add_child(_banner_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(vb)

	_banner_title = UiWidgets.make_label("", 14, ThemeFactory.COL_PRIMARY_HOVER, true)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_banner_title)
	_banner_sub = UiWidgets.make_label("", 12, ThemeFactory.COL_TEXT_SUB)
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


func _reset_session_ui_state() -> void:
	_onboarding_done_shown = false
	_onboarding_done_hidden = false
	if _done_card_tween != null and _done_card_tween.is_valid():
		_done_card_tween.kill()
	if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
		_onboarding_done_card.queue_free()
	_onboarding_done_card = null
	_last_autosave_turn = -1
	_notice_queue.clear()
	_guide_first_pulse_done = false
	_hof_recorded_for_run = false
	_sync_celebration_baseline()
	if _diorama_mode:
		_set_diorama_mode(false)
	if _banner_panel != null:
		_banner_panel.visible = false
		_banner_timer = 0.0


func _on_start_new_game() -> void:
	var cname: String = _company_input.text.strip_edges() if _company_input != null else "华德科技公司"
	state = TurnEngine.create_new_game(data, selected_protagonist, cname, Time.get_ticks_msec(), selected_starter_landmark)
	_reset_session_ui_state()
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
	_reset_session_ui_state()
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
	if _audio != null:
		_city_view.set_sky_mode(_audio.sky_mode)
		_city_view.set_graphics_quality(_audio.graphics_quality)
	if state != null:
		PlatformBridge.set_rich_presence("%s · %s" % [state.date_string(), state.company_name])
	_switch_main_view("city")


func _switch_main_view(v: String) -> void:
	active_view = v
	_city_view.clear_floaters()
	_office_view.clear_floaters()
	_city_view.visible = (v == "city")
	_office_view.visible = (v == "office")
	if v == "office" and _office_view.size.x < 10.0 and _city_view.size.x > 10.0:
		_office_view.size = _city_view.size
	_reposition_toast()
	_refresh_hub_pills()
	_sync_map_overlay_visibility()
	var target_ctrl: Control = _city_view if v == "city" else _office_view
	if target_ctrl.has_meta("_view_fade_tw"):
		var prev_vtw: Variant = target_ctrl.get_meta("_view_fade_tw")
		if prev_vtw is Tween and (prev_vtw as Tween).is_valid():
			(prev_vtw as Tween).kill()
	target_ctrl.modulate.a = 0.0
	var tw: Tween = target_ctrl.create_tween()
	target_ctrl.set_meta("_view_fade_tw", tw)
	tw.tween_property(target_ctrl, "modulate:a", 1.0, 0.16)
	_sync_all_views()


func _on_office_staff_reassigned(tid: int, new_room: String) -> void:
	if state == null:
		return
	var res: Dictionary = TalentSim.reassign_room(state, tid, new_room)
	if bool(res.get("ok", false)):
		if _audio != null:
			_audio.play_sfx("click")
		_show_toast(String(res.get("msg", "调岗完成")))
		_sync_all_views()
	else:
		if _audio != null:
			_audio.play_sfx("alert")
		_show_toast(String(res.get("msg", "本月已调岗，下月可再次调整。")))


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
		"city_table":
			_switch_main_view("city")


func _collect_new_achievement_titles() -> PackedStringArray:
	var titles: PackedStringArray = PackedStringArray()
	if state == null or data == null:
		return titles
	var newly: Array[String] = ProfileStore.evaluate_run_achievements(state, data)
	for aid in newly:
		var title_s: String = aid
		for item in ProfileStore.ACHIEVEMENTS:
			if String(item.get("id", "")) == aid:
				title_s = String(item.get("title", aid))
				break
		titles.append(title_s)
	return titles


func _check_new_achievements() -> bool:
	var titles: PackedStringArray = _collect_new_achievement_titles()
	if titles.is_empty():
		return false
	_show_milestone_banner("成就解锁", "已解锁商业成就：%s" % "、".join(titles))
	if _audio != null:
		_audio.play_sfx("unlock")
	return true


func _classify_important_event(ev: Dictionary) -> Dictionary:
	var et: String = String(ev.get("type", ""))
	var item: Dictionary = {
		"type": et,
		"title": String(ev.get("title", "重要通知")),
		"text": String(ev.get("text", "")),
		"severity": "",
		"category_tag": "",
		"action_label": "",
		"action_panel": "",
		"action_arg": -1,
	}
	match et:
		"lawsuit_alert":
			item["severity"] = "danger"
			item["category_tag"] = "法务警报"
			item["action_label"] = "前往商战法务 →"
			item["action_panel"] = "rivalry"
		"spy_hit":
			item["severity"] = "danger"
			item["category_tag"] = "商业窃密"
			item["action_label"] = "开启法务防线 →"
			item["action_panel"] = "rivalry"
		"staff_left":
			item["severity"] = "danger"
			item["category_tag"] = "人才流失"
			item["action_label"] = "前往人才补员 →"
			item["action_panel"] = "talent"
			item["action_arg"] = 1
		"rd_hurdle":
			item["severity"] = "danger"
			item["category_tag"] = "研发预警"
			item["action_label"] = "前往研发除虫 →"
			item["action_panel"] = "research"
			item["action_arg"] = 0
		"piracy_alert":
			item["severity"] = "danger"
			item["category_tag"] = "盗版分流"
			item["action_label"] = "前往加密维权 →"
			item["action_panel"] = "research"
			item["action_arg"] = 1
		"own_product_retired":
			item["severity"] = "danger"
			item["category_tag"] = "产品退市"
			item["action_label"] = "前往研发换代 →"
			item["action_panel"] = "research"
			item["action_arg"] = 0
		"agency_expired", "agency_retired":
			item["severity"] = "danger"
			item["category_tag"] = "代理变动"
			item["action_label"] = "前往卖场补签 →"
			item["action_panel"] = "market"
			item["action_arg"] = 2
		"rent_reindex":
			item["severity"] = "danger"
			item["category_tag"] = "租金重估"
			item["action_label"] = "查看地产总览 →"
			item["action_panel"] = "estate"
		"annual_award":
			item["severity"] = "gold"
			item["category_tag"] = "峰会大奖"
			item["action_label"] = "查看荣誉陈列 →"
			item["action_panel"] = "report"
		"milestone_reached":
			item["severity"] = "gold"
			item["category_tag"] = "创业里程碑"
			item["action_label"] = "查看总裁驾驶舱 →"
			item["action_panel"] = "report"
		"feature_unlocked":
			item["severity"] = "gold"
			item["category_tag"] = "新系统解锁"
			var feat_k: String = String(ev.get("feature", ""))
			match feat_k:
				"research":
					item["action_label"] = "进入研发中心 →"
					item["action_panel"] = "research"
					item["action_arg"] = 0
				"factory":
					item["action_label"] = "进入生产工厂 →"
					item["action_panel"] = "factory"
				"rivalry", "espionage_law":
					item["action_label"] = "进入商战法务 →"
					item["action_panel"] = "rivalry"
				"stock_market", "ipo":
					item["action_label"] = "进入科创股市 →"
					item["action_panel"] = "stocks"
				_:
					item["action_label"] = "查看总裁驾驶舱 →"
					item["action_panel"] = "report"
		"spy_blocked":
			item["severity"] = "gold"
			item["category_tag"] = "拦截窃密"
			item["action_label"] = "查看商战法务 →"
			item["action_panel"] = "rivalry"
		"staff_retired":
			item["severity"] = "gold"
			item["category_tag"] = "功勋荣退"
			item["action_label"] = "查看核心团队 →"
			item["action_panel"] = "talent"
			item["action_arg"] = 0
		"landmark_opened":
			item["severity"] = "info"
			item["category_tag"] = "新地标竣工"
			item["action_label"] = "前往地图查看 →"
			item["action_panel"] = "__map__"
		"district_hotspot":
			item["severity"] = "info"
			item["category_tag"] = "商圈红利"
			item["action_label"] = "查看地产布局 →"
			item["action_panel"] = "estate"
		"category_unlocked":
			item["severity"] = "info"
			item["category_tag"] = "新研发赛道"
			item["action_label"] = "前往研发立项 →"
			item["action_panel"] = "research"
			item["action_arg"] = 0
		"stock_ipo":
			item["severity"] = "info"
			item["category_tag"] = "新股上市"
			item["action_label"] = "前往科创股市 →"
			item["action_panel"] = "stocks"
		_:
			return {}
	return item


func _enqueue_turn_notices(events: Array, ach_titles: PackedStringArray = PackedStringArray()) -> bool:
	var added: bool = false
	var pop_all: bool = (_audio == null or _audio.popup_notice_mode == "all")
	var danger_items: Array = []
	var gold_items: Array = []
	var info_items: Array = []
	var merged_cat_texts: PackedStringArray = PackedStringArray()
	var merged_lm_texts: PackedStringArray = PackedStringArray()

	for raw_ev in events:
		var ev: Dictionary = raw_ev as Dictionary
		var et: String = String(ev.get("type", ""))
		if et == "research_completed":
			_notice_queue.append({
				"panel": "product_launch",
				"payload": ev.duplicate(true),
				"sfx": "fanfare",
			})
			added = true
			continue
		if not pop_all:
			continue
		if et == "category_unlocked":
			merged_cat_texts.append(String(ev.get("text", "")))
			continue
		if et == "landmark_opened":
			merged_lm_texts.append(String(ev.get("text", "")))
			continue
		var cls: Dictionary = _classify_important_event(ev)
		if cls.is_empty():
			continue
		var sev: String = String(cls.get("severity", "info"))
		if sev == "danger":
			danger_items.append(cls)
		elif sev == "gold":
			gold_items.append(cls)
		else:
			info_items.append(cls)

	if not merged_lm_texts.is_empty():
		var lm_ev: Dictionary = _classify_important_event({
			"type": "landmark_opened",
			"title": "中关村新地标竣工" if merged_lm_texts.size() == 1 else "%d 座中关村新地标竣工" % merged_lm_texts.size(),
			"text": "\n".join(merged_lm_texts),
		})
		if not lm_ev.is_empty():
			info_items.append(lm_ev)
	if not merged_cat_texts.is_empty():
		var cat_ev: Dictionary = _classify_important_event({
			"type": "category_unlocked",
			"title": "新研发赛道解锁" if merged_cat_texts.size() == 1 else "%d 条新研发赛道解锁" % merged_cat_texts.size(),
			"text": "\n".join(merged_cat_texts),
		})
		if not cat_ev.is_empty():
			info_items.append(cat_ev)

	if pop_all and not ach_titles.is_empty():
		gold_items.append({
			"type": "achievement_unlocked",
			"severity": "gold",
			"category_tag": "成就解锁",
			"title": "解锁中关村商业成就！",
			"text": "恭喜达成并永久铭刻跨档成就：%s。" % "、".join(ach_titles),
			"action_label": "查看创业名人堂 →",
			"action_panel": "hall_of_fame",
			"action_arg": 0,
		})

	var merged: Array = []
	merged.append_array(danger_items)
	merged.append_array(gold_items)
	merged.append_array(info_items)
	if not merged.is_empty():
		_notice_queue.append({
			"panel": "important_notice",
			"payload": {
				"date": state.date_string() if state != null else "",
				"items": merged,
			},
			"sfx": "alert" if not danger_items.is_empty() else "fanfare",
		})
		added = true
	return added


func _enqueue_monthly_gazette(quarter_steps: int = 1) -> bool:
	if state == null or state.newspapers.is_empty():
		return false
	var pop_all: bool = (_audio == null or _audio.popup_notice_mode == "all")
	if not pop_all:
		return false
	# 同队列仅保留最新一期月度商报，避免连续推进时堆叠过期刊物
	_notice_queue = _notice_queue.filter(func(q: Variant) -> bool:
		return String((q as Dictionary).get("panel", "")) != "monthly_gazette"
	)
	_notice_queue.append({
		"panel": "monthly_gazette",
		"payload": {
			"edition": (state.newspapers[0] as Dictionary).duplicate(true),
			"summary": state.last_month_summary.duplicate(true),
			"quarter_steps": maxi(1, quarter_steps),
		},
		"sfx": "",
	})
	return true


func _drain_notice_queue() -> bool:
	if state == null or state.bankrupt or state.completed_43_years:
		_notice_queue.clear()
		return false
	if _start_screen != null and _start_screen.visible:
		return false
	if not state.pending_era_event.is_empty() or not state.pending_npc_event.is_empty():
		return false
	if _panels == null or _panels.visible or _notice_queue.is_empty():
		return false
	while not _notice_queue.is_empty():
		var front: Dictionary = _notice_queue.pop_front() as Dictionary
		var pid: String = String(front.get("panel", ""))
		if pid.is_empty():
			continue
		if pid == "monthly_gazette" and not state.newspaper_unread:
			continue
		var payload: Dictionary = front.get("payload", {}) as Dictionary
		var sfx_k: String = String(front.get("sfx", ""))
		_panels.open_notice_panel(pid, payload, _notice_queue.size())
		if pid == "monthly_gazette" and _dot_newspaper != null:
			_dot_newspaper.visible = false
		if _audio != null and not sfx_k.is_empty():
			_audio.play_sfx(sfx_k)
		return true
	return false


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
	var did_autosave: bool = _maybe_autosave()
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
		if _lbl_date.has_meta("_pulse_tw"):
			var prev_dtw: Variant = _lbl_date.get_meta("_pulse_tw")
			if prev_dtw is Tween and (prev_dtw as Tween).is_valid():
				(prev_dtw as Tween).kill()
		_lbl_date.pivot_offset = _lbl_date.size * 0.5
		var dtw: Tween = _lbl_date.create_tween()
		_lbl_date.set_meta("_pulse_tw", dtw)
		dtw.tween_property(_lbl_date, "scale", Vector2(1.06, 1.06), 0.08)
		dtw.tween_property(_lbl_date, "scale", Vector2.ONE, 0.12)

	var new_ach_titles: PackedStringArray = _collect_new_achievement_titles()
	var queued_pop: bool = _enqueue_turn_notices(events, new_ach_titles)
	var queued_gazette: bool = _enqueue_monthly_gazette(1)

	if state.bankrupt or state.completed_43_years:
		_notice_queue.clear()
		_open_ui_panel("ending")
		return
	if not state.pending_era_event.is_empty():
		_open_ui_panel("era_event")
		return
	if not state.pending_npc_event.is_empty():
		_open_ui_panel("npc_event")
		return
	var opened_notice: bool = false
	if queued_pop or queued_gazette:
		if _panels != null and _panels.visible and String(_panels.get("_current_panel")) == "monthly_gazette":
			_panels.visible = false
		opened_notice = _drain_notice_queue()
	else:
		if not banner_ev.is_empty():
			_show_milestone_banner(String(banner_ev.get("title", "重大喜讯")), String(banner_ev.get("text", "")))
		if not new_ach_titles.is_empty():
			_show_milestone_banner("成就解锁", "已解锁商业成就：%s" % "、".join(new_ach_titles))
			if _audio != null:
				_audio.play_sfx("unlock")

	var sum: Dictionary = state.last_month_summary
	var net_v: int = int(sum.get("month_cash_delta", sum.get("net_delta", 0)))
	if net_v > 0 and _lbl_cash != null:
		if _lbl_cash.has_meta("_pulse_tw"):
			var prev_ctw: Variant = _lbl_cash.get_meta("_pulse_tw")
			if prev_ctw is Tween and (prev_ctw as Tween).is_valid():
				(prev_ctw as Tween).kill()
		_lbl_cash.pivot_offset = _lbl_cash.size * 0.5
		var ctw: Tween = _lbl_cash.create_tween()
		_lbl_cash.set_meta("_pulse_tw", ctw)
		ctw.tween_property(_lbl_cash, "scale", Vector2(1.08, 1.08), 0.10)
		ctw.tween_property(_lbl_cash, "scale", Vector2(1.0, 1.0), 0.14)
	if not opened_notice:
		var sign_s: String = "+" if net_v >= 0 else ""
		var as_tag: String = " · 已自动存盘" if did_autosave else ""
		_show_toast("%s 结算完成 · 营收 %s · 净变动 %s%s%s" % [
			state.date_string(), ThemeFactory.fmt_money(int(sum.get("revenue", 0))), sign_s, ThemeFactory.fmt_money(net_v), as_tag
		])


func _on_advance_quarter() -> void:
	if state == null:
		return
	var stepped: int = 0
	var rev_sum: int = 0
	var cash_start: int = state.cash
	var quarter_new_ach: PackedStringArray = PackedStringArray()
	for _q in range(3):
		if state.bankrupt or state.completed_43_years:
			_notice_queue.clear()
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
		_city_view.spawn_turn_floaters(evs)
		_office_view.spawn_turn_floaters(evs)
		var q_ach: PackedStringArray = _collect_new_achievement_titles()
		for at_q in q_ach:
			quarter_new_ach.append(at_q)
		var q_pop: bool = _enqueue_turn_notices(evs, q_ach)
		if state.bankrupt or state.completed_43_years:
			_sync_all_views()
			_notice_queue.clear()
			if _audio != null:
				_audio.play_sfx("fanfare" if state.completed_43_years else "alert")
			_open_ui_panel("ending")
			return
		if not state.pending_era_event.is_empty():
			_sync_all_views()
			_enqueue_monthly_gazette(stepped)
			if _audio != null:
				_audio.play_sfx("fanfare")
			_open_ui_panel("era_event")
			return
		if not state.pending_npc_event.is_empty():
			_sync_all_views()
			_enqueue_monthly_gazette(stepped)
			if _audio != null:
				_audio.play_sfx("advance")
			_open_ui_panel("npc_event")
			return
		if q_pop:
			_sync_all_views()
			_enqueue_monthly_gazette(stepped)
			_drain_notice_queue()
			_show_toast("季推在第 %d 月收到重要通知自动暂停（当前 %s）" % [stepped, state.date_string()])
			return
	_sync_all_views()
	var got_ach: bool = _check_new_achievements() or (not quarter_new_ach.is_empty())
	var q_gaz: bool = _enqueue_monthly_gazette(stepped)
	var q_opened: bool = false
	if q_gaz:
		if _panels != null and _panels.visible and String(_panels.get("_current_panel")) == "monthly_gazette":
			_panels.visible = false
		q_opened = _drain_notice_queue()
	if not q_opened and not quarter_new_ach.is_empty():
		_show_milestone_banner("成就解锁", "已解锁商业成就：%s" % "、".join(quarter_new_ach))
		if _audio != null:
			_audio.play_sfx("unlock")
	elif not got_ach and _audio != null:
		_audio.play_sfx("advance")
	if not q_opened:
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
		_lbl_rank_badge.text = "#1 榜首" if prk == 1 else "#%d/%d" % [prk, tot_co]
	if _lbl_city_pulse != null and _city_view != null:
		var lcs: Dictionary = _city_view.get_living_city_stats()
		var v_n: int = int(lcs.get("vehicles", 32))
		var p_n: int = int(lcs.get("total_people", 96))
		var c_n: int = int(lcs.get("cyclists", 12))
		var w_n: int = int(lcs.get("walkers", 72))
		var s_n: int = int(lcs.get("seated", 12))
		var l_n: int = int(lcs.get("launch_crowd", 0))
		_lbl_city_pulse.text = "实况 · %d车 · %d人 · %d骑" % [v_n, p_n, c_n]
		if _city_pulse_pill != null:
			_city_pulse_pill.tooltip_text = "中关村实时街头脉搏（点击飞往低角度街景）：\n%d 辆车流 · %d 位步行居民 · %d 位候车/长椅落座 · %d 位单车骑行%s" % [
				v_n, w_n, s_n, c_n, (" · +%d 首发观展人流" % l_n) if l_n > 0 else ""
			]
	_lbl_era.text = state.era_label()
	_lbl_date.text = state.date_string()
	if _lbl_season_badge != null and _season_pill != null:
		var mo: int = clampi(state.month, 1, 12)
		var s_txt: String = "冬"
		var s_bg: Color = Color(0.24, 0.34, 0.38, 0.68)
		var s_bd: Color = Color(0.75, 0.85, 0.90, 0.45)
		var s_fg: Color = Color("#E4F1F5")
		if mo >= 3 and mo <= 5:
			s_txt = "春"
			s_bg = Color(0.18, 0.42, 0.30, 0.72)
			s_bd = Color(0.45, 0.82, 0.62, 0.55)
			s_fg = Color("#B7F2D2")
		elif mo >= 6 and mo <= 8:
			s_txt = "夏"
			s_bg = Color(0.52, 0.38, 0.14, 0.72)
			s_bd = Color(0.90, 0.74, 0.38, 0.60)
			s_fg = Color("#FCE3A6")
		elif mo >= 9 and mo <= 11:
			s_txt = "秋"
			s_bg = Color(0.52, 0.25, 0.16, 0.72)
			s_bd = Color(0.88, 0.54, 0.38, 0.60)
			s_fg = Color("#FFD4BC")
		var cyc_hud: Dictionary = EstateSim.macro_cycle_info(state.year, state.month)
		var cyc_code: String = String(cyc_hud.get("code", "steady"))
		var cyc_short: String = String(cyc_hud.get("short", "稳健"))
		_lbl_season_badge.text = ("%s·%s" % [s_txt, cyc_short]) if cyc_code != "steady" else s_txt
		if cyc_code == "winter":
			s_bg = Color(0.16, 0.28, 0.44, 0.80)
			s_bd = Color(0.55, 0.78, 0.96, 0.72)
			s_fg = Color("#CFEAFF")
		elif cyc_code == "boom":
			s_bg = Color(0.54, 0.24, 0.14, 0.80)
			s_bd = Color(0.96, 0.76, 0.38, 0.78)
			s_fg = Color("#FFE8A6")
		_lbl_season_badge.add_theme_color_override("font_color", s_fg)
		_season_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(s_bg, s_bd, 3, 1, 5, 0))
		_season_pill.tooltip_text = "%d年宏观景气【%s】· %s\n中关村物价指数：薪酬 %.1f× · 商业CPI %.1f× · 地价 %.1f× · 写字楼租金 %.1f×" % [
			state.year, String(cyc_hud["label"]), String(cyc_hud["hint"]),
			EstateSim.era_wage_mult(state.year), EstateSim.era_ops_mult(state.year),
			EstateSim.era_land_mult(state.year), EstateSim.era_rent_mult(state.year),
		]
	if _year_prog_bar != null:
		_year_prog_bar.value = float(clampi(state.month, 1, 12))
	_animate_cash_display(state.cash)
	if not state.last_month_summary.is_empty():
		var nd: int = int(state.last_month_summary.get("month_cash_delta", state.last_month_summary.get("net_delta", 0)))
		var is_pos: bool = nd >= 0
		_lbl_net_delta.text = "%s%s%s" % ["▲ " if is_pos else "▼ ", "+" if is_pos else "", ThemeFactory.fmt_compact_money(nd)]
		_lbl_net_delta.add_theme_color_override("font_color", Color("#8CECC0") if is_pos else Color("#FCA5A5"))
		if _net_delta_pill != null:
			_net_delta_pill.visible = true
			_net_delta_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(
				Color(0.14, 0.56, 0.38, 0.28) if is_pos else Color(0.68, 0.22, 0.18, 0.32),
				Color(0.42, 0.85, 0.65, 0.50) if is_pos else Color(0.92, 0.45, 0.42, 0.55),
				4, 1, 5, 1
			))
	else:
		_lbl_net_delta.text = ""
		if _net_delta_pill != null:
			_net_delta_pill.visible = false
	_debt_wrap.visible = state.debt > 0
	_lbl_debt.text = ThemeFactory.fmt_compact_money(state.debt)
	_lbl_rep.text = "★ 声望 %s · %s" % [state.fmt_rep(), "已上市" if state.ipo_completed else "Lv.%d总部" % state.office_tier]
	if _btn_advance_month != null:
		var est_rent: int = EstateSim.total_monthly_rent(state)
		var est_pay: int = TalentSim.total_monthly_payroll(state)
		var rd_cnt: int = state.active_projects.size()
		_btn_advance_month.tooltip_text = "推进下 1 个经营月度 (Space)\n预计固定支出：月租 %s + 月薪 %s · 在研 %d 项" % [
			ThemeFactory.fmt_compact_money(est_rent),
			ThemeFactory.fmt_compact_money(est_pay),
			rd_cnt,
		]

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
	_refresh_map_filter_bar()
	_refresh_map_ad_ui()
	if _audio != null:
		_audio.set_era_year(state.year)

	_refresh_guide_card()
	_city_view.refresh_3d_buildings()
	_city_view.queue_redraw()
	_office_view.refresh_drawer()
	_office_view.queue_redraw()


func _sync_celebration_baseline() -> void:
	if state == null:
		return
	_seen_ipo_celebration = state.ipo_completed
	_seen_ma_count = state.ma_deals_done
	_seen_summit_count = int(state.mission_used_turns.get("summits_hosted", 0))


func _check_major_celebrations() -> void:
	if state == null or _city_view == null:
		return
	if state.ipo_completed and not _seen_ipo_celebration:
		_seen_ipo_celebration = true
		_city_view.spawn_celebration_floater("★ 敲钟上市成功 · %s ★" % state.company_name, ThemeFactory.COL_PRIMARY)
		_show_milestone_banner("敲钟上市成功！", "%s 正式登陆科创资本市场，市值与声望全面跃升！" % state.company_name)
	if state.ma_deals_done > _seen_ma_count:
		_seen_ma_count = state.ma_deals_done
		_city_view.spawn_celebration_floater("★ 战略并购圆满交割（累计 %d 家）★" % state.ma_deals_done, ThemeFactory.COL_PRIMARY)
		_show_milestone_banner("战略并购圆满交割！", "友商核心地标与传奇人才已并入 %s 版图！" % state.company_name)
	var cur_sum: int = int(state.mission_used_turns.get("summits_hosted", 0))
	if cur_sum > _seen_summit_count:
		_seen_summit_count = cur_sum
		_city_view.spawn_celebration_floater("★ 第 %d 届行业标准峰会圆满落幕 ★" % cur_sum, ThemeFactory.COL_PRIMARY)
		_show_milestone_banner("行业标准峰会引爆全城！", "%s 确立行业技术话语权，全线研发与渠道红利生效！" % state.company_name)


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
		if _office_view != null:
			_office_view.set_guide_visible(false)
		return
	_guide_card.visible = not next_step.is_empty()
	if _office_view != null:
		_office_view.set_guide_visible(_guide_card.visible)
	if not _guide_first_pulse_done and not next_step.is_empty():
		_guide_first_pulse_done = true
		_guide_card.pivot_offset = Vector2(220.0, 44.0)
		var ptw: Tween = create_tween()
		ptw.tween_property(_guide_card, "scale", Vector2(1.05, 1.05), 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		ptw.tween_property(_guide_card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if next_step.is_empty():
		if not _onboarding_done_shown or not _onboarding_done_hidden:
			_show_onboarding_done_card()
			return
		var eq: Dictionary = GuideSteps.active_era_quest(state, data)
		if eq.is_empty():
			_guide_card.visible = false
			if _office_view != null:
				_office_view.set_guide_visible(false)
			return
		_guide_box.visible = true
		if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
			_onboarding_done_card.queue_free()
			_onboarding_done_card = null
		var q_row: HBoxContainer = HBoxContainer.new()
		q_row.add_theme_constant_override("separation", 6)
		_guide_box.add_child(q_row)
		q_row.add_child(UiWidgets.make_badge("主线 %d/4" % GuideSteps.era_quests_done_count(state), Color(0.14, 0.56, 0.52, 0.28), Color("#8CE6DA")))
		var q_lbl: Label = UiWidgets.make_label("%s" % String(eq["title"]), 11, ThemeFactory.COL_HUD_TEXT, true)
		q_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q_row.add_child(q_lbl)
		var q_go: Button = Button.new()
		q_go.text = "前往推进 →"
		q_go.custom_minimum_size = Vector2(78, 24)
		q_go.add_theme_font_size_override("font_size", 11)
		q_go.add_theme_stylebox_override("normal", ThemeFactory.make_box(Color("#1F7A70"), Color("#7FD8CC"), 5, 1, 8, 2))
		q_go.add_theme_stylebox_override("hover", ThemeFactory.make_box(Color("#299488"), Color("#B0F2E8"), 5, 1, 8, 2))
		q_go.add_theme_color_override("font_color", Color("#F2FFFD"))
		q_go.add_theme_color_override("font_hover_color", Color.WHITE)
		UiWidgets.attach_button_juice(q_go)
		var q_mode: String = String(eq["goto"])
		var q_panel: String = String(eq["panel"])
		var q_arg: int = int(eq["panel_arg"])
		q_go.pressed.connect(func() -> void: _guide_goto(q_mode, q_panel, q_arg))
		q_row.add_child(q_go)
		var q_fold: Button = Button.new()
		q_fold.text = "▾" if _guide_collapsed else "▴"
		q_fold.tooltip_text = "展开/收起时代主线说明"
		q_fold.custom_minimum_size = Vector2(22, 22)
		ThemeFactory.style_hud_button(q_fold, Color("#7FD8CC"), 4, 4, 1)
		q_fold.pressed.connect(func() -> void:
			_guide_collapsed = not _guide_collapsed
			_refresh_guide_card()
		)
		q_row.add_child(q_fold)
		if not _guide_collapsed:
			var g_lbl: Label = UiWidgets.make_label("目标：%s" % String(eq["goal_text"]), 10, Color("#D6D3C9"))
			g_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_guide_box.add_child(g_lbl)
			var r_lbl: Label = UiWidgets.make_label("奖励：%s" % String(eq["then"]), 10, ThemeFactory.COL_HUD_MUTED)
			r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_guide_box.add_child(r_lbl)
		_guide_card.visible = true
		if _office_view != null:
			_office_view.set_guide_visible(true)
		return

	# 引导回退（退租 / 解聘后某一步重新变成未完成）：内容盒必须恢复可见，并清掉已过期的完成反馈卡，
	# 否则引导卡会显示出来却是空的、「立即前往」点不到。
	_guide_box.visible = true
	if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
		_onboarding_done_card.queue_free()
		_onboarding_done_card = null

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_guide_box.add_child(row)
	row.add_child(UiWidgets.make_badge("起步 %d/4" % GuideSteps.done_count(state), Color(0.84, 0.65, 0.28, 0.24), Color("#F3D084")))
	var step_lbl: Label = UiWidgets.make_label("下一步：%s" % String(next_step["label"]), 11, ThemeFactory.COL_HUD_TEXT, true)
	step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(step_lbl)
	var go_b: Button = Button.new()
	go_b.text = "立即前往 →"
	go_b.custom_minimum_size = Vector2(78, 24)
	go_b.add_theme_font_size_override("font_size", 11)
	go_b.add_theme_stylebox_override("normal", ThemeFactory.make_box(Color("#D49B38"), Color("#F0CA7A"), 5, 1, 8, 2))
	go_b.add_theme_stylebox_override("hover", ThemeFactory.make_box(Color("#E2AC4A"), Color("#FFF0C0"), 5, 1, 8, 2))
	go_b.add_theme_color_override("font_color", Color("#17201C"))
	go_b.add_theme_color_override("font_hover_color", Color("#101714"))
	UiWidgets.attach_button_juice(go_b)
	var g_mode: String = String(next_step["goto"])
	var p_open: String = String(next_step["panel"])
	var p_arg: int = int(next_step["panel_arg"])
	go_b.pressed.connect(func() -> void: _guide_goto(g_mode, p_open, p_arg))
	row.add_child(go_b)
	var b_fold: Button = Button.new()
	b_fold.text = "▾" if _guide_collapsed else "▴"
	b_fold.tooltip_text = "展开/收起引导说明"
	b_fold.custom_minimum_size = Vector2(22, 22)
	ThemeFactory.style_hud_button(b_fold, ThemeFactory.COL_GOLD, 4, 4, 1)
	b_fold.pressed.connect(func() -> void:
		_guide_collapsed = not _guide_collapsed
		_refresh_guide_card()
	)
	row.add_child(b_fold)

	if not _guide_collapsed:
		var why_lbl: Label = UiWidgets.make_label("为什么：%s" % String(next_step["why"]), 10, Color("#D6D3C9"))
		why_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_guide_box.add_child(why_lbl)
		var then_lbl: Label = UiWidgets.make_label("做完会怎样：%s" % String(next_step["then"]), 10, ThemeFactory.COL_HUD_MUTED)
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
		if _office_view != null:
			_office_view.set_guide_visible(_guide_card.visible)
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
	vb.add_child(UiWidgets.make_label("✓ 起步完成", 13, Color("#F3D084"), true))
	var hint_s: String = "1984 年 4 月会有一次时代事件弹窗，需要你二选一。" if (state.year == 1984 and state.month < 4) else "后续各年代将陆续触发时代事件弹窗，把握风口抉择。"
	var hint: Label = UiWidgets.make_label(hint_s, 11, Color("#D6D3C9"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hint)
	# 完成反馈卡挂在引导卡上而不是引导内容盒里：引导内容每次刷新都会重建，
	# 挂进去会被一起清掉，反馈卡就一闪而过。
	_guide_card.add_child(box)
	_onboarding_done_card = box
	_guide_box.visible = false
	_guide_card.visible = true
	if _office_view != null:
		_office_view.set_guide_visible(true)
	if _done_card_tween != null and _done_card_tween.is_valid():
		_done_card_tween.kill()
	_done_card_tween = create_tween()
	_done_card_tween.tween_interval(3.0)
	_done_card_tween.tween_callback(_hide_done_card_if_still_done)


func _hide_done_card_if_still_done() -> void:
	# 完成反馈卡的 3 秒窗口到点：若仍为「4 步全部完成」，释放完成卡并无缝接力至当前时代主线。
	# 若这期间发生了引导回退（退租 / 解聘），引导卡必须留着，否则「立即前往」又点不到。
	_onboarding_done_hidden = true
	if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
		_onboarding_done_card.queue_free()
		_onboarding_done_card = null
	if state != null and GuideSteps.next_step(state).is_empty():
		_refresh_guide_card()
