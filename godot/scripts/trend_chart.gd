extends Control

var title := ""
var points: Array[float] = []
var labels: Array[String] = []
var line_color := Color("#28735a")
var money_format := false
var hover_index := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)
	gui_input.connect(_on_gui_input)
	mouse_exited.connect(_on_mouse_exited)

func _plot_rect() -> Rect2:
	return Rect2(Vector2(62, 32), Vector2(maxf(10.0, size.x - 76), maxf(10.0, size.y - 70)))

func index_at_position(position: Vector2) -> int:
	if points.is_empty():
		return -1
	var plot := _plot_rect()
	if position.x < plot.position.x - 4.0 or position.x > plot.end.x + 4.0:
		return -1
	if position.y < 24.0 or position.y > size.y - 24.0:
		return -1
	if points.size() == 1:
		return 0
	var ratio := clampf((position.x - plot.position.x) / plot.size.x, 0.0, 1.0)
	return clampi(int(round(ratio * float(points.size() - 1))), 0, points.size() - 1)

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover_index = index_at_position(event.position)
		queue_redraw()

func _on_mouse_exited() -> void:
	hover_index = -1
	queue_redraw()

func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var ink := Color("#17283a")
	var muted := Color("#66717c")
	draw_string(font, Vector2(4, 17), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	var latest := "—" if points.is_empty() else _format_value(points[-1])
	draw_string(font, Vector2(0, 17), latest, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 14, line_color)
	var plot := _plot_rect()
	if points.is_empty():
		draw_string(font, plot.position + plot.size * 0.5, "暂无经营数据", HORIZONTAL_ALIGNMENT_CENTER, -1, 13, muted)
		return
	var minimum := 0.0
	var maximum := 0.0
	for value in points:
		minimum = minf(minimum, value)
		maximum = maxf(maximum, value)
	if is_equal_approx(minimum, maximum):
		maximum = minimum + 1.0
	var padding := (maximum - minimum) * 0.06
	maximum += padding
	if minimum < 0.0:
		minimum -= padding
	for index in range(4):
		var ratio := float(index) / 3.0
		var y := plot.position.y + plot.size.y * ratio
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color("#ded4c2"), 1.0, true)
		var value := maximum - (maximum - minimum) * ratio
		draw_string(font, Vector2(0, y + 4), _format_axis(value), HORIZONTAL_ALIGNMENT_LEFT, 58, 11, muted)
	if minimum < 0.0 and maximum > 0.0:
		var zero_ratio := (maximum - 0.0) / (maximum - minimum)
		var zero_y := plot.position.y + plot.size.y * zero_ratio
		draw_line(Vector2(plot.position.x, zero_y), Vector2(plot.end.x, zero_y), Color("#9b8f7d"), 1.5, true)
	var drawn := PackedVector2Array()
	for index in range(points.size()):
		var x_ratio := 0.5 if points.size() == 1 else float(index) / float(points.size() - 1)
		var y_ratio := (maximum - points[index]) / (maximum - minimum)
		drawn.append(Vector2(plot.position.x + plot.size.x * x_ratio, plot.position.y + plot.size.y * y_ratio))
	if drawn.size() > 1:
		var area := PackedVector2Array(drawn)
		area.append(Vector2(drawn[-1].x, plot.end.y))
		area.append(Vector2(drawn[0].x, plot.end.y))
		var fill := line_color
		fill.a = 0.12
		draw_colored_polygon(area, fill)
		draw_polyline(drawn, line_color, 2.0, true)
	for index in range(drawn.size()):
		draw_circle(drawn[index], 4.0 if index == drawn.size() - 1 else 1.8, line_color, true, -1.0, true)
	if not labels.is_empty():
		draw_string(font, Vector2(plot.position.x, size.y - 6), labels[0], HORIZONTAL_ALIGNMENT_LEFT, plot.size.x * 0.55, 11, muted)
		if labels.size() > 1:
			draw_string(font, Vector2(plot.position.x + plot.size.x * 0.45, size.y - 6), labels[-1], HORIZONTAL_ALIGNMENT_RIGHT, plot.size.x * 0.55, 11, muted)
	if hover_index >= 0 and hover_index < drawn.size():
		var point := drawn[hover_index]
		draw_line(Vector2(point.x, plot.position.y), Vector2(point.x, plot.end.y), Color(line_color, 0.45), 1.0, true)
		draw_circle(point, 6.0, Color("#fffaf0"), true, -1.0, true)
		draw_circle(point, 4.0, line_color, true, -1.0, true)
		var tooltip_size := Vector2(166, 50)
		var tooltip_position := Vector2(clampf(point.x + 10.0, 4.0, maxf(4.0, size.x - tooltip_size.x - 4.0)), clampf(point.y - 58.0, 26.0, maxf(26.0, size.y - 58.0)))
		var tooltip := Rect2(tooltip_position, tooltip_size)
		draw_rect(tooltip, Color("#17283a"), true)
		draw_rect(tooltip, Color("#d69b3c"), false, 1.0)
		var date_text := labels[hover_index] if hover_index < labels.size() else "月度数据"
		draw_string(font, tooltip_position + Vector2(8, 18), date_text, HORIZONTAL_ALIGNMENT_LEFT, tooltip_size.x - 16, 12, Color("#f4ead7"))
		draw_string(font, tooltip_position + Vector2(8, 39), _format_value(points[hover_index]), HORIZONTAL_ALIGNMENT_LEFT, tooltip_size.x - 16, 13, Color("#ffffff"))

func _format_value(value: float) -> String:
	return "¥" + _format_number(int(round(value))) if money_format else _format_number(int(round(value)))

func _format_axis(value: float) -> String:
	var absolute := absf(value)
	var sign_text := "-" if value < 0.0 else ""
	if money_format:
		if absolute >= 1000000.0:
			return "¥%s%.1fM" % [sign_text, absolute / 1000000.0]
		if absolute >= 1000.0:
			return "¥%s%.0fk" % [sign_text, absolute / 1000.0]
		return "¥" + _format_number(int(round(value)))
	if absolute >= 1000.0:
		return "%s%.1fk" % [sign_text, absolute / 1000.0]
	return _format_number(int(round(value)))

func _format_number(value: int) -> String:
	var text := str(abs(value))
	var output := ""
	while text.length() > 3:
		output = "," + text.right(3) + output
		text = text.left(text.length() - 3)
	return ("-" if value < 0 else "") + text + output
