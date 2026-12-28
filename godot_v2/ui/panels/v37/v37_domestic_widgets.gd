class_name V37DomesticWidgets
extends RefCounted

# v3.7 缺失入口集中模块化挂载组件（严守零裸 Hex、字号 >= 12px、MOUSE_FILTER_PASS、旧入口零膨胀）

static var _tender_disc_idx: int = 1
static var _tender_prod_id: int = -1


static func reset_view_state() -> void:
	_tender_disc_idx = 1
	_tender_prod_id = -1


static func render_tender_banner(body: VBoxContainer, state: GameState, data: DataLoader, on_notify: Callable, on_refresh: Callable = Callable()) -> void:
	if state == null:
		return
	var act: Dictionary = state.domestic_tender_active
	if not act.is_empty():
		var ac: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN_SOFT)
		body.add_child(ac)
		var al: Label = UiWidgets.make_label("政企框架集采履约中 · 【%s】%s · 月净利 %s · 余 %d 月" % [
			String(act.get("buyer", "政企采购办")), String(act.get("product_name", "")),
			ThemeFactory.fmt_compact_money(int(act.get("monthly_net", 0))), int(act.get("months_left", 0))
		], 12, ThemeFactory.COL_GREEN_DARK, true)
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ac.add_child(al)

	var offer: Dictionary = state.domestic_tender_offer
	if offer.is_empty():
		return
	var target_cat: int = int(offer.get("category_id", -1))
	var cat_nm: String = String((data.categories_by_id.get(target_cat, {}) as Dictionary).get("name", "对应赛道")) if data != null else "对应赛道"
	var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD_DARK, ThemeFactory.COL_SURFACE_WARM)
	body.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	var hdr: HFlowContainer = HFlowContainer.new()
	hdr.add_theme_constant_override("h_separation", 8)
	vb.add_child(hdr)
	hdr.add_child(UiWidgets.make_label("年度政企框架集采开标 · %s" % String(offer.get("buyer", "政企采购办")), 14, ThemeFactory.COL_BRAND_NAVY, true))
	hdr.add_child(UiWidgets.make_badge("限定赛道：%s" % cat_nm, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))

	var elig_prods: Array = []
	for op_v in state.own_products:
		var od: Dictionary = op_v as Dictionary
		if int(od.get("category_id", -1)) == target_cat and not bool(od.get("obsolete", false)):
			elig_prods.append(od)
	if elig_prods.is_empty():
		var nl: Label = UiWidgets.make_label("当前无在售【%s】自研产品可投标。立项并推出该赛道自研品后，每年 4 月/10 月均可参与框架竞标。" % cat_nm, 12, ThemeFactory.COL_TEXT_SUB)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(nl)
		return

	var chosen: Dictionary = elig_prods[0] as Dictionary
	for ep_v in elig_prods:
		if int((ep_v as Dictionary).get("id", -1)) == _tender_prod_id:
			chosen = ep_v as Dictionary
			break
	var chosen_id: int = int(chosen["id"])
	var discs: Array[float] = [0.05, 0.15, 0.25, 0.35]
	var disc_v: float = discs[clampi(_tender_disc_idx, 0, discs.size() - 1)]
	var ev_t: Dictionary = DomesticSimExt.score_tender_bid(state, offer, chosen, disc_v)

	var p_row: HFlowContainer = HFlowContainer.new()
	p_row.add_theme_constant_override("h_separation", 6)
	p_row.add_theme_constant_override("v_separation", 6)
	vb.add_child(p_row)
	p_row.add_child(UiWidgets.make_label("投标品：", 12, ThemeFactory.COL_TEXT_SUB, true))
	for ep_v in elig_prods:
		var ep: Dictionary = ep_v as Dictionary
		var epid: int = int(ep["id"])
		var bp: Button = Button.new()
		bp.text = "%s (分%d)" % [String(ep.get("name", "")), int(ep.get("weighted_score", 60))]
		bp.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
		bp.mouse_filter = Control.MOUSE_FILTER_PASS
		if epid == chosen_id:
			ThemeFactory.style_accent_button(bp, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
		else:
			ThemeFactory.style_ghost_button(bp, ThemeFactory.COL_TEXT_SUB, 8)
		bp.pressed.connect(func() -> void:
			_tender_prod_id = epid
			if on_refresh.is_valid():
				on_refresh.call()
		)
		p_row.add_child(bp)

	var d_row: HFlowContainer = HFlowContainer.new()
	d_row.add_theme_constant_override("h_separation", 6)
	d_row.add_theme_constant_override("v_separation", 6)
	vb.add_child(d_row)
	d_row.add_child(UiWidgets.make_label("基准价让利：", 12, ThemeFactory.COL_TEXT_SUB, true))
	for di in range(discs.size()):
		var bd: Button = Button.new()
		bd.text = "让利 %d%%" % int(round(discs[di] * 100.0))
		bd.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
		bd.mouse_filter = Control.MOUSE_FILTER_PASS
		if di == _tender_disc_idx:
			ThemeFactory.style_accent_button(bd, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_HOVER, Color.WHITE, 8)
		else:
			ThemeFactory.style_ghost_button(bd, ThemeFactory.COL_TEXT_SUB, 8)
		var di_c: int = di
		bd.pressed.connect(func() -> void:
			_tender_disc_idx = di_c
			if on_refresh.is_valid():
				on_refresh.call()
		)
		d_row.add_child(bd)

	var will_w: bool = bool(ev_t.get("will_win", false))
	var pay_t: Dictionary = DomesticSimExt.preview_tender_payout(state, data, chosen, disc_v)
	var sc_l: Label = UiWidgets.make_label("预计综合评标 %.1f 分 / 中标线 %.1f 分（%s）· 预计月净利 %s（6月共 %s · 月供 %d 套/台 + 标准进度 +8%%）" % [
		float(ev_t["score"]),
		float(ev_t["threshold"]),
		"预计中标" if will_w else "分数偏低，可加大让利或点亮 ERP/国产芯片",
		ThemeFactory.fmt_compact_money(int(pay_t.get("monthly_net", 0))),
		ThemeFactory.fmt_compact_money(int(pay_t.get("total_6m_net", 0))),
		int(pay_t.get("monthly_units", 18)),
	], 12, ThemeFactory.COL_GREEN_DARK if will_w else ThemeFactory.COL_AMBER_HOVER, true)
	sc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sc_l)

	var b_sub: Button = Button.new()
	b_sub.text = "提交政企框架投标书"
	b_sub.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
	b_sub.mouse_filter = Control.MOUSE_FILTER_PASS
	ThemeFactory.style_role_button(b_sub, "positive" if will_w else "gold", 6)
	b_sub.pressed.connect(func() -> void: on_notify.call(DomesticSimExt.submit_tender_bid(state, data, chosen_id, disc_v), "fanfare"))
	vb.add_child(b_sub)


static func render_factory_yield_card(parent: VBoxContainer, state: GameState, on_action: Callable) -> void:
	if state == null:
		return
	var info: Dictionary = FactorySim.factory_yield_info(state)
	var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE_RAISED)
	parent.add_child(card)
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 6)
	card.add_child(row)
	var lv: int = int(info["level"])
	row.add_child(UiWidgets.make_label("工艺良率 · %s" % String(info["label"]), 13, ThemeFactory.COL_BRAND_NAVY, true))
	row.add_child(UiWidgets.make_badge("单件降本 -%d%% · 品质 +%d · 缺陷增速 -%d%%" % [
		int(info["cost_disc_pct"]), int(info["quality_bonus"]), int(info["bug_cut_pct"])
	], ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
	if lv < 3:
		var nxt_c: int = int(info["next_cost"])
		var b_up: Button = Button.new()
		b_up.text = "升级至 Lv.%d (%s)" % [lv + 1, ThemeFactory.fmt_compact_money(nxt_c)] if bool(info["has_factory"]) else "需先建自有工厂"
		b_up.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(32))
		b_up.mouse_filter = Control.MOUSE_FILTER_PASS
		b_up.disabled = not bool(info["can_upgrade"])
		ThemeFactory.style_role_button(b_up, "positive", 6)
		b_up.pressed.connect(func() -> void: on_action.call(FactorySim.upgrade_factory_yield(state), "fanfare"))
		row.add_child(b_up)
	else:
		row.add_child(UiWidgets.make_badge("已达顶级工艺 Lv.3", ThemeFactory.COL_GREEN_DARK, Color.WHITE))


static func render_expat_dispatch_section(parent: VBoxContainer, state: GameState, member: Dictionary, tid: int, on_notify: Callable) -> void:
	if state == null or not state.sv_opened or member.is_empty():
		return
	if String(member.get("region", "")) == "sv":
		return
	var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_CITY_SV, ThemeFactory.COL_SURFACE_RAISED)
	parent.add_child(card)
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	card.add_child(row)
	if bool(member.get("expat_sv", false)):
		var elapsed: int = state.turn_index - int(member.get("expat_start_turn", state.turn_index))
		var accl: bool = bool(member.get("expat_exempt", false)) or elapsed >= 6
		row.add_child(UiWidgets.make_badge("硅谷驻点中 · 津贴 +15%", ThemeFactory.COL_CITY_SV, Color.WHITE))
		row.add_child(UiWidgets.make_label("已驻美 %d 月（%s）" % [elapsed, "已进入满效接力，硅谷蓝图/S线提速" if accl else "跨文化磨合期，将陆续寄回湾区家书"], 12, ThemeFactory.COL_TEXT_SUB))
	else:
		var loyal: int = int(member.get("loyalty", 60))
		var exempt: bool = loyal >= 80 or bool(member.get("partner", false))
		row.add_child(UiWidgets.make_label("跨洋驻点：%s" % ("老将忠诚≥80，赴美免 6 月磨合" if exempt else "前 6 月磨合，满期提速硅谷蓝图"), 12, ThemeFactory.COL_TEXT_SUB))
		var b_ex: Button = Button.new()
		b_ex.text = "外派硅谷驻点 (+15%津贴)"
		b_ex.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
		b_ex.mouse_filter = Control.MOUSE_FILTER_PASS
		ThemeFactory.style_role_button(b_ex, "primary", 6)
		b_ex.pressed.connect(func() -> void: on_notify.call(DomesticSimExt.dispatch_zgc_expat(state, tid), "unlock"))
		row.add_child(b_ex)


static func render_agency_leap_section(parent: VBoxContainer, state: GameState, data: DataLoader, ag: Dictionary, on_notify: Callable) -> void:
	if state == null or ag.is_empty():
		return
	var cid: int = int(ag.get("category_id", -1))
	var info: Dictionary = MarketSim.agency_leap_info(state, cid)
	if not bool(info.get("available", false)) and not bool(info.get("done", false)):
		return
	var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE_RAISED)
	parent.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	if bool(info.get("done", false)):
		var r_lbl: String = "联合本土化" if String(info.get("route", "")) == "joint" else "自立门户"
		vb.add_child(UiWidgets.make_label("贸→工→技跃迁已完成 · 路线：【%s】" % r_lbl, 12, ThemeFactory.COL_GREEN_DARK, true))
		return
	vb.add_child(UiWidgets.make_label("贸→工→技跃迁就绪（核心代理可升级自研底座）", 13, ThemeFactory.COL_BRAND_NAVY, true))
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	vb.add_child(row)
	var j_cost: int = int(info.get("joint_cost", 20000))
	var b_j: Button = Button.new()
	b_j.text = "联合本土化 (%s · 起步+10%%)" % ThemeFactory.fmt_compact_money(j_cost)
	b_j.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
	b_j.mouse_filter = Control.MOUSE_FILTER_PASS
	ThemeFactory.style_role_button(b_j, "primary", 6)
	UiWidgets.apply_affordability(b_j, state.cash, j_cost)
	b_j.pressed.connect(func() -> void: on_notify.call(MarketSim.execute_agency_leap(state, data, cid, "joint"), "unlock"))
	row.add_child(b_j)
	var b_ind: Button = UiWidgets.make_confirm_action_button(
		"自立门户 (科技费-20%)",
		"确认断代自立?",
		func() -> void: on_notify.call(MarketSim.execute_agency_leap(state, data, cid, "independent"), "unlock"),
		"gold", 3.0, 30.0
	)
	row.add_child(b_ind)


static func render_wind_rumors_strip(parent: VBoxContainer, state: GameState, max_rows: int = 4) -> void:
	if state == null or state.wind_rumors.is_empty():
		return
	var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_IN_TRANSIT, ThemeFactory.COL_SURFACE_WARM)
	parent.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)
	vb.add_child(UiWidgets.make_label("经贸风向与线报角栏（近期 %d 条）" % mini(max_rows, state.wind_rumors.size()), 13, ThemeFactory.COL_BRAND_NAVY, true))
	var total_n: int = state.wind_rumors.size()
	var start_i: int = maxi(0, total_n - max_rows)
	for i in range(total_n - 1, start_i - 1, -1):
		var rec: Dictionary = state.wind_rumors[i] as Dictionary
		var tag_s: String = String(rec.get("tag", "风声" if String(rec.get("stage", "")) == "clue" else "线报"))
		var ym_i: int = int(rec.get("ym", 0))
		var ym_s: String = "%d-%02d " % [int(ym_i / 100), ym_i % 100] if ym_i > 0 else ""
		var l: Label = UiWidgets.make_label("[%s] %s%s" % [tag_s, ym_s, String(rec.get("text", ""))], 12, ThemeFactory.COL_TEXT_SUB)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(l)


static func render_sv_extras(body: VBoxContainer, state: GameState, data: DataLoader, on_notify: Callable) -> void:
	if state == null:
		return
	# 1. 在研 / 待回传硅谷蓝图明细列表
	if state.sv_opened and not state.sv_blueprints.is_empty():
		var bp_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_CITY_SV, ThemeFactory.COL_SURFACE_RAISED)
		body.add_child(bp_card)
		var bv: VBoxContainer = VBoxContainer.new()
		bv.add_theme_constant_override("separation", 4)
		bp_card.add_child(bv)
		bv.add_child(UiWidgets.make_label("跨洋蓝图进度台账（共 %d 份）" % state.sv_blueprints.size(), 13, ThemeFactory.COL_CITY_SV, true))
		for bp_v in state.sv_blueprints:
			var bp: Dictionary = bp_v as Dictionary
			var is_rd: bool = bool(bp.get("ready", false))
			var st_s: String = "待回传（下次同赛道自研立项自动激活：起步+15%%、品质上限+%d）" % int(bp.get("quality_cap_bonus", 3)) if is_rd else "在研中 · 剩 %d 月" % int(bp.get("months_left", 1))
			var bl: Label = UiWidgets.make_label("• %s · %s" % [String(bp.get("cat_name", "品类")), st_s], 12, ThemeFactory.COL_GREEN_DARK if is_rd else ThemeFactory.COL_TEXT_SUB)
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bv.add_child(bl)

	# 2. 2001-06..2003-06 硅谷网泡清盘拍卖会（6 项抄底拍品）
	var lots: Array = CapitalShortSim.bubble_auction_list(state)
	if not lots.is_empty():
		var auc_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD_DARK, ThemeFactory.COL_SURFACE_WARM)
		body.add_child(auc_card)
		var av: VBoxContainer = VBoxContainer.new()
		av.add_theme_constant_override("separation", 6)
		auc_card.add_child(av)
		av.add_child(UiWidgets.make_label("网泡寒冬清盘拍卖会（剩 %d 月 · 抄底计入湾区抄底成就）" % SiliconValleySim.bubble_months_left(state.year, state.month), 13, ThemeFactory.COL_GOLD_DARK, true))
		for lot_v in lots:
			var lot: Dictionary = lot_v as Dictionary
			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			av.add_child(row)
			var txt_l: Label = UiWidgets.make_label("%s — %s" % [String(lot["name"]), String(lot["desc"])], 12, ThemeFactory.COL_TEXT)
			txt_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			txt_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(txt_l)
			var b_lot: Button = Button.new()
			b_lot.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
			b_lot.mouse_filter = Control.MOUSE_FILTER_PASS
			if bool(lot["bought"]):
				b_lot.text = "已拍得"
				b_lot.disabled = true
				ThemeFactory.style_ghost_button(b_lot, ThemeFactory.COL_GREEN_DARK, 6)
			else:
				b_lot.text = "竞拍 %s" % ThemeFactory.fmt_compact_money(int(lot["cost"]))
				b_lot.disabled = not bool(lot["can_buy"])
				ThemeFactory.style_role_button(b_lot, "gold", 6)
				var lid_c: String = String(lot["id"])
				b_lot.pressed.connect(func() -> void: on_notify.call(CapitalShortSim.buy_bubble_auction_lot(state, lid_c), "fanfare"))
			row.add_child(b_lot)

	# 3. 当代活跃海外巨头名录（消费 24 家 overseas_companies）
	if data != null and not data.overseas_companies.is_empty():
		var act_ov: Array = []
		for co_v in data.overseas_companies:
			var co: Dictionary = co_v as Dictionary
			var fy: int = int(co.get("founded_year", 1984))
			var ey: int = int(co.get("exit_year", 9999))
			if state.year >= fy and (ey <= 0 or state.year <= ey):
				act_ov.append(co)
		if not act_ov.is_empty():
			var ov_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_RAISED)
			body.add_child(ov_card)
			var ovv: VBoxContainer = VBoxContainer.new()
			ovv.add_theme_constant_override("separation", 4)
			ov_card.add_child(ovv)
			ovv.add_child(UiWidgets.make_label("海外同期竞争对手（当前活跃 %d / %d 家，影响节点饱和竞争）" % [act_ov.size(), data.overseas_companies.size()], 13, ThemeFactory.COL_BRAND_NAVY, true))
			var flow: HFlowContainer = HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 6)
			flow.add_theme_constant_override("v_separation", 4)
			ovv.add_child(flow)
			for co_v in act_ov.slice(0, 12):
				var co: Dictionary = co_v as Dictionary
				var rg: String = String((GlobalTradeSim.NODES.get(String(co.get("region", "")), {}) as Dictionary).get("short", String(co.get("region", ""))))
				flow.add_child(UiWidgets.make_badge("%s · %s" % [String(co.get("name", "")), rg], ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
