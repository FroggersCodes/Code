class_name Gunner
extends Node
## Your crew at the cannons. Look to one side and click, and they fire at whatever you're
## looking at.

signal loaded # one side is ready to fire again
signal ran_low(left: int) # you've only got enough for a broadside or two
signal ran_out # you gave the order, but there's nothing to fire
## You're on a friend's ship, so it's their crew that has to do it.
signal asked(ship: Ship, side: float, target: Ship, spot: Vector3)

const RELOAD := 5.0
const DISTRACTED := 0.5 # how fast they load while they're mending the ship
const BELL_HELPS := 1.3 # how much faster they load with Captain Bell watching them
const DAMAGE := 12.0
const SPREAD := 0.014
const ARC := 42.0 # how far forwards or backwards you can look, in degrees
const ASSIST := 11.0 # they'll aim at a ship this many degrees from where you're looking

var _captain: Captain
var _battle: Battle


func set_up(captain: Captain, battle: Battle) -> void:
	_captain = captain
	_battle = battle


## Reloads your own ship's cannons, whoever fired them.
func load_guns(ship: Ship, delta: float) -> void:
	ship.balls = _captain.supplies[Captain.CANNONBALLS]
	for i in 2:
		if ship.loading[i] > 0.0:
			ship.loading[i] = maxf(ship.loading[i] - delta * (DISTRACTED if ship.is_mending else 1.0) * (BELL_HELPS if ship.has_bell else 1.0), 0.0)
			if ship.loading[i] == 0.0:
				loaded.emit()


## Lets you aim and fire from whichever ship you're on. `mine` is yours.
func update(player: Player, mine: Ship, enemies: Array[Ship], hud: Hud) -> void:
	var ship := player.ship
	var side := -1.0 if player.yaw > 0.0 else 1.0
	var is_ready := player.is_aboard() and player.mode != Player.Mode.CLIMB and not player.frozen and absf(absf(player.yaw) - 90.0) < ARC
	if not is_ready:
		hud.reticle.show_aim(0.0)
		return

	var eye := player.camera.global_position
	var look := player.look_direction()
	var target := _best_target(eye, look, enemies)
	var loading := ship.loading[_which(side)]
	hud.reticle.show_aim(1.0 - loading / RELOAD, target != null, ship.balls)
	if not Input.is_action_just_pressed("fire") or loading > 0.0:
		return
	if ship == mine:
		fire(ship, side, target, _spot_on_the_sea(eye, look))
	elif ship.balls == 0:
		ran_out.emit()
	else:
		asked.emit(ship, side, target, _spot_on_the_sea(eye, look))


## Fires one side of your ship, at another ship or at a spot on the sea.
func fire(ship: Ship, side: float, target: Ship, spot: Vector3) -> void:
	if ship.loading[_which(side)] > 0.0:
		return
	var balls := _captain.use(Captain.CANNONBALLS, ship.guns()) # some stay quiet if there aren't enough
	if balls == 0:
		ran_out.emit()
		return
	ship.loading[_which(side)] = RELOAD
	if target:
		_battle.broadside(ship, side, target.position + Vector3.UP * target.type.deck_height * 0.7, target.velocity(), DAMAGE, SPREAD, balls)
	else:
		_battle.broadside(ship, side, spot, Vector3.ZERO, DAMAGE, SPREAD, balls)
	ship.balls = _captain.supplies[Captain.CANNONBALLS]
	if ship.balls <= ship.guns() * 2:
		ran_low.emit(ship.balls)


func _which(side: float) -> int:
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
