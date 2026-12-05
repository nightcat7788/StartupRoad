class_name V2Panels
extends RefCounted


# 实时单股 24 个月深海蓝彭博/沪深科创终端走势图（含持仓均价金虚线与时间轴）
class StockSparkChart extends Control:
	var stock: Dictionary = {}
	var _bg_box: StyleBoxFlat = null

	func _init() -> void:
		_bg_box = ThemeFactory.make_box(Color("#0F1A2E"), ThemeFactory.COL_HUD_GOLD_BORDER, 12, 1, 0, 0)
		custom_minimum_size = Vector2(0, 194)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func set_stock(s: Dictionary) -> void:
		stock = s
		queue_redraw()

	func _draw() -> void:
		var font: Font = ThemeFactory.get_cjk_font()
		var bold_f: Font = ThemeFactory.get_bold_font()
		draw_style_box(_bg_box, Rect2(Vector2.ZERO, size))
		if stock.is_empty():
			return
		var hist: Array = stock.get("history", [])
		if hist.size() < 2:
			return
		var cur_p: float = float(stock.get("price", 0.0))
		var prev_p: float = float(stock.get("prev_price", cur_p))
		var held_n: int = int(stock.get("held_shares", 0))
		var avg_cost: float = float(stock.get("avg_cost", 0.0))
		var is_up: bool = cur_p >= prev_p
		# 中国股市惯例：红涨绿跌（深底高对比霓虹柔色）
		var line_col: Color = Color("#F87171") if is_up else Color("#34D399")

		var pad_l: float = 56.0
		var pad_r: float = 16.0
		var pad_t: float = 34.0
		var pad_b: float = 24.0
		var pw: float = maxf(80.0, size.x - pad_l - pad_r)
		var ph: float = maxf(50.0, size.y - pad_t - pad_b)

		var lo: float = float(hist[0])
		var hi: float = float(hist[0])
		for v in hist:
			lo = minf(lo, float(v))
			hi = maxf(hi, float(v))
		if held_n > 0 and avg_cost > 0.0:
			lo = minf(lo, avg_cost)
			hi = maxf(hi, avg_cost)
		var span: float = maxf(2.0, (hi - lo) * 1.28)
		var base_lo: float = maxf(0.0, lo - span * 0.14)

		for g in range(4):
			var f: float = float(g) / 3.0
			var gy: float = pad_t + ph * (1.0 - f)
			draw_line(Vector2(pad_l, gy), Vector2(pad_l + pw, gy), Color(1.0, 1.0, 1.0, 0.09), 1.0)
			draw_string(font, Vector2(8, gy + 4), "¥%.1f" % (base_lo + span * f), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#94A3B8"))

		# 持仓均价鎏金虚线
		if held_n > 0 and avg_cost > 0.0:
			var ay: float = pad_t + ph * (1.0 - clampf((avg_cost - base_lo) / span, 0.0, 1.0))
			draw_dashed_line(Vector2(pad_l, ay), Vector2(pad_l + pw, ay), ThemeFactory.COL_GOLD_LIGHT, 1.4, 5.0)
			draw_string(bold_f, Vector2(pad_l + 4, ay - 4), "均价 ¥%.2f" % avg_cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_GOLD_LIGHT)

		var pts: PackedVector2Array = PackedVector2Array()
		var n: int = hist.size()
		for i in range(n):
			var px: float = pad_l + pw * (float(i) / float(maxi(1, n - 1)))
			var py: float = pad_t + ph * (1.0 - clampf((float(hist[i]) - base_lo) / span, 0.0, 1.0))
			pts.append(Vector2(px, py))

		var bot_y: float = pad_t + ph
		var area_c: Color = Color(line_col.r, line_col.g, line_col.b, 0.18)
		for si in range(pts.size() - 1):
			var p0: Vector2 = pts[si]
			var p1: Vector2 = pts[si + 1]
			if absf(p1.x - p0.x) < 0.5:
				continue
			if (bot_y - p0.y) > 0.5 or (bot_y - p1.y) > 0.5:
				draw_colored_polygon(PackedVector2Array([p0, p1, Vector2(p1.x, bot_y), Vector2(p0.x, bot_y)]), area_c)
		draw_polyline(pts, line_col, 2.5, true)
		var last_pt: Vector2 = pts[pts.size() - 1]
		draw_circle(last_pt, 5.0, Color(line_col.r, line_col.g, line_col.b, 0.35))
		draw_circle(last_pt, 3.6, line_col)
		draw_circle(last_pt, 1.6, Color.WHITE)

		# X 轴时间刻度
		var months_back: int = maxi(1, n - 1)
		draw_string(font, Vector2(pad_l, size.y - 7), "−%d月" % months_back, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#64748B"))
		if months_back >= 4:
			var mid_s: String = "−%d月" % (months_back / 2)
			draw_string(font, Vector2(pad_l + pw * 0.5 - 14.0, size.y - 7), mid_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#64748B"))
		draw_string(bold_f, Vector2(pad_l + pw - 22.0, size.y - 7), "本月", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#CBD5E1"))

		# 顶部行情抬头
		var pct: float = ((cur_p - prev_p) / maxf(0.01, prev_p)) * 100.0
		var sign_p: String = "+" if pct >= 0.0 else "−"
		draw_string(bold_f, Vector2(12, 21), "%s  %s" % [String(stock["name"]), String(stock["code"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#F8FAFC"))
		var price_s: String = "¥%.2f  %s%.1f%%" % [cur_p, sign_p, absf(pct)]
		var pr_w: float = bold_f.get_string_size(price_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(bold_f, Vector2(size.x - pr_w - 14.0, 21), price_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, line_col)


# ==============================================================================
# 1. 科创股市、银行信贷与公司 IPO 资本终端
# ==============================================================================
static func render_stocks(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	selected_stock_id: int,
	on_select: Callable,
	on_action: Callable
) -> void:
	if state.stocks.is_empty():
		StockSim.init_stocks(state, data)

	# 1990年12月 沪深证券交易所鸣锣开市前：仅开放中关村银行信贷中心 + 历史开市预告（绝不穿越！）
	if not StockSim.is_market_open(state):
		var bk_row: HBoxContainer = HBoxContainer.new()
		bk_row.add_theme_constant_override("separation", 10)
		box.add_child(bk_row)
		bk_row.add_child(UiWidgets.make_kpi_tile("公司可用现金", ThemeFactory.fmt_money(state.cash), ThemeFactory.COL_GREEN_DARK))
		bk_row.add_child(UiWidgets.make_kpi_tile("当前银行/高利负债", ThemeFactory.fmt_money(state.debt), ThemeFactory.COL_RED_DARK if state.debt > 0 else ThemeFactory.COL_MUTED))
		bk_row.add_child(UiWidgets.make_kpi_tile("银行最高可贷额度", ThemeFactory.fmt_compact_money(StockSim.max_bank_credit(state, data)), ThemeFactory.COL_TEAL))
		bk_row.add_child(UiWidgets.make_kpi_tile("证券交易所状态", "筹建中 (1990-12开市)", ThemeFactory.COL_AMBER_HOVER))

		var loan_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE)
		box.add_child(loan_card)
		var lv: VBoxContainer = VBoxContainer.new()
		lv.add_theme_constant_override("separation", 8)
		loan_card.add_child(lv)
		lv.add_child(UiWidgets.make_label("中关村海淀科技信用社 · 创业发展贷款（月息 0.65%）", 15, ThemeFactory.COL_TEXT, true))
		lv.add_child(UiWidgets.make_label("1980 年代资本市场尚未开放，创业公司扩张写字楼、研发新品与清偿高利贷主要依托海淀科技信贷。", 12, ThemeFactory.COL_MUTED))
		var lb_row: HBoxContainer = HBoxContainer.new()
		lb_row.add_theme_constant_override("separation", 10)
		lv.add_child(lb_row)
		for amt in [50000, 100000, 200000]:
			var bl: Button = Button.new()
			bl.text = "申请科技贷 +%s" % ThemeFactory.fmt_compact_money(amt)
			ThemeFactory.style_accent_button(bl, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
			var av: int = amt
			bl.pressed.connect(func() -> void: on_action.call(StockSim.take_bank_loan(state, data, av), "cash"))
			lb_row.add_child(bl)
		if state.debt > 0:
			var b_rep1: Button = Button.new()
			b_rep1.text = "偿还 ¥5万 债务"
			ThemeFactory.style_ghost_button(b_rep1, ThemeFactory.COL_GREEN_DARK)
			b_rep1.pressed.connect(func() -> void: on_action.call(TurnEngine.repay_debt(state, 50000), "cash"))
			lb_row.add_child(b_rep1)
			var b_rep_all: Button = Button.new()
			b_rep_all.text = "结清全部债务"
			ThemeFactory.style_ghost_button(b_rep_all, ThemeFactory.COL_PRIMARY)
			b_rep_all.pressed.connect(func() -> void: on_action.call(TurnEngine.repay_debt(state, state.debt), "fanfare"))
			lb_row.add_child(b_rep_all)

		var pre_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		box.add_child(pre_card)
		var pv: VBoxContainer = VBoxContainer.new()
		pv.add_theme_constant_override("separation", 5)
		pre_card.add_child(pv)
		pv.add_child(UiWidgets.make_label("历史预告 · 中国证券交易所筹建中（预计 1990年12月 鸣锣开市）", 14, ThemeFactory.COL_AMBER_HOVER, true))
		var pd: Label = UiWidgets.make_label("• 1990年12月：上海/深圳证券交易所正式开业，本面板升级为【科创股市】，首批 6 只中关村科技股率先挂牌！\n• 1992年04月：南巡春风与股份制改造浪潮开启，正式开放【企业敲钟 IPO 上市】通道！\n• 1992—2020年：更多电脑、网络、移动与 AI 算力新股将随时代风口陆续 IPO 登陆主板。", 12, ThemeFactory.COL_TEXT_SUB)
		pd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pv.add_child(pd)
		return

	var listed: Array = StockSim.listed_stocks(state)
	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	var pval: int = state.stock_portfolio_value()
	var upnl: int = StockSim.portfolio_unrealized_pnl(state)
	krow.add_child(UiWidgets.make_kpi_tile("持仓总市值", ThemeFactory.fmt_money(pval), ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("持仓浮动盈亏", "%s%s" % ["+" if upnl >= 0 else "", ThemeFactory.fmt_money(upnl)], ThemeFactory.COL_RED_DARK if upnl >= 0 else ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("累计股市收益", "%s%s" % ["+" if state.stock_realized_profit >= 0 else "", ThemeFactory.fmt_money(state.stock_realized_profit)], ThemeFactory.COL_AMBER_HOVER))
	krow.add_child(UiWidgets.make_kpi_tile("中关村银行可贷额度", ThemeFactory.fmt_compact_money(StockSim.max_bank_credit(state, data)), ThemeFactory.COL_TEAL))

	# IPO 敲钟上市 + 银行科技贷横条
	var ipo_req: Dictionary = StockSim.ipo_requirements(state, data)
	var ipo_open: bool = bool(ipo_req.get("open", false))
	var cap_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if bool(ipo_req["eligible"]) or state.ipo_completed else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_AMBER_SOFT if state.ipo_completed else ThemeFactory.COL_SURFACE)
	box.add_child(cap_card)
	var chb: HBoxContainer = HBoxContainer.new()
	chb.add_theme_constant_override("separation", 8)
	cap_card.add_child(chb)

	if state.ipo_completed:
		var ilbl: Label = UiWidgets.make_label("★ 公司已成功 IPO 挂牌（ZGC8888），估值 %s" % ThemeFactory.fmt_compact_money(state.ipo_valuation), 13, ThemeFactory.COL_AMBER_HOVER, true)
		ilbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chb.add_child(ilbl)
	elif ipo_open:
		chb.add_child(UiWidgets.make_label("IPO 门槛：", 12, ThemeFactory.COL_TEXT, true))
		for req_it in [
			{"t": "净资产≥¥300万", "ok": bool(ipo_req["ok_nw"])},
			{"t": "声望≥60", "ok": bool(ipo_req["ok_rep"])},
			{"t": "自研≥2款", "ok": bool(ipo_req["ok_prod"])},
		]:
			var rok: bool = bool(req_it["ok"])
			chb.add_child(UiWidgets.make_badge(("✓ " if rok else "○ ") + String(req_it["t"]), ThemeFactory.COL_GREEN_SOFT if rok else ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_GREEN_DARK if rok else ThemeFactory.COL_MUTED))
		var sp_ipo: Control = Control.new()
		sp_ipo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chb.add_child(sp_ipo)
	else:
		var ilbl2: Label = UiWidgets.make_label("企业 IPO 上市通道将于 1992年04月 南巡股份制改造浪潮后正式开放", 12, ThemeFactory.COL_TEXT_SUB, true)
		ilbl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chb.add_child(ilbl2)

	if not state.ipo_completed and ipo_open:
		var b_ipo: Button = Button.new()
		b_ipo.text = "敲钟 IPO 上市"
		b_ipo.disabled = not bool(ipo_req["eligible"])
		ThemeFactory.style_accent_button(b_ipo, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		b_ipo.pressed.connect(func() -> void: on_action.call(StockSim.execute_ipo(state, data), "fanfare"))
		chb.add_child(b_ipo)

	var b_loan: Button = Button.new()
	b_loan.text = "科技贷 +¥10万"
	ThemeFactory.style_ghost_button(b_loan, ThemeFactory.COL_TEAL)
	b_loan.pressed.connect(func() -> void: on_action.call(StockSim.take_bank_loan(state, data, 100000), "cash"))
	chb.add_child(b_loan)

	# 主体双栏：左可滚动全量挂牌行情列表（支持全部 20+ 只个股含本公司 IPO） + 右 走势图与交易下单
	var split: HBoxContainer = HBoxContainer.new()
	split.add_theme_constant_override("separation", 14)
	box.add_child(split)

	var left_scroll: ScrollContainer = ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.custom_minimum_size = Vector2(0, 344)
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(left_scroll)

	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 6)
	left_scroll.add_child(left_v)

	var sel_stock: Dictionary = StockSim.get_stock(state, selected_stock_id)
	if sel_stock.is_empty() or not StockSim.is_stock_listed(state, sel_stock):
		sel_stock = listed[0] if not listed.is_empty() else state.stocks[0]
		selected_stock_id = int(sel_stock["id"])

	for i in range(listed.size()):
		var s: Dictionary = listed[i]
		var sid: int = int(s["id"])
		var cur_p: float = float(s["price"])
		var prev_p: float = float(s["prev_price"])
		var pct: float = ((cur_p - prev_p) / maxf(0.01, prev_p)) * 100.0
		var is_up_row: bool = pct >= 0.0
		var held: int = int(s.get("held_shares", 0))
		var is_sel: bool = (sid == selected_stock_id)
		var cat: Dictionary = data.categories_by_id.get(int(s.get("category_id", 0)), {})
		var short_c: String = String(cat.get("name", "科技")).split("/")[0].split("(")[0]

		var row_p: PanelContainer = PanelContainer.new()
		row_p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var rbg: Color = Color("#111E36") if is_sel else ThemeFactory.COL_SURFACE
		var rbd: Color = ThemeFactory.COL_GOLD if is_sel else ThemeFactory.COL_CARD_BORDER
		row_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(rbg, rbd, 10, 1, 11, 7, 3 if is_sel else 1))
		row_p.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				on_select.call(sid)
		)
		left_v.add_child(row_p)

		var rh: HBoxContainer = HBoxContainer.new()
		rh.add_theme_constant_override("separation", 8)
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_p.add_child(rh)

		var code_l: Label = UiWidgets.make_label(String(s["code"]), 11, ThemeFactory.COL_GOLD_LIGHT if is_sel else ThemeFactory.COL_MUTED, true)
		code_l.custom_minimum_size = Vector2(62, 0)
		code_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(code_l)

		var nm_l: Label = UiWidgets.make_label(String(s["name"]), 13, Color.WHITE if is_sel else ThemeFactory.COL_TEXT, true)
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(nm_l)

		var cat_b: PanelContainer = UiWidgets.make_badge(short_c, Color(1, 1, 1, 0.12) if is_sel else ThemeFactory.COL_SURFACE_SOFT, Color("#CBD5E1") if is_sel else ThemeFactory.COL_MUTED)
		cat_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(cat_b)

		if held > 0:
			var hb_tag: PanelContainer = UiWidgets.make_badge("持%d股" % held, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER)
			hb_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(hb_tag)

		var pr_l: Label = UiWidgets.make_label("¥%.2f" % cur_p, 13, Color.WHITE if is_sel else ThemeFactory.COL_TEXT, true)
		pr_l.custom_minimum_size = Vector2(62, 0)
		pr_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pr_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(pr_l)

		var pct_s: String = "%s%.1f%%" % ["+" if is_up_row else "−", absf(pct)]
		var pct_bg: Color = Color("#DC2626") if is_up_row else Color("#059669")
		var pct_badge: PanelContainer = UiWidgets.make_badge(pct_s, pct_bg, Color.WHITE)
		pct_badge.custom_minimum_size = Vector2(58, 0)
		pct_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(pct_badge)

	var nxt_unlisted: Dictionary = StockSim.next_unlisted_stock(state)
	if not nxt_unlisted.is_empty():
		left_v.add_child(UiWidgets.make_label("已挂牌 %d / %d 股 · 下批新股 IPO：%d年%02d月【%s】等" % [
			listed.size(), state.stocks.size(), int(nxt_unlisted.get("list_year", 1992)), int(nxt_unlisted.get("list_month", 5)), String(nxt_unlisted.get("name", ""))
		], 11, ThemeFactory.COL_MUTED))

	# 右侧交易终端
	var right_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE)
	right_card.custom_minimum_size = Vector2(430, 0)
	right_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	split.add_child(right_card)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right_card.add_child(rv)

	var spark: StockSparkChart = StockSparkChart.new()
	spark.set_stock(sel_stock)
	rv.add_child(spark)

	var held_n: int = int(sel_stock.get("held_shares", 0))
	var avg_c: float = float(sel_stock.get("avg_cost", 0.0))
	var cur_val: int = int(round(float(held_n) * float(sel_stock.get("price", 0.0))))
	var hk: HBoxContainer = HBoxContainer.new()
	hk.add_theme_constant_override("separation", 8)
	rv.add_child(hk)
	hk.add_child(UiWidgets.make_kpi_tile("当前持仓", "%d 股" % held_n, ThemeFactory.COL_TEXT))
	hk.add_child(UiWidgets.make_kpi_tile("持仓均价", "¥%.2f" % avg_c if held_n > 0 else "—", ThemeFactory.COL_MUTED))
	hk.add_child(UiWidgets.make_kpi_tile("持仓市值", ThemeFactory.fmt_compact_money(cur_val), ThemeFactory.COL_PRIMARY))

	var sel_id_cap: int = int(sel_stock["id"])
	var buy_row: HBoxContainer = HBoxContainer.new()
	buy_row.add_theme_constant_override("separation", 8)
	rv.add_child(buy_row)
	for qty in [100, 500, 2000]:
		var bb: Button = Button.new()
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.text = "买入 %d 股" % qty
		ThemeFactory.style_accent_button(bb, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED)
		var qv: int = qty
		bb.pressed.connect(func() -> void: on_action.call(StockSim.buy_stock(state, sel_id_cap, qv), "cash"))
		buy_row.add_child(bb)

	var sell_row: HBoxContainer = HBoxContainer.new()
	sell_row.add_theme_constant_override("separation", 8)
	rv.add_child(sell_row)
	var b_s1: Button = Button.new()
	b_s1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_s1.text = "卖出 100 股"
	b_s1.disabled = held_n < 100
	ThemeFactory.style_accent_button(b_s1, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
	b_s1.pressed.connect(func() -> void: on_action.call(StockSim.sell_stock(state, sel_id_cap, 100), "cash"))
	sell_row.add_child(b_s1)

	var b_shalf: Button = Button.new()
	b_shalf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_shalf.text = "卖出半仓"
	b_shalf.disabled = held_n <= 0
	ThemeFactory.style_accent_button(b_shalf, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
	b_shalf.pressed.connect(func() -> void: on_action.call(StockSim.sell_stock(state, sel_id_cap, maxi(1, held_n / 2)), "cash"))
	sell_row.add_child(b_shalf)

	var b_sall: Button = Button.new()
	b_sall.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sall.text = "全部清仓"
	b_sall.disabled = held_n <= 0
	ThemeFactory.style_ghost_button(b_sall, ThemeFactory.COL_GREEN_DARK)
	b_sall.pressed.connect(func() -> void: on_action.call(StockSim.sell_stock(state, sel_id_cap, held_n), "cash"))
	sell_row.add_child(b_sall)


# ==============================================================================
# 2. 商业间谍 (SPY) 与法律诉讼 (LAW) 商战中心
# ==============================================================================
static func render_rivalry(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_action: Callable,
	on_visit_rival: Callable = Callable(),
	rivalry_tab: int = 0,
	on_tab: Callable = Callable()
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 3571 + state.spy_ops_done * 97 + state.lawsuits_won * 53

	var law_open: bool = ProgressionSim.is_unlocked(state, "espionage_law")
	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("法务防火墙", ("已开启 (防窃密)" if state.legal_shield_active else "未开启") if law_open else "1987年03月解锁", ThemeFactory.COL_GREEN_DARK if state.legal_shield_active else ThemeFactory.COL_MUTED))
	krow.add_child(UiWidgets.make_kpi_tile("待处理诉讼", "%d 起案件" % state.active_lawsuits.size(), ThemeFactory.COL_RED_DARK if not state.active_lawsuits.is_empty() else ThemeFactory.COL_TEXT))
	krow.add_child(UiWidgets.make_kpi_tile("累计情报行动", "%d 次" % state.spy_ops_done, ThemeFactory.COL_PURPLE))
	var active_rv_cnt: int = RivalAiSim.active_rivals(state).size()
	krow.add_child(UiWidgets.make_kpi_tile("当前活跃友商", "%d 家" % active_rv_cnt, ThemeFactory.COL_AMBER_HOVER))

	# 顶部双页签分流胶囊：彻底杜绝 768p 下底部外交栏被腰斩截断！
	var tab_bar: PanelContainer = PanelContainer.new()
	tab_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_BORDER_LIGHT, 20, 1, 6, 4))
	box.add_child(tab_bar)
	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 6)
	tab_bar.add_child(thb)
	for td in [
		{"idx": 0, "lbl": "商业情报与商战 (SPY)"},
		{"idx": 1, "lbl": "友商掌门外交与法务 (%d家 · %d案)" % [active_rv_cnt, state.active_lawsuits.size()]},
	]:
		var tb: Button = Button.new()
		tb.text = String(td["lbl"])
		var tidx: int = int(td["idx"])
		ThemeFactory.style_pill_tab(tb, rivalry_tab == tidx, Color("#B45309"))
		tb.pressed.connect(func() -> void:
			if on_tab.is_valid():
				on_tab.call(tidx)
		)
		thb.add_child(tb)

	if rivalry_tab == 0:
		if law_open:
			var sh_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if state.legal_shield_active else ThemeFactory.COL_BORDER, ThemeFactory.COL_GREEN_SOFT if state.legal_shield_active else ThemeFactory.COL_SURFACE)
			box.add_child(sh_card)
			var shb: HBoxContainer = HBoxContainer.new()
			shb.add_theme_constant_override("separation", 12)
			sh_card.add_child(shb)
			var shl: Label = UiWidgets.make_label("企业反间谍与知识产权防火墙（月费 ¥8,000）：拦截敌对窃密反获赔偿、诉讼胜率 +22%", 13, ThemeFactory.COL_TEXT, true)
			shl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			shb.add_child(shl)
			var b_sh: Button = Button.new()
			b_sh.text = "关闭防火墙" if state.legal_shield_active else "开启防火墙"
			if state.legal_shield_active:
				ThemeFactory.style_ghost_button(b_sh, ThemeFactory.COL_RED_DARK)
			else:
				ThemeFactory.style_accent_button(b_sh, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			b_sh.pressed.connect(func() -> void: on_action.call(RivalrySim.toggle_legal_shield(state), "click"))
			shb.add_child(b_sh)
		else:
			var pre_law: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
			box.add_child(pre_law)
			var pl_lbl: Label = UiWidgets.make_label("1987年03月【中关村版权暗战】预告：当前处于良性竞合期，仅开放市场刺探与掌门外交；1987年03月起将解锁法务防火墙、技术逆向渗透与海淀法院侵权诉讼！", 12, ThemeFactory.COL_TEXT_SUB, true)
			pl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pre_law.add_child(pl_lbl)

		box.add_child(UiWidgets.make_section_header("商业情报与商战行动（SPY）", "善用市场刺探掌握风口；1987年版权暗战开启后可启用技术逆向与猎头渗透"))
		var ops_row: HBoxContainer = HBoxContainer.new()
		ops_row.add_theme_constant_override("separation", 12)
		box.add_child(ops_row)

		var spy_defs: Array = [
			{"id": "market_intel", "title": "市场景气刺探", "cost": "¥8,000", "risk": "合法 · 零风险", "desc": "探明下季热门科技赛道，同步拉升相关板块与己方 3 个月渠道销量 +14%。", "btn": "执行市场刺探", "col": ThemeFactory.COL_PRIMARY},
		]
		if law_open:
			spy_defs.append({"id": "tech_espionage", "title": "技术逆向情报", "cost": "¥24,000", "risk": "中风险 · 进度+28%", "desc": "为主力在研项目注入架构参考，进度立刻 +28%（低概率暴露引发声望与诉讼风险）。", "btn": "执行技术刺探", "col": ThemeFactory.COL_PURPLE})
			spy_defs.append({"id": "poach_infiltrate", "title": "友商高管渗透", "cost": "¥16,000", "risk": "低风险 · 挖角5折", "desc": "私下接洽友商核心高管，将其在人才市场的挖角签约费直接打 5 折并免声望门槛！", "btn": "执行猎头渗透", "col": ThemeFactory.COL_AMBER_HOVER})
		for sd in spy_defs:
			var sc: PanelContainer = UiWidgets.make_card(sd["col"], ThemeFactory.COL_SURFACE)
			sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ops_row.add_child(sc)
			var sv: VBoxContainer = VBoxContainer.new()
			sv.add_theme_constant_override("separation", 8)
			sc.add_child(sv)
			var th: HBoxContainer = HBoxContainer.new()
			sv.add_child(th)
			var tl: Label = UiWidgets.make_label(String(sd["title"]), 15, ThemeFactory.COL_TEXT, true)
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			th.add_child(tl)
			th.add_child(UiWidgets.make_badge(String(sd["cost"]), ThemeFactory.COL_SURFACE_SOFT, sd["col"]))
			var r_badge: PanelContainer = UiWidgets.make_badge(String(sd["risk"]), (sd["col"] as Color).lightened(0.86), sd["col"])
			r_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			sv.add_child(r_badge)
			var dl: Label = UiWidgets.make_label(String(sd["desc"]), 12, ThemeFactory.COL_MUTED)
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sv.add_child(dl)
			var sb: Button = Button.new()
			sb.text = String(sd["btn"])
			sb.custom_minimum_size = Vector2(0, 36)
			ThemeFactory.style_accent_button(sb, sd["col"], (sd["col"] as Color).lightened(0.1))
			var op_id: String = String(sd["id"])
			sb.pressed.connect(func() -> void: on_action.call(RivalrySim.run_spy_operation(state, data, op_id, rng), "alert"))
			sv.add_child(sb)

		# 机密情报简报栏（深底精致密报风格）
		box.add_child(UiWidgets.make_section_header("机密情报简报", "近期情报行动回传与竞争动向摘要"))
		if state.intel_reports.is_empty():
			var emp_i: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
			box.add_child(emp_i)
			emp_i.add_child(UiWidgets.make_label("暂无回传密报。点击上方「执行市场刺探」即可获知下季领涨赛道并激活 3 个月全渠道销量增益。", 12, ThemeFactory.COL_MUTED))
		else:
			for i in range(mini(4, state.intel_reports.size())):
				var rep: Dictionary = state.intel_reports[i]
				var rc: PanelContainer = PanelContainer.new()
				rc.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#111E36"), ThemeFactory.COL_HUD_GOLD_BORDER, 10, 1, 14, 9, 4))
				box.add_child(rc)
				var rh_i: HBoxContainer = HBoxContainer.new()
				rh_i.add_theme_constant_override("separation", 10)
				rc.add_child(rh_i)
				rh_i.add_child(UiWidgets.make_badge(String(rep["kind"]), Color(0.85, 0.61, 0.17, 0.25), ThemeFactory.COL_GOLD_LIGHT))
				var rl_i: Label = UiWidgets.make_label(String(rep["text"]), 12, Color("#F1F5F9"))
				rl_i.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				rl_i.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				rh_i.add_child(rl_i)
		return

	# 页签 2：海淀法院诉讼（LAW）+ 活跃友商掌门外交
	if law_open:
		box.add_child(UiWidgets.make_section_header("海淀法院 · 知识产权与商战诉讼（LAW）", "高分自研产品若遭友商山寨可起诉索赔；若收到传票请在期限内应诉"))
		if state.active_lawsuits.is_empty():
			var lc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
			box.add_child(lc)
			lc.add_child(UiWidgets.make_label("当前无待决法律纠纷。研发出 72 分以上爆款产品后，如遇友商盗版侵权可在此发起维权索赔。", 12, ThemeFactory.COL_MUTED))
		else:
			for lw in state.active_lawsuits:
				var lwid: int = int(lw["id"])
				var is_pl: bool = String(lw["kind"]) == "plaintiff"
				var lc2: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if is_pl else ThemeFactory.COL_RED, ThemeFactory.COL_AMBER_SOFT if is_pl else ThemeFactory.COL_RED_SOFT)
				box.add_child(lc2)
				var lhb: HBoxContainer = HBoxContainer.new()
				lhb.add_theme_constant_override("separation", 10)
				lc2.add_child(lhb)
				var lvb: VBoxContainer = VBoxContainer.new()
				lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lhb.add_child(lvb)
				lvb.add_child(UiWidgets.make_label("%s · 对手：%s · 标的 %s（剩 %d 月）" % ["维权起诉" if is_pl else "应诉抗辩", String(lw["opponent"]), ThemeFactory.fmt_money(int(lw["claim_amount"])), int(lw["months_left"])], 14, ThemeFactory.COL_TEXT, true))
				lvb.add_child(UiWidgets.make_label("案由：%s" % String(lw["reason"]), 12, ThemeFactory.COL_TEXT_SUB))

				var b_lit: Button = Button.new()
				b_lit.text = "金牌律师开庭 (¥1.2万)"
				ThemeFactory.style_accent_button(b_lit, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
				b_lit.pressed.connect(func() -> void: on_action.call(RivalrySim.resolve_lawsuit(state, lwid, "litigate", rng), "fanfare"))
				lhb.add_child(b_lit)

				var b_set: Button = Button.new()
				b_set.text = "庭外和解"
				ThemeFactory.style_ghost_button(b_set, ThemeFactory.COL_AMBER_HOVER)
				b_set.pressed.connect(func() -> void: on_action.call(RivalrySim.resolve_lawsuit(state, lwid, "settle", rng), "cash"))
				lhb.add_child(b_set)

	var top_dip: Array = RivalAiSim.active_rivals(state)
	box.add_child(UiWidgets.make_section_header("中关村头部友商掌门外交（当前活跃 %d 家）" % top_dip.size(), "举办茶话会结盟可打通渠道联促与合法专利授权，避免敌对偷袭"))
	var dip_grid: GridContainer = GridContainer.new()
	dip_grid.columns = 2
	dip_grid.add_theme_constant_override("h_separation", 10)
	dip_grid.add_theme_constant_override("v_separation", 8)
	box.add_child(dip_grid)
	top_dip.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("cash", 0)) > int(b.get("cash", 0)))
	for ri in range(mini(8, top_dip.size())):
		var rv: Dictionary = top_dip[ri]
		var rvid: int = int(rv.get("id", -1))
		var rel: int = int(rv.get("relation", 0))
		var rel_lbl: String = RivalrySim.relation_label(rel)
		var rel_col: Color = ThemeFactory.COL_GREEN_DARK if rel >= 15 else (ThemeFactory.COL_RED_DARK if rel <= -10 else ThemeFactory.COL_MUTED)
		var dc: PanelContainer = UiWidgets.make_card(rel_col, ThemeFactory.COL_SURFACE)
		dc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dip_grid.add_child(dc)
		var dh: HBoxContainer = HBoxContainer.new()
		dh.add_theme_constant_override("separation", 8)
		dc.add_child(dh)
		var dv: VBoxContainer = VBoxContainer.new()
		dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dv.add_theme_constant_override("separation", 2)
		dh.add_child(dv)
		var nt: HBoxContainer = HBoxContainer.new()
		nt.add_theme_constant_override("separation", 6)
		dv.add_child(nt)
		nt.add_child(UiWidgets.make_label(String(rv.get("name", "")), 13, ThemeFactory.COL_TEXT, true))
		nt.add_child(UiWidgets.make_badge(String(rv.get("style", "稳健型")), ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB))
		var rsign_u: String = "+" if rel > 0 else ("−" if rel < 0 else "")
		dv.add_child(UiWidgets.make_label("现金 %s · 关系 %s%d（%s）" % [ThemeFactory.fmt_compact_money(int(rv.get("cash", 0))), rsign_u, absi(rel), rel_lbl], 11, rel_col, true))
		var b_bf: Button = Button.new()
		b_bf.text = "登门谈判 →"
		ThemeFactory.style_accent_button(b_bf, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
		b_bf.pressed.connect(func() -> void:
			if on_visit_rival.is_valid():
				on_visit_rival.call(rvid)
			else:
				on_action.call(RivalrySim.befriend_rival(state, rvid), "fanfare")
		)
		dh.add_child(b_bf)


# ==============================================================================
# 3. 时代大事件战略抉择弹窗
# ==============================================================================
static func render_era_event(box: VBoxContainer, state: GameState, on_choose: Callable) -> void:
	var ev: Dictionary = state.pending_era_event
	if ev.is_empty():
		return
	var ev_year: int = int(ev.get("year", state.year))
	var b_tex: Texture2D = ThemeFactory.get_era_banner_tex(ev_year)
	if b_tex != null:
		var art_frame: PanelContainer = PanelContainer.new()
		art_frame.custom_minimum_size = Vector2(0, 112)
		art_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		art_frame.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#0F172A"), ThemeFactory.COL_AMBER, 14, 2, 0, 0, 6))
		box.add_child(art_frame)
		var tr: TextureRect = TextureRect.new()
		tr.texture = b_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		art_frame.add_child(tr)

	var banner: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
	box.add_child(banner)
	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 5)
	banner.add_child(bv)
	var era_badge: PanelContainer = UiWidgets.make_badge("%d年%02d月 · 中关村时代号外" % [int(ev.get("year", state.year)), int(ev.get("month", state.month))], ThemeFactory.COL_AMBER, Color.WHITE)
	era_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bv.add_child(era_badge)
	bv.add_child(UiWidgets.make_label(String(ev.get("title", "")), 19, ThemeFactory.COL_TEXT, true))
	var dl: Label = UiWidgets.make_label(String(ev.get("desc", "")), 13, ThemeFactory.COL_TEXT_SUB)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(dl)

	box.add_child(UiWidgets.make_label("请选择贵公司的时代应对战略：", 13, ThemeFactory.COL_TEXT, true))
	var choices: Array = ev.get("choices", [])
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var raw_lbl: String = String(ch.get("label", "确定")).replace("-¥", "−¥").replace("- ", "−")
		var accent_c: Color = ThemeFactory.COL_PRIMARY if i == 0 else ThemeFactory.COL_GREEN_DARK
		var main_title: String = raw_lbl
		var effect_chips: Array = []
		var lp: int = raw_lbl.find("（")
		var rp: int = raw_lbl.rfind("）")
		if lp < 0:
			lp = raw_lbl.find("(")
			rp = raw_lbl.rfind(")")
		if lp > 0 and rp > lp:
			main_title = raw_lbl.left(lp).strip_edges()
			var inner_s: String = raw_lbl.substr(lp + 1, rp - lp - 1)
			# 严禁按英文逗号分割（会拆断 ¥6,000 千分位！），仅按中文逗号/顿号/中点/分号分割
			for tok in inner_s.replace("，", "·").replace("、", "·").replace("；", "·").replace(", ", "·").split("·"):
				var ts: String = tok.strip_edges()
				if not ts.is_empty():
					effect_chips.append(ts)

		var dec_card: PanelContainer = UiWidgets.make_card(accent_c, ThemeFactory.COL_SURFACE)
		box.add_child(dec_card)
		var dh: HBoxContainer = HBoxContainer.new()
		dh.add_theme_constant_override("separation", 12)
		dec_card.add_child(dh)

		var dv: VBoxContainer = VBoxContainer.new()
		dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dv.add_theme_constant_override("separation", 5)
		dh.add_child(dv)
		dv.add_child(UiWidgets.make_label(main_title, 14, ThemeFactory.COL_TEXT, true))
		if not effect_chips.is_empty():
			var chip_h: HFlowContainer = HFlowContainer.new()
			chip_h.add_theme_constant_override("h_separation", 6)
			chip_h.add_theme_constant_override("v_separation", 4)
			dv.add_child(chip_h)
			for cs in effect_chips:
				var c_str: String = String(cs)
				var is_cost: bool = c_str.contains("−") or c_str.contains("-")
				var bg_c: Color = ThemeFactory.COL_RED_SOFT if is_cost else (ThemeFactory.COL_AMBER_SOFT if c_str.contains("声望") else ThemeFactory.COL_PRIMARY_SOFT)
				var fg_c: Color = ThemeFactory.COL_RED_DARK if is_cost else (ThemeFactory.COL_AMBER_HOVER if c_str.contains("声望") else ThemeFactory.COL_PRIMARY)
				chip_h.add_child(UiWidgets.make_badge(c_str, bg_c, fg_c))

		var aff_era: Dictionary = ProgressionSim.era_choice_affordability(state, choices, i)
		var can_pick: bool = bool(aff_era.get("allowed", true))
		var em_debt: int = int(aff_era.get("emergency_debt", 0))
		if not can_pick:
			dv.add_child(UiWidgets.make_label("⚠ " + String(aff_era.get("reason", "现金不足")), 11, ThemeFactory.COL_RED_DARK, true))
		elif em_debt > 0:
			dv.add_child(UiWidgets.make_label("当前现金 %s（不足部分自动转过桥贷 %s，避免破产）" % [ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.fmt_compact_money(em_debt)], 11, ThemeFactory.COL_AMBER_HOVER, true))

		var cb: Button = Button.new()
		cb.text = "现金不足" if not can_pick else "拍板执行 →"
		cb.disabled = not can_pick
		cb.custom_minimum_size = Vector2(124, 38)
		cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ThemeFactory.style_accent_button(cb, accent_c, accent_c.lightened(0.1), Color.WHITE, 10)
		if can_pick:
			UiWidgets.attach_button_juice(cb)
		var ci: int = i
		cb.pressed.connect(func() -> void: on_choose.call(ci))
		dh.add_child(cb)


# ==============================================================================
# 4. 3 槽位读/存档管理 + 功成身退入口
# ==============================================================================
static func render_saves(box: VBoxContainer, state: GameState, on_save_slot: Callable, on_load_slot: Callable, on_retire: Callable) -> void:
	box.add_child(UiWidgets.make_section_header("多槽位本地存档与自动备份", "支持自动年度存档 + 3 个独立手动存档槽，均安全保存于本地 JSON"))

	# 顶部自动存档专属卡（slot=0 -> user://zgc_v2_autosave.json）
	var auto_meta: Dictionary = GameState.slot_meta(GameState.AUTOSAVE_PATH)
	var auto_ok: bool = bool(auto_meta.get("exists", false))
	var auto_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD if auto_ok else ThemeFactory.COL_BORDER, ThemeFactory.COL_AMBER_SOFT if auto_ok else ThemeFactory.COL_SURFACE_ALT)
	box.add_child(auto_c)
	var ahb: HBoxContainer = HBoxContainer.new()
	ahb.add_theme_constant_override("separation", 12)
	auto_c.add_child(ahb)
	var av: VBoxContainer = VBoxContainer.new()
	av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ahb.add_child(av)
	av.add_child(UiWidgets.make_label("自动存档 · %s" % (String(auto_meta.get("company_name", "年度自动备份")) if auto_ok else "尚无自动存档"), 15, ThemeFactory.COL_TEXT, true))
	var asub: String = "%s  ·  现金 %s%s（每年 1 月自动刷新）" % [String(auto_meta.get("date", "")), ThemeFactory.fmt_money(int(auto_meta.get("cash", 0))), "  ·  已IPO" if bool(auto_meta.get("ipo", false)) else ""] if auto_ok else "开启自动存档后，推进至每年 1 月将自动备份防丢档"
	av.add_child(UiWidgets.make_label(asub, 12, ThemeFactory.COL_MUTED))
	var b_auto: Button = Button.new()
	b_auto.text = "载入自动存档"
	b_auto.disabled = not auto_ok
	ThemeFactory.style_accent_button(b_auto, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
	b_auto.pressed.connect(func() -> void: on_load_slot.call(0))
	ahb.add_child(b_auto)

	for slot in range(1, 4):
		var path: String = "user://zgc_v2_slot%d.json" % slot
		var meta: Dictionary = GameState.slot_meta(path)
		var exists: bool = bool(meta.get("exists", false))
		var sc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if exists else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
		box.add_child(sc)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		sc.add_child(hb)

		var info_v: VBoxContainer = VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info_v)
		info_v.add_child(UiWidgets.make_label("存档槽 %d · %s" % [slot, String(meta.get("company_name", "空槽位")) if exists else "空槽位"], 15, ThemeFactory.COL_TEXT, true))
		var sub_s: String = "%s  ·  现金 %s%s" % [String(meta.get("date", "")), ThemeFactory.fmt_money(int(meta.get("cash", 0))), "  ·  已IPO上市" if bool(meta.get("ipo", false)) else ""] if exists else "尚无存档记录"
		info_v.add_child(UiWidgets.make_label(sub_s, 12, ThemeFactory.COL_MUTED))

		var s_idx: int = slot
		var b_sv: Button = Button.new()
		b_sv.text = "保存到此槽"
		ThemeFactory.style_accent_button(b_sv, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		b_sv.pressed.connect(func() -> void: on_save_slot.call(s_idx))
		hb.add_child(b_sv)

		var b_ld: Button = Button.new()
		b_ld.text = "载入存档"
		b_ld.disabled = not exists
		ThemeFactory.style_ghost_button(b_ld, ThemeFactory.COL_GREEN_DARK)
		b_ld.pressed.connect(func() -> void: on_load_slot.call(s_idx))
		hb.add_child(b_ld)

	var end_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
	box.add_child(end_card)
	var ehb: HBoxContainer = HBoxContainer.new()
	end_card.add_child(ehb)
	var el: Label = UiWidgets.make_label("随时可提前功成身退，查看【中关村名人堂】完整经营评分与历史地位评语。", 13, ThemeFactory.COL_TEXT, true)
	el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ehb.add_child(el)
	var b_ret: Button = Button.new()
	b_ret.text = "查看终局名人堂评价"
	ThemeFactory.style_accent_button(b_ret, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
	b_ret.pressed.connect(on_retire)
	ehb.add_child(b_ret)


# ==============================================================================
# 4b. 商业级系统设置面板（全屏/窗口、BGM/SFX 独立音量滑块、自动存档与安全退出）
# ==============================================================================
static func render_settings(
	box: VBoxContainer,
	audio: AudioSynth,
	in_game: bool,
	on_sync_hud: Callable,
	on_replay_intro: Callable,
	on_return_title: Callable,
	on_quit_app: Callable,
	on_open_hof: Callable = Callable(),
	on_open_credits: Callable = Callable()
) -> void:
	box.add_child(UiWidgets.make_section_header("系统设置与本地偏好", "所有显示、音频与自动存档偏好实时持久化至本地配置文件，重启自动生效"))

	var disp_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE)
	box.add_child(disp_card)
	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	disp_card.add_child(dv)
	dv.add_child(UiWidgets.make_label("显示与防丢档", 15, ThemeFactory.COL_TEXT, true))

	var row_fs: HBoxContainer = HBoxContainer.new()
	row_fs.add_theme_constant_override("separation", 12)
	dv.add_child(row_fs)
	var l_fs: Label = UiWidgets.make_label("窗口显示模式（支持 1080p / 2K / 4K 实时自适应缩放）", 13, ThemeFactory.COL_TEXT_SUB)
	l_fs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_fs.add_child(l_fs)
	var is_fs: bool = audio != null and audio.fullscreen_enabled
	var b_fs: Button = Button.new()
	b_fs.text = "当前：全屏模式（切换窗口）" if is_fs else "当前：窗口模式（切换全屏）"
	b_fs.custom_minimum_size = Vector2(210, 34)
	ThemeFactory.style_accent_button(b_fs, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
	b_fs.pressed.connect(func() -> void:
		if audio != null:
			audio.set_fullscreen(not audio.fullscreen_enabled)
		on_sync_hud.call()
	)
	row_fs.add_child(b_fs)

	var row_as: HBoxContainer = HBoxContainer.new()
	row_as.add_theme_constant_override("separation", 12)
	dv.add_child(row_as)
	var l_as: Label = UiWidgets.make_label("年度自动存档（每年 1 月自动备份至【自动存档】防意外丢档）", 13, ThemeFactory.COL_TEXT_SUB)
	l_as.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_as.add_child(l_as)
	var is_as: bool = audio == null or audio.auto_save_enabled
	var b_as: Button = Button.new()
	b_as.text = "自动存档：已开启" if is_as else "自动存档：已关闭"
	b_as.custom_minimum_size = Vector2(160, 34)
	if is_as:
		ThemeFactory.style_accent_button(b_as, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
	else:
		ThemeFactory.style_ghost_button(b_as, ThemeFactory.COL_MUTED)
	b_as.pressed.connect(func() -> void:
		if audio != null:
			audio.set_auto_save(not audio.auto_save_enabled)
		on_sync_hud.call()
	)
	row_as.add_child(b_as)

	var aud_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE)
	box.add_child(aud_card)
	var av: VBoxContainer = VBoxContainer.new()
	av.add_theme_constant_override("separation", 10)
	aud_card.add_child(av)
	av.add_child(UiWidgets.make_label("音频与独立音量控制", 15, ThemeFactory.COL_TEXT, true))

	# BGM 开关与音量滑块
	var r_bgm: HBoxContainer = HBoxContainer.new()
	r_bgm.add_theme_constant_override("separation", 10)
	av.add_child(r_bgm)
	var bm_lbl: Label = UiWidgets.make_label("背景音乐（BGM）", 13, ThemeFactory.COL_TEXT_SUB, true)
	bm_lbl.custom_minimum_size = Vector2(126, 0)
	r_bgm.add_child(bm_lbl)
	var b_bm: Button = Button.new()
	var bm_off: bool = audio != null and audio.bgm_muted
	b_bm.text = "已静音" if bm_off else "开启中"
	b_bm.custom_minimum_size = Vector2(88, 32)
	if bm_off:
		ThemeFactory.style_ghost_button(b_bm, ThemeFactory.COL_RED_DARK)
	else:
		ThemeFactory.style_accent_button(b_bm, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
	b_bm.pressed.connect(func() -> void:
		if audio != null:
			audio.toggle_bgm()
		on_sync_hud.call()
	)
	r_bgm.add_child(b_bm)
	var s_bgm: HSlider = HSlider.new()
	s_bgm.min_value = 0.0
	s_bgm.max_value = 100.0
	s_bgm.step = 5.0
	s_bgm.value = round((audio.bgm_volume if audio != null else 0.8) * 100.0)
	s_bgm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_bgm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r_bgm.add_child(s_bgm)
	var v_bgm: Label = UiWidgets.make_label("%d%%" % int(s_bgm.value), 12, ThemeFactory.COL_TEXT, true)
	v_bgm.custom_minimum_size = Vector2(44, 0)
	v_bgm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r_bgm.add_child(v_bgm)
	s_bgm.value_changed.connect(func(val: float) -> void:
		v_bgm.text = "%d%%" % int(val)
		if audio != null:
			audio.set_bgm_volume(val / 100.0)
	)

	# SFX 开关与音量滑块
	var r_sfx: HBoxContainer = HBoxContainer.new()
	r_sfx.add_theme_constant_override("separation", 10)
	av.add_child(r_sfx)
	var sx_lbl: Label = UiWidgets.make_label("交互音效（SFX）", 13, ThemeFactory.COL_TEXT_SUB, true)
	sx_lbl.custom_minimum_size = Vector2(126, 0)
	r_sfx.add_child(sx_lbl)
	var b_sx: Button = Button.new()
	var sx_off: bool = audio != null and audio.sfx_muted
	b_sx.text = "已静音" if sx_off else "开启中"
	b_sx.custom_minimum_size = Vector2(88, 32)
	if sx_off:
		ThemeFactory.style_ghost_button(b_sx, ThemeFactory.COL_RED_DARK)
	else:
		ThemeFactory.style_accent_button(b_sx, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
	b_sx.pressed.connect(func() -> void:
		if audio != null:
			audio.toggle_sfx()
		on_sync_hud.call()
	)
	r_sfx.add_child(b_sx)
	var s_sfx: HSlider = HSlider.new()
	s_sfx.min_value = 0.0
	s_sfx.max_value = 100.0
	s_sfx.step = 5.0
	s_sfx.value = round((audio.sfx_volume if audio != null else 0.85) * 100.0)
	s_sfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_sfx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r_sfx.add_child(s_sfx)
	var v_sfx: Label = UiWidgets.make_label("%d%%" % int(s_sfx.value), 12, ThemeFactory.COL_TEXT, true)
	v_sfx.custom_minimum_size = Vector2(44, 0)
	v_sfx.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r_sfx.add_child(v_sfx)
	s_sfx.value_changed.connect(func(val: float) -> void:
		v_sfx.text = "%d%%" % int(val)
		if audio != null:
			audio.set_sfx_volume(val / 100.0)
			audio.play_sfx("click")
	)

	# 快捷系统操作
	var act_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
	box.add_child(act_card)
	var act_h: HBoxContainer = HBoxContainer.new()
	act_h.add_theme_constant_override("separation", 10)
	act_card.add_child(act_h)
	var b_intro2: Button = Button.new()
	b_intro2.text = "重播开场历史画卷"
	b_intro2.custom_minimum_size = Vector2(142, 38)
	ThemeFactory.style_ghost_button(b_intro2, ThemeFactory.COL_GOLD_DARK)
	b_intro2.pressed.connect(on_replay_intro)
	act_h.add_child(b_intro2)
	if on_open_hof.is_valid():
		var b_hof2: Button = Button.new()
		b_hof2.text = "创业名人堂"
		b_hof2.custom_minimum_size = Vector2(106, 38)
		ThemeFactory.style_ghost_button(b_hof2, ThemeFactory.COL_GOLD_DARK)
		b_hof2.pressed.connect(on_open_hof)
		act_h.add_child(b_hof2)
	if on_open_credits.is_valid():
		var b_cred2: Button = Button.new()
		b_cred2.text = "关于致谢"
		b_cred2.custom_minimum_size = Vector2(92, 38)
		ThemeFactory.style_ghost_button(b_cred2, ThemeFactory.COL_PRIMARY)
		b_cred2.pressed.connect(on_open_credits)
		act_h.add_child(b_cred2)
	if in_game:
		var b_title: Button = Button.new()
		b_title.text = "返回标题界面"
		b_title.custom_minimum_size = Vector2(124, 38)
		ThemeFactory.style_ghost_button(b_title, ThemeFactory.COL_PRIMARY)
		b_title.pressed.connect(on_return_title)
		act_h.add_child(b_title)
	var sp_q: Control = Control.new()
	sp_q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_h.add_child(sp_q)
	var b_quit: Button = Button.new()
	b_quit.text = "退出游戏到桌面"
	b_quit.custom_minimum_size = Vector2(138, 38)
	ThemeFactory.style_accent_button(b_quit, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED)
	b_quit.pressed.connect(on_quit_app)
	act_h.add_child(b_quit)


# ==============================================================================
# 5. 中关村名人堂终局评价殿堂
# ==============================================================================
static func render_ending(box: VBoxContainer, state: GameState, data: DataLoader, on_restart: Callable, on_continue: Callable) -> void:
	var ev: Dictionary = ProgressionSim.evaluate_final_score(state, data)
	var sky_tex: Texture2D = ThemeFactory.get_title_key_art_tex()
	if sky_tex != null:
		var sky_card: PanelContainer = PanelContainer.new()
		sky_card.custom_minimum_size = Vector2(0, 76)
		sky_card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		sky_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#0F172A"), ThemeFactory.COL_AMBER, 14, 2, 0, 0, 5))
		box.add_child(sky_card)
		var str_r: TextureRect = TextureRect.new()
		str_r.texture = sky_tex
		str_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		str_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		str_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		sky_card.add_child(str_r)

	var hero: PanelContainer = PanelContainer.new()
	hero.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER, 14, 1, 14, 10, 4))
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 16)
	hero.add_child(hh)

	var gbox: PanelContainer = PanelContainer.new()
	gbox.custom_minimum_size = Vector2(86, 86)
	gbox.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_HOVER, Color.WHITE, 18, 3, 0, 0, 6))
	hh.add_child(gbox)
	var gl: Label = UiWidgets.make_label(String(ev["grade"]), 36, Color.WHITE, true)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gbox.add_child(gl)

	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 4)
	hh.add_child(tv)
	tv.add_child(UiWidgets.make_label("%s · %s" % [state.company_name, String(ev["rank_title"])], 20, ThemeFactory.COL_TEXT, true))
	tv.add_child(UiWidgets.make_label("经营历程：%s（共 %d 年） · 综合得分 %d / 100" % [state.date_string(), int(ev["years_played"]), int(ev["score"])], 12, ThemeFactory.COL_AMBER_HOVER, true))
	var cl: Label = UiWidgets.make_label(String(ev["comment"]), 12, ThemeFactory.COL_TEXT_SUB)
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(cl)

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("峰值净资产", ThemeFactory.fmt_compact_money(int(ev["peak_net_worth"])), ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("累计总营收", ThemeFactory.fmt_compact_money(int(ev["total_revenue"])), ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("自研上市产品", "%d 款" % int(ev["own_products"]), ThemeFactory.COL_PURPLE))
	krow.add_child(UiWidgets.make_kpi_tile("成就里程碑", "%d / %d" % [int(ev["milestones_done"]), int(ev["milestones_total"])], ThemeFactory.COL_AMBER_HOVER))

	# 成就勋章一览（紧凑行距确保底部按钮 100% 露出无需滚动）
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 5)
	box.add_child(grid)
	for ms in data.milestones:
		var mid: String = String(ms["id"])
		var done: bool = state.achieved_milestones.has(mid)
		var mc: PanelContainer = PanelContainer.new()
		mc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if done else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN if done else ThemeFactory.COL_BORDER, 10, 1, 10, 5, 1))
		mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(mc)
		var mh: HBoxContainer = HBoxContainer.new()
		mc.add_child(mh)
		var ml: Label = UiWidgets.make_label("%s — %s" % [String(ms["title"]), String(ms["desc"])], 12, ThemeFactory.COL_TEXT if done else ThemeFactory.COL_MUTED, done)
		ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mh.add_child(ml)
		mh.add_child(UiWidgets.make_badge(String(state.achieved_milestones.get(mid, "未达成")) if done else "未达成", ThemeFactory.COL_GREEN if done else ThemeFactory.COL_SURFACE_SOFT, Color.WHITE if done else ThemeFactory.COL_MUTED))

	var brow: HBoxContainer = HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	box.add_child(brow)
	if not state.bankrupt and not state.completed_43_years:
		var bc: Button = Button.new()
		bc.text = "返回中关村继续经营"
		bc.custom_minimum_size = Vector2(180, 42)
		ThemeFactory.style_ghost_button(bc, ThemeFactory.COL_PRIMARY)
		bc.pressed.connect(on_continue)
		brow.add_child(bc)
	var br: Button = Button.new()
	br.text = "开启新一局中关村传奇"
	br.custom_minimum_size = Vector2(200, 42)
	ThemeFactory.style_accent_button(br, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
	br.pressed.connect(on_restart)
	brow.add_child(br)


# ==============================================================================
# 6. 《中关村商报》复古现代月刊（致敬 1996 DOS NEWSPAPE 商业资讯中心）
# ==============================================================================
static func render_newspaper(
	box: VBoxContainer,
	state: GameState,
	_data: DataLoader,
	issue_idx: int,
	on_select_issue: Callable
) -> void:
	if state.newspapers.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(empty_c)
		empty_c.add_child(UiWidgets.make_label("暂无已发行报刊，推进首个经营月度后《中关村商报》将自动发刊！", 13, ThemeFactory.COL_MUTED))
		return

	var safe_idx: int = clampi(issue_idx, 0, state.newspapers.size() - 1)
	var ed: Dictionary = state.newspapers[safe_idx]

	# 1984 复古活版铅印新闻纸报头壳（暖黄报纸底 #FBF7EC + 锐利 2px 铅印方角 + 双墨线 + 朱红报印）
	var mast_card: PanelContainer = PanelContainer.new()
	var msb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_INK, 2, 1, 18, 12, 2)
	msb.border_width_top = 4
	msb.border_width_bottom = 2
	mast_card.add_theme_stylebox_override("panel", msb)
	box.add_child(mast_card)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 5)
	mast_card.add_child(mv)

	var mtop: HBoxContainer = HBoxContainer.new()
	mtop.add_theme_constant_override("separation", 10)
	mv.add_child(mtop)

	# 复古朱红报章方印
	var issue_seal: PanelContainer = PanelContainer.new()
	issue_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	issue_seal.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CRIMSON, Color("#FDE68A"), 2, 1, 9, 3))
	issue_seal.add_child(UiWidgets.make_label("第 %03d 期" % int(ed.get("issue_no", 1)), 11, Color("#FFF8EB"), true))
	mtop.add_child(issue_seal)
	var mtitle: Label = UiWidgets.make_label("中 关 村 商 报  ·  ZHONGGUANCUN GAZETTE", 21, ThemeFactory.COL_NEWSPRINT_INK, true)
	mtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mtop.add_child(mtitle)

	var b_prev: Button = Button.new()
	b_prev.text = "◀ 往期"
	b_prev.disabled = safe_idx >= state.newspapers.size() - 1
	ThemeFactory.style_ghost_button(b_prev, ThemeFactory.COL_NEWSPRINT_INK, 4)
	b_prev.pressed.connect(func() -> void: on_select_issue.call(safe_idx + 1))
	mtop.add_child(b_prev)

	var b_next: Button = Button.new()
	b_next.text = "较新 ▶"
	b_next.disabled = safe_idx <= 0
	ThemeFactory.style_ghost_button(b_next, ThemeFactory.COL_NEWSPRINT_CRIMSON, 4)
	b_next.pressed.connect(func() -> void: on_select_issue.call(safe_idx - 1))
	mtop.add_child(b_next)

	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 16)
	mv.add_child(meta_row)
	meta_row.add_child(UiWidgets.make_label("出版日期：%s" % String(ed.get("date", state.date_string())), 12, Color("#443C36"), true))
	meta_row.add_child(UiWidgets.make_label("时代专栏：%s" % String(ed.get("era", state.era_label())), 12, Color("#635950")))
	var sp_m: Control = Control.new()
	sp_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(sp_m)
	meta_row.add_child(UiWidgets.make_label("在售友商竞品 %d 款 · 友商据点 %d 处" % [int(ed.get("rival_prod_count", state.rival_products.size())), int(ed.get("rival_site_count", state.rival_sites.size()))], 12, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))

	# 经典铅印双黑墨栏线（上粗 2px + 2px 留白 + 下细 1px）
	var d_rule: VBoxContainer = VBoxContainer.new()
	d_rule.add_theme_constant_override("separation", 2)
	mv.add_child(d_rule)
	var ink_rule1: ColorRect = ColorRect.new()
	ink_rule1.color = ThemeFactory.COL_NEWSPRINT_INK
	ink_rule1.custom_minimum_size = Vector2(0, 2)
	d_rule.add_child(ink_rule1)
	var ink_rule2: ColorRect = ColorRect.new()
	ink_rule2.color = Color("#5C5248")
	ink_rule2.custom_minimum_size = Vector2(0, 1)
	d_rule.add_child(ink_rule2)

	# 头版头条图文区
	var lead_h: HBoxContainer = HBoxContainer.new()
	lead_h.add_theme_constant_override("separation", 14)
	mv.add_child(lead_h)

	var lead_v: VBoxContainer = VBoxContainer.new()
	lead_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lead_v.add_theme_constant_override("separation", 5)
	lead_h.add_child(lead_v)
	var h_lbl: Label = UiWidgets.make_label(String(ed.get("headline", "中关村商报快讯")), 20, ThemeFactory.COL_NEWSPRINT_CRIMSON, true)
	h_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lead_v.add_child(h_lbl)
	var l_lbl: Label = UiWidgets.make_label(String(ed.get("lead_story", "")), 13, Color("#332D29"))
	l_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lead_v.add_child(l_lbl)

	var ed_year: int = int(ed.get("year", int(String(ed.get("date", "1984")).left(4))))
	var era_tex: Texture2D = ThemeFactory.get_era_banner_tex(ed_year)
	if era_tex != null:
		var pic_wrap: PanelContainer = PanelContainer.new()
		pic_wrap.custom_minimum_size = Vector2(196, 72)
		pic_wrap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		pic_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#E8DFCE"), ThemeFactory.COL_NEWSPRINT_INK, 4, 1, 0, 0))
		lead_h.add_child(pic_wrap)
		var ptr: TextureRect = TextureRect.new()
		ptr.texture = era_tex
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic_wrap.add_child(ptr)

	# 中栏双列：左【本月热销与市占风云榜】 + 右【科创股市龙虎榜 & 友商势力】（纯粹新闻纸与墨黑栏线）
	var mid_h: HBoxContainer = HBoxContainer.new()
	mid_h.add_theme_constant_override("separation", 12)
	box.add_child(mid_h)

	var act_rvs: Array = RivalAiSim.active_rivals(state)
	var left_card: PanelContainer = PanelContainer.new()
	var lsb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 14, 11, 1)
	lsb.border_width_top = 3
	lsb.border_color = ThemeFactory.COL_NEWSPRINT_INK
	left_card.add_theme_stylebox_override("panel", lsb)
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_h.add_child(left_card)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	left_card.add_child(lv)
	lv.add_child(UiWidgets.make_label("本月热销与市占风云榜（玩家 vs %d 家活跃劲敌）" % act_rvs.size(), 13, ThemeFactory.COL_NEWSPRINT_INK, true))

	var mboard: Array = ed.get("market_board", [])
	for i in range(mboard.size()):
		var item: Dictionary = mboard[i]
		var is_pl: bool = bool(item.get("is_player", false))
		var row_c: PanelContainer = PanelContainer.new()
		row_c.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#E9F5EE") if is_pl else ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 9, 4))
		lv.add_child(row_c)
		var rh: HBoxContainer = HBoxContainer.new()
		rh.add_theme_constant_override("separation", 8)
		row_c.add_child(rh)
		rh.add_child(UiWidgets.make_badge("#%d" % (i + 1), ThemeFactory.COL_NEWSPRINT_CRIMSON if i == 0 else Color("#E5DAC5"), Color("#FFF8EB") if i == 0 else ThemeFactory.COL_NEWSPRINT_INK))
		var nl: Label = UiWidgets.make_label("%s（%s）" % [String(item.get("name", "")), String(item.get("company", ""))], 12, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_INK, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(nl)
		var share_str: String = " · 市占%d%%" % int(item.get("share_pct", 0)) if is_pl and int(item.get("share_pct", 0)) > 0 else ""
		rh.add_child(UiWidgets.make_label("%d台 · ¥%d%s" % [int(item.get("sales", 0)), int(item.get("price", 0)), share_str], 11, Color("#443C36"), is_pl))

	var right_card: PanelContainer = PanelContainer.new()
	var rsb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 14, 11, 1)
	rsb.border_width_top = 3
	rsb.border_color = ThemeFactory.COL_NEWSPRINT_CRIMSON
	right_card.add_theme_stylebox_override("panel", rsb)
	right_card.custom_minimum_size = Vector2(370, 0)
	mid_h.add_child(right_card)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	right_card.add_child(rv)

	var sboard: Array = ed.get("stock_board", [])
	if sboard.is_empty():
		rv.add_child(UiWidgets.make_label("当季海淀热门赛道风向标（%d 年高景气品类）" % ed_year, 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		var issue_turn: int = maxi(0, (ed_year - 1984) * 12)
		var era_prods: Array = []
		for ap_raw in _data.catalog_products:
			var rm_i: int = int(ap_raw.get("release_month", 0))
			var ret_i: int = int(ap_raw.get("retire_month", 999))
			if rm_i <= issue_turn + 11 and ret_i >= issue_turn:
				era_prods.append(ap_raw)
		era_prods.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (int(a.get("retail_price", 0)) - int(a.get("cost_price", 0))) > (int(b.get("retail_price", 0)) - int(b.get("cost_price", 0)))
		)
		var seen_cats: Dictionary = {}
		var shown_cnt: int = 0
		for ap in era_prods:
			var cid_n: int = int(ap.get("category_id", 0))
			if seen_cats.has(cid_n):
				continue
			seen_cats[cid_n] = true
			var c_info: Dictionary = _data.categories_by_id.get(cid_n, {})
			var c_nm: String = String(c_info.get("name", "电子科技")).split("/")[0].split("(")[0]
			var mg_u: int = maxi(0, int(ap.get("retail_price", 0)) - int(ap.get("cost_price", 0)))
			var th_row: PanelContainer = PanelContainer.new()
			th_row.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 8, 4))
			rv.add_child(th_row)
			var th_hb: HBoxContainer = HBoxContainer.new()
			th_hb.add_theme_constant_override("separation", 6)
			th_row.add_child(th_hb)
			th_hb.add_child(UiWidgets.make_badge("领涨" if shown_cnt == 0 else "热销", ThemeFactory.COL_NEWSPRINT_CRIMSON if shown_cnt == 0 else Color("#8B5A2B"), Color("#FFF8EB")))
			var tnl: Label = UiWidgets.make_label("%s · %s" % [c_nm, String(ap.get("name", ""))], 11, ThemeFactory.COL_NEWSPRINT_INK, true)
			tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			th_hb.add_child(tnl)
			th_hb.add_child(UiWidgets.make_label("毛利+%s" % ThemeFactory.fmt_compact_money(mg_u), 11, ThemeFactory.COL_GREEN_DARK, true))
			shown_cnt += 1
			if shown_cnt >= 2:
				break
		var sp_lbl: Label = UiWidgets.make_label("注：沪深交易所筹建中，1990年12月 开市后此栏将切换为【科创股市龙虎榜】。", 10, Color("#635950"))
		sp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rv.add_child(sp_lbl)
	else:
		rv.add_child(UiWidgets.make_label("科创股市龙虎榜（领涨 / 领跌）", 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		for sb in sboard:
			var chg: float = float(sb.get("change_pct", 0.0))
			var up: bool = chg >= 0.0
			var sh: HBoxContainer = HBoxContainer.new()
			rv.add_child(sh)
			var sn: Label = UiWidgets.make_label("%s %s" % [String(sb.get("code", "")), String(sb.get("name", ""))], 12, ThemeFactory.COL_NEWSPRINT_INK, true)
			sn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sh.add_child(sn)
			sh.add_child(UiWidgets.make_label("¥%.2f" % float(sb.get("price", 0.0)), 12, Color("#443C36")))
			sh.add_child(UiWidgets.make_badge("%s%.1f%%" % ["+" if up else "", chg], ThemeFactory.COL_RED_SOFT if up else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_RED_DARK if up else ThemeFactory.COL_GREEN_DARK))

	var mid_rule: ColorRect = ColorRect.new()
	mid_rule.color = ThemeFactory.COL_NEWSPRINT_RULE
	mid_rule.custom_minimum_size = Vector2(0, 1)
	rv.add_child(mid_rule)
	rv.add_child(UiWidgets.make_label("中关村活跃友商实力三甲（现金榜）", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	var top_rvs: Array = act_rvs.duplicate()
	top_rvs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("cash", 0)) > int(b.get("cash", 0)))
	for ri in range(mini(3, top_rvs.size())):
		var trv: Dictionary = top_rvs[ri]
		var rvh: HBoxContainer = HBoxContainer.new()
		rv.add_child(rvh)
		var rvl: Label = UiWidgets.make_label("%d. %s" % [ri + 1, String(trv.get("name", ""))], 12, ThemeFactory.COL_NEWSPRINT_INK, true)
		rvl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvh.add_child(rvl)
		rvh.add_child(UiWidgets.make_label("现金 %s · 声望 %d" % [ThemeFactory.fmt_compact_money(int(trv.get("cash", 0))), int(trv.get("reputation", 25))], 11, Color("#5C5248")))

	# 底栏双列：锐利 2px 铅印黑墨上边线报刊栏
	var bot_h: HBoxContainer = HBoxContainer.new()
	bot_h.add_theme_constant_override("separation", 12)
	box.add_child(bot_h)

	var rn_card: PanelContainer = PanelContainer.new()
	var rnsb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 14, 10, 1)
	rnsb.border_width_top = 3
	rnsb.border_color = ThemeFactory.COL_NEWSPRINT_INK
	rn_card.add_theme_stylebox_override("panel", rnsb)
	rn_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_h.add_child(rn_card)
	var rnv: VBoxContainer = VBoxContainer.new()
	rnv.add_theme_constant_override("separation", 4)
	rn_card.add_child(rnv)
	rnv.add_child(UiWidgets.make_label("中关村同业新品与地标情报", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	for line in ed.get("rival_news", []):
		var rl: Label = UiWidgets.make_label("• " + String(line), 12, Color("#3B332D"))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rnv.add_child(rl)

	var cw_card: PanelContainer = PanelContainer.new()
	var cwsb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 14, 10, 1)
	cwsb.border_width_top = 3
	cwsb.border_color = ThemeFactory.COL_NEWSPRINT_CRIMSON
	cw_card.add_theme_stylebox_override("panel", cwsb)
	cw_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_h.add_child(cw_card)
	var cwv: VBoxContainer = VBoxContainer.new()
	cwv.add_theme_constant_override("separation", 4)
	cw_card.add_child(cwv)
	cwv.add_child(UiWidgets.make_label("海淀商业电讯与法务快报", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	for line2 in ed.get("court_wire", []):
		var cl: Label = UiWidgets.make_label("• " + String(line2), 12, Color("#3B332D"))
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cwv.add_child(cl)


# ==============================================================================
# 7. NPC 员工主动敲门汇报对话抉择弹窗（致敬 1996 DOS 人物个性互动）
# ==============================================================================
static func render_npc_event(box: VBoxContainer, state: GameState, on_choose: Callable) -> void:
	var ev: Dictionary = state.pending_npc_event
	if ev.is_empty():
		return
	var member: Dictionary = ev.get("staff_member", {})
	var is_crisis: bool = String(ev.get("kind", "")) == "poach_crisis"
	var accent: Color = ThemeFactory.COL_RED if is_crisis else ThemeFactory.COL_PRIMARY

	var hero_card: PanelContainer = UiWidgets.make_card(accent, ThemeFactory.COL_RED_SOFT if is_crisis else ThemeFactory.COL_PRIMARY_SOFT)
	box.add_child(hero_card)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 16)
	hero_card.add_child(hh)

	hh.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(member), 84, accent, 16))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 6)
	hh.add_child(hv)

	var tr_h: HBoxContainer = HBoxContainer.new()
	tr_h.add_theme_constant_override("separation", 8)
	hv.add_child(tr_h)
	tr_h.add_child(UiWidgets.make_label(String(ev.get("title", "员工汇报")), 17, ThemeFactory.COL_TEXT, true))
	tr_h.add_child(UiWidgets.make_badge(NpcEventSim.personality_tag(member), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))

	var dlg_box: PanelContainer = PanelContainer.new()
	dlg_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FFFDF7"), ThemeFactory.COL_CARD_BORDER, 10, 1, 12, 7))
	hv.add_child(dlg_box)
	var dlg_s: String = String(ev.get("dialogue", "")).strip_edges().trim_prefix("\"").trim_suffix("\"").trim_prefix("“").trim_suffix("”")
	var dlg: Label = UiWidgets.make_label("「%s」" % dlg_s, 14, ThemeFactory.COL_TEXT)
	dlg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_box.add_child(dlg)

	hv.add_child(UiWidgets.make_label("当前面板：技术 %d · 商务 %d · 忠诚 %d · 月薪 ¥%d" % [
		int(member.get("tech_skill", 65)),
		int(member.get("biz_skill", 65)),
		int(member.get("loyalty", 75)),
		int(member.get("monthly_salary", 600)),
	], 12, ThemeFactory.COL_MUTED, true))

	var choices: Array = ev.get("choices", [])
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var cc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if i == 0 else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
		box.add_child(cc)
		var ch_h: HBoxContainer = HBoxContainer.new()
		ch_h.add_theme_constant_override("separation", 12)
		cc.add_child(ch_h)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 3)
		ch_h.add_child(cv)
		cv.add_child(UiWidgets.make_label(String(ch.get("label", "方案")), 14, ThemeFactory.COL_TEXT, true))
		var cd: Label = UiWidgets.make_label(String(ch.get("desc", "")), 12, ThemeFactory.COL_MUTED)
		cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(cd)

		var btn: Button = Button.new()
		btn.text = "拍板执行"
		btn.custom_minimum_size = Vector2(116, 40)
		if i == 0:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		else:
			ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_TEXT_SUB)
		var ci: int = i
		btn.pressed.connect(func() -> void: on_choose.call(ci))
		ch_h.add_child(btn)


# ==============================================================================
# 8. 办公室一对一员工交谈与羁绊培养面板（点击实景员工头像或人才卡直达）
# ==============================================================================
static func render_staff_chat(
	box: VBoxContainer,
	state: GameState,
	talent_id: int,
	on_action: Callable
) -> void:
	var member: Dictionary = {}
	for m in state.staff:
		if int(m.get("id", -1)) == talent_id:
			member = m
			break
	if member.is_empty():
		box.add_child(UiWidgets.make_label("该员工当前不在办公室。", 13, ThemeFactory.COL_MUTED))
		return

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = state.rng_seed + state.turn_index * 131 + talent_id * 17 + int(member.get("affection", 40)) * 7

	var aff: int = int(member.get("affection", 40))
	var is_partner: bool = aff >= 80
	var chatted: bool = int(member.get("last_chat_turn", -99)) == state.turn_index
	var room_s: String = String(member.get("room", "lab"))
	var accent: Color = ThemeFactory.COL_AMBER if is_partner else ThemeFactory.COL_PRIMARY

	var hero: PanelContainer = UiWidgets.make_card(accent, ThemeFactory.COL_AMBER_SOFT if is_partner else ThemeFactory.COL_PRIMARY_SOFT)
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 16)
	hero.add_child(hh)
	hh.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(member), 84, accent, 16))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 5)
	hh.add_child(hv)

	var nh: HBoxContainer = HBoxContainer.new()
	nh.add_theme_constant_override("separation", 8)
	hv.add_child(nh)
	nh.add_child(UiWidgets.make_label("%s · %s" % [String(member["name"]), String(TalentSim.ROOM_LABELS.get(room_s, "研发室"))], 18, ThemeFactory.COL_TEXT, true))
	nh.add_child(UiWidgets.make_badge(NpcEventSim.personality_tag(member), Color.WHITE, accent.darkened(0.15)))
	if is_partner:
		nh.add_child(UiWidgets.make_badge("★ 创业合伙人 (+8%常驻)", ThemeFactory.COL_AMBER_HOVER, Color.WHITE))

	var raw_q: String = NpcEventSim.staff_dialogue_line(state, member).strip_edges()
	raw_q = raw_q.replace("“", "").replace("”", "").replace("\"", "").replace("「", "").replace("」", "")
	var quote_box: PanelContainer = PanelContainer.new()
	var q_sb: StyleBoxFlat = ThemeFactory.make_box(Color("#FFFDF9"), accent.lightened(0.45), 9, 1, 12, 7)
	q_sb.border_width_left = 3
	q_sb.border_color = accent
	quote_box.add_theme_stylebox_override("panel", q_sb)
	hv.add_child(quote_box)
	var dlg: Label = UiWidgets.make_label("「%s」" % raw_q, 13, ThemeFactory.COL_TEXT)
	dlg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote_box.add_child(dlg)

	var loy_v: int = int(member.get("loyalty", 75))
	var stat_h: HBoxContainer = HBoxContainer.new()
	stat_h.add_theme_constant_override("separation", 14)
	hv.add_child(stat_h)
	stat_h.add_child(UiWidgets.make_label("技术 %d · 商务 %d" % [
		int(member.get("tech_skill", 65)), int(member.get("biz_skill", 65))
	], 12, ThemeFactory.COL_TEXT, true))
	var sp_s: Control = Control.new()
	sp_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_h.add_child(sp_s)
	stat_h.add_child(UiWidgets.make_label("本月已互动（下月刷新）" if chatted else "本月可进行 1 次深度互动", 11, ThemeFactory.COL_MUTED if chatted else ThemeFactory.COL_GREEN_DARK, true))

	# 忠诚度 & 带金色 80 门槛刻度线的合伙默契进度条
	var bars_h: HBoxContainer = HBoxContainer.new()
	bars_h.add_theme_constant_override("separation", 16)
	hv.add_child(bars_h)
	var loy_bar: HBoxContainer = UiWidgets.make_stat_bar("忠诚度", loy_v, 100, ThemeFactory.COL_GREEN_DARK if loy_v >= 75 else (ThemeFactory.COL_AMBER_HOVER if loy_v >= 55 else ThemeFactory.COL_RED_DARK))
	loy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loy_bar.size_flags_vertical = Control.SIZE_SHRINK_END
	bars_h.add_child(loy_bar)
	var aff_bar: UiWidgets.MilestoneBar = UiWidgets.MilestoneBar.new("合伙默契", aff, 100, 80, "★80合伙人", ThemeFactory.COL_AMBER_HOVER if is_partner else Color("#6D28D9"))
	bars_h.add_child(aff_bar)

	# 2x2 老板主动互动选项卡片（主次分明：推荐免费谈心主推实色，付费项采用精致描边色块降噪）
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)

	var mission_desc: String = "批 ¥1,500 攻坚补贴：主力研发进度立刻 +11% 且技术 +1！" if room_s == "lab" else ("批 ¥1,500 跑单费：立刻带回 1 张 1.12× 溢价大客户订单！" if room_s == "sales" else "批 ¥1,500 内务统筹费：全员忠诚 +3、公司声望 +2！")
	var acts: Array = [
		{"id": "heart_talk", "title": "深入谈心 · 共话蓝图", "cost": "免费 · 推荐", "desc": "倾听员工心声，忠诚 +6~10、默契 +12，有概率激发额外研发/口碑灵感。", "btn": "促膝长谈", "col": Color("#6D28D9"), "primary": true, "lock": chatted},
		{"id": "dinner_bonus", "title": "海淀涮羊肉 + 绩效红包", "cost": "¥2,000", "desc": "拉近干群关系最快途径：忠诚大涨 +16、默契 +18，加速解锁创业合伙人！", "btn": "请客发红包", "col": ThemeFactory.COL_AMBER_HOVER, "primary": false, "lock": chatted},
		{"id": "assign_mission", "title": "委派专项攻坚任务", "cost": "¥1,500", "desc": mission_desc, "btn": "下达攻坚令", "col": ThemeFactory.COL_GREEN_DARK, "primary": false, "lock": chatted},
		{"id": "train", "title": "中关村夜校专项进修", "cost": "¥3,500", "desc": "系统化进修提升专业能力 +4、忠诚 +6（独立于本月谈话次数）。", "btn": "安排进修", "col": ThemeFactory.COL_PRIMARY, "primary": false, "lock": int(member.get("last_trained_turn", -99)) == state.turn_index},
	]
	for ac in acts:
		var is_prim: bool = bool(ac.get("primary", false))
		var cc: PanelContainer = UiWidgets.make_card(ac["col"], Color("#FAF7FF") if is_prim else ThemeFactory.COL_SURFACE)
		cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cc)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		cc.add_child(cv)
		var th: HBoxContainer = HBoxContainer.new()
		cv.add_child(th)
		var tl: Label = UiWidgets.make_label(String(ac["title"]), 14, ThemeFactory.COL_TEXT, true)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.add_child(tl)
		th.add_child(UiWidgets.make_badge(String(ac["cost"]), Color("#EDE9FE") if is_prim else ThemeFactory.COL_SURFACE_SOFT, ac["col"]))
		var dl: Label = UiWidgets.make_label(String(ac["desc"]), 12, ThemeFactory.COL_MUTED)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(0, 34)
		cv.add_child(dl)
		var b: Button = Button.new()
		b.text = "本月已完成" if bool(ac["lock"]) else String(ac["btn"])
		b.disabled = bool(ac["lock"])
		if not b.disabled:
			if is_prim:
				ThemeFactory.style_accent_button(b, ac["col"], (ac["col"] as Color).lightened(0.1))
			else:
				ThemeFactory.style_outlined_button(b, ac["col"], 10)
		var aid: String = String(ac["id"])
		b.pressed.connect(func() -> void: on_action.call(NpcEventSim.interact_with_staff(state, talent_id, aid, rng), "fanfare"))
		cv.add_child(b)


# ==============================================================================
# 9. 中关村友商掌门登门谈判面板（黑白双路径商业外交）
# ==============================================================================
static func render_rival_interact(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	rival_id: int,
	on_action: Callable
) -> void:
	var rv: Dictionary = {}
	for r in state.rivals:
		if int(r.get("id", -1)) == rival_id:
			rv = r
			break
	if rv.is_empty():
		box.add_child(UiWidgets.make_label("未找到该中关村企业掌门。", 13, ThemeFactory.COL_MUTED))
		return

	var rel: int = int(rv.get("relation", 0))
	var rel_lbl: String = RivalrySim.relation_label(rel)
	var rel_col: Color = ThemeFactory.COL_GREEN_DARK if rel >= 15 else (ThemeFactory.COL_RED_DARK if rel <= -10 else ThemeFactory.COL_PRIMARY)
	var ceo_name: String = NpcEventSim.rival_ceo_name(rv)
	var rsign: String = "+" if rel > 0 else ""

	var hero: PanelContainer = UiWidgets.make_card(rel_col, ThemeFactory.COL_GREEN_SOFT if rel >= 15 else (ThemeFactory.COL_RED_SOFT if rel <= -10 else ThemeFactory.COL_SURFACE_ALT))
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero.add_child(hh)
	hh.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(NpcEventSim.rival_ceo_portrait_member(rv)), 72, rel_col, 14))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 4)
	hh.add_child(hv)

	var nh: HBoxContainer = HBoxContainer.new()
	nh.add_theme_constant_override("separation", 8)
	hv.add_child(nh)
	nh.add_child(UiWidgets.make_label("%s · %s" % [String(rv["name"]), ceo_name], 17, ThemeFactory.COL_TEXT, true))
	nh.add_child(UiWidgets.make_badge(String(rv.get("style", "稳健型")), ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB))
	nh.add_child(UiWidgets.make_badge("关系 %s%d · %s" % [rsign, rel, rel_lbl], rel_col, Color.WHITE))

	var dlg_box2: PanelContainer = PanelContainer.new()
	dlg_box2.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FFFDF7"), ThemeFactory.COL_CARD_BORDER, 9, 1, 10, 5))
	hv.add_child(dlg_box2)
	var dlg2_s: String = NpcEventSim.rival_dialogue_line(state, rv).strip_edges().trim_prefix("\"").trim_suffix("\"").trim_prefix("“").trim_suffix("”")
	var dlg: Label = UiWidgets.make_label("「%s」" % dlg2_s, 12, ThemeFactory.COL_TEXT)
	dlg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_box2.add_child(dlg)

	hv.add_child(UiWidgets.RelationSpectrumBar.new(rel))

	var rv_legs: Array = TalentSim.legends_for_company(state, data, rival_id)
	var leg_suffix: String = ""
	if not rv_legs.is_empty():
		var leg_names: Array = []
		for lg in rv_legs:
			leg_names.append("%s（%s）" % [String(lg["name"]), String(lg.get("employer_title", "核心高管"))])
		leg_suffix = "  ·  麾下名将：" + "、".join(leg_names)
	hv.add_child(UiWidgets.make_label("现金 %s · 声望 %d%s" % [
		ThemeFactory.fmt_compact_money(int(rv.get("cash", 200000))), int(rv.get("reputation", 25)), leg_suffix
	], 11, ThemeFactory.COL_AMBER_HOVER if not leg_suffix.is_empty() else ThemeFactory.COL_MUTED, true))

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)

	var r_acts: Array = [
		{"id": "befriend", "title": "海淀茶话会 · 把酒结盟", "cost": "¥10,000", "desc": "诚意拜访改善关系 +32、公司声望 +2，是打通渠道联促与专利合作的前提。", "btn": "设宴结盟", "col": ThemeFactory.COL_GREEN_DARK},
		{"id": "joint_promo", "title": "渠道互换 · 联合促销", "cost": "¥6,000 (需关系≥20)", "desc": "共享双方中关村专卖客流：未来 2 个月全渠道销量 +15%，关系再 +8！", "btn": "签署联促", "col": ThemeFactory.COL_PRIMARY},
		{"id": "patent_license", "title": "合法技术专利授权", "cost": "¥18,000 (需关系≥10)", "desc": "走白道合法购买底层专利：主力在研项目进度立刻 +24%，零诉讼风险！", "btn": "洽购专利", "col": ThemeFactory.COL_PURPLE},
		{"id": "pressure_clash", "title": "媒体喊话 · 正面叫板", "cost": "免费 (关系−22)", "desc": "实力占优时震慑对手夺取声望 +3；若对手更强则可能反遭舆论反噬。", "btn": "公开叫板", "col": ThemeFactory.COL_RED_DARK},
	]
	for ra in r_acts:
		var rc: PanelContainer = UiWidgets.make_card(ra["col"], ThemeFactory.COL_SURFACE)
		rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(rc)
		var rvv: VBoxContainer = VBoxContainer.new()
		rvv.add_theme_constant_override("separation", 4)
		rc.add_child(rvv)
		var rth: HBoxContainer = HBoxContainer.new()
		rvv.add_child(rth)
		var rtl: Label = UiWidgets.make_label(String(ra["title"]), 14, ThemeFactory.COL_TEXT, true)
		rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rth.add_child(rtl)
		rth.add_child(UiWidgets.make_badge(String(ra["cost"]), ThemeFactory.COL_SURFACE_SOFT, ra["col"]))
		var rdl: Label = UiWidgets.make_label(String(ra["desc"]), 11, ThemeFactory.COL_MUTED)
		rdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rdl.custom_minimum_size = Vector2(0, 28)
		rvv.add_child(rdl)
		var rb: Button = Button.new()
		rb.text = String(ra["btn"])
		rb.custom_minimum_size = Vector2(0, 32)
		ThemeFactory.style_accent_button(rb, ra["col"], (ra["col"] as Color).lightened(0.1))
		var raid: String = String(ra["id"])
		rb.pressed.connect(func() -> void: on_action.call(NpcEventSim.interact_with_rival(state, rival_id, raid), "fanfare"))
		rvv.add_child(rb)


# ==============================================================================
# 10. 生产工厂 · 自有硬件量产车间与中关村硬件 OEM 代工中心
# ==============================================================================
static func render_factory(
	box: VBoxContainer,
	state: GameState,
	_data: DataLoader,
	on_action: Callable,
	on_goto_map: Callable,
	on_goto_research: Callable = Callable()
) -> void:
	var factories: Array = EstateSim.sites_by_role(state, "factory")
	var total_cap: int = EstateSim.total_factory_capacity(state)
	var avail_cap: int = FactorySim.available_capacity(state)
	var hw_mult: float = EstateSim.hardware_cost_multiplier(state)
	var disc_pct: int = int(round((1.0 - hw_mult) * 100.0))

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("自有生产工厂", "%d 座生产基地" % factories.size(), ThemeFactory.COL_TEAL if not factories.is_empty() else ThemeFactory.COL_MUTED))
	krow.add_child(UiWidgets.make_kpi_tile("本月空闲 / 总产能", "%d / %d 台" % [avail_cap, total_cap], ThemeFactory.COL_PRIMARY if avail_cap > 0 else ThemeFactory.COL_AMBER_HOVER))
	krow.add_child(UiWidgets.make_kpi_tile("自有硬件制造成本", "直降 −%d%%" % disc_pct if disc_pct > 0 else "外协代工 1.20×", ThemeFactory.COL_GREEN_DARK if disc_pct > 0 else ThemeFactory.COL_TEXT_SUB))
	krow.add_child(UiWidgets.make_kpi_tile("累计 OEM 代工净利", ThemeFactory.fmt_compact_money(state.total_oem_profit), ThemeFactory.COL_AMBER_HOVER))

	# 工厂产线状态条或建厂引导
	var cap_bar: UiWidgets.FactoryCapacityBar = null
	if total_cap <= 0:
		var cta_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_PRIMARY_SOFT)
		box.add_child(cta_c)
		var ch: HBoxContainer = HBoxContainer.new()
		ch.add_theme_constant_override("separation", 12)
		cta_c.add_child(ch)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 3)
		ch.add_child(cv)
		cv.add_child(UiWidgets.make_label("尚未在中关村开设自有【生产工厂】", 15, ThemeFactory.COL_TEXT, true))
		var cd: Label = UiWidgets.make_label("前往【地图】点击任意写字楼或工业生产基地选择“开设生产工厂”，即可解锁高额月产能、自有硬件直降 −15%~−28% 成本，并直接承接下方高利润硬件 OEM 代工订单！", 12, ThemeFactory.COL_TEXT_SUB)
		cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(cd)
		var b_map: Button = UiWidgets.make_icon_button("去地图选址建厂 →", "estate", 168)
		b_map.custom_minimum_size = Vector2(168, 42)
		ThemeFactory.style_accent_button(b_map, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
		b_map.pressed.connect(on_goto_map)
		ch.add_child(b_map)
	else:
		var cap_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(cap_card)
		var cap_v: VBoxContainer = VBoxContainer.new()
		cap_v.add_theme_constant_override("separation", 6)
		cap_card.add_child(cap_v)
		var ch2: HBoxContainer = HBoxContainer.new()
		cap_v.add_child(ch2)
		var f_names: Array = []
		for f in factories:
			f_names.append("%s(Lv.%d)" % [String(f["name"]), int(f["level"])])
		var flbl: Label = UiWidgets.make_label("在产基地：%s" % (" · ".join(f_names) if not f_names.is_empty() else "自有买断大楼附带产线"), 13, ThemeFactory.COL_TEXT, true)
		flbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch2.add_child(flbl)
		var b_more: Button = Button.new()
		b_more.text = "地图扩建工厂 →"
		ThemeFactory.style_ghost_button(b_more, ThemeFactory.COL_TEAL, 8)
		UiWidgets.attach_button_juice(b_more)
		b_more.pressed.connect(on_goto_map)
		ch2.add_child(b_more)
		cap_bar = UiWidgets.FactoryCapacityBar.new(state.factory_used_this_month, total_cap)
		cap_v.add_child(cap_bar)

	# 双列核心车间：左【中关村硬件 OEM 代工委托大厅】 + 右【自有硬件量产排产】
	var split: HBoxContainer = HBoxContainer.new()
	split.add_theme_constant_override("separation", 12)
	box.add_child(split)

	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 8)
	split.add_child(left_v)
	left_v.add_child(UiWidgets.make_section_header("中关村硬件 OEM 代工订单（每月刷新）", "悬停订单可在上方产能条预演占用比例 · 接单即赚纯利与声望"))

	if state.oem_contracts.is_empty():
		var e_oem: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		left_v.add_child(e_oem)
		e_oem.add_child(UiWidgets.make_label("本月硬件代工委托已全部承接完毕，推进下一月将刷新全新 OEM 订单！", 12, ThemeFactory.COL_MUTED))
	else:
		for c in state.oem_contracts:
			var cid_o: int = int(c["id"])
			var units: int = int(c["units"])
			var prof: int = int(c["total_profit"])
			var oc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE)
			left_v.add_child(oc)
			if cap_bar != null:
				var u_cap: int = units
				oc.mouse_entered.connect(func() -> void: cap_bar.set_preview_units(u_cap))
				oc.mouse_exited.connect(func() -> void: cap_bar.set_preview_units(0))
			var oh: HBoxContainer = HBoxContainer.new()
			oh.add_theme_constant_override("separation", 10)
			oc.add_child(oh)
			oh.add_child(UiWidgets.make_product_thumb(int(c.get("category_id", 15)), 48, ThemeFactory.COL_AMBER_SOFT))
			var ov: VBoxContainer = VBoxContainer.new()
			ov.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ov.add_theme_constant_override("separation", 3)
			oh.add_child(ov)
			ov.add_child(UiWidgets.make_label(String(c["item_name"]), 14, ThemeFactory.COL_TEXT, true))
			var gross_t: int = int(c.get("gross_total", prof))
			var mat_c: int = int(c.get("material_cost", 0))
			ov.add_child(UiWidgets.make_label("委托方：%s · 需产能 %d 台（品控需≥1工程师）" % [String(c["client_name"]), units], 11, ThemeFactory.COL_MUTED))
			ov.add_child(UiWidgets.make_label("合同 %s − 耗材 %s = 净赚 %s · 声望+%d" % [ThemeFactory.fmt_compact_money(gross_t), ThemeFactory.fmt_compact_money(mat_c), ThemeFactory.fmt_money(prof), int(c["rep_gain"])], 12, ThemeFactory.COL_GREEN_DARK, true))
			var b_acc: Button = Button.new()
			b_acc.text = "接单赚 %s" % ThemeFactory.fmt_compact_money(prof)
			b_acc.custom_minimum_size = Vector2(126, 38)
			if total_cap > 0 and avail_cap >= units:
				ThemeFactory.style_accent_button(b_acc, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			else:
				ThemeFactory.style_ghost_button(b_acc, ThemeFactory.COL_MUTED)
			if cap_bar != null:
				var u_cap2: int = units
				b_acc.mouse_entered.connect(func() -> void: cap_bar.set_preview_units(u_cap2))
				b_acc.mouse_exited.connect(func() -> void: cap_bar.set_preview_units(0))
			b_acc.pressed.connect(func() -> void: on_action.call(FactorySim.accept_oem_contract(state, cid_o), "cash"))
			oh.add_child(b_acc)

	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.custom_minimum_size = Vector2(400, 0)
	right_v.add_theme_constant_override("separation", 8)
	split.add_child(right_v)
	right_v.add_child(UiWidgets.make_section_header("自有硬件产品排产车间", "将【研发中心】自研的硬件新品送入自有工厂低成本批量生产"))

	var hw_prods: Array = []
	for op in state.own_products:
		if String(op.get("kind", "software")) == "hardware":
			hw_prods.append(op)
	if hw_prods.is_empty():
		var e_hw: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
		right_v.add_child(e_hw)
		var ehv: VBoxContainer = VBoxContainer.new()
		ehv.add_theme_constant_override("separation", 7)
		e_hw.add_child(ehv)
		ehv.add_child(UiWidgets.make_label("暂无自有硬件自研产品", 14, ThemeFactory.COL_TEXT, true))
		var ehd: Label = UiWidgets.make_label("前往【研发中心】立项硬件赛道（如软盘驱动器、显卡、汉卡、主板、CPU 或 AI 算力卡）上市后，即可在此由自有工厂低成本量产，同时可先承接左侧 OEM 硬件代工稳定盈利！", 12, ThemeFactory.COL_TEXT_SUB)
		ehd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ehv.add_child(ehd)
		if on_goto_research.is_valid():
			var rd_ok: bool = ProgressionSim.is_unlocked(state, "research")
			var b_go_rd: Button = Button.new()
			b_go_rd.text = "前往研发中心立项硬件 →" if rd_ok else "招募研发员以开启研发中心"
			b_go_rd.disabled = not rd_ok
			b_go_rd.custom_minimum_size = Vector2(0, 36)
			if rd_ok:
				ThemeFactory.style_accent_button(b_go_rd, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1), Color.WHITE, 9)
				b_go_rd.pressed.connect(on_goto_research)
			ehv.add_child(b_go_rd)

		# 工厂生产效能与外协成本对照卡（平衡右栏视觉密度并提供决策依据）
		var eff_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE)
		right_v.add_child(eff_c)
		var efv: VBoxContainer = VBoxContainer.new()
		efv.add_theme_constant_override("separation", 7)
		eff_c.add_child(efv)
		efv.add_child(UiWidgets.make_label("工厂效能与硬件制造成本阶梯", 14, ThemeFactory.COL_TEXT, true))
		var eng_cnt: int = int(TalentSim.room_power(state, "lab").get("count", 0))
		var tier_rows: Array = [
			{"name": "无自有工厂（外协代工）", "rate": "1.20× 外协加价 (+20%)", "active": disc_pct == 0},
			{"name": "1 座中关村工业基地", "rate": "0.85× 直降 15%", "active": disc_pct > 0 and disc_pct < 24},
			{"name": "双基地 / 高阶升级产线", "rate": "0.72× 直降 28%", "active": disc_pct >= 24},
		]
		for tr_item in tier_rows:
			var is_act: bool = bool(tr_item["active"])
			var tr_box: PanelContainer = PanelContainer.new()
			tr_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if is_act else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN if is_act else ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 6))
			efv.add_child(tr_box)
			var thb2: HBoxContainer = HBoxContainer.new()
			tr_box.add_child(thb2)
			var tnl: Label = UiWidgets.make_label(String(tr_item["name"]), 12, ThemeFactory.COL_GREEN_DARK if is_act else ThemeFactory.COL_TEXT_SUB, is_act)
			tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			thb2.add_child(tnl)
			thb2.add_child(UiWidgets.make_badge(String(tr_item["rate"]), ThemeFactory.COL_GREEN if is_act else ThemeFactory.COL_SURFACE_SOFT, Color.WHITE if is_act else ThemeFactory.COL_MUTED))
		var qc_lbl: Label = UiWidgets.make_label("品控工程师在编：%d 人（%s）" % [eng_cnt, "已达 OEM 接单品控标准" if eng_cnt >= 1 else "须招募至少 1 名研发工程师方可接单"], 12, ThemeFactory.COL_GREEN_DARK if eng_cnt >= 1 else ThemeFactory.COL_AMBER_HOVER, true)
		qc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		efv.add_child(qc_lbl)
	else:
		for hp in hw_prods:
			var hpid: int = int(hp["id"])
			var eff_c: int = maxi(40, int(round(float(int(hp.get("unit_cost", 200))) * hw_mult)))
			var hc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE)
			right_v.add_child(hc)
			var hv: VBoxContainer = VBoxContainer.new()
			hv.add_theme_constant_override("separation", 6)
			hc.add_child(hv)
			var hh: HBoxContainer = HBoxContainer.new()
			hh.add_theme_constant_override("separation", 8)
			hv.add_child(hh)
			hh.add_child(UiWidgets.make_product_thumb(int(hp.get("category_id", 15)), 42, ThemeFactory.COL_PRIMARY_SOFT))
			var htv: VBoxContainer = VBoxContainer.new()
			htv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hh.add_child(htv)
			htv.add_child(UiWidgets.make_label("%s（%d分）" % [String(hp["name"]), int(hp["weighted_score"])], 13, ThemeFactory.COL_TEXT, true))
			htv.add_child(UiWidgets.make_label("库存 %d · 工厂单价 ¥%d → 售价 ¥%d" % [int(hp["stock"]), eff_c, int(hp["sell_price"])], 11, ThemeFactory.COL_MUTED))
			var hbr: HBoxContainer = HBoxContainer.new()
			hbr.add_theme_constant_override("separation", 8)
			hv.add_child(hbr)
			var b120: Button = Button.new()
			b120.text = "工厂排产 +120"
			ThemeFactory.style_accent_button(b120, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			b120.pressed.connect(func() -> void: on_action.call(FactorySim.produce_own_hardware(state, hpid, 120), "cash"))
			hbr.add_child(b120)
			var b240: Button = Button.new()
			b240.text = "批量排产 +240"
			ThemeFactory.style_ghost_button(b240, ThemeFactory.COL_TEAL)
			b240.pressed.connect(func() -> void: on_action.call(FactorySim.produce_own_hardware(state, hpid, 240), "cash"))
			hbr.add_child(b240)
