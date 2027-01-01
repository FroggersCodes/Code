@tool
class_name WayIn
extends Sight
## Where you go down into a dungeon. It's shut until somebody with the right scroll or key turns up, and then it takes a
## few seconds to open. Each dungeon has its own kind: see ForgeGate and KingsWell.

@warning_ignore_start("unused_signal")
signal knocked # you want to go in
signal entered # and now you are

## The dungeon it leads to.
@export var delve: Delve

var is_open := false


func _ready() -> void:
	add_to_group("gates")


func open() -> void:
	is_open = true


## Shuts it again without any fuss, for when nobody is looking.
func close() -> void:
	is_open = false


## Tells you when someone has gone in.
func check(_who: Vector3) -> void:
	pass


## True for anywhere you couldn't stay if it shut.
func is_in_tunnel(_point: Vector3) -> bool:
	return false


## Where you are when you come out again.
func doorstep() -> Transform3D:
	return global_transform


## The way there from the beach, measured from the middle of the island.
func trail() -> PackedVector3Array:
	return PackedVector3Array()


## Where things end up that somebody has sent up out of the dungeon.
func arrival(_which: int) -> Transform3D:
	return doorstep()


## What you hear: when you try to get in, when it starts to open, and when it's shut again.
func sounds_of(what: StringName) -> Array[StringName]:
	match what:
		&"knock": return [&"clang"]
		&"open": return [&"grind", &"rumble"]
		&"answer": return [&"thud"]
		_: return [&"clang"]
