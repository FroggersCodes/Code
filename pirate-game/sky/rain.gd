class_name Rain
extends MultiMeshInstance3D
## Rain that falls around the camera.

const DROPS := 1400
const SPEED := 23.0

var _fallen := Vector3.ZERO
var _material := ShaderMaterial.new()


func _ready() -> void:
	_material.shader = preload("res://sky/rain.gdshader")
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = QuadMesh.new()
	many.instance_count = DROPS
	var random := RandomNumberGenerator.new()
	for i in DROPS:
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(random.randf(), random.randf(), random.randf()) * 34.0))
	multimesh = many
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	hide()


## `amount` goes from 0 to 1.
func update(amount: float, wind: Vector2, color: Color, delta: float) -> void:
	visible = amount > 0.01
	var falling := Vector3(wind.x * 6.0, -SPEED, wind.y * 6.0)
	_fallen += falling * delta
	_material.set_shader_parameter("amount", amount)
	_material.set_shader_parameter("fallen", _fallen.posmodv(Vector3(34.0, 20.0, 34.0)))
	_material.set_shader_parameter("falling", falling.normalized())
	_material.set_shader_parameter("color", color)
