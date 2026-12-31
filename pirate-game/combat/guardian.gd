class_name Guardian
extends CharacterBody3D
## A skeleton guarding treasure. It climbs out of the ground, comes after you, and fights
## until you knock it to pieces. The Ambush decides whose turn it is to attack.

signal made_noise(title: String, pitch: float)
signal landed(guardian: Guardian) # its weapon has got to where it hits
signal fired(guardian: Guardian)
signal broke(guardian: Guardian)
signal called_for_help

enum Mood { RISE, CHASE, WIND_UP, STRIKE, RECOVER, AIM, RELOAD, REEL, BROKEN, LEAVE, CHEER }

const RISE_SECONDS := 1.9
const STRIKE_SECONDS := 0.32
const AIM_SECONDS := 1.35
const LOAD_SECONDS := 3.4
const BURN_SECONDS := 3.0
const BURN_DAMAGE := 5.0 # every second
const GRAVITY := 15.0
const SHOOT_FROM := Vector2(7.0, 14.0) # metres
const RING := 3.5 # how far away they wait for their turn
const WADES := 0.9 # metres of water
const STEADY_SECONDS := 1.6 # after it staggers it can't be staggered again for this long
const CHARGE := 1.5 # how much faster they come when it's their turn, so you can't just walk backwards

var foe: Foe
var health := 1.0
var mood := Mood.RISE
var has_turn := false
var is_gone := false # it has sunk into the ground, so the Ambush can delete it
## Only while it's burning.
var fire: Fire
var person := Person.new()
var aim_at := Vector3.ZERO # it swings round after you slowly, so keep moving

var _island: Island
var _time := 0.0 # seconds in this mood
var _rest := 0.5 # seconds until it wants to attack again
var _wind := 1.0 # how long this swing takes to wind up
var _swings_left := 0
var _has_landed := false
var _shove := Vector3.ZERO
var _shaken := 0.0
var _steady := 0.0
var _reeling := 0.4
var _burning := 0.0
var _burnt := 0.0
var _loaded := true
var _asked := false
var _side := 1.0 # which way it circles
var _detour := 0.0
var _detour_side := 1.0
var _shape := CollisionShape3D.new()


## `look` picks its face, its clothes and its weapon.
static func make(kind: Foe, look: int, island: Island, where: Vector3) -> Guardian:
	var guardian := Guardian.new()
	guardian.foe = kind
	guardian.health = kind.health
	guardian.position = where
	guardian._island = island
	guardian._side = 1.0 if randf() < 0.5 else -1.0
	guardian.person.kind = Person.Kind.SKELETON
	guardian.person.look_seed = look
	guardian.person.rank = kind.rank
	guardian.person.holding = kind.weapon_for(look)
	guardian.person.pose = Person.Pose.RISE
	return guardian


func _ready() -> void:
	add_to_group("guardians")
	collision_layer = 0 # nothing can hit it until it's out
	collision_mask = 1
	floor_max_angle = deg_to_rad(62.0)
	floor_snap_length = 0.5
	var body := CapsuleShape3D.new()
	body.radius = 0.32 * foe.size
	body.height = 1.8 * foe.size
	_shape.shape = body
	_shape.position.y = body.height * 0.5
	add_child(_shape)
	add_child(person)
	person.scale *= foe.size
	person.position.y = -FightMoves.DEPTH
	person.is_watching = true


func is_standing() -> bool:
	return mood not in [Mood.BROKEN, Mood.LEAVE]


## True when it could start an attack if the Ambush lets it.
func is_waiting() -> bool:
	return mood == Mood.CHASE and _rest <= 0.0 and not foe.shoots


func is_slamming() -> bool:
	return person.which_swing == FightMoves.SLAM


## Where it's holding its pistol.
func muzzle() -> Vector3:
	return person.to_global(Vector3(0.12, 1.5, -0.95))


# --- Getting hurt ---------------------------------------------------------------------

## Returns false if it parried.
func hurt(amount: float, push: Vector3, burns := false, can_parry := false) -> bool:
	if not is_standing():
		return true
	var is_ready := mood == Mood.CHASE and -global_basis.z.dot(-push.normalized()) > 0.3
	if can_parry and is_ready and randf() < foe.parry:
		_shove = push * 0.5
		_rest = minf(_rest, 0.15) # and strikes back
		person.which_swing = 1
		_start(Mood.RECOVER)
		return false
	health -= amount
	_shaken += amount
	_shove = push
	if burns:
		_catch_fire()
	if health <= 0.0:
		_break(push)
	elif _shaken >= foe.poise and _steady <= 0.0 and mood != Mood.RISE:
		_shaken = 0.0
		_steady = STEADY_SECONDS
		reel(0.42 if foe.poise <= 0.0 else 0.65)
	if foe.is_boss and health < foe.health * 0.5 and not _asked and health > 0.0:
		_asked = true
		called_for_help.emit()
	return true


## Knocks it off balance.
func reel(seconds: float) -> void:
	if mood in [Mood.BROKEN, Mood.LEAVE, Mood.RISE]:
		return
	has_turn = false
	_reeling = seconds
	person.which_swing = randi() % 2
	_start(Mood.REEL)


func _catch_fire() -> void:
	_burning = BURN_SECONDS
	if fire:
		return
	fire = Fire.new()
	fire.size = 0.75
	fire.has_light = false
	fire.position.y = 0.75
	add_child(fire)


func _burn(delta: float) -> void:
	if not fire:
		return
	_burning -= delta
	_burnt += delta
	fire.scale = Vector3.ONE * clampf(_burning * 2.0, 0.05, 1.0)
	if _burnt >= 0.5 and is_standing():
		_burnt -= 0.5
		health -= BURN_DAMAGE * 0.5
		if health <= 0.0:
			_break(Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)))
	if _burning <= 0.0:
		fire.queue_free()
		fire = null


func _break(push: Vector3) -> void:
	has_turn = false
	collision_layer = 0
	person.position.y = minf(person.position.y, 0.0)
	person.set_process(false)
	person.come_apart(push.limit_length(5.0))
	_start(Mood.BROKEN)
	made_noise.emit("bones", 1.0 / foe.size)
	broke.emit(self)


## Sinks back into the ground.
func leave() -> void:
	if is_standing():
		has_turn = false
		collision_layer = 0
		_start(Mood.LEAVE)


func cheer() -> void:
	if is_standing() and mood != Mood.RISE:
		has_turn = false
		_start(Mood.CHEER)


# --- Every frame ----------------------------------------------------------------------

func update(player: Player, others: Array[Guardian], delta: float) -> void:
	_time += delta
	_rest -= delta
	_shaken = maxf(_shaken - 9.0 * delta, 0.0)
	_steady -= delta
	_burn(delta)
	var you := player.global_position
	var to := (you - position) * Vector3(1, 0, 1)
	person.watching = you + Vector3.UP * 1.5
	person.kick = move_toward(person.kick, 0.0, delta * 4.0)
	match mood:
		Mood.RISE: _rise()
		Mood.CHASE: _chase(to, player, others, delta)
		Mood.WIND_UP: _wind_up(to, others, delta)
		Mood.STRIKE: _strike(others, delta)
		Mood.RECOVER: _recover(others, delta)
		Mood.AIM: _aim(you, others, delta)
		Mood.RELOAD:
			person.pose = Person.Pose.RELOAD
			_move(Vector3.ZERO, others, delta)
			if _time > LOAD_SECONDS:
				_loaded = true
				_start(Mood.CHASE)
		Mood.REEL:
			person.pose = Person.Pose.REEL
			person.progress = 1.0 - _time / _reeling
			_move(Vector3.ZERO, others, delta)
			if _time > _reeling:
				_rest = maxf(_rest, 0.25)
				_start(Mood.CHASE)
		Mood.BROKEN: _lie_there(delta)
		Mood.LEAVE:
			person.pose = Person.Pose.RISE
			person.progress = 1.0 - _time / 1.2
			person.position.y = -FightMoves.buried(maxf(person.progress, 0.0)) * foe.size
			is_gone = _time > 1.2
		Mood.CHEER:
			person.pose = Person.Pose.CHEER
			_move(Vector3.ZERO, others, delta)


func _start(new_mood: Mood) -> void:
	mood = new_mood
	_time = 0.0
	_has_landed = false


func _rise() -> void:
	person.progress = minf(_time / RISE_SECONDS, 1.0)
	person.position.y = -FightMoves.buried(person.progress) * foe.size
	if person.progress > 0.35:
		collision_layer = 2
	if person.progress >= 1.0:
		person.position.y = 0.0
		_rest = randf_range(0.1, 0.9)
		_start(Mood.CHASE)


## Comes after you, then waits just out of reach until it's its turn.
func _chase(to: Vector3, player: Player, others: Array[Guardian], delta: float) -> void:
	var away := to.length()
	var way := to / maxf(away, 0.01)
	var wanted := Vector3.ZERO
	if foe.shoots:
		if away > SHOOT_FROM.y:
			wanted = way * foe.speed
		elif away < SHOOT_FROM.x:
			wanted = -way * foe.speed * 0.7
		else:
			wanted = way.cross(Vector3.UP) * _side * foe.speed * 0.4
			if not _loaded:
				_start(Mood.RELOAD)
			elif _rest <= 0.0:
				aim_at = player.global_position
				made_noise.emit("click", 0.8)
				_start(Mood.AIM)
	elif has_turn and away < foe.reach - 0.2:
		# You get longer to turn round when it's behind you.
		var is_seen := player.look_direction().dot(-way) > 0.4
		_swings_left = randi_range(1, foe.combo)
		person.which_swing = FightMoves.SLAM if foe.is_boss and randf() < 0.35 else randi() % 2
		_wind = foe.wind_up * (1.0 if is_seen else 1.35) * (1.5 if is_slamming() else 1.0)
		made_noise.emit("rattle", 0.75 if is_slamming() else 1.0)
		_start(Mood.WIND_UP)
	elif has_turn:
		wanted = way * foe.speed * CHARGE
	elif away > RING + 1.0:
		wanted = way * foe.speed
	else:
		wanted = way * clampf(away - RING, -1.0, 1.0) * foe.speed + way.cross(Vector3.UP) * _side * foe.speed * 0.3
		if randf() < delta * 0.25:
			_side = -_side
	if mood != Mood.CHASE:
		wanted = Vector3.ZERO
	_turn_to(way, 7.0, delta)
	_move(wanted, others, delta)
	_walk_like(away > 6.0)


func _wind_up(to: Vector3, others: Array[Guardian], delta: float) -> void:
	person.pose = Person.Pose.SWING
	person.progress = minf(_time / _wind, 1.0)
	var way := to.normalized()
	if person.progress < 0.8:
		_turn_to(way, 5.0, delta)
	_move(way * foe.speed * 0.5 if to.length() > foe.reach - 0.5 else Vector3.ZERO, others, delta)
	if _time >= _wind:
		made_noise.emit("swing", 0.7 if is_slamming() else 0.9)
		_start(Mood.STRIKE)


func _strike(others: Array[Guardian], delta: float) -> void:
	person.progress = 1.0 + 0.6 * minf(_time / STRIKE_SECONDS, 1.0)
	_move(-global_basis.z * 2.6, others, delta)
	if person.progress >= FightMoves.HIT and not _has_landed:
		_has_landed = true
		landed.emit(self)
		if mood != Mood.STRIKE:
			return # you blocked it perfectly
	if _time >= STRIKE_SECONDS:
		_swings_left -= 1
		_start(Mood.RECOVER)


func _recover(others: Array[Guardian], delta: float) -> void:
	person.pose = Person.Pose.SWING
	person.progress = minf(1.6 + _time * 0.8, 2.0)
	_move(Vector3.ZERO, others, delta)
	if _swings_left > 0 and _time > 0.12: # another one straight after
		person.which_swing = 1 - person.which_swing if not is_slamming() else 0
		_wind = foe.wind_up * 0.7
		_start(Mood.WIND_UP)
	elif _time > 0.55:
		has_turn = false
		_rest = foe.rest * randf_range(0.7, 1.4)
		_start(Mood.CHASE)


func _aim(you: Vector3, others: Array[Guardian], delta: float) -> void:
	person.pose = Person.Pose.AIM
	aim_at = aim_at.lerp(you, 1.0 - exp(-5.0 * delta))
	var to := aim_at - position
	person.aim_up = atan2(to.y - 0.3, maxf(Vector2(to.x, to.z).length(), 0.5))
	_turn_to((to * Vector3(1, 0, 1)).normalized(), 9.0, delta)
	_move(Vector3.ZERO, others, delta)
	if _loaded and _time > AIM_SECONDS:
		_loaded = false
		person.kick = 1.0
		fired.emit(self)
	if _time > AIM_SECONDS + 0.45:
		_rest = foe.rest * randf_range(0.6, 1.6)
		_start(Mood.RELOAD)


func _lie_there(delta: float) -> void:
	if _time < 3.0:
		person.figure.tumble(delta, func(point: Vector3) -> float:
			var spot := person.figure.to_global(point)
			return person.figure.to_local(Vector3(spot.x, _island.height_at(spot), spot.z)).y)
	elif _time > 6.0:
		person.position.y -= delta * 0.5
		is_gone = _time > 7.5


# --- Moving ---------------------------------------------------------------------------

func _turn_to(way: Vector3, quickness: float, delta: float) -> void:
	if way != Vector3.ZERO:
		rotation.y = rotate_toward(rotation.y, atan2(-way.x, -way.z), quickness * delta)


func _move(wanted: Vector3, others: Array[Guardian], delta: float) -> void:
	for other in others: # they don't stand inside each other
		var apart := (position - other.position) * Vector3(1, 0, 1)
		if other != self and other.is_standing() and apart.length() < 1.35:
			wanted += apart.normalized() * (1.35 - apart.length()) * 4.0
	if _detour > 0.0:
		_detour -= delta
		wanted = wanted.rotated(Vector3.UP, 1.2 * _detour_side)
	if wanted != Vector3.ZERO and _island.height_at(position + wanted.normalized() * 0.8) < -WADES:
		wanted = Vector3.ZERO # they sink like stones
	var grip := 1.0 - exp(-10.0 * delta)
	_shove = _shove.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * delta))
	velocity.x = lerpf(velocity.x, wanted.x + _shove.x, grip) if _shove.length() < 0.5 else _shove.x
	velocity.z = lerpf(velocity.z, wanted.z + _shove.z, grip) if _shove.length() < 0.5 else _shove.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	# Go round trees and rocks.
	var speed := wanted.length()
	if _detour <= 0.0 and speed > 1.0 and is_on_wall() and Vector2(get_real_velocity().x, get_real_velocity().z).length() < speed * 0.4:
		_detour = randf_range(0.5, 0.9)
		_detour_side = 1.0 if randf() < 0.5 else -1.0


## Runs with its arms swinging, or steps about with its weapon up.
func _walk_like(is_far: bool) -> void:
	var speed := Vector3(velocity.x, 0.0, velocity.z)
	person.pace = speed.length()
	if is_far:
		person.pose = Person.Pose.WALK
		return
	person.pose = Person.Pose.GUARD
	var step := global_basis.inverse() * speed.normalized()
	person.way = Vector2(step.x, -step.z)


## Keeps out of your way, so you can never get stuck.
func make_room(you: Vector3) -> void:
	var apart := (position - you) * Vector3(1, 0, 1)
	var room := 0.8 * foe.size
	if mood not in [Mood.RISE, Mood.BROKEN, Mood.LEAVE] and apart.length() < room and absf(position.y - you.y) < 1.8:
		position += (apart.normalized() if apart != Vector3.ZERO else global_basis.z) * (room - apart.length())
