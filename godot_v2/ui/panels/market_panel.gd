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
	var mall_bar: PanelContainer = PanelContainer.new()
	mall_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN.lightened(0.35), 10, 1, 12, 8))
	body.add_child(mall_bar)
	var mvb: VBoxContainer = VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 6)
	mall_bar.add_child(mvb)
	var mhb: HBoxContainer = HBoxContainer.new()
	mhb.add_theme_constant_override("separation", 10)
	mvb.add_child(mhb)
	var store_scale_txt: String = "总部展柜（未开分店）" if stores.is_empty() else "总部 + %d 座专卖卖场" % stores.size()
	var ml_info: Label = UiWidgets.make_label("卖场规模：%s · 月零售吞吐 %d 台 · 代理柜位 %d / %d 款" % [
		store_scale_txt, EstateSim.total_store_capacity(state), state.agencies.size(), max_ag
	], 12, ThemeFactory.COL_GREEN_DARK, true)
	ml_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ml_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ml_info.mouse_filter = Control.MOUSE_FILTER_STOP
	ml_info.tooltip_text = "代理柜位构成：总部基础 %d + 总部档位 %d + 总部扩建 %d + 销售展厅设施 %d + 专卖卖场(含升级/买断) %d（上限 %d 款）" % [
		int(slot_bd.get("base", 4)),
		int(slot_bd.get("office_tier", 0)),
		int(slot_bd.get("hq_upgrade", 0)),
		int(slot_bd.get("sales_facility", 0)),
		int(slot_bd.get("stores", 0)),
		int(slot_bd.get("cap", 36)),
	]
	mhb.add_child(ml_info)
	var sales_lvl: int = EstateSim.facility_level(state, "sales")
	var sales_max: int = EstateSim.facility_max_level("sales")
	var b_sfac: Button = Button.new()
	b_sfac.custom_minimum_size = Vector2(180, 28)
	b_sfac.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if sales_lvl >= sales_max:
		b_sfac.text = "销售展厅设施 Lv.%d/%d" % [sales_max, sales_max]
		b_sfac.disabled = true
		ThemeFactory.style_ghost_button(b_sfac, ThemeFactory.COL_MUTED, 8)
	else:
		var s_next: int = sales_lvl + 1
		var s_cost: int = EstateSim.facility_upgrade_cost(state, "sales", s_next)
		var s_def: Dictionary = ((EstateSim.FACILITY_DEFS["sales"] as Dictionary)["levels"] as Array)[s_next - 1]
		b_sfac.text = "升级展厅 柜位+3 (Lv.%d→%d · %s)" % [sales_lvl, s_next, ThemeFactory.fmt_compact_money(s_cost)]
		b_sfac.tooltip_text = "升级「%s」：%s" % [String(s_def.get("name", "")), String(s_def.get("desc", ""))]
		ThemeFactory.style_accent_button(b_sfac, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN, Color.WHITE, 8)
		UiWidgets.apply_affordability(b_sfac, state.cash, s_cost)
		b_sfac.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_office_facility(state, "sales"), "unlock"))
	mhb.add_child(b_sfac)
	var b_add_mall: Button = Button.new()
	b_add_mall.text = "地图扩建卖场 →"
	b_add_mall.custom_minimum_size = Vector2(124, 28)
	b_add_mall.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemeFactory.style_ghost_button(b_add_mall, ThemeFactory.COL_GREEN_DARK, 8)
	UiWidgets.attach_button_juice(b_add_mall)
	b_add_mall.pressed.connect(func() -> void: on_goto_map.call("store"))
	mhb.add_child(b_add_mall)

	# 状态徽章独立流式排布：自动换行，彻底杜绝多徽章同时出现时横向撑爆弹窗边框
	var mbadges: HFlowContainer = HFlowContainer.new()
	mbadges.add_theme_constant_override("h_separation", 8)
	mbadges.add_theme_constant_override("v_separation", 4)
	if slots_full:
		mbadges.add_child(UiWidgets.make_badge("柜位已满 %d/%d" % [state.agencies.size(), max_ag], ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	var seas_i: Dictionary = MarketSim.seasonal_demand_info(state.month)
	if String(seas_i.get("code", "normal")) != "normal":
		var is_pk: bool = String(seas_i["code"]) == "peak"
		mbadges.add_child(UiWidgets.make_badge(String(seas_i["label"]), ThemeFactory.COL_AMBER_SOFT if is_pk else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_AMBER_HOVER if is_pk else ThemeFactory.COL_MUTED))
	var eco_i: Dictionary = MarketSim.ecosystem_synergy_info(state)
	if bool(eco_i.get("active", false)):
		var eco_b: Control = UiWidgets.make_badge(String(eco_i["label"]), ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE)
		eco_b.tooltip_text = "公司货架同时拥有现货自研软件与自研硬件，全线自研产品获得 +8%% 生态联动销量！"
		mbadges.add_child(eco_b)
	var suite_mkt: Dictionary = OperationsSim.active_product_suites(state)
	for sm_it in suite_mkt["suites"]:
		if bool((sm_it as Dictionary).get("active", false)):
			var sb_m: Control = UiWidgets.make_badge("套装·%s +%d%%" % [String(sm_it["name"]), int(round(float(sm_it["bonus"]) * 100.0))], ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER)
			sb_m.tooltip_text = String(sm_it["desc"])
			mbadges.add_child(sb_m)
	if state.last_store_overflow_pct > 0:
		mbadges.add_child(UiWidgets.make_badge("客流溢出 %d%% · 建议扩建卖场" % state.last_store_overflow_pct, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
	if not state.distributors.is_empty():
		var dist_pol_i: Dictionary = MarketSim.distributor_policy_info(state.distributor_policy)
		var dist_b: Control = UiWidgets.make_badge("下游代理 %d家 · %s" % [state.distributors.size(), String(dist_pol_i["name"])], ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY)
		dist_b.tooltip_text = "已签约 %d 家下游分销代理商（%s），每月自动从自研现货批量提货，不占用自有门店客流上限" % [state.distributors.size(), String(dist_pol_i["desc"])]
		mbadges.add_child(dist_b)
	if mbadges.get_child_count() > 0:
		mvb.add_child(mbadges)
	else:
		mbadges.free()

	var tab_bar: PanelContainer = PanelContainer.new()
	tab_bar.add_theme_stylebox_override("panel", ThemeFactory.make_tab_track_box())
	body.add_child(tab_bar)
	var thb: HFlowContainer = HFlowContainer.new()
	thb.add_theme_constant_override("h_separation", 6)
	thb.add_theme_constant_override("v_separation", 4)
	tab_bar.add_child(thb)

	var avail_cat_cnt: int = MarketSim.available_catalog(state, data).size()
	var tabs: Array = [
		"我的在售货架 (%d)" % (state.agencies.size() + state.own_products.size()),
		"订单与招标 (%d)" % state.pending_orders.size(),
		"时代货架 (%d)" % avail_cat_cnt,
		"友商新品 (%d)" % state.rival_products.size(),
		"下游分销代理 (%d)" % state.distributors.size(),
	]
	for i in range(tabs.size()):
		var tb: Button = Button.new()
		tb.text = String(tabs[i])
		ThemeFactory.style_pill_tab(tb, active_tab == i, Color("#0F766E"))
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


static func _render_my_shelf(
	body: VBoxContainer,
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
		ThemeFactory.style_accent_button(go_b, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		go_b.pressed.connect(func() -> void: on_tab.call(2))
		ev.add_child(go_b)
		return

	# 货架汇总指标条置顶：一眼看清全局库存与营收，避免多品需滚到底部或在 820px 视口底边被折半裁切
	var tot_stock: int = 0
	var tot_ad_cost: int = MarketSim.total_monthly_ad_spend(state)
	var tot_rev_all: int = 0
	for op_s in state.own_products:
		tot_stock += int(op_s.get("stock", 0))
		tot_rev_all += int(op_s.get("total_revenue", 0))
	for ag_s in state.agencies:
		tot_stock += int(ag_s.get("stock", 0))
		tot_rev_all += int(ag_s.get("total_revenue", 0))
	var sum_p: PanelContainer = PanelContainer.new()
	sum_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#1C2421"), ThemeFactory.COL_HUD_GOLD_BORDER, 10, 1, 14, 8, 4))
	body.add_child(sum_p)
	var sh_sum: HBoxContainer = HBoxContainer.new()
	sh_sum.add_theme_constant_override("separation", 18)
	sum_p.add_child(sh_sum)
	for sm in [
		{"t": "在售商品总数", "v": "%d 款（自研%d · 代理%d）" % [state.own_products.size() + state.agencies.size(), state.own_products.size(), state.agencies.size()], "c": Color("#F8FAFC")},
		{"t": "卖场总现货", "v": "%d 台/套" % tot_stock, "c": Color("#F6EEDC")},
		{"t": "月广宣投入", "v": ThemeFactory.fmt_compact_money(tot_ad_cost), "c": ThemeFactory.COL_GOLD_LIGHT},
		{"t": "在售累计营收", "v": ThemeFactory.fmt_compact_money(tot_rev_all), "c": Color("#E8C46A")},
	]:
		var sv_m: VBoxContainer = VBoxContainer.new()
		sv_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv_m.add_theme_constant_override("separation", 2)
		sh_sum.add_child(sv_m)
		sv_m.add_child(UiWidgets.make_label(String(sm["t"]), 10, Color("#B3A98F"), true))
		sv_m.add_child(UiWidgets.make_label(String(sm["v"]), 14, sm["c"], true))

	# 货架批处理与托管条（一键补货、一键调价、展销会、自动补货与自动续约开关，彻底消除中后期逐卡点击疲劳）
	var batch_bar: PanelContainer = PanelContainer.new()
	batch_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 10, 1, 12, 8))
	body.add_child(batch_bar)
	var bvb: VBoxContainer = VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 6)
	batch_bar.add_child(bvb)
	var plan: Dictionary = MarketSim.bulk_restock_plan(state)
	var low_cnt: int = int(plan.get("count", 0))
	var plan_cost: int = int(plan.get("total_cost", 0))
	var blbl: Label = UiWidgets.make_label("货架运营工具：低库存 %d 款%s · 自动托管可解放中后期多品管理" % [low_cnt, ("（补齐需 %s）" % ThemeFactory.fmt_compact_money(plan_cost)) if low_cnt > 0 else "（库存充足）"], 12, ThemeFactory.COL_TEXT_SUB, true)
	blbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bvb.add_child(blbl)
	var bflow: HFlowContainer = HFlowContainer.new()
	bflow.add_theme_constant_override("h_separation", 8)
	bflow.add_theme_constant_override("v_separation", 6)
	bvb.add_child(bflow)
	var b_bulk: Button = Button.new()
	b_bulk.text = "一键补齐低库存 (%d款)" % low_cnt if low_cnt > 0 else "库存已齐"
	b_bulk.custom_minimum_size = Vector2(148, 28)
	if low_cnt > 0:
		ThemeFactory.style_accent_button(b_bulk, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
		UiWidgets.apply_affordability(b_bulk, state.cash, plan_cost)
		b_bulk.pressed.connect(func() -> void: on_notify.call(MarketSim.execute_bulk_restock(state), "cash"))
	else:
		b_bulk.disabled = true
		ThemeFactory.style_ghost_button(b_bulk, ThemeFactory.COL_MUTED, 8)
	bflow.add_child(b_bulk)
	var b_opt_p: Button = Button.new()
	b_opt_p.text = "批量应用建议价"
	b_opt_p.custom_minimum_size = Vector2(114, 28)
	b_opt_p.tooltip_text = "以参考价为基准：代理约 103%，自研约 104%。小幅价差不调整；跳过促销中的自研品和已退市代理。建议价不保证毛利最高，可逐款手动定价。"
	ThemeFactory.style_ghost_button(b_opt_p, ThemeFactory.COL_PRIMARY, 8)
	b_opt_p.pressed.connect(func() -> void: on_notify.call(MarketSim.optimize_all_prices(state), "click"))
	bflow.add_child(b_opt_p)
	var expo_cd: int = state.turn_index - state.last_expo_turn
	var expo_cost: int = MarketSim.expo_campaign_cost(state)
	var b_expo: Button = Button.new()
	b_expo.custom_minimum_size = Vector2(150, 28)
	if expo_cd < 6:
		b_expo.text = "展销会冷却 (%d月)" % (6 - expo_cd)
		b_expo.disabled = true
		ThemeFactory.style_ghost_button(b_expo, ThemeFactory.COL_MUTED, 8)
	else:
		b_expo.text = "办展销订货会 (%s)" % ThemeFactory.fmt_compact_money(expo_cost)
		b_expo.tooltip_text = "DOS 中关村电脑展销订货会：全货架热度 +12、未来 2 月全店客流 +14%%、声望 +1，并现场签下 1–2 笔渠道批发单（半年冷却）"
		ThemeFactory.style_accent_button(b_expo, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 8)
		UiWidgets.apply_affordability(b_expo, state.cash, expo_cost)
		b_expo.pressed.connect(func() -> void: on_notify.call(MarketSim.run_expo_campaign(state, data), "unlock"))
	bflow.add_child(b_expo)
	var b_auto_stk: Button = Button.new()
	b_auto_stk.text = "自动补货：开" if state.auto_restock_enabled else "自动补货：关"
	b_auto_stk.custom_minimum_size = Vector2(112, 28)
	b_auto_stk.tooltip_text = "开启后，每月销售前自动补齐低库存商品（强制保留 1.5 倍固定支出现金垫，绝不因补货断链）"
	if state.auto_restock_enabled:
		ThemeFactory.style_accent_button(b_auto_stk, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1), Color.WHITE, 8)
	else:
		ThemeFactory.style_ghost_button(b_auto_stk, ThemeFactory.COL_TEXT_SUB, 8)
	b_auto_stk.pressed.connect(func() -> void:
		state.auto_restock_enabled = not state.auto_restock_enabled
		on_notify.call({"ok": true, "msg": "已开启【自动智能补货】：每月销售前自动补齐低库存商品（保留安全现金垫）！" if state.auto_restock_enabled else "已关闭【自动智能补货】，恢复手动补货。"}, "click")
	)
	bflow.add_child(b_auto_stk)
	var b_auto_r: Button = Button.new()
	b_auto_r.text = "代理自动续约：开" if state.auto_renew_agencies else "代理自动续约：关"
	b_auto_r.custom_minimum_size = Vector2(128, 28)
	b_auto_r.tooltip_text = "开启后，未停产代理在合约剩 1 个月且现金充足时自动续约，避免 +3月 推进时默默断供"
	if state.auto_renew_agencies:
		ThemeFactory.style_accent_button(b_auto_r, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN, Color.WHITE, 8)
	else:
		ThemeFactory.style_ghost_button(b_auto_r, ThemeFactory.COL_TEXT_SUB, 8)
	b_auto_r.pressed.connect(func() -> void:
		state.auto_renew_agencies = not state.auto_renew_agencies
		on_notify.call({"ok": true, "msg": "已开启【代理自动续约】：未停产合约到期前将自动续签不断货！" if state.auto_renew_agencies else "已关闭【代理自动续约】，恢复手动续约。"}, "click")
	)
	bflow.add_child(b_auto_r)

	# 地图广告投放总览条（展示在投款数、月费、地图曝光位，一键跳转 3D 沙盘直观看广告牌/电子城巨幕/飞艇）
	var ad_sum: Dictionary = MarketSim.active_ad_summary(state)
	var ad_cnt: int = int(ad_sum["active_count"])
	var ad_co_t: int = int(ad_sum["company_ad_tier"])
	var ad_expo: bool = bool(ad_sum["has_expo"])
	var ad_bar: PanelContainer = PanelContainer.new()
	var ad_live: bool = ad_cnt > 0 or ad_co_t > 0 or ad_expo
	ad_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(
		Color("#FFF8E8") if ad_live else ThemeFactory.COL_SURFACE_ALT,
		ThemeFactory.COL_AMBER if ad_live else ThemeFactory.COL_BORDER,
		8, 1, 10, 6
	))
	bvb.add_child(ad_bar)
	var ad_hb: HBoxContainer = HBoxContainer.new()
	ad_hb.add_theme_constant_override("separation", 8)
	ad_bar.add_child(ad_hb)
	var ad_desc: String = ""
	if ad_live:
		var spot_txt: String = "电子城巨幕 + 运河金拱 + 广告飞艇" if bool(ad_sum["has_airship"]) else ("电子城巨幕 + 运河金拱 + 4组灯箱" if bool(ad_sum["has_mall_screen_and_arch"]) else "总部/卖场楼顶 + 运河街景灯箱")
		var co_part: String = ("公司广告【%s】" % String(ad_sum["company_ad_name"])) if ad_co_t > 0 else ""
		var pr_part: String = ("%d款单品广宣（主推【%s】）" % [ad_cnt, String(ad_sum["featured_name"])]) if ad_cnt > 0 else ""
		var ex_part: String = "展销订货会" if ad_expo else ""
		var parts_ad: Array[String] = []
		for p_s in [co_part, pr_part, ex_part]:
			if not String(p_s).is_empty():
				parts_ad.append(String(p_s))
		ad_desc = "地图广宣曝光中：%s（总月费 %s）· 已点亮：%s" % [
			" + ".join(parts_ad), ThemeFactory.fmt_compact_money(int(ad_sum["monthly_cost"])), spot_txt
		]
	else:
		ad_desc = "地图广告位空闲：可在地图右上角直接投放【公司级全城广告】，或在此开启单品广宣"
	var l_ad: Label = UiWidgets.make_label(ad_desc, 11, ThemeFactory.COL_AMBER_HOVER if ad_live else ThemeFactory.COL_MUTED, ad_live)
	l_ad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_ad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ad_hb.add_child(l_ad)
	if ad_cnt > 0 or ad_co_t > 0:
		var b_stop_ad: Button = Button.new()
		b_stop_ad.text = "全线停投"
		b_stop_ad.custom_minimum_size = Vector2(74, 26)
		b_stop_ad.add_theme_font_size_override("font_size", 11)
		ThemeFactory.style_ghost_button(b_stop_ad, ThemeFactory.COL_MUTED, 7)
		b_stop_ad.pressed.connect(func() -> void: on_notify.call(MarketSim.clear_all_ads(state), "click"))
		ad_hb.add_child(b_stop_ad)
	if on_view_ad_map.is_valid():
		var b_map_ad: Button = Button.new()
		b_map_ad.text = "地图看广告" if ad_live else "查看广告位"
		b_map_ad.custom_minimum_size = Vector2(88, 26)
		b_map_ad.add_theme_font_size_override("font_size", 11)
		if ad_live:
			ThemeFactory.style_accent_button(b_map_ad, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 7)
		else:
			ThemeFactory.style_ghost_button(b_map_ad, ThemeFactory.COL_PRIMARY, 7)
		b_map_ad.pressed.connect(func() -> void: on_view_ad_map.call())
		ad_hb.add_child(b_map_ad)

	# 轻量托管例外提示（仅当代理合同临期且压货较重、或开启自动补货但现金吃紧时出现 1 行提醒，不弹额外窗口）
	var exc_notes: Array[String] = []
	for ag_e in state.agencies:
		if int(ag_e.get("months_left", 12)) <= 1 and int(ag_e.get("stock", 0)) >= 35 and not state.auto_renew_agencies:
			exc_notes.append("【%s】合约仅剩 1 月且积压 %d 套，建议降价去化或开启自动续约" % [String(ag_e.get("name", "")), int(ag_e.get("stock", 0))])
			break
	if state.auto_restock_enabled and not state.active_projects.is_empty():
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
		for ei in range(mini(2, restock_excs.size())):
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
					state.auto_restock_enabled = false
					on_notify.call({"ok": true, "msg": "已暂停自动补货，保留现金优先用于研发立项。"}, "click")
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

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	for op in state.own_products:
		var oid: int = int(op["id"])
		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN, ThemeFactory.COL_SURFACE)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		card.add_child(vb)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		vb.add_child(top)
		top.add_child(UiWidgets.make_product_thumb(int(op.get("category_id", 0)), 48, ThemeFactory.COL_GREEN_SOFT))
		var top_col: VBoxContainer = VBoxContainer.new()
		top_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_col.add_theme_constant_override("separation", 4)
		top.add_child(top_col)
		var nl: Label = UiWidgets.make_label(String(op["name"]), 15, ThemeFactory.COL_TEXT, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top_col.add_child(nl)
		var top_tags: HFlowContainer = HFlowContainer.new()
		top_tags.add_theme_constant_override("h_separation", 5)
		top_tags.add_theme_constant_override("v_separation", 4)
		top_col.add_child(top_tags)
		var is_hw_op: bool = String(op.get("kind", "software")) == "hardware"
		var is_obs: bool = bool(op.get("obsolete", false))
		var wave_mo: int = int(op.get("upgrade_wave_months", 0))
		if wave_mo > 0:
			top_tags.add_child(UiWidgets.make_badge("换机潮 · 剩 %d 月" % wave_mo, ThemeFactory.COL_AMBER_SOFT, Color("#9A4A12")))
		var flash_mo: int = int(op.get("flash_sale_months", 0))
		if flash_mo > 0:
			top_tags.add_child(UiWidgets.make_badge("特卖清仓剩%d月" % flash_mo, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		var ftrait: String = String(op.get("focus_trait", ""))
		if not ftrait.is_empty():
			top_tags.add_child(UiWidgets.make_badge(ftrait.split("（")[0], ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))
		if int(op["stock"]) <= 0:
			top_tags.add_child(UiWidgets.make_badge("断货停售", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		elif is_obs:
			top_tags.add_child(UiWidgets.make_badge("技术老化 · 建议换代", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		var aw_o_val: int = int(round(float(op.get("awareness", 45.0))))
		var aw_badge_o: Control = UiWidgets.make_badge("热度 %d" % aw_o_val, ThemeFactory.COL_AMBER_SOFT if aw_o_val >= 70 else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_AMBER_HOVER if aw_o_val >= 70 else ThemeFactory.COL_TEXT_SUB)
		aw_badge_o.tooltip_text = "产品市场知名度（0–100）：广告与发布会可蓄积热度，高热度时切回自然口碑仍享销量惯性（当前系数 %.2f×）" % MarketSim.awareness_multiplier(float(aw_o_val))
		top_tags.add_child(aw_badge_o)
		var roi_inf: Dictionary = MarketSim.own_product_roi(op)
		var roi_bg: Color = ThemeFactory.COL_AMBER_SOFT if bool(roi_inf["blockbuster"]) else (ThemeFactory.COL_GREEN_SOFT if bool(roi_inf["broken_even"]) else ThemeFactory.COL_SURFACE_ALT)
		var roi_fg: Color = Color("#9A4A12") if bool(roi_inf["blockbuster"]) else (ThemeFactory.COL_GREEN_DARK if bool(roi_inf["broken_even"]) else ThemeFactory.COL_TEXT_SUB)
		var roi_b: Control = UiWidgets.make_badge(("★ " + String(roi_inf["label"])) if bool(roi_inf["blockbuster"]) else String(roi_inf["label"]), roi_bg, roi_fg)
		roi_b.tooltip_text = "自研 ROI 追踪：立项研发投入 %s · 累计净毛利+专利回款 %s（回报率 %d%%）" % [
			ThemeFactory.fmt_compact_money(int(roi_inf["dev_cost"])),
			ThemeFactory.fmt_compact_money(int(roi_inf["total_return"])),
			int(roi_inf["roi_pct"]),
		]
		top_tags.add_child(roi_b)
		var drag_o: Dictionary = OperationsSim.product_piracy_and_defect_drag(state, op)
		if float(drag_o.get("piracy_pct", 0.0)) >= 0.03 or float(drag_o.get("defect_pct", 0.0)) >= 0.02:
			var dg_b: Control = UiWidgets.make_badge(String(drag_o["status_label"]), ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK)
			dg_b.tooltip_text = "可在【研发中心 → 自研图鉴】升级反盗版加密/品控认证或推送补丁消除损耗"
			top_tags.add_child(dg_b)
		var padv_o: Dictionary = MarketSim.pricing_advice(op, false)
		var pcode_o: String = String(padv_o["code"])
		var p_badge_o: Control = UiWidgets.make_badge(
			String(padv_o["tag"]),
			ThemeFactory.COL_RED_SOFT if pcode_o == "high" else (ThemeFactory.COL_GREEN_SOFT if pcode_o == "fair" else ThemeFactory.COL_PRIMARY_SOFT),
			ThemeFactory.COL_RED_DARK if pcode_o == "high" else (ThemeFactory.COL_GREEN_DARK if pcode_o == "fair" else ThemeFactory.COL_PRIMARY)
		)
		p_badge_o.tooltip_text = "当前定价为公允价的 %.0f%% · 扣渠道抽成后净毛利率 %d%%（公允建议 ¥%d）" % [float(padv_o["ratio"]) * 100.0, int(padv_o["margin_pct"]), int(padv_o["fair_price"])]
		top_tags.add_child(p_badge_o)
		var ci_op: Dictionary = OperationsSim.own_product_competitiveness(state, data, op)
		var ci_tier: String = String(ci_op.get("tier", "even"))
		var ci_bg: Color = ThemeFactory.COL_AMBER_SOFT if ci_tier == "leader" else (ThemeFactory.COL_GREEN_SOFT if ci_tier == "strong" else (ThemeFactory.COL_RED_SOFT if ci_tier == "under_pressure" else ThemeFactory.COL_SURFACE_ALT))
		var ci_fg: Color = Color("#9A4A12") if ci_tier == "leader" else (ThemeFactory.COL_GREEN_DARK if ci_tier == "strong" else (ThemeFactory.COL_RED_DARK if ci_tier == "under_pressure" else ThemeFactory.COL_TEXT_SUB))
		var ci_b: Control = UiWidgets.make_badge("%s %d" % [String(ci_op["label"]), int(ci_op["index"])], ci_bg, ci_fg)
		ci_b.tooltip_text = "综合竞争力 %d/100（产品力 %d · 性价比 %d · 品牌渠道 %d）\n%s" % [
			int(ci_op["index"]), int(ci_op["prod_idx"]), int(ci_op["value_idx"]), int(ci_op["brand_idx"]), String(ci_op["advice"])
		]
		top_tags.add_child(ci_b)
		top_tags.add_child(UiWidgets.make_badge("%s · %d分" % ["硬件自研" if is_hw_op else "软件自研", int(op["weighted_score"])], ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))

		var net_o: Dictionary = MarketSim.product_last_month_net(state, op, false)
		var net_ov: int = int(net_o["net_profit"])
		var sold_o_last: int = int(net_o["sold"])
		var stk_o_val: int = int(op["stock"])
		var stk_o_txt: String = "%d 套" % stk_o_val if sold_o_last <= 0 else "%d套(约%.1f月)" % [stk_o_val, minf(9.9, float(stk_o_val) / float(sold_o_last))]
		var krow: HBoxContainer = HBoxContainer.new()
		krow.add_theme_constant_override("separation", 8)
		vb.add_child(krow)
		krow.add_child(UiWidgets.make_kpi_tile("售价 / 成本", "¥%d / ¥%d" % [int(op["sell_price"]), int(op["unit_cost"])], ThemeFactory.COL_TEXT))
		krow.add_child(UiWidgets.make_kpi_tile("现货 / 周转", stk_o_txt, ThemeFactory.COL_PRIMARY if stk_o_val > 20 else ThemeFactory.COL_RED_DARK))
		krow.add_child(UiWidgets.make_kpi_tile("上月 %d 套净利" % sold_o_last, ("%s%s" % ["+" if net_ov >= 0 else "", ThemeFactory.fmt_compact_money(net_ov)]), ThemeFactory.COL_GREEN_DARK if net_ov >= 0 else ThemeFactory.COL_RED_DARK))

		var comp_o: Dictionary = RivalAiSim.category_competition_info(state, int(op.get("category_id", 0)), int(op.get("weighted_score", 68)), int(op.get("sell_price", 1000)))
		var top_rn: String = String(comp_o.get("top_rival_name", ""))
		var sh_o: int = int(comp_o["share_pct"])
		var riv_sh_o: int = 0 if top_rn.is_empty() else clampi(int(round(float(100 - sh_o) * 0.52)), 8, 100 - sh_o)
		vb.add_child(UiWidgets.MarketShareBar.new(sh_o, riv_sh_o, top_rn))
		var adv_o_lbl: Label = UiWidgets.make_label("竞争诊断：%s" % String(ci_op["advice"]), 11, ThemeFactory.COL_RED_DARK if ci_tier == "under_pressure" else (ThemeFactory.COL_AMBER_HOVER if ci_tier == "leader" else ThemeFactory.COL_MUTED), ci_tier == "leader" or ci_tier == "under_pressure")
		adv_o_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(adv_o_lbl)

		var brow: HFlowContainer = HFlowContainer.new()
		brow.add_theme_constant_override("h_separation", 6)
		brow.add_theme_constant_override("v_separation", 6)
		vb.add_child(brow)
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
				if fac_avail_m < own_b_q:
					b_dir_fac.disabled = true
					b_dir_fac.tooltip_text = "本月空闲工厂产能不足（需 %d / 剩 %d 台）" % [own_b_q, fac_avail_m]
					ThemeFactory.style_ghost_button(b_dir_fac, ThemeFactory.COL_MUTED, 7)
				else:
					ThemeFactory.style_accent_button(b_dir_fac, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
					UiWidgets.apply_affordability(b_dir_fac, state.cash, fac_unit_m * own_b_q)
				b_dir_fac.pressed.connect(func() -> void: on_notify.call(FactorySim.produce_own_hardware(state, oid, own_b_q)))
				brow.add_child(b_dir_fac)
				var b_go_fac: Button = Button.new()
				b_go_fac.text = "工厂→"
				ThemeFactory.style_ghost_button(b_go_fac, ThemeFactory.COL_TEAL, 7)
				b_go_fac.pressed.connect(func() -> void: on_open_panel.call("factory"))
				brow.add_child(b_go_fac)
			else:
				var b_out_fac: Button = Button.new()
				b_out_fac.text = "外协应急+%d(+20%%)" % out_b_q
				ThemeFactory.style_accent_button(b_out_fac, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
				var out_unit: int = int(OperationsSim.restock_unit_cost(state, op)["unit_cost"])
				UiWidgets.apply_affordability(b_out_fac, state.cash, out_unit * out_b_q)
				b_out_fac.pressed.connect(func() -> void: on_notify.call(OperationsSim.restock_own_product(state, oid, out_b_q)))
				brow.add_child(b_out_fac)
				var b_ext_fac: Button = Button.new()
				b_ext_fac.text = "选厂代工→"
				b_ext_fac.tooltip_text = "前往工厂中心挑选外部合作代工厂（声望解锁更低加价与更高月产能），以后再自建工厂"
				ThemeFactory.style_ghost_button(b_ext_fac, ThemeFactory.COL_TEAL, 7)
				b_ext_fac.pressed.connect(func() -> void: on_open_panel.call("factory"))
				brow.add_child(b_ext_fac)
		else:
			var b_add: Button = Button.new()
			b_add.text = "压盘补货 +%d" % own_b_q
			ThemeFactory.style_accent_button(b_add, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			UiWidgets.apply_affordability(b_add, state.cash, int(op.get("unit_cost", 100)) * own_b_q)
			b_add.pressed.connect(func() -> void: on_notify.call(OperationsSim.restock_own_product(state, oid, own_b_q)))
			brow.add_child(b_add)
		var b_up: Button = Button.new()
		b_up.text = "涨价 +5%"
		b_up.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 1.05)))))
		brow.add_child(b_up)
		var b_dn: Button = Button.new()
		b_dn.text = "降价 -5%"
		b_dn.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 0.95)))))
		brow.add_child(b_dn)
		var b_fair_o: Button = Button.new()
		b_fair_o.text = "公允价"
		b_fair_o.tooltip_text = "一键回调至黄金公允价 ¥%d（净毛利率约 %d%%，避免高溢价滞销）" % [int(padv_o["fair_price"]), int(padv_o["margin_pct"])]
		ThemeFactory.style_ghost_button(b_fair_o, ThemeFactory.COL_GREEN_DARK, 7)
		var fair_op_p: int = int(padv_o["fair_price"])
		b_fair_o.pressed.connect(func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, fair_op_p)))
		brow.add_child(b_fair_o)
		if int(op.get("stock", 0)) >= 15 and int(op.get("flash_sale_months", 0)) <= 0:
			var b_fls: Button = Button.new()
			b_fls.text = "限时清仓"
			b_fls.tooltip_text = "DOS 库存去化：售价 75 折并开启 2 个月限时清仓特卖（去化提速 +55%%，热度 +6）"
			ThemeFactory.style_ghost_button(b_fls, ThemeFactory.COL_AMBER_HOVER, 7)
			b_fls.pressed.connect(func() -> void: on_notify.call(MarketSim.start_own_flash_sale(state, oid), "cash"))
			brow.add_child(b_fls)
		if on_upgrade_product.is_valid():
			var b_upg_m: Button = Button.new()
			b_upg_m.text = "迭代V%d" % (int(op.get("version", 1)) + 1)
			b_upg_m.tooltip_text = "跳转研发中心立项下一代版本（自动继承底蕴与预填名称）"
			ThemeFactory.style_ghost_button(b_upg_m, ThemeFactory.COL_PRIMARY, 7)
			var op_upg_cap: Dictionary = op
			b_upg_m.pressed.connect(func() -> void: on_upgrade_product.call(op_upg_cap))
			brow.add_child(b_upg_m)
		if is_obs:
			var b_ret_o: Button = Button.new()
			b_ret_o.text = "下架"
			ThemeFactory.style_ghost_button(b_ret_o, ThemeFactory.COL_RED_DARK)
			b_ret_o.pressed.connect(func() -> void: on_notify.call(OperationsSim.retire_own_product(state, oid)))
			brow.add_child(b_ret_o)

		var ch_row: HFlowContainer = HFlowContainer.new()
		ch_row.add_theme_constant_override("h_separation", 6)
		ch_row.add_theme_constant_override("v_separation", 5)
		vb.add_child(ch_row)
		ch_row.add_child(UiWidgets.make_label("渠道：", 11, ThemeFactory.COL_MUTED, true))
		var cur_ch: int = clampi(int(op.get("sales_channel", 0)), 0, MarketSim.SALES_CHANNELS.size() - 1)
		for ci in range(MarketSim.SALES_CHANNELS.size()):
			var ch_d: Dictionary = MarketSim.sales_channel_info(state, ci)
			var cb_ch: Button = Button.new()
			var fee_p_ch: int = int(round(float(ch_d["fee_rate"]) * 100.0))
			var vol_p_ch: int = int(round((float(ch_d["vol_mult"]) - 1.0) * 100.0))
			cb_ch.text = "%s" % String(ch_d["name"]) if ci == 0 else "%s(-%d%%/+%d%%量)" % [String(ch_d["name"]).left(4), fee_p_ch, vol_p_ch]
			cb_ch.tooltip_text = "%s：%s" % [String(ch_d["name"]), String(ch_d["desc"])]
			cb_ch.custom_minimum_size = Vector2(0, 24)
			cb_ch.add_theme_font_size_override("font_size", 11)
			if cur_ch == ci:
				ThemeFactory.style_accent_button(cb_ch, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1), Color.WHITE, 7)
			else:
				ThemeFactory.style_ghost_button(cb_ch, ThemeFactory.COL_MUTED, 7)
			var ci_cap: int = ci
			cb_ch.pressed.connect(func() -> void: on_notify.call(MarketSim.set_own_product_channel(state, oid, ci_cap), "click"))
			ch_row.add_child(cb_ch)

		var promo_cd_m: int = state.turn_index - int(op.get("last_launch_promo_turn", -99))
		if promo_cd_m >= 12:
			var p_ev_c: int = MarketSim.launch_event_cost(state, op)
			var b_lpr: Button = Button.new()
			b_lpr.text = "发布会 %s" % ThemeFactory.fmt_compact_money(p_ev_c)
			b_lpr.tooltip_text = "举办新品发布会：热度 +30、3 月热销 +16%%、声望 +2，并现场收获 1 笔机构大单"
			b_lpr.custom_minimum_size = Vector2(0, 24)
			b_lpr.add_theme_font_size_override("font_size", 11)
			ThemeFactory.style_ghost_button(b_lpr, ThemeFactory.COL_AMBER_HOVER, 7)
			UiWidgets.apply_affordability(b_lpr, state.cash, p_ev_c)
			b_lpr.pressed.connect(func() -> void: on_notify.call(MarketSim.run_product_launch_event(state, data, oid), "unlock"))
			ch_row.add_child(b_lpr)

		var ad_row: HFlowContainer = HFlowContainer.new()
		ad_row.add_theme_constant_override("h_separation", 6)
		ad_row.add_theme_constant_override("v_separation", 5)
		vb.add_child(ad_row)
		ad_row.add_child(UiWidgets.make_label("广宣：", 11, ThemeFactory.COL_MUTED, true))
		var cur_ad: int = int(op.get("ad_tier", 0))
		var ad1_c: int = MarketSim.ad_tier_cost(state, 1)
		var ad2_c: int = MarketSim.ad_tier_cost(state, 2)
		var ad_labels: Array = [
			MarketSim.ad_tier_label(state, 0, true),
			"%s%s(+18%%)" % [MarketSim.ad_tier_label(state, 1, true), ThemeFactory.fmt_compact_money(ad1_c)],
			"%s%s(+36%%)" % [MarketSim.ad_tier_label(state, 2, true), ThemeFactory.fmt_compact_money(ad2_c)],
		]
		for ti in range(3):
			var ab: Button = Button.new()
			ab.text = String(ad_labels[ti])
			ab.custom_minimum_size = Vector2(0, 26)
			if ti > 0:
				var roi_o: Dictionary = MarketSim.estimate_ad_roi(state, op, false, ti)
				var rd_o: int = int(roi_o["net_delta"])
				ab.tooltip_text = "广宣 ROI 估算：预计月增毛利 %s − 月费 %s = %s%s" % [
					ThemeFactory.fmt_compact_money(int(roi_o["est_gain"])),
					ThemeFactory.fmt_compact_money(int(roi_o["cost"])),
					"+" if rd_o >= 0 else "",
					ThemeFactory.fmt_compact_money(rd_o),
				]
			if cur_ad == ti:
				ThemeFactory.style_accent_button(ab, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 7)
			else:
				ThemeFactory.style_ghost_button(ab, ThemeFactory.COL_MUTED, 7)
			var ti_cap: int = ti
			ab.pressed.connect(func() -> void: on_notify.call(MarketSim.set_product_ad_tier(state, "own:%d" % oid, ti_cap)))
			ad_row.add_child(ab)

	for ag in state.agencies:
		var pid: int = int(ag["pid"])
		var card2: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE)
		card2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card2)
		var vb2: VBoxContainer = VBoxContainer.new()
		vb2.add_theme_constant_override("separation", 8)
		card2.add_child(vb2)

		var top2: HBoxContainer = HBoxContainer.new()
		top2.add_theme_constant_override("separation", 10)
		vb2.add_child(top2)
		top2.add_child(UiWidgets.make_product_thumb(int(ag.get("category_id", 0)), 48, ThemeFactory.COL_PRIMARY_SOFT))
		var top2_col: VBoxContainer = VBoxContainer.new()
		top2_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top2_col.add_theme_constant_override("separation", 4)
		top2.add_child(top2_col)
		var nl2: Label = UiWidgets.make_label(String(ag["name"]), 15, ThemeFactory.COL_TEXT, true)
		nl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top2_col.add_child(nl2)
		var top2_tags: HFlowContainer = HFlowContainer.new()
		top2_tags.add_theme_constant_override("h_separation", 5)
		top2_tags.add_theme_constant_override("v_separation", 4)
		top2_col.add_child(top2_tags)
		var ml: int = int(ag["months_left"])
		var is_ret_ag: bool = bool(ag.get("retired", false)) or state.turn_index >= int((data.catalog_by_pid.get(pid, {}) as Dictionary).get("retire_month", 9999))
		var is_excl_ag: bool = bool(ag.get("exclusive", false))
		var ag_fls_mo: int = int(ag.get("flash_sale_months", 0))
		if int(ag["stock"]) <= 0:
			top2_tags.add_child(UiWidgets.make_badge("断货停售", ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		if ag_fls_mo > 0:
			top2_tags.add_child(UiWidgets.make_badge("限时促销剩%d月" % ag_fls_mo, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK))
		if is_excl_ag:
			var ex_b: Control = UiWidgets.make_badge("★ 区域独家总代", ThemeFactory.COL_AMBER_SOFT, Color("#9A4A12"))
			ex_b.tooltip_text = "已锁区域独家代理权：进货返点额外 -5%% · 销量 +16%% · 免疫友商低价压制 · 大单派发翻倍"
			top2_tags.add_child(ex_b)
		if is_ret_ag:
			top2_tags.add_child(UiWidgets.make_badge("已停产 · 剩%d月清仓" % ml, Color("#F3E6D0"), Color("#8A5A2B")))
		else:
			var t_ag: Dictionary = MarketSim.agency_tier_info(ag)
			var t_lv: int = int(t_ag.get("tier", 1))
			var t_disc_p: int = int(round((float(t_ag.get("restock_disc", 0.0)) + (0.05 if is_excl_ag else 0.0)) * 100.0))
			var t_badge: Control = UiWidgets.make_badge(
				"%s%s" % [String(t_ag["label"]), (" -%d%%" % t_disc_p) if t_disc_p > 0 else ""],
				ThemeFactory.COL_AMBER_SOFT if t_lv >= 3 else (ThemeFactory.COL_GREEN_SOFT if t_lv == 2 else ThemeFactory.COL_SURFACE_ALT),
				ThemeFactory.COL_AMBER_HOVER if t_lv >= 3 else (ThemeFactory.COL_GREEN_DARK if t_lv == 2 else ThemeFactory.COL_TEXT_SUB)
			)
			var nxt_u: int = int(t_ag.get("next_units", 0))
			t_badge.tooltip_text = "累计出货 %d 台%s（综合进货返点 -%d%% · 销量信任 +%d%% · 续约 -%d%%）" % [
				int(t_ag.get("sold", 0)),
				(" · 再售 %d 台晋级" % maxi(0, nxt_u - int(t_ag.get("sold", 0)))) if nxt_u > 0 else " · 已达最高区域总代",
				t_disc_p,
				int(round(float(t_ag.get("sales_bonus", 0.0)) * 100.0)),
				int(round(float(t_ag.get("renew_disc", 0.0)) * 100.0)),
			]
			top2_tags.add_child(t_badge)
			var aw_a_val: int = int(round(float(ag.get("awareness", 45.0))))
			var aw_badge_a: Control = UiWidgets.make_badge("热度 %d" % aw_a_val, ThemeFactory.COL_AMBER_SOFT if aw_a_val >= 70 else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_AMBER_HOVER if aw_a_val >= 70 else ThemeFactory.COL_TEXT_SUB)
			aw_badge_a.tooltip_text = "代理商品市场热度（0–100）：广告与展销会可提升热度（当前系数 %.2f×）" % MarketSim.awareness_multiplier(float(aw_a_val))
			top2_tags.add_child(aw_badge_a)
			var padv_a: Dictionary = MarketSim.pricing_advice(ag, true)
			if String(padv_a["code"]) != "fair":
				var pa_b: Control = UiWidgets.make_badge(
					String(padv_a["tag"]),
					ThemeFactory.COL_RED_SOFT if String(padv_a["code"]) == "high" else ThemeFactory.COL_PRIMARY_SOFT,
					ThemeFactory.COL_RED_DARK if String(padv_a["code"]) == "high" else ThemeFactory.COL_PRIMARY
				)
				pa_b.tooltip_text = "当前定价为建议零售价的 %.0f%% · 毛利率 %d%%（建议价 ¥%d）" % [float(padv_a["ratio"]) * 100.0, int(padv_a["margin_pct"]), int(padv_a["fair_price"])]
				top2_tags.add_child(pa_b)
			top2_tags.add_child(UiWidgets.make_badge("剩%d月" % ml, ThemeFactory.COL_AMBER_SOFT if ml <= 3 else ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_AMBER_HOVER if ml <= 3 else ThemeFactory.COL_PRIMARY))

		var net_a: Dictionary = MarketSim.product_last_month_net(state, ag, true)
		var net_av: int = int(net_a["net_profit"])
		var sold_a_last: int = int(net_a["sold"])
		var stk_a_val: int = int(ag["stock"])
		var stk_a_txt: String = "%d 台" % stk_a_val if sold_a_last <= 0 else "%d台(约%.1f月)" % [stk_a_val, minf(9.9, float(stk_a_val) / float(sold_a_last))]
		var krow2: HBoxContainer = HBoxContainer.new()
		krow2.add_theme_constant_override("separation", 8)
		vb2.add_child(krow2)
		krow2.add_child(UiWidgets.make_kpi_tile("售价 / 进价", "¥%d / ¥%d" % [int(ag["sell_price"]), int(ag["cost_price"])], ThemeFactory.COL_TEXT))
		krow2.add_child(UiWidgets.make_kpi_tile("现货 / 周转", stk_a_txt, ThemeFactory.COL_PRIMARY if stk_a_val > 20 else ThemeFactory.COL_RED_DARK))
		krow2.add_child(UiWidgets.make_kpi_tile("上月 %d 台净利" % sold_a_last, ("%s%s" % ["+" if net_av >= 0 else "", ThemeFactory.fmt_compact_money(net_av)]), ThemeFactory.COL_GREEN_DARK if net_av >= 0 else ThemeFactory.COL_RED_DARK))

		var comp_a: Dictionary = RivalAiSim.category_competition_info(state, int(ag.get("category_id", 0)), int(ag.get("quality", 50)) + 22, int(ag.get("sell_price", 600)))
		var top_rna: String = String(comp_a.get("top_rival_name", ""))
		var sh_a: int = int(comp_a["share_pct"])
		var riv_sh_a: int = 0 if top_rna.is_empty() else clampi(int(round(float(100 - sh_a) * 0.52)), 8, 100 - sh_a)
		vb2.add_child(UiWidgets.MarketShareBar.new(sh_a, riv_sh_a, top_rna))

		var brow2: HFlowContainer = HFlowContainer.new()
		brow2.add_theme_constant_override("h_separation", 6)
		brow2.add_theme_constant_override("v_separation", 6)
		vb2.add_child(brow2)
		if is_ret_ag:
			var b_clr: Button = Button.new()
			b_clr.text = "厂商已停产 · 售完自动清仓（剩 %d 台）" % int(ag["stock"])
			b_clr.disabled = true
			b_clr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_clr.add_theme_stylebox_override("disabled", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER, 9, 1, 10, 6))
			b_clr.add_theme_color_override("font_disabled_color", ThemeFactory.COL_AMBER_HOVER)
			brow2.add_child(b_clr)
			var b_liq_r: Button = Button.new()
			b_liq_r.text = "65折一键清仓"
			ThemeFactory.style_ghost_button(b_liq_r, ThemeFactory.COL_RED_DARK, 8)
			b_liq_r.pressed.connect(func() -> void: on_notify.call(MarketSim.clearance_liquidate_agency(state, pid), "cash"))
			brow2.add_child(b_liq_r)
		else:
			var cp_ag: int = int(ag["cost_price"])
			var bp_a: Dictionary = MarketSim.restock_batch_profile(state)
			var q_sm: int = int(bp_a["ag_small"])
			var q_lg: int = int(bp_a["ag_large"])
			var perk_ag_d: float = float(EstateSim.protagonist_perk_info(state.protagonist_id).get("agency_restock_disc", 0.0))
			var tier_ag_inf: Dictionary = MarketSim.agency_tier_info(ag)
			var tier_ag_d: float = float(tier_ag_inf.get("restock_disc", 0.0)) + (0.05 if is_excl_ag else 0.0)
			var cost_sm: int = int(round(float(cp_ag * q_sm) * 0.94 * (1.0 - perk_ag_d) * (1.0 - tier_ag_d)))
			var b50: Button = Button.new()
			b50.text = "+%d台(94折)" % q_sm
			b50.tooltip_text = "补货 %d 台实付 %s（含批量及渠道返点）" % [q_sm, ThemeFactory.fmt_compact_money(cost_sm)]
			ThemeFactory.style_accent_button(b50, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			UiWidgets.apply_affordability(b50, state.cash, cost_sm)
			b50.pressed.connect(func() -> void: on_notify.call(MarketSim.restock_agency(state, pid, q_sm)))
			brow2.add_child(b50)
			var cost_lg: int = int(round(float(cp_ag * q_lg) * 0.88 * (1.0 - perk_ag_d) * (1.0 - tier_ag_d)))
			var b100: Button = Button.new()
			b100.text = "+%d台(88折)" % q_lg
			b100.tooltip_text = "补货 %d 台实付 %s（含批量及渠道返点）" % [q_lg, ThemeFactory.fmt_compact_money(cost_lg)]
			UiWidgets.apply_affordability(b100, state.cash, cost_lg)
			b100.pressed.connect(func() -> void: on_notify.call(MarketSim.restock_agency(state, pid, q_lg)))
			brow2.add_child(b100)
			if ml <= 4:
				var br: Button = Button.new()
				br.text = "续约"
				ThemeFactory.style_accent_button(br, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
				var base_p: Dictionary = {"sign_fee": int(ag.get("sign_fee", 4000))} if bool(ag.get("is_rival_agency", false)) else data.catalog_by_pid.get(pid, {})
				var renew_fee: int = MarketSim.agency_renew_fee(base_p, ag, state)
				UiWidgets.apply_affordability(br, state.cash, renew_fee)
				br.pressed.connect(func() -> void: on_notify.call(MarketSim.renew_agency(state, data, pid)))
				brow2.add_child(br)
			var b_ag_up: Button = Button.new()
			b_ag_up.text = "+5%"
			b_ag_up.tooltip_text = "提价 +5%（超公允价 >10% 后客流将明显回落）"
			ThemeFactory.style_ghost_button(b_ag_up, ThemeFactory.COL_TEXT_SUB, 7)
			b_ag_up.pressed.connect(func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, int(round(float(ag["sell_price"]) * 1.05)))))
			brow2.add_child(b_ag_up)
			var b_ag_dn: Button = Button.new()
			b_ag_dn.text = "-5%"
			b_ag_dn.tooltip_text = "降价 -5%（薄利冲量，提高市占与去化速度）"
			ThemeFactory.style_ghost_button(b_ag_dn, ThemeFactory.COL_TEXT_SUB, 7)
			b_ag_dn.pressed.connect(func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, int(round(float(ag["sell_price"]) * 0.95)))))
			brow2.add_child(b_ag_dn)
			var padv_a_btn: Dictionary = MarketSim.pricing_advice(ag, true)
			var b_ag_fair: Button = Button.new()
			b_ag_fair.text = "公允价"
			b_ag_fair.tooltip_text = "一键回调至公允零售价 ¥%d（毛利率 %d%%）" % [int(padv_a_btn["fair_price"]), int(padv_a_btn["margin_pct"])]
			ThemeFactory.style_ghost_button(b_ag_fair, ThemeFactory.COL_GREEN_DARK, 7)
			var fair_ag_p: int = int(padv_a_btn["fair_price"])
			b_ag_fair.pressed.connect(func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, fair_ag_p)))
			brow2.add_child(b_ag_fair)
			if int(ag.get("stock", 0)) >= 15 and ag_fls_mo <= 0:
				var b_ag_fls: Button = Button.new()
				b_ag_fls.text = "限时促销"
				b_ag_fls.tooltip_text = "售价 78 折开启 2 个月冲量促销（去化提速 +45%%，热度 +5）"
				ThemeFactory.style_ghost_button(b_ag_fls, ThemeFactory.COL_AMBER_HOVER, 7)
				b_ag_fls.pressed.connect(func() -> void: on_notify.call(MarketSim.start_agency_flash_sale(state, pid), "cash"))
				brow2.add_child(b_ag_fls)
			if not is_excl_ag and int(tier_ag_inf.get("tier", 1)) >= 2:
				var ex_cost: int = MarketSim.agency_exclusive_cost(state, ag)
				var b_excl: Button = Button.new()
				b_excl.text = "签区域独家(%s)" % ThemeFactory.fmt_compact_money(ex_cost)
				b_excl.tooltip_text = "核心/区域总代专属特权：支付一次性保证金锁定区域独家权，进货返点再减 -5%%、销量 +16%%、免疫友商低价压制、大单派发翻倍"
				ThemeFactory.style_accent_button(b_excl, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 7)
				UiWidgets.apply_affordability(b_excl, state.cash, ex_cost)
				b_excl.pressed.connect(func() -> void: on_notify.call(MarketSim.upgrade_agency_exclusive(state, pid), "unlock"))
				brow2.add_child(b_excl)
			var ag_stock: int = maxi(0, int(ag.get("stock", 0)))
			var est_salvage: int = ag_stock * maxi(1, int(round(float(cp_ag) * 0.65)))
			var b_liq: Button = Button.new()
			b_liq.text = "下架腾位" if ag_stock <= 0 else ("65折清仓" if ml <= 3 else "清仓腾位")
			b_liq.tooltip_text = "库存已清空，点击立即移出货架并腾出 1 个代理柜位" if ag_stock <= 0 else "提前结束本轮代理：按进价 65%% 变现剩余 %d 台库存（约 %s）并立刻腾出 1 个代理柜位" % [ag_stock, ThemeFactory.fmt_compact_money(est_salvage)]
			ThemeFactory.style_ghost_button(b_liq, ThemeFactory.COL_RED_DARK, 8)
			b_liq.pressed.connect(func() -> void: on_notify.call(MarketSim.clearance_liquidate_agency(state, pid), "cash"))
			brow2.add_child(b_liq)

		var ad_row2: HFlowContainer = HFlowContainer.new()
		ad_row2.add_theme_constant_override("h_separation", 6)
		ad_row2.add_theme_constant_override("v_separation", 5)
		vb2.add_child(ad_row2)
		ad_row2.add_child(UiWidgets.make_label("广宣：", 11, ThemeFactory.COL_MUTED, true))
		var cur_ad2: int = int(ag.get("ad_tier", 0))
		var ad1_c2: int = MarketSim.ad_tier_cost(state, 1)
		var ad2_c2: int = MarketSim.ad_tier_cost(state, 2)
		var ad_labels2: Array = [
			MarketSim.ad_tier_label(state, 0, true),
			"%s%s(+18%%)" % [MarketSim.ad_tier_label(state, 1, true), ThemeFactory.fmt_compact_money(ad1_c2)],
			"%s%s(+36%%)" % [MarketSim.ad_tier_label(state, 2, true), ThemeFactory.fmt_compact_money(ad2_c2)],
		]
		for ti2 in range(3):
			var ab2: Button = Button.new()
			ab2.text = String(ad_labels2[ti2])
			ab2.custom_minimum_size = Vector2(0, 26)
			if ti2 > 0:
				var roi_a: Dictionary = MarketSim.estimate_ad_roi(state, ag, true, ti2)
				var rd_a: int = int(roi_a["net_delta"])
				ab2.tooltip_text = "广宣 ROI 估算：预计月增毛利 %s − 月费 %s = %s%s" % [
					ThemeFactory.fmt_compact_money(int(roi_a["est_gain"])),
					ThemeFactory.fmt_compact_money(int(roi_a["cost"])),
					"+" if rd_a >= 0 else "",
					ThemeFactory.fmt_compact_money(rd_a),
				]
			if cur_ad2 == ti2:
				ThemeFactory.style_accent_button(ab2, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 7)
			else:
				ThemeFactory.style_ghost_button(ab2, ThemeFactory.COL_MUTED, 7)
			var ti2_cap: int = ti2
			ab2.pressed.connect(func() -> void: on_notify.call(MarketSim.set_product_ad_tier(state, "ag:%d" % pid, ti2_cap)))
			ad_row2.add_child(ab2)


static func _render_orders_tab(body: VBoxContainer, state: GameState, data: DataLoader, on_notify: Callable) -> void:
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
		ThemeFactory.style_accent_button(b_all_od, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN, Color.WHITE, 8)
		b_all_od.pressed.connect(func() -> void: on_notify.call(MarketSim.fulfill_all_ready_orders(state), "cash"))
		ohb.add_child(b_all_od)
	for od in state.pending_orders:
		var oid: int = int(od["id"])
		var is_t: bool = String(od["kind"]) == "tender"
		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if is_t else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_AMBER_SOFT if is_t else ThemeFactory.COL_SURFACE)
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
		th.add_child(UiWidgets.make_badge("重点招标" if is_t else "机构大单", ThemeFactory.COL_AMBER if is_t else ThemeFactory.COL_PRIMARY, Color.WHITE))
		var od_title: Label = UiWidgets.make_label("%s · 采购【%s】" % [String(od["client_name"]), String(od["product_name"])], 15, ThemeFactory.COL_TEXT, true)
		od_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		od_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		th.add_child(od_title)
		var tot: int = int(od["qty"]) * int(od["unit_price"])
		var pv: Dictionary = MarketSim.order_fulfill_preview(state, od)
		var deficit: int = int(pv.get("deficit", 0))
		var rcost: int = int(pv.get("restock_cost", 0))
		var stock_info: String = "现货充足 (%d/%d)" % [int(pv.get("stock", 0)), int(od["qty"])] if deficit == 0 else "缺口 %d 台（紧急补货成本 %s）" % [deficit, ThemeFactory.fmt_compact_money(rcost)]
		var od_sub: Label = UiWidgets.make_label("需求 %d 台 · 单价 ¥%d · 总回款 %s · %s · 剩 %d 月" % [int(od["qty"]), int(od["unit_price"]), ThemeFactory.fmt_money(tot), stock_info, int(od["expires_in"])], 12, ThemeFactory.COL_TEXT_SUB)
		od_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(od_sub)

		var btn_col: VBoxContainer = VBoxContainer.new()
		btn_col.add_theme_constant_override("separation", 6)
		btn_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(btn_col)
		var b_go: Button = Button.new()
		if deficit <= 0:
			b_go.text = "稳妥交付 %s" % ThemeFactory.fmt_compact_money(tot) if is_t else "立即交付回款 %s" % ThemeFactory.fmt_compact_money(tot)
			ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			b_go.pressed.connect(func() -> void: on_notify.call(MarketSim.fulfill_order(state, oid), "cash"))
		else:
			var is_ret_blk: bool = bool(pv.get("retired_block", false))
			b_go.text = "产品已停产无法补货" if is_ret_blk else "补齐%d并交付 (净赚%s)" % [deficit, ThemeFactory.fmt_compact_money(int(pv.get("net_gain", 0)))]
			ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			UiWidgets.apply_affordability(b_go, state.cash, rcost, is_ret_blk)
			b_go.pressed.connect(func() -> void: on_notify.call(MarketSim.restock_and_fulfill_order(state, oid), "cash"))
		b_go.custom_minimum_size = Vector2(204, 38)
		btn_col.add_child(b_go)
		if is_t:
			var bpv: Dictionary = MarketSim.tender_bid_preview(state, data, od)
			var b_bid: Button = Button.new()
			b_bid.custom_minimum_size = Vector2(204, 30)
			b_bid.add_theme_font_size_override("font_size", 11)
			if deficit <= 0:
				b_bid.text = "加价+12%%冲标 (胜率%d%% · +%s)" % [int(bpv["win_pct"]), ThemeFactory.fmt_compact_money(int(bpv["extra_rev"]))]
				b_bid.tooltip_text = "凭借产品竞争力(%d)、声望与销售团队实力尝试加价 +12%% 报价（成交回款 %s · 额外声望+1；若流标则订单取消）" % [int(bpv["comp_score"]), ThemeFactory.fmt_compact_money(int(bpv["bid_total"]))]
				ThemeFactory.style_accent_button(b_bid, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 7)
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
	var upc: Dictionary = MarketSim.next_upcoming_product(state, data)
	var upc_str: String = " · 下款新品预告：%d年%02d月【%s】" % [int(upc["year"]), int(upc["month"]), String(upc["name"])] if not upc.is_empty() else " · 已解锁全部 43 年时代货架"
	var upc_lbl: Label = UiWidgets.make_label("%s 当季开放 %d 款在售代理（按年份陆续释放，到达淘汰期自动停产下架）%s" % [state.date_string(), avail.size(), upc_str], 12, ThemeFactory.COL_MUTED, true)
	upc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(upc_lbl)

	var max_ag: int = EstateSim.max_agency_slots(state)
	var slots_full: bool = state.agencies.size() >= max_ag
	if slots_full:
		var full_bar: PanelContainer = PanelContainer.new()
		full_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER, 9, 1, 12, 7))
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
			ThemeFactory.style_role_button(b_exp_slot, "gold", 8)
			UiWidgets.apply_affordability(b_exp_slot, state.cash, fc_next)
			b_exp_slot.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_office_facility(state, "sales"), "unlock"))
		else:
			var up_site: Dictionary = {}
			for os_it in state.owned_sites:
				var os_r: String = String(os_it.get("role", ""))
				if (os_r == "store" or os_r == "hq") and String(os_it.get("mode", "")) != "land_only" and int(os_it.get("level", 1)) < 5:
					if up_site.is_empty() or (os_r == "store" and String(up_site.get("role", "")) != "store"):
						up_site = os_it
			if not up_site.is_empty():
				var up_id: int = int(up_site.get("landmark_id", -1))
				var up_lv: int = int(up_site.get("level", 1))
				var up_c: int = EstateSim.current_upgrade_cost(state, up_lv)
				var add_n: int = 2 if String(up_site.get("role", "")) == "store" else 1
				var r_nm: String = "卖场" if String(up_site.get("role", "")) == "store" else "总部"
				b_exp_slot.text = "扩建%s +%d柜位 (%s)" % [r_nm, add_n, ThemeFactory.fmt_compact_money(up_c)]
				ThemeFactory.style_role_button(b_exp_slot, "gold", 8)
				UiWidgets.apply_affordability(b_exp_slot, state.cash, up_c)
				b_exp_slot.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_site(state, up_id), "unlock"))
			else:
				b_exp_slot.text = "去地图新开卖场 +2柜位 →"
				ThemeFactory.style_role_button(b_exp_slot, "navy", 8)
				b_exp_slot.pressed.connect(func() -> void: on_goto_map.call("store"))
		fhb.add_child(b_exp_slot)
		var b_free: Button = Button.new()
		b_free.text = "去货架清仓腾位 →"
		b_free.custom_minimum_size = Vector2(132, 28)
		ThemeFactory.style_role_button(b_free, "secondary", 8)
		b_free.pressed.connect(func() -> void: on_tab.call(0))
		fhb.add_child(b_free)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	# 完整渲染全部在售商品（不再按 24 款硬截断，确保页签计数与可见卡片 100% 一致）
	for p in avail:
		var pid: int = int(p["pid"])
		var signed: bool = bool(p["is_signed"])
		var cat: Dictionary = data.categories_by_id.get(int(p["category_id"]), {})
		var st_arr: Array = p.get("stats", [20, 20, 20])
		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if signed else ThemeFactory.COL_BORDER, ThemeFactory.COL_GREEN_SOFT if signed else ThemeFactory.COL_SURFACE)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var outer_h: HBoxContainer = HBoxContainer.new()
		outer_h.add_theme_constant_override("separation", 12)
		card.add_child(outer_h)
		outer_h.add_child(UiWidgets.make_product_thumb(int(p["category_id"]), 62, ThemeFactory.COL_SURFACE_ALT))

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		outer_h.add_child(vb)

		var nl: Label = UiWidgets.make_label(String(p["name"]), 15, ThemeFactory.COL_TEXT, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(nl)
		var top: HFlowContainer = HFlowContainer.new()
		top.add_theme_constant_override("h_separation", 5)
		top.add_theme_constant_override("v_separation", 4)
		vb.add_child(top)
		var ttag: Dictionary = MarketSim.catalog_trend_tag(state, data, p)
		var tcode: String = String(ttag.get("code", "steady"))
		var tcol: Color = Color(String(ttag.get("color", "#4C7A67")))
		if tcode != "steady":
			top.add_child(UiWidgets.make_badge(String(ttag.get("label", "")), tcol.lightened(0.84), tcol.darkened(0.12)))
		var short_cat: String = "磁盘存储" if int(p["category_id"]) == 8 else String(cat.get("name", "科技")).split("/")[0].split("(")[0]
		var rw_b: Dictionary = MarketSim.catalog_realworld_brief(p, cat)
		top.add_child(UiWidgets.make_badge(String(rw_b["channel_tag"]), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		top.add_child(UiWidgets.make_badge(short_cat, ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		var v_loy: Dictionary = MarketSim.vendor_loyalty_info(state, String(p.get("vendor", "")))
		if int(v_loy.get("tier", 0)) >= 1:
			top.add_child(UiWidgets.make_badge(String(v_loy["label"]), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))

		var rel_yr: int = int(p.get("release_year", 1984 + int(p.get("release_month", 0)) / 12))
		var m_ret: int = int(p.get("months_to_retire", maxi(1, int(p.get("retire_month", 48)) - state.turn_index)))
		var ret_txt: String = "即将淘汰 · 剩%d月" % m_ret if m_ret <= 6 else ("剩%d年%d月退市" % [m_ret / 12, m_ret % 12] if m_ret >= 12 else "剩%d月退市" % m_ret)
		var meta_h: HFlowContainer = HFlowContainer.new()
		meta_h.add_theme_constant_override("h_separation", 5)
		meta_h.add_theme_constant_override("v_separation", 4)
		vb.add_child(meta_h)
		var ml_cat: Label = UiWidgets.make_label("%s · %d年 · %s" % [String(p["vendor"]), rel_yr, ret_txt], 11, ThemeFactory.COL_RED_DARK if m_ret <= 6 else ThemeFactory.COL_MUTED, m_ret <= 6)
		meta_h.add_child(ml_cat)
		meta_h.add_child(UiWidgets.make_badge("观%d" % int(st_arr[0]), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		meta_h.add_child(UiWidgets.make_badge("能%d" % int(st_arr[1]), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		meta_h.add_child(UiWidgets.make_badge("质%d" % int(st_arr[2]), Color("#F3E8FF"), ThemeFactory.COL_PURPLE))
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
		price_col.add_theme_constant_override("separation", 2)
		bot.add_child(price_col)
		var p_top: HBoxContainer = HBoxContainer.new()
		p_top.add_theme_constant_override("separation", 6)
		price_col.add_child(p_top)
		p_top.add_child(UiWidgets.make_label("进 ¥%d → 售 ¥%d" % [c_pr, r_pr], 12, ThemeFactory.COL_TEXT, true))
		p_top.add_child(UiWidgets.make_badge("毛利 +%s/台" % ThemeFactory.fmt_compact_money(margin_u), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		var sign_fee: int = MarketSim.effective_sign_fee(state, p)
		var init_qty: int = int(MarketSim.restock_batch_profile(state)["ag_init"])
		var need_cash: int = sign_fee + c_pr * init_qty
		var fee_lbl: Label = UiWidgets.make_label("签约费 %s · 含首进共需 %s" % [ThemeFactory.fmt_compact_money(sign_fee), ThemeFactory.fmt_compact_money(need_cash)], 11, ThemeFactory.COL_RED_DARK if (not signed and state.cash < need_cash) else ThemeFactory.COL_MUTED)
		fee_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		price_col.add_child(fee_lbl)
		var btn: Button = Button.new()
		if signed:
			btn.text = "已代理"
			btn.disabled = true
		elif slots_full:
			btn.text = "柜位已满(%d/%d)" % [state.agencies.size(), max_ag]
			btn.disabled = true
			btn.tooltip_text = "当前代理柜位已满：请先去【我的在售货架】清仓腾位，或升级销售展厅设施 / 扩建专卖卖场"
			ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_AMBER_HOVER, 8)
		else:
			btn.text = "现金不足(需%s)" % ThemeFactory.fmt_compact_money(need_cash) if state.cash < need_cash else "签约+首进%d台" % init_qty
			ThemeFactory.style_accent_button(btn, Color("#0F766E"), Color("#0D9488"))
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
	body.add_child(UiWidgets.make_section_header(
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

		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if is_signed else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_GREEN_SOFT if is_signed else ThemeFactory.COL_SURFACE)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var outer: HBoxContainer = HBoxContainer.new()
		outer.add_theme_constant_override("separation", 10)
		card.add_child(outer)
		outer.add_child(UiWidgets.make_product_thumb(int(rp.get("category_id", 0)), 58, ThemeFactory.COL_SURFACE_ALT))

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
			ThemeFactory.style_ghost_button(b_ag, ThemeFactory.COL_GREEN_DARK, 8)
			b_ag.pressed.connect(func() -> void: on_tab.call(0))
		elif blocked_hostile:
			b_ag.text = "敌对拒签 · 去外交"
			ThemeFactory.style_ghost_button(b_ag, ThemeFactory.COL_RED_DARK, 8)
			b_ag.pressed.connect(func() -> void: on_open_panel.call("rival_interact", rid))
		elif slots_full:
			b_ag.text = "柜位已满(%d/%d)" % [state.agencies.size(), max_ag]
			b_ag.disabled = true
			ThemeFactory.style_ghost_button(b_ag, ThemeFactory.COL_AMBER_HOVER, 8)
		else:
			b_ag.text = "代理+首进%d台 (%s)" % [init_qty, ThemeFactory.fmt_compact_money(ag_total)]
			ThemeFactory.style_accent_button(b_ag, Color("#0F766E"), Color("#0D9488"), Color.WHITE, 8)
			UiWidgets.apply_affordability(b_ag, state.cash, ag_total)
			var rpid_cap1: int = rpid
			b_ag.pressed.connect(func() -> void: on_notify.call(MarketSim.sign_rival_product_agency(state, data, rpid_cap1), "cash"))
		act_flow.add_child(b_ag)

		var b_buy: Button = Button.new()
		b_buy.text = "收购版权 (%s)" % ThemeFactory.fmt_compact_money(buyout_p)
		b_buy.tooltip_text = "买断该产品全部版权并转入我方自研产品线（获 45 套库存，可自主定价/量产/发补丁/研发 V2）"
		b_buy.custom_minimum_size = Vector2(0, 30)
		ThemeFactory.style_accent_button(b_buy, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 8)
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
			ThemeFactory.style_accent_button(pb, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1), Color.WHITE, 7)
		else:
			ThemeFactory.style_ghost_button(pb, ThemeFactory.COL_TEXT_SUB, 7)
		var pi_cap: int = pi
		pb.pressed.connect(func() -> void: on_notify.call(MarketSim.set_distributor_policy(state, pi_cap), "click"))
		pol_flow.add_child(pb)
	var pol_desc_l: Label = UiWidgets.make_label("当前生效：%s" % String(pol["desc"]), 11, ThemeFactory.COL_TEAL, true)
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
		ThemeFactory.style_accent_button(b_rd, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
		b_rd.pressed.connect(func() -> void: on_open_panel.call("research", 0))
		ev_o.add_child(b_rd)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	for raw_it in avail:
		var it: Dictionary = raw_it as Dictionary
		var did: String = String(it["id"])
		var is_signed: bool = bool(it["signed"])
		var rec: Dictionary = it.get("record", {}) as Dictionary
		var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if is_signed else ThemeFactory.COL_BORDER, ThemeFactory.COL_GREEN_SOFT if is_signed else ThemeFactory.COL_SURFACE)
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
			tags.add_child(UiWidgets.make_badge("偏好软件 +20%", ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))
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
			ThemeFactory.style_accent_button(b_rec, Color("#0F766E"), Color("#0D9488"), Color.WHITE, 8)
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
