@tool
class_name Flag
extends Node3D
## A flag that streams out from its pole in the wind.

enum Emblem { SKULL, SKELETON, STRIPES }

const CLOTH := preload("res://ship/flag.tres")

static var _meshes: Dictionary[Vector2, ArrayMesh] = {}


static func make(size: Vector2, color: Color, emblem: Emblem, ink := Color("ece6d2"), tatters := 0.0) -> Flag:
	if not _meshes.has(size):
		_meshes[size] = RiggingMaker._weave(20, 5, size, Color(size.x, size.y, 0.0, 1.0), func(u: float, v: float) -> Vector3: return Vector3(0.0, -v * size.y, -u * size.x))
	var paint: ShaderMaterial = CLOTH.duplicate()
	paint.set_shader_parameter("dye", Vector3(color.r, color.g, color.b))
	paint.set_shader_parameter("ink", Vector3(ink.r, ink.g, ink.b))
	paint.set_shader_parameter("emblem", emblem)
	paint.set_shader_parameter("tatters", tatters)
	paint.set_shader_parameter("ship_luck", randf())
	var cloth := MeshInstance3D.new()
	cloth.mesh = _meshes[size]
	cloth.material_override = paint
	cloth.extra_cull_margin = size.x * 0.3
	var flag := Flag.new()
	flag.add_child(cloth)
	return flag


## Points it away from the wind. The direction is in the world, whichever way the pole faces.
func set_wind(wind: Vector2) -> void:
	if is_inside_tree():
		global_rotation = Vector3(0.0, atan2(-wind.x, -wind.y), 0.0)
