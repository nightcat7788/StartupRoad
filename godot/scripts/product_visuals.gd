extends RefCounted

const ART_ROOT := "res://assets/products/cards/"

static func art_path(product_type: String) -> String:
	var id := product_type if product_type in ["agency", "software", "hardware", "game"] else "software"
	return ART_ROOT + id + ".png"

static func make_art(product_type: String, size: int = 144) -> TextureRect:
	var art := TextureRect.new()
	art.texture = load(art_path(product_type))
	art.custom_minimum_size = Vector2(size, size)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_meta("productArt", art_path(product_type))
	return art

static func make_card(title: String, product_type: String, status: String, progress_value: int, action_text: String, callback: Callable) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 214)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	panel.add_to_group("product_visual_cards")
	panel.set_meta("productType", product_type)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#fff8e9")
	style.border_color = Color("#d8ba7a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	margin.add_child(row)
	row.add_child(make_art(product_type, 136))

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	row.add_child(column)
	var title_label := Label.new()
	title_label.text = title
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.add_theme_font_size_override("font_size", 19)
	title_label.add_theme_color_override("font_color", Color("#17283a"))
	column.add_child(title_label)
	var status_label := Label.new()
	status_label.text = status
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", Color("#526052"))
	column.add_child(status_label)
	if progress_value >= 0:
		var progress := ProgressBar.new()
		progress.max_value = 100
		progress.value = clampi(progress_value, 0, 100)
		progress.show_percentage = false
		progress.custom_minimum_size.y = 12
		progress.set_meta("visualProgress", progress_value)
		column.add_child(progress)
	var button := Button.new()
	button.text = action_text
	button.custom_minimum_size.y = 40
	button.add_theme_font_size_override("font_size", 15)
	button.pressed.connect(callback)
	column.add_child(button)
	return panel
