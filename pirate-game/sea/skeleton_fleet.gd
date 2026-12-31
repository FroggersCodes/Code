class_name SkeletonFleet
extends Node3D
## Runs the skeleton ships. Every SkeletonPatrol under this node gets one.

signal noticed_you(ship: SkeletonShip)
signal sunk(ship: SkeletonShip)
signal rose(ship: SkeletonShip) # it's coming up out of the sea
signal went_under(ship: SkeletonShip) # it's going back down by itself

const SAFE_WATER := 230.0 # they don't dare come this close to a village
const OUT_OF_SIGHT := 400.0 # how far away you have to be for a new ship to turn up
const RISES_AWAY := 170.0 # a ship from the deep likes to come up about this far from you
const NIGHTFALL := 19.2
const DAWN := 5.6

@export var ship_scene: PackedScene
@export var chest_scene: PackedScene
@export var crate_scene: PackedScene
@export var skull: Good
@export var scroll_scene: PackedScene
## Bits of ship you can use to mend your own. Bigger ships leave more.
@export var wreckage: Array[PackedScene] = []

## Asks whether anybody still needs the scroll to a dungeon.
var is_wanted := func(_delve: Delve) -> bool: return true

var _ships: Array[SkeletonShip] = []
var _weather: Weather
var _waiting: Dictionary[SkeletonPatrol, float] = {} # seconds until a sunk ship is back


func set_up(world: World, weather: Weather) -> void:
	_weather = weather
	for patrol: SkeletonPatrol in get_children():
		var ship: SkeletonShip = ship_scene.instantiate()
		ship.type = patrol.type
		ship.patrol = patrol
		add_child(ship)
		ship.place(patrol.random_spot(world), randf() * TAU)
		if patrol.only_at_night:
			ship.hide()
			_waiting[patrol] = 0.0
		ship.noticed_you.connect(func() -> void: noticed_you.emit(ship))
		_ships.append(ship)


## The ships that are still afloat.
func ships() -> Array[Ship]:
	var afloat: Array[Ship] = []
	for ship in _ships:
		if ship.is_afloat():
			afloat.append(ship)
	return afloat


## The closest skeleton ship that's after someone, or null.
func hunter(prey: Ship) -> SkeletonShip:
	var closest: SkeletonShip = null
	for ship: SkeletonShip in ships():
		if ship.mood == SkeletonShip.Mood.HUNT and ship.prey == prey and (closest == null
				or ship.distance_to(prey.position) < closest.distance_to(prey.position)):
			closest = ship
	return closest


## `targets` is every ship they're allowed to go after.
func update(targets: Array[Ship], world: World, ocean: Ocean, battle: Battle, flotsam: Flotsam, delta: float) -> void:
	targets = targets.filter(_is_out_at_sea)
	for ship in _ships:
		if not ship.visible:
			_waiting[ship.patrol] -= delta
			if _waiting[ship.patrol] <= 0.0 and _is_time_for(ship.patrol):
				if ship.patrol.only_at_night:
					_raise(ship, world)
				else:
					_bring_back(ship, world)
			continue
		if ship.mood == SkeletonShip.Mood.RISE:
			if ship.rise(delta):
				ship.mood = SkeletonShip.Mood.PATROL
		elif ship.mood == SkeletonShip.Mood.PATROL and not _is_time_for(ship.patrol):
			ship.mood = SkeletonShip.Mood.DIVE
			went_under.emit(ship)
		elif ship.mood == SkeletonShip.Mood.DIVE:
			ship.sink(delta * 1.8)
			if ship.is_under_water():
				ship.hide()
				_waiting[ship.patrol] = 0.0
		elif ship.mood == SkeletonShip.Mood.SINK:
			ship.sink(delta)
			if ship.is_under_water():
				ship.hide()
				_waiting[ship.patrol] = ship.patrol.minutes_until_back * 60.0
		elif ship.hull <= 0.0:
			ship.mood = SkeletonShip.Mood.SINK
			_spill(ship, flotsam)
			sunk.emit(ship)
		else:
			ship.wind_help = SkeletonShip.HASTE * _weather.push(ship)
			ship.think(targets, world, battle, delta)
		ship.float_on(ocean, delta)


## Sends out a new ship, but not where you'd see it appear out of nowhere.
func _bring_back(ship: SkeletonShip, world: World) -> void:
	var spot := ship.patrol.random_spot(world)
	if World.flat_distance(spot, get_viewport().get_camera_3d().global_position) < OUT_OF_SIGHT:
		return
	ship.mood = SkeletonShip.Mood.PATROL
	ship.place(spot, randf() * TAU)
	ship.show()


func _is_time_for(patrol: SkeletonPatrol) -> bool:
	if patrol.only_at_night and _weather.hour > DAWN and _weather.hour < NIGHTFALL:
		return false
	return patrol.carries == null or is_wanted.call(patrol.carries)


## Comes up from the bottom, and where you can see it if you're anywhere near.
func _raise(ship: SkeletonShip, world: World) -> void:
	var eye := get_viewport().get_camera_3d().global_position
	var best := ship.patrol.random_spot(world)
	for attempt in 30:
		var spot := ship.patrol.random_spot(world)
		if absf(World.flat_distance(spot, eye) - RISES_AWAY) < absf(World.flat_distance(best, eye) - RISES_AWAY):
			best = spot
	var on := ship.patrol.next_spot(best, world) - best
	ship.place(best, atan2(-on.x, -on.z))
	ship.start_deep()
	ship.mood = SkeletonShip.Mood.RISE
	ship.show()
	rose.emit(ship)


func _is_out_at_sea(ship: Ship) -> bool:
	for village: Village in get_tree().get_nodes_in_group("villages"):
		if World.flat_distance(ship.position, village.island.position) < SAFE_WATER:
			return false
	return true


func _spill(ship: SkeletonShip, flotsam: Flotsam) -> void:
	var chest: Loot = chest_scene.instantiate()
	chest.gold_min = ship.patrol.gold_min
	chest.gold_max = ship.patrol.gold_max
	flotsam.drop(chest, ship.position)
	if ship.patrol.carries:
		var scroll: Loot = scroll_scene.instantiate()
		scroll.opens = ship.patrol.carries
		flotsam.drop(scroll, ship.position + ship.forward().cross(Vector3.UP) * 8.0)
	for i in ship.patrol.skulls:
		var crate: Loot = crate_scene.instantiate()
		crate.goods = [skull]
		flotsam.drop(crate, ship.position + Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + 1.0) * 9.0)
	for i in wreckage.size() * ship.type.masts:
		flotsam.drop(wreckage[i % wreckage.size()].instantiate(), ship.position + Vector3.RIGHT.rotated(Vector3.UP, i * 1.7 + 3.0) * 13.0)
