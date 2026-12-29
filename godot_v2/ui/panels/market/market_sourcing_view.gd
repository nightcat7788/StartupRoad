class_name MarketSourcingView
extends RefCounted

# 卖场子视图：签约进货大厅主副双栏（时代货架 201 款选品决策台 + 友商在售新品代理/版权收购）
# 左 38% 独立滚动极简清单（含筛选/搜索/排序 ▾）+ 右 62% 独立滚动选品检视器；零裸色值，字号 >= 12

static var cat_filter: String = "all"
static var sort_mode: String = "default"
static var search_keyword: String = ""
static var search_draft: String = ""
static var page_index: int = 0
static var selected_catalog_pid: int = -1
static var selected_rival_pid: int = -1
static var narrow_detail_open: bool = false



static func reset_filters() -> void:
	cat_filter = "all"
	sort_mode = "default"
	search_keyword = ""
	search_draft = ""
	page_index = 0
	selected_catalog_pid = -1
	selected_rival_pid = -1
	narrow_detail_open = false


static func reset_view_state() -> void:
	reset_filters()


static func _sort_label(mode: String) -> String:
	match mode:
		"profit_desc":
			return "首月毛利↓"
		"payback_asc":
			return "授权费回收↑"
		"margin_desc":
			return "单台毛利↓"
		"entry_asc":
			return "首进门槛↑"
		"life_desc":
			return "剩余寿命↓"
		_:
			return "时代默认"


static func _short_cat_label(cat_id: int, raw_name: String) -> String:
	const SHORT_CATS: Dictionary = {
		0: "办公软件",
		1: "财务软件",
		2: "游戏软件",
		3: "应用工具",
		4: "多媒体",
		5: "系统软件",
		6: "AI软件",
		7: "外设硬件",
		8: "磁盘存储",
		9: "显卡图形",
		10: "声网硬件",
		11: "汉卡排版",
		12: "调制解调",
		13: "光驱存储",
		15: "电脑主板",
		16: "芯片主机",
		17: "即时通讯",
		18: "智能手机",
		19: "云计算",
		20: "AI芯片",
	}
	if SHORT_CATS.has(cat_id):
		return String(SHORT_CATS[cat_id])
	var base: String = raw_name.split("/")[0].split("(")[0].strip_edges()
	if base.length() > 4 and base.ends_with("软件"):
		base = base.substr(0, base.length() - 2)
	return "科技" if base.is_empty() else base.left(4)


static func _short_vendor_label(vendor_s: String) -> String:
	var s: String = vendor_s.strip_edges()
	if s.length() <= 4:
		return s
	for suf in ["实验室", "科技", "软件", "工程", "设备", "网络", "系统"]:
		if s.ends_with(suf) and s.length() - suf.length() >= 2:
			s = s.substr(0, s.length() - suf.length())
			break
	return s.left(6)


static func compact_layout(body: Control) -> bool:
	if not body.is_inside_tree():
		return false
	var vp := body.get_viewport_rect().size
	return vp.x < 960.0 or (ThemeFactory.touch_mode_active and (vp.x <= 1150.0 or vp.y <= 660.0))


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	active_tab: int,
	on_tab: Callable,
	on_notify: Callable,
	on_open_panel: Callable,
	on_guide_pulse: Callable,
	on_goto_map: Callable = Callable(),
	precomputed_avail: Array = []
) -> void:
	var avail_cat: Array = precomputed_avail if not precomputed_avail.is_empty() else MarketSim.available_catalog(state, data)

	# 顶部双源切换紧凑行
	var source_tabs: PanelContainer = UiWidgets.make_segmented_tab_bar([
		{"id": 2, "label": "时代货架选品 (%d)" % avail_cat.size(), "icon": "blueprint", "accent": ThemeFactory.COL_AGENCY},
		{"id": 3, "label": "友商在售新品 (%d)" % state.rival_products.size(), "icon": "trophy", "accent": ThemeFactory.COL_GOLD},
	], 3 if active_tab == 3 else 2, func(sel_tab: Variant) -> void:
		narrow_detail_open = false
		on_tab.call(int(sel_tab))
	, ThemeFactory.COL_AGENCY)
	body.add_child(source_tabs)

	if active_tab == 3:
		_render_rival_sourcing(body, state, data, on_tab, on_notify, on_open_panel)
		return

	_render_catalog_sourcing(body, avail_cat, state, data, on_tab, on_notify, on_guide_pulse, on_goto_map)


static func _render_slots_full_bar(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	max_ag: int,
	on_tab: Callable,
	on_notify: Callable,
	on_goto_map: Callable
) -> void:
	var full_bar: PanelContainer = PanelContainer.new()
	full_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 10, 5))
	body.add_child(full_bar)
	var fhb: HBoxContainer = HBoxContainer.new()
	fhb.add_theme_constant_override("separation", 8)
	full_bar.add_child(fhb)
	var at_cap: bool = max_ag >= EstateSim.AGENCY_SLOT_CAP
	var flbl: Label = UiWidgets.make_label(
		("代理柜位已达全司上限（%d/%d）：请回【我的在售货架】清仓腾位（扩建卖场仅增客流吞吐，不再增加柜位）。" % [state.agencies.size(), max_ag]) if at_cap else ("代理柜位已满（%d/%d）：可升级展厅/扩建卖场，或回货架清仓腾位。" % [state.agencies.size(), max_ag]),
		ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER, true
	)
	flbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fhb.add_child(flbl)

	if not at_cap:
		var s_lvl_f: int = EstateSim.facility_level(state, "sales")
		var s_max_f: int = EstateSim.facility_max_level("sales")
		var b_exp_slot: Button = Button.new()
		b_exp_slot.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(26.0))
		if s_lvl_f < s_max_f:
			var fc_next: int = EstateSim.facility_upgrade_cost(state, "sales", s_lvl_f + 1)
			var g_fac: int = EstateSim.effective_slot_gain(state, 3)
			b_exp_slot.text = "升级展厅 +%d柜位 (%s)" % [g_fac, ThemeFactory.fmt_compact_money(fc_next)]
			ThemeFactory.style_role_button(b_exp_slot, "gold", 6)
			UiWidgets.apply_affordability(b_exp_slot, state.cash, fc_next)
			b_exp_slot.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_office_facility(state, "sales"), "unlock"))
		else:
			var up_site: Dictionary = {}
			for os_raw in state.owned_sites:
				var os_it: Dictionary = os_raw as Dictionary
				var os_r: String = String(os_it.get("role", ""))
				if String(os_it.get("city", "zgc")) != "sv" and (os_r == "store" or os_r == "hq") and not EstateSim.is_site_inactive(String(os_it.get("mode", ""))) and int(os_it.get("level", 1)) < 5:
					if up_site.is_empty() or (os_r == "store" and String(up_site.get("role", "")) != "store"):
						up_site = os_it
			if not up_site.is_empty():
				var up_id: int = int(up_site.get("landmark_id", -1))
				var up_lv: int = int(up_site.get("level", 1))
				var up_c: int = EstateSim.current_upgrade_cost(state, up_lv, data.landmarks_by_id.get(up_id, {}), String(up_site.get("role", "")))
				var add_n: int = EstateSim.effective_slot_gain(state, 2 if String(up_site.get("role", "")) == "store" else 1)
				var r_nm: String = "卖场" if String(up_site.get("role", "")) == "store" else "总部"
				b_exp_slot.text = "扩建%s +%d柜位 (%s)" % [r_nm, add_n, ThemeFactory.fmt_compact_money(up_c)]
				ThemeFactory.style_role_button(b_exp_slot, "gold", 6)
				UiWidgets.apply_affordability(b_exp_slot, state.cash, up_c)
				b_exp_slot.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_site(state, up_id, data), "unlock"))
			else:
				var g_new: int = EstateSim.effective_slot_gain(state, 2)
				b_exp_slot.text = "去地图新开卖场 +%d柜位 →" % g_new
				ThemeFactory.style_role_button(b_exp_slot, "agency", 6)
				b_exp_slot.pressed.connect(func() -> void: on_goto_map.call("store"))
		UiWidgets.attach_button_juice(b_exp_slot)
		fhb.add_child(b_exp_slot)

	var b_free: Button = Button.new()
	b_free.text = "去货架清仓腾位 →"
	b_free.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(26.0))
	UiWidgets.style_console_key(b_free, false, ThemeFactory.COL_GOLD, true)
	UiWidgets.attach_button_juice(b_free)
	b_free.pressed.connect(func() -> void: on_tab.call(0))
	fhb.add_child(b_free)


static func _render_catalog_sourcing(
	body: VBoxContainer,
	avail: Array,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_guide_pulse: Callable,
	on_goto_map: Callable
) -> void:
	var max_ag: int = EstateSim.max_agency_slots(state)
	var slots_full: bool = state.agencies.size() >= max_ag
	if slots_full:
		_render_slots_full_bar(body, state, data, max_ag, on_tab, on_notify, on_goto_map)

	var enriched: Array = []
	var cnt_sw: int = 0
	var cnt_hw: int = 0
	var cnt_rising: int = 0
	var cnt_afford: int = 0
	var cnt_unsigned: int = 0
	var estimates := MarketSim.estimate_catalog_batch(state, data, avail)
	for i in avail.size():
		var p: Dictionary = avail[i]
		var cat: Dictionary = data.categories_by_id.get(int(p.get("category_id", 0)), {})
		var kind: String = String(cat.get("kind", "software"))
		var eco: Dictionary = estimates[i]
		var ttag: Dictionary = MarketSim.catalog_trend_tag(state, data, p)
		var tcode: String = String(ttag.get("code", "steady"))
		var signed: bool = bool(p.get("is_signed", false))
		var entry_cost: int = int(eco.get("need_cash", 0))
		if kind == "hardware":
			cnt_hw += 1
		else:
			cnt_sw += 1
		if tcode == "hotspot":
			cnt_rising += 1
		if not signed:
			cnt_unsigned += 1
		if not signed and state.cash >= entry_cost:
			cnt_afford += 1
		enriched.append({
			"p": p,
			"cat": cat,
			"kind": kind,
			"eco": eco,
			"ttag": ttag,
			"tcode": tcode,
		})

	var filtered: Array = []
	var kw_low: String = search_keyword.to_lower()
	for rec_raw in enriched:
		var rec: Dictionary = rec_raw as Dictionary
		var p_it: Dictionary = rec["p"] as Dictionary
		var cat_it: Dictionary = rec["cat"] as Dictionary
		var eco_it: Dictionary = rec["eco"] as Dictionary
		if cat_filter == "software" and String(rec["kind"]) != "software":
			continue
		if cat_filter == "hardware" and String(rec["kind"]) != "hardware":
			continue
		if cat_filter == "rising" and String(rec["tcode"]) != "hotspot":
			continue
		if cat_filter == "affordable" and (bool(p_it.get("is_signed", false)) or state.cash < int(eco_it.get("need_cash", 0))):
			continue
		if cat_filter == "hide_signed" and bool(p_it.get("is_signed", false)):
			continue
		if not kw_low.is_empty():
			var hay: String = ("%s %s %s" % [String(p_it.get("name", "")), String(p_it.get("vendor", "")), String(cat_it.get("name", ""))]).to_lower()
			if hay.find(kw_low) < 0:
				continue
		filtered.append(rec)

	if sort_mode != "default":
		filtered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ea: Dictionary = a["eco"] as Dictionary
			var eb: Dictionary = b["eco"] as Dictionary
			var pa: Dictionary = a["p"] as Dictionary
			var pb: Dictionary = b["p"] as Dictionary
			match sort_mode:
				"profit_desc":
					return int(ea.get("first_gross", 0)) > int(eb.get("first_gross", 0))
				"payback_asc":
					return float(ea.get("fee_recovery", 99.0)) < float(eb.get("fee_recovery", 99.0))
				"margin_desc":
					return int(ea.get("unit_margin", 0)) > int(eb.get("unit_margin", 0))
				"entry_asc":
					return int(ea.get("need_cash", 0)) < int(eb.get("need_cash", 0))
				"life_desc":
					return int(pa.get("months_to_retire", 0)) > int(pb.get("months_to_retire", 0))
			return false
		)

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var compact := compact_layout(body)
	var split: Dictionary = UiWidgets.make_master_detail_split(
		0.0 if compact else vp_w,
		narrow_detail_open and not filtered.is_empty(),
		func() -> void:
			narrow_detail_open = false
			on_tab.call(2),
		0.38,
		160.0 if compact else 520.0,
		"MarketCatalogSplit"
	)
	body.add_child(split["root"] as Control)
	var left_vbox: VBoxContainer = split["left_vbox"] as VBoxContainer
	var right_vbox: VBoxContainer = split["right_vbox"] as VBoxContainer
	var is_narrow: bool = bool(split["is_narrow"])

	# 左栏顶：搜索 + 重置/筛选 + 排序▾ 菜单
	var search_hb: HBoxContainer = HBoxContainer.new()
	search_hb.add_theme_constant_override("separation", 5)
	left_vbox.add_child(search_hb)

	var search_box: LineEdit = LineEdit.new()
	search_box.placeholder_text = "搜品名 / 厂商..."
	search_box.text = search_draft if not search_draft.is_empty() else search_keyword
	search_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_box.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(28.0))
	search_box.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	search_box.text_changed.connect(func(new_t: String) -> void:
		search_draft = new_t
		if new_t.strip_edges().is_empty():
			search_keyword = ""
	)
	search_box.text_submitted.connect(func(new_t: String) -> void:
		search_keyword = new_t.strip_edges()
		search_draft = search_keyword
		narrow_detail_open = false
		on_tab.call(2)
	)
	search_hb.add_child(search_box)

	var has_active_cond: bool = not search_keyword.is_empty() or cat_filter != "all" or sort_mode != "default"
	var b_find: Button = Button.new()
	b_find.text = "重置" if has_active_cond else "筛选"
	b_find.custom_minimum_size = Vector2(48.0, ThemeFactory.eff_btn_height(28.0))
	UiWidgets.style_console_key(b_find, false, ThemeFactory.COL_AGENCY, true)
	UiWidgets.attach_button_juice(b_find)
	b_find.pressed.connect(func() -> void:
		if has_active_cond:
			reset_filters()
		else:
			search_keyword = search_box.text.strip_edges()
			search_draft = search_keyword
		narrow_detail_open = false
		on_tab.call(2)
	)
	search_hb.add_child(b_find)

	var sort_menu_items: Array = [
		{"id": "default", "label": ("%s " % ("●" if sort_mode == "default" else "○")) + "时代默认"},
		{"id": "profit_desc", "label": ("%s " % ("●" if sort_mode == "profit_desc" else "○")) + "首月毛利 ↓"},
		{"id": "payback_asc", "label": ("%s " % ("●" if sort_mode == "payback_asc" else "○")) + "授权费回收 ↑"},
		{"id": "margin_desc", "label": ("%s " % ("●" if sort_mode == "margin_desc" else "○")) + "单台毛利 ↓"},
		{"id": "entry_asc", "label": ("%s " % ("●" if sort_mode == "entry_asc" else "○")) + "首进门槛 ↑"},
		{"id": "life_desc", "label": ("%s " % ("●" if sort_mode == "life_desc" else "○")) + "剩余寿命 ↓"},
	]
	var sort_btn: MenuButton = UiWidgets.make_batch_menu_button(
		"排序:%s ▾" % _sort_label(sort_mode).left(4),
		sort_menu_items,
		func(sel_s: String) -> void:
			sort_mode = sel_s
			narrow_detail_open = false
			on_tab.call(2),
		ThemeFactory.COL_AGENCY,
		"CatalogSortMenuBtn"
	)
	search_hb.add_child(sort_btn)

	# 筛选胶囊
	var filter_items: Array = [
		{"id": "all", "label": "全部 (%d)" % avail.size(), "accent": ThemeFactory.COL_AGENCY},
		{"id": "software", "label": "软件 (%d)" % cnt_sw, "accent": ThemeFactory.COL_AGENCY},
		{"id": "hardware", "label": "硬件 (%d)" % cnt_hw, "accent": ThemeFactory.COL_AGENCY},
		{"id": "rising", "label": "风口热销 (%d)" % cnt_rising, "accent": ThemeFactory.COL_PRIMARY},
		{"id": "affordable", "label": "可即签 (%d)" % cnt_afford, "accent": ThemeFactory.COL_AGENCY, "tooltip": "尚未代理且当前现金足够立即签约的商品"},
		{"id": "hide_signed", "label": "未代理 (%d)" % cnt_unsigned, "accent": ThemeFactory.COL_AGENCY, "tooltip": "只看尚未签约代理的新品"},
	]
	var choose_filter := func(sel_f: Variant) -> void:
		cat_filter = String(sel_f)
		narrow_detail_open = false
		on_tab.call(2)
	if is_narrow:
		var filter_title := "筛选"
		for item in filter_items:
			if item.id == cat_filter:
				filter_title = item.label
		search_hb.add_child(UiWidgets.make_batch_menu_button(filter_title + " ▾", filter_items, choose_filter, ThemeFactory.COL_AGENCY, "CatalogFilterMenu"))
	else:
		left_vbox.add_child(UiWidgets.make_filter_pill_bar(filter_items, cat_filter, choose_filter, ThemeFactory.COL_AGENCY, true))

	if filtered.is_empty():
		var ef_l: Label = UiWidgets.make_label("当前筛选条件下没有匹配的时代货架产品（共开放 %d 款）。" % avail.size(), ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
		ef_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left_vbox.add_child(ef_l)
		var b_clr_f: Button = Button.new()
		b_clr_f.text = "恢复全部显示"
		b_clr_f.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(30.0))
		ThemeFactory.style_role_button(b_clr_f, "agency", 6)
		UiWidgets.attach_button_juice(b_clr_f)
		b_clr_f.pressed.connect(func() -> void:
			reset_filters()
			on_tab.call(2)
		)
		left_vbox.add_child(b_clr_f)
		right_vbox.add_child(UiWidgets.make_label("左侧无匹配商品，点击「恢复全部显示」查看全部可代理货品。", ThemeFactory.FONT_BODY, ThemeFactory.COL_MUTED))
		return

	# 选中项防越界自动回退：优先落到首款未代理商品，若全已代理则回退首项
	var ordered_pids: Array[int] = []
	var selected_rec: Dictionary = {}
	var first_unsigned: Dictionary = {}
	for rec_raw in filtered:
		var rec_d: Dictionary = rec_raw as Dictionary
		var p_d: Dictionary = rec_d["p"] as Dictionary
		var pid_i: int = int(p_d["pid"])
		ordered_pids.append(pid_i)
		if first_unsigned.is_empty() and not bool(p_d.get("is_signed", false)):
			first_unsigned = rec_d
		if pid_i == selected_catalog_pid:
			selected_rec = rec_d
	if selected_rec.is_empty():
		selected_rec = first_unsigned if not first_unsigned.is_empty() else (filtered[0] as Dictionary)
		selected_catalog_pid = int((selected_rec["p"] as Dictionary)["pid"])
		narrow_detail_open = false

	# 注册 ↑/↓ 键盘切项
	var pids_cap: Array[int] = ordered_pids.duplicate()
	UiWidgets.register_master_nav(func(delta: int) -> bool:
		if pids_cap.size() <= 1:
			return false
		var cur_i: int = pids_cap.find(selected_catalog_pid)
		if cur_i < 0:
			cur_i = 0
		var nxt_i: int = clampi(cur_i + delta, 0, pids_cap.size() - 1)
		if nxt_i == cur_i:
			return false
		selected_catalog_pid = pids_cap[nxt_i]
		on_tab.call(2)
		return true
	)

	# 左 38% 极简清单行
	for rec_raw in filtered:
		var rec: Dictionary = rec_raw as Dictionary
		var p: Dictionary = rec["p"] as Dictionary
		var cat: Dictionary = rec["cat"] as Dictionary
		var eco: Dictionary = rec["eco"] as Dictionary
		var ttag: Dictionary = rec["ttag"] as Dictionary
		var tcode: String = String(rec["tcode"])
		var pid: int = int(p["pid"])
		var signed: bool = bool(p.get("is_signed", false))
		var m_ret: int = int(p.get("months_to_retire", maxi(1, int(p.get("retire_month", 48)) - state.turn_index)))
		var ret_short: String = "剩%d月" % m_ret if m_ret < 12 else ("剩%d年" % (m_ret / 12) if m_ret % 12 == 0 else "约%d年" % maxi(1, int(round(float(m_ret) / 12.0))))
		var short_cat: String = _short_cat_label(int(p["category_id"]), String(cat.get("name", "科技")))
		var est_mp: int = int(eco.get("first_gross", 0))
		var need_cash: int = int(eco.get("need_cash", 0))

		var st_txt: String = "可签约"
		var st_bg: Color = ThemeFactory.COL_AGENCY_SOFT
		var st_fg: Color = ThemeFactory.COL_AGENCY_DARK
		if signed:
			st_txt = "✓已代理"
			st_bg = ThemeFactory.COL_GREEN_SOFT
			st_fg = ThemeFactory.COL_GREEN_DARK
		elif m_ret <= 6:
			st_txt = "将淘汰"
			st_bg = ThemeFactory.COL_RED_SOFT
			st_fg = ThemeFactory.COL_RED_DARK
		elif tcode != "steady":
			st_txt = String(ttag.get("label", "风口"))
			st_bg = ThemeFactory.COL_GREEN_SOFT
			st_fg = ThemeFactory.COL_GREEN_DARK
		elif state.cash < need_cash:
			st_txt = "差额"
			st_bg = ThemeFactory.COL_SURFACE_ALT
			st_fg = ThemeFactory.COL_MUTED

		var pid_cap: int = pid
		left_vbox.add_child(UiWidgets.make_master_list_row(
			String(p["name"]),
			st_txt,
			st_bg,
			st_fg,
			"首月毛利 %s" % ThemeFactory.fmt_compact_money(est_mp),
			ThemeFactory.COL_GREEN_DARK if signed else ThemeFactory.COL_AGENCY_DARK,
			pid == selected_catalog_pid,
			func() -> void:
				selected_catalog_pid = pid_cap
				if is_narrow:
					narrow_detail_open = true
				on_tab.call(2),
			ThemeFactory.get_product_tex(int(p["category_id"])),
			"%s · %s" % [ret_short, _short_vendor_label(String(p["vendor"]))],
			ThemeFactory.COL_GREEN if signed else ThemeFactory.COL_AGENCY,
			short_cat,
			ThemeFactory.COL_SURFACE_ALT,
			ThemeFactory.COL_TEXT_SUB
		))

	# 右 62% 选品详情检视器
	if not is_narrow or narrow_detail_open:
		_render_catalog_inspector(right_vbox, selected_rec, state, data, max_ag, slots_full, on_tab, on_notify, on_guide_pulse, is_narrow)


static func _render_catalog_inspector(
	host: VBoxContainer,
	rec: Dictionary,
	state: GameState,
	data: DataLoader,
	max_ag: int,
	slots_full: bool,
	on_tab: Callable,
	on_notify: Callable,
	on_guide_pulse: Callable,
	dock_action: bool
) -> void:
	var p: Dictionary = rec["p"] as Dictionary
	var cat: Dictionary = rec["cat"] as Dictionary
	var eco: Dictionary = rec["eco"] as Dictionary
	var ttag: Dictionary = rec["ttag"] as Dictionary
	var tcode: String = String(rec["tcode"])
	var pid: int = int(p["pid"])
	var signed: bool = bool(p.get("is_signed", false))
	var short_cat: String = "磁盘存储" if int(p["category_id"]) == 8 else String(cat.get("name", "科技")).split("/")[0].split("(")[0]
	var rw_b: Dictionary = MarketSim.catalog_realworld_brief(p, cat)
	var v_loy: Dictionary = MarketSim.vendor_loyalty_info(state, String(p.get("vendor", "")))
	var rel_yr: int = int(p.get("release_year", 1984 + int(p.get("release_month", 0)) / 12))
	var m_ret: int = int(p.get("months_to_retire", maxi(1, int(p.get("retire_month", 48)) - state.turn_index)))
	var ret_txt: String = "即将淘汰·剩%d月" % m_ret if m_ret <= 6 else ("剩%d年%d月" % [m_ret / 12, m_ret % 12] if m_ret >= 12 else "剩%d月" % m_ret)

	# 1. 顶部英雄卡
	var hero: HBoxContainer = HBoxContainer.new()
	hero.add_theme_constant_override("separation", 12)
	host.add_child(hero)
	var ped: UiWidgets.ProductPedestal = UiWidgets.ProductPedestal.new(
		int(p["category_id"]), 88,
		ThemeFactory.COL_GREEN if signed else ThemeFactory.COL_AGENCY,
		"'%02d" % (rel_yr % 100),
		ThemeFactory.COL_GREEN_SOFT if signed else ThemeFactory.COL_AGENCY_SOFT,
		ThemeFactory.COL_GREEN_DARK if signed else ThemeFactory.COL_AGENCY_DARK
	)
	ped.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hero.add_child(ped)

	var hvb: VBoxContainer = VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hvb.add_theme_constant_override("separation", 5)
	hero.add_child(hvb)
	var nl: Label = UiWidgets.make_label(String(p["name"]), 18, ThemeFactory.COL_TEXT, true)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(nl)

	var tags: HFlowContainer = HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 4)
	hvb.add_child(tags)
	tags.add_child(UiWidgets.make_badge(ret_txt, ThemeFactory.COL_RED_SOFT if m_ret <= 6 else ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_RED_DARK if m_ret <= 6 else ThemeFactory.COL_AGENCY_DARK))
	if tcode != "steady":
		tags.add_child(UiWidgets.make_badge(String(ttag.get("label", "")), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	tags.add_child(UiWidgets.make_badge(String(rw_b["channel_tag"]), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	if int(v_loy.get("tier", 0)) >= 1:
		tags.add_child(UiWidgets.make_badge(String(v_loy["label"]), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))

	var meta_l: Label = UiWidgets.make_label("%s · %s · %d 年上市" % [String(p["vendor"]), short_cat, rel_yr], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	meta_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(meta_l)
	EmpireView.add_agency(hvb, state)

	# 2. 行业实况简介
	var brief_pc: PanelContainer = PanelContainer.new()
	brief_pc.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 12, 8))
	host.add_child(brief_pc)
	var brief_l: Label = UiWidgets.make_label(String(rw_b["brief"]), ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
	brief_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief_pc.add_child(brief_l)

	# 3. 核心选品决策三联舱
	var unit_m: int = int(eco.get("unit_margin", 0))
	var m_pct: int = int(round(float(eco.get("margin_pct", 0))))
	var est_u: int = int(eco.get("est_monthly_units", 0))
	var est_mp: int = int(eco.get("first_gross", 0))
	var pb_mo: float = float(eco.get("fee_recovery", 9.9))
	var est_u_lbl := "首月毛利（预计 %d 台）" % int(eco.first_units)
	var pb_col: Color = ThemeFactory.COL_GREEN_DARK if pb_mo <= 2.5 else (ThemeFactory.COL_RED_DARK if pb_mo >= 6.0 else ThemeFactory.COL_AMBER_HOVER)
	host.add_child(UiWidgets.make_metric_triplet_bay([
		{
			"label": "单台毛利",
			"value": "+%s (%d%%)" % [ThemeFactory.fmt_compact_money(unit_m), m_pct],
			"color": ThemeFactory.COL_GREEN_DARK,
		},
		{
			"label": est_u_lbl,
			"value": "%s" % ThemeFactory.fmt_money(est_mp),
			"color": ThemeFactory.COL_AGENCY_DARK,
		},
		{
			"label": "授权费回收 · 足货",
			"value": ("不足 0.1 月" if pb_mo < 0.1 else "%.1f 个月" % pb_mo) if unit_m > 0 else "无法回收",
			"color": pb_col,
		},
	], false))

	# 4. 签约条款与资金测算
	var sign_fee: int = int(eco.get("sign_fee", MarketSim.effective_sign_fee(state, p)))
	var init_qty: int = int(eco.get("init_qty", int(MarketSim.restock_batch_profile(state)["ag_init"])))
	var need_cash: int = int(eco.get("need_cash", sign_fee + int(p["cost_price"]) * init_qty))
	var terms_pc: PanelContainer = PanelContainer.new()
	terms_pc.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 12, 9))
	host.add_child(terms_pc)
	var tvb: VBoxContainer = VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 5)
	terms_pc.add_child(tvb)
	tvb.add_child(UiWidgets.make_label("满库存预计月销 %d 台 · 按原价进货，未扣固定开支" % est_u, ThemeFactory.FONT_BODY, ThemeFactory.COL_BRAND_NAVY, true))
	var price_line: Label = UiWidgets.make_label("进货价 %s · 建议零售价 %s · 预计首进 %d 台（占用 1 个代理柜位）" % [
		ThemeFactory.fmt_money(int(p["cost_price"])), ThemeFactory.fmt_money(int(p["retail_price"])), init_qty
	], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	price_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tvb.add_child(price_line)
	var fee_lbl: Label = UiWidgets.make_label("首批投入 %s（含授权 %s）· 首月毛利扣授权后 %s" % [ThemeFactory.fmt_money(need_cash), ThemeFactory.fmt_money(sign_fee), ThemeFactory.fmt_money(int(eco.first_after_fee))], ThemeFactory.FONT_BODY, ThemeFactory.COL_RED_DARK if (not signed and state.cash < need_cash) else ThemeFactory.COL_TEXT, true)
	fee_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tvb.add_child(fee_lbl)

	# 5. 行动区
	var act_hb: HBoxContainer = HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 8)
	host.add_child(act_hb)
	if dock_action:
		act_hb.name = "MarketPagerAction"
	if not signed and not slots_full:
		act_hb.add_child(UiWidgets.make_label("付款后 %s" % ThemeFactory.fmt_money(int(eco.balance_after)), ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK if state.cash < need_cash else ThemeFactory.COL_TEXT, true))
	var btn: Button = Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(36.0))
	if signed:
		btn.text = "✓ 已代理（在售中）"
		btn.disabled = true
		btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(13))
		btn.add_theme_stylebox_override("disabled", UiWidgets.make_recessed_bay(ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_POSITIVE_BORDER, 10, 4))
		btn.add_theme_color_override("font_disabled_color", ThemeFactory.COL_GREEN_DARK)
		act_hb.add_child(btn)
		var b_go_sh: Button = Button.new()
		b_go_sh.text = "前往货架管理 →"
		b_go_sh.custom_minimum_size = Vector2(140.0, ThemeFactory.eff_btn_height(36.0))
		ThemeFactory.style_role_button(b_go_sh, "positive", 7)
		UiWidgets.attach_button_juice(b_go_sh)
		b_go_sh.pressed.connect(func() -> void: on_tab.call(0))
		act_hb.add_child(b_go_sh)
	elif slots_full:
		btn.text = "柜位已满(%d/%d)" % [state.agencies.size(), max_ag]
		btn.disabled = true
		btn.tooltip_text = ("已达全司代理柜位上限（%d 款）：请先去【我的在售货架】清仓腾位" % EstateSim.AGENCY_SLOT_CAP) if max_ag >= EstateSim.AGENCY_SLOT_CAP else "当前代理柜位已满：请先去【我的在售货架】清仓腾位，或升级销售展厅/扩建卖场"
		btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(13))
		btn.add_theme_stylebox_override("disabled", UiWidgets.make_recessed_bay(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 9, 4))
		btn.add_theme_color_override("font_disabled_color", ThemeFactory.COL_AMBER_HOVER)
		act_hb.add_child(btn)
	else:
		btn.text = "首批需 %s" % ThemeFactory.fmt_money(need_cash) if state.cash < need_cash else "签约+首进%d台 (%s)" % [init_qty, ThemeFactory.fmt_money(need_cash)]
		ThemeFactory.style_role_button(btn, "agency", 7)
		UiWidgets.attach_button_juice(btn)
		UiWidgets.apply_affordability(btn, state.cash, need_cash)
		var pid_cap: int = pid
		var qty_cap: int = init_qty
		btn.pressed.connect(func() -> void: on_notify.call(MarketSim.sign_agency(state, data, pid_cap, qty_cap)))
		on_guide_pulse.call(btn, "sign_agency")
		act_hb.add_child(btn)


static func _render_rival_sourcing(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_open_panel: Callable
) -> void:
	if state.rival_products.is_empty():
		var emp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp)
		var emp_l: Label = UiWidgets.make_label("当前中关村暂无友商在售新品，可推进月度等待行业动态或切换至【时代货架选品】签约经典产品。", ThemeFactory.FONT_BODY, ThemeFactory.COL_MUTED)
		emp_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp.add_child(emp_l)
		return

	var max_ag: int = EstateSim.max_agency_slots(state)
	var slots_full: bool = state.agencies.size() >= max_ag
	var sorted_rps: Array = state.rival_products.duplicate()
	sorted_rps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("quality", 0)) > int(b.get("quality", 0))
	)

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var compact := compact_layout(body)
	var split: Dictionary = UiWidgets.make_master_detail_split(
		0.0 if compact else vp_w,
		narrow_detail_open,
		func() -> void:
			narrow_detail_open = false
			on_tab.call(3),
		0.38,
		160.0 if compact else 520.0,
		"MarketRivalSplit"
	)
	body.add_child(split["root"] as Control)
	var left_vbox: VBoxContainer = split["left_vbox"] as VBoxContainer
	var right_vbox: VBoxContainer = split["right_vbox"] as VBoxContainer
	var is_narrow: bool = bool(split["is_narrow"])

	var ordered_ids: Array[int] = []
	var selected_rp: Dictionary = {}
	for raw_rp in sorted_rps:
		var rp_d: Dictionary = raw_rp as Dictionary
		var rpid_i: int = int(rp_d.get("id", -1))
		ordered_ids.append(rpid_i)
		if rpid_i == selected_rival_pid:
			selected_rp = rp_d
	if selected_rp.is_empty():
		selected_rp = sorted_rps[0] as Dictionary
		selected_rival_pid = int(selected_rp.get("id", -1))
		narrow_detail_open = false

	var rids_cap: Array[int] = ordered_ids.duplicate()
	UiWidgets.register_master_nav(func(delta: int) -> bool:
		if rids_cap.size() <= 1:
			return false
		var cur_i: int = rids_cap.find(selected_rival_pid)
		if cur_i < 0:
			cur_i = 0
		var nxt_i: int = clampi(cur_i + delta, 0, rids_cap.size() - 1)
		if nxt_i == cur_i:
			return false
		selected_rival_pid = rids_cap[nxt_i]
		on_tab.call(3)
		return true
	)

	var lh: Label = UiWidgets.make_label("友商新品清单 (%d) · 友好关系享进价与收购折扣" % sorted_rps.size(), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true)
	lh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_vbox.add_child(lh)

	for raw_rp in sorted_rps:
		var rp: Dictionary = raw_rp as Dictionary
		var rpid: int = int(rp.get("id", -1))
		var terms: Dictionary = MarketSim.rival_product_terms(state, data, rp)
		var is_signed: bool = bool(terms["is_signed"])
		var blocked_hostile: bool = bool(terms["agency_blocked_hostile"])
		var rel: int = int(terms["relation"])
		var rel_lbl: String = RivalrySim.relation_label(rel)
		var unit_m: int = maxi(0, int(terms["retail_price"]) - int(terms["cost_price"]))
		var st_txt: String = "已代理" if is_signed else ("敌对拒签" if blocked_hostile else "关系·" + rel_lbl)
		var st_bg: Color = ThemeFactory.COL_GREEN_SOFT if is_signed else (ThemeFactory.COL_RED_SOFT if blocked_hostile else ThemeFactory.COL_AMBER_SOFT)
		var st_fg: Color = ThemeFactory.COL_GREEN_DARK if is_signed else (ThemeFactory.COL_RED_DARK if blocked_hostile else ThemeFactory.COL_AMBER_HOVER)
		var rpid_cap: int = rpid
		left_vbox.add_child(UiWidgets.make_master_list_row(
			String(rp.get("name", "友商新品")),
			st_txt,
			st_bg,
			st_fg,
			"+¥%d/台" % unit_m,
			ThemeFactory.COL_GREEN_DARK,
			rpid == selected_rival_pid,
			func() -> void:
				selected_rival_pid = rpid_cap
				if is_narrow:
					narrow_detail_open = true
				on_tab.call(3),
			ThemeFactory.get_product_tex(int(rp.get("category_id", 0))),
			"%s · %d分" % [_short_vendor_label(String(terms["rival_name"])), int(rp.get("quality", 60))],
			ThemeFactory.COL_GREEN if is_signed else ThemeFactory.COL_GOLD,
			_short_cat_label(int(rp.get("category_id", -1)), String(terms["cat_name"])),
			ThemeFactory.COL_PRIMARY_SOFT,
			ThemeFactory.COL_PRIMARY
		))

	# 右 62% 友商新品详情检视器
	_render_rival_inspector(right_vbox, selected_rp, state, data, max_ag, slots_full, on_tab, on_notify, on_open_panel)


static func _render_rival_inspector(
	host: VBoxContainer,
	rp: Dictionary,
	state: GameState,
	data: DataLoader,
	max_ag: int,
	slots_full: bool,
	on_tab: Callable,
	on_notify: Callable,
	on_open_panel: Callable
) -> void:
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
	var unit_m: int = maxi(0, retail_p - cost_p)

	var hero: HBoxContainer = HBoxContainer.new()
	hero.add_theme_constant_override("separation", 12)
	host.add_child(hero)
	hero.add_child(UiWidgets.ProductPedestal.new(
		int(rp.get("category_id", 0)), 84,
		ThemeFactory.COL_GREEN if is_signed else ThemeFactory.COL_GOLD,
		"%d分" % qual,
		ThemeFactory.COL_GREEN_SOFT if is_signed else ThemeFactory.COL_AMBER_SOFT,
		ThemeFactory.COL_GREEN_DARK if is_signed else ThemeFactory.COL_AMBER_HOVER
	))
	var hvb: VBoxContainer = VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hvb.add_theme_constant_override("separation", 5)
	hero.add_child(hvb)
	var nl: Label = UiWidgets.make_label(String(rp.get("name", "友商新品")), 18, ThemeFactory.COL_TEXT, true)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(nl)
	var tags: HFlowContainer = HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 4)
	hvb.add_child(tags)
	tags.add_child(UiWidgets.make_badge(String(terms["rival_name"]), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	tags.add_child(UiWidgets.make_badge(String(terms["cat_name"]).split("/")[0].left(8), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
	tags.add_child(UiWidgets.make_badge("外交关系 %s (%d)" % [rel_lbl, rel], ThemeFactory.COL_SURFACE_ALT, rel_col))

	var hint_l: Label = UiWidgets.make_label("可签约分销赚取渠道差价，或斥资买断版权直接转入我方自研产品线（整体并购请往【商战法务】）。", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(hint_l)

	host.add_child(UiWidgets.make_metric_triplet_bay([
		{"label": "单台差价 (进¥%d)" % cost_p, "value": "+¥%d → 售¥%d" % [unit_m, retail_p], "color": ThemeFactory.COL_GREEN_DARK},
		{"label": "市场月销 · 授权费", "value": "%d台 · %s" % [int(rp.get("monthly_sales", 30)), ThemeFactory.fmt_compact_money(sign_fee)], "color": ThemeFactory.COL_AGENCY_DARK},
		{"label": "版权买断估值", "value": ThemeFactory.fmt_compact_money(buyout_p), "color": ThemeFactory.COL_AMBER_HOVER},
	], false))

	# 方案一：分销代理
	var sec_ag: PanelContainer = PanelContainer.new()
	sec_ag.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 12, 9))
	host.add_child(sec_ag)
	var ag_vb: VBoxContainer = VBoxContainer.new()
	ag_vb.add_theme_constant_override("separation", 6)
	sec_ag.add_child(ag_vb)
	ag_vb.add_child(UiWidgets.make_label("合作方式一：渠道分销代理", ThemeFactory.FONT_BODY, ThemeFactory.COL_BRAND_NAVY, true))
	var ag_desc: Label = UiWidgets.make_label("签约上架至我方卖场赚取零售差价（占 1 个代理柜位；友好关系享更低进价）。", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	ag_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ag_vb.add_child(ag_desc)
	var b_ag: Button = Button.new()
	b_ag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_ag.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(34.0))
	if is_signed:
		b_ag.text = "已代理 · 去货架管理 →"
		ThemeFactory.style_role_button(b_ag, "positive", 7)
		b_ag.pressed.connect(func() -> void: on_tab.call(0))
	elif blocked_hostile:
		b_ag.text = "敌对拒签 · 前往外交缓和 →"
		ThemeFactory.style_ghost_button(b_ag, ThemeFactory.COL_RED, 7)
		var rid_cap: int = rid
		b_ag.pressed.connect(func() -> void: on_open_panel.call("rival_interact", rid_cap))
	elif slots_full:
		b_ag.text = "柜位已满(%d/%d)" % [state.agencies.size(), max_ag]
		b_ag.disabled = true
		UiWidgets.style_console_key(b_ag, false, ThemeFactory.COL_AMBER, false)
	else:
		b_ag.text = "代理+首进%d台 (%s)" % [init_qty, ThemeFactory.fmt_compact_money(ag_total)]
		ThemeFactory.style_role_button(b_ag, "agency", 7)
		UiWidgets.apply_affordability(b_ag, state.cash, ag_total)
		var rpid_cap1: int = rpid
		b_ag.pressed.connect(func() -> void: on_notify.call(MarketSim.sign_rival_product_agency(state, data, rpid_cap1), "cash"))
	UiWidgets.attach_button_juice(b_ag)
	ag_vb.add_child(b_ag)

	# 方案二：版权买断
	var sec_buy: PanelContainer = PanelContainer.new()
	sec_buy.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 12, 9))
	host.add_child(sec_buy)
	var buy_vb: VBoxContainer = VBoxContainer.new()
	buy_vb.add_theme_constant_override("separation", 6)
	sec_buy.add_child(buy_vb)
	buy_vb.add_child(UiWidgets.make_label("合作方式二：买断产品版权", ThemeFactory.FONT_BODY, ThemeFactory.COL_BRAND_NAVY, true))
	var buy_desc: Label = UiWidgets.make_label("买断该产品全部知识产权并直接转入我方自研产品线（附赠 45 套现货，后续可自主定价、量产、铺全国分销或研发 V2）。", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	buy_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	buy_vb.add_child(buy_desc)
	var b_buy: Button = Button.new()
	b_buy.text = "收购版权 (%s)" % ThemeFactory.fmt_compact_money(buyout_p)
	b_buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_buy.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(34.0))
	ThemeFactory.style_role_button(b_buy, "gold", 7)
	UiWidgets.attach_button_juice(b_buy)
	UiWidgets.apply_affordability(b_buy, state.cash, buyout_p)
	var rpid_cap2: int = rpid
	b_buy.pressed.connect(func() -> void: on_notify.call(MarketSim.acquire_rival_product(state, data, rpid_cap2), "fanfare"))
	buy_vb.add_child(b_buy)
