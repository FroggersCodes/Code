class_name Shockwave
extends MeshInstance3D
## A ring of fire that runs out along the floor. Jump over it!

signal caught_you(where: Vector3)

const SPEED := 9.5 # metres a second
const GATHER := 0.32 # seconds before it runs, so jumping when the hammer lands is always soon enough
const START := 0.6 # how big it is by then
const SIDES := 64
const SHADER := preload("res://combat/shockwave.gdshader")

static var _ring: ArrayMesh
static var _paint: ShaderMaterial

var reach := 15.0

var _wait := GATHER
var _grown := START
var _player: Player
var _has_hit := false


static func make(player: Player, where: Vector3, how_far := 15.0) -> Shockwave:
	var wave := Shockwave.new()
	wave._player = player
	wave.position = where
	wave.reach = how_far
	return wave


func _ready() -> void:
	if not _ring:
		_ring = _draw()
		_paint = ShaderMaterial.new()
		_paint.shader = SHADER
		_paint.set_shader_parameter("cloud_map", preload("res://textures/clouds.webp"))
	mesh = _ring
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-reach, -0.5, -reach), Vector3(reach * 2.0, 3.0, reach * 2.0))
	_show()


## A strip that the shader stretches into a ring: how far round goes in UV.x, and how high in UV.y.
static func _draw() -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var corners := PackedInt32Array()
	for i in SIDES + 1:
		for j in 3:
			var angle := TAU * i / SIDES
			points.append(Vector3(cos(angle), j * 0.5, sin(angle)))
			uvs.append(Vector2(float(i) / SIDES, j * 0.5))
			if i > 0 and j > 0:
				var here := i * 3 + j
				corners.append_array(PackedInt32Array([here, here - 1, here - 3, here - 1, here - 4, here - 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = corners
	var strip := ArrayMesh.new()
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return strip


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		_show()
		return
	var before := _grown
	_grown += SPEED * delta
	_show()
	var to := _player.global_position - global_position
	var away := Vector2(to.x, to.z).length()
	if not _has_hit and away > before - 0.35 and away < _grown + 0.25 and to.y > -0.6 and to.y < 0.45:
		_has_hit = true
		caught_you.emit(global_position)
	if _grown > reach:
		queue_free()


func _show() -> void:
	var ready_now := 1.0 - maxf(_wait, 0.0) / GATHER
	set_instance_shader_parameter("grown", _grown * lerpf(0.25, 1.0, ready_now))
	set_instance_shader_parameter("left", smoothstep(reach, reach * 0.7, _grown) * ready_now)


## Seconds until it gets to somewhere this far from the middle. Less than 0 once it's gone past.
func seconds_to(away: float) -> float:
	return maxf(_wait, 0.0) + (away - _grown) / SPEED
