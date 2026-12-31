class_name Ambush
extends Node3D
## What happens when you start digging for treasure. Its guardians climb out of the ground in
## waves, and you can't carry on digging until you've beaten them all.

signal made_noise(title: String, where: Vector3, pitch: float)
signal began(threat: Threat)
signal beaten(threat: Threat)

const BREAK := 3.5 # seconds between waves
const BREATHER := 35.0 # health you get back when you've beaten a wave
const TOO_FAR := 55.0 # metres. They go back to sleep if you run away.
const LOOKS := 3 # how many different ones there are of each kind

## The one they're guarding, while they're awake.
var treasure: Treasure
var threat: Threat
var wave := 0 # counting from 1
var guardians: Array[Guardian] = []

var _player: Player
var _fighter: Fighter
var _hud: Hud
var _world: World
var _island: Island
var _coming: Array[Foe] = [] # who still has to climb out
var _next_one := 0.0
var _break := 0.0
var _is_over := false # they've won, and they're celebrating
var _peek := 0.0


func set_up(player: Player, fighter: Fighter, hud: Hud, world: World) -> void:
	_player = player
	_fighter = fighter
	_hud = hud
	_world = world


func is_on() -> bool:
	return treasure != null


func standing() -> Array[Guardian]:
	return guardians.filter(func(guardian: Guardian) -> bool: return guardian.is_standing())


## Wakes them up.
func begin(disturbed: Treasure) -> void:
	stop()
	treasure = disturbed
	threat = Threat.of(treasure.scroll.level)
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


## They've beaten you.
func celebrate() -> void:
	_is_over = true
	for guardian in guardians:
		guardian.cheer()


func update(delta: float) -> void:
	for i in range(guardians.size() - 1, -1, -1):
		if guardians[i].is_gone:
			guardians[i].queue_free()
			guardians.remove_at(i)
	for guardian in guardians:
		guardian.update(_player, guardians, delta)
		guardian.make_room(_player.global_position)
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
	_take_turns()
	var left := standing().size() + _coming.size()
	if left == 0:
		if _break == BREAK:
			_fighter.heal(BREATHER)
		_break -= delta
		if _break <= 0.0:
			_next_wave()
	var boss: Guardian = null
	for guardian in standing():
		if guardian.foe.is_boss:
			boss = guardian
	_hud.show_fight(threat, wave, left, boss)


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


# --- Who's there ----------------------------------------------------------------------

## Gets the skeletons drawn while you're still on your way.
func _get_ready(delta: float) -> void:
	_peek -= delta
	if _peek > 0.0:
		return
	_peek = 0.6
	for near: Treasure in get_tree().get_nodes_in_group("treasures"):
		var away := World.flat_distance(near.position, _player.global_position)
		if away > 160.0:
			continue
		for each in Threat.of(near.scroll.level).waves:
			for foe in each.foes:
				for look in range(1, LOOKS + 1):
					Person.prepare(Person.Kind.SKELETON, look, foe.rank, foe.weapon_for(look), away)


func _send_them_up(delta: float) -> void:
	_next_one -= delta
	if _coming.is_empty() or _next_one > 0.0:
		return
	_next_one = randf_range(0.25, 0.55)
	add_one(_coming.pop_front())


func add_one(foe: Foe) -> void:
	var guardian := Guardian.make(foe, randi_range(1, LOOKS), _island, _somewhere_close())
	guardian.made_noise.connect(func(title: String, pitch: float) -> void: made_noise.emit(title, guardian.position + Vector3.UP, pitch))
	guardian.landed.connect(_on_landed)
	guardian.fired.connect(_on_fired)
	guardian.broke.connect(_on_broke)
	guardian.called_for_help.connect(_on_called_for_help)
	guardians.append(guardian)
	add_child(guardian)
	guardian.person.build()
	guardian.look_at(_player.global_position * Vector3(1, 0, 1) + Vector3.UP * guardian.position.y)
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


## Only a few can attack at once. The closest ones go first.
func _take_turns() -> void:
	var busy := standing().filter(func(guardian: Guardian) -> bool: return guardian.has_turn).size()
	var waiting := standing().filter(func(guardian: Guardian) -> bool: return guardian.is_waiting() and not guardian.has_turn)
	waiting.sort_custom(func(a: Guardian, b: Guardian) -> bool:
		return a.position.distance_squared_to(_player.global_position) < b.position.distance_squared_to(_player.global_position))
	for guardian: Guardian in waiting:
		if busy >= threat.at_once:
			return
		guardian.has_turn = true
		busy += 1


# --- Blows and shots ------------------------------------------------------------------

func _on_landed(guardian: Guardian) -> void:
	var to := _player.global_position - guardian.position
	var flat := to * Vector3(1, 0, 1)
	if _is_over or flat.length() > guardian.foe.reach + 0.25 or absf(to.y) > 1.7 or flat.normalized().dot(-guardian.global_basis.z) < 0.5:
		return
	var damage := guardian.foe.damage * (1.5 if guardian.is_slamming() else 1.0)
	match _fighter.take_blow(damage, guardian.position, guardian.is_slamming()):
		Fighter.Outcome.PERFECT:
			made_noise.emit("clash", _player.global_position + Vector3.UP, 1.15)
			Burst.sparks(self, _player.camera.global_position + _player.look_direction() * 0.9)
			guardian.reel(1.5)
		Fighter.Outcome.BLOCKED:
			made_noise.emit("clash", _player.global_position + Vector3.UP, 0.9)
			Burst.sparks(self, _player.camera.global_position + _player.look_direction() * 0.9)


## Its aim lags behind you, so it misses if you keep moving sideways.
func _on_fired(guardian: Guardian) -> void:
	var from := guardian.muzzle()
	var way := (guardian.aim_at + Vector3.UP * 1.1 - from).normalized()
	way = (way + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.012).normalized()
	made_noise.emit("pistol", from, 0.9)
	Burst.smoke(self, from, way, 0.18)
	var line := PhysicsRayQueryParameters3D.create(from, from + way * 60.0, 1, [_player.get_rid()])
	var wall := get_world_3d().direct_space_state.intersect_ray(line)
	var chest := _player.global_position + Vector3.UP * 1.0
	var along := maxf((chest - from).dot(way), 0.0)
	var miss := chest - (from + way * along)
	if not wall.is_empty() and from.distance_to(wall.position) < along:
		Burst.dust(self, wall.position, Color("8d7f69"), 0.2)
	elif not _is_over and Vector2(miss.x, miss.z).length() < 0.42 and absf(miss.y) < 0.9:
		_fighter.take_shot(guardian.foe.damage, from)
	elif not wall.is_empty():
		Burst.dust(self, wall.position, Color("8d7f69"), 0.2)


func _on_broke(guardian: Guardian) -> void:
	Burst.chips(self, guardian.position + Vector3.UP * 1.1, 26)


func _on_called_for_help() -> void:
	_hud.say("The Dead Captain calls his crew!", Hud.BAD, 3.0)
	made_noise.emit("toll", _player.global_position, 0.8)
	var crew: Array[Foe] = threat.waves[0].foes
	_coming.append_array(crew.slice(0, 2))
