class_name V38StrategyWidgets
extends RefCounted

# 《创业之路》v3.8.0 模块化策略交互组件（季度经营总纲 / 产品 SP 微迭代 / 跨境 ODM 全球代工）
# 严守零裸 Hex、字号 >= 12px、MOUSE_FILTER_PASS、价格按钮不截断、全类型注解。

static var _mandate_flash_id: String = ""
static var _sp_flash_prod_id: int = -1
static var _pending_confirm_mandate: String = ""


static func reset_view_state() -> void:
	_mandate_flash_id = ""
	_sp_flash_prod_id = -1
	_pending_confirm_mandate = ""


static func render_mandate_strip(parent: VBoxContainer, state: GameState, data: DataLoader, on_notify: Callable, compact: bool = false) -> void:
	if parent == null or state == null:
		return
	var cur_id: String = state.strategic_mandate if V38StrategySim.MANDATE_DEFS.has(state.strategic_mandate) else "balanced"
	var cur_def: Dictionary = V38StrategySim.MANDATE_DEFS[cur_id] as Dictionary
	var can_switch: bool = V38StrategySim.can_switch_mandate(state)
	var rec: Dictionary = V38StrategySim.recommend_mandate(state, data)
	var rec_id: String = String(rec.get("id", "balanced"))

	var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_MANDATE_BORDER, ThemeFactory.COL_MANDATE_BG, false, 11, 7 if compact else 9)
	card.name = "V38MandateStrip"
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5 if compact else 7)
	vb.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(vb)

	var hdr: HFlowContainer = _make_flow(8, 4)
	vb.add_child(hdr)
	var cur_icon: Texture2D = ThemeFactory.get_v38_icon(String(cur_def.get("icon_key", "mandate_balanced")))
	if cur_icon != null:
		hdr.add_child(_make_tex_rect(cur_icon, Vector2(20.0, 20.0), TextureRect.STRETCH_KEEP_ASPECT_CENTERED))

	hdr.add_child(_make_wrap_label("季度经营总纲 · %s" % String(cur_def.get("title", "均衡稳健")), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_MANDATE_BORDER, true, 160.0))
	hdr.add_child(_make_pill_label(
		"本季可调整" if can_switch else "本季已锁定（下季解锁）",
		ThemeFactory.COL_SP_BADGE_BG if can_switch else ThemeFactory.COL_AMBER_SOFT,
		ThemeFactory.COL_SP_BADGE_FG if can_switch else ThemeFactory.COL_AMBER_HOVER
	))

	vb.add_child(_make_wrap_label("收益：%s" % String(cur_def.get("pros_text", "")), ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK, true))
	var cons_col: Color = ThemeFactory.COL_AMBER_HOVER if cur_id != "balanced" else ThemeFactory.COL_TEXT_SUB
	vb.add_child(_make_wrap_label("代价：%s  |  %s建言：%s" % [String(cur_def.get("cons_text", "")), String(rec.get("speaker", "COO")), String(rec.get("reason", ""))], ThemeFactory.FONT_META, cons_col))

	var opts_flow: HFlowContainer = _make_flow(6, 6)
	vb.add_child(opts_flow)
	for mid_v in V38StrategySim.MANDATE_ORDER:
		var mid: String = String(mid_v)
		var mdef: Dictionary = V38StrategySim.MANDATE_DEFS[mid] as Dictionary
		var is_cur: bool = (mid == cur_id)
		var chk: Dictionary = V38StrategySim.is_mandate_unlocked(state, mid)
		var unlocked: bool = bool(chk.get("unlocked", false))
		var is_rec: bool = (mid == rec_id and not is_cur)

		var btn: Button = Button.new()
		btn.name = "MandateBtn_" + mid
		var is_pending: bool = (mid == _pending_confirm_mandate and not is_cur and unlocked and can_switch)
		btn.text = ("%s%s" % ["✓  " if is_cur else ("确认切至 " if is_pending else ("★ " if is_rec else "")), String(mdef.get("title", mid))])
		_apply_btn_icon(btn, ThemeFactory.get_v38_icon(String(mdef.get("icon_key", ""))))
		btn.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(32.0))
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(ThemeFactory.FONT_META))
		btn.tooltip_text = "%s\n收益：%s\n代价：%s%s" % [
			String(mdef.get("title", "")), String(mdef.get("pros_text", "")), String(mdef.get("cons_text", "")),
			("\n未解锁：%s" % String(chk.get("reason", ""))) if not unlocked else ("" if can_switch else "\n本季度已调整，下季度初自动解锁"),
		]
		if is_cur:
			_style_tinted_icon_button(btn, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY, ThemeFactory.COL_AGENCY_DARK)
		elif is_pending:
			_style_tinted_icon_button(btn, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD_DARK, ThemeFactory.COL_AMBER_HOVER)
			UiWidgets.attach_button_juice(btn)
		elif not unlocked or not can_switch:
			btn.disabled = true
			ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_MUTED, 8)
		else:
			ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_MANDATE_BORDER, 8)
			UiWidgets.attach_button_juice(btn)

		var mid_cap: String = mid
		btn.pressed.connect(func() -> void:
			if is_cur or not unlocked or not can_switch:
				return
			if _pending_confirm_mandate != mid_cap:
				_pending_confirm_mandate = mid_cap
				if on_notify.is_valid():
					on_notify.call({"ok": true, "msg": "再次点击【%s】或下方确认按钮即可切换并锁定本季度经营总纲。" % String(mdef.get("title", mid_cap))}, "click")
				else:
					AudioSynth.play_ui("click")
				return
			_pending_confirm_mandate = ""
			var res: Dictionary = V38StrategySim.set_strategic_mandate(state, mid_cap)
			var ok: bool = bool(res.get("ok", false))
			if ok:
				_mandate_flash_id = mid_cap
			if on_notify.is_valid():
				on_notify.call(res, "stamp" if ok else "alert")
			else:
				AudioSynth.play_ui("stamp" if ok else "alert")
		, CONNECT_DEFERRED)
		opts_flow.add_child(btn)

	if not _pending_confirm_mandate.is_empty() and can_switch and V38StrategySim.MANDATE_DEFS.has(_pending_confirm_mandate) and _pending_confirm_mandate != cur_id and bool(V38StrategySim.is_mandate_unlocked(state, _pending_confirm_mandate).get("unlocked", false)):
		var pend_id: String = _pending_confirm_mandate
		var pdef: Dictionary = V38StrategySim.MANDATE_DEFS[pend_id] as Dictionary
		var cf_bar: PanelContainer = _make_panel_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_WARNING_BORDER, 8, 9, 5)
		vb.add_child(cf_bar)
		var cf_flow: HFlowContainer = _make_flow(8, 4)
		cf_bar.add_child(cf_flow)
		cf_flow.add_child(_make_wrap_label("即将切至【%s】并锁定至本季末 · 收益：%s" % [String(pdef.get("title", "")), String(pdef.get("pros_text", ""))], ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER, true, 200.0))
		var b_ok: Button = Button.new()
		b_ok.name = "MandateConfirmBtn"
		b_ok.text = "确认锁定"
		b_ok.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(30.0))
		b_ok.mouse_filter = Control.MOUSE_FILTER_PASS
		b_ok.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(ThemeFactory.FONT_META))
		ThemeFactory.style_role_button(b_ok, "positive", 7)
		b_ok.pressed.connect(func() -> void:
			_pending_confirm_mandate = ""
			var res_c: Dictionary = V38StrategySim.set_strategic_mandate(state, pend_id)
			var ok_c: bool = bool(res_c.get("ok", false))
			if ok_c:
				_mandate_flash_id = pend_id
			if on_notify.is_valid():
				on_notify.call(res_c, "stamp" if ok_c else "alert")
			else:
				AudioSynth.play_ui("stamp" if ok_c else "alert")
		, CONNECT_DEFERRED)
		cf_flow.add_child(b_ok)
		var b_cancel: Button = Button.new()
		b_cancel.name = "MandateCancelBtn"
		b_cancel.text = "取消"
		b_cancel.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(30.0))
		b_cancel.mouse_filter = Control.MOUSE_FILTER_PASS
		b_cancel.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(ThemeFactory.FONT_META))
		ThemeFactory.style_ghost_button(b_cancel, ThemeFactory.COL_TEXT_SUB, 7)
		b_cancel.pressed.connect(func() -> void:
			_pending_confirm_mandate = ""
			if on_notify.is_valid():
				on_notify.call({"ok": true, "msg": "已取消切换季度经营总纲。"}, "click")
		, CONNECT_DEFERRED)
		cf_flow.add_child(b_cancel)

	if _mandate_flash_id == cur_id:
		_mandate_flash_id = ""
		_pulse_panel_flash(card, GameFeelConfig.MANDATE_PULSE_DURATION)


static func render_sp_patch_row(parent: VBoxContainer, state: GameState, data: DataLoader, prod: Dictionary, on_notify: Callable) -> void:
	if parent == null or state == null or prod.is_empty():
		return
	var oid: int = int(prod.get("id", -1))
	var cur_ver_lbl: String = "V%d.%d" % [maxi(1, int(prod.get("version", 1))), V38StrategySim.effective_sp_count(prod)]
	var pv: Dictionary = V38StrategySim.sp_preview(state, data, prod)
	var life_bonus: int = clampi(int(prod.get("sp_life_bonus", 0)), 0, V38StrategySim.SP_LIFE_MAX)

	var row_box: PanelContainer = _make_panel_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 8, 9, 6)
	row_box.name = "V38SpPatchRow_%d" % oid
	parent.add_child(row_box)

	var flow: HFlowContainer = _make_flow(8, 6)
	row_box.add_child(flow)
	flow.add_child(_make_pill_label(cur_ver_lbl, ThemeFactory.COL_SP_BADGE_BG, ThemeFactory.COL_SP_BADGE_FG))
	if bool(prod.get("sv_joint_signed", false)):
		flow.add_child(_make_pill_label("中关村×硅谷联合署名", ThemeFactory.COL_CITY_SV_SOFT, ThemeFactory.COL_CITY_SV))

	var status_s: String = "微迭代延寿 +%d/%d月%s" % [life_bonus, V38StrategySim.SP_LIFE_MAX, " · 持免费 SP 券" if bool(pv.get("used_voucher", false)) else ""]
	var info_l: Label = _make_wrap_label(status_s, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, false, 150.0)
	info_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flow.add_child(info_l)

	var btn: Button = Button.new()
	btn.name = "SpPatchBtn_%d" % oid
	btn.clip_text = false
	btn.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(30.0))
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(ThemeFactory.FONT_META))
	_apply_btn_icon(btn, ThemeFactory.get_v38_icon("sp_patch"))

	if bool(pv.get("eligible", false)):
		var cost: int = int(pv.get("cost", 0))
		btn.text = "SP %s · %s" % [String(pv.get("version_label", "V1.1")), "免费券" if cost <= 0 else ThemeFactory.fmt_compact_money(cost)]
		btn.tooltip_text = "推送 %s 微迭代：评分 +%d（→%d）、隐患降至 %d%%、热度 +14、寿命 +%d 月（6 个月冷却）" % [
			String(pv.get("version_label", "V1.1")), int(pv.get("score_gain", 0)),
			int(pv.get("new_score", 70)), int(pv.get("new_bug_risk", 0)), int(pv.get("life_left_add", 0)),
		]
		_style_tinted_icon_button(btn, ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_GREEN_DARK, ThemeFactory.COL_GREEN_DARK)
		UiWidgets.apply_affordability(btn, state.cash, cost)
		UiWidgets.attach_button_juice(btn)
		btn.pressed.connect(func() -> void:
			var res: Dictionary = V38StrategySim.release_service_pack(state, data, oid)
			var ok: bool = bool(res.get("ok", false))
			var sfx: String = ("unlock" if bool(res.get("crossed_premium", false)) else "spark") if ok else "alert"
			if ok:
				_sp_flash_prod_id = oid
			if on_notify.is_valid():
				on_notify.call(res, sfx)
			else:
				AudioSynth.play_ui(sfx)
		, CONNECT_DEFERRED)
	else:
		var cd_left: int = int(pv.get("cooldown_left", 0))
		var is_grace: bool = bool(pv.get("is_launch_grace", false))
		btn.text = ("新品稳定期 (余 %d 月)" % cd_left) if (is_grace and cd_left > 0) else (("SP 冷却 (余 %d 月)" % cd_left) if cd_left > 0 else "SP 不可用")
		btn.tooltip_text = String(pv.get("reason", "当前不可推送 SP 补丁。"))
		btn.disabled = true
		ThemeFactory.style_ghost_button(btn, ThemeFactory.COL_MUTED, 7)
	flow.add_child(btn)

	if _sp_flash_prod_id == oid:
		_sp_flash_prod_id = -1
		_pulse_panel_flash(row_box, GameFeelConfig.SP_FLASH_DURATION)


static func render_global_odm_section(parent: VBoxContainer, state: GameState, _data: DataLoader, on_notify: Callable) -> void:
	if parent == null or state == null:
		return
	var unlocked: bool = V38StrategySim.odm_unlocked(state)
	var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_ODM_ACCENT, ThemeFactory.COL_ODM_SOFT, false, 12, 9)
	card.name = "V38GlobalOdmSection"
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	vb.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(vb)

	var hdr: HFlowContainer = _make_flow(8, 4)
	vb.add_child(hdr)
	var odm_ic: Texture2D = ThemeFactory.get_v38_icon("odm_export")
	if odm_ic != null:
		hdr.add_child(_make_tex_rect(odm_ic, Vector2(20.0, 20.0), TextureRect.STRETCH_KEEP_ASPECT_CENTERED))
	hdr.add_child(_make_wrap_label("跨境 ODM 全球代工", ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_BRAND_NAVY, true, 160.0))
	hdr.add_child(_make_pill_label("履约 %d/2 · 已结案 %d 单" % [state.global_odm_active.size(), state.odm_contracts_completed], ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_ODM_ACCENT))

	if not unlocked and state.global_odm_active.is_empty():
		vb.add_child(_make_wrap_label("1996 年起、拥有自有工厂且开通 ≥ 1 个海外出口节点后开启跨境 ODM 全球代工，可将工厂良率直接转化为多月稳定加工费。", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB))
		return

	for c_v in state.global_odm_active:
		var c: Dictionary = c_v as Dictionary
		var dur: int = maxi(1, int(c.get("duration_months", 4)))
		var done: int = clampi(int(c.get("months_done", 0)), 0, dur)
		var units: int = int(c.get("monthly_units", 0))
		var missed: int = int(c.get("missed_months", 0))
		var act_box: PanelContainer = _make_panel_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_RED if missed > 0 else ThemeFactory.COL_PRIMARY, 8, 10, 7)
		vb.add_child(act_box)
		var av: VBoxContainer = VBoxContainer.new()
		av.add_theme_constant_override("separation", 4)
		av.mouse_filter = Control.MOUSE_FILTER_PASS
		act_box.add_child(av)
		var ah: HFlowContainer = _make_flow(6, 4)
		av.add_child(ah)
		ah.add_child(_make_pill_label(String(c.get("node_name", "海外")), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
		ah.add_child(_make_wrap_label("%s · %s" % [String(c.get("company_name", "")), String(c.get("item_name", "ODM 专线"))], ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT, true, 180.0))

		var pb: ProgressBar = ProgressBar.new()
		pb.min_value = 0.0
		pb.max_value = float(dur)
		pb.value = float(done)
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0.0, 7.0)
		pb.mouse_filter = Control.MOUSE_FILTER_PASS
		pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY, Color(0, 0, 0, 0), 4, 0, 0, 0))
		av.add_child(pb)

		av.add_child(_make_wrap_label("已交 %d/%d 月 · 月预留产能 %d 台 · 月净利 %s · 缺产违约金 %s" % [
			done, dur, units, ThemeFactory.fmt_compact_money(int(c.get("monthly_net", 0))), ThemeFactory.fmt_compact_money(int(c.get("penalty_fee", 0)))
		], ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK, true))
		if missed > 0:
			av.add_child(_make_wrap_label("上月工厂可用产能不足已扣罚违约金，本月请保留 ≥ %d 台空闲产能以免解约。" % units, ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK, true))

	if state.global_odm_offers.is_empty():
		vb.add_child(_make_wrap_label("当前暂无待签跨境 ODM 报价单，推进下月或下季初将自动接洽已开出口节点的海外买方。", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB))
		return

	var tot_cap: int = EstateSim.total_factory_capacity(state)
	var reserved: int = FactorySim.odm_reserved_capacity(state)
	var free_now: int = FactorySim.available_capacity(state)
	var lab_cnt: int = int(TalentSim.room_power(state, "lab").get("count", 0))
	var qc_cap: int = lab_cnt * maxi(350, int(round(350.0 * EstateSim.era_factory_capacity_scale(state.year))))

	var offers_flow: HFlowContainer = _make_flow(8, 8)
	vb.add_child(offers_flow)
	for off_v in state.global_odm_offers:
		var off: Dictionary = off_v as Dictionary
		var oid: int = int(off.get("id", -1))
		var req_y: int = int(off.get("req_yield", 0))
		var req_r: int = int(off.get("req_rep", 0))
		var m_units: int = int(off.get("monthly_units", 0))
		var m_net: int = int(off.get("monthly_net", 0))

		var o_card: PanelContainer = _make_panel_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 8, 10, 8)
		o_card.custom_minimum_size = Vector2(280.0, 0.0)
		offers_flow.add_child(o_card)
		var ov: VBoxContainer = VBoxContainer.new()
		ov.add_theme_constant_override("separation", 5)
		ov.mouse_filter = Control.MOUSE_FILTER_PASS
		o_card.add_child(ov)
		ov.add_child(_make_wrap_label("%s · %s（%s）" % [String(off.get("company_name", "")), String(off.get("item_name", "")), String(off.get("node_name", ""))], ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT, true))
		ov.add_child(_make_wrap_label("协议 %d 月 · 月交付 %d 台 · 门槛 良率Lv.%d / 声望%d · 违约金 %s" % [
			int(off.get("duration_months", 4)), m_units, req_y, req_r, ThemeFactory.fmt_compact_money(int(off.get("penalty_fee", 0)))
		], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB))

		var b_acc: Button = Button.new()
		b_acc.name = "OdmAcceptBtn_%d" % oid
		b_acc.clip_text = false
		b_acc.custom_minimum_size = Vector2(0.0, ThemeFactory.eff_btn_height(32.0))
		b_acc.mouse_filter = Control.MOUSE_FILTER_PASS
		b_acc.add_theme_font_size_override("font_size", ThemeFactory.eff_font_size(ThemeFactory.FONT_META))
		b_acc.text = "签约 ODM · 月净利 %s" % ThemeFactory.fmt_compact_money(m_net)

		var reason_dis: String = ""
		if state.global_odm_active.size() >= 2:
			reason_dis = "同时最多履约 2 份跨境 ODM 合同"
		elif lab_cnt <= 0:
			reason_dis = "须在研发室配置至少 1 名工程师把关品控"
		elif state.factory_yield_level < req_y:
			reason_dis = "需工厂工艺良率达到 Lv.%d" % req_y
		elif state.reputation < req_r:
			reason_dis = "需企业声望达到 %d" % req_r
		elif reserved + m_units > qc_cap:
			reason_dis = "研发室品控上限 %d 台/月，请增聘研发工程师" % qc_cap
		elif reserved + m_units > int(floor(float(tot_cap) * 0.85)):
			reason_dis = "月度预留产能合计不可超过自有产能 85%%"
		elif free_now < m_units:
			reason_dis = "本月空闲产能仅 %d 台（需 %d 台），下月可签" % [free_now, m_units]

		if reason_dis.is_empty():
			ThemeFactory.style_role_button(b_acc, "positive", 7)
			UiWidgets.attach_button_juice(b_acc)
			b_acc.tooltip_text = "签约后每月结算前预留 %d 台产能并入账 %s" % [m_units, ThemeFactory.fmt_compact_money(m_net)]
			b_acc.pressed.connect(func() -> void:
				var res: Dictionary = V38StrategySim.accept_global_odm(state, oid)
				var ok: bool = bool(res.get("ok", false))
				if on_notify.is_valid():
					on_notify.call(res, "gavel" if ok else "alert")
				else:
					AudioSynth.play_ui("gavel" if ok else "alert")
			, CONNECT_DEFERRED)
		else:
			b_acc.disabled = true
			b_acc.tooltip_text = reason_dis
			ThemeFactory.style_ghost_button(b_acc, ThemeFactory.COL_MUTED, 7)
		ov.add_child(b_acc)


static func _make_flow(h_sep: int, v_sep: int) -> HFlowContainer:
	var fl: HFlowContainer = HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", h_sep)
	fl.add_theme_constant_override("v_separation", v_sep)
	fl.mouse_filter = Control.MOUSE_FILTER_PASS
	return fl


static func _make_wrap_label(text: String, font_sz: int, col: Color, bold: bool = false, min_w: float = 0.0) -> Label:
	var l: Label = UiWidgets.make_label(text, font_sz, col, bold)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if min_w > 0.0:
		l.custom_minimum_size.x = min_w
	return l


static func _style_tinted_icon_button(btn: Button, bg: Color, border: Color, fg: Color) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", ThemeFactory.get_bold_font())
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_stylebox_override("normal", ThemeFactory.make_box(bg, border, 8, 2, 10, 4))
	btn.add_theme_stylebox_override("hover", ThemeFactory.make_box(bg.darkened(0.05), border, 8, 2, 10, 4))
	btn.add_theme_stylebox_override("pressed", ThemeFactory.make_box(bg.darkened(0.10), border, 8, 2, 10, 4))


static func _make_tex_rect(tex: Texture2D, min_sz: Vector2, smode: TextureRect.StretchMode) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = smode
	tr.custom_minimum_size = min_sz
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func _make_panel_box(bg: Color, border: Color, rad: int, px: int, py: int) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, border, rad, 1, px, py))
	return pc


static func _apply_btn_icon(btn: Button, tex: Texture2D) -> void:
	if tex != null:
		btn.icon = tex
		btn.add_theme_constant_override("icon_max_width", 18)
		btn.add_theme_constant_override("h_separation", 5)


static func _make_pill_label(text: String, bg: Color, fg: Color) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	var hairline: Color = Color(fg.r, fg.g, fg.b, 0.26) if bg.get_luminance() > 0.65 else bg.darkened(0.18)
	pc.add_theme_stylebox_override("panel", ThemeFactory.make_box(bg, hairline, 9, 1, 9, 2))
	var l: Label = UiWidgets.make_label(text, ThemeFactory.FONT_META, fg, true)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(l)
	return pc


static func _pulse_panel_flash(target: Control, duration: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var dur: float = maxf(0.08, duration)
	target.modulate = Color(1.06, 1.06, 1.02, 1.0)
	var tw: Tween = target.create_tween()
	tw.tween_property(target, "modulate", Color.WHITE, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

static func render_doctrine_card(body: VBoxContainer, state: GameState) -> void:
	# 战略流派长期修正卡片：从 ProgressionSim.doctrine_summary 读取，避免 UI 另写数值。
	var ds: Dictionary = ProgressionSim.doctrine_summary(state)
	var card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_TEAL, ThemeFactory.COL_SURFACE)
	body.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)
	vb.add_child(UiWidgets.make_section_header(String(ds.get("title", "战略流派")), "长期生效：影响硬件成本、销量、产能、门店容量、IPO/研发/分红；身世亲和会放大部分加成"))
	for ln_v in ds.get("lines", []):
		var lb: Label = UiWidgets.make_label("• " + String(ln_v), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(lb)
