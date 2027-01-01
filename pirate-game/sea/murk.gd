class_name Murk
extends MeshInstance3D
## What you see when your head's under the open sea. It covers the whole screen, and the shader explains the rest.

var _paint := ShaderMaterial.new()


func _ready() -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.0, 2.0)
	mesh = sheet
	_paint.shader = preload("res://sea/murk.gdshader")
	_paint.set_shader_parameter("ripples", preload("res://textures/ripples.webp"))
	_paint.render_priority = 50
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16000.0
	hide()


## Shows it if these eyes are under the water.
func look_from(camera: Camera3D, ocean: Ocean) -> void:
	var eye := camera.global_position
	var surface := ocean.height_at(eye)
	visible = ocean.visible and eye.y < surface - 0.03
	if not visible:
		return
	global_position = eye - camera.global_basis.z
	_paint.set_shader_parameter("surface", surface)
	_paint.set_shader_parameter("clock", ocean.time)
	_paint.set_shader_parameter("light", lerpf(1.0, 0.13, Weather.darkness))
