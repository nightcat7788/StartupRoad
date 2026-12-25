class_name TechTreeCanvas
extends Control

# 18 节点真科技树自绘 DAG 画布（桌面 4 泳道 A/C/B/S × 4 时代列，C 夹中使跨道连线最短；_draw 零每帧分配）

signal node_selected(node_id: String)

const LANE_ORDER: Array[String] = ["A", "C", "B", "S"]
const LANE_TITLES: Dictionary = {
	"A": "A · 软件内核",
	"C": "C · 商业生态",
	"B": "B · 硬件芯片",
	"S": "S · 硅谷前沿",
}

# 18 节点网格列坐标（0..4），保证 4 泳道无重叠且跨道汇聚清晰
const NODE_COL: Dictionary = {
	"cjk_kernel": 0, "gui_sdk": 1, "net_protocol": 2, "saas_engine": 3, "cloud_arch": 4,
	"erp_workflow": 0, "multimedia_3d": 1, "search_bigdata": 2, "open_platform_kit": 3, "ai_foundation": 4,
	"cad_pcb": 0, "smt_yield": 1, "soc_arch": 2, "mobile_integration": 3, "domestic_silicon": 4,
	"sv_compiler_os": 2, "sv_global_cloud": 3, "sv_ai_kernel": 4,
}

var _views: Dictionary = {}
var _rects: Dictionary = {}
var _edges: Array = []
var _selected_id: String = "cjk_kernel"
var _hovered_id: String = ""
var _ancestors: Dictionary = {}
var _descendants: Dictionary = {}
var _detail_zoom: bool = false
var _hint_vp_w: float = 1280.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func configure(views_by_id: Dictionary, selected_id: String, detail_zoom: bool, vp_w: float = 1280.0) -> void:
	_views = views_by_id
	_selected_id = selected_id
	_detail_zoom = detail_zoom
	_hint_vp_w = vp_w if vp_w > 100.0 else 1280.0
	_rebuild_layout()
	_rebuild_highlight_sets()
	queue_redraw()


func _rebuild_layout() -> void:
	_rects.clear()
	_edges.clear()
	var vp_w: float = get_viewport_rect().size.x if is_inside_tree() else _hint_vp_w
	var max_inner_w: float = maxf(680.0, minf(980.0, vp_w - 180.0))
	var pad_l: float = 88.0
	var gx: float = 16.0 if _detail_zoom else 12.0
	var raw_cw: float = 148.0 if _detail_zoom else 120.0
	var fit_cw: float = floorf((max_inner_w - pad_l - 4.0 * gx - 12.0) / 5.0)
	var cw: float = clampf(minf(raw_cw, fit_cw), 96.0, 148.0)
	var ch: float = 62.0 if _detail_zoom else 52.0
	var gy: float = 20.0 if _detail_zoom else 14.0
	var pad_t: float = 18.0
	var total_w: float = pad_l + 5.0 * cw + 4.0 * gx + 12.0
	var total_h: float = pad_t + 4.0 * ch + 3.0 * gy + 16.0
	custom_minimum_size = Vector2(total_w, total_h)

	for tp_v in OperationsSim.TECH_PLATFORMS:
		var tp: Dictionary = tp_v as Dictionary
		var nid: String = String(tp["id"])
		var lane: String = String(tp.get("lane", "A"))
		var row_i: int = maxi(0, LANE_ORDER.find(lane))
		var col_i: int = int(NODE_COL.get(nid, 0))
		var rx: float = pad_l + float(col_i) * (cw + gx)
		var ry: float = pad_t + float(row_i) * (ch + gy)
		_rects[nid] = Rect2(rx, ry, cw, ch)

	for tp_v2 in OperationsSim.TECH_PLATFORMS:
		var tp2: Dictionary = tp_v2 as Dictionary
		var to_id: String = String(tp2["id"])
		for pre_id in (tp2.get("prereq", []) as Array):
			_edges.append({"from": String(pre_id), "to": to_id, "any": false})
		for any_id in (tp2.get("prereq_any", []) as Array):
			_edges.append({"from": String(any_id), "to": to_id, "any": true})


func _rebuild_highlight_sets() -> void:
	_ancestors.clear()
	_descendants.clear()
	if _selected_id.is_empty():
		return
	var q_up: Array[String] = [_selected_id]
	while not q_up.is_empty():
		var cur: String = q_up.pop_front()
		for e_v in _edges:
			var e: Dictionary = e_v as Dictionary
			if String(e["to"]) == cur:
				var f: String = String(e["from"])
				if not _ancestors.has(f):
					_ancestors[f] = true
					q_up.append(f)
	var q_dn: Array[String] = [_selected_id]
	while not q_dn.is_empty():
		var cur2: String = q_dn.pop_front()
		for e_v2 in _edges:
			var e2: Dictionary = e_v2 as Dictionary
			if String(e2["from"]) == cur2:
				var t: String = String(e2["to"])
				if not _descendants.has(t):
					_descendants[t] = true
					q_dn.append(t)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var next_h: String = ""
		for nid in _rects.keys():
			if (_rects[nid] as Rect2).has_point(mm.position):
				next_h = String(nid)
				break
		if next_h != _hovered_id:
			_hovered_id = next_h
			queue_redraw()
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			for nid in _rects.keys():
				if (_rects[nid] as Rect2).has_point(mb.position):
					node_selected.emit(String(nid))
					accept_event()
					return


func _draw() -> void:
	var f_reg: Font = ThemeFactory.get_cjk_font()
	var f_bold: Font = ThemeFactory.get_bold_font()
	# 背景底板
	draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.COL_SURFACE, true)

	# 1. 绘制 4 条泳道背景与左栏标题
	var ch: float = 62.0 if _detail_zoom else 52.0
	var gy: float = 20.0 if _detail_zoom else 14.0
	var pad_t: float = 18.0
	for ri in range(LANE_ORDER.size()):
		var lane_k: String = LANE_ORDER[ri]
		var ry: float = pad_t + float(ri) * (ch + gy) - 5.0
		var lane_bg: Color = ThemeFactory.COL_CITY_SV_SOFT if lane_k == "S" else (ThemeFactory.COL_SURFACE_WARM if ri % 2 == 0 else ThemeFactory.COL_SURFACE_ALT)
		draw_rect(Rect2(4.0, ry, size.x - 8.0, ch + 10.0), lane_bg, true)
		draw_string(f_bold, Vector2(8.0, ry + ch * 0.5 + 8.0), String(LANE_TITLES[lane_k]), HORIZONTAL_ALIGNMENT_LEFT, 82.0, 12, ThemeFactory.COL_CITY_SV if lane_k == "S" else ThemeFactory.COL_TEXT_SUB)

	# 2. 绘制 DAG 依赖连线（聚焦祖先瓷蓝 2px、后继金色虚线、其余淡化 35%）
	for e_v in _edges:
		var e: Dictionary = e_v as Dictionary
		var fid: String = String(e["from"])
		var tid: String = String(e["to"])
		if not _rects.has(fid) or not _rects.has(tid):
			continue
		var rf: Rect2 = _rects[fid] as Rect2
		var rt: Rect2 = _rects[tid] as Rect2
		var p0: Vector2 = Vector2(rf.end.x, rf.position.y + rf.size.y * 0.5)
		var p1: Vector2 = Vector2(rt.position.x, rt.position.y + rt.size.y * 0.5)
		var is_anc: bool = (tid == _selected_id and _ancestors.has(fid)) or (_ancestors.has(tid) and _ancestors.has(fid))
		var is_desc: bool = (fid == _selected_id and _descendants.has(tid)) or (_descendants.has(fid) and _descendants.has(tid))
		var l_col: Color = ThemeFactory.COL_BORDER
		var l_w: float = 1.4
		if is_anc:
			l_col = ThemeFactory.COL_AGENCY
			l_w = 2.4
		elif is_desc:
			l_col = ThemeFactory.COL_GOLD
			l_w = 2.0
		else:
			l_col = Color(ThemeFactory.COL_BORDER.r, ThemeFactory.COL_BORDER.g, ThemeFactory.COL_BORDER.b, 0.35)
		if is_desc or bool(e["any"]):
			draw_dashed_line(p0, p1, l_col, l_w, 5.0)
		else:
			draw_line(p0, p1, l_col, l_w, true)

	# 3. 绘制 18 个节点卡（五态三重编码：边框/底色 + 徽标字形 + 年份）
	for nid_v in _rects.keys():
		var nid: String = String(nid_v)
		var r: Rect2 = _rects[nid] as Rect2
		var vw: Dictionary = _views.get(nid, {}) as Dictionary
		var st_s: String = String(vw.get("status_5state", "locked"))
		var focused: bool = (nid == _selected_id) or _ancestors.has(nid) or _descendants.has(nid)
		var alpha_m: float = 1.0 if focused else 0.38

		var bg: Color = ThemeFactory.COL_SURFACE_MUTED
		var bd: Color = ThemeFactory.COL_BORDER
		var glyph: String = "○"
		match st_s:
			"done":
				bg = ThemeFactory.COL_GREEN_SOFT
				bd = ThemeFactory.COL_GREEN
				glyph = "✓"
			"researching":
				bg = ThemeFactory.COL_AGENCY_SOFT
				bd = ThemeFactory.COL_AGENCY
				glyph = "▶"
			"window":
				bg = ThemeFactory.COL_AMBER_SOFT
				bd = ThemeFactory.COL_GOLD
				glyph = "★"
			"available":
				bg = ThemeFactory.COL_SURFACE_RAISED
				bd = ThemeFactory.COL_PRIMARY
				glyph = "◆"
		if nid == _selected_id:
			bd = ThemeFactory.COL_BRAND_NAVY
		elif nid == _hovered_id:
			bg = bg.lightened(0.06)
			bd = ThemeFactory.COL_PRIMARY

		draw_rect(r, Color(bg.r, bg.g, bg.b, alpha_m), true)
		draw_rect(r, Color(bd.r, bd.g, bd.b, alpha_m), false, 2.5 if nid == _selected_id else (2.0 if nid == _hovered_id else 1.5))

		var max_chars: int = maxi(4, int(floor((r.size.x - 16.0) / 12.5)))
		var full_nm: String = String(vw.get("name", nid))
		var nm_short: String = full_nm if full_nm.length() <= max_chars else (full_nm.left(max_chars - 1) + "…")
		var yr_s: String = "%s %d" % [glyph, int(vw.get("unlock_year", 1984))]
		var tc: Color = Color(ThemeFactory.COL_TEXT.r, ThemeFactory.COL_TEXT.g, ThemeFactory.COL_TEXT.b, alpha_m)
		var sc: Color = Color(ThemeFactory.COL_TEXT_SUB.r, ThemeFactory.COL_TEXT_SUB.g, ThemeFactory.COL_TEXT_SUB.b, alpha_m)
		draw_string(f_bold, Vector2(r.position.x + 8.0, r.position.y + 18.0), yr_s, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16.0, 12, Color(bd.r, bd.g, bd.b, alpha_m))
		draw_string(f_reg, Vector2(r.position.x + 8.0, r.position.y + 38.0), nm_short, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16.0, 12, tc)
		if st_s == "researching":
			var pct_f: float = clampf(float(vw.get("progress", 0.0)) / 100.0, 0.0, 1.0)
			draw_rect(Rect2(r.position.x + 8.0, r.end.y - 8.0, (r.size.x - 16.0) * pct_f, 4.0), ThemeFactory.COL_AGENCY, true)
		elif _detail_zoom:
			draw_string(f_reg, Vector2(r.position.x + 8.0, r.end.y - 8.0), ThemeFactory.fmt_compact_money(int(vw.get("scaled_cost", 0))), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16.0, 12, sc)
