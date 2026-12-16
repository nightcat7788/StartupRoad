class_name MarketDistributorsView
extends RefCounted

# 卖场子视图：下游全国分销代理商招募与返利政策（Design System V2.8 零裸色值）


class DashedFrame extends PanelContainer:
	# 未签约招募卡 / 待解锁预览卡：圆角虚线外框（StyleBoxFlat 不支持虚线，故自绘）
	var dash_color: Color = ThemeFactory.COL_AMBER
	var dash_w: float = 2.0
	var corner_r: float = 11.0

	func _init(bg: Color = ThemeFactory.COL_SURFACE_WARM, p_dash_color: Color = ThemeFactory.COL_AMBER) -> void:
		dash_color = p_dash_color
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, Color(0, 0, 0, 0), 11, 0, 12, 9, 0))

	func _draw() -> void:
		if size.x < 24.0 or size.y < 24.0:
			return
		var pts: PackedVector2Array = _round_rect(Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), corner_r, 5)
		var on_len: float = 7.0
		var off_len: float = 5.0
		var period: float = on_len + off_len
		var phase: float = 0.0
		for i in range(pts.size()):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % pts.size()]
			var seg_len: float = a.distance_to(b)
			if seg_len <= 0.01:
				continue
			var t: float = 0.0
			while t < seg_len - 0.01:
				var limit: float = on_len if phase < on_len else period
				var step: float = minf(limit - phase, seg_len - t)
				if phase < on_len:
					draw_line(a.lerp(b, t / seg_len), a.lerp(b, (t + step) / seg_len), dash_color, dash_w, true)
				t += step
				phase += step
				if phase >= period - 0.01:
					phase = 0.0

	static func _round_rect(r: Rect2, radius: float, seg: int) -> PackedVector2Array:
		var pts: PackedVector2Array = PackedVector2Array()
		var rad: float = minf(radius, minf(r.size.x, r.size.y) * 0.5)
		var centers: Array = [
			Vector2(r.position.x + r.size.x - rad, r.position.y + rad),
			Vector2(r.position.x + r.size.x - rad, r.position.y + r.size.y - rad),
			Vector2(r.position.x + rad, r.position.y + r.size.y - rad),
			Vector2(r.position.x + rad, r.position.y + rad),
		]
		for ci in range(4):
			var ctr: Vector2 = centers[ci]
			var a0: float = -PI * 0.5 + float(ci) * PI * 0.5
			for s in range(seg + 1):
				var ang: float = a0 + (PI * 0.5) * float(s) / float(seg)
				pts.append(ctr + Vector2(cos(ang), sin(ang)) * rad)
		return pts


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_notify: Callable,
	on_open_panel: Callable
) -> void:
	var avail: Array = MarketSim.available_distributors(state, data)
	var pol: Dictionary = MarketSim.distributor_policy_info(state.distributor_policy)
	var last_d_u: int = 0
	var last_d_rev: int = 0
	for d_r in state.distributors:
		last_d_u += int((d_r as Dictionary).get("last_month_sold", 0))
		last_d_rev += int((d_r as Dictionary).get("last_month_rev", 0))

	var head_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE_WARM)
	body.add_child(head_c)
	var hv: VBoxContainer = VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	head_c.add_child(hv)
	var head_top: HBoxContainer = HBoxContainer.new()
	head_top.add_theme_constant_override("separation", 10)
	hv.add_child(head_top)
	var head_title: Label = UiWidgets.make_label("自研下游分销代理商网络 · 已签约 %d / %d 家（上月分销 %d 套 · 回款 %s）" % [
		state.distributors.size(), avail.size(), last_d_u, ThemeFactory.fmt_compact_money(last_d_rev)
	], ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
	head_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_title.clip_text = true
	head_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head_top.add_child(head_title)
	var dist_pips: UiWidgets.SlotPipBar = UiWidgets.SlotPipBar.new(state.distributors.size(), avail.size())
	dist_pips.name = "DistributorSlotPips"
	dist_pips.tooltip_text = "全国分销合作柜位：已签约 %d 家 / 当前开放 %d 家，不占自有门店客流上限" % [state.distributors.size(), avail.size()]
	head_top.add_child(dist_pips)
	var sub_l: Label = UiWidgets.make_label("与单品「直营/联销/总代」铺货档叠加生效：签约各地分销伙伴后，对方每月按团队与门店履约带宽额外批量提走自研现货、不占自有门店零售上限。", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(sub_l)

	var pol_items: Array = []
	for pi in range(MarketSim.DISTRIBUTOR_POLICIES.size()):
		var pd: Dictionary = MarketSim.distributor_policy_info(pi)
		pol_items.append({
			"id": pi,
			"label": String(pd["name"]),
			"tooltip": String(pd["desc"]),
			"accent": ThemeFactory.COL_PRIMARY,
		})
	# 对照图3右栏「返利政策切换 FilterPillBar」：稳健让利 / 积极铺货 / 重金冲量
	var pol_row: HBoxContainer = HBoxContainer.new()
	pol_row.add_theme_constant_override("separation", 8)
	hv.add_child(pol_row)
	pol_row.add_child(UiWidgets.make_label("返利政策：", ThemeFactory.FONT_META, ThemeFactory.COL_MUTED, true))
	var policy_pills: HFlowContainer = UiWidgets.make_filter_pill_bar(pol_items, state.distributor_policy, func(sel_id: Variant) -> void:
		on_notify.call(MarketSim.set_distributor_policy(state, int(sel_id)), "click")
	, ThemeFactory.COL_PRIMARY, true)
	policy_pills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pol_row.add_child(policy_pills)

	var pol_desc_l: Label = UiWidgets.make_label("当前生效：%s" % String(pol["desc"]), ThemeFactory.FONT_META, ThemeFactory.COL_PRIMARY_HOVER, true)
	pol_desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(pol_desc_l)

	var active_own_cnt: int = 0
	for op_chk in state.own_products:
		if not bool((op_chk as Dictionary).get("obsolete", false)):
			active_own_cnt += 1

	if active_own_cnt <= 0:
		var emp_o: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		body.add_child(emp_o)
		var ev_o: HBoxContainer = HBoxContainer.new()
		ev_o.add_theme_constant_override("separation", 10)
		emp_o.add_child(ev_o)
		var el_o: Label = UiWidgets.make_label("当前尚无在售自研产品：请先在研发中心立项推出首款自研新品，即可开启招募全国代理商！", ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER, true)
		el_o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		el_o.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ev_o.add_child(el_o)
		var b_rd: Button = Button.new()
		b_rd.text = "前往研发中心 →"
		b_rd.custom_minimum_size = Vector2(128, ThemeFactory.eff_btn_height(30.0))
		ThemeFactory.style_role_button(b_rd, "positive", 6)
		UiWidgets.attach_button_juice(b_rd)
		b_rd.pressed.connect(func() -> void:
			if ProgressionSim.is_unlocked(state, "research"):
				on_open_panel.call("research", 0)
			else:
				on_notify.call({"ok": false, "msg": "【研发中心】尚未解锁：招募首位研发人才或推进至 1984年04月 自动开启！"}, "alert")
		)
		ev_o.add_child(b_rd)

	# 展示当前年代全部已开放分销商（与抬头「已签约 X / Y 家」一致），按 已签约 → 可招募 → 待解锁 排序
	var ordered_dists: Array = []
	for bucket in range(3):
		for raw_d_chk in avail:
			var dc: Dictionary = raw_d_chk as Dictionary
			var d_signed: bool = bool(dc.get("signed", false))
			var d_rec: bool = bool(dc.get("can_recruit", false))
			var b_idx: int = 0 if d_signed else (1 if d_rec else 2)
			if b_idx == bucket:
				ordered_dists.append(dc)

	if ordered_dists.is_empty():
		var emp_d: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp_d)
		var emp_d_l: Label = UiWidgets.make_label("当前年代暂无开放的全国分销商，随年代演进将陆续解锁合作渠道。", ThemeFactory.FONT_META, ThemeFactory.COL_MUTED)
		emp_d_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp_d.add_child(emp_d_l)
		return

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.columns = 1 if ordered_dists.size() == 1 else ThemeFactory.responsive_grid_columns(vp_w, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)

	for raw_it in ordered_dists:
		var it: Dictionary = raw_it as Dictionary
		var did: String = String(it["id"])
		var is_signed: bool = bool(it["signed"])
		var can_rec: bool = bool(it["can_recruit"])
		var rec: Dictionary = it.get("record", {}) as Dictionary
		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 5)
		if is_signed:
			var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(
				ThemeFactory.COL_GREEN,
				ThemeFactory.COL_SURFACE_SAGE,
				false, 11, 8
			)
			card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			grid.add_child(card)
			card.add_child(vb)
		else:
			var d_bg: Color = ThemeFactory.COL_SURFACE_WARM if can_rec else ThemeFactory.COL_SURFACE_ALT
			var d_col: Color = ThemeFactory.COL_AMBER if can_rec else ThemeFactory.COL_BORDER
			var d_card: DashedFrame = DashedFrame.new(d_bg, d_col)
			grid.add_child(d_card)
			d_card.add_child(vb)

		# 标题行：渠道名称 + 右上角开放年份标签（避免暴露内部英文 ID）
		var title_row: HBoxContainer = HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 8)
		vb.add_child(title_row)
		var title_l: Label = UiWidgets.make_label(String(it["name"]), 16, ThemeFactory.COL_TEXT if (is_signed or can_rec) else ThemeFactory.COL_TEXT_SUB, true)
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_row.add_child(title_l)
		title_row.add_child(UiWidgets.make_label("%d年开放" % int(it.get("open_year", 1984)), ThemeFactory.FONT_META, ThemeFactory.COL_MUTED, true))

		# 状态徽章行（正常履约 / ▲连续断货预警 / 可招募 / 条件未达）
		var tags: HFlowContainer = HFlowContainer.new()
		tags.add_theme_constant_override("h_separation", 5)
		tags.add_theme_constant_override("v_separation", 4)
		vb.add_child(tags)
		var starve_m: int = int(rec.get("starve_months", 0)) if is_signed else 0
		var t_d: Dictionary = MarketSim.distributor_tier_info(rec) if is_signed else {}
		if is_signed:
			if starve_m >= 2:
				tags.add_child(UiWidgets.make_badge("▲ 连续断货预警", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
			else:
				tags.add_child(UiWidgets.make_badge("正常履约", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		else:
			tags.add_child(UiWidgets.make_badge(
				"可招募" if can_rec else "条件未达",
				ThemeFactory.COL_AMBER_SOFT if can_rec else ThemeFactory.COL_SURFACE,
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

		var desc_l: Label = UiWidgets.make_label(String(it["desc"]), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(desc_l)

		if is_signed:
			var lp: String = String(rec.get("last_product", ""))
			var lm_sold: int = int(rec.get("last_month_sold", 0))
			var lm_rev: int = int(rec.get("last_month_rev", 0))
			var sold_col: Color = ThemeFactory.COL_AMBER_HOVER if starve_m >= 2 else (ThemeFactory.COL_MUTED if lm_sold <= 0 else ThemeFactory.COL_PRIMARY)
			var rev_col: Color = ThemeFactory.COL_AMBER_HOVER if starve_m >= 2 else (ThemeFactory.COL_MUTED if lm_rev <= 0 else ThemeFactory.COL_GREEN_DARK)
			vb.add_child(UiWidgets.make_metric_triplet_bay([
				{"label": "上月提货", "value": "%d 套" % lm_sold, "color": sold_col},
				{"label": "上月回款", "value": ThemeFactory.fmt_compact_money(lm_rev), "color": rev_col},
				{"label": "累计分销%s" % (("·" + lp.left(4)) if not lp.is_empty() else ""), "value": "%d 套 (%s)" % [int(rec.get("total_sold", 0)), ThemeFactory.fmt_compact_money(int(rec.get("total_revenue", 0)))], "color": ThemeFactory.COL_TEXT},
			], true))
		else:
			vb.add_child(UiWidgets.make_metric_triplet_bay([
				{"label": "预计月提货", "value": "~%d 套/月" % int(it["est_monthly_units"]), "color": ThemeFactory.COL_PRIMARY if can_rec else ThemeFactory.COL_TEXT_SUB},
				{"label": "渠道签约费", "value": ThemeFactory.fmt_compact_money(int(it["sign_cost"])), "color": ThemeFactory.COL_AMBER_HOVER if can_rec else ThemeFactory.COL_TEXT_SUB},
				{"label": "渠道性质", "value": "不占门店客流", "color": ThemeFactory.COL_GREEN_DARK if can_rec else ThemeFactory.COL_MUTED},
			], true))

		var spacer: Control = Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(spacer)

		var act_h: HBoxContainer = HBoxContainer.new()
		act_h.add_theme_constant_override("separation", 8)
		vb.add_child(act_h)
		if is_signed:
			var did_cap1: String = did
			var b_term: Button = UiWidgets.make_confirm_action_button(
				"解除分销合作",
				"确认解约该渠道?",
				func() -> void: on_notify.call(MarketSim.terminate_distributor(state, did_cap1), "click"),
				"ghost_danger",
				2.8,
				28.0
			)
			act_h.add_child(b_term)
			var prog_txt: String = ""
			var prog_col: Color = ThemeFactory.COL_MUTED
			if starve_m >= 2:
				prog_txt = "已连续断货 %d 个月 · 请补足自研现货" % starve_m
				prog_col = ThemeFactory.COL_AMBER_HOVER
			else:
				var nxt_u: int = int(t_d.get("next_units", 0))
				var cur_u: int = int(t_d.get("sold", 0))
				if nxt_u > cur_u:
					var nxt_nm: String = "核心伙伴" if int(t_d.get("tier", 1)) == 1 else "战略总代"
					prog_txt = "距「%s」还差 %d 套" % [nxt_nm, nxt_u - cur_u]
				else:
					prog_txt = "已晋级最高「战略总代」· 提货量 +30%"
					prog_col = ThemeFactory.COL_GREEN_DARK
			var prog_l: Label = UiWidgets.make_label(prog_txt, ThemeFactory.FONT_META, prog_col, starve_m >= 2)
			prog_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			prog_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			prog_l.clip_text = true
			prog_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			act_h.add_child(prog_l)
		elif can_rec:
			var s_cost: int = int(it["sign_cost"])
			var b_rec: Button = Button.new()
			b_rec.text = "招募签约 (%s)" % ThemeFactory.fmt_compact_money(s_cost)
			b_rec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_rec.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
			ThemeFactory.style_role_button(b_rec, "positive", 6)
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
			b_lk.clip_text = true
			b_lk.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b_lk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_lk.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
			ThemeFactory.style_ghost_button(b_lk, ThemeFactory.COL_MUTED, 7)
			act_h.add_child(b_lk)
