class_name ReportPanel
extends RefCounted

const ContractView := preload("res://ui/panels/trade_contract_view.gd")
const Review := preload("res://core/operating_review.gd")
const ReviewView := preload("res://ui/panels/operating_review_view.gd")

static var _receipts_collapsed: bool = true
static var _chart_mode: String = "cashflow"
static func reset_view_state() -> void:
	_receipts_collapsed = true
	_chart_mode = "cashflow"

# 数据全部来自 state.history 每期结算字段（sales_revenue + other_operating_rev / fixed_cost / operating_expense）。
class DualCostTrendChart extends Control:
	var history: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(0, 190)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_history(h: Array) -> void:
		history = h
		queue_redraw()

	func _short_date(date_s: String) -> String:
		if date_s.contains("年"):
			var yp: PackedStringArray = date_s.split("年", false, 1)
			if yp.size() == 2:
				return "%s.%s" % [yp[0].right(2), yp[1].replace("月", "")]
		var parts: PackedStringArray = date_s.replace("-", "/").split("/")
		if parts.size() >= 2:
			return "%s.%s" % [parts[0].right(2), parts[1]]
		return date_s.right(5)

	func _draw() -> void:
		var font: Font = ThemeFactory.get_cjk_font()
		draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.COL_SURFACE_ALT, true)
		draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.COL_CARD_BORDER, false, 1.0)
		var slice: Array = history.slice(maxi(0, history.size() - 12))
		if slice.is_empty():
			var msg: String = "推进首月结算后，此处自动绘制近 12 个月月度总营收与固定 / 运营双轨成本趋势"
			var ms: Vector2 = font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			draw_string(font, Vector2((size.x - ms.x) * 0.5, size.y * 0.5 + 5), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_MUTED)
			return
		var pad_l: float = 56.0
		var pad_r: float = 14.0
		var pad_t: float = 34.0
		var plot_w: float = maxf(120.0, size.x - pad_l - pad_r)
		var plot_h: float = maxf(64.0, size.y - pad_t - 30.0)
		var n: int = slice.size()
		var revs: Array = []
		var fixeds: Array = []
		var ops: Array = []
		var dts: Array = []
		var max_v: float = 10000.0
		for rec in slice:
			var rd: Dictionary = rec as Dictionary
			var rev: float = float(int(rd.get("sales_revenue", rd.get("revenue", 0))) + int(rd.get("other_operating_rev", 0)))
			var fx: float = float(int(rd.get("fixed_cost", 0)))
			var op: float = float(Review.operating_cost(rd))
			revs.append(rev)
			fixeds.append(fx)
			ops.append(op)
			dts.append(_short_date(String(rd.get("date", ""))))
			max_v = maxf(max_v, maxf(rev, maxf(fx, op)))
		var raw_span: float = maxf(10000.0, max_v * 1.12)
		var mag: float = pow(10.0, floorf(log(raw_span) / log(10.0)))
		var norm_s: float = raw_span / maxf(1.0, mag)
		var step_u: float = mag * (0.25 if norm_s <= 2.2 else (0.50 if norm_s <= 5.5 else 1.0))
		step_u = maxf(5000.0, step_u)
		var top_v: float = ceilf(raw_span / step_u) * step_u
		for g in range(5):
			var frac: float = float(g) / 4.0
			var gy: float = pad_t + plot_h * (1.0 - frac)
			draw_line(Vector2(pad_l, gy), Vector2(pad_l + plot_w, gy), ThemeFactory.COL_BORDER_LIGHT, 1.0)
			draw_string(font, Vector2(4.0, gy + 4.0), ThemeFactory.fmt_compact_money(int(round(top_v * frac))), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_MUTED)
		var eff_slots: int = maxi(4, n)
		var step: float = plot_w / float(eff_slots)
		var offset_x: float = pad_l + (plot_w - step * float(n)) * 0.5
		var bar_w: float = clampf(step * 0.42, 8.0, 26.0)
		var lbl_step: int = 1
		if step < 44.0:
			lbl_step = 2
		if step < 28.0:
			lbl_step = 3
		for i in range(n):
			var cx: float = offset_x + step * (float(i) + 0.5)
			var bh: float = plot_h * clampf(float(revs[i]) / maxf(1.0, top_v), 0.0, 1.0)
			draw_rect(Rect2(cx - bar_w * 0.5, pad_t + plot_h - bh, bar_w, maxf(2.0, bh)), ThemeFactory.COL_PRIMARY, true)
			if i % lbl_step == 0:
				var dstr: String = String(dts[i])
				var dw: float = font.get_string_size(dstr, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				draw_string(font, Vector2(cx - dw * 0.5, size.y - 8.0), dstr, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeFactory.COL_TEXT_SUB)
		_draw_series(fixeds, offset_x, step, pad_t, plot_h, top_v, ThemeFactory.COL_RED)
		_draw_series(ops, offset_x, step, pad_t, plot_h, top_v, ThemeFactory.COL_AGENCY)
		var lg_y: float = 15.0
		var lg_x: float = pad_l
		draw_rect(Rect2(lg_x, lg_y - 9.0, 11, 11), ThemeFactory.COL_PRIMARY, true)
		draw_string(font, Vector2(lg_x + 16.0, lg_y), "月度总营收", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT_SUB)
		var lx2: float = lg_x + 102.0
		draw_line(Vector2(lx2, lg_y - 4.0), Vector2(lx2 + 18.0, lg_y - 4.0), ThemeFactory.COL_RED, 2.6)
		draw_circle(Vector2(lx2 + 9.0, lg_y - 4.0), 3.2, ThemeFactory.COL_RED)
		draw_string(font, Vector2(lx2 + 23.0, lg_y), "固定成本", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT_SUB)
		var lx3: float = lx2 + 90.0
		draw_line(Vector2(lx3, lg_y - 4.0), Vector2(lx3 + 18.0, lg_y - 4.0), ThemeFactory.COL_AGENCY, 2.6)
		draw_circle(Vector2(lx3 + 9.0, lg_y - 4.0), 3.2, ThemeFactory.COL_AGENCY)
		draw_string(font, Vector2(lx3 + 23.0, lg_y), "运营成本", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeFactory.COL_TEXT_SUB)

	func _draw_series(vals: Array, offset_x: float, step: float, pad_t: float, plot_h: float, top_v: float, col: Color) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(vals.size()):
			var cx: float = offset_x + step * (float(i) + 0.5)
			var vy: float = pad_t + plot_h * (1.0 - clampf(float(vals[i]) / maxf(1.0, top_v), 0.0, 1.0))
			pts.append(Vector2(cx, vy))
		if pts.size() >= 2:
			draw_polyline(pts, col, 2.4, true)
		for pt in pts:
			draw_circle(pt, 3.4, col)
			draw_circle(pt, 1.6, Color.WHITE)



static func render(
	body: VBoxContainer,
	state: GameState,
	data: DataLoader,
	active_tab: int,
	on_tab: Callable,
	on_notify: Callable,
	on_open_panel: Callable
) -> void:
	if active_tab == 5:
		ReviewView.render(body, state, data, on_tab, on_open_panel)
		return
	if active_tab == 4:
		ContractView.render(body, state, data, on_tab, on_notify, on_open_panel)
		return
	body.add_theme_constant_override("separation", 6)
	var rk: Dictionary = RivalAiSim.company_rankings(state, data)
	var my_rank: int = int(rk.get("player_rank", 31))
	var tot_co: int = int(rk.get("total", 31))

	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	body.add_child(krow)
	var ev_now: Dictionary = ProgressionSim.evaluate_final_score(state, data)
	krow.add_child(UiWidgets.make_kpi_tile("公司净资产", ThemeFactory.fmt_compact_money(state.net_worth(data)), ThemeFactory.COL_PRIMARY))
	krow.add_child(UiWidgets.make_kpi_tile("可用现金", ThemeFactory.fmt_compact_money(state.cash), ThemeFactory.COL_GREEN_DARK))
	krow.add_child(UiWidgets.make_kpi_tile("中关村财富排名 · 按估值", "第 %d / %d 名" % [my_rank, tot_co], ThemeFactory.COL_AMBER_HOVER if my_rank <= 3 else ThemeFactory.COL_AGENCY))
	krow.add_child(UiWidgets.make_kpi_tile("当前终局预估评级", "%s级 · %d/%d分" % [String(ev_now.get("grade", "C")), int(ev_now.get("score", 0)), int(ev_now.get("score_max", ProgressionSim.SCORE_MAX))], ThemeFactory.COL_GOLD))

	# 顶部页签组：经营总览驾驶舱 / 分年代阶段目标链 / 中关村财富榜 / 里程碑与峰会奖杯
	var era_rep: Array = QuestSim.all_eras_report(state, data).filter(func(er: Dictionary) -> bool: return not er.skipped_by_scenario)
	var claimable_cnt: int = 0
	var done_era_cnt: int = 0
	for er_it in era_rep:
		var erd: Dictionary = er_it as Dictionary
		if bool(erd.get("can_claim", false)):
			claimable_cnt += 1
		if bool(erd.get("main_done", false)):
			done_era_cnt += 1
	var quest_tab_lbl: String = "分年代阶段目标链 (%d/%d%s)" % [
		done_era_cnt, era_rep.size(), (" · ★可领奖" if claimable_cnt > 0 else "")
	]
	var tab_hb: HBoxContainer = HBoxContainer.new()
	tab_hb.add_theme_constant_override("separation", 8)
	body.add_child(tab_hb)
	var compact := ThemeFactory.touch_mode_active
	if compact:
		quest_tab_lbl = "阶段目标 %d/%d%s" % [done_era_cnt, era_rep.size(), " · 可领奖" if claimable_cnt > 0 else ""]
	var seg_bar: Control = UiWidgets.make_unified_segmented_tab_bar([
		{"id": 0, "label": "经营总览" if compact else "经营总览与荣誉殿堂", "icon": "report", "accent": ThemeFactory.COL_PRIMARY},
		{"id": 1, "label": quest_tab_lbl, "icon": "trophy", "accent": ThemeFactory.COL_GOLD},
		{"id": 2, "label": "财富榜" if compact else "中关村%d强财富榜" % tot_co, "icon": "company", "accent": ThemeFactory.COL_AGENCY},
		{"id": 3, "label": "里程碑与奖杯" if compact else "%d项里程碑与峰会奖杯" % data.milestones.size(), "icon": "projects", "accent": ThemeFactory.COL_AMBER_HOVER},
	], active_tab, func(sel_id: Variant) -> void:
		on_tab.call(int(sel_id))
	, ThemeFactory.COL_PRIMARY)
	seg_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_hb.add_child(seg_bar)
	ExecBriefPanel.add_shortcut(tab_hb, state, data, on_open_panel, body if active_tab == 0 else null)

	if active_tab == 1:
		_render_era_quests_tab(body, era_rep, state, data, on_notify)
		return
	if active_tab == 2:
		_render_rankings_tab(body, rk, my_rank, tot_co)
		return
	if active_tab == 3:
		_render_milestones_awards_tab(body, state, data, on_open_panel)
		return

	V38StrategyWidgets.render_mandate_strip(body, state, data, on_notify, false)
	V38StrategyWidgets.render_doctrine_card(body, state)
	ContractView.overview(body, state, on_tab, on_notify)
	_render_financial_overview_tab(body, era_rep, rk, my_rank, state, data, on_tab, on_notify, on_open_panel, ev_now)


static func _render_era_quests_tab(
	body: VBoxContainer,
	era_rep: Array,
	state: GameState,
	data: DataLoader,
	on_notify: Callable
) -> void:
	var mode_tags: Array[String] = []
	mode_tags.append("%d—%d · %d 个月" % [state.start_year, TurnEngine.scenario_end_year(state), (TurnEngine.scenario_end_year(state) - state.start_year + 1) * 12])
	if state.hardcore_mode:
		mode_tags.append("★ 硬核企业家挑战")
	if state.endless_mode:
		mode_tags.append("∞ %d 年起续玩" % (TurnEngine.scenario_end_year(state) + 1))
	body.add_child(UiWidgets.make_console_section_header(
		"分年代双路径阶段目标链（%s）" % " · ".join(mode_tags),
		"只统计本局可参与的时代。主线任选一条，支线可提高奖金，收官时自动补领。",
		ThemeFactory.FONT_SECTION
	))

	for raw_er in era_rep:
		var er: Dictionary = raw_er as Dictionary
		var eid: String = String(er.get("id", ""))
		var sy: int = int(er.get("start_year", 1984))
		var ey: int = int(er.get("end_year", 2026))
		var skipped: bool = bool(er.get("skipped_by_scenario", false))
		var is_cur: bool = bool(er.get("is_current_era", false))
		var is_future: bool = state.year < sy
		var main_done: bool = bool(er.get("main_done", false))
		var claimed: bool = bool(er.get("claimed", false))
		var can_claim: bool = bool(er.get("can_claim", false))

		var acc_c: Color = ThemeFactory.COL_GOLD if (can_claim or is_cur) else (ThemeFactory.COL_GREEN if claimed else ThemeFactory.COL_BORDER)
		var bg_c: Color = ThemeFactory.COL_SURFACE_WARNING if can_claim else (ThemeFactory.COL_SURFACE_SAGE if claimed else (ThemeFactory.COL_SURFACE_WARM if is_cur else ThemeFactory.COL_SURFACE_ALT))
		var card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(acc_c, bg_c, false, 12, 10)
		body.add_child(card)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 7)
		card.add_child(vb)

		var hdr: HBoxContainer = HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 8)
		vb.add_child(hdr)
		var status_txt: String = "剧本跳过" if skipped else ("待进入 (%d年开启)" % sy if is_future else ("★ 已达成 · 待领奖" if can_claim else ("✓ 已授勋" if claimed else ("● 当前时代" if is_cur else "历史阶段"))))
		var status_bg: Color = ThemeFactory.COL_SURFACE_SOFT if (skipped or is_future) else (ThemeFactory.COL_GOLD if can_claim else (ThemeFactory.COL_GREEN if claimed else ThemeFactory.COL_PRIMARY))
		var status_fg: Color = ThemeFactory.COL_MUTED if (skipped or is_future) else Color.WHITE
		hdr.add_child(UiWidgets.make_badge(status_txt, status_bg, status_fg))

		var title_l: Label = UiWidgets.make_label("%s · %s（荣誉称号：「%s」）" % [
			String(er.get("era_label", "")), String(er.get("title", "")), String(er.get("badge_title", ""))
		], ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_MUTED if (skipped or is_future) else ThemeFactory.COL_TEXT, true)
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hdr.add_child(title_l)

		var rew_s: String = "声望 +%d · 奖金 %s%s" % [
			int(er.get("reward_rep", 4)),
			ThemeFactory.fmt_compact_money(int(er.get("reward_cash", 0))),
			" · 展销免冷却" if bool(er.get("reward_free_expo", false)) else "",
		]
		hdr.add_child(UiWidgets.make_badge(rew_s, ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER_HOVER))

		if can_claim:
			var eid_cap: String = eid
			var b_clm: Button = Button.new()
			b_clm.text = "领取阶段奖励"
			b_clm.custom_minimum_size = Vector2(124, ThemeFactory.eff_btn_height(30.0))
			ThemeFactory.style_role_button(b_clm, "gold", 6)
			UiWidgets.attach_button_juice(b_clm)
			b_clm.pressed.connect(func() -> void: on_notify.call(QuestSim.claim_era_reward(state, data, eid_cap), "fanfare"))
			hdr.add_child(b_clm)

		if skipped:
			vb.add_child(UiWidgets.make_label("本局选择 %d 年剧本起步，该早期时代章节自动归档跳过。" % state.start_year, ThemeFactory.FONT_META, ThemeFactory.COL_MUTED))
			continue

		# 双路径主线卡片并列展示
		var paths_hb: HBoxContainer = HBoxContainer.new()
		paths_hb.add_theme_constant_override("separation", 10)
		vb.add_child(paths_hb)
		var paths_arr: Array = er.get("paths", [])
		for pi in range(paths_arr.size()):
			var pd: Dictionary = paths_arr[pi] as Dictionary
			var p_done: bool = bool(pd.get("done", false))
			var p_box: PanelContainer = PanelContainer.new()
			p_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p_box.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(
				ThemeFactory.COL_GREEN_SOFT if p_done else ThemeFactory.COL_BAY_BG,
				ThemeFactory.COL_POSITIVE_BORDER if p_done else ThemeFactory.COL_BAY_BORDER,
				9, 6
			))
			paths_hb.add_child(p_box)
			var pv: VBoxContainer = VBoxContainer.new()
			pv.add_theme_constant_override("separation", 4)
			p_box.add_child(pv)
			var ph: HBoxContainer = HBoxContainer.new()
			ph.add_theme_constant_override("separation", 6)
			pv.add_child(ph)
			ph.add_child(UiWidgets.make_badge("主线路径 %s" % ("A" if pi == 0 else "B"), ThemeFactory.COL_PRIMARY if pi == 0 else ThemeFactory.COL_AGENCY, Color.WHITE))
			var pl: Label = UiWidgets.make_label(String(pd.get("label", "")), ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK if p_done else ThemeFactory.COL_TEXT, true)
			pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ph.add_child(pl)
			var pb: ProgressBar = ProgressBar.new()
			pb.min_value = 0.0
			pb.max_value = 100.0
			pb.value = clampf(float(pd.get("ratio", 0.0)) * 100.0, 0.0, 100.0)
			pb.show_percentage = false
			pb.custom_minimum_size = Vector2(0, 7)
			pb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GREEN if p_done else (ThemeFactory.COL_PRIMARY if pi == 0 else ThemeFactory.COL_AGENCY), Color(0, 0, 0, 0), 3, 0, 0, 0))
			pv.add_child(pb)
			pv.add_child(UiWidgets.make_label(("✓ 已达成 · " if p_done else "当前进度：") + String(pd.get("progress_text", "")), ThemeFactory.FONT_META, ThemeFactory.COL_GREEN_DARK if p_done else ThemeFactory.COL_TEXT_SUB, p_done))

		# 3 项支线目标三联展示
		var sides_arr: Array = er.get("sides", [])
		if not sides_arr.is_empty():
			var side_metrics: Array = []
			for si in range(sides_arr.size()):
				var sd: Dictionary = sides_arr[si] as Dictionary
				var s_done: bool = bool(sd.get("done", false))
				side_metrics.append({
					"label": "支线%d · %s" % [si + 1, String(sd.get("label", ""))],
					"value": ("✓ " if s_done else "") + String(sd.get("progress_text", "")),
					"color": ThemeFactory.COL_GREEN_DARK if s_done else ThemeFactory.COL_TEXT_SUB,
				})
			vb.add_child(UiWidgets.make_metric_triplet_bay(side_metrics, true))


static func _render_financial_overview_tab(
	body: VBoxContainer,
	era_rep: Array,
	rk: Dictionary,
	my_rank: int,
	state: GameState,
	data: DataLoader,
	on_tab: Callable,
	on_notify: Callable,
	on_open_panel: Callable,
	ev_now: Dictionary = {}
) -> void:
	if ev_now.is_empty():
		ev_now = ProgressionSim.evaluate_final_score(state, data)
	var talent := state.founder_talent()
	var founder_box := PanelContainer.new()
	founder_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	founder_box.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 8, 1, 10, 3))
	body.add_child(founder_box)
	var founder := UiWidgets.make_label("创始人 %s · %s · ★ %s · %s" % [
		state.founder_name, state.protagonist_title, talent.title, talent.desc
	], 12, ThemeFactory.COL_PRIMARY, true)
	founder.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	founder_box.add_child(founder)
	body.add_child(ReportCurtainView.build_curtain_card(state, data, false, on_open_panel, on_tab))
	EmpireView.add_summary(body, state, data)
	ReportCurtainView.render_replacement(body, state, data, on_open_panel)
	if state.turn_index > 0 and not state.last_decision_receipts.is_empty():
		var rcp_list: Array = state.last_decision_receipts
		var has_rcp: bool = true
		var rcp_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE_RAISED)
		body.add_child(rcp_card)
		var rcp_v: VBoxContainer = VBoxContainer.new()
		rcp_v.add_theme_constant_override("separation", 4)
		rcp_card.add_child(rcp_v)
		var rcp_hdr: HBoxContainer = HBoxContainer.new()
		rcp_hdr.add_theme_constant_override("separation", 8)
		rcp_v.add_child(rcp_hdr)
		var rcp_t: Label = UiWidgets.make_label("上月战略拍板回执（%d 项）" % rcp_list.size(), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
		rcp_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rcp_t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rcp_hdr.add_child(rcp_t)
		if has_rcp:
			var b_fold: Button = Button.new()
			b_fold.text = "展开" if _receipts_collapsed else "收起"
			b_fold.custom_minimum_size = Vector2(52, 22)
			ThemeFactory.style_accent_button(b_fold, ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER, ThemeFactory.COL_TEXT, 5)
			b_fold.pressed.connect(func() -> void:
				_receipts_collapsed = not _receipts_collapsed
				on_tab.call(0)
			)
			rcp_hdr.add_child(b_fold)
			if not _receipts_collapsed:
				for rc_raw in rcp_list.slice(0, 3):
					var rc: Dictionary = rc_raw as Dictionary
					var tone_s: String = String(rc.get("tone", "neutral"))
					var rc_col: Color = ThemeFactory.COL_GREEN_DARK if tone_s == "good" else (ThemeFactory.COL_RED_DARK if tone_s == "bad" else (ThemeFactory.COL_AMBER_HOVER if tone_s == "warn" else ThemeFactory.COL_TEXT))
					var rl: Label = UiWidgets.make_label("• 【%s · %s】→ %s" % [String(rc.get("action", "")), String(rc.get("target", "")), String(rc.get("outcome", ""))], ThemeFactory.FONT_META, rc_col, tone_s == "good" or tone_s == "bad")
					rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					rcp_v.add_child(rl)

	if state.debt > 0:
		var dcard: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_RED, ThemeFactory.COL_RED_SOFT)
		body.add_child(dcard)
		var dhb: HBoxContainer = HBoxContainer.new()
		dhb.add_theme_constant_override("separation", 8)
		dcard.add_child(dhb)
		var dl: Label = UiWidgets.make_label("负债 %s · 月利率 %.2f%%（月息 %s）。还款前请预留工资、租金和进货款。" % [ThemeFactory.fmt_compact_money(state.debt), state.debt_monthly_rate * 100.0, ThemeFactory.fmt_compact_money(state.debt_interest())], ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK, true)
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if state.grace_months_left() > 0:
			dl.text += " 免息剩余 %d 个月，%s 恢复新贷。" % [state.grace_months_left(), TradeContracts.month_label(state.bridge_loan_freeze_until)]
		dhb.add_child(dl)
		var repay_opts: Array = []
		var q1_d: int = maxi(10000, int(round(float(state.debt) * 0.25 / 10000.0)) * 10000)
		var q2_d: int = maxi(50000, int(round(float(state.debt) * 0.50 / 10000.0)) * 10000)
		for cand_amt in [q1_d, q2_d]:
			if cand_amt < state.debt and (repay_opts.is_empty() or int(repay_opts[0]["amt"]) != cand_amt):
				repay_opts.append({"amt": cand_amt, "label": "还款 %s" % ThemeFactory.fmt_compact_money(cand_amt)})
		repay_opts.append({"amt": state.debt, "label": "全额清债 (%s)" % ThemeFactory.fmt_compact_money(state.debt)})
		for ro in repay_opts:
			dhb.add_child(FinanceStocksView.repayment_button(state, data, ro.amt, ro.label, on_notify))

	# ---------------- 对照设计稿 #11：总裁驾驶舱核心双栏（左：四年代进度轴+双轨主线 ｜ 右：12月现金流图+全村财富榜） ----------------
	var vp_w_rep: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1366.0
	var two_col_rep: bool = ThemeFactory.responsive_grid_columns(vp_w_rep, 2, 440.0) >= 2
	var hero_split: BoxContainer = HBoxContainer.new() if two_col_rep else VBoxContainer.new()
	hero_split.add_theme_constant_override("separation", 12)
	body.add_child(hero_split)

	# 左栏：四年代进度轴 + 当前时代双轨主线与支线进度卡
	var cur_er: Dictionary = {}
	for er_cand in era_rep:
		var erd_c: Dictionary = er_cand as Dictionary
		if bool(erd_c.get("can_claim", false)) or bool(erd_c.get("is_current_era", false)):
			cur_er = erd_c
			if bool(erd_c.get("can_claim", false)):
				break
	if cur_er.is_empty() and not era_rep.is_empty():
		cur_er = era_rep[0 if state.year < int(era_rep[0].start_year) else -1] as Dictionary

	var q_can_claim_top: bool = bool(cur_er.get("can_claim", false))
	var left_quest_card: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_GOLD if q_can_claim_top else ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE_WARM, q_can_claim_top, ThemeFactory.CARD_PAD_X, 4)
	left_quest_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_quest_card.size_flags_stretch_ratio = 0.96
	hero_split.add_child(left_quest_card)
	var lqv: VBoxContainer = VBoxContainer.new()
	lqv.add_theme_constant_override("separation", 2)
	left_quest_card.add_child(lqv)

	var lq_hdr: HBoxContainer = HBoxContainer.new()
	lq_hdr.add_theme_constant_override("separation", 6)
	lqv.add_child(lq_hdr)
	lq_hdr.add_child(UiWidgets.make_badge(String(cur_er.get("era_label", "1984-1992")), ThemeFactory.COL_PRIMARY, Color.WHITE))
	var lq_tl: Label = UiWidgets.make_label(String(cur_er.get("title", "电子一条街起步")), ThemeFactory.FONT_CARD_TITLE, ThemeFactory.COL_TEXT, true)
	lq_tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lq_tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lq_hdr.add_child(lq_tl)
	var b_q_goto: Button = Button.new()
	b_q_goto.text = "查看目标链 →"
	ThemeFactory.style_ghost_button(b_q_goto, ThemeFactory.COL_PRIMARY, 6)
	b_q_goto.pressed.connect(func() -> void: on_tab.call(1))
	lq_hdr.add_child(b_q_goto)

	# 四年代横向进度轴（80s PC启蒙 -> 90s 互联网浪潮 -> 00s 移动互联 -> 10s-20s AI信创）
	var stepper_bay: PanelContainer = PanelContainer.new()
	stepper_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 8, 4))
	lqv.add_child(stepper_bay)
	var st_hb: HBoxContainer = HBoxContainer.new()
	st_hb.add_theme_constant_override("separation", 4)
	stepper_bay.add_child(st_hb)
	var short_tags: Array = []
	for era in era_rep:
		short_tags.append({1984: "80s PC", 1993: "90s 互联", 2001: "00s 移动", 2013: "10s-20s AI"}.get(int(era.start_year), str(era.start_year)))
	for ei in range(mini(4, era_rep.size())):
		var ed: Dictionary = era_rep[ei] as Dictionary
		var e_done: bool = bool(ed.get("main_done", false)) or bool(ed.get("claimed", false))
		var e_cur: bool = bool(ed.get("is_current_era", false))
		var e_skip: bool = bool(ed.get("skipped_by_scenario", false))
		if ei > 0:
			var conn: ColorRect = ColorRect.new()
			conn.color = ThemeFactory.COL_PRIMARY if e_done else (ThemeFactory.COL_GOLD if e_cur else ThemeFactory.COL_BORDER)
			conn.custom_minimum_size = Vector2(14, 2)
			conn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			st_hb.add_child(conn)
		var step_p: PanelContainer = PanelContainer.new()
		step_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sp_bg: Color = ThemeFactory.COL_GREEN_SOFT if e_done else (ThemeFactory.COL_AMBER_SOFT if e_cur else ThemeFactory.COL_SURFACE_RAISED)
		var sp_bd: Color = ThemeFactory.COL_PRIMARY if e_done else (ThemeFactory.COL_GOLD if e_cur else ThemeFactory.COL_BORDER_LIGHT)
		step_p.add_theme_stylebox_override("panel", ThemeFactory.make_box(sp_bg, sp_bd, 7, 2 if e_cur else 1, 5, 4))
		st_hb.add_child(step_p)
		var mark_pre: String = "✓ " if e_done else ("● " if e_cur else ("— " if e_skip else "○ "))
		var sp_lbl: Label = UiWidgets.make_label(mark_pre + String(short_tags[ei]), 11, ThemeFactory.COL_GREEN_DARK if e_done else (ThemeFactory.COL_AMBER_HOVER if e_cur else ThemeFactory.COL_MUTED), e_done or e_cur)
		sp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		step_p.add_child(sp_lbl)

	# 双轨主线任务凹槽（路径A / 或 OR / 路径B + 领奖按钮）
	var dual_bay: PanelContainer = PanelContainer.new()
	dual_bay.add_theme_stylebox_override("panel", UiWidgets.make_recessed_bay(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_CARD_BORDER, 9, 4))
	lqv.add_child(dual_bay)
	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 3)
	dual_bay.add_child(dv)
	dv.add_child(UiWidgets.make_label("双轨主线任务（达成任意一条即可完成本阶段）", 12, ThemeFactory.COL_TEXT_SUB, true))
	var paths_cur: Array = cur_er.get("paths", [])
	for pi_c in range(paths_cur.size()):
		if pi_c == 1:
			var or_l: Label = UiWidgets.make_label("────────  或 OR  ────────", 11, ThemeFactory.COL_TEXT_SUB)
			or_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dv.add_child(or_l)
		var pd_c: Dictionary = paths_cur[pi_c] as Dictionary
		var p_ok: bool = bool(pd_c.get("done", false))
		var pr_hb: HBoxContainer = HBoxContainer.new()
		pr_hb.add_theme_constant_override("separation", 6)
		dv.add_child(pr_hb)
		var p_txt_c: String = String(pd_c.get("label", "")).replace("企业估值跻身中关村前 10 名", "估值进中关村前10名").replace("累计营业总收入突破 ¥1,500,000", "累计营收突破 ¥150万")
		var p_lbl_c: Label = UiWidgets.make_label(p_txt_c, 12, ThemeFactory.COL_GREEN_DARK if p_ok else ThemeFactory.COL_TEXT, true)
		p_lbl_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_lbl_c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pr_hb.add_child(p_lbl_c)
		pr_hb.add_child(UiWidgets.make_badge(("达成 ✓" if p_ok else String(pd_c.get("progress_text", ""))), ThemeFactory.COL_PRIMARY if p_ok else ThemeFactory.COL_SURFACE_ALT, Color.WHITE if p_ok else ThemeFactory.COL_TEXT_SUB))

	if q_can_claim_top:
		var q_id_c: String = String(cur_er.get("id", ""))
		var b_qc: Button = Button.new()
		b_qc.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(34.0))
		b_qc.text = "★ 领取阶段主线奖励（称号「%s」· +%s）" % [String(cur_er.get("badge_title", "")), ThemeFactory.fmt_compact_money(int(cur_er.get("reward_cash", 0)))]
		ThemeFactory.style_role_button(b_qc, "gold", 7)
		UiWidgets.attach_button_juice(b_qc)
		b_qc.pressed.connect(func() -> void: on_notify.call(QuestSim.claim_era_reward(state, data, q_id_c), "fanfare"))
		dv.add_child(b_qc)

	# 支线目标进度条列表
	var sides_cur: Array = cur_er.get("sides", [])
	if not sides_cur.is_empty():
		var sv_box: VBoxContainer = VBoxContainer.new()
		sv_box.add_theme_constant_override("separation", 2)
		lqv.add_child(sv_box)
		sv_box.add_child(UiWidgets.make_label("阶段支线加成进度（完成越多领奖奖金越高）", 11, ThemeFactory.COL_TEXT_SUB, true))
		for sd_it in sides_cur:
			var sd_c: Dictionary = sd_it as Dictionary
			var s_ok: bool = bool(sd_c.get("done", false))
			var sh_r: HBoxContainer = HBoxContainer.new()
			sh_r.add_theme_constant_override("separation", 8)
			sv_box.add_child(sh_r)
			var sl_c: Label = UiWidgets.make_label("• " + String(sd_c.get("label", "")), 11, ThemeFactory.COL_TEXT, s_ok)
			sl_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl_c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sl_c.tooltip_text = String(sd_c.get("label", ""))
			sh_r.add_child(sl_c)
			var spb: ProgressBar = ProgressBar.new()
			spb.max_value = 100.0
			spb.value = 100.0 if s_ok else clampf(float(sd_c.get("ratio", 0.0)) * 100.0, 0.0, 100.0)
			spb.show_percentage = false
			spb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			spb.custom_minimum_size = Vector2(72, 7)
			spb.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BAY_BORDER, 3, 0, 0, 0))
			spb.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_PRIMARY if s_ok else ThemeFactory.COL_GOLD, Color(0, 0, 0, 0), 3, 0, 0, 0))
			sh_r.add_child(spb)
			var st_r_l: Label = UiWidgets.make_label(("已完成 ✓" if s_ok else String(sd_c.get("progress_text", ""))), 11, ThemeFactory.COL_GREEN_DARK if s_ok else ThemeFactory.COL_TEXT_SUB, s_ok)
			st_r_l.custom_minimum_size = Vector2(128, 0)
			st_r_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			sh_r.add_child(st_r_l)

	# 右栏：近 12 个月营收与双轨现金流趋势图 + 中关村全村实时财富榜 Top 5
	var right_cockpit: UiWidgets.GameStageFrame = UiWidgets.make_stage_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE_WARM, false, 11, 5)
	right_cockpit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_cockpit.size_flags_stretch_ratio = 1.08
	hero_split.add_child(right_cockpit)
	var rcv: VBoxContainer = VBoxContainer.new()
	rcv.add_theme_constant_override("separation", 2)
	right_cockpit.add_child(rcv)

	# 合一高清趋势图（首屏完整露出 + 2 档一键切换）
	var ch_hdr: HBoxContainer = HBoxContainer.new()
	ch_hdr.add_theme_constant_override("separation", 8)
	rcv.add_child(ch_hdr)
	var is_cf_mode: bool = (_chart_mode != "dual_cost")
	var ch_sh: VBoxContainer = UiWidgets.make_section_header(
		"近 12 个月营收与现金流趋势" if is_cf_mode else "近 12 个月营收与双轨成本趋势",
		""
	)
	ch_sh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_hdr.add_child(ch_sh)
	var mode_sw: HBoxContainer = HBoxContainer.new()
	mode_sw.add_theme_constant_override("separation", 4)
	mode_sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ch_hdr.add_child(mode_sw)
	for m_it in [{"id": "cashflow", "lbl": "现金流"}, {"id": "dual_cost", "lbl": "双轨成本"}]:
		var mb: Button = Button.new()
		mb.text = String(m_it["lbl"])
		mb.custom_minimum_size = Vector2(68, 24)
		mb.add_theme_font_size_override("font_size", 11)
		var is_act_m: bool = (String(m_it["id"]) == ("cashflow" if is_cf_mode else "dual_cost"))
		UiWidgets.style_console_key(mb, is_act_m, ThemeFactory.COL_PRIMARY, false)
		var mid_cap: String = String(m_it["id"])
		mb.pressed.connect(func() -> void:
			_chart_mode = mid_cap
			on_tab.call(0)
		)
		mode_sw.add_child(mb)
	if is_cf_mode:
		var chart: UiWidgets.CashflowChart = UiWidgets.CashflowChart.new()
		chart.custom_minimum_size = Vector2(0, 132)
		chart.set_history(state.history)
		rcv.add_child(chart)
	else:
		var dual_chart: DualCostTrendChart = DualCostTrendChart.new()
		dual_chart.custom_minimum_size = Vector2(0, 132)
		dual_chart.set_history(state.history)
		rcv.add_child(dual_chart)

	var gap_v: int = int(rk.get("gap_to_next", 0))
	var tot_co_rep: int = int(rk.get("total", rk.get("list", []).size()))
	var gap_s := "位居榜首" if my_rank == 1 else ("距上一名差 %s" % ThemeFactory.fmt_compact_money(gap_v) if gap_v > 0 else "同估值按声望排序")
	rcv.add_child(UiWidgets.make_section_header("中关村 %d 强实时财富榜" % tot_co_rep, "我方估值 %s · 第 %d 名 · %s" % [ThemeFactory.fmt_compact_money(int(rk.get("player_value", 0))), my_rank, gap_s]))

	var rk_list: Array = rk.get("list", [])
	var top_value: int = maxi(1, int((rk_list[0] as Dictionary).get("value", 1))) if not rk_list.is_empty() else 1
	var shown_player: bool = false
	for i in range(mini(5, rk_list.size())):
		var co: Dictionary = rk_list[i]
		var is_p: bool = bool(co.get("is_player", false))
		if is_p:
			shown_player = true
		var rrow: PanelContainer = PanelContainer.new()
		rrow.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT if is_p else ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_GOLD if is_p else ThemeFactory.COL_BORDER_LIGHT, 7, 2 if is_p else 1, 8, 3))
		rcv.add_child(rrow)
		var rhb: HBoxContainer = HBoxContainer.new()
		rhb.add_theme_constant_override("separation", 6)
		rrow.add_child(rhb)
		rhb.add_child(UiWidgets.make_badge("#%d" % (i + 1), ThemeFactory.COL_GOLD if is_p else (ThemeFactory.COL_AMBER_SOFT if i < 3 else ThemeFactory.COL_SURFACE_SOFT), Color.WHITE if is_p else (ThemeFactory.COL_AMBER_HOVER if i < 3 else ThemeFactory.COL_TEXT_SUB)))
		var cnl: Label = UiWidgets.make_label(("★ " if is_p else "") + String(co["name"]) + ("（我方）" if is_p else ""), 12, ThemeFactory.COL_AMBER_HOVER if is_p else ThemeFactory.COL_TEXT, is_p or i < 3)
		cnl.custom_minimum_size = Vector2(138, 0)
		cnl.clip_text = true
		rhb.add_child(cnl)
		var rbar: ProgressBar = ProgressBar.new()
		rbar.max_value = 100.0
		rbar.value = clampf(float(int(co["value"])) / float(top_value) * 100.0, 6.0, 100.0)
		rbar.show_percentage = false
		rbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rbar.custom_minimum_size = Vector2(0, 7)
		rbar.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, Color(0, 0, 0, 0), 3, 0, 0, 0))
		rbar.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD if is_p else ThemeFactory.COL_BORDER, Color(0, 0, 0, 0), 3, 0, 0, 0))
		rhb.add_child(rbar)
		var rval_l: Label = UiWidgets.make_label(ThemeFactory.fmt_compact_money(int(co["value"])), 12, ThemeFactory.COL_AMBER_HOVER if is_p else ThemeFactory.COL_TEXT_SUB, true)
		rval_l.custom_minimum_size = Vector2(72, 0)
		rval_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rhb.add_child(rval_l)
	if not shown_player and my_rank >= 1 and my_rank <= rk_list.size():
		var me_c: Dictionary = rk_list[my_rank - 1]
		var me_row: PanelContainer = PanelContainer.new()
		me_row.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_GOLD, 7, 2, 8, 3))
		rcv.add_child(me_row)
		var mhb: HBoxContainer = HBoxContainer.new()
		mhb.add_theme_constant_override("separation", 6)
		me_row.add_child(mhb)
		mhb.add_child(UiWidgets.make_badge("第%d名" % my_rank, ThemeFactory.COL_GOLD, ThemeFactory.COL_BRAND_NAVY))
		var mnl: Label = UiWidgets.make_label("★ %s（我方企业）" % String(me_c["name"]), 12, ThemeFactory.COL_AMBER_HOVER, true)
		mnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mnl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mhb.add_child(mnl)
		mhb.add_child(UiWidgets.make_label(ThemeFactory.fmt_compact_money(int(me_c["value"])), 12, ThemeFactory.COL_AMBER_HOVER, true))

	# ---------------- 下方辅助归因：上月损益快览 + 净资产构成 + 峰会奖杯 ----------------
	var ab_r: Dictionary = state.asset_breakdown(data)
	var sum_r: Dictionary = state.last_month_summary
	if not sum_r.is_empty():
		var led_row: HBoxContainer = HBoxContainer.new()
		led_row.add_theme_constant_override("separation", 10)
		body.add_child(led_row)
		var gp_v: int = int(sum_r.get("gross_profit", int(sum_r.get("sales_revenue", 0)) - int(sum_r.get("sales_cogs", 0))))
		var mcd_v: int = int(sum_r.get("month_cash_delta", sum_r.get("net_delta", 0)))
		var inv_end_v: int = int(sum_r.get("inventory_cost_end", int(ab_r.get("inventory_cost", 0))))
		var fin_in_v: int = int(sum_r.get("financing_in", 0))
		var fin_out_v: int = int(sum_r.get("financing_out", 0))
		led_row.add_child(UiWidgets.make_kpi_tile("上月销售毛利", ("%s%s" % ["+" if gp_v >= 0 else "", ThemeFactory.fmt_compact_money(gp_v)]), ThemeFactory.COL_GREEN_DARK if gp_v >= 0 else ThemeFactory.COL_RED_DARK))
		led_row.add_child(UiWidgets.make_kpi_tile("整月现金增减", ("%s%s" % ["+" if mcd_v >= 0 else "", ThemeFactory.fmt_compact_money(mcd_v)]), ThemeFactory.COL_GREEN_DARK if mcd_v >= 0 else ThemeFactory.COL_RED_DARK))
		led_row.add_child(UiWidgets.make_kpi_tile("上月期末库存", ThemeFactory.fmt_compact_money(inv_end_v), ThemeFactory.COL_PRIMARY))
		var fin_txt: String = "无借贷/募资"
		if fin_in_v > 0 and fin_out_v > 0:
			fin_txt = "+%s / -%s" % [ThemeFactory.fmt_compact_money(fin_in_v), ThemeFactory.fmt_compact_money(fin_out_v)]
		elif fin_in_v > 0:
			fin_txt = "流入 +%s" % ThemeFactory.fmt_compact_money(fin_in_v)
		elif fin_out_v > 0:
			fin_txt = "流出 -%s" % ThemeFactory.fmt_compact_money(fin_out_v)
		led_row.add_child(UiWidgets.make_kpi_tile("融资流动（借款/IPO/分红）", fin_txt, ThemeFactory.COL_PURPLE if fin_in_v > 0 else ThemeFactory.COL_TEXT_SUB))

	var asset_bar: PanelContainer = PanelContainer.new()
	asset_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_WARM, ThemeFactory.COL_BORDER_LIGHT, 9, 1, 12, 6))
	body.add_child(asset_bar)
	var asset_lbl: Label = UiWidgets.make_label("净资产构成（%s）：可用现金 %s − 负债 %s + 持股账面市值 %s + 自持房产/土地 %s + 库存成本 %s + 售后设备 %s" % [
		ThemeFactory.fmt_compact_money(int(ab_r["net_worth"])),
		ThemeFactory.fmt_compact_money(int(ab_r["cash"])),
		ThemeFactory.fmt_compact_money(int(ab_r["debt"])),
		ThemeFactory.fmt_compact_money(int(ab_r["stock_value"])),
		ThemeFactory.fmt_compact_money(int(ab_r["estate_value"])),
		ThemeFactory.fmt_compact_money(int(ab_r["inventory_cost"])),
		ThemeFactory.fmt_compact_money(int(ab_r["service_equipment"])),
	], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB, true)
	asset_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	asset_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	asset_bar.add_child(asset_lbl)

	if not state.last_turn_breakdown.is_empty():
		var bd: Dictionary = state.last_turn_breakdown
		var bd_card: PanelContainer = PanelContainer.new()
		bd_card.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER_LIGHT, 10, 1, 12, 7))
		body.add_child(bd_card)
		var pat_rev_v: int = int(bd.get("patent_rev", 0))
		var prop_rev_v: int = int(bd.get("property_rev", 0))
		var wages := int(bd.get("payroll", 0)) + int(bd.get("frontline_payroll", 0))
		var pilot := int(bd.get("pilot_stock_transfer", 0))
		var inv_buy_v: int = int(bd.get("inventory_purchase", 0)) - pilot
		var pat_rev_s: String = " + 专利版税 %s" % ThemeFactory.fmt_compact_money(pat_rev_v) if pat_rev_v > 0 else ""
		var prop_rev_s: String = " + 物业收租 %s" % ThemeFactory.fmt_compact_money(prop_rev_v) if prop_rev_v > 0 else ""
		var inv_buy_s: String = " · 本月进货投入 %s（入库计成本）" % ThemeFactory.fmt_compact_money(inv_buy_v) if inv_buy_v > 0 else ""
		if pilot > 0:
			inv_buy_s += " · 试产转入库存 %s（已从立项费转出，本月未重复付款）" % ThemeFactory.fmt_compact_money(pilot)
		var bd_l1: Label = UiWidgets.make_label("上月商品营收 %s（零售及分销 %d 件）%s%s − 工资 %s − 房租 %s − 广宣 %s − 息/法务 %s（管理降本省 %s）%s" % [
			ThemeFactory.fmt_compact_money(int(bd.get("sales_revenue", bd.get("revenue", 0)))),
			int(bd.get("units", 0)),
			pat_rev_s,
			prop_rev_s,
			ThemeFactory.fmt_compact_money(wages),
			ThemeFactory.fmt_compact_money(int(bd.get("rent", 0))),
			ThemeFactory.fmt_compact_money(int(bd.get("ad_spend", 0))),
			ThemeFactory.fmt_compact_money(int(bd.get("interest", 0)) + int(bd.get("shield_cost", 0))),
			ThemeFactory.fmt_compact_money(int(bd.get("cost_saved", 0))),
			inv_buy_s,
		], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT, true)
		bd_l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var bd_vb: VBoxContainer = VBoxContainer.new()
		bd_vb.add_theme_constant_override("separation", 4)
		bd_card.add_child(bd_vb)
		bd_vb.add_child(bd_l1)
		var service_cost := int(bd.get("service_cost", 0))
		ReviewView.append_market_notes(bd_vb, state, service_cost)
		# v3.0.1 负现金流最大出血点自动高亮（sources/sinks 归因补齐）
		var net_m_cf: int = int(bd.get("month_cash_delta", int(state.last_month_summary.get("net_delta", 0))))
		if net_m_cf < 0:
			var sink := Review.largest_cash_outflow(bd)
			if not sink.is_empty():
				var sink_l: Label = UiWidgets.make_label("本月现金净流出 %s，最大支出为【%s】%s，占已列支出的 %d%%。" % [
					ThemeFactory.fmt_compact_money(-net_m_cf), sink.label, ThemeFactory.fmt_compact_money(sink.amount), sink.percent
				], ThemeFactory.FONT_META, ThemeFactory.COL_RED_DARK, true)
				sink_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				bd_vb.add_child(sink_l)

	body.add_child(UiWidgets.make_score_diagnosis_card(ev_now, state.bankrupt, func(bd_id: String) -> void:
		match bd_id:
			"own_rd":
				if ProgressionSim.is_unlocked(state, "research"): on_open_panel.call("research")
				else: on_notify.call({"ok": false, "msg": "【研发中心】尚未解锁：招募首位研发人才或推进至 1984年04月 自动开启！"}, "alert")
			"ipo": on_open_panel.call("stocks")
			"net_worth", "reputation": on_open_panel.call("market")
			"ecosystem":
				if ProgressionSim.is_unlocked(state, "rivalry"): on_open_panel.call("rivalry")
				else: on_notify.call({"ok": false, "msg": "【商战外交】尚未解锁：1985年04月或声望达 24 / 首款自研上市后开启！"}, "alert")
			"milestones": on_tab.call(3)
	))

	# 年度中关村科技峰会荣誉柜
	var aw_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
	body.add_child(aw_card)
	var awv: VBoxContainer = VBoxContainer.new()
	awv.add_theme_constant_override("separation", 6)
	aw_card.add_child(awv)
	awv.add_child(UiWidgets.make_section_header("年度中关村科技峰会荣誉柜（已获 %d 届大奖）" % state.annual_awards.size(), "每年 12 月评选：最佳自研科技、最佳雇主与商业领航者大奖"))
	var aw_flow: HBoxContainer = HBoxContainer.new()
	aw_flow.add_theme_constant_override("separation", 8)
	awv.add_child(aw_flow)
	for ai in range(mini(2, state.annual_awards.size())):
		var aw_r: PanelContainer = _build_award_row(state.annual_awards[ai], true)
		aw_flow.add_child(aw_r)
	if state.annual_awards.is_empty():
		var best_own_sc: int = 0
		for op_sc in state.own_products:
			best_own_sc = maxi(best_own_sc, int(op_sc.get("weighted_score", 0)))
		var thr_r: Dictionary = ProgressionSim.annual_award_thresholds(state.year)
		var goal_lbl: Label = UiWidgets.make_label("本年冲奖标尺：自研评分 ≥ %d 分（当前最高 %d） · 团队 ≥ %d 人且均忠 ≥ 80 · 或年末估值进前 3" % [int(thr_r["score_bar"]), best_own_sc, int(thr_r["min_emp"])], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
		goal_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		goal_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		aw_flow.add_child(goal_lbl)

	# 创业里程碑成就与名人堂快捷入口（保留 E2E 断言「中关村名人堂评价」）
	var ms_hdr: HBoxContainer = HBoxContainer.new()
	body.add_child(ms_hdr)
	var ms_t: VBoxContainer = UiWidgets.make_section_header("创业里程碑成就（已达成 %d / %d）" % [state.achieved_milestones.size(), data.milestones.size()], "每达成一项自动奖励现金、声望并同步解锁 Steam 成就")
	ms_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ms_hdr.add_child(ms_t)
	var b_hof: Button = Button.new()
	b_hof.text = "中关村名人堂评价"
	ThemeFactory.style_role_button(b_hof, "gold", 7)
	UiWidgets.attach_button_juice(b_hof)
	b_hof.pressed.connect(func() -> void: on_open_panel.call("ending"))
	ms_hdr.add_child(b_hof)

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	body.add_child(_build_milestones_grid(state, data, vp_w))

	if not state.chronicle.is_empty():
		body.add_child(UiWidgets.make_section_header("企业创业编年史（共记录 %d 项大事记）" % state.chronicle.size(), "自动铭刻创立、自研神作、专利授权、地标置业、战略并购、敲钟上市与时代抉择"))
		var chr_box: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_PRIMARY, ThemeFactory.COL_SURFACE)
		body.add_child(chr_box)
		var chr_v: VBoxContainer = VBoxContainer.new()
		chr_v.add_theme_constant_override("separation", 4)
		chr_box.add_child(chr_v)
		for ci_r in range(mini(6, state.chronicle.size())):
			var ce_r: Dictionary = state.chronicle[ci_r]
			var cr_h: HBoxContainer = HBoxContainer.new()
			cr_h.add_theme_constant_override("separation", 8)
			chr_v.add_child(cr_h)
			var dl_r: Label = UiWidgets.make_label(String(ce_r.get("date", "")), ThemeFactory.FONT_META, ThemeFactory.COL_MUTED, true)
			dl_r.custom_minimum_size = Vector2(78, 0)
			cr_h.add_child(dl_r)
			cr_h.add_child(UiWidgets.make_badge(String(ce_r.get("tag", "事件")), ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))
			var tl_r: Label = UiWidgets.make_label(String(ce_r.get("text", "")), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT)
			tl_r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tl_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cr_h.add_child(tl_r)

	if not state.history.is_empty():
		var start_i: int = maxi(0, state.history.size() - 6)
		for i in range(state.history.size() - 1, start_i - 1, -1):
			var rec: Dictionary = state.history[i]
			var cash_chg: int = int(rec.get("month_cash_delta", rec.get("net_delta", 0)))
			var rc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if cash_chg >= 0 else ThemeFactory.COL_RED, ThemeFactory.COL_SURFACE_ALT)
			body.add_child(rc)
			var rh: HBoxContainer = HBoxContainer.new()
			rh.add_theme_constant_override("separation", 8)
			rc.add_child(rh)
			var d_l: Label = UiWidgets.make_label(String(rec["date"]), ThemeFactory.FONT_BODY, ThemeFactory.COL_TEXT, true)
			d_l.custom_minimum_size = Vector2(90, 0)
			rh.add_child(d_l)
			var gp_h: int = int(rec.get("gross_profit", 0))
			var sr_h: int = int(rec.get("sales_revenue", rec.get("revenue", 0)))
			var sc_h: int = int(rec.get("sales_cogs", 0))
			var fin_h: int = int(rec.get("financing_net", 0))
			var fin_s_h: String = "  |  融资 %s%s" % ["+" if fin_h >= 0 else "", ThemeFactory.fmt_compact_money(fin_h)] if fin_h != 0 else ""
			var mid_txt: String = "毛利 %s（销 %s − 成 %s）  |  固定 -%s%s" % [
				ThemeFactory.fmt_compact_money(gp_h),
				ThemeFactory.fmt_compact_money(sr_h),
				ThemeFactory.fmt_compact_money(sc_h),
				ThemeFactory.fmt_compact_money(int(rec.get("fixed_cost", 0))),
				fin_s_h,
			] if rec.has("gross_profit") else "营收 %s（%d台）  |  工资+房租+利息 -%s" % [
				ThemeFactory.fmt_compact_money(int(rec.get("revenue", 0))),
				int(rec.get("units", 0)),
				ThemeFactory.fmt_compact_money(int(rec.get("fixed_cost", 0))),
			]
			var mid: Label = UiWidgets.make_label(mid_txt, ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
			mid.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rh.add_child(mid)
			rh.add_child(UiWidgets.make_label("现金 %s%s" % ["+" if cash_chg >= 0 else "", ThemeFactory.fmt_compact_money(cash_chg)], ThemeFactory.FONT_BODY, ThemeFactory.COL_GREEN_DARK if cash_chg >= 0 else ThemeFactory.COL_RED_DARK, true))


# 估值分项与名次取自同一份榜单快照，财务页仍独立展示账面净资产。
static func _render_rankings_tab(body: VBoxContainer, rk: Dictionary, my_rank: int, tot_co: int) -> void:
	var valuation: Dictionary = rk.get("valuation", {})
	body.add_child(UiWidgets.make_console_section_header(
		"我方企业估值 %s · 第 %d / %d 名" % [ThemeFactory.fmt_compact_money(int(rk.get("player_value", 0))), my_rank, tot_co],
		"财富榜按企业估值排序。自研迭代、盈利代理与子公司经营可提升估值。渠道价值已计入品牌，按近一年真实销量与毛利核算。物业按预计挂牌净价折算，账面净资产仍按市价。"
	))
	var parts := HFlowContainer.new()
	parts.add_theme_constant_override("h_separation", 6)
	parts.add_theme_constant_override("v_separation", 4)
	body.add_child(parts)
	for item in [["net_worth", "净资产"], ["earnings", "近 36 个月盈利贡献"], ["technology", "自研技术"], ["pipeline", "在研项目"], ["brand", "品牌与渠道"], ["subsidiary", "子公司业务"], ["estate_adjustment", "物业变现折价"]]:
		if item[0] in ["subsidiary", "estate_adjustment"] and int(valuation.get(item[0], 0)) == 0:
			continue
		var amount := ThemeFactory.fmt_compact_money(int(valuation.get(item[0], 0)))
		parts.add_child(UiWidgets.make_badge("%s %s" % [item[1], amount], ThemeFactory.COL_PRIMARY_SOFT if item[0] == "net_worth" else ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT))
	if int(valuation.get("channel", 0)) > 0:
		parts.add_child(UiWidgets.make_badge("其中渠道 %s" % ThemeFactory.fmt_compact_money(valuation.channel), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
	var rk_list: Array = rk.get("list", [])
	if rk_list.is_empty():
		# V2.8 统一空态块：财富榜无数据时给出可读的空态，而不是一行灰字
		body.add_child(UiWidgets.make_empty_state("暂无财富榜数据。", "全村公司排行将在首个结算月后自动生成", "", true))
		return
	var top_value: int = maxi(1, int((rk_list[0] as Dictionary).get("value", 1)))
	var vp_w_rk: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1366.0
	var grid_rk: GridContainer = GridContainer.new()
	grid_rk.columns = ThemeFactory.responsive_grid_columns(vp_w_rk, 2, 430.0)
	grid_rk.add_theme_constant_override("h_separation", 10)
	grid_rk.add_theme_constant_override("v_separation", 5)
	body.add_child(grid_rk)
	for i in range(rk_list.size()):
		var co: Dictionary = rk_list[i] as Dictionary
		var is_p: bool = bool(co.get("is_player", false))
		var row_c: PanelContainer = PanelContainer.new()
		row_c.add_theme_stylebox_override("panel", ThemeFactory.make_box(
			ThemeFactory.COL_AMBER_SOFT if is_p else ThemeFactory.COL_SURFACE_RAISED,
			ThemeFactory.COL_GOLD if is_p else ThemeFactory.COL_BORDER_LIGHT, 7, 2 if is_p else 1, 8, 3))
		row_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid_rk.add_child(row_c)
		var rh: HBoxContainer = HBoxContainer.new()
		rh.add_theme_constant_override("separation", 6)
		row_c.add_child(rh)
		rh.add_child(UiWidgets.make_badge("#%d" % (i + 1), ThemeFactory.COL_GOLD if is_p else (ThemeFactory.COL_AMBER_SOFT if i < 3 else ThemeFactory.COL_SURFACE_SOFT), Color.WHITE if is_p else (ThemeFactory.COL_AMBER_HOVER if i < 3 else ThemeFactory.COL_TEXT_SUB)))
		var nm_l: Label = UiWidgets.make_label(("★ " if is_p else "") + String(co.get("name", "")), ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER if is_p else ThemeFactory.COL_TEXT, is_p or i < 3)
		nm_l.custom_minimum_size = Vector2(112, 0)
		nm_l.clip_text = true
		rh.add_child(nm_l)
		var rbar: ProgressBar = ProgressBar.new()
		rbar.max_value = 100.0
		rbar.value = clampf(float(int(co.get("value", 0))) / float(top_value) * 100.0, 3.0, 100.0)
		rbar.show_percentage = false
		rbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rbar.custom_minimum_size = Vector2(0, 7)
		rbar.add_theme_stylebox_override("background", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, Color(0, 0, 0, 0), 3, 0, 0, 0))
		rbar.add_theme_stylebox_override("fill", ThemeFactory.make_box(ThemeFactory.COL_GOLD if is_p else ThemeFactory.COL_BORDER, Color(0, 0, 0, 0), 3, 0, 0, 0))
		rh.add_child(rbar)
		var val_l: Label = UiWidgets.make_label(ThemeFactory.fmt_compact_money(int(co.get("value", 0))), ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER if is_p else ThemeFactory.COL_TEXT_SUB, true)
		val_l.custom_minimum_size = Vector2(72, 0)
		val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rh.add_child(val_l)
		if bool(co.get("ipo", false)):
			rh.add_child(UiWidgets.make_badge("已IPO", ThemeFactory.COL_PRIMARY_SOFT, ThemeFactory.COL_PRIMARY))


# 对照设计稿 #11 页签「N项里程碑与峰会奖杯」：全量里程碑清单 + 年度峰会奖杯陈列
static func _render_milestones_awards_tab(body: VBoxContainer, state: GameState, data: DataLoader, on_open_panel: Callable) -> void:
	body.add_child(UiWidgets.make_console_section_header(
		"%d 项创业里程碑与中关村科技峰会奖杯" % data.milestones.size(),
		"每达成一项里程碑自动奖励现金与声望并同步解锁 Steam 成就；年度峰会奖杯按每年 12 月评奖记录永久陈列",
		ThemeFactory.FONT_SECTION
	))
	var pg: Dictionary = ProgressionSim.protagonist_goal_info(state, data)
	var pg_done: bool = bool(pg.get("done", false))
	var pg_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if pg_done else ThemeFactory.COL_GOLD, ThemeFactory.COL_GREEN_SOFT if pg_done else ThemeFactory.COL_SURFACE_WARM)
	body.add_child(pg_card)
	var pg_row: HBoxContainer = HBoxContainer.new()
	pg_row.add_theme_constant_override("separation", 8)
	pg_card.add_child(pg_row)
	var pg_lbl: Label = UiWidgets.make_label("【%s · 专属人生目标】%s：%s" % [state.protagonist_title, String(pg.get("title", "")), String(pg.get("desc", ""))], 12, ThemeFactory.COL_GREEN_DARK if pg_done else ThemeFactory.COL_TEXT, true)
	pg_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pg_row.add_child(pg_lbl)
	pg_row.add_child(UiWidgets.make_badge("✓ 已圆梦 (+6声望·终局加分)" if pg_done else "进行中 (奖+6声望)", ThemeFactory.COL_GREEN if pg_done else ThemeFactory.COL_AMBER_SOFT, Color.WHITE if pg_done else ThemeFactory.COL_AMBER_HOVER))
	var vp_w_ms: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1366.0
	body.add_child(_build_milestones_grid(state, data, vp_w_ms))

	var aw_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
	body.add_child(aw_card)
	var awv: VBoxContainer = VBoxContainer.new()
	awv.add_theme_constant_override("separation", 6)
	aw_card.add_child(awv)
	awv.add_child(UiWidgets.make_section_header("年度中关村科技峰会奖杯陈列（已获 %d 届大奖）" % state.annual_awards.size(), "每年 12 月评选：最佳自研科技、最佳雇主与商业领航者大奖"))
	if state.annual_awards.is_empty():
		# V2.8 统一空态块：尚未获奖时展示空态块，与其他面板空态保持同形
		awv.add_child(UiWidgets.make_empty_state("尚未获得峰会大奖", "每年 12 月按自研评分、团队口碑与企业估值排名评选。", "", true))
	for aw in state.annual_awards:
		awv.add_child(_build_award_row(aw, false))

	var act_ms: HBoxContainer = HBoxContainer.new()
	act_ms.add_theme_constant_override("separation", 10)
	body.add_child(act_ms)
	var b_hof_ms: Button = Button.new()
	b_hof_ms.text = "前往名人堂查看 %d 项成就 →" % ProfileStore.ACHIEVEMENTS.size()
	ThemeFactory.style_role_button(b_hof_ms, "gold", 7)
	UiWidgets.attach_button_juice(b_hof_ms)
	b_hof_ms.pressed.connect(func() -> void: on_open_panel.call("hall_of_fame", 0))
	act_ms.add_child(b_hof_ms)


static func _build_milestones_grid(state: GameState, data: DataLoader, vp_w: float) -> GridContainer:
	var grid_ms: GridContainer = GridContainer.new()
	grid_ms.columns = ThemeFactory.responsive_grid_columns(vp_w, 2, 430.0)
	grid_ms.add_theme_constant_override("h_separation", 10)
	grid_ms.add_theme_constant_override("v_separation", 6)
	for ms in data.milestones:
		var mid: String = String(ms["id"])
		var done: bool = state.achieved_milestones.has(mid)
		var mc: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GREEN if done else ThemeFactory.COL_BORDER, ThemeFactory.COL_GREEN_SOFT if done else ThemeFactory.COL_SURFACE_ALT)
		mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid_ms.add_child(mc)
		var mh: HBoxContainer = HBoxContainer.new()
		mh.add_theme_constant_override("separation", 8)
		mc.add_child(mh)
		var era_ms: String = String(ms.get("era_hint", ""))
		var title_ms: String = ("【%s】" % era_ms) if not era_ms.is_empty() else ""
		var ml: Label = UiWidgets.make_label("%s%s · %s" % [title_ms, String(ms["title"]), String(ms["desc"])], ThemeFactory.FONT_META, ThemeFactory.COL_TEXT if done else ThemeFactory.COL_MUTED, done)
		ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mh.add_child(ml)
		mh.add_child(UiWidgets.make_badge(String(state.achieved_milestones.get(mid, "未达成")) if done else "奖%s" % ThemeFactory.fmt_compact_money(int(ms["reward_cash"])), ThemeFactory.COL_GREEN if done else ThemeFactory.COL_AMBER_SOFT, Color.WHITE if done else ThemeFactory.COL_AMBER_HOVER))
	return grid_ms


static func _build_award_row(aw: Dictionary, expand_h: bool) -> PanelContainer:
	var aw_r: PanelContainer = PanelContainer.new()
	if expand_h:
		aw_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aw_r.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_AMBER, 8, 1, 10, 5))
	var aw_vb: VBoxContainer = VBoxContainer.new()
	aw_vb.add_theme_constant_override("separation", 2)
	aw_r.add_child(aw_vb)
	aw_vb.add_child(UiWidgets.make_label("%d 年度峰会 · 全村第 %d 名（奖金 %s）" % [int(aw["year"]), int(aw.get("rank", 1)), ThemeFactory.fmt_compact_money(int(aw.get("bonus_cash", 0)))], ThemeFactory.FONT_META, ThemeFactory.COL_AMBER_HOVER, true))
	var al: Label = UiWidgets.make_label(" · ".join(aw.get("awards", [])), ThemeFactory.FONT_META, ThemeFactory.COL_TEXT_SUB)
	al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aw_vb.add_child(al)
	return aw_r
