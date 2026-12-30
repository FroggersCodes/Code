class_name Glint
extends MeshInstance3D
## A little star that sparkles now and then, so shiny things catch your eye up close.

const RANGE := 90.0

var _time := randf() * 3.0


static func make(where: Vector3) -> Glint:
	var glint := Glint.new()
	glint.position = where
	return glint


func _ready() -> void:
	var star := LowPoly.new()
	for i in 4:
		var out := Vector3.UP.rotated(Vector3.BACK, i * PI * 0.5)
		var side := out.cross(Vector3.BACK) * 0.09
		star.triangle(side, -side, out, Color.WHITE, Vector3.BACK)
	mesh = star.build()
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.albedo_color = Color("fff1c2")
	shine.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	shine.billboard_keep_scale = true
	shine.cull_mode = BaseMaterial3D.CULL_DISABLED
	shine.disable_fog = true
	material_override = shine
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = RANGE


func _process(delta: float) -> void:
	_time += delta
	var shine := maxf(sin(_time * 2.1), 0.0)
	scale = Vector3.ONE * maxf(0.75 * pow(shine, 5.0), 0.001)
