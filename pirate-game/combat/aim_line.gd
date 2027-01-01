class_name AimLine
extends Node3D
## The dots that show where a ball would go if you fired now, and the ring on the sea where it'd come down.
## They turn gold when it would hit somebody.

const DOTS := 34
const PAPER := Color("f7edd6")
const GOLD := Color("ffc845")

var _dots := MultiMeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _paint := StandardMaterial3D.new()


func _ready() -> void:
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.vertex_color_use_as_albedo = true
	_paint.disable_receive_shadows = true
	_paint.disable_fog = true
	var dot := SphereMesh.new()
	dot.radius = 0.5
	dot.height = 1.0
	dot.radial_segments = 8
	dot.rings = 4
	dot.material = _paint
	_dots.multimesh = MultiMesh.new()
	_dots.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_dots.multimesh.use_colors = true
	_dots.multimesh.mesh = dot
	_dots.multimesh.instance_count = DOTS
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.86
	hoop.outer_radius = 1.0
	hoop.rings = 40
	hoop.ring_segments = 6
	var ink: StandardMaterial3D = _paint.duplicate()
	ink.vertex_color_use_as_albedo = false
	hoop.material = ink
	_ring.mesh = hoop
	for part: GeometryInstance3D in [_dots, _ring]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin = 200.0
		add_child(part)
	hide()


## `strength` is how clearly it shows, from 0 to 1.
func draw(ahead: Battle.Forecast, strength: float) -> void:
	visible = ahead.path.size() > 2
	if not visible:
		return
	var eye := get_viewport().get_camera_3d().global_position
	var color := GOLD if ahead.on_target else PAPER
	var steps := ahead.path.size() - 1
	for i in DOTS:
		var along := (i + 0.5) / DOTS * steps
		var first := int(along)
		var where := ahead.path[first].lerp(ahead.path[mini(first + 1, steps)], along - first)
		var away := where.distance_to(eye)
		var fade := strength * smoothstep(5.0, 13.0, away) * 0.8
		_dots.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.045 + away * 0.0034)), where))
		_dots.multimesh.set_instance_color(i, Color(color, fade))
	var end := ahead.path[steps]
	var size := 1.0 + end.distance_to(eye) * 0.02
	_ring.global_transform = Transform3D(Basis.from_scale(Vector3(size, size * 0.3, size)), end + Vector3.UP * 0.12)
	(_ring.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(color, strength)
