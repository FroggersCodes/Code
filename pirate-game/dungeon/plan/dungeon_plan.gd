class_name DungeonPlan
extends RefCounted
## A whole dungeon on paper: which rooms there are, where they go, and the tunnels in between. The
## same seed always gives the same dungeon.

const Kind := RoomPlan.Kind
const GAP := 4.0 # metres of solid rock between things that aren't joined
const TRIES := 40 # for each room, before starting again

var dungeon_seed := 0
var realm := Delve.Realm.MOUNTAIN
var rooms: Array[RoomPlan] = []
var tunnels: Array[TunnelPlan] = []

var _random := RandomNumberGenerator.new()
var _taken := PackedVector3Array() # circles where there's something already, as x, z and radius


static func make(with_seed: int, in_realm := Delve.Realm.MOUNTAIN) -> DungeonPlan:
	var plan := DungeonPlan.new()
	plan.dungeon_seed = with_seed
	plan.realm = in_realm
	plan._random.seed = hash(with_seed)
	var main := plan._choose()
	while not plan._lay_out(main):
		pass
	plan._add_sides()
	return plan


## Who's at the bottom of the dungeon with this number. That's quick to find out, because nothing has to be laid out.
static func boss_of(with_seed: int, in_realm := Delve.Realm.MOUNTAIN) -> int:
	var plan := DungeonPlan.new()
	plan.realm = in_realm
	plan._random.seed = hash(with_seed)
	for room in plan._choose():
		if room.kind == Kind.ARENA:
			return room.variant
	return -1


# --- Which rooms ----------------------------------------------------------------------

## The way through: three parts, each with a fight and something to get past. The first two end
## with a shrine and the last one with a boss.
func _choose() -> Array[RoomPlan]:
	var halls := _shuffled(range(RoomShapes.Hall.size()))
	var is_sea := realm == Delve.Realm.SEA
	var looks: Array = [Hollow.Look.REEF, Hollow.Look.PALACE] if is_sea else [Hollow.Look.MINE, Hollow.Look.FOUNDRY]
	if _random.randf() < 0.4:
		looks.reverse()
	looks.append(Hollow.Look.ABYSS if is_sea else Hollow.Look.HEART)
	# One of each kind of test first, so that you always get a mixture.
	var tests := _shuffled([[Kind.CROSSING, _random.randi() % 2], [Kind.GAUNTLET, 0], [Kind.RIDDLE, _random.randi() % 3]])
	tests.append([Kind.GAUNTLET if tests[2][0] != Kind.GAUNTLET else Kind.CROSSING, _random.randi() % 2])
	var main: Array[RoomPlan] = [_room(Kind.MOUTH, looks[0])]
	for part in 3:
		var steps := [tests.pop_front(), [Kind.HALL, halls.pop_back()]]
		if part == 1 and _random.randf() < 0.6:
			steps.append(tests.pop_front())
		if part < 2 and _random.randf() < 0.5: # the last part always ends with a fight
			steps.reverse()
		for step: Array in steps:
			main.append(_room(step[0], looks[part], step[1]))
		if part < 2:
			main.append(_room(Kind.SHRINE, looks[part]))
	main.append(_room(Kind.ARENA, looks[2], _random.randi() % 3))
	main.append(_room(Kind.HOARD, looks[2]))
	return main


func _room(kind: Kind, look: Hollow.Look, variant := 0) -> RoomPlan:
	var room := RoomPlan.new()
	room.kind = kind
	room.look = look
	room.variant = variant
	return room


## Rooms and tunnels know each other, and something that's still known is never thrown away. So
## call this when you've finished with them.
func forget() -> void:
	for tunnel in tunnels:
		tunnel.from = null
		tunnel.to = null
		tunnel.neighbours.clear()
	for room in rooms:
		room.neighbours.clear()
		for door in room.doors:
			door.tunnel = null


func _shuffled(list: Array) -> Array:
	for i in range(list.size() - 1, 0, -1):
		var other := _random.randi_range(0, i)
		var swap: Variant = list[i]
		list[i] = list[other]
		list[other] = swap
	return list


# --- Where they go --------------------------------------------------------------------

## Puts the rooms one after another, each a bit deeper. Returns false if it painted itself into
## a corner.
func _lay_out(main: Array[RoomPlan]) -> bool:
	forget()
	rooms.clear()
	tunnels.clear()
	_taken.clear()
	for i in main.size():
		var kind := main[i].kind
		var fresh := _room(kind, main[i].look, main[i].variant)
		RoomShapes.shape(fresh, _random)
		if i == 0:
			var front := fresh.find_door(PI)
			if not front:
				return false
			front.is_way_in = true
			fresh.open_door(front)
			fresh.put(Vector3.ZERO, 0.0)
			_keep(fresh)
			_taken.append(Vector3(front.spot.x, front.spot.z + 6.0, 6.0)) # the way out
		elif not _attach(fresh, rooms[-1], 0.0, RoomShapes.bend(rooms[-1]), _random.randf_range(2.0, 4.6)):
			return false
		fresh.depth = float(i) / (main.size() - 1)
	return true


## Rooms you don't have to visit, off to the side of the others.
func _add_sides() -> void:
	var kinds: Array = _shuffled([Kind.VAULT, Kind.LAIR, Kind.NOOK, Kind.NOOK]).slice(0, _random.randi_range(2, 4))
	if Kind.NOOK not in kinds:
		kinds.append(Kind.NOOK)
	var hosts := _shuffled(rooms.filter(func(room: RoomPlan) -> bool:
		return room.kind in [Kind.HALL, Kind.RIDDLE, Kind.MOUTH] and room.variant != RoomShapes.Hall.CHANNELS))
	for kind: Kind in kinds:
		for host: RoomPlan in hosts:
			var fresh := _room(kind, host.look)
			fresh.is_side = true
			fresh.depth = host.depth
			RoomShapes.shape(fresh, _random)
			var side := 1.0 if _random.randf() < 0.5 else -1.0
			if _attach(fresh, host, side * PI * 0.5, 0.5, _random.randf_range(-0.6, 1.0)) or _attach(fresh, host, -side * PI * 0.5, 0.5, _random.randf_range(-0.6, 1.0)):
				tunnels[-1].is_secret = kind == Kind.NOOK
				hosts.erase(host)
				hosts.append(host) # so the next one goes somewhere else
				break


## Joins a new room to one that's there already, going off in roughly the direction `towards`.
func _attach(fresh: RoomPlan, host: RoomPlan, towards: float, spread: float, drop: float) -> bool:
	var front: RoomPlan.Door = null
	for attempt in TRIES:
		if not front:
			front = fresh.find_door(PI + _random.randf_range(-0.1, 0.1) * attempt * 0.25)
			if not front:
				continue
		var here := host.find_door(towards + _random.randf_range(-spread, spread))
		if not here or host.doors.any(func(door: RoomPlan.Door) -> bool: return door.at.distance_to(here.at) < 7.0):
			continue
		here.spot = host.to_place(here.at, here.height)
		here.out = host.place().basis * Vector3(here.way.x, 0.0, here.way.y)
		var long := _random.randf_range(4.5, 7.0) if fresh.kind == Kind.NOOK else maxf(_random.randf_range(9.0, 15.0), absf(drop) / 0.28)
		var onwards := here.out.rotated(Vector3.UP, _random.randf_range(-0.8, 0.8))
		var doorstep := here.spot + here.out * long * 0.5 + onwards * long * 0.5 - Vector3.UP * drop
		# Turn the new room so that its front door faces back along the tunnel.
		var turned := atan2(onwards.x, -onwards.z) - atan2(-front.way.x, front.way.y)
		fresh.doors.clear()
		fresh.put(Vector3.ZERO, -turned)
		var middle := doorstep - fresh.to_place(front.at, front.height)
		fresh.open_door(front)
		fresh.put(middle, -turned)
		if not _fits(fresh.footprint(), []):
			continue
		var tunnel := TunnelPlan.new()
		tunnel.look = host.look
		tunnel.rough = 0.45 if host.look in [Hollow.Look.FOUNDRY, Hollow.Look.PALACE] else 0.75
		tunnel.join(here, front, host, fresh)
		if not _fits(tunnel.footprint(), [host]):
			continue
		front.is_way_in = true
		front.tunnel = tunnel
		here.tunnel = tunnel
		host.open_door(here)
		host.neighbours.append(tunnel)
		fresh.neighbours.append(tunnel)
		tunnels.append(tunnel)
		_taken.append_array(tunnel.footprint())
		_keep(fresh)
		return true
	return false


func _keep(room: RoomPlan) -> void:
	room.index = rooms.size()
	rooms.append(room)
	_taken.append_array(room.footprint())


## True if circles don't touch anything that's there already, apart from the rooms in `friends`.
func _fits(circles: PackedVector3Array, friends: Array[RoomPlan]) -> bool:
	var allowed := PackedVector3Array()
	for friend in friends:
		allowed.append_array(friend.footprint())
	for circle in circles:
		for other in _taken:
			if Vector2(circle.x - other.x, circle.y - other.y).length() < circle.z + other.z + GAP and other not in allowed:
				return false
	return true
