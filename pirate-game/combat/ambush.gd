class_name Ambush
extends Skirmish
## What happens when you start digging for treasure. Its guardians climb out of the ground in
## waves, and you can't carry on digging until you've beaten them all.

signal began(threat: Threat)
signal beaten(threat: Threat)

const BREAK := 3.5 # seconds between waves
const BREATHER := 35.0 # health you get back when you've beaten a wave
const TOO_FAR := 55.0 # metres. They go back to sleep if you run away.

## The one they're guarding, while they're awake.
var treasure: Treasure
var threat: Threat
var wave := 0 # counting from 1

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
	return treasure != null


## Wakes them up.
func begin(disturbed: Treasure) -> void:
	stop()
	treasure = disturbed
	threat = Threat.of(treasure.scroll.level)
	at_once = threat.at_once
	_island = _world.island_named(treasure.scroll.island)
	wave = 0
	_break = 2.0
	_is_over = false
	_player.shake(0.9)
	made_noise.emit("rumble", treasure.position, 1.0)
	Burst.dust(self, treasure.position, Color("8d7f69"), 1.0)
	_hud.say("The ground trembles! Threat level %d" % threat.level, Threat.color(threat.level), 3.0)
	began.emit(threat)


## Sends everyone back into the ground, and the treasure's guarded again.
func stop() -> void:
	for guardian in guardians:
		guardian.leave()
	if is_instance_valid(treasure):
		treasure.rest_again()
	treasure = null
	threat = null
	_coming.clear()
	_hud.show_fight(null)


func update(delta: float) -> void:
	act(delta)
	if not is_on():
		_get_ready(delta)
		return
	if _is_over:
		return
	if _player.is_aboard() or World.flat_distance(_player.global_position, treasure.position) > TOO_FAR:
		_hud.say("The skeletons sink back into the ground.", Hud.PLAIN, 3.5)
		stop()
		return
	_send_them_up(delta)
	var left := standing().size() + _coming.size()
	if left == 0:
		if _break == BREAK:
			_fighter.heal(BREATHER)
		_break -= delta
		if _break <= 0.0:
			_next_wave()
	_hud.show_fight(threat, wave, left, boss())


func _next_wave() -> void:
	if wave == threat.waves.size():
		var won := treasure
		var how := threat
		treasure = null
		threat = null
		_hud.show_fight(null)
		_hud.say("They're all in pieces. Dig it up!", Hud.GOLD, 4.0)
		won.is_safe = true
		beaten.emit(how)
		return
	wave += 1
	_break = BREAK
	_next_one = 0.0
	_coming.assign(threat.waves[wave - 1].foes)
	made_noise.emit("toll", _player.global_position, 1.0)
	if threat.waves.size() > 1:
		_hud.say("The last wave!" if wave == threat.waves.size() else "Wave %d of %d" % [wave, threat.waves.size()], Threat.color(threat.level), 2.5)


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
	var guardian := add(foe, _island, _somewhere_close())
	Burst.clods(self, guardian.position, Treasure.SOIL)
	made_noise.emit("dig", guardian.position, 0.7)


## A clear spot around the X, but not right on top of you.
func _somewhere_close() -> Vector3:
	var middle := _island.to_local(treasure.position)
	var you := _island.to_local(_player.global_position)
	var spot := Vector2.ZERO
	for attempt in 40:
		spot = Vector2(middle.x, middle.z) + Vector2.from_angle(randf() * TAU) * randf_range(4.5, 9.0 + attempt * 0.15)
		if spot.distance_to(Vector2(you.x, you.z)) < 4.0 or _island.ground(spot.x, spot.y) < 0.3 or not _island.is_walkable(spot.x, spot.y):
			continue
		var is_taken := standing().any(func(other: Guardian) -> bool: return _island.to_local(other.position).distance_to(_island.on_ground(spot.x, spot.y)) < 2.0)
		if not is_taken:
			break
	return _island.to_global(_island.on_ground(spot.x, spot.y))


func _on_called_for_help() -> void:
	_hud.say("The Dead Captain calls his crew!", Hud.BAD, 3.0)
	made_noise.emit("toll", _player.global_position, 0.8)
	var crew: Array[Foe] = threat.waves[0].foes
	_coming.append_array(crew.slice(0, 2))
