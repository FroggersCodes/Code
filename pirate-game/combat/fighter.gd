class_name Fighter
extends Node3D
## What you do with the thing in your hands: swing it, shoot it, or hide behind it.

signal swung
signal shot(gear: Gear)
signal thudded(where: Vector3) # you hit a wall, a tree or the ground
signal chopped(where: Vector3) # you hit something with an axe
signal cracked(where: Vector3) # you hit some bones
signal parried(where: Vector3) # somebody stopped your swing
signal changed # you're holding something else
signal hurt
signal warded # a brand took a blow for you
signal saved # you would have fallen, but a brand got you back up
signal fell # you're out of health

enum Outcome { HIT, BLOCKED, PERFECT }

const EAGER := 0.25 # a click this many seconds too early still counts
const RANGE := 70.0 # how far balls fly, in metres
const FULL_HEALTH := 100.0
const HEALS_AFTER := 6.0 # seconds without being hit
const HEALS := 14.0 # health a second
const THROUGH := 0.2 # how much of a blow gets through your guard
const SLAM_THROUGH := 0.5
const PERFECT_TIME := 0.28 # raise your guard this close to a blow and it knocks them off balance
const HEAVY := 1.7 # weapons that shove this hard can't be parried
const HEADSHOT := 1.8
const JUMP := 6.0 # metres lightning can jump
const GRUMBLES: Array[String] = ["Oi! Put that away!", "Watch it!", "Are you mad?", "I'll fetch the guards!", "Mind my hat!"]

## Everything there is to hold, in the order it goes round the wheel.
@export var everything: Array[Gear] = []

## What you're holding, or null.
var gear: Gear
var health := FULL_HEALTH
## You've been knocked out.
var is_down := false
## What your brands do. You only have those in the dungeon.
var powers := Powers.new()

var _player: Player
var _captain: Captain
var _hud: Hud
var _last: Gear # what you held before that
var _clicked := 0.0 # above 0 just after a click
var _guarding := 0.0 # seconds you've had your guard up
var _lowered := 9.0 # seconds since it was last up
var _is_timed := false # you raised it freshly, so it could be perfect
var _unhurt := 9.0 # seconds


func set_up(player: Player, captain: Captain, hud: Hud) -> void:
	_player = player
	_captain = captain
	_hud = hud
	player.hands.struck.connect(_land_swing)
	take(captain.in_hand)


func take(new_gear: Gear) -> void:
	if new_gear != gear:
		_last = gear
	gear = new_gear
	_captain.in_hand = gear
	_player.hands.holding = gear.item if gear else Outfit.Item.NONE
	_hud.show_held(gear)
	changed.emit()


## Goes back to what you held before.
func swap() -> void:
	take(_last if _last or gear else _captain.gear[0])


## Everything you've got.
func owned() -> Array[Gear]:
	return _captain.gear


func is_holding(item: Outfit.Item) -> bool:
	return gear != null and gear.item == item


## Called once a frame, after you've moved. `can_dig` is true when there's something to dig up
## in front of you.
func update(can_dig: bool, delta: float) -> void:
	var hands := _player.hands
	var is_free := _player.mode == Player.Mode.FOOT and not _player.frozen and not _player.swimming and not _player.digging
	var guard := is_free and gear != null and Input.is_action_pressed("block")
	hands.is_blocking = guard and not gear.is_gun()
	hands.is_aiming = guard and gear.is_gun()
	_keep_guard(delta)
	_unhurt += delta
	if _unhurt > HEALS_AFTER * (0.6 if is_nursed else 1.0):
		heal(HEALS * (1.5 if is_nursed else 1.0) * delta)
	_clicked -= delta
	if not is_free or can_dig and is_holding(Outfit.Item.SHOVEL): # then clicking digs
		_clicked = 0.0
		return
	if Input.is_action_just_pressed("fire"):
		_clicked = EAGER
	if gear and gear.is_gun():
		_hud.reticle.show_aim(1.0 - hands.reloading / (gear.reload * powers.reload), false)
	if _clicked <= 0.0 or hands.is_blocking:
		return
	if not gear:
		swap() # get something out first
		_clicked = 0.0
	elif gear.is_gun():
		if hands.can_fire():
			_clicked = 0.0
			_shoot()
	elif hands.can_swing():
		_clicked = 0.0
		hands.swing(gear.seconds * powers.quick)
		swung.emit()


## Your swing has got to where it hits.
func _land_swing() -> void:
	if _player.is_forging or _player.nailing or _player.mode == Player.Mode.GUN:
		return
	var eye := _player.camera.global_position
	var look := _player.look_direction()
	var has_hit := _hit_skeletons(eye, look)
	if _smash_things(eye, look) or has_hit or _annoy_someone(eye, look):
		return
	var wall := _look_for(eye, eye + look * _reach())
	if not wall:
		return
	Burst.dust(self, wall.position, Color("8d7f69"), 0.25)
	if gear.chops:
		chopped.emit(wall.position)
	else:
		thudded.emit(wall.position)


func _reach() -> float:
	return gear.reach + powers.reach


## Hits urns, barrels and weak walls in front of you. Returns false if there weren't any.
func _smash_things(eye: Vector3, look: Vector3) -> bool:
	var has_hit := false
	for thing: Breakable in get_tree().get_nodes_in_group("breakables"):
		var to := thing.heart() - eye
		if thing.is_broken or not thing.is_visible_in_tree() or to.length() > _reach() + thing.radius + 0.4:
			continue
		# How far your swing passes from its middle. Low things don't need you to look down.
		var flat := (to * Vector3(1, 0, 1)).normalized()
		if flat.dot((look * Vector3(1, 0, 1)).normalized()) < cos(minf(0.5 + thing.radius / maxf(to.length(), 0.5), 1.3)):
			continue
		has_hit = true
		thing.hurt(gear.damage * powers.damage * (3.0 if gear.chops else 1.0), thing.heart() - to.normalized() * thing.radius)
	return has_hit


func _shoot() -> void:
	var hands := _player.hands
	hands.fire(gear.reload * powers.reload)
	_player.kick(2.6 if gear.balls > 1 else 1.7)
	shot.emit(gear)
	var eye := _player.camera.global_position
	var look := _player.look_direction()
	if gear.item == Outfit.Item.HARPOON_GUN:
		Harpoon.shoot(self, hands.muzzle(), look)
	else:
		Burst.smoke(self, hands.muzzle(), look, 0.24 if gear.balls > 1 else 0.16)
	for i in gear.balls:
		var off := Vector2.from_angle(randf() * TAU) * deg_to_rad(gear.spread) * sqrt(randf())
		_fly(eye, (look + _player.camera.global_basis * Vector3(off.x, off.y, 0.0)).normalized())


## Hits everyone who's in front of you and close enough. Returns false if nobody was.
func _hit_skeletons(eye: Vector3, look: Vector3) -> bool:
	var has_hit := false
	var ahead := (look * Vector3(1, 0, 1)).normalized()
	for guardian: Guardian in get_tree().get_nodes_in_group("guardians"):
		var to := guardian.global_position - _player.global_position
		var flat := to * Vector3(1, 0, 1)
		var is_close := flat.length() < _reach() + 0.3 and absf(to.y) < 2.0
		if guardian.collision_layer == 0 or not is_close or flat.normalized().dot(ahead) < (0.55 if flat.length() > 1.0 else 0.1):
			continue
		var chest := guardian.global_position + Vector3.UP * 1.2
		if _look_for(eye, chest):
			continue # there's something in the way
		has_hit = true
		var where := chest - flat.normalized() * 0.3
		if guardian.hurt(gear.damage * powers.damage, flat.normalized() * gear.knock * 2.6, gear.burns or powers.burns > 0.0, gear.knock < HEAVY):
			heal(gear.drain)
			Burst.chips(self, where)
			_hud.reticle.mark_hit()
			cracked.emit(where)
		else:
			Burst.sparks(self, where)
			parried.emit(where)
	return has_hit


## One ball, which gets there straight away.
func _fly(from: Vector3, way: Vector3) -> void:
	var hit := _look_for(from, from + way * RANGE, 3)
	if hit and hit.collider is Guardian:
		var guardian: Guardian = hit.collider
		var is_head: bool = hit.position.y - guardian.global_position.y > 1.42 * guardian.foe.size
		guardian.hurt(gear.damage * powers.damage * (HEADSHOT if is_head else 1.0), way * gear.knock * 2.6, gear.burns or powers.burns > 0.0)
		if gear.jumps > 0:
			_jump_on(guardian, hit.position)
		Burst.chips(self, hit.position, 6)
		_hud.reticle.mark_hit()
		cracked.emit(hit.position)
	elif hit:
		Burst.dust(self, hit.position, Color("8d7f69"), 0.2)
		if hit.collider is Breakable:
			hit.collider.hurt(gear.damage * powers.damage, hit.position)
	elif way.y < 0.0 and -from.y / way.y < RANGE:
		Burst.splash(self, from - way * (from.y / way.y), 0.12)


## Lightning goes from one to the next one that's close enough, and hurts half as much every time.
func _jump_on(from: Guardian, where: Vector3) -> void:
	var shocked: Array[Guardian] = [from]
	var strength := gear.damage * powers.damage
	Bolt.strike(self, _player.hands.muzzle(), where)
	for i in gear.jumps:
		var next: Guardian = null
		for guardian: Guardian in get_tree().get_nodes_in_group("guardians"):
			var away := guardian.global_position.distance_to(shocked[-1].global_position)
			if guardian.collision_layer != 0 and guardian not in shocked and away < JUMP and (not next or away < next.global_position.distance_to(shocked[-1].global_position)):
				next = guardian
		if not next:
			return
		strength *= 0.5
		var chest := next.global_position + Vector3.UP * 1.2
		Bolt.strike(self, shocked[-1].global_position + Vector3.UP * 1.2, chest)
		Burst.sparks(self, chest)
		next.hurt(strength, Vector3.ZERO, false)
		shocked.append(next)


## The first solid thing in between two points, or nothing. Skeletons are on layer 2.
func _look_for(from: Vector3, to: Vector3, layers := 1) -> Dictionary:
	var line := PhysicsRayQueryParameters3D.create(from, to, layers, [_player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(line)


# --- Getting hurt ---------------------------------------------------------------------

func _keep_guard(delta: float) -> void:
	if not _player.hands.is_blocking:
		_lowered += delta
		_guarding = 0.0
		return
	if _guarding == 0.0:
		_is_timed = _lowered > 0.35
	_guarding += delta
	_lowered = 0.0


## Somebody's swing has got to you.
func take_blow(damage: float, from: Vector3, is_slam: bool) -> Outcome:
	if is_down:
		return Outcome.HIT
	var to := ((from - _player.global_position) * Vector3(1, 0, 1)).normalized()
	var ahead := (_player.look_direction() * Vector3(1, 0, 1)).normalized()
	if not _player.hands.is_blocking or ahead.dot(to) < 0.3:
		if _ward_off():
			return Outcome.BLOCKED
		_wound(damage * powers.armour, from)
		return Outcome.HIT
	_player.hands.flinch(0.0)
	_player.shake(0.2)
	if _is_timed and _guarding < PERFECT_TIME:
		return Outcome.PERFECT
	_lose(damage * powers.armour * (SLAM_THROUGH if is_slam else THROUGH))
	return Outcome.BLOCKED


## You can't block these.
func take_shot(damage: float, from: Vector3) -> void:
	if not _ward_off():
		_wound(damage * powers.armour, from)


## Fire and lava. You can't block those either.
func burn(damage: float, from: Vector3) -> void:
	_wound(damage * powers.cool, from)


## Somebody aboard knows their herbs, so you get better sooner.
var is_nursed := false
var is_safe := false # while you're in a scene


func _ward_off() -> bool:
	if powers.wards_left <= 0 or is_down:
		return false
	powers.wards_left -= 1
	warded.emit()
	return true


func _wound(damage: float, from: Vector3) -> void:
	if is_safe:
		return
	if is_down:
		return
	var away := ((_player.global_position - from) * Vector3(1, 0, 1)).normalized()
	_player.velocity += away * 3.0
	_player.hands.flinch(signf(away.dot(_player.camera.global_basis.x)))
	_player.shake(clampf(damage * 0.03, 0.25, 0.8))
	_hud.flash()
	hurt.emit()
	_lose(damage)


func _lose(amount: float) -> void:
	_unhurt = 0.0
	health = maxf(health - amount, 0.0)
	if health > 0.0 or is_down:
		return
	if powers.second_wind > 0.0:
		powers.second_wind -= 1.0
		health = FULL_HEALTH * 0.6
		saved.emit()
		return
	is_down = true
	fell.emit()


func heal(amount: float) -> void:
	if not is_down:
		health = minf(health + amount, FULL_HEALTH)


## Good as new.
func recover() -> void:
	health = FULL_HEALTH
	is_down = false


## A friend's helped you up.
func get_up(with_health: float) -> void:
	health = with_health
	is_down = false
	_unhurt = 0.0


# --- People ---------------------------------------------------------------------------


## Your swords pass straight through villagers, but they still don't like it.
func _annoy_someone(eye: Vector3, look: Vector3) -> bool:
	for local: Local in get_tree().get_nodes_in_group("locals"):
		var to := local.global_position + Vector3.UP * 1.2 - eye
		if local.is_visible_in_tree() and to.length() < gear.reach and to.angle_to(look) < 0.6:
			if not local.is_talking() or local.person.pose != Person.Pose.CHEER:
				local.say(GRUMBLES.pick_random(), 3.0)
			return true
	return false
