@tool
class_name Temple
extends Sight
## A stepped stone temple with a golden idol on top. The stairs face +Z.

const STONE := Color("9a9884")
const MOSS := Color("7c8f58")
const TIERS := 4
const TIER_HEIGHT := 1.6

@export var idol: Good


func _build() -> void:
	for i in TIERS:
		var wide := 15.0 - i * 3.0
		var y := i * TIER_HEIGHT
		var stone := STONE.darkened(0.05 * (i % 2))
		_model.use(Surface.MASONRY, stone)
		_tier(wide + 0.3, wide, y - (3.0 if i == 0 else 0.0), y + TIER_HEIGHT - 0.3)
		_model.box(Vector3(0.0, y + TIER_HEIGHT - 0.42, 0.0), Vector3(wide + 0.34, 0.2, wide + 0.34), 0.03)
		_model.box(Vector3(0.0, y + TIER_HEIGHT - 0.15, 0.0), Vector3(wide + 0.1, 0.34, wide + 0.1), 0.05)
		if i < TIERS - 1: # grass has grown on the ledges
			for side in 4:
				_model.place = Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO)
				_model.use(Surface.TURF, MOSS)
				var out := wide * 0.5 - 0.72
				for part in 3:
					_model.ball(Vector3((part - 1) * wide * 0.3 + _model.random.randf_range(-0.8, 0.8), y + TIER_HEIGHT, out), Vector3(_model.random.randf_range(2.0, 3.6), 0.16, _model.random.randf_range(0.7, 1.2)), 12, 0.1)
				if side > 0:
					_vines(Vector3(_model.random.randf_range(-0.35, 0.35) * wide, y + TIER_HEIGHT + 0.03, wide * 0.5 + 0.1), _model.random.randf_range(1.2, 2.6))
			_model.place = Transform3D.IDENTITY
		_solid_box(Vector3(0.0, y + TIER_HEIGHT * 0.5 - 1.5, 0.0), Vector3(wide + 0.1, TIER_HEIGHT + 3.0, wide + 0.1))
	var top := TIERS * TIER_HEIGHT
	var edge := (15.0 - (TIERS - 1) * 3.0) * 0.5

	# The staircase, with a smooth ramp underneath so you can run up it.
	var foot := Vector3(0.0, _ground(0.0, edge + 9.0) - 0.05, edge + 9.0)
	var steps := int((top - foot.y) / 0.26)
	for i in steps:
		var t := (i + 0.5) / steps
		_model.use(Surface.MASONRY, STONE.lightened(_model.random.randf_range(-0.05, 0.09)))
		_model.box(Vector3(0.0, lerpf(foot.y, top, t) - 0.35, lerpf(foot.z, edge - 0.2, t)), Vector3(3.1, 0.9, 9.4 / steps + 0.07), 0.03)
	for side: float in [-1.0, 1.0]:
		_model.use(Surface.MASONRY, STONE.darkened(0.08))
		_model.quad(Vector3(1.98 * side, foot.y - 0.6, foot.z), Vector3(1.98 * side, foot.y + 0.3, foot.z), Vector3(1.98 * side, top + 0.3, edge),
				Vector3(1.98 * side, top - 2.0, edge), Vector3(side, 0.0, 0.0))
		var rail := Vector3(1.74 * side, top + 0.2, edge) - Vector3(1.74 * side, foot.y + 0.2, foot.z)
		_model.place = Transform3D(Basis.looking_at(rail), Vector3(1.74 * side, foot.y + 0.2, foot.z) + rail * 0.5)
		_model.box(Vector3.ZERO, Vector3(0.52, 0.5, rail.length()), 0.05)
		_model.place = Transform3D.IDENTITY
		_solid_ramp(foot + Vector3(1.74 * side, 0.55, 0.0), Vector3(1.74 * side, top + 0.55, edge), 0.5, 0.8)
		_serpent(Vector3(1.74 * side, foot.y, foot.z + 0.35))
	_solid_ramp(foot, Vector3(0.0, top + 0.06, edge + 0.2), 3.0) # a touch high, so there's no lip at the top

	_add_shrine(top)
	for side: float in [-1.0, 1.0]:
		_model.place = Transform3D(Basis.IDENTITY, Vector3(3.3 * side, foot.y, foot.z + 0.6))
		_model.use(Surface.MASONRY, STONE).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.42, -0.4), Vector2(0.42, 0.2), Vector2(0.26, 0.3), Vector2(0.22, 1.1), Vector2(0.46, 1.36), Vector2(0.5, 1.6), Vector2(0.4, 1.6), Vector2(0.0, 1.45)]), 14)
		_model.place = Transform3D.IDENTITY
		_solid_pole(Vector3(3.3 * side, foot.y, foot.z + 0.6), 1.6, 0.42)
		_add_fire(Vector3(3.3 * side, foot.y + 1.5, foot.z + 0.6), 0.9)
	island.keep_clear(position.x, position.z, 10.0)
	var before := transform * Vector3(0.0, 0.0, foot.z)
	island.keep_clear(before.x, before.z, 5.0)


## Four sloping walls, `low` metres wide at the bottom and `high` at the top.
func _tier(low: float, high: float, from: float, to: float) -> void:
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		_model.quad(turn * Vector3(-low * 0.5, from, low * 0.5), turn * Vector3(low * 0.5, from, low * 0.5), turn * Vector3(high * 0.5, to, high * 0.5), turn * Vector3(-high * 0.5, to, high * 0.5), turn * Vector3.BACK)


func _add_shrine(top: float) -> void:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var foot := Vector3(corner.x * 2.2, top, corner.y * 2.2)
		_model.use(Surface.MASONRY, STONE.lightened(0.04))
		_model.box(foot + Vector3.UP * 0.18, Vector3(0.95, 0.36, 0.95))
		_model.box(foot + Vector3.UP * 1.5, Vector3(0.6, 2.4, 0.6), 0.05)
		_model.box(foot + Vector3.UP * 2.78, Vector3(0.9, 0.32, 0.9))
		_model.use(Surface.PLASTER, Color("a5503a")) # what's left of the old paint
		for y: float in [0.62, 2.4]:
			_model.box(foot + Vector3.UP * y, Vector3(0.64, 0.12, 0.64), 0.01)
		_solid_box(foot + Vector3.UP * 1.5, Vector3(0.7, 3.0, 0.7))
	_model.use(Surface.MASONRY, STONE.darkened(0.06))
	_model.box(Vector3(0.0, top + 3.2, 0.0), Vector3(6.0, 0.5, 6.0))
	_model.box(Vector3(0.0, top + 3.62, 0.0), Vector3(5.2, 0.36, 5.2))
	_model.box(Vector3(0.0, top + 4.1, 0.0), Vector3(3.4, 0.7, 3.4))
	_model.use(Surface.TURF, MOSS).ball(Vector3(0.3, top + 3.8, 0.4), Vector3(4.7, 0.2, 4.4), 14, 0.08)
	_model.ball(Vector3(-0.3, top + 4.46, 0.1), Vector3(3.0, 0.22, 2.8), 12, 0.08)
	_model.use(Surface.PLASTER, Color("a5503a"))
	for side in 4: # a row of carved suns
		_model.place = Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(0.0, top, 0.0))
		for i in 5:
			var middle := Vector3(-2.2 + i * 1.1, 3.2, 3.0)
			for ray in 8:
				var out := Vector3(cos(TAU * ray / 8.0), sin(TAU * ray / 8.0), 0.0)
				_model.spar(middle + out * 0.06, middle + out * 0.2, 0.03, 0.012, 5)
	for i in 5:
		_model.place = Transform3D(Basis(Vector3.UP, 0.9 + i * 1.25), Vector3.ZERO)
		_vines(Vector3(_model.random.randf_range(-1.8, 1.8), top + 3.5, 3.04), _model.random.randf_range(0.9, 1.7))
	_model.place = Transform3D.IDENTITY
	_model.use(Surface.MASONRY, STONE.lightened(0.08))
	_model.box(Vector3(0.0, top + 0.4, -0.4), Vector3(1.1, 0.8, 0.85))
	_model.box(Vector3(0.0, top + 0.1, -0.4), Vector3(1.4, 0.2, 1.1))
	_model.box(Vector3(0.0, top + 0.9, -0.4), Vector3(1.35, 0.2, 1.05))
	_solid_box(Vector3(0.0, top + 0.5, -0.4), Vector3(1.35, 1.0, 1.05))
	_hide_find(Find.Look.IDOL, Vector3(0.0, top + 1.0, -0.4)).good = idol


## A stone snake's head, looking away from the stairs.
func _serpent(where: Vector3) -> void:
	var before := _model.place
	_model.place = Transform3D(Basis.IDENTITY, where)
	_model.use(Surface.MASONRY, STONE.lightened(0.03))
	_model.box(Vector3(0.0, 0.1, 0.05), Vector3(0.86, 0.5, 1.5), 0.08)
	_model.place = Transform3D(Basis(Vector3.RIGHT, -0.24), where + Vector3(0.0, 0.78, 0.0))
	_model.box(Vector3(0.0, 0.06, 0.0), Vector3(0.9, 0.52, 1.5), 0.1)
	_model.box(Vector3(0.0, 0.0, 0.72), Vector3(0.66, 0.4, 0.5), 0.1)
	for side: float in [-1.0, 1.0]:
		_model.use(Surface.PLASTER, Color("a5503a")).ball(Vector3(side * 0.44, 0.16, 0.2), Vector3(0.12, 0.26, 0.3), 12)
		_model.use(Surface.MASONRY, STONE.lightened(0.2))
		for i in 3:
			_model.spar(Vector3(side * 0.3, -0.16, 0.9 - i * 0.22), Vector3(side * 0.3, -0.42, 0.92 - i * 0.22), 0.07, 0.01, 6)
	_model.place = before
	_solid_box(where + Vector3(0.0, 0.5, 0.2), Vector3(0.9, 1.4, 1.7))


## Leafy vines hanging down a wall that faces +Z.
func _vines(from: Vector3, long: float) -> void:
	var random := _model.random
	_leaves.place = _model.place
	for strand in 7:
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		var x := from.x + (strand - 3) * 0.24 + random.randf_range(-0.1, 0.1)
		var drop := long * random.randf_range(0.45, 1.0)
		for i in 6:
			var t := i / 5.0
			path.append(Vector3(x + 0.1 * sin(t * 4.0 + strand), from.y + 0.05 - drop * t, from.z - 0.14 + 0.18 * minf(t * 5.0, 1.0)))
			radii.append(0.014)
		_model.use(Surface.BARK, Color("66583c")).tube(path, radii, 4)
		for i in int(drop * 9.0):
			var t := (i + 0.6) / (drop * 9.0)
			var spot := Vector3(x + 0.1 * sin(t * 4.0 + strand), from.y + 0.05 - drop * t, from.z + 0.05)
			_leaves.use(Surface.PLAIN, Color("5f8a3c").lerp(Color("8aa550"), random.randf()))
			var way := Vector3(random.randf_range(-0.8, 0.8), random.randf_range(-1.0, -0.1), random.randf_range(0.15, 0.6)).normalized()
			_leaves.leaf(spot, way * 0.24, Vector3(0.0, 0.5, 1.0), 0.16, Vector3(way.x * 0.4, 0.5, 1.0))


func _ready() -> void:
	add_to_group("temples")
