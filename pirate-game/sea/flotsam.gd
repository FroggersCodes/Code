class_name Flotsam
extends Node3D
## Keeps the sea around your ship stocked with things to grab, and notices when you sail
## into them.

signal taken(loot: Loot)
## You sailed into something, but there's nowhere to put it.
signal no_room(loot: Loot)
signal stocked(loot: Loot) # something new has turned up near your ship

const NEAR := 190.0 # new things appear this far away or more
const FAR := 260.0
const FORGET := 320.0 # anything further away than this is removed
const SIGHT := 200.0 # how far your lookout can see
const REACH := 2.8 # how close loot has to be to the hull
const DRAWN := 420.0 # with friends about there can be things floating a long way away

## What floats about, and how many of each are around you.
@export var stock: Dictionary[PackedScene, int] = {}
## Turns up one at a time, now and then.
@export var bottle_scene: PackedScene
@export var minutes_between_bottles := 6.0

var loot: Array[Loot] = []

var _world: World
var _next_bottle := 90.0
var _count := 0 # how many things you've put in the sea
var _me := str(randi()) # so that yours never get mixed up with a friend's


func set_up(world: World) -> void:
	_world = world


func clear() -> void:
	for item in loot:
		item.queue_free()
	loot.clear()


## Everything that turns up by itself. Friends' games have the same list, so they can go by number.
func kinds() -> Array[PackedScene]:
	var list: Array[PackedScene] = stock.keys()
	list.append(bottle_scene)
	return list


## Which one of those it is, or -1.
func kind_of(item: Loot) -> int:
	var list := kinds()
	for i in list.size():
		if list[i].resource_path == item.scene_file_path:
			return i
	return -1


## Something a friend's game has put in the sea.
func copy(id: String, kind: int, where: Vector3) -> void:
	var list := kinds()
	if kind < 0 or kind >= list.size() or loot.any(func(item: Loot) -> bool: return item.id == id):
		return
	var item: Loot = list[kind].instantiate()
	item.id = id
	drop(item, where)


## Puts something in the sea at a place, like the cargo of a ship you've sunk.
func drop(item: Loot, where: Vector3) -> void:
	item.position = Vector3(where.x, 0.0, where.z)
	loot.append(item)
	add_child(item)


## The closest thing you haven't been told about yet, if it's within sight.
func spotted(from: Vector3) -> Loot:
	for item in loot:
		if not item.was_spotted and World.flat_distance(item.position, from) < SIGHT:
			item.was_spotted = true
			return item
	return null


## `from` is where you are. `ship` is the one that's picking things up for you, and `mine` is where new
## things turn up. Either can be null. `captains` is every ship things can float near.
func update(from: Vector3, ship: Ship, mine: Ship, captains: Array[Ship], ocean: Ocean, captain: Captain, delta: float) -> void:
	_forget_far_things(captains)
	if mine:
		for scene in stock:
			_top_up(scene, stock[scene], mine)
		_next_bottle -= delta
		if _next_bottle <= 0.0 and _top_up(bottle_scene, 1, mine):
			_next_bottle = minutes_between_bottles * 60.0
	for item: Loot in loot.duplicate():
		var is_near := World.flat_distance(item.position, from) < DRAWN
		if is_near != item.visible:
			item.visible = is_near
			item.process_mode = Node.PROCESS_MODE_INHERIT if is_near else Node.PROCESS_MODE_DISABLED
		if not is_near:
			continue
		item.float_on(ocean, delta)
		if ship and ship.distance_to(item.position) < ship.type.beam * 0.5 + REACH:
			if item.good and not captain.can_take(item.good) or item.supply and captain.room_for(item.supply) == 0 or item.gold_max > 0 and captain.shelf_room() <= 0:
				no_room.emit(item)
				continue
			loot.erase(item)
			item.fly_to(ship.position + Vector3.UP * (ship.type.deck_height + 1.0) + ship.velocity() * 0.45)
			taken.emit(item)


func _forget_far_things(captains: Array[Ship]) -> void:
	for item: Loot in loot.duplicate():
		if captains.all(func(ship: Ship) -> bool: return ship.distance_to(item.position) > FORGET):
			loot.erase(item)
			item.queue_free()


## Adds one more if there aren't enough. Returns true if it did.
func _top_up(scene: PackedScene, wanted: int, ship: Ship) -> bool:
	var count := 0
	for item in loot:
		count += int(item.scene_file_path == scene.resource_path and ship.distance_to(item.position) <= FORGET)
	if count >= wanted:
		return false
	# One try each frame. New things turn up ahead of you rather than behind.
	var angle := ship.heading + randf_range(-2.0, 2.0)
	var spot := ship.position + Vector3(-sin(angle), 0.0, -cos(angle)) * sqrt(randf_range(NEAR * NEAR, FAR * FAR))
	spot.y = 0.0
	if not _is_clear(spot):
		return false
	var item: Loot = scene.instantiate()
	_count += 1
	item.id = "%s-%d" % [_me, _count]
	drop(item, spot)
	stocked.emit(item)
	return true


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
