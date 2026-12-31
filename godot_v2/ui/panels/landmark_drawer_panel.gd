class_name LandmarkDrawerPanel
extends RefCounted

# 右侧滑出式写字楼/地标商业抽屉面板

static func render(
	drawer_body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	lm_id: int,
	build_rush_mode: bool,
	cbs: Dictionary
) -> void:
	var lm: Dictionary = data.landmarks_by_id.get(lm_id, {})
	if lm.is_empty():
		var empty_l: Label = UiWidgets.make_label("未找到该地标档案（可能已变更或无效编号）。", 13, ThemeFactory.COL_MUTED)
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		drawer_body.add_child(empty_l)
		var b_err_cls: Button = Button.new()
		b_err_cls.text = "关闭抽屉"
		ThemeFactory.style_ghost_button(b_err_cls, ThemeFactory.COL_PRIMARY, 8)
		if cbs.has("close"):
			b_err_cls.pressed.connect(cbs["close"])
		drawer_body.add_child(b_err_cls)
		return
	var on_close: Callable = cbs["close"]
	var on_open_panel: Callable = cbs["open_panel"]
	var on_notify: Callable = cbs["notify"]
	var on_set_rush: Callable = cbs["set_rush_mode"]
	var on_guide_pulse: Callable = cbs["guide_pulse"]
	var on_office_view: Callable = cbs["office_view"]

	var site: Dictionary = EstateSim.get_site_by_landmark(state, lm_id)
	var ztype: String = String(lm.get("zone_type", "mixed"))
	var zlabel: String = String(lm.get("zone_label", EstateSim.ZONE_LABELS.get(ztype, "综合商办写字楼")))

	# Opt1 地标详情抽屉顶栏（统一浅瓷白抬头，与全部弹窗一致）
	var hdr_bar: PanelContainer = PanelContainer.new()
	hdr_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 10, 1, 12, 7, 2))
	drawer_body.add_child(hdr_bar)
	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 10)
	hdr_bar.add_child(top_h)
	top_h.add_child(UiWidgets.make_inline_icon("factory" if ztype == "factory" else "estate", 30))
	var t_box: VBoxContainer = VBoxContainer.new()
	t_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_box.add_theme_constant_override("separation", 2)
	top_h.add_child(t_box)
	t_box.add_child(UiWidgets.make_label(String(lm["name"]), 18, ThemeFactory.COL_TEXT, true))
	var loc_txt: String = "%s · 街区坐标 (%d, %d)" % [zlabel, int(lm.get("col", 0)), int(lm.get("row", 0))]
	var is_sv_lm: bool = String(lm.get("city", "zgc")) == "sv"
	if is_sv_lm:
		var sv_z: Dictionary = MaquetteSvParams.SV_ZONE_PARAMS.get(String(lm.get("district", "sv_palo_alto")), {}) as Dictionary
		loc_txt = "硅谷 · %s · %s" % [String(sv_z.get("label", "湾区核心")), zlabel]
	t_box.add_child(UiWidgets.make_label(loc_txt, 12, ThemeFactory.COL_TEXT_SUB, true))
	var b_cls: Button = Button.new()
	b_cls.text = "✕"
	b_cls.tooltip_text = "关闭抽屉 (Esc)"
	b_cls.custom_minimum_size = Vector2(34, 34)
	b_cls.size_flags_horizontal = Control.SIZE_SHRINK_END
	b_cls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b_cls.add_theme_font_override("font", ThemeFactory.get_bold_font())
	b_cls.add_theme_font_size_override("font_size", 15)
	ThemeFactory.style_close_brass_button(b_cls)
	UiWidgets.attach_button_juice(b_cls)
	b_cls.pressed.connect(on_close)
	top_h.add_child(b_cls)

	var is_vac: bool = EstateSim.is_vacant_plot(lm)
	var is_constructing: bool = (not site.is_empty() and String(site.get("mode", "")) == "constructing")
	var built_r: String = String(site.get("role", "")) if (not site.is_empty() and String(site.get("mode", "")) == "owned") else ""
	var is_vac_unbuilt_p: bool = is_vac and built_r.is_empty()
	var btex: Texture2D = ThemeFactory.get_starter_office_art(lm_id, lm) if lm_id in [0, 1, 3, 4] else ThemeFactory.get_building_tex_for_landmark(lm, built_r)
	if btex != null:
		var fl_cnt: int = int(lm.get("floors", 8))
		var star_lbl: String = "★★★★★ 地标之王" if fl_cnt >= 22 else ("★★★★ 黄金地段" if (fl_cnt >= 14 or is_vac) else "★★★ 核心旺铺")
		var z_short: String = ("在建工程 · 剩%d月" % int(site.get("build_months_left", 1))) if is_constructing else ("储备空地 · 可自建" if is_vac_unbuilt_p else ("工业制造基地" if ztype == "factory" else ("科研软件园" if ztype == "rd_office" else ("商业卖场旺铺" if ztype == "mall" else "综合商办核心"))))
		# 精简建筑插画台高度（124 -> 112）为顶部引导细条与底部店长操作键留出充足首屏空间
		var stage_wrap: Control = Control.new()
		stage_wrap.custom_minimum_size = Vector2(0, 112)
		stage_wrap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		drawer_body.add_child(stage_wrap)
		var stage: UiWidgets.ArchitecturalPreviewStage = UiWidgets.ArchitecturalPreviewStage.new(btex, z_short, star_lbl, is_vac_unbuilt_p)
		stage.set_anchors_preset(Control.PRESET_FULL_RECT)
		stage.custom_minimum_size = Vector2(0, 112)
		stage_wrap.add_child(stage)

	var cur_r: int = EstateSim.current_rent(lm, state.year)
	var cur_b := EstateSim.property_quote(state, lm, site)
	var cur_bc: int = EstateSim.current_build_cost(lm, state.year)
	var cap_sc: float = EstateSim.era_capacity_scale(state.year)
	# 工厂产能走独立扩产曲线（同 EstateSim.total_factory_capacity），不能用卖场吞吐的 era_capacity_scale
	var fac_sc: float = EstateSim.era_factory_capacity_scale(state.year)
	var is_fac_zone: bool = ztype == "factory"
	var is_vac_unbuilt: bool = is_vac and (site.is_empty() or EstateSim.is_site_inactive(String(site.get("mode", ""))))
	if is_vac_unbuilt:
		var cap_lbl_v: String = ("%d台/月" % int(round(float(int(lm.get("factory_capacity", 760))) * fac_sc))) if is_fac_zone else (("%d台/月" % int(round(float(int(lm["store_capacity"])) * cap_sc))) if int(lm["store_capacity"]) > 0 else "专精科研")
		drawer_body.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "规划规模", "value": "%d层·%d人" % [int(lm["floors"]), int(lm["staff_capacity"])]},
			{"label": "工厂产能" if is_fac_zone else "卖场吞吐", "value": cap_lbl_v, "color": ThemeFactory.COL_PRIMARY},
			{"label": "%d土地拍价" % state.year if site.is_empty() else "自有地价估值", "value": ThemeFactory.fmt_compact_money(cur_b), "sub": "建安 " + ThemeFactory.fmt_compact_money(cur_bc), "color": ThemeFactory.COL_GOLD_DARK},
		], true))
	else:
		var eff_staff_c: int = int(site.get("staff_capacity", lm["staff_capacity"])) if not site.is_empty() else int(lm["staff_capacity"])
		var eff_store_cap: int = int(site.get("store_capacity", lm["store_capacity"])) if not site.is_empty() else int(lm["store_capacity"])
		var cap_lbl_b: String = ("%d台/月" % EstateSim.site_factory_capacity(state, int(site.get("factory_capacity", lm.get("factory_capacity", 480))))) if is_fac_zone else (("%d台/月" % int(round(float(eff_store_cap) * cap_sc))) if eff_store_cap > 0 else "纯科研楼")
		var is_owned_now: bool = (not site.is_empty() and String(site.get("mode", "")) == "owned")
		var owned_rent_inc: int = int(EstateSim.site_monthly_rental_breakdown(state, data, site)["total"]) if is_owned_now else EstateSim.owned_site_monthly_rental_income(lm, "owned", state.year)
		var mkt_val_s: String = ThemeFactory.fmt_compact_money(EstateSim.site_market_value(lm, "owned", state.year))
		drawer_body.add_child(UiWidgets.make_metric_triplet_bay([
			{"label": "建筑规模", "value": "%d层·%d人" % [int(lm["floors"]), eff_staff_c]},
			{"label": "工厂产能" if is_fac_zone else "卖场吞吐", "value": cap_lbl_b, "color": ThemeFactory.COL_PRIMARY},
			{"label": "物业月收租" if is_owned_now else "承租月租", "value": ("+%s" % ThemeFactory.fmt_compact_money(owned_rent_inc)) if is_owned_now else ThemeFactory.fmt_compact_money(cur_r), "sub": "估值 " + mkt_val_s, "color": ThemeFactory.COL_GREEN_DARK if is_owned_now else ThemeFactory.COL_TEXT},
		], true))

	var dinfo: Dictionary = EstateSim.landmark_district_info(lm, state.year)
	var is_hot_d: bool = bool(dinfo.get("is_hotspot", false))
	var dist_card: PanelContainer = PanelContainer.new()
	dist_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(
		ThemeFactory.COL_SURFACE_RAISED,
		ThemeFactory.COL_CARD_BORDER,
		9, 1, 10, 5
	))
	drawer_body.add_child(dist_card)
	var dv_d: VBoxContainer = VBoxContainer.new()
	dv_d.add_theme_constant_override("separation", 3)
	dist_card.add_child(dv_d)
	var dh_d: HBoxContainer = HBoxContainer.new()
	dh_d.add_theme_constant_override("separation", 6)
	dv_d.add_child(dh_d)
	dh_d.add_child(UiWidgets.make_badge(
		String(dinfo.get("badge", "核心片区")),
		ThemeFactory.COL_AMBER_SOFT if is_hot_d else ThemeFactory.COL_AGENCY,
		ThemeFactory.COL_GOLD_DARK if is_hot_d else Color.WHITE
	))
	var dist_perk: Label = UiWidgets.make_label(
		String(dinfo.get("hotspot_perk", "")) if is_hot_d else ("红利期 %s" % String(dinfo.get("hotspot_window", ""))),
		12, ThemeFactory.COL_TEXT if is_hot_d else ThemeFactory.COL_MUTED, is_hot_d
	)
	dist_perk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dist_perk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv_d.add_child(dist_perk)
	var dist_base: Label = UiWidgets.make_label("片区常驻：" + String(dinfo.get("base_perk", "")), 12, ThemeFactory.COL_TEXT_SUB)
	dist_base.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv_d.add_child(dist_base)
	var lm_flavor: String = String(lm.get("flavor", "")).strip_edges()
	if not lm_flavor.is_empty():
		var flav_l: Label = UiWidgets.make_label(lm_flavor, 12, ThemeFactory.COL_MUTED)
		flav_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv_d.add_child(flav_l)

	var roi_strip: PanelContainer = PanelContainer.new()
	roi_strip.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_CARD_BORDER, 9, 1, 10, 5))
	drawer_body.add_child(roi_strip)
	var roi_txt: String = ""
	var est_full: Dictionary = EstateSim.estimated_full_rental_income(lm, state.year, maxi(2, int(site.get("level", 2))), state.month)
	var est_rent_inc: int = int(est_full["base_rent"])
	var est_full_tot: int = int(est_full["full_total"])
	var est_yield_p: float = float(est_full["annual_yield_pct"])
	var est_slots_n: int = int(est_full["max_slots"])
	var city_lbl_roi: String = "硅谷湾区" if is_sv_lm else "中关村核心"
	var rent_roi_str: String = (
		"余层月收租 %s" % ThemeFactory.fmt_compact_money(est_rent_inc)
		if is_sv_lm
		else "散租保底 %s/月 · 招满 %d 席 NPC 约 %s/月（年毛回报 %.1f%%）" % [
			ThemeFactory.fmt_compact_money(est_rent_inc), est_slots_n, ThemeFactory.fmt_compact_money(est_full_tot), est_yield_p
		]
	)
	if is_vac_unbuilt and not site.is_empty():
		roi_txt = "已持有地块，无需再次拍地。竣工后%s。" % rent_roi_str
	elif is_vac_unbuilt:
		var tot_dev: int = maxi(1, cur_b + cur_bc)
		var land_pct: int = int(round(float(cur_b) * 100.0 / float(tot_dev)))
		roi_txt = "投资测算：拍地+建安总计 %s（地价 %d%% / 建安 %d%%）· 囤地免租享%s地价升值，竣工后%s" % [
			ThemeFactory.fmt_compact_money(tot_dev), land_pct, 100 - land_pct, city_lbl_roi, rent_roi_str
		]
	else:
		roi_txt = "整栋产权收益：永久免缴自用月租 %s + %s · 享%s写字楼长期升值与授信抵押" % [
			ThemeFactory.fmt_compact_money(cur_r), rent_roi_str, city_lbl_roi
		]
	if site.get("mode") == "owned":
		roi_txt += "\n挂牌报价已扣除增值部分的 30% 交易税费。"
	var bid_hint := EstatePanel.purchase_hint(state, lm, site)
	if not bid_hint.is_empty():
		roi_txt += "\n" + bid_hint
	var roi_l: Label = UiWidgets.make_label(roi_txt, 12, ThemeFactory.COL_TEXT_SUB, true)
	roi_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roi_strip.add_child(roi_l)

	var rv_site: Dictionary = RivalAiSim.get_rival_site(state, lm_id)
	if EstateSim.is_landmark_open(lm, state.year) and not is_vac_unbuilt:
		_render_occupants_card(drawer_body, state, data, site, rv_site, on_open_panel)

	if not rv_site.is_empty():
		var occ_list: Array = RivalAiSim.rival_site_occupants(state, lm_id)
		var max_occ: int = EstateSim.max_tenant_slots(lm)
		var rv_names_d: Array[String] = []
		for occ_i in occ_list:
			rv_names_d.append(String((occ_i as Dictionary).get("rival_name", "友商")))
		var rv_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
		drawer_body.add_child(rv_card)
		var rvh: HBoxContainer = HBoxContainer.new()
		rvh.add_theme_constant_override("separation", 8)
		rv_card.add_child(rvh)
		var rvv: VBoxContainer = VBoxContainer.new()
		rvv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvv.add_theme_constant_override("separation", 2)
		rvh.add_child(rvv)
		var rv_hdr_s: String = ("劲敌驻扎 · %s" % String(rv_site.get("rival_name", "友商"))) if occ_list.size() <= 1 else ("多家友商合驻（%d/%d 席）" % [occ_list.size(), max_occ])
		rvv.add_child(UiWidgets.make_label(rv_hdr_s, 13, ThemeFactory.COL_RED_DARK, true))
		var rv_sub_s: String = ("自 %s 入驻 · 买断可清空对手（额外声望+3）" % String(rv_site.get("since_date", ""))) if occ_list.size() <= 1 else ("同栋：%s · 仍可同楼合租或买断清场（声望+3）" % "、".join(rv_names_d))
		var rvd: Label = UiWidgets.make_label(rv_sub_s, 12, ThemeFactory.COL_TEXT_SUB)
		rvd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rvv.add_child(rvd)
		var b_vis: Button = Button.new()
		b_vis.text = "拜访掌门"
		b_vis.custom_minimum_size = Vector2(78, 30)
		ThemeFactory.style_accent_button(b_vis, ThemeFactory.COL_RED_DARK, ThemeFactory.COL_RED, Color.WHITE, 8)
		var rvid_cap: int = int(rv_site.get("rival_id", -1))
		b_vis.pressed.connect(func() -> void: on_open_panel.call("rival_interact", rvid_cap))
		rvh.add_child(b_vis)

	if not EstateSim.is_landmark_open(lm, state.year):
		var c_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		drawer_body.add_child(c_card)
		var cv_u: VBoxContainer = VBoxContainer.new()
		cv_u.add_theme_constant_override("separation", 4)
		c_card.add_child(cv_u)
		cv_u.add_child(UiWidgets.make_label(("土地储备规划中 · 预计 %d 年挂牌拍卖" if is_vac else "规划建设中 · 预计 %d 年竣工招商") % int(lm.get("open_year", 1987)), 14, ThemeFactory.COL_AMBER_HOVER, true))
		var cd_u: Label = UiWidgets.make_label("%s随年代分批开发，该%s将在 %d 年正式开放，届时可抢先拍地或入驻。" % ["硅谷湾区" if is_sv_lm else "海淀中关村", "地块" if is_vac else "地标", int(lm.get("open_year", 1987))], 12, ThemeFactory.COL_TEXT_SUB)
		cd_u.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv_u.add_child(cd_u)
	elif is_constructing:
		var tot_bm: int = maxi(1, int(site.get("build_months_total", 9)))
		var rem_bm: int = clampi(int(site.get("build_months_left", 1)), 1, tot_bm)
		var done_bm: int = maxi(0, tot_bm - rem_bm)
		var tgt_r_lbl: String = String(EstateSim.ROLE_LABELS.get(String(site.get("target_role", "hq")), "自建大楼"))
		var is_rushed: bool = bool(site.get("build_rush", false))
		var con_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		drawer_body.add_child(con_card)
		var conv: VBoxContainer = VBoxContainer.new()
		conv.add_theme_constant_override("separation", 6)
		con_card.add_child(conv)
		conv.add_child(UiWidgets.make_label("正在火热施工 · 目标【%s】" % tgt_r_lbl, 14, ThemeFactory.COL_AMBER_HOVER, true))
		var con_pb: ProgressBar = ProgressBar.new()
		con_pb.min_value = 0.0
		con_pb.max_value = float(tot_bm)
		con_pb.value = float(done_bm)
		con_pb.show_percentage = false
		con_pb.custom_minimum_size = Vector2(0, 12)
		con_pb.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_WARNING_BORDER, ThemeFactory.COL_WARNING_BORDER, 5, 1, 0, 0))
		con_pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_AMBER_HOVER, Color(0, 0, 0, 0), 5, 0, 0, 0))
		conv.add_child(con_pb)
		var con_info: Label = UiWidgets.make_label(
			"工程进度：%d / %d 个月（还剩 %d 个月封顶竣工%s）· 竣工后立即投入运营并开放富余楼层招租 NPC！" % [
				done_bm, tot_bm, rem_bm, " · 已三班倒赶工" if is_rushed else ""
			], 12, ThemeFactory.COL_TEXT_SUB
		)
		con_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		conv.add_child(con_info)
		if not is_rushed and rem_bm >= 2:
			var rush_delta: int = maxi(10000, EstateSim.current_build_cost(lm, state.year, true) - EstateSim.current_build_cost(lm, state.year, false))
			var est_save_m: int = maxi(1, int(floor(float(rem_bm) * 0.35)))
			var b_rush_now: Button = UiWidgets.make_icon_button("赶工提速 · %s（省%d月）" % [ThemeFactory.fmt_compact_money(rush_delta), est_save_m], "estate")
			b_rush_now.custom_minimum_size = Vector2(0, 38)
			b_rush_now.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			b_rush_now.tooltip_text = "追加三班倒赶工提速（费用 %s）：预计提前 %d 个月竣工" % [ThemeFactory.fmt_money(rush_delta), est_save_m]
			ThemeFactory.style_role_button(b_rush_now, "gold")
			UiWidgets.apply_affordability(b_rush_now, state.cash, rush_delta)
			b_rush_now.pressed.connect(func() -> void: on_notify.call(EstateSim.rush_constructing_site(state, data, lm_id), "fanfare"))
			conv.add_child(b_rush_now)
	elif is_vac and (site.is_empty() or String(site.get("mode", "")) == "land_only"):
		var owns_land: bool = not site.is_empty()
		var allowed_v: Array = EstateSim.allowed_roles_for_landmark(lm)
		if owns_land:
			var l_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN, ThemeFactory.COL_GREEN_SOFT)
			drawer_body.add_child(l_card)
			var lv_o: VBoxContainer = VBoxContainer.new()
			l_card.add_child(lv_o)
			var lt1: Label = UiWidgets.make_label("已拍下该储备空地产权（免月租 · 逐年升值）", 14, ThemeFactory.COL_GREEN_DARK, true)
			lt1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lv_o.add_child(lt1)
			var lt2: Label = UiWidgets.make_label("当前地价估值 %s · 随时可支付造价 %s 开工自建大楼！" % [ThemeFactory.fmt_compact_money(cur_b), ThemeFactory.fmt_compact_money(cur_bc)], 12, ThemeFactory.COL_TEXT_SUB)
			lt2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lv_o.add_child(lt2)
		else:
			var b_land: Button = UiWidgets.make_icon_button("拍下空地囤地 · %s（声望+4）" % ThemeFactory.fmt_compact_money(cur_b), "estate")
			b_land.custom_minimum_size = Vector2(0, 42)
			b_land.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			b_land.tooltip_text = "先拍下储备空地产权囤地升值（%s · 声望 +4 · 永久免租，随时可开工自建）" % ThemeFactory.fmt_money(cur_b)
			ThemeFactory.style_accent_button(b_land, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			UiWidgets.apply_affordability(b_land, state.cash, cur_b)
			b_land.pressed.connect(func() -> void: on_notify.call(EstateSim.buy_vacant_land(state, data, lm_id), "cash"))
			drawer_body.add_child(b_land)

		var rush_row: HBoxContainer = HBoxContainer.new()
		rush_row.add_theme_constant_override("separation", 6)
		drawer_body.add_child(rush_row)
		var b_norm_m: Button = Button.new()
		b_norm_m.text = "常规工期 (6–9月)"
		b_norm_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_norm_m.custom_minimum_size = Vector2(0, 28)
		b_norm_m.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		if not build_rush_mode:
			ThemeFactory.style_accent_button(b_norm_m, ThemeFactory.COL_BRAND_NAVY, ThemeFactory.COL_BRAND_NAVY_HOVER, ThemeFactory.COL_BRAND_CREAM_TEXT, 7)
		else:
			ThemeFactory.style_ghost_button(b_norm_m, ThemeFactory.COL_MUTED, 7)
		b_norm_m.pressed.connect(func() -> void: on_set_rush.call(false))
		rush_row.add_child(b_norm_m)
		var b_rush_m: Button = Button.new()
		b_rush_m.text = "赶工 (+25%·4–6月)"
		b_rush_m.tooltip_text = "赶工提速：造价 +25%，工期缩至 4–6 个月"
		b_rush_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_rush_m.custom_minimum_size = Vector2(0, 28)
		b_rush_m.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		if build_rush_mode:
			ThemeFactory.style_accent_button(b_rush_m, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER, Color.WHITE, 7)
		else:
			ThemeFactory.style_ghost_button(b_rush_m, ThemeFactory.COL_AMBER_HOVER, 7)
		b_rush_m.pressed.connect(func() -> void: on_set_rush.call(true))
		rush_row.add_child(b_rush_m)

		var eff_bc: int = EstateSim.current_build_cost(lm, state.year, build_rush_mode)
		var cost_dev: int = eff_bc if owns_land else (cur_b + eff_bc)
		var act_prefix: String = ("赶工自建" if build_rush_mode else "开工自建") if owns_land else ("拍地赶工自建" if build_rush_mode else "拍地开工自建")
		var dev_hdr_l: Label = UiWidgets.make_label("%s符合规划的自有大楼（总计 %s · 竣工永久免租）：" % [act_prefix, ThemeFactory.fmt_compact_money(cost_dev)], 12, ThemeFactory.COL_TEXT, true)
		dev_hdr_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		drawer_body.add_child(dev_hdr_l)
		var dev_verb: String = ("赶工自建" if build_rush_mode else "自建") if owns_land else ("拍地赶工" if build_rush_mode else "拍地自建")
		for r_opt in allowed_v:
			var r_key: String = String(r_opt)
			var r_lbl: String = String(EstateSim.ROLE_LABELS.get(r_key, "旗舰大楼"))
			var r_short: String = "卖场" if r_key == "store" else ("研发楼" if r_key == "lab" else ("工厂" if r_key == "factory" else "商办楼"))
			var r_mo: int = EstateSim.construction_months_for(r_key, build_rush_mode)
			var r_icon: String = "market" if r_key == "store" else ("research" if r_key == "lab" else ("factory" if r_key == "factory" else "estate"))
			var r_col: Color = ThemeFactory.COL_GREEN_DARK if r_key == "store" else (ThemeFactory.COL_PRIMARY if r_key == "lab" else (ThemeFactory.COL_TEAL if r_key == "factory" else ThemeFactory.COL_AMBER_HOVER))
			var b_dev: Button = UiWidgets.make_icon_button("%s【%s】· %s（%d月）" % [dev_verb, r_short, ThemeFactory.fmt_compact_money(cost_dev), r_mo], r_icon)
			b_dev.custom_minimum_size = Vector2(0, 40)
			b_dev.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			b_dev.tooltip_text = "%s【%s】：总计 %s · 工期 %d 个月 · 竣工后永久免租并开放富余楼层招租" % [act_prefix, r_lbl, ThemeFactory.fmt_money(cost_dev), r_mo]
			ThemeFactory.style_accent_button(b_dev, r_col, r_col.lightened(0.1))
			UiWidgets.apply_affordability(b_dev, state.cash, cost_dev)
			var rush_cap: bool = build_rush_mode
			b_dev.pressed.connect(func() -> void: on_notify.call(EstateSim.develop_vacant_land(state, data, lm_id, r_key, rush_cap), "fanfare"))
			drawer_body.add_child(b_dev)
	elif site.is_empty():
		var allowed_r: Array = EstateSim.allowed_roles_for_landmark(lm)
		var is_rv_occ: bool = not rv_site.is_empty()
		var rv_co_nm: String = String(rv_site.get("rival_name", "友商"))
		var hdr_s_d: String = "多租户大厦（【%s】已入驻，剩余楼层仍可租入扩建；买断产权可清空对方）" % rv_co_nm if is_rv_occ else "选择符合规划的入驻方案（%s）" % zlabel
		var hdr_l_d: Label = UiWidgets.make_label(hdr_s_d, 13, ThemeFactory.COL_AMBER_HOVER if is_rv_occ else ThemeFactory.COL_TEXT, true)
		hdr_l_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		drawer_body.add_child(hdr_l_d)
		var lm_city_d: String = "sv" if is_sv_lm else "zgc"
		if allowed_r.has("store"):
			var lease_g: int = EstateSim.effective_slot_gain(state, 2, lm_city_d)
			var lease_g_s: String = "(柜位+%d)" % lease_g if lease_g > 0 else ("(硅谷据点)" if is_sv_lm else "(客流扩容)")
			var b_store: Button = UiWidgets.make_icon_button("租入卖场%s · %s" % [lease_g_s, ThemeFactory.fmt_compact_money(cur_r)], "market")
			b_store.custom_minimum_size = Vector2(0, 40)
			b_store.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			var cur_st_cnt_d: int = EstateSim.sites_by_role(state, "store").size()
			var traffic_lift_d: int = 0 if is_sv_lm else (8 if cur_st_cnt_d == 0 else 14)
			var traffic_note_d: String = "" if is_sv_lm else (" · 街头引流 +%d%% · 单品客群破圈 +25%% · 托管上限 +2款" % traffic_lift_d)
			var lease_tip_g: String = ("代理柜位 +%d%s" % [lease_g, traffic_note_d]) if lease_g > 0 else ("硅谷物业不计入中关村代理柜位" if is_sv_lm else ("代理柜位已达 %d 上限%s" % [EstateSim.AGENCY_SLOT_CAP, traffic_note_d]))
			b_store.tooltip_text = "租入【专卖卖场】：%s · 首期押金 %s（月租 %s）" % [lease_tip_g, ThemeFactory.fmt_money(cur_r), ThemeFactory.fmt_money(cur_r)]
			ThemeFactory.style_accent_button(b_store, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_HOVER)
			UiWidgets.apply_affordability(b_store, state.cash, cur_r)
			on_guide_pulse.call(b_store, "lease_site")
			b_store.pressed.connect(func() -> void: on_notify.call(EstateSim.lease_landmark(state, data, lm_id, "store"), "unlock"))
			drawer_body.add_child(b_store)

		if allowed_r.has("lab"):
			var b_lab: Button = UiWidgets.make_icon_button("租入研发(并行+1) · %s" % ThemeFactory.fmt_compact_money(cur_r), "research")
			b_lab.custom_minimum_size = Vector2(0, 40)
			b_lab.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			b_lab.tooltip_text = "租入【研发中心】：并行项目 +1 · 首期押金 %s（月租 %s）" % [ThemeFactory.fmt_money(cur_r), ThemeFactory.fmt_money(cur_r)]
			ThemeFactory.style_accent_button(b_lab, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
			UiWidgets.apply_affordability(b_lab, state.cash, cur_r)
			on_guide_pulse.call(b_lab, "lease_site")
			b_lab.pressed.connect(func() -> void: on_notify.call(EstateSim.lease_landmark(state, data, lm_id, "lab"), "unlock"))
			drawer_body.add_child(b_lab)

		if allowed_r.has("factory"):
			var scaled_fac_cap: int = int(round(float(maxi(420, int(lm.get("factory_capacity", 480)))) * fac_sc))
			var b_fac: Button = UiWidgets.make_icon_button("租入工厂(产能%d) · %s" % [scaled_fac_cap, ThemeFactory.fmt_compact_money(cur_r)], "factory")
			b_fac.custom_minimum_size = Vector2(0, 40)
			b_fac.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			b_fac.tooltip_text = "租入【生产工厂】：月产能 %d 台 · 首期押金 %s（月租 %s）" % [scaled_fac_cap, ThemeFactory.fmt_money(cur_r), ThemeFactory.fmt_money(cur_r)]
			ThemeFactory.style_accent_button(b_fac, ThemeFactory.COL_TEAL, ThemeFactory.COL_TEAL.lightened(0.1))
			UiWidgets.apply_affordability(b_fac, state.cash, cur_r)
			on_guide_pulse.call(b_fac, "lease_site")
			b_fac.pressed.connect(func() -> void: on_notify.call(EstateSim.lease_landmark(state, data, lm_id, "factory"), "unlock"))
			drawer_body.add_child(b_fac)

		var buy_role: String = "factory" if is_fac_zone else ("lab" if ztype == "rd_office" else ("store" if ztype == "mall" else "hq"))
		var buy_raw_g: int = 5 if buy_role == "store" else (1 if buy_role == "hq" else 0)
		var buy_eff_g: int = EstateSim.effective_slot_gain(state, buy_raw_g, lm_city_d)
		var buy_slot_short: String = ("（柜位+%d）" % buy_eff_g) if buy_eff_g > 0 else ""
		var buy_slot_hint: String = (" · 代理柜位+%d" % buy_eff_g) if buy_eff_g > 0 else ""
		var cur_sites_n: int = EstateSim.active_site_count(state)
		var cur_oh_p: float = clampf(maxf(0.0, float(cur_sites_n - 2)) * 0.4, 0.0, 4.0)
		var nxt_oh_p: float = clampf(maxf(0.0, float(cur_sites_n - 1)) * 0.4, 0.0, 4.0)
		var oh_l: Label = UiWidgets.make_label("多据点管理费率预估：%.1f%% → %.1f%%（当前活跃 %d 处）" % [cur_oh_p, nxt_oh_p, cur_sites_n], 12, ThemeFactory.COL_AMBER_HOVER if nxt_oh_p > cur_oh_p else ThemeFactory.COL_TEXT_SUB)
		oh_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		drawer_body.add_child(oh_l)
		var b_buy: Button = UiWidgets.make_icon_button("买断整栋 · %s%s" % [ThemeFactory.fmt_compact_money(cur_b), buy_slot_short], "estate")
		b_buy.custom_minimum_size = Vector2(0, 40)
		b_buy.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		b_buy.tooltip_text = "整栋买断产权（%s%s · 升值免租，开放富余楼层招租 NPC）" % [ThemeFactory.fmt_money(cur_b), buy_slot_hint]
		ThemeFactory.style_role_button(b_buy, "gold")
		UiWidgets.apply_affordability(b_buy, state.cash, cur_b)
		b_buy.pressed.connect(func() -> void: on_notify.call(EstateSim.buy_landmark(state, data, lm_id, buy_role), "fanfare"))
		drawer_body.add_child(b_buy)
	else:
		var st_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN, ThemeFactory.COL_GREEN_SOFT)
		drawer_body.add_child(st_card)
		var sv: VBoxContainer = VBoxContainer.new()
		st_card.add_child(sv)
		var is_own: bool = String(site["mode"]) == "owned"
		var site_role: String = String(site.get("role", ""))
		var protected_hq := EstateSim.is_protected_hq(state, site)
		var disp_lv: int = maxi(int(site.get("level", 1)), state.office_tier) if site_role == "hq" else int(site.get("level", 1))
		sv.add_child(UiWidgets.make_label("已入驻 · %s · Lv.%d" % [String(EstateSim.ROLE_LABELS.get(site_role, "据点")), disp_lv], 15, ThemeFactory.COL_GREEN_DARK, true))
		var r_bd_st: Dictionary = EstateSim.site_monthly_rental_breakdown(state, data, site) if is_own else {}
		var own_inc_st: int = int(r_bd_st.get("total", 0))
		var npc_inc_st: int = int(r_bd_st.get("npc_rent", 0))
		var rent_sub_txt: String = ""
		if is_own:
			rent_sub_txt = "自有整栋产权（永久免租 · 月收租 +%s = 散租 %s + NPC %s）" % [
				ThemeFactory.fmt_compact_money(own_inc_st),
				ThemeFactory.fmt_compact_money(int(r_bd_st.get("base_rent", 0))),
				ThemeFactory.fmt_compact_money(npc_inc_st),
			] if npc_inc_st > 0 else "自有整栋产权（永久免租 · 散租保底 +%s/月 · 可招商 NPC 增收）" % ThemeFactory.fmt_compact_money(own_inc_st)
		else:
			rent_sub_txt = "在租中 · 当前月租 %s" % ThemeFactory.fmt_money(int(site["monthly_rent"]))
		var rs_lbl: Label = UiWidgets.make_label(rent_sub_txt, 12, ThemeFactory.COL_TEXT_SUB)
		rs_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv.add_child(rs_lbl)
		if site_role == "hq":
			var b_enter_off: Button = Button.new()
			b_enter_off.text = "进入公司总部实景 →"
			b_enter_off.alignment = HORIZONTAL_ALIGNMENT_CENTER
			b_enter_off.custom_minimum_size = Vector2(0, 34)
			b_enter_off.add_theme_font_override("font", ThemeFactory.get_bold_font())
			b_enter_off.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(13))
			ThemeFactory.style_role_button(b_enter_off, "gold", 8)
			UiWidgets.attach_button_juice(b_enter_off)
			b_enter_off.pressed.connect(on_office_view)
			drawer_body.add_child(b_enter_off)

		if is_own and not is_sv_lm:
			_render_npc_tenants_card(drawer_body, state, data, lm, site, lm_id, npc_inc_st, on_open_panel, on_notify)

		if site_role == "store" or site_role == "hq":
			_render_site_manager_card(drawer_body, state, site, lm_id, on_notify)

		var cur_lv: int = int(site["level"])
		var up_cost: int = EstateSim.current_upgrade_cost(state, cur_lv, lm, site_role)
		var b_up: Button = Button.new()
		var up_city_d: String = "sv" if is_sv_lm else "zgc"
		var up_slot_g: int = EstateSim.effective_slot_gain(state, 2 if site_role == "store" else (1 if site_role == "hq" else 0), up_city_d)
		var up_t_gain: int = maxi(0, EstateSim.max_tenant_slots(lm, cur_lv + 1) - EstateSim.max_tenant_slots(lm, cur_lv)) if (is_own and not is_sv_lm and cur_lv < 5) else 0
		var up_t_tag: String = ("招租+%d席 · " % up_t_gain) if up_t_gain > 0 else ("甲级租+4%% · " if (is_own and not is_sv_lm and cur_lv < 5) else "")
		var up_f_gain: int = maxi(0, EstateSim.factory_capacity_for_level(lm, cur_lv + 1) - int(site.get("factory_capacity", 0))) if site_role == "factory" else 0
		var up_slot_hint: String = (up_t_tag + ("柜位+%d · " % up_slot_g)) if up_slot_g > 0 else (up_t_tag + ("客流/工位+ · " if (not is_sv_lm and (site_role == "store" or site_role == "hq")) else ("研发+12% · " if (not is_sv_lm and site_role == "lab") else (("产能+%d · " % EstateSim.site_factory_capacity(state, up_f_gain)) if (not is_sv_lm and site_role == "factory") else "工位+8 · "))))
		b_up.text = "已达最高等级 Lv.5" if cur_lv >= 5 else "升级 Lv.%d（%s%s）" % [cur_lv + 1, up_slot_hint, ThemeFactory.fmt_compact_money(up_cost)]
		b_up.custom_minimum_size = Vector2(0, 44)
		b_up.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		b_up.tooltip_text = "扩建升级至 Lv.%d（%s费用 %s）" % [cur_lv + 1, up_slot_hint, ThemeFactory.fmt_money(up_cost)] if cur_lv < 5 else "当前据点已达最高等级 Lv.5"
		b_up.disabled = cur_lv >= 5
		ThemeFactory.style_accent_button(b_up, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		if cur_lv < 5:
			UiWidgets.apply_affordability(b_up, state.cash, up_cost)
		b_up.pressed.connect(func() -> void: on_notify.call(EstateSim.upgrade_site(state, lm_id, data), "unlock"))
		drawer_body.add_child(b_up)

		if not is_own:
			var buyout_raw_s: int = (3 if cur_lv < 2 else 1) if site_role == "store" else (1 if (site_role == "hq" and cur_lv < 2) else 0)
			var buyout_slots: int = EstateSim.effective_slot_gain(state, buyout_raw_s, up_city_d)
			var buyout_slot_hint: String = " · 柜位+%d" % buyout_slots if buyout_slots > 0 else ""
			var b_buy2: Button = Button.new()
			if not rv_site.is_empty():
				b_buy2.text = "买断清敌(%s) · %s" % [String(rv_site.get("rival_name", "友商")).left(4), ThemeFactory.fmt_compact_money(cur_b)]
				b_buy2.tooltip_text = "买断产权并清空【%s】（%s · 声望 +11%s）" % [String(rv_site.get("rival_name", "友商")), ThemeFactory.fmt_money(cur_b), buyout_slot_hint]
			else:
				b_buy2.text = "买断整栋产权 · %s" % ThemeFactory.fmt_compact_money(cur_b)
				b_buy2.tooltip_text = "买断整栋产权（%s · 声望 +8%s · 永久免租）" % [ThemeFactory.fmt_money(cur_b), buyout_slot_hint]
			b_buy2.custom_minimum_size = Vector2(0, 40)
			b_buy2.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			ThemeFactory.style_accent_button(b_buy2, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
			UiWidgets.apply_affordability(b_buy2, state.cash, cur_b)
			b_buy2.pressed.connect(func() -> void: on_notify.call(EstateSim.buy_landmark(state, data, lm_id, String(site["role"])), "fanfare"))
			drawer_body.add_child(b_buy2)
			if state.owned_sites.size() > 1 and not protected_hq:
				var dep_ref: int = int(site.get("deposit", int(site.get("monthly_rent", 0))))
				var early_t: bool = (state.turn_index - int(site.get("leased_turn", -99))) < 3
				var ref_actual: int = (dep_ref - dep_ref / 2) if early_t else dep_ref
				var b_term: Button
				if early_t:
					b_term = UiWidgets.make_confirm_action_button(
						"提前退租(扣50%%) · 退 %s" % ThemeFactory.fmt_compact_money(ref_actual),
						"未满3月扣50%%违约金，确认退租？",
						func() -> void: on_notify.call(EstateSim.terminate_lease(state, lm_id), "cash"),
						"ghost_danger", 3.0, 34.0)
				else:
					b_term = Button.new()
					b_term.text = "退租解约 · 退押金 %s" % ThemeFactory.fmt_compact_money(ref_actual)
					b_term.custom_minimum_size = Vector2(0, 34)
					ThemeFactory.style_ghost_button(b_term, ThemeFactory.COL_RED_DARK, 9)
					UiWidgets.attach_button_juice(b_term)
					b_term.pressed.connect(func() -> void: on_notify.call(EstateSim.terminate_lease(state, lm_id), "cash"))
				b_term.tooltip_text = ("提前退租（未满3个月扣50%%违约金 · 退还 %s）" if early_t else "退租解约（全额退还押金 %s）") % ThemeFactory.fmt_money(ref_actual)
				b_term.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
				drawer_body.add_child(b_term)
		else:
			var allowed_rep: Array = [] if protected_hq else EstateSim.allowed_roles_for_landmark(lm)
			var rep_cost: int = EstateSim.estimate_repurpose_cost(state)
			var rep_row: GridContainer = GridContainer.new()
			rep_row.columns = 2
			rep_row.add_theme_constant_override("h_separation", 6)
			rep_row.add_theme_constant_override("v_separation", 6)
			var has_alt_role: bool = false
			for alt_r in allowed_rep:
				var rs_k: String = String(alt_r)
				if rs_k == site_role:
					continue
				has_alt_role = true
				var b_rep: Button = Button.new()
				var rep_full_lbl: String = String(EstateSim.ROLE_LABELS.get(rs_k, rs_k))
				var rep_short_lbl: String = "卖场" if rs_k == "store" else ("研发" if rs_k == "lab" else ("工厂" if rs_k == "factory" else "总部"))
				b_rep.text = "转%s·%s" % [rep_short_lbl, ThemeFactory.fmt_compact_money(rep_cost)]
				b_rep.tooltip_text = "改建为【%s】（费用 %s）" % [rep_full_lbl, ThemeFactory.fmt_money(rep_cost)]
				b_rep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_rep.custom_minimum_size = Vector2(0, 30)
				b_rep.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
				ThemeFactory.style_ghost_button(b_rep, ThemeFactory.COL_PRIMARY, 8)
				UiWidgets.apply_affordability(b_rep, state.cash, rep_cost)
				var rk_cap: String = rs_k
				b_rep.pressed.connect(func() -> void: on_notify.call(EstateSim.repurpose_owned_site(state, data, lm_id, rk_cap), "unlock"))
				rep_row.add_child(b_rep)
			if has_alt_role:
				drawer_body.add_child(rep_row)
			else:
				rep_row.free()
			var mq: Dictionary = EstateSim.mortgage_quote(state, data, lm_id)
			if bool(mq.get("is_mortgaged", false)):
				var m_amt: int = int(mq["mortgage_debt"])
				var m_int: int = int(mq["est_monthly_interest"])
				var m_l: Label = UiWidgets.make_label(
					"银行在押：%s（月息 %.2f%% · 约 %s/月）" % [ThemeFactory.fmt_compact_money(m_amt), float(mq["mortgage_rate"]) * 100.0, ThemeFactory.fmt_compact_money(m_int)],
					12, ThemeFactory.COL_AMBER_HOVER, true
				)
				m_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				drawer_body.add_child(m_l)
				var b_red: Button = Button.new()
				b_red.text = "赎楼解押 · 还 %s" % ThemeFactory.fmt_compact_money(m_amt)
				b_red.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
				b_red.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
				b_red.tooltip_text = "一次性还清该楼抵押贷款 %s，解除抵押并减少月息约 %s" % [ThemeFactory.fmt_money(m_amt), ThemeFactory.fmt_money(m_int)]
				ThemeFactory.style_role_button(b_red, "positive", 8)
				UiWidgets.apply_affordability(b_red, state.cash, m_amt)
				b_red.pressed.connect(func() -> void: on_notify.call(EstateSim.redeem_site_mortgage(state, lm_id), "cash"))
				drawer_body.add_child(b_red)
			else:
				var b_mtg: Button = Button.new()
				var can_m: bool = bool(mq.get("can_mortgage", false))
				b_mtg.text = ("房产抵押贷 · +%s（月息%.2f%%）" % [ThemeFactory.fmt_compact_money(int(mq["max_loan"])), float(mq["monthly_rate"]) * 100.0]) if can_m else "房产抵押贷（暂不可办）"
				b_mtg.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
				b_mtg.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
				b_mtg.tooltip_text = ("按估值 55%% 抵押换取流动资金 %s（优惠月息 %.2f%% · 预估月息 %s），正常办公与招租不受影响，随时可赎楼解押" % [ThemeFactory.fmt_money(int(mq["max_loan"])), float(mq["monthly_rate"]) * 100.0, ThemeFactory.fmt_money(int(mq["est_monthly_interest"]))]) if can_m else String(mq.get("reason", "暂不可抵押"))
				b_mtg.disabled = not can_m
				ThemeFactory.style_role_button(b_mtg, "gold", 8)
				if not can_m:
					ThemeFactory.apply_disabled_state(b_mtg, b_mtg.tooltip_text)
				b_mtg.pressed.connect(func() -> void: on_notify.call(EstateSim.mortgage_owned_site(state, data, lm_id), "cash"))
				drawer_body.add_child(b_mtg)
			if state.owned_sites.size() > 1 and not protected_hq:
				var sale_est := EstateSim.site_sale_price(state, lm, site)
				var m_cur_s: int = EstateSim.site_mortgage_debt(state, site)
				var sell_lbl_s: String = ("挂牌出售变现（净得 %s · 扣抵押 %s）" % [ThemeFactory.fmt_compact_money(sale_est - m_cur_s), ThemeFactory.fmt_compact_money(m_cur_s)]) if m_cur_s > 0 else ("挂牌出售物业变现（%s）" % ThemeFactory.fmt_compact_money(sale_est))
				var b_sell_s: Button = UiWidgets.make_confirm_action_button(
					sell_lbl_s,
					"确认出售？报价已扣增值税费",
					func() -> void: on_notify.call(EstateSim.sell_owned_site(state, data, lm_id), "cash"),
					"ghost_danger", 3.0, 32.0)
				b_sell_s.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
				b_sell_s.tooltip_text = "挂牌出售自有物业变现（预计成交 %s%s，不可撤销）" % [ThemeFactory.fmt_money(sale_est), ("，自动结清抵押 %s" % ThemeFactory.fmt_money(m_cur_s)) if m_cur_s > 0 else ""]
				drawer_body.add_child(b_sell_s)


static func _render_npc_tenants_card(
	drawer_body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	lm: Dictionary,
	site: Dictionary,
	lm_id: int,
	npc_inc_st: int,
	on_open_panel: Callable,
	on_notify: Callable
) -> void:
	var site_lv: int = int(site.get("level", 1))
	var max_ts: int = EstateSim.max_tenant_slots(lm, site_lv)
	var cur_tenants: Array = site.get("tenants", []) as Array
	var r_bd_card: Dictionary = EstateSim.site_monthly_rental_breakdown(state, data, site)
	var t_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_WARM)
	drawer_body.add_child(t_card)
	var tv: VBoxContainer = VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	t_card.add_child(tv)
	var tn_hdr_txt: String = "富余楼层对外招租 NPC（%d / %d 席 · 额外 +%s/月 · 年毛回报 %.1f%%）" % [
		cur_tenants.size(), max_ts, ThemeFactory.fmt_compact_money(npc_inc_st), float(r_bd_card.get("annual_yield_pct", 0.0))
	]
	if cur_tenants.size() >= 2:
		tn_hdr_txt += " · 产业集聚"
	var tn_hdr_l: Label = UiWidgets.make_label(tn_hdr_txt, 12, ThemeFactory.COL_GOLD_DARK, true)
	tn_hdr_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(tn_hdr_l)
	# 展示友商主动发来的溢价求租报价
	for ofr_raw in state.pending_tenant_offers:
		var ofr: Dictionary = ofr_raw as Dictionary
		if int(ofr.get("landmark_id", -1)) != lm_id:
			continue
		var o_rid: int = int(ofr.get("rival_id", -1))
		var o_box: PanelContainer = PanelContainer.new()
		o_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 7, 1, 8, 5))
		tv.add_child(o_box)
		var o_vb: VBoxContainer = VBoxContainer.new()
		o_vb.add_theme_constant_override("separation", 4)
		o_box.add_child(o_vb)
		var o_lbl: Label = UiWidgets.make_label(
			"★ 主动求租：%s 愿溢价 +%d%%（+%s/月 · %d月）" % [
				String(ofr.get("rival_name", "友商")), int(ofr.get("premium_pct", 10)),
				ThemeFactory.fmt_compact_money(int(ofr.get("monthly_rent", 0))), int(ofr.get("lease_months", 12))
			], 11, ThemeFactory.COL_GOLD_DARK, true
		)
		o_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		o_vb.add_child(o_lbl)
		var o_hb: HBoxContainer = HBoxContainer.new()
		o_hb.add_theme_constant_override("separation", 6)
		o_vb.add_child(o_hb)
		var b_o_ok: Button = Button.new()
		b_o_ok.text = "同意签约"
		b_o_ok.custom_minimum_size = Vector2(72, 24)
		b_o_ok.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		ThemeFactory.style_role_button(b_o_ok, "positive", 6)
		b_o_ok.pressed.connect(func() -> void: on_notify.call(EstateSim.accept_tenant_offer(state, data, lm_id, o_rid), "cash"))
		o_hb.add_child(b_o_ok)
		var b_o_no: Button = Button.new()
		b_o_no.text = "婉拒"
		b_o_no.custom_minimum_size = Vector2(54, 24)
		b_o_no.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		ThemeFactory.style_ghost_button(b_o_no, ThemeFactory.COL_TEXT_SUB, 6)
		b_o_no.pressed.connect(func() -> void: on_notify.call(EstateSim.decline_tenant_offer(state, lm_id, o_rid), "click"))
		o_hb.add_child(b_o_no)
	for raw_tn in cur_tenants:
		var tn: Dictionary = raw_tn as Dictionary
		var t_rid: int = int(tn.get("rival_id", -1))
		var t_row: HBoxContainer = HBoxContainer.new()
		t_row.add_theme_constant_override("separation", 5)
		tv.add_child(t_row)
		var t_lbl: Label = UiWidgets.make_label(
			"%s · +%s/月 · 剩%d月" % [
				String(tn.get("name", "租客")),
				ThemeFactory.fmt_compact_money(int(tn.get("monthly_rent", 0))),
				int(tn.get("months_left", 12)),
			], 11, ThemeFactory.COL_GREEN_DARK, true
		)
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		t_lbl.tooltip_text = "%s 入驻中（月租 +%s · 剩余 %d 月 · 同一企业每月关系 +1）" % [
			String(tn.get("name", "租客")),
			ThemeFactory.fmt_compact_money(int(tn.get("monthly_rent", 0))),
			int(tn.get("months_left", 12)),
		]
		t_row.add_child(t_lbl)
		var b_tvis: Button = Button.new()
		b_tvis.text = "拜访"
		b_tvis.custom_minimum_size = Vector2(44, 24)
		b_tvis.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		ThemeFactory.style_ghost_button(b_tvis, ThemeFactory.COL_PRIMARY, 6)
		b_tvis.pressed.connect(func() -> void: on_open_panel.call("rival_interact", t_rid))
		t_row.add_child(b_tvis)
		var b_evict: Button = UiWidgets.make_confirm_action_button(
			"清退",
			"确认清退？关系-12",
			func() -> void: on_notify.call(EstateSim.evict_npc_tenant(state, lm_id, t_rid), "click"),
			"ghost_danger", 3.0, 24.0)
		b_evict.tooltip_text = "提前解除租约腾出席位（双方外交关系 -12）"
		b_evict.custom_minimum_size = Vector2(48, 24)
		b_evict.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		t_row.add_child(b_evict)
	if cur_tenants.size() < max_ts:
		var cands: Array = EstateSim.available_npc_tenants(state, data, lm_id)
		if cands.is_empty():
			var no_tn_l: Label = UiWidgets.make_label("暂无新需求。每家友商按实力承租 1 至 3 栋，已有租约到期自动评估续签。", 11, ThemeFactory.COL_MUTED)
			no_tn_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tv.add_child(no_tn_l)
		else:
			var vac_cnt: int = max_ts - cur_tenants.size()
			var can_fill_n: int = mini(vac_cnt, cands.size())
			var want_hdr: HBoxContainer = HBoxContainer.new()
			want_hdr.add_theme_constant_override("separation", 6)
			tv.add_child(want_hdr)
			var want_tn_l: Label = UiWidgets.make_label("意向租客 · 每家承租 1 至 3 栋，首租关系 +4，每月 +1", 11, ThemeFactory.COL_TEXT_SUB)
			want_tn_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			want_tn_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			want_hdr.add_child(want_tn_l)
			if can_fill_n >= 2:
				var b_fill_all: Button = Button.new()
				b_fill_all.text = "一键招满 (+%d户)" % can_fill_n
				b_fill_all.custom_minimum_size = Vector2(104, ThemeFactory.eff_btn_height(24))
				b_fill_all.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
				ThemeFactory.style_role_button(b_fill_all, "gold", 6)
				b_fill_all.pressed.connect(func() -> void: on_notify.call(EstateSim.fill_available_npc_tenants(state, data, lm_id), "cash"))
				want_hdr.add_child(b_fill_all)
			for ci_t in range(mini(6, cands.size())):
				var cand: Dictionary = cands[ci_t] as Dictionary
				var c_rid: int = int(cand["rival_id"])
				var c_row: HBoxContainer = HBoxContainer.new()
				c_row.add_theme_constant_override("separation", 6)
				tv.add_child(c_row)
				var c_lbl: Label = UiWidgets.make_label(
					"%s（%s·%d月）" % [String(cand["name"]), String(cand["rel_label"]).left(2), int(cand["lease_months"])],
					11, ThemeFactory.COL_TEXT, true
				)
				c_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				c_lbl.clip_text = true
				c_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
				c_lbl.tooltip_text = "%s（%s · 租期 %d 个月 · 月租 +%s · 首租关系 +4，每月 +1，增租不叠加）" % [
					String(cand["name"]), String(cand["rel_label"]), int(cand["lease_months"]),
					ThemeFactory.fmt_compact_money(int(cand["monthly_rent"]))
				]
				c_row.add_child(c_lbl)
				var b_rent_out: Button = Button.new()
				b_rent_out.text = "招租 +%s/月" % ThemeFactory.fmt_compact_money(int(cand["monthly_rent"]))
				b_rent_out.custom_minimum_size = Vector2(104, 24)
				b_rent_out.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
				ThemeFactory.style_role_button(b_rent_out, "positive", 6)
				b_rent_out.pressed.connect(func() -> void: on_notify.call(EstateSim.lease_out_to_npc(state, data, lm_id, c_rid), "cash"))
				c_row.add_child(b_rent_out)


static func _render_site_manager_card(
	drawer_body: VBoxContainer,
	state: GameState,
	site: Dictionary,
	lm_id: int,
	on_notify: Callable
) -> void:
	var mgr: Dictionary = EstateSim.get_site_manager(state, site)
	var sales_list: Array = []
	for sm in state.staff:
		if String(sm.get("room", "")) == "sales":
			sales_list.append(sm)
	var mgr_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD if not mgr.is_empty() else ThemeFactory.COL_BORDER, ThemeFactory.COL_AMBER_SOFT if not mgr.is_empty() else ThemeFactory.COL_SURFACE_ALT)
	drawer_body.add_child(mgr_card)
	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 4)
	mgr_card.add_child(mv)
	var mgr_txt: String = "坐镇店长：%s（商务 %d）" % [String(mgr.get("name", "")), int(mgr.get("biz_skill", 60))] if not mgr.is_empty() else "坐镇店长：暂未指派（派驻销售骨干可强化门店转化）"
	var mgr_lbl: Label = UiWidgets.make_label(mgr_txt, 12, ThemeFactory.COL_TEXT, true)
	mgr_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mv.add_child(mgr_lbl)
	var mgr_row: HBoxContainer = HBoxContainer.new()
	mgr_row.add_theme_constant_override("separation", 6)
	mv.add_child(mgr_row)
	var b_mgr: Button = Button.new()
	b_mgr.custom_minimum_size = Vector2(0, 28)
	b_mgr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_mgr.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
	if sales_list.is_empty():
		b_mgr.text = "销售部暂无人员（请先招入销售）"
		b_mgr.disabled = true
		ThemeFactory.style_ghost_button(b_mgr, ThemeFactory.COL_MUTED, 7)
	elif mgr.is_empty():
		var best_m: Dictionary = TalentSim.best_store_manager(state)
		var best_id: int = int(best_m.get("id", -1))
		b_mgr.text = "委任最佳店长：%s（商%d）" % [String(best_m.get("name", "")), int(best_m.get("biz_skill", 60))]
		ThemeFactory.style_accent_button(b_mgr, ThemeFactory.COL_GOLD_DARK, ThemeFactory.COL_GOLD, Color.WHITE, 7)
		b_mgr.pressed.connect(func() -> void: on_notify.call(EstateSim.assign_site_manager(state, lm_id, best_id)))
	else:
		var cur_mid: int = int(mgr.get("id", -1))
		var nxt_mid: int = cur_mid
		for si in range(sales_list.size()):
			if int((sales_list[si] as Dictionary).get("id", -1)) == cur_mid:
				nxt_mid = int((sales_list[(si + 1) % sales_list.size()] as Dictionary).get("id", -1))
				break
		b_mgr.text = "轮换店长 →" if sales_list.size() > 1 else "销售部 1 人坐镇中"
		b_mgr.disabled = sales_list.size() <= 1
		ThemeFactory.style_ghost_button(b_mgr, ThemeFactory.COL_GOLD_DARK, 7)
		b_mgr.pressed.connect(func() -> void: on_notify.call(EstateSim.assign_site_manager(state, lm_id, nxt_mid)))
	mgr_row.add_child(b_mgr)
	if not mgr.is_empty():
		var b_clr_m: Button = Button.new()
		b_clr_m.text = "卸任"
		b_clr_m.custom_minimum_size = Vector2(56, 28)
		b_clr_m.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
		ThemeFactory.style_ghost_button(b_clr_m, ThemeFactory.COL_RED_DARK, 7)
		b_clr_m.pressed.connect(func() -> void: on_notify.call(EstateSim.assign_site_manager(state, lm_id, -1)))
		mgr_row.add_child(b_clr_m)


static func _render_occupants_card(
	drawer_body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	site: Dictionary,
	rv_site: Dictionary,
	on_open_panel: Callable
) -> void:
	var occ_card: PanelContainer = PanelContainer.new()
	occ_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_HUD_MUTED, 10, 1, 12, 6))
	drawer_body.add_child(occ_card)
	var ov: VBoxContainer = VBoxContainer.new()
	ov.add_theme_constant_override("separation", 5)
	occ_card.add_child(ov)

	var oh: HBoxContainer = HBoxContainer.new()
	oh.add_theme_constant_override("separation", 6)
	ov.add_child(oh)
	var status_txt: String = "招商中"
	var status_bg: Color = ThemeFactory.COL_SURFACE_ALT
	var status_fg: Color = ThemeFactory.COL_TEXT_SUB
	var people_btns: Array = []
	var summary_txt: String = "此刻楼内暂无企业入驻，租入或买断即可开启办公。"

	if not site.is_empty() and not EstateSim.is_site_inactive(String(site.get("mode", ""))):
		var role_o: String = String(site.get("role", "hq"))
		var matching_staff: Array = []
		for m in state.staff:
			var rm: String = String(m.get("room", "lab"))
			if role_o == "hq" or (role_o == "lab" and rm == "lab") or (role_o == "store" and rm == "sales") or (role_o == "factory" and String(m.get("role", "")) == "hardware"):
				matching_staff.append(m)
		if matching_staff.is_empty() and not state.staff.is_empty():
			matching_staff.append(state.staff[0])
		if role_o == "lab" and not state.active_projects.is_empty():
			status_txt = "研发攻坚中"
			status_bg = ThemeFactory.COL_PRIMARY_SOFT
			status_fg = ThemeFactory.COL_PRIMARY
			summary_txt = "%d 人此刻在这里 · 正全力攻关【%s】(%d%%)" % [matching_staff.size(), String(state.active_projects[0]["name"]), int(round(float(state.active_projects[0].get("progress", 0.0))))]
		elif role_o == "store":
			status_txt = "营业中"
			status_bg = ThemeFactory.COL_GREEN_SOFT
			status_fg = ThemeFactory.COL_GREEN_DARK
			var sc_occ: float = EstateSim.era_capacity_scale(state.year)
			summary_txt = "%d 人此刻在这里 · 卖场迎客中（月吞吐 %d 台）" % [matching_staff.size(), int(round(float(int(site.get("store_capacity", 90))) * sc_occ))]
		elif role_o == "factory":
			status_txt = "量产运转中"
			status_bg = ThemeFactory.COL_GREEN_SOFT
			status_fg = ThemeFactory.COL_TEAL
			summary_txt = "%d 人此刻在这里 · 产线运转中（月产能 %d 台）" % [matching_staff.size(), EstateSim.site_factory_capacity(state, int(site.get("factory_capacity", 480)))]
		else:
			status_txt = "总部运转中"
			status_bg = ThemeFactory.COL_AMBER_SOFT
			status_fg = ThemeFactory.COL_AMBER_HOVER
			summary_txt = "%d 位核心团队此刻在这里 · 统筹全公司业务" % matching_staff.size()
		for pi in range(mini(4, matching_staff.size())):
			var sm: Dictionary = matching_staff[pi]
			var tid_o: int = int(sm.get("id", -1))
			people_btns.append({
				"label": "%s · %s" % [String(sm.get("name", "")), String(TalentSim.ROOM_LABELS.get(String(sm.get("room", "lab")), "办公")).left(2)],
				"tip": "点击与 %s 一对一交谈或派发攻坚任务" % String(sm.get("name", "")),
				"cb": func() -> void: on_open_panel.call("staff_chat", tid_o),
			})
	elif not rv_site.is_empty():
		var rv_id: int = int(rv_site.get("rival_id", -1))
		var rv_nm: String = String(rv_site.get("rival_name", "友商"))
		var rv_obj: Dictionary = {}
		for r in state.rivals:
			if int(r.get("id", -1)) == rv_id:
				rv_obj = r
				break
		var ceo_s: String = NpcEventSim.rival_ceo_name(rv_obj) if not rv_obj.is_empty() else "掌门人"
		var rv_legends: Array = []
		for t in data.talents:
			if bool(t.get("legendary", false)) and int(t.get("appear_year", 1984)) <= state.year and not state.hired_talent_ids.has(str(int(t["id"]))):
				if String(t.get("employer_name", "")) == rv_nm:
					rv_legends.append(t)
		status_txt = "友商办公中"
		status_bg = ThemeFactory.COL_RED_SOFT
		status_fg = ThemeFactory.COL_RED_DARK
		summary_txt = "此刻由 %s 坐镇（共 %d 位知名人物在楼内）" % [ceo_s, 1 + rv_legends.size()]
		people_btns.append({
			"label": "%s（掌门）" % ceo_s.split("（")[0],
			"tip": "登门拜访 %s 掌门谈合作或专利授权" % rv_nm,
			"cb": func() -> void: on_open_panel.call("rival_interact", rv_id),
		})
		for li in range(mini(3, rv_legends.size())):
			var lt: Dictionary = rv_legends[li]
			people_btns.append({
				"label": "%s（名将·技%d）" % [String(lt["name"]), int(lt.get("tech_skill", 80))],
				"tip": "前往【友商名将录】查看并重金挖角 %s" % String(lt["name"]),
				"cb": func() -> void: on_open_panel.call("talent", 2),
			})

	var title_l: Label = UiWidgets.make_label("此刻在这里", 12, ThemeFactory.COL_TEXT, true)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oh.add_child(title_l)
	oh.add_child(UiWidgets.make_badge(status_txt, status_bg, status_fg))

	var sum_l: Label = UiWidgets.make_label(summary_txt, 11, ThemeFactory.COL_TEXT_SUB)
	sum_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ov.add_child(sum_l)

	if not people_btns.is_empty():
		var pflow: HFlowContainer = HFlowContainer.new()
		pflow.add_theme_constant_override("h_separation", 5)
		pflow.add_theme_constant_override("v_separation", 4)
		ov.add_child(pflow)
		for pb_it in people_btns:
			var pb: Button = Button.new()
			pb.text = String(pb_it["label"])
			pb.tooltip_text = String(pb_it["tip"])
			pb.custom_minimum_size = Vector2(0, 24)
			pb.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(12))
			pb.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 7, 1, 8, 2, 0))
			pb.add_theme_stylebox_override("hover", ThemeFactory.make_box(ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY, 7, 1, 8, 2, 0))
			pb.add_theme_color_override("font_color", ThemeFactory.COL_TEXT)
			pb.add_theme_color_override("font_hover_color", ThemeFactory.COL_AGENCY_DARK)
			pb.pressed.connect(pb_it["cb"])
			pflow.add_child(pb)
