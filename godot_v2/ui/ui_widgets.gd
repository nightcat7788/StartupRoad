class_name UiWidgets
extends RefCounted

# 缩放动画句柄挂在控件的 meta 上：Godot 不会自动取消上一个 tween，
# 引导脉冲与按钮自身的悬停/按压动画会互相覆盖，所以起新动画前先杀掉上一个。
const SCALE_TWEEN_META: String = "ui_scale_tween"


static func _kill_scale_tween(b: Control) -> void:
	if not b.has_meta(SCALE_TWEEN_META):
		return
	var prev: Variant = b.get_meta(SCALE_TWEEN_META)
	if prev is Tween:
		var ptw: Tween = prev
		if ptw.is_valid():
			ptw.kill()
	b.remove_meta(SCALE_TWEEN_META)


static func _start_scale_tween(b: Control) -> Tween:
	# 起新缩放动画前先杀掉上一个，避免两个 tween 同时写 scale 互相打架
	_kill_scale_tween(b)
	var tw: Tween = b.create_tween()
	b.set_meta(SCALE_TWEEN_META, tw)
	return tw


static func set_center_pivot(c: Control) -> void:
	# 缩放动画的锚点要落在控件正中；控件刚入树时容器还没布局（size 为 0），
	# 这时定锚点会让缩放朝右下方生长，所以等布局（resized 回调）后再定，
	# 并且后续尺寸变化时继续跟随，避免锚点停在旧尺寸的正中。
	if c.size.x > 0.0 and c.size.y > 0.0:
		c.pivot_offset = c.size * 0.5
		return
	c.resized.connect(func() -> void:
		if is_instance_valid(c):
			c.pivot_offset = c.size * 0.5
	)


static func make_label(text: String, size: int = 14, col: Color = ThemeFactory.COL_TEXT, bold: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	# 商业可读性底线：正文/注释中文字号不低于 12px（1366×768 密集中文仍清晰）
	l.add_theme_font_size_override("font_size", 12 if size == 11 else size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", ThemeFactory.get_bold_font())
	return l


static func make_badge(text: String, bg: Color, fg: Color) -> PanelContainer:
	# 游戏式方角印签：圆角 5、无描边；蓝/紫/青等「信息型」浅色底归一为羊皮纸中性签，只保留盈亏/预警/鎏金三类语义色争夺视线
	var eff_bg: Color = bg
	var eff_fg: Color = fg
	if bg.v > 0.85 and bg.s < 0.16:
		var hdeg: float = fg.h * 360.0
		var is_info_hue: bool = fg.s > 0.18 and (hdeg >= 165.0 and hdeg < 300.0)
		if is_info_hue or fg.s <= 0.18:
			eff_bg = Color("#E8DECB")
			eff_fg = ThemeFactory.COL_TEXT_SUB if fg.s <= 0.18 else ThemeFactory.COL_BRAND_NAVY_RAISED
	var pc: PanelContainer = PanelContainer.new()
	if bg.s >= 0.30 and bg.v < 0.85:
		var bh: float = bg.h * 360.0
		if bh >= 165.0 and bh < 335.0:
			# 饱和蓝/紫实心徽章归一为品牌墨蓝底鎏金字（流派、进度百分比等）
			eff_bg = ThemeFactory.COL_BRAND_NAVY_RAISED
			eff_fg = ThemeFactory.COL_GOLD_LIGHT
	var hairline_c: Color = Color(eff_fg.r, eff_fg.g, eff_fg.b, 0.22)
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(eff_bg, hairline_c, 6, 1, 8, 2))
	var l: Label = make_label(text, 11, eff_fg, true)
	l.add_theme_font_size_override("font_size", 11)
	pc.add_child(l)
	return pc


static func make_kpi_tile(title: String, value: String, accent: Color = ThemeFactory.COL_TEXT, bg: Color = ThemeFactory.COL_SURFACE) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# DESIGN.md 英雄数据牌：象牙暖白底 + 1px 暖石细边 + 暖炭微阴影 + 3x13 语义竖标
	var sb_k: StyleBoxFlat = ThemeFactory.make_box(Color("#FFFDF8") if bg == ThemeFactory.COL_SURFACE else bg, ThemeFactory.COL_CARD_BORDER, 10, 1, 14, 10, 3)
	sb_k.shadow_color = Color(0.14, 0.12, 0.09, 0.09)
	pc.add_theme_stylebox_override("panel", sb_k)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)
	var bar_hb: HBoxContainer = HBoxContainer.new()
	bar_hb.add_theme_constant_override("separation", 6)
	vb.add_child(bar_hb)
	var val_col: Color = accent if (accent.s > 0.25 and button_safe_value_hue(accent)) else ThemeFactory.COL_BRAND_NAVY
	var dot: ColorRect = ColorRect.new()
	dot.color = val_col if val_col != ThemeFactory.COL_BRAND_NAVY else ThemeFactory.COL_GOLD
	dot.custom_minimum_size = Vector2(3, 13)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_hb.add_child(dot)
	bar_hb.add_child(make_label(title, 12, ThemeFactory.COL_MUTED, true))
	vb.add_child(make_label(value, 20, val_col, true))
	return pc


static func button_safe_value_hue(c: Color) -> bool:
	# KPI 数值仅保留盈（墨绿）/亏（朱砂）/鎏金三种语义色，其余蓝紫青归一为品牌墨蓝，消除彩虹数据牌
	var role: String = ThemeFactory.button_role_for(c)
	return role == "positive" or role == "danger" or role == "gold"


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
		b.add_theme_constant_override("icon_max_width", 20)
		b.add_theme_constant_override("h_separation", 6)
	attach_button_juice(b)
	return b


static func attach_button_juice(b: Button) -> void:
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.mouse_entered.connect(func() -> void:
		if b.disabled:
			return
		b.pivot_offset = b.size * 0.5
		var tw: Tween = _start_scale_tween(b)
		tw.tween_property(b, "scale", Vector2(GameFeelConfig.BUTTON_HOVER_SCALE, GameFeelConfig.BUTTON_HOVER_SCALE), 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)
	b.mouse_exited.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		var tw: Tween = _start_scale_tween(b)
		tw.tween_property(b, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)
	b.button_down.connect(func() -> void:
		if b.disabled:
			return
		b.pivot_offset = b.size * 0.5
		# 按压是直接写 scale，先杀掉还在跑的缩放动画（引导脉冲/悬停），
		# 否则 Godot 不会取消旧 tween，按压动画会被脉冲动画覆盖回去
		_kill_scale_tween(b)
		b.scale = Vector2(GameFeelConfig.BUTTON_PRESS_SCALE, GameFeelConfig.BUTTON_PRESS_SCALE)
	)
	b.button_up.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		var tw: Tween = _start_scale_tween(b)
		tw.tween_property(b, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


static func pulse_highlight(b: Button) -> void:
	# 引导目标按钮的一次性脉冲：打 meta 供测试断言，再做两次缩放脉冲把视线拉过去
	b.set_meta("guide_pulsed", true)
	# 脉冲计数与 tween 句柄：测试要能区分「脉冲真的在动」与「只打了个标记」
	b.set_meta("guide_pulse_count", int(b.get_meta("guide_pulse_count", 0)) + 1)
	# 锚点等一次布局后再定（控件入树前 size 为 0，此时定锚点会停在左上角）
	set_center_pivot(b)
	var tw: Tween = _start_scale_tween(b)
	b.set_meta("guide_pulse_tween", tw)
	tw.tween_property(b, "scale", Vector2(1.06, 1.06), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(b, "scale", Vector2(1.06, 1.06), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


static func apply_affordability(btn: Button, cash: int, cost: int, extra_disabled: bool = false) -> bool:
	var lacking: bool = cost > 0 and cash < cost
	if extra_disabled or lacking:
		btn.disabled = true
	if lacking and btn.tooltip_text.is_empty():
		btn.tooltip_text = "现金不足（还差 %s）" % ThemeFactory.fmt_compact_money(cost - cash)
	return not btn.disabled


static func clear_children_safe(container: Node) -> void:
	if container == null:
		return
	for ch in container.get_children():
		if ch is CanvasItem:
			ch.visible = false
		container.remove_child(ch)
		ch.call_deferred("queue_free")


static func make_section_header(title: String, subtitle: String = "") -> VBoxContainer:
	# 章节抬头：鎏金竖标 + 墨蓝粗体标题，建立「章节 > 卡片 > 正文」三级信息层次
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	var th: HBoxContainer = HBoxContainer.new()
	th.add_theme_constant_override("separation", 8)
	vb.add_child(th)
	var mark: ColorRect = ColorRect.new()
	mark.color = ThemeFactory.COL_GOLD
	mark.custom_minimum_size = Vector2(3, 16)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(mark)
	var tl: Label = make_label(title, 16, ThemeFactory.COL_BRAND_NAVY, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	th.add_child(tl)
	if not subtitle.is_empty():
		var sl: Label = make_label(subtitle, 12, ThemeFactory.COL_MUTED)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(sl)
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
	# DESIGN.md 内容卡：象牙纸底 + 1px 暖石细边 + 暖炭橄榄微投影 + 贴合 10px 圆角内收的 2px 顶部语义金属条
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = ThemeFactory.make_box(bg, ThemeFactory.COL_CARD_BORDER, 10, 1, 15, 11, 4)
	sb.shadow_color = Color(0.14, 0.12, 0.09, 0.08)
	if accent_left.a > 0.01:
		var role: String = ThemeFactory.button_role_for(accent_left)
		var strip_c: Color = ThemeFactory.COL_GOLD
		if role == "danger":
			strip_c = ThemeFactory.COL_BRAND_CINNABAR
		elif role == "positive":
			strip_c = ThemeFactory.COL_PRIMARY
		elif accent_left.s < 0.22:
			strip_c = ThemeFactory.COL_CARD_BORDER
		sb.border_width_top = 1
		sb.border_color = ThemeFactory.COL_CARD_BORDER
		sb.shadow_size = 4
		sb.shadow_color = Color(0.14, 0.12, 0.09, 0.09)
		pc.add_theme_stylebox_override("panel", sb)
		pc.draw.connect(func() -> void:
			pc.draw_rect(Rect2(Vector2(10.0, 0.0), Vector2(maxf(0.0, pc.size.x - 20.0), 2.0)), strip_c)
		)
		return pc
	pc.add_theme_stylebox_override("panel", sb)
	return pc


static func make_portrait_box(tex: Texture2D, sz: int = 56, border_col: Color = ThemeFactory.COL_BORDER, radius: int = 12) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.custom_minimum_size = Vector2(sz, sz)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	if ctrl.has_meta("_fade_tw"):
		var prev_tw: Variant = ctrl.get_meta("_fade_tw")
		if prev_tw is Tween and (prev_tw as Tween).is_valid():
			(prev_tw as Tween).kill()
	ctrl.modulate.a = 0.0
	var ref_sz: Vector2 = ctrl.custom_minimum_size if (ctrl.custom_minimum_size.x >= 100.0 and ctrl.custom_minimum_size.y >= 100.0) else ctrl.size
	ctrl.pivot_offset = ref_sz * 0.5
	ctrl.scale = Vector2(GameFeelConfig.MODAL_START_SCALE, GameFeelConfig.MODAL_START_SCALE)
	var tw: Tween = ctrl.create_tween().set_parallel(true)
	ctrl.set_meta("_fade_tw", tw)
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
			var r_bar: float = float(maxi(int(rec.get("revenue", 0)), int(rec.get("sales_revenue", 0))))
			var d_line: float = float(int(rec.get("month_cash_delta", rec.get("net_delta", 0))))
			max_v = maxf(max_v, r_bar)
			max_v = maxf(max_v, float(int(rec.get("fixed_cost", 0))))
			max_v = maxf(max_v, d_line)
			min_v = minf(min_v, d_line)
		# 全尺度动态整洁商业刻度（从 ¥1万 到 ¥100亿 自动适配 1/2/5 整洁步长）
		var raw_span: float = maxf(10000.0, max_v * 1.15)
		var mag: float = pow(10.0, floorf(log(raw_span) / log(10.0)))
		var norm_s: float = raw_span / maxf(1.0, mag)
		var step_u: float = mag * (0.25 if norm_s <= 2.2 else (0.50 if norm_s <= 5.5 else 1.0))
		step_u = maxf(5000.0, step_u)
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
			draw_line(Vector2(pad_l, gy), Vector2(pad_l + plot_w, gy), Color("#E2D7C2"), 1.0)
			draw_string(font, Vector2(6, gy + 4), ThemeFactory.fmt_compact_money(int(round(val))), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_MUTED)

		# 醒目 ¥0 零基线（特别是存在负净变动时）
		if min_v < 0.0:
			draw_dashed_line(Vector2(pad_l, zero_y), Vector2(pad_l + plot_w, zero_y), Color("#8C8576"), 1.4, 5.0)
			draw_string(font, Vector2(pad_l - 22, zero_y + 4), "¥0", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#6B6F7C"))

		# 顶部图例
		draw_rect(Rect2(pad_l, 8, 10, 10), ThemeFactory.COL_GREEN, true)
		draw_string(font, Vector2(pad_l + 15, 17), "月度营收", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT_SUB)
		draw_rect(Rect2(pad_l + 82, 8, 10, 10), Color("#D9A396"), true)
		draw_string(font, Vector2(pad_l + 97, 17), "固定支出", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT_SUB)
		draw_line(Vector2(pad_l + 168, 13), Vector2(pad_l + 186, 13), ThemeFactory.COL_PRIMARY, 2.4)
		draw_string(font, Vector2(pad_l + 192, 17), "整月现金净变动（含手动进货/融资，负值标红）", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT_SUB)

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
			var rev_val: float = float(maxi(int(rec.get("revenue", 0)), int(rec.get("sales_revenue", 0))))
			var rev_y: float = pad_t + plot_h * ((max_v - rev_val) / span)
			var exp_y: float = pad_t + plot_h * ((max_v - float(int(rec.get("fixed_cost", 0)))) / span)
			var net_v: float = float(int(rec.get("month_cash_delta", rec.get("net_delta", 0))))
			var net_y: float = pad_t + plot_h * ((max_v - net_v) / span)

			draw_rect(Rect2(cx - bar_w - 2.0, rev_y, bar_w, maxf(2.0, zero_y - rev_y)), ThemeFactory.COL_GREEN, true)
			draw_rect(Rect2(cx + 2.0, exp_y, bar_w, maxf(2.0, zero_y - exp_y)), Color("#D9A396"), true)
			if n <= 6:
				var rev_i: int = int(rec.get("revenue", 0))
				if rev_i > 0:
					var rev_s: String = ThemeFactory.fmt_compact_money(rev_i)
					var rw_s: float = font.get_string_size(rev_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
					var lbl_y: float = maxf(pad_t + 9.0, minf(rev_y, net_y) - 8.0)
					draw_string(font, Vector2(cx - bar_w * 0.5 - 3.0 - rw_s * 0.5, lbl_y), rev_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeFactory.COL_GREEN_DARK)
			line_pts.append(Vector2(cx, net_y))
			line_neg.append(net_v < 0.0)

			var dstr: String = String(rec.get("date", "")).right(3)
			draw_string(font, Vector2(cx - 12, size.y - 10), dstr, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_MUTED)

		if line_pts.size() >= 2:
			# 逐段凸多边形面积填充（跨零自动拆分，彻底杜绝自交多边形三角剖分报错）
			var fill_c: Color = Color(ThemeFactory.COL_PRIMARY.r, ThemeFactory.COL_PRIMARY.g, ThemeFactory.COL_PRIMARY.b, 0.10)
			for si in range(line_pts.size() - 1):
				var p0: Vector2 = line_pts[si]
				var p1: Vector2 = line_pts[si + 1]
				if absf(p1.x - p0.x) < 0.5:
					continue
				var d0: float = p0.y - zero_y
				var d1: float = p1.y - zero_y
				if d0 * d1 < 0.0:
					var t_z: float = absf(d0) / maxf(0.001, absf(d0) + absf(d1))
					var xz: float = lerpf(p0.x, p1.x, t_z)
					var pz: Vector2 = Vector2(xz, zero_y)
					if absf(d0) > 0.5 and absf(xz - p0.x) > 0.5:
						draw_colored_polygon(PackedVector2Array([p0, pz, Vector2(p0.x, zero_y)]), fill_c)
					if absf(d1) > 0.5 and absf(p1.x - xz) > 0.5:
						draw_colored_polygon(PackedVector2Array([pz, p1, Vector2(p1.x, zero_y)]), fill_c)
				elif absf(d0) > 0.5 or absf(d1) > 0.5:
					draw_colored_polygon(PackedVector2Array([p0, p1, Vector2(p1.x, zero_y), Vector2(p0.x, zero_y)]), fill_c)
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
	var dark_mode: bool = false
	var _bg_box: StyleBoxFlat = null
	var _fg_box: StyleBoxFlat = null

	func _init(p_pct: int = 35, r_pct: int = 25, r_name: String = "", p_dark: bool = false) -> void:
		player_pct = clampi(p_pct, 0, 100)
		rival_pct = clampi(r_pct, 0, maxi(0, 100 - player_pct))
		rival_name = r_name
		dark_mode = p_dark
		_bg_box = ThemeFactory.make_box(Color("#DFD8C8"), Color("#CCC3B1"), 4, 1, 0, 0)
		_fg_box = ThemeFactory.make_box(Color("#3A785E") if player_pct >= 45 else Color("#46788E"), Color(0, 0, 0, 0), 4, 0, 0, 0)
		custom_minimum_size = Vector2(0, 28 if dark_mode else 32)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var bold_f: Font = ThemeFactory.get_bold_font()
		var cjk_f: Font = ThemeFactory.get_cjk_font()
		var top_txt: String = "我方市占 %d%%" % player_pct
		var p_col: Color = ThemeFactory.COL_GREEN_DARK if player_pct >= 45 else Color("#325D70")
		draw_string(bold_f, Vector2(0, 11), top_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, p_col)
		var right_txt: String = "劲敌：%s (%d%%)" % [rival_name, rival_pct] if not rival_name.is_empty() else "蓝海赛道 · 暂无强劲同品"
		var rw: float = cjk_f.get_string_size(right_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var r_col: Color = ThemeFactory.COL_RED_DARK if not rival_name.is_empty() else ThemeFactory.COL_PRIMARY
		draw_string(cjk_f, Vector2(maxf(92.0, size.x - rw), 11), right_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, r_col)

		var bar_y: float = 16.0
		var bar_h: float = 8.0 if dark_mode else 9.0
		var bw: float = maxf(40.0, size.x)
		draw_style_box(_bg_box, Rect2(0, bar_y, bw, bar_h))
		var pw: float = bw * (float(player_pct) / 100.0)
		if pw > 2.0:
			draw_style_box(_fg_box, Rect2(0, bar_y, pw, bar_h))
		var rw_bar: float = bw * (float(rival_pct) / 100.0)
		if rw_bar > 2.0:
			draw_rect(Rect2(pw + 1.5, bar_y, minf(rw_bar, maxf(0.0, bw - pw - 1.5)), bar_h), Color("#C26054"), true)


# 研发三轴侧重雷达图（暖纸工程图面：鼠尾草绿投入多边形 vs 古铜虚线市场偏好）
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
		_bg_box = ThemeFactory.make_box(Color("#ECE6D9"), Color("#CBC2B0"), 8, 1, 0, 0)
		custom_minimum_size = Vector2(184, 112)

	func _draw() -> void:
		var bold_f: Font = ThemeFactory.get_bold_font()
		draw_style_box(_bg_box, Rect2(Vector2.ZERO, size))
		var ctr: Vector2 = Vector2(size.x * 0.5, size.y * 0.46)
		var rad: float = minf(size.x * 0.20, size.y * 0.24)
		var angs: Array = [-PI * 0.5, PI * 0.1667, PI * 0.8333]

		# 同心网格三角
		for ring in [0.35, 0.68, 1.0]:
			var rpts: PackedVector2Array = PackedVector2Array()
			for a in angs:
				rpts.append(ctr + Vector2(cos(a), sin(a)) * (rad * float(ring)))
			rpts.append(rpts[0])
			draw_polyline(rpts, Color(0.22, 0.26, 0.24, 0.13 if ring < 1.0 else 0.26), 1.0, true)
		for a in angs:
			draw_line(ctr, ctr + Vector2(cos(a), sin(a)) * rad, Color(0.22, 0.26, 0.24, 0.15), 1.0)

		# 市场目标权重（哑光古铜虚线三角）
		var tpts: PackedVector2Array = PackedVector2Array()
		var ppts: PackedVector2Array = PackedVector2Array()
		for i in range(3):
			var a: float = float(angs[i])
			var tf: float = clampf(float(target_w[i]) / 7.5, 0.18, 1.0)
			var pf: float = clampf(float(player_w[i]) / 7.5, 0.18, 1.0)
			tpts.append(ctr + Vector2(cos(a), sin(a)) * (rad * tf))
			ppts.append(ctr + Vector2(cos(a), sin(a)) * (rad * pf))
		draw_colored_polygon(tpts, Color(0.75, 0.54, 0.20, 0.13))
		for i in range(3):
			draw_dashed_line(tpts[i], tpts[(i + 1) % 3], ThemeFactory.COL_GOLD, 1.6, 4.0)

		# 玩家当前投入（鼠尾草绿实心三角 + 节点）
		draw_colored_polygon(ppts, Color(0.23, 0.48, 0.38, 0.24))
		var pclosed: PackedVector2Array = PackedVector2Array(ppts)
		pclosed.append(ppts[0])
		draw_polyline(pclosed, Color("#35765C"), 2.2, true)
		for pt in ppts:
			draw_circle(pt, 3.4, Color("#35765C"))
			draw_circle(pt, 1.5, Color("#FAF7F0"))

		# 顶点轴标签与底部左右分置图例（绝不与顶标签碰撞）
		var l_top: String = String(dim_names[0]).left(4)
		var l_br: String = String(dim_names[1]).left(4)
		var l_bl: String = String(dim_names[2]).left(4)
		var w0: float = bold_f.get_string_size(l_top, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(bold_f, Vector2(ctr.x - w0 * 0.5, ctr.y - rad - 5.0), l_top, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_TEXT)
		draw_string(bold_f, Vector2(ctr.x + rad * 0.90, ctr.y + rad * 0.74), l_br, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_TEXT_SUB)
		var w2: float = bold_f.get_string_size(l_bl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(bold_f, Vector2(ctr.x - rad * 0.90 - w2, ctr.y + rad * 0.74), l_bl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_TEXT_SUB)
		draw_string(bold_f, Vector2(9, size.y - 8), "绿:投入", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeFactory.COL_GREEN_DARK)
		var lg_r: String = "金虚:市场"
		var lg_rw: float = bold_f.get_string_size(lg_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_string(bold_f, Vector2(size.x - lg_rw - 9, size.y - 8), lg_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeFactory.COL_AMBER_HOVER)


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


static func make_scroll_fade_overlay(canvas_col: Color, fade_h: float = 24.0) -> TextureRect:
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(canvas_col.r, canvas_col.g, canvas_col.b, 0.0),
		Color(canvas_col.r, canvas_col.g, canvas_col.b, 0.80),
		Color(canvas_col.r, canvas_col.g, canvas_col.b, 1.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
	var gtex: GradientTexture2D = GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	var tr: TextureRect = TextureRect.new()
	tr.texture = gtex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.anchor_left = 0.0
	tr.anchor_right = 1.0
	tr.anchor_top = 1.0
	tr.anchor_bottom = 1.0
	tr.offset_top = -fade_h
	tr.offset_bottom = 0.0
	return tr


static func attach_hud_badge_dot(btn: Button, dot_col: Color = Color("#EF4444")) -> PanelContainer:
	var dot: PanelContainer = PanelContainer.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.anchor_left = 1.0
	dot.anchor_right = 1.0
	dot.anchor_top = 0.0
	dot.anchor_bottom = 0.0
	dot.offset_left = -10.0
	dot.offset_top = 2.0
	dot.offset_right = -1.0
	dot.offset_bottom = 11.0
	dot.add_theme_stylebox_override("panel", ThemeFactory.make_box(dot_col, Color("#1A221F"), 6, 1, 0, 0, 2))
	dot.visible = false
	btn.add_child(dot)
	return dot


# 带金色里程碑刻度线的专业进度条（用于员工 80 默契晋升创业合伙人等门槛展示）
class MilestoneBar extends Control:
	var label_text: String = ""
	var val: int = 0
	var max_val: int = 100
	var milestone_val: int = 80
	var milestone_tag: String = "★80合伙人"
	var bar_col: Color = ThemeFactory.COL_PRIMARY
	var _track_sb: StyleBoxFlat = null
	var _fill_sb: StyleBoxFlat = null

	func _init(p_label: String, p_val: int, p_max: int, p_ms: int, p_tag: String, p_col: Color) -> void:
		label_text = p_label
		val = clampi(p_val, 0, p_max)
		max_val = maxi(1, p_max)
		milestone_val = clampi(p_ms, 1, max_val)
		milestone_tag = p_tag
		bar_col = p_col
		_track_sb = ThemeFactory.make_box(Color("#E5DDD0"), Color(0, 0, 0, 0), 5, 0, 0, 0)
		_fill_sb = ThemeFactory.make_box(bar_col, Color(0, 0, 0, 0), 5, 0, 0, 0)
		custom_minimum_size = Vector2(0, 28)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var cjk_f: Font = ThemeFactory.get_cjk_font()
		var bold_f: Font = ThemeFactory.get_bold_font()
		var lw: float = 72.0
		var rw: float = 44.0
		var bx: float = lw
		var bw: float = maxf(60.0, size.x - lw - rw)
		var by: float = 16.5
		var bh: float = 9.0
		draw_string(cjk_f, Vector2(0, by + 8), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT_SUB)
		draw_style_box(_track_sb, Rect2(bx, by, bw, bh))
		var fw: float = bw * (float(val) / float(max_val))
		if fw > 2.0:
			draw_style_box(_fill_sb, Rect2(bx, by, fw, bh))
		var mx: float = bx + bw * (float(milestone_val) / float(max_val))
		var reached: bool = val >= milestone_val
		var is_warn: bool = milestone_tag.begins_with("▲")
		var mcol: Color = ThemeFactory.COL_RED_DARK if is_warn else (ThemeFactory.COL_GOLD if reached else ThemeFactory.COL_AMBER_HOVER)
		draw_line(Vector2(mx, by - 3.0), Vector2(mx, by + bh + 2.0), mcol, 2.0)
		draw_circle(Vector2(mx, by - 3.0), 2.2, mcol)
		var tw: float = bold_f.get_string_size(milestone_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var tx: float = clampf(mx - tw * 0.5, bx, bx + bw - tw)
		draw_string(bold_f, Vector2(tx, 9.5), milestone_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, mcol)
		var vs: String = "%d/%d" % [val, milestone_val] if not reached else ("%d!" % val if is_warn else "%d★" % val)
		var vw: float = bold_f.get_string_size(vs, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(bold_f, Vector2(size.x - vw, by + 8), vs, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, bar_col.darkened(0.1))


# 地标抽屉专用：带建筑蓝图底纹、地段星级与规划标签的商业建筑预览舞台
class BlueprintPreviewStage extends Control:
	var btex: Texture2D = null
	var zone_text: String = ""
	var zone_col: Color = ThemeFactory.COL_PRIMARY
	var star_text: String = "★★★ 核心旺铺"
	var is_vacant_unbuilt: bool = false
	var _bg_sb: StyleBoxFlat = null
	var _badge_l_sb: StyleBoxFlat = null
	var _badge_r_sb: StyleBoxFlat = null

	func _init(p_tex: Texture2D, p_zone: String, p_zcol: Color, p_stars: String, p_vac: bool) -> void:
		btex = p_tex
		zone_text = p_zone
		zone_col = p_zcol
		star_text = p_stars
		is_vacant_unbuilt = p_vac
		var base_bg: Color = Color("#EAEFE6") if is_vacant_unbuilt else Color("#EFEBE0")
		_bg_sb = ThemeFactory.make_box(base_bg, Color("#CFC7B6") if not is_vacant_unbuilt else Color("#B8CEBE"), 12, 1, 0, 0)
		_badge_l_sb = ThemeFactory.make_box(Color(0.102, 0.125, 0.118, 0.90), zone_col, 8, 1, 0, 0)
		_badge_r_sb = ThemeFactory.make_box(Color(0.102, 0.125, 0.118, 0.90), ThemeFactory.COL_GOLD_LIGHT, 8, 1, 0, 0)
		custom_minimum_size = Vector2(0, 126)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var bold_f: Font = ThemeFactory.get_bold_font()
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		draw_style_box(_bg_sb, rect)
		# 暖石建筑图集坐标网格底纹
		var grid_col: Color = Color(0.22, 0.39, 0.32, 0.10) if is_vacant_unbuilt else Color(0.42, 0.36, 0.25, 0.10)
		var step: float = 20.0
		var gx: float = step
		while gx < size.x - 4.0:
			draw_line(Vector2(gx, 4.0), Vector2(gx, size.y - 4.0), grid_col, 1.0)
			gx += step
		var gy: float = step
		while gy < size.y - 4.0:
			draw_line(Vector2(4.0, gy), Vector2(size.x - 4.0, gy), grid_col, 1.0)
			gy += step
		# 柔和暖阳地基椭圆投影
		var cx: float = size.x * 0.5
		var base_y: float = size.y - 18.0
		draw_set_transform(Vector2(cx, base_y), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 66.0, Color(0.08, 0.16, 0.28, 0.12))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 居中高清 2.5D 大厦插画
		if btex != null:
			var tsz: Vector2 = btex.get_size()
			var max_h: float = size.y - 16.0
			var max_w: float = size.x * 0.66
			var sc: float = minf(max_h / maxf(1.0, tsz.y), max_w / maxf(1.0, tsz.x))
			var dw: float = tsz.x * sc
			var dh: float = tsz.y * sc
			var dst: Rect2 = Rect2(cx - dw * 0.5, size.y - dh - 9.0, dw, dh)
			draw_texture_rect(btex, dst, false, Color(1, 1, 1, 0.80 if is_vacant_unbuilt else 1.0))
		# 左上角规划分区徽章
		var lw: float = bold_f.get_string_size(zone_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 16.0
		draw_style_box(_badge_l_sb, Rect2(8.0, 8.0, lw, 20.0))
		draw_string(bold_f, Vector2(16.0, 22.0), zone_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#F8FAFC"))
		# 右下角地段评级徽章
		var rw: float = bold_f.get_string_size(star_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 16.0
		draw_style_box(_badge_r_sb, Rect2(size.x - rw - 8.0, size.y - 28.0, rw, 20.0))
		draw_string(bold_f, Vector2(size.x - rw, size.y - 14.0), star_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_GOLD_LIGHT)


# 生产工厂月产能实时监控条（带内嵌文字与 OEM 悬停产能预演色段）
class FactoryCapacityBar extends Control:
	var used_units: int = 0
	var total_units: int = 480
	var preview_units: int = 0
	var _track_sb: StyleBoxFlat = null
	var _used_sb: StyleBoxFlat = null
	var _prev_sb: StyleBoxFlat = null

	func _init(p_used: int, p_total: int) -> void:
		used_units = maxi(0, p_used)
		total_units = maxi(1, p_total)
		_track_sb = ThemeFactory.make_box(Color("#EAE5D8"), Color("#CFC8B8"), 8, 1, 0, 0)
		_used_sb = ThemeFactory.make_box(ThemeFactory.COL_TEAL, Color(0, 0, 0, 0), 7, 0, 0, 0)
		_prev_sb = ThemeFactory.make_box(Color(0.84, 0.62, 0.22, 0.52), Color(0.72, 0.49, 0.14, 0.90), 7, 1, 0, 0)
		custom_minimum_size = Vector2(0, 26)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func set_preview_units(p_units: int) -> void:
		preview_units = maxi(0, p_units)
		queue_redraw()

	func _draw() -> void:
		var bold_f: Font = ThemeFactory.get_bold_font()
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		draw_style_box(_track_sb, rect)
		# 4 段 25% 工业刻度线
		for qi in range(1, 4):
			var qx: float = size.x * (float(qi) * 0.25)
			draw_line(Vector2(qx, 3.0), Vector2(qx, size.y - 3.0), Color(0.05, 0.58, 0.53, 0.18), 1.0)
		var used_w: float = size.x * clampf(float(used_units) / float(total_units), 0.0, 1.0)
		if used_w > 2.0:
			draw_style_box(_used_sb, Rect2(1.0, 1.0, maxf(6.0, used_w - 2.0), size.y - 2.0))
		if preview_units > 0:
			var avail_u: int = maxi(0, total_units - used_units)
			var prev_u: int = mini(preview_units, avail_u)
			if prev_u > 0:
				var pw: float = size.x * clampf(float(prev_u) / float(total_units), 0.0, 1.0)
				draw_style_box(_prev_sb, Rect2(used_w + 1.0, 2.0, maxf(4.0, pw - 2.0), size.y - 4.0))
		var free_u: int = maxi(0, total_units - used_units)
		var txt: String = ""
		if preview_units > 0:
			var after_u: int = free_u - preview_units
			txt = "预演接单占用 %d 台 · 接单后剩余 %d / %d 台" % [preview_units, maxi(0, after_u), total_units] if after_u >= 0 else "产能不足（需 %d 台 · 仅剩 %d 台）" % [preview_units, free_u]
		elif used_units == 0:
			txt = "本月空闲产能 %d / %d 台 · 产线就绪随时可接单" % [free_u, total_units]
		else:
			txt = "已排产 %d / %d 台（利用率 %d%%）· 剩余空闲 %d 台" % [used_units, total_units, int(round(float(used_units) * 100.0 / float(total_units))), free_u]
		var tw: float = bold_f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var tcol: Color = Color.WHITE if (used_w > size.x * 0.56) else Color("#274C3E")
		draw_string(bold_f, Vector2((size.x - tw) * 0.5, size.y * 0.5 + 4.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tcol)


# ==============================================================================
# PC 策略大亨级护眼暖石游戏台原语（磨砂暖沙底盘 + 哑光古铜顶棱 + 内嵌凹槽仪表 + 实体 3D 浮雕键帽）
# 保留原生游戏器物质感，彻底消除暗绿黑底与高饱和荧光色块造成的视觉疲劳
# ==============================================================================
static func make_recessed_bay(
	bg: Color = Color("#E6E0D3"),
	border: Color = Color("#CFC6B4"),
	pad_x: int = 10,
	pad_y: int = 6
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = ThemeFactory.make_box(bg, border, 6, 1, pad_x, pad_y, 0)
	sb.border_width_bottom = 1
	return sb


static func make_console_metric(label_txt: String, val_txt: String, val_col: Color = ThemeFactory.COL_TEXT, compact: bool = false) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", make_recessed_bay(Color("#E6E0D3"), Color("#CFC6B4"), 9 if compact else 10, 3 if compact else 5))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1 if compact else 2)
	pc.add_child(vb)
	var lbl: Label = make_label(label_txt, 10, ThemeFactory.COL_MUTED, true)
	lbl.add_theme_font_size_override("font_size", 10)
	vb.add_child(lbl)
	var vl: Label = make_label(val_txt, 13 if compact else 14, val_col, true)
	vl.clip_text = true
	vb.add_child(vl)
	return pc


static func style_console_key(btn: Button, active: bool = false, accent: Color = ThemeFactory.COL_GOLD, compact: bool = true) -> void:
	# 实体 3D 浮雕键帽（护眼暖石基调）：仅选中/主操作填充柔和莫兰迪实色，其余按键保持克制暖石浅底+物理底棱，久看不累眼
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	btn.add_theme_font_size_override("font_size", 11 if compact else 12)
	var px: int = 8 if compact else 11
	var py: int = 3 if compact else 5
	if active:
		var act_bg: Color = Color("#B58234") if (accent == ThemeFactory.COL_GOLD or accent == ThemeFactory.COL_AMBER) else accent
		var sb_a: StyleBoxFlat = ThemeFactory.make_box(act_bg, act_bg.darkened(0.24), 6, 1, px, py, 1)
		sb_a.border_width_top = 1
		sb_a.border_width_bottom = 3
		sb_a.shadow_color = Color(0.14, 0.12, 0.09, 0.14)
		var sb_ah: StyleBoxFlat = ThemeFactory.make_box(act_bg.lightened(0.07), act_bg.darkened(0.20), 6, 1, px, py, 1)
		sb_ah.border_width_bottom = 3
		var sb_ap: StyleBoxFlat = ThemeFactory.make_box(act_bg.darkened(0.09), act_bg.darkened(0.30), 6, 1, px, py + 1, 0)
		sb_ap.border_width_bottom = 1
		btn.add_theme_stylebox_override("normal", sb_a)
		btn.add_theme_stylebox_override("hover", sb_ah)
		btn.add_theme_stylebox_override("pressed", sb_ap)
		var fg_a: Color = Color("#242B27") if act_bg.get_luminance() > 0.62 else Color("#FBF8F1")
		btn.add_theme_color_override("font_color", fg_a)
		btn.add_theme_color_override("font_hover_color", fg_a)
		btn.add_theme_color_override("font_pressed_color", fg_a)
		btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		btn.add_theme_color_override("icon_hover_color", Color(1.06, 1.06, 1.06, 1.0))
	else:
		var is_danger: bool = (accent == ThemeFactory.COL_RED or accent == ThemeFactory.COL_RED_DARK)
		var is_amber: bool = (accent == ThemeFactory.COL_AMBER or accent == ThemeFactory.COL_AMBER_HOVER)
		var is_green: bool = (accent == ThemeFactory.COL_GREEN or accent == ThemeFactory.COL_GREEN_DARK or accent == ThemeFactory.COL_PRIMARY)
		var bd_n: Color = Color("#D7B2AC") if is_danger else (Color("#D4C09A") if is_amber else (Color("#B4CDBF") if is_green else Color("#CCC3B2")))
		var bg_n: Color = Color("#F5E7E4") if is_danger else (Color("#F4ECD9") if is_amber else (Color("#E4EFE9") if is_green else Color("#F2EEE4")))
		var bg_h: Color = Color("#EEDAD6") if is_danger else (Color("#EDE2C9") if is_amber else (Color("#D6E7DE") if is_green else Color("#E8E2D4")))
		var fg_n: Color = Color("#943D33") if is_danger else (Color("#7C551C") if is_amber else (Color("#275943") if is_green else Color("#333C38")))
		var sb_n: StyleBoxFlat = ThemeFactory.make_box(bg_n, bd_n, 6, 1, px, py, 0)
		sb_n.border_width_bottom = 2
		var sb_h: StyleBoxFlat = ThemeFactory.make_box(bg_h, bd_n.darkened(0.14), 6, 1, px, py, 0)
		sb_h.border_width_bottom = 2
		var sb_p: StyleBoxFlat = ThemeFactory.make_box(Color("#DFD8C8"), Color("#A99E89"), 6, 1, px, py + 1, 0)
		sb_p.border_width_bottom = 1
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_p)
		btn.add_theme_stylebox_override("disabled", ThemeFactory.make_box(Color("#E3DDD0"), Color("#D2CAB9"), 6, 1, px, py, 0))
		btn.add_theme_color_override("font_color", fg_n)
		btn.add_theme_color_override("font_hover_color", fg_n.darkened(0.16))
		btn.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT)
		btn.add_theme_color_override("font_disabled_color", Color("#6E6A61"))
		btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		btn.add_theme_color_override("icon_hover_color", Color(1.06, 1.06, 1.06, 1.0))


static func make_console_section_header(title: String, subtitle: String = "") -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = ThemeFactory.make_box(Color("#F2EDE2"), Color("#D4CCBC"), 7, 1, 12, 7, 0)
	sb.border_width_left = 3
	sb.border_color = ThemeFactory.COL_GOLD
	pc.add_theme_stylebox_override("panel", sb)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	pc.add_child(vb)
	vb.add_child(make_label(title, 14, ThemeFactory.COL_TEXT, true))
	if not subtitle.is_empty():
		var sl: Label = make_label(subtitle, 11, ThemeFactory.COL_TEXT_SUB)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(sl)
	return pc


static func make_v_divider(col: Color = Color(0.55, 0.50, 0.40, 0.30), h: int = 16) -> ColorRect:
	var cr: ColorRect = ColorRect.new()
	cr.color = col
	cr.custom_minimum_size = Vector2(1, h)
	cr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return cr


static func make_score_shield(score_txt: String, sub_txt: String, bg: Color, fg: Color = Color("#2A322E")) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb: StyleBoxFlat = ThemeFactory.make_box(bg, fg.lerp(bg, 0.55), 6, 1, 9, 4, 1)
	sb.border_width_top = 2
	pc.add_theme_stylebox_override("panel", sb)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	pc.add_child(vb)
	var l1: Label = make_label(score_txt, 14, fg, true)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(l1)
	if not sub_txt.is_empty():
		var l2: Label = make_label(sub_txt, 9, Color(fg.r, fg.g, fg.b, 0.85), true)
		l2.add_theme_font_size_override("font_size", 9)
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(l2)
	return pc


static func make_mini_stat_bar(lbl_txt: String, val: int, fill_col: Color) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 5)
	var l0: Label = make_label("%s %d" % [lbl_txt, val], 10, fill_col.darkened(0.22), true)
	l0.add_theme_font_size_override("font_size", 10)
	l0.custom_minimum_size = Vector2(32, 0)
	hb.add_child(l0)
	var pb: ProgressBar = ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = clampf(float(val), 0.0, 100.0)
	pb.show_percentage = false
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.custom_minimum_size = Vector2(34, 6)
	pb.add_theme_stylebox_override("background", ThemeFactory.make_box(Color("#DDD6C6"), Color("#C9C0AD"), 3, 1, 0, 0))
	pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(fill_col, Color(0, 0, 0, 0), 3, 0, 0, 0))
	hb.add_child(pb)
	return hb


class SegmentedPipMeter extends Control:
	var filled: int = 3
	var total: int = 8
	var target_val: int = -1
	var fill_col: Color = Color("#3A7D63")

	func _init(p_filled: int, p_total: int, p_col: Color, p_target: int = -1) -> void:
		filled = clampi(p_filled, 0, p_total)
		total = maxi(1, p_total)
		fill_col = p_col
		target_val = p_target
		custom_minimum_size = Vector2(96, 18)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var gap: float = 3.0
		var seg_w: float = maxf(4.0, (size.x - gap * float(total - 1)) / float(total))
		var bar_y: float = 4.0
		var bar_h: float = maxf(8.0, size.y - 6.0)
		for i in range(total):
			var sx: float = float(i) * (seg_w + gap)
			var r: Rect2 = Rect2(sx, bar_y, seg_w, bar_h)
			var on: bool = i < filled
			draw_rect(r, fill_col if on else Color("#DDD6C6"), true)
			if on:
				draw_rect(Rect2(sx + 1.0, bar_y + 1.0, maxf(1.0, seg_w - 2.0), 2.0), fill_col.lightened(0.24), true)
			draw_rect(r, fill_col.darkened(0.18) if on else Color("#C4BAA7"), false, 1.0)
		# 在市场目标权重处绘制古铜基准准星刻度，直觉提示主流甜点位
		if target_val >= 1 and target_val <= total:
			var tx: float = float(target_val - 1) * (seg_w + gap) + seg_w * 0.5
			var tri: PackedVector2Array = PackedVector2Array([
				Vector2(tx - 3.5, 0.0),
				Vector2(tx + 3.5, 0.0),
				Vector2(tx, 4.0),
			])
			draw_colored_polygon(tri, ThemeFactory.COL_GOLD)


# ==============================================================================
# 原生 PC 大亨级自定义绘制护眼游戏台组件（暖石实体托盘 + 哑光古铜边角卡扣 + 柔和博物馆展台）
# ==============================================================================
class GameStageFrame extends PanelContainer:
	var bg_col: Color = Color("#F5F1E8")
	var accent_col: Color = Color("#B37E2F")
	var grid_col: Color = Color(0.45, 0.40, 0.32, 0.048)
	var draw_grid: bool = false
	var pad_x: int = 11
	var pad_y: int = 9
	var _base_sb: StyleBoxFlat

	func _init(
		p_bg: Color = Color("#F5F1E8"),
		p_accent: Color = Color("#B37E2F"),
		p_grid: Color = Color(0.45, 0.40, 0.32, 0.048),
		p_draw_grid: bool = false,
		p_px: int = 11,
		p_py: int = 9
	) -> void:
		bg_col = p_bg
		accent_col = p_accent
		grid_col = p_grid
		draw_grid = p_draw_grid
		pad_x = p_px
		pad_y = p_py
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.content_margin_left = pad_x
		sb.content_margin_right = pad_x
		sb.content_margin_top = pad_y
		sb.content_margin_bottom = pad_y
		add_theme_stylebox_override("panel", sb)
		var rim_col: Color = Color("#D0C7B5").lerp(accent_col, 0.24)
		_base_sb = ThemeFactory.make_box(bg_col, rim_col, 9, 1, 0, 0, 3)
		_base_sb.border_width_top = 2
		_base_sb.border_width_bottom = 3
		_base_sb.shadow_color = Color(0.18, 0.15, 0.11, 0.09)
		_base_sb.shadow_offset = Vector2(0, 2)

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		# 1. 实体暖石游戏托盘 + 柔和 3px 立体底棱（克制低对比边框，告别荧光框）
		draw_style_box(_base_sb, r)

		# 2. 顶部极轻柔光过渡带（模拟台灯/展柜顶光，无炫光）
		draw_rect(Rect2(3.0, 2.0, maxf(0.0, size.x - 6.0), minf(26.0, size.y * 0.24)), Color(accent_col.r, accent_col.g, accent_col.b, 0.035), true)

		# 3. 工程蓝图细底纹（仅研发图纸台开启，卖场卡片保持纯净护眼）
		if draw_grid and size.x > 40.0 and size.y > 40.0:
			var step: float = 24.0
			var gx: float = step
			while gx < size.x - 4.0:
				draw_line(Vector2(gx, 4.0), Vector2(gx, size.y - 4.0), grid_col, 1.0)
				gx += step
			var gy: float = step
			while gy < size.y - 4.0:
				draw_line(Vector2(4.0, gy), Vector2(size.x - 4.0, gy), grid_col, 1.0)
				gy += step

		# 4. 四角哑光古铜精工卡扣（低不透明度克制点缀，保留器物游戏感且不抢眼）
		var bc: Color = Color(accent_col.r, accent_col.g, accent_col.b, 0.42)
		var bl: float = 7.5
		var inset: float = 4.0
		draw_line(Vector2(inset, inset), Vector2(inset + bl, inset), bc, 1.4)
		draw_line(Vector2(inset, inset), Vector2(inset, inset + bl), bc, 1.4)
		draw_line(Vector2(size.x - inset, inset), Vector2(size.x - inset - bl, inset), bc, 1.4)
		draw_line(Vector2(size.x - inset, inset), Vector2(size.x - inset, inset + bl), bc, 1.4)
		draw_line(Vector2(inset, size.y - inset - 1.0), Vector2(inset + bl, size.y - inset - 1.0), bc, 1.4)
		draw_line(Vector2(inset, size.y - inset - 1.0), Vector2(inset, size.y - inset - bl - 1.0), bc, 1.4)
		draw_line(Vector2(size.x - inset, size.y - inset - 1.0), Vector2(size.x - inset - bl, size.y - inset - 1.0), bc, 1.4)
		draw_line(Vector2(size.x - inset, size.y - inset - 1.0), Vector2(size.x - inset, size.y - inset - bl - 1.0), bc, 1.4)


class ProductPedestal extends Control:
	var tex: Texture2D = null
	var accent_col: Color = Color("#B37E2F")
	var badge_txt: String = ""
	var badge_bg: Color = Color("#DFECE4")
	var badge_fg: Color = Color("#245C43")
	var dimmed: bool = false
	var _box_sb: StyleBoxFlat
	var _badge_sb: StyleBoxFlat

	func _init(
		category_id: int,
		p_size: int = 76,
		p_accent: Color = Color("#B37E2F"),
		p_badge: String = "",
		p_badge_bg: Color = Color("#DFECE4"),
		p_badge_fg: Color = Color("#245C43"),
		p_dimmed: bool = false
	) -> void:
		tex = ThemeFactory.get_product_tex(category_id)
		accent_col = p_accent
		badge_txt = p_badge
		badge_bg = p_badge_bg
		badge_fg = p_badge_fg
		dimmed = p_dimmed
		custom_minimum_size = Vector2(p_size, p_size)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var rim_p: Color = Color("#CFC6B4").lerp(accent_col, 0.30)
		_box_sb = ThemeFactory.make_box(Color("#E9E3D6"), rim_p, 8, 1, 0, 0, 1)
		_box_sb.border_width_top = 2
		_box_sb.border_width_bottom = 2
		if not badge_txt.is_empty():
			_badge_sb = ThemeFactory.make_box(badge_bg, badge_fg.lerp(badge_bg, 0.55), 4, 1, 0, 0)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		# 柔和博物馆暖沙展柜内壁 + 细木/金属框
		draw_style_box(_box_sb, Rect2(Vector2.ZERO, size))
		# 柔和暖阳展台光晕
		var ctr: Vector2 = Vector2(w * 0.5, h * 0.46)
		draw_circle(ctr, w * 0.36, Color(1.0, 0.99, 0.96, 0.42))
		draw_circle(ctr, w * 0.23, Color(1.0, 0.99, 0.96, 0.32))
		# 底部斜切展台底座
		var plinth: PackedVector2Array = PackedVector2Array([
			Vector2(6.0, h - 12.0),
			Vector2(w - 6.0, h - 12.0),
			Vector2(w - 2.0, h - 3.0),
			Vector2(2.0, h - 3.0),
		])
		draw_colored_polygon(plinth, Color("#D6CEBD"))
		draw_line(Vector2(6.0, h - 12.0), Vector2(w - 6.0, h - 12.0), Color("#BEB4A0"), 1.2)
		# 产品高清彩绘主图
		if tex != null:
			var pad: float = 8.0
			var tw: float = w - pad * 2.0
			var th: float = h - pad * 2.0 - 4.0
			var mod_c: Color = Color(0.70, 0.70, 0.68, 0.60) if dimmed else Color.WHITE
			draw_texture_rect(tex, Rect2(pad, pad - 1.0, tw, th), false, mod_c)
		# 右上角柔和印章（评分/年份/爆款）
		if not badge_txt.is_empty():
			var bf: Font = ThemeFactory.get_bold_font()
			var tsz: Vector2 = bf.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var bw: float = tsz.x + 10.0
			var bh: float = 16.0
			var br: Rect2 = Rect2(w - bw - 2.0, 2.0, bw, bh)
			draw_style_box(_badge_sb, br)
			draw_string(bf, Vector2(br.position.x + 5.0, br.position.y + 12.0), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, badge_fg)


class GameStockGauge extends Control:
	const DIGIT_SEGMENTS: Dictionary = {
		"0": [true, true, true, true, true, true, false],
		"1": [false, true, true, false, false, false, false],
		"2": [true, true, false, true, true, false, true],
		"3": [true, true, true, true, false, false, true],
		"4": [false, true, true, false, false, true, true],
		"5": [true, false, true, true, false, true, true],
		"6": [true, false, true, true, true, true, true],
		"7": [true, true, true, false, false, false, false],
		"8": [true, true, true, true, true, true, true],
		"9": [true, true, true, true, false, true, true],
	}
	var stock_val: int = 0
	var cap_ref: int = 120
	var unit_txt: String = "套"
	var turns_txt: String = ""
	var sold_last: int = 0
	var can_restock: bool = true
	var months: float = -1.0
	var _frame_sb: StyleBoxFlat
	var _inner_sb: StyleBoxFlat
	var _screen_sb: StyleBoxFlat

	func _init(p_stock: int, p_ref: int = 120, p_unit: String = "套", p_turns: String = "", p_sold_last: int = 0, p_can_restock: bool = true) -> void:
		stock_val = maxi(0, p_stock)
		cap_ref = maxi(10, p_ref)
		unit_txt = p_unit
		turns_txt = p_turns
		sold_last = maxi(0, p_sold_last)
		can_restock = p_can_restock
		months = float(stock_val) / float(sold_last) if sold_last > 0 else -1.0
		custom_minimum_size = Vector2(104, 68)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		_frame_sb = ThemeFactory.make_box(Color("#D8CEBA"), Color("#AC956C"), 8, 1, 3, 2, 2)
		_inner_sb = ThemeFactory.make_box(Color("#E9E0CE"), Color("#B9A984"), 6, 1, 2, 2, 0)
		_screen_sb = ThemeFactory.make_box(Color("#E6DECA"), Color("#B5A889"), 4, 1, 2, 1, 0)
		tooltip_text = "当前现货 %d %s\n上月售出 %d %s\n%s\n%s" % [
			stock_val, unit_txt, sold_last, unit_txt,
			"按上月销量可售约 %.1f 月" % months if months >= 0.0 else "上月未产生销量，暂无法估算周转",
			"建议保持至少 2 个月销量作为安全库存" if can_restock else "产品已停产，请优先清仓腾出货架柜位",
		]

	func _hseg(pos: Vector2, w: float, t: float) -> PackedVector2Array:
		return PackedVector2Array([
			pos + Vector2(t * 0.5, 0.0), pos + Vector2(w - t * 0.5, 0.0),
			pos + Vector2(w, t * 0.5), pos + Vector2(w - t * 0.5, t),
			pos + Vector2(t * 0.5, t), pos + Vector2(0.0, t * 0.5),
		])

	func _vseg(pos: Vector2, h: float, t: float) -> PackedVector2Array:
		return PackedVector2Array([
			pos + Vector2(t * 0.5, 0.0), pos + Vector2(t, t * 0.5),
			pos + Vector2(t, h - t * 0.5), pos + Vector2(t * 0.5, h),
			pos + Vector2(0.0, h - t * 0.5), pos + Vector2(0.0, t * 0.5),
		])

	func _draw_led_digit(origin: Vector2, digit_size: Vector2, digit: String, col: Color) -> void:
		var states: Array = DIGIT_SEGMENTS.get(digit, [false, false, false, false, false, false, false])
		var w: float = digit_size.x
		var h: float = digit_size.y
		var t: float = 2.2
		var mid: float = h * 0.5
		for i in range(7):
			var poly: PackedVector2Array
			match i:
				0: poly = _hseg(origin + Vector2(1.0, 0.0), w - 2.0, t)
				1: poly = _vseg(origin + Vector2(w - t, 1.0), mid - 2.0, t)
				2: poly = _vseg(origin + Vector2(w - t, mid + 0.5), mid - 1.5, t)
				3: poly = _hseg(origin + Vector2(1.0, h - t), w - 2.0, t)
				4: poly = _vseg(origin + Vector2(0.0, mid + 0.5), mid - 1.5, t)
				5: poly = _vseg(origin + Vector2(0.0, 1.0), mid - 2.0, t)
				6: poly = _hseg(origin + Vector2(1.0, mid - t * 0.5), w - 2.0, t)
			draw_colored_polygon(poly, Color(col, 0.075))
			if bool(states[i]):
				draw_colored_polygon(poly, Color(col, 0.20))
				draw_colored_polygon(poly, col)
				var edge: PackedVector2Array = poly.duplicate()
				edge.append(poly[0])
				draw_polyline(edge, col.lightened(0.28), 0.45, true)

	func _draw_led_number(text: String, origin: Vector2, digit_size: Vector2, col: Color) -> void:
		for i in range(text.length()):
			_draw_led_digit(origin + Vector2(float(i) * (digit_size.x + 3.0), 0.0), digit_size, String(text[i]), col)

	func _draw_screw(pos: Vector2) -> void:
		draw_circle(pos, 1.8, Color("#8C7C5B"))
		draw_circle(pos + Vector2(-0.35, -0.35), 1.25, Color("#D2BD8E"))
		draw_line(pos + Vector2(-0.85, 0.65), pos + Vector2(0.85, -0.65), Color("#6E6047"), 0.65, true)

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var led_col: Color = Color("#2F6048")
		var status_txt: String = "%s · 充足" % turns_txt if not turns_txt.is_empty() else "周转待定"
		if stock_val <= 0:
			led_col = Color("#A34F43")
			status_txt = "断货 · 补货" if can_restock else "断货 · 清仓"
		elif months >= 0.0 and months < 1.0:
			led_col = Color("#A34F43")
			status_txt = "%s · 补货" % turns_txt if can_restock else "%s · 清仓" % turns_txt
		elif months >= 0.0 and months < 2.0:
			led_col = Color("#96621F")
			status_txt = "%s · 偏低" % turns_txt
		var w: float = size.x
		# 暖石与古铜倒角：外框、内侧凹槽、上下高光与阴影。
		draw_style_box(_frame_sb, Rect2(Vector2.ZERO, size))
		draw_line(Vector2(7.0, 2.0), Vector2(w - 7.0, 2.0), Color("#F4EBD6"), 0.8, true)
		draw_line(Vector2(7.0, size.y - 2.0), Vector2(w - 7.0, size.y - 2.0), Color("#A39578"), 1.0, true)
		draw_style_box(_inner_sb, Rect2(3.0, 3.0, w - 6.0, size.y - 6.0))
		_draw_screw(Vector2(5.0, 5.0))
		_draw_screw(Vector2(w - 5.0, 5.0))
		_draw_screw(Vector2(5.0, size.y - 5.0))
		_draw_screw(Vector2(w - 5.0, size.y - 5.0))
		draw_string(bf, Vector2(10.0, 11.0), "库 存  S T O C K", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#7C6C50"))
		# 珐琅灯座、柔光外圈与高光三层结构。
		draw_circle(Vector2(w - 12.0, 8.0), 3.6, Color("#B4A789"))
		draw_circle(Vector2(w - 12.0, 8.0), 2.8, Color(led_col, 0.18))
		draw_circle(Vector2(w - 12.0, 8.0), 1.8, led_col)
		draw_circle(Vector2(w - 12.5, 7.5), 0.55, Color(1.0, 1.0, 1.0, 0.62))
		# 象牙 LCD 屏与克制的顶部斜向反光。
		draw_style_box(_screen_sb, Rect2(8.0, 15.0, w - 16.0, 27.0))
		var glass: PackedVector2Array = PackedVector2Array([
			Vector2(10.0, 16.0), Vector2(w - 10.0, 16.0),
			Vector2(w - 22.0, 21.0), Vector2(10.0, 25.0),
		])
		draw_colored_polygon(glass, Color(1.0, 0.98, 0.90, 0.16))
		draw_line(Vector2(11.0, 16.5), Vector2(w - 11.0, 16.5), Color(1.0, 0.98, 0.90, 0.30), 0.7, true)
		var value_txt: String = "%02d" % stock_val if stock_val < 100 else str(stock_val)
		var digit_size: Vector2 = Vector2(10.0, 18.0)
		var digits_w: float = float(value_txt.length()) * 13.0 - 3.0
		var digit_x: float = maxf(12.0, (w - 20.0 - digits_w) * 0.5 - 2.0)
		_draw_led_number(value_txt, Vector2(digit_x, 19.0), digit_size, led_col)
		draw_string(bf, Vector2(w - 22.0, 34.0), unit_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#6F7465"))
		# 周转读数与左右细分隔线。
		draw_line(Vector2(9.0, 45.0), Vector2(w - 9.0, 45.0), Color("#C3B79D"), 0.6, true)
		draw_string(bf, Vector2(10.0, 55.0), status_txt, HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, 8, led_col)
		var ratio: float = clampf(float(stock_val) / float(cap_ref), 0.0, 1.0)
		var segs: int = 10
		var gap: float = 2.0
		var sw: float = maxf(3.0, (w - 20.0 - gap * float(segs - 1)) / float(segs))
		var lit: int = int(ceil(ratio * float(segs))) if stock_val > 0 else 0
		for i in range(segs):
			var x: float = 10.0 + float(i) * (sw + gap)
			var r: Rect2 = Rect2(x, 60.0, sw, 4.0)
			draw_rect(r, Color("#C3B8A2"), true)
			if i < lit:
				draw_rect(Rect2(x + 0.5, 60.5, sw - 1.0, 3.0), led_col.darkened(0.05), true)
				draw_line(Vector2(x + 1.0, 60.8), Vector2(x + sw - 1.0, 60.8), led_col.lightened(0.22), 0.65, true)
			else:
				draw_line(Vector2(x + 0.5, 60.5), Vector2(x + sw - 0.5, 60.5), Color("#E2D8C3"), 0.55, true)


class SlotPipBar extends Control:
	var used: int = 0
	var total: int = 4

	func _init(p_used: int, p_total: int) -> void:
		used = maxi(0, p_used)
		total = maxi(1, p_total)
		var show_n: int = mini(total, 12)
		custom_minimum_size = Vector2(float(show_n) * 10.0 + 46.0, 18)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var show_n: int = mini(total, 12)
		var lit_n: int = int(round(float(used) * float(show_n) / float(total)))
		var full: bool = used >= total
		var on_c: Color = Color("#C28A32") if full else Color("#3D8266")
		for i in range(show_n):
			var r: Rect2 = Rect2(float(i) * 10.0, 4.0, 7.5, 10.0)
			draw_rect(r, on_c if i < lit_n else Color("#D6CFC0"), true)
			draw_rect(r, on_c.darkened(0.18) if i < lit_n else Color("#BFB5A2"), false, 1.0)
		var tx: float = float(show_n) * 10.0 + 5.0
		draw_string(bf, Vector2(tx, 13.0), "%d/%d" % [used, total], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_AMBER_HOVER if full else ThemeFactory.COL_TEXT)


class GameMilestoneBar extends Control:
	var pct: float = 0.0
	var accent: Color = Color("#398365")
	var _track_sb: StyleBoxFlat
	var _fill_sb: StyleBoxFlat

	func _init(p_pct: float, p_accent: Color = Color("#398365")) -> void:
		pct = clampf(p_pct, 0.0, 100.0)
		accent = p_accent
		custom_minimum_size = Vector2(160, 22)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_track_sb = ThemeFactory.make_box(Color("#DFD8C8"), Color("#C8BFA9"), 5, 1, 0, 0)
		_fill_sb = ThemeFactory.make_box(accent, Color(0, 0, 0, 0), 4, 0, 0, 0)

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var by: float = 6.0
		var bh: float = 11.0
		var bw: float = maxf(60.0, size.x)
		draw_style_box(_track_sb, Rect2(0, by, bw, bh))
		var fw: float = bw * (pct / 100.0)
		if fw > 2.0:
			draw_style_box(_fill_sb, Rect2(1, by + 1, maxf(2.0, fw - 2.0), bh - 2.0))
			draw_rect(Rect2(2, by + 2, maxf(1.0, fw - 4.0), 2.5), accent.lightened(0.22), true)
		# 分段刻度线（每 10%）
		for k in range(1, 10):
			var kx: float = bw * (float(k) / 10.0)
			draw_line(Vector2(kx, by + 1), Vector2(kx, by + bh - 1), Color(0.20, 0.18, 0.15, 0.14), 1.0)
		# 80% RC 评审里程碑菱形标 & 100% 发售标
		var mx: float = bw * 0.80
		var m_col: Color = ThemeFactory.COL_AMBER_HOVER if pct >= 80.0 else ThemeFactory.COL_MUTED
		draw_colored_polygon(PackedVector2Array([
			Vector2(mx, by - 4.0), Vector2(mx + 4.0, by), Vector2(mx, by + 4.0), Vector2(mx - 4.0, by)
		]), m_col)
		draw_string(bf, Vector2(mx - 12.0, by + bh + 9.0), "80%RC", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, m_col)
		draw_string(bf, Vector2(bw - 40.0, by + bh + 9.0), "100%发售", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeFactory.COL_GREEN_DARK)


static func make_icon_badge(icon_name: String, sz: int = 20) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.texture = ThemeFactory.get_icon(icon_name)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr
