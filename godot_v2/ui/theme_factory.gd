class_name ThemeFactory
extends RefCounted

# 商业级中关村科技大亨配色系统（深海蓝金行政 HUD + 暖白纸面模态窗 + 克制强调色）
const COL_BG: Color = Color("#EAE6DC")
const COL_SURFACE: Color = Color("#FFFFFF")
const COL_SURFACE_GLASS: Color = Color(1.0, 1.0, 1.0, 0.95)
const COL_SURFACE_ALT: Color = Color("#FAF8F3")
const COL_SURFACE_SOFT: Color = Color("#F1ECE2")
const COL_MODAL_CANVAS: Color = Color("#F3EFE6")
const COL_CARD_BORDER: Color = Color("#E5DDD0")
const COL_BORDER: Color = Color("#D2C9B8")
const COL_BORDER_LIGHT: Color = Color("#E6DFD3")

# 行政级深海蓝金 HUD 材质（悬浮于明亮地图之上高对比度、商业质感）
const COL_HUD_BG: Color = Color(0.067, 0.114, 0.200, 0.93)
const COL_HUD_SURFACE: Color = Color(0.118, 0.188, 0.310, 0.90)
const COL_HUD_SURFACE_HOVER: Color = Color(0.165, 0.255, 0.405, 0.96)
const COL_HUD_BORDER: Color = Color("#334B70")
const COL_HUD_GOLD_BORDER: Color = Color("#C9963B")
const COL_HUD_TEXT: Color = Color("#F8FAFC")
const COL_HUD_MUTED: Color = Color("#B8C8DF")
const COL_GOLD: Color = Color("#D99B2B")
const COL_GOLD_LIGHT: Color = Color("#FDE68A")
const COL_GOLD_DARK: Color = Color("#9A6510")

# 1984 经典报刊纸面色板（《中关村商报》）
const COL_NEWSPRINT: Color = Color("#F5EFE0")
const COL_NEWSPRINT_CARD: Color = Color("#FBF7EC")
const COL_NEWSPRINT_RULE: Color = Color("#C9BEA8")
const COL_NEWSPRINT_INK: Color = Color("#241F1C")
const COL_NEWSPRINT_CRIMSON: Color = Color("#8B1A1E")

const COL_PRIMARY: Color = Color("#2563EB")
const COL_PRIMARY_HOVER: Color = Color("#1D4ED8")
const COL_PRIMARY_SOFT: Color = Color("#EFF6FF")

const COL_AMBER: Color = Color("#F59E0B")
const COL_AMBER_HOVER: Color = Color("#D97706")
const COL_AMBER_SOFT: Color = Color("#FFFBEB")

const COL_GREEN: Color = Color("#10B981")
const COL_GREEN_DARK: Color = Color("#059669")
const COL_GREEN_SOFT: Color = Color("#ECFDF5")

const COL_RED: Color = Color("#EF4444")
const COL_RED_DARK: Color = Color("#DC2626")
const COL_RED_SOFT: Color = Color("#FEF2F2")

const COL_PURPLE: Color = Color("#7C3AED")
const COL_PURPLE_SOFT: Color = Color("#F5F3FF")

const COL_TEAL: Color = Color("#0D9488")
const COL_DARK: Color = Color("#0F172A")
const COL_TEXT: Color = Color("#131C2B")
const COL_TEXT_SUB: Color = Color("#334155")
const COL_MUTED: Color = Color("#5A687C")

static var _cached_font: SystemFont = null
static var _cached_bold_font: SystemFont = null
static var _icon_cache: Dictionary = {}
static var _art_cache: Dictionary = {}

const FEMALE_STAFF_PORTRAITS: Array = [5, 6, 8, 10, 13, 15, 18]
const MALE_STAFF_PORTRAITS: Array = [0, 1, 2, 3, 4, 7, 9, 11, 12, 14, 16, 17]
const MALE_YOUNG_PORTRAITS: Array = [0, 1, 7, 9, 11, 16, 17]
const LEGEND_PORTRAIT_BY_NAME: Dictionary = {
	"裘伯钧": 0,
	"雷君": 1,
	"柳志远": 2,
	"倪光华": 3,
	"万润涛": 4,
	"段永基": 12,
	"沈国钧": 14,
	"王志东": 7,
	"王先": 3,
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


static func get_title_key_art_tex() -> Texture2D:
	var tex: Texture2D = _load_art("title_key_art_v2.png")
	if tex != null:
		return tex
	return _load_art("title-screen-key-art.webp")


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


static func get_prop_tex(prop_name: String) -> Texture2D:
	return _load_art("props/%s.png" % prop_name)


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
	return _load_art("buildings/bldg_v2_startup_hq.png")


static func get_building_tex_for_block(bid: int, variant_seed: int = 0) -> Texture2D:
	if bid == 59:
		return _load_art("buildings/bldg_monument.png")
	if bid >= 1 and bid <= 4:
		return _load_art("buildings/bldg_factory.png")
	if bid >= 11 and bid <= 15:
		return _load_art("buildings/bldg_shop.png" if variant_seed % 3 != 0 else "buildings/bldg_electronics_mart.png")
	if bid in [21, 22, 25]:
		var o_pool: Array = ["bldg_office", "bldg_bank_hq", "bldg_university"]
		return _load_art("buildings/%s.png" % String(o_pool[variant_seed % o_pool.size()]))
	if bid in [23, 27]:
		return _load_art("buildings/bldg_software.png" if variant_seed % 2 == 0 else "buildings/bldg_lab.png")
	if bid in [24, 26]:
		return _load_art("buildings/bldg_plaza.png" if variant_seed % 2 == 0 else "buildings/bldg_electronics_mart.png")
	if bid == 28:
		return _load_art("buildings/bldg_twintower.png" if variant_seed % 2 == 0 else "buildings/bldg_ai_campus.png")
	return _load_art("buildings/bldg_lab.png")


static func get_cjk_font() -> Font:
	if _cached_font == null:
		_cached_font = SystemFont.new()
		_cached_font.font_names = PackedStringArray([
			"Microsoft YaHei UI",
			"Microsoft YaHei",
			"PingFang SC",
			"Noto Sans CJK SC",
			"SimHei",
			"Segoe UI",
			"Arial",
		])
		_cached_font.font_weight = 500
		_cached_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_cached_font.hinting = TextServer.HINTING_LIGHT
		_cached_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return _cached_font


static func get_bold_font() -> Font:
	if _cached_bold_font == null:
		_cached_bold_font = SystemFont.new()
		_cached_bold_font.font_names = PackedStringArray([
			"Microsoft YaHei UI",
			"Microsoft YaHei",
			"PingFang SC",
			"Noto Sans CJK SC",
			"SimHei",
		])
		_cached_bold_font.font_weight = 700
		_cached_bold_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_cached_bold_font.hinting = TextServer.HINTING_LIGHT
		_cached_bold_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return _cached_bold_font


static func get_icon(icon_name: String) -> Texture2D:
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name]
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
	th.set_color("font_hover_color", "Button", COL_PRIMARY)
	th.set_color("font_pressed_color", "Button", COL_PRIMARY_HOVER)
	th.set_color("font_disabled_color", "Button", Color("#94A3B8"))
	th.set_color("font_color", "LineEdit", COL_TEXT)
	th.set_color("font_placeholder_color", "LineEdit", Color("#94A3B8"))
	th.set_color("default_color", "RichTextLabel", COL_TEXT)

	th.set_stylebox("normal", "Button", make_bevel_box(COL_SURFACE, COL_BORDER, 9, 2, 12, 7, 1))
	th.set_stylebox("hover", "Button", make_bevel_box(COL_PRIMARY_SOFT, COL_PRIMARY, 9, 2, 12, 7, 2))
	th.set_stylebox("pressed", "Button", make_bevel_box(Color("#DBEAFE"), COL_PRIMARY_HOVER, 9, 1, 12, 8, 0))
	th.set_stylebox("disabled", "Button", make_box(COL_SURFACE_SOFT, COL_BORDER_LIGHT, 9, 1, 12, 7, 0))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())

	th.set_stylebox("panel", "PanelContainer", make_box(COL_SURFACE, COL_CARD_BORDER, 14, 1, 16, 14, 4))
	th.set_stylebox("normal", "LineEdit", make_box(COL_SURFACE, COL_BORDER, 9, 1, 12, 8))
	th.set_stylebox("focus", "LineEdit", make_box(COL_SURFACE, COL_PRIMARY, 9, 2, 12, 8))

	# 商业级高可读性圆角细滚动条（确保玩家一眼可见可滚动）
	var sb_grab: StyleBoxFlat = make_box(Color("#94A3B8"), Color(0, 0, 0, 0), 5, 0, 0, 0)
	var sb_grab_h: StyleBoxFlat = make_box(Color("#64748B"), Color(0, 0, 0, 0), 5, 0, 0, 0)
	var sb_grab_p: StyleBoxFlat = make_box(Color("#475569"), Color(0, 0, 0, 0), 5, 0, 0, 0)
	var sb_track: StyleBoxFlat = make_box(Color("#E6E0D4"), Color(0, 0, 0, 0), 5, 0, 4, 2)
	th.set_stylebox("grabber", "VScrollBar", sb_grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_h)
	th.set_stylebox("grabber_pressed", "VScrollBar", sb_grab_p)
	th.set_stylebox("scroll", "VScrollBar", sb_track)

	# 进度条样式
	th.set_stylebox("background", "ProgressBar", make_box(Color("#E5DDD0"), Color(0, 0, 0, 0), 6, 0, 0, 0))
	th.set_stylebox("fill", "ProgressBar", make_box(COL_PRIMARY, Color(0, 0, 0, 0), 6, 0, 0, 0))
	return th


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
		sb.shadow_color = Color(0.06, 0.10, 0.20, 0.11)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, maxf(2.0, float(shadow) * 0.42))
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


static func style_accent_button(btn: Button, bg: Color, hover: Color, text_col: Color = Color.WHITE, radius: int = 10) -> void:
	btn.add_theme_stylebox_override("normal", make_bevel_box(bg, bg.darkened(0.24), radius, 3, 14, 8, 3))
	btn.add_theme_stylebox_override("hover", make_bevel_box(hover, hover.darkened(0.26), radius, 3, 14, 8, 5))
	btn.add_theme_stylebox_override("pressed", make_bevel_box(hover.darkened(0.14), hover.darkened(0.32), radius, 1, 14, 9, 1))
	btn.add_theme_stylebox_override("disabled", make_box(Color("#E2E8F0"), Color("#CBD5E1"), radius, 1, 14, 8, 0))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color("#475569"))
	btn.add_theme_color_override("icon_normal_color", text_col)
	btn.add_theme_color_override("icon_hover_color", text_col)
	btn.add_theme_color_override("icon_pressed_color", text_col)
	btn.add_theme_color_override("icon_disabled_color", Color("#64748B"))


static func style_ghost_button(btn: Button, accent: Color = COL_PRIMARY, radius: int = 9) -> void:
	btn.add_theme_stylebox_override("normal", make_bevel_box(COL_SURFACE, COL_BORDER, radius, 2, 12, 7, 1))
	btn.add_theme_stylebox_override("hover", make_bevel_box(accent.lightened(0.91), accent, radius, 2, 12, 7, 2))
	btn.add_theme_stylebox_override("pressed", make_bevel_box(accent.lightened(0.83), accent.darkened(0.14), radius, 1, 12, 8, 0))
	btn.add_theme_stylebox_override("disabled", make_box(COL_SURFACE_ALT, COL_BORDER_LIGHT, radius, 1, 12, 7, 0))
	btn.add_theme_color_override("font_color", COL_TEXT_SUB)
	btn.add_theme_color_override("font_hover_color", accent)
	btn.add_theme_color_override("font_disabled_color", Color("#94A3B8"))
	btn.add_theme_color_override("icon_normal_color", COL_MUTED)
	btn.add_theme_color_override("icon_hover_color", accent)


static func style_outlined_button(btn: Button, accent: Color = COL_PRIMARY, radius: int = 10) -> void:
	btn.add_theme_stylebox_override("normal", make_bevel_box(accent.lightened(0.93), accent.lightened(0.18), radius, 2, 13, 7, 1))
	btn.add_theme_stylebox_override("hover", make_bevel_box(accent.lightened(0.84), accent, radius, 2, 13, 7, 2))
	btn.add_theme_stylebox_override("pressed", make_bevel_box(accent.lightened(0.76), accent.darkened(0.12), radius, 1, 13, 8, 0))
	btn.add_theme_stylebox_override("disabled", make_box(COL_SURFACE_SOFT, COL_BORDER_LIGHT, radius, 1, 13, 7, 0))
	btn.add_theme_color_override("font_color", accent.darkened(0.16))
	btn.add_theme_color_override("font_hover_color", accent.darkened(0.26))
	btn.add_theme_color_override("font_pressed_color", accent.darkened(0.32))
	btn.add_theme_color_override("font_disabled_color", Color("#64748B"))
	btn.add_theme_color_override("icon_normal_color", accent.darkened(0.12))
	btn.add_theme_color_override("icon_hover_color", accent.darkened(0.24))


static func style_hud_button(btn: Button, accent: Color = COL_GOLD, radius: int = 10, pad_x: int = 11, pad_y: int = 7) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", make_bevel_box(Color(0.140, 0.215, 0.348, 0.93), Color("#3D5880"), radius, 2, pad_x, pad_y, 2))
	btn.add_theme_stylebox_override("hover", make_bevel_box(COL_HUD_SURFACE_HOVER, accent, radius, 2, pad_x, pad_y, 4))
	btn.add_theme_stylebox_override("pressed", make_bevel_box(COL_HUD_BG, accent.darkened(0.12), radius, 1, pad_x, pad_y + 1, 0))
	btn.add_theme_stylebox_override("disabled", make_box(Color(0.12, 0.17, 0.27, 0.55), Color(0.35, 0.42, 0.55, 0.35), radius, 1, pad_x, pad_y, 0))
	btn.add_theme_color_override("font_color", Color("#EEF4FB"))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD_LIGHT)
	btn.add_theme_color_override("font_disabled_color", Color("#64748B"))
	btn.add_theme_color_override("icon_normal_color", accent.lightened(0.42))
	btn.add_theme_color_override("icon_hover_color", Color.WHITE)
	btn.add_theme_color_override("icon_pressed_color", COL_GOLD_LIGHT)


static func style_hud_pill_tab(btn: Button, active: bool) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	if active:
		var sb_n: StyleBoxFlat = make_box(Color("#1A355B"), COL_GOLD, 16, 1, 12, 6, 4)
		sb_n.border_width_bottom = 3
		sb_n.shadow_color = Color(0.85, 0.61, 0.17, 0.24)
		var sb_h: StyleBoxFlat = make_box(Color("#224372"), COL_GOLD_LIGHT, 16, 1, 12, 6, 5)
		sb_h.border_width_bottom = 3
		sb_h.shadow_color = Color(0.85, 0.61, 0.17, 0.30)
		var sb_p: StyleBoxFlat = make_box(Color("#132847"), COL_GOLD, 16, 1, 12, 7, 1)
		sb_p.border_width_bottom = 2
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_p)
		btn.add_theme_color_override("font_color", Color("#FFFBEB"))
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", COL_GOLD_LIGHT)
		btn.add_theme_color_override("icon_normal_color", COL_GOLD_LIGHT)
		btn.add_theme_color_override("icon_hover_color", Color.WHITE)
	else:
		btn.add_theme_stylebox_override("normal", make_box(Color(1, 1, 1, 0), Color(0, 0, 0, 0), 16, 0, 11, 6, 0))
		btn.add_theme_stylebox_override("hover", make_box(COL_HUD_SURFACE_HOVER, COL_HUD_BORDER, 16, 1, 11, 6, 0))
		btn.add_theme_stylebox_override("pressed", make_box(COL_HUD_SURFACE, COL_HUD_BORDER, 16, 1, 11, 6, 0))
		btn.add_theme_color_override("font_color", Color("#D8E4F2"))
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("icon_normal_color", Color("#A7BCD6"))
		btn.add_theme_color_override("icon_hover_color", COL_GOLD_LIGHT)


static func style_close_dark_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_bevel_box(Color(1.0, 1.0, 1.0, 0.10), Color(1.0, 1.0, 1.0, 0.28), 10, 2, 12, 6, 0))
	btn.add_theme_stylebox_override("hover", make_bevel_box(Color("#B91C1C"), Color("#FCA5A5"), 10, 2, 12, 6, 3))
	btn.add_theme_stylebox_override("pressed", make_bevel_box(Color("#991B1B"), Color("#7F1D1D"), 10, 1, 12, 7, 0))
	btn.add_theme_color_override("font_color", Color("#F8FAFC"))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)


static func style_pill_tab(btn: Button, active: bool, accent: Color = COL_PRIMARY) -> void:
	if active:
		style_accent_button(btn, accent, accent.lightened(0.08), Color.WHITE, 18)
	else:
		btn.add_theme_stylebox_override("normal", make_box(COL_SURFACE_SOFT, COL_BORDER_LIGHT, 18, 1, 14, 7, 0))
		btn.add_theme_stylebox_override("hover", make_box(COL_SURFACE, accent.lightened(0.35), 18, 1, 14, 7, 1))
		btn.add_theme_stylebox_override("pressed", make_box(accent.lightened(0.86), accent, 18, 1, 14, 7, 0))
		btn.add_theme_color_override("font_color", COL_TEXT_SUB)
		btn.add_theme_color_override("font_hover_color", accent.darkened(0.12))
		btn.add_theme_color_override("icon_normal_color", COL_MUTED)
		btn.add_theme_color_override("icon_hover_color", accent)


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
