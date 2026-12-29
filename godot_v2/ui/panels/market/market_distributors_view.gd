class_name MarketDistributorsView
extends RefCounted

# 卖场子视图：下游全国分销渠道主副双栏（1 行网络脉搏条含 DistributorSlotPips + 左 38% 极简清单含返利政策▾ + 右 62% 渠道检视器）
# 零裸色值，字号 >= 12，支持窄屏 < 960px 单栏切换与 ↑/↓ 键盘切项

static var selected_dist_id: String = ""
static var dist_filter: String = "all"
static var narrow_detail_open: bool = false


static func reset_view_state() -> void:
	selected_dist_id = ""
	dist_filter = "all"
	narrow_detail_open = false


static func _refresh(on_refresh: Callable) -> void:
	if on_refresh.is_valid():
		on_refresh.call()


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_open_panel: Callable,
	on_refresh: Callable = Callable()
) -> void:
	var avail: Array = MarketSim.available_distributors(state, data)
	var pol: Dictionary = MarketSim.distributor_policy_info(state.distributor_policy)
	var last_d_u: int = 0
	var last_d_rev: int = 0
	for d_r in state.distributors:
		last_d_u += int((d_r as Dictionary).get("last_month_sold", 0))
		last_d_rev += int((d_r as Dictionary).get("last_month_rev", 0))

	# 1 行精简网络脉搏条（保留 DistributorSlotPips 命名节点）
	var pulse: PanelContainer = PanelContainer.new()
	pulse.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 10, 5))
	body.add_child(pulse)
	var phb: HBoxContainer = HBoxContainer.new()
	phb.add_theme_constant_override("separation", 8)
	pulse.add_child(phb)
	var head_title: Label = UiWidgets.make_label("自研下游分销网络 · 已签约 %d/%d 家 · 上月 %d 套 (%s)" % [
		state.distributors.size(), avail.size(), last_d_u, ThemeFactory.fmt_compact_money(last_d_rev)
	], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
	head_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_title.clip_text = true
	head_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head_title.mouse_filter = Control.MOUSE_FILTER_PASS
	head_title.tooltip_text = "下游提货不占门店零售上限。前两家由本地仓供货，扩区后直销、联销产品增加仓配费，全国总代已覆盖。单品详情显示净回款。"
	phb.add_child(head_title)

	var pol_badge: PanelContainer = UiWidgets.make_badge("返利·%s" % String(pol["name"]), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY_HOVER)
	pol_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pol_badge.mouse_filter = Control.MOUSE_FILTER_PASS
	pol_badge.tooltip_text = String(pol["desc"])
	phb.add_child(pol_badge)

	var dist_pips: UiWidgets.SlotPipBar = UiWidgets.SlotPipBar.new(state.distributors.size(), avail.size())
	dist_pips.name = "DistributorSlotPips"
	dist_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dist_pips.tooltip_text = "全国分销合作柜位：已签约 %d 家 / 当前开放 %d 家，不占自有门店客流上限" % [state.distributors.size(), avail.size()]
	phb.add_child(dist_pips)
	if state.distributors.size() >= 2:
		var warehouse := UiWidgets.make_label("跨区仓配已计入净价。直销 %.2f%% · 联销 %.2f%% · 总代已覆盖。第 3 至 6 家逐步增加，管理部前 3 人可降低直销仓配费。" % [
			MarketSim.distribution_logistics_rate(state, 0) * 100.0,
			MarketSim.distribution_logistics_rate(state, 1) * 100.0,
		], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		warehouse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(warehouse)

	var active_own_cnt: int = 0
	for op_chk in state.own_products:
		if not bool((op_chk as Dictionary).get("obsolete", false)):
			active_own_cnt += 1

	if active_own_cnt <= 0:
		var emp_o: PanelContainer = PanelContainer.new()
		emp_o.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 10, 5))
		body.add_child(emp_o)
		var ev_o: HBoxContainer = HBoxContainer.new()
		ev_o.add_theme_constant_override("separation", 8)
		emp_o.add_child(ev_o)
		var el_o: Label = UiWidgets.make_label("当前尚无在售自研产品：请先在研发中心立项推出首款自研新品，即可开启招募全国代理商！", ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER, true)
		el_o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		el_o.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ev_o.add_child(el_o)
		var b_rd: Button = Button.new()
		b_rd.text = "前往研发中心 →"
		b_rd.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(26.0))
		ThemeFactory.style_role_button(b_rd, "positive", 6)
		UiWidgets.attach_button_juice(b_rd)
		b_rd.pressed.connect(func() -> void:
			if ProgressionSim.is_unlocked(state, "research"):
				on_open_panel.call("research", 0)
			else:
				on_notify.call({"ok": false, "msg": "【研发中心】尚未解锁：招募首位研发人才或推进至 1984年04月 自动开启！"}, "alert")
		)
		ev_o.add_child(b_rd)

	# 按 已签约 → 可招募 → 待解锁 排序
	var ordered_dists: Array = []
	var cnt_signed: int = 0
	var cnt_rec: int = 0
	var cnt_locked: int = 0
	for bucket in range(3):
		for raw_d_chk in avail:
			var dc: Dictionary = raw_d_chk as Dictionary
			var d_signed: bool = bool(dc.get("signed", false))
			var d_rec: bool = bool(dc.get("can_recruit", false))
			var b_idx: int = 0 if d_signed else (1 if d_rec else 2)
			if b_idx == bucket:
				ordered_dists.append(dc)
				if b_idx == 0:
					cnt_signed += 1
				elif b_idx == 1:
					cnt_rec += 1
				else:
					cnt_locked += 1

	if ordered_dists.is_empty():
		var emp_d: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp_d)
		var emp_d_l: Label = UiWidgets.make_label("当前年代暂无开放的全国分销商，随年代演进将陆续解锁合作渠道。", ThemeFactory.FONT_BODY, ThemeFactory.COL_MUTED)
		emp_d_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp_d.add_child(emp_d_l)
		return

	var filtered: Array = []
	for raw_it in ordered_dists:
		var it: Dictionary = raw_it as Dictionary
		var is_s: bool = bool(it.get("signed", false))
		var can_r: bool = bool(it.get("can_recruit", false))
		if dist_filter == "signed" and not is_s:
			continue
		if dist_filter == "recruitable" and (is_s or not can_r):
			continue
		if dist_filter == "locked" and (is_s or can_r):
			continue
		filtered.append(it)

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var split: Dictionary = UiWidgets.make_master_detail_split(
		vp_w,
		narrow_detail_open and not filtered.is_empty(),
		func() -> void:
			narrow_detail_open = false
			_refresh(on_refresh),
		0.38,
		520.0,
		"MarketDistributorsSplit"
	)
	body.add_child(split["root"] as Control)
	var left_vbox: VBoxContainer = split["left_vbox"] as VBoxContainer
	var right_vbox: VBoxContainer = split["right_vbox"] as VBoxContainer
	var is_narrow: bool = bool(split["is_narrow"])

	# 左栏顶控制条：渠道数 + 返利政策 ▾ 弹出菜单
	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 6)
	left_vbox.add_child(top_hb)
	var cnt_l: Label = UiWidgets.make_label("分销渠道 (%d)" % ordered_dists.size(), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true)
	cnt_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cnt_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_hb.add_child(cnt_l)

	var pol_menu_items: Array = [{"separator": true, "label": "全局分销返利政策"}]
	for pi in range(MarketSim.DISTRIBUTOR_POLICIES.size()):
		var pd: Dictionary = MarketSim.distributor_policy_info(pi)
		pol_menu_items.append({
			"id": str(pi),
			"label": ("%s " % ("●" if state.distributor_policy == pi else "○")) + String(pd["name"]),
		})
	top_hb.add_child(UiWidgets.make_batch_menu_button("返利政策 ▾", pol_menu_items, func(sel_pid: String) -> void:
		on_notify.call_deferred(MarketSim.set_distributor_policy(state, int(sel_pid)), "click")
	, ThemeFactory.COL_PRIMARY, "DistPolicyMenuBtn"))
	_render_channel_race(left_vbox, state, data, on_notify)

	# 筛选胶囊
	left_vbox.add_child(UiWidgets.make_filter_pill_bar([
		{"id": "all", "label": "全部 (%d)" % ordered_dists.size(), "accent": ThemeFactory.COL_PRIMARY},
		{"id": "signed", "label": "已签约 (%d)" % cnt_signed, "accent": ThemeFactory.COL_GREEN},
		{"id": "recruitable", "label": "可招募 (%d)" % cnt_rec, "accent": ThemeFactory.COL_AMBER},
		{"id": "locked", "label": "待解锁 (%d)" % cnt_locked, "accent": ThemeFactory.COL_MUTED},
	], dist_filter, func(sel_f: Variant) -> void:
		dist_filter = String(sel_f)
		narrow_detail_open = false
		_refresh(on_refresh)
	, ThemeFactory.COL_PRIMARY, true))

	if filtered.is_empty():
		var emp_f: Label = UiWidgets.make_label("当前筛选下暂无渠道伙伴。", ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
		left_vbox.add_child(emp_f)
		var b_all: Button = Button.new()
		b_all.text = "显示全部渠道"
		b_all.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(30.0))
		ThemeFactory.style_role_button(b_all, "positive", 6)
		UiWidgets.attach_button_juice(b_all)
		b_all.pressed.connect(func() -> void:
			dist_filter = "all"
			narrow_detail_open = false
			_refresh(on_refresh)
		)
		left_vbox.add_child(b_all)
		right_vbox.add_child(UiWidgets.make_label("请切换筛选条件查看其他分销渠道。", ThemeFactory.FONT_BODY, ThemeFactory.COL_MUTED))
		return

	# 选中项防越界自动回退首项
	var ordered_ids: Array[String] = []
	var selected_it: Dictionary = {}
	for raw_it in filtered:
		var it_d: Dictionary = raw_it as Dictionary
		var did_s: String = String(it_d["id"])
		ordered_ids.append(did_s)
		if did_s == selected_dist_id:
			selected_it = it_d
	if selected_it.is_empty():
		selected_it = filtered[0] as Dictionary
		selected_dist_id = String(selected_it["id"])
		narrow_detail_open = false

	# 注册 ↑/↓ 键盘切项
	var ids_cap: Array[String] = ordered_ids.duplicate()
	UiWidgets.register_master_nav(func(delta: int) -> bool:
		if ids_cap.size() <= 1:
			return false
		var cur_i: int = ids_cap.find(selected_dist_id)
		if cur_i < 0:
			cur_i = 0
		var nxt_i: int = clampi(cur_i + delta, 0, ids_cap.size() - 1)
		if nxt_i == cur_i:
			return false
		selected_dist_id = ids_cap[nxt_i]
		_refresh(on_refresh)
		return true
	)

	# 左 38% 极简清单行
	var dist_icon: Texture2D = ThemeFactory.get_icon("talent")
	for raw_it in filtered:
		var it: Dictionary = raw_it as Dictionary
		var did: String = String(it["id"])
		var is_signed: bool = bool(it["signed"])
		var can_rec: bool = bool(it["can_recruit"])
		var rec: Dictionary = it.get("record", {}) as Dictionary
		var starve_m: int = int(rec.get("starve_months", 0)) if is_signed else 0
		var pref_k: String = String(it.get("kind_pref", "any"))
		var pref_short: String = "偏好软件" if pref_k == "software" else ("偏好硬件" if pref_k == "hardware" else "全品类")

		var st_txt: String = "条件未达"
		var st_bg: Color = ThemeFactory.COL_SURFACE_ALT
		var st_fg: Color = ThemeFactory.COL_MUTED
		var kpi_txt: String = "~%d套/月" % int(it["est_monthly_units"])
		var kpi_col: Color = ThemeFactory.COL_PRIMARY if can_rec else ThemeFactory.COL_MUTED
		var acc_c: Color = ThemeFactory.COL_AMBER if (is_signed and starve_m >= 2) else ThemeFactory.COL_PRIMARY
		if is_signed:
			if starve_m >= 2:
				st_txt = "▲断货预警"
				st_bg = ThemeFactory.COL_AMBER_SOFT
				st_fg = ThemeFactory.COL_AMBER_HOVER
			else:
				st_txt = "正常履约"
				st_bg = ThemeFactory.COL_GREEN_SOFT
				st_fg = ThemeFactory.COL_GREEN_DARK
			var lm_sold: int = int(rec.get("last_month_sold", 0))
			kpi_txt = "%d套/月" % lm_sold
			kpi_col = ThemeFactory.COL_AMBER_HOVER if starve_m >= 2 else (ThemeFactory.COL_GREEN_DARK if lm_sold > 0 else ThemeFactory.COL_MUTED)
		elif can_rec:
			st_txt = "可招募"
			st_bg = ThemeFactory.COL_AMBER_SOFT
			st_fg = ThemeFactory.COL_AMBER_HOVER

		var did_cap: String = did
		left_vbox.add_child(UiWidgets.make_master_list_row(
			String(it["name"]),
			st_txt,
			st_bg,
			st_fg,
			kpi_txt,
			kpi_col,
			did == selected_dist_id,
			func() -> void:
				selected_dist_id = did_cap
				if is_narrow:
					narrow_detail_open = true
				_refresh(on_refresh),
			dist_icon,
			"%s · %d开放" % [pref_short, int(it.get("open_year", 1984))],
			acc_c,
			String(it["region"]),
			ThemeFactory.COL_PRIMARY_SOFT,
			ThemeFactory.COL_PRIMARY
		))

	# 右 62% 分销商详情检视器
	_render_distributor_inspector(right_vbox, selected_it, state, data, pol, on_notify)


static func _channel_line(host: VBoxContainer, content: String, accent: Color = ThemeFactory.COL_TEXT_SUB) -> void:
	var line := UiWidgets.make_label(content, ThemeFactory.FONT_META, accent, true)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host.add_child(line)


static func _render_channel_race(host: VBoxContainer, state: GameState, data: DataLoader, on_notify: Callable) -> void:
	var race := state.channel_race
	if race.is_empty():
		var sold := 0
		for dist in state.distributors:
			sold += int(dist.get("total_sold", 0))
		_channel_line(host, "经营满 18 个月、财富榜前三且在约渠道累计提货 350 件后，交货月末开启渠道争夺。当前 %d 件。" % sold)
		return
	if state.distributors.is_empty() or state.own_products.is_empty():
		_channel_line(host, "渠道争夺暂停，签约分销商并持有自研产品后继续。")
		return
	if state.acquired_rival_ids.has(str(race.rival_id)):
		_channel_line(host, "对手已被并购，本轮作废。待其他友商接手后重新开标。")
		return
	var card := UiWidgets.make_card(ThemeFactory.COL_AGENCY, ThemeFactory.COL_SURFACE_WARM)
	host.add_child(card)
	var rows := VBoxContainer.new()
	card.add_child(rows)
	var topic: Dictionary = RivalAiSim.CHANNEL_ROUNDS[int(race.focus)]
	_channel_line(rows, "%s · 对阵%s  %d 胜 %d 负" % [topic.name, race.rival_name, race.wins, int(race.played) - int(race.wins)], ThemeFactory.COL_BRAND_NAVY)
	var modes := UiWidgets.make_filter_pill_bar([
		{"id": false, "label": "销量优先", "tooltip": "按产品热度和代理商偏好选品"},
		{"id": true, "label": "竞标优先", "tooltip": "持续优先提取本季得分最高的现货，同分按销量选品"},
	], bool(race.get("bid_first", false)), func(mode: Variant) -> void:
		# 先完成触控派发，再刷新双栏，避免松手时销毁按钮。
		on_notify.call_deferred(MarketSim.set_channel_priority(state, bool(mode)), "click")
	, ThemeFactory.COL_PRIMARY, true)
	modes.name = "ChannelPriority"
	rows.add_child(modes)
	var bids: Array = race.get("bids", [])
	if not bids.is_empty():
		var rival_product: Dictionary = bids[0]
		var quality := " · 品质 %d" % rival_product.quality if int(rival_product.pid) >= 0 else ""
		_channel_line(rows, "%s · %s%s" % [rival_product.get("seat", "对手投标品"), rival_product.product, quality])
	var record := int(race.get("record", 0))
	var goal := "三连冠解锁渠道大满贯" if record < 3 else ("六连冠解锁渠道双冠王" if record < 6 else "渠道双冠王 · 最长 %d 连冠" % record)
	_channel_line(rows, "当前 %d 连冠 · %s" % [race.get("streak", 0), goal])
	var defense := "（含卫冕 +%d）" % race.defense if int(race.defense) > 0 else ""
	_channel_line(rows, "每月 ≥%d 件且均分 ≥%d%s。三局两胜，下季分销额度胜 +10%%、负 -22%%。" % [race.minimum, race.target, defense])
	var best := {}
	for offer in MarketSim.distributor_offers(state, data):
		if int(offer.bid) > int(best.get("bid", -1)):
			best = offer
	if best.is_empty():
		_channel_line(rows, "暂无可供分销的现货，请补货。", ThemeFactory.COL_AMBER_HOVER)
	else:
		_channel_line(rows, "现货最高 %d 分 · %s（%d 件）" % [best.bid, best.op.name, best.op.stock], ThemeFactory.COL_PRIMARY_HOVER)
		var quote: Dictionary = best.quote
		if quote.overpriced:
			_channel_line(rows, "超过认可价 ¥%d，预计提货减少 %d%%，每件结算 ¥%d。" % [quote.max_price, roundi((1.0 - float(quote.demand_mult)) * 100.0), quote.net_unit], ThemeFactory.COL_AMBER_HOVER)
		_channel_line(rows, "按提货量加权。%s。" % topic.hint)
	if race.has("last_won"):
		var shortfall := maxi(0, int(race.get("last_minimum", 0)) - int(race.last_units))
		var cause := "胜" if race.last_won else ("负，少交 %d 件" % shortfall if shortfall > 0 else "负，评分不足")
		_channel_line(rows, "上月%s · 提货 %d 件，得分 %d/%d" % [cause, race.last_units, race.last_score, race.last_target])
	if race.has("result"):
		_channel_line(rows, race.result, ThemeFactory.COL_PRIMARY_HOVER)
	var upcoming: Dictionary = RivalAiSim.CHANNEL_ROUNDS[(int(race.focus) + 1) % RivalAiSim.CHANNEL_ROUNDS.size()]
	_channel_line(rows, "距下轮%s还有 %d 个月" % [upcoming.name, 3 - int(race.played)])


static func _render_distributor_inspector(
	host: VBoxContainer,
	it: Dictionary,
	state: GameState,
	data: DataLoader,
	pol: Dictionary,
	on_notify: Callable
) -> void:
	var did: String = String(it["id"])
	var is_signed: bool = bool(it["signed"])
	var can_rec: bool = bool(it["can_recruit"])
	var rec: Dictionary = it.get("record", {}) as Dictionary
	var starve_m: int = int(rec.get("starve_months", 0)) if is_signed else 0
	var t_d: Dictionary = MarketSim.distributor_tier_info(rec) if is_signed else {}

	# 1. 英雄抬头区
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	host.add_child(title_row)
	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(36.0, 36.0)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(
		ThemeFactory.COL_PRIMARY_SOFT if (is_signed or can_rec) else ThemeFactory.COL_SURFACE_ALT,
		ThemeFactory.COL_POSITIVE_BORDER if (is_signed or can_rec) else ThemeFactory.COL_CARD_BORDER,
		8, 1, 6, 6
	))
	var icon_tr: TextureRect = UiWidgets.make_icon_badge("talent", 22)
	icon_tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(icon_tr)
	title_row.add_child(icon_box)
	var title_l: Label = UiWidgets.make_label(String(it["name"]), 18, ThemeFactory.COL_TEXT if (is_signed or can_rec) else ThemeFactory.COL_TEXT_SUB, true)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_row.add_child(title_l)
	title_row.add_child(UiWidgets.make_label("%d年开放" % int(it.get("open_year", 1984)), ThemeFactory.FONT_META, ThemeFactory.COL_MUTED, true))

	var tags: HFlowContainer = HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 4)
	host.add_child(tags)
	if is_signed:
		if starve_m >= 2:
			tags.add_child(UiWidgets.make_badge("▲ 连续断货预警", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		else:
			tags.add_child(UiWidgets.make_badge("正常履约", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
	else:
		tags.add_child(UiWidgets.make_badge(
			"可招募" if can_rec else "条件未达",
			ThemeFactory.COL_AMBER_SOFT if can_rec else ThemeFactory.COL_SURFACE_ALT,
			ThemeFactory.COL_AMBER_HOVER if can_rec else ThemeFactory.COL_MUTED
		))
	tags.add_child(UiWidgets.make_badge(String(it["region"]), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
	var pref_k: String = String(it.get("kind_pref", "any"))
	if pref_k == "software":
		tags.add_child(UiWidgets.make_badge("偏好软件 +20%", ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY_HOVER))
	elif pref_k == "hardware":
		tags.add_child(UiWidgets.make_badge("偏好硬件 +20%", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	else:
		tags.add_child(UiWidgets.make_badge("全品类通吃", ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
	if is_signed:
		var t_lv_d: int = int(t_d.get("tier", 1))
		tags.add_child(UiWidgets.make_badge(
			String(t_d["label"]) + ((" +%d%%量" % int(round(float(t_d["vol_bonus"]) * 100.0))) if t_lv_d > 1 else ""),
			ThemeFactory.COL_AMBER_SOFT if t_lv_d >= 3 else ThemeFactory.COL_GREEN_SOFT,
			ThemeFactory.COL_AMBER_HOVER if t_lv_d >= 3 else ThemeFactory.COL_GREEN_DARK
		))
	else:
		tags.add_child(UiWidgets.make_badge("声望≥%d" % int(it["req_rep"]), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
		if int(it["eff_req_comp"]) > 0:
			tags.add_child(UiWidgets.make_badge("竞争力≥%d" % int(it["eff_req_comp"]), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))

	var desc_pc: PanelContainer = PanelContainer.new()
	desc_pc.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 12, 8))
	host.add_child(desc_pc)
	var desc_l: Label = UiWidgets.make_label(String(it["desc"]), ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT_SUB)
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_pc.add_child(desc_l)

	# 2. 核心指标三联舱
	if is_signed:
		var lp: String = String(rec.get("last_product", ""))
		var lm_sold: int = int(rec.get("last_month_sold", 0))
		var lm_rev: int = int(rec.get("last_month_rev", 0))
		var sold_col: Color = ThemeFactory.COL_AMBER_HOVER if starve_m >= 2 else (ThemeFactory.COL_MUTED if lm_sold <= 0 else ThemeFactory.COL_PRIMARY)
		var rev_col: Color = ThemeFactory.COL_AMBER_HOVER if starve_m >= 2 else (ThemeFactory.COL_MUTED if lm_rev <= 0 else ThemeFactory.COL_GREEN_DARK)
		host.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "上月提货", "value": "%d 套" % lm_sold, "color": sold_col},
			{"label": "上月回款", "value": ThemeFactory.fmt_compact_money(lm_rev), "color": rev_col},
			{"label": "累计分销%s" % (("·" + lp.left(4)) if not lp.is_empty() else ""), "value": "%d 套 (%s)" % [int(rec.get("total_sold", 0)), ThemeFactory.fmt_compact_money(int(rec.get("total_revenue", 0)))], "color": ThemeFactory.COL_TEXT},
		], false))
	else:
		host.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "预计月提货", "value": "~%d 套/月" % int(it["est_monthly_units"]), "color": ThemeFactory.COL_PRIMARY if can_rec else ThemeFactory.COL_TEXT_SUB},
			{"label": "渠道签约费", "value": ThemeFactory.fmt_compact_money(int(it["sign_cost"])), "color": ThemeFactory.COL_AMBER_HOVER if can_rec else ThemeFactory.COL_TEXT_SUB},
			{"label": "渠道性质", "value": "不占门店客流", "color": ThemeFactory.COL_GREEN_DARK if can_rec else ThemeFactory.COL_MUTED},
		], false))

	# 3. 合作进度或准入条件
	if is_signed:
		var prog_pc: PanelContainer = PanelContainer.new()
		prog_pc.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(
			ThemeFactory.COL_AMBER_SOFT if starve_m >= 2 else ThemeFactory.COL_SURFACE_WARM,
			ThemeFactory.COL_WARNING_BORDER if starve_m >= 2 else ThemeFactory.COL_CARD_BORDER,
			12, 8
		))
		host.add_child(prog_pc)
		var prog_txt: String = ""
		var prog_col: Color = ThemeFactory.COL_TEXT_SUB
		if starve_m >= 2:
			prog_txt = "已连续断货 %d 个月：请及时在【我的在售货架】补足自研现货，避免分销伙伴流失。" % starve_m
			prog_col = ThemeFactory.COL_AMBER_HOVER
		else:
			var nxt_u: int = int(t_d.get("next_units", 0))
			var cur_u: int = int(t_d.get("sold", 0))
			if nxt_u > cur_u:
				var nxt_nm: String = "核心伙伴" if int(t_d.get("tier", 1)) == 1 else "战略总代"
				prog_txt = "合作等级进度：累计提货 %d / %d 套，距晋级「%s」还差 %d 套。" % [cur_u, nxt_u, nxt_nm, nxt_u - cur_u]
			else:
				prog_txt = "已晋级最高「战略总代」· 额外提货量 +30%"
				prog_col = ThemeFactory.COL_GREEN_DARK
		var prog_l: Label = UiWidgets.make_label(prog_txt, ThemeFactory.FONT_META, prog_col, true)
		prog_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		prog_pc.add_child(prog_l)

	# 4. 招募/解约主操作区
	var act_h: HBoxContainer = HBoxContainer.new()
	act_h.add_theme_constant_override("separation", 8)
	host.add_child(act_h)
	if is_signed:
		var did_cap1: String = did
		var b_term: Button = UiWidgets.make_confirm_action_button(
			"解除分销合作",
			"确认解约该渠道?",
			func() -> void: on_notify.call(MarketSim.terminate_distributor(state, did_cap1), "click"),
			"ghost_danger",
			2.8,
			32.0
		)
		act_h.add_child(b_term)
	elif can_rec:
		var s_cost: int = int(it["sign_cost"])
		var b_rec: Button = Button.new()
		b_rec.text = "招募签约 (%s)" % ThemeFactory.fmt_compact_money(s_cost)
		b_rec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_rec.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(36.0))
		ThemeFactory.style_role_button(b_rec, "positive", 7)
		UiWidgets.attach_button_juice(b_rec)
		UiWidgets.apply_affordability(b_rec, state.cash, s_cost)
		var did_cap2: String = did
		b_rec.pressed.connect(func() -> void: on_notify.call(MarketSim.recruit_distributor(state, data, did_cap2), "unlock"))
		act_h.add_child(b_rec)
	else:
		var lk_msg: String = String(it.get("lock_reason", "未满足条件"))
		var b_lk: Button = Button.new()
		b_lk.text = lk_msg
		b_lk.tooltip_text = lk_msg
		b_lk.disabled = true
		b_lk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_lk.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(34.0))
		ThemeFactory.style_ghost_button(b_lk, ThemeFactory.COL_MUTED, 7)
		act_h.add_child(b_lk)

	# 5. 全局返利政策切换区
	var pol_pc: PanelContainer = PanelContainer.new()
	pol_pc.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_CARD_BORDER, 12, 9))
	host.add_child(pol_pc)
	var pol_vb: VBoxContainer = VBoxContainer.new()
	pol_vb.add_theme_constant_override("separation", 6)
	pol_pc.add_child(pol_vb)
	pol_vb.add_child(UiWidgets.make_label("全局分销返利政策", ThemeFactory.FONT_BODY, ThemeFactory.COL_BRAND_NAVY, true))
	var pol_items: Array = []
	for pi in range(MarketSim.DISTRIBUTOR_POLICIES.size()):
		var pd: Dictionary = MarketSim.distributor_policy_info(pi)
		pol_items.append({
			"id": pi,
			"label": String(pd["name"]),
			"tooltip": String(pd["desc"]),
			"accent": ThemeFactory.COL_PRIMARY,
		})
	pol_vb.add_child(UiWidgets.make_filter_pill_bar(pol_items, state.distributor_policy, func(sel_id: Variant) -> void:
		on_notify.call_deferred(MarketSim.set_distributor_policy(state, int(sel_id)), "click")
	, ThemeFactory.COL_PRIMARY, true))
	var pol_desc_l: Label = UiWidgets.make_label("当前生效：%s" % String(pol["desc"]), ThemeFactory.FONT_META, ThemeFactory.COL_PRIMARY_HOVER, true)
	pol_desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pol_vb.add_child(pol_desc_l)
