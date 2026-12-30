class_name Dolphin
extends Node3D
## Leaps along beside a ship for a while, then dives and leaves.

signal splashed(where: Vector3)

const LEAP := 1.9 # metres out of the water
const EVERY := 2.6 # seconds from one leap to the next

var _ship: Ship
var _side := 1.0
var _apart := 8.0
var _ahead := 0.0
var _clock := 0.0
var _left := 0.0


static func make(ship: Ship, side: float, place: int) -> Dolphin:
	var dolphin := Dolphin.new()
	dolphin._ship = ship
	dolphin._side = side
	dolphin._apart = ship.type.beam * 0.5 + 5.5 + place * 2.6
	dolphin._ahead = 6.0 - place * 4.5
	dolphin._clock = -place * 0.55
	dolphin._left = randf_range(24.0, 34.0)
	return dolphin


func _ready() -> void:
	const BACK := Color("4f6b7f")
	const BELLY := Color("c9d6da")
	var body := LowPoly.new()
	body.spar(Vector3(0, 0, -0.5), Vector3(0, 0, 0.3), 0.27, 0.26, BACK, 8)
	body.spar(Vector3(0, -0.03, -0.95), Vector3(0, 0, -0.5), 0.12, 0.27, BACK, 8)
	body.spar(Vector3(0, -0.07, -1.25), Vector3(0, -0.05, -0.92), 0.045, 0.08, BACK.lightened(0.1), 6)
	body.spar(Vector3(0, 0, 0.3), Vector3(0, 0.03, 1.2), 0.26, 0.06, BACK, 8)
	body.ball(Vector3(0, -0.12, -0.25), Vector3(0.4, 0.34, 1.5), BELLY, 7)
	body.triangle(Vector3(0, 0.22, -0.2), Vector3(0, 0.22, 0.25), Vector3(0, 0.55, 0.32), BACK.darkened(0.1), Vector3.RIGHT)
	body.triangle(Vector3(0, 0.22, -0.2), Vector3(0, 0.22, 0.25), Vector3(0, 0.55, 0.32), BACK.darkened(0.1), Vector3.LEFT)
	for side: float in [-1.0, 1.0]:
		body.triangle(Vector3(0, 0.03, 1.1), Vector3(0.42 * side, 0.03, 1.5), Vector3(0, 0.03, 1.32), BACK.darkened(0.1), Vector3.UP)
		body.triangle(Vector3(0.2 * side, -0.1, -0.45), Vector3(0.55 * side, -0.26, -0.05), Vector3(0.2 * side, -0.1, -0.15), BACK.darkened(0.1), Vector3.UP)
	var part := body.add_to(self, "Body")
	part.scale = Vector3.ONE * 1.25


func update(ocean: Ocean, delta: float) -> void:
	var before := fposmod(_clock, EVERY)
	_clock += delta
	_left -= delta
	var now := fposmod(_clock, EVERY)
	if _ship.speed < 4.0:
		_left = minf(_left, EVERY)
	if _left <= 0.0 and now < before: # it finishes its leap before it goes
		queue_free()
		return
	var share := now / (EVERY * 0.42) # the first part of each turn is spent in the air
	var height := LEAP * sin(share * PI) if share < 1.0 else -2.2 * sin((now / EVERY - 0.42) / 0.58 * PI)
	var ahead := _ship.forward()
	var right := ahead.cross(Vector3.UP)
	var drift := 3.0 * sin(_clock * 0.4)
	position = _ship.position * Vector3(1, 0, 1) + right * _side * _apart + ahead * (_ahead + drift)
	var water := ocean.height_at(position)
	position.y = water + height - 0.35
	rotation = Vector3(0.85 * cos(share * PI) if share < 1.0 else -0.5, _ship.heading, 0.0)
	visible = _clock > 0.0
	if _clock > 0.0 and before < EVERY * 0.42 and now >= EVERY * 0.42:
		Burst.splash(get_parent(), Vector3(position.x, water, position.z), 0.55)
		splashed.emit(position)
