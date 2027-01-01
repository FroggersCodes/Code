class_name PaperScreen
extends Control
## Something written on an old piece of paper: the sea chart, the map of the dungeon, or the list of
## what you brought out of it. The game waits while you read, if you're alone. E, M or Esc puts it away.
##
## The scene needs a Page for the paper and a Marks on top of it for the ink.

signal closed

const INK := Color("4a3420")
const FAINT := Color(0.29, 0.2, 0.125, 0.4)
const RED := Color("b3261e")
const BLUE := Color("1f5f8a")
const PAPER := Color("e6d2a2")

@onready var _page: Control = %Page
@onready var _marks: Control = %Marks # everything drawn on top


func _ready() -> void:
	_page.draw.connect(_draw_paper)
	_marks.draw.connect(_draw_marks)


func _unfold() -> void:
	get_tree().paused = not Party.together # friends don't have to wait for you
	show()
	_marks.queue_redraw()


func close() -> void:
	hide()
	get_tree().paused = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("map") or event.is_action_pressed("pause") or event.is_action_pressed("use")):
		get_viewport().set_input_as_handled()
		close()


## The ink. Each kind of page has its own.
func _draw_marks() -> void:
	pass


func _draw_paper() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 12
	var page := _page.size
	var edge := PackedVector2Array()
	for side in 4: # torn edges
		var from: Vector2 = [Vector2.ZERO, Vector2(page.x, 0), page, Vector2(0, page.y)][side]
		var to: Vector2 = [Vector2(page.x, 0), page, Vector2(0, page.y), Vector2.ZERO][side]
		var steps := int(from.distance_to(to) / 26.0)
		for i in steps:
			edge.append(from.lerp(to, float(i) / steps) + Vector2(random.randf_range(-4, 4), random.randf_range(-4, 4)))
	_page.draw_colored_polygon(edge, PAPER)
	_page.draw_polyline(edge + PackedVector2Array([edge[0]]), Color("a98a54"), 5.0, true)
	for i in 26: # stains
		_page.draw_circle(Vector2(random.randf_range(60, page.x - 60), random.randf_range(60, page.y - 60)),
				random.randf_range(8, 55), Color(0.55, 0.4, 0.2, 0.035))


# --- Drawing --------------------------------------------------------------------------

func _draw_cross(at: Vector2, reach: float, width: float, color := RED) -> void:
	_marks.draw_line(at + Vector2(-reach, -reach), at + Vector2(reach, reach), color, width, true)
	_marks.draw_line(at + Vector2(reach, -reach), at + Vector2(-reach, reach), color, width, true)


## Points the way you're facing. `bearing` is in degrees, clockwise from up.
func _draw_arrow(at: Vector2, reach: float, bearing: float) -> void:
	var shape := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, -1), Vector2(0.62, 0.8), Vector2(0, 0.4), Vector2(-0.62, 0.8)]:
		shape.append(at + (corner * reach).rotated(deg_to_rad(bearing)))
	_marks.draw_colored_polygon(shape, BLUE)
	_marks.draw_polyline(shape + PackedVector2Array([shape[0]]), Color("f7edd6"), 1.5, true)


func _draw_house(at: Vector2) -> void:
	_marks.draw_colored_polygon([at + Vector2(-6, 4), at + Vector2(-6, -2), at + Vector2(0, -8), at + Vector2(6, -2), at + Vector2(6, 4)], RED)


func _write(text: String, at: Vector2, font_size: int, color := INK) -> void:
	_marks.draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _write_middle(text: String, at: Vector2, font_size: int, color := INK) -> void:
	_write(text, at - Vector2(_width(text, font_size) * 0.5, 0), font_size, color)


func _write_right(text: String, at: Vector2, font_size: int, color := INK) -> void:
	_write(text, at - Vector2(_width(text, font_size), 0), font_size, color)


## Several lines, if they're needed. Returns how high they were.
func _write_lines(text: String, at: Vector2, width: float, font_size: int, color := INK) -> float:
	var font := get_theme_default_font()
	_marks.draw_multiline_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1, color)
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y


## The biggest size up to `largest` that fits on one line.
func _size_for(text: String, width: float, largest: int) -> int:
	while largest > 8 and _width(text, largest) > width:
		largest -= 1
	return largest


func _width(text: String, font_size: int) -> float:
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
