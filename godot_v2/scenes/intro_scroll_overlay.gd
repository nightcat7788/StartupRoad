class_name IntroScrollOverlay
extends Control

# v3.1 启动后 10 秒紧凑电影级预告片（1984—2026 四代中关村科技浪潮）
# 4 幕超清 16:9 Opt1 浅瓷 3D 微缩时代画 + 双缓冲 60fps 推拉摇移运镜 + 柔和光切叠化 + 品牌收尾卡；
# 保留全部点击推进、章节跳转、Esc/Space/Enter 退出与时代 BGM 恢复语义。
signal finished()

const TOTAL_DURATION: float = 10.0
const TITLE_DURATION: float = 1.15
const SEEK_DURATION: float = 0.40
const CROSSFADE_DURATION: float = 0.42
const EXIT_FADE: float = 0.42

const ERA_ART_PATHS: Array = [
	"res://assets/art/intro_era_1.png",
	"res://assets/art/intro_era_2.png",
	"res://assets/art/intro_era_3.png",
	"res://assets/art/intro_era_4.png",
]

# 每幕差异化电影运镜：[起始缩放, 结束缩放, 起始X偏移px, 结束X偏移px, 起始Y偏移px, 结束Y偏移px]
const ERA_CAM_MOTION: Array = [
	[1.04, 1.13, -18.0, 18.0, 8.0, -6.0],
	[1.14, 1.05, 16.0, -14.0, -8.0, 6.0],
	[1.05, 1.14, -16.0, 16.0, 10.0, -8.0],
	[1.06, 1.16, 12.0, -10.0, 12.0, -12.0],
]

const IntroAtmosphere = preload("res://scenes/intro_atmosphere.gd")

const CHAPTERS: Array = [
	{
		"era": "1984 — 1989",
		"title": "电子一条街晨曦",
		"stage": "1984 启蒙",
		"body": "红砖院所与白颐路微机门市亮起第一盏灯，中国信息产业的火种自此点燃。",
		"year": 1984,
	},
	{
		"era": "1990 — 1999",
		"title": "汉卡与电脑城浪潮",
		"stage": "1994 立牌",
		"body": "银杏大道车水马龙，自主软硬件与电子大卖场崛起，三十余家劲旅同台角逐。",
		"year": 1994,
	},
	{
		"era": "2000 — 2013",
		"title": "互联网与移动互联纪元",
		"stage": "2005 互联",
		"body": "玻璃幕墙双子塔与空中连廊拔地而起，门户、移动终端与资本浪潮重塑格局。",
		"year": 2005,
	},
	{
		"era": "2014 — 2026",
		"title": "大模型与未来智算科学城",
		"stage": "2024 智算",
		"body": "四十三载跨越四代浪潮。此刻时钟拨回 1984——写下你的字号，启航创业之路！",
		"year": 2022,
	},
]

var _stage_a: TextureRect = null
var _stage_b: TextureRect = null
var _use_a_as_front: bool = true
var _flash_rect: ColorRect = null
var _atmo: IntroAtmosphere = null
var _era_textures: Array = []

var _era_badge: Label = null
var _chap_title: Label = null
var _chap_body: Label = null
var _prog_bar: ProgressBar = null
var _step_btns: Array = []
var _enter_btn: Button = null
var _title_backdrop: ColorRect = null
var _title_card: Control = null
var _outro_badge: PanelContainer = null
var _top_controls: MarginContainer
var _bottom_controls: MarginContainer

var _elapsed: float = 0.0
var _active: bool = false
var _last_chap: int = -1
var _shown_chap: int = -1
var _audio_ref: AudioSynth = null
var _restore_era_explicit: bool = false
var restore_era_year: int = 1984:
	set(v):
		restore_era_year = v
		_restore_era_explicit = true

# "idle" / "title" / "scroll" / "exiting"
var _phase: String = "idle"
var _vp: Vector2 = Vector2(1366.0, 820.0)
var _seek_active: bool = false
var _seek_from: float = 0.0
var _seek_to: float = 0.0
var _seek_t: float = 0.0
var _title_tween: Tween = null
var _outro_tween: Tween = null
var _chap_tween: Tween = null
var _xfade_tween: Tween = null
var _exit_tween: Tween = null
var _pulse_tween: Tween = null
var _outro_shown: bool = false


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_build_ui()


func apply_safe_area(pad: Vector4) -> void:
	for row in [_top_controls, _bottom_controls]:
		row.offset_left = pad.x
		row.offset_right = -pad.z
	_top_controls.offset_top = pad.y
	_top_controls.offset_bottom = 72 + pad.y
	_bottom_controls.offset_top = -152 - pad.w
	_bottom_controls.offset_bottom = -16 - pad.w
	_outro_badge.offset_top = 92 + pad.y
	_outro_badge.offset_bottom = 160 + pad.y


func _build_ui() -> void:
	# 首个 ColorRect 保持 MOUSE_FILTER_IGNORE，确保全屏点击均可直达 _gui_input 推进章节
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.87, 0.91, 0.93, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 双缓冲 16:9 高清时代舞台层：支持 60fps 独立推拉摇移与无黑帧交叉叠化
	_stage_a = _make_stage_rect()
	add_child(_stage_a)
	_stage_b = _make_stage_rect()
	_stage_b.modulate.a = 0.0
	add_child(_stage_b)

	# 切镜柔和晴空光闪层（电影预告片高光衔接）
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(0.98, 0.99, 1.0, 1.0)
	_flash_rect.modulate.a = 0.0
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	# 氛围粒子层（时代微光 + 银杏落叶）
	_atmo = IntroAtmosphere.new()
	_atmo.setup(CHAPTERS.size())
	add_child(_atmo)

	# 顶部与底部极简冷调电影暗角渐晕（把 84% 以上净空留给 3D 微缩时代大片）
	add_child(_make_vgradient(0.42, 0.0, 96.0, false))
	add_child(_make_vgradient(0.0, 0.56, 210.0, true))

	# 顶部极简 Opt1 浅瓷磨砂顶标 + 跳过按钮
	var top_m: MarginContainer = MarginContainer.new()
	_top_controls = top_m
	top_m.anchor_left = 0.0
	top_m.anchor_right = 1.0
	top_m.anchor_top = 0.0
	top_m.offset_bottom = 72
	top_m.add_theme_constant_override("margin_left", 32)
	top_m.add_theme_constant_override("margin_right", 32)
	top_m.add_theme_constant_override("margin_top", 14)
	add_child(top_m)

	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 12)
	top_m.add_child(thb)

	var plaque: PanelContainer = PanelContainer.new()
	var top_sb: StyleBoxFlat = ThemeFactory.make_box(Color(0.96, 0.98, 0.99, 0.90), ThemeFactory.COL_CARD_BORDER, 12, 1, 16, 7, 8)
	plaque.add_theme_stylebox_override("panel", top_sb)
	thb.add_child(plaque)
	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.add_theme_constant_override("separation", 1)
	plaque.add_child(title_v)
	title_v.add_child(UiWidgets.make_label("中关村四十三载创业史画卷", 17, ThemeFactory.COL_BRAND_NAVY, true))
	title_v.add_child(UiWidgets.make_label("1984 — 2026 · 四代硬科技浪潮预告片", 11, ThemeFactory.COL_TEXT_SUB))

	var top_sp: Control = Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thb.add_child(top_sp)

	var b_skip_top: Button = Button.new()
	b_skip_top.text = "跳过开场" if ThemeFactory.touch_mode_active else "跳过开场 (Esc)"
	b_skip_top.custom_minimum_size = Vector2(128, 34)
	b_skip_top.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemeFactory.style_ghost_button(b_skip_top, ThemeFactory.COL_AGENCY, 9)
	b_skip_top.pressed.connect(_finish_animated)
	thb.add_child(b_skip_top)

	# 第 4 幕片尾品牌收尾浮标（柔和浮现，收束预告片）
	_outro_badge = PanelContainer.new()
	_outro_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outro_badge.anchor_left = 0.5
	_outro_badge.anchor_right = 0.5
	_outro_badge.anchor_top = 0.0
	_outro_badge.anchor_bottom = 0.0
	_outro_badge.offset_left = -210
	_outro_badge.offset_right = 210
	_outro_badge.offset_top = 92
	_outro_badge.offset_bottom = 160
	_outro_badge.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(0.96, 0.98, 0.99, 0.94), ThemeFactory.COL_GOLD, 14, 2, 22, 10, 12))
	_outro_badge.visible = false
	add_child(_outro_badge)
	var ov: VBoxContainer = VBoxContainer.new()
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_theme_constant_override("separation", 2)
	_outro_badge.add_child(ov)
	var ot1: Label = UiWidgets.make_label("创 业 之 路 · STARTUP ROAD", 18, ThemeFactory.COL_BRAND_NAVY, true)
	ot1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(ot1)
	var ot2: Label = UiWidgets.make_label("1984 — 2026 · 属于你的科技帝国即将启航", 11, ThemeFactory.COL_GOLD, true)
	ot2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(ot2)

	# 底部紧凑 Opt1 浅瓷磨砂电影预告字幕条
	var bot_m: MarginContainer = MarginContainer.new()
	_bottom_controls = bot_m
	bot_m.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bot_m.anchor_left = 0.0
	bot_m.anchor_right = 1.0
	bot_m.anchor_top = 1.0
	bot_m.anchor_bottom = 1.0
	bot_m.offset_top = -152
	bot_m.offset_bottom = -16
	bot_m.add_theme_constant_override("margin_left", 36)
	bot_m.add_theme_constant_override("margin_right", 36)
	add_child(bot_m)

	var card: PanelContainer = PanelContainer.new()
	var card_sb: StyleBoxFlat = ThemeFactory.make_box(Color(0.96, 0.98, 0.99, 0.93), ThemeFactory.COL_CARD_BORDER, 14, 1, 20, 12, 14)
	card_sb.border_width_top = 2
	card_sb.border_color = ThemeFactory.COL_GOLD
	card.add_theme_stylebox_override("panel", card_sb)
	bot_m.add_child(card)

	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 7)
	card.add_child(cv)

	var ch_row: HBoxContainer = HBoxContainer.new()
	ch_row.add_theme_constant_override("separation", 10)
	cv.add_child(ch_row)

	var badge_pc: PanelContainer = PanelContainer.new()
	badge_pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD, 8, 1, 10, 3))
	ch_row.add_child(badge_pc)
	_era_badge = UiWidgets.make_label("1984 — 1989", 12, ThemeFactory.COL_AMBER_HOVER, true)
	badge_pc.add_child(_era_badge)

	_chap_title = UiWidgets.make_label("电子一条街晨曦", 18, ThemeFactory.COL_BRAND_NAVY, true)
	_chap_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_row.add_child(_chap_title)

	# 4 幕快剪时间轴胶囊
	_step_btns.clear()
	for i in range(CHAPTERS.size()):
		if i > 0:
			var tl_line: ColorRect = ColorRect.new()
			tl_line.color = ThemeFactory.COL_CARD_BORDER
			tl_line.custom_minimum_size = Vector2(12, 2)
			tl_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ch_row.add_child(tl_line)
		var sb: Button = Button.new()
		sb.text = String(CHAPTERS[i]["stage"])
		sb.custom_minimum_size = Vector2(80, 26)
		sb.add_theme_font_size_override("font_size", 11)
		var idx_cap: int = i
		sb.pressed.connect(func() -> void: _seek_to_progress(float(idx_cap) / float(CHAPTERS.size()) + 0.02))
		ch_row.add_child(sb)
		_step_btns.append(sb)

	_chap_body = UiWidgets.make_label("", 13, ThemeFactory.COL_TEXT)
	_chap_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chap_body.custom_minimum_size = Vector2(0, 24)
	cv.add_child(_chap_body)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	cv.add_child(foot)

	var bgm_lbl: Label = UiWidgets.make_label("♫ 时代自适应原声配乐", 11, ThemeFactory.COL_TEXT_SUB, true)
	foot.add_child(bgm_lbl)

	_prog_bar = ProgressBar.new()
	_prog_bar.max_value = 100.0
	_prog_bar.value = 0.0
	_prog_bar.show_percentage = false
	_prog_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prog_bar.custom_minimum_size = Vector2(0, 6)
	_prog_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prog_bar.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 3, 1, 0, 0))
	_prog_bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 3, 0, 0, 0))
	foot.add_child(_prog_bar)

	var b_next_c: Button = Button.new()
	b_next_c.text = "下一幕"
	b_next_c.custom_minimum_size = Vector2(78, 34)
	ThemeFactory.style_role_button(b_next_c, "secondary", 7)
	b_next_c.pressed.connect(_next_chapter)
	foot.add_child(b_next_c)

	_enter_btn = UiWidgets.make_icon_button("步入 1984 创业时代 →", "advance", 204)
	_enter_btn.custom_minimum_size = Vector2(204, 36)
	ThemeFactory.style_role_button(_enter_btn, "gold", 8)
	_enter_btn.pressed.connect(_finish_animated)
	foot.add_child(_enter_btn)

	_build_title_card()


static func _make_stage_rect() -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return tr


static func _make_vgradient(top_alpha: float, bottom_alpha: float, h: float, anchor_bottom: bool) -> TextureRect:
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(0.08, 0.14, 0.22, top_alpha))
	g.set_color(1, Color(0.08, 0.14, 0.22, bottom_alpha))
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.0, 0.0)
	gt.fill_to = Vector2(0.0, 1.0)
	gt.width = 4
	gt.height = 64
	var tr: TextureRect = TextureRect.new()
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.anchor_left = 0.0
	tr.anchor_right = 1.0
	if anchor_bottom:
		tr.anchor_top = 1.0
		tr.anchor_bottom = 1.0
		tr.offset_top = -h
		tr.offset_bottom = 0.0
	else:
		tr.anchor_top = 0.0
		tr.anchor_bottom = 0.0
		tr.offset_top = 0.0
		tr.offset_bottom = h
	return tr


func _build_title_card() -> void:
	# Opt1 晴空浅瓷开场幕布（与启动画面 brand_logo_banner.png 无缝衔接）
	_title_backdrop = ColorRect.new()
	_title_backdrop.color = Color(0.886, 0.922, 0.933, 1.0)
	_title_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_backdrop.visible = false
	add_child(_title_backdrop)

	_title_card = Control.new()
	_title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_card.visible = false
	add_child(_title_card)

	var cc: CenterContainer = CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_card.add_child(cc)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 10)
	cc.add_child(vb)

	var t1: Label = UiWidgets.make_label("创 业 之 路", 40, ThemeFactory.COL_BRAND_NAVY, true)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t1)

	var rule: ColorRect = ColorRect.new()
	rule.color = ThemeFactory.COL_GOLD
	rule.custom_minimum_size = Vector2(320, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(rule)

	var t2: Label = UiWidgets.make_label("1984 — 2026 · 中关村四十三载硬科技风云", 15, ThemeFactory.COL_TEXT_SUB, true)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t2)


static func _load_era_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			return tex
	if FileAccess.file_exists(path):
		var img: Image = Image.new()
		if img.load(path) == OK:
			return ImageTexture.create_from_image(img)
	return ThemeFactory.get_intro_scroll_tex()


func _ensure_textures() -> void:
	if _era_textures.size() == ERA_ART_PATHS.size():
		return
	_era_textures.clear()
	for p_raw in ERA_ART_PATHS:
		_era_textures.append(_load_era_tex(String(p_raw)))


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
	_ensure_textures()
	_elapsed = 0.0
	_last_chap = -1
	_shown_chap = -1
	_use_a_as_front = true
	_seek_active = false
	_outro_shown = false
	modulate.a = 1.0
	if _outro_badge != null:
		_outro_badge.visible = false
		_outro_badge.modulate.a = 0.0
	if _flash_rect != null:
		_flash_rect.modulate.a = 0.0
	_kill_pulse()
	_active = true
	visible = true
	_sync_layout(0.0, true)
	_start_title_phase()


func _start_title_phase() -> void:
	_phase = "title"
	_title_backdrop.visible = true
	_title_card.visible = true
	_title_backdrop.modulate.a = 1.0
	_title_card.modulate.a = 0.0
	_title_card.pivot_offset = _vp * 0.5
	_title_card.scale = Vector2(0.95, 0.95)
	if _title_tween != null and _title_tween.is_valid():
		_title_tween.kill()
	_title_tween = create_tween()
	_title_tween.tween_property(_title_card, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_title_tween.parallel().tween_property(_title_card, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_title_tween.tween_interval(maxf(0.10, TITLE_DURATION - 0.72))
	_title_tween.tween_property(_title_card, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_title_tween.parallel().tween_property(_title_backdrop, "modulate:a", 0.0, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_title_tween.tween_callback(_begin_scroll_phase)


func _begin_scroll_phase() -> void:
	_title_backdrop.visible = false
	_title_card.visible = false
	if _phase == "title":
		_phase = "scroll"


func _skip_title() -> void:
	_hide_title_instant()
	if _phase == "title":
		_phase = "scroll"


func _hide_title_instant() -> void:
	if _title_tween != null and _title_tween.is_valid():
		_title_tween.kill()
	_title_backdrop.visible = false
	_title_card.visible = false


# 程序化瞬时跳转（测试与渲染探针依赖其同步语义）：直接落位，不播任何过渡
func jump_to_progress(p: float) -> void:
	if not _active or _phase == "exiting":
		return
	var clamped: float = clampf(p, 0.0, 1.0)
	_hide_title_instant()
	_phase = "scroll"
	_seek_active = false
	_elapsed = clamped * TOTAL_DURATION
	_sync_layout(clamped, true)


func _seek_to_progress(p: float) -> void:
	if not _active or _phase == "exiting":
		return
	if _phase == "title":
		_skip_title()
	_seek_active = true
	_seek_from = _elapsed / TOTAL_DURATION
	_seek_to = clampf(p, 0.0, 1.0)
	_seek_t = 0.0


func _next_chapter() -> void:
	if not _active or _phase == "exiting":
		return
	var next_c: int = _last_chap + 1
	if next_c < CHAPTERS.size():
		_seek_to_progress(float(next_c) / float(CHAPTERS.size()) + 0.02)
	else:
		_finish_animated()


func _process(delta: float) -> void:
	if not _active or not visible:
		return
	if _phase == "exiting":
		return
	if _phase != "scroll":
		_sync_layout(_elapsed / TOTAL_DURATION, false)
		return
	if _seek_active:
		_seek_t += delta
		var u: float = clampf(_seek_t / SEEK_DURATION, 0.0, 1.0)
		var e: float = u * u * (3.0 - 2.0 * u)
		_elapsed = lerpf(_seek_from, _seek_to, e) * TOTAL_DURATION
		if u >= 1.0:
			_seek_active = false
	elif _elapsed < TOTAL_DURATION:
		_elapsed = minf(TOTAL_DURATION, _elapsed + delta)
	_sync_layout(_elapsed / TOTAL_DURATION, false)
	if _elapsed >= TOTAL_DURATION * 0.88:
		_reveal_outro_badge()
	if _elapsed >= TOTAL_DURATION:
		_start_enter_pulse()


func _apply_stage_motion(rect: TextureRect, chap_idx: int, phase_in_chap: float) -> void:
	if rect == null:
		return
	var cam: Array = ERA_CAM_MOTION[clampi(chap_idx, 0, ERA_CAM_MOTION.size() - 1)]
	var t: float = clampf(phase_in_chap, 0.0, 1.0)
	# Smooth ease-in-out motion so cuts feel cinematic rather than mechanical
	var e: float = t * t * (3.0 - 2.0 * t)
	var sc: float = lerpf(float(cam[0]), float(cam[1]), e)
	var ox: float = lerpf(float(cam[2]), float(cam[3]), e)
	var oy: float = lerpf(float(cam[4]), float(cam[5]), e)
	rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	rect.size = _vp
	rect.pivot_offset = _vp * 0.5
	rect.scale = Vector2(sc, sc)
	rect.position = Vector2(ox, oy)


func _switch_stage_chapter(chap_idx: int, snap: bool) -> void:
	if chap_idx == _shown_chap:
		return
	_shown_chap = chap_idx
	_ensure_textures()
	var tex: Texture2D = _era_textures[clampi(chap_idx, 0, _era_textures.size() - 1)] as Texture2D
	if _xfade_tween != null and _xfade_tween.is_valid():
		_xfade_tween.kill()
	if snap or _stage_a.texture == null:
		_use_a_as_front = true
		_stage_a.texture = tex
		_stage_a.modulate.a = 1.0
		_stage_b.modulate.a = 0.0
		move_child(_stage_a, 2)
		move_child(_stage_b, 1)
		if _flash_rect != null:
			_flash_rect.modulate.a = 0.0
		return

	var incoming: TextureRect = _stage_b if _use_a_as_front else _stage_a
	var outgoing: TextureRect = _stage_a if _use_a_as_front else _stage_b
	_use_a_as_front = not _use_a_as_front
	incoming.texture = tex
	incoming.modulate.a = 0.0
	move_child(outgoing, 1)
	move_child(incoming, 2)

	_xfade_tween = create_tween()
	_xfade_tween.tween_property(incoming, "modulate:a", 1.0, CROSSFADE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_xfade_tween.parallel().tween_property(outgoing, "modulate:a", 0.0, CROSSFADE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _flash_rect != null:
		_flash_rect.modulate.a = 0.22
		_xfade_tween.parallel().tween_property(_flash_rect, "modulate:a", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _sync_layout(progress: float, snap: bool = false) -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(1366.0, 820.0)
	_vp = vp
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	size = vp

	var p: float = clampf(progress, 0.0, 1.0)
	var n: float = float(CHAPTERS.size())
	var chap_f: float = p * n
	var chap_idx: int = clampi(int(floor(chap_f)), 0, CHAPTERS.size() - 1)
	var phase_in_chap: float = chap_f - float(chap_idx)

	_switch_stage_chapter(chap_idx, snap)
	var front_stage: TextureRect = _stage_a if _use_a_as_front else _stage_b
	_apply_stage_motion(front_stage, chap_idx, phase_in_chap)

	_prog_bar.value = p * 100.0
	if _atmo != null:
		_atmo.layout_for(vp)
		_atmo.apply(p)
	if _enter_btn != null:
		_enter_btn.pivot_offset = _enter_btn.size * 0.5
	if chap_idx != _last_chap:
		_apply_chapter(chap_idx, not snap)


func _apply_chapter(idx: int, animate: bool) -> void:
	_last_chap = idx
	var ch: Dictionary = CHAPTERS[idx]
	if _audio_ref != null:
		_audio_ref.set_era_year(int(ch["year"]))
	for i in range(_step_btns.size()):
		var sb: Button = _step_btns[i]
		if i == idx:
			ThemeFactory.style_role_button(sb, "gold", 7)
		elif i < idx:
			UiWidgets.style_console_key(sb, true, ThemeFactory.COL_PRIMARY, true)
		else:
			UiWidgets.style_console_key(sb, false, ThemeFactory.COL_GOLD, true)

	if _chap_tween != null and _chap_tween.is_valid():
		_chap_tween.kill()
	if not animate:
		_swap_chapter_text(idx)
		_era_badge.modulate.a = 1.0
		_chap_title.modulate.a = 1.0
		_chap_body.modulate.a = 1.0
		_chap_title.scale = Vector2.ONE
		_chap_body.scale = Vector2.ONE
		return

	_chap_title.pivot_offset = _chap_title.size * 0.5
	_chap_body.pivot_offset = _chap_body.size * 0.5
	_chap_tween = create_tween()
	_chap_tween.tween_property(_era_badge, "modulate:a", 0.0, 0.12)
	_chap_tween.parallel().tween_property(_chap_title, "modulate:a", 0.0, 0.12)
	_chap_tween.parallel().tween_property(_chap_body, "modulate:a", 0.0, 0.12)
	_chap_tween.tween_callback(_swap_chapter_text.bind(idx))
	_chap_tween.tween_property(_era_badge, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_chap_tween.parallel().tween_property(_chap_title, "modulate:a", 1.0, 0.24).set_delay(0.04).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_chap_tween.parallel().tween_property(_chap_body, "modulate:a", 1.0, 0.26).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _swap_chapter_text(idx: int) -> void:
	var ch: Dictionary = CHAPTERS[idx]
	_era_badge.text = String(ch["era"])
	_chap_title.text = String(ch["title"])
	_chap_body.text = String(ch["body"])


func _reveal_outro_badge() -> void:
	if _outro_shown or _outro_badge == null:
		return
	_outro_shown = true
	_outro_badge.visible = true
	_outro_badge.modulate.a = 0.0
	if _outro_tween != null and _outro_tween.is_valid():
		_outro_tween.kill()
	_outro_tween = create_tween()
	_outro_tween.tween_property(_outro_badge, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _start_enter_pulse() -> void:
	if _enter_btn == null:
		return
	if _pulse_tween != null and _pulse_tween.is_valid():
		return
	_enter_btn.pivot_offset = _enter_btn.size * 0.5
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(_enter_btn, "scale", Vector2(1.045, 1.045), 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_property(_enter_btn, "scale", Vector2.ONE, 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _kill_pulse() -> void:
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = null
	if _enter_btn != null:
		_enter_btn.scale = Vector2.ONE


func _gui_input(event: InputEvent) -> void:
	if not _active or _phase == "exiting":
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _phase == "title":
			_skip_title()
		else:
			_next_chapter()
		accept_event()


func _input(event: InputEvent) -> void:
	if not _active or not visible or _phase == "exiting":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
			_finish_animated()
			get_viewport().set_input_as_handled()


func _finish_animated() -> void:
	if not _active or _phase == "exiting":
		return
	_phase = "exiting"
	_seek_active = false
	if _title_tween != null and _title_tween.is_valid():
		_title_tween.kill()
	if _outro_tween != null and _outro_tween.is_valid():
		_outro_tween.kill()
		_outro_tween = null
	if _xfade_tween != null and _xfade_tween.is_valid():
		_xfade_tween.kill()
	if _exit_tween != null and _exit_tween.is_valid():
		_exit_tween.kill()
	_exit_tween = create_tween()
	_exit_tween.tween_property(self, "modulate:a", 0.0, EXIT_FADE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_exit_tween.tween_callback(_on_exit_fade_done)


func _on_exit_fade_done() -> void:
	_exit_tween = null
	_finish()


# 程序化结束（测试与返回键依赖其同步语义）：立即隐藏并恢复时代配乐
func _finish() -> void:
	if not _active:
		return
	_active = false
	_phase = "idle"
	_seek_active = false
	if _exit_tween != null and _exit_tween.is_valid():
		_exit_tween.kill()
	_exit_tween = null
	if _chap_tween != null and _chap_tween.is_valid():
		_chap_tween.kill()
	if _xfade_tween != null and _xfade_tween.is_valid():
		_xfade_tween.kill()
	_kill_pulse()
	_hide_title_instant()
	visible = false
	_stage_a.texture = null
	_stage_b.texture = null
	_era_textures.clear()
	modulate.a = 1.0
	if _audio_ref != null:
		_audio_ref.set_era_year(restore_era_year)
	_restore_era_explicit = false
	finished.emit()
