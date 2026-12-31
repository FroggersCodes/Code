class_name SharedFights
extends Node3D
## Lets everyone fight the same skeletons. The computer of whoever woke them up runs the fight, and tells the
## others what the skeletons are doing. The others have a copy of the fight in here, and tell the first one when
## they've hit something.

signal made_noise(title: String, where: Vector3, pitch: float)
signal began(threat: Threat) # you're in one that a friend started

enum Kind { AMBUSH }

const MOST := 16 # skeletons in one packet, so that it isn't cut in two on the way
const CROWDED := 60 # nobody needs this many
const NEAR := 260.0 # metres. Friends who are further away don't have to know every step they take.
const SETTLED := 1.0 # seconds before somebody who has just joined knows where all the Xs are
const HARDEST := 500.0 # health
const SHOVE := 40.0 # metres per second

var _party: Party
var _digs: SharedDigs
var _world: World
var _player: Player
var _fighter: Fighter
var _hud: Hud
var _ambush: Ambush # the one you run
var _copies: Dictionary[int, Ambush] = {} # the ones your friends run, by their seats
var _foes: Array[Foe] = [] # everyone who could be in one, in the same order on every computer


func set_up(party: Party, digs: SharedDigs, ambush: Ambush, world: World, player: Player, fighter: Fighter, hud: Hud) -> void:
	_party = party
	_digs = digs
	_ambush = ambush
	_world = world
	_player = player
	_fighter = fighter
	_hud = hud
	for level in range(1, Threat.HIGHEST + 1):
		for wave in Threat.of(level).waves:
			for foe in wave.foes:
				if foe not in _foes:
					_foes.append(foe)
	_share(ambush)


## The fight over some treasure that you're in, whoever started it. Null if you aren't in one.
func yours() -> Ambush:
	if _ambush.is_yours():
		return _ambush
	for seat in _copies:
		if _copies[seat].is_yours():
			return _copies[seat]
	return null


func update(delta: float) -> void:
	for seat in _copies:
		_copies[seat].update(delta)


# --- Friends coming and going ---------------------------------------------------------

func welcome(mate: Mate) -> void:
	var copy := Ambush.new()
	copy.name = "Ambush%d" % mate.seat
	copy.is_copy = true
	copy.set_up(_player, _fighter, _hud)
	copy.set_up_on(_world)
	copy.made_noise.connect(made_noise.emit)
	copy.began.connect(func(threat: Threat) -> void:
		if copy.is_yours():
			began.emit(threat))
	_copies[mate.seat] = copy
	add_child(copy)
	_share(copy)


func forget(mate: Mate) -> void:
	if mate.seat in _copies:
		_copies[mate.seat].stop()
		_copies[mate.seat].queue_free()
		_copies.erase(mate.seat)
	_ambush.forget(mate)


## Tells somebody who has just joined about the fight you're running.
func catch_up(id: int) -> void:
	await get_tree().create_timer(SETTLED).timeout
	if not _ambush.is_on() or not _party.mate_of(id):
		return
	_step.rpc_id(id, _number_of(_ambush), Ambush.Step.WAKE, _ambush.wave, _digs.number_of(_ambush.treasure))
	for guardian in _ambush.standing():
		_rose.rpc_id.callv([id] + _describe(_ambush, guardian))


# --- Which fight is which -------------------------------------------------------------

func _number_of(fight: Skirmish) -> int:
	if fight == _ambush:
		return _party.seat * Kind.size() + Kind.AMBUSH
	return _copies.find_key(fight) * Kind.size() + Kind.AMBUSH


func _fight(number: int) -> Skirmish:
	@warning_ignore("integer_division")
	var seat := number / Kind.size()
	return _ambush if seat == _party.seat else _copies.get(seat)


## The seat of whoever has just sent something, or -2.
func _sender() -> int:
	var mate := _party.mate_of(multiplayer.get_remote_sender_id())
	return mate.seat if mate else -2


## Your copy of a fight, as long as it's really run by whoever has just sent something.
func _theirs(number: int) -> Skirmish:
	@warning_ignore("integer_division")
	var seat := number / Kind.size()
	return _fight(number) if number >= 0 and seat == _sender() else null


## A fight that you run.
func _yours(number: int) -> Skirmish:
	@warning_ignore("integer_division")
	var seat := number / Kind.size()
	return _fight(number) if seat == _party.seat and _sender() >= 0 else null


func _runner_of(fight: Skirmish) -> int:
	@warning_ignore("integer_division")
	return _party.mate_in(_number_of(fight) / Kind.size()).id


## An island counts from 0.
func _number_of_ground(ground: Footing) -> int:
	return _world.islands.find(ground) if ground is Island else -1


func _ground(number: int) -> Footing:
	return _world.islands[number] if number >= 0 and number < _world.islands.size() else null


func _seat_of(who: Node3D) -> int:
	return who.seat if who is Mate else _party.seat


func _who(seat: int) -> Node3D:
	var mate := _party.mate_in(seat)
	return mate if mate else _player


# --- Telling the others ---------------------------------------------------------------

func _share(fight: Skirmish) -> void:
	fight.party = _party
	fight.batted.connect(func(bomb: Bomb) -> void:
		if Party.together:
			_batted.rpc(_number_of(fight), bomb.id, bomb.start, bomb.goal))
	fight.laid.connect(func(blast: Blast) -> void:
		if Party.together:
			_laid.rpc(_number_of(fight), _number_of_ground(blast.ground), blast.position, blast.radius, blast.warning, blast.damage, blast.to_them, blast.is_vent, blast.falls))
	fight.hit.connect(func(guardian: Guardian, amount: float, push: Vector3, burns: bool, parried: bool) -> void:
		_hit.rpc_id(_runner_of(fight), _number_of(fight), guardian.id, amount, push, burns, parried))
	fight.reeled.connect(func(guardian: Guardian, seconds: float) -> void:
		_reel.rpc_id(_runner_of(fight), _number_of(fight), guardian.id, seconds))
	if fight.is_copy:
		return
	fight.added.connect(func(guardian: Guardian) -> void:
		if Party.together:
			_rose.rpc.callv(_describe(fight, guardian)))
	fight.broke.connect(func(guardian: Guardian) -> void:
		if Party.together:
			_broke.rpc(_number_of(fight), guardian.id, guardian.last_blow, guardian.is_melted, _party.seat if guardian.hurt_by == Skirmish.YOU else guardian.hurt_by))
	fight.shot.connect(func(guardian: Guardian, from: Vector3, way: Vector3) -> void:
		if Party.together:
			_shot.rpc(_number_of(fight), guardian.id, from, way))
	fight.threw.connect(func(bomb: Bomb) -> void:
		if Party.together:
			_threw.rpc(_number_of(fight), bomb.id, _number_of_ground(bomb.ground), bomb.start, bomb.goal, bomb.damage))
	if fight is Ambush:
		fight.stepped.connect(func(step: Ambush.Step) -> void:
			if Party.together:
				_step.rpc(_number_of(fight), step, fight.wave, _digs.number_of(fight.treasure)))


func _describe(fight: Skirmish, guardian: Guardian) -> Array:
	return [_number_of(fight), guardian.id, _foes.find(guardian.foe), guardian.person.look_seed, _number_of_ground(guardian.ground()), guardian.position, guardian.most_health]


## Says where they all are. Called on every beat.
func tell() -> void:
	if not _ambush.is_on() and _ambush.guardians.is_empty():
		return
	var listening := _party.mates.filter(func(mate: Mate) -> bool:
		return mate.place == Mate.Place.WORLD and World.flat_distance(mate.global_position, _ambush.middle) < NEAR)
	if listening.is_empty():
		return
	var packets: Array[PackedFloat32Array] = [PackedFloat32Array()]
	for guardian in _ambush.guardians:
		if guardian.mood == Guardian.Mood.BROKEN:
			continue
		if packets[-1].size() >= MOST * Guardian.Row.size():
			packets.append(PackedFloat32Array())
		packets[-1].append_array(guardian.tell())
		packets[-1].append(_seat_of(guardian.prey))
	for mate: Mate in listening:
		for rows in packets:
			_are.rpc_id(mate.id, _number_of(_ambush), Track.clock(), _ambush.left(), rows)


# --- Hearing about a friend's fight ---------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _step(number: int, step: int, wave: int, treasure: int) -> void:
	var fight := _theirs(number) as Ambush
	if not fight:
		return
	if step == Ambush.Step.WAKE:
		_wake(fight, _digs.treasure_of(treasure))
	if not fight.is_on():
		return
	fight.wave = clampi(wave, 0, fight.threat.waves.size())
	match step:
		Ambush.Step.WAVE: fight.call_wave()
		Ambush.Step.BREATHE: fight.breathe()
		Ambush.Step.WIN: fight.win()
		Ambush.Step.SLEEP: fight.stop()
		Ambush.Step.CALL: fight.call_help()


## If two of you wake up the same ones at the same moment, it's the fight of whoever joined first.
func _wake(fight: Ambush, treasure: Treasure) -> void:
	if not treasure:
		return
	var others: Array[Ambush] = [_ambush]
	others.append_array(_copies.values())
	for other in others:
		if other != fight and other.is_on() and other.treasure == treasure:
			if _number_of(other) < _number_of(fight):
				return
			other.stop()
	fight.begin(treasure)


@rpc("any_peer", "call_remote", "reliable")
func _rose(number: int, id: int, foe: int, look: int, ground: int, where: Vector3, health: float) -> void:
	var fight := _theirs(number)
	var footing := _ground(ground)
	if not fight or fight is Ambush and not fight.is_on() or fight.find(id) or fight.guardians.size() >= CROWDED:
		return
	if not footing or foe < 0 or foe >= _foes.size():
		return
	if where.is_finite() and is_finite(health):
		fight.copy(id, _foes[foe], clampi(look, 1, Skirmish.LOOKS), footing, where, clampf(health, 1.0, 9999.0))


@rpc("any_peer", "call_remote", "unreliable")
func _are(number: int, stamp: float, left: int, rows: PackedFloat32Array) -> void:
	var fight := _theirs(number)
	var length := Guardian.Row.size()
	if not fight or not is_finite(stamp) or rows.size() % length != 0 or not Track.makes_sense(rows, rows.size()):
		return
	if fight is Ambush:
		fight.left_there = left
	@warning_ignore("integer_division")
	for i in rows.size() / length:
		var row := rows.slice(i * length, (i + 1) * length)
		var guardian := fight.find(int(row[Guardian.Row.ID]))
		if guardian:
			guardian.prey = _who(int(row[Guardian.Row.PREY]))
			guardian.hear(stamp, row)


@rpc("any_peer", "call_remote", "reliable")
func _broke(number: int, id: int, push: Vector3, melted: bool, by: int) -> void:
	var fight := _theirs(number)
	var guardian := fight.find(id) if fight else null
	if guardian and push.is_finite():
		guardian.copy_break(push, melted, Skirmish.YOU if by == _party.seat else by)


@rpc("any_peer", "call_remote", "reliable")
func _shot(number: int, id: int, from: Vector3, way: Vector3) -> void:
	var fight := _theirs(number)
	var guardian := fight.find(id) if fight else null
	if guardian and from.is_finite() and way.is_finite() and way != Vector3.ZERO:
		guardian.person.kick = 1.0
		fight.fly(guardian.foe.damage, from, way.normalized())


@rpc("any_peer", "call_remote", "reliable")
func _threw(number: int, id: int, ground: int, from: Vector3, to: Vector3, damage: float) -> void:
	var fight := _theirs(number)
	var footing := _ground(ground)
	if fight and footing and from.is_finite() and to.is_finite() and is_finite(damage):
		fight.lob(id, footing, from, to, damage)


# --- What anybody can do in a fight ---------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _batted(number: int, id: int, from: Vector3, to: Vector3) -> void:
	var fight := _fight(number)
	if fight and _sender() >= 0 and from.is_finite() and to.is_finite():
		fight.bat(id, from, to, _sender())


@rpc("any_peer", "call_remote", "reliable")
func _laid(number: int, ground: int, where: Vector3, radius: float, seconds: float, to_you: float, to_them: float, is_vent: bool, falls: bool) -> void:
	var fight := _fight(number)
	var footing := _ground(ground)
	if not fight or not footing or _sender() < 0 or not where.is_finite():
		return
	if is_finite(radius) and is_finite(seconds) and is_finite(to_you) and is_finite(to_them):
		fight.lay(where, footing, clampf(radius, 0.1, 30.0), clampf(seconds, 0.05, 30.0), to_you, to_them, is_vent, falls, _sender())


@rpc("any_peer", "call_remote", "reliable")
func _hit(number: int, id: int, amount: float, push: Vector3, burns: bool, parried: bool) -> void:
	var fight := _yours(number)
	var guardian := fight.find(id) if fight else null
	if not guardian or not is_finite(amount) or amount < 0.0 or not push.is_finite():
		return
	if parried:
		guardian.parry(push.limit_length(SHOVE))
	elif guardian.is_standing():
		fight.show_hit(guardian)
		guardian.take(minf(amount, HARDEST), push.limit_length(SHOVE), burns, _sender())


@rpc("any_peer", "call_remote", "reliable")
func _reel(number: int, id: int, seconds: float) -> void:
	var fight := _yours(number)
	var guardian := fight.find(id) if fight else null
	if guardian and is_finite(seconds):
		guardian.reel(clampf(seconds, 0.0, 3.0))
