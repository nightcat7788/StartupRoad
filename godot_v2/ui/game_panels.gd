class_name GamePanels
extends Control

signal state_changed(toast_msg: String)

var data: DataLoader = null
var state: GameState = null

var _backdrop: ColorRect = null
var _card: PanelContainer = null
var _title_lbl: Label = null
var _body_box: VBoxContainer = null
var _current_panel: String = ""
var _current_arg: int = -1
var _market_tab: int = 0 # 0=在售与补货 1=订单与招标 2=时代货架签约
var _rd_selected_cat: int = 0
var _rd_focus: Array = [4, 3, 3]
var _rd_name_edit: LineEdit = null


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.06, 0.1, 0.18, 0.45)
	_backdrop.gui_input.connect(_on_backdrop_input)
	add_child(_backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(960, 620)
	_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 16, 1, 20, 18, 12))
	center.add_child(_card)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	_card.add_child(root_v)

	var header: HBoxContainer = HBoxContainer.new()
	root_v.add_child(header)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "✕ 关闭 (Esc)"
	close_btn.pressed.connect(close_panel)
	header.add_child(close_btn)

	var sep: HSeparator = HSeparator.new()
	root_v.add_child(sep)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)

	_body_box = VBoxContainer.new()
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_body_box)


func bind(p_data: DataLoader, p_state: GameState) -> void:
	data = p_data
	state = p_state


func open_panel(panel_id: String, arg: int = -1) -> void:
	_current_panel = panel_id
	_current_arg = arg
	visible = true
	refresh()


func close_panel() -> void:
	visible = false
	_current_panel = ""


func _on_backdrop_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		close_panel()


func refresh() -> void:
	if not visible or data == null or state == null:
		return
	for ch in _body_box.get_children():
		ch.queue_free()

	match _current_panel:
		"landmark":
			_render_landmark_panel(_current_arg)
		"estate":
			_render_estate_overview()
		"market":
			_render_market_panel()
		"research":
			_render_research_panel()
		"talent":
			_render_talent_panel()
		"report":
			_render_report_panel()


func _notify_result(res: Dictionary) -> void:
	state_changed.emit(String(res.get("msg", "")))
	refresh()


func _make_card_row(bg: Color = ThemeFactory.COL_SURFACE_ALT) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, ThemeFactory.COL_BORDER, 10, 1, 14, 10))
	return pc


# ------------------------------------------------------------------------------
# 1. 地标写字楼详情弹窗 & 地产总览
# ------------------------------------------------------------------------------
func _render_landmark_panel(lm_id: int) -> void:
	var lm: Dictionary = data.landmarks_by_id.get(lm_id, {})
	if lm.is_empty():
		_title_lbl.text = "中关村地标建筑"
		return
	_title_lbl.text = "🏢 %s（中关村 26×32 坐标 %d,%d）" % [String(lm["name"]), int(lm["col"]), int(lm["row"])]
	var site: Dictionary = EstateSim.get_site_by_landmark(state, lm_id)

	var info_card: PanelContainer = _make_card_row(Color("#EFF6FF"))
	_body_box.add_child(info_card)
	var iv: VBoxContainer = VBoxContainer.new()
	info_card.add_child(iv)
	var l1: Label = Label.new()
	l1.text = "楼层规模：%d 层  |  提供工位：%d 个  |  门店月销基线：%d 台  |  地段声望：%d" % [
		int(lm["floors"]), int(lm["staff_capacity"]), int(lm["store_capacity"]), int(lm["prestige"])
	]
	iv.add_child(l1)
	var l2: Label = Label.new()
	l2.text = "标准月租：%s（首次入驻押一付一）   |   整栋买断价：%s（永久免月租 + 声望+8）" % [
		ThemeFactory.fmt_money(int(lm["monthly_rent"])), ThemeFactory.fmt_money(int(lm["buy_price"]))
	]
	l2.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	iv.add_child(l2)

	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 12)
	_body_box.add_child(act_row)

	if site.is_empty():
		var b_store: Button = Button.new()
		b_store.text = "租入开设【专卖门店】（首付 %s）" % ThemeFactory.fmt_money(int(lm["monthly_rent"]) * 2)
		ThemeFactory.style_accent_button(b_store, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
		b_store.pressed.connect(func() -> void: _notify_result(EstateSim.lease_landmark(state, data, lm_id, "store")))
		act_row.add_child(b_store)

		var b_lab: Button = Button.new()
		b_lab.text = "租入开设【研发实验室】（研发提速+16%）"
		ThemeFactory.style_accent_button(b_lab, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		b_lab.pressed.connect(func() -> void: _notify_result(EstateSim.lease_landmark(state, data, lm_id, "lab")))
		act_row.add_child(b_lab)

		var b_buy: Button = Button.new()
		b_buy.text = "买断产权（%s）" % ThemeFactory.fmt_money(int(lm["buy_price"]))
		ThemeFactory.style_accent_button(b_buy, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		b_buy.pressed.connect(func() -> void: _notify_result(EstateSim.buy_landmark(state, data, lm_id, "hq")))
		act_row.add_child(b_buy)
	else:
		var status_lbl: Label = Label.new()
		var mode_s: String = "自有产权（免月租）" if String(site["mode"]) == "owned" else "在租（月租 %s）" % ThemeFactory.fmt_money(int(site["monthly_rent"]))
		status_lbl.text = "当前状态：已入驻 · %s · Lv.%d · %s" % [String(EstateSim.ROLE_LABELS.get(String(site["role"]), "据点")), int(site["level"]), mode_s]
		status_lbl.add_theme_color_override("font_color", ThemeFactory.COL_GREEN_DARK)
		_body_box.add_child(status_lbl)

		var up_cost: int = 18000 * int(site["level"])
		var b_up: Button = Button.new()
		b_up.text = "扩建升级至 Lv.%d（费用 %s）" % [int(site["level"]) + 1, ThemeFactory.fmt_money(up_cost)]
		b_up.disabled = int(site["level"]) >= 5
		ThemeFactory.style_accent_button(b_up, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		b_up.pressed.connect(func() -> void: _notify_result(EstateSim.upgrade_site(state, lm_id)))
		act_row.add_child(b_up)

		if String(site["mode"]) != "owned":
			var b_buy2: Button = Button.new()
			b_buy2.text = "买断整栋产权（%s）" % ThemeFactory.fmt_money(int(lm["buy_price"]))
			ThemeFactory.style_accent_button(b_buy2, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			b_buy2.pressed.connect(func() -> void: _notify_result(EstateSim.buy_landmark(state, data, lm_id, String(site["role"]))))
			act_row.add_child(b_buy2)


func _render_estate_overview() -> void:
	_title_lbl.text = "🏙 中关村地产与 14 座地标写字楼总览"
	var sum_lbl: Label = Label.new()
	sum_lbl.text = "已入驻 %d 处据点  |  总工位 %d  |  门店总月销容量 %d 台  |  月总租金 %s" % [
		state.owned_sites.size(), EstateSim.total_staff_capacity(state), EstateSim.total_store_capacity(state), ThemeFactory.fmt_money(EstateSim.total_monthly_rent(state))
	]
	_body_box.add_child(sum_lbl)
	for lm in data.landmarks:
		var lm_id: int = int(lm["id"])
		var owned: Dictionary = EstateSim.get_site_by_landmark(state, lm_id)
		var row_c: PanelContainer = _make_card_row(Color("#ECFDF5") if not owned.is_empty() else ThemeFactory.COL_SURFACE_ALT)
		_body_box.add_child(row_c)
		var hb: HBoxContainer = HBoxContainer.new()
		row_c.add_child(hb)
		var txt: Label = Label.new()
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st_tag: String = "【已入驻·Lv.%d】" % int(owned["level"]) if not owned.is_empty() else "【可入驻】"
		txt.text = "%s %s  |  %d层 · 工位%d · 月租%s · 买断%s" % [
			st_tag, String(lm["name"]), int(lm["floors"]), int(lm["staff_capacity"]),
			ThemeFactory.fmt_money(int(lm["monthly_rent"])), ThemeFactory.fmt_money(int(lm["buy_price"]))
		]
		hb.add_child(txt)
		var btn: Button = Button.new()
		btn.text = "管理 / 入驻"
		btn.pressed.connect(func() -> void: open_panel("landmark", lm_id))
		hb.add_child(btn)


# ------------------------------------------------------------------------------
# 2. 代理货架、在售产品与订单市场面板
# ------------------------------------------------------------------------------
func _render_market_panel() -> void:
	_title_lbl.text = "🛒 代理货架、在售管理与大客户订单"
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	_body_box.add_child(tabs)

	var tab_names: Array = [
		"我的在售货架 (%d)" % (state.agencies.size() + state.own_products.size()),
		"待履约订单与招标 (%d)" % state.pending_orders.size(),
		"68 款历史货架签约大厅"
	]
	for i in range(tab_names.size()):
		var b: Button = Button.new()
		b.text = String(tab_names[i])
		if _market_tab == i:
			ThemeFactory.style_accent_button(b, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		var idx: int = i
		b.pressed.connect(func() -> void:
			_market_tab = idx
			refresh()
		)
		tabs.add_child(b)

	if _market_tab == 0:
		_render_my_shelf()
	elif _market_tab == 1:
		_render_orders_tab()
	else:
		_render_catalog_tab()


func _render_my_shelf() -> void:
	if state.agencies.is_empty() and state.own_products.is_empty():
		var empty_l: Label = Label.new()
		empty_l.text = "当前暂无在售商品，请切换到【68 款历史货架签约大厅】快速签约爆款代理，或在研发中心推出自研新品！"
		empty_l.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
		_body_box.add_child(empty_l)
		return

	for op in state.own_products:
		var oid: int = int(op["id"])
		var pc: PanelContainer = _make_card_row(Color("#ECFDF5"))
		_body_box.add_child(pc)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		pc.add_child(hb)
		var lb: Label = Label.new()
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.text = "[自研·%d分] %s  |  售价 ¥%d（成本 ¥%d）  |  库存 %d  |  累计营收 %s" % [
			int(op["weighted_score"]), String(op["name"]), int(op["sell_price"]), int(op["unit_cost"]),
			int(op["stock"]), ThemeFactory.fmt_money(int(op["total_revenue"]))
		]
		hb.add_child(lb)
		var b_add: Button = Button.new()
		b_add.text = "补货 +60"
		b_add.pressed.connect(func() -> void: _notify_result(OperationsSim.restock_own_product(state, oid, 60)))
		hb.add_child(b_add)
		var b_p_up: Button = Button.new()
		b_p_up.text = "涨价 +5%"
		b_p_up.pressed.connect(func() -> void: _notify_result(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 1.05)))))
		hb.add_child(b_p_up)
		var b_p_dn: Button = Button.new()
		b_p_dn.text = "降价 -5%"
		b_p_dn.pressed.connect(func() -> void: _notify_result(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 0.95)))))
		hb.add_child(b_p_dn)

	for ag in state.agencies:
		var pid: int = int(ag["pid"])
		var pc2: PanelContainer = _make_card_row()
		_body_box.add_child(pc2)
		var hb2: HBoxContainer = HBoxContainer.new()
		hb2.add_theme_constant_override("separation", 8)
		pc2.add_child(hb2)
		var lb2: Label = Label.new()
		lb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb2.text = "[代理·剩%d月] %s  |  售价 ¥%d（进价 ¥%d）  |  库存 %d  |  累计 %s" % [
			int(ag["months_left"]), String(ag["name"]), int(ag["sell_price"]), int(ag["cost_price"]),
			int(ag["stock"]), ThemeFactory.fmt_money(int(ag["total_revenue"]))
		]
		hb2.add_child(lb2)
		var b50: Button = Button.new()
		b50.text = "补货 +50 (94折)"
		b50.pressed.connect(func() -> void: _notify_result(MarketSim.restock_agency(state, pid, 50)))
		hb2.add_child(b50)
		var b100: Button = Button.new()
		b100.text = "补货 +100 (88折)"
		b100.pressed.connect(func() -> void: _notify_result(MarketSim.restock_agency(state, pid, 100)))
		hb2.add_child(b100)
		if int(ag["months_left"]) <= 4:
			var bren: Button = Button.new()
			bren.text = "续约12月"
			ThemeFactory.style_accent_button(bren, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			bren.pressed.connect(func() -> void: _notify_result(MarketSim.renew_agency(state, data, pid)))
			hb2.add_child(bren)


func _render_orders_tab() -> void:
	if state.pending_orders.is_empty():
		var l: Label = Label.new()
		l.text = "当前暂无待履约订单。先签约代理或上架自研产品，推进下月即会自动收到海淀高校/部委采购大单！"
		l.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
		_body_box.add_child(l)
		return
	for od in state.pending_orders:
		var oid: int = int(od["id"])
		var is_tender: bool = String(od["kind"]) == "tender"
		var pc: PanelContainer = _make_card_row(Color("#FFFBEB") if is_tender else ThemeFactory.COL_SURFACE_ALT)
		_body_box.add_child(pc)
		var hb: HBoxContainer = HBoxContainer.new()
		pc.add_child(hb)
		var total_v: int = int(od["qty"]) * int(od["unit_price"])
		var lb: Label = Label.new()
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.text = "%s %s  |  采购【%s】× %d 台  |  单价 ¥%d（总额 %s） · 剩 %d 月" % [
			"★ 大客户招标" if is_tender else "● 机构订单",
			String(od["client_name"]), String(od["product_name"]), int(od["qty"]),
			int(od["unit_price"]), ThemeFactory.fmt_money(total_v), int(od["expires_in"])
		]
		hb.add_child(lb)
		var btn: Button = Button.new()
		btn.text = "立即发货回款"
		ThemeFactory.style_accent_button(btn, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
		btn.pressed.connect(func() -> void: _notify_result(MarketSim.fulfill_order(state, oid)))
		hb.add_child(btn)


func _render_catalog_tab() -> void:
	var avail: Array = MarketSim.available_catalog(state, data)
	var hint: Label = Label.new()
	hint.text = "当前年代（%s）已解锁 %d 款中关村软硬件货架（价格带继承原版 1.0× 进价 / 1.5× 标准零售 / 2.0× 上限）" % [state.date_string(), avail.size()]
	hint.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	_body_box.add_child(hint)
	for i in range(mini(24, avail.size())):
		var p: Dictionary = avail[i]
		var pid: int = int(p["pid"])
		var signed: bool = bool(p["is_signed"])
		var cat: Dictionary = data.categories_by_id.get(int(p["category_id"]), {})
		var pc: PanelContainer = _make_card_row()
		_body_box.add_child(pc)
		var hb: HBoxContainer = HBoxContainer.new()
		pc.add_child(hb)
		var lb: Label = Label.new()
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st_arr: Array = p.get("stats", [20, 20, 20])
		lb.text = "【%s】%s（%s） | 进价 ¥%d → 零售 ¥%d | 三维 %d/%d/%d | 签约费 %s" % [
			String(cat.get("name", "科技品")).left(6), String(p["name"]), String(p["vendor"]),
			int(p["cost_price"]), int(p["retail_price"]), int(st_arr[0]), int(st_arr[1]), int(st_arr[2]),
			ThemeFactory.fmt_money(int(p["sign_fee"]))
		]
		hb.add_child(lb)
		var btn: Button = Button.new()
		btn.text = "已代理" if signed else "签约+首进30台"
		btn.disabled = signed
		if not signed:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			btn.pressed.connect(func() -> void: _notify_result(MarketSim.sign_agency(state, data, pid, 30)))
		hb.add_child(btn)


# ------------------------------------------------------------------------------
# 3. 16 品类三维权重研发中心
# ------------------------------------------------------------------------------
func _render_research_panel() -> void:
	_title_lbl.text = "🔬 研发实验室 · 16 品类三维权重自研工坊"
	var lab: Dictionary = TalentSim.room_power(state, "lab")
	var top_info: Label = Label.new()
	top_info.text = "研发人员：%d 人（平均技术 %.0f）  |  设施/身份提速：+%d%%  |  在研：%d / 3" % [
		int(lab["count"]), float(lab["avg_tech"]), int(round(EstateSim.total_rd_bonus(state) * 100.0)), state.active_projects.size()
	]
	_body_box.add_child(top_info)

	# 在研项目列表
	for proj in state.active_projects:
		var pc: PanelContainer = _make_card_row(Color("#EFF6FF"))
		_body_box.add_child(pc)
		var vb: VBoxContainer = VBoxContainer.new()
		pc.add_child(vb)
		var pl: Label = Label.new()
		pl.text = "▶ 在研：%s（%s） — 进度 %d%%  |  研发侧重分配 %s" % [
			String(proj["name"]), String(proj["category_name"]), int(round(float(proj["progress"]))), str(proj["focus"])
		]
		vb.add_child(pl)
		var pb: ProgressBar = ProgressBar.new()
		pb.value = float(proj["progress"])
		pb.custom_minimum_size = Vector2(0, 18)
		vb.add_child(pb)

	# 立项工坊
	var craft_card: PanelContainer = _make_card_row(Color("#F8FAFC"))
	_body_box.add_child(craft_card)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	craft_card.add_child(cv)

	var h_title: Label = Label.new()
	h_title.text = "发起新项目立项（匹配原版 1996 市场三维权重可获得高分爆发！）"
	h_title.add_theme_font_size_override("font_size", 15)
	cv.add_child(h_title)

	var cat_row: HFlowContainer = HFlowContainer.new()
	cat_row.add_theme_constant_override("h_separation", 6)
	cat_row.add_theme_constant_override("v_separation", 6)
	cv.add_child(cat_row)

	var avail_cats: Array = OperationsSim.available_categories(state, data)
	for c in avail_cats:
		var cid: int = int(c["id"])
		var cb: Button = Button.new()
		cb.text = String(c["name"])
		if _rd_selected_cat == cid:
			ThemeFactory.style_accent_button(cb, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		cb.pressed.connect(func() -> void:
			_rd_selected_cat = cid
			var dims_d: Array = c.get("dims", [])
			if dims_d.size() == 3:
				_rd_focus = [int(dims_d[0]["weight"]), int(dims_d[1]["weight"]), int(dims_d[2]["weight"])]
			refresh()
		)
		cat_row.add_child(cb)

	var sel_cat: Dictionary = data.categories_by_id.get(_rd_selected_cat, avail_cats[0] if not avail_cats.is_empty() else {})
	if not sel_cat.is_empty():
		var dims: Array = sel_cat.get("dims", [])
		var info_l: Label = Label.new()
		info_l.text = "选中赛道：【%s】 | 经费 %s | 预计 %d 个月 | 基准单价 ¥%d | 全国基准容量 %d 套" % [
			String(sel_cat["name"]), ThemeFactory.fmt_money(int(sel_cat["dev_cost"])), int(sel_cat["dev_months"]),
			int(sel_cat["base_unit_price"]), int(sel_cat["market_cap_base"])
		]
		cv.add_child(info_l)

		var dim_box: HBoxContainer = HBoxContainer.new()
		dim_box.add_theme_constant_override("separation", 12)
		cv.add_child(dim_box)
		for i in range(mini(3, dims.size())):
			var d_it: Dictionary = dims[i]
			var dl: Label = Label.new()
			dl.text = "%s（市场权重 %d / 投入 %d）" % [String(d_it["name"]), int(d_it["weight"]), int(_rd_focus[i])]
			dim_box.add_child(dl)

		var launch_row: HBoxContainer = HBoxContainer.new()
		launch_row.add_theme_constant_override("separation", 10)
		cv.add_child(launch_row)
		_rd_name_edit = LineEdit.new()
		_rd_name_edit.placeholder_text = "输入自定义产品名称（留空自动命名）"
		_rd_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		launch_row.add_child(_rd_name_edit)

		var go_btn: Button = Button.new()
		go_btn.text = "立项研发（投入 %s）" % ThemeFactory.fmt_money(int(sel_cat["dev_cost"]))
		ThemeFactory.style_accent_button(go_btn, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
		go_btn.pressed.connect(func() -> void:
			var nm: String = _rd_name_edit.text if _rd_name_edit != null else ""
			_notify_result(OperationsSim.start_project(state, data, int(sel_cat["id"]), nm, _rd_focus))
		)
		launch_row.add_child(go_btn)


# ------------------------------------------------------------------------------
# 4. 传奇人才招聘与调薪面板
# ------------------------------------------------------------------------------
func _render_talent_panel() -> void:
	_title_lbl.text = "👥 传奇人才市场与团队管理（%d / %d 工位）" % [state.staff.size(), EstateSim.total_staff_capacity(state)]
	var my_h: Label = Label.new()
	my_h.text = "在职团队（月薪总计 %s）" % ThemeFactory.fmt_money(TalentSim.total_monthly_payroll(state))
	my_h.add_theme_font_size_override("font_size", 15)
	_body_box.add_child(my_h)

	if state.staff.is_empty():
		var e: Label = Label.new()
		e.text = "尚未招募员工，建议优先签下在野名将（如裘伯钧、雷君）迅速启动研发与销售！"
		e.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
		_body_box.add_child(e)
	else:
		for m in state.staff:
			var tid: int = int(m["id"])
			var loy: int = int(m["loyalty"])
			var pc: PanelContainer = _make_card_row(Color("#FEF2F2") if loy < 60 else Color("#ECFDF5"))
			_body_box.add_child(pc)
			var hb: HBoxContainer = HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			pc.add_child(hb)
			var lb: Label = Label.new()
			lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lb.text = "%s%s（%s） | 技术 %d / 商务 %d | 忠诚 %d | 月薪 ¥%d" % [
				"★ " if bool(m["legendary"]) else "", String(m["name"]),
				String(TalentSim.ROOM_LABELS.get(String(m["room"]), "研发室")),
				int(m["tech_skill"]), int(m["biz_skill"]), loy, int(m["monthly_salary"])
			]
			hb.add_child(lb)
			var b_raise: Button = Button.new()
			b_raise.text = "加薪稳军心(+14忠诚)"
			ThemeFactory.style_accent_button(b_raise, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			b_raise.pressed.connect(func() -> void: _notify_result(TalentSim.raise_salary(state, tid, 0.2)))
			hb.add_child(b_raise)
			var next_room: String = "sales" if String(m["room"]) == "lab" else "lab"
			var b_move: Button = Button.new()
			b_move.text = "调往" + String(TalentSim.ROOM_LABELS[next_room])
			b_move.pressed.connect(func() -> void: _notify_result(TalentSim.reassign_room(state, tid, next_room)))
			hb.add_child(b_move)

	var pool_h: Label = Label.new()
	pool_h.text = "中关村人才库（在野名人直接签约 · 友商名将可高薪挖角）"
	pool_h.add_theme_font_size_override("font_size", 15)
	_body_box.add_child(pool_h)

	var cands: Array = TalentSim.available_candidates(state, data)
	for i in range(mini(18, cands.size())):
		var c: Dictionary = cands[i]
		var cid: int = int(c["id"])
		var is_free: bool = bool(c["free_agent"])
		var fee: int = int(c["monthly_salary"]) if is_free else int(c["poach_fee"])
		var pc2: PanelContainer = _make_card_row()
		_body_box.add_child(pc2)
		var hb2: HBoxContainer = HBoxContainer.new()
		hb2.add_theme_constant_override("separation", 8)
		pc2.add_child(hb2)
		var lb2: Label = Label.new()
		lb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb2.text = "%s%s（%d岁·%s） | 技术 %d / 商务 %d | 忠诚 %d | 月薪 ¥%d（签约 %s）" % [
			"★ " if bool(c["legendary"]) else "", String(c["name"]), int(c["age"]),
			"在野可直招" if is_free else "友商在职·挖角",
			int(c["tech_skill"]), int(c["biz_skill"]), int(c["loyalty"]),
			int(c["monthly_salary"]), ThemeFactory.fmt_money(fee)
		]
		hb2.add_child(lb2)
		var b_lab: Button = Button.new()
		b_lab.text = "招入研发室"
		ThemeFactory.style_accent_button(b_lab, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		b_lab.pressed.connect(func() -> void: _notify_result(TalentSim.hire_talent(state, data, cid, "lab")))
		hb2.add_child(b_lab)
		var b_sal: Button = Button.new()
		b_sal.text = "招入销售部"
		ThemeFactory.style_accent_button(b_sal, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
		b_sal.pressed.connect(func() -> void: _notify_result(TalentSim.hire_talent(state, data, cid, "sales")))
		hb2.add_child(b_sal)


# ------------------------------------------------------------------------------
# 5. 经营月报与财务还款面板
# ------------------------------------------------------------------------------
func _render_report_panel() -> void:
	_title_lbl.text = "📊 经营月报、财务风控与中关村竞争格局"
	var fin_card: PanelContainer = _make_card_row(Color("#FFFBEB") if state.debt > 0 else Color("#ECFDF5"))
	_body_box.add_child(fin_card)
	var fv: VBoxContainer = VBoxContainer.new()
	fin_card.add_child(fv)
	var fl: Label = Label.new()
	fl.text = "现金 %s  |  净资产 %s  |  累计营收 %s  |  剩余负债 %s（月息 %.1f%%）" % [
		ThemeFactory.fmt_money(state.cash), ThemeFactory.fmt_money(state.net_worth(data)),
		ThemeFactory.fmt_money(state.total_revenue), ThemeFactory.fmt_money(state.debt), state.debt_monthly_rate * 100.0
	]
	fv.add_child(fl)
	if state.debt > 0:
		var rrow: HBoxContainer = HBoxContainer.new()
		fv.add_child(rrow)
		for amt in [10000, 50000, state.debt]:
			var rb: Button = Button.new()
			rb.text = "偿还 %s" % ThemeFactory.fmt_money(mini(amt, state.debt))
			ThemeFactory.style_accent_button(rb, ThemeFactory.COL_RED, Color("#DC2626"))
			var pay_v: int = amt
			rb.pressed.connect(func() -> void: _notify_result(TurnEngine.repay_debt(state, pay_v)))
			rrow.add_child(rb)

	var h_title: Label = Label.new()
	h_title.text = "近期月度现金流记录（最近 12 个月）"
	h_title.add_theme_font_size_override("font_size", 15)
	_body_box.add_child(h_title)
	if state.history.is_empty():
		var e: Label = Label.new()
		e.text = "尚未完成首月结算，点击右下角【下一月】查看月度经营报表。"
		e.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
		_body_box.add_child(e)
	else:
		var start_i: int = maxi(0, state.history.size() - 12)
		for i in range(state.history.size() - 1, start_i - 1, -1):
			var rec: Dictionary = state.history[i]
			var pc: PanelContainer = _make_card_row()
			_body_box.add_child(pc)
			var lb: Label = Label.new()
			var net_v: int = int(rec["net_delta"])
			lb.text = "%s  |  门店营收 %s（%d台）  |  固定支出 -%s  |  净变动 %s%s  |  期末现金 %s" % [
				String(rec["date"]), ThemeFactory.fmt_money(int(rec["revenue"])), int(rec["units"]),
				ThemeFactory.fmt_money(int(rec["fixed_cost"])), "+" if net_v >= 0 else "",
				ThemeFactory.fmt_money(net_v), ThemeFactory.fmt_money(int(rec["cash_end"]))
			]
			lb.add_theme_color_override("font_color", ThemeFactory.COL_GREEN_DARK if net_v >= 0 else ThemeFactory.COL_RED)
			pc.add_child(lb)
