class_name Flotsam
extends Node3D
## Keeps the sea around your ship stocked with things to grab, and notices when you sail
## into them.

signal taken(loot: Loot)

const NEAR := 190.0 # new things appear this far away or more
const FAR := 260.0
const FORGET := 320.0 # anything further away than this is removed
const REACH := 2.8 # how close loot has to be to the hull

@export var chest_scene: PackedScene
@export var planks_scene: PackedScene

@export_group("How many are around you")
@export var chests := 4
@export var planks := 4

var loot: Array[Loot] = []

var _world: World


func set_up(world: World) -> void:
	_world = world


func clear() -> void:
	for item in loot:
		item.queue_free()
	loot.clear()


func update(ship: Ship, ocean: Ocean, delta: float) -> void:
	_forget_far_things(ship)
	_top_up(chest_scene, chests, ship)
	_top_up(planks_scene, planks, ship)
	for item: Loot in loot.duplicate():
		item.float_on(ocean, delta)
		if ship.distance_to(item.position) < ship.type.beam * 0.5 + REACH:
			loot.erase(item)
			item.fly_to(ship.position + Vector3.UP * (ship.type.deck_height + 1.0) + ship.velocity() * 0.45)
			taken.emit(item)


func _forget_far_things(ship: Ship) -> void:
	for item: Loot in loot.duplicate():
		if ship.distance_to(item.position) > FORGET:
			loot.erase(item)
			item.queue_free()


func _top_up(scene: PackedScene, wanted: int, ship: Ship) -> void:
	var count := 0
	for item in loot:
		count += int(item.scene_file_path == scene.resource_path)
	if count >= wanted:
		return
	# One try each frame. New things turn up ahead of you rather than behind.
	var angle := ship.heading + randf_range(-2.0, 2.0)
	var spot := ship.position + Vector3(-sin(angle), 0.0, -cos(angle)) * sqrt(randf_range(NEAR * NEAR, FAR * FAR))
	spot.y = 0.0
	if not _is_clear(spot):
		return
	var item: Loot = scene.instantiate()
	item.position = spot
	loot.append(item)
	add_child(item)


func _is_clear(spot: Vector3) -> bool:
	if _world.height_at(spot) > -4.0:
		return false
	for rock in _world.rocks:
		if World.flat_distance(spot, rock.position) < rock.radius + 12.0:
			return false
	for item in loot:
		if World.flat_distance(spot, item.position) < 14.0:
			return false
	return true
