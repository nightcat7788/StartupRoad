class_name ResearchSetupView
extends RefCounted

# 研发中心子视图：在研项目开发舱与三维权重立项工作台（从 ResearchPanel 抽离，Design System V2.8 零裸色值）

const LEAD_PAGE_SIZE: int = 4
static var lead_page_index: int = 0
static var setup_mode: String = "active"


static func reset_view_state() -> void:
	lead_page_index = 0


static func _busy_lead_ids(state: GameState, exclude_proj_id: int = -1) -> Dictionary:
	var busy: Dictionary = {}
	for ap in state.active_projects:
		if int((ap as Dictionary).get("id", -1)) == exclude_proj_id:
			continue
		var lid: int = int((ap as Dictionary).get("lead_talent_id", -1))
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


static func _make_lead_option_button(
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
	for i in range(candidates.size()):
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
	return opt


# 立项蓝图五维雷达（对照设计稿 #04：外观易用 / 核心性能 / 稳定品质 / 技术拓展 / 商业前景）
# 蓝图深蓝底 + 五边形网格 + 金色方案多边形 + 乳白轴名 + 三大规格维的「主流标尺」刻度；
# 左半区保留等距工程线框，呼应设计稿里的包装盒蓝图。
class BlueprintRadar5 extends Control:
	var axes: Array = ["外观易用", "核心性能", "稳定品质", "技术拓展", "商业前景"]
	var plan_values: Array = [50.0, 50.0, 50.0, 50.0, 50.0]
	var std_values: Array = [50.0, 50.0, 50.0, 50.0, 50.0]

	func _init() -> void:
		custom_minimum_size = Vector2(360, 104)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS

	func set_profile(p_plan: Array, p_std: Array) -> void:
		if p_plan.size() >= 5:
			plan_values = p_plan
		if p_std.size() >= 5:
			std_values = p_std
		queue_redraw()

	func _draw() -> void:
		var bf: Font = ThemeFactory.get_bold_font()
		var n: int = mini(axes.size(), mini(plan_values.size(), std_values.size()))
		if n < 3:
			return
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.COL_BLUEPRINT_BG, true)
		# 工程蓝图青白细网格底纹
		var gcol: Color = ThemeFactory.COL_BLUEPRINT_LINE
		var gx: float = 14.0
		while gx < w - 4.0:
			draw_line(Vector2(gx, 3.0), Vector2(gx, h - 3.0), gcol, 1.0)
			gx += 16.0
		var gy: float = 14.0
		while gy < h - 4.0:
			draw_line(Vector2(3.0, gy), Vector2(w - 3.0, gy), gcol, 1.0)
			gy += 16.0
		# 五边形雷达网居中舒展渲染（3 层，放大半径并外推五轴标签 +12px，杜绝顶角碰撞）
		var ctr: Vector2 = Vector2(w * 0.50, h * 0.54)
		var rad: float = minf(w * 0.28, h * 0.33)
		var angs: Array = []
		for i in range(n):
			angs.append(-PI * 0.5 + float(i) * TAU / float(n))
		var ring_c: Color = ThemeFactory.COL_BLUEPRINT_LINE
		for lv in [0.34, 0.67, 1.0]:
			var rpts: PackedVector2Array = PackedVector2Array()
			for i in range(n):
				rpts.append(ctr + Vector2(cos(float(angs[i])), sin(float(angs[i]))) * (rad * float(lv)))
			rpts.append(rpts[0])
			draw_polyline(rpts, ring_c, 1.0, true)
		for i in range(n):
			draw_line(ctr, ctr + Vector2(cos(float(angs[i])), sin(float(angs[i]))) * rad, ring_c, 1.0)
		# 赛道主流标尺多边形（钢蓝虚框感，与浅瓷蓝图网格形成高对比可读性）
		var std_poly: PackedVector2Array = PackedVector2Array()
		for i in range(n):
			std_poly.append(ctr + Vector2(cos(float(angs[i])), sin(float(angs[i]))) * (rad * clampf(float(std_values[i]) / 100.0, 0.08, 1.0)))
		var std_closed: PackedVector2Array = std_poly.duplicate()
		std_closed.append(std_poly[0])
		draw_polyline(std_closed, ThemeFactory.COL_AGENCY, 1.8, true)
		# 立项蓝图方案多边形（香槟金）
		var poly: PackedVector2Array = PackedVector2Array()
		for i in range(n):
			poly.append(ctr + Vector2(cos(float(angs[i])), sin(float(angs[i]))) * (rad * clampf(float(plan_values[i]) / 100.0, 0.08, 1.0)))
		var fill_c: Color = ThemeFactory.COL_GOLD
		fill_c.a = 0.24
		draw_colored_polygon(poly, fill_c)
		var closed: PackedVector2Array = poly.duplicate()
		closed.append(poly[0])
		draw_polyline(closed, ThemeFactory.COL_GOLD, 2.4, true)
		for pt in poly:
			draw_circle(pt, 4.0, ThemeFactory.COL_SURFACE_RAISED)
			draw_circle(pt, 2.8, ThemeFactory.COL_GOLD)
		# 轴名（深墨清晰易读，较原位再外推 +12px，顶部与底部双轴皆留充裕呼吸空间）
		var label_c: Color = ThemeFactory.COL_TEXT
		for i in range(n):
			var dir2: Vector2 = Vector2(cos(float(angs[i])), sin(float(angs[i])))
			var lsz: Vector2 = bf.get_string_size(String(axes[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			var push_r: float = rad + (12.0 if i == 0 else 22.0)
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
			draw_string(bf, draw_p, String(axes[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, label_c)
		# 图例：深古铜金=立项蓝图方案（浅底高对比），钢蓝=赛道主流标尺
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
		custom_minimum_size = Vector2(160, 19)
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
		for k in range(1, 10):
			var kx: float = bw * (float(k) / 10.0)
			draw_line(Vector2(kx, by + 1), Vector2(kx, by + bh - 1), Color(0.20, 0.18, 0.15, 0.14), 1.0)
		var mx: float = bw * 0.80
		var m_col: Color = ThemeFactory.COL_AMBER_HOVER if pct >= 80.0 else ThemeFactory.COL_MUTED
		draw_line(Vector2(mx, by - 1), Vector2(mx, by + bh + 1), m_col, 1.5)
		draw_string(bf, Vector2(mx - 16.0, by + bh + 8.0), "80%封测", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, m_col)
		draw_string(bf, Vector2(bw - 42.0, by + bh + 8.0), "100%发售", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ThemeFactory.COL_GREEN_DARK)


static func render(
	body: VBoxContainer, state: GameState, data: DataLoader, max_rd: int, selected_cat: int,
	focus_alloc: Array, name_draft: String, lead_id: int, retire_prev: bool, budget_tier: int,
	rd_route: int, on_select_cat: Callable, on_adjust_focus: Callable, on_name_changed: Callable,
	on_select_lead: Callable, on_toggle_retire: Callable, on_notify: Callable,
	on_guide_pulse: Callable, on_clear_draft: Callable, on_set_focus: Callable,
	on_select_budget: Callable, on_select_route: Callable, on_goto_hire: Callable,
	on_goto_map: Callable = Callable()
) -> LineEdit:
	# 收集在职研发人员供项目主程切换
	var lab_staff: Array = []
	for m in state.staff:
		if String(m.get("room", "")) == "lab":
			lab_staff.append(m)

	# 滚动区右侧微留白（避让竖向滚动条，让在研横幅与双栏工坊右侧不贴边）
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
	var active_cids: Dictionary = {}
	for ap_c in state.active_projects:
		active_cids[int((ap_c as Dictionary).get("category_id", -1))] = true
	var mode_cbs: Dictionary = ResearchPanel.make_rd_mode_callbacks(avail_cats, active_cids, selected_cat, lead_id, on_select_cat, on_select_lead)
	if active_n > 0:
		ResearchPanel.build_rd_slot_switcher(setup_v, state, max_rd, show_workbench, lab_staff, mode_cbs["to_active"] as Callable, mode_cbs["to_new"] as Callable)

	# 2. 在研项目「实景开发舱」（专注管控态，不再与立项工坊互挤首屏）
	for proj in ([] if show_workbench else state.active_projects):
		var is_prio: bool = bool(proj.get("is_priority", false)) and state.active_projects.size() >= 2
		var p_acc: Color = ThemeFactory.COL_GOLD if is_prio else ThemeFactory.COL_PRIMARY
		var pc: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(ThemeFactory.COL_SURFACE_WARM, p_acc, Color(0.45, 0.40, 0.32, 0.045), false, 8, 3)
		setup_v.add_child(pc)
		var pod_h: HBoxContainer = HBoxContainer.new()
		pod_h.add_theme_constant_override("separation", 6)
		pc.add_child(pod_h)

		var proj_cid: int = int(proj.get("category_id", 0))
		var prog_i_p: int = int(round(float(proj["progress"])))

		var pv: VBoxContainer = VBoxContainer.new()
		pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_theme_constant_override("separation", 2)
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
		], 11, bug_col_p if proj_bugs >= 25 else ThemeFactory.COL_TEXT_SUB)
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
			var opt_sw: OptionButton = _make_lead_option_button(state, p_cands, p_lead_id, proj_cid, p_kind_s, p_busy,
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
		var is_hw_p: bool = String(proj.get("kind", "software")) == "hardware"
		var qa_lbl: String = "样机联调" if is_hw_p else "封测除虫"
		var b_qa: Button = Button.new()
		b_qa.custom_minimum_size = Vector2(104, ThemeFactory.eff_btn_height(28.0))
		if qa_cnt >= 2 or proj_bugs <= 0:
			b_qa.text = "已除虫 (%d/2)" % qa_cnt if qa_cnt >= 2 else "零隐患"
			b_qa.disabled = true
			UiWidgets.style_console_key(b_qa, false, ThemeFactory.COL_GOLD, true)
			ThemeFactory.apply_disabled_state(b_qa)
		elif prog_now < 25.0:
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
		for pi_w in range(OperationsSim.RD_WORK_PACES.size()):
			var pw_d: Dictionary = OperationsSim.RD_WORK_PACES[pi_w]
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

	if not show_workbench:
		ResearchPanel.build_rd_active_footer(body, state, max_rd, lab_staff.is_empty(), mode_cbs["to_new"] as Callable, on_goto_hire, on_goto_map)
		return null

	# 3. 平衡双栏立项工坊
	var retired_cats: Array = OperationsSim.retired_categories(state, data)
	var vp_w_rd: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1366.0
	var two_col_rd: bool = ThemeFactory.responsive_grid_columns(vp_w_rd, 2, 430.0) >= 2
	var workbench: BoxContainer = HBoxContainer.new() if two_col_rd else VBoxContainer.new()
	workbench.add_theme_constant_override("separation", 10)
	setup_v.add_child(workbench)

	var rd_name_edit: LineEdit = null
	var sel_cat: Dictionary = data.categories_by_id.get(selected_cat, {})
	if sel_cat.is_empty() or int(sel_cat.get("unlock_month", 0)) > state.turn_index or String(OperationsSim.category_lifecycle(state, sel_cat).get("phase", "alive")) == "sunset":
		sel_cat = avail_cats[0] if not avail_cats.is_empty() else {}

	# ---------------- 左栏：赛道选择与规格打磨 ----------------
	var left_card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_PRIMARY, Color(0.45, 0.40, 0.32, 0.04), false, ThemeFactory.CARD_PAD_X, 6)
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.size_flags_stretch_ratio = 1.05
	workbench.add_child(left_card)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	left_card.add_child(lv)
	lv.add_child(UiWidgets.make_dark_pine_header_bar("赛道选择与规格打磨", "blueprint", "%d/%d 赛道" % [avail_cats.size(), data.categories.size()], ThemeFactory.FONT_SECTION))

	var cat_grid: GridContainer = GridContainer.new()
	cat_grid.columns = 3 if (not two_col_rd or avail_cats.size() <= 6) else 4
	cat_grid.add_theme_constant_override("h_separation", 5)
	cat_grid.add_theme_constant_override("v_separation", 4)
	lv.add_child(cat_grid)
	for c in avail_cats:
		var cid: int = int(c["id"])
		var is_sel_c: bool = (not sel_cat.is_empty() and int(sel_cat["id"]) == cid)
		var is_hw_c: bool = String(c.get("kind", "software")) == "hardware"
		var lc_tile: Dictionary = OperationsSim.category_lifecycle(state, c)
		var is_declining: bool = String(lc_tile.get("phase", "alive")) == "decline"
		var raw_nm_c: String = String(c["name"]).split("/")[0].split("(")[0].split("与")[0]
		var short_nm: String = raw_nm_c.left(6) if raw_nm_c.length() <= 6 else raw_nm_c.replace("软件", "").left(6)
		var in_prog_c: bool = active_cids.has(cid)
		var cb: Button = Button.new()
		cb.text = (short_nm + " ✓" if is_sel_c else (short_nm + "·在研" if in_prog_c else short_nm)) + ((" ·%d月" % int(lc_tile.get("months_left", 0))) if is_declining else "")
		cb.icon = ThemeFactory.get_product_tex(cid)
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.add_theme_constant_override("icon_max_width", 18)
		cb.add_theme_constant_override("h_separation", 5)
		var kind_tip: String = "自研硬件 · 需代工或自建工厂" if is_hw_c else "自研软件 · 卖场直接压盘"
		var lc_tip: String = (" · ⚠ 赛道退潮中，剩 %d 个月退出市场（%s）" % [int(lc_tile.get("months_left", 0)), String(lc_tile.get("note", ""))]) if is_declining else ""
		var prog_tip: String = " · 当前已有同赛道项目在研，建议错开品类" if in_prog_c else ""
		cb.tooltip_text = "%s（%s）%s%s" % [String(c["name"]), kind_tip, lc_tip, prog_tip]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.clip_text = true
		cb.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
		ThemeFactory.style_segmented_tab(cb, is_sel_c, ThemeFactory.COL_PRIMARY, 8, 3)
		if not is_sel_c:
			cb.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT if in_prog_c else ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_WARNING_BORDER if in_prog_c else ThemeFactory.COL_BORDER_LIGHT, 7, 1, 8, 3, 0))
		cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if (is_declining or in_prog_c) and not is_sel_c:
			cb.add_theme_color_override("font_color", ThemeFactory.COL_AMBER_HOVER)
		cb.add_theme_font_override("font", ThemeFactory.get_bold_font())
		cb.add_theme_font_size_override("font_size", 12)
		cb.pressed.connect(func() -> void: on_select_cat.call(cid))
		cat_grid.add_child(cb)

	if not retired_cats.is_empty():
		var retired_names: PackedStringArray = PackedStringArray()
		var retired_tip: PackedStringArray = PackedStringArray()
		for rc in retired_cats:
			var sm_rc: int = int(rc.get("sunset_month", 0))
			retired_names.append("%s(%d退)" % [String(rc.get("name", "")).split("/")[0], 1984 + sm_rc / 12])
			retired_tip.append("%s：%s" % [String(rc.get("name", "")), String(rc.get("sunset_note", ""))])
		var retired_l: Label = UiWidgets.make_label("已退市赛道：" + " · ".join(retired_names), 11, ThemeFactory.COL_MUTED)
		retired_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		retired_l.tooltip_text = "\n".join(retired_tip)
		lv.add_child(retired_l)

	if not sel_cat.is_empty():
		var sel_cid: int = int(sel_cat["id"])
		var dims: Array = sel_cat.get("dims", [])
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
		var base_dev_m: int = OperationsSim.effective_base_dev_months(sel_cat)
		var est_proj_preview: Dictionary = {
			"category_id": sel_cid, "kind": kind_s,
			"progress": minf(24.0, float(pred.get("init_progress", 0.0)) + float(ag_exp_ui.get("init_progress", 0.0))),
			"total_months": base_dev_m, "budget_tier": eff_budget_tier, "rd_route": eff_route,
			"work_pace": 1, "lead_talent_id": eff_lead_id, "is_priority": state.active_projects.is_empty(),
		}
		# 第 4 个参数 = 1：这是尚未立项的新项目，立项后 active_projects 会多 1，并行分摊要按立项后的数量算
		var eta_prev: Dictionary = OperationsSim.estimate_project_monthly_step(state, data, est_proj_preview, 1)
		var focus_budget: int = int(pred.get("focus_budget", 10))
		var eff_focus: Array = OperationsSim.normalize_focus_alloc(focus_alloc, focus_budget)
		var fc: Dictionary = OperationsSim.project_launch_forecast(state, data, sel_cid, eff_focus, eff_lead_id, eff_budget_tier, eff_route)

		var radar_names: Array = []
		var radar_targets: Array = []
		for i in range(mini(3, dims.size())):
			var d_it0: Dictionary = dims[i]
			radar_names.append(String(d_it0["name"]))
			radar_targets.append(int(d_it0["weight"]))

		# 对照设计稿 #04：全宽 #214768 工程蓝图画板（左等距结构线框 + 右五维蓝图雷达）
		# 五维数值全部取自真实 state / sim 字段（不虚构任何数字）：
		#   外观易用 / 核心性能 / 稳定品质 = 三大规格维立项投入刻度（focus_alloc 1-8，代际配额 V1=10..V5+=18）
		#   技术拓展 = 主程技术力 + 已解锁技术平台加持
		#   商业前景 = 赛道景气乘数（category_market_info.mult）归一化
		# 乳白标尺多边形 = 赛道三大规格维权重 + 赛道技术门槛 + 常态景气基准线
		var plat_b_ui: Dictionary = OperationsSim.tech_platform_bonuses(state, kind_s)
		var radar_plan: Array = []
		var radar_std: Array = []
		for i in range(mini(3, dims.size())):
			var fa_v: int = int(eff_focus[i]) if i < eff_focus.size() else 0
			radar_plan.append(clampf(float(fa_v) / 8.0 * 100.0, 0.0, 100.0))
			radar_std.append(clampf(float(radar_targets[i]) / 8.0 * 100.0, 0.0, 100.0))
		var plat_cnt_rd: int = int(plat_b_ui.get("count", 0))
		radar_plan.append(clampf(float(lead_tech_v) + float(plat_cnt_rd) * 8.0, 0.0, 100.0))
		radar_std.append(clampf(float(tech_req), 0.0, 100.0))
		var mkt_mult_rd: float = float(mkt_ci.get("mult", 1.0))
		radar_plan.append(clampf((mkt_mult_rd - 0.88) / 0.30 * 100.0, 0.0, 100.0))
		radar_std.append(40.0)
		var radar_scope: PanelContainer = PanelContainer.new()
		radar_scope.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		radar_scope.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_BLUEPRINT_BG, ThemeFactory.COL_CARD_BORDER, 9, 1, 4, 4))
		lv.add_child(radar_scope)
		var radar: BlueprintRadar5 = BlueprintRadar5.new()
		radar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		radar.custom_minimum_size = Vector2(360, 104)
		radar.set_profile(radar_plan, radar_std)
		radar.tooltip_text = "五维蓝图方案 vs 赛道主流标尺\n外观易用=%s / 核心性能=%s / 稳定品质=%s（三大规格维立项投入刻度 0-8；赛道标尺取该赛道规格权重）\n技术拓展=主程技术力 %d + 技术平台加持 %d 座（赛道标尺=赛道技术门槛 %d）\n商业前景=赛道景气乘数 %.2f（赛道标尺=常态景气基准 1.00）" % [
			String(radar_names[0]) if radar_names.size() > 0 else "外观易用",
			String(radar_names[1]) if radar_names.size() > 1 else "核心性能",
			String(radar_names[2]) if radar_names.size() > 2 else "稳定品质",
			lead_tech_v,
			plat_cnt_rd,
			tech_req,
			mkt_mult_rd,
		]
		radar_scope.add_child(radar)

		# 赛道副标题条（代际迭代 + 现实标尺 + 一键贴合主流）
		var ver_row: HBoxContainer = HBoxContainer.new()
		ver_row.add_theme_constant_override("separation", 6)
		lv.add_child(ver_row)
		var ver_tag_s: String = "代际迭代 V%d" % int(pred.get("next_version", 1)) if has_pred else "初代立项 V1.0"
		var pts_tag_s: String = "配额 %d 点(代际+%d)" % [focus_budget, focus_budget - 10] if focus_budget > 10 else "配额 10 点"
		var ver_lbl: Label = UiWidgets.make_label("%s · %s · %s（标尺：%s）" % [String(sel_cat["name"]), ver_tag_s, pts_tag_s, era_bench], 12, ThemeFactory.COL_TEXT, true)
		ver_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ver_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ver_lbl.tooltip_text = "%s · 市场 %s（容量 %d）\n代际研发配额：V1=10点 / V2=12点 / V3=14点 / V4=16点 / V5+=18点（达标不扣分，超标解锁卖点特质）" % [String(pred.get("badge", "初代全新立项")), String(mkt_ci["badge"]), int(mkt_ci["capacity"])]
		ver_row.add_child(ver_lbl)
		if on_set_focus.is_valid() and radar_targets.size() >= 3:
			var b_fit: Button = Button.new()
			b_fit.text = "一键贴合主流"
			b_fit.custom_minimum_size = Vector2(92, ThemeFactory.eff_btn_height(26.0))
			UiWidgets.style_console_key(b_fit, false, ThemeFactory.COL_AMBER, true)
			var tgt_copy: Array = OperationsSim.recommended_focus_for_category(sel_cat, focus_budget)
			b_fit.pressed.connect(func() -> void: on_set_focus.call(tgt_copy))
			ver_row.add_child(b_fit)

		# 三轴权重刻度打磨器（代际配额 V1=10..V5+=18，单轴 1..8）
		var focus_total_rd: int = int(eff_focus[0]) + int(eff_focus[1]) + int(eff_focus[2])
		var min_axis_rd: int = maxi(1, focus_budget - 16)
		var max_axis_rd: int = mini(8, focus_budget - 2)
		var dim_cols: Array = [ThemeFactory.COL_AGENCY, ThemeFactory.COL_GREEN, ThemeFactory.COL_GOLD]
		var sliders_bay: PanelContainer = PanelContainer.new()
		sliders_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 8, 4))
		lv.add_child(sliders_bay)
		var sliders_v: VBoxContainer = VBoxContainer.new()
		sliders_v.add_theme_constant_override("separation", 2)
		sliders_bay.add_child(sliders_v)
		for i in range(mini(3, dims.size())):
			var d_it: Dictionary = dims[i]
			var mw: int = int(d_it["weight"])
			var my_f: int = int(eff_focus[i])
			var dr: HBoxContainer = HBoxContainer.new()
			dr.add_theme_constant_override("separation", 6)
			sliders_v.add_child(dr)
			var dl: Label = UiWidgets.make_label("%s(标%d)" % [String(d_it["name"]), mw], 12, ThemeFactory.COL_TEXT, true)
			dl.custom_minimum_size = Vector2(108, 0)
			dl.clip_text = true
			dr.add_child(dl)

			var b_m: Button = Button.new()
			b_m.text = "−"
			b_m.custom_minimum_size = Vector2(26, ThemeFactory.eff_btn_height(26.0))
			UiWidgets.style_console_key(b_m, false, ThemeFactory.COL_GOLD, true)
			b_m.add_theme_font_size_override("font_size", 14)
			b_m.disabled = my_f <= min_axis_rd
			var di: int = i
			b_m.pressed.connect(func() -> void:
				if on_set_focus.is_valid(): on_set_focus.call(OperationsSim.adjust_focus_alloc(eff_focus, di, -1, focus_budget))
				else: on_adjust_focus.call(di, -1))
			dr.add_child(b_m)

			dr.add_child(UiWidgets.SegmentedPipMeter.new(my_f, 8, dim_cols[i], mw))

			var b_p: Button = Button.new()
			b_p.text = "+"
			b_p.custom_minimum_size = Vector2(26, ThemeFactory.eff_btn_height(26.0))
			UiWidgets.style_console_key(b_p, false, ThemeFactory.COL_GOLD, true)
			b_p.add_theme_font_size_override("font_size", 14)
			b_p.disabled = my_f >= max_axis_rd
			b_p.pressed.connect(func() -> void:
				if on_set_focus.is_valid(): on_set_focus.call(OperationsSim.adjust_focus_alloc(eff_focus, di, 1, focus_budget))
				else: on_adjust_focus.call(di, 1))
			dr.add_child(b_p)

			var vl: Label = UiWidgets.make_label("%d/8" % my_f, 12, dim_cols[i].darkened(0.20), true)
			vl.custom_minimum_size = Vector2(28, 0)
			vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			dr.add_child(vl)

			var share_pct: int = int(round(float(my_f) / float(maxi(1, focus_total_rd)) * 100.0))
			var pl: Label = UiWidgets.make_label("%d%%" % share_pct, 12, dim_cols[i], true)
			pl.custom_minimum_size = Vector2(44, 0)
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			dr.add_child(pl)

		var grade_s: String = OperationsSim.focus_grade_label(dims, eff_focus)
		var f0_p: int = int(eff_focus[0]); var f1_p: int = int(eff_focus[1]); var f2_p: int = int(eff_focus[2])
		var pos_tag: String = "均衡主流定位"
		var hype_boost_rd: float = clampf(float(f0_p - 4) * 0.055, 0.0, 0.18) if f0_p >= 5 else 0.0
		var perf_mult_rd: float = 1.0 + (clampf(float(f1_p - 4) * 0.04, 0.0, 0.14) if f1_p >= 5 else 0.0)
		var life_rd: int = mini(14, (f2_p - 4) * 4) if f2_p >= 5 else 0
		var trait_s: String = OperationsSim.format_focus_traits(f0_p, f1_p, f2_p, hype_boost_rd, perf_mult_rd, life_rd)
		if not trait_s.is_empty():
			pos_tag = trait_s
		var ribbon_rd: UiWidgets.GoldenRibbonBanner = UiWidgets.GoldenRibbonBanner.new("★ %s · %s" % [pos_tag, grade_s], false)
		ribbon_rd.tooltip_text = ribbon_rd.text_str
		lv.add_child(ribbon_rd)

		# ---------------- 右栏：研发团队与立项测算 ----------------
		var right_card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_GOLD if kind_s == "hardware" else ThemeFactory.COL_PRIMARY, Color(0.42, 0.38, 0.30, 0.048), true, ThemeFactory.CARD_PAD_X, 6)
		right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_card.size_flags_stretch_ratio = 1.0
		workbench.add_child(right_card)
		var rv: VBoxContainer = VBoxContainer.new()
		rv.add_theme_constant_override("separation", 5)
		right_card.add_child(rv)
		var req_ok: bool = lead_tech_v >= tech_req
		var req_hdr_s: String = "研发 %d人 · 门槛技%d%s" % [lab_staff.size(), tech_req, (" ✓" if req_ok else " 待补强")]
		rv.add_child(UiWidgets.make_dark_pine_header_bar("研发团队与立项测算", "talent", req_hdr_s, ThemeFactory.FONT_SECTION))

		# 研发团队 4 槽位分页肖像阵列（空闲工程师优先排前，已在研主程显式标注兼任）
		var lead_pg_total: int = maxi(1, int(ceil(float(sorted_lab.size()) / float(LEAD_PAGE_SIZE))))
		lead_page_index = clampi(lead_page_index, 0, lead_pg_total - 1)
		var lead_pg_start: int = lead_page_index * LEAD_PAGE_SIZE
		var page_lab: Array = sorted_lab.slice(lead_pg_start, mini(lead_pg_start + LEAD_PAGE_SIZE, sorted_lab.size()))
		var team_row: HBoxContainer = HBoxContainer.new()
		team_row.add_theme_constant_override("separation", 6)
		rv.add_child(team_row)
		for slot_i in range(LEAD_PAGE_SIZE):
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
				slot_pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(s_bg, s_bd, 8, 2 if is_lead_s else 1, 5, 4, 1))
				slot_pc.mouse_filter = Control.MOUSE_FILTER_PASS
				slot_pc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				slot_pc.tooltip_text = "点击委任 %s 为本项目主程（技术 %d%s%s）" % [
					String(sm.get("name", "")),
					int(sm.get("tech_skill", 60)),
					" · CTO" if is_cto_s else "",
					" · 当前正兼任其他在研项目" if is_busy_s else "",
				]
				var lead_down: Array = [Vector2(-9999.0, -9999.0)]
				slot_pc.gui_input.connect(func(ev: InputEvent) -> void:
					if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
						if ev.pressed:
							lead_down[0] = ev.global_position
						elif ev.global_position.distance_to(lead_down[0]) < 10.0 and sm_id != eff_lead_id:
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
				var tk_b: Control = UiWidgets.make_badge("技 %d" % int(sm.get("tech_skill", 60)), ThemeFactory.COL_GREEN_SOFT if (role_ok_s or spec_ok_s) else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN_DARK if (role_ok_s or spec_ok_s) else ThemeFactory.COL_TEXT_SUB)
				tk_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				tk_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(tk_b)
			else:
				slot_pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_BAY_SOFT, ThemeFactory.COL_BAY_BORDER, 8, 1, 6, 6, 0))
				var ev_box: VBoxContainer = VBoxContainer.new()
				ev_box.alignment = BoxContainer.ALIGNMENT_CENTER
				ev_box.add_theme_constant_override("separation", 4)
				slot_pc.add_child(ev_box)
				# V2.8 统一空态：空缺工位使用无边框纯文字版空态块（紧凑卡片位）
				ev_box.add_child(UiWidgets.make_empty_state("空缺工位" if lead_page_index == 0 else "本页无更多", "", "", false))
				if on_goto_hire.is_valid():
					var b_hire_s: Button = Button.new()
					b_hire_s.text = "+ 招研发"
					b_hire_s.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(26.0))
					UiWidgets.style_console_key(b_hire_s, false, ThemeFactory.COL_PRIMARY, true)
					b_hire_s.pressed.connect(func() -> void: on_goto_hire.call())
					ev_box.add_child(b_hire_s)
			team_row.add_child(slot_pc)

		# 研发多于 4 人时：翻页浏览更多肖像 + 下拉直选全部研发人员（不再只能盲点轮换）
		if sorted_lab.size() > LEAD_PAGE_SIZE:
			var lead_bar: HBoxContainer = HBoxContainer.new()
			lead_bar.add_theme_constant_override("separation", 6)
			rv.add_child(lead_bar)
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
			var pg_lbl: Label = UiWidgets.make_label("%d/%d页 (共%d人)" % [lead_page_index + 1, lead_pg_total, sorted_lab.size()], 11, ThemeFactory.COL_TEXT_SUB, true)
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
			var opt_direct: OptionButton = _make_lead_option_button(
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

		# 对照 #04：三列核心测算凹槽（预计成品品质 / 总研发预算 / 建议公允售价）
		var est_m_num: int = int(eta_prev.get("months_left", base_dev_m)) if int(eta_prev.get("months_left", 99)) < 99 else base_dev_m
		var est_m_txt: String = "约 %d 个月" % est_m_num
		var est_low_i: int = int(fc.get("est_low", 60))
		var est_hi_i: int = int(fc.get("est_high", 72))
		var beat_ok: bool = bool(fc.get("beat_top", true))
		var est_price_i: int = int(fc.get("est_price", sel_cat["base_unit_price"]))
		var est_margin_i: int = int(fc.get("est_margin", 0))
		rv.add_child(UiWidgets.make_metric_triplet_bay([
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
		tac_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 8, 4))
		rv.add_child(tac_bay)
		var tac_v: VBoxContainer = VBoxContainer.new()
		tac_v.add_theme_constant_override("separation", 3)
		tac_bay.add_child(tac_v)

		var sw_row1: HFlowContainer = HFlowContainer.new()
		sw_row1.add_theme_constant_override("h_separation", 5)
		sw_row1.add_theme_constant_override("v_separation", 3)
		tac_v.add_child(sw_row1)
		sw_row1.add_child(UiWidgets.make_label("投入档位：", 11, ThemeFactory.COL_TEXT_SUB, true))
		var tier_short: Array = ["精简0.75×", "标准1.0×", "重金1.55×"]
		for bti in range(OperationsSim.BUDGET_TIERS.size()):
			var bt_d: Dictionary = OperationsSim.BUDGET_TIERS[bti]
			var b_bt: Button = Button.new()
			b_bt.text = ("● " if eff_budget_tier == bti else "") + String(tier_short[bti])
			b_bt.tooltip_text = "%s：%s" % [String(bt_d["name"]), String(bt_d["desc"])]
			b_bt.custom_minimum_size = Vector2(72, ThemeFactory.eff_btn_height(24.0))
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
		sw_row2.add_child(UiWidgets.make_label("技术路线：", 11, ThemeFactory.COL_TEXT_SUB, true))
		for rti in range(OperationsSim.RD_ROUTES.size()):
			var rt_d: Dictionary = OperationsSim.RD_ROUTES[rti]
			var b_rt: Button = Button.new()
			b_rt.text = ("● " if eff_route == rti else "") + String(rt_d["name"])
			b_rt.tooltip_text = String(rt_d["desc"])
			b_rt.custom_minimum_size = Vector2(66, ThemeFactory.eff_btn_height(24.0))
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
			var cb_n_sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_BAY_BORDER, 5, 1, 8, 2, 0)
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
			bonus_notes.append("技术栈加持(品+%d/速+%d%%)" % [int(plat_b_ui.get("quality_bonus", 0)), int(round(float(plat_b_ui.get("rd_speed_bonus", 0.0)) * 100.0))])
		for ps_it in OperationsSim.potential_suites_for_category(state, sel_cid):
			if bool(ps_it["ready_to_activate"]):
				bonus_notes.append("★ 立项即激活套装【%s】+%d%%销量" % [String(ps_it["name"]), int(ps_it["bonus_pct"])])
			elif bool(ps_it["already_active"]):
				bonus_notes.append("套装【%s】+%d%%已激活" % [String(ps_it["name"]), int(ps_it["bonus_pct"])])
		var survey_txt: String = "赛道调研：%s" % String(fc.get("market_hint", "当前赛道可正常切入。"))
		if not bonus_notes.is_empty():
			survey_txt += "  |  " + " · ".join(bonus_notes)
		var fc_lbl: Label = UiWidgets.make_label(survey_txt, 11, ThemeFactory.COL_GREEN_DARK if beat_ok else ThemeFactory.COL_AMBER_HOVER)
		fc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rv.add_child(fc_lbl)

		# 底部常驻立项启动栏（保持 RDLaunchAction 节点名供 GamePanels._dock_modal_action 置底固定）
		var launch_row: HBoxContainer = HBoxContainer.new()
		launch_row.name = "RDLaunchAction"
		launch_row.add_theme_constant_override("separation", 10)
		body.add_child(launch_row)
		rd_name_edit = LineEdit.new()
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
			"并行槽已满 (%d/%d) · 地图扩建研发 →" % [state.active_projects.size(), max_rd] if slots_full_rd else "立项启动研发（%s）" % ThemeFactory.fmt_money(eff_dev_cost)
		)
		var go_btn: Button = UiWidgets.make_icon_button(go_txt, "estate" if (slots_full_rd and not lab_staff.is_empty()) else "research", 232)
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
				var res_rd: Dictionary = OperationsSim.start_project(state, data, sel_cid, nm, eff_focus, eff_lead_id, eff_retire, bt_launch, rt_launch)
				if bool(res_rd.get("ok", false)):
					setup_mode = "active"
					on_clear_draft.call()
				on_notify.call(res_rd)
			)
		launch_row.add_child(go_btn)

	return rd_name_edit
