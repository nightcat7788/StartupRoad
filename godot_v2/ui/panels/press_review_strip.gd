class_name PressReviewStrip
extends RefCounted

# 《游戏开发物语》式 4 家年代媒体逐一翻牌评分条（支持窄屏 2×2 自适应与点击跳过，满分 40）

static var _revealed_press_pids: Dictionary = {}
const GOLD_SCORE := 38
const SILVER_SCORE := 34


static func build_press_scores(prod: Dictionary, launch_year: int) -> Array:
	var outlets: Array = ["《前沿硬科技评论》", "《国产算力评测室》", "《硅谷与中关村内参》", "《科技新品快评》"] if launch_year >= 2020 else (
		["《极客科技周刊》", "《云端架构观察》", "《移动互联评测》", "《海淀数码简评》"] if launch_year >= 2010 else (
		["《数字商业评论》", "《科技数码报》", "《电脑爱好者》", "《中关村在线》"] if launch_year >= 1998 else
		["《华夏电子周刊》", "《微机前沿评鉴》", "《软件生活月刊》", "《海淀科技报》"]))
	var score: int = int(prod.get("weighted_score", 70))
	var dims: Array = prod.get("dim_scores", [])
	var raw_vals: Array = [int(dims[0]) if dims.size() > 0 else score, int(dims[1]) if dims.size() > 1 else score, int(dims[2]) if dims.size() > 2 else score, clampi(100 - int(prod.get("bug_risk", 0)) * 2, 48, 99)]
	var angles: Array = ["核心性能", "技术拓展", "体验口碑", "稳定品质"]
	var names: Array = prod.get("dim_names", [])
	for i in mini(3, names.size()):
		angles[i] = String(names[i])
	var out: Array = []
	for i in range(4):
		# 各家独立看专项，稳定性由上市隐患决定。相同成品不会因产品编号不同而改分。
		var merit := 0.75 * float(raw_vals[i]) + 0.25 * score
		var pts := clampi(floori((merit + 2.0) / 10.0), 2, 10)
		var verdict: String = "教科书级！" if pts >= 10 else ("惊艳破圈" if pts == 9 else ("稳健力作" if pts == 8 else ("瑕不掩瑜" if pts == 7 else ("中规中矩" if pts == 6 else "仍需打磨"))))
		out.append({"outlet": String(outlets[i]), "angle": String(angles[i]), "score": pts, "verdict": verdict})
	return out


static func _press_score_color(pts: int) -> Color:
	return ThemeFactory.COL_GOLD_DARK if pts >= 9 else (ThemeFactory.COL_GREEN_DARK if pts == 8 else (ThemeFactory.COL_PRIMARY if pts == 7 else ThemeFactory.COL_MUTED))


static func _press_tier_info(total: int) -> Dictionary:
	if total >= GOLD_SCORE:
		return {"text": "★ 金殿堂 · 爆款神作", "bg": ThemeFactory.COL_GOLD, "fg": ThemeFactory.COL_TEXT}
	if total >= SILVER_SCORE:
		return {"text": "✦ 银殿堂 · 精品力作", "bg": ThemeFactory.COL_GREEN_DARK, "fg": Color.WHITE}
	if total >= 29:
		return {"text": "● 行业佳作", "bg": ThemeFactory.COL_PRIMARY, "fg": Color.WHITE}
	return {"text": "○ 稳健初版", "bg": ThemeFactory.COL_BORDER, "fg": ThemeFactory.COL_TEXT}


static func build_strip(prod: Dictionary, launch_year: int, rev_key: String, host_narrow: bool = false) -> PanelContainer:
	var reviews: Array = build_press_scores(prod, launch_year)
	var total_final: int = 0
	for r_v in reviews:
		total_final += int((r_v as Dictionary)["score"])
	var instant: bool = DisplayServer.get_name() == "headless" or _revealed_press_pids.has(rev_key)
	if _revealed_press_pids.size() > 64:
		_revealed_press_pids.clear()
	var strip: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_GOLD, ThemeFactory.COL_SURFACE_WARM)
	strip.name = "PressReviewStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_STOP
	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	strip.add_child(sv)
	var hdr: HFlowContainer = HFlowContainer.new()
	hdr.add_theme_constant_override("h_separation", 8)
	hdr.add_theme_constant_override("v_separation", 4)
	sv.add_child(hdr)
	var h_ttl: Label = UiWidgets.make_label("四家媒体首测打分 · 满分40", 12, ThemeFactory.COL_TEXT, true)
	h_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var total_lbl: Label = UiWidgets.make_label("总分 0/40", 12, ThemeFactory.COL_PRIMARY, true)
	total_lbl.name = "PressTotalLabel"
	var tier_d: Dictionary = _press_tier_info(total_final)
	var stamp_lbl: PanelContainer = UiWidgets.make_badge(String(tier_d["text"]), tier_d["bg"] as Color, tier_d["fg"] as Color)
	stamp_lbl.name = "PressHallStamp"
	stamp_lbl.visible = false
	var b_skip: Button = Button.new()
	b_skip.name = "PressSkipBtn"
	b_skip.text = "跳过翻牌"
	b_skip.custom_minimum_size = Vector2(72, 24)
	b_skip.add_theme_font_size_override("font_size", 11)
	ThemeFactory.style_ghost_button(b_skip, ThemeFactory.COL_MUTED, 6)
	for hn in [h_ttl, total_lbl, stamp_lbl, b_skip]:
		hdr.add_child(hn)
	var grid: GridContainer = GridContainer.new()
	grid.name = "PressCardsGrid"
	grid.columns = 2 if host_narrow else 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	sv.add_child(grid)
	var cards: Array = []
	var sc_lbls: Array = []
	var vd_lbls: Array = []
	for i in range(reviews.size()):
		var rv: Dictionary = reviews[i] as Dictionary
		var c: PanelContainer = PanelContainer.new()
		c.name = "PressCard%d" % i
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.custom_minimum_size = Vector2(0, 74)
		c.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_BAY_BG, ThemeFactory.COL_BORDER, 9, 1, 8, 6))
		var cv: VBoxContainer = VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 1)
		var o_l: Label = UiWidgets.make_label(String(rv["outlet"]), 11, ThemeFactory.COL_TEXT_SUB, true)
		var s_l: Label = UiWidgets.make_label("?", 20, ThemeFactory.COL_MUTED, true)
		var v_l: Label = UiWidgets.make_label("%s · 评测中" % String(rv["angle"]), 11, ThemeFactory.COL_MUTED)
		o_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		for cl in [o_l, s_l, v_l]:
			(cl as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(cl)
		c.add_child(cv)
		grid.add_child(c)
		cards.append(c)
		sc_lbls.append(s_l)
		vd_lbls.append(v_l)
	var st_ref: Array = [0, false, null] # [sum, done, tween]
	var reveal_one: Callable = func(idx: int, play_fx: bool) -> void:
		if not is_instance_valid(strip): return
		var rv: Dictionary = reviews[idx] as Dictionary
		var pts: int = int(rv["score"])
		var col: Color = _press_score_color(pts)
		var bg_c: Color = ThemeFactory.COL_AMBER_SOFT if pts >= 9 else (ThemeFactory.COL_GREEN_SOFT if pts == 8 else (ThemeFactory.COL_PRIMARY_SOFT if pts == 7 else ThemeFactory.COL_SURFACE_RAISED))
		(cards[idx] as PanelContainer).add_theme_stylebox_override("panel", ThemeFactory.make_box(bg_c, col, 9, 2 if pts >= 9 else 1, 8, 6))
		(sc_lbls[idx] as Label).text = "%d/10" % pts
		(sc_lbls[idx] as Label).add_theme_color_override("font_color", col)
		(vd_lbls[idx] as Label).text = "%s · %s" % [String(rv["angle"]), String(rv["verdict"])]
		(vd_lbls[idx] as Label).add_theme_color_override("font_color", col)
		if play_fx: AudioSynth.play_ui("spark" if pts >= 9 else "stamp")
	var finish_all: Callable = func(play_fx: bool) -> void:
		if bool(st_ref[1]) or not is_instance_valid(strip): return
		st_ref[1] = true
		var tw_old: Variant = st_ref[2]
		if tw_old is Tween and (tw_old as Tween).is_valid(): (tw_old as Tween).kill()
		for i in range(reviews.size()):
			(cards[i] as PanelContainer).scale = Vector2.ONE
			reveal_one.call(i, false)
		total_lbl.text = "总分 %d/40" % total_final
		total_lbl.add_theme_color_override("font_color", _press_score_color(int(round(float(total_final) / 4.0))))
		stamp_lbl.visible = true
		b_skip.visible = false
		_revealed_press_pids[rev_key] = true
		if play_fx: AudioSynth.play_ui("fanfare" if total_final >= GOLD_SCORE else ("toast" if total_final >= SILVER_SCORE else "click"))
	if instant:
		finish_all.call(false)
	else:
		b_skip.pressed.connect(func() -> void: finish_all.call(false))
		strip.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
				finish_all.call(false)
		)
		var tw: Tween = strip.create_tween()
		st_ref[2] = tw
		tw.tween_interval(0.24)
		for i in range(reviews.size()):
			var idx: int = i
			var c_node: PanelContainer = cards[idx] as PanelContainer
			var pts_i: int = int((reviews[idx] as Dictionary)["score"])
			tw.tween_callback(func() -> void:
				if is_instance_valid(c_node):
					c_node.pivot_offset = c_node.size * 0.5
			)
			tw.tween_property(c_node, "scale:x", 0.06, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			tw.tween_callback(func() -> void:
				if bool(st_ref[1]) or not is_instance_valid(strip):
					return
				reveal_one.call(idx, true)
				st_ref[0] = int(st_ref[0]) + pts_i
				total_lbl.text = "总分 %d/40" % int(st_ref[0])
			)
			tw.tween_property(c_node, "scale:x", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_interval(0.14)
		tw.tween_callback(func() -> void: finish_all.call(true))
	return strip
