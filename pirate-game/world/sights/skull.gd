@tool
class_name Skull
extends Sight
## A giant skull with a chest in its mouth. The face looks towards +Z.

const BONE := Color("cfc9b4")
const SHADOW := Color("262b28")
const GHOST := Color("5dffb0")


func _build() -> void:
	_model.ball(Vector3(0.0, 10.0, -5.0), Vector3(17.0, 15.0, 17.0), BONE, 11, 0.03)
	_model.ball(Vector3(0.0, 5.5, -3.0), Vector3(13.0, 9.0, 13.0), BONE.darkened(0.05), 9, 0.03)
	for side: float in [-1.0, 1.0]:
		_model.ball(Vector3(3.4 * side, 9.4, 2.0), Vector3(4.6, 4.2, 3.4), SHADOW, 8)
		_model.glow = 1.0
		_model.ball(Vector3(3.3 * side, 9.2, 3.2), Vector3(1.5, 1.5, 1.4), GHOST, 7)
		_model.glow = 0.0
		_model.ball(Vector3(5.2 * side, 6.3, 0.6), Vector3(4.2, 2.6, 5.4), BONE, 7, 0.04)
		_model.triangle(Vector3(0.1 * side, 7.9, 3.65), Vector3(1.1 * side, 6.0, 3.9), Vector3(0.15 * side, 6.2, 4.1), SHADOW, Vector3.BACK)
	# The upper jaw is a roof held up by teeth, so you can walk in underneath.
	_model.box(Vector3(0.0, 4.6, 1.8), Vector3(9.4, 1.5, 6.4), BONE.darkened(0.04))
	_solid_box(Vector3(0.0, 4.6, 1.8), Vector3(9.4, 1.5, 6.4))
	for i in 6:
		if i == 2 or i == 3:
			_model.box(Vector3(-3.9 + i * 1.56, 3.5, 4.6), Vector3(1.2, 1.0, 0.8), Color("e9e4d0"))
			continue # a gap to walk through
		_model.box(Vector3(-3.9 + i * 1.56, 1.9, 4.6), Vector3(1.25, 4.6, 0.9), Color("e9e4d0"))
		_solid_box(Vector3(-3.9 + i * 1.56, 1.9, 4.6), Vector3(1.25, 5.0, 0.9))
	for side: float in [-1.0, 1.0]:
		_model.box(Vector3(4.6 * side, 1.9, 1.5), Vector3(0.9, 5.0, 7.0), BONE.darkened(0.1))
		_solid_box(Vector3(4.6 * side, 1.9, 1.5), Vector3(0.9, 5.0, 7.0))
	_model.box(Vector3(0.0, 1.9, -1.6), Vector3(9.4, 5.2, 0.6), SHADOW)
	var head := SphereShape3D.new()
	head.radius = 7.2
	_solid(head, Transform3D(Basis.IDENTITY, Vector3(0.0, 8.5, -9.0)))
	_solid_box(Vector3(0.0, 2.0, -5.0), Vector3(10.0, 6.0, 6.8))

	var chest := _hide_find(Find.Look.CHEST, Vector3(0.0, maxf(_ground(0.0, 0.2), -0.1) + 0.02, 0.2))
	chest.gold_min = 60
	chest.gold_max = 110
	for side: float in [-1.0, 1.0]:
		var spot := Vector3(4.2 * side, _ground(4.2 * side, 8.0), 8.0)
		_model.spar(spot, spot + Vector3.UP * 1.7, 0.14, 0.1, SHADOW, 5)
		var fire := Fire.new()
		fire.color = GHOST
		fire.size = 0.8
		fire.position = spot + Vector3.UP * 1.7
		_add(fire, "GhostFire")
	for i in 10: # graves on both sides of the way in
		var spot := Vector3((6.5 + 2.6 * (i % 3)) * (1.0 if i < 5 else -1.0), 0.0, 4.5 + 2.4 * (i % 5) * 0.8)
		spot.y = _ground(spot.x, spot.z)
		_model.place = Transform3D(Basis(Vector3.UP, 0.15 * sin(i * 4.0)) * Basis(Vector3.BACK, 0.12 * sin(i * 2.7)), spot)
		_model.box(Vector3(0.0, 0.5, 0.0), Vector3(0.14, 1.4, 0.12), Buildings.TIMBER)
		_model.box(Vector3(0.0, 0.75, 0.0), Vector3(0.7, 0.14, 0.13), Buildings.TIMBER)
	_model.place = Transform3D.IDENTITY
