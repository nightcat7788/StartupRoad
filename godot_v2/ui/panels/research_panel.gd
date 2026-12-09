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
	on_goto_hire: Callable = Callable()
) -> LineEdit:
	var lab: Dictionary = TalentSim.room_power(state, "lab")
	var labs: Array = EstateSim.sites_by_role(state, "lab")
	var max_rd: int = EstateSim.max_rd_projects(state)
	var lab_lvl: int = EstateSim.facility_level(state, "lab")
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var suite_sum_hdr: Dictionary = OperationsSim.active_product_suites(state)

	# 1. 顶部精简「研发工作室指令带」（护眼暖石游戏托盘 + 紧凑资源读数 + 3D 浮雕页签）
	var cmd_deck: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(Color("#F3EFE5"), ThemeFactory.COL_GOLD, Color(0.45, 0.40, 0.32, 0.04), false, 11, 6)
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
	s_bay1.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(Color("#E6E0D3"), Color("#CFC6B4"), 10, 4))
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

	var fhb: HBoxContainer = HBoxContainer.new()
	fhb.add_theme_constant_override("separation", 6)
	cmd_v.add_child(fhb)
	var rd_tabs: Array = [
		{"t": "研发立项工坊 (%d/%d)" % [state.active_projects.size(), max_rd], "ic": "blueprint"},
		{"t": "自研图鉴与专利 (%d款)" % state.own_products.size(), "ic": "trophy"},
		{"t": "技术栈与生态 (%d/6·%d套)" % [state.rd_tech_platforms.size(), int(suite_sum_hdr.get("active_count", 0))], "ic": "research"},
	]
	for ti in range(rd_tabs.size()):
		var td: Dictionary = rd_tabs[ti]
		var tb: Button = UiWidgets.make_icon_button(String(td["t"]), String(td["ic"]), 0.0)
		tb.custom_minimum_size = Vector2(0, 29)
		UiWidgets.style_console_key(tb, rd_tab == ti, ThemeFactory.COL_GOLD, false)
		tb.add_theme_font_size_override("font_size", 12)
		var ti_cap: int = ti
		if on_tab.is_valid():
			tb.pressed.connect(func() -> void: on_tab.call(ti_cap))
		fhb.add_child(tb)

	var fac_info_txt: String = "实验室 Lv.%d/3 · 速+%d%% · 品+%d" % [
		lab_lvl,
		int(round(float(fac_b.get("rd_speed_bonus", 0.0)) * 100.0)),
		int(fac_b.get("rd_quality_bonus", 0)),
	]
	var fl_info: Label = UiWidgets.make_label(fac_info_txt, 11, ThemeFactory.COL_TEXT_SUB, true)
	fl_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fl_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fl_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fhb.add_child(fl_info)

	if rd_tab == 1:
		_render_own_products_tab(body, state, data, on_tab, on_notify, on_upgrade_product)
		return null
	if rd_tab == 2:
		_render_tech_and_suites_tab(body, state, data, on_tab, on_notify)
		return null

	# 收集在职研发人员供项目主程切换
	var lab_staff: Array = []
	for m in state.staff:
		if String(m.get("room", "")) == "lab":
			lab_staff.append(m)

	# 2. 在研项目「实景开发舱」（暖石展台 + 75%/100% 里程碑进度槽 + 实体浮雕战术键）
	for proj in state.active_projects:
		var is_prio: bool = bool(proj.get("is_priority", false)) and state.active_projects.size() >= 2
		var p_acc: Color = ThemeFactory.COL_GOLD if is_prio else ThemeFactory.COL_PRIMARY
		var pc: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(Color("#F6F3EB"), p_acc, Color(0.45, 0.40, 0.32, 0.045), false, 10, 7)
		body.add_child(pc)
		var pod_h: HBoxContainer = HBoxContainer.new()
		pod_h.add_theme_constant_override("separation", 10)
		pc.add_child(pod_h)

		var proj_cid: int = int(proj.get("category_id", 0))
		var prog_i_p: int = int(round(float(proj["progress"])))
		pod_h.add_child(UiWidgets.ProductPedestal.new(proj_cid, 66, p_acc, "%d%%" % prog_i_p, ThemeFactory.COL_AMBER_SOFT if is_prio else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_AMBER_HOVER if is_prio else ThemeFactory.COL_GREEN_DARK))

		var pv: VBoxContainer = VBoxContainer.new()
		pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_theme_constant_override("separation", 4)
		pod_h.add_child(pv)

		var th: HBoxContainer = HBoxContainer.new()
		th.add_theme_constant_override("separation", 8)
		pv.add_child(th)
		var cat_fallback: String = String((data.categories_by_id.get(proj_cid, {}) as Dictionary).get("name", "自研"))
		var bt_i: int = clampi(int(proj.get("budget_tier", 1)), 0, OperationsSim.BUDGET_TIERS.size() - 1)
		var bt_name: String = String((OperationsSim.BUDGET_TIERS[bt_i] as Dictionary)["name"])
		var p_lead_id: int = int(proj.get("lead_talent_id", -1))
		var p_lead_m: Dictionary = _find_staff_in_list(lab_staff, p_lead_id)
		var p_lead_txt: String = "%s(技%d)" % [String(p_lead_m.get("name", "")), int(p_lead_m.get("tech_skill", 60))] if not p_lead_m.is_empty() else "未指派"
		var proj_bugs: int = int(proj.get("bug_risk", 0))
		var eta_info: Dictionary = OperationsSim.estimate_project_monthly_step(state, data, proj)
		var step_pct_i: int = int(round(float(eta_info.get("step_pct", 0.0))))
		var rem_m_i: int = int(eta_info.get("months_left", 99))
		var eta_txt: String = "月进+%d%% · 约%d月" % [step_pct_i, rem_m_i] if step_pct_i > 0 else "缺研发人员"

		var p_title_v: VBoxContainer = VBoxContainer.new()
		p_title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_title_v.add_theme_constant_override("separation", 2)
		th.add_child(p_title_v)
		var prio_pre: String = "★ 重点主攻 · " if is_prio else ""
		var pl: Label = UiWidgets.make_label("%s正在研发：%s（%s）" % [prio_pre, String(proj.get("name", "在研项目")), String(proj.get("category_name", cat_fallback))], 14, ThemeFactory.COL_TEXT, true)
		pl.clip_text = true
		p_title_v.add_child(pl)
		var extra_done: bool = bool(proj.get("extra_funded", false))
		var qa_cnt: int = int(proj.get("qa_passes", 0))
		var bug_col_p: Color = ThemeFactory.COL_GREEN_DARK if proj_bugs <= 10 else (ThemeFactory.COL_AMBER_HOVER if proj_bugs < 25 else ThemeFactory.COL_RED_DARK)
		var p_meta: Label = UiWidgets.make_label("主程 %s  |  %s  |  隐患 %d%%  |  %s %s%s%s" % [
			p_lead_txt,
			eta_txt,
			proj_bugs,
			bt_name,
			ThemeFactory.fmt_compact_money(int(proj.get("budget", 0))),
			" · 封测%d/2" % qa_cnt if qa_cnt > 0 else "",
			" · 已攻坚(+3品)" if extra_done else "",
		], 11, bug_col_p if proj_bugs >= 25 else ThemeFactory.COL_TEXT_SUB)
		p_meta.tooltip_text = "DOS 研发隐患指数：≤8%% 享稳定加分 +2；≥24%% 将拉低首发口碑并产生退货损耗，建议先做封测除虫（完整 100%% 收尾自动清除 14%%）"
		p_title_v.add_child(p_meta)

		var proj_id_cap: int = int(proj.get("id", -1))
		if lab_staff.size() > 1 or (lab_staff.size() == 1 and p_lead_m.is_empty()):
			var b_sw: Button = Button.new()
			b_sw.text = "换主程 →" if not p_lead_m.is_empty() else "指派主程"
			b_sw.custom_minimum_size = Vector2(74, 24)
			b_sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			UiWidgets.style_console_key(b_sw, false, ThemeFactory.COL_GOLD, true)
			var nxt_tid: int = _next_staff_id(lab_staff, p_lead_id)
			b_sw.pressed.connect(func() -> void: on_notify.call(OperationsSim.assign_project_lead(state, proj_id_cap, nxt_tid)))
			th.add_child(b_sw)

		pv.add_child(UiWidgets.GameMilestoneBar.new(float(proj["progress"]), p_acc))

		var act_h: HFlowContainer = HFlowContainer.new()
		act_h.add_theme_constant_override("h_separation", 5)
		act_h.add_theme_constant_override("v_separation", 4)
		pv.add_child(act_h)

		var qa_cost: int = OperationsSim.project_qa_cost(proj)
		var prog_now: float = float(proj.get("progress", 0.0))
		var is_hw_p: bool = String(proj.get("kind", "software")) == "hardware"
		var qa_lbl: String = "样机联调" if is_hw_p else "封测除虫"
		var b_qa: Button = Button.new()
		b_qa.custom_minimum_size = Vector2(114, 24)
		if qa_cnt >= 2 or proj_bugs <= 0:
			b_qa.text = "已除虫 (%d/2)" % qa_cnt if qa_cnt >= 2 else "零隐患"
			b_qa.disabled = true
			UiWidgets.style_console_key(b_qa, false, ThemeFactory.COL_GOLD, true)
		elif prog_now < 25.0:
			b_qa.text = "%s (≥25%%)" % qa_lbl
			b_qa.disabled = true
			b_qa.tooltip_text = "研发进度达到 25%% 后可启动%s，压低 Bug 隐患并打磨品质 +2" % qa_lbl
			UiWidgets.style_console_key(b_qa, false, ThemeFactory.COL_GOLD, true)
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
			b_rc.tooltip_text = "进度已达 RC 候选阶段（≥80%%）：立即抢发卡位旺季或压制竞品，但会附带 +14%% 隐患与轻度首发扣分（后续可用 SP/OTA 补丁修复）"
			b_rc.custom_minimum_size = Vector2(92, 24)
			UiWidgets.style_console_key(b_rc, true, ThemeFactory.COL_GOLD, true)
			b_rc.pressed.connect(func() -> void: on_notify.call(OperationsSim.early_release_project(state, data, proj_id_cap), "unlock"))
			act_h.add_child(b_rc)

		if state.active_projects.size() >= 2 and not is_prio:
			var b_prio: Button = Button.new()
			b_prio.text = "设为重点 ★"
			b_prio.tooltip_text = "多项目并行时倾斜研发人手：重点项目提速 +20%，其余项目 -15%"
			b_prio.custom_minimum_size = Vector2(84, 24)
			UiWidgets.style_console_key(b_prio, false, ThemeFactory.COL_AMBER, true)
			b_prio.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_priority_project(state, proj_id_cap), "click"))
			act_h.add_child(b_prio)

		var add_cost: int = maxi(4000, int(round(float(int(proj.get("budget", 20000))) * 0.35 / 500.0)) * 500)
		var b_fund: Button = Button.new()
		b_fund.custom_minimum_size = Vector2(124, 24)
		if extra_done:
			b_fund.text = "已追加攻坚经费"
			b_fund.disabled = true
			UiWidgets.style_console_key(b_fund, false, ThemeFactory.COL_GOLD, true)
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
			b_pw.custom_minimum_size = Vector2(58, 24)
			UiWidgets.style_console_key(b_pw, cur_pace == pi_w, ThemeFactory.COL_RED if pi_w == 2 else ThemeFactory.COL_PRIMARY, true)
			var pi_cap: int = pi_w
			b_pw.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_project_work_pace(state, proj_id_cap, pi_cap), "click"))
			act_h.add_child(b_pw)

		var b_cancel: Button = Button.new()
		b_cancel.text = "中止止损"
		b_cancel.tooltip_text = "中止该项目研发，按未完成比例退还 40% 剩余预算"
		b_cancel.custom_minimum_size = Vector2(68, 24)
		UiWidgets.style_console_key(b_cancel, false, ThemeFactory.COL_RED, true)
		b_cancel.pressed.connect(func() -> void: on_notify.call(OperationsSim.cancel_project(state, proj_id_cap), "cash"))
		act_h.add_child(b_cancel)

	# 3. 原生游戏「研发立项工作台」（左：3列彩绘产品图标卡槽矩阵 ｜ 右：网格蓝图工程台）
	# 卡槽只陈列「已解锁且未退市」赛道；退市品类（汉卡 1996 / 软驱 2007 / Modem 2008）沉入卡槽底部的灰色历史铭牌
	var avail_cats: Array = OperationsSim.rd_open_categories(state, data)
	var retired_cats: Array = OperationsSim.retired_categories(state, data)
	var workbench: HBoxContainer = HBoxContainer.new()
	workbench.add_theme_constant_override("separation", 10)
	body.add_child(workbench)

	# 左栏：3列彩绘产品图标芯片卡槽（暖沙托盘 + 哑光古铜/鼠尾草绿选中态）
	var rack_card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(Color("#EFECE3"), ThemeFactory.COL_PRIMARY, Color(0.45, 0.40, 0.32, 0.04), false, 9, 8)
	rack_card.custom_minimum_size = Vector2(288, 0)
	workbench.add_child(rack_card)
	var rack_v: VBoxContainer = VBoxContainer.new()
	rack_v.add_theme_constant_override("separation", 6)
	rack_card.add_child(rack_v)
	var rack_hdr: HBoxContainer = HBoxContainer.new()
	rack_hdr.add_theme_constant_override("separation", 6)
	rack_v.add_child(rack_hdr)
	rack_hdr.add_child(UiWidgets.make_icon_badge("blueprint", 16))
	rack_hdr.add_child(UiWidgets.make_label("立项科技树卡槽（%d / %d）" % [avail_cats.size(), data.categories.size()], 12, ThemeFactory.COL_TEXT, true))

	var cat_grid: GridContainer = GridContainer.new()
	cat_grid.columns = 3
	cat_grid.add_theme_constant_override("h_separation", 5)
	cat_grid.add_theme_constant_override("v_separation", 5)
	rack_v.add_child(cat_grid)
	for c in avail_cats:
		var cid: int = int(c["id"])
		var is_sel_c: bool = (selected_cat == cid)
		var is_hw_c: bool = String(c.get("kind", "software")) == "hardware"
		var lc_tile: Dictionary = OperationsSim.category_lifecycle(state, c)
		var is_declining: bool = String(lc_tile.get("phase", "alive")) == "decline"
		var short_nm: String = String(c["name"]).split("/")[0].split("(")[0].split("与")[0].left(4)
		var cb: Button = Button.new()
		cb.text = short_nm
		cb.icon = ThemeFactory.get_product_tex(cid)
		cb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cb.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		cb.add_theme_constant_override("icon_max_width", 34)
		var kind_tip: String = "自研硬件 · 需代工或自建工厂" if is_hw_c else "自研软件 · 卖场直接压盘"
		var lc_tip: String = (" · ⚠ 赛道退潮中，剩 %d 个月退出市场（%s）" % [int(lc_tile.get("months_left", 0)), String(lc_tile.get("note", ""))]) if is_declining else ""
		cb.tooltip_text = "%s（%s）%s" % [String(c["name"]), kind_tip, lc_tip]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(84, 62)
		cb.clip_text = true
		UiWidgets.style_console_key(cb, is_sel_c, ThemeFactory.COL_AMBER if is_declining else (ThemeFactory.COL_GOLD if is_hw_c else ThemeFactory.COL_PRIMARY), true)
		if is_declining:
			# 退潮赛道以琥珀色警示并附退市倒计时，让「现在立项还赶不赶得上」一眼可判
			cb.text = "%s\n剩%d月" % [short_nm, int(lc_tile.get("months_left", 0))]
			cb.add_theme_color_override("font_color", Color("#FBF8F1") if is_sel_c else ThemeFactory.COL_AMBER_HOVER)
		cb.add_theme_font_size_override("font_size", 10)
		cb.pressed.connect(func() -> void: on_select_cat.call(cid))
		cat_grid.add_child(cb)
	if not retired_cats.is_empty():
		var retired_names: PackedStringArray = PackedStringArray()
		var retired_tip: PackedStringArray = PackedStringArray()
		for rc in retired_cats:
			var sm_rc: int = int(rc.get("sunset_month", 0))
			retired_names.append("%s（%d 年退市）" % [String(rc.get("name", "")).split("/")[0], 1984 + sm_rc / 12])
			retired_tip.append("%s：%s" % [String(rc.get("name", "")), String(rc.get("sunset_note", ""))])
		var retired_l: Label = UiWidgets.make_label("已退出市场：" + " · ".join(retired_names), 10, ThemeFactory.COL_MUTED)
		retired_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		retired_l.tooltip_text = "\n".join(retired_tip)
		rack_v.add_child(retired_l)

	# 右栏：深蓝图工程设计台
	var rd_name_edit: LineEdit = null
	var sel_cat: Dictionary = data.categories_by_id.get(selected_cat, {})
	if sel_cat.is_empty() or int(sel_cat.get("unlock_month", 0)) > state.turn_index or String(OperationsSim.category_lifecycle(state, sel_cat).get("phase", "alive")) == "sunset":
		sel_cat = avail_cats[0] if not avail_cats.is_empty() else {}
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
		var era_bench: String = OperationsSim.category_era_benchmark(sel_cid, state.year)
		var tech_req: int = OperationsSim.category_tech_req(sel_cat)
		var lead_member: Dictionary = _find_staff_in_list(lab_staff, lead_id)
		if lead_member.is_empty():
			lead_member = TalentSim.best_rd_lead(state, kind_s)
		var eff_lead_id: int = int(lead_member.get("id", -1))
		var lead_tech_v: int = int(lead_member.get("tech_skill", 0)) if not lead_member.is_empty() else 0
		var base_dev_m: int = OperationsSim.effective_base_dev_months(sel_cat)
		var est_proj_preview: Dictionary = {
			"category_id": sel_cid, "kind": kind_s,
			"progress": minf(24.0, float(pred.get("init_progress", 0.0)) + float(ag_exp_ui.get("init_progress", 0.0))),
			"total_months": base_dev_m, "budget_tier": eff_budget_tier, "rd_route": eff_route,
			"work_pace": 1, "lead_talent_id": eff_lead_id, "is_priority": state.active_projects.is_empty(),
		}
		var eta_prev: Dictionary = OperationsSim.estimate_project_monthly_step(state, data, est_proj_preview)
		var fc: Dictionary = OperationsSim.project_launch_forecast(state, data, sel_cid, focus_alloc, eff_lead_id, eff_budget_tier, eff_route)

		var bp_card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(Color("#F6F3EB"), ThemeFactory.COL_GOLD, Color(0.42, 0.38, 0.30, 0.048), true, 12, 6)
		bp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		workbench.add_child(bp_card)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		bp_card.add_child(cv)

		# 蓝图核心展示台：64x64 实体产品展台 + 标题/标尺 + 预计评分勋章
		var hdr_bp: HBoxContainer = HBoxContainer.new()
		hdr_bp.add_theme_constant_override("separation", 10)
		cv.add_child(hdr_bp)
		var ped_tag: String = "硬件" if kind_s == "hardware" else "软件"
		hdr_bp.add_child(UiWidgets.ProductPedestal.new(sel_cid, 64, ThemeFactory.COL_GOLD if kind_s == "hardware" else Color("#467388"), ped_tag, ThemeFactory.COL_AMBER_SOFT if kind_s == "hardware" else Color("#DFECF2"), ThemeFactory.COL_AMBER_HOVER if kind_s == "hardware" else Color("#2E5B70")))
		var h_txt_v: VBoxContainer = VBoxContainer.new()
		h_txt_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h_txt_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h_txt_v.add_theme_constant_override("separation", 3)
		hdr_bp.add_child(h_txt_v)
		var ver_tag_s: String = "代际迭代 V%d" % int(pred.get("next_version", 1)) if has_pred else "初代立项 V1.0"
		h_txt_v.add_child(UiWidgets.make_label("%s  ·  %s" % [String(sel_cat["name"]), ver_tag_s], 16, ThemeFactory.COL_TEXT, true))
		var lc_sel: Dictionary = OperationsSim.category_lifecycle(state, sel_cat)
		var bench_l: Label = UiWidgets.make_label("现实标尺：%s  ·  市场 %s（容量 %d）" % [era_bench, String(mkt_ci["badge"]), int(mkt_ci["capacity"])], 11, ThemeFactory.COL_AMBER_HOVER if String(lc_sel.get("phase", "alive")) != "alive" else ThemeFactory.COL_TEXT_SUB)
		bench_l.clip_text = true
		var lc_sel_tip: String = (" · 赛道 %d 年退市：%s" % [1984 + int(lc_sel.get("sunset_month", 0)) / 12, String(lc_sel.get("note", ""))]) if String(lc_sel.get("phase", "alive")) != "alive" else ""
		bench_l.tooltip_text = "%s · 现实标尺：%s%s" % [String(pred.get("badge", "初代全新立项")), era_bench, lc_sel_tip]
		h_txt_v.add_child(bench_l)
		if not fc.is_empty():
			var beat_ok: bool = bool(fc.get("beat_top", true))
			hdr_bp.add_child(UiWidgets.make_score_shield(
				"%d–%d分" % [int(fc["est_low"]), int(fc["est_high"])],
				"预计评分",
				ThemeFactory.COL_GREEN_SOFT if beat_ok else ThemeFactory.COL_AMBER_SOFT,
				ThemeFactory.COL_GREEN_DARK if beat_ok else ThemeFactory.COL_AMBER_HOVER
			))

		# 4 格内嵌规格参数仪表条
		var spec_row: HBoxContainer = HBoxContainer.new()
		spec_row.add_theme_constant_override("separation", 6)
		cv.add_child(spec_row)
		var est_m_txt: String = "约 %d 月" % int(eta_prev.get("months_left", base_dev_m)) if int(eta_prev.get("months_left", 99)) < 99 else "基准 %d 月" % base_dev_m
		var req_ok: bool = lead_tech_v >= tech_req
		var req_s: String = "技%d 达标" % tech_req if req_ok else ("技%d 缺主程" % tech_req if lead_member.is_empty() else "技%d 差%d" % [tech_req, tech_req - lead_tech_v])
		spec_row.add_child(UiWidgets.make_console_metric("立项预算", ThemeFactory.fmt_compact_money(eff_dev_cost), ThemeFactory.COL_AMBER_HOVER, true))
		spec_row.add_child(UiWidgets.make_console_metric("研发周期", est_m_txt, ThemeFactory.COL_TEXT, true))
		spec_row.add_child(UiWidgets.make_console_metric("预计售价 / 毛利", "¥%d / +¥%d" % [int(fc.get("est_price", sel_cat["base_unit_price"])), int(fc.get("est_margin", 0))], ThemeFactory.COL_GREEN_DARK, true))
		spec_row.add_child(UiWidgets.make_console_metric("技术门槛", req_s, ThemeFactory.COL_GREEN_DARK if req_ok else ThemeFactory.COL_RED_DARK, true))

		# 协同加成提示带（仅当有实际加成时呈现一条柔和暖金带）
		var bonus_notes: PackedStringArray = PackedStringArray()
		if int(ag_exp_ui.get("tier", 0)) > 0:
			bonus_notes.append(String(ag_exp_ui["label"]))
		var plat_b_ui: Dictionary = OperationsSim.tech_platform_bonuses(state, kind_s)
		if int(plat_b_ui.get("count", 0)) > 0:
			bonus_notes.append("技术栈加持(品+%d/速+%d%%)" % [int(plat_b_ui.get("quality_bonus", 0)), int(round(float(plat_b_ui.get("rd_speed_bonus", 0.0)) * 100.0))])
		for ps_it in OperationsSim.potential_suites_for_category(state, sel_cid):
			if bool(ps_it["ready_to_activate"]):
				bonus_notes.append("★ 立项即激活套装【%s】+%d%%销量" % [String(ps_it["name"]), int(ps_it["bonus_pct"])])
			elif bool(ps_it["already_active"]):
				bonus_notes.append("套装【%s】+%d%%已激活" % [String(ps_it["name"]), int(ps_it["bonus_pct"])])
		if not bonus_notes.is_empty():
			var syn_bar: PanelContainer = PanelContainer.new()
			syn_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(Color("#F2E9D5"), Color("#D4C096"), 9, 4))
			cv.add_child(syn_bar)
			var syn_l: Label = UiWidgets.make_label(" · ".join(bonus_notes), 11, ThemeFactory.COL_AMBER_HOVER, true)
			syn_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			syn_bar.add_child(syn_l)

		# 三轴硬件刻度分配器 + 右侧内嵌工程图纸雷达窗
		var dim_cols: Array = [Color("#467B91"), Color("#3A8264"), Color("#BE8634")]
		var diff_sum: int = 0
		var radar_names: Array = []
		var radar_targets: Array = []
		var rd_split: HBoxContainer = HBoxContainer.new()
		rd_split.add_theme_constant_override("separation", 10)
		cv.add_child(rd_split)

		var sliders_bay: PanelContainer = PanelContainer.new()
		sliders_bay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sliders_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(Color("#EBE5D8"), Color("#CFC6B4"), 10, 5))
		rd_split.add_child(sliders_bay)
		var sliders_v: VBoxContainer = VBoxContainer.new()
		sliders_v.add_theme_constant_override("separation", 4)
		sliders_bay.add_child(sliders_v)

		for i in range(mini(3, dims.size())):
			var d_it: Dictionary = dims[i]
			var mw: int = int(d_it["weight"])
			var my_f: int = int(focus_alloc[i])
			diff_sum += absi(my_f - mw)
			radar_names.append(String(d_it["name"]))
			radar_targets.append(mw)

			var dr: HBoxContainer = HBoxContainer.new()
			dr.add_theme_constant_override("separation", 6)
			sliders_v.add_child(dr)
			var dl: Label = UiWidgets.make_label("%s(标%d)" % [String(d_it["name"]), mw], 12, ThemeFactory.COL_TEXT, true)
			dl.custom_minimum_size = Vector2(118, 0)
			dr.add_child(dl)

			var b_m: Button = Button.new()
			b_m.text = "−"
			b_m.custom_minimum_size = Vector2(26, 22)
			UiWidgets.style_console_key(b_m, false, ThemeFactory.COL_GOLD, true)
			b_m.add_theme_font_size_override("font_size", 14)
			b_m.disabled = my_f <= 1
			var di: int = i
			b_m.pressed.connect(func() -> void: on_adjust_focus.call(di, -1))
			dr.add_child(b_m)

			dr.add_child(UiWidgets.SegmentedPipMeter.new(my_f, 8, dim_cols[i], mw))

			var b_p: Button = Button.new()
			b_p.text = "+"
			b_p.custom_minimum_size = Vector2(26, 22)
			UiWidgets.style_console_key(b_p, false, ThemeFactory.COL_GOLD, true)
			b_p.add_theme_font_size_override("font_size", 14)
			b_p.disabled = my_f >= 8
			b_p.pressed.connect(func() -> void: on_adjust_focus.call(di, 1))
			dr.add_child(b_p)

			var vl: Label = UiWidgets.make_label("%d/8" % my_f, 12, dim_cols[i].darkened(0.20), true)
			vl.custom_minimum_size = Vector2(30, 0)
			vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			dr.add_child(vl)

		var grade_s: String = "S 级 · 完美契合" if diff_sum == 0 else ("A 级 · 精准切入" if diff_sum <= 2 else "B 级 · 差异定位")
		var grade_c: Color = ThemeFactory.COL_GREEN_DARK if diff_sum <= 2 else ThemeFactory.COL_AMBER_HOVER
		var f0_p: int = int(focus_alloc[0]) if focus_alloc.size() > 0 else 4
		var f1_p: int = int(focus_alloc[1]) if focus_alloc.size() > 1 else 3
		var f2_p: int = int(focus_alloc[2]) if focus_alloc.size() > 2 else 3
		var pos_tag: String = "均衡主流"
		if f0_p >= 5:
			pos_tag = "爆款易用(首销+%d%%)" % int(round(clampf(float(f0_p - 4) * 5.5, 0.0, 18.0)))
		elif f1_p >= 5:
			pos_tag = "性能旗舰(溢价+%d%%)" % int(round(clampf(float(f1_p - 4) * 4.0, 0.0, 14.0)))
		elif f2_p >= 5:
			pos_tag = "长寿品质(寿命+%d月)" % mini(14, (f2_p - 4) * 4)

		var fit_row: HBoxContainer = HBoxContainer.new()
		fit_row.add_theme_constant_override("separation", 6)
		sliders_v.add_child(fit_row)
		var pred_info: Label = UiWidgets.make_label("%s · %s" % [grade_s, pos_tag], 11, grade_c, true)
		pred_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pred_info.clip_text = true
		fit_row.add_child(pred_info)
		if on_set_focus.is_valid() and radar_targets.size() >= 3:
			var b_fit: Button = Button.new()
			b_fit.text = "一键贴合主流"
			b_fit.custom_minimum_size = Vector2(92, 22)
			UiWidgets.style_console_key(b_fit, false, ThemeFactory.COL_AMBER, true)
			var tgt_copy: Array = [int(radar_targets[0]), int(radar_targets[1]), int(radar_targets[2])]
			b_fit.pressed.connect(func() -> void: on_set_focus.call(tgt_copy))
			fit_row.add_child(b_fit)

		var radar_scope: PanelContainer = PanelContainer.new()
		radar_scope.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(Color("#E6E0D3"), Color("#CFC6B4"), 2, 2))
		rd_split.add_child(radar_scope)
		var radar: UiWidgets.SpecRadarChart = UiWidgets.SpecRadarChart.new(radar_names, radar_targets, focus_alloc)
		radar.custom_minimum_size = Vector2(170, 102)
		radar_scope.add_child(radar)

		# 市场调研简报 + 战术拨档区（预算档位 / 技术路线 / 主程切换 / 前代退役）
		var fc_lbl: Label = UiWidgets.make_label("赛道调研：%s" % String(fc.get("market_hint", "当前赛道可正常切入。")), 11, ThemeFactory.COL_GREEN_DARK if bool(fc.get("beat_top", true)) else ThemeFactory.COL_AMBER_HOVER)
		fc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(fc_lbl)

		var tac_bay: PanelContainer = PanelContainer.new()
		tac_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(Color("#EBE5D8"), Color("#CFC6B4"), 9, 4))
		cv.add_child(tac_bay)
		var tac_v: VBoxContainer = VBoxContainer.new()
		tac_v.add_theme_constant_override("separation", 3)
		tac_bay.add_child(tac_v)

		var sw_row1: HFlowContainer = HFlowContainer.new()
		sw_row1.add_theme_constant_override("h_separation", 6)
		sw_row1.add_theme_constant_override("v_separation", 4)
		tac_v.add_child(sw_row1)
		sw_row1.add_child(UiWidgets.make_label("投入档位：", 11, ThemeFactory.COL_TEXT_SUB, true))
		var tier_short: Array = ["精简0.75×", "标准1.0×", "重金1.55×"]
		for bti in range(OperationsSim.BUDGET_TIERS.size()):
			var bt_d: Dictionary = OperationsSim.BUDGET_TIERS[bti]
			var b_bt: Button = Button.new()
			b_bt.text = ("● " if eff_budget_tier == bti else "") + String(tier_short[bti])
			b_bt.tooltip_text = "%s：%s" % [String(bt_d["name"]), String(bt_d["desc"])]
			b_bt.custom_minimum_size = Vector2(74, 24)
			UiWidgets.style_console_key(b_bt, eff_budget_tier == bti, ThemeFactory.COL_GOLD, true)
			b_bt.add_theme_font_size_override("font_size", 11)
			var bti_cap: int = bti
			if on_select_budget.is_valid():
				b_bt.pressed.connect(func() -> void: on_select_budget.call(bti_cap))
			sw_row1.add_child(b_bt)

		sw_row1.add_child(UiWidgets.make_v_divider(Color(0.55, 0.50, 0.40, 0.30), 16))
		sw_row1.add_child(UiWidgets.make_label("技术路线：", 11, ThemeFactory.COL_TEXT_SUB, true))
		for rti in range(OperationsSim.RD_ROUTES.size()):
			var rt_d: Dictionary = OperationsSim.RD_ROUTES[rti]
			var b_rt: Button = Button.new()
			b_rt.text = ("● " if eff_route == rti else "") + String(rt_d["name"])
			b_rt.tooltip_text = String(rt_d["desc"])
			b_rt.custom_minimum_size = Vector2(66, 24)
			UiWidgets.style_console_key(b_rt, eff_route == rti, ThemeFactory.COL_PRIMARY, true)
			b_rt.add_theme_font_size_override("font_size", 11)
			var rti_cap: int = rti
			if on_select_route.is_valid():
				b_rt.pressed.connect(func() -> void: on_select_route.call(rti_cap))
			sw_row1.add_child(b_rt)

		var lead_row: HFlowContainer = HFlowContainer.new()
		lead_row.add_theme_constant_override("h_separation", 7)
		lead_row.add_theme_constant_override("v_separation", 4)
		tac_v.add_child(lead_row)
		lead_row.add_child(UiWidgets.make_label("项目主程：", 11, ThemeFactory.COL_TEXT_SUB, true))
		if lead_member.is_empty():
			lead_row.add_child(UiWidgets.make_label("研发室暂无工程师（请先招募）", 11, ThemeFactory.COL_RED_DARK, true))
		else:
			var role_ok: bool = String(lead_member.get("role", "")) == kind_s
			var spec_ok: bool = TalentSim.is_lead_category_specialist(lead_member, sel_cid)
			var lead_bonus_s: String = (" · 专精+3品" if spec_ok else "") + (" · 对口+4品" if role_ok else "")
			lead_row.add_child(UiWidgets.make_label("%s（技%d%s）" % [String(lead_member.get("name", "")), int(lead_member.get("tech_skill", 60)), lead_bonus_s], 11, ThemeFactory.COL_GREEN_DARK if (role_ok or spec_ok) else ThemeFactory.COL_TEXT, true))
			if lab_staff.size() > 1:
				var b_pick: Button = Button.new()
				b_pick.text = "切换主程 →"
				b_pick.custom_minimum_size = Vector2(82, 22)
				UiWidgets.style_console_key(b_pick, false, ThemeFactory.COL_GOLD, true)
				var nxt_lead: int = _next_staff_id(lab_staff, eff_lead_id)
				b_pick.pressed.connect(func() -> void: on_select_lead.call(nxt_lead))
				lead_row.add_child(b_pick)

		var cb_ret_ref: CheckBox = null
		if has_pred:
			var cb_ret: CheckBox = CheckBox.new()
			cb_ret_ref = cb_ret
			cb_ret.text = "前代老品自动退役换代"
			cb_ret.button_pressed = retire_prev
			cb_ret.focus_mode = Control.FOCUS_NONE
			cb_ret.add_theme_font_size_override("font_size", 11)
			var cb_n_sb: StyleBoxFlat = ThemeFactory.make_box(Color("#F3EFE5"), Color("#C9C0AE"), 5, 1, 8, 2, 0)
			var cb_h_sb: StyleBoxFlat = ThemeFactory.make_box(Color("#E8E2D4"), Color("#A89E8B"), 5, 1, 8, 2, 0)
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
			lead_row.add_child(cb_ret)

		# 底部立项启动杠杆栏（暖纸铭牌输入框 + 柔和鼠尾草绿启动主按钮）
		var launch_row: HBoxContainer = HBoxContainer.new()
		launch_row.add_theme_constant_override("separation", 10)
		cv.add_child(launch_row)
		rd_name_edit = LineEdit.new()
		rd_name_edit.text = name_draft
		rd_name_edit.placeholder_text = "自定义产品代号（留空按时代自动命名）"
		rd_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rd_name_edit.add_theme_stylebox_override("normal", UiWidgets.make_recessed_bay(Color("#FAF7F0"), Color("#C4BAA7"), 10, 6))
		rd_name_edit.add_theme_stylebox_override("focus", UiWidgets.make_recessed_bay(Color("#FFFDF9"), ThemeFactory.COL_PRIMARY, 10, 6))
		rd_name_edit.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
		rd_name_edit.add_theme_color_override("font_placeholder_color", ThemeFactory.COL_MUTED)
		rd_name_edit.add_theme_color_override("caret_color", ThemeFactory.COL_PRIMARY)
		rd_name_edit.text_changed.connect(func(nt: String) -> void: on_name_changed.call(nt))
		launch_row.add_child(rd_name_edit)

		var go_btn: Button = UiWidgets.make_icon_button("先去招募研发工程师 →" if lab_staff.is_empty() else "立项启动研发（%s）" % ThemeFactory.fmt_money(eff_dev_cost), "research", 214)
		if lab_staff.is_empty() and on_goto_hire.is_valid():
			ThemeFactory.style_role_button(go_btn, "gold", 6)
			go_btn.tooltip_text = "研发实验室当前暂无技术人员，点击直接前往【海淀人才市场】招募研发工程师"
			go_btn.pressed.connect(func() -> void: on_goto_hire.call())
		else:
			ThemeFactory.style_role_button(go_btn, "positive", 6)
			UiWidgets.apply_affordability(go_btn, state.cash, eff_dev_cost)
			on_guide_pulse.call(go_btn, "start_project")
			var edit_ref: LineEdit = rd_name_edit
			var ret_cap: bool = retire_prev and has_pred
			var bt_launch: int = eff_budget_tier
			var rt_launch: int = eff_route
			go_btn.pressed.connect(func() -> void:
				var nm: String = edit_ref.text if is_instance_valid(edit_ref) else name_draft
				var eff_retire: bool = (cb_ret_ref.button_pressed if is_instance_valid(cb_ret_ref) else ret_cap) and has_pred
				var res_rd: Dictionary = OperationsSim.start_project(state, data, sel_cid, nm, focus_alloc, eff_lead_id, eff_retire, bt_launch, rt_launch)
				if bool(res_rd.get("ok", false)):
					on_clear_draft.call()
				on_notify.call(res_rd)
			)
		launch_row.add_child(go_btn)

	return rd_name_edit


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
	sv.add_child(UiWidgets.make_label("自研产品族谱总览：在售 %d 款 · 历史累计发布 %d 款 · 生效专利授权 %d 份（月收版税 %s）" % [
		state.own_products.size(),
		state.total_own_products_launched,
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
		ev.add_child(UiWidgets.make_label("前往【研发立项工坊】打造公司第一款自主知识产权产品！评分 ≥ 72 分即可向友商对外授权核心专利赚取 12 个月躺赢版税，并支持精装典藏改版与 V2/V3 换代升级。", 12, ThemeFactory.COL_TEXT_SUB))
		var b_go: Button = Button.new()
		b_go.text = "前往研发立项工坊 →"
		ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		if on_tab.is_valid():
			b_go.pressed.connect(func() -> void: on_tab.call(0))
		ev.add_child(b_go)
		return

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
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
			Color("#9A4A12") if ci_rt == "leader" else (ThemeFactory.COL_GREEN_DARK if ci_rt == "strong" else (ThemeFactory.COL_RED_DARK if ci_rt == "under_pressure" else ThemeFactory.COL_TEXT_SUB))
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
		vb.add_child(stat_line)

		var act_r: HFlowContainer = HFlowContainer.new()
		act_r.add_theme_constant_override("h_separation", 6)
		act_r.add_theme_constant_override("v_separation", 6)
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
			b_pat.tooltip_text = "向友商对外授权核心专利：立刻到账 %s + 未来 12 个月每月收版税 %s（预计总创收 %s，关系+15，声望+3）" % [
				ThemeFactory.fmt_compact_money(int(offer["upfront"])),
				ThemeFactory.fmt_compact_money(int(offer["monthly_royalty"])),
				ThemeFactory.fmt_compact_money(int(offer["total_est"])),
			]
			ThemeFactory.style_accent_button(b_pat, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 7)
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
			b_sp.tooltip_text = "推送%s维护迭代：评分 +2、生命周期 +8 月、口碑回暖 2 月（+10%%）" % sp_lbl
			ThemeFactory.style_ghost_button(b_sp, ThemeFactory.COL_GREEN_DARK, 7)
			UiWidgets.apply_affordability(b_sp, state.cash, sp_cost)
			b_sp.pressed.connect(func() -> void: on_notify.call(OperationsSim.release_maintenance_patch(state, oid), "unlock"))
		act_r.add_child(b_sp)

		var dos_r: HFlowContainer = HFlowContainer.new()
		dos_r.add_theme_constant_override("h_separation", 6)
		dos_r.add_theme_constant_override("v_separation", 5)
		vb.add_child(dos_r)
		var b_prot: Button = Button.new()
		b_prot.custom_minimum_size = Vector2(0, 26)
		if prot_lv_rd >= 2:
			b_prot.text = "防护/认证已满级 (%s)" % String(prot_drag_rd.get("prot_name", "Lv.2"))
			b_prot.disabled = true
			ThemeFactory.style_ghost_button(b_prot, ThemeFactory.COL_MUTED, 7)
		else:
			var nxt_prot: Dictionary = OperationsSim.protection_tier_info(state, op, prot_lv_rd + 1)
			var p_cost_u: int = int(nxt_prot.get("cost", 5000))
			b_prot.text = "升级%s (%s)" % [String(nxt_prot["name"]), ThemeFactory.fmt_compact_money(p_cost_u)]
			b_prot.tooltip_text = "%s（当前状态：%s）" % [String(nxt_prot["desc"]), String(prot_drag_rd.get("status_label", ""))]
			ThemeFactory.style_ghost_button(b_prot, ThemeFactory.COL_TEAL, 7)
			UiWidgets.apply_affordability(b_prot, state.cash, p_cost_u)
			b_prot.pressed.connect(func() -> void: on_notify.call(OperationsSim.upgrade_product_protection(state, oid), "unlock"))
		dos_r.add_child(b_prot)

		var promo_cd: int = state.turn_index - int(op.get("last_launch_promo_turn", -99))
		var promo_cost: int = MarketSim.launch_event_cost(state, op)
		var b_promo: Button = Button.new()
		b_promo.custom_minimum_size = Vector2(150, 26)
		if promo_cd < 12:
			b_promo.text = "发布会冷却 (%d月)" % (12 - promo_cd)
			b_promo.disabled = true
			ThemeFactory.style_ghost_button(b_promo, ThemeFactory.COL_MUTED, 7)
		else:
			b_promo.text = "办新品发布会 (%s)" % ThemeFactory.fmt_compact_money(promo_cost)
			b_promo.tooltip_text = "DOS 经典新品推介会：热度 +30、3 月热销 +16%%、声望 +2，并现场斩获 1 笔机构大单"
			ThemeFactory.style_accent_button(b_promo, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 7)
			UiWidgets.apply_affordability(b_promo, state.cash, promo_cost)
			b_promo.pressed.connect(func() -> void: on_notify.call(MarketSim.run_product_launch_event(state, data, oid), "unlock"))
		dos_r.add_child(b_promo)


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
		var tp_grid: GridContainer = GridContainer.new()
		tp_grid.columns = 2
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

	var s_grid: GridContainer = GridContainer.new()
	s_grid.columns = 2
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


static func _find_staff_in_list(staff_list: Array, tid: int) -> Dictionary:
	if tid < 0:
		return {}
	for m in staff_list:
		if int(m.get("id", -1)) == tid:
			return m
	return {}


static func _next_staff_id(staff_list: Array, cur_tid: int) -> int:
	if staff_list.is_empty():
		return -1
	for i in range(staff_list.size()):
		if int((staff_list[i] as Dictionary).get("id", -1)) == cur_tid:
			var nxt: Dictionary = staff_list[(i + 1) % staff_list.size()]
			return int(nxt.get("id", -1))
	return int((staff_list[0] as Dictionary).get("id", -1))
