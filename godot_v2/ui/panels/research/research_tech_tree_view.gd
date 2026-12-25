class_name ResearchTechTreeView
extends RefCounted

# 18 节点真科技树页签外壳：桌面 DAG 画布 + 两档缩放 + 定位键；手机(<960) 18 点迷你网格 + 4 泳道单屏卡流

static var _selected_node_id: String = "cjk_kernel"
static var _mobile_lane: String = "A"
static var _detail_zoom: bool = false


static func reset_view_state() -> void:
	_selected_node_id = "cjk_kernel"
	_mobile_lane = "A"
	_detail_zoom = false


static func render_tech_tree(
	body: VBoxContainer,
	state: GameState,
	on_notify: Callable,
	on_refresh: Callable
) -> void:
	if state == null:
		return
	var views: Dictionary = {}
	var done_cnt: int = 0
	var first_active_id: String = ""
	var first_avail_id: String = ""
	for tp_v in OperationsSim.TECH_PLATFORMS:
		var nid: String = String((tp_v as Dictionary)["id"])
		var vw: Dictionary = OperationsSim.tech_node_view(state, nid)
		views[nid] = vw
		var st_s: String = String(vw.get("status_5state", "locked"))
		if st_s == "done":
			done_cnt += 1
		elif st_s == "researching" and first_active_id.is_empty():
			first_active_id = nid
		elif (st_s == "window" or st_s == "available") and first_avail_id.is_empty():
			first_avail_id = nid
	if not views.has(_selected_node_id):
		_selected_node_id = "cjk_kernel"

	# 顶部科研槽状态与快捷定位栏
	var max_slots: int = OperationsSim.max_tech_slots(state)
	var used_slots: int = state.active_tech_projects.size()
	body.add_child(UiWidgets.make_console_section_header(
		"18 节点公司级真科技树（已点亮 %d / 18 · 基础科研槽 %d / %d）" % [done_cnt, used_slots, max_slots],
		"独立科研槽不占用产品研发槽，经费随公司体量缩放；全树封顶品质 +6、提速 +28%、专利 1.35×"
	))

	var tool_row: HFlowContainer = HFlowContainer.new()
	tool_row.add_theme_constant_override("h_separation", 8)
	tool_row.add_theme_constant_override("v_separation", 6)
	body.add_child(tool_row)
	var b_loc_act: Button = Button.new()
	b_loc_act.text = "定位在研" if not first_active_id.is_empty() else "无在研节点"
	b_loc_act.disabled = first_active_id.is_empty()
	b_loc_act.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
	b_loc_act.mouse_filter = Control.MOUSE_FILTER_PASS
	ThemeFactory.style_ghost_button(b_loc_act, ThemeFactory.COL_AGENCY_DARK, 8)
	b_loc_act.pressed.connect(func() -> void:
		_selected_node_id = first_active_id
		_mobile_lane = String((views[first_active_id] as Dictionary).get("lane", "A"))
		on_refresh.call()
	)
	tool_row.add_child(b_loc_act)

	var b_loc_av: Button = Button.new()
	b_loc_av.text = "下一个可研" if not first_avail_id.is_empty() else "暂无可研"
	b_loc_av.disabled = first_avail_id.is_empty()
	b_loc_av.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
	b_loc_av.mouse_filter = Control.MOUSE_FILTER_PASS
	ThemeFactory.style_ghost_button(b_loc_av, ThemeFactory.COL_PRIMARY, 8)
	b_loc_av.pressed.connect(func() -> void:
		_selected_node_id = first_avail_id
		_mobile_lane = String((views[first_avail_id] as Dictionary).get("lane", "A"))
		on_refresh.call()
	)
	tool_row.add_child(b_loc_av)

	var vp_w: float = body.get_viewport_rect().size.x if body.is_inside_tree() else 1280.0
	var use_canvas: bool = vp_w >= (1120.0 if ThemeFactory.touch_mode_active else 960.0)
	if use_canvas:
		var b_zoom: Button = Button.new()
		b_zoom.text = "视图：细节" if _detail_zoom else "视图：概览"
		b_zoom.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
		b_zoom.mouse_filter = Control.MOUSE_FILTER_PASS
		ThemeFactory.style_ghost_button(b_zoom, ThemeFactory.COL_TEXT_SUB, 8)
		b_zoom.pressed.connect(func() -> void: _detail_zoom = not _detail_zoom; on_refresh.call())
		tool_row.add_child(b_zoom)

		var canvas: TechTreeCanvas = TechTreeCanvas.new()
		canvas.configure(views, _selected_node_id, _detail_zoom, vp_w)
		canvas.node_selected.connect(func(nid_s: String) -> void:
			_selected_node_id = nid_s
			on_refresh.call()
		)
		var canvas_wrap: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE)
		canvas_wrap.add_child(canvas)
		body.add_child(canvas_wrap)
	else:
		_render_mobile_lane_view(body, views, on_refresh)

	# 底部选中节点详情与立项操作卡（桌面与手机共用）
	_render_detail_card(body, state, views.get(_selected_node_id, {}) as Dictionary, views, on_notify, on_refresh)


static func _render_mobile_lane_view(body: VBoxContainer, views: Dictionary, on_refresh: Callable) -> void:
	# 手机端(<960)：18 点状态条 + 4 泳道分段胶囊，单泳道最多 5 节点纵向一屏放下
	var lane_idx: int = maxi(0, TechTreeCanvas.LANE_ORDER.find(_mobile_lane))
	body.add_child(UiWidgets.make_segmented_tab_bar([
		{"id": 0, "label": "A 软核", "icon": "research"},
		{"id": 1, "label": "C 生态", "icon": "projects"},
		{"id": 2, "label": "B 硬核", "icon": "factory"},
		{"id": 3, "label": "S 硅谷", "icon": "estate"},
	], lane_idx, func(idx: int) -> void:
		_mobile_lane = TechTreeCanvas.LANE_ORDER[clampi(idx, 0, 3)]
		on_refresh.call()
	, ThemeFactory.COL_PRIMARY))

	for tp_v in OperationsSim.TECH_PLATFORMS:
		var tp: Dictionary = tp_v as Dictionary
		if String(tp.get("lane", "A")) != _mobile_lane:
			continue
		var nid: String = String(tp["id"])
		var vw: Dictionary = views.get(nid, {}) as Dictionary
		var st_s: String = String(vw.get("status_5state", "locked"))
		var is_sel: bool = (nid == _selected_node_id)
		var acc: Color = ThemeFactory.COL_GREEN if st_s == "done" else (ThemeFactory.COL_AGENCY if st_s == "researching" else (ThemeFactory.COL_GOLD if st_s == "window" else ThemeFactory.COL_BORDER))
		var b_node: Button = Button.new()
		var st_lbl: String = {"done": "已点亮", "researching": "在研 %d%%" % int(vw.get("progress", 0)), "window": "风口窗", "available": "可攻关", "locked": "未达标"}.get(st_s, "")
		b_node.text = "%s (%d年) · %s" % [String(vw.get("name", nid)), int(vw.get("unlock_year", 1984)), st_lbl]
		b_node.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(38))
		b_node.mouse_filter = Control.MOUSE_FILTER_PASS
		if is_sel:
			ThemeFactory.style_accent_button(b_node, ThemeFactory.COL_BRAND_NAVY, ThemeFactory.COL_BRAND_NAVY_HOVER, Color.WHITE, 8)
		else:
			ThemeFactory.style_ghost_button(b_node, acc, 8)
		var nid_cap: String = nid
		b_node.pressed.connect(func() -> void: _selected_node_id = nid_cap; on_refresh.call())
		body.add_child(b_node)


static func _render_detail_card(
	body: VBoxContainer,
	state: GameState,
	vw: Dictionary,
	views: Dictionary,
	on_notify: Callable,
	on_refresh: Callable
) -> void:
	if vw.is_empty():
		return
	var nid: String = String(vw["id"])
	var st_s: String = String(vw["status_5state"])
	var acc_c: Color = ThemeFactory.COL_GREEN if st_s == "done" else (ThemeFactory.COL_AGENCY if st_s == "researching" else (ThemeFactory.COL_GOLD if st_s == "window" else ThemeFactory.COL_PRIMARY))
	var card: PanelContainer = UiWidgets.make_card(acc_c, ThemeFactory.COL_SURFACE_RAISED)
	body.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)

	var top: HFlowContainer = HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 6)
	vb.add_child(top)
	top.add_child(UiWidgets.make_badge(String(vw.get("scope", "")), ThemeFactory.COL_PURPLE_SOFT, ThemeFactory.COL_PURPLE))
	top.add_child(UiWidgets.make_badge("%d年+" % int(vw.get("unlock_year", 1984)), ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_TEXT_SUB))
	if bool(vw.get("window_active", false)) and st_s != "done":
		top.add_child(UiWidgets.make_badge("历史风口窗：经费 -25% · 工期 -1 月", ThemeFactory.COL_AMBER_SOFT, ThemeFactory.COL_AMBER))
	if not String(vw.get("cross_route_tag", "")).is_empty():
		top.add_child(UiWidgets.make_badge(String(vw["cross_route_tag"]), ThemeFactory.COL_AGENCY_SOFT, ThemeFactory.COL_AGENCY_DARK))

	vb.add_child(UiWidgets.make_label(String(vw.get("name", nid)), 15, ThemeFactory.COL_TEXT, true))
	vb.add_child(UiWidgets.make_label("永久收益：%s" % String(vw.get("effect_short", "")), 12, ThemeFactory.COL_GREEN_DARK if st_s == "done" else ThemeFactory.COL_AMBER, true))
	var pitch_l: Label = UiWidgets.make_label(String(vw.get("pitch", "")), 12, ThemeFactory.COL_TEXT_SUB)
	pitch_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(pitch_l)

	# 跨道前置快捷跳转胶囊
	var pre_all: Array = (vw.get("prereq", []) as Array) + (vw.get("prereq_any", []) as Array)
	if not pre_all.is_empty():
		var pr_row: HFlowContainer = HFlowContainer.new()
		pr_row.add_theme_constant_override("h_separation", 6)
		vb.add_child(pr_row)
		pr_row.add_child(UiWidgets.make_label("前置依赖：", 12, ThemeFactory.COL_MUTED))
		for pid_v in pre_all:
			var pid_s: String = String(pid_v)
			var pvw: Dictionary = views.get(pid_s, {}) as Dictionary
			var bp: Button = Button.new()
			bp.text = "%s%s" % ["✓ " if String(pvw.get("status_5state", "")) == "done" else "", String(pvw.get("name", pid_s))]
			bp.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(28))
			bp.mouse_filter = Control.MOUSE_FILTER_PASS
			ThemeFactory.style_ghost_button(bp, ThemeFactory.COL_GREEN_DARK if String(pvw.get("status_5state", "")) == "done" else ThemeFactory.COL_AGENCY_DARK, 8)
			bp.pressed.connect(func() -> void:
				_selected_node_id = pid_s
				_mobile_lane = String(pvw.get("lane", "A"))
				on_refresh.call()
			)
			pr_row.add_child(bp)

	# 在研进度与攻关小语
	if st_s == "researching":
		var rem_m: int = int(vw.get("remaining_months", 1))
		var story_line: String = String(vw.get("breakthrough_line", "")) if rem_m <= 1 else String(vw.get("blocked_line", ""))
		var sl: Label = UiWidgets.make_label("攻关进展（剩 %d 月 · %d%%）：%s" % [rem_m, int(vw.get("progress", 0)), story_line], 12, ThemeFactory.COL_AGENCY_DARK)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(sl)
	elif st_s == "locked":
		var ml: Label = UiWidgets.make_label("未满足条件：%s" % String(vw.get("missing_text", "")), 12, ThemeFactory.COL_MUTED)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(ml)

	var b_act: Button = Button.new()
	b_act.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(36))
	b_act.mouse_filter = Control.MOUSE_FILTER_PASS
	if st_s == "done":
		b_act.text = "已永久点亮生效"
		b_act.disabled = true
		ThemeFactory.style_ghost_button(b_act, ThemeFactory.COL_GREEN_DARK, 8)
	elif st_s == "researching":
		b_act.text = "基础科研槽攻关中（剩余 %d 月）" % int(vw.get("remaining_months", 1))
		b_act.disabled = true
		ThemeFactory.style_ghost_button(b_act, ThemeFactory.COL_AGENCY_DARK, 8)
	elif st_s == "locked":
		b_act.text = "暂未满足立项条件"
		b_act.disabled = true
		ThemeFactory.style_ghost_button(b_act, ThemeFactory.COL_MUTED, 8)
	else:
		var sc: int = int(vw.get("scaled_cost", 32000))
		var sm: int = int(vw.get("effective_months", 3))
		b_act.text = "攻关投入（%s · 约 %d 月）" % [ThemeFactory.fmt_compact_money(sc), sm]
		ThemeFactory.style_accent_button(b_act, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER, Color.WHITE, 8)
		UiWidgets.apply_affordability(b_act, state.cash, sc)
		b_act.pressed.connect(func() -> void: on_notify.call(OperationsSim.start_tech_node(state, nid), "fanfare"))
	vb.add_child(b_act)
