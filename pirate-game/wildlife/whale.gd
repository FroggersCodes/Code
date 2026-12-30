class_name Whale
extends Node3D
## Comes up for air, blows, then dives with its tail in the air.

signal blew(where: Vector3)

const SECONDS := 15.0

var _clock := 0.0
var _heading := randf() * TAU
var _tail: Node3D


func _ready() -> void:
	const BACK := Color("3b4a58")
	var body := LowPoly.new(8)
	body.ball(Vector3(0, 0, 0), Vector3(4.6, 3.6, 13.0), BACK, 10)
	body.spar(Vector3(0, 0.1, 4.5), Vector3(0, 0.2, 10.5), 1.35, 0.42, BACK, 9)
	body.triangle(Vector3(0, 1.5, 2.6), Vector3(0, 1.3, 4.1), Vector3(0, 2.3, 4.2), BACK.darkened(0.12), Vector3.RIGHT)
	body.triangle(Vector3(0, 1.5, 2.6), Vector3(0, 1.3, 4.1), Vector3(0, 2.3, 4.2), BACK.darkened(0.12), Vector3.LEFT)
	body.add_to(self, "Body")
	var flukes := LowPoly.new()
	for side: float in [-1.0, 1.0]:
		flukes.quad(Vector3(0, 0, 0), Vector3(1.6 * side, 0.05, 0.5), Vector3(3.0 * side, 0.1, 2.1), Vector3(0.25 * side, 0, 1.5), BACK.darkened(0.1), Vector3.UP)
		flukes.quad(Vector3(0, -0.1, 0), Vector3(1.6 * side, -0.05, 0.5), Vector3(3.0 * side, 0.0, 2.1), Vector3(0.25 * side, -0.1, 1.5), BACK.lightened(0.2), Vector3.DOWN)
	_tail = flukes.add_to(self, "Tail")
	_tail.position = Vector3(0, 0.2, 10.2)


func update(ocean: Ocean, delta: float) -> void:
	var before := _clock
	_clock += delta
	if _clock > SECONDS:
		queue_free()
		return
	position += Vector3(-sin(_heading), 0.0, -cos(_heading)) * 2.2 * delta
	# Up, along for a while, then nose down until only the tail is left.
	var up := smoothstep(0.0, 3.5, _clock) * (1.0 - smoothstep(8.5, 15.0, _clock))
	var dive := smoothstep(8.0, 12.0, _clock)
	position.y = ocean.height_at(position) + lerpf(-7.0, -0.7, up) + dive * 1.5
	rotation = Vector3(0.12 * (1.0 - up) - dive * 1.05, _heading, 0.0)
	_tail.rotation.x = 0.25 * sin(_clock * 1.6) + dive * 0.5
	if before < 3.6 and _clock >= 3.6:
		Burst.splash(get_parent(), to_global(Vector3(0.0, 1.7, -4.2)), 1.7)
		blew.emit(position)
