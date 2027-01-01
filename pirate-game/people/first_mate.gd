class_name FirstMate
extends Storyteller
## Captain Bell, on your ship. She keeps your guns loaded, and she's got something to say about everything else.

const ROOM := 0.75 # metres from you to her

var _ship: Ship
var _tip := 0


func _init(ship: Ship) -> void:
	super("Talk to Captain Bell", Person.Kind.BELL, LastWatch.FOUND)
	_ship = ship


func _ready() -> void:
	super()
	spot.enabled = false # the deck has its own way of asking what you want
	asked.connect(func() -> void:
		var tips := Tale.lines("bell.tips")
		tell([tips[_tip % tips.size()]] as Array[String])
		_tip += 1)
	_ship.rebuilt.connect(func() -> void: position = _post())
	position = _post()


## On the left of the wheel, by the rail.
func _post() -> Vector3:
	var model := _ship.model
	var place := model.keep_on_deck(Vector3(-_ship.type.beam, model.eye.y - ShipModel.EYE_HEIGHT, model.eye.z - 0.9), 0.42)
	place.y = model.floor_at(place)
	return place


func update(player: Player, delta: float) -> void:
	super(player, delta)
	var wanted := _post()
	if player.is_aboard() and player.ship == _ship:
		var apart := (wanted - _ship.to_local(player.global_position)) * Vector3(1, 0, 1)
		if apart.length() < ROOM: # she gets out of your way
			wanted = _ship.model.keep_on_deck(wanted + (apart.normalized() if apart.length() > 0.01 else Vector3.FORWARD) * (ROOM - apart.length()), 0.25)
			wanted.y = _ship.model.floor_at(wanted)
	position = position.lerp(wanted, 1.0 - exp(-7.0 * delta))
	# She looks where you're going, and half turns round when you're next to her.
	var facing := 0.0
	if _far < NOTICE:
		var to := _ship.to_local(player.global_position) - position
		facing = atan2(-to.x, -to.z) * 0.6
	rotation.y = lerp_angle(rotation.y, facing, 1.0 - exp(-3.0 * delta))


func ask() -> void:
	_on_used()
