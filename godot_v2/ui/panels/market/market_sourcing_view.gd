class_name MarketSourcingView
extends RefCounted

# 卖场子视图：签约大厅（时代货架 201 款选品决策台 + 友商在售新品代理/版权收购，Design System V2.8 零裸色值）

static var cat_filter: String = "all"
static var sort_mode: String = "default"
static var search_keyword: String = ""
# 搜索框的未提交草稿：面板每次重绘都会重建搜索框，若直接把已生效的 search_keyword 灌回去，
# 用户敲了但没回车的内容就被静默丢弃。草稿单独留存，回车提交时才写回 search_keyword。
static var search_draft: String = ""
# 当前页码（0 基）。筛选/排序/搜索变化时由 _reset_page 归零，避免停留在空页。
static var page_index: int = 0

# 每页卡片数：桌面端 2 列 × 2 行 = 4 张（对照图1「1/10」= 38 款 ÷ 4），触屏单列时 4 行。
const PAGE_SIZE_DESKTOP: int = 4
const PAGE_SIZE_TOUCH: int = 4


static func reset_filters() -> void:
	cat_filter = "all"
	sort_mode = "default"
	search_keyword = ""
	search_draft = ""
	page_index = 0


static func _page_size() -> int:
	return PAGE_SIZE_TOUCH if ThemeFactory.touch_mode_active else PAGE_SIZE_DESKTOP


static func _page_count(total: int) -> int:
	return maxi(1, int(ceil(float(total) / float(_page_size()))))


static func _reset_page() -> void:
	page_index = 0


static func _clamp_page(total: int) -> void:
	page_index = clampi(page_index, 0, _page_count(total) - 1)


# 翻页后把外层模态滚动容器带回顶部，否则用户翻页后仍停在底部、看不到新页首行。
# 须在重渲染前抓取容器引用：on_tab 触发 refresh 会重建 body 子节点，按钮自身会被释放。
# 页脚被停靠到固定操作区后按钮不在滚动区的祖先链上，故统一走 UiWidgets.resolve_modal_scroll
# （显式登记的模态滚动容器），不再从场景根做广度优先——那会误命中办公室视图的员工头像条。
static func _find_scroll(node: Node) -> ScrollContainer:
	return UiWidgets.resolve_modal_scroll(node)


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
	# 顶部双源切换与筛选排序一体化紧凑栏（对照 #01 留出更充裕商品展柜空间）
	var src_bar: PanelContainer = PanelContainer.new()
	src_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 8, 3))
	body.add_child(src_bar)
	var src_vb: VBoxContainer = VBoxContainer.new()
	src_vb.add_theme_constant_override("separation", 3)
	src_bar.add_child(src_vb)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	src_vb.add_child(top_hb)

	var source_tabs: PanelContainer = UiWidgets.make_segmented_tab_bar([
		{"id": 2, "label": "时代货架选品 (%d)" % avail_cat.size(), "icon": "blueprint", "accent": ThemeFactory.COL_AGENCY},
		{"id": 3, "label": "友商在售新品 (%d)" % state.rival_products.size(), "icon": "trophy", "accent": ThemeFactory.COL_GOLD},
	], 3 if active_tab == 3 else 2, func(sel_tab: Variant) -> void:
		on_tab.call(int(sel_tab))
	, ThemeFactory.COL_AGENCY)
	source_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(source_tabs)

	if active_tab == 3:
		_render_rival_sourcing(body, src_vb, state, data, on_tab, on_notify, on_open_panel)
		return

	_render_catalog_sourcing(body, src_vb, top_hb, avail_cat, state, data, on_tab, on_notify, on_guide_pulse, on_goto_map)


static func _render_catalog_sourcing(
	body: VBoxContainer,
	console_vb: VBoxContainer,
	top_hb: HBoxContainer,
	avail: Array,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_guide_pulse: Callable,
	on_goto_map: Callable
) -> void:
	# 预计算经济预估指标供筛选与排序共用
	var enriched: Array = []
	var cnt_sw: int = 0
	var cnt_hw: int = 0
	var cnt_rising: int = 0
	var cnt_afford: int = 0
	var cnt_unsigned: int = 0
	for raw_p in avail:
		var p: Dictionary = raw_p as Dictionary
		var cat: Dictionary = data.categories_by_id.get(int(p.get("category_id", 0)), {})
		var kind: String = String(cat.get("kind", "software"))
		var eco: Dictionary = MarketSim.estimate_catalog_economics(state, data, p)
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

	# 对照图1：筛选胶囊 + 排序 + 搜索框压缩为单行，最大化商品展柜空间
	var filter_hb: HBoxContainer = HBoxContainer.new()
	filter_hb.add_theme_constant_override("separation", 8)
	console_vb.add_child(filter_hb)

	var filter_items: Array = [
		{"id": "all", "label": "全部 (%d)" % avail.size(), "accent": ThemeFactory.COL_AGENCY},
		{"id": "software", "label": "软件 (%d)" % cnt_sw, "accent": ThemeFactory.COL_AGENCY},
		{"id": "hardware", "label": "硬件 (%d)" % cnt_hw, "accent": ThemeFactory.COL_AGENCY},
		{"id": "rising", "label": "风口热销 (%d)" % cnt_rising, "accent": ThemeFactory.COL_PRIMARY},
		{"id": "affordable", "label": "可即签 (%d)" % cnt_afford, "accent": ThemeFactory.COL_AGENCY, "tooltip": "尚未代理且当前现金足够立即签约的商品"},
		{"id": "hide_signed", "label": "未代理 (%d)" % cnt_unsigned, "accent": ThemeFactory.COL_AGENCY, "tooltip": "只看尚未签约代理的新品（滤除已在货架上售卖的商品）"},
	]
	var pill_bar: HFlowContainer = UiWidgets.make_filter_pill_bar(filter_items, cat_filter, func(sel_f: Variant) -> void:
		cat_filter = String(sel_f)
		_reset_page()
		on_tab.call(2)
	, ThemeFactory.COL_AGENCY, true)
	pill_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_hb.add_child(pill_bar)

	var search_box: LineEdit = LineEdit.new()
	search_box.placeholder_text = "搜品名 / 厂商..."
	search_box.text = search_draft if not search_draft.is_empty() else search_keyword
	search_box.custom_minimum_size = Vector2(168, ThemeFactory.eff_btn_height(28.0))
	search_box.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	search_box.text_changed.connect(func(new_t: String) -> void:
		search_draft = new_t
	)
	search_box.text_submitted.connect(func(new_t: String) -> void:
		search_keyword = new_t.strip_edges()
		search_draft = search_keyword
		_reset_page()
		on_tab.call(2)
	)
	top_hb.add_child(search_box)
	# 单一动作键：文案随「当前是否存在生效的筛选/排序/搜索」切换。
	# 有生效条件时它是「重置」，点击必须清空全部条件；没有生效条件时它是「筛选」，点击执行搜索。
	# 早期实现先比较 search_box.text 与 search_keyword 再决定分支，导致搜索框里有未提交文本时
	# 点「重置」反而执行了搜索——筛选与排序没清掉，还把搜索词写了进去。
	var has_active_cond: bool = not search_keyword.is_empty() or cat_filter != "all" or sort_mode != "default"
	var b_find: Button = Button.new()
	b_find.text = "重置" if has_active_cond else "筛选"
	b_find.custom_minimum_size = Vector2(54, ThemeFactory.eff_btn_height(28.0))
	UiWidgets.style_console_key(b_find, false, ThemeFactory.COL_AGENCY, true)
	b_find.pressed.connect(func() -> void:
		if has_active_cond:
			reset_filters()
		else:
			search_keyword = search_box.text.strip_edges()
			search_draft = search_keyword
		_reset_page()
		on_tab.call(2)
	)
	top_hb.add_child(b_find)

	# 排序胶囊行（对照图1「排序：预估月利 ↓」）
	var sort_hb: HBoxContainer = HBoxContainer.new()
	sort_hb.add_theme_constant_override("separation", 8)
	console_vb.add_child(sort_hb)
	sort_hb.add_child(UiWidgets.make_label("排序：", ThemeFactory.FONT_META, ThemeFactory.COL_MUTED, true))
	var sort_items: Array = [
		{"id": "default", "label": "时代默认", "accent": ThemeFactory.COL_AGENCY},
		{"id": "profit_desc", "label": "预估月利↓", "accent": ThemeFactory.COL_GREEN},
		{"id": "payback_asc", "label": "回本最快↑", "accent": ThemeFactory.COL_PRIMARY},
		{"id": "margin_desc", "label": "单台毛利↓", "accent": ThemeFactory.COL_AGENCY},
		{"id": "entry_asc", "label": "首进门槛↑", "accent": ThemeFactory.COL_AGENCY},
		{"id": "life_desc", "label": "剩余寿命↓", "accent": ThemeFactory.COL_AGENCY},
	]
	var sort_bar: HFlowContainer = UiWidgets.make_filter_pill_bar(sort_items, sort_mode, func(sel_s: Variant) -> void:
		sort_mode = String(sel_s)
		_reset_page()
		on_tab.call(2)
	, ThemeFactory.COL_AGENCY, true)
	sort_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sort_hb.add_child(sort_bar)

	# 柜位满载横幅（保留 E2E 断言按钮「去货架清仓腾位 →」）
	var max_ag: int = EstateSim.max_agency_slots(state)
	var slots_full: bool = state.agencies.size() >= max_ag
	if slots_full:
		var full_bar: PanelContainer = PanelContainer.new()
		full_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 11, 7))
		body.add_child(full_bar)
		var fhb: HBoxContainer = HBoxContainer.new()
		fhb.add_theme_constant_override("separation", 10)
		full_bar.add_child(fhb)
		var flbl: Label = UiWidgets.make_label("代理柜位已满（%d / %d 款）：可直接升级扩充柜位（展厅 +3/级 最高Lv.6共+18 · 卖场扩建 +2/级 · 最高 36 款），或回货架清仓腾位。" % [state.agencies.size(), max_ag], ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER, true)
		flbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fhb.add_child(flbl)
		var s_lvl_f: int = EstateSim.facility_level(state, "sales")
		var s_max_f: int = EstateSim.facility_max_level("sales")
		var b_exp_slot: Button = Button.new()
		b_exp_slot.custom_minimum_size = Vector2(168, ThemeFactory.eff_btn_height(28.0))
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
				ThemeFactory.style_role_button(b_exp_slot, "agency", 6)
				b_exp_slot.pressed.connect(func() -> void: on_goto_map.call("store"))
		fhb.add_child(b_exp_slot)
		var b_free: Button = Button.new()
		b_free.text = "去货架清仓腾位 →"
		b_free.custom_minimum_size = Vector2(132, ThemeFactory.eff_btn_height(28.0))
		UiWidgets.style_console_key(b_free, false, ThemeFactory.COL_GOLD, false)
		b_free.pressed.connect(func() -> void: on_tab.call(0))
		fhb.add_child(b_free)

	# 执行筛选与排序（默认 all + default + 空搜索词时 100% 保留原始顺序与数量）
	var filtered: Array = []
	var kw_low: String = search_keyword.to_lower()
	for rec in enriched:
		var p_it: Dictionary = rec["p"]
		var cat_it: Dictionary = rec["cat"]
		var eco_it: Dictionary = rec["eco"]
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
			var ea: Dictionary = a["eco"]
			var eb: Dictionary = b["eco"]
			var pa: Dictionary = a["p"]
			var pb: Dictionary = b["p"]
			match sort_mode:
				"profit_desc":
					return int(ea.get("est_monthly_profit", 0)) > int(eb.get("est_monthly_profit", 0))
				"payback_asc":
					return float(ea.get("payback_months", 99.0)) < float(eb.get("payback_months", 99.0))
				"margin_desc":
					return int(ea.get("unit_margin", 0)) > int(eb.get("unit_margin", 0))
				"entry_asc":
					return int(ea.get("need_cash", 0)) < int(eb.get("need_cash", 0))
				"life_desc":
					return int(pa.get("months_to_retire", 0)) > int(pb.get("months_to_retire", 0))
			return false
		)

	if filtered.is_empty():
		var empty_f: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AGENCY, ThemeFactory.COL_SURFACE_AGENCY)
		body.add_child(empty_f)
		var ef_hb: HBoxContainer = HBoxContainer.new()
		ef_hb.add_theme_constant_override("separation", 10)
		empty_f.add_child(ef_hb)
		var ef_l: Label = UiWidgets.make_label("当前筛选条件下没有匹配的时代货架产品（共开放 %d 款）。" % avail.size(), ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
		ef_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ef_hb.add_child(ef_l)
		var b_clr_f: Button = Button.new()
		b_clr_f.text = "恢复全部显示"
		ThemeFactory.style_role_button(b_clr_f, "agency", 6)
		b_clr_f.pressed.connect(func() -> void:
			reset_filters()
			on_tab.call(2)
		)
		ef_hb.add_child(b_clr_f)
		return

	# 分页切片（对照图1「‹ 1/10 ›」）：仅渲染当前页，页码在筛选/排序/搜索变化时已归零。
	var total_n: int = filtered.size()
	_clamp_page(total_n)
	var pg_size: int = _page_size()
	var pg_total: int = _page_count(total_n)
	var page_start: int = page_index * pg_size
	var page_end: int = mini(page_start + pg_size, total_n)
	var page_slice: Array = filtered.slice(page_start, page_end)

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)

	for rec in page_slice:
		var p: Dictionary = rec["p"]
		var cat: Dictionary = rec["cat"]
		var eco: Dictionary = rec["eco"]
		var ttag: Dictionary = rec["ttag"]
		var tcode: String = String(rec["tcode"])
		var pid: int = int(p["pid"])
		var signed: bool = bool(p["is_signed"])
		var short_cat: String = "磁盘存储" if int(p["category_id"]) == 8 else String(cat.get("name", "科技")).split("/")[0].split("(")[0]
		var rw_b: Dictionary = MarketSim.catalog_realworld_brief(p, cat)
		var v_loy: Dictionary = MarketSim.vendor_loyalty_info(state, String(p.get("vendor", "")))
		var rel_yr: int = int(p.get("release_year", 1984 + int(p.get("release_month", 0)) / 12))
		var m_ret: int = int(p.get("months_to_retire", maxi(1, int(p.get("retire_month", 48)) - state.turn_index)))
		var ret_txt: String = "即将淘汰·剩%d月" % m_ret if m_ret <= 6 else ("剩%d年%d月" % [m_ret / 12, m_ret % 12] if m_ret >= 12 else "剩%d月" % m_ret)

		var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(
			ThemeFactory.COL_GREEN if signed else ThemeFactory.COL_AGENCY,
			ThemeFactory.COL_SURFACE_SAGE if signed else ThemeFactory.COL_SURFACE_WARM,
			false, 10, 7
		)
		grid.add_child(card)
		var outer_h: HBoxContainer = HBoxContainer.new()
		outer_h.add_theme_constant_override("separation", 10)
		card.add_child(outer_h)

		var ped_c: UiWidgets.ProductPedestal = UiWidgets.ProductPedestal.new(
			int(p["category_id"]),
			82,
			ThemeFactory.COL_GREEN if signed else ThemeFactory.COL_AGENCY,
			"'%02d" % (rel_yr % 100),
			ThemeFactory.COL_GREEN_SOFT if signed else ThemeFactory.COL_AGENCY_SOFT,
			ThemeFactory.COL_GREEN_DARK if signed else ThemeFactory.COL_AGENCY_DARK
		)
		ped_c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		outer_h.add_child(ped_c)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 3)
		outer_h.add_child(vb)

		var title_hb: HBoxContainer = HBoxContainer.new()
		title_hb.add_theme_constant_override("separation", 6)
		vb.add_child(title_hb)
		var nl: Label = UiWidgets.make_label(String(p["name"]), 16, ThemeFactory.COL_TEXT, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.tooltip_text = "%s\n%s" % [String(p["name"]), String(rw_b["brief"])]
		title_hb.add_child(nl)
		# 右上角剩余寿命徽章（对照图1「剩2年4月 / 剩1年8月」）
		var ret_badge: PanelContainer = UiWidgets.make_badge(
			ret_txt,
			ThemeFactory.COL_RED_SOFT if m_ret <= 6 else ThemeFactory.COL_AGENCY_SOFT,
			ThemeFactory.COL_RED_DARK if m_ret <= 6 else ThemeFactory.COL_AGENCY_DARK
		)
		ret_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		title_hb.add_child(ret_badge)
		if tcode != "steady":
			var tr_badge: PanelContainer = UiWidgets.make_badge(String(ttag.get("label", "")), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK)
			tr_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			title_hb.add_child(tr_badge)

		var meta_hb: HFlowContainer = HFlowContainer.new()
		meta_hb.add_theme_constant_override("h_separation", 5)
		meta_hb.add_theme_constant_override("v_separation", 2)
		vb.add_child(meta_hb)
		meta_hb.add_child(UiWidgets.make_label("%s · %s" % [String(p["vendor"]), short_cat], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB))
		meta_hb.add_child(UiWidgets.make_badge(String(rw_b["channel_tag"]), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		if int(v_loy.get("tier", 0)) >= 1:
			meta_hb.add_child(UiWidgets.make_badge(String(v_loy["label"]), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))

		# V2.8 核心选品决策三联舱：单台毛利 / 预估月利 / 预计回本周期
		var unit_m: int = int(eco.get("unit_margin", 0))
		var m_pct: int = int(round(float(eco.get("margin_pct", 0))))
		var est_u: int = int(eco.get("est_monthly_units", 0))
		var est_mp: int = int(eco.get("est_monthly_profit", 0))
		var pb_mo: float = float(eco.get("payback_months", 9.9))
		var pb_col: Color = ThemeFactory.COL_GREEN_DARK if pb_mo <= 2.5 else (ThemeFactory.COL_RED_DARK if pb_mo >= 6.0 else ThemeFactory.COL_AMBER_HOVER)
		vb.add_child(UiWidgets.make_metric_triplet_bay([
			{
				"label": "单台毛利",
				"value": "+%s (%d%%)" % [ThemeFactory.fmt_compact_money(unit_m), m_pct],
				"color": ThemeFactory.COL_GREEN_DARK,
				"tooltip": String(rw_b["brief"]),
			},
			{
				"label": "预估月利",
				"value": "+%s/月" % ThemeFactory.fmt_compact_money(est_mp),
				"color": ThemeFactory.COL_AGENCY_DARK,
				"tooltip": "基于当前门店客流、品类景气度与厂商返点的月度毛利预估",
			},
			{
				"label": "预计回本",
				"value": "%.1f 个月" % pb_mo,
				"color": pb_col,
				"tooltip": "按签约授权费+首批进货款除以预估月毛利测算的资金回笼月数",
			},
		], true))

		var bot: HBoxContainer = HBoxContainer.new()
		bot.add_theme_constant_override("separation", 8)
		vb.add_child(bot)
		var sign_fee: int = int(eco.get("sign_fee", MarketSim.effective_sign_fee(state, p)))
		var init_qty: int = int(eco.get("init_qty", int(MarketSim.restock_batch_profile(state)["ag_init"])))
		var need_cash: int = int(eco.get("need_cash", sign_fee + int(p["cost_price"]) * init_qty))
		var fmt_foot: Callable = func(v: int) -> String:
			if v >= 100000:
				return ThemeFactory.fmt_compact_money(v)
			if v >= 10000:
				return "¥%.1f万" % (float(v) / 10000.0)
			return ThemeFactory.fmt_money(v)
		var fee_lbl: Label = UiWidgets.make_label("授权 %s · 首进门槛 %s" % [fmt_foot.call(sign_fee), fmt_foot.call(need_cash)], ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK if (not signed and state.cash < need_cash) else ThemeFactory.COL_MUTED, not signed and state.cash < need_cash)
		fee_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fee_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		fee_lbl.tooltip_text = "授权费 %s · 首进 %d 台共需 %s" % [ThemeFactory.fmt_money(sign_fee), init_qty, ThemeFactory.fmt_money(need_cash)]
		bot.add_child(fee_lbl)

		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(122, ThemeFactory.eff_btn_height(30.0))
		if signed:
			btn.text = "✓ 已代理"
			btn.disabled = true
			btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			btn.add_theme_stylebox_override("disabled", UiWidgets.make_recessed_bay(ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_POSITIVE_BORDER, 10, 4))
			btn.add_theme_color_override("font_disabled_color", ThemeFactory.COL_GREEN_DARK)
		elif slots_full:
			btn.text = "柜位已满(%d/%d)" % [state.agencies.size(), max_ag]
			btn.disabled = true
			btn.tooltip_text = "当前代理柜位已满：请先去【我的在售货架】清仓腾位，或升级销售展厅设施 / 扩建专卖卖场"
			btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			btn.add_theme_stylebox_override("disabled", UiWidgets.make_recessed_bay(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 9, 4))
			btn.add_theme_color_override("font_disabled_color", ThemeFactory.COL_AMBER_HOVER)
		else:
			btn.text = "差额(需%s)" % fmt_foot.call(need_cash) if state.cash < need_cash else "签约+首进%d台" % init_qty
			ThemeFactory.style_role_button(btn, "agency", 6)
			UiWidgets.attach_button_juice(btn)
			UiWidgets.apply_affordability(btn, state.cash, need_cash)
			btn.pressed.connect(func() -> void: on_notify.call(MarketSim.sign_agency(state, data, pid, init_qty)))
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		on_guide_pulse.call(btn, "sign_agency")
		bot.add_child(btn)

	# 底部信息条（对照图1「‹ 1/10 › | 共 38 个可代理商品 | 提示：签约需占用 1 个柜位…」）
	# 节点名 MarketPagerAction 供 GamePanels._dock_modal_action 置底固定：
	# 每页 4 张卡片已占满模态框首屏，若留在滚动区内则翻页箭头需滚动才能触达。
	var foot_bar: PanelContainer = PanelContainer.new()
	foot_bar.name = "MarketPagerAction"
	foot_bar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_CARD_BORDER, 9, 6))
	body.add_child(foot_bar)
	var foot_hb: HBoxContainer = HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 10)
	foot_bar.add_child(foot_hb)

	# 页码控件：左箭头 / 「当前页/总页数」/ 右箭头，单页时仍显示但箭头置灰（保持版式稳定）
	var pg_hb: HBoxContainer = HBoxContainer.new()
	pg_hb.add_theme_constant_override("separation", 6)
	foot_hb.add_child(pg_hb)

	var b_prev: Button = Button.new()
	b_prev.text = "‹"
	b_prev.tooltip_text = "上一页"
	b_prev.custom_minimum_size = Vector2(26, ThemeFactory.eff_btn_height(24.0))
	b_prev.disabled = page_index <= 0
	ThemeFactory.style_ghost_button(b_prev, ThemeFactory.COL_AGENCY, 6)
	b_prev.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(14))
	b_prev.pressed.connect(func() -> void:
		var sc_p: ScrollContainer = _find_scroll(b_prev)
		page_index = maxi(0, page_index - 1)
		on_tab.call(2)
		if sc_p != null:
			sc_p.scroll_vertical = 0
	)
	pg_hb.add_child(b_prev)

	var pg_lbl: Label = UiWidgets.make_label("%d/%d" % [page_index + 1, pg_total], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
	pg_lbl.custom_minimum_size = Vector2(40, 0)
	pg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pg_lbl.tooltip_text = "第 %d / %d 页 · 每页 %d 款 · 共 %d 款" % [page_index + 1, pg_total, pg_size, total_n]
	pg_hb.add_child(pg_lbl)

	var b_next: Button = Button.new()
	b_next.text = "›"
	b_next.tooltip_text = "下一页"
	b_next.custom_minimum_size = Vector2(26, ThemeFactory.eff_btn_height(24.0))
	b_next.disabled = page_index >= pg_total - 1
	ThemeFactory.style_ghost_button(b_next, ThemeFactory.COL_AGENCY, 6)
	b_next.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(14))
	b_next.pressed.connect(func() -> void:
		var sc_n: ScrollContainer = _find_scroll(b_next)
		page_index = mini(pg_total - 1, page_index + 1)
		on_tab.call(2)
		if sc_n != null:
			sc_n.scroll_vertical = 0
	)
	pg_hb.add_child(b_next)

	foot_hb.add_child(VSeparator.new())

	var cnt_lbl: Label = UiWidgets.make_label("共 %d 个可代理商品" % total_n, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
	cnt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_hb.add_child(cnt_lbl)
	var tip_lbl: Label = UiWidgets.make_label("提示：签约需占用 1 个柜位，审批进货将直接配送至卖场仓储。", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	foot_hb.add_child(tip_lbl)


static func _render_rival_sourcing(
	body: VBoxContainer,
	console_vb: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_open_panel: Callable
) -> void:
	var sub_l: Label = UiWidgets.make_label("可签约分销友商热销新品赚取渠道差价，或斥资买断版权直接转入我方自研产品线（友好关系享进价与收购折扣；整体并购公司请前往【商战法务 → 战略并购】）。", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	console_vb.add_child(sub_l)

	if state.rival_products.is_empty():
		var emp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp)
		emp.add_child(UiWidgets.make_label("当前中关村暂无友商在售新品，可推进月度等待行业动态或切换至【时代货架选品】签约经典产品。", ThemeFactory.FONT_META, ThemeFactory.COL_MUTED))
		return

	var max_ag: int = EstateSim.max_agency_slots(state)
	var slots_full: bool = state.agencies.size() >= max_ag
	var sorted_rps: Array = state.rival_products.duplicate()
	sorted_rps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("quality", 0)) > int(b.get("quality", 0))
	)

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w, 2, 430.0)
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

		var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(
			ThemeFactory.COL_GREEN if is_signed else ThemeFactory.COL_AGENCY,
			ThemeFactory.COL_SURFACE_SAGE if is_signed else ThemeFactory.COL_SURFACE_WARM,
			false, 11, 9
		)
		grid.add_child(card)
		var outer: HBoxContainer = HBoxContainer.new()
		outer.add_theme_constant_override("separation", 10)
		card.add_child(outer)
		outer.add_child(UiWidgets.ProductPedestal.new(
			int(rp.get("category_id", 0)), 68,
			ThemeFactory.COL_GREEN if is_signed else ThemeFactory.COL_GOLD,
			"%d分" % qual,
			ThemeFactory.COL_GREEN_SOFT if is_signed else ThemeFactory.COL_AMBER_SOFT,
			ThemeFactory.COL_GREEN_DARK if is_signed else ThemeFactory.COL_AMBER_HOVER
		))

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 5)
		outer.add_child(vb)

		var nl: Label = UiWidgets.make_label(String(rp.get("name", "友商新品")), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(nl)

		var tags: HFlowContainer = HFlowContainer.new()
		tags.add_theme_constant_override("h_separation", 5)
		tags.add_theme_constant_override("v_separation", 4)
		vb.add_child(tags)
		tags.add_child(UiWidgets.make_badge(String(terms["rival_name"]), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		tags.add_child(UiWidgets.make_badge(String(terms["cat_name"]).split("/")[0].left(6), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		tags.add_child(UiWidgets.make_badge("关系 %s" % rel_lbl, ThemeFactory.COL_SURFACE_ALT, rel_col))

		var unit_m: int = maxi(0, retail_p - cost_p)
		vb.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "单台差价 (进¥%d)" % cost_p, "value": "+¥%d → 售¥%d" % [unit_m, retail_p], "color": ThemeFactory.COL_GREEN_DARK},
			{"label": "市场月销 · 授权费", "value": "%d台 · %s" % [int(rp.get("monthly_sales", 30)), ThemeFactory.fmt_compact_money(sign_fee)], "color": ThemeFactory.COL_AGENCY_DARK},
			{"label": "版权买断估值", "value": ThemeFactory.fmt_compact_money(buyout_p), "color": ThemeFactory.COL_AMBER_HOVER},
		], true))

		var act_hb: HBoxContainer = HBoxContainer.new()
		act_hb.add_theme_constant_override("separation", 6)
		vb.add_child(act_hb)

		var b_ag: Button = Button.new()
		b_ag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_ag.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
		if is_signed:
			b_ag.text = "已代理 · 去货架"
			ThemeFactory.style_role_button(b_ag, "positive", 6)
			b_ag.pressed.connect(func() -> void: on_tab.call(0))
		elif blocked_hostile:
			b_ag.text = "敌对拒签 · 去外交"
			ThemeFactory.style_ghost_button(b_ag, ThemeFactory.COL_RED, 6)
			b_ag.pressed.connect(func() -> void: on_open_panel.call("rival_interact", rid))
		elif slots_full:
			b_ag.text = "柜位已满(%d/%d)" % [state.agencies.size(), max_ag]
			b_ag.disabled = true
			UiWidgets.style_console_key(b_ag, false, ThemeFactory.COL_AMBER, true)
		else:
			b_ag.text = "代理+首进%d台 (%s)" % [init_qty, ThemeFactory.fmt_compact_money(ag_total)]
			ThemeFactory.style_role_button(b_ag, "agency", 6)
			UiWidgets.apply_affordability(b_ag, state.cash, ag_total)
			var rpid_cap1: int = rpid
			b_ag.pressed.connect(func() -> void: on_notify.call(MarketSim.sign_rival_product_agency(state, data, rpid_cap1), "cash"))
		UiWidgets.attach_button_juice(b_ag)
		act_hb.add_child(b_ag)

		var b_buy: Button = Button.new()
		b_buy.text = "收购版权 (%s)" % ThemeFactory.fmt_compact_money(buyout_p)
		b_buy.tooltip_text = "买断该产品全部版权并转入我方自研产品线（获 45 套库存，可自主定价/量产/发补丁/研发 V2）"
		b_buy.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
		ThemeFactory.style_role_button(b_buy, "gold", 6)
		UiWidgets.attach_button_juice(b_buy)
		UiWidgets.apply_affordability(b_buy, state.cash, buyout_p)
		var rpid_cap2: int = rpid
		b_buy.pressed.connect(func() -> void: on_notify.call(MarketSim.acquire_rival_product(state, data, rpid_cap2), "fanfare"))
		act_hb.add_child(b_buy)
