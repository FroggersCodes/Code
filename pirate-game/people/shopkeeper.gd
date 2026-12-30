class_name Shopkeeper
extends Local
## Minds a stall. They turn to face you when you walk up, and get on with things when you don't.

var _work: Person.Pose
var _facing := 0.0
var _hello := ""
var _greeted := 0.0 # seconds until they'll greet you again


func _init(kind: Person.Kind, look: int, work: Person.Pose, hello: String) -> void:
	super(kind, look, work)
	_work = work
	_hello = hello


func _ready() -> void:
	super()
	_facing = global_rotation.y


func update(player: Player, delta: float) -> void:
	super(player, delta)
	_greeted -= delta
	var away := global_position.distance_to(player.global_position)
	if away < 5.5:
		_turn_to(player.global_position, delta)
		person.pose = Person.Pose.STAND
		if _greeted <= 0.0:
			_greeted = 90.0
			say(_hello)
	else:
		global_rotation.y = lerp_angle(global_rotation.y, _facing, 1.0 - exp(-3.0 * delta))
		person.pose = _work
