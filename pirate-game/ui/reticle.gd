class_name Reticle
extends Control
## The dot in the middle of the screen. When you're looking over the cannons it gets a ring
## that fills up as they reload, and turns gold when they can hit a ship.

const PAPER := Color("f7edd6")
const DARK := Color(0.045, 0.105, 0.135, 0.7)

var _loaded := 0.0
var _on_target := false


## `loaded` goes from 0 to 1. 0 hides the ring.
func show_aim(loaded: float, on_target: bool) -> void:
	if is_equal_approx(loaded, _loaded) and on_target == _on_target:
		return
	_loaded = loaded
	_on_target = on_target
	queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	draw_circle(middle, 3.2, DARK)
	draw_circle(middle, 2.2, PAPER)
	if _loaded <= 0.0:
		return
	var ready := _loaded >= 1.0
	var color := Color("ffcc54") if ready and _on_target else Color(PAPER, 0.85 if ready else 0.5)
	draw_arc(middle, 19.0, 0.0, TAU, 48, DARK, 6.0, true)
	draw_arc(middle, 19.0, -PI * 0.5, -PI * 0.5 + TAU * _loaded, 48, color, 3.0, true)
	if ready:
		for i in 4:
			var out := Vector2.from_angle(TAU * i / 4.0)
			draw_line(middle + out * 23.0, middle + out * 30.0, DARK, 5.0)
			draw_line(middle + out * 24.0, middle + out * 29.0, color, 2.5)
