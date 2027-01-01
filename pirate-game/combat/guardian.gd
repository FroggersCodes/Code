class_name Guardian
extends CharacterBody3D
## A skeleton guarding treasure. It climbs out of the ground, comes after you, and fights
## until you knock it to pieces. The Ambush decides whose turn it is to attack.
##
## When you're playing with friends, one computer runs it and the others have a copy that follows along.

signal made_noise(title: String, pitch: float)
signal landed(guardian: Guardian) # its weapon has got to where it hits
signal fired(guardian: Guardian)
signal broke(guardian: Guardian)
signal called_for_help
signal copy_hurt(guardian: Guardian, amount: float, push: Vector3, burns: bool, parried: bool) # by you
signal copy_reeled(guardian: Guardian, seconds: float)
signal struck(guardian: Guardian) # it's a copy, and somebody else hit it

enum Mood { RISE, CHASE, WIND_UP, STRIKE, RECOVER, AIM, RELOAD, REEL, BROKEN, LEAVE, CHEER, DIVE }

## The numbers in a row about one. PROGRESS always counts up, STATE is some yes or no things, and PREY is
## the seat of whoever it's after.
enum Row { ID, X, Y, Z, YAW, MOOD, POSE, PROGRESS, SWING, PACE, ASIDE, AHEAD, AIM, HEALTH, STATE, PREY }
enum State { SOLID = 1, SAFE = 2, BURNING = 4 }

const G := Track.Kind.GLIDES
const S := Track.Kind.STEPS
const NEWS: Array[Track.Kind] = [S, G, G, G, Track.Kind.TURNS, S, S, Track.Kind.CLIMBS, S, G, G, G, G, S, S, S]
const BACKWARDS: Array[Mood] = [Mood.REEL, Mood.LEAVE, Mood.DIVE] # these count down
const FORGOTTEN := 4.0 # seconds without any news. It hides until there's some again.
const YOURS := 0.7 # seconds in which it's surely you who hurt it
const BLOW := 4.0 # health. Anything less is only the fire it's in.

const RISE_SECONDS := 1.9
const STRIKE_SECONDS := 0.32
const AIM_SECONDS := 1.35
const DIVE_SECONDS := 0.9
const UNDER_SECONDS := 0.8 # before it comes back up
const BURN_SECONDS := 3.0
const BURN_DAMAGE := 5.0 # every second
const GRAVITY := 15.0
const SHOOT_FROM := Vector2(7.0, 14.0) # metres
const RING := 3.5 # how far away they wait for their turn
const STEADY_SECONDS := 1.6 # after it staggers it can't be staggered again for this long
const CHARGE := 1.5 # how much faster they come when it's their turn, so you can't just walk backwards
const THROW_SECONDS := 0.75 # drawing its arm back with a bomb
const TOUGHER := 0.2 # how much more health they have for every friend who's there
const TOUGHER_BOSS := 0.8
const BUSIER := 0.25 # and how much less a boss rests, because it has more people to go round

var foe: Foe
var id := 0 # what every computer calls it
var is_copy := false
## Who it's after: you or one of your friends.
var prey: Node3D
## The seat of the friend who hurt it last, or Skirmish.YOU.
var hurt_by := Skirmish.YOU
var last_blow := Vector3.ZERO # which way it was pushed when it fell to pieces
var health := 1.0
var most_health := 1.0
var crowd := 1 # how many of you that's for
var against := 1 # how many of them are still on their feet
var mood := Mood.RISE
var has_turn := false
var is_gone := false # it has sunk into the ground, so the Ambush can delete it
## Only while it's burning.
var fire: Fire
var person := Person.new()
var aim_at := Vector3.ZERO # it swings round after you slowly, so keep moving
## It fell in the lava, so there's nothing left of it to blow up or bring back.
var is_melted := false
## Nothing can hurt it for now.
var is_safe := false

var _ground: Footing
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
var _next_look := 0.0 # seconds until it checks where you are again
var _route := Vector3.ZERO # where it's walking to right now
var _dive_to := Vector3.ZERO
var _sees_you := true
var _shape := CollisionShape3D.new()
var _track := Track.new(NEWS)
var _since_yours := INF # seconds since you hit this copy
var _ignore: Array[RID] = [] # you never block anyone's view


## `look` picks its face, its clothes and its weapon.
static func make(kind: Foe, look: int, ground: Footing, where: Vector3, you: Player) -> Guardian:
	var guardian := Guardian.new()
	guardian.foe = kind
	guardian.health = kind.health
	guardian.most_health = kind.health
	guardian.prey = you
	guardian._ignore = [you.get_rid()]
	guardian.position = where
	guardian._ground = ground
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


## Makes it harder to beat when there are more of you, and easier again when there aren't.
func fit_for(how_many: int) -> void:
	var more := TOUGHER_BOSS if foe.is_boss else TOUGHER
	var times := (1.0 + more * (how_many - 1)) / (1.0 + more * (crowd - 1))
	crowd = how_many
	health *= times
	most_health *= times


## Seconds between one attack and the next, more or less.
func _breather() -> float:
	return foe.rest / (1.0 + BUSIER * (against - 1)) if foe.is_boss else foe.rest


## The island or the room it belongs to.
func ground() -> Footing:
	return _ground


func is_standing() -> bool:
	return mood not in [Mood.BROKEN, Mood.LEAVE]


## True when it could start an attack if the Ambush lets it.
func is_waiting() -> bool:
	return mood == Mood.CHASE and _rest <= 0.0 and not stays_back()


## In the middle of an attack.
func is_busy() -> bool:
	return mood in [Mood.WIND_UP, Mood.STRIKE, Mood.RECOVER, Mood.AIM]


## True for the ones who'd rather hurt you from over there.
func stays_back() -> bool:
	return foe.shoots or foe.throws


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
	if is_safe:
		return false
	var is_ready := mood == Mood.CHASE and -global_basis.z.dot(-push.normalized()) > 0.3
	var parries := can_parry and is_ready and randf() < foe.parry
	if is_copy:
		_since_yours = 0.0
		copy_hurt.emit(self, amount, push, burns, parries)
	elif parries:
		parry(push)
	else:
		take(amount, push, burns)
	return not parries


func parry(push: Vector3) -> void:
	if not is_standing():
		return
	_shove = push * 0.5
	_rest = minf(_rest, 0.15) # and strikes back
	person.which_swing = 1
	_start(Mood.RECOVER)


## `by` is the seat of whoever it's thanks to.
func take(amount: float, push: Vector3, burns: bool, by := Skirmish.YOU) -> void:
	if not is_standing() or is_safe:
		return
	hurt_by = by
	health -= amount
	_shaken += amount / against if foe.is_boss else amount # or a crowd would never let it get a swing in
	_shove = push
	if burns:
		_catch_fire()
	if health <= 0.0:
		_break(push)
	elif _shaken >= foe.poise and _steady <= 0.0 and mood != Mood.RISE:
		_shaken = 0.0
		_steady = STEADY_SECONDS
		reel(0.42 if foe.poise <= 0.0 else 0.65)
	if foe.is_boss and health < most_health * 0.5 and not _asked and health > 0.0:
		_asked = true
		called_for_help.emit()


## Knocks it off balance.
func reel(seconds: float) -> void:
	if is_copy:
		copy_reeled.emit(self, seconds)
		return
	if mood in [Mood.BROKEN, Mood.LEAVE, Mood.RISE, Mood.DIVE]:
		return
	has_turn = false
	_reeling = seconds
	person.which_swing = randi() % 2
	_start(Mood.REEL)


func _catch_fire() -> void:
	_burning = BURN_SECONDS
	if not fire:
		_light()


func _light() -> void:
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


## Falls to pieces right away.
func crumble() -> void:
	if is_standing():
		_break(Vector3.ZERO)


## A friend's computer says it's in pieces.
func copy_break(push: Vector3, melted: bool, by: int) -> void:
	if is_standing():
		is_melted = melted
		hurt_by = by
		_break(push)


func _break(push: Vector3) -> void:
	last_blow = push
	health = 0.0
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
	if is_standing() and mood not in [Mood.RISE, Mood.DIVE]:
		has_turn = false
		_start(Mood.CHEER)


func stop_cheering() -> void:
	if mood == Mood.CHEER:
		_start(Mood.CHASE)


## Sinks into the floor and comes up somewhere else. Nothing can hurt it until it's back.
func dive(to: Vector3) -> void:
	if not is_standing():
		return
	has_turn = false
	is_safe = true
	collision_layer = 0
	_dive_to = to
	_start(Mood.DIVE)
	made_noise.emit("dig", 0.8)


# --- Every frame ----------------------------------------------------------------------

func update(others: Array[Guardian], delta: float) -> void:
	_time += delta
	_rest -= delta
	_shaken = maxf(_shaken - 9.0 * delta, 0.0)
	_steady -= delta
	_burn(delta)
	if is_standing() and mood != Mood.RISE and _ground.burns_at(position):
		is_melted = true
		made_noise.emit("sizzle", 0.8)
		_break(Vector3.UP * 2.0)
	if is_standing() and mood != Mood.RISE and position.y < _ground.height_at(position) - 2.5: # it fell through something
		position = _ground.nearest(position)
		velocity = Vector3.ZERO
	var you := prey.global_position
	_look_for(you, delta)
	var to := (you - position) * Vector3(1, 0, 1)
	person.watching = you + Vector3.UP * 1.5
	person.kick = move_toward(person.kick, 0.0, delta * 4.0)
	match mood:
		Mood.RISE: _rise()
		Mood.CHASE: _chase(to, others, delta)
		Mood.WIND_UP: _wind_up(to, others, delta)
		Mood.STRIKE: _strike(others, delta)
		Mood.RECOVER: _recover(others, delta)
		Mood.AIM: _aim(you, others, delta)
		Mood.RELOAD:
			person.pose = Person.Pose.RELOAD
			_move(Vector3.ZERO, others, delta)
			if _time > foe.load_seconds:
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
		Mood.LEAVE: _go_home()
		Mood.CHEER:
			person.pose = Person.Pose.CHEER
			_move(Vector3.ZERO, others, delta)
		Mood.DIVE: _sink()


## Checks where you are, and works out how to get there.
func _look_for(you: Vector3, delta: float) -> void:
	_next_look -= delta
	if _next_look > 0.0 or mood in [Mood.RISE, Mood.BROKEN, Mood.LEAVE, Mood.DIVE]:
		return
	_next_look = randf_range(0.18, 0.3)
	_route = _ground.next_step(position, you)
	if stays_back():
		var line := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 1.5 * foe.size, you + Vector3.UP * 1.3, 1, _ignore)
		_sees_you = get_world_3d().direct_space_state.intersect_ray(line).is_empty()


func _start(new_mood: Mood) -> void:
	mood = new_mood
	_time = 0.0
	_has_landed = false


func _rise() -> void:
	person.progress = minf(_time / RISE_SECONDS, 1.0)
	person.position.y = -FightMoves.buried(person.progress) * foe.size
	if person.progress > 0.35:
		collision_layer = 2
		is_safe = false
	if person.progress >= 1.0:
		person.position.y = 0.0
		_rest = randf_range(0.1, 0.9)
		_start(Mood.CHASE)


func _go_home() -> void:
	person.pose = Person.Pose.RISE
	person.progress = 1.0 - _time / 1.2
	person.position.y = -FightMoves.buried(maxf(person.progress, 0.0)) * foe.size
	is_gone = _time > 1.2


func _sink() -> void:
	person.pose = Person.Pose.RISE
	person.progress = 1.0 - minf(_time / DIVE_SECONDS, 1.0)
	person.position.y = -FightMoves.buried(person.progress) * foe.size
	if _time > DIVE_SECONDS + UNDER_SECONDS:
		position = _dive_to
		velocity = Vector3.ZERO
		_shove = Vector3.ZERO
		made_noise.emit("dig", 0.65)
		_start(Mood.RISE)


## Comes after you, then waits just out of reach until it's its turn.
func _chase(to: Vector3, others: Array[Guardian], delta: float) -> void:
	var away := to.length()
	var way := to / maxf(away, 0.01)
	var on := ((_route - position) * Vector3(1, 0, 1)).normalized() # the way to walk, round any corners
	if on == Vector3.ZERO:
		on = way
	# On a different level it's no use swinging. It has to come round.
	var is_level := absf(prey.global_position.y - position.y) < 1.6
	var wanted := Vector3.ZERO
	if stays_back():
		if away > SHOOT_FROM.y or not _sees_you:
			wanted = on * foe.speed
		elif away < SHOOT_FROM.x:
			wanted = -way * foe.speed * 0.7
		else:
			wanted = way.cross(Vector3.UP) * _side * foe.speed * 0.4
		if _sees_you and away < SHOOT_FROM.y + 4.0 and _rest <= 0.0:
			if not _loaded:
				_start(Mood.RELOAD)
			else:
				aim_at = prey.global_position
				made_noise.emit("click" if foe.shoots else "rattle", 0.8)
				_start(Mood.AIM)
	elif has_turn and is_level and away < foe.reach - 0.2:
		# You get longer to turn round when it's behind you.
		var is_seen: bool = prey.look_direction().dot(-way) > 0.4
		_swings_left = randi_range(1, foe.combo)
		person.which_swing = FightMoves.SLAM if randf() < foe.slams else randi() % 2
		_wind = foe.wind_up * (1.0 if is_seen else 1.35) * (1.5 if is_slamming() else 1.0)
		made_noise.emit("rattle", 0.75 if is_slamming() else 1.0)
		_start(Mood.WIND_UP)
	elif has_turn:
		wanted = on * foe.speed * CHARGE
	elif away > RING + 1.0 or not is_level:
		wanted = on * foe.speed
	else:
		wanted = way * clampf(away - RING, -1.0, 1.0) * foe.speed + way.cross(Vector3.UP) * _side * foe.speed * 0.3
		if randf() < delta * 0.25:
			_side = -_side
	if mood != Mood.CHASE:
		wanted = Vector3.ZERO
	var is_far := away > 6.0 or not is_level
	_turn_to(on if is_far and wanted != Vector3.ZERO and not stays_back() else way, 7.0, delta)
	_move(wanted, others, delta)
	_walk_like(is_far)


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
		_rest = _breather() * randf_range(0.7, 1.4)
		_start(Mood.CHASE)


func _aim(you: Vector3, others: Array[Guardian], delta: float) -> void:
	if foe.throws:
		_throw(you, others, delta)
		return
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
		_rest = _breather() * randf_range(0.6, 1.6)
		_start(Mood.RELOAD)


## Lobs a bomb at where you are now, so don't stay there.
func _throw(you: Vector3, others: Array[Guardian], delta: float) -> void:
	person.pose = Person.Pose.SWING
	person.which_swing = 0
	person.progress = _time / THROW_SECONDS if _time < THROW_SECONDS else minf(1.0 + (_time - THROW_SECONDS) * 1.9, 2.0)
	_turn_to(((you - position) * Vector3(1, 0, 1)).normalized(), 6.0, delta)
	_move(Vector3.ZERO, others, delta)
	if _loaded and person.progress >= FightMoves.HIT:
		_loaded = false
		aim_at = you
		fired.emit(self)
	if person.progress >= 2.0:
		_loaded = true
		_rest = _breather() * randf_range(0.8, 1.5)
		_start(Mood.CHASE)


func _lie_there(delta: float) -> void:
	if _time < 3.0:
		person.figure.tumble(delta, func(point: Vector3) -> float:
			var spot := person.figure.to_global(point)
			return person.figure.to_local(Vector3(spot.x, _ground.height_at(spot), spot.z)).y)
	elif _time > 6.0:
		person.position.y -= delta * 0.5
		is_gone = _time > 7.5


# --- On a friend's computer -----------------------------------------------------------

## Everything the others need to draw it, except who it's after.
func tell() -> PackedFloat32Array:
	var state := (State.SOLID if collision_layer != 0 else 0) | (State.SAFE if is_safe else 0) | (State.BURNING if fire else 0)
	var through := 1.0 - person.progress if mood in BACKWARDS else person.progress
	return PackedFloat32Array([id, position.x, position.y, position.z, rotation.y, mood, person.pose, through, person.which_swing,
		person.pace, person.way.x, person.way.y, person.aim_up, health, state])


func hear(stamp: float, row: PackedFloat32Array) -> void:
	_track.hear(stamp, row)


## Does what the computer that runs it says. The swing you see is the one that can hit you, so this says
## when it has landed.
func follow(delta: float) -> void:
	_time += delta
	_since_yours += delta
	person.kick = move_toward(person.kick, 0.0, delta * 4.0)
	if is_instance_valid(prey):
		person.watching = prey.global_position + Vector3.UP * 1.5
	if mood in [Mood.BROKEN, Mood.LEAVE]:
		visible = true
		if mood == Mood.BROKEN:
			_lie_there(delta)
		else:
			_go_home()
		return
	var row := _track.now()
	visible = not row.is_empty() and _track.silence() < FORGOTTEN
	if not visible:
		collision_layer = 0
		return
	position = Vector3(row[Row.X], row[Row.Y], row[Row.Z])
	rotation.y = row[Row.YAW]
	var new_mood := clampi(int(row[Row.MOOD]), 0, Mood.size() - 1) as Mood
	if new_mood != mood and new_mood != Mood.BROKEN:
		_sound_like(new_mood)
		_start(new_mood)
	var before := person.progress if person.pose == Person.Pose.SWING else INF
	person.pose = clampi(int(row[Row.POSE]), 0, Person.Pose.size() - 1) as Person.Pose
	person.progress = 1.0 - row[Row.PROGRESS] if mood in BACKWARDS else row[Row.PROGRESS]
	person.which_swing = clampi(int(row[Row.SWING]), 0, FightMoves.SLAM)
	person.pace = row[Row.PACE]
	person.way = Vector2(row[Row.ASIDE], row[Row.AHEAD])
	person.aim_up = row[Row.AIM]
	person.position.y = -FightMoves.buried(clampf(person.progress, 0.0, 1.0)) * foe.size if mood in [Mood.RISE, Mood.DIVE] else 0.0
	if row[Row.HEALTH] < health - BLOW and _since_yours > YOURS:
		struck.emit(self)
	health = row[Row.HEALTH]
	var state := int(row[Row.STATE])
	collision_layer = 2 if state & State.SOLID else 0
	is_safe = state & State.SAFE != 0
	if state & State.BURNING and not fire:
		_light()
	elif fire and not state & State.BURNING:
		fire.queue_free()
		fire = null
	if person.pose == Person.Pose.SWING and not foe.throws and before < FightMoves.HIT and person.progress >= FightMoves.HIT:
		landed.emit(self)


func _sound_like(new_mood: Mood) -> void:
	match new_mood:
		Mood.WIND_UP: if mood == Mood.CHASE: made_noise.emit("rattle", 0.75 if is_slamming() else 1.0)
		Mood.STRIKE: made_noise.emit("swing", 0.7 if is_slamming() else 0.9)
		Mood.AIM: made_noise.emit("click" if foe.shoots else "rattle", 0.8)
		Mood.DIVE: made_noise.emit("dig", 0.8)
		Mood.RISE: made_noise.emit("dig", 0.65)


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
	if wanted != Vector3.ZERO and _ground.can_stand(position):
		wanted = _keep_dry(wanted)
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


## Turns aside from lava, the sea and the edges of things. Stops if there's no way past.
func _keep_dry(wanted: Vector3) -> Vector3:
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var way := wanted.rotated(Vector3.UP, turn)
		if _ground.can_stand(position + way.normalized() * 0.7):
			return way
	return Vector3.ZERO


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


## Keeps out of your way, so you can never get stuck. It can't back through a wall, though.
func make_room(you: Vector3) -> void:
	var apart := (position - you) * Vector3(1, 0, 1)
	var room := 0.8 * foe.size
	if mood not in [Mood.RISE, Mood.BROKEN, Mood.LEAVE, Mood.DIVE] and apart.length() < room and absf(position.y - you.y) < 1.8:
		var bump := move_and_collide((apart.normalized() if apart != Vector3.ZERO else global_basis.z) * (room - apart.length()))
		if bump:
			move_and_collide(bump.get_remainder().slide(bump.get_normal()))
