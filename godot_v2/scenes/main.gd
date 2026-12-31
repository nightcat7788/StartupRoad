extends Control

const Review := preload("res://core/operating_review.gd")

const SAVE_PATH: String = "user://zgc_v2_slot1.json"
const INTRO_FLAG_PATH: String = "user://zgc_v2_intro_seen.flag"
# V2.8 游戏大事件动画层：显式 preload，不依赖 .godot/global_script_class_cache.cfg
# （渲染探针等流程不会先跑 --import，缓存过期会导致整包脚本解析失败）
const CelebrationOverlayScript := preload("res://ui/celebration_overlay.gd")
const SaveFlowControllerScript := preload("res://core/save_flow_controller.gd")
const StartFlowControllerScript := preload("res://core/start_flow_controller.gd")
const HudFlowControllerScript := preload("res://core/hud_flow_controller.gd")

var data: DataLoader = null
var state: GameState = null
var active_view: String = "city"
var selected_protagonist: String = "speculator"
var selected_starter_landmark: int = 1
var selected_scenario: String = "1984"
var selected_hardcore: bool = false
var selected_difficulty: String = "standard"
var selected_endless: bool = false
var selected_challenge: String = ""
var _start_wizard_step: int = 1
# 开局向导内点「?」观赏画卷时记下的原步骤：画卷看完回到该步，而不是退回主菜单（0 = 无需恢复）
var _intro_return_step: int = 0
var _start_safe_root: Control
var _safe_insets := Vector4.ZERO
var _company_fields: HBoxContainer
var _title_menu_view: Control = null
var _wizard_step1_root: MarginContainer = null
var _wizard_board_shell: Control = null
var _start_bg_rect: ColorRect = null
var _start_kv_tex: TextureRect = null
var _start_kv_shade: TextureRect = null
var _step2_brand: Label
var _step2_top_banner: Control = null
var _step2_modal_shell: Control = null
var _step2_perk_pill: Control = null
var _opening_seed := Time.get_ticks_msec()
var _opening_preview: GameState
var _opening_settings: Array = []
var _office_scroll: ScrollContainer
var _step2_cash: Label
var _lbl_step2_protag_sum: Label = null
var _btn_title_continue: Button = null
var _lbl_title_continue_main: Label = null
var _btn_title_new_run: Button = null
var _lbl_title_continue_sub: Label = null
var _btn_start_step2_cta: Button = null
var _founder_input: LineEdit
var _founder_heading: Control
var _founder_crest: Control
var _founder_controls: VBoxContainer
var _talent_buttons: Dictionary = {}
var _talent_auto: Button
var _talent_effect: Label
var _company_input_step2: LineEdit = null
var _preview_map_active: bool = false
var _wizard_step1_scroll: ScrollContainer = null
var _wizard_step1_view: Control = null
var _wizard_step2_view: Control = null
var _btn_wizard_step1: Button = null
var _btn_wizard_step2: Button = null
var _btn_wizard_step3: Button = null
var _lbl_step2_date: Label = null
var _btn_wizard_nav: Button = null
var _scenario_btns: Dictionary = {}
var _btn_hardcore_toggle: Button = null
var _btn_endless_toggle: Button = null
var _btn_challenge_toggle: Button = null
var _office_card_UIs: Dictionary = {}

var _start_screen: Control = null
var _intro_overlay: Control = null
var _game_layer: Control = null
var _city_view: CityMapView = null
var _office_view: OfficeInteriorView = null
var _panels: GamePanels = null
var _audio: AudioSynth = null
# V2.8 游戏大事件动画层（独立 CanvasLayer，不改动现有 HUD 节点层级）
var _celebration: Variant = null

var _lbl_company: Label = null
var _lbl_rank_badge: Label = null
var _lbl_era: Label = null
var _lbl_date: Label = null
var _year_prog_bar: ProgressBar = null
var _lbl_cash: Label = null
var _cash_cap: PanelContainer = null
var _net_delta_pill: PanelContainer = null
var _lbl_net_delta: Label = null
var _streak_pill: PanelContainer = null
var _lbl_streak: Label = null
var _last_profit_streak: int = 0
var _last_announced_decade_era: int = -1
var _office_sync_dirty: bool = true
var _city_3d_sync_dirty: bool = true
var _last_rich_presence_sig: String = ""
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
var _btn_report: Button = null
var _btn_commercial: Button = null
var _btn_rivalry: Button = null
var _btn_global_trade: Button = null
var _btn_newspaper: Button = null
var _btn_hide_ui: Button = null
var _btn_inbox: Button = null
var _dot_inbox: PanelContainer = null
var _city_pulse_pill: PanelContainer = null
var _twin_city_capsule: TwinCityCapsule = null
var _short_war_strip: ShortWarStrip = null
var _lbl_city_pulse: Label = null
var _dot_market: PanelContainer = null
var _dot_talent: PanelContainer = null
var _dot_rivalry: PanelContainer = null
var _dot_global_trade: PanelContainer = null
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
	{"id": 1, "tag": "低租均衡", "desc": "月租最低、65 台门店吞吐，适合稳健起步"},
	{"id": 3, "tag": "科研办公", "desc": "95 个工位、研发速度 +10%，科研商圈提升产品品质"},
	{"id": 0, "tag": "商业客流", "desc": "156 台门店吞吐，电子城商圈带来额外客流"},
	{"id": 4, "tag": "大空间", "desc": "100 个工位、127 台门店吞吐，扩建后激活商办红利"},
]

var _guide_wrap: Control = null
var _guide_card: PanelContainer = null
var _guide_box: VBoxContainer = null
var _guide_collapsed: bool = false
var _guide_content_key: Array = []
var _onboarding_done_shown: bool = false
var _onboarding_done_hidden: bool = false
var _onboarding_done_card: PanelContainer = null
var _done_card_tween: Tween = null
var _guide_first_pulse_done: bool = false
var _guide_highlighted_dock_panel: String = ""
var _guide_last_done_n: int = -1
var _adv_guide_tw: Tween = null
var _hof_recorded_for_run: bool = false
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _toast_timer: float = 0.0
const ROUTINE_TOAST_MAX: int = 3
const ROUTINE_TOAST_TTL: float = 4.5
var _toast_stack: VBoxContainer = null
var _routine_toasts: Array[Dictionary] = []
var _banner_panel: PanelContainer = null
var _banner_title: Label = null
var _banner_sub: Label = null
var _banner_timer: float = 0.0
var _pending_grade_banner: Dictionary = {}
var _displayed_cash: int = 0
var _cash_initialized: bool = false
var _cash_tween: Tween = null
const CASH_FLY_POOL_SIZE: int = 4
var _cash_fly_pool: Array[PanelContainer] = []
var _cash_fly_labels: Array[Label] = []
var _cash_fly_tweens: Array[Tween] = []
var _cash_fly_sb_profit: StyleBoxFlat = null
var _cash_fly_sb_loss: StyleBoxFlat = null
var _cash_fly_cursor: int = 0
var _hitstop_tw: Tween = null
var _top_hud_compact: bool = false
var _compact_dock := false
var _top_hud_ultra: bool = false
var _hud_rep_cap: PanelContainer = null
var _company_input: LineEdit = null
var _btn_load_start: Button = null
var _btn_start_main: Button = null
var _btn_advance_month: Button = null
var _season_pill: PanelContainer = null
var _lbl_season_badge: Label = null
# v2.8.0 设计稿补齐：顶栏下方经营指挥条（时间控制 暂停/推进/快进 + 总部卖场与月吞吐）
var _btn_time_pause: Button = null
var _btn_time_step: Button = null
var _btn_time_ff: Button = null
var _lbl_time_paused: Label = null
var _lbl_net_sites: Label = null
var _cmd_strip: PanelContainer = null
var _top_row: HBoxContainer = null
# 产品决定（2026-12-13）：以下三处地图 HUD 浮件不再需要。
# 保留构建代码但不挂到场景树（改回 true 即可恢复），避免牵动几十处引用与同步逻辑。
const SHOW_TIME_STRIP: bool = false   # 经营指挥条：时间控制三键 + 总部/卖场/月吞吐
const SHOW_ERA_CARD: bool = false     # 右侧时代主线进度卡
const SHOW_CITY_PULSE: bool = false   # 左下活城脉搏胶囊
var _time_paused: bool = false
# v2.8.0 设计稿补齐：右侧「时代主线」进度卡（对照 #31 的 90s 主线卡）
var _era_card: Control = null
var _era_card_hdr_title: Label = null
var _era_card_rank: Label = null
var _era_card_title: Label = null
var _era_card_paths: VBoxContainer = null
var _era_card_bar: ProgressBar = null
var _era_card_foot: Label = null
# v2.8.0 设计稿补齐：选楼三幕的 ①②③④ 地图针标
var _step2_map_pins: Array = []
var _protag_cards: Dictionary = {}
var _starter_office_cards: Dictionary = {}
var _lbl_wizard_mode_hint: Label = null
var _wizard_foot1: HBoxContainer = null
var _wizard_back_menu_btn: Button = null
var _wizard_foot1_spacer: Control = null
var _wizard_enter_hint: Label = null
var _diorama_mode: bool = false
var _top_hud_margin: Control = null
var _dock_center: Control = null
var _turn_pod: Control = null
var _btn_advance_quarter: Button = null
var _suppress_notice_drain: bool = false
var _diorama_exit_btn: Button = null
var _zoom_pod: Control = null
var _map_tools_button: Button
var _map_tools_open := false
var _map_filter_bar: PanelContainer = null
var _map_filter_popup: PanelContainer = null
var _filter_grid: GridContainer = null
var _map_filter_capsule_btn: Button = null
var _map_quick_vacant_btn: Button = null
var _map_quick_own_btn: Button = null
var _map_filter_btns: Dictionary = {}
var _map_district_bar: PanelContainer = null
var _map_district_btns: Dictionary = {}
var _map_lens_label: Label = null
var _cam_level_tick: float = 0.0
var _active_district_preset: String = "overview"
var _map_ad_btn_wrap: PanelContainer = null
var _map_ad_btn: Button = null
var _map_ad_popover: PanelContainer = null
var _map_ad_status_lbl: Label = null
var _map_ad_slogan_edit: LineEdit = null
var _map_ad_tier_btns: Array = []
var _map_ad_manual_open: bool = false
var _map_ad_cap_badge: PanelContainer = null
var _map_ad_cap_lbl: Label = null
var _map_ad_tools_box: VBoxContainer = null
var _map_ad_tools_toggle: Button = null
var _btn_autopilot: Button = null
var _dot_autopilot: PanelContainer = null
var _autopilot_popover: PanelContainer = null
var _autopilot_body: VBoxContainer = null
var _autopilot_tab: int = 0
var _autosave_path_override: String = ""
var _autosave_backup_override: String = ""
var _last_autosave_turn: int = -1
var _save_flow: SaveFlowController = null
var _start_flow: StartFlowController = null
var _hud_flow: HudFlowController = null
var _notice_queue: Array = []
var _seen_ipo_celebration: bool = false
var _seen_ma_count: int = 0
var _seen_summit_count: int = 0
var _seen_exec_map: Dictionary = {"cto": -1, "coo": -1, "cfo": -1}
var _pending_era_transition: Dictionary = {}

# 自动画质降档（卡顿兜底）：连续 AUTO_QUALITY_LOW_SECONDS 秒低于 AUTO_QUALITY_LOW_FPS 时降一档。
# 手动选择任一档位后，本次运行不再自动降档。
var _auto_quality_locked: bool = false
var _script_run := false
var _in_background := false
var _measure_fps := false
var _low_fps_seconds: float = 0.0


func _ready() -> void:
	# 图标与卡片共用预滤波纹理。3D 视口仍由 CityMapView 自行设置线性采样。
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if DisplayServer.get_name() != "headless":
		UiWidgets.install_crisp_tooltips(get_tree().root)
		get_tree().set_auto_accept_quit(false)
		get_tree().quit_on_go_back = false
		PlatformBridge.initialize_platform()
		PlatformBridge.sync_all_achievements(ProfileStore.get_unlocked_map())
		PlatformBridge.set_rich_presence("在主菜单筹备创业")
	theme = ThemeFactory.build_app_theme()
	# 控件入树前也会度量中文。复用同一份字体，避免为默认主题再加载一份系统字库。
	ThemeDB.get_default_theme().default_font = theme.default_font
	data = DataLoader.load_all("res://data")
	_audio = AudioSynth.new()
	add_child(_audio)
	_save_flow = SaveFlowControllerScript.new()
	_start_flow = StartFlowControllerScript.new()
	_hud_flow = HudFlowControllerScript.new()
	# 触屏模式兜底：AudioSynth 只在音频开启时才会跑 load_settings（那里顺带设置触屏模式），
	# 这里统一再设一次，保证关掉声音的机器上触控布局同样生效。
	ThemeFactory.set_touch_mode(_audio.is_touch_ui_active())
	_audio.graphics_quality_selected.connect(_on_graphics_quality_selected)
	_script_run = _is_script_launched() or DisplayServer.get_name() == "headless"
	_measure_fps = not _script_run and not OS.has_environment("ZGC_DISABLE_AUTO_QUALITY")
	_apply_frame_limit()
	_build_game_layer()
	_build_start_screen()
	_build_toast()
	_build_milestone_banner()
	_build_celebration_overlay()
	if not data.is_valid():
		_show_toast("核心数据表加载异常（缺失或损坏 %d 项），请检查 godot_v2/data/ 文件完整性！" % data.load_errors.size())
	_show_start_screen()
	if _should_auto_play_intro():
		_mark_intro_seen()
		_show_intro_scroll()
	get_viewport().size_changed.connect(_on_vp_size_changed)
	_apply_mobile_safe_area()
	# 在主界面和开场覆盖层完成布局后校正触控目标。
	_apply_touch_targets()


func _on_vp_size_changed() -> void:
	_apply_mobile_safe_area()
	_sync_map_overlay_visibility()
	_sync_command_strip_visibility()


func _refresh_auto_touch() -> void:
	if _audio == null or _audio.touch_ui_mode != "auto" or not is_node_ready():
		return
	var detected := _audio.is_touch_ui_active()
	if detected != ThemeFactory.touch_mode_active:
		ThemeFactory.set_touch_mode(detected)
		_on_vp_size_changed()
		_apply_touch_targets()
		if _panels != null and _panels.visible:
			_panels.refresh()


# 以逻辑像素为单位。
const TOUCH_TARGET_PX: float = 44.0
var _touch_targets_applied := false

# 触控热区兜底，桌面模式恢复按钮之前的最小尺寸。
# 挂在 _ready 末尾 + _sync_all_views（事件驱动，不是每帧调用）。
func _apply_touch_targets() -> void:
	if _touch_targets_applied != ThemeFactory.touch_mode_active:
		for scroll in find_children("*", "ScrollContainer", true, false):
			UiWidgets.update_scroll_threshold(scroll)
	if ThemeFactory.touch_mode_active:
		UiWidgets.enforce_touch_targets(self, TOUCH_TARGET_PX)
	elif _touch_targets_applied:
		UiWidgets.restore_touch_targets(self)
	_touch_targets_applied = ThemeFactory.touch_mode_active


# 这些 HUD 按钮由各自的桌面和触控布局直接控制大小。
func _mark_compact_hud_controls() -> void:
	var compact: Array[Node] = []
	if _guide_wrap != null:
		compact.append(_guide_wrap)
	if _map_filter_bar != null:
		compact.append(_map_filter_bar)
	if _map_district_bar != null:
		compact.append(_map_district_bar)
	if _map_ad_btn_wrap != null:
		compact.append(_map_ad_btn_wrap)
	for n in compact:
		n.set_meta(UiWidgets.NO_TOUCH_ENLARGE_META, true)


# 自动画质降档参数：连续 10 秒低于 30 FPS 才降一档（high→medium→low），只降不升。
# 阈值取 30 而不是 40：手机上 30 FPS 仍属可玩，40 会把偶发加载卡顿误判成性能不足。
const AUTO_QUALITY_LOW_FPS: float = 30.0
const AUTO_QUALITY_LOW_SECONDS: float = 10.0
const QUALITY_TIER_NAMES: Dictionary = {"high": "高清", "medium": "标准", "low": "流畅"}


func _apply_frame_limit() -> void:
	if not _script_run and _audio != null:
		Engine.max_fps = 10 if _in_background else _audio.frame_limit


func _tick_auto_graphics_quality(delta: float) -> void:
	if not _measure_fps:
		return
	if _auto_quality_locked or _audio == null or _city_view == null:
		return
	if _in_background or not _city_view.is_visible_in_tree() or (_panels != null and _panels.visible):
		_low_fps_seconds = 0.0
		return
	var fps: float = Engine.get_frames_per_second()
	if fps <= 0.0 or fps >= minf(AUTO_QUALITY_LOW_FPS, _audio.frame_limit * 0.85):
		_low_fps_seconds = 0.0
		return
	_low_fps_seconds += delta
	if _low_fps_seconds < AUTO_QUALITY_LOW_SECONDS:
		return
	_low_fps_seconds = 0.0
	var cur := _audio.effective_graphics_quality()
	var next_q: String = ""
	if cur == "high":
		next_q = "medium"
	elif cur == "medium":
		next_q = "low"
	else:
		# 已经是最低档，没有可降的档位：交还控制权，避免每 5 秒重复弹提示
		_auto_quality_locked = true
		return
	_audio.set_temporary_quality(next_q)
	_city_view.set_graphics_quality(next_q)
	_show_toast("检测到帧率偏低，已自动降低画质（%s→%s）。如需恢复请到设置里手动调整。" % [
		String(QUALITY_TIER_NAMES.get(cur, cur)), String(QUALITY_TIER_NAMES.get(next_q, next_q)),
	])


func _on_graphics_quality_selected(tier: String) -> void:
	_auto_quality_locked = true
	_low_fps_seconds = 0.0
	if _city_view != null:
		_city_view.set_graphics_quality(tier)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_in_background = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		_apply_frame_limit()
		if not _in_background:
			_refresh_auto_touch.call_deferred()
			if AudioSynth.is_mobile_platform() and is_node_ready():
				_on_vp_size_changed.call_deferred()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		Engine.time_scale = 1.0
		_autosave_before_exit()
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_autosave_before_exit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_mobile_back()
	elif what == NOTIFICATION_PREDELETE:
		Engine.time_scale = 1.0


func _handle_mobile_back() -> void:
	if UiWidgets.dismiss_active_popup():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		focused.release_focus()
		return
	if _intro_overlay != null and _intro_overlay.visible:
		_intro_overlay._finish()
		return
	if _panels != null and _panels.visible:
		if not _panels.is_mandatory_panel():
			_panels.close_panel()
		return
	if _dismiss_popover():
		return
	if _diorama_mode:
		_set_diorama_mode(false)
		return
	if _start_screen != null and _start_screen.visible:
		var diff_ov: Node = _start_screen.get_node_or_null("DifficultyPopoverOverlay")
		if diff_ov != null:
			diff_ov.queue_free()
			return
		if _start_wizard_step == 2:
			_set_start_wizard_step(1, true)
		elif _start_wizard_step == 1:
			_set_start_wizard_step(0, true)
		else:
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


func _set_start_safe_area(insets: Vector4) -> void:
	if _start_safe_root == null:
		return
	_start_safe_root.offset_left = insets.x
	_start_safe_root.offset_top = insets.y
	_start_safe_root.offset_right = -insets.z
	_start_safe_root.offset_bottom = -insets.w
	_sync_wizard_responsive_layout()


func _apply_mobile_safe_area() -> void:
	var pl: int = 0
	var pt: int = 0
	var pr: int = 0
	var pb: int = 0
	if DisplayServer.get_name() != "headless" and AudioSynth.is_mobile_platform():
		var win_rect: Rect2i = Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var pad: Dictionary = compute_safe_area_insets(DisplayServer.get_display_safe_area(), win_rect, get_viewport_rect().size)
		pl = clampi(int(round(float(pad["left"]))), 0, 140)
		pt = clampi(int(round(float(pad["top"]))), 0, 120)
		pr = clampi(int(round(float(pad["right"]))), 0, 140)
		pb = clampi(int(round(float(pad["bottom"]))), 0, 120)
	_layout_safe_area(pl, pt, pr, pb)


func _layout_safe_area(pl: int, pt: int, pr: int, pb: int) -> void:
	_safe_insets = Vector4(pl, pt, pr, pb)
	if _intro_overlay != null:
		_intro_overlay.call("apply_safe_area", _safe_insets)
	if _celebration != null:
		_celebration.apply_safe_area(_safe_insets)
	var is_touch: bool = ThemeFactory.touch_mode_active
	var vp_w_sa: float = get_viewport_rect().size.x - pl - pr
	if _panels != null:
		_panels.set_safe_insets(_safe_insets)
	var compact := is_touch and vp_w_sa <= 1180.0
	if _compact_dock != compact:
		_compact_dock = compact
		if state != null and _btn_market != null:
			_refresh_dock_labels()
	_top_hud_compact = vp_w_sa > 100.0 and vp_w_sa < 1240.0
	_top_hud_ultra = vp_w_sa > 100.0 and vp_w_sa < 1060.0
	_set_start_safe_area(_safe_insets)
	var top_bar_h: int = 56 if is_touch else 48
	if _top_hud_margin != null:
		_top_hud_margin.offset_bottom = 8 + top_bar_h + pt
		_top_hud_margin.add_theme_constant_override("margin_left", 14 + pl)
		_top_hud_margin.add_theme_constant_override("margin_right", 14 + pr)
		_top_hud_margin.add_theme_constant_override("margin_top", 8 + pt)
	if _top_row != null:
		_top_row.add_theme_constant_override("separation", 3 if _top_hud_compact else 6)
	if _lbl_era != null:
		_lbl_era.visible = not _top_hud_compact
		# 桌面端显示精简年代短名且不设省略裁切（避免 OVERRUN_TRIM_ELLIPSIS 把最小宽度归零压扁）；触屏端限宽防顶出安全区。
		_lbl_era.clip_text = is_touch
		_lbl_era.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if is_touch else TextServer.OVERRUN_NO_TRIMMING
		_lbl_era.custom_minimum_size.x = clampf(vp_w_sa - 1130.0, 146.0, 320.0) if is_touch else 0.0
	if _lbl_cash != null and _cash_initialized:
		_update_cash_label()
	if _year_prog_bar != null:
		_year_prog_bar.visible = not _top_hud_compact
	if _streak_pill != null and _top_hud_compact:
		_streak_pill.visible = false
	if _btn_hide_ui != null:
		_btn_hide_ui.visible = not _top_hud_ultra
	if _btn_autopilot != null:
		_btn_autopilot.custom_minimum_size = Vector2((44 if is_touch else 34) if _top_hud_compact else 56, 44 if is_touch else 28)
		_refresh_autopilot_ui()
	if _lbl_rep != null and state != null:
		_lbl_rep.text = ("★%s" % state.fmt_rep()) if _top_hud_ultra else (("★%s·Lv.%d" % [state.fmt_rep(), state.office_tier]) if _top_hud_compact else ("★ 声望 %s · %s" % [state.fmt_rep(), "已上市" if state.ipo_completed else "Lv.%d总部" % state.office_tier]))
	if _guide_wrap != null:
		var gw_top: int = (74 if active_view == "office" else (130 if is_touch else 104)) + pt
		var gw_w: float = minf(420.0, maxf(240.0, vp_w_sa - 28.0))
		_guide_wrap.offset_left = 14 + pl
		_guide_wrap.offset_right = 14 + pl + int(round(gw_w))
		_guide_wrap.offset_top = gw_top
		_guide_wrap.offset_bottom = gw_top
		if _guide_card != null:
			_guide_card.custom_minimum_size = Vector2(gw_w, 0.0)
			_guide_card.size.y = 0.0
		_guide_wrap.queue_sort()
	if _map_filter_bar != null:
		_map_filter_bar.offset_left = 14 + pl
		_map_filter_bar.offset_right = (420 if is_touch else 368) + pl
		_map_filter_bar.offset_top = (72 if is_touch else 64) + pt
		_map_filter_bar.offset_bottom = (122 if is_touch else 96) + pt
		_map_filter_capsule_btn.custom_minimum_size.y = TOUCH_TARGET_PX if is_touch else 24
		_map_filter_capsule_btn.add_theme_font_size_override("font_size", 15 if is_touch else 12)
		for qfb in [_map_quick_vacant_btn, _map_quick_own_btn]:
			if qfb != null:
				(qfb as Button).custom_minimum_size.y = TOUCH_TARGET_PX if is_touch else 24
				(qfb as Button).add_theme_font_size_override("font_size", 14 if is_touch else 11)
	if _map_filter_popup != null:
		_map_filter_popup.offset_left = 14 + pl
		_map_filter_popup.offset_right = (394 if is_touch else 234) + pl
		_map_filter_popup.offset_top = (130 if is_touch else 100) + pt
		_map_filter_popup.offset_bottom = (330 if is_touch else 340) + pt
		_filter_grid.columns = 2 if is_touch else 1
		for entry: Button in _map_filter_btns.values():
			entry.custom_minimum_size.y = TOUCH_TARGET_PX if is_touch else 26
			entry.add_theme_font_size_override("font_size", 15 if is_touch else 12)
	var narrow_map_top: bool = vp_w_sa < 840.0
	if _map_district_bar != null:
		var drawer_shift: int = 452 if (_panels != null and _panels.is_drawer_open() and not is_touch and get_viewport_rect().size.x >= 1220.0) else 0
		if narrow_map_top:
			_map_district_bar.offset_left = 14 + pl - get_viewport_rect().size.x
			_map_district_bar.offset_right = -14 - pr
			_map_district_bar.offset_top = ((128 if is_touch else 102) + pt)
			_map_district_bar.offset_bottom = ((176 if is_touch else 134) + pt)
		else:
			_map_district_bar.offset_left = (-410 if is_touch else -382) - pr - drawer_shift
			_map_district_bar.offset_right = -14 - pr - drawer_shift
			_map_district_bar.offset_top = (72 if is_touch else 100) + pt
			_map_district_bar.offset_bottom = (124 if is_touch else 132) + pt
		for db_t in _map_district_btns.values():
			if db_t is Button:
				(db_t as Button).custom_minimum_size.y = TOUCH_TARGET_PX if is_touch else 24.0
				(db_t as Button).add_theme_font_size_override("font_size", 14 if is_touch else 11)
	var ad_top_base: int = (316 if is_touch else 308) if SHOW_ERA_CARD else (132 if is_touch else 140)
	if is_touch and narrow_map_top:
		ad_top_base = 188
	if _map_ad_btn_wrap != null:
		_map_ad_btn_wrap.offset_left = -216 - pr
		_map_ad_btn_wrap.offset_right = -14 - pr
		_map_ad_btn_wrap.offset_top = ad_top_base + pt
		_map_ad_btn_wrap.offset_bottom = ad_top_base + (50 if is_touch else 32) + pt
		_map_ad_btn.custom_minimum_size.y = TOUCH_TARGET_PX if is_touch else 26
		_map_ad_btn.add_theme_font_size_override("font_size", 14 if is_touch else 12)
		_map_ad_slogan_edit.custom_minimum_size.y = TOUCH_TARGET_PX if is_touch else 26
	if _map_ad_popover != null:
		_map_ad_popover.offset_left = (-354 if is_touch else -270) - pr
		_map_ad_popover.offset_right = -14 - pr
		_map_ad_popover.offset_top = (72 if is_touch else ad_top_base) + pt
		_popover_bottom = get_viewport_rect().size.y - 78.0 - pb
		_sync_map_ad_popover_height()
		if is_touch and _map_ad_tools_box != null:
			UiWidgets.allow_touch_scroll(_map_ad_tools_box.get_parent())
	if _autopilot_popover != null:
		var ap_w: float = minf(414.0 if is_touch else 368.0, maxf(260.0, vp_w_sa - 28.0 - float(pl + pr)))
		_autopilot_popover.offset_right = -14 - pr
		_autopilot_popover.offset_left = _autopilot_popover.offset_right - ap_w
		_autopilot_popover.offset_top = (72 if is_touch else 60) + pt
		_autopilot_popover.offset_bottom = minf(_popover_bottom, (522 if is_touch else 478) + pt)
	if _zoom_pod != null:
		_zoom_pod.offset_left = (-74 if is_touch else -58) - pr
		_zoom_pod.offset_right = -14 - pr
		_zoom_pod.offset_top = (-368 if is_touch else -274) - pb
		_zoom_pod.offset_bottom = -66 - pb
	if _cmd_strip != null:
		_cmd_strip.offset_left = -280 - pr
		_cmd_strip.offset_right = -80 - pr
		_cmd_strip.offset_top = 62 + pt
		_cmd_strip.offset_bottom = 96 + pt
	if _era_card != null:
		_era_card.offset_left = -380 - pr
		_era_card.offset_right = -14 - pr
		_era_card.offset_top = 140 + pt
		_era_card.offset_bottom = 300 + pt
	if _dock_center != null:
		_dock_center.offset_left = 14 + pl
		_dock_center.offset_right = (-236 if is_touch else -212) - pr
		_dock_center.offset_top = (-64 if is_touch else -56) - pb
		_dock_center.offset_bottom = -10 - pb
	if _turn_pod != null:
		_turn_pod.offset_left = (-228 if is_touch else -204) - pr
		_turn_pod.offset_right = -14 - pr
		_turn_pod.offset_top = (-66 if is_touch else -58) - pb
		_turn_pod.offset_bottom = -10 - pb
	if _btn_advance_month != null:
		_btn_advance_month.custom_minimum_size.x = 118.0 if is_touch else 98.0
	if _diorama_exit_btn != null:
		_diorama_exit_btn.offset_left = -124 - pr
		_diorama_exit_btn.offset_right = -16 - pr
		_diorama_exit_btn.offset_top = -48 - pb
		_diorama_exit_btn.offset_bottom = -14 - pb
	if _toast_stack != null:
		_toast_stack.offset_left = -396.0 - float(pr)
		_toast_stack.offset_right = -14.0 - float(pr)
		_toast_stack.offset_top = -256.0 - float(pb)
		_toast_stack.offset_bottom = -78.0 - float(pb)
	if _twin_city_capsule != null:
		_twin_city_capsule.offset_left = 14 + pl
		_twin_city_capsule.offset_top = (-142 if is_touch else -126) - pb
		_twin_city_capsule.offset_bottom = (-88 if is_touch else -76) - pb
	_layout_short_war_strip()
	if _office_view != null:
		_office_view.apply_safe_area(pl, pt, pr, pb)
	if _banner_panel != null:
		var banner_wrap := _banner_panel.get_parent() as Control
		banner_wrap.offset_top = 96 + pt
		banner_wrap.offset_bottom = 152 + pt
		banner_wrap.offset_right = -350 - pr
	_reposition_toast()


func _layout_short_war_strip() -> void:
	if _short_war_strip == null:
		return
	var touch := ThemeFactory.touch_mode_active
	var width := get_viewport_rect().size.x
	var safe_width := width - _safe_insets.x - _safe_insets.z
	var top := 62.0 + _safe_insets.y
	var left := width * 0.30
	var right := width * 0.69
	if touch or safe_width < 1240.0:
		# 与广告并排，避免矮屏下移广告后又挡住缩放工具。左右浮卡展开时也预留反击热区。
		top = _map_district_bar.offset_bottom + 8.0
		right = width - _safe_insets.z - 14.0
		for tool: Control in [_map_ad_btn_wrap, _map_ad_popover, _autopilot_popover]:
			if tool.visible:
				right = minf(right, width + tool.offset_left - 8.0)
		left = maxf(_safe_insets.x + 14.0, minf(_guide_wrap.offset_right + 8.0, right - 420.0))
	_short_war_strip.offset_left = left
	_short_war_strip.offset_right = right
	_short_war_strip.offset_top = top
	_short_war_strip.offset_bottom = top + (48 if touch else 30)


func _process(delta: float) -> void:
	if DisplayServer.get_name() != "headless":
		PlatformBridge.run_callbacks()
	_tick_auto_graphics_quality(delta)
	_cam_level_tick += delta
	if _cam_level_tick >= 0.25:
		_cam_level_tick = 0.0
		_refresh_camera_level_ui()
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
			_refresh_milestone_ribbon()
	if not _routine_toasts.is_empty():
		_step_routine_toasts(delta)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and _audio != null and _audio.observe_touch(event):
		_refresh_auto_touch.call_deferred()
	if _map_filter_popup == null or not _map_filter_popup.is_visible_in_tree():
		return
	var left_click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if (left_click or event is InputEventScreenTouch) and event.pressed:
		if not _map_filter_popup.get_global_rect().has_point(event.position) and not _map_filter_bar.get_global_rect().has_point(event.position):
			# 同次按下的模拟鼠标与原生触控都由菜单消费，避免穿透到地标。
			_toggle_map_filter_popup.call_deferred(false)
			get_viewport().set_input_as_handled()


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
		if _panels != null and _panels.visible:
			return
		if foc == _founder_input and foc != null:
			if kc == KEY_ESCAPE:
				foc.release_focus()
				get_viewport().set_input_as_handled()
			return
		if kc in [KEY_ENTER, KEY_KP_ENTER]:
			if _start_wizard_step == 0:
				if _btn_title_continue != null and not _btn_title_continue.disabled:
					_on_load_game()
				else:
					_set_start_wizard_step(1, true)
				get_viewport().set_input_as_handled()
			elif _start_wizard_step == 1:
				_set_start_wizard_step(2, true)
				get_viewport().set_input_as_handled()
			elif _start_wizard_step == 2 and not (foc is LineEdit):
				_on_start_new_game()
				get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE:
			var diff_ov_k: Node = _start_screen.get_node_or_null("DifficultyPopoverOverlay")
			if diff_ov_k != null:
				diff_ov_k.queue_free()
				get_viewport().set_input_as_handled()
			elif _start_wizard_step == 2:
				_set_start_wizard_step(1, true)
				get_viewport().set_input_as_handled()
			elif _start_wizard_step == 1:
				_set_start_wizard_step(0, true)
				get_viewport().set_input_as_handled()
		return
	if kc == KEY_ESCAPE and _dismiss_popover():
		if _audio != null:
			_audio.play_sfx("click")
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_ESCAPE and state != null and (_panels == null or not _panels.visible):
		_open_ui_panel("settings")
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
			_open_ui_panel("report", 4 if state != null and not TradeContracts.active(state).is_empty() else 0)
		get_viewport().set_input_as_handled()
	elif kc == KEY_M:
		if _panels.visible and _panels.get("_current_panel") == "inbox":
			_panels.close_panel()
		elif not _panels.visible:
			_open_ui_panel("inbox")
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
	elif kc == KEY_G:
		if _panels.visible and _panels.get("_current_panel") == "global_trade":
			_panels.close_panel()
		elif not _panels.visible:
			_open_ui_panel("global_trade")
		get_viewport().set_input_as_handled()
	elif kc == KEY_C:
		if _panels.visible and _panels.get("_current_panel") == "commercial":
			_panels.close_panel()
		elif not _panels.visible:
			_open_ui_panel("commercial")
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
	elif kc == KEY_SPACE and not _panels.visible and not _has_open_popover():
		if event.ctrl_pressed:
			_on_advance_quarter(12)
		elif event.shift_pressed:
			_on_advance_quarter(3)
		else:
			_on_advance_month()
		get_viewport().set_input_as_handled()


func _dismiss_popover() -> bool:
	if _map_filter_popup != null and _map_filter_popup.visible:
		_toggle_map_filter_popup(false)
		return true
	if _map_ad_popover != null and _map_ad_popover.visible:
		if _map_ad_tools_box != null and _map_ad_tools_box.visible:
			_set_ad_tools_open(false)
		else:
			_toggle_map_ad_popover(false)
		return true
	if _autopilot_popover != null and _autopilot_popover.visible:
		_toggle_autopilot_popover(false)
		return true
	return _office_view != null and _office_view.visible and _office_view.close_staff_popover()


func _has_open_popover() -> bool:
	if _map_filter_popup != null and _map_filter_popup.visible:
		return true
	if _map_ad_popover != null and _map_ad_popover.visible:
		return true
	if _autopilot_popover != null and _autopilot_popover.visible:
		return true
	if _office_view != null and _office_view.visible and _office_view.has_open_staff_popover():
		return true
	return false


# ==============================================================================
# Design System V2.8 核心入口三幕视窗：
#   Step 0 (#16)：主菜单标题首屏（金秋中关村主视觉 + 左侧古铜铆钉暖麻悬浮菜单 + 底部状态栏）
#   Step 1 (#24)：图1 全屏古铜铆钉暖麻五角色立绘档案展板（大尺寸半身像 + 时代剧本 + 硬核/无尽）
#   Step 2 (#25)：图2 实时 3D 中关村沙盘实景衬底 + 四大初创总部彩绘建筑展台弹窗 + 字号挂牌
# ==============================================================================
func _is_automated_test_run() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	for arg in OS.get_cmdline_args():
		if String(arg) == "--script" or String(arg).ends_with(".gd"):
			return true
	return false


func _build_start_screen() -> void:
	_start_screen = Control.new()
	_start_screen.hide()
	_start_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_start_screen)

	_start_bg_rect = ColorRect.new()
	_start_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_start_bg_rect.color = ThemeFactory.COL_DARK_CARD
	_start_screen.add_child(_start_bg_rect)

	var key_tex: Texture2D = ThemeFactory.get_title_key_art_tex()
	if key_tex != null:
		_start_kv_tex = TextureRect.new()
		_start_kv_tex.texture = key_tex
		_start_kv_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_start_kv_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_start_kv_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_start_kv_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_start_kv_tex.modulate = Color.WHITE
		_start_screen.add_child(_start_kv_tex)

	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(0.06, 0.11, 0.18, 0.0),
		Color(0.06, 0.11, 0.18, 0.02),
		Color(ThemeFactory.COL_BRAND_NAVY, 0.04),
		Color(ThemeFactory.COL_BRAND_NAVY, 0.16),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	var gtex: GradientTexture2D = GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	_start_kv_shade = TextureRect.new()
	_start_kv_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_kv_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_start_kv_shade.texture = gtex
	_start_kv_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_start_kv_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_start_screen.add_child(_start_kv_shade)

	# 背景保持全屏，交互层统一避开刘海和系统手势区。
	_start_safe_root = Control.new()
	_start_safe_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_safe_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_start_screen.add_child(_start_safe_root)

	_build_title_menu_subview()
	_build_wizard_step1_subview()
	_build_wizard_step2_subview()

	# 确保隐藏步的卡片在首帧也有精确视口内矩形（100% 兼容无头 E2E 视口边界断言）
	_start_safe_root.resized.connect(_prelayout_hidden_wizard_views)
	call_deferred("_prelayout_hidden_wizard_views")

	_select_protagonist("speculator")
	_select_starter_office(1)
	_select_scenario("1984", false)


func _prelayout_hidden_wizard_views() -> void:
	if _start_screen == null:
		return
	var vp_sz: Vector2 = _start_safe_root.size
	if vp_sz.x < 100.0 or vp_sz.y < 100.0:
		vp_sz = get_viewport_rect().size
	if vp_sz.x < 100.0:
		vp_sz = Vector2(1366.0, 820.0)
	if _wizard_step1_root != null and not _wizard_step1_root.visible:
		_wizard_step1_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _wizard_board_shell != null and not _wizard_board_shell.visible:
		_wizard_board_shell.position = Vector2(24.0, 14.0)
		var board_sz: Vector2 = Vector2(maxf(400.0, vp_sz.x - 48.0), maxf(360.0, vp_sz.y - 28.0))
		_wizard_board_shell.set_deferred("size", board_sz)
		if _wizard_step1_view != null:
			var n_p: int = _wizard_step1_view.get_child_count()
			if n_p > 0:
				var avail_w: float = board_sz.x - 40.0
				var cw_p: float = maxf(188.0, (avail_w - 10.0 * float(n_p - 1)) / float(n_p))
				for pi in range(n_p):
					var pw: Control = _wizard_step1_view.get_child(pi) as Control
					if pw != null:
						pw.position = Vector2(float(pi) * (cw_p + 10.0), 0.0)
						pw.size = Vector2(cw_p, maxf(280.0, board_sz.y - 190.0))
	if _wizard_step2_view != null and not _wizard_step2_view.visible:
		_wizard_step2_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var idx_o: int = 0
		var cnt_o: int = maxi(1, _starter_office_cards.size())
		var modal_w: float = minf(1160.0, vp_sz.x - 56.0)
		var cw_o: float = (modal_w - 44.0 - 12.0 * float(cnt_o - 1)) / float(cnt_o)
		var base_x: float = (vp_sz.x - modal_w) * 0.5 + 22.0
		for b_off in _starter_office_cards.values():
			var ctrl_o: Control = b_off as Control
			if ctrl_o != null:
				ctrl_o.global_position = Vector2(base_x + float(idx_o) * (cw_o + 12.0), 118.0)
				ctrl_o.set_deferred("size", Vector2(cw_o, minf(430.0, vp_sz.y - 240.0)))
				idx_o += 1


func _make_brand_crest_plaque(compact: bool = false) -> PanelContainer:
	# Opt1 统一日间瓷白品牌主铭牌（高质感浅瓷底 + 建筑钢蓝/鎏金细边）
	var plaque: PanelContainer = PanelContainer.new()
	var outer_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_AGENCY, 16 if not compact else 12, 2, 12 if not compact else 8, 10 if not compact else 6, 10)
	outer_sb.border_width_bottom = 3
	plaque.add_theme_stylebox_override("panel", outer_sb)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	plaque.add_child(hb)
	var emb_tex: Texture2D = ThemeFactory.get_brand_emblem_tex()
	if emb_tex != null:
		var etr: TextureRect = TextureRect.new()
		etr.texture = emb_tex
		etr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		etr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		etr.custom_minimum_size = Vector2(36, 36) if compact else Vector2(48, 48)
		etr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(etr)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	hb.add_child(vb)
	var trow: HBoxContainer = HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	vb.add_child(trow)
	trow.add_child(UiWidgets.make_label("创业之路", 22 if compact else 32, ThemeFactory.COL_TEXT, true))
	if not compact:
		var seal: PanelContainer = PanelContainer.new()
		seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		seal.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_BORDER, 7, 1, 8, 2))
		seal.add_child(UiWidgets.make_label("V" + String(ProjectSettings.get_setting("application/config/version", "4.0.0")).left(3), 11, Color.WHITE, true))
		trow.add_child(seal)
	vb.add_child(UiWidgets.make_label("中关村启示录 · 1984—2026+" if not compact else "中关村创业经营模拟 · 1984—2026", 11, ThemeFactory.COL_GOLD_DARK, true))
	return plaque


func _build_title_menu_subview() -> void:
	# 对照设计图 #16：左侧悬浮古铜暖麻主菜单面板 + 底部深墨绿系统状态栏
	_title_menu_view = Control.new()
	_title_menu_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_menu_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_start_safe_root.add_child(_title_menu_view)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.anchor_left = 0.0
	left_col.anchor_top = 0.5
	left_col.anchor_bottom = 0.5
	left_col.offset_left = 54
	left_col.offset_right = 434
	left_col.offset_top = -275
	left_col.offset_bottom = 255
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 12)
	_title_menu_view.add_child(left_col)

	left_col.add_child(_make_brand_crest_plaque(false))

	var menu_shell: UiWidgets.BrassModalShell = UiWidgets.BrassModalShell.new(ThemeFactory.COL_SURFACE, 18, 16)
	left_col.add_child(menu_shell)
	var mvb: VBoxContainer = VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 9)
	menu_shell.add_child(mvb)

	# 1. 一级核心高亮按钮：继续经营
	_btn_title_continue = Button.new()
	_btn_title_continue.custom_minimum_size = Vector2(0, 54)
	_btn_title_continue.text = ""
	ThemeFactory.style_role_button(_btn_title_continue, "gold", 8)
	UiWidgets.attach_button_juice(_btn_title_continue)
	_btn_title_continue.pressed.connect(_on_load_game)
	mvb.add_child(_btn_title_continue)
	var cont_vb: VBoxContainer = VBoxContainer.new()
	cont_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	cont_vb.add_theme_constant_override("separation", 1)
	cont_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_title_continue.add_child(cont_vb)
	var cont_t: Label = UiWidgets.make_label("▶  继续经营", 15, ThemeFactory.COL_BRAND_NAVY, true)
	_lbl_title_continue_main = cont_t
	cont_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cont_t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cont_vb.add_child(cont_t)
	_lbl_title_continue_sub = UiWidgets.make_label("读取最近一次中关村经营进度", 11, ThemeFactory.COL_BRAND_NAVY_RAISED)
	_lbl_title_continue_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_title_continue_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cont_vb.add_child(_lbl_title_continue_sub)

	# 2. 开启新创业征程（进入图1 #24）
	var b_new_run: Button = UiWidgets.make_icon_button("★  开启新创业征程", "company", 0)
	_btn_title_new_run = b_new_run
	b_new_run.custom_minimum_size = Vector2(0, 44)
	b_new_run.add_theme_font_override("font", ThemeFactory.get_bold_font())
	b_new_run.add_theme_font_size_override("font_size", 15)
	ThemeFactory.style_role_button(b_new_run, "positive", 8)
	b_new_run.pressed.connect(func() -> void: _set_start_wizard_step(1, true))
	mvb.add_child(b_new_run)

	for m_it in [
		{"t": "多槽位存档管理", "ic": "save", "cb": func() -> void: _open_ui_panel("saves")},
		{"t": "中关村创业名人堂", "ic": "report", "cb": func() -> void: _open_ui_panel("hall_of_fame", 0)},
		{"t": "观赏四十三载历史画卷", "ic": "news", "cb": _show_intro_scroll},
		{"t": "系统设置", "ic": "settings", "cb": func() -> void: _open_ui_panel("settings")},
	]:
		var bm: Button = UiWidgets.make_icon_button(String(m_it["t"]), String(m_it["ic"]), 0)
		bm.custom_minimum_size = Vector2(0, 38)
		UiWidgets.style_console_key(bm, false, ThemeFactory.COL_GOLD, false)
		bm.pressed.connect(m_it["cb"])
		mvb.add_child(bm)

	var bot_split: HBoxContainer = HBoxContainer.new()
	bot_split.add_theme_constant_override("separation", 8)
	mvb.add_child(bot_split)
	var b_cred: Button = Button.new()
	b_cred.text = "关于与致谢"
	b_cred.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_cred.custom_minimum_size = Vector2(0, 36)
	UiWidgets.style_console_key(b_cred, false, ThemeFactory.COL_PRIMARY, false)
	UiWidgets.attach_button_juice(b_cred)
	b_cred.pressed.connect(func() -> void: _open_ui_panel("credits"))
	bot_split.add_child(b_cred)

	var b_exit_m: Button = Button.new()
	b_exit_m.text = "退出游戏"
	b_exit_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_exit_m.custom_minimum_size = Vector2(0, 36)
	UiWidgets.style_console_key(b_exit_m, false, ThemeFactory.COL_RED, false)
	UiWidgets.attach_button_juice(b_exit_m)
	b_exit_m.pressed.connect(func() -> void: get_tree().quit())
	bot_split.add_child(b_exit_m)

	# 底部 100% 深炭绿系统与版本状态栏（对照设计图 #16 底部状态条）
	var status_bar: PanelContainer = PanelContainer.new()
	status_bar.anchor_left = 0.0
	status_bar.anchor_right = 1.0
	status_bar.anchor_top = 1.0
	status_bar.anchor_bottom = 1.0
	status_bar.offset_top = -34
	status_bar.offset_bottom = 0
	var sb_st: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_HUD_BORDER, 0, 0, 24, 6)
	sb_st.border_width_top = 1
	status_bar.add_theme_stylebox_override("panel", sb_st)
	_title_menu_view.add_child(status_bar)
	var st_hb: HBoxContainer = HBoxContainer.new()
	status_bar.add_child(st_hb)
	var plat_txt: String = "● Steamworks 已连接 · 云存档同步正常" if PlatformBridge.is_steam_active() else "● 1984–2026 中关村创业史诗 · 本地多槽位存档保护"
	var l_plat: Label = UiWidgets.make_label(plat_txt, 12, ThemeFactory.COL_PRIMARY if PlatformBridge.is_steam_active() else ThemeFactory.COL_HUD_TEXT, true)
	st_hb.add_child(l_plat)
	# 对照设计图 #16 底部『系统与版本状态栏』：左状态 / 中标题副标 / 右版本
	var st_spc: Control = Control.new()
	st_spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_spc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_hb.add_child(st_spc)
	st_hb.add_child(UiWidgets.make_label("商业帝国 · 四十三载科技创业史", 12, ThemeFactory.COL_HUD_MUTED, true))
	st_hb.add_child(UiWidgets.make_label("Startup Road v%s" % String(ProjectSettings.get_setting("application/config/version", "4.0.0")), 12, ThemeFactory.COL_GOLD_DARK, true))


func _build_wizard_step1_subview() -> void:
	# 对照设计图 #24（图1 / image_876fb2.png）：底层实时 3D 中关村街景 + 古铜铆钉暖麻大画框 + 5 张无内框半身立绘档案卡
	var margin1: MarginContainer = MarginContainer.new()
	_wizard_step1_root = margin1
	margin1.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin1.add_theme_constant_override("margin_left", 14)
	margin1.add_theme_constant_override("margin_right", 14)
	margin1.add_theme_constant_override("margin_top", 12)
	margin1.add_theme_constant_override("margin_bottom", 12)
	_start_safe_root.add_child(margin1)

	var board: UiWidgets.BrassModalShell = UiWidgets.BrassModalShell.new(ThemeFactory.COL_SURFACE, 14, 10)
	_wizard_board_shell = board
	margin1.add_child(board)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	board.add_child(vb)

	# 1. 顶栏：八角雕花古铜《创业之路》铭牌 + ①→②→③ 三步向导胶囊 + 时代剧本三联胶囊槽 + [?] [✕]
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 5)
	vb.add_child(top_bar)
	var crest_w1: UiWidgets.OctagonalBrandCrest = UiWidgets.OctagonalBrandCrest.new("创业之路", "中关村四十三载创业传奇 · 1984—2026")
	_founder_crest = crest_w1
	crest_w1.custom_minimum_size = Vector2(170, 46)
	top_bar.add_child(crest_w1)

	var step_spc_l: Control = Control.new()
	step_spc_l.custom_minimum_size = Vector2(2, 0)
	top_bar.add_child(step_spc_l)

	_btn_wizard_step1 = Button.new()
	_btn_wizard_step1.text = "① 选择创业角色"
	_btn_wizard_step1.custom_minimum_size = Vector2(104, 32)
	_btn_wizard_step1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_wizard_step1.pressed.connect(func() -> void: _set_start_wizard_step(1, true))
	UiWidgets.attach_button_juice(_btn_wizard_step1)
	top_bar.add_child(_btn_wizard_step1)

	top_bar.add_child(UiWidgets.make_label("→", 13, ThemeFactory.COL_GOLD, true))

	_btn_wizard_step2 = Button.new()
	_btn_wizard_step2.text = "② 选定初创办公楼"
	_btn_wizard_step2.custom_minimum_size = Vector2(114, 32)
	_btn_wizard_step2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_wizard_step2.pressed.connect(func() -> void: _set_start_wizard_step(2, true))
	UiWidgets.attach_button_juice(_btn_wizard_step2)
	top_bar.add_child(_btn_wizard_step2)

	top_bar.add_child(UiWidgets.make_label("→", 13, ThemeFactory.COL_MUTED, true))

	_btn_wizard_step3 = Button.new()
	_btn_wizard_step3.text = "③ 挂牌成立"
	_btn_wizard_step3.tooltip_text = "前往选址与公司字号挂牌页"
	_btn_wizard_step3.custom_minimum_size = Vector2(80, 32)
	_btn_wizard_step3.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_wizard_step3.pressed.connect(func() -> void:
		_set_start_wizard_step(2, true)
		if _company_input != null and not ThemeFactory.touch_mode_active:
			_company_input.call_deferred("grab_focus")
	)
	UiWidgets.attach_button_juice(_btn_wizard_step3)
	top_bar.add_child(_btn_wizard_step3)

	var sp_top: Control = Control.new()
	sp_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp_top)

	var scen_track: PanelContainer = PanelContainer.new()
	scen_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var scen_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 15, 1, 3, 2, 0)
	scen_track.add_theme_stylebox_override("panel", scen_sb)
	top_bar.add_child(scen_track)
	var scen_hb: HBoxContainer = HBoxContainer.new()
	scen_hb.add_theme_constant_override("separation", 2)
	scen_track.add_child(scen_hb)
	_scenario_btns.clear()
	var sc_defs_ui: Array = [
		{"id": "1984", "t": "1984 拓荒", "tip": "经典 43 年完整史诗：从 1984 电子一条街代理掘金走向 AI 算力巅峰"},
		{"id": "1995", "t": "1995 短篇", "tip": "192 个月短剧本（1995—2010）：开局自带小团队与 V1 自研软件，冲刺 PC 与门户黄金时代"},
		{"id": "2000", "t": "2000 互联", "tip": "千禧门户与软件时代直开：高起步资金与成熟人才库，直面科网泡沫博弈"},
		{"id": "2010", "t": "2010 移动", "tip": "智能手机与云计算风口直开：高资本密度与现代地标群激烈竞逐"},
		{"id": "commercial_counter", "t": "柜台挑战", "tip": "36 个月限定挑战：先让柜台活下来，再完成首款自研产品"},
		{"id": "commercial_bubble", "t": "泡沫挑战", "tip": "48 个月互联网泡沫：扩张、团队与现金流不能同时失守"},
		{"id": "commercial_supply", "t": "供应链挑战", "tip": "48 个月硬件供应链：降本、交付、海外供应与国产替代"},
	]
	for si in range(sc_defs_ui.size()):
		if si > 0:
			scen_hb.add_child(UiWidgets.make_v_divider(Color(0.50, 0.45, 0.36, 0.25), 18))
		var sc_it: Dictionary = sc_defs_ui[si]
		var sid: String = String(sc_it["id"])
		var bs: Button = Button.new()
		bs.text = String(sc_it["t"])
		bs.tooltip_text = String(sc_it["tip"])
		bs.custom_minimum_size = Vector2(74, 28)
		bs.pressed.connect(func() -> void: _select_scenario(sid))
		UiWidgets.attach_button_juice(bs)
		scen_hb.add_child(bs)
		_scenario_btns[sid] = bs

	var b_help_top: Button = Button.new()
	b_help_top.text = "?"
	b_help_top.tooltip_text = "观赏四十三载时代画卷与创业指引"
	b_help_top.custom_minimum_size = Vector2(28, 28)
	b_help_top.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiWidgets.style_console_key(b_help_top, false, ThemeFactory.COL_GOLD, true)
	UiWidgets.attach_button_juice(b_help_top)
	b_help_top.pressed.connect(_show_intro_scroll)
	top_bar.add_child(b_help_top)

	var b_close_top: Button = Button.new()
	b_close_top.text = "✕"
	b_close_top.tooltip_text = "返回主菜单"
	b_close_top.custom_minimum_size = Vector2(30, 30)
	b_close_top.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemeFactory.style_close_brass_button(b_close_top)
	UiWidgets.attach_button_juice(b_close_top)
	b_close_top.pressed.connect(func() -> void: _set_start_wizard_step(0, true))
	top_bar.add_child(b_close_top)

	# 顶栏下 1px 清爽分隔细线
	var top_div1: ColorRect = ColorRect.new()
	top_div1.color = ThemeFactory.COL_CARD_BORDER
	top_div1.custom_minimum_size = Vector2(0, 1)
	vb.add_child(top_div1)

	# 2. 创始人档案
	_founder_heading = UiWidgets.OrnamentalBannerHeader.new(
		"创业启航 · 01 创始人档案",
		"身世决定初始资源与特质，天赋可自由搭配"
	)
	vb.add_child(_founder_heading)

	# 3. 5 张跨骑顶签 + 双层描金框 + 无内框透明半身立绘角色卡（1:1 还原 image_876fb2.png）
	var row_scroll: ScrollContainer = ScrollContainer.new()
	_wizard_step1_scroll = row_scroll
	row_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	row_scroll.follow_focus = true
	row_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(row_scroll)

	var row: HBoxContainer = HBoxContainer.new()
	_wizard_step1_view = row
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	row_scroll.add_child(row)
	# 从总部页返回时，容器会先恢复可见性，再按安全区重新排版。
	row_scroll.resized.connect(_reveal_selected_founder, CONNECT_DEFERRED)
	row.resized.connect(_reveal_selected_founder, CONNECT_DEFERRED)

	var protag_ui_meta: Dictionary = {
		"heir": {
			"pill": ThemeFactory.COL_PRIMARY,
			"debt_k": "初始债务",
			"trait": "渠道销量 +5%",
		},
		"speculator": {
			"pill": ThemeFactory.COL_GOLD,
			"debt_k": "初始债务",
			"trait": "渠道销量 +12%",
		},
		"tsinghua": {
			"pill": ThemeFactory.COL_AGENCY,
			"debt_k": "初始债务",
			"trait": "研发提速 +18%",
		},
		"researcher": {
			"pill": ThemeFactory.COL_PURPLE,
			"debt_k": "低息贷",
			"trait": "研发 +12% · 销量 +4%",
		},
		"comeback": {
			"pill": ThemeFactory.COL_RED,
			"debt_k": "旧债",
			"trait": "销量 +18% · 研发 +5%",
		},
	}

	_protag_cards.clear()
	for p in data.protagonists:
		var pid: String = String(p["id"])
		var pmeta: Dictionary = protag_ui_meta.get(pid, {})
		var acc: Color = pmeta.get("pill", Color(String(p.get("accent_color", "#3B6E5C"))))

		var card_wrap: MarginContainer = MarginContainer.new()
		card_wrap.custom_minimum_size = Vector2(182, 0)
		card_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_wrap.add_theme_constant_override("margin_top", 2)
		card_wrap.add_theme_constant_override("margin_bottom", 2)
		row.add_child(card_wrap)

		var badge_txt_p: String = "%s · 声望%d" % [String(p["tag"]), int(p["reputation"])]
		var badge_fg_p: Color = ThemeFactory.COL_BRAND_NAVY if acc == ThemeFactory.COL_GOLD else Color.WHITE
		var card: UiWidgets.StraddlingBadgeCard = UiWidgets.StraddlingBadgeCard.new(
			badge_txt_p,
			acc,
			badge_fg_p,
			ThemeFactory.COL_CARD_BORDER,
			false,
			8,
			10
		)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		UiWidgets.bind_scroll_tap(card, func() -> void:
			if selected_protagonist != pid:
				_select_protagonist(pid)
		, func() -> void: _set_start_wizard_step(2, true))
		card_wrap.add_child(card)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var tl: Label = UiWidgets.make_label(String(p["title"]), 18, ThemeFactory.COL_TEXT, true)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(tl)

		var ptr: TextureRect = TextureRect.new()
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ptr.custom_minimum_size = Vector2(0, 88)
		ptr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ptr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(ptr)

		var cash_lbl_p: Label = UiWidgets.make_label(ThemeFactory.fmt_money(int(p["cash"])), 14, ThemeFactory.COL_TEXT, true)
		cash_lbl_p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var debt_v: int = int(p["debt"])
		var debt_lbl_p: Label = UiWidgets.make_label(ThemeFactory.fmt_money(debt_v) if debt_v > 0 else "无", 14, ThemeFactory.COL_TEXT, true)
		debt_lbl_p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var fin_strip: PanelContainer = PanelContainer.new()
		fin_strip.custom_minimum_size = Vector2(0, 50)
		fin_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fin_strip.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 6, 5))
		cv.add_child(fin_strip)
		var fhb: HBoxContainer = HBoxContainer.new()
		fhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fhb.add_theme_constant_override("separation", 4)
		fin_strip.add_child(fhb)
		var fv1: VBoxContainer = VBoxContainer.new()
		fv1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fv1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fv1.add_theme_constant_override("separation", 1)
		fhb.add_child(fv1)
		var fk1: Label = UiWidgets.make_label("启动资金", 11, ThemeFactory.COL_TEXT_SUB, true)
		fk1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fv1.add_child(fk1)
		fv1.add_child(cash_lbl_p)
		fhb.add_child(UiWidgets.make_v_divider(Color(0.50, 0.45, 0.36, 0.25), 26))
		var fv2: VBoxContainer = VBoxContainer.new()
		fv2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fv2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fv2.add_theme_constant_override("separation", 1)
		fhb.add_child(fv2)
		var fk2: Label = UiWidgets.make_label(String(pmeta.get("debt_k", "初始债务")), 11, ThemeFactory.COL_TEXT_SUB, true)
		fk2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fv2.add_child(fk2)
		fv2.add_child(debt_lbl_p)

		var trait_strip: PanelContainer = PanelContainer.new()
		trait_strip.custom_minimum_size = Vector2(0, 28)
		trait_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trait_strip.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_BORDER_LIGHT, 7, 1, 6, 4))
		cv.add_child(trait_strip)
		var trait_txt: String = String(pmeta.get("trait", "【身世特质】均衡实业底蕴"))
		var trait_l: Label = UiWidgets.make_label(trait_txt, 12, ThemeFactory.COL_TEXT, true)
		trait_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		trait_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		trait_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trait_strip.add_child(trait_l)

		# 底部按钮槽：未选中为居中紧凑按钮 [选择身世]，选中为通栏哑光古铜金 [✓ 当前已选身世]，右侧叠加 -12° 倾斜【★ 已通关】印章
		var act_slot: Control = Control.new()
		act_slot.custom_minimum_size = Vector2(0, TOUCH_TARGET_PX)
		act_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(act_slot)

		var btn_holder: HBoxContainer = HBoxContainer.new()
		btn_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn_holder.alignment = BoxContainer.ALIGNMENT_CENTER
		btn_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		act_slot.add_child(btn_holder)

		var pick_btn: Button = Button.new()
		pick_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		pick_btn.custom_minimum_size = Vector2(96, 32)
		pick_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pick_btn.pressed.connect(func() -> void:
			_select_protagonist(pid)
			if _audio != null:
				_audio.play_sfx("click")
		)
		UiWidgets.attach_button_juice(pick_btn)
		btn_holder.add_child(pick_btn)

		var clear_stamp: UiWidgets.AngledClearStamp = UiWidgets.AngledClearStamp.new("★ 已通关")
		clear_stamp.anchor_left = 1.0
		clear_stamp.anchor_right = 1.0
		clear_stamp.anchor_top = 0.0
		clear_stamp.anchor_bottom = 0.0
		clear_stamp.offset_left = -76
		clear_stamp.offset_right = -2
		clear_stamp.offset_top = 4
		clear_stamp.offset_bottom = 34
		clear_stamp.visible = false
		ptr.add_child(clear_stamp)

		_protag_cards[pid] = {
			"portrait": ptr,
			"card": card,
			"wrap": card_wrap,
			"pick_btn": pick_btn,
			"clear_badge": clear_stamp,
			"accent": acc,
			"base_cash": int(p["cash"]),
			"base_debt": debt_v,
			"cash_lbl": cash_lbl_p,
			"debt_lbl": debt_lbl_p,
		}

	# V2.8 统一空态块：角色档案缺失时给出可读提示，避免选角页整块留白
	if row.get_child_count() == 0:
		var empty_rs: PanelContainer = UiWidgets.make_empty_state(
			"暂无可选创业身世",
			"请检查游戏数据是否完整，或返回主菜单重新开始",
			"",
			true
		)
		empty_rs.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(empty_rs)

	_founder_controls = VBoxContainer.new()
	_founder_controls.add_theme_constant_override("separation", 8)
	vb.add_child(_founder_controls)
	_build_founder_controls(_founder_controls)

	var bot_div1: ColorRect = ColorRect.new()
	bot_div1.color = ThemeFactory.COL_CARD_BORDER
	bot_div1.custom_minimum_size = Vector2(0, 1)
	vb.add_child(bot_div1)

	# 4. 底部操作栏：← 返回主菜单 | 提示与硬核/无尽精巧开关 | [ENTER] + 深松青 [确认角色 · 进入下一步 →]
	var foot1: HBoxContainer = HBoxContainer.new()
	_wizard_foot1 = foot1
	foot1.add_theme_constant_override("separation", 10)
	vb.add_child(foot1)

	var b_back_menu: Button = Button.new()
	_wizard_back_menu_btn = b_back_menu
	b_back_menu.text = "← 返回主菜单"
	b_back_menu.custom_minimum_size = Vector2(126, 36)
	UiWidgets.style_console_key(b_back_menu, false, ThemeFactory.COL_GOLD, false)
	UiWidgets.attach_button_juice(b_back_menu)
	b_back_menu.pressed.connect(func() -> void: _set_start_wizard_step(0, true))
	foot1.add_child(b_back_menu)

	var tip1: Label = UiWidgets.make_label("选择身世后可自由搭配一项天赋。", 12, ThemeFactory.COL_TEXT)
	_lbl_wizard_mode_hint = tip1
	tip1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip1.clip_text = true
	tip1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot1.add_child(tip1)

	_wizard_foot1_spacer = Control.new()
	_wizard_foot1_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wizard_foot1_spacer.visible = false
	foot1.add_child(_wizard_foot1_spacer)

	_btn_hardcore_toggle = Button.new()
	_btn_hardcore_toggle.tooltip_text = "打开四档竞争难度详情（轻松 / 标准 / 挑战 / 硬核）：只调友商强度与银行利率，不扣减玩家现金"
	_btn_hardcore_toggle.custom_minimum_size = Vector2(78, 28)
	_btn_hardcore_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_hardcore_toggle.pressed.connect(func() -> void:
		if _audio != null:
			_audio.play_sfx("click")
		var host_d: Node = _start_screen if _start_screen != null else self
		var old_pop: Node = host_d.get_node_or_null("DifficultyPopoverOverlay")
		if old_pop != null:
			old_pop.queue_free()
			return
		var ov_d: ColorRect = ColorRect.new()
		ov_d.name = "DifficultyPopoverOverlay"
		ov_d.color = Color(0.0, 0.0, 0.0, 0.45)
		ov_d.set_anchors_preset(Control.PRESET_FULL_RECT)
		ov_d.mouse_filter = Control.MOUSE_FILTER_STOP
		var cc_d: CenterContainer = CenterContainer.new()
		cc_d.set_anchors_preset(Control.PRESET_FULL_RECT)
		ov_d.add_child(cc_d)
		var vp_w_d: float = get_viewport_rect().size.x
		var pop_c: PanelContainer = DifficultyPicker.build_popover(
			selected_difficulty, vp_w_d,
			func(did: String) -> void:
				selected_difficulty = did
				# v3.7 四档难度仅调节 NPC 与市场外部压力，不再启用旧版 hardcore_mode 玩家现金/破产惩罚
				selected_hardcore = false
				if _start_flow != null:
					_start_flow.select_difficulty(did)
				if _audio != null:
					_audio.play_sfx("click")
				_refresh_start_wizard_styles()
				if is_instance_valid(ov_d):
					ov_d.queue_free(),
			func() -> void:
				if is_instance_valid(ov_d):
					ov_d.queue_free()
		)
		pop_c.custom_minimum_size = Vector2(minf(820.0, vp_w_d - 32.0), 0.0)
		cc_d.add_child(pop_c)
		host_d.add_child(ov_d)
	)
	UiWidgets.attach_button_juice(_btn_hardcore_toggle)
	foot1.add_child(_btn_hardcore_toggle)

	_btn_endless_toggle = Button.new()
	_btn_endless_toggle.tooltip_text = "无尽长青模式：剧本收官后继续经营"
	_btn_endless_toggle.custom_minimum_size = Vector2(78, 28)
	_btn_endless_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_endless_toggle.pressed.connect(func() -> void:
		selected_endless = _start_flow.toggle_endless() if _start_flow != null else not selected_endless
		if _audio != null:
			_audio.play_sfx("click")
		_refresh_start_wizard_styles()
	)
	UiWidgets.attach_button_juice(_btn_endless_toggle)
	foot1.add_child(_btn_endless_toggle)

	_btn_challenge_toggle = Button.new()
	_btn_challenge_toggle.tooltip_text = "多周目挑战词条（点击循环切换）：常规 / 纯自研挑战（禁止签代理）/ 零借贷纯净（禁止银行新贷）"
	_btn_challenge_toggle.custom_minimum_size = Vector2(92, 28)
	_btn_challenge_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_challenge_toggle.pressed.connect(func() -> void:
		selected_challenge = _start_flow.cycle_challenge_mode() if _start_flow != null else ("pure_rd" if selected_challenge.is_empty() else ("no_loan" if selected_challenge == "pure_rd" else ""))
		if _audio != null:
			_audio.play_sfx("click")
		_refresh_start_wizard_styles()
	)
	UiWidgets.attach_button_juice(_btn_challenge_toggle)
	foot1.add_child(_btn_challenge_toggle)

	var enter_hint: Label = UiWidgets.make_label("回车确认", 11, ThemeFactory.COL_MUTED)
	_wizard_enter_hint = enter_hint
	enter_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot1.add_child(enter_hint)

	_btn_wizard_nav = Button.new()
	_btn_wizard_nav.text = "确认角色 · 进入下一步 →"
	_btn_wizard_nav.tooltip_text = "按回车键快速进入下一步"
	_btn_wizard_nav.custom_minimum_size = Vector2(196, 36)
	_btn_wizard_nav.add_theme_font_override("font", ThemeFactory.get_bold_font())
	_btn_wizard_nav.add_theme_font_size_override("font_size", 14)
	ThemeFactory.style_role_button(_btn_wizard_nav, "agency", 8)
	UiWidgets.attach_button_juice(_btn_wizard_nav)
	_btn_wizard_nav.pressed.connect(func() -> void: _set_start_wizard_step(2, true))
	foot1.add_child(_btn_wizard_nav)


func _build_founder_controls(vb: VBoxContainer) -> void:
	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation", 12)
	vb.add_child(identity)
	identity.add_child(UiWidgets.make_label("创始人姓名", 14, ThemeFactory.COL_TEXT, true))
	_founder_input = LineEdit.new()
	_founder_input.name = "FounderName"
	_founder_input.max_length = GameState.FOUNDER_NAME_LIMIT
	_founder_input.custom_minimum_size = Vector2(206, 40)
	_founder_input.clear_button_enabled = true
	_founder_input.tooltip_text = "最多输入 %d 个字符，留空使用身世默认姓名" % GameState.FOUNDER_NAME_LIMIT
	_founder_input.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	_founder_input.add_theme_color_override("font_placeholder_color", ThemeFactory.COL_TEXT_SUB)
	_founder_input.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER, 8, 1, 10, 5))
	_founder_input.add_theme_stylebox_override("focus", ThemeFactory.make_box(Color.WHITE, ThemeFactory.COL_PRIMARY, 8, 2, 10, 5))
	_founder_input.text_submitted.connect(func(_value: String) -> void: _founder_input.release_focus())
	identity.add_child(_founder_input)
	identity.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_CARD_BORDER, 26))
	identity.add_child(UiWidgets.make_label("天赋 · 五选一", 14, ThemeFactory.COL_TEXT, true))
	_talent_auto = Button.new()
	_talent_auto.custom_minimum_size = Vector2(120, 38)
	_talent_auto.tooltip_text = "开启后，切换身世会自动选择对应天赋。关闭后，保留当前天赋。"
	_talent_auto.pressed.connect(func() -> void:
		_select_founder_talent(selected_protagonist if _start_flow.talent_override.is_empty() else "")
	)
	identity.add_child(_talent_auto)
	_talent_effect = UiWidgets.make_label("", 13, ThemeFactory.COL_PRIMARY, true)
	_talent_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_talent_effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_child(_talent_effect)

	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 8)
	vb.add_child(choices)
	_talent_buttons.clear()
	for talent_id in EstateSim.FOUNDER_TALENTS:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.tooltip_text = EstateSim.protagonist_perk_info(talent_id).desc
		btn.pressed.connect(_select_founder_talent.bind(talent_id))
		UiWidgets.attach_button_juice(btn)
		choices.add_child(btn)
		_talent_buttons[talent_id] = btn


func _founder_name() -> String:
	# 输入法与程序插入文本时不一定触发 text_changed，确认时直接读输入框。
	return GameState.resolve_founder_name(_founder_input.text if _founder_input != null else "", selected_protagonist)


func _select_founder_talent(talent_id: String) -> void:
	_start_flow.talent_override = talent_id
	_refresh_founder_controls()


func _refresh_founder_controls() -> void:
	if _founder_input == null:
		return
	_founder_input.placeholder_text = "默认 · " + GameState.resolve_founder_name("", selected_protagonist)
	var active := _start_flow.selected_talent_id()
	var follow := _start_flow.talent_override.is_empty()
	_talent_auto.text = ("✓ " if follow else "○ ") + "跟随身世"
	UiWidgets.style_console_key(_talent_auto, follow, ThemeFactory.COL_PRIMARY, false)
	_talent_effect.text = EstateSim.protagonist_perk_info(active).desc
	for key in _talent_buttons:
		var btn: Button = _talent_buttons[key]
		var selected: bool = key == active
		btn.text = ("✓ " if selected else "") + String(EstateSim.protagonist_perk_info(key).title)
		UiWidgets.style_console_key(btn, selected, ThemeFactory.COL_PRIMARY, false)
		btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(14))


func _build_wizard_step2_subview() -> void:
	# 对照设计图 #25（图2）：顶部暖麻扶持抬头条 + 底层实时 3D 沙盘城市实景 + 居中 4 座跨骑顶签彩绘大厦展台弹窗 + 公司字号注册栏
	var root2: Control = Control.new()
	_wizard_step2_view = root2
	root2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_start_safe_root.add_child(root2)

	var top_strip: UiWidgets.BrassModalShell = UiWidgets.BrassModalShell.new(ThemeFactory.COL_SURFACE, 16, 7)
	_step2_top_banner = top_strip
	top_strip.anchor_left = 0.0
	top_strip.anchor_right = 1.0
	top_strip.anchor_top = 0.0
	top_strip.anchor_bottom = 0.0
	top_strip.offset_left = 18
	top_strip.offset_right = -18
	top_strip.offset_top = 10
	top_strip.offset_bottom = 64
	root2.add_child(top_strip)

	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 8)
	top_strip.add_child(thb)
	var emb2: Texture2D = ThemeFactory.get_brand_emblem_tex()
	if emb2 != null:
		var etr2: TextureRect = TextureRect.new()
		etr2.texture = emb2
		etr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		etr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		etr2.custom_minimum_size = Vector2(28, 28)
		etr2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		thb.add_child(etr2)
	_step2_brand = UiWidgets.make_label("创业之路", 20, ThemeFactory.COL_TEXT, true)
	thb.add_child(_step2_brand)
	thb.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_BORDER, 22))
	thb.add_child(UiWidgets.make_label("02 选择总部", 15, ThemeFactory.COL_TEXT, true))


	var protag_pill: PanelContainer = PanelContainer.new()
	protag_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	protag_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	protag_pill.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 10, 4))
	_lbl_step2_protag_sum = UiWidgets.make_label("", 12, ThemeFactory.COL_TEXT, true)
	_lbl_step2_protag_sum.mouse_filter = Control.MOUSE_FILTER_PASS
	_lbl_step2_protag_sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_step2_protag_sum.clip_text = true
	_lbl_step2_protag_sum.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	protag_pill.add_child(_lbl_step2_protag_sum)
	thb.add_child(protag_pill)
	_step2_cash = UiWidgets.make_label("", 14, ThemeFactory.COL_GREEN_DARK, true)
	thb.add_child(_step2_cash)

	var perk_pill2: PanelContainer = PanelContainer.new()
	_step2_perk_pill = perk_pill2
	perk_pill2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	perk_pill2.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_SAGE, ThemeFactory.COL_POSITIVE_BORDER, 8, 1, 10, 4))
	perk_pill2.add_child(UiWidgets.make_label("★ 首处总部免 3 个月押金，月租月末结算", 12, ThemeFactory.COL_PRIMARY, true))
	thb.add_child(perk_pill2)

	_lbl_step2_date = UiWidgets.make_label("1984年01月 · 冬", 13, ThemeFactory.COL_TEXT, true)
	thb.add_child(_lbl_step2_date)

	var b_set2: Button = Button.new()
	b_set2.text = "⚙"
	b_set2.tooltip_text = "系统设置"
	b_set2.custom_minimum_size = Vector2(30, 30)
	b_set2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiWidgets.style_console_key(b_set2, false, ThemeFactory.COL_GOLD, true)
	b_set2.pressed.connect(func() -> void: _open_ui_panel("settings"))
	thb.add_child(b_set2)

	var b_help2: Button = Button.new()
	b_help2.text = "?"
	b_help2.tooltip_text = "观赏时代画卷"
	b_help2.custom_minimum_size = Vector2(30, 30)
	b_help2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiWidgets.style_console_key(b_help2, false, ThemeFactory.COL_GOLD, true)
	b_help2.pressed.connect(_show_intro_scroll)
	thb.add_child(b_help2)

	var b_back2_top: Button = Button.new()
	b_back2_top.text = "✕"
	b_back2_top.tooltip_text = "返回角色身世选择"
	b_back2_top.custom_minimum_size = Vector2(30, 30)
	b_back2_top.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiWidgets.style_console_key(b_back2_top, false, ThemeFactory.COL_GOLD, true)
	b_back2_top.pressed.connect(func() -> void: _set_start_wizard_step(1, true))
	thb.add_child(b_back2_top)

	# 对照设计图 #25：四栋初创办公大楼的 ①②③④ 地图针标（点击即选中该初创总部）
	_build_step2_map_pins(root2)

	# 居中 4 栋彩绘建筑展台古铜大弹窗（留出四周视野观赏底层 3D 中关村沙盘！）
	var center2: CenterContainer = CenterContainer.new()
	center2.anchor_left = 0.0
	center2.anchor_right = 1.0
	center2.anchor_top = 0.0
	center2.anchor_bottom = 1.0
	center2.offset_top = 70
	center2.offset_bottom = -10
	center2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root2.add_child(center2)

	var modal2: UiWidgets.BrassModalShell = UiWidgets.BrassModalShell.new(ThemeFactory.COL_SURFACE, 16, 12)
	_step2_modal_shell = modal2
	modal2.custom_minimum_size = Vector2(960, 520)
	center2.add_child(modal2)

	var mvb2: VBoxContainer = VBoxContainer.new()
	mvb2.add_theme_constant_override("separation", 6)
	modal2.add_child(mvb2)

	_office_scroll = ScrollContainer.new()
	_office_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_office_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mvb2.add_child(_office_scroll)
	var office_row: HBoxContainer = HBoxContainer.new()
	office_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	office_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	office_row.add_theme_constant_override("separation", 6)
	_office_scroll.add_child(office_row)

	var office_themes: Dictionary = {
		1: {"acc": ThemeFactory.COL_GOLD, "pill_bg": ThemeFactory.COL_AMBER_SOFT, "pill_fg": ThemeFactory.COL_AMBER_HOVER, "pill": "低租均衡 · 新手首选", "prestige_dark": false, "desc": "综合稳健 · 研发 +5%"},
		3: {"acc": ThemeFactory.COL_AGENCY, "pill_bg": ThemeFactory.COL_AGENCY, "pill_fg": Color.WHITE, "pill": "科研办公 · 自研首选", "prestige_dark": false, "desc": "科研商圈 · 研发 +10%"},
		0: {"acc": ThemeFactory.COL_PRIMARY, "pill_bg": ThemeFactory.COL_PRIMARY, "pill_fg": Color.WHITE, "pill": "商业客流 · 代理首选", "prestige_dark": false, "desc": "电子城 · 高客流展柜"},
		4: {"acc": ThemeFactory.COL_AGENCY, "pill_bg": ThemeFactory.COL_AGENCY_SOFT, "pill_fg": ThemeFactory.COL_AGENCY_DARK, "pill": "旗舰大空间 · 一步到位", "prestige_dark": false, "desc": "甲级商办 · 扩建红利"},
	}

	_starter_office_cards.clear()
	_office_card_UIs.clear()
	var transparent_sb: StyleBoxEmpty = StyleBoxEmpty.new()
	var transparent_txt: Color = Color(1, 1, 1, 0)
	for opt in STARTER_OFFICE_OPTIONS:
		var lid: int = int(opt["id"])
		var lm: Dictionary = data.landmarks_by_id.get(lid, {})
		if lm.is_empty():
			continue
		var thm: Dictionary = office_themes.get(lid, {"acc": ThemeFactory.COL_PRIMARY, "pill_bg": ThemeFactory.COL_PRIMARY, "pill_fg": Color.WHITE, "pill": String(opt["tag"]), "prestige_dark": false, "desc": String(opt["desc"])})
		var is_dark_card: bool = bool(thm["prestige_dark"])
		var acc_o: Color = thm["acc"]
		var rent_84: int = EstateSim.current_rent(lm, 1984)

		var card_shell: MarginContainer = MarginContainer.new()
		card_shell.custom_minimum_size = Vector2(202, 308)
		card_shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		office_row.add_child(card_shell)

		var scard: UiWidgets.StraddlingBadgeCard = UiWidgets.StraddlingBadgeCard.new(
			String(thm["pill"]),
			thm["pill_bg"],
			thm["pill_fg"],
			acc_o,
			is_dark_card,
			12,
			11
		)
		scard.show_corner_star = false
		scard.set_anchors_preset(Control.PRESET_FULL_RECT)
		scard.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_shell.add_child(scard)

		var ovb: VBoxContainer = VBoxContainer.new()
		ovb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ovb.add_theme_constant_override("separation", 4)
		scard.add_child(ovb)

		var onm: Label = UiWidgets.make_label(
			String(lm.get("name", "")),
			18,
			ThemeFactory.COL_BRAND_CREAM_TEXT if is_dark_card else ThemeFactory.COL_TEXT,
			true
		)
		onm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ovb.add_child(onm)

		var stage_box: PanelContainer = PanelContainer.new()
		stage_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage_box.custom_minimum_size = Vector2(0, 78)
		stage_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_MODAL_CANVAS, ThemeFactory.COL_CARD_BORDER, 11, 1, 6, 6))
		ovb.add_child(stage_box)

		var stage_overlay: Control = Control.new()
		stage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage_box.add_child(stage_overlay)

		var btr := TextureRect.new()
		btr.set_anchors_preset(Control.PRESET_FULL_RECT)
		btr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		btr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		stage_overlay.add_child(btr)

		var sel_corner_tag: PanelContainer = UiWidgets.make_badge("✓ 当前已选", ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_NAVY)
		sel_corner_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sel_corner_tag.anchor_left = 1.0
		sel_corner_tag.anchor_right = 1.0
		sel_corner_tag.anchor_top = 0.0
		sel_corner_tag.anchor_bottom = 0.0
		sel_corner_tag.offset_left = -78
		sel_corner_tag.offset_right = -2
		sel_corner_tag.offset_top = 2
		sel_corner_tag.offset_bottom = 22
		sel_corner_tag.visible = false
		stage_overlay.add_child(sel_corner_tag)

		var txt_main_c: Color = ThemeFactory.COL_BRAND_CREAM_TEXT if is_dark_card else ThemeFactory.COL_TEXT
		var txt_sub_c: Color = ThemeFactory.COL_HUD_MUTED if is_dark_card else ThemeFactory.COL_MUTED
		var bay_bg_c: Color = ThemeFactory.COL_BRAND_NAVY_RAISED if is_dark_card else ThemeFactory.COL_BAY_BG
		var bay_bd_c: Color = ThemeFactory.COL_HUD_BORDER if is_dark_card else ThemeFactory.COL_BAY_BORDER

		var rent_val_lbl: Label = UiWidgets.make_label("%s" % ThemeFactory.fmt_money(rent_84), 14, ThemeFactory.COL_GOLD_LIGHT if is_dark_card else ThemeFactory.COL_TEXT, true)
		rent_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var met_bay: PanelContainer = PanelContainer.new()
		met_bay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		met_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(bay_bg_c, bay_bd_c, 8, 5))
		ovb.add_child(met_bay)
		var mhb_o: HBoxContainer = HBoxContainer.new()
		mhb_o.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mhb_o.add_theme_constant_override("separation", 6)
		met_bay.add_child(mhb_o)

		var store_k_lbl: String = "保底/月" if lid == 3 else "吞吐/月"
		for col_spec in [
			{"k": "月租金", "lbl": rent_val_lbl},
			{"k": "工位", "v": "%d人" % int(lm.get("staff_capacity", 60))},
			{"k": store_k_lbl, "v": "%d台" % (85 if lid == 1 else maxi(65, int(lm.get("store_capacity", 85))))},
		]:
			if mhb_o.get_child_count() > 0:
				mhb_o.add_child(UiWidgets.make_v_divider(Color(0.60, 0.55, 0.44, 0.28), 26))
			var mc: VBoxContainer = VBoxContainer.new()
			mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mc.add_theme_constant_override("separation", 1)
			var kl: Label = UiWidgets.make_label(String(col_spec["k"]), 11, txt_sub_c, true)
			kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mc.add_child(kl)
			if col_spec.has("lbl"):
				mc.add_child(col_spec["lbl"])
			else:
				var vl: Label = UiWidgets.make_label(String(col_spec["v"]), 14, txt_main_c, true)
				vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				mc.add_child(vl)
			mhb_o.add_child(mc)

		var odesc_box: PanelContainer = PanelContainer.new()
		odesc_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var desc_bg: Color = ThemeFactory.COL_BRAND_NAVY_RAISED if is_dark_card else (ThemeFactory.COL_AGENCY_SOFT if lid == 3 else (ThemeFactory.COL_GREEN_SOFT if lid == 0 else ThemeFactory.COL_SURFACE_WARM))
		var desc_bd: Color = ThemeFactory.COL_HUD_BORDER if is_dark_card else (ThemeFactory.COL_AGENCY_BORDER if lid == 3 else (ThemeFactory.COL_POSITIVE_BORDER if lid == 0 else ThemeFactory.COL_CARD_BORDER))
		odesc_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(desc_bg, desc_bd, 8, 1, 8, 4))
		ovb.add_child(odesc_box)
		var odesc: Label = UiWidgets.make_label(String(thm["desc"]), 11, ThemeFactory.COL_GOLD_LIGHT if is_dark_card else ThemeFactory.COL_TEXT_SUB, true)
		odesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		odesc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		odesc_box.add_child(odesc)

		var runway_vb: VBoxContainer = VBoxContainer.new()
		runway_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		runway_vb.add_theme_constant_override("separation", 3)
		ovb.add_child(runway_vb)
		var runway_lbl: Label = UiWidgets.make_label("", 11, ThemeFactory.COL_GOLD_LIGHT if is_dark_card else ThemeFactory.COL_GREEN_DARK, true)
		runway_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		runway_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		runway_vb.add_child(runway_lbl)
		var runway_pb: ProgressBar = ProgressBar.new()
		runway_pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		runway_pb.min_value = 0.0
		runway_pb.max_value = 36.0
		runway_pb.show_percentage = false
		runway_pb.custom_minimum_size = Vector2(0, 7)
		runway_vb.add_child(runway_pb)

		var fake_btn_pill: PanelContainer = PanelContainer.new()
		fake_btn_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fake_btn_pill.custom_minimum_size = Vector2(0, 34)
		ovb.add_child(fake_btn_pill)
		var fake_btn_lbl: Label = UiWidgets.make_label("选择此办公楼", 13, Color.WHITE, true)
		fake_btn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fake_btn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fake_btn_pill.add_child(fake_btn_lbl)

		# 整卡点击透明交互层（位于 MarginContainer 内自动铺满，保留等锚点消除 _set_size 告警并兼容 E2E 矩形断言）
		var b_office: Button = Button.new()
		b_office.mouse_filter = Control.MOUSE_FILTER_PASS
		b_office.text = "%s · %s" % [String(lm.get("name", "初创办公楼")), String(opt["tag"])]
		b_office.tooltip_text = "%s\n%s\n首址免押金，月租月末结算" % [String(lm.get("name", "")), String(opt["desc"])]
		b_office.toggle_mode = true
		b_office.clip_text = true
		b_office.focus_mode = Control.FOCUS_NONE
		b_office.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b_office.add_theme_stylebox_override("normal", transparent_sb)
		b_office.add_theme_stylebox_override("hover", transparent_sb)
		b_office.add_theme_stylebox_override("pressed", transparent_sb)
		b_office.add_theme_stylebox_override("focus", transparent_sb)
		b_office.add_theme_color_override("font_color", transparent_txt)
		b_office.add_theme_color_override("font_hover_color", transparent_txt)
		b_office.add_theme_color_override("font_pressed_color", transparent_txt)
		b_office.pressed.connect(func() -> void:
			_select_starter_office(lid)
			if _audio != null:
				_audio.play_sfx("click")
		)
		card_shell.add_child(b_office)

		_starter_office_cards[lid] = b_office
		_office_card_UIs[lid] = {
			"preview": btr,
			"lm": lm,
			"scard": scard,
			"sel_tag": sel_corner_tag,
			"accent": acc_o,
			"is_dark": is_dark_card,
			"rent_lbl": rent_val_lbl,
			"runway_pb": runway_pb,
			"runway_lbl": runway_lbl,
			"cta_pill": fake_btn_pill,
			"cta_lbl": fake_btn_lbl,
		}

	# 弹窗底栏：← 上一步·身世背景 | 公司字号注册：[华德科技公司] [换个名号] | [正式挂牌 · 踏入中关村 →]
	var reg_div: ColorRect = ColorRect.new()
	reg_div.color = ThemeFactory.COL_BORDER
	reg_div.custom_minimum_size = Vector2(0, 1)
	mvb2.add_child(reg_div)

	var bot2: HBoxContainer = HBoxContainer.new()
	bot2.add_theme_constant_override("separation", 10)
	mvb2.add_child(bot2)

	var b_prev1: Button = Button.new()
	b_prev1.text = "← 上一步"
	b_prev1.custom_minimum_size = Vector2(96, 40)
	UiWidgets.style_console_key(b_prev1, false, ThemeFactory.COL_GOLD, false)
	UiWidgets.attach_button_juice(b_prev1)
	b_prev1.pressed.connect(func() -> void: _set_start_wizard_step(1, true))
	bot2.add_child(b_prev1)

	bot2.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_BORDER, 24))
	_company_fields = HBoxContainer.new()
	_company_fields.add_theme_constant_override("separation", 10)
	bot2.add_child(_company_fields)
	_company_fields.add_child(UiWidgets.make_label("公司名", 14, ThemeFactory.COL_TEXT, true))

	_company_input = LineEdit.new()
	_company_input_step2 = _company_input
	_company_input.text = "华德科技公司"
	_company_input.custom_minimum_size = Vector2(180, 40)
	_company_input.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	_company_input.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 8, 1, 12, 7))
	_company_input.add_theme_stylebox_override("focus", ThemeFactory.make_box(Color.WHITE, ThemeFactory.COL_AGENCY, 8, 2, 12, 7))
	_company_input.text_submitted.connect(func(_new_t: String) -> void:
		if ThemeFactory.touch_mode_active:
			_company_input.release_focus()
		else:
			_on_start_new_game()
	)
	_company_fields.add_child(_company_input)

	var b_rand: Button = Button.new()
	b_rand.text = "换个名号"
	b_rand.custom_minimum_size = Vector2(84, 40)
	b_rand.tooltip_text = "随机切换经典中关村创业公司名号"
	UiWidgets.style_console_key(b_rand, false, ThemeFactory.COL_GOLD, false)
	UiWidgets.attach_button_juice(b_rand)
	b_rand.pressed.connect(func() -> void:
		_company_name_idx = (_company_name_idx + 1) % PRESET_COMPANY_NAMES.size()
		_company_input.text = String(PRESET_COMPANY_NAMES[_company_name_idx])
		if _audio != null:
			_audio.play_sfx("click")
	)
	_company_fields.add_child(b_rand)

	bot2.add_child(UiWidgets.make_badge("首址免押金", ThemeFactory.COL_PRIMARY, Color.WHITE))
	var sp_b2: Control = Control.new()
	sp_b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot2.add_child(sp_b2)

	_btn_load_start = Button.new()
	_btn_load_start.text = "读取存档"
	_btn_load_start.custom_minimum_size = Vector2(88, 40)
	UiWidgets.style_console_key(_btn_load_start, false, ThemeFactory.COL_PRIMARY, false)
	UiWidgets.attach_button_juice(_btn_load_start)
	_btn_load_start.pressed.connect(func() -> void: _open_ui_panel("saves"))
	bot2.add_child(_btn_load_start)

	_btn_start_step2_cta = Button.new()
	_btn_start_main = _btn_start_step2_cta
	_btn_start_step2_cta.text = "正式挂牌 · 踏入 1984 中关村 →"
	_btn_start_step2_cta.custom_minimum_size = Vector2(180, 42)
	_btn_start_step2_cta.add_theme_font_override("font", ThemeFactory.get_bold_font())
	_btn_start_step2_cta.add_theme_font_size_override("font_size", 15)
	ThemeFactory.style_role_button(_btn_start_step2_cta, "gold", 8)
	UiWidgets.attach_button_juice(_btn_start_step2_cta)
	_btn_start_step2_cta.pressed.connect(_on_start_new_game)
	bot2.add_child(_btn_start_step2_cta)


func _build_step2_map_pins(root2: Control) -> void:
	# 对照设计图 #25：沙盘背景上的四枚地图针标 ①②③④（对应四栋初创办公楼），点击即可选中该总部
	_step2_map_pins.clear()
	var pin_specs: Array = [
		{"n": "1", "lid": 1, "side": "l", "fy": 0.50},
		{"n": "2", "lid": 3, "side": "l", "fy": 0.20},
		{"n": "3", "lid": 0, "side": "r", "fy": 0.32},
		{"n": "4", "lid": 4, "side": "r", "fy": 0.11},
	]
	for pspec in pin_specs:
		var ps: Dictionary = pspec
		var plm: Dictionary = data.landmarks_by_id.get(int(ps["lid"]), {})
		if plm.is_empty():
			continue
		var pb: Button = Button.new()
		pb.text = ""
		pb.tooltip_text = "%s · 选定此楼作为初创总部" % String(plm.get("name", ""))
		pb.focus_mode = Control.FOCUS_NONE
		pb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pb.anchor_top = float(ps["fy"])
		pb.anchor_bottom = float(ps["fy"])
		pb.offset_top = -14.0
		pb.offset_bottom = 14.0
		if String(ps["side"]) == "l":
			pb.anchor_left = 0.0
			pb.anchor_right = 0.0
			pb.offset_left = 8.0
			pb.offset_right = 118.0
		else:
			pb.anchor_left = 1.0
			pb.anchor_right = 1.0
			pb.offset_left = -118.0
			pb.offset_right = -8.0
		ThemeFactory.style_hud_button(pb, ThemeFactory.COL_GOLD, 7, 8, 3)
		var pin_lid: int = int(ps["lid"])
		pb.pressed.connect(func() -> void:
			_select_starter_office(pin_lid)
			if _audio != null:
				_audio.play_sfx("click")
		)
		root2.add_child(pb)

		var pin_hb: HBoxContainer = HBoxContainer.new()
		pin_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		pin_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pin_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		pin_hb.add_theme_constant_override("separation", 5)
		pb.add_child(pin_hb)
		var num_badge: PanelContainer = PanelContainer.new()
		num_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		num_badge.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_BRASS_FRAME, ThemeFactory.COL_BRASS_FRAME_HI, 9, 1, 5, 1))
		var num_lbl: Label = UiWidgets.make_label(String(ps["n"]), 12, ThemeFactory.COL_BRAND_NAVY, true)
		num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num_badge.add_child(num_lbl)
		pin_hb.add_child(num_badge)
		var nm_lbl: Label = UiWidgets.make_label(String(plm.get("name", "")), 12, ThemeFactory.COL_HUD_TEXT, true)
		nm_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pin_hb.add_child(nm_lbl)
		_step2_map_pins.append({"btn": pb, "lid": pin_lid, "num_lbl": num_lbl})


func _refresh_step2_map_pins() -> void:
	for pin_it in _step2_map_pins:
		var pin_d: Dictionary = pin_it as Dictionary
		var pb: Button = pin_d.get("btn", null) as Button
		if pb == null:
			continue
		var is_sel: bool = int(pin_d.get("lid", -1)) == selected_starter_landmark
		ThemeFactory.style_hud_button(pb, ThemeFactory.COL_GOLD, 7, 8, 3)
		if is_sel:
			pb.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_GOLD, ThemeFactory.COL_BRASS_FRAME_HI, 7, 1, 8, 3, 0))
			pb.add_theme_color_override("font_color", ThemeFactory.COL_BRAND_NAVY)
		var nl: Label = pin_d.get("num_lbl", null) as Label
		if nl != null:
			nl.add_theme_color_override("font_color", ThemeFactory.COL_BRAND_NAVY)


func _ensure_step2_3d_backdrop(enable_3d: bool) -> void:
	if _city_view == null or _game_layer == null or state != null:
		return
	if enable_3d:
		if not _preview_map_active:
			var prev_st := _preview_company()
			_city_view.bind(data, prev_st)
			_preview_map_active = true
		_city_view.visible = true
		if _office_view != null:
			_office_view.visible = false
		_set_diorama_mode(true)
		if _diorama_exit_btn != null:
			_diorama_exit_btn.visible = false
		_city_view.keyboard_nav_enabled = false
		_game_layer.visible = true
		_city_view.set_selected_landmark(selected_starter_landmark)
	else:
		if state == null:
			_game_layer.visible = false


func _reveal_selected_founder() -> void:
	if _wizard_step1_scroll.is_visible_in_tree() and _protag_cards.has(selected_protagonist):
		_wizard_step1_scroll.ensure_control_visible(_protag_cards[selected_protagonist].wrap)


func _sync_wizard_responsive_layout() -> void:
	var vp_sz := _start_safe_root.size if _start_safe_root != null else get_viewport_rect().size
	if vp_sz.x < 100.0:
		return
	if _founder_controls != null:
		_founder_heading.visible = vp_sz.y >= 710.0
		_founder_crest.visible = vp_sz.x >= 1120.0
		for info in _protag_cards.values():
			var card: UiWidgets.StraddlingBadgeCard = info.card
			card.show_corner_star = vp_sz.x >= 1240.0
		# 触控时把姓名和天赋移到上方，给屏幕下半部的软键盘留出空间。
		var cards_block: Control = _wizard_step1_scroll if _wizard_step1_scroll != null else _wizard_step1_view
		var controls_first := _founder_controls.get_index() < cards_block.get_index()
		if controls_first != ThemeFactory.touch_mode_active:
			_founder_controls.get_parent().move_child(_founder_controls, cards_block.get_index())
	if _wizard_foot1 != null:
		var narrow_foot: bool = vp_sz.x < 1020.0
		var ultra_foot: bool = vp_sz.x < 700.0
		if _lbl_wizard_mode_hint != null:
			_lbl_wizard_mode_hint.visible = not narrow_foot
		if _wizard_foot1_spacer != null:
			_wizard_foot1_spacer.visible = narrow_foot
		if _wizard_enter_hint != null:
			_wizard_enter_hint.visible = not narrow_foot
		_wizard_foot1.add_theme_constant_override("separation", 4 if ultra_foot else 10)
		if _wizard_back_menu_btn != null:
			_wizard_back_menu_btn.text = "← 返回" if ultra_foot else "← 返回主菜单"
			_wizard_back_menu_btn.custom_minimum_size = Vector2(68, 34) if ultra_foot else Vector2(126, 36)
		if _btn_hardcore_toggle != null:
			_btn_hardcore_toggle.custom_minimum_size = Vector2(56, 28) if ultra_foot else Vector2(78, 28)
		if _btn_endless_toggle != null:
			_btn_endless_toggle.custom_minimum_size = Vector2(56, 28) if ultra_foot else Vector2(78, 28)
		if _btn_challenge_toggle != null:
			_btn_challenge_toggle.custom_minimum_size = Vector2(64, 28) if ultra_foot else Vector2(92, 28)
		if _btn_wizard_nav != null:
			_btn_wizard_nav.text = "下一步 →" if ultra_foot else "确认角色 · 进入下一步 →"
			_btn_wizard_nav.custom_minimum_size = Vector2(96, 34) if ultra_foot else Vector2(196, 36)
	if _company_fields != null and _btn_start_step2_cta != null:
		# 触控时将编辑行放在屏幕上半部，键盘确认只结束输入，挂牌仍需点击。
		var fields_host := _office_scroll.get_parent() if ThemeFactory.touch_mode_active else _btn_start_step2_cta.get_parent()
		if fields_host != _company_fields.get_parent():
			_company_fields.reparent(fields_host, false)
			fields_host.move_child(_company_fields, 0 if ThemeFactory.touch_mode_active else 2)
		_company_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL if ThemeFactory.touch_mode_active else Control.SIZE_FILL
	if _step2_modal_shell != null:
		_step2_modal_shell.custom_minimum_size = Vector2(
			minf(1140.0, maxf(320.0, vp_sz.x - 44.0)),
			clampf(vp_sz.y - 94.0, 420.0, 540.0)
		)
	if _step2_brand != null:
		_step2_brand.visible = vp_sz.x >= 1000.0
	for pin in _step2_map_pins:
		pin.btn.visible = vp_sz.x >= 1480.0 and not ThemeFactory.touch_mode_active
	if _step2_perk_pill != null:
		_step2_perk_pill.visible = vp_sz.x >= 1440.0 and not ThemeFactory.touch_mode_active


func _set_start_wizard_step(step_num: int, play_sound: bool = false) -> void:
	_start_wizard_step = _start_flow.set_step(step_num) if _start_flow != null else clampi(step_num, 0, 2)
	# 向导插图只在首次进入对应步骤时加载，进局后释放。
	if _start_wizard_step == 1:
		for pid in _protag_cards:
			var portrait: TextureRect = _protag_cards[pid].portrait
			if portrait.texture == null:
				portrait.texture = ThemeFactory.get_protagonist_half_body(pid)
	elif _start_wizard_step == 2:
		for lid in _office_card_UIs:
			var card: Dictionary = _office_card_UIs[lid]
			if card.preview.texture == null:
				card.preview.texture = ThemeFactory.get_starter_office_art(lid, card.lm)
	_sync_wizard_responsive_layout()
	if _title_menu_view != null:
		_title_menu_view.visible = (_start_wizard_step == 0)
		if _title_menu_view.visible:
			_title_menu_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _wizard_step1_root != null:
		_wizard_step1_root.visible = (_start_wizard_step == 1)
		if _wizard_step1_root.visible:
			_wizard_step1_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_wizard_step1_root.queue_sort()
			_reveal_selected_founder.call_deferred()
	if _wizard_board_shell != null:
		_wizard_board_shell.visible = (_start_wizard_step == 1)
	if _wizard_step2_view != null:
		_wizard_step2_view.visible = (_start_wizard_step == 2)
		if _wizard_step2_view.visible:
			_wizard_step2_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 对照图1 (#24) 与图2 (#25)：仅主标题首屏 Step 0 使用金秋手绘主视觉，Step 1 与 Step 2 四周均透出实时 3D 中关村街景沙盘！
	var show_kv_bg: bool = (_start_wizard_step == 0)
	if _start_bg_rect != null:
		_start_bg_rect.visible = show_kv_bg
	if _start_kv_tex != null:
		_start_kv_tex.visible = show_kv_bg
	if _start_kv_shade != null:
		_start_kv_shade.visible = (_start_wizard_step == 0)
	_ensure_step2_3d_backdrop(_start_wizard_step == 1 or _start_wizard_step == 2)
	_prelayout_hidden_wizard_views()
	if play_sound and _audio != null:
		_audio.play_sfx("click")
	_refresh_start_wizard_styles()
	_apply_touch_targets()


func _select_scenario(scen_id: String, play_sound: bool = true) -> void:
	if not TurnEngine.SCENARIO_DEFS.has(scen_id):
		scen_id = "1984"
	selected_scenario = _start_flow.select_scenario(scen_id) if _start_flow != null else scen_id
	_preview_map_active = false
	var sdef: Dictionary = TurnEngine.SCENARIO_DEFS[scen_id] as Dictionary
	var syr: int = int(sdef.get("year", 1984))
	if play_sound and _audio != null:
		_audio.play_sfx("click")
		_audio.set_era_year(syr)
	if _start_screen.visible and _start_wizard_step in [1, 2]:
		_ensure_step2_3d_backdrop(true)
	_refresh_start_wizard_styles()


func _current_preview_start_cash() -> int:
	var p_rec: Dictionary = _protag_cards.get(selected_protagonist, {}) as Dictionary
	var base_c: int = int(p_rec.get("base_cash", 25000))
	var sdef: Dictionary = TurnEngine.SCENARIO_DEFS.get(selected_scenario, TurnEngine.SCENARIO_DEFS["1984"]) as Dictionary
	return int(round(float(base_c) * float(sdef.get("cash_mult", 1.0))))


func _preview_company() -> GameState:
	var talent_id: String = _start_flow.selected_talent_id()
	var settings := [selected_protagonist, selected_starter_landmark, selected_scenario, selected_hardcore, selected_endless, selected_challenge, talent_id, selected_difficulty]
	if _opening_preview == null or settings != _opening_settings:
		_opening_settings = settings
		_opening_preview = TurnEngine.create_new_game(data, selected_protagonist, "中关村预览", _opening_seed, selected_starter_landmark, selected_scenario, selected_hardcore, selected_endless, selected_challenge, _founder_name(), talent_id, true, selected_difficulty)
	return _opening_preview


func _refresh_start_wizard_styles() -> void:
	# V2.8 统一分段签：①→②→③ 三步向导签改用「凸起象牙签 + 2px 鼠尾草绿下划线」单一形态
	# （与研发页赛道签、驾驶舱页签同形；三步签的编号文案与点击行为一律不动）
	if _btn_wizard_step1 != null:
		ThemeFactory.style_segmented_tab(_btn_wizard_step1, _start_wizard_step == 1, ThemeFactory.COL_PRIMARY, 8, 0, 36)
		_btn_wizard_step1.add_theme_font_override("font", ThemeFactory.get_bold_font())
		_btn_wizard_step1.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	if _btn_wizard_step2 != null:
		ThemeFactory.style_segmented_tab(_btn_wizard_step2, _start_wizard_step == 2, ThemeFactory.COL_PRIMARY, 8, 0, 36)
		_btn_wizard_step2.add_theme_font_override("font", ThemeFactory.get_bold_font())
		_btn_wizard_step2.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	if _btn_wizard_step3 != null:
		ThemeFactory.style_segmented_tab(_btn_wizard_step3, false, ThemeFactory.COL_PRIMARY, 8, 0, 36)
		_btn_wizard_step3.add_theme_font_override("font", ThemeFactory.get_bold_font())
		_btn_wizard_step3.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))

	for sid in _scenario_btns.keys():
		var bs: Button = _scenario_btns[sid] as Button
		if bs != null:
			var is_sc: bool = (String(sid) == selected_scenario)
			bs.focus_mode = Control.FOCUS_NONE
			bs.add_theme_font_override("font", ThemeFactory.get_bold_font())
			bs.add_theme_font_size_override("font_size", 12)
			if is_sc:
				var sb_sc_a: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_DARK, 13, 1, 7, 3, 1)
				bs.add_theme_stylebox_override("normal", sb_sc_a)
				bs.add_theme_stylebox_override("hover", ThemeFactory.make_box(ThemeFactory.COL_AGENCY_HOVER, ThemeFactory.COL_AGENCY_DARK, 13, 1, 7, 3, 1))
				bs.add_theme_stylebox_override("pressed", sb_sc_a)
				bs.add_theme_color_override("font_color", Color.WHITE)
				bs.add_theme_color_override("font_hover_color", Color.WHITE)
				bs.add_theme_color_override("font_pressed_color", Color.WHITE)
			else:
				var sb_sc_i: StyleBoxEmpty = StyleBoxEmpty.new()
				bs.add_theme_stylebox_override("normal", sb_sc_i)
				bs.add_theme_stylebox_override("hover", ThemeFactory.make_box(Color(1, 1, 1, 0.55), Color(0, 0, 0, 0), 13, 0, 7, 3, 0))
				bs.add_theme_stylebox_override("pressed", sb_sc_i)
				bs.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_SUB)
				bs.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT)
				bs.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT)

	if _btn_hardcore_toggle != null:
		_btn_hardcore_toggle.text = DifficultyPicker.short_capsule_text(selected_difficulty)
		UiWidgets.style_console_key(_btn_hardcore_toggle, selected_difficulty != "standard", DifficultyPicker.capsule_accent(selected_difficulty), true)
	if _btn_endless_toggle != null:
		_btn_endless_toggle.text = ("∞ " if selected_endless else "○ ") + "无尽"
		UiWidgets.style_console_key(_btn_endless_toggle, selected_endless, ThemeFactory.COL_PRIMARY if selected_endless else ThemeFactory.COL_TEXT_SUB, true)
	if _btn_challenge_toggle != null:
		var ch_on: bool = not selected_challenge.is_empty()
		_btn_challenge_toggle.text = "⚡ 纯自研" if selected_challenge == "pure_rd" else ("⚡ 零借贷" if selected_challenge == "no_loan" else "○ 词条")
		UiWidgets.style_console_key(_btn_challenge_toggle, ch_on, ThemeFactory.COL_GOLD if ch_on else ThemeFactory.COL_TEXT_SUB, true)
	var sdef: Dictionary = TurnEngine.SCENARIO_DEFS.get(selected_scenario, TurnEngine.SCENARIO_DEFS["1984"]) as Dictionary
	var syr: int = int(sdef.get("year", 1984))
	var continuation_year := int(sdef.end_year) + 1
	if _btn_endless_toggle != null:
		_btn_endless_toggle.tooltip_text = "无尽模式 · %d 年底结算，%d 年起继续经营" % [continuation_year - 1, continuation_year]
	if _lbl_wizard_mode_hint != null:
		var stitle_w: String = String(sdef.get("title", "创业启蒙"))
		var head_w: String = stitle_w if stitle_w.begins_with(str(syr)) else ("%d %s" % [syr, stitle_w])
		var m_parts: PackedStringArray = PackedStringArray([head_w])
		if selected_difficulty == "hardcore":
			m_parts.append("★硬核(友商品质+6·竞争与利率升级)")
		elif selected_difficulty == "challenge":
			m_parts.append("◆挑战(友商品质+3·新品竞争提速)")
		elif selected_difficulty == "easy":
			m_parts.append("○轻松(友商成长偏慢·月息0.80%)")
		if selected_endless:
			m_parts.append("∞无尽（%d 年起续玩）" % continuation_year)
		if selected_challenge == "pure_rd":
			m_parts.append("⚡纯自研(禁签外部代理)")
		elif selected_challenge == "no_loan":
			m_parts.append("⚡零借贷(禁银行贷款)")
		if selected_difficulty == "standard" and not selected_endless and selected_challenge.is_empty():
			m_parts.append("标准难度 · 点右侧切换 轻松/标准/挑战/硬核")
		_lbl_wizard_mode_hint.text = " · ".join(m_parts)
	if _lbl_step2_date != null:
		_lbl_step2_date.text = ("1995—2010 · 192 个月" if not selected_endless else "1995 · 2011 起续玩") if syr == 1995 else "%d年01月 · 冬" % syr
	var raw_cmult: float = float(sdef.get("cash_mult", 1.0))
	var dmult: float = 1.0 if selected_scenario == "1984" else (raw_cmult * 0.55)
	for pk in _protag_cards.keys():
		var info: Dictionary = _protag_cards[pk]
		var c_lbl: Label = info.get("cash_lbl", null)
		var d_lbl: Label = info.get("debt_lbl", null)
		if c_lbl != null:
			var eff_c: int = int(round(float(int(info["base_cash"])) * raw_cmult))
			c_lbl.text = ThemeFactory.fmt_compact_money(eff_c) if eff_c >= 1000000 else ThemeFactory.fmt_money(eff_c)
		if d_lbl != null:
			var bd: int = int(info["base_debt"])
			var eff_d: int = int(round(float(bd) * dmult)) if bd > 0 else 0
			d_lbl.text = (ThemeFactory.fmt_compact_money(eff_d) if eff_d >= 1000000 else ThemeFactory.fmt_money(eff_d)) if eff_d > 0 else "无"

	var start_cash_now: int = _current_preview_start_cash()
	if _lbl_step2_protag_sum != null:
		var p_def: Dictionary = data.protagonists_by_id.get(selected_protagonist, {})
		var p_ttl_s: String = String(p_def.get("title", "创业者"))
		var p_cash_s: String = ThemeFactory.fmt_compact_money(start_cash_now) if start_cash_now >= 1000000 else ThemeFactory.fmt_money(start_cash_now)
		var founder := _founder_name()
		var talent := EstateSim.protagonist_perk_info(_start_flow.selected_talent_id())
		var full_sum_s := "%s · %s · %s · %s" % [founder, p_ttl_s, talent.title, p_cash_s]
		var vp_w_s2: float = get_viewport_rect().size.x
		_step2_cash.text = "现金 " + p_cash_s
		_lbl_step2_protag_sum.text = ("%s · %s" % [founder, talent.title]) if vp_w_s2 < 1240.0 else ("%s · %s · %s" % [founder, p_ttl_s, talent.title])
		_lbl_step2_protag_sum.tooltip_text = full_sum_s + "\n" + String(talent.desc)

	var preview := _preview_company()
	for lid_k in _office_card_UIs.keys():
		var ui_d: Dictionary = _office_card_UIs[lid_k]
		var lm_o: Dictionary = ui_d["lm"]
		var is_dk: bool = bool(ui_d.get("is_dark", false))
		var rent_now: int = EstateSim.current_rent(lm_o, syr)
		var r_lbl: Label = ui_d["rent_lbl"]
		r_lbl.text = ThemeFactory.fmt_compact_money(rent_now) if rent_now >= 100000 else ThemeFactory.fmt_money(rent_now)
		var fixed := TurnEngine.estimate_monthly_fixed_cost(preview, data, rent_now)
		var months_safe := float(start_cash_now) / maxi(1, fixed)
		var pick := _starter_office_cards[lid_k] as Button
		pick.tooltip_text = "首址免押金 · 基础租金 %s · 工资 %s · 利息 %s\n预计固定支出含难度修正，不计销售回款和新采购。" % [ThemeFactory.fmt_money(rent_now), ThemeFactory.fmt_money(TalentSim.total_monthly_payroll(preview)), ThemeFactory.fmt_money(preview.debt_interest())]
		var r_pb: ProgressBar = ui_d["runway_pb"]
		r_pb.value = clampf(months_safe, 1.0, 36.0)
		var safe_col: Color = ThemeFactory.COL_GREEN if months_safe >= 12.0 else (ThemeFactory.COL_GOLD if months_safe >= 6.0 else ThemeFactory.COL_RED)
		r_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(safe_col, Color(0, 0, 0, 0), 3, 0, 0, 0))
		var rw_lbl: Label = ui_d["runway_lbl"]
		var fit_tag := "宽裕" if months_safe >= 12.0 else ("稳健" if months_safe >= 6.0 else "偏紧")
		rw_lbl.text = "固定支出 %s/月\n%s · 现金够付 %.1f 个月" % [ThemeFactory.fmt_money(fixed), fit_tag, months_safe]
		if not is_dk:
			rw_lbl.add_theme_color_override("font_color", ThemeFactory.COL_GREEN_DARK if months_safe >= 12.0 else (ThemeFactory.COL_AMBER_HOVER if months_safe >= 6.0 else ThemeFactory.COL_RED_DARK))

	if _btn_start_step2_cta != null:
		_btn_start_step2_cta.text = ("挂牌 · 踏入 %d →" if get_viewport_rect().size.x < 1100 else "正式挂牌 · 踏入 %d 中关村 →") % syr


func _select_starter_office(lid: int) -> void:
	if not _starter_office_cards.has(lid):
		return
	selected_starter_landmark = _start_flow.select_starter_landmark(lid) if _start_flow != null else lid
	for office_id in _starter_office_cards.keys():
		var b: Button = _starter_office_cards[office_id] as Button
		var is_sel: bool = int(office_id) == lid
		var ui_d: Dictionary = _office_card_UIs.get(office_id, {})
		var is_dk: bool = bool(ui_d.get("is_dark", false))
		var acc_c: Color = ui_d.get("accent", ThemeFactory.COL_PRIMARY)
		b.button_pressed = is_sel
		if is_sel and _office_scroll.is_visible_in_tree():
			_office_scroll.ensure_control_visible.call_deferred(b)
		var scard_o: UiWidgets.StraddlingBadgeCard = ui_d.get("scard", null)
		if scard_o != null:
			scard_o.set_selected(is_sel)
		var sel_tag_o: Control = ui_d.get("sel_tag", null)
		if sel_tag_o != null:
			sel_tag_o.visible = is_sel
		var cta_pill: PanelContainer = ui_d.get("cta_pill", null)
		var cta_lbl: Label = ui_d.get("cta_lbl", null)
		if cta_pill != null and cta_lbl != null:
			var pill_bg: Color = ThemeFactory.COL_GOLD if is_sel else (ThemeFactory.COL_BRAND_NAVY_RAISED if is_dk else acc_c)
			var pill_bd: Color = ThemeFactory.COL_GOLD_LIGHT if (is_dk and not is_sel) else pill_bg.darkened(0.24)
			var pill_sb: StyleBoxFlat = ThemeFactory.make_bevel_box(pill_bg, pill_bd, 9, 2, 10, 5, 1)
			cta_pill.add_theme_stylebox_override("panel", pill_sb)
			cta_lbl.add_theme_color_override("font_color", ThemeFactory.COL_BRAND_NAVY if is_sel else Color.WHITE)
			cta_lbl.text = "✓ 已选为初创总部" if is_sel else "选择此办公楼"
	if (_start_wizard_step == 1 or _start_wizard_step == 2) and _city_view != null and state == null:
		_city_view.set_selected_landmark(lid)
	_refresh_step2_map_pins()


func _select_protagonist(pid: String) -> void:
	if _start_wizard_step == 0 and _is_automated_test_run():
		_set_start_wizard_step(1, false)
	selected_protagonist = _start_flow.select_protagonist(pid) if _start_flow != null else pid
	_refresh_founder_controls()
	for k in _protag_cards.keys():
		var info: Dictionary = _protag_cards[k]
		var card: UiWidgets.StraddlingBadgeCard = info["card"]
		var wrap: MarginContainer = info["wrap"]
		var pick_b: Button = info.get("pick_btn", null)
		var is_sel: bool = String(k) == pid
		if is_sel:
			_reveal_selected_founder.call_deferred()
		wrap.add_theme_constant_override("margin_top", 2)
		wrap.add_theme_constant_override("margin_bottom", 2)
		card.set_selected(is_sel)
		if pick_b != null:
			pick_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if is_sel:
				pick_b.text = "✓ 当前已选身世"
				pick_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				pick_b.custom_minimum_size = Vector2(0.0, 34.0)
				UiWidgets.style_console_key(pick_b, true, ThemeFactory.COL_GOLD, false)
			else:
				pick_b.text = "选择身世"
				pick_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				pick_b.custom_minimum_size = Vector2(96.0, 32.0)
				UiWidgets.style_console_key(pick_b, false, ThemeFactory.COL_GOLD, false)
	_refresh_start_wizard_styles()


func _find_first_save_path() -> String:
	if _save_flow == null:
		return ""
	return _save_flow.find_first_save_path()


func _show_start_screen() -> void:
	state = null
	_preview_map_active = false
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
	_pending_grade_banner.clear()
	_pending_era_transition.clear()
	if _celebration != null and _celebration.has_method("stop"):
		_celebration.stop()
	if _start_kv_tex != null and _start_kv_tex.texture == null:
		_start_kv_tex.texture = ThemeFactory.get_title_key_art_tex()
	_start_screen.visible = true
	_game_layer.visible = false
	var return_step: int = _intro_return_step
	_intro_return_step = 0
	_set_start_wizard_step(return_step if return_step > 0 else (1 if _is_automated_test_run() else 0), false)
	PlatformBridge.set_rich_presence("在主菜单筹备创业")
	var latest_p: String = _find_first_save_path()
	if _btn_load_start != null:
		_btn_load_start.visible = not latest_p.is_empty()
	if _btn_title_continue != null and _lbl_title_continue_sub != null:
		var has_save: bool = not latest_p.is_empty()
		_btn_title_continue.disabled = not has_save
		if _lbl_title_continue_main != null:
			_lbl_title_continue_main.add_theme_color_override("font_color", ThemeFactory.COL_BRAND_NAVY if has_save else ThemeFactory.COL_MUTED)
		_lbl_title_continue_sub.add_theme_color_override("font_color", ThemeFactory.COL_BRAND_NAVY_RAISED if has_save else ThemeFactory.COL_MUTED)
		if has_save:
			# 禁用态助手会把指针复位为箭头，有存档时需恢复为手型
			_btn_title_continue.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var lm_s: Dictionary = GameState.slot_meta(latest_p)
			_lbl_title_continue_sub.text = "%s · %s · %s" % [
				String(lm_s.get("date", "")),
				String(lm_s.get("company_name", "")),
				ThemeFactory.fmt_compact_money(int(lm_s.get("cash", 0))),
			]
		else:
			_lbl_title_continue_sub.text = "暂无历史存档，请点击下方开启新创业征程"
			# V2.8 统一禁用态：无存档时「继续经营」置灰 + 指针复位 + 原因提示
			ThemeFactory.apply_disabled_state(_btn_title_continue, "尚无历史存档：请先点击下方『开启新创业征程』")
	var cpro: Dictionary = ProfileStore.load_profile().get("completed_protags", {})
	for pk in _protag_cards.keys():
		var cb_n: Control = (_protag_cards[pk] as Dictionary).get("clear_badge", null)
		if cb_n != null:
			cb_n.visible = bool(cpro.get(String(pk), false))
	if _audio != null:
		var sdef_st: Dictionary = TurnEngine.SCENARIO_DEFS.get(selected_scenario, TurnEngine.SCENARIO_DEFS["1984"]) as Dictionary
		_audio.set_era_year(int(sdef_st.get("year", 1984)))
	if _intro_overlay == null or not _intro_overlay.visible:
		if _start_wizard_step == 0:
			var focus_t0: Button = _btn_title_continue if (_btn_title_continue != null and not _btn_title_continue.disabled) else _btn_title_new_run
			if focus_t0 != null:
				focus_t0.call_deferred("grab_focus")
		elif _start_wizard_step == 2 and _btn_start_main != null:
			_btn_start_main.call_deferred("grab_focus")


func _ensure_intro_overlay() -> void:
	if _intro_overlay != null:
		return
	var intro_layer: CanvasLayer = CanvasLayer.new()
	intro_layer.layer = 20
	add_child(intro_layer)
	var intro_sc: GDScript = load("res://scenes/intro_scroll_overlay.gd") as GDScript
	_intro_overlay = intro_sc.new()
	_intro_overlay.theme = theme
	_intro_overlay.finished.connect(func() -> void:
		_mark_intro_seen()
		if state == null:
			_show_start_screen()
	)
	intro_layer.add_child(_intro_overlay)
	_intro_overlay.call("apply_safe_area", _safe_insets)


func _show_intro_scroll() -> void:
	_ensure_intro_overlay()
	var foc_now: Control = get_viewport().gui_get_focus_owner()
	if foc_now != null:
		foc_now.release_focus()
	if _intro_overlay != null:
		# 开局向导第 1/2 步内观赏画卷：看完回到原步骤（主菜单与游戏内观赏不受影响）
		_intro_return_step = _start_wizard_step if state == null else 0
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

	# 1. 100% 全屏满铺 3D 城市沙盘与办公室实景（冷启动标题页期间延迟建图，进局/进 Step2 时按需即建）
	_city_view = CityMapView.new()
	_city_view.defer_3d_init = true
	_city_view.set_graphics_quality(_audio.effective_graphics_quality())
	_city_view.use_system_clock_sky = true
	_city_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_city_view.landmark_clicked.connect(func(lm_id: int) -> void:
		if state == null:
			if _start_wizard_step == 2 and _starter_office_cards.has(lm_id):
				_select_starter_office(lm_id)
			return
		if _diorama_mode:
			_set_diorama_mode(false)
		_city_view.set_selected_landmark(lm_id)
		_open_ui_panel("landmark", lm_id)
	)
	_city_view.ad_banner_clicked.connect(func() -> void:
		if state == null:
			return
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
	_office_view.facility_upgrade_requested.connect(_on_office_facility_upgrade)
	_game_layer.add_child(_office_view)

	_build_top_hud()
	_build_command_strip()
	_build_map_overlays()
	_build_bottom_dock_and_turn_pod()
	_build_modal_panels_layer()
	# 固定高度的紧凑 HUD 控件登记为触控豁免（见 _mark_compact_hud_controls 的理由说明）
	_mark_compact_hud_controls()


func _build_top_hud() -> void:
	# 2. v3.2 顶部轻薄 48px 单一浅瓷毛玻璃通栏（左：品牌排名与日历 | 中：财务核心指标 | 右：视图切换与系统工具）
	var top_margin: MarginContainer = MarginContainer.new()
	_top_hud_margin = top_margin
	top_margin.anchor_left = 0.0
	top_margin.anchor_right = 1.0
	top_margin.anchor_top = 0.0
	top_margin.offset_bottom = 56
	top_margin.add_theme_constant_override("margin_left", 14)
	top_margin.add_theme_constant_override("margin_right", 14)
	top_margin.add_theme_constant_override("margin_top", 8)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(top_margin)

	var hud_bar: PanelContainer = PanelContainer.new()
	hud_bar.custom_minimum_size = Vector2(0, 48)
	hud_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hud_bar.add_theme_stylebox_override("panel", ThemeFactory.make_hud_bar_box(12, 12, 4))
	top_margin.add_child(hud_bar)

	var top_row: HBoxContainer = HBoxContainer.new()
	_top_row = top_row
	top_row.add_theme_constant_override("separation", 6)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_bar.add_child(top_row)

	# 左区：公司徽标 + 排名 + 年代 + 季节日历
	var st_hb: HBoxContainer = HBoxContainer.new()
	st_hb.add_theme_constant_override("separation", 6)
	st_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_child(st_hb)

	var emb_top: Texture2D = ThemeFactory.get_brand_emblem_tex()
	if emb_top != null:
		var emb_tr2: TextureRect = TextureRect.new()
		emb_tr2.texture = emb_top
		emb_tr2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emb_tr2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emb_tr2.custom_minimum_size = Vector2(24, 24)
		emb_tr2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		st_hb.add_child(emb_tr2)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 0)
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	st_hb.add_child(bv)
	var b_top: HBoxContainer = HBoxContainer.new()
	b_top.add_theme_constant_override("separation", 5)
	bv.add_child(b_top)
	_lbl_company = UiWidgets.make_label("创业之路", 13, ThemeFactory.COL_HUD_TEXT, true)
	b_top.add_child(_lbl_company)
	var rk_wrap: PanelContainer = PanelContainer.new()
	rk_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rk_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 4, 1, 5, 0))
	b_top.add_child(rk_wrap)
	_lbl_rank_badge = UiWidgets.make_label("估值 —", 12, ThemeFactory.COL_GOLD_DARK, true)
	_lbl_rank_badge.mouse_filter = Control.MOUSE_FILTER_PASS
	rk_wrap.add_child(_lbl_rank_badge)
	_lbl_era = UiWidgets.make_label("1984-1989 · 中关村起步", 12, ThemeFactory.COL_HUD_MUTED)
	_lbl_era.mouse_filter = Control.MOUSE_FILTER_PASS
	bv.add_child(_lbl_era)

	var div_s1: ColorRect = ColorRect.new()
	div_s1.color = ThemeFactory.COL_BORDER_LIGHT
	div_s1.custom_minimum_size = Vector2(1, 24)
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
	_season_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_BORDER, 4, 1, 5, 0))
	_lbl_season_badge = UiWidgets.make_label("冬", 12, ThemeFactory.COL_AGENCY_DARK, true)
	_season_pill.add_child(_lbl_season_badge)
	date_row.add_child(_season_pill)
	_lbl_date = UiWidgets.make_label("1984年01月", 13, ThemeFactory.COL_TEXT, true)
	_lbl_date.add_theme_font_override("font", ThemeFactory.get_mono_bold_font())
	date_row.add_child(_lbl_date)
	_year_prog_bar = ProgressBar.new()
	_year_prog_bar.max_value = 12.0
	_year_prog_bar.value = 1.0
	_year_prog_bar.show_percentage = false
	_year_prog_bar.custom_minimum_size = Vector2(82, 3)
	_year_prog_bar.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, Color(0, 0, 0, 0), 1, 0, 0, 0))
	_year_prog_bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 1, 0, 0, 0))
	dv_col.add_child(_year_prog_bar)

	var cash_cap: PanelContainer = PanelContainer.new()
	_cash_cap = cash_cap
	cash_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cash_cap.tooltip_text = "点击打开【总裁看板】查看现金流归因与财务报表 (R)"
	cash_cap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cash_cap.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_POSITIVE_BORDER, 8, 1, 8, 2))
	cash_cap.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_open_ui_panel("report")
	)
	var cash_hb: HBoxContainer = HBoxContainer.new()
	cash_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cash_hb.add_theme_constant_override("separation", 5)
	cash_cap.add_child(cash_hb)
	_lbl_cash = UiWidgets.make_label("¥100,000", 18, ThemeFactory.COL_GREEN_DARK, true)
	_lbl_cash.add_theme_font_override("font", ThemeFactory.get_mono_bold_font())
	cash_hb.add_child(_lbl_cash)
	_net_delta_pill = PanelContainer.new()
	_net_delta_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_net_delta_pill.visible = false
	_net_delta_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_net_delta_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_POSITIVE_BORDER, 4, 1, 5, 1))
	_lbl_net_delta = UiWidgets.make_label("待结算/月", 12, ThemeFactory.COL_PRIMARY, true)
	_net_delta_pill.add_child(_lbl_net_delta)
	cash_hb.add_child(_net_delta_pill)
	_streak_pill = PanelContainer.new()
	_streak_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak_pill.visible = false
	_streak_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_streak_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 4, 1, 5, 1))
	_lbl_streak = UiWidgets.make_label("", 12, ThemeFactory.COL_GOLD_DARK, true)
	_streak_pill.add_child(_lbl_streak)
	cash_hb.add_child(_streak_pill)

	_debt_wrap = HBoxContainer.new()
	_debt_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_debt_wrap.add_theme_constant_override("separation", 3)
	_debt_wrap.add_child(UiWidgets.make_label("债", 12, ThemeFactory.COL_RED_DARK, true))
	_lbl_debt = UiWidgets.make_label("¥0", 12, ThemeFactory.COL_RED, true)
	_debt_wrap.add_child(_lbl_debt)

	var rep_cap: PanelContainer = PanelContainer.new()
	_hud_rep_cap = rep_cap
	rep_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rep_cap.tooltip_text = "点击进入【公司总部】查看团队、总部等级与部门脉搏 (快捷键 2)"
	rep_cap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	rep_cap.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_CARD_BORDER, 8, 1, 8, 2))
	rep_cap.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if _panels.visible:
				_panels.close_panel()
			_switch_main_view("office")
	)
	_lbl_rep = UiWidgets.make_label("★ 声望 14 · Lv.1总部", 12, ThemeFactory.COL_HUD_TEXT, true)
	rep_cap.add_child(_lbl_rep)

	var top_spc_l: Control = Control.new()
	top_spc_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spc_l.custom_minimum_size = Vector2(1, 1)
	top_spc_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_spc_l)

	# 中央财务指标集群（直接融入统一 48px 通栏，无多余浮岛套框）
	var metric_hb: HBoxContainer = HBoxContainer.new()
	metric_hb.add_theme_constant_override("separation", 8)
	metric_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_child(metric_hb)
	metric_hb.add_child(cash_cap)
	metric_hb.add_child(_debt_wrap)
	metric_hb.add_child(rep_cap)

	var top_spc_r: Control = Control.new()
	top_spc_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spc_r.custom_minimum_size = Vector2(1, 1)
	top_spc_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_spc_r)

	# 右区视图切换槽（内嵌凹槽式分段切换，保持 _btn_city->swh->sw_pill->_top_row 三跳层级）
	var sw_pill: PanelContainer = PanelContainer.new()
	sw_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw_pill.add_theme_stylebox_override("panel", ThemeFactory.make_tab_track_box())
	top_row.add_child(sw_pill)
	var swh: HBoxContainer = HBoxContainer.new()
	swh.add_theme_constant_override("separation", 2)
	sw_pill.add_child(swh)

	_btn_city = UiWidgets.make_icon_button("地图", "map")
	_btn_city.add_theme_font_size_override("font_size", 12)
	_btn_city.add_theme_constant_override("h_separation", 4)
	_btn_city.tooltip_text = "中关村 3D 实景大地图：旋转缩放、选址入驻与地标管理 (1 / Tab)"
	_btn_city.pressed.connect(func() -> void:
		if _panels.visible:
			_panels.close_panel()
		_switch_main_view("city")
	)
	swh.add_child(_btn_city)

	_btn_office = UiWidgets.make_icon_button("公司", "company")
	_btn_office.add_theme_font_size_override("font_size", 12)
	_btn_office.add_theme_constant_override("h_separation", 4)
	_btn_office.tooltip_text = "公司总部实景：点击员工头像一对一交谈派任务 (2 / Tab)"
	_btn_office.pressed.connect(func() -> void:
		if _panels.visible:
			_panels.close_panel()
		_switch_main_view("office")
	)
	swh.add_child(_btn_office)

	var div_s2: ColorRect = ColorRect.new()
	div_s2.color = ThemeFactory.COL_BORDER_LIGHT
	div_s2.custom_minimum_size = Vector2(1, 24)
	div_s2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(div_s2)

	# 右区系统工具组（直接融入统一 48px 通栏）
	var sys_hb: HBoxContainer = HBoxContainer.new()
	sys_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sys_hb.add_theme_constant_override("separation", 3)
	top_row.add_child(sys_hb)

	_btn_autopilot = Button.new()
	_btn_autopilot.text = "托管"
	_btn_autopilot.tooltip_text = "运营自动驾驶与本月真决策待办（L1 非模态浮卡，不遮挡 3D 城景）"
	_btn_autopilot.custom_minimum_size = Vector2(56, 28)
	_btn_autopilot.add_theme_font_size_override("font_size", 12)
	_btn_autopilot.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_hud_pill_tab(_btn_autopilot, false)
	_btn_autopilot.pressed.connect(func() -> void: _toggle_autopilot_popover())
	sys_hb.add_child(_btn_autopilot)
	_dot_autopilot = UiWidgets.attach_hud_badge_dot(_btn_autopilot, ThemeFactory.COL_RED)
	_dot_autopilot.offset_left = -11.0
	_dot_autopilot.offset_top = 5.0
	_dot_autopilot.offset_right = -3.0
	_dot_autopilot.offset_bottom = 13.0
	_dot_autopilot.visible = false

	_btn_hide_ui = Button.new()
	_btn_hide_ui.text = "观景"
	_btn_hide_ui.tooltip_text = "隐藏全部 HUD 纯享 3D 中关村城景（快捷键 H）"
	_btn_hide_ui.custom_minimum_size = Vector2(44, 28)
	_btn_hide_ui.add_theme_font_size_override("font_size", 12)
	ThemeFactory.style_hud_pill_tab(_btn_hide_ui, false)
	_btn_hide_ui.pressed.connect(func() -> void: _set_diorama_mode(true))
	sys_hb.add_child(_btn_hide_ui)

	_btn_inbox = UiWidgets.make_icon_button("", "mail")
	_btn_inbox.name = "InboxHudBtn"
	_btn_inbox.tooltip_text = "重要消息中心：查看并管理挖角、跳槽与大事件记录 (快捷键 M)"
	_btn_inbox.custom_minimum_size = Vector2(30, 28)
	ThemeFactory.style_hud_pill_tab(_btn_inbox, false)
	_btn_inbox.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn_inbox.pressed.connect(func() -> void:
		if _panels.visible and _panels.get("_current_panel") == "inbox":
			_panels.close_panel()
		else:
			_open_ui_panel("inbox")
	)
	sys_hb.add_child(_btn_inbox)
	_dot_inbox = UiWidgets.attach_hud_badge_dot(_btn_inbox, ThemeFactory.COL_RED)
	_dot_inbox.offset_left = -9.0
	_dot_inbox.offset_top = 3.0
	_dot_inbox.offset_right = -2.0
	_dot_inbox.offset_bottom = 10.0
	_dot_inbox.visible = false

	var b_set: Button = UiWidgets.make_icon_button("", "settings")
	b_set.tooltip_text = "系统设置：存档/读档、音乐音量、全屏与退出（F5 = 快存并覆盖存档槽 1）"
	b_set.custom_minimum_size = Vector2(30, 28)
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
	_guide_wrap.offset_top = 104
	_guide_wrap.offset_bottom = 104
	_guide_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(_guide_wrap)

	_guide_card = PanelContainer.new()
	_guide_card.custom_minimum_size = Vector2(420, 0)
	_guide_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_guide_card.add_theme_stylebox_override("panel", _make_guide_card_box(false))
	_guide_wrap.add_child(_guide_card)
	_office_view.guide_card = _guide_card

	_guide_box = VBoxContainer.new()
	_guide_box.add_theme_constant_override("separation", 6)
	_guide_card.add_child(_guide_box)


func _build_command_strip() -> void:
	# V2.9 #31 对齐（D2）：时间控制（暂停 / 推进 / 快进）并入顶栏左上品牌簇，
	# 不再占用顶栏下方的独立指挥条；「总部 · 卖场 · 月吞吐」留在第二行、紧邻左上筛选条右侧。
	var time_island: PanelContainer = PanelContainer.new()
	time_island.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 9, 9, 3, 12))
	UiWidgets.attach_brass_hud_rivets(time_island)
	time_island.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _top_row != null:
		_top_row.add_child(time_island)
		_top_row.move_child(time_island, 1)
	time_island.visible = SHOW_TIME_STRIP

	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 7)
	thb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_island.add_child(thb)

	# V2.9 经营时间控制三键：图标承担即时识别，Tooltip 承担无障碍与精确定义。
	# 这不是实时游戏倍速，而是「暂停经营时间 / 单月结算 / 季度快进」。
	_btn_time_pause = Button.new()
	_btn_time_pause.text = "Ⅱ"
	_btn_time_pause.tooltip_text = "暂停经营时间：暂停期间禁止推进下一月与季度快进"
	_btn_time_pause.custom_minimum_size = Vector2(32, 28)
	_btn_time_pause.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_time_pause.add_theme_font_size_override("font_size", 14)
	_btn_time_pause.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_hud_button(_btn_time_pause, ThemeFactory.COL_GOLD, 6, 8, 3)
	_btn_time_pause.pressed.connect(_on_time_pause_toggled)
	thb.add_child(_btn_time_pause)

	_btn_time_step = Button.new()
	_btn_time_step.text = "▶"
	_btn_time_step.tooltip_text = "推进 1 个经营月（快捷键 Space）"
	_btn_time_step.custom_minimum_size = Vector2(32, 28)
	_btn_time_step.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_time_step.add_theme_font_size_override("font_size", 15)
	_btn_time_step.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_hud_button(_btn_time_step, ThemeFactory.COL_GOLD, 6, 8, 3)
	_btn_time_step.pressed.connect(_on_advance_month)
	thb.add_child(_btn_time_step)

	_btn_time_ff = Button.new()
	_btn_time_ff.text = "▶▶"
	_btn_time_ff.tooltip_text = "快进 1 个季度：连续推进最多 3 个月，遇重大事件自动暂停（Shift+Space）"
	_btn_time_ff.custom_minimum_size = Vector2(38, 28)
	_btn_time_ff.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_time_ff.add_theme_font_size_override("font_size", 13)
	_btn_time_ff.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_hud_button(_btn_time_ff, ThemeFactory.COL_GOLD, 6, 8, 3)
	_btn_time_ff.pressed.connect(_on_advance_quarter)
	thb.add_child(_btn_time_ff)

	_lbl_time_paused = UiWidgets.make_label("时间已暂停", 12, ThemeFactory.COL_GOLD_DARK, true)
	_lbl_time_paused.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_lbl_time_paused.visible = false
	thb.add_child(_lbl_time_paused)

	# 第二行：总部 + 卖场数与上月门店吞吐（真实 state：owned_sites 的 role 与 last_month_summary.units）
	var strip: PanelContainer = PanelContainer.new()
	_cmd_strip = strip
	strip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	strip.anchor_left = 1.0
	strip.anchor_right = 1.0
	strip.anchor_top = 0.0
	strip.anchor_bottom = 0.0
	strip.offset_left = -280.0
	strip.offset_right = -80.0
	strip.offset_top = 62.0
	strip.offset_bottom = 96.0
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 9, 9, 3, 12))
	UiWidgets.attach_brass_hud_rivets(strip)
	_game_layer.add_child(strip)
	strip.visible = SHOW_TIME_STRIP

	var shb: HBoxContainer = HBoxContainer.new()
	shb.add_theme_constant_override("separation", 7)
	shb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(shb)

	var sites_cap: PanelContainer = PanelContainer.new()
	sites_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sites_cap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.06, 0.085, 0.078, 0.62), ThemeFactory.COL_HUD_BORDER, 6, 1, 9, 3))
	_lbl_net_sites = UiWidgets.make_label("总部 0 · 卖场 0 · 月吞吐 待结算", 12, ThemeFactory.COL_HUD_TEXT, true)
	sites_cap.add_child(_lbl_net_sites)
	shb.add_child(sites_cap)


func _on_time_pause_toggled() -> void:
	_time_paused = not _time_paused
	_style_time_pause_btn()
	if _lbl_time_paused != null:
		_lbl_time_paused.visible = _time_paused
	if _audio != null:
		_audio.play_sfx("click")


func _style_time_pause_btn() -> void:
	if _btn_time_pause == null:
		return
	ThemeFactory.style_hud_button(_btn_time_pause, ThemeFactory.COL_GOLD, 6, 8, 3)
	if _time_paused:
		_btn_time_pause.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_GOLD, ThemeFactory.COL_BRASS_FRAME_HI, 6, 1, 8, 3, 0))
		_btn_time_pause.add_theme_color_override("font_color", ThemeFactory.COL_BRAND_NAVY)
		_btn_time_pause.tooltip_text = "经营时间已暂停：点击恢复月度与季度推进"
	else:
		_btn_time_pause.tooltip_text = "暂停经营时间推进：暂停期间禁止推进下一月与季度快进"


func _refresh_command_strip() -> void:
	if state == null:
		return
	var hq_n: int = 0
	var store_n: int = 0
	for s in state.owned_sites:
		var sd: Dictionary = s as Dictionary
		var r: String = String(sd.get("role", ""))
		if r == "hq":
			hq_n += 1
		elif r == "store":
			store_n += 1
	var units_n: int = -1
	if not state.last_month_summary.is_empty():
		units_n = int(state.last_month_summary.get("units", 0))
	if _lbl_net_sites != null:
		_lbl_net_sites.text = "总部 %d · 卖场 %d · 月吞吐 %s" % [
			hq_n,
			store_n,
			("%d台" % units_n) if units_n >= 0 else "待结算",
		]


func _build_map_overlays() -> void:
	# 4. 右下角紧凑 3D 缩放与罗盘微条（紧贴回合舱正上方，照顾触控板用户，开抽屉或切办公视图时自动隐藏）
	var zoom_island: PanelContainer = PanelContainer.new()
	_zoom_pod = zoom_island
	zoom_island.anchor_left = 1.0
	zoom_island.anchor_right = 1.0
	zoom_island.anchor_top = 1.0
	zoom_island.anchor_bottom = 1.0
	zoom_island.offset_left = -58
	zoom_island.offset_right = -14
	zoom_island.offset_top = -274
	zoom_island.offset_bottom = -68
	if ThemeFactory.touch_mode_active:
		# 镜头条容纳六个纵向排列的触控按钮及间距。
		zoom_island.offset_left = -74
		zoom_island.offset_top = -360
	zoom_island.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 9, 4, 5, 12))
	_game_layer.add_child(zoom_island)
	var zvb: VBoxContainer = VBoxContainer.new()
	zvb.add_theme_constant_override("separation", 4)
	zvb.alignment = BoxContainer.ALIGNMENT_CENTER
	zoom_island.add_child(zvb)
	for zspec in [
		{"k": "in", "t": "+", "sz": 14, "tip": "放大 3D 视野（滚轮上滚）"},
		{"k": "out", "t": "−", "sz": 14, "tip": "缩小 3D 视野（滚轮下滚）"},
		{"k": "street", "t": "街景", "sz": 11, "tip": "低角度街景特写：近看公交候车亭、骑行流与运河行人"},
		{"k": "top", "t": "俯视", "sz": 11, "tip": "顶视图：正交俯视快速找地块与路网"},
		{"k": "hq", "t": "总部", "sz": 11, "tip": "镜头飞向我方公司总部"},
		{"k": "rst", "t": "↻", "sz": 14, "tip": "一键返回群岛全景（正北）"},
	]:
		var zb: Button = Button.new()
		zb.text = String(zspec["t"])
		zb.tooltip_text = String(zspec["tip"])
		zb.custom_minimum_size = Vector2(36, 28)
		zb.add_theme_font_size_override("font_size", int(zspec["sz"]))
		zb.add_theme_font_override("font", ThemeFactory.get_bold_font())
		ThemeFactory.style_hud_pill_tab(zb, false)
		var zk: String = String(zspec["k"])
		zb.pressed.connect(func() -> void: _on_zoom_pod_action(zk))
		zvb.add_child(zb)

	# 4a-2. 左下角活城脉搏与商情微胶囊（对照 #31 古铜铆钉底栏风格，点击直切低角度街景）
	_city_pulse_pill = PanelContainer.new()
	_city_pulse_pill.anchor_left = 0.0
	_city_pulse_pill.anchor_right = 0.0
	_city_pulse_pill.anchor_top = 1.0
	_city_pulse_pill.anchor_bottom = 1.0
	_city_pulse_pill.offset_left = 14
	_city_pulse_pill.offset_right = 214
	_city_pulse_pill.offset_top = -48
	_city_pulse_pill.offset_bottom = -12
	_city_pulse_pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_city_pulse_pill.add_theme_stylebox_override("panel", ThemeFactory.make_brass_hud_panel(10, 10, 4, 2))
	ThemeFactory.attach_brass_rivets(_city_pulse_pill)
	_city_pulse_pill.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_on_zoom_pod_action("street")
	)
	_game_layer.add_child(_city_pulse_pill)
	_city_pulse_pill.visible = SHOW_CITY_PULSE

	_twin_city_capsule = TwinCityCapsule.new()
	_twin_city_capsule.anchor_left = 0.0
	_twin_city_capsule.anchor_right = 0.0
	_twin_city_capsule.anchor_top = 1.0
	_twin_city_capsule.anchor_bottom = 1.0
	_twin_city_capsule.offset_left = 14
	_twin_city_capsule.offset_top = -126
	_twin_city_capsule.offset_bottom = -76
	_twin_city_capsule.city_selected.connect(_on_switch_city)
	_twin_city_capsule.open_sv_requested.connect(_on_open_sv_requested)
	_game_layer.add_child(_twin_city_capsule)

	_short_war_strip = ShortWarStrip.new()
	_short_war_strip.open_defense_requested.connect(func() -> void: _open_ui_panel("global_trade", 3))
	_game_layer.add_child(_short_war_strip)
	var cp_hb: HBoxContainer = HBoxContainer.new()
	cp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cp_hb.add_theme_constant_override("separation", 6)
	_city_pulse_pill.add_child(cp_hb)
	var cp_ic: TextureRect = TextureRect.new()
	cp_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cp_ic.texture = ThemeFactory.get_icon("news")
	cp_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cp_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cp_ic.custom_minimum_size = Vector2(15, 15)
	cp_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cp_hb.add_child(cp_ic)
	_lbl_city_pulse = UiWidgets.make_label("实况 · 32车 · 96人", 11, ThemeFactory.COL_HUD_TEXT, true)
	_lbl_city_pulse.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_city_pulse.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lbl_city_pulse.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cp_hb.add_child(_lbl_city_pulse)

	# 4b. 左上角 3D 沙盘筛选条（下拉主入口 + 高频「空地 / 我方」一键直达胶囊）
	_map_filter_bar = PanelContainer.new()
	_map_filter_bar.anchor_left = 0.0
	_map_filter_bar.anchor_right = 0.0
	_map_filter_bar.anchor_top = 0.0
	_map_filter_bar.anchor_bottom = 0.0
	_map_filter_bar.offset_left = 14
	_map_filter_bar.offset_right = 368
	_map_filter_bar.offset_top = 64
	_map_filter_bar.offset_bottom = 96
	_map_filter_bar.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 11, 5, 3, 12))
	_game_layer.add_child(_map_filter_bar)
	var fhb: HBoxContainer = HBoxContainer.new()
	fhb.add_theme_constant_override("separation", 4)
	fhb.alignment = BoxContainer.ALIGNMENT_CENTER
	_map_filter_bar.add_child(fhb)
	_map_filter_capsule_btn = Button.new()
	_map_filter_capsule_btn.text = "筛选：全部街区 ▾"
	_map_filter_capsule_btn.tooltip_text = "展开/收起地图筛选：全部街区 / 专卖卖场 / 科研大厦 / 智造工厂 / 待拍空地 / 我方据点 / 友商版图"
	_map_filter_capsule_btn.custom_minimum_size = Vector2(150, 24)
	_map_filter_capsule_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_filter_capsule_btn.add_theme_font_size_override("font_size", 12)
	_map_filter_capsule_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_hud_pill_tab(_map_filter_capsule_btn, false)
	_map_filter_capsule_btn.add_theme_color_override("font_color", ThemeFactory.COL_HUD_TEXT)
	_map_filter_capsule_btn.pressed.connect(func() -> void: _toggle_map_filter_popup())
	fhb.add_child(_map_filter_capsule_btn)
	_map_quick_vacant_btn = Button.new()
	_map_quick_vacant_btn.text = "空地"
	_map_quick_vacant_btn.tooltip_text = "一键高亮/取消高亮地图上全部已开放可拍购自建的储备空地"
	_map_quick_vacant_btn.custom_minimum_size = Vector2(76, 24)
	_map_quick_vacant_btn.add_theme_font_size_override("font_size", 11)
	_map_quick_vacant_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_hud_pill_tab(_map_quick_vacant_btn, false)
	_map_quick_vacant_btn.pressed.connect(func() -> void:
		var next_fk: String = "all" if (_city_view != null and _city_view.active_filter == "vacant") else "vacant"
		_on_map_filter_clicked(next_fk)
	)
	fhb.add_child(_map_quick_vacant_btn)
	_map_quick_own_btn = Button.new()
	_map_quick_own_btn.text = "我方"
	_map_quick_own_btn.tooltip_text = "一键高亮/取消高亮我方已入驻、囤地或在建的全部据点"
	_map_quick_own_btn.custom_minimum_size = Vector2(72, 24)
	_map_quick_own_btn.add_theme_font_size_override("font_size", 11)
	_map_quick_own_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_hud_pill_tab(_map_quick_own_btn, false)
	_map_quick_own_btn.pressed.connect(func() -> void:
		var next_fk: String = "all" if (_city_view != null and _city_view.active_filter == "own") else "own"
		_on_map_filter_clicked(next_fk)
	)
	fhb.add_child(_map_quick_own_btn)
	_map_tools_button = Button.new()
	_map_tools_button.custom_minimum_size = Vector2(104, 44)
	_map_tools_button.pressed.connect(func() -> void:
		_map_tools_open = not _map_tools_open
		_map_ad_manual_open = false
		_sync_map_overlay_visibility()
	)
	fhb.add_child(_map_tools_button)

	# 4b-1. 筛选下拉列表（默认收起；点选项后自动收起）
	_map_filter_popup = PanelContainer.new()
	_map_filter_popup.anchor_left = 0.0
	_map_filter_popup.anchor_right = 0.0
	_map_filter_popup.anchor_top = 0.0
	_map_filter_popup.anchor_bottom = 0.0
	_map_filter_popup.offset_left = 14
	_map_filter_popup.offset_right = 234
	_map_filter_popup.offset_top = 100
	_map_filter_popup.offset_bottom = 340
	_map_filter_popup.visible = false
	var filter_style := ThemeFactory.make_hud_island_box(false, 11, 8, 6, 14)
	filter_style.bg_color.a = 1.0
	_map_filter_popup.add_theme_stylebox_override("panel", filter_style)
	_map_filter_popup.visibility_changed.connect(func() -> void:
		if _guide_wrap != null:
			_guide_wrap.visible = not _diorama_mode and not _map_filter_popup.visible
		if _city_view != null:
			_city_view._mark_labels_dirty()
	)
	_game_layer.add_child(_map_filter_popup)
	_filter_grid = GridContainer.new()
	_filter_grid.add_theme_constant_override("h_separation", 8)
	_filter_grid.add_theme_constant_override("v_separation", 4)
	_map_filter_popup.add_child(_filter_grid)
	_map_filter_btns.clear()
	for fspec in [
		{"k": "all", "t": "全部街区", "tip": "显示完整中关村 3D 沙盘"},
		{"k": "store", "t": "专卖卖场", "tip": "高亮当前年代可作为专卖卖场经营的地标"},
		{"k": "lab", "t": "科研大厦", "tip": "高亮当前年代可作为研发实验室入驻的地标"},
		{"k": "factory", "t": "智造工厂", "tip": "高亮当前年代可作为生产工厂租建的地标"},
		{"k": "vacant", "t": "待拍空地", "tip": "一键高亮地图上全部可拍购自建的储备空地"},
		{"k": "own", "t": "我方据点", "tip": "高亮我方已入驻或已拍下的地块"},
		{"k": "rival", "t": "友商版图", "tip": "高亮中关村友商企业总部版图"},
	]:
		var fb: Button = Button.new()
		var fk: String = String(fspec["k"])
		fb.text = String(fspec["t"])
		fb.tooltip_text = String(fspec["tip"])
		fb.custom_minimum_size = Vector2(0, 26)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		fb.add_theme_font_size_override("font_size", 12)
		fb.add_theme_font_override("font", ThemeFactory.get_bold_font())
		ThemeFactory.style_hud_pill_tab(fb, fk == "all")
		fb.pressed.connect(func() -> void: _on_map_filter_clicked(fk))
		_filter_grid.add_child(fb)
		_map_filter_btns[fk] = fb

	# 4b-2. 右上角 V2.8 多岛分区镜头直达微胶囊（主岛 / 群岛 / 五道口 / 上地 / 永丰一键跨桥飞跃，动态标示年代开放与空地数）
	_map_district_bar = PanelContainer.new()
	_map_district_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_map_district_bar.anchor_left = 1.0
	_map_district_bar.anchor_right = 1.0
	_map_district_bar.anchor_top = 0.0
	_map_district_bar.anchor_bottom = 0.0
	_map_district_bar.offset_left = -382
	_map_district_bar.offset_right = -14
	_map_district_bar.offset_top = 100
	_map_district_bar.offset_bottom = 132
	_map_district_bar.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 11, 7, 4, 10))
	_game_layer.add_child(_map_district_bar)
	var dhb_isl: HBoxContainer = HBoxContainer.new()
	dhb_isl.add_theme_constant_override("separation", 4)
	dhb_isl.alignment = BoxContainer.ALIGNMENT_CENTER
	_map_district_bar.add_child(dhb_isl)
	_map_district_btns.clear()
	# 当前镜头层级提示：中性石板灰标签（不与激活钢蓝片区胶囊争抢视觉焦点）
	_map_lens_label = UiWidgets.make_label("全景", 11, ThemeFactory.COL_MUTED, true)
	_map_lens_label.tooltip_text = "当前镜头层级：全景 / 区域 / 街景 / 顶视 / 聚焦（选中地标）/ 自由（手动移动镜头后）"
	_map_lens_label.custom_minimum_size = Vector2(28, 24)
	_map_lens_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_lens_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dhb_isl.add_child(_map_lens_label)
	for dspec in [
		{"k": "core", "t": "主岛", "tip": "镜头回到中关村核心主岛（24 街区）"},
		{"k": "overview", "t": "群岛", "tip": "拉远俯瞰中关村主岛 + 三大跨云桥副岛（48 街区全景）"},
		{"k": "mountain_view", "t": "山景城", "tip": "镜头飞向【山景城花园园区】", "sv_only": true},
		{"k": "wudaokou", "t": "五道口", "tip": "镜头跨桥飞向东侧【五道口科研副岛】"},
		{"k": "shangdi", "t": "上地", "tip": "镜头跨桥飞向北侧【上地信息产业副岛】"},
		{"k": "yongfeng", "t": "永丰", "tip": "镜头跨桥飞向西侧【永丰智造新城副岛】"},
	]:
		var db_isl: Button = Button.new()
		var dk_isl: String = String(dspec["k"])
		db_isl.text = String(dspec["t"])
		db_isl.tooltip_text = String(dspec["tip"])
		db_isl.visible = not bool(dspec.get("sv_only", false))
		db_isl.custom_minimum_size = Vector2(0, 24)
		db_isl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db_isl.add_theme_font_size_override("font_size", 11)
		db_isl.add_theme_font_override("font", ThemeFactory.get_bold_font())
		ThemeFactory.style_hud_pill_tab(db_isl, dk_isl == _active_district_preset)
		db_isl.pressed.connect(func() -> void: _on_map_district_clicked(dk_isl))
		dhb_isl.add_child(db_isl)
		_map_district_btns[dk_isl] = db_isl

	# 4c. 右上角地图直达「公司广告投放」浮钮 + 实时 3D 联动投放浮卡（点选即在地图上立刻点亮广告牌/巨幕/金拱/飞艇）
	_map_ad_btn_wrap = PanelContainer.new()
	_map_ad_btn_wrap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_map_ad_btn_wrap.anchor_left = 1.0
	_map_ad_btn_wrap.anchor_right = 1.0
	_map_ad_btn_wrap.anchor_top = 0.0
	_map_ad_btn_wrap.anchor_bottom = 0.0
	var ad_top_init: int = 308 if SHOW_ERA_CARD else 140
	_map_ad_btn_wrap.offset_left = -216
	_map_ad_btn_wrap.offset_right = -14
	_map_ad_btn_wrap.offset_top = ad_top_init
	_map_ad_btn_wrap.offset_bottom = ad_top_init + 32
	_map_ad_btn_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(true, 9, 4, 3, 10))
	_game_layer.add_child(_map_ad_btn_wrap)
	_map_ad_btn = Button.new()
	_map_ad_btn.text = "公司广告投放"
	_map_ad_btn.tooltip_text = "在中关村 3D 地图上直接投放公司级全城品牌广告（灯箱 / 电子城巨幕 / 广告飞艇）"
	_map_ad_btn.custom_minimum_size = Vector2(0, 26)
	_map_ad_btn.add_theme_font_size_override("font_size", 12)
	_map_ad_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	ThemeFactory.style_hud_pill_tab(_map_ad_btn, false)
	_map_ad_btn.add_theme_color_override("font_color", ThemeFactory.COL_HUD_TEXT)
	_map_ad_btn.pressed.connect(func() -> void: _toggle_map_ad_popover())
	_map_ad_btn_wrap.add_child(_map_ad_btn)

	# 对照设计图 #31 右侧浮卡：深墨松顶帽 + 古铜包角暖麻卡片底面（紧凑 256px 常驻可收起）
	_map_ad_popover = UiWidgets.BrassModalShell.new(ThemeFactory.COL_SURFACE, 8, 8)
	_map_ad_popover.visible = false
	_map_ad_popover.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_map_ad_popover.anchor_left = 1.0
	_map_ad_popover.anchor_right = 1.0
	_map_ad_popover.anchor_top = 0.0
	_map_ad_popover.anchor_bottom = 0.0
	_map_ad_popover.offset_left = -270
	_map_ad_popover.offset_right = -14
	_map_ad_popover.offset_top = ad_top_init
	_map_ad_popover.offset_bottom = ad_top_init + 258
	_game_layer.add_child(_map_ad_popover)
	var ad_root := VBoxContainer.new()
	_map_ad_popover.add_child(ad_root)
	var mad_hdr_bar: PanelContainer = UiWidgets.make_dark_pine_header_bar("全城品牌广宣投放", "promo")
	ad_root.add_child(mad_hdr_bar)
	var mad_v := _add_popover_body(ad_root, 5)
	# 广告标语置于触控面板上半部，键盘出现后仍能编辑。
	_map_ad_tools_toggle = Button.new()
	_map_ad_tools_toggle.text = "标语与定位 ▾"
	_map_ad_tools_toggle.custom_minimum_size = Vector2(0, 24)
	_map_ad_tools_toggle.add_theme_font_size_override("font_size", 11)
	UiWidgets.style_console_key(_map_ad_tools_toggle, false, ThemeFactory.COL_GOLD, true)
	_map_ad_tools_toggle.pressed.connect(func() -> void: _set_ad_tools_open(not _map_ad_tools_box.visible))
	mad_v.add_child(_map_ad_tools_toggle)
	var mad_hdr_hb: HBoxContainer = mad_hdr_bar.get_child(0) as HBoxContainer
	var mad_close: Button = Button.new()
	mad_close.text = "收起"
	mad_close.tooltip_text = "收起广宣浮卡（可随时点击按钮重新展开）"
	mad_close.custom_minimum_size = Vector2(40, 22)
	mad_close.add_theme_font_size_override("font_size", 11)
	ThemeFactory.style_hud_button(mad_close, ThemeFactory.COL_GOLD, 5, 5, 2)
	mad_close.pressed.connect(func() -> void: _toggle_map_ad_popover(false))
	mad_hdr_hb.add_child(mad_close)

	_map_ad_tier_btns.clear()
	for ti_co in range(4):
		var tb_co: Button = Button.new()
		tb_co.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb_co.custom_minimum_size = Vector2(0, 34)
		tb_co.clip_text = true
		tb_co.add_theme_font_size_override("font_size", 11)
		var tier_cap: int = ti_co
		tb_co.pressed.connect(func() -> void: _on_pick_company_ad_tier(tier_cap))
		mad_v.add_child(tb_co)
		_map_ad_tier_btns.append(tb_co)

	_map_ad_cap_badge = PanelContainer.new()
	_map_ad_cap_badge.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, 10, 1, 8, 3))
	mad_v.add_child(_map_ad_cap_badge)
	_map_ad_cap_lbl = UiWidgets.make_label("门店吞吐充足 · 无溢出", 11, Color.WHITE, true)
	_map_ad_cap_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_ad_cap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_ad_cap_badge.add_child(_map_ad_cap_lbl)

	_map_ad_tools_box = VBoxContainer.new()
	_map_ad_tools_box.visible = false
	_map_ad_tools_box.add_theme_constant_override("separation", 5)
	mad_v.add_child(_map_ad_tools_box)
	mad_v.move_child(_map_ad_tools_box, 1)

	_map_ad_status_lbl = UiWidgets.make_label("", 11, ThemeFactory.COL_TEXT_SUB)
	_map_ad_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_ad_tools_box.add_child(_map_ad_status_lbl)

	var sl_row: HBoxContainer = HBoxContainer.new()
	sl_row.add_theme_constant_override("separation", 5)
	_map_ad_tools_box.add_child(sl_row)
	_map_ad_slogan_edit = LineEdit.new()
	_map_ad_slogan_edit.placeholder_text = "自定义标语（留空用公司名）"
	_map_ad_slogan_edit.max_length = 16
	_map_ad_slogan_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_ad_slogan_edit.custom_minimum_size = Vector2(0, 26)
	_map_ad_slogan_edit.add_theme_font_size_override("font_size", 11)
	_map_ad_slogan_edit.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	_map_ad_slogan_edit.add_theme_color_override("font_placeholder_color", ThemeFactory.COL_MUTED)
	_map_ad_slogan_edit.add_theme_color_override("caret_color", ThemeFactory.COL_PRIMARY)
	_map_ad_slogan_edit.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER, 6, 1, 6, 3))
	_map_ad_slogan_edit.add_theme_stylebox_override("focus", ThemeFactory.make_box(Color.WHITE, ThemeFactory.COL_GOLD, 6, 1, 6, 3))
	_map_ad_slogan_edit.text_submitted.connect(func(_t: String) -> void: _on_apply_company_ad_slogan())
	sl_row.add_child(_map_ad_slogan_edit)
	_map_ad_tools_box.move_child(sl_row, 0)
	var sl_btn: Button = Button.new()
	sl_btn.text = "设标语"
	sl_btn.custom_minimum_size = Vector2(54, 26)
	UiWidgets.style_console_key(sl_btn, false, ThemeFactory.COL_GOLD, true)
	sl_btn.pressed.connect(_on_apply_company_ad_slogan)
	sl_row.add_child(sl_btn)

	var mad_ft: HBoxContainer = HBoxContainer.new()
	mad_ft.add_theme_constant_override("separation", 5)
	_map_ad_tools_box.add_child(mad_ft)
	var b_focus_ad: Button = Button.new()
	b_focus_ad.text = "定位广告区"
	b_focus_ad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_focus_ad.custom_minimum_size = Vector2(0, 26)
	b_focus_ad.add_theme_font_size_override("font_size", 11)
	ThemeFactory.style_role_button(b_focus_ad, "gold", 6)
	b_focus_ad.pressed.connect(_focus_map_ad)
	mad_ft.add_child(b_focus_ad)
	var b_go_mkt: Button = Button.new()
	b_go_mkt.text = "单品广宣"
	b_go_mkt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_go_mkt.custom_minimum_size = Vector2(0, 26)
	b_go_mkt.add_theme_font_size_override("font_size", 11)
	ThemeFactory.style_role_button(b_go_mkt, "positive", 6)
	b_go_mkt.pressed.connect(func() -> void:
		_open_ui_panel("market")
	)
	mad_ft.add_child(b_go_mkt)

	# 4d. v3.0 L1 非模态「运营自动驾驶 & 本月真决策待办」浮卡（不遮挡、不锁 3D 镜头）
	_autopilot_popover = UiWidgets.BrassModalShell.new(ThemeFactory.COL_SURFACE, 10, 10)
	_autopilot_popover.visible = false
	_autopilot_popover.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_autopilot_popover.anchor_left = 1.0
	_autopilot_popover.anchor_right = 1.0
	_autopilot_popover.anchor_top = 0.0
	_autopilot_popover.anchor_bottom = 0.0
	_autopilot_popover.offset_left = -382
	_autopilot_popover.offset_right = -14
	_autopilot_popover.offset_top = 60
	_autopilot_popover.offset_bottom = 478
	_game_layer.add_child(_autopilot_popover)
	var ap_root: VBoxContainer = VBoxContainer.new()
	ap_root.add_theme_constant_override("separation", 7)
	_autopilot_popover.add_child(ap_root)
	var ap_hdr_bar: PanelContainer = UiWidgets.make_dark_pine_header_bar("运营自动驾驶 · 本月真决策", "settings")
	ap_root.add_child(ap_hdr_bar)
	var ap_hdr_hb: HBoxContainer = ap_hdr_bar.get_child(0) as HBoxContainer
	var ap_close: Button = Button.new()
	ap_close.text = "收起"
	ap_close.custom_minimum_size = Vector2(40, 22)
	ap_close.add_theme_font_size_override("font_size", 11)
	ThemeFactory.style_hud_button(ap_close, ThemeFactory.COL_GOLD, 5, 5, 2)
	ap_close.pressed.connect(func() -> void: _toggle_autopilot_popover(false))
	ap_hdr_hb.add_child(ap_close)
	_autopilot_body = _add_popover_body(ap_root, 6)

	_build_era_quest_card()
	_city_view.set_hud_occluder_controls([_guide_card, _short_war_strip, _cmd_strip, _zoom_pod, _city_pulse_pill, _twin_city_capsule, _map_filter_bar, _map_filter_popup, _map_district_bar, _map_ad_btn_wrap, _map_ad_popover, _autopilot_popover, _era_card])


func _build_era_quest_card() -> void:
	# 对照设计图 #31 右侧「90s 主线」进度卡：深松墨绿顶帽 + 暖麻底面 + 双路径达成进度 + 全村名次
	# 全部数据取自真实字段：QuestSim.active_era_def / evaluate_era_status 与 RivalAiSim.company_rankings
	_era_card = UiWidgets.BrassModalShell.new(ThemeFactory.COL_SURFACE, 10, 10)
	_era_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_era_card.anchor_left = 1.0
	_era_card.anchor_right = 1.0
	_era_card.anchor_top = 0.0
	_era_card.anchor_bottom = 0.0
	_era_card.offset_left = -380.0
	_era_card.offset_right = -14.0
	_era_card.offset_top = 140.0
	_era_card.offset_bottom = 300.0
	_era_card.visible = false
	_game_layer.add_child(_era_card)

	var ev: VBoxContainer = VBoxContainer.new()
	ev.add_theme_constant_override("separation", 5)
	_era_card.add_child(ev)

	var era_hdr: PanelContainer = UiWidgets.make_dark_pine_header_bar("时代主线", "trophy")
	ev.add_child(era_hdr)
	var era_hdr_hb: HBoxContainer = era_hdr.get_child(0) as HBoxContainer
	if era_hdr_hb != null and era_hdr_hb.get_child_count() >= 2:
		_era_card_hdr_title = era_hdr_hb.get_child(1) as Label
	_era_card_rank = UiWidgets.make_label("— 名", 12, ThemeFactory.COL_GOLD_DARK, true)
	era_hdr_hb.add_child(_era_card_rank)

	_era_card_title = UiWidgets.make_label("", 13, ThemeFactory.COL_BRAND_NAVY, true)
	_era_card_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_era_card_title.custom_minimum_size = Vector2(0, 20)
	ev.add_child(_era_card_title)

	_era_card_paths = VBoxContainer.new()
	_era_card_paths.add_theme_constant_override("separation", 3)
	ev.add_child(_era_card_paths)

	_era_card_bar = ProgressBar.new()
	_era_card_bar.max_value = 1.0
	_era_card_bar.value = 0.0
	_era_card_bar.show_percentage = false
	_era_card_bar.custom_minimum_size = Vector2(0, 6)
	_era_card_bar.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 3, 1, 0, 0))
	_era_card_bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 3, 0, 0, 0))
	ev.add_child(_era_card_bar)

	_era_card_foot = UiWidgets.make_label("", 12, ThemeFactory.COL_TEXT_SUB, true)
	ev.add_child(_era_card_foot)


func _refresh_era_quest_card() -> void:
	if _era_card == null or not SHOW_ERA_CARD:
		return
	if state == null or data == null:
		_era_card.visible = false
		return
	var era_def: Dictionary = QuestSim.active_era_def(state, data)
	if era_def.is_empty():
		_era_card.visible = false
		return
	_era_card.visible = true
	var st_q: Dictionary = QuestSim.evaluate_era_status(state, data, era_def)
	var era_label: String = String(era_def.get("era_label", ""))
	if _era_card_hdr_title != null:
		_era_card_hdr_title.text = "%s主线" % era_label
	if _era_card_title != null:
		_era_card_title.text = String(st_q.get("title", era_def.get("title", "")))

	var rank_info: Dictionary = RivalAiSim.company_rankings(state, data)
	var p_rank: int = int(rank_info.get("player_rank", 0))
	var r_total: int = int(rank_info.get("total", 0))
	if _era_card_rank != null:
		_era_card_rank.text = ("估值第 %d 名" % p_rank) if p_rank > 0 else "— 名"

	if _era_card_paths != null:
		for ch in _era_card_paths.get_children():
			_era_card_paths.remove_child(ch)
			ch.queue_free()
		for raw_p in st_q.get("paths", []):
			var pd: Dictionary = raw_p as Dictionary
			var done_p: bool = bool(pd.get("done", false))
			var full_label: String = String(pd.get("label", ""))
			var short_label: String = full_label
			var cut_pos: int = full_label.find("：")
			if cut_pos > 0:
				short_label = full_label.substr(0, cut_pos)
			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			var mark: Label = UiWidgets.make_label("✓" if done_p else "○", 12, ThemeFactory.COL_PRIMARY if done_p else ThemeFactory.COL_MUTED, true)
			row.add_child(mark)
			var nm: Label = UiWidgets.make_label(short_label, 12, ThemeFactory.COL_TEXT, true)
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			row.add_child(nm)
			var pt: Label = UiWidgets.make_label(String(pd.get("progress_text", "")), 12, ThemeFactory.COL_TEXT_SUB)
			pt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			pt.custom_minimum_size = Vector2(84, 0)
			pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(pt)
			_era_card_paths.add_child(row)

	var best_ratio: float = clampf(float(st_q.get("best_ratio", 0.0)), 0.0, 1.0)
	if _era_card_bar != null:
		_era_card_bar.value = best_ratio
	if _era_card_foot != null:
		_era_card_foot.text = "当前声望 %s · 主线进度 %d%% · 全村 %d 家" % [
			state.fmt_rep(), int(round(best_ratio * 100.0)), r_total,
		]
	_sync_era_card_visibility()


func _sync_era_card_visibility() -> void:
	if _era_card == null:
		return
	var any_panel: bool = _panels != null and _panels.visible
	_era_card.visible = SHOW_ERA_CARD and (active_view == "city") and (not any_panel) and (not _diorama_mode) and state != null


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
	if ThemeFactory.touch_mode_active:
		# 为触控按钮预留底栏高度。
		dock_center.offset_top = -64
	dock_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(dock_center)

	var dock: PanelContainer = PanelContainer.new()
	dock.size_flags_vertical = Control.SIZE_SHRINK_END
	dock.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(false, 11, 10, 5, 16))
	UiWidgets.attach_brass_hud_rivets(dock)
	dock_center.add_child(dock)

	var dhb: HBoxContainer = HBoxContainer.new()
	dhb.add_theme_constant_override("separation", 5)
	dock.add_child(dhb)

	# v3.0 精简底部核心中枢指挥坞（去除冗余的广宣/地产入口——广宣点空中飞艇、地产点 3D 大楼直达；支持 L2 面板开启时一键直切）
	_btn_market = UiWidgets.make_icon_button("卖场管理", "market", 86)
	_btn_market.add_theme_font_size_override("font_size", 12)
	_btn_market.tooltip_text = "中关村卖场与代理签约大厅：签约时代代理产品、在售货架、广宣与招标大单 (快捷键 3)"
	ThemeFactory.style_hud_button(_btn_market, ThemeFactory.COL_PRIMARY, 9, 10, 5)
	_dot_market = UiWidgets.attach_hud_badge_dot(_btn_market, ThemeFactory.COL_RED)
	_btn_market.pressed.connect(func() -> void: _open_ui_panel("market"))
	dhb.add_child(_btn_market)

	_btn_factory = UiWidgets.make_icon_button("生产工厂", "factory", 82)
	_btn_factory.add_theme_font_size_override("font_size", 12)
	_btn_factory.tooltip_text = "生产工厂：自有硬件低成本量产与承接中关村 OEM 硬件代工赚钱 (快捷键 5)"
	ThemeFactory.style_hud_button(_btn_factory, ThemeFactory.COL_PRIMARY, 9, 10, 5)
	_btn_factory.pressed.connect(func() -> void: _open_ui_panel("factory"))
	dhb.add_child(_btn_factory)

	_btn_research = UiWidgets.make_icon_button("研发中心", "research", 86)
	_btn_research.add_theme_font_size_override("font_size", 12)
	_btn_research.tooltip_text = "自研产品研发中心：全息三维立项台、在研项目与专利平台 (快捷键 4)"
	ThemeFactory.style_hud_button(_btn_research, ThemeFactory.COL_PRIMARY, 9, 10, 5)
	_btn_research.pressed.connect(func() -> void: _open_ui_panel("research"))
	dhb.add_child(_btn_research)

	_btn_talent = UiWidgets.make_icon_button("人才招聘", "talent", 86)
	_btn_talent.add_theme_font_size_override("font_size", 12)
	_btn_talent.tooltip_text = "团队管理、海淀招聘会与传奇名将招募/互动 (快捷键 T)"
	ThemeFactory.style_hud_button(_btn_talent, ThemeFactory.COL_PRIMARY, 9, 10, 5)
	_dot_talent = UiWidgets.attach_hud_badge_dot(_btn_talent, ThemeFactory.COL_AMBER)
	_btn_talent.pressed.connect(func() -> void: _open_ui_panel("talent"))
	dhb.add_child(_btn_talent)

	var d_sep1: ColorRect = ColorRect.new()
	d_sep1.color = ThemeFactory.COL_HUD_BORDER
	d_sep1.custom_minimum_size = Vector2(1, 20)
	d_sep1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dhb.add_child(d_sep1)

	_btn_stocks = UiWidgets.make_icon_button("银行信贷", "finance", 86)
	_btn_stocks.add_theme_font_size_override("font_size", 12)
	_btn_stocks.tooltip_text = "科技股交易、银行信贷与敲钟 IPO (快捷键 B)"
	ThemeFactory.style_hud_button(_btn_stocks, ThemeFactory.COL_PRIMARY, 9, 10, 5)
	_btn_stocks.pressed.connect(func() -> void: _open_ui_panel("stocks"))
	dhb.add_child(_btn_stocks)

	_btn_report = UiWidgets.make_icon_button("总裁看板", "report", 86)
	_btn_report.add_theme_font_size_override("font_size", 12)
	_btn_report.tooltip_text = "现金流趋势图、企业估值与财富榜、公司编年史与成就 (快捷键 R)"
	ThemeFactory.style_hud_button(_btn_report, ThemeFactory.COL_PRIMARY, 9, 10, 5)
	_btn_report.pressed.connect(func() -> void:
		_open_ui_panel("report", 4 if state != null and not TradeContracts.active(state).is_empty() else 0)
	)
	dhb.add_child(_btn_report)

	_btn_commercial = UiWidgets.make_icon_button("商业现场", "advance", 86)
	_btn_commercial.add_theme_font_size_override("font_size", 12)
	_btn_commercial.tooltip_text = "每月经营决策、成本与结果复盘，以及限定时代挑战 (快捷键 C)"
	ThemeFactory.style_hud_button(_btn_commercial, ThemeFactory.COL_GOLD, 9, 10, 5)
	_btn_commercial.pressed.connect(func() -> void: _open_ui_panel("commercial"))
	dhb.add_child(_btn_commercial)

	var d_sep2: ColorRect = ColorRect.new()
	d_sep2.color = ThemeFactory.COL_HUD_BORDER
	d_sep2.custom_minimum_size = Vector2(1, 20)
	d_sep2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dhb.add_child(d_sep2)

	_btn_rivalry = UiWidgets.make_icon_button("商战外交", "projects", 86)
	_btn_rivalry.add_theme_font_size_override("font_size", 12)
	_btn_rivalry.tooltip_text = "商业情报、海淀法院诉讼与友商掌门谈判 (快捷键 V)"
	ThemeFactory.style_hud_button(_btn_rivalry, ThemeFactory.COL_PRIMARY, 9, 10, 5)
	_dot_rivalry = UiWidgets.attach_hud_badge_dot(_btn_rivalry, ThemeFactory.COL_RED)
	_btn_rivalry.pressed.connect(func() -> void: _open_ui_panel("rivalry"))
	dhb.add_child(_btn_rivalry)

	_btn_global_trade = UiWidgets.make_icon_button("全球贸易", "projects", 82)
	_btn_global_trade.add_theme_font_size_override("font_size", 12)
	_btn_global_trade.tooltip_text = "6 节点全合法全球贸易调度台：反向淘货、海空保税与软件数字出海 (快捷键 G)"
	ThemeFactory.style_hud_button(_btn_global_trade, ThemeFactory.COL_AGENCY, 9, 10, 5)
	_dot_global_trade = UiWidgets.attach_hud_badge_dot(_btn_global_trade, ThemeFactory.COL_RED)
	_btn_global_trade.pressed.connect(func() -> void: _open_ui_panel("global_trade"))
	dhb.add_child(_btn_global_trade)

	_btn_newspaper = UiWidgets.make_icon_button("中关村商报", "news", 92)
	_btn_newspaper.add_theme_font_size_override("font_size", 12)
	_btn_newspaper.tooltip_text = "每月《中关村商报》头条、热销榜与股市龙虎榜 (快捷键 N)"
	ThemeFactory.style_hud_button(_btn_newspaper, ThemeFactory.COL_PRIMARY, 9, 10, 5)
	_dot_newspaper = UiWidgets.attach_hud_badge_dot(_btn_newspaper, ThemeFactory.COL_RED)
	_btn_newspaper.pressed.connect(func() -> void: _open_ui_panel("newspaper"))
	dhb.add_child(_btn_newspaper)

	# 6. 右下角锚定回合推进控制舱（策略模拟游戏黄金肌肉记忆位）
	var turn_pod: PanelContainer = PanelContainer.new()
	_turn_pod = turn_pod
	turn_pod.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	turn_pod.anchor_left = 1.0
	turn_pod.anchor_right = 1.0
	turn_pod.anchor_top = 1.0
	turn_pod.anchor_bottom = 1.0
	turn_pod.offset_left = (-228 if ThemeFactory.touch_mode_active else -204)
	turn_pod.offset_right = -14
	turn_pod.offset_top = -58
	turn_pod.offset_bottom = -10
	if ThemeFactory.touch_mode_active:
		# 回合按钮与触控底栏对齐。
		turn_pod.offset_top = -66
	turn_pod.add_theme_stylebox_override("panel", ThemeFactory.make_hud_island_box(true, 11, 8, 5, 16))
	UiWidgets.attach_brass_hud_rivets(turn_pod)
	_game_layer.add_child(turn_pod)

	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 5)
	turn_pod.add_child(thb)

	var b_adv: Button = UiWidgets.make_icon_button("推进1月", "advance", 94.0)
	_btn_advance_month = b_adv
	b_adv.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_adv.custom_minimum_size = Vector2(94, 34)
	b_adv.add_theme_font_size_override("font_size", 13)
	b_adv.add_theme_font_override("font", ThemeFactory.get_bold_font())
	b_adv.focus_mode = Control.FOCUS_NONE
	b_adv.tooltip_text = "推进 1 个经营月（快捷键 Space）"
	ThemeFactory.style_accent_button(b_adv, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_HOVER, Color.WHITE, 7)
	b_adv.pressed.connect(_on_advance_month)
	thb.add_child(b_adv)

	var b_qtr: Button = Button.new()
	_btn_advance_quarter = b_qtr
	b_qtr.text = "+3月"
	b_qtr.focus_mode = Control.FOCUS_NONE
	b_qtr.custom_minimum_size = Vector2(72, 34)
	b_qtr.add_theme_font_size_override("font_size", 12)
	b_qtr.add_theme_font_override("font", ThemeFactory.get_bold_font())
	b_qtr.tooltip_text = "智能连推 1 季度（遇时代抉择/NPC 汇报/新品上市自动暂停，Shift+Space）"
	ThemeFactory.style_role_button(b_qtr, "secondary", 7)
	b_qtr.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_DARK)
	b_qtr.add_theme_color_override("font_hover_color", ThemeFactory.COL_BRAND_NAVY)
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
	_build_routine_toast_stack()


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
			_apply_frame_limit()
			_on_vp_size_changed()
			_apply_touch_targets()
			if _office_view != null:
				_office_view.set_atmosphere_night(_city_view.get_night_intensity())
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
		_pending_era_transition.clear()
		_panels.close_panel(true)
		_show_start_screen()
	)
	_panels.map_landmark_requested.connect(func(lm_id: int, hint_msg: String) -> void:
		_switch_main_view("city")
		if lm_id >= 0:
			if data != null and state != null and data.landmarks_by_id.has(lm_id):
				var target_city: String = String((data.landmarks_by_id[lm_id] as Dictionary).get("city", "zgc"))
				if target_city != state.active_city:
					_on_switch_city(target_city)
			_city_view.set_selected_landmark(lm_id)
			_open_ui_panel("landmark", lm_id)
		else:
			_panels.close_panel()
		if not hint_msg.is_empty():
			_show_toast(hint_msg)
	)
	_panels.map_view_requested.connect(func(hint_msg: String) -> void:
		_suppress_notice_drain = true
		_panels.close_panel(true)
		_suppress_notice_drain = false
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
		# 首款自研与正常发布的 S 级产品播放全屏盛典。
		var score_pl: int = int(prod_dict.get("weighted_score", 70))
		var is_heavy_launch: bool = (not early_ship and score_pl >= OperationsSim.EXCEPTIONAL_SCORE) or (state != null and state.total_own_products_launched <= 1)
		if is_heavy_launch:
			_play_launch_gala_celebration(prod_dict)
		elif _audio != null:
			_audio.play_sfx("fanfare" if score_pl >= 72 else "coin")
		var pname_fx: String = String(prod_dict.get("name", "自研新品"))
		_trigger_active_floating_gain("★ 新品首发 · %s" % pname_fx, ThemeFactory.COL_GOLD_LIGHT, "lab")
		if is_heavy_launch:
			_trigger_office_celebration("★ 新品首发 · %s ★" % pname_fx)
	)
	_panels.ipo_completed_in_ui.connect(func(raised_cash: int, venue: String) -> void:
		_seen_ipo_celebration = true
		var cname_ipo: String = state.company_name if state != null else "本公司"
		var v_title: String = "恭喜！%s 成功登陆科创板 IPO" % cname_ipo
		var v_text: String = "股票代码 ZGC8888 正式挂牌交易，募集发展资金 %s，公司声望 +15，迈入资本领航时代！" % ThemeFactory.fmt_money(raised_cash)
		var v_btn: String = "查看科创股市 →"
		var v_panel: String = "stocks"
		var v_arg: int = -1
		if venue == "na":
			v_title = "%s 登陆北美科技板 IPO" % cname_ipo
			v_text = "太平洋交易所代码 NA8888 挂牌交易，实收募资 %s，公司声望 +12，机构信任起点 60。" % ThemeFactory.fmt_money(raised_cash)
			v_btn = "查看国际资本 →"
			v_panel = "global_trade"
			v_arg = 3
		elif venue == "hk":
			v_title = "%s 完成香港主板二次上市" % cname_ipo
			v_text = "双地挂牌落地，二次发行募资 %s，公司声望 +6，估值上限拓宽 25%%。" % ThemeFactory.fmt_money(raised_cash)
			v_btn = "查看国际资本 →"
			v_panel = "global_trade"
			v_arg = 3
		var ipo_payload: Dictionary = {
			"date": state.date_string() if state != null else "",
			"items": [{
				"type": "ipo_completed",
				"severity": "gold",
				"category_tag": "敲钟上市",
				"title": v_title,
				"text": v_text,
				"action_label": v_btn,
				"action_panel": v_panel,
				"action_arg": v_arg,
			}],
		}
		_panels.open_notice_panel("important_notice", ipo_payload, _notice_queue.size())
		_play_ipo_celebration(raised_cash)
		_trigger_active_floating_gain("★ 敲钟上市 +%s" % ThemeFactory.fmt_compact_money(raised_cash), ThemeFactory.COL_GOLD_LIGHT, "boss")
		_trigger_office_celebration("★ 敲钟上市 · %s ★" % cname_ipo)
	)
	_panels.office_view_requested.connect(func() -> void:
		_panels.close_panel()
		_switch_main_view("office")
	)
	_panels.panel_closed.connect(func() -> void:
		if _celebration != null and _celebration.is_playing():
			_celebration.stop()
		if state == null:
			if _city_view != null:
				_city_view.set_selected_landmark(selected_starter_landmark if (_start_wizard_step == 1 or _start_wizard_step == 2) else -1)
			_reposition_toast()
			return
		_city_view.set_selected_landmark(-1)
		_reposition_toast()
		_sync_panel_overlay_state()
		_sync_inbox_badge()
		_refresh_hub_pills()
		_refresh_guide_card()
		if _city_3d_sync_dirty and active_view == "city":
			_city_3d_sync_dirty = false
			_city_view.refresh_3d_buildings()
			_city_view.queue_redraw()
		if not _suppress_notice_drain:
			_drain_notice_queue()
		if (_panels == null or not _panels.visible) and not _pending_era_transition.is_empty():
			var era_tr: Dictionary = _pending_era_transition.duplicate(true)
			_pending_era_transition.clear()
			_play_era_transition_payload(era_tr)
		elif (_panels == null or not _panels.visible) and not _pending_grade_banner.is_empty():
			var gp_b: Dictionary = _pending_grade_banner.duplicate(true)
			_pending_grade_banner.clear()
			_show_milestone_banner(String(gp_b.get("title", "企业评级晋升")), String(gp_b.get("text", "")))
			if _audio != null:
				_audio.play_sfx("fanfare")
	)
	modal_layer.add_child(_panels)
	_panels.panel_opened.connect(func(opened_pid: String) -> void:
		if _celebration != null and _celebration.is_playing():
			_celebration.stop()
		_sync_panel_overlay_state()
		_sync_inbox_badge()
		_refresh_hub_pills()
		if opened_pid == "ending":
			_record_hof_if_eligible()
			_play_ending_celebration()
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
		"top":
			_city_view.set_camera_preset("top", true)
		"hq":
			_city_view.focus_story_lens("hq", true)
		_:
			_active_district_preset = "overview"
			_refresh_map_district_bar()
			_city_view.reset_north_3d()


func _on_map_district_clicked(preset_key: String) -> void:
	if _city_view == null:
		return
	_audio.play_sfx("click")
	_active_district_preset = preset_key
	_city_view.set_camera_preset(preset_key, true)
	_refresh_map_district_bar()


func _refresh_map_district_bar() -> void:
	var is_sv_bar: bool = state != null and state.sv_opened and state.active_city == "sv"
	if is_sv_bar:
		var sv_lbls: Dictionary = {
			"core": ["帕洛阿托", "镜头飞向【帕洛阿托学术走廊】"],
			"overview": ["湾区全景", "俯瞰硅谷五大核心片区全景"],
			"mountain_view": ["山景城", "镜头飞向【山景城花园园区】"],
			"wudaokou": ["砂丘大道", "镜头飞向东侧【砂丘资本大道】"],
			"shangdi": ["湾港金融", "镜头飞向【旧金山湾港与太平洋交易所】"],
			"yongfeng": ["圣何塞", "镜头飞向西侧【圣何塞精密制造谷】"],
		}
		for dk_sv in _map_district_btns.keys():
			var db_sv: Button = _map_district_btns[dk_sv] as Button
			if db_sv == null:
				continue
			db_sv.visible = true
			var dks_sv: String = String(dk_sv)
			var pair_sv: Array = sv_lbls.get(dks_sv, [dks_sv, ""]) as Array
			db_sv.text = String(pair_sv[0])
			db_sv.tooltip_text = String(pair_sv[1])
			var is_act_sv: bool = (dks_sv == _active_district_preset) or (String(MaquetteSvParams.SV_HUD_PRESET_MAP.get(dks_sv, "")) == _active_district_preset)
			ThemeFactory.style_hud_pill_tab(db_sv, is_act_sv)
			if not is_act_sv:
				db_sv.add_theme_color_override("font_color", ThemeFactory.COL_HUD_TEXT)
		return
	if _map_district_btns.has("mountain_view"):
		var mv_b: Button = _map_district_btns["mountain_view"] as Button
		if mv_b != null:
			mv_b.visible = false
	var yr_d: int = state.year if state != null else 1984
	var isl_open_years: Dictionary = {"wudaokou": 1992, "shangdi": 2000, "yongfeng": 2010}
	var isl_names: Dictionary = {"wudaokou": "五道口", "shangdi": "上地", "yongfeng": "永丰"}
	var zgc_base_lbls: Dictionary = {
		"core": ["主岛", "镜头回到中关村核心主岛（24 街区）"],
		"overview": ["群岛", "拉远俯瞰中关村主岛 + 三大跨云桥副岛（48 街区全景）"],
	}
	var isl_vac: Dictionary = {"wudaokou": 0, "shangdi": 0, "yongfeng": 0}
	if data != null and state != null:
		for lm_d in data.landmarks:
			var ik_d: String = String(lm_d.get("expansion_island", ""))
			if isl_vac.has(ik_d) and EstateSim.is_vacant_plot(lm_d) and EstateSim.is_landmark_open(lm_d, yr_d) and EstateSim.get_site_by_landmark(state, int(lm_d["id"])).is_empty():
				isl_vac[ik_d] = int(isl_vac[ik_d]) + 1
	for dk in _map_district_btns.keys():
		var db: Button = _map_district_btns[dk] as Button
		if db == null:
			continue
		var dks: String = String(dk)
		var is_act_d: bool = (dks == _active_district_preset)
		if zgc_base_lbls.has(dks):
			var zb: Array = zgc_base_lbls[dks] as Array
			db.text = String(zb[0])
			db.tooltip_text = String(zb[1])
		if isl_open_years.has(dks):
			var oy_d: int = int(isl_open_years[dks])
			var nm_d: String = String(isl_names[dks])
			var vn_d: int = int(isl_vac.get(dks, 0))
			if yr_d < oy_d:
				db.text = "%s'%02d" % [nm_d, oy_d % 100]
				db.tooltip_text = "【%s副岛】预计 %d 年跨桥开放（当前储备规划中，点击可提前预览）" % [nm_d, oy_d]
				ThemeFactory.style_hud_pill_tab(db, is_act_d)
				if not is_act_d:
					db.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_SUB)
			else:
				db.text = ("%s·%d" % [nm_d, vn_d]) if vn_d > 0 else nm_d
				db.tooltip_text = "【%s副岛】已开放 · %s" % [nm_d, ("当前 %d 块储备空地可拍" % vn_d) if vn_d > 0 else "点击飞跃巡览"]
				ThemeFactory.style_hud_pill_tab(db, is_act_d)
				if not is_act_d:
					db.add_theme_color_override("font_color", ThemeFactory.COL_HUD_TEXT)
		else:
			ThemeFactory.style_hud_pill_tab(db, is_act_d)
			if not is_act_d:
				db.add_theme_color_override("font_color", ThemeFactory.COL_HUD_TEXT)


func _refresh_camera_level_ui() -> void:
	# P0-2：把镜头层级与当前预设同步到 HUD（玩家手动移动镜头后层级变「自由」，分区条不再高亮）
	if _city_view == null or _map_lens_label == null:
		return
	var lv: String = _city_view.get_camera_level()
	var lbl: String = _city_view.get_camera_level_label()
	if _map_lens_label.text != lbl:
		_map_lens_label.text = lbl
	var key: String = _city_view.get_camera_preset_key()
	var active: String = key if (lv != "free" and lv != "focus") else ""
	if active != _active_district_preset:
		_active_district_preset = active
		_refresh_map_district_bar()


func _on_map_filter_clicked(fkey: String) -> void:
	if _city_view == null:
		return
	_audio.play_sfx("click")
	_city_view.set_map_filter(fkey)
	_refresh_map_filter_bar()
	_toggle_map_filter_popup(false)


func _toggle_map_filter_popup(force_state: Variant = null) -> void:
	if _map_filter_popup == null:
		return
	var next_vis: bool = (not _map_filter_popup.visible) if force_state == null else bool(force_state)
	_map_filter_popup.visible = next_vis
	if next_vis:
		if _autopilot_popover.visible:
			_toggle_autopilot_popover(false)
		if _map_ad_popover.visible:
			_toggle_map_ad_popover(false)
		_map_filter_popup.move_to_front()
	if _audio != null and next_vis:
		_audio.play_sfx("click")


func _refresh_map_filter_bar() -> void:
	if _map_filter_btns.is_empty():
		return
	var vac_cnt: int = 0
	var role_cnt: Dictionary = {"store": 0, "lab": 0, "factory": 0}
	if data != null and state != null:
		for lm in data.landmarks_for_city(state.active_city):
			var lid_f: int = int(lm["id"])
			if EstateSim.is_vacant_plot(lm) and EstateSim.is_landmark_open(lm, state.year) and EstateSim.get_site_by_landmark(state, lid_f).is_empty():
				vac_cnt += 1
			if EstateSim.is_landmark_open(lm, state.year):
				var roles_f: Array = EstateSim.allowed_roles_for_landmark(lm)
				for rk in role_cnt.keys():
					if roles_f.has(rk):
						role_cnt[rk] = int(role_cnt[rk]) + 1
	var cur_f: String = _city_view.active_filter if _city_view != null else "all"
	for fk in _map_filter_btns.keys():
		var fb: Button = _map_filter_btns[fk] as Button
		if fb == null:
			continue
		var key_s: String = String(fk)
		var base_t: String = "全部街区"
		if key_s == "vacant":
			base_t = ("待拍空地(%d)" % vac_cnt) if vac_cnt > 0 else "待拍空地"
		elif key_s == "own":
			base_t = "我方据点"
		elif key_s == "rival":
			base_t = "友商版图"
		elif role_cnt.has(key_s):
			var rc: int = int(role_cnt[key_s])
			var is_early_f: bool = state != null and state.year < 1995
			var nm: String = "专卖卖场" if key_s == "store" else (("科研院所" if is_early_f else "科研大厦") if key_s == "lab" else ("生产工厂" if is_early_f else "智造工厂"))
			base_t = ("%s(%d)" % [nm, rc]) if rc > 0 else nm
		fb.text = ("✓ " + base_t) if key_s == cur_f else base_t
		ThemeFactory.style_hud_pill_tab(fb, key_s == cur_f)
	# 下拉胶囊显示当前筛选项（含计数），地图上只占一个入口
	if _map_filter_capsule_btn != null:
		var cur_lbl: String = "全部街区"
		if _map_filter_btns.has(cur_f):
			var cur_b: Button = _map_filter_btns[cur_f] as Button
			if cur_b != null:
				cur_lbl = cur_b.text.trim_prefix("✓ ")
		_map_filter_capsule_btn.text = "筛选：%s ▾" % cur_lbl
	if _map_quick_vacant_btn != null:
		_map_quick_vacant_btn.text = ("空地(%d)" % vac_cnt) if vac_cnt > 0 else "空地"
		ThemeFactory.style_hud_pill_tab(_map_quick_vacant_btn, cur_f == "vacant")
	if _map_quick_own_btn != null:
		var own_n: int = state.owned_sites.size() if state != null else 0
		_map_quick_own_btn.text = ("我方(%d)" % own_n) if own_n > 0 else "我方"
		ThemeFactory.style_hud_pill_tab(_map_quick_own_btn, cur_f == "own")
	_refresh_map_district_bar()


var _popover_bottom := 742.0


# 固定标题和收起按钮，让短屏也能滚动到最后一项。
func _add_popover_body(parent: VBoxContainer, spacing: int) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiWidgets.configure_scroll(scroll)
	parent.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", spacing)
	scroll.add_child(body)
	return body


func _set_ad_tools_open(open: bool) -> void:
	if not open:
		_map_ad_slogan_edit.release_focus()
	_map_ad_tools_box.visible = open
	_map_ad_tools_toggle.text = "收起标语与定位 ▴" if open else "标语与定位 ▾"
	var scroll := _map_ad_tools_box.get_parent().get_parent() as ScrollContainer
	scroll.scroll_vertical = 0
	_sync_map_ad_popover_height()


func _sync_map_ad_popover_height() -> void:
	if _map_ad_popover == null:
		return
	var tools_open: bool = _map_ad_tools_box != null and _map_ad_tools_box.visible
	var base_top: float = _map_ad_popover.offset_top
	var height := (358.0 if tools_open else 258.0)
	if ThemeFactory.touch_mode_active:
		height = 500.0 if tools_open else 356.0
	_map_ad_popover.offset_bottom = minf(_popover_bottom, base_top + height)


func _should_show_map_ad_card(vp_sz: Vector2) -> bool:
	if _hud_flow == null:
		return (not ThemeFactory.touch_mode_active) and vp_sz.x >= 1120.0 and vp_sz.y >= 740.0
	return _hud_flow.should_show_map_ad_card(vp_sz, ThemeFactory.touch_mode_active)


func _sync_map_overlay_visibility() -> void:
	var is_lm_drawer: bool = _panels != null and _panels.is_drawer_open()
	var any_panel: bool = _panels != null and _panels.visible
	var show_map_tools: bool = (active_view == "city") and (not _diorama_mode) and (not is_lm_drawer)
	var vp_sz_now: Vector2 = get_viewport_rect().size if is_inside_tree() else Vector2(1366.0, 820.0)
	if vp_sz_now.x <= 10.0 or vp_sz_now.y <= 10.0:
		vp_sz_now = Vector2(1366.0, 820.0)
	if _btn_hide_ui != null:
		_btn_hide_ui.visible = (active_view == "city") and not _top_hud_ultra
	var fold_tools := ThemeFactory.touch_mode_active
	var expanded := not fold_tools or _map_tools_open
	if _map_tools_button != null:
		_map_tools_button.visible = fold_tools
		_map_tools_button.text = "收起工具 ▴" if expanded else "地图工具 ▾"
		ThemeFactory.style_hud_pill_tab(_map_tools_button, expanded)
		_map_quick_vacant_btn.visible = not fold_tools
		_map_quick_own_btn.visible = not fold_tools
	if _zoom_pod != null:
		_zoom_pod.visible = expanded and show_map_tools and not (_map_ad_manual_open or _autopilot_popover.visible)
	if _city_pulse_pill != null:
		var late_wide: bool = (_btn_rivalry != null and _btn_rivalry.visible)
		_city_pulse_pill.visible = SHOW_CITY_PULSE and show_map_tools and (not ThemeFactory.touch_mode_active) and vp_sz_now.x >= (1240.0 if not late_wide else 1340.0)
	if _twin_city_capsule != null:
		if show_map_tools and state != null:
			_twin_city_capsule.refresh(state, vp_sz_now.x)
		else:
			_twin_city_capsule.visible = false
	if _map_filter_bar != null:
		_map_filter_bar.visible = show_map_tools or (active_view == "city" and not _diorama_mode and is_lm_drawer and vp_sz_now.x >= 1200.0)
	if _map_filter_popup != null and ((not show_map_tools) or any_panel):
		_map_filter_popup.visible = false
	if _map_district_bar != null:
		var keep_dist_with_drawer: bool = (active_view == "city") and (not _diorama_mode) and is_lm_drawer and (not ThemeFactory.touch_mode_active) and vp_sz_now.x >= 1220.0
		_map_district_bar.visible = (expanded and show_map_tools and not (fold_tools and _map_ad_manual_open)) or keep_dist_with_drawer
		if not ThemeFactory.touch_mode_active:
			var shift_d: int = 452 if keep_dist_with_drawer else 0
			_map_district_bar.offset_left = -382 - shift_d
			_map_district_bar.offset_right = -14 - shift_d
	if (not show_map_tools) or any_panel:
		_map_ad_manual_open = false
	# v3.0 极简 3D 主城：彻底移除右侧默认常驻广宣大框，仅由点击飞艇/灯箱/底栏广宣主动唤出 L1 情景浮卡
	var show_ad_card: bool = show_map_tools and (not any_panel) and _map_ad_manual_open
	if _map_ad_popover != null:
		var was_vis: bool = _map_ad_popover.visible
		_map_ad_popover.visible = show_ad_card
		if show_ad_card and not was_vis:
			_refresh_map_ad_ui()
			_map_ad_slogan_edit.text = state.company_ad_slogan if state != null else ""
			_set_ad_tools_open(false)
		elif not show_ad_card and was_vis:
			_set_ad_tools_open(false)
	if _map_ad_btn_wrap != null:
		_map_ad_btn_wrap.visible = show_map_tools and not any_panel and not show_ad_card and not _autopilot_popover.visible
	_layout_short_war_strip()
	_sync_era_card_visibility()
	if _city_view != null:
		_city_view.call("_mark_labels_dirty")


func _toggle_map_ad_popover(force_state: Variant = null) -> void:
	if _map_ad_popover == null:
		return
	var next_vis: bool = (not _map_ad_popover.visible) if force_state == null else bool(force_state)
	if next_vis:
		_toggle_map_filter_popup(false)
		if _autopilot_popover.visible:
			_toggle_autopilot_popover(false)
	_map_ad_manual_open = next_vis
	_sync_map_overlay_visibility()


func _focus_map_ad() -> void:
	if _city_view.active_filter != "all":
		_city_view.set_map_filter("all")
		_refresh_map_filter_bar()
	_city_view.focus_ad_showcase()


func _on_switch_city(city_id: String) -> void:
	if state == null:
		return
	var target_c: String = "sv" if (city_id == "sv" and state.sv_opened) else "zgc"
	if state.active_city == target_c:
		return
	state.active_city = target_c
	if _city_view != null:
		_city_view.set_active_city(target_c)
	_sync_all_views()


func _on_open_sv_requested() -> void:
	if state == null:
		return
	# 防止左下角胶囊误触盲扣巨款：打开「全球贸易 → 硅谷与资本」明牌对比轻/重资产报价后再由玩家确认进驻
	V37PanelRegistry.set_trade_tab(3)
	_open_ui_panel("global_trade")
	_show_toast("请在「硅谷与资本」确认轻资产车库或重资产园区进驻方案。")


func _on_apply_company_ad_slogan() -> void:
	if state == null or _map_ad_slogan_edit == null:
		return
	state.company_ad_slogan = _map_ad_slogan_edit.text.strip_edges().left(16)
	_map_ad_slogan_edit.text = state.company_ad_slogan
	_map_ad_slogan_edit.release_focus()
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
		_focus_map_ad()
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
	if _map_ad_popover == null or not _map_ad_popover.visible:
		return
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
			b.text = "未投放 · ¥0/月"
		else:
			var pct: int = int(round(float(info["sales_bonus"]) * 100.0))
			b.text = "%s · %s/月 (+%d%%)" % [String(info["short"]), c_str, pct]
		b.tooltip_text = String(info["spots"])
		if co_t == ti:
			b.text = "✓ " + b.text
			ThemeFactory.style_role_button(b, "gold", 7)
		else:
			UiWidgets.style_console_key(b, false, ThemeFactory.COL_GOLD, false)
	if _map_ad_cap_badge != null and _map_ad_cap_lbl != null:
		if state.last_store_overflow_pct > 0:
			var gain_hint: String = String(MarketSim.store_overflow_gain_hint(state).get("text", ""))
			_map_ad_cap_lbl.text = ("客流溢出 %d%% · %s" % [state.last_store_overflow_pct, gain_hint]) if not gain_hint.is_empty() else ("客流溢出 %d%% · 建议扩建" % state.last_store_overflow_pct)
			_map_ad_cap_badge.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_RED, ThemeFactory.COL_RED_DARK, 10, 1, 8, 3))
		else:
			_map_ad_cap_lbl.text = "门店吞吐充足 · 无溢出"
			_map_ad_cap_badge.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, 10, 1, 8, 3))


func _sync_command_strip_visibility() -> void:
	if _cmd_strip == null:
		return
	var vp_w: float = get_viewport_rect().size.x
	if vp_w < 100.0:
		vp_w = 1366.0
	# 指挥条与左上引导卡横向互斥：视口不足 1280px 时整条退场，绝不与引导卡/右侧浮卡抢位
	_cmd_strip.visible = SHOW_TIME_STRIP and (not _diorama_mode) and vp_w >= 1280.0


func _toggle_autopilot_popover(force_state: Variant = null) -> void:
	if _autopilot_popover == null:
		return
	var next_v: bool = (not _autopilot_popover.visible) if force_state == null else bool(force_state)
	_autopilot_popover.visible = next_v
	_sync_map_overlay_visibility()
	if next_v:
		_toggle_map_filter_popup(false)
		if _map_ad_popover != null and _map_ad_popover.visible:
			_toggle_map_ad_popover(false)
		_refresh_autopilot_ui()
		if _audio != null:
			_audio.play_sfx("click")
	else:
		_refresh_autopilot_ui()


func _refresh_autopilot_ui() -> void:
	if state == null:
		return
	var alerts: Array = MarketSim.monthly_decision_alerts(state, data)
	var hi_cnt: int = 0
	for a_raw in alerts:
		if String((a_raw as Dictionary).get("severity", "info")) == "high":
			hi_cnt += 1
	var on_cnt: int = state.active_autopilot_count()
	if _btn_autopilot != null:
		var is_open: bool = _autopilot_popover != null and _autopilot_popover.visible
		if _top_hud_ultra:
			_btn_autopilot.text = "托管"
		elif alerts.size() > 0:
			_btn_autopilot.text = "托管·%d" % alerts.size()
		elif on_cnt > 0:
			_btn_autopilot.text = "托管 %d/5" % on_cnt
		else:
			_btn_autopilot.text = "托管"
		ThemeFactory.style_hud_pill_tab(_btn_autopilot, is_open or on_cnt > 0)
	if _dot_autopilot != null:
		_dot_autopilot.visible = hi_cnt > 0
	if _autopilot_popover == null or not _autopilot_popover.visible or _autopilot_body == null:
		return
	for ch in _autopilot_body.get_children():
		ch.queue_free()

	var cov: Dictionary = MarketSim.auto_ops_coverage(state)
	var cov_lbl: Label = UiWidgets.make_label(
		"运营 %d/5 项 · 每月托管 %d 款 · 人事补员%s" % [on_cnt, int(cov.get("cap", 3)), "已开" if state.auto_staffing_active() else "已关"],
		11, ThemeFactory.COL_TEXT_SUB, true
	)
	cov_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_autopilot_body.add_child(cov_lbl)
	var mode_row: HBoxContainer = HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 4)
	_autopilot_body.add_child(mode_row)
	for m_spec in [
		{"m": 0, "t": "手动", "tip": "关闭全部月度托管和智能公允调价"},
		{"m": 1, "t": "自动补货", "tip": "低库存商品自动安全补货"},
		{"m": 2, "t": "供销托管", "tip": "自动备货并交付盈利订单。可在货架切换门店留货或订单优先。"},
		{"m": 3, "t": "全权托管", "tip": "补货、交单、续约、稳忠，可按原岗位补员。在人才页可单独关闭补员。"},
	]:
		var mv: int = int(m_spec["m"])
		var mb: Button = Button.new()
		mb.text = String(m_spec["t"])
		mb.tooltip_text = String(m_spec["tip"])
		mb.clip_text = true
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 28)
		var selected := (on_cnt == 0) if mv == 0 else (state.auto_ops_mode == mv)
		UiWidgets.style_console_key(mb, selected, ThemeFactory.COL_AGENCY, true)
		mb.pressed.connect(func() -> void:
			state.set_auto_ops_mode(mv)
			_show_toast("已切回手动，关闭托管和自动调价。" if mv == 0 else "运营自动驾驶已切换至【%s】。" % String(m_spec["t"]))
			_sync_all_views()
		)
		mode_row.add_child(mb)

	var b_price: Button = Button.new()
	b_price.text = ("✓ 智能公允调价：已开启（每月自动校准建议价）" if state.auto_fair_pricing_active() else "○ 智能公允调价：已关闭（点击开启自动校准）")
	b_price.clip_text = true
	b_price.custom_minimum_size = Vector2(0, 30)
	b_price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiWidgets.style_console_key(b_price, state.auto_fair_pricing_active(), ThemeFactory.COL_PRIMARY, true)
	b_price.pressed.connect(func() -> void:
		state.auto_fair_pricing = not state.auto_fair_pricing
		_show_toast("智能公允调价已%s。" % ("开启" if state.auto_fair_pricing else "关闭"))
		_sync_all_views()
	)
	_autopilot_body.add_child(b_price)

	var div_ap: ColorRect = ColorRect.new()
	div_ap.color = ThemeFactory.COL_CARD_BORDER
	div_ap.custom_minimum_size = Vector2(0, 1)
	_autopilot_body.add_child(div_ap)

	var ap_rep: Dictionary = state.last_auto_ops_report
	var rep_tot: int = int(ap_rep.get("total_actions", 0))
	var tab_row_ap: HBoxContainer = HBoxContainer.new()
	tab_row_ap.add_theme_constant_override("separation", 6)
	_autopilot_body.add_child(tab_row_ap)
	for t_spec in [
		{"id": 0, "t": "本月待办 (%d)" % alerts.size()},
		{"id": 1, "t": "上月战报 (%d)" % rep_tot},
	]:
		var tid_ap: int = int(t_spec["id"])
		var tb_ap: Button = Button.new()
		tb_ap.text = String(t_spec["t"])
		tb_ap.clip_text = true
		tb_ap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb_ap.custom_minimum_size = Vector2(0, 26)
		UiWidgets.style_console_key(tb_ap, _autopilot_tab == tid_ap, ThemeFactory.COL_PRIMARY, true)
		tb_ap.pressed.connect(func() -> void:
			_autopilot_tab = tid_ap
			_refresh_autopilot_ui()
		)
		tab_row_ap.add_child(tb_ap)

	if _autopilot_tab == 1:
		var rep_lines: Array[String] = []
		var r_cnt: int = int(ap_rep.get("restock_count", 0))
		if r_cnt > 0:
			rep_lines.append("• 自动补货 %d 款低库存商品（投入 %s）" % [r_cnt, ThemeFactory.fmt_compact_money(int(ap_rep.get("restock_cost", 0)))])
		var o_cnt: int = int(ap_rep.get("orders_count", 0))
		if o_cnt > 0:
			rep_lines.append("• 供销自动交单 %d 笔（回款 %s）" % [o_cnt, ThemeFactory.fmt_compact_money(int(ap_rep.get("orders_rev", 0)))])
		var tail_parts: Array[String] = []
		if int(ap_rep.get("renew_count", 0)) > 0:
			tail_parts.append("续约 %d 单" % int(ap_rep.get("renew_count", 0)))
		if int(ap_rep.get("raise_count", 0)) > 0:
			tail_parts.append("稳忠 %d 人" % int(ap_rep.get("raise_count", 0)))
		if int(ap_rep.get("pricing_count", 0)) > 0:
			tail_parts.append("调价 %d 款" % int(ap_rep.get("pricing_count", 0)))
		if not tail_parts.is_empty():
			rep_lines.append("• 日常维护：" + " · ".join(tail_parts))
		var staffing := String(ap_rep.get("staffing_text", "")).strip_edges()
		if not staffing.is_empty():
			rep_lines.append("• " + staffing)
		if rep_lines.is_empty():
			var idle_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
			_autopilot_body.add_child(idle_c)
			var idle_l: Label = UiWidgets.make_label("上月托管无需介入（或尚未开启托管策略）。", 11, ThemeFactory.COL_TEXT_SUB, true)
			idle_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			idle_c.add_child(idle_l)
		else:
			var rep_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN, ThemeFactory.COL_SURFACE_SAGE)
			_autopilot_body.add_child(rep_c)
			var rep_vb: VBoxContainer = VBoxContainer.new()
			rep_vb.add_theme_constant_override("separation", 3)
			rep_c.add_child(rep_vb)
			var rep_hdr_l: Label = UiWidgets.make_label("上月托管实绩（共执行 %d 项）" % rep_tot, 12, ThemeFactory.COL_GREEN_DARK, true)
			rep_hdr_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rep_vb.add_child(rep_hdr_l)
			for rl in rep_lines:
				var r_lbl: Label = UiWidgets.make_label(rl, 11, ThemeFactory.COL_TEXT)
				r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				rep_vb.add_child(r_lbl)
		var rcp_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE_RAISED)
		_autopilot_body.add_child(rcp_c)
		var rcp_vb: VBoxContainer = VBoxContainer.new()
		rcp_vb.add_theme_constant_override("separation", 3)
		rcp_c.add_child(rcp_vb)
		var rcp_hdr: HBoxContainer = HBoxContainer.new()
		rcp_vb.add_child(rcp_hdr)
		var rcp_t: Label = UiWidgets.make_label("上月拍板回执", 12, ThemeFactory.COL_TEXT, true)
		rcp_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rcp_hdr.add_child(rcp_t)
		var b_rep_go: Button = Button.new()
		b_rep_go.text = "看板详情"
		b_rep_go.custom_minimum_size = Vector2(62, 22)
		ThemeFactory.style_accent_button(b_rep_go, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_HOVER, Color.WHITE, 5)
		b_rep_go.pressed.connect(func() -> void:
			_toggle_autopilot_popover(false)
			_open_ui_panel("report", 0)
		)
		rcp_hdr.add_child(b_rep_go)
		if state.last_decision_receipts.is_empty():
			var empty_rcp_l: Label = UiWidgets.make_label("上月无重大拍板，常规运营稳步推进。", 11, ThemeFactory.COL_TEXT_SUB)
			empty_rcp_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rcp_vb.add_child(empty_rcp_l)
		else:
			for ri in range(mini(2, state.last_decision_receipts.size())):
				var rc: Dictionary = state.last_decision_receipts[ri] as Dictionary
				var r_row: Label = UiWidgets.make_label("• %s【%s】→ %s" % [String(rc.get("action", "")), String(rc.get("target", "")), String(rc.get("outcome", ""))], 11, ThemeFactory.COL_TEXT)
				r_row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				rcp_vb.add_child(r_row)
	elif alerts.is_empty():
		var ok_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_SOFT)
		_autopilot_body.add_child(ok_c)
		var ok_l: Label = UiWidgets.make_label("本月无紧急真决策，常规运营可安心推进月度。", 11, ThemeFactory.COL_PRIMARY_HOVER, true)
		ok_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ok_c.add_child(ok_l)
	else:
		var shown_a: int = mini(4, alerts.size())
		for ai in range(shown_a):
			var al: Dictionary = alerts[ai] as Dictionary
			var is_hi: bool = String(al.get("severity", "info")) == "high"
			var is_opp: bool = String(al.get("channel", "threat")) == "opportunity"
			var border_c: Color = ThemeFactory.COL_GREEN if is_opp else (ThemeFactory.COL_RED if is_hi else ThemeFactory.COL_GOLD)
			var title_c: Color = ThemeFactory.COL_GREEN_DARK if is_opp else (ThemeFactory.COL_RED_DARK if is_hi else ThemeFactory.COL_TEXT)
			var chan_tag: String = "[机会] " if is_opp else "[威胁] "
			var ac: PanelContainer = UiWidgets.make_card(border_c, ThemeFactory.COL_SURFACE_RAISED)
			ac.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_autopilot_body.add_child(ac)
			var ahb: HBoxContainer = HBoxContainer.new()
			ahb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ahb.add_theme_constant_override("separation", 6)
			ac.add_child(ahb)
			var avb: VBoxContainer = VBoxContainer.new()
			avb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			avb.add_theme_constant_override("separation", 1)
			ahb.add_child(avb)
			var tl_a: Label = UiWidgets.make_label(chan_tag + String(al.get("title", "")), 12, title_c, true)
			tl_a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tl_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			avb.add_child(tl_a)
			var dl_a: Label = UiWidgets.make_label(String(al.get("detail", "")), 11, ThemeFactory.COL_TEXT_SUB)
			dl_a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dl_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			avb.add_child(dl_a)
			var g_panel: String = String(al.get("goto_panel", ""))
			var g_tab: int = int(al.get("goto_tab", 0))
			var g_view: String = String(al.get("goto_view", ""))
			var b_go: Button = Button.new()
			b_go.text = "抓住" if is_opp else "应对"
			b_go.custom_minimum_size = Vector2(46, 26)
			b_go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if is_opp:
				ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 6)
			elif is_hi:
				ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_RED, ThemeFactory.COL_RED_DARK, Color.WHITE, 6)
			else:
				ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_HOVER, Color.WHITE, 6)
			b_go.pressed.connect(func() -> void:
				_toggle_autopilot_popover(false)
				if not g_panel.is_empty():
					_open_ui_panel(g_panel, g_tab)
				elif not g_view.is_empty():
					_switch_main_view(g_view)
			)
			ahb.add_child(b_go)
	UiWidgets.enforce_touch_targets(_autopilot_body, TOUCH_TARGET_PX)
	if ThemeFactory.touch_mode_active:
		UiWidgets.allow_touch_scroll(_autopilot_body)


func _set_diorama_mode(on: bool) -> void:
	_diorama_mode = _hud_flow.set_diorama(on) if _hud_flow != null else on
	if _top_hud_margin != null:
		_top_hud_margin.visible = not on
	if _dock_center != null:
		_dock_center.visible = not on
	if _turn_pod != null:
		_turn_pod.visible = not on
	if _guide_wrap != null:
		_guide_wrap.visible = not on
	if _toast_stack != null:
		_toast_stack.visible = not on
	if on and _autopilot_popover != null:
		_autopilot_popover.visible = false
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
	if state == null:
		if _city_view != null:
			_city_view.set_controls_visible(false)
			_city_view.keyboard_nav_enabled = false
			_city_view.set_modal_paused(_panels.visible)
		return
	var is_lm_drawer: bool = _panels.is_drawer_open()
	if _office_view != null:
		_office_view.set_overlay_dimmed(_panels.visible and not is_lm_drawer)
		_office_view.set_side_panel_suppressed(is_lm_drawer)
	if _city_view != null:
		_city_view.set_controls_visible(not is_lm_drawer and not _diorama_mode)
		_city_view.keyboard_nav_enabled = not _panels.visible
		_city_view.set_modal_paused(_panels.visible and not is_lm_drawer)
	var lock_turn_pod: bool = _panels.visible
	if _btn_advance_month != null:
		_btn_advance_month.disabled = lock_turn_pod
	if _btn_advance_quarter != null:
		_btn_advance_quarter.disabled = lock_turn_pod
	if _turn_pod != null:
		_turn_pod.modulate.a = 0.55 if lock_turn_pod else 1.0
	_sync_map_overlay_visibility()


func _record_hof_if_eligible() -> void:
	if state == null or data == null:
		return
	var is_terminal: bool = state.bankrupt or state.has_completed_scenario()
	# 提前结算与正式终局分开去重：提前看过评价后，真正通关/破产仍须更新最终战绩。
	if is_terminal:
		if state.hof_terminal_recorded:
			return
	elif _hof_recorded_for_run or state.hof_recorded or state.turn_index < 12:
		return
	_hof_recorded_for_run = true
	state.hof_recorded = true
	if is_terminal:
		state.hof_terminal_recorded = true
	var eval_res: Dictionary = ProgressionSim.evaluate_final_score(state, data)
	ProfileStore.record_hall_of_fame_run(state, eval_res)


func _open_ui_panel(pid: String, arg: int = -1) -> void:
	if state != null and _diorama_mode:
		_set_diorama_mode(false)
	if _audio != null:
		if pid == "era_event" and state != null and not state.pending_era_event.is_empty():
			var ev_open: Dictionary = state.pending_era_event
			var ev_oid: String = String(ev_open.get("id", ""))
			var ev_otag: String = String(ev_open.get("chain_tag", ""))
			if String(ev_open.get("theme", "")) == "danger" or ev_oid.begins_with("liquidity_crisis") or ev_otag == "财务危急":
				_audio.play_sfx("alert")
			elif ev_oid.begins_with("std_") or ev_oid.begins_with("winter_") or ev_otag.contains("标准") or ev_otag.contains("寒冬"):
				_audio.play_sfx("std_war_horn")
			elif ev_oid.begins_with("late_sea") or ev_oid.begins_with("late_eu") or ev_oid.begins_with("late_eco") or ev_otag.contains("出海") or ev_otag.contains("生态"):
				_audio.play_sfx("overseas_bell")
			else:
				_audio.play_sfx("era_headline")
		elif not (pid in ["newspaper", "monthly_gazette", "report"]):
			_audio.play_sfx("click")
	if _toast_panel != null:
		_toast_panel.visible = false
	if _banner_panel != null:
		_banner_panel.visible = false
		_banner_timer = 0.0
	if _autopilot_popover != null and _autopilot_popover.visible:
		_autopilot_popover.visible = false
	if _guide_card != null:
		_guide_card.visible = false
		if _office_view != null:
			_office_view.set_guide_visible(false)
	_panels.open_panel(pid, arg)
	_apply_touch_targets()
	_refresh_hub_pills()
	if pid == "newspaper":
		if _dot_newspaper != null:
			_dot_newspaper.visible = false
		_notice_queue = _notice_queue.filter(func(q: Variant) -> bool:
			return String((q as Dictionary).get("panel", "")) != "monthly_gazette"
		)


func _refresh_hub_pills() -> void:
	var cur_p: String = String(_panels.get("_current_panel")) if (_panels != null and _panels.visible) else ""
	var show_view_active: bool = cur_p.is_empty() or (_panels != null and _panels.is_drawer_open())
	ThemeFactory.style_hud_pill_tab(_btn_city, show_view_active and active_view == "city")
	ThemeFactory.style_hud_pill_tab(_btn_office, show_view_active and active_view == "office")
	# v3.0 底部工作台同步高亮：打开任意 L2 工作台时，底栏对应中枢亮电光蓝，支持一键直切
	var dock_map: Dictionary = {
		"market": _btn_market,
		"factory": _btn_factory,
		"research": _btn_research,
		"talent": _btn_talent,
		"stocks": _btn_stocks,
		"report": _btn_report,
		"rivalry": _btn_rivalry,
		"newspaper": _btn_newspaper,
		"global_trade": _btn_global_trade,
	}
	for k in dock_map.keys():
		var db: Button = dock_map[k] as Button
		if db == null:
			continue
		if cur_p == String(k):
			ThemeFactory.style_hud_pill_tab(db, true)
		elif String(k) == _guide_highlighted_dock_panel:
			ThemeFactory.style_hud_button(db, ThemeFactory.COL_GOLD, 6, 8, 5)
		else:
			ThemeFactory.style_hud_button(db, ThemeFactory.COL_PRIMARY, 9, 10, 5)


func _perform_autosave(rotate_backup: bool = true) -> bool:
	if _save_flow == null:
		return false
	_save_flow.state = state
	_save_flow.autosave_path_override = _autosave_path_override
	_save_flow.autosave_backup_override = _autosave_backup_override
	# 自动化无头测试和脚本探针不覆盖玩家真实存档，除非显式注入临时路径。
	var can_write: bool = not (DisplayServer.get_name() == "headless" and _autosave_path_override.is_empty())
	can_write = can_write and not (_autosave_path_override.is_empty() and _is_script_launched())
	var ok: bool = _save_flow.perform_autosave(can_write, rotate_backup)
	_last_autosave_turn = _save_flow.last_autosave_turn
	return ok


# 是否以脚本方式启动（-s res://xxx.gd）：自动化测试与测量探针都是，真实玩家不是。
func _is_script_launched() -> bool:
	for arg_s in OS.get_cmdline_args():
		if arg_s == "-s" or arg_s.ends_with(".gd"):
			return true
	return false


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
	if _save_flow == null:
		return
	_save_flow.state = state
	_save_flow.autosave_path_override = _autosave_path_override
	_save_flow.autosave_backup_override = _autosave_backup_override
	var ok: bool = _save_flow.save_slot(slot)
	if ok:
		if _audio != null:
			_audio.play_sfx("cash")
		if _panels != null:
			_panels.refresh()
		_show_toast("已保存%s（%s）。" % ["自动存档" if slot == 0 else "至本地存档槽 %d" % slot, state.date_string()])
	else:
		if _audio != null:
			_audio.play_sfx("alert")
		_show_toast("存盘失败：%s" % _save_flow.save_fail_reason())


func _on_load_slot(slot: int) -> void:
	if _save_flow == null:
		return
	var loaded: GameState = _save_flow.load_slot(slot)
	if loaded == null:
		if _audio != null:
			_audio.play_sfx("alert")
		var err_s: String = GameState.last_load_error if not GameState.last_load_error.is_empty() else "该存档文件无效或版本不兼容，无法载入。"
		_show_toast(err_s)
		return
	state = loaded
	_save_flow.state = state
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
	wrap.offset_left = _safe_insets.x
	wrap.offset_right = -_safe_insets.z
	var available := get_viewport_rect().size.x - _safe_insets.x - _safe_insets.z
	# 长通知换行并居中，左右避开弹窗关闭键和屏幕缺口。
	var max_w := maxf(240.0, minf(760.0, available - 220.0))
	var font := _toast_lbl.get_theme_font("font")
	var text_w := font.get_string_size(_toast_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _toast_lbl.get_theme_font_size("font_size")).x
	_toast_panel.custom_minimum_size.x = minf(max_w, maxf(360.0, text_w + 42.0))
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var top_y := _safe_insets.y + (184.0 if _banner_panel != null and _banner_panel.visible else 74.0)
	if in_modal:
		var clearance := (_panels._modal_center.size.y - _panels._modal_card.custom_minimum_size.y) * 0.5
		top_y = _safe_insets.y + clampf((clearance - 40.0) * 0.5, 0.0, 12.0)
	wrap.offset_top = top_y
	wrap.offset_bottom = top_y + 40.0


func _show_toast(msg: String) -> void:
	if msg.strip_edges().is_empty():
		return
	var in_modal: bool = _panels != null and _panels.visible
	# 时代事件/NPC危机/新品揭榜等重大决策弹窗打开时，不弹顶部 Toast 避免遮挡顶栏现金余额
	if in_modal and String(_panels.get("_current_panel")) in ["era_event", "npc_event", "product_launch"]:
		return
	if not in_modal and _guide_card != null:
		_guide_card.visible = false
		if _office_view != null:
			_office_view.set_guide_visible(false)
	_toast_lbl.text = msg
	_reposition_toast()
	_toast_panel.visible = true
	_toast_timer = 3.0
	UiWidgets.animate_fade_in(_toast_panel)


func _build_routine_toast_stack() -> void:
	if _game_layer == null or _toast_stack != null:
		return
	_toast_stack = VBoxContainer.new()
	_toast_stack.name = "RoutineToastStack"
	_toast_stack.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toast_stack.anchor_left = 1.0
	_toast_stack.anchor_right = 1.0
	_toast_stack.anchor_top = 1.0
	_toast_stack.anchor_bottom = 1.0
	_toast_stack.offset_left = -396.0
	_toast_stack.offset_right = -14.0
	_toast_stack.offset_top = -256.0
	_toast_stack.offset_bottom = -78.0
	_toast_stack.alignment = BoxContainer.ALIGNMENT_END
	_toast_stack.add_theme_constant_override("separation", 6)
	_toast_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_layer.add_child(_toast_stack)


func _clear_routine_toasts() -> void:
	for entry in _routine_toasts:
		var node_v: Variant = entry.get("node", null)
		if node_v is Control and is_instance_valid(node_v):
			var ctrl: Control = node_v as Control
			if ctrl.get_parent() != null:
				ctrl.get_parent().remove_child(ctrl)
			ctrl.queue_free()
	_routine_toasts.clear()


func _dismiss_routine_toast_entry(idx: int) -> void:
	if idx < 0 or idx >= _routine_toasts.size():
		return
	var entry: Dictionary = _routine_toasts[idx]
	_routine_toasts.remove_at(idx)
	var node_v: Variant = entry.get("node", null)
	if node_v is Control and is_instance_valid(node_v):
		var ctrl: Control = node_v as Control
		if ctrl.get_parent() != null:
			ctrl.get_parent().remove_child(ctrl)
		ctrl.queue_free()


func _on_routine_toast_clicked(card: Control, target_panel: String, target_arg: int) -> void:
	for i in range(_routine_toasts.size() - 1, -1, -1):
		if _routine_toasts[i].get("node", null) == card:
			_dismiss_routine_toast_entry(i)
			break
	if _audio != null:
		_audio.play_sfx("click")
	if not target_panel.is_empty():
		_open_ui_panel(target_panel, target_arg)


func _push_routine_toast(text: String, accent_col: Color, target_panel: String = "newspaper", target_arg: int = -1) -> void:
	if _toast_stack == null or text.strip_edges().is_empty():
		return
	while _routine_toasts.size() >= ROUTINE_TOAST_MAX:
		_dismiss_routine_toast_entry(0)
	var card: PanelContainer = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.custom_minimum_size = Vector2(336.0, 36.0)
	var norm_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, Color(accent_col.r, accent_col.g, accent_col.b, 0.72), 9, 1, 12, 7, 8)
	norm_sb.border_width_left = 3
	var hov_sb: StyleBoxFlat = norm_sb.duplicate() as StyleBoxFlat
	hov_sb.border_color = accent_col
	hov_sb.bg_color = ThemeFactory.COL_HUD_BG.lightened(0.06)
	card.add_theme_stylebox_override("panel", norm_sb)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var lbl: Label = UiWidgets.make_label(text, 12, ThemeFactory.COL_HUD_TEXT, true)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_review := target_panel == "report" and target_arg == 5
	if is_review:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	var cta: Label = UiWidgets.make_label("复盘 →" if is_review else "详阅 →", 11, accent_col, true)
	cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(cta)

	card.mouse_entered.connect(func() -> void:
		card.add_theme_stylebox_override("panel", hov_sb)
	)
	card.mouse_exited.connect(func() -> void:
		card.add_theme_stylebox_override("panel", norm_sb)
	)
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				card.accept_event()
				_on_routine_toast_clicked(card, target_panel, target_arg)
	)

	_toast_stack.add_child(card)
	_routine_toasts.append({
		"node": card,
		"age": 0.0,
		"ttl": ROUTINE_TOAST_TTL,
	})
	UiWidgets.animate_fade_in(card)
	if _audio != null:
		_audio.play_sfx("toast")


func _step_routine_toasts(delta: float) -> void:
	for i in range(_routine_toasts.size() - 1, -1, -1):
		var entry: Dictionary = _routine_toasts[i]
		var nxt_age: float = float(entry.get("age", 0.0)) + delta
		var ttl: float = maxf(0.1, float(entry.get("ttl", ROUTINE_TOAST_TTL)))
		var node_v: Variant = entry.get("node", null)
		if nxt_age >= ttl or not (node_v is Control) or not is_instance_valid(node_v):
			_dismiss_routine_toast_entry(i)
		else:
			entry["age"] = nxt_age
			var rem: float = ttl - nxt_age
			if rem < 0.45:
				(node_v as Control).modulate.a = clampf(rem / 0.45, 0.0, 1.0)


func _trigger_active_floating_gain(text: String, col: Color, world_hint: String = "") -> void:
	if text.is_empty():
		return
	if active_view == "office":
		if _office_view != null and _office_view.visible:
			_office_view.spawn_floating_gain(text, col, world_hint)
	elif active_view == "city":
		if _city_view != null and _city_view.visible:
			_city_view.spawn_floating_gain(text, col, world_hint)


func _trigger_office_celebration(label_text: String) -> void:
	if active_view == "office" and _office_view != null and _office_view.visible:
		_office_view.trigger_celebration_burst(label_text)


func _build_milestone_banner() -> void:
	var b_layer: CanvasLayer = CanvasLayer.new()
	b_layer.layer = 8
	add_child(b_layer)

	var wrap: CenterContainer = CenterContainer.new()
	# 对照设计图 #31：金色里程碑绶带悬于顶栏右下方（右侧留出「全城品牌广宣投放」浮卡栏位）
	wrap.anchor_left = 0.40
	wrap.anchor_right = 1.0
	wrap.anchor_top = 0.0
	wrap.offset_right = -350.0
	wrap.offset_top = 96
	wrap.offset_bottom = 152
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_layer.add_child(wrap)

	_banner_panel = PanelContainer.new()
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ban_sb: StyleBoxFlat = ThemeFactory.make_bevel_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_GOLD, 12, 2, 24, 9, 12)
	ban_sb.shadow_color = Color(0.06, 0.12, 0.22, 0.18)
	_banner_panel.add_theme_stylebox_override("panel", ban_sb)
	UiWidgets.attach_brass_hud_rivets(_banner_panel)
	wrap.add_child(_banner_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(vb)

	_banner_title = UiWidgets.make_label("", 15, ThemeFactory.COL_GOLD_DARK, true)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_banner_title)
	_banner_sub = UiWidgets.make_label("", 12, ThemeFactory.COL_TEXT, true)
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


func _build_celebration_overlay() -> void:
	# V2.8 游戏大事件动画层：独立 CanvasLayer(layer=18)，压在弹窗层(10)与 toast 层(16)之上。
	# headless 下完全跳过：自动化测试不创建节点、不产生 ObjectDB 残留、不会挂起。
	if DisplayServer.get_name() == "headless":
		return
	var c_layer: CanvasLayer = CanvasLayer.new()
	c_layer.layer = 18
	add_child(c_layer)
	_celebration = CelebrationOverlayScript.new()
	_celebration.audio = _audio
	c_layer.add_child(_celebration)


func _play_launch_gala_celebration(prod_dict: Dictionary) -> void:
	# ① 新品上市盛典（2.5s 全屏）：产品名 / 评分 / 5 轴评测 / 首发定价全部取自真实产品记录
	if _celebration == null or state == null:
		return
	var gala_payload: Dictionary = EventDialogPanel.build_launch_gala_payload(state, prod_dict)
	if gala_payload.is_empty():
		return
	if int(prod_dict.get("weighted_score", prod_dict.get("quality", 0))) >= OperationsSim.EXCEPTIONAL_SCORE:
		_trigger_blockbuster_hitstop()
	_celebration.play_launch_gala(gala_payload)


func _play_ipo_celebration(raised_cash: int) -> void:
	# ② IPO 敲钟上市（2.5s 全屏）：募资额来自 ipo_completed_in_ui 信号，市值与股票代码来自 state
	if _celebration == null or state == null:
		return
	var code_s: String = ""
	for s in state.stocks:
		var sd: Dictionary = s as Dictionary
		if int(sd.get("id", -1)) == 999:
			code_s = String(sd.get("code", ""))
			break
	_celebration.play_ipo_bell({
		"company": state.company_name,
		"code": code_s,
		"raised": raised_cash,
		"valuation": state.ipo_valuation,
		"year": state.ipo_year,
		"month": state.ipo_month,
	})


func _play_ending_celebration() -> void:
	# ③ 终局成就殿堂（3s 全屏）：各维度分项与总分全部取自终局评定结果
	if _celebration == null or state == null or data == null:
		return
	var end_payload: Dictionary = HallOfFamePanel.build_ending_gala_payload(state, data)
	if end_payload.is_empty():
		return
	_celebration.play_ending_hall(end_payload)


func _play_milestone_celebration(ev: Dictionary) -> void:
	# ⑤ 时代目标达成 / 里程碑（0.6s 轻量）：标题与正文取自事件，称号优先读 badge/label 或从「」/【】提取
	if _celebration == null:
		return
	var text_s: String = String(ev.get("text", ""))
	var badge_s: String = String(ev.get("badge", ""))
	if badge_s.is_empty():
		var l1: int = text_s.find("「")
		var l2: int = text_s.find("」")
		if l1 >= 0 and l2 > l1:
			badge_s = text_s.substr(l1 + 1, l2 - l1 - 1)
	if badge_s.is_empty():
		var b1: int = text_s.find("【")
		var b2: int = text_s.find("】")
		if b1 >= 0 and b2 > b1:
			badge_s = text_s.substr(b1 + 1, b2 - b1 - 1)
	if badge_s.is_empty():
		badge_s = String(ev.get("label", ""))
	if badge_s.is_empty() and String(ev.get("type", "")) == "rival_overtaken_top":
		badge_s = "中关村新王"
	_celebration.play_milestone({
		"title": String(ev.get("title", "")),
		"text": text_s,
		"badge": badge_s,
	})


func _refresh_milestone_ribbon() -> void:
	# 仅在达成新里程碑的限时庆祝期内展示，不再常驻悬挂在后期画面屋顶上
	if _banner_panel == null:
		return
	if _banner_timer > 0.0:
		return
	_banner_panel.visible = false


func _ensure_cash_fly_pool() -> void:
	if not _cash_fly_pool.is_empty() or _game_layer == null:
		return
	_cash_fly_sb_profit = ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_POSITIVE_BORDER, 9, 1, 9, 3, 6)
	_cash_fly_sb_loss = ThemeFactory.make_box(ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_DANGER_BORDER, 9, 1, 9, 3, 6)
	for _i in range(CASH_FLY_POOL_SIZE):
		var chip: PanelContainer = PanelContainer.new()
		chip.visible = false
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.z_index = 40
		var lbl: Label = UiWidgets.make_label("", 13, ThemeFactory.COL_GREEN_DARK, true)
		lbl.add_theme_font_override("font", ThemeFactory.get_mono_bold_font())
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(lbl)
		_game_layer.add_child(chip)
		_cash_fly_pool.append(chip)
		_cash_fly_labels.append(lbl)
		_cash_fly_tweens.append(null)


func _resolve_cash_fly_start() -> Vector2:
	var vp_sz: Vector2 = get_viewport_rect().size
	var fallback_pos: Vector2 = Vector2(vp_sz.x * 0.5, vp_sz.y * 0.62)
	if active_view == "city" and _city_view != null and _city_view.has_method("get_store_screen_pos"):
		var sp_v: Variant = _city_view.call("get_store_screen_pos")
		if sp_v is Vector2:
			var sp: Vector2 = sp_v as Vector2
			if sp.x > 12.0 and sp.y > 60.0 and sp.x < vp_sz.x - 12.0 and sp.y < vp_sz.y - 12.0:
				return sp
	return fallback_pos


func _pulse_cash_cap(is_profit: bool) -> void:
	if _cash_cap == null or not is_instance_valid(_cash_cap):
		return
	var had_shake: bool = _cash_cap.has_meta("_fly_shake_tw")
	for mk in ["_fly_pulse_tw", "_fly_shake_tw"]:
		if _cash_cap.has_meta(mk):
			var prev_tw: Variant = _cash_cap.get_meta(mk)
			if prev_tw is Tween and (prev_tw as Tween).is_valid():
				(prev_tw as Tween).kill()
			_cash_cap.remove_meta(mk)
	if had_shake and _cash_cap.has_meta("_fly_base_x"):
		_cash_cap.position.x = float(_cash_cap.get_meta("_fly_base_x"))
	var base_x: float = _cash_cap.position.x
	_cash_cap.set_meta("_fly_base_x", base_x)
	_cash_cap.pivot_offset = _cash_cap.size * 0.5
	var flash_col: Color = Color(0.90, 1.07, 0.94, 1.0) if is_profit else Color(1.08, 0.89, 0.89, 1.0)
	_cash_cap.modulate = flash_col
	var ptw: Tween = _cash_cap.create_tween()
	_cash_cap.set_meta("_fly_pulse_tw", ptw)
	ptw.set_parallel(true)
	ptw.tween_property(_cash_cap, "scale", Vector2(1.06, 1.06), 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	ptw.tween_property(_cash_cap, "modulate", Color.WHITE, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	ptw.chain().tween_property(_cash_cap, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not is_profit:
		var stw: Tween = _cash_cap.create_tween()
		_cash_cap.set_meta("_fly_shake_tw", stw)
		stw.tween_property(_cash_cap, "position:x", base_x - 2.0, 0.04)
		stw.tween_property(_cash_cap, "position:x", base_x + 2.0, 0.04)
		stw.tween_property(_cash_cap, "position:x", base_x, 0.04)


func spawn_cash_fly_chip(amount: int, start_pos: Vector2) -> void:
	if amount == 0 or DisplayServer.get_name() == "headless":
		return
	if _cash_cap == null or not is_instance_valid(_cash_cap) or not _cash_cap.is_visible_in_tree():
		return
	_ensure_cash_fly_pool()
	if _cash_fly_pool.is_empty():
		return
	var idx: int = _cash_fly_cursor % _cash_fly_pool.size()
	_cash_fly_cursor = (_cash_fly_cursor + 1) % _cash_fly_pool.size()
	var prev_tw: Tween = _cash_fly_tweens[idx]
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()
	var chip: PanelContainer = _cash_fly_pool[idx]
	var lbl: Label = _cash_fly_labels[idx]
	var is_profit: bool = amount > 0
	var fg_c: Color = ThemeFactory.COL_GREEN_DARK if is_profit else ThemeFactory.COL_RED_DARK
	chip.add_theme_stylebox_override("panel", _cash_fly_sb_profit if is_profit else _cash_fly_sb_loss)
	lbl.text = ("+%s" % ThemeFactory.fmt_compact_money(amount)) if is_profit else ThemeFactory.fmt_compact_money(amount)
	lbl.add_theme_color_override("font_color", fg_c)
	chip.reset_size()
	var chip_half: Vector2 = chip.get_combined_minimum_size() * 0.5
	var cap_r_fly: Rect2 = _cash_cap.get_global_rect()
	var target_pos: Vector2 = Vector2(cap_r_fly.get_center().x, cap_r_fly.end.y + 14.0)
	var arc_dx: float = -48.0 if start_pos.x >= target_pos.x else 48.0
	var ctrl_pos: Vector2 = (start_pos + target_pos) * 0.5 + Vector2(arc_dx, -72.0)
	chip.visible = true
	chip.modulate = Color(1.0, 1.0, 1.0, 0.0)
	chip.pivot_offset = chip_half
	chip.scale = Vector2(0.88, 0.88)
	chip.global_position = start_pos - chip_half
	var tw: Tween = create_tween()
	_cash_fly_tweens[idx] = tw
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(chip):
			return
		var inv: float = 1.0 - t
		var pt: Vector2 = inv * inv * start_pos + 2.0 * inv * t * ctrl_pos + t * t * target_pos
		chip.global_position = pt - chip_half
		var sc: float = lerpf(0.88, 1.06, minf(1.0, t * 2.2)) if t < 0.45 else lerpf(1.06, 0.82, (t - 0.45) / 0.55)
		chip.scale = Vector2(sc, sc)
		var al: float = minf(1.0, t * 5.0) if t < 0.82 else lerpf(1.0, 0.25, (t - 0.82) / 0.18)
		chip.modulate.a = al
	, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(chip):
			chip.visible = false
		_pulse_cash_cap(is_profit)
	)


func _animate_date_flip() -> void:
	if _lbl_date == null or not is_instance_valid(_lbl_date) or DisplayServer.get_name() == "headless":
		return
	if _lbl_date.has_meta("_pulse_tw"):
		var prev_dtw: Variant = _lbl_date.get_meta("_pulse_tw")
		if prev_dtw is Tween and (prev_dtw as Tween).is_valid():
			(prev_dtw as Tween).kill()
		if _lbl_date.has_meta("_date_base_y"):
			_lbl_date.position.y = float(_lbl_date.get_meta("_date_base_y"))
	var base_y: float = _lbl_date.position.y
	_lbl_date.set_meta("_date_base_y", base_y)
	_lbl_date.pivot_offset = _lbl_date.size * 0.5
	_lbl_date.scale = Vector2(1.0, 0.30)
	_lbl_date.position.y = base_y - 5.0
	_lbl_date.modulate.a = 0.40
	var dtw: Tween = _lbl_date.create_tween()
	_lbl_date.set_meta("_pulse_tw", dtw)
	dtw.set_parallel(true)
	dtw.tween_property(_lbl_date, "scale", Vector2(1.04, 1.04), 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	dtw.tween_property(_lbl_date, "position:y", base_y + 1.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	dtw.tween_property(_lbl_date, "modulate:a", 1.0, 0.10)
	dtw.chain().set_parallel(true)
	dtw.tween_property(_lbl_date, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	dtw.tween_property(_lbl_date, "position:y", base_y, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _trigger_blockbuster_hitstop() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _hitstop_tw != null and _hitstop_tw.is_valid():
		_hitstop_tw.kill()
	Engine.time_scale = 0.25
	_hitstop_tw = create_tween()
	# Godot 4.3 的 Tween 没有 set_ignore_time_scale；0.02 秒在 0.25 倍速下约为 0.08 秒真实停顿。
	_hitstop_tw.tween_interval(0.02)
	_hitstop_tw.tween_callback(func() -> void:
		Engine.time_scale = 1.0
		_hitstop_tw = null
	)


func _update_cash_label() -> void:
	var shorten := ThemeFactory.touch_mode_active and (_top_hud_compact or absi(_displayed_cash) >= 1000000000)
	_lbl_cash.text = ThemeFactory.fmt_compact_money(_displayed_cash) if shorten else ThemeFactory.fmt_money(_displayed_cash)


func _animate_cash_display(target_cash: int, instant: bool = false) -> void:
	if _lbl_cash == null:
		return
	if instant or not _cash_initialized or DisplayServer.get_name() == "headless":
		if _cash_tween != null and _cash_tween.is_valid():
			_cash_tween.kill()
		_displayed_cash = target_cash
		_cash_initialized = true
		_update_cash_label()
		return
	if _displayed_cash == target_cash:
		return
	if _cash_tween != null and _cash_tween.is_valid():
		_cash_tween.kill()
	var start_v: int = _displayed_cash
	var delta_v: int = target_cash - start_v
	_cash_tween = create_tween()
	_cash_tween.tween_method(func(v: int) -> void:
		_displayed_cash = v
		if _lbl_cash != null:
			_update_cash_label()
	, start_v, target_cash, GameFeelConfig.CASH_ROLL_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if delta_v > 0 or abs(delta_v) >= 5000:
		if _lbl_cash.has_meta("_pulse_tw"):
			var prev_ctw: Variant = _lbl_cash.get_meta("_pulse_tw")
			if prev_ctw is Tween and (prev_ctw as Tween).is_valid():
				(prev_ctw as Tween).kill()
		UiWidgets.set_center_pivot(_lbl_cash)
		var ptw_c: Tween = _lbl_cash.create_tween()
		_lbl_cash.set_meta("_pulse_tw", ptw_c)
		if delta_v > 0:
			var hi_scale: float = 1.14 if delta_v >= 20000 else 1.09
			_lbl_cash.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_DARK if delta_v >= 20000 else ThemeFactory.COL_PRIMARY)
			ptw_c.tween_property(_lbl_cash, "scale", Vector2(hi_scale, hi_scale), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			ptw_c.tween_property(_lbl_cash, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			ptw_c.tween_callback(func() -> void:
				if _lbl_cash != null:
					_lbl_cash.add_theme_color_override("font_color", ThemeFactory.COL_GREEN_DARK)
			)
		else:
			_lbl_cash.add_theme_color_override("font_color", ThemeFactory.COL_RED)
			ptw_c.tween_property(_lbl_cash, "scale", Vector2(0.95, 0.95), 0.08)
			ptw_c.tween_property(_lbl_cash, "scale", Vector2.ONE, 0.14)
			ptw_c.tween_callback(func() -> void:
				if _lbl_cash != null:
					_lbl_cash.add_theme_color_override("font_color", ThemeFactory.COL_GREEN_DARK)
			)


func _calc_profit_streak() -> int:
	if state == null or state.history.is_empty():
		return 0
	var streak: int = 0
	for i in range(state.history.size() - 1, -1, -1):
		var rec: Dictionary = state.history[i] as Dictionary
		if Review.has_profit(rec) and Review.profit(rec) > 0:
			streak += 1
		else:
			break
	return streak


func _reset_session_ui_state() -> void:
	Engine.time_scale = 1.0
	if _hitstop_tw != null and _hitstop_tw.is_valid():
		_hitstop_tw.kill()
		_hitstop_tw = null
	for fi in range(_cash_fly_pool.size()):
		if fi < _cash_fly_tweens.size() and _cash_fly_tweens[fi] != null and _cash_fly_tweens[fi].is_valid():
			_cash_fly_tweens[fi].kill()
		if is_instance_valid(_cash_fly_pool[fi]):
			_cash_fly_pool[fi].visible = false
	_onboarding_done_shown = false
	_onboarding_done_hidden = false
	_guide_last_done_n = -1
	_sync_advance_month_spotlight(false)
	_time_paused = false
	if _btn_time_pause != null:
		_style_time_pause_btn()
	if _lbl_time_paused != null:
		_lbl_time_paused.visible = false
	if _done_card_tween != null and _done_card_tween.is_valid():
		_done_card_tween.kill()
	if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
		_onboarding_done_card.queue_free()
	_onboarding_done_card = null
	_last_profit_streak = 0
	_last_announced_decade_era = -1
	_office_sync_dirty = true
	_city_3d_sync_dirty = true
	_last_rich_presence_sig = ""
	_last_autosave_turn = -1
	if _save_flow != null:
		_save_flow.bind(state)
		_save_flow.last_autosave_turn = -1
	_notice_queue.clear()
	_pending_grade_banner.clear()
	_pending_era_transition.clear()
	_clear_routine_toasts()
	_guide_first_pulse_done = false
	_hof_recorded_for_run = false
	if _autopilot_popover != null:
		_autopilot_popover.visible = false
	_map_tools_open = false
	_map_ad_manual_open = false
	if _map_ad_tools_box != null:
		_map_ad_tools_box.visible = false
	if _map_ad_tools_toggle != null:
		_map_ad_tools_toggle.text = "标语与定位 ▾"
	_sync_map_ad_popover_height()
	_sync_celebration_baseline()
	if _diorama_mode:
		_set_diorama_mode(false)
	if _banner_panel != null:
		_banner_panel.visible = false
		_banner_timer = 0.0
	_pending_grade_banner.clear()


func _on_start_new_game() -> void:
	var cname: String = _company_input.text.strip_edges() if _company_input != null else "华德科技公司"
	state = TurnEngine.create_new_game(data, selected_protagonist, cname, _opening_seed, selected_starter_landmark, selected_scenario, selected_hardcore, selected_endless, selected_challenge, _founder_name(), _start_flow.selected_talent_id(), false, selected_difficulty)
	_opening_preview = null
	_opening_seed = Time.get_ticks_msec()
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
	_preview_map_active = false
	if _diorama_mode:
		_set_diorama_mode(false)
	_start_screen.visible = false
	if _start_kv_tex != null:
		_start_kv_tex.texture = null
	for card in _protag_cards.values():
		card.portrait.texture = null
	for card in _office_card_UIs.values():
		card.preview.texture = null
	ThemeFactory.release_title_art()
	_game_layer.visible = true
	if _cash_tween != null and _cash_tween.is_valid():
		_cash_tween.kill()
	_cash_initialized = false
	_city_view.keyboard_nav_enabled = true
	_city_view.bind(data, state)
	_office_view.bind(data, state)
	_panels.bind(data, state)
	if _audio != null:
		_city_view.set_sky_mode(_audio.sky_mode)
		_city_view.set_graphics_quality(_audio.effective_graphics_quality())
	if state != null:
		_last_announced_decade_era = 3 if state.year >= 2014 else (2 if state.year >= 2003 else (1 if state.year >= 1993 else 0))
		PlatformBridge.update_game_rich_presence(state, data)
	_switch_main_view("city")


func _switch_main_view(v: String) -> void:
	active_view = _hud_flow.set_view(v) if _hud_flow != null else v
	_city_view.clear_floaters()
	_office_view.clear_floaters()
	_city_view.visible = (v == "city")
	_office_view.visible = (v == "office")
	if v == "office":
		_office_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_mobile_safe_area()
	_reposition_toast()
	_refresh_hub_pills()
	_sync_map_overlay_visibility()
	var target_ctrl: Control = _city_view if v == "city" else _office_view
	if target_ctrl.has_meta("_view_fade_tw"):
		var prev_vtw: Variant = target_ctrl.get_meta("_view_fade_tw")
		if prev_vtw is Tween and (prev_vtw as Tween).is_valid():
			(prev_vtw as Tween).kill()
	target_ctrl.modulate.a = 0.92
	var tw: Tween = target_ctrl.create_tween()
	target_ctrl.set_meta("_view_fade_tw", tw)
	tw.tween_property(target_ctrl, "modulate:a", 1.0, 0.08)
	if v == "office":
		if _city_view != null:
			_office_view.set_atmosphere_night(_city_view.get_night_intensity())
		var is_lm_now: bool = _panels != null and _panels.is_drawer_open()
		_office_view.set_overlay_dimmed(_panels != null and _panels.visible and not is_lm_now, true)
		_office_sync_dirty = true
	else:
		_city_3d_sync_dirty = true
	_sync_all_views()


func _on_office_facility_upgrade(dept: String) -> void:
	if state == null:
		return
	var res: Dictionary = EstateSim.upgrade_office_facility(state, dept)
	if bool(res.get("ok", false)):
		if _audio != null:
			_audio.play_sfx("unlock")
		_show_toast(String(res.get("msg", "总部设施升级完成")))
		_sync_all_views()
	else:
		if _audio != null:
			_audio.play_sfx("alert")
		_show_toast(String(res.get("msg", "现金不足或已满级")))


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
			_open_ui_panel("exec_brief")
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
	return NoticeFlowController.classify_important_event(ev)


func _enqueue_turn_notices(events: Array, ach_titles: PackedStringArray = PackedStringArray()) -> bool:
	var added: bool = false
	var pop_all: bool = (_audio == null or _audio.popup_notice_mode == "all")
	var danger_items: Array = []
	var gold_items: Array = []
	var info_items: Array = []
	var merged_cat_texts: PackedStringArray = PackedStringArray()
	var merged_lm_texts: PackedStringArray = PackedStringArray()
	if state != null:
		var v37_bud: Dictionary = NoticeFlowController.apply_v37_notice_budget(state, events)
		for t1_v in (v37_bud.get("t1_list", []) as Array):
			var t1_d: Dictionary = t1_v as Dictionary
			var t1_txt: String = String(t1_d.get("text", t1_d.get("title", "")))
			if not t1_txt.is_empty():
				_show_toast(t1_txt)
		var t2_arr: Array = v37_bud.get("t2_list", []) as Array
		if not t2_arr.is_empty():
			var t2_d: Dictionary = t2_arr[0] as Dictionary
			var t2_txt: String = String(t2_d.get("title", "在途贸易突发"))
			if t2_arr.size() > 1:
				t2_txt += " 等 %d 项待处理（全球贸易）" % t2_arr.size()
			_show_toast(t2_txt)
		for t4_v in (v37_bud.get("t4_list", []) as Array):
			var t4_d: Dictionary = t4_v as Dictionary
			var t4_cls: Dictionary = _classify_important_event(t4_d)
			if not t4_cls.is_empty():
				gold_items.append(t4_cls)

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
	if state != null and not merged.is_empty():
		for mi_raw in merged:
			var mi: Dictionary = mi_raw as Dictionary
			var mi_type: String = String(mi.get("type", ""))
			var mi_tag: String = String(mi.get("category_tag", "重要快报"))
			var mi_cat: String = "talent" if (mi_type.contains("poach") or mi_type.contains("staff") or mi_tag.contains("人才") or mi_tag.contains("挖角") or mi_tag.contains("跳槽")) else ("event" if (mi_type.contains("era") or mi_type.contains("milestone") or mi_type.contains("achievement") or mi_type.contains("crisis")) else "biz")
			state.add_inbox_message(mi_cat, mi_tag, String(mi.get("title", mi_tag)), String(mi.get("text", "")), String(mi.get("severity", "info")), String(mi.get("action_panel", "")), int(mi.get("action_arg", -1)), String(mi.get("action_label", "")))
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


func _collect_a4_turn_effects(evs: Array) -> Dictionary:
	var opening_ev: Dictionary = {}
	var major_ev: Dictionary = {}
	var minor_nw_ev: Dictionary = {}
	var nw_rank_raw: Variant = state.get("nw_ladder_rank") if state != null else null
	var nw_legacy_blocked: bool = (nw_rank_raw != null and int(nw_rank_raw) < 0)
	for ev_raw in evs:
		var ev: Dictionary = ev_raw as Dictionary
		var et: String = String(ev.get("type", ""))
		if et == "opening_boom":
			opening_ev = ev
			_trigger_office_celebration("★ 开门红 · %s ★" % String(ev.get("product_name", "自研新品")))
			if _city_view != null:
				_city_view.spawn_celebration_floater("★ %s ★" % String(ev.get("title", "首销开门红")), ThemeFactory.COL_GOLD)
				if active_view == "city":
					_city_view.spawn_floating_gain("★ 首销开门红！", ThemeFactory.COL_GOLD_LIGHT, "store")
					var boom_lid: int = _city_view._resolve_primary_store_landmark_id(ev)
					if boom_lid >= 0:
						_city_view.set_event_landmarks([boom_lid])
		elif et == "rival_overtaken_top":
			major_ev = ev
			if _city_view != null:
				_city_view.spawn_celebration_floater("★ %s ★" % String(ev.get("title", "登顶中关村")), ThemeFactory.COL_GOLD)
		elif et == "nw_ladder_up":
			if nw_legacy_blocked:
				continue
			if bool(ev.get("major", false)):
				major_ev = ev
			elif minor_nw_ev.is_empty():
				minor_nw_ev = ev
			if _city_view != null:
				_city_view.spawn_celebration_floater("★ %s ★" % String(ev.get("title", "净资产跃升")), ThemeFactory.COL_GOLD)
	return {
		"opening_ev": opening_ev,
		"major_ev": major_ev,
		"minor_nw_ev": minor_nw_ev,
	}


func _on_advance_month() -> void:
	if state == null:
		return
	if _time_paused:
		_show_toast("经营时间已暂停：点击顶栏【暂停】按钮恢复后再推进月度。")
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
	var entering_endless := state.is_entering_endless()
	var events: Array = TurnEngine.advance_month(state, data)
	var did_autosave: bool = _maybe_autosave()
	_sync_all_views()
	_city_view.spawn_turn_floaters(events)
	_office_view.spawn_turn_floaters(events)
	if entering_endless:
		# 只提示新纪元和待办，避免再次播放 12 月的现金动效、月报和连胜提示。
		_enqueue_turn_notices(events, _collect_new_achievement_titles())
		if not state.pending_era_event.is_empty():
			_open_ui_panel("era_event")
		elif not state.pending_npc_event.is_empty():
			_open_ui_panel("npc_event")
		else:
			_drain_notice_queue()
		return

	var has_unlock: bool = false
	var has_build: bool = false
	var has_gavel: bool = false
	var has_blockbuster: bool = false
	var has_opening_boom: bool = false
	var has_major_fanfare: bool = false
	var has_fanfare: bool = false
	var has_alert: bool = false
	var banner_ev: Dictionary = {}
	var grade_promo_ev: Dictionary = {}
	var milestone_celebrated: bool = false
	var a4_fx: Dictionary = _collect_a4_turn_effects(events)
	var opening_ev: Dictionary = a4_fx["opening_ev"] as Dictionary
	var major_a4_ev: Dictionary = a4_fx["major_ev"] as Dictionary
	var minor_nw_ev: Dictionary = a4_fx["minor_nw_ev"] as Dictionary
	for ev in events:
		var et: String = String(ev.get("type", ""))
		if et in ["landmark_opened", "building_completed"]:
			has_build = true
			if banner_ev.is_empty():
				banner_ev = ev
		elif et == "feature_unlocked":
			has_unlock = true
			if banner_ev.is_empty():
				banner_ev = ev
		elif et == "own_blockbuster":
			has_blockbuster = true
			has_fanfare = true
			if banner_ev.is_empty():
				banner_ev = ev
			_trigger_office_celebration("★ 现象级爆款 · %s ★" % String(ev.get("title", "畅销大卖")))
		elif et in ["research_completed", "milestone_reached", "era_complete", "annual_award", "endless_milestone"]:
			has_fanfare = true
			if banner_ev.is_empty():
				banner_ev = ev
			if et == "endless_milestone" and DisplayServer.get_name() != "headless":
				_record_hof_if_eligible()
		elif et == "grade_promoted":
			has_fanfare = true
			grade_promo_ev = ev as Dictionary
		elif et in ["lawsuit_alert", "spy_hit", "poach_crisis"]:
			has_gavel = true
			has_alert = true
		elif et in ["staff_left", "bankrupt"]:
			has_alert = true
		elif et == "era_quest_ready":
			# ⑤ 时代目标达成 / 里程碑（0.6s 轻量演出）：每个回合最多触发一次
			if not milestone_celebrated:
				milestone_celebrated = true
				_play_milestone_celebration(ev)
	if not major_a4_ev.is_empty():
		has_major_fanfare = true
		has_fanfare = true
		if not milestone_celebrated:
			milestone_celebrated = true
			_play_milestone_celebration(major_a4_ev)
		if banner_ev.is_empty():
			banner_ev = major_a4_ev
	if not opening_ev.is_empty():
		has_opening_boom = true
		if banner_ev.is_empty():
			banner_ev = opening_ev
	if not minor_nw_ev.is_empty() and banner_ev.is_empty():
		banner_ev = minor_nw_ev
	if _audio != null:
		var sfx_turn: String = "launch_hit" if (has_blockbuster or has_opening_boom) else ("fanfare" if has_major_fanfare else ("build" if has_build else ("spark" if has_unlock else ("fanfare" if has_fanfare else ("gavel" if has_gavel else ("alert" if has_alert else "advance"))))))
		_audio.play_sfx(sfx_turn)
	if has_blockbuster:
		_trigger_blockbuster_hitstop()
	_animate_date_flip()

	var new_ach_titles: PackedStringArray = _collect_new_achievement_titles()
	var queued_pop: bool = _enqueue_turn_notices(events, new_ach_titles)
	var gaz_prio: Dictionary = NoticeFlowController.classify_monthly_gazette_priority(state, events)
	var gazette_already_open: bool = _panels != null and _panels.visible and String(_panels.get("_current_panel")) == "monthly_gazette"
	# 单月防连弹：已有重要通知/新品上市弹窗时不再二次叠加月度商报（首月与已开启商报时仍展示）
	var should_pop_gazette: bool = gazette_already_open or (bool(gaz_prio.get("interrupt", false)) and (not queued_pop or state.turn_index <= 1))
	var queued_gazette: bool = _enqueue_monthly_gazette(1) if should_pop_gazette else false
	# 活态演出：仅对当前可见视图触发轻量飘字、现金回款弧线飞入与办公欢呼
	var sum_fx: Dictionary = state.last_month_summary
	var net_fx: int = int(sum_fx.get("month_cash_delta", sum_fx.get("net_delta", 0)))
	if net_fx != 0:
		spawn_cash_fly_chip(net_fx, _resolve_cash_fly_start())
	if net_fx > 0:
		_trigger_active_floating_gain("+%s" % ThemeFactory.fmt_compact_money(net_fx), ThemeFactory.COL_GOLD_LIGHT, "boss")
	elif net_fx < 0:
		_trigger_active_floating_gain("%s" % ThemeFactory.fmt_compact_money(net_fx), ThemeFactory.COL_RED, "boss")
	var dist_fx_amt: int = int(gaz_prio.get("dist_amount", 0))
	if dist_fx_amt > 0:
		_trigger_active_floating_gain("分销回款 +%s" % ThemeFactory.fmt_compact_money(dist_fx_amt), ThemeFactory.COL_GOLD_LIGHT, "sales")
	for ev_fx in events:
		if String((ev_fx as Dictionary).get("type", "")) == "research_completed":
			var prod_fx_nm: String = String((ev_fx as Dictionary).get("title", "自研新品"))
			_trigger_active_floating_gain("★ 新品首发 · %s" % prod_fx_nm, ThemeFactory.COL_GOLD_LIGHT, "lab")
			_trigger_office_celebration("★ 新品首发 · %s ★" % prod_fx_nm)
			break

	if state.bankrupt or state.completed_43_years:
		_notice_queue.clear()
		_open_ui_panel("ending")
		return
	if not grade_promo_ev.is_empty():
		if _city_view != null:
			_city_view.spawn_celebration_floater("★ %s ★" % String(grade_promo_ev.get("title", "企业评级晋升")), ThemeFactory.COL_GOLD)
		_pending_grade_banner = grade_promo_ev.duplicate(true)
	if not state.pending_era_event.is_empty():
		_open_ui_panel("era_event")
		return
	if not state.pending_npc_event.is_empty():
		_open_ui_panel("npc_event")
		return
	var opened_notice: bool = false
	if queued_pop or queued_gazette:
		if _panels != null and _panels.visible and String(_panels.get("_current_panel")) == "monthly_gazette":
			_panels.close_panel(true)
			# close_panel 经 panel_closed 会自动弹出队列里的新一期月报/重要通知：已弹出则不再叠「结算完成」提示条
			opened_notice = _panels.visible
		opened_notice = _drain_notice_queue() or opened_notice
		for a4_extra in [opening_ev, major_a4_ev, minor_nw_ev]:
			var a4_d: Dictionary = a4_extra as Dictionary
			if a4_d.is_empty():
				continue
			var a4_panel: String = "market" if String(a4_d.get("type", "")) == "opening_boom" else "report"
			_push_routine_toast("★ %s · %s" % [String(a4_d.get("title", "")), String(a4_d.get("text", ""))], ThemeFactory.COL_GOLD, a4_panel, 0)
			if _pending_grade_banner.is_empty():
				_pending_grade_banner = a4_d.duplicate(true)
	else:
		if not banner_ev.is_empty():
			_show_milestone_banner(String(banner_ev.get("title", "重大喜讯")), String(banner_ev.get("text", "")))
		for a4_extra in [opening_ev, major_a4_ev, minor_nw_ev]:
			var a4_d: Dictionary = a4_extra as Dictionary
			if not a4_d.is_empty() and a4_d != banner_ev:
				var a4_panel: String = "market" if String(a4_d.get("type", "")) == "opening_boom" else "report"
				_push_routine_toast("★ %s · %s" % [String(a4_d.get("title", "")), String(a4_d.get("text", ""))], ThemeFactory.COL_GOLD, a4_panel, 0)
		if not new_ach_titles.is_empty():
			_show_milestone_banner("成就解锁", "已解锁商业成就：%s" % "、".join(new_ach_titles))
			if _audio != null:
				_audio.play_sfx("unlock")

	if _panels != null and _panels.visible and not opened_notice:
		_panels.refresh()

	var sum: Dictionary = state.last_month_summary
	var net_v := Review.profit(sum)
	var settled := String(sum.get("date", state.date_string()))
	var cash_change := Review.cash_change(sum)
	if not _pending_grade_banner.is_empty() and not opened_notice and (_panels == null or not _panels.visible):
		var gp_now: Dictionary = _pending_grade_banner.duplicate(true)
		_pending_grade_banner.clear()
		_show_milestone_banner(String(gp_now.get("title", "企业评级晋升")), String(gp_now.get("text", "")))
	_check_decade_era_transition(opened_notice)
	var streak_now: int = _calc_profit_streak()
	if state.history.size() == 1 and net_v > 0:
		var opener_msg: String = "★ 首月开门红！营业净利 +%s ★" % ThemeFactory.fmt_compact_money(net_v)
		_city_view.spawn_celebration_floater(opener_msg, ThemeFactory.COL_GOLD)
		if _audio != null and not opened_notice:
			_audio.play_sfx("fanfare")
	elif streak_now >= 3 and streak_now % 3 == 0 and net_v > 0:
		var streak_msg: String = "★ 连续盈利 %d 个月 · 势如破竹 ★" % streak_now
		_city_view.spawn_celebration_floater(streak_msg, ThemeFactory.COL_GOLD)
	if not opened_notice:
		var sign_s: String = "+" if net_v >= 0 else ""
		var as_tag: String = " · 已自动存盘" if did_autosave else ""
		if not should_pop_gazette:
			var dist_s: String = (" · 分销 +%s" % ThemeFactory.fmt_compact_money(dist_fx_amt)) if dist_fx_amt > 0 else ""
			var auto_n: int = int(gaz_prio.get("auto_ops_count", 0))
			var auto_s: String = " · 托管已执行" if (dist_s.is_empty() and auto_n > 0) else ""
			var accent_c: Color = ThemeFactory.COL_GOLD if net_v >= 0 else ThemeFactory.COL_AGENCY
			var toast_txt: String = "📰 %s · 营业净利 %s%s · 现金 %s%s%s%s" % [
				settled, sign_s, ThemeFactory.fmt_compact_money(net_v), "+" if cash_change > 0 else "", ThemeFactory.fmt_compact_money(cash_change), dist_s, auto_s
			]
			_push_routine_toast(toast_txt, accent_c, "report", 5)
		else:
			_show_toast("%s 结算完成 · 营业净利 %s%s · 现金 %s%s%s" % [
				settled, sign_s, ThemeFactory.fmt_compact_money(net_v), "+" if cash_change > 0 else "", ThemeFactory.fmt_compact_money(cash_change), as_tag
			])


func _on_advance_quarter(max_months: int = 3) -> void:
	if state == null:
		return
	if _time_paused:
		_show_toast("经营时间已暂停：点击顶栏【暂停】按钮恢复后再推进季度。")
		return
	if state.is_entering_endless():
		_on_advance_month()
		return
	var stepped: int = 0
	var rev_sum: int = 0
	var cash_sum: int = 0
	var cash_start: int = state.cash
	var quarter_new_ach: PackedStringArray = PackedStringArray()
	var quarter_grade_ev: Dictionary = {}
	var quarter_opening_ev: Dictionary = {}
	var quarter_major_a4_ev: Dictionary = {}
	var quarter_minor_a4_ev: Dictionary = {}
	var quarter_high_prio: bool = false
	var quarter_dist_amt: int = 0
	var quarter_auto_ops: int = 0
	for _q in range(maxi(1, max_months)):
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
		rev_sum += Review.revenue(state.last_month_summary)
		cash_sum += Review.cash_change(state.last_month_summary)
		_city_view.spawn_turn_floaters(evs)
		_office_view.spawn_turn_floaters(evs)
		for q_ev in evs:
			if String((q_ev as Dictionary).get("type", "")) == "grade_promoted":
				quarter_grade_ev = (q_ev as Dictionary).duplicate(true)
		var q_a4: Dictionary = _collect_a4_turn_effects(evs)
		if not (q_a4["opening_ev"] as Dictionary).is_empty():
			quarter_opening_ev = (q_a4["opening_ev"] as Dictionary).duplicate(true)
		if not (q_a4["major_ev"] as Dictionary).is_empty():
			quarter_major_a4_ev = (q_a4["major_ev"] as Dictionary).duplicate(true)
		if not (q_a4["minor_nw_ev"] as Dictionary).is_empty() and quarter_minor_a4_ev.is_empty():
			quarter_minor_a4_ev = (q_a4["minor_nw_ev"] as Dictionary).duplicate(true)
		var q_ach: PackedStringArray = _collect_new_achievement_titles()
		for at_q in q_ach:
			quarter_new_ach.append(at_q)
		var q_m_prio: Dictionary = NoticeFlowController.classify_monthly_gazette_priority(state, evs)
		if bool(q_m_prio.get("interrupt", false)):
			quarter_high_prio = true
		quarter_dist_amt += int(q_m_prio.get("dist_amount", 0))
		quarter_auto_ops += int(q_m_prio.get("auto_ops_count", 0))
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
			if not quarter_grade_ev.is_empty():
				if _city_view != null:
					_city_view.spawn_celebration_floater("★ %s ★" % String(quarter_grade_ev.get("title", "企业评级晋升")), ThemeFactory.COL_GOLD)
				_pending_grade_banner = quarter_grade_ev.duplicate(true)
			if _audio != null:
				_audio.play_sfx("fanfare")
			_open_ui_panel("era_event")
			_check_decade_era_transition(true)
			return
		if not state.pending_npc_event.is_empty():
			_sync_all_views()
			if not quarter_grade_ev.is_empty():
				if _city_view != null:
					_city_view.spawn_celebration_floater("★ %s ★" % String(quarter_grade_ev.get("title", "企业评级晋升")), ThemeFactory.COL_GOLD)
				_pending_grade_banner = quarter_grade_ev.duplicate(true)
			if _audio != null:
				_audio.play_sfx("advance")
			_open_ui_panel("npc_event")
			_check_decade_era_transition(true)
			return
		if q_pop:
			_sync_all_views()
			if not quarter_grade_ev.is_empty():
				if _city_view != null:
					_city_view.spawn_celebration_floater("★ %s ★" % String(quarter_grade_ev.get("title", "企业评级晋升")), ThemeFactory.COL_GOLD)
				_pending_grade_banner = quarter_grade_ev.duplicate(true)
			_drain_notice_queue()
			_check_decade_era_transition(true)
			_show_toast("推进第 %d 月收到重要通知已暂停（当前 %s）" % [stepped, state.date_string()])
			return
		# 掌控感保底：连推途中若出现高优真决策（新品可发售/诉讼/低忠/现金告急），立即暂停交回玩家拍板
		if stepped < maxi(1, max_months):
			var hi_al: Dictionary = {}
			for al_q in MarketSim.monthly_decision_alerts(state, data):
				if String((al_q as Dictionary).get("severity", "info")) == "high":
					hi_al = al_q as Dictionary
					break
			if not hi_al.is_empty():
				_sync_all_views()
				if not quarter_grade_ev.is_empty():
					if _city_view != null:
						_city_view.spawn_celebration_floater("★ %s ★" % String(quarter_grade_ev.get("title", "企业评级晋升")), ThemeFactory.COL_GOLD)
					if _panels != null and _panels.visible:
						_pending_grade_banner = quarter_grade_ev.duplicate(true)
					else:
						_show_milestone_banner(String(quarter_grade_ev.get("title", "企业评级晋升")), String(quarter_grade_ev.get("text", "")))
				_enqueue_monthly_gazette(stepped)
				_check_decade_era_transition(true)
				_show_toast("季推在第 %d 月检测到关键决策【%s】，已暂停交回您拍板（托管策略保持生效）" % [stepped, String(hi_al.get("title", "重要决策"))])
				return
	_sync_all_views()
	_animate_date_flip()
	var got_ach: bool = _check_new_achievements() or (not quarter_new_ach.is_empty())
	var q_gazette_open: bool = _panels != null and _panels.visible and String(_panels.get("_current_panel")) == "monthly_gazette"
	var q_should_pop: bool = q_gazette_open or quarter_high_prio or got_ach
	var q_gaz: bool = _enqueue_monthly_gazette(stepped) if q_should_pop else false
	var q_net_fx: int = state.cash - cash_start
	if q_net_fx != 0:
		spawn_cash_fly_chip(q_net_fx, _resolve_cash_fly_start())
	if q_net_fx > 0:
		_trigger_active_floating_gain("+%s" % ThemeFactory.fmt_compact_money(q_net_fx), ThemeFactory.COL_GOLD_LIGHT, "boss")
	elif q_net_fx < 0:
		_trigger_active_floating_gain("%s" % ThemeFactory.fmt_compact_money(q_net_fx), ThemeFactory.COL_RED, "boss")
	if quarter_dist_amt > 0:
		_trigger_active_floating_gain("分销回款 +%s" % ThemeFactory.fmt_compact_money(quarter_dist_amt), ThemeFactory.COL_GOLD_LIGHT, "sales")
	var q_opened: bool = false
	if q_gaz:
		if _panels != null and _panels.visible and String(_panels.get("_current_panel")) == "monthly_gazette":
			_panels.close_panel(true)
			# 同 _on_advance_month：自动弹出新一期月报后不再叠「季度连推完成」提示条
			q_opened = _panels.visible
		q_opened = _drain_notice_queue() or q_opened
	var did_decade_banner: bool = _check_decade_era_transition(q_opened)
	if _panels != null and _panels.visible and not q_opened:
		_panels.refresh()
	if not quarter_major_a4_ev.is_empty():
		_play_milestone_celebration(quarter_major_a4_ev)
	var q_banner_a4: Dictionary = quarter_major_a4_ev if not quarter_major_a4_ev.is_empty() else (quarter_opening_ev if not quarter_opening_ev.is_empty() else quarter_minor_a4_ev)
	if not q_banner_a4.is_empty():
		if q_opened or (_panels != null and _panels.visible):
			var q_p_id: String = "market" if String(q_banner_a4.get("type", "")) == "opening_boom" else "report"
			_push_routine_toast("★ %s · %s" % [String(q_banner_a4.get("title", "")), String(q_banner_a4.get("text", ""))], ThemeFactory.COL_GOLD, q_p_id, 0)
			if _pending_grade_banner.is_empty():
				_pending_grade_banner = q_banner_a4.duplicate(true)
		elif quarter_grade_ev.is_empty():
			_show_milestone_banner(String(q_banner_a4.get("title", "商业新里程")), String(q_banner_a4.get("text", "")))
	if not quarter_grade_ev.is_empty():
		if _city_view != null:
			_city_view.spawn_celebration_floater("★ %s ★" % String(quarter_grade_ev.get("title", "企业评级晋升")), ThemeFactory.COL_GOLD)
		if q_opened or (_panels != null and _panels.visible):
			_pending_grade_banner = quarter_grade_ev.duplicate(true)
		else:
			_show_milestone_banner(String(quarter_grade_ev.get("title", "企业评级晋升")), String(quarter_grade_ev.get("text", "")))
			if _audio != null:
				_audio.play_sfx("fanfare")
	if not q_opened and not quarter_new_ach.is_empty():
		_show_milestone_banner("成就解锁", "已解锁商业成就：%s" % "、".join(quarter_new_ach))
		if _audio != null:
			_audio.play_sfx("unlock")
	elif _audio != null and quarter_grade_ev.is_empty():
		if not quarter_opening_ev.is_empty():
			_audio.play_sfx("launch_hit")
		elif not quarter_major_a4_ev.is_empty():
			_audio.play_sfx("fanfare")
		elif not got_ach and not did_decade_banner:
			_audio.play_sfx("advance")
	if not q_opened:
		var q_net: int = cash_sum
		var last_settled := String(state.last_month_summary.get("date", state.date_string()))
		if not q_should_pop:
			var q_dist_s: String = (" · 分销 +%s" % ThemeFactory.fmt_compact_money(quarter_dist_amt)) if quarter_dist_amt > 0 else ""
			var q_auto_s: String = " · 托管已执行" if (q_dist_s.is_empty() and quarter_auto_ops > 0) else ""
			var q_toast: String = "📰 %s 季报（连推%d月）· 现金 %s%s%s%s" % [
				last_settled, stepped, "+" if q_net >= 0 else "", ThemeFactory.fmt_compact_money(q_net), q_dist_s, q_auto_s
			]
			_push_routine_toast(q_toast, ThemeFactory.COL_GOLD if q_net >= 0 else ThemeFactory.COL_AGENCY, "report", 5)
		else:
			_show_toast("季度连推 %d 个月完成（至 %s）· 累计营收 %s · 现金 %s%s" % [
				stepped, last_settled, ThemeFactory.fmt_compact_money(rev_sum), "+" if q_net >= 0 else "", ThemeFactory.fmt_compact_money(q_net)
			])


func _play_era_transition_payload(ec: Dictionary) -> void:
	if ec.is_empty():
		return
	var to_yr: int = int(ec.get("to_year", 1993))
	var sfx_key: String = "era_shift_2014" if to_yr >= 2014 else ("era_shift_2003" if to_yr >= 2003 else "era_shift_1993")
	if _celebration != null and DisplayServer.get_name() != "headless":
		_celebration.play_era_transition(ec)
	else:
		_show_milestone_banner(String(ec.get("title", "")), String(ec.get("subtitle", "")))
		if _audio != null:
			_audio.play_sfx(sfx_key)


func _check_decade_era_transition(opened_notice: bool) -> bool:
	if state == null:
		return false
	var cur_dec_era: int = 3 if state.year >= 2014 else (2 if state.year >= 2003 else (1 if state.year >= 1993 else 0))
	if _last_announced_decade_era < 0:
		_last_announced_decade_era = cur_dec_era
		return false
	if cur_dec_era <= _last_announced_decade_era:
		return false
	_last_announced_decade_era = cur_dec_era
	var era_configs: Dictionary = {
		1: {
			"era_idx": 1,
			"from_year": 1992,
			"to_year": 1993,
			"art_key": "era_1990s",
			"title": "时代跃迁 · 1993 电脑城崛起",
			"subtitle": "中关村步入 PC 与电子卖场黄金十年：玻璃幕墙拔地而起，黄的士与商旅车流穿梭街头！",
			"highlights": [
				"街景焕新：玻璃幕墙写字楼与电子卖场霓虹招牌点亮海淀夜色",
				"竞争升级：柜位曝光向头部畅销品集中，自有精品与品牌溢价成胜负手",
				"浪潮开启：PC 普及、股份制改制与行业标准之战全面拉开大幕",
			],
		},
		2: {
			"era_idx": 2,
			"from_year": 2002,
			"to_year": 2003,
			"art_key": "era_2000s",
			"title": "时代跃迁 · 2003 移动互联时代",
			"subtitle": "海淀科创走廊全面焕新：弧形巨幕地标点亮街区，现代写字楼群与创新园区加速崛起！",
			"highlights": [
				"街景焕新：弧形巨幕地标、地铁枢纽与研发塔楼重塑中关村天际线",
				"产业洗牌：技术断崖与资本寒冬轮番来袭，敢于逆周期抄底者做大做强",
				"浪潮开启：互联网平台、电商渠道与智能手机生态席卷全国市场",
			],
		},
		3: {
			"era_idx": 3,
			"from_year": 2013,
			"to_year": 2014,
			"art_key": "era_2010s",
			"title": "时代跃迁 · 2014 智算与全球生态时代",
			"subtitle": "中关村迈入云智算与全球化未来：超塔冠顶灯带、新能源车流与低空无人机闪耀全城！",
			"highlights": [
				"街景焕新：青金冠顶地标塔楼、光伏阵与低空无人机编队刷新未来天际线",
				"新局解锁：开放【平台生态（Lv1–3）】与【全球化出海远征（2016+）】双引擎",
				"终局决战：云计算、政企信创与大模型算力生态决出时代缔造者",
			],
		},
	}
	if not era_configs.has(cur_dec_era):
		return false
	var ec: Dictionary = era_configs[cur_dec_era] as Dictionary
	if _city_view != null:
		_city_view.spawn_celebration_floater("★ %s ★" % String(ec["title"]), ThemeFactory.COL_GOLD)
	if opened_notice or (_panels != null and _panels.visible):
		# 当月已有其他弹窗占屏：挂起等待弹窗关闭后再补播，绝不丢失时代跃迁演出
		_pending_era_transition = ec.duplicate(true)
	else:
		_play_era_transition_payload(ec)
	return true


func _sync_all_views() -> void:
	if state == null:
		_apply_touch_targets()
		return
	_lbl_company.text = "创业之路"
	if _lbl_rank_badge != null:
		var rk_hud: Dictionary = RivalAiSim.company_rankings(state, data)
		var prk: int = int(rk_hud.get("player_rank", 9))
		var tot_co: int = int(rk_hud.get("total", 9))
		_lbl_rank_badge.text = "估值榜首" if prk == 1 else "估值#%d/%d" % [prk, tot_co]
		_lbl_rank_badge.tooltip_text = "企业估值 %s · 第 %d / %d 名\n在总裁看板的财富榜查看估值构成。" % [ThemeFactory.fmt_compact_money(int(rk_hud.get("player_value", 0))), prk, tot_co]
	if SHOW_CITY_PULSE and _lbl_city_pulse != null and _city_view != null:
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
	var era_full: String = state.era_label()
	var era_parts: PackedStringArray = era_full.split(" · ")
	var era_short: String = era_parts[era_parts.size() - 1] if era_parts.size() > 1 else era_full
	_lbl_era.text = "%s · %s" % [state.company_name, era_short]
	_lbl_era.tooltip_text = "%s\n创始人 %s · %s\n%s · %s" % [era_full, state.founder_name, state.protagonist_title, state.founder_talent().title, state.founder_talent().desc]
	_lbl_date.text = state.date_string()
	if _twin_city_capsule != null:
		var panel_open_tc: bool = (_panels != null and _panels.visible)
		if active_view == "city" and not _diorama_mode and not panel_open_tc:
			var vp_w_tc: float = get_viewport_rect().size.x if is_inside_tree() else 1366.0
			_twin_city_capsule.refresh(state, vp_w_tc)
		else:
			_twin_city_capsule.visible = false
	if _short_war_strip != null:
		_short_war_strip.refresh(state)
	if SHOW_TIME_STRIP:
		_refresh_command_strip()
	if SHOW_ERA_CARD:
		_refresh_era_quest_card()
	_refresh_milestone_ribbon()
	if _lbl_season_badge != null and _season_pill != null:
		var mo: int = clampi(state.month, 1, 12)
		var s_txt: String = "春" if (mo >= 3 and mo <= 5) else ("夏" if (mo >= 6 and mo <= 8) else ("秋" if (mo >= 9 and mo <= 11) else "冬"))
		var cyc_hud: Dictionary = EstateSim.macro_cycle_info(state.year, state.month)
		var cyc_code: String = String(cyc_hud.get("code", "steady"))
		var cyc_short: String = String(cyc_hud.get("short", "稳健"))
		_lbl_season_badge.text = ("%s·%s" % [s_txt, cyc_short]) if cyc_code != "steady" else s_txt
		var s_bg: Color = ThemeFactory.COL_SURFACE_ALT
		var s_bd: Color = ThemeFactory.COL_CARD_BORDER
		var s_fg: Color = ThemeFactory.COL_TEXT_SUB
		if cyc_code == "winter":
			s_bg = ThemeFactory.COL_AGENCY_SOFT
			s_bd = ThemeFactory.COL_AGENCY_BORDER
			s_fg = ThemeFactory.COL_AGENCY_DARK
		elif cyc_code == "boom":
			s_bg = ThemeFactory.COL_AMBER_SOFT
			s_bd = ThemeFactory.COL_WARNING_BORDER
			s_fg = ThemeFactory.COL_GOLD_DARK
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
		_lbl_net_delta.text = "%s%s%s/月" % ["▲ " if is_pos else "▼ ", "+" if is_pos else "", ThemeFactory.fmt_compact_money(nd)]
		_lbl_net_delta.add_theme_color_override("font_color", ThemeFactory.COL_GREEN_DARK if is_pos else ThemeFactory.COL_RED_DARK)
		if _net_delta_pill != null:
			_net_delta_pill.visible = true
			_net_delta_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(
				ThemeFactory.COL_SURFACE_RAISED if is_pos else ThemeFactory.COL_RED_SOFT,
				ThemeFactory.COL_POSITIVE_BORDER if is_pos else ThemeFactory.COL_DANGER_BORDER,
				4, 1, 5, 1
			))
	else:
		# 对照 #31 顶栏「现金 (+X/月)」：首月尚未结算时也要常驻占位，绝不空缺
		_lbl_net_delta.text = "固定 %s/月" % ThemeFactory.fmt_compact_money(TurnEngine.estimate_monthly_fixed_cost(state, data))
		_lbl_net_delta.add_theme_color_override("font_color", ThemeFactory.COL_HUD_MUTED)
		if _net_delta_pill != null:
			_net_delta_pill.visible = true
			_net_delta_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 4, 1, 5, 1))
	if _cash_cap != null:
		var rw_i: Dictionary = TurnEngine.cash_runway_info(state, data)
		var rw_st: String = String(rw_i["status"])
		_cash_cap.tooltip_text = "月固定开销约 %s（工资/房租/广宣/利息）· 现金安全垫：%s\n点击打开【总裁看板】查看详细财务报表 (R)" % [ThemeFactory.fmt_compact_money(int(rw_i["fixed_cost"])), String(rw_i["label"])]
		var cc_bg: Color = ThemeFactory.COL_RED_SOFT if rw_st == "danger" else (ThemeFactory.COL_AMBER_SOFT if rw_st == "warn" else ThemeFactory.COL_PRIMARY_SOFT)
		var cc_bd: Color = ThemeFactory.COL_DANGER_BORDER if rw_st == "danger" else (ThemeFactory.COL_WARNING_BORDER if rw_st == "warn" else ThemeFactory.COL_POSITIVE_BORDER)
		_cash_cap.add_theme_stylebox_override("panel", ThemeFactory.make_box(cc_bg, cc_bd, 8, 1, 8, 3))
	if _streak_pill != null and _lbl_streak != null:
		var cur_streak: int = _calc_profit_streak()
		var rw_p: Dictionary = TurnEngine.cash_runway_info(state, data)
		var rw_warn: bool = String(rw_p["status"]) != "safe"
		if rw_warn:
			_streak_pill.visible = not _top_hud_compact
			var is_d_rw: bool = String(rw_p["status"]) == "danger"
			_lbl_streak.text = "⚠ %s" % String(rw_p["label"])
			_lbl_streak.add_theme_color_override("font_color", ThemeFactory.COL_RED_DARK if is_d_rw else ThemeFactory.COL_AMBER_HOVER)
			_streak_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_RED_SOFT if is_d_rw else ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_DANGER_BORDER if is_d_rw else ThemeFactory.COL_WARNING_BORDER, 4, 1, 5, 1))
			_streak_pill.tooltip_text = "月固定开销约 %s，当前现金安全垫仅 %s，请注意回款与成本控制！" % [ThemeFactory.fmt_compact_money(int(rw_p["fixed_cost"])), String(rw_p["label"])]
		else:
			_streak_pill.visible = (cur_streak >= 2) and (not _top_hud_compact)
			if cur_streak >= 2:
				_lbl_streak.text = ("🔥 连盈%d月" if cur_streak >= 6 else "★ 连盈%d月") % cur_streak
				_lbl_streak.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_DARK)
				_streak_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 4, 1, 5, 1))
				_streak_pill.tooltip_text = "连续 %d 个月营业净利为正。借款、融资和合约奖金不计入连盈。" % cur_streak
				if cur_streak > _last_profit_streak and DisplayServer.get_name() != "headless":
					UiWidgets.set_center_pivot(_streak_pill)
					var stw: Tween = _streak_pill.create_tween()
					stw.tween_property(_streak_pill, "scale", Vector2(1.16, 1.16), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
					stw.tween_property(_streak_pill, "scale", Vector2.ONE, 0.16)
		_last_profit_streak = cur_streak
	_debt_wrap.visible = state.debt > 0
	_lbl_debt.text = ThemeFactory.fmt_compact_money(state.debt)
	_lbl_rep.text = ("★%s" % state.fmt_rep()) if _top_hud_ultra else (("★%s·Lv.%d" % [state.fmt_rep(), state.office_tier]) if _top_hud_compact else ("★ 声望 %s · %s" % [state.fmt_rep(), "已上市" if state.ipo_completed else "Lv.%d总部" % state.office_tier]))
	if _btn_advance_month != null:
		var est_rent: int = EstateSim.total_monthly_rent(state)
		var est_pay: int = TalentSim.total_monthly_payroll(state)
		var rd_cnt: int = state.active_projects.size()
		_btn_advance_month.tooltip_text = "推进下 1 个经营月度 (Space)\n固定支出 %s（含基础租金 %s、工资 %s 等费用及修正）· 在研 %d 项" % [
			ThemeFactory.fmt_money(TurnEngine.estimate_monthly_fixed_cost(state, data)),
			ThemeFactory.fmt_compact_money(est_rent),
			ThemeFactory.fmt_compact_money(est_pay),
			rd_cnt,
		]

	_refresh_dock_labels()
	if _dot_market != null:
		var stock_hints := MarketSim.stockout_hints(state, data)
		var has_stockout := not stock_hints.is_empty()
		var need_mkt_attn: bool = has_stockout or (not state.pending_orders.is_empty()) or state.last_store_overflow_pct > 0
		_dot_market.visible = need_mkt_attn
		if has_stockout:
			_btn_market.tooltip_text = "【断货提醒】%d 款待处理 · %s (快捷键 3)" % [stock_hints.size(), stock_hints.values()[0]]
		elif state.last_store_overflow_pct > 0:
			var gain_tip: String = String(MarketSim.store_overflow_gain_hint(state).get("text", ""))
			_btn_market.tooltip_text = ("【客流溢出 +%d%%】卖场吞吐饱和，%s！ (快捷键 3)" % [state.last_store_overflow_pct, gain_tip]) if not gain_tip.is_empty() else ("【客流溢出 +%d%%】卖场吞吐饱和，建议前往地图扩建卖场！ (快捷键 3)" % state.last_store_overflow_pct)
		elif not state.pending_orders.is_empty():
			_btn_market.tooltip_text = "有 %d 笔待履约机构大单，点击交付回款！ (快捷键 3)" % state.pending_orders.size()
		else:
			_btn_market.tooltip_text = "中关村卖场与代理签约大厅：签约时代代理产品、在售货架、广宣与招标大单 (快捷键 3)"
	if _dot_newspaper != null:
		_dot_newspaper.visible = state.newspaper_unread
	_sync_inbox_badge()
	if _dot_talent != null:
		_dot_talent.visible = state.staff.is_empty()
	_refresh_hub_pills()
	_refresh_map_filter_bar()
	_refresh_map_ad_ui()
	_refresh_autopilot_ui()
	if _audio != null:
		_audio.set_era_year(state.year)
	var rp_sig: String = "%d:%d:%d:%s" % [state.turn_index, state.office_tier, 1 if state.ipo_completed else 0, state.company_name]
	if rp_sig != _last_rich_presence_sig:
		_last_rich_presence_sig = rp_sig
		PlatformBridge.update_game_rich_presence(state, data)

	_refresh_guide_card()
	var modal_covers_city: bool = _panels != null and _panels.visible and not _panels.is_drawer_open()
	if active_view == "city" and not modal_covers_city:
		_city_3d_sync_dirty = false
		_city_view.refresh_3d_buildings()
		_city_view.queue_redraw()
	else:
		_city_3d_sync_dirty = true
	if active_view == "office":
		_office_sync_dirty = false
		_office_view.refresh_drawer()
		_office_view.queue_redraw()
	else:
		_office_sync_dirty = true
	# 所有 HUD / 引导卡 / 员工抽屉重建完成后再执行一次触控热区兜底，避免新按钮漏扫
	_apply_touch_targets()


func _refresh_dock_labels() -> void:
	var rd_open: bool = ProgressionSim.is_unlocked(state, "research")
	var fac_open: bool = ProgressionSim.is_unlocked(state, "factory")
	var riv_open: bool = ProgressionSim.is_unlocked(state, "rivalry")
	var law_open: bool = ProgressionSim.is_unlocked(state, "espionage_law")
	var stk_open: bool = StockSim.is_market_open(state)

	var dock_min_w: float = 56.0 if _compact_dock else 80.0
	for db_dock in [_btn_market, _btn_factory, _btn_research, _btn_talent, _btn_stocks, _btn_report, _btn_rivalry, _btn_global_trade, _btn_newspaper]:
		if db_dock != null:
			db_dock.custom_minimum_size.x = dock_min_w
	var mkt_lbl: String = "卖场" if (fac_open or _compact_dock) else "卖场·代理"
	_btn_market.text = "卖场(%d)" % state.pending_orders.size() if not state.pending_orders.is_empty() else mkt_lbl
	if _btn_research != null:
		_btn_research.visible = rd_open
		var rd_lbl: String = "研发" if (fac_open or _compact_dock) else "研发中心"
		_btn_research.text = "研发(%d)" % state.active_projects.size() if not state.active_projects.is_empty() else rd_lbl
	if _btn_factory != null:
		_btn_factory.visible = fac_open
		var fcap_now: int = EstateSim.total_factory_capacity(state)
		_btn_factory.text = "工厂(%d)" % state.oem_contracts.size() if (fcap_now > 0 and not state.oem_contracts.is_empty()) else "工厂"
	_btn_talent.text = ("人才(%d)" if _compact_dock else ("人才招聘(%d)" if state.year < 1988 else "传奇人才(%d)")) % state.staff.size()
	if _btn_stocks != null:
		_btn_stocks.text = ("股市" if stk_open else "信贷") if _compact_dock else ("证券股市" if stk_open else "银行信贷")
		_btn_stocks.tooltip_text = "行业联动科技股、银行信贷与敲钟 IPO" if stk_open else "中关村银行科技贷与还贷（沪深交易所 1990年12月 开市）"
	if _btn_report != null:
		_btn_report.text = "看板" if _compact_dock else "总裁看板"
		var deal := TradeContracts.active(state)
		if not deal.is_empty():
			var left: int = TradeContracts.TERM - deal.samples.size()
			_btn_report.text = ("合约%d月" if _compact_dock else "看板 · 余%d月") % left
			_btn_report.tooltip_text = "季度合约 · %s / %s，点击查看进度和经营看板" % [
				TradeContracts.amount(deal.route, TradeContracts.total(deal)), TradeContracts.amount(deal.route, deal.target)]
		else:
			_btn_report.tooltip_text = "现金流、季度合约、时代目标、企业估值与财富榜、成就 (R)"
	if _btn_rivalry != null:
		_btn_rivalry.visible = riv_open
		if _compact_dock:
			_btn_rivalry.text = "法务(%d)" % state.active_lawsuits.size() if (law_open and not state.active_lawsuits.is_empty()) else ("法务" if law_open else "商战")
		elif law_open:
			_btn_rivalry.text = "商战法务(%d)" % state.active_lawsuits.size() if not state.active_lawsuits.is_empty() else "商战法务"
		else:
			_btn_rivalry.text = "商战外交"
	if _btn_global_trade != null:
		var inc_n: int = state.trade_incidents.size()
		_btn_global_trade.text = ("全球(%d)" % inc_n if inc_n > 0 else "全球") if _compact_dock else ("全球贸易(%d)" % inc_n if inc_n > 0 else "全球贸易")
	if _dot_global_trade != null:
		_dot_global_trade.visible = (not state.trade_incidents.is_empty()) or GlobalTradeSim.has_unlockable_node(state)
	if _btn_newspaper != null:
		_btn_newspaper.text = "商报" if _compact_dock else "中关村商报"
	if _dot_rivalry != null:
		_dot_rivalry.visible = riv_open and not state.active_lawsuits.is_empty()


func _sync_inbox_badge() -> void:
	if state == null or _dot_inbox == null or _btn_inbox == null:
		return
	var unr_inb: int = state.unread_inbox_count()
	_dot_inbox.visible = unr_inb > 0
	_btn_inbox.tooltip_text = ("重要消息中心（%d 条未读 / 共 %d 条）：查看并删除挖角、跳槽与大事件记录 (快捷键 M)" % [unr_inb, state.inbox_messages.size()]) if unr_inb > 0 else ("重要消息中心（共 %d 条）：查看并删除挖角、跳槽与大事件记录 (快捷键 M)" % state.inbox_messages.size())


func _sync_celebration_baseline() -> void:
	if state == null:
		return
	_seen_ipo_celebration = state.ipo_completed
	_seen_ma_count = state.ma_deals_done
	_seen_summit_count = int(state.mission_used_turns.get("summits_hosted", 0))
	_seen_exec_map = {
		"cto": int(state.executives.get("cto", -1)),
		"coo": int(state.executives.get("coo", -1)),
		"cfo": int(state.executives.get("cfo", -1)),
	}


func _check_major_celebrations() -> void:
	if state == null or _city_view == null:
		return
	if state.ipo_completed and not _seen_ipo_celebration:
		_seen_ipo_celebration = true
		_city_view.spawn_celebration_floater("★ 敲钟上市成功 · %s ★" % state.company_name, ThemeFactory.COL_PRIMARY)
		_show_milestone_banner("敲钟上市成功！", "%s 正式登陆科创资本市场，市值与声望全面跃升！" % state.company_name)
		_trigger_office_celebration("★ 敲钟上市 · %s ★" % state.company_name)
	if state.ma_deals_done > _seen_ma_count:
		_seen_ma_count = state.ma_deals_done
		_city_view.spawn_celebration_floater("★ 战略并购圆满交割（累计 %d 家）★" % state.ma_deals_done, ThemeFactory.COL_PRIMARY)
		_show_milestone_banner("战略并购圆满交割！", "友商核心地标与传奇人才已并入 %s 版图！" % state.company_name)
		_trigger_office_celebration("★ 战略并购圆满交割 ★")
	var cur_sum: int = int(state.mission_used_turns.get("summits_hosted", 0))
	if cur_sum > _seen_summit_count:
		_seen_summit_count = cur_sum
		_city_view.spawn_celebration_floater("★ 第 %d 届行业标准峰会圆满落幕 ★" % cur_sum, ThemeFactory.COL_PRIMARY)
		_show_milestone_banner("行业标准峰会引爆全城！", "%s 确立行业技术话语权，全线研发与渠道红利生效！" % state.company_name)
		_trigger_office_celebration("★ 行业标准峰会圆满落幕 ★")
	for rk_ex in ["cto", "coo", "cfo"]:
		var cur_eid: int = int(state.executives.get(rk_ex, -1))
		var prev_eid: int = int(_seen_exec_map.get(rk_ex, -1))
		if cur_eid != prev_eid:
			_seen_exec_map[rk_ex] = cur_eid
			if cur_eid >= 0:
				var exec_nm: String = "高管"
				for sm_ex in state.staff:
					if int((sm_ex as Dictionary).get("id", -1)) == cur_eid:
						exec_nm = String((sm_ex as Dictionary).get("name", "高管"))
						break
				var role_up: String = String(rk_ex).to_upper()
				_trigger_active_floating_gain("★ 任命 %s · %s" % [role_up, exec_nm], ThemeFactory.COL_GOLD_LIGHT, "mgmt")
				_trigger_office_celebration("★ 任命 %s · %s ★" % [role_up, exec_nm])


func _refresh_guide_card() -> void:
	if state == null:
		_guide_card.visible = false
		_sync_guide_dock_highlight("")
		return
	# 「当前目标」细条会渲染在面板内部，因此必须先更新目标，再按可见性规则决定引导卡去留，
	# 否则面板开着时做完一步，目标仍停留在旧的那一步。
	var all_steps: Array = [] if state.guide_paused else GuideSteps.steps(state, data)
	var done_n := 0
	var next_step: Dictionary = {}
	for step: Dictionary in all_steps:
		if step["done"]:
			done_n += 1
		elif next_step.is_empty():
			next_step = step
	var step_num: int = 0 if next_step.is_empty() else mini(done_n + 1, all_steps.size())
	if _panels != null:
		_panels.set_guide_goal(
			String(next_step.get("label", "")),
			String(next_step.get("panel", "")),
			String(next_step.get("target_key", "")),
			step_num,
			all_steps.size(),
			String(next_step.get("hint", "")),
			String(next_step.get("why", "")),
			int(next_step.get("panel_arg", -1)),
			String(next_step.get("goto", "panel"))
		)
	if not state.guide_paused and all_steps.size() > 0:
		if _guide_last_done_n >= 0 and done_n > _guide_last_done_n and not (_panels != null and _panels.visible):
			if done_n < all_steps.size() and not next_step.is_empty():
				_show_toast("✓ 起步 %d/%d 完成 · 下一步：%s" % [done_n, all_steps.size(), String(next_step["label"])])
			elif done_n >= all_steps.size():
				_show_toast("起步 %d/%d 全部完成！点右下角「推进1月」结算首月收益" % [all_steps.size(), all_steps.size()])
		_guide_last_done_n = done_n
	_sync_advance_month_spotlight(not state.guide_paused and all_steps.size() > 0 and done_n >= all_steps.size() and state.turn_index == 0)
	_sync_guide_dock_highlight("" if next_step.is_empty() else String(next_step.get("panel", "")))
	if _panels != null and _panels.visible:
		_guide_card.visible = false
		if _toast_stack != null:
			_toast_stack.visible = false
		if _office_view != null:
			_office_view.set_guide_visible(false)
		return
	if _toast_stack != null:
		_toast_stack.visible = true
	_guide_card.visible = not next_step.is_empty()
	if _office_view != null:
		_office_view.set_guide_visible(_guide_card.visible)
	if not _guide_first_pulse_done and not next_step.is_empty():
		_guide_first_pulse_done = true
		_guide_card.pivot_offset = Vector2(220.0, 44.0)
		var ptw: Tween = create_tween()
		ptw.tween_property(_guide_card, "scale", Vector2(1.05, 1.05), 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		ptw.tween_property(_guide_card, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 折叠状态、触控模式或步骤变化时才重排，保留按钮状态与正在播放的动画。
	var content_key := [all_steps, _guide_collapsed, ThemeFactory.touch_mode_active]
	if not next_step.is_empty() and content_key == _guide_content_key and _guide_box.visible:
		return
	_guide_content_key = content_key
	for ch in _guide_box.get_children():
		_guide_box.remove_child(ch)
		ch.queue_free()
	if next_step.is_empty():
		if not state.guide_paused and (not _onboarding_done_shown or not _onboarding_done_hidden):
			_show_onboarding_done_card()
			return
		var qs: Dictionary = QuestSim.current_hud_summary(state, data)
		if qs.is_empty():
			_guide_card.visible = false
			if _office_view != null:
				_office_view.set_guide_visible(false)
			return
		_guide_box.visible = true
		if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
			_onboarding_done_card.queue_free()
			_onboarding_done_card = null
		var can_clm_q: bool = bool(qs.get("can_claim", false))
		# 2000 开局跳过本年结束的主线。不要把无法领取的任务显示成当前目标。
		var deal := TradeContracts.active(state)
		if not can_clm_q and (bool(qs.get("skipped_by_scenario", false)) or bool(qs.get("claimed", false)) or not deal.is_empty()):
			if not deal.is_empty():
				var offer: Dictionary = TradeContracts.offer(int(deal.era), String(deal.route))
				var cur_total: int = TradeContracts.total(deal)
				var target_val: int = int(deal.target)
				var deal_met: bool = cur_total >= target_val
				var months_left: int = maxi(0, TradeContracts.TERM - deal.samples.size())
				var cur_txt: String = TradeContracts.amount(String(deal.route), cur_total)
				var tgt_txt: String = TradeContracts.amount(String(deal.route), target_val)
				var deal_sb: StyleBoxFlat = _make_guide_card_box(false)
				if deal_met:
					deal_sb.border_color = ThemeFactory.COL_POSITIVE_BORDER
				_guide_card.add_theme_stylebox_override("panel", deal_sb)

				var deal_row := HBoxContainer.new()
				deal_row.add_theme_constant_override("separation", 6)
				_guide_box.add_child(deal_row)
				deal_row.add_child(UiWidgets.make_badge(
					"✓ 已达标" if deal_met else ("余%d月" % months_left),
					ThemeFactory.COL_PRIMARY_SOFT if deal_met else ThemeFactory.COL_AMBER_SOFT,
					ThemeFactory.COL_GREEN_DARK if deal_met else ThemeFactory.COL_GOLD_DARK
				))
				var deal_label := UiWidgets.make_label(String(offer.name), 13, ThemeFactory.COL_HUD_TEXT, true)
				deal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				deal_label.clip_text = true
				deal_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				deal_label.tooltip_text = "%s · %s %s / %s（剩余 %d 个月）" % [String(offer.name), String(offer.label), cur_txt, tgt_txt, months_left]
				deal_row.add_child(deal_label)
				var deals := Button.new()
				deals.text = "合约 →"
				deals.tooltip_text = "打开季度合约面板查看详情"
				deals.custom_minimum_size.y = ThemeFactory.eff_btn_height(26)
				deals.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				ThemeFactory.style_hud_button(deals, ThemeFactory.COL_PRIMARY, 6, 8, 2)
				deals.pressed.connect(func() -> void: _open_ui_panel("report", 4))
				deal_row.add_child(deals)
				deal_row.add_child(_make_guide_fold_button("展开/收起季度合约进度"))

				if not _guide_collapsed:
					var d_meta := HBoxContainer.new()
					d_meta.add_theme_constant_override("separation", 6)
					_guide_box.add_child(d_meta)
					var d_sub := UiWidgets.make_label("%s · 剩余 %d 个月" % [String(offer.label), months_left], 11, ThemeFactory.COL_TEXT_SUB, true)
					d_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					d_sub.clip_text = true
					d_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
					d_meta.add_child(d_sub)
					var d_val := UiWidgets.make_label("%s / %s" % [cur_txt, tgt_txt], 12, ThemeFactory.COL_GREEN_DARK if deal_met else ThemeFactory.COL_HUD_TEXT, true)
					d_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
					d_meta.add_child(d_val)

					var d_pb := ProgressBar.new()
					d_pb.min_value = 0.0
					d_pb.max_value = 100.0
					d_pb.value = clampf(float(cur_total) / float(maxi(1, target_val)) * 100.0, 0.0, 100.0)
					d_pb.show_percentage = false
					d_pb.custom_minimum_size = Vector2(0, 5)
					d_pb.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, Color.TRANSPARENT, 3, 0, 0, 0))
					d_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GREEN if deal_met else ThemeFactory.COL_PRIMARY, Color.TRANSPARENT, 3, 0, 0, 0))
					_guide_box.add_child(d_pb)
			else:
				_guide_card.add_theme_stylebox_override("panel", _make_guide_card_box(false))
				var detail := "%d 年开启下阶段主线，可选季度合约" % (int(qs.end_year) + 1)
				var full_detail := "下一条时代主线在 %d 年开启，可先选择季度合约。" % (int(qs.end_year) + 1)
				if qs.claimed:
					var wins := 0
					for record: Dictionary in state.contract_book.values():
						if record.era == TradeContracts.era_index(state.year) and TradeContracts.won(record):
							wins += 1
					detail = "已获「%s」 · 合约 %d/%d" % [qs.badge_title, wins, TradeContracts.ROUTES.size()]
					full_detail = "已获「%s」\n本时代季度合约  %d / %d" % [qs.badge_title, wins, TradeContracts.ROUTES.size()]
				var deal_row := HBoxContainer.new()
				deal_row.add_theme_constant_override("separation", 6)
				_guide_box.add_child(deal_row)
				deal_row.add_child(UiWidgets.make_badge(
					"✓ 已授勋" if bool(qs.get("claimed", false)) else "时代过渡",
					ThemeFactory.COL_PRIMARY_SOFT if bool(qs.get("claimed", false)) else ThemeFactory.COL_SURFACE_ALT,
					ThemeFactory.COL_GREEN_DARK if bool(qs.get("claimed", false)) else ThemeFactory.COL_TEXT_SUB
				))
				var deal_label := UiWidgets.make_label(detail, 12, ThemeFactory.COL_HUD_TEXT, true)
				deal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				deal_label.clip_text = true
				deal_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				deal_label.tooltip_text = full_detail
				deal_row.add_child(deal_label)
				var deals := Button.new()
				deals.text = "季度合约 →"
				deals.custom_minimum_size.y = ThemeFactory.eff_btn_height(26)
				deals.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				ThemeFactory.style_hud_button(deals, ThemeFactory.COL_PRIMARY, 6, 8, 2)
				deals.pressed.connect(func() -> void: _open_ui_panel("report", 4))
				deal_row.add_child(deals)
			_fit_guide_card_height()
			_guide_card.visible = true
			if _office_view != null:
				_office_view.set_guide_visible(true)
			return
		var pct_q: int = int(round(float(qs.get("best_ratio", 0.0)) * 100.0))
		_guide_card.add_theme_stylebox_override("panel", _make_guide_card_box(can_clm_q))
		var era_lbl_txt: String = String(qs.get("era_label", ""))
		var title_txt: String = String(qs.get("title", ""))
		var q_row: HBoxContainer = HBoxContainer.new()
		q_row.add_theme_constant_override("separation", 6)
		_guide_box.add_child(q_row)
		q_row.add_child(UiWidgets.make_badge(
			"★ 可领奖" if can_clm_q else ("主线 %d%%" % pct_q),
			ThemeFactory.COL_GOLD if can_clm_q else ThemeFactory.COL_PRIMARY_SOFT,
			Color.WHITE if can_clm_q else ThemeFactory.COL_GREEN_DARK
		))
		var q_lbl: Label = UiWidgets.make_label(title_txt if not title_txt.is_empty() else era_lbl_txt, 13, ThemeFactory.COL_HUD_TEXT, true)
		q_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q_lbl.clip_text = true
		q_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		q_lbl.tooltip_text = "%s · %s" % [era_lbl_txt, title_txt]
		q_row.add_child(q_lbl)
		var q_go: Button = Button.new()
		q_go.text = "★ 领取称号" if can_clm_q else "目标链 →"
		q_go.custom_minimum_size = Vector2(92, TOUCH_TARGET_PX) if ThemeFactory.touch_mode_active else Vector2(78, 26)
		q_go.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(11))
		if can_clm_q:
			ThemeFactory.style_role_button(q_go, "gold", 6)
			var q_eid_cap: String = String(qs.get("id", ""))
			q_go.pressed.connect(func() -> void:
				var cres: Dictionary = QuestSim.claim_era_reward(state, data, q_eid_cap)
				if _audio != null:
					_audio.play_sfx("fanfare" if bool(cres.get("ok", false)) else "warn")
				_sync_all_views()
				_show_milestone_banner("时代称号授勋", String(cres.get("msg", "")))
			)
		else:
			ThemeFactory.style_hud_button(q_go, ThemeFactory.COL_PRIMARY, 6, 8, 2)
			q_go.pressed.connect(func() -> void: _open_ui_panel("report", 1))
		UiWidgets.attach_button_juice(q_go)
		q_row.add_child(q_go)
		q_row.add_child(_make_guide_fold_button("展开/收起双路径时代目标说明"))
		if not _guide_collapsed:
			var meta_row: HBoxContainer = HBoxContainer.new()
			meta_row.add_theme_constant_override("separation", 6)
			_guide_box.add_child(meta_row)
			var era_sub: Label = UiWidgets.make_label(era_lbl_txt, 11, ThemeFactory.COL_TEXT_SUB, true)
			era_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			era_sub.clip_text = true
			era_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			meta_row.add_child(era_sub)
			var mode_hint: Label = UiWidgets.make_label(
				"已达成 · 点击上方领奖" if can_clm_q else "任一路径达成即通关",
				11,
				ThemeFactory.COL_GOLD_DARK if can_clm_q else ThemeFactory.COL_MUTED,
				can_clm_q
			)
			meta_row.add_child(mode_hint)

			var q_pb: ProgressBar = ProgressBar.new()
			q_pb.min_value = 0.0
			q_pb.max_value = 100.0
			q_pb.value = float(clampi(pct_q, 0, 100))
			q_pb.show_percentage = false
			q_pb.custom_minimum_size = Vector2(0, 5)
			q_pb.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, Color.TRANSPARENT, 3, 0, 0, 0))
			q_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD if can_clm_q else ThemeFactory.COL_PRIMARY, Color.TRANSPARENT, 3, 0, 0, 0))
			_guide_box.add_child(q_pb)

			var paths_q: Array = qs.get("paths", [])
			for pi_q in range(mini(2, paths_q.size())):
				var pd_q: Dictionary = paths_q[pi_q] as Dictionary
				var p_done: bool = bool(pd_q.get("done", false))
				var p_ratio: float = float(pd_q.get("ratio", 0.0))
				var p_parsed: Dictionary = _split_quest_path_label(String(pd_q.get("label", "")), pi_q)
				var p_card: PanelContainer = PanelContainer.new()
				p_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(
					ThemeFactory.COL_PRIMARY_SOFT if p_done else ThemeFactory.COL_SURFACE_RAISED,
					ThemeFactory.COL_POSITIVE_BORDER if p_done else ThemeFactory.COL_BORDER_LIGHT,
					8, 1, 9, 5
				))
				var p_vb: VBoxContainer = VBoxContainer.new()
				p_vb.add_theme_constant_override("separation", 2)
				p_card.add_child(p_vb)
				var p_top: HBoxContainer = HBoxContainer.new()
				p_top.add_theme_constant_override("separation", 6)
				p_vb.add_child(p_top)
				var tag_col: Color = ThemeFactory.COL_GREEN_DARK if p_done else (ThemeFactory.COL_AGENCY_DARK if pi_q == 0 else ThemeFactory.COL_GOLD_DARK)
				var tag_lbl: Label = UiWidgets.make_label("%s %s" % ["✓" if p_done else "●", String(p_parsed["tag"])], 12, tag_col, true)
				tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				tag_lbl.clip_text = true
				tag_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				p_top.add_child(tag_lbl)
				var prog_col: Color = ThemeFactory.COL_GREEN_DARK if p_done else (ThemeFactory.COL_AGENCY_DARK if p_ratio >= 0.6 else ThemeFactory.COL_TEXT_SUB)
				var prog_lbl: Label = UiWidgets.make_label(String(pd_q.get("progress_text", "")), 12, prog_col, p_done or p_ratio >= 0.6)
				prog_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				p_top.add_child(prog_lbl)
				var desc_txt: String = String(p_parsed["desc"])
				if not desc_txt.is_empty():
					var p_desc: Label = UiWidgets.make_label(desc_txt, 12, ThemeFactory.COL_GREEN_DARK if p_done else ThemeFactory.COL_TEXT)
					p_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					p_vb.add_child(p_desc)
				_guide_box.add_child(p_card)

			var foot_row: HBoxContainer = HBoxContainer.new()
			foot_row.add_theme_constant_override("separation", 6)
			_guide_box.add_child(foot_row)
			var sides_done_q: int = int(qs.get("sides_done", 0))
			var sides_tot_q: int = int(qs.get("sides_total", 3))
			var s_lbl: Label = UiWidgets.make_label(
				"支线 %d/%d" % [sides_done_q, sides_tot_q],
				12,
				ThemeFactory.COL_GREEN_DARK if sides_done_q >= sides_tot_q else ThemeFactory.COL_TEXT_SUB,
				sides_done_q >= sides_tot_q
			)
			foot_row.add_child(s_lbl)
			var r_lbl: Label = UiWidgets.make_label("称号「%s」" % String(qs.get("badge_title", "")), 12, ThemeFactory.COL_GOLD_DARK, true)
			r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			r_lbl.clip_text = true
			r_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			foot_row.add_child(r_lbl)
		_fit_guide_card_height()
		_guide_card.visible = true
		if _office_view != null:
			_office_view.set_guide_visible(true)
		return

	# 引导回退（退租 / 解聘后某一步重新变成未完成）：内容盒必须恢复可见，并清掉已过期的完成反馈卡，
	# 否则引导卡会显示出来却是空的、「立即前往」点不到。
	_guide_card.add_theme_stylebox_override("panel", _make_guide_card_box(false))
	_guide_box.visible = true
	if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
		_onboarding_done_card.queue_free()
		_onboarding_done_card = null

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_guide_box.add_child(row)
	row.add_child(UiWidgets.make_badge("起步 %d/4" % done_n, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK))
	var action_title := String(next_step["label"])
	if ThemeFactory.touch_mode_active:
		if next_step.target_key == "lease_site":
			action_title = "扩店或升级"
		elif next_step.target_key == "start_project":
			action_title = "研发新品"
		elif next_step.target_key == "hire_lab":
			action_title = "招研发员"
	var step_lbl: Label = UiWidgets.make_label(action_title, 12, ThemeFactory.COL_TEXT, true)
	step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step_lbl.clip_text = true
	step_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	step_lbl.tooltip_text = String(next_step["label"])
	row.add_child(step_lbl)
	var go_b: Button = Button.new()
	go_b.text = "立即前往" if ThemeFactory.touch_mode_active else "立即前往 →"
	go_b.custom_minimum_size = Vector2(94, TOUCH_TARGET_PX) if ThemeFactory.touch_mode_active else Vector2(78, 24)
	go_b.add_theme_font_size_override("font_size", 14 if ThemeFactory.touch_mode_active else 11)
	ThemeFactory.style_accent_button(go_b, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_HOVER, Color.WHITE, 6)
	UiWidgets.attach_button_juice(go_b)
	var g_mode: String = String(next_step["goto"])
	var p_open: String = String(next_step["panel"])
	var p_arg: int = int(next_step["panel_arg"])
	go_b.pressed.connect(func() -> void: _guide_goto(g_mode, p_open, p_arg))
	row.add_child(go_b)
	var skip := Button.new()
	skip.text = "看主线"
	skip.tooltip_text = "暂缓起步建议，改看时代主线。可在总裁看板恢复。"
	skip.custom_minimum_size = Vector2(60, TOUCH_TARGET_PX if ThemeFactory.touch_mode_active else 26)
	ThemeFactory.style_hud_button(skip, ThemeFactory.COL_PRIMARY, 6, 5, 2)
	skip.pressed.connect(func() -> void:
		state.guide_paused = true
		_refresh_guide_card()
		_show_toast("起步引导已暂停，可在总裁看板恢复或挑选季度合约")
	)
	row.add_child(skip)
	row.add_child(_make_guide_fold_button("展开/收起引导说明"))

	if not _guide_collapsed:
		# 4 段可视化起步路线胶囊条（已完成=鼠尾草绿 / 当前步=亮金高亮 / 待办=柔和暗灰）
		var prog_row: HBoxContainer = HBoxContainer.new()
		prog_row.add_theme_constant_override("separation", 4)
		_guide_box.add_child(prog_row)
		var next_key_s: String = String(next_step.get("key", ""))
		for si in range(all_steps.size()):
			var st_i: Dictionary = all_steps[si] as Dictionary
			var st_done: bool = bool(st_i.get("done", false))
			var st_cur: bool = (not st_done and String(st_i.get("key", "")) == next_key_s)
			var seg_bg: Color = ThemeFactory.COL_PRIMARY_SOFT if st_done else (ThemeFactory.COL_AMBER_SOFT if st_cur else ThemeFactory.COL_SURFACE_ALT)
			var seg_bd: Color = ThemeFactory.COL_POSITIVE_BORDER if st_done else (ThemeFactory.COL_WARNING_BORDER if st_cur else ThemeFactory.COL_CARD_BORDER)
			var seg_fg: Color = ThemeFactory.COL_GREEN_DARK if st_done else (ThemeFactory.COL_GOLD_DARK if st_cur else ThemeFactory.COL_MUTED)
			var seg_pc: PanelContainer = PanelContainer.new()
			seg_pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			seg_pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(seg_bg, seg_bd, 4, 1, 5, 1))
			var seg_pre: String = "✓ " if st_done else ("▸ %d." % (si + 1) if st_cur else "%d." % (si + 1))
			var seg_l: Label = UiWidgets.make_label("%s%s" % [seg_pre, String(st_i.get("short_title", ""))], 10, seg_fg, st_cur or st_done)
			seg_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			seg_pc.add_child(seg_l)
			prog_row.add_child(seg_pc)

		if next_key_s == "hire" and state.challenge_mode != "pure_rd" and state.agencies.is_empty():
			var routes := HBoxContainer.new()
			_guide_box.add_child(routes)
			var agency := Button.new()
			agency.text = "先签代理 →"
			agency.custom_minimum_size.y = ThemeFactory.eff_btn_height(28)
			ThemeFactory.style_ghost_button(agency, ThemeFactory.COL_PRIMARY, 6)
			agency.pressed.connect(func() -> void: _guide_goto("panel", "market", 2))
			routes.add_child(agency)
			routes.add_child(UiWidgets.make_label("当月到货 · 先预留进货款和授权费", 11, ThemeFactory.COL_TEXT))
		var why_lbl: Label = UiWidgets.make_label(String(next_step["why"]), 11, ThemeFactory.COL_TEXT)
		why_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		why_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_guide_box.add_child(why_lbl)
		var then_lbl: Label = UiWidgets.make_label(String(next_step["then"]) if state.last_month_summary.is_empty() else "固定支出 %s/月 · %s" % [ThemeFactory.fmt_compact_money(TurnEngine.estimate_monthly_fixed_cost(state, data)), String(next_step["then"])], 11, ThemeFactory.COL_PRIMARY)
		then_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		then_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_guide_box.add_child(then_lbl)
	_fit_guide_card_height()


func _make_guide_fold_button(tip: String) -> Button:
	var b_fold: Button = Button.new()
	b_fold.text = "▾" if _guide_collapsed else "▴"
	b_fold.tooltip_text = tip
	b_fold.custom_minimum_size = Vector2.ONE * TOUCH_TARGET_PX if ThemeFactory.touch_mode_active else Vector2(26, 26)
	ThemeFactory.style_hud_button(b_fold, ThemeFactory.COL_PRIMARY, 6, 4, 2)
	b_fold.pressed.connect(func() -> void:
		_guide_collapsed = not _guide_collapsed
		_refresh_guide_card()
	)
	return b_fold


func _fit_guide_card_height() -> void:
	if _guide_card != null:
		_guide_card.size.y = 0.0
	if _guide_wrap != null:
		_guide_wrap.offset_bottom = _guide_wrap.offset_top
		_guide_wrap.queue_sort()


func _make_guide_card_box(gold_accent: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = ThemeFactory.make_hud_island_box(gold_accent, 12, 12, 6, 10)
	sb.bg_color.a = 0.96
	return sb


func _split_quest_path_label(raw_label: String, idx: int) -> Dictionary:
	var letter: String = "A" if idx == 0 else "B"
	var tag: String = "路线%s" % letter
	var desc: String = raw_label.strip_edges()
	var sep_pos: int = desc.find("：")
	if sep_pos < 0:
		sep_pos = desc.find(":")
	if sep_pos > 0:
		var head: String = desc.substr(0, sep_pos).strip_edges()
		desc = desc.substr(sep_pos + 1).strip_edges()
		var lp: int = head.find("（")
		var rp: int = head.find("）")
		if lp >= 0 and rp > lp + 1:
			tag = "路线%s · %s" % [letter, head.substr(lp + 1, rp - lp - 1).strip_edges()]
		elif not head.is_empty():
			tag = head
	return {"tag": tag, "desc": desc}


func _guide_goto(goto_mode: String, panel_id: String, panel_arg: int) -> void:
	if panel_id == "market" and panel_arg == 0:
		MarketShelfView.reset_view_state()
	if goto_mode == "map":
		if _panels != null:
			_panels.request_map_for_role("store", true)
		return
	_open_ui_panel(panel_id, panel_arg)


func _sync_advance_month_spotlight(active: bool) -> void:
	if _btn_advance_month == null or not is_instance_valid(_btn_advance_month):
		return
	if not active:
		if _adv_guide_tw != null and _adv_guide_tw.is_valid():
			_adv_guide_tw.kill()
		_adv_guide_tw = null
		_btn_advance_month.scale = Vector2.ONE
		return
	if _adv_guide_tw != null and _adv_guide_tw.is_valid():
		return
	if DisplayServer.get_name() == "headless":
		return
	UiWidgets.set_center_pivot(_btn_advance_month)
	_adv_guide_tw = _btn_advance_month.create_tween().set_loops()
	_adv_guide_tw.tween_property(_btn_advance_month, "scale", Vector2(1.06, 1.06), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_adv_guide_tw.tween_property(_btn_advance_month, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _sync_guide_dock_highlight(target_panel: String) -> void:
	# 底部导航坞同步高亮当前引导对应的入口按钮，帮助新手建立「功能入口在哪」的空间记忆
	var mapped: String = target_panel if target_panel in ["talent", "market", "research"] else ""
	if mapped == _guide_highlighted_dock_panel:
		return
	var dock_map: Dictionary = {
		"talent": _btn_talent,
		"market": _btn_market,
		"research": _btn_research,
	}
	if not _guide_highlighted_dock_panel.is_empty():
		var prev_b: Button = dock_map.get(_guide_highlighted_dock_panel, null) as Button
		if prev_b != null and is_instance_valid(prev_b):
			ThemeFactory.style_hud_button(prev_b, ThemeFactory.COL_PRIMARY, 6, 8, 5)
	_guide_highlighted_dock_panel = mapped
	if not mapped.is_empty():
		var cur_b: Button = dock_map.get(mapped, null) as Button
		if cur_b != null and is_instance_valid(cur_b):
			ThemeFactory.style_hud_button(cur_b, ThemeFactory.COL_GOLD, 6, 8, 5)


func _show_onboarding_done_card() -> void:
	# 4 步全部完成后的一次性反馈：确认起步完成、引导推进首月闭环并预告下一个时代事件弹窗
	if _onboarding_done_shown:
		# 已经显示过：展示窗口内的刷新不该把反馈卡重新藏回去；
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
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var empty_sb: StyleBoxEmpty = StyleBoxEmpty.new()
	empty_sb.content_margin_left = 4
	empty_sb.content_margin_right = 4
	empty_sb.content_margin_top = 3
	empty_sb.content_margin_bottom = 3
	box.add_theme_stylebox_override("panel", empty_sb)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	box.add_child(vb)
	var hdr_h: HBoxContainer = HBoxContainer.new()
	hdr_h.add_theme_constant_override("separation", 6)
	vb.add_child(hdr_h)
	var done_t: Label = UiWidgets.make_label("✓ 起步完成 · 核心经营闭环已打通", 12, ThemeFactory.COL_GREEN_DARK, true)
	done_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_h.add_child(done_t)
	var b_adv_now: Button = Button.new()
	var adv_btn_lbl: String = "推进首月 →" if state.turn_index == 0 else "推进下月 →"
	b_adv_now.text = adv_btn_lbl
	b_adv_now.tooltip_text = "立即结算本月经营并进入下一月（等同点击右下角「推进1月」或按 Space）"
	b_adv_now.custom_minimum_size = Vector2(78, 26)
	b_adv_now.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(11))
	b_adv_now.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_GOLD, ThemeFactory.COL_GOLD_DARK, 6, 1, 8, 2))
	b_adv_now.add_theme_stylebox_override("hover", ThemeFactory.make_box(ThemeFactory.COL_GOLD.lightened(0.08), ThemeFactory.COL_GOLD_DARK, 6, 1, 8, 2))
	b_adv_now.add_theme_color_override("font_color", ThemeFactory.COL_BRAND_NAVY)
	b_adv_now.add_theme_color_override("font_hover_color", ThemeFactory.COL_BRAND_NAVY)
	UiWidgets.attach_button_juice(b_adv_now)
	b_adv_now.pressed.connect(func() -> void:
		_hide_done_card_if_still_done()
		_on_advance_month()
	)
	hdr_h.add_child(b_adv_now)
	var b_close_d: Button = Button.new()
	b_close_d.text = "×"
	b_close_d.tooltip_text = "收起完成提示并进入时代主线"
	b_close_d.custom_minimum_size = Vector2(26, 26)
	ThemeFactory.style_close_brass_button(b_close_d)
	b_close_d.pressed.connect(_hide_done_card_if_still_done)
	hdr_h.add_child(b_close_d)
	var adv_ref_lbl: String = "推进首月" if state.turn_index == 0 else "推进下月"
	var hint_s: String = ("点击「%s」或右下角「推进1月」结算本月；1984 年 4 月会有一次时代事件弹窗，需要你二选一。" % adv_ref_lbl) if (state.year == 1984 and state.month < 4) else ("点击「%s」或右下角「推进1月」推进经营；后续各年代将陆续触发时代事件弹窗，把握风口抉择。" % adv_ref_lbl)
	var hint: Label = UiWidgets.make_label(hint_s, 11, ThemeFactory.COL_TEXT_SUB)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(hint)
	# 完成反馈卡挂在引导卡上而不是引导内容盒里：引导内容每次刷新都会重建，
	# 挂进去会被一起清掉，反馈卡就一闪而过。
	_guide_card.add_child(box)
	_onboarding_done_card = box
	_guide_box.visible = false
	_guide_card.visible = true
	if _office_view != null:
		_office_view.set_guide_visible(true)
	# 持续呼吸高光由 _sync_advance_month_spotlight 统一接管（防止与一次性 tween 互相打架）
	_sync_advance_month_spotlight(state.turn_index == 0 and not state.guide_paused)
	if _done_card_tween != null and _done_card_tween.is_valid():
		_done_card_tween.kill()
	_done_card_tween = create_tween()
	_done_card_tween.tween_interval(6.0)
	_done_card_tween.tween_callback(_hide_done_card_if_still_done)


func _hide_done_card_if_still_done() -> void:
	# 完成反馈卡的 3 秒窗口到点：若仍为「4 步全部完成」，释放完成卡并无缝接力至当前时代主线。
	# 若这期间发生了引导回退（退租 / 解聘），引导卡必须留着，否则「立即前往」又点不到。
	if _done_card_tween != null and _done_card_tween.is_valid():
		_done_card_tween.kill()
	_done_card_tween = null
	_onboarding_done_hidden = true
	if _onboarding_done_card != null and is_instance_valid(_onboarding_done_card):
		_onboarding_done_card.queue_free()
		_onboarding_done_card = null
	if state != null and GuideSteps.next_step(state, data).is_empty():
		_refresh_guide_card()
