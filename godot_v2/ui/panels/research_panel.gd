class_name ResearchPanel
extends RefCounted

# 研发中心 · DOS 经典三档预算立项、项目主程与头号重点管控、自研图鉴与专利授权中心


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	selected_cat: int,
	focus_alloc: Array,
	name_draft: String,
	lead_id: int,
	retire_prev: bool,
	on_select_cat: Callable,
	on_adjust_focus: Callable,
	on_name_changed: Callable,
	on_select_lead: Callable,
	on_toggle_retire: Callable,
	on_notify: Callable,
	on_guide_pulse: Callable,
	on_clear_draft: Callable,
	on_set_focus: Callable = Callable(),
	rd_tab: int = 0,
	budget_tier: int = 1,
	on_tab: Callable = Callable(),
	on_select_budget: Callable = Callable(),
	on_upgrade_product: Callable = Callable(),
	rd_route: int = 1,
	on_select_route: Callable = Callable(),
	on_goto_hire: Callable = Callable(),
	on_goto_map: Callable = Callable()
) -> LineEdit:
	var lab: Dictionary = TalentSim.room_power(state, "lab")
	var labs: Array = EstateSim.sites_by_role(state, "lab")
	var max_rd: int = EstateSim.max_rd_projects(state)
	var lab_lvl: int = EstateSim.facility_level(state, "lab")
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var suite_sum_hdr: Dictionary = OperationsSim.active_product_suites(state)

	# 1. 顶部精简「研发工作室指令带」（护眼暖石游戏托盘 + 紧凑资源读数 + 3D 浮雕页签）
	var cmd_deck: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_GOLD, Color(0.45, 0.40, 0.32, 0.04), false, 11, 6)
	body.add_child(cmd_deck)
	var cmd_v: VBoxContainer = VBoxContainer.new()
	cmd_v.add_theme_constant_override("separation", 6)
	cmd_deck.add_child(cmd_v)

	var stat_strip: HBoxContainer = HBoxContainer.new()
	stat_strip.add_theme_constant_override("separation", 8)
	cmd_v.add_child(stat_strip)
	stat_strip.add_child(UiWidgets.make_icon_badge("research", 22))
	var lab_tag_txt: String = "%d座独立研发中心" % labs.size() if not labs.is_empty() else "总部初创研发间"
	var s_bay1: PanelContainer = PanelContainer.new()
	s_bay1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_bay1.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 10, 4))
	stat_strip.add_child(s_bay1)
	var s_hb: HBoxContainer = HBoxContainer.new()
	s_hb.add_theme_constant_override("separation", 10)
	s_bay1.add_child(s_hb)
	s_hb.add_child(UiWidgets.make_label(lab_tag_txt, 12, ThemeFactory.COL_GREEN_DARK if not labs.is_empty() else ThemeFactory.COL_TEXT, true))
	s_hb.add_child(UiWidgets.make_v_divider(Color(0.55, 0.50, 0.40, 0.32), 14))
	s_hb.add_child(UiWidgets.make_label("研发 %d人 · 均技 %.0f" % [int(lab["count"]), float(lab["avg_tech"])], 12, ThemeFactory.COL_TEXT, true))
	s_hb.add_child(UiWidgets.make_v_divider(Color(0.55, 0.50, 0.40, 0.32), 14))
	s_hb.add_child(UiWidgets.make_label("提速 +%d%%" % int(round(EstateSim.total_rd_bonus(state) * 100.0)), 12, ThemeFactory.COL_GREEN_DARK, true))
	s_hb.add_child(UiWidgets.make_v_divider(Color(0.55, 0.50, 0.40, 0.32), 14))
	s_hb.add_child(UiWidgets.make_label("在研 %d/%d · 专利 %d" % [state.active_projects.size(), max_rd, state.active_patent_royalties.size()], 12, ThemeFactory.COL_AMBER_HOVER, true))

	var b_fac: Button = Button.new()
	b_fac.custom_minimum_size = Vector2(166, 28)
	b_fac.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if lab_lvl >= 3:
		b_fac.text = "研发设施已满级 Lv.3"
		b_fac.disabled = true
		UiWidgets.style_console_key(b_fac, false, ThemeFactory.COL_GOLD, true)
	else:
		var next_lvl: int = lab_lvl + 1
		var fac_cost: int = EstateSim.facility_upgrade_cost(state, "lab", next_lvl)
		var lvl_defs: Array = (EstateSim.FACILITY_DEFS["lab"] as Dictionary)["levels"]
		var next_def: Dictionary = lvl_defs[next_lvl - 1]
		b_fac.text = "升级 Lv.%d「%s」(%s)" % [next_lvl, String(next_def.get("name", "设施")), ThemeFactory.fmt_compact_money(fac_cost)]
		b_fac.tooltip_text = "设施 Lv.%d/3（速+%d%% · 品+%d）· %s" % [
			lab_lvl, int(round(float(fac_b.get("rd_speed_bonus", 0.0)) * 100.0)), int(fac_b.get("rd_quality_bonus", 0)), String(next_def.get("desc", ""))
		]
		UiWidgets.style_console_key(b_fac, false, ThemeFactory.COL_AMBER, true)
		UiWidgets.apply_affordability(b_fac, state.cash, fac_cost)
		b_fac.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_office_facility(state, "lab"), "unlock"))
	stat_strip.add_child(b_fac)
	if on_goto_map.is_valid():
		var b_rd_map: Button = UiWidgets.make_icon_button("地图扩建研发 →", "estate", 0.0)
		b_rd_map.custom_minimum_size = Vector2(128, ThemeFactory.eff_btn_height(28.0))
		b_rd_map.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b_rd_map.tooltip_text = "前往中关村 3D 地图租入或购置独立研发中心，增加并行研发项目上限"
		UiWidgets.style_console_key(b_rd_map, false, ThemeFactory.COL_GOLD, true)
		b_rd_map.pressed.connect(func() -> void: on_goto_map.call("lab"))
		stat_strip.add_child(b_rd_map)

	var fhb: HBoxContainer = HBoxContainer.new()
	fhb.add_theme_constant_override("separation", 10)
	cmd_v.add_child(fhb)
	var rd_tab_items: Array = [
		{"id": 0, "label": "研发立项工坊 (%d/%d)" % [state.active_projects.size(), max_rd], "icon": "blueprint", "accent": ThemeFactory.COL_PRIMARY},
		{"id": 1, "label": "自研图鉴与专利 (%d款)" % state.own_products.size(), "icon": "trophy", "accent": ThemeFactory.COL_GOLD},
		{"id": 2, "label": "技术栈与生态 (%d/6·%d套)" % [state.rd_tech_platforms.size(), int(suite_sum_hdr.get("active_count", 0))], "icon": "research", "accent": ThemeFactory.COL_AGENCY},
	]
	var rd_tab_bar: PanelContainer = UiWidgets.make_segmented_tab_bar(rd_tab_items, rd_tab, func(sel_id: Variant) -> void:
		if on_tab.is_valid():
			on_tab.call(int(sel_id))
	, ThemeFactory.COL_PRIMARY)
	rd_tab_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fhb.add_child(rd_tab_bar)

	var fac_info_txt: String = "实验室 Lv.%d/3 · 速+%d%% · 品+%d" % [
		lab_lvl,
		int(round(float(fac_b.get("rd_speed_bonus", 0.0)) * 100.0)),
		int(fac_b.get("rd_quality_bonus", 0)),
	]
	var fl_info: Label = UiWidgets.make_label(fac_info_txt, 11, ThemeFactory.COL_TEXT_SUB, true)
	fl_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fl_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fhb.add_child(fl_info)

	if rd_tab == 1:
		_render_own_products_tab(body, state, data, on_tab, on_notify, on_upgrade_product)
		return null
	if rd_tab == 2:
		_render_tech_and_suites_tab(body, state, data, on_tab, on_notify)
		return null

	return ResearchSetupView.render(
		body,
		state,
		data,
		max_rd,
		selected_cat,
		focus_alloc,
		name_draft,
		lead_id,
		retire_prev,
		budget_tier,
		rd_route,
		on_select_cat,
		on_adjust_focus,
		on_name_changed,
		on_select_lead,
		on_toggle_retire,
		on_notify,
		on_guide_pulse,
		on_clear_draft,
		on_set_focus,
		on_select_budget,
		on_select_route,
		on_goto_hire,
		on_goto_map
	)


static func make_rd_mode_callbacks(avail_cats: Array, active_cids: Dictionary, selected_cat: int, lead_id: int, on_select_cat: Callable, on_select_lead: Callable) -> Dictionary:
	return {
		"to_active": func() -> void: ResearchSetupView.setup_mode = "active"; on_select_lead.call(lead_id),
		"to_new": func() -> void:
			ResearchSetupView.setup_mode = "new"
			ResearchSetupView.lead_page_index = 0
			var pick_cid: int = selected_cat
			if active_cids.has(pick_cid):
				for c_open in avail_cats:
					var c_id_i: int = int((c_open as Dictionary).get("id", -1))
					if not active_cids.has(c_id_i):
						pick_cid = c_id_i; break
			if pick_cid != selected_cat: on_select_cat.call(pick_cid)
			else: on_select_lead.call(-1),
	}


static func build_rd_slot_switcher(parent: VBoxContainer, state: GameState, max_rd: int, in_new: bool, lab_staff: Array, on_act: Callable, on_new: Callable) -> void:
	var active_n: int = state.active_projects.size()
	var free_n: int = maxi(0, max_rd - active_n)
	var bar: PanelContainer = PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 10, 5))
	parent.add_child(bar)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	bar.add_child(hb)
	var b_act: Button = Button.new()
	b_act.name = "RdSlotActiveBtn"
	b_act.text = ("← 返回在研管控 (%d/%d)" % [active_n, max_rd]) if in_new else ("● 在研项目管控 (%d/%d)" % [active_n, max_rd])
	b_act.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
	UiWidgets.style_console_key(b_act, not in_new, ThemeFactory.COL_PRIMARY, true)
	b_act.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	if in_new and on_act.is_valid(): b_act.pressed.connect(on_act)
	hb.add_child(b_act)
	if free_n > 0:
		var b_new: Button = Button.new()
		b_new.name = "RdSlotNewBtn"
		b_new.text = ("● 正在安排第 %d 个项目 (槽位 %d/%d)" % [active_n + 1, active_n + 1, max_rd]) if in_new else ("+ 安排第 %d 个新项目 (空闲 %d 槽)" % [active_n + 1, free_n])
		b_new.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
		if in_new: UiWidgets.style_console_key(b_new, true, ThemeFactory.COL_GOLD, true)
		else:
			ThemeFactory.style_role_button(b_new, "positive", 7); UiWidgets.attach_button_juice(b_new)
			if on_new.is_valid(): b_new.pressed.connect(on_new)
		b_new.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		hb.add_child(b_new)
	else:
		hb.add_child(UiWidgets.make_badge("并行槽已满 %d/%d" % [active_n, max_rd], ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	var info_s: String = "有 %d 条空闲并行研发线 · 点击绿色按钮立项新项目" % free_n if (not in_new and free_n > 0) else ("多线并行中 · 可设 1 项为「★重点」提速 +20%" if (not in_new and active_n >= 2) else "租建独立研发中心可扩充至 2–4 条并行研发线")
	if in_new:
		var run_p: PackedStringArray = PackedStringArray()
		for ap_raw in state.active_projects:
			var ap_d: Dictionary = ap_raw as Dictionary
			var l_m: Dictionary = find_staff_in_list(lab_staff, int(ap_d.get("lead_talent_id", -1)))
			run_p.append("%s(%s)" % [String(ap_d.get("name", "项目")), String(l_m.get("name", "未指派")) if not l_m.is_empty() else "未指派"])
		info_s = "在研：%s · 建议错开主程与赛道" % "、".join(run_p)
	var info_l: Label = UiWidgets.make_label(info_s, 11, ThemeFactory.COL_TEXT_SUB)
	info_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; info_l.clip_text = true
	info_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; info_l.tooltip_text = info_s
	hb.add_child(info_l)


static func build_rd_active_footer(body: VBoxContainer, state: GameState, max_rd: int, no_staff: bool, on_new: Callable, on_hire: Callable, on_map: Callable) -> void:
	var active_n: int = state.active_projects.size()
	var free_n: int = maxi(0, max_rd - active_n)
	var frow: HBoxContainer = HBoxContainer.new()
	frow.name = "RDLaunchAction"; frow.add_theme_constant_override("separation", 10)
	body.add_child(frow)
	var msg_s: String = "尚无研发工程师，请先招募研发人员以推进项目。" if no_staff else ("还有 %d 条空闲并行研发线：可随时开启第 %d 个项目并错开主程与赛道。" % [free_n, active_n + 1] if free_n > 0 else ("已达满编 %d 条并行研发线：可切换重点项目、追加经费或调整节奏。" % max_rd if max_rd >= 4 else "并行槽位已满（%d/%d）：前往地图租建研发中心解锁第 %d 条并行线。" % [active_n, max_rd, max_rd + 1]))
	var hint_l: Label = UiWidgets.make_label(msg_s, 12, ThemeFactory.COL_TEXT_SUB)
	hint_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hint_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_l.clip_text = true; hint_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; hint_l.tooltip_text = msg_s
	frow.add_child(hint_l)
	var cta: Button = UiWidgets.make_icon_button("先去招募研发工程师 →" if no_staff else ("+ 安排第 %d 个新项目 →" % (active_n + 1) if free_n > 0 else ("并行研发线已满编 (%d/4)" % max_rd if max_rd >= 4 else "并行槽已满 (%d/%d) · 地图扩建研发 →" % [active_n, max_rd])), "research" if (no_staff or free_n > 0) else "estate", 232)
	cta.name = "RdFooterCtaBtn"
	if no_staff and on_hire.is_valid(): ThemeFactory.style_role_button(cta, "gold", 6); cta.pressed.connect(on_hire)
	elif free_n > 0 and on_new.is_valid(): ThemeFactory.style_role_button(cta, "positive", 6); UiWidgets.attach_button_juice(cta); cta.pressed.connect(on_new)
	elif max_rd < 4 and on_map.is_valid(): ThemeFactory.style_role_button(cta, "gold", 6); cta.pressed.connect(func() -> void: on_map.call("lab"))
	else: ThemeFactory.style_role_button(cta, "secondary", 6); cta.disabled = true; ThemeFactory.apply_disabled_state(cta)
	frow.add_child(cta)


static func _render_own_products_tab(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_upgrade_product: Callable
) -> void:
	var monthly_roy_sum: int = 0
	for roy in state.active_patent_royalties:
		monthly_roy_sum += int(roy.get("monthly_fee", 0))

	var sum_bar: PanelContainer = PanelContainer.new()
	sum_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 10, 1, 12, 7))
	body.add_child(sum_bar)
	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 4)
	sum_bar.add_child(sv)
	var total_launched_cnt: int = maxi(state.total_own_products_launched, state.own_products.size())
	var retired_cnt: int = maxi(0, total_launched_cnt - state.own_products.size())
	var hist_sum_s: String = "历史累计发布 %d 款（已退役 %d 款）" % [total_launched_cnt, retired_cnt] if retired_cnt > 0 else "历史累计发布 %d 款" % total_launched_cnt
	sv.add_child(UiWidgets.make_label("自研产品族谱总览：在售 %d 款 · %s · 生效专利授权 %d 份（月收版税 %s）" % [
		state.own_products.size(),
		hist_sum_s,
		state.active_patent_royalties.size(),
		ThemeFactory.fmt_compact_money(monthly_roy_sum),
	], 12, ThemeFactory.COL_TEXT, true))
	if not state.active_patent_royalties.is_empty():
		var roy_parts: Array = []
		for r in state.active_patent_royalties:
			roy_parts.append("《%s》→ %s（%s/月·剩%d月）" % [
				String(r.get("product_name", "")),
				String(r.get("rival_name", "")),
				ThemeFactory.fmt_compact_money(int(r.get("monthly_fee", 0))),
				int(r.get("months_left", 0)),
			])
		var rlbl: Label = UiWidgets.make_label("持续收税合约：" + "  ·  ".join(roy_parts), 11, ThemeFactory.COL_GREEN_DARK)
		rlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv.add_child(rlbl)

	if state.own_products.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_SOFT)
		body.add_child(empty_c)
		var ev: VBoxContainer = VBoxContainer.new()
		ev.add_theme_constant_override("separation", 8)
		empty_c.add_child(ev)
		ev.add_child(UiWidgets.make_label("尚未推出自研产品", 15, ThemeFactory.COL_TEXT, true))
		var rd_empty_l: Label = UiWidgets.make_label("前往【研发立项工坊】打造公司第一款自主知识产权产品！评分 ≥ 72 分即可向友商对外授权核心专利赚取 12 个月躺赢版税，并支持精装典藏改版与 V2/V3 换代升级。", 12, ThemeFactory.COL_TEXT_SUB)
		rd_empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ev.add_child(rd_empty_l)
		var b_go: Button = Button.new()
		b_go.text = "前往研发立项工坊 →"
		ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		if on_tab.is_valid():
			b_go.pressed.connect(func() -> void: on_tab.call(0))
		ev.add_child(b_go)
		return

	var vp_w_rd1: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w_rd1, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	for op in state.own_products:
		var oid: int = int(op["id"])
		var ver: int = int(op.get("version", 1))
		var score: int = int(op.get("weighted_score", 65))
		var is_hw: bool = String(op.get("kind", "software")) == "hardware"
		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD if score >= 85 else ThemeFactory.COL_GREEN, ThemeFactory.COL_SURFACE)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		vb.add_child(top)
		top.add_child(UiWidgets.make_product_thumb(int(op.get("category_id", 0)), 44, ThemeFactory.COL_GREEN_SOFT))
		var tv: VBoxContainer = VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 2)
		top.add_child(tv)
		var name_h: HBoxContainer = HBoxContainer.new()
		name_h.add_theme_constant_override("separation", 6)
		tv.add_child(name_h)
		var nl: Label = UiWidgets.make_label(String(op["name"]), 14, ThemeFactory.COL_TEXT, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_h.add_child(nl)
		var ci_rd: Dictionary = OperationsSim.own_product_competitiveness(state, data, op)
		var ci_rt: String = String(ci_rd.get("tier", "even"))
		name_h.add_child(UiWidgets.make_badge("V%d.0" % ver, ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		name_h.add_child(UiWidgets.make_badge("%d分" % score, ThemeFactory.COL_AMBER_SOFT if score >= 85 else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_AMBER_HOVER if score >= 85 else ThemeFactory.COL_GREEN_DARK))
		var ci_rb: Control = UiWidgets.make_badge(
			"%s %d" % [String(ci_rd["label"]), int(ci_rd["index"])],
			ThemeFactory.COL_AMBER_SOFT if ci_rt == "leader" else (ThemeFactory.COL_GREEN_SOFT if ci_rt == "strong" else (ThemeFactory.COL_RED_SOFT if ci_rt == "under_pressure" else ThemeFactory.COL_SURFACE_ALT)),
			ThemeFactory.COL_RED_DARK if ci_rt == "leader" else (ThemeFactory.COL_GREEN_DARK if ci_rt == "strong" else (ThemeFactory.COL_RED_DARK if ci_rt == "under_pressure" else ThemeFactory.COL_TEXT_SUB))
		)
		ci_rb.tooltip_text = "综合竞争力 %d/100（产品力 %d · 性价比 %d · 品牌渠道 %d）\n%s" % [
			int(ci_rd["index"]), int(ci_rd["prod_idx"]), int(ci_rd["value_idx"]), int(ci_rd["brand_idx"]), String(ci_rd["advice"])
		]
		name_h.add_child(ci_rb)

		var m_rating: String = String(op.get("media_rating", "★★★★ 精品力作" if score >= 72 else "★★★ 实用之选"))
		var max_life: int = OperationsSim.product_max_life(op, state.year)
		var lead_s: String = String(op.get("lead_name", ""))
		var sub_meta: String = "%s · %s · 服役 %d/%d月%s" % [
			m_rating,
			"硬件自研" if is_hw else "软件自研",
			int(op.get("age_months", 0)),
			max_life,
			(" · 主程:%s" % lead_s) if not lead_s.is_empty() else "",
		]
		tv.add_child(UiWidgets.make_label(sub_meta, 11, ThemeFactory.COL_AMBER_HOVER if score >= 82 else ThemeFactory.COL_TEXT_SUB, score >= 82))

		var dim_names: Array = op.get("dim_names", ["性能", "易用", "稳定"])
		var dim_scores: Array = op.get("dim_scores", [score, score, score])
		var drow: HFlowContainer = HFlowContainer.new()
		drow.add_theme_constant_override("h_separation", 6)
		drow.add_theme_constant_override("v_separation", 4)
		vb.add_child(drow)
		for di in range(mini(dim_names.size(), dim_scores.size())):
			drow.add_child(UiWidgets.make_badge("%s %d" % [String(dim_names[di]), int(dim_scores[di])], ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
		if bool(op.get("packaging_upgraded", false)):
			drow.add_child(UiWidgets.make_badge("精装典藏版", ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))
		if bool(op.get("sp_patched", false)):
			drow.add_child(UiWidgets.make_badge(OperationsSim.maintenance_patch_label(state, op), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		var r_nm_p: String = String(op.get("rd_route_name", ""))
		if not r_nm_p.is_empty() and r_nm_p != "均衡旗舰":
			drow.add_child(UiWidgets.make_badge(r_nm_p, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		var prot_drag_rd: Dictionary = OperationsSim.product_piracy_and_defect_drag(state, op)
		var prot_lv_rd: int = clampi(int(op.get("protection_level", 0)), 0, 2)
		var has_drag_rd: bool = float(prot_drag_rd.get("piracy_pct", 0.0)) >= 0.03 or float(prot_drag_rd.get("defect_pct", 0.0)) >= 0.02
		drow.add_child(UiWidgets.make_badge(
			"%s Lv.%d" % [String(prot_drag_rd.get("prot_name", "基础防护")), prot_lv_rd],
			ThemeFactory.COL_RED_SOFT if has_drag_rd else (ThemeFactory.COL_GREEN_SOFT if prot_lv_rd >= 1 else ThemeFactory.COL_SURFACE_ALT),
			ThemeFactory.COL_RED_DARK if has_drag_rd else (ThemeFactory.COL_GREEN_DARK if prot_lv_rd >= 1 else ThemeFactory.COL_TEXT_SUB)
		))
		var op_bugs_rd: int = int(op.get("bug_risk", 0))
		if op_bugs_rd >= 14:
			drow.add_child(UiWidgets.make_badge("隐患 %d%%" % op_bugs_rd, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))

		var review_txt: String = String(op.get("media_review", "中关村渠道评测：产品表现稳健，已具备规模化推广价值。"))
		var r_quote: Label = UiWidgets.make_label(review_txt, 11, ThemeFactory.COL_MUTED)
		r_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(r_quote)
		var rd_adv: Label = UiWidgets.make_label("竞争诊断：%s" % String(ci_rd["advice"]), 11, ThemeFactory.COL_RED_DARK if ci_rt == "under_pressure" else (ThemeFactory.COL_AMBER_HOVER if ci_rt == "leader" else ThemeFactory.COL_TEXT_SUB), ci_rt == "leader" or ci_rt == "under_pressure")
		rd_adv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(rd_adv)

		var stat_line: Label = UiWidgets.make_label("累计销量 %d 套 · 销售营收 %s · 专利创收 %s" % [
			int(op.get("total_sold", 0)),
			ThemeFactory.fmt_compact_money(int(op.get("total_revenue", 0))),
			ThemeFactory.fmt_compact_money(int(op.get("patent_income_total", 0))),
		], 11, ThemeFactory.COL_TEXT_SUB, true)
		stat_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(stat_line)

		var act_r: HFlowContainer = HFlowContainer.new()
		act_r.add_theme_constant_override("h_separation", 6)
		act_r.add_theme_constant_override("v_separation", 5)
		vb.add_child(act_r)

		var b_upg: Button = Button.new()
		b_upg.text = "迭代 V%d →" % (ver + 1)
		b_upg.tooltip_text = "一键立项下一代版本（自动继承前代底蕴、预填新版本号并勾选老品退役换代）"
		b_upg.custom_minimum_size = Vector2(0, 28)
		ThemeFactory.style_accent_button(b_upg, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 7)
		var op_cap: Dictionary = op
		if on_upgrade_product.is_valid():
			b_upg.pressed.connect(func() -> void: on_upgrade_product.call(op_cap))
		act_r.add_child(b_upg)

		var offer: Dictionary = OperationsSim.estimate_patent_license_offer(state, data, op)
		var can_lic: bool = bool(offer.get("can_license", false))
		var lic_cnt: int = int(offer.get("licensed_count", 0))
		var b_pat: Button = Button.new()
		b_pat.custom_minimum_size = Vector2(0, 28)
		if lic_cnt >= 2:
			b_pat.text = "专利已授满 (2/2)"
			b_pat.disabled = true
			ThemeFactory.style_ghost_button(b_pat, ThemeFactory.COL_MUTED, 7)
		elif score < 72:
			b_pat.text = "专利授权 (需≥72分)"
			b_pat.disabled = true
			ThemeFactory.style_ghost_button(b_pat, ThemeFactory.COL_MUTED, 7)
		elif not can_lic:
			b_pat.text = "专利授权冷却中"
			b_pat.disabled = true
			ThemeFactory.style_ghost_button(b_pat, ThemeFactory.COL_MUTED, 7)
		else:
			b_pat.text = "专利授权 (%d/2 · 收%s)" % [lic_cnt, ThemeFactory.fmt_compact_money(int(offer["upfront"]))]
			b_pat.tooltip_text = "向友商对外授权核心专利：立刻到账 %s + 未来 %d 个月每月收版税 %s（预计总创收 %s，关系+15，声望+3，自销稀释 -14%%）" % [
				ThemeFactory.fmt_compact_money(int(offer["upfront"])),
				int(offer.get("months", 6)),
				ThemeFactory.fmt_compact_money(int(offer["monthly_royalty"])),
				ThemeFactory.fmt_compact_money(int(offer["total_est"])),
			]
			_style_gold_outline_button(b_pat)
			b_pat.pressed.connect(func() -> void: on_notify.call(OperationsSim.license_out_product_patent(state, data, oid), "cash"))
		act_r.add_child(b_pat)

		var pkg_done: bool = bool(op.get("packaging_upgraded", false))
		var pkg_cost: int = OperationsSim.packaging_upgrade_cost(state, op)
		var b_pkg: Button = Button.new()
		b_pkg.custom_minimum_size = Vector2(0, 28)
		if pkg_done:
			b_pkg.text = "已精装改版"
			b_pkg.disabled = true
			ThemeFactory.style_ghost_button(b_pkg, ThemeFactory.COL_MUTED, 7)
		else:
			b_pkg.text = "精装改版 (%s)" % ThemeFactory.fmt_compact_money(pkg_cost)
			b_pkg.tooltip_text = "推出精装典藏改版：评分 +3、生命周期 +8 月、3 个月焕新热销 +14%（每款限一次）"
			ThemeFactory.style_ghost_button(b_pkg, ThemeFactory.COL_PURPLE, 7)
			UiWidgets.apply_affordability(b_pkg, state.cash, pkg_cost)
			b_pkg.pressed.connect(func() -> void: on_notify.call(OperationsSim.upgrade_product_packaging(state, oid), "unlock"))
		act_r.add_child(b_pkg)

		var sp_done: bool = bool(op.get("sp_patched", false))
		var sp_lbl: String = OperationsSim.maintenance_patch_label(state, op)
		var sp_cost: int = OperationsSim.maintenance_patch_cost(state, op)
		var b_sp: Button = Button.new()
		b_sp.custom_minimum_size = Vector2(0, 28)
		if sp_done:
			b_sp.text = "已推" + sp_lbl.left(4)
			b_sp.disabled = true
			ThemeFactory.style_ghost_button(b_sp, ThemeFactory.COL_MUTED, 7)
		else:
			b_sp.text = "%s (%s)" % [sp_lbl, ThemeFactory.fmt_compact_money(sp_cost)]
			# 评分增量同 OperationsSim.release_maintenance_patch：隐患 ≥18 时 +4，否则 +2
			var sp_score_gain: int = 4 if int(op.get("bug_risk", 0)) >= 18 else 2
			b_sp.tooltip_text = "推送%s维护迭代：评分 +%d、生命周期 +8 月、口碑回暖 2 月（+10%%）" % [sp_lbl, sp_score_gain]
			ThemeFactory.style_ghost_button(b_sp, ThemeFactory.COL_GREEN_DARK, 7)
			UiWidgets.apply_affordability(b_sp, state.cash, sp_cost)
			b_sp.pressed.connect(func() -> void: on_notify.call(OperationsSim.release_maintenance_patch(state, oid), "unlock"))
		act_r.add_child(b_sp)

		var b_prot: Button = Button.new()
		b_prot.custom_minimum_size = Vector2(0, 28)
		if prot_lv_rd >= 2:
			b_prot.text = "防护已满级 (%s)" % String(prot_drag_rd.get("prot_name", "Lv.2"))
			b_prot.disabled = true
			ThemeFactory.style_ghost_button(b_prot, ThemeFactory.COL_MUTED, 7)
		else:
			var nxt_prot: Dictionary = OperationsSim.protection_tier_info(state, op, prot_lv_rd + 1)
			var p_cost_u: int = int(nxt_prot.get("cost", 5000))
			var prot_raw_nm: String = String(nxt_prot["name"])
			var prot_short_nm: String = "软盘加密校验" if prot_raw_nm == "软盘密钥校验" else ("升级%s" % prot_raw_nm)
			b_prot.text = "%s (%s)" % [prot_short_nm, ThemeFactory.fmt_compact_money(p_cost_u)]
			b_prot.tooltip_text = "%s（当前状态：%s）" % [String(nxt_prot["desc"]), String(prot_drag_rd.get("status_label", ""))]
			ThemeFactory.style_ghost_button(b_prot, ThemeFactory.COL_TEAL, 7)
			UiWidgets.apply_affordability(b_prot, state.cash, p_cost_u)
			b_prot.pressed.connect(func() -> void: on_notify.call(OperationsSim.upgrade_product_protection(state, oid), "unlock"))
		act_r.add_child(b_prot)

		var promo_cd: int = state.turn_index - int(op.get("last_launch_promo_turn", -99))
		var promo_cost: int = MarketSim.launch_event_cost(state, op)
		var b_promo: Button = Button.new()
		b_promo.custom_minimum_size = Vector2(0, 28)
		if promo_cd < 12:
			b_promo.text = "发布会冷却 (%d月)" % (12 - promo_cd)
			b_promo.disabled = true
			ThemeFactory.style_ghost_button(b_promo, ThemeFactory.COL_MUTED, 7)
		else:
			b_promo.text = "办新品发布会 (%s)" % ThemeFactory.fmt_compact_money(promo_cost)
			b_promo.tooltip_text = "举办新品推介会：热度 +30、3 月热销 +16%、声望 +2，并现场斩获 1 笔机构大单"
			_style_gold_outline_button(b_promo)
			UiWidgets.apply_affordability(b_promo, state.cash, promo_cost)
			b_promo.pressed.connect(func() -> void: on_notify.call(MarketSim.run_product_launch_event(state, data, oid), "unlock"))
		act_r.add_child(b_promo)


static func _render_tech_and_suites_tab(
	body: VBoxContainer,
	state: GameState,
	_data: DataLoader,
	on_tab: Callable,
	on_notify: Callable
) -> void:
	var lab_cnt: int = 0
	var max_tech: int = 0
	for m in state.staff:
		if String(m.get("room", "")) == "lab":
			lab_cnt += 1
			max_tech = maxi(max_tech, int(m.get("tech_skill", 50)))

	var open_tps: Array = []
	for tp_chk in OperationsSim.TECH_PLATFORMS:
		var tid_chk: String = String(tp_chk["id"])
		if state.rd_tech_platforms.has(tid_chk) or state.year >= int(tp_chk["unlock_year"]):
			open_tps.append(tp_chk)

	body.add_child(UiWidgets.make_console_section_header(
		"公司级自研核心技术栈（已攻克 %d / %d 项）" % [state.rd_tech_platforms.size(), open_tps.size()],
		"一次性投入沉淀底层核心技术，永久增益全线后续自研产品的品质、研发速度、隐患防线与专利估值（当前研发室 %d 人 · 最高技术 %d）" % [lab_cnt, max_tech]
	))

	if open_tps.is_empty():
		var emp_tp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp_tp)
		emp_tp.add_child(UiWidgets.make_label("当前阶段暂无可攻克的公司级底层技术栈，随年代推进与研发团队成长将陆续开放。", 12, ThemeFactory.COL_MUTED))
	else:
		var vp_w_rd2: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
		var tp_grid: GridContainer = GridContainer.new()
		tp_grid.columns = ThemeFactory.responsive_grid_columns(vp_w_rd2, 2, 430.0)
		tp_grid.add_theme_constant_override("h_separation", 12)
		tp_grid.add_theme_constant_override("v_separation", 10)
		body.add_child(tp_grid)

		for tp in open_tps:
			var tid: String = String(tp["id"])
			var unlocked: bool = state.rd_tech_platforms.has(tid)
			var req_yr: int = int(tp["unlock_year"])
			var min_lab: int = int(tp["min_lab"])
			var min_t: int = int(tp["min_tech"])
			var cost: int = OperationsSim.tech_platform_cost(state, tp)
			var yr_ok: bool = state.year >= req_yr
			var team_ok: bool = lab_cnt >= min_lab and max_tech >= min_t

			var card: PanelContainer = UiWidgets.make_card(
				ThemeFactory.COL_GREEN if unlocked else (ThemeFactory.COL_PRIMARY if (yr_ok and team_ok) else ThemeFactory.COL_BORDER),
				ThemeFactory.COL_GREEN_SOFT if unlocked else ThemeFactory.COL_SURFACE
			)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tp_grid.add_child(card)
			var vb: VBoxContainer = VBoxContainer.new()
			vb.add_theme_constant_override("separation", 5)
			card.add_child(vb)

			var th: HFlowContainer = HFlowContainer.new()
			th.add_theme_constant_override("h_separation", 6)
			th.add_theme_constant_override("v_separation", 4)
			vb.add_child(th)
			th.add_child(UiWidgets.make_badge(String(tp["scope"]), ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))
			th.add_child(UiWidgets.make_badge("%d年+" % req_yr, ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
			if unlocked:
				th.add_child(UiWidgets.make_badge("✓ 已攻克生效", ThemeFactory.COL_GREEN_DARK, Color.WHITE))
			vb.add_child(UiWidgets.make_label(String(tp["name"]), 14, ThemeFactory.COL_TEXT, true))
			vb.add_child(UiWidgets.make_label("永久收益：%s" % String(tp["effect_short"]), 12, ThemeFactory.COL_GREEN_DARK if unlocked else ThemeFactory.COL_AMBER_HOVER, true))
			var desc_l: Label = UiWidgets.make_label(String(tp["desc"]), 11, ThemeFactory.COL_TEXT_SUB)
			desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(desc_l)

			var bh: HBoxContainer = HBoxContainer.new()
			bh.add_theme_constant_override("separation", 8)
			vb.add_child(bh)
			var req_s: Label = UiWidgets.make_label("门槛：研发≥%d人 · 最高技≥%d" % [min_lab, min_t], 11, ThemeFactory.COL_GREEN_DARK if team_ok else ThemeFactory.COL_MUTED)
			req_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bh.add_child(req_s)

			var b_tp: Button = Button.new()
			b_tp.custom_minimum_size = Vector2(148, 28)
			if unlocked:
				b_tp.text = "已永久生效"
				b_tp.disabled = true
				ThemeFactory.style_ghost_button(b_tp, ThemeFactory.COL_GREEN_DARK, 8)
			elif not yr_ok:
				b_tp.text = "%d年开放" % req_yr
				b_tp.disabled = true
				ThemeFactory.style_ghost_button(b_tp, ThemeFactory.COL_MUTED, 8)
			elif not team_ok:
				b_tp.text = "研发团队未达标"
				b_tp.disabled = true
				ThemeFactory.style_ghost_button(b_tp, ThemeFactory.COL_MUTED, 8)
			else:
				b_tp.text = "攻关投入 (%s)" % ThemeFactory.fmt_compact_money(cost)
				ThemeFactory.style_accent_button(b_tp, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
				UiWidgets.apply_affordability(b_tp, state.cash, cost)
				var tid_cap: String = tid
				b_tp.pressed.connect(func() -> void: on_notify.call(OperationsSim.unlock_tech_platform(state, tid_cap), "fanfare"))
			bh.add_child(b_tp)

	var suite_info: Dictionary = OperationsSim.active_product_suites(state)
	body.add_child(UiWidgets.make_console_section_header(
		"中关村跨品类黄金生态套装（已激活 %d / %d 套）" % [int(suite_info["active_count"]), OperationsSim.PRODUCT_SUITES.size()],
		"同时拥有互补品类的现货自研产品即可自动激活套装协同，大幅拉升对应品类全渠道销量"
	))

	var vp_w_rd3: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var s_grid: GridContainer = GridContainer.new()
	s_grid.columns = ThemeFactory.responsive_grid_columns(vp_w_rd3, 2, 430.0)
	s_grid.add_theme_constant_override("h_separation", 12)
	s_grid.add_theme_constant_override("v_separation", 10)
	body.add_child(s_grid)

	for s in suite_info["suites"]:
		var is_act: bool = bool(s["active"])
		var h0: bool = bool(s["hit_0"])
		var h1: bool = bool(s["hit_1"])
		var gl: Array = s["group_labels"]
		var scard: PanelContainer = UiWidgets.make_card(
			ThemeFactory.COL_AMBER if is_act else (ThemeFactory.COL_PRIMARY if (h0 or h1) else ThemeFactory.COL_BORDER),
			ThemeFactory.COL_AMBER_SOFT if is_act else ThemeFactory.COL_SURFACE
		)
		scard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_grid.add_child(scard)
		var sv: VBoxContainer = VBoxContainer.new()
		sv.add_theme_constant_override("separation", 5)
		scard.add_child(sv)
		var sh: HFlowContainer = HFlowContainer.new()
		sh.add_theme_constant_override("h_separation", 6)
		sh.add_theme_constant_override("v_separation", 4)
		sv.add_child(sh)
		sh.add_child(UiWidgets.make_label("【%s】" % String(s["name"]), 14, ThemeFactory.COL_TEXT, true))
		var pct_s: int = int(round(float(s["bonus"]) * 100.0))
		sh.add_child(UiWidgets.make_badge(
			"✓ 已激活 +%d%%销量" % pct_s if is_act else ("差1项激活 +%d%%" % pct_s if (h0 or h1) else "未集齐 +%d%%" % pct_s),
			ThemeFactory.COL_AMBER_HOVER if is_act else (ThemeFactory.COL_PRIMARY_SOFT if (h0 or h1) else ThemeFactory.COL_SURFACE_ALT),
			Color.WHITE if is_act else (ThemeFactory.COL_PRIMARY if (h0 or h1) else ThemeFactory.COL_MUTED)
		))
		var ch_f: HFlowContainer = HFlowContainer.new()
		ch_f.add_theme_constant_override("h_separation", 6)
		ch_f.add_theme_constant_override("v_separation", 4)
		sv.add_child(ch_f)
		ch_f.add_child(UiWidgets.make_badge(("✓ " if h0 else "○ ") + String(gl[0]), ThemeFactory.COL_GREEN_SOFT if h0 else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN_DARK if h0 else ThemeFactory.COL_MUTED))
		ch_f.add_child(UiWidgets.make_label("+", 12, ThemeFactory.COL_MUTED, true))
		ch_f.add_child(UiWidgets.make_badge(("✓ " if h1 else "○ ") + String(gl[1]), ThemeFactory.COL_GREEN_SOFT if h1 else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN_DARK if h1 else ThemeFactory.COL_MUTED))
		var sd: Label = UiWidgets.make_label(String(s["desc"]), 11, ThemeFactory.COL_TEXT_SUB)
		sd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv.add_child(sd)
		if not is_act and on_tab.is_valid():
			var b_go_rd: Button = Button.new()
			b_go_rd.text = "前往立项凑齐套装 →"
			b_go_rd.custom_minimum_size = Vector2(146, 26)
			ThemeFactory.style_ghost_button(b_go_rd, ThemeFactory.COL_PRIMARY, 7)
			b_go_rd.pressed.connect(func() -> void: on_tab.call(0))
			sv.add_child(b_go_rd)


static func _style_gold_outline_button(btn: Button) -> void:
	ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_GOLD, 7)
	var py: int = 8 if ThemeFactory.touch_mode_active else 5
	btn.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_WARNING_BORDER, 7, 1, 10, py, 0))
	btn.add_theme_stylebox_override("hover", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD, 7, 1, 10, py, 0))
	btn.add_theme_stylebox_override("pressed", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK, 7, 1, 10, py, 0))
	btn.add_theme_color_override("font_color", ThemeFactory.COL_GOLD_DARK)
	btn.add_theme_color_override("font_hover_color", ThemeFactory.COL_AMBER_HOVER)
	btn.add_theme_color_override("font_pressed_color", ThemeFactory.COL_GOLD_DARK)


static func find_staff_in_list(staff_list: Array, tid: int) -> Dictionary:
	if tid < 0:
		return {}
	for m in staff_list:
		if int(m.get("id", -1)) == tid:
			return m
	return {}


static func next_staff_id(staff_list: Array, cur_tid: int) -> int:
	if staff_list.is_empty():
		return -1
	for i in range(staff_list.size()):
		if int((staff_list[i] as Dictionary).get("id", -1)) == cur_tid:
			var nxt: Dictionary = staff_list[(i + 1) % staff_list.size()]
			return int(nxt.get("id", -1))
	return int((staff_list[0] as Dictionary).get("id", -1))
