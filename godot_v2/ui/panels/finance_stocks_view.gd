class_name FinanceStocksView
extends RefCounted

const Review := preload("res://core/operating_review.gd")

# Design System V2.8 对照设计稿 #05 & #23：中关村证券交易所行情终端、IPO 市值管理与商业银行双轨授信子视图（零裸色值）
static var stock_filter: String = "all"
static var _stock_list_scroll_y: int = 0


static func reset_view_state() -> void:
	stock_filter = "all"
	_stock_list_scroll_y = 0


static func _stock_matches_filter(s: Dictionary, data: DataLoader, flt: String) -> bool:
	if flt == "all" or flt.is_empty():
		return true
	if flt == "held":
		return int(s.get("held_shares", 0)) > 0
	var cid: int = int(s.get("category_id", 0))
	var cat: Dictionary = data.categories_by_id.get(cid, {})
	var kind: String = String(cat.get("kind", "software"))
	var nm: String = String(cat.get("name", ""))
	if flt == "ai_comm":
		return nm.find("通信") != -1 or nm.find("网络") != -1 or nm.find("AI") != -1 or nm.find("智能") != -1 or nm.find("芯片") != -1 or nm.find("云") != -1
	if flt == "hardware":
		return kind == "hardware"
	if flt == "software":
		return kind == "software"
	return true


class StockSparkChart extends Control:
	var stock: Dictionary = {}
	var _bg_box: StyleBoxFlat = null

	func _init() -> void:
		_bg_box = ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 9, 1, 0, 0)
		custom_minimum_size = Vector2(0, 138)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tooltip_text = "日K分时图：K 线由月度收盘序列派生（开=前收，高/低=相邻月极值，量柱=价格变动幅度派生），并非交易所真实 OHLC 与成交量。"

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
		var line_col: Color = ThemeFactory.COL_STOCK_UP if is_up else ThemeFactory.COL_STOCK_DOWN

		var pad_l: float = 56.0
		var pad_r: float = 30.0
		var pad_t: float = 38.0
		var pad_b: float = 18.0
		var vol_h: float = 16.0
		var pw: float = maxf(80.0, size.x - pad_l - pad_r)
		var ph: float = maxf(32.0, size.y - pad_t - pad_b - vol_h - 4.0)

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

		# 对照 #05：暖白工程图纸纵横细网格线 + 左侧价格标尺
		var grid_c: Color = Color(0.50, 0.45, 0.36, 0.16)
		for g in range(3):
			var f: float = float(g) / 2.0
			var gy: float = pad_t + ph * (1.0 - f)
			draw_line(Vector2(pad_l, gy), Vector2(pad_l + pw, gy), grid_c, 1.0)
			draw_string(font, Vector2(6, gy + 4), "¥%.1f" % (base_lo + span * f), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_MUTED)
		for vg in range(1, 6):
			var vx: float = pad_l + pw * (float(vg) / 6.0)
			draw_line(Vector2(vx, pad_t), Vector2(vx, pad_t + ph), Color(0.50, 0.45, 0.36, 0.10), 1.0)

		var has_avg: bool = (held_n > 0 and avg_cost > 0.0)
		if has_avg:
			var ay: float = pad_t + ph * (1.0 - clampf((avg_cost - base_lo) / span, 0.0, 1.0))
			draw_dashed_line(Vector2(pad_l, ay), Vector2(pad_l + pw, ay), ThemeFactory.COL_GOLD, 1.4, 5.0)

		# 对照设计稿 #05：日 K 分时（红绿蜡烛 + MA5 均线 + 底部红绿量柱）
		# 数据口径：K 线由月度收盘序列派生 —— 开=前收，高/低=相邻月极值，量柱=价格变动幅度派生；
		# 属派生序列，并非交易所真实 OHLC 与成交量（tooltip 内已注明）。
		var n: int = hist.size()
		var plot_x0: float = pad_l + 6.0
		var plot_w: float = maxf(68.0, pw - 12.0)
		var slot_w: float = plot_w / float(maxi(1, n - 1))
		var body_w: float = clampf(slot_w * 0.58, 5.0, 14.0)
		var vol_w: float = clampf(slot_w * 0.52, 4.0, 12.0)
		var vol_top: float = pad_t + ph + 3.0
		var ma_pts: PackedVector2Array = PackedVector2Array()
		for i in range(n):
			var c_v: float = float(hist[i])
			var o_v: float = float(hist[i - 1]) if i > 0 else c_v
			var hi_v: float = maxf(o_v, c_v)
			var lo_v: float = minf(o_v, c_v)
			if i + 1 < n:
				hi_v = maxf(hi_v, float(hist[i + 1]))
			if i > 0:
				lo_v = minf(lo_v, float(hist[i - 1]))
			var up_c: bool = c_v >= o_v
			var k_col: Color = ThemeFactory.COL_STOCK_UP if up_c else ThemeFactory.COL_STOCK_DOWN
			var px: float = plot_x0 + slot_w * float(i)
			var y_hi: float = pad_t + ph * (1.0 - clampf((hi_v - base_lo) / span, 0.0, 1.0))
			var y_lo: float = pad_t + ph * (1.0 - clampf((lo_v - base_lo) / span, 0.0, 1.0))
			var y_o: float = pad_t + ph * (1.0 - clampf((o_v - base_lo) / span, 0.0, 1.0))
			var y_c: float = pad_t + ph * (1.0 - clampf((c_v - base_lo) / span, 0.0, 1.0))
			draw_line(Vector2(px, y_hi), Vector2(px, y_lo), k_col, 1.4)
			var body_y: float = minf(y_o, y_c)
			var body_h: float = maxf(2.0, absf(y_o - y_c))
			draw_rect(Rect2(px - body_w * 0.5, body_y, body_w, body_h), k_col, true)
			# 底部量柱（红涨绿跌，高度由价格变动幅度派生）
			var prev_v: float = float(hist[maxi(0, i - 1)])
			var vh: float = clampf(absf(c_v - prev_v) / maxf(0.5, span) * vol_h, 2.0, vol_h)
			draw_rect(Rect2(px - vol_w * 0.5, vol_top + vol_h - vh, vol_w, vh), Color(k_col.r, k_col.g, k_col.b, 0.62), true)
			# MA5 均线
			if i >= 4:
				var ma_sum: float = 0.0
				for k in range(5):
					ma_sum += float(hist[i - 4 + k])
				var ma_v: float = ma_sum / 5.0
				ma_pts.append(Vector2(px, pad_t + ph * (1.0 - clampf((ma_v - base_lo) / span, 0.0, 1.0))))
		if ma_pts.size() >= 2:
			draw_polyline(ma_pts, ThemeFactory.COL_RED_DARK, 1.6, true)

		var last_v: float = float(hist[n - 1])
		var last_pt: Vector2 = Vector2(plot_x0 + slot_w * float(n - 1), pad_t + ph * (1.0 - clampf((last_v - base_lo) / span, 0.0, 1.0)))
		draw_circle(last_pt, 4.8, Color(line_col.r, line_col.g, line_col.b, 0.32))
		draw_circle(last_pt, 3.4, line_col)
		draw_circle(last_pt, 1.5, Color.WHITE)

		var months_back: int = maxi(1, n - 1)
		draw_string(font, Vector2(pad_l, size.y - 5), "−%d月" % months_back, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT_SUB)
		if months_back >= 4:
			var mid_s: String = "−%d月" % (months_back / 2)
			draw_string(font, Vector2(pad_l + pw * 0.5 - 14.0, size.y - 5), mid_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT_SUB)
		draw_string(bold_f, Vector2(minf(pad_l + pw - 12.0, size.x - 32.0), size.y - 5), "本月", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT)

		var pct: float = ((cur_p - prev_p) / maxf(0.01, prev_p)) * 100.0
		var sign_p: String = "+" if pct >= 0.0 else "−"
		draw_string(bold_f, Vector2(10, 15), "%s (%s) · 月度股价走势" % [String(stock["name"]), String(stock["code"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT)
		var price_s: String = "¥%.2f  %s%.1f%%" % [cur_p, sign_p, absf(pct)]
		var pr_w: float = bold_f.get_string_size(price_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(bold_f, Vector2(size.x - pr_w - 12.0, 15), price_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, line_col)

		# 顶部独立右侧图例带（y=31，严格位于 pad_t=38 上方，绝不压盖 K 线绘制区）
		var ma_lbl: String = "MA5"
		var ma_w: float = bold_f.get_string_size(ma_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var leg_x: float = size.x - 12.0 - ma_w
		draw_string(bold_f, Vector2(leg_x, 31), ma_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_RED_DARK)
		draw_line(Vector2(leg_x - 16.0, 27.0), Vector2(leg_x - 4.0, 27.0), ThemeFactory.COL_RED_DARK, 2.0)
		if has_avg:
			var avg_s: String = "— 均价 ¥%.2f" % avg_cost
			var avg_w: float = bold_f.get_string_size(avg_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var avg_x: float = maxf(pad_l, leg_x - 30.0 - avg_w)
			draw_string(bold_f, Vector2(avg_x, 31), avg_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_GOLD_DARK)


static func _make_cashflow_card(parent: Container, title: String, amount: int, subs: Array, compact: bool, highlight: bool = false) -> void:
	var accent := ThemeFactory.COL_GREEN_DARK if amount >= 0 else ThemeFactory.COL_RED_DARK
	var bg := ThemeFactory.COL_SURFACE
	var border := ThemeFactory.COL_CARD_BORDER
	if highlight:
		bg = ThemeFactory.COL_GREEN_SOFT if amount >= 0 else ThemeFactory.COL_SURFACE_DANGER
		border = ThemeFactory.COL_GREEN if amount >= 0 else ThemeFactory.COL_RED_DARK
	var value := ("+" if amount >= 0 else "") + ThemeFactory.fmt_compact_money(amount) + (" ↗" if amount >= 0 else " ↘")
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, border, 8, 1, 8 if compact else 10, 3 if compact else 5, 1 if highlight else 0))
	parent.add_child(pc)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	pc.add_child(vb)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var tl: Label = UiWidgets.make_label(title, 13, ThemeFactory.COL_TEXT, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tl)
	var vl: Label = UiWidgets.make_label(value, 15, accent, true)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(vl)
	if not subs.is_empty():
		var sl := UiWidgets.make_label("　".join(subs), 12, ThemeFactory.COL_TEXT_SUB)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(sl)


static func render_credit_overview(box: VBoxContainer, state: GameState, data: DataLoader, compact: bool = false, on_action: Callable = Callable()) -> void:
	# 经营现金与企业评级口径一致，采购按实际付款，设备折旧不扣现金。
	var sum: Dictionary = state.last_month_summary
	var sales_in := Review.revenue(sum)
	var fixed_out: int = int(sum.get("fixed_cost", 0))
	var oper_out: int = int(sum.get("operating_expense", 0)) + int(sum.get("inventory_purchase", 0))
	var operating_net := sales_in - fixed_out - oper_out
	var cap_in: int = int(sum.get("investing_in", 0)) + int(sum.get("financing_in", 0))
	var cap_out: int = int(sum.get("investing_out", 0)) + int(sum.get("financing_out", 0))
	var equipment := int(sum.get("renewal_cost", 0))
	var tax := int(sum.get("income_tax", 0))
	var non_op := int(sum.get("non_operating", 0))
	var classified := operating_net + cap_in - cap_out - tax + non_op
	var net_cash := Review.cash_change(sum)
	if not sum.has("month_cash_delta") and not (sum.has("cash_open") and sum.has("cash_end")) and sum.has("sales_revenue"):
		net_cash = classified + int(sum.get("other_cash_net", 0))
	var avail_cr: int = StockSim.max_bank_credit(state, data)
	var credit_limit: int = maxi(1, avail_cr + state.debt)
	var used_pct: float = clampf(float(state.debt) / float(credit_limit) * 100.0, 0.0, 100.0)
	var loan_rate_pct: float = StockSim.effective_bank_loan_monthly_rate(state) * 100.0
	var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE_WARM)
	box.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3 if compact else 6)
	card.add_child(vb)
	vb.add_child(UiWidgets.make_dark_pine_header_bar("中关村商业银行与现金流", "finance", "月息 %.2f%%" % loan_rate_pct))
	if state.bridge_loan_freeze_until > state.turn_index:
		var waiver := "债务免息还剩 %d 个月，透支费照计。" % state.grace_months_left() if state.grace_months_left() > 0 else ""
		vb.add_child(UiWidgets.make_label(waiver + "银行与过桥新贷将于 %s 恢复。" % TradeContracts.month_label(state.bridge_loan_freeze_until), ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK, true))

	# 两栏不足以容纳完整金额时自动换行。
	var cf_pair: Container = HFlowContainer.new() if compact else vb
	if compact:
		cf_pair.add_theme_constant_override("h_separation", 6)
		cf_pair.add_theme_constant_override("v_separation", 3)
		vb.add_child(cf_pair)
	_make_cashflow_card(cf_pair, "经营净流入" if operating_net >= 0 else "经营净流出", operating_net, [
		"收入 %s" % ThemeFactory.fmt_compact_money(sales_in),
		"固定 %s" % ThemeFactory.fmt_compact_money(-fixed_out),
		"运营及进货 %s" % ThemeFactory.fmt_compact_money(-oper_out),
	], compact)
	if cap_in or cap_out:
		var capital: Array[String] = []
		if cap_in:
			capital.append("入账 %s" % ThemeFactory.fmt_compact_money(cap_in))
		# 售后设备已经记入投资支出，拆分后只列剩余投融资支出。
		if equipment:
			capital.append("售后设备 %s" % ThemeFactory.fmt_compact_money(-equipment))
		if cap_out > equipment:
			capital.append(("其他支出 %s" if equipment else "支出 %s") % ThemeFactory.fmt_compact_money(equipment - cap_out))
		_make_cashflow_card(cf_pair, "投融资净额", cap_in - cap_out, capital, compact)
	var adjustments: Array[String] = []
	if tax:
		adjustments.append("年度所得税 %s" % ThemeFactory.fmt_compact_money(-tax))
	if non_op:
		adjustments.append("营业外 %s" % ThemeFactory.fmt_compact_money(non_op))
	if net_cash != classified:
		adjustments.append("其他差额 %s" % ThemeFactory.fmt_compact_money(net_cash - classified))
	_make_cashflow_card(vb, "上月净现金流", net_cash, adjustments, compact, true)

	var cf_div: ColorRect = ColorRect.new()
	cf_div.color = ThemeFactory.COL_CARD_BORDER
	cf_div.custom_minimum_size = Vector2(0, 1)
	cf_div.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(cf_div)

	# ---- 中关村商业银行 · 信贷授信额度计量槽 ----
	var cr_hdr: Label = UiWidgets.make_label("中关村商业银行 · 当前已用贷款 %s / 最高授信额度 %s · 科技扶持低息 %.2f%%/月" % [
		ThemeFactory.fmt_compact_money(state.debt),
		ThemeFactory.fmt_compact_money(credit_limit),
		loan_rate_pct,
	], 12, ThemeFactory.COL_TEXT, true)
	cr_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cr_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(cr_hdr)
	var meter: ProgressBar = ProgressBar.new()
	meter.max_value = 100.0
	meter.value = used_pct
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(0, 7)
	meter.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 4, 0, 0, 0))
	meter.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 4, 0, 0, 0))
	vb.add_child(meter)
	# 计量槽两侧读数（对照设计稿：已用金额(占比) / 剩余可贷额度）
	var meter_row: HBoxContainer = HBoxContainer.new()
	meter_row.add_theme_constant_override("separation", 8)
	vb.add_child(meter_row)
	var used_l: Label = UiWidgets.make_label("已用 %s (%.1f%%)" % [ThemeFactory.fmt_compact_money(state.debt), used_pct], 12, ThemeFactory.COL_AMBER_HOVER, true)
	used_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meter_row.add_child(used_l)
	var rest_l: Label = UiWidgets.make_label("剩余可贷额度 %s" % ThemeFactory.fmt_compact_money(maxi(0, credit_limit - state.debt)), 12, ThemeFactory.COL_GREEN_DARK, true)
	rest_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rest_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meter_row.add_child(rest_l)
	if not compact:
		var meter_lbl: Label = UiWidgets.make_label("授信已用 %.1f%% · 负债 %s / 额度 %s · 剩余可用 %s" % [used_pct, ThemeFactory.fmt_compact_money(state.debt), ThemeFactory.fmt_compact_money(credit_limit), ThemeFactory.fmt_compact_money(maxi(0, credit_limit - state.debt))], 11, ThemeFactory.COL_TEXT_SUB)
		meter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		meter_lbl.clip_text = true
		vb.add_child(meter_lbl)

	# ---- 借贷业务操作区（申请低息科技贷 / 追加授信 / 提前还款 / 一键全额清偿）----
	if on_action.is_valid():
		var op_sp: Control = Control.new()
		op_sp.custom_minimum_size = Vector2(0, 2 if compact else 6)
		vb.add_child(op_sp)
		var op_hdr: Label = UiWidgets.make_label("借贷业务操作区", 12 if compact else 13, ThemeFactory.COL_TEXT, true)
		vb.add_child(op_hdr)
		var op_grid: GridContainer = GridContainer.new()
		op_grid.columns = 2
		op_grid.add_theme_constant_override("h_separation", 8)
		op_grid.add_theme_constant_override("v_separation", 4 if compact else 6)
		vb.add_child(op_grid)
		var loan_tiers: Array[int] = [500000, 1000000]
		if avail_cr >= 50000 and avail_cr < 500000:
			var lo_dyn: int = maxi(50000, int(floor(float(avail_cr) / 10000.0)) * 10000)
			loan_tiers = [lo_dyn, 500000]
		var btn_h_l: float = ThemeFactory.eff_btn_height(26.0 if compact else 30.0)
		for ti_l in range(loan_tiers.size()):
			var amt: int = loan_tiers[ti_l]
			var b_loan: Button = Button.new()
			b_loan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_loan.custom_minimum_size = Vector2(0, btn_h_l)
			b_loan.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			b_loan.text = ("科技贷 +%s" % ThemeFactory.fmt_compact_money(amt)) if ti_l == 0 else ("追加授信 +%s" % ThemeFactory.fmt_compact_money(amt))
			b_loan.tooltip_text = "中关村银行科技发展贷（%s）：资金即时到账，按当前月息 %.2f%% 计息（受最高授信额度约束）" % [ThemeFactory.fmt_money(amt), loan_rate_pct]
			if amt > avail_cr:
				b_loan.disabled = true
				b_loan.tooltip_text = "超出当前剩余可贷额度 %s" % ThemeFactory.fmt_compact_money(avail_cr)
			else:
				ThemeFactory.style_role_button(b_loan, "gold" if ti_l == 0 else "secondary", 7)
				var amt_cap: int = amt
				b_loan.pressed.connect(func() -> void: on_action.call(StockSim.take_bank_loan(state, data, amt_cap), "cash"))
			op_grid.add_child(b_loan)
		var repay_pre: int = mini(state.debt, 250000)
		var b_rp1: Button = repayment_button(state, data, repay_pre, "提前还 %s" % ThemeFactory.fmt_compact_money(repay_pre) if repay_pre > 0 else "无待还本金", on_action)
		b_rp1.custom_minimum_size.y = btn_h_l
		op_grid.add_child(b_rp1)
		var b_rp2: Button = repayment_button(state, data, state.debt, "清偿 %s" % ThemeFactory.fmt_compact_money(state.debt) if state.debt > 0 else "无待还贷款", on_action)
		b_rp2.custom_minimum_size.y = btn_h_l
		op_grid.add_child(b_rp2)


# 还款风险在点击前可见；低于三个月的固定支出时，再点一次才扣款。
static func repayment_button(state: GameState, data: DataLoader, payment: int, label: String, action: Callable) -> Button:
	var preview := TurnEngine.repayment_preview(state, data, payment)
	var sound := "fanfare" if payment >= state.debt else "cash"
	var pay := func() -> void:
		action.call(TurnEngine.repay_debt(state, payment), sound)
	var btn: Button
	if preview.risk:
		btn = UiWidgets.make_confirm_action_button(label, "仅余%d月·确认还款" % preview.months, pay, "warning", 4.0, 30.0)
	else:
		btn = Button.new()
		btn.text = label
		ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_PRIMARY)
		UiWidgets.attach_button_juice(btn)
		btn.pressed.connect(pay)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size.y = ThemeFactory.eff_btn_height(30.0)
	btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	if state.debt <= 0:
		btn.disabled = true
		ThemeFactory.apply_disabled_state(btn, "当前无银行负债，无需还款")
	elif UiWidgets.apply_affordability(btn, state.cash, payment):
		btn.tooltip_text = "还款后现金 %s，剩余负债 %s，每月少付利息 %s。预计每月固定支出 %s，未含新进货。" % [
			ThemeFactory.fmt_money(preview.remaining), ThemeFactory.fmt_money(state.debt - payment),
			ThemeFactory.fmt_money(preview.interest_saved), ThemeFactory.fmt_money(preview.fixed)]
		btn.tooltip_text += " 本轮有至少 1 万元本金实际计息后，清债可获声望，每年限一次。"
		if preview.risk:
			btn.tooltip_text += " 余款不足三个月固定支出，建议先留足周转金。"
	return btn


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

	# 1990-12 沪深开市前：海淀科技信用社银行信贷视图
	if not StockSim.is_market_open(state):
		var bk_row: HBoxContainer = HBoxContainer.new()
		bk_row.add_theme_constant_override("separation", 10)
		box.add_child(bk_row)
		bk_row.add_child(UiWidgets.make_kpi_tile("公司可用现金", ThemeFactory.fmt_money(state.cash), ThemeFactory.COL_GREEN_DARK))
		bk_row.add_child(UiWidgets.make_kpi_tile("当前银行/高利负债", ThemeFactory.fmt_money(state.debt), ThemeFactory.COL_RED_DARK if state.debt > 0 else ThemeFactory.COL_MUTED))
		bk_row.add_child(UiWidgets.make_kpi_tile("银行最高可贷额度", ThemeFactory.fmt_compact_money(StockSim.max_bank_credit(state, data)), ThemeFactory.COL_TEAL))
		bk_row.add_child(UiWidgets.make_kpi_tile("证券交易所状态", "筹建中 (1990-12开市)", ThemeFactory.COL_AMBER_HOVER))
		render_credit_overview(box, state, data)

		var loan_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE)
		box.add_child(loan_card)
		var lv: VBoxContainer = VBoxContainer.new()
		lv.add_theme_constant_override("separation", 8)
		loan_card.add_child(lv)
		var loan_rate_pct: float = StockSim.effective_bank_loan_monthly_rate(state) * 100.0
		lv.add_child(UiWidgets.make_label("中关村海淀科技信用社 · 创业发展贷款（月息 %.2f%%）" % loan_rate_pct, 15, ThemeFactory.COL_TEXT, true))
		lv.add_child(UiWidgets.make_label("1980 年代资本市场尚未开放，创业公司扩张写字楼、研发新品与清偿高利贷主要依托海淀科技信贷。", 12, ThemeFactory.COL_MUTED))
		var lb_row: HFlowContainer = HFlowContainer.new()
		lb_row.add_theme_constant_override("h_separation", 10)
		lb_row.add_theme_constant_override("v_separation", 6)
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
			lb_row.add_child(repayment_button(state, data, rep_part, "偿还 %s 债务" % ThemeFactory.fmt_compact_money(rep_part), on_action))
			lb_row.add_child(repayment_button(state, data, state.debt, "结清全部债务", on_action))

		var pre_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		box.add_child(pre_card)
		var pv: VBoxContainer = VBoxContainer.new()
		pv.add_theme_constant_override("separation", 5)
		pre_card.add_child(pv)
		pv.add_child(UiWidgets.make_label("历史预告 · 中国证券交易所筹建中（预计 1990年12月 鸣锣开市）", 14, ThemeFactory.COL_AMBER_HOVER, true))
		var pd: Label = UiWidgets.make_label("• 1990年12月：上海/深圳证券交易所正式开业，本面板升级为【科创股市】，首批 6 只中关村科技股率先挂牌！\n• 1992年04月：南巡春风与股份制改造浪潮开启，正式开放【企业敲钟 IPO 上市】通道！\n• 1992—2026年：更多电脑、网络、移动与 AI 算力新股将随时代风口陆续 IPO 登陆主板。", 12, ThemeFactory.COL_TEXT_SUB)
		pd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pv.add_child(pd)
		return

	# ---------------- 1990-12 开市后：对照设计稿 #05 金融与资本中心 ----------------
	var listed: Array = StockSim.listed_stocks(state)
	var pval: int = state.stock_portfolio_value()
	var upnl: int = StockSim.portfolio_unrealized_pnl(state)
	var fmt_top: Callable = func(v: int) -> String:
		return ThemeFactory.fmt_compact_money(v) if absi(v) >= 10000000 else ThemeFactory.fmt_money(v)

	# 顶部 4 张核心英雄 KPI 牌（公司可用现金 / 持仓总市值 / 持仓浮动盈亏 / 银行最高可贷额度）
	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	box.add_child(krow)
	krow.add_child(UiWidgets.make_kpi_tile("公司可用现金", fmt_top.call(state.cash), ThemeFactory.COL_GOLD))
	krow.add_child(UiWidgets.make_kpi_tile("持仓总市值", fmt_top.call(pval), ThemeFactory.COL_AGENCY))
	var pnl_txt: String = "%s%s" % ["+" if upnl >= 0 else "", fmt_top.call(upnl)]
	krow.add_child(UiWidgets.make_kpi_tile("持仓浮动盈亏", pnl_txt, ThemeFactory.COL_RED_DARK if upnl >= 0 else ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("银行最高可贷额度", ThemeFactory.fmt_compact_money(StockSim.max_bank_credit(state, data)), ThemeFactory.COL_PRIMARY))

	var vp_w_fin: float = box.get_viewport_rect().size.x if box.is_inside_tree() else 1366.0
	var two_col_fin: bool = ThemeFactory.responsive_grid_columns(vp_w_fin, 2, 440.0) >= 2
	var split: BoxContainer = HBoxContainer.new() if two_col_fin else VBoxContainer.new()
	split.add_theme_constant_override("separation", 12)
	box.add_child(split)

	# ---------------- 左栏：中关村证券交易所 · 实时行情与交易 ----------------
	var exch_card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_AGENCY, ThemeFactory.COL_SURFACE_WARM, false, 10, 6)
	exch_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exch_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	exch_card.size_flags_stretch_ratio = 1.20
	split.add_child(exch_card)
	var ex_v: VBoxContainer = VBoxContainer.new()
	ex_v.add_theme_constant_override("separation", 4)
	exch_card.add_child(ex_v)
	ex_v.add_child(UiWidgets.make_dark_pine_header_bar("中关村证券交易所 · 实时行情与交易", "finance", "已挂牌 %d/%d 股" % [listed.size(), state.stocks.size()]))

	if listed.is_empty():
		var emp_s: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		ex_v.add_child(emp_s)
		emp_s.add_child(UiWidgets.make_label("当前尚无已挂牌交易的科创个股，请推进月度等待新股挂牌上市。", 12, ThemeFactory.COL_MUTED))
	else:
		var sel_stock: Dictionary = StockSim.get_stock(state, selected_stock_id)
		# 生效选中 id 放在数组里：GDScript 的 lambda 对局部 int 是按值捕获的，
		# 放在数组里才是按引用捕获，筛选回调才能读到「当前真正显示的那只」。
		var sel_id_holder: Array = [selected_stock_id]
		if sel_stock.is_empty() or not StockSim.is_stock_listed(state, sel_stock):
			sel_stock = listed[0]
			selected_stock_id = int(sel_stock["id"])
			sel_id_holder[0] = selected_stock_id

		var cnt_hw: int = 0
		var cnt_sw: int = 0
		var cnt_ai: int = 0
		var cnt_held: int = 0
		for sk_c in listed:
			var scd: Dictionary = sk_c as Dictionary
			if _stock_matches_filter(scd, data, "hardware"):
				cnt_hw += 1
			if _stock_matches_filter(scd, data, "software"):
				cnt_sw += 1
			if _stock_matches_filter(scd, data, "ai_comm"):
				cnt_ai += 1
			if _stock_matches_filter(scd, data, "held"):
				cnt_held += 1
		var filter_pills: HFlowContainer = UiWidgets.make_filter_pill_bar([
			{"id": "all", "label": "全部 (%d)" % listed.size(), "accent": ThemeFactory.COL_AGENCY},
			{"id": "hardware", "label": "电子硬件 (%d)" % cnt_hw, "accent": ThemeFactory.COL_GOLD},
			{"id": "software", "label": "软件 (%d)" % cnt_sw, "accent": ThemeFactory.COL_PRIMARY},
			{"id": "ai_comm", "label": "芯片通信AI (%d)" % cnt_ai, "accent": ThemeFactory.COL_AGENCY},
			{"id": "held", "label": "已持仓 (%d)" % cnt_held, "accent": ThemeFactory.COL_AMBER},
		], stock_filter, func(sel_f: Variant) -> void:
			stock_filter = String(sel_f)
			# 用 sel_id_holder 里「当前真正显示的那只」回传，而不是入参 selected_stock_id：
			# 入参是渲染入口时的旧值，筛选后选中项已改到首次匹配股，回传旧值会让上层选中态与
			# 列表高亮对不上（选中项在「首次匹配股↔原股」之间跳变）。
			on_select.call(int(sel_id_holder[0]))
		, ThemeFactory.COL_AGENCY, true)
		ex_v.add_child(filter_pills)

		var shown_stocks: Array = []
		for sk_f in listed:
			if _stock_matches_filter(sk_f as Dictionary, data, stock_filter):
				shown_stocks.append(sk_f)
		if not shown_stocks.is_empty() and not _stock_matches_filter(sel_stock, data, stock_filter):
			sel_stock = shown_stocks[0] as Dictionary
			selected_stock_id = int(sel_stock["id"])
			sel_id_holder[0] = selected_stock_id

		# 表格表头细条（左右内边距与行卡片 10px 及右侧 14px 滚动条槽严格对齐，列宽与行单元格 1:1 匹配）
		var hdr_m: MarginContainer = MarginContainer.new()
		hdr_m.add_theme_constant_override("margin_left", 10)
		hdr_m.add_theme_constant_override("margin_right", 24)
		ex_v.add_child(hdr_m)
		var tbl_hdr: HBoxContainer = HBoxContainer.new()
		tbl_hdr.add_theme_constant_override("separation", 6)
		hdr_m.add_child(tbl_hdr)
		var h_c1: Label = UiWidgets.make_label("股票代码及名称", 11, ThemeFactory.COL_MUTED, true)
		h_c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbl_hdr.add_child(h_c1)
		var h_c2: Label = UiWidgets.make_label("板块", 11, ThemeFactory.COL_MUTED, true)
		h_c2.custom_minimum_size = Vector2(64, 0)
		h_c2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tbl_hdr.add_child(h_c2)
		var h_c3: Label = UiWidgets.make_label("最新价", 11, ThemeFactory.COL_MUTED, true)
		h_c3.custom_minimum_size = Vector2(58, 0)
		h_c3.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tbl_hdr.add_child(h_c3)
		var h_c4: Label = UiWidgets.make_label("涨跌幅", 11, ThemeFactory.COL_MUTED, true)
		h_c4.custom_minimum_size = Vector2(60, 0)
		h_c4.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tbl_hdr.add_child(h_c4)
		var h_c5: Label = UiWidgets.make_label("持仓", 11, ThemeFactory.COL_MUTED, true)
		h_c5.custom_minimum_size = Vector2(62, 0)
		h_c5.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tbl_hdr.add_child(h_c5)

		var list_scroll: ScrollContainer = ScrollContainer.new()
		list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		list_scroll.custom_minimum_size = Vector2(0, 192)
		UiWidgets.configure_scroll(list_scroll, ScrollContainer.SCROLL_MODE_SHOW_NEVER)
		ex_v.add_child(list_scroll)

		var list_v: VBoxContainer = VBoxContainer.new()
		list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list_v.add_theme_constant_override("separation", 2)
		list_scroll.add_child(list_v)

		if shown_stocks.is_empty():
			var emp_f_hb: HBoxContainer = HBoxContainer.new()
			emp_f_hb.add_theme_constant_override("separation", 8)
			list_v.add_child(emp_f_hb)
			var emp_f_l: Label = UiWidgets.make_label("当前筛选分类暂无对应股票，可切回【全部】浏览完整挂牌列表。", 12, ThemeFactory.COL_MUTED)
			emp_f_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			emp_f_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			emp_f_hb.add_child(emp_f_l)
			var b_reset_sf: Button = Button.new()
			b_reset_sf.text = "显示全部挂牌股票"
			ThemeFactory.style_role_button(b_reset_sf, "agency", 6)
			b_reset_sf.pressed.connect(func() -> void:
				stock_filter = "all"
				on_select.call(selected_stock_id)
			)
			emp_f_hb.add_child(b_reset_sf)

		for i in range(shown_stocks.size()):
			var s: Dictionary = shown_stocks[i]
			var sid: int = int(s["id"])
			var cur_p: float = float(s["price"])
			var prev_p: float = float(s["prev_price"])
			var pct: float = ((cur_p - prev_p) / maxf(0.01, prev_p)) * 100.0
			var is_up_row: bool = pct >= 0.0
			var held: int = int(s.get("held_shares", 0))
			var is_sel: bool = (sid == selected_stock_id)
			var cat: Dictionary = data.categories_by_id.get(int(s.get("category_id", 0)), {})
			var short_c: String = String(cat.get("name", "科技")).split("/")[0].split("(")[0].left(4)

			# 对照 #05：暖白纸面行 + 选中态暖琥珀金框；触屏下放行滚动，松手且全局位移 < 10px 才选中
			var row_p: PanelContainer = PanelContainer.new()
			row_p.mouse_filter = Control.MOUSE_FILTER_PASS
			row_p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			row_p.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(26.0))
			var rbg: Color = ThemeFactory.COL_AMBER_SOFT if is_sel else ThemeFactory.COL_SURFACE_RAISED
			var rbd: Color = ThemeFactory.COL_GOLD if is_sel else ThemeFactory.COL_BORDER_LIGHT
			var row_sb: StyleBoxFlat = ThemeFactory.make_box(rbg, rbd, 7, 2 if is_sel else 1, 8 if is_sel else 9, 2, 1 if is_sel else 0)
			row_p.add_theme_stylebox_override("panel", row_sb)
			UiWidgets.bind_scroll_tap(row_p, func() -> void:
				_stock_list_scroll_y = list_scroll.scroll_vertical
				on_select.call(sid)
			)
			list_v.add_child(row_p)

			var rh: HBoxContainer = HBoxContainer.new()
			rh.add_theme_constant_override("separation", 6)
			rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_p.add_child(rh)

			var code_l: Label = UiWidgets.make_label(("✓ " if is_sel else "") + String(s["code"]), 11, ThemeFactory.COL_AMBER_HOVER if is_sel else ThemeFactory.COL_MUTED, true)
			code_l.custom_minimum_size = Vector2(70, 0)
			code_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(code_l)

			var nm_l: Label = UiWidgets.make_label(String(s["name"]), 13, ThemeFactory.COL_BRAND_NAVY if is_sel else ThemeFactory.COL_TEXT, true)
			nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm_l.clip_text = true
			nm_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(nm_l)

			var cat_b: PanelContainer = UiWidgets.make_badge(short_c, ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_TEXT_SUB)
			cat_b.custom_minimum_size = Vector2(64, 0)
			(cat_b.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cat_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(cat_b)

			var pr_l: Label = UiWidgets.make_label("¥%.2f" % cur_p, 13, ThemeFactory.COL_TEXT, true)
			pr_l.custom_minimum_size = Vector2(58, 0)
			pr_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			pr_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(pr_l)

			var pct_s: String = "%s%.1f%%" % ["+" if is_up_row else "−", absf(pct)]
			var pct_badge: PanelContainer = UiWidgets.make_badge(pct_s, ThemeFactory.COL_RED_SOFT if is_up_row else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_RED_DARK if is_up_row else ThemeFactory.COL_GREEN_DARK)
			pct_badge.custom_minimum_size = Vector2(60, 0)
			(pct_badge.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pct_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(pct_badge)

			var held_l: Label = UiWidgets.make_label(("持%d股" % held) if held > 0 else "—", 11, ThemeFactory.COL_AMBER_HOVER if held > 0 else ThemeFactory.COL_MUTED, held > 0)
			held_l.custom_minimum_size = Vector2(62, 0)
			held_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			held_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(held_l)

		if _stock_list_scroll_y > 0:
			list_scroll.set_deferred("scroll_vertical", _stock_list_scroll_y)
		if not shown_stocks.is_empty():
			# 暖白网格证券走势图
			var spark: StockSparkChart = StockSparkChart.new()
			spark.set_stock(sel_stock)
			ex_v.add_child(spark)

			# 交易操作栏
			var held_n: int = int(sel_stock.get("held_shares", 0))
			var avg_c: float = float(sel_stock.get("avg_cost", 0.0))
			var cur_val: int = int(round(float(held_n) * float(sel_stock.get("price", 0.0))))
			var pos_lbl: Label = UiWidgets.make_label("交易操作（当前持仓：%d 股  ·  均价：%s  ·  市值：%s  ·  累计落袋：%s%s）" % [
				held_n,
				("¥%.2f" % avg_c) if held_n > 0 else "—",
				ThemeFactory.fmt_compact_money(cur_val),
				"+" if state.stock_realized_profit >= 0 else "",
				ThemeFactory.fmt_compact_money(state.stock_realized_profit),
			], 11, ThemeFactory.COL_TEXT_SUB, true)
			pos_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ex_v.add_child(pos_lbl)

			if bool(sel_stock.get("is_player", false)) or int(sel_stock.get("id", -1)) == 999:
				var lock_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_AMBER_SOFT)
				ex_v.add_child(lock_card)
				var lock_lbl: Label = UiWidgets.make_label("上市公司合规监管：创始人原始股与公司库存股（ZGC8888）不可通过二级市场散户通道直接买卖；请使用右侧【本公司市值管理】执行股份回购或派发年度分红。", 12, ThemeFactory.COL_AMBER_HOVER, true)
				lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				lock_card.add_child(lock_lbl)
			else:
				var sel_id_cap: int = int(sel_stock["id"])
				var sel_pr_f: float = maxf(1.0, float(sel_stock.get("price", 10.0)))
				var fee_free_ui: bool = bool(state.founder_talent().get("stock_fee_free", false))
				var est_buy_total: Callable = func(sh_n: int) -> int:
					var g_f: float = sel_pr_f * float(sh_n)
					var f_i: int = 0 if fee_free_ui else maxi(10, int(round(g_f * StockSim.TRADE_FEE_RATE)))
					return int(ceil(g_f)) + f_i

				var buy_row: HBoxContainer = HBoxContainer.new()
				buy_row.add_theme_constant_override("separation", 6)
				# 精简双排交易台：第 1 行 4 枚高频快捷键（买100 / 买500 / 卖100 / 全部清仓），第 2 行吸附仓位滑块（25%–100% 买卖）
				ex_v.add_child(buy_row)
				for qty in [100, 500]:
					var bb: Button = Button.new()
					bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					bb.text = "买入 %d 股" % qty
					ThemeFactory.style_accent_button(bb, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED)
					var qv: int = qty
					UiWidgets.apply_affordability(bb, state.cash, int(est_buy_total.call(qv)))
					bb.pressed.connect(func() -> void: on_action.call(StockSim.buy_stock(state, sel_id_cap, qv), "cash"))
					buy_row.add_child(bb)

				var b_s1: Button = Button.new()
				b_s1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_s1.text = "卖出 100 股"
				b_s1.disabled = held_n < 100
				ThemeFactory.style_accent_button(b_s1, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
				b_s1.pressed.connect(func() -> void: on_action.call(StockSim.sell_stock(state, sel_id_cap, 100), "cash"))
				buy_row.add_child(b_s1)

				if held_n > 0:
					# 清仓使用琥珀警示色二次确认，与红色「买入」彻底区分防误点
					var b_sall: Button = UiWidgets.make_confirm_action_button(
						"全部清仓",
						"确认清仓?",
						func() -> void: on_action.call(StockSim.sell_stock(state, sel_id_cap, held_n), "cash"),
						"warning",
						3.0,
						28.0
					)
					b_sall.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					b_sall.tooltip_text = "卖出当前该股票全部 %d 股持仓（再次点击确认，防误触）" % held_n
					buy_row.add_child(b_sall)
				else:
					var b_sall_dis: Button = Button.new()
					b_sall_dis.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					b_sall_dis.text = "全部清仓"
					b_sall_dis.disabled = true
					ThemeFactory.style_role_button(b_sall_dis, "secondary", 7)
					buy_row.add_child(b_sall_dis)

				# v3.0 零键盘吸附仓位滑块（0% / 25% / 50% / 75% / 100%）：鼠标与 Android 触屏一键拖动建仓/减仓
				var sl_card: PanelContainer = PanelContainer.new()
				sl_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_BORDER_LIGHT, 10, 1, 10, 4))
				ex_v.add_child(sl_card)
				var sl_hb: HBoxContainer = HBoxContainer.new()
				sl_hb.add_theme_constant_override("separation", 8)
				sl_card.add_child(sl_hb)
				var eff_unit_sl: float = sel_pr_f * (1.0 if fee_free_ui else (1.0 + StockSim.TRADE_FEE_RATE))
				var sl_pct_state: Array = [25]
				var sl_lbl: Label = UiWidgets.make_label("仓位滑块 25%", 12, ThemeFactory.COL_BRAND_NAVY, true)
				sl_lbl.custom_minimum_size = Vector2(96, 0)
				sl_hb.add_child(sl_lbl)
				var pos_slider: HSlider = HSlider.new()
				pos_slider.min_value = 0.0
				pos_slider.max_value = 100.0
				pos_slider.step = 25.0
				pos_slider.value = 25.0
				pos_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				pos_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				sl_hb.add_child(pos_slider)
				var b_sl_buy: Button = Button.new()
				b_sl_buy.text = "按比例买"
				ThemeFactory.style_accent_button(b_sl_buy, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED)
				var b_sl_sell: Button = Button.new()
				b_sl_sell.text = "按比例卖"
				ThemeFactory.style_accent_button(b_sl_sell, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN)
				var sync_slider_btns: Callable = func(val_f: float) -> void:
					var pv: int = int(round(val_f))
					sl_pct_state[0] = pv
					var buy_sh: int = int(floor((float(maxi(0, state.cash)) * (float(pv) / 100.0)) / eff_unit_sl / 100.0)) * 100
					var sell_sh: int = (held_n if pv >= 100 else maxi(1, int(round(float(held_n) * (float(pv) / 100.0))))) if (pv > 0 and held_n > 0) else 0
					sl_lbl.text = "仓位 %d%%" % pv
					b_sl_buy.text = "买 %d股" % buy_sh if buy_sh > 0 else "按比例买"
					b_sl_buy.disabled = pv <= 0 or buy_sh <= 0 or state.cash < int(est_buy_total.call(buy_sh))
					b_sl_sell.text = "卖 %d股" % sell_sh if sell_sh > 0 else "按比例卖"
					b_sl_sell.disabled = pv <= 0 or held_n <= 0 or sell_sh <= 0
				pos_slider.value_changed.connect(sync_slider_btns)
				sync_slider_btns.call(25.0)
				b_sl_buy.pressed.connect(func() -> void:
					var pv_b: int = int(sl_pct_state[0])
					var b_sh: int = int(floor((float(maxi(0, state.cash)) * (float(pv_b) / 100.0)) / eff_unit_sl / 100.0)) * 100
					if b_sh > 0:
						on_action.call(StockSim.buy_stock(state, sel_id_cap, b_sh), "cash")
				)
				b_sl_sell.pressed.connect(func() -> void:
					var pv_s: int = int(sl_pct_state[0])
					var s_sh: int = held_n if pv_s >= 100 else maxi(1, int(round(float(held_n) * (float(pv_s) / 100.0))))
					if held_n > 0 and s_sh > 0:
						on_action.call(StockSim.sell_stock(state, sel_id_cap, mini(held_n, s_sh)), "cash")
				)
				sl_hb.add_child(b_sl_buy)
				sl_hb.add_child(b_sl_sell)

		var nxt_unlisted: Dictionary = StockSim.next_unlisted_stock(state)
		if not nxt_unlisted.is_empty():
			ex_v.add_child(UiWidgets.make_label("下批新股 IPO 预告：%d年%02d月【%s】等陆续挂牌" % [
				int(nxt_unlisted.get("list_year", 1992)), int(nxt_unlisted.get("list_month", 5)), String(nxt_unlisted.get("name", ""))
			], 11, ThemeFactory.COL_MUTED))

	# ---------------- 右栏：本公司市值管理（IPO / 回购 / 分红）+ 银行授信 ----------------
	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.00
	right_col.add_theme_constant_override("separation", 6)
	split.add_child(right_col)

	var ipo_req: Dictionary = StockSim.ipo_requirements(state, data)
	var ipo_open: bool = bool(ipo_req.get("open", false))
	var ipo_card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(
		ThemeFactory.COL_GOLD if (state.ipo_completed or bool(ipo_req["eligible"])) else ThemeFactory.COL_PRIMARY,
		ThemeFactory.COL_SURFACE_WARM,
		true, 8, 6
	)
	right_col.add_child(ipo_card)
	var iv: VBoxContainer = VBoxContainer.new()
	iv.add_theme_constant_override("separation", 5)
	ipo_card.add_child(iv)
	var is_privatized: bool = state.listing_venue == "privatized"
	var is_listed_now: bool = state.ipo_completed and not is_privatized
	var ticker_code: String = "NA8888" if state.listing_venue == "na" else ("NA8888 / HK" if state.listing_venue == "dual" else "ZGC8888")
	var venue_title: String = "北美科技板" if state.listing_venue == "na" else ("北美+香港双地挂牌" if state.listing_venue == "dual" else "主板上市")
	var ipo_hdr_r: String = "已私有化退市" if is_privatized else (("代码 " + ticker_code) if is_listed_now else ("主板通道开放" if ipo_open else "1992-04开放"))
	iv.add_child(UiWidgets.make_dark_pine_header_bar("本公司市值管理 · " + ("私有化归档" if is_privatized else ("已上市" if is_listed_now else "IPO 筹备")), "trophy", ipo_hdr_r))

	if is_privatized:
		var priv_l: Label = UiWidgets.make_label("%s 已完成私有化要约摘牌，转为非上市独资架构（二级市场回购、分红与定增已关闭）。" % state.company_name, 12, ThemeFactory.COL_TEXT_SUB, true)
		priv_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		iv.add_child(priv_l)
	elif is_listed_now:
		var own_sh: int = 0
		var total_sh: int = 0
		var own_pr: float = 18.0
		var avg_pr_ref: float = 18.0
		for sk_p in state.stocks:
			if bool(sk_p.get("is_player", false)) or int(sk_p.get("id", -1)) == 999:
				own_sh = int(sk_p.get("held_shares", 0))
				total_sh = int(sk_p.get("total_shares", 0))
				own_pr = float(sk_p.get("price", 18.0))
				avg_pr_ref = maxf(1.0, float(sk_p.get("avg_cost", own_pr)))
				break
		var eff_tot_sh: int = maxi(own_sh, total_sh) if total_sh > 0 else maxi(1, own_sh) * 10
		var own_eq_val: int = int(round(float(own_sh) * own_pr))
		var scaled_ipo_val: int = int(round(float(state.ipo_valuation) * own_pr / avg_pr_ref)) if state.ipo_valuation > 0 else 0
		var mkt_cap_est: int = maxi(scaled_ipo_val, int(round(float(eff_tot_sh) * own_pr))) if (total_sh > 0 or own_sh > 0) else state.ipo_valuation
		var founder_pct: float = clampf(float(own_sh) * 100.0 / float(maxi(1, eff_tot_sh)), 0.0, 100.0)
		var float_pct: float = maxf(0.0, 100.0 - founder_pct)
		var conf_tag: String = "强劲 AA" if state.reputation >= 75 else ("稳健 A" if state.reputation >= 50 else "观察 B")
		iv.add_child(UiWidgets.make_label("%s 股份有限公司（%s · %s）" % [state.company_name, ticker_code, venue_title], 12, ThemeFactory.COL_TEXT_SUB, true))
		iv.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "当前股价", "value": "¥%.2f" % own_pr, "sub": "创始人持 %d股" % own_sh, "color": ThemeFactory.COL_TEXT},
			{"label": "总市值", "value": ThemeFactory.fmt_compact_money(mkt_cap_est), "sub": "持股市值 %s" % ThemeFactory.fmt_compact_money(own_eq_val), "color": ThemeFactory.COL_GOLD_DARK},
			{"label": "市场信心", "value": conf_tag, "sub": "声望 %s" % state.fmt_rep(), "color": ThemeFactory.COL_PRIMARY},
		], true))
		var struct_lbl: Label = UiWidgets.make_label("创始人持股 %.1f%%  |  公众流通 %.1f%%  |  总股本 %s股" % [founder_pct, float_pct, ThemeFactory.fmt_compact_money(eff_tot_sh).trim_prefix("¥")], 12, ThemeFactory.COL_MUTED, true)
		struct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		struct_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		iv.add_child(struct_lbl)

		var bb_pv: Dictionary = StockSim.share_buyback_preview(state)
		var bb_cd: int = int(bb_pv.get("cooldown_left", 0))
		var bb_exhausted: bool = bool(bb_pv.get("float_exhausted", false))
		var bb_cost: int = int(bb_pv.get("cost", 500000))
		var b_bb: Button = Button.new()
		b_bb.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(36.0))
		b_bb.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		b_bb.text = "流通股已全额回购" if bb_exhausted else (("回购冷却 · 剩%d月" % bb_cd) if bb_cd > 0 else ("股份回购 · %s" % ThemeFactory.fmt_compact_money(bb_cost)))
		b_bb.tooltip_text = "二级市场股份回购（%s）：按市价回购公众流通股、股价拉升约 +%.1f%%、声望 +3（6 个月冷却）" % [ThemeFactory.fmt_money(bb_cost), float(bb_pv.get("price_boost_pct", 0.5))]
		ThemeFactory.style_role_button(b_bb, "gold", 7)
		if bb_exhausted or bb_cd > 0 or not bool(bb_pv.get("can_afford", false)):
			b_bb.disabled = true
		b_bb.pressed.connect(func() -> void: on_action.call(StockSim.execute_share_buyback(state), "fanfare"))
		iv.add_child(b_bb)

		var dv_pv: Dictionary = StockSim.annual_dividend_preview(state)
		var dv_paid: bool = bool(dv_pv.get("already_paid", false))
		var dv_cost: int = int(dv_pv.get("cost", 250000))
		var b_dv: Button = Button.new()
		b_dv.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(36.0))
		b_dv.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		b_dv.text = ("%d 年度分红已派发" % state.year) if dv_paid else ("现金分红 · %s（声望+4）" % ThemeFactory.fmt_compact_money(dv_cost))
		b_dv.tooltip_text = "向公众股东派发年度现金分红（%s）：股价稳步上扬 +4.5%%、声望 +4（每年限 1 次，要求现金 ≥ 2 倍分红额）" % ThemeFactory.fmt_money(dv_cost)
		ThemeFactory.style_role_button(b_dv, "positive", 7)
		if dv_paid or not bool(dv_pv.get("can_afford", false)):
			b_dv.disabled = true
		b_dv.pressed.connect(func() -> void: on_action.call(StockSim.distribute_annual_dividend(state), "fanfare"))
		iv.add_child(b_dv)

		# v3.1 定向增发募资（要现金 vs 要股权/市值/口碑的真实资本权衡）
		var so_pv: Dictionary = StockSim.secondary_offering_preview(state, data)
		var so_cd: int = int(so_pv.get("cooldown_left", 0))
		var so_rem: int = int(so_pv.get("remaining_uses", 0))
		var so_max: int = int(so_pv.get("max_uses", StockSim.MAX_SECONDARY_OFFERINGS))
		var so_amt: int = int(so_pv.get("raise_amount", 600000))
		var so_dil: int = int(so_pv.get("equity_dilution_pct", 10))
		var b_so: Button = Button.new()
		b_so.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34.0))
		b_so.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		if so_rem <= 0:
			b_so.text = "定向增发已用尽（%d/%d）" % [so_max, so_max]
		elif so_cd > 0:
			b_so.text = "定增冷却 · 剩%d月（余%d/%d）" % [so_cd, so_rem, so_max]
		else:
			b_so.text = "定向增发 · +%s（稀释%d%%·余%d）" % [ThemeFactory.fmt_compact_money(so_amt), so_dil, so_rem]
		b_so.tooltip_text = "向机构定向增发新股净募资 %s，但会真实稀释 %d%% 创始人净股权、打压股价 -14%% 与声望 -5（36 个月冷却，终身限 %d 次）" % [ThemeFactory.fmt_compact_money(so_amt), so_dil, so_max]
		ThemeFactory.style_role_button(b_so, "neutral", 7)
		if so_cd > 0 or so_rem <= 0:
			b_so.disabled = true
		b_so.pressed.connect(func() -> void: on_action.call(StockSim.execute_secondary_offering(state, data), "cash"))
		iv.add_child(b_so)

		if state.listing_venue == "na" and ipo_open:
			var b_ret_zgc: Button = Button.new()
			b_ret_zgc.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34.0))
			b_ret_zgc.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			var dual_elig: bool = bool(ipo_req.get("eligible", false))
			var ok_eq_z: bool = bool(ipo_req.get("ok_eq", true))
			var ret_board := ProgressionSim.listing_board_label(state.year, state.month)
			b_ret_zgc.text = "回归境内%s二次敲钟（升级双地挂牌）" % ret_board if dual_elig else ("外部股比已满 45%% 红线" if not ok_eq_z else "境内回流双挂牌条件未满")
			b_ret_zgc.tooltip_text = "北美挂牌企业回归境内主板/%s公开发行，升级为双地挂牌并补充本币募资（需满足境内上市四项指标且外部股比留有至少 6%% 余量）" % ret_board
			b_ret_zgc.disabled = not dual_elig
			ThemeFactory.style_role_button(b_ret_zgc, "gold", 7)
			b_ret_zgc.pressed.connect(func() -> void: on_action.call(StockSim.execute_ipo(state, data), "fanfare"))
			iv.add_child(b_ret_zgc)

		# v3.1 年度业绩指引对赌（1-9 月发布承诺，12 月开奖）
		var g_info: Dictionary = StockSim.ipo_guidance_info(state)
		if bool(g_info.get("active", false)):
			var g_cur: Dictionary = g_info.get("current", {}) as Dictionary
			var g_prog: int = int(g_info.get("progress_rev", 0))
			var g_tgt: int = maxi(1, int(g_info.get("target_rev", 1)))
			var g_pct: int = mini(100, int(round(float(g_prog) * 100.0 / float(g_tgt))))
			var g_lbl: Label = UiWidgets.make_label("本年业绩指引【%s】：%s / %s（%d%% · 12月兑现）" % [
				String(g_cur.get("label", "")), ThemeFactory.fmt_compact_money(g_prog), ThemeFactory.fmt_compact_money(g_tgt), g_pct
			], 11, ThemeFactory.COL_GREEN_DARK if g_pct >= 100 else ThemeFactory.COL_PRIMARY, true)
			g_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			iv.add_child(g_lbl)
		elif bool(g_info.get("available", false)):
			var g_hdr_l: Label = UiWidgets.make_label("发布 %d 年度业绩指引（12 月考核：兑现涨股价/失约回调）：" % state.year, 11, ThemeFactory.COL_TEXT_SUB, true)
			g_hdr_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			iv.add_child(g_hdr_l)
			var g_row: HBoxContainer = HBoxContainer.new()
			g_row.add_theme_constant_override("separation", 5)
			iv.add_child(g_row)
			for t_raw in (g_info.get("tiers", []) as Array):
				var td: Dictionary = t_raw as Dictionary
				var t_id: String = String(td.get("tier", "balanced"))
				var bt: Button = Button.new()
				bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				bt.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
				bt.text = String(td.get("label", ""))
				bt.tooltip_text = "目标营收 %s：达标股价 +%d%%/声望 +%d；未达标股价 %d%%/声望 %d" % [
					ThemeFactory.fmt_compact_money(int(td.get("target", 0))), int(td.get("win_p", 0)), int(td.get("win_r", 0)), int(td.get("lose_p", 0)), int(td.get("lose_r", 0))
				]
				ThemeFactory.style_role_button(bt, "gold" if t_id == "aggressive" else ("positive" if t_id == "balanced" else "neutral"), 6)
				bt.pressed.connect(func() -> void: on_action.call(StockSim.set_ipo_guidance(state, t_id), "click"))
				g_row.add_child(bt)
		elif bool(g_info.get("settled_this_year", false)):
			var g_done_l: Label = UiWidgets.make_label("%d 年度业绩指引已于 12 月结算完毕，明年 1 月可再发布。" % state.year, 11, ThemeFactory.COL_MUTED)
			g_done_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			iv.add_child(g_done_l)
	else:
		if ipo_open:
			var ipo_h_l: Label = UiWidgets.make_label("主板敲钟上市资格核验（达成全部 4 项即可 IPO 募资）：", 12, ThemeFactory.COL_TEXT, true)
			ipo_h_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			iv.add_child(ipo_h_l)
		else:
			var wait_l: Label = UiWidgets.make_label("企业 IPO 上市通道将于 1992年04月 南巡股份制改造浪潮后正式开放（可提前对照筹备上市指标）：", 12, ThemeFactory.COL_AMBER_HOVER, true)
			wait_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			iv.add_child(wait_l)
		var req_grid: GridContainer = GridContainer.new()
		req_grid.columns = 2
		req_grid.add_theme_constant_override("h_separation", 6)
		req_grid.add_theme_constant_override("v_separation", 6)
		iv.add_child(req_grid)
		for req_it in [
			{"t": "净资产 ≥ %s" % ThemeFactory.fmt_compact_money(int(ipo_req.get("need_net_worth", 3000000))), "ok": bool(ipo_req["ok_nw"])},
			{"t": "企业声望 ≥ 60", "ok": bool(ipo_req["ok_rep"])},
			{"t": "自研上市 ≥ 2款", "ok": bool(ipo_req["ok_prod"])},
			{"t": "负债 ≤ 25%净资产", "ok": bool(ipo_req.get("ok_debt", true))},
		]:
			var rok: bool = bool(req_it["ok"])
			var rb: Control = UiWidgets.make_badge(("✓ " if rok else "○ ") + String(req_it["t"]), ThemeFactory.COL_GREEN_SOFT if rok else ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_GREEN_DARK if rok else ThemeFactory.COL_TEXT_SUB)
			rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			req_grid.add_child(rb)

		var b_ipo: Button = Button.new()
		b_ipo.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
		b_ipo.text = "敲钟 IPO 上市（募集巨额资本）" if ipo_open else "待 1992年04月 开放主板 IPO 通道"
		b_ipo.disabled = (not ipo_open) or (not bool(ipo_req["eligible"]))
		ThemeFactory.style_role_button(b_ipo, "gold", 7)
		b_ipo.pressed.connect(func() -> void: on_action.call(StockSim.execute_ipo(state, data), "fanfare"))
		iv.add_child(b_ipo)

	# 右栏下方：双轨现金流与商业银行授信操作卡（对照 #23，内部已内聚 2×2 借贷/提前还贷/一键全额清偿操作区）
	render_credit_overview(right_col, state, data, true, on_action)
