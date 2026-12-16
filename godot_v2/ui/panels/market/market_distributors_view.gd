class_name MarketDistributorsView
extends RefCounted

# 卖场子视图：下游全国分销代理商招募与返利政策（Design System V2.8 零裸色值）


class DashedFrame extends PanelContainer:
	# 对照设计稿 #18「未签约招募卡」：金色圆角虚线外框（StyleBoxFlat 不支持虚线，故自绘）
	var dash_color: Color = ThemeFactory.COL_AMBER
	var dash_w: float = 2.0
	var corner_r: float = 11.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, Color(0, 0, 0, 0), 11, 0, 13, 11, 0))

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
				var step: float = minf(period - phase, seg_len - t)
				if phase < on_len:
					draw_line(a.lerp(b, t / seg_len), a.lerp(b, (t + step) / seg_len), dash_color, dash_w)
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

	if state.own_products.is_empty():
		var emp_o: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		body.add_child(emp_o)
		var ev_o: HBoxContainer = HBoxContainer.new()
		ev_o.add_theme_constant_override("separation", 10)
		emp_o.add_child(ev_o)
		var el_o: Label = UiWidgets.make_label("当前尚未上市自研产品：请先在研发中心立项推出首款自研新品，即可开启招募全国代理商！", ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER, true)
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

	var visible_dists: Array = []
	for raw_d_chk in avail:
		var dc: Dictionary = raw_d_chk as Dictionary
		if bool(dc.get("signed", false)) or bool(dc.get("can_recruit", false)):
			visible_dists.append(dc)

	if visible_dists.is_empty() and not state.own_products.is_empty():
		var emp_d: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(emp_d)
		var emp_d_l: Label = UiWidgets.make_label("当前暂无已达合作门槛的全国分销商，提升企业声望或自研产品竞争力后将陆续开放签约。", ThemeFactory.FONT_META, ThemeFactory.COL_MUTED)
		emp_d_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp_d.add_child(emp_d_l)

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	for raw_it in visible_dists:
		var it: Dictionary = raw_it as Dictionary
		var did: String = String(it["id"])
		var is_signed: bool = bool(it["signed"])
		var rec: Dictionary = it.get("record", {}) as Dictionary
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		if is_signed:
			var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(
				ThemeFactory.COL_GREEN,
				ThemeFactory.COL_SURFACE_SAGE,
				false, 11, 9
			)
			grid.add_child(card)
			card.add_child(vb)
		else:
			# 对照设计稿 #18：未签约「可招募」渠道卡改用金色圆角虚线外框
			var d_card: DashedFrame = DashedFrame.new()
			d_card.dash_color = ThemeFactory.COL_AMBER
			grid.add_child(d_card)
			d_card.add_child(vb)

		# 标题行：名称 + 右上角渠道编号（对照图3「#457388 / 华东长三角数网」）
		var title_row: HBoxContainer = HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 8)
		vb.add_child(title_row)
		var title_l: Label = UiWidgets.make_label(String(it["name"]), 16, ThemeFactory.COL_TEXT, true)
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_row.add_child(title_l)
		title_row.add_child(UiWidgets.make_label("#%s" % did.to_upper(), ThemeFactory.FONT_META, ThemeFactory.COL_MUTED, true))

		# 状态徽章行（对照图3：核心总代·正常履约 / ▲连续断货预警 / 可招募·条件）
		var tags: HFlowContainer = HFlowContainer.new()
		tags.add_theme_constant_override("h_separation", 5)
		tags.add_theme_constant_override("v_separation", 4)
		vb.add_child(tags)
		if is_signed:
			var starve_m: int = int(rec.get("starve_months", 0))
			if starve_m >= 2:
				tags.add_child(UiWidgets.make_badge("▲ 连续断货预警", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
			else:
				tags.add_child(UiWidgets.make_badge("正常履约", ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK))
		else:
			tags.add_child(UiWidgets.make_badge(
				"可招募" if bool(it["can_recruit"]) else "条件未达",
				ThemeFactory.COL_AMBER_SOFT if bool(it["can_recruit"]) else ThemeFactory.COL_SURFACE_ALT,
				ThemeFactory.COL_AMBER_HOVER if bool(it["can_recruit"]) else ThemeFactory.COL_TEXT_SUB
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
			var t_d: Dictionary = MarketSim.distributor_tier_info(rec)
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
			vb.add_child(UiWidgets.make_metric_triplet_bay([
				{"label": "上月提货", "value": "%d 套" % int(rec.get("last_month_sold", 0)), "color": ThemeFactory.COL_PRIMARY},
				{"label": "上月回款", "value": ThemeFactory.fmt_compact_money(int(rec.get("last_month_rev", 0))), "color": ThemeFactory.COL_GREEN_DARK},
				{"label": "累计分销%s" % (("·" + lp.left(4)) if not lp.is_empty() else ""), "value": "%d 套 (%s)" % [int(rec.get("total_sold", 0)), ThemeFactory.fmt_compact_money(int(rec.get("total_revenue", 0)))], "color": ThemeFactory.COL_TEXT},
			], true))
		else:
			vb.add_child(UiWidgets.make_metric_triplet_bay([
				{"label": "预计月提货", "value": "~%d 套/月" % int(it["est_monthly_units"]), "color": ThemeFactory.COL_PRIMARY},
				{"label": "渠道签约费", "value": ThemeFactory.fmt_compact_money(int(it["sign_cost"])), "color": ThemeFactory.COL_AMBER_HOVER},
				{"label": "渠道性质", "value": "不占门店客流", "color": ThemeFactory.COL_GREEN_DARK},
			], true))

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
		elif bool(it["can_recruit"]):
			var s_cost: int = int(it["sign_cost"])
			var b_rec: Button = Button.new()
			b_rec.text = "招募签约 (%s)" % ThemeFactory.fmt_compact_money(s_cost)
			b_rec.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30.0))
			ThemeFactory.style_role_button(b_rec, "positive", 6)
			UiWidgets.attach_button_juice(b_rec)
			UiWidgets.apply_affordability(b_rec, state.cash, s_cost)
			var did_cap2: String = did
			b_rec.pressed.connect(func() -> void: on_notify.call(MarketSim.recruit_distributor(state, data, did_cap2), "unlock"))
			act_h.add_child(b_rec)
		else:
			var b_lk: Button = Button.new()
			b_lk.text = String(it.get("lock_reason", "未满足条件"))
			b_lk.disabled = true
			b_lk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_lk.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28.0))
			ThemeFactory.style_ghost_button(b_lk, ThemeFactory.COL_MUTED, 7)
			act_h.add_child(b_lk)
