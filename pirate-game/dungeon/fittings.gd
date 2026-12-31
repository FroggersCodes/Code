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
