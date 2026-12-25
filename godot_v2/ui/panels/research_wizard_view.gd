class_name ResearchWizardView
extends RefCounted

# 研发立项工坊子视图：三步渐进向导 + 单页快配切换 + 常驻汇总立项底栏（v3.2 浅瓷冷灰统一视觉，0 裸 Hex）

static var wizard_mode: bool = true
static var wizard_step: int = 0

const STEP_TITLES: Array[String] = [
	"① 选赛道",
	"② 三轴规格与雷达",
	"③ 团队与预算",
]


static func reset_step() -> void:
	wizard_step = 0
	wizard_mode = true


static func render_workbench(body: VBoxContainer, setup_v: VBoxContainer, ctx: Dictionary) -> LineEdit:
	var state: GameState = ctx["state"] as GameState
	var max_rd: int = int(ctx["max_rd"])
	var avail_cats: Array = ctx["avail_cats"] as Array
	var retired_cats: Array = ctx["retired_cats"] as Array
	var lab_staff: Array = ctx["lab_staff"] as Array
	var on_goto_hire: Callable = ctx["on_goto_hire"] as Callable

	# 空在研友好引导条（无在研项目时提供清晰起点，不与在研切换条重复）
	ctx["compact"] = ThemeFactory.touch_mode_active and body.is_inside_tree() and body.get_viewport_rect().size.y < 700.0
	if state.active_projects.is_empty() and not ctx.compact:
		_build_no_active_banner(setup_v, max_rd, lab_staff.is_empty(), on_goto_hire)

	# 无可用赛道空态（全部解锁赛道均退市或尚未开放）
	if avail_cats.is_empty():
		_build_no_categories_empty_state(body, setup_v, retired_cats)
		return null

	wizard_step = clampi(wizard_step, 0, STEP_TITLES.size() - 1)
	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1366.0
	var two_col: bool = ThemeFactory.responsive_grid_columns(vp_w, 2, 430.0) >= 2
	if ctx["active_cids"].has(ctx["sel_cid"]):
		var hint := UiWidgets.make_label("该赛道已有在研项目。请选择其他赛道，或返回在研管控查看进度。", 12, ThemeFactory.COL_TEXT_SUB)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		setup_v.add_child(hint)
		_build_track_grid_section(setup_v, ctx, two_col, false)
		return null

	# 顶部精致步进导航条 + 右上角「三步向导 | 单页快配」一键切换
	var step_btns: Array[Button] = []
	var step_panes: Array[Control] = []
	var on_step_jump: Callable = func(target_idx: int) -> void:
		var clamped: int = clampi(target_idx, 0, STEP_TITLES.size() - 1)
		if not wizard_mode:
			wizard_mode = true
			wizard_step = clamped
			_trigger_refresh(ctx)
			return
		wizard_step = clamped
		_apply_wizard_step_visibility(step_panes, step_btns, wizard_step)

	_build_stepper_bar(setup_v, vp_w, step_btns, on_step_jump, func(use_wizard: bool) -> void:
		if wizard_mode == use_wizard:
			return
		wizard_mode = use_wizard
		_trigger_refresh(ctx)
	)

	var cb_ret_ref: CheckBox = null
	if wizard_mode:
		cb_ret_ref = _render_wizard_deck(setup_v, ctx, two_col, step_panes, step_btns, on_step_jump)
	else:
		cb_ret_ref = _render_single_page(setup_v, ctx, two_col)

	return _build_docked_launch_bar(body, ctx, cb_ret_ref)


static func _trigger_refresh(ctx: Dictionary) -> void:
	var on_select_lead: Callable = ctx["on_select_lead"] as Callable
	if on_select_lead.is_valid():
		on_select_lead.call(int(ctx["lead_id"]))


static func _build_no_active_banner(parent: VBoxContainer, max_rd: int, no_staff: bool, on_goto_hire: Callable) -> void:
	var bar: PanelContainer = PanelContainer.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg: Color = ThemeFactory.COL_AMBER_SOFT if no_staff else ThemeFactory.COL_SURFACE_ALT
	var bd: Color = ThemeFactory.COL_WARNING_BORDER if no_staff else ThemeFactory.COL_CARD_BORDER
	bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, bd, 8, 1, 10, 5, 0))
	parent.add_child(bar)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	bar.add_child(hb)
	hb.add_child(UiWidgets.make_badge(
		"待招主程" if no_staff else "空闲 %d/%d 槽" % [max_rd, max_rd],
		ThemeFactory.COL_AMBER_HOVER if no_staff else ThemeFactory.COL_PRIMARY_SOFT,
		Color.WHITE if no_staff else ThemeFactory.COL_PRIMARY
	))
	var msg: String = "当前暂无在研项目，且研发室尚无工程师；请先招募至少 1 名研发人员再启动立项。" if no_staff else "当前暂无在研项目 · 按下方步骤完成赛道、规格与团队配置，或在任意一步直接点击底栏立项。"
	var lbl: Label = UiWidgets.make_label(msg, 12, ThemeFactory.COL_AMBER_HOVER if no_staff else ThemeFactory.COL_TEXT_SUB, no_staff)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.tooltip_text = msg
	hb.add_child(lbl)

	if no_staff and on_goto_hire.is_valid():
		var b_hire: Button = Button.new()
		b_hire.text = "前往招研发 →"
		b_hire.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(26.0))
		UiWidgets.style_console_key(b_hire, true, ThemeFactory.COL_GOLD, true)
		b_hire.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		b_hire.pressed.connect(on_goto_hire)
		hb.add_child(b_hire)


static func _build_no_categories_empty_state(body: VBoxContainer, setup_v: VBoxContainer, retired_cats: Array) -> void:
	var card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
		ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_PRIMARY, Color(0.24, 0.34, 0.46, 0.04), false, ThemeFactory.CARD_PAD_X, 10
	)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	setup_v.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	vb.add_child(UiWidgets.make_empty_state(
		"当前暂无可立项赛道",
		"已解锁品类均已进入退市周期，请推进月份等待新时代技术品类解锁，或前往【自研图鉴与专利】运营现有在售产品。",
		"blueprint",
		true
	))
	if not retired_cats.is_empty():
		_build_retired_tracks_strip(vb, retired_cats)

	var launch_row: HBoxContainer = HBoxContainer.new()
	launch_row.name = "RDLaunchAction"
	launch_row.add_theme_constant_override("separation", 10)
	body.add_child(launch_row)
	var hint_l: Label = UiWidgets.make_label("暂无开放赛道可立项，请推进月份关注新时代技术解锁。", 12, ThemeFactory.COL_TEXT_SUB)
	hint_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	launch_row.add_child(hint_l)
	var b_wait: Button = Button.new()
	b_wait.text = "暂无开放赛道"
	b_wait.disabled = true
	b_wait.custom_minimum_size = Vector2(148, ThemeFactory.eff_btn_height(32.0))
	ThemeFactory.style_role_button(b_wait, "secondary", 6)
	ThemeFactory.apply_disabled_state(b_wait)
	launch_row.add_child(b_wait)


static func _build_stepper_bar(
	parent: VBoxContainer,
	vp_w: float,
	step_btns: Array[Button],
	on_step_jump: Callable,
	on_toggle_mode: Callable
) -> void:
	var bar: PanelContainer = PanelContainer.new()
	bar.name = "RdWizardStepperBar"
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 9, 1, 10, 5, 0))
	parent.add_child(bar)

	var wide_bar: bool = vp_w >= 780.0 and not (ThemeFactory.touch_mode_active and vp_w < 890.0)
	var outer: BoxContainer = HBoxContainer.new() if wide_bar else VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	bar.add_child(outer)

	var steps_row: HBoxContainer = HBoxContainer.new()
	steps_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	steps_row.add_theme_constant_override("separation", 6)
	outer.add_child(steps_row)

	for i: int in range(STEP_TITLES.size()):
		if i > 0:
			var arrow: Label = UiWidgets.make_label("→", 12, ThemeFactory.COL_MUTED, true)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			steps_row.add_child(arrow)
		var sb_btn: Button = Button.new()
		sb_btn.name = "RdWizardStepBtn%d" % i
		sb_btn.text = STEP_TITLES[i]
		sb_btn.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
		sb_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sb_btn.focus_mode = Control.FOCUS_NONE
		sb_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sb_btn.tooltip_text = "点击直接跳转至：%s" % STEP_TITLES[i]
		var idx_cap: int = i
		sb_btn.pressed.connect(func() -> void: on_step_jump.call(idx_cap))
		steps_row.add_child(sb_btn)
		step_btns.append(sb_btn)

	# 右上角一键切换开关「三步向导 | 单页快配」
	var mode_pill: PanelContainer = PanelContainer.new()
	mode_pill.size_flags_horizontal = Control.SIZE_SHRINK_END if wide_bar else Control.SIZE_SHRINK_BEGIN
	mode_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mode_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 8, 1, 3, 3, 0))
	outer.add_child(mode_pill)

	var mode_h: HBoxContainer = HBoxContainer.new()
	mode_h.add_theme_constant_override("separation", 3)
	mode_pill.add_child(mode_h)

	var b_wiz: Button = Button.new()
	b_wiz.name = "RdModeWizardBtn"
	b_wiz.text = "三步向导"
	b_wiz.tooltip_text = "分步聚焦：先选赛道 → 再配三轴与雷达 → 最后定主程与预算"
	b_wiz.custom_minimum_size = Vector2(74, ThemeFactory.eff_btn_height(24.0))
	_style_mode_switch_btn(b_wiz, wizard_mode)
	b_wiz.pressed.connect(func() -> void: on_toggle_mode.call(true))
	mode_h.add_child(b_wiz)

	var b_fast: Button = Button.new()
	b_fast.name = "RdModeFastBtn"
	b_fast.text = "单页快配"
	b_fast.tooltip_text = "老玩家效率模式：左右双栏同屏配置全部立项参数"
	b_fast.custom_minimum_size = Vector2(74, ThemeFactory.eff_btn_height(24.0))
	_style_mode_switch_btn(b_fast, not wizard_mode)
	b_fast.pressed.connect(func() -> void: on_toggle_mode.call(false))
	mode_h.add_child(b_fast)

	_style_step_buttons(step_btns, wizard_step, wizard_mode)


static func _style_mode_switch_btn(btn: Button, active: bool) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	if active:
		var sb_a: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_PRIMARY, 6, 1, 10, 3, 0)
		sb_a.border_width_bottom = 2
		btn.add_theme_stylebox_override("normal", sb_a)
		btn.add_theme_stylebox_override("hover", sb_a)
		btn.add_theme_stylebox_override("pressed", sb_a)
		btn.add_theme_color_override("font_color", ThemeFactory.COL_PRIMARY)
		btn.add_theme_color_override("font_hover_color", ThemeFactory.COL_PRIMARY_HOVER)
		btn.add_theme_color_override("font_pressed_color", ThemeFactory.COL_PRIMARY_HOVER)
	else:
		var sb_n: StyleBoxFlat = ThemeFactory.make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 6, 0, 10, 3, 0)
		var sb_h: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_HOVER, ThemeFactory.COL_BORDER_LIGHT, 6, 1, 10, 3, 0)
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_h)
		btn.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_SUB)
		btn.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT)
		btn.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT)


static func _style_step_buttons(step_btns: Array[Button], active_step: int, is_wizard: bool) -> void:
	for i: int in range(step_btns.size()):
		var btn: Button = step_btns[i]
		btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
		btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		var is_cur: bool = is_wizard and i == active_step
		var is_done: bool = is_wizard and i < active_step
		btn.text = ("✓ " + STEP_TITLES[i]) if is_done else STEP_TITLES[i]
		if is_cur:
			var sb_cur: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, 7, 1, 12, 4, 0)
			var sb_cur_h: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_HOVER, ThemeFactory.COL_PRIMARY_HOVER, 7, 1, 12, 4, 0)
			btn.add_theme_stylebox_override("normal", sb_cur)
			btn.add_theme_stylebox_override("hover", sb_cur_h)
			btn.add_theme_stylebox_override("pressed", sb_cur_h)
			btn.add_theme_color_override("font_color", Color.WHITE)
			btn.add_theme_color_override("font_hover_color", Color.WHITE)
			btn.add_theme_color_override("font_pressed_color", Color.WHITE)
		elif is_done:
			var sb_dn: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_POSITIVE_BORDER, 7, 1, 11, 4, 0)
			var sb_dn_h: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY, 7, 1, 11, 4, 0)
			btn.add_theme_stylebox_override("normal", sb_dn)
			btn.add_theme_stylebox_override("hover", sb_dn_h)
			btn.add_theme_stylebox_override("pressed", sb_dn_h)
			btn.add_theme_color_override("font_color", ThemeFactory.COL_GREEN_DARK)
			btn.add_theme_color_override("font_hover_color", ThemeFactory.COL_PRIMARY_HOVER)
			btn.add_theme_color_override("font_pressed_color", ThemeFactory.COL_PRIMARY_HOVER)
		else:
			var sb_id: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 7, 1, 11, 4, 0)
			var sb_id_h: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_HOVER, ThemeFactory.COL_AGENCY_BORDER, 7, 1, 11, 4, 0)
			btn.add_theme_stylebox_override("normal", sb_id)
			btn.add_theme_stylebox_override("hover", sb_id_h)
			btn.add_theme_stylebox_override("pressed", sb_id_h)
			btn.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_SUB)
			btn.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT)
			btn.add_theme_color_override("font_pressed_color", ThemeFactory.COL_TEXT)


static func _apply_wizard_step_visibility(step_panes: Array[Control], step_btns: Array[Button], active_step: int) -> void:
	for i: int in range(step_panes.size()):
		if is_instance_valid(step_panes[i]):
			step_panes[i].visible = (i == active_step)
	_style_step_buttons(step_btns, active_step, true)


static func _render_wizard_deck(
	setup_v: VBoxContainer,
	ctx: Dictionary,
	two_col: bool,
	step_panes: Array[Control],
	step_btns: Array[Button],
	on_step_jump: Callable
) -> CheckBox:
	var deck: VBoxContainer = VBoxContainer.new()
	deck.name = "RdWizardDeck"
	deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.add_theme_constant_override("separation", 8)
	setup_v.add_child(deck)

	var sel_cat: Dictionary = ctx["sel_cat"] as Dictionary
	var data: DataLoader = ctx["data"] as DataLoader
	var avail_cats: Array = ctx["avail_cats"] as Array
	var kind_s: String = String(ctx["kind_s"])

	# ---------------- Step 1: ① 选赛道 ----------------
	var step0_card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
		ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_PRIMARY, Color(0.24, 0.34, 0.46, 0.04), false, ThemeFactory.CARD_PAD_X, 8
	)
	step0_card.name = "RdWizardStep0"
	step0_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.add_child(step0_card)
	step_panes.append(step0_card)

	var s0_v: VBoxContainer = VBoxContainer.new()
	s0_v.add_theme_constant_override("separation", 8)
	step0_card.add_child(s0_v)
	if not ctx.compact:
		s0_v.add_child(UiWidgets.make_dark_pine_header_bar(
			"赛道选择与规格打磨",
			"blueprint",
			"%d/%d 赛道开放 · 步骤 1/3" % [avail_cats.size(), data.categories.size()],
			ThemeFactory.FONT_SECTION
		))
	_build_track_grid_section(s0_v, ctx, two_col, true)
	_build_step_nav_row(s0_v, -1, 1, "已选定赛道，可进入下一步精调规格，或直接点击底栏立项", on_step_jump)

	# ---------------- Step 2: ② 三轴规格与雷达 ----------------
	var step1_card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
		ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_AGENCY, Color(0.18, 0.32, 0.50, 0.04), false, ThemeFactory.CARD_PAD_X, 8
	)
	step1_card.name = "RdWizardStep1"
	step1_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.add_child(step1_card)
	step_panes.append(step1_card)

	var s1_v: VBoxContainer = VBoxContainer.new()
	s1_v.add_theme_constant_override("separation", 7)
	step1_card.add_child(s1_v)
	var focus_budget: int = int(ctx["focus_budget"])
	s1_v.add_child(UiWidgets.make_dark_pine_header_bar(
		"三轴规格配点与五维蓝图",
		"blueprint",
		"%s · 配额 %d 点 · 步骤 2/3" % [String(sel_cat.get("name", "")), focus_budget],
		ThemeFactory.FONT_SECTION
	))
	_build_spec_and_radar_section(s1_v, ctx, true)
	_build_step_nav_row(s1_v, 0, 2, "代际配额 V1=10..V5+=18 · 倒三角为当前代际有效标尺", on_step_jump)

	# ---------------- Step 3: ③ 团队与预算 ----------------
	var step2_card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
		ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_GOLD if kind_s == "hardware" else ThemeFactory.COL_PRIMARY, Color(0.24, 0.34, 0.46, 0.04), false, ThemeFactory.CARD_PAD_X, 8
	)
	step2_card.name = "RdWizardStep2"
	step2_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.add_child(step2_card)
	step_panes.append(step2_card)

	var s2_v: VBoxContainer = VBoxContainer.new()
	s2_v.add_theme_constant_override("separation", 7)
	step2_card.add_child(s2_v)
	var lab_staff: Array = ctx["lab_staff"] as Array
	var tech_req: int = int(ctx["tech_req"])
	var lead_tech_v: int = int(ctx["lead_tech_v"])
	var req_hdr_s: String = "研发 %d人 · 门槛技%d%s · 步骤 3/3" % [lab_staff.size(), tech_req, (" ✓" if lead_tech_v >= tech_req else " 待补强")]
	s2_v.add_child(UiWidgets.make_dark_pine_header_bar("研发团队与立项测算", "talent", req_hdr_s, ThemeFactory.FONT_SECTION))
	var build_team_fn: Callable = ctx["build_team_section"] as Callable
	var cb_ret_ref: CheckBox = build_team_fn.call(s2_v, ctx) as CheckBox
	_build_step_nav_row(s2_v, 1, -1, "全部配置已就绪 · 在底栏输入产品名并点击「立项启动研发」", on_step_jump)

	_apply_wizard_step_visibility(step_panes, step_btns, wizard_step)
	return cb_ret_ref


static func _render_single_page(setup_v: VBoxContainer, ctx: Dictionary, two_col: bool) -> CheckBox:
	var data: DataLoader = ctx["data"] as DataLoader
	var avail_cats: Array = ctx["avail_cats"] as Array
	var lab_staff: Array = ctx["lab_staff"] as Array
	var kind_s: String = String(ctx["kind_s"])
	var tech_req: int = int(ctx["tech_req"])
	var lead_tech_v: int = int(ctx["lead_tech_v"])

	var workbench: BoxContainer = HBoxContainer.new() if two_col else VBoxContainer.new()
	workbench.name = "RdSinglePageWorkbench"
	workbench.add_theme_constant_override("separation", 10)
	setup_v.add_child(workbench)

	# 左栏：赛道选择 + 浅瓷蓝图雷达 + 三轴规格打磨
	var left_card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
		ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_PRIMARY, Color(0.24, 0.34, 0.46, 0.04), false, ThemeFactory.CARD_PAD_X, 6
	)
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.size_flags_stretch_ratio = 1.05
	workbench.add_child(left_card)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	left_card.add_child(lv)
	lv.add_child(UiWidgets.make_dark_pine_header_bar(
		"赛道选择与规格打磨", "blueprint", "%d/%d 赛道" % [avail_cats.size(), data.categories.size()], ThemeFactory.FONT_SECTION
	))
	_build_track_grid_section(lv, ctx, two_col, false)
	_build_spec_and_radar_section(lv, ctx, false)

	# 右栏：研发团队 + 测算 + 预算与路线
	var right_card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
		ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_GOLD if kind_s == "hardware" else ThemeFactory.COL_PRIMARY, Color(0.24, 0.34, 0.46, 0.04), false, ThemeFactory.CARD_PAD_X, 6
	)
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_stretch_ratio = 1.0
	workbench.add_child(right_card)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	right_card.add_child(rv)
	var req_hdr_s: String = "研发 %d人 · 门槛技%d%s" % [lab_staff.size(), tech_req, (" ✓" if lead_tech_v >= tech_req else " 待补强")]
	rv.add_child(UiWidgets.make_dark_pine_header_bar("研发团队与立项测算", "talent", req_hdr_s, ThemeFactory.FONT_SECTION))
	var build_team_fn: Callable = ctx["build_team_section"] as Callable
	return build_team_fn.call(rv, ctx) as CheckBox


static func _build_step_nav_row(parent: VBoxContainer, prev_step: int, next_step: int, hint_txt: String, on_step_jump: Callable) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	if prev_step >= 0:
		var b_prev: Button = Button.new()
		b_prev.text = "← 上一步：%s" % STEP_TITLES[prev_step].substr(2)
		b_prev.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
		UiWidgets.style_console_key(b_prev, false, ThemeFactory.COL_AGENCY, true)
		b_prev.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		var p_cap: int = prev_step
		b_prev.pressed.connect(func() -> void: on_step_jump.call(p_cap))
		row.add_child(b_prev)

	var hint_l: Label = UiWidgets.make_label(hint_txt, 12, ThemeFactory.COL_TEXT_SUB)
	hint_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_l.clip_text = true
	hint_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint_l.tooltip_text = hint_txt
	row.add_child(hint_l)

	if next_step >= 0:
		var b_next: Button = Button.new()
		b_next.text = "下一步：%s →" % STEP_TITLES[next_step].substr(2)
		b_next.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
		ThemeFactory.style_accent_button(b_next, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 7)
		b_next.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		var n_cap: int = next_step
		b_next.pressed.connect(func() -> void: on_step_jump.call(n_cap))
		row.add_child(b_next)


static func _build_track_grid_section(parent: VBoxContainer, ctx: Dictionary, two_col: bool, show_preview_card: bool) -> void:
	var state: GameState = ctx["state"] as GameState
	var avail_cats: Array = ctx["avail_cats"] as Array
	var retired_cats: Array = ctx["retired_cats"] as Array
	var active_cids: Dictionary = ctx["active_cids"] as Dictionary
	var sel_cat: Dictionary = ctx["sel_cat"] as Dictionary
	var on_select_cat: Callable = ctx["on_select_cat"] as Callable

	var cat_grid: GridContainer = GridContainer.new()
	cat_grid.name = "RdTrackGrid"
	if show_preview_card:
		cat_grid.columns = 4 if (two_col and avail_cats.size() > 6) else (3 if two_col else 2)
	else:
		cat_grid.columns = 3 if (not two_col or avail_cats.size() <= 6) else 4
	cat_grid.add_theme_constant_override("h_separation", 6)
	cat_grid.add_theme_constant_override("v_separation", 5)
	parent.add_child(cat_grid)

	for c_raw: Variant in avail_cats:
		var c: Dictionary = c_raw as Dictionary
		var cid: int = int(c["id"])
		var is_sel_c: bool = (not sel_cat.is_empty() and int(sel_cat["id"]) == cid)
		var is_hw_c: bool = String(c.get("kind", "software")) == "hardware"
		var lc_tile: Dictionary = OperationsSim.category_lifecycle(state, c)
		var is_declining: bool = String(lc_tile.get("phase", "alive")) == "decline"
		var raw_nm_c: String = String(c["name"]).split("/")[0].split("(")[0].split("与")[0]
		var short_nm: String = raw_nm_c.left(6) if raw_nm_c.length() <= 6 else raw_nm_c.replace("软件", "").left(6)
		var in_prog_c: bool = active_cids.has(cid)
		var cb: Button = Button.new()
		cb.text = "在研 · " + short_nm if in_prog_c else short_nm + (" ✓" if is_sel_c else "") + ((" ·%d月" % int(lc_tile.get("months_left", 0))) if is_declining else "")
		cb.icon = ThemeFactory.get_product_tex(cid)
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.add_theme_constant_override("icon_max_width", 18)
		cb.add_theme_constant_override("h_separation", 5)
		var kind_tip: String = "自研硬件 · 需代工或自建工厂" if is_hw_c else "自研软件 · 卖场直接压盘"
		var lc_tip: String = (" · ⚠ 赛道退潮中，剩 %d 个月退出市场（%s）" % [int(lc_tile.get("months_left", 0)), String(lc_tile.get("note", ""))]) if is_declining else ""
		var prog_tip: String = " · 已有项目在研，上市或中止后可再次立项" if in_prog_c else ""
		cb.tooltip_text = "%s（%s）%s%s" % [String(c["name"]), kind_tip, lc_tip, prog_tip]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.clip_text = true
		cb.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0 if show_preview_card else 28.0))
		ThemeFactory.style_segmented_tab(cb, is_sel_c and not in_prog_c, ThemeFactory.COL_PRIMARY, 8, 4)
		if in_prog_c:
			ThemeFactory.apply_disabled_state(cb)
		else:
			if not is_sel_c:
				cb.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER_LIGHT, 7, 1, 8, 4, 0))
				if is_declining:
					cb.add_theme_color_override("font_color", ThemeFactory.COL_AMBER_HOVER)
			cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			cb.pressed.connect(on_select_cat.bind(cid))
		cb.add_theme_font_override("font", ThemeFactory.get_bold_font())
		cb.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		cat_grid.add_child(cb)

	if not retired_cats.is_empty():
		_build_retired_tracks_strip(parent, retired_cats)

	if show_preview_card and not sel_cat.is_empty():
		_build_selected_track_preview(parent, ctx)


static func _build_retired_tracks_strip(parent: VBoxContainer, retired_cats: Array) -> void:
	var retired_names: PackedStringArray = PackedStringArray()
	var retired_tip: PackedStringArray = PackedStringArray()
	for rc_raw: Variant in retired_cats:
		var rc: Dictionary = rc_raw as Dictionary
		var sm_rc: int = int(rc.get("sunset_month", 0))
		retired_names.append("%s(%d退)" % [String(rc.get("name", "")).split("/")[0], 1984 + sm_rc / 12])
		retired_tip.append("%s：%s" % [String(rc.get("name", "")), String(rc.get("sunset_note", ""))])
	var strip: PanelContainer = PanelContainer.new()
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_MUTED, ThemeFactory.COL_BORDER_LIGHT, 7, 1, 8, 4, 0))
	parent.add_child(strip)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	strip.add_child(hb)
	hb.add_child(UiWidgets.make_badge("已退市 %d" % retired_cats.size(), ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB))
	var rl: Label = UiWidgets.make_label("历史退市赛道（不可新立项）：" + " · ".join(retired_names), 12, ThemeFactory.COL_MUTED)
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rl.tooltip_text = "\n".join(retired_tip)
	hb.add_child(rl)


static func _build_selected_track_preview(parent: VBoxContainer, ctx: Dictionary) -> void:
	var sel_cat: Dictionary = ctx["sel_cat"] as Dictionary
	var mkt_ci: Dictionary = ctx["mkt_ci"] as Dictionary
	var ag_exp_ui: Dictionary = ctx["ag_exp_ui"] as Dictionary
	var kind_s: String = String(ctx["kind_s"])
	var focus_budget: int = int(ctx["focus_budget"])
	var tech_req: int = int(ctx["tech_req"])
	var lead_tech_v: int = int(ctx["lead_tech_v"])
	var era_bench: String = String(ctx["era_bench"])
	var est_m_txt: String = String(ctx["est_m_txt"])
	var eff_dev_cost: int = int(ctx["eff_dev_cost"])

	var box: PanelContainer = PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_BAY_SOFT, ThemeFactory.COL_CARD_BORDER, 8, 1, 12, 8, 0)
	sb.border_width_left = 3
	sb.border_color = ThemeFactory.COL_AGENCY
	box.add_theme_stylebox_override("panel", sb)
	parent.add_child(box)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 5)
	box.add_child(pv)

	var top: HFlowContainer = HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 6)
	top.add_theme_constant_override("v_separation", 4)
	pv.add_child(top)
	top.add_child(UiWidgets.make_label("当前选中：%s" % String(sel_cat["name"]), 14, ThemeFactory.COL_TEXT, true))
	top.add_child(UiWidgets.make_badge(
		"自研硬件" if kind_s == "hardware" else "自研软件",
		ThemeFactory.COL_AMBER_SOFT if kind_s == "hardware" else ThemeFactory.COL_AGENCY_SOFT,
		ThemeFactory.COL_AMBER_HOVER if kind_s == "hardware" else ThemeFactory.COL_AGENCY_DARK
	))
	var ver_tag_s: String = String(ctx["version_label"])
	top.add_child(UiWidgets.make_badge(ver_tag_s, ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
	top.add_child(UiWidgets.make_badge(
		"三轴配额 %d 点" % focus_budget,
		ThemeFactory.COL_GREEN_SOFT if focus_budget > 10 else ThemeFactory.COL_SURFACE_ALT,
		ThemeFactory.COL_GREEN_DARK if focus_budget > 10 else ThemeFactory.COL_TEXT_SUB
	))
	var req_ok: bool = lead_tech_v >= tech_req
	top.add_child(UiWidgets.make_badge(
		"技术门槛 %d %s" % [tech_req, "✓达标" if req_ok else "待补强"],
		ThemeFactory.COL_GREEN_SOFT if req_ok else ThemeFactory.COL_AMBER_SOFT,
		ThemeFactory.COL_GREEN_DARK if req_ok else ThemeFactory.COL_AMBER_HOVER
	))

	var est_launch_d: String = String(ctx.get("est_launch_date", ""))
	var eta_meta_s: String = ("%s（预计%s上市）" % [est_m_txt, est_launch_d]) if not est_launch_d.is_empty() else est_m_txt
	var meta_s: String = "市场热度：%s（容量 %d） · 时代标尺：%s · 预估周期 %s · 起步预算 %s" % [
		String(mkt_ci.get("badge", "平稳")),
		int(mkt_ci.get("capacity", 0)),
		era_bench,
		eta_meta_s,
		ThemeFactory.fmt_compact_money(eff_dev_cost),
	]
	if int(ag_exp_ui.get("tier", 0)) > 0:
		meta_s += " · " + String(ag_exp_ui["label"])
	var meta_l: Label = UiWidgets.make_label(meta_s, 12, ThemeFactory.COL_TEXT_SUB)
	meta_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(meta_l)


static func _build_spec_and_radar_section(parent: VBoxContainer, ctx: Dictionary, spacious: bool) -> void:
	var state: GameState = ctx["state"] as GameState
	var sel_cat: Dictionary = ctx["sel_cat"] as Dictionary
	var dims: Array = ctx["dims"] as Array
	var pred: Dictionary = ctx["pred"] as Dictionary
	var mkt_ci: Dictionary = ctx["mkt_ci"] as Dictionary
	var eff_focus: Array = ctx["eff_focus"] as Array
	var focus_budget: int = int(ctx["focus_budget"])
	var next_ver: int = int(ctx.get("next_ver", pred.get("next_version", 1)))
	var eff_bench: Array = ctx.get("eff_bench", []) as Array
	if eff_bench.size() < 3:
		eff_bench = OperationsSim.effective_focus_benchmarks(sel_cat, next_ver, focus_budget)
	var radar_names: Array = ctx["radar_names"] as Array
	var radar_targets: Array = ctx["radar_targets"] as Array
	var radar_plan: Array = ctx["radar_plan"] as Array
	var radar_std: Array = ctx["radar_std"] as Array
	var lead_tech_v: int = int(ctx["lead_tech_v"])
	var plat_cnt_rd: int = int(ctx["plat_cnt_rd"])
	var tech_req: int = int(ctx["tech_req"])
	var mkt_mult_rd: float = float(ctx["mkt_mult_rd"])
	var era_bench: String = String(ctx["era_bench"])
	var on_set_focus: Callable = ctx["on_set_focus"] as Callable
	var on_adjust_focus: Callable = ctx["on_adjust_focus"] as Callable

	# 浅瓷冷灰五维蓝图卡（彻底移除深蓝撞色块，浅底高对比 + 左侧强调线）
	var radar_scope: PanelContainer = PanelContainer.new()
	radar_scope.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_BLUEPRINT_BG, ThemeFactory.COL_CARD_BORDER, 9, 1, 6, 5, 0)
	r_sb.border_width_left = 3
	r_sb.border_color = ThemeFactory.COL_AGENCY
	radar_scope.add_theme_stylebox_override("panel", r_sb)
	parent.add_child(radar_scope)

	var make_radar_fn: Callable = ctx["make_radar"] as Callable
	var radar: Control = make_radar_fn.call(radar_plan, radar_std, 148.0 if spacious else 110.0) as Control
	radar.tooltip_text = "五维蓝图方案 vs 赛道主流标尺\n外观易用=%s / 核心性能=%s / 稳定品质=%s（三大规格维立项投入刻度 1-8；赛道标尺取该赛道规格权重）\n技术拓展=主程技术力 %d + 技术平台加持 %d 座（赛道标尺=赛道技术门槛 %d）\n商业前景=赛道景气乘数 %.2f（赛道标尺=常态景气基准 1.00）" % [
		String(radar_names[0]) if radar_names.size() > 0 else "外观易用",
		String(radar_names[1]) if radar_names.size() > 1 else "核心性能",
		String(radar_names[2]) if radar_names.size() > 2 else "稳定品质",
		lead_tech_v,
		plat_cnt_rd,
		tech_req,
		mkt_mult_rd,
	]
	radar_scope.add_child(radar)

	# 赛道版本标尺条 + 一键贴合主流
	var ver_row: HBoxContainer = HBoxContainer.new()
	ver_row.add_theme_constant_override("separation", 8)
	parent.add_child(ver_row)
	var ver_tag_s: String = String(ctx["version_label"])
	var ver_tip: String = "%s · 市场 %s（容量 %d）\n代际研发配额：V1=10点 / V2=12点 / V3=14点 / V4=16点 / V5+=18点（有效标尺同步抬升为 10/11/13/14/16，达标不扣分，超效标解锁卖点特质）" % [
		String(pred.get("badge", "初代全新立项")), String(mkt_ci["badge"]), int(mkt_ci["capacity"])
	]
	var ver_info: VBoxContainer = VBoxContainer.new()
	ver_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ver_info.add_theme_constant_override("separation", 2)
	ver_info.tooltip_text = ver_tip
	ver_row.add_child(ver_info)
	var ver_top: HBoxContainer = HBoxContainer.new()
	ver_top.add_theme_constant_override("separation", 6)
	ver_info.add_child(ver_top)
	var ver_lbl: Label = UiWidgets.make_label("%s · %s" % [String(sel_cat["name"]), ver_tag_s], 13, ThemeFactory.COL_BRAND_NAVY, true)
	ver_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ver_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ver_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	ver_lbl.tooltip_text = ver_tip
	ver_top.add_child(ver_lbl)
	var pts_badge: PanelContainer = UiWidgets.make_badge(
		"配额 %d 点" % focus_budget,
		ThemeFactory.COL_GREEN_SOFT if focus_budget > 10 else ThemeFactory.COL_SURFACE_ALT,
		ThemeFactory.COL_GREEN_DARK if focus_budget > 10 else ThemeFactory.COL_TEXT_SUB
	)
	pts_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pts_badge.mouse_filter = Control.MOUSE_FILTER_PASS
	pts_badge.tooltip_text = ver_tip
	ver_top.add_child(pts_badge)
	var bench_lbl: Label = UiWidgets.make_label("标尺：%s" % era_bench, 12, ThemeFactory.COL_MUTED)
	bench_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bench_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bench_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	bench_lbl.tooltip_text = ver_tip
	ver_info.add_child(bench_lbl)

	if on_set_focus.is_valid() and radar_targets.size() >= 3:
		var b_fit: Button = Button.new()
		b_fit.text = "一键贴合主流"
		b_fit.custom_minimum_size = Vector2(96, ThemeFactory.eff_btn_height(28.0))
		b_fit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiWidgets.style_console_key(b_fit, false, ThemeFactory.COL_AMBER, true)
		b_fit.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		var tgt_copy: Array = OperationsSim.recommended_focus_for_category(sel_cat, focus_budget, next_ver)
		b_fit.pressed.connect(func() -> void: on_set_focus.call(tgt_copy))
		ver_row.add_child(b_fit)

	# 三轴权重刻度打磨器（代际配额 V1=10..V5+=18，单轴 1..8，倒三角同步当前代际有效标尺）
	var focus_total_rd: int = int(eff_focus[0]) + int(eff_focus[1]) + int(eff_focus[2])
	var min_axis_rd: int = maxi(1, focus_budget - 16)
	var max_axis_rd: int = mini(8, focus_budget - 2)
	var dim_cols: Array[Color] = [ThemeFactory.COL_AGENCY, ThemeFactory.COL_GREEN, ThemeFactory.COL_GOLD]
	var sliders_bay: PanelContainer = PanelContainer.new()
	sliders_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 10, 6 if spacious else 4))
	parent.add_child(sliders_bay)
	var sliders_v: VBoxContainer = VBoxContainer.new()
	sliders_v.add_theme_constant_override("separation", 5 if spacious else 2)
	sliders_bay.add_child(sliders_v)

	for i: int in range(mini(3, dims.size())):
		var d_it: Dictionary = dims[i] as Dictionary
		var raw_w: int = int(d_it["weight"])
		var mw: int = int(eff_bench[i]) if i < eff_bench.size() else raw_w
		var my_f: int = int(eff_focus[i])
		var dr: HBoxContainer = HBoxContainer.new()
		dr.add_theme_constant_override("separation", 6)
		sliders_v.add_child(dr)

		var dl: Label = UiWidgets.make_label("%s(标%d)" % [String(d_it["name"]), mw], 12, ThemeFactory.COL_TEXT, true)
		dl.custom_minimum_size = Vector2(108, 0)
		dl.clip_text = true
		if mw != raw_w:
			dl.tooltip_text = "%s：初代基准 %d → V%d 有效标尺 %d" % [String(d_it["name"]), raw_w, next_ver, mw]
		dr.add_child(dl)

		var b_m: Button = Button.new()
		b_m.text = "−"
		b_m.custom_minimum_size = Vector2(28, ThemeFactory.eff_btn_height(26.0))
		UiWidgets.style_console_key(b_m, false, ThemeFactory.COL_GOLD, true)
		b_m.add_theme_font_size_override("font_size", 14)
		b_m.disabled = my_f <= min_axis_rd
		var di: int = i
		b_m.pressed.connect(func() -> void:
			if on_set_focus.is_valid():
				on_set_focus.call(OperationsSim.adjust_focus_alloc(eff_focus, di, -1, focus_budget))
			else:
				on_adjust_focus.call(di, -1)
		)
		dr.add_child(b_m)

		dr.add_child(UiWidgets.SegmentedPipMeter.new(my_f, 8, dim_cols[i], mw))

		var b_p: Button = Button.new()
		b_p.text = "+"
		b_p.custom_minimum_size = Vector2(28, ThemeFactory.eff_btn_height(26.0))
		UiWidgets.style_console_key(b_p, false, ThemeFactory.COL_GOLD, true)
		b_p.add_theme_font_size_override("font_size", 14)
		b_p.disabled = my_f >= max_axis_rd
		b_p.pressed.connect(func() -> void:
			if on_set_focus.is_valid():
				on_set_focus.call(OperationsSim.adjust_focus_alloc(eff_focus, di, 1, focus_budget))
			else:
				on_adjust_focus.call(di, 1)
		)
		dr.add_child(b_p)

		var vl: Label = UiWidgets.make_label("%d/8" % my_f, 12, dim_cols[i].darkened(0.20), true)
		vl.custom_minimum_size = Vector2(28, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		dr.add_child(vl)

		var share_pct: int = int(round(float(my_f) / float(maxi(1, focus_total_rd)) * 100.0))
		var pl: Label = UiWidgets.make_label("%d%%" % share_pct, 12, dim_cols[i], true)
		pl.custom_minimum_size = Vector2(42, 0)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		dr.add_child(pl)

	var grade_s: String = OperationsSim.focus_grade_label(dims, eff_focus, next_ver, state, focus_budget)
	var tb_rd: Dictionary = OperationsSim.focus_trait_bonuses(eff_focus, next_ver, sel_cat, state, focus_budget)
	var pos_tag: String = String(tb_rd.get("trait_text", ""))
	if pos_tag.is_empty():
		var ax_th: Array = tb_rd.get("axis_thresholds", []) as Array
		if ax_th.size() >= 3:
			pos_tag = "均衡主流定位（各轴达 %d/%d/%d 解锁卖点）" % [int(ax_th[0]), int(ax_th[1]), int(ax_th[2])]
		else:
			pos_tag = "均衡主流定位（单轴≥%d解锁卖点）" % int(tb_rd.get("threshold", 5))
	var full_verdict_tip: String = "★ %s · %s" % [pos_tag, grade_s]
	var verdict_bar: PanelContainer = PanelContainer.new()
	verdict_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	verdict_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 9, 1, 10, 6))
	verdict_bar.tooltip_text = full_verdict_tip
	parent.add_child(verdict_bar)
	var verdict_hb: HBoxContainer = HBoxContainer.new()
	verdict_hb.add_theme_constant_override("separation", 8)
	verdict_bar.add_child(verdict_hb)
	var pos_lbl: Label = UiWidgets.make_label("★ " + pos_tag, 12, ThemeFactory.COL_GOLD_DARK, true)
	pos_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pos_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pos_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pos_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	pos_lbl.tooltip_text = full_verdict_tip
	verdict_hb.add_child(pos_lbl)
	var g_bg: Color = ThemeFactory.COL_GOLD if grade_s.begins_with("S+") else (ThemeFactory.COL_GREEN_SOFT if grade_s.begins_with("S") else (ThemeFactory.COL_AGENCY_SOFT if grade_s.begins_with("A") else ThemeFactory.COL_SURFACE_ALT))
	var g_fg: Color = ThemeFactory.COL_BRAND_NAVY if grade_s.begins_with("S+") else (ThemeFactory.COL_GREEN_DARK if grade_s.begins_with("S") else (ThemeFactory.COL_AGENCY_DARK if grade_s.begins_with("A") else ThemeFactory.COL_TEXT_SUB))
	var grade_badge: PanelContainer = UiWidgets.make_badge(grade_s, g_bg, g_fg)
	grade_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grade_badge.mouse_filter = Control.MOUSE_FILTER_PASS
	grade_badge.tooltip_text = full_verdict_tip
	verdict_hb.add_child(grade_badge)


static func _build_docked_launch_bar(body: VBoxContainer, ctx: Dictionary, cb_ret_ref: CheckBox) -> LineEdit:
	var state: GameState = ctx["state"] as GameState
	var data: DataLoader = ctx["data"] as DataLoader
	var max_rd: int = int(ctx["max_rd"])
	var sel_cat: Dictionary = ctx["sel_cat"] as Dictionary
	var sel_cid: int = int(ctx["sel_cid"])
	var lab_staff: Array = ctx["lab_staff"] as Array
	var lead_member: Dictionary = ctx["lead_member"] as Dictionary
	var eff_lead_id: int = int(ctx["eff_lead_id"])
	var eff_focus: Array = ctx["eff_focus"] as Array
	var eff_budget_tier: int = int(ctx["eff_budget_tier"])
	var eff_route: int = int(ctx["eff_route"])
	var eff_dev_cost: int = int(ctx["eff_dev_cost"])
	var est_m_txt: String = String(ctx["est_m_txt"])
	var fc: Dictionary = ctx["fc"] as Dictionary
	var has_pred: bool = bool(ctx["has_pred"])
	var retire_prev: bool = bool(ctx["retire_prev"])
	var name_draft: String = String(ctx["name_draft"])
	var on_name_changed: Callable = ctx["on_name_changed"] as Callable
	var on_notify: Callable = ctx["on_notify"] as Callable
	var on_guide_pulse: Callable = ctx["on_guide_pulse"] as Callable
	var on_clear_draft: Callable = ctx["on_clear_draft"] as Callable
	var on_goto_hire: Callable = ctx["on_goto_hire"] as Callable
	var on_goto_map: Callable = ctx["on_goto_map"] as Callable
	var on_launch_ok: Callable = ctx["on_launch_ok"] as Callable

	# 底部常驻汇总操作条（保持 RDLaunchAction 节点名供 GamePanels._dock_modal_action 置底固定）
	var dock_v: VBoxContainer = VBoxContainer.new()
	dock_v.name = "RDLaunchAction"
	dock_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_v.add_theme_constant_override("separation", 5)
	body.add_child(dock_v)

	# 实时汇总指标带：预计成品品质 · 研发预算 · 预计周期 · 建议售价 · 当前赛道/主程
	var est_low_i: int = int(fc.get("est_low", 60))
	var est_hi_i: int = int(fc.get("est_high", 72))
	var beat_ok: bool = bool(fc.get("beat_top", true))
	var est_price_i: int = int(fc.get("est_price", sel_cat.get("base_unit_price", 0)))
	var lead_nm: String = String(lead_member.get("name", "未指派")) if not lead_member.is_empty() else "未指派"
	var cat_short: String = String(sel_cat.get("name", "")).split("/")[0]

	var sum_strip: PanelContainer = PanelContainer.new()
	sum_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sum_strip.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_CARD_BORDER, 7, 1, 10, 4, 0))
	dock_v.add_child(sum_strip)

	var sum_h: HBoxContainer = HBoxContainer.new()
	sum_h.add_theme_constant_override("separation", 8)
	sum_strip.add_child(sum_h)

	sum_h.add_child(UiWidgets.make_label(
		"预计成品品质 %d–%d分" % [est_low_i, est_hi_i],
		12,
		ThemeFactory.COL_GREEN_DARK if beat_ok else ThemeFactory.COL_AMBER_HOVER,
		true
	))
	sum_h.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_CARD_BORDER, 14))
	sum_h.add_child(UiWidgets.make_label("预算 %s · 剩余 %s" % [ThemeFactory.fmt_money(eff_dev_cost), ThemeFactory.fmt_money(state.cash - eff_dev_cost)], 12, ThemeFactory.COL_TEXT, true))
	sum_h.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_CARD_BORDER, 14))
	sum_h.add_child(UiWidgets.make_label("周期 %s" % est_m_txt, 12, ThemeFactory.COL_TEXT_SUB, true))
	sum_h.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_CARD_BORDER, 14))
	if not ctx.compact:
		sum_h.add_child(UiWidgets.make_label("建议售价 %s" % ThemeFactory.fmt_money(est_price_i), 12, ThemeFactory.COL_PRIMARY, true))
		sum_h.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_CARD_BORDER, 14))
	var tail_txt: String = "赛道：%s · 主程：%s" % [cat_short, lead_nm]
	var tail_l: Label = UiWidgets.make_label(tail_txt, 12, ThemeFactory.COL_TEXT_SUB)
	tail_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tail_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tail_l.clip_text = true
	tail_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tail_l.tooltip_text = tail_txt
	sum_h.add_child(tail_l)

	# v3.7 硅谷待回传蓝图高亮提示 & 2013+ 软件订阅制 SaaS 切换条
	var has_sv_bp_ready: bool = false
	for bp_v in state.sv_blueprints:
		var bp_d: Dictionary = bp_v as Dictionary
		if int(bp_d.get("category_id", -1)) == sel_cid and bool(bp_d.get("ready", false)):
			has_sv_bp_ready = true
			break
	var saas_chk_ref: CheckButton = null
	if has_sv_bp_ready or OperationsSim.is_saas_eligible(state, sel_cid):
		var v37_row: HFlowContainer = HFlowContainer.new()
		v37_row.add_theme_constant_override("h_separation", 10)
		v37_row.add_theme_constant_override("v_separation", 4)
		dock_v.add_child(v37_row)
		if has_sv_bp_ready:
			v37_row.add_child(UiWidgets.make_badge("★ 硅谷蓝图待激活（立项起步 +15% · 品质上限加成）", ThemeFactory.COL_CITY_SV, Color.WHITE))
		if OperationsSim.is_saas_eligible(state, sel_cid):
			var chk_s: CheckButton = CheckButton.new()
			chk_s.text = "订阅制 SaaS 模式（0%盗版 · 13月起月付MRR · 须持续维保）"
			chk_s.button_pressed = false
			chk_s.mouse_filter = Control.MOUSE_FILTER_PASS
			chk_s.add_theme_font_size_override("font_size", 12)
			chk_s.add_theme_color_override("font_color", ThemeFactory.COL_BRAND_NAVY)
			v37_row.add_child(chk_s)
			saas_chk_ref = chk_s

	# 命名输入框 + 立项主按钮
	var launch_row: HBoxContainer = HBoxContainer.new()
	launch_row.add_theme_constant_override("separation", 10)
	dock_v.add_child(launch_row)

	var rd_name_edit: LineEdit = LineEdit.new()
	rd_name_edit.text = name_draft
	rd_name_edit.placeholder_text = "产品名称：自定义产品代号（留空按时代自动命名）"
	rd_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rd_name_edit.add_theme_stylebox_override("normal", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER, 10, 6))
	rd_name_edit.add_theme_stylebox_override("focus", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_PRIMARY, 10, 6))
	rd_name_edit.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	rd_name_edit.add_theme_color_override("font_placeholder_color", ThemeFactory.COL_MUTED)
	rd_name_edit.add_theme_color_override("caret_color", ThemeFactory.COL_PRIMARY)
	rd_name_edit.text_changed.connect(func(nt: String) -> void: on_name_changed.call(nt))
	launch_row.add_child(rd_name_edit)

	var slots_full_rd: bool = state.active_projects.size() >= max_rd
	var go_txt: String = "先去招募研发工程师 →" if lab_staff.is_empty() else (
		"并行槽已满 (%d/%d) · 前往选址扩建 →" % [state.active_projects.size(), max_rd] if slots_full_rd else "立项启动研发（%s）" % ThemeFactory.fmt_money(eff_dev_cost)
	)
	var go_btn: Button = UiWidgets.make_icon_button(go_txt, "estate" if (slots_full_rd and not lab_staff.is_empty()) else "research", 224)
	if lab_staff.is_empty() and on_goto_hire.is_valid():
		ThemeFactory.style_role_button(go_btn, "gold", 6)
		go_btn.tooltip_text = "研发实验室当前暂无技术人员，点击直接前往【海淀人才市场】招募研发工程师"
		go_btn.pressed.connect(func() -> void: on_goto_hire.call())
	elif slots_full_rd:
		ThemeFactory.style_role_button(go_btn, "gold", 6)
		go_btn.tooltip_text = "当前并行研发槽位已满（%d/%d），前往 3D 地图租入或购置独立研发中心即可扩充并行上限" % [state.active_projects.size(), max_rd]
		if on_goto_map.is_valid():
			go_btn.pressed.connect(func() -> void: on_goto_map.call("lab"))
		else:
			go_btn.disabled = true
			ThemeFactory.apply_disabled_state(go_btn)
	else:
		ThemeFactory.style_role_button(go_btn, "positive", 6)
		UiWidgets.apply_affordability(go_btn, state.cash, eff_dev_cost)
		if go_btn.disabled:
			ThemeFactory.apply_disabled_state(go_btn)
		on_guide_pulse.call(go_btn, "start_project")
		var edit_ref: LineEdit = rd_name_edit
		var ret_cap: bool = retire_prev and has_pred
		var bt_launch: int = eff_budget_tier
		var rt_launch: int = eff_route
		go_btn.pressed.connect(func() -> void:
			var nm: String = edit_ref.text if is_instance_valid(edit_ref) else name_draft
			var eff_retire: bool = (cb_ret_ref.button_pressed if is_instance_valid(cb_ret_ref) else ret_cap) and has_pred
			var eff_biz_m: String = "saas" if (saas_chk_ref != null and is_instance_valid(saas_chk_ref) and saas_chk_ref.button_pressed) else "buyout"
			var res_rd: Dictionary = OperationsSim.start_project(state, data, sel_cid, nm, eff_focus, eff_lead_id, eff_retire, bt_launch, rt_launch, eff_biz_m)
			if bool(res_rd.get("ok", false)):
				if on_launch_ok.is_valid():
					on_launch_ok.call()
				wizard_step = 0
				on_clear_draft.call()
			on_notify.call(res_rd)
		)
	launch_row.add_child(go_btn)
	return rd_name_edit
