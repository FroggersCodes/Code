@tool
class_name Smoke
extends CPUParticles3D
## Smoke that keeps rising, for chimneys, volcanoes and burning ships.

const PUFF := preload("res://models/smoke.tres")
## Rolling fire. Its particles' colours aren't colours: see blaze.gdshader.
const BLAZE := preload("res://models/blaze.tres")

static var _square: QuadMesh

var _rise := 1.0


## `size` is how wide a puff gets, in metres. `rise` is how fast it goes up.
static func make(size: float, rise: float, seconds: float, puffs: int, tint: Color) -> Smoke:
	var smoke := Smoke.new()
	smoke.mesh = square()
	smoke.material_override = PUFF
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
	smoke.angle_min = -180.0
	smoke.angle_max = 180.0
	smoke.scale_amount_min = size * 1.1
	smoke.scale_amount_max = size * 1.7
	smoke.scale_amount_curve = Curve.new()
	smoke.scale_amount_curve.add_point(Vector2(0.0, 0.22))
	smoke.scale_amount_curve.add_point(Vector2(1.0, 1.0))
	smoke.color_ramp = Gradient.new()
	smoke.color_ramp.offsets = PackedFloat32Array([0.0, 0.14, 1.0])
	smoke.color_ramp.colors = PackedColorArray([Color(tint, 0.0), Color(tint, 0.62), Color(tint.lightened(0.3), 0.0)])
	return smoke


## The square that every puff is drawn on.
static func square() -> Mesh:
	if not _square:
		_square = QuadMesh.new()
	return _square


## Bends it over in the wind. The weather calls this.
func blow(wind: Vector2) -> void:
	gravity = Vector3(wind.x, 0.0, wind.y) * _rise * (0.6 / lifetime + 0.02)
