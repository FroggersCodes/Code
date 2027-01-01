class_name EelTrap
extends Trap
## A moray eel in each wall. One looks out, and a moment later it goes for whatever's in front of it. They take turns,
## and neither of them can reach right across.

const EVERY := 3.2
const PEEKS := 0.62 # seconds you can see its nose for
const LUNGES := 0.14
const STAYS := 0.3
const REACH := 5.0 # metres out of the wall
const HIGH := 0.95
const DAMAGE := 24.0

var _eels: Array[Node3D] = []


static func draft() -> void:
	Kit.draft(&"eel", Lurkers.eel)
	Kit.draft(&"eel_hole", Lurkers.eel_hole)


func _ready() -> void:
	for side: float in [-1.0, 1.0]:
		var home := Node3D.new()
		home.transform = Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * HALF, HIGH, 0.0))
		add_child(home)
		home.add_child(Kit.part(&"eel_hole", Lurkers.eel_hole))
		var eel := Kit.part(&"eel", Lurkers.eel)
		home.add_child(eel)
		_eels.append(eel)


## How far out it is, in metres.
func _out(which: int, clock: float) -> float:
	var turn := _turn(clock, EVERY, which * EVERY * 0.5)
	if turn < PEEKS:
		return 0.5 * smoothstep(0.0, 0.25, turn) + 0.05 * sin(turn * 26.0)
	turn -= PEEKS
	if turn < LUNGES + STAYS:
		return lerpf(0.5, REACH, smoothstep(0.0, LUNGES, turn))
	return lerpf(REACH, -0.4, smoothstep(0.0, 0.75, turn - LUNGES - STAYS))


func hurts(spot: Vector3, clock: float) -> bool:
	for i in 2:
		var out := _out(i, clock)
		var side := -1.0 if i == 0 else 1.0
		if out > 0.9 and absf(spot.z) < 0.62 and spot.y < HIGH + 0.38 and spot.x * side > HALF - out - 0.3:
			return true
	return false


func show_at(clock: float) -> void:
	for i in 2:
		var out := _out(i, clock)
		_eels[i].position.z = out
		_eels[i].rotation.y = 0.05 * sin(clock * 5.0 + i) * smoothstep(1.0, 3.0, out)
		_eels[i].visible = out > -0.35


func _make_noise(before: float, now: float) -> void:
	for i in 2:
		var mouth := to_global(Vector3((-1.0 if i == 0 else 1.0) * (HALF - 0.5), HIGH, 0.0))
		if _passed(0.05, before, now, EVERY, i * EVERY * 0.5):
			made_noise.emit("bubbles", mouth, 1.3)
		if _passed(PEEKS, before, now, EVERY, i * EVERY * 0.5):
			made_noise.emit("swing", mouth, 0.6)
			made_noise.emit("snap", mouth, 1.3)


func hit(dungeon: Dungeon, spot: Vector3) -> void:
	dungeon.hurt_you(DAMAGE, to_global(Vector3(signf(spot.x) * HALF, HIGH, 0.0)))
