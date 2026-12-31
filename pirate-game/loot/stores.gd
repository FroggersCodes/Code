@tool
class_name Stores
## Models of what a ship needs: cannonballs, wood and sailcloth. Some are stacked up neatly and
## some have washed up on a beach.

const SHOT := Color("3b3d42")
const RUSTY_SHOT := Color("4c423b")
const BLEACHED := Color("a99d88") # wood that's been in the sea a long time
const SAWN := Color("b98f5c")
const CANVAS := Color("d8cbab")

const ACROSS := 0.24 # a cannonball


## A pyramid of cannonballs with `wide` along each side of the bottom.
static func shot(model: MeshMaker, wide := 4) -> void:
	for layer in wide:
		var side := wide - layer
		for i in side * side:
			var x := i % side
			@warning_ignore("integer_division")
			var z := i / side
			if layer < wide - 2 and x > 0 and z > 0 and x < side - 1 and z < side - 1:
				continue # it's hidden by the ones on top
			model.use(Surface.IRON, SHOT.lerp(RUSTY_SHOT, model.random.randf()))
			model.ball(Vector3((x - (side - 1) * 0.5) * ACROSS, ACROSS * (0.5 + layer * 0.707), (z - (side - 1) * 0.5) * ACROSS), Vector3.ONE * ACROSS, 12)


## The wooden frame that stops them rolling away.
static func rack(model: MeshMaker, wide := 4) -> void:
	var out := wide * ACROSS * 0.5 + 0.035
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI * 0.5)
		var before := model.place
		model.place = before * Transform3D(turn, turn * Vector3(0.0, 0.05, out))
		model.use(Surface.WOOD, Buildings.TIMBER).box(Vector3.ZERO, Vector3(out * 2.0 + 0.16, 0.13, 0.07))
		model.place = before


## Sawn planks in a stack, along X.
static func planks(model: MeshMaker, layers := 3) -> void:
	for side: float in [-1.0, 1.0]:
		model.use(Surface.WOOD, Buildings.TIMBER).box(Vector3(side * 0.62, 0.05, 0.0), Vector3(0.1, 0.1, 0.82))
	for layer in layers:
		for i in 3:
			model.use(Surface.WOOD, SAWN.darkened(model.random.randf() * 0.16))
			model.box(Vector3(model.random.randf_range(-0.06, 0.06), 0.135 + layer * 0.075, (i - 1) * 0.255), Vector3(1.9, 0.065, 0.235), 0.008)


## A roll of sailcloth tied up with cord, lying along X.
static func bolt(model: MeshMaker, long := 1.15) -> void:
	const THICK := 0.15
	var rows: Array[PackedVector3Array] = []
	for i in 34: # round and round, then down the front to where the loose end lies on the ground
		var angle := lerpf(TAU, -0.75, minf(i / 30.0, 1.0))
		var out := THICK * lerpf(0.93, 1.02, i / 30.0)
		var spot := Vector2(cos(angle) * out, THICK + sin(angle) * out)
		if i > 30:
			spot = [Vector2(0.135, 0.025), Vector2(0.19, 0.01), Vector2(0.29, 0.012)][i - 31]
		var row := PackedVector3Array()
		for x: float in [0.5, 0.17, -0.17, -0.5]:
			row.append(Vector3(x * long, spot.y, spot.x + maxf(i - 31.0, 0.0) * x * 0.05))
		rows.append(row)
	model.use(Surface.SAIL, CANVAS).slab(rows, 0.008)
	for side: float in [-1.0, 1.0]: # you can see how it's rolled up from the ends
		for ring in 5:
			var radius := THICK * (0.93 - ring * 0.18)
			model.use(Surface.CLOTH, CANVAS.darkened(0.08 + 0.3 * (ring % 2)))
			model.spar(Vector3(side * long * (0.485 - 0.004 * ring), THICK, 0.0), Vector3(side * long * (0.492 + 0.002 * ring), THICK, 0.0), radius, radius, 14)
		var cord := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 15:
			var angle := TAU * i / 14.0
			cord.append(Vector3(side * long * 0.27, THICK + sin(angle) * THICK * 1.08, cos(angle) * THICK * 1.08))
			radii.append(0.011)
		model.use(Surface.ROPE, Buildings.ROPE).tube(cord, radii, 5, false)


## Logs and broken planks that the sea has thrown up on a beach.
static func driftwood(model: MeshMaker) -> void:
	var random := model.random
	model.use(Surface.BARK, BLEACHED)
	model.tube(PackedVector3Array([Vector3(-1.5, 0.1, 0.25), Vector3(-0.7, 0.17, 0.1), Vector3(0.2, 0.2, 0.12), Vector3(1.0, 0.16, -0.1), Vector3(1.6, 0.24, -0.35)]), PackedFloat32Array([0.15, 0.17, 0.145, 0.11, 0.06]), 11)
	model.tube(PackedVector3Array([Vector3(0.3, 0.2, 0.12), Vector3(0.75, 0.36, 0.4), Vector3(1.0, 0.62, 0.62)]), PackedFloat32Array([0.09, 0.065, 0.025]), 8) # a broken branch
	model.tube(PackedVector3Array([Vector3(-0.8, 0.18, 0.1), Vector3(-1.05, 0.42, -0.2), Vector3(-1.1, 0.6, -0.42)]), PackedFloat32Array([0.075, 0.05, 0.02]), 8)
	model.tube(PackedVector3Array([Vector3(-0.9, 0.08, -0.72), Vector3(0.1, 0.12, -0.5), Vector3(1.0, 0.09, -0.62)]), PackedFloat32Array([0.085, 0.1, 0.07]), 9)
	for i in 4:
		var before := model.place
		model.place = before * Transform3D(Basis.from_euler(Vector3(random.randf_range(-0.1, 0.1), [0.35, -0.5, 1.1, 0.1][i], [0.06, 0.2, -0.16, 0.03][i])), [Vector3(-0.3, 0.32, -0.3), Vector3(0.45, 0.2, 0.62), Vector3(-1.15, 0.12, 0.62), Vector3(0.6, 0.09, -0.95)][i])
		model.use(Surface.WOOD, BLEACHED.lerp(SAWN, 0.25 * (i % 3))).box(Vector3.ZERO, Vector3([1.7, 1.35, 0.95, 1.25][i], 0.055, 0.2), 0.01)
		model.place = before
	_weed(model, Vector3(-0.35, 0.1, 0.5))
	_weed(model, Vector3(0.9, 0.12, -0.3))


## A torn sail that's come ashore, still tied to a piece of its yard.
static func washed_up_sail(model: MeshMaker) -> void:
	var folds := FastNoiseLite.new()
	folds.seed = model.random.randi()
	folds.frequency = 0.55
	var rows: Array[PackedVector3Array] = []
	for i in 23:
		var z := i / 11.0 - 1.0
		var row := PackedVector3Array()
		for j in 31:
			var x := j / 15.0 - 1.0
			var wobble := folds.get_noise_2d(x * 2.3 + 9.0, z * 2.3)
			var out := Vector2(x, z).length()
			var heap := 0.34 * exp(-2.6 * (x * x * 0.7 + z * z * 1.4)) + 0.13 * exp(-9.0 * Vector2(x - 0.55, z + 0.3).length_squared())
			var ridge := absf(sin((x * 1.1 + z * 0.55 + wobble * 0.9) * 5.2)) * 0.11 + absf(sin((x * 0.4 - z * 1.2 + wobble) * 4.3)) * 0.08
			var up := (heap + ridge * smoothstep(1.35, 0.35, out)) * smoothstep(1.2, 0.75, maxf(absf(x), absf(z)))
			row.append(Vector3(x * (1.35 + 0.2 * wobble), up + 0.012, z * (0.95 + 0.25 * folds.get_noise_2d(x * 3.0, z + 30.0))))
		rows.append(row)
	model.use(Surface.SAIL, CANVAS.darkened(0.06)).slab(rows, 0.02)
	model.use(Surface.WOOD, BLEACHED.darkened(0.2)).tube(PackedVector3Array([Vector3(-1.75, 0.09, -0.72), Vector3(-0.4, 0.25, -0.5), Vector3(0.95, 0.42, -0.3)]), PackedFloat32Array([0.085, 0.08, 0.07]), 11)
	for i in 5: # where it snapped
		var out := Vector3(0.0, sin(i * 2.5), cos(i * 2.5)) * 0.04
		model.spar(Vector3(0.93, 0.42, -0.3) + out, Vector3(1.12 + 0.05 * (i % 3), 0.45, -0.27) + out * 1.2, 0.026, 0.003, 5)
	model.use(Surface.ROPE, Buildings.ROPE)
	for i in 4:
		var foot := Vector3(-1.4 + i * 0.6, 0.0, -0.66 + i * 0.1)
		var high := lerpf(0.13, 0.39, i / 3.4)
		model.tube(PackedVector3Array([foot + Vector3(0.0, high * 0.6, 0.1), foot + Vector3(0.0, high + 0.1, 0.04), foot + Vector3(0.02, high * 0.7, -0.1)]), PackedFloat32Array([0.013, 0.013, 0.013]), 5)
	model.tube(PackedVector3Array([Vector3(-1.62, 0.12, -0.7), Vector3(-1.9, 0.03, -0.35), Vector3(-1.72, 0.025, 0.2), Vector3(-1.4, 0.025, 0.42), Vector3(-1.62, 0.025, 0.75)]), PackedFloat32Array([0.014, 0.014, 0.014, 0.014, 0.014]), 5)


## What a trader has for ships, all in a space of 2 by 2.2 metres.
static func display(model: MeshMaker) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis.IDENTITY, Vector3(-0.42, 0.0, 0.62))
	rack(model, 3)
	model.place = before * Transform3D(Basis.IDENTITY, Vector3(-0.42, 0.02, 0.62))
	shot(model, 3)
	for i in 3:
		model.place = before * Transform3D(Basis(Vector3.UP, 0.05 * (i - 1)), Vector3([-0.4, -0.38, -0.42][i], [0.0, 0.0, 0.265][i], [-0.32, -0.66, -0.49][i]))
		bolt(model)
	model.place = before * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.6, 0.0, -0.05))
	planks(model, 4)
	model.place = before


static func _weed(model: MeshMaker, where: Vector3) -> void:
	model.use(Surface.CLOTH, Color("4a5230"))
	for i in 7:
		var way := Vector2.from_angle(i * 2.4) * model.random.randf_range(0.18, 0.36)
		model.tube(PackedVector3Array([where + Vector3(0.0, 0.03, 0.0), where + Vector3(way.x * 0.5, 0.07, way.y * 0.5), where + Vector3(way.x, -0.06, way.y)]), PackedFloat32Array([0.02, 0.016, 0.004]), 5)
