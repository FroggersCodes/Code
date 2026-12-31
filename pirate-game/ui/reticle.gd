class_name Reticle
extends Control
## The dot in the middle of the screen. When you're looking over the cannons it gets a ring
## that fills up as they reload, and turns gold when they can hit a ship.

const PAPER := Color("f7edd6")
const DARK := Color(0.045, 0.105, 0.135, 0.7)
const EMPTY := Color("ff7a5c")

var _loaded := 0.0
var _on_target := false
var _balls := -1
var _hit := 0.0 # above 0 just after you've hit someone


func _process(delta: float) -> void:
	if _hit > 0.0:
		_hit = maxf(_hit - delta * 5.0, 0.0)
		queue_redraw()


## Four little ticks to show that you hit something.
func mark_hit() -> void:
	_hit = 1.0
	queue_redraw()


## `loaded` goes from 0 to 1, and 0 hides the ring. `balls` is how many you've got left to fire.
## Leave it at -1 if you never run out.
func show_aim(loaded: float, on_target := false, balls := -1) -> void:
	if is_equal_approx(loaded, _loaded) and on_target == _on_target and balls == _balls:
		return
	_loaded = loaded
	_on_target = on_target
	_balls = balls
	queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	draw_circle(middle, 3.2, DARK)
	draw_circle(middle, 2.2, PAPER)
	if _hit > 0.0:
		for i in 4:
			var out := Vector2.from_angle(TAU * (i + 0.5) / 4.0)
			draw_line(middle + out * 7.0, middle + out * 15.0, Color(DARK, 0.7 * _hit), 4.0)
			draw_line(middle + out * 7.5, middle + out * 14.5, Color(PAPER, _hit), 2.0)
	if _loaded <= 0.0:
		return
	var is_ready := _loaded >= 1.0 and _balls != 0
	var color := Color("ffcc54") if is_ready and _on_target else Color(PAPER, 0.85 if is_ready else 0.5)
	if _balls >= 0:
		var font := get_theme_default_font()
		var text := str(_balls)
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var at := middle + Vector2(-wide * 0.5, 50.0)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, DARK)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER if _balls > 0 else EMPTY)
	draw_arc(middle, 19.0, 0.0, TAU, 48, DARK, 6.0, true)
	draw_arc(middle, 19.0, -PI * 0.5, -PI * 0.5 + TAU * _loaded, 48, color, 3.0, true)
	if is_ready:
		for i in 4:
			var out := Vector2.from_angle(TAU * i / 4.0)
			draw_line(middle + out * 23.0, middle + out * 30.0, DARK, 5.0)
			draw_line(middle + out * 24.0, middle + out * 29.0, color, 2.5)
