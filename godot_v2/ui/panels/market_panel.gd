class_name MarketPanel
extends RefCounted

# 中关村卖场与渠道中心主容器（1 行核心脉搏顶栏 + 4 段页签 + 4 个主副双栏子视图，零裸色值）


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
	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var is_narrow: bool = vp_w < UiWidgets.MASTER_DETAIL_NARROW_BP
	var stores: Array = EstateSim.sites_by_role(state, "store")
	var slot_bd: Dictionary = EstateSim.agency_slot_breakdown(state)
	var max_ag: int = int(slot_bd.get("total", 4))
	var slots_full: bool = state.agencies.size() >= max_ag

	# 1 行核心脉搏顶栏：柜位 pip + 浓缩状态胶囊 + 低频扩容紧凑键
	var pulse_bar: PanelContainer = PanelContainer.new()
	pulse_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 10, 5))
	body.add_child(pulse_bar)
	pulse_bar.visible = active_tab not in [2, 3] or not MarketSourcingView.compact_layout(body)

	var mhb: HBoxContainer = HBoxContainer.new()
	mhb.add_theme_constant_override("separation", 8)
	pulse_bar.add_child(mhb)
	mhb.add_child(UiWidgets.make_icon_badge("market", 18))

	var store_scale_txt: String = "总部展柜" if stores.is_empty() else "总部+%d卖场" % stores.size()
	var extra_bonus_s: int = int(slot_bd.get("doctrine_bonus", 0)) + int(slot_bd.get("perk_bonus", 0))
	var extra_part_s: String = (" + 天赋/流派 %d" % extra_bonus_s) if extra_bonus_s > 0 else ""
	var slot_tip: String = "代理柜位构成：总部基础 %d + 总部档位 %d + 总部扩建 %d + 销售展厅 %d + 专卖卖场 %d%s（全司上限 %d 款）" % [
		int(slot_bd.get("base", 4)),
		int(slot_bd.get("office_tier", 0)),
		int(slot_bd.get("hq_upgrade", 0)),
		int(slot_bd.get("sales_facility", 0)),
		int(slot_bd.get("stores", 0)),
		extra_part_s,
		int(slot_bd.get("cap", EstateSim.AGENCY_SLOT_CAP)),
	]
	var scale_lbl: Label = UiWidgets.make_label("%s · 柜位" % store_scale_txt, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
	scale_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	scale_lbl.tooltip_text = slot_tip
	scale_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mhb.add_child(scale_lbl)

	var pip_slots: UiWidgets.SlotPipBar = UiWidgets.SlotPipBar.new(state.agencies.size(), max_ag)
	pip_slots.tooltip_text = slot_tip
	pip_slots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mhb.add_child(pip_slots)

	# 关键状态胶囊（严控 1 行，不堆叠第二层）：宽屏最多显示 3 枚紧凑胶囊，其余汇总至悬停提示
	var pulse_tags: Array = _collect_pulse_tags(state, max_ag, slots_full)
	if not pulse_tags.is_empty():
		var all_tips: PackedStringArray = PackedStringArray()
		for pt_raw in pulse_tags:
			var pt: Dictionary = pt_raw as Dictionary
			all_tips.append("• %s：%s" % [String(pt["label"]), String(pt["tip"])])
		var full_tip: String = "\n".join(all_tips)
		var max_inline: int = 1 if (is_narrow or vp_w < 1180.0) else (2 if vp_w < 1340.0 else mini(3, pulse_tags.size()))
		for ti in range(max_inline):
			var pt_i: Dictionary = pulse_tags[ti] as Dictionary
			var b_txt: String = String(pt_i["label"])
			if ti == max_inline - 1 and pulse_tags.size() > max_inline:
				b_txt += " +%d" % (pulse_tags.size() - max_inline)
			var tag_pc: PanelContainer = UiWidgets.make_badge(b_txt, pt_i["bg"] as Color, pt_i["fg"] as Color)
			tag_pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tag_pc.mouse_filter = Control.MOUSE_FILTER_PASS
			tag_pc.tooltip_text = full_tip
			mhb.add_child(tag_pc)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mhb.add_child(spacer)

	var sales_lvl: int = EstateSim.facility_level(state, "sales")
	var sales_max: int = EstateSim.facility_max_level("sales")
	var b_sfac: Button = Button.new()
	b_sfac.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(26.0))
	b_sfac.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if sales_lvl >= sales_max:
		b_sfac.text = "展厅 Lv.%d" % sales_max
		b_sfac.tooltip_text = "销售展厅已满级（Lv.%d/%d）" % [sales_max, sales_max]
		b_sfac.disabled = true
		UiWidgets.style_console_key(b_sfac, false, ThemeFactory.COL_GOLD, true)
	else:
		var s_next: int = sales_lvl + 1
		var s_cost: int = EstateSim.facility_upgrade_cost(state, "sales", s_next)
		var s_def: Dictionary = ((EstateSim.FACILITY_DEFS["sales"] as Dictionary)["levels"] as Array)[s_next - 1]
		var s_gain: int = EstateSim.effective_slot_gain(state, 3)
		b_sfac.text = ("升级展厅+%d (%s)" % [s_gain, ThemeFactory.fmt_compact_money(s_cost)]) if s_gain > 0 else ("升级展厅 (%s)" % ThemeFactory.fmt_compact_money(s_cost))
		var s_slot_tip: String = ("代理柜位 +%d" % s_gain) if s_gain > 0 else ("代理柜位已满 %d 上限，升级仍增需求与吞吐" % EstateSim.AGENCY_SLOT_CAP)
		b_sfac.tooltip_text = "升级「%s」（Lv.%d→%d，%s）：%s" % [String(s_def.get("name", "")), sales_lvl, s_next, s_slot_tip, String(s_def.get("desc", ""))]
		UiWidgets.style_console_key(b_sfac, false, ThemeFactory.COL_AMBER, true)
		UiWidgets.apply_affordability(b_sfac, state.cash, s_cost)
		b_sfac.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_office_facility(state, "sales"), "unlock"))
	UiWidgets.attach_button_juice(b_sfac)
	if not is_narrow:
		mhb.add_child(b_sfac)
	else:
		b_sfac.free()

	var b_add_mall: Button = UiWidgets.make_icon_button("地图扩建卖场 →", "estate", 0.0)
	b_add_mall.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(26.0))
	b_add_mall.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiWidgets.style_console_key(b_add_mall, false, ThemeFactory.COL_GOLD, true)
	b_add_mall.pressed.connect(func() -> void: on_goto_map.call("store"))
	mhb.add_child(b_add_mall)

	# 4 段页签条
	var avail_cat_list: Array = MarketSim.available_catalog(state, data)
	var avail_cat_cnt: int = avail_cat_list.size()
	var top_active_id: int = 2 if (active_tab == 2 or active_tab == 3) else (4 if active_tab >= 4 else active_tab)
	var tab_items: Array = [
		{"id": 0, "label": "我的在售货架 (%d)" % (state.agencies.size() + state.own_products.size()), "icon": "market", "accent": ThemeFactory.COL_PRIMARY},
		{"id": 2, "label": "签约进货大厅 (%d)" % (avail_cat_cnt + state.rival_products.size()), "icon": "blueprint", "accent": ThemeFactory.COL_AGENCY},
		{"id": 1, "label": "订单与招标 (%d)" % state.pending_orders.size(), "icon": "projects", "accent": ThemeFactory.COL_GOLD},
		{"id": 4, "label": "下游分销渠道 (%d)" % state.distributors.size(), "icon": "talent", "accent": ThemeFactory.COL_PRIMARY},
	]
	body.add_child(UiWidgets.make_segmented_tab_bar(tab_items, top_active_id, func(sel_id: Variant) -> void:
		MarketShelfView.narrow_detail_open = false
		MarketSourcingView.narrow_detail_open = false
		MarketOrdersView.narrow_detail_open = false
		MarketDistributorsView.narrow_detail_open = false
		on_tab.call(int(sel_id))
	, ThemeFactory.COL_PRIMARY))

	if active_tab == 0:
		MarketShelfView.render(body, state, data, on_tab, on_notify, on_open_panel, on_upgrade_product, on_view_ad_map)
	elif active_tab == 1:
		MarketOrdersView.render(body, state, data, on_notify, func() -> void: on_tab.call(1))
	elif active_tab == 2 or active_tab == 3:
		MarketSourcingView.render(body, state, data, active_tab, on_tab, on_notify, on_open_panel, on_guide_pulse, on_goto_map, avail_cat_list)
	else:
		MarketDistributorsView.render(body, state, data, on_notify, on_open_panel, func() -> void: on_tab.call(4))


static func _collect_pulse_tags(state: GameState, max_ag: int, slots_full: bool) -> Array:
	var tags: Array = []
	if state.last_store_overflow_pct > 0:
		var ov_tip: String = "卖场吞吐饱和，销量按比例折损。扩建卖场/升级展厅可直接扩容。"
		var nxt_ch: int = _next_channel_for_overflow(state)
		if nxt_ch > 0:
			var nxt_info: Dictionary = MarketSim.sales_channel_info(state, nxt_ch)
			var after: int = MarketSim.preview_overflow_after_channel(state, nxt_ch)
			var after_txt: String = ("降至 %d%%" % after) if after > 0 else "完全消除"
			ov_tip = "升级渠道至【%s】可使溢出%s，或扩建卖场/升级展厅扩容。" % [String(nxt_info["name"]), after_txt]
		tags.append({
			"label": "客流溢出 %d%%" % state.last_store_overflow_pct,
			"tip": ov_tip,
			"bg": ThemeFactory.COL_RED_SOFT,
			"fg": ThemeFactory.COL_RED_DARK,
		})
	if slots_full:
		var at_cap_m: bool = max_ag >= EstateSim.AGENCY_SLOT_CAP
		tags.append({
			"label": ("柜位满上限 %d/%d" if at_cap_m else "柜位已满 %d/%d") % [state.agencies.size(), max_ag],
			"tip": ("已达全司代理柜位上限（%d 款），请回货架清仓腾位；扩建卖场仅增客流吞吐。" % EstateSim.AGENCY_SLOT_CAP) if at_cap_m else "升级销售展厅、扩建专卖卖场，或回货架清仓腾出代理柜位。",
			"bg": ThemeFactory.COL_AMBER_SOFT,
			"fg": ThemeFactory.COL_AMBER_HOVER,
		})
	var sp_bd: Dictionary = MarketSim.sales_power_breakdown(state)
	var sp_lift: int = int(sp_bd.get("total_lift_pct", 0))
	if sp_lift != 0:
		var sp_sign: String = "+" if sp_lift > 0 else ""
		tags.append({
			"label": "带货%s%d%%" % [sp_sign, sp_lift],
			"tip": "实时综合客流带货倍率 ×%.2f（专卖卖场引流 +%d%% · 销售团队 +%d%% · 全城品牌广宣 ×%.2f · 销售展厅 +%d%%）" % [
				float(sp_bd.get("total_mult", 1.0)),
				int(sp_bd.get("store_pct", 0)),
				int(sp_bd.get("team_pct", 0)),
				1.0 + float(int(sp_bd.get("brand_ad_pct", 0))) / 100.0,
				int(sp_bd.get("showroom_pct", 0)),
			],
			"bg": ThemeFactory.COL_GREEN_SOFT if sp_lift > 0 else ThemeFactory.COL_SURFACE_ALT,
			"fg": ThemeFactory.COL_GREEN_DARK if sp_lift > 0 else ThemeFactory.COL_TEXT_SUB,
		})
	var seas_i: Dictionary = MarketSim.seasonal_demand_info(state.month)
	if String(seas_i.get("code", "normal")) != "normal":
		var is_pk: bool = String(seas_i["code"]) == "peak"
		tags.append({
			"label": String(seas_i["label"]),
			"tip": "当前月份行业季节性客流与采购景气波动。",
			"bg": ThemeFactory.COL_AMBER_SOFT if is_pk else ThemeFactory.COL_SURFACE_ALT,
			"fg": ThemeFactory.COL_AMBER_HOVER if is_pk else ThemeFactory.COL_TEXT_SUB,
		})
	var eco_i: Dictionary = MarketSim.ecosystem_synergy_info(state)
	if bool(eco_i.get("active", false)):
		tags.append({
			"label": String(eco_i["label"]),
			"tip": "货架同时拥有现货自研软件与硬件，全线自研产品销量 +8%。",
			"bg": ThemeFactory.COL_GREEN_SOFT,
			"fg": ThemeFactory.COL_GREEN_DARK,
		})
	var suite_mkt: Dictionary = OperationsSim.active_product_suites(state)
	for sm_it in suite_mkt["suites"]:
		if bool((sm_it as Dictionary).get("active", false)):
			tags.append({
				"label": "套装·%s +%d%%" % [String(sm_it["name"]), int(round(float(sm_it["bonus"]) * 100.0))],
				"tip": String(sm_it["desc"]),
				"bg": ThemeFactory.COL_AMBER_SOFT,
				"fg": ThemeFactory.COL_AMBER_HOVER,
			})
	if not state.distributors.is_empty():
		var dist_pol_i: Dictionary = MarketSim.distributor_policy_info(state.distributor_policy)
		tags.append({
			"label": "下游分销 %d家" % state.distributors.size(),
			"tip": "已签约 %d 家下游分销代理商（%s），每月自动从自研现货批量提货。" % [state.distributors.size(), String(dist_pol_i["desc"])],
			"bg": ThemeFactory.COL_AGENCY_SOFT,
			"fg": ThemeFactory.COL_AGENCY_DARK,
		})
	return tags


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
