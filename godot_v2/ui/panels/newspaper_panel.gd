class_name NewspaperPanel
extends RefCounted

# 《中关村商报》完整版月刊与每月自动要闻速递弹窗


static func _fmt_inline_money(text: String) -> String:
	if text.find("¥") == -1:
		return text
	var re: RegEx = RegEx.new()
	re.compile("¥(\\d+)")
	var matches: Array[RegExMatch] = re.search_all(text)
	if matches.is_empty():
		return text
	var out: String = text
	for i in range(matches.size() - 1, -1, -1):
		var m: RegExMatch = matches[i]
		var s_idx: int = m.get_start(0)
		var e_idx: int = m.get_end(0)
		var num_s: String = m.get_string(1)
		if num_s.length() < 4:
			continue
		if e_idx < out.length():
			var nxt: String = out.substr(e_idx, 1)
			if nxt == "," or nxt == "." or nxt == "万" or nxt == "亿":
				continue
		out = out.substr(0, s_idx) + ThemeFactory.fmt_money(int(num_s)) + out.substr(e_idx)
	return out


static func _format_headline(raw_h: String) -> String:
	var h: String = raw_h.replace("商业里程碑：成就里程碑 · ", "商业里程碑：")
	h = h.replace("商业里程碑：成就里程碑·", "商业里程碑：")
	return _fmt_inline_money(h)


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
	r2.color = ThemeFactory.COL_NEWSPRINT_SUB
	r2.custom_minimum_size = Vector2(0, 1)
	d_rule.add_child(r2)


static func _add_lead_section(parent: Container, ed: Dictionary, ed_year: int, headline_size: int, pic_size: Vector2, pic_radius: int) -> void:
	var lead_h: HBoxContainer = HBoxContainer.new()
	lead_h.add_theme_constant_override("separation", 14)
	lead_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(lead_h)

	var lead_v: VBoxContainer = VBoxContainer.new()
	lead_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lead_v.add_theme_constant_override("separation", 5)
	lead_h.add_child(lead_v)
	var h_lbl: Label = UiWidgets.make_label(_format_headline(String(ed.get("headline", "中关村商报快讯"))), headline_size, ThemeFactory.COL_NEWSPRINT_CRIMSON, true)
	h_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lead_v.add_child(h_lbl)
	var l_lbl: Label = UiWidgets.make_label(_fmt_inline_money(String(ed.get("lead_story", ""))), 13, ThemeFactory.COL_NEWSPRINT_INK)
	l_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lead_v.add_child(l_lbl)

	var era_tex: Texture2D = ThemeFactory.get_era_banner_tex(ed_year)
	if era_tex != null:
		var pic_wrap: PanelContainer = PanelContainer.new()
		pic_wrap.custom_minimum_size = pic_size
		pic_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic_wrap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		pic_wrap.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_ALT, ThemeFactory.COL_NEWSPRINT_INK, pic_radius, 1, 0, 0))
		lead_h.add_child(pic_wrap)
		var ptr: TextureRect = TextureRect.new()
		ptr.texture = era_tex
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ptr.material = ThemeFactory.make_opt1_daylight_material(0.76, 0.62, 0.03)
		pic_wrap.add_child(ptr)


static func _make_issue_seal(issue_no: int) -> PanelContainer:
	var issue_seal: PanelContainer = PanelContainer.new()
	issue_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	issue_seal.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_CARD_BORDER, 4, 1, 9, 3))
	issue_seal.add_child(UiWidgets.make_label("第 %03d 期" % issue_no, 11, ThemeFactory.COL_TEXT, true))
	return issue_seal


static func _make_special_seal() -> PanelContainer:
	# 对照设计稿 #10：报头左上角朱砂红「特刊」方印（竖排双字 + 朱砂红描边）
	var seal: PanelContainer = PanelContainer.new()
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_CRIMSON, 4, 2, 7, 5))
	var seal_v: VBoxContainer = VBoxContainer.new()
	seal_v.add_theme_constant_override("separation", -2)
	seal.add_child(seal_v)
	for ch_s in ["特", "刊"]:
		var l_ch: Label = UiWidgets.make_label(String(ch_s), 20, ThemeFactory.COL_NEWSPRINT_CRIMSON, true)
		l_ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seal_v.add_child(l_ch)
	return seal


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
	var msb: StyleBoxFlat = ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT_CARD, ThemeFactory.COL_NEWSPRINT_INK, 2, 1, 14, 8, 2)
	msb.border_width_top = 4
	msb.border_width_bottom = 2
	mast_card.add_theme_stylebox_override("panel", msb)
	box.add_child(mast_card)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 3)
	mast_card.add_child(mv)

	var mtop: HBoxContainer = HBoxContainer.new()
	mtop.add_theme_constant_override("separation", 10)
	mv.add_child(mtop)

	mtop.add_child(_make_special_seal())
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
	meta_row.add_child(UiWidgets.make_label("出版日期：%s" % String(ed.get("date", state.date_string())), 12, ThemeFactory.COL_NEWSPRINT_SUB, true))
	meta_row.add_child(UiWidgets.make_label("时代专栏：%s" % String(ed.get("era", state.era_label())), 12, ThemeFactory.COL_NEWSPRINT_SUB))
	var sp_m: Control = Control.new()
	sp_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(sp_m)
	# 对照设计稿 #10 报头元信息行：「创刊于 YYYY 年」= 公司成立年份（state.start_year，商报自开业首月发行）。
	# 不能取 state.newspapers 末位：存档只滚动保留最近 24 期，玩久了“创刊年”会跟着往后漂
	meta_row.add_child(UiWidgets.make_label("创刊于 %d 年 · 内部参考特稿" % state.start_year, 12, ThemeFactory.COL_NEWSPRINT_SUB, true))
	meta_row.add_child(UiWidgets.make_label("在售友商竞品 %d 款 · 友商据点 %d 处" % [int(ed.get("rival_prod_count", state.rival_products.size())), int(ed.get("rival_site_count", state.rival_sites.size()))], 12, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))

	_add_double_ink_rule(mv)

	var ed_year: int = int(ed.get("year", int(String(ed.get("date", "1984")).left(4))))
	var is_current_issue: bool = (safe_idx == 0)
	var act_rvs: Array = RivalAiSim.active_rivals(state)

	# v3.0 杂志双页横向对开布局（首屏 100% 呈现，告别超长垂直滚动报）
	var spread_h: HBoxContainer = HBoxContainer.new()
	spread_h.add_theme_constant_override("separation", 12)
	box.add_child(spread_h)

	# 左页：头版 3D 街景头条 + 我司快报贴纸 + 同业与法务双短讯
	var left_page: VBoxContainer = VBoxContainer.new()
	left_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_page.size_flags_stretch_ratio = 1.05
	left_page.add_theme_constant_override("separation", 8)
	spread_h.add_child(left_page)

	var lead_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_INK, 14, 10)
	left_page.add_child(lead_card)
	var lead_v: VBoxContainer = VBoxContainer.new()
	lead_v.add_theme_constant_override("separation", 8)
	lead_card.add_child(lead_v)
	var lead_row: HBoxContainer = HBoxContainer.new()
	lead_row.add_theme_constant_override("separation", 10)
	lead_v.add_child(lead_row)
	_add_lead_section(lead_row, ed, ed_year, 17, Vector2(180, 96), 2)
	if is_current_issue:
		lead_v.add_child(_make_company_flash_card(state))

	var wire_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_CRIMSON, 12, 9)
	left_page.add_child(wire_card)
	var wire_v: VBoxContainer = VBoxContainer.new()
	wire_v.add_theme_constant_override("separation", 4)
	wire_card.add_child(wire_v)
	wire_v.add_child(UiWidgets.make_label("中关村同业与法务电讯", 13, ThemeFactory.COL_NEWSPRINT_INK, true))
	var combined_wire: Array = []
	for line in ed.get("rival_news", []):
		if combined_wire.size() < 3:
			combined_wire.append("• " + String(line))
	for line2 in ed.get("court_wire", []):
		if combined_wire.size() < 5:
			combined_wire.append("• " + String(line2))
	for wline in combined_wire:
		var wl: Label = UiWidgets.make_label(_fmt_inline_money(String(wline)), 12, ThemeFactory.COL_NEWSPRINT_SUB)
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wire_v.add_child(wl)

	# 右页：Bento 情报双卡（热销风云榜 + 赛道风向 / 股市龙虎榜与三甲）
	var right_page: VBoxContainer = VBoxContainer.new()
	right_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_page.size_flags_stretch_ratio = 1.0
	right_page.add_theme_constant_override("separation", 8)
	spread_h.add_child(right_page)

	var left_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_INK, 12, 9)
	right_page.add_child(left_card)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	left_card.add_child(lv)
	lv.add_child(UiWidgets.make_label("本月热销与市占风云榜（玩家 vs %d 家劲敌）" % act_rvs.size(), 13, ThemeFactory.COL_NEWSPRINT_INK, true))

	var mboard: Array = ed.get("market_board", [])
	for i in range(mini(4, mboard.size())):
		var item: Dictionary = mboard[i]
		var is_pl: bool = bool(item.get("is_player", false))
		var row_c: PanelContainer = PanelContainer.new()
		row_c.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if is_pl else ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_RULE, 6, 1, 8, 3))
		lv.add_child(row_c)
		var rh: HBoxContainer = HBoxContainer.new()
		rh.add_theme_constant_override("separation", 6)
		row_c.add_child(rh)
		rh.add_child(UiWidgets.make_badge("#%d" % (i + 1), ThemeFactory.COL_NEWSPRINT_CRIMSON if i == 0 else ThemeFactory.COL_NEWSPRINT_ALT, Color.WHITE if i == 0 else ThemeFactory.COL_NEWSPRINT_INK))
		var nl: Label = UiWidgets.make_label("%s（%s）" % [String(item.get("name", "")), String(item.get("company", ""))], 12, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_INK, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		rh.add_child(nl)
		var share_str: String = " · %d%%" % int(item.get("share_pct", 0)) if is_pl and int(item.get("share_pct", 0)) > 0 else ""
		rh.add_child(UiWidgets.make_label("%d台 · %s%s" % [int(item.get("sales", 0)), ThemeFactory.fmt_money(int(item.get("price", 0))), share_str], 12, ThemeFactory.COL_NEWSPRINT_SUB, is_pl))

	var right_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_CRIMSON, 12, 9)
	right_page.add_child(right_card)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	right_card.add_child(rv)

	var sboard: Array = ed.get("stock_board", [])
	if sboard.is_empty():
		rv.add_child(UiWidgets.make_label("当季海淀热门赛道风向标（%d 年高景气品类）" % ed_year, 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		_render_hot_products_board(rv, _data, ed_year, true)
		if is_current_issue and StockSim.is_market_open(state):
			right_page.add_child(_make_stock_leader_card(state, false))
	else:
		rv.add_child(UiWidgets.make_label("科创股市龙虎榜（领涨 / 领跌）", 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		for sb_idx in range(mini(4, sboard.size())):
			var sb: Dictionary = sboard[sb_idx]
			var chg: float = float(sb.get("change_pct", 0.0))
			var up: bool = chg >= 0.0
			var sh: HBoxContainer = HBoxContainer.new()
			rv.add_child(sh)
			var sn: Label = UiWidgets.make_label("%s %s" % [String(sb.get("code", "")), String(sb.get("name", ""))], 12, ThemeFactory.COL_NEWSPRINT_INK, true)
			sn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sh.add_child(sn)
			sh.add_child(UiWidgets.make_label("¥%.2f" % float(sb.get("price", 0.0)), 12, ThemeFactory.COL_NEWSPRINT_SUB))
			sh.add_child(UiWidgets.make_badge("%s%.1f%%" % ["+" if up else "", chg], ThemeFactory.COL_RED_SOFT if up else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_RED_DARK if up else ThemeFactory.COL_GREEN_DARK))

	if is_current_issue:
		var top_rvs_card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_INK, 12, 8)
		right_page.add_child(top_rvs_card)
		var tr_v: VBoxContainer = VBoxContainer.new()
		tr_v.add_theme_constant_override("separation", 5)
		top_rvs_card.add_child(tr_v)
		tr_v.add_child(UiWidgets.make_label("中关村活跃友商实力三甲（现金榜）", 12, ThemeFactory.COL_NEWSPRINT_INK, true))
		var top_rvs: Array = act_rvs.duplicate()
		top_rvs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("cash", 0)) > int(b.get("cash", 0)))
		for ri in range(mini(3, top_rvs.size())):
			var trv: Dictionary = top_rvs[ri]
			var tr_row_c: PanelContainer = PanelContainer.new()
			tr_row_c.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_NEWSPRINT_RULE, 4, 1, 8, 3))
			tr_v.add_child(tr_row_c)
			var rvh: HBoxContainer = HBoxContainer.new()
			rvh.add_theme_constant_override("separation", 8)
			tr_row_c.add_child(rvh)
			rvh.add_child(UiWidgets.make_badge("#%d" % (ri + 1), ThemeFactory.COL_NEWSPRINT_CRIMSON if ri == 0 else ThemeFactory.COL_NEWSPRINT_ALT, Color.WHITE if ri == 0 else ThemeFactory.COL_NEWSPRINT_INK))
			var rvn: Label = UiWidgets.make_label(String(trv.get("name", "")), 12, ThemeFactory.COL_NEWSPRINT_INK, ri == 0)
			rvn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rvn.clip_text = true
			rvn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rvh.add_child(rvn)
			rvh.add_child(UiWidgets.make_label(ThemeFactory.fmt_compact_money(int(trv.get("cash", 0))), 12, ThemeFactory.COL_NEWSPRINT_CRIMSON if ri == 0 else ThemeFactory.COL_NEWSPRINT_SUB, true))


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
	mtop.add_child(UiWidgets.make_label("%s · %s" % [ed_date, ed_era], 11, ThemeFactory.COL_NEWSPRINT_SUB, true))

	_add_double_ink_rule(mv)
	# 报头右上：本月我司经营快报卡（对照设计稿 #10 新增板块）
	var top_body: HBoxContainer = HBoxContainer.new()
	top_body.add_theme_constant_override("separation", 12)
	mv.add_child(top_body)
	_add_lead_section(top_body, ed, ed_year, 19, Vector2(182, 68), 3)
	if state != null:
		top_body.add_child(_make_company_flash_card(state))

	var rev_v: int = int(sum.get("revenue", 0))
	var units_v: int = int(sum.get("units", 0))
	var has_led: bool = sum.has("gross_profit")
	var gp_v_n: int = int(sum.get("gross_profit", 0))
	var net_v: int = int(sum.get("month_cash_delta", sum.get("net_delta", 0)))
	var rk_info: Dictionary = RivalAiSim.company_rankings(state, data) if (state != null and data != null) else {"player_rank": 1, "total": 1}
	var prk: int = int(rk_info.get("player_rank", 1))
	var tot_co: int = int(rk_info.get("total", 1))

	var kpi_bar: PanelContainer = PanelContainer.new()
	kpi_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 14, 7))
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
		cell.add_child(UiWidgets.make_label(lbl_s, 11, ThemeFactory.COL_NEWSPRINT_SUB, true))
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
		var rl: Label = UiWidgets.make_label("• " + _fmt_inline_money(String(line)), 12, ThemeFactory.COL_NEWSPRINT_INK)
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(rl)

	var l_sep: ColorRect = ColorRect.new()
	l_sep.color = ThemeFactory.COL_NEWSPRINT_RULE
	l_sep.custom_minimum_size = Vector2(0, 1)
	lv.add_child(l_sep)

	lv.add_child(UiWidgets.make_label("海淀商业电讯与法务提醒", 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
	var cwire: Array = ed.get("court_wire", [])
	for c_idx in range(mini(2, cwire.size())):
		var cl: Label = UiWidgets.make_label("• " + _fmt_inline_money(String(cwire[c_idx])), 12, ThemeFactory.COL_NEWSPRINT_INK)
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
		rv.add_child(UiWidgets.make_label("首月挂牌筹备中，下月起披露各品类销量排行。", 12, ThemeFactory.COL_NEWSPRINT_SUB))
	else:
		for i in range(mini(3, mboard.size())):
			var item: Dictionary = mboard[i] as Dictionary
			var is_pl: bool = bool(item.get("is_player", false))
			var row_c: PanelContainer = PanelContainer.new()
			row_c.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_GREEN_SOFT if is_pl else ThemeFactory.COL_NEWSPRINT, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_RULE, 2, 1, 8, 4))
			rv.add_child(row_c)
			var rh: HBoxContainer = HBoxContainer.new()
			rh.add_theme_constant_override("separation", 6)
			row_c.add_child(rh)
			rh.add_child(UiWidgets.make_badge("#%d" % (i + 1), ThemeFactory.COL_NEWSPRINT_CRIMSON if i == 0 else ThemeFactory.COL_NEWSPRINT_ALT, ThemeFactory.COL_SURFACE_WARNING if i == 0 else ThemeFactory.COL_NEWSPRINT_INK))
			var co_short: String = String(item.get("company", "")).trim_suffix("有限公司").trim_suffix("公司")
			var nl: Label = UiWidgets.make_label("%s · %s" % [String(item.get("name", "")), co_short], 11, ThemeFactory.COL_GREEN_DARK if is_pl else ThemeFactory.COL_NEWSPRINT_INK, true)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rh.add_child(nl)
			rh.add_child(UiWidgets.make_label("%d台 · %s" % [int(item.get("sales", 0)), ThemeFactory.fmt_compact_money(int(item.get("price", 0)))], 11, ThemeFactory.COL_NEWSPRINT_SUB, is_pl))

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
			sh.add_child(UiWidgets.make_label("¥%.2f" % float(sb.get("price", 0.0)), 11, ThemeFactory.COL_NEWSPRINT_SUB))
			sh.add_child(UiWidgets.make_badge("%s%.1f%%" % ["+" if up else "", chg], ThemeFactory.COL_RED_SOFT if up else ThemeFactory.COL_GREEN_SOFT, ThemeFactory.COL_RED_DARK if up else ThemeFactory.COL_GREEN_DARK))
	elif data != null:
		rv.add_child(UiWidgets.make_label("当季高景气赛道风向（%d 年）" % ed_year, 12, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
		_render_hot_products_board(rv, data, ed_year, false)

	# 设计稿 #10 新增板块：中关村科创股龙虎榜（6 行实时行情，两栏排布）
	if state != null:
		box.add_child(_make_stock_leader_card(state, true))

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

	fh.add_child(UiWidgets.make_label("Enter / Esc 收起", 11, ThemeFactory.COL_NEWSPRINT_MUTED))

	var b_close: Button = Button.new()
	b_close.text = "查看下一条通知 (%d) →" % remaining_count if remaining_count > 0 else "收起商报，继续经营"
	b_close.custom_minimum_size = Vector2(168, 36)
	ThemeFactory.style_accent_button(b_close, ThemeFactory.COL_NEWSPRINT_CRIMSON, ThemeFactory.COL_NEWSPRINT_SEAL, ThemeFactory.COL_SURFACE_WARNING, 6)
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
		th_hb.add_child(UiWidgets.make_badge("领涨" if shown_cnt == 0 else "热销", ThemeFactory.COL_AGENCY if shown_cnt == 0 else ThemeFactory.COL_GOLD, Color.WHITE if shown_cnt == 0 else ThemeFactory.COL_BRAND_NAVY))
		var tnl: Label = UiWidgets.make_label("%s · %s" % [c_nm, String(ap.get("name", ""))], 11, ThemeFactory.COL_NEWSPRINT_INK, true)
		tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not boxed:
			tnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		th_hb.add_child(tnl)
		th_hb.add_child(UiWidgets.make_label("毛利+%s" % ThemeFactory.fmt_compact_money(mg_u), 11, ThemeFactory.COL_GREEN_DARK, true))
		shown_cnt += 1
		if shown_cnt >= 2:
			break


# ==================== 对照设计稿 #10：中关村科创股龙虎榜 + 本月我司经营快报（新增板块） ====================


static func _add_flash_row(parent: VBoxContainer, key_txt: String, val_txt: String, val_col: Color) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var k: Label = UiWidgets.make_label(key_txt, 12, ThemeFactory.COL_NEWSPRINT_SUB)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(k)
	row.add_child(UiWidgets.make_label(val_txt, 13, val_col, true))


static func _company_rating(state: GameState, net_v: int) -> Array:
	# 经营评级档位由「本月净利 vs 上月净利」实时算出（不写死）：返回 [档位, 依据说明]
	var prev_net: int = 0
	var has_prev: bool = false
	var hist: Array = state.history
	if hist.size() >= 2:
		var prev_sum: Dictionary = hist[hist.size() - 2] as Dictionary
		prev_net = int(prev_sum.get("gross_profit", 0)) + int(prev_sum.get("other_operating_rev", 0)) - int(prev_sum.get("fixed_cost", 0)) - int(prev_sum.get("operating_expense", 0))
		has_prev = true
	var mom_pct: float = 0.0
	if has_prev and prev_net != 0:
		mom_pct = (float(net_v) - float(prev_net)) / absf(float(prev_net)) * 100.0
	if net_v < 0:
		return ["差", "本月经营净利为负"]
	if net_v == 0:
		return ["中", "本月经营盈亏平衡"]
	if not has_prev:
		return ["良", "本月首度盈利，暂无环比样本"]
	if prev_net <= 0:
		return ["优", "由亏转盈，环比扭亏"]
	if net_v >= int(float(prev_net) * 1.1):
		return ["优", "环比增长 %.1f%%" % mom_pct]
	if net_v >= prev_net:
		return ["良", "环比增长 %.1f%%" % mom_pct]
	if net_v >= int(float(prev_net) * 0.8):
		return ["良", "环比回落 %.1f%%，仍保持盈利" % mom_pct]
	return ["中", "环比回落 %.1f%%，盈利承压" % mom_pct]


static func _make_company_flash_card(state: GameState) -> PanelContainer:
	# 本月我司经营快报卡（设计稿 #10 报头右上）：上月总营收 / 双轨支出 / 月净利（金色大数字）/ 经营评级
	var card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_CRIMSON, 12, 10)
	card.custom_minimum_size = Vector2(238, 0)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	v.add_child(UiWidgets.make_label("■ 本月我司经营快报", 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
	var sum: Dictionary = state.last_month_summary
	if sum.is_empty():
		var wait_lbl: Label = UiWidgets.make_label("首月尚未结算，本期暂无可披露的经营数据。", 12, ThemeFactory.COL_NEWSPRINT_SUB)
		wait_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(wait_lbl)
		return card
	var rev_v: int = int(sum.get("revenue", 0))
	var fixed_v: int = int(sum.get("fixed_cost", 0))
	var opex_v: int = int(sum.get("operating_expense", 0))
	var gp_v: int = int(sum.get("gross_profit", 0))
	var other_v: int = int(sum.get("other_operating_rev", 0))
	var cogs_v: int = maxi(0, rev_v - gp_v)
	var net_v: int = gp_v + other_v - fixed_v - opex_v
	var spend_v: int = fixed_v + opex_v
	_add_flash_row(v, "上月总营收", ("+" if rev_v > 0 else "") + ThemeFactory.fmt_compact_money(rev_v), ThemeFactory.COL_GREEN_DARK)
	if cogs_v > 0:
		_add_flash_row(v, "销售进货成本", "-" + ThemeFactory.fmt_compact_money(cogs_v), ThemeFactory.COL_NEWSPRINT_SUB)
	var spend_txt: String = ThemeFactory.fmt_compact_money(spend_v)
	if spend_v > 0:
		spend_txt = "-" + spend_txt
	_add_flash_row(v, "双轨固定+运营支出", spend_txt, ThemeFactory.COL_NEWSPRINT_CRIMSON)
	# 月净利：金色大数字（设计稿视觉焦点）
	var net_row: HBoxContainer = HBoxContainer.new()
	net_row.add_theme_constant_override("separation", 6)
	v.add_child(net_row)
	var net_key: Label = UiWidgets.make_label("月净利", 13, ThemeFactory.COL_NEWSPRINT_INK, true)
	net_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	net_row.add_child(net_key)
	var is_net_neg: bool = net_v < 0
	var net_pill: PanelContainer = PanelContainer.new()
	net_pill.add_theme_stylebox_override("panel", ThemeFactory.make_box(
		ThemeFactory.COL_RED_SOFT if is_net_neg else ThemeFactory.COL_AMBER_SOFT,
		ThemeFactory.COL_DANGER_BORDER if is_net_neg else ThemeFactory.COL_GOLD_LIGHT,
		8, 1, 9, 3
	))
	net_pill.add_child(UiWidgets.make_label(
		"%s%s" % ["+" if net_v > 0 else "", ThemeFactory.fmt_compact_money(net_v)],
		ThemeFactory.FONT_HERO,
		ThemeFactory.COL_RED_DARK if is_net_neg else ThemeFactory.COL_GOLD_DARK,
		true
	))
	net_row.add_child(net_pill)
	var cash_lbl: Label = UiWidgets.make_label("• 现金结余：%s" % ThemeFactory.fmt_compact_money(state.cash), 12, ThemeFactory.COL_NEWSPRINT_SUB)
	cash_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(cash_lbl)
	var rk: Array = _company_rating(state, net_v)
	var rate_lbl: Label = UiWidgets.make_label("• 评级：%s（%s）" % [String(rk[0]), String(rk[1])], 12, ThemeFactory.COL_NEWSPRINT_INK, true)
	rate_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(rate_lbl)
	return card


static func _stock_status_tag(chg: float) -> String:
	# 状态标签由当月涨跌幅分档实时得出（非写死文案）
	if chg >= 8.0:
		return "高增长"
	if chg >= 3.0:
		return "稳步上行"
	if chg <= -8.0:
		return "大幅回调"
	if chg <= -3.0:
		return "承压调整"
	return "窄幅震荡"


static func _collect_stock_leader_rows(state: GameState, max_rows: int) -> Array:
	# 龙虎榜取自 state.stocks（仅统计已挂牌个股）：领涨 3 + 领跌 3；涨跌 =（现价 − 前收盘）÷ 前收盘
	var rows: Array = []
	for s in StockSim.listed_stocks(state):
		var sd: Dictionary = s as Dictionary
		var pr: float = float(sd.get("price", 0.0))
		var prv: float = maxf(0.01, float(sd.get("prev_price", pr)))
		rows.append({
			"code": String(sd.get("code", "")),
			"name": String(sd.get("name", "")),
			"price": pr,
			"change_pct": snappedf(((pr - prv) / prv) * 100.0, 0.1),
		})
	if rows.is_empty():
		return []
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("change_pct", 0.0)) > float(b.get("change_pct", 0.0))
	)
	var half: int = ceili(float(max_rows) * 0.5)
	var picked: Array = []
	for i in range(mini(half, rows.size())):
		picked.append(rows[i])
	for j in range(maxi(0, rows.size() - half), rows.size()):
		var row_j: Dictionary = rows[j] as Dictionary
		var dup: bool = false
		for pi in range(picked.size()):
			var p: Dictionary = picked[pi] as Dictionary
			if String(p.get("code", "")) == String(row_j.get("code", "")):
				dup = true
				break
		if not dup:
			picked.append(row_j)
	picked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("change_pct", 0.0)) > float(b.get("change_pct", 0.0))
	)
	return picked


static func _add_stock_leader_row(parent: VBoxContainer, row: Dictionary) -> void:
	var chg: float = float(row.get("change_pct", 0.0))
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	var nm: Label = UiWidgets.make_label("【%s】" % String(row.get("name", "")), 12, ThemeFactory.COL_NEWSPRINT_INK, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(nm)
	h.add_child(UiWidgets.make_label("¥%.2f" % float(row.get("price", 0.0)), 12, ThemeFactory.COL_NEWSPRINT_SUB))
	if absf(chg) < 0.05:
		h.add_child(UiWidgets.make_label("0.0%", 12, ThemeFactory.COL_NEWSPRINT_SUB, true))
	else:
		var chg_txt: String = ("▲ +%.1f%%" % chg) if chg > 0.0 else ("▼ %.1f%%" % chg)
		h.add_child(UiWidgets.make_label(chg_txt, 12, ThemeFactory.COL_STOCK_UP if chg > 0.0 else ThemeFactory.COL_STOCK_DOWN, true))
	var up: bool = chg > 0.0
	h.add_child(UiWidgets.make_badge(_stock_status_tag(chg), ThemeFactory.COL_AMBER_SOFT if up else ThemeFactory.COL_NEWSPRINT_ALT, ThemeFactory.COL_AMBER_HOVER if up else ThemeFactory.COL_NEWSPRINT_INK))


static func _make_stock_leader_card(state: GameState, two_cols: bool = false) -> PanelContainer:
	# 中关村科创股龙虎榜（设计稿 #10 右下板块）：6 行实时行情；股市未开市时只给占位说明，绝不编造数据
	var card: PanelContainer = _make_newsprint_card(ThemeFactory.COL_NEWSPRINT_CRIMSON, 14, 11)
	if not two_cols:
		card.custom_minimum_size = Vector2(360, 0)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	v.add_child(UiWidgets.make_label("中关村科创股龙虎榜", 13, ThemeFactory.COL_NEWSPRINT_CRIMSON, true))
	v.add_child(UiWidgets.make_label("月度证券及科技商市价涨跌摘要", 12, ThemeFactory.COL_NEWSPRINT_SUB))
	if not StockSim.is_market_open(state):
		var wait_lbl: Label = UiWidgets.make_label("股市尚未开市：沪深交易所 1990年12月 鸣锣开业，本栏暂无科创股行情。", 12, ThemeFactory.COL_NEWSPRINT_SUB)
		wait_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(wait_lbl)
		return card
	var rows: Array = _collect_stock_leader_rows(state, 4)
	if rows.is_empty():
		var empty_lbl: Label = UiWidgets.make_label("沪深交易所已开市，但本月暂无挂牌个股行情。", 12, ThemeFactory.COL_NEWSPRINT_SUB)
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(empty_lbl)
		return card
	if two_cols:
		var cols: HBoxContainer = HBoxContainer.new()
		cols.add_theme_constant_override("separation", 16)
		v.add_child(cols)
		var half: int = ceili(float(rows.size()) * 0.5)
		var c1: VBoxContainer = VBoxContainer.new()
		c1.add_theme_constant_override("separation", 3)
		c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(c1)
		var c2: VBoxContainer = VBoxContainer.new()
		c2.add_theme_constant_override("separation", 3)
		c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(c2)
		for i in range(rows.size()):
			var row_i: Dictionary = rows[i] as Dictionary
			_add_stock_leader_row(c1 if i < half else c2, row_i)
	else:
		for ri in range(rows.size()):
			var row_r: Dictionary = rows[ri] as Dictionary
			_add_stock_leader_row(v, row_r)
	return card
