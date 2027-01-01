class_name LastWatch
extends Node3D
## The end of the story, on board the Kittiwake. She comes up at midnight with Captain Bell at the wheel. Stop her, and
## then you can sink her, or climb aboard, ring the bell so that the crew remember who they were, and give the captain
## her journal. With friends, the host's computer decides what happens to her and everybody sees the same thing.

signal ended(ending: Captain.Ending) # the story's over for you

## SAILING is everything up to somebody ringing the bell. SUNK and LATE are the two ways it can go wrong.
enum State { SAILING, RUNG, GIVEN, SUNK, LATE }

const WHERE := Vector3(80.0, 0.0, 820.0) # where she went down
const PATIENCE := 90.0 # seconds from when she stops until she goes under, if nobody comes aboard
const GRACE := 5.0 # seconds from when she stops until you can sink her, for cannonballs that were on their way
const NEAR := 450.0 # metres from which it counts as your ending too
const EARSHOT := 280.0
const TOLLS := 3
const BETWEEN_TOLLS := 1.7
const BETWEEN_CREW := 2.7 # seconds from one of them talking to the next one
const LOST := 1 # what Captain Bell looks like on the Kittiwake
const FOUND := 2 # and once she's got her journal back
const LEAP := 1.7 # seconds she takes to get over the side
const SHOUTS: Array[float] = [1.0, 0.62, 0.3] # how much of her hull is left when the captain shouts something
const SPIRIT := Color("bff5e6")

var ship: SkeletonShip
var state := State.SAILING
var captain: Storyteller
var crew: Array[Local] = []

var _skeletons: SkeletonFleet
var _player: Player
var _party: Party
var _quests: Quests
var _you: Captain
var _hud: Hud
var _sounds: Sounds
var _flotsam: Flotsam
var _ocean: Ocean
var _since := 0.0 # seconds since the state last changed
var _stopped := 0.0 # and since she stopped
var _left := PATIENCE
var _shouts := 0
var _tolls := 0
var _spoken := 0
var _leap := -1.0 # how far she's got with jumping overboard, from 0 to 1


func set_up(skeletons: SkeletonFleet, player: Player, party: Party, quests: Quests, you: Captain, hud: Hud, sounds: Sounds, flotsam: Flotsam, ocean: Ocean) -> void:
	_skeletons = skeletons
	_player = player
	_party = party
	_quests = quests
	_you = you
	_hud = hud
	_sounds = sounds
	_flotsam = flotsam
	_ocean = ocean
	for each in skeletons.everyone():
		if each.patrol.part == Quests.KITTIWAKE:
			ship = each
	_crew_her()
	skeletons.rose.connect(func(risen: SkeletonShip) -> void: if risen == ship: _begin())
	skeletons.stopped.connect(func(stopped: SkeletonShip) -> void: if stopped == ship: _on_stopped())
	skeletons.sunk.connect(func(sunk: SkeletonShip) -> void: if sunk == ship: _on_sunk())
	party.tale.last_asked.connect(_on_asked)
	party.tale.last_is.connect(_become)


## What you're doing, by its name in words.txt.
func step() -> String:
	if not ship or not ship.visible or ship.mood == SkeletonShip.Mood.DIVE or state in [State.SUNK, State.LATE]:
		return "wait"
	match state:
		State.RUNG: return "journal"
		State.GIVEN: return "jump"
	if ship.mood != SkeletonShip.Mood.STOPPED:
		return "fight"
	return "bell" if is_on_her() else "choose"


## Where to go for it.
func place() -> Vector3:
	match step():
		"wait": return WHERE
		"bell": return ship.to_global(ship.model.bell)
	return ship.global_position


func is_on_her() -> bool:
	return _player.is_aboard() and _player.ship == ship


## What pressing E does on her deck: the words for it, and then what it does.
func offer(feet: Vector3) -> Array:
	if ship.mood != SkeletonShip.Mood.STOPPED:
		return []
	if state == State.SAILING and World.flat_distance(feet, ship.model.bell) < 1.7:
		return ["Ring the ship's bell", _party.tale.ask_last.bind(State.RUNG)]
	if is_listening() and _quests.has_every_page() and World.flat_distance(feet, captain.position) < 2.0:
		return ["Give Captain Bell her journal", _party.tale.ask_last.bind(State.GIVEN)]
	return []


## Her crew's gone, and she's let go of the wheel.
func is_listening() -> bool:
	return state == State.RUNG and _since > _when_they_go() + 1.5


func update(delta: float) -> void:
	if not ship.visible:
		return
	_since += delta
	for local in crew:
		if local.visible:
			local.update(_player, delta)
	captain.update(_player, delta)
	if ship.mood == SkeletonShip.Mood.HUNT:
		_shout()
	elif ship.mood == SkeletonShip.Mood.STOPPED:
		_wait_for_you(delta)
	match state:
		State.RUNG: _let_go(delta)
		State.GIVEN: _say_goodbye(delta)
	if is_on_her() and _player.mode == Player.Mode.DECK and _player.global_position.y < _ocean.height_at(_player.global_position) - 0.4:
		_player.wash_off()


# --- What happens to her --------------------------------------------------------------

## Somebody's rung the bell, or given the captain her journal. Only the host's computer hears this.
func _on_asked(wanted: State) -> void:
	if ship.mood != SkeletonShip.Mood.STOPPED:
		return
	if wanted == State.RUNG and state == State.SAILING or wanted == State.GIVEN and is_listening():
		_decide(wanted)


func _decide(next: State) -> void:
	_party.tale.say_last(next)
	_become(next)


func _become(next: State) -> void:
	if next == state:
		return
	state = next
	_since = 0.0
	match state:
		State.RUNG:
			_tolls = 0
			_spoken = 0
		State.GIVEN:
			captain.tell(Tale.lines("last.bell"))
			if _is_within(EARSHOT):
				_hud.hush() # so you can read what she says
				_sounds.play("paper")
		State.SUNK: _end(Captain.Ending.SUNK)
		State.LATE:
			if _is_within(EARSHOT):
				_hud.say(Tale.line("last.late"), Hud.PLAIN, 7.0)


func _begin() -> void:
	state = State.SAILING
	_since = 0.0
	_stopped = 0.0
	_left = PATIENCE
	_shouts = 0
	_leap = -1.0
	_man_her()
	if _is_within(NEAR):
		_hud.say(Tale.line("last.rises"), Hud.BAD, 6.0)


func _on_stopped() -> void:
	for local in crew:
		local.person.pose = Person.Pose.STAND
	if not _is_within(EARSHOT):
		return
	_hud.say(Tale.line("last.stops"), Hud.GOLD, 5.0)
	_sounds.play("bell", 0.6, 0.6)
	await get_tree().create_timer(4.0, false).timeout
	if ship.mood == SkeletonShip.Mood.STOPPED and state == State.SAILING:
		_hud.explain(Tale.line("last.choice"), 12.0)


## She doesn't wait for ever, but she won't go while there's somebody aboard.
func _wait_for_you(delta: float) -> void:
	_stopped += delta
	var has_visitors := is_on_her() or not _party.aboard(ship).is_empty()
	ship.is_spared = has_visitors or state != State.SAILING or _stopped < GRACE
	if ship.is_copy:
		return
	if state == State.GIVEN:
		if _since > _how_long(Tale.lines("last.bell")):
			_skeletons.let_sink(ship, _flotsam)
	elif has_visitors:
		_left = maxf(_left, PATIENCE * 0.5)
	else:
		_left -= delta
		if _left <= 0.0:
			_decide(State.LATE)
			_skeletons.let_sink(ship, _flotsam)


func _on_sunk() -> void:
	for local in crew:
		local.hide()
	if state == State.GIVEN:
		_leap = 0.0
		_end(Captain.Ending.SAVED)
	elif state in [State.SAILING, State.RUNG] and not ship.is_copy:
		_decide(State.SUNK)


func _end(ending: Captain.Ending) -> void:
	if _you.ending == Captain.Ending.NONE and _quests.has_every_page() and _is_within(NEAR):
		_you.ending = ending
		ended.emit(ending)


func _is_within(reach: float) -> bool:
	return _party.place == Mate.Place.WORLD and ship.distance_to(_player.global_position) < reach


# --- The people aboard ----------------------------------------------------------------

func _crew_her() -> void:
	var spots := ship.model.crew_spots
	for i in spots.size():
		var local := Local.new(Person.Kind.SKELETON, i, Person.Pose.STAND)
		local.person.rank = 1 + i % 2
		ship.add_child(local)
		local.remove_from_group("locals") # they've got nothing to say about swords
		local.position = spots[i]
		local.rotation.y = -PI * 0.5 * signf(spots[i].x) + 0.4 * i
		crew.append(local)
	captain = Storyteller.new("", Person.Kind.BELL, LOST, Person.Pose.STEER)
	ship.add_child(captain)
	captain.remove_from_group("locals")
	captain.spot.enabled = false
	_man_her()


## Everybody at their posts, as they were before.
func _man_her() -> void:
	for local in crew:
		local.show()
		local.person.pose = Person.Pose.STAND
	captain.show()
	captain.position = _at_the_wheel()
	captain.rotation = Vector3.ZERO
	_look_like(LOST)
	captain.person.pose = Person.Pose.STEER


func _at_the_wheel() -> Vector3:
	return ship.model.eye + Vector3(0.0, -ShipModel.EYE_HEIGHT, -0.65)


func _look_like(look: int) -> void:
	if captain.person.look_seed == look:
		return
	var before := captain.person
	captain.person = Person.make(Person.Kind.BELL, look, before.pose)
	captain.add_child(captain.person)
	before.queue_free()


## What she shouts across while you're fighting.
func _shout() -> void:
	if _shouts >= SHOUTS.size() or ship.hull / ship.max_hull() > SHOUTS[_shouts] or not _is_within(EARSHOT):
		return
	if _shouts == 0 and _since < 14.0: # once she's had a look at you
		return
	_shouts += 1
	_hud.say(Tale.line("last.shout.%d" % _shouts), Hud.PLAIN, 5.0)


func _when_they_go() -> float:
	return 1.2 + BETWEEN_CREW * mini(crew.size(), Tale.lines("last.crew").size())


## The bell rings, they remember who they were, and one after another they let go.
func _let_go(delta: float) -> void:
	if _tolls < TOLLS and _since > _tolls * BETWEEN_TOLLS:
		_tolls += 1
		_sounds.play_at("toll", ship.to_global(ship.model.bell), 1.0, 1.15)
		if is_on_her():
			_player.shake(0.12)
	var lines := Tale.lines("last.crew")
	var talking := mini(crew.size(), lines.size())
	if _spoken < talking and _since > 1.2 + _spoken * BETWEEN_CREW:
		crew[_spoken].say(lines[_spoken], 4.2)
		_spoken += 1
	var gone := _since - _when_they_go() - 1.0
	if gone < 0.0:
		return
	if _spoken == talking:
		_spoken += 1
		if _is_within(EARSHOT):
			_hud.say(Tale.line("last.crew_gone"), Hud.PLAIN, 5.0)
			_sounds.play("chime", 0.9, 0.7)
	for i in crew.size():
		if crew[i].visible and gone > i * 0.45:
			crew[i].hide()
			Burst.glitter(ship, crew[i].position + Vector3.UP * 1.1, SPIRIT, 1.3)
	captain.person.pose = Person.Pose.STAND
	_face_you(delta)


func _face_you(delta: float) -> void:
	var to := ship.to_local(_player.global_position) - captain.position
	captain.rotation.y = lerp_angle(captain.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-4.0 * delta))


func _how_long(lines: Array[String]) -> float:
	var seconds := 0.0
	for line in lines:
		seconds += Storyteller.PAUSE + Storyteller.READ * line.length()
	return seconds


## She reads her own handwriting, and it all comes back. Then it's over the side, on the left: he never let her turn that way.
func _say_goodbye(delta: float) -> void:
	var lines := Tale.lines("last.bell")
	if captain.person.look_seed == LOST and _since > _how_long([lines[0]] as Array[String]):
		_look_like(FOUND)
		Burst.glitter(ship, captain.position + captain.basis * Vector3(0.0, 0.9, -1.3), SPIRIT, 1.2)
		_sounds.play_at("chime", captain.global_position, 1.0, 0.9)
	if _leap < 0.0:
		_face_you(delta)
		return
	if _leap >= 1.0:
		return
	_leap = minf(_leap + delta / LEAP, 1.0)
	var start := _at_the_wheel()
	var edge := ship.model.keep_on_deck(Vector3(-ship.type.beam, start.y, start.z), 0.3)
	var run := minf(_leap / 0.45, 1.0)
	var flight := maxf((_leap - 0.45) / 0.55, 0.0)
	captain.position = start.lerp(edge, run) + Vector3(-3.4 * flight, 1.3 * sin(minf(flight * 1.6, 1.0) * PI) - (start.y + 1.5) * flight * flight + ShipShape.RAIL_HEIGHT * sin(minf(run, 1.0) * PI * 0.5) * float(flight > 0.0), 0.0)
	captain.rotation.y = lerp_angle(captain.rotation.y, PI * 0.5, 1.0 - exp(-12.0 * delta))
	captain.person.pose = Person.Pose.LEAP if flight > 0.0 else Person.Pose.WALK
	captain.person.pace = 3.0
	if _leap >= 1.0:
		captain.hide()
		var spot := captain.global_position
		Burst.splash(_skeletons, Vector3(spot.x, _ocean.height_at(spot), spot.z), 0.5)
		_sounds.play_at("splash", spot)
