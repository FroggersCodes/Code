class_name StingTrap
extends Trap
## Three jellyfish side by side that go up and down. Walk under one when it's high.

const EVERY := 3.9
const MIDDLE := 2.95 # metres up
const FAR := 2.0 # above and below that
const SIZE := 0.82
const ARMS := 1.5 # how far down they sting
const DAMAGE := 18.0
const TINT := Color("ff7ad9")

var _jellies: Array[MeshInstance3D] = []


func _ready() -> void:
	for i in 3:
		var jelly := SeaLife.jelly(SIZE, TINT, i * 0.3)
		jelly.position.x = _lane(i)
		add_child(jelly)
		_jellies.append(jelly)


func _lane(which: int) -> float:
	return (which - 1.0) * 2.35


func _height(which: int, clock: float) -> float:
	return MIDDLE + FAR * sin(TAU * (_turn(clock, EVERY) / EVERY + which / 3.0))


func hurts(spot: Vector3, clock: float) -> bool:
	for i in 3:
		var bell := _height(i, clock)
		if absf(spot.x - _lane(i)) < 1.0 and absf(spot.z) < 0.9 and spot.y + 1.65 > bell - ARMS and spot.y < bell + 0.5:
			return true
	return false


func show_at(clock: float) -> void:
	for i in 3:
		_jellies[i].position.y = _height(i, clock)


func hit(dungeon: Dungeon, spot: Vector3) -> void:
	if dungeon.hurt_you(DAMAGE, to_global(spot + Vector3.UP * 2.0)):
		made_noise.emit("zap", to_global(spot + Vector3.UP), 1.0)
		dungeon.player.push_from(to_global(Vector3(spot.x, 0.0, 0.0 if absf(spot.z) > 0.1 else -0.4)), 5.0)
