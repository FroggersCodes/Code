class_name Pilot
extends RefCounted
## Helps the computer steer a ship: which way to go, and how hard to turn.


## Somewhere to head for that leads to the goal without running into an island or a rock.
static func way_around(ship: Ship, goal: Vector3, world: World) -> Vector3:
	var to := goal - ship.position
	to.y = 0.0
	var ahead := to.normalized()
	var best := goal
	var closest := INF
	for thing: Node3D in world.islands + world.rocks:
		var size := _room_for(thing)
		var from_ship: Vector3 = thing.position - ship.position
		var along := from_ship.dot(ahead)
		if along < 0.0 or along > minf(to.length(), 60.0 + size) or World.flat_distance(goal, thing.position) < size:
			continue
		var side: Vector3 = ahead * along - from_ship
		side.y = 0.0
		if side.length() < size and along < closest:
			closest = along
			best = thing.position + (side.normalized() if side.length() > 0.1 else ahead.cross(Vector3.UP)) * (size + 6.0)
	return best


## Moves a goal out into deep water if it's too close to an island or a rock.
static func keep_clear(goal: Vector3, world: World) -> Vector3:
	for thing: Node3D in world.islands + world.rocks:
		var out := (goal - thing.position) * Vector3(1, 0, 1)
		if out.length() < _room_for(thing):
			goal = thing.position + (out.normalized() if out.length() > 0.1 else Vector3.RIGHT) * (_room_for(thing) + 4.0)
	return goal


static func _room_for(thing: Node3D) -> float:
	return thing.radius * 1.35 + 24.0 if thing is Island else thing.radius + 9.0


## How hard to turn to face a place, from -1 (left) to 1 (right).
static func turn_towards(ship: Ship, place: Vector3) -> float:
	var angle := ship.forward().signed_angle_to((place - ship.position) * Vector3(1, 0, 1), Vector3.DOWN)
	return clampf(angle * 2.5, -1.0, 1.0)


## The sail input that brings a ship's sails to an amount from 0 to 1.
static func trim_sails(ship: Ship, wanted: float) -> float:
	return clampf((wanted - ship.sails) * 5.0, -1.0, 1.0)
