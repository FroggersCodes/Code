class_name Fighter
extends Node3D
## What you do with the thing in your hands: swing it, shoot it, or hide behind it.

signal swung
signal shot(gear: Gear)
signal thudded(where: Vector3) # you hit a wall, a tree or the ground
signal changed # you're holding something else

const EAGER := 0.25 # a click this many seconds too early still counts
const RANGE := 70.0 # how far balls fly, in metres
const GRUMBLES: Array[String] = ["Oi! Put that away!", "Watch it!", "Are you mad?", "I'll fetch the guards!", "Mind my hat!"]

## Everything there is to hold, in the order it goes round the wheel.
@export var everything: Array[Gear] = []

## What you're holding, or null.
var gear: Gear

var _player: Player
var _captain: Captain
var _hud: Hud
var _last: Gear # what you held before that
var _clicked := 0.0 # above 0 just after a click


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
	_clicked -= delta
	if not is_free or can_dig and is_holding(Outfit.Item.SHOVEL): # then clicking digs
		_clicked = 0.0
		return
	if Input.is_action_just_pressed("fire"):
		_clicked = EAGER
	if gear and gear.is_gun():
		_hud.reticle.show_aim(1.0 - hands.reloading / gear.reload, false)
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
		hands.swing(gear.seconds)
		swung.emit()


## Your swing has got to where it hits.
func _land_swing() -> void:
	var eye := _player.camera.global_position
	var look := _player.look_direction()
	if _annoy_someone(eye, look):
		return
	var wall := _look_for(eye, eye + look * gear.reach)
	if wall:
		Burst.dust(self, wall.position, Color("8d7f69"), 0.25)
		thudded.emit(wall.position)


func _shoot() -> void:
	var hands := _player.hands
	hands.fire(gear.reload)
	_player.kick(2.6 if gear.balls > 1 else 1.7)
	shot.emit(gear)
	var eye := _player.camera.global_position
	var look := _player.look_direction()
	Burst.smoke(self, hands.muzzle(), look, 0.24 if gear.balls > 1 else 0.16)
	for i in gear.balls:
		var off := Vector2.from_angle(randf() * TAU) * deg_to_rad(gear.spread) * sqrt(randf())
		_fly(eye, (look + _player.camera.global_basis * Vector3(off.x, off.y, 0.0)).normalized())


## One ball, which gets there straight away.
func _fly(from: Vector3, way: Vector3) -> void:
	var hit := _look_for(from, from + way * RANGE)
	if hit:
		Burst.dust(self, hit.position, Color("8d7f69"), 0.2)
	elif way.y < 0.0 and -from.y / way.y < RANGE:
		Burst.splash(self, from - way * (from.y / way.y), 0.12)


## The first solid thing in between two points, or nothing.
func _look_for(from: Vector3, to: Vector3) -> Dictionary:
	var line := PhysicsRayQueryParameters3D.create(from, to)
	line.exclude = [_player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(line)


## Your swords pass straight through villagers, but they still don't like it.
func _annoy_someone(eye: Vector3, look: Vector3) -> bool:
	for local: Local in get_tree().get_nodes_in_group("locals"):
		var to := local.global_position + Vector3.UP * 1.2 - eye
		if local.is_visible_in_tree() and to.length() < gear.reach and to.angle_to(look) < 0.6:
			if not local.is_talking() or local.person.pose != Person.Pose.CHEER:
				local.say(GRUMBLES.pick_random(), 3.0)
			return true
	return false
