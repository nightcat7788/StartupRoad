class_name TalentPanel
extends RefCounted

# 中关村人才中心（主副双栏：1行脉搏顶栏 + 高管内阁3席展台 + 左38%极简清单 + 右62%深度检视器）

const LOW_LOYALTY_THRESHOLD: int = 60
const _DEPT_LABELS: Dictionary = {"lab": "研发部", "sales": "销售部", "mgmt": "管理部"}

const SORT_OPTIONS: Array = [{"id": "default", "label": "默认排序"}, {"id": "loyalty_asc", "label": "忠诚度升序 ↑"}, {"id": "tech_desc", "label": "技术能力降序 ↓"}, {"id": "salary_desc", "label": "月薪降序 ↓"}, {"id": "combo_desc", "label": "综合能力降序 ↓"}]
const CAND_SORT_OPTIONS: Array = [{"id": "default", "label": "默认排序"}, {"id": "tech_desc", "label": "技术能力降序 ↓"}, {"id": "biz_desc", "label": "商务能力降序 ↓"}, {"id": "salary_asc", "label": "月薪升序 ↑"}]
const LEG_SORT_OPTIONS: Array = [{"id": "default", "label": "默认排序"}, {"id": "will_desc", "label": "跳槽动心降序 ↓"}, {"id": "tech_desc", "label": "技术能力降序 ↓"}, {"id": "biz_desc", "label": "商务能力降序 ↓"}]

static var dept_filter: String = "all"
static var sort_mode: String = "default"
static var mkt_filter: String = "all"
static var mkt_sort_mode: String = "default"
static var leg_filter: String = "all"
static var leg_sort_mode: String = "default"
static var selected_staff_id: int = -1
static var selected_mkt_id: int = -1
static var selected_leg_id: int = -1
static var narrow_detail_open: bool = false
static var _left_scroll_y: int = 0
static var page_index: int = 0
static var mkt_page_index: int = 0
static var leg_page_index: int = 0


static func reset_view_state() -> void:
	dept_filter = "all"; sort_mode = "default"; mkt_filter = "all"; mkt_sort_mode = "default"
	leg_filter = "all"; leg_sort_mode = "default"; narrow_detail_open = false; _left_scroll_y = 0
	selected_staff_id = -1; selected_mkt_id = -1; selected_leg_id = -1
	page_index = 0; mkt_page_index = 0; leg_page_index = 0


static func render(
	body: VBoxContainer, state: GameState, data: DataLoader, active_tab: int,
	on_tab: Callable, on_notify: Callable, on_open_chat: Callable,
	on_guide_pulse: Callable, on_open_poach: Callable = Callable(), on_open: Callable = Callable()
) -> void:
	var mkt_cands: Array = TalentSim.market_candidates(state, data)
	var leg_cands: Array = TalentSim.rival_legends(state, data)
	var mgmt_b: Dictionary = TalentSim.mgmt_bonus_summary(state)
	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0

	body.add_child(UiWidgets.make_segmented_tab_bar([
		{"id": 0, "label": "在职核心团队 (%d)" % state.staff.size(), "icon": "talent", "accent": ThemeFactory.COL_PRIMARY},
		{"id": 1, "label": "海淀人才市场 · 直招 (%d)" % (state.generic_candidates.size() + mkt_cands.size()), "icon": "company", "accent": ThemeFactory.COL_AGENCY},
		{"id": 2, "label": "友商名将录 · 挖角 (%d)" % leg_cands.size(), "icon": "trophy", "accent": ThemeFactory.COL_GOLD},
	], active_tab, func(sel_idx: Variant) -> void:
		var nxt_tab: int = int(sel_idx)
		if nxt_tab != active_tab:
			narrow_detail_open = false
			_left_scroll_y = 0
		on_tab.call(nxt_tab)
	, ThemeFactory.COL_PRIMARY))

	body.add_child(_build_pulse_bar(state, mgmt_b))
	if active_tab == 0:
		body.add_child(_build_executive_cabinet(state, data, on_tab, on_notify, on_open))

	var split: Dictionary = UiWidgets.make_master_detail_split(
		vp_w, narrow_detail_open,
		func() -> void: narrow_detail_open = false; on_tab.call(active_tab),
		0.38, 440.0
	)
	body.add_child(split["root"] as Control)
	var left_vbox: VBoxContainer = split["left_vbox"] as VBoxContainer
	var right_vbox: VBoxContainer = split["right_vbox"] as VBoxContainer
	var left_scroll: ScrollContainer = split["left_scroll"] as ScrollContainer

	if active_tab == 0:
		_render_staff_tab(left_vbox, right_vbox, left_scroll, state, data, on_tab, on_notify, on_open_chat, on_guide_pulse, on_open_poach)
	elif active_tab == 1:
		_render_market_tab(left_vbox, right_vbox, left_scroll, state, data, mkt_cands, leg_cands.size(), on_tab, on_notify, on_open_chat, on_guide_pulse, on_open_poach)
	else:
		_render_legends_tab(left_vbox, right_vbox, left_scroll, state, data, leg_cands, on_tab, on_notify, on_open_chat, on_guide_pulse, on_open_poach)

	if _left_scroll_y > 0 and left_scroll != null:
		left_scroll.set_deferred("scroll_vertical", _left_scroll_y)


static func _build_pulse_bar(state: GameState, mgmt_b: Dictionary) -> PanelContainer:
	var mgmt_lvl: int = EstateSim.facility_level(state, "mgmt")
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var tot_disc_v: int = int(round((float(fac_b.get("fixed_cost_discount", 0.0)) + float(mgmt_b.get("cost_discount", 0.0))) * 100.0))
	var bar: PanelContainer = _make_bay_panel(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 10, 5)
	var hb: HBoxContainer = _hbox(8, bar)
	var pulse_txt: String = "工位 %d/%d  ·  月薪 %s  ·  研发%d / 销售%d / 管理%d  ·  行政Lv.%d (降本 %d%% · 托管%d款)" % [
		state.staff.size(), EstateSim.total_staff_capacity(state), ThemeFactory.fmt_money(TalentSim.total_monthly_payroll(state)),
		int(TalentSim.room_power(state, "lab")["count"]), int(TalentSim.room_power(state, "sales")["count"]),
		int(mgmt_b.get("count", 0)), mgmt_lvl, tot_disc_v, int(mgmt_b.get("auto_ops_cap", 3)),
	]
	hb.add_child(_fit_label(UiWidgets.make_label(pulse_txt, 12, ThemeFactory.COL_TEXT, true), false, pulse_txt + "\n总部共享托管名额 +%d，专卖卖场与行政设施额外扩容托管上限；增聘管理人员持续增加托管名额与降本获单。" % int(mgmt_b.get("network_slots", 0))))
	if state.quiet_visitors:
		hb.add_child(UiWidgets.make_badge("访客免打扰", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	return bar


static func _render_staff_tab(
	left_vbox: VBoxContainer, right_vbox: VBoxContainer, left_scroll: ScrollContainer,
	state: GameState, data: DataLoader, on_tab: Callable, on_notify: Callable,
	on_open_chat: Callable, on_guide_pulse: Callable, on_open_poach: Callable
) -> void:
	var low_loy: Array = TalentSim.low_loyalty_staff(state, LOW_LOYALTY_THRESHOLD)
	if state.staff.is_empty():
		var empty_bar: HBoxContainer = _hbox(6, left_vbox)
		empty_bar.add_child(_build_team_manage_menu(state, low_loy, on_notify))
		empty_bar.add_child(_fit_label(UiWidgets.make_label("暂无在职员工", 12, ThemeFactory.COL_MUTED)))
		var go_mkt: Callable = func() -> void: narrow_detail_open = false; _left_scroll_y = 0; on_tab.call(1)
		left_vbox.add_child(_make_empty_cta("尚未招募核心团队成员", "先前往【海淀人才市场】签下首批研发与销售骨干。", "前往海淀人才市场 →", go_mkt))
		right_vbox.add_child(_make_empty_cta("等待首位伙伴加入", "团队就位后，可在此检视能力结构、调配部门、谈心攻坚或授予期权。", "去人才市场直招 →", go_mkt))
		return

	var cnts: Dictionary = _count_depts(state.staff, true)
	var pills: Array = _dept_filter_pills(state.staff.size(), cnts, ThemeFactory.COL_PRIMARY, {"id": "low_loyal", "label": "低忠 (%d)" % low_loy.size(), "accent": ThemeFactory.COL_RED})
	_build_left_controls(
		left_vbox, _build_team_manage_menu(state, low_loy, on_notify),
		SORT_OPTIONS, sort_mode, func(m_s: String) -> void: sort_mode = m_s; _left_scroll_y = 0; on_tab.call(0),
		pills, dept_filter, ThemeFactory.COL_PRIMARY,
		func(f_s: Variant) -> void: dept_filter = String(f_s); _left_scroll_y = 0; on_tab.call(0)
	)

	if not low_loy.is_empty():
		var low_names := low_loy.map(func(m: Dictionary) -> String: return "%s(%d)" % [m.get("name", ""), m.get("loyalty", 50)])
		var warn_bar: PanelContainer = PanelContainer.new()
		warn_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED, 8, 1, 8, 5))
		left_vbox.add_child(warn_bar)
		var whb: HBoxContainer = _hbox(6, warn_bar)
		whb.add_child(_fit_label(UiWidgets.make_label("挖角预警：%d人忠诚<60" % low_loy.size(), 12, ThemeFactory.COL_RED_DARK, true), false, "可能被竞品高薪挖走：%s" % "、".join(low_names)))
		var preview := TalentSim.stabilization_preview(state, low_loy)
		var b_stab := _make_btn("一键加薪稳忠 +%s/月" % ThemeFactory.fmt_compact_money(preview.delta), 26.0, "为 %d 人上调底薪 12%%，每人至少增加 ¥100。含津贴合计增加 %s/月。" % [preview.count, ThemeFactory.fmt_money(preview.delta)])
		b_stab.disabled = preview.count == 0
		ThemeFactory.style_accent_button(b_stab, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED, Color.WHITE, 7)
		b_stab.pressed.connect(func() -> void: on_notify.call(TalentSim.stabilize_low_loyalty_staff(state, 60, 0.12), "cash"))
		whb.add_child(b_stab)

	var staff_filtered := state.staff.filter(_staff_in_filter)
	_sort_talents(staff_filtered, sort_mode)
	if staff_filtered.is_empty():
		left_vbox.add_child(_make_empty_cta("当前筛选无匹配员工", "共 %d 名在职员工，切换筛选条件即可查看。" % state.staff.size(), "显示全部成员", func() -> void: dept_filter = "all"; _left_scroll_y = 0; on_tab.call(0)))
		right_vbox.add_child(UiWidgets.make_empty_state("左侧暂无可检视成员", "请点击「显示全部成员」或切换部门芯片。"))
		return

	var sel_member: Dictionary = staff_filtered[_resolve_selected_index(staff_filtered, selected_staff_id)] as Dictionary
	selected_staff_id = int(sel_member.get("id", -1))
	for m_v in staff_filtered:
		var m: Dictionary = m_v as Dictionary
		var tid: int = int(m.get("id", -1))
		var exec_role: String = TalentSim.executive_role_of(state, tid) if bool(m.get("legendary", false)) else ""
		var is_exec: bool = not exec_role.is_empty()
		var exec_code: String = String((TalentSim.EXECUTIVE_DEFS.get(exec_role, {}) as Dictionary).get("code", exec_role.to_upper())) if is_exec else ""
		var dept_key: String = _staff_dept(m)
		var dcols: Array = _dept_tag_colors(dept_key)
		var loy: int = int(m.get("loyalty", 75)); var is_low: bool = loy < LOW_LOYALTY_THRESHOLD
		var mi_r: Dictionary = TalentSim.staff_mood_info(state, m); var is_need_r: bool = bool(mi_r["needs_raise"]) or int(mi_r["mood"]) < 48
		var is_ret_soon: bool = int(m.get("age", 28)) >= 60; var is_part: bool = int(m.get("affection", 40)) >= 80
		var b2_txt: String = "低忠预警" if is_low else (String(mi_r["label"]) if is_need_r else ("临退·%d岁" % int(m.get("age", 60)) if is_ret_soon else (String(_DEPT_LABELS.get(dept_key, "研发部")) if is_exec else ("合伙人" if is_part else ""))))
		var b2_bg: Color = ThemeFactory.COL_RED_SOFT if (is_low or int(mi_r["mood"]) < 42) else (ThemeFactory.COL_AMBER_SOFT if (is_need_r or is_ret_soon or is_part) else ThemeFactory.COL_SURFACE_ALT)
		var b2_fg: Color = ThemeFactory.COL_RED_DARK if (is_low or int(mi_r["mood"]) < 42) else (ThemeFactory.COL_AMBER_HOVER if (is_need_r or is_ret_soon) else (ThemeFactory.COL_TEXT_SUB if is_exec else ThemeFactory.COL_GOLD_DARK))
		left_vbox.add_child(UiWidgets.make_master_list_row(
			"%s（%d岁）" % [String(m.get("name", "")), int(m.get("age", 28))], exec_code if is_exec else String(_DEPT_LABELS.get(dept_key, "研发部")),
			ThemeFactory.COL_GOLD if is_exec else (dcols[0] as Color), Color.WHITE if is_exec else (dcols[1] as Color),
			"%s · 忠%d" % [ThemeFactory.fmt_money(TalentSim.effective_monthly_salary(state, m)), loy], ThemeFactory.COL_RED_DARK if is_low else (ThemeFactory.COL_GOLD_DARK if is_exec else ThemeFactory.COL_TEXT),
			tid == selected_staff_id, func() -> void: _left_scroll_y = left_scroll.scroll_vertical; selected_staff_id = tid; narrow_detail_open = left_scroll.get_viewport_rect().size.x < UiWidgets.MASTER_DETAIL_NARROW_BP; on_tab.call(0),
			ThemeFactory.get_staff_portrait(m), String(TalentSim.ROOM_LABELS.get(dept_key, "研发室")),
			ThemeFactory.COL_RED if is_low else (ThemeFactory.COL_GOLD if is_exec else ThemeFactory.COL_PRIMARY), b2_txt, b2_bg, b2_fg
		))
	_register_list_nav(staff_filtered, 0, left_scroll, on_tab)
	_render_detail_inspector(right_vbox, state, data, sel_member, true, on_notify, on_open_chat, on_guide_pulse, on_open_poach)


static func _render_market_tab(
	left_vbox: VBoxContainer, right_vbox: VBoxContainer, left_scroll: ScrollContainer,
	state: GameState, data: DataLoader, mkt_cands: Array, leg_cnt: int,
	on_tab: Callable, on_notify: Callable, on_open_chat: Callable, on_guide_pulse: Callable, on_open_poach: Callable
) -> void:
	var all_cands: Array = []
	all_cands.append_array(state.generic_candidates)
	all_cands.append_array(mkt_cands)
	var cnts: Dictionary = _count_depts(all_cands, false)
	var pills: Array = _dept_filter_pills(all_cands.size(), cnts, ThemeFactory.COL_AGENCY, {"id": "generic", "label": "招聘会 (%d)" % state.generic_candidates.size(), "accent": ThemeFactory.COL_GREEN_DARK}, true)
	var refresh_menu: MenuButton = UiWidgets.make_batch_menu_button("刷新招聘会 ▾", NpcEventSim.paid_refresh_menu_items(state), func(pick_f: String) -> void:
		var r_ref: Dictionary = NpcEventSim.paid_refresh_generic_candidates(state, pick_f)
		if bool(r_ref.get("ok", false)):
			mkt_filter = "all" if pick_f == "balanced" else pick_f; _left_scroll_y = 0
			if not state.generic_candidates.is_empty(): selected_mkt_id = int((state.generic_candidates[0] as Dictionary).get("id", -1))
		on_notify.call(r_ref, "cash"), ThemeFactory.COL_GOLD, "TalentRefreshMenuBtn")
	_build_left_controls(
		left_vbox, refresh_menu,
		CAND_SORT_OPTIONS, mkt_sort_mode, func(m_s: String) -> void: mkt_sort_mode = m_s; _left_scroll_y = 0; on_tab.call(1),
		pills, mkt_filter, ThemeFactory.COL_AGENCY,
		func(f_s: Variant) -> void: mkt_filter = String(f_s); _left_scroll_y = 0; on_tab.call(1)
	)

	var filtered: Array = []
	for c_v in all_cands:
		var cd: Dictionary = c_v as Dictionary
		if mkt_filter == "all" or (mkt_filter == "generic" and bool(cd.get("is_generic", false))) or _cand_dept(cd) == mkt_filter:
			filtered.append(cd)
	_sort_talents(filtered, mkt_sort_mode)

	if filtered.is_empty():
		left_vbox.add_child(_make_empty_cta(
			"当前筛选暂无候选人", "可切换筛选芯片，或前往友商名将录高薪挖角。",
			"查看全部候选" if not all_cands.is_empty() else "查看友商名将录 →",
			func() -> void:
				if not all_cands.is_empty():
					mkt_filter = "all"; on_tab.call(1)
				else:
					narrow_detail_open = false; on_tab.call(2)
		))
		right_vbox.add_child(UiWidgets.make_empty_state("暂无待签约候选人", "中关村传奇人物皆供职于各自科技公司，请切换至【友商名将录】。"))
		return

	var sel_cand: Dictionary = filtered[_resolve_selected_index(filtered, selected_mkt_id)] as Dictionary
	selected_mkt_id = int(sel_cand.get("id", -1))
	for c_v2 in filtered:
		var m: Dictionary = c_v2 as Dictionary
		var tid: int = int(m.get("id", -1))
		var dept_key: String = _cand_dept(m)
		var dcols: Array = _dept_tag_colors(dept_key)
		var is_gen: bool = bool(m.get("is_generic", false))
		var is_leg: bool = bool(m.get("legendary", false))
		left_vbox.add_child(UiWidgets.make_master_list_row(
			"%s（%d岁）" % [String(m.get("name", "")), int(m.get("age", 28))], String(_DEPT_LABELS.get(dept_key, "研发部")),
			dcols[0] as Color, dcols[1] as Color, "%s · 忠%d" % [ThemeFactory.fmt_money(int(m.get("monthly_salary", 600))), int(m.get("loyalty", 75))], ThemeFactory.COL_TEXT,
			tid == selected_mkt_id, func() -> void: _left_scroll_y = left_scroll.scroll_vertical; selected_mkt_id = tid; narrow_detail_open = left_scroll.get_viewport_rect().size.x < UiWidgets.MASTER_DETAIL_NARROW_BP; on_tab.call(1),
			ThemeFactory.get_staff_portrait(m), NpcEventSim.staff_archetype_label(m), ThemeFactory.COL_AGENCY,
			"招聘会" if is_gen else ("传奇在野" if is_leg else "在野专才"),
			ThemeFactory.COL_GREEN_SOFT if is_gen else (ThemeFactory.COL_AMBER_SOFT if is_leg else ThemeFactory.COL_AGENCY_SOFT),
			ThemeFactory.COL_GREEN_DARK if is_gen else (ThemeFactory.COL_AMBER_HOVER if is_leg else ThemeFactory.COL_AGENCY_DARK)
		))

	var tip_bar: PanelContainer = PanelContainer.new()
	tip_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 8, 1, 8, 6))
	left_vbox.add_child(tip_bar)
	var thb: HBoxContainer = _hbox(6, tip_bar)
	thb.add_child(_fit_label(UiWidgets.make_label("传奇名将皆供职于友商", 11, ThemeFactory.COL_TEXT_SUB), true))
	var b_go_l: Button = _make_btn("名将录 (%d) →" % leg_cnt, 26.0)
	ThemeFactory.style_accent_button(b_go_l, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
	b_go_l.pressed.connect(func() -> void: narrow_detail_open = false; _left_scroll_y = 0; on_tab.call(2))
	thb.add_child(b_go_l)
	_register_list_nav(filtered, 1, left_scroll, on_tab)
	_render_detail_inspector(right_vbox, state, data, sel_cand, false, on_notify, on_open_chat, on_guide_pulse, on_open_poach)


static func _render_legends_tab(
	left_vbox: VBoxContainer, right_vbox: VBoxContainer, left_scroll: ScrollContainer,
	state: GameState, data: DataLoader, leg_cands: Array,
	on_tab: Callable, on_notify: Callable, on_open_chat: Callable, on_guide_pulse: Callable, on_open_poach: Callable
) -> void:
	if leg_cands.is_empty():
		left_vbox.add_child(UiWidgets.make_empty_state("友商现役传奇已悉数招揽", "当前年代所有已履新传奇名将均已为您效力！"))
		right_vbox.add_child(_make_empty_cta("中关村名将悉数归心", "可返回【在职核心团队】任命高管内阁（CTO / COO / CFO）。", "返回核心团队 →", func() -> void: narrow_detail_open = false; on_tab.call(0)))
		return

	var cnts: Dictionary = _count_depts(leg_cands, false)
	var cnt_ready: int = 0
	for l_v in leg_cands:
		var ld: Dictionary = l_v as Dictionary
		if bool(ld.get("employer_acquired", false)) or int(ld.get("poach_willingness", 0)) >= TalentSim.POACH_OFFER_MIN_WILLINGNESS:
			cnt_ready += 1
	var pills: Array = _dept_filter_pills(leg_cands.size(), cnts, ThemeFactory.COL_GOLD, {"id": "ready", "label": "可递约 (%d)" % cnt_ready, "accent": ThemeFactory.COL_GREEN_DARK}, true)
	_build_left_controls(
		left_vbox, UiWidgets.make_badge("现役传奇 %d 位" % leg_cands.size(), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK),
		LEG_SORT_OPTIONS, leg_sort_mode, func(m_s: String) -> void: leg_sort_mode = m_s; _left_scroll_y = 0; on_tab.call(2),
		pills, leg_filter, ThemeFactory.COL_GOLD,
		func(f_s: Variant) -> void: leg_filter = String(f_s); _left_scroll_y = 0; on_tab.call(2)
	)

	var filtered: Array = []
	for l_v2 in leg_cands:
		var ld2: Dictionary = l_v2 as Dictionary
		var is_ready: bool = bool(ld2.get("employer_acquired", false)) or int(ld2.get("poach_willingness", 0)) >= TalentSim.POACH_OFFER_MIN_WILLINGNESS
		if leg_filter == "all" or (leg_filter == "ready" and is_ready) or _cand_dept(ld2) == leg_filter:
			filtered.append(ld2)
	_sort_talents(filtered, leg_sort_mode)

	if filtered.is_empty():
		left_vbox.add_child(_make_empty_cta("当前筛选无匹配名将", "可切换筛选芯片浏览全部 %d 位现役传奇。" % leg_cands.size(), "显示全部名将", func() -> void: leg_filter = "all"; _left_scroll_y = 0; on_tab.call(2)))
		right_vbox.add_child(UiWidgets.make_empty_state("暂无匹配名将", "请切换左侧筛选条件查看现役传奇档案。"))
		return

	var sel_leg: Dictionary = filtered[_resolve_selected_index(filtered, selected_leg_id)] as Dictionary
	selected_leg_id = int(sel_leg.get("id", -1))
	for l_v3 in filtered:
		var m: Dictionary = l_v3 as Dictionary
		var tid: int = int(m.get("id", -1))
		var dept_key: String = _cand_dept(m)
		var emp_nm: String = String(m.get("employer_name", ""))
		var pw_v: int = int(m.get("poach_willingness", 0))
		var st_info: Array = _legend_row_status(state, m)
		var disc: bool = bool(m.get("poach_discounted", false))
		var ready_ok: bool = bool(m.get("employer_acquired", false)) or pw_v >= TalentSim.POACH_OFFER_MIN_WILLINGNESS
		left_vbox.add_child(UiWidgets.make_master_list_row(
			"%s（%d岁）" % [String(m.get("name", "")), int(m.get("age", 28))], String(st_info[0]), st_info[1] as Color, st_info[2] as Color,
			"%s · 动心%d%%" % [ThemeFactory.fmt_money(int(m.get("monthly_salary", 600))), pw_v], ThemeFactory.COL_GREEN_DARK if ready_ok else ThemeFactory.COL_GOLD_DARK,
			tid == selected_leg_id, func() -> void: _left_scroll_y = left_scroll.scroll_vertical; selected_leg_id = tid; narrow_detail_open = left_scroll.get_viewport_rect().size.x < UiWidgets.MASTER_DETAIL_NARROW_BP; on_tab.call(2),
			ThemeFactory.get_staff_portrait(m), emp_nm if not emp_nm.is_empty() else "中关村友商", ThemeFactory.COL_GREEN_DARK if ready_ok else ThemeFactory.COL_GOLD,
			"5折渗透" if disc else String(_DEPT_LABELS.get(dept_key, "研发部")),
			ThemeFactory.COL_GREEN_SOFT if disc else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN_DARK if disc else ThemeFactory.COL_TEXT_SUB
		))
	_register_list_nav(filtered, 2, left_scroll, on_tab)
	_render_detail_inspector(right_vbox, state, data, sel_leg, false, on_notify, on_open_chat, on_guide_pulse, on_open_poach)


static func _render_detail_inspector(
	right_vbox: VBoxContainer, state: GameState, data: DataLoader, m: Dictionary, is_hired: bool,
	on_notify: Callable, on_open_chat: Callable, on_guide_pulse: Callable, on_open_poach: Callable
) -> void:
	right_vbox.add_theme_constant_override("separation", 6)
	var tid: int = int(m.get("id", -1))
	var is_leg: bool = bool(m.get("legendary", false))
	var exec_role: String = TalentSim.executive_role_of(state, tid) if (is_hired and is_leg) else ""
	var is_exec: bool = not exec_role.is_empty()
	var exec_code: String = String((TalentSim.EXECUTIVE_DEFS.get(exec_role, {}) as Dictionary).get("code", exec_role.to_upper())) if is_exec else ""
	var base_sal: int = TalentSim.current_base_salary(state, m) if is_hired else int(m.get("monthly_salary", 600))
	var eff_sal: int = TalentSim.effective_monthly_salary(state, m) if is_hired else base_sal
	var loy: int = int(m.get("loyalty", 75))
	var dept_key: String = _staff_dept(m) if is_hired else _cand_dept(m)
	var dcols: Array = _dept_tag_colors(dept_key)
	var accent: Color = ThemeFactory.COL_RED if (is_hired and loy < LOW_LOYALTY_THRESHOLD) else (ThemeFactory.COL_GOLD if is_exec else (ThemeFactory.COL_AMBER if is_leg else ThemeFactory.COL_PRIMARY))
	var is_gen: bool = bool(m.get("is_generic", false))
	var is_free: bool = bool(m.get("free_agent", true))
	var has_poach_bar: bool = (not is_hired) and (not is_free) and (not is_gen)
	var emp_nm: String = String(m.get("employer_name", ""))

	var hero: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(accent, ThemeFactory.COL_RED_SOFT if (is_hired and loy < LOW_LOYALTY_THRESHOLD) else ThemeFactory.COL_SURFACE_RAISED, false, 12, 7)
	right_vbox.add_child(hero)
	var h_hb: HBoxContainer = _hbox(12, hero)
	h_hb.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(m), 70, accent, 12))
	var info_vb: VBoxContainer = _vbox(3, h_hb)
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var name_row: HFlowContainer = HFlowContainer.new()
	name_row.add_theme_constant_override("h_separation", 6)
	name_row.add_theme_constant_override("v_separation", 3)
	info_vb.add_child(name_row)
	name_row.add_child(UiWidgets.make_label("%s（%d岁）" % [String(m.get("name", "")), int(m.get("age", 28))], 18, ThemeFactory.COL_TEXT, true))
	if is_exec:
		name_row.add_child(UiWidgets.make_badge(exec_code, ThemeFactory.COL_GOLD, Color.WHITE))
	name_row.add_child(UiWidgets.make_badge(String(_DEPT_LABELS.get(dept_key, "研发部")), dcols[0] as Color, dcols[1] as Color))
	name_row.add_child(UiWidgets.make_badge(NpcEventSim.staff_archetype_label(m), ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))
	if is_leg:
		_append_legend_badges(name_row, state, m, is_hired, emp_nm)

	var eff_sal_s: String = ThemeFactory.fmt_money(eff_sal)
	var base_sal_s: String = ThemeFactory.fmt_money(base_sal)
	var is_expat_m: bool = is_hired and bool(m.get("expat_sv", false))
	var allow_tag: String = "+15%高管/+15%外派" if (is_exec and is_expat_m) else ("+15%高管津贴" if is_exec else ("+15%硅谷外派津贴" if is_expat_m else ""))
	var allow_txt: String = ("（当期基薪 %s · %s）" % [base_sal_s, allow_tag]) if not allow_tag.is_empty() else ""
	var role_line: String = ("%s · 实发月薪 %s%s" % [String(TalentSim.ROOM_LABELS.get(dept_key, "研发室")), eff_sal_s, allow_txt]) if is_hired else (
		"海淀招聘会直招 · 高忠诚低薪骨干 · 月薪 %s" % eff_sal_s if is_gen else (
			"中关村在野专才 · 1 倍月薪直接签约 · 月薪 %s" % eff_sal_s if is_free else "现任：%s · %s · 原月薪 %s" % [emp_nm if not emp_nm.is_empty() else "中关村友商", String(m.get("employer_title", "核心高管")), base_sal_s]
		)
	)
	info_vb.add_child(_fit_label(UiWidgets.make_label(role_line, 12, ThemeFactory.COL_RED_DARK if has_poach_bar else ThemeFactory.COL_TEXT_SUB, has_poach_bar), true))

	var t_prof: Dictionary = TalentSim.talent_profile(m)
	var alma_s: String = String(t_prof.get("alma_mater", ""))
	var bio_line: String = ("出身：%s · 专攻：%s · %s" % [alma_s, String(t_prof.get("specialty_label", "")), NpcEventSim.personality_tag(m)]) if not alma_s.is_empty() else NpcEventSim.personality_tag(m)
	info_vb.add_child(_fit_label(UiWidgets.make_label(bio_line, 12, ThemeFactory.COL_TEXT_SUB), true))
	var ltrait: Dictionary = TalentSim.legend_trait_bonus(m)
	if bool(ltrait.get("has_trait", false)) and not String(ltrait.get("label", "")).is_empty():
		info_vb.add_child(_fit_label(UiWidgets.make_label("★ 传奇特质：" + String(ltrait["label"]), 12, ThemeFactory.COL_GOLD_DARK, true), true))

	var stat_bay: PanelContainer = _make_bay_panel(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 12, 6)
	right_vbox.add_child(stat_bay)
	var stat_grid: GridContainer = GridContainer.new()
	stat_grid.columns = 2 if has_poach_bar else 1
	stat_grid.add_theme_constant_override("h_separation", 18 if has_poach_bar else 10)
	stat_grid.add_theme_constant_override("v_separation", 4)
	stat_bay.add_child(stat_grid)
	var bars: Array = [["技术研发", int(m.get("tech_skill", 70)), ThemeFactory.COL_PRIMARY], ["商务营销", int(m.get("biz_skill", 70)), ThemeFactory.COL_GREEN_DARK]]
	var mi_d: Dictionary = TalentSim.staff_mood_info(state, m) if is_hired else {}
	if is_hired:
		bars.append(["默契协同", int(m.get("affection", 40)), ThemeFactory.COL_PURPLE])
		bars.append(["当前情绪", int(mi_d.get("mood", 78)), mi_d.get("color", ThemeFactory.COL_TEXT_SUB) as Color])
	else:
		bars.append(["团队忠诚", loy, ThemeFactory.COL_RED if loy < LOW_LOYALTY_THRESHOLD else (ThemeFactory.COL_GREEN_DARK if loy >= 80 else ThemeFactory.COL_GOLD)])
	if has_poach_bar:
		var pw_v: int = int(m.get("poach_willingness", 0))
		bars.append(["跳槽动心", pw_v, ThemeFactory.COL_GREEN_DARK if pw_v >= TalentSim.POACH_OFFER_MIN_WILLINGNESS else (ThemeFactory.COL_AMBER_HOVER if pw_v > 0 else ThemeFactory.COL_MUTED)])
	for bd_raw in bars:
		var bd: Array = bd_raw as Array
		var bs: HBoxContainer = UiWidgets.make_stat_bar(String(bd[0]), int(bd[1]), 100, bd[2] as Color)
		bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if String(bd[0]) == "默契协同":
			bs.tooltip_text = "员工与团队协作默契度（0–100）：达到 80 可晋升为核心合伙人。"
		stat_grid.add_child(bs)

	if is_hired:
		var tenure_m: int = maxi(1, int(m.get("months_worked", 0)) + 1); var tenure_s: String = ("%d年" % (tenure_m / 12)) if tenure_m >= 12 else ("%d月" % tenure_m)
		var age_v: int = int(m.get("age", 28)); var need_r_d: bool = bool(mi_d.get("needs_raise", false))
		var sal_sub: String = ("行情约%s·需加薪" % ThemeFactory.fmt_compact_money(int(mi_d.get("fair_salary", 600)))) if need_r_d else ("含+15%津贴" if is_exec else "")
		right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "当前月薪", "value": eff_sal_s, "sub": sal_sub, "color": ThemeFactory.COL_RED_DARK if need_r_d else (ThemeFactory.COL_GOLD_DARK if is_exec else ThemeFactory.COL_TEXT), "tooltip": "基础月薪 %s · 市场行情约 %s%s" % [base_sal_s, ThemeFactory.fmt_compact_money(int(mi_d.get("fair_salary", 600))), (" · 含 %s 津贴 +15%%" % exec_code) if is_exec else ""]},
			{"label": "忠诚 · 情绪", "value": "忠%d · %s" % [loy, String(mi_d.get("label", "平稳"))], "color": ThemeFactory.COL_RED_DARK if (loy < LOW_LOYALTY_THRESHOLD or int(mi_d.get("mood", 78)) < 42) else (mi_d.get("color", ThemeFactory.COL_GREEN_DARK) as Color)},
			{"label": "年龄 · 工龄", "value": "%d岁 · %s" % [age_v, tenure_s], "sub": ("预计%d年后退休" % maxi(1, 62 - age_v)) if age_v >= 55 else "", "color": ThemeFactory.COL_AMBER_HOVER if age_v >= 60 else ThemeFactory.COL_TEXT_SUB},
		], false))
		_render_hired_actions(right_vbox, state, m, tid, is_leg, exec_role, on_notify, on_open_chat)
	elif not has_poach_bar:
		right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "签约入职费", "value": base_sal_s, "sub": "1倍月薪直招", "color": ThemeFactory.COL_TEXT},
			{"label": "初始忠诚", "value": "%d" % loy, "sub": "高忠诚骨干" if loy >= 80 else "常规水平", "color": ThemeFactory.COL_GREEN_DARK if loy >= 80 else ThemeFactory.COL_GOLD_DARK},
			{"label": "建议部门", "value": String(_DEPT_LABELS.get(dept_key, "研发部")), "sub": String(TalentSim.ROOM_LABELS.get(dept_key, "研发室")), "color": ThemeFactory.COL_AGENCY_DARK},
		], false))
		_render_candidate_hire_actions(right_vbox, state, data, tid, is_gen, is_free, dept_key, base_sal, on_notify, on_guide_pulse)
	else:
		var poach_fee: int = int(m.get("poach_fee", 4800))
		var pw_m: int = int(m.get("poach_willingness", 0))
		var min_r: int = int(m.get("min_rep", 0))
		var rep_locked: bool = state.reputation < min_r
		right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "原厂月薪", "value": base_sal_s, "sub": "基础违约 %s" % ThemeFactory.fmt_compact_money(poach_fee), "color": ThemeFactory.COL_TEXT},
			{"label": "跳槽动心", "value": "%d%%" % pw_m, "sub": "可递签约书" if pw_m >= TalentSim.POACH_OFFER_MIN_WILLINGNESS else "需≥50%递约", "color": ThemeFactory.COL_GREEN_DARK if pw_m >= TalentSim.POACH_OFFER_MIN_WILLINGNESS else ThemeFactory.COL_AMBER_HOVER},
			{"label": "声望门槛", "value": "%d / %d" % [state.reputation, min_r], "sub": "已解锁" if not rep_locked else "声望不足", "color": ThemeFactory.COL_GREEN_DARK if not rep_locked else ThemeFactory.COL_RED_DARK},
		], false))
		_render_poach_actions(right_vbox, state, m, tid, poach_fee, min_r, rep_locked, on_open_poach)


static func _render_hired_actions(
	right_vbox: VBoxContainer, state: GameState, m: Dictionary, tid: int,
	is_leg: bool, exec_role: String, on_notify: Callable, on_open_chat: Callable
) -> void:
	var row1: HFlowContainer = _make_action_flow(_make_action_section(right_vbox, "激励培养", ThemeFactory.COL_PRIMARY))
	var raised_now: bool = int(m.get("last_raise_turn", -99)) == state.turn_index
	var need_r_btn: bool = bool(TalentSim.staff_mood_info(state, m).get("needs_raise", false))
	var raise_preview := TalentSim.salary_raise_preview(state, m, 0.2)
	var raise_label := ("★ 批准加薪" if need_r_btn else "加薪稳忠") + " +%s/月" % ThemeFactory.fmt_money(raise_preview.delta)
	var b_r := _make_btn("已调薪" if raised_now else raise_label, 30.0, "底薪上调 20%%，至少增加 ¥100，调至 %s/月。按钮金额含津贴。忠诚 +14、情绪 +24。" % ThemeFactory.fmt_money(raise_preview.target))
	b_r.disabled = raised_now
	ThemeFactory.style_role_button(b_r, "gold" if (need_r_btn and not raised_now) else "positive", 8)
	b_r.pressed.connect(func() -> void: on_notify.call(TalentSim.raise_salary(state, tid, 0.2)))
	row1.add_child(b_r)

	var b_chat: Button = _make_btn("交谈 / 攻坚", 30.0)
	ThemeFactory.style_role_button(b_chat, "secondary", 8)
	b_chat.pressed.connect(func() -> void: on_open_chat.call(tid))
	row1.add_child(b_chat)

	var esop_rem: int = maxi(0, int(m.get("esop_until_turn", -1)) - state.turn_index)
	var esop_cost: int = maxi(2000, int(m.get("monthly_salary", 600)) * 3)
	var b_esop: Button = _make_btn("期权锁定中 (%d月)" % esop_rem if esop_rem > 0 else "期权激励 (%s)" % ThemeFactory.fmt_compact_money(esop_cost), 30.0)
	if esop_rem > 0:
		b_esop.disabled = true
		ThemeFactory.style_ghost_button(b_esop, ThemeFactory.COL_GREEN_DARK, 8)
	else:
		b_esop.tooltip_text = "授予核心骨干期权激励（支出 %s）：忠诚 +20、默契 +15，12 个月免受自然忠诚衰减" % ThemeFactory.fmt_compact_money(esop_cost)
		ThemeFactory.style_ghost_button(b_esop, ThemeFactory.COL_PRIMARY, 8)
		UiWidgets.apply_affordability(b_esop, state.cash, esop_cost)
		b_esop.pressed.connect(func() -> void: on_notify.call(TalentSim.grant_equity_incentive(state, tid), "fanfare"))
	row1.add_child(b_esop)

	var cur_room: String = _staff_dept(m)
	var row2: HFlowContainer = _make_action_flow(_make_action_section(right_vbox, "岗位调配（当前：%s）" % String(TalentSim.ROOM_LABELS.get(cur_room, "研发实验室")), ThemeFactory.COL_AGENCY))
	if int(m.get("last_reassign_turn", -99)) == state.turn_index:
		var b_m: Button = _make_btn("本月已调岗", 28.0)
		b_m.disabled = true
		ThemeFactory.style_ghost_button(b_m, ThemeFactory.COL_MUTED, 8)
		row2.add_child(b_m)
	else:
		for rk_s in ["lab", "sales", "mgmt"]:
			if rk_s == cur_room:
				continue
			var b_m: Button = _make_btn("调" + ("研发" if rk_s == "lab" else ("销售" if rk_s == "sales" else "管理")), 28.0, "调往" + String(TalentSim.ROOM_LABELS.get(rk_s, rk_s)))
			ThemeFactory.style_role_button(b_m, "secondary", 8)
			b_m.pressed.connect((func(target_rk: String) -> void: on_notify.call(TalentSim.reassign_room(state, tid, target_rk))).bind(rk_s))
			row2.add_child(b_m)

	if is_leg:
		var row3: HFlowContainer = _make_action_flow(_make_action_section(right_vbox, "高管内阁任免（仅传奇名将 · 津贴 +15%）", ThemeFactory.COL_GOLD))
		for rk_ex_v in TalentSim.EXECUTIVE_ORDER:
			var rk_ex: String = String(rk_ex_v)
			var ecode: String = String((TalentSim.EXECUTIVE_DEFS.get(rk_ex, {}) as Dictionary).get("code", rk_ex.to_upper()))
			if exec_role == rk_ex:
				var b_ex: Button = _make_btn("卸任%s" % ecode, 30.0, "卸任 %s 席位（忠诚 -6，月薪立即恢复原额）" % ecode)
				ThemeFactory.style_role_button(b_ex, "gold", 8)
				b_ex.pressed.connect((func(role_s: String) -> void: on_notify.call(TalentSim.dismiss_executive(state, role_s), "click")).bind(rk_ex))
				row3.add_child(b_ex)
			else:
				var fit_e: Dictionary = TalentSim.executive_fit_info(m, rk_ex)
				var is_fit_e: bool = bool(fit_e.get("matched", false))
				var occ: Dictionary = TalentSim.executive_member(state, rk_ex)
				var occ_hint: String = ("\n将顶替现任 %s（对方忠诚 -6）" % String(occ.get("name", ""))) if not occ.is_empty() else ""
				var b_ex2: Button = _make_btn(("★ 任%s" % ecode) if is_fit_e else ("任%s" % ecode), 30.0, "任命为 %s（%s）\n%s\n在任月薪 +15%%，首次/移任忠诚 +12%%%s" % [ecode, String(fit_e.get("label", "")), String(fit_e.get("effect_summary", "")), occ_hint])
				if is_fit_e:
					ThemeFactory.style_ghost_button(b_ex2, ThemeFactory.COL_GOLD_DARK, 8)
				else:
					ThemeFactory.style_role_button(b_ex2, "secondary", 8)
				b_ex2.pressed.connect((func(t_id: int, role_s: String) -> void: on_notify.call(TalentSim.appoint_executive(state, t_id, role_s), "fanfare")).bind(tid, rk_ex))
				row3.add_child(b_ex2)

	InteractionPanel.append_mentor_section(right_vbox, state, m, tid, on_notify); V37DomesticWidgets.render_expat_dispatch_section(right_vbox, state, m, tid, on_notify)
	var box4: PanelContainer = _make_action_section(right_vbox, "人员离职调整", ThemeFactory.COL_RED)
	var row4: HBoxContainer = _hbox(10, box4.get_child(0) as VBoxContainer)
	row4.add_child(_fit_label(UiWidgets.make_label("解除雇佣关系（需二次确认防误触）", 12, ThemeFactory.COL_MUTED)))
	row4.add_child(UiWidgets.make_confirm_action_button("解雇", "确认解雇?", func() -> void: narrow_detail_open = false; on_notify.call(TalentSim.fire_talent(state, tid), "warn"), "ghost_danger", 3.0, 30.0))


static func _render_candidate_hire_actions(
	right_vbox: VBoxContainer, state: GameState, data: DataLoader, tid: int,
	is_gen: bool, is_free: bool, dept_key: String, fee: int, on_notify: Callable, on_guide_pulse: Callable
) -> void:
	var seats_now: int = state.staff.size()
	var seats_cap: int = EstateSim.total_staff_capacity(state)
	var full_seats: bool = seats_now >= seats_cap
	var fee_tag: String = ThemeFactory.fmt_compact_money(fee)
	var verb_s: String = "招入" if (is_free or is_gen) else "挖入"
	var box: PanelContainer = _make_action_section(right_vbox, "直接签约入职（当前工位 %d/%d）" % [seats_now, seats_cap], ThemeFactory.COL_AGENCY)
	if full_seats:
		(box.get_child(0) as VBoxContainer).add_child(_fit_label(UiWidgets.make_label("办公工位已满（%d/%d），请先前往地产中心扩建写字楼" % [seats_now, seats_cap], 12, ThemeFactory.COL_RED_DARK, true), true))
	var row: HFlowContainer = _make_action_flow(box)
	for rm_raw in [["lab", "研发", ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, true], ["sales", "销售", ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN, false], ["mgmt", "管理", ThemeFactory.COL_PURPLE, ThemeFactory.COL_AGENCY_HOVER, false]]:
		var rm_v: Array = rm_raw as Array
		var rk: String = String(rm_v[0])
		var tip_s: String = ("办公工位已满（%d/%d），请先扩建写字楼" % [seats_now, seats_cap]) if full_seats else ("%s至%s（支付 1 倍月薪 %s）" % [verb_s, String(TalentSim.ROOM_LABELS.get(rk, rk)), fee_tag])
		var b: Button = _make_btn("%s%s %s" % [verb_s, String(rm_v[1]), fee_tag], 34.0, tip_s)
		if rk == dept_key or (rk == "lab" and not is_free):
			ThemeFactory.style_accent_button(b, rm_v[2] as Color, rm_v[3] as Color)
		else:
			ThemeFactory.style_role_button(b, "secondary", 8)
		UiWidgets.apply_affordability(b, state.cash, fee, full_seats)
		b.pressed.connect((func(target_rk: String) -> void: narrow_detail_open = false; on_notify.call(NpcEventSim.hire_generic_candidate(state, tid, target_rk) if is_gen else TalentSim.hire_talent(state, data, tid, target_rk), "unlock")).bind(rk))
		if bool(rm_v[4]):
			on_guide_pulse.call(b, "hire_lab")
		row.add_child(b)


static func _render_poach_actions(
	right_vbox: VBoxContainer, state: GameState, m: Dictionary, tid: int,
	fee: int, min_r: int, rep_locked: bool, on_open_poach: Callable
) -> void:
	var quote: String = String(TalentSim.get_poach_state_for_dict(state, m).get("dialogue", ""))
	if not quote.is_empty():
		var q_box: PanelContainer = _make_bay_panel(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 12, 8)
		right_vbox.add_child(q_box)
		q_box.add_child(_fit_label(UiWidgets.make_label("人物表态：" + quote, 12, ThemeFactory.COL_TEXT, false), true))

	var inner: VBoxContainer = _make_action_section(right_vbox, "密约挖角档案", ThemeFactory.COL_GOLD).get_child(0) as VBoxContainer
	if rep_locked:
		var lbox: PanelContainer = _make_bay_panel(ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_BORDER, 10, 8); inner.add_child(lbox)
		var lvb: VBoxContainer = VBoxContainer.new(); lvb.add_theme_constant_override("separation", 5); lbox.add_child(lvb)
		lvb.add_child(_fit_label(UiWidgets.make_label("声望 %d / %d 解锁密约（还差 %d 点 · 亦可先用【猎头渗透】）" % [state.reputation, min_r, maxi(0, min_r - state.reputation)], 12, ThemeFactory.COL_TEXT_SUB, true), true))
		var rbar: ProgressBar = ProgressBar.new(); rbar.max_value = maxf(1.0, float(min_r)); rbar.value = float(state.reputation); rbar.show_percentage = false; rbar.custom_minimum_size.y = 7.0
		rbar.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, Color.TRANSPARENT, 4, 0, 0, 0)); rbar.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color.TRANSPARENT, 4, 0, 0, 0)); lvb.add_child(rbar)
		return

	var pw_b: int = int(m.get("poach_willingness", 0))
	var pcd_b: int = int(m.get("poach_cooldown_left", 0))
	var b_poach: Button = _make_btn("", 36.0)
	b_poach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if bool(m.get("employer_acquired", false)):
		b_poach.text = "并购直编签约（基础费 %s）→" % ThemeFactory.fmt_compact_money(fee)
		ThemeFactory.style_accent_button(b_poach, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
	elif pcd_b > 0:
		b_poach.text = "查看谈判档案（原厂严防 · 冷静期余 %d 月）→" % pcd_b
		ThemeFactory.style_ghost_button(b_poach, ThemeFactory.COL_RED_DARK, 8)
	elif pw_b >= TalentSim.POACH_OFFER_MIN_WILLINGNESS:
		b_poach.text = "发起签约谈判（动心 %d%% · 基础费 %s）→" % [pw_b, ThemeFactory.fmt_compact_money(fee)]
		ThemeFactory.style_accent_button(b_poach, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
	else:
		b_poach.text = ("继续攻心谈判（动心 %d%% · 50%%可递约）→" % pw_b) if pw_b > 0 else ("密约洽谈挖角（需多轮攻心 · 基础费 %s）→" % ThemeFactory.fmt_compact_money(fee))
		ThemeFactory.style_accent_button(b_poach, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
	b_poach.pressed.connect(func() -> void:
		if on_open_poach.is_valid():
			on_open_poach.call(tid)
	)
	inner.add_child(b_poach)


static func _build_team_manage_menu(state: GameState, low_loy: Array, on_notify: Callable) -> MenuButton:
	var mgmt_lvl: int = EstateSim.facility_level(state, "mgmt"); var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var tb_cost: int = NpcEventSim.team_building_cost(state); var items: Array = []
	if mgmt_lvl >= 3: items.append({"id": "upgrade_mgmt", "label": "行政设施 Lv.3 已满级", "disabled": true})
	else:
		var m_cost: int = EstateSim.facility_upgrade_cost(state, "mgmt", mgmt_lvl + 1)
		items.append({"id": "upgrade_mgmt", "label": "升级行政 Lv.%d (%s)" % [mgmt_lvl + 1, ThemeFactory.fmt_compact_money(m_cost)], "disabled": state.cash < m_cost})
	items.append({"id": "team_building", "label": "全员团建 (%s · 情绪+18 忠+10 默契+%d)" % [ThemeFactory.fmt_compact_money(tb_cost), 8 + int(fac_b.get("affection_bonus", 0))], "disabled": state.staff.is_empty() or state.cash < tb_cost})
	items.append({"separator": true, "label": "军心与薪酬"})
	var up_sum: Dictionary = TalentSim.underpaid_staff_summary(state)
	var raise_label := "%d 人希望加薪 · 按行情调薪 +%s/月" % [up_sum.count, ThemeFactory.fmt_money(up_sum.add_payroll)] if up_sum.count > 0 else "本月暂无待处理的加薪诉求"
	items.append({"id": "raise_market", "label": raise_label, "disabled": up_sum.count == 0})
	items.append({"id": "toggle_quiet", "label": "常规访客免打扰：已开启" if state.quiet_visitors else "常规访客免打扰：已关闭", "disabled": false})
	if state.auto_ops_mode == 3:
		items.append({"id": "toggle_staffing", "label": "退休离职自动补员 · 开" if state.auto_staffing_active() else "退休离职自动补员 · 关"})
	var preview := TalentSim.stabilization_preview(state, low_loy)
	items.append({"id": "stabilize_low", "label": "一键加薪稳忠（%d人 · 含津贴 +%s/月）" % [preview.count, ThemeFactory.fmt_money(preview.delta)] if preview.count > 0 else "暂无需要调薪稳忠的员工", "disabled": preview.count == 0})
	var mb: MenuButton = UiWidgets.make_batch_menu_button("团队管理 ▾", items, func(pick_id: String) -> void:
		match pick_id:
			"toggle_staffing":
				state.set_auto_staffing(not state.auto_staffing_enabled)
				on_notify.call({"ok": true, "msg": "全权托管时按原部门补员，预留至少一个半月固定开支。" if state.auto_staffing_enabled else "已关闭自动补员并取消待招岗位，其他托管保持不变。"}, "click")
			"upgrade_mgmt": on_notify.call(EstateSim.upgrade_office_facility(state, "mgmt"), "unlock")
			"team_building": on_notify.call(NpcEventSim.team_building_all(state), "fanfare")
			"raise_market": on_notify.call(TalentSim.raise_underpaid_to_market(state), "cash")
			"toggle_quiet":
				state.quiet_visitors = not state.quiet_visitors
				on_notify.call({"ok": true, "msg": "已开启【常规访客免打扰】：仅在核心员工挖角危机时弹窗提醒！" if state.quiet_visitors else "已关闭【常规访客免打扰】，恢复全部职场访客互动。"}, "click")
			"stabilize_low": on_notify.call(TalentSim.stabilize_low_loyalty_staff(state, 60, 0.12), "cash")
	, ThemeFactory.COL_PRIMARY, "TalentManageMenu")
	UiWidgets.attach_hud_badge_dot(mb, ThemeFactory.COL_RED).visible = not low_loy.is_empty() or up_sum.count > 0
	return mb


static func _build_executive_cabinet(state: GameState, data: DataLoader, on_tab: Callable, on_notify: Callable, on_open: Callable) -> PanelContainer:
	var wrap: PanelContainer = _make_bay_panel(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_WARNING_BORDER, 10, 4)
	wrap.name = "ExecutiveCabinetBar"
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb: VBoxContainer = _vbox(3, wrap)

	var seated_cnt: int = 0
	for rk_v in TalentSim.EXECUTIVE_ORDER:
		if not TalentSim.executive_member(state, String(rk_v)).is_empty():
			seated_cnt += 1
	var hdr: HBoxContainer = _hbox(8, vb)
	hdr.add_child(UiWidgets.make_label("高管内阁 · CTO / COO / CFO", 13, ThemeFactory.COL_GOLD_DARK, true))
	hdr.add_child(_fit_label(UiWidgets.make_label("传奇出任 · 专长契合 100% / 跨界 60% · 津贴 +15%", 11, ThemeFactory.COL_TEXT_SUB)))
	hdr.add_child(UiWidgets.make_badge("已任 %d/3 席" % seated_cnt, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK))
	if on_open.is_valid():
		ExecBriefPanel.add_shortcut(hdr, state, data, on_open)

	var hired_legends: Array = []
	for sm_v in state.staff:
		if bool((sm_v as Dictionary).get("legendary", false)):
			hired_legends.append(sm_v)

	var grid: GridContainer = GridContainer.new()
	grid.resized.connect(func() -> void: grid.columns = 3 if grid.size.x >= 856.0 else 1)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)

	for rk_v2 in TalentSim.EXECUTIVE_ORDER:
		var rk: String = String(rk_v2)
		var def: Dictionary = TalentSim.EXECUTIVE_DEFS.get(rk, {}) as Dictionary
		var code: String = String(def.get("code", rk.to_upper()))
		var title_s: String = String(def.get("title", code))
		var full_desc: String = String(def.get("full_desc", ""))
		var fit_desc: String = String(def.get("fit_desc", ""))
		var holder: Dictionary = TalentSim.executive_member(state, rk)
		if not holder.is_empty():
			var scard: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_RAISED, false, 8, 4)
			scard.size_flags_vertical = Control.SIZE_EXPAND_FILL
			grid.add_child(scard)
			var svb: VBoxContainer = _vbox(2, scard)
			var top_h: HBoxContainer = _hbox(6, svb)
			top_h.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(holder), 32, ThemeFactory.COL_GOLD, 7))
			var nv: VBoxContainer = _vbox(1, top_h)
			nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var nh: HBoxContainer = _hbox(5, nv)
			nh.add_child(UiWidgets.make_badge(code, ThemeFactory.COL_GOLD, Color.WHITE))
			nh.add_child(_fit_label(UiWidgets.make_label(String(holder.get("name", "")), 13, ThemeFactory.COL_TEXT, true)))
			nv.add_child(_fit_label(UiWidgets.make_label("%s · 津贴 +15%%" % title_s, 11, ThemeFactory.COL_GOLD_DARK, true)))
			var b_dis: Button = _make_btn("卸任", 24.0, "解除 %s 的 %s 职务（忠诚 -6，月薪恢复原额）" % [String(holder.get("name", "")), code])
			b_dis.custom_minimum_size.x = 48.0
			ThemeFactory.style_ghost_button(b_dis, ThemeFactory.COL_RED_DARK, 7)
			b_dis.pressed.connect((func(role_s: String) -> void: on_notify.call(TalentSim.dismiss_executive(state, role_s), "click")).bind(rk))
			top_h.add_child(b_dis)
			var fit: Dictionary = TalentSim.executive_fit_info(holder, rk)
			var matched: bool = bool(fit.get("matched", false))
			var fit_row: HBoxContainer = _hbox(6, svb)
			fit_row.add_child(UiWidgets.make_badge(String(fit.get("label", "专长契合 100%" if matched else "跨界暂代 60%")), ThemeFactory.COL_GREEN_SOFT if matched else ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GREEN_DARK if matched else ThemeFactory.COL_AMBER_HOVER))
			fit_row.add_child(_fit_label(UiWidgets.make_label(_short_exec_summary(rk, matched), 11, ThemeFactory.COL_TEXT_SUB), true, "%s\n%s\n适任条件：%s" % [String(fit.get("effect_summary", "")), full_desc, fit_desc]))
		else:
			var vcard: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD_LIGHT, ThemeFactory.COL_AMBER_SOFT)
			vcard.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 9, 1, 8, 4, 1))
			vcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vcard.size_flags_vertical = Control.SIZE_EXPAND_FILL
			grid.add_child(vcard)
			var vvb: VBoxContainer = _vbox(2, vcard)
			var vtop: HBoxContainer = _hbox(6, vvb)
			vtop.add_child(UiWidgets.make_badge(code, ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_GOLD_DARK))
			vtop.add_child(_fit_label(UiWidgets.make_label("%s · 空缺" % title_s, 12, ThemeFactory.COL_TEXT, true)))
			vvb.add_child(_fit_label(UiWidgets.make_label(_short_exec_summary(rk, true), 11, ThemeFactory.COL_TEXT_SUB), true, "%s\n适任条件：%s" % [full_desc, fit_desc]))
			var idle_cands: Array = []
			for lm_v in hired_legends:
				if TalentSim.executive_role_of(state, int((lm_v as Dictionary).get("id", -1))).is_empty():
					idle_cands.append(lm_v)
			idle_cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var fa: bool = bool(TalentSim.executive_fit_info(a, rk).get("matched", false))
				var fb: bool = bool(TalentSim.executive_fit_info(b, rk).get("matched", false))
				return fa if fa != fb else ((int(a.get("tech_skill", 0)) + int(a.get("biz_skill", 0))) > (int(b.get("tech_skill", 0)) + int(b.get("biz_skill", 0))))
			)
			var act_row: HFlowContainer = HFlowContainer.new()
			act_row.add_theme_constant_override("h_separation", 6)
			act_row.add_theme_constant_override("v_separation", 3)
			vvb.add_child(act_row)
			if hired_legends.is_empty():
				act_row.add_child(UiWidgets.make_label("尚无在职传奇名将", 11, ThemeFactory.COL_MUTED))
				var b_go_p: Button = _make_btn("去友商名将录挖角 →", 24.0)
				ThemeFactory.style_ghost_button(b_go_p, ThemeFactory.COL_GOLD_DARK, 7)
				b_go_p.pressed.connect(func() -> void: narrow_detail_open = false; _left_scroll_y = 0; on_tab.call(2))
				act_row.add_child(b_go_p)
			elif idle_cands.is_empty():
				act_row.add_child(_fit_label(UiWidgets.make_label("在职传奇均已入阁，可在右栏检视调任", 11, ThemeFactory.COL_MUTED)))
			else:
				for ci in range(mini(2, idle_cands.size())):
					var cand: Dictionary = idle_cands[ci] as Dictionary
					var cfit: Dictionary = TalentSim.executive_fit_info(cand, rk)
					var c_match: bool = bool(cfit.get("matched", false))
					var b_app: Button = _make_btn(("★ 任%s" % String(cand.get("name", ""))) if c_match else ("任%s (60%%)" % String(cand.get("name", ""))), 24.0, "任命 %s 为 %s（%s）\n%s" % [String(cand.get("name", "")), code, String(cfit.get("label", "")), String(cfit.get("effect_summary", ""))])
					if c_match: ThemeFactory.style_role_button(b_app, "gold", 7)
					else: ThemeFactory.style_ghost_button(b_app, ThemeFactory.COL_GOLD_DARK, 7)
					b_app.pressed.connect((func(t_id: int, role_s: String) -> void: on_notify.call(TalentSim.appoint_executive(state, t_id, role_s), "fanfare")).bind(int(cand.get("id", -1)), rk))
					act_row.add_child(b_app)
	return wrap


static func _build_left_controls(
	left_vbox: VBoxContainer, lead_ctrl: Control, sort_opts: Array, cur_sort: String, on_sort: Callable,
	pill_items: Array, cur_filter: String, pill_accent: Color, on_filter: Callable
) -> void:
	var top_bar: HBoxContainer = _hbox(6, left_vbox)
	top_bar.add_child(lead_ctrl)
	var opt: OptionButton = _make_sort_dropdown(sort_opts, cur_sort, on_sort)
	opt.size_flags_horizontal = Control.SIZE_SHRINK_END; lead_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(opt)
	var pill_bar: HFlowContainer = UiWidgets.make_filter_pill_bar(pill_items, cur_filter, on_filter, pill_accent, true)
	pill_bar.add_theme_constant_override("h_separation", 4)
	for pc_raw in pill_bar.get_children():
		if pc_raw is Button:
			for sb_k in ["normal", "hover", "pressed"]:
				var sb_f: StyleBoxFlat = (pc_raw as Button).get_theme_stylebox(sb_k) as StyleBoxFlat
				if sb_f != null:
					sb_f.content_margin_left = 7.0
					sb_f.content_margin_right = 7.0
	left_vbox.add_child(pill_bar)


static func _dept_filter_pills(total_n: int, cnts: Dictionary, all_acc: Color, extra_pill: Dictionary, extra_second: bool = false) -> Array:
	var out: Array = [{"id": "all", "label": "全部 (%d)" % total_n, "accent": all_acc}]
	if extra_second:
		out.append(extra_pill)
	out.append({"id": "lab", "label": "研发 (%d)" % int(cnts["lab"]), "accent": ThemeFactory.COL_PRIMARY})
	out.append({"id": "sales", "label": "销售 (%d)" % int(cnts["sales"]), "accent": ThemeFactory.COL_AGENCY})
	out.append({"id": "mgmt", "label": "管理 (%d)" % int(cnts["mgmt"]), "accent": ThemeFactory.COL_PURPLE})
	if not extra_second:
		out.append(extra_pill)
	return out


static func _short_exec_summary(rk: String, matched: bool) -> String:
	match rk:
		"cto": return "研发+%d%% · 品质+%d · 硬件-%d%%" % [10 if matched else 6, 3 if matched else 2, 4 if matched else 2]
		"coo": return "销量+%d%% · 分销+%d%% · 托管+%d" % [8 if matched else 5, 20 if matched else 12, 3 if matched else 2]
		"cfo": return "固支-%d%% · 授信+%d%% · 月息-%d%%" % [6 if matched else 4, 15 if matched else 9, 15 if matched else 9]
	return ""


static func _legend_defense_colors(def_l: String) -> Array:
	match def_l:
		"防守严密": return [ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK]
		"防线松动": return [ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK]
		"可公关接触": return [ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK]
	return [ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER]


static func _legend_defense_display(state: GameState, m: Dictionary) -> String:
	var def_l: String = String(m.get("employer_defense_label", "防守稳固"))
	if def_l == "防线松动" and int(m.get("poach_willingness", 0)) <= 0:
		var emp_i: Dictionary = TalentSim.poach_employer_info(state, m)
		var weak_cash: int = int(round(300000.0 * EstateSim.era_economy_mult(state.year)))
		var is_vuln: bool = bool(m.get("poach_discounted", false)) or int(m.get("loyalty", 75)) < LOW_LOYALTY_THRESHOLD or int(emp_i.get("emp_cash", 600000)) < weak_cash
		if not is_vuln:
			return "可公关接触" if state.reputation >= int(m.get("min_rep", 0)) else "防守稳固"
	return def_l


static func _legend_row_status(state: GameState, m: Dictionary) -> Array:
	var pw_v: int = int(m.get("poach_willingness", 0))
	var pcd_v: int = int(m.get("poach_cooldown_left", 0))
	if bool(m.get("employer_acquired", false)):
		return ["已并购", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK]
	if pcd_v > 0:
		return ["冷静%d月" % pcd_v, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK]
	if state.reputation < int(m.get("min_rep", 0)):
		return ["声望%d" % int(m.get("min_rep", 0)), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_MUTED]
	if pw_v >= TalentSim.POACH_OFFER_MIN_WILLINGNESS:
		return ["可递约", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK]
	if pw_v > 0:
		return ["动心%d%%" % pw_v, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER]
	var def_l: String = _legend_defense_display(state, m)
	var dcols: Array = _legend_defense_colors(def_l)
	return [def_l, dcols[0], dcols[1]]


static func _append_legend_badges(row: HFlowContainer, state: GameState, m: Dictionary, is_hired: bool, emp_nm: String) -> void:
	if not is_hired and bool(m.get("employer_acquired", false)):
		row.add_child(UiWidgets.make_badge("已并购可直编", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	elif not is_hired and bool(m.get("poach_discounted", false)):
		row.add_child(UiWidgets.make_badge("5折渗透", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	elif not is_hired and not emp_nm.is_empty():
		var def_l: String = _legend_defense_display(state, m)
		var dcols: Array = _legend_defense_colors(def_l)
		row.add_child(UiWidgets.make_badge(def_l, dcols[0], dcols[1]))
	else:
		row.add_child(UiWidgets.make_badge("传奇名将", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	if not is_hired and not bool(m.get("free_agent", true)) and not bool(m.get("is_generic", false)):
		var pw_t: int = int(m.get("poach_willingness", 0))
		var pa_t: int = int(m.get("poach_alertness", 0))
		var pcd_t: int = int(m.get("poach_cooldown_left", 0))
		if pcd_t > 0:
			row.add_child(UiWidgets.make_badge("冷静期%d月" % pcd_t, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		elif pa_t >= 45:
			row.add_child(UiWidgets.make_badge("警觉%d%%" % pa_t, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		elif pw_t >= TalentSim.POACH_OFFER_MIN_WILLINGNESS:
			row.add_child(UiWidgets.make_badge("可递约", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))


static func _make_bay_panel(bg: Color, border: Color, px: int, py: int) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(bg, border, px, py))
	return pc


static func _hbox(sep: int, parent: Node = null) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", sep)
	if parent != null:
		parent.add_child(hb)
	return hb


static func _vbox(sep: int, parent: Node = null) -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", sep)
	if parent != null:
		parent.add_child(vb)
	return vb


static func _make_empty_cta(title: String, hint: String, btn_text: String, on_click: Callable) -> PanelContainer:
	var pc: PanelContainer = UiWidgets.make_empty_state(title, hint)
	var vb: VBoxContainer = pc.get_child(0) as VBoxContainer
	if vb != null and not btn_text.is_empty() and on_click.is_valid():
		var b: Button = _make_btn(btn_text, 28.0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ThemeFactory.style_accent_button(b, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		b.pressed.connect(on_click)
		vb.add_child(b)
	return pc


static func _make_btn(text_s: String, min_h: float, tip: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text_s
	b.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(min_h))
	if not tip.is_empty():
		b.tooltip_text = tip
	return b


static func _make_action_section(parent: VBoxContainer, title: String, accent: Color) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 9, 1, 12, 6)
	sb.border_width_left = 3
	pc.add_theme_stylebox_override("panel", sb)
	var vb: VBoxContainer = _vbox(5, pc)
	vb.add_child(UiWidgets.make_label(title, 12, accent.darkened(0.12), true))
	parent.add_child(pc)
	return pc


static func _make_action_flow(section_box: PanelContainer) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	(section_box.get_child(0) as VBoxContainer).add_child(flow)
	return flow


static func _make_sort_dropdown(options: Array, cur_mode: String, on_pick: Callable) -> OptionButton:
	var opt: OptionButton = OptionButton.new()
	var sel_i: int = 0
	for i in range(options.size()):
		var od: Dictionary = options[i] as Dictionary
		opt.add_item(String(od.get("label", "")), i)
		if String(od.get("id", "")) == cur_mode:
			sel_i = i
	opt.select(sel_i); opt.custom_minimum_size = Vector2(136, ThemeFactory.eff_btn_height(28.0))
	opt.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	for ck in [["font_color", ThemeFactory.COL_TEXT], ["font_hover_color", ThemeFactory.COL_TEXT], ["font_pressed_color", ThemeFactory.COL_PRIMARY_HOVER]]:
		opt.add_theme_color_override(String((ck as Array)[0]), (ck as Array)[1] as Color)
	for sb_d in [["normal", ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER], ["hover", ThemeFactory.COL_SURFACE_HOVER, ThemeFactory.COL_PRIMARY], ["pressed", ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY_HOVER], ["disabled", ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_BORDER_LIGHT]]:
		var sa: Array = sb_d as Array
		opt.add_theme_stylebox_override(String(sa[0]), ThemeFactory.make_box(sa[1] as Color, sa[2] as Color, 7, 1, 10, 5))
	var pop: PopupMenu = opt.get_popup()
	pop.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	pop.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	pop.add_theme_color_override("font_hover_color", ThemeFactory.COL_PRIMARY_HOVER)
	pop.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER, 7, 1, 8, 6))
	pop.add_theme_stylebox_override("hover", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY, 7, 1, 8, 6))
	opt.item_selected.connect(func(idx: int) -> void: on_pick.call(String((options[clampi(idx, 0, options.size() - 1)] as Dictionary).get("id", "default"))))
	UiWidgets.attach_crisp_popup(opt, ThemeFactory.COL_PRIMARY)
	return opt


static func _register_list_nav(items: Array, tab_idx: int, left_scroll: ScrollContainer, on_tab: Callable) -> void:
	if items.is_empty():
		return
	UiWidgets.register_master_nav(func(delta: int) -> bool:
		var cur_id: int = selected_staff_id if tab_idx == 0 else (selected_mkt_id if tab_idx == 1 else selected_leg_id)
		var cur_i: int = _resolve_selected_index(items, cur_id)
		var nxt_i: int = clampi(cur_i + delta, 0, items.size() - 1)
		if nxt_i == cur_i:
			return false
		var nxt_id: int = int((items[nxt_i] as Dictionary).get("id", -1))
		if tab_idx == 0:
			selected_staff_id = nxt_id
		elif tab_idx == 1:
			selected_mkt_id = nxt_id
		else:
			selected_leg_id = nxt_id
		var cur_sy: int = left_scroll.scroll_vertical if left_scroll != null else _left_scroll_y
		var est_y: int = 96 + nxt_i * 62
		_left_scroll_y = maxi(0, est_y - 32) if est_y < cur_sy else ((est_y - 220) if est_y + 62 > cur_sy + 320 else cur_sy)
		on_tab.call(tab_idx)
		return true
	)


static func _count_depts(items: Array, is_hired: bool) -> Dictionary:
	var c: Dictionary = {"lab": 0, "sales": 0, "mgmt": 0}
	for it in items:
		var k: String = _staff_dept(it as Dictionary) if is_hired else _cand_dept(it as Dictionary)
		c[k] = int(c.get(k, 0)) + 1
	return c


static func _resolve_selected_index(items: Array, target_id: int) -> int:
	if items.is_empty():
		return -1
	for i in range(items.size()):
		if int((items[i] as Dictionary).get("id", -1)) == target_id:
			return i
	return 0


static func _staff_dept(m: Dictionary) -> String:
	var r: String = String(m.get("room", "lab"))
	return "lab" if r.is_empty() else r


static func _cand_dept(m: Dictionary) -> String:
	var r: String = TalentSim.default_room_for_role(String(m.get("role", "software")))
	return "lab" if r.is_empty() else r


static func _staff_combo(m: Dictionary) -> int:
	return int(m.get("tech_skill", 70)) + int(m.get("biz_skill", 70)) + int(m.get("loyalty", 75))


static func _staff_in_filter(m: Dictionary) -> bool:
	if dept_filter == "all":
		return true
	if dept_filter == "low_loyal":
		return int(m.get("loyalty", 75)) < LOW_LOYALTY_THRESHOLD
	return _staff_dept(m) == dept_filter


static func _sort_talents(list: Array, mode: String) -> void:
	if mode == "default":
		return
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		match mode:
			"loyalty_asc": return int(a.get("loyalty", 75)) < int(b.get("loyalty", 75))
			"will_desc": return int(a.get("poach_willingness", 0)) > int(b.get("poach_willingness", 0))
			"tech_desc": return int(a.get("tech_skill", 70)) > int(b.get("tech_skill", 70))
			"biz_desc": return int(a.get("biz_skill", 70)) > int(b.get("biz_skill", 70))
			"salary_desc": return int(a.get("monthly_salary", 600)) > int(b.get("monthly_salary", 600))
			"salary_asc": return int(a.get("monthly_salary", 600)) < int(b.get("monthly_salary", 600))
			"combo_desc": return _staff_combo(a) > _staff_combo(b)
		return false
	)


static func _dept_tag_colors(room_key: String) -> Array:
	match room_key:
		"sales": return [ThemeFactory.COL_AGENCY, Color.WHITE]
		"mgmt": return [ThemeFactory.COL_AMBER_HOVER, Color.WHITE]
	return [ThemeFactory.COL_PRIMARY, Color.WHITE]


static func _fit_label(lbl: Label, wrap_text: bool = false, tip: String = "") -> Label:
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wrap_text:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not tip.is_empty():
		lbl.tooltip_text = tip
	return lbl
