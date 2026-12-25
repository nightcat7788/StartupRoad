class_name ResearchSetupView
extends RefCounted

# 研发中心子视图：在研项目开发舱与立项数据准备层（立项向导/单页快配 UI 委托 ResearchWizardView，Design System v3.2 零裸色值）

const LEAD_PAGE_SIZE: int = 4
static var lead_page_index: int = 0
static var setup_mode: String = "active"
static var _prev_show_workbench: bool = false


static func reset_view_state() -> void:
	lead_page_index = 0
	setup_mode = "active"
	_prev_show_workbench = false
	ResearchWizardView.reset_step()


static func _busy_lead_ids(state: GameState, exclude_proj_id: int = -1) -> Dictionary:
	var busy: Dictionary = {}
	for ap_raw: Variant in state.active_projects:
		var ap: Dictionary = ap_raw as Dictionary
		if int(ap.get("id", -1)) == exclude_proj_id:
			continue
		var lid: int = int(ap.get("lead_talent_id", -1))
		if lid >= 0:
			busy[lid] = true
	return busy


static func _sorted_lab_candidates(state: GameState, lab_staff: Array, cid: int, kind_s: String, busy_ids: Dictionary) -> Array:
	var out: Array = lab_staff.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = _lead_rank_score(state, a, cid, kind_s, busy_ids)
		var sb: int = _lead_rank_score(state, b, cid, kind_s, busy_ids)
		if sa != sb:
			return sa > sb
		return int(a.get("id", 0)) < int(b.get("id", 0))
	)
	return out


static func _lead_rank_score(state: GameState, m: Dictionary, cid: int, kind_s: String, busy_ids: Dictionary) -> int:
	var mid: int = int(m.get("id", -1))
	var sc: int = int(m.get("tech_skill", 60))
	if TalentSim.is_lead_category_specialist(m, cid):
		sc += 30
	if String(m.get("role", "")) == kind_s:
		sc += 15
	if TalentSim.executive_role_of(state, mid) == "cto":
		sc += 12
	if bool(m.get("legendary", false)):
		sc += 8
	if busy_ids.has(mid):
		sc -= 45
	return sc


static func _lead_option_label(state: GameState, m: Dictionary, cid: int, kind_s: String, busy_ids: Dictionary) -> String:
	var mid: int = int(m.get("id", -1))
	var tags: PackedStringArray = PackedStringArray()
	if TalentSim.executive_role_of(state, mid) == "cto":
		tags.append("CTO")
	if TalentSim.is_lead_category_specialist(m, cid):
		tags.append("专精")
	elif String(m.get("role", "")) == kind_s:
		tags.append("对口")
	if busy_ids.has(mid):
		tags.append("在研中")
	var tag_s: String = (" [%s]" % "·".join(tags)) if not tags.is_empty() else ""
	return "%s · 技%d%s" % [String(m.get("name", "")), int(m.get("tech_skill", 60)), tag_s]


static func make_lead_option_button(
	state: GameState,
	candidates: Array,
	selected_id: int,
	cid: int,
	kind_s: String,
	busy_ids: Dictionary,
	on_pick: Callable,
	min_w: float = 176.0,
	ctrl_name: String = ""
) -> OptionButton:
	var opt: OptionButton = OptionButton.new()
	if not ctrl_name.is_empty():
		opt.name = ctrl_name
	var sel_idx: int = -1
	for i: int in range(candidates.size()):
		var m: Dictionary = candidates[i] as Dictionary
		var mid: int = int(m.get("id", -1))
		opt.add_item(_lead_option_label(state, m, cid, kind_s, busy_ids), mid)
		if mid == selected_id:
			sel_idx = i
	if sel_idx >= 0:
		opt.select(sel_idx)
	elif candidates.size() > 0:
		opt.select(0)
	opt.custom_minimum_size = Vector2(min_w, ThemeFactory.eff_btn_height(28.0))
	opt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	opt.clip_text = true
	opt.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	opt.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	opt.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT)
	opt.add_theme_color_override("font_pressed_color", ThemeFactory.COL_PRIMARY_HOVER)
	opt.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_GOLD, 7, 1, 9, 4))
	opt.add_theme_stylebox_override("hover", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_HOVER, ThemeFactory.COL_PRIMARY, 7, 1, 9, 4))
	opt.add_theme_stylebox_override("pressed", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY_HOVER, 7, 1, 9, 4))
	var pop: PopupMenu = opt.get_popup()
	pop.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	pop.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	pop.add_theme_color_override("font_hover_color", ThemeFactory.COL_PRIMARY_HOVER)
	pop.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER, 7, 1, 8, 6))
	pop.add_theme_stylebox_override("hover", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY, 7, 1, 8, 6))
	opt.item_selected.connect(func(idx: int) -> void:
		var tid_pick: int = opt.get_item_id(idx)
		if on_pick.is_valid():
			on_pick.call(tid_pick, idx)
	)
	UiWidgets.attach_crisp_popup(opt, ThemeFactory.COL_PRIMARY)
	return opt


static func make_blueprint_radar(p_plan: Array, p_std: Array, min_h: float = 110.0) -> Control:
	var radar: BlueprintRadar5 = BlueprintRadar5.new()
	radar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	radar.custom_minimum_size = Vector2(280, min_h)
	radar.set_profile(p_plan, p_std)
	return radar


# 立项浅瓷冷灰五维雷达（外观易用 / 核心性能 / 稳定品质 / 技术拓展 / 商业前景）
# 浅瓷工程底网 + 钢蓝赛道标尺 + 鎏金蓝图方案 + 预分配顶点缓冲（零逐帧堆分配）
class BlueprintRadar5 extends Control:
	const AXIS_COUNT: int = 5
	const RING_LEVELS: Array[float] = [0.34, 0.67, 1.0]
	var axes: PackedStringArray = PackedStringArray(["外观易用", "核心性能", "稳定品质", "技术拓展", "商业前景"])
	var plan_values: PackedFloat32Array = PackedFloat32Array([50.0, 50.0, 50.0, 50.0, 50.0])
	var std_values: PackedFloat32Array = PackedFloat32Array([50.0, 50.0, 50.0, 50.0, 50.0])
	var _unit_dirs: PackedVector2Array = PackedVector2Array()
	var _ring_buf: PackedVector2Array = PackedVector2Array()
	var _outer_poly: PackedVector2Array = PackedVector2Array()
	var _std_poly: PackedVector2Array = PackedVector2Array()
	var _std_closed: PackedVector2Array = PackedVector2Array()
	var _plan_poly: PackedVector2Array = PackedVector2Array()
	var _plan_closed: PackedVector2Array = PackedVector2Array()

	func _init() -> void:
		custom_minimum_size = Vector2(280, 110)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS
		_unit_dirs.resize(AXIS_COUNT)
		for i: int in range(AXIS_COUNT):
			var ang: float = -PI * 0.5 + float(i) * TAU / float(AXIS_COUNT)
			_unit_dirs[i] = Vector2(cos(ang), sin(ang))
		_ring_buf.resize(AXIS_COUNT + 1)
		_outer_poly.resize(AXIS_COUNT)
		_std_poly.resize(AXIS_COUNT)
		_std_closed.resize(AXIS_COUNT + 1)
		_plan_poly.resize(AXIS_COUNT)
		_plan_closed.resize(AXIS_COUNT + 1)

	func set_profile(p_plan: Array, p_std: Array) -> void:
		for i: int in range(AXIS_COUNT):
			if i < p_plan.size():
				plan_values[i] = float(p_plan[i])
			if i < p_std.size():
				std_values[i] = float(p_std[i])
		queue_redraw()

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var w: float = size.x
		var h: float = size.y
		if w < 20.0 or h < 20.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.COL_BLUEPRINT_BG, true)
		var gcol: Color = ThemeFactory.COL_BLUEPRINT_LINE
		gcol.a = 0.12
		var gx: float = 18.0
		while gx < w - 4.0:
			draw_line(Vector2(gx, 3.0), Vector2(gx, h - 3.0), gcol, 1.0)
			gx += 18.0
		var gy: float = 18.0
		while gy < h - 4.0:
			draw_line(Vector2(3.0, gy), Vector2(w - 3.0, gy), gcol, 1.0)
			gy += 18.0

		var ctr: Vector2 = Vector2(w * 0.50, h * 0.54)
		var rad: float = minf(w * 0.27, h * 0.34)
		var ring_c: Color = ThemeFactory.COL_BLUEPRINT_LINE
		for lv_idx: int in range(RING_LEVELS.size()):
			var lv: float = RING_LEVELS[lv_idx]
			for i: int in range(AXIS_COUNT):
				var rp: Vector2 = ctr + _unit_dirs[i] * (rad * lv)
				_ring_buf[i] = rp
				if lv_idx == RING_LEVELS.size() - 1:
					_outer_poly[i] = rp
			_ring_buf[AXIS_COUNT] = _ring_buf[0]
			if lv_idx == RING_LEVELS.size() - 1:
				var outer_fill: Color = ThemeFactory.COL_SURFACE_RAISED
				outer_fill.a = 0.72
				draw_colored_polygon(_outer_poly, outer_fill)
			draw_polyline(_ring_buf, ring_c, 1.0, true)
		for i: int in range(AXIS_COUNT):
			draw_line(ctr, ctr + _unit_dirs[i] * rad, ring_c, 1.0)

		for i: int in range(AXIS_COUNT):
			var sp: Vector2 = ctr + _unit_dirs[i] * (rad * clampf(std_values[i] / 100.0, 0.08, 1.0))
			_std_poly[i] = sp
			_std_closed[i] = sp
		_std_closed[AXIS_COUNT] = _std_poly[0]
		var std_fill: Color = ThemeFactory.COL_AGENCY
		std_fill.a = 0.08
		draw_colored_polygon(_std_poly, std_fill)
		draw_polyline(_std_closed, ThemeFactory.COL_AGENCY, 1.8, true)

		for i: int in range(AXIS_COUNT):
			var pp: Vector2 = ctr + _unit_dirs[i] * (rad * clampf(plan_values[i] / 100.0, 0.08, 1.0))
			_plan_poly[i] = pp
			_plan_closed[i] = pp
		_plan_closed[AXIS_COUNT] = _plan_poly[0]
		var fill_c: Color = ThemeFactory.COL_GOLD
		fill_c.a = 0.22
		draw_colored_polygon(_plan_poly, fill_c)
		draw_polyline(_plan_closed, ThemeFactory.COL_GOLD, 2.4, true)
		for i: int in range(AXIS_COUNT):
			var pt: Vector2 = _plan_poly[i]
			draw_circle(pt, 4.0, ThemeFactory.COL_SURFACE_RAISED)
			draw_circle(pt, 2.7, ThemeFactory.COL_GOLD)

		var label_c: Color = ThemeFactory.COL_TEXT
		for i: int in range(AXIS_COUNT):
			var dir2: Vector2 = _unit_dirs[i]
			var ax_s: String = axes[i]
			var lsz: Vector2 = bf.get_string_size(ax_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			var push_r: float = rad + (12.0 if i == 0 else 20.0)
			var lp: Vector2 = ctr + dir2 * push_r
			var off: Vector2 = Vector2(-lsz.x * 0.5, 0.0)
			if i == 1:
				off = Vector2(4.0, 4.0)
			elif i == 2:
				off = Vector2(2.0, 2.0)
			elif i == 3:
				off = Vector2(-lsz.x - 2.0, 2.0)
			elif i == 4:
				off = Vector2(-lsz.x - 4.0, 4.0)
			var draw_p: Vector2 = lp + off
			draw_p.x = clampf(draw_p.x, 6.0, maxf(6.0, w - lsz.x - 6.0))
			draw_p.y = clampf(draw_p.y, 13.0, maxf(13.0, h - 6.0))
			draw_string(bf, draw_p, ax_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, label_c)

		draw_string(bf, Vector2(8.0, size.y - 7.0), "金:蓝图方案", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_GOLD_DARK)
		var lg: String = "蓝:赛道标尺"
		draw_string(bf, Vector2(size.x - bf.get_string_size(lg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x - 8.0, size.y - 7.0), lg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_AGENCY_DARK)


class _RdMilestoneBar extends Control:
	var pct: float = 0.0
	var accent: Color = ThemeFactory.COL_PRIMARY
	var _track_sb: StyleBoxFlat
	var _fill_sb: StyleBoxFlat

	func _init(p_pct: float, p_accent: Color = ThemeFactory.COL_PRIMARY) -> void:
		pct = clampf(p_pct, 0.0, 100.0)
		accent = p_accent
		custom_minimum_size = Vector2(160, 26)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_track_sb = ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 5, 1, 0, 0)
		_fill_sb = ThemeFactory.make_box(accent, Color(0, 0, 0, 0), 4, 0, 0, 0)

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var by: float = 2.0
		var bh: float = 8.0
		var bw: float = maxf(60.0, size.x)
		draw_style_box(_track_sb, Rect2(0, by, bw, bh))
		var fw: float = bw * (pct / 100.0)
		if fw > 2.0:
			draw_style_box(_fill_sb, Rect2(1, by + 1, maxf(2.0, fw - 2.0), bh - 2.0))
			draw_rect(Rect2(2, by + 2, maxf(1.0, fw - 4.0), 2.0), accent.lightened(0.22), true)
		for k: int in range(1, 10):
			var kx: float = bw * (float(k) / 10.0)
			draw_line(Vector2(kx, by + 1), Vector2(kx, by + bh - 1), ThemeFactory.COL_BLUEPRINT_LINE, 1.0)
		var mx: float = bw * 0.80
		var m_col: Color = ThemeFactory.COL_AMBER_HOVER if pct >= 80.0 else ThemeFactory.COL_MUTED
		draw_line(Vector2(mx, by - 1), Vector2(mx, by + bh + 1), m_col, 1.5)
		draw_string(bf, Vector2(mx - 18.0, by + bh + 13.0), "80%封测", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, m_col)
		draw_string(bf, Vector2(bw - 46.0, by + bh + 13.0), "100%发售", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_GREEN_DARK)


static func render(
	body: VBoxContainer, state: GameState, data: DataLoader, max_rd: int, selected_cat: int,
	focus_alloc: Array, name_draft: String, lead_id: int, retire_prev: bool, budget_tier: int,
	rd_route: int, on_select_cat: Callable, on_adjust_focus: Callable, on_name_changed: Callable,
	on_select_lead: Callable, on_toggle_retire: Callable, on_notify: Callable,
	on_guide_pulse: Callable, on_clear_draft: Callable, on_set_focus: Callable,
	on_select_budget: Callable, on_select_route: Callable, on_goto_hire: Callable,
	on_goto_map: Callable = Callable()
) -> LineEdit:
	var lab_staff: Array = []
	for m_raw: Variant in state.staff:
		var m: Dictionary = m_raw as Dictionary
		if String(m.get("room", "")) == "lab":
			lab_staff.append(m)

	var setup_margin: MarginContainer = MarginContainer.new()
	setup_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	setup_margin.add_theme_constant_override("margin_right", 6)
	body.add_child(setup_margin)
	var setup_v: VBoxContainer = VBoxContainer.new()
	setup_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	setup_v.add_theme_constant_override("separation", 7)
	setup_margin.add_child(setup_v)

	var avail_cats: Array = OperationsSim.rd_open_categories(state, data)
	var active_n: int = state.active_projects.size()
	var show_workbench: bool = (active_n == 0) or (active_n < max_rd and setup_mode == "new")
	if show_workbench and not _prev_show_workbench:
		ResearchWizardView.reset_step()
	_prev_show_workbench = show_workbench

	var active_cids: Dictionary = {}
	for ap_raw: Variant in state.active_projects:
		active_cids[int((ap_raw as Dictionary).get("category_id", -1))] = true
	var to_active := func() -> void:
		setup_mode = "active"
		on_select_lead.call(lead_id)
	var to_new := func() -> void:
		setup_mode = "new"
		lead_page_index = 0
		if active_cids.has(selected_cat):
			for cat in avail_cats:
				var cid := int(cat["id"])
				if not active_cids.has(cid):
					on_select_cat.call(cid)
					return
		on_select_lead.call(-1)
	if active_n > 0:
		ResearchPanel.build_rd_slot_switcher(setup_v, state, max_rd, show_workbench, lab_staff, to_active, to_new)

	if not show_workbench:
		_render_active_projects(setup_v, state, data, lab_staff, on_notify)
		if active_n >= max_rd and active_n <= 2:
			var cap_bay: PanelContainer = PanelContainer.new()
			cap_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 12, 10))
			setup_v.add_child(cap_bay)
			var cap_v: VBoxContainer = VBoxContainer.new()
			cap_v.add_theme_constant_override("separation", 6)
			cap_bay.add_child(cap_v)
			var lab_lv: int = EstateSim.facility_level(state, "lab")
			var lab_b: Dictionary = EstateSim.facility_bonuses(state)
			var avg_tech: int = 0
			for ls_raw in lab_staff:
				avg_tech += int((ls_raw as Dictionary).get("tech_skill", 50))
			if not lab_staff.is_empty():
				avg_tech = int(round(float(avg_tech) / float(lab_staff.size())))
			var cap_hdr: HBoxContainer = HBoxContainer.new()
			cap_hdr.add_theme_constant_override("separation", 8)
			cap_v.add_child(cap_hdr)
			cap_hdr.add_child(UiWidgets.make_label("研发能力与多线扩槽概览", ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_BRAND_NAVY, true))
			cap_hdr.add_child(UiWidgets.make_badge("在岗研发 %d 人 · 均技 %d" % [lab_staff.size(), avg_tech], ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
			cap_hdr.add_child(UiWidgets.make_badge("实验室 Lv.%d/3（速+%d%% · 品+%d）" % [lab_lv, int(round(float(lab_b.get("rd_speed_bonus", 0.0)) * 100.0)), int(lab_b.get("rd_quality_bonus", 0))], ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
			var roadmap_s: String = "已达满编 4 条并行研发线：可随时切换「★重点项目」提速 +20%，并搭配顶部「技术栈与生态」拉高整系评分上限。" if max_rd >= 4 else "当前研发槽位已满（%d/%d）：前往中关村 3D 地图租入或购置独立研发中心，可逐步解锁至 2–4 条并行研发线；双线以上还能指定「★重点项目」额外提速 +20%%。" % [active_n, max_rd]
			var rm_l: Label = UiWidgets.make_label(roadmap_s, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
			rm_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cap_v.add_child(rm_l)
		ResearchPanel.build_rd_active_footer(body, state, max_rd, lab_staff.is_empty(), to_new, on_goto_hire, on_goto_map)
		return null

	var ctx: Dictionary = _build_workbench_ctx(
		state, data, max_rd, avail_cats, active_cids, lab_staff, selected_cat,
		focus_alloc, name_draft, lead_id, retire_prev, budget_tier, rd_route,
		on_select_cat, on_adjust_focus, on_name_changed, on_select_lead, on_toggle_retire,
		on_notify, on_guide_pulse, on_clear_draft, on_set_focus, on_select_budget,
		on_select_route, on_goto_hire, on_goto_map
	)
	return ResearchWizardView.render_workbench(body, setup_v, ctx)


static func _render_active_projects(setup_v: VBoxContainer, state: GameState, data: DataLoader, lab_staff: Array, on_notify: Callable) -> void:
	for proj_raw: Variant in state.active_projects:
		var proj: Dictionary = proj_raw as Dictionary
		var is_prio: bool = bool(proj.get("is_priority", false)) and state.active_projects.size() >= 2
		var p_acc: Color = ThemeFactory.COL_GOLD if is_prio else ThemeFactory.COL_PRIMARY
		var pc: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(ThemeFactory.COL_SURFACE_RAISED, p_acc, Color(0.24, 0.34, 0.46, 0.045), false, 8, 4)
		setup_v.add_child(pc)
		var pod_h: HBoxContainer = HBoxContainer.new()
		pod_h.add_theme_constant_override("separation", 6)
		pc.add_child(pod_h)

		var proj_cid: int = int(proj.get("category_id", 0))
		var prog_i_p: int = int(round(float(proj["progress"])))

		var pv: VBoxContainer = VBoxContainer.new()
		pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_theme_constant_override("separation", 3)
		pod_h.add_child(pv)

		var th: HBoxContainer = HBoxContainer.new()
		th.add_theme_constant_override("separation", 6)
		pv.add_child(th)
		var cat_fallback: String = String((data.categories_by_id.get(proj_cid, {}) as Dictionary).get("name", "自研"))
		var bt_i: int = clampi(int(proj.get("budget_tier", 1)), 0, OperationsSim.BUDGET_TIERS.size() - 1)
		var bt_name: String = String((OperationsSim.BUDGET_TIERS[bt_i] as Dictionary)["name"])
		var p_lead_id: int = int(proj.get("lead_talent_id", -1))
		var p_lead_m: Dictionary = ResearchPanel.find_staff_in_list(lab_staff, p_lead_id)
		var p_lead_txt: String = "%s(技%d)" % [String(p_lead_m.get("name", "")), int(p_lead_m.get("tech_skill", 60))] if not p_lead_m.is_empty() else "未指派"
		var proj_bugs: int = int(proj.get("bug_risk", 0))
		var eta_info: Dictionary = OperationsSim.estimate_project_monthly_step(state, data, proj)
		var step_pct_i: int = int(round(float(eta_info.get("step_pct", 0.0))))
		var rem_m_i: int = int(eta_info.get("months_left", 99))
		var eta_txt: String = "月进+%d%% · 约%d月" % [step_pct_i, rem_m_i] if step_pct_i > 0 else "缺研发人员"

		th.add_child(UiWidgets.make_badge("%d%%" % prog_i_p, ThemeFactory.COL_AMBER_SOFT if is_prio else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_AMBER_HOVER if is_prio else ThemeFactory.COL_GREEN_DARK))
		var prio_pre: String = "★ 主攻 · " if is_prio else ""
		var extra_done: bool = bool(proj.get("extra_funded", false))
		var qa_cnt: int = int(proj.get("qa_passes", 0))
		var bug_col_p: Color = ThemeFactory.COL_GREEN_DARK if proj_bugs <= 10 else (ThemeFactory.COL_AMBER_HOVER if proj_bugs < 25 else ThemeFactory.COL_RED_DARK)
		var pl: Label = UiWidgets.make_label("%s正在研发：%s（%s）" % [prio_pre, String(proj.get("name", "在研项目")), String(proj.get("category_name", cat_fallback))], 13, ThemeFactory.COL_TEXT, true)
		th.add_child(pl)
		var p_meta: Label = UiWidgets.make_label("主程 %s · %s · 隐患%d%% · %s%s%s%s" % [
			p_lead_txt, eta_txt, proj_bugs, bt_name, ThemeFactory.fmt_compact_money(int(proj.get("budget", 0))),
			" · 封测%d/2" % qa_cnt if qa_cnt > 0 else "", " · 已攻坚" if extra_done else "",
		], 12, bug_col_p if proj_bugs >= 25 else ThemeFactory.COL_TEXT_SUB)
		p_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_meta.clip_text = true
		p_meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		p_meta.tooltip_text = "研发品质隐患指数：≤8% 享稳定加分 +2；≥24% 将拉低首发口碑并产生退货损耗，建议先做封测除虫（完整 100% 收尾自动清除 14%）"
		th.add_child(p_meta)

		var proj_id_cap: int = int(proj.get("id", -1))
		if lab_staff.size() > 1 or (lab_staff.size() == 1 and p_lead_m.is_empty()):
			var p_kind_s: String = String(proj.get("kind", "software"))
			var p_busy: Dictionary = _busy_lead_ids(state, proj_id_cap)
			var p_cands: Array = _sorted_lab_candidates(state, lab_staff, proj_cid, p_kind_s, p_busy)
			var opt_sw: OptionButton = make_lead_option_button(state, p_cands, p_lead_id, proj_cid, p_kind_s, p_busy,
				func(tid_pick: int, _idx: int) -> void:
					if tid_pick != p_lead_id:
						on_notify.call(OperationsSim.assign_project_lead(state, proj_id_cap, tid_pick)), 164.0)
			opt_sw.tooltip_text = "下拉直接从全部 %d 名研发工程师中指定本项目负责人" % p_cands.size()
			th.add_child(opt_sw)

		pv.add_child(_RdMilestoneBar.new(float(proj["progress"]), p_acc))

		var act_h: HFlowContainer = HFlowContainer.new()
		act_h.add_theme_constant_override("h_separation", 4)
		act_h.add_theme_constant_override("v_separation", 3)
		pv.add_child(act_h)

		var qa_cost: int = OperationsSim.project_qa_cost(proj)
		var prog_now: float = float(proj.get("progress", 0.0))
		var remaining := int(eta_info.get("months_left", 99))
		if remaining > 0 and remaining < 99:
			var sale_month := (state.month - 1 + remaining) % 12 + 1
			var launch_ym: String = OperationsSim.format_eta_launch_date(state, remaining)
			var season := MarketSim.seasonal_demand_info(sale_month)
			var later := MarketSim.seasonal_demand_info(sale_month % 12 + 1)
			var timing := UiWidgets.make_label("预计 %s 首销（约 %d 月后）· %s。若晚一个月，%s，多承担约 %s 公司固定开支。" % [launch_ym, remaining, season.label, later.label, ThemeFactory.fmt_money(TurnEngine.estimate_monthly_fixed_cost(state, data))], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
			timing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pv.add_child(timing)
		var is_hw_p: bool = String(proj.get("kind", "software")) == "hardware"
		var qa_lbl: String = "样机联调" if is_hw_p else "封测除虫"
		var b_qa: Button = Button.new()
		b_qa.custom_minimum_size = Vector2(104, ThemeFactory.eff_btn_height(28.0))
		if qa_cnt >= 2 or proj_bugs <= 0:
			b_qa.text = "已除虫 (%d/2)" % qa_cnt if qa_cnt >= 2 else "零隐患"
			b_qa.disabled = true
			UiWidgets.style_console_key(b_qa, false, ThemeFactory.COL_GOLD, true)
			ThemeFactory.apply_disabled_state(b_qa)
		elif int(round(prog_now)) < 25:
			b_qa.text = "%s (≥25%%)" % qa_lbl
			b_qa.disabled = true
			b_qa.tooltip_text = "研发进度达到 25%% 后可启动%s，压低 Bug 隐患并打磨品质 +2" % qa_lbl
			UiWidgets.style_console_key(b_qa, false, ThemeFactory.COL_GOLD, true)
			ThemeFactory.apply_disabled_state(b_qa)
		else:
			b_qa.text = "%s (%s)" % [qa_lbl, ThemeFactory.fmt_compact_money(qa_cost)]
			b_qa.tooltip_text = "DOS 封测除虫：支出 %s，隐患 -24%%（研发室Lv.2+减30%%）、品质 +2、进度 +4%%（%d/2轮）" % [ThemeFactory.fmt_compact_money(qa_cost), qa_cnt]
			UiWidgets.style_console_key(b_qa, false, ThemeFactory.COL_AMBER, true)
			UiWidgets.apply_affordability(b_qa, state.cash, qa_cost)
			b_qa.pressed.connect(func() -> void: on_notify.call(OperationsSim.run_project_qa(state, proj_id_cap), "click"))
		act_h.add_child(b_qa)

		if prog_now >= 80.0:
			var b_rc: Button = Button.new()
			b_rc.text = "RC 抢先上市"
			b_rc.tooltip_text = "进度已达 RC 候选阶段（≥80%）：立即抢发卡位旺季或压制竞品，但会附带 +14% 隐患与轻度首发扣分（后续可用 SP/OTA 补丁修复）"
			b_rc.custom_minimum_size = Vector2(92, ThemeFactory.eff_btn_height(28.0))
			UiWidgets.style_console_key(b_rc, true, ThemeFactory.COL_GOLD, true)
			b_rc.pressed.connect(func() -> void: on_notify.call(OperationsSim.early_release_project(state, data, proj_id_cap), "unlock"))
			act_h.add_child(b_rc)

		if state.active_projects.size() >= 2 and not is_prio:
			var b_prio: Button = Button.new()
			b_prio.text = "设为重点 ★"
			b_prio.tooltip_text = "多项目并行时倾斜研发人手：重点项目提速 +20%，其余项目 -15%"
			b_prio.custom_minimum_size = Vector2(84, ThemeFactory.eff_btn_height(28.0))
			UiWidgets.style_console_key(b_prio, false, ThemeFactory.COL_AMBER, true)
			b_prio.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_priority_project(state, proj_id_cap), "click"))
			act_h.add_child(b_prio)

		var add_cost: int = maxi(4000, int(round(float(int(proj.get("budget", 20000))) * 0.35 / 500.0)) * 500)
		var b_fund: Button = Button.new()
		b_fund.custom_minimum_size = Vector2(114, ThemeFactory.eff_btn_height(28.0))
		if extra_done:
			b_fund.text = "已追加攻坚经费"
			b_fund.disabled = true
			UiWidgets.style_console_key(b_fund, false, ThemeFactory.COL_GOLD, true)
			ThemeFactory.apply_disabled_state(b_fund)
		else:
			b_fund.text = "追加经费 (%s)" % ThemeFactory.fmt_compact_money(add_cost)
			b_fund.tooltip_text = "中途追加 35% 攻坚经费：进度立刻 +10%，成品品质额外 +3（每项目限一次）"
			UiWidgets.style_console_key(b_fund, true, ThemeFactory.COL_PRIMARY, true)
			UiWidgets.apply_affordability(b_fund, state.cash, add_cost)
			b_fund.pressed.connect(func() -> void: on_notify.call(OperationsSim.inject_project_funding(state, proj_id_cap), "cash"))
		act_h.add_child(b_fund)

		var cur_pace: int = clampi(int(proj.get("work_pace", 1)), 0, OperationsSim.RD_WORK_PACES.size() - 1)
		for pi_w: int in range(OperationsSim.RD_WORK_PACES.size()):
			var pw_d: Dictionary = OperationsSim.RD_WORK_PACES[pi_w] as Dictionary
			var b_pw: Button = Button.new()
			b_pw.text = ("● " if cur_pace == pi_w else "") + String(pw_d["name"])
			b_pw.tooltip_text = "研发节奏 · %s" % String(pw_d["desc"])
			b_pw.custom_minimum_size = Vector2(52, ThemeFactory.eff_btn_height(28.0))
			UiWidgets.style_console_key(b_pw, cur_pace == pi_w, ThemeFactory.COL_RED if pi_w == 2 else ThemeFactory.COL_PRIMARY, true)
			var pi_cap: int = pi_w
			b_pw.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_project_work_pace(state, proj_id_cap, pi_cap), "click"))
			act_h.add_child(b_pw)

		var b_cancel: Button = UiWidgets.make_confirm_action_button(
			"中止止损",
			"确认中止?",
			func() -> void: on_notify.call(OperationsSim.cancel_project(state, proj_id_cap), "cash"),
			"ghost_danger",
			3.0,
			28.0
		)
		b_cancel.tooltip_text = "中止该项目研发，按未完成比例退还 40% 剩余预算（再次点击确认，防误触）"
		act_h.add_child(b_cancel)


static func _build_workbench_ctx(
	state: GameState, data: DataLoader, max_rd: int, avail_cats: Array, active_cids: Dictionary,
	lab_staff: Array, selected_cat: int, focus_alloc: Array, name_draft: String, lead_id: int,
	retire_prev: bool, budget_tier: int, rd_route: int, on_select_cat: Callable,
	on_adjust_focus: Callable, on_name_changed: Callable, on_select_lead: Callable,
	on_toggle_retire: Callable, on_notify: Callable, on_guide_pulse: Callable,
	on_clear_draft: Callable, on_set_focus: Callable, on_select_budget: Callable,
	on_select_route: Callable, on_goto_hire: Callable, on_goto_map: Callable
) -> Dictionary:
	var retired_cats: Array = OperationsSim.retired_categories(state, data)
	var sel_cat: Dictionary = data.categories_by_id.get(selected_cat, {}) as Dictionary
	if sel_cat.is_empty() or int(sel_cat.get("unlock_month", 0)) > state.turn_index or String(OperationsSim.category_lifecycle(state, sel_cat).get("phase", "alive")) == "sunset":
		sel_cat = avail_cats[0] as Dictionary if not avail_cats.is_empty() else {}

	var ctx: Dictionary = {
		"state": state, "data": data, "max_rd": max_rd, "avail_cats": avail_cats,
		"retired_cats": retired_cats, "active_cids": active_cids, "lab_staff": lab_staff,
		"sel_cat": sel_cat, "name_draft": name_draft, "lead_id": lead_id, "retire_prev": retire_prev,
		"on_select_cat": on_select_cat, "on_adjust_focus": on_adjust_focus, "on_name_changed": on_name_changed,
		"on_select_lead": on_select_lead, "on_toggle_retire": on_toggle_retire, "on_notify": on_notify,
		"on_guide_pulse": on_guide_pulse, "on_clear_draft": on_clear_draft, "on_set_focus": on_set_focus,
		"on_select_budget": on_select_budget, "on_select_route": on_select_route,
		"on_goto_hire": on_goto_hire, "on_goto_map": on_goto_map,
		"make_radar": func(p_plan: Array, p_std: Array, min_h: float) -> Control:
			return make_blueprint_radar(p_plan, p_std, min_h),
		"build_team_section": func(p_parent: VBoxContainer, p_ctx: Dictionary) -> CheckBox:
			return build_team_and_budget_section(p_parent, p_ctx),
		"on_launch_ok": func() -> void:
			setup_mode = "active",
	}
	if sel_cat.is_empty():
		return ctx

	var sel_cid: int = int(sel_cat["id"])
	ctx["sel_cid"] = sel_cid
	if active_cids.has(sel_cid):
		return ctx
	var dims: Array = sel_cat.get("dims", []) as Array
	var kind_s: String = String(sel_cat.get("kind", "software"))
	var mkt_ci: Dictionary = MarketSim.category_market_info(state, data, sel_cid)
	var pred: Dictionary = OperationsSim.predecessor_preview(state, sel_cid)
	var has_pred: bool = bool(pred.get("has_predecessor", false))
	var eff_budget_tier: int = clampi(budget_tier, 0, OperationsSim.BUDGET_TIERS.size() - 1)
	var eff_route: int = clampi(rd_route, 0, OperationsSim.RD_ROUTES.size() - 1)
	var eff_dev_cost: int = OperationsSim.estimate_project_cost(state, data, sel_cid, eff_budget_tier, eff_route)
	var ag_exp_ui: Dictionary = MarketSim.agency_category_expertise(state, sel_cid)
	var era_bench: String = OperationsSim.category_era_benchmark(sel_cid, state.year).replace("WYSIWYG", "所见即所得")
	var tech_req: int = OperationsSim.category_tech_req(sel_cat)
	var setup_busy: Dictionary = _busy_lead_ids(state)
	var sorted_lab: Array = _sorted_lab_candidates(state, lab_staff, sel_cid, kind_s, setup_busy)
	var lead_member: Dictionary = ResearchPanel.find_staff_in_list(lab_staff, lead_id)
	if lead_member.is_empty():
		lead_member = sorted_lab[0] as Dictionary if not sorted_lab.is_empty() else TalentSim.best_rd_lead(state, kind_s)
	var eff_lead_id: int = int(lead_member.get("id", -1))
	var lead_tech_v: int = int(lead_member.get("tech_skill", 0)) if not lead_member.is_empty() else 0
	var next_ver: int = int(pred.get("next_version", 1))
	var base_dev_m: int = OperationsSim.effective_base_dev_months(sel_cat, next_ver, has_pred)
	var init_prog_prev: float = OperationsSim.preview_project_init_progress(state, sel_cid, pred)
	var est_proj_preview: Dictionary = {
		"category_id": sel_cid, "kind": kind_s, "version": next_ver,
		"progress": init_prog_prev,
		"total_months": base_dev_m, "budget_tier": eff_budget_tier, "rd_route": eff_route,
		"work_pace": 1, "lead_talent_id": eff_lead_id, "is_priority": state.active_projects.is_empty(),
		"cliff_pivot": bool(pred.get("cliff_pivot", false)),
	}
	var eta_prev: Dictionary = OperationsSim.estimate_project_monthly_step(state, data, est_proj_preview, 1)
	var est_m_num: int = int(eta_prev.get("months_left", base_dev_m)) if int(eta_prev.get("months_left", 99)) < 99 else base_dev_m
	var est_launch_date: String = OperationsSim.format_eta_launch_date(state, est_m_num)
	var focus_budget: int = int(pred.get("focus_budget", 10))
	var eff_bench: Array = OperationsSim.effective_focus_benchmarks(sel_cat, next_ver, focus_budget)
	var eff_focus: Array = OperationsSim.normalize_focus_alloc(focus_alloc, focus_budget)
	var fc: Dictionary = OperationsSim.project_launch_forecast(state, data, sel_cid, eff_focus, eff_lead_id, eff_budget_tier, eff_route)

	var radar_names: Array = []
	var radar_targets: Array = []
	for i: int in range(mini(3, dims.size())):
		var d_it0: Dictionary = dims[i] as Dictionary
		radar_names.append(String(d_it0["name"]))
		var bw0: int = int(eff_bench[i]) if i < eff_bench.size() else int(d_it0["weight"])
		radar_targets.append(bw0)

	var plat_b_ui: Dictionary = OperationsSim.tech_platform_bonuses(state, kind_s)
	var radar_plan: Array = []
	var radar_std: Array = []
	for i: int in range(mini(3, dims.size())):
		var fa_v: int = int(eff_focus[i]) if i < eff_focus.size() else 0
		radar_plan.append(clampf(float(fa_v) / 8.0 * 100.0, 0.0, 100.0))
		radar_std.append(clampf(float(radar_targets[i]) / 8.0 * 100.0, 0.0, 100.0))
	var plat_cnt_rd: int = int(plat_b_ui.get("count", 0))
	radar_plan.append(clampf(float(lead_tech_v) + float(plat_cnt_rd) * 8.0, 0.0, 100.0))
	radar_std.append(clampf(float(tech_req), 0.0, 100.0))
	var mkt_mult_rd: float = float(mkt_ci.get("mult", 1.0))
	radar_plan.append(clampf((mkt_mult_rd - 0.88) / 0.30 * 100.0, 0.0, 100.0))
	radar_std.append(40.0)

	ctx["dims"] = dims
	ctx["kind_s"] = kind_s
	ctx["mkt_ci"] = mkt_ci
	ctx["pred"] = pred
	ctx["has_pred"] = has_pred
	ctx["eff_budget_tier"] = eff_budget_tier
	ctx["eff_route"] = eff_route
	ctx["eff_dev_cost"] = eff_dev_cost
	ctx["ag_exp_ui"] = ag_exp_ui
	ctx["era_bench"] = era_bench
	ctx["tech_req"] = tech_req
	ctx["setup_busy"] = setup_busy
	ctx["sorted_lab"] = sorted_lab
	ctx["lead_member"] = lead_member
	ctx["eff_lead_id"] = eff_lead_id
	ctx["lead_tech_v"] = lead_tech_v
	ctx["est_m_txt"] = "约 %d 个月" % est_m_num
	ctx["est_launch_date"] = est_launch_date
	ctx["focus_budget"] = focus_budget
	ctx["next_ver"] = next_ver
	ctx["version_label"] = "代际迭代 V%d" % next_ver if has_pred else "首次自研 V%d" % next_ver
	ctx["eff_bench"] = eff_bench
	ctx["eff_focus"] = eff_focus
	ctx["fc"] = fc
	ctx["radar_names"] = radar_names
	ctx["radar_targets"] = radar_targets
	ctx["radar_plan"] = radar_plan
	ctx["radar_std"] = radar_std
	ctx["plat_b_ui"] = plat_b_ui
	ctx["plat_cnt_rd"] = plat_cnt_rd
	ctx["mkt_mult_rd"] = mkt_mult_rd
	return ctx


static func build_team_and_budget_section(parent: VBoxContainer, ctx: Dictionary) -> CheckBox:
	var state: GameState = ctx["state"] as GameState
	var sel_cat: Dictionary = ctx["sel_cat"] as Dictionary
	var sel_cid: int = int(ctx["sel_cid"])
	var kind_s: String = String(ctx["kind_s"])
	var sorted_lab: Array = ctx["sorted_lab"] as Array
	var setup_busy: Dictionary = ctx["setup_busy"] as Dictionary
	var eff_lead_id: int = int(ctx["eff_lead_id"])
	var eff_budget_tier: int = int(ctx["eff_budget_tier"])
	var eff_route: int = int(ctx["eff_route"])
	var eff_dev_cost: int = int(ctx["eff_dev_cost"])
	var est_m_txt: String = String(ctx["est_m_txt"])
	var fc: Dictionary = ctx["fc"] as Dictionary
	var ag_exp_ui: Dictionary = ctx["ag_exp_ui"] as Dictionary
	var plat_b_ui: Dictionary = ctx["plat_b_ui"] as Dictionary
	var has_pred: bool = bool(ctx["has_pred"])
	var retire_prev: bool = bool(ctx["retire_prev"])
	var on_select_lead: Callable = ctx["on_select_lead"] as Callable
	var on_select_budget: Callable = ctx["on_select_budget"] as Callable
	var on_select_route: Callable = ctx["on_select_route"] as Callable
	var on_toggle_retire: Callable = ctx["on_toggle_retire"] as Callable
	var on_goto_hire: Callable = ctx["on_goto_hire"] as Callable

	# 研发团队挑选区（无研发人员时展示统一空态卡片；有人时展示 4 槽位肖像 + 翻页/全员下拉直选）
	if sorted_lab.is_empty():
		var emp_card: PanelContainer = UiWidgets.make_empty_state(
			"研发实验室尚未配备工程师",
			"招募软件或硬件研发人才后，即可委任项目主程并测算成品品质与研发周期。",
			"talent",
			true
		)
		parent.add_child(emp_card)
		if on_goto_hire.is_valid():
			var b_go_h: Button = Button.new()
			b_go_h.text = "前往海淀人才市场招研发 →"
			b_go_h.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
			ThemeFactory.style_role_button(b_go_h, "gold", 6)
			b_go_h.pressed.connect(on_goto_hire)
			parent.add_child(b_go_h)
	else:
		var lead_pg_total: int = maxi(1, int(ceil(float(sorted_lab.size()) / float(LEAD_PAGE_SIZE))))
		lead_page_index = clampi(lead_page_index, 0, lead_pg_total - 1)
		var lead_pg_start: int = lead_page_index * LEAD_PAGE_SIZE
		var page_lab: Array = sorted_lab.slice(lead_pg_start, mini(lead_pg_start + LEAD_PAGE_SIZE, sorted_lab.size()))
		var team_row: HBoxContainer = HBoxContainer.new()
		team_row.add_theme_constant_override("separation", 6)
		parent.add_child(team_row)

		for slot_i: int in range(LEAD_PAGE_SIZE):
			var slot_pc: PanelContainer = PanelContainer.new()
			slot_pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if slot_i < page_lab.size():
				var sm: Dictionary = page_lab[slot_i] as Dictionary
				var sm_id: int = int(sm.get("id", -1))
				var is_lead_s: bool = (sm_id == eff_lead_id)
				var role_ok_s: bool = String(sm.get("role", "")) == kind_s
				var spec_ok_s: bool = TalentSim.is_lead_category_specialist(sm, sel_cid)
				var is_cto_s: bool = TalentSim.executive_role_of(state, sm_id) == "cto"
				var is_busy_s: bool = setup_busy.has(sm_id)
				var s_bg: Color = ThemeFactory.COL_AMBER_SOFT if is_lead_s else ThemeFactory.COL_SURFACE_RAISED
				var s_bd: Color = ThemeFactory.COL_GOLD if is_lead_s else ThemeFactory.COL_CARD_BORDER
				slot_pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(s_bg, s_bd, 8, 2 if is_lead_s else 1, 5, 4, 0))
				slot_pc.mouse_filter = Control.MOUSE_FILTER_PASS
				slot_pc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				slot_pc.tooltip_text = "点击委任 %s 为本项目主程（技术 %d%s%s）" % [
					String(sm.get("name", "")),
					int(sm.get("tech_skill", 60)),
					" · CTO" if is_cto_s else "",
					" · 当前正兼任其他在研项目" if is_busy_s else "",
				]
				UiWidgets.bind_scroll_tap(slot_pc, func() -> void:
					if sm_id != eff_lead_id:
						on_select_lead.call(sm_id)
				)
				var sv: VBoxContainer = VBoxContainer.new()
				sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.alignment = BoxContainer.ALIGNMENT_CENTER
				sv.add_theme_constant_override("separation", 2)
				slot_pc.add_child(sv)
				var p_tr: TextureRect = TextureRect.new()
				p_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				p_tr.texture = ThemeFactory.get_staff_portrait(sm)
				p_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				p_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				p_tr.custom_minimum_size = Vector2(34, 34)
				p_tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				sv.add_child(p_tr)
				var disp_nm: String = ("CTO·" if is_cto_s else "") + String(sm.get("name", ""))
				var nm_l: Label = UiWidgets.make_label(disp_nm, 12, ThemeFactory.COL_TEXT, true)
				nm_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				nm_l.clip_text = true
				sv.add_child(nm_l)
				var sub_t: String = ("★主程·兼任" if is_busy_s else "★项目主程") if is_lead_s else ("在研兼任" if is_busy_s else ("专精骨干" if spec_ok_s else ("对口开发" if role_ok_s else "协研工程师")))
				var rl_l: Label = UiWidgets.make_label(sub_t, 11, ThemeFactory.COL_AMBER_HOVER if (is_lead_s or is_busy_s) else ThemeFactory.COL_TEXT_SUB, is_lead_s or is_busy_s)
				rl_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				rl_l.clip_text = true
				sv.add_child(rl_l)
				var tk_b: Control = UiWidgets.make_badge(
					"技 %d" % int(sm.get("tech_skill", 60)),
					ThemeFactory.COL_GREEN_SOFT if (role_ok_s or spec_ok_s) else ThemeFactory.COL_SURFACE_ALT,
					ThemeFactory.COL_GREEN_DARK if (role_ok_s or spec_ok_s) else ThemeFactory.COL_TEXT_SUB
				)
				tk_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				tk_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(tk_b)
			else:
				slot_pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_BAY_SOFT, ThemeFactory.COL_BAY_BORDER, 8, 1, 6, 6, 0))
				var ev_box: VBoxContainer = VBoxContainer.new()
				ev_box.alignment = BoxContainer.ALIGNMENT_CENTER
				ev_box.add_theme_constant_override("separation", 4)
				slot_pc.add_child(ev_box)
				ev_box.add_child(UiWidgets.make_empty_state("空缺工位" if lead_page_index == 0 else "本页无更多", "", "", false))
				if on_goto_hire.is_valid():
					var b_hire_s: Button = Button.new()
					b_hire_s.text = "+ 招研发"
					b_hire_s.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(26.0))
					UiWidgets.style_console_key(b_hire_s, false, ThemeFactory.COL_PRIMARY, true)
					b_hire_s.pressed.connect(func() -> void: on_goto_hire.call())
					ev_box.add_child(b_hire_s)
			team_row.add_child(slot_pc)

		if sorted_lab.size() > LEAD_PAGE_SIZE:
			var lead_bar: HBoxContainer = HBoxContainer.new()
			lead_bar.add_theme_constant_override("separation", 6)
			parent.add_child(lead_bar)
			var b_prev: Button = Button.new()
			b_prev.name = "LeadPagerPrev"
			b_prev.text = "‹"
			b_prev.tooltip_text = "上一页研发人员"
			b_prev.disabled = lead_page_index <= 0
			b_prev.custom_minimum_size = Vector2(30, ThemeFactory.eff_btn_height(28.0))
			UiWidgets.style_console_key(b_prev, false, ThemeFactory.COL_PRIMARY, true)
			b_prev.pressed.connect(func() -> void:
				lead_page_index = maxi(0, lead_page_index - 1)
				on_select_lead.call(eff_lead_id)
			)
			lead_bar.add_child(b_prev)
			var pg_lbl: Label = UiWidgets.make_label("%d/%d页 (共%d人)" % [lead_page_index + 1, lead_pg_total, sorted_lab.size()], 12, ThemeFactory.COL_TEXT_SUB, true)
			pg_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			lead_bar.add_child(pg_lbl)
			var b_next: Button = Button.new()
			b_next.name = "LeadPagerNext"
			b_next.text = "›"
			b_next.tooltip_text = "下一页研发人员"
			b_next.disabled = lead_page_index >= lead_pg_total - 1
			b_next.custom_minimum_size = Vector2(30, ThemeFactory.eff_btn_height(28.0))
			UiWidgets.style_console_key(b_next, false, ThemeFactory.COL_PRIMARY, true)
			b_next.pressed.connect(func() -> void:
				lead_page_index = mini(lead_pg_total - 1, lead_page_index + 1)
				on_select_lead.call(eff_lead_id)
			)
			lead_bar.add_child(b_next)
			var opt_direct: OptionButton = make_lead_option_button(
				state,
				sorted_lab,
				eff_lead_id,
				sel_cid,
				kind_s,
				setup_busy,
				func(tid_pick: int, pick_idx: int) -> void:
					lead_page_index = pick_idx / LEAD_PAGE_SIZE
					on_select_lead.call(tid_pick),
				180.0,
				"LeadDirectPicker"
			)
			opt_direct.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			opt_direct.tooltip_text = "从研发实验室全部 %d 名工程师中直接选择本项目主程（按赛道契合度与技术力排序）" % sorted_lab.size()
			lead_bar.add_child(opt_direct)

	# 三列核心测算凹槽（预计成品品质 / 总研发预算 / 建议公允售价）
	var est_low_i: int = int(fc.get("est_low", 60))
	var est_hi_i: int = int(fc.get("est_high", 72))
	var beat_ok: bool = bool(fc.get("beat_top", true))
	var est_price_i: int = int(fc.get("est_price", sel_cat["base_unit_price"]))
	var est_margin_i: int = int(fc.get("est_margin", 0))
	parent.add_child(UiWidgets.make_metric_triplet_bay([
		{
			"label": "预计成品品质",
			"value": "%d–%d分" % [est_low_i, est_hi_i],
			"sub": "预期领先竞品" if beat_ok else "建议补强主程/预算",
			"color": ThemeFactory.COL_GREEN_DARK if beat_ok else ThemeFactory.COL_AMBER_HOVER,
		},
		{
			"label": "总研发预算",
			"value": ThemeFactory.fmt_compact_money(eff_dev_cost),
			"sub": "%s · %s" % [est_m_txt, "硬件赛道" if kind_s == "hardware" else "软件赛道"],
			"color": ThemeFactory.COL_TEXT,
		},
		{
			"label": "建议公允售价",
			"value": "¥%d" % est_price_i,
			"sub": "单台毛利 +¥%d" % est_margin_i,
			"color": ThemeFactory.COL_PRIMARY,
		},
	], true))

	# 投入档位 + 技术路线 + 前代退役战术拨档槽
	var tac_bay: PanelContainer = PanelContainer.new()
	tac_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 8, 5))
	parent.add_child(tac_bay)
	var tac_v: VBoxContainer = VBoxContainer.new()
	tac_v.add_theme_constant_override("separation", 4)
	tac_bay.add_child(tac_v)

	var sw_row1: HFlowContainer = HFlowContainer.new()
	sw_row1.add_theme_constant_override("h_separation", 5)
	sw_row1.add_theme_constant_override("v_separation", 3)
	tac_v.add_child(sw_row1)
	sw_row1.add_child(UiWidgets.make_label("投入档位：", 12, ThemeFactory.COL_TEXT_SUB, true))
	var tier_short: Array[String] = ["精简0.75×", "标准1.0×", "重金1.55×"]
	for bti: int in range(OperationsSim.BUDGET_TIERS.size()):
		var bt_d: Dictionary = OperationsSim.BUDGET_TIERS[bti] as Dictionary
		var b_bt: Button = Button.new()
		b_bt.text = ("● " if eff_budget_tier == bti else "") + tier_short[bti]
		b_bt.tooltip_text = "%s：%s" % [String(bt_d["name"]), String(bt_d["desc"])]
		b_bt.custom_minimum_size = Vector2(76, ThemeFactory.eff_btn_height(26.0))
		UiWidgets.style_console_key(b_bt, eff_budget_tier == bti, ThemeFactory.COL_GOLD, true)
		b_bt.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		var bti_cap: int = bti
		if on_select_budget.is_valid():
			b_bt.pressed.connect(func() -> void: on_select_budget.call(bti_cap))
		sw_row1.add_child(b_bt)

	var sw_row2: HFlowContainer = HFlowContainer.new()
	sw_row2.add_theme_constant_override("h_separation", 5)
	sw_row2.add_theme_constant_override("v_separation", 3)
	tac_v.add_child(sw_row2)
	sw_row2.add_child(UiWidgets.make_label("技术路线：", 12, ThemeFactory.COL_TEXT_SUB, true))
	for rti: int in range(OperationsSim.RD_ROUTES.size()):
		var rt_d: Dictionary = OperationsSim.RD_ROUTES[rti] as Dictionary
		var b_rt: Button = Button.new()
		b_rt.text = ("● " if eff_route == rti else "") + String(rt_d["name"])
		b_rt.tooltip_text = String(rt_d["desc"])
		b_rt.custom_minimum_size = Vector2(68, ThemeFactory.eff_btn_height(26.0))
		UiWidgets.style_console_key(b_rt, eff_route == rti, ThemeFactory.COL_PRIMARY, true)
		b_rt.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		var rti_cap: int = rti
		if on_select_route.is_valid():
			b_rt.pressed.connect(func() -> void: on_select_route.call(rti_cap))
		sw_row2.add_child(b_rt)

	var cb_ret_ref: CheckBox = null
	if has_pred:
		var cb_ret: CheckBox = CheckBox.new()
		cb_ret_ref = cb_ret
		cb_ret.text = "前代老品自动退役换代"
		cb_ret.button_pressed = retire_prev
		cb_ret.focus_mode = Control.FOCUS_NONE
		cb_ret.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		var cb_n_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BAY_BORDER, 5, 1, 8, 2, 0)
		var cb_h_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER, 5, 1, 8, 2, 0)
		var cb_p_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_PRIMARY, 5, 1, 8, 2, 0)
		cb_ret.add_theme_stylebox_override("normal", cb_n_sb)
		cb_ret.add_theme_stylebox_override("hover", cb_h_sb)
		cb_ret.add_theme_stylebox_override("pressed", cb_p_sb)
		cb_ret.add_theme_stylebox_override("hover_pressed", cb_p_sb)
		cb_ret.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
		cb_ret.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT)
		cb_ret.add_theme_color_override("font_pressed_color", ThemeFactory.COL_GREEN_DARK)
		cb_ret.add_theme_color_override("font_hover_pressed_color", ThemeFactory.COL_GREEN_DARK)
		cb_ret.toggled.connect(func(on_v: bool) -> void: on_toggle_retire.call(on_v))
		sw_row2.add_child(cb_ret)

	var bonus_notes: PackedStringArray = PackedStringArray()
	if int(ag_exp_ui.get("tier", 0)) > 0:
		bonus_notes.append(String(ag_exp_ui["label"]))
	if int(plat_b_ui.get("count", 0)) > 0:
		bonus_notes.append("技术栈加持(品+%d/速+%d%%)" % [
			int(plat_b_ui.get("quality_bonus", 0)),
			int(round(float(plat_b_ui.get("rd_speed_bonus", 0.0)) * 100.0)),
		])
	for ps_raw: Variant in OperationsSim.potential_suites_for_category(state, sel_cid):
		var ps_it: Dictionary = ps_raw as Dictionary
		if bool(ps_it["ready_to_activate"]):
			bonus_notes.append("★ 立项即激活套装【%s】+%d%%销量" % [String(ps_it["name"]), int(ps_it["bonus_pct"])])
		elif bool(ps_it["already_active"]):
			bonus_notes.append("套装【%s】+%d%%已激活" % [String(ps_it["name"]), int(ps_it["bonus_pct"])])
	var survey_txt: String = "赛道调研：%s" % String(fc.get("market_hint", "当前赛道可正常切入。"))
	if not bonus_notes.is_empty():
		survey_txt += "  |  " + " · ".join(bonus_notes)
	var fc_lbl: Label = UiWidgets.make_label(survey_txt, 12, ThemeFactory.COL_GREEN_DARK if beat_ok else ThemeFactory.COL_AMBER_HOVER)
	fc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(fc_lbl)
	return cb_ret_ref
