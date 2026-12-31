class_name SkeletonFleet
extends Node3D
## Runs the skeleton ships. Every SkeletonPatrol under this node gets one.

signal noticed_you(ship: SkeletonShip)
signal sunk(ship: SkeletonShip)

const SAFE_WATER := 230.0 # they don't dare come this close to a village
const OUT_OF_SIGHT := 400.0 # how far away you have to be for a new ship to turn up

@export var ship_scene: PackedScene
@export var chest_scene: PackedScene
@export var crate_scene: PackedScene
@export var skull: Good
## Bits of ship you can use to mend your own. Bigger ships leave more.
@export var wreckage: Array[PackedScene] = []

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
		ship.noticed_you.connect(func() -> void: noticed_you.emit(ship))
		_ships.append(ship)


## The ships that are still afloat.
func ships() -> Array[Ship]:
	var afloat: Array[Ship] = []
	for ship in _ships:
		if ship.visible and ship.mood != SkeletonShip.Mood.SINK:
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
			if _waiting[ship.patrol] <= 0.0:
				_bring_back(ship, world)
			continue
		if ship.mood == SkeletonShip.Mood.SINK:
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
	for i in ship.patrol.skulls:
		var crate: Loot = crate_scene.instantiate()
		crate.goods = [skull]
		flotsam.drop(crate, ship.position + Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + 1.0) * 9.0)
	for i in wreckage.size() * ship.type.masts:
		flotsam.drop(wreckage[i % wreckage.size()].instantiate(), ship.position + Vector3.RIGHT.rotated(Vector3.UP, i * 1.7 + 3.0) * 13.0)
