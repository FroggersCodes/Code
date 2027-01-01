class_name Skirmish
extends Node3D
## A fight with skeletons: who's in it, whose turn it is to attack, and what their blows and
## shots do to you. An Ambush is one over some treasure, and the dungeon has its own.
##
## When you're playing with friends, one computer runs a fight and the others follow along with a
## copy of it. Whoever runs it decides where the skeletons go, and when they swing, shoot and throw.
## What that does to you is always up to your own computer, so if you blocked it on your screen, you
## blocked it.

signal made_noise(title: String, where: Vector3, pitch: float)
signal broke(guardian: Guardian) # somebody's knocked one to pieces
signal boss_called

# For the other computers.
signal added(guardian: Guardian)
signal shot(guardian: Guardian, from: Vector3, way: Vector3)
signal threw(bomb: Bomb)
signal batted(bomb: Bomb)
signal laid(blast: Blast)
signal hit(guardian: Guardian, amount: float, push: Vector3, burns: bool, parried: bool) # you hit one of theirs
signal reeled(guardian: Guardian, seconds: float)

const YOU := -1 # goes where a friend's seat could be
const LOOKS := 3 # how many different ones there are of each kind
const LOYAL := 0.7 # you have to be this much closer than a friend before one comes after you instead
const SURROUNDED := 2.0 # metres. That's how much further they'd walk for every skeleton that isn't there yet.

## Your friends, if there are any.
var party: Party
## True if a friend's computer runs it.
var is_copy := false
var guardians: Array[Guardian] = []
## How many can attack the same person at the same time.
var at_once := 2

var _player: Player
var _fighter: Fighter
var _hud: Hud
var _is_over := false # they've won, and they're celebrating
var _last_id := 0
var _bombs: Dictionary[int, Bomb] = {}


func set_up(player: Player, fighter: Fighter, hud: Hud) -> void:
	_player = player
	_fighter = fighter
	_hud = hud


func standing() -> Array[Guardian]:
	return guardians.filter(func(guardian: Guardian) -> bool: return guardian.is_standing())


func find(id: int) -> Guardian:
	for guardian in guardians:
		if guardian.id == id:
			return guardian
	return null


## The one with a health bar at the top of the screen, if it's here.
func boss() -> Guardian:
	for guardian in standing():
		if guardian.foe.is_boss:
			return guardian
	return null


## Forgets who won.
func start_again() -> void:
	_is_over = false
	for guardian in guardians:
		guardian.stop_cheering()


## Takes everything away, right now.
func clear() -> void:
	for each in get_children():
		each.queue_free()
	guardians.clear()
	_bombs.clear()


## They've beaten you.
func celebrate() -> void:
	_is_over = true
	for guardian in guardians:
		guardian.cheer()


# --- Who's here -----------------------------------------------------------------------

## Everyone who's in this fight, even if they've been knocked out: you and your friends.
func crowd() -> Array[Node3D]:
	var list: Array[Node3D] = []
	if _is_here(_player):
		list.append(_player)
	if party:
		for mate in party.mates:
			if _is_here(mate):
				list.append(mate)
	return list


## The ones who are still on their feet.
func people() -> Array[Node3D]:
	return crowd().filter(is_up)


func is_up(who: Node3D) -> bool:
	return who.is_standing() if who is Mate else not _fighter.is_down


## `who` is you or a friend.
func _is_here(who: Node3D) -> bool:
	return who == _player or who.place == Mate.Place.DUNGEON


func _closest_to(where: Vector3) -> Node3D:
	var closest: Node3D = _player
	var away := INF
	for who in people():
		if who.global_position.distance_to(where) < away:
			closest = who
			away = who.global_position.distance_to(where)
	return closest


## A friend's leaving, so nobody should be after them any more.
func forget(mate: Mate) -> void:
	for guardian in guardians:
		if guardian.prey == mate:
			guardian.prey = _player


# --- Every frame ----------------------------------------------------------------------

## Moves everyone. Called once a frame, after you've moved.
func act(delta: float) -> void:
	for i in range(guardians.size() - 1, -1, -1):
		if guardians[i].is_gone:
			guardians[i].queue_free()
			guardians.remove_at(i)
	if is_copy:
		for guardian in guardians:
			guardian.follow(delta)
		return
	var everyone := crowd()
	var fighting := people()
	if _is_over and fighting: # somebody's back on their feet
		start_again()
	elif not _is_over and not fighting and everyone:
		celebrate()
	for guardian in guardians:
		_choose_prey(guardian, fighting)
		guardian.against = maxi(_how_many_at(guardian.ground(), true), 1)
		guardian.update(guardians, delta)
		guardian.make_room(_player.global_position)
		for who in everyone:
			if who != _player:
				guardian.make_room(who.global_position)
	if not _is_over:
		_take_turns()


## They go for whoever's closest, but they spread out a bit, and don't change their minds all the time.
func _choose_prey(guardian: Guardian, fighting: Array[Node3D]) -> void:
	if fighting.is_empty() or guardian.is_busy() and guardian.prey in fighting:
		return
	var best := fighting[0]
	var best_score := INF
	for who in fighting:
		var others := guardians.filter(func(other: Guardian) -> bool: return other != guardian and other.prey == who and other.is_standing()).size()
		var score := guardian.position.distance_to(who.global_position) * (LOYAL if who == guardian.prey else 1.0) + others * SURROUNDED
		if score < best_score:
			best_score = score
			best = who
	if best != guardian.prey:
		guardian.prey = best
		guardian.has_turn = false


## Only a few can go for the same person at once. The closest ones go first.
func _take_turns() -> void:
	var busy: Dictionary[Node3D, int] = {}
	var waiting: Array[Guardian] = []
	for guardian in standing():
		if guardian.has_turn:
			busy[guardian.prey] = busy.get(guardian.prey, 0) + 1
		elif guardian.is_waiting():
			waiting.append(guardian)
	waiting.sort_custom(func(a: Guardian, b: Guardian) -> bool:
		return a.position.distance_squared_to(a.prey.global_position) < b.position.distance_squared_to(b.prey.global_position))
	for guardian in waiting:
		if busy.get(guardian.prey, 0) < at_once:
			guardian.has_turn = true
			busy[guardian.prey] = busy.get(guardian.prey, 0) + 1


# --- Bringing them in -----------------------------------------------------------------

## Brings one in, climbing out of the ground. `share` is how much of its health it has left.
func add(foe: Foe, ground: Footing, where: Vector3, share := 1.0) -> Guardian:
	var guardian := _bring_in(foe, randi_range(1, LOOKS), ground, where)
	_last_id += 1
	guardian.id = _last_id
	guardian.fit_for(maxi(_how_many_at(ground), 1))
	guardian.health *= share
	_break_ground(guardian)
	added.emit(guardian)
	return guardian


## The same one that's just come up on a friend's computer.
func copy(id: int, foe: Foe, look: int, ground: Footing, where: Vector3, health: float, most_health: float) -> Guardian:
	var guardian := _bring_in(foe, look, ground, where)
	guardian.id = id
	guardian.is_copy = true
	guardian.health = health
	guardian.most_health = most_health
	guardian.copy_hurt.connect(hit.emit)
	guardian.copy_reeled.connect(reeled.emit)
	guardian.struck.connect(show_hit)
	_break_ground(guardian)
	return guardian


## How many of you there are to fight somebody who's coming up here.
func _how_many_at(_ground: Footing, is_up := false) -> int:
	return people().size() if is_up else crowd().size()


## What it looks like when somebody starts to climb out.
func _break_ground(_guardian: Guardian) -> void:
	pass


func _bring_in(foe: Foe, look: int, ground: Footing, where: Vector3) -> Guardian:
	var guardian := Guardian.make(foe, look, ground, where, _player)
	guardian.made_noise.connect(func(title: String, pitch: float) -> void: made_noise.emit(title, guardian.position + Vector3.UP, pitch))
	guardian.landed.connect(_on_landed)
	guardian.fired.connect(_on_fired)
	guardian.broke.connect(_on_broke)
	guardian.called_for_help.connect(boss_called.emit)
	guardians.append(guardian)
	add_child(guardian)
	guardian.person.build()
	guardian.look_at(_closest_to(where).global_position * Vector3(1, 0, 1) + Vector3.UP * guardian.position.y)
	return guardian


## Gets skeletons drawn before they're needed. `away` is how far from you they'll be, so that the
## closest ones go first.
static func prepare(foes: Array[Foe], away: float) -> void:
	for foe in foes:
		for look in range(1, LOOKS + 1):
			Person.prepare(Person.Kind.SKELETON, look, foe.rank, foe.weapon_for(look), away)


# --- Blows and shots ------------------------------------------------------------------

## Nothing hurts you once you're down.
func _spares_you() -> bool:
	return _is_over or _fighter.is_down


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
	if _spares_you() or flat.length() > guardian.foe.reach + 0.25 or absf(to.y) > 1.7 or flat.normalized().dot(-guardian.global_basis.z) < 0.5:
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
	fly(guardian.foe.damage, from, way)
	shot.emit(guardian, from, way)


## A ball out of one of their pistols.
func fly(damage: float, from: Vector3, way: Vector3) -> void:
	_show_shot(from, way)
	var line := PhysicsRayQueryParameters3D.create(from, from + way * 60.0, 1, [_player.get_rid()])
	var wall := get_world_3d().direct_space_state.intersect_ray(line)
	var chest := _player.global_position + Vector3.UP * 1.0
	var along := maxf((chest - from).dot(way), 0.0)
	var miss := chest - (from + way * along)
	if not wall.is_empty() and from.distance_to(wall.position) < along:
		Burst.dust(self, wall.position, Color("8d7f69"), 0.2)
	elif not _spares_you() and Vector2(miss.x, miss.z).length() < 0.42 and absf(miss.y) < 0.9:
		_fighter.take_shot(damage, from)
	elif not wall.is_empty():
		Burst.dust(self, wall.position, Color("8d7f69"), 0.2)


func _show_shot(from: Vector3, way: Vector3) -> void:
	made_noise.emit("pistol", from, 0.9)
	Burst.smoke(self, from, way, 0.18)


## True if they throw urchins here, not bombs.
func _is_in_the_sea() -> bool:
	return false


## A friend hit this one.
func show_hit(guardian: Guardian) -> void:
	var where := guardian.position + Vector3.UP * 1.2
	Burst.chips(self, where)
	made_noise.emit("crack", where, 1.0)


func _on_broke(guardian: Guardian) -> void:
	Burst.chips(self, guardian.position + Vector3.UP * 1.1, 26)
	if guardian.is_melted:
		Burst.fireball(self, guardian.position + Vector3.UP * 0.6, 1.4)
	else:
		if guardian.foe.bursts and not _is_over and not is_copy:
			add_blast(guardian.position, guardian.ground(), 2.7, 1.25, 18.0, 40.0)
		if guardian.hurt_by == YOU and _fighter.powers.blasts > 0.0:
			add_blast(guardian.position, guardian.ground(), 3.2, 0.3, 0.0, _fighter.powers.blasts)
	if guardian.hurt_by == YOU and _fighter.powers.feast > 0.0:
		_fighter.heal(_fighter.powers.feast)
	broke.emit(guardian)


# --- Things that go bang --------------------------------------------------------------
# They go off on everybody's screen, and each computer works out what they do to its own captain. What
# they do to the skeletons is up to whoever runs the fight.

## Everyone inside gets hurt and thrown back. Anything you could smash gets smashed. `by` is the seat
## of whoever it's thanks to.
func explode(where: Vector3, radius: float, to_you: float, to_them: float, by := YOU) -> void:
	made_noise.emit("boom", where, randf_range(0.9, 1.1))
	Burst.fireball(self, where + Vector3.UP * 0.5, radius * 0.9)
	_shake_you(where, radius)
	if to_you > 0.0 and is_near_you(where, radius) and not _fighter.is_down:
		_fighter.burn(to_you, where)
		_player.push_from(where, 5.0)
	hurt_them(where, radius, to_them, by)
	for thing: Breakable in get_tree().get_nodes_in_group("breakables"):
		if not thing.is_broken and thing is not Bomb and thing.is_visible_in_tree() and thing.heart().distance_to(where) < radius + thing.radius:
			thing.hurt(200.0, where)


## A jet of fire out of the floor.
func erupt(blast: Blast) -> void:
	made_noise.emit("flames", blast.global_position, randf_range(0.9, 1.1))
	Burst.geyser(self, blast.global_position, blast.radius * 0.8)
	if blast.damage > 0.0 and is_near_you(blast.global_position, blast.radius):
		_fighter.burn(blast.damage, blast.global_position)
	hurt_them(blast.global_position, blast.radius, blast.to_them, blast.by)


func hurt_them(where: Vector3, radius: float, amount: float, by := YOU) -> void:
	if amount <= 0.0 or is_copy:
		return
	for guardian in standing():
		var to := (guardian.position - where) * Vector3(1, 0, 1)
		if to.length() < radius + 0.3 * guardian.foe.size and absf(guardian.position.y - where.y) < 2.5:
			guardian.take(amount, to.normalized() * 7.0, true, by)


func is_near_you(where: Vector3, radius: float) -> bool:
	var to := _player.global_position - where
	return Vector2(to.x, to.z).length() < radius and to.y > -1.5 and to.y < 2.2


## A circle on the floor that goes off after `seconds`.
func add_blast(where: Vector3, ground: Footing, radius: float, seconds: float, to_you: float, to_them: float, is_vent := false, falls := false) -> Blast:
	var blast := lay(where, ground, radius, seconds, to_you, to_them, is_vent, falls)
	laid.emit(blast)
	return blast


## The same, but without telling anybody.
func lay(where: Vector3, ground: Footing, radius: float, seconds: float, to_you: float, to_them: float, is_vent := false, falls := false, by := YOU) -> Blast:
	var blast := Blast.make(ground, Vector3(where.x, ground.height_at(where), where.z), radius, seconds, to_you, to_them)
	blast.is_vent = is_vent
	blast.falls = falls
	blast.by = by
	blast.went_off.connect(func(done: Blast) -> void:
		if done.is_vent:
			erupt(done)
		else:
			explode(done.position, done.radius, done.damage, done.to_them, done.by))
	add_child(blast)
	return blast


func throw_bomb(guardian: Guardian) -> void:
	_last_id += 1
	threw.emit(lob(_last_id, guardian.ground(), guardian.person.to_global(Vector3(0.25, 1.75, -0.35)), guardian.aim_at, guardian.foe.damage))


## The same, but without telling anybody.
func lob(id: int, ground: Footing, from: Vector3, to: Vector3, damage: float) -> Bomb:
	made_noise.emit("swing", from, 0.7)
	var bomb := Bomb.throw(ground, from, to, _is_in_the_sea())
	bomb.id = id
	bomb.damage = damage
	bomb.went_off.connect(func(done: Bomb) -> void:
		_bombs.erase(id)
		explode(done.global_position, Bomb.RADIUS, done.damage, done.to_them, done.by))
	bomb.struck.connect(func(where: Vector3) -> void: made_noise.emit("crack" if bomb.is_urchin else "clang", where, 1.6))
	bomb.batted.connect(batted.emit)
	_bombs[id] = bomb
	add_child(bomb)
	return bomb


## A friend's sent a bomb flying.
func bat(id: int, from: Vector3, to: Vector3, by: int) -> void:
	if id in _bombs:
		_bombs[id].bat(from, to, by)


## A ring that runs out along the floor from here.
func quake(where: Vector3, damage: float, reach := 15.0) -> void:
	made_noise.emit("boom", where, 0.7)
	Burst.dust(self, where + Vector3.UP * 0.2, Color("6f6259"), 1.0)
	_shake_you(where, 7.0)
	var wave := Shockwave.make(_player, where + Vector3.UP * 0.06, reach)
	wave.caught_you.connect(func(middle: Vector3) -> void:
		if not _spares_you():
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
