class_name Breakable
extends StaticBody3D
## Something you can smash with a weapon: an urn, a powder barrel, a weak wall.

signal struck(where: Vector3)
signal chipped(amount: float, where: Vector3) # by you, or by something that went off
signal broken

## How much you have to hurt it. An axe counts three times.
var health := 1.0
## Where its middle is, and how far from there you can hit it.
var middle := Vector3.UP * 0.4
var radius := 0.35
var is_broken := false


func _ready() -> void:
	add_to_group("breakables")


func hurt(amount: float, where: Vector3) -> void:
	if not is_broken:
		chipped.emit(amount, where)
		chip(amount, where)


## The same, for when it was a friend.
func chip(amount: float, where: Vector3) -> void:
	if is_broken:
		return
	health -= amount
	struck.emit(where)
	if health <= 0.0:
		smash()


func smash() -> void:
	if not is_broken:
		is_broken = true
		collision_layer = 0
		broken.emit()


func heart() -> Vector3:
	return to_global(middle)


## Adds a box to bump into, standing on the ground.
func add_box(size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	add_child(shape)
