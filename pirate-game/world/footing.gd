@tool
class_name Footing
extends Node3D
## Somewhere skeletons can walk about: an island, or a room in the dungeon.


## The height of the ground at a point in the world.
func height_at(_point: Vector3) -> float:
	return 0.0


## False where they'd sink or burn.
func can_stand(_point: Vector3) -> bool:
	return true


## The point to head for next to get from one place to another.
func next_step(_from: Vector3, to: Vector3) -> Vector3:
	return to


## The closest place to somewhere that they can stand.
func nearest(point: Vector3) -> Vector3:
	return Vector3(point.x, height_at(point) + 0.1, point.z)


## True where there's lava. They don't last long in it.
func burns_at(_point: Vector3) -> bool:
	return false
