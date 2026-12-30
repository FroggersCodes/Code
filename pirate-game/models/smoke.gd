@tool
class_name Smoke
extends CPUParticles3D
## Smoke that keeps rising, for chimneys, volcanoes and burning ships.

var _rise := 1.0


## `size` is how wide a puff gets, in metres. `rise` is how fast it goes up.
static func make(size: float, rise: float, seconds: float, puffs: int, color: Color) -> Smoke:
	var smoke := Smoke.new()
	var shape := LowPoly.new(4)
	shape.ball(Vector3.ZERO, Vector3.ONE * size, Color.WHITE, 7, 0.14)
	smoke.mesh = shape.build()
	smoke.material_override = preload("res://models/smoke.tres")
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.amount = puffs
	smoke.lifetime = seconds
	smoke.preprocess = seconds
	smoke.direction = Vector3.UP
	smoke.spread = 7.0
	smoke._rise = rise
	smoke.add_to_group("smoke")
	smoke.blow(Vector2(0.8, 0.3))
	smoke.initial_velocity_min = rise * 0.8
	smoke.initial_velocity_max = rise * 1.2
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_curve = Curve.new()
	smoke.scale_amount_curve.add_point(Vector2(0.0, 0.22))
	smoke.scale_amount_curve.add_point(Vector2(1.0, 1.0))
	smoke.color_ramp = Gradient.new()
	smoke.color_ramp.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	smoke.color_ramp.colors = PackedColorArray([Color(color, 0.0), Color(color, 0.7), Color(color.lightened(0.35), 0.0)])
	return smoke


## Bends it over in the wind. The weather calls this.
func blow(wind: Vector2) -> void:
	gravity = Vector3(wind.x, 0.0, wind.y) * _rise * (0.6 / lifetime + 0.02)
