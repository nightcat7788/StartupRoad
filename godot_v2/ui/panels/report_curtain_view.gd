class_name ReportCurtainView
extends RefCounted

const Review := preload("res://core/operating_review.gd")

# 非打断「月报幕」英雄卡 + 零分配自定义 _draw() 收入→成本→净利比例瀑布条
# 供 ReportPanel（完整版）与 NewspaperPanel（紧凑版）共享复用，严格遵循零裸 Hex 与静态类型契约。


class ProfitWaterfallChart extends Control:
	const STEP_COUNT: int = 5

	var _has_data: bool = false
	var _all_zero: bool = false
	var _v_min: float = 0.0
	var _v_max: float = 1.0
	var _compact: bool = false

	# 预分配定长池：_draw() 零堆分配
	var _step_starts: PackedFloat32Array = PackedFloat32Array()
	var _step_ends: PackedFloat32Array = PackedFloat32Array()
	var _step_labels: PackedStringArray = PackedStringArray()
	var _step_val_texts: PackedStringArray = PackedStringArray()
	var _step_sub_texts: PackedStringArray = PackedStringArray()
	var _step_colors: PackedColorArray = PackedColorArray()

	func _init(compact: bool = false) -> void:
		_compact = compact
		custom_minimum_size = Vector2(0.0, 68.0 if compact else 78.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_step_starts.resize(STEP_COUNT)
		_step_ends.resize(STEP_COUNT)
		_step_labels.resize(STEP_COUNT)
		_step_val_texts.resize(STEP_COUNT)
		_step_sub_texts.resize(STEP_COUNT)
		_step_colors.resize(STEP_COUNT)

	func set_summary(sum: Dictionary) -> void:
		if sum.is_empty():
			_has_data = false
			_all_zero = true
			queue_redraw()
			return
		_has_data = true
		var sales_rev: int = int(sum.get("sales_revenue", sum.get("revenue", 0)))
		var other_rev: int = int(sum.get("other_operating_rev", 0))
		var total_rev: int = sales_rev + other_rev
		var gp: int = int(sum.get("gross_profit", sales_rev - int(sum.get("sales_cogs", 0))))
		var cogs: int = maxi(0, int(sum.get("sales_cogs", sales_rev - gp)))
		var fixed_cost: int = maxi(0, int(sum.get("fixed_cost", 0)))
		var op_exp: int = Review.operating_cost(sum)

		var after_cogs: int = total_rev - cogs
		var after_fixed: int = after_cogs - fixed_cost
		var net_op: int = after_fixed - op_exp

		_v_max = maxf(0.0, maxf(float(total_rev), maxf(float(after_cogs), maxf(float(after_fixed), float(net_op)))))
		_v_min = minf(0.0, minf(float(total_rev), minf(float(after_cogs), minf(float(after_fixed), float(net_op)))))
		_all_zero = (_v_max <= 0.0 and _v_min >= 0.0)
		if _v_max - _v_min < 1.0:
			_v_max = 1.0

		# 1. 营业收入
		_step_starts[0] = 0.0
		_step_ends[0] = float(total_rev)
		_step_labels[0] = "营业收入"
		_step_val_texts[0] = ("+" if total_rev > 0 else "") + ThemeFactory.fmt_compact_money(total_rev)
		_step_sub_texts[0] = "销+其他" if other_rev > 0 else ""
		_step_colors[0] = ThemeFactory.COL_PRIMARY

		# 2. 销售成本 / 毛利
		_step_starts[1] = float(total_rev)
		_step_ends[1] = float(after_cogs)
		_step_labels[1] = "销售成本"
		_step_val_texts[1] = ("-" + ThemeFactory.fmt_compact_money(cogs)) if cogs > 0 else "¥0"
		_step_sub_texts[1] = "毛利 " + ThemeFactory.fmt_compact_money(after_cogs)
		_step_colors[1] = ThemeFactory.COL_AMBER

		# 3. 固定成本
		_step_starts[2] = float(after_cogs)
		_step_ends[2] = float(after_fixed)
		_step_labels[2] = "固定成本"
		_step_val_texts[2] = ("-" + ThemeFactory.fmt_compact_money(fixed_cost)) if fixed_cost > 0 else "¥0"
		_step_sub_texts[2] = ""
		_step_colors[2] = ThemeFactory.COL_RED

		# 4. 运营支出
		_step_starts[3] = float(after_fixed)
		_step_ends[3] = float(net_op)
		_step_labels[3] = "试产转出净额" if op_exp < 0 else "运营支出"
		_step_val_texts[3] = ("+" if op_exp < 0 else ("-" if op_exp > 0 else "")) + ThemeFactory.fmt_compact_money(absi(op_exp))
		_step_sub_texts[3] = ""
		_step_colors[3] = ThemeFactory.COL_AGENCY

		# 5. 营业净利（归零轴立柱）
		_step_starts[4] = 0.0
		_step_ends[4] = float(net_op)
		_step_labels[4] = "营业净利"
		_step_val_texts[4] = ("+" if net_op > 0 else "") + ThemeFactory.fmt_compact_money(net_op)
		_step_sub_texts[4] = ""
		_step_colors[4] = ThemeFactory.COL_GREEN_DARK if net_op >= 0 else ThemeFactory.COL_RED_DARK
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 10.0 or h <= 10.0:
			return
		var font: Font = ThemeFactory.get_cjk_font()
		var bold_font: Font = ThemeFactory.get_bold_font()
		draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.COL_BAY_BG, true)
		draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.COL_BAY_BORDER, false, 1.0)

		if not _has_data:
			var empty_msg: String = "首月开业筹备中 · 推进首月结算后自动绘制「营业收入 → 成本 → 营业净利」瀑布图"
			var em_s: Vector2 = font.get_string_size(empty_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			draw_string(font, Vector2(maxf(12.0, (w - em_s.x) * 0.5), h * 0.5 + 4.0), empty_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_MUTED)
			return

		if _all_zero:
			var zero_msg: String = "上月暂无营业收支流水（营业收入 ¥0 · 成本 ¥0 · 营业净利 ¥0）"
			var zm_s: Vector2 = font.get_string_size(zero_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			draw_string(font, Vector2(maxf(12.0, (w - zm_s.x) * 0.5), h * 0.5 + 4.0), zero_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_MUTED)
			return

		var pad_x: float = 16.0
		var pad_top: float = 17.0
		var pad_bot: float = 20.0 if _compact else 29.0
		var plot_w: float = maxf(80.0, w - pad_x * 2.0)
		var plot_h: float = maxf(28.0, h - pad_top - pad_bot)
		var span: float = maxf(1.0, _v_max - _v_min)
		var zero_y: float = pad_top + (_v_max / span) * plot_h

		# 零基线
		draw_line(Vector2(pad_x, zero_y), Vector2(pad_x + plot_w, zero_y), ThemeFactory.COL_BORDER, 1.0)

		var slot_w: float = plot_w / float(STEP_COUNT)
		var bar_w: float = clampf(slot_w * 0.48, 28.0, 92.0)
		var lbl_fs: int = 11 if _compact else 12
		var val_fs: int = 11 if _compact else 12

		for i in range(STEP_COUNT):
			var v0: float = _step_starts[i]
			var v1: float = _step_ends[i]
			var y0: float = pad_top + ((_v_max - v0) / span) * plot_h
			var y1: float = pad_top + ((_v_max - v1) / span) * plot_h
			var top_y: float = minf(y0, y1)
			var bot_y: float = maxf(y0, y1)
			var raw_bh: float = bot_y - top_y
			var bh: float = maxf(3.0, raw_bh)
			var draw_y: float = top_y if raw_bh >= 3.0 else (y1 - 1.5)
			var cx: float = pad_x + slot_w * (float(i) + 0.5)
			var bx: float = cx - bar_w * 0.5
			var col: Color = _step_colors[i]

			draw_rect(Rect2(bx, draw_y, bar_w, bh), col, true)
			if i == 0 or i == STEP_COUNT - 1:
				draw_rect(Rect2(bx, draw_y, bar_w, bh), col.darkened(0.22), false, 1.0)

			# 连接虚线到下一级起点（第 4 级后不再连至第 5 级归零柱底端，避免视觉混淆）
			if i < STEP_COUNT - 2:
				var next_cx: float = pad_x + slot_w * (float(i + 1) + 0.5)
				var conn_x0: float = cx + bar_w * 0.5
				var conn_x1: float = next_cx - bar_w * 0.5
				if conn_x1 > conn_x0 + 2.0:
					var seg_n: int = maxi(2, int((conn_x1 - conn_x0) / 6.0))
					var seg_dx: float = (conn_x1 - conn_x0) / float(seg_n)
					for s_i in range(seg_n):
						if s_i % 2 == 0:
							draw_line(
								Vector2(conn_x0 + seg_dx * float(s_i), y1),
								Vector2(minf(conn_x1, conn_x0 + seg_dx * float(s_i + 1)), y1),
								ThemeFactory.COL_BORDER,
								1.0
							)

			# 数值标注（柱上方或下方，确保不压零线或越出底边）
			var val_s: String = _step_val_texts[i]
			var vs_sz: Vector2 = bold_font.get_string_size(val_s, HORIZONTAL_ALIGNMENT_LEFT, -1, val_fs)
			var val_y: float = top_y - 4.0
			if val_y < 12.0:
				val_y = minf(h - pad_bot - 2.0, bot_y + 12.0)
			draw_string(bold_font, Vector2(cx - vs_sz.x * 0.5, val_y), val_s, HORIZONTAL_ALIGNMENT_LEFT, -1, val_fs, col.darkened(0.15))

			# 底部步骤标签
			var lbl_s: String = _step_labels[i]
			var ls_sz: Vector2 = font.get_string_size(lbl_s, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_fs)
			var lbl_y: float = h - (6.0 if _compact else 17.0)
			draw_string(font, Vector2(cx - ls_sz.x * 0.5, lbl_y), lbl_s, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl_fs, ThemeFactory.COL_TEXT)

			if not _compact:
				var sub_s: String = _step_sub_texts[i]
				if not sub_s.is_empty():
					var ss_sz: Vector2 = font.get_string_size(sub_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
					draw_string(font, Vector2(cx - ss_sz.x * 0.5, h - 4.0), sub_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ThemeFactory.COL_TEXT_SUB)


static func render_replacement(body: VBoxContainer, state: GameState, data: DataLoader, open_panel: Callable) -> void:
	if state.challenge_mode == "pure_rd" or state.agencies.is_empty() or state.agencies.size() >= EstateSim.max_agency_slots(state):
		return
	var expiring: Dictionary = {}
	var left := 7
	for agency in state.agencies:
		var item: Dictionary = data.catalog_by_pid.get(int(agency.get("pid", -1)), {})
		var end := int(item.get("retire_month", 9999))
		var months := end - state.turn_index
		if months > 0 and months < left and not (state.endless_mode and end >= 516):
			expiring = agency
			left = months
	if expiring.is_empty():
		return
	var card := UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_SURFACE_RAISED)
	body.add_child(card)
	var box := VBoxContainer.new()
	card.add_child(box)
	var fixed := maxi(1, TurnEngine.estimate_monthly_fixed_cost(state, data))
	box.add_child(UiWidgets.make_label("「%s」距退市 %d 个月 · 上月售出 %d 件 · 月固定支出 %s" % [expiring.get("name", "代理品"), left, int(expiring.get("last_month_sold", 0)), ThemeFactory.fmt_money(fixed)], ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT, true))
	var candidate: Dictionary = {}
	var lowest := 9223372036854775807
	var qty := int(MarketSim.restock_batch_profile(state).ag_init)
	for item in MarketSim.available_catalog(state, data):
		if item.is_signed or int(item.months_to_retire) <= 6:
			continue
		var entry := MarketSim.effective_sign_fee(state, item) + int(item.cost_price) * qty
		if entry < lowest:
			lowest = entry
			candidate = item
	if not candidate.is_empty():
		var eco := MarketSim.estimate_catalog_economics(state, data, candidate)
		var buy := Button.new()
		buy.text = "看替代品「%s」· 当月到货 %s · 首月毛利扣授权后可抵 %.1f 个月固定支出" % [candidate.name, ThemeFactory.fmt_money(eco.need_cash), float(maxi(0, eco.first_after_fee)) / fixed]
		buy.custom_minimum_size.y = ThemeFactory.eff_btn_height(32)
		ThemeFactory.style_ghost_button(buy, ThemeFactory.COL_PRIMARY, 6)
		buy.pressed.connect(func() -> void:
			MarketSourcingView.reset_filters()
			MarketSourcingView.selected_catalog_pid = int(candidate.pid)
			MarketSourcingView.narrow_detail_open = true
			open_panel.call("market", 2)
		)
		box.add_child(buy)
	var research := Button.new()
	var unlocked := ProgressionSim.is_unlocked(state, "research")
	research.text = "研发下一代 · 核对预算和首销时间" if unlocked else "招研发员 · 准备自研替代品"
	var cat: Dictionary = data.categories_by_id.get(int(expiring.get("category_id", -1)), {})
	if unlocked and not cat.is_empty() and OperationsSim.category_lifecycle(state, cat).phase != "sunset":
		var cost := OperationsSim.estimate_project_cost(state, data, int(cat.id))
		var pred_c: Dictionary = OperationsSim.predecessor_preview(state, int(cat.id))
		var base_c: int = OperationsSim.effective_base_dev_months(cat, int(pred_c.get("next_version", 1)), bool(pred_c.get("has_predecessor", false)))
		var prog_c: float = OperationsSim.preview_project_init_progress(state, int(cat.id), pred_c)
		var estimate := OperationsSim.estimate_project_monthly_step(state, data, {"kind": cat.kind, "category_id": cat.id, "version": int(pred_c.get("next_version", 1)), "progress": prog_c, "total_months": base_c, "cliff_pivot": bool(pred_c.get("cliff_pivot", false))}, 1)
		var eta := "约 %d 个月（%s）" % [int(estimate.months_left), OperationsSim.format_eta_launch_date(state, int(estimate.months_left))] if estimate.months_left < 99 else "需研发员"
		research.text = "看研发方案 · 同类标准预算 %s · %s · 立项后现金可撑 %.1f 个月" % [ThemeFactory.fmt_money(cost), eta, float(maxi(0, state.cash - cost)) / fixed]
	research.custom_minimum_size.y = ThemeFactory.eff_btn_height(32)
	ThemeFactory.style_ghost_button(research, ThemeFactory.COL_PRIMARY, 6)
	research.pressed.connect(func() -> void: open_panel.call("research" if unlocked else "talent", 0 if unlocked else 1))
	box.add_child(research)


static func build_curtain_card(
	state: GameState,
	data: DataLoader,
	compact: bool = false,
	on_open_panel: Callable = Callable(),
	on_tab: Callable = Callable(),
	override_summary: Dictionary = {}
) -> PanelContainer:
	var sum: Dictionary = override_summary if not override_summary.is_empty() else (state.last_month_summary if state != null else {})
	var has_sum: bool = not sum.is_empty()
	var sales_rev: int = int(sum.get("sales_revenue", sum.get("revenue", 0))) if has_sum else 0
	var other_rev: int = int(sum.get("other_operating_rev", 0)) if has_sum else 0
	var gp: int = int(sum.get("gross_profit", sales_rev - int(sum.get("sales_cogs", 0)))) if has_sum else 0
	var fixed_cost: int = int(sum.get("fixed_cost", 0)) if has_sum else 0
	var op_exp: int = Review.operating_cost(sum) if has_sum else 0
	var net_op := Review.profit(sum)

	var acc_col: Color = ThemeFactory.COL_PRIMARY if not has_sum else (ThemeFactory.COL_GREEN if net_op >= 0 else ThemeFactory.COL_RED)
	var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(acc_col, ThemeFactory.COL_SURFACE_RAISED, false, 12, 4)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)

	# 1. 英雄卡顶栏：上月营业净利 28-30px 大字 + 状态胶囊 + 双轨成本/关键摘要
	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	vb.add_child(top_hb)
	var war: Dictionary = sum.get("price_war", {})
	if int(war.get("months_left", 0)) > 0:
		var note := UiWidgets.make_label("价格战 · %s 针对「%s」补贴，所属品类需求降低 14%%。可到商战法务应对。" % [war.get("rival_name", "友商"), war.get("product_name", "主力产品")], ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK, true)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(note)

	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 0)
	top_hb.add_child(left_v)

	var kicker_h: HBoxContainer = HBoxContainer.new()
	kicker_h.add_theme_constant_override("separation", 6)
	left_v.add_child(kicker_h)
	kicker_h.add_child(UiWidgets.make_label("月报幕 · 上月营业净利" if has_sum else "月报幕 · 经营总览", 12, ThemeFactory.COL_TEXT_SUB, true))

	if not has_sum:
		kicker_h.add_child(UiWidgets.make_badge("首月开业", ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		var prep_lbl: Label = UiWidgets.make_label("首月开业筹备中", 24 if compact else 25, ThemeFactory.COL_PRIMARY, true)
		left_v.add_child(prep_lbl)
	else:
		var st_txt: String = "净利盈余 ✓" if net_op > 0 else ("盈亏平衡" if net_op == 0 else "经营亏损 ⚠")
		var st_bg: Color = ThemeFactory.COL_GREEN_SOFT if net_op > 0 else (ThemeFactory.COL_SURFACE_ALT if net_op == 0 else ThemeFactory.COL_RED_SOFT)
		var st_fg: Color = ThemeFactory.COL_GREEN_DARK if net_op > 0 else (ThemeFactory.COL_TEXT_SUB if net_op == 0 else ThemeFactory.COL_RED_DARK)
		kicker_h.add_child(UiWidgets.make_badge(st_txt, st_bg, st_fg))

		var mom_badge: Dictionary = _mom_badge_info(state, net_op)
		if not mom_badge.is_empty():
			kicker_h.add_child(UiWidgets.make_badge(String(mom_badge["text"]), mom_badge["bg"] as Color, mom_badge["fg"] as Color))

		var hero_txt: String = "%s%s" % ["+" if net_op > 0 else "", ThemeFactory.fmt_compact_money(net_op)]
		var hero_col: Color = ThemeFactory.COL_GREEN_DARK if net_op >= 0 else ThemeFactory.COL_RED_DARK
		var hero_lbl: Label = UiWidgets.make_label(hero_txt, 22 if compact else 22, hero_col, true)
		left_v.add_child(hero_lbl)

	# 右侧：双轨成本与关键摘要（保持 E2E 对固定/运营成本桶的精确文案）
	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_v.add_theme_constant_override("separation", 4)
	top_hb.add_child(right_v)

	if not has_sum:
		var guide_lbl: Label = UiWidgets.make_label("完成招人、签代理或研发立项后，点击【推进 1 月】即可生成首期利润瀑布与高信号诊断。", 12, ThemeFactory.COL_TEXT_SUB)
		guide_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right_v.add_child(guide_lbl)
	else:
		var chips_flow: HFlowContainer = HFlowContainer.new()
		chips_flow.add_theme_constant_override("h_separation", 8)
		chips_flow.add_theme_constant_override("v_separation", 4)
		chips_flow.alignment = FlowContainer.ALIGNMENT_END
		right_v.add_child(chips_flow)

		var total_rev: int = sales_rev + other_rev
		chips_flow.add_child(_make_stat_chip("营业总收入", ThemeFactory.fmt_compact_money(total_rev), ThemeFactory.COL_PRIMARY))
		chips_flow.add_child(_make_stat_chip("销售毛利", ("%s%s" % ["+" if gp > 0 else "", ThemeFactory.fmt_compact_money(gp)]), ThemeFactory.COL_GREEN_DARK if gp >= 0 else ThemeFactory.COL_RED_DARK))
		if compact and state != null and data != null:
			var rk_c: Dictionary = RivalAiSim.company_rankings(state, data)
			var prk: int = int(rk_c.get("player_rank", 1))
			chips_flow.add_child(_make_stat_chip("期末现金", ThemeFactory.fmt_compact_money(int(sum.get("cash_end", state.cash))), ThemeFactory.COL_TEXT))
			chips_flow.add_child(_make_stat_chip("企业估值", "%s · 第 %d 名" % [ThemeFactory.fmt_compact_money(int(rk_c.get("player_value", 0))), prk], ThemeFactory.COL_AMBER_HOVER if prk <= 3 else ThemeFactory.COL_TEXT))

		var cost_row: HFlowContainer = HFlowContainer.new()
		cost_row.add_theme_constant_override("h_separation", 10)
		cost_row.add_theme_constant_override("v_separation", 2)
		cost_row.alignment = FlowContainer.ALIGNMENT_END
		right_v.add_child(cost_row)
		cost_row.add_child(UiWidgets.make_label("上月固定成本（工资/房租/广宣/利息/持有） %s" % ThemeFactory.fmt_compact_money(fixed_cost), 12, ThemeFactory.COL_TEXT_SUB, true))
		cost_row.add_child(UiWidgets.make_label("上月运营成本（含设备折旧） %s" % ThemeFactory.fmt_compact_money(op_exp), 12, ThemeFactory.COL_AGENCY, true))

	var note := Review.cash_note(sum)
	if not note.is_empty():
		var line := UiWidgets.make_label(note, 13, ThemeFactory.COL_PRIMARY, true)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(line)

	# 2. 自定义 _draw() 比例瀑布条
	var wf: ProfitWaterfallChart = ProfitWaterfallChart.new(compact)
	wf.set_summary(sum)
	vb.add_child(wf)

	# 3. 高信号亮点 / 风险直达胶囊（现金安全垫 / 盈利主力 / 成本预警 / 行业标准与断崖动态）
	var signals: Array = _collect_signal_pills(state, data, sum, has_sum, net_op)
	var ind_signals: Array = _collect_industry_signal_pills(state)
	var combined_signals: Array = signals.slice(0, 3)
	for ind_s in ind_signals:
		combined_signals.append(ind_s)
	if not combined_signals.is_empty():
		var sig_flow: HFlowContainer = HFlowContainer.new()
		sig_flow.add_theme_constant_override("h_separation", 8)
		sig_flow.add_theme_constant_override("v_separation", 6)
		vb.add_child(sig_flow)
		for sig_raw in combined_signals:
			var sig: Dictionary = sig_raw as Dictionary
			sig_flow.add_child(_build_signal_pill(sig, on_open_panel, on_tab))

	return card


static func _make_stat_chip(title_s: String, val_s: String, val_col: Color) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	chip.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 7, 1, 9, 3))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	chip.add_child(hb)
	hb.add_child(UiWidgets.make_label(title_s, 12, ThemeFactory.COL_TEXT_SUB))
	hb.add_child(UiWidgets.make_label(val_s, 12, val_col, true))
	return chip


static func _mom_badge_info(state: GameState, net_op: int) -> Dictionary:
	if state == null or state.history.size() < 2:
		return {}
	var prev_sum: Dictionary = state.history[state.history.size() - 2] as Dictionary
	if not Review.has_profit(prev_sum):
		return {}
	var prev_net := Review.profit(prev_sum)
	if prev_net <= 0 and net_op > 0:
		return {"text": "环比扭亏为盈", "bg": ThemeFactory.COL_GREEN_SOFT, "fg": ThemeFactory.COL_GREEN_DARK}
	if prev_net == 0:
		return {}
	var pct: float = (float(net_op) - float(prev_net)) / absf(float(prev_net)) * 100.0
	if absf(pct) < 1.0:
		return {"text": "环比持平", "bg": ThemeFactory.COL_SURFACE_ALT, "fg": ThemeFactory.COL_TEXT_SUB}
	var up: bool = pct > 0.0
	return {
		"text": "环比 %s%.0f%%" % ["+" if up else "", pct],
		"bg": ThemeFactory.COL_GREEN_SOFT if up else ThemeFactory.COL_AMBER_SOFT,
		"fg": ThemeFactory.COL_GREEN_DARK if up else ThemeFactory.COL_AMBER_HOVER,
	}


static func _collect_signal_pills(
	state: GameState,
	data: DataLoader,
	sum: Dictionary,
	has_sum: bool,
	net_op: int
) -> Array:
	if state == null:
		return []
	var pills: Array = []

	# 1. 现金安全垫
	var rw: Dictionary = TurnEngine.cash_runway_info(state, data)
	var rw_status: String = String(rw.get("status", "safe"))
	var rw_lbl: String = String(rw.get("label", "资金充裕"))
	var rw_fc: int = int(rw.get("fixed_cost", 0))
	var rw_tone: String = "bad" if rw_status == "danger" else ("warn" if rw_status == "warn" else "good")
	var rw_pre: String = "⚠ " if rw_status == "danger" else ("⚡ " if rw_status == "warn" else "✓ ")
	pills.append({
		"text": "%s现金安全垫：%s · 月耗%s" % [rw_pre, rw_lbl, ThemeFactory.fmt_compact_money(rw_fc)],
		"tone": rw_tone,
		"panel": "report",
		"tab": 5,
	})

	# 2. 盈利主力（复用 MarketSim.product_last_month_net 单一口径）
	var best_name: String = ""
	var best_net: int = -999999999
	var best_sold: int = 0
	var best_is_own: bool = false
	for op_raw in state.own_products:
		var op: Dictionary = op_raw as Dictionary
		var res_o: Dictionary = MarketSim.product_last_month_net(state, op, false)
		var np_o: int = int(res_o.get("net_profit", 0))
		var sd_o: int = int(res_o.get("sold", 0))
		if sd_o > 0 and (best_name.is_empty() or np_o > best_net):
			best_net = np_o
			best_sold = sd_o
			best_name = String(op.get("name", "自研品"))
			best_is_own = true
	for ag_raw in state.agencies:
		var ag: Dictionary = ag_raw as Dictionary
		var res_a: Dictionary = MarketSim.product_last_month_net(state, ag, true)
		var np_a: int = int(res_a.get("net_profit", 0))
		var sd_a: int = int(res_a.get("sold", 0))
		if sd_a > 0 and (best_name.is_empty() or np_a > best_net):
			best_net = np_a
			best_sold = sd_a
			best_name = String(ag.get("name", "代理品"))
			best_is_own = false

	if not best_name.is_empty():
		var p_tone: String = "good" if best_net >= 0 else "warn"
		pills.append({
			"text": "★ 盈利主力：%s（%s %d台 · 净%s%s）" % [best_name, "自研" if best_is_own else "代理", best_sold, "+" if best_net > 0 else "", ThemeFactory.fmt_compact_money(best_net)],
			"tone": p_tone,
			"panel": "market",
		})
	elif not state.active_projects.is_empty():
		var pj: Dictionary = state.active_projects[0] as Dictionary
		pills.append({
			"text": "★ 在研储备：%s（进度 %d%%）" % [String(pj.get("name", "新品")), clampi(int(round(float(pj.get("progress", 0.0)))), 0, 99)],
			"tone": "info",
			"panel": "research",
		})
	elif state.challenge_mode == "pure_rd":
		var rd_ready := ProgressionSim.is_unlocked(state, "research")
		pills.append({
			"text": "纯自研 · 立项首款产品" if rd_ready else "纯自研 · 先招一名研发员",
			"tone": "info",
			"panel": "research" if rd_ready else "talent",
			"tab": 0 if rd_ready else 1,
		})
	else:
		pills.append({
			"text": "→ 盈利待启动：前往市场或研发上线首款主力品",
			"tone": "info",
			"panel": "market",
		})

	# 3. 成本 / 溢出 / 负债预警
	if state.debt > 0:
		var m_int: int = state.debt_interest()
		pills.append({
			"text": "⚠ 负债预警：余债 %s（月息 %s）" % [ThemeFactory.fmt_compact_money(state.debt), ThemeFactory.fmt_compact_money(m_int)],
			"tone": "bad",
			"panel": "stocks",
		})
	elif state.last_store_overflow_pct > 15:
		pills.append({
			"text": "⚡ 客流溢出 %d%%：扩店或升渠道可增收" % state.last_store_overflow_pct,
			"tone": "warn",
			"panel": "market",
		})
	elif has_sum:
		var bd: Dictionary = state.last_turn_breakdown
		var top_lbl: String = ""
		var top_val: int = 0
		var top_panel: String = "estate"
		var buckets: Array = [
			{"l": "团队工资", "v": int(bd.get("payroll", sum.get("payroll", 0))), "p": "talent"},
			{"l": "地标房租", "v": int(bd.get("rent", sum.get("rent", 0))), "p": "estate"},
			{"l": "广宣投放", "v": int(bd.get("ad_spend", 0)), "p": "market"},
			{"l": "运营支出", "v": int(sum.get("operating_expense", 0)) + int(sum.get("pilot_stock_transfer", 0)) - int(sum.get("service_cost", 0)), "p": "research"},
			{"l": "售后支持", "v": int(sum.get("service_cost", 0)), "p": "report"},
		]
		for b_raw in buckets:
			var b_d: Dictionary = b_raw as Dictionary
			var bv: int = int(b_d.get("v", 0))
			if bv > top_val:
				top_val = bv
				top_lbl = String(b_d.get("l", ""))
				top_panel = String(b_d.get("p", "estate"))
		if top_val > 0:
			var rev_tot: int = maxi(1, int(sum.get("sales_revenue", sum.get("revenue", 0))) + int(sum.get("other_operating_rev", 0)))
			var is_heavy: bool = (net_op < 0) or (top_val > int(float(rev_tot) * 0.45))
			pills.append({
				"text": "%s成本焦点：【%s】%s" % ["⚠ " if is_heavy else "✓ ", top_lbl, ThemeFactory.fmt_compact_money(top_val)],
				"tone": "warn" if is_heavy else "info",
				"panel": top_panel,
			})

	return pills


static func _collect_industry_signal_pills(state: GameState) -> Array:
	if state == null:
		return []
	var ind_sum: Dictionary = IndustrySim.active_summary(state)
	var out: Array = []
	var war_pct: int = int(ind_sum.get("war_share_pct", -1))
	var held_cnt: int = int(ind_sum.get("standards_active_count", 0))
	var cliff_m: int = int(ind_sum.get("cliff_months_left", -1))
	var dist_cnt: int = int(ind_sum.get("distressed_count", 0))
	if war_pct >= 0:
		var war_left: int = int(ind_sum.get("war_months_left", 0))
		var war_tone: String = "good" if war_pct >= 55 else ("bad" if war_pct <= 40 else "warn")
		out.append({
			"text": "⚡ 标准战份额 %d%%（剩%d月）" % [war_pct, war_left],
			"tone": war_tone,
			"panel": "rivalry",
		})
	elif held_cnt > 0:
		var roy_v: int = int(ind_sum.get("monthly_std_royalty", 0))
		out.append({
			"text": "★ 持标 %d 项（月授权 %s）" % [held_cnt, ThemeFactory.fmt_compact_money(roy_v)],
			"tone": "good",
			"panel": "rivalry",
		})
	if cliff_m >= 0:
		out.append({
			"text": "⏳ 技术断崖倒计时 %d 月" % cliff_m,
			"tone": "warn" if cliff_m <= 6 else "info",
			"panel": "rivalry",
		})
	elif dist_cnt > 0:
		out.append({
			"text": "🔥 寒冬6折待购 %d 家" % dist_cnt,
			"tone": "warn",
			"panel": "rivalry",
		})
	var eco_lv: int = int(ind_sum.get("ecosystem_level", 0))
	var ov_cnt: int = int(ind_sum.get("overseas_count", 0))
	if eco_lv > 0:
		out.append({
			"text": "🌐 开放生态 Lv%d（%d人）" % [eco_lv, int(ind_sum.get("ecosystem_devs", 0))],
			"tone": "good",
			"panel": "rivalry",
		})
	if ov_cnt > 0:
		out.append({
			"text": "🌏 出海远征 %d 大区" % ov_cnt,
			"tone": "info",
			"panel": "rivalry",
		})
	return out


static func _build_signal_pill(sig: Dictionary, on_open_panel: Callable, on_tab: Callable) -> Control:
	var txt: String = String(sig.get("text", ""))
	var tone: String = String(sig.get("tone", "info"))
	var target_panel: String = String(sig.get("panel", ""))

	var bg: Color = ThemeFactory.COL_PRIMARY_SOFT
	var bd: Color = ThemeFactory.COL_POSITIVE_BORDER
	var fg: Color = ThemeFactory.COL_GREEN_DARK
	if tone == "bad":
		bg = ThemeFactory.COL_RED_SOFT
		bd = ThemeFactory.COL_DANGER_BORDER
		fg = ThemeFactory.COL_RED_DARK
	elif tone == "warn":
		bg = ThemeFactory.COL_AMBER_SOFT
		bd = ThemeFactory.COL_WARNING_BORDER
		fg = ThemeFactory.COL_AMBER_HOVER
	elif tone == "info":
		bg = ThemeFactory.COL_AGENCY_SOFT
		bd = ThemeFactory.COL_AGENCY_BORDER
		fg = ThemeFactory.COL_AGENCY_DARK

	if not on_open_panel.is_valid() or target_panel.is_empty():
		var badge_p: PanelContainer = PanelContainer.new()
		badge_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, bd, 12, 1, 10, 4))
		badge_p.add_child(UiWidgets.make_label(txt, 12, fg, true))
		return badge_p

	var btn: Button = Button.new()
	btn.text = txt + " →"
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(24.0))
	btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	var sb_norm: StyleBoxFlat = ThemeFactory.make_box(bg, bd, 11, 1, 9, 2)
	var sb_hov: StyleBoxFlat = ThemeFactory.make_box(bg.darkened(0.04), bd.darkened(0.16), 11, 1, 9, 2)
	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb_hov)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg.darkened(0.12))
	btn.add_theme_color_override("font_pressed_color", fg)
	UiWidgets.attach_button_juice(btn)
	var tab_idx: int = int(sig.get("tab", -1))
	btn.pressed.connect(func() -> void:
		if target_panel == "report" and tab_idx >= 0 and on_tab.is_valid():
			on_tab.call(tab_idx)
		elif on_open_panel.is_valid():
			on_open_panel.call(target_panel, tab_idx)
	)
	return btn
