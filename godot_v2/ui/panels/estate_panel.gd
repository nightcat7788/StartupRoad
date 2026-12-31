class_name EstatePanel
extends RefCounted

# 详情页和地图抽屉使用相同的成交后费率。租转买不会重复计算已在产的工厂。
static func purchase_hint(state: GameState, lm: Dictionary, site: Dictionary) -> String:
	var hint := EmpireView.property_note(state, lm, site)
	var bid := EstateSim.property_bid_hint(state, lm, site)
	if not bid.is_empty():
		hint += ("\n" if not hint.is_empty() else "") + bid
	if site.get("mode", "rent") != "rent" or EstateSim.is_vacant_plot(lm) or not EstateSim.is_landmark_open(lm, state.year):
		return hint
	var factory := int(site.is_empty() and lm.get("zone_type") == "factory" and lm.get("city", "zgc") != "sv")
	var rate := TurnEngine.group_admin_rate(state, 1, 0, factory)
	if rate > 0:
		if not hint.is_empty():
			hint += "\n"
		hint += "买断后集团管理共分摊当月正经营结余的 %.1f%%，亏损免收。" % (rate * 100.0)
	if factory > 0:
		var rental := TurnEngine.group_admin_rate(state, 0, 0, 1)
		if rental > TurnEngine.group_admin_rate(state):
			hint += "租作工厂后分摊 %.1f%%。" % (rental * 100.0)
	var tax := TurnEngine.expansion_tax_reserve(state)
	if tax > 0:
		var remaining := state.cash - EstateSim.property_quote(state, lm, site)
		if remaining >= 0 and remaining < tax:
			hint += "买断后现金不足以支付预计年税 %s。" % ThemeFactory.fmt_compact_money(tax)
	return hint

static var _selected_lm_id: int = -1
static var _narrow_detail_active: bool = false
static var _island_filter: String = "all"
static var _build_rush_mode: bool = false
static var _list_scroll_y: int = 0
static var _last_split_h: float = 480.0


static func reset_view_state() -> void:
	_selected_lm_id = -1
	_narrow_detail_active = false
	_island_filter = "all"
	_build_rush_mode = false
	_list_scroll_y = 0
	_last_split_h = 480.0


static func _island_key(lm_id: int) -> String:
	if lm_id in [22, 23, 26, 27, 28]:
		return "wudaokou"
	if lm_id in [24, 29, 30, 31, 32, 35]:
		return "shangdi"
	if lm_id in [25, 33, 34]:
		return "yongfeng"
	return "main"


static func _island_label(lm_id: int) -> String:
	match _island_key(lm_id):
		"wudaokou":
			return "五道口岛"
		"shangdi":
			return "上地岛"
		"yongfeng":
			return "永丰岛"
	return "主岛"


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	active_tab: int,
	on_tab: Callable,
	on_notify: Callable,
	on_map_landmark: Callable
) -> void:
	var open_lms: Array = []
	var open_vacant_avail: Array = []
	var own_lms: Array = []
	var built_lms: Array = []
	var city_lms: Array = data.landmarks_for_city(state.active_city)
	var seen_own: Dictionary = {}
	for lm_raw in city_lms:
		var lm: Dictionary = lm_raw as Dictionary
		if EstateSim.is_landmark_open(lm, state.year):
			open_lms.append(lm)
			var lm_id_c: int = int(lm["id"])
			var own_c: Dictionary = EstateSim.get_site_by_landmark(state, lm_id_c)
			var is_vac_c: bool = EstateSim.is_vacant_plot(lm)
			if not own_c.is_empty():
				own_lms.append(lm)
				seen_own[lm_id_c] = true
			if is_vac_c and (own_c.is_empty() or String(own_c.get("mode", "")) == "land_only"):
				open_vacant_avail.append(lm)
			elif not is_vac_c:
				built_lms.append(lm)
	# 「我方资产」始终合并另一城市（硅谷/中关村）已持据点，确保双城资产全可见
	for s_all in state.owned_sites:
		var lid_a: int = int((s_all as Dictionary).get("landmark_id", -1))
		if seen_own.has(lid_a) or EstateSim.is_site_inactive(String((s_all as Dictionary).get("mode", "rent"))):
			continue
		if data.landmarks_by_id.has(lid_a):
			own_lms.append(data.landmarks_by_id[lid_a])
			seen_own[lid_a] = true

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var compact_w: bool = vp_w < 1120.0

	body.add_child(_build_pulse_bar(state, data, open_lms.size(), open_vacant_avail.size(), compact_w))

	var tab_items: Array = [
		{"id": 0, "label": "全部开放 (%d)" % open_lms.size(), "icon": "estate"},
		{"id": 1, "label": "待拍/待建空地 (%d)" % open_vacant_avail.size(), "icon": "estate", "accent": ThemeFactory.COL_GOLD},
		{"id": 2, "label": "我方资产 (%d)" % own_lms.size(), "icon": "company"},
		{"id": 3, "label": "成熟写字楼 (%d)" % built_lms.size(), "icon": "estate"},
	]
	body.add_child(UiWidgets.make_segmented_tab_bar(tab_items, active_tab, func(sel_id: Variant) -> void:
		_narrow_detail_active = false
		_list_scroll_y = 0
		on_tab.call(int(sel_id))
	, ThemeFactory.COL_PRIMARY))

	var base_lms: Array = open_lms
	if active_tab == 1:
		base_lms = open_vacant_avail
	elif active_tab == 2:
		base_lms = own_lms
	elif active_tab == 3:
		base_lms = built_lms

	var display_lms: Array = []
	for lm_d_raw in base_lms:
		var lm_d: Dictionary = lm_d_raw as Dictionary
		if _island_filter == "all" or _island_key(int(lm_d["id"])) == _island_filter:
			display_lms.append(lm_d)

	var rerender: Callable = func(keep_scroll: bool) -> void:
		_rerender_in_place(body, state, data, active_tab, on_tab, on_notify, on_map_landmark, keep_scroll)

	var split: Dictionary = UiWidgets.make_master_detail_split(
		vp_w,
		_narrow_detail_active,
		func() -> void:
			_narrow_detail_active = false
			rerender.call(true),
		0.38,
		470.0,
		"EstateMasterDetail"
	)
	var split_root: Control = split["root"] as Control
	var left_vbox: VBoxContainer = split["left_vbox"] as VBoxContainer
	var right_vbox: VBoxContainer = split["right_vbox"] as VBoxContainer
	var left_scroll: ScrollContainer = split["left_scroll"] as ScrollContainer
	var is_narrow: bool = bool(split["is_narrow"])
	body.add_child(split_root)

	# 左栏顶部筛选 + 批量操作条
	left_vbox.add_child(_build_left_toolbar(state, data, base_lms, on_notify, on_map_landmark, rerender))

	if display_lms.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_empty_state(
			"当前分类暂无地块",
			"随着年代推进将陆续挂牌更多中关村与三大新区储备空地与写字楼（全图共 %d 处地标）。" % data.landmarks.size(),
			"estate"
		)
		left_vbox.add_child(empty_c)
		right_vbox.add_child(UiWidgets.make_empty_state(
			"暂无选中地标",
			"请切换上方分类或岛区筛选以查看可入驻写字楼与储备空地。",
			"estate"
		))
		return

	# 确保选中 ID 有效
	var sel_idx: int = -1
	for idx in range(display_lms.size()):
		if int((display_lms[idx] as Dictionary)["id"]) == _selected_lm_id:
			sel_idx = idx
			break
	if sel_idx < 0:
		sel_idx = 0
		_selected_lm_id = int((display_lms[0] as Dictionary)["id"])

	# 左 38% 极简清单
	var selected_row: Control = null
	for i in range(display_lms.size()):
		var lm_row: Dictionary = display_lms[i] as Dictionary
		var row_ctrl: PanelContainer = _build_left_row(lm_row, state, data, i == sel_idx, is_narrow, compact_w, rerender)
		left_vbox.add_child(row_ctrl)
		if i == sel_idx:
			selected_row = row_ctrl

	# 右 62% 独立滚动检视器
	var sel_lm: Dictionary = display_lms[sel_idx] as Dictionary
	_render_detail_inspector(right_vbox, sel_lm, state, data, on_notify, on_map_landmark, rerender, compact_w)

	var ids_snapshot: Array[int] = []
	for lm_s_raw in display_lms:
		ids_snapshot.append(int((lm_s_raw as Dictionary)["id"]))
	UiWidgets.register_master_nav(func(delta: int) -> bool:
		if ids_snapshot.size() <= 1:
			return false
		var cur_i: int = ids_snapshot.find(_selected_lm_id)
		if cur_i < 0:
			cur_i = 0
		var nxt_i: int = clampi(cur_i + delta, 0, ids_snapshot.size() - 1)
		if nxt_i == cur_i:
			return false
		_selected_lm_id = ids_snapshot[nxt_i]
		if not is_narrow:
			_narrow_detail_active = false
		AudioSynth.play_ui("click")
		rerender.call(true)
		return true
	)

	if is_instance_valid(left_scroll):
		var saved_sy: int = _list_scroll_y
		left_scroll.set_deferred("scroll_vertical", saved_sy)
		if selected_row != null:
			left_scroll.call_deferred("ensure_control_visible", selected_row)


static func _rerender_in_place(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	active_tab: int,
	on_tab: Callable,
	on_notify: Callable,
	on_map_landmark: Callable,
	keep_scroll: bool
) -> void:
	if not is_instance_valid(body):
		return
	var old_split: Node = body.find_child("EstateMasterDetail", true, false)
	if old_split is Control and (old_split as Control).custom_minimum_size.y > 260.0:
		_last_split_h = (old_split as Control).custom_minimum_size.y
	if keep_scroll:
		var old_lscroll: Node = body.find_child("MasterLeftScroll", true, false)
		if old_lscroll is ScrollContainer:
			_list_scroll_y = (old_lscroll as ScrollContainer).scroll_vertical
	else:
		_list_scroll_y = 0

	UiWidgets.clear_master_nav()
	UiWidgets.clear_children_safe(body)
	render(body, state, data, active_tab, on_tab, on_notify, on_map_landmark)
	var new_split: Node = body.find_child("EstateMasterDetail", true, false)
	if new_split is Control:
		(new_split as Control).custom_minimum_size.y = _last_split_h
	UiWidgets.strip_button_focus(body)
	if ThemeFactory.touch_mode_active:
		UiWidgets.enforce_touch_targets(body)


static func _build_pulse_bar(
	state: GameState,
	data: DataLoader,
	open_cnt: int,
	vacant_cnt: int,
	compact_w: bool = false
) -> PanelContainer:
	var bar: PanelContainer = PanelContainer.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 12, 7))
	var box_container: Container = null
	if compact_w:
		var gc: GridContainer = GridContainer.new()
		gc.columns = 2
		gc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gc.add_theme_constant_override("h_separation", 14)
		gc.add_theme_constant_override("v_separation", 6)
		box_container = gc
	else:
		var hb: HBoxContainer = HBoxContainer.new()
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_theme_constant_override("separation", 10)
		box_container = hb
	bar.add_child(box_container)

	var seats_used: int = state.staff.size()
	var seats_cap: int = EstateSim.total_staff_capacity(state)
	var rent_out: int = EstateSim.total_monthly_rent(state)
	var rent_in: int = EstateSim.total_owned_rental_income(state, data)

	var city := EmpireSim.city(state, data)
	var cells: Array = [
		{"k": "待拍/待建空地", "v": "%d 块" % vacant_cnt, "c": ThemeFactory.COL_AMBER_HOVER},
		{"k": "中关村影响力 %d%%" % city.influence, "v": "自有 %d 栋 · 主导 %d 区" % [city.owned, city.controlled], "c": ThemeFactory.COL_PRIMARY} if state.active_city == "zgc" else {"k":"已入驻/已开放", "v":"%d / %d 处" % [state.owned_sites.size(), open_cnt], "c":ThemeFactory.COL_PRIMARY},
		{"k": "办公工位", "v": "%d / %d 人" % [seats_used, seats_cap], "c": ThemeFactory.COL_RED_DARK if seats_used >= seats_cap else ThemeFactory.COL_TEXT},
		{"k": "月租支出/余层收租", "v": "%s / +%s" % [ThemeFactory.fmt_compact_money(rent_out), ThemeFactory.fmt_compact_money(rent_in)], "c": ThemeFactory.COL_GREEN_DARK},
	]
	UiWidgets.add_metric_cells(box_container, cells, not compact_w)
	return bar


static func _build_left_toolbar(
	state: GameState,
	data: DataLoader,
	base_lms: Array,
	on_notify: Callable,
	on_map_landmark: Callable,
	rerender: Callable
) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var counts: Dictionary = {"all": base_lms.size(), "main": 0, "wudaokou": 0, "shangdi": 0, "yongfeng": 0}
	for lm_raw in base_lms:
		var k: String = _island_key(int((lm_raw as Dictionary)["id"]))
		counts[k] = int(counts.get(k, 0)) + 1

	var opt: OptionButton = OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.fit_to_longest_item = false
	opt.clip_text = true
	opt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	opt.custom_minimum_size = Vector2(96.0, ThemeFactory.eff_btn_height(28.0))
	opt.add_theme_font_override("font", ThemeFactory.get_bold_font())
	opt.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	ThemeFactory.style_ghost_button(opt, ThemeFactory.COL_TEXT_SUB, 8)
	var isl_defs: Array = [
		{"id": "all", "label": "全部岛区 (%d)" % int(counts["all"])},
		{"id": "main", "label": "主岛 (%d)" % int(counts["main"])},
		{"id": "wudaokou", "label": "五道口岛 (%d)" % int(counts["wudaokou"])},
		{"id": "shangdi", "label": "上地岛 (%d)" % int(counts["shangdi"])},
		{"id": "yongfeng", "label": "永丰岛 (%d)" % int(counts["yongfeng"])},
	]
	var sel_opt_idx: int = 0
	for idx in range(isl_defs.size()):
		var d: Dictionary = isl_defs[idx] as Dictionary
		opt.add_item(String(d["label"]), idx)
		opt.set_item_metadata(idx, String(d["id"]))
		if String(d["id"]) == _island_filter:
			sel_opt_idx = idx
	opt.selected = sel_opt_idx
	opt.item_selected.connect(func(picked_idx: int) -> void:
		_island_filter = String(opt.get_item_metadata(picked_idx))
		_narrow_detail_active = false
		AudioSynth.play_ui("click")
		rerender.call(false)
	)
	UiWidgets.attach_crisp_popup(opt, ThemeFactory.COL_PRIMARY)
	row.add_child(opt)

	var best_mgr: Dictionary = TalentSim.best_store_manager(state)
	var vacant_mgr_sites: Array = []
	for s_raw in state.owned_sites:
		var s_d: Dictionary = s_raw as Dictionary
		var s_mode: String = String(s_d.get("mode", ""))
		var s_role: String = String(s_d.get("role", ""))
		if not EstateSim.is_site_inactive(s_mode) and (s_role == "store" or s_role == "hq"):
			if EstateSim.get_site_manager(state, s_d).is_empty():
				vacant_mgr_sites.append(s_d)

	var batch_items: Array = [
		{"id": "loc_store", "label": "定位可租/建【专卖卖场】→"},
		{"id": "loc_lab", "label": "定位可租/建【研发中心】→"},
		{"id": "loc_factory", "label": "定位可租/建【生产工厂】→"},
		{"separator": true, "label": "据点管理"},
		{
			"id": "assign_mgr",
			"label": "派最佳店长至首个空缺 (%d处待填)" % vacant_mgr_sites.size(),
			"disabled": vacant_mgr_sites.is_empty() or best_mgr.is_empty(),
		},
	]
	var mb: MenuButton = UiWidgets.make_batch_menu_button(
		"批量操作 ▾",
		batch_items,
		func(picked_id: String) -> void:
			match picked_id:
				"loc_store":
					var tgt_s: Dictionary = resolve_map_target_for_role(state, data, "store", true)
					on_map_landmark.call(int(tgt_s.get("landmark_id", -1)), String(tgt_s.get("hint", "")))
				"loc_lab":
					var tgt_l: Dictionary = resolve_map_target_for_role(state, data, "lab", true)
					on_map_landmark.call(int(tgt_l.get("landmark_id", -1)), String(tgt_l.get("hint", "")))
				"loc_factory":
					var tgt_f: Dictionary = resolve_map_target_for_role(state, data, "factory", false)
					on_map_landmark.call(int(tgt_f.get("landmark_id", -1)), String(tgt_f.get("hint", "")))
				"assign_mgr":
					var bm_id: int = int(best_mgr.get("id", -1))
					if bm_id >= 0 and not vacant_mgr_sites.is_empty():
						var first_lid: int = int((vacant_mgr_sites[0] as Dictionary).get("landmark_id", -1))
						on_notify.call(EstateSim.assign_site_manager(state, first_lid, bm_id), "click")
	, ThemeFactory.COL_PRIMARY, "EstateBatchBtn")
	row.add_child(mb)
	return row


static func _build_left_row(
	lm: Dictionary,
	state: GameState,
	data: DataLoader,
	is_selected: bool,
	is_narrow: bool,
	compact_w: bool,
	rerender: Callable
) -> PanelContainer:
	var lm_id: int = int(lm["id"])
	var owned: Dictionary = EstateSim.get_site_by_landmark(state, lm_id)
	var is_in: bool = not owned.is_empty()
	var is_vac: bool = EstateSim.is_vacant_plot(lm)
	var is_land_only: bool = is_in and String(owned.get("mode", "")) == "land_only"
	var is_con: bool = is_in and String(owned.get("mode", "")) == "constructing"
	var rv_ov: Dictionary = RivalAiSim.get_rival_site(state, lm_id)

	var acc: Color = (ThemeFactory.COL_GOLD if is_con else ThemeFactory.COL_GREEN) if is_in else (ThemeFactory.COL_GOLD if is_vac else ThemeFactory.COL_PRIMARY)
	var tex: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm, String(owned.get("role", "")) if (is_in and not is_land_only) else "")

	var status_txt: String = ""
	var status_bg: Color = ThemeFactory.COL_SURFACE_ALT
	var status_fg: Color = ThemeFactory.COL_TEXT_SUB
	if is_con:
		status_txt = ("在建·%d月" if compact_w else "在建 · 剩%d月") % int(owned.get("build_months_left", 1))
		status_bg = ThemeFactory.COL_AMBER_SOFT
		status_fg = ThemeFactory.COL_AMBER_HOVER
	elif is_land_only:
		status_txt = "囤地·待建" if compact_w else "我方囤地 · 待建"
		status_bg = ThemeFactory.COL_AMBER_SOFT
		status_fg = ThemeFactory.COL_AMBER_HOVER
	elif is_in:
		var in_tag: String = ("自建" if compact_w else "自建产权") if is_vac else (("产权" if compact_w else "自有产权") if String(owned.get("mode", "")) == "owned" else (("合租" if compact_w else "同楼合租") if not rv_ov.is_empty() else ("入驻" if compact_w else "已入驻")))
		status_txt = "Lv.%d·%s" % [int(owned["level"]), in_tag] if compact_w else "Lv.%d · %s" % [int(owned["level"]), in_tag]
		status_bg = ThemeFactory.COL_GREEN_SOFT
		status_fg = ThemeFactory.COL_GREEN_DARK
	elif is_vac:
		status_txt = "待拍空地"
		status_bg = ThemeFactory.COL_AMBER_SOFT
		status_fg = ThemeFactory.COL_AMBER_HOVER
	else:
		status_txt = "同楼可租" if not rv_ov.is_empty() else "空置可租"
		status_bg = ThemeFactory.COL_AMBER_SOFT if not rv_ov.is_empty() else ThemeFactory.COL_PRIMARY_SOFT
		status_fg = ThemeFactory.COL_AMBER_HOVER if not rv_ov.is_empty() else ThemeFactory.COL_PRIMARY

	var b2_txt: String = ""
	var b2_bg: Color = Color(0, 0, 0, 0)
	var b2_fg: Color = Color(0, 0, 0, 0)
	var isl_tag: String = _island_label(lm_id)
	var sub_txt: String = isl_tag
	if is_in:
		var usage_key: String = String(owned.get("role", ""))
		if usage_key == "land":
			var tgt_role: String = String(owned.get("target_role", ""))
			usage_key = tgt_role if not tgt_role.is_empty() else "land"
		if EstateSim.ROLE_LABELS.has(usage_key):
			var u_cols: Array = _usage_chip_colors(usage_key)
			b2_txt = String(EstateSim.ROLE_LABELS[usage_key])
			b2_bg = u_cols[0]
			b2_fg = u_cols[1]
	else:
		sub_txt = "%s · %d层" % [isl_tag, int(lm.get("floors", 1))]

	var kpi_txt: String = ""
	var kpi_col: Color = ThemeFactory.COL_TEXT
	var cur_r: int = EstateSim.current_rent(lm, state.year)
	var cur_b := EstateSim.property_quote(state, lm, owned)
	if is_con:
		var tot_c: int = maxi(1, int(owned.get("build_months_total", 9)))
		var done_c: int = maxi(0, tot_c - int(owned.get("build_months_left", 1)))
		kpi_txt = "%d%%" % clampi(int(round(float(done_c) * 100.0 / float(tot_c))), 5, 99)
		kpi_col = ThemeFactory.COL_AMBER_HOVER
	elif is_land_only:
		kpi_txt = ThemeFactory.fmt_compact_money(cur_b)
		kpi_col = ThemeFactory.COL_GOLD_DARK
	elif is_in and String(owned.get("mode", "")) == "owned":
		var r_bd: Dictionary = EstateSim.site_monthly_rental_breakdown(state, data, owned)
		kpi_txt = "+%s/月" % ThemeFactory.fmt_compact_money(int(r_bd["total"]))
		kpi_col = ThemeFactory.COL_GREEN_DARK
	elif is_in and String(owned.get("mode", "")) == "rent":
		var contract_r: int = int(owned.get("monthly_rent", cur_r))
		kpi_txt = "-%s/月" % ThemeFactory.fmt_compact_money(contract_r)
		kpi_col = ThemeFactory.COL_PRIMARY
	elif is_vac:
		kpi_txt = ThemeFactory.fmt_compact_money(cur_b)
		kpi_col = ThemeFactory.COL_AMBER_HOVER
	else:
		kpi_txt = "%s/月" % ThemeFactory.fmt_compact_money(cur_r)
		kpi_col = ThemeFactory.COL_AGENCY_DARK

	var cap_id: int = lm_id
	return UiWidgets.make_master_list_row(
		String(lm["name"]),
		status_txt,
		status_bg,
		status_fg,
		kpi_txt,
		kpi_col,
		is_selected,
		func() -> void:
			_selected_lm_id = cap_id
			if is_narrow:
				_narrow_detail_active = true
			rerender.call(true),
		tex,
		sub_txt,
		acc,
		b2_txt,
		b2_bg,
		b2_fg
	)


static func _render_detail_inspector(
	right_vbox: VBoxContainer,
	lm: Dictionary,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_map_landmark: Callable,
	rerender: Callable,
	compact_w: bool = false
) -> void:
	var lm_id: int = int(lm["id"])
	var owned: Dictionary = EstateSim.get_site_by_landmark(state, lm_id)
	var is_in: bool = not owned.is_empty()
	var is_vac: bool = EstateSim.is_vacant_plot(lm)
	var is_land_only: bool = is_in and String(owned.get("mode", "")) == "land_only"
	var is_con: bool = is_in and String(owned.get("mode", "")) == "constructing"
	var own_mode: String = String(owned.get("mode", "")) if is_in else ""
	var rv_ov: Dictionary = RivalAiSim.get_rival_site(state, lm_id)
	var cur_r: int = EstateSim.current_rent(lm, state.year)
	var cur_b := EstateSim.property_quote(state, lm, owned)
	var cur_bc: int = EstateSim.current_build_cost(lm, state.year)
	var isl_tag: String = _island_label(lm_id)
	var b_tex: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm, String(owned.get("role", "")) if (is_in and not is_land_only) else "")

	# 1. 头图与身份铭牌
	var hdr_card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(
		(ThemeFactory.COL_GOLD if is_con else ThemeFactory.COL_GREEN) if is_in else (ThemeFactory.COL_GOLD if is_vac else ThemeFactory.COL_PRIMARY),
		ThemeFactory.COL_SURFACE_RAISED, false, 12, 10
	)
	right_vbox.add_child(hdr_card)
	var hdr_hb: HBoxContainer = HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 12)
	hdr_card.add_child(hdr_hb)

	var thumb_box: PanelContainer = PanelContainer.new()
	thumb_box.custom_minimum_size = Vector2(84.0, 76.0) if compact_w else Vector2(104.0, 92.0)
	thumb_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	thumb_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(
		ThemeFactory.COL_SURFACE_SAGE if is_vac else ThemeFactory.COL_SURFACE_AGENCY,
		ThemeFactory.COL_BORDER_LIGHT, 10, 1, 4, 4
	))
	if b_tex != null:
		var b_tr: TextureRect = TextureRect.new()
		b_tr.texture = b_tex
		b_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		b_tr.custom_minimum_size = Vector2(76.0, 68.0) if compact_w else Vector2(96.0, 84.0)
		if is_vac and (not is_in or is_land_only):
			b_tr.modulate = Color(1.0, 1.0, 1.0, 0.78)
		thumb_box.add_child(b_tr)
	hdr_hb.add_child(thumb_box)

	var hdr_v: VBoxContainer = VBoxContainer.new()
	hdr_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_v.add_theme_constant_override("separation", 6)
	hdr_hb.add_child(hdr_v)
	var lm_title_lbl: Label = UiWidgets.make_label(String(lm["name"]), ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true)
	lm_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lm_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr_v.add_child(lm_title_lbl)

	var badges: HFlowContainer = HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 6)
	badges.add_theme_constant_override("v_separation", 4)
	hdr_v.add_child(badges)
	badges.add_child(UiWidgets.make_badge(isl_tag, ThemeFactory.COL_SURFACE_AGENCY if lm_id >= 22 else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_AGENCY_DARK if lm_id >= 22 else ThemeFactory.COL_TEXT_SUB))
	badges.add_child(UiWidgets.make_badge("%d层 · 坐标(%d,%d)" % [int(lm.get("floors", 1)), int(lm.get("col", 0)), int(lm.get("row", 0))], ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
	if is_in:
		var usage_key: String = String(owned.get("role", ""))
		if usage_key == "land":
			var tgt_role: String = String(owned.get("target_role", ""))
			usage_key = tgt_role if not tgt_role.is_empty() else "land"
		if EstateSim.ROLE_LABELS.has(usage_key):
			var u_cols: Array = _usage_chip_colors(usage_key)
			badges.add_child(UiWidgets.make_badge(String(EstateSim.ROLE_LABELS[usage_key]), u_cols[0], u_cols[1]))
	if is_con:
		badges.add_child(UiWidgets.make_badge("在建 · 剩%d月" % int(owned.get("build_months_left", 1)), ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
	elif is_land_only:
		badges.add_child(UiWidgets.make_badge("我方囤地 · 待建", ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
	elif is_in:
		var in_tag: String = "自建产权" if is_vac else ("同楼合租" if not rv_ov.is_empty() else "已入驻")
		badges.add_child(UiWidgets.make_badge("Lv.%d · %s" % [int(owned["level"]), in_tag], ThemeFactory.COL_GREEN, Color.WHITE))
	elif is_vac:
		badges.add_child(UiWidgets.make_badge("待拍空地 · %s" % String(lm.get("zone_label", "储备地")), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	else:
		var rent_tag: String = "同楼可租 · %d层" % int(lm["floors"]) if not rv_ov.is_empty() else "空置可租 · %d层" % int(lm["floors"])
		badges.add_child(UiWidgets.make_badge(rent_tag, ThemeFactory.COL_AMBER_SOFT if not rv_ov.is_empty() else ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_AMBER_HOVER if not rv_ov.is_empty() else ThemeFactory.COL_PRIMARY))

	# 2. 核心指标槽
	if is_con:
		var tot_c: int = maxi(1, int(owned.get("build_months_total", 9)))
		var rem_c: int = int(owned.get("build_months_left", 1))
		var done_c: int = maxi(0, tot_c - rem_c)
		var pct_c: int = clampi(int(round(float(done_c) * 100.0 / float(tot_c))), 5, 99)
		var tgt_c: String = String(EstateSim.ROLE_LABELS.get(String(owned.get("target_role", "hq")), "大厦"))
		var con_pb: ProgressBar = ProgressBar.new()
		con_pb.max_value = 100.0
		con_pb.value = float(pct_c)
		con_pb.show_percentage = false
		con_pb.custom_minimum_size = Vector2(0, 9)
		con_pb.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 4, 1, 0, 0))
		con_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY, Color(0, 0, 0, 0), 4, 0, 0, 0))
		right_vbox.add_child(con_pb)
		right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "建设业态", "value": tgt_c, "color": ThemeFactory.COL_PRIMARY},
			{"label": "施工进度", "value": "%d%% (%d/%d月)" % [pct_c, done_c, tot_c], "color": ThemeFactory.COL_AMBER_HOVER},
			{"label": "竣工倒计时", "value": "剩 %d 个月" % rem_c, "color": ThemeFactory.COL_TEXT},
		], true))
	elif is_vac and (not is_in or is_land_only):
		right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "规划层高", "value": "最高 %d 层" % int(lm["floors"]), "color": ThemeFactory.COL_TEXT},
			{"label": "地价估值" if is_land_only else "拍地出让金", "value": ThemeFactory.fmt_compact_money(cur_b), "color": ThemeFactory.COL_AMBER_HOVER},
			{"label": "待建建安造价" if is_land_only else "拍地+建安总投", "value": ThemeFactory.fmt_compact_money(cur_bc if is_land_only else (cur_b + cur_bc)), "color": ThemeFactory.COL_PRIMARY},
		], true))
	elif is_in and own_mode == "owned":
		var r_bd: Dictionary = EstateSim.site_monthly_rental_breakdown(state, data, owned)
		var is_sv_ow: bool = String(owned.get("city", lm.get("city", "zgc"))) == "sv"
		var tn_cnt: int = (owned.get("tenants", []) as Array).size()
		var max_ts: int = int(r_bd.get("max_slots", EstateSim.max_tenant_slots(lm, int(owned.get("level", 1)))))
		var yld_s: String = "%.1f%%" % float(r_bd.get("annual_yield_pct", 0.0))
		var mtg_e: int = EstateSim.site_mortgage_debt(state, owned)
		right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "自有产权 · 已抵押" if mtg_e > 0 else "自有产权", "value": "%d层 · %d工位" % [int(lm["floors"]), int(owned.get("staff_capacity", lm["staff_capacity"]))], "sub": ("银行在押 %s" % ThemeFactory.fmt_compact_money(mtg_e)) if mtg_e > 0 else "", "color": ThemeFactory.COL_AMBER_HOVER if mtg_e > 0 else ThemeFactory.COL_TEXT},
			{"label": "湾区园区" if is_sv_ow else "NPC租客入驻", "value": "基准免租" if is_sv_ow else ("%d / %d 户" % [tn_cnt, max_ts]), "color": ThemeFactory.COL_PRIMARY},
			{"label": "月租金（毛回报%s）" % yld_s, "value": "+%s/月" % ThemeFactory.fmt_compact_money(int(r_bd["total"])), "sub": "湾区园区保底" if is_sv_ow else ("散租 %s + NPC %s" % [ThemeFactory.fmt_compact_money(int(r_bd["base_rent"])), ThemeFactory.fmt_compact_money(int(r_bd["npc_rent"]))]), "color": ThemeFactory.COL_GREEN_DARK},
		], true))
	else:
		var disp_seats: int = int(owned.get("staff_capacity", lm["staff_capacity"])) if is_in else int(lm["staff_capacity"])
		var is_my_lease: bool = is_in and own_mode == "rent"
		var rent_show: int = int(owned.get("monthly_rent", cur_r)) if is_my_lease else cur_r
		right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "标准工位", "value": "%d 人" % disp_seats, "color": ThemeFactory.COL_TEXT},
			{"label": "我方合同月租" if is_my_lease else "%d年承租价" % state.year, "value": "%s/月" % ThemeFactory.fmt_compact_money(rent_show), "color": ThemeFactory.COL_PRIMARY},
			{"label": "整栋买断价", "value": ThemeFactory.fmt_compact_money(cur_b), "color": ThemeFactory.COL_AMBER_HOVER},
		], true))

	var bid_hint := purchase_hint(state, lm, owned)
	if not bid_hint.is_empty():
		var bid_label := UiWidgets.make_label(bid_hint, 12, ThemeFactory.COL_AMBER_HOVER)
		bid_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right_vbox.add_child(bid_label)

	# 3. 满租率 & 客流指数
	if is_in and not is_con:
		var occ_val: String = "—"
		var occ_sub: String = ""
		var occ_col: Color = ThemeFactory.COL_TEXT_SUB
		if own_mode == "owned":
			if String(owned.get("city", lm.get("city", "zgc"))) == "sv":
				occ_val = "园区"
				occ_sub = "硅谷园区享基准月租，不招中关村NPC"
				occ_col = ThemeFactory.COL_PRIMARY
			else:
				var slot_n: int = maxi(1, EstateSim.max_tenant_slots(lm, int(owned.get("level", 1))))
				var tenant_n: int = (owned.get("tenants", []) as Array).size()
				occ_val = "%d%%" % int(round(float(tenant_n) * 100.0 / float(slot_n)))
				occ_sub = "租客席位 %d/%d（Lv.3/5可增席）" % [tenant_n, slot_n]
				occ_col = ThemeFactory.COL_GREEN_DARK if tenant_n >= slot_n else ThemeFactory.COL_AMBER_HOVER
		elif is_land_only:
			occ_sub = "囤地待建 · 尚无楼层可租"
		else:
			occ_sub = "我方租用 · 无对外招租席位"
		var traf_val: String = "—"
		var traf_sub: String = ""
		var traf_col: Color = ThemeFactory.COL_TEXT_SUB
		var lm_zone_e: String = String(lm.get("zone_type", "mixed"))
		var d_info_e: Dictionary = EstateSim.landmark_district_info(lm, state.year)
		if lm_zone_e == "mall":
			var hot_e: bool = bool(d_info_e.get("is_hotspot", false))
			var perk_e: String = String(EstateSim.DISTRICT_META["mall"]["hot_perk"] if hot_e else EstateSim.DISTRICT_META["mall"]["base_perk"])
			var pct_e: int = _extract_pct(perk_e)
			traf_val = "×%.2f" % (1.0 + float(pct_e) / 100.0)
			traf_sub = ("%s · 红利期" if hot_e else "%s · 常态") % String(d_info_e.get("district_name", "商业卖场金三角"))
			traf_col = ThemeFactory.COL_AMBER_HOVER if hot_e else ThemeFactory.COL_PRIMARY
		else:
			traf_sub = "该片区红利：" + String(d_info_e.get("base_perk", ""))
		right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "满租率", "value": occ_val, "sub": occ_sub, "color": occ_col,
				"tooltip": "已入驻商户租客席位 ÷ 整栋可对外招租席位；在租、在建与待开发储备地暂不对外招租"},
			{"label": "客流指数", "value": traf_val, "sub": traf_sub, "color": traf_col,
				"tooltip": "商业卖场片区单座门店的零售需求加成（常态 +10%/座，1984–1997 黄金红利期 +16%/座，全公司合计上限 +24%）"},
		], true))

	# 4. 区位加成与规划用途卡
	right_vbox.add_child(_build_district_card(lm, owned, rv_ov, state))

	# 5. 分层操作控制台
	_render_action_section(right_vbox, lm, owned, state, data, on_notify, on_map_landmark, rerender)


static func _build_district_card(lm: Dictionary, owned: Dictionary, rv_ov: Dictionary, state: GameState) -> PanelContainer:
	var dinfo: Dictionary = EstateSim.landmark_district_info(lm, state.year)
	var is_hot: bool = bool(dinfo.get("is_hotspot", false))
	var pc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)

	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 8)
	vb.add_child(top_h)
	top_h.add_child(UiWidgets.make_badge(
		String(dinfo.get("badge", "核心片区")),
		ThemeFactory.COL_AMBER_SOFT if is_hot else ThemeFactory.COL_AGENCY,
		ThemeFactory.COL_GOLD_DARK if is_hot else Color.WHITE
	))
	var allowed_names: Array[String] = []
	for r_raw in EstateSim.allowed_roles_for_landmark(lm):
		var rk: String = String(r_raw)
		allowed_names.append(String(EstateSim.ROLE_LABELS.get(rk, rk)))
	var role_l: Label = UiWidgets.make_label("规划用途：" + " / ".join(allowed_names), 12, ThemeFactory.COL_TEXT_SUB, true)
	role_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	role_l.clip_text = true
	role_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_h.add_child(role_l)

	var perk_s: String = String(dinfo.get("hotspot_perk", "")) if is_hot else ("红利期：%s" % String(dinfo.get("hotspot_window", "")))
	var p_lbl: Label = UiWidgets.make_label("%s · 常驻：%s" % [perk_s, String(dinfo.get("base_perk", ""))], 12, ThemeFactory.COL_TEXT if is_hot else ThemeFactory.COL_TEXT_SUB)
	p_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(p_lbl)

	if not rv_ov.is_empty():
		var occ_e: Array = RivalAiSim.rival_site_occupants(state, int(lm["id"]))
		var occ_nms_e: Array[String] = []
		for oe_r in occ_e:
			occ_nms_e.append(String((oe_r as Dictionary).get("rival_name", "友商")))
		var rv_txt_e: String = (
			"同楼动态：友商【%s】已入驻（买断整栋产权可清空对方并额外获声望 +3）。" % String(rv_ov.get("rival_name", "友商"))
			if occ_e.size() <= 1
			else "同楼动态：%d/%d 席已入驻【%s】（仍可同楼合租，买断可清场并获声望 +3）。" % [occ_e.size(), EstateSim.max_tenant_slots(lm), "、".join(occ_nms_e)]
		)
		var rv_lbl: Label = UiWidgets.make_label(rv_txt_e, 12, ThemeFactory.COL_RED_DARK, true)
		rv_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(rv_lbl)

	if not owned.is_empty() and String(owned.get("mode", "")) == "owned":
		var tn_list: Array = owned.get("tenants", []) as Array
		if not tn_list.is_empty():
			var tn_names: Array[String] = []
			for ti_e in range(mini(4, tn_list.size())):
				var td: Dictionary = tn_list[ti_e] as Dictionary
				tn_names.append("%s(+%s/月)" % [String(td.get("name", "租客")), ThemeFactory.fmt_compact_money(int(td.get("monthly_rent", 0)))])
			var tail_tn: String = " 等共 %d 家" % tn_list.size() if tn_list.size() > 4 else ""
			var tn_l: Label = UiWidgets.make_label("在租友商：" + "、".join(tn_names) + tail_tn, 12, ThemeFactory.COL_GREEN_DARK)
			tn_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(tn_l)
	return pc


static func _apply_legible_disabled(b: Button) -> void:
	if not b.disabled:
		return
	var py_d: int = 9 if ThemeFactory.touch_mode_active else 6
	b.add_theme_stylebox_override("disabled", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 8, 1, 13, py_d, 0))
	b.add_theme_color_override("font_disabled_color", ThemeFactory.COL_TEXT_SUB)
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW


static func _make_role_btn(text_s: String, role_s: String, cost: int, cash: int, on_press: Callable, tip_s: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text_s
	if not tip_s.is_empty():
		b.tooltip_text = tip_s
	ThemeFactory.style_role_button(b, role_s, 7)
	UiWidgets.attach_button_juice(b)
	if cost > 0:
		UiWidgets.apply_affordability(b, cash, cost)
	_apply_legible_disabled(b)
	b.pressed.connect(on_press)
	return b


static func _make_ghost_btn(text_s: String, col: Color, cost: int, cash: int, on_press: Callable, tip_s: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text_s
	if not tip_s.is_empty():
		b.tooltip_text = tip_s
	ThemeFactory.style_ghost_button(b, col, 7)
	UiWidgets.attach_button_juice(b)
	if cost > 0:
		UiWidgets.apply_affordability(b, cash, cost)
	_apply_legible_disabled(b)
	b.pressed.connect(on_press)
	return b


static func _render_action_section(
	right_vbox: VBoxContainer, lm: Dictionary, owned: Dictionary, state: GameState,
	data: DataLoader, on_notify: Callable, on_map_landmark: Callable, rerender: Callable
) -> void:
	var lm_id: int = int(lm["id"])
	var is_in: bool = not owned.is_empty()
	var is_vac: bool = EstateSim.is_vacant_plot(lm)
	var is_land_only: bool = is_in and String(owned.get("mode", "")) == "land_only"
	var is_con: bool = is_in and String(owned.get("mode", "")) == "constructing"
	var own_mode: String = String(owned.get("mode", "")) if is_in else ""
	var cur_r: int = EstateSim.current_rent(lm, state.year)
	var cur_b := EstateSim.property_quote(state, lm, owned)

	var act_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_CARD_BORDER, ThemeFactory.COL_SURFACE_RAISED)
	right_vbox.add_child(act_card)
	var act_v: VBoxContainer = VBoxContainer.new()
	act_v.add_theme_constant_override("separation", 8)
	act_card.add_child(act_v)
	act_v.add_child(UiWidgets.make_label("据点决策与操作", 13, ThemeFactory.COL_TEXT, true))

	var act: HFlowContainer = HFlowContainer.new()
	act.add_theme_constant_override("h_separation", 8)
	act.add_theme_constant_override("v_separation", 8)
	act_v.add_child(act)

	var map_lbl: String = "查看进度 / 赶工" if is_con else ("开工建楼" if is_land_only else ("管理 / 招租NPC" if own_mode == "owned" else ("管理 / 扩建" if is_in else ("定位 / 自建大楼" if is_vac else "查看入驻方案"))))
	if is_con or is_vac:
		act.add_child(_make_role_btn(map_lbl, "gold", 0, state.cash, func() -> void: on_map_landmark.call(lm_id, "")))
	elif is_in:
		act.add_child(_make_role_btn(map_lbl, "positive", 0, state.cash, func() -> void: on_map_landmark.call(lm_id, "")))
	else:
		act.add_child(_make_ghost_btn(map_lbl, ThemeFactory.COL_PRIMARY, 0, state.cash, func() -> void: on_map_landmark.call(lm_id, "")))

	if is_vac and not is_in:
		act.add_child(_make_role_btn("直接拍地囤地 (%s)" % ThemeFactory.fmt_compact_money(cur_b), "gold", cur_b, state.cash, func() -> void: on_notify.call(EstateSim.buy_vacant_land(state, data, lm_id), "cash")))

	if is_con:
		act.add_child(_make_ghost_btn("巡视工地", ThemeFactory.COL_AMBER_HOVER, 0, state.cash, func() -> void: on_map_landmark.call(lm_id, "巡视工地：施工进度、封顶倒计时与追加赶工见楼宇详情抽屉。"), "查看施工进度、封顶倒计时与追加赶工选项"))
		if not bool(owned.get("build_rush", false)) and int(owned.get("build_months_left", 1)) >= 2:
			var rush_delta: int = maxi(10000, EstateSim.current_build_cost(lm, state.year, true) - EstateSim.current_build_cost(lm, state.year, false))
			act.add_child(_make_role_btn("追加赶工提速 (%s)" % ThemeFactory.fmt_compact_money(rush_delta), "gold", rush_delta, state.cash, func() -> void: on_notify.call(EstateSim.rush_constructing_site(state, data, lm_id), "fanfare")))

	if is_in and not is_land_only and not is_con:
		var r_ov: String = String(owned.get("role", ""))
		var ov_lv: int = int(owned.get("level", 1))
		if ov_lv < 5:
			var ov_cost: int = EstateSim.current_upgrade_cost(state, ov_lv, lm, r_ov)
			var ov_city: String = String(owned.get("city", lm.get("city", "zgc")))
			var ov_sg: int = EstateSim.effective_slot_gain(state, 2 if r_ov == "store" else (1 if r_ov == "hq" else 0), ov_city)
			var ov_f_gain: int = maxi(0, EstateSim.factory_capacity_for_level(lm, ov_lv + 1) - int(owned.get("factory_capacity", 0))) if r_ov == "factory" else 0
			var ov_gain: String = ("+%d柜位" % ov_sg) if ov_sg > 0 else ("客流+工位" if (ov_city != "sv" and (r_ov == "store" or r_ov == "hq")) else ("+12%研发" if (ov_city != "sv" and r_ov == "lab") else (("+%d产能" % EstateSim.site_factory_capacity(state, ov_f_gain)) if (ov_city != "sv" and r_ov == "factory") else "+8工位")))
			act.add_child(_make_role_btn("扩建 Lv.%d→%d (%s · %s)" % [ov_lv, ov_lv + 1, ov_gain, ThemeFactory.fmt_compact_money(ov_cost)], "gold", ov_cost, state.cash, func() -> void: on_notify.call(EstateSim.upgrade_site(state, lm_id, data), "unlock")))
		if r_ov == "store" or r_ov == "hq":
			var cur_mgr: Dictionary = EstateSim.get_site_manager(state, owned)
			if cur_mgr.is_empty():
				var best_m2: Dictionary = TalentSim.best_store_manager(state)
				if not best_m2.is_empty():
					var bm_id: int = int(best_m2.get("id", -1))
					act.add_child(_make_ghost_btn("委任店长：%s" % String(best_m2.get("name", "")), ThemeFactory.COL_GOLD_DARK, 0, state.cash, func() -> void: on_notify.call(EstateSim.assign_site_manager(state, lm_id, bm_id), "click")))
			else:
				act.add_child(UiWidgets.make_badge("店长:%s" % String(cur_mgr.get("name", "")), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK))

	if own_mode == "owned":
		var protected_hq := EstateSim.is_protected_hq(state, owned)
		var rep_cost_e: int = EstateSim.estimate_repurpose_cost(state)
		for alt_role_e in EstateSim.allowed_roles_for_landmark(lm):
			var alt_key_e: String = String(alt_role_e)
			if protected_hq or alt_key_e == String(owned.get("role", "")):
				continue
			var rk_e: String = alt_key_e
			var lbl_e: String = String(EstateSim.ROLE_LABELS.get(rk_e, rk_e))
			act.add_child(_make_ghost_btn("业态改造·%s (%s)" % [lbl_e, ThemeFactory.fmt_compact_money(rep_cost_e)], ThemeFactory.COL_PRIMARY, rep_cost_e, state.cash, func() -> void: on_notify.call(EstateSim.repurpose_owned_site(state, data, lm_id, rk_e), "unlock"), "把该物业改造成【%s】（改造费 %s，产能与功能即时生效）" % [lbl_e, ThemeFactory.fmt_money(rep_cost_e)]))
		var mq_e: Dictionary = EstateSim.mortgage_quote(state, data, lm_id)
		if bool(mq_e.get("is_mortgaged", false)):
			var m_amt_e: int = int(mq_e["mortgage_debt"])
			act.add_child(_make_role_btn("赎楼解押 (%s)" % ThemeFactory.fmt_compact_money(m_amt_e), "positive", m_amt_e, state.cash, func() -> void: on_notify.call(EstateSim.redeem_site_mortgage(state, lm_id), "cash"), "结清该楼抵押贷款 %s，解除在押状态" % ThemeFactory.fmt_money(m_amt_e)))
		elif bool(mq_e.get("can_mortgage", false)):
			act.add_child(_make_role_btn("抵押贷款 (+%s)" % ThemeFactory.fmt_compact_money(int(mq_e["max_loan"])), "gold", 0, state.cash, func() -> void: on_notify.call(EstateSim.mortgage_owned_site(state, data, lm_id), "cash"), "按估值55%%抵押融资 %s（优惠月息 %.2f%%），随时可赎楼解押" % [ThemeFactory.fmt_money(int(mq_e["max_loan"])), float(mq_e["monthly_rate"]) * 100.0]))
		# P2 保护：唯一据点与唯一公司总部主址隐藏挂牌出售
		var can_sell_e: bool = state.owned_sites.size() > 1 and not protected_hq
		if can_sell_e:
			var sale_est_e := EstateSim.site_sale_price(state, lm, owned)
			var m_clr_e: int = EstateSim.site_mortgage_debt(state, owned)
			var sell_btn_t: String = ("挂牌出售 (净%s)" % ThemeFactory.fmt_compact_money(sale_est_e - m_clr_e)) if m_clr_e > 0 else ("挂牌出售 (%s)" % ThemeFactory.fmt_compact_money(sale_est_e))
			act.add_child(UiWidgets.make_confirm_action_button(sell_btn_t, "确认出售？报价已扣增值税费", func() -> void: on_notify.call(EstateSim.sell_owned_site(state, data, lm_id), "cash"), "ghost_danger", 3.0, 32.0))
	elif own_mode == "rent":
		var role_e: String = String(owned.get("role", "hq"))
		act.add_child(_make_role_btn("转买断产权 (%s)" % ThemeFactory.fmt_compact_money(cur_b), "gold", cur_b, state.cash, func() -> void: on_notify.call(EstateSim.buy_landmark(state, data, lm_id, role_e), "fanfare"), "整栋免租，原租户迁出。购入后集团管理预计分摊当月正经营结余的 %.1f%%。" % (100.0 * TurnEngine.group_admin_rate(state, 1))))
		act.add_child(_make_ghost_btn("租赁详情", ThemeFactory.COL_AGENCY, 0, state.cash, func() -> void: on_map_landmark.call(lm_id, "租赁详情：月租、租约与押金退还规则见楼宇详情抽屉。"), "查看月租、租约剩余与押金退还规则"))
		if state.owned_sites.size() > 1 and not EstateSim.is_protected_hq(state, owned):
			act.add_child(UiWidgets.make_confirm_action_button("退租解约", "确认退租？未满3月扣半押金", func() -> void: on_notify.call(EstateSim.terminate_lease(state, lm_id), "cash"), "ghost_danger", 3.0, 32.0))
	elif not is_in and not is_vac:
		for r_opt_raw in EstateSim.allowed_roles_for_landmark(lm):
			var r_k: String = String(r_opt_raw)
			act.add_child(_make_role_btn("租入·%s (押金 %s)" % [String(EstateSim.ROLE_LABELS.get(r_k, r_k)), ThemeFactory.fmt_compact_money(cur_r)], "primary", cur_r, state.cash, func() -> void: on_notify.call(EstateSim.lease_landmark(state, data, lm_id, r_k), "unlock")))
		var ztype_b: String = String(lm.get("zone_type", "mixed"))
		var buy_role: String = "factory" if ztype_b == "factory" else ("lab" if ztype_b == "rd_office" else ("store" if ztype_b == "mall" else "hq"))
		act.add_child(_make_role_btn("整栋买断 (%s)" % ThemeFactory.fmt_compact_money(cur_b), "gold", cur_b, state.cash, func() -> void: on_notify.call(EstateSim.buy_landmark(state, data, lm_id, buy_role), "fanfare")))

	if is_vac and (not is_in or is_land_only):
		var rush_row: HFlowContainer = HFlowContainer.new()
		rush_row.add_theme_constant_override("h_separation", 6)
		rush_row.add_theme_constant_override("v_separation", 6)
		act_v.add_child(rush_row)
		for rush_opt in [{"flag": false, "txt": "常规工期 (6–9月)"}, {"flag": true, "txt": "赶工提速 (+25%造价 · 缩至4–6月)"}]:
			var ro_d: Dictionary = rush_opt as Dictionary
			var rf: bool = bool(ro_d["flag"])
			var b_m: Button = Button.new()
			b_m.text = String(ro_d["txt"])
			b_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_m.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(28.0))
			b_m.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			if rf == _build_rush_mode:
				ThemeFactory.style_accent_button(b_m, ThemeFactory.COL_AMBER_HOVER if rf else ThemeFactory.COL_BRAND_NAVY, ThemeFactory.COL_AMBER if rf else ThemeFactory.COL_BRAND_NAVY_HOVER, Color.WHITE if rf else ThemeFactory.COL_BRAND_CREAM_TEXT, 7)
			else:
				ThemeFactory.style_ghost_button(b_m, ThemeFactory.COL_AMBER_HOVER if rf else ThemeFactory.COL_MUTED, 7)
			b_m.pressed.connect(func() -> void: _build_rush_mode = rf; rerender.call(true))
			rush_row.add_child(b_m)

		var eff_bc: int = EstateSim.current_build_cost(lm, state.year, _build_rush_mode)
		var dev_cost: int = eff_bc if is_land_only else (cur_b + eff_bc)
		var dev_prefix: String = ("赶工自建" if _build_rush_mode else "开工自建") if is_land_only else ("拍地赶工建" if _build_rush_mode else "拍地自建")
		var dev_flow: HFlowContainer = HFlowContainer.new()
		dev_flow.add_theme_constant_override("h_separation", 8)
		dev_flow.add_theme_constant_override("v_separation", 6)
		act_v.add_child(dev_flow)
		for r_v_raw in EstateSim.allowed_roles_for_landmark(lm):
			var r_vk: String = String(r_v_raw)
			var r_mo: int = EstateSim.construction_months_for(r_vk, _build_rush_mode)
			var rush_cap: bool = _build_rush_mode
			dev_flow.add_child(_make_role_btn("%s·%s (%d月 · %s)" % [dev_prefix, String(EstateSim.ROLE_LABELS.get(r_vk, "大楼")), r_mo, ThemeFactory.fmt_compact_money(dev_cost)], "positive" if is_land_only else "gold", dev_cost, state.cash, func() -> void: on_notify.call(EstateSim.develop_vacant_land(state, data, lm_id, r_vk, rush_cap), "fanfare")))


# 「自建用途」芯片配色：全部取自 ThemeFactory 语义色令牌（零裸色值）
static func _usage_chip_colors(role_key: String) -> Array:
	match role_key:
		"hq":
			return [ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY]
		"store":
			return [ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK]
		"lab":
			return [ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE]
		"factory":
			return [ThemeFactory.COL_SURFACE_SAGE, ThemeFactory.COL_GREEN_DARK]
		"land":
			return [ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB]
	return [ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB]


# 从 EstateSim.DISTRICT_META 的红利文案中解析真实百分比（取第一个 "+N%"）
static func _extract_pct(perk_text: String) -> int:
	var plus_i: int = perk_text.find("+")
	if plus_i < 0:
		return 0
	var num_s: String = ""
	for i in range(plus_i + 1, perk_text.length()):
		var ch_s: String = perk_text[i]
		if ch_s == "%" or not ch_s.is_valid_int():
			break
		num_s += ch_s
	return int(num_s) if not num_s.is_empty() else 0


static func resolve_map_target_for_role(state: GameState, data: DataLoader, role: String, lease_only: bool = false) -> Dictionary:
	if data == null or state == null:
		return {"landmark_id": -1, "hint": ""}
	var role_lbl: String = String(EstateSim.ROLE_LABELS.get(role, "地标据点"))
	var pick_lease: Dictionary = {}
	var pick_co_lease: Dictionary = {}
	var pick_upgrade: Dictionary = {}
	var pick_vacant: Dictionary = {}
	var pick_any: Dictionary = {}
	for lm in data.landmarks:
		if not EstateSim.is_landmark_open(lm, state.year):
			continue
		var allowed: Array = EstateSim.allowed_roles_for_landmark(lm)
		if not allowed.has(role):
			continue
		var lid: int = int(lm["id"])
		var site: Dictionary = EstateSim.get_site_by_landmark(state, lid)
		var is_vac: bool = EstateSim.is_vacant_plot(lm)
		var rv_occ: bool = not RivalAiSim.get_rival_site(state, lid).is_empty()
		if site.is_empty() and not is_vac and not rv_occ:
			if pick_lease.is_empty():
				pick_lease = lm
		elif site.is_empty() and not is_vac and rv_occ:
			if pick_co_lease.is_empty():
				pick_co_lease = lm
		elif not site.is_empty() and String(site.get("role", "")) == role and not EstateSim.is_site_inactive(String(site.get("mode", ""))) and int(site.get("level", 1)) < 5:
			if pick_upgrade.is_empty():
				pick_upgrade = lm
		elif is_vac and (site.is_empty() or String(site.get("mode", "")) == "land_only"):
			if pick_vacant.is_empty():
				pick_vacant = lm
		elif pick_any.is_empty():
			pick_any = lm
	if pick_lease.is_empty() and not pick_co_lease.is_empty():
		pick_lease = pick_co_lease
	if not pick_lease.is_empty():
		return {"landmark_id": int(pick_lease["id"]), "hint": "已定位可租入开设【%s】的地标：%s（亦可在左侧地图点选其他地标）" % [role_lbl, String(pick_lease["name"])]}
	if lease_only:
		return {"landmark_id": -1, "hint": "已切回中关村大地图，可点选任意写字楼或空地开设【%s】。" % role_lbl}
	if not pick_upgrade.is_empty():
		return {"landmark_id": int(pick_upgrade["id"]), "hint": "已定位自有【%s】%s，可直接点击扩建升级！" % [role_lbl, String(pick_upgrade["name"])]}
	if not pick_vacant.is_empty():
		return {"landmark_id": int(pick_vacant["id"]), "hint": "已定位可自建【%s】的储备空地：%s！" % [role_lbl, String(pick_vacant["name"])]}
	if not pick_any.is_empty():
		return {"landmark_id": int(pick_any["id"]), "hint": "已定位【%s】地标：%s（可在左侧地图查看全部地块）" % [role_lbl, String(pick_any["name"])]}
	return {"landmark_id": -1, "hint": "已切回中关村大地图，可点选任意写字楼或空地扩建【%s】。" % role_lbl}
