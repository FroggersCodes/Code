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
	light.light_color = Color("ff8038")
	light.light_energy = 11.0
	light.omni_range = 48.0
	light.position.y = _surface + 6.0
	_add(light, "Glow")
	_add_embers()

	for i in 3:
		var angle := i * 2.1 + 0.4
		var away := POOL + 5.5
		var spot := Vector3(cos(angle) * away, 0.0, sin(angle) * away)
		spot.y = _ground(spot.x, spot.z)
		_hide_find(Find.Look.GEM, spot, angle).good = ruby

	var smoke := Smoke.make(26.0, 5.0, 22.0, 44, Color("575253"))
	smoke.position.y = _surface + 3.0
	smoke.material_override = Smoke.PUFF.duplicate()
	smoke.material_override.set_shader_parameter("fire", Vector3(5.5, 1.5, 0.25))
	smoke.material_override.set_shader_parameter("fire_height", global_position.y + _surface)
	_add(smoke, "Smoke")


## Glowing bits that get thrown up out of the lava.
func _add_embers() -> void:
	var dot := MeshMaker.new()
	dot.glow = 1.0
	dot.use(Surface.PLAIN, Color("ffa040")).ball(Vector3.ZERO, Vector3.ONE * 0.09, 5)
	var embers := CPUParticles3D.new()
	embers.mesh = dot.build()
	embers.amount = 46
	embers.lifetime = 4.2
	embers.lifetime_randomness = 0.5
	embers.direction = Vector3.UP
	embers.spread = 16.0
	embers.gravity = Vector3(0.4, -1.4, 0.2)
	embers.initial_velocity_min = 3.0
	embers.initial_velocity_max = 8.5
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(POOL * 0.6, 0.1, POOL * 0.6)
	embers.scale_amount_min = 0.4
	embers.scale_amount_curve = Curve.new()
	embers.scale_amount_curve.add_point(Vector2(0.0, 1.0))
	embers.scale_amount_curve.add_point(Vector2(1.0, 0.0))
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.visibility_range_end = 260.0
	embers.position.y = _surface
	_add(embers, "Embers")


## True if someone has their feet in the lava.
func burns(point: Vector3) -> bool:
	var spot := to_local(point)
	return Vector2(spot.x, spot.z).length() < POOL - 0.3 and absf(spot.y - _surface) < 0.6


func _ready() -> void:
	add_to_group("volcanoes")
