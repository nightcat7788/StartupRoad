class_name IntroScrollOverlay
extends Control

# 开场横向全景历史长卷（1984-2026 四十三载科技创业编年）
signal finished()

const TOTAL_DURATION: float = 20.0

const CHAPTERS: Array = [
	{
		"era": "1984 — 1989",
		"title": "电子一条街晨曦",
		"body": "海淀白颐路畔，中科院大院外。几张办公桌、几台微机，一群怀揣理想的创业者推开了中国信息技术时代的第一扇门。",
		"year": 1984,
	},
	{
		"era": "1990 — 1999",
		"title": "汉卡、软件与奔雷浪潮",
		"body": "从中文文字处理、杀毒工具到兼容机与电子卖场，中关村掀起国产软硬件创业狂潮，三十余家劲旅在此群雄逐鹿。",
		"year": 1994,
	},
	{
		"era": "2000 — 2013",
		"title": "互联网与移动互联纪元",
		"body": "宽带门户、在线网游与智能手机接踵而至，银杏大道两旁玻璃幕墙科技大厦拔地而起，资本与技术重塑产业格局。",
		"year": 2005,
	},
	{
		"era": "2014 — 2026",
		"title": "大模型与智能算力科学城",
		"body": "四十三载风雨兼程。此刻，时间拨回 1984 年 1 月——请写下你的公司名字，踏上属于你的创业之路！",
		"year": 2022,
	},
]

var _scroll_tex: TextureRect = null
var _era_badge: Label = null
var _chap_title: Label = null
var _chap_body: Label = null
var _prog_bar: ProgressBar = null
var _step_btns: Array = []

var _elapsed: float = 0.0
var _active: bool = false
var _last_chap: int = -1
var _audio_ref: AudioSynth = null
var _restore_era_explicit: bool = false
var restore_era_year: int = 1984:
	set(v):
		restore_era_year = v
		_restore_era_explicit = true


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_build_ui()


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#0B1220")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 宽幅横向运镜全景长卷
	_scroll_tex = TextureRect.new()
	_scroll_tex.texture = ThemeFactory.get_intro_scroll_tex()
	_scroll_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scroll_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_scroll_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scroll_tex)

	# 上下影院柔暗渐晕遮幅（突出顶部徽标与底部字幕可读性）
	var top_bar: ColorRect = ColorRect.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.offset_bottom = 86
	top_bar.color = Color(0.05, 0.09, 0.16, 0.72)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_bar)

	var bot_bar: ColorRect = ColorRect.new()
	bot_bar.anchor_left = 0.0
	bot_bar.anchor_right = 1.0
	bot_bar.anchor_top = 1.0
	bot_bar.anchor_bottom = 1.0
	bot_bar.offset_top = -224
	bot_bar.color = Color(0.05, 0.09, 0.16, 0.78)
	bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_bar)

	# 顶部典藏抬头
	var top_m: MarginContainer = MarginContainer.new()
	top_m.anchor_left = 0.0
	top_m.anchor_right = 1.0
	top_m.anchor_top = 0.0
	top_m.offset_bottom = 86
	top_m.add_theme_constant_override("margin_left", 32)
	top_m.add_theme_constant_override("margin_right", 32)
	top_m.add_theme_constant_override("margin_top", 18)
	add_child(top_m)

	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 14)
	top_m.add_child(thb)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 2)
	thb.add_child(title_v)
	title_v.add_child(UiWidgets.make_label("创业之路 · 1984—2026 四十三载科技创业长卷", 22, Color.WHITE, true))
	title_v.add_child(UiWidgets.make_label("全景时代画卷与自适应编年配乐 · 见证四代信息产业浪潮", 12, Color("#CBD5E1")))

	var b_skip_top: Button = Button.new()
	b_skip_top.text = "跳过开场 (Esc)"
	b_skip_top.custom_minimum_size = Vector2(138, 36)
	ThemeFactory.style_accent_button(b_skip_top, Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.28), Color.WHITE, 10)
	b_skip_top.pressed.connect(_finish)
	thb.add_child(b_skip_top)

	# 底部叙事玻璃卡
	var bot_m: MarginContainer = MarginContainer.new()
	bot_m.anchor_left = 0.0
	bot_m.anchor_right = 1.0
	bot_m.anchor_top = 1.0
	bot_m.anchor_bottom = 1.0
	bot_m.offset_top = -212
	bot_m.offset_bottom = -18
	bot_m.add_theme_constant_override("margin_left", 42)
	bot_m.add_theme_constant_override("margin_right", 42)
	add_child(bot_m)

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.067, 0.114, 0.200, 0.93), ThemeFactory.COL_HUD_GOLD_BORDER, 18, 2, 24, 16, 18))
	bot_m.add_child(card)

	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	var ch_row: HBoxContainer = HBoxContainer.new()
	ch_row.add_theme_constant_override("separation", 12)
	cv.add_child(ch_row)

	var badge_pc: PanelContainer = PanelContainer.new()
	badge_pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.85, 0.61, 0.17, 0.22), ThemeFactory.COL_GOLD_LIGHT, 10, 1, 12, 4))
	ch_row.add_child(badge_pc)
	_era_badge = UiWidgets.make_label("1984 — 1989", 13, ThemeFactory.COL_GOLD_LIGHT, true)
	badge_pc.add_child(_era_badge)

	_chap_title = UiWidgets.make_label("电子一条街晨曦", 20, Color("#F8FAFC"), true)
	_chap_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_row.add_child(_chap_title)

	# 4 个时代章节快捷跳转胶囊
	_step_btns.clear()
	for i in range(CHAPTERS.size()):
		var sb: Button = Button.new()
		sb.text = String(CHAPTERS[i]["era"]).left(4)
		sb.custom_minimum_size = Vector2(56, 28)
		var idx_cap: int = i
		sb.pressed.connect(func() -> void: jump_to_progress(float(idx_cap) / float(CHAPTERS.size()) + 0.02))
		ch_row.add_child(sb)
		_step_btns.append(sb)

	_chap_body = UiWidgets.make_label("", 15, Color("#E2E8F0"))
	_chap_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chap_body.custom_minimum_size = Vector2(0, 44)
	cv.add_child(_chap_body)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	cv.add_child(foot)

	_prog_bar = ProgressBar.new()
	_prog_bar.max_value = 100.0
	_prog_bar.value = 0.0
	_prog_bar.show_percentage = false
	_prog_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prog_bar.custom_minimum_size = Vector2(0, 8)
	_prog_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pb_bg: StyleBoxFlat = StyleBoxFlat.new()
	pb_bg.bg_color = Color(1, 1, 1, 0.14)
	pb_bg.set_corner_radius_all(4)
	_prog_bar.add_theme_stylebox_override("background", pb_bg)
	_prog_bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD_LIGHT, Color(0, 0, 0, 0), 4, 0, 0, 0))
	foot.add_child(_prog_bar)

	var b_enter: Button = UiWidgets.make_icon_button("踏入 1984 选人界面", "advance", 196)
	b_enter.custom_minimum_size = Vector2(196, 38)
	ThemeFactory.style_accent_button(b_enter, ThemeFactory.COL_GOLD, ThemeFactory.COL_GOLD_LIGHT, Color("#0F172A"), 10)
	b_enter.pressed.connect(_finish)
	foot.add_child(b_enter)


func start_playback(audio_ref: AudioSynth = null, p_restore_year: int = -1) -> void:
	_audio_ref = audio_ref
	if p_restore_year > 0:
		restore_era_year = p_restore_year
	elif not _restore_era_explicit and _audio_ref != null:
		match String(_audio_ref.current_era):
			"2020s":
				restore_era_year = 2020
			"2000s":
				restore_era_year = 2005
			"1990s":
				restore_era_year = 1994
			_:
				restore_era_year = 1984
		_restore_era_explicit = false
	_elapsed = 0.0
	_last_chap = -1
	_active = true
	visible = true
	_sync_layout(0.0)
	UiWidgets.animate_fade_in(self)


func jump_to_progress(p: float) -> void:
	var clamped: float = clampf(p, 0.0, 1.0)
	_elapsed = clamped * TOTAL_DURATION
	_sync_layout(clamped)


func _process(delta: float) -> void:
	if not _active or not visible:
		return
	if _elapsed >= TOTAL_DURATION:
		return
	_elapsed = minf(TOTAL_DURATION, _elapsed + delta)
	_sync_layout(_elapsed / TOTAL_DURATION)


func _sync_layout(progress: float) -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(1366.0, 820.0)
	position = Vector2.ZERO
	size = vp

	# 让 16:9 高清长卷等比放大至 1.48x 宽幅，实现平滑无裁切变形的电影级横摇运镜
	var img_h: float = vp.y * 1.18
	var img_w: float = maxf(vp.x * 1.46, img_h * (1376.0 / 768.0))
	var max_pan: float = maxf(0.0, img_w - vp.x)
	var ease_p: float = clampf(progress, 0.0, 1.0)
	_scroll_tex.size = Vector2(img_w, img_h)
	_scroll_tex.position = Vector2(-max_pan * ease_p, -(img_h - vp.y) * 0.42)

	_prog_bar.value = ease_p * 100.0
	var chap_idx: int = clampi(int(floor(ease_p * float(CHAPTERS.size()))), 0, CHAPTERS.size() - 1)
	if chap_idx != _last_chap:
		_last_chap = chap_idx
		var ch: Dictionary = CHAPTERS[chap_idx]
		_era_badge.text = String(ch["era"])
		_chap_title.text = String(ch["title"])
		_chap_body.text = String(ch["body"])
		if _audio_ref != null:
			_audio_ref.set_era_year(int(ch["year"]))
		for i in range(_step_btns.size()):
			var sb: Button = _step_btns[i]
			if i == chap_idx:
				ThemeFactory.style_accent_button(sb, ThemeFactory.COL_GOLD, ThemeFactory.COL_GOLD_LIGHT, Color("#0F172A"), 8)
			else:
				ThemeFactory.style_accent_button(sb, Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.22), Color("#CBD5E1"), 8)


func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var next_chap: int = _last_chap + 1
		if next_chap < CHAPTERS.size():
			jump_to_progress(float(next_chap) / float(CHAPTERS.size()) + 0.02)
		else:
			_finish()
		accept_event()


func _input(event: InputEvent) -> void:
	if not _active or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
			_finish()
			get_viewport().set_input_as_handled()


func _finish() -> void:
	if not _active:
		return
	_active = false
	visible = false
	if _audio_ref != null:
		_audio_ref.set_era_year(restore_era_year)
	_restore_era_explicit = false
	finished.emit()
