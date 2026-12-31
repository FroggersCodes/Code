@tool
class_name Battery
extends Sight
## An old gun battery that nobody has manned for years. The guns point out to sea, along +Z,
## and the shot is still there.

const STONE := Color("8f897b")
const DECK := 4.7 # how far the wall is from the middle

@export var shot: Supply
@export var shot_count := 12


func _build() -> void:
	# The wall bends round the front, with a gap for each gun. One end has fallen down.
	for part: Array in [[-78.0, -36.0, 1.0], [-15.0, 15.0, 1.05], [36.0, 62.0, 0.95], [62.0, 84.0, 0.45]]:
		var line := PackedVector3Array()
		for i in 5:
			var angle := deg_to_rad(lerpf(part[0], part[1], i / 4.0))
			var spot := Vector3(sin(angle) * DECK, 0.0, cos(angle) * DECK)
			spot.y = _ground(spot.x, spot.z)
			line.append(spot)
			if i > 0:
				var middle := (line[i - 1] + spot) * 0.5
				_solid_box(middle + Vector3.UP * part[2] * 0.4, Vector3(0.7, part[2] + 0.5, line[i - 1].distance_to(spot) + 0.2), Basis.looking_at(spot - line[i - 1]))
		Buildings.stone_wall(_model, line, part[2], STONE)
	for i in 11: # the stones that fell off it
		var spot := Vector3(4.6 + _model.random.randf_range(-0.6, 1.7), 0.0, 1.2 + _model.random.randf_range(-1.6, 1.4))
		spot.y = _ground(spot.x, spot.z)
		_model.use(Surface.ROCK, STONE.darkened(_model.random.randf() * 0.15)).ball(spot + Vector3.UP * 0.08, Vector3(0.5, 0.34, 0.42) * _model.random.randf_range(0.6, 1.2), 9, 0.22)

	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, deg_to_rad(25.5) * side)
		var spot := turn * Vector3(0.0, 0.0, 3.1)
		spot.y = _ground(spot.x, spot.z)
		_model.place = Transform3D(turn, spot)
		_model.along = Vector3.RIGHT
		for i in 9: # a wooden floor under each gun
			_model.use(Surface.PLANKS, Buildings.GREY_WOOD.darkened(_model.random.randf() * 0.2))
			_model.box(Vector3(_model.random.randf_range(-0.05, 0.05), 0.03, i * 0.27 - 1.35), Vector3(1.7, 0.07, 0.25), 0.008)
		_model.along = Vector3.ZERO
		if side < 0.0: # this one has lost its wheels, and lies nose down
			_model.place = Transform3D(turn * Basis.from_euler(Vector3(0.2, 0.18, 0.14)), spot + Vector3(0.0, -0.16, 0.0))
		else:
			_model.place.origin.y += 0.06
		Buildings.cannon(_model, Buildings.GREY_WOOD.darkened(0.3))
		_solid_box(spot + Vector3.UP * 0.5, Vector3(0.8, 1.1, 2.3), turn)
	_model.place = Transform3D.IDENTITY

	var pile := _hide_find(Find.Look.SHOT, Vector3(0.0, _ground(0.0, 1.5), 1.5), 0.12)
	pile.supply = shot
	pile.supply_count = shot_count

	for spot: Vector3 in [Vector3(-3.3, 0.0, -0.3), Vector3(-3.6, 0.0, 0.5), Vector3(-2.75, 0.0, 0.35)]:
		Buildings.barrel(_model, Vector3(spot.x, _ground(spot.x, spot.z), spot.z), 0.95, Buildings.GREY_WOOD)
	_solid_box(Vector3(-3.2, _ground(-3.2, 0.2) + 0.4, 0.2), Vector3(1.5, 1.0, 1.4))
	Buildings.crate(_model, Vector3(2.9, _ground(2.9, -0.4) + 0.3, -0.4), 0.62, 0.5)

	# What's left of their flag. You can see it from the sea.
	var foot := Vector3(-2.2, _ground(-2.2, -2.9), -2.9)
	var top := foot + Vector3(0.25, 7.6, 0.1)
	_model.use(Surface.WOOD, Buildings.GREY_WOOD).spar(foot - Vector3.UP * 0.5, top, 0.085, 0.05, 9)
	_model.use(Surface.ROCK, STONE)
	for i in 6: # stones to hold it up
		_model.ball(foot + Vector3(cos(i * 1.05), 0.1, sin(i * 1.05)) * 0.34, Vector3(0.4, 0.36, 0.36), 8, 0.2)
	for i in 3: # three strips, each one shorter
		Buildings.cloth(_model, top - Vector3.UP * (0.12 + i * 0.36), Vector3([1.9, 1.35, 0.8][i], -0.12, 0.0), Vector3(0.0, -0.35, 0.0), Color("7c2b26").darkened(0.08 * i), 0.3)
	_solid_pole(foot, 3.0, 0.14)
	for i in 7: # nobody has weeded it for a while
		var out := Vector2.from_angle(PI * (1.05 + i * 0.16)) * 5.4 # round the back
		var spot := transform * Vector3(out.x, 0.0, out.y)
		island.add_plant(Plants.Kind.FERN if i % 3 else Plants.Kind.BUSH, spot.x, spot.z, 0.7)
