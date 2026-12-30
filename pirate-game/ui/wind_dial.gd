class_name WindDial
extends Control
## Your ship seen from above, with an arrow for the way the wind is blowing past it.

const PAPER := Color("f7edd6")
const DARK := Color(0.045, 0.105, 0.135, 0.8)

var _angle := 0.0 # of the wind from the bow, in radians. 0 blows the way you're going
var _tailwind := 0.0


func show_wind(wind: Vector2, ship: Ship, tailwind: float) -> void:
	var ahead := Vector2(ship.forward().x, ship.forward().z)
	_angle = ahead.angle_to(wind)
	_tailwind = tailwind
	queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	var out := middle.x - 1.0
	draw_circle(middle, out, DARK)
	draw_arc(middle, out, 0.0, TAU, 40, Color(PAPER, 0.5), 1.5, true)
	draw_colored_polygon([middle + Vector2(0, -11), middle + Vector2(5, -3), middle + Vector2(4.5, 10), middle + Vector2(-4.5, 10), middle + Vector2(-5, -3)], Color(PAPER, 0.55))
	var color := Hud.GOOD if _tailwind > 0.2 else Hud.BAD if _tailwind < -0.45 else Hud.GOLD
	var along := Vector2.UP.rotated(_angle)
	var side := along.orthogonal()
	var tip := middle + along * (out - 4.0)
	draw_line(middle - along * (out - 5.0), tip - along * 7.0, color, 3.0, true)
	draw_colored_polygon([tip, tip - along * 11.0 + side * 6.5, tip - along * 11.0 - side * 6.5], color)
