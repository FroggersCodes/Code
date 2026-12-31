class_name Gunner
extends Node
## Your crew at the cannons. Look to one side and click, and they fire at whatever you're
## looking at.

signal loaded # one side is ready to fire again
signal ran_low(left: int) # you've only got enough for a broadside or two
signal ran_out # you gave the order, but there's nothing to fire

const RELOAD := 5.0
const DISTRACTED := 0.5 # how fast they load while they're mending the ship
const DAMAGE := 12.0
const SPREAD := 0.014
const ARC := 42.0 # how far forwards or backwards you can look, in degrees
const ASSIST := 11.0 # they'll aim at a ship this many degrees from where you're looking

var is_distracted := false

var _captain: Captain
var _loading: Dictionary[float, float] = {-1.0: 0.0, 1.0: 0.0} # seconds left on each side


func set_up(captain: Captain) -> void:
	_captain = captain


func reset() -> void:
	_loading = {-1.0: 0.0, 1.0: 0.0}


func update(player: Player, ship: Ship, enemies: Array[Ship], battle: Battle, hud: Hud, delta: float) -> void:
	for side in _loading:
		if _loading[side] > 0.0:
			_loading[side] = maxf(_loading[side] - delta * (DISTRACTED if is_distracted else 1.0), 0.0)
			if _loading[side] == 0.0:
				loaded.emit()
	var side := -1.0 if player.yaw > 0.0 else 1.0
	var is_ready := player.is_aboard() and not player.frozen and absf(absf(player.yaw) - 90.0) < ARC
	if not is_ready:
		hud.reticle.show_aim(0.0)
		return

	var eye := player.camera.global_position
	var look := player.look_direction()
	var target := _best_target(eye, look, enemies)
	hud.reticle.show_aim(1.0 - _loading[side] / RELOAD, target != null, _captain.supplies[Captain.CANNONBALLS])
	if not Input.is_action_just_pressed("fire") or _loading[side] > 0.0:
		return
	var balls := _captain.use(Captain.CANNONBALLS, ship.guns()) # some stay quiet if there aren't enough
	if balls == 0:
		ran_out.emit()
		return
	_loading[side] = RELOAD
	if target:
		battle.broadside(ship, side, target.position + Vector3.UP * target.type.deck_height * 0.7, target.velocity(), DAMAGE, SPREAD, balls)
	else:
		battle.broadside(ship, side, _spot_on_the_sea(eye, look), Vector3.ZERO, DAMAGE, SPREAD, balls)
	if _captain.supplies[Captain.CANNONBALLS] <= ship.guns() * 2:
		ran_low.emit(_captain.supplies[Captain.CANNONBALLS])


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
