class_name MarketOrdersView
extends RefCounted

# 卖场子视图：大宗采购订单与重点招标履约台主副双栏（左 38% 极简清单含批量操作▾ + 右 62% 履约与冲标检视器）
# 零裸色值，字号 >= 12，支持窄屏 < 960px 单栏切换与 ↑/↓ 键盘切项

static var selected_order_id: int = -1
static var order_filter: String = "all"
static var narrow_detail_open: bool = false


static func reset_view_state() -> void:
	selected_order_id = -1
	order_filter = "all"
	narrow_detail_open = false


static func _order_product_tex(state: GameState, od: Dictionary) -> Texture2D:
	var pk: String = String(od.get("product_key", ""))
	if pk.begins_with("own:"):
		var oid: int = int(pk.substr(4))
		for op_raw in state.own_products:
			var op: Dictionary = op_raw as Dictionary
			if int(op.get("id", -1)) == oid:
				var t1: Texture2D = ThemeFactory.get_product_tex(int(op.get("category_id", 0)))
				if t1 != null:
					return t1
	elif pk.begins_with("ag:"):
		var pid: int = int(pk.substr(3))
		for ag_raw in state.agencies:
			var ag: Dictionary = ag_raw as Dictionary
			if int(ag.get("pid", -1)) == pid:
				var t2: Texture2D = ThemeFactory.get_product_tex(int(ag.get("category_id", 0)))
				if t2 != null:
					return t2
	return ThemeFactory.get_icon("projects")


static func _refresh(on_refresh: Callable) -> void:
	if on_refresh.is_valid():
		on_refresh.call()


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_refresh: Callable = Callable()
) -> void:
	var cov_o: Dictionary = MarketSim.auto_ops_coverage(state)
	V37DomesticWidgets.render_tender_banner(body, state, data, on_notify, on_refresh)

	if state.pending_orders.is_empty():
		_render_auto_bar(body, state, cov_o, on_notify)
		var empty_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(empty_card)
		var emp_ord_l: Label = UiWidgets.make_label("当前暂无待履约大宗订单。保持在售货架并推进下一月，海淀高校与部委采购订单会自动送达！", ThemeFactory.FONT_BODY, ThemeFactory.COL_MUTED)
		emp_ord_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_card.add_child(emp_ord_l)
		return

	# 预计算全量履约预览与统计
	var enriched: Array = []
	var ready_cnt: int = 0
	var ready_rev: int = 0
	var tender_cnt: int = 0
	for od_raw in state.pending_orders:
		var od: Dictionary = od_raw as Dictionary
		var pv: Dictionary = MarketSim.order_fulfill_preview(state, od)
		var deficit: int = int(pv.get("deficit", 0))
		var tot: int = int(pv.get("gross_rev", int(od["qty"]) * int(od["unit_price"])))
		var is_t: bool = String(od.get("kind", "")) == "tender"
		if deficit <= 0:
			ready_cnt += 1
			ready_rev += tot
		if is_t:
			tender_cnt += 1
		enriched.append({"od": od, "pv": pv, "deficit": deficit, "tot": tot, "is_t": is_t})

	var filtered: Array = []
	for rec_raw in enriched:
		var rec: Dictionary = rec_raw as Dictionary
		if order_filter == "ready" and int(rec["deficit"]) > 0:
			continue
		if order_filter == "tender" and not bool(rec["is_t"]):
			continue
		filtered.append(rec)

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var split: Dictionary = UiWidgets.make_master_detail_split(
		vp_w,
		narrow_detail_open and not filtered.is_empty(),
		func() -> void:
			narrow_detail_open = false
			_refresh(on_refresh),
		0.38,
		540.0,
		"MarketOrdersSplit"
	)
	body.add_child(split["root"] as Control)
	var left_vbox: VBoxContainer = split["left_vbox"] as VBoxContainer
	var right_vbox: VBoxContainer = split["right_vbox"] as VBoxContainer
	var is_narrow: bool = bool(split["is_narrow"])

	# 左栏顶控制条：订单统计 + 批量操作 ▾
	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 6)
	left_vbox.add_child(top_hb)
	var cnt_l: Label = UiWidgets.make_label("待履约 (%d) · 现货可交 %d" % [state.pending_orders.size(), ready_cnt], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true)
	cnt_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cnt_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cnt_l.clip_text = true
	cnt_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_hb.add_child(cnt_l)

	var batch_items: Array = [
		{
			"id": "fulfill_ready",
			"label": ("一键交付全部现货 (%d笔 · %s)" % [ready_cnt, ThemeFactory.fmt_compact_money(ready_rev)]) if ready_cnt > 0 else "暂无现货可交订单",
			"disabled": ready_cnt <= 0,
		},
		{"separator": true, "label": "订单自动托管"},
		{
			"id": "toggle_auto",
			"label": "● 切回手动（关闭托管和自动调价）" if state.auto_orders_active() else "○ 开启供销托管（自动按月履约无抽成）",
		},
	]
	top_hb.add_child(UiWidgets.make_batch_menu_button("批量操作 ▾", batch_items, func(act_id: String) -> void:
		if act_id == "fulfill_ready":
			on_notify.call(MarketSim.fulfill_all_ready_orders(state), "cash")
		elif act_id == "toggle_auto":
			if state.auto_orders_active():
				state.set_auto_ops_mode(0)
				on_notify.call({"ok": true, "msg": "已关闭托管和自动调价，客户订单需手动交付。"}, "click")
			else:
				state.set_auto_ops_mode(maxi(2, state.auto_ops_mode))
				on_notify.call({"ok": true, "msg": "已开启【供销托管】：下月起自动补货并交付管理上限内客户订单！"}, "click")
	, ThemeFactory.COL_GOLD, "OrdersBatchMenuBtn"))

	# 筛选胶囊
	left_vbox.add_child(UiWidgets.make_filter_pill_bar([
		{"id": "all", "label": "全部 (%d)" % state.pending_orders.size(), "accent": ThemeFactory.COL_GOLD},
		{"id": "ready", "label": "现货可交 (%d)" % ready_cnt, "accent": ThemeFactory.COL_PRIMARY},
		{"id": "tender", "label": "重点招标 (%d)" % tender_cnt, "accent": ThemeFactory.COL_AMBER},
	], order_filter, func(sel_f: Variant) -> void:
		order_filter = String(sel_f)
		narrow_detail_open = false
		_refresh(on_refresh)
	, ThemeFactory.COL_GOLD, true))

	if filtered.is_empty():
		var emp_f: Label = UiWidgets.make_label("当前筛选下暂无订单。", ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
		left_vbox.add_child(emp_f)
		var b_all: Button = Button.new()
		b_all.text = "显示全部订单"
		b_all.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(30.0))
		ThemeFactory.style_role_button(b_all, "gold", 6)
		UiWidgets.attach_button_juice(b_all)
		b_all.pressed.connect(func() -> void:
			order_filter = "all"
			narrow_detail_open = false
			_refresh(on_refresh)
		)
		left_vbox.add_child(b_all)
		right_vbox.add_child(UiWidgets.make_label("请切换筛选条件查看其他待履约订单。", ThemeFactory.FONT_BODY, ThemeFactory.COL_MUTED))
		return

	# 选中项防越界回退首项
	var ordered_ids: Array[int] = []
	var selected_rec: Dictionary = {}
	for rec_raw in filtered:
		var rec_d: Dictionary = rec_raw as Dictionary
		var oid_i: int = int((rec_d["od"] as Dictionary)["id"])
		ordered_ids.append(oid_i)
		if oid_i == selected_order_id:
			selected_rec = rec_d
	if selected_rec.is_empty():
		selected_rec = filtered[0] as Dictionary
		selected_order_id = int((selected_rec["od"] as Dictionary)["id"])
		narrow_detail_open = false

	# 注册 ↑/↓ 键盘切项
	var ids_cap: Array[int] = ordered_ids.duplicate()
	UiWidgets.register_master_nav(func(delta: int) -> bool:
		if ids_cap.size() <= 1:
			return false
		var cur_i: int = ids_cap.find(selected_order_id)
		if cur_i < 0:
			cur_i = 0
		var nxt_i: int = clampi(cur_i + delta, 0, ids_cap.size() - 1)
		if nxt_i == cur_i:
			return false
		selected_order_id = ids_cap[nxt_i]
		_refresh(on_refresh)
		return true
	)

	# 左 38% 极简清单行
	for rec_raw in filtered:
		var rec: Dictionary = rec_raw as Dictionary
		var od: Dictionary = rec["od"] as Dictionary
		var oid: int = int(od["id"])
		var is_t: bool = bool(rec["is_t"])
		var is_late: bool = bool(od.get("late", false))
		var deficit: int = int(rec["deficit"])
		var tot: int = int(rec["tot"])
		var st_txt: String = "迟交7折" if is_late else ("重点招标" if is_t else "机构大单")
		var st_bg: Color = ThemeFactory.COL_RED_SOFT if is_late else (ThemeFactory.COL_AMBER_SOFT if is_t else ThemeFactory.COL_PRIMARY_SOFT)
		var st_fg: Color = ThemeFactory.COL_RED_DARK if is_late else (ThemeFactory.COL_AMBER_HOVER if is_t else ThemeFactory.COL_PRIMARY_HOVER)
		var b2_txt: String = "现货充足" if deficit <= 0 else "缺%d台" % deficit
		var b2_bg: Color = ThemeFactory.COL_GREEN_SOFT if deficit <= 0 else ThemeFactory.COL_AMBER_SOFT
		var b2_fg: Color = ThemeFactory.COL_GREEN_DARK if deficit <= 0 else ThemeFactory.COL_AMBER_HOVER
		var exp_s: String = "补救剩%d月" % int(od["expires_in"]) if is_late else "剩%d月" % int(od["expires_in"])
		var oid_cap: int = oid
		left_vbox.add_child(UiWidgets.make_master_list_row(
			"%s · %s" % [String(od["client_name"]), String(od["product_name"])],
			st_txt,
			st_bg,
			st_fg,
			ThemeFactory.fmt_compact_money(tot),
			ThemeFactory.COL_GREEN_DARK if deficit <= 0 else ThemeFactory.COL_AMBER_HOVER,
			oid == selected_order_id,
			func() -> void:
				selected_order_id = oid_cap
				if is_narrow:
					narrow_detail_open = true
				_refresh(on_refresh),
			_order_product_tex(state, od),
			"#%d · %s" % [oid, exp_s],
			ThemeFactory.COL_RED if is_late else (ThemeFactory.COL_AMBER if is_t else ThemeFactory.COL_GOLD),
			b2_txt,
			b2_bg,
			b2_fg
		))

	# 右 62% 订单履约检视器
	_render_order_inspector(right_vbox, selected_rec, state, data, cov_o, ready_cnt, ready_rev, on_notify)


static func _render_order_inspector(
	host: VBoxContainer,
	rec: Dictionary,
	state: GameState,
	data: DataLoader,
	cov_o: Dictionary,
	ready_cnt: int,
	ready_rev: int,
	on_notify: Callable
) -> void:
	var od: Dictionary = rec["od"] as Dictionary
	var pv: Dictionary = rec["pv"] as Dictionary
	var oid: int = int(od["id"])
	var is_t: bool = bool(rec["is_t"])
	var is_late: bool = bool(od.get("late", false))
	var deficit: int = int(rec["deficit"])
	var tot: int = int(rec["tot"])
	var rcost: int = int(pv.get("restock_cost", 0))
	var original_price: int = int(od.get("original_unit_price", od.get("unit_price", 0)))
	var unit_p_s: String = ThemeFactory.fmt_money(int(od["unit_price"]))
	var price_txt: String = "%s (原%s)" % [unit_p_s, ThemeFactory.fmt_money(original_price)] if is_late else "%s × %d台" % [unit_p_s, int(od["qty"])]
	var net_unit_od: int = int(pv.get("net_unit_price", int(od["unit_price"])))
	if net_unit_od < int(od["unit_price"]):
		price_txt += "（渠道让利后 %s/台）" % ThemeFactory.fmt_money(net_unit_od)
	var stock_txt: String = "现货齐 (%d/%d)" % [int(pv.get("stock", 0)), int(od["qty"])] if deficit == 0 else "缺 %d台 (补%s)" % [deficit, ThemeFactory.fmt_compact_money(rcost)]
	var expiry_txt: String = "补救剩 %d 月" % int(od["expires_in"]) if is_late else "剩 %d 月到期" % int(od["expires_in"])
	var true_profit: int = int(pv.get("true_profit", pv.get("net_gain", 0)))
	var is_saas: bool = pv.get("is_saas", false)

	# 1. 头部抬头
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	host.add_child(hdr)
	var thumb_pc: PanelContainer = PanelContainer.new()
	thumb_pc.custom_minimum_size = Vector2(56.0, 56.0)
	thumb_pc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	thumb_pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_CARD_BORDER, 10, 1, 6, 6))
	var tr: TextureRect = TextureRect.new()
	tr.texture = _order_product_tex(state, od)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(44.0, 44.0)
	thumb_pc.add_child(tr)
	hdr.add_child(thumb_pc)

	var hvb: VBoxContainer = VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hvb.add_theme_constant_override("separation", 5)
	hdr.add_child(hvb)
	var od_title: Label = UiWidgets.make_label("%s · 采购【%s】" % [String(od["client_name"]), String(od["product_name"])], 18, ThemeFactory.COL_TEXT, true)
	od_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hvb.add_child(od_title)

	var tags: HFlowContainer = HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 4)
	hvb.add_child(tags)
	var order_badge: String = "迟交 7 折" if is_late else ("重点招标" if is_t else "机构大单")
	var order_badge_color: Color = ThemeFactory.COL_RED if is_late else (ThemeFactory.COL_AMBER if is_t else ThemeFactory.COL_PRIMARY)
	tags.add_child(UiWidgets.make_badge(order_badge, order_badge_color, Color.WHITE))
	if not is_late:
		tags.add_child(UiWidgets.make_badge(
			"现货充足" if deficit <= 0 else "急需补货",
			ThemeFactory.COL_GREEN_SOFT if deficit <= 0 else ThemeFactory.COL_AMBER_SOFT,
			ThemeFactory.COL_GREEN_DARK if deficit <= 0 else ThemeFactory.COL_AMBER_HOVER
		))
	tags.add_child(UiWidgets.make_badge("订单 #%d" % oid, ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
	tags.add_child(UiWidgets.make_badge(expiry_txt, ThemeFactory.COL_RED_SOFT if int(od["expires_in"]) <= 1 else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_RED_DARK if int(od["expires_in"]) <= 1 else ThemeFactory.COL_TEXT_SUB))

	# 2. 合同回款与毛利三联舱
	host.add_child(UiWidgets.make_metric_triplet_bay([
		{"label": "首年回款" if is_saas else "订单总回款", "value": ThemeFactory.fmt_compact_money(tot), "color": ThemeFactory.COL_GREEN_DARK},
		{"label": "预估毛利", "value": "%s%s" % ["+" if true_profit >= 0 else "", ThemeFactory.fmt_compact_money(true_profit)], "color": ThemeFactory.COL_GREEN_DARK if true_profit >= 0 else ThemeFactory.COL_RED_DARK},
		{"label": "库存与备货", "value": stock_txt, "color": ThemeFactory.COL_GREEN_DARK if deficit == 0 else ThemeFactory.COL_RED_DARK},
	], false))

	# 3. 采购单价与招标详单
	var detail_pc: PanelContainer = PanelContainer.new()
	detail_pc.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 12, 9))
	host.add_child(detail_pc)
	var dvb: VBoxContainer = VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 5)
	detail_pc.add_child(dvb)
	dvb.add_child(UiWidgets.make_label("合同单价与履约明细", ThemeFactory.FONT_BODY, ThemeFactory.COL_BRAND_NAVY, true))
	if state.auto_orders_active():
		var key := String(od.get("product_key", ""))
		var hold := MarketSim.retail_hold_qty(state, key)
		var note := "订单优先，可用全部现货交付。"
		if not MarketSim.auto_ops_coverage(state)["keys"].has(key):
			note = "商品未托管。可手动交付，或在货架指定优先托管。"
		elif true_profit <= 0:
			note = "按当前成本没有毛利，托管将暂缓交付。手动交付仍可回款。"
		elif hold > 0:
			note = "预计给门店留 %d 件。补货后如不足 %d 件，本单将暂缓交付。" % [hold, hold + int(od.qty)]
		var policy_note := UiWidgets.make_label(note, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		policy_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dvb.add_child(policy_note)
	var p_lbl: Label = UiWidgets.make_label("采购规模与结算单价：%s" % price_txt, ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT)
	p_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dvb.add_child(p_lbl)
	if is_saas:
		var subscription := UiWidgets.make_label("首年收取合同净额的 55%%。云成本 %s（12%%），本次净入账 %s。第 13 个月起按留存订户另计续费。" % [
			ThemeFactory.fmt_money(int(pv.cloud_cost)), ThemeFactory.fmt_money(int(pv.net_gain))
		], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		subscription.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dvb.add_child(subscription)
	if is_t and not is_late:
		var bpv_m: Dictionary = MarketSim.tender_bid_preview(state, data, od)
		var bid_info: Label = UiWidgets.make_label("重点招标冲标：当前综合竞争力 %d · 加价 +12%% 胜率 %d%% · 成交总回款 %s（额外 +%s，声望 +1；流标则订单取消）" % [
			int(bpv_m["comp_score"]), int(bpv_m["win_pct"]),
			ThemeFactory.fmt_compact_money(int(bpv_m["bid_total"])),
			ThemeFactory.fmt_compact_money(int(bpv_m["extra_rev"])),
		], ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER, true)
		bid_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dvb.add_child(bid_info)

	# 4. 履约与冲标操作区
	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	host.add_child(act_row)
	var b_go: Button = Button.new()
	b_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_go.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(36.0))
	var oid_cap: int = oid
	if deficit <= 0:
		b_go.text = "迟交回款 %s" % ThemeFactory.fmt_compact_money(tot) if is_late else ("稳妥交付 %s" % ThemeFactory.fmt_compact_money(tot) if is_t else "立即交付回款 %s" % ThemeFactory.fmt_compact_money(tot))
		ThemeFactory.style_role_button(b_go, "positive", 7)
		b_go.pressed.connect(func() -> void: on_notify.call(MarketSim.fulfill_order(state, oid_cap), "cash"))
	else:
		var is_ret_blk: bool = bool(pv.get("retired_block", false))
		var tp_lbl: String = ("毛利+%s" % ThemeFactory.fmt_compact_money(true_profit)) if true_profit >= 0 else ("亏%s" % ThemeFactory.fmt_compact_money(-true_profit))
		b_go.text = "产品已停产无法补货" if is_ret_blk else "补齐%d并交付 (%s)" % [deficit, tp_lbl]
		ThemeFactory.style_role_button(b_go, "gold", 7)
		UiWidgets.apply_affordability(b_go, state.cash, rcost, is_ret_blk)
		b_go.pressed.connect(func() -> void: on_notify.call(MarketSim.restock_and_fulfill_order(state, oid_cap), "cash"))
	UiWidgets.attach_button_juice(b_go)
	act_row.add_child(b_go)

	if is_t and not is_late:
		var bpv: Dictionary = MarketSim.tender_bid_preview(state, data, od)
		var b_bid: Button = Button.new()
		b_bid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_bid.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(36.0))
		b_bid.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		if deficit <= 0:
			b_bid.text = "加价+12%%冲标 (胜率%d%% · +%s)" % [int(bpv["win_pct"]), ThemeFactory.fmt_compact_money(int(bpv["extra_rev"]))]
			b_bid.tooltip_text = "凭借产品竞争力(%d)、声望与销售团队实力尝试加价 +12%% 报价（成交回款 %s · 额外声望+1；若流标则订单取消）" % [int(bpv["comp_score"]), ThemeFactory.fmt_compact_money(int(bpv["bid_total"]))]
			UiWidgets.style_console_key(b_bid, false, ThemeFactory.COL_AMBER, false)
			UiWidgets.attach_button_juice(b_bid)
			b_bid.pressed.connect(func() -> void: on_notify.call(MarketSim.bid_tender_order(state, data, oid_cap), "unlock"))
		else:
			b_bid.text = "备齐现货后可冲标 +12%% (胜率%d%%)" % int(bpv["win_pct"])
			b_bid.disabled = true
			b_bid.tooltip_text = "加价冲标要求先备齐现货（当前缺口 %d 台）" % deficit
			ThemeFactory.style_ghost_button(b_bid, ThemeFactory.COL_MUTED, 7)
		act_row.add_child(b_bid)

	# 5. 批量与供销托管状态条
	if ready_cnt >= 2:
		var obar: PanelContainer = PanelContainer.new()
		obar.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_POSITIVE_BORDER, 10, 6))
		host.add_child(obar)
		var ohb: HBoxContainer = HBoxContainer.new()
		ohb.add_theme_constant_override("separation", 8)
		obar.add_child(ohb)
		var olbl: Label = UiWidgets.make_label("共有 %d 笔现货充足大单可一次回款 %s" % [ready_cnt, ThemeFactory.fmt_compact_money(ready_rev)], ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK, true)
		olbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		olbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ohb.add_child(olbl)
		var b_all_od: Button = Button.new()
		b_all_od.text = "一键交付全部 (%d笔)" % ready_cnt
		b_all_od.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(28.0))
		ThemeFactory.style_role_button(b_all_od, "positive", 6)
		UiWidgets.attach_button_juice(b_all_od)
		b_all_od.pressed.connect(func() -> void: on_notify.call(MarketSim.fulfill_all_ready_orders(state), "cash"))
		ohb.add_child(b_all_od)

	_render_auto_bar(host, state, cov_o, on_notify)


static func _render_auto_bar(host: VBoxContainer, state: GameState, cov_o: Dictionary, on_notify: Callable) -> void:
	var auto_od_bar: PanelContainer = PanelContainer.new()
	auto_od_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(
		ThemeFactory.COL_GREEN_SOFT if state.auto_orders_active() else ThemeFactory.COL_AMBER_SOFT,
		ThemeFactory.COL_GREEN if state.auto_orders_active() else ThemeFactory.COL_AMBER,
		9, 1, 10, 6
	))
	host.add_child(auto_od_bar)
	var aohb: HBoxContainer = HBoxContainer.new()
	aohb.add_theme_constant_override("separation", 8)
	auto_od_bar.add_child(aohb)
	var ao_txt: String = "● %s · 托管 %d/%d 款，仅自动交付盈利订单。可到货架切换供销策略。" % [
		"门店留货" if state.protect_retail else "订单优先",
		int(cov_o.get("managed_count", 0)), int(cov_o.get("cap", 3))
	] if state.auto_orders_active() else "提示：到期未交付的客户订单会错失回款，开启「供销托管」可按月自动履约（无抽成）。"
	var aolbl: Label = UiWidgets.make_label(ao_txt, ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK if state.auto_orders_active() else ThemeFactory.COL_AMBER_HOVER, true)
	aolbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aolbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aohb.add_child(aolbl)
	if not state.auto_orders_active():
		var b_en_od: Button = Button.new()
		b_en_od.text = "开启供销托管"
		b_en_od.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(28.0))
		ThemeFactory.style_role_button(b_en_od, "positive", 6)
		UiWidgets.attach_button_juice(b_en_od)
		b_en_od.pressed.connect(func() -> void:
			state.set_auto_ops_mode(maxi(2, state.auto_ops_mode))
			on_notify.call({"ok": true, "msg": "已开启【供销托管】：下月起自动补货并交付管理上限内客户订单！"}, "click")
		)
		aohb.add_child(b_en_od)
