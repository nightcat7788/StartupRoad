class_name EstatePanel
extends RefCounted

# 中关村商业地产与储备空地总览面板（从 GamePanels 模块化抽离，Design System V2.8 零裸色值）


static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	active_tab: int,
	on_tab: Callable,
	on_notify: Callable,
	on_map_landmark: Callable
) -> void:
	var open_lms: Array = []
	var future_lms: Array = []
	var open_vacant_avail: Array = []
	var own_lms: Array = []
	var built_lms: Array = []
	for lm in data.landmarks:
		if EstateSim.is_landmark_open(lm, state.year):
			open_lms.append(lm)
			var lm_id_c: int = int(lm["id"])
			var own_c: Dictionary = EstateSim.get_site_by_landmark(state, lm_id_c)
			var is_vac_c: bool = EstateSim.is_vacant_plot(lm)
			if not own_c.is_empty():
				own_lms.append(lm)
			if is_vac_c and (own_c.is_empty() or String(own_c.get("mode", "")) == "land_only"):
				open_vacant_avail.append(lm)
			elif not is_vac_c:
				built_lms.append(lm)
		else:
			future_lms.append(lm)

	var kpi_row: HBoxContainer = HBoxContainer.new()
	kpi_row.add_theme_constant_override("separation", 12)
	body.add_child(kpi_row)
	kpi_row.add_child(UiWidgets.make_kpi_tile("待拍 / 待建空地", "%d 块" % open_vacant_avail.size(), ThemeFactory.COL_AMBER_HOVER))
	kpi_row.add_child(UiWidgets.make_kpi_tile("已入驻 / 已开放", "%d / %d 处" % [state.owned_sites.size(), open_lms.size()], ThemeFactory.COL_PRIMARY))
	kpi_row.add_child(UiWidgets.make_kpi_tile("总办公工位", "%d / %d 人" % [state.staff.size(), EstateSim.total_staff_capacity(state)], ThemeFactory.COL_TEXT))
	kpi_row.add_child(UiWidgets.make_kpi_tile("月租支出 / 余层收租", "%s / +%s" % [ThemeFactory.fmt_compact_money(EstateSim.total_monthly_rent(state)), ThemeFactory.fmt_compact_money(EstateSim.total_owned_rental_income(state, data))], ThemeFactory.COL_GREEN_DARK))

	var tab_items: Array = [
		{"id": 0, "label": "全部开放 (%d)" % open_lms.size(), "icon": "estate"},
		{"id": 1, "label": "待拍/待建空地 (%d)" % open_vacant_avail.size(), "icon": "estate", "accent": ThemeFactory.COL_GOLD},
		{"id": 2, "label": "我方资产 (%d)" % own_lms.size(), "icon": "company"},
		{"id": 3, "label": "成熟写字楼 (%d)" % built_lms.size(), "icon": "estate"},
	]
	body.add_child(UiWidgets.make_segmented_tab_bar(tab_items, active_tab, func(sel_id: Variant) -> void:
		on_tab.call(int(sel_id))
	, ThemeFactory.COL_PRIMARY))

	var display_lms: Array = open_lms
	if active_tab == 1:
		display_lms = open_vacant_avail
	elif active_tab == 2:
		display_lms = own_lms
	elif active_tab == 3:
		display_lms = built_lms

	if display_lms.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		body.add_child(empty_c)
		empty_c.add_child(UiWidgets.make_label("当前分类暂无地块，随着年代推进将陆续挂牌更多中关村与三大新区储备空地与写字楼（全图共 %d 处地标 · %d 块储备空地）。" % [data.landmarks.size(), 16], ThemeFactory.FONT_META, ThemeFactory.COL_MUTED))
		# 空分类只出空态卡：再建一个空 GridContainer 会在空态下方留出无意义的空网格。
		return

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var grid: GridContainer = GridContainer.new()
	grid.columns = ThemeFactory.responsive_grid_columns(vp_w, 2, 430.0)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	for lm in display_lms:
		var lm_id: int = int(lm["id"])
		var owned: Dictionary = EstateSim.get_site_by_landmark(state, lm_id)
		var is_in: bool = not owned.is_empty()
		var is_vac2: bool = EstateSim.is_vacant_plot(lm)
		var is_land_only: bool = is_in and String(owned.get("mode", "")) == "land_only"
		var is_con2: bool = is_in and String(owned.get("mode", "")) == "constructing"
		var card_acc: Color = (ThemeFactory.COL_GOLD if is_con2 else ThemeFactory.COL_GREEN) if is_in else (ThemeFactory.COL_GOLD if is_vac2 else ThemeFactory.COL_PRIMARY)
		var card_bg: Color = (ThemeFactory.COL_SURFACE_WARNING if is_con2 else ThemeFactory.COL_SURFACE_SAGE) if is_in else (ThemeFactory.COL_SURFACE_WARNING if is_vac2 else ThemeFactory.COL_SURFACE_WARM)
		var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(card_acc, card_bg, false, 12, 10)
		grid.add_child(card)

		var row_wrap: HBoxContainer = HBoxContainer.new()
		row_wrap.add_theme_constant_override("separation", 12)
		card.add_child(row_wrap)

		var b_thumb: PanelContainer = PanelContainer.new()
		# 对照设计稿 #19：地产卡片用大幅等距建筑插画做主视觉（原先 72×72 缩略图读成小图标）
		b_thumb.custom_minimum_size = Vector2(108, 96)
		b_thumb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		b_thumb.add_theme_stylebox_override("panel", ThemeFactory.make_box(
			ThemeFactory.COL_SURFACE_SAGE if is_vac2 else ThemeFactory.COL_SURFACE_AGENCY,
			ThemeFactory.COL_BORDER_LIGHT, 10, 1, 4, 4
		))
		var b_tex: Texture2D = ThemeFactory.get_building_tex_for_landmark(lm, String(owned.get("role", "")) if (is_in and not is_land_only) else "")
		if b_tex != null:
			var b_tr: TextureRect = TextureRect.new()
			b_tr.texture = b_tex
			b_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			b_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			b_tr.custom_minimum_size = Vector2(100, 88)
			if is_vac2 and (not is_in or is_land_only):
				b_tr.modulate = Color(1.0, 1.0, 1.0, 0.76)
			b_thumb.add_child(b_tr)
		row_wrap.add_child(b_thumb)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		row_wrap.add_child(vb)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		vb.add_child(top)
		var nl: Label = UiWidgets.make_label(String(lm["name"]), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(nl)
		var isl_tag: String = "五道口岛" if lm_id in [22, 23, 26, 27, 28] else ("上地岛" if lm_id in [24, 29, 30, 31, 32, 35] else ("永丰岛" if lm_id in [25, 33, 34] else "主岛"))
		top.add_child(UiWidgets.make_badge(isl_tag, ThemeFactory.COL_SURFACE_AGENCY if lm_id >= 22 else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_AGENCY_DARK if lm_id >= 22 else ThemeFactory.COL_TEXT_SUB))
		# 对照设计稿 #19：地产卡补「自建用途」芯片（数据源 owned_sites 的 role / target_role，标签取 EstateSim.ROLE_LABELS）
		if is_in:
			var usage_key: String = String(owned.get("role", ""))
			if usage_key == "land":
				var tgt_role: String = String(owned.get("target_role", ""))
				usage_key = tgt_role if not tgt_role.is_empty() else "land"
			if EstateSim.ROLE_LABELS.has(usage_key):
				var u_cols: Array = _usage_chip_colors(usage_key)
				var u_bg: Color = u_cols[0]
				var u_fg: Color = u_cols[1]
				top.add_child(UiWidgets.make_badge(String(EstateSim.ROLE_LABELS[usage_key]), u_bg, u_fg))
		var rv_ov: Dictionary = RivalAiSim.get_rival_site(state, lm_id)
		if is_con2:
			top.add_child(UiWidgets.make_badge("在建 · 剩%d月" % int(owned.get("build_months_left", 1)), ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
		elif is_land_only:
			top.add_child(UiWidgets.make_badge("我方囤地 · 待建", ThemeFactory.COL_AMBER_HOVER, Color.WHITE))
		elif is_in:
			var in_tag: String = "自建产权" if is_vac2 else ("同楼合租" if not rv_ov.is_empty() else "已入驻")
			top.add_child(UiWidgets.make_badge("Lv.%d · %s" % [int(owned["level"]), in_tag], ThemeFactory.COL_GREEN, Color.WHITE))
		elif is_vac2:
			top.add_child(UiWidgets.make_badge("待拍空地 · %s" % String(lm.get("zone_label", "储备地")), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
		else:
			var rent_tag: String = "同楼可租 · %d层" % int(lm["floors"]) if not rv_ov.is_empty() else "空置可租 · %d层" % int(lm["floors"])
			top.add_child(UiWidgets.make_badge(rent_tag, ThemeFactory.COL_AMBER_SOFT if not rv_ov.is_empty() else ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_AMBER_HOVER if not rv_ov.is_empty() else ThemeFactory.COL_PRIMARY))

		var cur_r2: int = EstateSim.current_rent(lm, state.year)
		var cur_b2: int = EstateSim.effective_buy_price(lm, state.year, state.month)
		if is_con2:
			var tot_c2: int = maxi(1, int(owned.get("build_months_total", 9)))
			var rem_c2: int = int(owned.get("build_months_left", 1))
			var done_c2: int = maxi(0, tot_c2 - rem_c2)
			var pct_c2: int = clampi(int(round(float(done_c2) * 100.0 / float(tot_c2))), 5, 99)
			var tgt_c2: String = String(EstateSim.ROLE_LABELS.get(String(owned.get("target_role", "hq")), "大厦"))
			var con_pb: ProgressBar = ProgressBar.new()
			con_pb.max_value = 100.0
			con_pb.value = float(pct_c2)
			con_pb.show_percentage = false
			con_pb.custom_minimum_size = Vector2(0, 7)
			con_pb.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 3, 1, 0, 0))
			con_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY, Color(0, 0, 0, 0), 3, 0, 0, 0))
			vb.add_child(con_pb)
			vb.add_child(UiWidgets.make_metric_triplet_bay([
				{"label": "建设业态", "value": tgt_c2, "color": ThemeFactory.COL_PRIMARY},
				{"label": "施工进度", "value": "%d%% (%d/%d月)" % [pct_c2, done_c2, tot_c2], "color": ThemeFactory.COL_AMBER_HOVER},
				{"label": "竣工倒计时", "value": "剩 %d 个月" % rem_c2, "color": ThemeFactory.COL_TEXT},
			], true))
		elif is_vac2 and (not is_in or is_land_only):
			var cur_bc2: int = EstateSim.current_build_cost(lm, state.year)
			vb.add_child(UiWidgets.make_metric_triplet_bay([
				{"label": "规划层高", "value": "最高 %d 层" % int(lm["floors"]), "color": ThemeFactory.COL_TEXT},
				{"label": "拍地出让金", "value": ThemeFactory.fmt_compact_money(cur_b2), "color": ThemeFactory.COL_AMBER_HOVER},
				{"label": "拍地+建安总投", "value": ThemeFactory.fmt_compact_money(cur_b2 + cur_bc2), "color": ThemeFactory.COL_PRIMARY},
			], true))
		elif is_in and String(owned.get("mode", "")) == "owned":
			var r_bd2: Dictionary = EstateSim.site_monthly_rental_breakdown(state, data, owned)
			var tn_cnt2: int = (owned.get("tenants", []) as Array).size()
			var max_ts2: int = EstateSim.max_tenant_slots(lm)
			vb.add_child(UiWidgets.make_metric_triplet_bay([
				{"label": "自有产权", "value": "%d层 · %d工位" % [int(lm["floors"]), int(owned.get("staff_capacity", lm["staff_capacity"]))], "color": ThemeFactory.COL_TEXT},
				{"label": "NPC租客入驻", "value": "%d / %d 户" % [tn_cnt2, max_ts2], "color": ThemeFactory.COL_PRIMARY},
				{"label": "月净收租", "value": "+%s/月" % ThemeFactory.fmt_compact_money(int(r_bd2["total"])), "color": ThemeFactory.COL_GREEN_DARK},
			], true))
		else:
			var disp_seats: int = int(owned.get("staff_capacity", lm["staff_capacity"])) if is_in else int(lm["staff_capacity"])
			# 已入驻的租赁据点显示合同月租（owned.monthly_rent = 月度租金实际扣款，租约每 5 年才向市价靠拢一次）；
			# 未入驻的地标才显示当年市场承租价（新签租约的报价）
			var is_my_lease: bool = is_in and String(owned.get("mode", "")) == "rent"
			var rent_show: int = int(owned.get("monthly_rent", cur_r2)) if is_my_lease else cur_r2
			vb.add_child(UiWidgets.make_metric_triplet_bay([
				{"label": "标准工位", "value": "%d 人" % disp_seats, "color": ThemeFactory.COL_TEXT},
				{"label": "我方合同月租" if is_my_lease else "%d年承租价" % state.year, "value": "%s/月" % ThemeFactory.fmt_compact_money(rent_show), "color": ThemeFactory.COL_PRIMARY},
				{"label": "整栋买断价", "value": ThemeFactory.fmt_compact_money(cur_b2), "color": ThemeFactory.COL_AMBER_HOVER},
			], true))

		# 对照设计稿 #19：我方资产卡补「满租率」槽
		# 口径（真实字段）：自持产权大楼已入驻 NPC 租客席位 ÷ 可租席位 EstateSim.max_tenant_slots(地标)
		# 租用 / 在建 / 囤地物业没有对外招租席位，故不给数字，按实情标注
		if is_in and not is_con2:
			var occ_val: String = "—"
			var occ_sub: String = ""
			var occ_col: Color = ThemeFactory.COL_TEXT_SUB
			var own_mode_s: String = String(owned.get("mode", ""))
			if own_mode_s == "owned":
				var slot_n: int = maxi(1, EstateSim.max_tenant_slots(lm))
				var tenant_n: int = (owned.get("tenants", []) as Array).size()
				occ_val = "%d%%" % int(round(float(tenant_n) * 100.0 / float(slot_n)))
				occ_sub = "租客席位 %d/%d" % [tenant_n, slot_n]
				occ_col = ThemeFactory.COL_GREEN_DARK if tenant_n >= slot_n else ThemeFactory.COL_AMBER_HOVER
			elif is_land_only:
				occ_sub = "囤地待建 · 尚无楼层可租"
			else:
				occ_sub = "我方租用 · 无对外招租席位"
			# 对照设计稿 #19 第三格「客流指数」：真实口径 = 商业卖场片区单座带来的门店客流需求加成
			# （EstateSim.DISTRICT_META 的 base_perk / hot_perk：常态 +10%/座、1984–1997 红利期 +16%/座，
			#  公司内合计上限 +24%）；非卖场业态没有客流模型，按实情给「—」并注明该片区真实红利。
			var traf_val: String = "—"
			var traf_sub: String = ""
			var traf_col: Color = ThemeFactory.COL_TEXT_SUB
			var lm_zone_e: String = String(lm.get("zone_type", "mixed"))
			var d_info_e: Dictionary = EstateSim.landmark_district_info(lm, state.year)
			if lm_zone_e == "mall":
				var hot_e: bool = bool(d_info_e.get("is_hotspot", false))
				var perk_e: String = String(EstateSim.DISTRICT_META["mall"]["hot_perk"] if hot_e else EstateSim.DISTRICT_META["mall"]["base_perk"])
				var pct_e: int = _extract_pct(perk_e)
				traf_val = "×%.2f" % (1.0 + float(pct_e) / 100.0)
				traf_sub = ("%s · 红利期" if hot_e else "%s · 常态") % String(d_info_e.get("district_name", "商业卖场金三角"))
				traf_col = ThemeFactory.COL_AMBER_HOVER if hot_e else ThemeFactory.COL_PRIMARY
			else:
				traf_sub = "该片区红利：" + String(d_info_e.get("base_perk", ""))
			vb.add_child(UiWidgets.make_metric_triplet_bay([
				{"label": "满租率", "value": occ_val, "sub": occ_sub, "color": occ_col,
					"tooltip": "已入驻商户租客席位 ÷ 整栋可对外招租席位；在租、在建与待开发储备地暂不对外招租"},
				{"label": "客流指数", "value": traf_val, "sub": traf_sub, "color": traf_col,
					"tooltip": "商业卖场片区单座门店的零售需求加成（常态 +10%/座，1984–1997 黄金红利期 +16%/座，全公司合计上限 +24%）"},
			], true))

		var act: HFlowContainer = HFlowContainer.new()
		act.add_theme_constant_override("h_separation", 6)
		act.add_theme_constant_override("v_separation", 6)
		vb.add_child(act)
		var btn: Button = Button.new()
		btn.text = "查看进度 / 赶工" if is_con2 else ("开工建楼" if is_land_only else ("管理 / 招租NPC" if (is_in and String(owned.get("mode", "")) == "owned") else ("管理 / 扩建" if is_in else ("定位 / 自建大楼" if is_vac2 else "查看入驻方案"))))
		if is_con2 or is_vac2:
			ThemeFactory.style_role_button(btn, "gold", 7)
		elif is_in:
			ThemeFactory.style_role_button(btn, "positive", 7)
		else:
			ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_PRIMARY, 7)
		UiWidgets.attach_button_juice(btn)
		btn.pressed.connect(func() -> void: on_map_landmark.call(lm_id, ""))
		act.add_child(btn)

		if is_vac2 and not is_in:
			var b_buy_vac: Button = Button.new()
			b_buy_vac.text = "直接拍地囤地 (%s)" % ThemeFactory.fmt_compact_money(cur_b2)
			ThemeFactory.style_role_button(b_buy_vac, "gold", 7)
			UiWidgets.attach_button_juice(b_buy_vac)
			UiWidgets.apply_affordability(b_buy_vac, state.cash, cur_b2)
			b_buy_vac.pressed.connect(func() -> void: on_notify.call(EstateSim.buy_vacant_land(state, data, lm_id), "cash"))
			act.add_child(b_buy_vac)

		if is_in and not is_land_only and not is_con2:
			var r_ov: String = String(owned.get("role", ""))
			var ov_lv: int = int(owned.get("level", 1))
			if ov_lv < 5:
				var ov_cost: int = EstateSim.current_upgrade_cost(state, ov_lv, lm, r_ov)
				var ov_gain: String = "+2柜位" if r_ov == "store" else ("+1柜位" if r_ov == "hq" else ("+12%研发" if r_ov == "lab" else ("+%d产能" % EstateSim.site_factory_capacity(state, 260))))
				var b_up_ov: Button = Button.new()
				b_up_ov.text = "扩建 Lv.%d→%d (%s · %s)" % [ov_lv, ov_lv + 1, ov_gain, ThemeFactory.fmt_compact_money(ov_cost)]
				ThemeFactory.style_role_button(b_up_ov, "gold", 7)
				UiWidgets.attach_button_juice(b_up_ov)
				UiWidgets.apply_affordability(b_up_ov, state.cash, ov_cost)
				b_up_ov.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_site(state, lm_id, data), "unlock"))
				act.add_child(b_up_ov)
			if r_ov == "store" or r_ov == "hq":
				var cur_mgr: Dictionary = EstateSim.get_site_manager(state, owned)
				if cur_mgr.is_empty():
					var best_m2: Dictionary = TalentSim.best_store_manager(state)
					if not best_m2.is_empty():
						var b_am: Button = Button.new()
						b_am.text = "委任店长：%s" % String(best_m2.get("name", ""))
						ThemeFactory.style_ghost_button(b_am, ThemeFactory.COL_GOLD_DARK, 7)
						UiWidgets.attach_button_juice(b_am)
						var bm_id: int = int(best_m2.get("id", -1))
						b_am.pressed.connect(func() -> void: on_notify.call(EstateSim.assign_site_manager(state, lm_id, bm_id), "click"))
						act.add_child(b_am)
				else:
					act.add_child(UiWidgets.make_badge("店长:%s" % String(cur_mgr.get("name", "")), ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK))

		# 对照设计稿 #19 行动按键组：扩建 / 业态改造 / 挂牌出售 / 转买断产权 / 租赁详情 / 巡视工地
		# （扩建沿用既有按钮；此处只补齐设计稿中缺失的键，每个键都接真实 EstateSim API）
		var own_mode_e: String = String(owned.get("mode", "")) if is_in else ""
		if is_con2:
			var b_visit_e: Button = Button.new()
			b_visit_e.text = "巡视工地"
			b_visit_e.tooltip_text = "查看施工进度、封顶倒计时与追加赶工选项"
			ThemeFactory.style_ghost_button(b_visit_e, ThemeFactory.COL_AMBER_HOVER, 7)
			UiWidgets.attach_button_juice(b_visit_e)
			b_visit_e.pressed.connect(func() -> void: on_map_landmark.call(lm_id, "巡视工地：施工进度、封顶倒计时与追加赶工见楼宇详情抽屉。"))
			act.add_child(b_visit_e)
		elif own_mode_e == "owned":
			var rep_cost_e: int = EstateSim.estimate_repurpose_cost(state)
			for alt_role_e in EstateSim.allowed_roles_for_landmark(lm):
				var alt_key_e: String = String(alt_role_e)
				if alt_key_e == String(owned.get("role", "")):
					continue
				var b_rep_e: Button = Button.new()
				b_rep_e.text = "业态改造·%s (%s)" % [String(EstateSim.ROLE_LABELS.get(alt_key_e, alt_key_e)), ThemeFactory.fmt_compact_money(rep_cost_e)]
				b_rep_e.tooltip_text = "把该物业改造成【%s】（改造费 %s，产能与功能即时生效）" % [String(EstateSim.ROLE_LABELS.get(alt_key_e, alt_key_e)), ThemeFactory.fmt_money(rep_cost_e)]
				ThemeFactory.style_ghost_button(b_rep_e, ThemeFactory.COL_PRIMARY, 7)
				UiWidgets.attach_button_juice(b_rep_e)
				UiWidgets.apply_affordability(b_rep_e, state.cash, rep_cost_e)
				var rk_e: String = alt_key_e
				b_rep_e.pressed.connect(func() -> void: on_notify.call(EstateSim.repurpose_owned_site(state, data, lm_id, rk_e), "unlock"))
				act.add_child(b_rep_e)
			var can_sell_e: bool = state.owned_sites.size() > 1 and not (String(owned.get("role", "")) == "hq" and EstateSim.sites_by_role(state, "hq").size() <= 1)
			if can_sell_e:
				var sale_est_e: int = EstateSim.estimate_sale_price(lm, own_mode_e, state.year, state.month)
				var b_sell_e: Button = UiWidgets.make_confirm_action_button(
					"挂牌出售 (%s)" % ThemeFactory.fmt_compact_money(sale_est_e),
					"确认挂牌出售该据点？不可撤销",
					func() -> void: on_notify.call(EstateSim.sell_owned_site(state, data, lm_id), "cash"),
					"ghost_danger", 3.0, 32.0)
				act.add_child(b_sell_e)
		elif own_mode_e == "rent":
			var b_buyout_e: Button = Button.new()
			b_buyout_e.text = "转买断产权 (%s)" % ThemeFactory.fmt_compact_money(cur_b2)
			b_buyout_e.tooltip_text = "买断该大楼整栋产权：永久免缴自用月租，友商同时被清空"
			ThemeFactory.style_role_button(b_buyout_e, "gold", 7)
			UiWidgets.attach_button_juice(b_buyout_e)
			UiWidgets.apply_affordability(b_buyout_e, state.cash, cur_b2)
			var role_e: String = String(owned.get("role", "hq"))
			b_buyout_e.pressed.connect(func() -> void: on_notify.call(EstateSim.buy_landmark(state, data, lm_id, role_e), "fanfare"))
			act.add_child(b_buyout_e)
			var b_lease_e: Button = Button.new()
			b_lease_e.text = "租赁详情"
			b_lease_e.tooltip_text = "查看月租、租约剩余与押金退还规则"
			ThemeFactory.style_ghost_button(b_lease_e, ThemeFactory.COL_AGENCY, 7)
			UiWidgets.attach_button_juice(b_lease_e)
			b_lease_e.pressed.connect(func() -> void: on_map_landmark.call(lm_id, "租赁详情：月租、租约与押金退还规则见楼宇详情抽屉。"))
			act.add_child(b_lease_e)


# 「自建用途」芯片配色：全部取自 ThemeFactory 语义色令牌（零裸色值）
static func _usage_chip_colors(role_key: String) -> Array:
	match role_key:
		"hq":
			return [ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY]
		"store":
			return [ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK]
		"lab":
			return [ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE]
		"factory":
			return [ThemeFactory.COL_SURFACE_SAGE, ThemeFactory.COL_GREEN_DARK]
		"land":
			return [ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB]
	return [ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB]


# 从 EstateSim.DISTRICT_META 的红利文案中解析真实百分比（取第一个 "+N%"）
# 例："门店客流需求 +10%/座（上限 +24%）" → 10；"红利期单座升至 +16%" → 16
static func _extract_pct(perk_text: String) -> int:
	var plus_i: int = perk_text.find("+")
	if plus_i < 0:
		return 0
	var num_s: String = ""
	for i in range(plus_i + 1, perk_text.length()):
		var ch_s: String = perk_text[i]
		if ch_s == "%" or not ch_s.is_valid_int():
			break
		num_s += ch_s
	return int(num_s) if not num_s.is_empty() else 0


static func resolve_map_target_for_role(state: GameState, data: DataLoader, role: String, lease_only: bool = false) -> Dictionary:
	if data == null or state == null:
		return {"landmark_id": -1, "hint": ""}
	var role_lbl: String = String(EstateSim.ROLE_LABELS.get(role, "地标据点"))
	var pick_lease: Dictionary = {}
	var pick_co_lease: Dictionary = {}
	var pick_upgrade: Dictionary = {}
	var pick_vacant: Dictionary = {}
	var pick_any: Dictionary = {}
	for lm in data.landmarks:
		if not EstateSim.is_landmark_open(lm, state.year):
			continue
		var allowed: Array = EstateSim.allowed_roles_for_landmark(lm)
		if not allowed.has(role):
			continue
		var lid: int = int(lm["id"])
		var site: Dictionary = EstateSim.get_site_by_landmark(state, lid)
		var is_vac: bool = EstateSim.is_vacant_plot(lm)
		var rv_occ: bool = not RivalAiSim.get_rival_site(state, lid).is_empty()
		if site.is_empty() and not is_vac and not rv_occ:
			if pick_lease.is_empty():
				pick_lease = lm
		elif site.is_empty() and not is_vac and rv_occ:
			if pick_co_lease.is_empty():
				pick_co_lease = lm
		elif not site.is_empty() and String(site.get("role", "")) == role and not EstateSim.is_site_inactive(String(site.get("mode", ""))) and int(site.get("level", 1)) < 5:
			if pick_upgrade.is_empty():
				pick_upgrade = lm
		elif is_vac and (site.is_empty() or String(site.get("mode", "")) == "land_only"):
			if pick_vacant.is_empty():
				pick_vacant = lm
		elif pick_any.is_empty():
			pick_any = lm
	if pick_lease.is_empty() and not pick_co_lease.is_empty():
		pick_lease = pick_co_lease
	if not pick_lease.is_empty():
		return {"landmark_id": int(pick_lease["id"]), "hint": "已定位可租入开设【%s】的地标：%s（亦可在左侧地图点选其他地标）" % [role_lbl, String(pick_lease["name"])]}
	if lease_only:
		return {"landmark_id": -1, "hint": "已切回中关村大地图，可点选任意写字楼或空地开设【%s】。" % role_lbl}
	if not pick_upgrade.is_empty():
		return {"landmark_id": int(pick_upgrade["id"]), "hint": "已定位自有【%s】%s，可直接点击扩建升级！" % [role_lbl, String(pick_upgrade["name"])]}
	if not pick_vacant.is_empty():
		return {"landmark_id": int(pick_vacant["id"]), "hint": "已定位可自建【%s】的储备空地：%s！" % [role_lbl, String(pick_vacant["name"])]}
	if not pick_any.is_empty():
		return {"landmark_id": int(pick_any["id"]), "hint": "已定位【%s】地标：%s（可在左侧地图查看全部地块）" % [role_lbl, String(pick_any["name"])]}
	return {"landmark_id": -1, "hint": "已切回中关村大地图，可点选任意写字楼或空地扩建【%s】。" % role_lbl}
