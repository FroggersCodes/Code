@tool
class_name HeartProps
## What's at the heart of the mountain: columns of basalt, huge old bones, candles and shrines to
## the dead. Everything stands with its back to the wall and its front facing +Z.

const BLACK := Color("3a3536")
const RUNE := Color("ff6a22")


## Six-sided columns, the way lava cracks when it cools.
static func columns(model: MeshMaker) -> void:
	var random := model.random
	for row in 4:
		for i in 6 - row:
			var spot := Vector3((i - (5 - row) * 0.5) * 0.74 + random.randf_range(-0.04, 0.04), 0.0, 0.1 + row * 0.62)
			var high := lerpf(4.4, 0.5, row / 3.0) * random.randf_range(0.6, 1.1) * (1.0 - 0.1 * absf(spot.x))
			model.use(Surface.ROCK, BLACK.lightened(random.randf() * 0.09))
			var top := spot + Vector3(random.randf_range(-0.05, 0.05), high, 0.0)
			model.spar(spot + Vector3.DOWN * 0.4, top, 0.43, 0.41, 6)


## The ribs of something that was here long before the pirates.
static func ribcage(model: MeshMaker) -> void:
	var bone := Bones.OLD_BONE.darkened(0.1)
	for i in 8: # the spine
		var x := (i - 3.5) * 0.56
		var y := 0.28 + 0.24 * cos(x * 0.5)
		model.use(Surface.BONE, bone)
		model.ball(Vector3(x, y, 1.0), Vector3(0.46, 0.42, 0.46), 10, 0.05)
		model.spar(Vector3(x, y, 1.0), Vector3(x - 0.12, y + 0.42, 1.0), 0.1, 0.02, 7)
	for i in 6:
		var x := (i - 2.5) * 0.6
		var size := 1.0 - 0.13 * absf(i - 2.2)
		for side: float in [-1.0, 1.0]:
			if (i * 2 + int(side > 0.0)) in [3, 8]: # snapped off
				continue
			var path := PackedVector3Array()
			var radii := PackedFloat32Array()
			for j in 10:
				var share := j / 9.0
				var angle := share * 2.5
				path.append(Vector3(x + 0.16 * share, 0.3 + sin(angle) * 1.75 * size, 1.0 + side * (1.0 - cos(angle)) * 0.62 * size))
				radii.append(lerpf(0.12, 0.05, share) * size)
			model.use(Surface.BONE, bone.lightened(0.04 * (i % 2))).tube(path, radii, 8)


## Skulls and candles.
static func skulls(model: MeshMaker, has_candles := true) -> void:
	var random := model.random
	var before := model.place
	for i in 12:
		var layer := 0 if i < 7 else 1 if i < 11 else 2
		var in_layer: int = i - [0, 7, 11][layer]
		var ring: float = [0.5, 0.28, 0.0][layer]
		var angle: float = in_layer * TAU / [7, 4, 1][layer] + layer * 0.4
		var spot := Vector3(cos(angle) * ring * 1.35, 0.12 + layer * 0.21, 0.8 + sin(angle) * ring)
		model.place = before * Transform3D(Basis(Vector3.UP, PI - angle + PI * 0.5 + random.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, random.randf_range(-0.2, 0.2)), spot)
		Bones.skull(model, 0.3, Bones.OLD_BONE.darkened(random.randf() * 0.18), 0.4)
	model.place = before
	for i in (9 if has_candles else 0):
		var angle := PI * (i + 0.5) / 9.0
		candle(model, Vector3(cos(angle) * random.randf_range(1.1, 1.5), 0.0, 0.75 + sin(angle) * random.randf_range(0.85, 1.15)), random.randf_range(0.14, 0.4))


static func candle(model: MeshMaker, foot: Vector3, high := 0.3) -> void:
	model.use(Surface.HORN, Color("cdbf9a"))
	model.lathe(foot, PackedVector2Array([Vector2(0.09, 0.0), Vector2(0.075, 0.02), Vector2(0.048, 0.035), Vector2(0.044, high), Vector2(0.0, high - 0.012)]), 8)
	model.glow = 1.0
	model.use(Surface.PLAIN, Color("ffb84a")).ball(foot + Vector3.UP * (high + 0.055), Vector3(0.036, 0.1, 0.036), 6)
	model.glow = 0.0


## An iron cage on a chain, and whoever they forgot to let out. `top` is how high the chain goes.
static func cage(model: MeshMaker, top := 6.0) -> void:
	var middle := Vector3(0.0, 1.5, 1.35)
	model.use(Surface.IRON, Fittings.RUST.darkened(0.15))
	for y: float in [0.0, 0.85, 1.75]:
		var wide: float = {0.0: 0.4, 0.85: 0.48, 1.75: 0.36}[y]
		var ring := PackedVector3Array()
		for i in 17:
			ring.append(middle + Vector3(cos(TAU * i / 16.0) * wide, y, sin(TAU * i / 16.0) * wide))
		model.tube(ring, Fittings._same(0.022, 17), 6, false)
	for i in 8:
		var out := Vector3(cos(TAU * i / 8.0), 0.0, sin(TAU * i / 8.0))
		model.tube(PackedVector3Array([middle + out * 0.4, middle + out * 0.48 + Vector3.UP * 0.85, middle + out * 0.36 + Vector3.UP * 1.75, middle + Vector3.UP * 2.1]), PackedFloat32Array([0.015, 0.015, 0.015, 0.02]), 5)
	model.spar(middle + Vector3.DOWN * 0.03, middle + Vector3.UP * 0.02, 0.4, 0.4, 16)
	Fittings.chain(model, middle + Vector3.UP * 2.08, Vector3(middle.x, top, middle.z), 0.18, 0.0, Fittings.RUST)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, 2.6) * Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, 0.3), middle + Vector3(0.05, 1.05, 0.12))
	Bones.skull(model, 0.25, Bones.OLD_BONE, 0.7)
	model.place = before
	for part: Array in [[Vector3(0.0, 0.92, 0.0), Vector3(-0.05, 0.3, -0.1)], [Vector3(-0.08, 0.32, -0.08), Vector3(-0.2, 0.42, 0.32)], [Vector3(0.05, 0.3, -0.08), Vector3(0.22, 0.45, 0.3)],
			[Vector3(-0.2, 0.42, 0.32), Vector3(-0.22, 0.05, 0.36)], [Vector3(0.22, 0.45, 0.3), Vector3(0.3, 0.06, 0.36)], [Vector3(-0.16, 0.85, 0.02), Vector3(-0.38, 0.62, 0.3)]]:
		Bones.long_bone(model, middle + part[0], middle + part[1], 0.03, Bones.OLD_BONE)
	for i in 5:
		var y := 0.45 + i * 0.09
		var rib := PackedVector3Array()
		for j in 9:
			var angle := TAU * j / 8.0
			rib.append(middle + Vector3(cos(angle) * 0.17, y + 0.02 * sin(angle), sin(angle) * 0.12 + 0.02))
		model.use(Surface.BONE, Bones.OLD_BONE).tube(rib, Fittings._same(0.013, 9), 5, false)


## A black banner with a skull on it.
static func banner(model: MeshMaker) -> void:
	model.use(Surface.IRON, Fittings.IRON).spar(Vector3(-1.0, 4.3, 0.35), Vector3(1.0, 4.3, 0.35), 0.035, 0.035, 8)
	for side: float in [-1.0, 1.0]:
		model.ball(Vector3(side * 1.02, 4.3, 0.35), Vector3.ONE * 0.13, 8)
		model.spar(Vector3(side * 0.8, 4.3, 0.35), Vector3(side * 0.8, 4.3, -0.1), 0.022, 0.022, 6)
	Buildings.cloth(model, Vector3(-0.85, 4.3, 0.36), Vector3(1.7, 0.0, 0.0), Vector3(0.0, -3.1, 0.1), Color("2a2022"), 0.03)
	Buildings.cloth(model, Vector3(-0.85, 4.28, 0.375), Vector3(0.12, 0.0, 0.0), Vector3(0.0, -3.05, 0.1), Color("7c241a"), 0.03)
	Buildings.cloth(model, Vector3(0.73, 4.28, 0.375), Vector3(0.12, 0.0, 0.0), Vector3(0.0, -3.05, 0.1), Color("7c241a"), 0.03)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(1.0, 1.0, 0.25)), Vector3(0.0, 3.05, 0.47))
	Bones.skull(model, 0.78, Color("a89c86"), 0.8)
	model.place = before * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.4)), Vector3(0.0, 2.35, 0.48))
	Bones.crossed(model, 0.52, 0.055, Color("a89c86"))
	model.place = before


## A black stone that something is written on in fire.
static func obelisk(model: MeshMaker) -> void:
	var random := model.random
	model.use(Surface.MASONRY, BLACK.darkened(0.15)).box(Vector3(0.0, 0.15, 0.85), Vector3(1.5, 0.5, 1.3), 0.05)
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.02, 3.6), Vector2(0.4, 3.1), Vector2(0.52, 0.35)]:
		var row := PackedVector3Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			row.append(Vector3(corner.x * step.x, step.y, 0.85 + corner.y * step.x * 0.75))
		rows.append(row)
	model.use(Surface.ROCK, BLACK)
	for i in 2:
		for j in 4:
			model.quad(rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1], (rows[i + 1][j] + rows[i + 1][j + 1]) * 0.5 - Vector3(0.0, rows[i + 1][j].y, 0.85))
	model.glow = 0.75
	model.use(Surface.PLAIN, RUNE)
	for i in 5: # letters nobody can read any more
		var middle := Vector3(0.0, 0.75 + i * 0.48, 0.85 + lerpf(0.385, 0.315, i / 4.0) + 0.012)
		var strokes := random.randi_range(3, 4)
		var last := Vector3(random.randf_range(-0.16, 0.16), -0.15, 0.0)
		for j in strokes:
			var next := Vector3(random.randf_range(-0.18, 0.18), lerpf(-0.15, 0.15, (j + 1.0) / strokes), 0.0)
			model.spar(middle + last, middle + next, 0.017, 0.014, 4)
			last = next
	model.glow = 0.0


static func crystals(model: MeshMaker) -> void:
	var before := model.place
	for part: Array in [[Vector3(-0.3, 0.0, 0.7), 1.9, 0.3], [Vector3(0.75, 0.0, 0.55), 1.3, 2.0], [Vector3(-1.1, 0.0, 0.5), 1.0, 4.0]]:
		model.place = before * Transform3D(Basis(Vector3.UP, part[2]).scaled(Vector3.ONE * part[1]), part[0])
		Riches.crystals(model, Color("d9481c"))
	model.place = before
