class_name Storyteller
extends Local
## Somebody who's part of the story, like Granny Brine. Ask them something and it turns into a scene. What they say
## comes from story/words.txt.

signal asked # you want to hear something

## What the prompt says, like "Listen to Granny Brine".
var prompt := "":
	set(value):
		prompt = value
		if spot:
			spot.prompt = value
var spot: Spot


func _init(name_of_them: String, with_prompt: String, kind: Person.Kind, look := 1, pose := Person.Pose.STAND) -> void:
	super(kind, look, pose)
	called = name_of_them
	prompt = with_prompt


func _ready() -> void:
	super()
	if person.pose == Person.Pose.SIT:
		_bubble.position.y = 1.75
	spot = Spot.make(prompt, Vector3(0.0, 1.0, -0.4), asked.emit, 3.2)
	spot.pull = 2.0 # people stop right next to them
	add_child(spot)


func update(player: Player, delta: float) -> void:
	super(player, delta)
	if global_position.distance_to(player.global_position) < NOTICE * 1.6 and not is_talking():
		person.is_watching = true


## True while they're in the middle of a scene with you.
func is_telling() -> bool:
	return person.is_acting
