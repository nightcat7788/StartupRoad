class_name MarketPanel
extends RefCounted

# 中关村卖场与代理签约大厅主容器 V2.8（模块化拆分为 Shelf / Orders / Sourcing / Distributors 四个子视图，零裸色值）


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	active_tab: int,
	on_tab: Callable,
	on_notify: Callable,
	on_open_panel: Callable,
	on_goto_map: Callable,
	on_guide_pulse: Callable,
	on_upgrade_product: Callable = Callable(),
	on_view_ad_map: Callable = Callable()
) -> void:
	var stores: Array = EstateSim.sites_by_role(state, "store")
	var slot_bd: Dictionary = EstateSim.agency_slot_breakdown(state)
	var max_ag: int = int(slot_bd.get("total", 4))
	var slots_full: bool = state.agencies.size() >= max_ag

	var mall_deck: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_WARM, false, 9, 5)
	body.add_child(mall_deck)
	var mvb: VBoxContainer = VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 4)
	mall_deck.add_child(mvb)

	var mhb: HBoxContainer = HBoxContainer.new()
	mhb.add_theme_constant_override("separation", 8)
	mvb.add_child(mhb)
	mhb.add_child(UiWidgets.make_icon_badge("market", 22))
	var store_scale_txt: String = "总部展柜" if stores.is_empty() else "总部+%d座卖场" % stores.size()
	var m_info_bay: PanelContainer = PanelContainer.new()
	m_info_bay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_info_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 9, 4))
	mhb.add_child(m_info_bay)
	var m_ihb: HBoxContainer = HBoxContainer.new()
	m_ihb.add_theme_constant_override("separation", 8)
	m_info_bay.add_child(m_ihb)
	var ml_info: Label = UiWidgets.make_label("%s  ·  月吞吐 %d台" % [store_scale_txt, EstateSim.total_store_capacity(state)], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
	ml_info.mouse_filter = Control.MOUSE_FILTER_STOP
	ml_info.tooltip_text = "代理柜位构成：总部基础 %d + 总部档位 %d + 总部扩建 %d + 销售展厅设施 %d + 专卖卖场(含升级/买断) %d（上限 %d 款）" % [
		int(slot_bd.get("base", 4)),
		int(slot_bd.get("office_tier", 0)),
		int(slot_bd.get("hq_upgrade", 0)),
		int(slot_bd.get("sales_facility", 0)),
		int(slot_bd.get("stores", 0)),
		int(slot_bd.get("cap", 36)),
	]
	ml_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ml_info.clip_text = true
	ml_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	m_ihb.add_child(ml_info)
	m_ihb.add_child(UiWidgets.make_v_divider(Color(0.55, 0.50, 0.40, 0.32), 14))
	m_ihb.add_child(UiWidgets.make_label("柜位", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true))
	var pip_slots: UiWidgets.SlotPipBar = UiWidgets.SlotPipBar.new(state.agencies.size(), max_ag)
	pip_slots.tooltip_text = ml_info.tooltip_text
	m_ihb.add_child(pip_slots)

	var sales_lvl: int = EstateSim.facility_level(state, "sales")
	var sales_max: int = EstateSim.facility_max_level("sales")
	var b_sfac: Button = Button.new()
	b_sfac.custom_minimum_size = Vector2(174, ThemeFactory.eff_btn_height(28.0))
	b_sfac.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if sales_lvl >= sales_max:
		b_sfac.text = "销售展厅 Lv.%d/%d" % [sales_max, sales_max]
		b_sfac.disabled = true
		UiWidgets.style_console_key(b_sfac, false, ThemeFactory.COL_GOLD, true)
	else:
		var s_next: int = sales_lvl + 1
		var s_cost: int = EstateSim.facility_upgrade_cost(state, "sales", s_next)
		var s_def: Dictionary = ((EstateSim.FACILITY_DEFS["sales"] as Dictionary)["levels"] as Array)[s_next - 1]
		b_sfac.text = "升级展厅 柜位+3 (Lv.%d→%d · %s)" % [sales_lvl, s_next, ThemeFactory.fmt_compact_money(s_cost)]
		b_sfac.tooltip_text = "升级「%s」：%s" % [String(s_def.get("name", "")), String(s_def.get("desc", ""))]
		UiWidgets.style_console_key(b_sfac, false, ThemeFactory.COL_AMBER, true)
		UiWidgets.apply_affordability(b_sfac, state.cash, s_cost)
		b_sfac.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_office_facility(state, "sales"), "unlock"))
	UiWidgets.attach_button_juice(b_sfac)
	mhb.add_child(b_sfac)

	var b_add_mall: Button = UiWidgets.make_icon_button("地图扩建卖场 →", "estate", 0.0)
	b_add_mall.custom_minimum_size = Vector2(130, ThemeFactory.eff_btn_height(28.0))
	b_add_mall.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiWidgets.style_console_key(b_add_mall, false, ThemeFactory.COL_GOLD, true)
	b_add_mall.pressed.connect(func() -> void: on_goto_map.call("store"))
	mhb.add_child(b_add_mall)

	# 页内「我的在售货架 / 下架仓库」切换挂在顶栏行尾（对照图 02 右上），只在货架页出现
	if active_tab == 0:
		MarketShelfView.render_page_switch(mhb, state, on_tab)

	# 状态徽章带（满柜 / 季节行情 / 软硬联动 / 套装加成 / 客流溢出 / 下游分销）
	var mbadges: HFlowContainer = HFlowContainer.new()
	mbadges.add_theme_constant_override("h_separation", 6)
	mbadges.add_theme_constant_override("v_separation", 4)
	if slots_full:
		mbadges.add_child(UiWidgets.make_badge("柜位已满 %d/%d" % [state.agencies.size(), max_ag], ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	var seas_i: Dictionary = MarketSim.seasonal_demand_info(state.month)
	if String(seas_i.get("code", "normal")) != "normal":
		var is_pk: bool = String(seas_i["code"]) == "peak"
		mbadges.add_child(UiWidgets.make_badge(String(seas_i["label"]), ThemeFactory.COL_AMBER_SOFT if is_pk else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_AMBER_HOVER if is_pk else ThemeFactory.COL_TEXT_SUB))
	var eco_i: Dictionary = MarketSim.ecosystem_synergy_info(state)
	if bool(eco_i.get("active", false)):
		var eco_b: Control = UiWidgets.make_badge(String(eco_i["label"]), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK)
		eco_b.tooltip_text = "公司货架同时拥有现货自研软件与自研硬件，全线自研产品获得 +8% 生态联动销量！"
		mbadges.add_child(eco_b)
	var suite_mkt: Dictionary = OperationsSim.active_product_suites(state)
	for sm_it in suite_mkt["suites"]:
		if bool((sm_it as Dictionary).get("active", false)):
			var sb_m: Control = UiWidgets.make_badge("套装·%s +%d%%" % [String(sm_it["name"]), int(round(float(sm_it["bonus"]) * 100.0))], ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER)
			sb_m.tooltip_text = String(sm_it["desc"])
			mbadges.add_child(sb_m)
	if state.last_store_overflow_pct > 0:
		var ov_txt: String = "客流溢出 %d%% · 建议扩建卖场" % state.last_store_overflow_pct
		var ov_tip: String = "卖场吞吐饱和，销量按比例折损。扩建卖场/升级展厅可直接扩容。"
		var nxt_ch: int = _next_channel_for_overflow(state)
		if nxt_ch > 0:
			var nxt_info: Dictionary = MarketSim.sales_channel_info(state, nxt_ch)
			var after: int = MarketSim.preview_overflow_after_channel(state, nxt_ch)
			var after_txt: String = ("降至 %d%%" % after) if after > 0 else "完全消除"
			ov_txt = "客流溢出 %d%% · 升级【%s】可%s" % [state.last_store_overflow_pct, String(nxt_info["name"]), after_txt]
			ov_tip = "卖场吞吐饱和，销量按比例折损。两条解法：\n① 升级渠道到【%s】→ 溢出%s（外部摊位分担客流，无资本支出）\n② 扩建卖场/升级展厅 → 直接扩容" % [String(nxt_info["name"]), after_txt]
		var ov_b: Control = UiWidgets.make_badge(ov_txt, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK)
		ov_b.tooltip_text = ov_tip
		mbadges.add_child(ov_b)
	if not state.distributors.is_empty():
		var dist_pol_i: Dictionary = MarketSim.distributor_policy_info(state.distributor_policy)
		var dist_b: Control = UiWidgets.make_badge("下游代理 %d家 · %s" % [state.distributors.size(), String(dist_pol_i["name"])], ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK)
		dist_b.tooltip_text = "已签约 %d 家下游分销代理商（%s），每月自动从自研现货批量提货，不占用自有门店客流上限" % [state.distributors.size(), String(dist_pol_i["desc"])]
		mbadges.add_child(dist_b)
	if mbadges.get_child_count() > 0:
		mvb.add_child(mbadges)
	else:
		mbadges.free()

	# V2.8 统一四段式 SegmentedTabBar；页签顺序对照参考图 01：我的在售货架 → 签约进货大厅 → 订单与招标 → 下游分销渠道
	var avail_cat_list: Array = MarketSim.available_catalog(state, data)
	var avail_cat_cnt: int = avail_cat_list.size()
	var top_active_id: int = 2 if (active_tab == 2 or active_tab == 3) else (4 if active_tab >= 4 else active_tab)
	var tab_items: Array = [
		{"id": 0, "label": "我的在售货架 (%d)" % (state.agencies.size() + state.own_products.size()), "icon": "market", "accent": ThemeFactory.COL_PRIMARY},
		{"id": 2, "label": "签约进货大厅 (%d)" % (avail_cat_cnt + state.rival_products.size()), "icon": "blueprint", "accent": ThemeFactory.COL_AGENCY},
		{"id": 1, "label": "订单与招标 (%d)" % state.pending_orders.size(), "icon": "projects", "accent": ThemeFactory.COL_GOLD},
		{"id": 4, "label": "下游分销渠道 (%d)" % state.distributors.size(), "icon": "talent", "accent": ThemeFactory.COL_PRIMARY},
	]
	mvb.add_child(UiWidgets.make_segmented_tab_bar(tab_items, top_active_id, func(sel_id: Variant) -> void:
		on_tab.call(int(sel_id))
	, ThemeFactory.COL_PRIMARY))

	if active_tab == 0:
		MarketShelfView.render(body, state, data, on_tab, on_notify, on_open_panel, on_upgrade_product, on_view_ad_map)
	elif active_tab == 1:
		MarketOrdersView.render(body, state, data, on_notify)
	elif active_tab == 2 or active_tab == 3:
		MarketSourcingView.render(body, state, data, active_tab, on_tab, on_notify, on_open_panel, on_guide_pulse, on_goto_map, avail_cat_list)
	else:
		MarketDistributorsView.render(body, state, data, on_notify, on_open_panel)


static func _next_channel_for_overflow(state: GameState) -> int:
	if state == null or state.last_store_overflow_pct <= 0:
		return 0
	var best: int = 0
	var best_after: int = state.last_store_overflow_pct
	for ci in range(1, MarketSim.SALES_CHANNELS.size()):
		var after: int = MarketSim.preview_overflow_after_channel(state, ci)
		if after < best_after:
			best_after = after
			best = ci
	return best
