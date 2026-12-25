extends RefCounted

# 从经营总览进入独立详情页，复用看板的滚动容器和返回逻辑。
static func _line(parent: Control, copy: String, color: Color = ThemeFactory.COL_TEXT, bold: bool = false, size: int = 13) -> Label:
	var label := UiWidgets.make_label(copy, size, color, bold)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


static func _button(parent: Control, copy: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = copy
	btn.custom_minimum_size.y = ThemeFactory.eff_btn_height(34)
	ThemeFactory.style_hud_button(btn, ThemeFactory.COL_PRIMARY, 7, 11, 5)
	btn.pressed.connect(action)
	UiWidgets.attach_button_juice(btn)
	parent.add_child(btn)
	return btn


static func _panel(parent: Control, color: Color) -> VBoxContainer:
	var card := UiWidgets.make_card(color, ThemeFactory.COL_SURFACE_RAISED)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	return box


static func overview(body: VBoxContainer, state: GameState, on_tab: Callable, notify: Callable) -> void:
	var strip := PanelContainer.new()
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 9, 1, 12, 3))
	body.add_child(strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	strip.add_child(row)
	var current := TradeContracts.active(state)
	var summary := "三类履约完成 · 选择合作权益" if TradeContracts.all_won(state) and TradeContracts.partner(state).is_empty() else "季度合约 · 用三个月争取合作奖金"
	if not current.is_empty():
		var q := TradeContracts.offer(current.era, current.route)
		summary = "%s · %s / %s · 还剩 %d 个月" % [q.name, TradeContracts.amount(current.route, TradeContracts.total(current)),
			TradeContracts.amount(current.route, current.target), TradeContracts.TERM - current.samples.size()]
	_line(row, summary, ThemeFactory.COL_PRIMARY, true)
	_button(row, "经营复盘 →", func() -> void: on_tab.call(5))
	_button(row, "季度合约 →", func() -> void: on_tab.call(4))
	if state.guide_paused:
		_button(row, "恢复引导", func() -> void:
			state.guide_paused = false
			notify.call({"ok": true, "msg": "已恢复起步引导"})
		)


static func render(body: VBoxContainer, state: GameState, data: DataLoader, on_tab: Callable, notify: Callable, open_panel: Callable) -> void:
	var era := TradeContracts.era_index(state.year)
	var current := TradeContracts.active(state)
	var header := HBoxContainer.new()
	body.add_child(header)
	_line(header, "季度合约  /  %s" % TradeContracts.ERAS[era].label, ThemeFactory.COL_BRAND_NAVY, true, ThemeFactory.FONT_HERO)
	ExecBriefPanel.add_shortcut(header, state, data, open_panel)
	_button(header, "返回经营总览", func() -> void: on_tab.call(0))
	if TradeContracts.all_won(state):
		var chosen := TradeContracts.partner(state)
		if not chosen.is_empty():
			_line(body, "本时代已生效 · %s" % TradeContracts.PARTNERS[chosen], ThemeFactory.COL_GREEN_DARK, true)
		else:
			_line(body, "三类合约已达成。选择一项权益，立即生效，进入下一时代后失效。本时代不可更改。", ThemeFactory.COL_PRIMARY, true)
			for key in TradeContracts.PARTNERS:
				var choice := String(key)
				if choice == "supplier" and state.challenge_mode == "pure_rd":
					continue
				_button(body, TradeContracts.PARTNERS[choice], func() -> void: notify.call(TradeContracts.choose_partner(state, choice)))
	elif current.is_empty():
		_line(body, "任选一项，含本月共三个月。签约即付推广费，期满达标自动发放奖金。未达标不退费，可重新挑战。", ThemeFactory.COL_TEXT, true)
		_line(body, "只统计月结零售。分销提货、订单和清仓回收不计入。目标取基础值与近三个月实绩的 105% 中较高者，签约后固定。", ThemeFactory.COL_TEXT_SUB)
		var fixed := TurnEngine.estimate_monthly_fixed_cost(state, data)
		var grid := GridContainer.new()
		grid.columns = 1 if body.get_viewport_rect().size.x < 1050 or ThemeFactory.touch_mode_active else 3
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 9)
		body.add_child(grid)
		for route in TradeContracts.ROUTES:
			_offer_card(grid, state, route, fixed, notify)
	else:
		_active_card(body, state, data, current, open_panel)
	var records := state.contract_book.values()
	records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.start > b.start)
	var won := 0
	for rec: Dictionary in records:
		if TradeContracts.won(rec):
			won += 1
	_line(body, "合作档案  ·  已履约 %d 项" % won, ThemeFactory.COL_BRAND_NAVY, true, ThemeFactory.FONT_SECTION)
	_line(body, "每个时代每项仅能获奖一次。重试会替换同一项目上次的失败记录。", ThemeFactory.COL_TEXT_SUB)
	for rec: Dictionary in records:
		if rec.samples.size() < TradeContracts.TERM:
			continue
		var q := TradeContracts.offer(rec.era, rec.route)
		var success := TradeContracts.won(rec)
		var color := ThemeFactory.COL_GREEN_DARK if success else ThemeFactory.COL_RED_DARK
		var result := _panel(body, color)
		var net := int(q.bonus) - int(q.fee) if success else -int(q.fee)
		_line(result, "%s  ·  %s  ·  %s  ·  合约净收支 %s" % [TradeContracts.month_label(rec.start + TradeContracts.TERM - 1),
			q.name, "履约成功" if success else "未达标", ThemeFactory.fmt_money(net)], color, true)
		_line(result, _breakdown(rec), ThemeFactory.COL_TEXT_SUB)
		if not success:
			_line(result, "还差 %s。%s" % [TradeContracts.amount(rec.route, rec.target - TradeContracts.total(rec)), q.tip])


static func _offer_card(grid: GridContainer, state: GameState, route: String, fixed: int, notify: Callable) -> void:
	var q := TradeContracts.quote(state, route)
	var accent: Color = {"volume": ThemeFactory.COL_AGENCY_DARK, "margin": ThemeFactory.COL_GOLD_DARK, "original": ThemeFactory.COL_GREEN_DARK}[route]
	var box := _panel(grid, accent)
	_line(box, q.name, accent, true, ThemeFactory.FONT_SECTION)
	var completed: Dictionary = state.contract_book.get(q.key, {})
	if TradeContracts.won(completed):
		_line(box, "✓ 已履约  ·  %s" % TradeContracts.month_label(completed.start + TradeContracts.TERM - 1), ThemeFactory.COL_GREEN_DARK, true, 15)
		_line(box, "签约目标  %s" % TradeContracts.amount(route, completed.target), ThemeFactory.COL_TEXT_SUB)
		_line(box, "%s实绩  %s" % [q.label, TradeContracts.amount(route, TradeContracts.total(completed))], accent, true)
		_line(box, "奖金扣费后 +%s" % ThemeFactory.fmt_money(q.bonus - q.fee), ThemeFactory.COL_GREEN_DARK, true)
		_line(box, "奖金已入账，本时代不可重复签约。", ThemeFactory.COL_TEXT_SUB)
		return
	_line(box, "%s目标  %s" % [q.label, TradeContracts.amount(route, q.target)], ThemeFactory.COL_TEXT, true, 15)
	var pace := TradeContracts.amount(route, ceili(q.target / 3.0))
	_line(box, "每月平均需 %s" % pace, accent)
	var last := "不足三个月" if q.recent == null else TradeContracts.amount(route, q.recent)
	_line(box, "近三月实绩  %s" % last, ThemeFactory.COL_TEXT_SUB)
	var tip := _line(box, q.tip, ThemeFactory.COL_TEXT_SUB)
	tip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_line(box, "推广费 %s   /   奖金 %s" % [ThemeFactory.fmt_money(q.fee), ThemeFactory.fmt_money(q.bonus)])
	_line(box, "奖金扣费后 +%s" % ThemeFactory.fmt_money(q.bonus - q.fee), ThemeFactory.COL_GREEN_DARK, true)
	if q.reason.is_empty():
		var balance: int = state.cash - q.fee
		var risk := balance < fixed * TradeContracts.TERM
		_line(box, "付费后余 %s%s" % [ThemeFactory.fmt_money(balance), "，不足三个月固定支出" if risk else ""],
			ThemeFactory.COL_RED_DARK if risk else ThemeFactory.COL_TEXT_SUB)
		var sign := UiWidgets.make_confirm_action_button("签约 · %s" % q.label, "确认支付 %s" % ThemeFactory.fmt_money(q.fee),
			func() -> void: notify.call(TradeContracts.sign_contract(state, route), "stamp"),
			"gold", 4.0, 38.0)
		sign.name = "Sign_" + route
		box.add_child(sign)
	else:
		_line(box, q.reason, ThemeFactory.COL_MUTED, true)


static func _breakdown(record: Dictionary) -> String:
	var labels := PackedStringArray()
	for i in record.samples.size():
		labels.append("%s  %s" % [TradeContracts.month_label(record.start + i), TradeContracts.amount(record.route, record.samples[i])])
	return "%s    合计 %s / %s" % ["   ·   ".join(labels), TradeContracts.amount(record.route, TradeContracts.total(record)),
		TradeContracts.amount(record.route, record.target)]


static func _active_card(body: VBoxContainer, state: GameState, data: DataLoader, record: Dictionary, open_panel: Callable) -> void:
	var q := TradeContracts.offer(record.era, record.route)
	var box := _panel(body, ThemeFactory.COL_PRIMARY)
	var remaining: int = TradeContracts.TERM - record.samples.size()
	var gap := maxi(0, record.target - TradeContracts.total(record))
	_line(box, "%s   /   %s   ·   %s 底结算" % [q.name, q.label, TradeContracts.month_label(record.start + TradeContracts.TERM - 1)],
		ThemeFactory.COL_BRAND_NAVY, true, ThemeFactory.FONT_SECTION)
	_line(box, "剩余 %d 个月  ·  已付 %s  ·  达标奖金 %s" % [remaining, ThemeFactory.fmt_money(q.fee), ThemeFactory.fmt_money(q.bonus)])
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 12
	bar.show_percentage = false
	bar.value = clampf(100.0 * TradeContracts.total(record) / maxf(1.0, float(record.target)), 0.0, 100.0)
	bar.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, Color.TRANSPARENT, 5, 0, 0, 0))
	bar.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY, Color.TRANSPARENT, 5, 0, 0, 0))
	box.add_child(bar)
	_line(box, _breakdown(record), ThemeFactory.COL_TEXT, true)
	var pacing := "当前达到目标，按第三个月末累计实绩结算。"
	if gap > 0:
		pacing = "还差 %s，剩余每月平均需 %s。" % [TradeContracts.amount(record.route, gap), TradeContracts.amount(record.route, ceili(float(gap) / float(maxi(1, remaining))))]
	_line(box, pacing, ThemeFactory.COL_GREEN_DARK, true)
	if gap > 0:
		var stock := 0
		for item in state.own_products:
			if record.route != "original" or not item.get("acquired_from_rival", false):
				stock += int(item.get("stock", 0))
		if record.route != "original":
			for item in state.agencies:
				stock += int(item.get("stock", 0))
		var suggestion: String = q.tip
		var planned := 0
		if state.auto_restock_active():
			for row in MarketSim.bulk_restock_plan(state, true, data).items:
				if record.route == "original" and (row.kind != "own" or MarketSim._find_product_by_key(state, "own:%d" % row.id).get("acquired_from_rival", false)):
					continue
				planned += int(row.qty)
		if state.auto_orders_active() and not state.protect_retail and not state.pending_orders.is_empty():
			suggestion = "订单优先可能用完现货。想保住零售销量，可到货架切换为门店留货。"
		elif stock + planned == 0 or (record.route != "margin" and (stock + planned) * remaining < gap):
			suggestion = "现货不足一个月的目标，优先补货或安排生产。"
		elif planned > 0:
			suggestion = "销售前预计自动补货 %d 件，交单后剩余现货可供零售。" % planned
		elif state.last_store_overflow_pct > 0:
			suggestion = "上月客流溢出 %d%%，请先检查卖场容量。" % state.last_store_overflow_pct
		elif record.route != "margin" and not record.samples.is_empty() and record.samples.back() * remaining < gap:
			suggestion = "上月销量低于所需节奏。先检查定价和曝光，再增加库存。"
		_line(box, "相关库存 %d 件  ·  %s" % [stock, suggestion])
	_line(box, "只计月结零售，不含订单、下游分销和清仓回收。零售毛利扣除库存成本和销售渠道费用。", ThemeFactory.COL_TEXT_SUB)
	_button(box, "前往卖场调整定价和库存 →", func() -> void: open_panel.call("market", 0))
