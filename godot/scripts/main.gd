extends Control

const Sim = preload("res://scripts/simulation.gd")
const AudioFeedback = preload("res://scripts/audio_feedback.gd")
const TrendChart = preload("res://scripts/trend_chart.gd")
const ProductVisuals = preload("res://scripts/product_visuals.gd")
const GameWorld = preload("res://scripts/game_world.gd")
const MenuVisuals = preload("res://scripts/menu_visuals.gd")
const PageScenes = preload("res://scripts/page_scenes.gd")
const INK := Color("#17283a")
const MUTED := Color("#607286")
const PAPER := Color("#e9eef2")
const PANEL := Color("#f8fafc")
const AMBER := Color("#e2a33d")
const GREEN := Color("#237d63")
const RED := Color("#bd4f49")
const BORDER := Color("#cbd6df")
const TILE := Color("#edf2f5")
const HOVER := Color("#dce9f1")

var sim = Sim.new()
var audio = AudioFeedback.new()
var current_tab := 0
var current_slot := 1
var active_slot := 1
var content: VBoxContainer
var scroll: ScrollContainer
var company_label: Label
var date_label: Label
var cash_label: Label
var rep_label: Label
var share_label: Label
var preview_label: Label
var save_button: Button
var advance_button: Button
var compact_layout := false
var dialog: AcceptDialog
var event_dialog: AcceptDialog
var retire_confirm: ConfirmationDialog
var import_confirm: ConfirmationDialog
var delete_confirm: ConfirmationDialog
var risk_confirm: ConfirmationDialog
var file_dialog: FileDialog
var file_dialog_mode := ""
var pending_import_path := ""
var event_buttons: Array[Button] = []
var shown_event_id := ""
var automation_kind_filter := "all"
var automation_reason_filter := ""
var tab_buttons: Array[Button] = []
var start_window: Window
var start_company_input: LineEdit
var start_ceo_input: LineEdit
var start_slot_option: OptionButton
var difficulty_option: OptionButton
var strategy_option: OptionButton
var start_mode_detail: Label
var start_error: Label
var product_name_dialog: Window
var product_name_input: LineEdit
var pricing_dialog: Window
var pricing_product_id := ""
var pricing_slider: HSlider
var pricing_value_label: Label
var pricing_effect_label: Label
var auto_advance_timer: Timer
var resume_auto_after_quarter := false
var dashboard_expanded := false

func _ready() -> void:
	get_window().title = "中关村启示录 2 · Godot 经营版"
	get_window().min_size = Vector2i(960, 600)
	add_child(audio)
	_build_shell()
	_apply_responsive_layout()
	sim.new_game()
	auto_advance_timer = Timer.new()
	auto_advance_timer.wait_time = 3.0
	auto_advance_timer.timeout.connect(_on_auto_advance_timeout)
	add_child(auto_advance_timer)
	render()
	_build_start_window()
	_show_start_window()
	get_viewport().size_changed.connect(_on_viewport_resized)

func _sync_auto_advance() -> void:
	if not is_instance_valid(auto_advance_timer):
		return
	auto_advance_timer.wait_time = float(sim.state.settings.get("auto_interval", 3.0))
	var enabled := bool(sim.state.settings.get("auto_advance", false)) and not bool(sim.state.game_over)
	if enabled:
		if auto_advance_timer.is_stopped():
			auto_advance_timer.start()
	else:
		auto_advance_timer.stop()

func _on_auto_advance_timeout() -> void:
	if not bool(sim.state.settings.get("auto_advance", false)):
		return
	var blocking_windows: Array[Window] = [dialog, event_dialog, risk_confirm, retire_confirm, import_confirm, delete_confirm, file_dialog, start_window, product_name_dialog, pricing_dialog]
	for window in blocking_windows:
		if is_instance_valid(window) and window.visible:
			return
	if sim.state.game_over:
		sim.set_setting("auto_advance", false)
		_sync_auto_advance()
		return
	var before := {"months": int(sim.state.months), "cash": int(sim.state.cash), "revenue": int(sim.state.total_revenue), "orders": int(sim.state.orders_completed)}
	if bool(sim.state.settings.get("auto_maintenance", false)):
		sim.run_maintenance_policy()
	if bool(sim.state.settings.get("auto_fulfill", false)):
		sim.run_automation_policy()
	var risks := sim.monthly_risk_checks()
	if not risks.is_empty():
		sim.set_setting("auto_advance", false)
		sim.record_automation_event("system", "pause", "发现 %d 项风险，自动月结暂停" % risks.size())
		_sync_auto_advance()
		if sim.state.settings.auto_save:
			_save_current_slot()
		render()
		show_message("自动月结已暂停", "发现 %d 项待处理事项，已关闭自动月结。\n处理后可重新开启。" % risks.size())
		return
	_on_action("advance", "auto")
	sim.record_auto_run(before)
	var entered_new_quarter: bool = int(sim.state.months) > int(before.months) and int(sim.state.months) % 3 == 0 and sim.state.pending_event.is_empty()
	if entered_new_quarter:
		sim.set_setting("auto_advance", false)
		resume_auto_after_quarter = true
		sim.record_automation_event("system", "pause", "进入第 %d 季度，等待选择挑战" % sim.state.quarterly_active.quarter)
		_sync_auto_advance()
		if sim.state.settings.auto_save:
			_save_current_slot()
		dialog.hide()
		current_tab = 0
		scroll.scroll_vertical = 0
		render()
		show_message("新季度 · 请选择挑战", "已进入第 %d 季度，自动月结已暂停。\n请在经营台选择挑战；选择后会自动恢复推进。" % sim.state.quarterly_active.quarter)
		return
	render()

func _on_viewport_resized() -> void:
	_apply_responsive_layout()
	render.call_deferred()

func _apply_responsive_layout() -> void:
	compact_layout = get_viewport_rect().size.x < 1100.0
	company_label.add_theme_font_size_override("font_size", 20 if compact_layout else 23)
	company_label.clip_text = true
	company_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	date_label.add_theme_font_size_override("font_size", 15 if compact_layout else 17)
	cash_label.add_theme_font_size_override("font_size", 19 if compact_layout else 21)
	rep_label.add_theme_font_size_override("font_size", 14 if compact_layout else 15)
	share_label.visible = not compact_layout
	preview_label.clip_text = true
	preview_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	advance_button.custom_minimum_size.x = 200 if compact_layout else 240
	for button in tab_buttons:
		button.add_theme_font_size_override("font_size", 14 if compact_layout else 16)

func _build_shell() -> void:
	var ui_theme := Theme.new()
	var progress_track := StyleBoxFlat.new()
	progress_track.bg_color = Color("#dbe4ea")
	progress_track.set_corner_radius_all(6)
	var progress_fill := StyleBoxFlat.new()
	progress_fill.bg_color = GREEN
	progress_fill.set_corner_radius_all(6)
	ui_theme.set_stylebox("background", "ProgressBar", progress_track)
	ui_theme.set_stylebox("fill", "ProgressBar", progress_fill)
	ui_theme.set_color("font_color", "ProgressBar", INK)
	theme = ui_theme
	var background := ColorRect.new()
	background.color = PAPER
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 20)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)
	root.add_child(_build_header())
	root.add_child(_build_tabs())
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	scroll.add_child(content)
	root.add_child(_build_footer())
	dialog = AcceptDialog.new()
	dialog.title = "经营反馈"
	dialog.get_ok_button().text = "继续经营"
	add_child(dialog)
	event_dialog = AcceptDialog.new()
	event_dialog.get_ok_button().hide()
	event_dialog.custom_action.connect(_on_event_choice)
	add_child(event_dialog)
	retire_confirm = ConfirmationDialog.new()
	retire_confirm.title = "确认生涯收官"
	retire_confirm.get_ok_button().text = "确认收官"
	retire_confirm.get_cancel_button().text = "继续经营"
	retire_confirm.confirmed.connect(_on_retire_confirmed)
	add_child(retire_confirm)
	import_confirm = ConfirmationDialog.new()
	import_confirm.title = "确认导入并覆盖"
	import_confirm.get_ok_button().text = "确认导入"
	import_confirm.get_cancel_button().text = "取消"
	import_confirm.confirmed.connect(_confirm_import)
	add_child(import_confirm)
	delete_confirm = ConfirmationDialog.new()
	delete_confirm.title = "确认删除存档"
	delete_confirm.get_ok_button().text = "确认删除"
	delete_confirm.get_cancel_button().text = "取消"
	delete_confirm.confirmed.connect(_delete_current_slot)
	add_child(delete_confirm)
	risk_confirm = ConfirmationDialog.new()
	risk_confirm.title = "月结前高风险确认"
	risk_confirm.get_ok_button().text = "仍然月结"
	risk_confirm.get_cancel_button().text = "先处理风险"
	risk_confirm.confirmed.connect(_confirm_risky_advance)
	add_child(risk_confirm)
	file_dialog = FileDialog.new()
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.filters = PackedStringArray(["*.json ; JSON 存档"])
	file_dialog.size = Vector2i(800, 600)
	file_dialog.file_selected.connect(_on_backup_file_selected)
	add_child(file_dialog)
	product_name_dialog = Window.new()
	product_name_dialog.title = "发布自研产品"
	product_name_dialog.size = Vector2i(540, 230)
	product_name_dialog.exclusive = true
	product_name_dialog.close_requested.connect(product_name_dialog.hide)
	var name_margin := MarginContainer.new()
	name_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		name_margin.add_theme_constant_override(side, 20)
	product_name_dialog.add_child(name_margin)
	var name_box := VBoxContainer.new()
	name_box.add_theme_constant_override("separation", 14)
	name_margin.add_child(name_box)
	var release_heading := HBoxContainer.new()
	release_heading.add_theme_constant_override("separation", 10)
	release_heading.add_child(_make_icon("research", 34))
	release_heading.add_child(wrap_label("为产品输入 2—20 个字符的名称。发布将增加 5 点品牌声望。", 15, PAPER))
	name_box.add_child(release_heading)
	product_name_input = LineEdit.new()
	product_name_input.max_length = 20
	product_name_input.placeholder_text = "例如：星河汉字系统"
	product_name_input.custom_minimum_size.y = 44
	product_name_input.text_submitted.connect(_on_product_name_submitted)
	name_box.add_child(product_name_input)
	var name_actions := HBoxContainer.new()
	name_actions.add_theme_constant_override("separation", 12)
	name_box.add_child(name_actions)
	var name_spacer := Control.new()
	name_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_actions.add_child(name_spacer)
	var cancel_release := Button.new()
	cancel_release.text = "再想想"
	cancel_release.custom_minimum_size = Vector2(110, 42)
	_apply_button_icon(cancel_release, "dashboard")
	cancel_release.pressed.connect(product_name_dialog.hide)
	name_actions.add_child(cancel_release)
	var confirm_release := Button.new()
	confirm_release.text = "发布产品"
	confirm_release.custom_minimum_size = Vector2(130, 42)
	_apply_button_icon(confirm_release, "research")
	confirm_release.pressed.connect(_confirm_product_release)
	name_actions.add_child(confirm_release)
	add_child(product_name_dialog)
	product_name_dialog.hide()
	_build_pricing_dialog()

func _build_pricing_dialog() -> void:
	pricing_dialog = Window.new()
	pricing_dialog.title = "调整产品定价"
	pricing_dialog.size = Vector2i(580, 280)
	pricing_dialog.exclusive = true
	pricing_dialog.close_requested.connect(pricing_dialog.hide)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 20)
	pricing_dialog.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)
	var pricing_heading := HBoxContainer.new()
	pricing_heading.add_theme_constant_override("separation", 10)
	pricing_heading.add_child(_make_icon("finance", 32))
	pricing_value_label = text_label("", 20, PAPER)
	pricing_heading.add_child(pricing_value_label)
	box.add_child(pricing_heading)
	pricing_slider = HSlider.new()
	pricing_slider.step = 1
	pricing_slider.custom_minimum_size.y = 36
	pricing_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pricing_slider.value_changed.connect(_on_pricing_value_changed)
	box.add_child(pricing_slider)
	pricing_effect_label = wrap_label("", 15, Color("#c9d1d8"))
	box.add_child(pricing_effect_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	box.add_child(actions)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	var cancel := Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(110, 42)
	_apply_button_icon(cancel, "dashboard")
	cancel.pressed.connect(pricing_dialog.hide)
	actions.add_child(cancel)
	var confirm := Button.new()
	confirm.text = "应用新定价"
	confirm.custom_minimum_size = Vector2(150, 42)
	_apply_button_icon(confirm, "finance")
	confirm.pressed.connect(_confirm_product_price)
	actions.add_child(confirm)
	add_child(pricing_dialog)
	pricing_dialog.hide()

func slot_path(slot: int) -> String:
	return "user://zgc_slot_%d.json" % clampi(slot, 1, 3)

func _save_current_slot() -> Dictionary:
	var result: Dictionary = sim.save_game(slot_path(current_slot))
	if result.ok:
		active_slot = current_slot
	return result

func _load_current_slot() -> Dictionary:
	var path := slot_path(current_slot)
	if current_slot == 1 and not FileAccess.file_exists(path) and FileAccess.file_exists("user://zgc_save.json"):
		path = "user://zgc_save.json"
	var result: Dictionary = sim.load_game(path)
	if result.ok:
		active_slot = current_slot
	return result

func _build_start_window() -> void:
	start_window = Window.new()
	start_window.title = "创建你的科技公司"
	start_window.size = Vector2i(680, 590)
	start_window.exclusive = true
	start_window.close_requested.connect(_create_company_from_start)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 18)
	start_window.add_child(margin)
	var window_box := VBoxContainer.new()
	window_box.add_theme_constant_override("separation", 8)
	margin.add_child(window_box)
	var start_scroll := ScrollContainer.new()
	start_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	start_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	window_box.add_child(start_scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 5)
	start_scroll.add_child(box)
	var start_scene := PageScenes.new()
	start_scene.name = "StartScene"
	start_scene.page_id = "start"
	start_scene.custom_minimum_size = Vector2(600, 128)
	start_scene.sync_state(sim.state)
	box.add_child(start_scene)
	box.add_child(text_label("公司名称", 15, Color("#f4ead7")))
	start_company_input = LineEdit.new()
	start_company_input.text = "新中关村科技"
	start_company_input.max_length = 24
	start_company_input.custom_minimum_size.y = 40
	box.add_child(start_company_input)
	box.add_child(text_label("CEO 姓名", 15, Color("#f4ead7")))
	start_ceo_input = LineEdit.new()
	start_ceo_input.text = "创业者"
	start_ceo_input.max_length = 16
	start_ceo_input.custom_minimum_size.y = 40
	box.add_child(start_ceo_input)
	box.add_child(text_label("经营难度", 15, Color("#f4ead7")))
	difficulty_option = OptionButton.new()
	for id in sim.Content.difficulty_defs():
		var index := difficulty_option.item_count
		difficulty_option.add_item(sim.Content.difficulty_defs()[id].name)
		difficulty_option.set_item_metadata(index, id)
		difficulty_option.set_item_icon(index, MenuVisuals.icon("finance"))
	difficulty_option.custom_minimum_size.y = 42
	difficulty_option.item_selected.connect(_on_start_mode_changed)
	box.add_child(difficulty_option)
	box.add_child(text_label("开局策略", 15, Color("#f4ead7")))
	strategy_option = OptionButton.new()
	for id in sim.Content.strategy_defs():
		var definition: Dictionary = sim.Content.strategy_defs()[id]
		var index := strategy_option.item_count
		var unlocked := sim.strategy_is_unlocked(id)
		var option_text := String(definition.name) if unlocked else "%s（需生涯 Lv.%d）" % [definition.name, int(definition.unlock_level)]
		strategy_option.add_item(option_text)
		strategy_option.set_item_metadata(index, id)
		strategy_option.set_item_disabled(index, not unlocked)
		var strategy_icon := "dashboard"
		match String(id):
			"merchant": strategy_icon = "market"
			"capital": strategy_icon = "finance"
			"incubator": strategy_icon = "research"
			"franchise": strategy_icon = "estate"
		strategy_option.set_item_icon(index, MenuVisuals.icon(strategy_icon))
	strategy_option.custom_minimum_size.y = 42
	strategy_option.item_selected.connect(_on_start_mode_changed)
	box.add_child(strategy_option)
	box.add_child(text_label("独立存档位", 15, Color("#f4ead7")))
	start_slot_option = OptionButton.new()
	for slot in range(1, 4):
		start_slot_option.add_item("存档 %d" % slot, slot)
		start_slot_option.set_item_icon(slot - 1, MenuVisuals.icon("save"))
	start_slot_option.custom_minimum_size.y = 42
	box.add_child(start_slot_option)
	start_mode_detail = wrap_label("", 14, Color("#c9d1d8"))
	box.add_child(start_mode_detail)
	start_error = wrap_label("", 14, RED)
	box.add_child(start_error)
	var create := Button.new()
	create.text = "创建公司并开始"
	create.custom_minimum_size.y = 46
	create.add_theme_font_size_override("font_size", 17)
	create.add_theme_color_override("font_color", INK)
	create.add_theme_stylebox_override("normal", _menu_style(AMBER, AMBER))
	create.add_theme_stylebox_override("hover", _menu_style(Color("#e5ae52"), AMBER))
	create.add_theme_stylebox_override("pressed", _menu_style(Color("#c88c31"), AMBER))
	create.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_button_icon(create, "dashboard", 22)
	create.pressed.connect(_create_company_from_start)
	window_box.add_child(create)
	_select_start_option(difficulty_option, "standard")
	_select_start_option(strategy_option, "balanced")
	_update_start_mode_detail()
	add_child(start_window)

func _select_start_option(option: OptionButton, id: String) -> void:
	for index in range(option.item_count):
		if String(option.get_item_metadata(index)) == id:
			option.select(index)
			return

func _on_start_mode_changed(_index: int) -> void:
	_update_start_mode_detail()

func _update_start_mode_detail() -> void:
	var difficulty_id := String(difficulty_option.get_selected_metadata())
	var strategy_id := String(strategy_option.get_selected_metadata())
	var difficulty: Dictionary = sim.Content.difficulty_defs()[difficulty_id]
	var strategy: Dictionary = sim.Content.strategy_defs()[strategy_id]
	start_mode_detail.text = difficulty.name + "：" + difficulty.desc + "\n" + strategy.name + "：" + strategy.desc

func _show_start_window() -> void:
	start_company_input.text = sim.state.company
	start_ceo_input.text = sim.state.ceo
	_select_start_option(difficulty_option, String(sim.state.get("difficulty", "standard")))
	_select_start_option(strategy_option, String(sim.state.get("strategy", "balanced")))
	_update_start_mode_detail()
	start_slot_option.select(current_slot - 1)
	start_error.text = ""
	start_window.popup_centered(Vector2i(680, 590))
	start_company_input.grab_focus()

func _create_company_from_start() -> void:
	current_slot = start_slot_option.get_selected_id()
	var difficulty_id := String(difficulty_option.get_selected_metadata())
	var strategy_id := String(strategy_option.get_selected_metadata())
	var result: Dictionary = sim.start_company(start_company_input.text, start_ceo_input.text, difficulty_id, strategy_id)
	if not result.ok:
		start_error.text = result.message
		start_window.popup_centered(Vector2i(680, 590))
		return
	var saved: Dictionary = _save_current_slot()
	if not saved.ok:
		start_error.text = saved.message
		return
	shown_event_id = ""
	start_window.hide()
	render()
	audio.play("success")
	if sim.state.settings.show_tips:
		var welcome := "先承接一个商业项目获得回款，再启动自研产品。每月记得检查库存与订单。"
		if int(sim.state.get("legacy_level", 0)) > 0:
			welcome += "\n生涯传承已生效：" + String(sim.legacy_info().name) + " · " + String(sim.legacy_info().bonusDesc)
		show_message("欢迎来到中关村", welcome)

func _header_stat(icon_id: String, label: Label) -> PanelContainer:
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = TILE
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	chip.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.add_child(_make_icon(icon_id, 20))
	row.add_child(label)
	chip.add_child(row)
	return chip

func _build_header() -> PanelContainer:
	var panel := panel_style(PANEL, BORDER)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var company := HBoxContainer.new()
	company.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	company.add_theme_constant_override("separation", 10)
	company.add_child(_make_icon("dashboard", 30))
	company_label = header_label("新中关村科技", 23)
	company_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	company.add_child(company_label)
	box.add_child(company)
	date_label = header_label("", 17)
	box.add_child(_header_stat("advance", date_label))
	cash_label = header_label("", 21)
	box.add_child(_header_stat("finance", cash_label))
	rep_label = header_label("", 15)
	box.add_child(_header_stat("talent", rep_label))
	share_label = header_label("", 15)
	box.add_child(_header_stat("report", share_label))
	save_button = make_button("保存", "save", "", false)
	save_button.custom_minimum_size.x = 96
	box.add_child(save_button)
	return panel

func _menu_style(color: Color, border: Color, selected: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.border_width_bottom = 4 if selected else 1
	style.set_corner_radius_all(9)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 7
	return style

func _build_tabs() -> PanelContainer:
	var panel := PanelContainer.new()
	var panel_stylebox := _menu_style(INK, INK)
	panel_stylebox.content_margin_left = 10
	panel_stylebox.content_margin_right = 10
	panel_stylebox.content_margin_top = 9
	panel_stylebox.content_margin_bottom = 9
	panel.add_theme_stylebox_override("panel", panel_stylebox)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var names := ["经营台", "商业项目", "自研产品", "市场订单", "人才团队", "地产投资", "财务融资", "经营报表"]
	var icons := ["dashboard", "projects", "research", "market", "talent", "estate", "finance", "report"]
	var group := ButtonGroup.new()
	for i in range(names.size()):
		var button := Button.new()
		button.text = names[i]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = i == current_tab
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 74
		button.add_theme_font_size_override("font_size", 16)
		button.icon = MenuVisuals.icon(icons[i])
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.add_theme_constant_override("icon_max_width", 30)
		button.add_theme_constant_override("h_separation", 5)
		button.add_theme_stylebox_override("normal", _menu_style(PANEL, BORDER))
		button.add_theme_stylebox_override("hover", _menu_style(HOVER, Color("#8ba9bb")))
		button.add_theme_stylebox_override("pressed", _menu_style(AMBER, Color("#f1c46f"), true))
		button.add_theme_stylebox_override("hover_pressed", _menu_style(Color("#edb85f"), Color("#f1c46f"), true))
		for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(color_name, INK)
		var focus := _menu_style(Color(0, 0, 0, 0), Color("#75a7ff"))
		focus.set_border_width_all(2)
		button.add_theme_stylebox_override("focus", focus)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.tooltip_text = "%s · Ctrl + %d" % [names[i], i + 1]
		button.pressed.connect(_switch_tab.bind(i))
		row.add_child(button)
		tab_buttons.append(button)
	panel.add_child(row)
	return panel

func _build_footer() -> PanelContainer:
	var panel := panel_style(INK, INK)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	preview_label = header_label("", 15)
	preview_label.add_theme_color_override("font_color", Color("#dbe6ed"))
	preview_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(preview_label)
	advance_button = make_button("结算并进入下个月", "advance", "", true)
	advance_button.custom_minimum_size = Vector2(240, 48)
	row.add_child(advance_button)
	return panel

func panel_style(color: Color, border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.shadow_color = Color(0.05, 0.10, 0.15, 0.08)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	return panel

func header_label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", INK)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _apply_button_icon(button: Button, id: String, icon_size: int = 18) -> void:
	button.icon = MenuVisuals.icon(id)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", icon_size)
	button.add_theme_constant_override("h_separation", 7)

func make_button(text: String, action: String, payload: String = "", primary: bool = false, available: bool = true, reason: String = "") -> Button:
	var button := Button.new()
	button.text = text
	var icon_id := MenuVisuals.action_icon(action, payload)
	if icon_id.is_empty():
		icon_id = _page_icon_id()
	_apply_button_icon(button, icon_id)
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size", 15)
	var normal_color := AMBER if primary else TILE
	var normal_border := AMBER if primary else BORDER
	button.add_theme_stylebox_override("normal", _menu_style(normal_color, normal_border))
	button.add_theme_stylebox_override("hover", _menu_style(Color("#edb85f") if primary else HOVER, normal_border))
	button.add_theme_stylebox_override("pressed", _menu_style(Color("#cc8d32") if primary else Color("#c8dce7"), normal_border))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, INK)
	var focus := _menu_style(Color(0, 0, 0, 0), Color("#4c8dca"))
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", _menu_style(Color("#e1e6ea"), Color("#bdc7cf")))
	button.add_theme_color_override("font_disabled_color", Color("#78838d"))
	button.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	button.disabled = not available
	button.tooltip_text = reason if not available else ""
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if available else Control.CURSOR_FORBIDDEN
	button.pressed.connect(_on_action.bind(action, payload))
	return button

func _switch_tab(index: int) -> void:
	current_tab = clampi(index, 0, 7)
	scroll.scroll_vertical = 0
	render()
	_focus_first_action.call_deferred()

func _focus_first_action() -> void:
	var button := _find_first_button(content)
	if button != null:
		button.grab_focus()

func _find_first_button(node: Node) -> Button:
	if node is Button and node.is_visible_in_tree() and not node.disabled:
		return node
	for child in node.get_children():
		var found := _find_first_button(child)
		if found != null:
			return found
	return null

func _shortcut_action(event: InputEventKey) -> String:
	if not event.pressed or event.echo:
		return ""
	if event.keycode == KEY_F1:
		return "help"
	if not event.ctrl_pressed:
		return ""
	for index in range(8):
		if event.keycode == KEY_1 + index:
			return "tab:%d" % index
	if event.keycode == KEY_S:
		return "save"
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		return "advance"
	return ""

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var action := _shortcut_action(event)
	if action.is_empty():
		return
	if is_instance_valid(start_window) and start_window.visible:
		return
	if is_instance_valid(product_name_dialog) and product_name_dialog.visible:
		return
	if is_instance_valid(pricing_dialog) and pricing_dialog.visible:
		return
	if action == "help":
		show_message("键盘快捷键", "Ctrl + 1—8：切换经营页面\nCtrl + S：保存当前槽位\nCtrl + Enter：结算并进入下个月\nTab / Shift + Tab：前后移动焦点\nEnter / Space：激活焦点按钮\nF1：打开此帮助")
	elif action == "save":
		_on_action("save")
	elif action == "advance":
		_on_action("advance")
	elif action.begins_with("tab:"):
		_switch_tab(int(action.get_slice(":", 1)))
	get_viewport().set_input_as_handled()

func _sync_audio_settings() -> void:
	audio.set_enabled(sim.state.settings.sound_enabled)
	audio.set_volume(sim.state.settings.sound_volume)
	audio.set_music_enabled(sim.state.settings.music_enabled)
	audio.set_music_volume(sim.state.settings.music_volume)
	audio.sync_music(sim.era_index())

func render() -> void:
	_sync_audio_settings()
	company_label.text = sim.state.company
	date_label.text = sim.date_label()
	cash_label.text = sim.money(sim.state.cash)
	cash_label.add_theme_color_override("font_color", RED if sim.state.cash < sim.monthly_cost() * 3 else GREEN)
	rep_label.text = "声望 %d" % sim.state.rep
	share_label.text = "份额 %.1f%%" % sim.state.share
	preview_label.text = "下月固定支出 %s · 工资 %s · 办公 %s" % [sim.money(sim.monthly_cost()), sim.money(sim.payroll()), sim.money(sim.office_rent())]
	if sim.loan_payment_due() > 0:
		preview_label.text += " · 贷款待还 " + sim.money(sim.loan_payment_due())
	var monthly_risk_count := sim.monthly_risk_checks().size()
	if monthly_risk_count > 0:
		preview_label.text += " · 月结待办 %d 项" % monthly_risk_count
	if bool(sim.state.settings.get("auto_advance", false)):
		preview_label.text += " · 自动月结中（%.0f 秒 · 已连续 %d 月）" % [float(sim.state.settings.get("auto_interval", 3.0)), int(sim.state.auto_run_stats.months)]
	if String(sim.state.get("automation_preset", "manual")) != "manual":
		preview_label.text += " · 自动化：" + String(sim.automation_preset_info().name)
	if not sim.state.pending_event.is_empty():
		preview_label.text = "待处理经营事件：%s · %s" % [sim.state.pending_event.title, preview_label.text]
	var advance_reason := ""
	if sim.state.game_over:
		advance_reason = "本局已经结束，请读取存档或开始新游戏。"
	elif not sim.state.pending_event.is_empty():
		advance_reason = "请先处理经营事件，再推进月份。"
	advance_button.disabled = not advance_reason.is_empty()
	advance_button.tooltip_text = advance_reason
	advance_button.focus_mode = Control.FOCUS_NONE if advance_button.disabled else Control.FOCUS_ALL
	advance_button.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if advance_button.disabled else Control.CURSOR_ARROW
	for i in range(tab_buttons.size()):
		tab_buttons[i].button_pressed = i == current_tab
	for child in content.get_children():
		child.queue_free()
	if current_tab > 0:
		add_page_scene(_page_icon_id())
	match current_tab:
		0: render_dashboard()
		1: render_projects()
		2: render_research()
		3: render_market()
		4: render_talent()
		5: render_estate()
		6: render_finance()
		7: render_report()
	_maybe_show_event()
	_sync_auto_advance()

func _page_icon_id() -> String:
	return ["dashboard", "projects", "research", "market", "talent", "estate", "finance", "report"][current_tab]

func _make_icon(id: String, icon_size: int = 30) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = MenuVisuals.icon(id)
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func add_page_scene(id: String) -> void:
	var panel := panel_style(PANEL, BORDER)
	var scene := PageScenes.new()
	scene.name = "PageScene_" + id
	scene.page_id = id
	scene.custom_minimum_size = Vector2(960, 260)
	scene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene.sync_state(sim.state)
	scene.action_requested.connect(_on_action)
	panel.add_child(scene)
	content.add_child(panel)

func add_panel_to(parent: Node, title: String, subtitle: String = "") -> VBoxContainer:
	var panel := panel_style(PANEL, BORDER)
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	heading.add_child(_make_icon(_page_icon_id(), 30))
	heading.add_child(text_label(title, 20, INK))
	box.add_child(heading)
	if not subtitle.is_empty():
		box.add_child(wrap_label(subtitle, 14, MUTED))
	return box

func add_panel(title: String, subtitle: String = "") -> VBoxContainer:
	var box := add_panel_to(content, title, subtitle)
	if current_tab == 0:
		var important := title.begins_with("生涯结局") or title.begins_with("月结前检查")
		important = important or (title.begins_with("第 ") and resume_auto_after_quarter)
		important = important or (title.begins_with("时代与年度") and not sim.state.pending_event.is_empty())
		important = important or (title.begins_with("当前路线") and bool(sim.route_achievement_status().get("complete", false)))
		_set_detail_visibility(box, important)
	return box

func _set_detail_visibility(box: VBoxContainer, important: bool = false) -> void:
	box.get_parent().visible = dashboard_expanded or important

func text_label(text: String, size: int = 16, color: Color = INK) -> Label:
	var label := header_label(text, size)
	label.add_theme_color_override("font_color", color)
	return label

func wrap_label(text: String, size: int = 15, color: Color = MUTED) -> Label:
	var label := text_label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _make_setting_check(text: String, pressed: bool, callback: Callable) -> CheckButton:
	var check := CheckButton.new()
	check.text = text
	check.button_pressed = pressed
	check.custom_minimum_size.y = 40
	check.add_theme_font_size_override("font_size", 16)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		check.add_theme_color_override(color_name, INK)
	check.toggled.connect(callback)
	return check

func add_metrics(parent: VBoxContainer, rows: Array, columns: int = 0) -> void:
	var grid := GridContainer.new()
	grid.columns = (2 if compact_layout else 4) if columns == 0 else columns
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	parent.add_child(grid)
	for row in rows:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := StyleBoxFlat.new()
		style.bg_color = TILE
		style.border_color = BORDER
		style.set_border_width_all(1)
		style.set_corner_radius_all(10)
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 9
		style.content_margin_bottom = 9
		tile.add_theme_stylebox_override("panel", style)
		var row_box := HBoxContainer.new()
		row_box.add_theme_constant_override("separation", 9)
		row_box.add_child(_make_icon(_page_icon_id(), 25))
		var label := text_label("%s\n%s" % [row[0], row[1]], 15, INK)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_box.add_child(label)
		tile.add_child(row_box)
		grid.add_child(tile)

func _render_product_mainline(parent: Node = null) -> void:
	var mainline := add_panel_to(content if parent == null else parent, "科技工坊 · 实时经营场景", "点击立体设施进入经营操作；右侧指挥中心提供当前建议。")
	mainline.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var world := GameWorld.new()
	world.name = "GameWorld"
	world.custom_minimum_size = Vector2(760, 420)
	world.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	world.sync_state(sim.state)
	world.action_requested.connect(_on_action)
	mainline.add_child(world)

func _add_first_year_guide(parent: VBoxContainer) -> void:
	if int(sim.state.months) >= 12:
		parent.add_child(wrap_label("首年经营已完成 · 可在经营报表查看年度总结与生涯规划。", 14, GREEN))
		return
	var quarter_index := clampi(int(sim.state.months) / 3, 0, 3)
	var guide: Dictionary = sim.quarterly_challenge_info()
	var stage_names := ["起步与现金流", "产品与交付", "团队与品牌", "年度冲刺"]
	parent.add_child(text_label("首年经营节奏 · 第 %d 季 · %d—%d 月 · %s" % [quarter_index + 1, quarter_index * 3 + 1, quarter_index * 3 + 3, stage_names[quarter_index]], 16, INK))
	var advice := "承接商业项目并关注季度目标，保留现金安全垫。"
	match String(guide.get("id", "")):
		"delivery": advice = "优先签约代理或发布产品，用真实订单完成交付目标。"
		"research": advice = "尽早启动自研并推进研发，进度到 100% 后发布产品。"
		"cash": advice = "优先承接高回款合同，控制支出并积累现金。"
	parent.add_child(wrap_label("阶段建议 · " + advice, 13, MUTED))
	parent.add_child(wrap_label("本季目标 · %s · %d/%d %s · 剩余 %d 月 · 奖励 %s＋声望 2" % [guide.name, guide.current, guide.target, guide.unit, guide.remainingMonths, sim.money(guide.reward)], 14, GREEN if bool(guide.complete) else INK))
	var progress := ProgressBar.new()
	progress.max_value = int(guide.target)
	progress.value = int(guide.current)
	progress.custom_minimum_size.y = 20
	parent.add_child(progress)
	var rewards: Dictionary = sim.achievement_overview()
	if int(rewards.pendingReward) > 0:
		parent.add_child(wrap_label("奖励待领取 · 共 %d 项已解锁 · 待领现金 %s" % [rewards.unlocked, sim.money(rewards.pendingReward)], 14, GREEN))
		parent.add_child(make_button("领取一笔待领奖励", "claim_next_reward", "", true))

func render_dashboard() -> void:
	if sim.state.game_over:
		var summary: Dictionary = sim.career_summary()
		var ending := add_panel("生涯结局 · %s · %s" % [summary.rating, summary.title], "主动生涯收官" if sim.state.career_ended else "现金流断裂，本局结束")
		add_metrics(ending, [["生涯评分", str(summary.score)], ["经营时间", "%d 个月" % sim.state.months], ["累计收入", sim.money(sim.state.total_revenue)], ["完成订单", str(sim.state.orders_completed)]])
		ending.add_child(wrap_label(summary.description, 17, INK))
		ending.add_child(make_button("查看生涯报表与成就", "goto", "report", true))
		return
	var dashboard_primary: BoxContainer
	if compact_layout:
		dashboard_primary = VBoxContainer.new()
	else:
		dashboard_primary = HBoxContainer.new()
	dashboard_primary.add_theme_constant_override("separation", 14)
	content.add_child(dashboard_primary)
	_render_product_mainline(dashboard_primary)
	var command := add_panel_to(dashboard_primary, "经营指挥中心", "当前建议、关键状态与常用操作集中在这里。")
	command.get_parent().custom_minimum_size.x = 0 if compact_layout else 330
	var suggestion := "先承接商业项目，建立现金流。"
	if not sim.state.pending_event.is_empty():
		suggestion = "经营变化需要决策：请先处理“%s”。" % sim.state.pending_event.title
	elif sim.state.npc_pressure.months > 0:
		suggestion = "%s 正在压低需求，可在市场订单页进行定向应对。" % sim.state.npc_pressure.source
	elif not sim.state.research.is_empty():
		suggestion = "研发正在推进；进度到 100% 后发布产品。"
	elif not sim.state.products.is_empty() and pending_orders() > 0:
		suggestion = "优先备货并交付订单，避免逾期损失声望。"
	elif sim.state.project.is_empty() and sim.state.products.is_empty():
		suggestion = "可以启动自研，也可以先做商业项目积累资金。"
	command.add_child(wrap_label("本月建议 · " + suggestion, 16, INK))
	add_metrics(command, [["员工", "%d 人" % sim.state.staff], ["团队能力", str(sim.state.ability)], ["知名度", str(sim.state.awareness)], ["本月净现金流", sim.money(sim.state.last_net)]], 2)
	_add_first_year_guide(command)
	command.add_child(text_label("本月经营状态", 16, MUTED))
	if not sim.state.project.is_empty():
		command.add_child(wrap_label("商业项目：%s · 剩余 %d 个月" % [sim.state.project.name, sim.state.project.months_left], 15, INK))
	else:
		command.add_child(wrap_label("商业项目：当前空闲，可承接新合同", 15, MUTED))
	if not sim.state.research.is_empty():
		command.add_child(wrap_label("自研项目：%s" % sim.state.research.name, 15, INK))
		var progress := ProgressBar.new()
		progress.value = sim.state.research.progress
		progress.custom_minimum_size.y = 22
		command.add_child(progress)
	elif sim.state.products.is_empty():
		command.add_child(wrap_label("自研产品：尚未立项", 15, MUTED))
	else:
		command.add_child(wrap_label("自研产品：%d 款 · 待处理订单 %d 笔" % [sim.state.products.size(), pending_orders()], 15, INK))
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 7)
	command.add_child(actions)
	actions.add_child(make_button("去接项目", "goto", "projects", true))
	actions.add_child(make_button("去自研", "goto", "research"))
	actions.add_child(make_button("检查订单（%d）" % pending_orders(), "goto", "market"))
	actions.add_child(make_button("管理人才团队", "goto", "talent"))
	command.add_child(make_button("收起经营详情" if dashboard_expanded else "展开经营详情", "dashboard_details"))
	var quarterly: Dictionary = sim.quarterly_challenge_info()
	var quarter_panel := add_panel("第 %d 季度挑战 · %s" % [quarterly.quarter, quarterly.name], quarterly.desc)
	quarter_panel.add_child(text_label("挑战等级 Lv.%d · 目标系数 ×%.2f · 奖励系数 ×%.2f" % [quarterly.get("challengeLevel", 1), float(quarterly.get("targetFactor", 1.0)), float(quarterly.get("rewardFactor", 1.0))], 13, MUTED))
	add_metrics(quarter_panel, [["当前进度", "%d/%d %s" % [quarterly.current, quarterly.target, quarterly.unit]], ["剩余时间", "%d 个月" % quarterly.remainingMonths], ["完成奖励", sim.money(quarterly.reward)], ["额外奖励", "声望 +2"]])
	var quarterly_stats: Dictionary = sim.quarterly_statistics()
	var record_text := "暂无已结算季度" if int(quarterly_stats.total) == 0 else "近 %d 季完成 %d · 完成率 %d%%" % [quarterly_stats.total, quarterly_stats.completed, quarterly_stats.completionRate]
	quarter_panel.add_child(text_label("季度战绩 · %s · 当前连胜 %d · 最佳 %d" % [record_text, quarterly_stats.currentStreak, quarterly_stats.bestStreak], 13, INK))
	var streak_hint := "连续完成 2 个季度开始获得连胜奖金" if int(quarterly_stats.currentStreak) == 0 else "下次成功额外连胜奖金 " + sim.money(quarterly_stats.nextBonus)
	quarter_panel.add_child(text_label(streak_hint + " · 单次连胜奖金上限 " + sim.money(10000), 13, GREEN if int(quarterly_stats.nextBonus) > 0 else MUTED))
	var review: Dictionary = sim.quarterly_review()
	quarter_panel.add_child(wrap_label(("上季复盘 · " if review.available else "季度复盘 · ") + String(review.title) + " · " + String(review.detail), 13, GREEN if String(review.title) in ["已达成", "超额完成"] else MUTED))
	var recommendation: Dictionary = sim.quarterly_recommendation()
	if recommendation.available:
		quarter_panel.add_child(wrap_label("季度推荐 · %s · %s" % [recommendation.name, recommendation.reason], 13, INK))
		var already_recommended := String(quarterly.id) == String(recommendation.id)
		var can_recommend := not already_recommended and not bool(quarterly.get("selectionLocked", false))
		var recommend_reason := "当前已是推荐挑战。" if already_recommended else "当前挑战已有进度，不能更换。" if not can_recommend else ""
		quarter_panel.add_child(make_button("采用推荐 · " + String(recommendation.name), "quarterly_select", String(recommendation.id), false, can_recommend, recommend_reason))
	var effectiveness: Dictionary = sim.quarterly_recommendation_effectiveness()
	var effectiveness_text := "尚无季度结果" if int(effectiveness.shown) == 0 else "已记录 %d 季 · 采纳率 %d%% · 采纳后完成率 %d%%" % [effectiveness.shown, effectiveness.adoptionRate, effectiveness.adoptedCompletionRate]
	quarter_panel.add_child(text_label("推荐效果 · " + effectiveness_text, 13, MUTED))
	var quarter_options := HBoxContainer.new()
	quarter_options.add_theme_constant_override("separation", 8)
	quarter_panel.add_child(quarter_options)
	for option in sim.quarterly_challenge_options():
		var selected := String(option.id) == String(quarterly.id)
		var locked := bool(quarterly.get("selectionLocked", false))
		var reason := "当前已选择该挑战。" if selected else "当前挑战已有进度，不能更换。" if locked else ""
		var button := make_button(("当前 · " if selected else "选择 · ") + String(option.name), "quarterly_select", String(option.id), selected, not selected and not locked, reason)
		button.tooltip_text = String(option.desc) + " 奖励 " + sim.money(option.reward) if reason.is_empty() else reason
		quarter_options.add_child(button)
	if resume_auto_after_quarter:
		quarter_panel.add_child(make_button("保持当前挑战并恢复自动月结", "quarterly_continue", String(quarterly.id), true))
	var quarter_progress := ProgressBar.new()
	quarter_progress.max_value = int(quarterly.target)
	quarter_progress.value = int(quarterly.current)
	quarter_progress.custom_minimum_size.y = 24
	quarter_panel.add_child(quarter_progress)
	quarter_panel.add_child(text_label("目标已达成，季度结算时领取" if quarterly.complete else "每三个月自动结算；失败无额外惩罚", 14, GREEN if quarterly.complete else MUTED))
	for entry in sim.state.quarterly_history.slice(0, 3):
		var bonus_text := " · 连胜奖金 " + sim.money(entry.get("streakBonus", 0)) if int(entry.get("streakBonus", 0)) > 0 else ""
		quarter_panel.add_child(text_label("第 %d 季度 · %s · %s · %d/%d %s%s" % [entry.quarter, entry.name, "已完成" if entry.complete else "未达成", entry.current, entry.target, entry.unit, bonus_text], 13, GREEN if entry.complete else MUTED))
	var competition: Dictionary = sim.quarterly_competition_info()
	var competition_stats: Dictionary = sim.quarterly_competition_stats()
	quarter_panel.add_child(wrap_label("季度对手 · 玩家 %d 分 · 最强 %s %d 分 · 当前第 %d/%d" % [competition.playerScore, competition.leader.name, competition.leader.score, competition.rank, competition.rivals.size() + 1], 13, GREEN if competition.projectedWin else INK))
	var league: Dictionary = sim.annual_league_info()
	quarter_panel.add_child(wrap_label("年度联赛 · %d · 已赛 %d/4 · 玩家 %d 分 · 当前第 %d/%d" % [league.year, league.completedQuarters, league.playerPoints, league.playerRank, league.rows.size()], 13, GREEN if int(league.playerRank) == 1 else INK))
	for index in range(league.rows.size()):
		var row: Dictionary = league.rows[index]
		quarter_panel.add_child(text_label("联赛积分 · 第 %d · %s · %d 分" % [index + 1, row.name, row.points], 12, GREEN if bool(row.isPlayer) else MUTED))
	if bool(competition.season.active):
		quarter_panel.add_child(wrap_label("赛季决赛 · %s · 对手阶段 +%d · 夺冠额外 %s＋品牌 %d" % [competition.season.stageName, competition.season.bonus, sim.money(competition.season.reward), competition.season.brandReward], 14, GREEN if competition.projectedWin else INK))
		quarter_panel.add_child(text_label("年度总冠军 · 第 4 季夺冠且积分第一 · 额外 ¥20,000＋品牌 10", 12, MUTED))
		var reward_preview: Dictionary = sim.season_reward_preview()
		var preview_text := "按当前比分可获得" if bool(reward_preview.projectedWin) else "当前未达胜利线 · 夺冠总奖励"
		quarter_panel.add_child(wrap_label("冠军预览 · %s %s＋品牌 %d" % [preview_text, sim.money(reward_preview.potentialCash), reward_preview.potentialBrand], 13, GREEN if bool(reward_preview.projectedWin) else MUTED))
		if not String(competition.season.sponsorId).is_empty():
			quarter_panel.add_child(text_label("赛季赞助 · %s · 尾款 %s · 备战折扣 %d%%" % [competition.season.sponsorName, sim.money(competition.season.sponsorCash), competition.season.sponsorPrepDiscount], 13, GREEN))
			if bool(competition.season.get("sponsorLegacyPartner", false)):
				var legacy_loyalty: Dictionary = sim.season_sponsor_loyalty(String(competition.season.sponsorId))
				quarter_panel.add_child(text_label("赞助传承 · 历史履约 %d 次 · 传承伙伴签约加成已生效" % int(legacy_loyalty.legacyFulfilled), 13, GREEN))
		else:
			var sponsor_recommendation: Dictionary = sim.season_sponsor_recommendation()
			if bool(sponsor_recommendation.get("available", false)):
				quarter_panel.add_child(wrap_label("赞助推荐 · %s · 签约 %s · %s" % [sponsor_recommendation.name, sim.money(sponsor_recommendation.upfront), sponsor_recommendation.reason], 13, INK))
				quarter_panel.add_child(make_button("采用赞助推荐 · %s" % sponsor_recommendation.name, "season_sponsor", String(sponsor_recommendation.id), true))
			for offer in sim.season_sponsor_offers():
				var renewal: Dictionary = sim.season_sponsor_renewal_info(String(offer.id))
				if bool(renewal.get("available", false)):
					quarter_panel.add_child(make_button("续约谈判 · %s · 签约 +%s · 尾款 +%s" % [renewal.name, sim.money(renewal.upfrontBonus), sim.money(renewal.tailBonus)], "season_negotiate", String(offer.id)))
				quarter_panel.add_child(make_button("赞助 · %s · 签约 %s · 尾款 %s · %s" % [offer.name, sim.money(offer.upfront), sim.money(offer.contractCash), offer.desc], "season_sponsor", String(offer.id)))
		if not String(competition.season.preparationId).is_empty():
			quarter_panel.add_child(text_label("赛季备战 · %s · 已生效" % competition.season.preparationName, 13, GREEN))
		else:
			var preparation_recommendation: Dictionary = sim.season_preparation_recommendation()
			if bool(preparation_recommendation.get("available", false)):
				quarter_panel.add_child(wrap_label("备战推荐 · %s · %s · %s" % [preparation_recommendation.name, sim.money(preparation_recommendation.cost), preparation_recommendation.reason], 13, INK))
				quarter_panel.add_child(make_button("采用备战推荐 · %s" % preparation_recommendation.name, "season_prepare", String(preparation_recommendation.id), true))
			for option in sim.season_preparation_options():
				quarter_panel.add_child(make_button("%s · %s · %s" % [option.name, sim.money(option.cost), option.desc], "season_prepare", String(option.id), false, bool(option.affordable), "现金不足"))
		var comparison: Dictionary = sim.season_reward_comparison()
		if bool(comparison.get("available", false)):
			var cash_route: Dictionary = comparison.rows[0]
			var brand_route: Dictionary = comparison.rows[1]
			quarter_panel.add_child(wrap_label("路线对比 · 现金扩张 %s＋品牌 %d ｜ 品牌跃升 %s＋品牌 %d" % [sim.money(cash_route.totalCash), cash_route.totalBrand, sim.money(brand_route.totalCash), brand_route.totalBrand], 12, INK))
			quarter_panel.add_child(text_label("路线建议 · " + ("品牌跃升 · 当前更缺品牌" if String(comparison.recommendedChoice) == "brand" else "现金扩张 · 优先现金安全"), 12, MUTED))
		var reward_choice: Dictionary = sim.state.get("season_reward_choice", {})
		if int(reward_choice.get("quarter", -1)) == int(competition.quarter):
			quarter_panel.add_child(text_label("冠军路线 · %s · 已选定" % competition.season.rewardChoiceName, 13, GREEN))
		else:
			quarter_panel.add_child(text_label("冠军路线 · 默认现金扩张 · 可在结算前选择", 12, MUTED))
			quarter_panel.add_child(make_button("冠军奖励 · 现金扩张", "season_reward", "cash"))
			quarter_panel.add_child(make_button("冠军奖励 · 品牌跃升", "season_reward", "brand"))
	for rival in competition.rivals:
		quarter_panel.add_child(text_label("对手评分 · %s · %d 分 · 技术 %d" % [rival.name, rival.score, rival.tech], 12, MUTED))
		quarter_panel.add_child(text_label("对手强度 · %s · %s · 近 %d 季胜率 %d%%" % [rival.name, rival.strengthLabel, rival.strengthRounds, rival.strengthWinRate], 12, MUTED if int(rival.strengthAdjustment) == 0 else INK))
		var season_text := " · 赛季 +%d" % rival.seasonBonus if int(rival.seasonBonus) > 0 else ""
		quarter_panel.add_child(text_label("对手行动 · %s · %s · %s · +%d 分%s%s" % [rival.name, rival.styleName, rival.actionName, rival.actionBonus, season_text, " · 已克制" if rival.countered else ""], 12, GREEN if rival.countered else MUTED))
	quarter_panel.add_child(text_label("强度规则 · 每位对手独立统计 · 满 4 季按胜率 ±10 分", 13, MUTED))
	var leader_forecast: Dictionary = sim.quarterly_rival_forecast(String(competition.leader.get("id", "")))
	if bool(leader_forecast.get("available", false)):
		quarter_panel.add_child(wrap_label("强度预告 · %s · 当前 %+d · 预计下季 %+d · 预计交锋 %d 轮" % [leader_forecast.name, leader_forecast.currentAdjustment, leader_forecast.nextAdjustment, leader_forecast.projectedRounds], 13, INK))
	var counterstrategy: Dictionary = sim.quarterly_counterstrategy()
	if bool(counterstrategy.get("available", false)):
		quarter_panel.add_child(wrap_label("应对策略 · %s · %s" % [counterstrategy.title, counterstrategy.detail], 13, GREEN if bool(counterstrategy.projectedWin) else INK))
		quarter_panel.add_child(make_button(String(counterstrategy.actionLabel), "goto", String(counterstrategy.action), true))
	if int(sim.state.get("legacy_counter_discount", 0)) > 0:
		quarter_panel.add_child(text_label("反制传承 · 历史克制成功率 %d%% · 本局克制成本 -%d%%" % [sim.state.get("legacy_counter_rate", 0), sim.state.get("legacy_counter_discount", 0)], 13, GREEN))
	var quarterly_counter: Dictionary = sim.state.get("quarterly_counter", {})
	if int(quarterly_counter.get("quarter", -1)) == int(competition.quarter):
		quarter_panel.add_child(wrap_label("本季克制 · %s · %s · %s · 修正 %d 分" % [quarterly_counter.rivalName, quarterly_counter.counterName, quarterly_counter.get("planName", "稳妥反制"), quarterly_counter.get("reduction", competition.leader.actionBonus)], 13, GREEN))
	else:
		quarter_panel.add_child(text_label("克制规则 · 每季一次 · 方案奖励不同 · 仅克制出手时最强并获胜发放", 12, MUTED))
		var counter_recommendation: Dictionary = sim.quarterly_counter_recommendation()
		if bool(counter_recommendation.get("available", false)):
			quarter_panel.add_child(wrap_label("克制推荐 · %s · %s · %s" % [counter_recommendation.planName, sim.money(counter_recommendation.cost), counter_recommendation.reason], 13, GREEN if bool(counter_recommendation.reserveSafe) else RED))
			quarter_panel.add_child(make_button("采用推荐 · %s" % counter_recommendation.planName, "quarterly_counter", String(counter_recommendation.rivalId) + ":" + String(counter_recommendation.planId), true))
		else:
			quarter_panel.add_child(text_label("克制推荐 · " + String(counter_recommendation.get("reason", "暂无可用方案")), 12, MUTED))
		var counter_plans: Array[Dictionary] = sim.quarterly_counter_plans(String(competition.leader.id))
		for plan in counter_plans:
			var plan_text := ""
			match String(plan.id):
				"standard": plan_text = "克制最强 · %s · %s" % [competition.leader.counterName, sim.money(plan.cost)]
				"economy": plan_text = "节约克制 · %s · 抵消 %d/%d 分" % [sim.money(plan.cost), plan.reduction, competition.leader.actionBonus]
				"overdrive": plan_text = "强攻克制 · %s · 额外 -2 分" % sim.money(plan.cost)
			var available := bool(plan.unlocked) and bool(plan.affordable)
			var reason := String(plan.unlockReason) if not bool(plan.unlocked) else "现金不足" if not bool(plan.affordable) else ""
			var plan_button := make_button(plan_text, "quarterly_counter", String(competition.leader.id) + ":" + String(plan.id), String(plan.id) == "standard", available, reason)
			plan_button.tooltip_text = String(plan.desc) if available else reason
			quarter_panel.add_child(plan_button)
			if String(plan.id) == "standard":
				var safety := "固定支出安全" if bool(plan.reserveSafe) else "低于 1 个月固定支出"
				quarter_panel.add_child(text_label("克制预算 · 稳妥支付后 %s · %s · 保底固定支出 %s" % [sim.money(plan.cashAfter), safety, sim.money(plan.monthlyReserve)], 12, GREEN if bool(plan.reserveSafe) else RED))
	var counter_stats: Dictionary = sim.quarterly_counter_stats()
	if int(counter_stats.attempts) == 0:
		quarter_panel.add_child(text_label("克制战绩 · 暂无记录 · 克制当季最强并获胜可解锁专属成就", 12, MUTED))
	else:
		quarter_panel.add_child(wrap_label("克制战绩 · 近 %d 次成功 %d · 成功率 %d%% · 累计奖励 %s · 净收益 %s" % [counter_stats.attempts, counter_stats.successes, counter_stats.successRate, sim.money(counter_stats.totalRewards), sim.money(counter_stats.netReward)], 13, GREEN if int(counter_stats.successes) > 0 else INK))
	var season_stats: Dictionary = sim.season_champion_stats()
	if int(season_stats.finals) == 0:
		quarter_panel.add_child(text_label("赛季战绩 · 暂无决赛 · 每 4 季举行一次", 12, MUTED))
	else:
		quarter_panel.add_child(wrap_label("赛季战绩 · 决赛 %d · 冠军 %d · 夺冠率 %d%% · 当前连冠 %d · 最佳 %d · 奖励 %s" % [season_stats.finals, season_stats.championships, season_stats.winRate, season_stats.currentStreak, season_stats.bestStreak, sim.money(season_stats.totalRewards)], 13, GREEN if int(season_stats.championships) > 0 else INK))
	quarter_panel.add_child(text_label("比拼战绩 · 近 %d 季胜 %d · 胜率 %d%% · 获胜奖励 ¥3,000＋品牌 2" % [competition_stats.total, competition_stats.wins, competition_stats.winRate], 13, INK))
	if not sim.state.quarterly_competition_history.is_empty():
		var last_competition: Dictionary = sim.state.quarterly_competition_history[0]
		quarter_panel.add_child(text_label("上季比拼 · %s · 玩家 %d · %s %d" % ["获胜" if last_competition.won else "未获胜", last_competition.playerScore, last_competition.rivalName, last_competition.rivalScore], 13, GREEN if last_competition.won else MUTED))
		if int(last_competition.get("counterReward", 0)) > 0:
			var counter_brand := int(last_competition.get("counterBrandReward", 1))
			var brand_text := "＋品牌 %d" % counter_brand if counter_brand > 0 else ""
			quarter_panel.add_child(text_label("上季克制 · %s · 额外奖励 %s%s" % [last_competition.get("counterPlanName", last_competition.counterName), sim.money(last_competition.counterReward), brand_text], 13, GREEN))
		if int(last_competition.get("counterLossBrandPenalty", 0)) > 0:
			quarter_panel.add_child(text_label("上季强攻风险 · 品牌 -%d" % last_competition.counterLossBrandPenalty, 13, RED))
		if int(last_competition.get("seasonReward", 0)) > 0:
			quarter_panel.add_child(text_label("赛季冠军 · 额外奖励 %s＋品牌 %d" % [sim.money(last_competition.seasonReward), last_competition.seasonBrandReward], 13, GREEN))
		if bool(last_competition.get("grandChampion", false)):
			quarter_panel.add_child(text_label("年度总冠军 · 额外奖励 %s＋品牌 %d" % [sim.money(last_competition.grandReward), last_competition.grandBrandReward], 13, GREEN))
	var health: Dictionary = sim.monthly_health()
	var health_trend: Dictionary = sim.health_trend()
	var health_panel := add_panel("经营健康度 · %s %d/100" % [health.grade, health.score], "现金 30% · 交付 30% · 品质 20% · 士气 20%")
	add_metrics(health_panel, [["现金安全", str(health.cash)], ["交付稳定", str(health.delivery)], ["产品品质", str(health.quality)], ["团队士气", str(health.morale)]])
	var health_progress := ProgressBar.new()
	health_progress.max_value = 100
	health_progress.value = int(health.score)
	health_progress.custom_minimum_size.y = 24
	health_panel.add_child(health_progress)
	var health_change := "首次记录，月结后显示环比" if not health_trend.available else "%s %+d 分" % [health_trend.direction, health_trend.delta]
	health_panel.add_child(text_label("健康度环比 · " + health_change, 14, GREEN if int(health_trend.delta) >= 0 else RED))
	var attribution: Dictionary = sim.health_attribution()
	var current_reasons: Array[String] = []
	for driver in attribution.current.slice(0, 2):
		current_reasons.append("%s -%d" % [driver.label, driver.impact])
	health_panel.add_child(wrap_label("主要扣分 · " + ("四项均为满分" if current_reasons.is_empty() else " · ".join(current_reasons)), 14, RED if not current_reasons.is_empty() else GREEN))
	if not attribution.current.is_empty():
		var primary: Dictionary = attribution.current[0]
		var recovery_plans: Array[Dictionary] = sim.health_recovery_plans()
		for recovery in recovery_plans:
			var prefix := "方案预览" if int(recovery.rank) == 1 else "备选方案 %d" % int(recovery.rank)
			health_panel.add_child(wrap_label("%s · %s · %s" % [prefix, recovery.name, recovery.costText], 15, INK))
			var cash_change := ("+" if int(recovery.cashDelta) > 0 else "") + sim.money(recovery.cashDelta)
			health_panel.add_child(text_label("预计健康度 · %d → %d（%+d） · 现金 %s · 资金成本 %s" % [recovery.beforeScore, recovery.afterScore, recovery.delta, cash_change, sim.money(recovery.longTermCost)], 14, GREEN if int(recovery.delta) > 0 else MUTED))
			if not String(recovery.get("reason", "")).is_empty():
				health_panel.add_child(wrap_label("暂不可执行 · " + String(recovery.reason), 14, RED))
			health_panel.add_child(make_button("执行方案 · " + String(recovery.name), "health_recovery", String(recovery.id), int(recovery.rank) == 1, bool(recovery.available), String(recovery.get("reason", ""))))
		health_panel.add_child(make_button("查看相关页面", "goto", String(primary.target)))
	var change_reasons: Array[String] = []
	for driver in attribution.changes.slice(0, 2):
		change_reasons.append("%s -%d（%d→%d）" % [driver.label, driver.impact, driver.previousScore, driver.score])
	var change_text := "等待首次月结" if not attribution.changeAvailable else "本月无新增扣分" if change_reasons.is_empty() else " · ".join(change_reasons)
	health_panel.add_child(wrap_label("环比归因 · " + change_text, 14, MUTED if change_reasons.is_empty() else RED))
	var health_chart := TrendChart.new()
	health_chart.name = "HealthTrendChart"
	health_chart.title = "近 12 个月健康度趋势"
	health_chart.custom_minimum_size.y = 190
	var health_scores: Array[float] = []
	var health_labels: Array[String] = []
	for point in health_trend.points:
		health_scores.append(float(point.healthScore))
		health_labels.append(String(point.label))
	health_chart.points = health_scores
	health_chart.labels = health_labels
	health_panel.add_child(health_chart)
	var risks: Array[Dictionary] = sim.monthly_risk_checks()
	if not risks.is_empty():
		var risk_panel := add_panel("月结前检查 · %d 项待处理" % risks.size(), "高风险项会在月结前要求再次确认；提醒项不会阻止经营。")
		for risk in risks.slice(0, 3):
			var prefix := "高风险 · " if String(risk.severity) == "critical" else "提醒 · "
			risk_panel.add_child(wrap_label(prefix + String(risk.text), 15, RED if String(risk.severity) == "critical" else INK))
		if risks.size() > 3:
			risk_panel.add_child(text_label("另有 %d 项，请检查相关经营页面。" % (risks.size() - 3), 14, MUTED))
		var risk_actions := HBoxContainer.new()
		risk_actions.add_theme_constant_override("separation", 10)
		risk_panel.add_child(risk_actions)
		var added_targets: Array[String] = []
		for risk in risks.slice(0, 3):
			if added_targets.has(String(risk.target)):
				continue
			added_targets.append(String(risk.target))
			risk_actions.add_child(make_button(String(risk.action), "goto", String(risk.target), risk_actions.get_child_count() == 0))
	var route: Dictionary = sim.route_challenge()
	if not route.is_empty():
		var route_panel := add_panel("当前路线 · " + String(route.name), route.desc)
		var route_text := "主目标 %d/%d" % [route.current, route.target]
		if not String(route.secondaryLabel).is_empty():
			route_text += " · %s %d/%d" % [route.secondaryLabel, route.secondaryCurrent, route.secondaryTarget]
		if not String(route.get("tertiaryLabel", "")).is_empty():
			route_text += " · %s %d/%d" % [route.tertiaryLabel, route.tertiaryCurrent, route.tertiaryTarget]
		route_panel.add_child(wrap_label(route_text, 15, INK))
		var route_progress := ProgressBar.new()
		route_progress.max_value = int(route.target)
		route_progress.value = int(route.current)
		route_progress.custom_minimum_size.y = 24
		route_panel.add_child(route_progress)
		var route_reward: Dictionary = sim.route_achievement_status()
		var claim_available: bool = bool(route_reward.get("complete", false)) and not bool(route_reward.get("claimed", false))
		var route_status_text := "下一步已根据当前最紧迫目标确定。"
		if bool(route_reward.get("claimed", false)):
			route_status_text = "路线奖励已领取：" + String(route_reward.name)
		elif claim_available:
			route_status_text = "路线已完成，可在下方直接领取专属奖励。"
		route_panel.add_child(text_label(route_status_text, 14, GREEN if route.complete else MUTED))
		var route_actions := HBoxContainer.new()
		route_actions.add_theme_constant_override("separation", 10)
		route_panel.add_child(route_actions)
		if claim_available:
			route_actions.add_child(make_button("领取路线奖励 " + sim.money(route_reward.reward), "claim_achievement", String(route_reward.id), true))
		var route_action: Dictionary = sim.route_challenge_action()
		route_actions.add_child(make_button(String(route_action.label), "goto", String(route_action.target), not claim_available))
		route_actions.add_child(make_button("查看挑战与成就", "goto", "report"))
	var auto_summary: Dictionary = sim.auto_run_summary()
	if int(auto_summary.months) > 0:
		var auto_status := "连续推进中" if bool(sim.state.settings.get("auto_advance", false)) else "已暂停 · 重新开启将重新统计"
		var auto_panel := add_panel("连续自动推进 · %d 个月" % auto_summary.months, auto_status)
		add_metrics(auto_panel, [["现金变化", sim.money(auto_summary.cashDelta)], ["新增营收", sim.money(auto_summary.revenue)], ["完成订单", "%d 笔" % auto_summary.orders], ["月均现金变化", sim.money(auto_summary.averageCash)]])
	var last_automation: Dictionary = sim.state.get("last_automation", {})
	if not last_automation.is_empty():
		var automation_panel := add_panel("最近自动备货交付 · " + String(last_automation.date), "安全垫：扣款后仍需覆盖本月固定支出 · 跳过 %d 笔" % last_automation.skipped)
		add_metrics(automation_panel, [["交付订单", "%d 笔" % last_automation.delivered], ["生产备货", "%d 次" % last_automation.productionRuns], ["代理采购", "%d 次" % last_automation.restocks], ["策略支出", sim.money(last_automation.spent)]])
		var efficiency: Dictionary = sim.automation_efficiency()
		automation_panel.add_child(wrap_label("自动化效率 · %s %d/100 · 交付 %d · 现金 %d · 维护 %d" % [efficiency.grade, efficiency.score, efficiency.delivery, efficiency.cash, efficiency.maintenance], 15, GREEN if efficiency.score >= 70 else INK))
		var comparison: Dictionary = sim.automation_efficiency_comparison()
		var comparison_text := "上月无有效记录，连续运行后显示环比" if not comparison.available else "上月 %d 分 · %s %+d 分" % [comparison.previousScore, comparison.direction, comparison.delta]
		automation_panel.add_child(text_label("效率环比 · " + comparison_text, 14, GREEN if int(comparison.delta) >= 0 else RED))
		automation_panel.add_child(make_button("再次执行备货交付", "auto_fulfill", "", true))
	var last_maintenance: Dictionary = sim.state.get("last_maintenance", {})
	if not last_maintenance.is_empty():
		var maintenance_panel := add_panel("最近自动维护 · " + String(last_maintenance.date), "品控预算跳过 %d 款 · 待召回产品仍需手动召回" % last_maintenance.skippedAudits)
		add_metrics(maintenance_panel, [["品控审核", "%d 款" % last_maintenance.audits], ["客户续约", "%d 笔" % last_maintenance.renewals], ["维护支出", sim.money(last_maintenance.spent)], ["续约订单上限", "3 笔"]])
		maintenance_panel.add_child(make_button("再次执行自动维护", "maintenance", "", true))
	var era: Dictionary = sim.era_info()
	var era_panel := add_panel("时代与年度 · " + era.name, era.desc)
	add_metrics(era_panel, [["时代需求", "×%.2f" % era.demand], ["年度目标", sim.goal_progress_text()], ["事件需求", "×%.2f" % sim.state.market_modifier.factor], ["事件剩余", "%d 月" % sim.state.market_modifier.months]])
	era_panel.add_child(wrap_label("公司品牌 %d/100 · 自研订单需求 ×%.2f。发布、更新、广告与准时交付可积累品牌。" % [sim.state.brand, sim.brand_factor()], 16, INK))
	if not sim.state.pending_event.is_empty():
		var event_kind := "商业事件" if sim.state.pending_event.get("kind", "era") == "business" else "时代事件"
		era_panel.add_child(make_button("处理" + event_kind + "：" + sim.state.pending_event.title, "open_event", "", true))
	else:
		era_panel.add_child(wrap_label("下次商业事件：%d 个月后 · 已处理 %d 起 · 风险关注：%s" % [sim.business_event_countdown(), sim.state.business_event_history.size(), sim.next_business_event_hint()], 14, MUTED))
		era_panel.add_child(make_button("查看年度目标与总结", "goto", "report"))
	var log_panel := add_panel("最近经营动态", "关键结果会写入公司编年史。")
	for entry in sim.state.logs.slice(0, 5):
		log_panel.add_child(wrap_label("%s · %s" % [entry.date, entry.text], 14, INK))

func render_projects() -> void:
	if not sim.state.project.is_empty():
		var current := add_panel("执行中的合同")
		current.add_child(text_label(sim.state.project.name, 22))
		current.add_child(text_label("剩余 %d 个月 · 到期回款 %s" % [sim.state.project.months_left, sim.money(sim.state.project.reward)], 17, GREEN))
		current.add_child(wrap_label("项目无需反复点击，推进月份即可自动完成。期间可以研发、备货和招聘。"))
	var definitions: Dictionary = sim.project_defs()
	for id in definitions:
		var definition: Dictionary = definitions[id]
		var panel := add_panel(definition.name, definition.desc)
		add_metrics(panel, [["启动投入", sim.money(definition.cost)], ["交付周期", "%d 个月" % definition.months], ["合同回款", sim.money(definition.reward)], ["能力成长", "+%d" % definition.ability]])
		panel.add_child(make_button("承接项目", "project", id, true))

func render_research() -> void:
	var current_specialty: Dictionary = sim.specialty_defs()[sim.state.specialty]
	var specialty_status := "本年度可调整" if int(sim.state.year) > int(sim.state.specialty_year) else "本年度已确定"
	var innovation := add_panel("研发专长与技术专利", "每个自然年可调整一次专长 · " + specialty_status)
	innovation.add_child(wrap_label("当前：%s · %s" % [current_specialty.name, current_specialty.desc], 17, INK))
	var patent_names := {"software": "软件专利", "hardware": "硬件专利", "game": "游戏专利"}
	var patent_rows: Array = []
	for product_type in ["software", "hardware", "game"]:
		patent_rows.append([patent_names[product_type], "Lv.%d · 品质 +%d · 需求 ×%.2f" % [sim.patent_level(product_type), sim.patent_quality_bonus(product_type), sim.patent_demand_factor(product_type)]])
	add_metrics(innovation, patent_rows)
	var specialty_actions := HBoxContainer.new()
	specialty_actions.add_theme_constant_override("separation", 8)
	innovation.add_child(specialty_actions)
	for specialty_id in ["balanced", "quality", "agile", "market"]:
		var definition: Dictionary = sim.specialty_defs()[specialty_id]
		specialty_actions.add_child(make_button(definition.name, "specialty", specialty_id, specialty_id == sim.state.specialty))
	if not sim.state.research.is_empty():
		var current := add_panel("当前研发", "团队能力与士气会影响每月研发进度。")
		current.add_child(text_label(sim.state.research.name, 22))
		var progress := ProgressBar.new()
		progress.value = sim.state.research.progress
		current.add_child(progress)
		var release_ready := int(sim.state.research.progress) >= 100
		current.add_child(make_button("命名并发布产品", "release", "", true, release_ready, "研发进度 100%% 后才能发布（当前 %d%%）。" % sim.state.research.progress))
	else:
		var definitions: Dictionary = sim.research_defs()
		for id in definitions:
			var definition: Dictionary = definitions[id]
			var panel := add_panel(definition.name, definition.desc)
			var product_art := ProductVisuals.make_art(id, 112)
			panel.add_child(product_art)
			panel.move_child(product_art, 1)
			add_metrics(panel, [["研发投入", sim.money(definition.cost)], ["参考周期", "%d 个月" % definition.months], ["零售价", sim.money(definition.price)], ["单位成本", sim.money(definition.unit_cost)]])
			panel.add_child(make_button("开始研发", "research", id, true))
	if not sim.state.products.is_empty():
		var products := add_panel("产品档案与生命周期", "品牌 %d/100 · 自研需求 ×%.2f；首发 4 个月需求 ×1.25，后续进入成熟与衰退期。" % [sim.state.brand, sim.brand_factor()])
		for product in sim.state.products:
			var life: Dictionary = sim.lifecycle_info(product)
			var pricing: Dictionary = sim.pricing_info(product)
			var quality: Dictionary = sim.quality_control_info(product)
			var product_row := HBoxContainer.new()
			product_row.add_theme_constant_override("separation", 18)
			product_row.add_child(ProductVisuals.make_art(String(product.type), 144))
			var product_summary := VBoxContainer.new()
			product_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			product_summary.add_theme_constant_override("separation", 10)
			product_row.add_child(product_summary)
			products.add_child(product_row)
			product_summary.add_child(wrap_label("%s · 第 %d 代 · %s · 专利 Lv.%d · 综合需求 ×%.2f" % [product.name, product.generation, life.phase, sim.patent_level(String(product.type)), float(life.factor) * sim.brand_factor() * sim.patent_demand_factor(String(product.type)) * float(pricing.combined_factor) * float(quality.recall_demand_factor)], 18, INK))
			product_summary.add_child(text_label("品质 %d · 品控风险 %.1f%% · 库存 %d · 累计售出 %d · 更新冷却 %d 月" % [product.quality, float(quality.risk) * 100.0, product.inventory, product.sold, product.update_cooldown], 15, RED if product.recall_required else MUTED))
			if bool(product.recall_required):
				products.add_child(wrap_label("售后召回待处理：每月声望 -2、品牌 -2，订单需求 ×0.65。", 16, RED))
			var promo_status := "可启动渠道促销"
			var promo_button := "渠道促销 · ¥6,000"
			if int(product.promo_months) > 0:
				promo_status = "促销剩余 %d 月" % product.promo_months
				promo_button = "促销进行中"
			elif int(product.promo_cooldown) > 0:
				promo_status = "促销冷却 %d 月" % product.promo_cooldown
				promo_button = "促销冷却 · %d 月" % product.promo_cooldown
			products.add_child(text_label("定价 %s · 价格需求 ×%.2f · 当前成交 %s · %s" % [sim.money(product.price), pricing.price_factor, sim.money(pricing.effective_price), promo_status], 15, GREEN if pricing.promotion_active else MUTED))
			var actions := HFlowContainer.new()
			actions.add_theme_constant_override("h_separation", 6)
			actions.add_theme_constant_override("v_separation", 6)
			products.add_child(actions)
			var quote: Dictionary = sim.production_quote(product)
			var production_reason := sim.production_block_reason(product)
			actions.add_child(make_button("安排生产 · %s" % sim.money(quote.cost), "produce", product.id, true, production_reason.is_empty(), production_reason))
			actions.add_child(make_button("版本更新 · %s" % sim.money(12000 + product.generation * 6000), "update_product", product.id))
			actions.add_child(make_button("调整定价", "price", product.id))
			actions.add_child(make_button(promo_button, "promote", product.id))
			var audit_text := "品控审核 · ¥4,000" if int(product.audit_cooldown) == 0 else "品控冷却 · %d 月" % product.audit_cooldown
			actions.add_child(make_button(audit_text, "audit", product.id))
			if bool(product.recall_required):
				actions.add_child(make_button("售后召回 · %s" % sim.money(quality.recall_cost), "recall", product.id, true))
			actions.add_child(make_button("主动退市", "retire_product", product.id))
	if not sim.state.retired_products.is_empty():
		var retired := add_panel("退役产品档案", "保留历史销量与收入，不再生成新订单。")
		for product in sim.state.retired_products:
			retired.add_child(text_label("%s · 第 %d 代 · 累计销量 %d · 累计收入 %s" % [product.name, product.generation, product.sold, sim.money(product.revenue)], 15, MUTED))

func render_market() -> void:
	var supply_panel := add_panel("供应链行情与锁价", "供应指数影响自研生产成本；锁价服务费 ¥3,000，持续 6 个月、总冷却 10 个月。")
	if not sim.state.supply_contract.is_empty() and int(sim.state.supply_contract.get("months", 0)) > 0:
		var contract_type := String(sim.state.supply_contract.type)
		supply_panel.add_child(wrap_label("锁价中：%s · 系数 ×%.2f · 剩余 %d 月" % [sim.supply_defs()[contract_type].name, sim.state.supply_contract.factor, sim.state.supply_contract.months], 17, GREEN))
	elif not sim.state.supply_contract.is_empty() and int(sim.state.supply_contract.get("cooldown", 0)) > 0:
		supply_panel.add_child(text_label("供应合同已结束 · 冷却剩余 %d 月" % sim.state.supply_contract.cooldown, 16, MUTED))
	else:
		supply_panel.add_child(text_label("当前没有供应锁价合同，可按行情选择类别。", 16, MUTED))
	var supply_reason := ""
	if not sim.state.supply_contract.is_empty() and int(sim.state.supply_contract.get("months", 0)) > 0:
		supply_reason = "已有供应锁价合同，剩余 %d 个月。" % sim.state.supply_contract.months
	elif not sim.state.supply_contract.is_empty() and int(sim.state.supply_contract.get("cooldown", 0)) > 0:
		supply_reason = "供应合同冷却中，剩余 %d 个月。" % sim.state.supply_contract.cooldown
	elif sim.state.cash < 3000:
		supply_reason = "锁价服务费不足，需要 ¥3,000。"
	for product_type in ["software", "hardware", "game"]:
		var current_factor := sim.supply_factor(product_type)
		var next_factor := sim.supply_factor(product_type, 1)
		var trend := "上涨" if next_factor > current_factor else "回落" if next_factor < current_factor else "持平"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		supply_panel.add_child(row)
		var label := text_label("%s · 本月 ×%.2f · 下月 ×%.2f · %s" % [sim.supply_defs()[product_type].name, current_factor, next_factor, trend], 16, RED if next_factor > current_factor else GREEN)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		row.add_child(make_button("锁价 6 月 · ¥3,000", "supply_contract", product_type, sim.state.supply_contract.get("type", "") == product_type and int(sim.state.supply_contract.get("months", 0)) > 0, supply_reason.is_empty(), supply_reason))
	var competition := add_panel("NPC 竞争态势", "对手每月积累资产与技术，每 6 个月发布新品；新品会压低公司订单需求。")
	if sim.state.npc_pressure.months > 0:
		competition.add_child(wrap_label("%s 正在施压：需求 ×%.2f，剩余 %d 个月。" % [sim.state.npc_pressure.source, sim.state.npc_pressure.factor, sim.state.npc_pressure.months], 17, RED))
	else:
		competition.add_child(text_label("当前没有持续竞争压力，可以观察对手资产与技术变化。", 15, MUTED))
	for rival in sim.state.rivals:
		competition.add_child(wrap_label("%s · %s · 技术 %d · 份额 %.1f%% · 资产 %s · 月收入 %s" % [rival.name, rival.focus, rival.tech, rival.share, sim.money(rival.asset), sim.money(rival.monthly_revenue)], 16, INK))
		competition.add_child(make_button("定向应对 %s · ¥8,000 · 冷却 %d 月" % [rival.name, rival.cooldown], "counter_rival", rival.id))
	var agency := add_panel("产品代理", "代理提供稳定早期订单，但需要先付签约费与采购款。")
	var agency_row := HBoxContainer.new()
	agency_row.add_theme_constant_override("separation", 20)
	agency_row.add_child(ProductVisuals.make_art("agency", 160))
	var agency_content := VBoxContainer.new()
	agency_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	agency_content.add_theme_constant_override("separation", 12)
	agency_row.add_child(agency_content)
	agency.add_child(agency_row)
	if not sim.state.agency.signed:
		agency_content.add_child(text_label("《学习微机》 · 签约费 %s · 建议零售价 %s" % [sim.money(sim.AGENCY_FEE), sim.money(sim.AGENCY_PRICE)], 17))
		agency_content.add_child(make_button("签订代理合同", "sign_agency", "", true))
	else:
		agency_content.add_child(text_label("《学习微机》 · 库存 %d · 累计售出 %d · 代理收入 %s" % [sim.state.agency.inventory, sim.state.agency.sold, sim.money(sim.state.agency.revenue)], 17))
		agency_content.add_child(make_button("采购 30 件 · %s" % sim.money(int(round(float(sim.AGENCY_COST * 30) * sim.effective_supply_factor("hardware")))), "restock", "", true))
	agency_content.add_child(make_button("投放广告 · %s" % sim.money(8000), "advertise"))
	var orders := add_panel("客户订单", "每笔订单可尝试一次溢价谈判；自研订单也可改为三倍数量、九折货款的批量合同。")
	var count := 0
	for order in sim.state.orders:
		if order.status != "open":
			continue
		count += 1
		var terms := "即时回款" if int(order.get("due_months", 0)) == 0 else "账期 %d 月" % int(order.due_months)
		var deal_status := "可谈判"
		if bool(order.get("renewal", false)):
			deal_status = "续约订单"
		elif bool(order.get("bulk", false)):
			deal_status = "批量合同"
		elif order.get("negotiated", "") == "premium":
			deal_status = "溢价达成"
		elif order.get("negotiated", "") == "rejected":
			deal_status = "议价未接受"
		orders.add_child(wrap_label("%s · %s × %d · 货款 %s · 信用 %d · %s · 剩余 %d 月 · %s" % [order.customer, order.product_name, order.qty, sim.money(order.total), int(order.get("reliability", 100)), terms, order.months_left, deal_status], 16, INK))
		var order_actions := HFlowContainer.new()
		order_actions.add_theme_constant_override("h_separation", 8)
		order_actions.add_theme_constant_override("v_separation", 6)
		orders.add_child(order_actions)
		var delivery_reason := sim.delivery_block_reason(order)
		order_actions.add_child(make_button("交付订单", "deliver", order.id, true, delivery_reason.is_empty(), delivery_reason))
		if not bool(order.get("negotiation_used", false)):
			var negotiation: Dictionary = sim.negotiation_info(order)
			order_actions.add_child(make_button("溢价谈判 · 成功率 %d%%" % int(round(float(negotiation.chance) * 100.0)), "negotiate", order.id))
			if order.source == "own" and int(order.qty) >= 5:
				order_actions.add_child(make_button("批量合同 ×3 · 九折", "bulk", order.id))
	if count == 0:
		orders.add_child(text_label("当前没有待交付订单。发布产品、签约代理或推进月份可获得订单。", 15, MUTED))
	var relationships := add_panel("客户关系与续约", "交付 +4 信任，批量交付额外 +2，逾期 -10；信任 55 解锁续约，冷却 6 个月。")
	var relation_count := 0
	for customer_name in sim.state.customer_relations:
		var relation: Dictionary = sim.state.customer_relations[customer_name]
		if int(relation.completed) == 0 and int(relation.overdue) == 0:
			continue
		relation_count += 1
		relationships.add_child(wrap_label("%s · 信任 %d/100 · 已交付 %d · 逾期 %d · 已续约 %d · 冷却 %d 月" % [customer_name, relation.trust, relation.completed, relation.overdue, relation.renewals, relation.renewal_cooldown], 16, INK))
		var latest: Dictionary = sim.latest_delivered_order(String(customer_name))
		if not latest.is_empty():
			var button_text := "签订续约订单"
			if int(relation.trust) < 55:
				button_text = "信任 55 解锁续约"
			elif int(relation.renewal_cooldown) > 0:
				button_text = "续约冷却 · %d 月" % relation.renewal_cooldown
			relationships.add_child(make_button(button_text, "renew", String(customer_name), int(relation.trust) >= 55 and int(relation.renewal_cooldown) == 0))
	if relation_count == 0:
		relationships.add_child(text_label("完成客户订单后，会在这里记录信任与续约状态。", 15, MUTED))

func base_budget_change_available(role: String, amount: int) -> bool:
	var current := int(sim.state.department_budgets.get(role, 0))
	var base_cost := sim.monthly_cost() - sim.department_budget_total()
	var next_total := sim.department_budget_total() - current + amount
	return base_cost + next_total <= int(sim.state.cash)

func render_talent() -> void:
	var team := add_panel("团队概况", "人才既提高研发效率，也会增加每月固定工资。")
	add_metrics(team, [["在岗员工", "%d/%d 人" % [sim.state.staff, sim.office_capacity()]], ["团队能力", str(sim.state.ability)], ["团队士气", str(sim.state.morale)], ["每月工资", sim.money(sim.payroll())]])
	var effects: Dictionary = sim.department_effects()
	var departments := add_panel("部门分工与调岗", "先调出到待分配，再调入新部门；调岗不改变员工总数与工资。")
	departments.add_child(text_label("待分配员工：%d 人" % sim.state.departments.unassigned, 17, AMBER))
	var role_details := {
		"engineering": "额外研发进度 +%d" % effects.research_bonus,
		"production": "备货成本 ×%.2f" % effects.production_cost_factor,
		"sales": "订单需求 ×%.2f · 谈判成功率 +%d%%" % [effects.sales_factor, int(round(float(effects.negotiation_bonus) * 100.0))]
	}
	for role in ["engineering", "production", "sales"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		departments.add_child(row)
		var label := text_label("%s · %d 人 · %s" % [sim.department_name(role), sim.state.departments[role], role_details[role]], 16, INK)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var can_remove := int(sim.state.departments[role]) > 0
		var can_assign := int(sim.state.departments.unassigned) > 0
		row.add_child(make_button("调出", "department", role + ":-1", false, can_remove, "该部门没有可调出的员工。"))
		row.add_child(make_button("调入", "department", role + ":1", true, can_assign, "没有待分配员工，请先从其他部门调出。"))
	var budgets := add_panel("月度部门预算", "每档 ¥3,000，最高 ¥12,000；随月结扣除，并计入自动化现金安全垫。")
	var budget_presets: Dictionary = sim.department_budget_presets()
	var current_budget_id := String(sim.state.get("department_budget_preset", "custom"))
	var current_budget_name := String(budget_presets[current_budget_id].name) if budget_presets.has(current_budget_id) else "自定义"
	add_metrics(budgets, [["预算合计", sim.money(sim.department_budget_total())], ["固定支出", sim.money(sim.monthly_cost())], ["可用现金", sim.money(sim.state.cash)], ["当前方案", current_budget_name]])
	var preset_actions := HBoxContainer.new()
	preset_actions.add_theme_constant_override("separation", 8)
	budgets.add_child(preset_actions)
	for preset_id in ["steady", "research", "production", "market"]:
		var preset: Dictionary = budget_presets[preset_id]
		var preset_total := 0
		for amount in preset.budgets.values():
			preset_total += int(amount)
		var base_cost := sim.monthly_cost() - sim.department_budget_total()
		var affordable := base_cost + preset_total <= int(sim.state.cash)
		var button := make_button(String(preset.name), "department_budget_preset", preset_id, current_budget_id == preset_id, affordable, "现金不足以覆盖该预设与固定支出。")
		button.tooltip_text = String(preset.desc) + " · 合计 " + sim.money(preset_total) if affordable else "现金不足以覆盖该预设与固定支出。"
		preset_actions.add_child(button)
	var budget_names := {"engineering": "研发", "production": "生产", "sales": "销售", "maintenance": "维护"}
	for role in ["engineering", "production", "sales", "maintenance"]:
		var level := sim.department_budget_level(role)
		var effect_text := ""
		match role:
			"engineering": effect_text = "额外研发进度 +%d" % (level * 2)
			"production": effect_text = "额外降本 %d%%" % (level * 2)
			"sales": effect_text = "订单需求 +%d%%" % (level * 3)
			"maintenance": effect_text = "品控风险 ×%.2f" % float(effects.maintenance_risk_factor)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		budgets.add_child(row)
		var amount := int(sim.state.department_budgets[role])
		var label := text_label("%s预算 · %s／月 · %s" % [budget_names[role], sim.money(amount), effect_text], 15, INK)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var next_amount := sim.next_department_budget(role)
		row.add_child(make_button("调整为 " + sim.money(next_amount), "department_budget", role + ":" + str(next_amount), false, base_budget_change_available(role, next_amount), "预算总额与固定支出不能超过当前现金。"))
	var performance: Dictionary = sim.latest_budget_performance()
	if performance.is_empty():
		budgets.add_child(text_label("预算绩效复盘 · 首次月结后生成", 14, MUTED))
	else:
		budgets.add_child(wrap_label("预算绩效复盘 · %s · 投入 %s" % [performance.date, sim.money(performance.spend)], 15, INK))
		add_metrics(budgets, [["研发进度", "+%d（预算增益 +%d）" % [performance.researchGain, performance.budgetResearchGain]], ["生产／节省", "%d 件／%s" % [performance.productionUnits, sim.money(performance.productionSavings)]], ["同期订单收入", sim.money(performance.orderRevenue)], ["品控审核", "%d 次" % performance.audits]])
		budgets.add_child(text_label("同期质量事故 %d 起 · 品控风险系数 ×%.2f；订单收入为同期结果，不全部归因于销售预算。" % [performance.qualityIncidents, float(performance.maintenanceRiskFactor)], 13, MUTED))
		var comparison: Dictionary = sim.budget_performance_comparison()
		var comparison_text := "首次记录，下次月结显示环比"
		if comparison.available:
			var deltas: Dictionary = comparison.deltas
			var spend_delta := ("+" if int(deltas.spend) > 0 else "") + sim.money(deltas.spend)
			var savings_delta := ("+" if int(deltas.productionSavings) > 0 else "") + sim.money(deltas.productionSavings)
			var revenue_delta := ("+" if int(deltas.orderRevenue) > 0 else "") + sim.money(deltas.orderRevenue)
			comparison_text = "投入 %s · 研发 %+d · 生产 %+d 件 · 节省 %s · 收入 %s · 审核 %+d · 事故 %+d" % [spend_delta, deltas.researchGain, deltas.productionUnits, savings_delta, revenue_delta, deltas.audits, deltas.qualityIncidents]
		budgets.add_child(wrap_label("预算环比 · " + comparison_text, 13, MUTED))
		var spend_points: Array[float] = []
		var revenue_points: Array[float] = []
		var performance_labels: Array[String] = []
		for entry in sim.state.budget_performance_history:
			spend_points.append(float(entry.spend))
			revenue_points.append(float(entry.orderRevenue))
			performance_labels.append(String(entry.date))
		var spend_chart := TrendChart.new()
		spend_chart.name = "BudgetSpendTrendChart"
		spend_chart.title = "近 12 个月预算投入"
		spend_chart.money_format = true
		spend_chart.custom_minimum_size.y = 180
		spend_chart.points = spend_points
		spend_chart.labels = performance_labels
		budgets.add_child(spend_chart)
		var revenue_chart := TrendChart.new()
		revenue_chart.name = "BudgetRevenueTrendChart"
		revenue_chart.title = "近 12 个月同期订单收入"
		revenue_chart.money_format = true
		revenue_chart.line_color = Color("#3867d6")
		revenue_chart.custom_minimum_size.y = 180
		revenue_chart.points = revenue_points
		revenue_chart.labels = performance_labels
		budgets.add_child(revenue_chart)
		var has_preset_stats := false
		for row in sim.budget_preset_performance():
			if int(row.months) <= 0:
				continue
			has_preset_stats = true
			budgets.add_child(wrap_label("预设汇总 · %s · %d 月 · 投入 %s · 月均研发 %d · 月均节省 %s · 月均收入 %s" % [row.name, row.months, sim.money(row.spend), row.averageResearch, sim.money(row.averageSavings), sim.money(row.averageRevenue)], 13, INK))
		if not has_preset_stats:
			budgets.add_child(text_label("预设汇总 · 最近记录均为自定义预算", 13, MUTED))
	budgets.add_child(make_button("导出绩效 JSON", "export_budget_performance"))
	var hiring := add_panel("招聘与培养")
	hiring.add_child(wrap_label("研发招聘能力 +1，销售招聘知名度 +1；所有招聘士气 -2 并增加工资。培训：能力 +4、士气 +5。", 16))
	hiring.add_child(make_button("招聘研发工程师", "hire", "", true))
	hiring.add_child(make_button("招聘生产专员", "hire_role", "production"))
	hiring.add_child(make_button("招聘销售专员", "hire_role", "sales"))
	hiring.add_child(make_button("组织团队培训", "train"))
	hiring.add_child(make_button("升级办公室以增加容量", "goto", "estate"))

func render_estate() -> void:
	var office: Dictionary = sim.office_info()
	var office_panel := add_panel("办公室与团队容量", office.desc)
	add_metrics(office_panel, [["当前办公室", office.name], ["员工容量", "%d/%d 人" % [sim.state.staff, sim.office_capacity()]], ["每月租金", sim.money(sim.office_rent())], ["每月固定支出", sim.money(sim.monthly_cost())]])
	var next_index: int = sim.office_index() + 1
	if next_index < sim.Gameplay.offices().size():
		var next_office: Dictionary = sim.Gameplay.offices()[next_index]
		office_panel.add_child(wrap_label("下一档：%s · 容量 %d 人 · 月租 %s · 升级投入 %s" % [next_office.name, next_office.capacity, sim.money(next_office.rent), sim.money(next_office.upgrade_cost)], 16, INK))
		office_panel.add_child(make_button("升级办公室", "upgrade_office", "", true))
	else:
		office_panel.add_child(text_label("当前已是最高级企业总部。", 16, GREEN))
	var available := add_panel("可投资地产", "购买后每月收租；状况低于 50 时租金仅为 75%，每年估值增长 2%。")
	for id in sim.Gameplay.property_defs():
		var definition: Dictionary = sim.Gameplay.property_defs()[id]
		available.add_child(wrap_label("%s · %s · 购置价 %s · 月租 %s" % [definition.name, definition.desc, sim.money(definition.price), sim.money(definition.rent)], 16, INK))
		available.add_child(make_button("购买：" + definition.name, "buy_property", id, true))
	var owned := add_panel("持有地产", "维护可改善房屋状况；出售按当前估值 95% 回款。")
	if sim.state.properties.is_empty():
		owned.add_child(text_label("尚未持有地产，可先购买中关村商铺建立租金收入。", 15, MUTED))
	for property in sim.state.properties:
		owned.add_child(wrap_label("%s · 状况 %d · 月租基准 %s · 当前估值 %s · 持有 %d 月" % [property.name, property.condition, sim.money(property.base_rent), sim.money(property.value), property.months], 17, INK))
		var actions := HBoxContainer.new()
		owned.add_child(actions)
		actions.add_child(make_button("维护地产", "maintain_property", property.id, true))
		actions.add_child(make_button("出售地产", "sell_property", property.id))

func render_finance() -> void:
	var overview := add_panel("现金安全与银行授信", "授信 = 基础额度 + 声望贡献 + 地产估值的 50%；月供计入每月现金支出。")
	add_metrics(overview, [["当前现金", sim.money(sim.state.cash)], ["每月支出", sim.money(sim.monthly_cost())], ["现金跑道", "%d 个月" % sim.cash_runway()], ["授信额度", sim.money(sim.credit_limit())], ["未回应收", sim.money(sim.pending_receivables())], ["累计坏账", sim.money(sim.state.bad_debt)]])
	var risk := add_panel("经营风险提示")
	if sim.state.distress_months > 0:
		risk.add_child(wrap_label("现金连续为负：%d/3 个月。请交付订单、出售地产或提前安排融资。" % sim.state.distress_months, 17, RED))
	elif not sim.state.loan.is_empty() and sim.state.loan.arrears > 0:
		risk.add_child(wrap_label("贷款累计逾期 %s，将在下个月与当期月供一起扣除。" % sim.money(sim.state.loan.arrears), 17, RED))
	else:
		risk.add_child(text_label("当前没有现金危机或贷款逾期，可继续按经营计划扩张。", 16, GREEN))
	var receivables := add_panel("应收账款", "到期按客户信用自动回款；折价回款可立即获得货款的 90%。")
	var pending_count := 0
	for receivable in sim.state.receivables:
		if receivable.status != "pending":
			continue
		pending_count += 1
		receivables.add_child(wrap_label("%s · 应收 %s · 信用 %d · 剩余账期 %d 月 · 已逾期 %d 次" % [receivable.customer, sim.money(receivable.amount), receivable.reliability, max(0, receivable.due_months), receivable.overdue_months], 16, RED if receivable.overdue_months > 0 else INK))
		receivables.add_child(make_button("折价 90%% 回款 · %s" % sim.money(int(round(receivable.amount * 0.9))), "collect_receivable", receivable.id, true))
		if bool(receivable.get("collection_attempted", false)):
			var strategy_id := String(receivable.get("collection_strategy", "standard"))
			var strategy_name := "温和催收" if strategy_id == "gentle" else "法务催收" if strategy_id == "legal" else "标准催收"
			receivables.add_child(text_label("已催收 · 账期与回款信用已修正 · %s · 客户信任 %+d" % [strategy_name, int(receivable.get("collectionTrustDelta", 0))], 14, GREEN))
		else:
			var recommendation: Dictionary = sim.receivable_dun_recommendation(String(receivable.id))
			if bool(recommendation.get("available", false)):
				receivables.add_child(wrap_label("催收推荐 · %s · %s · %s" % [recommendation.name, recommendation.get("costLabel", sim.money(recommendation.cost)), recommendation.reason], 14, GREEN if bool(recommendation.historyUsed) else INK))
				if String(recommendation.id) == "none":
					receivables.add_child(text_label("无需操作 · 保留原账期，仍可随时折价回款或手动选择催收。", 13, MUTED))
				elif String(recommendation.id) == "discount":
					receivables.add_child(make_button("采用回款建议 · 折价 90% 立即到账", "collect_receivable", String(receivable.id), true))
				else:
					receivables.add_child(make_button("采用催收推荐 · " + String(recommendation.name), "dun_receivable", String(receivable.id) + ":" + String(recommendation.id), true, bool(recommendation.enabled), String(recommendation.disabledReason)))
			for option in sim.receivable_dun_options(String(receivable.id)):
				receivables.add_child(make_button("%s · %s · %s" % [option.name, sim.money(option.cost), option.desc], "dun_receivable", String(receivable.id) + ":" + String(option.id), true, bool(option.enabled), String(option.reason)))
	if pending_count == 0:
		receivables.add_child(text_label("当前没有未回应收账款。", 15, MUTED))
	for receivable in sim.state.receivables:
		if receivable.status == "bad_debt":
			var recovery: Dictionary = sim.bad_debt_recovery_info(String(receivable.id))
			receivables.add_child(wrap_label("坏账 · %s · 原应收 %s · 可追回 %s · 费用 %s" % [receivable.customer, sim.money(receivable.amount), sim.money(recovery.recovery), sim.money(recovery.cost)], 16, RED))
			receivables.add_child(make_button("追回 50%% 坏账 · 净变动 %s" % sim.money(recovery.net), "recover_bad_debt", String(receivable.id), true, int(sim.state.cash) >= 2000, "坏账追回费用 ¥2,000 不足。"))
		elif receivable.status == "recovered":
			receivables.add_child(wrap_label("坏账已追回 · %s · 回款 %s · 费用 %s" % [receivable.customer, sim.money(receivable.get("recoveredAmount", 0)), sim.money(receivable.get("recoveryCost", 0))], 15, GREEN))
	var dun_stats: Dictionary = sim.receivable_dun_analytics()
	if int(dun_stats.attempts) > 0:
		var dun_panel := add_panel("催收效果统计", "成功率只统计已回款或已形成坏账的已结算样本；待回应收不计入成功率。")
		add_metrics(dun_panel, [["催收次数", str(dun_stats.attempts)], ["已结算", str(dun_stats.resolved)], ["回款成功率", "%d%%" % int(dun_stats.successRate)], ["累计费用", sim.money(dun_stats.spent)]])
		for id in ["gentle", "standard", "legal"]:
			var row: Dictionary = dun_stats.byType[id]
			if int(row.uses) > 0:
				dun_panel.add_child(wrap_label("%s · 使用 %d · 已回款 %d · 待结算 %d · 坏账 %d · 成功率 %d%% · 费用 %s · 信任累计 %+d" % [row.name, row.uses, row.collected, row.pending, row.bad, row.successRate, sim.money(row.spent), row.trustDelta], 14, GREEN if int(row.resolved) > 0 and int(row.successRate) >= 60 else INK))
	if sim.state.loan.is_empty():
		var offers := add_panel("可申请贷款", "同一时间只能持有一笔贷款；提前结清按剩余应还总额计算。")
		for id in sim.loan_offers():
			var offer: Dictionary = sim.loan_offers()[id]
			offers.add_child(wrap_label("%s · 本金 %s · %s · 当前授信 %s" % [offer.name, sim.money(offer.principal), offer.desc, sim.money(sim.credit_limit())], 16, INK))
			offers.add_child(make_button("申请：" + offer.name, "borrow_loan", id, true))
	else:
		var loan_panel := add_panel("当前贷款 · " + sim.state.loan.name)
		add_metrics(loan_panel, [["借款本金", sim.money(sim.state.loan.principal)], ["剩余应还", sim.money(sim.state.loan.remaining)], ["合同剩余", "%d 月" % sim.state.loan.months_left], ["下期应还", sim.money(sim.loan_payment_due())]])
		loan_panel.add_child(wrap_label("累计逾期 %s；提前结清需要 %s。" % [sim.money(sim.state.loan.arrears), sim.money(sim.state.loan.remaining)], 16, RED if sim.state.loan.arrears > 0 else MUTED))
		loan_panel.add_child(make_button("提前结清全部贷款", "repay_loan", "", true))

func render_report() -> void:
	var report := add_panel("经营报表", "%s · %s · %s · 已经营 %d 个月" % [sim.state.company, sim.difficulty_info().name, sim.strategy_info().name, sim.state.months])
	add_metrics(report, [["累计收入", sim.money(sim.state.total_revenue)], ["交付项目", "%d 个" % sim.state.total_projects], ["市场份额", "%.1f%%" % sim.state.share], ["本月净现金流", sim.money(sim.state.last_net)]])
	var actions := HBoxContainer.new()
	report.add_child(actions)
	actions.add_child(make_button("保存游戏", "save", "", true))
	actions.add_child(make_button("读取存档", "load"))
	actions.add_child(make_button("开始新游戏", "new"))
	if not sim.state.game_over and sim.state.months >= 12:
		actions.add_child(make_button("生涯收官", "retire"))
	var quarterly_stats: Dictionary = sim.quarterly_statistics()
	var quarterly_panel := add_panel("季度战绩趋势", "最近 12 个季度 · 按时间正序 · 完成状态 100 表示达成")
	add_metrics(quarterly_panel, [["完成率", "%d%%" % quarterly_stats.completionRate], ["当前连胜", str(quarterly_stats.currentStreak)], ["最佳连胜", str(quarterly_stats.bestStreak)], ["累计连胜奖金", sim.money(quarterly_stats.totalBonus)]])
	var quarter_trend: Array[Dictionary] = sim.quarterly_trend()
	if quarter_trend.is_empty():
		quarterly_panel.add_child(text_label("尚无季度结算，首个季度完成后生成趋势。", 14, MUTED))
	else:
		var completion_points: Array[float] = []
		var reward_points: Array[float] = []
		var quarter_labels: Array[String] = []
		for entry in quarter_trend:
			completion_points.append(float(entry.completion))
			reward_points.append(float(entry.reward))
			quarter_labels.append(String(entry.label))
		var completion_chart := TrendChart.new()
		completion_chart.name = "QuarterlyCompletionTrendChart"
		completion_chart.title = "季度完成状态（100＝达成）"
		completion_chart.custom_minimum_size.y = 180
		completion_chart.points = completion_points
		completion_chart.labels = quarter_labels
		quarterly_panel.add_child(completion_chart)
		var reward_chart := TrendChart.new()
		reward_chart.name = "QuarterlyRewardTrendChart"
		reward_chart.title = "季度总奖励（含连胜奖金）"
		reward_chart.money_format = true
		reward_chart.line_color = Color("#d69b3c")
		reward_chart.custom_minimum_size.y = 180
		reward_chart.points = reward_points
		reward_chart.labels = quarter_labels
		quarterly_panel.add_child(reward_chart)
		var recommendation_trend: Array[Dictionary] = sim.quarterly_recommendation_trend()
		if not recommendation_trend.is_empty():
			var adoption_points: Array[float] = []
			var adoption_labels: Array[String] = []
			for entry in recommendation_trend:
				adoption_points.append(float(entry.adoption))
				adoption_labels.append(String(entry.label))
			var adoption_chart := TrendChart.new()
			adoption_chart.name = "QuarterlyAdoptionTrendChart"
			adoption_chart.title = "推荐采纳状态（100＝采纳）"
			adoption_chart.line_color = Color("#9b51e0")
			adoption_chart.custom_minimum_size.y = 180
			adoption_chart.points = adoption_points
			adoption_chart.labels = adoption_labels
			quarterly_panel.add_child(adoption_chart)
		var competition_trend: Array[Dictionary] = sim.quarterly_competition_trend()
		if not competition_trend.is_empty():
			var difference_points: Array[float] = []
			var difference_labels: Array[String] = []
			for entry in competition_trend:
				difference_points.append(float(entry.difference))
				difference_labels.append(String(entry.label))
			var difference_chart := TrendChart.new()
			difference_chart.name = "QuarterlyCompetitionTrendChart"
			difference_chart.title = "季度比拼分差（玩家－最强对手）"
			difference_chart.line_color = Color("#a8463c")
			difference_chart.custom_minimum_size.y = 180
			difference_chart.points = difference_points
			difference_chart.labels = difference_labels
			quarterly_panel.add_child(difference_chart)
			for rival in sim.state.rivals:
				var rival_id := String(rival.id)
				var strength_trend: Array[Dictionary] = sim.quarterly_rival_strength_trend(rival_id)
				if strength_trend.is_empty():
					continue
				var strength_points: Array[float] = []
				var strength_labels: Array[String] = []
				for entry in strength_trend:
					strength_points.append(float(entry.adjustment))
					strength_labels.append(String(entry.label))
				var strength_chart := TrendChart.new()
				strength_chart.name = "QuarterlyRivalStrengthTrendChart_" + rival_id
				strength_chart.title = "%s · 季度后强度修正（下一季生效）" % rival.name
				strength_chart.line_color = Color("#5168a9")
				strength_chart.custom_minimum_size.y = 180
				strength_chart.points = strength_points
				strength_chart.labels = strength_labels
				quarterly_panel.add_child(strength_chart)
				var forecast: Dictionary = sim.quarterly_rival_forecast(rival_id)
				if bool(forecast.get("available", false)):
					quarterly_panel.add_child(text_label("下季预告 · %s · 当前 %+d · 预计 %+d · 预计胜率 %d%%" % [forecast.name, forecast.currentAdjustment, forecast.nextAdjustment, forecast.projectedWinRate], 13, INK))
	var counter_stats: Dictionary = sim.quarterly_counter_stats()
	if int(counter_stats.attempts) == 0:
		quarterly_panel.add_child(text_label("克制复盘 · 暂无克制记录", 13, MUTED))
	else:
		quarterly_panel.add_child(wrap_label("克制统计 · 执行 %d 次 · 成功 %d · 成功率 %d%% · 成本 %s · 奖励 %s · 净收益 %s" % [counter_stats.attempts, counter_stats.successes, counter_stats.successRate, sim.money(counter_stats.totalCost), sim.money(counter_stats.totalRewards), sim.money(counter_stats.netReward)], 13, INK))
		var counter_trend: Array[Dictionary] = sim.quarterly_counter_trend()
		var counter_points: Array[float] = []
		var counter_labels: Array[String] = []
		for entry in counter_trend:
			counter_points.append(float(entry.successRate))
			counter_labels.append(String(entry.label))
		var counter_chart := TrendChart.new()
		counter_chart.name = "QuarterlyCounterSuccessTrendChart"
		counter_chart.title = "克制累计成功率（最近 12 季）"
		counter_chart.line_color = Color("#28735a")
		counter_chart.custom_minimum_size.y = 180
		counter_chart.points = counter_points
		counter_chart.labels = counter_labels
		quarterly_panel.add_child(counter_chart)
		for review in sim.quarterly_counter_review():
			quarterly_panel.add_child(wrap_label("克制复盘 · 第 %d 季 · %s · %s · %s · %s · 成本 %s · 奖励 %s" % [review.quarter, review.rivalName, review.counterName, review.planName, review.title, sim.money(review.cost), sim.money(review.reward)], 13, GREEN if int(review.reward) > 0 else MUTED))
	var champion_trend: Array[Dictionary] = sim.season_champion_trend()
	if champion_trend.is_empty():
		quarterly_panel.add_child(text_label("决赛复盘 · 暂无赛季决赛记录", 13, MUTED))
	else:
		var champion_points: Array[float] = []
		var champion_labels: Array[String] = []
		for entry in champion_trend:
			champion_points.append(float(entry.winRate))
			champion_labels.append(String(entry.label))
		var champion_chart := TrendChart.new()
		champion_chart.name = "SeasonChampionTrendChart"
		champion_chart.title = "赛季累计夺冠率"
		champion_chart.line_color = Color("#d69b3c")
		champion_chart.custom_minimum_size.y = 180
		champion_chart.points = champion_points
		champion_chart.labels = champion_labels
		quarterly_panel.add_child(champion_chart)
		for review in sim.season_final_review():
			quarterly_panel.add_child(wrap_label("决赛复盘 · 第 %d 季 · %s · 玩家 %d · %s %d · 分差 %+d · 奖励 %s＋品牌 %d" % [review.quarter, review.title, review.playerScore, review.rivalName, review.rivalScore, review.difference, sim.money(review.reward), review.brandReward], 13, GREEN if int(review.reward) > 0 else MUTED))
	var investment: Dictionary = sim.season_preparation_analytics()
	if int(investment.attempts) == 0:
		quarterly_panel.add_child(text_label("备战投资 · 暂无投入记录", 13, MUTED))
	else:
		quarterly_panel.add_child(wrap_label("备战投资 · 执行 %d 次 · 成本 %s · 奖励 %s · 净收益 %s · 夺冠率 %d%% · ROI %+d%%" % [investment.attempts, sim.money(investment.totalCost), sim.money(investment.totalRewards), sim.money(investment.netReward), investment.successRate, investment.roi], 13, INK))
		for id in ["training", "marketing"]:
			var row: Dictionary = investment.byType[id]
			if int(row.uses) <= 0:
				continue
			quarterly_panel.add_child(text_label("%s · 使用 %d · 夺冠率 %d%% · 净收益 %s · ROI %+d%% · 品牌奖励 %d" % ["技术备战" if id == "training" else "品牌备战", row.uses, row.successRate, sim.money(row.netReward), row.roi, row.brandRewards], 12, MUTED))
	for route in sim.season_route_review():
		quarterly_panel.add_child(wrap_label("路线复盘 · 第 %d 季 · %s · %s · 净收益 %s · 品牌 %d" % [route.quarter, route.choiceName, route.preparationName, sim.money(route.netReward), route.brandReward], 13, GREEN if int(route.reward) > 0 else MUTED))
	var sponsor_stats: Dictionary = sim.season_sponsor_analytics()
	if int(sponsor_stats.contracts) == 0:
		quarterly_panel.add_child(text_label("赞助统计 · 暂无合约", 13, MUTED))
	else:
		quarterly_panel.add_child(wrap_label("赞助统计 · 合约 %d · 履约 %d · 履约率 %d%% · 签约款 %s · 尾款 %s · 备战节省 %s · 总收益 %s" % [sponsor_stats.contracts, sponsor_stats.fulfilled, sponsor_stats.fulfillmentRate, sim.money(sponsor_stats.upfront), sim.money(sponsor_stats.tail), sim.money(sponsor_stats.savings), sim.money(sponsor_stats.netValue)], 13, INK))
		for id in ["techfund", "media"]:
			var row: Dictionary = sponsor_stats.byType[id]
			if int(row.uses) > 0:
				quarterly_panel.add_child(text_label("%s · 合约 %d · 履约 %d · 收益 %s · 品牌加成 %d" % ["技术基金" if id == "techfund" else "媒体合约", row.uses, row.fulfilled, sim.money(int(row.upfront) + int(row.tail) + int(row.savings)), row.brandBonus], 12, MUTED))
	for id in ["techfund", "media"]:
		var loyalty: Dictionary = sim.season_sponsor_loyalty(id)
		if int(loyalty.contracts) > 0 or bool(loyalty.get("legacyPartner", false)):
			var loyalty_text := "赞助忠诚 · %s · 履约 %d · 续约 %d · 忠诚点 %d · %s" % ["技术基金" if id == "techfund" else "媒体合约", loyalty.fulfilled, loyalty.renewals, loyalty.points, loyalty.tierName]
			if bool(loyalty.get("legacyPartner", false)):
				loyalty_text += " · 历史履约 %d 次" % int(loyalty.legacyFulfilled)
			quarterly_panel.add_child(text_label(loyalty_text, 12, GREEN if int(loyalty.tier) >= 2 else MUTED))
	var sponsor_trend: Array[Dictionary] = sim.season_sponsor_trend()
	if not sponsor_trend.is_empty():
		var sponsor_points: Array[float] = []
		var sponsor_labels: Array[String] = []
		for entry in sponsor_trend:
			sponsor_points.append(float(entry.cumulativeValue))
			sponsor_labels.append(String(entry.label))
		var sponsor_chart := TrendChart.new()
		sponsor_chart.name = "SponsorRenewalTrendChart"
		sponsor_chart.title = "赞助累计收益（含续约）"
		sponsor_chart.line_color = Color("#9b51e0")
		sponsor_chart.custom_minimum_size.y = 180
		sponsor_chart.points = sponsor_points
		sponsor_chart.labels = sponsor_labels
		quarterly_panel.add_child(sponsor_chart)
	for sponsor in sim.season_sponsor_review():
		quarterly_panel.add_child(wrap_label("赞助复盘 · 第 %d 季 · %s · %s · 总收益 %s · 品牌加成 %d" % [sponsor.quarter, sponsor.name, "已履约" if sponsor.fulfilled else "未履约", sim.money(sponsor.totalValue), sponsor.brandBonus], 13, GREEN if sponsor.fulfilled else MUTED))
	var has_adoption_details := false
	for row in sim.quarterly_recommendation_type_stats():
		if int(row.adopted) <= 0:
			continue
		has_adoption_details = true
		quarterly_panel.add_child(wrap_label("推荐类型 · %s · 采纳 %d · 完成 %d · 采纳后完成率 %d%% · 校正 %+d" % [row.name, row.adopted, row.completed, row.completionRate, row.adjustment], 13, INK))
	if not has_adoption_details:
		quarterly_panel.add_child(text_label("推荐效果明细 · 暂无采纳记录", 13, MUTED))
	var trends := add_panel("经营趋势", "最近 36 个月 · 每个数据点代表一次月结")
	var chart_grid := GridContainer.new()
	chart_grid.columns = 1 if compact_layout else 2
	chart_grid.add_theme_constant_override("h_separation", 14)
	chart_grid.add_theme_constant_override("v_separation", 12)
	trends.add_child(chart_grid)
	var series := [
		{"title": "现金", "key": "cash", "color": Color("#28735a"), "money": true},
		{"title": "累计收入", "key": "revenue", "color": Color("#d69b3c"), "money": true},
		{"title": "完成订单", "key": "orders", "color": Color("#3867d6"), "money": false},
		{"title": "月净现金流", "key": "net", "color": Color("#9b51e0"), "money": true}
	]
	for entry in series:
		var values: Array[float] = []
		var labels: Array[String] = []
		for row in sim.state.metrics_history:
			values.append(float(row[entry.key]))
			labels.append(String(row.label))
		var chart = TrendChart.new()
		chart.title = entry.title
		chart.points = values
		chart.labels = labels
		chart.line_color = entry.color
		chart.money_format = entry.money
		chart.custom_minimum_size = Vector2(0 if compact_layout else 500, 190)
		chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chart_grid.add_child(chart)
	var annual_rows: Array[Dictionary] = sim.annual_metrics()
	var annual_panel := add_panel("年度对比", "按最近 36 个月现有历史汇总；窗口起始年度可能只包含部分月份")
	var visible_years: Array[Dictionary] = annual_rows.slice(maxi(0, annual_rows.size() - 3))
	if visible_years.is_empty():
		annual_panel.add_child(text_label("暂无年度数据。", 15, MUTED))
	else:
		var annual_grid := GridContainer.new()
		annual_grid.columns = visible_years.size() + 1
		annual_grid.add_theme_constant_override("h_separation", 18)
		annual_grid.add_theme_constant_override("v_separation", 10)
		annual_panel.add_child(annual_grid)
		annual_grid.add_child(text_label("指标", 15, MUTED))
		for row in visible_years:
			annual_grid.add_child(text_label("%d 年" % row.year, 16, INK))
		var annual_metrics_defs := [
			{"name": "年末现金", "key": "cash", "money": true},
			{"name": "新增收入", "key": "revenue", "money": true},
			{"name": "完成订单", "key": "orders", "money": false},
			{"name": "净现金流合计", "key": "net", "money": true}
		]
		for definition in annual_metrics_defs:
			annual_grid.add_child(text_label(definition.name, 15, MUTED))
			for row in visible_years:
				var value := int(row[definition.key])
				annual_grid.add_child(text_label(sim.money(value) if definition.money else str(value), 16, INK))
	var event_review: Dictionary = sim.business_event_review()
	var event_panel := add_panel("商业事件复盘", "仅统计仍保留的最近 24 起；旧记录按日期文本归入年度。")
	add_metrics(event_panel, [["已复盘事件", "%d 起" % event_review.total], ["本年决策", "%d 起" % event_review.yearEvents], ["联动召回", "%d 款" % event_review.totalRecalls], ["本年召回", "%d 款" % event_review.yearRecalls]])
	event_panel.add_child(wrap_label("当前风险关注：%s · 高频事件：%s（%d 次）" % [sim.next_business_event_hint(), event_review.mostCommon, event_review.mostCommonCount], 15, INK))
	if event_review.total == 0:
		event_panel.add_child(text_label("尚未处理商业事件，完成首次决策后会在这里生成复盘。", 15, MUTED))
	else:
		var event_years: Array[Dictionary] = sim.business_event_annual_stats()
		for row in event_years.slice(0, 3):
			event_panel.add_child(wrap_label("%d 年 · 决策 %d 起 · 召回 %d 款 · 质量危机 %d 起 · 数据事故 %d 起" % [row.year, row.events, row.recalls, row.qualityCrises, row.dataIncidents], 15, INK))
		for entry in event_review.recent:
			var recall_text := " · 联动召回 %d 款" % int(entry.get("recalls", 0)) if int(entry.get("recalls", 0)) > 0 else ""
			event_panel.add_child(wrap_label("%s · %s · 选择“%s”%s" % [entry.date, entry.title, entry.choice_name, recall_text], 14, MUTED))
	var log_summary: Dictionary = sim.automation_log_summary()
	var log_panel := add_panel("自动化运行日志", "保留最近 40 条 · 按行为类型或具体跳过原因筛选")
	add_metrics(log_panel, [["日志记录", "%d 条" % log_summary.total], ["跳过记录", "%d 条" % log_summary.skipped], ["备货交付", "%d 条" % log_summary.fulfill], ["维护记录", "%d 条" % log_summary.maintenance]])
	var reason_summary := sim.automation_reason_summary()
	for row in reason_summary.slice(0, 3):
		log_panel.add_child(wrap_label("异常汇总 · %s · %d 次 · 最近 %s · %s" % [row.reason, row.count, row.latestDate, row.latestText], 14, RED))
	var log_filters := HBoxContainer.new()
	log_filters.add_theme_constant_override("separation", 10)
	log_panel.add_child(log_filters)
	var kind_option := OptionButton.new()
	var kind_names := {"all": "全部类型", "fulfill": "备货交付", "maintenance": "自动维护", "system": "系统与预设"}
	for kind in kind_names:
		var index := kind_option.item_count
		kind_option.add_item(kind_names[kind])
		kind_option.set_item_metadata(index, kind)
		if automation_kind_filter == kind:
			kind_option.select(index)
	kind_option.custom_minimum_size = Vector2(170, 38)
	kind_option.item_selected.connect(_on_automation_kind_selected.bind(kind_option))
	log_filters.add_child(kind_option)
	var reason_option := OptionButton.new()
	reason_option.add_item("全部原因")
	reason_option.set_item_metadata(0, "")
	for reason in sim.automation_skip_reasons():
		var index := reason_option.item_count
		reason_option.add_item(reason)
		reason_option.set_item_metadata(index, reason)
		if automation_reason_filter == reason:
			reason_option.select(index)
	reason_option.custom_minimum_size = Vector2(230, 38)
	reason_option.item_selected.connect(_on_automation_reason_selected.bind(reason_option))
	log_filters.add_child(reason_option)
	log_filters.add_child(make_button("清除筛选", "automation_log_reset"))
	log_filters.add_child(make_button("导出日志 JSON", "export_automation_log", "", true))
	var log_entries := sim.automation_log_entries(automation_kind_filter, automation_reason_filter)
	if log_entries.is_empty():
		log_panel.add_child(text_label("没有符合当前筛选条件的自动化记录。", 15, MUTED))
	else:
		for entry in log_entries.slice(0, 8):
			var kind_name := String(kind_names.get(String(entry.kind), "自动化"))
			var reason_text := " · 原因：" + String(entry.reason) if not String(entry.get("reason", "")).is_empty() else ""
			log_panel.add_child(wrap_label("%s · %s · %s%s" % [entry.date, kind_name, entry.text, reason_text], 14, RED if not reason_text.is_empty() else MUTED))
	var career: Dictionary = sim.career_summary()
	var career_panel := add_panel("生涯评分 · %s · %s" % [career.rating, career.title], career.description)
	add_metrics(career_panel, [["当前评分", str(career.score)], ["已领成就", "%d/%d" % [sim.state.achievement_claims.size(), sim.achievement_list().size()]], ["品牌声望", "%d/100" % sim.state.brand], ["累计坏账", sim.money(sim.state.bad_debt)]])
	var breakdown: Dictionary = sim.career_score_breakdown()
	career_panel.add_child(wrap_label("基础分 %d · %s倍率 ×%.2f · 最终评分 %d" % [breakdown.rawTotal, breakdown.difficulty, breakdown.multiplier, breakdown.total], 15, INK))
	career_panel.add_child(wrap_label("赞助评分 · 履约每次 40 分 · 传承伙伴签约每次 20 分 · 合计封顶 300 分", 13, MUTED))
	var score_grid := GridContainer.new()
	score_grid.columns = 2 if compact_layout else 4
	score_grid.add_theme_constant_override("h_separation", 12)
	score_grid.add_theme_constant_override("v_separation", 10)
	career_panel.add_child(score_grid)
	for row in breakdown.rows:
		var score_label := text_label("%s\n%d 分" % [row.label, int(row.points)], 15, RED if int(row.points) < 0 else INK)
		score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		score_grid.add_child(score_label)
	var archive_view: Dictionary = sim.career_archive_view()
	var archive_panel := add_panel("生涯档案", "独立于三槽经营存档 · 保留最近 12 条 · 按难度与策略分别记录最佳成绩")
	var best_score := str(int(archive_view.currentBest.score)) if not archive_view.currentBest.is_empty() else "—"
	var recent_rating := String(archive_view.recent[0].rating) if not archive_view.recent.is_empty() else "—"
	add_metrics(archive_panel, [["本模式最佳", best_score], ["档案生涯", "%d 局" % archive_view.count], ["历史最高", str(archive_view.overallBest)], ["最近评级", recent_rating]])
	var profile: Dictionary = archive_view.profile
	var progress_text := "生涯声望 Lv.%d · %s · 累计 %d" % [profile.level, profile.name, profile.fame]
	if int(profile.nextThreshold) >= 0:
		progress_text += " · 距“%s”还差 %d" % [profile.nextName, profile.remaining]
	else:
		progress_text += " · 已达最高等级"
	archive_panel.add_child(wrap_label(progress_text, 15, INK))
	archive_panel.add_child(wrap_label("下一周目传承：" + String(profile.bonusDesc), 14, GREEN if int(profile.level) > 0 else MUTED))
	archive_panel.add_child(wrap_label("季度传承 · 历史最佳连胜 %d · 下周目启动资金 +%s" % [profile.get("quarterlyStreak", 0), sim.money(profile.get("quarterlyCashBonus", 0))], 14, GREEN if int(profile.get("quarterlyCashBonus", 0)) > 0 else MUTED))
	archive_panel.add_child(wrap_label("比拼传承 · 历史最佳胜率 %d%% · 有效轮数 %d · 下周目品牌 +%d" % [profile.get("competitionWinRate", 0), profile.get("competitionRounds", 0), profile.get("competitionBrandBonus", 0)], 14, GREEN if int(profile.get("competitionBrandBonus", 0)) > 0 else MUTED))
	archive_panel.add_child(wrap_label("反制传承 · 历史最佳成功率 %d%% · 有效次数 %d · 下周目克制成本 -%d%%" % [profile.get("counterSuccessRate", 0), profile.get("counterAttempts", 0), profile.get("counterDiscount", 0)], 14, GREEN if int(profile.get("counterDiscount", 0)) > 0 else MUTED))
	archive_panel.add_child(wrap_label("冠军传承 · 历史冠军 %d · 最佳连冠 %d · 下周目启动资金 +%s" % [profile.get("seasonChampionships", 0), profile.get("seasonStreak", 0), sim.money(profile.get("championCashBonus", 0))], 14, GREEN if int(profile.get("championCashBonus", 0)) > 0 else MUTED))
	var sponsor_legacy: Dictionary = profile.get("sponsorFulfilled", {"techfund": 0, "media": 0})
	var has_sponsor_legacy: bool = not profile.get("sponsorPartners", []).is_empty()
	archive_panel.add_child(wrap_label("赞助传承 · 技术基金最佳履约 %d · 媒体合约最佳履约 %d · 任一生涯履约 2 次解锁传承伙伴" % [int(sponsor_legacy.get("techfund", 0)), int(sponsor_legacy.get("media", 0))], 14, GREEN if has_sponsor_legacy else MUTED))
	if not String(archive_view.loadError).is_empty():
		archive_panel.add_child(text_label(String(archive_view.loadError), 15, RED))
	elif archive_view.count == 0:
		archive_panel.add_child(text_label("完成主动收官或现金流破产后，会在这里留下跨周目记录。", 15, MUTED))
	else:
		for entry in archive_view.recent:
			var reason_text := "主动收官" if String(entry.get("reason", "")) == "active" else "现金流破产"
			archive_panel.add_child(wrap_label("%s · %s · %s · %d 分（%s） · %d 个月 · %s" % [entry.company, entry.difficultyName, entry.strategyName, int(entry.score), entry.rating, int(entry.months), reason_text], 15, INK))
	var slots := add_panel("公司与存档管理", "%s · CEO %s · 当前选择存档 %d" % [sim.state.company, sim.state.ceo, current_slot])
	for slot in range(1, 4):
		var status := "已有存档" if FileAccess.file_exists(slot_path(slot)) else "空槽位"
		if slot == 1 and status == "空槽位" and FileAccess.file_exists("user://zgc_save.json"):
			status = "可读取旧版单槽备份"
		slots.add_child(make_button("存档 %d · %s%s" % [slot, status, " · 当前" if slot == current_slot else ""], "select_slot", str(slot), slot == current_slot))
	var backup_actions := HBoxContainer.new()
	slots.add_child(backup_actions)
	backup_actions.add_child(make_button("导出当前备份", "export_backup", "", true))
	backup_actions.add_child(make_button("导入备份到此槽", "import_backup"))
	backup_actions.add_child(make_button("删除此槽存档", "delete_slot"))
	var settings := add_panel("游玩设置", "设置会保存在当前槽位；操作反馈不受新手提示开关影响。")
	settings.add_child(wrap_label("快捷键：Ctrl + 1—8 切换页面 · Ctrl + S 保存 · Ctrl + Enter 月结 · F1 查看完整帮助。", 15, MUTED))
	var preset_info: Dictionary = sim.automation_preset_info()
	settings.add_child(wrap_label("自动化状态：%s · %s" % [preset_info.name, preset_info.desc], 15, INK))
	var preset_actions := HBoxContainer.new()
	preset_actions.add_theme_constant_override("separation", 10)
	settings.add_child(preset_actions)
	preset_actions.add_child(make_button("均衡自动", "automation_preset", "balanced", true))
	preset_actions.add_child(make_button("快速自动", "automation_preset", "fast"))
	preset_actions.add_child(make_button("维护优先", "automation_preset", "careful"))
	preset_actions.add_child(make_button("全部暂停", "automation_preset", "manual"))
	var auto_save := CheckButton.new()
	auto_save.text = "每个经营动作后自动保存"
	auto_save.button_pressed = sim.state.settings.auto_save
	auto_save.custom_minimum_size.y = 40
	auto_save.add_theme_font_size_override("font_size", 16)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		auto_save.add_theme_color_override(color_name, INK)
	auto_save.toggled.connect(_on_auto_save_toggled)
	settings.add_child(auto_save)
	var show_tips := CheckButton.new()
	show_tips.text = "显示新手引导与经营建议"
	show_tips.button_pressed = sim.state.settings.show_tips
	show_tips.custom_minimum_size.y = 40
	show_tips.add_theme_font_size_override("font_size", 16)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		show_tips.add_theme_color_override(color_name, INK)
	show_tips.toggled.connect(_on_tips_toggled)
	settings.add_child(show_tips)
	settings.add_child(_make_setting_check("现金为负风险提醒", bool(sim.state.settings.get("cash_warnings", true)), _on_cash_warnings_toggled))
	settings.add_child(_make_setting_check("临期订单缺货提醒", bool(sim.state.settings.get("order_warnings", true)), _on_order_warnings_toggled))
	settings.add_child(_make_setting_check("自动月结（风险、事件、新季度或弹窗暂停）", bool(sim.state.settings.get("auto_advance", false)), _on_auto_advance_toggled))
	settings.add_child(_make_setting_check("月结前自动备货并交付（保留现金安全垫）", bool(sim.state.settings.get("auto_fulfill", false)), _on_auto_fulfill_toggled))
	settings.add_child(_make_setting_check("月结前自动品控审核与客户续约", bool(sim.state.settings.get("auto_maintenance", false)), _on_auto_maintenance_toggled))
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 12)
	settings.add_child(speed_row)
	speed_row.add_child(text_label("自动月结速度", 16, INK))
	var speed_option := OptionButton.new()
	for value in [1.0, 3.0, 5.0]:
		var index := speed_option.item_count
		speed_option.add_item("快速 · 1 秒" if value == 1.0 else "标准 · 3 秒" if value == 3.0 else "舒缓 · 5 秒")
		speed_option.set_item_metadata(index, value)
		if float(sim.state.settings.get("auto_interval", 3.0)) == value:
			speed_option.select(index)
	speed_option.custom_minimum_size = Vector2(220, 40)
	speed_option.item_selected.connect(_on_auto_interval_selected.bind(speed_option))
	speed_row.add_child(speed_option)
	var sound_enabled := CheckButton.new()
	sound_enabled.text = "启用经营音效"
	sound_enabled.button_pressed = sim.state.settings.sound_enabled
	sound_enabled.custom_minimum_size.y = 40
	sound_enabled.add_theme_font_size_override("font_size", 16)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		sound_enabled.add_theme_color_override(color_name, INK)
	sound_enabled.toggled.connect(_on_sound_enabled_toggled)
	settings.add_child(sound_enabled)
	var volume_row := HBoxContainer.new()
	settings.add_child(volume_row)
	volume_row.add_child(text_label("音效音量", 16, INK))
	var volume_slider := HSlider.new()
	volume_slider.min_value = 0
	volume_slider.max_value = 100
	volume_slider.step = 1
	volume_slider.value = sim.state.settings.sound_volume * 100
	volume_slider.custom_minimum_size = Vector2(280, 36)
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.value_changed.connect(_on_sound_volume_changed)
	volume_row.add_child(volume_slider)
	var music_enabled := CheckButton.new()
	music_enabled.text = "启用时代背景音乐"
	music_enabled.button_pressed = sim.state.settings.music_enabled
	music_enabled.custom_minimum_size.y = 40
	music_enabled.add_theme_font_size_override("font_size", 16)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		music_enabled.add_theme_color_override(color_name, INK)
	music_enabled.toggled.connect(_on_music_enabled_toggled)
	settings.add_child(music_enabled)
	var music_volume_row := HBoxContainer.new()
	settings.add_child(music_volume_row)
	music_volume_row.add_child(text_label("音乐音量", 16, INK))
	var music_volume_slider := HSlider.new()
	music_volume_slider.min_value = 0
	music_volume_slider.max_value = 100
	music_volume_slider.step = 1
	music_volume_slider.value = sim.state.settings.music_volume * 100
	music_volume_slider.custom_minimum_size = Vector2(280, 36)
	music_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_volume_slider.value_changed.connect(_on_music_volume_changed)
	music_volume_row.add_child(music_volume_slider)
	var challenge: Dictionary = sim.route_challenge()
	if not challenge.is_empty():
		var challenge_panel := add_panel("路线挑战 · " + String(challenge.name), challenge.desc)
		var challenge_text := "主目标进度 %d/%d" % [challenge.current, challenge.target]
		if not String(challenge.secondaryLabel).is_empty():
			challenge_text += " · %s %d/%d" % [challenge.secondaryLabel, challenge.secondaryCurrent, challenge.secondaryTarget]
		if not String(challenge.get("tertiaryLabel", "")).is_empty():
			challenge_text += " · %s %d/%d" % [challenge.tertiaryLabel, challenge.tertiaryCurrent, challenge.tertiaryTarget]
		challenge_panel.add_child(wrap_label(challenge_text, 16, INK))
		var challenge_progress := ProgressBar.new()
		challenge_progress.max_value = int(challenge.target)
		challenge_progress.value = int(challenge.current)
		challenge_progress.custom_minimum_size.y = 28
		challenge_panel.add_child(challenge_progress)
		challenge_panel.add_child(text_label("挑战已完成，可在下方领取专属成就奖励。" if challenge.complete else "继续经营以推进当前路线挑战。", 14, GREEN if challenge.complete else MUTED))
	var achievements := add_panel("成就与奖励", "成就达成后需要手动领奖；每项奖励只能领取一次。")
	var achievement_summary: Dictionary = sim.achievement_overview()
	add_metrics(achievements, [["已解锁", "%d/%d" % [achievement_summary.unlocked, achievement_summary.total]], ["已领取", str(achievement_summary.claimed)], ["解锁完成率", "%d%%" % achievement_summary.completionRate], ["待领现金", sim.money(achievement_summary.pendingReward)]])
	achievements.add_child(text_label("成就总览 · 解锁与领取分开统计；待领现金不包含未达成成就。", 13, MUTED))
	for achievement in sim.achievement_list():
		var achievement_title := String(achievement.name) + (" · 模式专属" if not String(achievement.mode).is_empty() else "")
		achievements.add_child(wrap_label("%s · %s · 奖励 %s、声望 +2" % [achievement_title, achievement.desc, sim.money(achievement.reward)], 15, INK))
		if achievement.claimed:
			achievements.add_child(text_label("已领取", 14, GREEN))
		elif achievement.unlocked:
			achievements.add_child(make_button("领取：" + achievement.name, "claim_achievement", achievement.id, true))
		else:
			achievements.add_child(text_label("未达成", 14, MUTED))
	var goal_panel := add_panel("年度经营目标", "每年只能选择一次；达成后自动发放现金与声望奖励。")
	if sim.state.annual_goal.is_empty():
		var definitions: Dictionary = sim.Content.goal_defs()
		for id in definitions:
			var definition: Dictionary = definitions[id]
			goal_panel.add_child(wrap_label("%s · 奖励 %s、声望 +4" % [definition.desc, sim.money(definition.reward)], 16, INK))
			goal_panel.add_child(make_button("选择：" + definition.name, "goal", id, true))
	else:
		var goal: Dictionary = sim.state.annual_goal
		var definition: Dictionary = sim.Content.goal_defs()[goal.id]
		goal_panel.add_child(text_label(sim.goal_progress_text(), 18, GREEN if goal.completed else INK))
		var progress := ProgressBar.new()
		progress.max_value = definition.target
		progress.value = goal.progress
		goal_panel.add_child(progress)
	if not sim.state.annual_reports.is_empty():
		var annual := add_panel("年度总结", "每年 12 月结算后生成，未达目标会损失 1 点声望。")
		for row in sim.state.annual_reports:
			annual.add_child(wrap_label("%d 年 · %s · %s · 年收入 %s · 期末现金 %s" % [row.year, row.goal, "已达成" if row.completed else "未达成", sim.money(row.revenue), sim.money(row.cash)], 15, GREEN if row.completed else INK))
	var ledger := add_panel("最近现金流")
	for row in sim.state.ledger.slice(0, 10):
		var amount: String = sim.money(row.amount)
		ledger.add_child(text_label("%s · %s · %s" % [row.date, row.category, amount], 15, GREEN if row.amount >= 0 else RED))
	var history := add_panel("公司编年史")
	for entry in sim.state.logs.slice(0, 12):
		history.add_child(wrap_label("%s · %s" % [entry.date, entry.text], 14, INK))

func pending_orders() -> int:
	var count := 0
	for order in sim.state.orders:
		if order.status == "open":
			count += 1
	return count

func _open_product_name_dialog() -> void:
	if sim.state.research.is_empty():
		show_message("发布产品", "当前没有可发布的自研项目。")
		return
	product_name_input.text = sim.state.research.name
	product_name_dialog.popup_centered(Vector2i(540, 220))
	product_name_dialog.size = Vector2i(540, 220)
	product_name_input.grab_focus()
	product_name_input.select_all()

func _confirm_product_release() -> void:
	var result: Dictionary = sim.release_product(product_name_input.text)
	if not result.ok:
		audio.play("warning")
		show_message("暂时无法发布", result.message)
		return
	product_name_dialog.hide()
	sim.update_achievements()
	if sim.state.settings.auto_save:
		_save_current_slot()
	audio.play("achievement")
	render()
	show_message("产品发布", result.message)

func _on_product_name_submitted(_value: String) -> void:
	_confirm_product_release()

func _open_product_pricing(id: String) -> void:
	var product: Dictionary = sim.find_product(id)
	if product.is_empty():
		show_message("调整定价", "产品不存在。")
		return
	pricing_product_id = id
	var info: Dictionary = sim.pricing_info(product)
	pricing_slider.min_value = int(info.minimum_price)
	pricing_slider.max_value = int(info.maximum_price)
	pricing_slider.value = int(product.price)
	pricing_dialog.title = "调整定价 · " + product.name
	_on_pricing_value_changed(float(product.price))
	pricing_dialog.popup_centered(Vector2i(580, 280))
	pricing_dialog.size = Vector2i(580, 280)

func _on_pricing_value_changed(value: float) -> void:
	if pricing_product_id.is_empty():
		return
	var product: Dictionary = sim.find_product(pricing_product_id)
	if product.is_empty():
		return
	var preview := product.duplicate()
	preview.price = int(value)
	var info: Dictionary = sim.pricing_info(preview)
	pricing_value_label.text = "新定价 %s · 首发价 %s" % [sim.money(int(value)), sim.money(info.base_price)]
	pricing_effect_label.text = "价格需求 ×%.2f；促销时再叠加需求 ×1.60，促销成交 %s。已有订单金额不变。" % [info.price_factor, sim.money(int(round(value * 0.8)))]

func _confirm_product_price() -> void:
	var result: Dictionary = sim.set_product_price(pricing_product_id, int(pricing_slider.value))
	if not result.ok:
		audio.play("warning")
		show_message("暂时无法调价", result.message)
		return
	pricing_dialog.hide()
	if sim.state.settings.auto_save:
		_save_current_slot()
	audio.play("success")
	render()
	show_message("产品定价", result.message)

func _confirm_risky_advance() -> void:
	risk_confirm.hide()
	_on_action("advance", "confirmed")

func _on_action(action: String, payload: String = "") -> void:
	if action == "claim_next_reward":
		for achievement in sim.achievement_list():
			if bool(achievement.unlocked) and not bool(achievement.claimed):
				_on_action("claim_achievement", String(achievement.id))
				return
		show_message("奖励领取", "当前没有已解锁且未领取的成就奖励。")
		return
	if action == "dashboard_details":
		dashboard_expanded = not dashboard_expanded
		render()
		audio.play("click")
		return
	if action == "advance" and payload != "confirmed" and not sim.state.game_over and sim.state.pending_event.is_empty():
		var critical_risks := sim.monthly_critical_risks()
		if not critical_risks.is_empty():
			var lines: Array[String] = ["以下高风险尚未处理："]
			for risk in critical_risks:
				lines.append("• " + String(risk.text))
			lines.append("确定仍要结算并进入下个月吗？")
			risk_confirm.dialog_text = "\n".join(lines)
			risk_confirm.popup_centered(Vector2i(640, 0))
			return
	if action == "price":
		_open_product_pricing(payload)
		return
	if action == "release":
		_open_product_name_dialog()
		return
	if action == "goto":
		var tabs := {"projects": 1, "research": 2, "market": 3, "talent": 4, "estate": 5, "finance": 6, "report": 7}
		_switch_tab(tabs[payload])
		return
	if action == "open_event":
		if sim.state.pending_event.is_empty():
			show_message("经营事件", "当前没有待处理的经营事件。")
		else:
			shown_event_id = ""
			_maybe_show_event()
		return
	if action == "new":
		_show_start_window()
		return
	if action == "select_slot":
		current_slot = clampi(int(payload), 1, 3)
		render()
		show_message("存档位", "已选择存档 %d；点击保存或读取执行操作。" % current_slot)
		return
	if action == "export_automation_log":
		file_dialog_mode = "automation_log"
		file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		file_dialog.title = "导出自动化运行日志"
		file_dialog.current_file = "zgc-automation-log.json"
		file_dialog.popup_centered(Vector2i(800, 600))
		return
	if action == "export_budget_performance":
		file_dialog_mode = "budget_performance"
		file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		file_dialog.title = "导出预算绩效"
		file_dialog.current_file = "zgc-budget-performance.json"
		file_dialog.popup_centered(Vector2i(800, 600))
		return
	if action == "export_backup":
		file_dialog_mode = "export"
		file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		file_dialog.title = "导出经营备份"
		file_dialog.current_file = "zgc-slot-%d-backup.json" % current_slot
		file_dialog.popup_centered(Vector2i(800, 600))
		return
	if action == "import_backup":
		file_dialog_mode = "import"
		file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		file_dialog.title = "选择要导入的 JSON 备份"
		file_dialog.popup_centered(Vector2i(800, 600))
		return
	if action == "delete_slot":
		if not FileAccess.file_exists(slot_path(current_slot)):
			show_message("删除存档", "当前槽位没有可删除的存档。")
		else:
			delete_confirm.dialog_text = "将永久删除存档 %d。此操作不可撤销，建议先导出备份。" % current_slot
			delete_confirm.popup_centered(Vector2i(520, 0))
		return
	if action == "retire":
		var summary: Dictionary = sim.career_summary()
		retire_confirm.dialog_text = "当前生涯评分 %d（%s · %s）。收官后本局不能继续月结，确定结束吗？" % [summary.score, summary.rating, summary.title]
		retire_confirm.popup_centered(Vector2i(560, 0))
		return
	var route_was_complete := bool(sim.route_challenge().get("complete", false))
	var result: Dictionary
	match action:
		"project": result = sim.start_project(payload)
		"research": result = sim.start_research(payload)
		"specialty": result = sim.choose_specialty(payload)
		"release": result = sim.release_product()
		"produce": result = sim.produce_product(payload)
		"update_product": result = sim.update_product(payload)
		"audit": result = sim.audit_product(payload)
		"recall": result = sim.recall_product(payload)
		"promote": result = sim.start_promotion(payload)
		"retire_product": result = sim.retire_product(payload)
		"sign_agency": result = sim.sign_agency()
		"supply_contract": result = sim.start_supply_contract(payload)
		"restock": result = sim.restock_agency()
		"deliver": result = sim.deliver_order(payload)
		"negotiate": result = sim.negotiate_order(payload)
		"bulk": result = sim.bulk_contract(payload)
		"renew": result = sim.renew_customer_order(payload)
		"hire": result = sim.hire()
		"hire_role": result = sim.hire_role(payload)
		"department":
			var parts := payload.split(":")
			if parts.size() == 2:
				result = sim.change_department(parts[0], int(parts[1]))
			else:
				result = {"ok": false, "message": "无效的调岗参数。"}
		"department_budget":
			var parts := payload.split(":")
			if parts.size() == 2:
				result = sim.set_department_budget(parts[0], int(parts[1]))
			else:
				result = {"ok": false, "message": "无效的预算参数。"}
		"department_budget_preset": result = sim.apply_department_budget_preset(payload)
		"train": result = sim.train()
		"advertise": result = sim.advertise()
		"counter_rival": result = sim.counter_rival(payload)
		"quarterly_counter":
			var parts := payload.split(":")
			result = sim.counter_quarterly_rival(parts[0], parts[1] if parts.size() == 2 else "standard")
		"season_prepare": result = sim.choose_season_preparation(payload)
		"season_reward": result = sim.choose_season_reward(payload)
		"season_sponsor": result = sim.sign_season_sponsor(payload)
		"season_negotiate": result = sim.negotiate_season_sponsor(payload)
		"upgrade_office": result = sim.upgrade_office()
		"buy_property": result = sim.buy_property(payload)
		"maintain_property": result = sim.maintain_property(payload)
		"sell_property": result = sim.sell_property(payload)
		"borrow_loan": result = sim.borrow_loan(payload)
		"repay_loan": result = sim.repay_loan()
		"collect_receivable": result = sim.collect_receivable(payload)
		"dun_receivable":
			var dun_parts := payload.split(":")
			result = sim.dun_receivable(dun_parts[0], dun_parts[1] if dun_parts.size() > 1 else "standard")
		"recover_bad_debt": result = sim.recover_bad_debt(payload)
		"claim_achievement": result = sim.claim_achievement(payload)
		"goal": result = sim.choose_annual_goal(payload)
		"quarterly_select": result = sim.choose_quarterly_challenge(payload)
		"quarterly_continue": result = sim.choose_quarterly_challenge(payload)
		"maintenance": result = sim.run_maintenance_policy()
		"auto_fulfill": result = sim.run_automation_policy()
		"health_recovery": result = sim.execute_health_recovery(payload)
		"automation_log_reset":
			automation_kind_filter = "all"
			automation_reason_filter = ""
			result = {"ok": true, "message": "自动化日志筛选已清除。"}
		"automation_preset":
			result = sim.apply_automation_preset(payload)
			_sync_auto_advance()
		"advance": result = sim.advance_month()
		"save": result = _save_current_slot()
		"load": result = _load_current_slot()
		_: result = {"ok": false, "message": "未知操作。"}
	if result.ok:
		sim.update_achievements()
	if result.ok and action in ["quarterly_select", "quarterly_continue"] and resume_auto_after_quarter:
		resume_auto_after_quarter = false
		sim.set_setting("auto_advance", true)
		sim.record_automation_event("system", "resume", "已选择第 %d 季度挑战，恢复自动月结" % sim.state.quarterly_active.quarter)
		_sync_auto_advance()
		result.message += "\n自动月结已恢复。"
	if result.ok and action == "load":
		resume_auto_after_quarter = false
	var route_completed_now: bool = result.ok and action not in ["save", "load"] and not route_was_complete and bool(sim.route_challenge().get("complete", false))
	if result.ok and action not in ["save", "load"] and sim.state.settings.auto_save:
		_save_current_slot()
	if result.ok:
		if route_completed_now:
			audio.play("achievement")
		elif action == "advance":
			audio.play("month")
		elif action in ["claim_achievement", "release"]:
			audio.play("achievement")
		else:
			audio.play("success")
	else:
		audio.play("warning")
	render()
	if action == "advance" and not sim.state.pending_event.is_empty():
		return
	if route_completed_now:
		var route_reward: Dictionary = sim.route_achievement_status()
		show_message("路线挑战完成 · " + String(sim.route_challenge().name), "专属成就“%s”已解锁，奖励 %s、声望 +2。\n可在经营台当前路线卡片直接领取。" % [route_reward.name, sim.money(route_reward.reward)])
	else:
		show_message("经营反馈" if result.ok else "暂时无法执行", result.message)

func _on_backup_file_selected(path: String) -> void:
	if file_dialog_mode == "automation_log":
		var result: Dictionary = sim.export_automation_log(path)
		show_message("日志导出" if result.ok else "导出失败", result.message)
		return
	if file_dialog_mode == "budget_performance":
		var result: Dictionary = sim.export_budget_performance(path)
		show_message("绩效导出" if result.ok else "导出失败", result.message)
		return
	if file_dialog_mode == "export":
		var result: Dictionary = sim.export_save(path)
		show_message("导出备份" if result.ok else "导出失败", result.message + ("\n" + path if result.ok else ""))
		return
	pending_import_path = path
	import_confirm.dialog_text = "源文件：%s\n将覆盖存档 %d（%s）。现有槽位数据会被替换，确定导入吗？" % [path, current_slot, sim.state.company]
	import_confirm.popup_centered(Vector2i(620, 0))

func _confirm_import() -> void:
	var result: Dictionary = sim.import_save(pending_import_path)
	if result.ok:
		result = _save_current_slot()
		sim.update_achievements()
	pending_import_path = ""
	render()
	show_message("导入备份" if result.ok else "导入失败", result.message)

func _delete_current_slot() -> void:
	var error := DirAccess.remove_absolute(slot_path(current_slot))
	if error != OK:
		show_message("删除失败", "无法删除当前槽位，请检查文件是否被占用。")
		return
	if current_slot == active_slot:
		sim.new_game()
		shown_event_id = ""
		render()
		_show_start_window()
		return
	render()
	show_message("存档已删除", "存档 %d 已删除，当前经营未受影响。" % current_slot)

func _on_retire_confirmed() -> void:
	retire_confirm.hide()
	var result: Dictionary = sim.retire_career()
	if result.ok:
		sim.update_achievements()
		if sim.state.settings.auto_save:
			_save_current_slot()
		audio.play("achievement")
	else:
		audio.play("warning")
	render()
	var summary: Dictionary = sim.career_summary()
	show_message("生涯结局 · " + summary.rating, "%s\n评分 %d\n%s" % [summary.title, summary.score, summary.description])

func _maybe_show_event() -> void:
	if not sim.state.pending_event.is_empty() and bool(sim.state.settings.get("auto_advance", false)):
		sim.set_setting("auto_advance", false)
		_sync_auto_advance()
	if sim.state.pending_event.is_empty() or event_dialog.visible or dialog.visible:
		return
	var event: Dictionary = sim.state.pending_event
	if shown_event_id == event.id:
		return
	shown_event_id = event.id
	for button in event_buttons:
		if is_instance_valid(button):
			button.queue_free()
	event_buttons.clear()
	var kind_label := "商业事件" if event.get("kind", "era") == "business" else "时代事件"
	event_dialog.title = kind_label + " · " + event.title
	var details: Array[String] = [event.desc]
	for choice in event.choices:
		details.append(choice.name + "：" + choice.detail)
		var button := event_dialog.add_button(choice.name, false, choice.id)
		_apply_button_icon(button, "report")
		event_buttons.append(button)
	event_dialog.dialog_text = "\n\n".join(details)
	event_dialog.popup_centered(Vector2i(660, 0))
	audio.play("warning")

func _on_event_choice(action: StringName) -> void:
	var kind_label := "商业事件" if sim.state.pending_event.get("kind", "era") == "business" else "时代事件"
	event_dialog.hide()
	var result: Dictionary = sim.resolve_event(String(action))
	shown_event_id = ""
	if result.ok:
		sim.update_achievements()
		audio.play("success")
	else:
		audio.play("warning")
	if result.ok and sim.state.settings.auto_save:
		_save_current_slot()
	render()
	show_message(kind_label if result.ok else "暂时无法执行", result.message)

func _on_cash_warnings_toggled(enabled_value: bool) -> void:
	sim.set_setting("cash_warnings", enabled_value)
	_save_current_slot()
	render.call_deferred()

func _on_order_warnings_toggled(enabled_value: bool) -> void:
	sim.set_setting("order_warnings", enabled_value)
	_save_current_slot()
	render.call_deferred()

func _on_auto_maintenance_toggled(enabled_value: bool) -> void:
	sim.set_setting("auto_maintenance", enabled_value)
	_save_current_slot()

func _on_auto_fulfill_toggled(enabled_value: bool) -> void:
	sim.set_setting("auto_fulfill", enabled_value)
	_save_current_slot()

func _on_auto_advance_toggled(enabled_value: bool) -> void:
	resume_auto_after_quarter = false
	if enabled_value:
		sim.reset_auto_run_stats()
	sim.set_setting("auto_advance", enabled_value)
	_sync_auto_advance()
	_save_current_slot()
	if enabled_value:
		show_message("自动月结已开启", "每 %.0f 秒推进一个月；发现风险或经营事件会暂停，弹窗打开时不会推进。" % float(sim.state.settings.get("auto_interval", 3.0)))

func _on_auto_interval_selected(index: int, option: OptionButton) -> void:
	var value := float(option.get_item_metadata(index))
	var result := sim.set_auto_interval(value)
	if result.ok:
		_sync_auto_advance()
		_save_current_slot()

func _on_automation_kind_selected(index: int, option: OptionButton) -> void:
	automation_kind_filter = String(option.get_item_metadata(index))
	automation_reason_filter = ""
	render.call_deferred()

func _on_automation_reason_selected(index: int, option: OptionButton) -> void:
	automation_reason_filter = String(option.get_item_metadata(index))
	render.call_deferred()

func _on_sound_enabled_toggled(enabled_value: bool) -> void:
	sim.set_setting("sound_enabled", enabled_value)
	_sync_audio_settings()
	_save_current_slot()
	if enabled_value:
		audio.play("success")

func _on_sound_volume_changed(value: float) -> void:
	sim.set_sound_volume(value / 100.0)
	_sync_audio_settings()
	_save_current_slot()
	audio.play("click")

func _on_music_enabled_toggled(enabled_value: bool) -> void:
	sim.set_setting("music_enabled", enabled_value)
	_sync_audio_settings()
	_save_current_slot()

func _on_music_volume_changed(value: float) -> void:
	sim.set_music_volume(value / 100.0)
	_sync_audio_settings()
	_save_current_slot()

func _on_auto_save_toggled(enabled: bool) -> void:
	sim.set_setting("auto_save", enabled)
	_save_current_slot()

func _on_tips_toggled(enabled: bool) -> void:
	sim.set_setting("show_tips", enabled)
	_save_current_slot()
	render()

func show_message(title: String, message: String) -> void:
	dialog.title = title
	dialog.dialog_text = message
	dialog.popup_centered(Vector2i(520, 0))
