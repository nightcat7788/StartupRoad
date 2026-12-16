class_name ThemeFactory
extends RefCounted

# v3.0 Opt1 统一克制建筑色板（珍珠瓷白 #F2F5F9 · 沉稳板岩深蓝 #1E2D3F · 建筑钢蓝 #2B6CB0 · 香槟鎏金 #D69E2E · 鼠尾草翠绿 #2D7A62 · 珊瑚砖红 #C94A4A）
const COL_SURFACE: Color = Color("#F2F5F9")
const COL_SURFACE_RAISED: Color = Color("#FAFBFD")
const COL_SURFACE_WARM: Color = Color("#EBF0F6")
const COL_SURFACE_ALT: Color = Color("#E4EBF3")
const COL_SURFACE_SOFT: Color = Color("#D8E1EC")
const COL_SURFACE_HOVER: Color = Color("#E7EFF8")
const COL_SURFACE_SAGE: Color = Color("#EAF5F0")
const COL_SURFACE_AGENCY: Color = Color("#EBF2FA")
const COL_SURFACE_WARNING: Color = Color("#F5F4EE")
const COL_SURFACE_DANGER: Color = Color("#FBEFEF")
const COL_SURFACE_MUTED: Color = Color("#E8EEF5")
const COL_MODAL_CANVAS: Color = Color("#EBF0F6")
const COL_CARD_BORDER: Color = Color("#CCD6E2")
const COL_BORDER: Color = Color("#98A7B8")
const COL_BORDER_LIGHT: Color = Color("#DFE7F0")

# 内嵌凹槽与中性键帽令牌
const COL_BAY_BG: Color = Color("#E6ECF4")
const COL_BAY_SOFT: Color = Color("#EEF3F8")
const COL_BAY_BORDER: Color = Color("#CCD6E2")
const COL_NEUTRAL_KEY: Color = Color("#F5F8FB")
const COL_NEUTRAL_KEY_BORDER: Color = Color("#CCD6E2")
const COL_INK_OUTLINE: Color = Color("#1E2D3F")

# 品牌核心色（板岩深蓝 + 香槟金 + 珊瑚红）
const COL_BRAND_NAVY: Color = Color("#1E2D3F")
const COL_BRAND_NAVY_RAISED: Color = Color("#283B52")
const COL_BRAND_NAVY_HOVER: Color = Color("#324A66")
const COL_BRAND_GOLD_HI: Color = Color("#E6B84C")
const COL_BRAND_CINNABAR: Color = Color("#C94A4A")
const COL_BRAND_CREAM_TEXT: Color = Color("#F4F7FA")

# 深色浮层与暗色信息卡令牌
const COL_DARK_CARD: Color = Color("#162231")
const COL_DARK_SURFACE: Color = Color("#1E2D3F")
const COL_DARK_TEXT: Color = Color("#F4F7FA")
const COL_DARK_MUTED: Color = Color("#94A6BA")
const COL_DARK_GOLD: Color = Color("#E6B84C")

# Opt1 统一半透明日间磨砂瓷白 HUD 浮岛（与全部弹窗、启程页、画卷保持 100% 统一视觉语言）
const COL_HUD_BG: Color = Color(0.961, 0.973, 0.988, 0.94)
const COL_HUD_SURFACE: Color = Color(0.918, 0.941, 0.969, 0.95)
const COL_HUD_SURFACE_HOVER: Color = Color(0.865, 0.905, 0.953, 0.98)
const COL_HUD_BORDER: Color = Color(0.76, 0.82, 0.89, 0.92)
const COL_HUD_GOLD_BORDER: Color = Color(0.79, 0.56, 0.12, 0.72)
const COL_BRASS_FRAME: Color = Color("#98A7B8")
const COL_BRASS_FRAME_DARK: Color = Color("#4E5F73")
const COL_BRASS_FRAME_HI: Color = Color("#C98E1E")
const COL_BLUEPRINT_BG: Color = Color("#F5F8FC")
const COL_BLUEPRINT_LINE: Color = Color(0.17, 0.42, 0.69, 0.22)
const COL_HUD_TEXT: Color = Color("#182534")
const COL_HUD_MUTED: Color = Color("#4A5C70")
const COL_GOLD: Color = Color("#C98E1E")
const COL_GOLD_LIGHT: Color = Color("#E6B84C")
const COL_GOLD_DARK: Color = Color("#85580A")

# 杂志感报刊纸面色板（《中关村商报》Opt1 板岩深蓝×建筑钢蓝现代商业刊）
const COL_NEWSPRINT: Color = Color("#F2F5F9")
const COL_NEWSPRINT_CARD: Color = Color("#FAFBFD")
const COL_NEWSPRINT_RULE: Color = Color("#CCD6E2")
const COL_NEWSPRINT_INK: Color = Color("#182534")
const COL_NEWSPRINT_CRIMSON: Color = Color("#1E2D3F")
const COL_NEWSPRINT_SUB: Color = Color("#4A5C70")
const COL_NEWSPRINT_MUTED: Color = Color("#6B7D90")
const COL_NEWSPRINT_ALT: Color = Color("#EBF0F6")
const COL_NEWSPRINT_SEAL: Color = Color("#2B6CB0")
const COL_STOCK_UP: Color = Color("#C94A4A")
const COL_STOCK_DOWN: Color = Color("#2D7A62")
const COL_MEDAL_SILVER: Color = Color("#6B7D90")
const COL_MEDAL_BRONZE: Color = Color("#B88424")

# v3.0 Opt1 克制同饱和度建筑语义色（鼠尾草翠绿 / 建筑钢蓝 / 香槟鎏金 / 珊瑚砖红）
const COL_PRIMARY: Color = Color("#2D7A62")
const COL_PRIMARY_HOVER: Color = Color("#246350")
const COL_PRIMARY_SOFT: Color = Color("#E3F2EC")
const COL_POSITIVE_BORDER: Color = Color("#8FC7B3")

const COL_AGENCY: Color = Color("#2B6CB0")
const COL_AGENCY_HOVER: Color = Color("#235A96")
const COL_AGENCY_DARK: Color = Color("#1E4B7A")
const COL_AGENCY_SOFT: Color = Color("#E5EFFA")
const COL_AGENCY_BORDER: Color = Color("#9BC0E6")

const COL_AMBER: Color = Color("#B57B16")
const COL_AMBER_HOVER: Color = Color("#87590B")
const COL_AMBER_SOFT: Color = Color("#F4F2EA")
const COL_WARNING_BORDER: Color = Color("#D9C082")

const COL_GREEN: Color = Color("#348A6E")
const COL_GREEN_DARK: Color = Color("#236852")
const COL_GREEN_SOFT: Color = Color("#E3F2EC")

const COL_RED: Color = Color("#D0473F")
const COL_RED_DARK: Color = Color("#AD3939")
const COL_RED_SOFT: Color = Color("#FBE9E7")
const COL_DANGER_BORDER: Color = Color("#E6A4A4")

const COL_RIVAL: Color = Color("#A3446B")
const COL_RIVAL_SOFT: Color = Color("#F6E6EC")
const COL_INK_GLASS: Color = Color(0.090, 0.137, 0.208, 0.86)
const COL_SCRIM: Color = Color(0.071, 0.110, 0.169, 0.52)
const COL_SHADOW: Color = Color(0.051, 0.090, 0.161, 0.14)
const ERA_TINT: Array[Color] = [Color("#B5532F"), Color("#2F6FB5"), Color("#1FA5A0")]

const COL_PURPLE: Color = Color("#2B6CB0")
const COL_PURPLE_SOFT: Color = Color("#E5EFFA")

const COL_TEAL: Color = Color("#2C7A9B")
const COL_TEXT: Color = Color("#182534")
const COL_TEXT_SUB: Color = Color("#4A5C70")
const COL_MUTED: Color = Color("#6B7D90")

# Design System V2.8 五级严格字号阶梯（正文/辅助底线 >= 12px）
const FONT_HERO: int = 20
const FONT_SECTION: int = 16
const FONT_CARD_TITLE: int = 14
const FONT_BODY: int = 13
const FONT_META: int = 12

# Design System V2.8 统一间距阶梯（8pt 栅格）与展柜卡内边距
# 说明：这些常量只用于「已验证面板内显式调用」的对齐，禁止拿它们改写全工程默认样式
const SPACE_XS: int = 4
const SPACE_SM: int = 8
const SPACE_MD: int = 12
const SPACE_LG: int = 16
const SPACE_XL: int = 24
# 展柜卡（StageCard / GameStageFrame）统一内边距：研发页与驾驶舱此前分别是 10/8 与 11/9
const CARD_PAD_X: int = 11
const CARD_PAD_Y: int = 9

# 统一禁用态配色：暖沙浅凹底 + 淡描边 + 灰墨字（全工程禁用按钮只此一套）
const COL_DISABLED_BG: Color = COL_SURFACE_SOFT
const COL_DISABLED_BORDER: Color = COL_BORDER_LIGHT
const COL_DISABLED_TEXT: Color = COL_MUTED

# 分段签中性色：冷石板影 + 未激活签清透淡洗（替换历史暖象牙残色）
const COL_TAB_SHADOW: Color = Color(0.051, 0.090, 0.161, 0.12)
const COL_TAB_HOVER_WASH: Color = Color(0.95, 0.97, 1.0, 0.65)

static var touch_mode_active: bool = false
static var _cached_font: Font = null
static var _cached_bold_font: Font = null
static var _cached_mono_bold_font: Font = null
static var _icon_cache: Dictionary = {}
static var _art_cache: Dictionary = {}
static var _shader_mat_cache: Dictionary = {}


static func set_touch_mode(enabled: bool) -> void:
	touch_mode_active = enabled


static func eff_font_size(base_px: int) -> int:
	# 硬卡最小可读字号 12px，杜绝 10px 漏网
	var clamped: int = maxi(12, base_px)
	if touch_mode_active and clamped >= 12 and clamped <= 16:
		return clamped + 2
	return clamped


static func eff_btn_height(base_h: float = 34.0) -> float:
	if touch_mode_active:
		# 设计稿移动端触控目标为 42px，避免继续放大后挤压单列卡片。
		return maxf(42.0, base_h + 8.0)
	# PC 端小型操作键同样保持可点击高度，不再使用 22/24px 的微型按钮。
	return maxf(28.0, base_h)


static func touch_span(base_v: float, touch_v: float) -> float:
	# 触屏模式下的尺寸改写：字号与触控热区都变大，容器预算必须跟着放宽，
	# 否则「卡片最小宽度超出网格 → 右列被裁」的老问题会在触屏下复发。
	return touch_v if touch_mode_active else base_v


static func responsive_grid_columns(viewport_w: float, desktop_cols: int = 2, min_card_w: float = 430.0) -> int:
	# 触屏字号 +2px 后卡片内容变宽，双列布局需要更宽的视口才安全（1200px 起步，PC 端 1366 不受影响）。
	if touch_mode_active and viewport_w < 1200.0 and desktop_cols >= 2:
		return 1
	if viewport_w > 0.0 and viewport_w < min_card_w * 2.0:
		return 1
	return maxi(1, desktop_cols)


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
		if tex != null:
			_art_cache[rel_path] = tex
			return tex
	var abs_p: String = ProjectSettings.globalize_path(full)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			var itex: Texture2D = ImageTexture.create_from_image(img)
			_art_cache[rel_path] = itex
			return itex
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


static func get_office_bg_tex(tier: int = 2, year: int = 2000) -> Texture2D:
	# 年代 × 等级二维约束：1984-1994 封顶复古一层，1995-2007 封顶二层，避免 1987 年出现现代玻璃幕墙穿帮
	var eff_tier: int = mini(tier, 1) if year < 1995 else (mini(tier, 2) if year < 2008 else tier)
	if eff_tier <= 1:
		var t1: Texture2D = _load_art("office/office_tier1_bg.png")
		if t1 != null:
			return t1
	elif eff_tier >= 3:
		var t3: Texture2D = _load_art("office/office_tier3_bg.png")
		if t3 != null:
			return t3
	return _load_art("office/office_hq_bg.png")


static func get_era_banner_tex(year: int, art_key: String = "") -> Texture2D:
	var clean_key: String = art_key.strip_edges()
	if not clean_key.is_empty():
		var custom_tex: Texture2D = _load_art("banners/%s.png" % clean_key)
		if custom_tex != null:
			return custom_tex
	if year < 1990:
		return _load_art("banners/era_1980s.png")
	if year < 2000:
		return _load_art("banners/era_1990s.png")
	if year < 2010:
		return _load_art("banners/era_2000s.png")
	if year < 2020:
		var tex_2010s: Texture2D = _load_art("banners/era_2010s.png")
		if tex_2010s != null:
			return tex_2010s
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


static func get_protagonist_half_body(protag_id: String) -> Texture2D:
	var tex: Texture2D = _load_art("portraits/protag_half_%s.png" % protag_id)
	if tex != null:
		return tex
	return get_protagonist_portrait(protag_id)


static func get_starter_office_art(lid: int, lm: Dictionary = {}) -> Texture2D:
	var tex: Texture2D = _load_art("buildings/starter_office_%d.png" % lid)
	if tex != null:
		return tex
	return get_building_tex_for_landmark(lm, "hq")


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
		22:
			return _load_art("buildings/bldg_ai_campus.png")          # 中关村智算大厦 (30F AI算力科研旗舰)
		23:
			return _load_art("buildings/bldg_v2_rd_tower.png")        # 燕北量子科创塔 (28F 量子与基础软件科研塔)
		24:
			return _load_art("buildings/bldg_v2_mall_flagship.png")   # 上地云谷数码港 (20F 北区现代数码商业旗舰)
		25:
			return _load_art("buildings/bldg_v2_factory_campus.png")  # 永丰智能车联工场 (6F 现代智能车联智造基地)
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


static func get_mono_bold_font() -> Font:
	if _cached_mono_bold_font == null:
		var base_b: Font = get_bold_font()
		if base_b != null:
			var fv: FontVariation = FontVariation.new()
			if base_b is FontVariation:
				var bv: FontVariation = base_b as FontVariation
				fv.base_font = bv.base_font
				fv.variation_opentype = bv.variation_opentype.duplicate()
			else:
				fv.base_font = base_b
			var ts: TextServer = TextServerManager.get_primary_interface()
			var tnum_tag: int = ts.name_to_tag("tnum") if ts != null else 1953396077
			fv.opentype_features = {tnum_tag: 1}
			_cached_mono_bold_font = fv
	return _cached_mono_bold_font if _cached_mono_bold_font != null else get_bold_font()


static func get_icon(icon_name: String) -> Texture2D:
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name]
	var png_path: String = "res://assets/ui/icon_%s.png" % icon_name
	if ResourceLoader.exists(png_path):
		var tex_p: Texture2D = load(png_path)
		if tex_p != null:
			_icon_cache[icon_name] = tex_p
			return tex_p
	var abs_p: String = ProjectSettings.globalize_path(png_path)
	if FileAccess.file_exists(abs_p):
		var img: Image = Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			var itex: Texture2D = ImageTexture.create_from_image(img)
			_icon_cache[icon_name] = itex
			return itex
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
	th.set_color("font_disabled_color", "Button", Color("#8C99A8"))
	th.set_color("font_color", "LineEdit", COL_TEXT)
	th.set_color("font_placeholder_color", "LineEdit", Color("#94A3B4"))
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
	th.set_stylebox("normal", "LineEdit", make_box(COL_SURFACE_RAISED, COL_BORDER, 7, 1, 12, 8))
	th.set_stylebox("focus", "LineEdit", make_box(Color.WHITE, COL_PRIMARY, 7, 2, 12, 8))
	var tip_sb: StyleBoxFlat = make_box(COL_HUD_BG, COL_HUD_GOLD_BORDER, 8, 1, 11, 7, 8)
	tip_sb.shadow_color = Color(0.05, 0.09, 0.16, 0.36)
	th.set_stylebox("panel", "TooltipPanel", tip_sb)

	# Opt1 清爽冷灰高辨识细滚动条
	var sb_grab: StyleBoxFlat = make_box(COL_BORDER, Color(0, 0, 0, 0), 4, 0, 0, 0)
	var sb_grab_h: StyleBoxFlat = make_box(COL_TEXT_SUB, Color(0, 0, 0, 0), 4, 0, 0, 0)
	var sb_grab_p: StyleBoxFlat = make_box(COL_AGENCY, Color(0, 0, 0, 0), 4, 0, 0, 0)
	var sb_track: StyleBoxFlat = make_box(COL_SURFACE_WARM, COL_BORDER_LIGHT, 4, 1, 4, 2)
	th.set_stylebox("grabber", "VScrollBar", sb_grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_h)
	th.set_stylebox("grabber_pressed", "VScrollBar", sb_grab_p)
	th.set_stylebox("scroll", "VScrollBar", sb_track)

	# 进度条与滑条：Opt1 浅蓝灰凹轨 + 现代语义填充
	th.set_stylebox("background", "ProgressBar", make_box(COL_BAY_BG, COL_CARD_BORDER, 4, 1, 0, 0))
	th.set_stylebox("fill", "ProgressBar", make_box(COL_PRIMARY, Color(0, 0, 0, 0), 4, 0, 0, 0))

	th.set_stylebox("slider", "HSlider", make_box(COL_SURFACE_SOFT, Color(0, 0, 0, 0), 3, 0, 0, 3))
	th.set_stylebox("grabber_area", "HSlider", make_box(COL_PRIMARY, Color(0, 0, 0, 0), 3, 0, 0, 3))
	th.set_stylebox("grabber_area_highlight", "HSlider", make_box(COL_PRIMARY_HOVER, Color(0, 0, 0, 0), 3, 0, 0, 3))
	th.set_icon("grabber", "HSlider", _make_slider_grabber(COL_PRIMARY, COL_SURFACE_RAISED))
	th.set_icon("grabber_highlight", "HSlider", _make_slider_grabber(COL_GOLD_DARK, COL_SURFACE_RAISED))
	th.set_icon("grabber_disabled", "HSlider", _make_slider_grabber(COL_BORDER, COL_SURFACE))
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
		sb.shadow_color = COL_SHADOW
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, maxf(2.0, float(shadow) * 0.42))
	return sb


static func make_tab_track_box() -> StyleBoxFlat:
	# 对照规范图 #03 03-SegmentedTabBar：凹陷冷蓝灰轨道 + 4px 内衬包裹凸起激活白签
	var sb: StyleBoxFlat = make_box(COL_BAY_BG, COL_BAY_BORDER, 8, 1, 4, 3, 0)
	return sb


static func make_hud_bar_box(radius: int = 12, pad_x: int = 12, pad_y: int = 4) -> StyleBoxFlat:
	# v3.2 48px 浅瓷毛玻璃单一通栏外壳：1px 细冷线 + 柔和冷色投影（零拟物厚底边）
	var sb: StyleBoxFlat = make_box(COL_HUD_BG, COL_HUD_BORDER, radius, 1, pad_x, pad_y, 12)
	sb.shadow_color = COL_SHADOW
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_hud_island_box(gold_accent: bool = false, radius: int = 13, pad_x: int = 10, pad_y: int = 5, shadow: int = 12) -> StyleBoxFlat:
	var bd_c: Color = COL_HUD_GOLD_BORDER if gold_accent else COL_HUD_BORDER
	var sb: StyleBoxFlat = make_box(COL_HUD_BG, bd_c, maxi(radius, 11), 1, pad_x, pad_y, maxi(shadow, 10))
	sb.border_width_bottom = 1
	sb.shadow_color = COL_SHADOW
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_brass_hud_panel(radius: int = 13, pad_x: int = 10, pad_y: int = 5, border_w: int = 1) -> StyleBoxFlat:
	var bw: int = maxi(1, border_w)
	var sb: StyleBoxFlat = make_box(COL_HUD_BG, COL_HUD_BORDER, maxi(radius, 11), bw, pad_x, pad_y, 10)
	sb.border_width_bottom = bw
	sb.shadow_color = COL_SHADOW
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func attach_brass_rivets(panel: Control, _accent: Color = COL_GOLD) -> void:
	# v3.2 极简细线精饰：无铆钉噪点，仅保留顶部 1px 极淡瓷白镜面高光线（保留签名兼容全部调用方）
	if panel == null or panel.has_meta("brass_rivets_attached"):
		return
	panel.set_meta("brass_rivets_attached", true)
	panel.draw.connect(func() -> void:
		if not is_instance_valid(panel):
			return
		var sz: Vector2 = panel.size
		if sz.x < 40.0 or sz.y < 18.0:
			return
		panel.draw_line(Vector2(14.0, 1.0), Vector2(sz.x - 14.0, 1.0), Color(1.0, 1.0, 1.0, 0.56), 1.0)
	)


static func make_linen_hud_box(radius: int = 14, pad_x: int = 8, pad_y: int = 5) -> StyleBoxFlat:
	var sb: StyleBoxFlat = make_box(COL_HUD_BG, COL_CARD_BORDER, maxi(radius, 11), 1, pad_x, pad_y, 10)
	sb.border_width_bottom = 1
	sb.shadow_color = COL_SHADOW
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func style_linen_pill_tab(btn: Button, active: bool, accent: Color = COL_PRIMARY) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	var py: int = 7 if touch_mode_active else 4
	if active:
		var sb_a: StyleBoxFlat = make_box(accent, accent.darkened(0.22), 13, 1, 12, py, 2)
		sb_a.border_width_bottom = 1
		btn.add_theme_stylebox_override("normal", sb_a)
		btn.add_theme_stylebox_override("hover", make_box(accent.lightened(0.06), accent.darkened(0.18), 13, 1, 12, py, 1))
		btn.add_theme_stylebox_override("pressed", sb_a)
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	else:
		btn.add_theme_stylebox_override("normal", make_box(Color(1, 1, 1, 0.0), Color(0, 0, 0, 0), 13, 0, 10, py, 0))
		btn.add_theme_stylebox_override("hover", make_box(COL_SURFACE_ALT, COL_BORDER_LIGHT, 13, 1, 10, py, 0))
		btn.add_theme_stylebox_override("pressed", make_box(COL_PRIMARY_SOFT, accent, 13, 1, 10, py, 0))
		btn.add_theme_color_override("font_color", COL_TEXT)
		btn.add_theme_color_override("font_hover_color", COL_BRAND_NAVY)
		btn.add_theme_color_override("font_pressed_color", accent)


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


# 按钮角色路由：归一到品牌语义角色（gold / positive / agency / danger / navy / secondary）
static func button_role_for(c: Color) -> String:
	if c == COL_AGENCY or c == COL_AGENCY_HOVER or c == COL_AGENCY_DARK:
		return "agency"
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


static func style_role_button(btn: Button, role: String, radius: int = 9) -> void:
	# v3.0 现代立体微倒角按钮（鎏金 / 翡翠绿 / 电光蓝 / 深海蓝 / 珊瑚红），告别旧式斜角黄铜贴片
	var rr: int = clampi(radius, 8, 12)
	var bg: Color = COL_BRAND_NAVY_RAISED
	var hov: Color = COL_BRAND_NAVY_HOVER
	var edge: Color = COL_INK_OUTLINE
	var txt: Color = Color.WHITE
	match role:
		"gold":
			bg = COL_GOLD
			hov = COL_GOLD_LIGHT
			edge = COL_GOLD_DARK
			txt = COL_BRAND_NAVY
		"positive", "primary":
			bg = COL_PRIMARY
			hov = COL_PRIMARY_HOVER
			edge = COL_PRIMARY_HOVER.darkened(0.24)
			txt = Color.WHITE
		"agency":
			bg = COL_AGENCY
			hov = COL_AGENCY_HOVER
			edge = COL_AGENCY_DARK
			txt = Color.WHITE
		"danger":
			bg = COL_RED
			hov = COL_RED_DARK
			edge = COL_RED_DARK.darkened(0.24)
			txt = Color.WHITE
		"secondary", "neutral":
			bg = COL_SURFACE_ALT
			hov = COL_SURFACE_HOVER
			edge = COL_CARD_BORDER
			txt = COL_TEXT
	var py: int = 9 if touch_mode_active else 6
	var bevel_d: int = 2 if role == "gold" else 1
	var sb_n: StyleBoxFlat = make_bevel_box(bg, edge, rr, bevel_d, 14, py, 3)
	sb_n.shadow_color = Color(0.051, 0.090, 0.161, 0.18 if role == "gold" else 0.12)
	var sb_h: StyleBoxFlat = make_bevel_box(hov, edge, rr, bevel_d, 14, py, 4)
	sb_h.shadow_color = Color(0.051, 0.090, 0.161, 0.22 if role == "gold" else 0.16)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.10), edge, rr, 1, 14, py + 2, 0))
	btn.add_theme_stylebox_override("disabled", make_box(COL_SURFACE_SOFT, COL_BORDER_LIGHT, rr, 1, 13, py, 0))
	btn.add_theme_color_override("font_color", txt)
	btn.add_theme_color_override("font_hover_color", txt)
	btn.add_theme_color_override("font_pressed_color", txt)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)
	btn.add_theme_color_override("icon_normal_color", Color.WHITE)
	btn.add_theme_color_override("icon_hover_color", Color(1.08, 1.08, 1.08, 1.0))
	btn.add_theme_color_override("icon_pressed_color", Color(0.92, 0.92, 0.92, 1.0))
	btn.add_theme_color_override("icon_disabled_color", Color(0.75, 0.75, 0.75, 0.45))
	btn.set_meta("_v28_btn_role", role)
	if not bool(btn.get_meta("_v28_inlay_hooked", false)):
		btn.set_meta("_v28_inlay_hooked", true)
		btn.draw.connect(func() -> void:
			if btn.disabled:
				return
			var r_cur: String = String(btn.get_meta("_v28_btn_role", ""))
			if r_cur in ["positive", "primary", "gold", "agency", "danger", "navy"] and btn.size.x >= 44.0 and btn.size.y >= 26.0:
				var hi_c: Color = Color(1.0, 0.97, 0.86, 0.42) if r_cur == "gold" else Color(1.0, 1.0, 1.0, 0.28)
				btn.draw_line(Vector2(10.0, 2.0), Vector2(btn.size.x - 10.0, 2.0), hi_c, 1.4)
		)
	if touch_mode_active and btn.custom_minimum_size.y < 42.0:
		btn.custom_minimum_size.y = 42.0


static func style_accent_button(btn: Button, bg: Color, _hover: Color, _text_col: Color = Color.WHITE, radius: int = 7) -> void:
	style_role_button(btn, button_role_for(bg), clampi(radius, 6, 8))


static func style_ghost_button(btn: Button, accent: Color = COL_PRIMARY, radius: int = 7) -> void:
	# Opt1 轻盈幽灵次级按钮：瓷白净底 + 1px 柔和细边，悬停泛语义淡彩，不抢主按钮视觉焦点
	var role: String = button_role_for(accent)
	var is_danger: bool = role == "danger"
	var is_agency: bool = role == "agency"
	var hov_c: Color = COL_RED_DARK if is_danger else (COL_AGENCY_HOVER if is_agency else COL_PRIMARY_HOVER)
	var rr: int = clampi(radius, 6, 8)
	var edge_c: Color = COL_DANGER_BORDER if is_danger else (COL_AGENCY_BORDER if is_agency else COL_CARD_BORDER)
	var hov_bg: Color = COL_RED_SOFT if is_danger else (COL_AGENCY_SOFT if is_agency else COL_SURFACE_HOVER)
	var hov_bd: Color = COL_RED if is_danger else (COL_AGENCY if is_agency else COL_PRIMARY)
	var py: int = 8 if touch_mode_active else 6
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_meta("_v28_btn_role", "ghost")
	btn.add_theme_stylebox_override("normal", make_box(COL_SURFACE_RAISED, edge_c, rr, 1, 12, py, 0))
	btn.add_theme_stylebox_override("hover", make_box(hov_bg, hov_bd, rr, 1, 12, py, 0))
	btn.add_theme_stylebox_override("pressed", make_box(COL_AGENCY_SOFT if is_agency else COL_PRIMARY_SOFT, hov_c, rr, 1, 12, py, 0))
	btn.add_theme_stylebox_override("disabled", make_box(COL_SURFACE_ALT, COL_BORDER_LIGHT, rr, 1, 12, py, 0))
	btn.add_theme_color_override("font_color", COL_RED_DARK if is_danger else (COL_AGENCY_DARK if is_agency else COL_TEXT))
	btn.add_theme_color_override("font_hover_color", hov_c)
	btn.add_theme_color_override("font_pressed_color", hov_c)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)
	btn.add_theme_color_override("icon_normal_color", Color.WHITE)
	btn.add_theme_color_override("icon_hover_color", Color(1.08, 1.08, 1.08, 1.0))
	if touch_mode_active and btn.custom_minimum_size.y < 40.0:
		btn.custom_minimum_size.y = 40.0


static func style_hud_button(btn: Button, accent: Color = COL_PRIMARY, radius: int = 6, pad_x: int = 9, pad_y: int = 5) -> void:
	var role: String = button_role_for(accent)
	var is_danger: bool = role == "danger"
	var is_gold: bool = role == "gold"
	var rr: int = clampi(radius, 4, 8)
	var py: int = pad_y + (3 if touch_mode_active else 0)
	btn.focus_mode = Control.FOCUS_NONE
	var n_bg: Color = COL_AMBER_SOFT if is_gold else (COL_RED_SOFT if is_danger else COL_HUD_SURFACE)
	var n_bd: Color = COL_HUD_GOLD_BORDER if is_gold else (COL_DANGER_BORDER if is_danger else COL_HUD_BORDER)
	var h_bg: Color = COL_RED_SOFT.darkened(0.06) if is_danger else COL_HUD_SURFACE_HOVER
	var h_bd: Color = COL_RED if is_danger else (COL_GOLD if is_gold else COL_AGENCY)
	btn.add_theme_stylebox_override("normal", make_box(n_bg, n_bd, rr, 1, pad_x, py, 0))
	btn.add_theme_stylebox_override("hover", make_box(h_bg, h_bd, rr, 1, pad_x, py, 0))
	btn.add_theme_stylebox_override("pressed", make_box(COL_AGENCY_SOFT, COL_AGENCY, rr, 1, pad_x, py, 0))
	btn.add_theme_stylebox_override("disabled", make_box(COL_SURFACE_ALT, COL_BORDER_LIGHT, rr, 1, pad_x, py, 0))
	btn.add_theme_color_override("font_color", COL_RED_DARK if is_danger else (COL_GOLD_DARK if is_gold else COL_HUD_TEXT))
	btn.add_theme_color_override("font_hover_color", COL_RED_DARK if is_danger else COL_AGENCY_DARK)
	btn.add_theme_color_override("font_pressed_color", COL_AGENCY_DARK)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)
	btn.add_theme_color_override("icon_normal_color", Color.WHITE)
	btn.add_theme_color_override("icon_hover_color", Color(1.06, 1.06, 1.06, 1.0))
	btn.add_theme_color_override("icon_pressed_color", Color(0.92, 0.92, 0.92, 1.0))


static func style_hud_pill_tab(btn: Button, active: bool) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	var py: int = 8 if touch_mode_active else 5
	if active:
		var sb_n: StyleBoxFlat = make_box(COL_AGENCY, COL_AGENCY_DARK, 8, 1, 10, py, 2)
		sb_n.border_width_bottom = 1
		sb_n.shadow_color = COL_SHADOW
		var sb_h: StyleBoxFlat = make_box(COL_AGENCY_HOVER, COL_AGENCY_DARK, 8, 1, 10, py, 3)
		sb_h.border_width_bottom = 1
		sb_h.shadow_color = COL_SHADOW
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", make_box(COL_AGENCY_DARK, COL_AGENCY_DARK, 8, 1, 10, py, 0))
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", Color.WHITE)
		btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		btn.add_theme_color_override("icon_hover_color", Color(1.08, 1.08, 1.08, 1.0))
	else:
		btn.add_theme_stylebox_override("normal", make_box(Color(1, 1, 1, 0), Color(0, 0, 0, 0), 9, 0, 9, py, 0))
		btn.add_theme_stylebox_override("hover", make_box(COL_HUD_SURFACE_HOVER, Color(0, 0, 0, 0), 9, 0, 9, py, 0))
		btn.add_theme_stylebox_override("pressed", make_box(COL_HUD_SURFACE, Color(0, 0, 0, 0), 9, 0, 9, py, 0))
		btn.add_theme_color_override("font_color", COL_TEXT_SUB)
		btn.add_theme_color_override("font_hover_color", COL_HUD_TEXT)
		btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		btn.add_theme_color_override("icon_hover_color", Color(1.06, 1.06, 1.06, 1.0))


static func style_close_brass_button(btn: Button) -> void:
	# 商业级现代圆角方钮关闭键（常态静谧冷瓷、悬停柔红提示、按下珊瑚红；矢量居中抗锯齿 × 告别发虚与椭圆凸点）
	btn.focus_mode = Control.FOCUS_NONE
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if btn.size_flags_vertical == Control.SIZE_FILL:
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var r: int = 9 if btn.custom_minimum_size.x >= 32.0 else 7
	var sb_n: StyleBoxFlat = make_box(COL_SURFACE_ALT, COL_CARD_BORDER, r, 1, 0, 0, 0)
	sb_n.corner_detail = 12
	var sb_h: StyleBoxFlat = make_box(COL_RED_SOFT, COL_DANGER_BORDER, r, 1, 0, 0, 2)
	sb_h.corner_detail = 12
	var sb_p: StyleBoxFlat = make_box(COL_RED, COL_RED_DARK, r, 1, 0, 0, 0)
	sb_p.corner_detail = 12
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("disabled", make_box(COL_SURFACE_SOFT, COL_BORDER_LIGHT, r, 1, 0, 0, 0))
	# 保留 btn.text = "✕" 供辅助/调试检索，视觉层改用精准几何居中矢量 × 渲染
	var invis: Color = Color(0, 0, 0, 0)
	btn.add_theme_color_override("font_color", invis)
	btn.add_theme_color_override("font_hover_color", invis)
	btn.add_theme_color_override("font_pressed_color", invis)
	btn.add_theme_color_override("font_disabled_color", invis)
	if not btn.has_meta("_vec_close_drawn"):
		btn.set_meta("_vec_close_drawn", true)
		btn.draw.connect(func() -> void:
			var sz: Vector2 = btn.size
			var c: Vector2 = sz * 0.5
			var arm: float = clampf(minf(sz.x, sz.y) * 0.19, 4.5, 7.5)
			var mode: int = btn.get_draw_mode()
			var col: Color = Color.WHITE if (mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED) else (COL_RED_DARK if mode == BaseButton.DRAW_HOVER else COL_TEXT_SUB)
			var w: float = 1.85
			var p1: Vector2 = c + Vector2(-arm, -arm)
			var p2: Vector2 = c + Vector2(arm, arm)
			var p3: Vector2 = c + Vector2(arm, -arm)
			var p4: Vector2 = c + Vector2(-arm, arm)
			btn.draw_line(p1, p2, col, w, true)
			btn.draw_line(p3, p4, col, w, true)
			for pt in [p1, p2, p3, p4]:
				btn.draw_circle(pt, w * 0.45, col)
		)


static func style_segmented_tab(btn: Button, active: bool, underline_col: Color = COL_PRIMARY, pad_x: int = 14, pad_y: int = 0, touch_min_h: int = 0) -> void:
	# Design System V2.8 统一分段签（对照规范图 #03 03-SegmentedTabBar：H:36px | Active: 2px Underline #3B6E5C）
	# 全工程分段签的唯一形态：激活签 = 凸起象牙签 + 底部 2px 主题色下划线；未激活签 = 纯文字签。
	# underline_col 默认即鼠尾草绿 COL_PRIMARY；pad_y <= 0 时按触控模式自动取 8 / 6；
	# touch_min_h > 0 时，触控模式下补足最小触控高度（默认 0 = 不干预，保持既有按钮高度不变）。
	# 注意：本函数只负责「分段签」外观，不改光标；调用方需自行保证手型光标
	# （attach_button_juice 或显式设置 mouse_default_cursor_shape）。
	btn.focus_mode = Control.FOCUS_NONE
	var py: int = pad_y if pad_y > 0 else (8 if touch_mode_active else 6)
	var ul: Color = underline_col
	if active:
		var sb_a: StyleBoxFlat = StyleBoxFlat.new()
		sb_a.bg_color = COL_SURFACE_RAISED
		sb_a.border_color = ul
		sb_a.border_width_left = 1
		sb_a.border_width_right = 1
		sb_a.border_width_top = 1
		sb_a.border_width_bottom = 2
		sb_a.corner_radius_top_left = 8
		sb_a.corner_radius_top_right = 8
		sb_a.corner_radius_bottom_left = 4
		sb_a.corner_radius_bottom_right = 4
		sb_a.content_margin_left = pad_x
		sb_a.content_margin_right = pad_x
		sb_a.content_margin_top = py
		sb_a.content_margin_bottom = py
		sb_a.shadow_color = Color(0.06, 0.11, 0.20, 0.14)
		sb_a.shadow_size = 4
		sb_a.shadow_offset = Vector2(0, 2)
		btn.add_theme_stylebox_override("normal", sb_a)
		btn.add_theme_stylebox_override("hover", sb_a)
		btn.add_theme_stylebox_override("pressed", sb_a)
		btn.add_theme_color_override("font_color", COL_TEXT)
		btn.add_theme_color_override("font_hover_color", COL_TEXT)
		btn.add_theme_color_override("font_pressed_color", COL_TEXT)
		btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		btn.add_theme_color_override("icon_hover_color", Color(1.06, 1.06, 1.06, 1.0))
	else:
		var sb_i: StyleBoxFlat = make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 7, 0, pad_x, py, 0)
		var sb_h: StyleBoxFlat = make_box(COL_TAB_HOVER_WASH, COL_BORDER_LIGHT, 7, 1, pad_x, py, 0)
		btn.add_theme_stylebox_override("normal", sb_i)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", make_box(COL_PRIMARY_SOFT, ul, 7, 1, pad_x, py, 0))
		btn.add_theme_color_override("font_color", COL_TEXT_SUB)
		btn.add_theme_color_override("font_hover_color", COL_TEXT)
		btn.add_theme_color_override("font_pressed_color", ul)
		btn.add_theme_color_override("icon_normal_color", Color(0.88, 0.88, 0.86, 0.85))
		btn.add_theme_color_override("icon_hover_color", Color.WHITE)
	if touch_mode_active and touch_min_h > 0 and btn.custom_minimum_size.y < float(touch_min_h):
		btn.custom_minimum_size.y = float(touch_min_h)


static func style_pill_tab(btn: Button, active: bool, accent: Color = COL_PRIMARY) -> void:
	# Design System V2.8 文件夹式凸起象牙签 + 2px 主题色底边横条（对照设计规范图 #03 03-SegmentedTabBar）
	# 既有调用方行为保持不变：下划线仍取该页签自带语义色（代理蓝 / 黄铜金 / 鼠尾草绿）。
	# 新接入的界面请改用 style_segmented_tab()，以收敛为单一「绿下划线」形态。
	var act_col: Color = COL_AGENCY if accent == COL_AGENCY else (COL_GOLD if accent == COL_GOLD else COL_PRIMARY)
	style_segmented_tab(btn, active, act_col)


static func apply_disabled_state(btn: Button, reason: String = "") -> void:
	# Design System V2.8 统一禁用态：暖沙浅凹底 + 1px 淡描边 + 灰墨字 + 指针复位 + 可选原因提示。
	# 内边距与圆角沿用按钮「正常态」stylebox，避免可用↔禁用切换时尺寸跳动。
	if btn == null:
		return
	var px: int = 12
	var py: int = 6
	var rr: int = 7
	var sb_n: StyleBox = btn.get_theme_stylebox("normal")
	if sb_n is StyleBoxFlat:
		var sbf: StyleBoxFlat = sb_n as StyleBoxFlat
		px = maxi(4, int(sbf.content_margin_left))
		py = maxi(2, int(sbf.content_margin_top))
		rr = maxi(2, int(sbf.corner_radius_top_left))
	btn.disabled = true
	btn.add_theme_stylebox_override("disabled", make_box(COL_DISABLED_BG, COL_DISABLED_BORDER, rr, 1, px, py, 0))
	btn.add_theme_color_override("font_disabled_color", COL_DISABLED_TEXT)
	btn.add_theme_color_override("icon_disabled_color", COL_DISABLED_BORDER)
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
	if not reason.is_empty():
		btn.tooltip_text = reason


static var _opt1_daylight_shader: Shader = null


static func make_opt1_daylight_material(strength: float = 0.72, warm_desat: float = 0.58, lift: float = 0.03) -> ShaderMaterial:
	if _opt1_daylight_shader == null:
		_opt1_daylight_shader = load("res://assets/shaders/opt1_daylight_grade.gdshader") as Shader
	if _opt1_daylight_shader == null:
		return null
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _opt1_daylight_shader
	mat.set_shader_parameter("u_strength", strength)
	mat.set_shader_parameter("u_warm_desat", warm_desat)
	mat.set_shader_parameter("u_lift", lift)
	return mat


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
