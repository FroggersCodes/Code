@tool
class_name Sail
extends Node3D
## One sail. Square ones roll up under their yard, and three-cornered ones slide down a rope.

var is_jib := false # the three-cornered kind

var _cloth := MeshInstance3D.new()
var _roll: MeshInstance3D


func _init(cut: RiggingMaker.Cut = null, canvas: Material = null) -> void:
	if not cut:
		return
	transform = cut.where
	is_jib = cut.roll == null
	_cloth.mesh = cut.mesh
	_cloth.material_override = canvas
	_cloth.extra_cull_margin = 0.5
	add_child(_cloth)
	if cut.roll:
		_roll = MeshInstance3D.new()
		_roll.mesh = cut.roll
		_roll.material_override = canvas
		add_child(_roll)
	set_out(1.0)


## 0 is put away, 1 is all the way out.
func set_out(amount: float) -> void:
	_cloth.visible = amount > 0.03
	_cloth.scale.y = maxf(amount, 0.03)
	if _roll:
		_roll.visible = amount < 0.97
		_roll.scale = Vector3(1.0, lerpf(1.0, 0.35, amount), lerpf(1.0, 0.35, amount))
