class_name Spawner
extends Node3D
## Keeps the sea around the ship stocked with loot and rocks, and notices when the
## ship touches them.

signal loot_taken(loot: Loot)
signal rock_hit(rock: Rock, impact_speed: float)

const FIRST_DISTANCE := 55.0 # nearest anything can be when you set sail
const NEAR := 190.0 # after that, things appear this far away or more
const FAR := 260.0
const FORGET := 300.0 # anything further away than this is removed
const REACH := 2.8 # how close loot has to be to the hull

@export var chest_scene: PackedScene
@export var planks_scene: PackedScene
@export var rock_scene: PackedScene

@export_group("How many are around you")
@export var chests := 7
@export var planks := 6
@export var rocks_at_start := 10
@export var rocks_in_storm := 24

var loot: Array[Loot] = []
var rocks: Array[Rock] = []

var _hit_cooldown := 0.0


func clear() -> void:
	for child in get_children():
		child.queue_free()
	loot.clear()
	rocks.clear()


## Empties the sea and fills it again around the ship.
func restock(ship: Ship) -> void:
	clear()
	_hit_cooldown = 0.0
	_top_up(ship, 0.0, FIRST_DISTANCE)


func update(ship: Ship, ocean: Ocean, storm: float, delta: float) -> void:
	_forget_far_things(ship)
	_top_up(ship, storm, NEAR)

	for item: Loot in loot.duplicate():
		item.float_on(ocean, delta)
		if ship.distance_to(item.position) < ship.type.beam * 0.5 + REACH:
			loot.erase(item)
			item.fly_to(ship.position + Vector3.UP * (ship.type.deck_height + 1.0) + ship.forward() * ship.speed * 0.45)
			loot_taken.emit(item)

	_hit_cooldown -= delta
	for rock in rocks:
		var overlap := rock.radius + ship.type.beam * 0.5 - ship.distance_to(rock.position)
		if overlap > 0.0:
			var impact := absf(ship.speed)
			ship.bump(rock.position, overlap)
			if _hit_cooldown <= 0.0 and impact > 1.0: # gentle scrapes are free
				_hit_cooldown = 1.0
				rock_hit.emit(rock, impact)
	ocean.show_rocks(rocks)


func _forget_far_things(ship: Ship) -> void:
	for item: Loot in loot.duplicate():
		if ship.distance_to(item.position) > FORGET:
			loot.erase(item)
			item.queue_free()
	for rock: Rock in rocks.duplicate():
		if ship.distance_to(rock.position) > FORGET:
			rocks.erase(rock)
			rock.queue_free()


func _top_up(ship: Ship, storm: float, near: float) -> void:
	while rocks.size() < roundi(lerpf(rocks_at_start, rocks_in_storm, storm)):
		var rock: Rock = rock_scene.instantiate()
		rock.radius = randf_range(2.5, 5.0) + randf_range(0.0, 2.5) * storm
		rock.shape_seed = randi()
		_place(rock, ship, near, rock.radius + 12.0)
		rocks.append(rock)
		if near >= NEAR:
			rock.surface()
	while _count(chest_scene) < chests:
		_add_loot(chest_scene, ship, near)
	while _count(planks_scene) < planks:
		_add_loot(planks_scene, ship, near)


func _add_loot(scene: PackedScene, ship: Ship, near: float) -> void:
	var item: Loot = scene.instantiate()
	_place(item, ship, near, 12.0)
	loot.append(item)


func _count(scene: PackedScene) -> int:
	return loot.reduce(func(total: int, item: Loot) -> int: return total + int(item.scene_file_path == scene.resource_path), 0)


## Puts a thing somewhere random that isn't on top of something else.
func _place(thing: Node3D, ship: Ship, near: float, room: float) -> void:
	for attempt in 20:
		# Once you're under way, new things turn up ahead of you rather than behind.
		var angle := ship.heading + (randf_range(-PI, PI) if near < NEAR else randf_range(-1.9, 1.9))
		var away := sqrt(randf_range(near * near, FAR * FAR))
		thing.position = ship.position + Vector3(-sin(angle), 0.0, -cos(angle)) * away
		thing.position.y = 0.0
		if _is_clear(thing.position, room):
			break
	add_child(thing)


func _is_clear(spot: Vector3, room: float) -> bool:
	for rock in rocks:
		if spot.distance_to(rock.position) < rock.radius + room:
			return false
	for item in loot:
		if Vector2(spot.x - item.position.x, spot.z - item.position.z).length() < room:
			return false
	return true
