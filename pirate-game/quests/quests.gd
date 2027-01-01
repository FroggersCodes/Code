class_name Quests
extends Node
## What you're in the middle of, and where to go next. It works that out from what your captain has done, so
## it doesn't matter which order you do things in.

signal moved_on # there's something new to do

## First the Forge Hammer, then the Key of the Drowned.
enum Step { LISTEN, RIDDLE, DOOR, FORGE, TALE, PIECES, KEY, REEF, DONE }

const CINDER: Delve = preload("res://dungeon/delves/mount_cinder.tres")
const DROWNED: Delve = preload("res://dungeon/delves/drowned_court.tres")
const TITLE := "The smith who never sleeps"
const SECOND_TITLE := "The king who married the sea"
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
const TALE: Array[String] = [
	"There's another one. I don't tell it on windy nights.",
	"There was a king who loved the sea so much\nthat he married her.",
	"So she took him home,\nand his whole city with him.",
	"He locked the door from the inside and broke the key in three,\nso that nobody would ever knock.",
	"Three captains drowned with a piece in their hand.\nThey're still holding on.",
	"But the sea can't leave her treasure alone. Now and then\nshe lifts an old ship up to look at it, and puts it back.",
	"So keep sailing, and watch for the water boiling.\nAnd hang on to that hammer. You'll need it to mend the key.",
]
const LOOKING: Array[Array] = [
	["Has she lifted one up for you yet?", "They never stay long. Swim in over the low side, take it and get off."],
	["You can't look for them, dear. You just sail, and they come."],
]
const WITH_THE_PIECES: Array[String] = ["Three pieces! Don't let them touch the water.", "Any anvil will do, as long as it's that hammer."]
const WITH_THE_KEY: Array[String] = ["It hums. Can you hear it?", "Crown Reef's out west. There's a hole in the middle where the water goes black.", "He's been on his own for a very long time. Be polite. Then run."]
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
		if not _captain.has_forged:
			return Step.FORGE
		if _captain.scroll_to(DROWNED):
			return Step.REEF
		if DROWNED in _captain.been_to:
			return Step.DONE
		if pieces() >= Smithing.KEY_PIECES:
			return Step.KEY
		return Step.PIECES if _captain.knows_the_king or pieces() > 0 else Step.TALE
	if _captain.scroll_to(CINDER):
		return Step.DOOR
	return Step.RIDDLE if _captain.riddles > 0 else Step.LISTEN


## How much of the Key of the Drowned you've got.
func pieces() -> int:
	return _captain.stuff.get(Smithing.KEY_PIECE, 0)


func title() -> String:
	return TITLE if step() < Step.TALE else SECOND_TITLE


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
		Step.TALE: return "Granny Brine in Port Ember has another story for you."
		Step.PIECES: return "Sunken treasure comes up now and then while you're sailing. Find the pieces of the key: %d/%d" % [pieces(), Smithing.KEY_PIECES]
		Step.KEY: return "Take the three pieces to any smith's anvil and forge the key."
		Step.REEF: return "Take the Key of the Drowned to the middle of Crown Reef, far out west."
	return ""


func update() -> void:
	var now := hash([step(), words()])
	if now != _shown:
		_hud.show_quest(title(), words(), _shown != -1)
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
		Step.LISTEN, Step.TALE:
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
		Step.TALE: teller.tell(TALE, _heard_of_the_king)
		Step.PIECES:
			if _captain.knows_the_king:
				teller.tell(_lines(LOOKING[_afterwards % LOOKING.size()]))
				_afterwards += 1
			else:
				teller.tell(TALE, _heard_of_the_king)
		Step.KEY: teller.tell(WITH_THE_PIECES)
		Step.REEF: teller.tell(WITH_THE_KEY)
		Step.DONE:
			teller.tell(_lines(AFTERWARDS[_afterwards % AFTERWARDS.size()]))
			_afterwards += 1


func _heard_it() -> void:
	_captain.riddles += 1
	_captain.hear_of(CINDER)


func _heard_of_the_king() -> void:
	_captain.knows_the_king = true
	_captain.hear_of(DROWNED)


func _lines(from: Array) -> Array[String]:
	var lines: Array[String] = []
	lines.assign(from)
	return lines
