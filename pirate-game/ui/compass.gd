class_name Compass
extends Control
## The strip at the top that shows which way you're facing and where things are.

enum Kind { VILLAGE, TREASURE, SHIP, SKELETON, LOOT, SUPPLY, FRIEND, QUEST }

const VIEW := 130.0 # degrees shown across the strip
const PAPER := Color("f7edd6")
const COLORS: Dictionary[Kind, Color] = {
	Kind.VILLAGE: Color("ffcc54"),
	Kind.TREASURE: Color("ff6b52"),
	Kind.SHIP: Color("8fd8ff"),
	Kind.SKELETON: Color("5dffb0"),
	Kind.LOOT: Color("e8c08a"),
	Kind.SUPPLY: Color("e8c08a"),
	Kind.FRIEND: Color("ffffff"),
	Kind.QUEST: Color("ffe08a"),
}
const POINTS: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

var _bearing := 0.0 # degrees clockwise from north
var _marks: Array[Dictionary] = []


## Each mark needs "at" (a place in the world), "kind" and "label". The label can be empty.
func point(from: Vector3, bearing: float, marks: Array[Dictionary]) -> void:
	_bearing = bearing
	_marks = marks
	for mark in _marks:
		var to: Vector3 = mark.at - from
		mark.away = Vector2(to.x, to.z).length()
		mark.offset = angle_difference(deg_to_rad(bearing), atan2(to.x, -to.z))
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	draw_style_box(get_theme_stylebox("panel", "Compass"), Rect2(0.0, 0.0, size.x, 34.0))
	for degrees in range(0, 360, 15):
		var x := _x(deg_to_rad(angle_difference_degrees(_bearing, degrees)))
		if x < 10.0 or x > size.x - 10.0:
			continue
		if degrees % 45 == 0:
			@warning_ignore("integer_division")
			var letter := POINTS[degrees / 45]
			var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			draw_string(font, Vector2(x - width * 0.5, 23.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PAPER)
		else:
			draw_line(Vector2(x, 13.0), Vector2(x, 21.0), Color(PAPER, 0.45), 1.5)
	draw_colored_polygon([Vector2(size.x * 0.5 - 6, 0), Vector2(size.x * 0.5 + 6, 0), Vector2(size.x * 0.5, 8)], PAPER)

	# Only the mark you're facing gets a label, so they never overlap.
	var facing: Dictionary = {}
	for mark in _marks:
		_draw_mark(mark.kind, Vector2(clampf(_x(mark.offset), 8.0, size.x - 8.0), 46.0))
		if mark.label != "" and absf(mark.offset) < 0.16 and (facing.is_empty() or absf(mark.offset) < absf(facing.offset)):
			facing = mark
	if not facing.is_empty():
		var text: String = facing.label
		if facing.away >= 5.0:
			text += "  %d m" % (roundi(facing.away / 10.0) * 10)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var where := Vector2(clampf(_x(facing.offset) - width * 0.5, 0.0, size.x - width), 76.0)
		draw_style_box(get_theme_stylebox("panel", "Compass"), Rect2(where - Vector2(9.0, 17.0), Vector2(width + 18.0, 24.0)))
		draw_string(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COLORS[facing.kind])


static func angle_difference_degrees(from: float, to: float) -> float:
	return rad_to_deg(angle_difference(deg_to_rad(from), deg_to_rad(to)))


func _x(offset: float) -> float:
	return size.x * (0.5 + rad_to_deg(offset) / VIEW)


func _draw_mark(kind: Kind, at: Vector2) -> void:
	var color := COLORS[kind]
	var dark := Color(0.045, 0.105, 0.135, 0.9)
	match kind:
		Kind.VILLAGE: # a little house
			var house := PackedVector2Array([at + Vector2(-7, 7), at + Vector2(-7, -1), at + Vector2(0, -8), at + Vector2(7, -1), at + Vector2(7, 7)])
			draw_colored_polygon(house, color)
			draw_polyline(house + PackedVector2Array([house[0]]), dark, 1.5)
		Kind.TREASURE: # X marks the spot
			for pen: Array in [[dark, 7.0], [color, 4.0]]:
				draw_line(at + Vector2(-6, -6), at + Vector2(6, 6), pen[0], pen[1])
				draw_line(at + Vector2(6, -6), at + Vector2(-6, 6), pen[0], pen[1])
		Kind.SHIP: # a sail and a hull
			draw_colored_polygon([at + Vector2(0, -9), at + Vector2(7, 1), at + Vector2(0, 1)], color)
			draw_colored_polygon([at + Vector2(-8, 3), at + Vector2(8, 3), at + Vector2(5, 8), at + Vector2(-5, 8)], color)
		Kind.LOOT: # a crate
			draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), color)
			draw_line(at + Vector2(-4, -4), at + Vector2(4, 4), dark, 1.5)
			draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), dark, false, 1.5)
		Kind.SUPPLY: # a little stack
			for ball: Vector2 in [Vector2(-3.6, 3.0), Vector2(3.6, 3.0), Vector2(0.0, -3.2)]:
				draw_circle(at + ball, 4.4, dark)
				draw_circle(at + ball, 3.3, color)
		Kind.FRIEND: # a head and shoulders
			draw_circle(at + Vector2(0, -4), 5.4, dark)
			draw_colored_polygon([at + Vector2(-8.4, 9.4), at + Vector2(-5.4, 0.8), at + Vector2(5.4, 0.8), at + Vector2(8.4, 9.4)], dark)
			draw_circle(at + Vector2(0, -4), 4.0, color)
			draw_colored_polygon([at + Vector2(-6.6, 8.0), at + Vector2(-4.4, 2.0), at + Vector2(4.4, 2.0), at + Vector2(6.6, 8.0)], color)
		Kind.QUEST: # a star
			var star := PackedVector2Array()
			for i in 11:
				star.append(at + Vector2.UP.rotated(TAU * i / 10.0) * (9.5 if i % 2 == 0 else 4.4))
			draw_colored_polygon(star.slice(0, 10), color)
			draw_polyline(star, dark, 1.5, true)
		Kind.SKELETON:
			draw_circle(at + Vector2(0, -2), 6.5, color)
			draw_rect(Rect2(at + Vector2(-3.5, 2), Vector2(7, 5)), color)
			draw_circle(at + Vector2(-2.6, -2), 1.8, dark)
			draw_circle(at + Vector2(2.6, -2), 1.8, dark)
