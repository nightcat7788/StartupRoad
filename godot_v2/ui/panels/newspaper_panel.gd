class_name NewspaperPanel
extends RefCounted

# 《中关村商报》完整版月刊与每月自动要闻速递弹窗


static func _make_newsprint_card(top_col: Color, pad_x: int = 14, pad_y: int = 10) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, pad_x, pad_y, 1)
	sb.border_width_top = 3
	sb.border_color = top_col
	card.add_theme_stylebox_override("panel", sb)
	return card


static func _add_double_ink_rule(parent: VBoxContainer) -> void:
	var d_rule: VBoxContainer = VBoxContainer.new()
	d_rule.add_theme_constant_override("separation", 2)
	parent.add_child(d_rule)
	var r1: ColorRect = ColorRect.new()
	r1.color = ThemeFactory.COL_NEWSPRINT_INK
	r1.custom_minimum_size = Vector2(0, 2)
	d_rule.add_child(r1)
	var r2: ColorRect = ColorRect.new()
	r2.color = Color("#5C5248")
	r2.custom_minimum_size = Vector2(0, 1)
	d_rule.add_child(r2)


static func _add_lead_section(parent: VBoxContainer, ed: Dictionary, ed_year: int, headline_size: int, pic_size: Vector2, pic_radius: int) -> void:
	var lead_h: HBoxContainer = HBoxContainer.new()
	lead_h.add_theme_constant_override("separation", 14)
	parent.add_child(lead_h)

	var lead_v: VBoxContainer = VBoxContainer.new()
	lead_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lead_v.add_theme_constant_override("separation", 5)
	lead_h.add_child(lead_v)
	var h_lbl: Label = UiWidgets.make_label(String(ed.get("headline", "中关村商报快讯")), headline_size, ThemeFactory.COL_NEWSPRINT_CRIMSON, true)
	h_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lead_v.add_child(h_lbl)
	var l_lbl: Label = UiWidgets.make_label(String(ed.get("lead_story", "")), 13, Color("#332D29"))
	l_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lead_v.add_child(l_lbl)

	var era_tex: Texture2D = ThemeFactory.get_era_banner_tex(ed_year)
	if era_tex != null:
		var pic_wrap: PanelContainer = PanelContainer.new()
		pic_wrap.custom_minimum_size = pic_size
		pic_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic_wrap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		pic_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#E8DFCE"), ThemeFactory.COL_NEWSPRINT_INK, pic_radius, 1, 0, 0))
		lead_h.add_child(pic_wrap)
		var ptr: TextureRect = TextureRect.new()
		ptr.texture = era_tex
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic_wrap.add_child(ptr)


static func _make_issue_seal(issue_no: int) -> PanelContainer:
	var issue_seal: PanelContainer = PanelContainer.new()
	issue_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	issue_seal.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CRIMSON, Color("#FDE68A"), 2, 1, 9, 3))
	issue_seal.add_child(UiWidgets.make_label("第 %03d 期" % issue_no, 11, Color("#FFF8EB"), true))
	return issue_seal


static func render_newspaper(
	box: VBoxContainer,
	state: GameState,
	_data: DataLoader,
	issue_idx: int,
	on_select_issue: Callable
) -> void:
	if state.newspapers.is_empty():
		var empty_c: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_ALT)
		box.add_child(empty_c)
		empty_c.add_child(UiWidgets.make_label("暂无已发行报刊，推进首个经营月度后《中关村商报》将自动发刊！", 13, ThemeFactory.COL_MUTED))
		return

	var safe_idx: int = clampi(issue_idx, 0, state.newspapers.size() - 1)
	var ed: Dictionary = state.newspapers[safe_idx]

	var mast_card: PanelContainer = PanelContainer.new()
	var msb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_INK, 2, 1, 18, 12, 2)
	msb.border_width_top = 4
	msb.border_width_bottom = 2
	mast_card.add_theme_stylebox_override("panel", msb)
	box.add_child(mast_card)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 5)
	mast_card.add_child(mv)

	var mtop: HBoxContainer = HBoxContainer.new()
	mtop.add_theme_constant_override("separation", 10)
	mv.add_child(mtop)

	mtop.add_child(_make_issue_seal(int(ed.get("issue_no", 1))))
	var mtitle: Label = UiWidgets.make_label("中 关 村 商 报  ·  ZHONGGUANCUN GAZETTE", 21, ThemeFactory.COL_NEWSPRINT_INK, true)
	mtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mtop.add_child(mtitle)

	var b_prev: Button = Button.new()
	b_prev.text = "◀ 往期"
	b_prev.disabled = safe_idx >= state.newspapers.size() - 1
	ThemeFactory.style_ghost_button(b_prev, ThemeFactory.COL_NEWSPRINT_INK, 4)
	b_prev.pressed.connect(func() -> void: on_select_issue.call(safe_idx + 1))
	mtop.add_child(b_prev)

	var b_next: Button = Button.new()
	b_next.text = "较新 ▶"
	b_next.disabled = safe_idx <= 0
	ThemeFactory.style_ghost_button(b_next, ThemeFactory.COL_NEWSPRINT_CRIMSON, 4)
	b_next.pressed.connect(func() -> void: on_select_issue.call(safe_idx - 1))
	mtop.add_child(b_next)

	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 16)
	mv.add_child(meta_row)
	meta_row.add_child(UiWidgets.make_label("出版日期：%s" % String(ed.get("date", state.date_string())), 12, Color("#443C36"), true))
	meta_row.add_child(UiWidgets.make_label("时代专栏：%s" % String(ed.get("era", state.era_label())), 12, Color("#635950")))
	var sp_m: Control = Control.new()
	sp_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(sp_m)
	meta_row.add_child(UiWidgets.make_label("在售友商竞品 %d 款 · 友商据点 %d 处" % [int(ed.get("rival_prod_count", state.rival_products.size())), int(ed.get("rival_site_count", state.rival_sites.size()))], 12, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))

	_add_double_ink_rule(mv)

	var ed_year: int = int(ed.get("year", int(String(ed.get("date", "1984")).left(4))))
	_add_lead_section(mv, ed, ed_year, 20, Vector2(196, 72), 4)

	var mid_h: HBoxContainer = HBoxContainer.new()
	mid_h.add_theme_constant_override("separation", 12)
	box.add_child(mid_h)

	var act_rvs: Array = RivalAiSim.active_rivals(state)
	var left_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_INK, 14, 11)
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_h.add_child(left_card)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	left_card.add_child(lv)
	lv.add_child(UiWidgets.make_label("本月热销与市占风云榜（玩家 vs %d 家活跃劲敌）" % act_rvs.size(), 13, ThemeFactory.COL_NEWSPRINT_INK, true))

	var mboard: Array = ed.get("market_board", [])
	for i in range(mboard.size()):
		var item: Dictionary = mboard[i]
		var is_pl: bool = bool(item.get("is_player", false))
		var row_c: PanelContainer = PanelContainer.new()
		row_c.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#E9F5EE") if is_pl else ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 9, 4))
		lv.add_child(row_c)
		var rh: HBoxContainer = HBoxContainer.new()
		rh.add_theme_constant_override("separation", 8)
		row_c.add_child(rh)
		rh.add_child(UiWidgets.make_badge("#%d" % (i + 1), ThemeFactory.COL_NEWSPRINT_CRIMSON if i == 0 else Color("#E5DAC5"), Color("#FFF8EB") if i == 0 else ThemeFactory.COL_NEWSPRINT_INK))
		var nl: Label = UiWidgets.make_label("%s（%s）" % [String(item.get("name", "")), String(item.get("company", ""))], 12, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_INK, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(nl)
		var share_str: String = " · 市占%d%%" % int(item.get("share_pct", 0)) if is_pl and int(item.get("share_pct", 0)) > 0 else ""
		rh.add_child(UiWidgets.make_label("%d台 · ¥%d%s" % [int(item.get("sales", 0)), int(item.get("price", 0)), share_str], 11, Color("#443C36"), is_pl))

	var right_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_CRIMSON, 14, 11)
	right_card.custom_minimum_size = Vector2(370, 0)
	mid_h.add_child(right_card)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	right_card.add_child(rv)

	var sboard: Array = ed.get("stock_board", [])
	if sboard.is_empty():
		rv.add_child(UiWidgets.make_label("当季海淀热门赛道风向标（%d 年高景气品类）" % ed_year, 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		_render_hot_products_board(rv, _data, ed_year, true)
		var sp_note_txt: String = "注：沪深交易所筹建中，1990年12月 开市后此栏将切换为【科创股市龙虎榜】。" if not StockSim.is_market_open(state) else "注：本期为行业并购/要闻特刊，完整行情请查阅顶部【科创股市】。"
		var sp_lbl: Label = UiWidgets.make_label(sp_note_txt, 10, Color("#635950"))
		sp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rv.add_child(sp_lbl)
	else:
		rv.add_child(UiWidgets.make_label("科创股市龙虎榜（领涨 / 领跌）", 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		for sb in sboard:
			var chg: float = float(sb.get("change_pct", 0.0))
			var up: bool = chg >= 0.0
			var sh: HBoxContainer = HBoxContainer.new()
			rv.add_child(sh)
			var sn: Label = UiWidgets.make_label("%s %s" % [String(sb.get("code", "")), String(sb.get("name", ""))], 12, ThemeFactory.COL_NEWSPRINT_INK, true)
			sn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sh.add_child(sn)
			sh.add_child(UiWidgets.make_label("¥%.2f" % float(sb.get("price", 0.0)), 12, Color("#443C36")))
			sh.add_child(UiWidgets.make_badge("%s%.1f%%" % ["+" if up else "", chg], ThemeFactory.COL_RED_SOFT if up else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_RED_DARK if up else ThemeFactory.COL_GREEN_DARK))

	var mid_rule: ColorRect = ColorRect.new()
	mid_rule.color = ThemeFactory.COL_NEWSPRINT_RULE
	mid_rule.custom_minimum_size = Vector2(0, 1)
	rv.add_child(mid_rule)
	rv.add_child(UiWidgets.make_label("中关村活跃友商实力三甲（现金榜）", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	var top_rvs: Array = act_rvs.duplicate()
	top_rvs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("cash", 0)) > int(b.get("cash", 0)))
	for ri in range(mini(3, top_rvs.size())):
		var trv: Dictionary = top_rvs[ri]
		var rvh: HBoxContainer = HBoxContainer.new()
		rv.add_child(rvh)
		var rvl: Label = UiWidgets.make_label("%d. %s" % [ri + 1, String(trv.get("name", ""))], 12, ThemeFactory.COL_NEWSPRINT_INK, true)
		rvl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvh.add_child(rvl)
		rvh.add_child(UiWidgets.make_label("现金 %s · 声望 %d" % [ThemeFactory.fmt_compact_money(int(trv.get("cash", 0))), int(trv.get("reputation", 25))], 11, Color("#5C5248")))

	var bot_h: HBoxContainer = HBoxContainer.new()
	bot_h.add_theme_constant_override("separation", 12)
	box.add_child(bot_h)

	var rn_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_INK, 14, 10)
	rn_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_h.add_child(rn_card)
	var rnv: VBoxContainer = VBoxContainer.new()
	rnv.add_theme_constant_override("separation", 4)
	rn_card.add_child(rnv)
	rnv.add_child(UiWidgets.make_label("中关村同业新品与地标情报", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	for line in ed.get("rival_news", []):
		var rl: Label = UiWidgets.make_label("• " + String(line), 12, Color("#3B332D"))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rnv.add_child(rl)

	var cw_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_CRIMSON, 14, 10)
	cw_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_h.add_child(cw_card)
	var cwv: VBoxContainer = VBoxContainer.new()
	cwv.add_theme_constant_override("separation", 4)
	cw_card.add_child(cwv)
	cwv.add_child(UiWidgets.make_label("海淀商业电讯与法务快报", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	for line2 in ed.get("court_wire", []):
		var cl: Label = UiWidgets.make_label("• " + String(line2), 12, Color("#3B332D"))
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cwv.add_child(cl)


static func render_monthly_gazette(
	box: VBoxContainer,
	state: GameState,
	data: DataLoader,
	payload: Dictionary,
	on_open_panel: Callable,
	on_continue: Callable,
	remaining_count: int = 0
) -> void:
	var ed: Dictionary = payload.get("edition", {}) as Dictionary
	if ed.is_empty() and state != null and not state.newspapers.is_empty():
		ed = state.newspapers[0] as Dictionary
	if ed.is_empty():
		box.add_child(UiWidgets.make_label("暂无本期《中关村商报》内容。", 13, ThemeFactory.COL_MUTED))
		return
	var sum: Dictionary = payload.get("summary", state.last_month_summary if state != null else {}) as Dictionary
	var q_steps: int = maxi(1, int(payload.get("quarter_steps", 1)))
	var issue_no: int = int(ed.get("issue_no", 1))
	var ed_date: String = String(ed.get("date", state.date_string() if state != null else ""))
	var ed_era: String = String(ed.get("era", state.era_label() if state != null else ""))
	var ed_year: int = int(ed.get("year", int(ed_date.left(4)) if ed_date.length() >= 4 else 1984))

	var mast_card: PanelContainer = PanelContainer.new()
	var msb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_INK, 2, 1, 16, 11, 2)
	msb.border_width_top = 4
	msb.border_width_bottom = 2
	mast_card.add_theme_stylebox_override("panel", msb)
	box.add_child(mast_card)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 6)
	mast_card.add_child(mv)

	var mtop: HBoxContainer = HBoxContainer.new()
	mtop.add_theme_constant_override("separation", 10)
	mv.add_child(mtop)

	mtop.add_child(_make_issue_seal(issue_no))

	var mtitle: Label = UiWidgets.make_label("中 关 村 商 报  ·  本月要闻", 19, ThemeFactory.COL_NEWSPRINT_INK, true)
	mtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mtop.add_child(mtitle)

	if q_steps > 1:
		mtop.add_child(UiWidgets.make_badge("季推 %d 月最新刊" % q_steps, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))
	mtop.add_child(UiWidgets.make_label("%s · %s" % [ed_date, ed_era], 11, Color("#5C5248"), true))

	_add_double_ink_rule(mv)
	_add_lead_section(mv, ed, ed_year, 19, Vector2(182, 68), 3)

	var rev_v: int = int(sum.get("revenue", 0))
	var units_v: int = int(sum.get("units", 0))
	var has_led: bool = sum.has("gross_profit")
	var gp_v_n: int = int(sum.get("gross_profit", 0))
	var net_v: int = int(sum.get("month_cash_delta", sum.get("net_delta", 0)))
	var rk_info: Dictionary = RivalAiSim.company_rankings(state, data) if (state != null and data != null) else {"player_rank": 1, "total": 1}
	var prk: int = int(rk_info.get("player_rank", 1))
	var tot_co: int = int(rk_info.get("total", 1))

	var kpi_bar: PanelContainer = PanelContainer.new()
	kpi_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#EFE7D5"), Color("#B8A88A"), 2, 1, 14, 7))
	box.add_child(kpi_bar)
	var kh: HBoxContainer = HBoxContainer.new()
	kh.add_theme_constant_override("separation", 14)
	kpi_bar.add_child(kh)

	var add_stat := func(lbl_s: String, val_s: String, val_col: Color) -> void:
		var cell: HBoxContainer = HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", 6)
		kh.add_child(cell)
		cell.add_child(UiWidgets.make_label(lbl_s, 11, Color("#5C5248"), true))
		cell.add_child(UiWidgets.make_label(val_s, 12, val_col, true))

	if has_led:
		add_stat.call("销售毛利", "%s%s" % ["+" if gp_v_n >= 0 else "", ThemeFactory.fmt_compact_money(gp_v_n)], ThemeFactory.COL_GREEN_DARK if gp_v_n >= 0 else ThemeFactory.COL_NEWSPRINT_CRIMSON)
	else:
		add_stat.call("本月营收", "%s（%d台）" % [ThemeFactory.fmt_compact_money(rev_v), units_v] if units_v > 0 else ThemeFactory.fmt_compact_money(rev_v), ThemeFactory.COL_NEWSPRINT_INK)
	add_stat.call("整月现金", "%s%s" % ["+" if net_v >= 0 else "", ThemeFactory.fmt_compact_money(net_v)], ThemeFactory.COL_GREEN_DARK if net_v >= 0 else ThemeFactory.COL_NEWSPRINT_CRIMSON)
	add_stat.call("期末现金", ThemeFactory.fmt_compact_money(state.cash if state != null else 0), ThemeFactory.COL_NEWSPRINT_INK)
	add_stat.call("全村排名", "#1 榜首" if prk == 1 else "#%d / %d" % [prk, tot_co], ThemeFactory.COL_AMBER_HOVER if prk <= 3 else ThemeFactory.COL_NEWSPRINT_INK)

	var mid_h: HBoxContainer = HBoxContainer.new()
	mid_h.add_theme_constant_override("separation", 12)
	box.add_child(mid_h)

	var left_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_INK, 14, 10)
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_h.add_child(left_card)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	left_card.add_child(lv)

	lv.add_child(UiWidgets.make_label("同业新品、地标与行业动态", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	for line in ed.get("rival_news", []):
		var rl: Label = UiWidgets.make_label("• " + String(line), 12, Color("#3B332D"))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(rl)

	var l_sep: ColorRect = ColorRect.new()
	l_sep.color = ThemeFactory.COL_NEWSPRINT_RULE
	l_sep.custom_minimum_size = Vector2(0, 1)
	lv.add_child(l_sep)

	lv.add_child(UiWidgets.make_label("海淀商业电讯与法务提醒", 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
	var cwire: Array = ed.get("court_wire", [])
	for c_idx in range(mini(2, cwire.size())):
		var cl: Label = UiWidgets.make_label("• " + String(cwire[c_idx]), 12, Color("#3B332D"))
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(cl)

	var right_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_CRIMSON, 14, 10)
	right_card.custom_minimum_size = Vector2(436, 0)
	mid_h.add_child(right_card)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	right_card.add_child(rv)

	rv.add_child(UiWidgets.make_label("本月热销风云榜（前三甲）", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	var mboard: Array = ed.get("market_board", [])
	if mboard.is_empty():
		rv.add_child(UiWidgets.make_label("首月挂牌筹备中，下月起披露各品类销量排行。", 12, Color("#635950")))
	else:
		for i in range(mini(3, mboard.size())):
			var item: Dictionary = mboard[i] as Dictionary
			var is_pl: bool = bool(item.get("is_player", false))
			var row_c: PanelContainer = PanelContainer.new()
			row_c.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#E9F5EE") if is_pl else ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 8, 4))
			rv.add_child(row_c)
			var rh: HBoxContainer = HBoxContainer.new()
			rh.add_theme_constant_override("separation", 6)
			row_c.add_child(rh)
			rh.add_child(UiWidgets.make_badge("#%d" % (i + 1), ThemeFactory.COL_NEWSPRINT_CRIMSON if i == 0 else Color("#E5DAC5"), Color("#FFF8EB") if i == 0 else ThemeFactory.COL_NEWSPRINT_INK))
			var co_short: String = String(item.get("company", "")).trim_suffix("有限公司").trim_suffix("公司")
			var nl: Label = UiWidgets.make_label("%s · %s" % [String(item.get("name", "")), co_short], 11, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_INK, true)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rh.add_child(nl)
			rh.add_child(UiWidgets.make_label("%d台 · %s" % [int(item.get("sales", 0)), ThemeFactory.fmt_compact_money(int(item.get("price", 0)))], 11, Color("#443C36"), is_pl))

	var r_sep: ColorRect = ColorRect.new()
	r_sep.color = ThemeFactory.COL_NEWSPRINT_RULE
	r_sep.custom_minimum_size = Vector2(0, 1)
	rv.add_child(r_sep)

	var sboard: Array = ed.get("stock_board", [])
	if not sboard.is_empty():
		rv.add_child(UiWidgets.make_label("科创股市龙虎榜速览", 12, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		for si in range(mini(2, sboard.size())):
			var sb: Dictionary = sboard[si] as Dictionary
			var chg: float = float(sb.get("change_pct", 0.0))
			var up: bool = chg >= 0.0
			var sh: HBoxContainer = HBoxContainer.new()
			rv.add_child(sh)
			var sn: Label = UiWidgets.make_label("%s %s" % [String(sb.get("code", "")), String(sb.get("name", ""))], 11, ThemeFactory.COL_NEWSPRINT_INK, true)
			sn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sh.add_child(sn)
			sh.add_child(UiWidgets.make_label("¥%.2f" % float(sb.get("price", 0.0)), 11, Color("#443C36")))
			sh.add_child(UiWidgets.make_badge("%s%.1f%%" % ["+" if up else "", chg], ThemeFactory.COL_RED_SOFT if up else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_RED_DARK if up else ThemeFactory.COL_GREEN_DARK))
	elif data != null:
		rv.add_child(UiWidgets.make_label("当季高景气赛道风向（%d 年）" % ed_year, 12, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		_render_hot_products_board(rv, data, ed_year, false)

	var foot: PanelContainer = PanelContainer.new()
	foot.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 14, 9))
	box.add_child(foot)
	var fh: HBoxContainer = HBoxContainer.new()
	fh.add_theme_constant_override("separation", 8)
	foot.add_child(fh)

	var b_full: Button = Button.new()
	b_full.text = "查阅完整版与往期报刊 (N) →"
	b_full.custom_minimum_size = Vector2(196, 36)
	ThemeFactory.style_ghost_button(b_full, ThemeFactory.COL_NEWSPRINT_CRIMSON, 6)
	b_full.pressed.connect(func() -> void: on_open_panel.call("newspaper", 0))
	fh.add_child(b_full)

	var b_rep: Button = Button.new()
	b_rep.text = "总裁财务月报 (R)"
	b_rep.custom_minimum_size = Vector2(126, 36)
	ThemeFactory.style_ghost_button(b_rep, ThemeFactory.COL_NEWSPRINT_INK, 6)
	b_rep.pressed.connect(func() -> void: on_open_panel.call("report", -1))
	fh.add_child(b_rep)

	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.add_child(sp)

	fh.add_child(UiWidgets.make_label("Enter / Esc 收起", 11, Color("#7A6F63")))

	var b_close: Button = Button.new()
	b_close.text = "查看下一条通知 (%d) →" % remaining_count if remaining_count > 0 else "收起商报，继续经营"
	b_close.custom_minimum_size = Vector2(168, 36)
	ThemeFactory.style_accent_button(b_close, ThemeFactory.COL_NEWSPRINT_CRIMSON, Color("#6E1616"), Color("#FFF8EB"), 6)
	UiWidgets.attach_button_juice(b_close)
	b_close.pressed.connect(on_continue)
	fh.add_child(b_close)


static func _render_hot_products_board(rv: VBoxContainer, data: DataLoader, ed_year: int, boxed: bool) -> void:
	if data == null:
		return
	var issue_turn: int = maxi(0, (ed_year - 1984) * 12)
	var era_prods: Array = []
	for ap_raw in data.catalog_products:
		var rm_i: int = int(ap_raw.get("release_month", 0))
		var ret_i: int = int(ap_raw.get("retire_month", 999))
		if rm_i <= issue_turn + 11 and ret_i >= issue_turn:
			era_prods.append(ap_raw)
	era_prods.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (int(a.get("retail_price", 0)) - int(a.get("cost_price", 0))) > (int(b.get("retail_price", 0)) - int(b.get("cost_price", 0)))
	)
	var seen_cats: Dictionary = {}
	var shown_cnt: int = 0
	for ap in era_prods:
		var cid_n: int = int(ap.get("category_id", 0))
		if seen_cats.has(cid_n):
			continue
		seen_cats[cid_n] = true
		var c_info: Dictionary = data.categories_by_id.get(cid_n, {})
		var c_nm: String = String(c_info.get("name", "电子科技")).split("/")[0].split("(")[0]
		var mg_u: int = maxi(0, int(ap.get("retail_price", 0)) - int(ap.get("cost_price", 0)))
		var th_hb: HBoxContainer = HBoxContainer.new()
		th_hb.add_theme_constant_override("separation", 6)
		if boxed:
			var th_row: PanelContainer = PanelContainer.new()
			th_row.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 8, 4))
			rv.add_child(th_row)
			th_row.add_child(th_hb)
		else:
			rv.add_child(th_hb)
		th_hb.add_child(UiWidgets.make_badge("领涨" if shown_cnt == 0 else "热销", ThemeFactory.COL_NEWSPRINT_CRIMSON if shown_cnt == 0 else Color("#8B5A2B"), Color("#FFF8EB")))
		var tnl: Label = UiWidgets.make_label("%s · %s" % [c_nm, String(ap.get("name", ""))], 11, ThemeFactory.COL_NEWSPRINT_INK, true)
		tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not boxed:
			tnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		th_hb.add_child(tnl)
		th_hb.add_child(UiWidgets.make_label("毛利+%s" % ThemeFactory.fmt_compact_money(mg_u), 11, ThemeFactory.COL_GREEN_DARK, true))
		shown_cnt += 1
		if shown_cnt >= 2:
			break
