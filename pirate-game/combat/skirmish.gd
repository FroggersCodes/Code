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


## Forgets the last fight.
func start_again() -> void:
	_is_over = false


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
	if guardian.foe.quakes and guardian.is_slamming():
		var where := guardian.position - guardian.global_basis.z * guardian.foe.reach * 0.7
		quake(where, guardian.foe.damage * 0.75)
		if guardian.foe.quakes_twice:
			get_tree().create_timer(0.95, false).timeout.connect(func() -> void:
				if not _is_over:
					quake(where, guardian.foe.damage * 0.75))
	if _is_over or flat.length() > guardian.foe.reach + 0.25 or absf(to.y) > 1.7 or flat.normalized().dot(-guardian.global_basis.z) < 0.5:
		return
	var damage := guardian.foe.damage * (1.5 if guardian.is_slamming() else 1.0)
	match _fighter.take_blow(damage, guardian.position, guardian.is_slamming()):
		Fighter.Outcome.PERFECT:
			made_noise.emit("clash", _player.global_position + Vector3.UP, 1.15)
			Burst.sparks(self, _player.camera.global_position + _player.look_direction() * 0.9)
			guardian.reel(1.5)
			if _fighter.powers.thunder > 0.0:
				_thunderclap(_fighter.powers.thunder)
		Fighter.Outcome.BLOCKED:
			made_noise.emit("clash", _player.global_position + Vector3.UP, 0.9)
			Burst.sparks(self, _player.camera.global_position + _player.look_direction() * 0.9)


## Its aim lags behind you, so it misses if you keep moving sideways.
func _on_fired(guardian: Guardian) -> void:
	if guardian.foe.throws:
		throw_bomb(guardian)
		return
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
	if guardian.is_melted:
		Burst.fireball(self, guardian.position + Vector3.UP * 0.6, 1.4)
	else:
		if guardian.foe.bursts and not _is_over:
			add_blast(guardian.position, guardian.ground(), 2.7, 1.25, 18.0, 40.0)
		if _fighter.powers.blasts > 0.0:
			add_blast(guardian.position, guardian.ground(), 3.2, 0.3, 0.0, _fighter.powers.blasts)
	if _fighter.powers.feast > 0.0:
		_fighter.heal(_fighter.powers.feast)
	broke.emit(guardian)


# --- Things that go bang --------------------------------------------------------------

## Everyone inside gets hurt and thrown back. Anything you could smash gets smashed.
func explode(where: Vector3, radius: float, to_you: float, to_them: float) -> void:
	made_noise.emit("boom", where, randf_range(0.9, 1.1))
	Burst.fireball(self, where + Vector3.UP * 0.5, radius * 0.9)
	_shake_you(where, radius)
	if to_you > 0.0 and is_near_you(where, radius):
		_fighter.burn(to_you, where)
		_player.push_from(where, 5.0)
	hurt_them(where, radius, to_them)
	for thing: Breakable in get_tree().get_nodes_in_group("breakables"):
		if not thing.is_broken and thing is not Bomb and thing.is_visible_in_tree() and thing.heart().distance_to(where) < radius + thing.radius:
			thing.hurt(200.0, where)


## A jet of fire out of the floor.
func erupt(blast: Blast) -> void:
	made_noise.emit("flames", blast.global_position, randf_range(0.9, 1.1))
	Burst.geyser(self, blast.global_position, blast.radius * 0.8)
	if blast.damage > 0.0 and is_near_you(blast.global_position, blast.radius):
		_fighter.burn(blast.damage, blast.global_position)
	hurt_them(blast.global_position, blast.radius, blast.to_them)


func hurt_them(where: Vector3, radius: float, amount: float) -> void:
	if amount <= 0.0:
		return
	for guardian in standing():
		var to := (guardian.position - where) * Vector3(1, 0, 1)
		if to.length() < radius + 0.3 * guardian.foe.size and absf(guardian.position.y - where.y) < 2.5:
			guardian.hurt(amount, to.normalized() * 7.0, true)


func is_near_you(where: Vector3, radius: float) -> bool:
	var to := _player.global_position - where
	return Vector2(to.x, to.z).length() < radius and to.y > -1.5 and to.y < 2.2


## A circle on the floor that goes off after `seconds`.
func add_blast(where: Vector3, ground: Footing, radius: float, seconds: float, to_you: float, to_them: float, is_vent := false, falls := false) -> Blast:
	var blast := Blast.make(ground, Vector3(where.x, ground.height_at(where), where.z), radius, seconds, to_you, to_them)
	blast.is_vent = is_vent
	blast.falls = falls
	blast.went_off.connect(func(done: Blast) -> void:
		if done.is_vent:
			erupt(done)
		else:
			explode(done.position, done.radius, done.damage, done.to_them))
	add_child(blast)
	return blast


func throw_bomb(guardian: Guardian) -> void:
	var from := guardian.person.to_global(Vector3(0.25, 1.75, -0.35))
	made_noise.emit("swing", from, 0.7)
	var bomb := Bomb.throw(guardian.ground(), from, guardian.aim_at)
	bomb.damage = guardian.foe.damage
	bomb.went_off.connect(func(done: Bomb) -> void: explode(done.global_position, Bomb.RADIUS, done.damage, done.to_them))
	bomb.struck.connect(func(where: Vector3) -> void: made_noise.emit("clang", where, 1.6))
	add_child(bomb)


## A ring that runs out along the floor from here.
func quake(where: Vector3, damage: float, reach := 15.0) -> void:
	made_noise.emit("boom", where, 0.7)
	Burst.dust(self, where + Vector3.UP * 0.2, Color("6f6259"), 1.0)
	_shake_you(where, 7.0)
	var wave := Shockwave.make(_player, where + Vector3.UP * 0.06, reach)
	wave.caught_you.connect(func(middle: Vector3) -> void:
		if not _is_over:
			_fighter.burn(damage, middle)
			_player.push_from(middle, 4.0))
	add_child(wave)


func _thunderclap(damage: float) -> void:
	var where := _player.global_position
	made_noise.emit("boom", where, 1.5)
	Burst.glitter(self, where + Vector3.UP, Color("8fc7ff"), 2.0)
	for guardian in standing():
		var to := (guardian.position - where) * Vector3(1, 0, 1)
		if to.length() < 5.5:
			guardian.hurt(damage, to.normalized() * 6.0)
			guardian.reel(1.0)


func _shake_you(where: Vector3, size: float) -> void:
	_player.shake(clampf(size * 0.8 / maxf(where.distance_to(_player.global_position), 1.0), 0.0, 0.8))
