class_name Clouds
extends Node3D
## Low-poly clouds that drift with the wind. They stay around whoever is looking, so you can
## never sail out from under them.

const SPREAD := 2300.0 # metres they reach in each direction
const SHAPES := 4
const EACH := 11 # clouds of each shape
const DRIFT := 5.0 # metres per second, for a wind of 1

var _many: Array[MultiMesh] = []
var _spots: Array[Vector4] = [] # x, z, height, and how cloudy it has to be before it shows
var _sizes: Array[float] = []
var _drifted := Vector2.ZERO
var _material := ShaderMaterial.new()


func _ready() -> void:
	_material.shader = preload("res://sky/cloud.gdshader")
	var random := RandomNumberGenerator.new()
	random.seed = 11
	for shape in SHAPES:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _draw_cloud(shape)
		many.instance_count = EACH
		_many.append(many)
		var clouds := MultiMeshInstance3D.new()
		clouds.multimesh = many
		clouds.material_override = _material
		clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		clouds.custom_aabb = AABB(Vector3.ONE * -SPREAD * 1.2, Vector3.ONE * SPREAD * 2.4)
		add_child(clouds)
	for i in SHAPES * EACH:
		_spots.append(Vector4(random.randf_range(-SPREAD, SPREAD), random.randf_range(-SPREAD, SPREAD),
				random.randf_range(170.0, 300.0), float(i) / (SHAPES * EACH)))
		_sizes.append(random.randf_range(0.65, 1.5))


## `cover` goes from 0 for a clear sky to 1 for a storm.
func update(eye: Vector3, wind: Vector2, cover: float, delta: float) -> void:
	_drifted += wind * DRIFT * delta
	position = Vector3(eye.x, 0.0, eye.z)
	for i in _spots.size():
		var spot := _spots[i]
		var x := fposmod(spot.x + _drifted.x - eye.x + SPREAD, SPREAD * 2.0) - SPREAD
		var z := fposmod(spot.y + _drifted.y - eye.z + SPREAD, SPREAD * 2.0) - SPREAD
		# They grow in at the edges instead of popping into view.
		var size := _sizes[i] * lerpf(0.8, 1.7, cover) * smoothstep(SPREAD, SPREAD * 0.82, Vector2(x, z).length())
		size *= smoothstep(spot.w - 0.12, spot.w + 0.12, cover * 1.25)
		var turned := Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * maxf(size, 0.001))
		_many[i % SHAPES].set_instance_transform(i / SHAPES, Transform3D(turned, Vector3(x, spot.z * lerpf(1.0, 0.8, cover), z)))


func paint(lit: Color, shade: Color, haze: Color, to_light: Vector3) -> void:
	_material.set_shader_parameter("lit_color", lit)
	_material.set_shader_parameter("shade_color", shade)
	_material.set_shader_parameter("haze_color", haze)
	_material.set_shader_parameter("to_light", to_light)


func _draw_cloud(shape: int) -> Mesh:
	var cloud := LowPoly.new(shape + 20)
	var lumps := 6 + shape
	for i in lumps:
		var along := lerpf(-1.0, 1.0, (i + 0.5) / lumps)
		var size := (1.0 - 0.62 * absf(along)) * cloud.random.randf_range(0.8, 1.15)
		var middle := Vector3(along * 72.0, cloud.random.randf_range(0.0, 8.0), cloud.random.randf_range(-20.0, 20.0))
		cloud.ball(middle, Vector3(78.0, 56.0, 66.0) * size, Color.WHITE, 8, 0.1)
	return cloud.build()
