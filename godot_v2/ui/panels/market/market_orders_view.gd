class_name MarketOrdersView
extends RefCounted

# 卖场子视图：大宗采购订单与重点招标履约台（Design System V2.8 零裸色值）


static func render(body: VBoxContainer, state: GameState, data: DataLoader, on_notify: Callable) -> void:
	var cov_o: Dictionary = MarketSim.auto_ops_coverage(state)
	var auto_od_bar: PanelContainer = PanelContainer.new()
	auto_od_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(
		ThemeFactory.COL_GREEN_SOFT if state.auto_orders_active() else ThemeFactory.COL_AMBER_SOFT,
		ThemeFactory.COL_GREEN if state.auto_orders_active() else ThemeFactory.COL_AMBER,
		10, 1, 12, 6
	))
	body.add_child(auto_od_bar)
	var aohb: HBoxContainer = HBoxContainer.new()
	aohb.add_theme_constant_override("separation", 10)
	auto_od_bar.add_child(aohb)
	var ao_txt: String = "● 供销托管已启用：每月自动交付管理上限内（%d/%d 款）订单，大额招标也可在此手动 +12%% 冲标议价。" % [
		int(cov_o.get("managed_count", 0)), int(cov_o.get("cap", 3))
	] if state.auto_orders_active() else "提示：到期未交付的客户订单会错失回款并在月报汇总，开启「供销托管」可按月自动履约（无抽成）。"
	var aolbl: Label = UiWidgets.make_label(ao_txt, ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK if state.auto_orders_active() else ThemeFactory.COL_AMBER_HOVER, true)
	aolbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aolbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aohb.add_child(aolbl)
	if not state.auto_orders_active():
		var b_en_od: Button = Button.new()
		b_en_od.text = "开启供销托管"
		b_en_od.custom_minimum_size = Vector2(112, ThemeFactory.eff_btn_height(28.0))
		ThemeFactory.style_role_button(b_en_od, "positive", 6)
		UiWidgets.attach_button_juice(b_en_od)
		b_en_od.pressed.connect(func() -> void:
			state.set_auto_ops_mode(maxi(2, state.auto_ops_mode))
			on_notify.call({"ok": true, "msg": "已开启【供销托管】：下月起自动补货并交付管理上限内客户订单！"}, "click")
		)
		aohb.add_child(b_en_od)

	if state.pending_orders.is_empty():
		var empty_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(empty_card)
		var emp_ord_l: Label = UiWidgets.make_label("当前暂无待履约大宗订单。保持在售货架并推进下一月，海淀高校与部委采购订单会自动送达！", ThemeFactory.FONT_BODY, ThemeFactory.COL_MUTED)
		emp_ord_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_card.add_child(emp_ord_l)
		return

	var ready_cnt: int = 0
	var ready_rev: int = 0
	for od_r in state.pending_orders:
		var pv_r: Dictionary = MarketSim.order_fulfill_preview(state, od_r)
		if int(pv_r.get("deficit", 1)) == 0:
			ready_cnt += 1
			# 回款按履约口径（自研品扣销售渠道让利），与点下「一键交付」的实际到账一致
			ready_rev += int(pv_r.get("gross_rev", 0))
	if ready_cnt >= 1:
		var obar: PanelContainer = PanelContainer.new()
		obar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN, 10, 1, 12, 7))
		body.add_child(obar)
		var ohb: HBoxContainer = HBoxContainer.new()
		ohb.add_theme_constant_override("separation", 10)
		obar.add_child(ohb)
		var olbl: Label = UiWidgets.make_label("当前共有 %d 笔现货充足的大单可立即交付回款（合计 %s）" % [ready_cnt, ThemeFactory.fmt_money(ready_rev)], ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK, true)
		olbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		olbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ohb.add_child(olbl)
		var b_all_od: Button = Button.new()
		b_all_od.text = "一键交付全部现货 (%d笔)" % ready_cnt
		b_all_od.custom_minimum_size = Vector2(184, ThemeFactory.eff_btn_height(30.0))
		ThemeFactory.style_role_button(b_all_od, "positive", 6)
		UiWidgets.attach_button_juice(b_all_od)
		b_all_od.pressed.connect(func() -> void: on_notify.call(MarketSim.fulfill_all_ready_orders(state), "cash"))
		ohb.add_child(b_all_od)

	for od in state.pending_orders:
		var oid: int = int(od["id"])
		var is_t: bool = String(od["kind"]) == "tender"
		var is_late: bool = bool(od.get("late", false))
		var card_bg: Color = ThemeFactory.COL_SURFACE_DANGER if is_late else (ThemeFactory.COL_SURFACE_WARNING if is_t else ThemeFactory.COL_SURFACE_WARM)
		var card_acc: Color = ThemeFactory.COL_RED if is_late else (ThemeFactory.COL_GOLD if is_t else ThemeFactory.COL_PRIMARY)
		var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(card_acc, card_bg, false, 11, 9)
		body.add_child(card)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		card.add_child(hb)

		var lv: VBoxContainer = VBoxContainer.new()
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lv.add_theme_constant_override("separation", 6)
		hb.add_child(lv)

		var th: HBoxContainer = HBoxContainer.new()
		th.add_theme_constant_override("separation", 8)
		lv.add_child(th)
		# 对照图3：双重状态徽章（重点招标 / 常规集采·急需补货 / 迟交7折预警）
		var order_badge: String = "迟交 7 折" if is_late else ("重点招标" if is_t else "机构大单")
		var order_badge_color: Color = ThemeFactory.COL_RED if is_late else (ThemeFactory.COL_AMBER if is_t else ThemeFactory.COL_PRIMARY)
		th.add_child(UiWidgets.make_badge(order_badge, order_badge_color, Color.WHITE))
		var pv: Dictionary = MarketSim.order_fulfill_preview(state, od)
		var deficit: int = int(pv.get("deficit", 0))
		# 订单总回款 = 实际到账净额（gross_rev 已扣自研品销售渠道让利，同 fulfill_order），不能用 数量 × 合同单价
		var tot: int = int(pv.get("gross_rev", int(od["qty"]) * int(od["unit_price"])))
		if not is_late:
			th.add_child(UiWidgets.make_badge(
				"现货充足" if deficit <= 0 else "急需补货",
				ThemeFactory.COL_GREEN_SOFT if deficit <= 0 else ThemeFactory.COL_AMBER_SOFT,
				ThemeFactory.COL_GREEN_DARK if deficit <= 0 else ThemeFactory.COL_AMBER_HOVER
			))
		var od_title: Label = UiWidgets.make_label("%s · 采购【%s】" % [String(od["client_name"]), String(od["product_name"])], 16, ThemeFactory.COL_TEXT, true)
		od_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		od_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		th.add_child(od_title)
		# 右上角订单编号（对照图3「金橙 #B37E2F · 重点招标卡」）
		th.add_child(UiWidgets.make_label("订单 #%d" % oid, ThemeFactory.FONT_META, ThemeFactory.COL_MUTED, true))

		var rcost: int = int(pv.get("restock_cost", 0))
		var original_price: int = int(od.get("original_unit_price", od.get("unit_price", 0)))
		var price_txt: String = "¥%d (原¥%d)" % [int(od["unit_price"]), original_price] if is_late else "¥%d × %d台" % [int(od["unit_price"]), int(od["qty"])]
		# 合同单价与到账净价不同（自研品走联销/总代渠道）时，把让利后的净单价写明
		var net_unit_od: int = int(pv.get("net_unit_price", int(od["unit_price"])))
		if net_unit_od < int(od["unit_price"]):
			price_txt += "（渠道让利后 ¥%d/台）" % net_unit_od
		var stock_txt: String = "现货齐 (%d/%d)" % [int(pv.get("stock", 0)), int(od["qty"])] if deficit == 0 else "缺 %d台 (补%s)" % [deficit, ThemeFactory.fmt_compact_money(rcost)]
		var expiry_txt: String = "补救剩 %d 月" % int(od["expires_in"]) if is_late else "剩 %d 月到期" % int(od["expires_in"])

		# 对照图3：需求数量 / 总回款 / 预估毛利 / 竞标胜率
		var true_profit: int = int(pv.get("true_profit", pv.get("net_gain", 0)))
		var metrics: Array = [
			{"label": "采购单价与规模", "value": price_txt, "color": ThemeFactory.COL_TEXT},
			{"label": "订单总回款", "value": ThemeFactory.fmt_compact_money(tot), "color": ThemeFactory.COL_GREEN_DARK},
			{"label": "预估毛利", "value": "%s%s" % ["+" if true_profit >= 0 else "", ThemeFactory.fmt_compact_money(true_profit)], "color": ThemeFactory.COL_GREEN_DARK if true_profit >= 0 else ThemeFactory.COL_RED_DARK},
			{"label": "库存与交期 (%s)" % expiry_txt, "value": stock_txt, "color": ThemeFactory.COL_GREEN_DARK if deficit == 0 else ThemeFactory.COL_RED_DARK},
		]
		var bpv_metrics: Dictionary = MarketSim.tender_bid_preview(state, data, od) if (is_t and not is_late) else {}
		if not bpv_metrics.is_empty():
			metrics.append({
				"label": "竞标胜率",
				"value": "%d%%" % int(bpv_metrics["win_pct"]),
				"color": ThemeFactory.COL_AMBER_HOVER,
				"tooltip": "加价 +12%% 冲标成功率：综合产品竞争力 %d、企业声望与销售团队实力" % int(bpv_metrics["comp_score"]),
			})
		lv.add_child(UiWidgets.make_metric_triplet_bay(metrics, true))

		var btn_col: VBoxContainer = VBoxContainer.new()
		btn_col.add_theme_constant_override("separation", 6)
		btn_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(btn_col)
		var b_go: Button = Button.new()
		if deficit <= 0:
			b_go.text = "迟交回款 %s" % ThemeFactory.fmt_compact_money(tot) if is_late else ("稳妥交付 %s" % ThemeFactory.fmt_compact_money(tot) if is_t else "立即交付回款 %s" % ThemeFactory.fmt_compact_money(tot))
			ThemeFactory.style_role_button(b_go, "positive", 6)
			b_go.pressed.connect(func() -> void: on_notify.call(MarketSim.fulfill_order(state, oid), "cash"))
		else:
			var is_ret_blk: bool = bool(pv.get("retired_block", false))
			var tp_od: int = int(pv.get("true_profit", pv.get("net_gain", 0)))
			var tp_lbl: String = ("毛利+%s" % ThemeFactory.fmt_compact_money(tp_od)) if tp_od >= 0 else ("亏%s" % ThemeFactory.fmt_compact_money(-tp_od))
			b_go.text = "产品已停产无法补货" if is_ret_blk else "补齐%d并交付 (%s)" % [deficit, tp_lbl]
			ThemeFactory.style_role_button(b_go, "gold", 6)
			UiWidgets.apply_affordability(b_go, state.cash, rcost, is_ret_blk)
			b_go.pressed.connect(func() -> void: on_notify.call(MarketSim.restock_and_fulfill_order(state, oid), "cash"))
		b_go.custom_minimum_size = Vector2(204, ThemeFactory.eff_btn_height(36.0))
		UiWidgets.attach_button_juice(b_go)

		var b_bid: Button = null
		if is_t and not is_late:
			var bpv: Dictionary = MarketSim.tender_bid_preview(state, data, od)
			b_bid = Button.new()
			b_bid.custom_minimum_size = Vector2(204, ThemeFactory.eff_btn_height(30.0))
			b_bid.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			if deficit <= 0:
				b_bid.text = "加价+12%%冲标 (胜率%d%% · +%s)" % [int(bpv["win_pct"]), ThemeFactory.fmt_compact_money(int(bpv["extra_rev"]))]
				b_bid.tooltip_text = "凭借产品竞争力(%d)、声望与销售团队实力尝试加价 +12%% 报价（成交回款 %s · 额外声望+1；若流标则订单取消）" % [int(bpv["comp_score"]), ThemeFactory.fmt_compact_money(int(bpv["bid_total"]))]
				UiWidgets.style_console_key(b_bid, false, ThemeFactory.COL_AMBER, true)
				UiWidgets.attach_button_juice(b_bid)
				b_bid.pressed.connect(func() -> void: on_notify.call(MarketSim.bid_tender_order(state, data, oid), "unlock"))
			else:
				b_bid.text = "备齐现货后可冲标 +12%% (胜率%d%%)" % int(bpv["win_pct"])
				b_bid.disabled = true
				b_bid.tooltip_text = "加价冲标要求先备齐现货（当前缺口 %d 台）" % deficit
				ThemeFactory.style_ghost_button(b_bid, ThemeFactory.COL_MUTED, 7)
		# 对照设计稿 #18：重点招标卡「双操作分支」并列（稳妥交付 + 加价冲标）；
		# 常规集采 / 迟交预警订单维持右侧单按钮列
		if b_bid != null:
			var dual_row: HBoxContainer = HBoxContainer.new()
			dual_row.add_theme_constant_override("separation", 8)
			lv.add_child(dual_row)
			b_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_bid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dual_row.add_child(b_go)
			dual_row.add_child(b_bid)
		else:
			btn_col.add_child(b_go)
