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
	many.mesh = _draw_bird(of_kind)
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


## White paint gets coloured in by each bird, which is how parrots get their colours.
static func _draw_bird(kind: Kind) -> Mesh:
	var bird := LowPoly.new()
	var paint := Color("f4f4f0") if kind == Kind.GULL else Color.WHITE
	var tips := Color("8f979c") if kind == Kind.GULL else Color(0.55, 0.6, 0.75)
	var beak := Color("e8a33a") if kind == Kind.GULL else Color("2b2b2b")
	bird.spar(Vector3(0, 0, -0.42), Vector3(0, 0, 0.05), 0.07, 0.13, paint, 6)
	bird.spar(Vector3(0, 0, 0.05), Vector3(0, 0.02, 0.5), 0.13, 0.03, paint, 6)
	bird.spar(Vector3(0, -0.01, -0.62), Vector3(0, 0, -0.42), 0.0, 0.05, beak, 4)
	bird.triangle(Vector3(0, 0.02, 0.35), Vector3(-0.16, 0.03, 0.75), Vector3(0.16, 0.03, 0.75), paint.darkened(0.06), Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var root_front := Vector3(0.08 * side, 0.04, -0.2)
		var root_back := Vector3(0.08 * side, 0.04, 0.16)
		var bend_front := Vector3(0.62 * side, 0.04, -0.3)
		var bend_back := Vector3(0.62 * side, 0.04, 0.08)
		var tip := Vector3(1.3 * side, 0.04, 0.08)
		bird.triangle(root_front, bend_front, bend_back, paint, Vector3.UP)
		bird.triangle(root_front, bend_back, root_back, paint, Vector3.UP)
		bird.triangle(bend_front, tip, bend_back, tips, Vector3.UP)
	return bird.build()
