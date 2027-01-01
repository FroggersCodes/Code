class_name DrownedShips
extends Node3D
## Now and then, while you're out sailing, an old treasure ship comes up for a few minutes.

signal rose(wreck: SunkenWreck)
signal groaned(wreck: SunkenWreck) # she won't be up for much longer
signal went_down(wreck: SunkenWreck)

const FIRST := 150.0 # seconds at sea before you see one
const LEAST := 230.0 # and between one and the next
const MOST := 360.0
const NEAR := 105.0 # metres from your ship
const FAR := 165.0
const ROOM := 32.0
const SEEN := 420.0 # metres
const FORGET := 700.0

var wrecks: Array[SunkenWreck] = []
var next := FIRST
## A friend's game decides when they come up if you're visiting.
var is_up_to_you := true

var _world: World
var _count := 0
var _drawing := -1


func set_up(world: World) -> void:
	_world = world
	_drawing = WorkerThreadPool.add_task(SunkenWreck.get_ready)


func _exit_tree() -> void:
	if _drawing >= 0:
		Errands.finish(_drawing)
		_drawing = -1


func clear() -> void:
	for wreck in wrecks:
		wreck.queue_free()
	wrecks.clear()


func find(number: int) -> SunkenWreck:
	for wreck in wrecks:
		if wreck.number == number:
			return wreck
	return null


## `finders` are the ships somebody's sailing. One might come up near any of them.
func update(finders: Array[Ship], ships: Array[Ship], ocean: Ocean, delta: float) -> void:
	if is_up_to_you and finders and wrecks.is_empty():
		next -= delta
		if next <= 0.0:
			_look_for_a_place(finders.pick_random(), ships)
	for wreck: SunkenWreck in wrecks.duplicate():
		wreck.carry_on(ocean, delta)
		if not wreck.has_groaned and wreck.seconds_left() < SunkenWreck.LAST_CALL:
			wreck.has_groaned = true
			groaned.emit(wreck)
		if wreck.is_gone() or wreck.is_up() and finders and finders.all(func(ship: Ship) -> bool: return ship.distance_to(wreck.position) > FORGET):
			wrecks.erase(wreck)
			went_down.emit(wreck)
			wreck.queue_free()


## One try each frame.
func _look_for_a_place(near: Ship, ships: Array[Ship]) -> void:
	var angle := near.heading + randf_range(-0.9, 0.9)
	var spot := near.position + Vector3(-sin(angle), 0.0, -cos(angle)) * randf_range(NEAR, FAR)
	if not has_room(spot) or ships.any(func(ship: Ship) -> bool: return ship.distance_to(spot) < ROOM):
		return
	next = randf_range(LEAST, MOST)
	_count += 1
	rise(randi_range(1, 0xffffff) + _count, spot, randf_range(-PI, PI))


## There has to be deep water all the way round her.
func has_room(spot: Vector3) -> bool:
	if not _world.is_open_sea(spot, ROOM):
		return false
	for turn in 8:
		if _world.height_at(spot + Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 8.0) * ROOM) > -7.0:
			return false
	return true


## Somewhere that one of them could be lying, between two distances. It's Vector3.INF if there isn't anywhere.
func find_a_place(from: Vector3, least: float, most: float) -> Vector3:
	for i in 40:
		var spot := from * Vector3(1, 0, 1) + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(least, most)
		if has_room(spot):
			return spot
	return Vector3.INF


## Brings one up in a place that somebody's found.
func raise_at(spot: Vector3) -> SunkenWreck:
	if not has_room(spot) or wrecks.any(func(wreck: SunkenWreck) -> bool: return World.flat_distance(wreck.position, spot) < ROOM * 2.0):
		return null
	_count += 1
	return rise(randi_range(1, 0xffffff) + _count, spot, randf_range(-PI, PI))


func rise(number: int, where: Vector3, heading: float, age := 0.0) -> SunkenWreck:
	var wreck := SunkenWreck.make(number, where, heading)
	wreck.age = age
	wrecks.append(wreck)
	add_child(wreck)
	rose.emit(wreck)
	return wreck


func compass_marks(from: Vector3) -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	for wreck in wrecks:
		if World.flat_distance(wreck.position, from) < SEEN and wreck.seconds_left() > 0.0:
			marks.append({"at": wreck.position, "kind": Compass.Kind.LOOT, "label": "Sunken treasure"})
	return marks
