class_name UiWidgets
extends RefCounted


static func make_label(text: String, size: int = 14, col: Color = ThemeFactory.COL_TEXT, bold: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", ThemeFactory.get_bold_font())
	return l


static func make_badge(text: String, bg: Color, fg: Color) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, bg.darkened(0.08), 11, 1, 9, 2))
	var l: Label = make_label(text, 11, fg, true)
	pc.add_child(l)
	return pc


static func make_kpi_tile(title: String, value: String, accent: Color = ThemeFactory.COL_TEXT, bg: Color = ThemeFactory.COL_SURFACE) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, ThemeFactory.COL_CARD_BORDER, 11, 1, 14, 10, 3))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)
	var bar_hb: HBoxContainer = HBoxContainer.new()
	bar_hb.add_theme_constant_override("separation", 6)
	vb.add_child(bar_hb)
	var dot: ColorRect = ColorRect.new()
	dot.color = accent
	dot.custom_minimum_size = Vector2(18, 3)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_hb.add_child(dot)
	bar_hb.add_child(make_label(title, 11, ThemeFactory.COL_MUTED, true))
	vb.add_child(make_label(value, 19, accent, true))
	return pc


static func make_icon_button(label_text: String, icon_name: String, min_w: float = 0.0) -> Button:
	var b: Button = Button.new()
	b.text = label_text
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.expand_icon = false
	if min_w > 0.0:
		b.custom_minimum_size = Vector2(min_w, 38)
	var tex: Texture2D = ThemeFactory.get_icon(icon_name)
	if tex != null:
		b.icon = tex
		b.add_theme_constant_override("h_separation", 7)
	attach_button_juice(b)
	return b


static func attach_button_juice(b: Button) -> void:
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.mouse_entered.connect(func() -> void:
		if b.disabled:
			return
		b.pivot_offset = b.size * 0.5
		var tw: Tween = b.create_tween()
		tw.tween_property(b, "scale", Vector2(GameFeelConfig.BUTTON_HOVER_SCALE, GameFeelConfig.BUTTON_HOVER_SCALE), 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)
	b.mouse_exited.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		var tw: Tween = b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)
	b.button_down.connect(func() -> void:
		if b.disabled:
			return
		b.pivot_offset = b.size * 0.5
		b.scale = Vector2(GameFeelConfig.BUTTON_PRESS_SCALE, GameFeelConfig.BUTTON_PRESS_SCALE)
	)
	b.button_up.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		var tw: Tween = b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


static func make_section_header(title: String, subtitle: String = "") -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.add_child(make_label(title, 16, ThemeFactory.COL_TEXT, true))
	if not subtitle.is_empty():
		vb.add_child(make_label(subtitle, 12, ThemeFactory.COL_MUTED))
	return vb


static func make_stat_bar(label_text: String, val: int, max_val: int, bar_col: Color) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var l: Label = make_label(label_text, 12, ThemeFactory.COL_TEXT_SUB)
	l.custom_minimum_size = Vector2(74, 0)
	hb.add_child(l)
	var pb: ProgressBar = ProgressBar.new()
	pb.max_value = float(maxi(1, max_val))
	pb.value = float(clampi(val, 0, max_val))
	pb.show_percentage = false
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.custom_minimum_size = Vector2(0, 9)
	pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(bar_col, Color(0, 0, 0, 0), 5, 0, 0, 0))
	hb.add_child(pb)
	var vl: Label = make_label(str(val), 12, bar_col.darkened(0.1), true)
	vl.custom_minimum_size = Vector2(28, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(vl)
	return hb


static func make_card(accent_left: Color = Color(0, 0, 0, 0), bg: Color = ThemeFactory.COL_SURFACE) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = ThemeFactory.make_box(bg, ThemeFactory.COL_CARD_BORDER, 12, 1, 15, 11, 4)
	if accent_left.a > 0.01:
		sb.border_width_top = 0
		sb.border_width_right = 0
		sb.border_width_bottom = 0
		sb.border_width_left = 4
		sb.border_color = accent_left
		sb.shadow_size = 5
		sb.shadow_color = Color(0.08, 0.11, 0.19, 0.10)
	pc.add_theme_stylebox_override("panel", sb)
	return pc


static func make_portrait_box(tex: Texture2D, sz: int = 56, border_col: Color = ThemeFactory.COL_BORDER, radius: int = 12) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.custom_minimum_size = Vector2(sz, sz)
	pc.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_SOFT, border_col, radius, 2, 0, 0, 2))
	if tex != null:
		var tr: TextureRect = TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(sz - 4, sz - 4)
		pc.add_child(tr)
	return pc


static func make_product_thumb(category_id: int, sz: int = 58, bg: Color = ThemeFactory.COL_SURFACE_ALT) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.custom_minimum_size = Vector2(sz, sz)
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, ThemeFactory.COL_BORDER_LIGHT, 10, 1, 4, 4))
	var tex: Texture2D = ThemeFactory.get_product_tex(category_id)
	if tex != null:
		var tr: TextureRect = TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(sz - 8, sz - 8)
		pc.add_child(tr)
	return pc


static func animate_fade_in(ctrl: Control) -> void:
	ctrl.modulate.a = 0.0
	ctrl.pivot_offset = ctrl.size * 0.5
	ctrl.scale = Vector2(GameFeelConfig.MODAL_START_SCALE, GameFeelConfig.MODAL_START_SCALE)
	var tw: Tween = ctrl.create_tween().set_parallel(true)
	tw.tween_property(ctrl, "modulate:a", 1.0, GameFeelConfig.MODAL_POP_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, GameFeelConfig.MODAL_POP_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# 12 个月收支与净变动可视化柱状+折线图表（完整支持正负零基线）
class CashflowChart extends Control:
	var history: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(0, 150)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func set_history(h: Array) -> void:
		history = h
		queue_redraw()

	func _draw() -> void:
		var font: Font = ThemeFactory.get_cjk_font()
		draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.COL_SURFACE_ALT, true)
		draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.COL_CARD_BORDER, false, 1.0)

		if history.is_empty():
			var msg: String = "推进首月结算后，此处自动绘制近 12 个月营收、支出与净现金流趋势图"
			var ms: Vector2 = font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			draw_string(font, Vector2((size.x - ms.x) * 0.5, size.y * 0.5 + 5), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeFactory.COL_MUTED)
			return

		var slice: Array = history.slice(maxi(0, history.size() - 12))
		var pad_l: float = 72.0
		var pad_r: float = 24.0
		var pad_t: float = 30.0
		var pad_b: float = 34.0
		var plot_w: float = maxf(120.0, size.x - pad_l - pad_r)
		var plot_h: float = maxf(70.0, size.y - pad_t - pad_b)

		var max_v: float = 10000.0
		var min_v: float = 0.0
		for rec in slice:
			max_v = maxf(max_v, float(int(rec.get("revenue", 0))))
			max_v = maxf(max_v, float(int(rec.get("fixed_cost", 0))))
			max_v = maxf(max_v, float(int(rec.get("net_delta", 0))))
			min_v = minf(min_v, float(int(rec.get("net_delta", 0))))
		max_v *= 1.12
		if min_v < 0.0:
			min_v = minf(min_v * 1.25, -max_v * 0.16)
		var span: float = maxf(1.0, max_v - min_v)
		var zero_y: float = pad_t + plot_h * (max_v / span)

		# 水平辅助网格与刻度
		for g in range(5):
			var frac: float = float(g) / 4.0
			var val: float = min_v + span * frac
			var gy: float = pad_t + plot_h * (1.0 - frac)
			draw_line(Vector2(pad_l, gy), Vector2(pad_l + plot_w, gy), Color("#E2E8F0"), 1.0)
			draw_string(font, Vector2(6, gy + 4), ThemeFactory.fmt_compact_money(int(round(val))), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_MUTED)

		# 醒目 ¥0 零基线（特别是存在负净变动时）
		if min_v < 0.0:
			draw_dashed_line(Vector2(pad_l, zero_y), Vector2(pad_l + plot_w, zero_y), Color("#64748B"), 1.4, 5.0)
			draw_string(font, Vector2(pad_l - 22, zero_y + 4), "¥0", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#475569"))

		# 顶部图例
		draw_rect(Rect2(pad_l, 8, 10, 10), ThemeFactory.COL_GREEN, true)
		draw_string(font, Vector2(pad_l + 15, 17), "月度营收", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT_SUB)
		draw_rect(Rect2(pad_l + 82, 8, 10, 10), Color("#FCA5A5"), true)
		draw_string(font, Vector2(pad_l + 97, 17), "固定支出", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT_SUB)
		draw_line(Vector2(pad_l + 168, 13), Vector2(pad_l + 186, 13), ThemeFactory.COL_PRIMARY, 2.4)
		draw_string(font, Vector2(pad_l + 192, 17), "净变动折线（含里程碑/理财，负值标红）", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT_SUB)

		var n: int = slice.size()
		var eff_slots: int = maxi(4, n)
		var step: float = plot_w / float(eff_slots)
		var offset_x: float = pad_l + (plot_w - step * float(n)) * 0.5
		var bar_w: float = clampf(step * 0.24, 10.0, 26.0)
		var line_pts: PackedVector2Array = PackedVector2Array()
		var line_neg: Array = []

		for i in range(n):
			var rec: Dictionary = slice[i]
			var cx: float = offset_x + step * (float(i) + 0.5)
			var rev_y: float = pad_t + plot_h * ((max_v - float(int(rec.get("revenue", 0)))) / span)
			var exp_y: float = pad_t + plot_h * ((max_v - float(int(rec.get("fixed_cost", 0)))) / span)
			var net_v: float = float(int(rec.get("net_delta", 0)))
			var net_y: float = pad_t + plot_h * ((max_v - net_v) / span)

			draw_rect(Rect2(cx - bar_w - 2.0, rev_y, bar_w, maxf(2.0, zero_y - rev_y)), ThemeFactory.COL_GREEN, true)
			draw_rect(Rect2(cx + 2.0, exp_y, bar_w, maxf(2.0, zero_y - exp_y)), Color("#FCA5A5"), true)
			line_pts.append(Vector2(cx, net_y))
			line_neg.append(net_v < 0.0)

			var dstr: String = String(rec.get("date", "")).right(3)
			draw_string(font, Vector2(cx - 12, size.y - 10), dstr, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_MUTED)

		if line_pts.size() >= 2:
			draw_polyline(line_pts, ThemeFactory.COL_PRIMARY, 2.4, true)
		for i in range(line_pts.size()):
			var pt: Vector2 = line_pts[i]
			var pc: Color = ThemeFactory.COL_RED_DARK if bool(line_neg[i]) else ThemeFactory.COL_PRIMARY
			draw_circle(pt, 4.2, pc)
			draw_circle(pt, 2.0, Color.WHITE)
