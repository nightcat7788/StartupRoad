class_name ResearchPanel
extends RefCounted

# 研发中心 · 三维权重立项工坊、研发室设施升级、项目主程指派与 V2/V3 换机潮预览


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
	on_clear_draft: Callable
) -> LineEdit:
	var lab: Dictionary = TalentSim.room_power(state, "lab")
	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 12)
	body.add_child(krow)
	var labs: Array = EstateSim.sites_by_role(state, "lab")
	var max_rd: int = EstateSim.max_rd_projects(state)
	krow.add_child(UiWidgets.make_kpi_tile("研发中心据点", "%d 座独立中心" % labs.size() if not labs.is_empty() else "总部初创研发间", ThemeFactory.COL_TEAL if not labs.is_empty() else ThemeFactory.COL_MUTED))
	krow.add_child(UiWidgets.make_kpi_tile("研发团队 / 均分", "%d 人 · %.0f 分" % [int(lab["count"]), float(lab["avg_tech"])], ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("研发提速加成", "+%d%%" % int(round(EstateSim.total_rd_bonus(state) * 100.0)), ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("并行研发槽位", "%d / %d 项" % [state.active_projects.size(), max_rd], ThemeFactory.COL_PURPLE))

	# 顶部研发室设施升级条（Lv.0..3）
	var lab_lvl: int = EstateSim.facility_level(state, "lab")
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var fac_bar: PanelContainer = PanelContainer.new()
	fac_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY.lightened(0.42), 9, 1, 10, 4))
	body.add_child(fac_bar)
	var fhb: HBoxContainer = HBoxContainer.new()
	fhb.add_theme_constant_override("separation", 8)
	fac_bar.add_child(fhb)
	var fac_info_txt: String = "研发室设施 Lv.%d/3 · 速度 +%d%% · 品质 +%d" % [
		lab_lvl,
		int(round(float(fac_b.get("rd_speed_bonus", 0.0)) * 100.0)),
		int(fac_b.get("rd_quality_bonus", 0)),
	]
	var fl_info: Label = UiWidgets.make_label(fac_info_txt, 12, ThemeFactory.COL_PRIMARY_HOVER, true)
	fl_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fhb.add_child(fl_info)
	var b_fac: Button = Button.new()
	b_fac.custom_minimum_size = Vector2(170, 24)
	if lab_lvl >= 3:
		b_fac.text = "研发设施已满级 Lv.3"
		b_fac.disabled = true
		ThemeFactory.style_ghost_button(b_fac, ThemeFactory.COL_MUTED, 8)
	else:
		var next_lvl: int = lab_lvl + 1
		var fac_cost: int = EstateSim.facility_upgrade_cost(state, "lab", next_lvl)
		var lvl_defs: Array = (EstateSim.FACILITY_DEFS["lab"] as Dictionary)["levels"]
		var next_def: Dictionary = lvl_defs[next_lvl - 1]
		b_fac.text = "升级 Lv.%d「%s」(%s)" % [next_lvl, String(next_def.get("name", "设施")), ThemeFactory.fmt_compact_money(fac_cost)]
		b_fac.tooltip_text = String(next_def.get("desc", ""))
		ThemeFactory.style_accent_button(b_fac, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
		UiWidgets.apply_affordability(b_fac, state.cash, fac_cost)
		b_fac.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_office_facility(state, "lab"), "unlock"))
	fhb.add_child(b_fac)

	# 收集在职研发人员供项目主程切换
	var lab_staff: Array = []
	for m in state.staff:
		if String(m.get("room", "")) == "lab":
			lab_staff.append(m)

	# 在研项目列表（含项目主程徽章与快捷换人）
	for proj in state.active_projects:
		var pc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_SOFT)
		body.add_child(pc)
		var pv: VBoxContainer = VBoxContainer.new()
		pv.add_theme_constant_override("separation", 6)
		pc.add_child(pv)
		var th: HBoxContainer = HBoxContainer.new()
		th.add_theme_constant_override("separation", 8)
		pv.add_child(th)
		var pl: Label = UiWidgets.make_label("正在研发：%s（%s）" % [String(proj["name"]), String(proj["category_name"])], 15, ThemeFactory.COL_TEXT, true)
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(pl)

		var p_lead_id: int = int(proj.get("lead_talent_id", -1))
		var p_lead_m: Dictionary = _find_staff_in_list(lab_staff, p_lead_id)
		var p_lead_txt: String = "主程：%s（技%d）" % [String(p_lead_m.get("name", "")), int(p_lead_m.get("tech_skill", 60))] if not p_lead_m.is_empty() else "主程：未指派"
		th.add_child(UiWidgets.make_badge(p_lead_txt, ThemeFactory.COL_AMBER_SOFT if not p_lead_m.is_empty() else ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_AMBER_HOVER if not p_lead_m.is_empty() else ThemeFactory.COL_MUTED))

		if lab_staff.size() > 1 or (lab_staff.size() == 1 and p_lead_m.is_empty()):
			var b_sw: Button = Button.new()
			b_sw.text = "换主程 →" if not p_lead_m.is_empty() else "指派主程"
			b_sw.custom_minimum_size = Vector2(78, 24)
			b_sw.add_theme_font_size_override("font_size", 11)
			ThemeFactory.style_ghost_button(b_sw, ThemeFactory.COL_PRIMARY, 7)
			var proj_id_cap: int = int(proj.get("id", -1))
			var nxt_tid: int = _next_staff_id(lab_staff, p_lead_id)
			b_sw.pressed.connect(func() -> void: on_notify.call(OperationsSim.assign_project_lead(state, proj_id_cap, nxt_tid)))
			th.add_child(b_sw)

		th.add_child(UiWidgets.make_badge("%d%%" % int(round(float(proj["progress"]))), ThemeFactory.COL_PRIMARY, Color.WHITE))
		var pb: ProgressBar = ProgressBar.new()
		pb.value = float(proj["progress"])
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 12)
		pv.add_child(pb)

	# 交互式三维立项工坊
	var avail_cats: Array = OperationsSim.available_categories(state, data)
	var craft: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN, ThemeFactory.COL_SURFACE)
	body.add_child(craft)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	craft.add_child(cv)
	cv.add_child(UiWidgets.make_label("新产品立项工坊（已解锁 %d / %d 赛道 · 选赛道 → 指派主程 → 调配三轴权重）" % [avail_cats.size(), data.categories.size()], 13, ThemeFactory.COL_TEXT, true))

	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 4)
	cv.add_child(flow)

	for c in avail_cats:
		var cid: int = int(c["id"])
		var cb: Button = Button.new()
		cb.text = String(c["name"])
		cb.custom_minimum_size = Vector2(0, 26)
		if selected_cat == cid:
			ThemeFactory.style_accent_button(cb, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
		else:
			ThemeFactory.style_ghost_button(cb, ThemeFactory.COL_PRIMARY, 8)
		cb.pressed.connect(func() -> void: on_select_cat.call(cid))
		flow.add_child(cb)

	var rd_name_edit: LineEdit = null
	var sel_cat: Dictionary = data.categories_by_id.get(selected_cat, avail_cats[0] if not avail_cats.is_empty() else {})
	if not sel_cat.is_empty():
		var sel_cid: int = int(sel_cat["id"])
		var dims: Array = sel_cat.get("dims", [])
		var mkt_ci: Dictionary = MarketSim.category_market_info(state, data, sel_cid)
		var pred: Dictionary = OperationsSim.predecessor_preview(state, sel_cid)
		var has_pred: bool = bool(pred.get("has_predecessor", false))

		# 紧凑单行赛道指标 + 代际底蕴预览（确保 1366x768 下立项 CTA 完整露出首屏）
		var stat_bar_row: HBoxContainer = HBoxContainer.new()
		stat_bar_row.add_theme_constant_override("separation", 8)
		cv.add_child(stat_bar_row)
		stat_bar_row.add_child(UiWidgets.make_product_thumb(sel_cid, 44, ThemeFactory.COL_PRIMARY_SOFT))
		var meta_v: VBoxContainer = VBoxContainer.new()
		meta_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_v.add_theme_constant_override("separation", 3)
		stat_bar_row.add_child(meta_v)
		var meta_top: HBoxContainer = HBoxContainer.new()
		meta_top.add_theme_constant_override("separation", 8)
		meta_v.add_child(meta_top)
		meta_top.add_child(UiWidgets.make_badge("预算 %s" % ThemeFactory.fmt_compact_money(int(sel_cat["dev_cost"])), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		meta_top.add_child(UiWidgets.make_badge("周期 %d月" % int(sel_cat["dev_months"]), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT))
		meta_top.add_child(UiWidgets.make_badge("基准 ¥%d" % int(sel_cat["base_unit_price"]), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		meta_top.add_child(UiWidgets.make_badge("容量 %d · %s" % [int(mkt_ci["capacity"]), String(mkt_ci["badge"])], ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		var meta_bot: HBoxContainer = HBoxContainer.new()
		meta_bot.add_theme_constant_override("separation", 6)
		meta_v.add_child(meta_bot)
		meta_bot.add_child(UiWidgets.make_badge(
			"代际迭代 V%d" % int(pred.get("next_version", 1)) if has_pred else "初代 V1.0",
			ThemeFactory.COL_AMBER_HOVER if has_pred else ThemeFactory.COL_PRIMARY,
			Color.WHITE
		))
		var pred_lbl: Label = UiWidgets.make_label(String(pred.get("badge", "初代全新立项（V1.0）")), 11, ThemeFactory.COL_TEXT if has_pred else ThemeFactory.COL_MUTED, has_pred)
		pred_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meta_bot.add_child(pred_lbl)

		# 3 项可调研发侧重行 + 右侧实时三轴雷达图
		var dim_cols: Array = [ThemeFactory.COL_PRIMARY, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_PURPLE]
		var diff_sum: int = 0
		var radar_names: Array = []
		var radar_targets: Array = []
		var rd_split: HBoxContainer = HBoxContainer.new()
		rd_split.add_theme_constant_override("separation", 12)
		cv.add_child(rd_split)
		var sliders_v: VBoxContainer = VBoxContainer.new()
		sliders_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sliders_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sliders_v.add_theme_constant_override("separation", 3)
		rd_split.add_child(sliders_v)

		for i in range(mini(3, dims.size())):
			var d_it: Dictionary = dims[i]
			var mw: int = int(d_it["weight"])
			var my_f: int = int(focus_alloc[i])
			diff_sum += absi(my_f - mw)
			radar_names.append(String(d_it["name"]))
			radar_targets.append(mw)

			var dr: HBoxContainer = HBoxContainer.new()
			dr.add_theme_constant_override("separation", 8)
			sliders_v.add_child(dr)
			var dl: Label = UiWidgets.make_label("%s（市场权重 %d）" % [String(d_it["name"]), mw], 12, ThemeFactory.COL_TEXT, true)
			dl.custom_minimum_size = Vector2(168, 0)
			dr.add_child(dl)

			var b_m: Button = Button.new()
			b_m.text = "−"
			b_m.custom_minimum_size = Vector2(30, 24)
			b_m.add_theme_font_size_override("font_size", 15)
			b_m.add_theme_font_override("font", ThemeFactory.get_bold_font())
			b_m.add_theme_stylebox_override("normal", ThemeFactory.make_bevel_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 7, 2, 4, 1, 1))
			b_m.add_theme_stylebox_override("hover", ThemeFactory.make_bevel_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY, 7, 2, 4, 1, 2))
			b_m.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
			b_m.disabled = my_f <= 1
			var di: int = i
			b_m.pressed.connect(func() -> void: on_adjust_focus.call(di, -1))
			dr.add_child(b_m)

			var bar: ProgressBar = ProgressBar.new()
			bar.max_value = 8.0
			bar.value = float(my_f)
			bar.show_percentage = false
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.custom_minimum_size = Vector2(0, 12)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(dim_cols[i], Color(0, 0, 0, 0), 5, 0, 0, 0))
			dr.add_child(bar)

			var b_p: Button = Button.new()
			b_p.text = "+"
			b_p.custom_minimum_size = Vector2(30, 24)
			b_p.add_theme_font_size_override("font_size", 15)
			b_p.add_theme_font_override("font", ThemeFactory.get_bold_font())
			b_p.add_theme_stylebox_override("normal", ThemeFactory.make_bevel_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 7, 2, 4, 1, 1))
			b_p.add_theme_stylebox_override("hover", ThemeFactory.make_bevel_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY, 7, 2, 4, 1, 2))
			b_p.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
			b_p.disabled = my_f >= 8
			b_p.pressed.connect(func() -> void: on_adjust_focus.call(di, 1))
			dr.add_child(b_p)

			var vl: Label = UiWidgets.make_label("权重 %d / 8（合计 10）" % my_f, 11, dim_cols[i], true)
			vl.custom_minimum_size = Vector2(114, 0)
			dr.add_child(vl)

		var radar: UiWidgets.SpecRadarChart = UiWidgets.SpecRadarChart.new(radar_names, radar_targets, focus_alloc)
		radar.custom_minimum_size = Vector2(160, 112)
		rd_split.add_child(radar)

		var grade_s: String = "S 级 · 完美契合市场需求" if diff_sum == 0 else ("A 级 · 精准切入" if diff_sum <= 2 else "B 级 · 偏离主流卖点")
		var grade_c: Color = ThemeFactory.COL_GREEN_DARK if diff_sum <= 2 else ThemeFactory.COL_AMBER_HOVER
		var kind_s: String = String(sel_cat.get("kind", "software"))
		var is_hw_sel: bool = kind_s == "hardware"
		var kind_hint: String = "[硬件赛道 · 建议在工业基地建【工厂】低价量产]" if is_hw_sel else "[软件赛道 · 上市后可在【卖场】直接压盘分发]"
		cv.add_child(UiWidgets.make_label("%s  ·  当前三维投入预测：%s" % [kind_hint, grade_s], 12, grade_c, true))

		# 项目主程选择器 + 前代老品自动退役换代选项
		var lead_member: Dictionary = _find_staff_in_list(lab_staff, lead_id)
		if lead_member.is_empty():
			lead_member = TalentSim.best_rd_lead(state, kind_s)
		var eff_lead_id: int = int(lead_member.get("id", -1))

		var lead_row: HBoxContainer = HBoxContainer.new()
		lead_row.add_theme_constant_override("separation", 8)
		cv.add_child(lead_row)
		lead_row.add_child(UiWidgets.make_label("项目主程：", 12, ThemeFactory.COL_TEXT_SUB, true))
		if lead_member.is_empty():
			lead_row.add_child(UiWidgets.make_badge("研发室暂无工程师（请先招募研发人才）", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		else:
			var role_ok: bool = String(lead_member.get("role", "")) == kind_s
			var lead_badge_txt: String = "%s（技%d%s）" % [
				String(lead_member.get("name", "")),
				int(lead_member.get("tech_skill", 60)),
				" · 专业对口+4品" if role_ok else "",
			]
			lead_row.add_child(UiWidgets.make_badge(lead_badge_txt, ThemeFactory.COL_GREEN_SOFT if role_ok else ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_GREEN_DARK if role_ok else ThemeFactory.COL_PRIMARY))
			if lab_staff.size() > 1:
				var b_pick: Button = Button.new()
				b_pick.text = "切换主程 →"
				b_pick.custom_minimum_size = Vector2(88, 26)
				b_pick.add_theme_font_size_override("font_size", 11)
				ThemeFactory.style_ghost_button(b_pick, ThemeFactory.COL_PRIMARY, 7)
				var nxt_lead: int = _next_staff_id(lab_staff, eff_lead_id)
				b_pick.pressed.connect(func() -> void: on_select_lead.call(nxt_lead))
				lead_row.add_child(b_pick)

		var lead_spc: Control = Control.new()
		lead_spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lead_row.add_child(lead_spc)

		if has_pred:
			var cb_ret: CheckBox = CheckBox.new()
			cb_ret.text = "前代老品自动退役换代"
			cb_ret.button_pressed = retire_prev
			cb_ret.add_theme_font_size_override("font_size", 12)
			cb_ret.add_theme_color_override("font_color", ThemeFactory.COL_TEXT_SUB)
			cb_ret.toggled.connect(func(on_v: bool) -> void: on_toggle_retire.call(on_v))
			lead_row.add_child(cb_ret)

		var launch_row: HBoxContainer = HBoxContainer.new()
		launch_row.add_theme_constant_override("separation", 12)
		cv.add_child(launch_row)
		rd_name_edit = LineEdit.new()
		rd_name_edit.text = name_draft
		rd_name_edit.placeholder_text = "输入自定义新品名称（留空则自动按公司名+版本命名）"
		rd_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rd_name_edit.text_changed.connect(func(nt: String) -> void: on_name_changed.call(nt))
		launch_row.add_child(rd_name_edit)

		var go_btn: Button = UiWidgets.make_icon_button("立项启动研发（%s）" % ThemeFactory.fmt_money(int(sel_cat["dev_cost"])), "research", 210)
		ThemeFactory.style_accent_button(go_btn, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
		UiWidgets.apply_affordability(go_btn, state.cash, int(sel_cat["dev_cost"]))
		on_guide_pulse.call(go_btn, "start_project")
		var edit_ref: LineEdit = rd_name_edit
		var ret_cap: bool = retire_prev and has_pred
		go_btn.pressed.connect(func() -> void:
			var nm: String = edit_ref.text if is_instance_valid(edit_ref) else name_draft
			var res_rd: Dictionary = OperationsSim.start_project(state, data, sel_cid, nm, focus_alloc, eff_lead_id, ret_cap)
			if bool(res_rd.get("ok", false)):
				on_clear_draft.call()
			on_notify.call(res_rd)
		)
		launch_row.add_child(go_btn)

	var up_cats: Array = OperationsSim.upcoming_categories(state, data, 4)
	if not up_cats.is_empty():
		var up_parts: Array = []
		for uc in up_cats:
			up_parts.append("%d年%02d月 解锁【%s】" % [int(uc["unlock_year"]), int(uc["unlock_m"]), String(uc["name"]).split("/")[0]])
		var uc_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(uc_card)
		var ulbl: Label = UiWidgets.make_label("未来技术演进预告：" + "  ·  ".join(up_parts), 12, ThemeFactory.COL_MUTED)
		ulbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		uc_card.add_child(ulbl)

	return rd_name_edit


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
