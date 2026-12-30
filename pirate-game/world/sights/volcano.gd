@tool
class_name Volcano
extends Sight
## Lava, smoke and rubies in the crater. Goes in the middle of an island with crater turned on.

@export var ruby: Good

const LAVA := preload("res://world/sights/lava.gdshader")
const POOL := 7.5

var _surface := 0.0


func _build() -> void:
	_surface = _ground(POOL * 0.85, 0.0)
	var pool := CylinderMesh.new()
	pool.top_radius = POOL
	pool.bottom_radius = POOL
	pool.height = 0.1
	pool.radial_segments = 24
	var lava := MeshInstance3D.new()
	lava.mesh = pool
	lava.material_override = ShaderMaterial.new()
	lava.material_override.shader = LAVA
	lava.position.y = _surface
	_add(lava, "Lava")
	var light := OmniLight3D.new()
	light.light_color = Color("ff6a2a")
	light.light_energy = 3.0
	light.omni_range = 30.0
	light.position.y = _surface + 5.0
	_add(light, "Glow")

	for i in 3:
		var angle := i * 2.1 + 0.4
		var away := POOL + 5.5
		var spot := Vector3(cos(angle) * away, 0.0, sin(angle) * away)
		spot.y = _ground(spot.x, spot.z)
		_hide_find(Find.Look.GEM, spot, angle).good = ruby

	var puff := LowPoly.new(4)
	puff.ball(Vector3.ZERO, Vector3.ONE * 10.0, Color.WHITE, 8, 0.14)
	var smoke := CPUParticles3D.new()
	smoke.mesh = puff.build()
	smoke.material_override = preload("res://world/sights/smoke.tres")
	smoke.amount = 44
	smoke.lifetime = 22.0
	smoke.preprocess = 22.0
	smoke.direction = Vector3(0.25, 1.0, 0.1)
	smoke.spread = 6.0
	smoke.gravity = Vector3(0.12, 0.0, 0.04)
	smoke.initial_velocity_min = 4.0
	smoke.initial_velocity_max = 6.0
	smoke.angle_max = 360.0
	smoke.scale_amount_curve = Curve.new()
	smoke.scale_amount_curve.add_point(Vector2(0.0, 0.3))
	smoke.scale_amount_curve.add_point(Vector2(1.0, 1.0))
	smoke.scale_amount_max = 2.6
	smoke.color_ramp = Gradient.new()
	smoke.color_ramp.colors = PackedColorArray([Color(0.5, 0.25, 0.16, 0.0), Color(0.36, 0.33, 0.33, 0.75), Color(0.6, 0.6, 0.62, 0.0)])
	smoke.color_ramp.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	smoke.position.y = _surface + 3.0
	_add(smoke, "Smoke")


## True if someone has their feet in the lava.
func burns(point: Vector3) -> bool:
	var spot := to_local(point)
	return Vector2(spot.x, spot.z).length() < POOL - 0.3 and absf(spot.y - _surface) < 0.6


func _ready() -> void:
	add_to_group("volcanoes")
