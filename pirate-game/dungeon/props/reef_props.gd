@tool
class_name ReefProps
## What you find in the King's gardens: great heads of coral, giant clams, and ships that the reef has grown over.
## Everything stands with its back to the wall and its front facing +Z.

const ROCK := Color("8d8272")
const DARK := Color("4d463f")


static func _color(model: MeshMaker) -> Color:
	return Coral.COLORS[model.random.randi() % Coral.COLORS.size()]


## Something that grows out of a lump of rock, `out` from its middle.
static func _sprout(model: MeshMaker, middle: Vector3, size: Vector3, out: Vector3, kind: Coral.Kind, big: float, color: Color, shine := 0.0) -> void:
	out = out.normalized()
	Coral.grow(model, kind, Coral.on(middle + out * size * 0.47, out.lerp(Vector3.UP, 0.35), model.random.randf() * TAU), big, color, shine)


## A head of rock with a garden on it.
static func bommie(model: MeshMaker) -> void:
	var random := model.random
	var middle := Vector3(0.0, 0.4, 0.85)
	var size := Vector3(2.5, 1.5, 1.6)
	model.use(Surface.ROCK, ROCK.darkened(random.randf() * 0.15)).ball(middle, size, 16, 0.24)
	model.ball(middle + Vector3(random.randf_range(-0.8, 0.8), 0.5, -0.3), Vector3(1.3, 1.2, 1.0), 12, 0.25)
	_sprout(model, middle, size, Vector3(0.1, 1.0, -0.3), Coral.Kind.ANTLERS, 1.25, _color(model))
	_sprout(model, middle, size, Vector3(-0.8, 0.5, 0.5), Coral.Kind.BRAIN, 1.0, _color(model))
	_sprout(model, middle, size, Vector3(0.9, 0.4, 0.4), Coral.Kind.TUBES, 0.95, _color(model))
	_sprout(model, middle, size, Vector3(0.3, 0.5, 0.8), Coral.Kind.ANEMONE, 0.9, _color(model))
	_sprout(model, middle, size, Vector3(-0.3, 0.9, 0.2), Coral.Kind.FINGERS, 0.8, _color(model))
	_sprout(model, middle, size, Vector3(-0.9, 0.9, -0.3), Coral.Kind.FAN, 1.15, _color(model))
	_sprout(model, middle, size, Vector3(-0.2, 0.1, 1.0), Coral.Kind.STAR, 0.5, Coral.ORANGE)


## Plates of coral, one above the other.
static func tables(model: MeshMaker) -> void:
	var random := model.random
	var color := _color(model)
	for part: Array in [[Vector3(-0.35, 0.0, 0.85), 1.9], [Vector3(0.75, 0.0, 0.7), 1.35], [Vector3(-1.1, 0.0, 1.25), 0.9]]:
		Coral.grow(model, Coral.Kind.TABLE, Transform3D(Basis(Vector3.RIGHT, random.randf_range(-0.1, 0.1)) * Basis(Vector3.UP, random.randf() * TAU), part[0]), part[1], color.lightened(random.randf() * 0.15))
	Coral.grow(model, Coral.Kind.ANTLERS, Transform3D(Basis.IDENTITY, Vector3(0.2, 0.0, 1.35)), 0.6, _color(model))
	Coral.grow(model, Coral.Kind.BRAIN, Transform3D(Basis.IDENTITY, Vector3(1.25, 0.0, 1.2)), 0.7, _color(model))


## A giant clam, a bit open.
static func clam(model: MeshMaker) -> void:
	giant_clam(model, Vector3(0.0, 0.0, 0.75), 1.25, 0.5, _color(model))
	Coral.grow(model, Coral.Kind.FINGERS, Transform3D(Basis.IDENTITY, Vector3(-1.0, 0.0, 0.5)), 0.7, _color(model))
	Coral.grow(model, Coral.Kind.ANEMONE, Transform3D(Basis.IDENTITY, Vector3(0.95, 0.0, 0.9)), 0.7, _color(model))


## `open` goes from 0 to 1. The shells stand up with their wavy edges on top, and the hinge at the bottom.
static func giant_clam(model: MeshMaker, foot: Vector3, size: float, open: float, flesh: Color, has_flesh := true) -> void:
	var before := model.place
	for side: float in [-1.0, 1.0]:
		model.place = before * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI) * Basis(Vector3.RIGHT, 0.16 + open * 0.55), foot + Vector3(0.0, 0.05, 0.0))
		half_clam(model, size)
	model.place = before
	if has_flesh:
		clam_flesh(model, foot, size, open, flesh)


## One shell of it. It stands on its hinge and bulges towards +Z.
static func half_clam(model: MeshMaker, size: float, color := Color("a89c8b")) -> void:
	const FOLDS := 5
	var rows: Array[PackedVector3Array] = []
	for i in 10:
		var up := i / 9.0
		var row := PackedVector3Array()
		for j in 41:
			var across := lerpf(-1.0, 1.0, j / 40.0)
			var wave := cos(across * PI * FOLDS)
			var wide := sin(PI * clampf(0.16 + up * 0.5, 0.0, 1.0)) * 0.66
			var high := up * (0.66 - 0.2 * across * across) + 0.085 * wave * up * up
			var bulge := sin(up * PI * 0.62) * 0.36 * (1.0 - 0.55 * across * across) + 0.05 * wave * up
			row.append(Vector3(across * wide, high, bulge) * size)
		rows.append(row)
	rows.reverse()
	model.use(Surface.HORN, color)
	var bands := model.paint_by
	model.paint_by = func(point: Vector3) -> Color: return Color.WHITE.darkened(0.3 * (0.5 + 0.5 * sin(point.y / size * 42.0)) * (1.0 - point.y / size * 0.4))
	model.slab(rows, 0.035 * size)
	model.paint_by = bands


## The soft part, with spots along its edge that shine a bit.
static func clam_flesh(model: MeshMaker, foot: Vector3, size: float, open: float, color: Color) -> void:
	const FOLDS := 5
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for i in 4:
			var out := i / 3.0
			var row := PackedVector3Array()
			for j in 31:
				var across := lerpf(-0.95, 0.95, j / 30.0)
				var wave := cos(across * PI * FOLDS)
				var high := (0.5 - 0.17 * across * across) + 0.07 * wave * out + 0.03 * out
				row.append(foot + Vector3(across * 0.6, high, side * ((0.06 + open * 0.3) * out * (1.0 - 0.5 * across * across) + 0.03 * wave * out)) * size)
			rows.append(row)
		if side > 0.0:
			rows.reverse()
		model.glow = 0.16
		model.use(Surface.LEATHER, color.lightened(0.1)).shell(rows)
		model.glow = 0.55
		model.use(Surface.PLAIN, Coral.GLOW)
		for j in 9:
			var across := lerpf(-0.8, 0.8, j / 8.0)
			model.ball(foot + Vector3(across * 0.6, 0.545 - 0.17 * across * across, side * (0.06 + open * 0.24) * (1.0 - 0.5 * across * across)) * size, Vector3.ONE * 0.035 * size, 5)
		model.glow = 0.0


## The side of a ship, grown over.
static func timbers(model: MeshMaker) -> void:
	MineProps.ribs(model)
	var random := model.random
	for i in 9:
		var spot := Vector3(random.randf_range(-3.0, 3.0), 0.0, random.randf_range(0.5, 1.3))
		Coral.grow(model, Coral.CLUMP[random.randi() % Coral.CLUMP.size()], Transform3D(Basis(Vector3.UP, random.randf() * TAU), spot), random.randf_range(0.45, 0.85), _color(model))


## An anchor that somebody never got back.
static func anchor(model: MeshMaker) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, -0.3) * Basis(Vector3.BACK, 0.12), Vector3(0.0, -0.1, 0.95))
	Fittings.anchor(model, 2.5, Fittings.RUST)
	for spot: Vector3 in [Vector3(0.0, 1.1, 0.1), Vector3(0.5, 0.22, 0.08), Vector3(-0.72, 0.4, 0.05), Vector3(0.0, 0.2, 0.12)]:
		Coral.grow(model, [Coral.Kind.BARNACLES, Coral.Kind.ANTLERS, Coral.Kind.FINGERS, Coral.Kind.BRAIN][int(spot.y * 10.0) % 4], Coral.on(spot, Vector3(0.1, 0.6, 1.0), spot.y * 9.0), 0.5, _color(model))
	model.place = before
	Fittings.chain(model, Vector3(0.1, 2.05, 0.3), Vector3(1.1, 0.05, 1.3), 0.26, 0.2, Fittings.RUST)
	Coral.grow(model, Coral.Kind.TUBES, Transform3D(Basis.IDENTITY, Vector3(-0.95, 0.0, 0.5)), 0.8, _color(model))


static func gun(model: MeshMaker) -> void:
	MineProps.gun(model)
	for part: Array in [[Vector3(-0.9, 0.0, 0.6), Coral.Kind.ANTLERS, 0.8], [Vector3(0.85, 0.0, 0.5), Coral.Kind.BRAIN, 0.9], [Vector3(0.5, 0.0, 1.5), Coral.Kind.ANEMONE, 0.6], [Vector3(-0.5, 0.0, 1.45), Coral.Kind.STAR, 0.5]]:
		Coral.grow(model, part[1], Transform3D(Basis(Vector3.UP, model.random.randf() * TAU), part[0]), part[2], _color(model))


## Barrel sponges, big enough to sit in.
static func sponges(model: MeshMaker) -> void:
	var random := model.random
	for part: Array in [[Vector3(-0.35, 0.0, 0.7), 1.0], [Vector3(0.8, 0.0, 0.65), 0.72], [Vector3(0.25, 0.0, 1.25), 0.45]]:
		_sponge(model, part[0], part[1], [Color("a8624a"), Color("9a5570"), Color("b08a4c")][random.randi() % 3])
	Coral.grow(model, Coral.Kind.FAN, Transform3D(Basis(Vector3.UP, 0.3), Vector3(-1.1, 0.0, 0.5)), 1.0, _color(model))


static func _sponge(model: MeshMaker, foot: Vector3, size: float, color: Color) -> void:
	const RIBS := 11
	var rows: Array[PackedVector3Array] = []
	for step: Vector3 in [Vector3(0.0, 0.3, 0.0), Vector3(0.3, 0.55, 0.3), Vector3(0.37, 0.98, 0.6), Vector3(0.43, 1.02, 0.8), Vector3(0.5, 0.94, 1.0), Vector3(0.53, 0.6, 1.0), Vector3(0.44, 0.25, 1.0), Vector3(0.3, -0.06, 1.0)]:
		var row := PackedVector3Array()
		for i in RIBS * 4 + 1:
			var angle := -TAU * i / (RIBS * 4.0)
			var out := step.x * (1.0 + 0.09 * cos(angle * RIBS) * step.z)
			row.append(foot + Vector3(cos(angle) * out, step.y * 1.1, sin(angle) * out) * size)
		rows.append(row)
	model.use(Surface.BONE, color).shell(rows)


## Kelp that's taller than you are. You can walk through it.
static func kelp(model: MeshMaker) -> void:
	var random := model.random
	for i in 5:
		var spot := Vector3(random.randf_range(-1.2, 1.2), 0.0, random.randf_range(0.3, 1.2))
		Coral.grow(model, Coral.Kind.WEED, Transform3D(Basis(Vector3.UP, random.randf() * TAU), spot), random.randf_range(2.0, 3.4), Coral.WEEDS[random.randi() % Coral.WEEDS.size()])


## Torch coral: every arm ends in a ball of light. The light goes 1.7 m up.
static func torch_coral(model: MeshMaker, tint: Color) -> void:
	var random := model.random
	model.use(Surface.ROCK, ROCK.darkened(0.15)).ball(Vector3(0.0, 0.25, 0.0), Vector3(0.8, 0.9, 0.7), 11, 0.25)
	model.use(Surface.BONE, tint.lerp(Color("7c5a4e"), 0.75)).tube(PackedVector3Array([Vector3(0.0, 0.4, 0.0), Vector3(0.05, 0.85, 0.02), Vector3(0.0, 1.2, 0.0)]), PackedFloat32Array([0.24, 0.13, 0.2]), 9)
	_torches(model, Vector3(0.0, 1.2, 0.0), Vector3.UP, 0.62, 15, tint)
	Coral.grow(model, Coral.Kind.BRAIN, Transform3D(Basis.IDENTITY, Vector3(0.38, 0.0, 0.2)), 0.5, _color(model))
	Coral.grow(model, Coral.Kind.FINGERS, Transform3D(Basis.IDENTITY, Vector3(-0.35, 0.05, 0.15 + random.randf() * 0.1)), 0.45, _color(model))


## The same, growing out of a wall behind it. The light goes 0.15 m up and 0.55 m out.
static func wall_torch(model: MeshMaker, tint: Color) -> void:
	model.use(Surface.ROCK, ROCK.darkened(0.15)).ball(Vector3(0.0, -0.1, 0.0), Vector3(0.6, 0.55, 0.4), 10, 0.25)
	model.use(Surface.BONE, tint.lerp(Color("7c5a4e"), 0.75)).tube(PackedVector3Array([Vector3(0.0, -0.1, 0.1), Vector3(0.0, 0.0, 0.35)]), PackedFloat32Array([0.16, 0.14]), 8)
	_torches(model, Vector3(0.0, 0.0, 0.32), Vector3(0.0, 0.7, 0.8).normalized(), 0.42, 11, tint)


static func _torches(model: MeshMaker, from: Vector3, way: Vector3, long: float, count: int, tint: Color) -> void:
	var random := model.random
	var side := way.cross(Vector3.RIGHT).normalized()
	model.sway = 0.03
	for i in count:
		var out := side.rotated(way, i * 2.4) * 0.95 * sqrt((i + 0.3) / count)
		var to := from + (way + out).normalized() * long * random.randf_range(0.8, 1.1)
		var bend := (from + to) * 0.5 + way * long * 0.08
		model.use(Surface.LEATHER, tint.lerp(Color("5f4a52"), 0.55)).tube(PackedVector3Array([from, bend, to]), PackedFloat32Array([0.05, 0.035, 0.03]), 6, false)
		model.glow = 0.5
		model.use(Surface.PLAIN, tint).ball(to, Vector3.ONE * random.randf_range(0.09, 0.13), 7)
		model.glow = 0.0
	model.sway = 0.0


## A pillar of rock that holds the roof up, with a whole reef on it.
static func pillar(model: MeshMaker, top: float) -> void:
	var random := model.random
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 9:
		var up := i / 8.0
		path.append(Vector3(random.randf_range(-0.07, 0.07), -0.3 + up * (top + 0.3), random.randf_range(-0.07, 0.07)))
		radii.append(0.5 + 0.42 * pow(absf(up * 2.0 - 1.0), 2.4) + random.randf_range(-0.06, 0.06))
	model.use(Surface.ROCK, ROCK.darkened(random.randf() * 0.12)).tube(path, radii, 14, false)
	for i in 13:
		var share := (i + 0.5) / 13.0
		var at := share * 7.99
		var wide := lerpf(radii[int(at)], radii[int(at) + 1], at - int(at))
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + random.randf() * 0.5)
		var spot := Vector3(0.0, -0.3 + share * (top + 0.3), 0.0) + out * wide * 0.92
		Coral.grow(model, Coral.CLUMP[random.randi() % Coral.CLUMP.size()], Coral.on(spot, out.lerp(Vector3.UP, 0.35), random.randf() * TAU), random.randf_range(0.4, 0.75), _color(model))


## Two arms of coral that have grown together over a tunnel.
static func arch(model: MeshMaker) -> void:
	var random := model.random
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 13:
		var angle := lerpf(-0.18, PI + 0.18, i / 12.0)
		path.append(Vector3(cos(angle) * 1.95, 1.75 + sin(angle) * 1.95 + random.randf_range(-0.05, 0.05), random.randf_range(-0.1, 0.1)))
		radii.append(random.randf_range(0.24, 0.36))
	model.use(Surface.ROCK, ROCK.darkened(random.randf() * 0.15)).tube(path, radii, 9)
	for i in range(1, 12):
		if random.randf() < 0.75:
			var inwards := (Vector3(0.0, 1.75, 0.0) - path[i]).normalized()
			var out := (inwards * 0.5 + Vector3(0.0, 0.35, 1.0 if i % 2 else -1.0)).normalized()
			var kind: Coral.Kind = [Coral.Kind.ANEMONE, Coral.Kind.ANTLERS, Coral.Kind.BRAIN, Coral.Kind.TUBES, Coral.Kind.FINGERS][random.randi() % 5]
			Coral.grow(model, kind, Coral.on(path[i] + out * radii[i] * 0.8, out, random.randf() * TAU), random.randf_range(0.3, 0.45), _color(model))


## What stands round a doorway: the same, only bigger and with more on it.
static func doorway(model: MeshMaker) -> void:
	var random := model.random
	for side: float in [-1.0, 1.0]: # lumps of rock on both sides
		for i in 4:
			var y := i * 0.95
			model.use(Surface.ROCK, ROCK.darkened(random.randf() * 0.18))
			model.ball(Vector3(side * (2.34 - 0.1 * i + random.randf_range(-0.04, 0.04)), y + 0.3, random.randf_range(-0.1, 0.12)), Vector3(1.25, 1.35, 1.35 - 0.08 * i), 12, 0.24)
	for i in 7:
		var angle := PI * (i + 0.5) / 7.0
		model.use(Surface.ROCK, ROCK.darkened(random.randf() * 0.18))
		model.ball(Vector3(cos(angle) * 2.2, 2.5 + sin(angle) * 1.85, random.randf_range(-0.1, 0.12)), Vector3(1.15, 1.1, 1.3), 11, 0.24)
	for i in 21:
		var angle := lerpf(-0.75, PI + 0.75, (i + random.randf() * 0.6) / 20.6)
		var spot := Vector3(cos(angle) * 2.12, 1.95 + sin(angle) * 2.0, 0.62)
		if spot.y < 0.0:
			spot.y = 0.1
		var out := Vector3(cos(angle) * random.randf_range(-0.45, 0.5), 0.45 + sin(angle) * 0.2, 1.0).normalized()
		Coral.grow(model, Coral.CLUMP[random.randi() % Coral.CLUMP.size()], Coral.on(spot, out, random.randf() * TAU), random.randf_range(0.42, 0.72), _color(model))
	for side: float in [-1.0, 1.0]:
		Coral.grow(model, Coral.Kind.FAN, Coral.on(Vector3(side * 2.35, 2.2, 0.55), Vector3(side * 0.55, 0.9, 0.5), 0.0), 1.15, Coral.PURPLE if side > 0.0 else Coral.RED)
