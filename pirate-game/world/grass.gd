class_name Grass
extends Node3D
## Grass around whoever is looking. There's only ever one patch of it: as you walk, tufts that
## fall behind reappear in front. The shader puts each one on the ground. The ones by your feet
## have more blades than the rest.

const REACH := 42.0 # metres in each direction
const CLOSE := 15.0 # how far the detailed ones go
const TUFTS := 3.7 # on every square metre

## How much of it to draw, from 0 to 1.
var amount := 1.0:
	set(value):
		amount = value
		for patch in _patches:
			patch.multimesh.visible_instance_count = int(patch.multimesh.instance_count * amount)

var _island: Island
var _materials: Array[ShaderMaterial] = []
var _patches: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	_sow(CLOSE, 7, 0.0)
	_sow(REACH, 4, CLOSE)


## Keeps the grass around a point, on the island that's closest.
func follow(eye: Vector3, island: Island) -> void:
	visible = island.turf != null and World.flat_distance(eye, island.position) < island.radius * 1.4 + REACH and eye.y < 60.0
	if not visible:
		return
	if island != _island:
		_island = island
		_tell("turf", island.turf)
		_tell("turf_width", island.grid_width())
		_tell("to_island", Projection(island.global_transform.affine_inverse()))
		_tell("grass", Vector3(island.grass.r, island.grass.g, island.grass.b))
	position = Vector3(eye.x, 0.0, eye.z)
	_tell("middle", Vector2(eye.x, eye.z))


func _tell(what: String, value: Variant) -> void:
	for material in _materials:
		material.set_shader_parameter(what, value)


## Makes one patch. `hole` is how much of the middle to leave for the patch inside it.
func _sow(reach: float, blades: int, hole: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/grass.gdshader")
	material.set_shader_parameter("reach", reach)
	material.set_shader_parameter("hole", hole)
	_materials.append(material)
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _draw_tuft(blades, hole > 0.0)
	many.instance_count = int(reach * reach * 4.0 * TUFTS)
	for i in many.instance_count:
		var spot := Vector3(random.randf_range(-reach, reach), 0.0, random.randf_range(-reach, reach))
		var turned := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(0.7, 1.3))
		many.set_instance_transform(i, Transform3D(turned, spot))
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = many
	patch.material_override = material
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.custom_aabb = AABB(Vector3(-reach, -100.0, -reach), Vector3(reach, 100.0, reach) * 2.0)
	_patches.append(patch)
	add_child(patch)


## Simple blades are a single triangle, and a bit wider to make up for there being fewer.
func _draw_tuft(blades: int, is_simple: bool) -> ArrayMesh:
	var tuft := MeshMaker.new(3)
	for i in blades:
		var angle := i * 2.4
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var base := out * tuft.random.randf_range(0.02, 0.17)
		var tall := tuft.random.randf_range(0.2, 0.42)
		var bend := out * tall * tuft.random.randf_range(0.25, 0.7)
		var side := out.rotated(Vector3.UP, PI * 0.5 + tuft.random.randf_range(-0.7, 0.7)) * 0.017
		var middle := base + Vector3.UP * tall * 0.6 + bend * 0.35
		var tip := base + Vector3.UP * tall + bend
		if is_simple:
			tuft.triangle(base - side * 1.9, base + side * 1.9, tip)
			continue
		tuft.quad(base - side, base + side, middle + side * 0.75, middle - side * 0.75)
		tuft.triangle(middle - side * 0.75, middle + side * 0.75, tip)
	return tuft.build(null, null)
