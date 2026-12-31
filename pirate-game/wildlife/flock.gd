class_name Flock
extends MultiMeshInstance3D
## Birds circling over a place. The shader does the flying. They roost when it gets dark.

enum Kind { GULL, PARROT }

const PARROTS: Array[Color] = [Color("d8402f"), Color("2f86c9"), Color("3fa04a"), Color("e5b02e")]

var kind := Kind.GULL

var _reach := 10.0
var _height := 10.0
var _time := randf() * 100.0
var _scattering := false
var _scattered := 0.0
var _awake := 1.0
var _material := ShaderMaterial.new()


## `reach` is how wide they circle and `height` how high up, in metres.
static func make(count: int, reach: float, height: float, of_kind := Kind.GULL) -> Flock:
	var flock := Flock.new()
	flock.kind = of_kind
	flock._reach = reach
	flock._height = height
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	var bird := MeshMaker.new()
	AnimalMaker.bird(bird, of_kind == Kind.GULL)
	many.mesh = bird.build()
	many.instance_count = count
	for i in count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_color(i, PARROTS.pick_random() if of_kind == Kind.PARROT else Color.WHITE)
		var pace := randf_range(5.5, 7.5) / reach # metres per second into turns per second
		many.set_instance_custom_data(i, Color(randf(), reach * randf_range(0.6, 1.25), height * randf_range(0.75, 1.3), pace))
	flock.multimesh = many
	flock.custom_aabb = AABB(Vector3(-reach - 40.0, 0.0, -reach - 40.0), Vector3(reach * 2.0 + 80.0, height * 1.5 + 40.0, reach * 2.0 + 80.0))
	return flock


func _ready() -> void:
	add_to_group("flocks")
	_material.shader = preload("res://wildlife/flock.gdshader")
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_time += delta
	_awake = move_toward(_awake, 0.0 if Weather.darkness > 0.7 else 1.0, delta * 0.4)
	if _scattering:
		_scattered += delta * 0.5
		if _scattered >= 1.6:
			queue_free()
	visible = _awake > 0.0
	_material.set_shader_parameter("seconds", _time)
	_material.set_shader_parameter("scattered", _scattered)
	_material.set_shader_parameter("awake", _awake * clampf((1.6 - _scattered) * 3.0, 0.0, 1.0))


## Where one of them might be calling from.
func somewhere_up_there() -> Vector3:
	return global_position + Vector3(randf_range(-_reach, _reach), _height, randf_range(-_reach, _reach))


## They fly up and away, and don't come back.
func scatter() -> void:
	_scattering = true
