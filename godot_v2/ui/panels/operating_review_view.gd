extends RefCounted

const Review := preload("res://core/operating_review.gd")


static func _label(parent: Control, copy: String, color: Color = ThemeFactory.COL_TEXT, size: int = 13) -> Label:
	var label := UiWidgets.make_label(copy, size, color, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


static func _button(parent: Control, copy: String) -> Button:
	var button := Button.new()
	button.text = copy
	button.custom_minimum_size = Vector2(112, ThemeFactory.eff_btn_height(36))
	ThemeFactory.style_ghost_button(button, ThemeFactory.COL_PRIMARY)
	UiWidgets.attach_button_juice(button)
	parent.add_child(button)
	return button


static func _signed(value: int, exact := false) -> String:
	return ("+" if value > 0 else "") + (ThemeFactory.fmt_money(value) if exact else ThemeFactory.fmt_compact_money(value))


static func _color(value: int) -> Color:
	return ThemeFactory.COL_RED_DARK if value < 0 else ThemeFactory.COL_GREEN_DARK


static func _month(body: VBoxContainer, rec: Dictionary) -> void:
	var earned := Review.profit(rec)
	var delta := Review.cash_change(rec)
	var panel := UiWidgets.make_card(_color(earned), ThemeFactory.COL_SURFACE_RAISED)
	body.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	panel.add_child(content)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	content.add_child(row)
	_label(row, String(rec.get("date", "已结算")), ThemeFactory.COL_BRAND_NAVY, 14)
	_label(row, "营收 " + ThemeFactory.fmt_compact_money(Review.revenue(rec)))
	_label(row, "净利 " + _signed(earned), _color(earned))
	_label(row, "现金 " + _signed(delta), _color(delta))
	var toggle := _button(row, "查看明细")
	var details := VBoxContainer.new()
	details.visible = false
	content.add_child(details)
	_label(details, "营业收入 %s  −  销售成本 %s  −  固定成本 %s  −  运营成本（含折旧） %s  =  营业净利 %s" % [
		ThemeFactory.fmt_money(Review.revenue(rec)), ThemeFactory.fmt_money(int(rec.get("sales_cogs", 0))),
		ThemeFactory.fmt_money(int(rec.get("fixed_cost", 0))), ThemeFactory.fmt_money(Review.operating_cost(rec)), _signed(earned, true)
	], ThemeFactory.COL_TEXT_SUB)
	var service_cost := int(rec.get("service_cost", 0))
	if service_cost > 0:
		_label(details, "运营支出含售后与技术支持 %s" % ThemeFactory.fmt_money(service_cost), ThemeFactory.COL_TEXT_SUB)
	var parts := PackedStringArray(["营业净利 " + _signed(earned, true)])
	for part in Review.adjustments(rec):
		parts.append("%s %s" % [part[0], _signed(int(part[1]), true)])
	_label(details, "  ·  ".join(parts) + "  =  现金变动 " + _signed(delta, true), ThemeFactory.COL_PRIMARY)
	if rec.has("cash_open") and rec.has("cash_end"):
		_label(details, "月初 %s   →   月末 %s    ·    当月采购付款 %s，售出商品按库存成本计入损益。" % [
			ThemeFactory.fmt_money(rec.cash_open), ThemeFactory.fmt_money(rec.cash_end), ThemeFactory.fmt_money(int(rec.get("inventory_purchase", 0)) - int(rec.get("pilot_stock_transfer", 0)))
		], ThemeFactory.COL_TEXT_SUB, 12)
	if int(rec.get("pilot_stock_transfer", 0)) > 0:
		_label(details, "试产费用 %s 已从研发支出转入库存，未另扣现金。" % ThemeFactory.fmt_money(rec.pilot_stock_transfer), ThemeFactory.COL_TEXT_SUB, 12)
	toggle.pressed.connect(func() -> void:
		details.visible = not details.visible
		toggle.text = "收起明细" if details.visible else "查看明细"
	)


static func render(body: VBoxContainer, state: GameState, data: DataLoader, on_tab: Callable, open_panel: Callable) -> void:
	body.add_theme_constant_override("separation", 8)
	var recent := Review.recent(state.history)
	var count: int = recent.rows.size()
	var title := HBoxContainer.new()
	body.add_child(title)
	var period := "最近 %d 个月" % count if count > 0 else "等待月结"
	if state.turn_index == 0:
		period = "开业准备"
	elif state.turn_index <= 3 and count == state.turn_index:
		period = "首季成绩单" if count == 3 else "开业第 %d 个月" % count
	if count > 0:
		var first := String(recent.rows.front().get("date", ""))
		var last := String(recent.rows.back().get("date", ""))
		period += "    /    " + (first + " — " + last if count > 1 else last)
	_label(title, period, ThemeFactory.COL_BRAND_NAVY, ThemeFactory.FONT_HERO)
	ExecBriefPanel.add_shortcut(title, state, data, open_panel)
	_button(title, "返回总览").pressed.connect(func() -> void: on_tab.call(0))
	if count == 0:
		_label(body, "完成首次月结，就能在这里对照营业净利与现金去向。" if state.turn_index == 0 else "旧存档缺少完整月账。下一次结算后将开始记录。")
	else:
		var totals := HBoxContainer.new()
		totals.add_theme_constant_override("separation", 8)
		body.add_child(totals)
		totals.add_child(UiWidgets.make_kpi_tile("累计营业净利", _signed(recent.profit), _color(recent.profit)))
		totals.add_child(UiWidgets.make_kpi_tile("累计现金变动", _signed(recent.cash), _color(recent.cash)))
		totals.add_child(UiWidgets.make_kpi_tile("盈利月份", "%d / %d" % [recent.wins, count], ThemeFactory.COL_AGENCY))
		_label(body, "最近一期    " + Review.cash_note(recent.rows.back()), ThemeFactory.COL_TEXT_SUB)
	if not state.bankrupt and not state.completed_43_years:
		var action := Review.next_action(state, data)
		var box := UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_GREEN_SOFT)
		body.add_child(box)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		_label(row, "下一步    " + String(action.copy), ThemeFactory.COL_GREEN_DARK)
		var go := _button(row, String(action.button) + " →")
		ThemeFactory.style_role_button(go, "primary")
		go.pressed.connect(func() -> void:
			if action.panel == "report":
				on_tab.call(action.tab)
			else:
				open_panel.call(action.panel, action.tab)
		)
	for i in range(count - 1, -1, -1):
		_month(body, recent.rows[i])


static func append_market_notes(parent: VBoxContainer, state: GameState, service_cost: int) -> void:
	var row := state.last_month_summary
	var investment := int(row.get("renewal_cost", 0))
	var saving := int(row.get("network_savings", 0))
	var depreciation := int(row.get("equipment_depreciation", 0))
	if investment + saving + depreciation > 0:
		var policy := "按近一年销售额自动投入，优先留足周转金和预计税款。"
		if int(row.get("settled_year", 0)) >= 2021:
			policy = "按近一年销售额和售后需求自动更新。留足周转、税款和还债资金后，才用结余补投。多品牌跨网点运营会影响设备共享。"
		_label(parent, "自营售后设备 · 新投入 %s，节省外包费 %s，折旧 %s。%s折旧不再扣现金。" % [ThemeFactory.fmt_compact_money(investment), ThemeFactory.fmt_compact_money(saving), ThemeFactory.fmt_compact_money(depreciation), policy], ThemeFactory.COL_TEXT_SUB, ThemeFactory.FONT_META)
	var income := int(row.get("ma_operating_income", 0))
	var cost := int(row.get("ma_operating_cost", 0))
	var integration := int(row.get("ma_integration_cost", 0))
	var admin := int(row.get("group_admin_cost", 0))
	if income + cost + integration > 0:
		var delta := income - cost - integration
		_label(parent, "并购业务净贡献 %s · 子公司收入 %s，运营 %s，整合 %s。已计入营业净利。" % [_signed(delta), ThemeFactory.fmt_compact_money(income), ThemeFactory.fmt_compact_money(cost), ThemeFactory.fmt_compact_money(integration)], _color(delta), ThemeFactory.FONT_META)
	if float(row.get("group_admin_rate", 0)) > 0:
		_label(parent, "集团管理 %s · 多园区、跨厂调度与子公司统筹共分摊经营结余的 %.1f%%，亏损月免收。" % [ThemeFactory.fmt_compact_money(admin), float(row.group_admin_rate) * 100.0], ThemeFactory.COL_TEXT_SUB, ThemeFactory.FONT_META)
	if service_cost > 0:
		var cutoff := TurnEngine.service_allowance(int(state.last_month_summary.get("settled_year", state.year)))
		var savings := int(state.last_turn_breakdown.get("support_savings", 0))
		var discount := "同品类迭代复用已节省 %s（上限为基础售后费的 4%%）。" % ThemeFactory.fmt_compact_money(savings) if savings > 0 else ""
		var support := UiWidgets.make_label("售后与技术支持 %s，已计入运营支出。%s商品毛利与其他经营收入（不含物业租金和子公司收入）之和在 %s 以内免收，超出部分按 25%% 计，超过两倍额度的部分按 65%% 计。" % [ThemeFactory.fmt_compact_money(service_cost), discount, ThemeFactory.fmt_compact_money(cutoff)], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		support.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(support)
	var saturated := int(state.last_month_summary.get("saturated_categories", 0))
	if saturated > 0:
		var reach := UiWidgets.make_label("%d 个品类的客群接近饱和。同类产品共享需求，旧款参考价会逐步下调。" % saturated, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		reach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(reach)
