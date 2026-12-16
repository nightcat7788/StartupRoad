class_name MarketShelfView
extends RefCounted

# 卖场子视图：我的在售货架主流程（自研产品 + 代理商品双色分流展柜）
# 对照参考图 02「我的在售货架 · 代理产品管理」；卡片与控制台分别拆分至 MarketShelfCards / MarketShelfConsole

static var shelf_filter: String = "all"
static var shelf_page: String = "live"


# 进入新存档/读档时复位页内视图状态：始终落在「我的在售货架」全部在售，而不是上一次留下的仓库页或子筛选
static func reset_view_state() -> void:
	shelf_filter = "all"
	shelf_page = "live"
	MarketShelfCards.reset_expanded_state()


static func _own_needs_attention(op: Dictionary) -> bool:
	return int(op.get("stock", 0)) <= 10 or bool(op.get("obsolete", false))


static func _agency_needs_attention(state: GameState, data: DataLoader, ag: Dictionary) -> bool:
	var pid: int = int(ag.get("pid", -1))
	var is_ret: bool = bool(ag.get("retired", false)) or MarketSim.is_catalog_retired(state, int((data.catalog_by_pid.get(pid, {}) as Dictionary).get("retire_month", 9999)))
	return is_ret or int(ag.get("stock", 0)) <= 10 or int(ag.get("months_left", 12)) <= 3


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
	# 仓库页不依赖在售商品数量，必须先于空货架判断（清空货架后仍能回看流水）
	if shelf_page == "offshelf":
		MarketShelfConsole.render_off_shelf(body, state)
		return

	if state.agencies.is_empty() and state.own_products.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AGENCY, ThemeFactory.COL_SURFACE_AGENCY)
		body.add_child(empty_c)
		var ev: VBoxContainer = VBoxContainer.new()
		ev.add_theme_constant_override("separation", 8)
		empty_c.add_child(ev)
		ev.add_child(UiWidgets.make_label("货架暂无在售商品", ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true))
		var cat_total_n: int = MarketSim.available_catalog(state, data).size()
		var empty_shelf_l: Label = UiWidgets.make_label("建议先到【签约进货大厅】按预估月利与回本周期选签 1–2 款热销产品（当月现有 %d 款可签），立刻开启月度正向现金流！" % cat_total_n, ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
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

	var attn_cnt: int = 0
	for op_cnt in state.own_products:
		if _own_needs_attention(op_cnt):
			attn_cnt += 1
	for ag_cnt in state.agencies:
		if _agency_needs_attention(state, data, ag_cnt):
			attn_cnt += 1

	# 托管例外折成第 2 行的一枚键帽（计数 + 悬停全文），不占卡片高度
	var excs: Array = MarketSim.auto_restock_exceptions(state, data)
	MarketShelfConsole.render(body, state, data, on_tab, on_notify, on_view_ad_map, attn_cnt, excs)

	var shown_own: Array = []
	var shown_ag: Array = []
	for op_chk in state.own_products:
		if shelf_filter == "agency":
			continue
		if shelf_filter == "attention" and not _own_needs_attention(op_chk):
			continue
		shown_own.append(op_chk)
	for ag_chk in state.agencies:
		if shelf_filter == "own":
			continue
		if shelf_filter == "attention" and not _agency_needs_attention(state, data, ag_chk):
			continue
		shown_ag.append(ag_chk)

	if shown_own.is_empty() and shown_ag.is_empty():
		var empty_f: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE_WARM)
		body.add_child(empty_f)
		var fh: HBoxContainer = HBoxContainer.new()
		fh.add_theme_constant_override("separation", 10)
		empty_f.add_child(fh)
		var fl: Label = UiWidgets.make_label("当前子筛选下没有需要展示的商品，货架运行良好。", ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
		fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fh.add_child(fl)
		var b_all_s: Button = Button.new()
		b_all_s.text = "显示全部在售"
		ThemeFactory.style_role_button(b_all_s, "positive", 6)
		b_all_s.pressed.connect(func() -> void:
			shelf_filter = "all"
			on_tab.call(0)
		)
		fh.add_child(b_all_s)
		return

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	for op in shown_own:
		MarketShelfCards.make_own_card(grid, op, state, data, on_notify, on_open_panel, on_upgrade_product, on_tab)
	for ag in shown_ag:
		MarketShelfCards.make_agency_card(grid, ag, state, data, on_notify, on_tab)



# 页内两段切换：在售货架 / 下架仓库（对照图 02 右上）。挂在卖场顶栏行尾，由 MarketPanel 在货架页调用，
# 这样清空货架后的空状态与仓库页都共用同一个入口。
static func render_page_switch(host: Control, state: GameState, on_tab: Callable) -> void:
	var live_cnt: int = state.own_products.size() + state.agencies.size()
	var page_flow: Control = UiWidgets.make_filter_pill_bar([
		{"id": "live", "label": "在售中 (%d)" % live_cnt, "accent": ThemeFactory.COL_PRIMARY},
		{"id": "offshelf", "label": "下架/仓库 (%d)" % state.off_shelf_log.size(), "accent": ThemeFactory.COL_PRIMARY},
	], shelf_page, func(sel_id: Variant) -> void:
		shelf_page = String(sel_id)
		on_tab.call(0)
	, ThemeFactory.COL_PRIMARY, true)
	# HFlow 的最小宽度取最宽子节点，放进顶栏 HBox 前先摊平成一行
	var sw_hb: HBoxContainer = HBoxContainer.new()
	sw_hb.add_theme_constant_override("separation", 4)
	for pg_b in page_flow.get_children():
		page_flow.remove_child(pg_b)
		sw_hb.add_child(pg_b)
	page_flow.free()
	host.add_child(sw_hb)
