class_name Storyteller
extends Local
## Somebody who's part of the story, like Granny Brine. They say what they've got to say one line at a time, and all of
## it comes from story/words.txt.

signal asked # you want to hear something

const EARSHOT := 12.0 # walk further away than this and they stop
const READ := 0.05 # seconds for each letter
const PAUSE := 1.7

## What the prompt says, like "Listen to Granny Brine".
var prompt := ""
var spot: Spot

var _lines: Array[String] = []
var _then := Callable()
var _far := 0.0


func _init(with_prompt: String, kind: Person.Kind, look := 1, pose := Person.Pose.STAND) -> void:
	super(kind, look, pose)
	prompt = with_prompt


func _ready() -> void:
	super()
	if person.pose == Person.Pose.SIT:
		_bubble.position.y = 1.75
	spot = Spot.make(prompt, Vector3(0.0, 1.0, -0.4), _on_used, 3.2)
	spot.pull = 2.0 # people stop right next to them
	add_child(spot)


func update(player: Player, delta: float) -> void:
	super(player, delta)
	_far = global_position.distance_to(player.global_position)
	if _far < NOTICE * 1.6 and _lines.is_empty() and not is_talking():
		person.is_watching = true
	if is_telling() and _far > EARSHOT:
		_lines.clear()
		_then = Callable()
	elif is_telling() and not is_talking():
		_next()
	spot.prompt = "Go on..." if is_telling() else prompt


func is_telling() -> bool:
	return not _lines.is_empty() or _then.is_valid()


## Says these one after another. `then` is called once you've heard them all.
func tell(lines: Array[String], then := Callable()) -> void:
	_lines = lines.duplicate()
	_then = then
	_next()


func _next() -> void:
	if _lines.is_empty():
		var then := _then
		_then = Callable()
		_bubble_left = minf(_bubble_left, 0.4)
		if then.is_valid():
			then.call()
		return
	var line: String = _lines.pop_front()
	say(line, PAUSE + READ * line.length())


func _on_used() -> void:
	if is_telling():
		_next()
	else:
		asked.emit()
