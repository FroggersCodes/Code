class_name Bolt
extends MeshInstance3D
## Lightning that jumps from one thing to another. It's gone again in a moment.

const SECONDS := 0.28
const WIDE := 0.05

static var _paint: StandardMaterial3D

var _left := SECONDS
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _jagged := 0.0


static func strike(parent: Node3D, from: Vector3, to: Vector3) -> void:
	if Burst.is_quiet:
		return
	var bolt := Bolt.new()
	bolt._from = from
	bolt._to = to
	parent.add_child(bolt)


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	if not _paint:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.vertex_color_use_as_albedo = true
		_paint.disable_fog = true
	material_override = _paint
	mesh = ImmediateMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(_from, Vector3.ZERO).expand(_to).grow(1.0)
	_draw()


func _process(delta: float) -> void:
	_left -= delta
	_jagged -= delta
	if _left <= 0.0:
		queue_free()
	elif _jagged <= 0.0:
		_draw()


func _draw() -> void:
	_jagged = 0.045 # a new shape this often
	var camera := get_viewport().get_camera_3d()
	var ribbon: ImmediateMesh = mesh
	ribbon.clear_surfaces()
	if not camera or _from.distance_to(_to) < 0.01:
		return
	var side := (_to - _from).cross(camera.global_position - _from).normalized()
	var other := side.cross((_to - _from).normalized())
	var steps := clampi(int(_from.distance_to(_to) * 3.0), 4, 24)
	for layer: Array in [[1.0, Color(0.25, 0.75, 1.0, 0.5)], [0.3, Color(0.9, 1.0, 1.0, 1.0)]]:
		var luck := RandomNumberGenerator.new() # the same shape for both layers
		luck.seed = int(_left * 1000.0)
		ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in steps + 1:
			var on := float(i) / steps
			var off := (side * luck.randf_range(-1.0, 1.0) + other * luck.randf_range(-1.0, 1.0)) * 0.22 * sin(on * PI)
			for way: float in [-1.0, 1.0]:
				ribbon.surface_set_color((layer[1] as Color) * (_left / SECONDS))
				ribbon.surface_add_vertex(_from.lerp(_to, on) + off + side * way * WIDE * layer[0])
		ribbon.surface_end()
