class_name Player
extends CharacterBody3D
## You, in first person. You're at the wheel, walking about on deck, behind a cannon, climbing a ladder, or on
## foot, which covers land and swimming. The position of this node is where your feet are.
##
## Nothing here puts you straight somewhere else, apart from board() and go_ashore(), and those are for when the
## screen's dark. You walk over a gangplank, climb a ladder, or jump.

signal splashed(speed: float) # you've gone into the water, this many metres a second downwards
signal footstep
signal dug # your shovel went in
signal bounced # you've pushed off from the bottom of the sea

enum Mode { WHEEL, DECK, FOOT, CLIMB, GUN }

const WALK := 4.6
const RUN := 7.8
const SWIM := 3.4
const JUMP := 5.4
const GRAVITY := 15.0
## At the bottom of the sea everything's slower, and you hang in the water for a while when you jump.
const SEA_RUN := 6.6
const SEA_JUMP := 5.6
const SEA_GRAVITY := 8.0
const EYES := 1.65
const GUN_EYES := 1.36 # you crouch to look along a cannon
const FLOAT_DEPTH := 1.4 # how deep your feet hang when you swim
const CLIMB := 2.1 # metres a second, up or down a ladder
const CLIMB_OVER := 0.55 # seconds it takes to get over the top
const LEAP_OFF := 3.4 # how fast you push off from a ladder when you jump
const PLUNGE := 0.55 # share of the speed you hit the water with that takes you under
const BODY := 0.35
const ELBOWS := 0.8 # metres between two captains
const SHOVE := 3.0 # metres a second. It's slower than walking, so you can still squeeze past each other.
const FOV := 72.0
const AIMING_FOV := 58.0

## Degrees turned per pixel of mouse movement.
@export var sensitivity := 0.12

var mode := Mode.FOOT
var swimming := false
var look := 0 # which captain you are
var frozen := false: # true while a menu is open
	get:
		return frozen or is_reading or is_forging
## True while you're looking at a map or the pause menu, but the game's still going because of your friends.
var is_reading := false
var is_forging := false # you're busy at an anvil
var digging := false # true while you're holding E to dig
var nailing := false # or to mend a hole in the ship
var is_laden := false # you've got something heavy in your arms
## What brands do to your legs.
var powers := Powers.new()
var has_fallen := false # knocked out
var is_sunk := false # you're walking about on the bottom of the sea
var drift := Vector3.ZERO # a current that carries you along, in metres a second
## The ship you're on, or were last on.
var ship: Ship
## The ladder you're on.
var ladder: Ladder
## The cannon you're behind.
var at_gun_for := 0.0 # seconds
var gun: Cannons.Gun
## Every ship you could climb onto or bump into.
var vessels: Array[Ship] = []
var arrivals := 0 # how many times you've gone straight to somewhere else
## Where you're looking, in degrees from -180 to 180. Measured from the ship's bow when
## you're aboard. Left is positive.
var yaw := 0.0:
	set(value):
		yaw = wrapf(value, -180.0, 180.0)
var pitch := 0.0

var _ocean: Ocean
var _deck := Vector3.ZERO # your feet, in the ship's own space
var _pace := Vector3.ZERO # how fast you're walking on deck
var _shake := 0.0
var _stride := 0.0
var _speed_now := 0.0 # how fast your feet are moving
var _kick := 0.0 # degrees a gun has thrown your aim up
var _down := 0.0 # 1 when you're flat on the ground
var _air := 0.0 # seconds since your feet were on the ground
var _height := 0.0 # how far up the ladder your feet are
var _over := 0.0 # how far you've got with climbing over the top of it
var _over_way := 0.0 # 1 when you're on your way over, and -1 when you're getting onto it from the top
var _rung := 0
var _hangs_from_ship := false # your ladder's on a ship
var _let_go := 0.0 # seconds until you'd grab a ladder again by touching it
var _is_fresh := false # you've only just left a ship or a ladder, so is_on_floor() is about some other time
var _under := 0.0 # seconds left of going under after you've hit the water

# When you step from a ship onto land, or get hold of a ladder, your eyes glide across instead of jumping.
var _eyes_were := Transform3D.IDENTITY # in the world
var _eyes_off := Transform3D.IDENTITY # how far they are from where they should be, as seen from there
var _eyes_late := 0.0 # 1 when they've just started, 0 when they've caught up
var _eyes_wait := false
var _eyes_time := 0.3

@onready var camera: Camera3D = $Camera
@onready var hands: Hands = $Camera/Hands


func set_up(your_ship: Ship, ocean: Ocean) -> void:
	ship = your_ship
	vessels = [ship]
	_ocean = ocean
	hands.dug.connect(dug.emit)


func is_aboard() -> bool:
	return mode in [Mode.WHEEL, Mode.DECK, Mode.GUN] or mode == Mode.CLIMB and _hangs_from_ship


func take_wheel() -> void:
	_let_eyes_glide(0.35)
	mode = Mode.WHEEL
	yaw = 0.0
	pitch = -3.0


func leave_wheel() -> void:
	_let_eyes_glide(0.3)
	mode = Mode.DECK
	_pace = Vector3.ZERO
	_deck = ship.model.eye + Vector3(-0.5, 0.0, 0.3)
	_deck.y = ship.model.floor_at(_deck)


## Puts you behind one of the cannons.
func man_gun(which: Cannons.Gun) -> void:
	_let_eyes_glide(0.35)
	mode = Mode.GUN
	gun = which
	at_gun_for = 0.0
	_pace = Vector3.ZERO
	velocity = Vector3.ZERO


func leave_gun() -> void:
	_let_eyes_glide(0.3)
	mode = Mode.DECK
	_pace = Vector3.ZERO
	_deck = ship.model.keep_on_deck(ship.model.cannons.stand(gun), BODY)
	_deck.y = ship.model.floor_at(_deck)
	gun = null


## Puts you on the deck of a ship, at a spot measured in its own space.
func board(where: Vector3, on := ship) -> void:
	_stand_on(on, Mode.DECK)
	arrivals += 1
	velocity = Vector3.ZERO
	_pace = Vector3.ZERO
	_eyes_late = 0.0
	_deck = ship.model.keep_on_deck(where, BODY)
	_deck.y = ship.model.floor_at(_deck)


## Your yaw is measured from the bow of whatever ship you're on, so it has to change when that does.
func _stand_on(vessel: Ship, new_mode: Mode) -> void:
	var facing := yaw + (rad_to_deg(ship.heading) if is_aboard() else 0.0)
	if vessel:
		ship = vessel
		facing -= rad_to_deg(ship.heading)
	yaw = facing
	mode = new_mode
	swimming = false
	_air = 0.0
	_is_fresh = true
	if new_mode != Mode.CLIMB:
		ladder = null
	gun = null


## Puts you on land (or in the sea) facing a direction in degrees. 0 is -Z.
func go_ashore(where: Vector3, new_yaw: float) -> void:
	mode = Mode.FOOT
	ladder = null
	gun = null
	arrivals += 1
	swimming = false
	velocity = Vector3.ZERO
	_eyes_late = 0.0
	transform = Transform3D(Basis.IDENTITY, where)
	yaw = new_yaw
	pitch = 0.0


## Throws you up into the air and away from a point.
func fling_from(point: Vector3) -> void:
	var away := position - point
	velocity = Vector3(away.x, 0.0, away.z).normalized() * 6.0 + Vector3.UP * 9.0
	shake(0.8)


## Knocks you back a step or two.
func push_from(point: Vector3, force: float) -> void:
	var away := (position - point) * Vector3(1.0, 0.0, 1.0)
	var way := away.normalized() if away.length() > 0.05 else -look_direction() * Vector3(1.0, 0.0, 1.0)
	velocity += way * force + Vector3.UP * force * 0.45


## Takes a step to make room for somebody, but not through a wall or over the side.
func step_aside(step: Vector3) -> void:
	if mode == Mode.FOOT:
		var bump := move_and_collide(step)
		if bump:
			move_and_collide(bump.get_remainder().slide(bump.get_normal()))
	elif mode == Mode.DECK:
		var next := ship.model.keep_on_deck(_deck + ship.global_basis.inverse() * step * Vector3(1.0, 0.0, 1.0), BODY)
		if absf(ship.model.floor_at(next) - ship.model.floor_at(_deck)) < 0.45:
			_deck = Vector3(next.x, _deck.y, next.z)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Throws your aim up by some degrees for a moment.
func kick(degrees: float) -> void:
	_kick = degrees


## What you're doing with the wheel. The first number turns it, the second one lets the sails out.
func helm() -> Vector2:
	if mode != Mode.WHEEL or frozen:
		return Vector2.ZERO
	return Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_back", "move_forward"))


## How fast you're walking, as sideways and forwards from where you're looking.
func pace() -> Vector3:
	return Basis(Vector3.UP, -deg_to_rad(yaw)) * (_pace if mode == Mode.DECK else velocity if mode == Mode.FOOT else Vector3.ZERO)


func is_in_the_air() -> bool:
	if mode == Mode.DECK:
		return _deck.y > ship.model.footing(_deck, BODY, ship.plank_side) + 0.12
	return mode == Mode.FOOT and not swimming and _air > 0.12


## The direction you're looking in the world.
func look_direction() -> Vector3:
	return -camera.global_basis.z


## Moves you. Called once a frame, after the ship has moved.
func update(delta: float) -> void:
	match mode:
		Mode.WHEEL: _ride(ship.model.eye - Vector3.UP * EYES)
		Mode.DECK: _walk_deck(delta)
		Mode.FOOT: _walk(delta)
		Mode.CLIMB: _climb(delta)
		Mode.GUN: _work_gun()
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	var jolt := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * 1.6
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-9.0 * delta))
	_down = move_toward(_down, 1.0, delta * 1.7) if has_fallen else 0.0
	camera.rotation_degrees = Vector3(pitch + _kick, 0.0, 0.0) + jolt + Vector3(12.0, 0.0, 74.0) * ease(_down, 2.2)
	camera.position = Vector3(0.0, lerpf((GUN_EYES if mode == Mode.GUN else EYES) + 0.045 * sin(_stride * TAU), 0.3, ease(_down, 2.2)), 0.0)
	_move_eyes(delta)
	camera.fov = lerpf(camera.fov, AIMING_FOV if hands.is_aiming else FOV, 1.0 - exp(-12.0 * delta))
	hands.is_digging = digging
	hands.is_nailing = nailing
	hands.is_gunning = mode == Mode.GUN
	hands.is_swimming = swimming
	hands.climb(ladder if mode == Mode.CLIMB else null, _height, _over)
	hands.update(Vector2(yaw, pitch), _stride * 2.0, _speed_now, mode in [Mode.DECK, Mode.FOOT, Mode.GUN] and not swimming and (not frozen or is_forging), delta)


## Your eyes start from where they are now, and take this many seconds to catch up with you.
## Turns your head towards somewhere, at once.
func look_towards(place: Vector3) -> void:
	var to := place - (global_position + Vector3.UP * EYES)
	if is_aboard():
		to = ship.global_basis.inverse() * to
	yaw = rad_to_deg(atan2(-to.x, -to.z))
	pitch = rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length()))


func _let_eyes_glide(seconds: float) -> void:
	if not is_inside_tree():
		return
	_eyes_were = camera.global_transform
	_eyes_time = seconds
	_eyes_late = 1.0
	_eyes_wait = true


func _move_eyes(delta: float) -> void:
	if _eyes_late <= 0.0:
		return
	if _eyes_wait:
		_eyes_wait = false
		_eyes_off = camera.global_transform.affine_inverse() * _eyes_were
	else:
		_eyes_late = maxf(_eyes_late - delta / _eyes_time, 0.0)
	camera.transform = camera.transform * Transform3D.IDENTITY.interpolate_with(_eyes_off, smoothstep(0.0, 1.0, _eyes_late))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.screen_relative.x * sensitivity
		pitch = clampf(pitch - event.screen_relative.y * sensitivity, -80.0, 80.0)


## Which way the movement keys point, turned to where you're looking.
func _wanted_direction() -> Vector3:
	if frozen:
		return Vector3.ZERO
	var keys := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(keys.x, 0.0, keys.y)


func _wants_jump() -> bool:
	return not frozen and Input.is_action_just_pressed("jump")


func _speed() -> float:
	if hands.is_blocking or hands.is_aiming:
		return WALK * 0.55
	if is_laden:
		return WALK * 0.9 * powers.speed
	return ((SEA_RUN if is_sunk else RUN) if Input.is_action_pressed("run") else WALK) * powers.speed


## Sticks you to the ship, so you rock with it.
func _ride(feet: Vector3) -> void:
	global_transform = ship.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), feet)


## The cannon points wherever you look, as far as the gunport lets it. S takes you away from it.
func _work_gun() -> void:
	if not gun in ship.model.cannons.guns: # she's been rebuilt
		gun = ship.model.cannons.nearest(ship.to_local(global_position))
	var straight := -90.0 * gun.side
	yaw = straight + clampf(wrapf(yaw - straight, -180.0, 180.0), -Cannons.WIDEST, Cannons.WIDEST)
	pitch = clampf(pitch, Cannons.LOWEST, Cannons.HIGHEST)
	ship.model.cannons.point(gun, deg_to_rad(wrapf(yaw - straight, -180.0, 180.0)), deg_to_rad(pitch), true)
	var feet := ship.model.cannons.stand(gun)
	feet.y = ship.model.floor_at(feet)
	_ride(feet)
	at_gun_for += get_process_delta_time()
	_speed_now = 0.0
	if not frozen and (Input.is_action_just_pressed("move_back") or Input.is_action_just_pressed("jump")):
		leave_gun()


## You can jump up onto the rail from anywhere on deck, and off it into the sea. With a gangplank out, you can walk
## off through the gap as well.
func _walk_deck(delta: float) -> void:
	var model := ship.model
	var floor_height := model.footing(_deck, BODY, ship.plank_side)
	var in_air := _deck.y > floor_height + 0.05 or _pace.y > 0.0
	var wanted := _wanted_direction() * _speed()
	var grip := 1.0 - exp(-(3.0 if in_air else 12.0) * delta)
	_pace.x = lerpf(_pace.x, wanted.x, grip)
	_pace.z = lerpf(_pace.z, wanted.z, grip)
	if in_air:
		_pace.y -= GRAVITY * delta
	elif _wants_jump():
		_pace.y = _spring()

	var is_high := _deck.y > model.rail_at(_deck) - ShipModel.PULL_UP
	var before := _deck
	for step: Vector3 in [Vector3(_pace.x, 0.0, _pace.z), Vector3(_pace.x, 0.0, 0.0), Vector3(0.0, 0.0, _pace.z)]:
		var next := _deck + step * delta
		if is_high:
			next = model.keep_off_posts(next, BODY)
		else: # no faster than you could walk, in case something has put you outside the rail
			next = next.move_toward(model.keep_on_deck(next, BODY, ship.plank_side), step.length() * delta + 4.0 * delta)
		# Climb stairs, but not walls. If the way is blocked, try sliding along it.
		var next_floor := model.footing(next, BODY, ship.plank_side)
		if absf(next_floor - floor_height) < 0.45 or (in_air or is_high) and next_floor - ShipModel.PULL_UP <= _deck.y:
			_deck = next
			break
	var moved := (_deck - before) / maxf(delta, 0.001)
	if Vector2(moved.x, moved.z).length() < Vector2(_pace.x, _pace.z).length() * 0.9: # something stopped you
		_pace.x = moved.x
		_pace.z = moved.z
	if not model.is_over_deck(_deck):
		_leave_ship()
		return
	_deck.y += _pace.y * delta
	floor_height = model.footing(_deck, BODY, ship.plank_side)
	if _pace.y <= 0.0 and _deck.y < floor_height + 0.3 and _deck.y > floor_height - 0.5:
		_pace.y = 0.0
		_deck.y = lerpf(_deck.y, floor_height, 1.0 - exp(-18.0 * delta))
	_ride(_deck)
	_step(Vector2(_pace.x, _pace.z).length() if not in_air else 0.0, delta)


## Just enough to get you onto the rail if you're going for it. It's higher at the stern.
func _spring() -> float:
	var ahead := _deck + Vector3(_pace.x, 0.0, _pace.z).normalized()
	if ship.model.keep_on_deck(ahead, BODY, ship.plank_side).distance_to(ahead) < 0.05:
		return JUMP
	return maxf(JUMP, sqrt(2.0 * GRAVITY * maxf(ship.model.rail_at(_deck) - _deck.y - ShipModel.PULL_UP + 0.12, 0.0)))


## Over the side, or onto the gangplank. You keep going the way you were going.
func _leave_ship() -> void:
	_ride(_deck)
	_let_eyes_glide(0.25)
	var feet := global_position
	var spin := Basis(Vector3.UP, ship.heading)
	_stand_on(null, Mode.FOOT)
	velocity = ship.velocity() + spin * _pace
	transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), feet)


## The other way round: your feet have come down on a deck or a rail, at this spot in the ship's own space.
func _step_aboard(vessel: Ship, where: Vector3) -> void:
	_let_eyes_glide(0.25)
	var spin := Basis(Vector3.UP, -vessel.heading)
	_stand_on(vessel, Mode.DECK)
	_pace = spin * (velocity - vessel.velocity()) * Vector3(1.0, 0.0, 1.0)
	velocity = Vector3.ZERO
	_deck = where
	_ride(_deck)


func _walk(delta: float) -> void:
	var water := _ocean.height_at(position)
	var depth := water - position.y
	var was_swimming := swimming
	swimming = depth > (1.05 if swimming else FLOAT_DEPTH)
	if swimming and not was_swimming and velocity.y < -2.0:
		splashed.emit(-velocity.y)
		_under = clampf((-velocity.y - 4.0) * 0.09, 0.0, 0.5)
		velocity.y *= PLUNGE
	_under = maxf(_under - delta, 0.0)
	_let_go = maxf(_let_go - delta, 0.0)

	var top_speed := SWIM * _speed() / WALK if swimming else _speed() * (0.6 if depth > 0.5 else 1.0)
	var wanted := _wanted_direction() * top_speed
	if swimming:
		wanted += _ocean.current_at(position)
	elif is_sunk:
		wanted += drift
	var grip := 1.0 - exp(-(3.0 if swimming else (8.0 if is_sunk else 12.0) if is_on_floor() and not _is_fresh else 2.2 if is_sunk else 1.5) * delta)
	velocity.x = lerpf(velocity.x, wanted.x, grip)
	velocity.z = lerpf(velocity.z, wanted.z, grip)
	if swimming:
		velocity.y = lerpf(velocity.y, clampf((water - FLOAT_DEPTH - position.y) * 5.0, -3.0, 3.0), 1.0 - exp(-(1.5 if _under > 0.0 else 6.0) * delta))
	elif is_on_floor() and not _is_fresh and _wants_jump():
		velocity.y = (SEA_JUMP if is_sunk else JUMP) * powers.spring
		if is_sunk:
			bounced.emit()
	else:
		velocity.y -= (SEA_GRAVITY if is_sunk else GRAVITY) * delta
	move_and_slide()
	_is_fresh = false
	if depth > 0.5 and not is_sunk and wanted:
		_pull_yourself_up(wanted)
	rotation = Vector3(0.0, deg_to_rad(yaw), 0.0)
	_air = 0.0 if is_on_floor() else _air + delta
	_step(Vector2(velocity.x, velocity.z).length() if is_on_floor() and not swimming else 0.0, delta)
	if not is_sunk and _let_go <= 0.0 and wanted.length() > 0.5:
		var rungs := Ladder.nearest(position, self, Ladder.TOUCH)
		if rungs and rungs.global_basis.z.dot(wanted.normalized()) < -0.5:
			take_hold(rungs)
			return
	for vessel in vessels:
		if _bump_into(vessel, delta):
			return


## Over the rail of a wreck or onto a ledge, if you swim or wade up against it.
func _pull_yourself_up(wanted: Vector3) -> void:
	for i in get_slide_collision_count():
		var ledge: Node = get_slide_collision(i).get_collider()
		while ledge and not ledge.has_method("climb_from"):
			ledge = ledge.get_parent()
		var face := get_slide_collision(i).get_normal()
		if ledge and face.y < 0.7 and face.dot(wanted) < 0.0:
			var rise: float = ledge.climb_from(position)
			if rise > 0.0:
				velocity = wanted.normalized() * 2.2 + Vector3.UP * maxf(sqrt(2.0 * GRAVITY * (rise + 0.2)), JUMP)
				return


## You can land on the deck or the rail, or bump into the hull, but not walk through it. Returns true if you landed.
func _bump_into(vessel: Ship, delta: float) -> bool:
	if vessel.distance_to(position) > vessel.type.beam * 0.5 + 1.5 or vessel.is_under_water():
		return false
	var model := vessel.model
	var spot := vessel.to_local(position)
	if model.is_over_deck(spot):
		var floor_height := model.footing(spot, BODY, vessel.plank_side)
		if (velocity.y <= 0.0 or is_on_floor()) and spot.y > floor_height - 0.7 and spot.y < floor_height + 0.15:
			_step_aboard(vessel, spot)
			return true
		if spot.y >= floor_height:
			return false # still in the air above the deck
	var push := vessel.global_basis * model.push_out(spot, BODY, vessel.plank_side) * Vector3(1.0, 0.0, 1.0)
	if push.length() < 0.001:
		return false
	# She shoves you out of the way no faster than she's going, so you never jump sideways.
	var out := push.normalized()
	move_and_collide(push.limit_length((4.0 + absf(vessel.speed)) * delta))
	velocity -= out * minf((velocity - vessel.velocity()).dot(out), 0.0)
	return false


# --- Ladders --------------------------------------------------------------------------

## Gets hold of a ladder from the water, or from the top.
func take_hold(of: Ladder, from_top := false) -> void:
	_let_eyes_glide(0.4)
	var facing := yaw + (rad_to_deg(ship.heading) if is_aboard() else 0.0)
	_stand_on(of.vessel, Mode.CLIMB)
	ladder = of
	_hangs_from_ship = of.vessel != null
	_over = 1.0 if from_top else 0.0
	_over_way = -1.0 if from_top else 0.0
	_height = of.tall if from_top else clampf(of.to_local(global_position).y, Ladder.DEEP, of.tall)
	_rung = floori(_height / Ladder.RUNG)
	velocity = Vector3.ZERO
	_pace = Vector3.ZERO
	# Look at it, more or less.
	var inward := rad_to_deg(of.global_basis.get_euler().y)
	yaw += wrapf(inward + clampf(wrapf(facing - inward, -180.0, 180.0), -35.0, 35.0) - facing, -180.0, 180.0)
	_hang_on(of.over_the_top(1.0) if from_top else of.feet_at(_height))


## W goes up and S goes down, wherever you're looking. Space jumps off.
func _climb(delta: float) -> void:
	if not is_instance_valid(ladder) or not ladder.is_in_use():
		_drop_off(Vector3.ZERO)
		return
	if _over_way != 0.0:
		_over += _over_way * delta / CLIMB_OVER
		if _over >= 1.0:
			_get_off_at_the_top()
			return
		if _over <= 0.0:
			_over = 0.0
			_over_way = 0.0
		_hang_on(ladder.over_the_top(_over))
		return
	var keys := 0.0 if frozen else Input.get_axis("move_back", "move_forward")
	_height += keys * CLIMB * (0.62 if is_laden else 1.0) * powers.speed * delta
	if floori(_height / Ladder.RUNG) != _rung:
		_rung = floori(_height / Ladder.RUNG)
		footstep.emit()
	if _height >= ladder.tall:
		_height = ladder.tall
		_over_way = 1.0
	_height = maxf(_height, Ladder.DEEP)
	_hang_on(ladder.feet_at(_height))
	if _wants_jump():
		_drop_off(ladder.global_basis.z * LEAP_OFF + Vector3.UP * 3.2)
	elif keys < 0.0 and _ocean.height_at(global_position) - global_position.y > FLOAT_DEPTH:
		_drop_off(Vector3.ZERO)


func _hang_on(where: Vector3) -> void:
	_speed_now = 0.0
	var spot := ladder.to_global(where)
	if ladder.vessel:
		_ride(ladder.vessel.to_local(spot))
	else:
		global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), spot)


## Lets go of it.
func _drop_off(push: Vector3) -> void:
	_let_eyes_glide(0.25)
	var feet := global_position
	var drift_along := ship.velocity() if _hangs_from_ship else Vector3.ZERO
	_stand_on(null, Mode.FOOT)
	_let_go = 0.7
	velocity = drift_along + push
	transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), feet)


func _get_off_at_the_top() -> void:
	var on := ladder.vessel
	var spot := ladder.to_global(ladder.landing)
	_let_eyes_glide(0.2)
	velocity = Vector3.ZERO
	_pace = Vector3.ZERO
	if on:
		_stand_on(on, Mode.DECK)
		_deck = on.to_local(spot)
		_deck.y = on.model.floor_at(_deck)
		_ride(_deck)
	else:
		_stand_on(null, Mode.FOOT)
		transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), spot)


## Bobs your head and makes footsteps.
func _step(speed: float, delta: float) -> void:
	_speed_now = speed
	if speed < 0.5:
		_stride = lerpf(_stride, roundf(_stride), 1.0 - exp(-8.0 * delta))
		return
	var before := _stride
	_stride += speed * delta / 2.1
	if int(before * 2.0) != int(_stride * 2.0):
		footstep.emit()
