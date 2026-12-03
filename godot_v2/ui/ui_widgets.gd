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
		# 整洁商业刻度取整（¥1万 / ¥2.5万 / ¥5万 / ¥10万 阶梯）
		var raw_span: float = maxf(10000.0, max_v * 1.15)
		var step_u: float = 5000.0
		if raw_span > 2000000.0:
			step_u = 500000.0
		elif raw_span > 500000.0:
			step_u = 100000.0
		elif raw_span > 160000.0:
			step_u = 50000.0
		elif raw_span > 60000.0:
			step_u = 25000.0
		elif raw_span > 25000.0:
			step_u = 10000.0
		max_v = ceilf(raw_span / step_u) * step_u
		if min_v < 0.0:
			min_v = -ceilf(absf(min_v * 1.2) / step_u) * step_u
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
			# 柔和半透面积填充增强商业折线层次
			var fill_poly: PackedVector2Array = PackedVector2Array(line_pts)
			fill_poly.append(Vector2(line_pts[line_pts.size() - 1].x, zero_y))
			fill_poly.append(Vector2(line_pts[0].x, zero_y))
			draw_colored_polygon(fill_poly, Color(ThemeFactory.COL_PRIMARY.r, ThemeFactory.COL_PRIMARY.g, ThemeFactory.COL_PRIMARY.b, 0.10))
			draw_polyline(line_pts, ThemeFactory.COL_PRIMARY, 2.6, true)
		for i in range(line_pts.size()):
			var pt: Vector2 = line_pts[i]
			var pc: Color = ThemeFactory.COL_RED_DARK if bool(line_neg[i]) else ThemeFactory.COL_PRIMARY
			draw_circle(pt, 4.4, pc)
			draw_circle(pt, 2.0, Color.WHITE)


# 品类市场份额三段可视化占比条（我方蓝 vs 头号劲敌红 vs 其余灰）
class MarketShareBar extends Control:
	var player_pct: int = 35
	var rival_pct: int = 25
	var rival_name: String = ""
	var _bg_box: StyleBoxFlat = null
	var _fg_box: StyleBoxFlat = null

	func _init(p_pct: int = 35, r_pct: int = 25, r_name: String = "") -> void:
		player_pct = clampi(p_pct, 0, 100)
		rival_pct = clampi(r_pct, 0, maxi(0, 100 - player_pct))
		rival_name = r_name
		_bg_box = ThemeFactory.make_box(Color("#E5E0D5"), Color(0, 0, 0, 0), 4, 0, 0, 0)
		_fg_box = ThemeFactory.make_box(ThemeFactory.COL_GREEN_DARK if player_pct >= 45 else ThemeFactory.COL_PRIMARY, Color(0, 0, 0, 0), 4, 0, 0, 0)
		custom_minimum_size = Vector2(0, 32)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var bold_f: Font = ThemeFactory.get_bold_font()
		var cjk_f: Font = ThemeFactory.get_cjk_font()
		var top_txt: String = "我方市占 %d%%" % player_pct
		var p_col: Color = ThemeFactory.COL_GREEN_DARK if player_pct >= 45 else ThemeFactory.COL_PRIMARY
		draw_string(bold_f, Vector2(0, 12), top_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, p_col)
		var right_txt: String = "劲敌：%s (%d%%)" % [rival_name, rival_pct] if not rival_name.is_empty() else "蓝海赛道 · 暂无强劲同品"
		var rw: float = cjk_f.get_string_size(right_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(cjk_f, Vector2(maxf(92.0, size.x - rw), 12), right_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_RED_DARK if not rival_name.is_empty() else ThemeFactory.COL_TEAL)

		var bar_y: float = 18.0
		var bar_h: float = 9.0
		var bw: float = maxf(40.0, size.x)
		draw_style_box(_bg_box, Rect2(0, bar_y, bw, bar_h))
		var pw: float = bw * (float(player_pct) / 100.0)
		if pw > 2.0:
			draw_style_box(_fg_box, Rect2(0, bar_y, pw, bar_h))
		var rw_bar: float = bw * (float(rival_pct) / 100.0)
		if rw_bar > 2.0:
			draw_rect(Rect2(pw + 1.5, bar_y, minf(rw_bar, maxf(0.0, bw - pw - 1.5)), bar_h), Color("#DC2626"), true)


# 研发三轴侧重雷达图（我方蓝色多边形 vs 市场偏好虚线金框）
class SpecRadarChart extends Control:
	var dim_names: Array = ["维度一", "维度二", "维度三"]
	var target_w: Array = [4, 3, 3]
	var player_w: Array = [4, 3, 3]
	var _bg_box: StyleBoxFlat = null

	func _init(names: Array = [], targets: Array = [], player: Array = []) -> void:
		if names.size() >= 3:
			dim_names = names
		if targets.size() >= 3:
			target_w = targets
		if player.size() >= 3:
			player_w = player
		_bg_box = ThemeFactory.make_box(Color("#0F1A2E"), ThemeFactory.COL_HUD_GOLD_BORDER, 11, 1, 0, 0)
		custom_minimum_size = Vector2(184, 108)

	func _draw() -> void:
		var bold_f: Font = ThemeFactory.get_bold_font()
		var cjk_f: Font = ThemeFactory.get_cjk_font()
		draw_style_box(_bg_box, Rect2(Vector2.ZERO, size))
		var ctr: Vector2 = Vector2(size.x * 0.5, size.y * 0.54)
		var rad: float = minf(size.x * 0.28, size.y * 0.34)
		var angs: Array = [-PI * 0.5, PI * 0.1667, PI * 0.8333]

		# 同心网格三角
		for ring in [0.35, 0.68, 1.0]:
			var rpts: PackedVector2Array = PackedVector2Array()
			for a in angs:
				rpts.append(ctr + Vector2(cos(a), sin(a)) * (rad * float(ring)))
			rpts.append(rpts[0])
			draw_polyline(rpts, Color(1, 1, 1, 0.14 if ring < 1.0 else 0.28), 1.0, true)
		for a in angs:
			draw_line(ctr, ctr + Vector2(cos(a), sin(a)) * rad, Color(1, 1, 1, 0.16), 1.0)

		# 市场目标权重（鎏金虚线三角）
		var tpts: PackedVector2Array = PackedVector2Array()
		var ppts: PackedVector2Array = PackedVector2Array()
		for i in range(3):
			var a: float = float(angs[i])
			var tf: float = clampf(float(target_w[i]) / 7.5, 0.18, 1.0)
			var pf: float = clampf(float(player_w[i]) / 7.5, 0.18, 1.0)
			tpts.append(ctr + Vector2(cos(a), sin(a)) * (rad * tf))
			ppts.append(ctr + Vector2(cos(a), sin(a)) * (rad * pf))
		draw_colored_polygon(tpts, Color(0.95, 0.76, 0.32, 0.12))
		for i in range(3):
			draw_dashed_line(tpts[i], tpts[(i + 1) % 3], ThemeFactory.COL_GOLD_LIGHT, 1.6, 4.0)

		# 玩家当前投入（科技蓝实心三角 + 节点）
		draw_colored_polygon(ppts, Color(0.23, 0.51, 0.96, 0.34))
		var pclosed: PackedVector2Array = PackedVector2Array(ppts)
		pclosed.append(ppts[0])
		draw_polyline(pclosed, Color("#60A5FA"), 2.2, true)
		for pt in ppts:
			draw_circle(pt, 3.4, Color("#60A5FA"))
			draw_circle(pt, 1.5, Color.WHITE)

		# 顶点轴标签与底部左右分置图例（绝不与顶标签碰撞）
		var l_top: String = String(dim_names[0]).left(4)
		var l_br: String = String(dim_names[1]).left(4)
		var l_bl: String = String(dim_names[2]).left(4)
		var w0: float = bold_f.get_string_size(l_top, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(bold_f, Vector2(ctr.x - w0 * 0.5, ctr.y - rad - 5.0), l_top, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#F8FAFC"))
		draw_string(bold_f, Vector2(ctr.x + rad * 0.58, ctr.y + rad * 0.70), l_br, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#CBD5E1"))
		var w2: float = bold_f.get_string_size(l_bl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(bold_f, Vector2(ctr.x - rad * 0.58 - w2, ctr.y + rad * 0.70), l_bl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#CBD5E1"))
		draw_string(cjk_f, Vector2(8, size.y - 6), "蓝:投入", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#60A5FA"))
		var lg_r: String = "金虚:市场"
		var lg_rw: float = cjk_f.get_string_size(lg_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_string(cjk_f, Vector2(size.x - lg_rw - 8, size.y - 6), lg_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeFactory.COL_GOLD_LIGHT)


# 友商外交关系阶梯光谱条（敌对 -60 ← 中立 0 → 战略盟友 +40）
class RelationSpectrumBar extends Control:
	var relation: int = 0
	var _bg_box: StyleBoxFlat = null

	func _init(rel_v: int = 0) -> void:
		relation = clampi(rel_v, -60, 60)
		_bg_box = ThemeFactory.make_box(Color("#E5E0D5"), Color(0, 0, 0, 0), 4, 0, 0, 0)
		custom_minimum_size = Vector2(0, 28)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var cjk_f: Font = ThemeFactory.get_cjk_font()
		var bold_f: Font = ThemeFactory.get_bold_font()
		var bw: float = maxf(120.0, size.x)
		var by: float = 7.0
		var bh: float = 7.0
		# 三段色带：敌对红 / 中立暖灰 / 盟友翠绿
		draw_style_box(_bg_box, Rect2(0, by, bw, bh))
		draw_rect(Rect2(0, by, bw * 0.42, bh), Color(0.86, 0.15, 0.15, 0.28), true)
		draw_rect(Rect2(bw * 0.58, by, bw * 0.42, bh), Color(0.06, 0.72, 0.50, 0.28), true)
		# 中立 0 刻度与盟友 +40 门槛线
		var x_zero: float = bw * 0.5
		var x_ally: float = bw * (100.0 / 120.0)
		draw_line(Vector2(x_zero, by - 3), Vector2(x_zero, by + bh + 3), Color("#64748B"), 1.5)
		draw_line(Vector2(x_ally, by - 3), Vector2(x_ally, by + bh + 3), ThemeFactory.COL_GOLD, 1.8)
		# 当前关系指示点
		var frac: float = clampf(float(relation + 60) / 120.0, 0.03, 0.97)
		var mx: float = bw * frac
		var mcol: Color = ThemeFactory.COL_GREEN_DARK if relation >= 15 else (ThemeFactory.COL_RED_DARK if relation <= -10 else ThemeFactory.COL_PRIMARY)
		if relation >= 0:
			draw_rect(Rect2(x_zero, by, mx - x_zero, bh), mcol, true)
		else:
			draw_rect(Rect2(mx, by, x_zero - mx, bh), mcol, true)
		draw_circle(Vector2(mx, by + bh * 0.5), 5.5, mcol)
		draw_circle(Vector2(mx, by + bh * 0.5), 2.2, Color.WHITE)
		# 底部刻度文案
		draw_string(cjk_f, Vector2(0, 26), "敌对 (−60)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_RED_DARK)
		var mw0: float = cjk_f.get_string_size("中立 (0)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(cjk_f, Vector2(x_zero - mw0 * 0.5, 26), "中立 (0)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_MUTED)
		var mwa: float = bold_f.get_string_size("战略盟友 (+40★)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(bold_f, Vector2(bw - mwa, 26), "战略盟友 (+40★)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_GREEN_DARK)
