extends Control

signal action_requested(action: String, payload: String)

const Iso = preload("res://scripts/isometric_visuals.gd")
const DESIGN_SIZE := Vector2(1200, 460)
const INK := Color("#17283a")
const PAPER := Color("#f4ead7")
const AMBER := Color("#e2a33d")
const GREEN := Color("#237d63")
const NAVY := Color("#142436")
const STEEL := Color("#536778")
const FLOOR_A := Color("#d3dcd7")
const FLOOR_B := Color("#adbbb5")

var projection_mode := "isometric_2_5d"
var game_state: Dictionary = {}
var elapsed := 0.0
var hover_id := ""
var hotspots: Array[Dictionary] = []
var worker_positions: Array[Vector2] = []
var artwork: Dictionary = {}
var view_scale := 1.0
var view_offset := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for id in ["software", "hardware", "game", "agency"]:
		artwork[id] = load("res://assets/products/cards/" + id + ".png")
	hotspots = [
		{"id": "research", "label": "研发台 · 进入自研", "rect": Rect2(70, 145, 290, 190), "action": "goto", "payload": "research"},
		{"id": "production", "label": "生产线 · 管理产品", "rect": Rect2(405, 195, 350, 205), "action": "goto", "payload": "research"},
		{"id": "agency", "label": "代理仓 · 签约与采购", "rect": Rect2(45, 320, 260, 120), "action": "goto", "payload": "market"},
		{"id": "shipping", "label": "发货区 · 订单交付", "rect": Rect2(825, 225, 350, 210), "action": "goto", "payload": "market"},
		{"id": "projects", "label": "业务电话 · 承接项目", "rect": Rect2(900, 95, 230, 120), "action": "goto", "payload": "projects"}
	]
	mouse_exited.connect(func() -> void:
		hover_id = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		queue_redraw()
	)

func sync_state(next_state: Dictionary) -> void:
	game_state = next_state.duplicate(true)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	worker_positions.clear()
	for index in range(maxi(0, int(game_state.get("staff", 0)))):
		worker_positions.append(_worker_position(index))
	queue_redraw()

func _worker_position(index: int) -> Vector2:
	var bases := [Vector2(345, 333), Vector2(610, 405), Vector2(875, 397), Vector2(420, 280), Vector2(1030, 370), Vector2(710, 275)]
	var base: Vector2 = bases[index % bases.size()]
	return base + Vector2(sin(elapsed * 0.9 + index * 1.7) * 24.0, cos(elapsed * 0.7 + index) * 8.0)

func _draw() -> void:
	view_scale = minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	view_offset = (size - DESIGN_SIZE * view_scale) * 0.5
	draw_set_transform(view_offset, 0.0, Vector2.ONE * view_scale)
	_draw_room()
	_draw_project_phone()
	_draw_research()
	_draw_production()
	_draw_agency()
	_draw_shipping()
	for index in range(worker_positions.size()):
		Iso.person(self, worker_positions[index], [GREEN, AMBER, Color("#3867d6"), Color("#9b51e0")][index % 4], elapsed * 6.0 + index)
	_draw_hover()

func _draw_room() -> void:
	draw_rect(Rect2(0, 0, 1200, 460), NAVY)
	var floor := Iso.diamond(Vector2(600, 275), 1140, 340)
	draw_colored_polygon(floor, FLOOR_A)
	var top := floor[0]
	var right := floor[1]
	var left := floor[3]
	var lift := Vector2(0, -95)
	draw_colored_polygon(PackedVector2Array([top + lift, left + lift, left, top]), Color("#355062"))
	draw_colored_polygon(PackedVector2Array([top + lift, right + lift, right, top]), Color("#293f52"))
	_wall_windows(top, left)
	_wall_windows(top, right)
	for index in range(1, 9):
		var t := float(index) / 9.0
		draw_line(left.lerp(top, t), floor[2].lerp(right, t), FLOOR_B, 1.3, true)
		draw_line(top.lerp(right, t), left.lerp(floor[2], t), FLOOR_B, 1.3, true)
	draw_polyline(PackedVector2Array([floor[0], floor[1], floor[2], floor[3], floor[0]]), INK, 3.0, true)
	draw_rect(Rect2(405, 26, 390, 48), INK)
	_label("中关村 · 2.5D 科技创业工坊", Vector2(441, 58), 22, PAPER)

func _wall_windows(a: Vector2, b: Vector2) -> void:
	for index in range(4):
		var start := 0.10 + index * 0.22
		var p0 := a.lerp(b, start) + Vector2(0, -77)
		var p1 := a.lerp(b, start + 0.14) + Vector2(0, -77)
		var p2 := p1 + Vector2(0, 43)
		var p3 := p0 + Vector2(0, 43)
		draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), Color("#a8d1d2"))
		draw_line(p0.lerp(p1, 0.5), p3.lerp(p2, 0.5), STEEL, 2.0)

func _draw_research() -> void:
	_station_frame("research", Rect2(70, 145, 290, 190))
	Iso.box(self, Vector2(230, 290), 235, 76, 60, Color("#8d6745"))
	Iso.computer(self, Vector2(180, 217), GREEN)
	Iso.package(self, Vector2(292, 239), AMBER)
	Iso.package(self, Vector2(318, 246), GREEN)
	var research: Dictionary = game_state.get("research", {})
	var progress := int(research.get("progress", 0))
	_tag("研发 %d%%" % progress if not research.is_empty() else "等待立项", Vector2(100, 324), 130)
	if not research.is_empty():
		draw_rect(Rect2(105, 331, 120, 6), INK)
		draw_rect(Rect2(105, 331, 120.0 * progress / 100.0, 6), GREEN)

func _draw_production() -> void:
	_station_frame("production", Rect2(405, 195, 350, 205))
	Iso.box(self, Vector2(515, 278), 116, 78, 94, Color("#56717c"))
	var products: Array = game_state.get("products", [])
	if not products.is_empty():
		_draw_art(String(products[0].get("type", "software")), Rect2(480, 179, 66, 58))
	else:
		_tag("待机", Vector2(490, 215), 62)
	var arm_y := 192.0 + sin(elapsed * 3.0) * 8.0
	draw_line(Vector2(525, 163), Vector2(525, arm_y), AMBER, 10.0, true)
	draw_line(Vector2(525, arm_y), Vector2(552, arm_y + 20), AMBER, 8.0, true)
	Iso.box(self, Vector2(585, 368), 320, 76, 30, Color("#405160"))
	for index in range(6):
		var x := 458.0 + index * 48.0
		draw_circle(Vector2(x, 381), 9, STEEL)
		draw_circle(Vector2(x, 381), 3, INK)
	if not products.is_empty():
		for index in range(4):
			var x := 470.0 + fmod(elapsed * 30.0 + index * 68.0, 235.0)
			Iso.package(self, Vector2(x, 327), AMBER if index % 2 == 0 else GREEN)
	_tag("生产输送线", Vector2(475, 418), 160)

func _draw_agency() -> void:
	_station_frame("agency", Rect2(45, 320, 260, 120))
	Iso.box(self, Vector2(157, 391), 176, 68, 77, Color("#755c43"))
	var agency: Dictionary = game_state.get("agency", {})
	if bool(agency.get("signed", false)):
		var count := clampi(int(agency.get("inventory", 0)) / 10 + 1, 1, 6)
		for index in range(count):
			Iso.package(self, Vector2(105 + (index % 3) * 45, 337 + int(index / 3) * 24), AMBER)
		_draw_art("agency", Rect2(222, 324, 66, 66))
	else:
		_tag("代理待签约", Vector2(82, 382), 145)
	_tag("代理仓", Vector2(76, 433), 100)

func _draw_shipping() -> void:
	_station_frame("shipping", Rect2(825, 225, 350, 210))
	Iso.box(self, Vector2(1020, 296), 260, 72, 28, STEEL)
	var open_orders := 0
	for order in game_state.get("orders", []):
		if String(order.get("status", "")) == "open":
			open_orders += 1
	if open_orders > 0:
		Iso.truck(self, Vector2(985 + sin(elapsed * 0.65) * 12.0, 370), GREEN)
		_tag("订单 %d" % open_orders, Vector2(942, 316), 95)
	else:
		_tag("等待订单", Vector2(958, 350), 125)
	_tag("发货区", Vector2(1080, 431), 100)

func _draw_project_phone() -> void:
	_station_frame("projects", Rect2(900, 95, 230, 120))
	Iso.box(self, Vector2(1030, 205), 180, 62, 54, Color("#8d6745"))
	Iso.box(self, Vector2(1030, 142), 70, 32, 20, AMBER)
	draw_line(Vector2(1007, 119), Vector2(1052, 134), INK, 5.0, true)
	_tag("业务电话", Vector2(974, 232), 120)

func _tag(text: String, pos: Vector2, width: float) -> void:
	draw_rect(Rect2(pos - Vector2(7, 23), Vector2(width, 30)), NAVY)
	_label(text, pos, 17, PAPER)

func _draw_art(id: String, rect: Rect2) -> void:
	if artwork.has(id):
		draw_texture_rect(artwork[id], rect, false)

func _station_frame(id: String, rect: Rect2) -> void:
	if hover_id == id:
		draw_rect(rect, Color(0.84, 0.62, 0.24, 0.10))
		draw_rect(rect, AMBER, false, 3.0)

func _draw_hover() -> void:
	if hover_id.is_empty():
		return
	for hotspot in hotspots:
		if String(hotspot.id) == hover_id:
			var rect: Rect2 = hotspot.rect
			_label(String(hotspot.label), rect.position + Vector2(12, -8), 18, AMBER)
			return

func _label(text: String, pos: Vector2, font_size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)

func _hotspot_at(position: Vector2) -> Dictionary:
	for hotspot in hotspots:
		if Rect2(hotspot.rect).has_point(position):
			return hotspot
	return {}

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var point: Vector2 = (event.position - view_offset) / maxf(0.01, view_scale)
		var hovered := _hotspot_at(point)
		hover_id = String(hovered.get("id", ""))
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hovered.is_empty() else Control.CURSOR_ARROW
		tooltip_text = String(hovered.get("label", ""))
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var point: Vector2 = (event.position - view_offset) / maxf(0.01, view_scale)
		var selected := _hotspot_at(point)
		if not selected.is_empty():
			action_requested.emit(String(selected.action), String(selected.payload))
			get_viewport().set_input_as_handled()
