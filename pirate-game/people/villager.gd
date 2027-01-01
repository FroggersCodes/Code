class_name Villager
extends Local
## Wanders between the houses, the shops and the pier along the village's paths. Goes home when
## it's dark or when there's a storm.

const PACE := 1.3
const HURRY := 3.0
const NAMES: Array[String] = ["Bram", "Jory", "Finn", "Silas", "Hugo", "Abel", "Moss", "Kit", "Tom"]
const SKIRT_NAMES: Array[String] = ["Marta", "Ines", "Nell", "Pilar", "Odette", "Wren", "Tamsin", "Rosa", "Greta"]

var village: Village
var spot: Spot

var _home := Vector3.ZERO # their front door
var _bedtime := 0.0
var _route := PackedVector3Array()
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
	var outfit := Outfit.new(person.kind, person.look_seed)
	var names := SKIRT_NAMES if outfit.legs == Outfit.Legs.SKIRT else NAMES
	called = names[person.look_seed % names.size()]
	if outfit.face == Outfit.Face.OLD:
		called = "Old " + called
	spot = Spot.make("Talk to %s" % called, Vector3.UP, _talk, 2.3)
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
	if wants_home and not is_home and (_route.is_empty() or World.flat_distance(_route[-1], _home) > 0.1):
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
	_chatting = 1.5
	talked.emit([Tale.as_line(Gossip.about(village, get_tree().get_first_node_in_group("weather")))] as Array[Tale.Line])


## Goes in or out of the front door.
func _set_out(out: bool) -> void:
	visible = out
	spot.enabled = out
	_body.process_mode = Node.PROCESS_MODE_INHERIT if out else Node.PROCESS_MODE_DISABLED
	_resting = randf_range(0.0, 20.0) if out else 0.0


func _go_somewhere() -> void:
	_resting = randf_range(5.0, 18.0)
	if randf() < 0.3: # calling on somebody
		var door: Vector3 = village.doors.pick_random()
		_walk_to(door, door + (door - village.center))
	else:
		@warning_ignore("integer_division")
		var i := randi_range(0, village.stops.size() / 2 - 1) * 2
		var near := village.stops[i] + Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.7, 0.7))
		_walk_to(near if village.is_open_way(village.stops[i], near) else village.stops[i], village.stops[i + 1])


func _walk_to(goal: Vector3, facing: Vector3) -> void:
	_facing = facing
	_route = village.route(position, goal)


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
