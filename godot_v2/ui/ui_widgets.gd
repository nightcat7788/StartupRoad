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
	# v3.0 现代纯净瓷白英雄 KPI 卡片（纯白高留白 + 左侧语义色条 + 深海黑蓝大号读数）
	var spine_col: Color = accent if accent.s > 0.18 else ThemeFactory.COL_AGENCY
	var sb_k: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED if bg == ThemeFactory.COL_SURFACE else bg, ThemeFactory.COL_CARD_BORDER, 12, 1, 16, 10, 4)
	sb_k.border_width_left = 4
	sb_k.border_color = ThemeFactory.COL_CARD_BORDER
	sb_k.shadow_color = ThemeFactory.COL_SHADOW
	pc.add_theme_stylebox_override("panel", sb_k)
	pc.draw.connect(func() -> void:
		pc.draw_rect(Rect2(1.0, 3.0, 4.5, maxf(0.0, pc.size.y - 6.0)), spine_col, true)
	)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	pc.add_child(vb)
	vb.add_child(make_label(title, 12, ThemeFactory.COL_TEXT_SUB, true))
	var val_col: Color = accent if (accent.s > 0.20 and button_safe_value_hue(accent)) else ThemeFactory.COL_TEXT
	var val_lbl: Label = make_label(value, 26, val_col, true)
	val_lbl.add_theme_font_override("font", ThemeFactory.get_mono_bold_font())
	vb.add_child(val_lbl)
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
	# Hover 改用平滑亮度微提（不再 scale 1.03 放大，避免中文发虚及 HBox 邻键碰撞）；按压保留 0.97 弹性回弹
	b.mouse_entered.connect(func() -> void:
		if b.disabled:
			return
		_kill_scale_tween(b)
		b.scale = Vector2.ONE
		var tw: Tween = b.create_tween()
		tw.tween_property(b, "modulate", Color(1.04, 1.04, 1.04, 1.0), 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)
	b.mouse_exited.connect(func() -> void:
		var tw: Tween = b.create_tween()
		tw.tween_property(b, "modulate", Color.WHITE, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
	# 持续视觉高亮：缩放动画结束后仍保留亮金描边、外发光与星标，让新手一眼锁定该点哪个按钮
	if not b.text.is_empty() and not b.text.begins_with("★"):
		b.text = "★ " + b.text
	for st_name in ["normal", "hover"]:
		var cur_sb: StyleBox = b.get_theme_stylebox(st_name)
		if cur_sb is StyleBoxFlat:
			var hl_sb: StyleBoxFlat = (cur_sb as StyleBoxFlat).duplicate() as StyleBoxFlat
			hl_sb.border_blend = false
			hl_sb.border_width_left = maxi(3, hl_sb.border_width_left)
			hl_sb.border_width_top = maxi(3, hl_sb.border_width_top)
			hl_sb.border_width_right = maxi(3, hl_sb.border_width_right)
			hl_sb.border_width_bottom = maxi(3, hl_sb.border_width_bottom)
			hl_sb.corner_radius_top_left = maxi(7, hl_sb.corner_radius_top_left)
			hl_sb.corner_radius_top_right = maxi(7, hl_sb.corner_radius_top_right)
			hl_sb.corner_radius_bottom_left = maxi(7, hl_sb.corner_radius_bottom_left)
			hl_sb.corner_radius_bottom_right = maxi(7, hl_sb.corner_radius_bottom_right)
			hl_sb.border_color = ThemeFactory.COL_BRAND_GOLD_HI
			hl_sb.shadow_size = 6
			hl_sb.shadow_color = Color(ThemeFactory.COL_GOLD, 0.65)
			hl_sb.shadow_offset = Vector2.ZERO
			b.add_theme_stylebox_override(st_name, hl_sb)
	# 锚点等一次布局后再定（控件入树前 size 为 0，此时定锚点会停在左上角）
	set_center_pivot(b)
	var tw: Tween = _start_scale_tween(b)
	b.set_meta("guide_pulse_tween", tw)
	tw.tween_property(b, "scale", Vector2(1.03, 1.03), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(b, "scale", Vector2(1.03, 1.03), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


static func make_guide_goal_strip(cfg: Dictionary, on_action: Callable = Callable()) -> Control:
	# 面板顶部引导细条：支持「进行中目标（琥珀）」与「刚在本面板达成 → 一键前往下一步（翠绿）」双态
	var is_handoff: bool = bool(cfg.get("is_handoff", false))
	var is_narrow: bool = bool(cfg.get("is_narrow", false))
	var label_txt: String = String(cfg.get("label", ""))
	var why_txt: String = String(cfg.get("why", ""))
	var hint_txt: String = String(cfg.get("hint", ""))
	var step_idx: int = int(cfg.get("step_idx", 0))
	var step_total: int = maxi(1, int(cfg.get("step_total", 4)))
	var btn_txt: String = String(cfg.get("action_label", ""))

	var box: PanelContainer = PanelContainer.new()
	box.set_meta("guide_goal_strip", true)
	var bg_c: Color = ThemeFactory.COL_GREEN_SOFT if is_handoff else ThemeFactory.COL_AMBER_SOFT
	var bd_c: Color = ThemeFactory.COL_PRIMARY if is_handoff else ThemeFactory.COL_GOLD
	var sb: StyleBoxFlat = ThemeFactory.make_box(bg_c, bd_c, 9, 1, 12, 6)
	sb.border_width_left = 3
	box.add_theme_stylebox_override("panel", sb)

	var vb_s: VBoxContainer = VBoxContainer.new()
	vb_s.add_theme_constant_override("separation", 3)
	box.add_child(vb_s)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	vb_s.add_child(hb)

	var badge_txt: String = (
		("✓ %d/%d 达成" % [step_total, step_total]) if (is_handoff and step_idx == 0) else (
			"✓ 本步达成" if is_handoff else (("当前目标 %d/%d" % [step_idx, step_total]) if step_idx > 0 else "当前目标")
		)
	)
	var badge_bg: Color = ThemeFactory.COL_GREEN_DARK if is_handoff else ThemeFactory.COL_AMBER_HOVER
	hb.add_child(UiWidgets.make_badge(badge_txt, badge_bg, Color.WHITE))

	var lbl: Label = make_label(label_txt, 12, ThemeFactory.COL_GREEN_DARK if is_handoff else ThemeFactory.COL_TEXT, true)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(lbl)

	if is_handoff and not btn_txt.is_empty() and on_action.is_valid():
		var act_b: Button = Button.new()
		act_b.text = btn_txt
		act_b.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
		act_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ThemeFactory.style_role_button(act_b, "positive", 6)
		attach_button_juice(act_b)
		act_b.pressed.connect(on_action)
		if is_narrow:
			act_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vb_s.add_child(act_b)
		else:
			hb.add_child(act_b)
	elif not is_handoff and not hint_txt.is_empty():
		var hint_l: Label = make_label("▸ " + hint_txt, 11, ThemeFactory.COL_AMBER_HOVER, true)
		hint_l.tooltip_text = hint_txt
		if is_narrow:
			hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vb_s.add_child(hint_l)
		else:
			hint_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			hb.add_child(hint_l)

	if not is_handoff and not why_txt.is_empty():
		var why_l: Label = make_label("为何做：" + why_txt, 11, ThemeFactory.COL_TEXT_SUB)
		why_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb_s.add_child(why_l)
	return box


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


# 内层列表有溢出时独占拖动，避免外层跟着滑动。展开后能完整放下时交还外层。
static func _sync_scroll_owner(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP if bar.max_value > bar.page else Control.MOUSE_FILTER_PASS


# 让从普通按钮、图标或卡片起始的拖动传给 ScrollContainer，由引擎取消点击。
# 自定义手势、滑杆、输入框等各自处理输入。只对弹窗正文使用，遮罩仍隔开地图。
static func allow_touch_scroll(parent: Node) -> void:
	for child in parent.get_children():
		if not child is Control:
			continue
		# 内层列表自行接收滑动。即使有恢复滚动位置的监听器，也要处理它的内容。
		if child is ScrollContainer:
			if child.mouse_filter == Control.MOUSE_FILTER_PASS and child.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				var sync := _sync_scroll_owner.bind(child)
				var bar: VScrollBar = child.get_v_scroll_bar()
				if not bar.changed.is_connected(sync):
					bar.changed.connect(sync)
				_sync_scroll_owner(child)
			allow_touch_scroll(child)
			continue
		if child.mouse_filter == Control.MOUSE_FILTER_STOP:
			if not child.gui_input.get_connections().is_empty():
				continue
			if child.get_class() not in ["Button", "PanelContainer", "Panel", "TextureRect", "ColorRect"] and not child.has_meta(&"_crisp_popup_bound"):
				continue
			child.mouse_filter = Control.MOUSE_FILTER_PASS
		if not child is BaseButton and child.get_child_count() > 0:
			allow_touch_scroll(child)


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
# 背景：多数按钮已由 ThemeFactory.eff_btn_height / 各 style_* 抬到 44px，
# 但仍有大量硬编码小尺寸绕过（开场步骤胶囊 88×28、分页箭头 28×…、写死 custom_minimum_size 的行内按钮）。
# 跳过规则（逐条说明理由）：
#  1) 非 Button 控件（LineEdit / HSlider / ProgressBar / TextureRect …）——本函数只扫 Button 子树，天然不碰；
#  2) CheckBox / OptionButton 等 Button 子类照常处理——它们同样是触屏点击目标；
#  3) 带 NO_TOUCH_ENLARGE_META 的按钮或祖先容器——调用方显式声明「这是紧凑控件，
#     由各自的响应式布局设置尺寸」（如引导卡、地图筛选条）。
# 宽度说明：custom_minimum_size.x == 0 表示「宽度由容器填充决定」，不参与热区下限，
#     否则会把双列网格 / 窄屏单列的可用宽度挤掉；只有写死了窄宽度（>0 且 < min_px）的按钮才加宽。
static func _collect_ui_buttons(node: Node, out: Array[Button]) -> void:
	if node is SubViewport or node is SubViewportContainer:
		return
	if node is Button:
		out.append(node as Button)
	for ch in node.get_children():
		_collect_ui_buttons(ch, out)


static func enforce_touch_targets(root: Node, min_px: float = 44.0) -> int:
	if root == null or not ThemeFactory.touch_mode_active:
		return 0
	var touched: int = 0
	var btns: Array[Button] = []
	_collect_ui_buttons(root, btns)
	for btn in btns:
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
		btn.set_meta(&"_pre_touch_minimum", cur)
		btn.custom_minimum_size = Vector2(new_w, new_h)
		touched += 1
	return touched


static func restore_touch_targets(root: Node) -> void:
	var buttons: Array[Button] = []
	_collect_ui_buttons(root, buttons)
	for btn in buttons:
		if btn.has_meta(&"_pre_touch_minimum"):
			btn.custom_minimum_size = btn.get_meta(&"_pre_touch_minimum")
			btn.remove_meta(&"_pre_touch_minimum")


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
	# v3.2 现代冷瓷卡片：1px 细冷线 + 柔和冷色投影 + 左侧 4px 语义脊条
	var pc: PanelContainer = PanelContainer.new()
	var has_acc: bool = accent_left.a > 0.01 and accent_left.s > 0.15
	var sb: StyleBoxFlat = ThemeFactory.make_box(bg, ThemeFactory.COL_CARD_BORDER, 10, 1, 15, 11, 4)
	sb.border_width_bottom = 1
	sb.shadow_color = Color(0.051, 0.090, 0.161, 0.09)
	pc.add_theme_stylebox_override("panel", sb)
	if has_acc:
		pc.draw.connect(func() -> void:
			pc.draw_rect(Rect2(1.5, 5.0, 4.0, maxf(0.0, pc.size.y - 10.0)), accent_left, true)
		)
	return pc


static func make_dark_pine_header_bar(title_txt: String, icon_name: String = "", right_txt: String = "", title_size: int = ThemeFactory.FONT_CARD_TITLE) -> PanelContainer:
	# Opt1 统一浅瓷白分区抬头条（浅灰蓝瓷底 + 建筑钢蓝左竖条 + 深墨粗体，彻底清除旧版黑蓝横块）
	var bar: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = ThemeFactory.COL_SURFACE_ALT
	sb.border_color = ThemeFactory.COL_CARD_BORDER
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_width_left = 3
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 11
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	bar.add_theme_stylebox_override("panel", sb)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	bar.add_child(hb)
	if not icon_name.is_empty():
		hb.add_child(make_icon_badge(icon_name, 18))
	var tl: Label = make_label(title_txt, title_size, ThemeFactory.COL_TEXT, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(tl)
	if not right_txt.is_empty():
		hb.add_child(make_label(right_txt, 12, ThemeFactory.COL_AGENCY_DARK, true))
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


static func cancel_slide_in(slide_host: Control) -> void:
	if slide_host == null or not is_instance_valid(slide_host):
		return
	if slide_host.has_meta("_open_y_tw"):
		var prev_ytw: Variant = slide_host.get_meta("_open_y_tw")
		if prev_ytw is Tween and (prev_ytw as Tween).is_valid():
			(prev_ytw as Tween).kill()
		slide_host.remove_meta("_open_y_tw")
		slide_host.position.y = float(slide_host.get_meta("_open_base_y", slide_host.position.y))
		slide_host.remove_meta("_open_base_y")


static func animate_fade_in(ctrl: Control, slide_host: Control = null) -> void:
	if ctrl.has_meta("_fade_tw"):
		var prev_tw: Variant = ctrl.get_meta("_fade_tw")
		if prev_tw is Tween and (prev_tw as Tween).is_valid():
			(prev_tw as Tween).kill()
	cancel_slide_in(slide_host)
	ctrl.modulate.a = 0.0
	var ref_sz: Vector2 = ctrl.custom_minimum_size if (ctrl.custom_minimum_size.x >= 100.0 and ctrl.custom_minimum_size.y >= 100.0) else ctrl.size
	ctrl.pivot_offset = ref_sz * 0.5
	# 触控弹窗只淡入。首帧即可点击，按钮不会在按下与松开之间移动。
	var keep_position := slide_host != null and ThemeFactory.touch_mode_active
	ctrl.scale = Vector2.ONE if keep_position else Vector2.ONE * GameFeelConfig.MODAL_START_SCALE
	var tw: Tween = ctrl.create_tween().set_parallel(true)
	ctrl.set_meta("_fade_tw", tw)
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	if not keep_position:
		tw.tween_property(ctrl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	if not keep_position and is_instance_valid(slide_host) and DisplayServer.get_name() != "headless":
		var base_y := slide_host.position.y
		slide_host.set_meta("_open_base_y", base_y)
		slide_host.position.y = base_y + 12.0
		var ytw: Tween = slide_host.create_tween()
		slide_host.set_meta("_open_y_tw", ytw)
		ytw.tween_property(slide_host, "position:y", base_y, 0.18).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)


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
		var pad_b: float = 24.0
		var plot_w: float = maxf(120.0, size.x - pad_l - pad_r)
		var plot_h: float = maxf(64.0, size.y - pad_t - pad_b)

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
		for g in range(4):
			var frac: float = float(g) / 3.0
			var val: float = min_v + span * frac
			var gy: float = pad_t + plot_h * (1.0 - frac)
			draw_line(Vector2(pad_l, gy), Vector2(pad_l + plot_w, gy), ThemeFactory.COL_BORDER_LIGHT, 1.0)
			if not (min_v < 0.0 and absf(gy - zero_y) < 15.0):
				draw_string(font, Vector2(6, gy + 4), ThemeFactory.fmt_compact_money(int(round(val))), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_TEXT_SUB)

		# 醒目 ¥0 零基线（特别是存在负净变动时）
		if min_v < 0.0:
			draw_dashed_line(Vector2(pad_l, zero_y), Vector2(pad_l + plot_w, zero_y), ThemeFactory.COL_BORDER, 1.4, 5.0)
			draw_string(font, Vector2(pad_l - 22, zero_y + 4), "¥0", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_TEXT_SUB)

		# 顶部图例
		draw_rect(Rect2(pad_l, 8, 10, 10), ThemeFactory.COL_GREEN, true)
		draw_string(font, Vector2(pad_l + 15, 17), "月度营收", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT_SUB)
		draw_rect(Rect2(pad_l + 82, 8, 10, 10), Color("#F87171"), true)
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
			var exp_val: float = float(int(rec.get("fixed_cost", 0)))
			var exp_y: float = pad_t + plot_h * ((max_v - exp_val) / span)
			var net_v: float = float(int(rec.get("month_cash_delta", rec.get("net_delta", 0))))
			var net_y: float = clampf(pad_t + plot_h * ((max_v - net_v) / span), pad_t + 4.0, pad_t + plot_h - 6.0)

			draw_rect(Rect2(cx - bar_w - 2.0, rev_y, bar_w, maxf(2.0, zero_y - rev_y)), ThemeFactory.COL_GREEN, true)
			if exp_val > 0.0:
				var exp_h: float = maxf(3.0, zero_y - exp_y)
				draw_rect(Rect2(cx + 2.0, zero_y - exp_h, bar_w, exp_h), ThemeFactory.COL_RED.lightened(0.24), true)
			line_pts.append(Vector2(cx, net_y))
			line_neg.append(net_v < 0.0)

			var raw_d: String = String(rec.get("date", ""))
			var dstr: String = raw_d.right(3)
			if raw_d.contains("年"):
				var yp_c: PackedStringArray = raw_d.split("年", false, 1)
				if yp_c.size() == 2:
					dstr = "%s.%s" % [yp_c[0].right(2), yp_c[1].replace("月", "")]
			var dw_c: float = font.get_string_size(dstr, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(font, Vector2(cx - dw_c * 0.5, size.y - 7.0), dstr, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT_SUB)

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
					var lbl_y: float = maxf(26.0, (minf(rev_yl, net_yl) - 9.0) if near_dot else (rev_yl - 7.0))
					draw_string(font, Vector2(lbl_x, lbl_y), rev_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeFactory.COL_GREEN_DARK)
				if n <= 3:
					var net_i: int = int(rec_l.get("month_cash_delta", rec_l.get("net_delta", 0)))
					var net_s: String = ("+" + ThemeFactory.fmt_compact_money(net_i)) if net_i > 0 else ThemeFactory.fmt_compact_money(net_i)
					var nw_s: float = font.get_string_size(net_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
					var pt_n: Vector2 = line_pts[i_lbl]
					var nx_l: float = minf(pt_n.x + 7.0, size.x - pad_r - nw_s)
					var ny_l: float = clampf(pt_n.y + 3.5, pad_t + 10.0, size.y - 22.0)
					var ncol_l: Color = ThemeFactory.COL_RED_DARK if net_i < 0 else ThemeFactory.COL_PRIMARY
					draw_string(font, Vector2(nx_l, ny_l), net_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ncol_l)


# 友商外交关系阶梯光谱条（敌对 -60 ← 中立 0 → 战略盟友 +40）
class RelationSpectrumBar extends Control:
	var relation: int = 0
	var _bg_box: StyleBoxFlat = null

	func _init(rel_v: int = 0) -> void:
		relation = clampi(rel_v, -60, 60)
		_bg_box = ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, Color(0, 0, 0, 0), 4, 0, 0, 0)
		custom_minimum_size = Vector2(0, 38)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var cjk_f: Font = ThemeFactory.get_cjk_font()
		var bold_f: Font = ThemeFactory.get_bold_font()
		var bw: float = maxf(120.0, size.x)
		var by: float = 16.0
		var bh: float = 7.0
		# 柔和区间底色（低饱和不抢占真实关系进度条）
		draw_style_box(_bg_box, Rect2(0, by, bw, bh))
		draw_rect(Rect2(0, by, bw * 0.45, bh), Color(0.86, 0.15, 0.15, 0.14), true)
		draw_rect(Rect2(bw * 0.55, by, bw * 0.45, bh), Color(0.06, 0.72, 0.50, 0.14), true)
		# 中立 0、专利 +10、联促 +20 与盟友 +40 精准门槛刻度
		var x_zero: float = bw * 0.5
		var x_pat: float = bw * (70.0 / 120.0)
		var x_pro: float = bw * (80.0 / 120.0)
		var x_ally: float = bw * (100.0 / 120.0)
		draw_line(Vector2(x_zero, by - 3), Vector2(x_zero, by + bh + 3), ThemeFactory.COL_MUTED, 1.5)
		draw_line(Vector2(x_pat, by - 3), Vector2(x_pat, by + bh + 2), ThemeFactory.COL_PURPLE, 1.4)
		draw_line(Vector2(x_pro, by - 3), Vector2(x_pro, by + bh + 2), ThemeFactory.COL_PRIMARY, 1.4)
		draw_line(Vector2(x_ally, by - 3), Vector2(x_ally, by + bh + 3), ThemeFactory.COL_GOLD, 1.8)
		# 上排单独标注 +10专利 · +20联促，彻底避免与下排「中立 / 盟友」碰撞重叠
		var mid_txt: String = "+10专利 · +20联促"
		var mwp: float = cjk_f.get_string_size(mid_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var px_lbl: float = clampf((x_pat + x_pro) * 0.5 - mwp * 0.5, x_zero + 4.0, maxf(x_zero + 4.0, bw - mwp))
		draw_string(cjk_f, Vector2(px_lbl, 10), mid_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_TEXT_SUB)
		# 当前关系进度条与指示点（0 时仅画居中圆点，不产生偏移色带）
		var frac: float = clampf(float(relation + 60) / 120.0, 0.03, 0.97)
		var mx: float = bw * frac
		var mcol: Color = ThemeFactory.COL_GREEN_DARK if relation >= 10 else (ThemeFactory.COL_RED_DARK if relation <= -10 else ThemeFactory.COL_MUTED)
		if relation > 0:
			draw_rect(Rect2(x_zero, by, mx - x_zero, bh), mcol, true)
		elif relation < 0:
			draw_rect(Rect2(mx, by, x_zero - mx, bh), mcol, true)
		draw_circle(Vector2(mx, by + bh * 0.5), 5.0, mcol)
		draw_circle(Vector2(mx, by + bh * 0.5), 2.0, Color.WHITE)
		# 下排保留三处主锚点刻度：左敌对 / 中零点 / 右盟友
		draw_string(cjk_f, Vector2(0, 35), "敌对 (−60)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_RED_DARK)
		var mw0: float = cjk_f.get_string_size("中立 (0)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(cjk_f, Vector2(x_zero - mw0 * 0.5, 35), "中立 (0)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_MUTED)
		var mwa: float = bold_f.get_string_size("盟友 (+40★)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(bold_f, Vector2(maxf(x_zero + mw0 * 0.5 + 10.0, bw - mwa), 35), "盟友 (+40★)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_GOLD_DARK)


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
	var _show_max: bool
	var label_text: String = ""
	var val: int = 0
	var max_val: int = 100
	var milestone_val: int = 80
	var milestone_tag: String = "★80合伙人"
	var bar_col: Color = ThemeFactory.COL_PRIMARY
	var _track_sb: StyleBoxFlat = null
	var _fill_sb: StyleBoxFlat = null

	func _init(p_label: String, p_val: int, p_max: int, p_ms: int, p_tag: String, p_col: Color, show_max := false) -> void:
		_show_max = show_max
		label_text = p_label
		val = clampi(p_val, 0, p_max)
		max_val = maxi(1, p_max)
		milestone_val = clampi(p_ms, 1, max_val)
		milestone_tag = p_tag
		bar_col = p_col
		_track_sb = ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, Color(0, 0, 0, 0), 5, 0, 0, 0)
		_fill_sb = ThemeFactory.make_box(bar_col, Color(0, 0, 0, 0), 5, 0, 0, 0)
		custom_minimum_size = Vector2(0, 30 if _show_max else 28)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var cjk_f: Font = ThemeFactory.get_cjk_font()
		var bold_f: Font = ThemeFactory.get_bold_font()
		var lw: float = 72.0
		var rw: float = 52.0 if _show_max else 44.0
		var bx: float = lw
		var bw: float = maxf(60.0, size.x - lw - rw)
		var by: float = 17.5 if _show_max else 16.5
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
		draw_string(bold_f, Vector2(tx, by - 7.0), milestone_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, mcol)
		var vs := "%d/%d" % [val, max_val if _show_max else milestone_val]
		if reached and not _show_max:
			vs = ("%d!" if is_warn else "%d★") % val
		var vw: float = bold_f.get_string_size(vs, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(bold_f, Vector2(size.x - vw, by + 8), vs, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, bar_col.darkened(0.1))


# 生产工厂月产能实时监控条（带内嵌文字与 OEM 悬停产能预演色段）
class FactoryCapacityBar extends Control:
	var used_units: int = 0
	var reserved_units: int = 0
	var total_units: int = 480
	var preview_units: int = 0
	var _track_sb: StyleBoxFlat = null
	var _used_sb: StyleBoxFlat = null
	var _res_sb: StyleBoxFlat = null
	var _prev_sb: StyleBoxFlat = null

	func _init(p_used: int, p_total: int, p_reserved: int = 0) -> void:
		used_units = maxi(0, p_used)
		reserved_units = maxi(0, p_reserved)
		total_units = maxi(1, p_total)
		_track_sb = ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 8, 1, 0, 0)
		_used_sb = ThemeFactory.make_box(ThemeFactory.COL_AGENCY, Color(0, 0, 0, 0), 7, 0, 0, 0)
		_res_sb = ThemeFactory.make_box(ThemeFactory.COL_ODM_ACCENT, Color(0, 0, 0, 0), 7, 0, 0, 0)
		_prev_sb = ThemeFactory.make_box(Color(0.961, 0.620, 0.043, 0.45), ThemeFactory.COL_GOLD, 7, 1, 0, 0)
		custom_minimum_size = Vector2(0, 26)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func set_preview_units(p_units: int) -> void:
		preview_units = maxi(0, p_units)
		queue_redraw()

	func _draw() -> void:
		var bold_f: Font = ThemeFactory.get_bold_font()
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		draw_style_box(_track_sb, rect)
		var occupied: int = mini(total_units, used_units + reserved_units)
		# 4 段 25% 工业刻度线（仅在已有排产、ODM 预留或预演占位时显示于底缘）
		if occupied > 0 or preview_units > 0:
			for qi in range(1, 4):
				var qx: float = size.x * (float(qi) * 0.25)
				draw_line(Vector2(qx, size.y - 6.0), Vector2(qx, size.y - 2.0), Color(0.05, 0.58, 0.53, 0.22), 1.0)
		var used_w: float = size.x * clampf(float(used_units) / float(total_units), 0.0, 1.0)
		if used_w > 2.0:
			draw_style_box(_used_sb, Rect2(1.0, 1.0, maxf(6.0, used_w - 2.0), size.y - 2.0))
		var res_u: int = mini(reserved_units, maxi(0, total_units - used_units))
		var res_w: float = size.x * clampf(float(res_u) / float(total_units), 0.0, 1.0)
		if res_w > 2.0:
			draw_style_box(_res_sb, Rect2(used_w + 1.0, 1.0, maxf(6.0, res_w - 2.0), size.y - 2.0))
		var occ_w: float = used_w + res_w
		if preview_units > 0:
			var avail_u: int = maxi(0, total_units - occupied)
			var prev_u: int = mini(preview_units, avail_u)
			if prev_u > 0:
				var pw: float = size.x * clampf(float(prev_u) / float(total_units), 0.0, 1.0)
				draw_style_box(_prev_sb, Rect2(occ_w + 1.0, 2.0, maxf(4.0, pw - 2.0), size.y - 4.0))
		var free_u: int = maxi(0, total_units - occupied)
		var txt: String = ""
		if preview_units > 0:
			var after_u: int = free_u - preview_units
			txt = "预演接单占用 %d 台 · 接单后剩余 %d / %d 台" % [preview_units, maxi(0, after_u), total_units] if after_u >= 0 else "产能不足（需 %d 台 · 仅剩 %d 台）" % [preview_units, free_u]
		elif occupied == 0:
			txt = "本月空闲产能 %d / %d 台 · 产线就绪随时可接单" % [free_u, total_units]
		elif reserved_units > 0:
			txt = "已排产 %d · ODM预留 %d · 空闲 %d / %d 台" % [used_units, reserved_units, free_u, total_units]
		else:
			txt = "已排产 %d / %d 台（利用率 %d%%）· 剩余空闲 %d 台" % [used_units, total_units, int(round(float(used_units) * 100.0 / float(total_units))), free_u]
		var tw: float = bold_f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var tcol: Color = Color.WHITE if (occ_w > size.x * 0.56) else ThemeFactory.COL_BRAND_NAVY
		draw_string(bold_f, Vector2((size.x - tw) * 0.5, size.y * 0.5 + 4.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tcol)


# ==============================================================================
# PC 策略大亨级护眼暖石游戏台原语（磨砂暖沙底盘 + 哑光古铜顶棱 + 内嵌凹槽仪表 + 实体 3D 浮雕键帽）
# 保留原生游戏器物质感，彻底消除暗绿黑底与高饱和荧光色块造成的视觉疲劳
# ==============================================================================
static func make_recessed_bay(
	bg: Color = ThemeFactory.COL_BAY_BG,
	border: Color = ThemeFactory.COL_BAY_BORDER,
	pad_x: int = 10,
	pad_y: int = 6
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = ThemeFactory.make_box(bg, border, 7, 1, pad_x, pad_y, 0)
	sb.border_width_top = 2
	sb.border_width_bottom = 1
	return sb


static func style_console_key(btn: Button, active: bool = false, accent: Color = ThemeFactory.COL_GOLD, compact: bool = true) -> void:
	# v3.0 Opt1 立体瓷白/语义键帽（纯白瓷面 + 清晰蓝灰底棱；激活态切现代六色高对比实色）
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	btn.add_theme_font_size_override("font_size", 11 if compact else 12)
	var px: int = 9 if compact else 12
	var py: int = 3 if compact else 5
	if active:
		var act_bg: Color = ThemeFactory.COL_GOLD if (accent == ThemeFactory.COL_GOLD or accent == ThemeFactory.COL_AMBER) else accent
		var sb_a: StyleBoxFlat = ThemeFactory.make_box(act_bg, act_bg.darkened(0.24), 8, 1, px, py, 2)
		sb_a.border_width_top = 1
		sb_a.border_width_bottom = 1
		sb_a.shadow_color = ThemeFactory.COL_SHADOW
		var sb_ah: StyleBoxFlat = ThemeFactory.make_box(act_bg.lightened(0.06), act_bg.darkened(0.20), 8, 1, px, py, 2)
		sb_ah.border_width_bottom = 1
		var sb_ap: StyleBoxFlat = ThemeFactory.make_box(act_bg.darkened(0.10), act_bg.darkened(0.28), 8, 1, px, py, 0)
		sb_ap.border_width_bottom = 1
		btn.add_theme_stylebox_override("normal", sb_a)
		btn.add_theme_stylebox_override("hover", sb_ah)
		btn.add_theme_stylebox_override("pressed", sb_ap)
		var fg_a: Color = ThemeFactory.COL_BRAND_NAVY if act_bg.get_luminance() > 0.56 else Color.WHITE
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
		var bd_n: Color = ThemeFactory.COL_DANGER_BORDER if is_danger else (ThemeFactory.COL_WARNING_BORDER if is_amber else (ThemeFactory.COL_AGENCY_BORDER if is_agency else (ThemeFactory.COL_POSITIVE_BORDER if is_green else ThemeFactory.COL_CARD_BORDER)))
		var bg_n: Color = ThemeFactory.COL_RED_SOFT if is_danger else (ThemeFactory.COL_AMBER_SOFT if is_amber else (ThemeFactory.COL_AGENCY_SOFT if is_agency else (ThemeFactory.COL_GREEN_SOFT if is_green else ThemeFactory.COL_SURFACE_RAISED)))
		var bg_h: Color = bg_n.darkened(0.05) if bg_n != ThemeFactory.COL_SURFACE_RAISED else ThemeFactory.COL_SURFACE_HOVER
		var fg_n: Color = ThemeFactory.COL_RED_DARK if is_danger else (ThemeFactory.COL_AMBER_HOVER if is_amber else (ThemeFactory.COL_AGENCY_DARK if is_agency else (ThemeFactory.COL_GREEN_DARK if is_green else ThemeFactory.COL_BRAND_NAVY)))
		var sb_n: StyleBoxFlat = ThemeFactory.make_box(bg_n, bd_n, 8, 1, px, py, 1)
		sb_n.border_width_bottom = 1
		sb_n.shadow_color = Color(0.051, 0.090, 0.161, 0.08)
		var sb_h: StyleBoxFlat = ThemeFactory.make_box(bg_h, bd_n.darkened(0.14), 8, 1, px, py, 2)
		sb_h.border_width_bottom = 1
		var sb_p: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER, 8, 1, px, py, 0)
		sb_p.border_width_bottom = 1
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_p)
		btn.add_theme_stylebox_override("disabled", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_BORDER_LIGHT, 8, 1, px, py, 0))
		btn.add_theme_color_override("font_color", fg_n)
		btn.add_theme_color_override("font_hover_color", fg_n.darkened(0.12))
		btn.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT)
		btn.add_theme_color_override("font_disabled_color", ThemeFactory.COL_MUTED)
		btn.add_theme_color_override("icon_normal_color", Color.WHITE)
		btn.add_theme_color_override("icon_hover_color", Color(1.06, 1.06, 1.06, 1.0))


static func make_console_section_header(title: String, subtitle: String = "", title_size: int = ThemeFactory.FONT_CARD_TITLE) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 9, 1, 12, 7, 0)
	sb.border_width_left = 4
	sb.border_color = ThemeFactory.COL_AGENCY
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


static func add_metric_cells(parent: Container, cells: Array, dividers: bool = true) -> void:
	for i in cells.size():
		if dividers and i > 0:
			parent.add_child(make_v_divider(ThemeFactory.COL_BORDER_LIGHT, 20))
		var metric: Dictionary = cells[i]
		var cell := HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 5)
		var label := make_label(String(metric.k), 12, ThemeFactory.COL_TEXT_SUB)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.add_child(label)
		var value := make_label(String(metric.v), 13, metric.c, true)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.clip_text = true
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.add_child(value)
		parent.add_child(cell)


static func make_v_divider(col: Color = Color(0.55, 0.50, 0.40, 0.30), h: int = 16) -> ColorRect:
	var cr: ColorRect = ColorRect.new()
	cr.color = col
	cr.custom_minimum_size = Vector2(1, h)
	cr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cr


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
		custom_minimum_size = Vector2(96, 22)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var gap: float = 3.0
		var seg_w: float = maxf(4.0, (size.x - gap * float(total - 1)) / float(total))
		var bar_y: float = 7.0
		var bar_h: float = maxf(9.0, size.y - 8.0)
		for i in range(total):
			var sx: float = float(i) * (seg_w + gap)
			var r: Rect2 = Rect2(sx, bar_y, seg_w, bar_h)
			var on: bool = i < filled
			draw_rect(r, fill_col if on else ThemeFactory.COL_SURFACE_SOFT, true)
			if on:
				draw_rect(Rect2(sx + 1.0, bar_y + 1.0, maxf(1.0, seg_w - 2.0), 2.0), fill_col.lightened(0.24), true)
			draw_rect(r, fill_col.darkened(0.18) if on else ThemeFactory.COL_CARD_BORDER, false, 1.0)
		# 在市场目标权重处绘制古铜基准准星刻度与纵向准星线，直觉提示主流甜点位
		if target_val >= 1 and target_val <= total:
			var tx: float = float(target_val - 1) * (seg_w + gap) + seg_w * 0.5
			draw_line(Vector2(tx, bar_y), Vector2(tx, bar_y + bar_h), Color(ThemeFactory.COL_BRAND_NAVY, 0.32), 1.0)
			var tri: PackedVector2Array = PackedVector2Array([
				Vector2(tx - 4.5, 0.0),
				Vector2(tx + 4.5, 0.0),
				Vector2(tx, 6.0),
			])
			draw_colored_polygon(tri, ThemeFactory.COL_GOLD)
			var outline: PackedVector2Array = PackedVector2Array([tri[0], tri[1], tri[2], tri[0]])
			draw_polyline(outline, Color(ThemeFactory.COL_BRAND_NAVY, 0.55), 1.0, true)


# ==============================================================================
# 原生 PC 大亨级自定义绘制护眼游戏台组件（暖石实体托盘 + 哑光古铜边角卡扣 + 柔和博物馆展台）
# ==============================================================================
class BrassModalShell extends PanelContainer:
	# v3.0 现代磨砂瓷白悬浮工作台外框（16px 大圆角、清透蓝灰微边线与深邃软影，彻底告别复古黄铜铆钉角扣）
	var canvas_col: Color = ThemeFactory.COL_SURFACE
	var _outer_sb: StyleBoxFlat

	func _init(p_canvas: Color = ThemeFactory.COL_SURFACE, pad_x: int = 4, pad_y: int = 4) -> void:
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
		# v3.2 现代 1px 细冷线弹窗外壳 + 柔和冷色投影（彻底移除 4px 拟物厚底边）
		_outer_sb = ThemeFactory.make_box(canvas_col, ThemeFactory.COL_HUD_BORDER, 14, 1, 0, 0, 24)
		_outer_sb.border_width_bottom = 1
		_outer_sb.shadow_color = Color(0.051, 0.090, 0.161, 0.22)
		_outer_sb.shadow_offset = Vector2(0, 8)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 24.0:
			return
		draw_style_box(_outer_sb, Rect2(0, 0, w, h))
		# 顶部 1px 极淡瓷白镜面高光
		draw_line(Vector2(18.0, 1.2), Vector2(w - 18.0, 1.2), Color(1.0, 1.0, 1.0, 0.65), 1.0)


class GameStageFrame extends PanelContainer:
	# v3.0 现代纯净瓷白展台卡片（纯白面板 + 清爽 1.5px 边框 + 顶部 3px 语义色强调线 + 柔和悬浮投影）
	var bg_col: Color = ThemeFactory.COL_SURFACE_RAISED
	var accent_col: Color = ThemeFactory.COL_AGENCY
	var grid_col: Color = Color(0.15, 0.25, 0.42, 0.045)
	var draw_grid: bool = false
	var pad_x: int = 12
	var pad_y: int = 10
	var _outer_sb: StyleBoxFlat

	func _init(
		p_bg: Color = ThemeFactory.COL_SURFACE_RAISED,
		p_accent: Color = ThemeFactory.COL_AGENCY,
		p_grid: Color = Color(0.15, 0.25, 0.42, 0.045),
		p_draw_grid: bool = false,
		p_px: int = 12,
		p_py: int = 10
	) -> void:
		bg_col = ThemeFactory.COL_SURFACE_RAISED if (p_bg == ThemeFactory.COL_SURFACE or p_bg == ThemeFactory.COL_SURFACE_WARM) else p_bg
		accent_col = p_accent
		grid_col = p_grid
		draw_grid = p_draw_grid
		pad_x = p_px
		pad_y = p_py
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.content_margin_left = pad_x + 2
		sb.content_margin_right = pad_x + 2
		sb.content_margin_top = pad_y + 3
		sb.content_margin_bottom = pad_y + 2
		add_theme_stylebox_override("panel", sb)
		var is_neutral: bool = accent_col.s < 0.14
		_outer_sb = ThemeFactory.make_box(bg_col, ThemeFactory.COL_CARD_BORDER, 11, 1, 0, 0, 5)
		_outer_sb.border_width_top = 3 if not is_neutral else 1
		_outer_sb.border_width_bottom = 1
		if not is_neutral:
			_outer_sb.border_color = ThemeFactory.COL_CARD_BORDER
		_outer_sb.shadow_color = ThemeFactory.COL_SHADOW
		_outer_sb.shadow_offset = Vector2(0, 3)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_style_box(_outer_sb, Rect2(0.0, 0.0, w, h))
		if accent_col.s >= 0.14 and w > 32.0:
			draw_line(Vector2(12.0, 1.5), Vector2(w - 12.0, 1.5), accent_col, 3.0)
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
	var accent_col: Color = ThemeFactory.COL_AGENCY
	var badge_txt: String = ""
	var badge_bg: Color = ThemeFactory.COL_AGENCY_SOFT
	var badge_fg: Color = ThemeFactory.COL_AGENCY_DARK
	var dimmed: bool = false
	var _box_sb: StyleBoxFlat
	var _badge_sb: StyleBoxFlat

	func _init(
		category_id: int,
		p_size: int = 76,
		p_accent: Color = ThemeFactory.COL_AGENCY,
		p_badge: String = "",
		p_badge_bg: Color = ThemeFactory.COL_AGENCY_SOFT,
		p_badge_fg: Color = ThemeFactory.COL_AGENCY_DARK,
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
		_box_sb = ThemeFactory.make_box(ThemeFactory.COL_BAY_SOFT, ThemeFactory.COL_CARD_BORDER, 10, 1, 0, 0, 2)
		_box_sb.border_width_top = 1
		_box_sb.border_width_bottom = 1
		_box_sb.shadow_color = Color(0.051, 0.090, 0.161, 0.10)
		if not badge_txt.is_empty():
			_badge_sb = ThemeFactory.make_box(badge_bg, badge_fg.lerp(badge_bg, 0.55), 4, 1, 0, 0)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_style_box(_box_sb, Rect2(Vector2.ZERO, size))
		# Opt1 2.5D 冷瓷展示基座（清爽瓷白顶面 + 冷灰蓝倒角）
		var cx: float = w * 0.5
		var py_top: float = h - 22.0
		var py_mid: float = h - 13.0
		var py_bot: float = h - 6.0
		var rx: float = w * 0.40
		# 展台接地柔影
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, py_mid - 3.0), Vector2(cx + rx + 2.0, py_mid + 3.0),
			Vector2(cx, py_bot + 3.0), Vector2(cx - rx - 2.0, py_mid + 3.0),
		]), Color(0.08, 0.13, 0.22, 0.11))
		# 展台顶面（菱形纯净瓷白台面）
		var top_face: PackedVector2Array = PackedVector2Array([
			Vector2(cx, py_top),
			Vector2(cx + rx, py_mid),
			Vector2(cx, py_bot - 5.0),
			Vector2(cx - rx, py_mid),
		])
		draw_colored_polygon(top_face, ThemeFactory.COL_SURFACE_RAISED)
		# 展台左前受光侧面
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - rx, py_mid), Vector2(cx, py_bot - 5.0),
			Vector2(cx, py_bot + 1.0), Vector2(cx - rx, py_mid + 6.0),
		]), ThemeFactory.COL_SURFACE_ALT)
		# 展台右前背光侧面
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, py_bot - 5.0), Vector2(cx + rx, py_mid),
			Vector2(cx + rx, py_mid + 6.0), Vector2(cx, py_bot + 1.0),
		]), ThemeFactory.COL_CARD_BORDER)
		draw_polyline(PackedVector2Array([Vector2(cx - rx, py_mid), Vector2(cx, py_top), Vector2(cx + rx, py_mid), Vector2(cx, py_bot - 5.0), Vector2(cx - rx, py_mid)]), ThemeFactory.COL_BORDER, 1.0, true)
		# 产品高清彩绘主图（悬浮安放于 2.5D 展台正上方）
		if tex != null:
			var pad: float = 8.0
			var tw: float = w - pad * 2.0
			var th: float = h - pad * 2.0 - 7.0
			var mod_c: Color = Color(0.70, 0.74, 0.80, 0.60) if dimmed else Color.WHITE
			draw_texture_rect(tex, Rect2(pad, maxf(3.0, pad - 4.0), tw, th), false, mod_c)
		# 右下或右上时代钢印/评分角标
		if not badge_txt.is_empty():
			var bf: Font = ThemeFactory.get_bold_font()
			var is_yr_stamp: bool = badge_txt.begins_with("'")
			var tsz: Vector2 = bf.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			if is_yr_stamp:
				draw_string(bf, Vector2(w - tsz.x - 4.0, h - 4.0), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_BRAND_NAVY)
			else:
				var bw: float = tsz.x + 10.0
				var bh: float = 16.0
				var br: Rect2 = Rect2(w - bw - 2.0, 2.0, bw, bh)
				draw_style_box(_badge_sb, br)
				draw_string(bf, Vector2(br.position.x + 5.0, br.position.y + 12.0), badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, badge_fg)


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
		var on_c: Color = ThemeFactory.COL_GOLD if full else ThemeFactory.COL_GREEN
		for i in range(show_n):
			var r: Rect2 = Rect2(float(i) * 10.0, 4.0, 7.5, 10.0)
			draw_rect(r, on_c if i < lit_n else ThemeFactory.COL_SURFACE_SOFT, true)
			draw_rect(r, on_c.darkened(0.18) if i < lit_n else ThemeFactory.COL_CARD_BORDER, false, 1.0)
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
		_track_sb = ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 5, 1, 0, 0)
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
		var btn: Button = Button.new()
		btn.text = disp_txt
		attach_button_juice(btn)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tab_font: Font = ThemeFactory.get_bold_font()
		var tab_fs: int = ThemeFactory.eff_font_size(13)
		btn.add_theme_font_override("font", tab_font)
		btn.add_theme_font_size_override("font_size", tab_fs)
		if not tip_s.is_empty():
			btn.tooltip_text = tip_s
		if unified:
			ThemeFactory.style_segmented_tab(btn, is_act, ThemeFactory.COL_PRIMARY)
		else:
			ThemeFactory.style_pill_tab(btn, is_act, item_acc)
		var icon_tex: Texture2D = ThemeFactory.get_icon(icon_s) if not icon_s.is_empty() else null
		var txt_w: float = tab_font.get_string_size(disp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tab_fs).x
		var icon_extra: float = 22.0 if icon_tex != null else 0.0
		btn.custom_minimum_size = Vector2(ceilf(txt_w + icon_extra + 26.0), ThemeFactory.eff_btn_height(36.0))
		var lbl_normal_col: Color = ThemeFactory.COL_TEXT if is_act else ThemeFactory.COL_TEXT_SUB
		var lbl_hover_col: Color = ThemeFactory.COL_TEXT
		var clear_col: Color = Color(0.0, 0.0, 0.0, 0.0)
		btn.add_theme_color_override("font_color", clear_col)
		btn.add_theme_color_override("font_hover_color", clear_col)
		btn.add_theme_color_override("font_pressed_color", clear_col)
		btn.add_theme_color_override("font_disabled_color", clear_col)
		btn.add_theme_color_override("font_focus_color", clear_col)
		var content_hb: HBoxContainer = HBoxContainer.new()
		content_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		content_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		content_hb.add_theme_constant_override("separation", 6)
		var ic_tr: TextureRect = null
		if icon_tex != null:
			ic_tr = TextureRect.new()
			ic_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic_tr.texture = icon_tex
			ic_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic_tr.custom_minimum_size = Vector2(16, 16)
			ic_tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if not is_act:
				ic_tr.modulate = Color(0.88, 0.88, 0.86, 0.85)
			content_hb.add_child(ic_tr)
		var tab_lbl: Label = make_label(disp_txt, 13, lbl_normal_col, true)
		tab_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content_hb.add_child(tab_lbl)
		btn.add_child(content_hb)
		if not is_act:
			btn.mouse_entered.connect(func() -> void:
				if is_instance_valid(tab_lbl):
					tab_lbl.add_theme_color_override("font_color", lbl_hover_col)
				if ic_tr != null and is_instance_valid(ic_tr):
					ic_tr.modulate = Color.WHITE
			)
			btn.mouse_exited.connect(func() -> void:
				if is_instance_valid(tab_lbl):
					tab_lbl.add_theme_color_override("font_color", lbl_normal_col)
				if ic_tr != null and is_instance_valid(ic_tr):
					ic_tr.modulate = Color(0.88, 0.88, 0.86, 0.85)
			)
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
			# v3.0 Opt1 筛选胶囊激活态：电光蓝/语义浅瓷底 + 2px 清晰语义描边 + 深色粗体字
			var act_c: Color = ThemeFactory.COL_AGENCY if (acc == ThemeFactory.COL_GOLD or acc == ThemeFactory.COL_AMBER) else acc
			var soft_a: Color = act_c.lerp(ThemeFactory.COL_SURFACE, 0.86)
			var fg_a: Color = act_c.darkened(0.28)
			var sb_a: StyleBoxFlat = ThemeFactory.make_box(soft_a, act_c, 14, 2, px, py, 0)
			b.add_theme_stylebox_override("normal", sb_a)
			b.add_theme_stylebox_override("hover", ThemeFactory.make_box(soft_a.darkened(0.03), act_c.darkened(0.10), 14, 2, px, py, 0))
			b.add_theme_stylebox_override("pressed", sb_a)
			b.add_theme_color_override("font_color", fg_a)
			b.add_theme_color_override("font_hover_color", fg_a)
			b.add_theme_color_override("font_pressed_color", fg_a)
		else:
			var is_warn: bool = (acc == ThemeFactory.COL_GOLD or acc == ThemeFactory.COL_AMBER or acc == ThemeFactory.COL_RED)
			var bg_i: Color = ThemeFactory.COL_AMBER_SOFT if is_warn else ThemeFactory.COL_SURFACE
			var bd_i: Color = ThemeFactory.COL_WARNING_BORDER if is_warn else ThemeFactory.COL_CARD_BORDER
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


static func update_scroll_threshold(sc: ScrollContainer) -> void:
	sc.scroll_deadzone = 18 if ThemeFactory.touch_mode_active else 6


static func configure_scroll(sc: ScrollContainer, keep_h_mode: int = ScrollContainer.SCROLL_MODE_DISABLED) -> void:
	if sc == null:
		return
	sc.follow_focus = false
	update_scroll_threshold(sc)
	sc.horizontal_scroll_mode = keep_h_mode as ScrollContainer.ScrollMode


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
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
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
	min_h: float = 32.0,
	show_warn_prefix: bool = true
) -> Button:
	# 对照规范图 #03 05-防误触两步确认 ConfirmActionButton：
	# 常态暖米黄琥珀描边『⚠ 65折清仓』 -> 点击触发朱砂红『确认变现? (3s)』+ 底部白色实时缩减倒计时进度条！
	var b: Button = Button.new()
	var disp_norm: String = normal_text if (not show_warn_prefix or normal_text.begins_with("⚠")) else ("⚠ " + normal_text)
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
		b.draw_rect(Rect2(pad_b, bar_y, bar_w * ratio, 3.0), ThemeFactory.COL_SURFACE, true)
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
			var sb_wn: StyleBoxFlat = ThemeFactory.make_bevel_box(ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_DANGER_BORDER, 7, 1, 11, 5, 1)
			var sb_wh: StyleBoxFlat = ThemeFactory.make_bevel_box(ThemeFactory.COL_RED_SOFT.darkened(0.05), ThemeFactory.COL_RED, 7, 1, 11, 5, 1)
			b.add_theme_stylebox_override("normal", sb_wn)
			b.add_theme_stylebox_override("hover", sb_wh)
			b.add_theme_stylebox_override("pressed", ThemeFactory.make_box(ThemeFactory.COL_RED_SOFT.darkened(0.10), ThemeFactory.COL_RED_DARK, 7, 1, 11, 6, 0))
			b.add_theme_color_override("font_color", ThemeFactory.COL_RED_DARK)
			b.add_theme_color_override("font_hover_color", ThemeFactory.COL_RED_DARK)
			b.add_theme_color_override("font_pressed_color", ThemeFactory.COL_RED_DARK)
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
				var last_sec: Array = [maxi(1, int(ceil(dur)))]
				ctw.tween_method(func(rem_sec: float) -> void:
					if not is_instance_valid(b) or not bool(b.get_meta("_confirm_armed", false)) or int(b.get_meta("_confirm_gen", 0)) != gen:
						return
					b.set_meta("_confirm_ratio", clampf(rem_sec / dur, 0.0, 1.0))
					var cur_sec: int = maxi(1, int(ceil(maxf(0.05, rem_sec))))
					if cur_sec != int(last_sec[0]):
						last_sec[0] = cur_sec
						var pfx: String = "★ " if b.text.begins_with("★ ") else ""
						b.text = "%s%s (%ds)" % [pfx, confirm_text, cur_sec]
					b.queue_redraw()
				, dur, 0.0, dur)
				ctw.tween_callback(func() -> void:
					if is_instance_valid(b) and bool(b.get_meta("_confirm_armed", false)) and int(b.get_meta("_confirm_gen", 0)) == gen:
						# 倒计时自然结束时移除句柄，避免在 Tween 自身回调栈内同步 kill 自己
						b.remove_meta("_confirm_cd_tw")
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
	# v3.0 Opt1 现代深海黑蓝品牌铭牌（流线圆角胶囊 + 电光蓝/鎏金双高光边，告别复古齿轮雕花）
	var title_txt: String = "创业之路"
	var sub_txt: String = "STARTUP ROAD · 1984—2026"
	var _sb_main: StyleBoxFlat = null

	func _init(p_title: String = "创业之路", p_sub: String = "STARTUP ROAD · 1984—2026") -> void:
		title_txt = p_title
		sub_txt = p_sub
		custom_minimum_size = Vector2(218, 50)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sb_main = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_AGENCY, 14, 1, 0, 0, 6)
		_sb_main.border_width_bottom = 1
		_sb_main.shadow_color = ThemeFactory.COL_SHADOW
		_sb_main.shadow_offset = Vector2(0, 3)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_style_box(_sb_main, Rect2(2.0, 1.0, maxf(60.0, w - 4.0), maxf(30.0, h - 2.0)))
		draw_circle(Vector2(18.0, h * 0.5), 3.6, ThemeFactory.COL_GOLD)
		draw_circle(Vector2(w - 18.0, h * 0.5), 3.6, ThemeFactory.COL_GOLD)
		var bf: Font = ThemeFactory.get_bold_font()
		var t_fs: int = 20
		var t_sz: Vector2 = bf.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs)
		var tx: float = (w - t_sz.x) * 0.5
		draw_string(bf, Vector2(tx, 27.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs, ThemeFactory.COL_TEXT)
		var s_fs: int = 9
		var s_sz: Vector2 = bf.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs)
		draw_string(bf, Vector2((w - s_sz.x) * 0.5, h - 8.5), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs, ThemeFactory.COL_GOLD_DARK)


class OrnamentalBannerHeader extends Control:
	# v3.0 Opt1 现代简洁居中标题条（深海黑蓝粗标 + 电光蓝/鎏金现代引导细线）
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
		draw_string(bf, Vector2(tx, cy + 7.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs, ThemeFactory.COL_TEXT)
		var accent_b: Color = ThemeFactory.COL_AGENCY
		accent_b.a = 0.72
		var accent_g: Color = ThemeFactory.COL_GOLD
		accent_g.a = 0.85
		var line_l_end: float = tx - 18.0
		var line_r_beg: float = tx + t_sz.x + 18.0
		var max_len: float = clampf(w * 0.16, 64.0, 180.0)
		if line_l_end - max_len > 8.0:
			draw_line(Vector2(line_l_end - max_len, cy), Vector2(line_l_end, cy), accent_b, 2.0)
			draw_circle(Vector2(line_l_end + 4.0, cy), 3.0, accent_g)
		if line_r_beg + max_len < w - 8.0:
			draw_line(Vector2(line_r_beg, cy), Vector2(line_r_beg + max_len, cy), accent_b, 2.0)
			draw_circle(Vector2(line_r_beg - 4.0, cy), 3.0, accent_g)
		if not subtitle_txt.is_empty():
			var s_fs: int = ThemeFactory.eff_font_size(12)
			var s_sz: Vector2 = rf.get_string_size(subtitle_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs)
			draw_string(rf, Vector2((w - s_sz.x) * 0.5, 43.0), subtitle_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs, ThemeFactory.COL_TEXT_SUB)


class StraddlingBadgeCard extends MarginContainer:
	var pill_text: String = ""
	var pill_bg: Color = ThemeFactory.COL_AGENCY
	var pill_fg: Color = Color.WHITE
	var is_selected: bool = false
	var is_dark_prestige: bool = false
	var border_accent: Color = ThemeFactory.COL_CARD_BORDER
	var show_corner_star: bool = true
	var _sb_outer: StyleBoxFlat = null
	var _sb_inner: StyleBoxFlat = null
	var _sb_pill: StyleBoxFlat = null

	func _init(
		p_pill_text: String,
		p_pill_bg: Color,
		p_pill_fg: Color = Color.WHITE,
		p_border_accent: Color = ThemeFactory.COL_CARD_BORDER,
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
		var fill_c: Color = ThemeFactory.COL_BRAND_NAVY if is_dark_prestige else ThemeFactory.COL_SURFACE_RAISED
		var out_bd: Color = ThemeFactory.COL_GOLD if is_selected else (ThemeFactory.COL_GOLD_LIGHT if is_dark_prestige else ThemeFactory.COL_CARD_BORDER)
		var in_bd: Color = ThemeFactory.COL_GOLD_LIGHT if is_selected else (Color(0.38, 0.65, 0.98, 0.30) if is_dark_prestige else ThemeFactory.COL_BORDER_LIGHT)
		_sb_outer = ThemeFactory.make_box(fill_c, out_bd, 14, 3 if is_selected else 1, 0, 0, 14 if is_selected else 4)
		_sb_outer.shadow_color = Color(0.96, 0.62, 0.04, 0.28) if is_selected else Color(0.06, 0.10, 0.18, 0.10)
		_sb_outer.shadow_offset = Vector2(0, 3)
		_sb_inner = ThemeFactory.make_box(Color(0, 0, 0, 0), in_bd, 11, 1, 0, 0, 0)
		var eff_pbg: Color = ThemeFactory.COL_GOLD if (is_selected and not is_dark_prestige and pill_bg == ThemeFactory.COL_GOLD) else pill_bg
		_sb_pill = ThemeFactory.make_box(eff_pbg, eff_pbg.darkened(0.18), 11, 1, 0, 0, 2)
		_sb_pill.shadow_color = Color(0.06, 0.10, 0.18, 0.16)
		_sb_pill.shadow_offset = Vector2(0, 2)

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
		if _sb_outer == null:
			_rebuild_cached_boxes()
		draw_style_box(_sb_outer, body_rect)
		if is_selected:
			draw_style_box(_sb_inner, Rect2(4.0, body_top + 4.0, maxf(10.0, w - 8.0), maxf(10.0, body_rect.size.y - 8.0)))
		if is_selected and show_corner_star:
			_draw_five_star(Vector2(w - 22.0, body_top + 20.0), 8.2, 3.6, ThemeFactory.COL_GOLD_LIGHT, ThemeFactory.COL_GOLD_DARK)
		if not pill_text.is_empty():
			var bf: Font = ThemeFactory.get_bold_font()
			var p_fs: int = ThemeFactory.eff_font_size(11)
			var t_sz: Vector2 = bf.get_string_size(pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, p_fs)
			var pw: float = clampf(t_sz.x + 24.0, 96.0, maxf(96.0, w - 26.0))
			var ph: float = 22.0
			var px: float = (w - pw) * 0.5
			draw_style_box(_sb_pill, Rect2(px, 0.0, pw, ph))
			var eff_fg: Color = ThemeFactory.COL_BRAND_NAVY if pill_bg.get_luminance() > 0.58 else pill_fg
			draw_string(bf, Vector2((w - t_sz.x) * 0.5, 15.0), pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, p_fs, eff_fg)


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
	ThemeFactory.attach_brass_rivets(panel)


class GoldenRibbonBanner extends Control:
	# v3.0 Opt1 现代深海鎏金庆典横幅
	var text_str: String = ""
	var compact: bool = false
	var _sb_main: StyleBoxFlat = null

	func _init(p_text: String, p_compact: bool = false) -> void:
		text_str = p_text
		compact = p_compact
		custom_minimum_size = Vector2(0, 34 if p_compact else 42)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sb_main = ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 10, 1, 0, 0, 2)
		_sb_main.shadow_color = Color(0.08, 0.13, 0.22, 0.08)

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var w: float = size.x
		var h: float = size.y
		var fs: int = ThemeFactory.eff_font_size(13 if compact else 15)
		var max_rw: float = maxf(220.0, w - 16.0)
		var tsz: Vector2 = bf.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		while fs > 11 and tsz.x > max_rw - 36.0:
			fs -= 1
			tsz = bf.get_string_size(text_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var rw: float = clampf(tsz.x + 36.0, 220.0, max_rw)
		var rh: float = h - 4.0
		var rx: float = (w - rw) * 0.5
		var ry: float = 2.0
		draw_style_box(_sb_main, Rect2(rx, ry, rw, rh))
		var avail_w: float = maxf(40.0, rw - 24.0)
		var disp_s: String = text_str
		while disp_s.length() > 4 and bf.get_string_size(disp_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail_w:
			disp_s = disp_s.left(disp_s.length() - 2) + "…"
		var ty: float = ry + rh * 0.5 + float(fs) * 0.36
		draw_string(bf, Vector2(rx + 12.0, ty), disp_s, HORIZONTAL_ALIGNMENT_CENTER, avail_w, fs, ThemeFactory.COL_GOLD_DARK)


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
		_sb_ribbon = ThemeFactory.make_box(ThemeFactory.COL_GOLD, ThemeFactory.COL_GOLD.darkened(0.18), 6, 1, 0, 0, 2)
		_sb_trait = ThemeFactory.make_box(ThemeFactory.COL_HUD_BG, ThemeFactory.COL_AGENCY, 6, 1, 0, 0, 2)

	func _draw_laurel_side(cx: float, cy: float, r: float, side: float) -> void:
		for i in range(7):
			var t: float = float(i) / 6.0
			var ang: float = lerpf(PI * 0.72, PI * 0.20, t)
			var px: float = cx + side * sin(ang) * (r + 11.0)
			var py: float = cy + cos(ang) * (r + 6.0) - 4.0
			var leaf_ang: float = side * (-0.55 + t * 0.85)
			draw_set_transform(Vector2(px, py), leaf_ang, Vector2(1.0, 0.48))
			draw_circle(Vector2.ZERO, 9.5, ThemeFactory.COL_GOLD)
			draw_circle(Vector2(-1.0, -1.0), 6.5, ThemeFactory.COL_GOLD.lightened(0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var w: float = size.x
		var h: float = size.y
		var cx: float = w * 0.5
		var cy: float = 76.0
		# Opt1 鎏金×电光蓝现代背光柔晕
		draw_circle(Vector2(cx, cy), 68.0, Color(0.145, 0.388, 0.922, 0.10))
		draw_circle(Vector2(cx, cy), 54.0, Color(0.961, 0.620, 0.043, 0.16))
		# 左右鎏金枝叶
		_draw_laurel_side(cx, cy, 48.0, -1.0)
		_draw_laurel_side(cx, cy, 48.0, 1.0)
		# v3.0 Opt1 午夜深蓝×鎏金现代几何盾徽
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
		draw_colored_polygon(shield_outer, ThemeFactory.COL_GOLD)
		var so_c: PackedVector2Array = shield_outer.duplicate()
		so_c.append(shield_outer[0])
		draw_polyline(so_c, ThemeFactory.COL_HUD_BG, 2.0, true)
		var shield_in: PackedVector2Array = PackedVector2Array([
			Vector2(sx + 14.0, sy + 5.0),
			Vector2(sx + sh_w - 14.0, sy + 5.0),
			Vector2(sx + sh_w - 5.0, sy + 15.0),
			Vector2(sx + sh_w - 9.0, sy + sh_h * 0.60),
			Vector2(cx, sy + sh_h - 6.0),
			Vector2(sx + 9.0, sy + sh_h * 0.60),
			Vector2(sx + 5.0, sy + 15.0),
		])
		draw_colored_polygon(shield_in, ThemeFactory.COL_HUD_BG)
		var si_c: PackedVector2Array = shield_in.duplicate()
		si_c.append(shield_in[0])
		draw_polyline(si_c, ThemeFactory.COL_GOLD.lightened(0.22), 1.2, true)
		# 大字号核心评分与等级
		var v_fs: int = 26 if main_val.length() <= 4 else 21
		var v_sz: Vector2 = bf.get_string_size(main_val, HORIZONTAL_ALIGNMENT_LEFT, -1, v_fs)
		draw_string(bf, Vector2(cx - v_sz.x * 0.5, sy + 44.0), main_val, HORIZONTAL_ALIGNMENT_LEFT, -1, v_fs, ThemeFactory.COL_GOLD_DARK)
		var t_fs: int = 12
		var t_sz: Vector2 = bf.get_string_size(tier_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs)
		draw_string(bf, Vector2(cx - t_sz.x * 0.5, sy + 64.0), tier_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs, ThemeFactory.COL_HUD_TEXT)
		# 中腰产品名横幅
		if not ribbon_txt.is_empty():
			var r_str: String = ribbon_txt.left(11) + ("…" if ribbon_txt.length() > 11 else "")
			var r_sz: Vector2 = bf.get_string_size(r_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var rbw: float = clampf(r_sz.x + 22.0, 112.0, w - 12.0)
			var rbr: Rect2 = Rect2(cx - rbw * 0.5, sy + 74.0, rbw, 22.0)
			draw_style_box(_sb_ribbon, rbr)
			draw_string(bf, Vector2(cx - r_sz.x * 0.5, rbr.position.y + 15.5), r_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_BRAND_NAVY)
		# 底部特质铭带
		if not trait_txt.is_empty():
			var tr_sz: Vector2 = bf.get_string_size(trait_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var tbw: float = clampf(tr_sz.x + 24.0, 128.0, w - 6.0)
			var tbr: Rect2 = Rect2(cx - tbw * 0.5, h - 28.0, tbw, 24.0)
			draw_style_box(_sb_trait, tbr)
			draw_string(bf, Vector2(cx - tr_sz.x * 0.5, tbr.position.y + 16.5), trait_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_HUD_TEXT)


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
		# 3 层现代电光蓝五边形刻度网
		for lv in [0.35, 0.68, 1.0]:
			var ring: PackedVector2Array = PackedVector2Array()
			for i in range(n):
				var ang: float = -PI * 0.5 + float(i) * TAU / float(n)
				ring.append(c + Vector2(cos(ang), sin(ang)) * (max_r * float(lv)))
			if lv >= 0.99:
				draw_colored_polygon(ring, Color(0.145, 0.388, 0.922, 0.08))
			ring.append(ring[0])
			draw_polyline(ring, Color(0.145, 0.388, 0.922, 0.25 if lv < 0.99 else 0.52), 1.1, true)
		# 轴线与文字标签
		var poly: PackedVector2Array = PackedVector2Array()
		for i in range(n):
			var ang: float = -PI * 0.5 + float(i) * TAU / float(n)
			var dir: Vector2 = Vector2(cos(ang), sin(ang))
			draw_line(c, c + dir * max_r, Color(0.145, 0.388, 0.922, 0.24), 1.0)
			var ratio: float = clampf(float(scores[i]) / 100.0, 0.18, 1.0)
			poly.append(c + dir * (max_r * ratio))
			var lbl: String = String(axes[i])
			var lsz: Vector2 = bf.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var lpos: Vector2 = c + dir * (max_r + 18.0) - Vector2(lsz.x * 0.5, -4.0)
			draw_string(bf, lpos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT)
		# 电光蓝 + 鎏金半透明能力多边形
		draw_colored_polygon(poly, Color(0.145, 0.388, 0.922, 0.24))
		var closed_p: PackedVector2Array = poly.duplicate()
		closed_p.append(poly[0])
		draw_polyline(closed_p, ThemeFactory.COL_AGENCY, 2.2, true)
		for pt in poly:
			draw_circle(pt, 3.8, ThemeFactory.COL_GOLD)
			draw_circle(pt, 1.7, Color.WHITE)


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
		_stage_sb = ThemeFactory.make_box(ThemeFactory.COL_MODAL_CANVAS, ThemeFactory.COL_CARD_BORDER, 12, 1, 0, 0, 2)
		var zbg: Color = ThemeFactory.COL_GOLD if is_vacant else ThemeFactory.COL_AGENCY
		_zone_sb = ThemeFactory.make_box(zbg, zbg.darkened(0.2), 8, 1, 0, 0)
		_star_sb = ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 8, 1, 0, 0)

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var w: float = size.x
		var h: float = size.y
		draw_style_box(_stage_sb, Rect2(Vector2.ZERO, size))
		# 现代浅蓝灰棚拍微缩地垫投影
		var cx: float = w * 0.5
		var cy: float = h * 0.78
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, cy - 24.0),
			Vector2(cx + 76.0, cy),
			Vector2(cx, cy + 24.0),
			Vector2(cx - 76.0, cy),
		]), Color(0.145, 0.388, 0.922, 0.08))
		if bldg_tex != null:
			var max_h: float = h - 22.0
			var tw: float = float(maxi(1, bldg_tex.get_width()))
			var th: float = float(maxi(1, bldg_tex.get_height()))
			var sc: float = minf((w - 36.0) / tw, max_h / th)
			var dw: float = tw * sc
			var dh: float = th * sc
			var mod_c: Color = Color(0.92, 0.94, 0.98, 0.88) if is_vacant else Color.WHITE
			draw_texture_rect(bldg_tex, Rect2((w - dw) * 0.5, (h - dh) * 0.5 + 2.0, dw, dh), false, mod_c)
		if not zone_txt.is_empty():
			var zsz: Vector2 = bf.get_string_size(zone_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			draw_style_box(_zone_sb, Rect2(10.0, 9.0, zsz.x + 16.0, 21.0))
			draw_string(bf, Vector2(18.0, 24.0), zone_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_BRAND_NAVY if is_vacant else Color.WHITE)
		if not star_txt.is_empty():
			var ssz: Vector2 = bf.get_string_size(star_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var sx: float = w - ssz.x - 24.0
			draw_style_box(_star_sb, Rect2(sx, 9.0, ssz.x + 14.0, 21.0))
			draw_string(bf, Vector2(sx + 7.0, 24.0), star_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_AMBER_HOVER)


class SpeechQuoteBox extends MarginContainer:
	var quote_col: Color = ThemeFactory.COL_AGENCY
	var _sb_q: StyleBoxFlat = null

	func _init(text_str: String, p_accent: Color = ThemeFactory.COL_AGENCY) -> void:
		quote_col = p_accent
		_sb_q = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 12, 2, 0, 0, 3)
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
		var w: float = size.x
		var h: float = size.y
		var bx: float = 10.0
		var bw: float = maxf(40.0, w - bx)
		draw_style_box(_sb_q, Rect2(bx, 2.0, bw, maxf(24.0, h - 4.0)))
		# 左侧指向说话人的现代瓷白尖角 <
		var ty: float = clampf(h * 0.46, 16.0, maxf(18.0, h - 16.0))
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx + 1.5, ty - 7.5),
			Vector2(1.0, ty),
			Vector2(bx + 1.5, ty + 7.5),
		]), ThemeFactory.COL_SURFACE_RAISED)
		draw_polyline(PackedVector2Array([
			Vector2(bx + 1.0, ty - 7.5),
			Vector2(1.0, ty),
			Vector2(bx + 1.0, ty + 7.5),
		]), ThemeFactory.COL_CARD_BORDER, 2.0, true)


static func make_framed_npc_card(
	portrait_tex: Texture2D,
	name_line: String,
	sub_line: String = "",
	accent: Color = ThemeFactory.COL_BRAND_NAVY
) -> PanelContainer:
	# 对照规范图 #13 右与 #21 左：带双层线框与底部自适应换行铭牌签的半身肖像卡（杜绝左右硬截断）
	var pc: PanelContainer = PanelContainer.new()
	pc.custom_minimum_size = Vector2(162 if ThemeFactory.touch_mode_active else 142, 158)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 10, 1, 6, 6, 3)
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
	tag_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 6, 1, 5, 3))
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


static func score_breakdown_icon(bd_id: String) -> String:
	match bd_id:
		"net_worth":
			return "finance"
		"milestones":
			return "trophy"
		"own_rd":
			return "research"
		"ipo":
			return "market"
		"reputation":
			return "company"
		"ecosystem":
			return "factory"
	return "report"


static func make_score_breakdown_rows(breakdown: Array, compact: bool = false) -> VBoxContainer:
	var bdv: VBoxContainer = VBoxContainer.new()
	bdv.add_theme_constant_override("separation", 5 if compact else 6)
	bdv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var icon_box_sz: int = 26 if compact else 30
	var icon_sz: int = 16 if compact else 18
	var icon_pad: int = 4 if compact else 5
	var lbl_min_w: float = 216.0 if compact else 244.0
	for bd_raw in breakdown:
		if not (bd_raw is Dictionary):
			continue
		var bd_d: Dictionary = bd_raw as Dictionary
		var b_sc: int = maxi(0, int(bd_d.get("score", 0)))
		var b_mx: int = maxi(1, int(bd_d.get("max", 1)))
		var b_pct: int = clampi(int(round(float(b_sc) * 100.0 / float(b_mx))), 0, 100)
		var brow_d: HBoxContainer = HBoxContainer.new()
		brow_d.add_theme_constant_override("separation", 8 if compact else 10)
		bdv.add_child(brow_d)

		var bd_icon_wrap: PanelContainer = PanelContainer.new()
		bd_icon_wrap.custom_minimum_size = Vector2(icon_box_sz, icon_box_sz)
		bd_icon_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bd_icon_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD, 8, 1, icon_pad, icon_pad))
		brow_d.add_child(bd_icon_wrap)
		bd_icon_wrap.add_child(make_inline_icon(score_breakdown_icon(String(bd_d.get("id", ""))), icon_sz))

		var b_lbl_v: VBoxContainer = VBoxContainer.new()
		# 非 compact 时保持 >=244px 以确保终局殿堂副标题列完整显示（E2E 校验 >= 238px）
		b_lbl_v.custom_minimum_size = Vector2(lbl_min_w, 0.0)
		b_lbl_v.add_theme_constant_override("separation", 1)
		brow_d.add_child(b_lbl_v)
		var bt_l: Label = make_label(String(bd_d.get("title", "")), 12, ThemeFactory.COL_TEXT, true)
		bt_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b_lbl_v.add_child(bt_l)
		var bs_l: Label = make_label(String(bd_d.get("subtitle", "")), 11, ThemeFactory.COL_MUTED)
		bs_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b_lbl_v.add_child(bs_l)

		var b_pb: ProgressBar = ProgressBar.new()
		b_pb.max_value = float(b_mx)
		b_pb.value = float(mini(b_sc, b_mx))
		b_pb.show_percentage = false
		b_pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b_pb.custom_minimum_size = Vector2(0, 8 if compact else 9)
		b_pb.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_WARNING_BORDER, 4, 1, 0, 0))
		b_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_BRAND_GOLD_HI, Color(0, 0, 0, 0), 4, 0, 0, 0))
		brow_d.add_child(b_pb)

		var sc_val_l: Label = make_label("%d/%d" % [b_sc, b_mx], 12, ThemeFactory.COL_TEXT, true)
		sc_val_l.custom_minimum_size = Vector2(44, 0)
		sc_val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		brow_d.add_child(sc_val_l)

		var pct_val_l: Label = make_label("%d%%" % b_pct, 12, ThemeFactory.COL_GOLD_DARK, true)
		pct_val_l.custom_minimum_size = Vector2(38, 0)
		pct_val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		brow_d.add_child(pct_val_l)
	return bdv


static func make_score_diagnosis_card(
	ev_now: Dictionary,
	is_bankrupt: bool,
	on_shortcut: Callable = Callable()
) -> GameStageFrame:
	var grade_s: String = String(ev_now.get("grade", "C"))
	var score_v: int = int(ev_now.get("score", 0))
	var score_max_v: int = int(ev_now.get("score_max", ProgressionSim.SCORE_MAX))
	var raw_score_v: int = int(ev_now.get("raw_score", score_v))
	var rank_title_s: String = String(ev_now.get("rank_title", ""))
	var next_grade_s: String = String(ev_now.get("next_grade", ""))
	var next_thr_v: int = int(ev_now.get("next_grade_threshold", 0))
	var pts_to_next_v: int = int(ev_now.get("points_to_next_grade", 0))

	var accent_c: Color = ThemeFactory.COL_RED if is_bankrupt else ThemeFactory.COL_GOLD
	var bg_c: Color = ThemeFactory.COL_RED_SOFT if is_bankrupt else ThemeFactory.COL_SURFACE_WARM
	var card: GameStageFrame = make_stage_card(accent_c, bg_c, not is_bankrupt and grade_s == "SSS", ThemeFactory.CARD_PAD_X, ThemeFactory.CARD_PAD_Y)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	hdr.add_child(make_inline_icon("trophy", 18))
	hdr.add_child(make_label("终局六维冲榜诊断卡", ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true))

	var is_high_grade: bool = (not is_bankrupt) and (grade_s in ["SSS", "SS", "S"])
	var badge_bg: Color = ThemeFactory.COL_RED if is_bankrupt else (ThemeFactory.COL_GOLD if is_high_grade else ThemeFactory.COL_PRIMARY)
	var badge_fg: Color = ThemeFactory.COL_BRAND_NAVY if is_high_grade else Color.WHITE
	var badge_txt: String = ("%s级 · %s" % [grade_s, rank_title_s]) if not rank_title_s.is_empty() else ("%s级" % grade_s)
	hdr.add_child(make_badge(badge_txt, badge_bg, badge_fg))
	hdr.add_child(make_label("%d/%d分" % [score_v, score_max_v], ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_RED_DARK if is_bankrupt else ThemeFactory.COL_AMBER_HOVER, true))

	var status_txt: String = ""
	var status_col: Color = ThemeFactory.COL_TEXT_SUB
	if is_bankrupt:
		status_txt = "已破产（D级 · 0.5×折算，折算前 %d 分）" % raw_score_v
		status_col = ThemeFactory.COL_RED_DARK
	elif not next_grade_s.is_empty() and pts_to_next_v > 0:
		status_txt = ("距 %s 级（%d分）还差 %d 分" % [next_grade_s, next_thr_v, pts_to_next_v]) if next_thr_v > 0 else ("距 %s 级还差 %d 分" % [next_grade_s, pts_to_next_v])
		status_col = ThemeFactory.COL_AMBER_HOVER
	elif grade_s == "SSS":
		status_txt = "✦ 已登顶 SSS 终局殿堂"
		status_col = ThemeFactory.COL_GOLD_DARK
	else:
		# 兼容兜底：当 core 尚未返回 next_grade 时优雅降级展示当前等级与六维明细
		status_txt = "当前 %s 级 · 六维实时积分" % grade_s
		status_col = ThemeFactory.COL_TEXT_SUB

	var status_l: Label = make_label(status_txt, ThemeFactory.FONT_META, status_col, true)
	status_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr.add_child(status_l)

	var bd_arr: Array = ev_now.get("breakdown", [])
	var bay: PanelContainer = PanelContainer.new()
	bay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bay.add_theme_stylebox_override("panel", make_recessed_bay(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 10, 8))
	vb.add_child(bay)
	bay.add_child(make_score_breakdown_rows(bd_arr, true))

	var activity: Dictionary = ev_now.get("recent_operations", {})
	if not is_bankrupt and activity.get("ready", false):
		var trend := make_label(String(activity.note), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		trend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(trend)

	var sss_pillars_raw: Variant = ev_now.get("sss_pillars", [])
	var sss_pillars: Array = (sss_pillars_raw as Array) if (sss_pillars_raw is Array) else []
	if (not is_bankrupt) and (grade_s in ["SS", "SSS"]) and (not sss_pillars.is_empty()):
		var p_met_raw: int = int(ev_now.get("sss_pillars_met", -1))
		var p_met_cnt: int = 0
		for p_it_c in sss_pillars:
			if (p_it_c is Dictionary) and bool((p_it_c as Dictionary).get("met", (p_it_c as Dictionary).get("ok", (p_it_c as Dictionary).get("done", false)))):
				p_met_cnt += 1
		if p_met_raw >= 0:
			p_met_cnt = p_met_raw
		var p_need_cnt: int = maxi(1, int(ev_now.get("sss_pillars_need", sss_pillars.size())))
		var p_row: HFlowContainer = HFlowContainer.new()
		p_row.add_theme_constant_override("h_separation", 6)
		p_row.add_theme_constant_override("v_separation", 4)
		vb.add_child(p_row)
		var p_hdr: Label = make_label("SSS 帝国支柱(%d/%d)：" % [p_met_cnt, p_need_cnt], ThemeFactory.FONT_META, ThemeFactory.COL_GOLD_DARK if p_met_cnt >= p_need_cnt else ThemeFactory.COL_TEXT_SUB, true)
		p_hdr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p_row.add_child(p_hdr)
		for p_raw in sss_pillars:
			var p_ok: bool = false
			var p_name: String = ""
			var p_tip: String = ""
			if p_raw is Dictionary:
				var pd: Dictionary = p_raw as Dictionary
				p_ok = bool(pd.get("met", pd.get("ok", pd.get("done", false))))
				p_name = String(pd.get("short_name", pd.get("label", pd.get("title", pd.get("name", "")))))
				p_tip = String(pd.get("detail", pd.get("desc", pd.get("tip", ""))))
			else:
				p_name = String(p_raw)
			if p_name.is_empty():
				continue
			var p_badge: PanelContainer = make_badge(
				("%s %s" % ["✓" if p_ok else "○", p_name]),
				ThemeFactory.COL_GREEN_SOFT if p_ok else ThemeFactory.COL_SURFACE_SOFT,
				ThemeFactory.COL_GREEN_DARK if p_ok else ThemeFactory.COL_TEXT_SUB
			)
			if not p_tip.is_empty():
				p_badge.mouse_filter = Control.MOUSE_FILTER_PASS
				p_badge.tooltip_text = p_tip
			p_row.add_child(p_badge)

	if not is_bankrupt and grade_s != "SSS" and on_shortcut.is_valid():
		var gaps: Array[Dictionary] = []
		var bd_idx: int = 0
		for bd_raw in bd_arr:
			if not (bd_raw is Dictionary):
				bd_idx += 1
				continue
			var bd_d: Dictionary = bd_raw as Dictionary
			var mx: int = maxi(0, int(bd_d.get("max", 0)))
			var sc: int = maxi(0, int(bd_d.get("score", 0)))
			var rem: int = mx - sc
			if rem > 0:
				gaps.append({
					"id": String(bd_d.get("id", "")),
					"title": String(bd_d.get("title", "")),
					"gap": rem,
					"idx": bd_idx,
				})
			bd_idx += 1
		gaps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ga: int = int(a.get("gap", 0))
			var gb: int = int(b.get("gap", 0))
			return ga > gb if ga != gb else int(a.get("idx", 0)) < int(b.get("idx", 0))
		)
		if not gaps.is_empty():
			var act_row: HFlowContainer = HFlowContainer.new()
			act_row.add_theme_constant_override("h_separation", 8)
			act_row.add_theme_constant_override("v_separation", 6)
			vb.add_child(act_row)
			var hint_l: Label = make_label("短板冲榜直达：", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true)
			hint_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			act_row.add_child(hint_l)
			for gi in range(mini(2, gaps.size())):
				var g_d: Dictionary = gaps[gi]
				var gid: String = String(g_d["id"])
				var gtitle: String = String(g_d["title"])
				var grem: int = int(g_d["gap"])
				var btn: Button = Button.new()
				btn.text = "提升【%s】(+%d分空间) →" % [gtitle, grem]
				btn.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
				btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
				ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_PRIMARY, 7)
				attach_button_juice(btn)
				var gid_cap: String = gid
				btn.pressed.connect(func() -> void: on_shortcut.call(gid_cap))
				act_row.add_child(btn)

	return card


# ==============================================================================
# 商业级主副双栏统一底座（MasterDetailSplit / MasterListRow / BatchMenuButton / ↑↓导航）
# ==============================================================================
const MASTER_DETAIL_NARROW_BP: float = 960.0
static var _master_nav_cb: Callable = Callable()
static var _master_nav_just_stepped: bool = false


static func register_master_nav(on_step: Callable) -> void:
	_master_nav_cb = on_step


static func clear_master_nav() -> void:
	_master_nav_cb = Callable()
	_master_nav_just_stepped = false


static func step_master_nav(delta: int) -> bool:
	if delta == 0 or not _master_nav_cb.is_valid():
		return false
	_master_nav_just_stepped = true
	var res: Variant = _master_nav_cb.call(delta)
	if res is bool:
		return bool(res)
	return true


static func _find_md_split_node(node: Node) -> Control:
	if node == null:
		return null
	if node is Control and node.has_meta("master_detail_split"):
		return node as Control
	for ch in node.get_children():
		var found: Control = _find_md_split_node(ch)
		if found != null:
			return found
	return null


static func fit_master_detail_layout(body: Control, height: float, has_action: bool) -> bool:
	var md_split: Control = _find_md_split_node(body)
	if md_split == null:
		body.size_flags_vertical = Control.SIZE_FILL
		return false
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var act_h: float = 48.0 if has_action else 0.0
	var scroll_h: float = maxf(300.0, height - 112.0 - act_h)
	var sib_h: float = 0.0
	for ch in body.get_children():
		if not (ch is Control) or not (ch as Control).visible:
			continue
		if ch == md_split or ch.is_ancestor_of(md_split):
			continue
		sib_h += (ch as Control).get_combined_minimum_size().y + 11.0
	var base_h: float = float(md_split.get_meta("md_base_min_h", md_split.custom_minimum_size.y))
	md_split.custom_minimum_size.y = minf(base_h, maxf(260.0, scroll_h - sib_h))
	return true


static func _find_selected_master_row(left_vbox: Node) -> Dictionary:
	var out: Dictionary = {"idx": -1, "row": null}
	if left_vbox == null:
		return out
	var row_i: int = 0
	for ch in left_vbox.get_children():
		if ch is Control and ch.has_meta("master_list_row"):
			if bool(ch.get_meta("is_selected", false)):
				out["idx"] = row_i
				out["row"] = ch
				return out
			row_i += 1
	return out


static func capture_master_detail_scroll(container: Node, ctx_key: String) -> Dictionary:
	var ensure_sel: bool = _master_nav_just_stepped
	_master_nav_just_stepped = false
	var split: Control = _find_md_split_node(container)
	if split == null:
		return {}
	var l_scroll: ScrollContainer = split.find_child("MasterLeftScroll", true, false) as ScrollContainer
	var r_scroll: ScrollContainer = split.find_child("MasterRightScroll", true, false) as ScrollContainer
	var l_vbox: Node = split.find_child("MasterLeftVBox", true, false)
	var sel_d: Dictionary = _find_selected_master_row(l_vbox)
	return {
		"ctx": ctx_key,
		"name": String(split.name),
		"left_y": l_scroll.scroll_vertical if l_scroll != null else 0,
		"right_y": r_scroll.scroll_vertical if r_scroll != null else 0,
		"sel_idx": int(sel_d["idx"]),
		"ensure_sel": ensure_sel,
	}


static func restore_master_detail_scroll(container: Node, snap: Dictionary, ctx_key: String) -> void:
	if snap.is_empty() or String(snap.get("ctx", "")) != ctx_key:
		return
	var split: Control = _find_md_split_node(container)
	if split == null or String(split.name) != String(snap.get("name", "")):
		return
	var l_scroll: ScrollContainer = split.find_child("MasterLeftScroll", true, false) as ScrollContainer
	var r_scroll: ScrollContainer = split.find_child("MasterRightScroll", true, false) as ScrollContainer
	var l_vbox: Node = split.find_child("MasterLeftVBox", true, false)
	var sel_d: Dictionary = _find_selected_master_row(l_vbox)
	var new_sel_idx: int = int(sel_d["idx"])
	var new_sel_row: Control = sel_d["row"] as Control
	var left_y: int = int(snap.get("left_y", 0))
	var right_y: int = int(snap.get("right_y", 0)) if (new_sel_idx >= 0 and new_sel_idx == int(snap.get("sel_idx", -1))) else 0
	var ensure_sel: bool = bool(snap.get("ensure_sel", false))
	if left_y <= 0 and right_y <= 0 and not ensure_sel:
		return
	var user_touched: Array[bool] = [false]
	var mark_touched: Callable = func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton or ev is InputEventPanGesture or ev is InputEventScreenTouch or ev is InputEventScreenDrag:
			user_touched[0] = true
	var apply_scroll: Callable = func() -> void:
		if user_touched[0]:
			return
		if is_instance_valid(l_scroll):
			if left_y > 0:
				l_scroll.scroll_vertical = left_y
			if ensure_sel and is_instance_valid(new_sel_row):
				l_scroll.ensure_control_visible(new_sel_row)
		if right_y > 0 and is_instance_valid(r_scroll):
			r_scroll.scroll_vertical = right_y
	if is_instance_valid(l_scroll):
		l_scroll.gui_input.connect(mark_touched)
		l_scroll.sort_children.connect(apply_scroll, Object.CONNECT_ONE_SHOT)
		apply_scroll.call_deferred()
		if l_scroll.is_inside_tree():
			var tree: SceneTree = l_scroll.get_tree()
			tree.process_frame.connect(func() -> void:
				apply_scroll.call()
				if not user_touched[0] and is_instance_valid(l_scroll) and l_scroll.is_inside_tree():
					l_scroll.get_tree().process_frame.connect(apply_scroll, Object.CONNECT_ONE_SHOT)
			, Object.CONNECT_ONE_SHOT)


static func _make_master_row_badge(text: String, bg: Color, fg: Color) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hairline_c: Color = Color(fg.r, fg.g, fg.b, 0.26) if bg.get_luminance() > 0.65 else bg.darkened(0.18)
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, hairline_c, 7, 1, 7, 1))
	var l: Label = make_label(text, 12, fg, true)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(l)
	return pc


static func make_master_detail_split(
	vp_w: float,
	detail_active_narrow: bool = false,
	on_back_narrow: Callable = Callable(),
	left_ratio: float = 0.38,
	min_height: float = 440.0,
	ctrl_name: String = "MasterDetailSplit"
) -> Dictionary:
	var eff_w: float = vp_w
	if eff_w >= MASTER_DETAIL_NARROW_BP:
		var ml: MainLoop = Engine.get_main_loop()
		if ml is SceneTree:
			var rw: Window = (ml as SceneTree).root
			if rw != null and rw.size.x >= 320:
				eff_w = minf(eff_w, float(rw.size.x))
	var is_narrow: bool = eff_w < MASTER_DETAIL_NARROW_BP
	var l_ratio: float = clampf(left_ratio, 0.20, 0.70)
	var eff_min_h: float = maxf(0.0, min_height)

	var left_host: PanelContainer = PanelContainer.new()
	left_host.name = "MasterLeftHost"
	left_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_host.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 10, 1, 8, 8, 0))

	var left_scroll: ScrollContainer = ScrollContainer.new()
	left_scroll.name = "MasterLeftScroll"
	configure_scroll(left_scroll)
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_host.add_child(left_scroll)

	var left_vbox: VBoxContainer = VBoxContainer.new()
	left_vbox.name = "MasterLeftVBox"
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.add_theme_constant_override("separation", 6)
	left_scroll.add_child(left_vbox)

	var right_host: PanelContainer = PanelContainer.new()
	right_host.name = "MasterRightHost"
	right_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb_right: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_CARD_BORDER, 10, 1, 12, 10, 4)
	sb_right.shadow_color = Color(0.06, 0.10, 0.18, 0.08)
	right_host.add_theme_stylebox_override("panel", sb_right)

	var right_scroll: ScrollContainer = ScrollContainer.new()
	right_scroll.name = "MasterRightScroll"
	configure_scroll(right_scroll)
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_host.add_child(right_scroll)

	var right_vbox: VBoxContainer = VBoxContainer.new()
	right_vbox.name = "MasterRightVBox"
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vbox.add_theme_constant_override("separation", 8)
	right_scroll.add_child(right_vbox)

	var root: Control = null
	if not is_narrow:
		var hb: HBoxContainer = HBoxContainer.new()
		hb.name = ctrl_name
		hb.add_theme_constant_override("separation", 12)
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hb.custom_minimum_size = Vector2(0.0, eff_min_h)
		left_host.size_flags_stretch_ratio = l_ratio
		right_host.size_flags_stretch_ratio = 1.0 - l_ratio
		hb.add_child(left_host)
		hb.add_child(right_host)
		root = hb
	else:
		var vb: VBoxContainer = VBoxContainer.new()
		vb.name = ctrl_name
		vb.add_theme_constant_override("separation", 8)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.custom_minimum_size = Vector2(0.0, eff_min_h)
		if detail_active_narrow:
			var back_row: HBoxContainer = HBoxContainer.new()
			back_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var back_btn: Button = Button.new()
			back_btn.name = "MasterBackBtn"
			back_btn.text = "← 返回列表"
			back_btn.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(32.0))
			back_btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
			back_btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			ThemeFactory.style_ghost_button(back_btn, ThemeFactory.COL_PRIMARY, 7)
			attach_button_juice(back_btn)
			back_btn.pressed.connect(func() -> void:
				AudioSynth.play_ui("click")
				if on_back_narrow.is_valid():
					on_back_narrow.call()
			)
			back_row.add_child(back_btn)
			vb.add_child(back_row)
		left_host.visible = not detail_active_narrow
		right_host.visible = detail_active_narrow
		vb.add_child(left_host)
		vb.add_child(right_host)
		root = vb

	root.set_meta("master_detail_split", true)
	root.set_meta("md_base_min_h", eff_min_h)
	return {
		"root": root,
		"left_host": left_host,
		"right_host": right_host,
		"left_scroll": left_scroll,
		"left_vbox": left_vbox,
		"right_scroll": right_scroll,
		"right_vbox": right_vbox,
		"is_narrow": is_narrow,
	}


# 只在整个手势没有离开点击范围时触发。拖走再返回原位也属于滚动。
static func bind_scroll_tap(row: Control, callback: Callable, on_double := Callable()) -> void:
	var down: Array[Vector2] = [Vector2.INF]
	var double_tap := [false]
	row.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseMotion and down[0] != Vector2.INF:
			if ev.global_position.distance_squared_to(down[0]) >= 100.0:
				down[0] = Vector2.INF
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed and not ev.canceled:
				down[0] = ev.global_position
				double_tap[0] = ev.double_click
				return
			var start := down[0]
			down[0] = Vector2.INF
			if not ev.canceled and ev.global_position.distance_squared_to(start) < 100.0:
				row.accept_event()
				if callback.is_valid():
					callback.call()
				if double_tap[0] and on_double.is_valid():
					on_double.call()
	)


static func make_master_list_row(
	title: String,
	status_text: String,
	status_bg: Color,
	status_fg: Color,
	kpi_text: String,
	kpi_col: Color,
	is_selected: bool,
	on_select: Callable,
	icon_tex: Texture2D = null,
	subtitle: String = "",
	accent_col: Color = ThemeFactory.COL_PRIMARY,
	badge2_text: String = "",
	badge2_bg: Color = Color(0, 0, 0, 0),
	badge2_fg: Color = Color(0, 0, 0, 0)
) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(0.0, 56.0)
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	pc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pc.set_meta("master_list_row", true)
	pc.set_meta("is_selected", is_selected)

	if is_selected:
		var sel_bg: Color = accent_col.lerp(ThemeFactory.COL_SURFACE, 0.88)
		var sb_sel: StyleBoxFlat = ThemeFactory.make_box(sel_bg, accent_col, 9, 2, 12, 7, 1)
		sb_sel.shadow_color = Color(0.06, 0.10, 0.18, 0.06)
		pc.add_theme_stylebox_override("panel", sb_sel)
		pc.draw.connect(func() -> void:
			if is_instance_valid(pc) and pc.size.y > 10.0:
				pc.draw_rect(Rect2(2.0, 5.0, 4.0, maxf(0.0, pc.size.y - 10.0)), accent_col, true)
		)
	else:
		var sb_norm: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER_LIGHT, 9, 1, 10, 7, 0)
		var sb_hov: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_HOVER, ThemeFactory.COL_CARD_BORDER, 9, 1, 10, 7, 0)
		pc.add_theme_stylebox_override("panel", sb_norm)
		pc.mouse_entered.connect(func() -> void:
			if is_instance_valid(pc):
				pc.add_theme_stylebox_override("panel", sb_hov)
		)
		pc.mouse_exited.connect(func() -> void:
			if is_instance_valid(pc):
				pc.add_theme_stylebox_override("panel", sb_norm)
		)

	bind_scroll_tap(pc, func() -> void:
		AudioSynth.play_ui("click")
		if on_select.is_valid():
			on_select.call()
	)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 9)
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(hb)

	if icon_tex != null:
		var thumb: PanelContainer = PanelContainer.new()
		thumb.custom_minimum_size = Vector2(36.0, 36.0)
		thumb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		thumb.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var thumb_bd: Color = accent_col if is_selected else ThemeFactory.COL_BORDER_LIGHT
		thumb.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, thumb_bd, 8, 1, 2, 2))
		var tr: TextureRect = TextureRect.new()
		tr.texture = icon_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(32.0, 32.0)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.add_child(tr)
		hb.add_child(thumb)

	var mid_vb: VBoxContainer = VBoxContainer.new()
	mid_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid_vb.add_theme_constant_override("separation", 3)
	mid_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(mid_vb)

	var title_l: Label = make_label(title, 13, ThemeFactory.COL_TEXT, true)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_l.clip_text = true
	title_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_vb.add_child(title_l)

	if not status_text.is_empty() or not badge2_text.is_empty() or not subtitle.is_empty():
		var meta_hb: HBoxContainer = HBoxContainer.new()
		meta_hb.add_theme_constant_override("separation", 5)
		meta_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not status_text.is_empty():
			meta_hb.add_child(_make_master_row_badge(status_text, status_bg, status_fg))
		if not badge2_text.is_empty():
			var b2_bg: Color = badge2_bg if badge2_bg.a > 0.01 else ThemeFactory.COL_SURFACE_ALT
			var b2_fg: Color = badge2_fg if badge2_fg.a > 0.01 else ThemeFactory.COL_TEXT_SUB
			meta_hb.add_child(_make_master_row_badge(badge2_text, b2_bg, b2_fg))
		if not subtitle.is_empty():
			var sub_l: Label = make_label(subtitle, 12, ThemeFactory.COL_MUTED)
			sub_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sub_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sub_l.clip_text = true
			sub_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			meta_hb.add_child(sub_l)
		mid_vb.add_child(meta_hb)

	if not kpi_text.is_empty():
		var kpi_fs: int = ThemeFactory.eff_font_size(13)
		var kpi_tw: float = ThemeFactory.get_bold_font().get_string_size(kpi_text, HORIZONTAL_ALIGNMENT_LEFT, -1, kpi_fs).x
		var kpi_l: Label = make_label(kpi_text, 13, kpi_col, true)
		kpi_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		kpi_l.size_flags_horizontal = Control.SIZE_SHRINK_END
		kpi_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kpi_l.custom_minimum_size = Vector2(clampf(ceilf(kpi_tw) + 4.0, 44.0, 190.0 if kpi_text.begins_with("首月毛利") else 118.0), 0.0)
		kpi_l.clip_text = true
		kpi_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		kpi_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(kpi_l)

	return pc


static func make_batch_menu_button(
	label_text: String,
	items: Array,
	on_pick: Callable,
	accent: Color = ThemeFactory.COL_PRIMARY,
	ctrl_name: String = "BatchMenuBtn"
) -> MenuButton:
	var mb: MenuButton = MenuButton.new()
	mb.name = ctrl_name
	mb.text = label_text
	mb.flat = false
	mb.focus_mode = Control.FOCUS_NONE
	# 触控模式下改为抬手触发，避免在列表下滑时误弹菜单或同次按下事件穿透遮罩
	if ThemeFactory.touch_mode_active:
		mb.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	mb.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(28.0))
	mb.add_theme_font_override("font", ThemeFactory.get_bold_font())
	mb.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	ThemeFactory.style_ghost_button(mb, accent, 8)
	attach_button_juice(mb)

	var popup: PopupMenu = mb.get_popup()
	popup.clear()
	var sb_panel: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 9, 1, 6, 6, 8)
	sb_panel.shadow_color = Color(0.06, 0.10, 0.18, 0.16)
	sb_panel.shadow_offset = Vector2(0.0, 4.0)
	var sb_hover: StyleBoxFlat = ThemeFactory.make_box(accent.lerp(ThemeFactory.COL_SURFACE, 0.88), accent, 6, 1, 8, 4, 0)
	var sb_sep: StyleBoxFlat = StyleBoxFlat.new()
	sb_sep.bg_color = ThemeFactory.COL_BORDER_LIGHT
	sb_sep.content_margin_top = 1
	sb_sep.content_margin_bottom = 1
	popup.add_theme_stylebox_override("panel", sb_panel)
	popup.add_theme_stylebox_override("hover", sb_hover)
	popup.add_theme_stylebox_override("separator", sb_sep)
	popup.add_theme_font_override("font", ThemeFactory.get_cjk_font())
	popup.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	popup.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	popup.add_theme_color_override("font_hover_color", ThemeFactory.COL_BRAND_NAVY)
	popup.add_theme_color_override("font_disabled_color", ThemeFactory.COL_MUTED)
	popup.add_theme_color_override("font_separator_color", ThemeFactory.COL_TEXT_SUB)
	popup.add_theme_constant_override("v_separation", 6)
	popup.add_theme_constant_override("h_separation", 8)

	var id_map: Array[String] = []
	var seq_id: int = 0
	for raw_it in items:
		if not (raw_it is Dictionary):
			continue
		var it: Dictionary = raw_it as Dictionary
		if bool(it.get("separator", false)):
			popup.add_separator(String(it.get("label", "")))
			continue
		var item_id: String = String(it.get("id", ""))
		var item_lbl: String = String(it.get("label", item_id))
		var is_dis: bool = bool(it.get("disabled", false))
		var item_idx: int = popup.item_count
		popup.add_item(item_lbl, seq_id)
		popup.set_item_disabled(item_idx, is_dis)
		popup.set_item_metadata(item_idx, item_id)
		id_map.append(item_id)
		seq_id += 1
	popup.set_meta("batch_item_ids", id_map)
	if id_map.is_empty():
		mb.disabled = true

	popup.id_pressed.connect(func(pressed_id: int) -> void:
		var chosen_id: String = ""
		var idx: int = popup.get_item_index(pressed_id)
		if idx >= 0:
			chosen_id = String(popup.get_item_metadata(idx))
		elif pressed_id >= 0 and pressed_id < id_map.size():
			chosen_id = id_map[pressed_id]
		AudioSynth.play_ui("click")
		if on_pick.is_valid():
			on_pick.call(chosen_id)
	)
	attach_crisp_popup(mb, accent)
	return mb


# Godot 4.3 嵌入式 PopupMenu 在 canvas_items 全屏拉伸下按 1x 逻辑像素渲染再放大，导致菜单文字与图标发糊；
# 拦截其弹出事件并改用挂在根视口 CanvasLayer 的原生 Control 菜单，以完整物理分辨率渲染，同时保留原 PopupMenu 数据与信号兼容。
static var _active_crisp_popup: CanvasLayer = null


static func dismiss_active_popup() -> bool:
	if not is_instance_valid(_active_crisp_popup):
		return false
	(_active_crisp_popup as _CrispPopupOverlay).dismiss()
	return true


class _CrispPopupOverlay extends CanvasLayer:
	var owner_btn: Button = null

	func _init() -> void:
		layer = 120

	func dismiss() -> void:
		if UiWidgets._active_crisp_popup == self:
			UiWidgets._active_crisp_popup = null
		if is_instance_valid(self) and not is_queued_for_deletion():
			queue_free()

	func _input(event: InputEvent) -> void:
		if event is InputEventKey:
			var ke: InputEventKey = event as InputEventKey
			if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
				dismiss()
				get_viewport().set_input_as_handled()


static func attach_crisp_popup(btn: Button, accent: Color = ThemeFactory.COL_PRIMARY) -> void:
	if btn == null or bool(btn.get_meta(&"_crisp_popup_bound", false)):
		return
	var popup: PopupMenu = null
	if btn is MenuButton:
		popup = (btn as MenuButton).get_popup()
	elif btn is OptionButton:
		popup = (btn as OptionButton).get_popup()
	if popup == null:
		return
	btn.set_meta(&"_crisp_popup_bound", true)
	if ThemeFactory.touch_mode_active:
		btn.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	popup.visibility_changed.connect(func() -> void:
		if not popup.visible:
			return
		popup.hide()
		if is_instance_valid(btn) and btn.is_visible_in_tree():
			_open_crisp_popup_overlay(btn, popup, accent)
	)
	btn.visibility_changed.connect(func() -> void:
		if not btn.is_visible_in_tree() and is_instance_valid(_active_crisp_popup) and (_active_crisp_popup as _CrispPopupOverlay).owner_btn == btn:
			dismiss_active_popup()
	)


static func _open_crisp_popup_overlay(btn: Button, popup: PopupMenu, accent: Color) -> void:
	dismiss_active_popup()
	if popup.item_count <= 0 or btn.get_tree() == null:
		return
	var root: Window = btn.get_tree().root
	if root == null:
		return

	var overlay: _CrispPopupOverlay = _CrispPopupOverlay.new()
	overlay.name = "CrispPopupOverlay"
	overlay.owner_btn = btn
	btn.tree_exiting.connect(overlay.dismiss, CONNECT_ONE_SHOT)
	_active_crisp_popup = overlay

	var opened_msec: int = Time.get_ticks_msec()
	var backdrop: Control = Control.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			# 忽略打开瞬间的配对触控/模拟鼠标事件（emulate_mouse_from_touch=true 下会闪开即关）
			if Time.get_ticks_msec() - opened_msec < 250:
				backdrop.accept_event()
				return
			overlay.dismiss()
			backdrop.accept_event()
	)
	overlay.add_child(backdrop)

	var card: PanelContainer = PanelContainer.new()
	card.name = "CrispPopupCard"
	var sb_panel: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 9, 1, 6, 6, 6)
	sb_panel.shadow_size = 6
	sb_panel.shadow_color = Color(0.06, 0.10, 0.18, 0.10)
	sb_panel.shadow_offset = Vector2(0.0, 3.0)
	card.add_theme_stylebox_override("panel", sb_panel)
	overlay.add_child(card)

	var scroll: ScrollContainer = ScrollContainer.new()
	configure_scroll(scroll)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card.add_child(scroll)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 2)
	scroll.add_child(vbox)

	var is_opt: bool = btn is OptionButton
	var sel_idx: int = (btn as OptionButton).selected if is_opt else -1
	var fsize: int = ThemeFactory.eff_font_size(12)
	var row_h: float = ThemeFactory.eff_btn_height(28.0)
	var sb_norm: StyleBoxFlat = ThemeFactory.make_box(Color(0.0, 0.0, 0.0, 0.0), Color.TRANSPARENT, 6, 0, 12, 4, 0)
	var sb_sel: StyleBoxFlat = ThemeFactory.make_box(accent.lerp(ThemeFactory.COL_SURFACE, 0.90), Color.TRANSPARENT, 6, 0, 12, 4, 0)
	var sb_hov: StyleBoxFlat = ThemeFactory.make_box(accent.lerp(ThemeFactory.COL_SURFACE, 0.86), accent, 6, 1, 12, 4, 0)
	# 若条目含前导 ●/○ 单选符，剥离易发锯齿/裁边的 Unicode 圆点并改绘抗锯齿矢量单选圆标
	var sb_norm_rad: StyleBoxFlat = ThemeFactory.make_box(Color(0.0, 0.0, 0.0, 0.0), Color.TRANSPARENT, 6, 0, 12, 4, 0)
	sb_norm_rad.content_margin_left = 28
	var sb_sel_rad: StyleBoxFlat = ThemeFactory.make_box(accent.lerp(ThemeFactory.COL_SURFACE, 0.90), Color.TRANSPARENT, 6, 0, 12, 4, 0)
	sb_sel_rad.content_margin_left = 28
	var sb_hov_rad: StyleBoxFlat = ThemeFactory.make_box(accent.lerp(ThemeFactory.COL_SURFACE, 0.86), accent, 6, 1, 12, 4, 0)
	sb_hov_rad.content_margin_left = 28

	for i: int in range(popup.item_count):
		var txt: String = popup.get_item_text(i)
		if popup.is_item_separator(i):
			var sep_hb: HBoxContainer = HBoxContainer.new()
			sep_hb.add_theme_constant_override("separation", 8)
			sep_hb.custom_minimum_size.y = 22.0 if not txt.is_empty() else 10.0
			var l_line: ColorRect = ColorRect.new()
			l_line.color = ThemeFactory.COL_BORDER_LIGHT
			l_line.custom_minimum_size = Vector2(18.0, 1.0)
			l_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sep_hb.add_child(l_line)
			if not txt.is_empty():
				var s_lbl: Label = make_label(txt, fsize, ThemeFactory.COL_TEXT_SUB, false)
				sep_hb.add_child(s_lbl)
				var r_line: ColorRect = ColorRect.new()
				r_line.color = ThemeFactory.COL_BORDER_LIGHT
				r_line.custom_minimum_size = Vector2(18.0, 1.0)
				r_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				sep_hb.add_child(r_line)
			vbox.add_child(sep_hb)
			continue

		var radio_state: int = -1
		var disp_txt: String = txt
		if txt.begins_with("● "):
			radio_state = 1
			disp_txt = txt.substr(2)
		elif txt.begins_with("○ "):
			radio_state = 0
			disp_txt = txt.substr(2)
		var item_btn: Button = Button.new()
		item_btn.text = disp_txt
		if ThemeFactory.touch_mode_active:
			item_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		item_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item_btn.focus_mode = Control.FOCUS_NONE
		item_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_btn.custom_minimum_size = Vector2(0.0, row_h)
		var dis: bool = popup.is_item_disabled(i)
		var is_sel: bool = (is_opt and i == sel_idx) or (radio_state == 1)
		item_btn.disabled = dis
		item_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if dis else Control.CURSOR_POINTING_HAND
		item_btn.add_theme_font_override("font", ThemeFactory.get_bold_font() if is_sel else ThemeFactory.get_cjk_font())
		item_btn.add_theme_font_size_override("font_size", fsize)
		item_btn.add_theme_color_override("font_color", ThemeFactory.COL_BRAND_NAVY if is_sel else ThemeFactory.COL_TEXT)
		item_btn.add_theme_color_override("font_hover_color", ThemeFactory.COL_BRAND_NAVY)
		item_btn.add_theme_color_override("font_pressed_color", ThemeFactory.COL_BRAND_NAVY)
		item_btn.add_theme_color_override("font_disabled_color", ThemeFactory.COL_MUTED)
		if radio_state >= 0:
			item_btn.add_theme_stylebox_override("normal", sb_sel_rad if is_sel else sb_norm_rad)
			item_btn.add_theme_stylebox_override("hover", sb_hov_rad)
			item_btn.add_theme_stylebox_override("pressed", sb_hov_rad)
			item_btn.add_theme_stylebox_override("disabled", sb_norm_rad)
			var is_on_cap: bool = (radio_state == 1)
			item_btn.draw.connect(func() -> void:
				var c: Vector2 = Vector2(15.0, item_btn.size.y * 0.5)
				var r_col: Color = ThemeFactory.COL_MUTED if dis else (accent if is_on_cap else ThemeFactory.COL_BORDER)
				item_btn.draw_arc(c, 5.2, 0.0, TAU, 24, r_col, 1.5, true)
				if is_on_cap:
					item_btn.draw_circle(c, 2.9, ThemeFactory.COL_MUTED if dis else accent)
			)
		else:
			item_btn.add_theme_stylebox_override("normal", sb_sel if is_sel else sb_norm)
			item_btn.add_theme_stylebox_override("hover", sb_hov)
			item_btn.add_theme_stylebox_override("pressed", sb_hov)
			item_btn.add_theme_stylebox_override("disabled", sb_norm)
		var pick_idx: int = i
		var pick_id: int = popup.get_item_id(i)
		item_btn.pressed.connect(func() -> void:
			if _active_crisp_popup != overlay:
				return
			overlay.dismiss()
			if not is_instance_valid(btn) or not btn.is_visible_in_tree() or btn.disabled:
				return
			if is_opt:
				var opt_b: OptionButton = btn as OptionButton
				opt_b.select(pick_idx)
				opt_b.item_selected.emit(pick_idx)
			elif is_instance_valid(popup):
				popup.id_pressed.emit(pick_id)
		)
		vbox.add_child(item_btn)

	root.add_child(overlay)
	var bounds := btn.get_viewport_rect()
	var host: Node = btn
	while host != null:
		if host.has_meta(&"popup_safe_insets"):
			var pad: Vector4 = host.get_meta(&"popup_safe_insets")
			bounds = bounds.grow_individual(-pad.x, -pad.y, -pad.z, -pad.w)
			break
		host = host.get_parent()
	bounds = bounds.grow(-8.0)
	var anchor: Rect2 = btn.get_global_rect()
	var content_min: Vector2 = vbox.get_combined_minimum_size()
	var max_h: float = minf(bounds.size.y, 460.0)
	var pad_xy: Vector2 = Vector2(14.0, 14.0)
	var need_scroll: bool = content_min.y + pad_xy.y > max_h
	var scroll_extra: float = (18.0 if ThemeFactory.touch_mode_active else 14.0) if need_scroll else 6.0
	var card_w: float = minf(bounds.size.x, maxf(148.0, maxf(anchor.size.x, content_min.x + pad_xy.x + scroll_extra)))
	if content_min.x + pad_xy.x + scroll_extra > card_w:
		for item in vbox.get_children():
			if item is Button:
				item.clip_text = true
				item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var card_h: float = minf(content_min.y + pad_xy.y, max_h)
	scroll.custom_minimum_size = Vector2(card_w - pad_xy.x, card_h - pad_xy.y)
	var px: float = clampf(anchor.position.x, bounds.position.x, bounds.end.x - card_w)
	var py: float = anchor.end.y + 4.0
	if py + card_h > bounds.end.y:
		py = anchor.position.y - card_h - 4.0
	py = clampf(py, bounds.position.y, bounds.end.y - card_h)
	card.position = Vector2(roundf(px), roundf(py))
	card.size = Vector2(ceilf(card_w), ceilf(card_h))
	root.size_changed.connect(overlay.dismiss, CONNECT_ONE_SHOT)


# 全局高清悬停提示浮层：替代 Godot 4.3 在全屏 canvas_items 下发糊的嵌入式 PopupPanel Tooltip，
# 保留所有控件原 tooltip_text 不变（测试与无障碍完全兼容），支持禁用按钮说明、自动换行与视口边界防裁切。
static var _crisp_tooltip_overlay: CanvasLayer = null


class _CrispTooltipOverlay extends CanvasLayer:
	const HOVER_DELAY: float = 0.30
	const MAX_WIDTH: float = 400.0
	var _card: Panel = null
	var _lbl: Label = null
	var _hover_ctrl: Control = null
	var _hover_text: String = ""
	var _cached_tip_text: String = ""
	var _cached_tip_sz: Vector2 = Vector2.ZERO
	var _hover_sec: float = 0.0
	var _shown: bool = false
	var _tw: Tween = null

	func _init() -> void:
		layer = 130

	func _ready() -> void:
		_card = Panel.new()
		_card.name = "CrispTooltipCard"
		_card.visible = false
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg: Color = Color(ThemeFactory.COL_DARK_SURFACE.r, ThemeFactory.COL_DARK_SURFACE.g, ThemeFactory.COL_DARK_SURFACE.b, 0.96)
		var bd: Color = Color(ThemeFactory.COL_GOLD.r, ThemeFactory.COL_GOLD.g, ThemeFactory.COL_GOLD.b, 0.72)
		var sb: StyleBoxFlat = ThemeFactory.make_box(bg, bd, 8, 1, 11, 8, 10)
		sb.shadow_color = Color(0.04, 0.07, 0.12, 0.34)
		sb.shadow_offset = Vector2(0.0, 4.0)
		_card.add_theme_stylebox_override("panel", sb)
		add_child(_card)

		_lbl = Label.new()
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lbl.add_theme_font_override("font", ThemeFactory.get_cjk_font())
		_lbl.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		_lbl.add_theme_color_override("font_color", ThemeFactory.COL_BRAND_CREAM_TEXT)
		_card.add_child(_lbl)

	func _hide_tip() -> void:
		_hover_sec = 0.0
		if _shown:
			_shown = false
			if _tw != null and _tw.is_valid():
				_tw.kill()
			if _card != null:
				_card.visible = false

	func _input(event: InputEvent) -> void:
		if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
			_hide_tip()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_MOUSE_EXIT:
			_hover_ctrl = null
			_hover_text = ""
			_hide_tip()

	func _find_tip(vp: Viewport) -> Array:
		var ctrl: Control = vp.gui_get_hovered_control()
		var cur: Node = ctrl
		while cur is Control:
			var c: Control = cur as Control
			if c.visible:
				var tip: String = c.tooltip_text.strip_edges()
				if not tip.is_empty():
					return [c, tip]
			cur = cur.get_parent()
		return [null, ""]

	func _place_near(vp: Viewport, mpos: Vector2) -> void:
		if _card == null or _lbl == null:
			return
		var csz: Vector2 = _cached_tip_sz
		if _cached_tip_text != _hover_text or csz.x <= 0.0:
			var fnt: Font = ThemeFactory.get_cjk_font()
			var fsz: int = ThemeFactory.eff_font_size(12)
			var max_line_w: float = 0.0
			for ln in _hover_text.split("\n"):
				max_line_w = maxf(max_line_w, fnt.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x)
			var need_wrap: bool = max_line_w > MAX_WIDTH
			var lbl_w: float = MAX_WIDTH if need_wrap else ceilf(max_line_w) + 4.0
			var text_sz: Vector2 = fnt.get_multiline_string_size(_hover_text, HORIZONTAL_ALIGNMENT_LEFT, lbl_w if need_wrap else -1.0, fsz)
			var lbl_h: float = ceilf(maxf(18.0, text_sz.y))
			csz = Vector2(ceilf(lbl_w + 22.0), lbl_h + 16.0)
			_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if need_wrap else TextServer.AUTOWRAP_OFF
			_lbl.text = _hover_text
			_lbl.position = Vector2(11.0, 8.0)
			_lbl.size = Vector2(lbl_w, lbl_h + 4.0)
			_card.size = csz
			_cached_tip_text = _hover_text
			_cached_tip_sz = csz
		var vp_sz: Vector2 = vp.get_visible_rect().size
		var px: float = mpos.x + 14.0
		var py: float = mpos.y + 18.0
		if px + csz.x > vp_sz.x - 10.0:
			px = maxf(10.0, mpos.x - csz.x - 12.0)
		if py + csz.y > vp_sz.y - 10.0:
			py = maxf(10.0, mpos.y - csz.y - 12.0)
		_card.position = Vector2(roundf(px), roundf(py))

	func _process(delta: float) -> void:
		if ThemeFactory.touch_mode_active or DisplayServer.get_name() == "headless":
			_hide_tip()
			return
		var vp: Viewport = get_viewport()
		if vp == null:
			return
		var found: Array = _find_tip(vp)
		var ctrl: Control = found[0] as Control
		var tip: String = String(found[1])
		if ctrl == null or tip.is_empty():
			_hover_ctrl = null
			_hover_text = ""
			_hide_tip()
			return
		if ctrl != _hover_ctrl or tip != _hover_text:
			_hover_ctrl = ctrl
			_hover_text = tip
			_hide_tip()
			return
		if not _shown:
			_hover_sec += delta
			if _hover_sec >= HOVER_DELAY:
				_shown = true
				_card.modulate.a = 0.0
				_card.visible = true
				_place_near(vp, vp.get_mouse_position())
				if _tw != null and _tw.is_valid():
					_tw.kill()
				_tw = _card.create_tween()
				_tw.tween_property(_card, "modulate:a", 1.0, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			_place_near(vp, vp.get_mouse_position())


static func install_crisp_tooltips(root: Window) -> void:
	if root == null or DisplayServer.get_name() == "headless":
		return
	if _crisp_tooltip_overlay != null and is_instance_valid(_crisp_tooltip_overlay):
		return
	var ov: _CrispTooltipOverlay = _CrispTooltipOverlay.new()
	ov.name = "CrispTooltipOverlay"
	_crisp_tooltip_overlay = ov
	root.call_deferred("add_child", ov)
