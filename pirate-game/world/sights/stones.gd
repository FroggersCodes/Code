@tool
class_name Stones
extends Sight
## An old stone circle with glowing runes. Listen to it and the wind blows your way for a while.

signal listened

const STONE := Color("85878a")
const RUNE := Color("66f0e0")


func _build() -> void:
	const COUNT := 9
	for i in COUNT:
		var angle := TAU * i / COUNT
		var foot := Vector3(sin(angle) * 9.0, 0.0, cos(angle) * 9.0)
		foot.y = _ground(foot.x, foot.z) - 0.6
		var tall := _model.random.randf_range(3.4, 5.0)
		if i == 4: # one has fallen over
			_model.place = Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, 1.45), foot + Vector3.UP * 0.9)
			_solid_box(foot + Vector3(0.0, 1.0, tall * 0.5), Vector3(1.4, 1.0, tall), Basis(Vector3.UP, angle))
		else:
			_model.place = Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.BACK, _model.random.randf_range(-0.07, 0.07)), foot)
			_solid_box(foot + Vector3.UP * tall * 0.5, Vector3(1.4, tall, 0.8), Basis(Vector3.UP, angle))
		_model.quad(Vector3(-0.72, 0, -0.4), Vector3(0.72, 0, -0.4), Vector3(0.55, tall, -0.3), Vector3(-0.5, tall * 0.94, -0.3), STONE, Vector3.FORWARD)
		_model.quad(Vector3(-0.72, 0, 0.4), Vector3(0.72, 0, 0.4), Vector3(0.55, tall, 0.3), Vector3(-0.5, tall * 0.94, 0.3), STONE, Vector3.BACK)
		_model.quad(Vector3(-0.72, 0, -0.4), Vector3(-0.72, 0, 0.4), Vector3(-0.5, tall * 0.94, 0.3), Vector3(-0.5, tall * 0.94, -0.3), STONE.darkened(0.1), Vector3.LEFT)
		_model.quad(Vector3(0.72, 0, -0.4), Vector3(0.72, 0, 0.4), Vector3(0.55, tall, 0.3), Vector3(0.55, tall, -0.3), STONE.darkened(0.1), Vector3.RIGHT)
		_model.quad(Vector3(-0.5, tall * 0.94, -0.3), Vector3(0.55, tall, -0.3), Vector3(0.55, tall, 0.3), Vector3(-0.5, tall * 0.94, 0.3), Color("74905e"), Vector3.UP)
		_model.glow = 1.0
		for mark in 3: # runes on the side facing the middle
			var y := tall * (0.38 + 0.17 * mark)
			_model.box(Vector3(0.0, y, -0.38), Vector3(0.07, 0.42, 0.06), RUNE)
			_model.box(Vector3(0.1 * (1 - mark), y + 0.1, -0.38), Vector3(0.26, 0.06, 0.06), RUNE)
		_model.glow = 0.0
	_model.place = Transform3D.IDENTITY
	_model.spar(Vector3(0.0, -0.6, 0.0), Vector3(0.0, 0.55, 0.0), 1.7, 1.5, STONE.darkened(0.08), 9)
	_model.glow = 1.0
	_model.spar(Vector3(0.0, 0.55, 0.0), Vector3(0.0, 0.57, 0.0), 0.9, 0.9, RUNE.darkened(0.35), 9)
	_model.glow = 0.0
	_solid_pole(Vector3(0.0, -0.6, 0.0), 1.15, 1.6)
	var spot := Spot.make("Listen to the stones", Vector3.UP * 0.8, listened.emit, 3.4)
	_add(spot, "Altar")


func _ready() -> void:
	add_to_group("stones")
