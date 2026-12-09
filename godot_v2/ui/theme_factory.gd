class_name ThemeFactory
extends RefCounted

# 建筑图集编辑风配色系统（1:1 对齐千人小镇实景 #F6F5F0 暖白纸底 + #2E3A34 墨绿炭灰字 + #3A6352 鼠尾草绿强调）
const COL_SURFACE: Color = Color("#FAF9F5")
const COL_SURFACE_ALT: Color = Color("#EFECE4")
const COL_SURFACE_SOFT: Color = Color("#E7E4DA")
const COL_SURFACE_HOVER: Color = Color("#EAE5D9")
const COL_MODAL_CANVAS: Color = Color("#F6F5F0")
const COL_CARD_BORDER: Color = Color("#DDDAD0")
const COL_BORDER: Color = Color("#CBC7BC")
const COL_BORDER_LIGHT: Color = Color("#E5E2D8")

# 品牌核心色（炭绿墨色 + 建筑鼠尾草绿 + 暖金/朱砂语义色）
const COL_BRAND_NAVY: Color = Color("#2E3B35")
const COL_BRAND_NAVY_RAISED: Color = Color("#394A42")
const COL_BRAND_NAVY_HOVER: Color = Color("#465B51")
const COL_BRAND_GOLD_HI: Color = Color("#D69E36")
const COL_BRAND_CINNABAR: Color = Color("#B94A3B")
const COL_BRAND_CREAM_TEXT: Color = Color("#FAF9F5")

# PC 单机大亨级半透明磨砂炭墨浮岛 HUD 材质（呼应 3D 暖石/炭黑/香槟金城市色板，零网页白边）
const COL_HUD_BG: Color = Color(0.102, 0.125, 0.118, 0.86)
const COL_HUD_SURFACE: Color = Color(0.155, 0.188, 0.176, 0.88)
const COL_HUD_SURFACE_HOVER: Color = Color(0.215, 0.258, 0.240, 0.94)
const COL_HUD_BORDER: Color = Color(0.84, 0.80, 0.72, 0.24)
const COL_HUD_GOLD_BORDER: Color = Color(0.84, 0.69, 0.42, 0.56)
const COL_HUD_TEXT: Color = Color("#F4F1EA")
const COL_HUD_MUTED: Color = Color("#AEB7B2")
const COL_GOLD: Color = Color("#B88228")
const COL_GOLD_LIGHT: Color = Color("#D9A648")
const COL_GOLD_DARK: Color = Color("#855A16")

# 1984 经典报刊纸面色板（《中关村商报》）
const COL_NEWSPRINT: Color = Color("#F5EFE0")
const COL_NEWSPRINT_CARD: Color = Color("#FBF7EC")
const COL_NEWSPRINT_RULE: Color = Color("#C9BEA8")
const COL_NEWSPRINT_INK: Color = Color("#241F1C")
const COL_NEWSPRINT_CRIMSON: Color = Color("#8B1A1E")

# 语义色（千人小镇鼠尾草墨绿主强调 + 建筑柔和语义色）
const COL_PRIMARY: Color = Color("#386352")
const COL_PRIMARY_HOVER: Color = Color("#274C3E")
const COL_PRIMARY_SOFT: Color = Color("#DCE6DA")

const COL_AMBER: Color = Color("#B87D24")
const COL_AMBER_HOVER: Color = Color("#7A4E0F")
const COL_AMBER_SOFT: Color = Color("#F9F1DF")

const COL_GREEN: Color = Color("#2F7A52")
const COL_GREEN_DARK: Color = Color("#205C3C")
const COL_GREEN_SOFT: Color = Color("#E1EFE6")

const COL_RED: Color = Color("#B84739")
const COL_RED_DARK: Color = Color("#913327")
const COL_RED_SOFT: Color = Color("#F7E6E3")

const COL_PURPLE: Color = Color("#5C5F8F")
const COL_PURPLE_SOFT: Color = Color("#ECECF4")

const COL_TEAL: Color = Color("#386352")
const COL_TEXT: Color = Color("#2E3B35")
const COL_TEXT_SUB: Color = Color("#4E5A54")
const COL_MUTED: Color = Color("#6D7771")

static var _cached_font: Font = null
static var _cached_bold_font: Font = null
static var _icon_cache: Dictionary = {}
static var _art_cache: Dictionary = {}
static var _shader_mat_cache: Dictionary = {}


# 界面共享 Shader 材质（按名称缓存，同类控件共用一个实例）。文件缺失时返回 null，调用方保持无材质即可。
static func get_ui_shader_material(shader_name: String) -> ShaderMaterial:
	if _shader_mat_cache.has(shader_name):
		return _shader_mat_cache[shader_name]
	var path: String = "res://assets/shaders/%s.gdshader" % shader_name
	if not ResourceLoader.exists(path):
		return null
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = load(path)
	_shader_mat_cache[shader_name] = sm
	return sm


const FEMALE_STAFF_PORTRAITS: Array = [5, 6, 8, 10, 13, 15, 18]
const MALE_STAFF_PORTRAITS: Array = [0, 1, 2, 3, 4, 7, 9, 11, 12, 14, 16, 17]
const MALE_YOUNG_PORTRAITS: Array = [0, 1, 7, 9, 11, 16, 17]
const LEGEND_PORTRAIT_BY_NAME: Dictionary = {
	"谢伯川": 0,
	"方凌霄": 1,
	"陆承远": 2,
	"严光华": 3,
	"顾明涛": 4,
	"纪永安": 12,
	"韩振钧": 14,
	"宋志明": 7,
	"秦怀先": 3,
}


static func _load_art(rel_path: String) -> Texture2D:
	if _art_cache.has(rel_path):
		return _art_cache[rel_path]
	var full: String = "res://assets/art/" + rel_path
	if ResourceLoader.exists(full):
		var tex: Texture2D = load(full)
		_art_cache[rel_path] = tex
		return tex
	return null


static func _load_branding(fname: String) -> Texture2D:
	var key: String = "branding/" + fname
	if _art_cache.has(key):
		return _art_cache[key]
	var full: String = "res://assets/branding/" + fname
	if ResourceLoader.exists(full):
		var tex: Texture2D = load(full)
		if tex != null:
			_art_cache[key] = tex
			return tex
	var abs_p: String = ProjectSettings.globalize_path(full)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			var itex: Texture2D = ImageTexture.create_from_image(img)
			_art_cache[key] = itex
			return itex
	return null


static func get_brand_emblem_tex() -> Texture2D:
	return _load_branding("app_icon.png")


static func get_brand_logo_wide_tex() -> Texture2D:
	return _load_branding("brand_logo_wide.png")


static func get_title_key_art_tex() -> Texture2D:
	return _load_art("title_key_art_v2.png")


static func get_intro_scroll_tex() -> Texture2D:
	var tex: Texture2D = _load_art("intro_scroll_v2.png")
	if tex != null:
		return tex
	return get_title_key_art_tex()


static func get_office_bg_tex(tier: int = 2) -> Texture2D:
	if tier <= 1:
		var t1: Texture2D = _load_art("office/office_tier1_bg.png")
		if t1 != null:
			return t1
	elif tier >= 3:
		var t3: Texture2D = _load_art("office/office_tier3_bg.png")
		if t3 != null:
			return t3
	return _load_art("office/office_hq_bg.png")


static func get_era_banner_tex(year: int) -> Texture2D:
	if year < 1990:
		return _load_art("banners/era_1980s.png")
	if year < 2000:
		return _load_art("banners/era_1990s.png")
	if year < 2020:
		return _load_art("banners/era_2000s.png")
	return _load_art("banners/era_2020s.png")


static func get_office_char_tex(char_key: String) -> Texture2D:
	return _load_art("characters/%s.png" % char_key)


static func get_product_tex(category_id: int) -> Texture2D:
	var cid: int = 15 if category_id == 14 else clampi(category_id, 0, 20)
	var tex: Texture2D = _load_art("products/cat_%d.png" % cid)
	if tex != null:
		return tex
	return _load_art("products/cat_0.png")


static func get_protagonist_portrait(protag_id: String) -> Texture2D:
	var tex: Texture2D = _load_art("portraits/protag_%s.png" % protag_id)
	if tex != null:
		return tex
	return _load_art("portraits/protag_speculator.png")


static func get_staff_portrait(member: Dictionary) -> Texture2D:
	var nm: String = String(member.get("name", ""))
	if LEGEND_PORTRAIT_BY_NAME.has(nm):
		return _load_art("portraits/staff_%02d.png" % int(LEGEND_PORTRAIT_BY_NAME[nm]))
	var tid: int = absi(int(member.get("id", 0)))
	var gender: String = String(member.get("gender", "男"))
	var age: int = int(member.get("age", 28))
	var pool: Array = FEMALE_STAFF_PORTRAITS if gender == "女" else (MALE_YOUNG_PORTRAITS if age <= 34 else MALE_STAFF_PORTRAITS)
	var pick: int = int(pool[tid % pool.size()])
	return _load_art("portraits/staff_%02d.png" % pick)


static func get_building_tex_for_landmark(lm: Dictionary, built_role: String = "") -> Texture2D:
	var lid: int = int(lm.get("id", 0))
	if bool(lm.get("is_vacant_plot", false)):
		var r_eff: String = built_role
		if r_eff.is_empty():
			var zt: String = String(lm.get("zone_type", "mixed"))
			r_eff = "factory" if zt == "factory" else ("lab" if zt == "rd_office" else ("store" if zt == "mall" else "hq"))
		match r_eff:
			"factory":
				return _load_art("buildings/bldg_v2_factory_campus.png")
			"lab":
				return _load_art("buildings/bldg_v2_rd_tower.png")
			"store":
				return _load_art("buildings/bldg_v2_mall_flagship.png")
			_:
				return _load_art("buildings/bldg_ai_campus.png" if lid % 2 == 1 else "buildings/bldg_twintower.png")
	match lid:
		0:
			return _load_art("buildings/bldg_v2_mall_flagship.png")   # 硅街电子城 (12F 商业卖场)
		1:
			return _load_art("buildings/bldg_v2_startup_hq.png")      # 海淀创业小楼 (8F 1984起步总部)
		2:
			return _load_art("buildings/bldg_v2_factory_campus.png")  # 西郊微电子工场 (4F 电子工厂)
		3:
			return _load_art("buildings/bldg_v2_rd_tower.png")        # 燕园智研大厦 (18F 科研软件园)
		4:
			return _load_art("buildings/bldg_bank_hq.png")            # 昆仑实业大厦 (20F 企业总部)
		5:
			return _load_art("buildings/bldg_office.png")             # 知春商办中心 (14F 商办)
		6:
			return _load_art("buildings/bldg_electronics_mart.png")   # 星火数码广场 (17F 电子卖场)
		7:
			return _load_art("buildings/bldg_plaza.png")              # 京华科技商厦 (24F 大型电子商城)
		8:
			return _load_art("buildings/bldg_shop.png")               # 海淀科贸大楼 (16F 综合商办)
		9:
			return _load_art("buildings/bldg_university.png")         # 学院路创新中心 (22F 科研院所)
		10:
			return _load_art("buildings/bldg_twintower.png")          # 环宇科创中心 (22F 涉外甲级总部)
		11:
			return _load_art("buildings/bldg_ai_campus.png")          # 凌云商业广场 (25F 旗舰商业综合体)
		12:
			return _load_art("buildings/bldg_software.png")           # 天枢科技广场 (26F 现代玻璃幕墙旗舰地标)
		13:
			return _load_art("buildings/bldg_factory.png")            # 永丰精密制造园 (5F 大型制造基地)
		18:
			return _load_art("buildings/bldg_plaza.png")              # 知春数码大世界 (10F 西岸电子卖场)
		19:
			return _load_art("buildings/bldg_electronics_mart.png")   # 白颐路数码大市场 (12F 西岸数码大市场)
	return _load_art("buildings/bldg_v2_startup_hq.png")


static func _try_load_bundled_font(candidates: Array) -> Font:
	for p_str in candidates:
		var path: String = String(p_str)
		if ResourceLoader.exists(path):
			var f: Font = load(path) as Font
			if f != null:
				return f
	return null


static func _try_load_variable_font(path: String, weight: int) -> Font:
	if not ResourceLoader.exists(path):
		return null
	var base: Font = load(path) as Font
	if base == null:
		return null
	var fv: FontVariation = FontVariation.new()
	fv.base_font = base
	var ts: TextServer = TextServerManager.get_primary_interface()
	var wght_tag: int = ts.name_to_tag("wght") if ts != null else 2003265652
	fv.variation_opentype = {wght_tag: weight}
	return fv


static func get_cjk_font() -> Font:
	if _cached_font == null:
		var bundled: Font = _try_load_bundled_font([
			"res://assets/fonts/cjk_regular.ttf",
			"res://assets/fonts/cjk_regular.otf",
			"res://assets/fonts/NotoSansSC-Regular.otf",
			"res://assets/fonts/NotoSansSC-Regular.ttf",
		])
		if bundled == null:
			bundled = _try_load_variable_font("res://assets/fonts/NotoSansSC-VF.ttf", 500)
		if bundled != null:
			_cached_font = bundled
			return _cached_font
		var sf: SystemFont = SystemFont.new()
		sf.font_names = PackedStringArray([
			"Microsoft YaHei UI",
			"Microsoft YaHei",
			"PingFang SC",
			"Noto Sans CJK SC",
			"Source Han Sans SC",
			"WenQuanYi Micro Hei",
			"SimHei",
			"Segoe UI",
			"Arial",
		])
		sf.font_weight = 500
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		sf.hinting = TextServer.HINTING_LIGHT
		sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_cached_font = sf
	return _cached_font


static func get_bold_font() -> Font:
	if _cached_bold_font == null:
		var bundled_b: Font = _try_load_bundled_font([
			"res://assets/fonts/cjk_bold.ttf",
			"res://assets/fonts/cjk_bold.otf",
			"res://assets/fonts/NotoSansSC-Bold.otf",
			"res://assets/fonts/NotoSansSC-Bold.ttf",
		])
		if bundled_b == null:
			bundled_b = _try_load_variable_font("res://assets/fonts/NotoSansSC-VF.ttf", 700)
		if bundled_b != null:
			_cached_bold_font = bundled_b
			return _cached_bold_font
		var sfb: SystemFont = SystemFont.new()
		sfb.font_names = PackedStringArray([
			"Microsoft YaHei UI",
			"Microsoft YaHei",
			"PingFang SC",
			"Noto Sans CJK SC",
			"Source Han Sans SC",
			"WenQuanYi Micro Hei",
			"SimHei",
		])
		sfb.font_weight = 700
		sfb.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		sfb.hinting = TextServer.HINTING_LIGHT
		sfb.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_cached_bold_font = sfb
	return _cached_bold_font


static func get_icon(icon_name: String) -> Texture2D:
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name]
	var png_path: String = "res://assets/ui/icon_%s.png" % icon_name
	if ResourceLoader.exists(png_path):
		var tex_p: Texture2D = load(png_path)
		_icon_cache[icon_name] = tex_p
		return tex_p
	var path: String = "res://assets/ui/%s.svg" % icon_name
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		_icon_cache[icon_name] = tex
		return tex
	return null


static func build_app_theme() -> Theme:
	var th: Theme = Theme.new()
	var font: Font = get_cjk_font()
	th.default_font = font
	th.default_font_size = 14

	th.set_color("font_color", "Label", COL_TEXT)
	th.set_color("font_color", "Button", COL_TEXT)
	th.set_color("font_hover_color", "Button", COL_BRAND_NAVY)
	th.set_color("font_pressed_color", "Button", COL_BRAND_NAVY)
	th.set_color("font_disabled_color", "Button", Color("#7C766A"))
	th.set_color("font_color", "LineEdit", COL_TEXT)
	th.set_color("font_placeholder_color", "LineEdit", Color("#8E877A"))
	th.set_color("caret_color", "LineEdit", COL_PRIMARY)
	th.set_color("default_color", "RichTextLabel", COL_TEXT)
	th.set_color("font_color", "TooltipLabel", COL_HUD_TEXT)

	th.set_stylebox("normal", "Button", make_box(COL_SURFACE, COL_BORDER, 7, 1, 12, 7, 0))
	th.set_stylebox("hover", "Button", make_box(COL_SURFACE_HOVER, COL_PRIMARY, 7, 1, 12, 7, 0))
	th.set_stylebox("pressed", "Button", make_box(COL_PRIMARY_SOFT, COL_PRIMARY_HOVER, 7, 1, 12, 7, 0))
	th.set_stylebox("disabled", "Button", make_box(COL_SURFACE_SOFT, COL_BORDER_LIGHT, 7, 1, 12, 7, 0))
	var focus_sb: StyleBoxFlat = make_box(Color(0, 0, 0, 0), COL_GOLD_LIGHT, 7, 2, 0, 0, 0)
	focus_sb.expand_margin_left = 2
	focus_sb.expand_margin_right = 2
	focus_sb.expand_margin_top = 2
	focus_sb.expand_margin_bottom = 2
	th.set_stylebox("focus", "Button", focus_sb)

	th.set_stylebox("panel", "PanelContainer", make_box(COL_SURFACE, COL_CARD_BORDER, 10, 1, 14, 12, 0))
	th.set_stylebox("normal", "LineEdit", make_box(COL_SURFACE, COL_BORDER, 7, 1, 12, 8))
	th.set_stylebox("focus", "LineEdit", make_box(Color.WHITE, COL_PRIMARY, 7, 2, 12, 8))
	var tip_sb: StyleBoxFlat = make_box(Color(0.102, 0.125, 0.118, 0.96), COL_HUD_GOLD_BORDER, 8, 1, 11, 7, 8)
	tip_sb.shadow_color = Color(0.06, 0.05, 0.04, 0.36)
	th.set_stylebox("panel", "TooltipPanel", tip_sb)

	# 暖石建筑风高辨识细滚动条（确保长弹窗一眼感知可滚动）
	var sb_grab: StyleBoxFlat = make_box(Color("#BDB6A6"), Color(0, 0, 0, 0), 4, 0, 0, 0)
	var sb_grab_h: StyleBoxFlat = make_box(Color("#8E8574"), Color(0, 0, 0, 0), 4, 0, 0, 0)
	var sb_grab_p: StyleBoxFlat = make_box(COL_PRIMARY, Color(0, 0, 0, 0), 4, 0, 0, 0)
	var sb_track: StyleBoxFlat = make_box(Color("#EAE5DA"), Color("#DDD7C9"), 4, 1, 4, 2)
	th.set_stylebox("grabber", "VScrollBar", sb_grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_h)
	th.set_stylebox("grabber_pressed", "VScrollBar", sb_grab_p)
	th.set_stylebox("scroll", "VScrollBar", sb_track)

	# 进度条与滑条：暖石轨道 + 鼠尾草墨绿填充
	th.set_stylebox("background", "ProgressBar", make_box(Color("#E3DDD0"), Color("#D2CBB9"), 3, 1, 0, 0))
	th.set_stylebox("fill", "ProgressBar", make_box(COL_PRIMARY, Color(0, 0, 0, 0), 3, 0, 0, 0))

	th.set_stylebox("slider", "HSlider", make_box(Color("#D9D2C4"), Color(0, 0, 0, 0), 3, 0, 0, 3))
	th.set_stylebox("grabber_area", "HSlider", make_box(COL_PRIMARY, Color(0, 0, 0, 0), 3, 0, 0, 3))
	th.set_stylebox("grabber_area_highlight", "HSlider", make_box(COL_PRIMARY_HOVER, Color(0, 0, 0, 0), 3, 0, 0, 3))
	th.set_icon("grabber", "HSlider", _make_slider_grabber(COL_PRIMARY, Color("#FFFDF8")))
	th.set_icon("grabber_highlight", "HSlider", _make_slider_grabber(COL_GOLD_DARK, Color("#FFFDF8")))
	th.set_icon("grabber_disabled", "HSlider", _make_slider_grabber(COL_BORDER, Color("#F5F1E8")))
	return th


static func _make_slider_grabber(fill: Color, ring: Color) -> ImageTexture:
	var sz: int = 16
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) - c, float(y) - c).length()
			if d <= 5.2:
				img.set_pixel(x, y, fill)
			elif d <= 6.8:
				img.set_pixel(x, y, ring)
			elif d <= 7.6:
				var a: float = clampf((7.6 - d) / 0.8, 0.0, 1.0)
				img.set_pixel(x, y, Color(fill.r, fill.g, fill.b, a * 0.55))
	return ImageTexture.create_from_image(img)


static func make_box(
	bg: Color,
	border: Color = Color(0, 0, 0, 0),
	radius: int = 10,
	border_w: int = 1,
	pad_x: int = 12,
	pad_y: int = 8,
	shadow: int = 0
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w if border.a > 0.01 else 0)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	if shadow > 0:
		# DESIGN.md 暖调投影原则：羊皮纸底面一律使用暖炭橄榄阴影，杜绝冷蓝发灰脏边
		sb.shadow_color = Color(0.14, 0.12, 0.09, 0.10)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, maxf(2.0, float(shadow) * 0.42))
	return sb


static func make_tab_track_box() -> StyleBoxFlat:
	# DESIGN.md 统一分段页签轨道（10px 圆角暖麻底 + 1px 细边，与内部 7px 象牙浮起页签和谐嵌套）
	return make_box(COL_SURFACE_SOFT, COL_BORDER_LIGHT, 10, 1, 5, 4, 0)


static func make_hud_island_box(gold_accent: bool = false, radius: int = 11, pad_x: int = 10, pad_y: int = 5, shadow: int = 14) -> StyleBoxFlat:
	var sb: StyleBoxFlat = make_box(COL_HUD_BG, COL_HUD_GOLD_BORDER if gold_accent else COL_HUD_BORDER, radius, 1, pad_x, pad_y, shadow)
	if gold_accent:
		sb.border_width_top = 2
	sb.shadow_color = Color(0.03, 0.05, 0.04, 0.38)
	sb.shadow_offset = Vector2(0, 5)
	return sb


static func make_bevel_box(
	bg: Color,
	border: Color,
	radius: int = 10,
	bevel_bottom: int = 3,
	pad_x: int = 14,
	pad_y: int = 8,
	shadow: int = 3
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = make_box(bg, border, radius, 1, pad_x, pad_y, shadow)
	sb.border_width_bottom = maxi(1, bevel_bottom)
	return sb


# 按钮角色路由：不论调用方传入何种面板色，均归一到 4 种品牌角色，让玩家一眼读懂「主操作 / 次操作 / 确认收益 / 风险操作」
# gold：鎏金主按钮（墨蓝字） · navy：墨蓝次按钮（金边米白字） · positive：墨绿确认 · danger：朱砂危险
static func button_role_for(c: Color) -> String:
	if c.s < 0.22:
		return "navy"
	var hdeg: float = c.h * 360.0
	if hdeg >= 18.0 and hdeg < 58.0:
		return "gold"
	if hdeg >= 75.0 and hdeg < 165.0:
		return "positive"
	if hdeg < 18.0 or hdeg >= 335.0:
		return "danger"
	return "navy"


static func style_role_button(btn: Button, role: String, radius: int = 7) -> void:
	# DESIGN.md 统一 7px 控件圆角与 4 角色严格语义分色：
	# gold = 哑光黄铜（高价值成交/升级/招标/发布会）· positive = 深鼠尾草绿（日常主确认/补货/排产）· navy = 炭绿墨（结构导航）· danger = 朱砂红
	var rr: int = clampi(radius, 6, 8)
	var bg: Color = COL_BRAND_NAVY
	var hov: Color = COL_BRAND_NAVY_HOVER
	var edge: Color = COL_BRAND_NAVY.darkened(0.08)
	var txt: Color = Color("#F8F6F0")
	match role:
		"gold":
			bg = Color("#B57D24")
			hov = Color("#9A681A")
			edge = Color("#8C5D15")
			txt = Color("#FFFDF8")
		"positive":
			bg = Color("#2F5E4E")
			hov = Color("#23493C")
			edge = Color("#204237")
			txt = Color("#FAF9F5")
		"danger":
			bg = Color("#B44538")
			hov = Color("#94362B")
			edge = Color("#873026")
			txt = Color("#FFF7F5")
		"secondary":
			bg = COL_SURFACE_ALT
			hov = COL_SURFACE_HOVER
			edge = COL_BORDER
			txt = COL_TEXT
	var sb_n: StyleBoxFlat = make_box(bg, edge, rr, 1, 13, 7, 1)
	sb_n.shadow_color = Color(0.14, 0.12, 0.09, 0.12)
	var sb_h: StyleBoxFlat = make_box(hov, hov.darkened(0.08), rr, 1, 13, 7, 2)
	sb_h.shadow_color = Color(0.14, 0.12, 0.09, 0.16)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.14), bg.darkened(0.18), rr, 1, 13, 7, 0))
	btn.add_theme_stylebox_override("disabled", make_box(COL_SURFACE_SOFT, COL_BORDER_LIGHT, rr, 1, 13, 7, 0))
	btn.add_theme_color_override("font_color", txt)
	btn.add_theme_color_override("font_hover_color", txt)
	btn.add_theme_color_override("font_pressed_color", txt)
	btn.add_theme_color_override("font_disabled_color", Color("#7C766A"))
	btn.add_theme_color_override("icon_normal_color", Color.WHITE)
	btn.add_theme_color_override("icon_hover_color", Color(1.08, 1.08, 1.08, 1.0))
	btn.add_theme_color_override("icon_pressed_color", Color(0.92, 0.92, 0.92, 1.0))
	btn.add_theme_color_override("icon_disabled_color", Color(0.75, 0.75, 0.75, 0.45))


static func style_accent_button(btn: Button, bg: Color, hover: Color, text_col: Color = Color.WHITE, radius: int = 7) -> void:
	style_role_button(btn, button_role_for(bg), clampi(radius, 6, 8))


static func style_ghost_button(btn: Button, accent: Color = COL_PRIMARY, radius: int = 7) -> void:
	var is_danger: bool = button_role_for(accent) == "danger"
	var hov_c: Color = COL_RED_DARK if is_danger else COL_PRIMARY_HOVER
	var rr: int = clampi(radius, 6, 8)
	var edge_c: Color = Color("#D8A69E") if is_danger else COL_BORDER
	btn.add_theme_stylebox_override("normal", make_box(COL_SURFACE, edge_c, rr, 1, 11, 6, 0))
	btn.add_theme_stylebox_override("hover", make_box(COL_RED_SOFT if is_danger else COL_SURFACE_HOVER, COL_RED if is_danger else COL_PRIMARY, rr, 1, 11, 6, 0))
	btn.add_theme_stylebox_override("pressed", make_box(COL_PRIMARY_SOFT, hov_c, rr, 1, 11, 6, 0))
	btn.add_theme_stylebox_override("disabled", make_box(COL_SURFACE_ALT, COL_BORDER_LIGHT, rr, 1, 11, 6, 0))
	btn.add_theme_color_override("font_color", COL_RED if is_danger else COL_TEXT)
	btn.add_theme_color_override("font_hover_color", hov_c)
	btn.add_theme_color_override("font_pressed_color", hov_c)
	btn.add_theme_color_override("font_disabled_color", Color("#7C766A"))
	btn.add_theme_color_override("icon_normal_color", Color.WHITE)
	btn.add_theme_color_override("icon_hover_color", Color(1.08, 1.08, 1.08, 1.0))


static func style_outlined_button(btn: Button, accent: Color = COL_PRIMARY, radius: int = 7) -> void:
	var rr: int = clampi(radius, 6, 8)
	btn.add_theme_stylebox_override("normal", make_box(COL_SURFACE, Color("#B7AFA0"), rr, 1, 11, 6, 0))
	btn.add_theme_stylebox_override("hover", make_box(COL_SURFACE_HOVER, COL_PRIMARY, rr, 1, 11, 6, 0))
	btn.add_theme_stylebox_override("pressed", make_box(COL_PRIMARY_SOFT, COL_PRIMARY_HOVER, rr, 1, 11, 6, 0))
	btn.add_theme_stylebox_override("disabled", make_box(COL_SURFACE_SOFT, COL_BORDER_LIGHT, rr, 1, 11, 6, 0))
	btn.add_theme_color_override("font_color", COL_PRIMARY)
	btn.add_theme_color_override("font_hover_color", COL_PRIMARY_HOVER)
	btn.add_theme_color_override("font_pressed_color", COL_PRIMARY_HOVER)
	btn.add_theme_color_override("font_disabled_color", Color("#7C766A"))
	btn.add_theme_color_override("icon_normal_color", Color.WHITE)
	btn.add_theme_color_override("icon_hover_color", Color(1.08, 1.08, 1.08, 1.0))


static func style_hud_button(btn: Button, accent: Color = COL_PRIMARY, radius: int = 6, pad_x: int = 9, pad_y: int = 5) -> void:
	# PC 模拟经营半透明磨砂炭墨按钮（克制香槟金/暖白高光，无页游厚描边）
	var is_danger: bool = button_role_for(accent) == "danger"
	var rr: int = clampi(radius, 4, 8)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", make_box(COL_HUD_SURFACE, COL_HUD_BORDER if not is_danger else Color(0.80, 0.36, 0.32, 0.55), rr, 1, pad_x, pad_y, 0))
	btn.add_theme_stylebox_override("hover", make_box(COL_HUD_SURFACE_HOVER if not is_danger else Color(0.45, 0.16, 0.14, 0.92), COL_HUD_GOLD_BORDER if not is_danger else Color("#E57368"), rr, 1, pad_x, pad_y, 0))
	btn.add_theme_stylebox_override("pressed", make_box(COL_HUD_BG, COL_GOLD_LIGHT, rr, 1, pad_x, pad_y, 0))
	btn.add_theme_stylebox_override("disabled", make_box(Color(0.12, 0.14, 0.13, 0.45), Color(0.8, 0.8, 0.75, 0.12), rr, 1, pad_x, pad_y, 0))
	btn.add_theme_color_override("font_color", Color("#F8B4AC") if is_danger else COL_HUD_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD_LIGHT)
	btn.add_theme_color_override("font_disabled_color", Color("#6A7470"))
	btn.add_theme_color_override("icon_normal_color", Color.WHITE)
	btn.add_theme_color_override("icon_hover_color", Color(1.10, 1.10, 1.10, 1.0))
	btn.add_theme_color_override("icon_pressed_color", Color(0.92, 0.92, 0.92, 1.0))


static func style_hud_pill_tab(btn: Button, active: bool) -> void:
	# PC 大亨顶部浮岛导航页签（激活 = 暖香槟金底线 + 炭绿提亮；未激活 = 透明柔和墨白）
	btn.focus_mode = Control.FOCUS_NONE
	if active:
		var sb_n: StyleBoxFlat = make_box(Color(0.24, 0.34, 0.29, 0.94), Color("#DFB462"), 6, 0, 10, 5, 0)
		sb_n.border_width_bottom = 2
		var sb_h: StyleBoxFlat = make_box(Color(0.28, 0.40, 0.34, 0.98), Color("#F0CA7A"), 6, 0, 10, 5, 0)
		sb_h.border_width_bottom = 2
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_n)
		btn.add_theme_color_override("font_color", Color("#FFF8E8"))
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", Color("#F0CA7A"))
		btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		btn.add_theme_color_override("icon_hover_color", Color(1.10, 1.10, 1.10, 1.0))
	else:
		btn.add_theme_stylebox_override("normal", make_box(Color(1, 1, 1, 0), Color(0, 0, 0, 0), 6, 0, 9, 5, 0))
		btn.add_theme_stylebox_override("hover", make_box(COL_HUD_SURFACE_HOVER, Color(0, 0, 0, 0), 6, 0, 9, 5, 0))
		btn.add_theme_stylebox_override("pressed", make_box(COL_HUD_SURFACE, Color(0, 0, 0, 0), 6, 0, 9, 5, 0))
		btn.add_theme_color_override("font_color", COL_HUD_MUTED)
		btn.add_theme_color_override("font_hover_color", COL_HUD_TEXT)
		btn.add_theme_color_override("icon_normal_color", Color(0.92, 0.92, 0.90, 0.88))
		btn.add_theme_color_override("icon_hover_color", Color.WHITE)


static func style_close_dark_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_box(Color(1.0, 1.0, 1.0, 0.11), Color(0.84, 0.69, 0.42, 0.42), 8, 1, 12, 6, 0))
	btn.add_theme_stylebox_override("hover", make_box(Color("#B44538"), Color("#EAB4AB"), 8, 1, 12, 6, 0))
	btn.add_theme_stylebox_override("pressed", make_box(Color("#94362B"), Color("#7F1D1D"), 8, 1, 12, 6, 0))
	btn.add_theme_color_override("font_color", Color("#F6F3EB"))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)


static func style_pill_tab(btn: Button, active: bool, _accent: Color = COL_PRIMARY) -> void:
	# DESIGN.md 分段页签：激活态为 7px 圆角象牙浮起卡片 + 暖调微投影 + 底部 2px 鼠尾草绿强调线
	btn.focus_mode = Control.FOCUS_NONE
	if active:
		var sb_a: StyleBoxFlat = make_box(Color("#FFFDF8"), COL_PRIMARY, 7, 1, 14, 6, 2)
		sb_a.border_width_left = 1
		sb_a.border_width_right = 1
		sb_a.border_width_top = 1
		sb_a.border_width_bottom = 2
		sb_a.shadow_color = Color(0.14, 0.12, 0.09, 0.11)
		sb_a.shadow_offset = Vector2(0, 1)
		btn.add_theme_stylebox_override("normal", sb_a)
		btn.add_theme_stylebox_override("hover", sb_a)
		btn.add_theme_stylebox_override("pressed", sb_a)
		btn.add_theme_color_override("font_color", COL_PRIMARY_HOVER)
		btn.add_theme_color_override("font_hover_color", COL_PRIMARY_HOVER)
		btn.add_theme_color_override("font_pressed_color", COL_PRIMARY_HOVER)
		btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		btn.add_theme_color_override("icon_hover_color", Color(1.08, 1.08, 1.08, 1.0))
	else:
		btn.add_theme_stylebox_override("normal", make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 7, 0, 14, 6, 0))
		btn.add_theme_stylebox_override("hover", make_box(COL_SURFACE_HOVER, COL_BORDER_LIGHT, 7, 1, 14, 6, 0))
		btn.add_theme_stylebox_override("pressed", make_box(COL_PRIMARY_SOFT, COL_PRIMARY, 7, 1, 14, 6, 0))
		btn.add_theme_color_override("font_color", COL_TEXT_SUB)
		btn.add_theme_color_override("font_hover_color", COL_TEXT)
		btn.add_theme_color_override("font_pressed_color", COL_PRIMARY_HOVER)
		btn.add_theme_color_override("icon_normal_color", Color(0.92, 0.92, 0.90, 0.85))
		btn.add_theme_color_override("icon_hover_color", Color.WHITE)


static func fmt_money(val: int) -> String:
	var sign_s: String = "−" if val < 0 else ""
	var abs_v: int = absi(val)
	var s: String = str(abs_v)
	var out: String = ""
	var cnt: int = 0
	for i in range(s.length() - 1, -1, -1):
		if cnt > 0 and cnt % 3 == 0:
			out = "," + out
		out = s[i] + out
		cnt += 1
	return "%s¥%s" % [sign_s, out]


static func fmt_compact_money(val: int) -> String:
	var sign_s: String = "−" if val < 0 else ""
	var a: float = float(absi(val))
	if a >= 100000000.0:
		return "%s¥%.2f亿" % [sign_s, a / 100000000.0]
	if a >= 100000.0:
		return "%s¥%.1f万" % [sign_s, a / 10000.0]
	return fmt_money(val)
