@tool
class_name SkeletonPatrol
extends Marker3D
## A patch of sea with one skeleton ship in it. Move it, or duplicate it for another ship.

@export var title := "Skeleton sloop"
@export var type: ShipType
@export var reach := 180.0 # how far it wanders from here
@export var minutes_until_back := 4.0 # after you sink it
## Sails round and round this far from here, instead of wandering.
@export var circles := false

@export_group("Out of the ordinary")
## Upgrades it already has, from 0 to 3.
@export_range(0, 3) var hull_level := 0
@export_range(0, 3) var gun_level := 0
## How much harder its cannons hit.
@export var bite := 1.0
@export var is_burning := false
## Comes up out of the sea at midnight and goes back down when it gets light.
@export var rises_at_midnight := false
## The dungeon scroll it has on board. It stays away while you've got one of those already.
@export var carries: Delve
## The part of the story it belongs to, like "widow". It's only there while somebody's doing that.
@export var part := &""

@export_group("What it drops")
@export var gold_min := 40
@export var gold_max := 65
@export var skulls := 1


func has_a_name() -> bool:
	return is_burning or part != &""


## Where to go from here.
func next_spot(from: Vector3, world: World) -> Vector3:
	if not circles:
		return random_spot(world)
	var angle := atan2(from.x - position.x, from.z - position.z)
	for attempt in 12:
		var spot := position + Vector3.BACK.rotated(Vector3.UP, angle + 0.6 + attempt * 0.12) * reach
		if world.is_open_sea(spot, 14.0):
			return spot
	return random_spot(world)


## Somewhere in the patrol with deep water and no rocks.
func random_spot(world: World) -> Vector3:
	for attempt in 40:
		var spot := position + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * (reach if circles else sqrt(randf()) * reach)
		if world.is_open_sea(spot, 14.0):
			return spot
	return position
