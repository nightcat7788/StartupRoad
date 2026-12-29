class_name MarketShelfConsole
extends RefCounted

# 卖场子视图：我的在售货架经营脉搏条 + 左栏「批量操作 ▾」菜单 + 下架仓库流水（Design System V2.8 零裸色值，字号 >= 12）

const ROW_H: float = 28.0


static func _kpi_cell(label_s: String, value_s: String, col: Color) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	var l: Label = UiWidgets.make_label(label_s, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(l)
	var v: Label = UiWidgets.make_label(value_s, ThemeFactory.FONT_BODY, col, true)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(v)
	return hb


static func _cur_auto_mode(state: GameState) -> int:
	var cur_mode: int = state.auto_ops_mode
	if cur_mode == 0 and state.auto_restock_enabled:
		cur_mode = 1
	if cur_mode == 0 and state.active_autopilot_count() > 0:
		return -1  # 独立开关仍在工作，不高亮全手动。
	return cur_mode


static func _mode_name(mode_id: int) -> String:
	match mode_id:
		-1:
			return "自选"
		1:
			return "自动补货"
		2:
			return "供销托管"
		3:
			return "全托管"
		_:
			return "手动"


# 1 行精简经营三联条：货架总货值 / 上月销售毛利 / 综合毛利率 + 当前托管状态与例外轻提示 + 在售/仓库切换
static func render_kpi_strip(
	body: VBoxContainer,
	state: GameState,
	_data: DataLoader,
	on_notify: Callable,
	excs: Array = [],
	on_tab: Callable = Callable()
) -> void:
	var tot_stock: int = 0
	var tot_ad_cost: int = MarketSim.total_monthly_ad_spend(state)
	var tot_rev_all: int = 0
	for op_s in state.own_products:
		tot_stock += int((op_s as Dictionary).get("stock", 0))
		tot_rev_all += int((op_s as Dictionary).get("total_revenue", 0))
	for ag_s in state.agencies:
		tot_stock += int((ag_s as Dictionary).get("stock", 0))
		tot_rev_all += int((ag_s as Dictionary).get("total_revenue", 0))

	var gross_profit: int = 0
	var sales_revenue: int = 0
	for op_kpi in state.own_products:
		var op_d: Dictionary = op_kpi as Dictionary
		var net_kpi: Dictionary = MarketSim.product_last_month_net(state, op_d, false)
		gross_profit += int(net_kpi.get("gross_profit", 0))
		sales_revenue += int(net_kpi.get("sold", 0)) * (int(op_d.get("unit_cost", 0)) + int(net_kpi.get("unit_margin", 0)))
	for ag_kpi in state.agencies:
		var ag_d: Dictionary = ag_kpi as Dictionary
		var net_ag_kpi: Dictionary = MarketSim.product_last_month_net(state, ag_d, true)
		gross_profit += int(net_ag_kpi.get("gross_profit", 0))
		sales_revenue += int(net_ag_kpi.get("sold", 0)) * (int(ag_d.get("cost_price", 0)) + int(net_ag_kpi.get("unit_margin", 0)))
	var margin_pct: int = int(round(float(gross_profit) / float(maxi(1, sales_revenue)) * 100.0)) if sales_revenue > 0 else 0

	var strip: PanelContainer = PanelContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	strip.tooltip_text = "货架总货值：在售自研与代理现货的库存成本合计\n上月销售毛利：自研与代理上月售出的毛利（与单品「月毛利」同口径）\n综合毛利率：上月毛利 ÷ 上月销售额\n总现货 %d · 累计营收 %s · 月广宣 %s" % [
		tot_stock, ThemeFactory.fmt_compact_money(tot_rev_all), ThemeFactory.fmt_compact_money(tot_ad_cost)
	]
	strip.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 10, 5))
	body.add_child(strip)

	# 大额货值、托管例外与仓库页签同时出现时按容器可用宽度换行。
	var khb := HFlowContainer.new()
	khb.add_theme_constant_override("h_separation", 10)
	khb.add_theme_constant_override("v_separation", 5)
	strip.add_child(khb)

	khb.add_child(_kpi_cell("货架总货值", ThemeFactory.fmt_compact_money(state.total_inventory_cost()), ThemeFactory.COL_TEXT))
	khb.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_CARD_BORDER, 16))
	khb.add_child(_kpi_cell("上月销售毛利", ("+" if gross_profit >= 0 else "") + ThemeFactory.fmt_compact_money(gross_profit), ThemeFactory.COL_GREEN_DARK if gross_profit >= 0 else ThemeFactory.COL_RED_DARK))
	khb.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_CARD_BORDER, 16))
	khb.add_child(_kpi_cell("综合毛利率", "%d%%" % margin_pct, ThemeFactory.COL_GREEN_DARK if margin_pct >= 20 else ThemeFactory.COL_AMBER_HOVER))

	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	khb.add_child(sp)

	var cur_mode: int = _cur_auto_mode(state)
	var cov_m: Dictionary = MarketSim.auto_ops_coverage(state)
	var cap_m: int = int(cov_m.get("cap", 3))
	var tot_m: int = int(cov_m.get("total_active", 0))
	var ov_m: int = int(cov_m.get("overflow", 0))
	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	if vp_w >= UiWidgets.MASTER_DETAIL_NARROW_BP:
		var mode_bg: Color = ThemeFactory.COL_SURFACE_ALT if cur_mode == 0 else (ThemeFactory.COL_AGENCY_SOFT if cur_mode == 3 else ThemeFactory.COL_GREEN_SOFT)
		var mode_fg: Color = ThemeFactory.COL_TEXT_SUB if cur_mode == 0 else (ThemeFactory.COL_AGENCY_DARK if cur_mode == 3 else ThemeFactory.COL_GREEN_DARK)
		var mode_txt: String = "托管·%s (%d/%d)" % [_mode_name(cur_mode), mini(tot_m, cap_m), cap_m]
		var mode_b: PanelContainer = UiWidgets.make_badge(mode_txt, mode_bg, mode_fg)
		mode_b.mouse_filter = Control.MOUSE_FILTER_PASS
		mode_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mode_b.tooltip_text = "管理部托管上限：基础 3 款 + 每名管理部员工扩充 3–4 款。当前在售 %d 款%s。可在左侧「批量操作 ▾」切换 4 档托管。" % [
			tot_m, ("，有 %d 款超出上限需手动照看或增招管理部人才" % ov_m) if ov_m > 0 else "，全部在托管覆盖范围内"
		]
		khb.add_child(mode_b)

		if tot_ad_cost > 0:
			var ad_b: PanelContainer = UiWidgets.make_badge("广宣 %s/月" % ThemeFactory.fmt_compact_money(tot_ad_cost), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER)
			ad_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			khb.add_child(ad_b)

	if not excs.is_empty():
		var ex_tips: PackedStringArray = PackedStringArray()
		var has_rd_conflict: bool = false
		for ex_raw in excs:
			var ex_d: Dictionary = ex_raw as Dictionary
			ex_tips.append("⚠ %s：%s" % [String(ex_d.get("title", "托管提醒")), String(ex_d.get("text", ""))])
			has_rd_conflict = has_rd_conflict or String(ex_d.get("kind", "")) == "rd_budget_conflict"
		var b_ex_n: Button = Button.new()
		b_ex_n.text = "⚠ 托管例外 %d" % excs.size()
		b_ex_n.tooltip_text = "\n".join(ex_tips)
		b_ex_n.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(26.0))
		b_ex_n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiWidgets.style_console_key(b_ex_n, true, ThemeFactory.COL_AMBER, true)
		UiWidgets.attach_button_juice(b_ex_n)
		var ex_msg: String = "；".join(ex_tips)
		b_ex_n.pressed.connect(func() -> void:
			on_notify.call({"ok": true, "msg": ex_msg}, "click")
		)
		khb.add_child(b_ex_n)
		if has_rd_conflict:
			var b_pause_a: Button = Button.new()
			b_pause_a.text = "切回手动"
			b_pause_a.tooltip_text = "关闭托管和自动调价，保留现金优先用于研发立项"
			b_pause_a.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(26.0))
			b_pause_a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			UiWidgets.style_console_key(b_pause_a, false, ThemeFactory.COL_RED, true)
			UiWidgets.attach_button_juice(b_pause_a)
			b_pause_a.pressed.connect(func() -> void:
				state.set_auto_ops_mode(0)
				on_notify.call({"ok": true, "msg": "已关闭托管和自动调价，保留现金优先用于研发立项。"}, "click")
			)
			khb.add_child(b_pause_a)

	if on_tab.is_valid():
		khb.add_child(UiWidgets.make_v_divider(ThemeFactory.COL_CARD_BORDER, 16))
		MarketShelfView.render_page_switch(khb, state, on_tab)


# 左栏顶部「批量操作 ▾」统一收纳：一键补货 / 批量建议价 / 续约 / 清仓 / 展销会 / 4 档托管 / 广宣联控
static func make_batch_menu(
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_view_ad_map: Callable
) -> MenuButton:
	var plan: Dictionary = MarketSim.bulk_restock_plan(state, false, data)
	var low_cnt: int = int(plan.get("count", 0))
	var plan_cost: int = int(plan.get("total_cost", 0))
	var attn_sum: Dictionary = MarketSim.agency_attention_summary(state, data)
	var exp_n: int = int(attn_sum.get("expiring_count", 0))
	var exp_fee: int = int(attn_sum.get("expiring_renew_cost", 0))
	var ret_n: int = int(attn_sum.get("retired_count", 0))
	var expo_cd: int = state.turn_index - state.last_expo_turn
	var expo_cost: int = MarketSim.expo_campaign_cost(state)
	var cur_mode: int = _cur_auto_mode(state)
	var cov_m: Dictionary = MarketSim.auto_ops_coverage(state)
	var ad_sum: Dictionary = MarketSim.active_ad_summary(state)
	var ad_cnt: int = int(ad_sum.get("active_count", 0))
	var ad_co_t: int = int(ad_sum.get("company_ad_tier", 0))
	var ad_live: bool = ad_cnt > 0 or ad_co_t > 0 or bool(ad_sum.get("has_expo", false))

	var items: Array = []
	if low_cnt > 0:
		var can_restock: bool = state.cash >= plan_cost
		items.append({
			"id": "bulk_restock",
			"label": "一键补齐低库存 (%d款 · %s)%s" % [low_cnt, ThemeFactory.fmt_compact_money(plan_cost), "" if can_restock else " [现金不足]"],
			"disabled": not can_restock,
		})
	else:
		items.append({"id": "bulk_restock", "label": "暂无可批量补货的商品", "disabled": true})

	items.append({"id": "opt_prices", "label": "批量应用建议价"})

	if exp_n > 0:
		var can_ren: bool = state.cash >= exp_fee
		items.append({
			"id": "renew_expiring",
			"label": "一键续约临期代理 (%d款 · %s)%s" % [exp_n, ThemeFactory.fmt_compact_money(exp_fee), "" if can_ren else " [现金不足]"],
			"disabled": not can_ren,
		})
	if ret_n > 0:
		items.append({"id": "liquidate_retired", "label": "批量清仓停产代理 (%d款)" % ret_n})

	if expo_cd < 6:
		items.append({"id": "expo", "label": "展销订货会冷却中 (剩%d月)" % (6 - expo_cd), "disabled": true})
	else:
		var can_expo: bool = state.cash >= expo_cost
		items.append({
			"id": "expo",
			"label": "办展销订货会 (%s)%s" % [ThemeFactory.fmt_compact_money(expo_cost), "" if can_expo else " [现金不足]"],
			"disabled": not can_expo,
		})

	var active_n: int = int(cov_m.get("total_active", 0))
	var cap_n: int = int(cov_m.get("cap", 3))
	var over_n: int = int(cov_m.get("overflow", 0))
	var cov_lbl: String = (
		("智能托管（托管 %d/%d 款 · %d 款待手动）" % [mini(active_n, cap_n), active_n, over_n])
		if over_n > 0
		else ("智能托管（在售 %d 款 · 上限 %d 款）" % [active_n, cap_n])
	)
	items.append({"separator": true, "label": cov_lbl})
	var mode_entries: Array = [
		{"id": "mode_0", "m": 0, "lbl": "手动模式（关闭托管和自动调价）"},
		{"id": "mode_1", "m": 1, "lbl": "自动补货（1档·保留现金垫）"},
		{"id": "mode_2", "m": 2, "lbl": "供销托管（2档·补货+自动交单）"},
		{"id": "mode_3", "m": 3, "lbl": "全托管（3档·补货+交单+续约+稳忠）"},
	]
	for me_raw in mode_entries:
		var me: Dictionary = me_raw as Dictionary
		var mid: int = int(me["m"])
		items.append({
			"id": String(me["id"]),
			"label": ("%s " % ("●" if cur_mode == mid else "○")) + String(me["lbl"]),
		})

	if ad_cnt > 0 or ad_co_t > 0 or on_view_ad_map.is_valid():
		items.append({"separator": true, "label": "广宣联控"})
		if ad_cnt > 0 or ad_co_t > 0:
			items.append({"id": "clear_ads", "label": "全线停投广宣"})
		if on_view_ad_map.is_valid():
			items.append({"id": "view_ad_map", "label": "地图看广告位 →" if ad_live else "查看地图广告位 →"})

	var mb: MenuButton = UiWidgets.make_batch_menu_button("批量操作 ▾", items, func(action_id: String) -> void:
		match action_id:
			"bulk_restock":
				on_notify.call(MarketSim.execute_bulk_restock(state, data), "cash")
			"opt_prices":
				on_notify.call(MarketSim.optimize_all_prices(state, data), "click")
			"renew_expiring":
				on_notify.call(MarketSim.renew_all_expiring_agencies(state, data), "cash")
			"liquidate_retired":
				on_notify.call(MarketSim.liquidate_all_retired_agencies(state, data), "cash")
			"expo":
				on_notify.call(MarketSim.run_expo_campaign(state, data), "unlock")
			"mode_0":
				state.set_auto_ops_mode(0)
				on_notify.call({"ok": true, "msg": "已切回手动，关闭托管和自动调价。"}, "click")
			"mode_1":
				state.set_auto_ops_mode(1)
				on_notify.call({"ok": true, "msg": "已开启【自动补货】：每月销售前自动补齐托管上限内低库存商品（保留安全现金垫）！"}, "click")
			"mode_2":
				state.set_auto_ops_mode(2)
				on_notify.call({"ok": true, "msg": "已开启【供销托管】：自动补货并自动交付客户订单（无抽成，受管理部托管上限约束）！"}, "click")
			"mode_3":
				state.set_auto_ops_mode(3)
				on_notify.call({"ok": true, "msg": "已开启【全托管】：补货、订单、代理续约与低忠稳忠全自动运行！"}, "click")
			"clear_ads":
				on_notify.call(MarketSim.clear_all_ads(state), "click")
			"view_ad_map":
				if on_view_ad_map.is_valid():
					on_view_ad_map.call()
	, ThemeFactory.COL_PRIMARY, "ShelfBatchMenuBtn")
	return mb


# 下架/仓库页签
static func render_off_shelf(body: VBoxContainer, state: GameState, on_tab: Callable = Callable()) -> void:
	var head: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
	body.add_child(head)
	var hv: VBoxContainer = VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	head.add_child(hv)
	var h_top: HBoxContainer = HBoxContainer.new()
	h_top.add_theme_constant_override("separation", 8)
	hv.add_child(h_top)
	var h_title: Label = UiWidgets.make_label("下架/仓库 · 近期下架与清仓流水（保留最近 60 条）", ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
	h_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h_top.add_child(h_title)
	if on_tab.is_valid():
		MarketShelfView.render_page_switch(h_top, state, on_tab)
	hv.add_child(UiWidgets.make_label("代理清仓腾位与自研主动下架都会在此留痕，便于核对回款与柜位周转。", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB))

	if state.off_shelf_log.is_empty():
		var emp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp)
		emp.add_child(UiWidgets.make_label("仓库暂无下架记录：在售货架清仓腾位或自研产品主动下架后会自动登记到此处。", ThemeFactory.FONT_BODY, ThemeFactory.COL_MUTED))
		return

	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	body.add_child(list)
	for i in range(state.off_shelf_log.size() - 1, -1, -1):
		var rec: Dictionary = state.off_shelf_log[i] as Dictionary
		var is_own: bool = String(rec.get("kind", "")) == "own"
		var row: PanelContainer = UiWidgets.make_card(
			ThemeFactory.COL_PRIMARY if is_own else ThemeFactory.COL_AGENCY,
			ThemeFactory.COL_SURFACE_WARM if is_own else ThemeFactory.COL_SURFACE_AGENCY
		)
		list.add_child(row)
		var rh: HBoxContainer = HBoxContainer.new()
		rh.add_theme_constant_override("separation", 8)
		row.add_child(rh)
		rh.add_child(UiWidgets.make_badge("自研" if is_own else "代理", ThemeFactory.COL_PRIMARY_SOFT if is_own else ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_PRIMARY_HOVER if is_own else ThemeFactory.COL_AGENCY_DARK))
		rh.add_child(UiWidgets.make_badge(String(rec.get("reason", "下架")), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		var nm_l: Label = UiWidgets.make_label(String(rec.get("name", "商品")), ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT, true)
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_l.clip_text = true
		nm_l.tooltip_text = String(rec.get("name", "商品"))
		rh.add_child(nm_l)
		rh.add_child(UiWidgets.make_label("%d 年 %d 月" % [int(rec.get("year", 1984)), int(rec.get("month", 1))], ThemeFactory.FONT_META, ThemeFactory.COL_MUTED))
		rh.add_child(UiWidgets.make_label("余货 %d" % int(rec.get("units", 0)), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true))
		var pay: int = int(rec.get("payout", 0))
		rh.add_child(UiWidgets.make_label("回收 %s" % ThemeFactory.fmt_compact_money(pay), ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK if pay > 0 else ThemeFactory.COL_MUTED, true))
