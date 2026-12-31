class_name TunnelPlan
extends Hollow
## A tunnel between two rooms.

const HALF := 1.9 # metres from the middle to the walls
const SIDES := 2.1 # how high the walls are before they curve over
const ARCH := 1.9 # how much higher the middle is

var from: RoomPlan
var to: RoomPlan
## Where it opens into each room.
var start: RoomPlan.Door
var end: RoomPlan.Door
## The middle of its floor, all the way along.
var line := PackedVector3Array()
var length := 0.0
## Hidden behind a wall that you have to break.
var is_secret := false


## Bends from one door to the other. It starts and ends a little way inside the rooms, so there's
## never any rock left in between.
func join(from_door: RoomPlan.Door, to_door: RoomPlan.Door, from_room: RoomPlan, to_room: RoomPlan) -> void:
	start = from_door
	end = to_door
	from = from_room
	to = to_room
	var a := start.spot
	var b := end.spot
	var pull := a.distance_to(b) * 0.42
	var c := a + start.out * pull
	var d := b + end.out * pull
	var steps := maxi(ceili(a.distance_to(b) / 1.7), 3)
	line.append(a - start.out * 2.0)
	for i in steps + 1:
		var share := float(i) / steps
		var point := a.bezier_interpolate(c, d, b, share)
		point.y = lerpf(a.y, b.y, smoothstep(0.08, 0.92, share))
		line.append(point)
	line.append(b - end.out * 2.0)
	box = AABB(line[0], Vector3.ZERO)
	for i in line.size():
		box = box.expand(line[i])
		if i > 0:
			length += line[i].distance_to(line[i - 1])
	var margin := HALF + rough + 2.0
	box = AABB(box.position - Vector3(margin, 2.0, margin), box.size + Vector3(margin * 2.0, SIDES + ARCH + 5.0, margin * 2.0))
	neighbours = [from, to]


func column(x: float, z: float) -> Vector4:
	var spot := Vector2(x, z)
	var best := INF
	var floor_there := 0.0
	for i in line.size() - 1:
		var a := Vector2(line[i].x, line[i].z)
		var way := Vector2(line[i + 1].x, line[i + 1].z) - a
		var share := clampf((spot - a).dot(way) / way.length_squared(), 0.0, 1.0)
		var away := spot.distance_squared_to(a + way * share)
		if away < best:
			best = away
			floor_there = lerpf(line[i].y, line[i + 1].y, share)
	best = sqrt(best)
	var arch := sqrt(maxf(1.0 - best * best / (HALF * HALF), 0.0)) * ARCH
	var near_door := minf(spot.distance_to(start.flat()), spot.distance_to(end.flat()))
	return Vector4(best - HALF, floor_there, floor_there + SIDES + arch, rough * smoothstep(1.2, 4.0, near_door))


func footprint() -> PackedVector3Array:
	var circles := PackedVector3Array()
	for i in range(1, line.size() - 1):
		circles.append(Vector3(line[i].x, line[i].z, HALF + 0.6))
	return circles


## A point part of the way along, from 0 to 1.
func at(share: float) -> Vector3:
	var place := clampf(share, 0.0, 1.0) * (line.size() - 1)
	var i := mini(int(place), line.size() - 2)
	return line[i].lerp(line[i + 1], place - i)


## Which way it runs there, level with the ground.
func way(share: float) -> Vector3:
	return ((at(share + 0.05) - at(share - 0.05)) * Vector3(1.0, 0.0, 1.0)).normalized()
