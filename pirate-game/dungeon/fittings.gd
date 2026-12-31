@tool
class_name Fittings
## Things the dead have put in the mountain: chains, anchors, mine carts, anvils and so on.
## Everything stands at the model's `place`, with its front facing +Z.

const IRON := Color("3a3b40")
const RUST := Color("6b4a38")
const BLACK_WOOD := Color("3b3431")
const BASALT := Color("4a4644")
const EMBER := Color("ff7a26")


## Links hanging or stretched between two points. `sag` is how far it dips in the middle.
static func chain(model: MeshMaker, from: Vector3, to: Vector3, size := 0.2, sag := 0.0, color := IRON) -> void:
	var links := maxi(int((from.distance_to(to) + sag) / (size * 0.74)), 1)
	model.use(Surface.IRON, color)
	var before := model.place
	for i in links:
		var a := from.lerp(to, float(i) / links) - Vector3.UP * sag * sin(PI * i / links)
		var b := from.lerp(to, float(i + 1) / links) - Vector3.UP * sag * sin(PI * (i + 1) / links)
		var way := (b - a).normalized()
		var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		model.place = before * Transform3D(Basis(side, way, side.cross(way)) * Basis(Vector3.UP, PI * 0.5 * (i % 2)), (a + b) * 0.5)
		var ring := PackedVector3Array()
		for j in 9:
			var angle := TAU * j / 8.0
			ring.append(Vector3(cos(angle) * size * 0.27, sin(angle) * size * 0.42 + signf(sin(angle)) * size * 0.1, 0.0))
		model.tube(ring, _same(size * 0.085, 9), 5, false)
	model.place = before


## An anchor `size` metres tall that stands on its arms.
static func anchor(model: MeshMaker, size: float, color := IRON) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	model.use(Surface.IRON, color)
	var ring := PackedVector3Array()
	for i in 13:
		ring.append(Vector3(cos(TAU * i / 12.0) * 0.07, 0.94 + sin(TAU * i / 12.0) * 0.07, 0.0))
	model.tube(ring, _same(0.014, 13), 7, false)
	model.spar(Vector3(0.0, 0.88, 0.0), Vector3(0.0, 0.05, 0.0), 0.028, 0.042, 10)
	for side: float in [-1.0, 1.0]:
		var arm := PackedVector3Array()
		for i in 8:
			var angle := i / 7.0 * 1.2
			arm.append(Vector3(side * sin(angle) * 0.4, 0.42 - cos(angle) * 0.4, 0.0))
		model.tube(arm, PackedFloat32Array([0.046, 0.044, 0.041, 0.038, 0.034, 0.03, 0.024, 0.01]), 9)
		var palm := model.place
		model.place = palm * Transform3D(Basis(Vector3.BACK, side * 0.9), arm[5])
		model.box(Vector3(0.0, 0.02, 0.0), Vector3(0.03, 0.17, 0.16), 0.01)
		model.place = palm
	model.use(Surface.WOOD, BLACK_WOOD)
	model.spar(Vector3(0.0, 0.8, -0.3), Vector3(0.0, 0.8, 0.0), 0.026, 0.046, 9)
	model.spar(Vector3(0.0, 0.8, 0.0), Vector3(0.0, 0.8, 0.3), 0.046, 0.026, 9)
	model.use(Surface.IRON, color)
	for z: float in [-0.17, 0.17]:
		model.spar(Vector3(0.0, 0.8, z - 0.012), Vector3(0.0, 0.8, z + 0.012), 0.042, 0.042, 9)
	model.place = before


## A post with a skull on it, and a fire in the skull.
static func skull_post(model: MeshMaker, high := 2.1, eyes := EMBER) -> void:
	var before := model.place
	model.use(Surface.WOOD, BLACK_WOOD).spar(Vector3(0.0, -0.5, 0.0), Vector3(0.05, high, 0.03), 0.075, 0.05, 8)
	model.use(Surface.ROPE, Color("5c5040"))
	for i in 3:
		model.spar(Vector3(0.03, high - 0.32 + i * 0.05, 0.02), Vector3(0.03, high - 0.28 + i * 0.05, 0.02), 0.066, 0.066, 8)
	Bones.long_bone(model, Vector3(-0.26, high - 0.3, 0.07), Vector3(0.28, high - 0.17, 0.09), 0.022, Bones.OLD_BONE)
	model.place = before * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.12), Vector3(0.05, high + 0.13, 0.02))
	Bones.skull(model, 0.3, Bones.OLD_BONE, 0.7)
	Bones.eyes(model, 0.3, eyes)
	model.place = before


static func _same(radius: float, count: int) -> PackedFloat32Array:
	var radii := PackedFloat32Array()
	radii.resize(count)
	radii.fill(radius)
	return radii


## An iron bracket with a torch in it, fixed to a wall behind it. The fire goes 0.2 m up and 0.34 m out.
static func sconce(model: MeshMaker) -> void:
	model.use(Surface.IRON, IRON)
	model.box(Vector3(0.0, -0.1, 0.02), Vector3(0.13, 0.42, 0.04), 0.01)
	model.tube(PackedVector3Array([Vector3(0.0, -0.22, 0.02), Vector3(0.0, -0.26, 0.16), Vector3(0.0, -0.16, 0.28), Vector3(0.0, -0.04, 0.31)]), PackedFloat32Array([0.018, 0.018, 0.018, 0.018]), 6)
	model.lathe(Vector3(0.0, -0.06, 0.31), PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.065, 0.09), Vector2(0.075, 0.09), Vector2(0.04, -0.01)]), 10)
	model.use(Surface.WOOD, BLACK_WOOD).spar(Vector3(0.0, -0.3, 0.27), Vector3(0.0, 0.12, 0.335), 0.025, 0.036, 7)
	model.glow = 0.7
	model.use(Surface.CLOTH, Color("a8481e")).ball(Vector3(0.0, 0.14, 0.338), Vector3(0.12, 0.17, 0.12), 8, 0.12)
	model.glow = 0.0


## A post for a torch, for places where the walls are too rough. The fire goes 2.2 m up.
static func torch_post(model: MeshMaker) -> void:
	model.use(Surface.WOOD, BLACK_WOOD).spar(Vector3(0.03, -0.3, 0.0), Vector3(0.0, 2.0, 0.0), 0.062, 0.045, 8)
	model.use(Surface.IRON, IRON)
	for i in 5:
		var out := Vector3(cos(TAU * i / 5.0), 0.0, sin(TAU * i / 5.0))
		model.tube(PackedVector3Array([Vector3(0.0, 1.8, 0.0) + out * 0.05, Vector3(0.0, 2.0, 0.0) + out * 0.13, Vector3(0.0, 2.24, 0.0) + out * 0.17]), PackedFloat32Array([0.014, 0.014, 0.008]), 5)
	model.lathe(Vector3(0.0, 2.06, 0.0), PackedVector2Array([Vector2(0.14, 0.0), Vector2(0.155, 0.0), Vector2(0.155, 0.03), Vector2(0.14, 0.03)]), 12)
	model.glow = 0.7
	model.use(Surface.CLOTH, Color("a8481e")).ball(Vector3(0.0, 2.08, 0.0), Vector3(0.2, 0.2, 0.2), 8, 0.15)
	model.glow = 0.0


## A post with an arm, for a lantern. The light goes 2.15 m up and 0.5 m out.
static func lantern_post(model: MeshMaker) -> void:
	model.use(Surface.WOOD, MineProps.OLD_WOOD).spar(Vector3(0.0, -0.3, 0.0), Vector3(0.0, 2.75, 0.0), 0.085, 0.07, 8)
	model.box(Vector3(0.0, 2.6, 0.27), Vector3(0.075, 0.09, 0.66), 0.01)
	model.spar(Vector3(0.0, 2.2, 0.02), Vector3(0.0, 2.56, 0.36), 0.03, 0.03, 6)
	var before := model.place
	model.place = before * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.56, 0.5))
	Buildings.lantern(model)
	model.place = before


## A ship's wheel hung flat, with a lantern on every handle. `top` is how high its chains go.
static func chandelier(model: MeshMaker, top := 3.0) -> void:
	const RADIUS := 1.05
	var before := model.place
	model.use(Surface.WOOD, BLACK_WOOD.lightened(0.12))
	var rim := PackedVector3Array()
	for i in 25:
		rim.append(Vector3(cos(TAU * i / 24.0), 0.0, sin(TAU * i / 24.0)) * RADIUS)
	model.tube(rim, _same(0.062, 25), 8, false)
	model.spar(Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.1, 0.0), 0.16, 0.16, 12)
	for i in 8:
		var out := Vector3(cos(TAU * i / 8.0), 0.0, sin(TAU * i / 8.0))
		model.use(Surface.WOOD, BLACK_WOOD.lightened(0.12)).spar(out * 0.12, out * (RADIUS + 0.28), 0.034, 0.028, 7)
		if i % 2 == 0:
			model.place = before * Transform3D(Basis.IDENTITY, out * (RADIUS + 0.14))
			Buildings.lantern(model)
			model.place = before
			chain(model, out * RADIUS, Vector3(0.0, 1.2, 0.0), 0.12)
	chain(model, Vector3(0.0, 1.2, 0.0), Vector3(0.0, top, 0.0), 0.2)
