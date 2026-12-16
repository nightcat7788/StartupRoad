class_name RivalryIndustryView
extends RefCounted

# 商战中心「标准与洗牌」子视图（A1-a 行业标准之战 / A1-b 技术断崖转型 / A1-c 资本寒冬 6 折抄底）


static func render(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable = Callable(),
	ma_open: bool = false
) -> void:
	var sum: Dictionary = IndustrySim.active_summary(state)
	var held_active: int = int(sum.get("standards_active_count", 0))
	var monthly_roy: int = int(sum.get("monthly_std_royalty", 0))
	var cliff_succ: int = int(sum.get("cliff_success_count", 0))
	var active_cliffs: int = int(sum.get("active_cliff_count", 0))
	var dist_cnt: int = int(sum.get("distressed_count", 0))

	box.add_child(UiWidgets.make_metric_triplet_bay([
		{
			"label": "已持行业标准",
			"value": "%d 项生效" % held_active,
			"sub": "月授权 %s" % ThemeFactory.fmt_compact_money(monthly_roy) if monthly_roy > 0 else "累计持标 %d 项" % int(sum.get("standards_held_count", 0)),
			"color": ThemeFactory.COL_PRIMARY if held_active > 0 else ThemeFactory.COL_TEXT,
		},
		{
			"label": "技术断崖转型",
			"value": "%d 次成功" % cliff_succ,
			"sub": "进行中 %d 项" % active_cliffs if active_cliffs > 0 else "跨品类继承口碑",
			"color": ThemeFactory.COL_AGENCY if (cliff_succ > 0 or active_cliffs > 0) else ThemeFactory.COL_TEXT,
		},
		{
			"label": "寒冬待购窗口",
			"value": "%d 家特惠" % dist_cnt,
			"sub": "6 折逆周期抄底" if dist_cnt > 0 else "2001/2008/2015/2022 触发",
			"color": ThemeFactory.COL_AMBER_HOVER if dist_cnt > 0 else ThemeFactory.COL_MUTED,
		},
	], true))

	_render_standards_section(box, state, data, sum)
	_render_cliff_section(box, state, data)
	_render_winter_section(box, state, data, on_tab, ma_open)


static func _cat_names(data: DataLoader, cats: Array) -> String:
	var out: PackedStringArray = PackedStringArray()
	for cid_v in cats:
		var cid: int = int(cid_v)
		var c: Dictionary = data.categories_by_id.get(cid, {}) if data != null else {}
		var nm: String = String(c.get("name", "赛道#%d" % cid))
		out.append(nm.split("/")[0].strip_edges())
	return " / ".join(out)


static func _render_standards_section(box: VBoxContainer, state: GameState, data: DataLoader, sum: Dictionary) -> void:
	box.add_child(UiWidgets.make_section_header(
		"行业标准之战与持标授权（Standards War）",
		"1997 / 2003 / 2012 / 2019 四次定标窗口：胜方持标 96 月抽友商 4% 标准授权费 + 竞争力 +6%，败方受罚 24–36 月"
	))
	var active_war: Dictionary = sum.get("active_war", {}) as Dictionary
	var held: Array = IndustrySim.get_standards_held(state)
	var wars: Array = IndustrySim.get_standard_wars(state)

	if not active_war.is_empty():
		var share_pct: int = clampi(int(round(float(active_war.get("share", 0.0)) * 100.0)), 0, 100)
		var rem_m: int = maxi(0, int(active_war.get("end_turn", state.turn_index)) - state.turn_index)
		var bar_col: Color = ThemeFactory.COL_PRIMARY if share_pct >= 55 else (ThemeFactory.COL_RED if share_pct <= 40 else ThemeFactory.COL_AMBER)
		var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(bar_col, ThemeFactory.COL_SURFACE_RAISED, false, 12, 10)
		box.add_child(card)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var hdr: HBoxContainer = HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 8)
		vb.add_child(hdr)
		var ttl: Label = UiWidgets.make_label("🔥 进行中 · %s" % String(active_war.get("name", "行业标准")), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ttl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hdr.add_child(ttl)
		var mode_s: String = "联盟基金" if String(active_war.get("mode", "")) == "fund" else "专利结盟"
		hdr.add_child(UiWidgets.make_badge(mode_s, ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))
		hdr.add_child(UiWidgets.make_badge("剩 %d 月定标" % rem_m, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))

		var cats_l: Label = UiWidgets.make_label("竞争赛道：%s · 我方积分 %.1f vs 对手 %.1f（≥55%% 必胜 / ≤40%% 必败）" % [
			_cat_names(data, active_war.get("cats", []) as Array),
			float(active_war.get("p_score", 0.0)),
			float(active_war.get("r_score", 0.0)),
		], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		cats_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(cats_l)

		var bar_row: HBoxContainer = HBoxContainer.new()
		bar_row.add_theme_constant_override("separation", 8)
		vb.add_child(bar_row)
		bar_row.add_child(UiWidgets.make_label("实时份额", ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true))
		var pb: ProgressBar = ProgressBar.new()
		pb.max_value = 100.0
		pb.value = float(share_pct)
		pb.show_percentage = false
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 12)
		pb.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 6, 1, 0, 0))
		pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(bar_col, bar_col, 6, 0, 0, 0))
		bar_row.add_child(pb)
		bar_row.add_child(UiWidgets.make_label("%d%%" % share_pct, ThemeFactory.FONT_BODY, bar_col, true))

	for w_v in wars:
		var w: Dictionary = w_v as Dictionary
		if String(w.get("status", "")) == "lost" and int(w.get("loser_until", -1)) >= state.turn_index:
			var pen_m: int = int(w.get("loser_until", 0)) - state.turn_index
			var pc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
			box.add_child(pc)
			var pl: Label = UiWidgets.make_label("⚠ 标准失利承压【%s】：需缴纳 2%% 营收授权费（剩 %d 月），相关赛道需求受压。" % [
				String(w.get("name", "行业标准")), pen_m
			], ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK, true)
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pc.add_child(pl)

	if not held.is_empty():
		for sh_v in held:
			var sh: Dictionary = sh_v as Dictionary
			var until_t: int = int(sh.get("until_turn", -1))
			var is_act: bool = until_t >= state.turn_index
			var sc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY if is_act else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_SAGE if is_act else ThemeFactory.COL_SURFACE)
			box.add_child(sc)
			var shb: HBoxContainer = HBoxContainer.new()
			shb.add_theme_constant_override("separation", 10)
			sc.add_child(shb)
			var svb: VBoxContainer = VBoxContainer.new()
			svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			svb.add_theme_constant_override("separation", 2)
			shb.add_child(svb)
			svb.add_child(UiWidgets.make_label("★ 持标 · %s" % String(sh.get("name", "行业标准")), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true))
			var s_sub: Label = UiWidgets.make_label("覆盖赛道：%s · 上月授权费 %s · 竞争力 +6%%" % [
				_cat_names(data, sh.get("cats", []) as Array),
				ThemeFactory.fmt_compact_money(int(sh.get("last_monthly_royalty", 0))),
			], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
			s_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			svb.add_child(s_sub)
			var badge_txt: String = ("生效中 · 剩%d月" % maxi(0, until_t - state.turn_index)) if is_act else "历史持标(已届满)"
			shb.add_child(UiWidgets.make_badge(badge_txt, ThemeFactory.COL_PRIMARY_SOFT if is_act else ThemeFactory.COL_SURFACE_SOFT, ThemeFactory.COL_PRIMARY if is_act else ThemeFactory.COL_MUTED))
	elif active_war.is_empty():
		box.add_child(UiWidgets.make_empty_state(
			"当前暂无进行中或已持有的行业标准",
			"进入 1997 / 2003 / 2012 / 2019 年标准窗口后将弹出定标抉择；提前研发相关赛道精品并与友商结盟可显著拉高胜率。",
			"rivalry"
		))


static func _render_cliff_section(box: VBoxContainer, state: GameState, data: DataLoader) -> void:
	box.add_child(UiWidgets.make_section_header(
		"技术断崖与代际转型（Tech Cliff）",
		"传统硬件进入退潮巅峰时触发：可选择顺势收割、押注继任赛道继承口碑，或 85 折并购继任赛道头部友商"
	))
	var cliffs: Dictionary = IndustrySim.get_cliff_decisions(state)
	if cliffs.is_empty():
		box.add_child(UiWidgets.make_empty_state(
			"暂未触发技术断崖抉择",
			"当汉卡(1994)、软驱(2002)、Modem(2004)、声网卡(2007)、光驱(2010) 步入退潮巅峰且我方有在售主力产品时将自动触发。"
		))
		return
	for ck_v in cliffs.keys():
		var ck: String = String(ck_v)
		var cd: Dictionary = cliffs[ck] as Dictionary
		var old_c: Dictionary = data.categories_by_id.get(int(ck), {}) if data != null else {}
		var succ_c: Dictionary = data.categories_by_id.get(int(cd.get("successor_id", -1)), {}) if data != null else {}
		var old_nm: String = String(old_c.get("name", "旧赛道")).split("/")[0]
		var succ_nm: String = String(succ_c.get("name", "继任赛道")).split("/")[0]
		var ch_idx: int = int(cd.get("choice", 0))
		var ch_txt: String = "顺势收割 (+10%价格容忍)" if ch_idx == 0 else ("押注继任 (+20%研速/跨品继承)" if ch_idx == 1 else "85折并购领头羊")
		var resolved: bool = bool(cd.get("resolved", false))
		var success: bool = bool(cd.get("success", false))
		var win_s: int = int(cd.get("window_start", maxi(int(cd.get("trigger_turn", 0)), int(succ_c.get("unlock_month", 0)))))
		var rem_m: int = maxi(0, win_s + IndustrySim.CLIFF_SUCCESS_WINDOW - state.turn_index)
		var acc_c: Color = ThemeFactory.COL_PRIMARY if success else (ThemeFactory.COL_MUTED if resolved else ThemeFactory.COL_AGENCY)
		var cc: PanelContainer = UiWidgets.make_card(acc_c, ThemeFactory.COL_SURFACE_SAGE if success else ThemeFactory.COL_SURFACE)
		box.add_child(cc)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		cc.add_child(hb)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)
		vb.add_child(UiWidgets.make_label("%s → %s · %s" % [old_nm, succ_nm, ch_txt], ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true))
		var sub_s: String = "已在 24 个月内推出 ≥75 分继任自研，生态转型成功！" if success else ("24 个月转型窗口已结束" if resolved else "24 个月内上市 ≥75 分【%s】自研即可完成转型（剩 %d 月）" % [succ_nm, rem_m])
		var sub_l: Label = UiWidgets.make_label(sub_s, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(sub_l)
		var st_badge: String = "✓ 转型成功" if success else ("已结束" if resolved else "冲刺中 · 剩%d月" % rem_m)
		hb.add_child(UiWidgets.make_badge(st_badge, ThemeFactory.COL_PRIMARY_SOFT if success else ThemeFactory.COL_AGENCY_SOFT, acc_c))


static func _render_winter_section(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	ma_open: bool
) -> void:
	box.add_child(UiWidgets.make_section_header(
		"资本寒冬洗牌与特惠并购名单（Capital Winter）",
		"2001 / 2008 / 2015 / 2022 寒冬年 3 月弱势友商 6 折待售（6 月有效）；断崖并购目标享 85 折"
	))
	if IndustrySim.get_winter_credit_penalty_year(state) == state.year:
		var wc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
		box.add_child(wc)
		var wl: Label = UiWidgets.make_label("⚠ 寒冬授信收缩：本年度寒冬压力测试现金不足 6 月固定支出，%d 年银行授信额度暂收紧 -30%%。" % state.year, ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK, true)
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wc.add_child(wl)

	var distressed: Dictionary = IndustrySim.get_winter_distressed_rivals(state)
	var cliff_disc: Dictionary = IndustrySim.get_cliff_buyout_discounts(state)
	var targets: Array = []
	for rv_v in RivalAiSim.active_rivals(state):
		var rv: Dictionary = rv_v as Dictionary
		var rvid: int = int(rv.get("id", -1))
		var rk: String = str(rvid)
		var w_until: int = int(distressed.get(rk, -1))
		var c_until: int = int(cliff_disc.get(rk, -1))
		if w_until >= state.turn_index or c_until >= state.turn_index:
			targets.append({"rv": rv, "w_until": w_until, "c_until": c_until})

	if targets.is_empty():
		box.add_child(UiWidgets.make_empty_state(
			"当前暂无寒冬 6 折或断崖 85 折待售友商",
			"留足 ≥6 个月固定支出的现金储备，在 2001 / 2008 / 2015 / 2022 年资本寒冬中即可 6 折逆周期抄底濒危友商！"
		))
		return

	for item_v in targets:
		var item: Dictionary = item_v as Dictionary
		var rv: Dictionary = item["rv"] as Dictionary
		var rvid: int = int(rv.get("id", -1))
		var w_until: int = int(item["w_until"])
		var c_until: int = int(item["c_until"])
		var is_w: bool = w_until >= state.turn_index
		var rem_m: int = maxi(0, (w_until if is_w else c_until) - state.turn_index)
		var pv: Dictionary = RivalrySim.ma_buyout_preview(state, data, rvid)
		var price_s: String = ThemeFactory.fmt_compact_money(int(pv.get("buyout_price", 0))) if bool(pv.get("ok", false)) else "待估"
		var rc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER_HOVER if is_w else ThemeFactory.COL_AGENCY, ThemeFactory.COL_SURFACE_WARM)
		box.add_child(rc)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		rc.add_child(hb)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)
		vb.add_child(UiWidgets.make_label("%s · 声望 %d · 参考报价 %s" % [String(rv.get("name", "友商")), int(rv.get("reputation", 25)), price_s], ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true))
		vb.add_child(UiWidgets.make_label("资金储备 %s · 窗口剩余 %d 个月" % [ThemeFactory.fmt_compact_money(int(rv.get("cash", 0))), rem_m], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB))
		var d_tag: String = "寒冬 6 折抄底" if is_w else "断崖 85 折特惠"
		hb.add_child(UiWidgets.make_badge(d_tag, ThemeFactory.COL_AMBER_SOFT if is_w else ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AMBER_HOVER if is_w else ThemeFactory.COL_AGENCY_DARK))
		if ma_open and on_tab.is_valid():
			var b_go: Button = Button.new()
			b_go.text = "去并购 →"
			b_go.custom_minimum_size = Vector2(96, ThemeFactory.eff_btn_height(32.0))
			ThemeFactory.style_role_button(b_go, "gold", 7)
			UiWidgets.attach_button_juice(b_go)
			b_go.pressed.connect(func() -> void: on_tab.call(2))
			hb.add_child(b_go)
