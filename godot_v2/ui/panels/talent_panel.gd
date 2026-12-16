class_name TalentPanel
extends RefCounted

# 中关村人才招聘与友商名将录（从 GamePanels 随需抽离，消除 16 名传奇/10 名专才硬截断并接入统一支付能力置灰）

# ---------------------------------------------------------------------------
# V2.8 设计稿 #06「海淀人才中心 · 在职核心团队」补齐：筛选芯片行 / 排序下拉 / 分页页脚
# 部门归属取自 state.staff 成员字典的 room 键（lab 研发 / sales 销售 / mgmt 管理）。
# 已核对 core/game_state.gd 与 core/npc_event_sim.gd 的建员代码：staff 字典中
# 只有 room，没有 dept/department 字段，故以 room 作部门分组依据。
# ---------------------------------------------------------------------------
const LOW_LOYALTY_THRESHOLD: int = 60
# 每页 4 人（对照设计稿「1/4」= 14 人 ÷ 4）
const PAGE_SIZE_DESKTOP: int = 4
const PAGE_SIZE_TOUCH: int = 4

# 对照设计稿 #06：卡片姓名右侧的部门色标（真实分组键 = staff.room / 职能默认部门）
const _DEPT_LABELS: Dictionary = {
	"lab": "研发部",
	"sales": "销售部",
	"mgmt": "管理部",
}

# 排序下拉可选项：id 与下拉项下标一一对应
const SORT_OPTIONS: Array = [
	{"id": "default", "label": "默认排序"},
	{"id": "loyalty_asc", "label": "忠诚度升序 ↑"},
	{"id": "tech_desc", "label": "技术能力降序 ↓"},
	{"id": "salary_desc", "label": "月薪降序 ↓"},
	{"id": "combo_desc", "label": "综合能力降序 ↓"},
]

# 面板级视图状态（筛选/排序/分页），切换筛选或排序时页码归零
static var dept_filter: String = "all"
static var sort_mode: String = "default"
static var page_index: int = 0
static var mkt_page_index: int = 0
static var leg_page_index: int = 0
const MARKET_PAGE_SIZE: int = 4


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	active_tab: int,
	on_tab: Callable,
	on_notify: Callable,
	on_open_chat: Callable,
	on_guide_pulse: Callable,
	on_open_poach: Callable = Callable()
) -> void:
	var mkt_cands: Array = TalentSim.market_candidates(state, data)
	var leg_cands: Array = TalentSim.rival_legends(state, data)

	var mgmt_b: Dictionary = TalentSim.mgmt_bonus_summary(state)
	# V2.8 统一三段式 SegmentedTabBar（对照 #06 海淀人才中心顶部先分流页签，再展示精简设施与KPI工具条）
	body.add_child(UiWidgets.make_segmented_tab_bar([
		{"id": 0, "label": "在职核心团队 (%d)" % state.staff.size(), "icon": "talent", "accent": ThemeFactory.COL_PRIMARY},
		{"id": 1, "label": "海淀人才市场 · 直招 (%d)" % (state.generic_candidates.size() + mkt_cands.size()), "icon": "company", "accent": ThemeFactory.COL_AGENCY},
		{"id": 2, "label": "友商名将录 · 挖角 (%d)" % leg_cands.size(), "icon": "trophy", "accent": ThemeFactory.COL_GOLD},
	], active_tab, func(sel_idx: Variant) -> void:
		on_tab.call(int(sel_idx))
	, ThemeFactory.COL_PRIMARY))

	# 紧凑一体化团队脉搏与管理设施工具条（收拢原先双层厚重顶栏，为双列人才卡片腾出黄金首屏高度）
	var mgmt_lvl: int = EstateSim.facility_level(state, "mgmt")
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var mfac_bar: PanelContainer = PanelContainer.new()
	mfac_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 9, 4))
	body.add_child(mfac_bar)
	var mfhb: HFlowContainer = HFlowContainer.new()
	mfhb.add_theme_constant_override("h_separation", 8)
	mfhb.add_theme_constant_override("v_separation", 5)
	mfac_bar.add_child(mfhb)
	var fac_disc_v: int = int(round(float(fac_b.get("fixed_cost_discount", 0.0)) * 100.0))
	var mgmt_disc_v: int = int(round(float(mgmt_b.get("cost_discount", 0.0)) * 100.0))
	var tot_disc_v: int = fac_disc_v + mgmt_disc_v
	var mf_lbl: Label = UiWidgets.make_label("工位 %d/%d  ·  月薪 %s  ·  研发%d/销售%d/管理%d  ·  行政Lv.%d(降本-%d%% · 托管%d款)" % [
		state.staff.size(),
		EstateSim.total_staff_capacity(state),
		ThemeFactory.fmt_money(TalentSim.total_monthly_payroll(state)),
		int(TalentSim.room_power(state, "lab")["count"]),
		int(TalentSim.room_power(state, "sales")["count"]),
		int(mgmt_b.get("count", 0)),
		mgmt_lvl,
		tot_disc_v,
		int(mgmt_b.get("auto_ops_cap", 3)),
	], 12, ThemeFactory.COL_TEXT, true)
	mf_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mfhb.add_child(mf_lbl)

	var b_mfac: Button = Button.new()
	b_mfac.custom_minimum_size = Vector2(154, ThemeFactory.eff_btn_height(28.0))
	if mgmt_lvl >= 3:
		b_mfac.text = "管理部设施 Lv.3满"
		b_mfac.disabled = true
		ThemeFactory.style_ghost_button(b_mfac, ThemeFactory.COL_MUTED, 7)
	else:
		var m_next: int = mgmt_lvl + 1
		var m_cost: int = EstateSim.facility_upgrade_cost(state, "mgmt", m_next)
		var m_def: Dictionary = ((EstateSim.FACILITY_DEFS["mgmt"] as Dictionary)["levels"] as Array)[m_next - 1]
		b_mfac.text = "升级行政 Lv.%d (%s)" % [m_next, ThemeFactory.fmt_compact_money(m_cost)]
		b_mfac.tooltip_text = "升级「%s」：%s" % [String(m_def.get("name", "设施")), String(m_def.get("desc", ""))]
		# 新手尚未招募首位员工时降级为次级样式，避免亮金按钮抢夺「招入研发」焦点误花启动资金
		if state.staff.is_empty():
			ThemeFactory.style_ghost_button(b_mfac, ThemeFactory.COL_AMBER_HOVER, 7)
		else:
			ThemeFactory.style_role_button(b_mfac, "gold", 7)
		UiWidgets.apply_affordability(b_mfac, state.cash, m_cost)
		b_mfac.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_office_facility(state, "mgmt"), "unlock"))
	mfhb.add_child(b_mfac)
	if not state.staff.is_empty():
		var tb_cost: int = NpcEventSim.team_building_cost(state)
		var b_tb: Button = Button.new()
		b_tb.text = "全员团建 (%s)" % ThemeFactory.fmt_compact_money(tb_cost)
		b_tb.custom_minimum_size = Vector2(118, ThemeFactory.eff_btn_height(28.0))
		b_tb.tooltip_text = "全员忠诚 +10、默契 +%d（每月限 1 次）" % (8 + int(fac_b.get("affection_bonus", 0)))
		ThemeFactory.style_ghost_button(b_tb, ThemeFactory.COL_GREEN_DARK, 7)
		UiWidgets.apply_affordability(b_tb, state.cash, tb_cost)
		b_tb.pressed.connect(func() -> void: on_notify.call(NpcEventSim.team_building_all(state), "fanfare"))
		mfhb.add_child(b_tb)
	var b_qv: Button = Button.new()
	b_qv.text = "免打扰：开" if state.quiet_visitors else "免打扰：关"
	b_qv.custom_minimum_size = Vector2(88, ThemeFactory.eff_btn_height(28.0))
	b_qv.tooltip_text = "开启后跳过常规外部访客与日常建言弹窗（传奇挖角危机仍会立即弹窗提醒）"
	ThemeFactory.style_ghost_button(b_qv, ThemeFactory.COL_AMBER_HOVER if state.quiet_visitors else ThemeFactory.COL_MUTED, 7)
	b_qv.pressed.connect(func() -> void:
		state.quiet_visitors = not state.quiet_visitors
		on_notify.call({"ok": true, "msg": "已开启【常规访客免打扰】：仅在核心员工挖角危机时弹窗提醒！" if state.quiet_visitors else "已关闭【常规访客免打扰】，恢复全部职场访客互动。"}, "click")
	)
	mfhb.add_child(b_qv)

	if active_tab == 0:
		body.add_child(_build_executive_cabinet(state, on_tab, on_notify))
		body.add_child(UiWidgets.make_section_header("在职核心团队", "忠诚度低于 60 的高能人才容易被友商反挖，建议定期谈心或加薪；年满 62 岁将光荣退休"))
		if state.staff.is_empty():
			var e: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
			body.add_child(e)
			var eh: HBoxContainer = HBoxContainer.new()
			eh.add_theme_constant_override("separation", 12)
			e.add_child(eh)
			var el: Label = UiWidgets.make_label("当前尚未招募员工，请先前往【海淀人才市场】签下首批研发与销售骨干！", 13, ThemeFactory.COL_MUTED)
			el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			eh.add_child(el)
			var b_go_m: Button = Button.new()
			b_go_m.text = "前往海淀人才市场 →"
			ThemeFactory.style_accent_button(b_go_m, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			b_go_m.pressed.connect(func() -> void: on_tab.call(1))
			eh.add_child(b_go_m)
		else:
			# 设计稿 #06：筛选芯片行 + 排序下拉（芯片带实时计数，选中态高亮）
			body.add_child(_build_staff_toolbar(state, on_tab))
			var low_loy: Array = TalentSim.low_loyalty_staff(state, LOW_LOYALTY_THRESHOLD)
			if not low_loy.is_empty():
				var low_names: PackedStringArray = PackedStringArray()
				for lm_it in low_loy:
					low_names.append("%s(%d)" % [String((lm_it as Dictionary).get("name", "")), int((lm_it as Dictionary).get("loyalty", 50))])
				var warn_bar: PanelContainer = PanelContainer.new()
				warn_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED, 10, 1, 12, 7))
				body.add_child(warn_bar)
				var whb: HBoxContainer = HBoxContainer.new()
				whb.add_theme_constant_override("separation", 10)
				warn_bar.add_child(whb)
				var wlbl: Label = UiWidgets.make_label("挖角风险预警：有 %d 名员工忠诚度低于 60（%s），可能被竞品高薪挖走！" % [low_loy.size(), "、".join(low_names)], 12, ThemeFactory.COL_RED_DARK, true)
				wlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				wlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				whb.add_child(wlbl)
				var b_stab: Button = Button.new()
				b_stab.text = "一键加薪稳忠 (+12%)"
				b_stab.custom_minimum_size = Vector2(158, 28)
				ThemeFactory.style_accent_button(b_stab, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED, Color.WHITE, 8)
				b_stab.pressed.connect(func() -> void: on_notify.call(TalentSim.stabilize_low_loyalty_staff(state, 60, 0.12), "cash"))
				whb.add_child(b_stab)
			# 真实筛选：部门芯片（研发/销售/管理）与低忠诚预警
			var staff_filtered: Array = []
			for sm in state.staff:
				if _staff_in_filter(sm as Dictionary):
					staff_filtered.append(sm)
			# 真实排序：默认 / 忠诚度升序 / 技术能力降序 / 月薪降序 / 综合能力降序
			_sort_staff(staff_filtered)
			var staff_total: int = staff_filtered.size()
			# 分页切片（对照设计稿「‹ 1/4 ›」：仅渲染当前页，筛选/排序变化时页码已归零）
			_clamp_page(staff_total)
			var staff_pg_size: int = _staff_page_size()
			var staff_pg_start: int = page_index * staff_pg_size
			var staff_pg_end: int = mini(staff_pg_start + staff_pg_size, staff_total)
			var staff_page: Array = staff_filtered.slice(staff_pg_start, staff_pg_end)
			if staff_page.is_empty():
				var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
				body.add_child(empty_c)
				var eh2: HBoxContainer = HBoxContainer.new()
				eh2.add_theme_constant_override("separation", 12)
				empty_c.add_child(eh2)
				var el2: Label = UiWidgets.make_label("当前筛选条件下没有匹配的在职员工（共 %d 人在职），请点击上方「全部部门」芯片查看全部。" % state.staff.size(), ThemeFactory.FONT_BODY, ThemeFactory.COL_MUTED)
				el2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				eh2.add_child(el2)
			else:
				var vp_w_t1: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
				var g1: GridContainer = GridContainer.new()
				g1.columns = ThemeFactory.responsive_grid_columns(vp_w_t1, 2, 430.0)
				g1.add_theme_constant_override("h_separation", 12)
				g1.add_theme_constant_override("v_separation", 7)
				body.add_child(g1)
				for m in staff_page:
					g1.add_child(_build_talent_card(state, data, m, true, on_notify, on_open_chat, on_guide_pulse))
			# 分页页脚：‹ 1/N › + 共 N 个在职员工 + 提示语
			body.add_child(_build_staff_pager(staff_total, on_tab))
	elif active_tab == 1:
		if not state.generic_candidates.is_empty():
			body.add_child(UiWidgets.make_section_header("本月海淀人才招聘会（高忠诚 · 低月薪实用骨干）", "每月自动刷新 4 名高校应届与中关村实干老兵，性价比极高、绝不轻易跳槽"))
			var vp_w_t2: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
			var g_gen: GridContainer = GridContainer.new()
			g_gen.columns = ThemeFactory.responsive_grid_columns(vp_w_t2, 2, 430.0)
			g_gen.add_theme_constant_override("h_separation", 12)
			g_gen.add_theme_constant_override("v_separation", 5)
			body.add_child(g_gen)
			for gc in state.generic_candidates:
				g_gen.add_child(_build_talent_card(state, data, gc, false, on_notify, on_open_chat, on_guide_pulse))

		if not mkt_cands.is_empty():
			var mkt_pg_total: int = maxi(1, int(ceil(float(mkt_cands.size()) / float(MARKET_PAGE_SIZE))))
			mkt_page_index = clampi(mkt_page_index, 0, mkt_pg_total - 1)
			var mkt_start: int = mkt_page_index * MARKET_PAGE_SIZE
			var mkt_page: Array = mkt_cands.slice(mkt_start, mini(mkt_start + MARKET_PAGE_SIZE, mkt_cands.size()))
			body.add_child(UiWidgets.make_section_header("中关村在野专才（直接签约 · 共 %d 位）" % mkt_cands.size(), "具备较强实战经验的自由工程师与销售专才，支付 1 倍月薪即可直接入职"))
			var vp_w_t3: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
			var g_mk: GridContainer = GridContainer.new()
			g_mk.columns = ThemeFactory.responsive_grid_columns(vp_w_t3, 2, 430.0)
			g_mk.add_theme_constant_override("h_separation", 12)
			g_mk.add_theme_constant_override("v_separation", 5)
			body.add_child(g_mk)
			for mc in mkt_page:
				g_mk.add_child(_build_talent_card(state, data, mc, false, on_notify, on_open_chat, on_guide_pulse))
			if mkt_pg_total > 1:
				body.add_child(_build_list_pager(mkt_page_index, mkt_pg_total, MARKET_PAGE_SIZE, mkt_cands.size(), "共 %d 位在野专才" % mkt_cands.size(), "提示：支付 1 倍月薪即可直接签约入职，按年代持续解锁新专才。", func(next_p: int) -> void:
					mkt_page_index = next_p
					on_tab.call(1)
				))

		var tip_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		body.add_child(tip_c)
		var tip_h: HBoxContainer = HBoxContainer.new()
		tip_h.add_theme_constant_override("separation", 10)
		tip_c.add_child(tip_h)
		var tip_l: Label = UiWidgets.make_label("中关村传奇人物（如顾明涛、陆承远、严光华、秦怀先、谢伯川、方凌霄等）皆供职于各自科技公司，不在普通人才市场！", 12, ThemeFactory.COL_TEXT_SUB, true)
		tip_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip_h.add_child(tip_l)
		var b_go_l: Button = Button.new()
		b_go_l.text = "查看友商名将录 (%d) →" % leg_cands.size()
		ThemeFactory.style_accent_button(b_go_l, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		b_go_l.pressed.connect(func() -> void: on_tab.call(2))
		tip_h.add_child(b_go_l)
	else:
		var base_rep_r: int = TalentSim.effective_poach_min_rep(state)
		var leg_sub: String = "常规名将需声望 ≥ %d、殿堂宗师需 ≥ %d（【猎头渗透】免门槛且直赠 +35%% 动心与 5 折违约金）· 须分轮攻心博弈并防范原东家加薪截胡" % [
			base_rep_r,
			base_rep_r + TalentSim.POACH_MASTER_EXTRA_REP,
		]
		body.add_child(UiWidgets.make_section_header("中关村友商在职传奇名将录（共 %d 位现役）" % leg_cands.size(), leg_sub))
		if leg_cands.is_empty():
			var ec: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
			body.add_child(ec)
			ec.add_child(UiWidgets.make_label("当前年代所有已履新传奇名将均已为您效力！", 13, ThemeFactory.COL_MUTED))
		else:
			var leg_pg_total: int = maxi(1, int(ceil(float(leg_cands.size()) / float(MARKET_PAGE_SIZE))))
			leg_page_index = clampi(leg_page_index, 0, leg_pg_total - 1)
			var leg_start: int = leg_page_index * MARKET_PAGE_SIZE
			var leg_page: Array = leg_cands.slice(leg_start, mini(leg_start + MARKET_PAGE_SIZE, leg_cands.size()))
			var vp_w_t4: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
			var g2: GridContainer = GridContainer.new()
			g2.columns = ThemeFactory.responsive_grid_columns(vp_w_t4, 2, 430.0)
			g2.add_theme_constant_override("h_separation", 12)
			g2.add_theme_constant_override("v_separation", 6)
			body.add_child(g2)
			for lc in leg_page:
				g2.add_child(_build_talent_card(state, data, lc, false, on_notify, on_open_chat, on_guide_pulse, on_open_poach))
			if leg_pg_total > 1:
				body.add_child(_build_list_pager(leg_page_index, leg_pg_total, MARKET_PAGE_SIZE, leg_cands.size(), "共 %d 位现役传奇名将" % leg_cands.size(), "提示：可翻页浏览全部现役传奇，无需硬截断即可完整查阅。", func(next_p: int) -> void:
					leg_page_index = next_p
					on_tab.call(2)
				))


static func _build_talent_card(
	state: GameState,
	data: DataLoader,
	m: Dictionary,
	is_hired: bool,
	on_notify: Callable,
	on_open_chat: Callable,
	on_guide_pulse: Callable,
	on_open_poach: Callable = Callable()
) -> PanelContainer:
	var tid: int = int(m["id"])
	var is_leg: bool = bool(m.get("legendary", false))
	var exec_role: String = TalentSim.executive_role_of(state, tid) if (is_hired and is_leg) else ""
	var is_exec: bool = not exec_role.is_empty()
	var exec_def: Dictionary = TalentSim.EXECUTIVE_DEFS.get(exec_role, {}) as Dictionary if is_exec else {}
	var exec_code: String = String(exec_def.get("code", exec_role.to_upper())) if is_exec else ""
	var base_sal: int = int(m.get("monthly_salary", 600))
	var eff_sal: int = TalentSim.effective_monthly_salary(state, m) if is_hired else base_sal
	var loy: int = int(m.get("loyalty", 75))
	var accent: Color = ThemeFactory.COL_RED if (is_hired and loy < 60) else (ThemeFactory.COL_GOLD if is_exec else (ThemeFactory.COL_AMBER if is_leg else ThemeFactory.COL_PRIMARY))
	var card: PanelContainer = UiWidgets.make_card(accent, ThemeFactory.COL_RED_SOFT if (is_hired and loy < 60) else ThemeFactory.COL_SURFACE)
	card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_RED_SOFT if (is_hired and loy < 60) else ThemeFactory.COL_SURFACE, accent, 10, 1, 9, 4, 1))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	card.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vb.add_child(top)

	var av: PanelContainer = UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(m), 38, accent, 8)
	top.add_child(av)

	var nb: VBoxContainer = VBoxContainer.new()
	nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nb)
	# 对照设计稿 #06：姓名右侧挂「研发部 / 销售部 / 管理部」部门色标（设计稿为实心色标 + 白字）
	# 真实来源：在职用 staff.room；未入职候选人用 TalentSim.default_room_for_role(role) 的职能默认部门
	var dept_key: String = String(m.get("room", "")) if is_hired else TalentSim.default_room_for_role(String(m.get("role", "software")))
	if dept_key.is_empty():
		dept_key = "lab"
	var dept_cols: Array = _dept_tag_colors(dept_key)
	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	nb.add_child(name_row)
	var nm_lbl: Label = UiWidgets.make_label("%s（%d岁）" % [String(m["name"]), int(m.get("age", 28))], 16, ThemeFactory.COL_TEXT, true)
	nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(nm_lbl)
	name_row.add_child(UiWidgets.make_badge(String(_DEPT_LABELS.get(dept_key, "研发部")), dept_cols[0], dept_cols[1]))
	var emp_nm: String = String(m.get("employer_name", ""))
	var emp_tl: String = String(m.get("employer_title", "核心高管"))
	var sub_txt: String = String(TalentSim.ROOM_LABELS.get(String(m.get("room", "lab")), "研发室")) if is_hired else (
		"招聘会直招 · 高忠诚" if bool(m.get("is_generic", false)) else (
			"在野专才 · 可直招" if bool(m.get("free_agent", true)) else "现任：%s · %s" % [emp_nm if not emp_nm.is_empty() else "中关村友商", emp_tl]
		)
	)
	nb.add_child(UiWidgets.make_label("%s · 月薪 ¥%d" % [sub_txt, eff_sal], 12, ThemeFactory.COL_RED_DARK if (not is_hired and not bool(m.get("free_agent", true))) else ThemeFactory.COL_MUTED, not is_hired and not bool(m.get("free_agent", true))))
	var t_prof: Dictionary = TalentSim.talent_profile(m)
	var alma_s: String = String(t_prof.get("alma_mater", ""))
	var spec_s: String = String(t_prof.get("specialty_label", ""))
	var ptag_s: String = NpcEventSim.personality_tag(m)
	var bio_line: String = ("%s · %s · %s" % [alma_s, spec_s, ptag_s]) if not alma_s.is_empty() else ptag_s
	var prof_lbl: Label = UiWidgets.make_label(bio_line, 11, ThemeFactory.COL_TEXT_SUB)
	prof_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prof_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prof_lbl.tooltip_text = ("出身：%s · 专攻：%s · %s" % [alma_s, spec_s, ptag_s]) if not alma_s.is_empty() else ptag_s
	nb.add_child(prof_lbl)
	var ltrait: Dictionary = TalentSim.legend_trait_bonus(m)
	if bool(ltrait.get("has_trait", false)) and not String(ltrait.get("label", "")).is_empty():
		var lt_lbl: Label = UiWidgets.make_label("★ " + String(ltrait["label"]), 11, ThemeFactory.COL_GOLD_DARK, true)
		lt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lt_lbl.clip_text = true
		lt_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lt_lbl.tooltip_text = "★ " + String(ltrait["label"])
		nb.add_child(lt_lbl)

	var badge_col: VBoxContainer = VBoxContainer.new()
	badge_col.add_theme_constant_override("separation", 4)
	badge_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(badge_col)
	if is_exec:
		badge_col.add_child(UiWidgets.make_badge(exec_code, ThemeFactory.COL_GOLD, Color.WHITE))
	badge_col.add_child(UiWidgets.make_badge(NpcEventSim.staff_archetype_label(m), ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))
	if is_leg:
		if not is_hired and bool(m.get("employer_acquired", false)):
			badge_col.add_child(UiWidgets.make_badge("已并购可直编", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		elif not is_hired and bool(m.get("poach_discounted", false)):
			badge_col.add_child(UiWidgets.make_badge("5折渗透", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		elif not is_hired and not emp_nm.is_empty():
			var def_l: String = String(m.get("employer_defense_label", "防守稳固"))
			var def_bg: Color = ThemeFactory.COL_RED_SOFT if def_l == "防守严密" else (ThemeFactory.COL_AMBER_SOFT if def_l == "防守稳固" else ThemeFactory.COL_GREEN_SOFT)
			var def_fg: Color = ThemeFactory.COL_RED_DARK if def_l == "防守严密" else (ThemeFactory.COL_AMBER_HOVER if def_l == "防守稳固" else ThemeFactory.COL_GREEN_DARK)
			badge_col.add_child(UiWidgets.make_badge(def_l, def_bg, def_fg))
		else:
			badge_col.add_child(UiWidgets.make_badge("传奇名将", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))

	if not is_hired and not bool(m.get("free_agent", true)) and not bool(m.get("is_generic", false)):
		var pw_t: int = int(m.get("poach_willingness", 0))
		var pa_t: int = int(m.get("poach_alertness", 0))
		var pcd_t: int = int(m.get("poach_cooldown_left", 0))
		if pcd_t > 0:
			badge_col.add_child(UiWidgets.make_badge("冷静期%d月" % pcd_t, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		elif pa_t >= 45:
			badge_col.add_child(UiWidgets.make_badge("警觉%d%%" % pa_t, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		elif pw_t >= TalentSim.POACH_OFFER_MIN_WILLINGNESS:
			badge_col.add_child(UiWidgets.make_badge("可递约", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))

	# 3 项属性统一单列 3 排对齐（无半空行），仅带「跳槽动心」第 4 项的友商在职名将采用 2×2 满格
	var has_poach_bar: bool = (not is_hired) and (not bool(m.get("free_agent", true))) and (not bool(m.get("is_generic", false)))
	var stat_grid: GridContainer = GridContainer.new()
	stat_grid.columns = 2 if has_poach_bar else 1
	stat_grid.add_theme_constant_override("h_separation", 18 if has_poach_bar else 10)
	stat_grid.add_theme_constant_override("v_separation", 1)
	vb.add_child(stat_grid)
	var b_tech: HBoxContainer = UiWidgets.make_stat_bar("技术研发", int(m.get("tech_skill", 70)), 100, ThemeFactory.COL_PRIMARY)
	b_tech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_grid.add_child(b_tech)
	var b_biz: HBoxContainer = UiWidgets.make_stat_bar("商务营销", int(m.get("biz_skill", 70)), 100, ThemeFactory.COL_GREEN_DARK)
	b_biz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_grid.add_child(b_biz)
	if is_hired:
		var aff_bar: HBoxContainer = UiWidgets.make_stat_bar("默契协同", int(m.get("affection", 40)), 100, ThemeFactory.COL_PURPLE)
		aff_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		aff_bar.tooltip_text = "员工与团队协作默契度（0–100）：达到 80 可晋升为核心合伙人，解锁团队全线协作加成。"
		stat_grid.add_child(aff_bar)
	if not is_hired:
		var b_loy: HBoxContainer = UiWidgets.make_stat_bar("团队忠诚", loy, 100, ThemeFactory.COL_RED if loy < 60 else (ThemeFactory.COL_GREEN_DARK if loy >= 80 else ThemeFactory.COL_GOLD))
		b_loy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_grid.add_child(b_loy)
	if has_poach_bar:
		var pw_v: int = int(m.get("poach_willingness", 0))
		var pw_col: Color = ThemeFactory.COL_GREEN_DARK if pw_v >= TalentSim.POACH_OFFER_MIN_WILLINGNESS else (ThemeFactory.COL_AMBER_HOVER if pw_v > 0 else ThemeFactory.COL_MUTED)
		var b_pw: HBoxContainer = UiWidgets.make_stat_bar("跳槽动心", pw_v, 100, pw_col)
		b_pw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_grid.add_child(b_pw)

	if is_hired:
		# 对照设计稿 #06：在职员工展示三列核心凹槽（当前月薪 / 忠诚度 / 在司工龄）+ 加薪稳忠 / 交谈调岗 / 两步防误触解雇
		# 在司月数由 NpcEventSim.step_monthly_growth_and_events 每月累加并随存档保存；当月入职为 1 月
		var tenure_m: int = maxi(1, int(m.get("months_worked", 0)) + 1)
		var tenure_s: String = ("%d年" % (tenure_m / 12)) if tenure_m >= 12 else ("%d月" % tenure_m)
		var loy_tag: String = "低忠预警" if loy < 60 else ("忠诚稳定" if loy >= 80 else "平稳")
		var sal_tip: String = "基础月薪 ¥%d + %s 高管津贴 +%d%% = 实发 ¥%d" % [base_sal, exec_code, int(round(TalentSim.EXECUTIVE_STIPEND_RATE * 100.0)), eff_sal] if is_exec else ("基础月薪 ¥%d" % base_sal)
		vb.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "当前月薪", "value": "¥%d" % eff_sal, "sub": "含+15%津贴" if is_exec else "", "color": ThemeFactory.COL_GOLD_DARK if is_exec else ThemeFactory.COL_TEXT, "tooltip": sal_tip},
			{"label": "忠诚度", "value": "%d [%s]" % [loy, loy_tag], "color": ThemeFactory.COL_RED_DARK if loy < 60 else ThemeFactory.COL_GREEN_DARK},
			{"label": "在司工龄", "value": tenure_s, "color": ThemeFactory.COL_TEXT_SUB},
		], true))

	var brow: HFlowContainer = HFlowContainer.new()
	brow.add_theme_constant_override("h_separation", 6)
	brow.add_theme_constant_override("v_separation", 4)
	vb.add_child(brow)
	if is_hired:
		var raised_now: bool = int(m.get("last_raise_turn", -99)) == state.turn_index
		var b_r: Button = Button.new()
		b_r.text = "已调薪" if raised_now else "加薪稳忠"
		b_r.tooltip_text = "月薪上调 20%（至少 +¥100/月），忠诚度立刻 +14"
		b_r.disabled = raised_now
		ThemeFactory.style_role_button(b_r, "positive", 7)
		b_r.pressed.connect(func() -> void: on_notify.call(TalentSim.raise_salary(state, tid, 0.2)))
		brow.add_child(b_r)

		var b_chat: Button = Button.new()
		b_chat.text = "交谈 / 攻坚"
		ThemeFactory.style_role_button(b_chat, "secondary", 7)
		b_chat.pressed.connect(func() -> void: on_open_chat.call(tid))
		brow.add_child(b_chat)

		var esop_rem: int = maxi(0, int(m.get("esop_until_turn", -1)) - state.turn_index)
		var esop_cost: int = maxi(2000, int(m.get("monthly_salary", 600)) * 3)
		var b_esop: Button = Button.new()
		if esop_rem > 0:
			b_esop.text = "期权(%d月)" % esop_rem
			b_esop.disabled = true
			ThemeFactory.style_ghost_button(b_esop, ThemeFactory.COL_GREEN_DARK, 7)
		else:
			b_esop.text = "期权激励"
			b_esop.tooltip_text = "授予核心骨干期权激励（支出 %s）：忠诚 +20、默契 +15，12 个月免受自然忠诚衰减" % ThemeFactory.fmt_compact_money(esop_cost)
			ThemeFactory.style_ghost_button(b_esop, ThemeFactory.COL_PRIMARY, 7)
			UiWidgets.apply_affordability(b_esop, state.cash, esop_cost)
			b_esop.pressed.connect(func() -> void: on_notify.call(TalentSim.grant_equity_incentive(state, tid), "fanfare"))
		brow.add_child(b_esop)

		var cur_room: String = String(m.get("room", "lab"))
		var moved_now: bool = int(m.get("last_reassign_turn", -99)) == state.turn_index
		if moved_now:
			var b_m: Button = Button.new()
			b_m.text = "已调岗"
			b_m.disabled = true
			ThemeFactory.style_ghost_button(b_m, ThemeFactory.COL_MUTED, 7)
			brow.add_child(b_m)
		else:
			for rk_opt in ["lab", "sales", "mgmt"]:
				var rk_s: String = String(rk_opt)
				if rk_s == cur_room:
					continue
				var b_m: Button = Button.new()
				b_m.text = "调" + ("研发" if rk_s == "lab" else ("销售" if rk_s == "sales" else "管理"))
				b_m.tooltip_text = "调往" + String(TalentSim.ROOM_LABELS.get(rk_s, rk_s))
				ThemeFactory.style_role_button(b_m, "secondary", 7)
				b_m.pressed.connect(func() -> void: on_notify.call(TalentSim.reassign_room(state, tid, rk_s)))
				brow.add_child(b_m)

		if is_leg:
			for rk_ex_v in TalentSim.EXECUTIVE_ORDER:
				var rk_ex: String = String(rk_ex_v)
				var edef: Dictionary = TalentSim.EXECUTIVE_DEFS.get(rk_ex, {}) as Dictionary
				var ecode: String = String(edef.get("code", rk_ex.to_upper()))
				var b_ex: Button = Button.new()
				if exec_role == rk_ex:
					b_ex.text = "卸任%s" % ecode
					b_ex.tooltip_text = "卸任 %s 席位（忠诚 -6，月薪立即恢复原额）" % ecode
					ThemeFactory.style_role_button(b_ex, "gold", 7)
					b_ex.pressed.connect((func(role_s: String) -> void: on_notify.call(TalentSim.dismiss_executive(state, role_s), "click")).bind(rk_ex))
				else:
					var fit_e: Dictionary = TalentSim.executive_fit_info(m, rk_ex)
					var is_fit_e: bool = bool(fit_e.get("matched", false))
					var fit_lbl_e: String = String(fit_e.get("label", "专长契合 100%" if is_fit_e else "跨界暂代 60%"))
					var eff_e: String = String(fit_e.get("effect_summary", ""))
					var occ: Dictionary = TalentSim.executive_member(state, rk_ex)
					var occ_hint: String = ("\n将顶替现任 %s（对方忠诚 -6）" % String(occ.get("name", ""))) if not occ.is_empty() else ""
					b_ex.text = ("★ 任%s" % ecode) if is_fit_e else ("任%s" % ecode)
					b_ex.tooltip_text = "任命为 %s（%s）\n%s\n在任月薪 +15%%，首次/移任忠诚 +12%s" % [ecode, fit_lbl_e, eff_e, occ_hint]
					if is_fit_e:
						ThemeFactory.style_ghost_button(b_ex, ThemeFactory.COL_GOLD_DARK, 7)
					else:
						ThemeFactory.style_role_button(b_ex, "secondary", 7)
					b_ex.pressed.connect((func(t_id: int, role_s: String) -> void: on_notify.call(TalentSim.appoint_executive(state, t_id, role_s), "fanfare")).bind(tid, rk_ex))
				brow.add_child(b_ex)

		var b_fire: Button = UiWidgets.make_confirm_action_button(
			"解雇",
			"确认解雇?",
			func() -> void: on_notify.call(TalentSim.fire_talent(state, tid), "warn"),
			"ghost_danger",
			3.0,
			28.0
		)
		brow.add_child(b_fire)
	else:
		var is_gen: bool = bool(m.get("is_generic", false))
		var is_free: bool = bool(m.get("free_agent", true))
		var fee: int = int(m.get("monthly_salary", 600)) if (is_free or is_gen) else int(m.get("poach_fee", 4800))
		var min_r: int = int(m.get("min_rep", 0))
		var rep_locked: bool = (not is_free and not is_gen and state.reputation < min_r)
		var verb_s: String = "招入" if (is_free or is_gen) else "挖入"
		if rep_locked:
			var lock_b: Button = Button.new()
			lock_b.text = "声望 %d/%d 解锁密约 · 或先【猎头渗透】" % [state.reputation, min_r]
			lock_b.disabled = true
			lock_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lock_b.custom_minimum_size = Vector2(0, 30)
			lock_b.add_theme_stylebox_override("disabled", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_BORDER, 8, 1, 10, 4))
			lock_b.add_theme_color_override("font_disabled_color", ThemeFactory.COL_MUTED)
			brow.add_child(lock_b)
		elif not is_free and not is_gen:
			var pw_b: int = int(m.get("poach_willingness", 0))
			var pcd_b: int = int(m.get("poach_cooldown_left", 0))
			var acq_b: bool = bool(m.get("employer_acquired", false))
			var b_poach: Button = Button.new()
			b_poach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_poach.custom_minimum_size = Vector2(0, 32)
			if acq_b:
				b_poach.text = "并购直编签约（基础费 %s）→" % ThemeFactory.fmt_compact_money(fee)
				ThemeFactory.style_accent_button(b_poach, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			elif pcd_b > 0:
				b_poach.text = "查看谈判档案（原厂严防 · 冷静期余 %d 月）→" % pcd_b
				ThemeFactory.style_ghost_button(b_poach, ThemeFactory.COL_RED_DARK, 8)
			elif pw_b >= TalentSim.POACH_OFFER_MIN_WILLINGNESS:
				b_poach.text = "发起签约谈判（动心 %d%% · 基础费 %s）→" % [pw_b, ThemeFactory.fmt_compact_money(fee)]
				ThemeFactory.style_accent_button(b_poach, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			elif pw_b > 0:
				b_poach.text = "继续攻心谈判（动心 %d%% · 50%%可递约）→" % pw_b
				ThemeFactory.style_accent_button(b_poach, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			else:
				b_poach.text = "密约洽谈挖角（需多轮攻心 · 基础费 %s）→" % ThemeFactory.fmt_compact_money(fee)
				ThemeFactory.style_accent_button(b_poach, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			b_poach.pressed.connect(func() -> void:
				if on_open_poach.is_valid():
					on_open_poach.call(tid)
			)
			brow.add_child(b_poach)
		else:
			var full_seats: bool = state.staff.size() >= EstateSim.total_staff_capacity(state)
			var fee_tag: String = ThemeFactory.fmt_compact_money(fee)
			var is_rec_lab: bool = dept_key == "lab"
			var is_rec_sal: bool = dept_key == "sales"
			var is_rec_mg: bool = dept_key == "mgmt"
			var b_lab: Button = Button.new()
			b_lab.text = "%s研发 %s" % [verb_s, fee_tag]
			b_lab.tooltip_text = "%s至研发实验室（支付 1 倍月薪 %s，顺带开启研发中心）" % [verb_s, fee_tag]
			b_lab.custom_minimum_size = Vector2(0, 30)
			if is_rec_lab or not is_free:
				ThemeFactory.style_accent_button(b_lab, ThemeFactory.COL_AMBER_HOVER if not is_free else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_AMBER if not is_free else ThemeFactory.COL_PRIMARY_HOVER)
			else:
				ThemeFactory.style_role_button(b_lab, "secondary", 7)
			UiWidgets.apply_affordability(b_lab, state.cash, fee, full_seats)
			if full_seats:
				b_lab.tooltip_text = "办公工位已满（%d/%d），请先扩建写字楼" % [state.staff.size(), EstateSim.total_staff_capacity(state)]
			b_lab.pressed.connect(func() -> void: on_notify.call(NpcEventSim.hire_generic_candidate(state, tid, "lab") if is_gen else TalentSim.hire_talent(state, data, tid, "lab"), "unlock"))
			on_guide_pulse.call(b_lab, "hire_lab")
			brow.add_child(b_lab)
			var b_sal: Button = Button.new()
			b_sal.text = "%s销售 %s" % [verb_s, fee_tag]
			b_sal.tooltip_text = "%s至销售部（支付 1 倍月薪 %s）" % [verb_s, fee_tag]
			b_sal.custom_minimum_size = Vector2(0, 30)
			if is_rec_sal:
				ThemeFactory.style_accent_button(b_sal, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			else:
				ThemeFactory.style_role_button(b_sal, "secondary", 7)
			UiWidgets.apply_affordability(b_sal, state.cash, fee, full_seats)
			if full_seats:
				b_sal.tooltip_text = "办公工位已满（%d/%d），请先扩建写字楼" % [state.staff.size(), EstateSim.total_staff_capacity(state)]
			b_sal.pressed.connect(func() -> void: on_notify.call(NpcEventSim.hire_generic_candidate(state, tid, "sales") if is_gen else TalentSim.hire_talent(state, data, tid, "sales"), "unlock"))
			brow.add_child(b_sal)
			var b_mg: Button = Button.new()
			b_mg.text = "%s管理 %s" % [verb_s, fee_tag]
			b_mg.tooltip_text = "%s至管理部（支付 1 倍月薪 %s）" % [verb_s, fee_tag]
			b_mg.custom_minimum_size = Vector2(0, 30)
			if is_rec_mg:
				ThemeFactory.style_accent_button(b_mg, ThemeFactory.COL_PURPLE, ThemeFactory.COL_PURPLE.lightened(0.1))
			else:
				ThemeFactory.style_role_button(b_mg, "secondary", 7)
			UiWidgets.apply_affordability(b_mg, state.cash, fee, full_seats)
			if full_seats:
				b_mg.tooltip_text = "办公工位已满（%d/%d），请先扩建写字楼" % [state.staff.size(), EstateSim.total_staff_capacity(state)]
			b_mg.pressed.connect(func() -> void: on_notify.call(NpcEventSim.hire_generic_candidate(state, tid, "mgmt") if is_gen else TalentSim.hire_talent(state, data, tid, "mgmt"), "unlock"))
			brow.add_child(b_mg)
	return card


# ============================================================================
# 设计稿 #06「海淀人才中心 · 在职核心团队」：筛选芯片行 / 排序下拉 / 分页页脚
# ============================================================================

# 供外部（新开局等场景）复位面板级筛选 / 排序 / 页码状态
static func reset_view_state() -> void:
	dept_filter = "all"
	sort_mode = "default"
	page_index = 0
	mkt_page_index = 0
	leg_page_index = 0


static func _staff_page_size() -> int:
	return PAGE_SIZE_TOUCH if ThemeFactory.touch_mode_active else PAGE_SIZE_DESKTOP


static func _staff_page_count(total: int) -> int:
	return maxi(1, int(ceil(float(total) / float(_staff_page_size()))))


static func _reset_page() -> void:
	page_index = 0


static func _clamp_page(total: int) -> void:
	page_index = clampi(page_index, 0, _staff_page_count(total) - 1)


# 翻页 / 改筛选后把外层模态滚动容器带回顶部（对照 market_sourcing_view.gd::_find_scroll）
# 页脚被停靠到模态固定操作区（_modal_action_host）后，滚动容器不再在祖先链上而在兄弟分支里；
# 统一走 UiWidgets.resolve_modal_scroll（显式登记的模态滚动容器），
# 不再从场景根做广度优先——那会误命中办公室视图里的员工头像条（vertical_scroll_mode=SHOW_NEVER），
# 导致模态滚动容器永不归零，且每次翻页都对整棵场景树做递归遍历。
static func _find_scroll(node: Node) -> ScrollContainer:
	return UiWidgets.resolve_modal_scroll(node)


# 部门归属：staff 成员字典的 room 键（lab 研发 / sales 销售 / mgmt 管理）
static func _staff_dept(m: Dictionary) -> String:
	return String(m.get("room", "lab"))


# 综合能力 = 技术 + 商业 + 忠诚度（对应设计稿卡片三段指标合计）
static func _staff_combo(m: Dictionary) -> int:
	return int(m.get("tech_skill", 70)) + int(m.get("biz_skill", 70)) + int(m.get("loyalty", 75))


static func _staff_in_filter(m: Dictionary) -> bool:
	if dept_filter == "all":
		return true
	if dept_filter == "low_loyal":
		return int(m.get("loyalty", 75)) < LOW_LOYALTY_THRESHOLD
	return _staff_dept(m) == dept_filter


static func _sort_staff(list: Array) -> void:
	if sort_mode == "default":
		return
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		match sort_mode:
			"loyalty_asc":
				return int(a.get("loyalty", 75)) < int(b.get("loyalty", 75))
			"tech_desc":
				return int(a.get("tech_skill", 70)) > int(b.get("tech_skill", 70))
			"salary_desc":
				return int(a.get("monthly_salary", 600)) > int(b.get("monthly_salary", 600))
			"combo_desc":
				return _staff_combo(a) > _staff_combo(b)
		return false
	)


static func _sort_index() -> int:
	for i in range(SORT_OPTIONS.size()):
		if String((SORT_OPTIONS[i] as Dictionary).get("id", "")) == sort_mode:
			return i
	return 0


# 筛选芯片行（全部部门 / 研发部 / 销售部 / 管理部 / 低忠诚预警，带实时计数）+ 排序下拉
static func _build_staff_toolbar(state: GameState, on_tab: Callable) -> PanelContainer:
	var bar: PanelContainer = PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 10, 6))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)

	var cnt_lab: int = 0
	var cnt_sales: int = 0
	var cnt_mgmt: int = 0
	var cnt_low: int = 0
	for sm in state.staff:
		var m: Dictionary = sm as Dictionary
		match _staff_dept(m):
			"lab":
				cnt_lab += 1
			"sales":
				cnt_sales += 1
			"mgmt":
				cnt_mgmt += 1
		if int(m.get("loyalty", 75)) < LOW_LOYALTY_THRESHOLD:
			cnt_low += 1

	var chip_items: Array = [
		{"id": "all", "label": "全部部门 (%d)" % state.staff.size(), "accent": ThemeFactory.COL_PRIMARY},
		{"id": "lab", "label": "研发部 (%d)" % cnt_lab, "accent": ThemeFactory.COL_PRIMARY},
		{"id": "sales", "label": "销售部 (%d)" % cnt_sales, "accent": ThemeFactory.COL_AGENCY},
		{"id": "mgmt", "label": "管理部 (%d)" % cnt_mgmt, "accent": ThemeFactory.COL_PURPLE},
		{"id": "low_loyal", "label": "低忠诚预警 (%d)" % cnt_low, "accent": ThemeFactory.COL_RED},
	]
	var chips: HFlowContainer = UiWidgets.make_filter_pill_bar(chip_items, dept_filter, func(sel_f: Variant) -> void:
		dept_filter = String(sel_f)
		_reset_page()
		on_tab.call(0)
	, ThemeFactory.COL_PRIMARY, true)
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(chips)

	row.add_child(UiWidgets.make_label("排序：", ThemeFactory.FONT_META, ThemeFactory.COL_MUTED, true))
	var opt: OptionButton = OptionButton.new()
	for i in range(SORT_OPTIONS.size()):
		opt.add_item(String((SORT_OPTIONS[i] as Dictionary).get("label", "")), i)
	opt.select(_sort_index())
	opt.custom_minimum_size = Vector2(158, ThemeFactory.eff_btn_height(28.0))
	opt.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	opt.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	opt.add_theme_color_override("font_hover_color", ThemeFactory.COL_TEXT)
	opt.add_theme_color_override("font_pressed_color", ThemeFactory.COL_PRIMARY_HOVER)
	opt.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER, 7, 1, 10, 5))
	opt.add_theme_stylebox_override("hover", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_HOVER, ThemeFactory.COL_PRIMARY, 7, 1, 10, 5))
	opt.add_theme_stylebox_override("pressed", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY_HOVER, 7, 1, 10, 5))
	opt.add_theme_stylebox_override("disabled", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_BORDER_LIGHT, 7, 1, 10, 5))
	var pop: PopupMenu = opt.get_popup()
	pop.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	pop.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
	pop.add_theme_color_override("font_hover_color", ThemeFactory.COL_PRIMARY_HOVER)
	pop.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER, 7, 1, 8, 6))
	pop.add_theme_stylebox_override("hover", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY, 7, 1, 8, 6))
	opt.item_selected.connect(func(idx: int) -> void:
		var sc_o: ScrollContainer = _find_scroll(opt)
		sort_mode = String((SORT_OPTIONS[clampi(idx, 0, SORT_OPTIONS.size() - 1)] as Dictionary).get("id", "default"))
		_reset_page()
		on_tab.call(0)
		if sc_o != null:
			sc_o.scroll_vertical = 0
	)
	row.add_child(opt)
	return bar


# 分页页脚：‹ 1/N ›（首页左箭头置灰 / 末页右箭头置灰）+ 计数 + 提示语
static func _build_staff_pager(total_n: int, on_tab: Callable) -> PanelContainer:
	var pg_size: int = _staff_page_size()
	var pg_total: int = _staff_page_count(total_n)
	return _build_list_pager(page_index, pg_total, pg_size, total_n, "共 %d 个在职员工" % total_n, "提示：员工忠诚度过低可能被同行挖角，可通过谈心或加薪稳定忠诚度。", func(next_p: int) -> void:
		page_index = next_p
		on_tab.call(0)
	)


static func _build_list_pager(cur_pg: int, pg_total: int, pg_size: int, total_n: int, count_text: String, tip_text: String, on_page: Callable) -> PanelContainer:
	var foot_bar: PanelContainer = PanelContainer.new()
	foot_bar.name = "TalentPagerAction"
	foot_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 10, 6))
	var foot_hb: HBoxContainer = HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 10)
	foot_bar.add_child(foot_hb)

	var pg_hb: HBoxContainer = HBoxContainer.new()
	pg_hb.add_theme_constant_override("separation", 6)
	foot_hb.add_child(pg_hb)

	var b_prev: Button = Button.new()
	b_prev.text = "‹"
	b_prev.tooltip_text = "上一页"
	b_prev.custom_minimum_size = Vector2(28, ThemeFactory.eff_btn_height(26.0))
	b_prev.disabled = cur_pg <= 0
	ThemeFactory.style_ghost_button(b_prev, ThemeFactory.COL_PRIMARY, 6)
	b_prev.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(14))
	b_prev.pressed.connect(func() -> void:
		var sc_p: ScrollContainer = _find_scroll(b_prev)
		on_page.call(maxi(0, cur_pg - 1))
		if sc_p != null:
			sc_p.scroll_vertical = 0
	)
	pg_hb.add_child(b_prev)

	var pg_lbl: Label = UiWidgets.make_label("%d/%d" % [cur_pg + 1, pg_total], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
	pg_lbl.custom_minimum_size = Vector2(46, 0)
	pg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pg_lbl.tooltip_text = "第 %d / %d 页 · 每页 %d 人 · 共 %d 人" % [cur_pg + 1, pg_total, pg_size, total_n]
	pg_hb.add_child(pg_lbl)

	var b_next: Button = Button.new()
	b_next.text = "›"
	b_next.tooltip_text = "下一页"
	b_next.custom_minimum_size = Vector2(28, ThemeFactory.eff_btn_height(26.0))
	b_next.disabled = cur_pg >= pg_total - 1
	ThemeFactory.style_ghost_button(b_next, ThemeFactory.COL_PRIMARY, 6)
	b_next.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(14))
	b_next.pressed.connect(func() -> void:
		var sc_n: ScrollContainer = _find_scroll(b_next)
		on_page.call(mini(pg_total - 1, cur_pg + 1))
		if sc_n != null:
			sc_n.scroll_vertical = 0
	)
	pg_hb.add_child(b_next)

	foot_hb.add_child(VSeparator.new())
	var cnt_lbl: Label = UiWidgets.make_label(count_text, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
	cnt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_hb.add_child(cnt_lbl)
	var tip_lbl: Label = UiWidgets.make_label(tip_text, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	foot_hb.add_child(tip_lbl)
	return foot_bar


# 对照设计稿 #06：部门色标配色（研发部=艾草绿 / 销售部=远山蓝 / 管理部=铜金），全部取自 ThemeFactory 令牌
static func _dept_tag_colors(room_key: String) -> Array:
	match room_key:
		"sales":
			return [ThemeFactory.COL_AGENCY, Color.WHITE]
		"mgmt":
			return [ThemeFactory.COL_AMBER_HOVER, Color.WHITE]
		"lab":
			return [ThemeFactory.COL_PRIMARY, Color.WHITE]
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


static func _build_executive_cabinet(state: GameState, on_tab: Callable, on_notify: Callable) -> PanelContainer:
	var wrap: PanelContainer = PanelContainer.new()
	wrap.name = "ExecutiveCabinetBar"
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_WARNING_BORDER, 10, 8))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	wrap.add_child(vb)

	var seated_cnt: int = 0
	for rk_v in TalentSim.EXECUTIVE_ORDER:
		if not TalentSim.executive_member(state, String(rk_v)).is_empty():
			seated_cnt += 1
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	hdr.add_child(UiWidgets.make_label("高管内阁 · CTO / COO / CFO", 14, ThemeFactory.COL_GOLD_DARK, true))
	hdr.add_child(_fit_label(UiWidgets.make_label("仅限在职传奇名将出任 · 契合 100% / 跨界 60% 全司光环 · 津贴 +15%", 11, ThemeFactory.COL_TEXT_SUB)))
	hdr.add_child(UiWidgets.make_badge("已任 %d/3 席" % seated_cnt, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK))

	var hired_legends: Array = []
	for sm_v in state.staff:
		var sm: Dictionary = sm_v as Dictionary
		if bool(sm.get("legendary", false)):
			hired_legends.append(sm)

	var vp_w: float = wrap.get_viewport_rect().size.x if wrap.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w, 3, 280.0)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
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
			var scard: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_RAISED, false, 10, 8)
			scard.size_flags_vertical = Control.SIZE_EXPAND_FILL
			grid.add_child(scard)
			var svb: VBoxContainer = VBoxContainer.new()
			svb.add_theme_constant_override("separation", 5)
			scard.add_child(svb)
			var top_h: HBoxContainer = HBoxContainer.new()
			top_h.add_theme_constant_override("separation", 7)
			svb.add_child(top_h)
			top_h.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(holder), 36, ThemeFactory.COL_GOLD, 8))
			var nv: VBoxContainer = VBoxContainer.new()
			nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nv.add_theme_constant_override("separation", 2)
			top_h.add_child(nv)
			var nh: HBoxContainer = HBoxContainer.new()
			nh.add_theme_constant_override("separation", 5)
			nv.add_child(nh)
			nh.add_child(UiWidgets.make_badge(code, ThemeFactory.COL_GOLD, Color.WHITE))
			nh.add_child(_fit_label(UiWidgets.make_label(String(holder.get("name", "")), 14, ThemeFactory.COL_TEXT, true)))
			nv.add_child(_fit_label(UiWidgets.make_label("%s · 津贴 +15%%" % title_s, 11, ThemeFactory.COL_GOLD_DARK, true)))
			var b_dis: Button = Button.new()
			b_dis.text = "卸任"
			b_dis.custom_minimum_size = Vector2(52, ThemeFactory.eff_btn_height(26.0))
			b_dis.tooltip_text = "解除 %s 的 %s 职务（忠诚 -6，月薪恢复原额）" % [String(holder.get("name", "")), code]
			ThemeFactory.style_ghost_button(b_dis, ThemeFactory.COL_RED_DARK, 7)
			b_dis.pressed.connect((func(role_s: String) -> void: on_notify.call(TalentSim.dismiss_executive(state, role_s), "click")).bind(rk))
			top_h.add_child(b_dis)
			var fit: Dictionary = TalentSim.executive_fit_info(holder, rk)
			var matched: bool = bool(fit.get("matched", false))
			var fit_row: HBoxContainer = HBoxContainer.new()
			fit_row.add_theme_constant_override("separation", 6)
			svb.add_child(fit_row)
			fit_row.add_child(UiWidgets.make_badge(String(fit.get("label", "专长契合 100%" if matched else "跨界暂代 60%")), ThemeFactory.COL_GREEN_SOFT if matched else ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GREEN_DARK if matched else ThemeFactory.COL_AMBER_HOVER))
			svb.add_child(_fit_label(UiWidgets.make_label(String(fit.get("effect_summary", "")), 11, ThemeFactory.COL_TEXT_SUB), true, "%s\n适任条件：%s" % [full_desc, fit_desc]))
		else:
			var vcard: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD_LIGHT, ThemeFactory.COL_AMBER_SOFT)
			vcard.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 10, 1, 10, 8, 1))
			vcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vcard.size_flags_vertical = Control.SIZE_EXPAND_FILL
			grid.add_child(vcard)
			var vvb: VBoxContainer = VBoxContainer.new()
			vvb.add_theme_constant_override("separation", 5)
			vcard.add_child(vvb)
			var vtop: HBoxContainer = HBoxContainer.new()
			vtop.add_theme_constant_override("separation", 6)
			vvb.add_child(vtop)
			vtop.add_child(UiWidgets.make_badge(code, ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_GOLD_DARK))
			vtop.add_child(_fit_label(UiWidgets.make_label("%s · 空缺" % title_s, 13, ThemeFactory.COL_TEXT, true)))
			vvb.add_child(_fit_label(UiWidgets.make_label("满额光环：" + full_desc, 11, ThemeFactory.COL_TEXT_SUB), true, "适任条件：" + fit_desc))
			var idle_cands: Array = []
			for lm_v in hired_legends:
				var lm: Dictionary = lm_v as Dictionary
				if TalentSim.executive_role_of(state, int(lm.get("id", -1))).is_empty():
					idle_cands.append(lm)
			idle_cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var fa: bool = bool(TalentSim.executive_fit_info(a, rk).get("matched", false))
				var fb: bool = bool(TalentSim.executive_fit_info(b, rk).get("matched", false))
				return fa if fa != fb else ((int(a.get("tech_skill", 0)) + int(a.get("biz_skill", 0))) > (int(b.get("tech_skill", 0)) + int(b.get("biz_skill", 0))))
			)
			var act_row: HFlowContainer = HFlowContainer.new()
			act_row.add_theme_constant_override("h_separation", 6)
			act_row.add_theme_constant_override("v_separation", 4)
			act_row.size_flags_vertical = Control.SIZE_SHRINK_END
			vvb.add_child(act_row)
			if hired_legends.is_empty():
				act_row.add_child(UiWidgets.make_label("尚无在职传奇名将", 11, ThemeFactory.COL_MUTED))
				var b_go_p: Button = Button.new()
				b_go_p.text = "去友商名将录挖角 →"
				b_go_p.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(26.0))
				ThemeFactory.style_ghost_button(b_go_p, ThemeFactory.COL_GOLD_DARK, 7)
				b_go_p.pressed.connect(func() -> void: on_tab.call(2))
				act_row.add_child(b_go_p)
			elif idle_cands.is_empty():
				act_row.add_child(_fit_label(UiWidgets.make_label("在职传奇均已入阁，可于下方卡片调任", 11, ThemeFactory.COL_MUTED), true))
			else:
				for ci in range(mini(2, idle_cands.size())):
					var cand: Dictionary = idle_cands[ci] as Dictionary
					var ctid: int = int(cand.get("id", -1))
					var cfit: Dictionary = TalentSim.executive_fit_info(cand, rk)
					var c_match: bool = bool(cfit.get("matched", false))
					var b_app: Button = Button.new()
					b_app.text = ("★ 任%s" % String(cand.get("name", ""))) if c_match else ("任%s (60%%)" % String(cand.get("name", "")))
					b_app.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(26.0))
					b_app.tooltip_text = "任命 %s 为 %s（%s）\n%s" % [String(cand.get("name", "")), code, String(cfit.get("label", "")), String(cfit.get("effect_summary", ""))]
					if c_match:
						ThemeFactory.style_role_button(b_app, "gold", 7)
					else:
						ThemeFactory.style_ghost_button(b_app, ThemeFactory.COL_GOLD_DARK, 7)
					b_app.pressed.connect((func(t_id: int, role_s: String) -> void: on_notify.call(TalentSim.appoint_executive(state, t_id, role_s), "fanfare")).bind(ctid, rk))
					act_row.add_child(b_app)
	return wrap
