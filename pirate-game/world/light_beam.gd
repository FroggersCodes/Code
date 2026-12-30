@tool
class_name LightBeam
extends MeshInstance3D
## The turning beam of a lighthouse. You only see it when it's dark.

const LENGTH := 210.0
const TURN := 0.42 # radians per second

var _material := ShaderMaterial.new()


func _ready() -> void:
	_material.shader = preload("res://world/light_beam.gdshader")
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 50.0
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for way: float in [-1.0, 1.0]:
		var near := Vector3.BACK * way * 1.0
		var far := Vector3.BACK * way * LENGTH
		for corner: Array in [[near, -0.8, 0.0], [near, 0.8, 0.0], [far, 15.0, 1.0], [near, -0.8, 0.0], [far, 15.0, 1.0], [far, -15.0, 1.0]]:
			surface.set_uv(Vector2(0.5 + 0.5 * signf(corner[1]), corner[2]))
			surface.add_vertex(corner[0] + Vector3.RIGHT * corner[1])
	mesh = surface.commit()
	visible = false


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	rotation.y += TURN * delta
	visible = Weather.darkness > 0.05
	_material.set_shader_parameter("strength", Weather.darkness)
