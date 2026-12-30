class_name Grass
extends MultiMeshInstance3D
## Grass around whoever is looking. There's only ever one patch of it: as you walk, tufts that
## fall behind reappear in front. The shader puts each one on the ground.

const REACH := 42.0 # metres in each direction
const TUFTS := 26000

var _island: Island
var _material := ShaderMaterial.new()


func _ready() -> void:
	_material.shader = preload("res://world/grass.gdshader")
	_material.set_shader_parameter("reach", REACH)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-REACH, -100.0, -REACH), Vector3(REACH, 100.0, REACH) * 2.0)
	var random := RandomNumberGenerator.new()
	random.seed = 5
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _draw_tuft()
	multimesh.instance_count = TUFTS
	for i in TUFTS:
		var spot := Vector3(random.randf_range(-REACH, REACH), 0.0, random.randf_range(-REACH, REACH))
		var turned := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(0.7, 1.3))
		multimesh.set_instance_transform(i, Transform3D(turned, spot))


## Keeps the grass around a point, on the island that's closest.
func follow(eye: Vector3, island: Island) -> void:
	visible = island.turf != null and World.flat_distance(eye, island.position) < island.radius * 1.4 + REACH and eye.y < 60.0
	if not visible:
		return
	if island != _island:
		_island = island
		_material.set_shader_parameter("turf", island.turf)
		_material.set_shader_parameter("turf_width", island.grid_width())
		_material.set_shader_parameter("to_island", Projection(island.global_transform.affine_inverse()))
		_material.set_shader_parameter("grass", Vector3(island.grass.r, island.grass.g, island.grass.b))
	position = Vector3(eye.x, 0.0, eye.z)
	_material.set_shader_parameter("middle", Vector2(eye.x, eye.z))


func _draw_tuft() -> ArrayMesh:
	var tuft := MeshMaker.new(3)
	const BLADES := 7
	for i in BLADES:
		var angle := i * 2.4
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var base := out * tuft.random.randf_range(0.02, 0.17)
		var tall := tuft.random.randf_range(0.2, 0.42)
		var bend := out * tall * tuft.random.randf_range(0.25, 0.7)
		var side := out.rotated(Vector3.UP, PI * 0.5 + tuft.random.randf_range(-0.7, 0.7)) * 0.017
		var middle := base + Vector3.UP * tall * 0.6 + bend * 0.35
		var tip := base + Vector3.UP * tall + bend
		tuft.quad(base - side, base + side, middle + side * 0.75, middle - side * 0.75)
		tuft.triangle(middle - side * 0.75, middle + side * 0.75, tip)
	return tuft.build(null, null)
