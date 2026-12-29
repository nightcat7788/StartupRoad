class_name MarketShelfView
extends RefCounted

# 卖场子视图：我的在售货架主副双栏主流程（1 行经营脉搏条 + 左 38% 极简清单含批量操作▾ + 右 62% 独立滚动检视器）
# 零裸色值，字号 >= 12，支持窄屏 < 960px 单栏切换与 ↑/↓ 键盘切项

static var shelf_filter: String = "all"
static var shelf_page: String = "live"
static var selected_key: String = ""
static var narrow_detail_open: bool = false


static func reset_view_state() -> void:
	shelf_filter = "all"
	shelf_page = "live"
	selected_key = ""
	narrow_detail_open = false
	MarketShelfCards.reset_expanded_state()
	MarketOrdersView.reset_view_state()
	MarketDistributorsView.reset_view_state()


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_open_panel: Callable,
	on_upgrade_product: Callable = Callable(),
	on_view_ad_map: Callable = Callable()
) -> void:
	# 仓库页不依赖在售商品数量，必须先于空货架判断
	if shelf_page == "offshelf":
		MarketShelfConsole.render_off_shelf(body, state, on_tab)
		return

	if state.agencies.is_empty() and state.own_products.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AGENCY, ThemeFactory.COL_SURFACE_AGENCY)
		body.add_child(empty_c)
		var ev: VBoxContainer = VBoxContainer.new()
		ev.add_theme_constant_override("separation", 8)
		empty_c.add_child(ev)
		var ev_hdr: HBoxContainer = HBoxContainer.new()
		ev_hdr.add_theme_constant_override("separation", 8)
		ev.add_child(ev_hdr)
		var empty_t: Label = UiWidgets.make_label("货架暂无在售商品", ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true)
		empty_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ev_hdr.add_child(empty_t)
		render_page_switch(ev_hdr, state, on_tab)
		var cat_total_n: int = MarketSim.available_catalog(state, data).size()
		var empty_shelf_l: Label = UiWidgets.make_label("到【签约进货大厅】比较首月毛利与首批投入。当月现有 %d 款可签，记得留足工资与租金。" % cat_total_n, ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
		empty_shelf_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ev.add_child(empty_shelf_l)
		var go_b: Button = Button.new()
		go_b.text = "前往签约进货大厅 →"
		go_b.custom_minimum_size = Vector2(210, ThemeFactory.eff_btn_height(34.0))
		ThemeFactory.style_role_button(go_b, "agency", 7)
		UiWidgets.attach_button_juice(go_b)
		go_b.pressed.connect(func() -> void: on_tab.call(2))
		ev.add_child(go_b)
		return

	var hints := MarketSim.stockout_hints(state, data, true)
	var attn_cnt := 0
	var excs: Array = MarketSim.auto_restock_exceptions(state, data)
	MarketShelfConsole.render_kpi_strip(body, state, data, on_notify, excs, on_tab)

	var items: Array = []
	for op_chk in state.own_products:
		var op_d: Dictionary = op_chk as Dictionary
		var key := "own:%d" % int(op_d["id"])
		var needs_attention: bool = bool(op_d.get("obsolete", false)) or (int(op_d.get("stock", 0)) <= 10 and hints.get(key) != "")
		if needs_attention:
			attn_cnt += 1
		if shelf_filter == "agency" or (shelf_filter == "attention" and not needs_attention):
			continue
		items.append({"key": key, "is_agency": false, "data": op_d})
	for ag_chk in state.agencies:
		var ag_d: Dictionary = ag_chk as Dictionary
		var key := "ag:%d" % int(ag_d["pid"])
		var needs_attention: bool = MarketSim.agency_restock_closed(state, data, ag_d) or int(ag_d.get("months_left", 12)) <= 3 or (int(ag_d.get("stock", 0)) <= 10 and hints.get(key) != "")
		if needs_attention:
			attn_cnt += 1
		if shelf_filter == "own" or (shelf_filter == "attention" and not needs_attention):
			continue
		items.append({"key": key, "is_agency": true, "data": ag_d})

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var compact := MarketSourcingView.compact_layout(body)
	var split: Dictionary = UiWidgets.make_master_detail_split(
		0.0 if compact else vp_w,
		narrow_detail_open and not items.is_empty(),
		func() -> void:
			narrow_detail_open = false
			on_tab.call(0),
		0.38,
		160.0 if compact else 520.0,
		"MarketShelfSplit"
	)
	body.add_child(split["root"] as Control)
	var left_vbox: VBoxContainer = split["left_vbox"] as VBoxContainer
	var right_vbox: VBoxContainer = split["right_vbox"] as VBoxContainer
	var is_narrow: bool = bool(split["is_narrow"])

	# 左栏顶控制条：批量操作 ▾ + 二级筛选胶囊
	var top_ctrl: HBoxContainer = HBoxContainer.new()
	top_ctrl.add_theme_constant_override("separation", 6)
	left_vbox.add_child(top_ctrl)
	var cnt_l: Label = UiWidgets.make_label("在售清单 (%d)" % items.size(), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true)
	cnt_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cnt_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_ctrl.add_child(cnt_l)
	if not state.auto_orders_active():
		var enabled := state.auto_restock_active()
		var auto_btn := Button.new()
		auto_btn.name = "ShelfAutoRestock"
		auto_btn.text = "自动补货 · 已开" if enabled else "开启自动补货"
		auto_btn.tooltip_text = "每月销售前检查托管商品，库存偏低时按上月销量备约 3 个月的货。受现金储备、合同和产能限制。再次点击只关闭自动补货。"
		auto_btn.custom_minimum_size.y = ThemeFactory.eff_btn_height(32.0)
		UiWidgets.style_console_key(auto_btn, enabled, ThemeFactory.COL_GREEN_DARK, true)
		UiWidgets.attach_button_juice(auto_btn)
		auto_btn.pressed.connect(func() -> void:
			var renew := state.auto_renew_agencies
			var pricing := state.auto_fair_pricing
			state.set_auto_ops_mode(0 if enabled else 1)
			state.auto_renew_agencies = renew
			state.auto_fair_pricing = pricing
			var cov := MarketSim.auto_ops_coverage(state)
			var msg := "已关闭自动补货。" if enabled else "已开启自动补货，覆盖 %d/%d 款。每月销售前按需备货，预留运营资金。" % [cov["managed_count"], cov["total_active"]]
			# 触摸松开时仍在分发模拟鼠标事件，等分发结束再刷新整个货架。
			on_notify.call_deferred({"ok": true, "msg": msg}, "click")
		)
		top_ctrl.add_child(auto_btn)
	else:
		var policy := Button.new()
		policy.name = "ShelfSalesPolicy"
		policy.text = "门店留货" if state.protect_retail else "订单优先"
		policy.tooltip_text = "点击切换供销策略。门店留货会为零售预留约一个月销量，适合季度合约。订单优先允许用尽库存换取回款。"
		policy.custom_minimum_size.y = ThemeFactory.eff_btn_height(32.0)
		UiWidgets.style_console_key(policy, true, ThemeFactory.COL_AGENCY, true)
		UiWidgets.attach_button_juice(policy)
		policy.pressed.connect(func() -> void:
			state.protect_retail = not state.protect_retail
			var msg := "已为门店留货。按月销量备货，余量不足的订单暂缓交付。" if state.protect_retail else "已改为订单优先。盈利订单可用完现货，可能影响零售合约。"
			on_notify.call_deferred({"ok": true, "msg": msg}, "click")
		)
		top_ctrl.add_child(policy)
	top_ctrl.add_child(MarketShelfConsole.make_batch_menu(state, data, on_notify, on_view_ad_map))

	var sub_items: Array = [
		{"id": "all", "label": "全部 (%d)" % (state.own_products.size() + state.agencies.size()), "accent": ThemeFactory.COL_PRIMARY},
		{"id": "own", "label": "自研 (%d)" % state.own_products.size(), "accent": ThemeFactory.COL_PRIMARY},
		{"id": "agency", "label": "代理 (%d)" % state.agencies.size(), "accent": ThemeFactory.COL_AGENCY},
		{"id": "attention", "label": "需关注 (%d)" % attn_cnt, "accent": ThemeFactory.COL_RED if attn_cnt > 0 else ThemeFactory.COL_GOLD},
	]
	left_vbox.add_child(UiWidgets.make_filter_pill_bar(sub_items, shelf_filter, func(sel_f: Variant) -> void:
		shelf_filter = String(sel_f)
		narrow_detail_open = false
		on_tab.call(0)
	, ThemeFactory.COL_PRIMARY, true))

	if items.is_empty():
		var emp_l: Label = UiWidgets.make_label("当前筛选下无商品，货架运行良好。", ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
		emp_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left_vbox.add_child(emp_l)
		var b_all_s: Button = Button.new()
		b_all_s.text = "显示全部在售"
		b_all_s.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(30.0))
		ThemeFactory.style_role_button(b_all_s, "positive", 6)
		UiWidgets.attach_button_juice(b_all_s)
		b_all_s.pressed.connect(func() -> void:
			shelf_filter = "all"
			narrow_detail_open = false
			on_tab.call(0)
		)
		left_vbox.add_child(b_all_s)
		right_vbox.add_child(UiWidgets.make_label("请选择筛选条件或切换「显示全部在售」查看商品详情。", ThemeFactory.FONT_BODY, ThemeFactory.COL_MUTED))
		return

	# 选中项越界保护：列表变动时自动回退到首项
	if selected_key.is_empty():
		for entry in items:
			if int(entry.data.get("stock", 0)) == 0 and not entry.data.get("retired", false):
				selected_key = entry.key
				break
	var ordered_keys: Array[String] = []
	var selected_item: Dictionary = {}
	for it_raw in items:
		var it_d: Dictionary = it_raw as Dictionary
		var k_s: String = String(it_d["key"])
		ordered_keys.append(k_s)
		if k_s == selected_key:
			selected_item = it_d
	if selected_item.is_empty():
		selected_item = items[0] as Dictionary
		selected_key = String(selected_item["key"])
		narrow_detail_open = false

	# 注册 ↑/↓ 键盘上下切项
	var keys_cap: Array[String] = ordered_keys.duplicate()
	UiWidgets.register_master_nav(func(delta: int) -> bool:
		if keys_cap.size() <= 1:
			return false
		var cur_i: int = keys_cap.find(selected_key)
		if cur_i < 0:
			cur_i = 0
		var nxt_i: int = clampi(cur_i + delta, 0, keys_cap.size() - 1)
		if nxt_i == cur_i:
			return false
		selected_key = keys_cap[nxt_i]
		on_tab.call(0)
		return true
	)

	# 渲染左 38% 极简清单行（零按钮）
	for it_raw in items:
		var it: Dictionary = it_raw as Dictionary
		var item_key: String = String(it["key"])
		var is_ag: bool = bool(it["is_agency"])
		var prod: Dictionary = it["data"] as Dictionary
		var is_sel: bool = (item_key == selected_key)
		var row_meta: Dictionary = _build_row_meta(state, data, prod, is_ag)
		if state.auto_restock_active() and bool(prod.get("managed_first", false)):
			row_meta.sub = "优先 · " + String(row_meta.sub)
		if hints.get(item_key) == "":
			row_meta["status"] = "待自动补货"
			row_meta["st_bg"] = ThemeFactory.COL_GREEN_SOFT
			row_meta["st_fg"] = ThemeFactory.COL_GREEN_DARK
		var key_cap: String = item_key
		left_vbox.add_child(UiWidgets.make_master_list_row(
			String(prod.get("name", "商品")),
			String(row_meta["status"]),
			row_meta["st_bg"] as Color,
			row_meta["st_fg"] as Color,
			String(row_meta["kpi"]),
			row_meta["kpi_col"] as Color,
			is_sel,
			func() -> void:
				selected_key = key_cap
				if is_narrow:
					narrow_detail_open = true
				on_tab.call(0),
			ThemeFactory.get_product_tex(int(prod.get("category_id", 0))),
			String(row_meta["sub"]),
			row_meta["accent"] as Color,
			"代理" if is_ag else "自研",
			ThemeFactory.COL_AGENCY_SOFT if is_ag else ThemeFactory.COL_PRIMARY_SOFT,
			ThemeFactory.COL_AGENCY_DARK if is_ag else ThemeFactory.COL_PRIMARY_HOVER
		))

	# 渲染右 62% 详情检视器
	var hint := String(hints.get(selected_item["key"], "即将换代，暂停备货"))
	if bool(selected_item["is_agency"]):
		MarketShelfCards.render_agency_inspector(right_vbox, selected_item["data"] as Dictionary, state, data, on_notify, hint)
	else:
		MarketShelfCards.render_own_inspector(right_vbox, selected_item["data"] as Dictionary, state, data, on_notify, on_open_panel, on_upgrade_product, hint)


static func _build_row_meta(state: GameState, data: DataLoader, prod: Dictionary, is_ag: bool) -> Dictionary:
	var stk: int = int(prod.get("stock", 0))
	var net_d: Dictionary = MarketSim.product_last_month_net(state, prod, is_ag)
	var gp: int = int(net_d.get("gross_profit", 0))
	var kpi_s: String = "%s%s/月" % ["+" if gp >= 0 else "", ThemeFactory.fmt_compact_money(gp)]
	var kpi_c: Color = ThemeFactory.COL_GREEN_DARK if gp >= 0 else ThemeFactory.COL_RED_DARK
	if not is_ag:
		var is_hw: bool = String(prod.get("kind", "software")) == "hardware"
		var unit_s: String = "台" if is_hw else "套"
		var is_obs: bool = bool(prod.get("obsolete", false))
		var roi_inf: Dictionary = MarketSim.own_product_roi(prod)
		var is_bb: bool = bool(roi_inf.get("blockbuster", false))
		var st_t: String = "在售"
		var st_bg: Color = ThemeFactory.COL_GREEN_SOFT
		var st_fg: Color = ThemeFactory.COL_GREEN_DARK
		if stk <= 0 and not is_obs:
			st_t = "断货"
			st_bg = ThemeFactory.COL_RED_SOFT
			st_fg = ThemeFactory.COL_RED_DARK
		elif is_obs:
			st_t = "老化"
			st_bg = ThemeFactory.COL_AMBER_SOFT
			st_fg = ThemeFactory.COL_AMBER_HOVER
		elif is_bb:
			st_t = "★爆款"
			st_bg = ThemeFactory.COL_AMBER_SOFT
			st_fg = ThemeFactory.COL_AMBER_HOVER
		elif int(prod.get("flash_sale_months", 0)) > 0:
			st_t = "特卖中"
			st_bg = ThemeFactory.COL_RED_SOFT
			st_fg = ThemeFactory.COL_RED_DARK
		return {
			"status": st_t,
			"st_bg": st_bg,
			"st_fg": st_fg,
			"sub": "库存 %d%s" % [stk, unit_s],
			"kpi": kpi_s,
			"kpi_col": kpi_c,
			"accent": ThemeFactory.COL_GOLD if is_bb else ThemeFactory.COL_PRIMARY,
		}
	var ml: int = int(prod.get("months_left", 12))
	var is_ret := MarketSim.agency_restock_closed(state, data, prod)
	var is_excl: bool = bool(prod.get("exclusive", false))
	var st_t2: String = "剩%d月" % ml
	var st_bg2: Color = ThemeFactory.COL_AGENCY_SOFT
	var st_fg2: Color = ThemeFactory.COL_AGENCY_DARK
	if stk <= 0 and not is_ret:
		st_t2 = "断货"
		st_bg2 = ThemeFactory.COL_RED_SOFT
		st_fg2 = ThemeFactory.COL_RED_DARK
	elif is_ret:
		st_t2 = "已停产"
		st_bg2 = ThemeFactory.COL_RED_SOFT
		st_fg2 = ThemeFactory.COL_RED_DARK
	elif ml <= 3:
		st_t2 = "▲剩%d月" % ml
		st_bg2 = ThemeFactory.COL_RED_SOFT
		st_fg2 = ThemeFactory.COL_RED_DARK
	elif is_excl:
		st_t2 = "★独家"
		st_bg2 = ThemeFactory.COL_AMBER_SOFT
		st_fg2 = ThemeFactory.COL_AMBER_HOVER
	return {
		"status": st_t2,
		"st_bg": st_bg2,
		"st_fg": st_fg2,
		"sub": "库存 %d台" % stk,
		"kpi": kpi_s,
		"kpi_col": kpi_c,
		"accent": ThemeFactory.COL_GOLD if is_excl else ThemeFactory.COL_AGENCY,
	}


# 页内两段切换：在售中 / 下架仓库，置于主页签下方货架子视图顶条
static func render_page_switch(host: Control, state: GameState, on_tab: Callable) -> void:
	var live_cnt: int = state.own_products.size() + state.agencies.size()
	var page_flow: Control = UiWidgets.make_filter_pill_bar([
		{"id": "live", "label": "在售中 (%d)" % live_cnt, "accent": ThemeFactory.COL_PRIMARY},
		{"id": "offshelf", "label": "下架/仓库 (%d)" % state.off_shelf_log.size(), "accent": ThemeFactory.COL_PRIMARY},
	], shelf_page, func(sel_id: Variant) -> void:
		shelf_page = String(sel_id)
		narrow_detail_open = false
		on_tab.call(0)
	, ThemeFactory.COL_PRIMARY, true)
	var sw_hb: HBoxContainer = HBoxContainer.new()
	sw_hb.add_theme_constant_override("separation", 4)
	for pg_b in page_flow.get_children():
		page_flow.remove_child(pg_b)
		sw_hb.add_child(pg_b)
	page_flow.free()
	host.add_child(sw_hb)
