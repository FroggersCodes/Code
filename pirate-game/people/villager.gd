class_name Villager
extends Local
## Wanders between the houses, the well, the shops and the pier. Goes home when it's dark or
## when there's a storm.

const PACE := 1.3
const HURRY := 3.0
const NAMES: Array[String] = ["Marta", "Old Tom", "Ines", "Bram", "Nell", "Jory", "Pilar", "Finn", "Odette", "Silas",
		"Wren", "Hugo", "Tamsin", "Abel", "Rosa", "Kit", "Greta", "Moss"]

var village: Village
var spot: Spot

var _home := Vector3.ZERO # their front door
var _bedtime := 0.0
var _route: Array[Vector3] = []
var _facing := Vector3.ZERO # what they look at when they get there
var _resting := 0.0
var _greeted := 0.0
var _chatting := 0.0
var _body := AnimatableBody3D.new()


func _init(in_village: Village, look: int) -> void:
	super(Person.Kind.VILLAGER, look)
	village = in_village
	_home = village.doors[look % village.doors.size()]
	_bedtime = 19.7 + fmod(look * 0.37, 1.6)
	position = _home
	_resting = randf() * 6.0
	_facing = village.center


func _ready() -> void:
	super()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.9
	_body.add_child(collider)
	_body.sync_to_physics = false
	add_child(_body)
	spot = Spot.make("Talk to %s" % NAMES[person.look_seed % NAMES.size()], Vector3.UP, _talk, 2.3)
	add_child(spot)


func update(player: Player, delta: float) -> void:
	super(player, delta)
	_greeted -= delta
	_chatting -= delta
	var weather: Weather = get_tree().get_first_node_in_group("weather")
	var wants_home := weather.storm > 0.4 or weather.hour > _bedtime or weather.hour < 6.0 + fmod(_bedtime, 1.0)
	if not visible:
		if not wants_home:
			_set_out(true)
		return

	var away := global_position.distance_to(player.global_position)
	if _chatting > 0.0:
		person.pose = Person.Pose.STAND
		_turn_to(player.global_position, delta)
		return
	if away < 4.0 and _greeted <= 0.0 and person.is_watching:
		_greeted = randf_range(40.0, 90.0)
		say(Gossip.hello(weather), 3.0)
	var is_home := World.flat_distance(position, _home) < 0.5
	if wants_home and not is_home and (_route.is_empty() or not _route[-1].is_equal_approx(_home)):
		_walk_to(_home, village.center)

	if _route.is_empty():
		person.pose = Person.Pose.STAND
		_turn_to(village.to_global(_facing), delta)
		_resting -= delta
		if wants_home:
			_set_out(false)
		elif _resting <= 0.0:
			_go_somewhere()
	else:
		_walk(HURRY if wants_home and weather.storm > 0.4 else PACE, player.global_position, delta)


func _talk() -> void:
	_chatting = 6.0
	say(Gossip.about(village, get_tree().get_first_node_in_group("weather")), 6.5)


## Goes in or out of the front door.
func _set_out(out: bool) -> void:
	visible = out
	spot.enabled = out
	_body.process_mode = Node.PROCESS_MODE_INHERIT if out else Node.PROCESS_MODE_DISABLED
	_resting = randf_range(0.0, 20.0) if out else 0.0


func _go_somewhere() -> void:
	_resting = randf_range(5.0, 18.0)
	var harbor := village.pier_start
	match randi() % 7:
		0: _walk_to(Vector3(-6.0, 0.0, harbor - 9.0 + randf_range(-1.0, 1.0)), Vector3(-9.0, 0.0, harbor - 9.0)) # buying things
		1: _walk_to(Vector3(6.0, 0.0, harbor - 9.0 + randf_range(-1.0, 1.0)), Vector3(9.0, 0.0, harbor - 9.0))
		2: _walk_to(Vector3(-1.2, 0.0, harbor + randf_range(12.0, 22.0)), Vector3(-30.0, 0.0, harbor + 60.0)) # looking out to sea
		3, 4: # by the well
			var around := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 2.1
			_walk_to(village.center + around, village.center)
		_: # calling on somebody
			var door: Vector3 = village.doors.pick_random()
			_walk_to(door, door + (door - village.center))


## Plans a way there. Everything by the harbour is reached down the middle path.
func _walk_to(goal: Vector3, facing: Vector3) -> void:
	_facing = facing
	_route.clear()
	var gate := village.center.z + 13.0
	if (position.z > gate) != (goal.z > gate):
		var by_harbor := position if position.z > gate else goal
		var path := [Vector3(0.0, 0.0, gate), Vector3(randf_range(-0.8, 0.8), 0.0, minf(by_harbor.z, village.pier_start - 4.0))]
		if position.z > gate:
			path.reverse()
		_route.assign(path)
	elif position.z > gate:
		for side: Vector3 in [position, goal]:
			_route.append(Vector3(0.0, 0.0, minf(side.z, village.pier_start - 4.0)))
	_route.append(goal)


func _walk(pace: float, you: Vector3, delta: float) -> void:
	var to := (_route[0] - position) * Vector3(1, 0, 1)
	if to.length() < 0.35:
		_route.remove_at(0)
		return
	var way := Vector2(to.x, to.z).normalized()
	you = village.to_local(you)
	for block: Vector3 in village.blocks + [Vector3(you.x, you.z, 0.4)]: # slide round barrels, the well and you
		var from := Vector2(position.x - block.x, position.z - block.y)
		var gap := from.length() - block.z - 0.35
		if gap < 0.5 and way.dot(from) < 0.0 and Vector2(to.x, to.z).length() > gap:
			var round_it := from.orthogonal().normalized()
			round_it *= 1.0 if round_it.dot(way) >= 0.0 else -1.0
			way = (way * clampf(gap / 0.5, 0.0, 1.0) + round_it * 1.2).normalized()
	position += Vector3(way.x, 0.0, way.y) * pace * delta
	position.y = village.floor_at(position.x, position.z)
	person.pose = Person.Pose.WALK
	person.pace = pace
	rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.y), 1.0 - exp(-7.0 * delta))
