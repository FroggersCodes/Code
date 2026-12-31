@tool
class_name Fire
extends Node3D
## Flames, sparks and a flickering light, for torches and campfires.

const FLAME := preload("res://models/flame.gdshader")

static var _paints: Dictionary[Color, Array] = {} # a few of each colour, so that they don't all flicker together
static var _sparks: Dictionary[Color, Mesh] = {}

@export var size := 1.0
@export var color := Color("ff8c2a")
@export var has_light := true
## How bright its light is, and how far it reaches.
@export var strength := 1.0
@export var has_sparks := true

var _flames := Node3D.new()
var _light: OmniLight3D
var _time := randf() * 10.0


func _ready() -> void:
	add_to_group("fires")
	if not _paints.has(color):
		_paints[color] = []
		for i in 5:
			var paint := ShaderMaterial.new()
			paint.shader = FLAME
			paint.set_shader_parameter("color", color)
			paint.set_shader_parameter("cloud_map", preload("res://textures/clouds.webp"))
			paint.set_shader_parameter("luck", (i + randf()) / 5.0)
			_paints[color].append(paint)
	add_child(_flames)
	_flames.scale = Vector3.ONE * size
	for spot: Vector3 in [Vector3.ZERO] if size < 1.4 else [Vector3.ZERO, Vector3(0.34, 0.0, 0.1), Vector3(-0.3, 0.0, 0.2), Vector3(0.05, 0.0, -0.32)]:
		var flame := MeshInstance3D.new()
		var square := QuadMesh.new()
		square.size = Vector2(1.25, 1.5)
		square.center_offset.y = 0.72
		flame.mesh = square
		flame.material_override = _paints[color].pick_random()
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.extra_cull_margin = 1.0
		flame.position = spot
		flame.scale = Vector3.ONE * (1.0 - spot.length() * 0.8)
		_flames.add_child(flame)
	if has_sparks:
		_add_sparks()
	if has_light:
		_light = OmniLight3D.new()
		_light.light_color = color.lerp(Color("ffd9a0"), 0.55)
		_light.omni_range = 10.0 * size * strength
		_light.position.y = 0.8 * size
		add_child(_light)


func _add_sparks() -> void:
	if not _sparks.has(color):
		var dot := MeshMaker.new()
		dot.glow = 1.0
		dot.use(Surface.PLAIN, color.lightened(0.3)).ball(Vector3.ZERO, Vector3.ONE * 0.03, 5)
		_sparks[color] = dot.build()
	var sparks := CPUParticles3D.new()
	sparks.mesh = _sparks[color]
	sparks.amount = 7
	sparks.lifetime = 1.5
	sparks.direction = Vector3.UP
	sparks.spread = 14.0
	sparks.gravity = Vector3(0.25, 0.7, 0.1)
	sparks.initial_velocity_min = 0.6 * size
	sparks.initial_velocity_max = 1.7 * size
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.18 * size
	sparks.scale_amount_curve = Curve.new()
	sparks.scale_amount_curve.add_point(Vector2(0.0, 1.0))
	sparks.scale_amount_curve.add_point(Vector2(1.0, 0.0))
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.visibility_range_end = 70.0
	sparks.position.y = 0.5 * size
	add_child(sparks)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var flicker := 0.8 + 0.2 * sin(_time * 11.0) * sin(_time * 7.3)
	_flames.scale = Vector3(0.94 + 0.06 * flicker, 0.86 + flicker * 0.2, 1.0) * size
	if _light:
		_light.light_energy = 1.7 * strength * flicker * lerpf(0.3, 1.0, Weather.darkness)
