class_name Player
extends CharacterBody3D
## You, in first person. You're either at the wheel, walking about on deck, or on foot, which
## covers land and swimming. The position of this node is where your feet are.

signal splashed
signal footstep
signal dug # your shovel went in

enum Mode { WHEEL, DECK, FOOT }

const WALK := 4.6
const RUN := 7.8
const SWIM := 3.4
const JUMP := 5.4
const GRAVITY := 15.0
const EYES := 1.65
const FLOAT_DEPTH := 1.4 # how deep your feet hang when you swim
const BODY := 0.35

## Degrees turned per pixel of mouse movement.
@export var sensitivity := 0.12

var mode := Mode.FOOT
var swimming := false
var frozen := false # true while a menu is open
var digging := false # true while you're holding E to dig
## Where you're looking, in degrees from -180 to 180. Measured from the ship's bow when
## you're aboard. Left is positive.
var yaw := 0.0:
	set(value):
		yaw = wrapf(value, -180.0, 180.0)
var pitch := 0.0

var _ship: Ship
var _ocean: Ocean
var _deck := Vector3.ZERO # your feet, in the ship's own space
var _pace := Vector3.ZERO # how fast you're walking on deck
var _shake := 0.0
var _stride := 0.0
var _swing := 0.0

@onready var camera: Camera3D = $Camera
@onready var _shovel: MeshInstance3D = $Camera/Shovel


func _ready() -> void:
	var shovel := LowPoly.new() # the tip of the blade is at the middle and the handle comes towards you
	const STEEL := Color("8b9298")
	shovel.triangle(Vector3(-0.11, 0.0, 0.1), Vector3(0.11, 0.0, 0.1), Vector3.ZERO, STEEL, Vector3.UP)
	shovel.box(Vector3(0.0, 0.0, 0.22), Vector3(0.22, 0.02, 0.24), STEEL)
	shovel.spar(Vector3(0.0, 0.01, 0.3), Vector3(0.0, 0.03, 1.3), 0.02, 0.02, Color("93704a"), 7)
	_shovel.mesh = shovel.build()
	_shovel.material_override = LowPoly.PAINT


func set_up(ship: Ship, ocean: Ocean) -> void:
	_ship = ship
	_ocean = ocean


func is_aboard() -> bool:
	return mode != Mode.FOOT


func take_wheel() -> void:
	mode = Mode.WHEEL
	yaw = 0.0
	pitch = -3.0


func leave_wheel() -> void:
	mode = Mode.DECK
	_pace = Vector3.ZERO
	_deck = _ship.model.eye + Vector3(-0.5, 0.0, 0.3)
	_deck.y = _ship.model.floor_at(_deck)


## Puts you on deck at a spot measured in the ship's own space.
func board(where: Vector3) -> void:
	if mode == Mode.FOOT:
		yaw -= rad_to_deg(_ship.heading)
	mode = Mode.DECK
	swimming = false
	velocity = Vector3.ZERO
	_pace = Vector3.ZERO
	_deck = _ship.model.keep_on_deck(where, BODY)
	_deck.y = _ship.model.floor_at(_deck)


## Puts you on land (or in the sea) facing a direction in degrees. 0 is -Z.
func go_ashore(where: Vector3, new_yaw: float) -> void:
	mode = Mode.FOOT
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


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## The direction you're looking in the world.
func look_direction() -> Vector3:
	return -camera.global_basis.z


## Moves you. Called once a frame, after the ship has moved.
func update(delta: float) -> void:
	match mode:
		Mode.WHEEL: _ride(_ship.model.eye - Vector3.UP * EYES)
		Mode.DECK: _walk_deck(delta)
		Mode.FOOT: _walk(delta)
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	var jolt := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * 1.6
	camera.rotation_degrees = Vector3(pitch, 0.0, 0.0) + jolt
	camera.position = Vector3(0.0, EYES + 0.045 * sin(_stride * TAU), 0.0)
	_swing_shovel(delta)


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
	return RUN if Input.is_action_pressed("run") else WALK


## Sticks you to the ship, so you rock with it.
func _ride(feet: Vector3) -> void:
	global_transform = _ship.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), feet)


func _walk_deck(delta: float) -> void:
	var model := _ship.model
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
	var spin := Basis(Vector3.UP, _ship.heading)
	go_ashore(global_position, yaw + rad_to_deg(_ship.heading))
	velocity = _ship.velocity() * 0.5 + spin * _pace


func _walk(delta: float) -> void:
	var water := _ocean.height_at(position)
	var depth := water - position.y
	var was_swimming := swimming
	swimming = depth > (1.05 if swimming else FLOAT_DEPTH)
	if swimming and not was_swimming and velocity.y < -2.0:
		splashed.emit()

	var top_speed := SWIM * _speed() / WALK if swimming else _speed() * (0.6 if depth > 0.5 else 1.0)
	var wanted := _wanted_direction() * top_speed
	var grip := 1.0 - exp(-(3.0 if swimming else 12.0 if is_on_floor() else 1.5) * delta)
	velocity.x = lerpf(velocity.x, wanted.x, grip)
	velocity.z = lerpf(velocity.z, wanted.z, grip)
	if swimming:
		velocity.y = lerpf(velocity.y, clampf((water - FLOAT_DEPTH - position.y) * 5.0, -3.0, 3.0), 1.0 - exp(-6.0 * delta))
	elif is_on_floor() and _wants_jump():
		velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	rotation = Vector3(0.0, deg_to_rad(yaw), 0.0)
	_step(Vector2(velocity.x, velocity.z).length() if is_on_floor() and not swimming else 0.0, delta)
	_bump_into_ship()


## You can land on the deck or bump into the hull, but not walk through it.
func _bump_into_ship() -> void:
	var spot := _ship.to_local(position)
	var gap := _ship.type.beam * 0.5 + BODY - _ship.distance_to(position)
	if gap <= 0.0 or _ship.is_under_water():
		return
	if _ship.model.is_over_deck(spot):
		var floor_height := _ship.model.floor_at(spot)
		if velocity.y <= 0.0 and spot.y > floor_height - 0.7 and spot.y < floor_height + 0.15:
			board(spot)
			return
		if spot.y >= floor_height:
			return # still in the air above the deck
	elif spot.y > _ship.type.deck_height + ShipModel.RAIL_HEIGHT:
		return
	var away := position - _ship.position
	away -= _ship.forward() * away.dot(_ship.forward())
	position += Vector3(away.x, 0.0, away.z).normalized() * gap


func _swing_shovel(delta: float) -> void:
	_shovel.visible = digging
	if not digging:
		_swing = 0.95
		return
	if floorf(_swing) != floorf(_swing + delta * 1.3):
		dug.emit()
	_swing += delta * 1.3
	var push := maxf(sin(_swing * TAU), 0.0) # down into the ground
	var lift := maxf(-sin(_swing * TAU), 0.0) # and up again with some dirt
	_shovel.position = Vector3(0.12, -0.42 - 0.12 * push + 0.16 * lift, -1.15 - 0.16 * push)
	_shovel.rotation = Vector3(-0.3 - 0.25 * push + 0.45 * lift, 0.32, 0.0)


## Bobs your head and makes footsteps.
func _step(speed: float, delta: float) -> void:
	if speed < 0.5:
		_stride = lerpf(_stride, roundf(_stride), 1.0 - exp(-8.0 * delta))
		return
	var before := _stride
	_stride += speed * delta / 2.1
	if int(before * 2.0) != int(_stride * 2.0):
		footstep.emit()
