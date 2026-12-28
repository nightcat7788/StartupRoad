class_name TradeCapitalView
extends RefCounted

# v3.7 硅谷蓝图、战略 VC、北美/香港上市与做空风险体检静态视图（零裸 Hex，字体 >= 12px）。


static func render(body: VBoxContainer, state: GameState, data: DataLoader, on_notify: Callable, _on_open_panel: Callable) -> void:
	if state == null:
		return

	# 1. 活跃做空战优先置顶反击面板
	if bool(state.short_war.get("active", false)):
		ShortDefenseView.render(body, state, data, on_notify)

	# 2. 硅谷据点与跨洋蓝图快捷条
	var sv_card: PanelContainer = PanelContainer.new()
	sv_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CITY_SV, 10, 1, 12, 10))
	body.add_child(sv_card)
	var sv_v: VBoxContainer = VBoxContainer.new()
	sv_v.add_theme_constant_override("separation", 6)
	sv_card.add_child(sv_v)
	var sv_info: Dictionary = SiliconValleySim.capsule_summary(state)
	sv_v.add_child(UiWidgets.make_label("硅谷双城据点与跨洋技术接力", 14, ThemeFactory.COL_CITY_SV, true))
	if not state.sv_opened:
		var q_sv: Dictionary = SiliconValleySim.sv_opening_quotes(state)
		var is_def_sv: bool = state.sv_open_mode == "deferred"
		var sv_desc_s: String = ("此前已暂缓入湾，现补开硅谷据点需 %s（含 3 月车库免租，同步开通北美节点）。" % ThemeFactory.fmt_compact_money(int(q_sv["later_cost"]))) if is_def_sv else ("2000-06 起可入驻硅谷（轻资产车库 %s / 重资产 %s，前 6 月免租，同步开通北美节点）。" % [
			ThemeFactory.fmt_compact_money(int(q_sv["garage_cost"])), ThemeFactory.fmt_compact_money(int(q_sv["heavy_cost"]))
		])
		var l_sv: Label = UiWidgets.make_label(sv_desc_s, 12, ThemeFactory.COL_TEXT_SUB)
		l_sv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv_v.add_child(l_sv)
		if state.year > 2000 or (state.year == 2000 and state.month >= 6):
			var sv_hb: HFlowContainer = HFlowContainer.new()
			sv_hb.add_theme_constant_override("h_separation", 8)
			sv_v.add_child(sv_hb)
			if is_def_sv:
				var b_lat: Button = Button.new()
				b_lat.text = "补开硅谷据点 (%s)" % ThemeFactory.fmt_compact_money(int(q_sv["later_cost"]))
				b_lat.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
				b_lat.mouse_filter = Control.MOUSE_FILTER_PASS
				b_lat.add_theme_font_size_override("font_size", 12)
				ThemeFactory.style_role_button(b_lat, "gold", 6)
				b_lat.pressed.connect(func() -> void: on_notify.call(SiliconValleySim.open_silicon_valley(state, data, "later"), "unlock"))
				sv_hb.add_child(b_lat)
			else:
				var b_gar: Button = Button.new()
				b_gar.text = "轻资产车库入湾 (%s)" % ThemeFactory.fmt_compact_money(int(q_sv["garage_cost"]))
				b_gar.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
				b_gar.mouse_filter = Control.MOUSE_FILTER_PASS
				b_gar.add_theme_font_size_override("font_size", 12)
				ThemeFactory.style_role_button(b_gar, "primary", 6)
				b_gar.pressed.connect(func() -> void: on_notify.call(SiliconValleySim.open_silicon_valley(state, data, "garage"), "unlock"))
				sv_hb.add_child(b_gar)
				var b_hvy: Button = Button.new()
				b_hvy.text = "重资产进驻 (%s · 12月免租+首蓝图免单)" % ThemeFactory.fmt_compact_money(int(q_sv["heavy_cost"]))
				b_hvy.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
				b_hvy.mouse_filter = Control.MOUSE_FILTER_PASS
				b_hvy.add_theme_font_size_override("font_size", 12)
				ThemeFactory.style_role_button(b_hvy, "gold", 6)
				b_hvy.pressed.connect(func() -> void: on_notify.call(SiliconValleySim.open_silicon_valley(state, data, "heavy"), "unlock"))
				sv_hb.add_child(b_hvy)
	else:
		sv_v.add_child(UiWidgets.make_label("已持湾区据点 %d 处 · 在研蓝图 %d · 待回传蓝图 %d · 已完成跨洋接力 %d 次" % [
			int(sv_info["sv_site_count"]), int(sv_info["active_blueprints"]), int(sv_info["ready_blueprints"]), state.sv_relay_launches
		], 12, ThemeFactory.COL_TEXT))
		var bp_hb: HFlowContainer = HFlowContainer.new()
		bp_hb.add_theme_constant_override("h_separation", 6)
		bp_hb.add_theme_constant_override("v_separation", 6)
		sv_v.add_child(bp_hb)
		for cid_bp in [0, 16, 17, 18, 19, 20]:
			var cat_bp: Dictionary = data.categories_by_id.get(cid_bp, {}) as Dictionary if data != null else {}
			if cat_bp.is_empty() or int(cat_bp.get("unlock_month", 0)) > state.turn_index:
				continue
			var q_bp: Dictionary = SiliconValleySim.estimate_blueprint_cost(state, data, cid_bp)
			var bp_tag: String = ""
			for ex_bp_v in state.sv_blueprints:
				var ex_bp: Dictionary = ex_bp_v as Dictionary
				if int(ex_bp.get("category_id", -1)) == cid_bp:
					bp_tag = " · 待回传" if bool(ex_bp.get("ready", false)) else " · 在研余%d月" % int(ex_bp.get("months_left", 1))
					break
			var cost_tag_bp: String = "免单券" if bool(q_bp.get("free_voucher", false)) else ThemeFactory.fmt_compact_money(int(q_bp["cost"]))
			var b_bp: Button = Button.new()
			b_bp.text = "蓝图·%s (%s%s)" % [String(cat_bp.get("name", "")).left(4), cost_tag_bp, bp_tag]
			b_bp.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(32))
			b_bp.mouse_filter = Control.MOUSE_FILTER_PASS
			b_bp.add_theme_font_size_override("font_size", 12)
			ThemeFactory.style_role_button(b_bp, "positive" if bp_tag == " · 待回传" else "neutral", 6)
			var cid_c: int = cid_bp
			b_bp.pressed.connect(func() -> void: on_notify.call(SiliconValleySim.start_sv_blueprint(state, data, cid_c), "unlock"))
			bp_hb.add_child(b_bp)

	# 3. 机构信任 T 与北美/香港挂牌状态卡
	var top_card: PanelContainer = PanelContainer.new()
	var frozen: bool = CapitalShortSim.is_financing_frozen(state)
	top_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SHORT_ALERT_SOFT if frozen else ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_SHORT_ALERT if frozen else ThemeFactory.COL_CARD_BORDER, 10, 1, 12, 10))
	body.add_child(top_card)
	var tv: VBoxContainer = VBoxContainer.new()
	tv.add_theme_constant_override("separation", 5)
	top_card.add_child(tv)
	var venue_map: Dictionary = {"": "未挂牌", "zgc": "境内挂牌", "na": "北美科技板", "dual": "北美 + 香港双地挂牌", "privatized": "已私有化摘牌"}
	var v_lbl: String = String(venue_map.get(state.listing_venue, "未挂牌"))
	var tau: float = CapitalShortSim.trust_multiplier(state.inst_trust)
	tv.add_child(UiWidgets.make_label("国际资本状态 · %s · 机构信任 T = %d（估值系数 %.2f×）" % [v_lbl, state.inst_trust, tau], 14, ThemeFactory.COL_BRAND_NAVY, true))
	var off_rem: int = maxi(0, state.offshore_setup_until - state.turn_index)
	var off_s: String = "已就绪" if state.offshore_structure else ("搭设中（余 %d 月）" % off_rem if off_rem > 0 else "未搭设")
	var sub_l: Label = UiWidgets.make_label("离岸架构：%s · 外部股比：%.1f%% / 45.0%%%s" % [off_s, state.ipo_external_equity_pct * 100.0, " · 融资冻结中（T < 35）" if frozen else ""], 12, ThemeFactory.COL_SHORT_ALERT if frozen else ThemeFactory.COL_TEXT_SUB)
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(sub_l)

	var act_row: HFlowContainer = HFlowContainer.new()
	act_row.add_theme_constant_override("h_separation", 8)
	tv.add_child(act_row)
	if not state.offshore_structure and off_rem <= 0:
		var b_off: Button = Button.new()
		b_off.text = "自筹搭设离岸架构（10月）"
		b_off.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
		b_off.mouse_filter = Control.MOUSE_FILTER_PASS
		b_off.add_theme_font_size_override("font_size", 12)
		ThemeFactory.style_role_button(b_off, "neutral", 6)
		b_off.pressed.connect(func() -> void: on_notify.call(CapitalShortSim.start_self_offshore_setup(state), "click"))
		act_row.add_child(b_off)
	var na_pv: Dictionary = CapitalShortSim.na_ipo_preview(state, data)
	var na_miss_line: String = ""
	if not bool(na_pv.get("already_na", false)):
		var b_na: Button = Button.new()
		b_na.text = "北美科技板敲钟（估 %s）" % ThemeFactory.fmt_compact_money(int(na_pv.get("valuation", 0)))
		b_na.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
		b_na.mouse_filter = Control.MOUSE_FILTER_PASS
		b_na.disabled = not bool(na_pv.get("eligible", false))
		if b_na.disabled:
			var miss: PackedStringArray = PackedStringArray()
			if not bool(na_pv.get("open", false)): miss.append("1999-07 后开放")
			if not bool(na_pv.get("ok_offshore", false)): miss.append("需先搭设离岸架构")
			if not bool(na_pv.get("ok_rep", false)): miss.append("声望需 >= 58")
			if not bool(na_pv.get("ok_prod", false)): miss.append("自研需 >= 2 款")
			if not bool(na_pv.get("ok_trust", false)): miss.append("机构信任或静默期受限")
			if not bool(na_pv.get("ok_eq", false)): miss.append("外部股比余量不足")
			na_miss_line = "北美挂牌待补条件：" + " · ".join(miss)
			b_na.tooltip_text = na_miss_line
		b_na.add_theme_font_size_override("font_size", 12)
		ThemeFactory.style_role_button(b_na, "primary", 6)
		b_na.pressed.connect(func() -> void: on_notify.call(CapitalShortSim.execute_na_ipo(state, data), "fanfare"))
		act_row.add_child(b_na)
	elif state.listing_venue == "na" and (state.year * 100 + state.month) >= 201911:
		var b_hk: Button = Button.new()
		b_hk.text = "香港主板二次上市"
		b_hk.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
		b_hk.mouse_filter = Control.MOUSE_FILTER_PASS
		b_hk.disabled = frozen
		b_hk.add_theme_font_size_override("font_size", 12)
		ThemeFactory.style_role_button(b_hk, "gold", 6)
		b_hk.pressed.connect(func() -> void: on_notify.call(CapitalShortSim.execute_hk_secondary_listing(state, data), "fanfare"))
		act_row.add_child(b_hk)
	if not na_miss_line.is_empty():
		var ml_na: Label = UiWidgets.make_label(na_miss_line, 12, ThemeFactory.COL_AMBER_HOVER)
		ml_na.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(ml_na)

	# 4. 5 项做空风险体检卡
	if state.listing_venue in ["na", "dual"]:
		var vuln: Dictionary = CapitalShortSim.assess_vulnerabilities(state, data)
		var at_risk: bool = bool(vuln.get("at_risk", false))
		var v_card: PanelContainer = PanelContainer.new()
		v_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARNING if at_risk else ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_GOLD_DARK if at_risk else ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 8))
		body.add_child(v_card)
		var vv: VBoxContainer = VBoxContainer.new()
		vv.add_theme_constant_override("separation", 4)
		v_card.add_child(vv)
		vv.add_child(UiWidgets.make_label("海外做空风险体检（命中 %d / 触发门槛 %d 项）" % [int(vuln["count"]), int(vuln["threshold"])], 13, ThemeFactory.COL_GOLD_DARK if at_risk else ThemeFactory.COL_BRAND_NAVY, true))
		for it_v in (vuln["items"] as Array):
			var it: Dictionary = it_v as Dictionary
			var hit: bool = bool(it["hit"])
			vv.add_child(UiWidgets.make_label("%s %s（当前 %s）" % ["[警戒]" if hit else "[安全]", String(it["label"]), String(it["val_str"])], 12, ThemeFactory.COL_SHORT_ALERT if hit else ThemeFactory.COL_TEXT_SUB))

	# 5. 三派战略 VC（已签展示履约/回购，未签展示明牌试算条）
	body.add_child(UiWidgets.make_label("砂丘路战略风投（单局限主投 1 家，共享 45% 外部股比上限）", 13, ThemeFactory.COL_BRAND_NAVY, true))
	if not state.strategic_vc.is_empty():
		var vc: Dictionary = state.strategic_vc
		var vc_card: PanelContainer = PanelContainer.new()
		vc_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_AGENCY, ThemeFactory.COL_CITY_ZGC, 8, 1, 10, 8))
		body.add_child(vc_card)
		var vcv: VBoxContainer = VBoxContainer.new()
		vcv.add_theme_constant_override("separation", 4)
		vc_card.add_child(vcv)
		var rem_vc: int = maxi(0, int(vc.get("due_turn", state.turn_index)) - state.turn_index)
		vcv.add_child(UiWidgets.make_label("已签约领投：%s（合伙人 %s · 股比 %.0f%%）" % [String(vc.get("name", "")), String(vc.get("partner", "")), float(vc.get("equity_pct", 0.06)) * 100.0], 13, ThemeFactory.COL_BRAND_NAVY, true))
		vcv.add_child(UiWidgets.make_label("状态：%s · 距回购触发余 %d 月 · 约定回购额 %s" % [String(vc.get("status", "active")), rem_vc, ThemeFactory.fmt_compact_money(int(vc.get("buyback_amount", 0)))], 12, ThemeFactory.COL_TEXT_SUB))
		if String(vc.get("status", "")) in ["active", "extended"]:
			var vc_row: HFlowContainer = HFlowContainer.new()
			vc_row.add_theme_constant_override("h_separation", 8)
			vcv.add_child(vc_row)
			var b_ret: Button = Button.new()
			b_ret.text = "现金回购退出 (%s)" % ThemeFactory.fmt_compact_money(int(vc.get("buyback_amount", 0)))
			b_ret.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
			b_ret.mouse_filter = Control.MOUSE_FILTER_PASS
			b_ret.add_theme_font_size_override("font_size", 12)
			ThemeFactory.style_role_button(b_ret, "neutral", 6)
			b_ret.pressed.connect(func() -> void: on_notify.call(CapitalShortSim.resolve_vc_buyback(state, "buyback"), "click"))
			vc_row.add_child(b_ret)
			if bool(vc.get("due_pending", false)) or rem_vc <= 6:
				var b_ext: Button = Button.new()
				b_ext.text = "让股延期 24 月"
				b_ext.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
				b_ext.mouse_filter = Control.MOUSE_FILTER_PASS
				b_ext.add_theme_font_size_override("font_size", 12)
				ThemeFactory.style_role_button(b_ext, "gold", 6)
				b_ext.pressed.connect(func() -> void: on_notify.call(CapitalShortSim.resolve_vc_buyback(state, "extend"), "click"))
				vc_row.add_child(b_ext)
	else:
		for vid in CapitalShortSim.VC_ORDER:
			var pv: Dictionary = CapitalShortSim.vc_term_sheet_preview(state, data, vid)
			var card: PanelContainer = PanelContainer.new()
			card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 8, 1, 10, 8))
			body.add_child(card)
			var cv: VBoxContainer = VBoxContainer.new()
			cv.add_theme_constant_override("separation", 4)
			card.add_child(cv)
			cv.add_child(UiWidgets.make_label("%s · %s · 招牌：%s" % [String(pv["name"]), String(pv["partner"]), String(pv["perk_title"])], 13, ThemeFactory.COL_BRAND_NAVY, true))
			var d1: Label = UiWidgets.make_label("融资 %s（让股 6%%，签后外部股比 %.1f%%）· %s" % [ThemeFactory.fmt_compact_money(int(pv["amount"])), float(pv["ext_after_pct"]), String(pv["perk_desc"])], 12, ThemeFactory.COL_TEXT)
			d1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cv.add_child(d1)
			var d2: Label = UiWidgets.make_label("回购明牌：%s 前未挂牌需回购 %s；融资后年增速须至少高 %d 个百分点才回本；签约后不可领纯自持 8 分。" % [String(pv["due_ym"]), ThemeFactory.fmt_compact_money(int(pv["buyback_amount"])), int(pv["hurdle_growth_pp"])], 12, ThemeFactory.COL_TEXT_SUB)
			d2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cv.add_child(d2)
			var b_sign: Button = Button.new()
			b_sign.text = "签约 %s" % String(pv["name"]) if bool(pv["can_sign"]) else String(pv["reason"])
			b_sign.disabled = not bool(pv["can_sign"])
			b_sign.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34))
			b_sign.mouse_filter = Control.MOUSE_FILTER_PASS
			b_sign.add_theme_font_size_override("font_size", 12)
			ThemeFactory.style_role_button(b_sign, "primary", 6)
			var vid_c: String = vid
			b_sign.pressed.connect(func() -> void: on_notify.call(CapitalShortSim.sign_strategic_vc(state, data, vid_c), "fanfare"))
			cv.add_child(b_sign)

	# 6. 常态私有化摘牌入口（仅非做空战期间开放，实时展示外部股本 1.10 倍要约总价，二次确认防误触）
	if state.listing_venue in ["na", "dual", "zgc"] and not bool(state.short_war.get("active", false)):
		var priv_pv: Dictionary = CapitalShortSim.privatize_delist_preview(state, data)
		var priv_cost: int = int(priv_pv.get("cost", 0))
		var priv_ok: bool = bool(priv_pv.get("can_afford", false))
		var p_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_WARM)
		body.add_child(p_card)
		var pv_box: VBoxContainer = VBoxContainer.new()
		pv_box.add_theme_constant_override("separation", 5)
		p_card.add_child(pv_box)
		var pl: Label = UiWidgets.make_label("私有化退市选项：按当前 %.1f%% 外部流通权益 1.10 倍全现金要约收购退市，预计要约总对价 %s（保留曾上市记录，不可反向领取纯自持分）。" % [
			float(priv_pv.get("ext_pct", state.ipo_external_equity_pct)) * 100.0,
			ThemeFactory.fmt_compact_money(priv_cost),
		], 12, ThemeFactory.COL_TEXT_SUB)
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pv_box.add_child(pl)
		var b_priv_n: Button = UiWidgets.make_confirm_action_button(
			("发起私有化摘牌 · 要约 %s" % ThemeFactory.fmt_compact_money(priv_cost)) if priv_ok else ("私有化要约需 %s（现金不足）" % ThemeFactory.fmt_compact_money(priv_cost)),
			"确认支出 %s 私有化退市?" % ThemeFactory.fmt_compact_money(priv_cost),
			func() -> void: on_notify.call(CapitalShortSim.privatize_delist(state, data), "warn"),
			"ghost_danger", 3.5, 34.0
		)
		b_priv_n.disabled = not priv_ok
		b_priv_n.mouse_filter = Control.MOUSE_FILTER_PASS
		pv_box.add_child(b_priv_n)

	V37DomesticWidgets.render_sv_extras(body, state, data, on_notify)
