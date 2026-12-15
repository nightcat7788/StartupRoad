class_name MarketShelfCards
extends RefCounted

# 卖场子视图：在售货架商品卡片（自研产品 + 代理商品），Design System V2.8 零裸色值
# 对照参考图 02「我的在售货架 · 代理产品管理」：左上角身份绶带 + 左侧展台与现货周转读数
# + 右侧「名称与月毛利 / 渠道或厂商 / 价格舱 / 主操作行 / 广宣行」。单卡约 180px 高，1366x820 下两排完整落在首屏。

const RIBBON_LIFT: float = 6.0
const LEFT_COL_W: float = 112.0
const ROW_H: float = 28.0
# 单卡渐进披露展开状态（键为 "own:<id>" / "ag:<pid>"），切存档或清空货架时由 MarketShelfView.reset_view_state 复位
static var expanded_cards: Dictionary = {}


static func reset_expanded_state() -> void:
	expanded_cards.clear()


static func _row(parent: VBoxContainer, sep: int = 4) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", sep)
	parent.add_child(hb)
	return hb


# 紧凑键帽：档位、步进与次级动作用；expand 时按行内剩余宽度均分
static func _key(text: String, active: bool, accent: Color, tip: String, on_press: Callable, expand: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(ROW_H))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if expand else Control.SIZE_FILL
	UiWidgets.style_console_key(b, active, accent, true)
	UiWidgets.attach_button_juice(b)
	if on_press.is_valid():
		b.pressed.connect(func() -> void: on_press.call())
	return b


# 语义角色主按钮：补货、续约、清仓等一行里最该点的动作
static func _role_btn(text: String, role: String, tip: String, on_press: Callable, expand: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if expand else Control.SIZE_FILL
	ThemeFactory.style_role_button(b, role, 6)
	UiWidgets.attach_button_juice(b)
	if on_press.is_valid():
		b.pressed.connect(func() -> void: on_press.call())
	return b


static func _badge(host: HBoxContainer, text: String, bg: Color, fg: Color, tip: String = "") -> void:
	var pc: PanelContainer = UiWidgets.make_badge(text, bg, fg)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not tip.is_empty():
		pc.tooltip_text = tip
		pc.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(pc)


# 卡片外壳：普通 Control 包一层，让身份绶带压在卡片上边框外侧，再挂左右两栏
static func _shell(grid: GridContainer, accent: Color, bg: Color, ribbon: Array) -> Dictionary:
	var wrap: Control = Control.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(wrap)
	var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(accent, bg, false, 10, 7)
	wrap.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_top = 0.0
	var sync_size: Callable = func() -> void:
		wrap.custom_minimum_size = card.get_combined_minimum_size()
	card.minimum_size_changed.connect(sync_size)
	sync_size.call()
	var main: HBoxContainer = HBoxContainer.new()
	main.add_theme_constant_override("separation", 10)
	card.add_child(main)
	var left: VBoxContainer = VBoxContainer.new()
	left.custom_minimum_size = Vector2(LEFT_COL_W, 0.0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 3)
	main.add_child(left)
	if not String(ribbon[0]).is_empty():
		var rb: PanelContainer = UiWidgets.make_badge(String(ribbon[0]), ribbon[1], ribbon[2])
		rb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		left.add_child(rb)
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 2)
	main.add_child(right)
	return {"left": left, "right": right}


# 左栏：产品展台 + 「N台 · 可售 X 月」单行读数 + 周转条（对照图2 左侧「现货 85台 · 1.8月」）
static func _stock_block(left: VBoxContainer, prod: Dictionary, is_agency: bool, can_restock: bool, ped_badge: String, ped_accent: Color, ped_bg: Color, ped_fg: Color) -> void:
	var stock: int = int(prod.get("stock", 0))
	var sold: int = int(prod.get("last_month_sold", 0))
	var months: float = float(stock) / float(sold) if sold > 0 else -1.0
	var unit_s: String = "台" if (is_agency or String(prod.get("kind", "software")) == "hardware") else "套"
	left.add_child(UiWidgets.ProductPedestal.new(
		int(prod.get("category_id", 0)), int(LEFT_COL_W), ped_accent, ped_badge, ped_bg, ped_fg, not can_restock
	))
	var col: Color = ThemeFactory.COL_GREEN_DARK
	var turns_s: String = ""
	if stock <= 0:
		col = ThemeFactory.COL_RED_DARK
	elif months >= 0.0:
		turns_s = " · %.1f月" % minf(99.0, months)
		if months < 1.0:
			col = ThemeFactory.COL_RED_DARK
		elif months < 2.0:
			col = ThemeFactory.COL_AMBER_HOVER
	var val: Label = UiWidgets.make_label(("%d%s%s" % [stock, unit_s, turns_s]) if stock > 0 else "断货", ThemeFactory.FONT_BODY, col, true)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val.clip_text = true
	val.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	val.mouse_filter = Control.MOUSE_FILTER_STOP
	left.add_child(val)
	var bar: ProgressBar = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 3.0
	bar.value = months if sold > 0 else 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, 5.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER, 3, 0, 0, 0, 0))
	bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(col, Color(0, 0, 0, 0), 3, 0, 0, 0, 0))
	left.add_child(bar)
	var tip_s: String = "上月售出 %d %s\n%s\n%s" % [
		sold, unit_s,
		"按上月销量可售约 %.1f 月" % months if months >= 0.0 else "上月未产生销量，暂无法估算周转",
		"建议保持至少 2 个月销量作为安全库存" if can_restock else "产品已停产，售完自动清仓腾出代理柜位",
	]
	val.tooltip_text = "现货 %d %s\n" % [stock, unit_s] + tip_s


# 标题行：商品名（弹性裁切）+ 「+¥X/月」上月毛利读数（含义在悬停提示），右侧再挂 1~2 个小键
static func _title_row(right: VBoxContainer, name_s: String, tip_s: String, gross_p: int, sold_last: int, unit_s: String) -> HBoxContainer:
	var hb: HBoxContainer = _row(right, 6)
	var nl: Label = UiWidgets.make_label(name_s, ThemeFactory.FONT_SECTION, ThemeFactory.COL_TEXT, true)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.tooltip_text = tip_s
	nl.mouse_filter = Control.MOUSE_FILTER_STOP
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(nl)
	var gp_col: Color = ThemeFactory.COL_GREEN_DARK if gross_p >= 0 else ThemeFactory.COL_RED_DARK
	var gv: Label = UiWidgets.make_label("%s%s/月" % ["+" if gross_p >= 0 else "", ThemeFactory.fmt_compact_money(gross_p)], ThemeFactory.FONT_CARD_TITLE, gp_col, true)
	gv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gv.mouse_filter = Control.MOUSE_FILTER_STOP
	gv.tooltip_text = "上月毛利：上月售出 %d %s 的销售毛利（按当前售价与成本口径，未扣广宣月费）" % [sold_last, unit_s]
	hb.add_child(gv)
	return hb


# 价格行：凹槽读数舱（售价 · 成本）+ 步进键同排（对照图2「售价 ¥1,280 · 进价 ¥860 / -5% 公允 +5%」）
static func _price_bay(right: VBoxContainer, price_s: String, cost_s: String, tip_s: String, steppers: Array) -> void:
	var hb: HBoxContainer = _row(right, 5)
	var bay: PanelContainer = PanelContainer.new()
	bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 8, 2))
	hb.add_child(bay)
	var bh: HBoxContainer = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 5)
	bay.add_child(bh)
	var pl: Label = UiWidgets.make_label(price_s, ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_AMBER_HOVER, true)
	pl.tooltip_text = tip_s
	pl.mouse_filter = Control.MOUSE_FILTER_STOP
	bh.add_child(pl)
	if not cost_s.is_empty():
		var cl: Label = UiWidgets.make_label(cost_s, ThemeFactory.FONT_META, ThemeFactory.COL_MUTED)
		cl.tooltip_text = tip_s
		cl.mouse_filter = Control.MOUSE_FILTER_STOP
		cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bh.add_child(cl)
	for st_b in steppers:
		hb.add_child(st_b)


# 广宣行：「广告」+ 三档键；tail 追加该卡片特有的尾随动作（促销 / 清仓腾位）
static func _ad_row(right: VBoxContainer, state: GameState, prod: Dictionary, is_agency: bool, pkey: String, accent: Color, notify: Callable, tail: Array, is_retired_override: bool = false) -> void:
	var hb: HBoxContainer = _row(right, 5)
	var l_ad: Label = UiWidgets.make_label("广告", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true)
	l_ad.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(l_ad)
	# 已退市 / 老化的存量品不再投放广宣（与 MarketSim.set_product_ad_tier 的拒绝同口径）：不给可点的档位键
	if is_retired_override or bool(prod.get("retired", false)) or bool(prod.get("obsolete", false)):
		var l_off: Label = UiWidgets.make_label("已停产 · 停投", ThemeFactory.FONT_META, ThemeFactory.COL_MUTED)
		l_off.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(l_off)
		for t_node_off in tail:
			hb.add_child(t_node_off)
		return
	var cur_ad: int = clampi(int(prod.get("ad_tier", 0)), 0, MarketSim.AD_TIERS.size() - 1)
	for ti in range(3):
		var tip_s: String = ""
		if ti > 0:
			var roi_o: Dictionary = MarketSim.estimate_ad_roi(state, prod, is_agency, ti)
			var rd_o: int = int(roi_o["net_delta"])
			tip_s = "销量 +%d%% · 月费 %s · ROI 估算：预计月增毛利 %s − 月费 %s = %s%s" % [
				int(round((float((MarketSim.AD_TIERS[ti] as Dictionary).get("boost", 1.0)) - 1.0) * 100.0)),
				ThemeFactory.fmt_compact_money(int(roi_o["cost"])),
				ThemeFactory.fmt_compact_money(int(roi_o["est_gain"])),
				ThemeFactory.fmt_compact_money(int(roi_o["cost"])),
				"+" if rd_o >= 0 else "",
				ThemeFactory.fmt_compact_money(rd_o),
			]
		else:
			tip_s = "不投放广宣，仅靠自然口碑走量"
		var ti_cap: int = ti
		hb.add_child(_key(MarketSim.ad_tier_label(state, ti, true), cur_ad == ti, accent, tip_s, func() -> void: notify.call(MarketSim.set_product_ad_tier(state, pkey, ti_cap), "click"), true))
	for t_node in tail:
		hb.add_child(t_node)


static func make_own_card(
	grid: GridContainer,
	op: Dictionary,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_open_panel: Callable,
	on_upgrade_product: Callable,
	on_refresh: Callable = Callable()
) -> void:
	var oid: int = int(op["id"])
	var is_hw_op: bool = String(op.get("kind", "software")) == "hardware"
	var is_obs: bool = bool(op.get("obsolete", false))
	var wave_mo: int = int(op.get("upgrade_wave_months", 0))
	var flash_mo: int = int(op.get("flash_sale_months", 0))
	var ftrait: String = String(op.get("focus_trait", ""))
	var aw_o_val: int = int(round(float(op.get("awareness", 45.0))))
	var roi_inf: Dictionary = MarketSim.own_product_roi(op)
	var drag_o: Dictionary = OperationsSim.product_piracy_and_defect_drag(state, op)
	var ci_op: Dictionary = OperationsSim.own_product_competitiveness(state, data, op)
	var ci_tier: String = String(ci_op.get("tier", "even"))
	var padv_o: Dictionary = MarketSim.pricing_advice(op, false, 1.15 + float(ci_op.get("price_tol_bonus", 0.0)))
	var net_o: Dictionary = MarketSim.product_last_month_net(state, op, false)
	var stk_o_val: int = int(op["stock"])
	var sold_o_last: int = int(net_o["sold"])
	var is_bb: bool = bool(roi_inf["blockbuster"])
	var pcode_o: String = String(padv_o["code"])
	var comp_o: Dictionary = RivalAiSim.category_competition_info(state, int(op.get("category_id", 0)), int(op.get("weighted_score", 68)), int(op.get("sell_price", 1000)))

	# 身份绶带：一次只报最要紧的状态（断货 > 退市/老化 > 爆款）
	var lc_op: Dictionary = OperationsSim.category_lifecycle(state, data.categories_by_id.get(int(op.get("category_id", -1)), {})) if is_obs else {}
	var is_sunset: bool = String(lc_op.get("phase", "alive")) == "sunset"
	var rib: Array = ["自研产品", ThemeFactory.COL_PRIMARY, ThemeFactory.COL_BRAND_CREAM_TEXT]
	if stk_o_val <= 0:
		rib = ["断货停售", ThemeFactory.COL_RED, ThemeFactory.COL_BRAND_CREAM_TEXT]
	elif is_obs:
		rib = ["赛道已退市" if is_sunset else "技术老化", ThemeFactory.COL_RED if is_sunset else ThemeFactory.COL_AMBER, ThemeFactory.COL_BRAND_CREAM_TEXT]
	elif is_bb:
		rib = ["★ 爆款自研", ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_CREAM_TEXT]
	var cols: Dictionary = _shell(grid, ThemeFactory.COL_GOLD if is_bb else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE_RAISED, rib)
	var left: VBoxContainer = cols["left"]
	var right: VBoxContainer = cols["right"]
	var sc_o_i: int = int(op["weighted_score"])
	_stock_block(left, op, false, not is_sunset, ("★%d分" if is_bb else "%d分") % sc_o_i,
		ThemeFactory.COL_GOLD if is_bb else ThemeFactory.COL_PRIMARY,
		ThemeFactory.COL_AMBER_SOFT if is_bb else ThemeFactory.COL_GREEN_SOFT,
		ThemeFactory.COL_AMBER_HOVER if is_bb else ThemeFactory.COL_GREEN_DARK)

	# 状态徽章按优先级取 1 枚：盗版/缺陷 > 定价偏离 > 特卖 > 换机潮 > 特性
	var st_badges: Array = []
	if float(drag_o.get("piracy_pct", 0.0)) >= 0.03 or float(drag_o.get("defect_pct", 0.0)) >= 0.02:
		st_badges.append([String(drag_o["status_label"]), ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK])
	if pcode_o != "fair":
		st_badges.append([String(padv_o["tag"]), ThemeFactory.COL_RED_SOFT if pcode_o == "high" else ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_RED_DARK if pcode_o == "high" else ThemeFactory.COL_AGENCY_DARK])
	if flash_mo > 0:
		st_badges.append(["特卖 %d月" % flash_mo, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK])
	if wave_mo > 0:
		st_badges.append(["换机潮 %d月" % wave_mo, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER])
	if not ftrait.is_empty():
		st_badges.append([ftrait.split("（")[0], ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK])
	var st_lines: Array = []
	for sb in st_badges:
		st_lines.append(String(sb[0]))

	var top_rn: String = String(comp_o.get("top_rival_name", ""))
	var sh_o: int = int(comp_o["share_pct"])
	var name_tip: String = "自研编号 #%d · V%d · %s · 热度 %d · 竞争力 %d（%s）\nROI %d%%（投入 %s / 回报 %s）\n定价：%s（公允 ¥%d / 最优 ¥%d，毛利率 %d%%）\n我方市占 %d%%%s\n状态：%s" % [
		oid, int(op.get("version", 1)), "硬件" if is_hw_op else "软件", aw_o_val, int(ci_op["index"]), String(ci_op["label"]),
		int(roi_inf["roi_pct"]), ThemeFactory.fmt_compact_money(int(roi_inf["dev_cost"])), ThemeFactory.fmt_compact_money(int(roi_inf["total_return"])),
		String(padv_o["tag"]), int(padv_o["fair_price"]), int(padv_o["best_price"]), int(padv_o["margin_pct"]),
		sh_o, (" · 头号劲敌 %s" % top_rn) if not top_rn.is_empty() else "",
		"、".join(st_lines) if not st_lines.is_empty() else "常规在售",
	]
	var title_h: HBoxContainer = _title_row(right, String(op["name"]), name_tip, int(net_o["gross_profit"]), sold_o_last, "套")
	var card_k_o: String = "own:%d" % oid
	var is_exp_o: bool = bool(expanded_cards.get(card_k_o, false))
	var b_mgr_o: Button = _key("收起 ▴" if is_exp_o else "管理 ▾", is_exp_o, ThemeFactory.COL_GOLD, "展开或收起低频高级操作（渠道切换、迭代下一代、工厂排产、新品发布会、公允价与详单）", func() -> void:
		expanded_cards[card_k_o] = not is_exp_o
		if on_refresh.is_valid():
			on_refresh.call(0)
	)
	title_h.add_child(b_mgr_o)

	# 第二行：当前渠道胶囊 + 1 枚最高优先级状态徽章（默认不再平铺 3 个渠道按钮，视觉降噪）
	var cur_ch: int = clampi(int(op.get("sales_channel", 0)), 0, MarketSim.SALES_CHANNELS.size() - 1)
	var cur_ch_d: Dictionary = MarketSim.sales_channel_info(state, cur_ch)
	var meta: HBoxContainer = _row(right, 5)
	_badge(meta, "渠道·%s" % String(cur_ch_d["name"]).left(4), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB, "%s（点击右上「管理 ▾」可切换渠道）" % String(cur_ch_d["desc"]))
	if not st_badges.is_empty():
		_badge(meta, String(st_badges[0][0]), st_badges[0][1], st_badges[0][2], "、".join(st_lines))

	# 价格舱（高频主控 ①）：售价 · 本价 | -5% / 最优 / +5%
	var price_tip: String = "当前零售价 ¥%d · 单位成本 ¥%d\n公允价 ¥%d（净毛利率约 %d%%） · 最优价 ¥%d" % [
		int(op["sell_price"]), int(op["unit_cost"]), int(padv_o["fair_price"]), int(padv_o["margin_pct"]), int(padv_o["best_price"])]
	_price_bay(right, "售价 ¥%d" % int(op["sell_price"]), "成本 %s" % ThemeFactory.fmt_compact_money(int(op["unit_cost"])), price_tip, [
		_key("-5%", false, ThemeFactory.COL_GOLD, "下调 5%", func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 0.95))), "click")),
		_key("最优", false, ThemeFactory.COL_AMBER, "按当前竞争力（%s）一键设为毛利最高价 ¥%d" % [ci_tier, int(padv_o["best_price"])], func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(padv_o["best_price"])), "click")),
		_key("+5%", false, ThemeFactory.COL_GOLD, "上调 5%", func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(round(float(op["sell_price"]) * 1.05))), "click")),
	])

	# 主操作行（高频主控 ②）：补货/量产 + 限时清仓 + 老化下架
	var brow: HBoxContainer = _row(right, 5)
	var bp_o: Dictionary = MarketSim.restock_batch_profile(state)
	var own_b_q: int = int(bp_o["own_batch"])
	var out_b_q: int = int(bp_o["out_batch"])
	if is_hw_op and EstateSim.total_factory_capacity(state) > 0:
		var fac_avail_m: int = FactorySim.available_capacity(state)
		var fac_unit_m: int = int(OperationsSim.restock_unit_cost(state, op)["unit_cost"])
		var b_dir_fac: Button = _role_btn("工厂直排 +%d" % own_b_q, "positive", "用自有工厂为本品排产 %d 台" % own_b_q, func() -> void: on_notify.call(FactorySim.produce_own_hardware(state, oid, own_b_q), "cash"), true)
		if fac_avail_m < own_b_q:
			b_dir_fac.disabled = true
			b_dir_fac.tooltip_text = "本月空闲工厂产能不足（需 %d / 剩 %d 台）" % [own_b_q, fac_avail_m]
		else:
			UiWidgets.apply_affordability(b_dir_fac, state.cash, fac_unit_m * own_b_q)
		brow.add_child(b_dir_fac)
	elif is_hw_op:
		var out_ci: Dictionary = OperationsSim.restock_unit_cost(state, op)
		var out_unit: int = int(out_ci["unit_cost"])
		var out_mk_p: int = int(round((float(out_ci["mult"]) - 1.0) * 100.0))
		var b_out_fac: Button = _role_btn("代工急补 +%d" % out_b_q, "gold", "委托外部代工厂急补 %d 台（成本 +%d%%）" % [out_b_q, out_mk_p], func() -> void: on_notify.call(OperationsSim.restock_own_product(state, oid, out_b_q), "cash"), true)
		UiWidgets.apply_affordability(b_out_fac, state.cash, out_unit * out_b_q)
		brow.add_child(b_out_fac)
	else:
		var b_add: Button = _role_btn("压盘补货 +%d" % own_b_q, "positive", "压制光盘 %d 套补充现货（单价 ¥%d）" % [own_b_q, int(op.get("unit_cost", 100))], func() -> void: on_notify.call(OperationsSim.restock_own_product(state, oid, own_b_q), "cash"), true)
		UiWidgets.apply_affordability(b_add, state.cash, int(op.get("unit_cost", 100)) * own_b_q)
		brow.add_child(b_add)
	if stk_o_val >= 15 and flash_mo <= 0:
		brow.add_child(_key("限时清仓", false, ThemeFactory.COL_AMBER, "售价 75 折并开启 2 个月限时清仓特卖（去化提速 +55%，热度 +6）", func() -> void: on_notify.call(MarketSim.start_own_flash_sale(state, oid), "cash")))
	if is_obs:
		brow.add_child(UiWidgets.make_confirm_action_button("下架", "确认下架?", func() -> void: on_notify.call(OperationsSim.retire_own_product(state, oid)), "ghost_danger", 2.6, ROW_H))

	# 广宣行（高频主控 ③）
	_ad_row(right, state, op, false, "own:%d" % oid, ThemeFactory.COL_GOLD, on_notify, [])

	# 低频管理抽屉（点击右上「管理 ▾」展开：渠道切换 + 迭代/工厂/发布会/公允价/触屏详单）
	if is_exp_o:
		var dr_o: PanelContainer = PanelContainer.new()
		dr_o.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 7, 5))
		right.add_child(dr_o)
		var dv_o: VBoxContainer = VBoxContainer.new()
		dv_o.add_theme_constant_override("separation", 5)
		dr_o.add_child(dv_o)
		var ch_r: HBoxContainer = _row(dv_o, 4)
		var l_ch: Label = UiWidgets.make_label("渠道", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true)
		l_ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ch_r.add_child(l_ch)
		for ci in range(MarketSim.SALES_CHANNELS.size()):
			var ch_d: Dictionary = MarketSim.sales_channel_info(state, ci)
			var ci_cap: int = ci
			ch_r.add_child(_key(String(ch_d["name"]).left(4), cur_ch == ci, ThemeFactory.COL_BRAND_NAVY_RAISED if ci == 0 else ThemeFactory.COL_PRIMARY,
				"%s（渠道抽成 -%d%% · 销量 +%d%%）：%s" % [String(ch_d["name"]), int(round(float(ch_d["fee_rate"]) * 100.0)), int(round((float(ch_d["vol_mult"]) - 1.0) * 100.0)), String(ch_d["desc"])],
				func() -> void: on_notify.call(MarketSim.set_own_product_channel(state, oid, ci_cap), "click"), true))
		var act_r: HBoxContainer = _row(dv_o, 4)
		act_r.add_child(_key("公允价", false, ThemeFactory.COL_GREEN, "一键回调至公允价 ¥%d（净毛利率约 %d%%）" % [int(padv_o["fair_price"]), int(padv_o["margin_pct"])], func() -> void: on_notify.call(OperationsSim.set_own_product_price(state, oid, int(padv_o["fair_price"])), "click")))
		if on_upgrade_product.is_valid():
			var op_upg_cap: Dictionary = op
			act_r.add_child(_key("迭代V%d" % (int(op.get("version", 1)) + 1), false, ThemeFactory.COL_GOLD, "跳转研发中心立项下一代版本（自动继承底蕴与预填名称）", func() -> void: on_upgrade_product.call(op_upg_cap), true))
		if is_hw_op:
			var has_fac_hdr: bool = EstateSim.total_factory_capacity(state) > 0
			act_r.add_child(_key("工厂→" if has_fac_hdr else "代工→", false, ThemeFactory.COL_GREEN, "前往工厂中心排产或切换合作代工厂", func() -> void: on_open_panel.call("factory")))
		if state.turn_index - int(op.get("last_launch_promo_turn", -99)) >= 12:
			var p_ev_c: int = MarketSim.launch_event_cost(state, op)
			var b_lpr: Button = _key("发布会 %s" % ThemeFactory.fmt_compact_money(p_ev_c), false, ThemeFactory.COL_AMBER, "举办新品发布会：热度 +30、3 月热销 +16%、声望 +2，并现场收获 1 笔机构大单", func() -> void: on_notify.call(MarketSim.run_product_launch_event(state, data, oid), "unlock"), true)
			UiWidgets.apply_affordability(b_lpr, state.cash, p_ev_c)
			act_r.add_child(b_lpr)
		if ThemeFactory.touch_mode_active:
			act_r.add_child(_key("详情(i)", false, ThemeFactory.COL_AGENCY, "查看该自研产品的完整毛利、ROI 与市占详情", func() -> void: on_notify.call({"ok": true, "msg": name_tip.replace("\n", " ｜ ")}, "click")))


static func make_agency_card(
	grid: GridContainer,
	ag: Dictionary,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_refresh: Callable = Callable()
) -> void:
	var pid: int = int(ag["pid"])
	var ml: int = int(ag["months_left"])
	var base_p: Dictionary = data.catalog_by_pid.get(pid, {}) if not bool(ag.get("is_rival_agency", false)) else {"sign_fee": int(ag.get("sign_fee", 4000))}
	var is_ret_ag: bool = bool(ag.get("retired", false)) or MarketSim.is_catalog_retired(state, int((data.catalog_by_pid.get(pid, {}) as Dictionary).get("retire_month", 9999)))
	var is_excl_ag: bool = bool(ag.get("exclusive", false))
	var ag_fls_mo: int = int(ag.get("flash_sale_months", 0))
	var t_ag: Dictionary = MarketSim.agency_tier_info(ag)
	var t_lv: int = int(t_ag.get("tier", 1))
	var t_disc_p: int = int(round((float(t_ag.get("restock_disc", 0.0)) + (0.05 if is_excl_ag else 0.0)) * 100.0))
	var padv_a: Dictionary = MarketSim.pricing_advice(ag, true)
	var net_a: Dictionary = MarketSim.product_last_month_net(state, ag, true)
	var sold_a_last: int = int(net_a["sold"])
	var stk_a_val: int = int(ag["stock"])
	var comp_a: Dictionary = RivalAiSim.category_competition_info(state, int(ag.get("category_id", 0)), int(ag.get("quality", 50)) + 22, int(ag.get("sell_price", 600)))

	# 身份绶带：断货 > 已停产 > 合约临期压货 > 区域独家 > 畅销 > 稳定
	var rib: Array = ["★ 稳定代理", ThemeFactory.COL_PRIMARY, ThemeFactory.COL_BRAND_CREAM_TEXT]
	if stk_a_val <= 0:
		rib = ["断货停售", ThemeFactory.COL_RED, ThemeFactory.COL_BRAND_CREAM_TEXT]
	elif is_ret_ag:
		rib = ["已停产 · 清仓", ThemeFactory.COL_RED, ThemeFactory.COL_BRAND_CREAM_TEXT]
	elif ml <= 3:
		rib = ["▲ 合约剩%d月 · 压货" % ml, ThemeFactory.COL_RED, ThemeFactory.COL_BRAND_CREAM_TEXT]
	elif is_excl_ag:
		rib = ["★ 区域独家", ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_CREAM_TEXT]
	elif t_lv >= 3:
		rib = ["★ 畅销代理", ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_CREAM_TEXT]
	var ped_col: Color = ThemeFactory.COL_GOLD if (is_excl_ag or ml <= 3) else ThemeFactory.COL_AGENCY
	var cols: Dictionary = _shell(grid, ThemeFactory.COL_GOLD if is_excl_ag else ThemeFactory.COL_AGENCY, ThemeFactory.COL_SURFACE_RAISED, rib)
	var left: VBoxContainer = cols["left"]
	var right: VBoxContainer = cols["right"]
	_stock_block(left, ag, true, not is_ret_ag, ("断货" if stk_a_val <= 0 else "停产") if is_ret_ag else "剩%d月" % ml, ped_col,
		ThemeFactory.COL_RED_SOFT if (is_ret_ag or stk_a_val <= 0) else (ThemeFactory.COL_AMBER_SOFT if (is_excl_ag or ml <= 3) else ThemeFactory.COL_AGENCY_SOFT),
		ThemeFactory.COL_RED_DARK if (is_ret_ag or stk_a_val <= 0) else (ThemeFactory.COL_AMBER_HOVER if (is_excl_ag or ml <= 3 or t_lv >= 3) else ThemeFactory.COL_AGENCY_DARK))

	var st_badges: Array = []
	if ag_fls_mo > 0:
		st_badges.append(["促销中 %d月" % ag_fls_mo, ThemeFactory.COL_RED_SOFT, ThemeFactory.COL_RED_DARK])
	var pcode_a: String = String(padv_a["code"])
	if pcode_a != "fair":
		st_badges.append([String(padv_a["tag"]), ThemeFactory.COL_RED_SOFT if pcode_a == "high" else ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_RED_DARK if pcode_a == "high" else ThemeFactory.COL_AGENCY_DARK])
	if is_excl_ag:
		st_badges.append(["返点 -%d%%" % t_disc_p, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER])
	var st_lines: Array = []
	for sb in st_badges:
		st_lines.append(String(sb[0]))

	var top_rna: String = String(comp_a.get("top_rival_name", ""))
	var sh_a: int = int(comp_a["share_pct"])
	var name_tip: String = "代理编号 #%d · %s · 热度 %d · 约剩 %d 月\n累计出货 %d 台 · 进货返点 -%d%% · 销量信任 +%d%%\n建议零售价 ¥%d · 当前定价：%s\n我方市占 %d%%%s\n状态：%s" % [
		pid, String(t_ag["label"]), int(round(float(ag.get("awareness", 45.0)))), ml,
		int(t_ag.get("sold", 0)), t_disc_p, int(round(float(t_ag.get("sales_bonus", 0.0)) * 100.0)),
		int(padv_a["fair_price"]), String(padv_a["tag"]),
		sh_a, (" · 头号劲敌 %s" % top_rna) if not top_rna.is_empty() else "",
		"、".join(st_lines) if not st_lines.is_empty() else "常规在售",
	]
	var disp_gp_a: int = 0 if stk_a_val <= 0 else int(net_a["gross_profit"])
	var disp_sold_a: int = 0 if stk_a_val <= 0 else sold_a_last
	var title_h: HBoxContainer = _title_row(right, String(ag["name"]), name_tip, disp_gp_a, disp_sold_a, "台")
	var card_k_a: String = "ag:%d" % pid
	var is_exp_a: bool = (not is_ret_ag) and bool(expanded_cards.get(card_k_a, false))
	if not is_ret_ag:
		var b_mgr_a: Button = _key("收起 ▴" if is_exp_a else "管理 ▾", is_exp_a, ThemeFactory.COL_GOLD, "展开或收起低频高级操作（大批量进货、限时促销、签约区域独家与详单）", func() -> void:
			expanded_cards[card_k_a] = not is_exp_a
			if on_refresh.is_valid():
				on_refresh.call(0)
		)
		title_h.add_child(b_mgr_a)

	# 第二行：授权等级 + 厂商 · 约剩合约月数 + 最多 2 枚状态徽章
	var meta: HBoxContainer = _row(right, 6)
	_badge(meta, String(t_ag["label"]), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB, "累计出货 %d 台%s" % [int(t_ag.get("sold", 0)), ("，再出货 %d 台晋升高一级返点" % int(t_ag.get("next_units", 0))) if int(t_ag.get("next_units", 0)) > 0 else ""])
	var vl: Label = UiWidgets.make_label("%s · 约剩%d月" % [String(ag.get("vendor", "厂商")), ml], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vl.clip_text = true
	vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vl.tooltip_text = name_tip
	vl.mouse_filter = Control.MOUSE_FILTER_STOP
	vl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta.add_child(vl)
	var shown_badges: int = 0
	for sb in st_badges:
		if shown_badges >= 2:
			break
		_badge(meta, String(sb[0]), sb[1], sb[2], "、".join(st_lines))
		shown_badges += 1

	# 价格舱：售价 · 进价 | -5% / 公允 / +5%
	var price_tip: String = "建议零售价 ¥%d（毛利率 %d%%） · 当前定价：%s\n进货价 ¥%d" % [int(padv_a["fair_price"]), int(padv_a["margin_pct"]), String(padv_a["tag"]), int(ag["cost_price"])]
	if is_ret_ag:
		_price_bay(right, "售价 ¥%d" % int(ag["sell_price"]), "进价 %s" % ThemeFactory.fmt_compact_money(int(ag["cost_price"])), price_tip, [])
	else:
		_price_bay(right, "售价 ¥%d" % int(ag["sell_price"]), "进价 %s" % ThemeFactory.fmt_compact_money(int(ag["cost_price"])), price_tip, [
			_key("-5%", false, ThemeFactory.COL_GOLD, "下调 5%", func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, int(round(float(ag["sell_price"]) * 0.95))), "click")),
			_key("公允", false, ThemeFactory.COL_GREEN, "一键回调至公允零售价 ¥%d（毛利率 %d%%）" % [int(padv_a["fair_price"]), int(padv_a["margin_pct"])], func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, int(padv_a["fair_price"])), "click")),
			_key("+5%", false, ThemeFactory.COL_GOLD, "上调 5%", func() -> void: on_notify.call(MarketSim.set_agency_price(state, pid, int(round(float(ag["sell_price"]) * 1.05))), "click")),
		])

	# 主操作行：两档补货 + 临期续约；已停产则只剩「65折一键清仓」
	var brow: HBoxContainer = _row(right, 5)
	var cp_ag: int = int(ag["cost_price"])
	if is_ret_ag:
		var b_clr: Button = Button.new()
		b_clr.text = "已停产 · 售完自动清仓"
		b_clr.tooltip_text = "厂商已停产：自然售完当前剩余 %d 台现货后将自动移出货架并腾出代理柜位" % stk_a_val
		b_clr.disabled = true
		b_clr.clip_text = true
		b_clr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b_clr.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b_clr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_clr.add_theme_stylebox_override("disabled", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_CARD_BORDER, 7, 4))
		b_clr.add_theme_color_override("font_disabled_color", ThemeFactory.COL_TEXT_SUB)
		brow.add_child(b_clr)
		var liq_lbl: String = "移出货架腾位" if stk_a_val <= 0 else "65折一键清仓"
		var liq_tip: String = "当前已无库存，点击立即移出货架并腾出 1 个代理柜位" if stk_a_val <= 0 else "按进价 65 折一次性变现剩余 %d 台并腾出 1 个代理柜位" % stk_a_val
		brow.add_child(_role_btn(liq_lbl, "neutral" if stk_a_val <= 0 else "danger", liq_tip, func() -> void: on_notify.call(MarketSim.clearance_liquidate_agency(state, pid), "cash"), true))
	else:
		var bp_a: Dictionary = MarketSim.restock_batch_profile(state)
		var q_sm: int = int(bp_a["ag_small"])
		var perk_ag_d: float = float(EstateSim.protagonist_perk_info(state.protagonist_id).get("agency_restock_disc", 0.0))
		var tier_ag_d: float = float(t_ag.get("restock_disc", 0.0)) + (0.05 if is_excl_ag else 0.0)
		var cost_sm: int = int(round(float(cp_ag * q_sm) * 0.94 * (1.0 - perk_ag_d) * (1.0 - tier_ag_d)))
		var has_renew: bool = ml <= 4
		var renew_fee: int = MarketSim.agency_renew_fee(base_p, ag, state)
		var b50: Button = _role_btn("补货 +%d台（%d折）" % [q_sm, _eff_disc(cost_sm, cp_ag * q_sm)], "agency", "补货 %d 台实付 %s（含批量及渠道返点；大批量进货请点右上「管理 ▾」）" % [q_sm, ThemeFactory.fmt_compact_money(cost_sm)], func() -> void: on_notify.call(MarketSim.restock_agency(state, pid, q_sm), "cash"), true)
		UiWidgets.apply_affordability(b50, state.cash, cost_sm)
		brow.add_child(b50)
		if has_renew:
			var br: Button = _role_btn("续约 (%s)" % ThemeFactory.fmt_compact_money(renew_fee), "positive" if ml <= 2 else "gold", "合约仅剩 %d 个月：续约 12 个月，授权费 %s" % [ml, ThemeFactory.fmt_compact_money(renew_fee)], func() -> void: on_notify.call(MarketSim.renew_agency(state, data, pid), "cash"))
			UiWidgets.apply_affordability(br, state.cash, renew_fee)
			brow.add_child(br)
		var ag_stock_br: int = maxi(0, stk_a_val)
		var est_salv_br: int = ag_stock_br * maxi(1, int(round(float(cp_ag) * 0.65)))
		var b_liq: Button = UiWidgets.make_confirm_action_button("清仓腾位", "确认65折变现?", func() -> void: on_notify.call(MarketSim.clearance_liquidate_agency(state, pid), "cash"), "ghost_danger", 2.8, ROW_H)
		b_liq.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b_liq.tooltip_text = "库存已清空，两次点击移出货架并腾出 1 个代理柜位" if ag_stock_br <= 0 else "两步防误触：按进价 65 折变现剩余 %d 台库存（约 %s）并腾出 1 个代理柜位" % [ag_stock_br, ThemeFactory.fmt_compact_money(est_salv_br)]
		brow.add_child(b_liq)

	# 广宣行（高频主控 ③）：纯净三档广告，不再混塞促销/清仓
	_ad_row(right, state, ag, true, "ag:%d" % pid, ThemeFactory.COL_AGENCY, on_notify, [], is_ret_ag)

	# 代理卡低频管理抽屉（大批量补货 / 限时促销 / 签约区域独家 / 触屏详单）
	if is_exp_a:
		var bp_e: Dictionary = MarketSim.restock_batch_profile(state)
		var q_lg_e: int = int(bp_e["ag_large"])
		var perk_e: float = float(EstateSim.protagonist_perk_info(state.protagonist_id).get("agency_restock_disc", 0.0))
		var tier_e: float = float(t_ag.get("restock_disc", 0.0)) + (0.05 if is_excl_ag else 0.0)
		var cost_lg_e: int = int(round(float(cp_ag * q_lg_e) * 0.88 * (1.0 - perk_e) * (1.0 - tier_e)))
		var dr_a: PanelContainer = PanelContainer.new()
		dr_a.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 7, 5))
		right.add_child(dr_a)
		var act_a: HBoxContainer = HBoxContainer.new()
		act_a.add_theme_constant_override("separation", 4)
		dr_a.add_child(act_a)
		var b100: Button = _key("大批 +%d台（%d折）" % [q_lg_e, _eff_disc(cost_lg_e, cp_ag * q_lg_e)], false, ThemeFactory.COL_GOLD, "大批量补货 %d 台实付 %s（含批量及渠道返点）" % [q_lg_e, ThemeFactory.fmt_compact_money(cost_lg_e)], func() -> void: on_notify.call(MarketSim.restock_agency(state, pid, q_lg_e), "cash"), true)
		UiWidgets.apply_affordability(b100, state.cash, cost_lg_e)
		act_a.add_child(b100)
		if stk_a_val >= 15 and ag_fls_mo <= 0:
			act_a.add_child(_key("限时促销", false, ThemeFactory.COL_RED, "售价 78 折开启 2 个月冲量促销（去化提速 +45%，热度 +5）", func() -> void: on_notify.call(MarketSim.start_agency_flash_sale(state, pid), "cash")))
		if not is_excl_ag and t_lv >= 2:
			var ex_cost: int = MarketSim.agency_exclusive_cost(state, ag)
			var b_excl: Button = _key("签独家 %s" % ThemeFactory.fmt_compact_money(ex_cost), false, ThemeFactory.COL_AMBER, "核心/区域总代专属特权：进货返点再减 -5%、销量 +16%、免疫友商低价压制、大单派发翻倍", func() -> void: on_notify.call(MarketSim.upgrade_agency_exclusive(state, pid), "unlock"), true)
			UiWidgets.apply_affordability(b_excl, state.cash, ex_cost)
			act_a.add_child(b_excl)
		if ThemeFactory.touch_mode_active:
			act_a.add_child(_key("详情(i)", false, ThemeFactory.COL_AGENCY, "查看该代理产品的毛利、进货返点与市占详情", func() -> void: on_notify.call({"ok": true, "msg": name_tip.replace("\n", " ｜ ")}, "click")))


# 实付 ÷ 原价得到的真实折扣（含批量、主角与等级返点），用于补货键上的「N折」
static func _eff_disc(paid: int, list_cost: int) -> int:
	return clampi(int(round(float(paid) / float(maxi(1, list_cost)) * 100.0)), 50, 100)
