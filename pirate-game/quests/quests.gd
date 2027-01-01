class_name Quests
extends Node
## What you're in the middle of, and where to go next. It works that out from what your captain has done, so
## it doesn't matter which order you do things in.

signal moved_on # there's something new to do

enum Step { LISTEN, RIDDLE, DOOR, FORGE, DONE }

const CINDER: Delve = preload("res://dungeon/delves/mount_cinder.tres")
const TITLE := "The smith who never sleeps"
const RIDDLE: Array[String] = [
	"Sit down, captain. My gran told me this one, and her gran told her.",
	"There was a ship with a light in every window.\nThe sea drowned her, and the lights stayed lit.",
	"When the day belongs to nobody,\nnot the old one and not the new one,",
	"up she comes, burning, where the mountain smokes.",
	"Send her down again and she'll leave you a key.\nIt fits a door that hasn't got a keyhole.",
	"Behind it there's a smith who never sleeps.\nWith his hammer, you could make anything.",
	"Nobody's ever come back with it. But you've got the look.",
]
const HINTS: Array[Array] = [
	["Which day does midnight belong to? Not the old one, and not the new one.", "So that's when. Now, do you know a mountain that smokes?"],
	["Mount Cinder, dear. At midnight. A ship, on fire.", "I can't make it any plainer than that.", "And take plenty of cannonballs. She's built like a wall."],
]
const AT_THE_DOOR: Array[String] = ["That's it. That's the key! It's still warm.", "The door's halfway up Mount Cinder. There's a trail from the beach.", "Mind the smith. He won't want to share."]
const WITH_THE_HAMMER: Array[String] = ["Is that... You've got his hammer. You've actually got it!", "Any smith will lend you their anvil now.", "Bring them iron and brass, and whatever you found inside the mountain."]
const AFTERWARDS: Array[Array] = [
	["Gran's story never had an ending. It's got one now."],
	["She still comes up, you know. Every midnight. I can see her from here."],
]
const CLOSE := 200.0 # metres from the quay before it's on your compass
const BELLS := 3

var teller: Storyteller

var _captain: Captain
var _weather: Weather
var _sounds: Sounds
var _hud: Hud
var _shown := -1
var _hour := -1.0
var _afterwards := 0


func set_up(captain: Captain, folk: Folk, weather: Weather, sounds: Sounds, hud: Hud) -> void:
	_captain = captain
	_weather = weather
	_sounds = sounds
	_hud = hud
	for local in folk.everyone():
		if local is Storyteller:
			teller = local
			teller.asked.connect(_on_asked)


func step() -> Step:
	if Smithing.HAMMER in _captain.gear:
		return Step.DONE if _captain.has_forged else Step.FORGE
	if _captain.scroll_to(CINDER):
		return Step.DOOR
	return Step.RIDDLE if _captain.riddles > 0 else Step.LISTEN


## What to do next, in a few words.
func words() -> String:
	match step():
		Step.LISTEN: return "An old woman in Port Ember tells a story about a hammer."
		Step.RIDDLE:
			if _captain.riddles > HINTS.size():
				return "Be off Mount Cinder at midnight. Sink the ship that comes up burning."
			return "\"When the day belongs to nobody, up she comes, burning, where the mountain smokes.\""
		Step.DOOR: return "Take the Ember Scroll to the iron door, halfway up Mount Cinder."
		Step.FORGE: return "Take iron, brass and hardwood to any smith, and forge something."
	return ""


func update() -> void:
	var now := hash([step(), _captain.riddles])
	if now != _shown:
		_hud.show_quest(TITLE, words(), _shown != -1)
		if _shown != -1 and step() != Step.DONE:
			_sounds.play("chime", 0.8)
		_shown = now
		moved_on.emit()
	if _hour > 23.0 and _weather.hour < 1.0 and step() == Step.RIDDLE:
		_strike_twelve()
	_hour = _weather.hour


func compass_marks(from: Vector3) -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	match step():
		Step.LISTEN:
			if teller and World.flat_distance(teller.global_position, from) < CLOSE and World.flat_distance(teller.global_position, from) > 4.0:
				marks.append({"at": teller.global_position, "kind": Compass.Kind.QUEST, "label": "An old story"})
		Step.RIDDLE:
			if _captain.riddles > HINTS.size():
				for gate: ForgeGate in get_tree().get_nodes_in_group("gates"):
					if gate.delve == CINDER and World.flat_distance(gate.global_position, from) > 300.0:
						marks.append({"at": gate.global_position, "kind": Compass.Kind.QUEST, "label": "Where the mountain smokes"})
	return marks


func _strike_twelve() -> void:
	_hud.say("Midnight.", Hud.PLAIN, 4.0)
	for i in BELLS:
		_sounds.play("toll", 0.7, 0.8)
		await get_tree().create_timer(1.5, false).timeout


## She has something to say whatever you've been up to.
func _on_asked() -> void:
	match step():
		Step.LISTEN: teller.tell(RIDDLE, _heard_it)
		Step.RIDDLE:
			if _captain.riddles > HINTS.size():
				teller.tell([HINTS[-1][0]])
			else:
				teller.tell(_lines(HINTS[_captain.riddles - 1]), _heard_it)
		Step.DOOR: teller.tell(AT_THE_DOOR)
		Step.FORGE: teller.tell(WITH_THE_HAMMER)
		Step.DONE:
			teller.tell(_lines(AFTERWARDS[_afterwards % AFTERWARDS.size()]))
			_afterwards += 1


func _heard_it() -> void:
	_captain.riddles += 1
	_captain.hear_of(CINDER)


func _lines(from: Array) -> Array[String]:
	var lines: Array[String] = []
	lines.assign(from)
	return lines
