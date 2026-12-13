class_name IntroScrollOverlay
extends Control

# 开场横向全景历史长卷（1984-2026 四十三载科技创业编年）
# 运镜：等比长卷 + 缓入缓出横摇 + 章节内缓慢推近；片头标题卡 → 长卷 → 片尾呼吸按钮 → 淡出交接。
# 四段「时代切片」静音短片（era1~era4 图集）与四个章节一一对应：有图集时按章节换片并盖住全景长卷，
# 图集缺失时保持原全景平移行为（兜底，不黑屏不报错）。
signal finished()

const TOTAL_DURATION: float = 20.0
# 片头标题卡时长（此期间长卷不推进）
const TITLE_DURATION: float = 1.8
const SEEK_DURATION: float = 0.55
const EXIT_FADE: float = 0.5
# 长卷原图 1376×768：高度锁定视口 1.30 倍，宽度由原图比例推出（不再横向拉伸）
const IMG_ASPECT: float = 1376.0 / 768.0
const IMG_HEIGHT_FACTOR: float = 1.30
# 超宽屏下至少保留 10% 的可横摇行程（仍按原图比例放大，不破坏等比）
const MIN_PAN_RATIO: float = 1.10
# 章节内缓慢推近幅度，章节切换时平滑回落
const CHAPTER_ZOOM: float = 0.035
const ZOOM_FOLLOW: float = 6.0
# 纵向裁切偏置：顶部多裁天空、底部留给叙事卡
const VERTICAL_BIAS: float = 0.42

# ── 时代切片视频（4 段静音时代短片，与 4 个章节一一对应）────────────────
# 素材为 6 列 × 10 行的抽帧图集，每格 384×216；真实帧数 59（第 60 格是末帧重复填充）。
# 运行时把图集切成 AtlasTexture 序列装进 AnimatedTexture 播放（Godot 4 的 AnimatedTexture
# 没有 fps 属性，播放速度由每帧时长决定）。图集缺失时整体回退到原全景长卷平移，绝不黑屏。
const ERA_SHEET_PATHS: Array = [
	"res://assets/videos/era1_sheet.jpg",
	"res://assets/videos/era2_sheet.jpg",
	"res://assets/videos/era3_sheet.jpg",
	"res://assets/videos/era4_sheet.jpg",
]
const ERA_FRAME_W: int = 384
const ERA_FRAME_H: int = 216
const ERA_FRAME_COLS: int = 6
const ERA_FRAME_COUNT: int = 59
const ERA_FPS: float = 10.0

const IntroAtmosphere = preload("res://scenes/intro_atmosphere.gd")

const CHAPTERS: Array = [
	{
		"era": "1984 — 1989",
		"title": "电子一条街晨曦",
		"stage": "电子一条街店家",
		"body": "海淀白颐路畔，中科院大院外。几张办公桌、几台微机，一群怀揣理想的创业者推开了中国信息技术时代的第一扇门。",
		"year": 1984,
	},
	{
		"era": "1990 — 1999",
		"title": "汉卡、软件与奔雷浪潮",
		"stage": "自主软硬立牌",
		"body": "从中文文字处理、杀毒工具到兼容机与电子卖场，中关村掀起国产软硬件创业狂潮，三十余家劲旅在此群雄逐鹿。",
		"year": 1994,
	},
	{
		"era": "2000 — 2013",
		"title": "互联网与移动互联纪元",
		"stage": "互联网上浪潮",
		"body": "宽带门户、在线网游与智能手机接踵而至，银杏大道两旁玻璃幕墙科技大厦拔地而起，资本与技术重塑产业格局。",
		"year": 2005,
	},
	{
		"era": "2014 — 2026",
		"title": "大模型与智能算力科学城",
		"stage": "智算与硬科技",
		"body": "四十三载风雨兼程。此刻，时间拨回 1984 年 1 月——请写下你的公司名字，踏上属于你的创业之路！",
		"year": 2022,
	},
]

var _scroll_tex: TextureRect = null
var _atmo: IntroAtmosphere = null
var _era_badge: Label = null
var _chap_title: Label = null
var _chap_body: Label = null
var _prog_bar: ProgressBar = null
var _step_btns: Array = []
var _enter_btn: Button = null
var _title_backdrop: ColorRect = null
var _title_card: Control = null

# 时代切片视频层（存在图集时铺满全屏并盖住全景长卷；缺失时保持全景平移兜底）
var _era_rect: TextureRect = null
var _era_anims: Array = []
var _era_failed: Dictionary = {}
# 当前生效的 era 章节序号（-1 = 未应用 / 无图集）
var _era_chap: int = -1

var _elapsed: float = 0.0
var _active: bool = false
var _last_chap: int = -1
var _audio_ref: AudioSynth = null
var _restore_era_explicit: bool = false
var restore_era_year: int = 1984:
	set(v):
		restore_era_year = v
		_restore_era_explicit = true

# "idle" / "title" / "scroll" / "exiting"
var _phase: String = "idle"
var _vp: Vector2 = Vector2(1366.0, 820.0)
var _zoom: float = 1.0
var _last_delta: float = 0.016
var _seek_active: bool = false
var _seek_from: float = 0.0
var _seek_to: float = 0.0
var _seek_t: float = 0.0
var _title_tween: Tween = null
var _chap_tween: Tween = null
var _exit_tween: Tween = null
var _pulse_tween: Tween = null


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_build_ui()


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#1F1A14")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 等比横向运镜全景长卷（尺寸与缩放由 _sync_layout 每帧计算）
	_scroll_tex = TextureRect.new()
	_scroll_tex.texture = ThemeFactory.get_intro_scroll_tex()
	_scroll_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scroll_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_scroll_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scroll_tex)

	# 时代切片视频层：铺在全屏、盖住全景长卷；图集缺失时保持隐藏（全景平移兜底）
	_era_rect = TextureRect.new()
	_era_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_era_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_era_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_era_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_era_rect.visible = false
	add_child(_era_rect)

	# 氛围层：时代色调洗色 + 暗角 + 光尘 + 银杏落叶（压在长卷之上、UI 之下）
	_atmo = IntroAtmosphere.new()
	_atmo.setup(CHAPTERS.size())
	add_child(_atmo)

	# 对照设计图 #16：顶部与底部采用暖棕古卷轴渐晕（上下渐变，告别硬边色块）
	add_child(_make_vgradient(0.66, 0.0, 124.0, false))
	add_child(_make_vgradient(0.0, 0.64, 276.0, true))

	# 顶部典藏古铜牌匾抬头
	var top_m: MarginContainer = MarginContainer.new()
	top_m.anchor_left = 0.0
	top_m.anchor_right = 1.0
	top_m.anchor_top = 0.0
	top_m.offset_bottom = 80
	top_m.add_theme_constant_override("margin_left", 36)
	top_m.add_theme_constant_override("margin_right", 36)
	top_m.add_theme_constant_override("margin_top", 14)
	add_child(top_m)

	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 14)
	top_m.add_child(thb)

	var plaque: PanelContainer = PanelContainer.new()
	plaque.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BRASS_FRAME, 11, 2, 18, 6, 10))
	ThemeFactory.attach_brass_rivets(plaque)
	thb.add_child(plaque)
	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.add_theme_constant_override("separation", 1)
	plaque.add_child(title_v)
	title_v.add_child(UiWidgets.make_label("中关村四十年创业史画卷 (1984 — 2026)", 19, ThemeFactory.COL_BRAND_NAVY, true))
	title_v.add_child(UiWidgets.make_label("全景时代画卷与自适应编年配乐 · 见证四代中国硬科技浪潮", 11, ThemeFactory.COL_TEXT_SUB))

	var top_sp: Control = Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thb.add_child(top_sp)

	var b_skip_top: Button = Button.new()
	b_skip_top.text = "跳过开场 (Esc)"
	b_skip_top.custom_minimum_size = Vector2(136, 36)
	b_skip_top.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemeFactory.style_hud_button(b_skip_top, ThemeFactory.COL_GOLD, 8, 12, 5)
	b_skip_top.pressed.connect(_finish_animated)
	thb.add_child(b_skip_top)

	# 对照设计图 #16：卷面上方的「四阶段时代历史年表 (1984 - 2022)」鎏金年表条
	var tl_m: MarginContainer = MarginContainer.new()
	tl_m.anchor_left = 0.0
	tl_m.anchor_right = 1.0
	tl_m.anchor_top = 0.0
	tl_m.anchor_bottom = 0.0
	tl_m.offset_top = 88
	tl_m.offset_bottom = 132
	tl_m.add_theme_constant_override("margin_left", 36)
	tl_m.add_theme_constant_override("margin_right", 36)
	tl_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tl_m)

	var tl_row: HBoxContainer = HBoxContainer.new()
	tl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tl_row.add_theme_constant_override("separation", 9)
	tl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_m.add_child(tl_row)

	for i in range(CHAPTERS.size()):
		if i > 0:
			var tl_line: ColorRect = ColorRect.new()
			tl_line.color = ThemeFactory.COL_BRASS_FRAME
			tl_line.custom_minimum_size = Vector2(24, 2)
			tl_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tl_row.add_child(tl_line)
		var ch_data: Dictionary = CHAPTERS[i]
		var tl_node: PanelContainer = PanelContainer.new()
		tl_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tl_node.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BRASS_FRAME, 9, 1, 11, 3))
		tl_row.add_child(tl_node)
		var tl_vb: VBoxContainer = VBoxContainer.new()
		tl_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tl_vb.add_theme_constant_override("separation", 0)
		tl_node.add_child(tl_vb)
		var tl_year: Label = UiWidgets.make_label("%d" % int(ch_data.get("year", 1984)), 13, ThemeFactory.COL_BRASS_FRAME_DARK, true)
		tl_year.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl_vb.add_child(tl_year)
		var tl_stage: Label = UiWidgets.make_label(String(ch_data.get("stage", "")), 12, ThemeFactory.COL_TEXT_SUB, true)
		tl_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl_vb.add_child(tl_stage)

	# 对照设计图 #16：底部温润亚麻纸古铜卷轴叙事卡（#F5F1E8 + 古铜双线框 + 四阶段时代年表）
	var bot_m: MarginContainer = MarginContainer.new()
	bot_m.anchor_left = 0.0
	bot_m.anchor_right = 1.0
	bot_m.anchor_top = 1.0
	bot_m.anchor_bottom = 1.0
	bot_m.offset_top = -218
	bot_m.offset_bottom = -16
	bot_m.add_theme_constant_override("margin_left", 42)
	bot_m.add_theme_constant_override("margin_right", 42)
	add_child(bot_m)

	var card: UiWidgets.BrassModalShell = UiWidgets.BrassModalShell.new(ThemeFactory.COL_SURFACE, 22, 14)
	bot_m.add_child(card)

	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	card.add_child(cv)

	var ch_row: HBoxContainer = HBoxContainer.new()
	ch_row.add_theme_constant_override("separation", 10)
	cv.add_child(ch_row)

	var badge_pc: PanelContainer = PanelContainer.new()
	badge_pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD, 8, 1, 10, 3))
	ch_row.add_child(badge_pc)
	_era_badge = UiWidgets.make_label("1984 — 1989", 13, ThemeFactory.COL_AMBER_HOVER, true)
	badge_pc.add_child(_era_badge)

	_chap_title = UiWidgets.make_label("电子一条街晨曦", 19, ThemeFactory.COL_BRAND_NAVY, true)
	_chap_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_row.add_child(_chap_title)

	# 四阶段时代历史年表连接胶囊（1984 — 1994 — 2005 — 2022）
	_step_btns.clear()
	var step_labels: Array = ["1984 启蒙", "1994 软硬立牌", "2005 互联网潮", "2022 智算硬科技"]
	for i in range(CHAPTERS.size()):
		if i > 0:
			var tl_line: ColorRect = ColorRect.new()
			tl_line.color = ThemeFactory.COL_BRASS_FRAME
			tl_line.custom_minimum_size = Vector2(14, 2)
			tl_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ch_row.add_child(tl_line)
		var sb: Button = Button.new()
		sb.text = String(step_labels[i])
		sb.custom_minimum_size = Vector2(88, 28)
		sb.add_theme_font_size_override("font_size", 11)
		var idx_cap: int = i
		sb.pressed.connect(func() -> void: _seek_to_progress(float(idx_cap) / float(CHAPTERS.size()) + 0.02))
		ch_row.add_child(sb)
		_step_btns.append(sb)

	_chap_body = UiWidgets.make_label("", 14, ThemeFactory.COL_TEXT)
	_chap_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chap_body.custom_minimum_size = Vector2(0, 42)
	cv.add_child(_chap_body)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	cv.add_child(foot)

	var bgm_lbl: Label = UiWidgets.make_label("♫ 时代自适应编年实录配乐", 12, ThemeFactory.COL_TEXT_SUB, true)
	foot.add_child(bgm_lbl)

	_prog_bar = ProgressBar.new()
	_prog_bar.max_value = 100.0
	_prog_bar.value = 0.0
	_prog_bar.show_percentage = false
	_prog_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prog_bar.custom_minimum_size = Vector2(0, 8)
	_prog_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prog_bar.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 4, 1, 0, 0))
	_prog_bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 4, 0, 0, 0))
	foot.add_child(_prog_bar)

	var b_next_c: Button = Button.new()
	b_next_c.text = "下一篇章"
	b_next_c.custom_minimum_size = Vector2(88, 36)
	ThemeFactory.style_role_button(b_next_c, "secondary", 7)
	b_next_c.pressed.connect(_next_chapter)
	foot.add_child(b_next_c)

	_enter_btn = UiWidgets.make_icon_button("步入 1984 创业时代 →", "advance", 204)
	_enter_btn.custom_minimum_size = Vector2(204, 38)
	ThemeFactory.style_role_button(_enter_btn, "gold", 8)
	_enter_btn.pressed.connect(_finish_animated)
	foot.add_child(_enter_btn)

	_build_title_card()


static func _make_vgradient(top_alpha: float, bottom_alpha: float, h: float, anchor_bottom: bool) -> TextureRect:
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(0.16, 0.13, 0.09, top_alpha))
	g.set_color(1, Color(0.16, 0.13, 0.09, bottom_alpha))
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
	_title_backdrop = ColorRect.new()
	_title_backdrop.color = Color(0.10, 0.085, 0.06, 1.0)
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
	vb.add_theme_constant_override("separation", 12)
	cc.add_child(vb)

	var t1: Label = UiWidgets.make_label("中关村四十年创业史画卷", 34, ThemeFactory.COL_BRAND_CREAM_TEXT, true)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t1)

	var rule: ColorRect = ColorRect.new()
	rule.color = ThemeFactory.COL_BRASS_FRAME_HI
	rule.custom_minimum_size = Vector2(360, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(rule)

	var t2: Label = UiWidgets.make_label("1984 — 2026 · 四十三载中国硬科技创业编年", 15, ThemeFactory.COL_DARK_GOLD, true)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t2)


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
	_era_chap = -1
	_seek_active = false
	_zoom = 1.0
	modulate.a = 1.0
	_kill_pulse()
	_active = true
	visible = true
	# 仅在真正播放片头时再解码首段与次段时代短片，避免续档启动白占移动端显存
	_ensure_era(0)
	_ensure_era(1)
	# 首帧即把章节 0 的文字与时代配乐落定（不播转场），片头标题卡随后盖上来
	_sync_layout(0.0, true)
	_start_title_phase()


func _start_title_phase() -> void:
	_phase = "title"
	_title_backdrop.visible = true
	_title_card.visible = true
	_title_backdrop.modulate.a = 1.0
	_title_card.modulate.a = 0.0
	_title_card.pivot_offset = _vp * 0.5
	_title_card.scale = Vector2(0.94, 0.94)
	if _title_tween != null and _title_tween.is_valid():
		_title_tween.kill()
	_title_tween = create_tween()
	_title_tween.tween_property(_title_card, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_title_tween.parallel().tween_property(_title_card, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_title_tween.tween_interval(TITLE_DURATION - 0.45 - 0.55)
	_title_tween.tween_property(_title_card, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_title_tween.parallel().tween_property(_title_backdrop, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_title_tween.tween_callback(_begin_scroll_phase)


func _begin_scroll_phase() -> void:
	_title_backdrop.visible = false
	_title_card.visible = false
	if _phase == "title":
		_phase = "scroll"
	_restart_era_video()


func _skip_title() -> void:
	_hide_title_instant()
	if _phase == "title":
		_phase = "scroll"
	_restart_era_video()


func _hide_title_instant() -> void:
	if _title_tween != null and _title_tween.is_valid():
		_title_tween.kill()
	_title_backdrop.visible = false
	_title_card.visible = false


# 程序化瞬时跳转（测试与渲染探针依赖其同步语义）：直接落位，不播任何过渡
func jump_to_progress(p: float) -> void:
	# 与 _seek_to_progress 同一套守卫：淡出窗口内或未开播时不得把 overlay 拉回滚动相
	if not _active or _phase == "exiting":
		return
	var clamped: float = clampf(p, 0.0, 1.0)
	_hide_title_instant()
	_phase = "scroll"
	_seek_active = false
	_elapsed = clamped * TOTAL_DURATION
	_sync_layout(clamped, true)
	# 瞬时跳转后当前 era 片段从头播（同步语义不变）
	_restart_era_video()


# 玩家触发的跳转：镜头在 SEEK_DURATION 内平滑推到目标位置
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
	_last_delta = delta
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
	if _elapsed >= TOTAL_DURATION:
		_start_enter_pulse()


func _sync_layout(progress: float, snap: bool = false) -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(1366.0, 820.0)
	_vp = vp
	position = Vector2.ZERO
	size = vp

	var p: float = clampf(progress, 0.0, 1.0)
	var n: float = float(CHAPTERS.size())
	var chap_f: float = p * n
	var chap_idx: int = clampi(int(floor(chap_f)), 0, CHAPTERS.size() - 1)
	var phase_in_chap: float = chap_f - floor(chap_f)

	# 章节内缓慢推近，章节切换时目标回落、镜头按指数跟随平滑收回
	var zoom_target: float = 1.0 + CHAPTER_ZOOM * phase_in_chap
	if snap:
		_zoom = zoom_target
	else:
		_zoom = lerpf(_zoom, zoom_target, 1.0 - exp(-ZOOM_FOLLOW * _last_delta))

	# 等比长卷：先由高度定宽度，超宽屏才按最小行程放大，全程不破坏原图比例
	var img_w: float = vp.y * IMG_HEIGHT_FACTOR * IMG_ASPECT
	img_w = maxf(img_w, vp.x * MIN_PAN_RATIO)
	var img_h: float = img_w / IMG_ASPECT
	var max_pan: float = maxf(0.0, img_w - vp.x)
	# smoothstep 缓入缓出：起步与收尾放慢，中段稳定
	var pan_e: float = p * p * (3.0 - 2.0 * p)
	# 以视口中心对应的画面点为锚缩放，推近时构图不漂移
	var cx: float = max_pan * pan_e + vp.x * 0.5
	var cy: float = (img_h - vp.y) * VERTICAL_BIAS + vp.y * 0.5
	_scroll_tex.size = Vector2(img_w, img_h)
	_scroll_tex.scale = Vector2(_zoom, _zoom)
	_scroll_tex.position = Vector2(vp.x * 0.5 - cx * _zoom, vp.y * 0.5 - cy * _zoom)

	# 时代切片视频：有图集就按章节换片并盖住全景长卷；无图集则保持全景平移
	_update_era_video(chap_idx)
	if _era_rect != null and _era_rect.visible:
		_era_rect.pivot_offset = _era_rect.size * 0.5
		_era_rect.scale = Vector2(_zoom, _zoom)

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

	# 旧文字淡出并轻微收拢 → 换字 → 错峰淡入归位
	_chap_title.pivot_offset = _chap_title.size * 0.5
	_chap_body.pivot_offset = _chap_body.size * 0.5
	_chap_tween = create_tween()
	_chap_tween.tween_property(_era_badge, "modulate:a", 0.0, 0.16)
	_chap_tween.parallel().tween_property(_chap_title, "modulate:a", 0.0, 0.16)
	_chap_tween.parallel().tween_property(_chap_body, "modulate:a", 0.0, 0.16)
	_chap_tween.parallel().tween_property(_chap_title, "scale", Vector2(0.97, 0.97), 0.16)
	_chap_tween.parallel().tween_property(_chap_body, "scale", Vector2(0.98, 0.98), 0.16)
	_chap_tween.tween_callback(_swap_chapter_text.bind(idx))
	_chap_tween.tween_property(_era_badge, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_chap_tween.parallel().tween_property(_chap_title, "modulate:a", 1.0, 0.28).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_chap_tween.parallel().tween_property(_chap_title, "scale", Vector2.ONE, 0.30).set_delay(0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_chap_tween.parallel().tween_property(_chap_body, "modulate:a", 1.0, 0.30).set_delay(0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_chap_tween.parallel().tween_property(_chap_body, "scale", Vector2.ONE, 0.32).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _swap_chapter_text(idx: int) -> void:
	var ch: Dictionary = CHAPTERS[idx]
	_era_badge.text = String(ch["era"])
	_chap_title.text = String(ch["title"])
	_chap_body.text = String(ch["body"])


# ── 时代切片视频（图集 → AtlasTexture 序列 → AnimatedTexture）────────────

# 读取一张时代图集：已被 Godot 导入时用导入纹理，否则退回运行时直接解码源图
static func _load_era_sheet(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			return tex
	if FileAccess.file_exists(path):
		var img: Image = Image.new()
		if img.load(path) == OK:
			return ImageTexture.create_from_image(img)
	return null


# 把一张 6×10 图集切成 59 帧序列装进 AnimatedTexture；图集不可用时返回 null
static func _build_era_anim(path: String) -> AnimatedTexture:
	var sheet: Texture2D = _load_era_sheet(path)
	if sheet == null:
		return null
	var anim: AnimatedTexture = AnimatedTexture.new()
	anim.frames = ERA_FRAME_COUNT
	for i in range(ERA_FRAME_COUNT):
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(
			float((i % ERA_FRAME_COLS) * ERA_FRAME_W),
			float((i / ERA_FRAME_COLS) * ERA_FRAME_H),
			float(ERA_FRAME_W),
			float(ERA_FRAME_H)
		)
		at.filter_clip = true
		anim.set_frame_texture(i, at)
		# Godot 4 的 AnimatedTexture 没有 fps 属性，播放速度由每帧时长决定
		anim.set_frame_duration(i, 1.0 / ERA_FPS)
	return anim


# 按需构建某一段 era 视频；构建失败只记录一次并回退到全景平移
func _ensure_era(idx: int) -> bool:
	if idx < 0 or idx >= ERA_SHEET_PATHS.size():
		return false
	if _era_failed.has(idx):
		return false
	if _era_anims.size() != ERA_SHEET_PATHS.size():
		_era_anims.resize(ERA_SHEET_PATHS.size())
	if _era_anims[idx] != null:
		return true
	var anim: AnimatedTexture = _build_era_anim(String(ERA_SHEET_PATHS[idx]))
	if anim == null:
		_era_failed[idx] = true
		print("[IntroScroll] era sheet unavailable -> panorama fallback: %s" % String(ERA_SHEET_PATHS[idx]))
		return false
	_era_anims[idx] = anim
	return true


# 章节切换时换片：有图集就播该段视频并隐藏全景长卷；无图集则保持全景平移
func _update_era_video(chap_idx: int) -> void:
	if chap_idx == _era_chap:
		return
	var prev_chap: int = _era_chap
	_era_chap = chap_idx
	if prev_chap >= 0 and _era_anims.size() > prev_chap:
		var prev_anim: AnimatedTexture = _era_anims[prev_chap]
		if prev_anim != null:
			prev_anim.set_pause(true)
	if _era_rect == null or _scroll_tex == null:
		return
	_era_rect.texture = null
	_era_rect.visible = false
	_scroll_tex.visible = true
	if not _ensure_era(chap_idx):
		return
	var anim: AnimatedTexture = _era_anims[chap_idx]
	anim.set_current_frame(0)
	anim.set_pause(false)
	_era_rect.texture = anim
	_era_rect.visible = true
	_scroll_tex.visible = false
	# 预取下一段：解码开销落在章节切换瞬间，被字幕交叉淡入淡出掩盖
	if chap_idx + 1 < ERA_SHEET_PATHS.size():
		_ensure_era(chap_idx + 1)


# 当前 era 片段从头播（滚动阶段真正开始 / 瞬时跳转后）
func _restart_era_video() -> void:
	if _era_chap < 0 or _era_anims.size() <= _era_chap:
		return
	var anim: AnimatedTexture = _era_anims[_era_chap]
	if anim != null:
		anim.set_current_frame(0)
		anim.set_pause(false)


# 收尾时停住当前 era 片段
func _pause_era_video() -> void:
	if _era_chap < 0 or _era_anims.size() <= _era_chap:
		return
	var anim: AnimatedTexture = _era_anims[_era_chap]
	if anim != null:
		anim.set_pause(true)


func _start_enter_pulse() -> void:
	if _enter_btn == null:
		return
	if _pulse_tween != null and _pulse_tween.is_valid():
		return
	_enter_btn.pivot_offset = _enter_btn.size * 0.5
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(_enter_btn, "scale", Vector2(1.045, 1.045), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_property(_enter_btn, "scale", Vector2.ONE, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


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


# 玩家触发的结束：整体淡出后再发 finished，由 main.gd 交接开始界面
func _finish_animated() -> void:
	if not _active or _phase == "exiting":
		return
	_phase = "exiting"
	_seek_active = false
	if _title_tween != null and _title_tween.is_valid():
		_title_tween.kill()
	if _exit_tween != null and _exit_tween.is_valid():
		_exit_tween.kill()
	_exit_tween = create_tween()
	_exit_tween.tween_property(self, "modulate:a", 0.0, EXIT_FADE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_exit_tween.tween_callback(_on_exit_fade_done)


# 先断开引用再收尾：避免在 Tween 自身的回调里 kill 自己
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
	_kill_pulse()
	_hide_title_instant()
	_pause_era_video()
	if _era_rect != null:
		_era_rect.texture = null
	_era_anims.clear()
	_era_chap = -1
	visible = false
	modulate.a = 1.0
	if _audio_ref != null:
		_audio_ref.set_era_year(restore_era_year)
	_restore_era_explicit = false
	finished.emit()
