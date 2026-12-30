@tool
class_name Ship
extends Node3D
## The ship you sail: how it's painted, how it steers, and how it floats.

const SAIL_SPEED := 0.6 # how fast sails go up and down, in full sails per second
const RUDDER_SPEED := 2.2
const ACCELERATION := 2.4
const SLOWDOWN := 1.8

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

var hull := 100.0 # health left
var sails := 0.0 # 0 is rolled up, 1 is full
var rudder := 0.0 # -1 is hard left, 1 is hard right
var speed := 0.0 # metres per second
var heading := 0.0 # radians, 0 faces -Z

var _height := 0.0
var _pitch := 0.0
var _roll := 0.0
var _sunk := 0.0

@onready var model: ShipModel = $Model
@onready var camera: HelmCamera = $HelmCamera


func _ready() -> void:
	_rebuild()


func customize(new_type: ShipType, new_hull_color: Color, new_sail_color: Color) -> void:
	type = new_type
	hull_color = new_hull_color
	sail_color = new_sail_color


## A fresh ship at the starting point, already moving at half sail.
func launch() -> void:
	hull = type.max_hull
	sails = 0.5
	rudder = 0.0
	speed = type.top_speed * 0.5
	heading = 0.0
	position = Vector3.ZERO
	_sunk = 0.0


func forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func steer(sail_input: float, turn_input: float, delta: float) -> void:
	sails = clampf(sails + sail_input * SAIL_SPEED * delta, 0.0, 1.0)
	rudder = move_toward(rudder, turn_input, RUDDER_SPEED * delta)
	var target := type.top_speed * sails
	speed = move_toward(speed, target, (ACCELERATION if target > speed else SLOWDOWN) * delta)
	# A slow ship turns slowly, but it can always turn a bit so you never get stuck.
	var grip := lerpf(0.4, 1.0, clampf(speed / type.top_speed, 0.0, 1.0))
	heading -= rudder * deg_to_rad(type.turn_rate) * grip * delta
	position += forward() * speed * delta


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
	var lean := rudder * speed / type.top_speed * 0.07
	_roll = lerpf(_roll, atan2(starboard - port, type.beam) + lean + _sunk * 0.03, tilt)
	position.y = _height - _sunk
	rotation = Vector3(_pitch, heading, _roll)

	model.set_sails(sails)
	model.set_wheel(rudder)


func sink(delta: float) -> void:
	sails = move_toward(sails, 0.0, delta * 0.3)
	speed = move_toward(speed, 0.0, delta * 3.0)
	position += forward() * speed * delta
	_sunk = minf(_sunk + delta * 1.6, type.mast_height + 8.0)


## How far a point is from the line running down the middle of the ship.
func distance_to(point: Vector3) -> float:
	return _flat(point - _closest_on_keel(point)).length()


## Moves the ship out of a rock and bounces it back.
func bump(rock_position: Vector3, overlap: float) -> void:
	position += _flat(_closest_on_keel(rock_position) - rock_position).normalized() * overlap
	speed = -speed * 0.35


func _closest_on_keel(point: Vector3) -> Vector3:
	var half := (type.length - type.beam) * 0.5
	return position + forward() * clampf(_flat(point - position).dot(forward()), -half, half)


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


func _rebuild() -> void:
	if not is_node_ready() or type == null:
		return
	model.build(type, hull_color, sail_color)
	model.set_sails(sails if not Engine.is_editor_hint() else 1.0)
	camera.position = model.eye
