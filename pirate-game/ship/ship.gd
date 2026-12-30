@tool
class_name Ship
extends Node3D
## A ship: how it's painted, how it steers, and how it floats. Yours, the traders' and the
## skeletons' are all this. steer() takes plain numbers, so you or the computer can use it.

signal rebuilt

const SAIL_SPEED := 0.6 # how fast sails go up and down, in full sails per second
const RUDDER_SPEED := 2.2
const ACCELERATION := 1.9
const SLOWDOWN := 1.5
const ANCHOR := 4.0
const WAKE_SECONDS := 5.0
const WAKE_POINTS := 16

@export var type: ShipType:
	set(value):
		type = value
		_rebuild()
@export var hull_color := Color("8c2f2b"):
	set(value):
		hull_color = value
		_rebuild()
@export var sail_color := Color("f1e6cf"):
	set(value):
		sail_color = value
		_rebuild()
@export var haunted := false:
	set(value):
		haunted = value
		_rebuild()

# Upgrades, from 0 to 3.
var hull_level := 0
var sail_level := 0
var gun_level := 0

var hull := 100.0 # health left
var sails := 0.0 # 0 is rolled up, 1 is full
var rudder := 0.0 # -1 is hard left, 1 is hard right
var speed := 0.0 # metres per second
var heading := 0.0 # radians, 0 faces -Z
var wind_help := 1.0 # above 1 with the wind behind you
var anchored := false
var wake: Array[Vector3] = [] # x, z and age in seconds of points behind the ship

var _course := 0.0 # the way it's really moving, which lags behind heading in a turn
var _turn := 0.0
var _height := 0.0
var _pitch := 0.0
var _roll := 0.0
var _sunk := 0.0
var _busy := false

@onready var model: ShipModel = $Model
@onready var lantern: OmniLight3D = $Lantern


func _ready() -> void:
	_rebuild()


## Changes the ship and its paint all at once.
func refit(new_type: ShipType, new_hull_color: Color, new_sail_color: Color) -> void:
	_busy = true
	type = new_type
	hull_color = new_hull_color
	sail_color = new_sail_color
	_busy = false
	_rebuild()


func max_hull() -> float:
	return type.max_hull * (1.0 + 0.25 * hull_level)


func top_speed() -> float:
	return type.top_speed * (1.0 + 0.08 * sail_level)


## Cannons on each side.
func guns() -> int:
	return type.guns + gun_level


## A whole, stationary ship at a new place. Heading 0 faces -Z.
func place(where: Vector3, new_heading: float) -> void:
	position = Vector3(where.x, 0.0, where.z)
	heading = new_heading
	_course = new_heading
	_turn = 0.0
	hull = max_hull()
	sails = 0.0
	rudder = 0.0
	speed = 0.0
	anchored = false
	_sunk = 0.0
	wake.clear()


func forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func velocity() -> Vector3:
	return Vector3(-sin(_course), 0.0, -cos(_course)) * speed


func steer(sail_input: float, turn_input: float, delta: float) -> void:
	sails = clampf(sails + sail_input * SAIL_SPEED * delta, 0.0, 1.0)
	rudder = move_toward(rudder, turn_input, RUDDER_SPEED * delta)
	var target := 0.0 if anchored else top_speed() * sails * wind_help
	var change := ACCELERATION if target > speed else SLOWDOWN
	speed = move_toward(speed, target, (ANCHOR if anchored else change) * delta)
	# A slow ship turns slowly, but it can always turn a bit so you never get stuck.
	var grip := 0.0 if anchored else lerpf(0.4, 1.0, clampf(speed / type.top_speed, 0.0, 1.0))
	# Heavy hulls take a moment to start and stop turning, and slide sideways a little.
	_turn = lerpf(_turn, rudder * deg_to_rad(type.turn_rate) * grip, 1.0 - exp(-2.5 * delta))
	heading -= _turn * delta
	_course = lerp_angle(_course, heading, 1.0 - exp(-1.8 * delta))
	position += velocity() * delta


## Rides the waves by checking the water height at the bow, stern and both sides.
func float_on(ocean: Ocean, delta: float) -> void:
	var ahead := forward() * type.length * 0.38
	var right := Vector3(cos(heading), 0.0, -sin(heading)) * type.beam * 0.5
	var bow := ocean.height_at(position + ahead)
	var stern := ocean.height_at(position - ahead)
	var port := ocean.height_at(position - right)
	var starboard := ocean.height_at(position + right)

	var tilt := 1.0 - exp(-4.0 * delta)
	_height = lerpf(_height, (bow + stern + port + starboard) / 4.0, 1.0 - exp(-8.0 * delta))
	_pitch = lerpf(_pitch, atan2(bow - stern, type.length * 0.76) + _sunk * 0.05, tilt)
	var lean := _turn * speed * 0.012
	_roll = lerpf(_roll, atan2(starboard - port, type.beam) + lean + _sunk * 0.03, tilt)
	position.y = _height - _sunk
	rotation = Vector3(_pitch, heading, _roll)

	model.set_sails(sails)
	model.set_wheel(rudder)
	_leave_wake(delta)


func sink(delta: float) -> void:
	sails = move_toward(sails, 0.0, delta * 0.3)
	speed = move_toward(speed, 0.0, delta * 3.0)
	position += velocity() * delta
	_sunk = minf(_sunk + delta * 1.6, type.mast_height + 8.0)


func is_under_water() -> bool:
	return _sunk >= type.mast_height + 8.0


## How far a point is from the line running down the middle of the ship.
func distance_to(point: Vector3) -> float:
	return _flat(point - _closest_on_keel(point)).length()


## Moves the ship out of a rock and bounces it back.
func bump(rock_position: Vector3, overlap: float) -> void:
	position += _flat(_closest_on_keel(rock_position) - rock_position).normalized() * overlap
	speed = -speed * 0.35


## Slides the ship back off a beach or a pier.
func run_aground(push: Vector3) -> void:
	position += _flat(push)
	speed = minf(speed, 0.5) * 0.8


## Points around the edge of the hull at the waterline, for checking the depth.
func outline() -> PackedVector3Array:
	var ahead := forward()
	var right := ahead.cross(Vector3.UP)
	var points := PackedVector3Array()
	for spot: Vector2 in [Vector2(0.0, 0.47), Vector2(0.4, 0.25), Vector2(-0.4, 0.25), Vector2(0.45, -0.1),
			Vector2(-0.45, -0.1), Vector2(0.36, -0.46), Vector2(-0.36, -0.46)]:
		points.append(_flat(position) + right * spot.x * type.beam + ahead * spot.y * type.length)
	return points


func _leave_wake(delta: float) -> void:
	for i in wake.size():
		wake[i].z += delta
	var stern := position - forward() * type.length * 0.42
	if wake.size() < 2 or wake[1].z >= WAKE_SECONDS / (WAKE_POINTS - 2):
		wake.push_front(Vector3(stern.x, stern.z, 0.0))
	wake[0] = Vector3(stern.x, stern.z, 0.0) # the newest point stays on the ship
	if wake.size() > WAKE_POINTS:
		wake.resize(WAKE_POINTS)


func _closest_on_keel(point: Vector3) -> Vector3:
	var half := (type.length - type.beam) * 0.5
	return position + forward() * clampf(_flat(point - position).dot(forward()), -half, half)


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


func _rebuild() -> void:
	if _busy or not is_node_ready() or type == null:
		return
	model.build(type, hull_color, sail_color, guns(), haunted)
	model.set_sails(sails if not Engine.is_editor_hint() else 1.0)
	lantern.position = model.lantern
	lantern.light_color = Color("5dffb0") if haunted else Color("ffcf7a")
	rebuilt.emit()
