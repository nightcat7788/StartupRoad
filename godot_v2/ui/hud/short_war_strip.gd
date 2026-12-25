class_name ShortWarStrip
extends PanelContainer

# v3.7 做空保卫战顶部 28px 常驻朱红战况条（零裸 Hex，仅在活跃做空战期间显示，不弹窗打断）。

signal open_defense_requested

var _lbl: Label = null
var _btn: Button = null


func _init() -> void:
	name = "ShortWarStrip"
	custom_minimum_size = Vector2(0, 28)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SHORT_ALERT, ThemeFactory.COL_SHORT_ALERT, 6, 1, 10, 2))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(hb)

	_lbl = Label.new()
	_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl.clip_text = true
	_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lbl.add_theme_font_size_override("font_size", 12)
	_lbl.add_theme_color_override("font_color", ThemeFactory.COL_SURFACE_RAISED)
	hb.add_child(_lbl)

	_btn = Button.new()
	_btn.text = "进入反击 →"
	_btn.custom_minimum_size = Vector2(92, ThemeFactory.eff_btn_height(24.0))
	_btn.add_theme_font_size_override("font_size", 12)
	var bsb_n: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_SHORT_ALERT, 5, 1, 8, 1)
	var bsb_h: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_SHORT_ALERT, 5, 1, 8, 1)
	var bsb_p: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SHORT_ALERT_SOFT, ThemeFactory.COL_SHORT_ALERT, 5, 1, 8, 1)
	_btn.add_theme_stylebox_override("normal", bsb_n)
	_btn.add_theme_stylebox_override("hover", bsb_h)
	_btn.add_theme_stylebox_override("pressed", bsb_p)
	_btn.add_theme_color_override("font_color", ThemeFactory.COL_SHORT_ALERT)
	_btn.add_theme_color_override("font_hover_color", ThemeFactory.COL_SHORT_ALERT)
	_btn.pressed.connect(func() -> void: open_defense_requested.emit())
	UiWidgets.attach_button_juice(_btn)
	hb.add_child(_btn)
	visible = false


func refresh(state: GameState) -> void:
	if state == null or not bool(state.short_war.get("active", false)):
		visible = false
		return
	var sw: Dictionary = state.short_war
	var is_touch_sw: bool = ThemeFactory.touch_mode_active
	custom_minimum_size = Vector2(0, 46 if is_touch_sw else 30)
	if _btn != null:
		_btn.custom_minimum_size = Vector2(104 if is_touch_sw else 92, ThemeFactory.eff_btn_height(24.0))
	var rem_m: int = maxi(0, int(sw.get("months_limit", 3)) - int(sw.get("months_elapsed", 0)))
	_lbl.text = "海外做空战 · %s · 压制值 %d · 剩余 %d 月" % [String(sw.get("seller_name", "做空机构")), int(sw.get("pressure", 0)), rem_m]
	visible = true
