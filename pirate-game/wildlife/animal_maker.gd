@tool
class_name AnimalMaker
## Draws the animals. They all face -Z.


## A body made of ovals, from the nose to the tail. Each one is how far back it goes (z), how
## high its middle is, half its width and half its height.
static func body(model: MeshMaker, ovals: Array[Vector4], sides := 16) -> void:
	var rows: Array[PackedVector3Array] = []
	for oval in ovals:
		var row := PackedVector3Array()
		for i in sides + 1:
			var turn := TAU * (i % sides) / sides # from underneath, up the left side
			row.append(Vector3(-sin(turn) * oval.z, oval.y - cos(turn) * oval.w, oval.x))
		rows.append(row)
	model.shell(rows)


## A fin or a wing. Each step from its root to its tip is where the front edge is, where the
## back edge is, and it gets thinner towards both edges.
static func fin(model: MeshMaker, fronts: PackedVector3Array, backs: PackedVector3Array, thick: float) -> void:
	var lift := (fronts[1] - fronts[0]).cross(backs[0] - fronts[0]).normalized() * thick * 0.5
	for side: float in [1.0, -1.0]:
		var rows: Array[PackedVector3Array] = []
		for i in fronts.size():
			var row := PackedVector3Array()
			var fat := 1.0 - 0.75 * i / (fronts.size() - 1.0)
			for step: Vector2 in [Vector2(0.0, 0.0), Vector2(0.12, 0.8), Vector2(0.35, 1.0), Vector2(0.7, 0.55), Vector2(1.0, 0.0)]:
				row.append(fronts[i].lerp(backs[i], step.x) + lift * step.y * fat * side)
			if side < 0.0:
				row.reverse()
			rows.append(row)
		model.sheet(rows)


# --- On land --------------------------------------------------------------------------

static func crab(model: MeshMaker) -> void:
	const RED := Color("b9492a")
	const PALE := Color("d9a883")
	model.grain = 0.35
	model.paint_by = func(point: Vector3) -> Color: # pale underneath, with spots on top
		var spots := 0.8 + 0.2 * smoothstep(-0.35, 0.25, sin(point.x * 71.0) * sin(point.z * 83.0 + point.x * 20.0))
		return Color(PALE.r / RED.r, PALE.g / RED.g, PALE.b / RED.b).lerp(Color(spots, spots, spots), smoothstep(0.1, 0.13, point.y))
	model.use(Surface.LEATHER, RED)
	body(model, [Vector4(-0.13, 0.115, 0.06, 0.008), Vector4(-0.122, 0.118, 0.115, 0.026), Vector4(-0.095, 0.123, 0.155, 0.045), Vector4(-0.045, 0.128, 0.188, 0.06), Vector4(0.0, 0.13, 0.182, 0.064), Vector4(0.055, 0.126, 0.145, 0.054), Vector4(0.098, 0.12, 0.1, 0.036), Vector4(0.118, 0.115, 0.05, 0.01)], 18)
	model.paint_by = Callable()
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var z := -0.045 + i * 0.045
			var out := Vector3(side, 0.0, (i - 1.2) * 0.42).normalized()
			var root := Vector3(0.13 * side, 0.115, z)
			var path := PackedVector3Array([root, root + out * 0.07 + Vector3.UP * 0.055, root + out * 0.13 + Vector3.UP * 0.06, root + out * 0.185 + Vector3.UP * 0.005, Vector3(root.x + out.x * 0.235, 0.0, z + out.z * 0.235)])
			model.use(Surface.LEATHER, RED.darkened(0.08)).tube(path, PackedFloat32Array([0.014, 0.017, 0.014, 0.011, 0.002]), 6)
		var elbow := Vector3(0.225 * side, 0.15, -0.14)
		var wrist := Vector3(0.185 * side, 0.145, -0.225)
		model.tube(PackedVector3Array([Vector3(0.13 * side, 0.125, -0.07), elbow, wrist]), PackedFloat32Array([0.018, 0.026, 0.02]), 8)
		model.use(Surface.LEATHER, RED.lightened(0.06)) # the claw, and its thumb
		model.tube(PackedVector3Array([wrist, wrist + Vector3(-0.005 * side, 0.005, -0.045), wrist + Vector3(0.004 * side, 0.005, -0.095), wrist + Vector3(-0.022 * side, 0.0, -0.14), wrist + Vector3(-0.045 * side, -0.003, -0.158)]), PackedFloat32Array([0.018, 0.043, 0.036, 0.016, 0.002]), 9)
		model.tube(PackedVector3Array([wrist + Vector3(-0.025 * side, 0.0, -0.06), wrist + Vector3(-0.052 * side, -0.004, -0.098), wrist + Vector3(-0.05 * side, -0.004, -0.14)]), PackedFloat32Array([0.018, 0.014, 0.002]), 7)
		model.use(Surface.LEATHER, RED).spar(Vector3(0.045 * side, 0.155, -0.105), Vector3(0.055 * side, 0.215, -0.13), 0.009, 0.008, 6)
		model.use(Surface.GEM, Color("14110f")).ball(Vector3(0.056 * side, 0.225, -0.133), Vector3(0.028, 0.036, 0.028), 8)
	model.grain = 1.0


## White, so that each one can be tinted.
static func hen(model: MeshMaker) -> void:
	const FEATHERS := Color("efe9dc")
	const RED := Color("b8322a")
	const LEGS := Color("d6a24a")
	model.along = Vector3.UP # feathers lie along the rows, towards the tail
	model.use(Surface.FEATHERS, FEATHERS)
	body(model, [Vector4(-0.2, 0.345, 0.03, 0.035), Vector4(-0.175, 0.34, 0.075, 0.08), Vector4(-0.11, 0.315, 0.112, 0.118), Vector4(-0.02, 0.3, 0.125, 0.125), Vector4(0.07, 0.305, 0.115, 0.115), Vector4(0.15, 0.335, 0.08, 0.085), Vector4(0.215, 0.375, 0.04, 0.045), Vector4(0.25, 0.4, 0.012, 0.012)], 14)
	body(model, [Vector4(-0.29, 0.585, 0.012, 0.012), Vector4(-0.275, 0.585, 0.034, 0.034), Vector4(-0.24, 0.585, 0.048, 0.05), Vector4(-0.2, 0.575, 0.047, 0.055), Vector4(-0.165, 0.55, 0.04, 0.05), Vector4(-0.15, 0.545, 0.01, 0.01)], 12)
	model.tube(PackedVector3Array([Vector3(0.0, 0.575, -0.212), Vector3(0.0, 0.5, -0.195), Vector3(0.0, 0.42, -0.165), Vector3(0.0, 0.33, -0.11)]), PackedFloat32Array([0.042, 0.05, 0.075, 0.1]), 12, false)
	model.along = Vector3.ZERO
	for i in 7: # the tail stands up in a fan
		var spread := (i - 3) / 3.0
		var tip := Vector3(spread * 0.1, 0.56 - 0.07 * absf(spread), 0.35 + 0.03 * absf(spread))
		var root := Vector3(spread * 0.03, 0.36, 0.17)
		var wide := Vector3(0.028, 0.0, 0.0).rotated(Vector3.BACK, spread * -0.5)
		var rows: Array[PackedVector3Array] = []
		for step: Vector2 in [Vector2(0.0, 0.5), Vector2(0.4, 1.0), Vector2(0.8, 1.05), Vector2(1.0, 0.3)]:
			var middle := root.lerp(tip, step.x) + Vector3(0.0, 0.0, 0.05 * sin(step.x * PI))
			rows.append(PackedVector3Array([middle - wide * step.y, middle + Vector3(0.0, 0.0, 0.008), middle + wide * step.y]))
		model.use(Surface.FEATHERS, FEATHERS.darkened(0.12 + 0.05 * (i % 2))).slab(rows, 0.006)
	for side: float in [-1.0, 1.0]:
		var fronts := PackedVector3Array() # folded wings
		var backs := PackedVector3Array()
		for step: Vector3 in [Vector3(-0.13, 0.36, 0.1), Vector3(-0.05, 0.385, 0.2), Vector3(0.05, 0.37, 0.19), Vector3(0.14, 0.36, 0.11), Vector3(0.2, 0.35, 0.03)]:
			var bulge := 0.12 + 0.02 * cos((step.x + 0.02) * 8.0)
			fronts.append(Vector3(side * bulge, step.y, step.x))
			backs.append(Vector3(side * (bulge + 0.006), step.y - step.z, step.x + 0.02))
		model.use(Surface.FEATHERS, FEATHERS.darkened(0.07))
		fin(model, fronts, backs, 0.035)
		model.use(Surface.LEATHER, LEGS)
		var foot := Vector3(0.055 * side, 0.012, -0.015)
		model.tube(PackedVector3Array([Vector3(0.05 * side, 0.21, 0.01), Vector3(0.053 * side, 0.12, 0.02), foot]), PackedFloat32Array([0.026, 0.0095, 0.0085]), 7)
		for toe: Vector2 in [Vector2(0.0, -0.085), Vector2(-0.045, -0.07), Vector2(0.045, -0.07), Vector2(0.0, 0.045)]:
			model.spar(foot, Vector3(foot.x + toe.x, 0.005, foot.z + toe.y), 0.0085, 0.004, 5)
		model.use(Surface.GEM, Color("17120e")).ball(Vector3(0.043 * side, 0.595, -0.245), Vector3(0.012, 0.018, 0.018), 7)
		model.use(Surface.LEATHER, RED).ball(Vector3(0.014 * side, 0.525, -0.268), Vector3(0.02, 0.055, 0.024), 8)
	var comb: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i in 9:
		var z := -0.3 + i * 0.0165
		comb[0].append(Vector3(0.0, 0.645 + (0.034 if i % 2 else 0.006) * (0.6 + 0.4 * sin(PI * i / 8.0)), z))
		comb[1].append(Vector3(0.0, 0.6 + 0.022 * sin(PI * i / 8.0), z))
	model.use(Surface.LEATHER, RED).slab(comb, 0.013)
	model.use(Surface.LEATHER, LEGS.darkened(0.1)).tube(PackedVector3Array([Vector3(0.0, 0.583, -0.275), Vector3(0.0, 0.58, -0.31), Vector3(0.0, 0.568, -0.338)]), PackedFloat32Array([0.022, 0.014, 0.001]), 7)


# --- At sea ---------------------------------------------------------------------------

## Colours an animal dark on top and pale underneath. `line` is how high the change is.
static func _two_tone(back: Color, belly: Color, line: Callable, soft: float) -> Callable:
	return func(point: Vector3) -> Color:
		var middle: float = line.call(point.z)
		return belly.lerp(back, smoothstep(middle - soft, middle + soft, point.y))


static func dolphin(model: MeshMaker) -> void:
	const BACK := Color("4c6272")
	model.grain = 3.0
	model.use(Surface.LEATHER, Color.WHITE)
	model.paint_by = _two_tone(BACK, Color("cfd8d8"), func(z: float) -> float: return -0.07 + 0.06 * sin(z * 2.6 + 0.4), 0.07)
	body(model, [Vector4(-1.3, -0.085, 0.012, 0.01), Vector4(-1.27, -0.083, 0.04, 0.026), Vector4(-1.15, -0.075, 0.054, 0.04), Vector4(-1.02, -0.06, 0.068, 0.056), Vector4(-0.97, -0.035, 0.095, 0.09), Vector4(-0.9, -0.012, 0.132, 0.14), Vector4(-0.78, 0.0, 0.175, 0.19), Vector4(-0.55, 0.0, 0.217, 0.235), Vector4(-0.25, 0.0, 0.245, 0.265),
			Vector4(0.05, 0.0, 0.235, 0.257), Vector4(0.35, 0.01, 0.188, 0.212), Vector4(0.65, 0.02, 0.127, 0.155), Vector4(0.95, 0.028, 0.068, 0.097), Vector4(1.2, 0.03, 0.033, 0.058), Vector4(1.38, 0.03, 0.012, 0.025)], 18)
	model.paint_by = Callable()
	model.use(Surface.LEATHER, BACK.darkened(0.12))
	fin(model, PackedVector3Array([Vector3(0.0, 0.21, -0.16), Vector3(0.0, 0.34, -0.03), Vector3(0.0, 0.45, 0.11), Vector3(0.0, 0.53, 0.27)]), PackedVector3Array([Vector3(0.0, 0.19, 0.31), Vector3(0.0, 0.3, 0.24), Vector3(0.0, 0.4, 0.25), Vector3(0.0, 0.52, 0.33)]), 0.07)
	for side: float in [-1.0, 1.0]:
		fin(model, PackedVector3Array([Vector3(0.17 * side, -0.12, -0.52), Vector3(0.32 * side, -0.2, -0.42), Vector3(0.46 * side, -0.27, -0.25), Vector3(0.53 * side, -0.31, -0.08)]), PackedVector3Array([Vector3(0.17 * side, -0.14, -0.24), Vector3(0.3 * side, -0.21, -0.17), Vector3(0.42 * side, -0.27, -0.08), Vector3(0.52 * side, -0.31, -0.03)]), 0.05)
		fin(model, PackedVector3Array([Vector3(0.0, 0.035, 1.18), Vector3(0.16 * side, 0.035, 1.24), Vector3(0.31 * side, 0.035, 1.37), Vector3(0.41 * side, 0.035, 1.55)]), PackedVector3Array([Vector3(0.0, 0.035, 1.42), Vector3(0.14 * side, 0.035, 1.47), Vector3(0.27 * side, 0.035, 1.53), Vector3(0.4 * side, 0.035, 1.6)]), 0.045)
		model.use(Surface.GEM, Color("0d1013")).ball(Vector3(0.148 * side, 0.01, -0.86), Vector3(0.025, 0.036, 0.042), 8)
		model.use(Surface.LEATHER, BACK.darkened(0.12))
	model.grain = 1.0


## A humpback, 17 metres long. Its tail is separate, so it can move.
static func whale(model: MeshMaker) -> void:
	const BACK := Color("37424c")
	model.use(Surface.LEATHER, Color.WHITE)
	model.grain = 6.0
	var tone := _two_tone(BACK, Color("a9b0ae"), func(z: float) -> float: return -0.75 - 0.16 * (z + 3.0), 0.35)
	model.paint_by = func(point: Vector3) -> Color: # with long grooves under the chin
		var color: Color = tone.call(point)
		var groove := smoothstep(0.55, 0.95, sin(atan2(point.x, -point.y - 0.1) * 26.0)) * smoothstep(-0.35, -0.9, point.y) * smoothstep(1.5, -0.5, point.z)
		return color.darkened(0.45 * groove)
	body(model, [Vector4(-6.7, -0.55, 0.15, 0.08), Vector4(-6.55, -0.52, 0.62, 0.34), Vector4(-6.0, -0.4, 1.15, 0.72), Vector4(-5.2, -0.24, 1.55, 1.13), Vector4(-4.2, -0.08, 1.88, 1.52), Vector4(-3.0, 0.0, 2.1, 1.76), Vector4(-1.6, 0.0, 2.2, 1.85), Vector4(-0.2, 0.0, 2.1, 1.78), Vector4(1.2, 0.02, 1.86, 1.6), Vector4(2.6, 0.06, 1.55, 1.38),
			Vector4(4.0, 0.1, 1.2, 1.13), Vector4(5.4, 0.14, 0.87, 0.88), Vector4(6.8, 0.17, 0.6, 0.66), Vector4(8.2, 0.19, 0.4, 0.48), Vector4(9.5, 0.2, 0.24, 0.33), Vector4(10.5, 0.2, 0.1, 0.18)], 30)
	model.paint_by = Callable()
	model.use(Surface.LEATHER, BACK.darkened(0.1))
	fin(model, PackedVector3Array([Vector3(0.0, 1.35, 2.3), Vector3(0.0, 1.75, 2.9), Vector3(0.0, 2.0, 3.6)]), PackedVector3Array([Vector3(0.0, 1.1, 4.5), Vector3(0.0, 1.5, 4.1), Vector3(0.0, 1.95, 3.9)]), 0.5)
	for side: float in [-1.0, 1.0]:
		model.use(Surface.LEATHER, Color("8d9698"))
		fin(model, PackedVector3Array([Vector3(1.7 * side, -0.9, -3.5), Vector3(2.7 * side, -1.4, -3.1), Vector3(3.6 * side, -1.8, -2.4), Vector3(4.4 * side, -2.1, -1.4), Vector3(4.8 * side, -2.25, -0.5)]), PackedVector3Array([Vector3(1.7 * side, -1.0, -2.3), Vector3(2.5 * side, -1.4, -1.9), Vector3(3.3 * side, -1.8, -1.3), Vector3(4.0 * side, -2.1, -0.7), Vector3(4.7 * side, -2.25, -0.3)]), 0.36)
		model.use(Surface.GEM, Color("0d1013")).ball(Vector3(1.6 * side, -0.42, -4.75), Vector3(0.12, 0.2, 0.26), 9)
		model.use(Surface.LEATHER, BACK.lightened(0.06))
		for i in 7: # knobs on its nose, and barnacles
			model.ball(Vector3((0.25 + 0.17 * i) * side, 0.02 + 0.1 * i - 0.25, -6.1 + 0.27 * i + 0.1 * sin(i * 3.0)), Vector3.ONE * 0.2, 8)
			model.use(Surface.BONE, Color("b9b5a6")).ball(Vector3((1.1 + 0.05 * i) * side, -1.18 + 0.05 * sin(i * 5.0), -5.1 + 0.16 * i), Vector3.ONE * (0.09 + 0.03 * sin(i * 2.0)), 6)
			model.use(Surface.LEATHER, BACK.lightened(0.06))
	model.grain = 1.0


static func flukes(model: MeshMaker) -> void:
	const TOP := Color("323c45")
	model.use(Surface.LEATHER, TOP)
	model.grain = 6.0
	for side: float in [-1.0, 1.0]:
		fin(model, PackedVector3Array([Vector3(0.0, 0.0, -0.3), Vector3(0.75 * side, 0.02, 0.02), Vector3(1.5 * side, 0.05, 0.5), Vector3(2.3 * side, 0.1, 1.2), Vector3(3.0 * side, 0.15, 2.15)]),
				PackedVector3Array([Vector3(0.0, 0.0, 1.35), Vector3(0.7 * side, 0.02, 1.75), Vector3(1.35 * side, 0.05, 1.95), Vector3(2.1 * side, 0.1, 2.05), Vector3(2.95 * side, 0.15, 2.3)]), 0.3)
	model.grain = 1.0


# --- In the air -----------------------------------------------------------------------

## White, so that each one can be tinted. Gulls stay white, with grey wings.
static func bird(model: MeshMaker, is_gull: bool) -> void:
	var paint := Color("f1f1ec") if is_gull else Color.WHITE
	var wing := Color("a9b1b6") if is_gull else Color(0.85, 0.88, 0.95)
	var tip := Color("2b2e31") if is_gull else Color(0.35, 0.42, 0.62)
	model.use(Surface.PLAIN, paint)
	body(model, [Vector4(-0.45, 0.02, 0.012, 0.012), Vector4(-0.43, 0.022, 0.042, 0.042), Vector4(-0.37, 0.026, 0.063, 0.064), Vector4(-0.3, 0.022, 0.064, 0.067), Vector4(-0.21, 0.012, 0.074, 0.076), Vector4(-0.08, 0.0, 0.1, 0.104), Vector4(0.08, -0.002, 0.1, 0.1), Vector4(0.24, 0.006, 0.068, 0.066), Vector4(0.38, 0.014, 0.036, 0.03), Vector4(0.46, 0.017, 0.012, 0.01)], 10)
	model.use(Surface.PLAIN, Color("e0a23c") if is_gull else Color("2b2b2b"))
	model.tube(PackedVector3Array([Vector3(0.0, 0.022, -0.43), Vector3(0.0, 0.018, -0.52), Vector3(0.0, -0.004, -0.57)]), PackedFloat32Array([0.026, 0.017, 0.002]), 6)
	model.use(Surface.PLAIN, paint.darkened(0.05))
	var tail: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i in 5:
		var spread := (i - 2) / 2.0
		tail[0].append(Vector3(spread * 0.04, 0.022, 0.34))
		tail[1].append(Vector3(spread * 0.16, 0.02, (0.72 if is_gull else 0.95) - 0.05 * absf(spread) * (1.0 if is_gull else 5.0)))
	model.sheet(tail)
	for side: float in [-1.0, 1.0]:
		model.paint_by = func(point: Vector3) -> Color:
			return wing.lerp(tip, smoothstep(0.86, 0.98, absf(point.x) - 0.2 * minf(point.z, 0.0)))
		model.use(Surface.PLAIN, Color.WHITE)
		fin(model, PackedVector3Array([Vector3(0.05 * side, 0.045, -0.2), Vector3(0.25 * side, 0.05, -0.26), Vector3(0.45 * side, 0.05, -0.3), Vector3(0.65 * side, 0.05, -0.29), Vector3(0.88 * side, 0.05, -0.18), Vector3(1.1 * side, 0.05, -0.03), Vector3(1.3 * side, 0.05, 0.14)]),
				PackedVector3Array([Vector3(0.05 * side, 0.04, 0.17), Vector3(0.25 * side, 0.045, 0.16), Vector3(0.45 * side, 0.045, 0.12), Vector3(0.65 * side, 0.045, 0.08), Vector3(0.86 * side, 0.045, 0.08), Vector3(1.07 * side, 0.045, 0.12), Vector3(1.29 * side, 0.045, 0.17)]), 0.045)
		model.paint_by = Callable()
