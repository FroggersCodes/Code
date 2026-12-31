class_name RoomPlan
extends Hollow
## A room: its outline, its floor, its doors, and what's meant to happen in it.
##
## Everything inside is described in the room's own directions. You come in from +Z and the way
## on is roughly towards -Z.

enum Kind { MOUTH, HALL, CROSSING, GAUNTLET, RIDDLE, SHRINE, VAULT, NOOK, LAIR, ARENA, HOARD }

const DOOR_CLEAR := 4.5 # metres of level floor inside every door


## An opening in the wall.
class Door:
	var at: Vector2 # the middle of its doorstep, in the room's own directions
	var way: Vector2 # straight out of the room
	var height := 0.0 # of the floor there
	var spot: Vector3 # the same two, in the dungeon's directions
	var out: Vector3
	var tunnel: TunnelPlan
	var is_way_in := false

	func flat() -> Vector2:
		return Vector2(spot.x, spot.z)


## Higher or lower ground. Its edge takes `slope` metres to get there.
class Ledge:
	var shape: Blob
	var height: float
	var slope: float


## A slope you can walk up, between two points.
class Ramp:
	var from: Vector3
	var to: Vector3
	var half: float # of its width


var index := 0
var kind := Kind.HALL
## Which sort of hall or riddle or boss it is. RoomShapes has the lists.
var variant := 0
var title := ""
## 0 at the entrance and 1 at the bottom.
var depth := 0.0
## Where its middle is, at floor level.
var middle := Vector3.ZERO
## How far it's turned, in radians, the way Node3D.rotation.y is.
var turn := 0.0
var doors: Array[Door] = []
## True for rooms off the main way that you can skip.
var is_side := false

var outline: Array[Blob] = []
## Rock left standing, from the floor to the ceiling.
var pillars: Array[Blob] = []
var ledges: Array[Ledge] = []
var ramps: Array[Ramp] = []
## How high the walls are, and how much higher the middle of the ceiling is.
var high := 6.0
var dome := 3.0
## How high lava comes, or NAN if there isn't any. It fills every ledge that's lower.
var lava := NAN
## How far round corners between parts of the outline get melted.
var melt := 3.0
## How uneven the outline and the floor are.
var wobble := 0.0
## A number to pick details with, so they're the same every time.
var luck := 0

var _wide := 1.0 # metres from the walls to the middle, for the dome
var _across: Vector2 # the room's own +X and +Z
var _along: Vector2

static var _noise: FastNoiseLite


# --- Shaping it -----------------------------------------------------------------------

func add_ledge(shape: Blob, height: float, slope := 1.2) -> void:
	var ledge := Ledge.new()
	ledge.shape = shape
	ledge.height = height
	ledge.slope = slope
	ledges.append(ledge)


func add_ramp(from: Vector3, to: Vector3, width: float) -> void:
	var ramp := Ramp.new()
	ramp.from = from
	ramp.to = to
	ramp.half = width * 0.5
	ramps.append(ramp)


## Call this when its shape is finished, before you put it anywhere.
func settle() -> void:
	if not _noise:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 0.055
		_noise.fractal_octaves = 2
	_wide = 1.0
	for blob in outline:
		_wide = maxf(_wide, minf(blob.half.x, blob.half.y) + blob.round)


## Puts it somewhere, doors and all.
func put(where: Vector3, turned: float) -> void:
	middle = where
	turn = turned
	_across = Vector2(cos(turn), -sin(turn))
	_along = Vector2(sin(turn), cos(turn))
	var lowest := 0.0
	for ledge in ledges:
		lowest = minf(lowest, ledge.height)
	var out := reach() + rough + 2.5
	box = AABB(middle + Vector3(-out, lowest - 2.0, -out), Vector3(out * 2.0, high + dome + rough - lowest + 4.0, out * 2.0))
	for door in doors:
		_hang(door)


## Finds a place for a door in roughly some direction, in the room's own terms: 0 is the way on, PI
## is the way in, and it goes round clockwise. Returns null if there isn't a flat piece of wall and
## level floor there.
func find_door(angle: float) -> Door:
	var door := Door.new()
	var look_way := Vector2(sin(angle), -cos(angle))
	door.at = look_way * wall_towards(angle)
	door.way = out_from(door.at)
	if door.way.dot(look_way) < 0.5:
		return null
	door.height = _floor(door.at - door.way * 2.0)
	if not is_dry(door.at - door.way * 2.0):
		return null
	for side: float in [-1.0, 1.0]:
		var corner := door.at + door.way.orthogonal() * side * 2.4
		if absf(_edge(corner)) > 0.55:
			return null
		for deep: float in [0.5, 2.0, DOOR_CLEAR]:
			if absf(_floor(corner.lerp(door.at, 0.3) - door.way * deep) - door.height) > 0.05:
				return null
	for pillar in pillars:
		if pillar.away(door.at - door.way * 2.0) < 1.6:
			return null
	return door


## Adds a door that find_door() found.
func open_door(door: Door) -> void:
	doors.append(door)
	_hang(door)


func _hang(door: Door) -> void:
	door.spot = to_place(door.at, door.height)
	door.out = _turned(door.way)


## Metres from the middle to the wall in a direction.
func wall_towards(angle: float) -> float:
	var way := Vector2(sin(angle), -cos(angle))
	var out := reach()
	while out > 0.0 and _edge(way * out) > 0.0:
		out -= 0.1
	return out


# --- Asking about it ------------------------------------------------------------------

## From the dungeon's directions into the room's own.
func to_spot(point: Vector3) -> Vector2:
	var flat := Vector2(point.x - middle.x, point.z - middle.z)
	return Vector2(flat.dot(_across), flat.dot(_along))


## The other way round, at floor level.
func to_place(spot: Vector2, height := 0.0) -> Vector3:
	var flat := _across * spot.x + _along * spot.y
	return Vector3(middle.x + flat.x, middle.y + height, middle.z + flat.y)


func _turned(way: Vector2) -> Vector3:
	var flat := _across * way.x + _along * way.y
	return Vector3(flat.x, 0.0, flat.y)


## Where the room is, as a transform.
func place() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), middle)


func column(x: float, z: float) -> Vector4:
	var flat := Vector2(x - middle.x, z - middle.z)
	var spot := Vector2(flat.dot(_across), flat.dot(_along))
	var calm := 1.0 # doorways are smooth, so that their frames fit
	for door in doors:
		calm = minf(calm, smoothstep(1.2, 4.5, Vector2(x, z).distance_to(door.flat())))
	var edge := _edge(spot)
	if wobble > 0.0 and edge < 4.0:
		edge += _noise.get_noise_2d(x, z) * wobble * 3.0 * calm
	var top := high + dome * sqrt(clampf(-edge / _wide, 0.0, 1.0))
	for pillar in pillars:
		edge = -Blob.melt(-edge, pillar.away(spot), 1.0)
	return Vector4(edge, middle.y + _floor(spot) + _noise.get_noise_2d(z * 2.3, x * 2.3) * wobble * 0.22 * calm, middle.y + top, rough * calm)


## How far a spot in the room's own directions is outside its walls, without the lumps.
func _edge(spot: Vector2) -> float:
	var edge := outline[0].away(spot)
	for i in range(1, outline.size()):
		edge = Blob.melt(edge, outline[i].away(spot), melt)
	return edge


func _floor(spot: Vector2) -> float:
	var height := 0.0
	for ledge in ledges:
		var away := ledge.shape.away(spot)
		if away < ledge.slope:
			height = lerpf(height, ledge.height, smoothstep(ledge.slope, 0.0, away))
	for ramp in ramps:
		var from := Vector2(ramp.from.x, ramp.from.z)
		var way := Vector2(ramp.to.x, ramp.to.z) - from
		var share := (spot - from).dot(way) / way.length_squared()
		if share > -0.05 and share < 1.05 and absf((spot - from).cross(way)) < ramp.half * way.length():
			height = maxf(height, lerpf(ramp.from.y, ramp.to.y, clampf(share, 0.0, 1.0)))
	return height


## The height of the floor at a spot, measured from the room's middle.
func floor_at(spot: Vector2) -> float:
	return _floor(spot)


## The same, bumps included.
func ground_at(spot: Vector2) -> float:
	if wobble == 0.0:
		return _floor(spot)
	var there := to_place(spot)
	var calm := 1.0
	for door in doors:
		calm = minf(calm, smoothstep(1.2, 4.5, spot.distance_to(door.at)))
	return _floor(spot) + _noise.get_noise_2d(there.z * 2.3, there.x * 2.3) * wobble * 0.22 * calm


## The height of the ceiling at a spot, without the lumps of rock.
func ceiling_at(spot: Vector2) -> float:
	return high + dome * sqrt(clampf(-_edge(spot) / _wide, 0.0, 1.0))


## Which way is straight out of the room near a spot by the wall.
func out_from(spot: Vector2) -> Vector2:
	const TINY := 0.2
	return Vector2(_edge(spot + Vector2(TINY, 0.0)) - _edge(spot - Vector2(TINY, 0.0)),
			_edge(spot + Vector2(0.0, TINY)) - _edge(spot - Vector2(0.0, TINY))).normalized()


## How far its furthest wall is from the middle.
func reach() -> float:
	var out := 0.0
	for blob in outline:
		out = maxf(out, blob.reach())
	return out


## How far inside the walls a spot is, pillars included.
func room_at(spot: Vector2) -> float:
	var edge := _edge(spot)
	for pillar in pillars:
		edge = maxf(edge, -pillar.away(spot))
	return -edge


func has_lava() -> bool:
	return not is_nan(lava)


## True if somebody could stand there without burning their feet.
func is_dry(spot: Vector2) -> bool:
	return not has_lava() or _floor(spot) > lava + 0.25


func heat(point: Vector3) -> float:
	if not has_lava():
		return 0.0
	var spot := to_spot(point)
	var above := (point.y - middle.y - lava) * 0.75
	var best := INF
	for ledge in ledges:
		if ledge.height < lava:
			best = minf(best, Vector2(maxf(ledge.shape.away(spot), 0.0), above).length())
	return pow(clampf(1.0 - best / 11.0, 0.0, 1.0), 2.0)


func footprint() -> PackedVector3Array:
	var circles := PackedVector3Array()
	for blob in outline:
		for each in blob.cover():
			var there := to_place(Vector2(each.x, each.y))
			circles.append(Vector3(there.x, there.z, each.z + wobble))
	return circles
