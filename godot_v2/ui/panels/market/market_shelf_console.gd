class_name MarketShelfConsole
extends RefCounted

# 卖场子视图：我的在售货架顶部经营控制台（经营三联读数条 + 批量动作 / 二级筛选 + 托管拨档 / 托管例外提醒）
# 以及下架仓库页签。对照参考图 02「我的在售货架 · 代理产品管理」，Design System V2.8 零裸色值
# 控制台压成两行，把首屏让给商品卡片（两排卡片在 1366x820 下无需滚动即可看全）。

const ROW_H: float = 28.0


static func _kpi_cell(label_s: String, value_s: String, col: Color) -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	var l: Label = UiWidgets.make_label(label_s, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(l)
	var v: Label = UiWidgets.make_label(value_s, ThemeFactory.FONT_CARD_TITLE, col, true)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(v)
	return vb


# 顶部经营三联 + 批量动作（第 1 行）、二级筛选 + 托管拨档（第 2 行）
static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_view_ad_map: Callable,
	attn_cnt: int,
	excs: Array = []
) -> void:
	var tot_stock: int = 0
	var tot_ad_cost: int = MarketSim.total_monthly_ad_spend(state)
	var tot_rev_all: int = 0
	for op_s in state.own_products:
		tot_stock += int(op_s.get("stock", 0))
		tot_rev_all += int(op_s.get("total_revenue", 0))
	for ag_s in state.agencies:
		tot_stock += int(ag_s.get("stock", 0))
		tot_rev_all += int(ag_s.get("total_revenue", 0))

	# 对照定稿的经营三联指标：货值、上月毛利、综合毛利率（与单品月结口径一致）
	var gross_profit: int = 0
	var sales_revenue: int = 0
	for op_kpi in state.own_products:
		var net_kpi: Dictionary = MarketSim.product_last_month_net(state, op_kpi, false)
		gross_profit += int(net_kpi.get("gross_profit", 0))
		sales_revenue += int(net_kpi.get("sold", 0)) * (int(op_kpi.get("unit_cost", 0)) + int(net_kpi.get("unit_margin", 0)))
	for ag_kpi in state.agencies:
		var net_ag_kpi: Dictionary = MarketSim.product_last_month_net(state, ag_kpi, true)
		gross_profit += int(net_ag_kpi.get("gross_profit", 0))
		sales_revenue += int(net_ag_kpi.get("sold", 0)) * (int(ag_kpi.get("cost_price", 0)) + int(net_ag_kpi.get("unit_margin", 0)))
	var margin_pct: int = int(round(float(gross_profit) / float(maxi(1, sales_revenue)) * 100.0)) if sales_revenue > 0 else 0

	# 第 1 行：经营三联读数条 + 批量运营快捷动作（宽度不足时整组自动换行）
	var row1: HFlowContainer = HFlowContainer.new()
	row1.add_theme_constant_override("h_separation", 8)
	row1.add_theme_constant_override("v_separation", 6)
	body.add_child(row1)

	var kpi: PanelContainer = PanelContainer.new()
	kpi.tooltip_text = "货架总货值：在售自研与代理现货的库存成本合计\n上月销售毛利：自研与代理上月售出的毛利（与卡片「月毛利」同口径）\n综合毛利率：上月毛利 ÷ 上月销售额"
	kpi.mouse_filter = Control.MOUSE_FILTER_STOP
	kpi.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 8, 1))
	var khb: HBoxContainer = HBoxContainer.new()
	khb.add_theme_constant_override("separation", 8)
	kpi.add_child(khb)
	khb.add_child(_kpi_cell("货架总货值", ThemeFactory.fmt_compact_money(state.total_inventory_cost()), ThemeFactory.COL_TEXT))
	khb.add_child(UiWidgets.make_v_divider(Color(0.50, 0.45, 0.36, 0.28), 18))
	khb.add_child(_kpi_cell("上月销售毛利", ("+" if gross_profit >= 0 else "") + ThemeFactory.fmt_compact_money(gross_profit), ThemeFactory.COL_GREEN_DARK if gross_profit >= 0 else ThemeFactory.COL_RED_DARK))
	khb.add_child(UiWidgets.make_v_divider(Color(0.50, 0.45, 0.36, 0.28), 18))
	khb.add_child(_kpi_cell("综合毛利率", "%d%%" % margin_pct, ThemeFactory.COL_GREEN_DARK if margin_pct >= 20 else ThemeFactory.COL_AMBER_HOVER))
	row1.add_child(kpi)

	var plan: Dictionary = MarketSim.bulk_restock_plan(state)
	var low_cnt: int = int(plan.get("count", 0))
	var plan_cost: int = int(plan.get("total_cost", 0))
	var b_bulk: Button = Button.new()
	b_bulk.text = "一键补齐低库存 (%d款·%s)" % [low_cnt, ThemeFactory.fmt_compact_money(plan_cost)] if low_cnt > 0 else "全货架库存已齐"
	b_bulk.custom_minimum_size = Vector2(148, ThemeFactory.eff_btn_height(28.0))
	b_bulk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if low_cnt > 0:
		UiWidgets.style_console_key(b_bulk, true, ThemeFactory.COL_PRIMARY, true)
		UiWidgets.apply_affordability(b_bulk, state.cash, plan_cost)
		b_bulk.pressed.connect(func() -> void: on_notify.call(MarketSim.execute_bulk_restock(state), "cash"))
	else:
		b_bulk.disabled = true
		UiWidgets.style_console_key(b_bulk, false, ThemeFactory.COL_GOLD, true)
	UiWidgets.attach_button_juice(b_bulk)
	row1.add_child(b_bulk)

	var b_opt_p: Button = Button.new()
	b_opt_p.text = "批量应用建议价"
	b_opt_p.custom_minimum_size = Vector2(110, ThemeFactory.eff_btn_height(28.0))
	b_opt_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_opt_p.tooltip_text = "自研按单品竞争力档位与渠道费率自动对齐最优毛利价，代理按参考价结合景气周期微调；跳过促销中商品与已退市代理。"
	UiWidgets.style_console_key(b_opt_p, false, ThemeFactory.COL_GOLD, true)
	UiWidgets.attach_button_juice(b_opt_p)
	b_opt_p.pressed.connect(func() -> void: on_notify.call(MarketSim.optimize_all_prices(state, data), "click"))
	row1.add_child(b_opt_p)

	# 代理批量管家动作（仅在存在临期代理或已停产代理时浮现）
	var attn_sum: Dictionary = MarketSim.agency_attention_summary(state, data)
	var exp_n: int = int(attn_sum.get("expiring_count", 0))
	var exp_fee: int = int(attn_sum.get("expiring_renew_cost", 0))
	var ret_n: int = int(attn_sum.get("retired_count", 0))
	if exp_n > 0:
		var b_ren_all: Button = Button.new()
		b_ren_all.text = "一键续约临期 (%d款·%s)" % [exp_n, ThemeFactory.fmt_compact_money(exp_fee)]
		b_ren_all.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
		b_ren_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiWidgets.style_console_key(b_ren_all, true, ThemeFactory.COL_AGENCY, true)
		UiWidgets.attach_button_juice(b_ren_all)
		UiWidgets.apply_affordability(b_ren_all, state.cash, exp_fee)
		b_ren_all.pressed.connect(func() -> void: on_notify.call(MarketSim.renew_all_expiring_agencies(state, data), "cash"))
		row1.add_child(b_ren_all)
	if ret_n > 0:
		var b_ret_all: Button = Button.new()
		b_ret_all.text = "批量清仓停产 (%d款)" % ret_n
		b_ret_all.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
		b_ret_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiWidgets.style_console_key(b_ret_all, false, ThemeFactory.COL_RED, true)
		UiWidgets.attach_button_juice(b_ret_all)
		b_ret_all.pressed.connect(func() -> void: on_notify.call(MarketSim.liquidate_all_retired_agencies(state, data), "cash"))
		row1.add_child(b_ret_all)

	var expo_cd: int = state.turn_index - state.last_expo_turn
	var expo_cost: int = MarketSim.expo_campaign_cost(state)
	var b_expo: Button = Button.new()
	b_expo.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
	b_expo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if expo_cd < 6:
		b_expo.text = "展销会冷却 (%d月)" % (6 - expo_cd)
		b_expo.disabled = true
		UiWidgets.style_console_key(b_expo, false, ThemeFactory.COL_GOLD, true)
	else:
		b_expo.text = "办展销订货会 (%s)" % ThemeFactory.fmt_compact_money(expo_cost)
		b_expo.tooltip_text = "中关村电脑展销订货会：全货架热度 +12、未来 2 月全店客流 +14%、声望 +1，并现场签下 1–2 笔渠道批发单（半年冷却）"
		UiWidgets.style_console_key(b_expo, false, ThemeFactory.COL_AMBER, true)
		UiWidgets.apply_affordability(b_expo, state.cash, expo_cost)
		b_expo.pressed.connect(func() -> void: on_notify.call(MarketSim.run_expo_campaign(state, data), "unlock"))
	UiWidgets.attach_button_juice(b_expo)
	row1.add_child(b_expo)

	# 第 2 行：货架二级筛选胶囊 + 托管读数 + 4 档智能托管拨档 + 地图广告联控
	var row2: HBoxContainer = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	body.add_child(row2)

	var sub_items: Array = [
		{"id": "all", "label": "全部 (%d)" % (state.own_products.size() + state.agencies.size()), "accent": ThemeFactory.COL_PRIMARY},
		{"id": "own", "label": "自研 (%d)" % state.own_products.size(), "accent": ThemeFactory.COL_PRIMARY},
		{"id": "agency", "label": "代理 (%d)" % state.agencies.size(), "accent": ThemeFactory.COL_AGENCY},
		{"id": "attention", "label": "需关注 (%d)" % attn_cnt, "accent": ThemeFactory.COL_RED if attn_cnt > 0 else ThemeFactory.COL_GOLD},
	]
	var sub_bar: Control = UiWidgets.make_filter_pill_bar(sub_items, MarketShelfView.shelf_filter, func(sel_f: Variant) -> void:
		MarketShelfView.shelf_filter = String(sel_f)
		on_tab.call(0)
	, ThemeFactory.COL_PRIMARY, true)
	# HFlow 的最小宽度取最宽子节点，放进 HBox 前先摊平成一行胶囊
	var sub_row: HBoxContainer = HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 6)
	for sb_p in sub_bar.get_children():
		sub_bar.remove_child(sb_p)
		sub_row.add_child(sb_p)
	sub_bar.free()
	row2.add_child(sub_row)

	var cur_mode: int = state.auto_ops_mode
	if cur_mode == 0 and state.auto_restock_enabled:
		cur_mode = 1
	var cov_m: Dictionary = MarketSim.auto_ops_coverage(state)
	var cap_m: int = int(cov_m.get("cap", 3))
	var tot_m: int = int(cov_m.get("total_active", 0))
	var ov_m: int = int(cov_m.get("overflow", 0))
	var cap_lbl_ui: Label = UiWidgets.make_label("托管 %d/%d · 广宣 %s" % [
		mini(tot_m, cap_m), cap_m, ThemeFactory.fmt_compact_money(tot_ad_cost)], ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER if ov_m > 0 else ThemeFactory.COL_TEXT_SUB, true)
	cap_lbl_ui.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap_lbl_ui.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap_lbl_ui.clip_text = true
	cap_lbl_ui.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap_lbl_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	cap_lbl_ui.tooltip_text = "管理部托管上限：基础 3 款 + 每名管理部员工扩充 3–4 款。当前在售 %d 款%s。\n总现货 %d · 累计营收 %s" % [
		tot_m, ("，有 %d 款超出上限需手动照看或增招管理部人才" % ov_m) if ov_m > 0 else "，全部在托管覆盖范围内", tot_stock, ThemeFactory.fmt_compact_money(tot_rev_all)
	]
	var vp_w_c: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	if not ThemeFactory.touch_mode_active and vp_w_c >= 1120.0:
		row2.add_child(cap_lbl_ui)
	else:
		cap_lbl_ui.free()

	var mode_defs: Array = [
		{"m": 0, "lbl": "手动", "tip": "全手动经营：补货、交付订单、代理续约与加薪均由玩家亲自操作"},
		{"m": 1, "lbl": "自动补货", "tip": "1 档托管：每月销售前自动补齐管理上限内低库存商品（强制保留 1.5 倍固定支出现金垫）"},
		{"m": 2, "lbl": "供销托管", "tip": "2 档托管：自动补货 + 自动交付客户订单（库存不足时按安全垫补齐并履约，与手动同价无抽成）"},
		{"m": 3, "lbl": "全托管", "tip": "3 档托管：补货 + 订单交付 + 未停产代理自动续约 + 低忠员工自动加薪稳忠（纯减负无代价）"},
	]
	for md in mode_defs:
		var m_id: int = int(md["m"])
		var is_on: bool = (cur_mode == m_id)
		var bm: Button = Button.new()
		bm.text = ("● " if is_on else "○ ") + String(md["lbl"])
		bm.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(ROW_H))
		bm.tooltip_text = String(md["tip"])
		var m_col: Color = ThemeFactory.COL_BRAND_NAVY_RAISED if m_id == 0 else (ThemeFactory.COL_PRIMARY if m_id < 3 else ThemeFactory.COL_AGENCY)
		UiWidgets.style_console_key(bm, is_on, m_col, true)
		UiWidgets.attach_button_juice(bm)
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
		row2.add_child(bm)

	var ad_sum: Dictionary = MarketSim.active_ad_summary(state)
	var ad_cnt: int = int(ad_sum["active_count"])
	var ad_co_t: int = int(ad_sum["company_ad_tier"])
	var ad_live: bool = ad_cnt > 0 or ad_co_t > 0 or bool(ad_sum["has_expo"])
	if ad_cnt > 0 or ad_co_t > 0:
		var b_stop_ad: Button = Button.new()
		b_stop_ad.text = "全线停投"
		b_stop_ad.tooltip_text = "取消全部在售商品与公司级广宣投放"
		b_stop_ad.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(ROW_H))
		UiWidgets.style_console_key(b_stop_ad, false, ThemeFactory.COL_RED, true)
		UiWidgets.attach_button_juice(b_stop_ad)
		b_stop_ad.pressed.connect(func() -> void: on_notify.call(MarketSim.clear_all_ads(state), "click"))
		row2.add_child(b_stop_ad)
	if on_view_ad_map.is_valid():
		var b_map_ad: Button = Button.new()
		b_map_ad.text = "地图看广告" if ad_live else "查看广告位"
		b_map_ad.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(ROW_H))
		UiWidgets.style_console_key(b_map_ad, false, ThemeFactory.COL_AMBER if ad_live else ThemeFactory.COL_GOLD, true)
		UiWidgets.attach_button_juice(b_map_ad)
		b_map_ad.pressed.connect(func() -> void: on_view_ad_map.call())
		row2.add_child(b_map_ad)

	# 托管例外轻提醒：不单开横幅挤占卡片首屏，折成第 2 行一枚琥珀键帽（悬停看全文）；
	# 「托管补货可能推迟研发立项」时把「暂停自动补货」也放在手边，临期积货的清仓动作留在对应代理卡上。
	if not excs.is_empty():
		var ex_tips: PackedStringArray = PackedStringArray()
		var has_rd_conflict: bool = false
		for ex_d in excs:
			ex_tips.append("⚠ %s：%s" % [String(ex_d.get("title", "托管提醒")), String(ex_d.get("text", ""))])
			has_rd_conflict = has_rd_conflict or String(ex_d.get("kind", "")) == "rd_budget_conflict"
		var b_ex_n: Button = Button.new()
		b_ex_n.text = "⚠ 托管例外 %d" % excs.size()
		b_ex_n.tooltip_text = "\n".join(ex_tips)
		b_ex_n.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(ROW_H))
		UiWidgets.style_console_key(b_ex_n, true, ThemeFactory.COL_AMBER, true)
		UiWidgets.attach_button_juice(b_ex_n)
		var ex_msg: String = "；".join(ex_tips)
		b_ex_n.pressed.connect(func() -> void:
			on_notify.call({"ok": true, "msg": ex_msg}, "click")
		)
		row2.add_child(b_ex_n)
		if has_rd_conflict:
			var b_pause_a: Button = Button.new()
			b_pause_a.text = "暂停自动补货"
			b_pause_a.tooltip_text = "切回全手动，保留现金优先用于研发立项"
			b_pause_a.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(ROW_H))
			UiWidgets.style_console_key(b_pause_a, false, ThemeFactory.COL_RED, true)
			UiWidgets.attach_button_juice(b_pause_a)
			b_pause_a.pressed.connect(func() -> void:
				state.set_auto_ops_mode(0)
				on_notify.call({"ok": true, "msg": "已暂停托管，保留现金优先用于研发立项。"}, "click")
			)
			row2.add_child(b_pause_a)



# 下架/仓库页签（对照图2 右上「下架/仓库」切换）
static func render_off_shelf(body: VBoxContainer, state: GameState) -> void:
	var head: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
	body.add_child(head)
	var hv: VBoxContainer = VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	head.add_child(hv)
	hv.add_child(UiWidgets.make_label("下架/仓库 · 近期下架与清仓流水（保留最近 60 条）", ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true))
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
		var rec: Dictionary = state.off_shelf_log[i]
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
