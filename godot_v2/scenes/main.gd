extends Control

const SAVE_PATH: String = "user://zgc_v2_slot1.json"

var data: DataLoader = null
var state: GameState = null
var active_view: String = "city" # "city" | "office"
var selected_protagonist: String = "speculator"

var _start_screen: Control = null
var _game_shell: VBoxContainer = null
var _city_view: CityMapView = null
var _office_view: OfficeInteriorView = null
var _panels: GamePanels = null

var _lbl_company: Label = null
var _lbl_date: Label = null
var _lbl_cash: Label = null
var _lbl_debt: Label = null
var _lbl_rep: Label = null
var _btn_city: Button = null
var _btn_office: Button = null
var _btn_research: Button = null
var _btn_market: Button = null
var _btn_talent: Button = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _toast_timer: float = 0.0
var _company_input: LineEdit = null
var _protag_buttons: Dictionary = {}


func _ready() -> void:
	theme = ThemeFactory.build_app_theme()
	data = DataLoader.load_all("res://data")
	_build_game_shell()
	_build_start_screen()
	_build_toast()
	_show_start_screen()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _start_screen != null and _start_screen.visible:
		return
	var kc: int = event.keycode
	if kc == KEY_ESCAPE and _panels.visible:
		_panels.close_panel()
		get_viewport().set_input_as_handled()
	elif kc == KEY_TAB and not _panels.visible:
		_switch_main_view("office" if active_view == "city" else "city")
		get_viewport().set_input_as_handled()
	elif kc == KEY_SPACE and not _panels.visible:
		_on_advance_month()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------------------
# 5 档开局选人画面（现代商业插画风）
# ------------------------------------------------------------------------------
func _build_start_screen() -> void:
	_start_screen = Control.new()
	_start_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_start_screen)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#E8F1FA")
	_start_screen.add_child(bg)

	# 叠加现有高清主题插画作柔和氛围层
	if ResourceLoader.exists("res://assets/art/title-screen-key-art.webp"):
		var tex_rect: TextureRect = TextureRect.new()
		tex_rect.texture = load("res://assets/art/title-screen-key-art.webp")
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_rect.modulate = Color(1, 1, 1, 0.22)
		_start_screen.add_child(tex_rect)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_screen.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(1100, 650)
	panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color(1, 1, 1, 0.96), ThemeFactory.COL_BORDER, 18, 1, 28, 24, 14))
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "中关村启示录 · 原生图形重构版"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub: Label = Label.new()
	sub.text = "1984—2026 · 双主视图交互沙盘（26×32 中关村实景大地图 + 模块化公司内部运营）"
	sub.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var cards_row: HBoxContainer = HBoxContainer.new()
	cards_row.add_theme_constant_override("separation", 12)
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(cards_row)

	for p in data.protagonists:
		var pid: String = String(p["id"])
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var debt_s: String = "\n负债：%s" % ThemeFactory.fmt_money(int(p["debt"])) if int(p["debt"]) > 0 else "\n负债：无"
		btn.text = "【%s】\n%s\n\n初始资金：%s%s\n声望：%d\n\n%s" % [
			String(p["tag"]), String(p["title"]), ThemeFactory.fmt_money(int(p["cash"])),
			debt_s, int(p["reputation"]), String(p["bio"]).left(58) + "…"
		]
		btn.pressed.connect(func() -> void: _select_protagonist(pid))
		cards_row.add_child(btn)
		_protag_buttons[pid] = btn

	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	vb.add_child(bottom)

	var name_lbl: Label = Label.new()
	name_lbl.text = "公司名称："
	bottom.add_child(name_lbl)

	_company_input = LineEdit.new()
	_company_input.text = "华德科技公司"
	_company_input.custom_minimum_size = Vector2(260, 40)
	bottom.add_child(_company_input)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)

	if FileAccess.file_exists(SAVE_PATH):
		var btn_load: Button = Button.new()
		btn_load.text = "读取上次存档"
		btn_load.custom_minimum_size = Vector2(150, 44)
		btn_load.pressed.connect(_on_load_game)
		bottom.add_child(btn_load)

	var btn_start: Button = Button.new()
	btn_start.text = "🚀 踏入 1984 中关村"
	btn_start.custom_minimum_size = Vector2(220, 44)
	ThemeFactory.style_accent_button(btn_start, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
	btn_start.pressed.connect(_on_start_new_game)
	bottom.add_child(btn_start)

	_select_protagonist("speculator")


func _select_protagonist(pid: String) -> void:
	selected_protagonist = pid
	for k in _protag_buttons.keys():
		var b: Button = _protag_buttons[k]
		if String(k) == pid:
			b.add_theme_stylebox_override("normal", ThemeFactory.make_box(Color("#EFF6FF"), ThemeFactory.COL_PRIMARY, 12, 2, 12, 12, 4))
		else:
			b.add_theme_stylebox_override("normal", ThemeFactory.make_box(ThemeFactory.COL_SURFACE_ALT, ThemeFactory.COL_BORDER, 12, 1, 12, 12))


func _show_start_screen() -> void:
	_start_screen.visible = true
	_game_shell.visible = false


# ------------------------------------------------------------------------------
# 主游戏双视图壳与 HUD
# ------------------------------------------------------------------------------
func _build_game_shell() -> void:
	_game_shell = VBoxContainer.new()
	_game_shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_shell.add_theme_constant_override("separation", 0)
	_game_shell.visible = false
	add_child(_game_shell)

	# 顶部精简大亨 HUD
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 0, 1, 16, 10))
	_game_shell.add_child(top_bar)

	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 16)
	top_bar.add_child(thb)

	_lbl_company = Label.new()
	_lbl_company.add_theme_font_size_override("font_size", 16)
	thb.add_child(_lbl_company)

	_lbl_date = Label.new()
	_lbl_date.add_theme_font_size_override("font_size", 15)
	_lbl_date.add_theme_color_override("font_color", ThemeFactory.COL_PRIMARY)
	thb.add_child(_lbl_date)

	_lbl_cash = Label.new()
	_lbl_cash.add_theme_font_size_override("font_size", 16)
	_lbl_cash.add_theme_color_override("font_color", ThemeFactory.COL_GREEN_DARK)
	thb.add_child(_lbl_cash)

	_lbl_debt = Label.new()
	_lbl_debt.add_theme_color_override("font_color", ThemeFactory.COL_RED)
	thb.add_child(_lbl_debt)

	_lbl_rep = Label.new()
	_lbl_rep.add_theme_color_override("font_color", ThemeFactory.COL_MUTED)
	thb.add_child(_lbl_rep)

	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thb.add_child(sp)

	# 核心双主视图热切换分段按钮
	_btn_city = Button.new()
	_btn_city.text = "🗺 中关村大地图"
	_btn_city.pressed.connect(func() -> void: _switch_main_view("city"))
	thb.add_child(_btn_city)

	_btn_office = Button.new()
	_btn_office.text = "🏢 公司内部实景"
	_btn_office.pressed.connect(func() -> void: _switch_main_view("office"))
	thb.add_child(_btn_office)

	var btn_save: Button = Button.new()
	btn_save.text = "💾 存档"
	btn_save.pressed.connect(_on_save_game)
	thb.add_child(btn_save)

	# 中央双主视图容器
	var stage: Control = Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_game_shell.add_child(stage)

	_city_view = CityMapView.new()
	_city_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_city_view.landmark_clicked.connect(func(lm_id: int) -> void: _panels.open_panel("landmark", lm_id))
	stage.add_child(_city_view)

	_office_view = OfficeInteriorView.new()
	_office_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_office_view.zone_clicked.connect(_on_office_zone_clicked)
	stage.add_child(_office_view)

	# 底部现代动作栏 + 醒目“下一月”主按钮
	var bot_bar: PanelContainer = PanelContainer.new()
	bot_bar.add_theme_stylebox_override("panel", ThemeFactory.make_box(ThemeFactory.COL_SURFACE, ThemeFactory.COL_BORDER, 0, 1, 16, 10))
	_game_shell.add_child(bot_bar)

	var bhb: HBoxContainer = HBoxContainer.new()
	bhb.add_theme_constant_override("separation", 10)
	bot_bar.add_child(bhb)

	_btn_market = Button.new()
	_btn_market.text = "🛒 代理与订单"
	_btn_market.pressed.connect(func() -> void: _panels.open_panel("market"))
	bhb.add_child(_btn_market)

	_btn_research = Button.new()
	_btn_research.text = "🔬 三维研发中心"
	_btn_research.pressed.connect(func() -> void: _panels.open_panel("research"))
	bhb.add_child(_btn_research)

	_btn_talent = Button.new()
	_btn_talent.text = "👥 传奇人才"
	_btn_talent.pressed.connect(func() -> void: _panels.open_panel("talent"))
	bhb.add_child(_btn_talent)

	var btn_est: Button = Button.new()
	btn_est.text = "🏙 14座地标楼"
	btn_est.pressed.connect(func() -> void: _panels.open_panel("estate"))
	bhb.add_child(btn_est)

	var btn_rep: Button = Button.new()
	btn_rep.text = "📊 月报与财务"
	btn_rep.pressed.connect(func() -> void: _panels.open_panel("report"))
	bhb.add_child(btn_rep)

	var sp2: Control = Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bhb.add_child(sp2)

	var btn_adv: Button = Button.new()
	btn_adv.text = "▶ 推进下一月 (Space)"
	btn_adv.custom_minimum_size = Vector2(210, 42)
	ThemeFactory.style_accent_button(btn_adv, ThemeFactory.COL_AMBER_HOVER, ThemeFactory.COL_AMBER)
	btn_adv.pressed.connect(_on_advance_month)
	bhb.add_child(btn_adv)

	# 模态业务弹窗层
	_panels = GamePanels.new()
	_panels.state_changed.connect(func(msg: String) -> void:
		_sync_all_views()
		if not msg.is_empty():
			_show_toast(msg)
	)
	add_child(_panels)


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 0.0
	_toast_panel.offset_left = -260
	_toast_panel.offset_right = 260
	_toast_panel.offset_top = 66
	_toast_panel.offset_bottom = 108
	_toast_panel.add_theme_stylebox_override("panel", ThemeFactory.make_box(Color("#0F172A"), ThemeFactory.COL_PRIMARY, 10, 1, 16, 8, 6))
	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_color_override("font_color", Color.WHITE)
	_toast_panel.add_child(_toast_lbl)
	add_child(_toast_panel)


func _show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_timer = 3.2


func _on_start_new_game() -> void:
	var cname: String = _company_input.text.strip_edges() if _company_input != null else "华德科技公司"
	state = TurnEngine.create_new_game(data, selected_protagonist, cname, Time.get_ticks_msec())
	_enter_game()
	_show_toast("欢迎来到 1984 中关村！点击写字楼或切换【公司实景】开始招人与签约货架。")


func _on_load_game() -> void:
	var loaded: GameState = GameState.load_from_file(SAVE_PATH)
	if loaded == null:
		_show_toast("读取存档失败。")
		return
	state = loaded
	_enter_game()
	_show_toast("已恢复存档：%s · %s" % [state.company_name, state.date_string()])


func _on_save_game() -> void:
	if state != null and state.save_to_file(SAVE_PATH):
		_show_toast("进度已安全保存至本地存档。")


func _enter_game() -> void:
	_start_screen.visible = false
	_game_shell.visible = true
	_city_view.bind(data, state)
	_office_view.bind(data, state)
	_panels.bind(data, state)
	_switch_main_view("city")
	_sync_all_views()


func _switch_main_view(v: String) -> void:
	active_view = v
	_city_view.visible = (v == "city")
	_office_view.visible = (v == "office")
	if v == "city":
		ThemeFactory.style_accent_button(_btn_city, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		_btn_office.remove_theme_stylebox_override("normal")
		_btn_office.remove_theme_color_override("font_color")
	else:
		ThemeFactory.style_accent_button(_btn_office, ThemeFactory.COL_PRIMARY, ThemeFactory.COL_PRIMARY_HOVER)
		_btn_city.remove_theme_stylebox_override("normal")
		_btn_city.remove_theme_color_override("font_color")
	_sync_all_views()


func _on_office_zone_clicked(zone_id: String) -> void:
	match zone_id:
		"lab":
			_panels.open_panel("research")
		"sales":
			_panels.open_panel("market")
		"mgmt":
			_panels.open_panel("talent")
		"boss":
			_panels.open_panel("report")
		"city_table":
			_switch_main_view("city")


func _on_advance_month() -> void:
	if state == null or state.bankrupt:
		return
	var events: Array = TurnEngine.advance_month(state, data)
	_sync_all_views()
	_city_view.spawn_turn_floaters(events)
	_office_view.spawn_turn_floaters(events)
	var sum: Dictionary = state.last_month_summary
	var net_v: int = int(sum.get("net_delta", 0))
	var sign_s: String = "+" if net_v >= 0 else ""
	_show_toast("%s 结算完成：营收 %s · 净变动 %s%s" % [
		state.date_string(), ThemeFactory.fmt_money(int(sum.get("revenue", 0))), sign_s, ThemeFactory.fmt_money(net_v)
	])


func _sync_all_views() -> void:
	if state == null:
		return
	_lbl_company.text = "🏛 %s" % state.company_name
	_lbl_date.text = "📅 %s" % state.date_string()
	_lbl_cash.text = "💰 %s" % ThemeFactory.fmt_money(state.cash)
	_lbl_debt.text = "负债 %s" % ThemeFactory.fmt_money(state.debt) if state.debt > 0 else ""
	_lbl_debt.visible = state.debt > 0
	_lbl_rep.text = "声望 %d · Lv.%d总部" % [state.reputation, state.office_tier]
	_btn_market.text = "🛒 代理与订单 (%d)" % state.pending_orders.size() if not state.pending_orders.is_empty() else "🛒 代理与订单"
	_btn_research.text = "🔬 三维研发 (%d)" % state.active_projects.size() if not state.active_projects.is_empty() else "🔬 三维研发中心"
	_btn_talent.text = "👥 传奇人才 (%d)" % state.staff.size()
	_city_view.queue_redraw()
	_office_view.queue_redraw()
