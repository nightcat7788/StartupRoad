class_name DifficultyPicker
extends RefCounted

# 开局 Step 1 四档 NPC 难度选择器（轻松 / 标准 / 挑战 / 硬核），原地替换旧 _btn_hardcore_toggle
# 只调节友商与利率，不扣减玩家现金与固定支出

const DIFF_CARDS: Array = [
	{
		"id": "easy", "label": "轻松", "sub": "先学会做生意",
		"bullets": "友商成长慢一拍 · 前几年没人抢地段 · 银行利率更低(0.80%)",
		"warn": "",
	},
	{
		"id": "standard", "label": "标准", "sub": "和历史同一个速度",
		"bullets": "旧存档默认 · 标准四探针基准 · 银行月息 0.90%",
		"warn": "",
	},
	{
		"id": "challenge", "label": "挑战", "sub": "1988 年起有人抢你",
		"bullets": "友商品质 +3 · 发品扩楼更快 · 通关铭刻银色「挑战」徽章",
		"warn": "对手会更早进场，第一年现金要留足。",
	},
	{
		"id": "hardcore", "label": "硬核", "sub": "1986 年起没人让你",
		"bullets": "友商品质 +6 · 挖角更凶 · 银行月息 1.00% · 金色「★硬核」徽章",
		"warn": "对手会更早进场，第一年现金要留足。",
	},
]


static func short_capsule_text(diff_id: String) -> String:
	match diff_id:
		"easy":
			return "○ 轻松"
		"challenge":
			return "◆ 挑战"
		"hardcore":
			return "★ 硬核"
		_:
			return "● 标准"


static func capsule_accent(diff_id: String) -> Color:
	match diff_id:
		"easy":
			return ThemeFactory.COL_GREEN_DARK
		"challenge":
			return ThemeFactory.COL_AMBER
		"hardcore":
			return ThemeFactory.COL_RED
		_:
			return ThemeFactory.COL_AGENCY_DARK


static func next_difficulty_id(cur_id: String) -> String:
	var order: Array[String] = ["easy", "standard", "challenge", "hardcore"]
	var idx: int = order.find(cur_id)
	return order[(idx + 1) % order.size()] if idx >= 0 else "standard"


static func build_popover(cur_id: String, vp_w: float, on_select: Callable, on_close: Callable) -> PanelContainer:
	var pop: PanelContainer = PanelContainer.new()
	pop.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_RAISED, ThemeFactory.COL_BORDER, 14, 2, 14, 12))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pop.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	var hl: Label = UiWidgets.make_label("选择竞争难度（只调友商强度与银行利率，不扣玩家现金）", 13, ThemeFactory.COL_TEXT, true)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hl)
	var b_x: Button = Button.new()
	b_x.text = "关闭"
	b_x.custom_minimum_size = Vector2(52, ThemeFactory.eff_btn_height(28))
	ThemeFactory.style_ghost_button(b_x, ThemeFactory.COL_TEXT_SUB, 8)
	b_x.pressed.connect(on_close)
	hdr.add_child(b_x)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2 if vp_w < 960.0 else 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)

	var active_warn: String = ""
	for dc_v in DIFF_CARDS:
		var dc: Dictionary = dc_v as Dictionary
		var did: String = String(dc["id"])
		var is_cur: bool = (did == cur_id)
		if is_cur:
			active_warn = String(dc.get("warn", ""))
		var acc: Color = capsule_accent(did)
		var card: PanelContainer = UiWidgets.make_card(acc if is_cur else ThemeFactory.COL_BORDER, ThemeFactory.COL_SURFACE_AGENCY if is_cur else ThemeFactory.COL_SURFACE)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 4)
		card.add_child(cvb)
		cvb.add_child(UiWidgets.make_label(String(dc["label"]), 14, acc if is_cur else ThemeFactory.COL_TEXT, true))
		cvb.add_child(UiWidgets.make_label(String(dc["sub"]), 12, ThemeFactory.COL_TEXT_SUB, true))
		var bl: Label = UiWidgets.make_label(String(dc["bullets"]), 12, ThemeFactory.COL_MUTED)
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cvb.add_child(bl)
		var b_sel: Button = Button.new()
		b_sel.text = "当前已选" if is_cur else "选用"
		b_sel.custom_minimum_size = Vector2(0, ThemeFactory.eff_btn_height(30))
		if is_cur:
			ThemeFactory.style_accent_button(b_sel, acc, acc, Color.WHITE, 8)
		else:
			ThemeFactory.style_ghost_button(b_sel, acc, 8)
		b_sel.pressed.connect(func() -> void: on_select.call(did))
		cvb.add_child(b_sel)

	if not active_warn.is_empty():
		var w_card: PanelContainer = UiWidgets.make_card(ThemeFactory.COL_AMBER, ThemeFactory.COL_AMBER_SOFT)
		vb.add_child(w_card)
		w_card.add_child(UiWidgets.make_label(active_warn, 12, ThemeFactory.COL_AMBER, true))

	return pop
