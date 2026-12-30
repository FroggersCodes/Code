class_name SkeletonShip
extends Ship
## A ship crewed by skeletons. It wanders around its patrol, and attacks if you sail close.

signal noticed_you

enum Mood { PATROL, HUNT, SINK }

const GUN_RANGE := 115.0
const GOOD_RANGE := 58.0 # they like to fight from about this far away
const ARC := 0.35 # radians either side of straight out
const HASTE := 0.86 # a little slower than your ship, so you can get away

@export var sight := 230.0
@export var reload := 6.5
@export var damage := 7.0
@export var spread := 0.036

var mood := Mood.PATROL
var patrol: SkeletonPatrol

var _goal := Vector3.INF
var _loading := 0.0


## Decides what to do and does it. `prey` is null when there's nobody to chase.
func think(prey: Ship, world: World, battle: Battle, delta: float) -> void:
	_loading -= delta
	wind_help = HASTE
	var away := World.flat_distance(position, prey.position) if prey else INF
	if mood == Mood.PATROL and away < sight:
		mood = Mood.HUNT
		_loading = 2.0
		noticed_you.emit()
	elif mood == Mood.HUNT and (away > sight * 1.8 or World.flat_distance(position, patrol.position) > patrol.reach + 420.0):
		mood = Mood.PATROL
		_goal = Vector3.INF

	if mood == Mood.PATROL:
		if _goal == Vector3.INF or World.flat_distance(position, _goal) < 35.0:
			_goal = patrol.random_spot(world)
		_sail_for(_goal, 0.55, world, delta)
	elif away > GUN_RANGE * 0.85:
		# Head for where you're going, not where you are.
		_sail_for(prey.position + prey.velocity() * minf(away / 14.0, 7.0), 1.0, world, delta)
	else:
		_fight(prey, away, world, battle, delta)


## Turns side-on to you, drifting in or out to stay at a good range, and fires.
func _fight(prey: Ship, away: float, world: World, battle: Battle, delta: float) -> void:
	var to := (prey.position - position) * Vector3(1, 0, 1) / maxf(away, 0.1)
	var side_on := to.cross(Vector3.UP)
	if side_on.dot(forward()) < 0.0:
		side_on = -side_on
	var course := side_on + to * clampf((away - GOOD_RANGE) / 45.0, -0.8, 0.8)
	_sail_for(position + course.normalized() * 70.0, 0.8, world, delta)

	var right := forward().cross(Vector3.UP)
	var lead := prey.position + prey.velocity() * away / Battle.SPEED - position
	var off_beam := absf(asin(clampf((lead * Vector3(1, 0, 1)).normalized().dot(forward()), -1.0, 1.0)))
	if _loading <= 0.0 and off_beam < ARC:
		_loading = reload * randf_range(0.9, 1.25)
		battle.broadside(self, signf(right.dot(to)), prey.position + Vector3.UP * prey.type.deck_height * 0.7, prey.velocity(), damage, spread)


func _sail_for(goal: Vector3, how_fast: float, world: World, delta: float) -> void:
	goal = Pilot.keep_clear(goal, world)
	steer(Pilot.trim_sails(self, how_fast), Pilot.turn_towards(self, Pilot.way_around(self, goal, world)), delta)
	world.keep_afloat(self)
	world.bounce_off_rocks(self)
