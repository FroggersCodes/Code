class_name SkeletonFleet
extends Node3D
## Runs the skeleton ships. Every SkeletonPatrol under this node gets one.

signal noticed_you(ship: SkeletonShip)
signal sunk(ship: SkeletonShip)

const SAFE_WATER := 230.0 # they don't dare come this close to a village

@export var ship_scene: PackedScene
@export var chest_scene: PackedScene
@export var crate_scene: PackedScene
@export var skull: Good

var _ships: Array[SkeletonShip] = []
var _waiting: Dictionary[SkeletonPatrol, float] = {} # seconds until a sunk ship is back


func set_up(world: World) -> void:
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


## The closest ship that's after you, or null.
func hunter(prey: Ship) -> SkeletonShip:
	var closest: SkeletonShip = null
	for ship: SkeletonShip in ships():
		if ship.mood == SkeletonShip.Mood.HUNT and (closest == null
				or ship.distance_to(prey.position) < closest.distance_to(prey.position)):
			closest = ship
	return closest


## `prey` is your ship, or null when they should leave you alone.
func update(prey: Ship, world: World, ocean: Ocean, battle: Battle, flotsam: Flotsam, delta: float) -> void:
	for village: Village in get_tree().get_nodes_in_group("villages"):
		if prey and World.flat_distance(prey.position, village.island.position) < SAFE_WATER:
			prey = null
	for ship in _ships:
		if not ship.visible:
			_waiting[ship.patrol] -= delta
			if _waiting[ship.patrol] <= 0.0:
				ship.mood = SkeletonShip.Mood.PATROL
				ship.place(ship.patrol.random_spot(world), randf() * TAU)
				ship.show()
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
			ship.think(prey, world, battle, delta)
		ship.float_on(ocean, delta)


func _spill(ship: SkeletonShip, flotsam: Flotsam) -> void:
	var chest: Loot = chest_scene.instantiate()
	chest.gold_min = ship.patrol.gold_min
	chest.gold_max = ship.patrol.gold_max
	flotsam.drop(chest, ship.position)
	for i in ship.patrol.skulls:
		var crate: Loot = crate_scene.instantiate()
		crate.goods = [skull]
		flotsam.drop(crate, ship.position + Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + 1.0) * 9.0)
