class_name MarketPanel
extends RefCounted

# 中关村卖场与代理签约大厅（从 GamePanels 随需抽离，消除 24 款硬截断并接入统一支付能力置灰）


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
	# 1. 顶部原生游戏「旗舰展厅指令带」（护眼暖石托盘 + 可视化柜位刻度 + 3D 浮雕页签）
	var mall_deck: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(Color("#F3EFE5"), ThemeFactory.COL_GOLD, Color(0.45, 0.40, 0.32, 0.04), false, 11, 6)
	body.add_child(mall_deck)
	var mvb: VBoxContainer = VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 6)
	mall_deck.add_child(mvb)

	var mhb: HBoxContainer = HBoxContainer.new()
	mhb.add_theme_constant_override("separation", 8)
	mvb.add_child(mhb)
	mhb.add_child(UiWidgets.make_icon_badge("market", 22))
	var store_scale_txt: String = "总部展柜" if stores.is_empty() else "总部+%d座卖场" % stores.size()
	var m_info_bay: PanelContainer = PanelContainer.new()
	m_info_bay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_info_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(Color("#E6E0D3"), Color("#CFC6B4"), 9, 4))
	mhb.add_child(m_info_bay)
	var m_ihb: HBoxContainer = HBoxContainer.new()
	m_ihb.add_theme_constant_override("separation", 8)
	m_info_bay.add_child(m_ihb)
	var ml_info: Label = UiWidgets.make_label("%s  ·  月吞吐 %d台" % [store_scale_txt, EstateSim.total_store_capacity(state)], 12, ThemeFactory.COL_TEXT, true)
	ml_info.mouse_filter = Control.MOUSE_FILTER_STOP
	ml_info.tooltip_text = "代理柜位构成：总部基础 %d + 总部档位 %d + 总部扩建 %d + 销售展厅设施 %d + 专卖卖场(含升级/买断) %d（上限 %d 款）" % [
		int(slot_bd.get("base", 4)),
		int(slot_bd.get("office_tier", 0)),
		int(slot_bd.get("hq_upgrade", 0)),
		int(slot_bd.get("sales_facility", 0)),
		int(slot_bd.get("stores", 0)),
		int(slot_bd.get("cap", 36)),
	]
	m_ihb.add_child(ml_info)
	m_ihb.add_child(UiWidgets.make_v_divider(Color(0.55, 0.50, 0.40, 0.32), 14))
	m_ihb.add_child(UiWidgets.make_label("柜位", 11, ThemeFactory.COL_TEXT_SUB, true))
	var pip_slots: UiWidgets.SlotPipBar = UiWidgets.SlotPipBar.new(state.agencies.size(), max_ag)
	pip_slots.tooltip_text = ml_info.tooltip_text
	m_ihb.add_child(pip_slots)

	var sales_lvl: int = EstateSim.facility_level(state, "sales")
	var sales_max: int = EstateSim.facility_max_level("sales")
	var b_sfac: Button = Button.new()
	b_sfac.custom_minimum_size = Vector2(174, 28)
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
	mhb.add_child(b_sfac)
	var b_add_mall: Button = UiWidgets.make_icon_button("地图扩建卖场 →", "estate", 0.0)
	b_add_mall.custom_minimum_size = Vector2(130, 28)
	b_add_mall.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiWidgets.style_console_key(b_add_mall, false, ThemeFactory.COL_GOLD, true)
	b_add_mall.pressed.connect(func() -> void: on_goto_map.call("store"))
	mhb.add_child(b_add_mall)

	# 仅在有特殊行情/加成/溢出时显示一行柔和状态带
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
		eco_b.tooltip_text = "公司货架同时拥有现货自研软件与自研硬件，全线自研产品获得 +8%% 生态联动销量！"
		mbadges.add_child(eco_b)
	var suite_mkt: Dictionary = OperationsSim.active_product_suites(state)
	for sm_it in suite_mkt["suites"]:
		if bool((sm_it as Dictionary).get("active", false)):
			var sb_m: Control = UiWidgets.make_badge("套装·%s +%d%%" % [String(sm_it["name"]), int(round(float(sm_it["bonus"]) * 100.0))], ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER)
			sb_m.tooltip_text = String(sm_it["desc"])
			mbadges.add_child(sb_m)
	if state.last_store_overflow_pct > 0:
		# 溢出有两条解法：扩建卖场（资本支出）或升级渠道（外部摊位分担客流，无资本支出）。
		# 旧文案只提扩建，玩家看不到「升级渠道同样能释放销量」这个更便宜的选项。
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
		var dist_b: Control = UiWidgets.make_badge("下游代理 %d家 · %s" % [state.distributors.size(), String(dist_pol_i["name"])], Color("#DFECF2"), Color("#2E5B70"))
		dist_b.tooltip_text = "已签约 %d 家下游分销代理商（%s），每月自动从自研现货批量提货，不占用自有门店客流上限" % [state.distributors.size(), String(dist_pol_i["desc"])]
		mbadges.add_child(dist_b)
	if mbadges.get_child_count() > 0:
		mvb.add_child(mbadges)
	else:
		mbadges.free()

	var thb: HFlowContainer = HFlowContainer.new()
	thb.add_theme_constant_override("h_separation", 6)
	thb.add_theme_constant_override("v_separation", 4)
	mvb.add_child(thb)

	var avail_cat_cnt: int = MarketSim.available_catalog(state, data).size()
	var tabs: Array = [
		{"t": "我的在售货架 (%d)" % (state.agencies.size() + state.own_products.size()), "ic": "market"},
		{"t": "订单与招标 (%d)" % state.pending_orders.size(), "ic": "projects"},
		{"t": "时代货架 (%d)" % avail_cat_cnt, "ic": "blueprint"},
		{"t": "友商新品 (%d)" % state.rival_products.size(), "ic": "trophy"},
		{"t": "下游分销代理 (%d)" % state.distributors.size(), "ic": "talent"},
	]
	for i in range(tabs.size()):
		var td: Dictionary = tabs[i]
		var tb: Button = UiWidgets.make_icon_button(String(td["t"]), String(td["ic"]), 0.0)
		tb.custom_minimum_size = Vector2(0, 29)
		UiWidgets.style_console_key(tb, active_tab == i, ThemeFactory.COL_GOLD, false)
		tb.add_theme_font_size_override("font_size", 12)
		var idx: int = i
		tb.pressed.connect(func() -> void: on_tab.call(idx))
		thb.add_child(tb)

	if active_tab == 0:
		_render_my_shelf(body, state, data, on_tab, on_notify, on_open_panel, on_upgrade_product, on_view_ad_map)
	elif active_tab == 1:
		_render_orders_tab(body, state, data, on_notify)
	elif active_tab == 2:
		_render_catalog_tab(body, state, data, on_tab, on_notify, on_guide_pulse, on_goto_map)
	elif active_tab == 3:
		_render_rival_products_tab(body, state, data, on_tab, on_notify, on_open_panel, on_goto_map)
	else:
		_render_distributors_tab(body, state, data, on_notify, on_open_panel)


# 找出能降低门店负载的更高一级渠道（store_load_ratio 更低且能实际降低溢出）。
# 返回 0 表示无更优渠道（全部产品已在最低负载档，或升级后溢出不降）。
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


static func _render_shelf_operations(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_view_ad_map: Callable = Callable()
) -> void:
	# 货架运营中枢控制台（合并原暗色 KPI 汇总条 + 灰底批量条 + 地图广宣条为 1 块紧凑硬件操纵台，省出 ~100px 展柜视区）
	var tot_stock: int = 0
	var tot_ad_cost: int = MarketSim.total_monthly_ad_spend(state)
	var tot_rev_all: int = 0
	for op_s in state.own_products:
		tot_stock += int(op_s.get("stock", 0))
		tot_rev_all += int(op_s.get("total_revenue", 0))
	for ag_s in state.agencies:
		tot_stock += int(ag_s.get("stock", 0))
		tot_rev_all += int(ag_s.get("total_revenue", 0))

	var ops_deck: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(Color("#F3EFE5"), ThemeFactory.COL_PRIMARY, Color(0.45, 0.40, 0.32, 0.04), false, 10, 6)
	body.add_child(ops_deck)
	var bvb: VBoxContainer = VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 5)
	ops_deck.add_child(bvb)

	# 精炼单行展厅读数带 + 一键快捷操作
	var sh_strip: HBoxContainer = HBoxContainer.new()
	sh_strip.add_theme_constant_override("separation", 8)
	bvb.add_child(sh_strip)
	sh_strip.add_child(UiWidgets.make_icon_badge("promo", 18))
	var sh_txt_l: Label = UiWidgets.make_label("在售 %d款（自研%d·代理%d）  |  总现货 %d  |  月广宣 %s  |  累计营收 %s" % [
		state.own_products.size() + state.agencies.size(), state.own_products.size(), state.agencies.size(),
		tot_stock, ThemeFactory.fmt_compact_money(tot_ad_cost), ThemeFactory.fmt_compact_money(tot_rev_all)
	], 11, ThemeFactory.COL_TEXT, true)
	sh_txt_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh_txt_l.clip_text = true
	sh_strip.add_child(sh_txt_l)

	var plan: Dictionary = MarketSim.bulk_restock_plan(state)
	var low_cnt: int = int(plan.get("count", 0))
	var plan_cost: int = int(plan.get("total_cost", 0))
	var bflow: HFlowContainer = HFlowContainer.new()
	bflow.add_theme_constant_override("h_separation", 6)
	bflow.add_theme_constant_override("v_separation", 5)
	bvb.add_child(bflow)
	var b_bulk: Button = Button.new()
	b_bulk.text = "一键补齐低库存 (%d款·%s)" % [low_cnt, ThemeFactory.fmt_compact_money(plan_cost)] if low_cnt > 0 else "全货架库存已齐"
	b_bulk.custom_minimum_size = Vector2(148, 26)
	if low_cnt > 0:
		UiWidgets.style_console_key(b_bulk, true, ThemeFactory.COL_PRIMARY, true)
		UiWidgets.apply_affordability(b_bulk, state.cash, plan_cost)
		b_bulk.pressed.connect(func() -> void: on_notify.call(MarketSim.execute_bulk_restock(state), "cash"))
	else:
		b_bulk.disabled = true
		UiWidgets.style_console_key(b_bulk, false, ThemeFactory.COL_GOLD, true)
	bflow.add_child(b_bulk)
	var b_opt_p: Button = Button.new()
	b_opt_p.text = "批量应用建议价"
	b_opt_p.custom_minimum_size = Vector2(108, 26)
	b_opt_p.tooltip_text = "自研按单品竞争力档位与渠道费率自动对齐最优毛利价，代理按参考价结合景气周期微调；跳过促销中商品与已退市代理。"
	UiWidgets.style_console_key(b_opt_p, false, ThemeFactory.COL_GOLD, true)
	b_opt_p.pressed.connect(func() -> void: on_notify.call(MarketSim.optimize_all_prices(state, data), "click"))
	bflow.add_child(b_opt_p)
	var expo_cd: int = state.turn_index - state.last_expo_turn
	var expo_cost: int = MarketSim.expo_campaign_cost(state)
	var b_expo: Button = Button.new()
	b_expo.custom_minimum_size = Vector2(144, 26)
	if expo_cd < 6:
		b_expo.text = "展销会冷却 (%d月)" % (6 - expo_cd)
		b_expo.disabled = true
		UiWidgets.style_console_key(b_expo, false, ThemeFactory.COL_GOLD, true)
	else:
		b_expo.text = "办展销订货会 (%s)" % ThemeFactory.fmt_compact_money(expo_cost)
		b_expo.tooltip_text = "DOS 中关村电脑展销订货会：全货架热度 +12、未来 2 月全店客流 +14%%、声望 +1，并现场签下 1–2 笔渠道批发单（半年冷却）"
		UiWidgets.style_console_key(b_expo, false, ThemeFactory.COL_AMBER, true)
		UiWidgets.apply_affordability(b_expo, state.cash, expo_cost)
		b_expo.pressed.connect(func() -> void: on_notify.call(MarketSim.run_expo_campaign(state, data), "unlock"))
	bflow.add_child(b_expo)
	var cur_mode: int = state.auto_ops_mode
	if cur_mode == 0 and state.auto_restock_enabled:
		cur_mode = 1
	var cov_m: Dictionary = MarketSim.auto_ops_coverage(state)
	var cap_m: int = int(cov_m.get("cap", 3))
	var tot_m: int = int(cov_m.get("total_active", 0))
	var ov_m: int = int(cov_m.get("overflow", 0))
	var mode_defs: Array = [
		{"m": 0, "lbl": "手动", "w": 52, "tip": "全手动经营：补货、交付订单、代理续约与加薪均由玩家亲自操作"},
		{"m": 1, "lbl": "自动补货", "w": 78, "tip": "1 档托管：每月销售前自动补齐管理上限内低库存商品（强制保留 1.5 倍固定支出现金垫）"},
		{"m": 2, "lbl": "供销托管", "w": 78, "tip": "2 档托管：自动补货 + 自动交付客户订单（库存不足时按安全垫补齐并履约，与手动同价无抽成）"},
		{"m": 3, "lbl": "全托管", "w": 68, "tip": "3 档托管：补货 + 订单交付 + 未停产代理自动续约 + 低忠员工自动加薪稳忠（纯减负无代价）"},
	]
	for md in mode_defs:
		var m_id: int = int(md["m"])
		var is_on: bool = (cur_mode == m_id)
		var bm: Button = Button.new()
		bm.text = ("● " if is_on else "○ ") + String(md["lbl"])
		bm.custom_minimum_size = Vector2(int(md["w"]) + 10, 26)
		bm.tooltip_text = String(md["tip"])
		var m_col: Color = Color("#5A6862") if m_id == 0 else (ThemeFactory.COL_PRIMARY if m_id < 3 else Color("#457388"))
		UiWidgets.style_console_key(bm, is_on, m_col, true)
		var cap_m_id: int = m_id
		var cap_lbl: String = String(md["lbl"])
		bm.pressed.connect(func() -> void:
			state.set_auto_ops_mode(cap_m_id)
			var msg_t: String = "已切换为【%s】模式，恢复手动运营。" % cap_lbl
			if cap_m_id == 1:
				msg_t = "已开启【自动补货】：每月销售前自动补齐托管上限内低库存商品（保留安全现金垫）！"
			elif cap_m_id == 2:
				msg_t = "已开启【供销托管】：自动补货并自动交付客户订单（无抽成，受管理部托管上限约束）！"
			elif cap_m_id == 3:
				msg_t = "已开启【全托管】：补货、订单、代理续约与低忠稳忠全自动运行！"
			on_notify.call({"ok": true, "msg": msg_t}, "click")
		)
		bflow.add_child(bm)
	var cap_lbl_ui: Label = UiWidgets.make_label("托管槽 %d/%d" % [mini(tot_m, cap_m), cap_m], 11, ThemeFactory.COL_AMBER_HOVER if ov_m > 0 else ThemeFactory.COL_GREEN_DARK, true)
	cap_lbl_ui.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap_lbl_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	cap_lbl_ui.tooltip_text = "管理部托管上限：基础 3 款 + 每名管理部员工扩充 3–4 款（管理部平均商业力 ≥72 时每人 +4 款）。当前在售 %d 款%s。" % [
		tot_m, ("，有 %d 款超出上限需手动照看或增招管理部人才" % ov_m) if ov_m > 0 else "，全部在托管覆盖范围内"
	]
	bflow.add_child(cap_lbl_ui)

	# 地图广告投放状态嵌条（柔和暖金/暖沙底槽）
	var ad_sum: Dictionary = MarketSim.active_ad_summary(state)
	var ad_cnt: int = int(ad_sum["active_count"])
	var ad_co_t: int = int(ad_sum["company_ad_tier"])
	var ad_expo: bool = bool(ad_sum["has_expo"])
	var ad_bar: PanelContainer = PanelContainer.new()
	var ad_live: bool = ad_cnt > 0 or ad_co_t > 0 or ad_expo
	ad_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(
		Color("#F2E8D2") if ad_live else Color("#E6E0D3"),
		Color("#D3BE93") if ad_live else Color("#CFC6B4"),
		9, 4
	))
	bvb.add_child(ad_bar)
	var ad_hb: HBoxContainer = HBoxContainer.new()
	ad_hb.add_theme_constant_override("separation", 8)
	ad_bar.add_child(ad_hb)
	var ad_desc: String = ""
	var ad_tip_full: String = ""
	if ad_live:
		var spot_txt: String = "电子城巨幕·金拱·飞艇" if bool(ad_sum["has_airship"]) else ("电子城巨幕·运河金拱·灯箱" if bool(ad_sum["has_mall_screen_and_arch"]) else "楼顶看板·街景灯箱")
		var co_part: String = ("公司广告【%s】" % String(ad_sum["company_ad_name"])) if ad_co_t > 0 else ""
		var pr_part: String = ("%d款单品广宣" % ad_cnt) if ad_cnt > 0 else ""
		var ex_part: String = "展销会" if ad_expo else ""
		var parts_ad: Array[String] = []
		for p_s in [co_part, pr_part, ex_part]:
			if not String(p_s).is_empty():
				parts_ad.append(String(p_s))
		ad_desc = "广宣曝光：%s（月费 %s）· 点亮：%s" % [
			" + ".join(parts_ad), ThemeFactory.fmt_compact_money(int(ad_sum["monthly_cost"])), spot_txt
		]
		ad_tip_full = ad_desc + ((" · 主推【%s】" % String(ad_sum["featured_name"])) if ad_cnt > 0 else "")
		var ad_capacity_warning: String = MarketSim.company_ad_capacity_warning(state)
		if not ad_capacity_warning.is_empty():
			ad_desc += " · 门店溢出，先分销/扩容"
			ad_tip_full += " · " + ad_capacity_warning
	else:
		ad_desc = "地图广告位空闲：可在地图右上角投放【公司级全城广告/飞艇】，或在此开启单品广宣"
		ad_tip_full = ad_desc
	var ad_capacity_alert: bool = ad_co_t > 0 and state.last_store_overflow_pct > 15
	var l_ad: Label = UiWidgets.make_label(ad_desc, 11, ThemeFactory.COL_RED_DARK if ad_capacity_alert else (ThemeFactory.COL_AMBER_HOVER if ad_live else ThemeFactory.COL_TEXT_SUB), ad_live)
	l_ad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_ad.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l_ad.clip_text = true
	l_ad.mouse_filter = Control.MOUSE_FILTER_STOP
	l_ad.tooltip_text = ad_tip_full
	ad_hb.add_child(l_ad)
	if ad_cnt > 0 or ad_co_t > 0:
		var b_stop_ad: Button = Button.new()
		b_stop_ad.text = "全线停投"
		b_stop_ad.custom_minimum_size = Vector2(72, 24)
		UiWidgets.style_console_key(b_stop_ad, false, ThemeFactory.COL_RED, true)
		b_stop_ad.pressed.connect(func() -> void: on_notify.call(MarketSim.clear_all_ads(state), "click"))
		ad_hb.add_child(b_stop_ad)
	if on_view_ad_map.is_valid():
		var b_map_ad: Button = Button.new()
		b_map_ad.text = "地图看广告" if ad_live else "查看广告位"
		b_map_ad.custom_minimum_size = Vector2(84, 24)
		UiWidgets.style_console_key(b_map_ad, false, ThemeFactory.COL_AMBER if ad_live else ThemeFactory.COL_GOLD, true)
		b_map_ad.pressed.connect(func() -> void: on_view_ad_map.call())
		ad_hb.add_child(b_map_ad)

	# 轻量托管例外提示（仅当代理合同临期且压货较重、或开启自动补货但现金吃紧时出现 1 行提醒，不弹额外窗口）
	var exc_notes: Array[String] = []
	for ag_e in state.agencies:
		if int(ag_e.get("months_left", 12)) <= 1 and int(ag_e.get("stock", 0)) >= 35 and not state.auto_renew_active():
			exc_notes.append("【%s】合约仅剩 1 月且积压 %d 套，建议降价去化或开启全托管自动续约" % [String(ag_e.get("name", "")), int(ag_e.get("stock", 0))])
			break
	if state.auto_restock_active() and not state.active_projects.is_empty():
		var est_fix_e: int = TalentSim.total_monthly_payroll(state) + EstateSim.total_monthly_rent(state) + MarketSim.total_monthly_ad_spend(state)
		if state.cash < maxi(80000, int(round(float(est_fix_e) * 2.0))):
			exc_notes.append("自动补货已开启但现金接近安全垫（%s），低现金时托管将跳过补货以保全研发与运营" % ThemeFactory.fmt_compact_money(state.cash))
	if not exc_notes.is_empty():
		var ex_bar: PanelContainer = PanelContainer.new()
		ex_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED.lightened(0.35), 7, 1, 10, 5))
		bvb.add_child(ex_bar)
		var ex_l: Label = UiWidgets.make_label("经营例外提醒：" + "；".join(exc_notes), 11, ThemeFactory.COL_RED_DARK, true)
		ex_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ex_bar.add_child(ex_l)

	# P2-1：仅在存在会改变计划的托管例外（挤占研发立项资金 / 临期积货）时展示轻提示与一键动作，普通月份零打扰
	var restock_excs: Array = MarketSim.auto_restock_exceptions(state, data)
	if not restock_excs.is_empty():
		var ex_box: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		body.add_child(ex_box)
		var ex_v: VBoxContainer = VBoxContainer.new()
		ex_v.add_theme_constant_override("separation", 6)
		ex_box.add_child(ex_v)
		for ei in range(mini(3, restock_excs.size())):
			var ex_d: Dictionary = restock_excs[ei]
			var ex_h: HBoxContainer = HBoxContainer.new()
			ex_h.add_theme_constant_override("separation", 10)
			ex_v.add_child(ex_h)
			var ex_lbl: Label = UiWidgets.make_label("⚠ %s：%s" % [String(ex_d.get("title", "托管提醒")), String(ex_d.get("text", ""))], 11, ThemeFactory.COL_AMBER_HOVER, true)
			ex_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ex_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ex_h.add_child(ex_lbl)
			if String(ex_d.get("kind", "")) == "rd_budget_conflict":
				var b_pause_a: Button = Button.new()
				b_pause_a.text = "暂停自动补货"
				b_pause_a.custom_minimum_size = Vector2(106, 26)
				ThemeFactory.style_role_button(b_pause_a, "secondary", 7)
				b_pause_a.pressed.connect(func() -> void:
					state.set_auto_ops_mode(0)
					on_notify.call({"ok": true, "msg": "已暂停托管，保留现金优先用于研发立项。"}, "click")
				)
				ex_h.add_child(b_pause_a)
			elif String(ex_d.get("kind", "")) == "expiring_overstock":
				var ex_pid: int = int(ex_d.get("pid", -1))
				var b_clr_e: Button = Button.new()
				b_clr_e.text = "65折清仓"
				b_clr_e.custom_minimum_size = Vector2(88, 26)
				ThemeFactory.style_ghost_button(b_clr_e, ThemeFactory.COL_RED_DARK, 7)
				b_clr_e.pressed.connect(func() -> void: on_notify.call(MarketSim.clearance_liquidate_agency(state, ex_pid), "cash"))
				ex_h.add_child(b_clr_e)



static func _render_my_shelf(	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_open_panel: Callable,
	on_upgrade_product: Callable = Callable(),
	on_view_ad_map: Callable = Callable()
) -> void:
	if state.agencies.is_empty() and state.own_products.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_SOFT)
		body.add_child(empty_c)
		var ev: VBoxContainer = VBoxContainer.new()
		ev.add_theme_constant_override("separation", 8)
		empty_c.add_child(ev)
		ev.add_child(UiWidgets.make_label("货架暂无在售商品", 16, ThemeFactory.COL_TEXT, true))
		var cat_total_n: int = data.catalog_products.size()
		ev.add_child(UiWidgets.make_label("建议先到【%d 款时代货架签约大厅】签下 1–2 款热销产品（如文澜文稿 1.0、微机百宝箱 PCT），立刻开启月度现金流！" % cat_total_n, 13, ThemeFactory.COL_MUTED))
		var go_b: Button = Button.new()
		go_b.text = "前往 %d 款货架签约大厅 →" % cat_total_n
		UiWidgets.style_console_key(go_b, true, ThemeFactory.COL_PRIMARY, false)
		go_b.pressed.connect(func() -> void: on_tab.call(2))
		ev.add_child(go_b)
		return

	_render_shelf_operations(body, state, data, on_notify, on_view_ad_map)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	for op in state.own_products:
		var oid: int = int(op["id"])
		var is_hw_op: bool = String(op.get("kind", "software")) == "hardware"
		var is_obs: bool = bool(op.get("obsolete", false))
		var wave_mo: int = int(op.get("upgrade_wave_months", 0))
		var flash_mo: int = int(op.get("flash_sale_months", 0))
		var ftrait: String = String(op.get("focus_trait", ""))
		var aw_o_val: int = int(round(float(op.get("awareness", 45.0))))
		var roi_inf: Dictionary = MarketSim.own_product_roi(op)
		var drag_o: Dictionary = OperationsSim.product_piracy_and_defect_drag(state, op)
		var ci_op: Dictionary = OperationsSim.own_product_competitiveness(state, data, op)
		var ci_tier: String = String(ci_op.get("tier", "even"))
		# 竞争力决定定价权：按真实 p_tol 取建议价，让标签与最优毛利档位一致
		var ci_ptol: float = 1.15 + float(ci_op.get("price_tol_bonus", 0.0))
		var padv_o: Dictionary = MarketSim.pricing_advice(op, false, ci_ptol)
		var pcode_o: String = String(padv_o["code"])
		var net_o: Dictionary = MarketSim.product_last_month_net(state, op, false)
		var net_ov: int = int(net_o["net_profit"])
		var sold_o_last: int = int(net_o["sold"])
		var stk_o_val: int = int(op["stock"])
		var sc_o_i: int = int(op["weighted_score"])
		var is_bb: bool = bool(roi_inf["blockbuster"])

		# 原生游戏实体展柜（护眼暖石浅底 + 博物馆展台 + 实体 3D 浮雕拨档）
		var card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
			Color("#F7F4EC"),
			ThemeFactory.COL_GOLD if is_bb else ThemeFactory.COL_PRIMARY,
			Color(0.45, 0.40, 0.32, 0.04),
			false, 10, 9
		)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var cab_root: VBoxContainer = VBoxContainer.new()
		cab_root.add_theme_constant_override("separation", 6)
		card.add_child(cab_root)

		var stage_h: HBoxContainer = HBoxContainer.new()
		stage_h.add_theme_constant_override("separation", 10)
		cab_root.add_child(stage_h)

		# 左侧：产品展示台 + LED 库存仪
		var left_plinth: VBoxContainer = VBoxContainer.new()
		left_plinth.custom_minimum_size = Vector2(104, 0)
		left_plinth.add_theme_constant_override("separation", 5)
		stage_h.add_child(left_plinth)
		var ped_o: UiWidgets.ProductPedestal = UiWidgets.ProductPedestal.new(
			int(op.get("category_id", 0)),
			78,
			ThemeFactory.COL_GOLD if is_bb else ThemeFactory.COL_PRIMARY,
			"★%d分" % sc_o_i if is_bb else "%d分" % sc_o_i,
			ThemeFactory.COL_AMBER_SOFT if is_bb else ThemeFactory.COL_GREEN_SOFT,
			ThemeFactory.COL_AMBER_HOVER if is_bb else ThemeFactory.COL_GREEN_DARK
		)
		left_plinth.add_child(ped_o)
		var turns_o_s: String = "" if sold_o_last <= 0 else "%.1f月" % minf(9.9, float(stk_o_val) / float(sold_o_last))
		var gauge_o: UiWidgets.GameStockGauge = UiWidgets.GameStockGauge.new(stk_o_val, maxi(80, sold_o_last * 3), "套", turns_o_s, sold_o_last)
		left_plinth.add_child(gauge_o)

		# 右侧：标题与快捷芯片 + 标价净利仪 + 市场占有条
		var right_col: VBoxContainer = VBoxContainer.new()
		right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_col.add_theme_constant_override("separation", 5)
		stage_h.add_child(right_col)

		var title_h: HBoxContainer = HBoxContainer.new()
		title_h.add_theme_constant_override("separation", 5)
		right_col.add_child(title_h)
		var nl: Label = UiWidgets.make_label(String(op["name"]), 15, ThemeFactory.COL_TEXT, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		nl.tooltip_text = String(op["name"])
		title_h.add_child(nl)
		if on_upgrade_product.is_valid():
			var b_upg_m: Button = Button.new()
			b_upg_m.text = "迭代V%d" % (int(op.get("version", 1)) + 1)
			b_upg_m.tooltip_text = "跳转研发中心立项下一代版本（自动继承底蕴与预填名称）"
			b_upg_m.custom_minimum_size = Vector2(54, 21)
			UiWidgets.style_console_key(b_upg_m, false, ThemeFactory.COL_GOLD, true)
			b_upg_m.add_theme_font_size_override("font_size", 10)
			var op_upg_cap: Dictionary = op
			b_upg_m.pressed.connect(func() -> void: on_upgrade_product.call(op_upg_cap))
			title_h.add_child(b_upg_m)
		if is_hw_op:
			var has_fac_hdr: bool = EstateSim.total_factory_capacity(state) > 0
			var b_fac_hdr: Button = Button.new()
			b_fac_hdr.text = "工厂→" if has_fac_hdr else "选代工→"
			b_fac_hdr.tooltip_text = "前往工厂中心排产或切换合作代工厂（声望解锁更低加价与更高月产能）"
			b_fac_hdr.custom_minimum_size = Vector2(54, 21)
			UiWidgets.style_console_key(b_fac_hdr, false, ThemeFactory.COL_GREEN, true)
			b_fac_hdr.add_theme_font_size_override("font_size", 10)
			b_fac_hdr.pressed.connect(func() -> void: on_open_panel.call("factory"))
			title_h.add_child(b_fac_hdr)

		var sub_meta_o: String = "%s · 热度%d · %s · 竞争力%d(%s)" % [
			"硬件自研" if is_hw_op else "软件自研", aw_o_val, String(roi_inf["label"]), int(ci_op["index"]), String(ci_op["label"])
		]
		var sm_lbl_o: Label = UiWidgets.make_label(sub_meta_o, 11, ThemeFactory.COL_TEXT_SUB)
		sm_lbl_o.clip_text = true
		sm_lbl_o.mouse_filter = Control.MOUSE_FILTER_STOP
		sm_lbl_o.tooltip_text = "热度 %.2f× · ROI %d%%（投入 %s / 回报 %s）· 定价 %s（建议 ¥%d，毛利 %d%%）" % [
			MarketSim.awareness_multiplier(float(aw_o_val)), int(roi_inf["roi_pct"]),
			ThemeFactory.fmt_compact_money(int(roi_inf["dev_cost"])), ThemeFactory.fmt_compact_money(int(roi_inf["total_return"])),
			String(padv_o["tag"]), int(padv_o["fair_price"]), int(padv_o["margin_pct"]),
		]
		right_col.add_child(sm_lbl_o)

		# 大号标价牌 + 实时调价拨键 + 月净利读数
		var price_bay: PanelContainer = PanelContainer.new()
		price_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(Color("#EBE5D8"), Color("#D2C9B6"), 8, 4))
		right_col.add_child(price_bay)
		var p_hb: HBoxContainer = HBoxContainer.new()
		p_hb.add_theme_constant_override("separation", 5)
		price_bay.add_child(p_hb)
		p_hb.add_child(UiWidgets.make_label("¥%d" % int(op["sell_price"]), 15, ThemeFactory.COL_AMBER_HOVER, true))
		p_hb.add_child(UiWidgets.make_label("本¥%d" % int(op["unit_cost"]), 10, ThemeFactory.COL_MUTED))
		var b_dn: Button = Button.new()
		b_dn.text = "-5%"
		b_dn.tooltip_text = "降价 -5%（薄利冲量，提高市占与去化速度）"
		b_dn.custom_minimum_size = Vector2(36, 22)
		UiWidgets.style_console_key(b_dn, false, ThemeFactory.COL_GOLD, true)
		b_dn.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 0.95)))))
		p_hb.add_child(b_dn)
		var b_fair_o: Button = Button.new()
		b_fair_o.text = "公允价"
		b_fair_o.tooltip_text = "一键回调至黄金公允价 ¥%d（净毛利率约 %d%%，避免高溢价滞销）" % [int(padv_o["fair_price"]), int(padv_o["margin_pct"])]
		b_fair_o.custom_minimum_size = Vector2(48, 22)
		UiWidgets.style_console_key(b_fair_o, false, ThemeFactory.COL_GREEN, true)
		var fair_op_p: int = int(padv_o["fair_price"])
		b_fair_o.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, fair_op_p)))
		p_hb.add_child(b_fair_o)
		# 最优价：按当前竞争力档位求出毛利最高的定价（与结算共用 price_demand_factor）
		var b_best_o: Button = Button.new()
		b_best_o.text = "最优价"
		b_best_o.tooltip_text = "按当前竞争力（%s）一键设为毛利最高价 ¥%d（公允价的 %d%%）" % [
			ci_tier, int(padv_o["best_price"]), int(round(float(padv_o["best_ratio"]) * 100.0)),
		]
		b_best_o.custom_minimum_size = Vector2(48, 22)
		UiWidgets.style_console_key(b_best_o, false, ThemeFactory.COL_AMBER, true)
		var best_op_p: int = int(padv_o["best_price"])
		b_best_o.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, best_op_p)))
		p_hb.add_child(b_best_o)
		var b_up: Button = Button.new()
		b_up.text = "+5%"
		b_up.tooltip_text = "涨价 +5%（拉升单台毛利，超公允价过高会影响销量）"
		b_up.custom_minimum_size = Vector2(36, 22)
		UiWidgets.style_console_key(b_up, false, ThemeFactory.COL_GOLD, true)
		b_up.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 1.05)))))
		p_hb.add_child(b_up)
		var net_l: Label = UiWidgets.make_label("%s%s/月" % ["+" if net_ov >= 0 else "", ThemeFactory.fmt_compact_money(net_ov)], 12, ThemeFactory.COL_GREEN_DARK if net_ov >= 0 else ThemeFactory.COL_RED_DARK, true)
		net_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		net_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		net_l.tooltip_text = "上月售出 %d 套 · 净利 %s%s" % [sold_o_last, "+" if net_ov >= 0 else "", ThemeFactory.fmt_compact_money(net_ov)]
		p_hb.add_child(net_l)

		var comp_o: Dictionary = RivalAiSim.category_competition_info(state, int(op.get("category_id", 0)), int(op.get("weighted_score", 68)), int(op.get("sell_price", 1000)))
		var top_rn: String = String(comp_o.get("top_rival_name", ""))
		var sh_o: int = int(comp_o["share_pct"])
		var riv_sh_o: int = 0 if top_rn.is_empty() else clampi(int(round(float(100 - sh_o) * 0.52)), 8, 100 - sh_o)
		right_col.add_child(UiWidgets.MarketShareBar.new(sh_o, riv_sh_o, top_rn, true))

		var top_tags: HFlowContainer = HFlowContainer.new()
		top_tags.add_theme_constant_override("h_separation", 4)
		top_tags.add_theme_constant_override("v_separation", 2)
		if stk_o_val <= 0:
			top_tags.add_child(UiWidgets.make_badge("断货停售", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		elif is_obs:
			# 品类整体退市（如 1996 年汉卡）与单品自然老化区分标注，玩家才知道该换赛道而非改版
			var lc_op: Dictionary = OperationsSim.category_lifecycle(state, data.categories_by_id.get(int(op.get("category_id", -1)), {}))
			if String(lc_op.get("phase", "alive")) == "sunset":
				top_tags.add_child(UiWidgets.make_badge("赛道已退市", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
			else:
				top_tags.add_child(UiWidgets.make_badge("技术老化", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		if wave_mo > 0:
			top_tags.add_child(UiWidgets.make_badge("换机潮 %d月" % wave_mo, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		if flash_mo > 0:
			top_tags.add_child(UiWidgets.make_badge("特卖清仓 %d月" % flash_mo, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		if not ftrait.is_empty():
			top_tags.add_child(UiWidgets.make_badge(ftrait.split("（")[0], Color("#DFECF2"), Color("#2E5B70")))
		if pcode_o != "fair":
			top_tags.add_child(UiWidgets.make_badge(String(padv_o["tag"]), ThemeFactory.COL_RED_SOFT if pcode_o == "high" else Color("#DFECF2"), ThemeFactory.COL_RED_DARK if pcode_o == "high" else Color("#2E5B70")))
		if float(drag_o.get("piracy_pct", 0.0)) >= 0.03 or float(drag_o.get("defect_pct", 0.0)) >= 0.02:
			top_tags.add_child(UiWidgets.make_badge(String(drag_o["status_label"]), ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		if top_tags.get_child_count() > 0:
			right_col.add_child(top_tags)
		else:
			top_tags.free()

		# 下方固定 3 行实体 3D 机械按键（补货清仓 / 渠道拨档 / 广宣与发布会）
		var brow: HBoxContainer = HBoxContainer.new()
		brow.add_theme_constant_override("separation", 5)
		cab_root.add_child(brow)
		var bp_o: Dictionary = MarketSim.restock_batch_profile(state)
		var own_b_q: int = int(bp_o["own_batch"])
		var out_b_q: int = int(bp_o["out_batch"])
		if is_hw_op:
			var has_fac: bool = EstateSim.total_factory_capacity(state) > 0
			if has_fac:
				var fac_avail_m: int = FactorySim.available_capacity(state)
				var fac_unit_m: int = int(OperationsSim.restock_unit_cost(state, op)["unit_cost"])
				var b_dir_fac: Button = Button.new()
				b_dir_fac.text = "工厂直排 +%d" % own_b_q
				b_dir_fac.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_dir_fac.custom_minimum_size = Vector2(0, 26)
				if fac_avail_m < own_b_q:
					b_dir_fac.disabled = true
					b_dir_fac.tooltip_text = "本月空闲工厂产能不足（需 %d / 剩 %d 台）" % [own_b_q, fac_avail_m]
					UiWidgets.style_console_key(b_dir_fac, false, ThemeFactory.COL_GOLD, true)
				else:
					UiWidgets.style_console_key(b_dir_fac, true, ThemeFactory.COL_PRIMARY, true)
					UiWidgets.apply_affordability(b_dir_fac, state.cash, fac_unit_m * own_b_q)
				b_dir_fac.pressed.connect(func() -> void: on_notify.call(FactorySim.produce_own_hardware(state, oid, own_b_q)))
				brow.add_child(b_dir_fac)
			else:
				var out_ci: Dictionary = OperationsSim.restock_unit_cost(state, op)
				var out_unit: int = int(out_ci["unit_cost"])
				var out_mk_p: int = int(round((float(out_ci["mult"]) - 1.0) * 100.0))
				var b_out_fac: Button = Button.new()
				b_out_fac.text = "代工急补 +%d (%s%d%%)" % [out_b_q, "+" if out_mk_p >= 0 else "", out_mk_p]
				b_out_fac.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_out_fac.custom_minimum_size = Vector2(0, 26)
				UiWidgets.style_console_key(b_out_fac, true, ThemeFactory.COL_GOLD, true)
				UiWidgets.apply_affordability(b_out_fac, state.cash, out_unit * out_b_q)
				b_out_fac.pressed.connect(func() -> void: on_notify.call(OperationsSim.restock_own_product(state, oid, out_b_q)))
				brow.add_child(b_out_fac)
		else:
			var b_add: Button = Button.new()
			b_add.text = "压盘补货 +%d" % own_b_q
			b_add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_add.custom_minimum_size = Vector2(0, 26)
			UiWidgets.style_console_key(b_add, true, ThemeFactory.COL_PRIMARY, true)
			UiWidgets.apply_affordability(b_add, state.cash, int(op.get("unit_cost", 100)) * own_b_q)
			b_add.pressed.connect(func() -> void: on_notify.call(OperationsSim.restock_own_product(state, oid, own_b_q)))
			brow.add_child(b_add)
		if stk_o_val >= 15 and flash_mo <= 0:
			var b_fls: Button = Button.new()
			b_fls.text = "限时清仓"
			b_fls.tooltip_text = "DOS 库存去化：售价 75 折并开启 2 个月限时清仓特卖（去化提速 +55%%，热度 +6）"
			b_fls.custom_minimum_size = Vector2(68, 26)
			UiWidgets.style_console_key(b_fls, false, ThemeFactory.COL_AMBER, true)
			b_fls.pressed.connect(func() -> void: on_notify.call(MarketSim.start_own_flash_sale(state, oid), "cash"))
			brow.add_child(b_fls)
		var promo_cd_m: int = state.turn_index - int(op.get("last_launch_promo_turn", -99))
		if promo_cd_m >= 12:
			var p_ev_c: int = MarketSim.launch_event_cost(state, op)
			var b_lpr: Button = Button.new()
			b_lpr.text = "发布会 %s" % ThemeFactory.fmt_compact_money(p_ev_c)
			b_lpr.tooltip_text = "举办新品发布会：热度 +30、3 月热销 +16%%、声望 +2，并现场收获 1 笔机构大单"
			b_lpr.custom_minimum_size = Vector2(0, 26)
			UiWidgets.style_console_key(b_lpr, false, ThemeFactory.COL_AMBER, true)
			UiWidgets.apply_affordability(b_lpr, state.cash, p_ev_c)
			b_lpr.pressed.connect(func() -> void: on_notify.call(MarketSim.run_product_launch_event(state, data, oid), "unlock"))
			brow.add_child(b_lpr)
		if is_obs:
			var b_ret_o: Button = Button.new()
			b_ret_o.text = "下架"
			b_ret_o.custom_minimum_size = Vector2(44, 26)
			UiWidgets.style_console_key(b_ret_o, false, ThemeFactory.COL_RED, true)
			b_ret_o.pressed.connect(func() -> void: on_notify.call(OperationsSim.retire_own_product(state, oid)))
			brow.add_child(b_ret_o)

		var ch_row: HBoxContainer = HBoxContainer.new()
		ch_row.add_theme_constant_override("separation", 5)
		cab_root.add_child(ch_row)
		var l_ch: Label = UiWidgets.make_label("渠道", 11, ThemeFactory.COL_TEXT_SUB, true)
		l_ch.custom_minimum_size = Vector2(28, 0)
		l_ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ch_row.add_child(l_ch)
		var cur_ch: int = clampi(int(op.get("sales_channel", 0)), 0, MarketSim.SALES_CHANNELS.size() - 1)
		for ci in range(MarketSim.SALES_CHANNELS.size()):
			var ch_d: Dictionary = MarketSim.sales_channel_info(state, ci)
			var cb_ch: Button = Button.new()
			var fee_p_ch: int = int(round(float(ch_d["fee_rate"]) * 100.0))
			var vol_p_ch: int = int(round((float(ch_d["vol_mult"]) - 1.0) * 100.0))
			cb_ch.text = ("● " if cur_ch == ci else "") + String(ch_d["name"]).left(4)
			cb_ch.tooltip_text = "%s（渠道抽成 -%d%% · 销量 +%d%%）：%s" % [String(ch_d["name"]), fee_p_ch, vol_p_ch, String(ch_d["desc"])]
			cb_ch.custom_minimum_size = Vector2(0, 24)
			cb_ch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UiWidgets.style_console_key(cb_ch, cur_ch == ci, Color("#5A6862") if ci == 0 else ThemeFactory.COL_PRIMARY, true)
			var ci_cap: int = ci
			cb_ch.pressed.connect(func() -> void: on_notify.call(MarketSim.set_own_product_channel(state, oid, ci_cap), "click"))
			ch_row.add_child(cb_ch)

		var ad_row: HBoxContainer = HBoxContainer.new()
		ad_row.add_theme_constant_override("separation", 5)
		cab_root.add_child(ad_row)
		var l_ad_o: Label = UiWidgets.make_label("广宣", 11, ThemeFactory.COL_TEXT_SUB, true)
		l_ad_o.custom_minimum_size = Vector2(28, 0)
		l_ad_o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ad_row.add_child(l_ad_o)
		var cur_ad: int = int(op.get("ad_tier", 0))
		var ad1_c: int = MarketSim.ad_tier_cost(state, 1)
		var ad2_c: int = MarketSim.ad_tier_cost(state, 2)
		var ad_labels: Array = [
			MarketSim.ad_tier_label(state, 0, true),
			"%s %s" % [MarketSim.ad_tier_label(state, 1, true), ThemeFactory.fmt_compact_money(ad1_c)],
			"%s %s" % [MarketSim.ad_tier_label(state, 2, true), ThemeFactory.fmt_compact_money(ad2_c)],
		]
		for ti in range(3):
			var ab: Button = Button.new()
			ab.text = ("● " if cur_ad == ti else "") + String(ad_labels[ti])
			ab.custom_minimum_size = Vector2(0, 24)
			ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL if ti > 0 else Control.SIZE_SHRINK_BEGIN
			if ti > 0:
				var roi_o: Dictionary = MarketSim.estimate_ad_roi(state, op, false, ti)
				var rd_o: int = int(roi_o["net_delta"])
				ab.tooltip_text = "销量 +%d%% · ROI 估算：预计月增毛利 %s − 月费 %s = %s%s" % [
					int(round((float((MarketSim.AD_TIERS[ti] as Dictionary).get("boost", 1.0)) - 1.0) * 100.0)),
					ThemeFactory.fmt_compact_money(int(roi_o["est_gain"])),
					ThemeFactory.fmt_compact_money(int(roi_o["cost"])),
					"+" if rd_o >= 0 else "",
					ThemeFactory.fmt_compact_money(rd_o),
				]
			UiWidgets.style_console_key(ab, cur_ad == ti, Color("#5D6B65") if ti == 0 else ThemeFactory.COL_GOLD, true)
			var ti_cap: int = ti
			ab.pressed.connect(func() -> void: on_notify.call(MarketSim.set_product_ad_tier(state, "own:%d" % oid, ti_cap)))
			ad_row.add_child(ab)

	for ag in state.agencies:
		var pid: int = int(ag["pid"])
		var ml: int = int(ag["months_left"])
		var is_ret_ag: bool = bool(ag.get("retired", false)) or state.turn_index >= int((data.catalog_by_pid.get(pid, {}) as Dictionary).get("retire_month", 9999))
		var is_excl_ag: bool = bool(ag.get("exclusive", false))
		var ag_fls_mo: int = int(ag.get("flash_sale_months", 0))
		var t_ag: Dictionary = MarketSim.agency_tier_info(ag)
		var t_lv: int = int(t_ag.get("tier", 1))
		var t_disc_p: int = int(round((float(t_ag.get("restock_disc", 0.0)) + (0.05 if is_excl_ag else 0.0)) * 100.0))
		var aw_a_val: int = int(round(float(ag.get("awareness", 45.0))))
		var padv_a: Dictionary = MarketSim.pricing_advice(ag, true)
		var net_a: Dictionary = MarketSim.product_last_month_net(state, ag, true)
		var net_av: int = int(net_a["net_profit"])
		var sold_a_last: int = int(net_a["sold"])
		var stk_a_val: int = int(ag["stock"])

		var card2: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
			Color("#F5F3EC"),
			ThemeFactory.COL_GOLD if is_excl_ag else Color("#467388"),
			Color(0.45, 0.40, 0.32, 0.04),
			false, 10, 9
		)
		card2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card2)
		var cab2_root: VBoxContainer = VBoxContainer.new()
		cab2_root.add_theme_constant_override("separation", 6)
		card2.add_child(cab2_root)

		var stage_h2: HBoxContainer = HBoxContainer.new()
		stage_h2.add_theme_constant_override("separation", 10)
		cab2_root.add_child(stage_h2)

		var left_plinth2: VBoxContainer = VBoxContainer.new()
		left_plinth2.custom_minimum_size = Vector2(104, 0)
		left_plinth2.add_theme_constant_override("separation", 5)
		stage_h2.add_child(left_plinth2)
		left_plinth2.add_child(UiWidgets.ProductPedestal.new(
			int(ag.get("category_id", 0)),
			78,
			ThemeFactory.COL_GOLD if (is_excl_ag or ml <= 3) else Color("#467388"),
			"剩%d月" % ml,
			ThemeFactory.COL_AMBER_SOFT if (is_excl_ag or ml <= 3) else Color("#DFECF2"),
			ThemeFactory.COL_AMBER_HOVER if (is_excl_ag or ml <= 3 or t_lv >= 3) else Color("#2E5B70")
		))
		var turns_a_s: String = "" if sold_a_last <= 0 else "%.1f月" % minf(9.9, float(stk_a_val) / float(sold_a_last))
		var gauge_a: UiWidgets.GameStockGauge = UiWidgets.GameStockGauge.new(stk_a_val, maxi(80, sold_a_last * 3), "台", turns_a_s, sold_a_last, not is_ret_ag)
		left_plinth2.add_child(gauge_a)

		var right_col2: VBoxContainer = VBoxContainer.new()
		right_col2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_col2.add_theme_constant_override("separation", 5)
		stage_h2.add_child(right_col2)

		var title_h2: HBoxContainer = HBoxContainer.new()
		title_h2.add_theme_constant_override("separation", 5)
		right_col2.add_child(title_h2)
		var nl2: Label = UiWidgets.make_label(String(ag["name"]), 15, ThemeFactory.COL_TEXT, true)
		nl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl2.clip_text = true
		nl2.tooltip_text = String(ag["name"])
		title_h2.add_child(nl2)
		if not is_ret_ag and not is_excl_ag and int(t_ag.get("tier", 1)) >= 2:
			var ex_cost: int = MarketSim.agency_exclusive_cost(state, ag)
			var b_excl: Button = Button.new()
			b_excl.text = "签独家 %s" % ThemeFactory.fmt_compact_money(ex_cost)
			b_excl.tooltip_text = "核心/区域总代专属特权：支付一次性保证金锁定区域独家权，进货返点再减 -5%%、销量 +16%%、免疫友商低价压制、大单派发翻倍"
			b_excl.custom_minimum_size = Vector2(0, 21)
			UiWidgets.style_console_key(b_excl, false, ThemeFactory.COL_AMBER, true)
			b_excl.add_theme_font_size_override("font_size", 10)
			UiWidgets.apply_affordability(b_excl, state.cash, ex_cost)
			b_excl.pressed.connect(func() -> void: on_notify.call(MarketSim.upgrade_agency_exclusive(state, pid), "unlock"))
			title_h2.add_child(b_excl)

		var sub_meta_a: String = "%s%s · 热度%d · 约剩%d月" % [
			String(t_ag["label"]), ("(-%d%%进价)" % t_disc_p) if t_disc_p > 0 else "", aw_a_val, ml
		]
		var sm_lbl_a: Label = UiWidgets.make_label(sub_meta_a, 11, ThemeFactory.COL_TEXT_SUB)
		sm_lbl_a.clip_text = true
		sm_lbl_a.mouse_filter = Control.MOUSE_FILTER_STOP
		sm_lbl_a.tooltip_text = "累计出货 %d 台 · 进货返点 -%d%% · 销量信任 +%d%% · 建议零售价 ¥%d" % [
			int(t_ag.get("sold", 0)), t_disc_p, int(round(float(t_ag.get("sales_bonus", 0.0)) * 100.0)), int(padv_a["fair_price"])
		]
		right_col2.add_child(sm_lbl_a)

		var price_bay2: PanelContainer = PanelContainer.new()
		price_bay2.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(Color("#EAE5DA"), Color("#CDD3D4"), 8, 4))
		right_col2.add_child(price_bay2)
		var p_hb2: HBoxContainer = HBoxContainer.new()
		p_hb2.add_theme_constant_override("separation", 5)
		price_bay2.add_child(p_hb2)
		p_hb2.add_child(UiWidgets.make_label("¥%d" % int(ag["sell_price"]), 15, ThemeFactory.COL_AMBER_HOVER, true))
		p_hb2.add_child(UiWidgets.make_label("进¥%d" % int(ag["cost_price"]), 10, ThemeFactory.COL_MUTED))
		if not is_ret_ag:
			var b_ag_dn: Button = Button.new()
			b_ag_dn.text = "-5%"
			b_ag_dn.tooltip_text = "降价 -5%（薄利冲量，提高市占与去化速度）"
			b_ag_dn.custom_minimum_size = Vector2(36, 22)
			UiWidgets.style_console_key(b_ag_dn, false, ThemeFactory.COL_GOLD, true)
			b_ag_dn.pressed.connect(func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, int(round(float(ag["sell_price"]) * 0.95)))))
			p_hb2.add_child(b_ag_dn)
			var b_ag_fair: Button = Button.new()
			b_ag_fair.text = "公允价"
			b_ag_fair.tooltip_text = "一键回调至公允零售价 ¥%d（毛利率 %d%%）" % [int(padv_a["fair_price"]), int(padv_a["margin_pct"])]
			b_ag_fair.custom_minimum_size = Vector2(48, 22)
			UiWidgets.style_console_key(b_ag_fair, false, ThemeFactory.COL_GREEN, true)
			var fair_ag_p: int = int(padv_a["fair_price"])
			b_ag_fair.pressed.connect(func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, fair_ag_p)))
			p_hb2.add_child(b_ag_fair)
			var b_ag_up: Button = Button.new()
			b_ag_up.text = "+5%"
			b_ag_up.tooltip_text = "提价 +5%（超公允价 >10% 后客流将明显回落）"
			b_ag_up.custom_minimum_size = Vector2(36, 22)
			UiWidgets.style_console_key(b_ag_up, false, ThemeFactory.COL_GOLD, true)
			b_ag_up.pressed.connect(func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, int(round(float(ag["sell_price"]) * 1.05)))))
			p_hb2.add_child(b_ag_up)
		var net_l2: Label = UiWidgets.make_label("%s%s/月" % ["+" if net_av >= 0 else "", ThemeFactory.fmt_compact_money(net_av)], 12, ThemeFactory.COL_GREEN_DARK if net_av >= 0 else ThemeFactory.COL_RED_DARK, true)
		net_l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		net_l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		p_hb2.add_child(net_l2)

		var comp_a: Dictionary = RivalAiSim.category_competition_info(state, int(ag.get("category_id", 0)), int(ag.get("quality", 50)) + 22, int(ag.get("sell_price", 600)))
		var top_rna: String = String(comp_a.get("top_rival_name", ""))
		var sh_a: int = int(comp_a["share_pct"])
		var riv_sh_a: int = 0 if top_rna.is_empty() else clampi(int(round(float(100 - sh_a) * 0.52)), 8, 100 - sh_a)
		right_col2.add_child(UiWidgets.MarketShareBar.new(sh_a, riv_sh_a, top_rna, true))

		var top2_tags: HFlowContainer = HFlowContainer.new()
		top2_tags.add_theme_constant_override("h_separation", 4)
		top2_tags.add_theme_constant_override("v_separation", 2)
		if stk_a_val <= 0:
			top2_tags.add_child(UiWidgets.make_badge("断货停售", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		if ag_fls_mo > 0:
			top2_tags.add_child(UiWidgets.make_badge("限时促销 %d月" % ag_fls_mo, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		if is_excl_ag:
			top2_tags.add_child(UiWidgets.make_badge("★ 区域独家", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		if is_ret_ag:
			top2_tags.add_child(UiWidgets.make_badge("已停产 · 清仓", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		elif String(padv_a["code"]) != "fair":
			top2_tags.add_child(UiWidgets.make_badge(String(padv_a["tag"]), ThemeFactory.COL_RED_SOFT if String(padv_a["code"]) == "high" else Color("#DFECF2"), ThemeFactory.COL_RED_DARK if String(padv_a["code"]) == "high" else Color("#2E5B70")))
		if top2_tags.get_child_count() > 0:
			right_col2.add_child(top2_tags)
		else:
			top2_tags.free()

		var brow2: HBoxContainer = HBoxContainer.new()
		brow2.add_theme_constant_override("separation", 5)
		cab2_root.add_child(brow2)
		if is_ret_ag:
			var b_clr: Button = Button.new()
			b_clr.text = "厂商已停产 · 售完自动清仓（剩 %d 台）" % stk_a_val
			b_clr.disabled = true
			b_clr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_clr.add_theme_stylebox_override("disabled", UiWidgets.make_recessed_bay(ThemeFactory.COL_AMBER_SOFT, Color("#D4C096"), 9, 4))
			b_clr.add_theme_color_override("font_disabled_color", ThemeFactory.COL_AMBER_HOVER)
			brow2.add_child(b_clr)
			var b_liq_r: Button = Button.new()
			b_liq_r.text = "65折一键清仓"
			b_liq_r.custom_minimum_size = Vector2(0, 26)
			UiWidgets.style_console_key(b_liq_r, false, ThemeFactory.COL_RED, true)
			b_liq_r.pressed.connect(func() -> void: on_notify.call(MarketSim.clearance_liquidate_agency(state, pid), "cash"))
			brow2.add_child(b_liq_r)
		else:
			var cp_ag: int = int(ag["cost_price"])
			var bp_a: Dictionary = MarketSim.restock_batch_profile(state)
			var q_sm: int = int(bp_a["ag_small"])
			var q_lg: int = int(bp_a["ag_large"])
			var perk_ag_d: float = float(EstateSim.protagonist_perk_info(state.protagonist_id).get("agency_restock_disc", 0.0))
			var tier_ag_d: float = float(t_ag.get("restock_disc", 0.0)) + (0.05 if is_excl_ag else 0.0)
			var cost_sm: int = int(round(float(cp_ag * q_sm) * 0.94 * (1.0 - perk_ag_d) * (1.0 - tier_ag_d)))
			var b50: Button = Button.new()
			b50.text = "+%d(94折)" % q_sm
			b50.tooltip_text = "补货 %d 台实付 %s（含批量及渠道返点）" % [q_sm, ThemeFactory.fmt_compact_money(cost_sm)]
			b50.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b50.custom_minimum_size = Vector2(0, 26)
			UiWidgets.style_console_key(b50, true, Color("#457388"), true)
			UiWidgets.apply_affordability(b50, state.cash, cost_sm)
			b50.pressed.connect(func() -> void: on_notify.call(MarketSim.restock_agency(state, pid, q_sm)))
			brow2.add_child(b50)
			var cost_lg: int = int(round(float(cp_ag * q_lg) * 0.88 * (1.0 - perk_ag_d) * (1.0 - tier_ag_d)))
			var b100: Button = Button.new()
			b100.text = "+%d(88折)" % q_lg
			b100.tooltip_text = "补货 %d 台实付 %s（含批量及渠道返点）" % [q_lg, ThemeFactory.fmt_compact_money(cost_lg)]
			b100.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b100.custom_minimum_size = Vector2(0, 26)
			UiWidgets.style_console_key(b100, false, ThemeFactory.COL_GOLD, true)
			UiWidgets.apply_affordability(b100, state.cash, cost_lg)
			b100.pressed.connect(func() -> void: on_notify.call(MarketSim.restock_agency(state, pid, q_lg)))
			brow2.add_child(b100)
			if ml <= 4:
				var br: Button = Button.new()
				br.text = "续约"
				br.custom_minimum_size = Vector2(46, 26)
				UiWidgets.style_console_key(br, false, ThemeFactory.COL_AMBER, true)
				var base_p: Dictionary = {"sign_fee": int(ag.get("sign_fee", 4000))} if bool(ag.get("is_rival_agency", false)) else data.catalog_by_pid.get(pid, {})
				var renew_fee: int = MarketSim.agency_renew_fee(base_p, ag, state)
				UiWidgets.apply_affordability(br, state.cash, renew_fee)
				br.pressed.connect(func() -> void: on_notify.call(MarketSim.renew_agency(state, data, pid)))
				brow2.add_child(br)
			if stk_a_val >= 15 and ag_fls_mo <= 0:
				var b_ag_fls: Button = Button.new()
				b_ag_fls.text = "促销"
				b_ag_fls.tooltip_text = "售价 78 折开启 2 个月冲量促销（去化提速 +45%%，热度 +5）"
				b_ag_fls.custom_minimum_size = Vector2(44, 26)
				UiWidgets.style_console_key(b_ag_fls, false, ThemeFactory.COL_AMBER, true)
				b_ag_fls.pressed.connect(func() -> void: on_notify.call(MarketSim.start_agency_flash_sale(state, pid), "cash"))
				brow2.add_child(b_ag_fls)
			var ag_stock: int = maxi(0, stk_a_val)
			var est_salvage: int = ag_stock * maxi(1, int(round(float(cp_ag) * 0.65)))
			var b_liq: Button = Button.new()
			b_liq.text = "下架腾位" if ag_stock <= 0 else ("65折清仓" if ml <= 3 else "清仓腾位")
			b_liq.tooltip_text = "库存已清空，点击立即移出货架并腾出 1 个代理柜位" if ag_stock <= 0 else "提前结束本轮代理：按进价 65%% 变现剩余 %d 台库存（约 %s）并立刻腾出 1 个代理柜位" % [ag_stock, ThemeFactory.fmt_compact_money(est_salvage)]
			b_liq.custom_minimum_size = Vector2(64, 26)
			UiWidgets.style_console_key(b_liq, false, ThemeFactory.COL_RED, true)
			b_liq.pressed.connect(func() -> void: on_notify.call(MarketSim.clearance_liquidate_agency(state, pid), "cash"))
			brow2.add_child(b_liq)

		var ad_row2: HBoxContainer = HBoxContainer.new()
		ad_row2.add_theme_constant_override("separation", 5)
		cab2_root.add_child(ad_row2)
		var l_ad_a: Label = UiWidgets.make_label("广宣", 11, ThemeFactory.COL_TEXT_SUB, true)
		l_ad_a.custom_minimum_size = Vector2(28, 0)
		l_ad_a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ad_row2.add_child(l_ad_a)
		var cur_ad2: int = int(ag.get("ad_tier", 0))
		var ad1_c2: int = MarketSim.ad_tier_cost(state, 1)
		var ad2_c2: int = MarketSim.ad_tier_cost(state, 2)
		var ad_labels2: Array = [
			MarketSim.ad_tier_label(state, 0, true),
			"%s %s" % [MarketSim.ad_tier_label(state, 1, true), ThemeFactory.fmt_compact_money(ad1_c2)],
			"%s %s" % [MarketSim.ad_tier_label(state, 2, true), ThemeFactory.fmt_compact_money(ad2_c2)],
		]
		for ti2 in range(3):
			var ab2: Button = Button.new()
			ab2.text = ("● " if cur_ad2 == ti2 else "") + String(ad_labels2[ti2])
			ab2.custom_minimum_size = Vector2(0, 24)
			ab2.size_flags_horizontal = Control.SIZE_EXPAND_FILL if ti2 > 0 else Control.SIZE_SHRINK_BEGIN
			if ti2 > 0:
				var roi_a: Dictionary = MarketSim.estimate_ad_roi(state, ag, true, ti2)
				var rd_a: int = int(roi_a["net_delta"])
				ab2.tooltip_text = "销量 +%d%% · ROI 估算：预计月增毛利 %s − 月费 %s = %s%s" % [
					int(round((float((MarketSim.AD_TIERS[ti2] as Dictionary).get("boost", 1.0)) - 1.0) * 100.0)),
					ThemeFactory.fmt_compact_money(int(roi_a["est_gain"])),
					ThemeFactory.fmt_compact_money(int(roi_a["cost"])),
					"+" if rd_a >= 0 else "",
					ThemeFactory.fmt_compact_money(rd_a),
				]
			UiWidgets.style_console_key(ab2, cur_ad2 == ti2, Color("#5D6B65") if ti2 == 0 else Color("#457388"), true)
			var ti2_cap: int = ti2
			ab2.pressed.connect(func() -> void: on_notify.call(MarketSim.set_product_ad_tier(state, "ag:%d" % pid, ti2_cap)))
			ad_row2.add_child(ab2)


static func _render_orders_tab(body: VBoxContainer, state: GameState, data: DataLoader, on_notify: Callable) -> void:
	var cov_o: Dictionary = MarketSim.auto_ops_coverage(state)
	var auto_od_bar: PanelContainer = PanelContainer.new()
	auto_od_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(
		ThemeFactory.COL_GREEN_SOFT if state.auto_orders_active() else ThemeFactory.COL_AMBER_SOFT,
		ThemeFactory.COL_GREEN if state.auto_orders_active() else ThemeFactory.COL_AMBER,
		10, 1, 12, 6
	))
	body.add_child(auto_od_bar)
	var aohb: HBoxContainer = HBoxContainer.new()
	aohb.add_theme_constant_override("separation", 10)
	auto_od_bar.add_child(aohb)
	var ao_txt: String = "● 供销托管已启用：每月自动交付管理上限内（%d/%d 款）订单，大额招标也可在此手动 +12%% 冲标议价。" % [
		int(cov_o.get("managed_count", 0)), int(cov_o.get("cap", 3))
	] if state.auto_orders_active() else "提示：到期未交付的客户订单会错失回款并在月报汇总，开启「供销托管」可按月自动履约（无抽成）。"
	var aolbl: Label = UiWidgets.make_label(ao_txt, 11, ThemeFactory.COL_GREEN_DARK if state.auto_orders_active() else ThemeFactory.COL_AMBER_HOVER, true)
	aolbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aolbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aohb.add_child(aolbl)
	if not state.auto_orders_active():
		var b_en_od: Button = Button.new()
		b_en_od.text = "开启供销托管"
		b_en_od.custom_minimum_size = Vector2(110, 26)
		UiWidgets.style_console_key(b_en_od, true, ThemeFactory.COL_GREEN, true)
		b_en_od.pressed.connect(func() -> void:
			state.set_auto_ops_mode(maxi(2, state.auto_ops_mode))
			on_notify.call({"ok": true, "msg": "已开启【供销托管】：下月起自动补货并交付管理上限内客户订单！"}, "click")
		)
		aohb.add_child(b_en_od)
	if state.pending_orders.is_empty():
		var c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(c)
		c.add_child(UiWidgets.make_label("当前暂无待履约大宗订单。保持在售货架并推进下一月，海淀高校与部委采购订单会自动送达！", 13, ThemeFactory.COL_MUTED))
		return
	var ready_cnt: int = 0
	var ready_rev: int = 0
	for od_r in state.pending_orders:
		var pv_r: Dictionary = MarketSim.order_fulfill_preview(state, od_r)
		if int(pv_r.get("deficit", 1)) == 0:
			ready_cnt += 1
			ready_rev += int(od_r["qty"]) * int(od_r["unit_price"])
	if ready_cnt >= 1:
		var obar: PanelContainer = PanelContainer.new()
		obar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN, 10, 1, 12, 7))
		body.add_child(obar)
		var ohb: HBoxContainer = HBoxContainer.new()
		ohb.add_theme_constant_override("separation", 10)
		obar.add_child(ohb)
		var olbl: Label = UiWidgets.make_label("当前共有 %d 笔现货充足的大单可立即交付回款（合计 %s）" % [ready_cnt, ThemeFactory.fmt_money(ready_rev)], 12, ThemeFactory.COL_GREEN_DARK, true)
		olbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		olbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ohb.add_child(olbl)
		var b_all_od: Button = Button.new()
		b_all_od.text = "一键交付全部现货 (%d笔)" % ready_cnt
		b_all_od.custom_minimum_size = Vector2(182, 30)
		UiWidgets.style_console_key(b_all_od, true, ThemeFactory.COL_GREEN, true)
		b_all_od.pressed.connect(func() -> void: on_notify.call(MarketSim.fulfill_all_ready_orders(state), "cash"))
		ohb.add_child(b_all_od)
	for od in state.pending_orders:
		var oid: int = int(od["id"])
		var is_t: bool = String(od["kind"]) == "tender"
		var is_late: bool = bool(od.get("late", false))
		var card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
			ThemeFactory.COL_RED_SOFT if is_late else (ThemeFactory.COL_AMBER_SOFT if is_t else Color("#F6F3EB")),
			ThemeFactory.COL_RED if is_late else (ThemeFactory.COL_AMBER if is_t else ThemeFactory.COL_PRIMARY),
			Color(0.45, 0.40, 0.32, 0.04), false, 10, 8
		)
		body.add_child(card)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		card.add_child(hb)

		var lv: VBoxContainer = VBoxContainer.new()
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lv.add_theme_constant_override("separation", 4)
		hb.add_child(lv)
		var th: HBoxContainer = HBoxContainer.new()
		th.add_theme_constant_override("separation", 8)
		lv.add_child(th)
		var order_badge: String = "迟交 7 折" if is_late else ("重点招标" if is_t else "机构大单")
		var order_badge_color: Color = ThemeFactory.COL_RED if is_late else (ThemeFactory.COL_AMBER if is_t else ThemeFactory.COL_PRIMARY)
		th.add_child(UiWidgets.make_badge(order_badge, order_badge_color, Color.WHITE))
		var od_title: Label = UiWidgets.make_label("%s · 采购【%s】" % [String(od["client_name"]), String(od["product_name"])], 15, ThemeFactory.COL_TEXT, true)
		od_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		od_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		th.add_child(od_title)
		var tot: int = int(od["qty"]) * int(od["unit_price"])
		var pv: Dictionary = MarketSim.order_fulfill_preview(state, od)
		var deficit: int = int(pv.get("deficit", 0))
		var rcost: int = int(pv.get("restock_cost", 0))
		var stock_info: String = "现货充足 (%d/%d)" % [int(pv.get("stock", 0)), int(od["qty"])] if deficit == 0 else "缺口 %d 台（紧急补货成本 %s）" % [deficit, ThemeFactory.fmt_compact_money(rcost)]
		var original_price: int = int(od.get("original_unit_price", od.get("unit_price", 0)))
		var price_txt: String = "迟交价 ¥%d（原价 ¥%d）" % [int(od["unit_price"]), original_price] if is_late else "单价 ¥%d" % int(od["unit_price"])
		var expiry_txt: String = "迟交补救剩 %d 月" % int(od["expires_in"]) if is_late else "剩 %d 月" % int(od["expires_in"])
		var od_sub: Label = UiWidgets.make_label("需求 %d 台 · %s · 总回款 %s · %s · %s" % [int(od["qty"]), price_txt, ThemeFactory.fmt_money(tot), stock_info, expiry_txt], 12, ThemeFactory.COL_RED_DARK if is_late else ThemeFactory.COL_TEXT_SUB)
		od_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(od_sub)

		var btn_col: VBoxContainer = VBoxContainer.new()
		btn_col.add_theme_constant_override("separation", 6)
		btn_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(btn_col)
		var b_go: Button = Button.new()
		if deficit <= 0:
			b_go.text = "迟交回款 %s" % ThemeFactory.fmt_compact_money(tot) if is_late else ("稳妥交付 %s" % ThemeFactory.fmt_compact_money(tot) if is_t else "立即交付回款 %s" % ThemeFactory.fmt_compact_money(tot))
			UiWidgets.style_console_key(b_go, true, ThemeFactory.COL_GREEN, false)
			b_go.pressed.connect(func() -> void: on_notify.call(MarketSim.fulfill_order(state, oid), "cash"))
		else:
			var is_ret_blk: bool = bool(pv.get("retired_block", false))
			var tp_od: int = int(pv.get("true_profit", pv.get("net_gain", 0)))
			var tp_lbl: String = ("毛利+%s" % ThemeFactory.fmt_compact_money(tp_od)) if tp_od >= 0 else ("亏%s" % ThemeFactory.fmt_compact_money(-tp_od))
			b_go.text = "产品已停产无法补货" if is_ret_blk else "补齐%d并交付 (%s)" % [deficit, tp_lbl]
			UiWidgets.style_console_key(b_go, true, ThemeFactory.COL_AMBER, false)
			UiWidgets.apply_affordability(b_go, state.cash, rcost, is_ret_blk)
			b_go.pressed.connect(func() -> void: on_notify.call(MarketSim.restock_and_fulfill_order(state, oid), "cash"))
		b_go.custom_minimum_size = Vector2(204, 38)
		btn_col.add_child(b_go)
		if is_t and not is_late:
			var bpv: Dictionary = MarketSim.tender_bid_preview(state, data, od)
			var b_bid: Button = Button.new()
			b_bid.custom_minimum_size = Vector2(204, 30)
			b_bid.add_theme_font_size_override("font_size", 11)
			if deficit <= 0:
				b_bid.text = "加价+12%%冲标 (胜率%d%% · +%s)" % [int(bpv["win_pct"]), ThemeFactory.fmt_compact_money(int(bpv["extra_rev"]))]
				b_bid.tooltip_text = "凭借产品竞争力(%d)、声望与销售团队实力尝试加价 +12%% 报价（成交回款 %s · 额外声望+1；若流标则订单取消）" % [int(bpv["comp_score"]), ThemeFactory.fmt_compact_money(int(bpv["bid_total"]))]
				UiWidgets.style_console_key(b_bid, false, ThemeFactory.COL_AMBER, true)
				b_bid.pressed.connect(func() -> void: on_notify.call(MarketSim.bid_tender_order(state, data, oid), "unlock"))
			else:
				b_bid.text = "备齐现货后可冲标 +12%% (胜率%d%%)" % int(bpv["win_pct"])
				b_bid.disabled = true
				b_bid.tooltip_text = "加价冲标要求先备齐现货（当前缺口 %d 台）" % deficit
				ThemeFactory.style_ghost_button(b_bid, ThemeFactory.COL_MUTED, 7)
			btn_col.add_child(b_bid)


static func _render_catalog_tab(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_guide_pulse: Callable,
	on_goto_map: Callable = Callable()
) -> void:
	var avail: Array = MarketSim.available_catalog(state, data)
	var upc_bar: PanelContainer = PanelContainer.new()
	upc_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(Color("#E6E0D3"), Color("#CFC6B4"), 10, 5))
	body.add_child(upc_bar)
	var upc_lbl: Label = UiWidgets.make_label("%s 当季开放 %d 款在售代理（随年代陆续开放，到达淘汰期自动停产下架）" % [state.date_string(), avail.size()], 11, ThemeFactory.COL_TEXT_SUB, true)
	upc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	upc_bar.add_child(upc_lbl)

	var max_ag: int = EstateSim.max_agency_slots(state)
	var slots_full: bool = state.agencies.size() >= max_ag
	if slots_full:
		var full_bar: PanelContainer = PanelContainer.new()
		full_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_AMBER_SOFT, Color("#D4C096"), 11, 7))
		body.add_child(full_bar)
		var fhb: HBoxContainer = HBoxContainer.new()
		fhb.add_theme_constant_override("separation", 10)
		full_bar.add_child(fhb)
		var flbl: Label = UiWidgets.make_label("代理柜位已满（%d / %d 款）：可直接升级扩充柜位（展厅 +3/级 最高Lv.6共+18 · 卖场扩建 +2/级 · 最高 36 款），或回货架清仓腾位。" % [state.agencies.size(), max_ag], 12, ThemeFactory.COL_AMBER_HOVER, true)
		flbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fhb.add_child(flbl)
		# 原地一键升级扩位按钮（优先升级展厅设施 Lv.1-6 每级 +3，其次原地扩建已有卖场/总部，最后跳转地图新开）
		var s_lvl_f: int = EstateSim.facility_level(state, "sales")
		var s_max_f: int = EstateSim.facility_max_level("sales")
		var b_exp_slot: Button = Button.new()
		b_exp_slot.custom_minimum_size = Vector2(168, 28)
		if s_lvl_f < s_max_f:
			var fc_next: int = EstateSim.facility_upgrade_cost(state, "sales", s_lvl_f + 1)
			b_exp_slot.text = "升级展厅 +3柜位 (%s)" % ThemeFactory.fmt_compact_money(fc_next)
			ThemeFactory.style_role_button(b_exp_slot, "gold", 6)
			UiWidgets.apply_affordability(b_exp_slot, state.cash, fc_next)
			b_exp_slot.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_office_facility(state, "sales"), "unlock"))
		else:
			var up_site: Dictionary = {}
			for os_it in state.owned_sites:
				var os_r: String = String(os_it.get("role", ""))
				if (os_r == "store" or os_r == "hq") and not EstateSim.is_site_inactive(String(os_it.get("mode", ""))) and int(os_it.get("level", 1)) < 5:
					if up_site.is_empty() or (os_r == "store" and String(up_site.get("role", "")) != "store"):
						up_site = os_it
			if not up_site.is_empty():
				var up_id: int = int(up_site.get("landmark_id", -1))
				var up_lv: int = int(up_site.get("level", 1))
				var up_c: int = EstateSim.current_upgrade_cost(state, up_lv, data.landmarks_by_id.get(up_id, {}), String(up_site.get("role", "")))
				var add_n: int = 2 if String(up_site.get("role", "")) == "store" else 1
				var r_nm: String = "卖场" if String(up_site.get("role", "")) == "store" else "总部"
				b_exp_slot.text = "扩建%s +%d柜位 (%s)" % [r_nm, add_n, ThemeFactory.fmt_compact_money(up_c)]
				ThemeFactory.style_role_button(b_exp_slot, "gold", 6)
				UiWidgets.apply_affordability(b_exp_slot, state.cash, up_c)
				b_exp_slot.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_site(state, up_id, data), "unlock"))
			else:
				b_exp_slot.text = "去地图新开卖场 +2柜位 →"
				ThemeFactory.style_role_button(b_exp_slot, "navy", 6)
				b_exp_slot.pressed.connect(func() -> void: on_goto_map.call("store"))
		fhb.add_child(b_exp_slot)
		var b_free: Button = Button.new()
		b_free.text = "去货架清仓腾位 →"
		b_free.custom_minimum_size = Vector2(132, 28)
		UiWidgets.style_console_key(b_free, false, ThemeFactory.COL_GOLD, false)
		b_free.pressed.connect(func() -> void: on_tab.call(0))
		fhb.add_child(b_free)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	# 完整渲染全部在售商品（原生游戏实体收藏盒卡片：左 74x74 打光产品展台 + 年代钢印 ｜ 右 规格仪与浮雕签约键）
	for p in avail:
		var pid: int = int(p["pid"])
		var signed: bool = bool(p["is_signed"])
		var cat: Dictionary = data.categories_by_id.get(int(p["category_id"]), {})
		var st_arr: Array = p.get("stats", [20, 20, 20])
		var ttag: Dictionary = MarketSim.catalog_trend_tag(state, data, p)
		var tcode: String = String(ttag.get("code", "steady"))
		var short_cat: String = "磁盘存储" if int(p["category_id"]) == 8 else String(cat.get("name", "科技")).split("/")[0].split("(")[0]
		var rw_b: Dictionary = MarketSim.catalog_realworld_brief(p, cat)
		var v_loy: Dictionary = MarketSim.vendor_loyalty_info(state, String(p.get("vendor", "")))
		var rel_yr: int = int(p.get("release_year", 1984 + int(p.get("release_month", 0)) / 12))
		var m_ret: int = int(p.get("months_to_retire", maxi(1, int(p.get("retire_month", 48)) - state.turn_index)))
		var ret_txt: String = "即将淘汰·剩%d月" % m_ret if m_ret <= 6 else ("剩%d年%d月" % [m_ret / 12, m_ret % 12] if m_ret >= 12 else "剩%d月" % m_ret)

		var card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
			Color("#EEF3EE") if signed else Color("#F6F3EB"),
			ThemeFactory.COL_GREEN if signed else Color("#467388"),
			Color(0.45, 0.40, 0.32, 0.04),
			false, 10, 8
		)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var outer_h: HBoxContainer = HBoxContainer.new()
		outer_h.add_theme_constant_override("separation", 10)
		card.add_child(outer_h)

		var ped_c: UiWidgets.ProductPedestal = UiWidgets.ProductPedestal.new(
			int(p["category_id"]),
			74,
			ThemeFactory.COL_GREEN if signed else ThemeFactory.COL_GOLD,
			"'%02d" % (rel_yr % 100),
			ThemeFactory.COL_GREEN_SOFT if signed else ThemeFactory.COL_AMBER_SOFT,
			ThemeFactory.COL_GREEN_DARK if signed else ThemeFactory.COL_AMBER_HOVER
		)
		ped_c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		outer_h.add_child(ped_c)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 5)
		outer_h.add_child(vb)

		var nl: Label = UiWidgets.make_label(String(p["name"]), 14, ThemeFactory.COL_TEXT, true)
		nl.clip_text = true
		nl.tooltip_text = String(p["name"])
		vb.add_child(nl)
		vb.add_child(UiWidgets.make_label("%s · %s · %s" % [String(p["vendor"]), short_cat, ret_txt], 11, ThemeFactory.COL_RED_DARK if m_ret <= 6 else ThemeFactory.COL_TEXT_SUB, m_ret <= 6))
		var top: HFlowContainer = HFlowContainer.new()
		top.add_theme_constant_override("h_separation", 4)
		top.add_theme_constant_override("v_separation", 2)
		top.add_child(UiWidgets.make_badge(String(rw_b["channel_tag"]), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		if tcode != "steady":
			top.add_child(UiWidgets.make_badge(String(ttag.get("label", "")), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		if int(v_loy.get("tier", 0)) >= 1:
			top.add_child(UiWidgets.make_badge(String(v_loy["label"]), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		vb.add_child(top)

		# 3 轴迷你硬件属性条（护眼暖沙槽 + 莫兰迪低饱和进度条）
		var stat_bay: PanelContainer = PanelContainer.new()
		stat_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(Color("#EAE4D7"), Color("#D2C9B6"), 7, 4))
		vb.add_child(stat_bay)
		var st_hb: HBoxContainer = HBoxContainer.new()
		st_hb.add_theme_constant_override("separation", 6)
		stat_bay.add_child(st_hb)
		st_hb.add_child(UiWidgets.make_mini_stat_bar("观", int(st_arr[0]), Color("#467B91")))
		st_hb.add_child(UiWidgets.make_v_divider(Color(0.55, 0.50, 0.40, 0.28), 12))
		st_hb.add_child(UiWidgets.make_mini_stat_bar("能", int(st_arr[1]), Color("#3A8264")))
		st_hb.add_child(UiWidgets.make_v_divider(Color(0.55, 0.50, 0.40, 0.28), 12))
		st_hb.add_child(UiWidgets.make_mini_stat_bar("质", int(st_arr[2]), Color("#BE8634")))

		var brief_lbl: Label = UiWidgets.make_label(String(rw_b["brief"]), 11, ThemeFactory.COL_TEXT_SUB)
		brief_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(brief_lbl)

		var bot: HBoxContainer = HBoxContainer.new()
		bot.add_theme_constant_override("separation", 6)
		vb.add_child(bot)
		var c_pr: int = int(p["cost_price"])
		var r_pr: int = int(p["retail_price"])
		var margin_u: int = maxi(0, r_pr - c_pr)
		var price_col: VBoxContainer = VBoxContainer.new()
		price_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		price_col.add_theme_constant_override("separation", 1)
		bot.add_child(price_col)
		var p_top: HBoxContainer = HBoxContainer.new()
		p_top.add_theme_constant_override("separation", 6)
		price_col.add_child(p_top)
		p_top.add_child(UiWidgets.make_label("进¥%d → 售¥%d" % [c_pr, r_pr], 12, ThemeFactory.COL_AMBER_HOVER, true))
		p_top.add_child(UiWidgets.make_badge("+%s/台" % ThemeFactory.fmt_compact_money(margin_u), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		var sign_fee: int = MarketSim.effective_sign_fee(state, p)
		var init_qty: int = int(MarketSim.restock_batch_profile(state)["ag_init"])
		var need_cash: int = sign_fee + c_pr * init_qty
		var fee_lbl: Label = UiWidgets.make_label("签约 %s · 含首进 %s" % [ThemeFactory.fmt_compact_money(sign_fee), ThemeFactory.fmt_compact_money(need_cash)], 11, ThemeFactory.COL_RED_DARK if (not signed and state.cash < need_cash) else ThemeFactory.COL_MUTED)
		fee_lbl.clip_text = true
		price_col.add_child(fee_lbl)
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(96, 28)
		if signed:
			btn.text = "✓ 已代理"
			btn.disabled = true
			btn.add_theme_font_size_override("font_size", 11)
			btn.add_theme_stylebox_override("disabled", UiWidgets.make_recessed_bay(ThemeFactory.COL_GREEN_SOFT, Color("#B4CDBF"), 10, 4))
			btn.add_theme_color_override("font_disabled_color", ThemeFactory.COL_GREEN_DARK)
		elif slots_full:
			btn.text = "柜位已满(%d/%d)" % [state.agencies.size(), max_ag]
			btn.disabled = true
			btn.tooltip_text = "当前代理柜位已满：请先去【我的在售货架】清仓腾位，或升级销售展厅设施 / 扩建专卖卖场"
			btn.add_theme_font_size_override("font_size", 11)
			btn.add_theme_stylebox_override("disabled", UiWidgets.make_recessed_bay(ThemeFactory.COL_AMBER_SOFT, Color("#D4C096"), 9, 4))
			btn.add_theme_color_override("font_disabled_color", ThemeFactory.COL_AMBER_HOVER)
		else:
			btn.text = "现金不足(需%s)" % ThemeFactory.fmt_compact_money(need_cash) if state.cash < need_cash else "签约+首进%d台" % init_qty
			UiWidgets.style_console_key(btn, true, ThemeFactory.COL_PRIMARY, true)
			UiWidgets.apply_affordability(btn, state.cash, need_cash)
			btn.pressed.connect(func() -> void: on_notify.call(MarketSim.sign_agency(state, data, pid, init_qty)))
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		on_guide_pulse.call(btn, "sign_agency")
		bot.add_child(btn)


static func _render_rival_products_tab(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_open_panel: Callable,
	_on_goto_map: Callable = Callable()
) -> void:
	body.add_child(UiWidgets.make_console_section_header(
		"中关村友商在售新品 · 代理分销与版权收购（当前 %d 款）" % state.rival_products.size(),
		"可直接签约代理友商热销新品赚取渠道差价，或斥资买断产品版权直接转入我方自主产品线（友好关系享进价与收购折扣；整体收购公司请前往【商战法务 → 战略并购】）"
	))
	if state.rival_products.is_empty():
		var emp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp)
		emp.add_child(UiWidgets.make_label("当前中关村暂无友商在售新品，可推进月度等待行业动态或切换至【时代货架】签约经典产品。", 12, ThemeFactory.COL_MUTED))
		return

	var max_ag: int = EstateSim.max_agency_slots(state)
	var slots_full: bool = state.agencies.size() >= max_ag
	var sorted_rps: Array = state.rival_products.duplicate()
	sorted_rps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("quality", 0)) > int(b.get("quality", 0))
	)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	for raw_rp in sorted_rps:
		var rp: Dictionary = raw_rp as Dictionary
		var rpid: int = int(rp.get("id", -1))
		var rid: int = int(rp.get("rival_id", -1))
		var terms: Dictionary = MarketSim.rival_product_terms(state, data, rp)
		var is_signed: bool = bool(terms["is_signed"])
		var rel: int = int(terms["relation"])
		var rel_lbl: String = RivalrySim.relation_label(rel)
		var rel_col: Color = ThemeFactory.COL_GREEN_DARK if rel >= 25 else (ThemeFactory.COL_RED_DARK if rel <= -20 else ThemeFactory.COL_MUTED)
		var qual: int = int(rp.get("quality", 60))
		var cost_p: int = int(terms["cost_price"])
		var retail_p: int = int(terms["retail_price"])
		var sign_fee: int = int(terms["sign_fee"])
		var init_qty: int = int(terms["init_qty"])
		var ag_total: int = int(terms["agency_total"])
		var buyout_p: int = int(terms["buyout_price"])
		var blocked_hostile: bool = bool(terms["agency_blocked_hostile"])

		var card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
			Color("#EEF3EE") if is_signed else Color("#F6F3EB"),
			ThemeFactory.COL_GREEN if is_signed else ThemeFactory.COL_PRIMARY,
			Color(0.45, 0.40, 0.32, 0.04), false, 10, 8
		)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var outer: HBoxContainer = HBoxContainer.new()
		outer.add_theme_constant_override("separation", 10)
		card.add_child(outer)
		outer.add_child(UiWidgets.ProductPedestal.new(
			int(rp.get("category_id", 0)), 64,
			ThemeFactory.COL_GREEN if is_signed else ThemeFactory.COL_GOLD,
			"%d分" % qual,
			ThemeFactory.COL_GREEN_SOFT if is_signed else ThemeFactory.COL_AMBER_SOFT,
			ThemeFactory.COL_GREEN_DARK if is_signed else ThemeFactory.COL_AMBER_HOVER
		))

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 5)
		outer.add_child(vb)

		var nl: Label = UiWidgets.make_label(String(rp.get("name", "友商新品")), 15, ThemeFactory.COL_TEXT, true)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(nl)

		var tags: HFlowContainer = HFlowContainer.new()
		tags.add_theme_constant_override("h_separation", 5)
		tags.add_theme_constant_override("v_separation", 4)
		vb.add_child(tags)
		tags.add_child(UiWidgets.make_badge(String(terms["rival_name"]), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		tags.add_child(UiWidgets.make_badge(String(terms["cat_name"]).split("/")[0].left(6), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		tags.add_child(UiWidgets.make_badge("评分 %d" % qual, ThemeFactory.COL_GREEN_SOFT if qual >= 78 else ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_GREEN_DARK if qual >= 78 else ThemeFactory.COL_TEXT_SUB))
		tags.add_child(UiWidgets.make_badge("关系 %s" % rel_lbl, ThemeFactory.COL_SURFACE_ALT, rel_col))

		var info_l: Label = UiWidgets.make_label("进价 ¥%d → 零售 ¥%d · 月销 %d台 · 代理授权费 %s" % [
			cost_p, retail_p, int(rp.get("monthly_sales", 30)), ThemeFactory.fmt_compact_money(sign_fee)
		], 11, ThemeFactory.COL_TEXT_SUB)
		info_l.tooltip_text = "与该友商关系友好/盟友时可享更低代理授权费与收购折扣"
		info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(info_l)

		var act_flow: HFlowContainer = HFlowContainer.new()
		act_flow.add_theme_constant_override("h_separation", 6)
		act_flow.add_theme_constant_override("v_separation", 6)
		vb.add_child(act_flow)

		var b_ag: Button = Button.new()
		b_ag.custom_minimum_size = Vector2(0, 30)
		if is_signed:
			b_ag.text = "已代理 · 去货架"
			UiWidgets.style_console_key(b_ag, true, ThemeFactory.COL_GREEN, true)
			b_ag.pressed.connect(func() -> void: on_tab.call(0))
		elif blocked_hostile:
			b_ag.text = "敌对拒签 · 去外交"
			UiWidgets.style_console_key(b_ag, false, ThemeFactory.COL_RED, true)
			b_ag.pressed.connect(func() -> void: on_open_panel.call("rival_interact", rid))
		elif slots_full:
			b_ag.text = "柜位已满(%d/%d)" % [state.agencies.size(), max_ag]
			b_ag.disabled = true
			UiWidgets.style_console_key(b_ag, false, ThemeFactory.COL_AMBER, true)
		else:
			b_ag.text = "代理+首进%d台 (%s)" % [init_qty, ThemeFactory.fmt_compact_money(ag_total)]
			UiWidgets.style_console_key(b_ag, true, ThemeFactory.COL_PRIMARY, true)
			UiWidgets.apply_affordability(b_ag, state.cash, ag_total)
			var rpid_cap1: int = rpid
			b_ag.pressed.connect(func() -> void: on_notify.call(MarketSim.sign_rival_product_agency(state, data, rpid_cap1), "cash"))
		act_flow.add_child(b_ag)

		var b_buy: Button = Button.new()
		b_buy.text = "收购版权 (%s)" % ThemeFactory.fmt_compact_money(buyout_p)
		b_buy.tooltip_text = "买断该产品全部版权并转入我方自研产品线（获 45 套库存，可自主定价/量产/发补丁/研发 V2）"
		b_buy.custom_minimum_size = Vector2(0, 30)
		UiWidgets.style_console_key(b_buy, false, ThemeFactory.COL_GOLD, true)
		UiWidgets.apply_affordability(b_buy, state.cash, buyout_p)
		var rpid_cap2: int = rpid
		b_buy.pressed.connect(func() -> void: on_notify.call(MarketSim.acquire_rival_product(state, data, rpid_cap2), "fanfare"))
		act_flow.add_child(b_buy)


static func _render_distributors_tab(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_open_panel: Callable
) -> void:
	var avail: Array = MarketSim.available_distributors(state, data)
	var pol: Dictionary = MarketSim.distributor_policy_info(state.distributor_policy)
	var last_d_u: int = 0
	var last_d_rev: int = 0
	for d_r in state.distributors:
		last_d_u += int((d_r as Dictionary).get("last_month_sold", 0))
		last_d_rev += int((d_r as Dictionary).get("last_month_rev", 0))

	var head_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE_ALT)
	body.add_child(head_c)
	var hv: VBoxContainer = VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	head_c.add_child(hv)
	hv.add_child(UiWidgets.make_label("自研下游分销代理商网络 · 已签约 %d / %d 家（上月分销 %d 套 · 回款 %s）" % [
		state.distributors.size(), avail.size(), last_d_u, ThemeFactory.fmt_compact_money(last_d_rev)
	], 13, ThemeFactory.COL_TEXT, true))
	var sub_l: Label = UiWidgets.make_label("推出高竞争力自研产品后，可招募各地代理商替你分销铺货：每月自动批量提走自研现货、不占用自有门店客流上限，彻底打通研发→工厂→全国渠道闭环！", 11, ThemeFactory.COL_TEXT_SUB)
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(sub_l)

	var pol_flow: HFlowContainer = HFlowContainer.new()
	pol_flow.add_theme_constant_override("h_separation", 8)
	pol_flow.add_theme_constant_override("v_separation", 6)
	hv.add_child(pol_flow)
	pol_flow.add_child(UiWidgets.make_label("渠道返利政策：", 11, ThemeFactory.COL_MUTED, true))
	for pi in range(MarketSim.DISTRIBUTOR_POLICIES.size()):
		var pd: Dictionary = MarketSim.distributor_policy_info(pi)
		var pb: Button = Button.new()
		pb.text = String(pd["name"])
		pb.tooltip_text = String(pd["desc"])
		pb.custom_minimum_size = Vector2(0, 26)
		pb.add_theme_font_size_override("font_size", 11)
		if state.distributor_policy == pi:
			UiWidgets.style_console_key(pb, true, ThemeFactory.COL_PRIMARY, true)
		else:
			UiWidgets.style_console_key(pb, false, ThemeFactory.COL_GOLD, true)
		var pi_cap: int = pi
		pb.pressed.connect(func() -> void: on_notify.call(MarketSim.set_distributor_policy(state, pi_cap), "click"))
		pol_flow.add_child(pb)
	var pol_desc_l: Label = UiWidgets.make_label("当前生效：%s" % String(pol["desc"]), 11, ThemeFactory.COL_PRIMARY_HOVER, true)
	pol_desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(pol_desc_l)

	if state.own_products.is_empty():
		var emp_o: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		body.add_child(emp_o)
		var ev_o: HBoxContainer = HBoxContainer.new()
		ev_o.add_theme_constant_override("separation", 10)
		emp_o.add_child(ev_o)
		var el_o: Label = UiWidgets.make_label("当前尚未上市自研产品：请先在研发中心立项推出首款自研新品，即可开启招募全国代理商！", 12, ThemeFactory.COL_AMBER_HOVER, true)
		el_o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		el_o.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ev_o.add_child(el_o)
		var b_rd: Button = Button.new()
		b_rd.text = "前往研发中心 →"
		b_rd.custom_minimum_size = Vector2(124, 30)
		UiWidgets.style_console_key(b_rd, true, ThemeFactory.COL_PRIMARY, true)
		b_rd.pressed.connect(func() -> void: on_open_panel.call("research", 0))
		ev_o.add_child(b_rd)

	var visible_dists: Array = []
	for raw_d_chk in avail:
		var dc: Dictionary = raw_d_chk as Dictionary
		if bool(dc.get("signed", false)) or bool(dc.get("can_recruit", false)):
			visible_dists.append(dc)

	if visible_dists.is_empty() and not state.own_products.is_empty():
		var emp_d: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp_d)
		emp_d.add_child(UiWidgets.make_label("当前暂无已达合作门槛的全国分销商，提升企业声望或自研产品竞争力后将陆续开放签约。", 12, ThemeFactory.COL_MUTED))

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	for raw_it in visible_dists:
		var it: Dictionary = raw_it as Dictionary
		var did: String = String(it["id"])
		var is_signed: bool = bool(it["signed"])
		var rec: Dictionary = it.get("record", {}) as Dictionary
		var card: UiWidgets.GameStageFrame = UiWidgets.GameStageFrame.new(
			Color("#EEF3EE") if is_signed else Color("#F6F3EB"),
			ThemeFactory.COL_GREEN if is_signed else ThemeFactory.COL_PRIMARY,
			Color(0.45, 0.40, 0.32, 0.04), false, 10, 8
		)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var title_l: Label = UiWidgets.make_label(String(it["name"]), 15, ThemeFactory.COL_TEXT, true)
		title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(title_l)

		var tags: HFlowContainer = HFlowContainer.new()
		tags.add_theme_constant_override("h_separation", 5)
		tags.add_theme_constant_override("v_separation", 4)
		vb.add_child(tags)
		tags.add_child(UiWidgets.make_badge(String(it["region"]), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		var pref_k: String = String(it.get("kind_pref", "any"))
		if pref_k == "software":
			tags.add_child(UiWidgets.make_badge("偏好软件 +20%", ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY_HOVER))
		elif pref_k == "hardware":
			tags.add_child(UiWidgets.make_badge("偏好硬件 +20%", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		else:
			tags.add_child(UiWidgets.make_badge("全品类通吃", ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
		if is_signed:
			var t_d: Dictionary = MarketSim.distributor_tier_info(rec)
			var t_lv_d: int = int(t_d.get("tier", 1))
			tags.add_child(UiWidgets.make_badge(
				String(t_d["label"]) + ((" +%d%%量" % int(round(float(t_d["vol_bonus"]) * 100.0))) if t_lv_d > 1 else ""),
				ThemeFactory.COL_AMBER_SOFT if t_lv_d >= 3 else ThemeFactory.COL_GREEN_SOFT,
				ThemeFactory.COL_AMBER_HOVER if t_lv_d >= 3 else ThemeFactory.COL_GREEN_DARK
			))
			if int(rec.get("starve_months", 0)) >= 2:
				tags.add_child(UiWidgets.make_badge("连续断货预警", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		else:
			tags.add_child(UiWidgets.make_badge("声望≥%d" % int(it["req_rep"]), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
			if int(it["eff_req_comp"]) > 0:
				tags.add_child(UiWidgets.make_badge("竞争力≥%d" % int(it["eff_req_comp"]), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))

		var desc_l: Label = UiWidgets.make_label(String(it["desc"]), 11, ThemeFactory.COL_TEXT_SUB)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(desc_l)

		var stat_txt: String = ""
		if is_signed:
			var lp: String = String(rec.get("last_product", ""))
			stat_txt = "上月提货 %d 套（回款 %s%s） · 累计分销 %d 套（%s）" % [
				int(rec.get("last_month_sold", 0)),
				ThemeFactory.fmt_compact_money(int(rec.get("last_month_rev", 0))),
				(" · 主推《%s》" % lp) if not lp.is_empty() else "",
				int(rec.get("total_sold", 0)),
				ThemeFactory.fmt_compact_money(int(rec.get("total_revenue", 0))),
			]
		else:
			stat_txt = "预计月提货约 %d 套（随主力自研竞争力浮动） · 渠道签约费 %s" % [
				int(it["est_monthly_units"]),
				ThemeFactory.fmt_compact_money(int(it["sign_cost"])),
			]
		var stat_l: Label = UiWidgets.make_label(stat_txt, 11, ThemeFactory.COL_GREEN_DARK if is_signed else ThemeFactory.COL_MUTED, is_signed)
		stat_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(stat_l)

		var act_h: HBoxContainer = HBoxContainer.new()
		act_h.add_theme_constant_override("separation", 8)
		vb.add_child(act_h)
		if is_signed:
			var b_term: Button = Button.new()
			b_term.text = "解除分销合作"
			b_term.custom_minimum_size = Vector2(0, 28)
			ThemeFactory.style_ghost_button(b_term, ThemeFactory.COL_RED_DARK, 7)
			var did_cap1: String = did
			b_term.pressed.connect(func() -> void: on_notify.call(MarketSim.terminate_distributor(state, did_cap1), "click"))
			act_h.add_child(b_term)
		elif bool(it["can_recruit"]):
			var s_cost: int = int(it["sign_cost"])
			var b_rec: Button = Button.new()
			b_rec.text = "招募签约 (%s)" % ThemeFactory.fmt_compact_money(s_cost)
			b_rec.custom_minimum_size = Vector2(0, 30)
			UiWidgets.style_console_key(b_rec, true, ThemeFactory.COL_PRIMARY, true)
			UiWidgets.apply_affordability(b_rec, state.cash, s_cost)
			var did_cap2: String = did
			b_rec.pressed.connect(func() -> void: on_notify.call(MarketSim.recruit_distributor(state, data, did_cap2), "unlock"))
			act_h.add_child(b_rec)
		else:
			var b_lk: Button = Button.new()
			b_lk.text = String(it.get("lock_reason", "未满足条件"))
			b_lk.disabled = true
			b_lk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_lk.custom_minimum_size = Vector2(0, 28)
			ThemeFactory.style_ghost_button(b_lk, ThemeFactory.COL_MUTED, 7)
			act_h.add_child(b_lk)
