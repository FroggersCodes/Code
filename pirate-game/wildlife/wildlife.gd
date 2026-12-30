class_name Wildlife
extends Node3D
## All the animals: gulls, parrots, crabs, chickens, dolphins and the odd whale.

signal splashed(where: Vector3)
signal blew(where: Vector3)

const DEEP_WATER := 60.0 # dolphins keep this far off any shore

@export var minutes_between_dolphins := Vector2(1.2, 3.0)
@export var minutes_between_whales := Vector2(3.0, 6.0)
@export var crabs_each := 9
@export var chickens_each := 6

var _world: World
var _critters: Array[Critters] = []
var _next_dolphins := 50.0
var _next_whale := 140.0


func set_up(world: World) -> void:
	_world = world
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for island in world.islands:
		var beach: Array[Vector3] = []
		for i in crabs_each:
			beach.append(island.random_spot(random, 0.15, 1.2, 0.5))
		_critters.append(Critters.make(Critters.Kind.CRAB, island, beach))
		island.add_child(_critters[-1])
		var gulls := Flock.make(7, 26.0, 21.0)
		gulls.position = island.on_ground(0.0, island.shore(Vector2.DOWN) + 12.0) * Vector3(1, 0, 1)
		island.add_child(gulls)
	for village: Village in get_tree().get_nodes_in_group("villages"):
		if village.yard.z <= 0.0:
			continue
		var yard: Array[Vector3] = []
		for i in chickens_each:
			var out := Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf()) * village.yard.z * 0.8
			yard.append(Vector3(village.yard.x + out.x, 0.0, village.yard.y + out.y))
		_critters.append(Critters.make(Critters.Kind.CHICKEN, village.island, yard))
		_critters[-1].pen = village.yard
		village.island.add_child(_critters[-1])
	for temple: Temple in get_tree().get_nodes_in_group("temples"):
		var parrots := Flock.make(9, 13.0, 15.0, Flock.Kind.PARROT)
		temple.add_child(parrots)


func update(player: Player, ship: Ship, ocean: Ocean, delta: float) -> void:
	for critters in _critters:
		critters.update(player, delta)
	for swimmer in get_children():
		if swimmer is Dolphin or swimmer is Whale:
			swimmer.update(ocean, delta)
	if not player.is_aboard() or not _is_open_sea(ship.position):
		return
	if ship.speed > 6.5:
		_next_dolphins -= delta
	_next_whale -= delta
	if _next_dolphins <= 0.0:
		_next_dolphins = randf_range(minutes_between_dolphins.x, minutes_between_dolphins.y) * 60.0
		var side: float = [-1.0, 1.0].pick_random()
		for i in 3:
			var dolphin := Dolphin.make(ship, side, i)
			dolphin.splashed.connect(splashed.emit)
			add_child(dolphin)
	if _next_whale <= 0.0:
		var where := ship.position + ship.forward().rotated(Vector3.UP, randf_range(-1.0, 1.0)) * randf_range(60.0, 95.0)
		if _is_open_sea(where):
			_next_whale = randf_range(minutes_between_whales.x, minutes_between_whales.y) * 60.0
			var whale := Whale.new()
			whale.position = Vector3(where.x, -8.0, where.z)
			whale.blew.connect(blew.emit)
			add_child(whale)


func nearest_hen(ear: Vector3) -> Vector3:
	var closest := Vector3.INF
	for critters in _critters:
		if critters.kind == Critters.Kind.CHICKEN:
			var hen := critters.nearest_to(ear)
			if hen.distance_squared_to(ear) < closest.distance_squared_to(ear):
				closest = hen
	return closest


func _is_open_sea(where: Vector3) -> bool:
	return _world.is_open_sea(where, 25.0) and _world.nearest_island(where).position.distance_to(where) > _world.nearest_island(where).radius + DEEP_WATER
