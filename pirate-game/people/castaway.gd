class_name Castaway
extends Storyteller
## Wick, who lives on Crab Cay. Sits by the fire until a ship turns up, then waves like mad.

const STRANGER := "Talk to the castaway"
const FRIEND := "Talk to Wick"

var _shouted := 0.0


func _init() -> void:
	super("The castaway", STRANGER, Person.Kind.CASTAWAY, 12, Person.Pose.SIT)


func _ready() -> void:
	super()
	_bubble.position.y = 2.25 # he gets up for visitors


func update(player: Player, delta: float) -> void:
	super(player, delta)
	if prompt == FRIEND:
		called = "Wick"
	_shouted -= delta
	var away := global_position.distance_to(player.global_position)
	if away > 80.0:
		person.pose = Person.Pose.SIT
		return
	_turn_to(player.global_position, delta)
	person.pose = Person.Pose.WAVE if away > 6.0 else Person.Pose.STAND
	if away > 9.0 and _shouted <= 0.0:
		_shouted = 14.0
		say(["Hey! Over here!", "A ship! A real ship!", "Don't leave without saying hello!"].pick_random(), 4.0)
