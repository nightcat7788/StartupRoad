class_name FinancePanel
extends RefCounted

# 科创股市、银行信贷、公司 IPO 资本终端与自有生产工厂/代工中心


class StockSparkChart extends Control:
	var stock: Dictionary = {}
	var _bg_box: StyleBoxFlat = null

	func _init() -> void:
		_bg_box = ThemeFactory.make_box(Color("#1C2421"), ThemeFactory.COL_HUD_GOLD_BORDER, 12, 1, 0, 0)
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
		var line_col: Color = Color("#E36B5A") if is_up else Color("#4FB585")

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

		var months_back: int = maxi(1, n - 1)
		draw_string(font, Vector2(pad_l, size.y - 7), "−%d月" % months_back, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#64748B"))
		if months_back >= 4:
			var mid_s: String = "−%d月" % (months_back / 2)
			draw_string(font, Vector2(pad_l + pw * 0.5 - 14.0, size.y - 7), mid_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#64748B"))
		draw_string(bold_f, Vector2(pad_l + pw - 22.0, size.y - 7), "本月", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#CBD5E1"))

		var pct: float = ((cur_p - prev_p) / maxf(0.01, prev_p)) * 100.0
		var sign_p: String = "+" if pct >= 0.0 else "−"
		draw_string(bold_f, Vector2(12, 21), "%s  %s" % [String(stock["name"]), String(stock["code"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#F8FAFC"))
		var price_s: String = "¥%.2f  %s%.1f%%" % [cur_p, sign_p, absf(pct)]
		var pr_w: float = bold_f.get_string_size(price_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(bold_f, Vector2(size.x - pr_w - 14.0, 21), price_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, line_col)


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
		var loan_rate_pct: float = 0.0065 * float(EstateSim.protagonist_perk_info(state.protagonist_id).get("loan_rate_mult", 1.0)) * 100.0
		lv.add_child(UiWidgets.make_label("中关村海淀科技信用社 · 创业发展贷款（月息 %.2f%%）" % loan_rate_pct, 15, ThemeFactory.COL_TEXT, true))
		lv.add_child(UiWidgets.make_label("1980 年代资本市场尚未开放，创业公司扩张写字楼、研发新品与清偿高利贷主要依托海淀科技信贷。", 12, ThemeFactory.COL_MUTED))
		var lb_row: HBoxContainer = HBoxContainer.new()
		lb_row.add_theme_constant_override("separation", 10)
		lv.add_child(lb_row)
		var avail_cr: int = StockSim.max_bank_credit(state, data)
		var loan_opts: Array = [50000, 100000, 200000]
		if avail_cr >= 1000000:
			var l1: int = maxi(100000, int(round(float(avail_cr) * 0.20 / 50000.0)) * 50000)
			var l2: int = maxi(l1 * 2, int(round(float(avail_cr) * 0.50 / 100000.0)) * 100000)
			var l3: int = maxi(l2, int(round(float(avail_cr) / 100000.0)) * 100000)
			loan_opts = [l1, l2, mini(avail_cr, l3)]
		for amt in loan_opts:
			var bl: Button = Button.new()
			bl.text = "申请科技贷 +%s" % ThemeFactory.fmt_compact_money(amt)
			ThemeFactory.style_accent_button(bl, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
			var av: int = amt
			if av > avail_cr:
				bl.disabled = true
				bl.tooltip_text = "超出当前可用授信额度（剩余 %s）" % ThemeFactory.fmt_compact_money(avail_cr)
			bl.pressed.connect(func() -> void: on_action.call(StockSim.take_bank_loan(state, data, av), "cash"))
			lb_row.add_child(bl)
		if state.debt > 0:
			var rep_part: int = mini(state.debt, maxi(50000, int(round(float(state.debt) * 0.35 / 10000.0)) * 10000))
			var b_rep1: Button = Button.new()
			b_rep1.text = "偿还 %s 债务" % ThemeFactory.fmt_compact_money(rep_part)
			ThemeFactory.style_ghost_button(b_rep1, ThemeFactory.COL_GREEN_DARK)
			UiWidgets.apply_affordability(b_rep1, state.cash, rep_part)
			b_rep1.pressed.connect(func() -> void: on_action.call(TurnEngine.repay_debt(state, rep_part), "cash"))
			lb_row.add_child(b_rep1)
			var b_rep_all: Button = Button.new()
			b_rep_all.text = "结清全部债务"
			ThemeFactory.style_ghost_button(b_rep_all, ThemeFactory.COL_PRIMARY)
			UiWidgets.apply_affordability(b_rep_all, state.cash, state.debt)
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

	var ipo_req: Dictionary = StockSim.ipo_requirements(state, data)
	var ipo_open: bool = bool(ipo_req.get("open", false))
	var cap_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if bool(ipo_req["eligible"]) or state.ipo_completed else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_AMBER_SOFT if state.ipo_completed else ThemeFactory.COL_SURFACE)
	box.add_child(cap_card)
	var chb: HBoxContainer = HBoxContainer.new()
	chb.add_theme_constant_override("separation", 8)
	cap_card.add_child(chb)

	if state.ipo_completed:
		var own_sh: int = 0
		var own_eq_val: int = 0
		for sk_p in state.stocks:
			if bool(sk_p.get("is_player", false)):
				own_sh = int(sk_p.get("held_shares", 0))
				own_eq_val = int(round(float(own_sh) * float(sk_p.get("price", 0.0))))
				break
		var sh_note: String = " · 创始人持股 %d 股（账面 %s，计入净资产不可直接补货）" % [own_sh, ThemeFactory.fmt_compact_money(own_eq_val)] if own_sh > 0 else ""
		var ilbl: Label = UiWidgets.make_label("★ 公司已上市（ZGC8888 · 估值 %s）%s" % [ThemeFactory.fmt_compact_money(state.ipo_valuation), sh_note], 12, ThemeFactory.COL_AMBER_HOVER, true)
		ilbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ilbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chb.add_child(ilbl)
	elif ipo_open:
		chb.add_child(UiWidgets.make_label("IPO 门槛：", 12, ThemeFactory.COL_TEXT, true))
		for req_it in [
			{"t": "净资产≥%s" % ThemeFactory.fmt_compact_money(int(ipo_req.get("need_net_worth", 3000000))), "ok": bool(ipo_req["ok_nw"])},
			{"t": "声望≥60", "ok": bool(ipo_req["ok_rep"])},
			{"t": "自研≥2款", "ok": bool(ipo_req["ok_prod"])},
			{"t": "负债≤25%净资产", "ok": bool(ipo_req.get("ok_debt", true))},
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

	var cr_avail_s: int = StockSim.max_bank_credit(state, data)
	var loan_chunk: int = mini(cr_avail_s, maxi(100000, int(round(float(cr_avail_s) * 0.20 / 100000.0)) * 100000)) if cr_avail_s >= 500000 else (cr_avail_s if cr_avail_s > 0 else 50000)
	var b_loan: Button = Button.new()
	b_loan.text = "科技贷 +%s" % ThemeFactory.fmt_compact_money(loan_chunk)
	b_loan.disabled = cr_avail_s <= 0
	ThemeFactory.style_ghost_button(b_loan, ThemeFactory.COL_TEAL)
	b_loan.pressed.connect(func() -> void: on_action.call(StockSim.take_bank_loan(state, data, loan_chunk), "cash"))
	chb.add_child(b_loan)
	if state.debt > 0:
		var b_repay_s: Button = Button.new()
		var rep_amt: int = mini(state.debt, maxi(100000, int(round(float(state.debt) * 0.50 / 100000.0)) * 100000))
		b_repay_s.text = "还贷 %s" % ThemeFactory.fmt_compact_money(rep_amt)
		ThemeFactory.style_ghost_button(b_repay_s, ThemeFactory.COL_RED_DARK)
		UiWidgets.apply_affordability(b_repay_s, state.cash, rep_amt)
		b_repay_s.pressed.connect(func() -> void: on_action.call(TurnEngine.repay_debt(state, rep_amt), "cash"))
		chb.add_child(b_repay_s)

	var split: HBoxContainer = HBoxContainer.new()
	split.add_theme_constant_override("separation", 14)
	box.add_child(split)

	var left_scroll: ScrollContainer = ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.custom_minimum_size = Vector2(0, 344)
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	split.add_child(left_scroll)

	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 6)
	left_scroll.add_child(left_v)

	if listed.is_empty():
		var emp_s: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		left_v.add_child(emp_s)
		emp_s.add_child(UiWidgets.make_label("当前尚无已挂牌交易的科创个股，请推进月度等待新股挂牌上市。", 12, ThemeFactory.COL_MUTED))
		return

	var sel_stock: Dictionary = StockSim.get_stock(state, selected_stock_id)
	if sel_stock.is_empty() or not StockSim.is_stock_listed(state, sel_stock):
		sel_stock = listed[0]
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
		var rbg: Color = Color("#1C2421") if is_sel else ThemeFactory.COL_SURFACE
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
		var pct_badge: PanelContainer = UiWidgets.make_badge(pct_s, Color("#F6E3DF") if is_up_row else Color("#E3EFE6"), Color("#B4432F") if is_up_row else Color("#2F7A50"))
		pct_badge.custom_minimum_size = Vector2(58, 0)
		pct_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(pct_badge)

	var nxt_unlisted: Dictionary = StockSim.next_unlisted_stock(state)
	if not nxt_unlisted.is_empty():
		left_v.add_child(UiWidgets.make_label("已挂牌 %d / %d 股 · 下批新股 IPO：%d年%02d月【%s】等" % [
			listed.size(), state.stocks.size(), int(nxt_unlisted.get("list_year", 1992)), int(nxt_unlisted.get("list_month", 5)), String(nxt_unlisted.get("name", ""))
		], 11, ThemeFactory.COL_MUTED))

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
	var sel_pr_f: float = maxf(1.0, float(sel_stock.get("price", 10.0)))
	var fee_free_ui: bool = bool(EstateSim.protagonist_perk_info(state.protagonist_id).get("stock_fee_free", false))
	var est_buy_total: Callable = func(sh_n: int) -> int:
		var g_f: float = sel_pr_f * float(sh_n)
		var f_i: int = 0 if fee_free_ui else maxi(10, int(round(g_f * StockSim.TRADE_FEE_RATE)))
		return int(ceil(g_f)) + f_i
	var buy_row: HBoxContainer = HBoxContainer.new()
	buy_row.add_theme_constant_override("separation", 6)
	rv.add_child(buy_row)
	for qty in [100, 500, 2000]:
		var bb: Button = Button.new()
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.text = "买入 %d 股" % qty
		ThemeFactory.style_accent_button(bb, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED)
		var qv: int = qty
		UiWidgets.apply_affordability(bb, state.cash, int(est_buy_total.call(qv)))
		bb.pressed.connect(func() -> void: on_action.call(StockSim.buy_stock(state, sel_id_cap, qv), "cash"))
		buy_row.add_child(bb)
	for pct_it in [{"lbl": "10%仓", "r": 0.10}, {"lbl": "30%仓", "r": 0.30}]:
		var bp: Button = Button.new()
		bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var eff_unit_f: float = sel_pr_f * (1.0 if fee_free_ui else (1.0 + StockSim.TRADE_FEE_RATE))
		var sh_p: int = maxi(100, int(floor((float(maxi(0, state.cash)) * float(pct_it["r"])) / eff_unit_f / 100.0)) * 100)
		bp.text = String(pct_it["lbl"])
		bp.tooltip_text = "按当前现金 %s 买入约 %d 股" % [String(pct_it["lbl"]), sh_p]
		ThemeFactory.style_ghost_button(bp, ThemeFactory.COL_RED_DARK, 8)
		UiWidgets.apply_affordability(bp, state.cash, int(est_buy_total.call(sh_p)))
		var sh_cap: int = sh_p
		bp.pressed.connect(func() -> void: on_action.call(StockSim.buy_stock(state, sel_id_cap, sh_cap), "cash"))
		buy_row.add_child(bp)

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


static func render_factory(
	box: VBoxContainer,
	state: GameState,
	_data: DataLoader,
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

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("自有生产工厂", "%d 座基地" % factories.size() if not factories.is_empty() else "外部代工模式", ThemeFactory.COL_TEAL if not factories.is_empty() else ThemeFactory.COL_AMBER_HOVER))
	if total_cap > 0:
		krow.add_child(UiWidgets.make_kpi_tile("本月空闲 / 总产能", "%d / %d 台" % [avail_cap, total_cap], ThemeFactory.COL_PRIMARY if avail_cap > 0 else ThemeFactory.COL_AMBER_HOVER))
	else:
		var pool_cap_ui: int = FactorySim.shared_outsource_pool_cap(state)
		var pool_rem_ui: int = maxi(0, pool_cap_ui - state.outsource_used_this_month)
		krow.add_child(UiWidgets.make_kpi_tile("外协共享产能池", "%d / %d 台" % [pool_rem_ui, pool_cap_ui], ThemeFactory.COL_PRIMARY if pool_rem_ui > 0 else ThemeFactory.COL_RED_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("自有硬件制造成本", "直降 %d%%" % disc_pct if disc_pct > 0 else "代工 %.2f× (+%d%%)" % [af_mult, int(round((af_mult - 1.0) * 100.0))], ThemeFactory.COL_GREEN_DARK if disc_pct > 0 else ThemeFactory.COL_TEXT_SUB))
	krow.add_child(UiWidgets.make_kpi_tile("累计 OEM 代工净利", ThemeFactory.fmt_compact_money(state.total_oem_profit), ThemeFactory.COL_AMBER_HOVER))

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
		cv.add_child(UiWidgets.make_label("外部代工起步模式 · 资金充裕后再自建工厂", 15, ThemeFactory.COL_TEXT, true))
		var cd: Label = UiWidgets.make_label("当前可直接在右侧选用现成【外部合作代工厂】委托生产自研硬件；等规模起来后再到【地图】租建自有工厂，即可直降 15%~36% 成本并承接左侧高利 OEM 订单！", 12, ThemeFactory.COL_TEXT_SUB)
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

	var split: HBoxContainer = HBoxContainer.new()
	split.add_theme_constant_override("separation", 12)
	box.add_child(split)

	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 8)
	split.add_child(left_v)
	var oem_hdr: HBoxContainer = HBoxContainer.new()
	oem_hdr.add_theme_constant_override("separation", 8)
	left_v.add_child(oem_hdr)
	var oem_sh: VBoxContainer = UiWidgets.make_section_header("中关村硬件 OEM 代工订单（每月刷新）", "悬停订单可预演产能占用 · 接单即赚纯利与声望")
	oem_sh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oem_hdr.add_child(oem_sh)
	if not state.oem_contracts.is_empty() and total_cap > 0:
		var b_fill_oem: Button = Button.new()
		b_fill_oem.text = "一键排满高利 OEM"
		b_fill_oem.custom_minimum_size = Vector2(138, 30)
		b_fill_oem.disabled = avail_cap <= 0
		ThemeFactory.style_accent_button(b_fill_oem, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN, Color.WHITE, 8)
		b_fill_oem.pressed.connect(func() -> void: on_action.call(FactorySim.accept_best_oem_fill(state), "cash"))
		oem_hdr.add_child(b_fill_oem)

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
				oc.mouse_entered.connect(func() -> void:
					if is_instance_valid(cap_bar):
						cap_bar.set_preview_units(u_cap)
				)
				oc.mouse_exited.connect(func() -> void:
					if is_instance_valid(cap_bar):
						cap_bar.set_preview_units(0)
				)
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
			var eff_oem_rep: int = 0 if state.factory_used_this_month > 0 else int(c["rep_gain"])
			var rep_oem_txt: String = "声望+%d" % eff_oem_rep if eff_oem_rep > 0 else "声望+0(本月已获)"
			ov.add_child(UiWidgets.make_label("合同 %s − 耗材 %s = 净赚 %s · %s" % [ThemeFactory.fmt_compact_money(gross_t), ThemeFactory.fmt_compact_money(mat_c), ThemeFactory.fmt_money(prof), rep_oem_txt], 12, ThemeFactory.COL_GREEN_DARK, true))
			var b_acc: Button = Button.new()
			b_acc.text = "接单赚 %s" % ThemeFactory.fmt_compact_money(prof)
			b_acc.custom_minimum_size = Vector2(126, 38)
			var has_qc_eng: bool = int(TalentSim.room_power(state, "lab").get("count", 0)) >= 1
			var can_accept_oem: bool = total_cap > 0 and avail_cap >= units and has_qc_eng
			if can_accept_oem:
				ThemeFactory.style_accent_button(b_acc, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
			else:
				ThemeFactory.style_ghost_button(b_acc, ThemeFactory.COL_MUTED)
				b_acc.disabled = true
				if total_cap <= 0:
					b_acc.tooltip_text = "请先前往地图租建【生产工厂】"
				elif not has_qc_eng:
					b_acc.tooltip_text = "须在研发室配置至少 1 名工程师负责品控方可接单"
				else:
					b_acc.tooltip_text = "本月空闲产能不足（需 %d / 剩 %d 台）" % [units, avail_cap]
			if cap_bar != null:
				var u_cap2: int = units
				b_acc.mouse_entered.connect(func() -> void:
					if is_instance_valid(cap_bar):
						cap_bar.set_preview_units(u_cap2)
				)
				b_acc.mouse_exited.connect(func() -> void:
					if is_instance_valid(cap_bar):
						cap_bar.set_preview_units(0)
				)
			b_acc.pressed.connect(func() -> void: on_action.call(FactorySim.accept_oem_contract(state, cid_o), "cash"))
			oh.add_child(b_acc)

	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.custom_minimum_size = Vector2(400, 0)
	right_v.add_theme_constant_override("separation", 8)
	split.add_child(right_v)
	right_v.add_child(UiWidgets.make_section_header(
		"自有硬件排产 · 自有工厂 / 外部代工" if total_cap > 0 else "外部代工厂委托生产（无需先建厂）",
		"优先使用低成本自有产线，满产时也可临时委外代工" if total_cap > 0 else "挑选现成外部代工厂直接委产上市硬件，日后再建自有工厂降本"
	))

	if total_cap <= 0 or avail_cap < 100:
		var ext_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if total_cap <= 0 else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		right_v.add_child(ext_card)
		var ext_v: VBoxContainer = VBoxContainer.new()
		ext_v.add_theme_constant_override("separation", 5)
		ext_card.add_child(ext_v)
		ext_v.add_child(UiWidgets.make_label("外部合作代工厂（点击切换委产厂）", 12, ThemeFactory.COL_TEXT, true))
		var pool_cap_n: int = FactorySim.shared_outsource_pool_cap(state)
		var pool_used_n: int = state.outsource_used_this_month
		ext_v.add_child(UiWidgets.make_label("共享外协月产能池 %d 台（已用 %d · 剩 %d）· 各厂另有自身接单上限" % [pool_cap_n, pool_used_n, maxi(0, pool_cap_n - pool_used_n)], 10, ThemeFactory.COL_TEXT_SUB))
		for ef in ext_foundries:
			var ef_id: String = String(ef["id"])
			var ef_unlk: bool = bool(ef["unlocked"])
			if not ef_unlk:
				continue
			var is_sel_ef: bool = (ef_id == af_id)
			var b_ef: Button = Button.new()
			b_ef.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b_ef.custom_minimum_size = Vector2(0, 32)
			b_ef.add_theme_font_size_override("font_size", 11)
			var ef_rem: int = int(ef["remaining_cap"])
			var ef_own: int = int(ef.get("own_remaining_cap", 0))
			var ef_pool: int = int(ef.get("pool_remaining_cap", 0))
			var lim_note: String = "该厂已接满" if ef_own <= 0 else ("共享池已满" if ef_pool <= 0 else "可接")
			b_ef.text = "%s%s · +%d%% · 本厂剩%d/%d台 · %s" % ["✓ " if is_sel_ef else "", String(ef["name"]), int(ef["markup_pct"]), ef_rem, int(ef["monthly_cap"]), lim_note]
			b_ef.tooltip_text = "%s（单批 %d / %d 台）\n本厂本月已接 %d 台，自身还剩 %d 台；共享池还剩 %d 台。实际可接 %d 台。" % [String(ef["desc"]), int(ef["batch_small"]), int(ef["batch_large"]), int(ef.get("used_this_month", 0)), ef_own, ef_pool, ef_rem]
			ThemeFactory.style_role_button(b_ef, "navy" if is_sel_ef else "secondary", 7)
			if on_select_foundry.is_valid():
				var fid_cap: String = ef_id
				b_ef.pressed.connect(func() -> void: on_select_foundry.call(fid_cap))
			ext_v.add_child(b_ef)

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

		var eff_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE)
		right_v.add_child(eff_c)
		var efv: VBoxContainer = VBoxContainer.new()
		efv.add_theme_constant_override("separation", 7)
		eff_c.add_child(efv)
		efv.add_child(UiWidgets.make_label("工厂效能与硬件制造成本阶梯", 14, ThemeFactory.COL_TEXT, true))
		var eng_cnt: int = int(TalentSim.room_power(state, "lab").get("count", 0))
		var tier_rows: Array = [
			{"name": "无自有工厂（外协代工）", "rate": "1.20× 外协加价 (+20%)", "active": disc_pct == 0},
			{"name": "商办型生产基地", "rate": "0.85× 直降 15%+", "active": disc_pct > 0 and disc_pct < 24},
			{"name": "工业基地 / 规模产线", "rate": ("当前 %.2f× (直降%d%%)" % [hw_mult, disc_pct]) if disc_pct >= 24 else "0.72× 最高直降 36%", "active": disc_pct >= 24},
		]
		for tr_item in tier_rows:
			var is_act: bool = bool(tr_item["active"])
			var tr_box: PanelContainer = PanelContainer.new()
			tr_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if is_act else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_GREEN if is_act else ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 6))
			efv.add_child(tr_box)
			var thb2: HBoxContainer = HBoxContainer.new()
			tr_box.add_child(thb2)
			var tnl: Label = UiWidgets.make_label(("✓ " if is_act else "") + String(tr_item["name"]), 12, ThemeFactory.COL_GREEN_DARK if is_act else ThemeFactory.COL_TEXT_SUB, is_act)
			tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			thb2.add_child(tnl)
			thb2.add_child(UiWidgets.make_badge(String(tr_item["rate"]), ThemeFactory.COL_GREEN if is_act else ThemeFactory.COL_SURFACE_SOFT, Color.WHITE if is_act else ThemeFactory.COL_TEXT_SUB))
		var qc_wrap: PanelContainer = PanelContainer.new()
		qc_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if eng_cnt >= 1 else ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GREEN if eng_cnt >= 1 else ThemeFactory.COL_AMBER, 7, 1, 9, 5))
		efv.add_child(qc_wrap)
		var qc_lbl: Label = UiWidgets.make_label("品控工程师在编：%d 人（%s）" % [eng_cnt, "已达 OEM 接单品控标准" if eng_cnt >= 1 else "须招募至少 1 名研发工程师方可接单"], 12, ThemeFactory.COL_GREEN_DARK if eng_cnt >= 1 else ThemeFactory.COL_AMBER_HOVER, true)
		qc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		qc_wrap.add_child(qc_lbl)
		var bot_pad: Control = Control.new()
		bot_pad.custom_minimum_size = Vector2(0, 12)
		right_v.add_child(bot_pad)
	else:
		for hp in hw_prods:
			var hpid: int = int(hp["id"])
			var eff_c: int = int(OperationsSim.restock_unit_cost(state, hp)["unit_cost"])
			var ext_c: int = int(FactorySim.foundry_unit_cost(state, hp, af_id)["unit_cost"])
			var hc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if total_cap > 0 else ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE)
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
			if total_cap > 0:
				htv.add_child(UiWidgets.make_label("库存 %d · 自有工厂单价 ¥%d → 售价 ¥%d" % [int(hp["stock"]), eff_c, int(hp["sell_price"])], 11, ThemeFactory.COL_MUTED))
			else:
				htv.add_child(UiWidgets.make_label("库存 %d · %s单价 ¥%d → 售价 ¥%d" % [int(hp["stock"]), af_name.left(6), ext_c, int(hp["sell_price"])], 11, ThemeFactory.COL_MUTED))
			var hbr: HBoxContainer = HBoxContainer.new()
			hbr.add_theme_constant_override("separation", 8)
			hv.add_child(hbr)
			var bp_f: Dictionary = MarketSim.restock_batch_profile(state)
			var fq1: int = int(bp_f["fac_small"])
			var fq2: int = int(bp_f["fac_large"])
			if total_cap > 0:
				var b120: Button = Button.new()
				b120.text = "工厂排产 +%d" % fq1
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
					b240.text = "批量排产 +%d" % fq2
					ThemeFactory.style_ghost_button(b240, ThemeFactory.COL_TEAL)
					UiWidgets.apply_affordability(b240, state.cash, eff_c * fq2)
					b240.pressed.connect(func() -> void: on_action.call(FactorySim.produce_own_hardware(state, hpid, fq2), "cash"))
					hbr.add_child(b240)
				elif af_rem > 0:
					var ov_q: int = mini(int(active_foundry.get("batch_small", 40)), af_rem)
					var b_ov: Button = Button.new()
					b_ov.text = "委外补产 +%d" % ov_q
					b_ov.tooltip_text = "自有产能已满，临时委托【%s】补产（单价 ¥%d）" % [af_name, ext_c]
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
					b_ext1.tooltip_text = "本月【%s】代工配额已用尽（%s），可切换更高档代工厂或下月再产" % [af_name, ("该厂自身产能已接满" if int(active_foundry.get("own_remaining_cap", 0)) <= 0 else "共享外协池已用尽")]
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
