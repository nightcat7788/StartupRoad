class_name InteractionPanel
extends RefCounted

# 员工一对一谈心羁绊、友商掌门外交会谈与名将多轮挖角密约弹窗（Design System V2.8 零裸色值）


static func render_staff_chat(
	box: VBoxContainer,
	state: GameState,
	talent_id: int,
	on_action: Callable
) -> void:
	var member: Dictionary = {}
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			member = m
			break
	if member.is_empty():
		box.add_child(UiWidgets.make_label("该员工当前不在办公室。", 13, ThemeFactory.COL_MUTED))
		return

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 131 + talent_id * 17 + int(member.get("affection", 40)) * 7

	var aff: int = int(member.get("affection", 40))
	var is_partner: bool = aff >= 80
	var chatted: bool = int(member.get("last_chat_turn", -99)) == state.turn_index
	var room_s: String = String(member.get("room", "lab"))
	var accent: Color = ThemeFactory.COL_AMBER if is_partner else ThemeFactory.COL_PRIMARY

	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	box.add_child(hh)
	var room_lbl_s: String = String(TalentSim.ROOM_LABELS.get(room_s, "研发室"))
	hh.add_child(UiWidgets.make_framed_npc_card(ThemeFactory.get_staff_portrait(member), "%s · %s" % [room_lbl_s, String(member["name"])], NpcEventSim.personality_tag(member), accent))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 6)
	hh.add_child(hv)

	var nh: HBoxContainer = HBoxContainer.new()
	nh.add_theme_constant_override("separation", 8)
	hv.add_child(nh)
	nh.add_child(UiWidgets.make_label("【员工谈心 · 团队互动】%s" % String(member["name"]), 17, ThemeFactory.COL_TEXT, true))
	if is_partner:
		nh.add_child(UiWidgets.make_badge("★ 创业合伙人 (+8%常驻)", ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_NAVY))

	hv.add_child(UiWidgets.SpeechQuoteBox.new(NpcEventSim.staff_dialogue_line(state, member), accent))

	var loy_v: int = int(member.get("loyalty", 75))
	var stat_h: HBoxContainer = HBoxContainer.new()
	stat_h.add_theme_constant_override("separation", 14)
	hv.add_child(stat_h)
	stat_h.add_child(UiWidgets.make_label("技术 %d · 商务 %d" % [
		int(member.get("tech_skill", 65)), int(member.get("biz_skill", 65))
	], 12, ThemeFactory.COL_TEXT, true))
	var sp_s: Control = Control.new()
	sp_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_h.add_child(sp_s)
	stat_h.add_child(UiWidgets.make_label("本月已互动（下月刷新）" if chatted else "本月可进行 1 次深度互动", 11, ThemeFactory.COL_MUTED if chatted else ThemeFactory.COL_GREEN_DARK, true))

	# 忠诚度 & 带金色 80 门槛刻度线的合伙默契进度条
	var bars_h: HBoxContainer = HBoxContainer.new()
	bars_h.add_theme_constant_override("separation", 16)
	hv.add_child(bars_h)
	var loy_bar: HBoxContainer = UiWidgets.make_stat_bar("忠诚度", loy_v, 100, ThemeFactory.COL_GREEN_DARK if loy_v >= 75 else (ThemeFactory.COL_AMBER_HOVER if loy_v >= 55 else ThemeFactory.COL_RED_DARK))
	loy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loy_bar.size_flags_vertical = Control.SIZE_SHRINK_END
	bars_h.add_child(loy_bar)
	var aff_bar: UiWidgets.MilestoneBar = UiWidgets.MilestoneBar.new("合伙默契", aff, 100, 80, "★80合伙人", ThemeFactory.COL_GOLD_DARK if is_partner else ThemeFactory.COL_PURPLE)
	aff_bar.tooltip_text = "合伙默契（0–100 分制，达 80 分即可晋升核心合伙人）"
	bars_h.add_child(aff_bar)

	# 2x2 老板主动互动选项卡片（主次分明：推荐免费谈心主推实色，付费项采用精致描边色块降噪）
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(box.get_viewport_rect().size.x if box.is_inside_tree() else 1280.0, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)

	var c_din: int = NpcEventSim.staff_dinner_cost(state)
	var c_mis: int = NpcEventSim.staff_mission_cost(state)
	var c_mis_s: String = ThemeFactory.fmt_money(c_mis)
	var mission_desc: String = "批 %s 攻坚补贴：主力研发进度立刻 +11%% 且技术 +1！" % c_mis_s if room_s == "lab" else ("批 %s 跑单费：立刻带回 1 张 1.12× 溢价大客户订单！" % c_mis_s if room_s == "sales" else "批 %s 内务统筹费：全员忠诚 +3、公司声望 +2！" % c_mis_s)
	var c_trn: int = NpcEventSim.train_cost(state)
	var room_mis_used: bool = int(state.mission_used_turns.get(String(member.get("room", "lab")), -99)) == state.turn_index
	var acts: Array = [
		{"id": "heart_talk", "title": "深入谈心 · 共话蓝图", "cost_val": 0, "cost": "免费 · 推荐", "desc": "倾听员工心声，忠诚 +6~10、默契 +12，有概率激发额外研发/口碑灵感。", "btn": "促膝长谈", "col": ThemeFactory.COL_PURPLE, "primary": true, "lock": chatted},
		{"id": "dinner_bonus", "title": "海淀涮羊肉 + 绩效红包", "cost_val": c_din, "cost": ThemeFactory.fmt_money(c_din), "desc": "拉近干群关系最快途径：忠诚大涨 +16、默契 +18，加速解锁创业合伙人！", "btn": "请客发红包", "col": ThemeFactory.COL_AMBER_HOVER, "primary": false, "lock": chatted},
		{"id": "assign_mission", "title": "委派专项攻坚任务", "cost_val": c_mis, "cost": ThemeFactory.fmt_money(c_mis), "desc": mission_desc + "（每部门每月限 1 次）", "btn": "下达攻坚令", "col": ThemeFactory.COL_GREEN_DARK, "primary": false, "lock": chatted or room_mis_used},
		{"id": "train", "title": "中关村夜校专项进修", "cost_val": c_trn, "cost": ThemeFactory.fmt_money(c_trn), "desc": "系统化进修提升核心专业能力 +4、忠诚 +6（独立于本月谈话次数）。", "btn": "安排进修", "col": ThemeFactory.COL_PRIMARY, "primary": false, "lock": int(member.get("last_trained_turn", -99)) == state.turn_index},
	]
	for ac in acts:
		var is_prim: bool = bool(ac.get("primary", false))
		var cc: PanelContainer = UiWidgets.make_card(ac["col"], ThemeFactory.COL_PURPLE_SOFT if is_prim else ThemeFactory.COL_SURFACE)
		cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cc)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		cc.add_child(cv)
		var th: HBoxContainer = HBoxContainer.new()
		cv.add_child(th)
		var tl: Label = UiWidgets.make_label(String(ac["title"]), 14, ThemeFactory.COL_TEXT, true)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(tl)
		th.add_child(UiWidgets.make_badge(String(ac["cost"]), ThemeFactory.COL_PURPLE_SOFT if is_prim else ThemeFactory.COL_SURFACE_SOFT, ac["col"]))
		var dl: Label = UiWidgets.make_label(String(ac["desc"]), 12, ThemeFactory.COL_MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(0, 34)
		cv.add_child(dl)
		var b: Button = Button.new()
		b.text = "本月已完成" if bool(ac["lock"]) else String(ac["btn"])
		b.disabled = bool(ac["lock"])
		if not b.disabled:
			if is_prim:
				ThemeFactory.style_accent_button(b, ac["col"], (ac["col"] as Color).lightened(0.1))
			else:
				ThemeFactory.style_ghost_button(b, ac["col"], 10)
			if int(ac["cost_val"]) > 0:
				UiWidgets.apply_affordability(b, state.cash, int(ac["cost_val"]))
		var aid: String = String(ac["id"])
		b.pressed.connect(func() -> void: on_action.call(NpcEventSim.interact_with_staff(state, talent_id, aid, rng), "fanfare"))
		cv.add_child(b)


# ==============================================================================
# 9. 中关村友商掌门登门谈判面板（黑白双路径商业外交）


static func render_rival_interact(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	rival_id: int,
	on_action: Callable
) -> void:
	var rv: Dictionary = {}
	for r in state.rivals:
		if int(r.get("id", -1)) == rival_id:
			rv = r
			break
	if rv.is_empty():
		box.add_child(UiWidgets.make_label("未找到该中关村企业掌门。", 13, ThemeFactory.COL_MUTED))
		return

	var rel: int = int(rv.get("relation", 0))
	var rel_lbl: String = RivalrySim.relation_label(rel)
	var rel_col: Color = ThemeFactory.COL_GREEN_DARK if rel >= 15 else (ThemeFactory.COL_RED_DARK if rel <= -10 else ThemeFactory.COL_PRIMARY)
	var ceo_name: String = NpcEventSim.rival_ceo_name(rv)
	var rsign: String = "+" if rel > 0 else ""

	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	box.add_child(hh)
	var short_co_nm: String = String(rv["name"]).replace("股份有限公司", "").replace("有限公司", "").replace("科技公司", "科技").replace("电脑公司", "电脑")
	hh.add_child(UiWidgets.make_framed_npc_card(ThemeFactory.get_staff_portrait(NpcEventSim.rival_ceo_portrait_member(rv)), ceo_name, "%s · %s" % [short_co_nm, String(rv.get("style", "稳健型"))], rel_col))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 5)
	hh.add_child(hv)

	var nh: HFlowContainer = HFlowContainer.new()
	nh.add_theme_constant_override("h_separation", 8)
	nh.add_theme_constant_override("v_separation", 4)
	hv.add_child(nh)
	nh.add_child(UiWidgets.make_label("【友商会谈 · 登门外交】%s · %s" % [String(rv["name"]), ceo_name], 16, ThemeFactory.COL_TEXT, true))
	if RivalAiSim.is_nemesis(state, int(rv.get("id", -1))):
		var nem_arch_i: Dictionary = RivalAiSim.nemesis_archetype(rv)
		nh.add_child(UiWidgets.make_badge("★ 宿敌 · %s" % String(nem_arch_i.get("label", "劲敌")), ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
	nh.add_child(UiWidgets.make_badge("当前关系：%s %s%d" % [rel_lbl, rsign, rel], rel_col, Color.WHITE))

	hv.add_child(UiWidgets.SpeechQuoteBox.new(NpcEventSim.rival_dialogue_line(state, rv), rel_col))

	# 对照设计稿 #21 01：关系条右端的「已解锁 …」徽章。
	# 解锁口径完全取自真实门槛（NpcEventSim.interact_with_rival：专利授权需关系≥10、渠道联促需关系≥20），
	# 工程内不存在「联姻」类玩法，故此处只标注真实可解锁的合作项。
	var rel_row: HBoxContainer = HBoxContainer.new()
	rel_row.add_theme_constant_override("separation", 10)
	hv.add_child(rel_row)
	rel_row.add_child(UiWidgets.RelationSpectrumBar.new(rel))
	var unlocked_items: Array = []
	if rel >= 20:
		unlocked_items.append("渠道联促")
	if rel >= 10:
		unlocked_items.append("专利授权")
	if unlocked_items.is_empty():
		rel_row.add_child(UiWidgets.make_badge("未解锁合作（专利授权需关系≥10 · 渠道联促需≥20）", ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_MUTED))
	else:
		rel_row.add_child(UiWidgets.make_badge("已解锁 %s" % " · ".join(unlocked_items), ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_NAVY))

	var rv_legs: Array = TalentSim.legends_for_company(state, data, rival_id)
	var leg_suffix: String = ""
	if not rv_legs.is_empty():
		var leg_names: Array = []
		for lg in rv_legs:
			leg_names.append("%s（%s）" % [String(lg["name"]), String(lg.get("employer_title", "核心高管"))])
		leg_suffix = "  ·  麾下名将：" + "、".join(leg_names)
	hv.add_child(UiWidgets.make_label("现金 %s · 声望 %d%s" % [
		ThemeFactory.fmt_compact_money(int(rv.get("cash", 200000))), int(rv.get("reputation", 25)), leg_suffix
	], 11, ThemeFactory.COL_AMBER_HOVER if not leg_suffix.is_empty() else ThemeFactory.COL_MUTED, true))

	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(box.get_viewport_rect().size.x if box.is_inside_tree() else 1280.0, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)

	var c_bf: int = RivalrySim.current_befriend_cost(state)
	var c_pr: int = NpcEventSim.rival_promo_cost(state)
	var c_lc: int = NpcEventSim.rival_license_cost(state)
	# 门槛口径同 NpcEventSim.interact_with_rival / RivalrySim.befriend_rival：点了必然被拒的动作直接置灰并说明原因，
	# 不再让玩家点了才吃到一句失败提示
	var dip_cd_left: int = maxi(0, 2 - (state.turn_index - int(rv.get("last_diplomacy_turn", -99))))
	var dip_cd_tip: String = "近期刚与 %s 谈判过，还需等待 %d 个月" % [String(rv["name"]), dip_cd_left]
	var r_acts: Array = [
		{"id": "befriend", "icon": "company", "title": "海淀茶话会 · 把酒结盟", "cost_val": c_bf, "cost": ThemeFactory.fmt_money(c_bf), "desc": "诚意拜访改善关系 +32、公司声望 +2，是打通渠道联促与专利合作的前提。", "btn": "设宴结盟", "col": ThemeFactory.COL_GREEN_DARK},
		{"id": "joint_promo", "icon": "market", "title": "渠道互换 · 联合促销", "cost_val": c_pr, "cost": "%s (需关系≥20)" % ThemeFactory.fmt_compact_money(c_pr), "desc": "共享双方中关村专卖客流：未来 2 个月全渠道销量 +15%，关系再 +8！", "btn": "签署联促", "col": ThemeFactory.COL_PRIMARY},
		{"id": "patent_license", "icon": "report", "title": "合法技术专利授权", "cost_val": c_lc, "cost": "%s (需关系≥10)" % ThemeFactory.fmt_compact_money(c_lc), "desc": "走白道合法购买底层专利：主力在研项目进度立刻 +24%，零诉讼风险！", "btn": "洽购专利", "col": ThemeFactory.COL_PURPLE},
		{"id": "pressure_clash", "icon": "promo", "title": "媒体喊话 · 正面叫板", "cost_val": 0, "cost": "免费 (关系−22)", "desc": "实力占优时震慑对手夺取声望 +3；若对手更强则可能反遭舆论反噬。", "btn": "公开叫板", "col": ThemeFactory.COL_RED_DARK},
	]
	for ra in r_acts:
		var raid: String = String(ra["id"])
		var ra_block: String = ""
		match raid:
			"befriend":
				if rel >= 80:
					ra_block = "与 %s 已是铁杆战略盟友，无需重复公关" % String(rv["name"])
				elif int(rv.get("last_befriend_turn", -99)) == state.turn_index:
					ra_block = "本月已拜访过 %s，下月可再次设宴深化关系" % String(rv["name"])
			"joint_promo":
				if rel < 20:
					ra_block = "与 %s 关系需达到 +20（行业友好）才可联合渠道促销，请先办茶话会" % String(rv["name"])
			"patent_license":
				if rel < 10:
					ra_block = "与 %s 关系需达到 +10 才愿合法授权专利（或走黑道去商战刺探）" % String(rv["name"])
				elif state.active_projects.is_empty():
					ra_block = "当前无在研项目，暂无需购买专利技术授权"
		if ra_block.is_empty() and raid != "befriend" and dip_cd_left > 0:
			ra_block = dip_cd_tip
		var ra_unafford: bool = int(ra["cost_val"]) > 0 and state.cash < int(ra["cost_val"])
		var ra_locked: bool = (not ra_block.is_empty()) or ra_unafford
		var rc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER if ra_locked else ra["col"], ThemeFactory.COL_SURFACE_RAISED)
		rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(rc)
		var card_vb: VBoxContainer = VBoxContainer.new()
		card_vb.add_theme_constant_override("separation", 8)
		rc.add_child(card_vb)
		var rrow: HBoxContainer = HBoxContainer.new()
		rrow.add_theme_constant_override("separation", 10)
		card_vb.add_child(rrow)
		var ric: PanelContainer = PanelContainer.new()
		ric.custom_minimum_size = Vector2(36, 36)
		ric.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ric.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER if ra_locked else ra["col"], 18, 1, 5, 5))
		ric.add_child(UiWidgets.make_inline_icon(String(ra["icon"]), 22))
		rrow.add_child(ric)
		var rvv: VBoxContainer = VBoxContainer.new()
		rvv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvv.add_theme_constant_override("separation", 3)
		rrow.add_child(rvv)
		var rth: HFlowContainer = HFlowContainer.new()
		rth.add_theme_constant_override("h_separation", 6)
		rth.add_theme_constant_override("v_separation", 3)
		rvv.add_child(rth)
		var rtl: Label = UiWidgets.make_label(String(ra["title"]), 14, ThemeFactory.COL_TEXT, true)
		rth.add_child(rtl)
		var pill_bg: Color = ThemeFactory.COL_RED_SOFT if ra_locked else ThemeFactory.COL_SURFACE_SOFT
		var pill_fg: Color = ThemeFactory.COL_RED_DARK if ra_locked else ra["col"]
		var pill_txt: String = ("资金不足 · " + String(ra["cost"])) if (ra_block.is_empty() and ra_unafford) else String(ra["cost"])
		rth.add_child(UiWidgets.make_badge(pill_txt, pill_bg, pill_fg))
		var rdl: Label = UiWidgets.make_label(String(ra["desc"]), 12, ThemeFactory.COL_TEXT_SUB)
		rdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rvv.add_child(rdl)
		var rb: Button = Button.new()
		rb.text = String(ra["btn"])
		rb.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(32.0))
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not ra_block.is_empty():
			rb.disabled = true
			rb.tooltip_text = ra_block
			ThemeFactory.style_role_button(rb, "neutral", 7)
		else:
			ThemeFactory.style_accent_button(rb, ra["col"], (ra["col"] as Color).lightened(0.1))
			if int(ra["cost_val"]) > 0:
				UiWidgets.apply_affordability(rb, state.cash, int(ra["cost_val"]))
		rb.pressed.connect(func() -> void: on_action.call(NpcEventSim.interact_with_rival(state, rival_id, raid), "fanfare"))
		card_vb.add_child(rb)

	# 该友商在售新品列表：支持直接洽谈代理分销或单品版权收购
	var rv_prods: Array = []
	for rp_it in state.rival_products:
		if int((rp_it as Dictionary).get("rival_id", -1)) == rival_id:
			rv_prods.append(rp_it)
	box.add_child(UiWidgets.make_section_header(
		"%s 在售新品 · 代理与单品版权收购（%d 款）" % [String(rv["name"]), rv_prods.size()],
		"关系友好(≥25)享进货 94 折、授权费 8 折与版权收购 88 折；买断产品后将直接并入我方自主产品线"
	))
	if rv_prods.is_empty():
		var emp_rp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(emp_rp)
		emp_rp.add_child(UiWidgets.make_label("该公司当前暂无在售独立新品（亦可在【卖场 → 友商新品】查看全村其他友商产品）。", 12, ThemeFactory.COL_MUTED))
	else:
		var max_ag_ri: int = EstateSim.max_agency_slots(state)
		var full_ag_ri: bool = state.agencies.size() >= max_ag_ri
		for raw_rp2 in rv_prods:
			var rp2: Dictionary = raw_rp2 as Dictionary
			var rpid2: int = int(rp2.get("id", -1))
			var t2: Dictionary = MarketSim.rival_product_terms(state, data, rp2)
			var signed2: bool = bool(t2["is_signed"])
			var blocked2: bool = bool(t2["agency_blocked_hostile"])
			var ag_tot2: int = int(t2["agency_total"])
			var buy2: int = int(t2["buyout_price"])
			var rpc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if signed2 else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_GREEN_SOFT if signed2 else ThemeFactory.COL_SURFACE)
			box.add_child(rpc)
			var rph: HBoxContainer = HBoxContainer.new()
			rph.add_theme_constant_override("separation", 10)
			rpc.add_child(rph)
			rph.add_child(UiWidgets.make_product_thumb(int(rp2.get("category_id", 0)), 44, ThemeFactory.COL_SURFACE_ALT))
			var rpv: VBoxContainer = VBoxContainer.new()
			rpv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rpv.add_theme_constant_override("separation", 3)
			rph.add_child(rpv)
			var rp_name: String = String(rp2.get("name", ""))
			var rp_qual: int = int(rp2.get("quality", 60))
			var product_title := UiWidgets.make_label("%s（%s · 评分 %d）" % [rp_name, String(t2["cat_name"]).split("/")[0], rp_qual], 13, ThemeFactory.COL_TEXT, true)
			product_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rpv.add_child(product_title)
			# 对照设计稿 #21 02：★评分 + 关系友好折扣标签
			# 折扣倍率与《中关村商报》口径一致，取自 MarketSim.rival_product_terms 的真实系数（版权 88 折 / 敌对 118%）
			var tag_row: HFlowContainer = HFlowContainer.new()
			tag_row.add_theme_constant_override("h_separation", 6)
			tag_row.add_theme_constant_override("v_separation", 4)
			rpv.add_child(tag_row)
			tag_row.add_child(UiWidgets.make_badge("★ 评分 %d" % rp_qual, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
			if rel >= 25:
				tag_row.add_child(UiWidgets.make_badge("关系友好 · 版权88折", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
			elif rel <= -20:
				tag_row.add_child(UiWidgets.make_badge("敌对关系 · 版权118%溢价", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
			else:
				tag_row.add_child(UiWidgets.make_badge("关系中立 · 无折扣", ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_MUTED))
			var developer := UiWidgets.make_label("核心技术：%s · 研发方：%s" % [rp_name, String(rp2.get("rival_name", String(rv["name"])))], 12, ThemeFactory.COL_TEXT_SUB)
			var terms := UiWidgets.make_label("进价 ¥%d → 零售 ¥%d · 授权费 %s · 版权买断价 %s" % [int(t2["cost_price"]), int(t2["retail_price"]), ThemeFactory.fmt_compact_money(int(t2["sign_fee"])), ThemeFactory.fmt_compact_money(buy2)], 12, ThemeFactory.COL_MUTED)
			for detail in [developer, terms]:
				detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				rpv.add_child(detail)
			var rpa: HFlowContainer = HFlowContainer.new()
			rpa.add_theme_constant_override("h_separation", 6)
			rpa.add_theme_constant_override("v_separation", 6)
			rpa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rph.add_child(rpa)
			var b_ag2: Button = Button.new()
			b_ag2.custom_minimum_size = Vector2(138, 30)
			if signed2:
				b_ag2.text = "已代理在售"
				b_ag2.disabled = true
			elif blocked2:
				b_ag2.text = "敌对拒签(需缓和)"
				b_ag2.disabled = true
			elif full_ag_ri:
				b_ag2.text = "卖场柜位已满"
				b_ag2.disabled = true
			else:
				b_ag2.text = "代理 (%s)" % ThemeFactory.fmt_compact_money(ag_tot2)
				ThemeFactory.style_accent_button(b_ag2, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_HOVER, Color.WHITE, 8)
				UiWidgets.apply_affordability(b_ag2, state.cash, ag_tot2)
				if not b_ag2.disabled:
					# 设计稿 #21 02 的「签约代理+首进」语义（按钮文案受不可改约束，用 tooltip 补足）
					b_ag2.tooltip_text = "签约代理+首进：授权费 %s + 首批 %d 台进货（进价 ¥%d/台），商品上架我方卖场专柜" % [ThemeFactory.fmt_compact_money(int(t2["sign_fee"])), int(t2["init_qty"]), int(t2["cost_price"])]
				var cap_rpid_a: int = rpid2
				b_ag2.pressed.connect(func() -> void: on_action.call(MarketSim.sign_rival_product_agency(state, data, cap_rpid_a), "cash"))
			rpa.add_child(b_ag2)
			var b_buy2: Button = Button.new()
			b_buy2.text = "收购版权 (%s)" % ThemeFactory.fmt_compact_money(buy2)
			b_buy2.custom_minimum_size = Vector2(138, 30)
			ThemeFactory.style_accent_button(b_buy2, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 8)
			UiWidgets.apply_affordability(b_buy2, state.cash, buy2)
			if not b_buy2.disabled:
				# 设计稿 #21 02 的「买断全部版权自研」语义（按钮文案受不可改约束，用 tooltip 补足）
				b_buy2.tooltip_text = "买断全部版权自研：一次性支付 %s 取得该产品全部版权，直接并入我方自主产品线" % ThemeFactory.fmt_compact_money(buy2)
			var cap_rpid_b: int = rpid2
			b_buy2.pressed.connect(func() -> void: on_action.call(MarketSim.acquire_rival_product(state, data, cap_rpid_b), "fanfare"))
			rpa.add_child(b_buy2)


static func render_poach_negotiate(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	talent_id: int,
	target_room: String,
	on_select_room: Callable,
	on_action: Callable,
	on_back: Callable
) -> void:
	if state == null or data == null or not data.talents_by_id.has(talent_id):
		box.add_child(UiWidgets.make_label("未找到该友商名将档案。", 13, ThemeFactory.COL_MUTED))
		return
	var t: Dictionary = data.talents_by_id[talent_id] as Dictionary
	var ps: Dictionary = TalentSim.get_poach_state(state, data, talent_id)
	var emp: Dictionary = ps["employer"] as Dictionary
	var pref: Dictionary = ps["preferred"] as Dictionary
	var will_v: int = int(ps["willingness"])
	var alert_v: int = int(ps["alertness"])
	var cd_left: int = int(ps["cooldown_left"])
	var talked_now: bool = bool(ps["talked_this_month"])
	var is_acq: bool = bool(emp.get("is_acquired", false))
	# 声望门槛同 TalentSim.approach_poach_target（ps.min_rep 已计入猎头渗透等修正）：不达标时四项攻心必然被拒
	var min_rep_p: int = int(ps.get("min_rep", 0))
	var rep_locked: bool = state.reputation < min_rep_p
	var emp_nm: String = String(emp.get("employer_name", "中关村友商"))
	var def_lbl: String = String(emp.get("defense_label", "防守稳固"))
	var def_score: int = int(emp.get("defense_score", 15))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 2399 + talent_id * 131 + will_v * 17 + alert_v * 7

	# 1. 顶部名将密约档案与实时心声卡
	var def_col: Color = ThemeFactory.COL_GREEN_DARK if is_acq else (ThemeFactory.COL_RED_DARK if def_score >= 22 else (ThemeFactory.COL_AMBER_HOVER if def_score >= 13 else ThemeFactory.COL_GREEN_DARK))
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	box.add_child(hh)
	hh.add_child(UiWidgets.make_framed_npc_card(ThemeFactory.get_staff_portrait(t), "传奇名将 · %s" % String(t.get("name", "")), "%s\n%s" % [emp_nm, String(t.get("employer_title", "核心高管"))], ThemeFactory.COL_GOLD))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 3)
	hh.add_child(hv)

	var tr_row: HFlowContainer = HFlowContainer.new()
	tr_row.add_theme_constant_override("h_separation", 8)
	tr_row.add_theme_constant_override("v_separation", 4)
	hv.add_child(tr_row)
	tr_row.add_child(UiWidgets.make_label("%s（%d岁）" % [String(t.get("name", "")), int(t.get("age", 30))], 16, ThemeFactory.COL_TEXT, true))
	var emp_title_s: String = String(t.get("employer_title", "核心高管"))
	var emp_badge_s: String = ("现任：%s" % emp_title_s) if emp_nm.is_empty() else ("现任：%s · %s" % [emp_nm, emp_title_s])
	tr_row.add_child(UiWidgets.make_badge(emp_badge_s, ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB))
	tr_row.add_child(UiWidgets.make_badge(def_lbl, ThemeFactory.COL_GREEN_SOFT if is_acq else (ThemeFactory.COL_RED_SOFT if def_score >= 22 else ThemeFactory.COL_AMBER_SOFT), def_col))
	if bool(emp.get("infiltrated", false)):
		tr_row.add_child(UiWidgets.make_badge("猎头渗透 · 5折/+15%把握", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	tr_row.add_child(UiWidgets.make_badge(NpcEventSim.staff_archetype_label(t), ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))

	var prof_p: Dictionary = TalentSim.talent_profile(t)
	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	hv.add_child(meta_row)
	meta_row.add_child(UiWidgets.make_label("专攻：%s" % String(prof_p.get("specialty_label", "核心业务")), 11, ThemeFactory.COL_TEXT_SUB))
	var pref_lbl: Label = UiWidgets.make_label("攻心偏好：%s（%s）" % [String(pref.get("label", "")), String(pref.get("hint", ""))], 11, ThemeFactory.COL_AMBER_HOVER, true)
	pref_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pref_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_row.add_child(pref_lbl)

	hv.add_child(UiWidgets.SpeechQuoteBox.new(String(ps.get("dialogue", "")), ThemeFactory.COL_GOLD))

	var bars_pad: MarginContainer = MarginContainer.new()
	bars_pad.add_theme_constant_override("margin_top", 8)
	bars_pad.add_theme_constant_override("margin_right", 12)
	hv.add_child(bars_pad)
	var bars_h: HBoxContainer = HBoxContainer.new()
	bars_h.add_theme_constant_override("separation", 16)
	bars_pad.add_child(bars_h)
	var will_bar:= UiWidgets.MilestoneBar.new(
		"跳槽动心度", will_v, 100, TalentSim.POACH_OFFER_MIN_WILLINGNESS, "★50可递约",
		ThemeFactory.COL_GREEN_DARK if will_v >= TalentSim.POACH_OFFER_MIN_WILLINGNESS else ThemeFactory.COL_AMBER_HOVER, true
	)
	bars_h.add_child(will_bar)
	var alert_col: Color = ThemeFactory.COL_RED_DARK if alert_v >= 50 else (ThemeFactory.COL_AMBER_HOVER if alert_v >= 25 else ThemeFactory.COL_MUTED)
	var alert_bar:= UiWidgets.MilestoneBar.new(
		"原东家警觉", alert_v, 100, 50, "▲50高危", alert_col, true
	)
	bars_h.add_child(alert_bar)

	# 2. 第一阶段：每月攻心公关（四选一）
	var stage1_sub: String = ""
	if rep_locked:
		stage1_sub = "公司声望 %d 未达 %d，对方不愿私下见面；提升声望或在商战发动【猎头渗透】后再约" % [state.reputation, min_rep_p]
	elif is_acq:
		stage1_sub = "原东家已被我司并购，可直接于下方发签约书归编"
	elif cd_left > 0:
		stage1_sub = "原东家刚加薪截胡，须等待 %d 个月冷静期后才可再约（期间警觉每月回落 -12）" % cd_left
	elif talked_now:
		stage1_sub = "本月已私下接触过 1 次（下月刷新）；若动心度已达 50% 可直接于下方发起正式签约"
	else:
		stage1_sub = "每月限选 1 项精准攻心：匹配名将性格偏好可额外 +10 动心，注意控制原东家警觉度"
	box.add_child(UiWidgets.make_section_header("第一阶段 · 私下攻心公关（已接触 %d 轮 · 推进下月警觉 -12）" % int(ps.get("talks_done", 0)), stage1_sub))

	var s_grid: GridContainer = GridContainer.new()
	s_grid.columns = ThemeFactory.responsive_grid_columns(box.get_viewport_rect().size.x if box.is_inside_tree() else 1280.0, 2, 430.0)
	s_grid.add_theme_constant_override("h_separation", 10)
	s_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(s_grid)

	var opts: Array = TalentSim.poach_approach_preview(state, data, talent_id)
	for raw_o in opts:
		var opt: Dictionary = raw_o as Dictionary
		var is_pref: bool = bool(opt.get("preferred", false))
		var o_cost: int = int(opt.get("cost", 0))
		var o_col: Color = ThemeFactory.COL_AMBER_HOVER if is_pref else ThemeFactory.COL_PRIMARY
		var oc: PanelContainer = UiWidgets.make_card(o_col if is_pref else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_WARNING if is_pref else ThemeFactory.COL_SURFACE)
		oc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_grid.add_child(oc)
		var ov: VBoxContainer = VBoxContainer.new()
		ov.add_theme_constant_override("separation", 3)
		oc.add_child(ov)

		var oh: HBoxContainer = HBoxContainer.new()
		oh.add_theme_constant_override("separation", 6)
		ov.add_child(oh)
		var otl: Label = UiWidgets.make_label(String(opt["title"]), 13, ThemeFactory.COL_TEXT, true)
		otl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		oh.add_child(otl)
		if is_pref:
			oh.add_child(UiWidgets.make_badge("★ 投其所好 +10", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		oh.add_child(UiWidgets.make_badge(ThemeFactory.fmt_compact_money(o_cost), ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT))

		var om: Label = UiWidgets.make_label("%s · 原东家警觉 +%d" % [String(opt["gain_hint"]), int(opt["alert_delta"])], 11, ThemeFactory.COL_GREEN_DARK if int(opt["alert_delta"]) <= 8 else ThemeFactory.COL_AMBER_HOVER, true)
		ov.add_child(om)
		var od: Label = UiWidgets.make_label(String(opt["desc"]), 11, ThemeFactory.COL_MUTED)
		od.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ov.add_child(od)

		var ob: Button = Button.new()
		var o_locked: bool = rep_locked or is_acq or cd_left > 0 or talked_now
		ob.text = ("声望不足（需 %d）" % min_rep_p) if rep_locked else ("已并购无需攻心" if is_acq else ("冷静期余 %d 月" % cd_left if cd_left > 0 else ("本月已接触（下月刷新）" if talked_now else String(opt["btn"]))))
		ob.custom_minimum_size = Vector2(0, 27)
		if o_locked:
			ob.disabled = true
		else:
			if is_pref:
				ThemeFactory.style_accent_button(ob, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			else:
				ThemeFactory.style_accent_button(ob, ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_PRIMARY, 8)
			UiWidgets.apply_affordability(ob, state.cash, o_cost)
			var sid_cap: String = String(opt["id"])
			ob.pressed.connect(func() -> void:
				on_action.call(TalentSim.approach_poach_target(state, data, talent_id, sid_cap, rng), "click")
			)
		ov.add_child(ob)

	# 3. 第二阶段：正式递交挖角签约书（选目标部门 + 三档筹码包）
	var s2_hdr: HBoxContainer = HBoxContainer.new()
	s2_hdr.add_theme_constant_override("separation", 8)
	box.add_child(s2_hdr)
	var s2_bar: ColorRect = ColorRect.new()
	s2_bar.color = ThemeFactory.COL_GOLD
	s2_bar.custom_minimum_size = Vector2(3, 16)
	s2_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s2_hdr.add_child(s2_bar)
	var s2_ttl: Label = UiWidgets.make_label("第二阶段 · 正式递交挖角签约书（动心 ≥ 50% 可尝试 · 警觉 ≥ 50 易触发竞业和解费）", 14, ThemeFactory.COL_TEXT, true)
	s2_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s2_ttl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s2_hdr.add_child(s2_ttl)
	var s2_dept_row: HFlowContainer = HFlowContainer.new()
	s2_dept_row.add_theme_constant_override("h_separation", 8)
	s2_dept_row.add_theme_constant_override("v_separation", 6)
	box.add_child(s2_dept_row)
	s2_dept_row.add_child(UiWidgets.make_label("拟分配部门：", 12, ThemeFactory.COL_MUTED, true))
	for rk in ["lab", "sales", "mgmt"]:
		var rk_s: String = String(rk)
		var rb: Button = Button.new()
		rb.text = "研发室" if rk_s == "lab" else ("销售展厅" if rk_s == "sales" else "管理部")
		rb.custom_minimum_size = Vector2(76, 28)
		ThemeFactory.style_role_button(rb, "agency" if target_room == rk_s else "secondary", 7)
		rb.pressed.connect(func() -> void: on_select_room.call(rk_s))
		s2_dept_row.add_child(rb)

	var pkg_row: HBoxContainer = HBoxContainer.new()
	pkg_row.add_theme_constant_override("separation", 10)
	box.add_child(pkg_row)
	for tier_k in ["standard", "premium", "partner"]:
		var tk: String = String(tier_k)
		var pv: Dictionary = TalentSim.poach_offer_preview(state, data, talent_id, tk)
		var pct: int = int(pv.get("success_pct", 0))
		var can_o: bool = bool(pv.get("can_offer", false))
		var pct_col: Color = ThemeFactory.COL_GREEN_DARK if pct >= 75 else (ThemeFactory.COL_AMBER_HOVER if pct >= 50 else ThemeFactory.COL_RED_DARK)
		var pct_bg: Color = ThemeFactory.COL_GREEN_SOFT if pct >= 75 else (ThemeFactory.COL_AMBER_SOFT if pct >= 50 else ThemeFactory.COL_RED_SOFT)
		var pc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD if tk == "partner" else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_RAISED if tk == "partner" else ThemeFactory.COL_SURFACE)
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pkg_row.add_child(pc)
		var pvb: VBoxContainer = VBoxContainer.new()
		pvb.add_theme_constant_override("separation", 4)
		pc.add_child(pvb)

		var ph: HBoxContainer = HBoxContainer.new()
		ph.add_theme_constant_override("separation", 6)
		pvb.add_child(ph)
		var ptl: Label = UiWidgets.make_label(String(pv.get("title", "")), 13, ThemeFactory.COL_TEXT, true)
		ptl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ph.add_child(ptl)
		ph.add_child(UiWidgets.make_badge("把握 %d%%" % pct, pct_bg, pct_col))

		pvb.add_child(UiWidgets.make_label("转会违约金：%s · 月薪 %s" % [ThemeFactory.fmt_compact_money(int(pv.get("fee", 0))), ThemeFactory.fmt_money(int(pv.get("new_salary", 600)))], 12, ThemeFactory.COL_TEXT, true))
		var pkl: Label = UiWidgets.make_label(String(pv.get("perk", "")), 11, ThemeFactory.COL_TEXT_SUB)
		pkl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pvb.add_child(pkl)
		var rkl: Label = UiWidgets.make_label(
			"并购接管：100% 稳签归编" if is_acq else "若谈崩：损定金 %s · 警觉+35 · 冷静2月" % ThemeFactory.fmt_compact_money(int(pv.get("deposit_if_fail", 0))),
			11, ThemeFactory.COL_GREEN_DARK if is_acq else ThemeFactory.COL_RED_DARK
		)
		rkl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rkl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pvb.add_child(rkl)

		var pb: Button = Button.new()
		pb.custom_minimum_size = Vector2(0, 30)
		if not can_o:
			pb.text = String(pv.get("reason", "条件未满"))
			pb.disabled = true
		else:
			pb.text = "立即签下归编" if is_acq else "递交签约书（%d%%把握）" % pct
			if tk == "partner":
				ThemeFactory.style_accent_button(pb, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			elif tk == "premium":
				ThemeFactory.style_accent_button(pb, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			else:
				ThemeFactory.style_accent_button(pb, ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK, 8)
			UiWidgets.attach_button_juice(pb)
			var tk_cap: String = tk
			pb.pressed.connect(func() -> void:
				var res: Dictionary = TalentSim.submit_poach_offer(state, data, talent_id, target_room, tk_cap, rng)
				on_action.call(res, "fanfare" if bool(res.get("ok", false)) else "alert")
			)
		pvb.add_child(pb)

	# 4. 底栏返回按钮与策略提示
	var frow: HBoxContainer = HBoxContainer.new()
	frow.name = "PoachFooterAction"
	frow.add_theme_constant_override("separation", 10)
	box.add_child(frow)
	var b_bk: Button = Button.new()
	b_bk.text = "← 返回友商名将录"
	b_bk.custom_minimum_size = Vector2(148, 30)
	ThemeFactory.style_ghost_button(b_bk, ThemeFactory.COL_PRIMARY, 8)
	b_bk.pressed.connect(on_back)
	frow.add_child(b_bk)
	var hint_f: Label = UiWidgets.make_label("当前现金 %s · 连续 2 月不联系动心 -6，法务防火墙可免高警觉竞业费。" % ThemeFactory.fmt_money(state.cash), 11, ThemeFactory.COL_MUTED)
	hint_f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_f.clip_text = true
	hint_f.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint_f.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_f.tooltip_text = hint_f.text
	frow.add_child(hint_f)


static func append_mentor_section(right_vbox: VBoxContainer, state: GameState, m: Dictionary, tid: int, on_notify: Callable) -> void:
	if state == null or int(m.get("age", 28)) < 60:
		return
	var cands: Array = TalentSim.mentor_candidates(state, tid)
	var cur_bound: int = int(state.mentor_links.get(str(tid), -1))
	var sec: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_AMBER_SOFT)
	right_vbox.add_child(sec)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	sec.add_child(vb)
	vb.add_child(UiWidgets.make_label("传帮带接班人（满 62 岁荣退自动传承）", 12, ThemeFactory.COL_GOLD_DARK, true))
	if cands.is_empty():
		vb.add_child(UiWidgets.make_label("同部门暂无年龄 <60 岁的年轻同事可绑定（招入新人后可指定额外 +3 精传）。", 11, ThemeFactory.COL_TEXT_SUB))
		return
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 4)
	vb.add_child(row)
	for i in range(mini(3, cands.size())):
		var cd: Dictionary = cands[i] as Dictionary
		var aid: int = int(cd.get("id", -1))
		var is_b: bool = (aid == cur_bound)
		var bt: Button = Button.new()
		bt.text = ("✓ 徒：%s" if is_b else "传 %s") % String(cd.get("name", ""))
		bt.tooltip_text = "指定为传帮带接班人，退休时额外 +3 技能传承"
		bt.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
		ThemeFactory.style_role_button(bt, "gold" if is_b else "secondary", 7)
		bt.pressed.connect(func() -> void:
			var next_a: int = -1 if is_b else aid
			on_notify.call(TalentSim.designate_successor(state, tid, next_a), "fanfare" if next_a >= 0 else "click")
		)
		row.add_child(bt)
