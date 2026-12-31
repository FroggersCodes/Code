@tool
class_name Skulls
extends Control
## A row of five little skulls that shows a threat level.

const DARK := Color(0.045, 0.105, 0.135)

@export_range(0, 5) var level := 1:
	set(value):
		if level != value:
			level = value
			queue_redraw()

static var _outline := PackedVector2Array()


func _draw() -> void:
	draw_row(self, Vector2(0.0, size.y * 0.5), size.y, level, Threat.color(level), DARK)


## Draws the row on anything, starting from the middle of its left side.
static func draw_row(canvas: CanvasItem, at: Vector2, high: float, how_many: int, color: Color, hole: Color) -> void:
	for i in Threat.HIGHEST:
		_draw_skull(canvas, at + Vector2((i + 0.5) * high * 1.05, 0.0), high * 0.48, color if i < how_many else Color(color, 0.0), hole)


## Without a colour it's only an outline.
static func _draw_skull(canvas: CanvasItem, middle: Vector2, big: float, color: Color, hole: Color) -> void:
	if _outline.is_empty():
		for i in 15:
			var angle := lerpf(PI * 0.95, PI * 2.05, i / 14.0)
			_outline.append(Vector2(cos(angle) * 0.95, sin(angle) * 0.88 - 0.1))
		_outline.append_array([Vector2(0.84, 0.4), Vector2(0.56, 0.56), Vector2(0.5, 0.96), Vector2(-0.5, 0.96), Vector2(-0.56, 0.56), Vector2(-0.84, 0.4)])
	var points := PackedVector2Array()
	for point in _outline:
		points.append(middle + point * big)
	points.append(points[0])
	if color.a == 0.0:
		canvas.draw_polyline(points, Color(color, 0.4), 1.2, true)
		return
	canvas.draw_colored_polygon(points, color)
	canvas.draw_polyline(points, color, 1.0, true)
	for side: float in [-1.0, 1.0]:
		canvas.draw_circle(middle + Vector2(0.38 * side, 0.06) * big, 0.25 * big, hole, true, -1.0, true)
		canvas.draw_line(middle + Vector2(0.17 * side, 0.7) * big, middle + Vector2(0.17 * side, 0.96) * big, hole, 0.09 * big, true)
	canvas.draw_colored_polygon([middle + Vector2(0.0, 0.28) * big, middle + Vector2(0.12, 0.5) * big, middle + Vector2(-0.12, 0.5) * big], hole)
