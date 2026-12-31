class_name AnchorTrap
extends Trap
## An anchor that swings across the corridor on a chain, through a slot in the ceiling.

const EVERY := 2.7 # there and back
const LONG := 5.0 # of its chain
const FAR := 0.86 # how far it swings, in radians
const DAMAGE := 28.0
const PUSH := 7.0

var _arm := Node3D.new()


static func draft() -> void:
	Kit.draft(&"swinging_anchor", Props.swinging_anchor)


func _ready() -> void:
	_arm.position.y = LONG + 0.62
	_arm.add_child(Kit.part(&"swinging_anchor", Props.swinging_anchor))
	add_child(_arm)


func _lean(clock: float) -> float:
	return FAR * sin(TAU * _turn(clock, EVERY) / EVERY)


## Where the middle of the anchor is.
func _anchor_at(clock: float) -> Vector3:
	var lean := _lean(clock)
	return _arm.position + Vector3(sin(lean), -cos(lean), 0.0) * (LONG - 0.5)


func hurts(spot: Vector3, clock: float) -> bool:
	var anchor := _anchor_at(clock)
	var speed := absf(_lean(clock + 0.02) - _lean(clock - 0.02)) / 0.04
	return absf(spot.z) < 0.55 and absf(spot.x - anchor.x) < 1.15 and anchor.y - 1.0 < spot.y + 1.8 and speed > 0.35


func show_at(clock: float) -> void:
	_arm.rotation.z = _lean(clock)


func _make_noise(before: float, now: float) -> void:
	if _passed(EVERY * 0.5, before, now, EVERY) or _passed(EVERY - 0.02, before, now, EVERY):
		made_noise.emit("swing", global_position + Vector3.UP, 0.42)


func hit(dungeon: Dungeon, spot: Vector3) -> void:
	var anchor := _anchor_at(_clock)
	var way := signf(_lean(_clock + 0.02) - _lean(_clock - 0.02))
	if dungeon.hurt_you(DAMAGE, to_global(anchor)):
		made_noise.emit("clang", to_global(anchor), 0.8)
		dungeon.player.push_from(to_global(spot - Vector3(way * 2.0, 0.0, -signf(spot.z) * 1.2)), PUSH)
