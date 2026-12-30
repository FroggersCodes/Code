@tool
class_name SkeletonPatrol
extends Marker3D
## A patch of sea with one skeleton ship in it. Move it, or duplicate it for another ship.

@export var title := "Skeleton sloop"
@export var type: ShipType
@export var reach := 180.0 # how far it wanders from here
@export var minutes_until_back := 4.0 # after you sink it

@export_group("What it drops")
@export var gold_min := 40
@export var gold_max := 65
@export var skulls := 1


## Somewhere in the patrol with deep water and no rocks.
func random_spot(world: World) -> Vector3:
	for attempt in 40:
		var spot := position + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * sqrt(randf()) * reach
		if world.is_open_sea(spot, 14.0):
			return spot
	return position
