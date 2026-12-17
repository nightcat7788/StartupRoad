class_name CelebrationOverlay
extends Control

# ==============================================================================
# V2.8 游戏大事件动画层
#   新品上市盛典 / IPO 敲钟上市 / 终局成就殿堂 / 时代号外 / 时代目标里程碑
#
# 硬性约束（全部在本文件内自洽实现）：
#   · 独立顶层 Control：由 main.gd 挂在独立 CanvasLayer(layer=18) 上，
#     绝不改动现有 HUD 节点层级（渲染探针 `_btn_city` / `_btn_talent` 上溯契约不受影响）
#   · 全部复用 ui_widgets.gd 的 V2.8 庆典组件（GoldenRibbonBanner / GoldenLaunchCrest /
#     AngledClearStamp / WarmGoldRadarChart / OctagonalBrandCrest），不新增美术资源文件
#   · 演出随时可跳过（点击 / Esc / 空格 / 回车）；全屏演出最长 3 秒自动收尾
#   · headless 下不创建也不播放（自动化测试不挂起、不泄漏 ObjectDB）
#   · 演出中的数字一律来自真实 state / sim 字段，由调用方打包进 payload 后传入
#   · 全部 Tween 统一挂在 _tween 上，演出结束 / 被打断时立即 kill，不留悬空 Tween
# ==============================================================================

const SHOW_GALA: float = 2.5
const SHOW_IPO: float = 2.5
const SHOW_ENDING: float = 3.0
const SHOW_HEADLINE: float = 0.5
const SHOW_MILESTONE: float = 0.6
const SHOW_ERA_TRANSITION: float = 3.4
const MAX_SHOW_SECONDS: float = 3.4

# 新品上市盛典视频序列：由 videos/新品上市盛典.mp4 抽帧生成的两张图集。
# 本运行时无 WebM/MP4 解码器（官方 Godot 4.3 只有 Theora，且 Theora 加载器对 ffmpeg 产出的
# Ogg 流会挂起），因此走「抽帧序列贴图」路线，与解码器无关。
# 图集缺失时 _build_gala_anim() 返回 null → 纯代码动画兜底。
const GALA_SHEET_A_PATH: String = "res://assets/videos/gala_sheet_a.jpg"
const GALA_SHEET_B_PATH: String = "res://assets/videos/gala_sheet_b.jpg"
const GALA_FRAME_W: int = 512
const GALA_FRAME_H: int = 288
const GALA_FRAME_COLS: int = 5
const GALA_FRAME_PER_SHEET: int = 35
const GALA_FRAME_TOTAL: int = 70
const GALA_FPS: float = 12.0
const SHOW_GALA_VIDEO: float = 3.0
const GALA_SCRIM_ALPHA: float = 0.62

# ② IPO 敲钟视频序列：同样由 videos/IPO敲钟上市.mp4 抽帧生成的一张图集（7 列 × 10 行）。
# 视频里已有一口巨钟与金光，因此有视频时**不再画代码版的钟体与光尘**，只保留清晰的信息层。
const IPO_SHEET_PATH: String = "res://assets/videos/ipo_bell_sheet.jpg"
const IPO_FRAME_W: int = 512
const IPO_FRAME_H: int = 288
const IPO_FRAME_COLS: int = 7
const IPO_FRAME_TOTAL: int = 70
const IPO_FPS: float = 12.0
# IPO 全流程每局仅触发 1 次，保留 5.85s 完整播完 70 帧敲钟高潮（随时可点击/Esc 跳过）
const SHOW_IPO_VIDEO: float = 5.85
const IPO_SCRIM_ALPHA: float = 0.62

var audio: AudioSynth = null
# 测试用：允许在 headless 下构建舞台验证节点布局、跳过与清理（默认 false，运行时保持 headless 秒退）
var allow_headless_preview: bool = false

var _stage: Control = null
var _scrim: ColorRect = null
var _tween: Tween = null
var _playing: bool = false
var _non_blocking: bool = false


# ==============================================================================
# 演出内部的小型代码绘制部件（纯 _draw，不新增任何图片 / 模型资源）
# ==============================================================================

class GoldenDust extends Control:
	# 敲钟 / 时代跃迁时全屏均匀升起的柔和金色光尘
	var progress: float = 0.0
	const DUST_COUNT: int = 32

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 0.0 or h <= 0.0:
			return
		var gold: Color = ThemeFactory.COL_BRAND_GOLD_HI
		var lite: Color = ThemeFactory.COL_GOLD_LIGHT
		for i in range(DUST_COUNT):
			# 分层低差异均匀铺满全屏宽度（0.06..0.94 * w），避免伪随机同余扎堆在右侧
			var base_u: float = (float(i) + 0.5) / float(DUST_COUNT)
			var jx: float = (fmod(float(i + 1) * 0.6180339887, 1.0) - 0.5) * (0.72 / float(DUST_COUNT))
			var fx: float = clampf(base_u + jx, 0.0, 1.0)
			var fy: float = fmod(float(i + 1) * 0.7548776662, 1.0)
			var fz: float = fmod(float(i + 1) * 0.5698402910, 1.0)
			var sway: float = sin(progress * TAU * 0.8 + fy * TAU) * 8.0
			var x: float = clampf((0.06 + 0.88 * fx) * w + sway, 0.04 * w, 0.96 * w)
			var spd: float = 0.58 + 0.68 * fy
			var rise: float = clampf(progress * spd, 0.0, 1.0)
			var y: float = h * (0.96 - rise * 0.88) - fy * h * 0.06
			var a: float = clampf(rise * 2.2, 0.0, 1.0) * (1.0 - clampf((rise - 0.72) * 3.4, 0.0, 1.0))
			if a <= 0.01:
				continue
			var rad: float = 1.6 + fz * 2.2
			var c_halo: Color = gold.lerp(lite, fz)
			c_halo.a = a * 0.22
			draw_circle(Vector2(x, y), rad * 2.1, c_halo)
			var c_outer: Color = lite.lerp(gold, fz)
			c_outer.a = a * 0.82
			draw_circle(Vector2(x, y), rad, c_outer)
			var c_inner: Color = lite
			c_inner.a = a * 0.95
			draw_circle(Vector2(x, y), rad * 0.42, c_inner)


class SwingBell extends Control:
	# 敲钟的钟体（swing ∈ [-1,1] 驱动钟体摆动）
	var swing: float = 0.0

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 0.0 or h <= 0.0:
			return
		var gold: Color = ThemeFactory.COL_BRAND_GOLD_HI
		var lite: Color = ThemeFactory.COL_GOLD_LIGHT
		var dark: Color = ThemeFactory.COL_GOLD_DARK
		var cx: float = w * 0.5
		var top_y: float = h * 0.14
		var bw: float = w * 0.62
		var bh: float = h * 0.66
		draw_set_transform(Vector2(cx, 0.0), swing * 0.30, Vector2.ONE)
		var body: PackedVector2Array = PackedVector2Array([
			Vector2(cx - bw * 0.17, top_y),
			Vector2(cx - bw * 0.50, top_y + bh * 0.70),
			Vector2(cx - bw * 0.57, top_y + bh * 0.84),
			Vector2(cx + bw * 0.57, top_y + bh * 0.84),
			Vector2(cx + bw * 0.50, top_y + bh * 0.70),
			Vector2(cx + bw * 0.17, top_y),
		])
		draw_colored_polygon(body, gold)
		var outline: PackedVector2Array = body.duplicate()
		outline.append(body[0])
		draw_polyline(outline, dark, 2.0, true)
		draw_rect(Rect2(cx - bw * 0.62, top_y + bh * 0.84, bw * 1.24, bh * 0.13), lite)
		draw_circle(Vector2(cx, top_y + bh * 1.03), bw * 0.11, lite)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ==============================================================================
# 生命周期与公共接口
# ==============================================================================

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.08, 0.13, 0.20, 0.78)
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.modulate.a = 0.0
	add_child(_scrim)

	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)


func is_playing() -> bool:
	return _playing


## 立即结束当前演出（可随时调用；无演出时是空操作）
func stop() -> void:
	_end_show()


## ① 新品上市盛典：金色绶带展开 → 盾章弹入 → 评测雷达五轴逐轴生长 → 标题落定
## 视频序列（存在时）作为全屏电影背景铺底，代码动画的信息层保持清晰并压在其上；图集缺失则纯代码动画兜底。
static var _gala_anim_cache: AnimatedTexture = null


static func _build_gala_anim() -> AnimatedTexture:
	if _gala_anim_cache != null:
		return _gala_anim_cache
	var sheets: Array[Texture2D] = []
	for p in [GALA_SHEET_A_PATH, GALA_SHEET_B_PATH]:
		if not ResourceLoader.exists(p):
			return null
		var tex: Texture2D = load(p) as Texture2D
		if tex == null:
			return null
		sheets.append(tex)
	var anim := AnimatedTexture.new()
	anim.frames = GALA_FRAME_TOTAL
	anim.one_shot = true
	for i in range(GALA_FRAME_TOTAL):
		var local: int = i if i < GALA_FRAME_PER_SHEET else i - GALA_FRAME_PER_SHEET
		var at := AtlasTexture.new()
		at.atlas = sheets[0] if i < GALA_FRAME_PER_SHEET else sheets[1]
		at.region = Rect2(
			float((local % GALA_FRAME_COLS) * GALA_FRAME_W),
			float((local / GALA_FRAME_COLS) * GALA_FRAME_H),
			float(GALA_FRAME_W), float(GALA_FRAME_H)
		)
		at.filter_clip = true
		anim.set_frame_texture(i, at)
		# 按演出总时长均分每帧时长，确保 70 帧完整播完不被腰斩
		anim.set_frame_duration(i, SHOW_GALA_VIDEO / float(GALA_FRAME_TOTAL))
	_gala_anim_cache = anim
	return anim


func play_launch_gala(payload: Dictionary) -> void:
	if not _begin_show():
		return
	var vs: Vector2 = _vp()
	var cx: float = vs.x * 0.5
	var cy: float = vs.y * 0.5

	var pname: String = String(payload.get("product_name", ""))
	var score: int = int(payload.get("score", 0))
	var tier: String = String(payload.get("tier", ""))
	var trait_txt: String = String(payload.get("trait", ""))
	var version: int = int(payload.get("version", 1))
	var cat_name: String = String(payload.get("category_name", ""))
	var sell_price: int = int(payload.get("sell_price", 0))
	var stock_n: int = int(payload.get("stock", 0))
	var axes: Array = payload.get("axes", [])
	var values: Array = payload.get("values", [])

	# 视频序列背景（存在时铺在最底层；缺失则保持纯代码动画兜底）
	var gala_anim: AnimatedTexture = _build_gala_anim()
	var has_gala_video: bool = gala_anim != null
	var gala_bg: TextureRect = null
	if has_gala_video:
		gala_anim.current_frame = 0
		gala_anim.pause = false
		gala_bg = TextureRect.new()
		gala_bg.texture = gala_anim
		gala_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gala_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		gala_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		gala_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gala_bg.modulate.a = 0.0
		_stage.add_child(gala_bg)

	# 顶部金色燕尾绶带
	var ribbon: UiWidgets.GoldenRibbonBanner = UiWidgets.GoldenRibbonBanner.new("✦ 新品研发圆满收官 · 挂牌上市盛典 ✦")
	var rib_w: float = minf(vs.x - 120.0, 720.0)
	ribbon.size = Vector2(rib_w, 44.0)
	ribbon.position = Vector2(cx - rib_w * 0.5, maxf(56.0, cy - 268.0))
	ribbon.pivot_offset = ribbon.size * 0.5
	ribbon.scale = Vector2(0.16, 1.0)
	ribbon.modulate.a = 0.0
	_stage.add_child(ribbon)

	# 左：镀金月桂盾章；右：5 轴暖金评测雷达
	var crest: UiWidgets.GoldenLaunchCrest = UiWidgets.GoldenLaunchCrest.new("%d分" % score, tier, pname, trait_txt)
	crest.size = Vector2(210, 178)
	crest.position = Vector2(cx - 280.0, cy - 150.0)
	crest.pivot_offset = crest.size * 0.5
	crest.scale = Vector2(0.55, 0.55)
	crest.modulate.a = 0.0
	_stage.add_child(crest)

	var radar: UiWidgets.WarmGoldRadarChart = null
	if axes.size() >= 3 and values.size() >= 3:
		radar = UiWidgets.WarmGoldRadarChart.new(axes, values)
		radar.size = Vector2(250, 174)
		radar.position = Vector2(cx + 30.0, cy - 132.0)
		radar.modulate.a = 0.0
		_stage.add_child(radar)
		# 雷达图内部按 0-100 分值换算半径：先压到 18 分（最小可见比例）再逐轴生长
		var grow: Array = []
		for i in range(values.size()):
			grow.append(18.0)
		radar.scores = grow

	# 标题落定
	var title: Label = _mk_label(pname, ThemeFactory.FONT_HERO, ThemeFactory.COL_BRAND_CREAM_TEXT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate.a = 0.0
	if has_gala_video:
		# 视频背景偏亮：米白标题需要深色描边才读得清
		title.add_theme_color_override("font_outline_color", ThemeFactory.COL_DARK_CARD)
		title.add_theme_constant_override("outline_size", 6)
	_place_center(title, cx, cy + 52.0, vs.x - 80.0)
	var title_y: float = title.position.y
	title.position.y = title_y - 14.0
	_stage.add_child(title)

	var sub_parts: PackedStringArray = PackedStringArray()
	if version > 0:
		sub_parts.append("V%d.0 荣耀上市" % version)
	if not cat_name.is_empty():
		sub_parts.append(cat_name)
	sub_parts.append("%s · %d分" % [tier, score])
	if sell_price > 0:
		sub_parts.append("首发定价 " + ThemeFactory.fmt_money(sell_price))
	if stock_n > 0:
		sub_parts.append("首批铺货 %d 套" % stock_n)
	var sub: Label = _mk_label(" · ".join(sub_parts), ThemeFactory.FONT_META, ThemeFactory.COL_DARK_MUTED, false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate.a = 0.0
	if has_gala_video:
		sub.add_theme_color_override("font_outline_color", ThemeFactory.COL_DARK_CARD)
		sub.add_theme_constant_override("outline_size", 5)
	_place_center(sub, cx, cy + 88.0, vs.x - 60.0)
	_stage.add_child(sub)

	var tw: Tween = _new_tween()
	var elapsed: float = 0.0
	# 有视频背景时压低遮罩让画面透出来；纯代码动画保持原来的近乎全暗遮罩
	tw.tween_property(_scrim, "modulate:a", (GALA_SCRIM_ALPHA if has_gala_video else 1.0), 0.16)
	if gala_bg != null:
		tw.parallel().tween_property(gala_bg, "modulate:a", 1.0, 0.30)
	elapsed += 0.16
	tw.tween_property(ribbon, "scale", Vector2(1.0, 1.0), 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ribbon, "modulate:a", 1.0, 0.18)
	elapsed += 0.42
	tw.tween_callback(_play_sfx.bind("launch_hit"))
	tw.tween_property(crest, "scale", Vector2(1.0, 1.0), 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(crest, "modulate:a", 1.0, 0.14)
	elapsed += 0.36
	if radar != null:
		tw.tween_property(radar, "modulate:a", 1.0, 0.12)
		elapsed += 0.12
		var axis_n: int = mini(radar.scores.size(), values.size())
		for i in range(axis_n):
			var idx: int = i
			var target_v: float = float(values[idx])
			var setter: Callable = func(v: float) -> void:
				radar.scores[idx] = v
				radar.queue_redraw()
			tw.tween_method(setter, 18.0, target_v, 0.18)
			elapsed += 0.18
	tw.tween_property(title, "position:y", title_y, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(title, "modulate:a", 1.0, 0.20)
	elapsed += 0.24
	tw.tween_property(sub, "modulate:a", 1.0, 0.18)
	elapsed += 0.18
	# 视频背景存在时把演出延长到视频长度，让整段电影播完再收尾
	var gala_total: float = (SHOW_GALA_VIDEO if has_gala_video else minf(SHOW_GALA, MAX_SHOW_SECONDS))
	tw.tween_interval(maxf(0.0, gala_total - elapsed))
	tw.tween_callback(_finish_show)


## ② IPO 敲钟上市：金色光尘升起 → 钟体摆动 → 市值数字滚动到终值 → 股票代码落定
static var _ipo_anim_cache: AnimatedTexture = null


static func _build_ipo_anim() -> AnimatedTexture:
	if _ipo_anim_cache != null:
		return _ipo_anim_cache
	if not ResourceLoader.exists(IPO_SHEET_PATH):
		return null
	var sheet: Texture2D = load(IPO_SHEET_PATH) as Texture2D
	if sheet == null:
		return null
	var anim := AnimatedTexture.new()
	anim.frames = IPO_FRAME_TOTAL
	anim.one_shot = true
	for i in range(IPO_FRAME_TOTAL):
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(
			float((i % IPO_FRAME_COLS) * IPO_FRAME_W),
			float((i / IPO_FRAME_COLS) * IPO_FRAME_H),
			float(IPO_FRAME_W), float(IPO_FRAME_H)
		)
		at.filter_clip = true
		anim.set_frame_texture(i, at)
		anim.set_frame_duration(i, SHOW_IPO_VIDEO / float(IPO_FRAME_TOTAL))
	_ipo_anim_cache = anim
	return anim


func play_ipo_bell(payload: Dictionary) -> void:
	if not _begin_show():
		return
	var vs: Vector2 = _vp()
	var cx: float = vs.x * 0.5
	var cy: float = vs.y * 0.5

	var company: String = String(payload.get("company", ""))
	var code_s: String = String(payload.get("code", ""))
	var raised: int = int(payload.get("raised", 0))
	var valuation: int = int(payload.get("valuation", 0))
	var ipo_year: int = int(payload.get("year", 0))

	# 视频序列背景（存在时铺在最底层；缺失则保持纯代码动画兜底）
	var ipo_anim: AnimatedTexture = _build_ipo_anim()
	var has_ipo_video: bool = ipo_anim != null
	var ipo_bg: TextureRect = null
	if has_ipo_video:
		ipo_anim.current_frame = 0
		ipo_anim.pause = false
		ipo_bg = TextureRect.new()
		ipo_bg.texture = ipo_anim
		ipo_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ipo_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ipo_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ipo_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ipo_bg.modulate.a = 0.0
		_stage.add_child(ipo_bg)

	# 升腾的金色光尘（视频已含金色光尘时不再重复画）
	var dust: GoldenDust = GoldenDust.new()
	dust.size = Vector2(vs.x, 330.0)
	dust.position = Vector2(0.0, cy - 190.0)
	dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dust.visible = not has_ipo_video
	_stage.add_child(dust)

	# 顶部公司八角徽
	var crest: UiWidgets.OctagonalBrandCrest = UiWidgets.OctagonalBrandCrest.new(
		company if not company.is_empty() else "创业之路",
		("%d年 科创板挂牌" % ipo_year) if ipo_year > 0 else "科创板挂牌"
	)
	crest.size = Vector2(218, 52)
	crest.position = Vector2(cx - 109.0, maxf(46.0, cy - 262.0))
	crest.pivot_offset = crest.size * 0.5
	crest.scale = Vector2(0.72, 0.72)
	crest.modulate.a = 0.0
	_stage.add_child(crest)

	# 钟体（视频里已有一口巨钟时不再叠加代码版钟体）
	var bell: SwingBell = SwingBell.new()
	bell.size = Vector2(140, 158)
	bell.position = Vector2(cx - 70.0, cy - 176.0)
	bell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bell.visible = not has_ipo_video
	_stage.add_child(bell)

	# 市值读数（滚动到终值）
	var val_lbl: Label = _mk_label("挂牌市值 ¥0", 28, ThemeFactory.COL_BRAND_GOLD_HI, true)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.modulate.a = 0.0
	if has_ipo_video:
		val_lbl.add_theme_color_override("font_outline_color", ThemeFactory.COL_DARK_CARD)
		val_lbl.add_theme_constant_override("outline_size", 6)
	_place_center(val_lbl, cx, cy + 6.0, vs.x - 80.0)
	_stage.add_child(val_lbl)

	# 募资额与股票代码落定
	var foot_parts: PackedStringArray = PackedStringArray()
	if raised > 0:
		foot_parts.append("募资到账 " + ThemeFactory.fmt_money(raised))
	if not code_s.is_empty():
		foot_parts.append("股票代码 " + code_s)
	var foot_lbl: Label = _mk_label(" · ".join(foot_parts), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_BRAND_CREAM_TEXT, true)
	foot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot_lbl.modulate.a = 0.0
	if has_ipo_video:
		foot_lbl.add_theme_color_override("font_outline_color", ThemeFactory.COL_DARK_CARD)
		foot_lbl.add_theme_constant_override("outline_size", 5)
	_place_center(foot_lbl, cx, cy + 54.0, vs.x - 60.0)
	var foot_y: float = foot_lbl.position.y
	foot_lbl.position.y = foot_y - 16.0
	_stage.add_child(foot_lbl)

	var tw: Tween = _new_tween()
	var elapsed: float = 0.0
	tw.tween_property(_scrim, "modulate:a", (IPO_SCRIM_ALPHA if has_ipo_video else 1.0), 0.14)
	if ipo_bg != null:
		tw.parallel().tween_property(ipo_bg, "modulate:a", 1.0, 0.30)
	elapsed += 0.14
	tw.tween_property(crest, "scale", Vector2(1.0, 1.0), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(crest, "modulate:a", 1.0, 0.14)
	var dust_fn: Callable = func(v: float) -> void:
		dust.progress = v
		dust.queue_redraw()
	tw.parallel().tween_method(dust_fn, 0.0, 1.0, 0.85)
	var swing_fn: Callable = func(t: float) -> void:
		bell.swing = sin(t * TAU * 2.3) * exp(-t * 3.2) * 0.9
		bell.queue_redraw()
	tw.parallel().tween_method(swing_fn, 0.0, 1.0, 0.70).set_delay(0.15)
	tw.parallel().tween_callback(_play_sfx.bind("ipo_bell")).set_delay(0.15)
	elapsed += 0.85
	tw.tween_property(val_lbl, "modulate:a", 1.0, 0.12)
	if valuation > 0:
		var roll_fn: Callable = func(v: float) -> void:
			val_lbl.text = "挂牌市值 " + ThemeFactory.fmt_compact_money(int(round(v)))
		tw.parallel().tween_method(roll_fn, 0.0, float(valuation), 0.70)
	else:
		val_lbl.text = "挂牌市值 " + ThemeFactory.fmt_compact_money(0)
	elapsed += 0.70
	tw.tween_property(foot_lbl, "position:y", foot_y, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(foot_lbl, "modulate:a", 1.0, 0.18)
	elapsed += 0.22
	# 视频背景存在时把演出延长到视频长度，让整段电影播完再收尾
	var ipo_total: float = (SHOW_IPO_VIDEO if has_ipo_video else minf(SHOW_IPO, MAX_SHOW_SECONDS))
	tw.tween_interval(maxf(0.0, ipo_total - elapsed))
	tw.tween_callback(_finish_show)


## ③ 终局成就殿堂：月桂入场 → 6 条评分条逐条填充 → 总分滚动到终值
func play_ending_hall(payload: Dictionary) -> void:
	if not _begin_show():
		return
	var vs: Vector2 = _vp()
	var cx: float = vs.x * 0.5
	var cy: float = vs.y * 0.5

	var company: String = String(payload.get("company", ""))
	var is_bankrupt: bool = bool(payload.get("bankrupt", false))
	var grade: String = String(payload.get("grade", ""))
	var rank_title: String = String(payload.get("rank_title", ""))
	var archetype: String = String(payload.get("archetype_tag", ""))
	var score: int = int(payload.get("score", 0))
	var score_max: int = int(payload.get("score_max", 0))
	var rows: Array = payload.get("rows", [])

	var c_w: float = minf(vs.x - 100.0, 840.0)
	var c_h: float = 338.0
	var c_top: float = maxf(32.0, cy - c_h * 0.5)
	var title_txt_e: String = ("资金链断裂 · %s · 破产清算" % company) if is_bankrupt else ("终局成就殿堂 · %s%s" % [company, (" · " + rank_title) if not rank_title.is_empty() else ""])
	var title: Label = _mk_label(
		title_txt_e,
		ThemeFactory.FONT_SECTION,
		ThemeFactory.COL_RED_DARK if is_bankrupt else ThemeFactory.COL_TEXT,
		true
	)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate.a = 0.0
	_place_center(title, cx, c_top + 18.0, c_w - 40.0)
	_stage.add_child(title)

	# 左：破产清算印章 / 镀金月桂盾章
	var crest: UiWidgets.GoldenLaunchCrest = UiWidgets.GoldenLaunchCrest.new(
		"破产" if is_bankrupt else (("%s级" % grade) if not grade.is_empty() else ""),
		"清算归档" if is_bankrupt else (("%d / %d分" % [score, score_max]) if score_max > 0 else ""),
		"卷土重来" if is_bankrupt else rank_title,
		"现金流枯竭" if is_bankrupt else archetype
	)
	crest.size = Vector2(210, 178)
	crest.position = Vector2(cx - 356.0, c_top + 62.0)
	crest.pivot_offset = crest.size * 0.5
	crest.scale = Vector2(0.58, 0.58)
	crest.modulate = Color(0.84, 0.78, 0.78, 0.0) if is_bankrupt else Color(1.0, 1.0, 1.0, 0.0)
	_stage.add_child(crest)

	var card_bg: Panel = Panel.new()
	card_bg.position = Vector2(cx - c_w * 0.5, c_top)
	card_bg.size = Vector2(c_w, c_h)
	card_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_bg.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_RED_SOFT if is_bankrupt else ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_RED if is_bankrupt else ThemeFactory.COL_GOLD, 16, 2, 16, 14, 18))
	_stage.add_child(card_bg)
	_stage.move_child(card_bg, 0)
	var skip_end: Label = _mk_label("点击任意处或按 Esc 跳过演播", 12, ThemeFactory.COL_MUTED, false)
	skip_end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place_center(skip_end, cx, c_top + c_h - 32.0, c_w - 40.0)
	_stage.add_child(skip_end)

	# 右：六维 104 分制评分条
	var bars: Array = []
	var bar_x: float = cx - 140.0
	var bar_y: float = c_top + 66.0
	for r_raw in rows:
		var r_d: Dictionary = r_raw as Dictionary
		var r_sc: int = maxi(0, int(r_d.get("score", 0)))
		var r_mx: int = maxi(1, int(r_d.get("max", 1)))
		var r_lbl: Label = _mk_label(String(r_d.get("title", "")), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
		_place_center(r_lbl, bar_x + 84.0, bar_y + 1.0, 168.0)
		r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		r_lbl.modulate.a = 0.96
		_stage.add_child(r_lbl)

		var pb: ProgressBar = ProgressBar.new()
		pb.max_value = float(r_mx)
		pb.value = 0.0
		pb.show_percentage = false
		pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb.size = Vector2(210, 10)
		pb.position = Vector2(bar_x + 176.0, bar_y + 3.0)
		pb.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 4, 1, 0, 0))
		pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_MUTED if is_bankrupt else ThemeFactory.COL_GOLD, ThemeFactory.COL_MUTED if is_bankrupt else ThemeFactory.COL_GOLD_LIGHT, 4, 0, 0, 0))
		_stage.add_child(pb)

		var v_lbl: Label = _mk_label("%d/%d" % [r_sc, r_mx], ThemeFactory.FONT_META, ThemeFactory.COL_MUTED if is_bankrupt else ThemeFactory.COL_GOLD_DARK, true)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place_center(v_lbl, bar_x + 424.0, bar_y + 1.0, 68.0)
		v_lbl.modulate.a = 0.96
		_stage.add_child(v_lbl)

		bars.append({"pb": pb, "lbl": r_lbl, "vlbl": v_lbl, "score": r_sc})
		bar_y += 28.0

	# 总分滚动到终值
	var total_prefix: String = "清算复盘得分" if is_bankrupt else "终局总分"
	var total_txt: String = ("%s %d / %d" % [total_prefix, score, score_max]) if score_max > 0 else ("%s %d" % [total_prefix, score])
	var total: Label = _mk_label(
		total_txt,
		24,
		ThemeFactory.COL_RED_DARK if is_bankrupt else ThemeFactory.COL_GOLD_DARK,
		true
	)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total.modulate.a = 0.92
	_place_center(total, cx, c_top + 256.0, c_w - 40.0)
	_stage.add_child(total)

	var tw: Tween = _new_tween()
	var elapsed: float = 0.0
	tw.tween_property(_scrim, "modulate:a", 1.0, 0.14)
	elapsed += 0.14
	tw.tween_callback(_play_sfx.bind("gavel" if is_bankrupt else "fanfare"))
	tw.tween_property(crest, "scale", Vector2(1.0, 1.0), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(crest, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(title, "modulate:a", 1.0, 0.24)
	elapsed += 0.38
	for bi_bar in range(bars.size()):
		var b_d: Dictionary = bars[bi_bar] as Dictionary
		var pb2: ProgressBar = b_d["pb"] as ProgressBar
		var l2: Label = b_d["lbl"] as Label
		var vl2: Label = b_d["vlbl"] as Label
		var sc2: int = int(b_d["score"])
		var dly: float = 0.05 * float(bi_bar)
		tw.parallel().tween_property(pb2, "value", float(sc2), 0.26).set_delay(dly)
		tw.parallel().tween_property(l2, "modulate:a", 1.0, 0.18).set_delay(dly)
		tw.parallel().tween_property(vl2, "modulate:a", 1.0, 0.18).set_delay(dly)
	elapsed += 0.22 + 0.06 * float(maxi(0, bars.size() - 1))
	tw.tween_property(total, "modulate:a", 1.0, 0.14)
	if score > 0:
		var total_fn: Callable = func(v: float) -> void:
			total.text = ("%s %d / %d" % [total_prefix, int(round(v)), score_max]) if score_max > 0 else ("%s %d" % [total_prefix, int(round(v))])
		tw.parallel().tween_method(total_fn, 0.0, float(score), 0.90)
		elapsed += 0.90
	else:
		elapsed += 0.14
	tw.tween_interval(maxf(0.0, minf(SHOW_ENDING, MAX_SHOW_SECONDS) - elapsed))
	tw.tween_callback(_finish_show)


## ④ 时代号外历史抉择（轻量顶部非阻塞横幅）：不遮挡弹窗正文、不拦截点击
func play_era_headline(payload: Dictionary) -> void:
	if not _begin_show():
		return
	_non_blocking = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.visible = false
	var vs: Vector2 = _vp()

	var title_s: String = String(payload.get("title", ""))
	var year_v: int = int(payload.get("year", 0))
	var desc_s: String = String(payload.get("desc", ""))

	var card: Control = Control.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card_w: float = minf(vs.x - 140.0, 620.0)
	var target_x: float = (vs.x - card_w) * 0.5
	card.size = Vector2(card_w, 72)
	card.position = Vector2(target_x, -86.0)
	_stage.add_child(card)

	var bg: Panel = Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_RULE, 6, 2, 16, 8, 4))
	card.add_child(bg)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size = Vector2(card_w - 110.0, 56.0)
	vb.position = Vector2(16.0, 8.0)
	card.add_child(vb)

	var tag: Label = _mk_label("【时代号外 · %d】 %s" % [year_v, _trim(title_s, 22)], ThemeFactory.FONT_BODY, ThemeFactory.COL_NEWSPRINT_SEAL, true)
	vb.add_child(tag)
	var dl: Label = _mk_label(_trim(desc_s, 34), ThemeFactory.FONT_META, ThemeFactory.COL_NEWSPRINT_SUB, false)
	vb.add_child(dl)

	var stamp: UiWidgets.AngledClearStamp = UiWidgets.AngledClearStamp.new("★ 号外", ThemeFactory.COL_NEWSPRINT_SEAL)
	stamp.size = Vector2(74, 30)
	stamp.position = Vector2(card_w - 90.0, 20.0)
	stamp.pivot_offset = stamp.size * 0.5
	stamp.rotation = -0.55
	stamp.scale = Vector2(1.5, 1.5)
	stamp.modulate.a = 0.0
	card.add_child(stamp)

	var tw: Tween = _new_tween()
	tw.tween_callback(_play_sfx.bind("era_headline"))
	tw.tween_property(card, "position:y", 10.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(stamp, "modulate:a", 1.0, 0.10)
	tw.parallel().tween_property(stamp, "scale", Vector2(1.0, 1.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(stamp, "rotation", 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(0.0, minf(SHOW_HEADLINE, MAX_SHOW_SECONDS) - 0.20))
	tw.tween_callback(_finish_show)


## ⑤ 时代目标达成 / 里程碑（轻量）：横幅展开 + 称号弹入
func play_milestone(payload: Dictionary) -> void:
	if not _begin_show():
		return
	_non_blocking = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.visible = false
	var vs: Vector2 = _vp()
	var cx: float = vs.x * 0.5

	var title_s: String = String(payload.get("title", ""))
	var text_s: String = String(payload.get("text", ""))
	var badge_s: String = String(payload.get("badge", ""))

	var ribbon: UiWidgets.GoldenRibbonBanner = UiWidgets.GoldenRibbonBanner.new(_trim(title_s, 26) if not title_s.is_empty() else "时代目标达成")
	var rib_w: float = minf(vs.x - 120.0, 620.0)
	ribbon.size = Vector2(rib_w, 44)
	# 放在屏幕下方居中带：避开顶部 HUD(10-58)、引导卡(74-176)、右上里程碑绶带(96-152)与底部指挥坞(vs.y-56)
	ribbon.position = Vector2(cx - rib_w * 0.5, vs.y - 224.0)
	ribbon.pivot_offset = ribbon.size * 0.5
	ribbon.scale = Vector2(0.2, 1.0)
	ribbon.modulate.a = 0.0
	_stage.add_child(ribbon)

	var badge: PanelContainer = null
	if not badge_s.is_empty():
		badge = _mk_pill("授勋称号 · " + badge_s, ThemeFactory.COL_GOLD_DARK, ThemeFactory.COL_BRAND_CREAM_TEXT)
		badge.pivot_offset = badge.get_combined_minimum_size() * 0.5
		badge.size = badge.get_combined_minimum_size()
		badge.position = Vector2(cx - badge.size.x * 0.5, vs.y - 174.0)
		badge.scale = Vector2(0.5, 0.5)
		badge.modulate.a = 0.0
		_stage.add_child(badge)

	var note: Label = null
	if not text_s.is_empty():
		note = _mk_label(_trim(text_s, 40), ThemeFactory.FONT_META, ThemeFactory.COL_DARK_TEXT, false)
		# 轻量演出没有遮罩：文字直接压在 3D 城市上，深色字在夜景/暗背景上几乎不可读，
		# 改用浅色字 + 深色描边，保证任何背景下都看得清。
		note.add_theme_color_override("font_outline_color", ThemeFactory.COL_DARK_CARD)
		note.add_theme_constant_override("outline_size", 4)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.modulate.a = 0.0
		_place_center(note, cx, vs.y - 136.0, vs.x - 80.0)
		_stage.add_child(note)

	var tw: Tween = _new_tween()
	var elapsed: float = 0.30
	tw.tween_callback(_play_sfx.bind("unlock"))
	tw.tween_property(ribbon, "scale", Vector2(1.0, 1.0), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ribbon, "modulate:a", 1.0, 0.14)
	if badge != null:
		tw.parallel().tween_property(badge, "scale", Vector2(1.0, 1.0), 0.26).set_delay(0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(badge, "modulate:a", 1.0, 0.14).set_delay(0.14)
		elapsed = maxf(elapsed, 0.40)
	if note != null:
		tw.parallel().tween_property(note, "modulate:a", 1.0, 0.16).set_delay(0.20)
		elapsed = maxf(elapsed, 0.36)
	tw.tween_interval(maxf(0.0, minf(SHOW_MILESTONE, MAX_SHOW_SECONDS) - elapsed))
	tw.tween_callback(_finish_show)


static func era_shift_sfx_for_year(to_year: int) -> String:
	if to_year >= 2014:
		return "era_shift_2014"
	if to_year >= 2003:
		return "era_shift_2003"
	return "era_shift_1993"


## ⑥ 全屏年代跃迁过场（1993 / 2003 / 2014 时代切换）：Ken Burns 亮色主视觉横幅 → 年份动态滚动跳数弹入 → 零截断自适应时代要点卡
func play_era_transition(payload: Dictionary) -> void:
	if not _begin_show():
		return
	var vs: Vector2 = _vp()
	var cx: float = vs.x * 0.5
	var cy: float = vs.y * 0.5

	var era_idx: int = clampi(int(payload.get("era_idx", 1)), 0, 3)
	var default_from: int = 1992 if era_idx == 1 else (2002 if era_idx == 2 else (2013 if era_idx == 3 else 1984))
	var from_year: int = int(payload.get("from_year", default_from))
	var to_year: int = int(payload.get("to_year", from_year + 1))
	var title_s: String = String(payload.get("title", "")).strip_edges()
	if title_s.is_empty():
		title_s = "时代新篇 · %d 启幕" % to_year
	var subtitle_s: String = String(payload.get("subtitle", "")).strip_edges()
	var art_key: String = String(payload.get("art_key", "")).strip_edges()
	var highlights: Array[String] = []
	var raw_hl: Variant = payload.get("highlights", [])
	if raw_hl is Array:
		for item_v in (raw_hl as Array):
			var hs: String = String(item_v).strip_edges()
			if not hs.is_empty():
				highlights.append(hs)
				if highlights.size() >= 3:
					break

	var era_tint: Color = ThemeFactory.COL_GOLD
	var era_badge_txt: String = "时代跃迁 · 第 %d 纪元" % maxi(1, era_idx)
	if era_idx == 1:
		era_tint = ThemeFactory.COL_GOLD
		era_badge_txt = "✦ 时代跃迁 · 市场化浪潮 ✦"
	elif era_idx == 2:
		era_tint = ThemeFactory.COL_AGENCY
		era_badge_txt = "✦ 时代跃迁 · 互联腾飞纪元 ✦"
	elif era_idx >= 3:
		era_tint = ThemeFactory.COL_TEAL
		era_badge_txt = "✦ 时代跃迁 · 移动与智算纪元 ✦"
	elif ThemeFactory.ERA_TINT.size() > 0:
		era_tint = ThemeFactory.ERA_TINT[0]

	var banner_tex: Texture2D = ThemeFactory.get_era_banner_tex(to_year, art_key)
	if banner_tex == null:
		banner_tex = ThemeFactory.get_era_banner_tex(to_year)

	# 1. 全屏裁切容器 + 年代主视觉横幅（Ken Burns 缓慢缩放入镜，高通透 0.90 亮度）+ 轻柔年代色调层
	var banner_clip: Control = Control.new()
	banner_clip.set_anchors_preset(Control.PRESET_TOP_LEFT)
	banner_clip.position = Vector2.ZERO
	banner_clip.size = vs
	banner_clip.clip_contents = true
	banner_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(banner_clip)

	var banner_tr: TextureRect = null
	if banner_tex != null:
		banner_tr = TextureRect.new()
		banner_tr.set_anchors_preset(Control.PRESET_TOP_LEFT)
		banner_tr.position = Vector2.ZERO
		banner_tr.size = vs
		banner_tr.pivot_offset = vs * 0.5
		banner_tr.texture = banner_tex
		banner_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		banner_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		banner_tr.scale = Vector2(1.02, 1.02)
		banner_tr.modulate.a = 0.0
		banner_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner_clip.add_child(banner_tr)

	var wash: ColorRect = ColorRect.new()
	wash.set_anchors_preset(Control.PRESET_TOP_LEFT)
	wash.position = Vector2.ZERO
	wash.size = vs
	wash.color = Color(era_tint.r, era_tint.g, era_tint.b, 0.14)
	wash.modulate.a = 0.0
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_clip.add_child(wash)

	# 2. 全屏均匀升腾金色光尘（横跨整个视口宽度，柔和星光分布）
	var dust: GoldenDust = GoldenDust.new()
	dust.set_anchors_preset(Control.PRESET_TOP_LEFT)
	dust.position = Vector2.ZERO
	dust.size = vs
	dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(dust)

	# 3. 局部文字阅读区柔和暗角背板（仅垫在文字与要点卡后方，让四周年代画作透亮出彩）
	var read_backdrop: Panel = Panel.new()
	read_backdrop.set_anchors_preset(Control.PRESET_TOP_LEFT)
	read_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var read_bg_col: Color = Color(ThemeFactory.COL_DARK_CARD.r, ThemeFactory.COL_DARK_CARD.g, ThemeFactory.COL_DARK_CARD.b, 0.62)
	var read_bd_col: Color = Color(era_tint.r, era_tint.g, era_tint.b, 0.45)
	read_backdrop.add_theme_stylebox_override("panel", ThemeFactory.make_box(read_bg_col, read_bd_col, 18, 1, 24, 18, 16))
	read_backdrop.modulate.a = 0.0
	_stage.add_child(read_backdrop)

	# 4. 时代徽章
	var badge: PanelContainer = _mk_pill(era_badge_txt, era_tint, ThemeFactory.COL_BRAND_CREAM_TEXT)
	badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var badge_sz: Vector2 = badge.get_combined_minimum_size()
	badge.size = badge_sz
	badge.pivot_offset = badge_sz * 0.5
	var content_top: float = maxf(40.0, cy - 216.0)
	badge.position = Vector2(cx - badge_sz.x * 0.5, content_top)
	badge.scale = Vector2(0.72, 0.72)
	badge.modulate.a = 0.0
	_stage.add_child(badge)

	# 5. 醒目年份跃迁大字（动态滚动跳数 from_year -> to_year，落定瞬间弹跳放大）
	var year_lbl: Label = _mk_label("%d  →  %d" % [from_year, to_year], 46, ThemeFactory.COL_BRAND_GOLD_HI, true)
	year_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	year_lbl.add_theme_color_override("font_outline_color", ThemeFactory.COL_DARK_CARD)
	year_lbl.add_theme_constant_override("outline_size", 7)
	_place_center(year_lbl, cx, content_top + badge_sz.y + 14.0, minf(vs.x - 80.0, 680.0))
	year_lbl.pivot_offset = year_lbl.size * 0.5
	year_lbl.scale = Vector2(0.68, 0.68)
	year_lbl.modulate.a = 0.0
	_stage.add_child(year_lbl)

	# 6. 标题与副标题（自动换行，零截断）
	var title_w: float = minf(vs.x - 100.0, 880.0)
	var ttl_lbl: Label = _mk_label(title_s, 24, ThemeFactory.COL_BRAND_CREAM_TEXT, true)
	ttl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ttl_lbl.add_theme_color_override("font_outline_color", ThemeFactory.COL_DARK_CARD)
	ttl_lbl.add_theme_constant_override("outline_size", 5)
	_place_center(ttl_lbl, cx, year_lbl.position.y + year_lbl.size.y + 8.0, title_w)
	var ttl_y: float = ttl_lbl.position.y
	ttl_lbl.position.y = ttl_y + 14.0
	ttl_lbl.modulate.a = 0.0
	_stage.add_child(ttl_lbl)

	var sub_lbl: Label = null
	var next_y: float = ttl_y + ttl_lbl.size.y + 10.0
	if not subtitle_s.is_empty():
		var sub_w: float = minf(vs.x - 110.0, 860.0)
		sub_lbl = _mk_label(subtitle_s, ThemeFactory.FONT_SECTION, ThemeFactory.COL_DARK_TEXT, false)
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub_lbl.add_theme_color_override("font_outline_color", ThemeFactory.COL_DARK_CARD)
		sub_lbl.add_theme_constant_override("outline_size", 4)
		sub_lbl.custom_minimum_size = Vector2(sub_w, 0.0)
		sub_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
		sub_lbl.modulate.a = 0.0
		_stage.add_child(sub_lbl)
		sub_lbl.reset_size()
		sub_lbl.position = Vector2(cx - sub_lbl.size.x * 0.5, next_y)
		next_y += sub_lbl.size.y + 18.0
	else:
		next_y += 14.0

	# 7. 2–3 条零截断自适应高度要点卡（彻底移除 _trim，支持完整多行换行）
	var hl_cards: Array[PanelContainer] = []
	var hl_count: int = highlights.size()
	var max_card_h: float = 0.0
	var hl_total_w: float = minf(vs.x - 96.0, 960.0)
	if hl_count > 0:
		var gap_x: float = 16.0
		var max_row_w: float = minf(vs.x - 76.0, 1060.0)
		var card_w: float = clampf((max_row_w - gap_x * float(hl_count - 1)) / float(hl_count), 220.0, 340.0)
		var total_w: float = card_w * float(hl_count) + gap_x * float(hl_count - 1)
		hl_total_w = total_w
		var start_x: float = cx - total_w * 0.5
		var card_bg_col: Color = Color(ThemeFactory.COL_DARK_SURFACE.r, ThemeFactory.COL_DARK_SURFACE.g, ThemeFactory.COL_DARK_SURFACE.b, 0.90)
		for hi in range(hl_count):
			var pc: PanelContainer = PanelContainer.new()
			pc.set_anchors_preset(Control.PRESET_TOP_LEFT)
			pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pc.custom_minimum_size = Vector2(card_w, 96.0)
			pc.modulate.a = 0.0
			pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(card_bg_col, era_tint, 10, 2, 16, 12, 8))
			var vb: VBoxContainer = VBoxContainer.new()
			vb.add_theme_constant_override("separation", 6)
			vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pc.add_child(vb)
			var idx_l: Label = _mk_label("0%d · 时代脉搏" % (hi + 1), ThemeFactory.FONT_META, ThemeFactory.COL_BRAND_GOLD_HI, true)
			vb.add_child(idx_l)
			var body_l: Label = _mk_label(highlights[hi], ThemeFactory.FONT_BODY, ThemeFactory.COL_BRAND_CREAM_TEXT, false)
			body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body_l.custom_minimum_size = Vector2(maxf(120.0, card_w - 36.0), 0.0)
			vb.add_child(body_l)
			_stage.add_child(pc)
			pc.reset_size()
			max_card_h = maxf(max_card_h, pc.get_combined_minimum_size().y)
			hl_cards.append(pc)
		for hi2 in range(hl_count):
			var pc2: PanelContainer = hl_cards[hi2]
			pc2.custom_minimum_size = Vector2(card_w, max_card_h)
			pc2.reset_size()
			pc2.position = Vector2(start_x + float(hi2) * (card_w + gap_x), next_y + 16.0)
			pc2.pivot_offset = pc2.size * 0.5

	# 根据实际排版自适应设置局部暗角卡片边界
	var content_bottom: float = next_y + (max_card_h if hl_count > 0 else 0.0)
	var bd_w: float = clampf(maxf(hl_total_w + 56.0, 620.0), 480.0, vs.x - 36.0)
	var bd_top: float = maxf(18.0, content_top - 22.0)
	var bd_h: float = clampf((content_bottom + 24.0) - bd_top, 180.0, vs.y - bd_top - 44.0)
	read_backdrop.position = Vector2(cx - bd_w * 0.5, bd_top)
	read_backdrop.size = Vector2(bd_w, bd_h)

	# 8. 底部跳过提示
	var skip_lbl: Label = _mk_label("点击任意处或按 ESC 跳过", ThemeFactory.FONT_META, ThemeFactory.COL_BRAND_CREAM_TEXT, false)
	skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skip_lbl.add_theme_color_override("font_outline_color", ThemeFactory.COL_DARK_CARD)
	skip_lbl.add_theme_constant_override("outline_size", 4)
	_place_center(skip_lbl, cx, minf(vs.y - 38.0, bd_top + bd_h + 12.0), minf(vs.x - 80.0, 420.0))
	skip_lbl.modulate.a = 0.0
	_stage.add_child(skip_lbl)

	# 9. 演出时间轴（严格受 MAX_SHOW_SECONDS 约束）
	var total_show: float = minf(SHOW_ERA_TRANSITION, MAX_SHOW_SECONDS)
	var shift_sfx: String = era_shift_sfx_for_year(to_year)
	var tw: Tween = _new_tween()
	var elapsed: float = 0.0
	tw.tween_property(_scrim, "modulate:a", 0.68, 0.16)
	tw.parallel().tween_property(wash, "modulate:a", 1.0, 0.34)
	tw.parallel().tween_property(read_backdrop, "modulate:a", 1.0, 0.28)
	if banner_tr != null:
		tw.parallel().tween_property(banner_tr, "modulate:a", 0.90, 0.42)
		tw.parallel().tween_property(banner_tr, "scale", Vector2(1.10, 1.10), maxf(1.2, total_show - 0.16)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var dust_fn: Callable = func(v: float) -> void:
		dust.progress = v
		dust.queue_redraw()
	tw.parallel().tween_method(dust_fn, 0.0, 1.0, minf(2.6, total_show - 0.2))
	tw.parallel().tween_callback(_play_sfx.bind(shift_sfx)).set_delay(0.08)
	elapsed += 0.16

	tw.tween_property(badge, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(badge, "modulate:a", 1.0, 0.18)
	tw.parallel().tween_property(year_lbl, "scale", Vector2.ONE, 0.26).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(year_lbl, "modulate:a", 1.0, 0.18).set_delay(0.06)
	var year_roll_fn: Callable = func(yv: float) -> void:
		year_lbl.text = "%d  →  %d" % [from_year, int(round(yv))]
	tw.parallel().tween_method(year_roll_fn, float(from_year), float(to_year), 0.48).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elapsed += 0.56

	# 年份落定瞬间弹跳放大！
	tw.tween_property(year_lbl, "scale", Vector2(1.18, 1.18), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(year_lbl, "scale", Vector2.ONE, 0.19).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ttl_lbl, "position:y", ttl_y, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ttl_lbl, "modulate:a", 1.0, 0.20)
	if sub_lbl != null:
		tw.parallel().tween_property(sub_lbl, "modulate:a", 1.0, 0.22).set_delay(0.06)
	elapsed += 0.30

	for ci in range(hl_cards.size()):
		var hcard: PanelContainer = hl_cards[ci]
		var cdly: float = 0.09 * float(ci)
		tw.parallel().tween_property(hcard, "position:y", next_y, 0.24).set_delay(cdly).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(hcard, "modulate:a", 1.0, 0.20).set_delay(cdly)
	tw.parallel().tween_property(skip_lbl, "modulate:a", 0.92, 0.22).set_delay(0.18)
	elapsed += 0.24 + 0.09 * float(maxi(0, hl_cards.size() - 1))

	tw.tween_interval(maxf(0.0, total_show - elapsed))
	tw.tween_callback(_finish_show)


# ==============================================================================
# 内部实现
# ==============================================================================

func _begin_show() -> bool:
	if DisplayServer.get_name() == "headless" and not allow_headless_preview:
		return false
	if _stage == null or _scrim == null:
		return false
	_end_show()
	_playing = true
	_non_blocking = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true
	_clear_stage()
	# 显式铺满视口：overlay 直接挂在 CanvasLayer 下，仅设 anchors 不会自动拉伸，
	# 遮罩（_scrim）若是 0×0 就完全不显示，演出文字会直接叠在明亮的城市画面上、对比度极差。
	var vs_full: Vector2 = _vp()
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size = vs_full
	_scrim.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_scrim.position = Vector2.ZERO
	_scrim.size = vs_full
	_scrim.visible = true
	_scrim.modulate.a = 0.0
	return true


func _end_show() -> void:
	# 外部打断路径（点击 / 按键 / 新演出开始）：此处不在 Tween 回调栈内，可直接 kill
	_teardown()
	_kill_tween()


func _finish_show() -> void:
	# 作为 Tween 的收尾回调执行：不能在 Tween 自身迭代过程中 kill 自己，
	# 因此先把引用摘掉并回收舞台，再延后一帧做最终 kill（保证不留悬空 Tween）。
	_teardown()
	var tw: Tween = _tween
	_tween = null
	if tw != null and tw.is_valid():
		call_deferred("_kill_tween_ref", tw)


func _kill_tween_ref(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()


func _teardown() -> void:
	_playing = false
	# 保留图集动画缓存仅复位暂停，避免每次播放都重新构造 70 张 AtlasTexture
	if _gala_anim_cache != null:
		_gala_anim_cache.pause = true
		_gala_anim_cache.current_frame = 0
	if _ipo_anim_cache != null:
		_ipo_anim_cache.pause = true
		_ipo_anim_cache.current_frame = 0
	_clear_stage()
	if _scrim != null:
		_scrim.visible = false
		_scrim.modulate.a = 0.0
	visible = false


func _kill_tween() -> void:
	var tw: Tween = _tween
	_tween = null
	if tw != null and tw.is_valid():
		tw.kill()


func _new_tween() -> Tween:
	_kill_tween()
	var tw: Tween = create_tween()
	_tween = tw
	return tw


func _clear_stage() -> void:
	if _stage == null:
		return
	for ch in _stage.get_children():
		_stage.remove_child(ch)
		ch.queue_free()


func _play_sfx(kind: String) -> void:
	if audio == null:
		return
	audio.play_sfx(kind)


func _vp() -> Vector2:
	return get_viewport_rect().size


func _mk_label(text: String, font_px: int, col: Color, bold: bool) -> Label:
	var l: Label = UiWidgets.make_label(text, font_px, col, bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _mk_pill(text: String, bg: Color, fg: Color) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, bg.darkened(0.24), 11, 1, 16, 5))
	var l: Label = _mk_label(text, 13, fg, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


func _place_center(l: Label, center_x: float, top_y: float, width: float) -> void:
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	l.size = Vector2(width, l.get_combined_minimum_size().y + 2.0)
	l.position = Vector2(center_x - l.size.x * 0.5, top_y)


func _trim(s: String, max_chars: int) -> String:
	if s.length() <= max_chars:
		return s
	return s.left(max_chars) + "…"


func _input(event: InputEvent) -> void:
	# 演出随时可跳过：点击任意位置 / Esc / 空格 / 回车（非阻塞轻量横幅绝不拦截下方按钮点击）
	if not _playing or _non_blocking:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_end_show()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_ESCAPE or k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
			_end_show()
			get_viewport().set_input_as_handled()
