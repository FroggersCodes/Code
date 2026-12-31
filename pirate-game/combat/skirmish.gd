class_name Skirmish
extends Node3D
## A fight with skeletons: who's in it, whose turn it is to attack, and what their blows and
## shots do to you. An Ambush is one over some treasure, and the dungeon has its own.

signal made_noise(title: String, where: Vector3, pitch: float)
signal broke(guardian: Guardian) # you've knocked one to pieces
signal boss_called

const LOOKS := 3 # how many different ones there are of each kind

var guardians: Array[Guardian] = []
## How many can attack at the same time.
var at_once := 2

var _player: Player
var _fighter: Fighter
var _hud: Hud
var _is_over := false # they've won, and they're celebrating


func set_up(player: Player, fighter: Fighter, hud: Hud) -> void:
	_player = player
	_fighter = fighter
	_hud = hud


func standing() -> Array[Guardian]:
	return guardians.filter(func(guardian: Guardian) -> bool: return guardian.is_standing())


## The one with a health bar at the top of the screen, if it's here.
func boss() -> Guardian:
	for guardian in standing():
		if guardian.foe.is_boss:
			return guardian
	return null


## They've beaten you.
func celebrate() -> void:
	_is_over = true
	for guardian in guardians:
		guardian.cheer()


## Moves everyone. Called once a frame, after you've moved.
func act(delta: float) -> void:
	for i in range(guardians.size() - 1, -1, -1):
		if guardians[i].is_gone:
			guardians[i].queue_free()
			guardians.remove_at(i)
	for guardian in guardians:
		guardian.update(_player, guardians, delta)
		guardian.make_room(_player.global_position)
	if not _is_over:
		_take_turns()


## Brings one in, climbing out of the ground.
func add(foe: Foe, ground: Footing, where: Vector3) -> Guardian:
	var guardian := Guardian.make(foe, randi_range(1, LOOKS), ground, where)
	guardian.made_noise.connect(func(title: String, pitch: float) -> void: made_noise.emit(title, guardian.position + Vector3.UP, pitch))
	guardian.landed.connect(_on_landed)
	guardian.fired.connect(_on_fired)
	guardian.broke.connect(_on_broke)
	guardian.called_for_help.connect(boss_called.emit)
	guardians.append(guardian)
	add_child(guardian)
	guardian.person.build()
	guardian.look_at(_player.global_position * Vector3(1, 0, 1) + Vector3.UP * guardian.position.y)
	return guardian


## Gets skeletons drawn before they're needed. `away` is how far from you they'll be, so that the
## closest ones go first.
static func prepare(foes: Array[Foe], away: float) -> void:
	for foe in foes:
		for look in range(1, LOOKS + 1):
			Person.prepare(Person.Kind.SKELETON, look, foe.rank, foe.weapon_for(look), away)


## Only a few can attack at once. The closest ones go first.
func _take_turns() -> void:
	var busy := standing().filter(func(guardian: Guardian) -> bool: return guardian.has_turn).size()
	var waiting := standing().filter(func(guardian: Guardian) -> bool: return guardian.is_waiting() and not guardian.has_turn)
	waiting.sort_custom(func(a: Guardian, b: Guardian) -> bool:
		return a.position.distance_squared_to(_player.global_position) < b.position.distance_squared_to(_player.global_position))
	for guardian: Guardian in waiting:
		if busy >= at_once:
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
	broke.emit(guardian)
