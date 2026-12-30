class_name HelmCamera
extends Camera3D
## First-person view from the ship's wheel. Move the mouse to look around.

## Degrees turned per pixel of mouse movement.
@export var sensitivity := 0.12

var _yaw := 0.0
var _pitch := 0.0
var _shake := 0.0


func look_ahead() -> void:
	_yaw = 0.0
	_pitch = -3.0
	_shake = 0.0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.screen_relative.x * sensitivity
		_pitch = clampf(_pitch - event.screen_relative.y * sensitivity, -70.0, 75.0)


func _process(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 1.6)
	var jolt := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * 1.6
	rotation_degrees = Vector3(_pitch, _yaw, 0.0) + jolt
