@tool
class_name MineProps
## What you find in the old mine: stores, ore carts, tools, and the ships that the rock has
## swallowed. Everything stands with its back to the wall and its front facing +Z.

const OLD_WOOD := Color("6e5a45")
const ORE := Color("574c46")


static func stores(model: MeshMaker) -> void:
	var random := model.random
	Buildings.crate(model, Vector3(-0.75, 0.46, 0.65), 0.92, random.randf_range(-0.2, 0.2))
	Buildings.crate(model, Vector3(0.3, 0.4, 0.55), 0.8, random.randf_range(-0.3, 0.3))
	if random.randf() < 0.7:
		Buildings.crate(model, Vector3(-0.5, 1.26, 0.6), 0.68, random.randf_range(-0.5, 0.5))
	Buildings.barrel(model, Vector3(1.15, 0.0, 0.6), 1.05, OLD_WOOD)
	if random.randf() < 0.6:
		Buildings.barrel(model, Vector3(1.75, 0.0, 0.95), 0.95, OLD_WOOD)
	Buildings.coil(model, Vector3(-0.3, 0.0, 1.45))
	if random.randf() < 0.5:
		Buildings.sack(model, Vector3(-1.6, 0.0, 0.8), 1.1, Color("8d7a58"))


## An ore cart on the end of its rails.
static func cart(model: MeshMaker) -> void:
	var random := model.random
	model.use(Surface.WOOD, OLD_WOOD.darkened(0.2))
	for i in 6:
		model.box(Vector3(-1.9 + i * 0.72, 0.03, 0.85), Vector3(0.2, 0.1, 1.25), 0.015)
	model.use(Surface.IRON, Fittings.RUST)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(-0.1, 0.12, 0.85 + side * 0.36), Vector3(4.1, 0.09, 0.06), 0.01)
		for x: float in [-0.5, 0.42]:
			model.spar(Vector3(x, 0.32, 0.85 + side * 0.3), Vector3(x, 0.32, 0.85 + side * 0.4), 0.18, 0.18, 12)
			model.spar(Vector3(x, 0.32, 0.85 + side * 0.4), Vector3(x, 0.32, 0.85 + side * 0.44), 0.05, 0.05, 8)
	model.use(Surface.IRON, Fittings.IRON).box(Vector3(-0.04, 0.42, 0.85), Vector3(1.5, 0.1, 0.62), 0.015)
	var wide := func(y: float) -> Vector2: return Vector2(0.74 + (y - 0.46) * 0.24, 0.42 + (y - 0.46) * 0.2)
	for i in 4: # boards that lean outwards
		var y := 0.55 + i * 0.185
		var half: Vector2 = wide.call(y)
		model.use(Surface.WOOD, OLD_WOOD.lightened(random.randf() * 0.08))
		for side: float in [-1.0, 1.0]:
			model.box(Vector3(-0.04, y, 0.85 + side * half.y), Vector3(half.x * 2.0, 0.178, 0.05), 0.01)
			model.box(Vector3(-0.04 + side * half.x, y, 0.85), Vector3(0.05, 0.178, half.y * 2.0), 0.01)
	model.use(Surface.IRON, Fittings.RUST)
	for x: float in [-0.78, 0.7]:
		for side: float in [-1.0, 1.0]:
			model.spar(Vector3(x * 0.9 - 0.004, 0.42, 0.85 + side * 0.44), Vector3(x * 1.08, 1.22, 0.85 + side * 0.6), 0.035, 0.035, 4)
	var full := random.randf_range(0.55, 1.0)
	for i in 22:
		var out := Vector2.from_angle(i * 2.4) * sqrt(i / 22.0)
		var spot := Vector3(out.x * 0.68 - 0.04, 0.7 + 0.42 * full + 0.16 * (1.0 - out.length()), 0.85 + out.y * 0.4)
		if i % 6 == 3:
			Riches.gem(model, spot + Vector3.UP * 0.09, 0.1, Color("e08a2a") if i % 4 else Color("d1243c"))
		else:
			model.use(Surface.ROCK, ORE.lightened(random.randf() * 0.1)).ball(spot, Vector3.ONE * random.randf_range(0.22, 0.34), 7, 0.25)


## The side of a ship that the rock has closed around: ribs, with some of the planks still on.
static func ribs(model: MeshMaker) -> void:
	var random := model.random
	var wood := OLD_WOOD.darkened(0.1)
	var curve := func(x: float, up: float) -> Vector3: # it bulges into the room and leans back in at the top
		return Vector3(x, up * 3.9 - 0.3, 0.35 + 1.25 * sin(up * 2.3 + 0.25) * (1.0 - x * x * 0.018))
	for i in 7:
		var x := (i - 3) * 0.95
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		var tall := random.randf_range(0.72, 1.05)
		for j in 9:
			path.append(curve.call(x, tall * j / 8.0))
			radii.append(lerpf(0.17, 0.12, j / 8.0))
		model.use(Surface.WOOD, wood.darkened(random.randf() * 0.15)).tube(path, radii, 6)
	for i in 9:
		var up := 0.1 + i * 0.075
		var from := random.randf_range(-3.3, -1.6)
		var to := random.randf_range(0.4, 3.4)
		if i in [3, 6]: # a hole
			continue
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		for j in 7:
			var x := lerpf(from, to, j / 6.0)
			left.append(curve.call(x, up + 0.033) + Vector3(0.0, 0.0, -0.17))
			right.append(curve.call(x, up - 0.033) + Vector3(0.0, 0.0, -0.17))
		model.use(Surface.WOOD, wood.lerp(Color("5e6a5c"), random.randf() * 0.25)).slab([left, right], 0.06)
	model.use(Surface.IRON, Fittings.RUST)
	for side: float in [-1.0, 1.0]:
		Fittings.chain(model, curve.call(side * 1.9, 0.8) + Vector3(0.0, 0.0, 0.12), curve.call(side * 1.9, 0.8) + Vector3(0.1, -1.5 - random.randf() * 0.6, 0.35), 0.13, 0.0, Fittings.RUST)


## Rock that came down from the roof.
static func rubble(model: MeshMaker) -> void:
	var random := model.random
	for i in 17:
		var out := Vector2.from_angle(random.randf() * PI) * sqrt(i / 17.0) * Vector2(2.2, 1.9)
		var size := lerpf(1.9, 0.35, out.length() / 2.2) * random.randf_range(0.7, 1.15)
		model.use(Surface.ROCK, Color("6a5a4e").darkened(random.randf() * 0.2))
		model.ball(Vector3(out.x, size * 0.26, out.y), Vector3(size, size * 0.85, size * 0.9), 11 if size > 0.7 else 7, 0.22)


## Picks and shovels leaning on the wall, and somebody's lunch.
static func tools(model: MeshMaker) -> void:
	var random := model.random
	for i in 3:
		var x := -0.8 + i * 0.5 + random.randf_range(-0.1, 0.1)
		var top := Vector3(x + random.randf_range(-0.2, 0.2), 1.45, 0.12)
		var foot := Vector3(x, 0.0, 0.55)
		model.use(Surface.WOOD, Color("8a6b48")).spar(foot, top, 0.024, 0.02, 7)
		model.use(Surface.IRON, Fittings.RUST.lightened(0.1))
		if i == 1: # a shovel
			var blade := model.place
			model.place = blade * Transform3D(Basis(Vector3.RIGHT, -0.29), foot.lerp(top, 0.98))
			model.box(Vector3(0.0, 0.13, 0.0), Vector3(0.24, 0.32, 0.02), 0.008)
			model.place = blade
		else:
			var head := foot.lerp(top, 0.95)
			model.tube(PackedVector3Array([head + Vector3(-0.36, -0.1, 0.0), head + Vector3(-0.16, 0.0, 0.0), head + Vector3(0.0, 0.03, 0.0), head + Vector3(0.16, 0.0, 0.0), head + Vector3(0.36, -0.1, 0.0)]),
					PackedFloat32Array([0.006, 0.026, 0.036, 0.026, 0.006]), 6)
	Buildings.barrel(model, Vector3(1.0, 0.0, 0.55), 0.8, OLD_WOOD)
	model.use(Surface.CLOTH, Color("7c3b2e")).ball(Vector3(1.0, 0.76, 0.55), Vector3(0.3, 0.12, 0.26), 9, 0.15)
	Buildings.crate(model, Vector3(0.95, 0.25, 1.25), 0.5, 0.4)


## A broken mast jammed against the wall, with what's left of its sail.
static func mast(model: MeshMaker) -> void:
	var random := model.random
	var side := -1.0 if random.randf() < 0.5 else 1.0
	var foot := Vector3(side * -1.9, -0.2, 1.5)
	var top := Vector3(side * 1.6, 3.7, 0.2)
	model.use(Surface.WOOD, OLD_WOOD).spar(foot, top, 0.21, 0.16, 12)
	for i in 5: # splinters where it snapped
		var out := Vector3(cos(i * 1.3) * 0.1, sin(i * 1.3) * 0.1, 0.0)
		model.spar(top + out * 0.6, top + (top - foot).normalized() * random.randf_range(0.25, 0.6) + out, 0.06, 0.005, 5)
	model.use(Surface.ROPE, Buildings.ROPE.darkened(0.3))
	for share: float in [0.45, 0.5, 0.78]:
		var spot := foot.lerp(top, share)
		var way := (top - foot).normalized() * 0.05
		model.spar(spot - way, spot + way, 0.21, 0.21, 10)
	var a := foot.lerp(top, 0.42)
	var b := foot.lerp(top, 0.9)
	Buildings.cloth(model, a, b - a, Vector3(side * 0.1, -1.55, 0.35), Color("8f8570"), 0.05, Surface.SAIL)
	Buildings.coil(model, Vector3(side * 0.9, 0.0, 1.3))


## A gun from one of the ships.
static func gun(model: MeshMaker) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, model.random.randf_range(-0.5, 0.5)), Vector3(-0.3, 0.0, 0.95))
	Buildings.cannon(model, OLD_WOOD)
	model.place = before * Transform3D(Basis.IDENTITY, Vector3(1.1, 0.0, 0.7))
	Stores.shot(model, 3)
	model.place = before


## A pillar of rock with timbers lashed round it.
static func props(model: MeshMaker) -> void:
	var random := model.random
	for side: float in [-1.0, 1.0]:
		model.use(Surface.WOOD, OLD_WOOD.lightened(random.randf() * 0.1))
		model.box(Vector3(side * 1.15, 1.75, 0.5), Vector3(0.34, 3.7, 0.34), 0.03)
		model.use(Surface.IRON, Fittings.RUST).box(Vector3(side * 1.15, 3.3, 0.5), Vector3(0.4, 0.1, 0.4), 0.01)
	model.use(Surface.WOOD, OLD_WOOD).box(Vector3(0.0, 3.7, 0.5), Vector3(3.1, 0.36, 0.38), 0.035)
	for i in 6:
		model.use(Surface.WOOD, OLD_WOOD.darkened(random.randf() * 0.25))
		model.box(Vector3(random.randf_range(-0.1, 0.1), 0.45 + i * 0.55, 0.26), Vector3(2.7, random.randf_range(0.24, 0.4), 0.07), 0.012)
