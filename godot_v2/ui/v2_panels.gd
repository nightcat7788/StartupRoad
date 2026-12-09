class_name V2Panels
extends RefCounted


# 实时单股 24 个月深海蓝彭博/沪深科创终端走势图（含持仓均价金虚线与时间轴）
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
		# 中国股市惯例：红涨绿跌（深底高对比霓虹柔色）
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
		var loan_rate_pct: float = float(EstateSim.protagonist_perk_info(state.protagonist_id).get("loan_rate", 0.0065)) * 100.0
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

	# IPO 敲钟上市 + 银行科技贷横条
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

	# 主体双栏：左可滚动全量挂牌行情列表（支持全部 20+ 只个股含本公司 IPO） + 右 走势图与交易下单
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
		art_frame.custom_minimum_size = Vector2(0, 134)
		art_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		art_frame.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#1C2421"), ThemeFactory.COL_AMBER, 12, 2, 2, 2, 6))
		box.add_child(art_frame)
		var tr: TextureRect = TextureRect.new()
		tr.texture = b_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art_frame.add_child(tr)

	var banner: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
	box.add_child(banner)
	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 5)
	banner.add_child(bv)
	var era_badge: PanelContainer = UiWidgets.make_badge("%d年%02d月 · 中关村时代号外" % [int(ev.get("year", state.year)), int(ev.get("month", state.month))], ThemeFactory.COL_AMBER, Color.WHITE)
	era_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bv.add_child(era_badge)
	var era_ttl: Label = UiWidgets.make_label(String(ev.get("title", "")), 19, ThemeFactory.COL_TEXT, true)
	era_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	era_ttl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(era_ttl)
	var dl: Label = UiWidgets.make_label(String(ev.get("desc", "")), 13, ThemeFactory.COL_TEXT_SUB)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		var mt_lbl: Label = UiWidgets.make_label(main_title, 14, ThemeFactory.COL_TEXT, true)
		mt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(mt_lbl)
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
			var wl1: Label = UiWidgets.make_label("⚠ " + String(aff_era.get("reason", "现金不足")), 11, ThemeFactory.COL_RED_DARK, true)
			wl1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wl1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dv.add_child(wl1)
		elif em_debt > 0:
			var wl2: Label = UiWidgets.make_label("当前现金 %s（不足部分自动转过桥贷 %s，避免破产）" % [ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.fmt_compact_money(em_debt)], 11, ThemeFactory.COL_AMBER_HOVER, true)
			wl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dv.add_child(wl2)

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
	box.add_child(UiWidgets.make_section_header("多槽位本地存档与自动双备份", "支持滚动自动双备份（最新自动档 + 上一轮备份）与 3 个独立手动存档槽，原子写盘防崩溃丢档"))

	# 顶部自动存档专属卡（slot=0 -> user://zgc_v2_autosave.json）
	var auto_meta: Dictionary = GameState.slot_meta(GameState.AUTOSAVE_PATH)
	var auto_ok: bool = bool(auto_meta.get("exists", false))
	var auto_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD if auto_ok else ThemeFactory.COL_BORDER, ThemeFactory.COL_AMBER_SOFT if auto_ok else ThemeFactory.COL_SURFACE_ALT)
	box.add_child(auto_c)
	var ahb: HBoxContainer = HBoxContainer.new()
	ahb.add_theme_constant_override("separation", 10)
	auto_c.add_child(ahb)
	var av: VBoxContainer = VBoxContainer.new()
	av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ahb.add_child(av)
	av.add_child(UiWidgets.make_label("最新自动存档 · %s" % (String(auto_meta.get("company_name", "自动备份")) if auto_ok else "尚无自动存档"), 15, ThemeFactory.COL_TEXT, true))
	var ats: String = String(auto_meta.get("saved_at", ""))
	var asub: String = "%s  ·  现金 %s%s%s" % [
		String(auto_meta.get("date", "")),
		ThemeFactory.fmt_money(int(auto_meta.get("cash", 0))),
		"  ·  已IPO" if bool(auto_meta.get("ipo", false)) else "",
		("  ·  保存于 %s" % ats) if not ats.is_empty() else "",
	] if auto_ok else "默认每月结算及关闭窗口/返回标题前自动存盘防丢档（可在【系统设置】调整频率）"
	var albl_sub: Label = UiWidgets.make_label(asub, 12, ThemeFactory.COL_MUTED)
	albl_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av.add_child(albl_sub)
	if state != null and not state.bankrupt:
		var b_as_now: Button = Button.new()
		b_as_now.text = "立即自动存盘"
		ThemeFactory.style_ghost_button(b_as_now, ThemeFactory.COL_GOLD)
		b_as_now.pressed.connect(func() -> void: on_save_slot.call(0))
		ahb.add_child(b_as_now)
	var b_auto: Button = Button.new()
	b_auto.text = "载入自动存档"
	b_auto.disabled = not auto_ok
	ThemeFactory.style_accent_button(b_auto, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
	b_auto.pressed.connect(func() -> void: on_load_slot.call(0))
	ahb.add_child(b_auto)

	# 上一轮自动滚动备份卡（slot=-1 -> user://zgc_v2_autosave_prev.json）
	var bak_meta: Dictionary = GameState.slot_meta(GameState.AUTOSAVE_BACKUP_PATH)
	if bool(bak_meta.get("exists", false)):
		var bak_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(bak_c)
		var bhb: HBoxContainer = HBoxContainer.new()
		bhb.add_theme_constant_override("separation", 10)
		bak_c.add_child(bhb)
		var bv: VBoxContainer = VBoxContainer.new()
		bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bhb.add_child(bv)
		bv.add_child(UiWidgets.make_label("上一轮自动备份 · %s" % String(bak_meta.get("company_name", "")), 14, ThemeFactory.COL_TEXT_SUB, true))
		var bts: String = String(bak_meta.get("saved_at", ""))
		bv.add_child(UiWidgets.make_label("%s  ·  现金 %s%s" % [
			String(bak_meta.get("date", "")),
			ThemeFactory.fmt_money(int(bak_meta.get("cash", 0))),
			("  ·  保存于 %s" % bts) if not bts.is_empty() else "",
		], 12, ThemeFactory.COL_MUTED))
		var b_bak: Button = Button.new()
		b_bak.text = "回退此备份"
		ThemeFactory.style_ghost_button(b_bak, ThemeFactory.COL_TEXT_SUB)
		b_bak.pressed.connect(func() -> void: on_load_slot.call(-1))
		bhb.add_child(b_bak)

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
		var ts_m: String = String(meta.get("saved_at", ""))
		var sub_s: String = "%s  ·  现金 %s%s%s" % [
			String(meta.get("date", "")),
			ThemeFactory.fmt_money(int(meta.get("cash", 0))),
			"  ·  已IPO上市" if bool(meta.get("ipo", false)) else "",
			("  ·  保存于 %s" % ts_m) if not ts_m.is_empty() else "",
		] if exists else "尚无存档记录"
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
static func _add_setting_divider(parent: VBoxContainer) -> void:
	var sep: ColorRect = ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color(ThemeFactory.COL_BORDER.r, ThemeFactory.COL_BORDER.g, ThemeFactory.COL_BORDER.b, 0.55)
	parent.add_child(sep)


static func _make_setting_card(parent: Control, title: String, subtitle: String = "") -> VBoxContainer:
	var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	var bar: ColorRect = ColorRect.new()
	bar.custom_minimum_size = Vector2(3, 15)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.color = ThemeFactory.COL_GOLD
	hdr.add_child(bar)
	hdr.add_child(UiWidgets.make_label(title, 14, ThemeFactory.COL_TEXT, true))
	if not subtitle.is_empty():
		var sub: Label = UiWidgets.make_label(subtitle, 11, ThemeFactory.COL_MUTED)
		sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hdr.add_child(sub)
	_add_setting_divider(vb)
	return vb


static func _add_setting_row(parent: VBoxContainer, title: String, hint: String, add_divider: bool) -> HBoxContainer:
	if add_divider:
		_add_setting_divider(parent)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.add_theme_constant_override("separation", 2)
	row.add_child(lv)
	lv.add_child(UiWidgets.make_label(title, 13, ThemeFactory.COL_TEXT, true))
	if not hint.is_empty():
		var hl: Label = UiWidgets.make_label(hint, 11, ThemeFactory.COL_MUTED)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(hl)
	var ctrl: HBoxContainer = HBoxContainer.new()
	ctrl.add_theme_constant_override("separation", 6)
	ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ctrl)
	return ctrl


static func render_settings(
	box: VBoxContainer,
	audio: AudioSynth,
	in_game: bool,
	on_sync_hud: Callable,
	on_replay_intro: Callable,
	on_return_title: Callable,
	on_quit_app: Callable,
	on_open_hof: Callable = Callable(),
	on_open_credits: Callable = Callable(),
	on_open_saves: Callable = Callable()
) -> void:
	var is_mobile_s: bool = OS.has_feature("mobile")
	var cols_wrap: Control = null
	var col_left: VBoxContainer = box
	var col_right: VBoxContainer = box
	if not is_mobile_s:
		var top_cols: HBoxContainer = HBoxContainer.new()
		top_cols.add_theme_constant_override("separation", 10)
		box.add_child(top_cols)
		col_left = VBoxContainer.new()
		col_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_left.add_theme_constant_override("separation", 10)
		top_cols.add_child(col_left)
		col_right = VBoxContainer.new()
		col_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_right.add_theme_constant_override("separation", 10)
		top_cols.add_child(col_right)
		cols_wrap = top_cols
	var _unused_cw: Control = cols_wrap

	# 1. 显示与画面（左栏）
	var disp_v: VBoxContainer = _make_setting_card(col_left, "显示与画面", "窗口、缩放、3D 画质与昼夜天光")
	var disp_has_row: bool = false

	if not is_mobile_s:
		var wm_ctrl: HBoxContainer = _add_setting_row(disp_v, "窗口显示模式", "切换窗口化、无边框全屏或独占全屏", disp_has_row)
		disp_has_row = true
		var cur_wm: String = audio.window_mode if audio != null else "windowed"
		for wm_it in [
			{"k": "windowed", "t": "窗口化", "w": 62},
			{"k": "borderless", "t": "无边框全屏", "w": 86},
			{"k": "fullscreen", "t": "独占全屏", "w": 74},
		]:
			var wm_k: String = String(wm_it["k"])
			var b_wm: Button = Button.new()
			b_wm.text = String(wm_it["t"])
			b_wm.custom_minimum_size = Vector2(int(wm_it["w"]), 28)
			ThemeFactory.style_role_button(b_wm, "navy" if cur_wm == wm_k else "secondary", 7)
			b_wm.pressed.connect(func() -> void:
				if audio != null:
					audio.set_window_mode(wm_k)
				on_sync_hud.call()
			)
			wm_ctrl.add_child(b_wm)

	var sc_ctrl: HBoxContainer = _add_setting_row(disp_v, "界面文字缩放", "2K / 4K 高分屏或小屏设备可按需调整", disp_has_row)
	disp_has_row = true
	var cur_sc: float = audio.ui_scale if audio != null else 1.0
	for sc_it in [
		{"v": 0.90, "t": "90%", "w": 46},
		{"v": 1.00, "t": "100%(推荐)", "w": 84},
		{"v": 1.15, "t": "115%", "w": 50},
		{"v": 1.30, "t": "130%", "w": 50},
	]:
		var sc_v: float = float(sc_it["v"])
		var is_sc_cur: bool = absf(cur_sc - sc_v) < 0.04
		var b_sc: Button = Button.new()
		b_sc.text = String(sc_it["t"])
		b_sc.custom_minimum_size = Vector2(int(sc_it["w"]), 28)
		ThemeFactory.style_role_button(b_sc, "navy" if is_sc_cur else "secondary", 7)
		b_sc.pressed.connect(func() -> void:
			if audio != null:
				audio.set_ui_scale(sc_v)
			on_sync_hud.call()
		)
		sc_ctrl.add_child(b_sc)

	var gq_ctrl: HBoxContainer = _add_setting_row(disp_v, "3D 沙盘画质", "轻薄本核显可切「流畅」关阴影", true)
	var cur_gq: String = audio.graphics_quality if audio != null else "high"
	for gq_it in [
		{"k": "low", "t": "流畅(核显)", "w": 82},
		{"k": "medium", "t": "标准", "w": 52},
		{"k": "high", "t": "高清(推荐)", "w": 84},
	]:
		var gq_k: String = String(gq_it["k"])
		var b_gq: Button = Button.new()
		b_gq.text = String(gq_it["t"])
		b_gq.custom_minimum_size = Vector2(int(gq_it["w"]), 28)
		ThemeFactory.style_role_button(b_gq, "navy" if cur_gq == gq_k else "secondary", 7)
		b_gq.pressed.connect(func() -> void:
			if audio != null:
				audio.set_graphics_quality(gq_k)
			on_sync_hud.call()
		)
		gq_ctrl.add_child(b_gq)

	var sky_ctrl: HBoxContainer = _add_setting_row(disp_v, "城市天空昼夜", "默认跟随系统时间流转昼夜", true)
	var cur_sky: String = audio.sky_mode if audio != null else "auto"
	for sk_it in [
		{"k": "auto", "t": "自动(系统时间)", "w": 100},
		{"k": "day", "t": "白昼", "w": 46},
		{"k": "dusk", "t": "黄昏", "w": 46},
		{"k": "night", "t": "夜景", "w": 46},
	]:
		var sk_k: String = String(sk_it["k"])
		var b_sk: Button = Button.new()
		b_sk.text = String(sk_it["t"])
		b_sk.custom_minimum_size = Vector2(int(sk_it["w"]), 28)
		ThemeFactory.style_role_button(b_sk, "navy" if cur_sky == sk_k else "secondary", 7)
		b_sk.pressed.connect(func() -> void:
			if audio != null:
				audio.set_sky_mode(sk_k)
			on_sync_hud.call()
		)
		sky_ctrl.add_child(b_sk)

	# 2. 音频与音量（右栏上部）
	var av: VBoxContainer = _make_setting_card(col_right, "音频与音量", "四时代背景乐与交互音效")
	var r_bgm: HBoxContainer = HBoxContainer.new()
	r_bgm.add_theme_constant_override("separation", 8)
	av.add_child(r_bgm)
	var bm_lbl: Label = UiWidgets.make_label("背景音乐（BGM）", 13, ThemeFactory.COL_TEXT, true)
	bm_lbl.custom_minimum_size = Vector2(114, 0)
	r_bgm.add_child(bm_lbl)
	var b_bm: Button = Button.new()
	var bm_off: bool = audio != null and audio.bgm_muted
	b_bm.text = "音乐关" if bm_off else "音乐开"
	b_bm.custom_minimum_size = Vector2(70, 28)
	ThemeFactory.style_role_button(b_bm, "danger" if bm_off else "navy", 7)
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
	s_bgm.modulate.a = 0.42 if bm_off else 1.0
	r_bgm.add_child(s_bgm)
	var v_bgm: Label = UiWidgets.make_label("%d%%" % int(s_bgm.value), 12, ThemeFactory.COL_MUTED if bm_off else ThemeFactory.COL_TEXT, true)
	v_bgm.custom_minimum_size = Vector2(38, 0)
	v_bgm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r_bgm.add_child(v_bgm)
	s_bgm.value_changed.connect(func(val: float) -> void:
		if is_instance_valid(v_bgm):
			v_bgm.text = "%d%%" % int(val)
		if audio != null:
			audio.set_bgm_volume(val / 100.0, false)
	)
	s_bgm.drag_ended.connect(func(_changed: bool) -> void:
		if audio != null and DisplayServer.get_name() != "headless":
			audio.save_settings()
	)

	_add_setting_divider(av)
	var r_sfx: HBoxContainer = HBoxContainer.new()
	r_sfx.add_theme_constant_override("separation", 8)
	av.add_child(r_sfx)
	var sx_lbl: Label = UiWidgets.make_label("交互音效（SFX）", 13, ThemeFactory.COL_TEXT, true)
	sx_lbl.custom_minimum_size = Vector2(114, 0)
	r_sfx.add_child(sx_lbl)
	var b_sx: Button = Button.new()
	var sx_off: bool = audio != null and audio.sfx_muted
	b_sx.text = "音效关" if sx_off else "音效开"
	b_sx.custom_minimum_size = Vector2(70, 28)
	ThemeFactory.style_role_button(b_sx, "danger" if sx_off else "navy", 7)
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
	s_sfx.modulate.a = 0.42 if sx_off else 1.0
	r_sfx.add_child(s_sfx)
	var v_sfx: Label = UiWidgets.make_label("%d%%" % int(s_sfx.value), 12, ThemeFactory.COL_MUTED if sx_off else ThemeFactory.COL_TEXT, true)
	v_sfx.custom_minimum_size = Vector2(38, 0)
	v_sfx.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r_sfx.add_child(v_sfx)
	s_sfx.value_changed.connect(func(val: float) -> void:
		if is_instance_valid(v_sfx):
			v_sfx.text = "%d%%" % int(val)
		if audio != null:
			audio.set_sfx_volume(val / 100.0, false)
			audio.play_sfx("click")
	)
	s_sfx.drag_ended.connect(func(_changed: bool) -> void:
		if audio != null and DisplayServer.get_name() != "headless":
			audio.save_settings()
	)

	# 3. 存档与提醒（右栏下部）
	var ver_s: String = String(ProjectSettings.get_setting("application/config/version", "2.7.0"))
	var save_v: VBoxContainer = _make_setting_card(col_right, "存档与提醒", "v%s · %s" % [ver_s, PlatformBridge.get_platform_summary()])

	var sv_ctrl: HBoxContainer = _add_setting_row(save_v, "手动存读档与目录", "3 槽位手动存读（F5 快存）+ 双备份", false)
	if in_game and on_open_saves.is_valid():
		var b_sv: Button = UiWidgets.make_icon_button("存档 / 读档（F5）", "save")
		b_sv.custom_minimum_size = Vector2(142, 28)
		ThemeFactory.style_role_button(b_sv, "gold", 7)
		b_sv.pressed.connect(on_open_saves)
		sv_ctrl.add_child(b_sv)
	var b_dir: Button = Button.new()
	b_dir.text = "打开存档与日志目录"
	b_dir.custom_minimum_size = Vector2(138, 28)
	ThemeFactory.style_ghost_button(b_dir, ThemeFactory.COL_PRIMARY, 7)
	b_dir.pressed.connect(func() -> void:
		if DisplayServer.get_name() != "headless":
			OS.shell_open(ProjectSettings.globalize_path("user://"))
	)
	sv_ctrl.add_child(b_dir)

	var as_ctrl: HBoxContainer = _add_setting_row(save_v, "自动存盘频率", "双备份滚动防丢档，退出前自动存盘", true)
	var cur_iv: int = (audio.auto_save_interval_months if audio.auto_save_enabled else 0) if audio != null else 1
	for as_it in [
		{"iv": 1, "t": "每月(推荐)", "w": 84},
		{"iv": 3, "t": "每季", "w": 46},
		{"iv": 12, "t": "每年", "w": 46},
		{"iv": 0, "t": "关闭", "w": 46},
	]:
		var iv_val: int = int(as_it["iv"])
		var b_as_i: Button = Button.new()
		b_as_i.text = String(as_it["t"])
		b_as_i.custom_minimum_size = Vector2(int(as_it["w"]), 28)
		ThemeFactory.style_role_button(b_as_i, "navy" if cur_iv == iv_val else "secondary", 7)
		b_as_i.pressed.connect(func() -> void:
			if audio != null:
				audio.set_auto_save_interval(iv_val)
			on_sync_hud.call()
		)
		as_ctrl.add_child(b_as_i)

	var pop_ctrl: HBoxContainer = _add_setting_row(save_v, "月度商报与弹框", "控制商报、警报与新品自动弹出", true)
	var cur_pm: String = audio.popup_notice_mode if audio != null else "all"
	for pm_it in [
		{"k": "all", "t": "每月商报+重要快报(推荐)", "w": 164},
		{"k": "launch_only", "t": "仅自研发布", "w": 84},
	]:
		var pm_k: String = String(pm_it["k"])
		var b_pm: Button = Button.new()
		b_pm.text = String(pm_it["t"])
		b_pm.custom_minimum_size = Vector2(int(pm_it["w"]), 28)
		ThemeFactory.style_role_button(b_pm, "navy" if cur_pm == pm_k else "secondary", 7)
		b_pm.pressed.connect(func() -> void:
			if audio != null:
				audio.set_popup_notice_mode(pm_k)
			on_sync_hud.call()
		)
		pop_ctrl.add_child(b_pm)

	# 4. 快捷键与系统操作（底部紧凑一卡收束）
	var act_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
	box.add_child(act_card)
	var act_v: VBoxContainer = VBoxContainer.new()
	act_v.add_theme_constant_override("separation", 8)
	act_card.add_child(act_v)
	var hk_lbl: Label = UiWidgets.make_label("键盘快捷键指南：1–5 视图 · Tab 切地图/总部 · Space / Shift+Space 推进 1/3 月 · N 商报 · R 月报 · T 人才 · B 股市 · D 商战 · H 观景 · F5 快存 · Esc 关闭", 11, ThemeFactory.COL_MUTED)
	hk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	act_v.add_child(hk_lbl)
	_add_setting_divider(act_v)
	var act_h: HBoxContainer = HBoxContainer.new()
	act_h.add_theme_constant_override("separation", 8)
	act_v.add_child(act_h)
	var b_intro2: Button = Button.new()
	b_intro2.text = "重播开场历史画卷"
	b_intro2.custom_minimum_size = Vector2(134, 34)
	ThemeFactory.style_ghost_button(b_intro2, ThemeFactory.COL_GOLD_DARK, 7)
	b_intro2.pressed.connect(on_replay_intro)
	act_h.add_child(b_intro2)
	if on_open_hof.is_valid():
		var b_hof2: Button = Button.new()
		b_hof2.text = "创业名人堂"
		b_hof2.custom_minimum_size = Vector2(96, 34)
		ThemeFactory.style_ghost_button(b_hof2, ThemeFactory.COL_GOLD_DARK, 7)
		b_hof2.pressed.connect(on_open_hof)
		act_h.add_child(b_hof2)
	if on_open_credits.is_valid():
		var b_cred2: Button = Button.new()
		b_cred2.text = "关于致谢"
		b_cred2.custom_minimum_size = Vector2(84, 34)
		ThemeFactory.style_ghost_button(b_cred2, ThemeFactory.COL_PRIMARY, 7)
		b_cred2.pressed.connect(on_open_credits)
		act_h.add_child(b_cred2)
	var sp_q: Control = Control.new()
	sp_q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_h.add_child(sp_q)
	if in_game:
		var b_title: Button = Button.new()
		b_title.text = "返回标题界面"
		b_title.custom_minimum_size = Vector2(114, 34)
		ThemeFactory.style_ghost_button(b_title, ThemeFactory.COL_PRIMARY, 7)
		b_title.pressed.connect(on_return_title)
		act_h.add_child(b_title)
	var b_quit: Button = Button.new()
	b_quit.text = "退出游戏到桌面"
	b_quit.custom_minimum_size = Vector2(126, 34)
	ThemeFactory.style_accent_button(b_quit, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED, Color.WHITE, 7)
	b_quit.pressed.connect(on_quit_app)
	act_h.add_child(b_quit)


# ==============================================================================
# 5. 中关村名人堂终局评价殿堂
# ==============================================================================
static func render_ending(box: VBoxContainer, state: GameState, data: DataLoader, on_restart: Callable, on_continue: Callable, on_open_hof: Callable = Callable()) -> void:
	var ev: Dictionary = ProgressionSim.evaluate_final_score(state, data)
	var sky_tex: Texture2D = ThemeFactory.get_title_key_art_tex()
	if sky_tex != null:
		var sky_card: PanelContainer = PanelContainer.new()
		sky_card.custom_minimum_size = Vector2(0, 62)
		sky_card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		sky_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#1C2421"), ThemeFactory.COL_AMBER, 14, 2, 0, 0, 5))
		box.add_child(sky_card)
		var str_r: TextureRect = TextureRect.new()
		str_r.texture = sky_tex
		str_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		str_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		str_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		sky_card.add_child(str_r)

	var hero: PanelContainer = PanelContainer.new()
	hero.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER, 14, 1, 14, 8, 4))
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero.add_child(hh)

	var gbox: PanelContainer = PanelContainer.new()
	gbox.custom_minimum_size = Vector2(78, 78)
	gbox.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_HOVER, Color.WHITE, 16, 3, 0, 0, 6))
	hh.add_child(gbox)
	var gl: Label = UiWidgets.make_label(String(ev["grade"]), 34, Color.WHITE, true)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gbox.add_child(gl)

	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 3)
	hh.add_child(tv)
	var title_h_e: HBoxContainer = HBoxContainer.new()
	title_h_e.add_theme_constant_override("separation", 8)
	tv.add_child(title_h_e)
	title_h_e.add_child(UiWidgets.make_label("%s · %s" % [state.company_name, String(ev["rank_title"])], 18, ThemeFactory.COL_TEXT, true))
	var arch_s: String = String(ev.get("archetype_tag", ""))
	if not arch_s.is_empty():
		title_h_e.add_child(UiWidgets.make_badge("流派 · " + arch_s, ThemeFactory.COL_PRIMARY, Color.WHITE))
	var score_line: String = "经营历程：%s（共 %d 年） · 综合得分 %d / %d" % [
		state.date_string(), int(ev["years_played"]), int(ev["score"]), int(ev.get("score_max", ProgressionSim.SCORE_MAX)),
	]
	# 破产局说明分数折算，避免「97 分却判 D」看起来像 bug
	if state.bankrupt and int(ev.get("raw_score", int(ev["score"]))) > int(ev["score"]):
		score_line += "（破产折算前 %d 分）" % int(ev["raw_score"])
	tv.add_child(UiWidgets.make_label(score_line, 12, ThemeFactory.COL_AMBER_HOVER, true))
	var ep_txt: String = String(ev.get("epilogue", ""))
	var full_cmt: String = String(ev["comment"]) + ((" " + ep_txt) if not ep_txt.is_empty() else "")
	var cl: Label = UiWidgets.make_label(full_cmt, 11, ThemeFactory.COL_TEXT_SUB)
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

	if not state.chronicle.is_empty():
		var chr_card: PanelContainer = PanelContainer.new()
		chr_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 10, 1, 10, 6))
		box.add_child(chr_card)
		var chv: VBoxContainer = VBoxContainer.new()
		chv.add_theme_constant_override("separation", 3)
		chr_card.add_child(chv)
		chv.add_child(UiWidgets.make_label("企业创业编年史高光（共记录 %d 项大事）" % state.chronicle.size(), 11, ThemeFactory.COL_PRIMARY_HOVER, true))
		var chr_parts: Array = []
		for ci_e in range(mini(4, state.chronicle.size())):
			var ce: Dictionary = state.chronicle[ci_e]
			chr_parts.append("%s【%s】%s" % [String(ce.get("date", "")), String(ce.get("tag", "")), String(ce.get("text", ""))])
		var cl_chr: Label = UiWidgets.make_label("  ·  ".join(chr_parts), 11, ThemeFactory.COL_TEXT_SUB)
		cl_chr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		chv.add_child(cl_chr)

	var brow: HBoxContainer = HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	box.add_child(brow)
	if not state.bankrupt and not state.completed_43_years:
		var bc: Button = Button.new()
		bc.text = "返回中关村继续经营"
		bc.custom_minimum_size = Vector2(180, 40)
		ThemeFactory.style_ghost_button(bc, ThemeFactory.COL_PRIMARY)
		bc.pressed.connect(on_continue)
		brow.add_child(bc)
	if on_open_hof.is_valid():
		var bhof: Button = Button.new()
		bhof.text = "查看名人堂荣耀榜"
		bhof.custom_minimum_size = Vector2(168, 40)
		ThemeFactory.style_ghost_button(bhof, ThemeFactory.COL_GOLD_DARK)
		bhof.pressed.connect(on_open_hof)
		brow.add_child(bhof)
	var br: Button = Button.new()
	br.text = "开启新一局中关村传奇"
	br.custom_minimum_size = Vector2(220, 44)
	ThemeFactory.style_role_button(br, "gold")
	br.add_theme_font_size_override("font_size", 16)
	br.add_theme_font_override("font", ThemeFactory.get_bold_font())
	br.pressed.connect(on_restart)
	brow.add_child(br)
	var end_pad: Control = Control.new()
	end_pad.custom_minimum_size = Vector2(0, 8)
	box.add_child(end_pad)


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
		_render_hot_products_board(rv, _data, ed_year, true)
		var sp_note_txt: String = "注：沪深交易所筹建中，1990年12月 开市后此栏将切换为【科创股市龙虎榜】。" if not StockSim.is_market_open(state) else "注：本期为行业并购/要闻特刊，完整行情请查阅顶部【科创股市】。"
		var sp_lbl: Label = UiWidgets.make_label(sp_note_txt, 10, Color("#635950"))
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
	var ev_kind: String = String(ev.get("kind", ""))
	var is_crisis: bool = ev_kind == "poach_crisis"
	var is_rival_bid: bool = ev_kind == "rival_product_bid"
	var is_visitor: bool = ev_kind.begins_with("visitor_") or int(ev.get("staff_id", -1)) < 0
	var accent: Color = ThemeFactory.COL_RED if is_crisis else (ThemeFactory.COL_AMBER if is_rival_bid else ThemeFactory.COL_PRIMARY)

	var hero_card: PanelContainer = UiWidgets.make_card(accent, ThemeFactory.COL_RED_SOFT if is_crisis else (ThemeFactory.COL_AMBER_SOFT if is_rival_bid else ThemeFactory.COL_PRIMARY_SOFT))
	box.add_child(hero_card)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero_card.add_child(hh)

	hh.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(member), 80, accent, 14))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 6)
	hh.add_child(hv)

	var ttl_l: Label = UiWidgets.make_label(String(ev.get("title", "员工汇报")), 16, ThemeFactory.COL_TEXT, true)
	ttl_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(ttl_l)

	var meta_flow: HFlowContainer = HFlowContainer.new()
	meta_flow.add_theme_constant_override("h_separation", 8)
	meta_flow.add_theme_constant_override("v_separation", 4)
	hv.add_child(meta_flow)
	if is_rival_bid:
		meta_flow.add_child(UiWidgets.make_badge("友商掌门 · 代理与版权洽购", ThemeFactory.COL_AMBER, Color.WHITE))
		meta_flow.add_child(UiWidgets.make_badge("当前现金 %s" % ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.COL_SURFACE, ThemeFactory.COL_TEXT_SUB))
	elif is_visitor:
		meta_flow.add_child(UiWidgets.make_badge(NpcEventSim.personality_tag(member), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		meta_flow.add_child(UiWidgets.make_badge("外部商界贵宾 · 会客室洽谈", ThemeFactory.COL_SURFACE, ThemeFactory.COL_TEXT_SUB))
		meta_flow.add_child(UiWidgets.make_badge("当前现金 %s" % ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.COL_SURFACE, ThemeFactory.COL_TEXT_SUB))
	else:
		meta_flow.add_child(UiWidgets.make_badge(NpcEventSim.personality_tag(member), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		var st_lbl: Label = UiWidgets.make_label("技术 %d · 商务 %d · 忠诚 %d · 月薪 ¥%d" % [
			int(member.get("tech_skill", 65)),
			int(member.get("biz_skill", 65)),
			int(member.get("loyalty", 75)),
			int(member.get("monthly_salary", 600)),
		], 12, ThemeFactory.COL_MUTED, true)
		st_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		meta_flow.add_child(st_lbl)

	var dlg_box: PanelContainer = PanelContainer.new()
	dlg_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlg_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FFFDF7"), ThemeFactory.COL_CARD_BORDER, 10, 1, 12, 7))
	hv.add_child(dlg_box)
	var dlg_s: String = String(ev.get("dialogue", "")).strip_edges().trim_prefix("\"").trim_suffix("\"").trim_prefix("“").trim_suffix("”")
	var dlg: Label = UiWidgets.make_label("「%s」" % dlg_s, 13, ThemeFactory.COL_TEXT)
	dlg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_box.add_child(dlg)

	var choices: Array = ev.get("choices", [])
	var has_free_ch: bool = false
	for chk0 in choices:
		if int((chk0 as Dictionary).get("cost", 0)) <= 0:
			has_free_ch = true
			break
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var cc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if i == 0 else (ThemeFactory.COL_AMBER if (is_rival_bid and i == 1) else ThemeFactory.COL_BORDER), ThemeFactory.COL_SURFACE)
		box.add_child(cc)
		var ch_h: HBoxContainer = HBoxContainer.new()
		ch_h.add_theme_constant_override("separation", 12)
		cc.add_child(ch_h)
		var cv: VBoxContainer = VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 3)
		ch_h.add_child(cv)
		var clbl: Label = UiWidgets.make_label(String(ch.get("label", "方案")), 14, ThemeFactory.COL_TEXT, true)
		clbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(clbl)
		var cd: Label = UiWidgets.make_label(String(ch.get("desc", "")), 12, ThemeFactory.COL_MUTED)
		cd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(cd)

		var ch_cost: int = int(ch.get("cost", 0))
		var btn: Button = Button.new()
		btn.text = "拍板执行 →"
		btn.custom_minimum_size = Vector2(122, 38)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if i == 0:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		elif is_rival_bid and i == 1:
			ThemeFactory.style_accent_button(btn, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
		else:
			ThemeFactory.style_role_button(btn, "navy")
		if ch_cost > 0 and has_free_ch:
			UiWidgets.apply_affordability(btn, state.cash, ch_cost)
		if not btn.disabled:
			UiWidgets.attach_button_juice(btn)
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

	var c_din: int = NpcEventSim.staff_dinner_cost(state)
	var c_mis: int = NpcEventSim.staff_mission_cost(state)
	var c_mis_s: String = ThemeFactory.fmt_money(c_mis)
	var mission_desc: String = "批 %s 攻坚补贴：主力研发进度立刻 +11%% 且技术 +1！" % c_mis_s if room_s == "lab" else ("批 %s 跑单费：立刻带回 1 张 1.12× 溢价大客户订单！" % c_mis_s if room_s == "sales" else "批 %s 内务统筹费：全员忠诚 +3、公司声望 +2！" % c_mis_s)
	var c_trn: int = NpcEventSim.train_cost(state)
	var room_mis_used: bool = int(state.mission_used_turns.get(String(member.get("room", "lab")), -99)) == state.turn_index
	var acts: Array = [
		{"id": "heart_talk", "title": "深入谈心 · 共话蓝图", "cost_val": 0, "cost": "免费 · 推荐", "desc": "倾听员工心声，忠诚 +6~10、默契 +12，有概率激发额外研发/口碑灵感。", "btn": "促膝长谈", "col": Color("#6D28D9"), "primary": true, "lock": chatted},
		{"id": "dinner_bonus", "title": "海淀涮羊肉 + 绩效红包", "cost_val": c_din, "cost": ThemeFactory.fmt_money(c_din), "desc": "拉近干群关系最快途径：忠诚大涨 +16、默契 +18，加速解锁创业合伙人！", "btn": "请客发红包", "col": ThemeFactory.COL_AMBER_HOVER, "primary": false, "lock": chatted},
		{"id": "assign_mission", "title": "委派专项攻坚任务", "cost_val": c_mis, "cost": ThemeFactory.fmt_money(c_mis), "desc": mission_desc + "（每部门每月限 1 次）", "btn": "下达攻坚令", "col": ThemeFactory.COL_GREEN_DARK, "primary": false, "lock": chatted or room_mis_used},
		{"id": "train", "title": "中关村夜校专项进修", "cost_val": c_trn, "cost": ThemeFactory.fmt_money(c_trn), "desc": "系统化进修提升核心专业能力 +4、忠诚 +6（独立于本月谈话次数）。", "btn": "安排进修", "col": ThemeFactory.COL_PRIMARY, "primary": false, "lock": int(member.get("last_trained_turn", -99)) == state.turn_index},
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
			if int(ac["cost_val"]) > 0:
				UiWidgets.apply_affordability(b, state.cash, int(ac["cost_val"]))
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

	var c_bf: int = RivalrySim.current_befriend_cost(state)
	var c_pr: int = NpcEventSim.rival_promo_cost(state)
	var c_lc: int = NpcEventSim.rival_license_cost(state)
	var r_acts: Array = [
		{"id": "befriend", "title": "海淀茶话会 · 把酒结盟", "cost_val": c_bf, "cost": ThemeFactory.fmt_money(c_bf), "desc": "诚意拜访改善关系 +32、公司声望 +2，是打通渠道联促与专利合作的前提。", "btn": "设宴结盟", "col": ThemeFactory.COL_GREEN_DARK},
		{"id": "joint_promo", "title": "渠道互换 · 联合促销", "cost_val": c_pr, "cost": "%s (需关系≥20)" % ThemeFactory.fmt_compact_money(c_pr), "desc": "共享双方中关村专卖客流：未来 2 个月全渠道销量 +15%，关系再 +8！", "btn": "签署联促", "col": ThemeFactory.COL_PRIMARY},
		{"id": "patent_license", "title": "合法技术专利授权", "cost_val": c_lc, "cost": "%s (需关系≥10)" % ThemeFactory.fmt_compact_money(c_lc), "desc": "走白道合法购买底层专利：主力在研项目进度立刻 +24%，零诉讼风险！", "btn": "洽购专利", "col": ThemeFactory.COL_PURPLE},
		{"id": "pressure_clash", "title": "媒体喊话 · 正面叫板", "cost_val": 0, "cost": "免费 (关系−22)", "desc": "实力占优时震慑对手夺取声望 +3；若对手更强则可能反遭舆论反噬。", "btn": "公开叫板", "col": ThemeFactory.COL_RED_DARK},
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
		if int(ra["cost_val"]) > 0:
			UiWidgets.apply_affordability(rb, state.cash, int(ra["cost_val"]))
		var raid: String = String(ra["id"])
		rb.pressed.connect(func() -> void: on_action.call(NpcEventSim.interact_with_rival(state, rival_id, raid), "fanfare"))
		rvv.add_child(rb)

	# 该友商在售新品列表：支持直接洽谈代理分销或单品版权收购
	var rv_prods: Array = []
	for rp_it in state.rival_products:
		if int((rp_it as Dictionary).get("rival_id", -1)) == rival_id:
			rv_prods.append(rp_it)
	box.add_child(UiWidgets.make_section_header(
		"%s 在售新品 · 代理与单品版权收购（%d 款）" % [String(rv["name"]), rv_prods.size()],
		"关系友好(≥25)享进货 94 折、授权费 8 折与版权收购 88 折；买断产品后将直接并入我方自主产品线"
	))
	if rv_prods.is_empty():
		var emp_rp: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(emp_rp)
		emp_rp.add_child(UiWidgets.make_label("该公司当前暂无在售独立新品（亦可在【卖场 → 友商新品】查看全村其他友商产品）。", 12, ThemeFactory.COL_MUTED))
	else:
		var max_ag_ri: int = EstateSim.max_agency_slots(state)
		var full_ag_ri: bool = state.agencies.size() >= max_ag_ri
		for raw_rp2 in rv_prods:
			var rp2: Dictionary = raw_rp2 as Dictionary
			var rpid2: int = int(rp2.get("id", -1))
			var t2: Dictionary = MarketSim.rival_product_terms(state, data, rp2)
			var signed2: bool = bool(t2["is_signed"])
			var blocked2: bool = bool(t2["agency_blocked_hostile"])
			var ag_tot2: int = int(t2["agency_total"])
			var buy2: int = int(t2["buyout_price"])
			var rpc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if signed2 else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_GREEN_SOFT if signed2 else ThemeFactory.COL_SURFACE)
			box.add_child(rpc)
			var rph: HBoxContainer = HBoxContainer.new()
			rph.add_theme_constant_override("separation", 10)
			rpc.add_child(rph)
			rph.add_child(UiWidgets.make_product_thumb(int(rp2.get("category_id", 0)), 44, ThemeFactory.COL_SURFACE_ALT))
			var rpv: VBoxContainer = VBoxContainer.new()
			rpv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rpv.add_theme_constant_override("separation", 2)
			rph.add_child(rpv)
			rpv.add_child(UiWidgets.make_label("%s（%s · 评分 %d）" % [String(rp2.get("name", "")), String(t2["cat_name"]).split("/")[0], int(rp2.get("quality", 60))], 13, ThemeFactory.COL_TEXT, true))
			rpv.add_child(UiWidgets.make_label("进价 ¥%d → 零售 ¥%d · 授权费 %s · 版权买断价 %s" % [int(t2["cost_price"]), int(t2["retail_price"]), ThemeFactory.fmt_compact_money(int(t2["sign_fee"])), ThemeFactory.fmt_compact_money(buy2)], 11, ThemeFactory.COL_MUTED))
			var rpa: HFlowContainer = HFlowContainer.new()
			rpa.add_theme_constant_override("h_separation", 6)
			rpa.add_theme_constant_override("v_separation", 6)
			rph.add_child(rpa)
			var b_ag2: Button = Button.new()
			b_ag2.custom_minimum_size = Vector2(138, 30)
			if signed2:
				b_ag2.text = "已代理在售"
				b_ag2.disabled = true
			elif blocked2:
				b_ag2.text = "敌对拒签(需缓和)"
				b_ag2.disabled = true
			elif full_ag_ri:
				b_ag2.text = "卖场柜位已满"
				b_ag2.disabled = true
			else:
				b_ag2.text = "代理 (%s)" % ThemeFactory.fmt_compact_money(ag_tot2)
				ThemeFactory.style_accent_button(b_ag2, Color("#0F766E"), Color("#0D9488"), Color.WHITE, 8)
				UiWidgets.apply_affordability(b_ag2, state.cash, ag_tot2)
				var cap_rpid_a: int = rpid2
				b_ag2.pressed.connect(func() -> void: on_action.call(MarketSim.sign_rival_product_agency(state, data, cap_rpid_a), "cash"))
			rpa.add_child(b_ag2)
			var b_buy2: Button = Button.new()
			b_buy2.text = "收购版权 (%s)" % ThemeFactory.fmt_compact_money(buy2)
			b_buy2.custom_minimum_size = Vector2(138, 30)
			ThemeFactory.style_accent_button(b_buy2, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 8)
			UiWidgets.apply_affordability(b_buy2, state.cash, buy2)
			var cap_rpid_b: int = rpid2
			b_buy2.pressed.connect(func() -> void: on_action.call(MarketSim.acquire_rival_product(state, data, cap_rpid_b), "fanfare"))
			rpa.add_child(b_buy2)


# ==============================================================================
# 10. 生产工厂 · 自有硬件量产车间与中关村硬件 OEM 代工中心
# ==============================================================================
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

	# 工厂产线状态条或外部代工起步 + 建厂引导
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

	# 双列核心车间：左【中关村硬件 OEM 代工委托大厅】 + 右【自有硬件量产排产】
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

	# 外部合作代工厂选择卡（无自有工厂时主展示；已有工厂且余量吃紧时也可切换作溢出代工）
	if total_cap <= 0 or avail_cap < 100:
		var ext_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER if total_cap <= 0 else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		right_v.add_child(ext_card)
		var ext_v: VBoxContainer = VBoxContainer.new()
		ext_v.add_theme_constant_override("separation", 5)
		ext_card.add_child(ext_v)
		ext_v.add_child(UiWidgets.make_label("外部合作代工厂（点击切换委产厂）", 12, ThemeFactory.COL_TEXT, true))
		# 外协总池说明：共享月产能上限 = 最高已解锁档产能，各厂另有自身接单上限
		var pool_cap_n: int = FactorySim.shared_outsource_pool_cap(state)
		var pool_used_n: int = state.outsource_used_this_month
		ext_v.add_child(UiWidgets.make_label("共享外协月产能池 %d 台（已用 %d · 剩 %d）· 各厂另有自身接单上限" % [pool_cap_n, pool_used_n, maxi(0, pool_cap_n - pool_used_n)], 10, ThemeFactory.COL_TEXT_SUB))
		for ef in ext_foundries:
			var ef_id: String = String(ef["id"])
			var ef_unlk: bool = bool(ef["unlocked"])
			var is_sel_ef: bool = (ef_id == af_id)
			var b_ef: Button = Button.new()
			b_ef.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b_ef.custom_minimum_size = Vector2(0, 32)
			b_ef.add_theme_font_size_override("font_size", 11)
			if ef_unlk:
				# 真实剩余 = min(该厂自身剩余, 共享池剩余)；并标出瓶颈来源，避免玩家误以为额度凭空消失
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
			else:
				b_ef.text = "🔒 %s · +%d%%（需声望 %d）" % [String(ef["name"]), int(ef["markup_pct"]), int(ef["min_rep"])]
				b_ef.disabled = true
				ThemeFactory.style_ghost_button(b_ef, ThemeFactory.COL_MUTED, 7)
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


# ==============================================================================
# 10. 自研新品发布喜报专享弹窗（含三维评分、媒体首评、规格参数与一键办发布会）
# ==============================================================================
static func render_product_launch(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	payload: Dictionary,
	on_action: Callable,
	on_open_panel: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	var prod_id: int = int(payload.get("product_id", -1))
	var prod: Dictionary = {}
	for op in state.own_products:
		if int(op.get("id", -1)) == prod_id:
			prod = op
			break
	if prod.is_empty() and (payload.get("product", null) is Dictionary):
		prod = payload["product"] as Dictionary

	var p_name: String = String(prod.get("name", payload.get("product_name", "自研新品")))
	var cat_id: int = int(prod.get("category_id", payload.get("category_id", 0)))
	var cat_name: String = String(prod.get("category_name", String((data.categories_by_id.get(cat_id, {}) as Dictionary).get("name", "自研科技"))))
	var ver: int = int(prod.get("version", payload.get("version", 1)))
	var score: int = int(prod.get("weighted_score", payload.get("weighted_score", 70)))
	var early_ship: bool = bool(payload.get("early_ship", prod.get("early_shipped", prod.get("early_ship", false))))
	var lead_nm: String = String(prod.get("lead_name", payload.get("lead_name", "")))
	var sell_p: int = int(prod.get("sell_price", 0))
	var unit_c: int = int(prod.get("unit_cost", 0))
	var margin_p: int = maxi(0, sell_p - unit_c)
	var stock_n: int = int(prod.get("stock", 0))
	var bug_risk: int = int(prod.get("bug_risk", 0))
	var focus_trait: String = String(prod.get("focus_trait", ""))
	var wave_m: int = int(prod.get("upgrade_wave_months", 0))
	var wave_pct: int = int(round(float(prod.get("upgrade_wave_boost", 0.0)) * 100.0))
	var media_rating: String = String(prod.get("media_rating", "行业首测推荐"))
	var media_review: String = String(prod.get("media_review", "研发团队攻克关键瓶颈，顺利推向中关村市场！"))
	var retired_names: Array = payload.get("retired_old_names", [])

	var tier_label: String = "S 级殿堂神作" if score >= 88 else ("A 级口碑力作" if score >= 78 else ("B 级实用良品" if score >= 65 else "C 级尝鲜初版"))
	var score_bg: Color = ThemeFactory.COL_AMBER_HOVER if score >= 88 else (ThemeFactory.COL_GREEN_DARK if score >= 78 else (ThemeFactory.COL_PRIMARY if score >= 65 else ThemeFactory.COL_MUTED))

	var hero: PanelContainer = PanelContainer.new()
	hero.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER, 14, 2, 16, 12, 4))
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 14)
	hero.add_child(hh)

	var thumb_w: Control = UiWidgets.make_product_thumb(cat_id, 66, ThemeFactory.COL_SURFACE)
	thumb_w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(thumb_w)

	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 5)
	hh.add_child(tv)

	var badges: HFlowContainer = HFlowContainer.new()
	badges.add_theme_constant_override("h_separation", 6)
	badges.add_theme_constant_override("v_separation", 4)
	tv.add_child(badges)
	badges.add_child(UiWidgets.make_badge("%s · 正式上市" % state.date_string(), ThemeFactory.COL_PRIMARY, Color.WHITE))
	badges.add_child(UiWidgets.make_badge("%s · V%d" % [cat_name, ver], ThemeFactory.COL_SURFACE, ThemeFactory.COL_TEXT))
	var acq_from: String = String(prod.get("acquired_from", payload.get("acquired_from", "")))
	if not acq_from.is_empty():
		badges.add_child(UiWidgets.make_badge("收购自 %s" % acq_from, ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
	elif early_ship:
		badges.add_child(UiWidgets.make_badge("RC 抢先发售", ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
	if not lead_nm.is_empty():
		badges.add_child(UiWidgets.make_badge("主程 %s" % lead_nm, ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))
	if not focus_trait.is_empty():
		badges.add_child(UiWidgets.make_badge(focus_trait, ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	if wave_m > 0 and wave_pct > 0:
		badges.add_child(UiWidgets.make_badge("V%d 换机潮 %d月+%d%%" % [ver, wave_m, wave_pct], ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
	for ps_pl in OperationsSim.potential_suites_for_category(state, cat_id):
		if bool(ps_pl.get("already_active", false)):
			badges.add_child(UiWidgets.make_badge("生态套装·%s +%d%%销量" % [String(ps_pl["name"]), int(ps_pl["bonus_pct"])], ThemeFactory.COL_PURPLE, Color.WHITE))
	var launch_rep_gain: int = 2 if not acq_from.is_empty() else (3 if early_ship else 5)
	badges.add_child(UiWidgets.make_badge("行业声望 +%d" % launch_rep_gain, ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))

	var title_l: Label = UiWidgets.make_label("【%s】" % p_name, 20, ThemeFactory.COL_TEXT, true)
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(title_l)
	var is_hw_launch: bool = String(prod.get("kind", "software")) == "hardware"
	var sub_txt_pl: String = "%s · 首批试产已铺货至中关村卖场，后续扩产可前往【制造中心】委托外部代工或自建产线。" % tier_label if is_hw_launch else "%s · 已自动铺货至中关村卖场开启零售，可直接定价、补货或举办新品发布会引爆热度。" % tier_label
	var sub_l: Label = UiWidgets.make_label(sub_txt_pl, 12, ThemeFactory.COL_TEXT_SUB)
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(sub_l)

	var sc_box: PanelContainer = PanelContainer.new()
	sc_box.custom_minimum_size = Vector2(88, 82)
	sc_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sc_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(score_bg, Color.WHITE, 14, 2, 8, 6, 4))
	hh.add_child(sc_box)
	var sc_v: VBoxContainer = VBoxContainer.new()
	sc_v.alignment = BoxContainer.ALIGNMENT_CENTER
	sc_v.add_theme_constant_override("separation", 0)
	sc_box.add_child(sc_v)
	var sc_num: Label = UiWidgets.make_label("%d" % score, 30, Color.WHITE, true)
	sc_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc_v.add_child(sc_num)
	var sc_cap: Label = UiWidgets.make_label("三维加权分", 10, Color(1, 1, 1, 0.90), true)
	sc_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc_v.add_child(sc_cap)

	# 三维性能分拆条
	var dim_names: Array = prod.get("dim_names", [])
	var dim_scores: Array = prod.get("dim_scores", [])
	if not dim_scores.is_empty():
		var dim_row: HBoxContainer = HBoxContainer.new()
		dim_row.add_theme_constant_override("separation", 10)
		box.add_child(dim_row)
		for di in range(mini(3, dim_scores.size())):
			var dn: String = String(dim_names[di]) if di < dim_names.size() else "核心指标 %d" % (di + 1)
			var ds: int = int(dim_scores[di])
			var d_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_CARD_BORDER, ThemeFactory.COL_SURFACE)
			d_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dim_row.add_child(d_card)
			var dv_b: VBoxContainer = VBoxContainer.new()
			dv_b.add_theme_constant_override("separation", 4)
			d_card.add_child(dv_b)
			var dh_b: HBoxContainer = HBoxContainer.new()
			dv_b.add_child(dh_b)
			var dnl: Label = UiWidgets.make_label(dn, 12, ThemeFactory.COL_TEXT_SUB, true)
			dnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dh_b.add_child(dnl)
			var dcol: Color = ThemeFactory.COL_AMBER_HOVER if ds >= 88 else (ThemeFactory.COL_GREEN_DARK if ds >= 75 else ThemeFactory.COL_PRIMARY)
			dh_b.add_child(UiWidgets.make_label("%d 分" % ds, 13, dcol, true))
			var pb: ProgressBar = ProgressBar.new()
			pb.min_value = 0.0
			pb.max_value = 100.0
			pb.value = float(ds)
			pb.show_percentage = false
			pb.custom_minimum_size = Vector2(0, 8)
			dv_b.add_child(pb)

	# 权威媒体首批评测引语卡
	var rev_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_SOFT)
	box.add_child(rev_card)
	var rv_v: VBoxContainer = VBoxContainer.new()
	rv_v.add_theme_constant_override("separation", 4)
	rev_card.add_child(rv_v)
	var rv_h: HFlowContainer = HFlowContainer.new()
	rv_h.add_theme_constant_override("h_separation", 8)
	rv_h.add_theme_constant_override("v_separation", 4)
	rv_v.add_child(rv_h)
	rv_h.add_child(UiWidgets.make_badge("媒体首测", ThemeFactory.COL_PRIMARY, Color.WHITE))
	rv_h.add_child(UiWidgets.make_label(media_rating, 13, ThemeFactory.COL_PRIMARY_HOVER, true))
	var rv_txt: Label = UiWidgets.make_label("「%s」" % media_review, 13, ThemeFactory.COL_TEXT)
	rv_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv_v.add_child(rv_txt)

	# 商业上市规格 KPI
	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("建议零售价", ThemeFactory.fmt_money(sell_p), ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("单套成本 / 毛利", "%s / +%s" % [ThemeFactory.fmt_compact_money(unit_c), ThemeFactory.fmt_compact_money(margin_p)], ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("初始铺货库存", "%d 套" % stock_n, ThemeFactory.COL_TEAL))
	var bug_txt: String = "零隐患 · 稳定" if bug_risk <= 0 else ("%d%% · 良好" % bug_risk if bug_risk < 18 else "%d%% · 建议打补丁" % bug_risk)
	var bug_col: Color = ThemeFactory.COL_GREEN_DARK if bug_risk < 12 else (ThemeFactory.COL_AMBER_HOVER if bug_risk < 18 else ThemeFactory.COL_RED_DARK)
	krow.add_child(UiWidgets.make_kpi_tile("质量隐患状态", bug_txt, bug_col))

	if not retired_names.is_empty():
		var ret_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(ret_card)
		var ret_l: Label = UiWidgets.make_label("代际换代：前代产品【%s】已按设定自动退役下架，老客口碑已传承至本作。" % "、".join(retired_names), 12, ThemeFactory.COL_TEXT_SUB)
		ret_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ret_card.add_child(ret_l)

	# 底部直达行动栏
	var act_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE)
	box.add_child(act_card)
	var act_flow: HFlowContainer = HFlowContainer.new()
	act_flow.add_theme_constant_override("h_separation", 8)
	act_flow.add_theme_constant_override("v_separation", 8)
	act_card.add_child(act_flow)

	if not prod.is_empty():
		var last_promo: int = int(prod.get("last_launch_promo_turn", -99))
		if state.turn_index - last_promo >= 12:
			var lcost: int = MarketSim.launch_event_cost(state, prod)
			var b_evt: Button = Button.new()
			b_evt.text = "举办新品发布会 (%s)" % ThemeFactory.fmt_compact_money(lcost)
			b_evt.tooltip_text = "举办中关村媒体新品发布会：知名度 +30、触发 3 个月 +16%% 热销、声望 +2 并现场签下渠道意向大单"
			b_evt.custom_minimum_size = Vector2(184, 36)
			ThemeFactory.style_accent_button(b_evt, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 9)
			UiWidgets.apply_affordability(b_evt, state.cash, lcost)
			UiWidgets.attach_button_juice(b_evt)
			var pid_cap: int = prod_id
			b_evt.pressed.connect(func() -> void:
				on_action.call(MarketSim.run_product_launch_event(state, data, pid_cap), "fanfare")
			)
			act_flow.add_child(b_evt)
		else:
			var done_b: Control = UiWidgets.make_badge("✓ 已举办新品发布会 · 热度 %d · 3月热销 +16%%" % int(round(float(prod.get("awareness", 75.0)))), ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK)
			act_flow.add_child(done_b)

	var b_mkt: Button = Button.new()
	b_mkt.text = "前往卖场定价 / 补货 →"
	b_mkt.custom_minimum_size = Vector2(166, 36)
	ThemeFactory.style_ghost_button(b_mkt, ThemeFactory.COL_PRIMARY, 9)
	b_mkt.pressed.connect(func() -> void: on_open_panel.call("market", 0))
	act_flow.add_child(b_mkt)

	if is_hw_launch:
		var b_fac: Button = Button.new()
		b_fac.text = "前往制造中心代工/扩产 →"
		b_fac.custom_minimum_size = Vector2(180, 36)
		ThemeFactory.style_ghost_button(b_fac, ThemeFactory.COL_AMBER_HOVER, 9)
		b_fac.pressed.connect(func() -> void: on_open_panel.call("factory", -1))
		act_flow.add_child(b_fac)

	if bug_risk >= 18:
		var b_patch: Button = Button.new()
		b_patch.text = "前往自研图鉴打补丁 →"
		b_patch.custom_minimum_size = Vector2(166, 36)
		ThemeFactory.style_ghost_button(b_patch, ThemeFactory.COL_RED_DARK, 9)
		b_patch.pressed.connect(func() -> void: on_open_panel.call("research", 1))
		act_flow.add_child(b_patch)

	var b_ok: Button = Button.new()
	b_ok.text = "查看下一条通知 (%d) →" % remaining_count if remaining_count > 0 else "知晓并继续经营"
	b_ok.custom_minimum_size = Vector2(168, 36)
	ThemeFactory.style_role_button(b_ok, "navy", 9)
	UiWidgets.attach_button_juice(b_ok)
	b_ok.pressed.connect(on_continue)
	act_flow.add_child(b_ok)


# ==============================================================================
# 11. 重大经营快报与突发警报汇总弹窗（法务、间谍、人才、里程碑、峰会、系统解锁）
# ==============================================================================
static func render_important_notice(
	box: VBoxContainer,
	state: GameState,
	payload: Dictionary,
	on_open_panel: Callable,
	on_goto_map: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	var items: Array = payload.get("items", [])
	var date_s: String = String(payload.get("date", state.date_string()))
	var danger_cnt: int = 0
	var gold_cnt: int = 0
	for it0 in items:
		var sev0: String = String((it0 as Dictionary).get("severity", "info"))
		if sev0 == "danger":
			danger_cnt += 1
		elif sev0 == "gold":
			gold_cnt += 1

	var top_sub: String = "当月共有 %d 项重要经营动态（含 %d 项突发警报），可直接点右侧按钮前往处置或关闭继续。" % [items.size(), danger_cnt] if danger_cnt > 0 else "当月共有 %d 项重大经营喜讯与时代机遇，可直接点右侧按钮前往查看。" % items.size()
	box.add_child(UiWidgets.make_section_header("%s · 重要经营快报（共 %d 项）" % [date_s, items.size()], top_sub))

	for raw_it in items:
		var it: Dictionary = raw_it as Dictionary
		var sev: String = String(it.get("severity", "info"))
		var border_c: Color = ThemeFactory.COL_RED if sev == "danger" else (ThemeFactory.COL_AMBER if sev == "gold" else ThemeFactory.COL_PRIMARY)
		var bg_c: Color = ThemeFactory.COL_RED_SOFT if sev == "danger" else (ThemeFactory.COL_AMBER_SOFT if sev == "gold" else ThemeFactory.COL_PRIMARY_SOFT)
		var badge_bg: Color = ThemeFactory.COL_RED_DARK if sev == "danger" else (ThemeFactory.COL_AMBER_HOVER if sev == "gold" else ThemeFactory.COL_PRIMARY)
		var tag_txt: String = String(it.get("category_tag", "重要警报" if sev == "danger" else ("重大喜讯" if sev == "gold" else "时代机遇")))

		var card: PanelContainer = UiWidgets.make_card(border_c, bg_c)
		box.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var lv: VBoxContainer = VBoxContainer.new()
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lv.add_theme_constant_override("separation", 5)
		row.add_child(lv)

		var th: HFlowContainer = HFlowContainer.new()
		th.add_theme_constant_override("h_separation", 8)
		th.add_theme_constant_override("v_separation", 4)
		lv.add_child(th)
		th.add_child(UiWidgets.make_badge(tag_txt, badge_bg, Color.WHITE))
		th.add_child(UiWidgets.make_label(String(it.get("title", "重要通知")), 15, ThemeFactory.COL_TEXT, true))

		var body_l: Label = UiWidgets.make_label(String(it.get("text", "")), 13, ThemeFactory.COL_TEXT_SUB)
		body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(body_l)

		var act_lbl: String = String(it.get("action_label", ""))
		var act_panel: String = String(it.get("action_panel", ""))
		var act_arg: int = int(it.get("action_arg", -1))
		if not act_lbl.is_empty() and not act_panel.is_empty():
			var b_go: Button = Button.new()
			b_go.text = act_lbl
			b_go.custom_minimum_size = Vector2(132, 34)
			b_go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if sev == "danger":
				ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED, Color.WHITE, 8)
			elif sev == "gold":
				ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 8)
			else:
				ThemeFactory.style_accent_button(b_go, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
			UiWidgets.attach_button_juice(b_go)
			var p_cap: String = act_panel
			var a_cap: int = act_arg
			b_go.pressed.connect(func() -> void:
				if p_cap == "__map__":
					on_goto_map.call("已切回中关村 3D 沙盘大地图，可点选新竣工地标查看。")
				else:
					on_open_panel.call(p_cap, a_cap)
			)
			row.add_child(b_go)

	var foot: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
	box.add_child(foot)
	var fh: HBoxContainer = HBoxContainer.new()
	fh.add_theme_constant_override("separation", 10)
	foot.add_child(fh)

	var b_news: Button = Button.new()
	b_news.text = "查阅《中关村商报》完整版"
	b_news.custom_minimum_size = Vector2(174, 36)
	ThemeFactory.style_ghost_button(b_news, ThemeFactory.COL_PRIMARY, 9)
	b_news.pressed.connect(func() -> void: on_open_panel.call("newspaper", 0))
	fh.add_child(b_news)

	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.add_child(sp)

	var b_done: Button = Button.new()
	b_done.text = "查看下一条通知 (%d) →" % remaining_count if remaining_count > 0 else "我已知晓，继续经营"
	b_done.custom_minimum_size = Vector2(176, 36)
	ThemeFactory.style_role_button(b_done, "navy", 9)
	UiWidgets.attach_button_juice(b_done)
	b_done.pressed.connect(on_continue)
	fh.add_child(b_done)


# ==============================================================================
# 12. 每月《中关村商报》要闻自动速递弹窗（头版头条 + 本月经营速览 + 同业/热销精选）
# ==============================================================================
static func render_monthly_gazette(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	payload: Dictionary,
	on_open_panel: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	var ed: Dictionary = payload.get("edition", {}) as Dictionary
	if ed.is_empty() and state != null and not state.newspapers.is_empty():
		ed = state.newspapers[0] as Dictionary
	if ed.is_empty():
		box.add_child(UiWidgets.make_label("暂无本期《中关村商报》内容。", 13, ThemeFactory.COL_MUTED))
		return
	var sum: Dictionary = payload.get("summary", state.last_month_summary if state != null else {}) as Dictionary
	var q_steps: int = maxi(1, int(payload.get("quarter_steps", 1)))
	var issue_no: int = int(ed.get("issue_no", 1))
	var ed_date: String = String(ed.get("date", state.date_string() if state != null else ""))
	var ed_era: String = String(ed.get("era", state.era_label() if state != null else ""))
	var ed_year: int = int(ed.get("year", int(ed_date.left(4)) if ed_date.length() >= 4 else 1984))

	# 1. 活版铅印头版报头与头条主卡
	var mast_card: PanelContainer = PanelContainer.new()
	var msb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_INK, 2, 1, 16, 11, 2)
	msb.border_width_top = 4
	msb.border_width_bottom = 2
	mast_card.add_theme_stylebox_override("panel", msb)
	box.add_child(mast_card)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 6)
	mast_card.add_child(mv)

	var mtop: HBoxContainer = HBoxContainer.new()
	mtop.add_theme_constant_override("separation", 10)
	mv.add_child(mtop)

	var issue_seal: PanelContainer = PanelContainer.new()
	issue_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	issue_seal.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CRIMSON, Color("#FDE68A"), 2, 1, 9, 3))
	issue_seal.add_child(UiWidgets.make_label("第 %03d 期" % issue_no, 11, Color("#FFF8EB"), true))
	mtop.add_child(issue_seal)

	var mtitle: Label = UiWidgets.make_label("中 关 村 商 报  ·  本月要闻", 19, ThemeFactory.COL_NEWSPRINT_INK, true)
	mtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mtop.add_child(mtitle)

	if q_steps > 1:
		mtop.add_child(UiWidgets.make_badge("季推 %d 月最新刊" % q_steps, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	mtop.add_child(UiWidgets.make_label("%s · %s" % [ed_date, ed_era], 11, Color("#5C5248"), true))

	var d_rule: VBoxContainer = VBoxContainer.new()
	d_rule.add_theme_constant_override("separation", 2)
	mv.add_child(d_rule)
	var r1: ColorRect = ColorRect.new()
	r1.color = ThemeFactory.COL_NEWSPRINT_INK
	r1.custom_minimum_size = Vector2(0, 2)
	d_rule.add_child(r1)
	var r2: ColorRect = ColorRect.new()
	r2.color = Color("#5C5248")
	r2.custom_minimum_size = Vector2(0, 1)
	d_rule.add_child(r2)

	var lead_h: HBoxContainer = HBoxContainer.new()
	lead_h.add_theme_constant_override("separation", 14)
	mv.add_child(lead_h)

	var lead_v: VBoxContainer = VBoxContainer.new()
	lead_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lead_v.add_theme_constant_override("separation", 5)
	lead_h.add_child(lead_v)

	var h_lbl: Label = UiWidgets.make_label(String(ed.get("headline", "中关村商报快讯")), 19, ThemeFactory.COL_NEWSPRINT_CRIMSON, true)
	h_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lead_v.add_child(h_lbl)
	var l_lbl: Label = UiWidgets.make_label(String(ed.get("lead_story", "")), 13, Color("#332D29"))
	l_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lead_v.add_child(l_lbl)

	var era_tex: Texture2D = ThemeFactory.get_era_banner_tex(ed_year)
	if era_tex != null:
		var pic_wrap: PanelContainer = PanelContainer.new()
		pic_wrap.custom_minimum_size = Vector2(182, 68)
		pic_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic_wrap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		pic_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#E8DFCE"), ThemeFactory.COL_NEWSPRINT_INK, 3, 1, 0, 0))
		lead_h.add_child(pic_wrap)
		var ptr: TextureRect = TextureRect.new()
		ptr.texture = era_tex
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic_wrap.add_child(ptr)

	# 2. 本公司本月结算速览条（与商报同屏呈现：销售毛利 / 整月现金变动 / 期末现金 / 全村排名）
	var rev_v: int = int(sum.get("revenue", 0))
	var units_v: int = int(sum.get("units", 0))
	var has_led: bool = sum.has("gross_profit")
	var gp_v_n: int = int(sum.get("gross_profit", 0))
	var net_v: int = int(sum.get("month_cash_delta", sum.get("net_delta", 0)))
	var rk_info: Dictionary = RivalAiSim.company_rankings(state, data) if (state != null and data != null) else {"player_rank": 1, "total": 1}
	var prk: int = int(rk_info.get("player_rank", 1))
	var tot_co: int = int(rk_info.get("total", 1))

	var kpi_bar: PanelContainer = PanelContainer.new()
	kpi_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#EFE7D5"), Color("#B8A88A"), 2, 1, 14, 7))
	box.add_child(kpi_bar)
	var kh: HBoxContainer = HBoxContainer.new()
	kh.add_theme_constant_override("separation", 14)
	kpi_bar.add_child(kh)

	var add_stat := func(lbl_s: String, val_s: String, val_col: Color) -> void:
		var cell: HBoxContainer = HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", 6)
		kh.add_child(cell)
		cell.add_child(UiWidgets.make_label(lbl_s, 11, Color("#5C5248"), true))
		cell.add_child(UiWidgets.make_label(val_s, 12, val_col, true))

	if has_led:
		add_stat.call("销售毛利", "%s%s" % ["+" if gp_v_n >= 0 else "", ThemeFactory.fmt_compact_money(gp_v_n)], ThemeFactory.COL_GREEN_DARK if gp_v_n >= 0 else ThemeFactory.COL_NEWSPRINT_CRIMSON)
	else:
		add_stat.call("本月营收", "%s（%d台）" % [ThemeFactory.fmt_compact_money(rev_v), units_v] if units_v > 0 else ThemeFactory.fmt_compact_money(rev_v), ThemeFactory.COL_NEWSPRINT_INK)
	add_stat.call("整月现金", "%s%s" % ["+" if net_v >= 0 else "", ThemeFactory.fmt_compact_money(net_v)], ThemeFactory.COL_GREEN_DARK if net_v >= 0 else ThemeFactory.COL_NEWSPRINT_CRIMSON)
	add_stat.call("期末现金", ThemeFactory.fmt_compact_money(state.cash if state != null else 0), ThemeFactory.COL_NEWSPRINT_INK)
	add_stat.call("全村排名", "#1 榜首" if prk == 1 else "#%d / %d" % [prk, tot_co], ThemeFactory.COL_AMBER_HOVER if prk <= 3 else ThemeFactory.COL_NEWSPRINT_INK)

	# 3. 核心要闻双栏：左【同业与商业电讯】 + 右【热销榜 Top 3 & 市场风向】
	var mid_h: HBoxContainer = HBoxContainer.new()
	mid_h.add_theme_constant_override("separation", 12)
	box.add_child(mid_h)

	var left_card: PanelContainer = PanelContainer.new()
	var lsb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 14, 10, 1)
	lsb.border_width_top = 3
	lsb.border_color = ThemeFactory.COL_NEWSPRINT_INK
	left_card.add_theme_stylebox_override("panel", lsb)
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_h.add_child(left_card)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	left_card.add_child(lv)

	lv.add_child(UiWidgets.make_label("同业新品、地标与行业动态", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	var rnews: Array = ed.get("rival_news", [])
	for line in rnews:
		var rl: Label = UiWidgets.make_label("• " + String(line), 12, Color("#3B332D"))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(rl)

	var l_sep: ColorRect = ColorRect.new()
	l_sep.color = ThemeFactory.COL_NEWSPRINT_RULE
	l_sep.custom_minimum_size = Vector2(0, 1)
	lv.add_child(l_sep)

	lv.add_child(UiWidgets.make_label("海淀商业电讯与法务提醒", 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
	var cwire: Array = ed.get("court_wire", [])
	for c_idx in range(mini(2, cwire.size())):
		var cl: Label = UiWidgets.make_label("• " + String(cwire[c_idx]), 12, Color("#3B332D"))
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(cl)

	var right_card: PanelContainer = PanelContainer.new()
	var rsb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 14, 10, 1)
	rsb.border_width_top = 3
	rsb.border_color = ThemeFactory.COL_NEWSPRINT_CRIMSON
	right_card.add_theme_stylebox_override("panel", rsb)
	right_card.custom_minimum_size = Vector2(436, 0)
	mid_h.add_child(right_card)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	right_card.add_child(rv)

	rv.add_child(UiWidgets.make_label("本月热销风云榜（前三甲）", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	var mboard: Array = ed.get("market_board", [])
	if mboard.is_empty():
		rv.add_child(UiWidgets.make_label("首月挂牌筹备中，下月起披露各品类销量排行。", 12, Color("#635950")))
	else:
		for i in range(mini(3, mboard.size())):
			var item: Dictionary = mboard[i] as Dictionary
			var is_pl: bool = bool(item.get("is_player", false))
			var row_c: PanelContainer = PanelContainer.new()
			row_c.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#E9F5EE") if is_pl else ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 8, 4))
			rv.add_child(row_c)
			var rh: HBoxContainer = HBoxContainer.new()
			rh.add_theme_constant_override("separation", 6)
			row_c.add_child(rh)
			rh.add_child(UiWidgets.make_badge("#%d" % (i + 1), ThemeFactory.COL_NEWSPRINT_CRIMSON if i == 0 else Color("#E5DAC5"), Color("#FFF8EB") if i == 0 else ThemeFactory.COL_NEWSPRINT_INK))
			var co_short: String = String(item.get("company", "")).trim_suffix("有限公司").trim_suffix("公司")
			var nl: Label = UiWidgets.make_label("%s · %s" % [String(item.get("name", "")), co_short], 11, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_INK, true)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rh.add_child(nl)
			rh.add_child(UiWidgets.make_label("%d台 · %s" % [int(item.get("sales", 0)), ThemeFactory.fmt_compact_money(int(item.get("price", 0)))], 11, Color("#443C36"), is_pl))

	var r_sep: ColorRect = ColorRect.new()
	r_sep.color = ThemeFactory.COL_NEWSPRINT_RULE
	r_sep.custom_minimum_size = Vector2(0, 1)
	rv.add_child(r_sep)

	var sboard: Array = ed.get("stock_board", [])
	if not sboard.is_empty():
		rv.add_child(UiWidgets.make_label("科创股市龙虎榜速览", 12, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		for si in range(mini(2, sboard.size())):
			var sb: Dictionary = sboard[si] as Dictionary
			var chg: float = float(sb.get("change_pct", 0.0))
			var up: bool = chg >= 0.0
			var sh: HBoxContainer = HBoxContainer.new()
			rv.add_child(sh)
			var sn: Label = UiWidgets.make_label("%s %s" % [String(sb.get("code", "")), String(sb.get("name", ""))], 11, ThemeFactory.COL_NEWSPRINT_INK, true)
			sn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sh.add_child(sn)
			sh.add_child(UiWidgets.make_label("¥%.2f" % float(sb.get("price", 0.0)), 11, Color("#443C36")))
			sh.add_child(UiWidgets.make_badge("%s%.1f%%" % ["+" if up else "", chg], ThemeFactory.COL_RED_SOFT if up else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_RED_DARK if up else ThemeFactory.COL_GREEN_DARK))
	elif data != null:
		rv.add_child(UiWidgets.make_label("当季高景气赛道风向（%d 年）" % ed_year, 12, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		_render_hot_products_board(rv, data, ed_year, false)

	# 4. 底部快捷操作栏（一键查阅完整报刊/财务月报，或 Enter/点击直接收起）
	var foot: PanelContainer = PanelContainer.new()
	foot.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 14, 9))
	box.add_child(foot)
	var fh: HBoxContainer = HBoxContainer.new()
	fh.add_theme_constant_override("separation", 8)
	foot.add_child(fh)

	var b_full: Button = Button.new()
	b_full.text = "查阅完整版与往期报刊 (N) →"
	b_full.custom_minimum_size = Vector2(196, 36)
	ThemeFactory.style_ghost_button(b_full, ThemeFactory.COL_NEWSPRINT_CRIMSON, 6)
	b_full.pressed.connect(func() -> void: on_open_panel.call("newspaper", 0))
	fh.add_child(b_full)

	var b_rep: Button = Button.new()
	b_rep.text = "总裁财务月报 (R)"
	b_rep.custom_minimum_size = Vector2(126, 36)
	ThemeFactory.style_ghost_button(b_rep, ThemeFactory.COL_NEWSPRINT_INK, 6)
	b_rep.pressed.connect(func() -> void: on_open_panel.call("report", -1))
	fh.add_child(b_rep)

	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.add_child(sp)

	fh.add_child(UiWidgets.make_label("Enter / Esc 收起", 11, Color("#7A6F63")))

	var b_close: Button = Button.new()
	b_close.text = "查看下一条通知 (%d) →" % remaining_count if remaining_count > 0 else "收起商报，继续经营"
	b_close.custom_minimum_size = Vector2(168, 36)
	ThemeFactory.style_accent_button(b_close, ThemeFactory.COL_NEWSPRINT_CRIMSON, Color("#6E1616"), Color("#FFF8EB"), 6)
	UiWidgets.attach_button_juice(b_close)
	b_close.pressed.connect(on_continue)
	fh.add_child(b_close)


# ==============================================================================
# 13. 中关村名将多轮挖角谈判面板（攻心公关 + 警觉博弈 + 三档筹码签约）
# ==============================================================================
static func render_poach_negotiate(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	talent_id: int,
	target_room: String,
	on_select_room: Callable,
	on_action: Callable,
	on_back: Callable
) -> void:
	if state == null or data == null or not data.talents_by_id.has(talent_id):
		box.add_child(UiWidgets.make_label("未找到该友商名将档案。", 13, ThemeFactory.COL_MUTED))
		return
	var t: Dictionary = data.talents_by_id[talent_id] as Dictionary
	var ps: Dictionary = TalentSim.get_poach_state(state, data, talent_id)
	var emp: Dictionary = ps["employer"] as Dictionary
	var pref: Dictionary = ps["preferred"] as Dictionary
	var will_v: int = int(ps["willingness"])
	var alert_v: int = int(ps["alertness"])
	var cd_left: int = int(ps["cooldown_left"])
	var talked_now: bool = bool(ps["talked_this_month"])
	var is_acq: bool = bool(emp.get("is_acquired", false))
	var emp_nm: String = String(emp.get("employer_name", "中关村友商"))
	var def_lbl: String = String(emp.get("defense_label", "防守稳固"))
	var def_score: int = int(emp.get("defense_score", 15))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()

	# 1. 顶部名将密约档案与实时心声卡
	var def_col: Color = ThemeFactory.COL_GREEN_DARK if is_acq else (ThemeFactory.COL_RED_DARK if def_score >= 22 else (ThemeFactory.COL_AMBER_HOVER if def_score >= 13 else ThemeFactory.COL_GREEN_DARK))
	var hero: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE_ALT)
	box.add_child(hero)
	var hh: HBoxContainer = HBoxContainer.new()
	hh.add_theme_constant_override("separation", 12)
	hero.add_child(hh)
	hh.add_child(UiWidgets.make_portrait_box(ThemeFactory.get_staff_portrait(t), 64, ThemeFactory.COL_AMBER, 12))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_theme_constant_override("separation", 3)
	hh.add_child(hv)

	var tr_row: HFlowContainer = HFlowContainer.new()
	tr_row.add_theme_constant_override("h_separation", 8)
	tr_row.add_theme_constant_override("v_separation", 4)
	hv.add_child(tr_row)
	tr_row.add_child(UiWidgets.make_label("%s（%d岁）" % [String(t.get("name", "")), int(t.get("age", 30))], 16, ThemeFactory.COL_TEXT, true))
	tr_row.add_child(UiWidgets.make_badge("现任：%s · %s" % [emp_nm, String(t.get("employer_title", "核心高管"))], ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB))
	tr_row.add_child(UiWidgets.make_badge(def_lbl, ThemeFactory.COL_GREEN_SOFT if is_acq else (ThemeFactory.COL_RED_SOFT if def_score >= 22 else ThemeFactory.COL_AMBER_SOFT), def_col))
	if bool(emp.get("infiltrated", false)):
		tr_row.add_child(UiWidgets.make_badge("猎头渗透 · 5折/+15%把握", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	tr_row.add_child(UiWidgets.make_badge(NpcEventSim.staff_archetype_label(t), ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))

	var prof_p: Dictionary = TalentSim.talent_profile(t)
	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	hv.add_child(meta_row)
	meta_row.add_child(UiWidgets.make_label("专攻：%s" % String(prof_p.get("specialty_label", "核心业务")), 11, ThemeFactory.COL_TEXT_SUB))
	var pref_lbl: Label = UiWidgets.make_label("攻心偏好：%s（%s）" % [String(pref.get("label", "")), String(pref.get("hint", ""))], 11, ThemeFactory.COL_AMBER_HOVER, true)
	pref_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pref_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_row.add_child(pref_lbl)

	var dlg_box: PanelContainer = PanelContainer.new()
	dlg_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#FFFDF7"), ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 4))
	hv.add_child(dlg_box)
	var dlg_l: Label = UiWidgets.make_label(String(ps.get("dialogue", "")), 13, ThemeFactory.COL_TEXT)
	dlg_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_box.add_child(dlg_l)

	var bars_h: HBoxContainer = HBoxContainer.new()
	bars_h.add_theme_constant_override("separation", 16)
	hv.add_child(bars_h)
	var will_bar: UiWidgets.MilestoneBar = UiWidgets.MilestoneBar.new(
		"跳槽动心度", will_v, 100, TalentSim.POACH_OFFER_MIN_WILLINGNESS, "★50可递约",
		ThemeFactory.COL_GREEN_DARK if will_v >= TalentSim.POACH_OFFER_MIN_WILLINGNESS else ThemeFactory.COL_AMBER_HOVER
	)
	bars_h.add_child(will_bar)
	var alert_col: Color = ThemeFactory.COL_RED_DARK if alert_v >= 50 else (ThemeFactory.COL_AMBER_HOVER if alert_v >= 25 else Color("#8C7A62"))
	var alert_bar: UiWidgets.MilestoneBar = UiWidgets.MilestoneBar.new(
		"原东家警觉", alert_v, 100, 50, "▲50高危", alert_col
	)
	bars_h.add_child(alert_bar)

	# 2. 第一阶段：每月攻心公关（四选一）
	var stage1_sub: String = "原东家已被我司并购，可直接于下方发签约书归编" if is_acq else (
		"原东家刚加薪截胡，须等待 %d 个月冷静期后才可再约（期间警觉每月回落 -12）" % cd_left if cd_left > 0 else (
			"本月已私下接触过 1 次（下月刷新）；若动心度已达 50% 可直接于下方发起正式签约" if talked_now else "每月限选 1 项精准攻心：匹配名将性格偏好可额外 +10 动心，注意控制原东家警觉度"
		)
	)
	box.add_child(UiWidgets.make_section_header("第一阶段 · 私下攻心公关（已接触 %d 轮 · 推进下月警觉 -12）" % int(ps.get("talks_done", 0)), stage1_sub))

	var s_grid: GridContainer = GridContainer.new()
	s_grid.columns = 2
	s_grid.add_theme_constant_override("h_separation", 10)
	s_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(s_grid)

	var opts: Array = TalentSim.poach_approach_preview(state, data, talent_id)
	for raw_o in opts:
		var opt: Dictionary = raw_o as Dictionary
		var is_pref: bool = bool(opt.get("preferred", false))
		var o_cost: int = int(opt.get("cost", 0))
		var o_col: Color = ThemeFactory.COL_AMBER_HOVER if is_pref else ThemeFactory.COL_PRIMARY
		var oc: PanelContainer = UiWidgets.make_card(o_col if is_pref else ThemeFactory.COL_BORDER, Color("#FFFBEB") if is_pref else ThemeFactory.COL_SURFACE)
		oc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_grid.add_child(oc)
		var ov: VBoxContainer = VBoxContainer.new()
		ov.add_theme_constant_override("separation", 3)
		oc.add_child(ov)

		var oh: HBoxContainer = HBoxContainer.new()
		oh.add_theme_constant_override("separation", 6)
		ov.add_child(oh)
		var otl: Label = UiWidgets.make_label(String(opt["title"]), 13, ThemeFactory.COL_TEXT, true)
		otl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		oh.add_child(otl)
		if is_pref:
			oh.add_child(UiWidgets.make_badge("★ 投其所好 +10", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		oh.add_child(UiWidgets.make_badge(ThemeFactory.fmt_compact_money(o_cost), ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT))

		var om: Label = UiWidgets.make_label("%s · 原东家警觉 +%d" % [String(opt["gain_hint"]), int(opt["alert_delta"])], 11, ThemeFactory.COL_GREEN_DARK if int(opt["alert_delta"]) <= 8 else ThemeFactory.COL_AMBER_HOVER, true)
		ov.add_child(om)
		var od: Label = UiWidgets.make_label(String(opt["desc"]), 11, ThemeFactory.COL_MUTED)
		od.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ov.add_child(od)

		var ob: Button = Button.new()
		var o_locked: bool = is_acq or cd_left > 0 or talked_now
		ob.text = "已并购无需攻心" if is_acq else ("冷静期余 %d 月" % cd_left if cd_left > 0 else ("本月已接触（下月刷新）" if talked_now else String(opt["btn"])))
		ob.custom_minimum_size = Vector2(0, 27)
		if o_locked:
			ob.disabled = true
		else:
			if is_pref:
				ThemeFactory.style_accent_button(ob, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			else:
				ThemeFactory.style_accent_button(ob, ThemeFactory.COL_PRIMARY_SOFT, Color("#D6E4E8"), ThemeFactory.COL_PRIMARY, 8)
			UiWidgets.apply_affordability(ob, state.cash, o_cost)
			var sid_cap: String = String(opt["id"])
			ob.pressed.connect(func() -> void:
				on_action.call(TalentSim.approach_poach_target(state, data, talent_id, sid_cap, rng), "click")
			)
		ov.add_child(ob)

	# 3. 第二阶段：正式递交挖角签约书（选目标部门 + 三档筹码包）
	var s2_hdr: HBoxContainer = HBoxContainer.new()
	s2_hdr.add_theme_constant_override("separation", 8)
	box.add_child(s2_hdr)
	var s2_bar: ColorRect = ColorRect.new()
	s2_bar.color = ThemeFactory.COL_GOLD
	s2_bar.custom_minimum_size = Vector2(3, 16)
	s2_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s2_hdr.add_child(s2_bar)
	var s2_ttl: Label = UiWidgets.make_label("第二阶段 · 正式递交挖角签约书（动心 ≥ 50% 可尝试 · 警觉 ≥ 50 易触发竞业和解费）", 14, ThemeFactory.COL_TEXT, true)
	s2_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s2_hdr.add_child(s2_ttl)
	s2_hdr.add_child(UiWidgets.make_label("拟分配部门：", 12, ThemeFactory.COL_MUTED, true))
	for rk in ["lab", "sales", "mgmt"]:
		var rk_s: String = String(rk)
		var rb: Button = Button.new()
		rb.text = "研发室" if rk_s == "lab" else ("销售展厅" if rk_s == "sales" else "管理部")
		rb.custom_minimum_size = Vector2(76, 28)
		ThemeFactory.style_role_button(rb, "navy" if target_room == rk_s else "secondary", 7)
		rb.pressed.connect(func() -> void: on_select_room.call(rk_s))
		s2_hdr.add_child(rb)

	var pkg_row: HBoxContainer = HBoxContainer.new()
	pkg_row.add_theme_constant_override("separation", 10)
	box.add_child(pkg_row)
	for tier_k in ["standard", "premium", "partner"]:
		var tk: String = String(tier_k)
		var pv: Dictionary = TalentSim.poach_offer_preview(state, data, talent_id, tk)
		var pct: int = int(pv.get("success_pct", 0))
		var can_o: bool = bool(pv.get("can_offer", false))
		var pct_col: Color = ThemeFactory.COL_GREEN_DARK if pct >= 75 else (ThemeFactory.COL_AMBER_HOVER if pct >= 50 else ThemeFactory.COL_RED_DARK)
		var pct_bg: Color = ThemeFactory.COL_GREEN_SOFT if pct >= 75 else (ThemeFactory.COL_AMBER_SOFT if pct >= 50 else ThemeFactory.COL_RED_SOFT)
		var pc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD if tk == "partner" else ThemeFactory.COL_BORDER, Color("#FFFDF5") if tk == "partner" else ThemeFactory.COL_SURFACE)
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pkg_row.add_child(pc)
		var pvb: VBoxContainer = VBoxContainer.new()
		pvb.add_theme_constant_override("separation", 4)
		pc.add_child(pvb)

		var ph: HBoxContainer = HBoxContainer.new()
		ph.add_theme_constant_override("separation", 6)
		pvb.add_child(ph)
		var ptl: Label = UiWidgets.make_label(String(pv.get("title", "")), 13, ThemeFactory.COL_TEXT, true)
		ptl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ph.add_child(ptl)
		ph.add_child(UiWidgets.make_badge("把握 %d%%" % pct, pct_bg, pct_col))

		pvb.add_child(UiWidgets.make_label("转会违约金：%s · 月薪 ¥%d" % [ThemeFactory.fmt_compact_money(int(pv.get("fee", 0))), int(pv.get("new_salary", 600))], 12, ThemeFactory.COL_TEXT, true))
		var pkl: Label = UiWidgets.make_label(String(pv.get("perk", "")), 11, ThemeFactory.COL_TEXT_SUB)
		pkl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pvb.add_child(pkl)
		var rkl: Label = UiWidgets.make_label(
			"并购接管：100% 稳签归编" if is_acq else "若谈崩：损定金 %s · 警觉+35 · 冷静2月" % ThemeFactory.fmt_compact_money(int(pv.get("deposit_if_fail", 0))),
			11, ThemeFactory.COL_GREEN_DARK if is_acq else ThemeFactory.COL_RED_DARK
		)
		rkl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rkl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pvb.add_child(rkl)

		var pb: Button = Button.new()
		pb.custom_minimum_size = Vector2(0, 30)
		if not can_o:
			pb.text = String(pv.get("reason", "条件未满"))
			pb.disabled = true
		else:
			pb.text = "立即签下归编" if is_acq else "递交签约书（%d%%把握）" % pct
			if tk == "partner":
				ThemeFactory.style_accent_button(pb, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			elif tk == "premium":
				ThemeFactory.style_accent_button(pb, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			else:
				ThemeFactory.style_accent_button(pb, ThemeFactory.COL_GREEN_SOFT, Color("#CBE8DA"), ThemeFactory.COL_GREEN_DARK, 8)
			UiWidgets.attach_button_juice(pb)
			var tk_cap: String = tk
			pb.pressed.connect(func() -> void:
				var res: Dictionary = TalentSim.submit_poach_offer(state, data, talent_id, target_room, tk_cap, rng)
				on_action.call(res, "fanfare" if bool(res.get("ok", false)) else "alert")
			)
		pvb.add_child(pb)

	# 4. 底栏返回按钮与策略提示
	var frow: HBoxContainer = HBoxContainer.new()
	frow.add_theme_constant_override("separation", 10)
	box.add_child(frow)
	var b_bk: Button = Button.new()
	b_bk.text = "← 返回友商名将录"
	b_bk.custom_minimum_size = Vector2(148, 30)
	ThemeFactory.style_ghost_button(b_bk, ThemeFactory.COL_PRIMARY, 8)
	b_bk.pressed.connect(on_back)
	frow.add_child(b_bk)
	var hint_f: Label = UiWidgets.make_label("当前现金 %s · 连续 2 月不联系动心 -6，法务防火墙可免高警觉竞业费。" % ThemeFactory.fmt_money(state.cash), 11, ThemeFactory.COL_MUTED)
	hint_f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_f.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	frow.add_child(hint_f)


static func _render_hot_products_board(rv: VBoxContainer, data: DataLoader, ed_year: int, boxed: bool) -> void:
	if data == null:
		return
	var issue_turn: int = maxi(0, (ed_year - 1984) * 12)
	var era_prods: Array = []
	for ap_raw in data.catalog_products:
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
		var c_info: Dictionary = data.categories_by_id.get(cid_n, {})
		var c_nm: String = String(c_info.get("name", "电子科技")).split("/")[0].split("(")[0]
		var mg_u: int = maxi(0, int(ap.get("retail_price", 0)) - int(ap.get("cost_price", 0)))
		var th_hb: HBoxContainer = HBoxContainer.new()
		th_hb.add_theme_constant_override("separation", 6)
		if boxed:
			var th_row: PanelContainer = PanelContainer.new()
			th_row.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 8, 4))
			rv.add_child(th_row)
			th_row.add_child(th_hb)
		else:
			rv.add_child(th_hb)
		th_hb.add_child(UiWidgets.make_badge("领涨" if shown_cnt == 0 else "热销", ThemeFactory.COL_NEWSPRINT_CRIMSON if shown_cnt == 0 else Color("#8B5A2B"), Color("#FFF8EB")))
		var tnl: Label = UiWidgets.make_label("%s · %s" % [c_nm, String(ap.get("name", ""))], 11, ThemeFactory.COL_NEWSPRINT_INK, true)
		tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not boxed:
			tnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		th_hb.add_child(tnl)
		th_hb.add_child(UiWidgets.make_label("毛利+%s" % ThemeFactory.fmt_compact_money(mg_u), 11, ThemeFactory.COL_GREEN_DARK, true))
		shown_cnt += 1
		if shown_cnt >= 2:
			break
