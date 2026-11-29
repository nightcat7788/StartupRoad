extends RefCounted

const INK := Color("#17283a")
const PAPER := Color("#f4ead7")

static func diamond(center: Vector2, width: float, depth: float) -> PackedVector2Array:
	return PackedVector2Array([
		center + Vector2(0, -depth * 0.5),
		center + Vector2(width * 0.5, 0),
		center + Vector2(0, depth * 0.5),
		center + Vector2(-width * 0.5, 0)
	])

static func box(canvas: CanvasItem, base: Vector2, width: float, depth: float, height: float, color: Color, shadow: bool = true) -> Dictionary:
	var bottom := diamond(base, width, depth)
	var lift := Vector2(0, -height)
	var top := PackedVector2Array()
	for point in bottom:
		top.append(point + lift)
	if shadow:
		var shadow_points := PackedVector2Array()
		for point in bottom:
			shadow_points.append(point + Vector2(9, 8))
		canvas.draw_colored_polygon(shadow_points, Color(0.04, 0.07, 0.09, 0.22))
	canvas.draw_colored_polygon(PackedVector2Array([top[3], top[2], bottom[2], bottom[3]]), color.darkened(0.13))
	canvas.draw_colored_polygon(PackedVector2Array([top[2], top[1], bottom[1], bottom[2]]), color.darkened(0.28))
	canvas.draw_colored_polygon(top, color.lightened(0.12))
	canvas.draw_polyline(PackedVector2Array([top[0], top[1], top[2], top[3], top[0]]), INK, 1.5, true)
	canvas.draw_line(top[2], bottom[2], INK, 1.5, true)
	canvas.draw_line(top[1], bottom[1], INK, 1.5, true)
	canvas.draw_line(top[3], bottom[3], INK, 1.5, true)
	return {"top": top, "bottom": bottom}

static func _face_patch(canvas: CanvasItem, top_left: Vector2, top_right: Vector2, bottom_left: Vector2, u0: float, v0: float, u1: float, v1: float, color: Color) -> void:
	var down := bottom_left - top_left
	var across := top_right - top_left
	var a := top_left + across * u0 + down * v0
	var b := top_left + across * u1 + down * v0
	var c := top_left + across * u1 + down * v1
	var d := top_left + across * u0 + down * v1
	canvas.draw_colored_polygon(PackedVector2Array([a, b, c, d]), color)

static func building(canvas: CanvasItem, base: Vector2, width: float, depth: float, height: float, color: Color, floors: int = 3) -> void:
	var faces := box(canvas, base, width, depth, height, color)
	var top: PackedVector2Array = faces.top
	var bottom: PackedVector2Array = faces.bottom
	var glass := Color("#b9d8d5")
	for floor_index in range(floors):
		var v0 := 0.12 + float(floor_index) / float(floors) * 0.78
		var v1 := v0 + 0.48 / float(floors)
		for column in range(3):
			var u0 := 0.12 + column * 0.29
			_face_patch(canvas, top[3], top[2], bottom[3], u0, v0, u0 + 0.16, v1, glass)
			_face_patch(canvas, top[2], top[1], bottom[2], u0, v0, u0 + 0.16, v1, glass.darkened(0.12))

static func computer(canvas: CanvasItem, base: Vector2, accent: Color) -> void:
	box(canvas, base + Vector2(0, 12), 64, 28, 8, Color("#536778"))
	box(canvas, base, 54, 18, 48, INK)
	var screen := PackedVector2Array([base + Vector2(-21, -43), base + Vector2(21, -34), base + Vector2(21, -8), base + Vector2(-21, -17)])
	canvas.draw_colored_polygon(screen, accent.darkened(0.35))
	canvas.draw_polyline(PackedVector2Array([screen[0], screen[1], screen[2], screen[3], screen[0]]), PAPER, 1.0, true)

static func person(canvas: CanvasItem, base: Vector2, shirt: Color, phase: float = 0.0) -> void:
	var shadow := diamond(base + Vector2(3, 4), 30, 14)
	canvas.draw_colored_polygon(shadow, Color(0.04, 0.07, 0.09, 0.25))
	var stride := sin(phase) * 3.0
	canvas.draw_line(base + Vector2(-4, -5), base + Vector2(-6 - stride, 10), INK, 5.0)
	canvas.draw_line(base + Vector2(4, -5), base + Vector2(6 + stride, 10), INK, 5.0)
	box(canvas, base + Vector2(0, -8), 25, 18, 27, shirt, false)
	canvas.draw_circle(base + Vector2(0, -49), 11, Color("#e6b98c"))
	canvas.draw_arc(base + Vector2(0, -52), 11, PI, TAU, 16, INK, 5.0, true)
	canvas.draw_circle(base + Vector2(-4, -48), 1.4, INK)
	canvas.draw_circle(base + Vector2(4, -48), 1.4, INK)

static func truck(canvas: CanvasItem, base: Vector2, color: Color) -> void:
	box(canvas, base, 145, 62, 52, color)
	box(canvas, base + Vector2(89, 4), 62, 54, 38, color.lightened(0.12))
	var glass := PackedVector2Array([base + Vector2(75, -29), base + Vector2(105, -18), base + Vector2(105, 0), base + Vector2(75, -8)])
	canvas.draw_colored_polygon(glass, Color("#b9d8d5"))
	for x in [-48.0, 76.0]:
		canvas.draw_circle(base + Vector2(x, 27), 14, INK)
		canvas.draw_circle(base + Vector2(x, 27), 6, Color("#536778"))

static func package(canvas: CanvasItem, base: Vector2, color: Color) -> void:
	box(canvas, base, 34, 25, 28, color)
	canvas.draw_line(base + Vector2(0, -42), base + Vector2(0, -14), color.lightened(0.45), 4.0, true)
