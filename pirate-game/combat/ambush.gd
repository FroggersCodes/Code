class_name Ambush
extends Skirmish
## What happens when you start digging for treasure. Its guardians climb out of the ground in
## waves, and you can't carry on digging until you've beaten them all. Whoever was digging runs it,
## and friends who are close by are in it too.

signal began(threat: Threat)
signal beaten(threat: Threat)
signal stepped(step: Step) # for the other computers

## What can happen in one.
enum Step { WAKE, WAVE, BREATHE, WIN, SLEEP, CALL }

const BREAK := 3.5 # seconds between waves
const BREATHER := 35.0 # health you get back when you've beaten a wave
const TOO_FAR := 55.0 # metres. They go back to sleep if you run away.
const NOT_ON_TOP := 4.0 # metres from you where they won't climb out
const MORE := 0.5 # how much bigger a wave gets for every friend who's there

## The one they're guarding, while they're awake.
var treasure: Treasure
var threat: Threat
var middle := Vector3.ZERO # where the X is
var wave := 0 # counting from 1
## How many are left in this wave, on a copy. Its owner's computer keeps it up to date.
var left_there := 0

var _world: World
var _island: Island
var _coming: Array[Foe] = [] # who still has to climb out
var _next_one := 0.0
var _break := 0.0
var _peek := 0.0


func set_up_on(world: World) -> void:
	_world = world
	boss_called.connect(_on_called_for_help)


func is_on() -> bool:
	return threat != null


## True if you're in it.
func is_yours() -> bool:
	return is_on() and _is_here(_player)


## How many you still have to beat in this wave.
func left() -> int:
	return left_there if is_copy else standing().size() + _coming.size()


## You have to be on the island to be in the fight.
func _is_here(who: Node3D) -> bool:
	if not is_on() or who == _player and party and party.place != Mate.Place.WORLD or who is Mate and who.place != Mate.Place.WORLD:
		return false
	var is_aboard: bool = who.on != null if who is Mate else _player.is_aboard()
	return not is_aboard and World.flat_distance(who.global_position, middle) <= TOO_FAR


func _say(text: String, color: Color, seconds: float) -> void:
	if is_yours():
		_hud.say(text, color, seconds)


# --- What happens in it ---------------------------------------------------------------
# A copy does the same as the one it's a copy of, when it hears about it.

## Wakes them up.
func begin(disturbed: Treasure) -> void:
	stop()
	treasure = disturbed
	threat = Threat.of(treasure.scroll.level)
	at_once = threat.at_once
	middle = treasure.position
	_island = treasure.island
	wave = 0
	left_there = 0
	_break = 2.0
	_is_over = false
	treasure.wake()
	made_noise.emit("rumble", middle, 1.0)
	Burst.dust(self, middle, Color("8d7f69"), 1.0)
	if is_yours():
		_player.shake(0.9)
	_say("The ground trembles! Threat level %d" % threat.level, Threat.color(threat.level), 3.0)
	began.emit(threat)
	stepped.emit(Step.WAKE)


## Sends everyone back into the ground, and the treasure's guarded again.
func stop() -> void:
	if not is_on():
		return
	for guardian in guardians:
		guardian.leave()
	if is_instance_valid(treasure):
		treasure.rest_again()
	_forget_it()
	stepped.emit(Step.SLEEP)


## The next ones climb out.
func call_wave() -> void:
	made_noise.emit("toll", _player.global_position if is_yours() else middle, 1.0)
	if threat.waves.size() > 1:
		_say("The last wave!" if wave == threat.waves.size() else "Wave %d of %d" % [wave, threat.waves.size()], Threat.color(threat.level), 2.5)
	stepped.emit(Step.WAVE)


## You've beaten a wave, so you can catch your breath.
func breathe() -> void:
	if is_yours():
		_fighter.heal(BREATHER)
	stepped.emit(Step.BREATHE)


func win() -> void:
	var won := threat
	_say("They're all in pieces. Dig it up!", Hud.GOLD, 4.0)
	if is_instance_valid(treasure):
		treasure.is_safe = true
	_forget_it()
	beaten.emit(won)
	stepped.emit(Step.WIN)


## The captain wants more of his crew.
func call_help() -> void:
	_say("The Dead Captain calls his crew!", Hud.BAD, 3.0)
	made_noise.emit("toll", _player.global_position if is_yours() else middle, 0.8)
	stepped.emit(Step.CALL)


func _forget_it() -> void:
	treasure = null
	threat = null
	_coming.clear()


# --- Running it -----------------------------------------------------------------------

func update(delta: float) -> void:
	act(delta)
	if is_copy:
		return
	if not is_on():
		_get_ready(delta)
		return
	if crowd().is_empty():
		if not party or party.place == Mate.Place.WORLD:
			_hud.say("The skeletons sink back into the ground.", Hud.PLAIN, 3.5)
		stop()
		return
	if _is_over:
		return
	_send_them_up(delta)
	if left() == 0:
		if _break == BREAK:
			breathe()
		_break -= delta
		if _break <= 0.0:
			_next_wave()


func _next_wave() -> void:
	if wave == threat.waves.size():
		win()
		return
	wave += 1
	_break = BREAK
	_next_one = 0.0
	var foes := threat.waves[wave - 1].foes
	_coming.assign(foes)
	var common := foes.filter(func(foe: Foe) -> bool: return not foe.is_boss)
	for i in roundi(foes.size() * MORE * maxi(people().size() - 1, 0)):
		_coming.append(common[i % common.size()])
	call_wave()


## Gets the skeletons drawn while you're still on your way.
func _get_ready(delta: float) -> void:
	_peek -= delta
	if _peek > 0.0:
		return
	_peek = 0.6
	for near: Treasure in get_tree().get_nodes_in_group("treasures"):
		var away := World.flat_distance(near.position, _player.global_position)
		if away < 160.0:
			for each in Threat.of(near.scroll.level).waves:
				prepare(each.foes, away)


func _send_them_up(delta: float) -> void:
	_next_one -= delta
	if _coming.is_empty() or _next_one > 0.0:
		return
	_next_one = randf_range(0.25, 0.55)
	add_one(_coming.pop_front())


func add_one(foe: Foe) -> void:
	add(foe, _island, _somewhere_close())


func _bring_in(foe: Foe, look: int, ground: Footing, where: Vector3) -> Guardian:
	var guardian := super(foe, look, ground, where)
	Burst.clods(self, where, Treasure.SOIL)
	made_noise.emit("dig", where, 0.7)
	return guardian


## A clear spot around the X, but not right on top of anybody.
func _somewhere_close() -> Vector3:
	var center := _island.to_local(middle)
	var feet := crowd().map(func(who: Node3D) -> Vector3: return _island.to_local(who.global_position))
	var spot := Vector2.ZERO
	for attempt in 40:
		spot = Vector2(center.x, center.z) + Vector2.from_angle(randf() * TAU) * randf_range(4.5, 9.0 + attempt * 0.15)
		if feet.any(func(you: Vector3) -> bool: return spot.distance_to(Vector2(you.x, you.z)) < NOT_ON_TOP):
			continue
		if _island.ground(spot.x, spot.y) < 0.3 or not _island.is_walkable(spot.x, spot.y):
			continue
		var is_taken := standing().any(func(other: Guardian) -> bool: return _island.to_local(other.position).distance_to(_island.on_ground(spot.x, spot.y)) < 2.0)
		if not is_taken:
			break
	return _island.to_global(_island.on_ground(spot.x, spot.y))


func _on_called_for_help() -> void:
	call_help()
	var crew: Array[Foe] = threat.waves[0].foes
	_coming.append_array(crew.slice(0, 2))
