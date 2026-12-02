class_name ThemeFactory
extends RefCounted

const COL_BG: Color = Color("#EEF4FA")
const COL_SURFACE: Color = Color("#FFFFFF")
const COL_SURFACE_ALT: Color = Color("#F8FAFC")
const COL_BORDER: Color = Color("#CBD5E1")
const COL_PRIMARY: Color = Color("#2563EB")
const COL_PRIMARY_HOVER: Color = Color("#1D4ED8")
const COL_AMBER: Color = Color("#F59E0B")
const COL_AMBER_HOVER: Color = Color("#D97706")
const COL_GREEN: Color = Color("#10B981")
const COL_GREEN_DARK: Color = Color("#059669")
const COL_RED: Color = Color("#EF4444")
const COL_PURPLE: Color = Color("#7C3AED")
const COL_TEXT: Color = Color("#0F172A")
const COL_MUTED: Color = Color("#475569")

static var _cached_font: SystemFont = null


static func get_cjk_font() -> Font:
	if _cached_font == null:
		_cached_font = SystemFont.new()
		_cached_font.font_names = PackedStringArray([
			"Microsoft YaHei UI",
			"Microsoft YaHei",
			"PingFang SC",
			"Noto Sans CJK SC",
			"SimHei",
			"Arial"
		])
		_cached_font.antialiasing = TextServer.FONT_ANTIALIASING_LCD
		_cached_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return _cached_font


static func build_app_theme() -> Theme:
	var th: Theme = Theme.new()
	var font: Font = get_cjk_font()
	th.default_font = font
	th.default_font_size = 14

	th.set_color("font_color", "Label", COL_TEXT)
	th.set_color("font_color", "Button", COL_TEXT)
	th.set_color("font_hover_color", "Button", COL_TEXT)
	th.set_color("font_pressed_color", "Button", COL_TEXT)
	th.set_color("font_disabled_color", "Button", Color("#94A3B8"))
	th.set_color("font_color", "LineEdit", COL_TEXT)
	th.set_color("font_placeholder_color", "LineEdit", Color("#94A3B8"))
	th.set_color("default_color", "RichTextLabel", COL_TEXT)

	th.set_stylebox("normal", "Button", make_box(COL_SURFACE, COL_BORDER, 8, 1, 10, 6))
	th.set_stylebox("hover", "Button", make_box(Color("#EFF6FF"), COL_PRIMARY, 8, 1, 10, 6))
	th.set_stylebox("pressed", "Button", make_box(Color("#DBEAFE"), COL_PRIMARY_HOVER, 8, 1, 10, 6))
	th.set_stylebox("disabled", "Button", make_box(Color("#F1F5F9"), Color("#E2E8F0"), 8, 1, 10, 6))
	th.set_stylebox("panel", "PanelContainer", make_box(COL_SURFACE, COL_BORDER, 12, 1, 14, 12))
	th.set_stylebox("normal", "LineEdit", make_box(COL_SURFACE, COL_BORDER, 8, 1, 10, 6))
	th.set_stylebox("focus", "LineEdit", make_box(COL_SURFACE, COL_PRIMARY, 8, 2, 10, 6))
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
		sb.shadow_color = Color(0.06, 0.09, 0.16, 0.12)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, 3)
	return sb


static func style_accent_button(btn: Button, bg: Color, hover: Color, text_col: Color = Color.WHITE) -> void:
	btn.add_theme_stylebox_override("normal", make_box(bg, bg.darkened(0.1), 9, 1, 14, 8, 3))
	btn.add_theme_stylebox_override("hover", make_box(hover, hover.darkened(0.12), 9, 1, 14, 8, 4))
	btn.add_theme_stylebox_override("pressed", make_box(hover.darkened(0.12), hover.darkened(0.2), 9, 1, 14, 8, 1))
	btn.add_theme_stylebox_override("disabled", make_box(Color("#CBD5E1"), Color("#CBD5E1"), 9, 0, 14, 8, 0))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)


static func fmt_money(val: int) -> String:
	var sign_s: String = "-" if val < 0 else ""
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
