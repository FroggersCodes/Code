@tool
class_name Camp
extends Sight
## A castaway's camp: a tent, a fire, a half-built raft, and someone who's glad to see you.

signal visited

const CANVAS := Color("d3c5a0")

## Where the castaway stands.
var castaway_spot := Transform3D.IDENTITY


func _build() -> void:
	_add_tent(Vector3(-4.5, 0.0, 0.0))

	# The fire, with a ring of stones and logs to sit on.
	for i in 9:
		var out := Vector3(cos(i * TAU / 9.0), 0.0, sin(i * TAU / 9.0)) * 0.68
		_model.use(Surface.ROCK, Color("7d7a72")).ball(out + Vector3.UP * 0.05, Vector3.ONE * _model.random.randf_range(0.3, 0.42), 9, 0.2)
	_model.use(Surface.DIRT, Color("3b342e")).ball(Vector3.ZERO, Vector3(1.1, 0.14, 1.1), 12, 0.1)
	for i in 4:
		_model.use(Surface.BARK, Color("5a4634")).spar(Vector3(cos(i * 1.6), 0.05, sin(i * 1.6)) * 0.5, Vector3(cos(i * 1.6 + PI) * 0.2, 0.35, sin(i * 1.6 + PI) * 0.2), 0.08, 0.06)
	_add_fire(Vector3(0.0, 0.15, 0.0), 1.1)
	for side: float in [-1.0, 1.0]: # a pot over the fire
		_model.use(Surface.BARK, Buildings.GREY_WOOD).spar(Vector3(0.95 * side, -0.2, 0.12), Vector3(0.88 * side, 1.35, 0.0), 0.045, 0.035)
	_model.spar(Vector3(-1.05, 1.32, 0.0), Vector3(1.05, 1.32, 0.0), 0.035, 0.03)
	_model.use(Surface.IRON, Buildings.IRON).lathe(Vector3(0.0, 0.72, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.14, 0.02), Vector2(0.21, 0.12), Vector2(0.19, 0.26), Vector2(0.22, 0.29), Vector2(0.17, 0.27), Vector2(0.0, 0.2)]), 14)
	_model.tube(PackedVector3Array([Vector3(-0.19, 0.98, 0.0), Vector3(-0.12, 1.16, 0.0), Vector3(0.0, 1.32, 0.0), Vector3(0.12, 1.16, 0.0), Vector3(0.19, 0.98, 0.0)]), PackedFloat32Array([0.012, 0.012, 0.012, 0.012, 0.012]), 5)
	for i in 2:
		var turn := Basis(Vector3.UP, 0.5 + i * 2.2)
		var middle := turn * Vector3(0.0, 0.18, 2.3)
		_model.use(Surface.PALM_BARK, Color("8b7356")).spar(middle + turn * Vector3(-0.9, 0.0, 0.0), middle + turn * Vector3(0.9, 0.0, 0.0), 0.24, 0.22)

	# The raft, down by the water.
	var raft := Vector3(8.5, _ground(9.5, 1.5) + 0.15, 1.5)
	for i in 7:
		_model.use(Surface.PALM_BARK, Color("9a8262").darkened(0.06 * (i % 3)))
		_model.spar(raft + Vector3(i * 0.38, 0.0, -1.7 - 0.1 * (i % 3)), raft + Vector3(i * 0.38 + 0.04, 0.0, 1.7 - 0.2 * (i % 2)), 0.19, 0.17)
	for z: float in [-1.1, 1.1]:
		_model.use(Surface.WOOD, Buildings.GREY_WOOD).spar(raft + Vector3(-0.3, 0.23, z), raft + Vector3(2.6, 0.23, z), 0.07, 0.06)
		for i in 7: # lashed down with rope
			_model.use(Surface.ROPE, Buildings.ROPE)
			_model.tube(PackedVector3Array([raft + Vector3(i * 0.38 - 0.14, 0.08, z - 0.09), raft + Vector3(i * 0.38, 0.32, z), raft + Vector3(i * 0.38 + 0.14, 0.08, z + 0.09)]), PackedFloat32Array([0.02, 0.022, 0.02]), 5)
	Buildings.coil(_model, raft + Vector3(3.4, 0.0, 0.9))
	_solid_box(raft + Vector3(1.15, 0.0, 0.0), Vector3(2.8, 0.5, 3.4))

	# A flag on a stick, so ships might see it.
	var pole := Vector3(5.4, _ground(5.4, -3.6), -3.6)
	_model.use(Surface.BARK, Buildings.GREY_WOOD).spar(pole - Vector3.UP * 0.4, pole + Vector3(0.15, 4.6, 0.0), 0.06, 0.035)
	Buildings.cloth(_model, pole + Vector3(0.15, 4.5, 0.0), Vector3(1.3, -0.1, 0.0), Vector3(0.0, -0.8, 0.0), Color("b5473a"), 0.22)
	Buildings.barrel(_model, Vector3(-2.2, _ground(-2.2, -2.6), -2.6), 0.9)
	Buildings.crate(_model, Vector3(-1.2, _ground(-1.2, -3.0) + 0.32, -3.0), 0.65, 0.5)
	_solid_box(Vector3(-1.7, 0.4, -2.8), Vector3(1.9, 1.2, 1.0))

	castaway_spot = Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.9, _ground(1.9, -1.6), -1.6))
	var spot := Spot.make("Talk to the castaway", castaway_spot.origin + Vector3.UP, visited.emit, 3.0)
	_add(spot, "Castaway")


## An old sail over a pole, open at the front.
func _add_tent(middle: Vector3) -> void:
	const HIGH := 2.2
	const LONG := 3.4
	const WIDE := 1.7
	var foot := _ground(middle.x, middle.z)
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for i in 7: # from the ridge down to the ground, sagging a little
			var t := i / 6.0
			var row := PackedVector3Array()
			for j in 9:
				var along := (j / 8.0 - 0.5) * LONG * -side
				var sag := 0.13 * sin(t * PI) * sin(j / 8.0 * PI) + 0.05 * absf(sin(j * PI * 0.5)) * t
				row.append(middle + Vector3(side * (WIDE * pow(t, 1.12) - sag), lerpf(HIGH, foot, t) - 0.07 * sin(j / 8.0 * PI) * (1.0 - t), along))
			rows.append(row)
		_model.use(Surface.SAIL, CANVAS.darkened(0.05 if side > 0.0 else 0.0)).slab(rows, 0.02)
		for z: float in [-1.0, 1.0]: # guy ropes
			var peg := middle + Vector3(side * (WIDE + 0.5), foot, z * LONG * 0.42)
			_model.use(Surface.ROPE, Buildings.ROPE).spar(middle + Vector3(side * WIDE * 0.62, lerpf(HIGH, foot, 0.6), z * LONG * 0.48), peg, 0.012, 0.012, 4)
			_model.use(Surface.WOOD, Buildings.TIMBER).spar(peg - Vector3.UP * 0.1, peg + Vector3(side * 0.05, 0.16, 0.0), 0.025, 0.02, 5)
	_model.use(Surface.SAIL, CANVAS.darkened(0.2))
	_model.triangle(middle + Vector3(-WIDE, foot, -LONG * 0.45), middle + Vector3(WIDE, foot, -LONG * 0.45), middle + Vector3(0.0, HIGH, -LONG * 0.45), Vector3.BACK)
	_model.triangle(middle + Vector3(-WIDE, foot, -LONG * 0.45), middle + Vector3(WIDE, foot, -LONG * 0.45), middle + Vector3(0.0, HIGH, -LONG * 0.45), Vector3.FORWARD)
	_model.use(Surface.BARK, Buildings.GREY_WOOD)
	for z: float in [-1.0, 1.0]:
		_model.spar(middle + Vector3(0.0, foot - 0.3, z * LONG * 0.49), middle + Vector3(0.0, HIGH + 0.3, z * LONG * 0.49), 0.055, 0.045)
	_model.use(Surface.CLOTH, Color("8c5a45")).box(middle + Vector3(0.1, foot + 0.07, 0.0), Vector3(1.0, 0.1, 2.2), 0.04) # a bed
	_model.use(Surface.CLOTH, Color("c9b98f")).ball(middle + Vector3(0.1, foot + 0.17, -0.9), Vector3(0.7, 0.2, 0.4), 10, 0.06)
	_solid_box(middle + Vector3(0.0, 0.8, 0.0), Vector3(2.4, 1.8, LONG))


func _ready() -> void:
	add_to_group("camps")
