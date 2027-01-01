class_name Player
extends CharacterBody3D
## You, in first person. You're either at the wheel, walking about on deck, or on foot, which
## covers land and swimming. The position of this node is where your feet are.

signal splashed
signal footstep
signal dug # your shovel went in
signal bounced # you've pushed off from the bottom of the sea

enum Mode { WHEEL, DECK, FOOT }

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
const FLOAT_DEPTH := 1.4 # how deep your feet hang when you swim
const BODY := 0.35
const ELBOWS := 0.8 # metres between two captains
const SHOVE := 3.0 # metres a second. It's slower than walking, so you can still squeeze past each other.
const FOV := 72.0
const AIMING_FOV := 58.0

## Degrees turned per pixel of mouse movement.
@export var sensitivity := 0.12

var mode := Mode.FOOT
var swimming := false
var frozen := false: # true while a menu is open
	get:
		return frozen or is_reading or is_forging
## True while you're looking at a map or the pause menu, but the game's still going because of your friends.
var is_reading := false
var is_forging := false # you're busy at an anvil
var digging := false # true while you're holding E to dig
var is_laden := false # you've got something heavy in your arms
## What brands do to your legs.
var powers := Powers.new()
var has_fallen := false # knocked out
var is_sunk := false # you're walking about on the bottom of the sea
var drift := Vector3.ZERO # a current that carries you along, in metres a second
## The ship you're on, or were last on.
var ship: Ship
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

@onready var camera: Camera3D = $Camera
@onready var hands: Hands = $Camera/Hands


func set_up(your_ship: Ship, ocean: Ocean) -> void:
	ship = your_ship
	vessels = [ship]
	_ocean = ocean
	hands.dug.connect(dug.emit)


func is_aboard() -> bool:
	return mode != Mode.FOOT


func take_wheel() -> void:
	mode = Mode.WHEEL
	yaw = 0.0
	pitch = -3.0


func leave_wheel() -> void:
	mode = Mode.DECK
	_pace = Vector3.ZERO
	_deck = ship.model.eye + Vector3(-0.5, 0.0, 0.3)
	_deck.y = ship.model.floor_at(_deck)


## Puts you on the deck of a ship, at a spot measured in its own space.
func board(where: Vector3, on := ship) -> void:
	if is_aboard():
		yaw += rad_to_deg(ship.heading)
	ship = on
	yaw -= rad_to_deg(ship.heading)
	mode = Mode.DECK
	arrivals += 1
	swimming = false
	velocity = Vector3.ZERO
	_pace = Vector3.ZERO
	_deck = ship.model.keep_on_deck(where, BODY)
	_deck.y = ship.model.floor_at(_deck)


## Puts you on land (or in the sea) facing a direction in degrees. 0 is -Z.
func go_ashore(where: Vector3, new_yaw: float) -> void:
	mode = Mode.FOOT
	arrivals += 1
	swimming = false
	velocity = Vector3.ZERO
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
		return _deck.y > ship.model.floor_at(_deck) + 0.12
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
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	var jolt := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * 1.6
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-9.0 * delta))
	_down = move_toward(_down, 1.0, delta * 1.7) if has_fallen else 0.0
	camera.rotation_degrees = Vector3(pitch + _kick, 0.0, 0.0) + jolt + Vector3(12.0, 0.0, 74.0) * ease(_down, 2.2)
	camera.position = Vector3(0.0, lerpf(EYES + 0.045 * sin(_stride * TAU), 0.3, ease(_down, 2.2)), 0.0)
	camera.fov = lerpf(camera.fov, AIMING_FOV if hands.is_aiming else FOV, 1.0 - exp(-12.0 * delta))
	hands.is_digging = digging
	hands.is_swimming = swimming
	hands.update(Vector2(yaw, pitch), _stride * 2.0, _speed_now, mode != Mode.WHEEL and not swimming and (not frozen or is_forging), delta)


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


func _walk_deck(delta: float) -> void:
	var model := ship.model
	var floor_height := model.floor_at(_deck)
	var in_air := _deck.y > floor_height + 0.05 or _pace.y > 0.0
	var wanted := _wanted_direction() * _speed()
	var grip := 1.0 - exp(-(3.0 if in_air else 12.0) * delta)
	_pace.x = lerpf(_pace.x, wanted.x, grip)
	_pace.z = lerpf(_pace.z, wanted.z, grip)
	if in_air:
		_pace.y -= GRAVITY * delta
	elif _wants_jump():
		_pace.y = JUMP

	var clears_rail := _deck.y > floor_height + ShipModel.RAIL_HEIGHT - 0.1
	for step: Vector3 in [Vector3(_pace.x, 0.0, _pace.z), Vector3(_pace.x, 0.0, 0.0), Vector3(0.0, 0.0, _pace.z)]:
		var next := _deck + step * delta
		if not clears_rail:
			next = model.keep_on_deck(next, BODY)
		# Climb stairs, but not walls. If the way is blocked, try sliding along it.
		if absf(model.floor_at(next) - floor_height) < 0.45 or in_air and model.floor_at(next) <= _deck.y:
			_deck = next
			break
	if not model.is_over_deck(_deck):
		_jump_overboard()
		return
	_deck.y += _pace.y * delta
	floor_height = model.floor_at(_deck)
	if _pace.y <= 0.0 and _deck.y < floor_height + 0.3:
		_pace.y = 0.0
		_deck.y = lerpf(_deck.y, floor_height, 1.0 - exp(-18.0 * delta))
	_ride(_deck)
	_step(Vector2(_pace.x, _pace.z).length() if not in_air else 0.0, delta)


func _jump_overboard() -> void:
	_ride(_deck)
	var spin := Basis(Vector3.UP, ship.heading)
	go_ashore(global_position, yaw + rad_to_deg(ship.heading))
	velocity = ship.velocity() * 0.5 + spin * _pace


func _walk(delta: float) -> void:
	var water := _ocean.height_at(position)
	var depth := water - position.y
	var was_swimming := swimming
	swimming = depth > (1.05 if swimming else FLOAT_DEPTH)
	if swimming and not was_swimming and velocity.y < -2.0:
		splashed.emit()

	var top_speed := SWIM * _speed() / WALK if swimming else _speed() * (0.6 if depth > 0.5 else 1.0)
	var wanted := _wanted_direction() * top_speed
	if swimming:
		wanted += _ocean.current_at(position)
	elif is_sunk:
		wanted += drift
	var grip := 1.0 - exp(-(3.0 if swimming else (8.0 if is_sunk else 12.0) if is_on_floor() else 2.2 if is_sunk else 1.5) * delta)
	velocity.x = lerpf(velocity.x, wanted.x, grip)
	velocity.z = lerpf(velocity.z, wanted.z, grip)
	if swimming:
		velocity.y = lerpf(velocity.y, clampf((water - FLOAT_DEPTH - position.y) * 5.0, -3.0, 3.0), 1.0 - exp(-6.0 * delta))
	elif is_on_floor() and _wants_jump():
		velocity.y = (SEA_JUMP if is_sunk else JUMP) * powers.spring
		if is_sunk:
			bounced.emit()
	else:
		velocity.y -= (SEA_GRAVITY if is_sunk else GRAVITY) * delta
	move_and_slide()
	if depth > 0.5 and not is_sunk and wanted:
		_pull_yourself_up(wanted)
	rotation = Vector3(0.0, deg_to_rad(yaw), 0.0)
	_air = 0.0 if is_on_floor() else _air + delta
	_step(Vector2(velocity.x, velocity.z).length() if is_on_floor() and not swimming else 0.0, delta)
	for vessel in vessels:
		if _bump_into(vessel):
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


## You can land on the deck or bump into the hull, but not walk through it. Returns true if you landed.
func _bump_into(vessel: Ship) -> bool:
	var spot := vessel.to_local(position)
	var gap := vessel.type.beam * 0.5 + BODY - vessel.distance_to(position)
	if gap <= 0.0 or vessel.is_under_water():
		return false
	if vessel.model.is_over_deck(spot):
		var floor_height := vessel.model.floor_at(spot)
		if velocity.y <= 0.0 and spot.y > floor_height - 0.7 and spot.y < floor_height + 0.15:
			board(spot, vessel)
			return true
		if spot.y >= floor_height:
			return false # still in the air above the deck
	elif spot.y > vessel.type.deck_height + ShipModel.RAIL_HEIGHT:
		return false
	var away := position - vessel.position
	away -= vessel.forward() * away.dot(vessel.forward())
	position += Vector3(away.x, 0.0, away.z).normalized() * gap
	return false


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
