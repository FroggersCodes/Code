class_name Gunner
extends Node
## The cannons of whichever ship you're on. Stand behind one to aim, fire and load it yourself. Your crew works the
## others, one each: look out to the side and click, and they fire at whatever you're looking at.

signal loaded # one side is ready to fire again
signal ran_low(left: int) # you've only got enough for a broadside or two
signal ran_out # you gave the order, but there's nothing to fire
signal unmanned(ship: Ship) # you gave the order, but there's nobody there
signal fired_by_hand
## You're on a friend's ship, so it's their crew that has to do it, or their cannon.
signal asked(ship: Ship, side: float, target: Ship, spot: Vector3)
signal asked_for_one(ship: Ship, gun: Cannons.Gun, velocity: Vector3)

const RELOAD := 5.0
const DAMAGE := 12.0
const SPREAD := 0.014
const ARC := 42.0 # how far forwards or backwards you can look, in degrees
const ASSIST := 11.0 # they'll aim at a ship this many degrees from where you're looking
## You're quicker than they are, and you hit harder, but you've only got two hands.
const BY_HAND := 3.0 # seconds to load one
const HAND_DAMAGE := 15.0
const PRACTISED := 1.25 # how much faster it goes with somebody aboard who knows cannons
const WIDE_AWAKE := 1.25 # and at night, with somebody who never sleeps

var _captain: Captain
var _battle: Battle
var _line := AimLine.new()


func set_up(captain: Captain, battle: Battle) -> void:
	_captain = captain
	_battle = battle
	battle.add_child(_line)


## Reloads your own ship's cannons, whoever fired them.
func load_guns(ship: Ship, delta: float) -> void:
	ship.balls = _captain.supplies[Captain.CANNONBALLS]
	if ship.free_hands() == 0:
		return
	for i in 2:
		if ship.loading[i] > 0.0:
			ship.loading[i] = maxf(ship.loading[i] - delta * _quickness(ship), 0.0)
			if ship.loading[i] == 0.0:
				loaded.emit()


func _quickness(ship: Ship) -> float:
	return (PRACTISED if ship.has_knack(Shipmate.Knack.GUNS) else 1.0) * (WIDE_AWAKE if ship.has_knack(Shipmate.Knack.NIGHTS) and Weather.darkness > 0.5 else 1.0)


## Lets you aim and fire from whichever ship you're on. `mine` is yours.
func update(player: Player, mine: Ship, enemies: Array[Ship], hud: Hud, delta: float) -> void:
	_line.hide()
	if player.mode == Player.Mode.GUN:
		_work_one(player, mine, enemies, hud, delta)
		return
	var ship := player.ship
	var side := -1.0 if player.yaw > 0.0 else 1.0
	var is_ready := player.is_aboard() and player.mode != Player.Mode.CLIMB and not player.frozen and absf(absf(player.yaw) - 90.0) < ARC
	if not is_ready:
		hud.reticle.show_aim(0.0)
		return
	var has_clicked := Input.is_action_just_pressed("fire")
	if ship.free_hands() == 0:
		hud.reticle.show_aim(0.0)
		if has_clicked and not player.nailing:
			unmanned.emit(ship)
		return

	var eye := player.camera.global_position
	var look := player.look_direction()
	var target := _best_target(eye, look, enemies)
	var loading := ship.loading[which(side)]
	hud.reticle.show_aim(1.0 - loading / RELOAD, target != null, ship.balls)
	if has_clicked and loading <= 0.0:
		_order(ship, mine, side, target, _spot_on_the_sea(eye, look))


func _order(ship: Ship, mine: Ship, side: float, target: Ship, spot: Vector3) -> void:
	if ship == mine:
		fire(ship, side, target, spot)
	elif ship.balls == 0:
		ran_out.emit()
	else:
		asked.emit(ship, side, target, spot)


## You're behind a cannon. It points where you look, and it loads as long as you stay with it. If you're aiming at
## somebody, your crew joins in.
func _work_one(player: Player, mine: Ship, enemies: Array[Ship], hud: Hud, delta: float) -> void:
	var ship := player.ship
	var gun := player.gun
	if gun.loading > 0.0:
		gun.loading = maxf(gun.loading - delta * _quickness(ship), 0.0)
		if gun.loading == 0.0:
			loaded.emit()
	var cannons := ship.model.cannons
	var muzzle := cannons.muzzle(gun)
	var velocity := ship.global_basis * cannons.way(gun) * Battle.SPEED
	var ahead := _battle.foresee(ship.to_global(muzzle), velocity, enemies)
	var is_loaded := gun.loading == 0.0
	_line.draw(ahead, 0.9 if is_loaded and ship.balls > 0 else 0.25)
	hud.reticle.show_aim(1.0 - gun.loading / BY_HAND, ahead.on_target, ship.balls)
	if player.frozen or not Input.is_action_just_pressed("fire") or not is_loaded:
		return
	if ship.balls == 0:
		ran_out.emit()
		return
	gun.loading = BY_HAND
	player.shake(0.5)
	player.kick(2.4)
	player.hands.touch_off()
	var target := _best_target(player.camera.global_position, player.look_direction(), enemies)
	if ship == mine:
		fire_one(ship, gun, velocity)
	else:
		asked_for_one.emit(ship, gun, velocity)
	fired_by_hand.emit()
	if target and ship.free_hands() > 0 and ship.loading[which(gun.side)] <= 0.0 and ship.balls > 0:
		_order(ship, mine, gun.side, target, target.position)


## Fires one cannon on your ship, the way somebody has pointed it.
func fire_one(ship: Ship, gun: Cannons.Gun, velocity: Vector3) -> void:
	if _captain.use(Captain.CANNONBALLS) == 0:
		ran_out.emit()
		return
	_battle.shoot(ship, ship.model.cannons.muzzle(gun), velocity, HAND_DAMAGE)
	_count_balls(ship)


## Your crew fires one side of your ship, at another ship or at a spot on the sea.
func fire(ship: Ship, side: float, target: Ship, spot: Vector3) -> void:
	if ship.loading[which(side)] > 0.0:
		return
	var guns := ship.crewed(side)
	if guns.is_empty():
		unmanned.emit(ship)
		return
	var balls := _captain.use(Captain.CANNONBALLS, guns.size()) # some stay quiet if there aren't enough
	if balls == 0:
		ran_out.emit()
		return
	guns.resize(balls)
	ship.loading[which(side)] = RELOAD
	if target:
		_battle.broadside(ship, side, target.position + Vector3.UP * target.type.deck_height * 0.7, target.velocity(), DAMAGE, SPREAD, guns)
	else:
		_battle.broadside(ship, side, spot, Vector3.ZERO, DAMAGE, SPREAD, guns)
	_count_balls(ship)


func _count_balls(ship: Ship) -> void:
	ship.balls = _captain.supplies[Captain.CANNONBALLS]
	if ship.balls <= ship.guns() * 2:
		ran_low.emit(ship.balls)


static func which(side: float) -> int:
	return 0 if side < 0.0 else 1


func _best_target(eye: Vector3, look: Vector3, enemies: Array[Ship]) -> Ship:
	var best: Ship = null
	var closest := deg_to_rad(ASSIST)
	for enemy in enemies:
		var to := enemy.position - eye
		if Vector2(to.x, to.z).length() > Battle.RANGE:
			continue
		var angle := absf(Vector2(look.x, look.z).angle_to(Vector2(to.x, to.z)))
		if angle < closest:
			closest = angle
			best = enemy
	return best


func _spot_on_the_sea(eye: Vector3, look: Vector3) -> Vector3:
	var away := eye.y / maxf(-look.y, 0.001) # looking down brings it closer
	away = clampf(away, 20.0, Battle.RANGE)
	return Vector3(eye.x, 0.0, eye.z) + Vector3(look.x, 0.0, look.z).normalized() * away
