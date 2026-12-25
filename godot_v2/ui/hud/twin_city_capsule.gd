class_name TwinCityCapsule
extends PanelContainer

# v3.7 底部左侧拇指区双城切换胶囊（>= 44dp、零裸 Hex、1240/1060/<1060 响应式折收）。

signal city_selected(city_id: String)
signal open_sv_requested

var _btn_zgc: Button = null
var _btn_sv: Button = null
var _status_lbl: Label = null
var _last_sig: String = ""


func _init() -> void:
	name = "TwinCityCapsule"
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 14, 1, 8, 4))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(hb)

	_btn_zgc = Button.new()
	_btn_zgc.text = "中关村"
	_btn_zgc.custom_minimum_size = Vector2(74, 44)
	_btn_zgc.add_theme_font_size_override("font_size", 13)
	_btn_zgc.pressed.connect(func() -> void: city_selected.emit("zgc"))
	UiWidgets.attach_button_juice(_btn_zgc)
	hb.add_child(_btn_zgc)

	_btn_sv = Button.new()
	_btn_sv.text = "硅谷"
	_btn_sv.custom_minimum_size = Vector2(74, 44)
	_btn_sv.add_theme_font_size_override("font_size", 13)
	_btn_sv.pressed.connect(_on_sv_pressed)
	UiWidgets.attach_button_juice(_btn_sv)
	hb.add_child(_btn_sv)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_SUB)
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(_status_lbl)

	visible = false


var _sv_opened_cached: bool = false


func _on_sv_pressed() -> void:
	if _sv_opened_cached:
		city_selected.emit("sv")
	else:
		open_sv_requested.emit()


func refresh(state: GameState, vp_width: float) -> void:
	if state == null:
		visible = false
		return
	var info: Dictionary = SiliconValleySim.capsule_summary(state)
	var show_cap: bool = bool(info.get("visible", false))
	visible = show_cap
	if not show_cap:
		return
	_sv_opened_cached = bool(info.get("sv_opened", false))
	var cur_city: String = String(info.get("active_city", "zgc"))
	var tier: int = 2 if vp_width >= 1240.0 else (1 if vp_width >= 1060.0 else 0)
	var sig: String = "%s|%s|%d|%d|%d|%d|%d|%.2f" % [
		cur_city,
		str(_sv_opened_cached),
		tier,
		int(info.get("sv_site_count", 0)),
		int(info.get("active_blueprints", 0)),
		int(info.get("ready_blueprints", 0)),
		int(info.get("bubble_months", 0)),
		float(info.get("fx", 8.28)),
	]
	if sig == _last_sig:
		return
	_last_sig = sig

	_btn_zgc.text = "中关村"
	if _sv_opened_cached:
		_btn_sv.text = "硅谷"
		_btn_sv.modulate = ThemeFactory.COL_SURFACE_RAISED
	else:
		_btn_sv.text = "硅谷·未开"
		var faded: Color = ThemeFactory.COL_SURFACE_RAISED
		faded.a = 0.72
		_btn_sv.modulate = faded

	var zgc_bg: Color = ThemeFactory.COL_CITY_ZGC if cur_city == "zgc" else ThemeFactory.COL_CITY_ZGC_SOFT
	var zgc_fg: Color = ThemeFactory.COL_SURFACE_RAISED if cur_city == "zgc" else ThemeFactory.COL_CITY_ZGC
	_style_pill_btn(_btn_zgc, zgc_bg, zgc_fg, ThemeFactory.COL_CITY_ZGC)

	var sv_active: bool = _sv_opened_cached and cur_city == "sv"
	var sv_bg: Color = ThemeFactory.COL_CITY_SV if sv_active else ThemeFactory.COL_CITY_SV_SOFT
	var sv_fg: Color = ThemeFactory.COL_SURFACE_RAISED if sv_active else ThemeFactory.COL_CITY_SV
	_style_pill_btn(_btn_sv, sv_bg, sv_fg, ThemeFactory.COL_CITY_SV)

	if tier == 0:
		_status_lbl.visible = false
		return
	_status_lbl.visible = true
	var parts: PackedStringArray = PackedStringArray()
	parts.append("USD %.2f" % float(info.get("fx", 8.28)))
	if _sv_opened_cached:
		parts.append("据点 %d" % int(info.get("sv_site_count", 0)))
		if tier >= 2:
			var rbp: int = int(info.get("ready_blueprints", 0))
			var abp: int = int(info.get("active_blueprints", 0))
			if rbp > 0:
				parts.append("待回传蓝图 %d" % rbp)
			elif abp > 0:
				parts.append("在研蓝图 %d" % abp)
			elif bool(info.get("is_bubble", false)):
				parts.append("抄底余 %d月" % int(info.get("bubble_months", 0)))
			else:
				parts.append("北美 %s" % ThemeFactory.fmt_compact_money(int(info.get("na_last_net", 0))))
	else:
		parts.append("点击补开湾区据点")
	_status_lbl.text = " · ".join(parts)


static func _style_pill_btn(btn: Button, bg: Color, fg: Color, border: Color) -> void:
	var sb_n: StyleBoxFlat = ThemeFactory.make_box(bg, border, 10, 1, 10, 4)
	var sb_h: StyleBoxFlat = ThemeFactory.make_box(bg.lightened(0.08), border, 10, 1, 10, 4)
	var sb_p: StyleBoxFlat = ThemeFactory.make_box(bg.darkened(0.10), border, 10, 1, 10, 4)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("focus", sb_h)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
