class_name MarketShelfCards
extends RefCounted

# 卖场子视图：右 62% 在售货架商品详情检视器（自研产品 + 代理商品，Design System V2.8 零裸色值，字号 >= 12）

const ROW_H: float = 30.0
static var expanded_cards: Dictionary = {}


static func reset_expanded_state() -> void:
	expanded_cards.clear()


static func _section_box(host: VBoxContainer, title: String, subtitle: String = "") -> VBoxContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 12, 7))
	host.add_child(pc)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	pc.add_child(vb)
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	hdr.add_child(UiWidgets.make_label(title, ThemeFactory.FONT_BODY, ThemeFactory.COL_BRAND_NAVY, true))
	if not subtitle.is_empty():
		var sl: Label = UiWidgets.make_label(subtitle, ThemeFactory.FONT_META, ThemeFactory.COL_MUTED)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sl.clip_text = true
		sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hdr.add_child(sl)
	return vb


static func _key(text: String, active: bool, accent: Color, tip: String, on_press: Callable, expand: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(ROW_H))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if expand else Control.SIZE_FILL
	UiWidgets.style_console_key(b, active, accent, false)
	UiWidgets.attach_button_juice(b)
	if on_press.is_valid():
		b.pressed.connect(func() -> void: on_press.call())
	return b


static func _role_btn(text: String, role: String, tip: String, on_press: Callable, expand: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(32.0))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if expand else Control.SIZE_FILL
	ThemeFactory.style_role_button(b, role, 7)
	UiWidgets.attach_button_juice(b)
	if on_press.is_valid():
		b.pressed.connect(func() -> void: on_press.call())
	return b


static func _add_badge(host: Container, text: String, bg: Color, fg: Color, tip: String = "") -> void:
	var pc: PanelContainer = UiWidgets.make_badge(text, bg, fg)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not tip.is_empty():
		pc.tooltip_text = tip
		pc.mouse_filter = Control.MOUSE_FILTER_PASS
	host.add_child(pc)


static func _add_priority_button(row: Container, state: GameState, product: Dictionary, on_notify: Callable) -> void:
	if not state.auto_restock_active():
		return
	var pinned := bool(product.get("managed_first", false))
	var button := _key("取消优先" if pinned else "优先托管", pinned, ThemeFactory.COL_PRIMARY, "在管理部名额内优先照看此款。剩余名额按销量分配。", func() -> void:
		on_notify.call_deferred(MarketSim.toggle_managed_priority(state, product), "click")
	)
	button.name = "ShelfPriority"
	row.add_child(button)


static func _render_turnover_bar(host: VBoxContainer, stock: int, sold: int, unit_s: String, can_restock: bool, hint: String) -> void:
	var months: float = float(stock) / float(sold) if sold > 0 else -1.0
	var col: Color = ThemeFactory.COL_GREEN_DARK
	var desc_s: String = ""
	if stock <= 0:
		if not can_restock:
			col = ThemeFactory.COL_TEXT_SUB
			desc_s = "已售完，无需补货"
		elif hint.is_empty():
			desc_s = "当前无现货 · 预计销售前自动补货"
		else:
			col = ThemeFactory.COL_RED_DARK
			desc_s = "当前无现货 · %s" % hint
	elif months >= 0.0:
		if months < 1.0:
			col = ThemeFactory.COL_RED_DARK
		elif months < 2.0:
			col = ThemeFactory.COL_AMBER_HOVER
		desc_s = "现货 %d %s · 按上月销量（%d %s）可售约 %.1f 月%s" % [
			stock, unit_s, sold, unit_s, minf(99.0, months),
			"" if can_restock else " · 已停产售完自动腾位"
		]
	else:
		desc_s = "现货 %d %s · 上月暂无销量记录%s" % [stock, unit_s, "" if can_restock else " · 已停产售完自动腾位"]

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	host.add_child(row)
	var lbl: Label = UiWidgets.make_label(desc_s, ThemeFactory.FONT_META, col, true)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(lbl)

	var bar: ProgressBar = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 3.0
	bar.value = months if sold > 0 else (1.5 if stock > 0 else 0.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(110.0, 8.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.tooltip_text = "库存周转进度（满格 = 3 个月安全备货）"
	bar.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER, 4, 0, 0, 0, 0))
	bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(col, Color(0, 0, 0, 0), 4, 0, 0, 0, 0))
	row.add_child(bar)


static func _render_ad_section(
	host: VBoxContainer,
	state: GameState,
	prod: Dictionary,
	is_agency: bool,
	pkey: String,
	accent: Color,
	notify: Callable,
	is_retired_override: bool = false
) -> void:
	var cur_ad: int = clampi(int(prod.get("ad_tier", 0)), 0, MarketSim.AD_TIERS.size() - 1)
	var sec: VBoxContainer = _section_box(host, "广宣投放", "单品月度流量增幅（悬停查看 ROI 预估）")
	if is_retired_override or bool(prod.get("retired", false)) or bool(prod.get("obsolete", false)):
		sec.add_child(UiWidgets.make_label("该商品已停产或老化，已自动停止投放广宣。", ThemeFactory.FONT_META, ThemeFactory.COL_MUTED))
		return
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	sec.add_child(hb)
	for ti in range(3):
		var tip_s: String = ""
		if ti > 0:
			var roi_o: Dictionary = MarketSim.estimate_ad_roi(state, prod, is_agency, ti)
			var tot_g: int = int(roi_o.get("total_est_gain", roi_o.get("est_gain", 0)))
			var dist_g: int = int(roi_o.get("dist_est_gain", 0))
			var rd_o: int = int(roi_o.get("total_net_delta", roi_o.get("net_delta", 0)))
			var dist_part: String = ("（含下游总代增提 +%s）" % ThemeFactory.fmt_compact_money(dist_g)) if dist_g > 0 else ""
			tip_s = "销量 +%d%% · 月费 %s · ROI 估算：预计月增毛利 %s%s − 月费 %s = %s%s" % [
				int(round((float((MarketSim.AD_TIERS[ti] as Dictionary).get("boost", 1.0)) - 1.0) * 100.0)),
				ThemeFactory.fmt_compact_money(int(roi_o["cost"])),
				ThemeFactory.fmt_compact_money(tot_g),
				dist_part,
				ThemeFactory.fmt_compact_money(int(roi_o["cost"])),
				"+" if rd_o >= 0 else "",
				ThemeFactory.fmt_compact_money(rd_o),
			]
		else:
			tip_s = "不投放广宣，仅靠自然口碑走量"
		var ti_cap: int = ti
		hb.add_child(_key(MarketSim.ad_tier_label(state, ti, true), cur_ad == ti, accent, tip_s, func() -> void:
			notify.call(MarketSim.set_product_ad_tier(state, pkey, ti_cap), "click")
		, true))


static func render_own_inspector(
	host: VBoxContainer,
	op: Dictionary,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_open_panel: Callable,
	on_upgrade_product: Callable,
	stock_hint: String
) -> void:
	host.add_theme_constant_override("separation", 6)
	var oid: int = int(op["id"])
	var is_hw: bool = String(op.get("kind", "software")) == "hardware"
	var unit_s: String = "台" if is_hw else "套"
	var is_obs: bool = bool(op.get("obsolete", false))
	var wave_mo: int = int(op.get("upgrade_wave_months", 0))
	var flash_mo: int = int(op.get("flash_sale_months", 0))
	var ftrait: String = String(op.get("focus_trait", ""))
	var aw_val: int = int(round(float(op.get("awareness", 45.0))))
	var roi_inf: Dictionary = MarketSim.own_product_roi(op)
	var drag_o: Dictionary = OperationsSim.product_piracy_and_defect_drag(state, op)
	var ci_op: Dictionary = OperationsSim.own_product_competitiveness(state, data, op)
	var padv_o: Dictionary = MarketSim.pricing_advice(op, false, 1.15 + float(ci_op.get("price_tol_bonus", 0.0)))
	var net_o: Dictionary = MarketSim.product_last_month_net(state, op, false)
	var stk_val: int = int(op.get("stock", 0))
	var sold_last: int = int(net_o.get("sold", 0))
	var gross_p: int = int(net_o.get("gross_profit", 0))
	var is_bb: bool = bool(roi_inf.get("blockbuster", false))
	var pcode_o: String = String(padv_o.get("code", "fair"))
	var comp_o: Dictionary = RivalAiSim.category_competition_info(state, int(op.get("category_id", 0)), int(op.get("weighted_score", 68)), int(op.get("sell_price", 1000)))
	var lc_op: Dictionary = OperationsSim.category_lifecycle(state, data.categories_by_id.get(int(op.get("category_id", -1)), {})) if is_obs else {}
	var is_sunset: bool = String(lc_op.get("phase", "alive")) == "sunset"

	# 1. 顶部英雄身份卡
	var hero: HBoxContainer = HBoxContainer.new()
	hero.add_theme_constant_override("separation", 12)
	host.add_child(hero)

	var sc_i: int = int(op.get("weighted_score", 60))
	var ped: UiWidgets.ProductPedestal = UiWidgets.ProductPedestal.new(
		int(op.get("category_id", 0)), 88,
		ThemeFactory.COL_GOLD if is_bb else ThemeFactory.COL_PRIMARY,
		("★%d分" if is_bb else "%d分") % sc_i,
		ThemeFactory.COL_AMBER_SOFT if is_bb else ThemeFactory.COL_GREEN_SOFT,
		ThemeFactory.COL_AMBER_HOVER if is_bb else ThemeFactory.COL_GREEN_DARK,
		is_sunset
	)
	ped.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hero.add_child(ped)

	var hvb: VBoxContainer = VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hvb.add_theme_constant_override("separation", 5)
	hero.add_child(hvb)

	var title_l: Label = UiWidgets.make_label(String(op.get("name", "自研产品")), 18, ThemeFactory.COL_TEXT, true)
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(title_l)

	var tags: HFlowContainer = HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 4)
	hvb.add_child(tags)
	_add_badge(tags, "★ 爆款自研" if is_bb else "自研产品", ThemeFactory.COL_GOLD if is_bb else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_BRAND_CREAM_TEXT)
	_add_badge(tags, "V%d.%d" % [int(op.get("version", 1)), V38StrategySim.effective_sp_count(op)], ThemeFactory.COL_SP_BADGE_BG, ThemeFactory.COL_SP_BADGE_FG)
	if bool(op.get("sv_joint_signed", false)):
		_add_badge(tags, "中关村×硅谷联合署名", ThemeFactory.COL_CITY_SV_SOFT, ThemeFactory.COL_CITY_SV)
	if stk_val <= 0 and not is_obs and not stock_hint.is_empty():
		_add_badge(tags, "断货停售", ThemeFactory.COL_RED, ThemeFactory.COL_BRAND_CREAM_TEXT)
	elif is_obs:
		_add_badge(tags, "赛道已退市" if is_sunset else "技术老化", ThemeFactory.COL_RED if is_sunset else ThemeFactory.COL_AMBER, ThemeFactory.COL_BRAND_CREAM_TEXT)
	if float(drag_o.get("piracy_pct", 0.0)) >= 0.03 or float(drag_o.get("defect_pct", 0.0)) >= 0.02:
		_add_badge(tags, String(drag_o["status_label"]), ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK)
	if pcode_o != "fair":
		_add_badge(tags, String(padv_o["tag"]), ThemeFactory.COL_RED_SOFT if pcode_o == "high" else ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_RED_DARK if pcode_o == "high" else ThemeFactory.COL_AGENCY_DARK)
	if flash_mo > 0:
		_add_badge(tags, "特卖 %d月" % flash_mo, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK)
	if wave_mo > 0:
		_add_badge(tags, "换机潮 %d月" % wave_mo, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER)
	if not ftrait.is_empty():
		_add_badge(tags, ftrait.split("（")[0], ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK)

	var top_rn: String = String(comp_o.get("top_rival_name", ""))
	var meta_s: String = "自研 · V%d.%d · %s · 热度 %d · 竞争力 %d（%s）· 市占 %d%%%s" % [
		int(op.get("version", 1)), V38StrategySim.effective_sp_count(op), "硬件" if is_hw else "软件", aw_val,
		int(ci_op.get("index", 50)), String(ci_op.get("label", "均衡")), int(comp_o.get("share_pct", 0)),
		(" · 劲敌 %s" % top_rn) if not top_rn.is_empty() else "",
	]
	var meta_l: Label = UiWidgets.make_label(meta_s, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	meta_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(meta_l)

	# 2. 核心指标三联舱 + 周转条
	host.add_child(UiWidgets.make_metric_triplet_bay([
		{
			"label": "上月毛利 (%d%s)" % [sold_last, unit_s],
			"value": "%s%s/月" % ["+" if gross_p >= 0 else "", ThemeFactory.fmt_compact_money(gross_p)],
			"color": ThemeFactory.COL_GREEN_DARK if gross_p >= 0 else ThemeFactory.COL_RED_DARK,
		},
		{
			"label": "研发回报率 (ROI)",
			"value": "%d%%" % int(roi_inf.get("roi_pct", 0)),
			"color": ThemeFactory.COL_GOLD_DARK if is_bb else ThemeFactory.COL_PRIMARY,
			"tooltip": "研发投入 %s · 累计回报 %s" % [ThemeFactory.fmt_compact_money(int(roi_inf.get("dev_cost", 0))), ThemeFactory.fmt_compact_money(int(roi_inf.get("total_return", 0)))],
		},
		{
			"label": "零售毛利率",
			"value": "%d%%" % int(padv_o.get("margin_pct", 0)),
			"color": ThemeFactory.COL_GREEN_DARK if int(padv_o.get("margin_pct", 0)) >= 30 else ThemeFactory.COL_AMBER_HOVER,
		},
	], false))
	_render_turnover_bar(host, stk_val, sold_last, unit_s, not (is_sunset or is_obs), stock_hint)

	# 3. 定价策略分区
	var sec_p: VBoxContainer = _section_box(host, "定价策略", "公允 %s · 最优 %s" % [ThemeFactory.fmt_money(int(padv_o["fair_price"])), ThemeFactory.fmt_money(int(padv_o["best_price"]))])
	var pr_row: HBoxContainer = HBoxContainer.new()
	pr_row.add_theme_constant_override("separation", 8)
	sec_p.add_child(pr_row)
	var price_l: Label = UiWidgets.make_label("当前售价 %s" % ThemeFactory.fmt_money(int(op["sell_price"])), ThemeFactory.FONT_SECTION, ThemeFactory.COL_AMBER_HOVER, true)
	price_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr_row.add_child(price_l)
	var cost_l: Label = UiWidgets.make_label("单位成本 %s" % ThemeFactory.fmt_compact_money(int(op["unit_cost"])), ThemeFactory.FONT_META, ThemeFactory.COL_MUTED)
	cost_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr_row.add_child(cost_l)
	pr_row.add_child(_key("-5%", false, ThemeFactory.COL_GOLD, "下调 5%", func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 0.95))), "click")))
	pr_row.add_child(_key("公允价", false, ThemeFactory.COL_GREEN, "一键回调至公允价 ¥%d" % int(padv_o["fair_price"]), func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(padv_o["fair_price"])), "click")))
	pr_row.add_child(_key("最优价", false, ThemeFactory.COL_AMBER, "按当前竞争力一键设为预计零售毛利最高价 ¥%d" % int(padv_o["best_price"]), func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(padv_o["best_price"])), "click")))
	pr_row.add_child(_key("+5%", false, ThemeFactory.COL_GOLD, "上调 5%", func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 1.05))), "click")))
	if not is_obs and not state.distributors.is_empty():
		var quote := MarketSim.distributor_quote(state, op, ci_op)
		var note := "分销净回款 %s/%s · 渠道认可售价上限 %s" % [
			ThemeFactory.fmt_money(int(quote.net_unit)), unit_s, ThemeFactory.fmt_money(int(quote.max_price))]
		if quote.logistics_rate > 0:
			note += " · 已计跨区仓配 %.2f%%" % (100.0 * float(quote.logistics_rate))
		if quote.overpriced:
			note += " · 超价使提货需求降低 %d%%，溢价回落" % maxi(1, roundi(100.0 * (1.0 - float(quote.demand_mult))))
		var quote_l := UiWidgets.make_label(note, ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER if quote.overpriced else ThemeFactory.COL_TEXT_SUB)
		quote_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sec_p.add_child(quote_l)

	# 4. 补货与库存操作分区
	var bp_o: Dictionary = MarketSim.restock_batch_profile(state)
	var own_b_q: int = int(bp_o["own_batch"])
	var out_b_q: int = int(bp_o["out_batch"])
	var batch_cost_o: int = 0
	var sec_s: VBoxContainer = _section_box(host, "补货与库存调度")
	var brow: HFlowContainer = HFlowContainer.new()
	brow.add_theme_constant_override("h_separation", 8)
	brow.add_theme_constant_override("v_separation", 6)
	sec_s.add_child(brow)
	if is_hw and EstateSim.total_factory_capacity(state) > 0:
		var fac_avail_m: int = FactorySim.available_capacity(state)
		var fac_unit_m: int = int(OperationsSim.restock_unit_cost(state, op)["unit_cost"])
		batch_cost_o = fac_unit_m * own_b_q
		var b_dir_fac: Button = _role_btn("工厂直排 +%d" % own_b_q, "positive", "用自有工厂为本品排产 %d 台（成本 %s）" % [own_b_q, ThemeFactory.fmt_compact_money(batch_cost_o)], func() -> void: on_notify.call(FactorySim.produce_own_hardware(state, oid, own_b_q), "cash"))
		if fac_avail_m < own_b_q:
			b_dir_fac.disabled = true
			b_dir_fac.tooltip_text = "本月空闲工厂产能不足（需 %d / 剩 %d 台）" % [own_b_q, fac_avail_m]
		else:
			UiWidgets.apply_affordability(b_dir_fac, state.cash, batch_cost_o)
		brow.add_child(b_dir_fac)
	elif is_hw:
		var out_ci: Dictionary = OperationsSim.restock_unit_cost(state, op)
		var out_unit: int = int(out_ci["unit_cost"])
		var out_mk_p: int = int(round((float(out_ci["mult"]) - 1.0) * 100.0))
		batch_cost_o = out_unit * out_b_q
		var b_out_fac: Button = _role_btn("代工急补 +%d" % out_b_q, "gold", "委托外部代工厂急补 %d 台（成本 +%d%%）" % [out_b_q, out_mk_p], func() -> void: on_notify.call(OperationsSim.restock_own_product(state, oid, out_b_q), "cash"))
		UiWidgets.apply_affordability(b_out_fac, state.cash, batch_cost_o)
		brow.add_child(b_out_fac)
	else:
		var disc_unit_c: int = int(op.get("unit_cost", 100))
		batch_cost_o = disc_unit_c * own_b_q
		var b_add: Button = _role_btn("压盘补货 +%d" % own_b_q, "positive", "压制光盘 %d 套补充现货（单价 %s）" % [own_b_q, ThemeFactory.fmt_money(disc_unit_c)], func() -> void: on_notify.call(OperationsSim.restock_own_product(state, oid, own_b_q), "cash"))
		UiWidgets.apply_affordability(b_add, state.cash, batch_cost_o)
		brow.add_child(b_add)

	var stock_pill: PanelContainer = PanelContainer.new()
	stock_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stock_pill.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(32.0))
	stock_pill.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 10, 4))
	var sp_lbl: Label = UiWidgets.make_label("当前现货 %d%s · 预计成本 %s" % [stk_val, unit_s, ThemeFactory.fmt_compact_money(batch_cost_o)], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true)
	sp_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stock_pill.add_child(sp_lbl)
	brow.add_child(stock_pill)
	if not is_obs and not is_sunset:
		_add_priority_button(brow, state, op, on_notify)

	if stk_val >= 15 and flash_mo <= 0:
		brow.add_child(_key("限时清仓 (75折)", false, ThemeFactory.COL_AMBER, "售价 75 折并开启 2 个月限时清仓特卖（去化提速 +55%，热度 +6）", func() -> void: on_notify.call(MarketSim.start_own_flash_sale(state, oid), "cash")))
	if is_hw:
		var has_fac_hdr: bool = EstateSim.total_factory_capacity(state) > 0
		brow.add_child(_key("工厂排产 →" if has_fac_hdr else "外部代工 →", false, ThemeFactory.COL_GREEN, "前往工厂中心排产或切换合作代工厂", func() -> void: on_open_panel.call("factory")))
	if is_obs:
		brow.add_child(UiWidgets.make_confirm_action_button("主动下架", "确认下架?", func() -> void: on_notify.call(OperationsSim.retire_own_product(state, oid)), "ghost_danger", 2.6, ROW_H))

	# 5. 广宣投放分区
	_render_ad_section(host, state, op, false, "own:%d" % oid, ThemeFactory.COL_GOLD, on_notify)

	# 6. 铺货渠道与版本迭代分区
	var cur_ch: int = clampi(int(op.get("sales_channel", 0)), 0, MarketSim.SALES_CHANNELS.size() - 1)
	var cur_ch_d: Dictionary = MarketSim.sales_channel_info(state, cur_ch)
	var sec_ch: VBoxContainer = _section_box(host, "铺货渠道与版本迭代", String(cur_ch_d.get("name", "直营")))
	var retained := MarketSim.generation_demand_factor(state, op)
	if retained < 1.0:
		var legacy := UiWidgets.make_label("新版已上市 · 旧版可保留约 %d%% 需求。降价或清仓可挽回部分客户。" % roundi(retained * 100), 12, ThemeFactory.COL_AMBER_HOVER)
		legacy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sec_ch.add_child(legacy)
	var ch_r: HBoxContainer = HBoxContainer.new()
	ch_r.add_theme_constant_override("separation", 6)
	sec_ch.add_child(ch_r)
	for ci in range(MarketSim.SALES_CHANNELS.size()):
		var ch_d: Dictionary = MarketSim.sales_channel_info(state, ci)
		var ci_cap: int = ci
		ch_r.add_child(_key(String(ch_d["name"]).left(6), cur_ch == ci, ThemeFactory.COL_AGENCY if ci == 0 else ThemeFactory.COL_PRIMARY,
			"%s（渠道抽成 -%d%% · 需求 +%d%%）：%s" % [String(ch_d["name"]), int(round(float(ch_d["fee_rate"]) * 100.0)), int(round((float(ch_d["vol_mult"]) - 1.0) * 100.0)), String(ch_d["desc"])],
			func() -> void: on_notify.call(MarketSim.set_own_product_channel(state, oid, ci_cap), "click"), true))

	var iter_r: HFlowContainer = HFlowContainer.new()
	iter_r.add_theme_constant_override("h_separation", 8)
	iter_r.add_theme_constant_override("v_separation", 6)
	sec_ch.add_child(iter_r)
	var op_cid: int = int(op.get("category_id", -1))
	var succ_proj := OperationsSim.active_project_for_category(state, op_cid)
	if not succ_proj.is_empty():
		var status := "V%d 研发中 · %d%% →" % [int(succ_proj.get("version", 1)), int(succ_proj.get("progress", 0.0))]
		iter_r.add_child(_key(status, true, ThemeFactory.COL_PRIMARY, "查看【%s】研发进度" % String(succ_proj.get("name", "")), func() -> void:
			ResearchSetupView.setup_mode = "active"
			on_open_panel.call("research", 0)
		))
	elif on_upgrade_product.is_valid():
		var next_ver: int = int(OperationsSim.predecessor_preview(state, op_cid)["next_version"])
		iter_r.add_child(_key("立项迭代 V%d →" % next_ver, false, ThemeFactory.COL_GOLD, "跳转研发中心立项下一代版本（自动继承底蕴与预填名称）", on_upgrade_product.bind(op)))
	if state.turn_index - int(op.get("last_launch_promo_turn", -99)) >= 12:
		var p_ev_c: int = MarketSim.launch_event_cost(state, op)
		var b_lpr: Button = _key("举办新品发布会 (%s)" % ThemeFactory.fmt_compact_money(p_ev_c), false, ThemeFactory.COL_AMBER, "举办新品发布会：热度 +30、3 月热销 +16%、声望 +2，并现场收获 1 笔机构大单", func() -> void: on_notify.call(MarketSim.run_product_launch_event(state, data, oid), "unlock"))
		UiWidgets.apply_affordability(b_lpr, state.cash, p_ev_c)
		iter_r.add_child(b_lpr)
	V38StrategyWidgets.render_sp_patch_row(sec_ch, state, data, op, on_notify)


static func render_agency_inspector(
	host: VBoxContainer,
	ag: Dictionary,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	stock_hint: String
) -> void:
	host.add_theme_constant_override("separation", 6)
	var pid: int = int(ag["pid"])
	var ml: int = int(ag.get("months_left", 12))
	var base_p: Dictionary = data.catalog_by_pid.get(pid, {}) if not bool(ag.get("is_rival_agency", false)) else {"sign_fee": int(ag.get("sign_fee", 4000))}
	var is_ret := MarketSim.agency_restock_closed(state, data, ag)
	var no_renew := bool(ag.get("no_renew", false))
	var is_excl: bool = bool(ag.get("exclusive", false))
	var fls_mo: int = int(ag.get("flash_sale_months", 0))
	var t_ag: Dictionary = MarketSim.agency_tier_info(ag)
	var t_lv: int = int(t_ag.get("tier", 1))
	var t_disc_p: int = roundi(MarketSim.agency_rebate(state, ag) * 100.0)
	var padv_a: Dictionary = MarketSim.pricing_advice(ag, true)
	var net_a: Dictionary = MarketSim.product_last_month_net(state, ag, true)
	var stk_val: int = int(ag.get("stock", 0))
	var disp_gp: int = int(net_a.get("gross_profit", 0))
	var disp_sold: int = int(net_a.get("sold", 0))
	var comp_a: Dictionary = RivalAiSim.category_competition_info(state, int(ag.get("category_id", 0)), int(ag.get("quality", 50)) + 22, int(ag.get("sell_price", 600)))
	var pcode_a: String = String(padv_a.get("code", "fair"))

	# 1. 顶部英雄身份卡
	var hero: HBoxContainer = HBoxContainer.new()
	hero.add_theme_constant_override("separation", 12)
	host.add_child(hero)

	var ped_col: Color = ThemeFactory.COL_GOLD if (is_excl or ml <= 3) else ThemeFactory.COL_AGENCY
	var ped_tag: String = "停产" if is_ret else "剩%d月" % ml
	var ped: UiWidgets.ProductPedestal = UiWidgets.ProductPedestal.new(
		int(ag.get("category_id", 0)), 88, ped_col, ped_tag,
		ThemeFactory.COL_RED_SOFT if (is_ret or stk_val <= 0) else (ThemeFactory.COL_AMBER_SOFT if (is_excl or ml <= 3) else ThemeFactory.COL_AGENCY_SOFT),
		ThemeFactory.COL_RED_DARK if (is_ret or stk_val <= 0) else (ThemeFactory.COL_AMBER_HOVER if (is_excl or ml <= 3 or t_lv >= 3) else ThemeFactory.COL_AGENCY_DARK),
		is_ret
	)
	ped.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hero.add_child(ped)

	var hvb: VBoxContainer = VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hvb.add_theme_constant_override("separation", 5)
	hero.add_child(hvb)

	var title_l: Label = UiWidgets.make_label(String(ag.get("name", "代理商品")), 18, ThemeFactory.COL_TEXT, true)
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(title_l)

	var tags: HFlowContainer = HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 4)
	hvb.add_child(tags)
	if stk_val <= 0 and not is_ret and not stock_hint.is_empty():
		_add_badge(tags, "断货停售", ThemeFactory.COL_RED, ThemeFactory.COL_BRAND_CREAM_TEXT)
	elif is_ret:
		_add_badge(tags, "已停产 · 清仓", ThemeFactory.COL_RED, ThemeFactory.COL_BRAND_CREAM_TEXT)
	elif ml <= 3:
		_add_badge(tags, "▲ 合约剩%d月" % ml, ThemeFactory.COL_RED, ThemeFactory.COL_BRAND_CREAM_TEXT)
	elif is_excl:
		_add_badge(tags, "★ 区域独家", ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_CREAM_TEXT)
	elif t_lv >= 3:
		_add_badge(tags, "★ 畅销代理", ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_CREAM_TEXT)
	else:
		_add_badge(tags, "授权代理", ThemeFactory.COL_AGENCY, ThemeFactory.COL_BRAND_CREAM_TEXT)
	_add_badge(tags, String(t_ag["label"]), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB)
	if fls_mo > 0:
		_add_badge(tags, "促销中 %d月" % fls_mo, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK)
	if pcode_a != "fair":
		_add_badge(tags, String(padv_a["tag"]), ThemeFactory.COL_RED_SOFT if pcode_a == "high" else ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_RED_DARK if pcode_a == "high" else ThemeFactory.COL_AGENCY_DARK)
	if t_disc_p > 0:
		_add_badge(tags, "返点 -%d%%" % t_disc_p, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER)

	var top_rna: String = String(comp_a.get("top_rival_name", ""))
	var meta_s: String = "%s · 约剩 %d 月 · 热度 %d · 累计出货 %d 台 · 市占 %d%%%s" % [
		String(ag.get("vendor", "厂商")), ml, int(round(float(ag.get("awareness", 45.0)))),
		int(t_ag.get("sold", 0)), int(comp_a.get("share_pct", 0)),
		(" · 劲敌 %s" % top_rna) if not top_rna.is_empty() else "",
	]
	var meta_l: Label = UiWidgets.make_label(meta_s, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	meta_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(meta_l)

	# 2. 核心指标三联舱 + 周转条
	host.add_child(UiWidgets.make_metric_triplet_bay([
		{
			"label": "上月毛利 (%d台)" % disp_sold,
			"value": "%s%s/月" % ["+" if disp_gp >= 0 else "", ThemeFactory.fmt_compact_money(disp_gp)],
			"color": ThemeFactory.COL_GREEN_DARK if disp_gp >= 0 else ThemeFactory.COL_RED_DARK,
		},
		{
			"label": "授权与进货返点",
			"value": "%s · +%d%%信任" % [("-%d%%" % t_disc_p) if t_disc_p > 0 else "0%", int(round(float(t_ag.get("sales_bonus", 0.0)) * 100.0))],
			"color": ThemeFactory.COL_AGENCY_DARK,
			"tooltip": ("再出货 %d 台晋升高一级返点" % (int(t_ag.next_units) - int(t_ag.sold))) if int(t_ag.next_units) > 0 else "已达单品最高授权等级",
		},
		{
			"label": "合约期限",
			"value": "已停产" if is_ret else ("剩 %d 月 · 不续" % ml if no_renew else "剩 %d 个月" % ml),
			"color": ThemeFactory.COL_RED_DARK if (is_ret or ml <= 3) else ThemeFactory.COL_TEXT,
		},
	], false))
	_render_turnover_bar(host, stk_val, disp_sold, "台", not is_ret, stock_hint)
	EmpireView.add_agency(host, state)

	# 3. 定价策略分区
	var sec_p: VBoxContainer = _section_box(host, "定价策略", "建议零售价 %s（毛利率 %d%%）" % [ThemeFactory.fmt_money(int(padv_a["fair_price"])), int(padv_a["margin_pct"])])
	var pr_row: HBoxContainer = HBoxContainer.new()
	pr_row.add_theme_constant_override("separation", 8)
	sec_p.add_child(pr_row)
	var price_l: Label = UiWidgets.make_label("当前售价 %s" % ThemeFactory.fmt_money(int(ag["sell_price"])), ThemeFactory.FONT_SECTION, ThemeFactory.COL_AMBER_HOVER, true)
	price_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr_row.add_child(price_l)
	var cost_l: Label = UiWidgets.make_label("进价 %s" % ThemeFactory.fmt_compact_money(int(ag["cost_price"])), ThemeFactory.FONT_META, ThemeFactory.COL_MUTED)
	cost_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr_row.add_child(cost_l)
	if not is_ret:
		pr_row.add_child(_key("-5%", false, ThemeFactory.COL_GOLD, "下调 5%", func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, int(round(float(ag["sell_price"]) * 0.95))), "click")))
		pr_row.add_child(_key("公允价", false, ThemeFactory.COL_GREEN, "一键回调至公允零售价 ¥%d（毛利率 %d%%）" % [int(padv_a["fair_price"]), int(padv_a["margin_pct"])], func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, int(padv_a["fair_price"])), "click")))
		pr_row.add_child(_key("+5%", false, ThemeFactory.COL_GOLD, "上调 5%", func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, int(round(float(ag["sell_price"]) * 1.05))), "click")))
	else:
		var ret_pr_note: Label = UiWidgets.make_label("已停产商品按现价自然清仓，暂不支持调价", ThemeFactory.FONT_META, ThemeFactory.COL_MUTED)
		ret_pr_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sec_p.add_child(ret_pr_note)

	# 4. 补货、续约与清仓分区
	var sec_s: VBoxContainer = _section_box(host, "补货、合约与渠道特权")
	var brow: HFlowContainer = HFlowContainer.new()
	brow.add_theme_constant_override("h_separation", 8)
	brow.add_theme_constant_override("v_separation", 6)
	sec_s.add_child(brow)
	var cp_ag: int = int(ag["cost_price"])
	if is_ret:
		var ret_l: Label = UiWidgets.make_label("厂商已停产：自然售完当前剩余 %d 台现货后将自动移出货架并腾出 1 个代理柜位。" % stk_val, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		ret_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sec_s.add_child(ret_l)
		var liq_lbl := "移出货架腾位" if stk_val <= 0 else "6.5折清仓 · %s" % ThemeFactory.fmt_money(MarketSim.agency_salvage_unit(ag) * stk_val)
		var liq_tip := "按进价的 65% 回收现货并腾出代理柜位，到期回收价相同。"
		brow.add_child(_role_btn(liq_lbl, "neutral" if stk_val <= 0 else "danger", liq_tip, func() -> void: on_notify.call(MarketSim.clearance_liquidate_agency(state, pid), "cash")))
	else:
		var bp_a: Dictionary = MarketSim.restock_batch_profile(state)
		var q_sm: int = int(bp_a["ag_small"])
		var q_lg: int = int(bp_a["ag_large"])
		var cost_sm := MarketSim.agency_restock_cost(state, ag, q_sm)
		var cost_lg := MarketSim.agency_restock_cost(state, ag, q_lg)
		var b_sm: Button = _role_btn("补货 +%d台（%d折）" % [q_sm, _eff_disc(cost_sm, cp_ag * q_sm)], "agency", "小批补货 %d 台实付 %s（含批量与渠道返点）" % [q_sm, ThemeFactory.fmt_compact_money(cost_sm)], func() -> void: on_notify.call(MarketSim.restock_agency(state, pid, q_sm), "cash"))
		UiWidgets.apply_affordability(b_sm, state.cash, cost_sm)
		brow.add_child(b_sm)

		var b_lg: Button = _key("大批补货 +%d台（%d折 · %s）" % [q_lg, _eff_disc(cost_lg, cp_ag * q_lg), ThemeFactory.fmt_compact_money(cost_lg)], false, ThemeFactory.COL_GOLD, "大批量补货 %d 台实付 %s（含更高批量折扣）" % [q_lg, ThemeFactory.fmt_compact_money(cost_lg)], func() -> void: on_notify.call(MarketSim.restock_agency(state, pid, q_lg), "cash"))
		UiWidgets.apply_affordability(b_lg, state.cash, cost_lg)
		brow.add_child(b_lg)
		_add_priority_button(brow, state, ag, on_notify)

		if ml <= 4 and not no_renew:
			var renew_fee: int = MarketSim.agency_renew_fee(base_p, ag, state)
			var br: Button = _role_btn("续约 (%s)" % ThemeFactory.fmt_compact_money(renew_fee), "positive" if ml <= 2 else "gold", "合约仅剩 %d 个月：续约 12 个月，授权费 %s" % [ml, ThemeFactory.fmt_compact_money(renew_fee)], func() -> void: on_notify.call(MarketSim.renew_agency(state, data, pid), "cash"))
			UiWidgets.apply_affordability(br, state.cash, renew_fee)
			brow.add_child(br)
		if stk_val >= 15 and fls_mo <= 0:
			brow.add_child(_key("限时促销 (78折)", false, ThemeFactory.COL_RED, "售价 78 折开启 2 个月冲量促销（去化提速 +45%，热度 +5）", func() -> void: on_notify.call(MarketSim.start_agency_flash_sale(state, pid), "cash")))
		if not is_excl and t_lv >= 2:
			var ex_cost: int = MarketSim.agency_exclusive_cost(state, ag)
			var b_excl: Button = _key("签约区域独家 (%s)" % ThemeFactory.fmt_compact_money(ex_cost), false, ThemeFactory.COL_AMBER, "核心/区域总代专属特权：进货返点再减 -5%、销量 +16%、免疫友商低价压制、大单派发翻倍", func() -> void: on_notify.call(MarketSim.upgrade_agency_exclusive(state, pid), "unlock"))
			UiWidgets.apply_affordability(b_excl, state.cash, ex_cost)
			brow.add_child(b_excl)

		var ag_stock_br: int = maxi(0, stk_val)
		var est_salv_br := ag_stock_br * MarketSim.agency_salvage_unit(ag)
		var b_liq: Button = UiWidgets.make_confirm_action_button("清仓腾位", "确认移出?" if ag_stock_br <= 0 else "确认回收 %s?" % ThemeFactory.fmt_money(est_salv_br), func() -> void: on_notify.call(MarketSim.clearance_liquidate_agency(state, pid), "cash"), "ghost_danger", 2.8, ROW_H)
		b_liq.tooltip_text = "库存已清空，两次点击移出货架并腾出 1 个代理柜位" if ag_stock_br <= 0 else "按进价的 65%% 回收剩余 %d 台库存（%s），腾出 1 个代理柜位" % [ag_stock_br, ThemeFactory.fmt_money(est_salv_br)]
		brow.add_child(b_liq)

	# 5. 广宣投放与贸工技跃迁分区
	_render_ad_section(host, state, ag, true, "ag:%d" % pid, ThemeFactory.COL_AGENCY, on_notify, is_ret)
	V37DomesticWidgets.render_agency_leap_section(host, state, data, ag, on_notify)


static func _eff_disc(paid: int, list_cost: int) -> int:
	return clampi(int(round(float(paid) / float(maxi(1, list_cost)) * 100.0)), 50, 100)
