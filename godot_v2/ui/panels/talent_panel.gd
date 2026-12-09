class_name TalentPanel
extends RefCounted

# 中关村人才招聘与友商名将录（从 GamePanels 随需抽离，消除 16 名传奇/10 名专才硬截断并接入统一支付能力置灰）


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
	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	body.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("团队规模", "%d / %d 工位" % [state.staff.size(), EstateSim.total_staff_capacity(state)], ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("月度总薪资", ThemeFactory.fmt_money(TalentSim.total_monthly_payroll(state)), ThemeFactory.COL_AMBER_HOVER))
	krow.add_child(UiWidgets.make_kpi_tile("研发 / 销售", "%d 人 / %d 人" % [int(TalentSim.room_power(state, "lab")["count"]), int(TalentSim.room_power(state, "sales")["count"])], ThemeFactory.COL_GREEN_DARK))
	var mgmt_disc_v: int = int(round(float(mgmt_b.get("cost_discount", 0.0)) * 100.0))
	krow.add_child(UiWidgets.make_kpi_tile("管理降本 (%d人)" % int(mgmt_b.get("count", 0)), ("-%d%%" % mgmt_disc_v) if mgmt_disc_v > 0 else "0%", ThemeFactory.COL_GREEN_DARK if mgmt_disc_v > 0 else ThemeFactory.COL_MUTED))

	# 管理部设施升级条（Lv.0..3）
	var mgmt_lvl: int = EstateSim.facility_level(state, "mgmt")
	var fac_b: Dictionary = EstateSim.facility_bonuses(state)
	var mfac_bar: PanelContainer = PanelContainer.new()
	mfac_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, Color("#D9B56A"), 10, 1, 12, 6))
	body.add_child(mfac_bar)
	var mfhb: HBoxContainer = HBoxContainer.new()
	mfhb.add_theme_constant_override("separation", 10)
	mfac_bar.add_child(mfhb)
	var shield_s: String = " · 忠诚护盾生效" if float(mgmt_b.get("loyalty_shield_mult", 1.0)) < 1.0 else ""
	var mship: Dictionary = TalentSim.mentorship_summary(state)
	var mship_s: String = " · 师徒带教 %d人加速成长" % int(mship["mentee_count"]) if int(mship.get("mentee_count", 0)) > 0 else ""
	var fac_disc_v: int = int(round(float(fac_b.get("fixed_cost_discount", 0.0)) * 100.0))
	var fac_disc_s: String = ("-%d%%" % fac_disc_v) if fac_disc_v > 0 else "0%"
	var mf_lbl: Label = UiWidgets.make_label("管理部设施 Lv.%d/3 · 固定支出 %s · 交谈默契 +%d · 托管上限 %d款%s%s" % [
		mgmt_lvl,
		fac_disc_s,
		int(fac_b.get("affection_bonus", 0)),
		int(mgmt_b.get("auto_ops_cap", 3)),
		shield_s,
		mship_s,
	], 12, Color("#6B5326"), true)
	mf_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mfhb.add_child(mf_lbl)
	var b_mfac: Button = Button.new()
	b_mfac.custom_minimum_size = Vector2(180, 28)
	if mgmt_lvl >= 3:
		b_mfac.text = "管理部设施已满级 Lv.3"
		b_mfac.disabled = true
		ThemeFactory.style_ghost_button(b_mfac, ThemeFactory.COL_MUTED, 8)
	else:
		var m_next: int = mgmt_lvl + 1
		var m_cost: int = EstateSim.facility_upgrade_cost(state, "mgmt", m_next)
		var m_def: Dictionary = ((EstateSim.FACILITY_DEFS["mgmt"] as Dictionary)["levels"] as Array)[m_next - 1]
		b_mfac.text = "升级 Lv.%d「%s」(%s)" % [m_next, String(m_def.get("name", "设施")), ThemeFactory.fmt_compact_money(m_cost)]
		b_mfac.tooltip_text = String(m_def.get("desc", ""))
		ThemeFactory.style_accent_button(b_mfac, ThemeFactory.COL_PURPLE, ThemeFactory.COL_PURPLE.lightened(0.1), Color.WHITE, 8)
		UiWidgets.apply_affordability(b_mfac, state.cash, m_cost)
		b_mfac.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_office_facility(state, "mgmt"), "unlock"))
	mfhb.add_child(b_mfac)
	if not state.staff.is_empty():
		var tb_cost: int = NpcEventSim.team_building_cost(state)
		var b_tb: Button = Button.new()
		b_tb.text = "全员团建 (%s)" % ThemeFactory.fmt_compact_money(tb_cost)
		b_tb.custom_minimum_size = Vector2(124, 28)
		b_tb.tooltip_text = "全员忠诚 +10、默契 +%d（每月限 1 次，替代逐个点开聊天）" % (8 + int(fac_b.get("affection_bonus", 0)))
		ThemeFactory.style_ghost_button(b_tb, ThemeFactory.COL_GREEN_DARK, 8)
		UiWidgets.apply_affordability(b_tb, state.cash, tb_cost)
		b_tb.pressed.connect(func() -> void: on_notify.call(NpcEventSim.team_building_all(state), "fanfare"))
		mfhb.add_child(b_tb)
	var b_qv: Button = Button.new()
	b_qv.text = "访客免打扰：开" if state.quiet_visitors else "访客免打扰：关"
	b_qv.custom_minimum_size = Vector2(114, 28)
	b_qv.tooltip_text = "开启后跳过常规外部访客与日常建言弹窗（传奇挖角危机仍会立即弹窗提醒）"
	ThemeFactory.style_ghost_button(b_qv, ThemeFactory.COL_AMBER_HOVER if state.quiet_visitors else ThemeFactory.COL_MUTED, 8)
	b_qv.pressed.connect(func() -> void:
		state.quiet_visitors = not state.quiet_visitors
		on_notify.call({"ok": true, "msg": "已开启【常规访客免打扰】：仅在核心员工挖角危机时弹窗提醒！" if state.quiet_visitors else "已关闭【常规访客免打扰】，恢复全部职场访客互动。"}, "click")
	)
	mfhb.add_child(b_qv)

	var tab_wrap: PanelContainer = PanelContainer.new()
	tab_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_tab_track_box())
	body.add_child(tab_wrap)
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	tab_wrap.add_child(tabs)
	var tab_defs: Array = [
		{"idx": 0, "lbl": "在职核心团队 (%d)" % state.staff.size()},
		{"idx": 1, "lbl": "海淀人才市场 · 直招 (%d)" % (state.generic_candidates.size() + mkt_cands.size())},
		{"idx": 2, "lbl": "友商名将录 · 挖角 (%d)" % leg_cands.size()},
	]
	for td in tab_defs:
		var tb: Button = Button.new()
		tb.text = String(td["lbl"])
		var tidx: int = int(td["idx"])
		ThemeFactory.style_pill_tab(tb, active_tab == tidx, Color("#6D28D9"))
		tb.pressed.connect(func() -> void: on_tab.call(tidx))
		tabs.add_child(tb)

	if active_tab == 0:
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
			var low_loy: Array = TalentSim.low_loyalty_staff(state, 60)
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
			var g1: GridContainer = GridContainer.new()
			g1.columns = 2
			g1.add_theme_constant_override("h_separation", 12)
			g1.add_theme_constant_override("v_separation", 12)
			body.add_child(g1)
			for m in state.staff:
				g1.add_child(_build_talent_card(state, data, m, true, on_notify, on_open_chat, on_guide_pulse))
	elif active_tab == 1:
		if not state.generic_candidates.is_empty():
			body.add_child(UiWidgets.make_section_header("本月海淀人才招聘会（高忠诚 · 低月薪实用骨干）", "每月自动刷新 4 名高校应届与中关村实干老兵，性价比极高、绝不轻易跳槽"))
			var g_gen: GridContainer = GridContainer.new()
			g_gen.columns = 2
			g_gen.add_theme_constant_override("h_separation", 12)
			g_gen.add_theme_constant_override("v_separation", 10)
			body.add_child(g_gen)
			for gc in state.generic_candidates:
				g_gen.add_child(_build_talent_card(state, data, gc, false, on_notify, on_open_chat, on_guide_pulse))

		if not mkt_cands.is_empty():
			body.add_child(UiWidgets.make_section_header("中关村在野专才（直接签约 · 共 %d 位）" % mkt_cands.size(), "具备较强实战经验的自由工程师与销售专才，支付 1 倍月薪即可直接入职"))
			var g_mk: GridContainer = GridContainer.new()
			g_mk.columns = 2
			g_mk.add_theme_constant_override("h_separation", 12)
			g_mk.add_theme_constant_override("v_separation", 10)
			body.add_child(g_mk)
			# 完整渲染全部在野专才，确保计数与可见卡片 100% 一致
			for mc in mkt_cands:
				g_mk.add_child(_build_talent_card(state, data, mc, false, on_notify, on_open_chat, on_guide_pulse))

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
		var up_tal: Dictionary = TalentSim.upcoming_talents_info(state, data)
		var up_cnt: int = int(up_tal.get("count", 0))
		var base_rep_r: int = TalentSim.effective_poach_min_rep(state)
		var leg_sub: String = "常规名将需声望 ≥ %d、殿堂宗师需 ≥ %d（【猎头渗透】免门槛且直赠 +35%% 动心与 5 折违约金）· 须分轮攻心博弈并防范原东家加薪截胡%s" % [
			base_rep_r,
			base_rep_r + TalentSim.POACH_MASTER_EXTRA_REP,
			" · 未来仍有 %d 位名将从 %d 年起陆续履新" % [up_cnt, int(up_tal.get("next_year", state.year + 1))] if up_cnt > 0 else ""
		]
		body.add_child(UiWidgets.make_section_header("中关村友商在职传奇名将录（共 %d 位现役）" % leg_cands.size(), leg_sub))
		if leg_cands.is_empty():
			var ec: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
			body.add_child(ec)
			ec.add_child(UiWidgets.make_label("当前年代所有已履新传奇名将均已为您效力！", 13, ThemeFactory.COL_MUTED))
		else:
			var g2: GridContainer = GridContainer.new()
			g2.columns = 2
			g2.add_theme_constant_override("h_separation", 12)
			g2.add_theme_constant_override("v_separation", 8)
			body.add_child(g2)
			# 完整渲染全部现役传奇名将（消除 16 人硬截断）
			for lc in leg_cands:
				g2.add_child(_build_talent_card(state, data, lc, false, on_notify, on_open_chat, on_guide_pulse, on_open_poach))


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
	var loy: int = int(m.get("loyalty", 75))
	var accent: Color = ThemeFactory.COL_RED if (is_hired and loy < 60) else (ThemeFactory.COL_AMBER if is_leg else ThemeFactory.COL_PRIMARY)
	var card: PanelContainer = UiWidgets.make_card(accent, ThemeFactory.COL_RED_SOFT if (is_hired and loy < 60) else ThemeFactory.COL_SURFACE)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)

	var av: PanelContainer = UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(m), 50, accent, 12)
	top.add_child(av)

	var nb: VBoxContainer = VBoxContainer.new()
	nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nb)
	nb.add_child(UiWidgets.make_label("%s（%d岁）" % [String(m["name"]), int(m.get("age", 28))], 15, ThemeFactory.COL_TEXT, true))
	var emp_nm: String = String(m.get("employer_name", ""))
	var emp_tl: String = String(m.get("employer_title", "核心高管"))
	var sub_txt: String = String(TalentSim.ROOM_LABELS.get(String(m.get("room", "lab")), "研发室")) if is_hired else (
		"招聘会直招 · 高忠诚" if bool(m.get("is_generic", false)) else (
			"在野专才 · 可直招" if bool(m.get("free_agent", true)) else "现任：%s · %s" % [emp_nm if not emp_nm.is_empty() else "中关村友商", emp_tl]
		)
	)
	nb.add_child(UiWidgets.make_label("%s · 月薪 ¥%d" % [sub_txt, int(m.get("monthly_salary", 600))], 12, ThemeFactory.COL_RED_DARK if (not is_hired and not bool(m.get("free_agent", true))) else ThemeFactory.COL_MUTED, not is_hired and not bool(m.get("free_agent", true))))
	var t_prof: Dictionary = TalentSim.talent_profile(m)
	var alma_s: String = String(t_prof.get("alma_mater", ""))
	var spec_s: String = String(t_prof.get("specialty_label", ""))
	if not alma_s.is_empty():
		var prof_lbl: Label = UiWidgets.make_label("出身：%s · 专攻：%s" % [alma_s, spec_s], 11, ThemeFactory.COL_TEXT_SUB)
		prof_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nb.add_child(prof_lbl)
	nb.add_child(UiWidgets.make_label(NpcEventSim.personality_tag(m), 11, ThemeFactory.COL_PRIMARY if not is_leg else ThemeFactory.COL_AMBER_HOVER, true))
	var ltrait: Dictionary = TalentSim.legend_trait_bonus(m)
	if bool(ltrait.get("has_trait", false)) and not String(ltrait.get("label", "")).is_empty():
		var lt_lbl: Label = UiWidgets.make_label("★ " + String(ltrait["label"]), 11, ThemeFactory.COL_GOLD_DARK, true)
		lt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nb.add_child(lt_lbl)

	var badge_col: VBoxContainer = VBoxContainer.new()
	badge_col.add_theme_constant_override("separation", 4)
	badge_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(badge_col)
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

	vb.add_child(UiWidgets.make_stat_bar("技术研发", int(m.get("tech_skill", 70)), 100, ThemeFactory.COL_PRIMARY))
	vb.add_child(UiWidgets.make_stat_bar("商务营销", int(m.get("biz_skill", 70)), 100, ThemeFactory.COL_GREEN_DARK))
	vb.add_child(UiWidgets.make_stat_bar("团队忠诚", loy, 100, ThemeFactory.COL_RED if loy < 60 else (ThemeFactory.COL_GREEN_DARK if loy >= 80 else ThemeFactory.COL_GOLD)))
	if not is_hired and not bool(m.get("free_agent", true)) and not bool(m.get("is_generic", false)):
		var pw_v: int = int(m.get("poach_willingness", 0))
		var pw_col: Color = ThemeFactory.COL_GREEN_DARK if pw_v >= TalentSim.POACH_OFFER_MIN_WILLINGNESS else (ThemeFactory.COL_AMBER_HOVER if pw_v > 0 else ThemeFactory.COL_MUTED)
		vb.add_child(UiWidgets.make_stat_bar("跳槽动心", pw_v, 100, pw_col))

	var brow: HBoxContainer = HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	vb.add_child(brow)
	if is_hired:
		var b_chat: Button = Button.new()
		b_chat.text = "交谈互动"
		ThemeFactory.style_accent_button(b_chat, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		b_chat.pressed.connect(func() -> void: on_open_chat.call(tid))
		brow.add_child(b_chat)
		var raised_now: bool = int(m.get("last_raise_turn", -99)) == state.turn_index
		var b_r: Button = Button.new()
		b_r.text = "本月已调薪" if raised_now else "加薪 (+14忠)"
		b_r.disabled = raised_now
		ThemeFactory.style_accent_button(b_r, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		b_r.pressed.connect(func() -> void: on_notify.call(TalentSim.raise_salary(state, tid, 0.2)))
		brow.add_child(b_r)
		var esop_rem: int = maxi(0, int(m.get("esop_until_turn", -1)) - state.turn_index)
		var esop_cost: int = maxi(2000, int(m.get("monthly_salary", 600)) * 3)
		var b_esop: Button = Button.new()
		if esop_rem > 0:
			b_esop.text = "期权锁定(%d月)" % esop_rem
			b_esop.disabled = true
			ThemeFactory.style_ghost_button(b_esop, ThemeFactory.COL_GREEN_DARK, 7)
		else:
			b_esop.text = "期权激励"
			b_esop.tooltip_text = "授予核心骨干期权激励（支出 %s）：忠诚 +20、默契 +15，12 个月免受自然忠诚衰减" % ThemeFactory.fmt_compact_money(esop_cost)
			ThemeFactory.style_ghost_button(b_esop, ThemeFactory.COL_PURPLE, 7)
			UiWidgets.apply_affordability(b_esop, state.cash, esop_cost)
			b_esop.pressed.connect(func() -> void: on_notify.call(TalentSim.grant_equity_incentive(state, tid), "fanfare"))
		brow.add_child(b_esop)
		var cur_room: String = String(m.get("room", "lab"))
		var moved_now: bool = int(m.get("last_reassign_turn", -99)) == state.turn_index
		if moved_now:
			var b_m: Button = Button.new()
			b_m.text = "本月已调岗"
			b_m.disabled = true
			brow.add_child(b_m)
		else:
			for rk_opt in ["lab", "sales", "mgmt"]:
				var rk_s: String = String(rk_opt)
				if rk_s == cur_room:
					continue
				var b_m: Button = Button.new()
				b_m.text = "调" + ("研发" if rk_s == "lab" else ("销售" if rk_s == "sales" else "管理"))
				b_m.tooltip_text = "调往" + String(TalentSim.ROOM_LABELS.get(rk_s, rk_s))
				b_m.pressed.connect(func() -> void: on_notify.call(TalentSim.reassign_room(state, tid, rk_s)))
				brow.add_child(b_m)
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
			lock_b.add_theme_color_override("font_disabled_color", Color("#6B6458"))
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
			var b_lab: Button = Button.new()
			b_lab.text = "%s研发" % verb_s
			b_lab.tooltip_text = "%s至研发实验室（需 %s）" % [verb_s, ThemeFactory.fmt_compact_money(fee)]
			b_lab.custom_minimum_size = Vector2(0, 30)
			ThemeFactory.style_accent_button(b_lab, ThemeFactory.COL_AMBER_HOVER if not is_free else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_AMBER if not is_free else ThemeFactory.COL_PRIMARY_HOVER)
			UiWidgets.apply_affordability(b_lab, state.cash, fee, full_seats)
			if full_seats:
				b_lab.tooltip_text = "办公工位已满（%d/%d），请先扩建写字楼" % [state.staff.size(), EstateSim.total_staff_capacity(state)]
			b_lab.pressed.connect(func() -> void: on_notify.call(NpcEventSim.hire_generic_candidate(state, tid, "lab") if is_gen else TalentSim.hire_talent(state, data, tid, "lab")))
			on_guide_pulse.call(b_lab, "hire_lab")
			brow.add_child(b_lab)
			var b_sal: Button = Button.new()
			b_sal.text = "%s销售" % verb_s
			b_sal.custom_minimum_size = Vector2(0, 30)
			ThemeFactory.style_accent_button(b_sal, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			UiWidgets.apply_affordability(b_sal, state.cash, fee, full_seats)
			if full_seats:
				b_sal.tooltip_text = "办公工位已满（%d/%d），请先扩建写字楼" % [state.staff.size(), EstateSim.total_staff_capacity(state)]
			b_sal.pressed.connect(func() -> void: on_notify.call(NpcEventSim.hire_generic_candidate(state, tid, "sales") if is_gen else TalentSim.hire_talent(state, data, tid, "sales")))
			brow.add_child(b_sal)
			var b_mg: Button = Button.new()
			b_mg.text = "%s管理" % verb_s
			b_mg.custom_minimum_size = Vector2(0, 30)
			ThemeFactory.style_accent_button(b_mg, ThemeFactory.COL_PURPLE, ThemeFactory.COL_PURPLE.lightened(0.1))
			UiWidgets.apply_affordability(b_mg, state.cash, fee, full_seats)
			if full_seats:
				b_mg.tooltip_text = "办公工位已满（%d/%d），请先扩建写字楼" % [state.staff.size(), EstateSim.total_staff_capacity(state)]
			b_mg.pressed.connect(func() -> void: on_notify.call(NpcEventSim.hire_generic_candidate(state, tid, "mgmt") if is_gen else TalentSim.hire_talent(state, data, tid, "mgmt")))
			brow.add_child(b_mg)
	return card
