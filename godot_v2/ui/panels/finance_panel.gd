class_name FinancePanel
extends RefCounted

# 科创股市、银行信贷、公司 IPO 资本终端（子模块 FinanceStocksView）与自有生产工厂/代工中心
const _StocksView = preload("res://ui/panels/finance_stocks_view.gd")

# 页签（0 全部产线与代工 / 1 自有制造工厂 / 2 外部合作代工与 OEM）
static var factory_tab: int = 0
static var _selected_factory_item_key: String = ""
static var _factory_narrow_detail: bool = false
static var _factory_list_scroll_y: int = 0
static var _factory_last_split_h: float = 450.0


static func reset_view_state() -> void:
	factory_tab = 0
	_selected_factory_item_key = ""
	_factory_narrow_detail = false
	_factory_list_scroll_y = 0
	_factory_last_split_h = 450.0


static func render_stocks(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	selected_stock_id: int,
	on_select: Callable,
	on_action: Callable
) -> void:
	_StocksView.render_stocks(box, state, data, selected_stock_id, on_select, on_action)


static func render_factory(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	on_goto_map: Callable,
	on_goto_research: Callable = Callable(),
	selected_foundry_id: String = "",
	on_select_foundry: Callable = Callable()
) -> void:
	var factories: Array = EstateSim.sites_by_role(state, "factory")
	var total_cap: int = EstateSim.total_factory_capacity(state)
	var avail_cap: int = FactorySim.available_capacity(state)
	var hw_mult: float = EstateSim.hardware_cost_multiplier(state)
	var disc_pct: int = int(round((1.0 - hw_mult) * 100.0))
	var ext_foundries: Array = FactorySim.external_foundries_for_state(state)
	var active_foundry: Dictionary = FactorySim.resolve_external_foundry(state, selected_foundry_id)
	var af_id: String = String(active_foundry.get("id", "haidian_coop"))
	var af_name: String = String(active_foundry.get("name", "海淀联营无线电代工厂"))
	var af_rem: int = int(active_foundry.get("remaining_cap", 0))
	var af_mult: float = float(active_foundry.get("cost_mult", 1.20))
	var eng_cnt: int = int(TalentSim.room_power(state, "lab").get("count", 0))

	var hw_prods: Array = []
	for op_raw in state.own_products:
		var op: Dictionary = op_raw as Dictionary
		if String(op.get("kind", "software")) == "hardware":
			hw_prods.append(op)
	var unlocked_foundries: Array = []
	for ef_raw in ext_foundries:
		var ef_d: Dictionary = ef_raw as Dictionary
		if bool(ef_d.get("unlocked", false)):
			unlocked_foundries.append(ef_d)

	# 1 行核心脉搏顶栏
	box.add_child(_build_factory_pulse_bar(state, factories.size(), total_cap, avail_cap, disc_pct, af_mult, on_goto_map))

	# 产能实时监控条（含「一键排满高利 OEM」与「地图扩建工厂 →」）
	var cap_bar: UiWidgets.FactoryCapacityBar = null
	if total_cap > 0:
		cap_bar = _add_factory_cap_strip(box, state, factories, total_cap, avail_cap, eng_cnt, on_action, on_goto_map)
	V37DomesticWidgets.render_factory_yield_card(box, state, on_action)

	var ctx: Dictionary = {
		"box": box, "state": state, "data": data, "on_action": on_action,
		"on_goto_map": on_goto_map, "on_goto_research": on_goto_research,
		"selected_foundry_id": selected_foundry_id, "on_select_foundry": on_select_foundry,
		"factories": factories, "total_cap": total_cap, "avail_cap": avail_cap,
		"hw_mult": hw_mult, "disc_pct": disc_pct, "active_foundry": active_foundry,
		"af_id": af_id, "af_name": af_name, "af_rem": af_rem, "eng_cnt": eng_cnt,
		"hw_prods": hw_prods, "unlocked_foundries": unlocked_foundries, "cap_bar": cap_bar,
	}
	var rerender: Callable = func(keep_scroll: bool) -> void:
		_rerender_factory_in_place(ctx, keep_scroll)

	var tab_items: Array = [
		{"id": 0, "label": "全部产线与代工", "icon": "factory"},
		{"id": 1, "label": "自有制造工厂 (%d产线 · %d基地)" % [hw_prods.size(), factories.size()], "icon": "factory", "accent": ThemeFactory.COL_PRIMARY},
		{"id": 2, "label": ("委外/OEM·ODM (%d厂 · %d单)" % [unlocked_foundries.size(), state.oem_contracts.size() + state.global_odm_offers.size()]) if V38StrategySim.odm_unlocked(state) else ("委外代工 / 接OEM单 (%d厂 · %d单)" % [unlocked_foundries.size(), state.oem_contracts.size()]), "icon": "market", "accent": ThemeFactory.COL_AMBER_HOVER},
	]
	box.add_child(UiWidgets.make_segmented_tab_bar(tab_items, factory_tab, func(sel_id: Variant) -> void:
		factory_tab = clampi(int(sel_id), 0, 2)
		_factory_narrow_detail = false
		_factory_list_scroll_y = 0
		rerender.call(false)
	, ThemeFactory.COL_TEAL))
	if factory_tab == 2:
		V38StrategyWidgets.render_global_odm_section(box, state, data, on_action)

	var vp_w: float = box.get_viewport_rect().size.x if box.is_inside_tree() else 1280.0
	var split: Dictionary = UiWidgets.make_master_detail_split(
		vp_w, _factory_narrow_detail,
		func() -> void: _factory_narrow_detail = false; rerender.call(true),
		0.38, 450.0, "FactoryMasterDetail"
	)
	var left_vbox: VBoxContainer = split["left_vbox"] as VBoxContainer
	var right_vbox: VBoxContainer = split["right_vbox"] as VBoxContainer
	var left_scroll: ScrollContainer = split["left_scroll"] as ScrollContainer
	var is_narrow: bool = bool(split["is_narrow"])
	box.add_child(split["root"] as Control)

	left_vbox.add_child(_build_factory_left_toolbar(state, total_cap, avail_cap, eng_cnt, on_action, on_goto_map, on_goto_research))

	var items: Array = _collect_factory_items(ctx)
	if items.is_empty():
		left_vbox.add_child(UiWidgets.make_empty_state("当前分区暂无产线或代工项", "可切换页签或前往研发/地图扩展硬件业务。", "factory"))
		right_vbox.add_child(_build_cost_ladder_card(state, eng_cnt, disc_pct, hw_mult))
		return

	var sel_idx: int = -1
	for idx in range(items.size()):
		if String((items[idx] as Dictionary)["key"]) == _selected_factory_item_key:
			sel_idx = idx
			break
	if sel_idx < 0:
		sel_idx = 0
		_selected_factory_item_key = String((items[0] as Dictionary)["key"])

	var last_sec: String = ""
	var selected_row: Control = null
	for i in range(items.size()):
		var it: Dictionary = items[i] as Dictionary
		var sec_title: String = String(it.get("section", ""))
		if sec_title != last_sec:
			last_sec = sec_title
			left_vbox.add_child(UiWidgets.make_label(sec_title, 12, ThemeFactory.COL_TEXT_SUB, true))
		var row_ctrl: PanelContainer = _build_factory_left_row(it, i == sel_idx, is_narrow, cap_bar, rerender)
		left_vbox.add_child(row_ctrl)
		if i == sel_idx:
			selected_row = row_ctrl
	var end_sp: Control = Control.new()
	end_sp.custom_minimum_size = Vector2(0.0, 8.0)
	left_vbox.add_child(end_sp)

	_render_factory_detail(right_vbox, items[sel_idx] as Dictionary, ctx)

	var keys_snapshot: Array[String] = []
	for it_s_raw in items:
		keys_snapshot.append(String((it_s_raw as Dictionary)["key"]))
	UiWidgets.register_master_nav(func(delta: int) -> bool:
		if keys_snapshot.size() <= 1:
			return false
		var cur_i: int = maxi(0, keys_snapshot.find(_selected_factory_item_key))
		var nxt_i: int = clampi(cur_i + delta, 0, keys_snapshot.size() - 1)
		if nxt_i == cur_i:
			return false
		_selected_factory_item_key = keys_snapshot[nxt_i]
		if not is_narrow:
			_factory_narrow_detail = false
		AudioSynth.play_ui("click")
		rerender.call(true)
		return true
	)

	if is_instance_valid(left_scroll):
		var saved_sy: int = _factory_list_scroll_y
		left_scroll.set_deferred("scroll_vertical", saved_sy)
		if selected_row != null:
			left_scroll.call_deferred("ensure_control_visible", selected_row)


static func _rerender_factory_in_place(ctx: Dictionary, keep_scroll: bool) -> void:
	var box: VBoxContainer = ctx["box"] as VBoxContainer
	if not is_instance_valid(box):
		return
	var old_split: Node = box.find_child("FactoryMasterDetail", true, false)
	if old_split is Control and (old_split as Control).custom_minimum_size.y > 260.0:
		_factory_last_split_h = (old_split as Control).custom_minimum_size.y
	if keep_scroll:
		var old_lscroll: Node = box.find_child("MasterLeftScroll", true, false)
		if old_lscroll is ScrollContainer:
			_factory_list_scroll_y = (old_lscroll as ScrollContainer).scroll_vertical
	else:
		_factory_list_scroll_y = 0

	UiWidgets.clear_master_nav()
	UiWidgets.clear_children_safe(box)
	render_factory(
		box, ctx["state"] as GameState, ctx["data"] as DataLoader,
		ctx["on_action"] as Callable, ctx["on_goto_map"] as Callable,
		ctx["on_goto_research"] as Callable, String(ctx["selected_foundry_id"]),
		ctx["on_select_foundry"] as Callable
	)
	var new_split: Node = box.find_child("FactoryMasterDetail", true, false)
	if new_split is Control:
		(new_split as Control).custom_minimum_size.y = _factory_last_split_h
	UiWidgets.strip_button_focus(box)
	if ThemeFactory.touch_mode_active:
		UiWidgets.enforce_touch_targets(box)


static func _build_factory_pulse_bar(state: GameState, factory_cnt: int, total_cap: int, avail_cap: int, disc_pct: int, af_mult: float, on_goto_map: Callable = Callable()) -> PanelContainer:
	var bar: PanelContainer = PanelContainer.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 12, 7))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	bar.add_child(hb)

	var cap_lbl: String = "本月空闲/总产能" if total_cap > 0 else "外协共享产能池"
	var pool_cap_ui: int = FactorySim.shared_outsource_pool_cap(state)
	var pool_rem_ui: int = maxi(0, pool_cap_ui - state.outsource_used_this_month)
	var cap_val: String = ("%d / %d 台" % [avail_cap, total_cap]) if total_cap > 0 else ("%d / %d 台" % [pool_rem_ui, pool_cap_ui])
	var cap_col: Color = (ThemeFactory.COL_PRIMARY if avail_cap > 0 else ThemeFactory.COL_AMBER_HOVER) if total_cap > 0 else (ThemeFactory.COL_PRIMARY if pool_rem_ui > 0 else ThemeFactory.COL_RED_DARK)
	var cells: Array = [
		{"k": "自有生产工厂", "v": "%d 座基地" % factory_cnt if factory_cnt > 0 else "外部代工模式", "c": ThemeFactory.COL_TEAL if factory_cnt > 0 else ThemeFactory.COL_AMBER_HOVER},
		{"k": cap_lbl, "v": cap_val, "c": cap_col},
		{"k": "硬件制造成本", "v": "直降 %d%%" % disc_pct if disc_pct > 0 else "代工 %.2f× (+%d%%)" % [af_mult, int(round((af_mult - 1.0) * 100.0))], "c": ThemeFactory.COL_GREEN_DARK if disc_pct > 0 else ThemeFactory.COL_TEXT_SUB},
		{"k": "累计 OEM 净利", "v": ThemeFactory.fmt_compact_money(state.total_oem_profit), "c": ThemeFactory.COL_AMBER_HOVER},
	]
	UiWidgets.add_metric_cells(hb, cells)
	if total_cap <= 0 and on_goto_map.is_valid():
		var b_gm: Button = Button.new()
		b_gm.text = "地图建厂 →"
		b_gm.custom_minimum_size = Vector2(96.0, ThemeFactory.eff_btn_height(26.0))
		b_gm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiWidgets.style_console_key(b_gm, false, ThemeFactory.COL_GOLD, true)
		b_gm.pressed.connect(on_goto_map)
		hb.add_child(b_gm)
	return bar


static func _add_factory_cap_strip(
	box: VBoxContainer,
	state: GameState,
	factories: Array,
	total_cap: int,
	avail_cap: int,
	eng_cnt: int,
	on_action: Callable,
	on_goto_map: Callable
) -> UiWidgets.FactoryCapacityBar:
	var cap_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE_ALT)
	box.add_child(cap_card)
	var cap_v: VBoxContainer = VBoxContainer.new()
	cap_v.add_theme_constant_override("separation", 5)
	cap_card.add_child(cap_v)
	var ch2: HBoxContainer = HBoxContainer.new()
	ch2.add_theme_constant_override("separation", 8)
	cap_v.add_child(ch2)
	var f_names: Array[String] = []
	for f_raw in factories:
		var f: Dictionary = f_raw as Dictionary
		f_names.append("%s(Lv.%d)" % [String(f["name"]), int(f["level"])])
	var flbl: Label = UiWidgets.make_label("在产基地：%s · 品控工程师 %d 人" % [" · ".join(f_names) if not f_names.is_empty() else "自有买断大楼附带产线", eng_cnt], 12, ThemeFactory.COL_TEXT, true)
	flbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flbl.clip_text = true
	flbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ch2.add_child(flbl)

	if not state.oem_contracts.is_empty() and total_cap > 0:
		var b_fill_oem: Button = Button.new()
		b_fill_oem.text = "一键排满高利 OEM"
		b_fill_oem.custom_minimum_size = Vector2(138.0, 28.0)
		var has_qc_eng_fill: bool = eng_cnt >= 1
		b_fill_oem.disabled = avail_cap <= 0 or not has_qc_eng_fill
		if avail_cap <= 0:
			b_fill_oem.tooltip_text = "本月工厂空闲产能为 0，无法再承接 OEM 委托"
		elif not has_qc_eng_fill:
			b_fill_oem.tooltip_text = "须在研发室配置至少 1 名工程师负责品控方可接单"
		ThemeFactory.style_accent_button(b_fill_oem, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN, Color.WHITE, 8)
		b_fill_oem.pressed.connect(func() -> void: on_action.call(FactorySim.accept_best_oem_fill(state), "cash"))
		ch2.add_child(b_fill_oem)

	var b_more: Button = Button.new()
	b_more.text = "地图扩建工厂 →"
	b_more.custom_minimum_size = Vector2(124.0, 28.0)
	ThemeFactory.style_role_button(b_more, "secondary", 8)
	UiWidgets.attach_button_juice(b_more)
	b_more.pressed.connect(on_goto_map)
	ch2.add_child(b_more)

	var cap_bar: UiWidgets.FactoryCapacityBar = UiWidgets.FactoryCapacityBar.new(state.factory_used_this_month, total_cap, FactorySim.odm_reserved_capacity(state))
	cap_v.add_child(cap_bar)
	return cap_bar


static func _build_factory_left_toolbar(state: GameState, total_cap: int, avail_cap: int, eng_cnt: int, on_action: Callable, on_goto_map: Callable, on_goto_research: Callable) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var qc_txt: String = "品控就绪(%d名工程师)" % eng_cnt if eng_cnt >= 1 else "缺品控工程师(需≥1)"
	var qc_lbl: Label = UiWidgets.make_label(qc_txt, 12, ThemeFactory.COL_GREEN_DARK if eng_cnt >= 1 else ThemeFactory.COL_AMBER_HOVER, true)
	qc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qc_lbl.clip_text = true
	qc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(qc_lbl)

	var rd_ok: bool = ProgressionSim.is_unlocked(state, "research")
	var batch_items: Array = [
		{"id": "fill_oem", "label": "一键排满高利 OEM (%d单)" % state.oem_contracts.size(), "disabled": total_cap <= 0 or state.oem_contracts.is_empty() or avail_cap <= 0 or eng_cnt < 1},
		{"id": "goto_map", "label": "去地图选址 / 扩建工厂 →"},
		{"id": "goto_rd", "label": "前往研发中心立项硬件 →", "disabled": not on_goto_research.is_valid() or not rd_ok},
	]
	row.add_child(UiWidgets.make_batch_menu_button("批量操作 ▾", batch_items, func(picked_id: String) -> void:
		if picked_id == "fill_oem":
			on_action.call(FactorySim.accept_best_oem_fill(state), "cash")
		elif picked_id == "goto_map":
			on_goto_map.call()
		elif picked_id == "goto_rd" and on_goto_research.is_valid():
			on_goto_research.call()
	, ThemeFactory.COL_TEAL, "FactoryBatchBtn"))
	return row


static func _collect_factory_items(ctx: Dictionary) -> Array:
	var state: GameState = ctx["state"] as GameState
	var data: DataLoader = ctx["data"] as DataLoader
	var factories: Array = ctx["factories"] as Array
	var hw_prods: Array = ctx["hw_prods"] as Array
	var unlocked_foundries: Array = ctx["unlocked_foundries"] as Array
	var total_cap: int = int(ctx["total_cap"])
	var avail_cap: int = int(ctx["avail_cap"])
	var af_id: String = String(ctx["af_id"])
	var af_name: String = String(ctx["af_name"])
	var eng_cnt: int = int(ctx["eng_cnt"])

	var items: Array = []
	var show_own: bool = (factory_tab == 0 or factory_tab == 1)
	var show_ext: bool = (factory_tab == 0 or factory_tab == 2)

	if show_own:
		if hw_prods.is_empty():
			items.append({
				"key": "guide:no_hw", "kind": "guide_no_hw", "section": "自研硬件产线",
				"title": "暂无自有硬件自研产品", "status": "待立项",
				"status_bg": ThemeFactory.COL_AMBER_SOFT, "status_fg": ThemeFactory.COL_AMBER_HOVER,
				"badge2": "", "badge2_bg": Color(0, 0, 0, 0), "badge2_fg": Color(0, 0, 0, 0),
				"subtitle": "上市后可自建低成本产线", "kpi": "成本阶梯", "kpi_col": ThemeFactory.COL_TEXT_SUB,
				"accent": ThemeFactory.COL_TEAL, "tex": ThemeFactory.get_icon("research"),
			})
		else:
			for hp_raw in hw_prods:
				var hp: Dictionary = hp_raw as Dictionary
				var hpid: int = int(hp["id"])
				var unit_show: int = int(OperationsSim.restock_unit_cost(state, hp)["unit_cost"]) if total_cap > 0 else int(FactorySim.foundry_unit_cost(state, hp, af_id)["unit_cost"])
				items.append({
					"key": "hw:%d" % hpid, "kind": "hw_prod", "section": "自研硬件产线 (%d)" % hw_prods.size(), "data": hp,
					"title": String(hp["name"]), "status": "自有量产" if total_cap > 0 else "委托" + af_name.left(4),
					"status_bg": ThemeFactory.COL_PRIMARY_SOFT if total_cap > 0 else ThemeFactory.COL_AMBER_SOFT,
					"status_fg": ThemeFactory.COL_PRIMARY if total_cap > 0 else ThemeFactory.COL_AMBER_HOVER,
					"badge2": "%d分" % int(hp.get("weighted_score", 0)), "badge2_bg": ThemeFactory.COL_SURFACE_ALT, "badge2_fg": ThemeFactory.COL_TEXT_SUB,
					"subtitle": "成本 %s · 售价 %s" % [ThemeFactory.fmt_money(unit_show), ThemeFactory.fmt_money(int(hp.get("sell_price", 0)))],
					"kpi": "库存 %d" % int(hp.get("stock", 0)),
					"kpi_col": ThemeFactory.COL_GREEN_DARK if int(hp.get("stock", 0)) > 0 else ThemeFactory.COL_RED_DARK,
					"accent": ThemeFactory.COL_PRIMARY if total_cap > 0 else ThemeFactory.COL_AMBER_HOVER,
					"tex": ThemeFactory.get_product_tex(int(hp.get("category_id", 15))),
				})

		if total_cap <= 0:
			items.append({
				"key": "guide:no_factory", "kind": "guide_no_factory", "section": "自有工厂基地",
				"title": "外部代工起步模式（未建厂）", "status": "待选址建厂",
				"status_bg": ThemeFactory.COL_AMBER_SOFT, "status_fg": ThemeFactory.COL_AMBER_HOVER,
				"badge2": "直降15~36%", "badge2_bg": ThemeFactory.COL_GREEN_SOFT, "badge2_fg": ThemeFactory.COL_GREEN_DARK,
				"subtitle": "租建自有工厂后解锁 OEM 接单", "kpi": "去地图 →", "kpi_col": ThemeFactory.COL_TEAL,
				"accent": ThemeFactory.COL_TEAL, "tex": ThemeFactory.get_icon("estate"),
			})
		else:
			for f_raw in factories:
				var f_site: Dictionary = f_raw as Dictionary
				var f_lid: int = int(f_site.get("landmark_id", -1))
				var f_lv: int = int(f_site.get("level", 1))
				var f_lm: Dictionary = data.landmarks_by_id.get(f_lid, {}) if data != null else {}
				var cap_now: int = EstateSim.site_factory_capacity(state, int(f_site.get("factory_capacity", 0)))
				var is_max: bool = f_lv >= 5
				var up_c: int = EstateSim.current_upgrade_cost(state, f_lv, f_lm, "factory")
				items.append({
					"key": "site:%d" % f_lid, "kind": "factory_site", "section": "自有工厂基地 (%d)" % factories.size(), "data": f_site,
					"title": String(f_site.get("name", "自有工厂")),
					"status": "Lv.%d · 满级" % f_lv if is_max else "Lv.%d · 可扩建" % f_lv,
					"status_bg": ThemeFactory.COL_AMBER_SOFT if is_max else ThemeFactory.COL_GREEN_SOFT,
					"status_fg": ThemeFactory.COL_AMBER_HOVER if is_max else ThemeFactory.COL_GREEN_DARK,
					"badge2": "%d台/月" % cap_now, "badge2_bg": ThemeFactory.COL_AGENCY_SOFT, "badge2_fg": ThemeFactory.COL_AGENCY_DARK,
					"subtitle": "",
					"kpi": "Lv.5 满级" if is_max else "升Lv.%d %s" % [f_lv + 1, ThemeFactory.fmt_compact_money(up_c)],
					"kpi_col": ThemeFactory.COL_TEXT_SUB if is_max else ThemeFactory.COL_AMBER_HOVER,
					"accent": ThemeFactory.COL_TEAL,
					"tex": ThemeFactory.get_building_tex_for_landmark(f_lm, "factory") if not f_lm.is_empty() else ThemeFactory.get_icon("factory"),
				})

	if show_ext:
		for ef_raw in unlocked_foundries:
			var ef: Dictionary = ef_raw as Dictionary
			var ef_id: String = String(ef["id"])
			var is_sel_ef: bool = (ef_id == af_id)
			var ef_rem: int = int(ef["remaining_cap"])
			var lim_note: String = "该厂已接满" if int(ef.get("own_remaining_cap", 0)) <= 0 else ("共享池已满" if int(ef.get("pool_remaining_cap", 0)) <= 0 else "可接委托")
			items.append({
				"key": "foundry:%s" % ef_id, "kind": "ext_foundry", "section": "委托外部代工厂 · 我方付款 (%d)" % unlocked_foundries.size(), "data": ef,
				"title": String(ef["name"]), "status": "✓ 委产中" if is_sel_ef else lim_note,
				"status_bg": ThemeFactory.COL_AGENCY_SOFT if is_sel_ef else (ThemeFactory.COL_RED_SOFT if ef_rem <= 0 else ThemeFactory.COL_SURFACE_ALT),
				"status_fg": ThemeFactory.COL_AGENCY_DARK if is_sel_ef else (ThemeFactory.COL_RED_DARK if ef_rem <= 0 else ThemeFactory.COL_TEXT_SUB),
				"badge2": "+%d%%" % int(ef["markup_pct"]), "badge2_bg": ThemeFactory.COL_AMBER_SOFT, "badge2_fg": ThemeFactory.COL_AMBER_HOVER,
				"subtitle": "单批 %d/%d 台" % [int(ef["batch_small"]), int(ef["batch_large"])],
				"kpi": "剩 %d/%d" % [ef_rem, int(ef["monthly_cap"])],
				"kpi_col": ThemeFactory.COL_PRIMARY if ef_rem > 0 else ThemeFactory.COL_RED_DARK,
				"accent": ThemeFactory.COL_AGENCY if is_sel_ef else ThemeFactory.COL_AMBER_HOVER,
				"tex": ThemeFactory.get_icon("factory"),
			})
		if state.oem_contracts.is_empty():
			items.append({
				"key": "guide:no_oem", "kind": "guide_no_oem", "section": "承接 OEM 订单 · 建厂赚钱",
				"title": "本月 OEM 订单已全部完成", "status": "待下月刷新",
				"status_bg": ThemeFactory.COL_GREEN_SOFT, "status_fg": ThemeFactory.COL_GREEN_DARK,
				"badge2": "", "badge2_bg": Color(0, 0, 0, 0), "badge2_fg": Color(0, 0, 0, 0),
				"subtitle": "推进下一月将刷新全新 OEM 订单", "kpi": "已清仓", "kpi_col": ThemeFactory.COL_GREEN_DARK,
				"accent": ThemeFactory.COL_GREEN, "tex": ThemeFactory.get_icon("market"),
			})
		else:
			for c_raw in state.oem_contracts:
				var c: Dictionary = c_raw as Dictionary
				var units: int = int(c["units"])
				var can_acc: bool = total_cap > 0 and avail_cap >= units and eng_cnt >= 1
				items.append({
					"key": "oem:%d" % int(c["id"]), "kind": "oem_contract", "section": "承接 OEM 订单 · 建厂赚加工费 (%d)" % state.oem_contracts.size(), "data": c,
					"title": String(c["item_name"]), "status": "可承接" if can_acc else ("缺建厂" if total_cap <= 0 else ("缺品控" if eng_cnt < 1 else "产能不足")),
					"status_bg": ThemeFactory.COL_GREEN_SOFT if can_acc else ThemeFactory.COL_AMBER_SOFT,
					"status_fg": ThemeFactory.COL_GREEN_DARK if can_acc else ThemeFactory.COL_AMBER_HOVER,
					"badge2": "需 %d台" % units, "badge2_bg": ThemeFactory.COL_SURFACE_ALT, "badge2_fg": ThemeFactory.COL_TEXT_SUB,
					"subtitle": String(c["client_name"]), "kpi": "+%s" % ThemeFactory.fmt_compact_money(int(c["total_profit"])),
					"kpi_col": ThemeFactory.COL_GREEN_DARK, "accent": ThemeFactory.COL_AMBER_HOVER,
					"tex": ThemeFactory.get_product_tex(int(c.get("category_id", 15))), "preview_units": units,
				})
	return items


static func _build_factory_left_row(it: Dictionary, is_selected: bool, is_narrow: bool, cap_bar: UiWidgets.FactoryCapacityBar, rerender: Callable) -> PanelContainer:
	var item_key: String = String(it["key"])
	var row: PanelContainer = UiWidgets.make_master_list_row(
		String(it["title"]), String(it["status"]), it["status_bg"] as Color, it["status_fg"] as Color,
		String(it["kpi"]), it["kpi_col"] as Color, is_selected,
		func() -> void:
			_selected_factory_item_key = item_key
			if is_narrow:
				_factory_narrow_detail = true
			rerender.call(true),
		it.get("tex", null) as Texture2D, String(it.get("subtitle", "")),
		it.get("accent", ThemeFactory.COL_PRIMARY) as Color, String(it.get("badge2", "")),
		it.get("badge2_bg", Color(0, 0, 0, 0)) as Color, it.get("badge2_fg", Color(0, 0, 0, 0)) as Color
	)
	var prev_u: int = int(it.get("preview_units", 0))
	if cap_bar != null and prev_u > 0:
		row.mouse_entered.connect(func() -> void:
			if is_instance_valid(cap_bar):
				cap_bar.set_preview_units(prev_u)
		)
		row.mouse_exited.connect(func() -> void:
			if is_instance_valid(cap_bar):
				cap_bar.set_preview_units(0)
		)
	return row


static func _render_factory_detail(right_vbox: VBoxContainer, sel_item: Dictionary, ctx: Dictionary) -> void:
	var state: GameState = ctx["state"] as GameState
	var eng_cnt: int = int(ctx["eng_cnt"])
	var disc_pct: int = int(ctx["disc_pct"])
	var hw_mult: float = float(ctx["hw_mult"])
	var on_goto_map: Callable = ctx["on_goto_map"] as Callable
	var on_goto_research: Callable = ctx["on_goto_research"] as Callable
	match String(sel_item.get("kind", "")):
		"hw_prod":
			_render_hw_detail(right_vbox, sel_item["data"] as Dictionary, ctx)
		"factory_site":
			_render_site_detail(right_vbox, sel_item["data"] as Dictionary, ctx)
		"ext_foundry":
			_render_foundry_detail(right_vbox, sel_item["data"] as Dictionary, ctx)
		"oem_contract":
			_render_oem_detail(right_vbox, sel_item["data"] as Dictionary, ctx)
		"guide_no_hw":
			_render_no_hw_guide(right_vbox, state, eng_cnt, disc_pct, hw_mult, on_goto_research)
		"guide_no_factory":
			_render_no_factory_guide(right_vbox, state, eng_cnt, disc_pct, hw_mult, String(ctx["af_name"]), on_goto_map)
		"guide_no_oem":
			right_vbox.add_child(UiWidgets.make_empty_state("本月硬件代工委托已全部承接完毕", "推进下一月将刷新全新 OEM 订单！", "market"))
			right_vbox.add_child(_build_cost_ladder_card(state, eng_cnt, disc_pct, hw_mult))


static func _hw_discount_breakdown(state: GameState) -> Dictionary:
	var leg_disc: float = 0.0
	for m_raw in state.staff:
		var m: Dictionary = m_raw as Dictionary
		if String(m.get("room", "")) == "lab":
			leg_disc = maxf(leg_disc, float(TalentSim.legend_trait_bonus(m, "hardware").get("hw_cost_discount", 0.0)))
	var plat_disc: float = float(OperationsSim.tech_platform_bonuses(state, "hardware").get("hw_cost_disc", 0.0))
	var cto_disc: float = float(TalentSim.executive_bonus_summary(state).get("hw_cost_discount", 0.0))
	var wonder_disc: float = IndustrySim.wonder_hw_discount(state)
	var cto_mem: Dictionary = TalentSim.executive_member(state, "cto")
	return {
		"leg_disc": leg_disc, "plat_disc": plat_disc, "cto_disc": cto_disc, "wonder_disc": wonder_disc,
		"cto_name": String(cto_mem.get("name", "")) if not cto_mem.is_empty() else "",
	}


static func _render_hw_detail(right_vbox: VBoxContainer, hp: Dictionary, ctx: Dictionary) -> void:
	var state: GameState = ctx["state"] as GameState
	var total_cap: int = int(ctx["total_cap"])
	var avail_cap: int = int(ctx["avail_cap"])
	var active_foundry: Dictionary = ctx["active_foundry"] as Dictionary
	var af_id: String = String(ctx["af_id"])
	var af_name: String = String(ctx["af_name"])
	var af_rem: int = int(ctx["af_rem"])
	var eng_cnt: int = int(ctx["eng_cnt"])
	var disc_pct: int = int(ctx["disc_pct"])
	var hw_mult: float = float(ctx["hw_mult"])
	var on_action: Callable = ctx["on_action"] as Callable
	var on_goto_map: Callable = ctx["on_goto_map"] as Callable

	var hpid: int = int(hp["id"])
	var sell_p: int = int(hp.get("sell_price", 0))
	var eff_c: int = int(OperationsSim.restock_unit_cost(state, hp)["unit_cost"])
	var ext_c: int = int(FactorySim.foundry_unit_cost(state, hp, af_id)["unit_cost"])
	var active_c: int = eff_c if total_cap > 0 else ext_c
	var unit_margin: int = sell_p - active_c

	var hdr_c: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_PRIMARY if total_cap > 0 else ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE_RAISED, false, 12, 10)
	right_vbox.add_child(hdr_c)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 10)
	hdr_c.add_child(hh)
	hh.add_child(UiWidgets.make_product_thumb(int(hp.get("category_id", 15)), 56, ThemeFactory.COL_PRIMARY_SOFT))
	var htv: VBoxContainer = VBoxContainer.new()
	htv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	htv.add_theme_constant_override("separation", 4)
	hh.add_child(htv)
	htv.add_child(UiWidgets.make_label("%s（%d分 · 硬件自研）" % [String(hp["name"]), int(hp["weighted_score"])], ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true))
	var bh: HBoxContainer = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 6)
	htv.add_child(bh)
	bh.add_child(UiWidgets.make_badge("自有产线量产" if total_cap > 0 else "外协代工：" + af_name.left(8), ThemeFactory.COL_PRIMARY_SOFT if total_cap > 0 else ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_PRIMARY if total_cap > 0 else ThemeFactory.COL_AMBER_HOVER))
	bh.add_child(UiWidgets.make_badge("累计销量 %d 台" % int(hp.get("total_sold", 0)), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))

	right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
		{"label": "当前库存", "value": "%d 台" % int(hp.get("stock", 0)), "color": ThemeFactory.COL_TEXT},
		{"label": "生产单件成本", "value": ThemeFactory.fmt_money(active_c), "sub": "零售价 " + ThemeFactory.fmt_money(sell_p), "color": ThemeFactory.COL_PRIMARY},
		{"label": "单台毛利", "value": "%s¥%d" % ["+" if unit_margin >= 0 else "", unit_margin], "color": ThemeFactory.COL_GREEN_DARK if unit_margin > 0 else ThemeFactory.COL_RED_DARK},
	], true))

	# 单件成本拆解（含 CTO 硬件成本折扣）
	var bd: Dictionary = _hw_discount_breakdown(state)
	var cost_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
	right_vbox.add_child(cost_card)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 5)
	cost_card.add_child(cv)
	cv.add_child(UiWidgets.make_label("单件制造成本拆解（真实排产口径）", 13, ThemeFactory.COL_TEXT, true))
	cv.add_child(UiWidgets.make_label("• 基础物料单价：¥%d" % int(hp.get("unit_cost", 100)), 12, ThemeFactory.COL_TEXT_SUB))
	if total_cap > 0:
		cv.add_child(UiWidgets.make_label("• 自有工厂规模系数：%.2f×（直降 %d%%）" % [hw_mult, disc_pct], 12, ThemeFactory.COL_GREEN_DARK, true))
	else:
		var af_m: float = float(active_foundry.get("cost_mult", 1.20))
		cv.add_child(UiWidgets.make_label("• 外部代工系数（%s）：%.2f×（+%d%%）" % [af_name, af_m, int(round((af_m - 1.0) * 100.0))], 12, ThemeFactory.COL_AMBER_HOVER, true))
	var cto_d: float = float(bd["cto_disc"])
	var cto_s: String = ("• CTO 硬件成本折扣（%s）：-%.0f%%" % [String(bd["cto_name"]), cto_d * 100.0]) if cto_d > 0.001 else "• CTO 硬件成本折扣：0%（任命传奇 CTO 可再降硬件成本）"
	cv.add_child(UiWidgets.make_label(cto_s, 12, ThemeFactory.COL_PRIMARY if cto_d > 0.001 else ThemeFactory.COL_MUTED, cto_d > 0.001))
	var plat_d: float = float(bd["plat_disc"])
	var leg_d: float = float(bd["leg_disc"])
	var wonder_d: float = float(bd["wonder_disc"])
	if plat_d > 0.001 or leg_d > 0.001 or wonder_d > 0.001:
		cv.add_child(UiWidgets.make_label("• 研发平台/专家/奇观减免：平台 -%.0f%% · 专家 -%.0f%% · 芯片奇观 -%.0f%%" % [plat_d * 100.0, leg_d * 100.0, wonder_d * 100.0], 12, ThemeFactory.COL_PRIMARY))
	var final_line: String = ("=> 自有产线实付 ¥%d/台（底限 0.50×）· 委外补产（%s）¥%d/台" % [eff_c, af_name.left(6), ext_c]) if total_cap > 0 else ("=> 当前代工实付 ¥%d/台（底限 0.68×，自建工厂后可降至 0.50×）" % ext_c)
	cv.add_child(UiWidgets.make_label(final_line, 12, ThemeFactory.COL_TEXT, true))

	# 排产补货按钮组
	var act_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_CARD_BORDER, ThemeFactory.COL_SURFACE_RAISED)
	right_vbox.add_child(act_card)
	var av: VBoxContainer = VBoxContainer.new()
	av.add_theme_constant_override("separation", 8)
	act_card.add_child(av)
	av.add_child(UiWidgets.make_label("排产与委外补货", 13, ThemeFactory.COL_TEXT, true))
	var hbr: HFlowContainer = HFlowContainer.new()
	hbr.add_theme_constant_override("h_separation", 8)
	hbr.add_theme_constant_override("v_separation", 6)
	av.add_child(hbr)

	var bp_f: Dictionary = MarketSim.restock_batch_profile(state)
	var fq1: int = int(bp_f["fac_small"])
	var fq2: int = int(bp_f["fac_large"])
	if total_cap > 0:
		var b120: Button = Button.new()
		b120.text = "工厂排产 +%d (%s)" % [fq1, ThemeFactory.fmt_compact_money(eff_c * fq1)]
		if avail_cap < fq1:
			b120.disabled = true
			b120.tooltip_text = "本月剩余产能不足（需 %d / 剩 %d 台）" % [fq1, avail_cap]
			ThemeFactory.style_ghost_button(b120, ThemeFactory.COL_MUTED)
		else:
			ThemeFactory.style_accent_button(b120, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			UiWidgets.apply_affordability(b120, state.cash, eff_c * fq1)
		b120.pressed.connect(func() -> void: on_action.call(FactorySim.produce_own_hardware(state, hpid, fq1), "cash"))
		hbr.add_child(b120)

		if avail_cap >= fq2:
			var b240: Button = Button.new()
			b240.text = "批量排产 +%d (%s)" % [fq2, ThemeFactory.fmt_compact_money(eff_c * fq2)]
			ThemeFactory.style_ghost_button(b240, ThemeFactory.COL_TEAL)
			UiWidgets.apply_affordability(b240, state.cash, eff_c * fq2)
			b240.pressed.connect(func() -> void: on_action.call(FactorySim.produce_own_hardware(state, hpid, fq2), "cash"))
			hbr.add_child(b240)
		elif af_rem > 0:
			var ov_q: int = mini(int(active_foundry.get("batch_small", 40)), af_rem)
			var b_ov: Button = Button.new()
			b_ov.text = "委外补产 +%d (%s)" % [ov_q, ThemeFactory.fmt_compact_money(ext_c * ov_q)]
			b_ov.tooltip_text = "自有产能已满，临时委托【%s】补产（单价 %s）" % [af_name, ThemeFactory.fmt_money(ext_c)]
			ThemeFactory.style_ghost_button(b_ov, ThemeFactory.COL_AMBER_HOVER)
			UiWidgets.apply_affordability(b_ov, state.cash, ext_c * ov_q)
			b_ov.pressed.connect(func() -> void: on_action.call(FactorySim.commission_external_foundry(state, hpid, af_id, ov_q), "cash"))
			hbr.add_child(b_ov)
	else:
		var eb1: int = int(active_foundry.get("batch_small", 40))
		var eb2: int = int(active_foundry.get("batch_large", 80))
		var q1_eff: int = mini(eb1, af_rem)
		var q2_eff: int = mini(eb2, af_rem)
		var b_ext1: Button = Button.new()
		b_ext1.text = "委托代工 +%d" % (q1_eff if q1_eff > 0 else eb1)
		if af_rem <= 0:
			b_ext1.disabled = true
			b_ext1.tooltip_text = "本月【%s】代工配额已用尽，可切换代工厂或下月再产" % af_name
			ThemeFactory.style_ghost_button(b_ext1, ThemeFactory.COL_MUTED)
		else:
			ThemeFactory.style_accent_button(b_ext1, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			UiWidgets.apply_affordability(b_ext1, state.cash, ext_c * q1_eff)
			b_ext1.pressed.connect(func() -> void: on_action.call(FactorySim.commission_external_foundry(state, hpid, af_id, q1_eff), "cash"))
		hbr.add_child(b_ext1)

		var b_ext2: Button = Button.new()
		b_ext2.text = "批量代工 +%d" % (q2_eff if q2_eff > 0 else eb2)
		if af_rem <= q1_eff:
			b_ext2.disabled = true
			b_ext2.tooltip_text = "剩余代工配额不足大批量（剩 %d 台）" % af_rem
			ThemeFactory.style_ghost_button(b_ext2, ThemeFactory.COL_MUTED)
		else:
			ThemeFactory.style_ghost_button(b_ext2, ThemeFactory.COL_TEAL)
			UiWidgets.apply_affordability(b_ext2, state.cash, ext_c * q2_eff)
			b_ext2.pressed.connect(func() -> void: on_action.call(FactorySim.commission_external_foundry(state, hpid, af_id, q2_eff), "cash"))
		hbr.add_child(b_ext2)

		var b_map: Button = Button.new()
		b_map.text = "去地图选址建厂 →"
		ThemeFactory.style_ghost_button(b_map, ThemeFactory.COL_PRIMARY)
		UiWidgets.attach_button_juice(b_map)
		b_map.pressed.connect(on_goto_map)
		hbr.add_child(b_map)

	right_vbox.add_child(_build_cost_ladder_card(state, eng_cnt, disc_pct, hw_mult))


static func _render_site_detail(right_vbox: VBoxContainer, f_site: Dictionary, ctx: Dictionary) -> void:
	var state: GameState = ctx["state"] as GameState
	var data: DataLoader = ctx["data"] as DataLoader
	var eng_cnt: int = int(ctx["eng_cnt"])
	var disc_pct: int = int(ctx["disc_pct"])
	var hw_mult: float = float(ctx["hw_mult"])
	var on_action: Callable = ctx["on_action"] as Callable
	var on_goto_map: Callable = ctx["on_goto_map"] as Callable

	var f_lid: int = int(f_site.get("landmark_id", -1))
	var f_lv: int = int(f_site.get("level", 1))
	var f_cap: int = int(f_site.get("factory_capacity", 0))
	var f_lm: Dictionary = data.landmarks_by_id.get(f_lid, {}) if data != null else {}
	var is_max_f: bool = f_lv >= 5
	var up_cost: int = EstateSim.current_upgrade_cost(state, f_lv, f_lm, "factory")
	var up_cap_now: int = EstateSim.site_factory_capacity(state, f_cap)
	# 预览与实际扩建共用绝对公式，不能假设每级固定 +260（直接买断/自建/租赁升级曲线不同）。
	var up_cap_next: int = EstateSim.site_factory_capacity(state, EstateSim.factory_capacity_for_level(f_lm, f_lv + 1))

	var up_card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE_RAISED, false, 12, 10)
	right_vbox.add_child(up_card)
	var up_row: HBoxContainer = HBoxContainer.new()
	up_row.add_theme_constant_override("separation", 8)
	up_card.add_child(up_row)
	var f_title: String = ("%s（已满级 Lv.5）" % String(f_site.get("name", "自有工厂"))) if is_max_f else ("扩建%s 至 Lv.%d" % [String(f_site.get("name", "自有工厂")), f_lv + 1])
	var up_lbl: Label = UiWidgets.make_label(f_title, ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true)
	up_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up_row.add_child(up_lbl)
	up_row.add_child(UiWidgets.make_badge("已达最高等级 Lv.5" if is_max_f else ("Lv.%d → Lv.%d" % [f_lv, f_lv + 1]), ThemeFactory.COL_AMBER_SOFT if is_max_f else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_AMBER_HOVER if is_max_f else ThemeFactory.COL_GREEN_DARK))

	var metrics: Array = [
		{"label": "当前状态", "value": "满级产线", "color": ThemeFactory.COL_AMBER_HOVER},
		{"label": "当前月产能", "value": "%d 台" % up_cap_now, "color": ThemeFactory.COL_PRIMARY},
		{"label": "工厂等级", "value": "Lv.5 (上限)", "color": ThemeFactory.COL_TEXT},
	] if is_max_f else [
		{"label": "扩建费用", "value": ThemeFactory.fmt_compact_money(up_cost), "color": ThemeFactory.COL_AMBER_HOVER},
		{"label": "月产能", "value": "%d → %d 台" % [up_cap_now, up_cap_next], "color": ThemeFactory.COL_PRIMARY},
		{"label": "扩建后等级", "value": "Lv.%d" % (f_lv + 1), "color": ThemeFactory.COL_TEXT},
	]
	right_vbox.add_child(UiWidgets.make_metric_triplet_bay(metrics, true))

	var act_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
	right_vbox.add_child(act_card)
	var av: VBoxContainer = VBoxContainer.new()
	av.add_theme_constant_override("separation", 8)
	act_card.add_child(av)
	var up_btn_row: HBoxContainer = HBoxContainer.new()
	up_btn_row.add_theme_constant_override("separation", 8)
	av.add_child(up_btn_row)
	var b_up: Button = Button.new()
	var can_up_now: bool = (not is_max_f) and state.cash >= up_cost
	b_up.text = "已满级" if is_max_f else ("立即扩建" if can_up_now else "现金不足 · 差%s" % ThemeFactory.fmt_compact_money(up_cost - state.cash))
	b_up.custom_minimum_size = Vector2(148.0 if not can_up_now and not is_max_f else 120.0, 34.0)
	if is_max_f:
		b_up.disabled = true
		b_up.tooltip_text = "该工厂已达最高等级 Lv.5"
		ThemeFactory.style_ghost_button(b_up, ThemeFactory.COL_MUTED)
	else:
		ThemeFactory.style_role_button(b_up, "primary", 8)
		UiWidgets.attach_button_juice(b_up)
		UiWidgets.apply_affordability(b_up, state.cash, up_cost)
		b_up.pressed.connect(func() -> void: on_action.call(EstateSim.upgrade_site(state, f_lid, data), "cash"))
	up_btn_row.add_child(b_up)

	var b_map: Button = Button.new()
	b_map.text = "去地图查看地标 →"
	ThemeFactory.style_ghost_button(b_map, ThemeFactory.COL_TEAL, 8)
	UiWidgets.attach_button_juice(b_map)
	b_map.pressed.connect(on_goto_map)
	up_btn_row.add_child(b_map)

	var up_note_s: String = "该厂区已达最高等级 Lv.5，当前月产能 %d 台。" % up_cap_now if is_max_f else ("扩建即时生效：月产能 +%d 台、工位 +8 人/级，无施工工期。" % (up_cap_next - up_cap_now))
	var up_note: Label = UiWidgets.make_label(up_note_s, 12, ThemeFactory.COL_TEXT_SUB)
	up_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av.add_child(up_note)
	right_vbox.add_child(_build_cost_ladder_card(state, eng_cnt, disc_pct, hw_mult))


static func _render_foundry_detail(right_vbox: VBoxContainer, ef: Dictionary, ctx: Dictionary) -> void:
	var state: GameState = ctx["state"] as GameState
	var total_cap: int = int(ctx["total_cap"])
	var af_id: String = String(ctx["af_id"])
	var hw_prods: Array = ctx["hw_prods"] as Array
	var on_action: Callable = ctx["on_action"] as Callable
	var on_goto_map: Callable = ctx["on_goto_map"] as Callable
	var on_select_foundry: Callable = ctx["on_select_foundry"] as Callable

	var ef_id: String = String(ef["id"])
	var ef_name: String = String(ef["name"])
	var is_sel_ef: bool = (ef_id == af_id)
	var ef_rem: int = int(ef["remaining_cap"])
	var ef_own: int = int(ef.get("own_remaining_cap", 0))
	var ef_pool: int = int(ef.get("pool_remaining_cap", 0))

	var hdr_c: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_AGENCY if is_sel_ef else ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE_RAISED, false, 12, 10)
	right_vbox.add_child(hdr_c)
	var hv: VBoxContainer = VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	hdr_c.add_child(hv)
	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 8)
	hv.add_child(top_h)
	var nl: Label = UiWidgets.make_label(ef_name, ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(nl)
	if is_sel_ef:
		top_h.add_child(UiWidgets.make_badge("✓ 当前委产厂", ThemeFactory.COL_AGENCY, Color.WHITE))
	top_h.add_child(UiWidgets.make_badge("+%d%% 代工加价" % int(ef["markup_pct"]), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	var desc_l: Label = UiWidgets.make_label(String(ef["desc"]), 12, ThemeFactory.COL_TEXT_SUB)
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(desc_l)

	right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
		{"label": "本厂本月剩余", "value": "%d / %d 台" % [ef_own, int(ef["monthly_cap"])], "color": ThemeFactory.COL_PRIMARY if ef_own > 0 else ThemeFactory.COL_RED_DARK},
		{"label": "共享外协池剩余", "value": "%d / %d 台" % [ef_pool, FactorySim.shared_outsource_pool_cap(state)], "color": ThemeFactory.COL_AGENCY_DARK if ef_pool > 0 else ThemeFactory.COL_RED_DARK},
		{"label": "实际可委托上限", "value": "%d 台" % ef_rem, "sub": "单批 %d / %d 台" % [int(ef["batch_small"]), int(ef["batch_large"])], "color": ThemeFactory.COL_TEXT},
	], true))

	var btn_bar: HFlowContainer = HFlowContainer.new()
	btn_bar.add_theme_constant_override("h_separation", 8)
	btn_bar.add_theme_constant_override("v_separation", 6)
	right_vbox.add_child(btn_bar)
	if not is_sel_ef and on_select_foundry.is_valid():
		var b_sel: Button = Button.new()
		b_sel.text = "切换为当前委托代工厂"
		b_sel.tooltip_text = "切换工厂工作台当前委托代工厂（卖场自动补货默认走最高已解锁代工厂）"
		ThemeFactory.style_role_button(b_sel, "agency", 8)
		UiWidgets.attach_button_juice(b_sel)
		b_sel.pressed.connect(func() -> void: on_select_foundry.call(ef_id))
		btn_bar.add_child(b_sel)
	if total_cap <= 0:
		var b_map: Button = UiWidgets.make_icon_button("去地图选址建厂 →", "estate", 168.0)
		ThemeFactory.style_accent_button(b_map, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
		b_map.pressed.connect(on_goto_map)
		btn_bar.add_child(b_map)

	if not hw_prods.is_empty():
		var cto_pct: int = int(round(float(_hw_discount_breakdown(state)["cto_disc"]) * 100.0))
		var prod_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		right_vbox.add_child(prod_card)
		var pv: VBoxContainer = VBoxContainer.new()
		pv.add_theme_constant_override("separation", 6)
		prod_card.add_child(pv)
		pv.add_child(UiWidgets.make_label("直接委托【%s】生产在研上市硬件（CTO 减免 -%d%%）" % [ef_name.left(8), cto_pct], 12, ThemeFactory.COL_TEXT, true))
		for hp_raw in hw_prods:
			var hp: Dictionary = hp_raw as Dictionary
			var hpid: int = int(hp["id"])
			var ext_c: int = int(FactorySim.foundry_unit_cost(state, hp, ef_id)["unit_cost"])
			var q_sm: int = mini(int(ef["batch_small"]), ef_rem)
			var pr_row: HBoxContainer = HBoxContainer.new()
			pr_row.add_theme_constant_override("separation", 8)
			pv.add_child(pr_row)
			var pl: Label = UiWidgets.make_label("%s · 库存 %d · 单价 %s" % [String(hp["name"]), int(hp.get("stock", 0)), ThemeFactory.fmt_money(ext_c)], 12, ThemeFactory.COL_TEXT_SUB)
			pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pr_row.add_child(pl)
			var b_go: Button = Button.new()
			b_go.text = "委托 +%d (%s)" % [q_sm if q_sm > 0 else int(ef["batch_small"]), ThemeFactory.fmt_compact_money(ext_c * maxi(1, q_sm))]
			b_go.disabled = ef_rem <= 0
			ThemeFactory.style_role_button(b_go, "gold" if ef_rem > 0 else "secondary", 7)
			if ef_rem > 0:
				UiWidgets.apply_affordability(b_go, state.cash, ext_c * q_sm)
				b_go.pressed.connect(func() -> void: on_action.call(FactorySim.commission_external_foundry(state, hpid, ef_id, q_sm), "cash"))
			pr_row.add_child(b_go)


static func _render_oem_detail(right_vbox: VBoxContainer, c: Dictionary, ctx: Dictionary) -> void:
	var state: GameState = ctx["state"] as GameState
	var total_cap: int = int(ctx["total_cap"])
	var avail_cap: int = int(ctx["avail_cap"])
	var eng_cnt: int = int(ctx["eng_cnt"])
	var cap_bar: UiWidgets.FactoryCapacityBar = ctx["cap_bar"] as UiWidgets.FactoryCapacityBar
	var on_action: Callable = ctx["on_action"] as Callable
	var on_goto_map: Callable = ctx["on_goto_map"] as Callable

	var cid_o: int = int(c["id"])
	var units: int = int(c["units"])
	var prof: int = int(c["total_profit"])
	var eff_oem_rep: int = 0 if state.factory_used_this_month > 0 else int(c["rep_gain"])
	var rep_oem_txt: String = "声望 +%d" % eff_oem_rep if eff_oem_rep > 0 else "声望 +0(本月已获)"
	var qc_cap_per_eng: int = maxi(350, int(round(350.0 * EstateSim.era_factory_capacity_scale(state.year))))
	var qc_total_cap: int = eng_cnt * qc_cap_per_eng
	var qc_ok: bool = eng_cnt >= 1 and (state.factory_used_this_month + units <= qc_total_cap)

	var oc: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE_RAISED, false, 12, 10)
	right_vbox.add_child(oc)
	var oh: HBoxContainer = HBoxContainer.new()
	oh.add_theme_constant_override("separation", 10)
	oc.add_child(oh)
	oh.add_child(UiWidgets.make_product_thumb(int(c.get("category_id", 15)), 56, ThemeFactory.COL_AMBER_SOFT))
	var ov: VBoxContainer = VBoxContainer.new()
	ov.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ov.add_theme_constant_override("separation", 4)
	oh.add_child(ov)
	ov.add_child(UiWidgets.make_label(String(c["item_name"]), ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true))
	ov.add_child(UiWidgets.make_label("委托方：%s · %s" % [String(c["client_name"]), rep_oem_txt], 12, ThemeFactory.COL_TEXT_SUB))

	right_vbox.add_child(UiWidgets.make_metric_triplet_bay([
		{"label": "产能需求 / 空闲", "value": "%d / %d 台" % [units, avail_cap], "color": ThemeFactory.COL_PRIMARY if (total_cap > 0 and avail_cap >= units) else ThemeFactory.COL_RED_DARK},
		{"label": "合同 − 耗材", "value": "%s − %s" % [ThemeFactory.fmt_compact_money(int(c.get("gross_total", prof))), ThemeFactory.fmt_compact_money(int(c.get("material_cost", 0)))], "color": ThemeFactory.COL_TEXT},
		{"label": "净赚加工费", "value": ThemeFactory.fmt_money(prof), "color": ThemeFactory.COL_GREEN_DARK},
	], true))

	var qc_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if qc_ok else ThemeFactory.COL_AMBER, ThemeFactory.COL_GREEN_SOFT if qc_ok else ThemeFactory.COL_AMBER_SOFT)
	right_vbox.add_child(qc_card)
	var qv: VBoxContainer = VBoxContainer.new()
	qv.add_theme_constant_override("separation", 4)
	qc_card.add_child(qv)
	qv.add_child(UiWidgets.make_label("品控门禁与产线校验", 13, ThemeFactory.COL_GREEN_DARK if qc_ok else ThemeFactory.COL_AMBER_HOVER, true))
	var qcl1: Label = UiWidgets.make_label("• 研发室品控工程师：%d 人（单人承载 %d 台/月 · 本月品控总上限 %d 台）" % [eng_cnt, qc_cap_per_eng, qc_total_cap], 12, ThemeFactory.COL_TEXT_SUB)
	qcl1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; qv.add_child(qcl1)
	var qcl2: Label = UiWidgets.make_label("• 接单条件：须拥有自有工厂、本月空闲产能 ≥ %d 台，且在编品控工程师 ≥ 1 人。" % units, 12, ThemeFactory.COL_TEXT_SUB)
	qcl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; qv.add_child(qcl2)

	var act_hb: HFlowContainer = HFlowContainer.new()
	act_hb.add_theme_constant_override("h_separation", 8)
	act_hb.add_theme_constant_override("v_separation", 6)
	right_vbox.add_child(act_hb)

	var b_acc: Button = Button.new()
	b_acc.text = "接单赚 %s" % ThemeFactory.fmt_compact_money(prof)
	b_acc.custom_minimum_size = Vector2(144.0, 38.0)
	var can_accept_oem: bool = total_cap > 0 and avail_cap >= units and eng_cnt >= 1
	if can_accept_oem:
		ThemeFactory.style_accent_button(b_acc, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
	else:
		ThemeFactory.style_ghost_button(b_acc, ThemeFactory.COL_MUTED)
		b_acc.disabled = true
		b_acc.tooltip_text = "请先前往地图租建【生产工厂】" if total_cap <= 0 else ("须在研发室配置至少 1 名工程师负责品控方可接单" if eng_cnt < 1 else ("本月空闲产能不足（需 %d / 剩 %d 台）" % [units, avail_cap]))
	if cap_bar != null:
		b_acc.mouse_entered.connect(func() -> void:
			if is_instance_valid(cap_bar):
				cap_bar.set_preview_units(units)
		)
		b_acc.mouse_exited.connect(func() -> void:
			if is_instance_valid(cap_bar):
				cap_bar.set_preview_units(0)
		)
	b_acc.pressed.connect(func() -> void: on_action.call(FactorySim.accept_oem_contract(state, cid_o), "cash"))
	act_hb.add_child(b_acc)

	if total_cap <= 0:
		var b_map: Button = UiWidgets.make_icon_button("去地图选址建厂 →", "estate", 168.0)
		ThemeFactory.style_accent_button(b_map, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
		b_map.pressed.connect(on_goto_map)
		act_hb.add_child(b_map)


static func _render_no_hw_guide(right_vbox: VBoxContainer, state: GameState, eng_cnt: int, disc_pct: int, hw_mult: float, on_goto_research: Callable) -> void:
	var e_hw: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_RAISED)
	right_vbox.add_child(e_hw)
	var ehv: VBoxContainer = VBoxContainer.new()
	ehv.add_theme_constant_override("separation", 8)
	e_hw.add_child(ehv)
	ehv.add_child(UiWidgets.make_label("暂无自有硬件自研产品", ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true))
	var ehd: Label = UiWidgets.make_label("前往【研发中心】立项硬件赛道（如软盘驱动器、显卡、汉卡、主板、CPU 或 AI 算力卡）上市后，即可在此由自有工厂低成本量产，同时可先承接外部 OEM 硬件代工稳定盈利！", 12, ThemeFactory.COL_TEXT_SUB)
	ehd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ehv.add_child(ehd)
	if on_goto_research.is_valid():
		var rd_ok: bool = ProgressionSim.is_unlocked(state, "research")
		var b_go_rd: Button = Button.new()
		b_go_rd.text = "前往研发中心立项硬件 →" if rd_ok else "招募研发员以开启研发中心"
		b_go_rd.disabled = not rd_ok
		b_go_rd.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b_go_rd.custom_minimum_size = Vector2(236.0, 36.0)
		ThemeFactory.style_role_button(b_go_rd, "primary" if rd_ok else "secondary", 8)
		if rd_ok:
			UiWidgets.attach_button_juice(b_go_rd)
			b_go_rd.pressed.connect(on_goto_research)
		ehv.add_child(b_go_rd)
	right_vbox.add_child(_build_cost_ladder_card(state, eng_cnt, disc_pct, hw_mult))


static func _render_no_factory_guide(right_vbox: VBoxContainer, state: GameState, eng_cnt: int, disc_pct: int, hw_mult: float, af_name: String, on_goto_map: Callable) -> void:
	var cta_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_PRIMARY_SOFT)
	right_vbox.add_child(cta_c)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	cta_c.add_child(cv)
	cv.add_child(UiWidgets.make_label("外部代工起步模式 · 资金充裕后再自建工厂", ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true))
	var cd: Label = UiWidgets.make_label("当前可直接在【外部合作代工】页签选用【%s】委托生产自研硬件；等规模起来后再到【地图】租建自有工厂，即可直降 15%%~36%% 成本并承接高利 OEM 订单！" % af_name, 12, ThemeFactory.COL_TEXT_SUB)
	cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(cd)
	var b_map: Button = UiWidgets.make_icon_button("去地图选址建厂 →", "estate", 168.0)
	b_map.custom_minimum_size = Vector2(168.0, 38.0)
	ThemeFactory.style_accent_button(b_map, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
	b_map.pressed.connect(on_goto_map)
	cv.add_child(b_map)
	right_vbox.add_child(_build_cost_ladder_card(state, eng_cnt, disc_pct, hw_mult))


static func _build_cost_ladder_card(state: GameState, eng_cnt: int, disc_pct: int, hw_mult: float) -> PanelContainer:
	var eff_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE_ALT)
	var efv: VBoxContainer = VBoxContainer.new()
	efv.add_theme_constant_override("separation", 6)
	eff_c.add_child(efv)
	efv.add_child(UiWidgets.make_label("工厂效能与硬件制造成本阶梯", 13, ThemeFactory.COL_TEXT, true))
	if EstateSim.sites_by_role(state, "factory").size() >= 2:
		var share := roundi(EstateSim.factory_procurement_share(state.year) * 100.0)
		efv.add_child(UiWidgets.make_label("各厂产能全部可用。采购折扣按最大工厂全部产能、其他工厂 %d%% 的产能计算。" % share, 12, ThemeFactory.COL_TEXT_SUB, true))
	var tier_rows: Array = [
		{"name": "无自有工厂（外协代工）", "rate": "1.20× 外协加价 (+20%)", "active": disc_pct == 0},
		{"name": "商办型生产基地", "rate": "0.85× 直降 15%+", "active": disc_pct > 0 and disc_pct < 24},
		{"name": "工业基地 / 规模产线", "rate": ("当前 %.2f× (直降%d%%)" % [hw_mult, disc_pct]) if disc_pct >= 24 else "0.64× 最高直降 36%", "active": disc_pct >= 24},
	]
	for tr_raw in tier_rows:
		var tr_item: Dictionary = tr_raw as Dictionary
		var is_act: bool = bool(tr_item["active"])
		var tr_box: PanelContainer = PanelContainer.new()
		tr_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if is_act else ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_GREEN if is_act else ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 6))
		efv.add_child(tr_box)
		var thb2: HBoxContainer = HBoxContainer.new()
		tr_box.add_child(thb2)
		var tnl: Label = UiWidgets.make_label(("✓ " if is_act else "") + String(tr_item["name"]), 12, ThemeFactory.COL_GREEN_DARK if is_act else ThemeFactory.COL_TEXT_SUB, is_act)
		tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		thb2.add_child(tnl)
		thb2.add_child(UiWidgets.make_badge(String(tr_item["rate"]), ThemeFactory.COL_GREEN if is_act else ThemeFactory.COL_SURFACE_SOFT, Color.WHITE if is_act else ThemeFactory.COL_TEXT_SUB))

	var bd: Dictionary = _hw_discount_breakdown(state)
	var cto_d: float = float(bd["cto_disc"])
	var cto_txt: String = "CTO 硬件成本额外折扣：-%.0f%%（%s）" % [cto_d * 100.0, String(bd["cto_name"])] if cto_d > 0.001 else "CTO 硬件成本额外折扣：0%（任命传奇 CTO 可进一步压低硬件成本）"
	efv.add_child(UiWidgets.make_label(cto_txt, 12, ThemeFactory.COL_PRIMARY if cto_d > 0.001 else ThemeFactory.COL_MUTED, cto_d > 0.001))

	var qc_wrap: PanelContainer = PanelContainer.new()
	qc_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if eng_cnt >= 1 else ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GREEN if eng_cnt >= 1 else ThemeFactory.COL_AMBER, 7, 1, 9, 5))
	efv.add_child(qc_wrap)
	var qc_lbl: Label = UiWidgets.make_label("品控工程师在编：%d 人（%s）" % [eng_cnt, "已达 OEM 接单品控标准" if eng_cnt >= 1 else "须招募至少 1 名研发工程师方可接单"], 12, ThemeFactory.COL_GREEN_DARK if eng_cnt >= 1 else ThemeFactory.COL_AMBER_HOVER, true)
	qc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qc_wrap.add_child(qc_lbl)
	return eff_c
