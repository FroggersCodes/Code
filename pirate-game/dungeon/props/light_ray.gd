class_name LightRay
extends Node3D
## A beam of light from one point to another.

static var _tube: CylinderMesh
static var _paints: Array[StandardMaterial3D] = []


func _init() -> void:
	if not _tube:
		_tube = CylinderMesh.new()
		_tube.height = 1.0
		_tube.top_radius = 1.0
		_tube.bottom_radius = 1.0
		_tube.radial_segments = 10
		_tube.rings = 0
		_tube.cap_top = false
		_tube.cap_bottom = false
		for strong: float in [0.2, 1.0]:
			var paint := StandardMaterial3D.new()
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			paint.cull_mode = BaseMaterial3D.CULL_DISABLED if strong < 1.0 else BaseMaterial3D.CULL_BACK
			paint.disable_fog = true
			paint.albedo_color = Color(0.55, 1.0, 0.88) * strong
			_paints.append(paint)
	for i in 2:
		var part := MeshInstance3D.new()
		part.mesh = _tube
		part.material_override = _paints[i]
		part.scale = Vector3(0.055, 1.0, 0.055) if i == 0 else Vector3(0.014, 1.0, 0.014)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)


func reach(from: Vector3, to: Vector3) -> void:
	position = (from + to) * 0.5
	var way := (to - from).normalized()
	var side := way.cross(Vector3.UP).normalized() if absf(way.y) < 0.95 else Vector3.RIGHT
	basis = Basis(side, way * from.distance_to(to), side.cross(way))
