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
	l.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(size))
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", ThemeFactory.get_bold_font())
	return l


static func make_badge(text: String, bg: Color, fg: Color) -> PanelContainer:
	# Design System V2.8 胶囊印签：完整保留代理远山蓝 (COL_AGENCY)、自研鼠尾草绿、哑光古铜与朱砂红四大语义色
	var pc: PanelContainer = PanelContainer.new()
	var hairline_c: Color = Color(fg.r, fg.g, fg.b, 0.26) if bg.get_luminance() > 0.65 else bg.darkened(0.18)
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, hairline_c, 9, 1, 9, 2))
	var l: Label = make_label(text, 11, fg, true)
	l.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(11))
	pc.add_child(l)
	return pc


static func make_kpi_tile(title: String, value: String, accent: Color = ThemeFactory.COL_TEXT, bg: Color = ThemeFactory.COL_SURFACE) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Design System V2.8 英雄数据牌（对照设计图 #05 金融中心）：暖白纸面 + 左侧 5px 全高语义脊线 + 清晰大字号读数
	var spine_col: Color = accent if accent.s > 0.18 else ThemeFactory.COL_GOLD
	var sb_k: StyleBoxFlat = ThemeFactory.make_box(Color("#FAF7F0") if bg == ThemeFactory.COL_SURFACE else bg, ThemeFactory.COL_CARD_BORDER, 9, 1, 16, 10, 3)
	sb_k.border_width_left = 5
	sb_k.border_color = ThemeFactory.COL_CARD_BORDER
	sb_k.shadow_color = Color(0.14, 0.12, 0.09, 0.08)
	pc.add_theme_stylebox_override("panel", sb_k)
	pc.draw.connect(func() -> void:
		pc.draw_rect(Rect2(1.0, 3.0, 4.5, maxf(0.0, pc.size.y - 6.0)), spine_col, true)
	)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	pc.add_child(vb)
	vb.add_child(make_label(title, 12, ThemeFactory.COL_TEXT_SUB, true))
	var val_col: Color = accent if (accent.s > 0.20 and button_safe_value_hue(accent)) else ThemeFactory.COL_TEXT
	vb.add_child(make_label(value, 20, val_col, true))
	return pc


static func button_safe_value_hue(c: Color) -> bool:
	var role: String = ThemeFactory.button_role_for(c)
	return role == "positive" or role == "danger" or role == "gold" or role == "agency"


static func make_icon_button(label_text: String, icon_name: String, min_w: float = 0.0) -> Button:
	var b: Button = Button.new()
	b.text = label_text
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.expand_icon = false
	if min_w > 0.0:
		b.custom_minimum_size = Vector2(min_w, ThemeFactory.eff_btn_height(38.0))
	elif ThemeFactory.touch_mode_active:
		b.custom_minimum_size.y = 42.0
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


# 面板内的操作按钮一律 FOCUS_NONE：它们只是鼠标/触控操作点，不需要键盘焦点。
# 否则玩家点过之后焦点留在按钮上，Tab 被焦点控件吞掉，main.gd 的 KEY_TAB 导航快捷键收不到事件。
# 只处理最基础的 Button：OptionButton / CheckBox 等表单控件（Button 子类）焦点行为保持不变，
# LineEdit / HSlider 等根本不是 Button，不受影响。
static func strip_button_focus(container: Node) -> void:
	if container == null:
		return
	for node in container.find_children("*", "Button", true, false):
		if node.get_class() == "Button":
			(node as Button).focus_mode = Control.FOCUS_NONE


# 紧凑控件豁免标记：调用方给「确实不能放大」的按钮或其祖先容器打这个 meta，
# enforce_touch_targets 就会跳过它们（理由必须写在该控件旁的注释里）。
const NO_TOUCH_ENLARGE_META: String = "ui_no_touch_enlarge"


static func _is_touch_exempt(node: Node, root: Node) -> bool:
	var cur: Node = node
	while cur != null:
		if cur.has_meta(NO_TOUCH_ENLARGE_META):
			return true
		if cur == root:
			break
		cur = cur.get_parent()
	return false


# 触控热区全局兜底：把 custom_minimum_size 低于 min_px 的按钮抬到 min_px，返回被抬过的按钮数量。
# 背景：多数按钮已由 ThemeFactory.eff_btn_height / 各 style_* 抬到 42px，
# 但仍有大量硬编码小尺寸绕过（开场步骤胶囊 88×28、分页箭头 28×…、写死 custom_minimum_size 的行内按钮）。
# 跳过规则（逐条说明理由）：
#  1) 非 Button 控件（LineEdit / HSlider / ProgressBar / TextureRect …）——本函数只扫 Button 子树，天然不碰；
#  2) CheckBox / OptionButton 等 Button 子类照常处理——它们同样是触屏点击目标；
#  3) 带 NO_TOUCH_ENLARGE_META 的按钮或祖先容器——调用方显式声明「这是紧凑控件，
#     放大后会撑破固定高度的布局预算」（如引导卡 102px 槽位、固定 32px 高的地图筛选条）。
# 宽度说明：custom_minimum_size.x == 0 表示「宽度由容器填充决定」，不参与热区下限，
#     否则会把双列网格 / 窄屏单列的可用宽度挤掉；只有写死了窄宽度（>0 且 < min_px）的按钮才加宽。
static func enforce_touch_targets(root: Node, min_px: float = 42.0) -> int:
	if root == null or not ThemeFactory.touch_mode_active:
		return 0
	var touched: int = 0
	for node in root.find_children("*", "Button", true, false):
		var btn: Button = node as Button
		if btn == null or not btn.is_inside_tree():
			continue
		if _is_touch_exempt(btn, root):
			continue
		var cur: Vector2 = btn.custom_minimum_size
		var new_w: float = cur.x
		if new_w > 0.0 and new_w < min_px:
			new_w = min_px
		var new_h: float = cur.y if cur.y >= min_px else min_px
		if new_w == cur.x and new_h == cur.y:
			continue
		btn.custom_minimum_size = Vector2(new_w, new_h)
		touched += 1
	return touched


# 弹窗可用宽度：触屏字号 +2px 后卡片内容变宽，双列网格每列需要更多可用宽度，
# 否则「卡片最小宽度超出网格 → 右列被裁」的老问题会在触屏下复发。
# 触屏模式：上限放到 1240、左右留白收到 40；PC 端数值完全不变（仍用调用方给的 base_max / base_margin）。
static func modal_span_width(vp_x: float, base_max: float, base_margin: float = 80.0, touch_margin: float = 40.0) -> float:
	var max_w: float = ThemeFactory.touch_span(base_max, maxf(base_max, 1240.0))
	return minf(max_w, vp_x - ThemeFactory.touch_span(base_margin, touch_margin))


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
	# Design System V2.8 统一双层语义展柜卡（对照 #03 StageCard Anatomy & #06 人才卡）：暖白卡面 + 语义外框 + 左侧 4.5px 语义脊条
	var pc: PanelContainer = PanelContainer.new()
	var has_acc: bool = accent_left.a > 0.01 and accent_left.s > 0.15
	var rim_c: Color = accent_left.lerp(ThemeFactory.COL_CARD_BORDER, 0.32) if has_acc else ThemeFactory.COL_CARD_BORDER
	var card_bg: Color = Color("#FAF7F0") if bg == ThemeFactory.COL_SURFACE else bg
	var sb: StyleBoxFlat = ThemeFactory.make_box(card_bg, rim_c, 10, 2 if has_acc else 1, 15, 11, 4)
	sb.shadow_color = Color(0.14, 0.12, 0.09, 0.09)
	pc.add_theme_stylebox_override("panel", sb)
	if has_acc:
		pc.draw.connect(func() -> void:
			pc.draw_rect(Rect2(1.5, 5.0, 4.0, maxf(0.0, pc.size.y - 10.0)), accent_left, true)
			pc.draw_rect(Rect2(6.0, 4.0, maxf(0.0, pc.size.x - 10.0), maxf(0.0, pc.size.y - 8.0)), Color(1.0, 0.99, 0.96, 0.55), false, 1.0)
		)
	return pc


static func make_dark_pine_header_bar(title_txt: String, icon_name: String = "", right_txt: String = "", title_size: int = ThemeFactory.FONT_CARD_TITLE) -> PanelContainer:
	# Design System V2.8 深墨松标题横幅（对照 #04 研发中心『赛道选择与规格打磨』、『研发团队与立项测算』与 #31 右侧浮卡顶帽）
	var bar: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = ThemeFactory.COL_BRAND_NAVY
	sb.border_color = ThemeFactory.COL_BRASS_FRAME
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	bar.add_theme_stylebox_override("panel", sb)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	bar.add_child(hb)
	if not icon_name.is_empty():
		hb.add_child(make_icon_badge(icon_name, 18))
	var tl: Label = make_label(title_txt, title_size, ThemeFactory.COL_BRAND_CREAM_TEXT, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(tl)
	if not right_txt.is_empty():
		hb.add_child(make_label(right_txt, 12, ThemeFactory.COL_GOLD_LIGHT, true))
	return bar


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

		# 水平辅助网格与刻度（避让 ¥0 零基线，防止刻度文字挤压碰撞）
		for g in range(5):
			var frac: float = float(g) / 4.0
			var val: float = min_v + span * frac
			var gy: float = pad_t + plot_h * (1.0 - frac)
			draw_line(Vector2(pad_l, gy), Vector2(pad_l + plot_w, gy), Color("#E2D7C2"), 1.0)
			if not (min_v < 0.0 and absf(gy - zero_y) < 11.0):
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
		if n <= 6:
			for i_lbl in range(n):
				var rec_l: Dictionary = slice[i_lbl]
				var rev_i: int = maxi(int(rec_l.get("revenue", 0)), int(rec_l.get("sales_revenue", 0)))
				if rev_i > 0:
					var cx_l: float = offset_x + step * (float(i_lbl) + 0.5)
					var rev_yl: float = pad_t + plot_h * ((max_v - float(rev_i)) / span)
					var net_yl: float = line_pts[i_lbl].y
					var rev_s: String = ThemeFactory.fmt_compact_money(rev_i)
					var rw_s: float = font.get_string_size(rev_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
					var lbl_x: float = cx_l - bar_w * 0.5 - 3.0 - rw_s * 0.5
					var near_dot: bool = absf((lbl_x + rw_s * 0.5) - cx_l) < rw_s * 0.70 and absf(rev_yl - net_yl) < 16.0
					var lbl_y: float = maxf(23.0, (minf(rev_yl, net_yl) - 8.0) if near_dot else (rev_yl - 5.0))
					draw_string(font, Vector2(lbl_x, lbl_y), rev_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeFactory.COL_GREEN_DARK)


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
		_bg_box = ThemeFactory.make_box(ThemeFactory.COL_BLUEPRINT_BG, Color("#17344E"), 8, 2, 0, 0)
		custom_minimum_size = Vector2(184, 116)

	func _draw() -> void:
		var bold_f: Font = ThemeFactory.get_bold_font()
		draw_style_box(_bg_box, Rect2(Vector2.ZERO, size))
		# 工程蓝图青白细网格底纹（对照设计图 #04 研发中心深蓝图纸台）
		var gcol: Color = ThemeFactory.COL_BLUEPRINT_LINE
		var gx: float = 16.0
		while gx < size.x - 4.0:
			draw_line(Vector2(gx, 3.0), Vector2(gx, size.y - 3.0), gcol, 1.0)
			gx += 16.0
		var gy: float = 16.0
		while gy < size.y - 4.0:
			draw_line(Vector2(3.0, gy), Vector2(size.x - 3.0, gy), gcol, 1.0)
			gy += 16.0
		draw_rect(Rect2(4.0, 4.0, maxf(0.0, size.x - 8.0), maxf(0.0, size.y - 8.0)), Color(0.82, 0.93, 1.0, 0.24), false, 1.0)

		var wide_mode: bool = size.x >= 300.0
		if wide_mode:
			# 对照设计图 #04：左侧绘制等距工程白线包装/硬件线框图与标尺引线，右侧绘制大尺寸蓝图雷达
			var iso_c: Vector2 = Vector2(size.x * 0.24, size.y * 0.50)
			var iw: float = minf(42.0, size.x * 0.10)
			var ih: float = minf(24.0, size.y * 0.15)
			var idp: float = minf(44.0, size.y * 0.28)
			var wf_hi: Color = Color(0.86, 0.95, 1.0, 0.72)
			var wf_lo: Color = Color(0.76, 0.90, 1.0, 0.36)
			var p_top: Vector2 = iso_c + Vector2(0.0, -ih - idp * 0.5)
			var p_l: Vector2 = iso_c + Vector2(-iw, -idp * 0.5)
			var p_r: Vector2 = iso_c + Vector2(iw, -idp * 0.5)
			var p_mid: Vector2 = iso_c + Vector2(0.0, ih - idp * 0.5)
			var p_bl: Vector2 = p_l + Vector2(0.0, idp)
			var p_br: Vector2 = p_r + Vector2(0.0, idp)
			var p_bm: Vector2 = p_mid + Vector2(0.0, idp)
			draw_polyline(PackedVector2Array([p_top, p_r, p_mid, p_l, p_top]), wf_hi, 1.5, true)
			draw_polyline(PackedVector2Array([p_l, p_bl, p_bm, p_br, p_r]), wf_hi, 1.5, true)
			draw_line(p_mid, p_bm, wf_hi, 1.5)
			draw_dashed_line(p_top, p_top + Vector2(0.0, idp), wf_lo, 1.0, 3.0)
			# 顶部封箱分界线与尺寸标尺
			draw_line((p_top + p_l) * 0.5, (p_r + p_mid) * 0.5, wf_lo, 1.1)
			draw_line(p_bl + Vector2(-8.0, 4.0), p_bm + Vector2(-8.0, 4.0), wf_lo, 1.0)
			draw_line(p_r + Vector2(10.0, 0.0), p_r + Vector2(30.0, 0.0), wf_lo, 1.0)
			draw_line(p_r + Vector2(10.0, 6.0), p_r + Vector2(26.0, 6.0), wf_lo, 1.0)
			draw_line(p_br + Vector2(10.0, -4.0), p_br + Vector2(28.0, -4.0), wf_lo, 1.0)
			draw_line(Vector2(size.x * 0.44, 12.0), Vector2(size.x * 0.44, size.y - 12.0), Color(0.82, 0.94, 1.0, 0.18), 1.0)

		var ctr: Vector2 = Vector2(size.x * (0.71 if wide_mode else 0.5), size.y * 0.50)
		var rad: float = minf(size.x * (0.17 if wide_mode else 0.21), size.y * (0.31 if wide_mode else 0.25))
		var angs: Array = [-PI * 0.5, PI * 0.1667, PI * 0.8333]

		# 同心蓝图网格三角
		for ring in [0.35, 0.68, 1.0]:
			var rpts: PackedVector2Array = PackedVector2Array()
			for a in angs:
				rpts.append(ctr + Vector2(cos(a), sin(a)) * (rad * float(ring)))
			rpts.append(rpts[0])
			draw_polyline(rpts, Color(0.82, 0.94, 1.0, 0.20 if ring < 1.0 else 0.42), 1.0, true)
		for a in angs:
			draw_line(ctr, ctr + Vector2(cos(a), sin(a)) * rad, Color(0.82, 0.94, 1.0, 0.26), 1.0)

		# 市场目标权重（鎏金虚线三角）
		var tpts: PackedVector2Array = PackedVector2Array()
		var ppts: PackedVector2Array = PackedVector2Array()
		for i in range(3):
			var a: float = float(angs[i])
			var tf: float = clampf(float(target_w[i]) / 7.5, 0.18, 1.0)
			var pf: float = clampf(float(player_w[i]) / 7.5, 0.18, 1.0)
			tpts.append(ctr + Vector2(cos(a), sin(a)) * (rad * tf))
			ppts.append(ctr + Vector2(cos(a), sin(a)) * (rad * pf))
		draw_colored_polygon(tpts, Color(0.95, 0.78, 0.36, 0.16))
		for i in range(3):
			draw_dashed_line(tpts[i], tpts[(i + 1) % 3], Color("#F4CC70"), 1.6, 4.0)

		# 玩家当前投入（翠青蓝图高亮多边形 + 节点）
		draw_colored_polygon(ppts, Color(0.42, 0.90, 0.72, 0.30))
		var pclosed: PackedVector2Array = PackedVector2Array(ppts)
		pclosed.append(ppts[0])
		draw_polyline(pclosed, Color("#7CF0C2"), 2.2, true)
		for pt in ppts:
			draw_circle(pt, 3.4, Color("#F4CC70"))
			draw_circle(pt, 1.5, Color.WHITE)

		var l_top: String = String(dim_names[0]).left(4)
		var l_br: String = String(dim_names[1]).left(4)
		var l_bl: String = String(dim_names[2]).left(4)
		var w0: float = bold_f.get_string_size(l_top, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(bold_f, Vector2(ctr.x - w0 * 0.5, ctr.y - rad - 5.0), l_top, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#F4F8FC"))
		draw_string(bold_f, Vector2(ctr.x + rad * 0.88, ctr.y + rad * 0.74), l_br, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#D8EBF8"))
		var w2: float = bold_f.get_string_size(l_bl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(bold_f, Vector2(ctr.x - rad * 0.88 - w2, ctr.y + rad * 0.74), l_bl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#D8EBF8"))
		draw_string(bold_f, Vector2(8, size.y - 7), "青:投入", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#7CF0C2"))
		var lg_r: String = "金:主流"
		var lg_rw: float = bold_f.get_string_size(lg_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_string(bold_f, Vector2(size.x - lg_rw - 8, size.y - 7), lg_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#F4CC70"))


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
		var is_agency: bool = (accent == ThemeFactory.COL_AGENCY or accent == ThemeFactory.COL_AGENCY_HOVER or accent == ThemeFactory.COL_AGENCY_DARK)
		var bd_n: Color = Color("#D7B2AC") if is_danger else (Color("#D4C09A") if is_amber else (ThemeFactory.COL_AGENCY_BORDER if is_agency else (Color("#B4CDBF") if is_green else Color("#CCC3B2"))))
		var bg_n: Color = Color("#F5E7E4") if is_danger else (Color("#F4ECD9") if is_amber else (ThemeFactory.COL_AGENCY_SOFT if is_agency else (Color("#E4EFE9") if is_green else Color("#F2EEE4"))))
		var bg_h: Color = Color("#EEDAD6") if is_danger else (Color("#EDE2C9") if is_amber else (Color("#CFE2E8") if is_agency else (Color("#D6E7DE") if is_green else Color("#E8E2D4"))))
		var fg_n: Color = Color("#943D33") if is_danger else (Color("#7C551C") if is_amber else (ThemeFactory.COL_AGENCY_DARK if is_agency else (Color("#275943") if is_green else Color("#333C38"))))
		var sb_n: StyleBoxFlat = ThemeFactory.make_box(bg_n, bd_n.darkened(0.08), 7, 1, px, py, 1)
		sb_n.border_width_bottom = 3
		sb_n.shadow_color = Color(0.16, 0.14, 0.10, 0.08)
		var sb_h: StyleBoxFlat = ThemeFactory.make_box(bg_h, bd_n.darkened(0.18), 7, 1, px, py, 1)
		sb_h.border_width_bottom = 3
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


static func make_console_section_header(title: String, subtitle: String = "", title_size: int = ThemeFactory.FONT_CARD_TITLE) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = ThemeFactory.make_box(Color("#F2EDE2"), Color("#D4CCBC"), 7, 1, 12, 7, 0)
	sb.border_width_left = 3
	sb.border_color = ThemeFactory.COL_GOLD
	pc.add_theme_stylebox_override("panel", sb)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	pc.add_child(vb)
	vb.add_child(make_label(title, title_size, ThemeFactory.COL_TEXT, true))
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
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
class BrassModalShell extends PanelContainer:
	# Design System V2.8 标志性古铜包角铆钉暖麻大画框（对照 #01/#02/#04/#05/#06/#11/#19/#24/#25 全部设计图外框）
	var canvas_col: Color = ThemeFactory.COL_SURFACE
	var brass_col: Color = ThemeFactory.COL_BRASS_FRAME
	var brass_dark: Color = ThemeFactory.COL_BRASS_FRAME_DARK
	var brass_hi: Color = ThemeFactory.COL_BRASS_FRAME_HI
	var _outer_sb: StyleBoxFlat
	var _inner_sb: StyleBoxFlat

	func _init(p_canvas: Color = ThemeFactory.COL_SURFACE, pad_x: int = 6, pad_y: int = 6) -> void:
		canvas_col = p_canvas
		var content_sb: StyleBoxFlat = StyleBoxFlat.new()
		content_sb.bg_color = Color(0, 0, 0, 0)
		content_sb.content_margin_left = pad_x
		content_sb.content_margin_right = pad_x
		content_sb.content_margin_top = pad_y
		content_sb.content_margin_bottom = pad_y
		add_theme_stylebox_override("panel", content_sb)
		_rebuild_boxes()

	func set_canvas_color(c: Color) -> void:
		if canvas_col != c:
			canvas_col = c
			_rebuild_boxes()
			queue_redraw()

	func _rebuild_boxes() -> void:
		_outer_sb = ThemeFactory.make_box(brass_col, brass_dark, 14, 2, 0, 0, 26)
		_outer_sb.border_width_bottom = 3
		_outer_sb.shadow_color = Color(0.05, 0.06, 0.05, 0.42)
		_outer_sb.shadow_offset = Vector2(0, 8)
		_inner_sb = ThemeFactory.make_box(canvas_col, Color("#CFC5B0"), 10, 1, 0, 0, 0)

	func _draw_corner_clasp(cx: float, cy: float, sx: float, sy: float) -> void:
		var arm: float = 22.0
		var th: float = 6.5
		# L 型古铜包角金属片
		draw_rect(Rect2(minf(cx, cx + sx * arm), minf(cy, cy + sy * th), arm, th), brass_col, true)
		draw_rect(Rect2(minf(cx, cx + sx * th), minf(cy, cy + sy * arm), th, arm), brass_col, true)
		draw_line(Vector2(cx, cy), Vector2(cx + sx * arm, cy), brass_hi, 1.3)
		draw_line(Vector2(cx, cy), Vector2(cx, cy + sy * arm), brass_hi, 1.3)
		draw_line(Vector2(cx + sx * th, cy + sy * th), Vector2(cx + sx * arm, cy + sy * th), brass_dark, 1.1)
		draw_line(Vector2(cx + sx * th, cy + sy * th), Vector2(cx + sx * th, cy + sy * arm), brass_dark, 1.1)
		# 立体圆头黄铜铆钉
		var rv: Vector2 = Vector2(cx + sx * 9.5, cy + sy * 9.5)
		draw_circle(rv + Vector2(0.0, 0.8), 3.4, brass_dark)
		draw_circle(rv, 3.0, brass_col.lightened(0.10))
		draw_circle(rv + Vector2(-0.8, -0.8), 1.1, brass_hi)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 24.0:
			return
		draw_style_box(_outer_sb, Rect2(0, 0, w, h))
		draw_line(Vector2(14.0, 2.0), Vector2(w - 14.0, 2.0), brass_hi, 1.2)
		draw_style_box(_inner_sb, Rect2(5.0, 5.0, w - 10.0, h - 10.0))
		draw_rect(Rect2(8.0, 8.0, w - 16.0, h - 16.0), Color("#E3DAC8"), false, 1.0)
		_draw_corner_clasp(1.5, 1.5, 1.0, 1.0)
		_draw_corner_clasp(w - 1.5, 1.5, -1.0, 1.0)
		_draw_corner_clasp(1.5, h - 1.5, 1.0, -1.0)
		_draw_corner_clasp(w - 1.5, h - 1.5, -1.0, -1.0)


class GameStageFrame extends PanelContainer:
	# 对照规范图 #03 04-阶段卡片解剖 StageCard Anatomy（自研·绿框 #3B6E5C / 代理·蓝框 #457388 / 独家·金框 #B37E2F）：
	# 外层全周 3px 鲜明语义色厚圆角外框 + 3px 浅语义色衬垫环 + 内层 #FAF7F0 暖白精工内卡（含 1px 暖砂细边）
	var bg_col: Color = Color("#FAF7F0")
	var accent_col: Color = Color("#3B6E5C")
	var grid_col: Color = Color(0.45, 0.40, 0.32, 0.048)
	var draw_grid: bool = false
	var pad_x: int = 12
	var pad_y: int = 10
	var _outer_sb: StyleBoxFlat
	var _inner_sb: StyleBoxFlat

	func _init(
		p_bg: Color = Color("#FAF7F0"),
		p_accent: Color = Color("#3B6E5C"),
		p_grid: Color = Color(0.45, 0.40, 0.32, 0.048),
		p_draw_grid: bool = false,
		p_px: int = 12,
		p_py: int = 10
	) -> void:
		bg_col = Color("#FAF7F0") if p_bg == ThemeFactory.COL_SURFACE or p_bg == ThemeFactory.COL_SURFACE_WARM else p_bg
		accent_col = p_accent
		grid_col = p_grid
		draw_grid = p_draw_grid
		pad_x = p_px
		pad_y = p_py
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.content_margin_left = pad_x + 4
		sb.content_margin_right = pad_x + 4
		sb.content_margin_top = pad_y + 3
		sb.content_margin_bottom = pad_y + 3
		add_theme_stylebox_override("panel", sb)
		var is_neutral: bool = accent_col.s < 0.14
		var frame_c: Color = Color("#C4BAA7") if is_neutral else accent_col
		var moat_c: Color = Color("#EDE7DB") if is_neutral else frame_c.lerp(Color("#FAF7F0"), 0.78)
		_outer_sb = ThemeFactory.make_box(moat_c, frame_c, 11, 3, 0, 0, 4)
		_outer_sb.shadow_color = Color(0.16, 0.14, 0.10, 0.10)
		_outer_sb.shadow_offset = Vector2(0, 2)
		var inner_bd: Color = Color("#D8D0BF") if is_neutral else frame_c.lerp(Color("#D8D0BF"), 0.65)
		_inner_sb = ThemeFactory.make_box(bg_col, inner_bd, 8, 1, 0, 0, 0)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_style_box(_outer_sb, Rect2(0.0, 0.0, w, h))
		var inset: float = 5.0
		if w > inset * 2.0 + 4.0 and h > inset * 2.0 + 4.0:
			draw_style_box(_inner_sb, Rect2(inset, inset, w - inset * 2.0, h - inset * 2.0))
		if draw_grid and w > 40.0 and h > 40.0:
			var step: float = 22.0
			var gx: float = step
			while gx < w - 6.0:
				draw_line(Vector2(gx, 6.0), Vector2(gx, h - 6.0), grid_col, 1.0)
				gx += step
			var gy: float = step
			while gy < h - 6.0:
				draw_line(Vector2(6.0, gy), Vector2(w - 6.0, gy), grid_col, 1.0)
				gy += step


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
		draw_style_box(_box_sb, Rect2(Vector2.ZERO, size))
		# 2.5D 等距砂岩实体展台基座（对照设计图 #01 与 #02 左侧立体斜切产品展台）
		var cx: float = w * 0.5
		var py_top: float = h - 22.0
		var py_mid: float = h - 13.0
		var py_bot: float = h - 6.0
		var rx: float = w * 0.40
		# 展台接地柔影
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, py_mid - 3.0), Vector2(cx + rx + 2.0, py_mid + 3.0),
			Vector2(cx, py_bot + 3.0), Vector2(cx - rx - 2.0, py_mid + 3.0),
		]), Color(0.18, 0.15, 0.10, 0.14))
		# 展台顶面（菱形暖象牙台面）
		var top_face: PackedVector2Array = PackedVector2Array([
			Vector2(cx, py_top),
			Vector2(cx + rx, py_mid),
			Vector2(cx, py_bot - 5.0),
			Vector2(cx - rx, py_mid),
		])
		draw_colored_polygon(top_face, Color("#F6F1E4"))
		# 展台左前受光侧面
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - rx, py_mid), Vector2(cx, py_bot - 5.0),
			Vector2(cx, py_bot + 1.0), Vector2(cx - rx, py_mid + 6.0),
		]), Color("#DDD4C0"))
		# 展台右前背光侧面
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, py_bot - 5.0), Vector2(cx + rx, py_mid),
			Vector2(cx + rx, py_mid + 6.0), Vector2(cx, py_bot + 1.0),
		]), Color("#C4B89F"))
		draw_polyline(PackedVector2Array([Vector2(cx - rx, py_mid), Vector2(cx, py_top), Vector2(cx + rx, py_mid), Vector2(cx, py_bot - 5.0), Vector2(cx - rx, py_mid)]), Color("#B6A88D"), 1.0, true)
		# 产品高清彩绘主图（悬浮安放于 2.5D 展台正上方）
		if tex != null:
			var pad: float = 8.0
			var tw: float = w - pad * 2.0
			var th: float = h - pad * 2.0 - 7.0
			var mod_c: Color = Color(0.70, 0.70, 0.68, 0.60) if dimmed else Color.WHITE
			draw_texture_rect(tex, Rect2(pad, maxf(3.0, pad - 4.0), tw, th), false, mod_c)
		# 右下或右上时代钢印/评分角标
		if not badge_txt.is_empty():
			var bf: Font = ThemeFactory.get_bold_font()
			var is_yr_stamp: bool = badge_txt.begins_with("'")
			var tsz: Vector2 = bf.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			if is_yr_stamp:
				draw_string(bf, Vector2(w - tsz.x - 4.0, h - 4.0), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#7A705E"))
			else:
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


static func make_inline_icon(icon_name: String, sz: int = 24) -> TextureRect:
	return make_icon_badge(icon_name, sz)


static func make_icon_badge(icon_name: String, sz: int = 20) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.texture = ThemeFactory.get_icon(icon_name)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr


# ==============================================================================
# Design System V2.8 五大标准复合组件
# SegmentedTabBar / FilterPillBar / StageCard / MetricTripletBay / ConfirmActionButton
# ==============================================================================
static func make_segmented_tab_bar(
	items: Array,
	active_id: Variant,
	on_select: Callable,
	accent: Color = ThemeFactory.COL_PRIMARY
) -> PanelContainer:
	# 既有调用方保持原样：激活签下划线沿用该页签自带语义色（代理蓝 / 黄铜金 / 鼠尾草绿）
	return _build_segmented_tab_bar(items, active_id, on_select, accent, false)


static func make_unified_segmented_tab_bar(
	items: Array,
	active_id: Variant,
	on_select: Callable,
	accent: Color = ThemeFactory.COL_PRIMARY
) -> PanelContainer:
	# V2.8 统一分段签：激活签一律「凸起象牙签 + 2px 鼠尾草绿下划线」（规范图 #03）。
	# 与选角页三步向导签、研发页赛道签同形，是全工程分段签的收敛入口。
	return _build_segmented_tab_bar(items, active_id, on_select, accent, true)


static func _build_segmented_tab_bar(
	items: Array,
	active_id: Variant,
	on_select: Callable,
	accent: Color,
	unified: bool
) -> PanelContainer:
	var track: PanelContainer = PanelContainer.new()
	track.add_theme_stylebox_override("panel", ThemeFactory.make_tab_track_box())
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	track.add_child(hb)
	for idx in range(items.size()):
		var rec: Dictionary = items[idx]
		var item_id: Variant = rec.get("id", 0)
		var label_s: String = String(rec.get("label", ""))
		var icon_s: String = String(rec.get("icon", ""))
		var tip_s: String = String(rec.get("tooltip", ""))
		var item_acc: Color = rec.get("accent", accent)
		var is_act: bool = (item_id == active_id)
		if idx > 0:
			var prev_act: bool = (items[idx - 1].get("id", 0) == active_id)
			if not is_act and not prev_act:
				hb.add_child(make_v_divider(Color(0.52, 0.46, 0.36, 0.28), 18))
		var disp_txt: String = ("✓ " + label_s) if (is_act and icon_s.is_empty() and not label_s.begins_with("✓") and not label_s.begins_with("●")) else label_s
		var btn: Button = make_icon_button(disp_txt, icon_s) if not icon_s.is_empty() else Button.new()
		if icon_s.is_empty():
			btn.text = disp_txt
			attach_button_juice(btn)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(36.0))
		btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
		btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(13))
		if not tip_s.is_empty():
			btn.tooltip_text = tip_s
		if unified:
			ThemeFactory.style_segmented_tab(btn, is_act, ThemeFactory.COL_PRIMARY)
		else:
			ThemeFactory.style_pill_tab(btn, is_act, item_acc)
		var captured_id: Variant = item_id
		btn.pressed.connect(func() -> void:
			AudioSynth.play_ui("tab")
			if on_select.is_valid():
				on_select.call(captured_id)
		)
		hb.add_child(btn)
	return track


static func make_filter_pill_bar(
	items: Array,
	active_id: Variant,
	on_select: Callable,
	default_accent: Color = ThemeFactory.COL_PRIMARY,
	compact: bool = true
) -> HFlowContainer:
	# Design System V2.8 圆角筛选胶囊栏（对照 #01/#02/#03/#06：激活态实心艾草绿+白字 ✓，未激活暖象牙细边胶囊）
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 7)
	flow.add_theme_constant_override("v_separation", 5)
	for rec in items:
		var item_id: Variant = rec.get("id", "")
		var label_s: String = String(rec.get("label", ""))
		var tip_s: String = String(rec.get("tooltip", ""))
		var acc: Color = rec.get("accent", default_accent)
		var is_act: bool = (item_id == active_id)
		var b: Button = Button.new()
		b.text = ("✓ " + label_s) if (is_act and not label_s.begins_with("✓")) else label_s
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0 if compact else 32.0))
		b.add_theme_font_override("font", ThemeFactory.get_bold_font())
		b.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		if not tip_s.is_empty():
			b.tooltip_text = tip_s
		var px: int = 12 if compact else 14
		var py: int = 3 if compact else 5
		if is_act:
			# 对照规范图 #03 03-FilterPillBar（全部 ALL）：柔雅浅艾草绿底 + 2px 鲜明 #3B6E5C（或语义色）胶囊描边 + 深墨粗体字
			var act_c: Color = Color("#B37E2F") if (acc == ThemeFactory.COL_GOLD or acc == ThemeFactory.COL_AMBER) else acc
			var soft_a: Color = act_c.lerp(Color("#FAF7F0"), 0.80)
			var fg_a: Color = act_c.darkened(0.36)
			var sb_a: StyleBoxFlat = ThemeFactory.make_box(soft_a, act_c, 14, 2, px, py, 0)
			b.add_theme_stylebox_override("normal", sb_a)
			b.add_theme_stylebox_override("hover", ThemeFactory.make_box(soft_a.darkened(0.03), act_c.darkened(0.10), 14, 2, px, py, 0))
			b.add_theme_stylebox_override("pressed", sb_a)
			b.add_theme_color_override("font_color", fg_a)
			b.add_theme_color_override("font_hover_color", fg_a)
			b.add_theme_color_override("font_pressed_color", fg_a)
		else:
			var is_warn: bool = (acc == ThemeFactory.COL_GOLD or acc == ThemeFactory.COL_AMBER or acc == ThemeFactory.COL_RED)
			var bg_i: Color = ThemeFactory.COL_AMBER_SOFT if is_warn else Color("#F8F4EC")
			var bd_i: Color = ThemeFactory.COL_WARNING_BORDER if is_warn else Color("#C8BEA9")
			var fg_i: Color = ThemeFactory.COL_AMBER_HOVER if is_warn else ThemeFactory.COL_TEXT
			b.add_theme_stylebox_override("normal", ThemeFactory.make_box(bg_i, bd_i, 14, 1, px, py, 0))
			b.add_theme_stylebox_override("hover", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_HOVER, bd_i.darkened(0.15), 14, 1, px, py, 0))
			b.add_theme_stylebox_override("pressed", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, acc, 14, 1, px, py, 0))
			b.add_theme_color_override("font_color", fg_i)
			b.add_theme_color_override("font_hover_color", fg_i.darkened(0.15))
			b.add_theme_color_override("font_pressed_color", acc)
		attach_button_juice(b)
		var captured_id: Variant = item_id
		b.pressed.connect(func() -> void:
			AudioSynth.play_ui("click")
			if on_select.is_valid():
				on_select.call(captured_id)
		)
		flow.add_child(b)
	return flow


# 模态滚动容器解析：面板页脚被停靠到固定操作区（_modal_action_host）后，滚动容器不再位于
# 按钮的祖先链上，只靠「向上找 ScrollContainer」必然落空；再从场景根做广度优先又可能命中
# 办公室视图里的员工头像条等无关滚动容器。此处统一走「显式登记的模态滚动容器」。
# GamePanels 在构建模态时把 _modal_scroll 登记到这里，任何分页器都能取到唯一正确的目标。
static var modal_scroll: ScrollContainer = null


static func register_modal_scroll(sc: ScrollContainer) -> void:
	modal_scroll = sc


static func resolve_modal_scroll(node: Node) -> ScrollContainer:
	# 1) 显式登记的模态滚动容器优先。
	#    页脚停靠后按钮的祖先链上可能挂着别的 ScrollContainer（例如地标抽屉的 d_scroll，
	#    它与模态主体同挂在 GamePanels 下），祖先链优先会命中错误容器，模态滚动容器永不归零。
	if modal_scroll != null and is_instance_valid(modal_scroll):
		return modal_scroll
	# 2) 回退：祖先链上直接命中（未停靠的常规控件，或尚未登记的调用场景）
	if node != null:
		var cur: Node = node
		while cur != null:
			if cur is ScrollContainer:
				return cur as ScrollContainer
			cur = cur.get_parent()
	return null


static func make_empty_state(
	text: String,
	hint: String = "",
	icon_name: String = "",
	block: bool = true
) -> PanelContainer:
	# Design System V2.8 统一空态块：暖沙浅凹底盘 + 居中灰墨主句 + 可选补充说明 + 可选图标。
	# block = true  → 带凹槽底盘的整块空态（面板 / 列表无数据时使用）
	# block = false → 无边框纯文字版（卡片内嵌的紧凑空位使用）
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if block:
		pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 8, 1, 12, 9, 0))
	else:
		pc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var vb: VBoxContainer = VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	pc.add_child(vb)
	if not icon_name.is_empty() and ThemeFactory.get_icon(icon_name) != null:
		var ib: TextureRect = make_icon_badge(icon_name, 26)
		ib.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.add_child(ib)
	var tl: Label = make_label(text, ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB, true)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(tl)
	if not hint.is_empty():
		var hl: Label = make_label(hint, ThemeFactory.FONT_META, ThemeFactory.COL_MUTED)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(hl)
	return pc


static func make_stage_card(
	accent: Color = ThemeFactory.COL_GOLD,
	bg: Color = ThemeFactory.COL_SURFACE,
	draw_grid: bool = false,
	pad_x: int = 12,
	pad_y: int = 10
) -> GameStageFrame:
	var card: GameStageFrame = GameStageFrame.new(
		bg,
		accent,
		Color(0.45, 0.40, 0.32, 0.048),
		draw_grid,
		pad_x,
		pad_y
	)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


static func make_metric_triplet_bay(metrics: Array, compact: bool = false) -> PanelContainer:
	# 对照规范图 #03 04-三列数据槽 MetricTripletBay：#E6E0D3 凹槽底盘 + 居中三列大字号核心读数 + 竖向细分隔线
	var bay: PanelContainer = PanelContainer.new()
	bay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb_bay: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 9 if compact else 10, 1, 10 if compact else 14, 6 if compact else 8, 0)
	bay.add_theme_stylebox_override("panel", sb_bay)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8 if compact else 10)
	bay.add_child(hb)
	for i in range(metrics.size()):
		if i > 0:
			hb.add_child(make_v_divider(Color(0.50, 0.45, 0.36, 0.28), 26 if compact else 34))
		var m: Dictionary = metrics[i]
		var cell: VBoxContainer = VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", 2)
		var tip_s: String = String(m.get("tooltip", ""))
		if not tip_s.is_empty():
			cell.tooltip_text = tip_s
			cell.mouse_filter = Control.MOUSE_FILTER_STOP
		var k_lbl: Label = make_label(String(m.get("label", "")), 12, ThemeFactory.COL_TEXT_SUB, true)
		k_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k_lbl.clip_text = true
		cell.add_child(k_lbl)
		var v_col: Color = m.get("color", Color("#1C2521"))
		var v_str: String = String(m.get("value", "—"))
		var v_fsize: int = (13 if v_str.length() >= 10 else 14) if compact else 18
		var v_lbl: Label = make_label(v_str, v_fsize, v_col, true)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.add_child(v_lbl)
		var sub_s: String = String(m.get("sub", ""))
		if not sub_s.is_empty():
			var s_lbl: Label = make_label(sub_s, 11, ThemeFactory.COL_MUTED)
			s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			s_lbl.clip_text = true
			cell.add_child(s_lbl)
		hb.add_child(cell)
	return bay


static func make_confirm_action_button(
	normal_text: String,
	confirm_text: String,
	on_confirmed: Callable,
	normal_role: String = "ghost_danger",
	timeout_sec: float = 3.0,
	min_h: float = 32.0
) -> Button:
	# 对照规范图 #03 05-防误触两步确认 ConfirmActionButton：
	# 常态暖米黄琥珀描边『⚠ 65折清仓』 -> 点击触发朱砂红『确认变现? (3s)』+ 底部白色实时缩减倒计时进度条！
	var b: Button = Button.new()
	var disp_norm: String = normal_text if normal_text.begins_with("⚠") else ("⚠ " + normal_text)
	b.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(min_h))
	b.add_theme_font_override("font", ThemeFactory.get_bold_font())
	b.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	b.set_meta("_confirm_armed", false)
	b.set_meta("_confirm_gen", 0)
	b.set_meta("_confirm_ratio", 0.0)

	b.draw.connect(func() -> void:
		if not bool(b.get_meta("_confirm_armed", false)):
			return
		var ratio: float = clampf(float(b.get_meta("_confirm_ratio", 0.0)), 0.0, 1.0)
		var pad_b: float = 12.0
		var bar_w: float = maxf(16.0, b.size.x - pad_b * 2.0)
		var bar_y: float = b.size.y - 6.5
		b.draw_rect(Rect2(pad_b, bar_y, bar_w, 3.0), Color(0.0, 0.0, 0.0, 0.24), true)
		b.draw_rect(Rect2(pad_b, bar_y, bar_w * ratio, 3.0), Color("#FFFDF8"), true)
	)

	var kill_cd_tween: Callable = func() -> void:
		if b.has_meta("_confirm_cd_tw"):
			var old_tw: Variant = b.get_meta("_confirm_cd_tw")
			if old_tw is Tween and (old_tw as Tween).is_valid():
				(old_tw as Tween).kill()
			b.remove_meta("_confirm_cd_tw")

	var apply_normal_style: Callable = func() -> void:
		if not is_instance_valid(b):
			return
		kill_cd_tween.call()
		b.set_meta("_confirm_armed", false)
		b.set_meta("_confirm_ratio", 0.0)
		b.text = disp_norm
		if normal_role in ["ghost_danger", "console_danger", "warning"]:
			var sb_wn: StyleBoxFlat = ThemeFactory.make_bevel_box(Color("#F8F1E1"), Color("#D5AE65"), 7, 2, 11, 5, 1)
			var sb_wh: StyleBoxFlat = ThemeFactory.make_bevel_box(Color("#F3E6CA"), Color("#B37E2F"), 7, 2, 11, 5, 1)
			b.add_theme_stylebox_override("normal", sb_wn)
			b.add_theme_stylebox_override("hover", sb_wh)
			b.add_theme_stylebox_override("pressed", ThemeFactory.make_box(Color("#EAD9B5"), Color("#9B6A21"), 7, 1, 11, 6, 0))
			b.add_theme_color_override("font_color", Color("#8C5A17"))
			b.add_theme_color_override("font_hover_color", Color("#6E440E"))
			b.add_theme_color_override("font_pressed_color", Color("#6E440E"))
		elif normal_role == "ghost":
			ThemeFactory.style_ghost_button(b, ThemeFactory.COL_PRIMARY, 7)
		else:
			ThemeFactory.style_role_button(b, normal_role, 7)
		b.queue_redraw()

	apply_normal_style.call()
	attach_button_juice(b)
	b.pressed.connect(func() -> void:
		if not is_instance_valid(b) or b.disabled:
			return
		var armed: bool = bool(b.get_meta("_confirm_armed", false))
		if not armed:
			AudioSynth.play_ui("warn")
			kill_cd_tween.call()
			var gen: int = int(b.get_meta("_confirm_gen", 0)) + 1
			b.set_meta("_confirm_gen", gen)
			b.set_meta("_confirm_armed", true)
			b.set_meta("_confirm_ratio", 1.0)
			var dur: float = maxf(0.8, timeout_sec)
			b.text = "%s (%ds)" % [confirm_text, maxi(1, int(ceil(dur)))]
			ThemeFactory.style_role_button(b, "danger", 7)
			pulse_highlight(b)
			b.queue_redraw()
			if b.is_inside_tree():
				var ctw: Tween = b.create_tween()
				b.set_meta("_confirm_cd_tw", ctw)
				ctw.tween_method(func(rem_sec: float) -> void:
					if not is_instance_valid(b) or not bool(b.get_meta("_confirm_armed", false)) or int(b.get_meta("_confirm_gen", 0)) != gen:
						return
					b.set_meta("_confirm_ratio", clampf(rem_sec / dur, 0.0, 1.0))
					b.text = "%s (%ds)" % [confirm_text, maxi(1, int(ceil(maxf(0.05, rem_sec))))]
					b.queue_redraw()
				, dur, 0.0, dur)
				ctw.tween_callback(func() -> void:
					if is_instance_valid(b) and bool(b.get_meta("_confirm_armed", false)) and int(b.get_meta("_confirm_gen", 0)) == gen:
						apply_normal_style.call()
				)
		else:
			b.set_meta("_confirm_armed", false)
			b.set_meta("_confirm_gen", int(b.get_meta("_confirm_gen", 0)) + 1)
			apply_normal_style.call()
			if on_confirmed.is_valid():
				on_confirmed.call()
	)
	return b


# ==============================================================================
# Design System V2.8 创业启航（图1 #24 / 图2 #25）1:1 精工雕饰组件
# ==============================================================================
class OctagonalBrandCrest extends Control:
	var title_txt: String = "创业之路"
	var sub_txt: String = "DESIGN SYSTEM V2.8 · PC TYCOON GAME"

	func _init(p_title: String = "创业之路", p_sub: String = "DESIGN SYSTEM V2.8 · PC TYCOON GAME") -> void:
		title_txt = p_title
		sub_txt = p_sub
		custom_minimum_size = Vector2(218, 52)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _oct_poly(rx: float, ry: float, rw: float, rh: float, ch: float) -> PackedVector2Array:
		return PackedVector2Array([
			Vector2(rx + ch, ry),
			Vector2(rx + rw - ch, ry),
			Vector2(rx + rw, ry + ch),
			Vector2(rx + rw, ry + rh - ch),
			Vector2(rx + rw - ch, ry + rh),
			Vector2(rx + ch, ry + rh),
			Vector2(rx, ry + rh - ch),
			Vector2(rx, ry + ch),
		])

	func _closed(poly: PackedVector2Array) -> PackedVector2Array:
		var out: PackedVector2Array = poly.duplicate()
		if out.size() > 0:
			out.append(out[0])
		return out

	func _draw_filigree_ear(center: Vector2, dir_x: float) -> void:
		# 左右两侧古铜齿轮卷草花饰耳扣（对照图1左上八角铭牌两侧雕花）
		var brass_dark: Color = Color("#8D6220")
		var brass_mid: Color = Color("#C89B46")
		var brass_hi: Color = Color("#ECCD84")
		for ti in range(7):
			var ang: float = -PI * 0.48 + float(ti) * (PI * 0.96 / 6.0)
			if dir_x < 0.0:
				ang = PI - ang
			var p_out: Vector2 = center + Vector2(cos(ang), sin(ang)) * 12.5
			draw_circle(p_out, 2.2, brass_dark)
			draw_circle(p_out, 1.5, brass_mid)
		draw_circle(center, 10.0, brass_dark)
		draw_circle(center, 8.5, brass_mid)
		draw_circle(center, 5.5, Color("#263B34"))
		draw_circle(center, 2.6, brass_hi)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var pad_x: float = 13.0
		var bx: float = pad_x
		var bw: float = maxf(60.0, w - pad_x * 2.0)
		var by: float = 1.0
		var bh: float = maxf(30.0, h - 2.0)
		# 接地微投影
		draw_colored_polygon(_oct_poly(bx + 1.0, by + 2.5, bw, bh, 11.0), Color(0.12, 0.10, 0.07, 0.24))
		# 左右古铜雕花耳饰
		_draw_filigree_ear(Vector2(bx + 1.0, h * 0.5), -1.0)
		_draw_filigree_ear(Vector2(bx + bw - 1.0, h * 0.5), 1.0)
		# 外层古铜金八角底板 + 深松绿内芯 + 双道描金线框
		var outer_oct: PackedVector2Array = _oct_poly(bx, by, bw, bh, 11.0)
		draw_colored_polygon(outer_oct, Color("#C69845"))
		draw_polyline(_closed(outer_oct), Color("#8B601E"), 1.6, true)
		var pine_oct: PackedVector2Array = _oct_poly(bx + 3.0, by + 3.0, bw - 6.0, bh - 6.0, 9.0)
		draw_colored_polygon(pine_oct, Color("#263B34"))
		var inner_oct: PackedVector2Array = _oct_poly(bx + 5.5, by + 5.5, bw - 11.0, bh - 11.0, 7.5)
		draw_polyline(_closed(inner_oct), Color(0.90, 0.76, 0.46, 0.72), 1.1, true)
		# 主标题与副标题（居中金奶油浮雕字）
		var bf: Font = ThemeFactory.get_bold_font()
		var t_fs: int = 21
		var t_sz: Vector2 = bf.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs)
		var tx: float = (w - t_sz.x) * 0.5
		draw_string(bf, Vector2(tx + 0.8, 28.8), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs, Color(0.06, 0.09, 0.08, 0.65))
		draw_string(bf, Vector2(tx, 28.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs, Color("#F8F1E1"))
		var s_fs: int = 8
		var s_sz: Vector2 = bf.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs)
		draw_string(bf, Vector2((w - s_sz.x) * 0.5, h - 9.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs, Color("#DFBF7A"))


class OrnamentalBannerHeader extends Control:
	var title_txt: String = ""
	var subtitle_txt: String = ""

	func _init(p_title: String, p_sub: String = "") -> void:
		title_txt = p_title
		subtitle_txt = p_sub
		custom_minimum_size = Vector2(0, 48 if not p_sub.is_empty() else 30)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var rf: Font = ThemeFactory.get_cjk_font()
		var w: float = size.x
		var t_fs: int = ThemeFactory.eff_font_size(21)
		var t_sz: Vector2 = bf.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs)
		var cy: float = 16.0
		var tx: float = (w - t_sz.x) * 0.5
		draw_string(bf, Vector2(tx, cy + 7.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs, Color("#17201C"))
		# 双重古铜书名折角 ⟪ ⟫ + 三道渐隐金丝横线（对照图1标题两侧三线纹饰）
		var brass_main: Color = Color(0.72, 0.53, 0.23, 0.85)
		var brass_soft: Color = Color(0.75, 0.58, 0.28, 0.42)
		var lx: float = tx - 16.0
		var rx: float = tx + t_sz.x + 16.0
		for off in [0.0, 6.5]:
			draw_polyline(PackedVector2Array([
				Vector2(lx - off + 5.5, cy - 8.5),
				Vector2(lx - off, cy),
				Vector2(lx - off + 5.5, cy + 8.5),
			]), brass_main, 1.6, true)
			draw_polyline(PackedVector2Array([
				Vector2(rx + off - 5.5, cy - 8.5),
				Vector2(rx + off, cy),
				Vector2(rx + off - 5.5, cy + 8.5),
			]), brass_main, 1.6, true)
		var line_l_end: float = lx - 14.0
		var line_r_beg: float = rx + 14.0
		var max_len: float = clampf(w * 0.19, 80.0, 220.0)
		for dy_spec in [[-4.0, 0.72, brass_soft], [0.0, 1.0, brass_main], [4.0, 0.72, brass_soft]]:
			var dy: float = float(dy_spec[0])
			var len_k: float = max_len * float(dy_spec[1])
			var lc: Color = dy_spec[2]
			if line_l_end - len_k > 8.0:
				draw_line(Vector2(line_l_end - len_k, cy + dy), Vector2(line_l_end, cy + dy), lc, 1.15)
			if line_r_beg + len_k < w - 8.0:
				draw_line(Vector2(line_r_beg, cy + dy), Vector2(line_r_beg + len_k, cy + dy), lc, 1.15)
		if not subtitle_txt.is_empty():
			var s_fs: int = ThemeFactory.eff_font_size(12)
			var s_sz: Vector2 = rf.get_string_size(subtitle_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs)
			draw_string(rf, Vector2((w - s_sz.x) * 0.5, 43.0), subtitle_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs, Color("#49524D"))


class StraddlingBadgeCard extends MarginContainer:
	var pill_text: String = ""
	var pill_bg: Color = Color("#3B6E5C")
	var pill_fg: Color = Color.WHITE
	var is_selected: bool = false
	var is_dark_prestige: bool = false
	var border_accent: Color = Color("#CFC6B4")
	var show_corner_star: bool = true
	var _sb_outer: StyleBoxFlat = null
	var _sb_inner: StyleBoxFlat = null
	var _sb_pill: StyleBoxFlat = null

	func _init(
		p_pill_text: String,
		p_pill_bg: Color,
		p_pill_fg: Color = Color.WHITE,
		p_border_accent: Color = Color("#CFC6B4"),
		p_dark_prestige: bool = false,
		p_pad_x: int = 12,
		p_pad_bottom: int = 11
	) -> void:
		pill_text = p_pill_text
		pill_bg = p_pill_bg
		pill_fg = p_pill_fg
		border_accent = p_border_accent
		is_dark_prestige = p_dark_prestige
		add_theme_constant_override("margin_left", p_pad_x)
		add_theme_constant_override("margin_right", p_pad_x)
		add_theme_constant_override("margin_top", 25)
		add_theme_constant_override("margin_bottom", p_pad_bottom)
		_rebuild_cached_boxes()

	func _rebuild_cached_boxes() -> void:
		var fill_c: Color = Color("#283934") if is_dark_prestige else (Color("#FCF6E4") if is_selected else Color("#FAF8F1"))
		var out_bd: Color = Color("#B88430") if is_selected else (Color("#B99552") if is_dark_prestige else border_accent)
		var in_bd: Color = Color("#DFBC74") if is_selected else (Color(0.86, 0.72, 0.44, 0.36) if is_dark_prestige else Color(out_bd.r, out_bd.g, out_bd.b, 0.38))
		_sb_outer = ThemeFactory.make_box(fill_c, out_bd, 12, 3 if is_selected else 2, 0, 0, 12 if is_selected else 3)
		_sb_outer.shadow_color = Color(0.80, 0.58, 0.18, 0.32) if is_selected else Color(0.16, 0.13, 0.09, 0.09)
		_sb_outer.shadow_offset = Vector2(0, 2)
		_sb_inner = ThemeFactory.make_box(Color(0, 0, 0, 0), in_bd, 9, 1, 0, 0, 0)
		var eff_pbg: Color = Color("#B88636") if (is_selected and not is_dark_prestige and pill_bg == ThemeFactory.COL_GOLD) else pill_bg
		_sb_pill = ThemeFactory.make_box(eff_pbg, eff_pbg.darkened(0.22), 11, 1, 0, 0, 2)
		_sb_pill.shadow_color = Color(0.14, 0.11, 0.07, 0.16)
		_sb_pill.shadow_offset = Vector2(0, 1)

	func set_selected(sel: bool) -> void:
		if is_selected == sel:
			return
		is_selected = sel
		_rebuild_cached_boxes()
		queue_redraw()

	func _draw_five_star(center: Vector2, r_out: float, r_in: float, fill_c: Color, stroke_c: Color) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(10):
			var ang: float = -PI * 0.5 + float(i) * (PI / 5.0)
			var rad: float = r_out if (i % 2 == 0) else r_in
			pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(pts, fill_c)
		var closed: PackedVector2Array = pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, stroke_c, 1.15, true)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var body_top: float = 11.0
		var body_rect: Rect2 = Rect2(0.0, body_top, w, maxf(20.0, h - body_top))
		# 1. 卡片主体双层线框与选中暖金辉光（对照图1 #24 与图2 #25）
		if _sb_outer == null:
			_rebuild_cached_boxes()
		draw_style_box(_sb_outer, body_rect)
		draw_style_box(_sb_inner, Rect2(4.5, body_top + 4.5, maxf(10.0, w - 9.0), maxf(10.0, body_rect.size.y - 9.0)))
		# 2. 选中卡片右上角立体五角金星 ★（对照图1 第2张选中卡右上角金星）
		if is_selected and show_corner_star:
			_draw_five_star(Vector2(w - 22.0, body_top + 20.0), 8.2, 3.6, Color("#ECC15C"), Color("#9F6D1E"))
		# 3. 跨骑卡片顶边居中的语义胶囊徽签（y = 0..22，正中压在 body_top = 11 顶边上！）
		if not pill_text.is_empty():
			var bf: Font = ThemeFactory.get_bold_font()
			var p_fs: int = ThemeFactory.eff_font_size(11)
			var t_sz: Vector2 = bf.get_string_size(pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, p_fs)
			var pw: float = clampf(t_sz.x + 24.0, 96.0, maxf(96.0, w - 26.0))
			var ph: float = 22.0
			var px: float = (w - pw) * 0.5
			draw_style_box(_sb_pill, Rect2(px, 0.0, pw, ph))
			draw_string(bf, Vector2((w - t_sz.x) * 0.5, 15.0), pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, p_fs, pill_fg)


class AngledClearStamp extends Control:
	var stamp_text: String = "★ 已通关"
	var stamp_col: Color = Color("#2E6E53")

	func _init(p_txt: String = "★ 已通关", p_col: Color = Color("#2E6E53")) -> void:
		stamp_text = p_txt
		stamp_col = p_col
		custom_minimum_size = Vector2(78, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var c: Vector2 = size * 0.5
		draw_set_transform(c, deg_to_rad(-12.0), Vector2.ONE)
		var rw: float = 70.0
		var rh: float = 23.0
		var outer_r: Rect2 = Rect2(-rw * 0.5, -rh * 0.5, rw, rh)
		var inner_r: Rect2 = Rect2(-rw * 0.5 + 2.2, -rh * 0.5 + 2.2, rw - 4.4, rh - 4.4)
		draw_rect(outer_r, Color(0.96, 0.98, 0.96, 0.86), true)
		draw_rect(outer_r, Color(stamp_col.r, stamp_col.g, stamp_col.b, 0.88), false, 1.8)
		draw_rect(inner_r, Color(stamp_col.r, stamp_col.g, stamp_col.b, 0.58), false, 0.9)
		var fs: int = 11
		var tsz: Vector2 = bf.get_string_size(stamp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(bf, Vector2(-tsz.x * 0.5, 4.2), stamp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(stamp_col.r, stamp_col.g, stamp_col.b, 0.94))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ==============================================================================
# Design System V2.8 全界面通用高级视觉积木（#09 / #13 / #14 / #15 / #20 / #21 / #31）
# ==============================================================================
static func attach_brass_hud_rivets(panel: Control) -> void:
	if panel == null or bool(panel.get_meta("_v28_hud_rivets", false)):
		return
	panel.set_meta("_v28_hud_rivets", true)
	panel.draw.connect(func() -> void:
		var w: float = panel.size.x
		var h: float = panel.size.y
		if w < 36.0 or h < 24.0:
			return
		panel.draw_rect(Rect2(3.5, 3.5, w - 7.0, h - 8.0), Color(0.90, 0.75, 0.44, 0.26), false, 1.0)
		for pt in [Vector2(6.5, 6.5), Vector2(w - 6.5, 6.5), Vector2(6.5, h - 7.5), Vector2(w - 6.5, h - 7.5)]:
			panel.draw_circle(pt, 2.1, Color("#7A561B"))
			panel.draw_circle(pt + Vector2(-0.3, -0.3), 1.3, Color("#E7C87E"))
	)


class GoldenRibbonBanner extends Control:
	var text_str: String = ""
	var compact: bool = false
	var _sb_main: StyleBoxFlat = null

	func _init(p_text: String, p_compact: bool = false) -> void:
		text_str = p_text
		compact = p_compact
		custom_minimum_size = Vector2(0, 36 if p_compact else 44)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sb_main = ThemeFactory.make_box(Color("#E8C97E"), Color("#8F641F"), 6, 2, 0, 0, 4)
		_sb_main.shadow_color = Color(0.16, 0.12, 0.06, 0.18)

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var w: float = size.x
		var h: float = size.y
		var fs: int = ThemeFactory.eff_font_size(14 if compact else 16)
		var tsz: Vector2 = bf.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var rw: float = clampf(tsz.x + 68.0, 240.0, maxf(240.0, w - 52.0))
		var rh: float = h - 6.0
		var rx: float = (w - rw) * 0.5
		var ry: float = 2.0
		var tail_w: float = 22.0
		var tail_drop: float = 5.0
		# 左右燕尾折叠飘带耳翼（对照设计图 #20 与 #31 顶部金色绶带）
		var l_tail: PackedVector2Array = PackedVector2Array([
			Vector2(rx - tail_w, ry + tail_drop),
			Vector2(rx + 4.0, ry + tail_drop),
			Vector2(rx + 4.0, ry + rh + tail_drop - 2.0),
			Vector2(rx - tail_w, ry + rh + tail_drop - 2.0),
			Vector2(rx - tail_w + 8.0, ry + tail_drop + (rh - 2.0) * 0.5),
		])
		var r_tail: PackedVector2Array = PackedVector2Array([
			Vector2(rx + rw - 4.0, ry + tail_drop),
			Vector2(rx + rw + tail_w, ry + tail_drop),
			Vector2(rx + rw + tail_w - 8.0, ry + tail_drop + (rh - 2.0) * 0.5),
			Vector2(rx + rw + tail_w, ry + rh + tail_drop - 2.0),
			Vector2(rx + rw - 4.0, ry + rh + tail_drop - 2.0),
		])
		draw_colored_polygon(l_tail, Color("#AD7F32"))
		draw_colored_polygon(r_tail, Color("#AD7F32"))
		var lc: PackedVector2Array = l_tail.duplicate()
		lc.append(l_tail[0])
		draw_polyline(lc, Color("#7A551A"), 1.3, true)
		var rc: PackedVector2Array = r_tail.duplicate()
		rc.append(r_tail[0])
		draw_polyline(rc, Color("#7A551A"), 1.3, true)
		# 居中主金匾
		draw_style_box(_sb_main, Rect2(rx, ry, rw, rh))
		draw_rect(Rect2(rx + 3.5, ry + 3.5, rw - 7.0, rh - 7.0), Color("#F7E6B7"), false, 1.0)
		var tx: float = (w - tsz.x) * 0.5
		var ty: float = ry + rh * 0.5 + float(fs) * 0.36
		draw_string(bf, Vector2(tx, ty), text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#2A1E0B"))


class GoldenLaunchCrest extends Control:
	var main_val: String = "88分"
	var tier_txt: String = "S级精品"
	var ribbon_txt: String = ""
	var trait_txt: String = ""
	var _sb_ribbon: StyleBoxFlat = null
	var _sb_trait: StyleBoxFlat = null

	func _init(p_val: String, p_tier: String, p_ribbon: String = "", p_trait: String = "") -> void:
		main_val = p_val
		tier_txt = p_tier
		ribbon_txt = p_ribbon
		trait_txt = p_trait
		custom_minimum_size = Vector2(210, 178)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sb_ribbon = ThemeFactory.make_box(Color("#DFBE71"), Color("#875D1C"), 5, 1, 0, 0, 2)
		_sb_trait = ThemeFactory.make_box(Color("#C59540"), Color("#7E5617"), 6, 1, 0, 0, 2)

	func _draw_laurel_side(cx: float, cy: float, r: float, side: float) -> void:
		for i in range(7):
			var t: float = float(i) / 6.0
			var ang: float = lerpf(PI * 0.72, PI * 0.20, t)
			var px: float = cx + side * sin(ang) * (r + 11.0)
			var py: float = cy + cos(ang) * (r + 6.0) - 4.0
			var leaf_ang: float = side * (-0.55 + t * 0.85)
			draw_set_transform(Vector2(px, py), leaf_ang, Vector2(1.0, 0.48))
			draw_circle(Vector2.ZERO, 9.5, Color("#C6963E"))
			draw_circle(Vector2(-1.0, -1.0), 6.5, Color("#E7C577"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var w: float = size.x
		var h: float = size.y
		var cx: float = w * 0.5
		var cy: float = 76.0
		# 暖金背光柔晕
		draw_circle(Vector2(cx, cy), 68.0, Color(0.92, 0.77, 0.40, 0.14))
		draw_circle(Vector2(cx, cy), 54.0, Color(0.92, 0.77, 0.40, 0.20))
		# 左右月桂金枝
		_draw_laurel_side(cx, cy, 48.0, -1.0)
		_draw_laurel_side(cx, cy, 48.0, 1.0)
		# 盾形镀金主勋章（对照设计图 #20 左侧 S 级镀金盾牌勋章）
		var sh_w: float = 96.0
		var sh_h: float = 104.0
		var sx: float = cx - sh_w * 0.5
		var sy: float = cy - sh_h * 0.5 - 2.0
		var shield_outer: PackedVector2Array = PackedVector2Array([
			Vector2(sx + 10.0, sy),
			Vector2(sx + sh_w - 10.0, sy),
			Vector2(sx + sh_w, sy + 12.0),
			Vector2(sx + sh_w - 4.0, sy + sh_h * 0.62),
			Vector2(cx, sy + sh_h),
			Vector2(sx + 4.0, sy + sh_h * 0.62),
			Vector2(sx, sy + 12.0),
		])
		draw_colored_polygon(shield_outer, Color("#B98732"))
		var so_c: PackedVector2Array = shield_outer.duplicate()
		so_c.append(shield_outer[0])
		draw_polyline(so_c, Color("#7A5316"), 2.0, true)
		var shield_in: PackedVector2Array = PackedVector2Array([
			Vector2(sx + 14.0, sy + 5.0),
			Vector2(sx + sh_w - 14.0, sy + 5.0),
			Vector2(sx + sh_w - 5.0, sy + 15.0),
			Vector2(sx + sh_w - 9.0, sy + sh_h * 0.60),
			Vector2(cx, sy + sh_h - 6.0),
			Vector2(sx + 9.0, sy + sh_h * 0.60),
			Vector2(sx + 5.0, sy + 15.0),
		])
		draw_colored_polygon(shield_in, Color("#F4DE9E"))
		var si_c: PackedVector2Array = shield_in.duplicate()
		si_c.append(shield_in[0])
		draw_polyline(si_c, Color("#9F7023"), 1.2, true)
		# 大字号核心评分与等级
		var v_fs: int = 26 if main_val.length() <= 4 else 21
		var v_sz: Vector2 = bf.get_string_size(main_val, HORIZONTAL_ALIGNMENT_LEFT, -1, v_fs)
		draw_string(bf, Vector2(cx - v_sz.x * 0.5, sy + 44.0), main_val, HORIZONTAL_ALIGNMENT_LEFT, -1, v_fs, Color("#3B270A"))
		var t_fs: int = 12
		var t_sz: Vector2 = bf.get_string_size(tier_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs)
		draw_string(bf, Vector2(cx - t_sz.x * 0.5, sy + 64.0), tier_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs, Color("#6D4A14"))
		# 中腰产品名横幅
		if not ribbon_txt.is_empty():
			var r_str: String = ribbon_txt.left(11) + ("…" if ribbon_txt.length() > 11 else "")
			var r_sz: Vector2 = bf.get_string_size(r_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var rbw: float = clampf(r_sz.x + 22.0, 112.0, w - 12.0)
			var rbr: Rect2 = Rect2(cx - rbw * 0.5, sy + 74.0, rbw, 22.0)
			draw_style_box(_sb_ribbon, rbr)
			draw_string(bf, Vector2(cx - r_sz.x * 0.5, rbr.position.y + 15.5), r_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#2A1D09"))
		# 底部特质铭带
		if not trait_txt.is_empty():
			var tr_sz: Vector2 = bf.get_string_size(trait_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var tbw: float = clampf(tr_sz.x + 24.0, 128.0, w - 6.0)
			var tbr: Rect2 = Rect2(cx - tbw * 0.5, h - 28.0, tbw, 24.0)
			draw_style_box(_sb_trait, tbr)
			draw_string(bf, Vector2(cx - tr_sz.x * 0.5, tbr.position.y + 16.5), trait_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#FFFDF6"))


class WarmGoldRadarChart extends Control:
	var axes: Array = ["外观易用", "核心性能", "稳定品质", "技术拓展", "商业前景"]
	var scores: Array = [80, 82, 85, 78, 84]

	func _init(p_axes: Array = [], p_scores: Array = []) -> void:
		if p_axes.size() >= 3:
			axes = p_axes
		if p_scores.size() >= 3:
			scores = p_scores
		custom_minimum_size = Vector2(250, 174)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var n: int = mini(axes.size(), scores.size())
		if n < 3:
			return
		var c: Vector2 = Vector2(size.x * 0.5, size.y * 0.53)
		var max_r: float = minf(size.x * 0.27, size.y * 0.34)
		# 3 层暖金五边形刻度网
		for lv in [0.35, 0.68, 1.0]:
			var ring: PackedVector2Array = PackedVector2Array()
			for i in range(n):
				var ang: float = -PI * 0.5 + float(i) * TAU / float(n)
				ring.append(c + Vector2(cos(ang), sin(ang)) * (max_r * float(lv)))
			if lv >= 0.99:
				draw_colored_polygon(ring, Color(0.95, 0.91, 0.80, 0.45))
			ring.append(ring[0])
			draw_polyline(ring, Color(0.72, 0.55, 0.26, 0.36 if lv < 0.99 else 0.65), 1.1, true)
		# 轴线与文字标签
		var poly: PackedVector2Array = PackedVector2Array()
		for i in range(n):
			var ang: float = -PI * 0.5 + float(i) * TAU / float(n)
			var dir: Vector2 = Vector2(cos(ang), sin(ang))
			draw_line(c, c + dir * max_r, Color(0.72, 0.55, 0.26, 0.35), 1.0)
			var ratio: float = clampf(float(scores[i]) / 100.0, 0.18, 1.0)
			poly.append(c + dir * (max_r * ratio))
			var lbl: String = String(axes[i])
			var lsz: Vector2 = bf.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var lpos: Vector2 = c + dir * (max_r + 18.0) - Vector2(lsz.x * 0.5, -4.0)
			draw_string(bf, lpos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT)
		# 艾草绿-暖金半透明能力多边形（对照设计图 #20 右侧五轴评测图）
		draw_colored_polygon(poly, Color(0.28, 0.52, 0.42, 0.34))
		var closed_p: PackedVector2Array = poly.duplicate()
		closed_p.append(poly[0])
		draw_polyline(closed_p, Color("#B37E2F"), 2.0, true)
		for pt in poly:
			draw_circle(pt, 3.6, Color("#B37E2F"))
			draw_circle(pt, 1.6, Color("#FFFDF8"))


class ArchitecturalPreviewStage extends Control:
	var bldg_tex: Texture2D = null
	var zone_txt: String = ""
	var star_txt: String = ""
	var is_vacant: bool = false
	var _stage_sb: StyleBoxFlat = null
	var _zone_sb: StyleBoxFlat = null
	var _star_sb: StyleBoxFlat = null

	func _init(p_tex: Texture2D, p_zone: String = "", p_star: String = "", p_vacant: bool = false) -> void:
		bldg_tex = p_tex
		zone_txt = p_zone
		star_txt = p_star
		is_vacant = p_vacant
		custom_minimum_size = Vector2(0, 168)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage_sb = ThemeFactory.make_box(Color("#EFEAE0"), Color("#D4CBB8"), 10, 1, 0, 0, 1)
		var zbg: Color = ThemeFactory.COL_GOLD if is_vacant else ThemeFactory.COL_PRIMARY
		_zone_sb = ThemeFactory.make_box(zbg, zbg.darkened(0.2), 7, 1, 0, 0)
		_star_sb = ThemeFactory.make_box(Color("#FAF5E6"), Color("#D4B87A"), 7, 1, 0, 0)

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var w: float = size.x
		var h: float = size.y
		draw_style_box(_stage_sb, Rect2(Vector2.ZERO, size))
		draw_rect(Rect2(4.0, 4.0, maxf(10.0, w - 8.0), maxf(10.0, h - 8.0)), Color("#E3DDD0"), false, 1.0)
		# 等距微缩建筑沙盘菱形地垫投影（对照规范图 #09 右侧 Landmark Drawer 512x512 统一描边建筑插画框）
		var cx: float = w * 0.5
		var cy: float = h * 0.78
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, cy - 26.0),
			Vector2(cx + 76.0, cy),
			Vector2(cx, cy + 26.0),
			Vector2(cx - 76.0, cy),
		]), Color(0.55, 0.49, 0.39, 0.10))
		if bldg_tex != null:
			var max_h: float = h - 22.0
			var tw: float = float(maxi(1, bldg_tex.get_width()))
			var th: float = float(maxi(1, bldg_tex.get_height()))
			var sc: float = minf((w - 36.0) / tw, max_h / th)
			var dw: float = tw * sc
			var dh: float = th * sc
			var mod_c: Color = Color(0.92, 0.90, 0.84, 0.85) if is_vacant else Color.WHITE
			draw_texture_rect(bldg_tex, Rect2((w - dw) * 0.5, (h - dh) * 0.5 + 2.0, dw, dh), false, mod_c)
		if not zone_txt.is_empty():
			var zsz: Vector2 = bf.get_string_size(zone_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			draw_style_box(_zone_sb, Rect2(10.0, 9.0, zsz.x + 16.0, 21.0))
			draw_string(bf, Vector2(18.0, 24.0), zone_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
		if not star_txt.is_empty():
			var ssz: Vector2 = bf.get_string_size(star_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var sx: float = w - ssz.x - 24.0
			draw_style_box(_star_sb, Rect2(sx, 9.0, ssz.x + 14.0, 21.0))
			draw_string(bf, Vector2(sx + 7.0, 24.0), star_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_GOLD_DARK)


class SpeechQuoteBox extends MarginContainer:
	var quote_col: Color = Color("#4E5954")
	var _sb_q: StyleBoxFlat = null

	func _init(text_str: String, p_accent: Color = ThemeFactory.COL_BRAND_NAVY) -> void:
		quote_col = p_accent
		_sb_q = ThemeFactory.make_box(Color("#FAF7F0"), ThemeFactory.COL_BRAND_NAVY, 10, 2, 0, 0, 2)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_theme_constant_override("margin_left", 24)
		add_theme_constant_override("margin_right", 18)
		add_theme_constant_override("margin_top", 12)
		add_theme_constant_override("margin_bottom", 12)
		var clean_q: String = text_str.strip_edges().trim_prefix("「").trim_suffix("」").trim_prefix("\"").trim_suffix("\"").trim_prefix("“").trim_suffix("”")
		var lbl: Label = UiWidgets.make_label("「%s」" % clean_q, 15, ThemeFactory.COL_TEXT, true)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(lbl)

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var w: float = size.x
		var h: float = size.y
		var bx: float = 10.0
		var bw: float = maxf(40.0, w - bx)
		# 对话框主体双层线框（对照规范图 #13 右与 #21 左：带左侧尖角指向人物与上下大引号）
		draw_style_box(_sb_q, Rect2(bx, 2.0, bw, maxf(24.0, h - 4.0)))
		draw_rect(Rect2(bx + 4.0, 6.0, maxf(20.0, bw - 8.0), maxf(16.0, h - 12.0)), Color("#D6CEBC"), false, 1.0)
		# 左侧指向说话人的三角尖角 <
		var ty: float = clampf(h * 0.46, 16.0, maxf(18.0, h - 16.0))
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx + 1.5, ty - 7.5),
			Vector2(1.0, ty),
			Vector2(bx + 1.5, ty + 7.5),
		]), Color("#FAF7F0"))
		draw_polyline(PackedVector2Array([
			Vector2(bx + 1.0, ty - 7.5),
			Vector2(1.0, ty),
			Vector2(bx + 1.0, ty + 7.5),
		]), ThemeFactory.COL_BRAND_NAVY, 2.0, true)
		# 左上与右下装饰大引号 “ ”
		draw_rect(Rect2(bx + 14.0, 0.0, 24.0, 10.0), Color("#FAF7F0"), true)
		draw_string(bf, Vector2(bx + 16.0, 16.0), "“", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ThemeFactory.COL_BRAND_NAVY)
		draw_rect(Rect2(w - 34.0, h - 10.0, 24.0, 10.0), Color("#FAF7F0"), true)
		draw_string(bf, Vector2(w - 30.0, h + 3.0), "”", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ThemeFactory.COL_BRAND_NAVY)


static func make_framed_npc_card(
	portrait_tex: Texture2D,
	name_line: String,
	sub_line: String = "",
	accent: Color = ThemeFactory.COL_BRAND_NAVY
) -> PanelContainer:
	# 对照规范图 #13 右与 #21 左：带双层线框与底部自适应换行铭牌签的半身肖像卡（杜绝左右硬截断）
	var pc: PanelContainer = PanelContainer.new()
	pc.custom_minimum_size = Vector2(142, 158)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb: StyleBoxFlat = ThemeFactory.make_box(Color("#E6ECF0"), ThemeFactory.COL_BRAND_NAVY, 10, 2, 6, 6, 3)
	pc.add_theme_stylebox_override("panel", sb)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)
	var img_stage: PanelContainer = PanelContainer.new()
	img_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	img_stage.custom_minimum_size = Vector2(126, 98)
	img_stage.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	img_stage.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#DCE5EA"), accent.lerp(Color("#B8C4CA"), 0.55), 7, 1, 2, 2))
	vb.add_child(img_stage)
	if portrait_tex != null:
		var tr: TextureRect = TextureRect.new()
		tr.texture = portrait_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		img_stage.add_child(tr)
	var tag_p: PanelContainer = PanelContainer.new()
	tag_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FAF7F0"), Color("#C6BBA5"), 6, 1, 5, 3))
	vb.add_child(tag_p)
	var tv: VBoxContainer = VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	tag_p.add_child(tv)
	var nl: Label = make_label(name_line, 11, ThemeFactory.COL_TEXT, true)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(nl)
	if not sub_line.is_empty():
		var sl: Label = make_label(sub_line, 11, ThemeFactory.COL_TEXT_SUB)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(sl)
	return pc
