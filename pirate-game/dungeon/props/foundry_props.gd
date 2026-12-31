@tool
class_name FoundryProps
## What the dead use to make their guns: forges, anvils, moulds, and pots of melted iron. Everything
## stands with its back to the wall and its front facing +Z.

const BRICK := Color("5f564f")
const HOT := Color("ff8a2c")


static func forge(model: MeshMaker) -> void:
	var random := model.random
	model.use(Surface.MASONRY, BRICK)
	model.box(Vector3(0.0, 0.5, 0.75), Vector3(2.7, 1.1, 1.5), 0.05)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 1.16, 1.5, 0.55), Vector3(0.36, 0.95, 1.05), 0.04)
	var hood: Array[PackedVector3Array] = []
	for step: Array in [[4.8, 0.42, 0.06, 0.62], [3.3, 0.5, 0.0, 0.72], [2.35, 1.3, 0.0, 1.2], [1.95, 1.36, 0.0, 1.24]]: # height, half width, back and front
		hood.append(PackedVector3Array([Vector3(-step[1], step[0], step[2]), Vector3(-step[1], step[0], step[3]), Vector3(step[1], step[0], step[3]), Vector3(step[1], step[0], step[2])]))
	model.use(Surface.MASONRY, BRICK.darkened(0.1)).sheet(hood)
	for i in 3: # one side at a time, so that the corners stay sharp
		var a := hood[i]
		var b := hood[i + 1]
		model.quad(a[1], b[1], b[2], a[2], Vector3.BACK)
	model.use(Surface.IRON, Fittings.IRON).box(Vector3(0.0, 1.95, 1.26), Vector3(2.86, 0.16, 0.08), 0.012)
	model.use(Surface.PLAIN, Color("1d1613")).box(Vector3(0.0, 1.06, 0.72), Vector3(1.9, 0.06, 0.98), 0.0)
	_coals(model, Vector3(0.0, 1.1, 0.7), Vector2(0.85, 0.4), 44)
	model.use(Surface.IRON, Fittings.RUST) # something left in the fire
	model.spar(Vector3(0.25, 1.16, 0.75), Vector3(0.7, 1.34, 1.65), 0.028, 0.028, 7)
	model.glow = 0.9
	model.use(Surface.PLAIN, HOT).spar(Vector3(0.25, 1.16, 0.75), Vector3(0.08, 1.1, 0.42), 0.03, 0.036, 7)
	model.glow = 0.0
	model.use(Surface.WOOD, Color("5b4632")) # the bellows
	for y: float in [0.34, 0.78]:
		model.box(Vector3(1.95, y, 0.85), Vector3(0.72, 0.06, 1.15), 0.02)
	model.use(Surface.LEATHER, Color("4a3426"))
	for i in 5:
		model.box(Vector3(1.95, 0.4 + i * 0.08, 0.85), Vector3(0.66 - 0.05 * (i % 2), 0.075, 1.08 - 0.05 * (i % 2)), 0.02)
	model.use(Surface.WOOD, Color("6b523a")).spar(Vector3(1.95, 0.82, 1.3), Vector3(1.95, 1.15, 2.0), 0.03, 0.024, 7)
	for i in 9:
		model.use(Surface.ROCK, Color("221f1e")).ball(Vector3(random.randf_range(-1.9, -1.45), 0.05, random.randf_range(0.4, 1.5)), Vector3.ONE * random.randf_range(0.14, 0.3), 7, 0.25)


static func _coals(model: MeshMaker, middle: Vector3, half: Vector2, count: int) -> void:
	model.glow = 0.85
	for i in count:
		var out := Vector2.from_angle(i * 2.4) * sqrt((i + 0.5) / count)
		model.use(Surface.PLAIN, [Color("ff7a24"), Color("ffb23c"), Color("d2401a"), Color("7a2414")][i % 4])
		model.ball(middle + Vector3(out.x * half.x, 0.04 * (1.0 - out.length()), out.y * half.y), Vector3.ONE * model.random.randf_range(0.13, 0.22), 6, 0.25)
	model.glow = 0.0


static func anvil(model: MeshMaker) -> void:
	model.use(Surface.BARK, Color("5c4836")).spar(Vector3(0.0, -0.1, 0.95), Vector3(0.0, 0.52, 0.95), 0.34, 0.31, 14)
	model.use(Surface.IRON, Fittings.IRON.lightened(0.12))
	for part: Array in [[0.6, 0.16, 0.5, 0.32], [0.73, 0.12, 0.28, 0.2], [0.89, 0.2, 0.72, 0.26]]:
		model.box(Vector3(0.0, part[0], 0.95), Vector3(part[2], part[1], part[3]), 0.02)
	model.spar(Vector3(0.34, 0.91, 0.95), Vector3(0.78, 0.95, 0.95), 0.095, 0.014, 10)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, 0.4), Vector3(-0.05, 1.02, 0.95)) # a sword that's still hot
	model.glow = 0.55
	model.use(Surface.PLAIN, Color("ff6a1c")).box(Vector3(0.22, 0.0, 0.0), Vector3(0.62, 0.02, 0.07), 0.006)
	model.glow = 0.0
	model.use(Surface.IRON, Fittings.IRON).box(Vector3(-0.2, 0.0, 0.0), Vector3(0.26, 0.022, 0.06), 0.006)
	model.place = before * Transform3D(Basis(Vector3.UP, -0.5) * Basis(Vector3.BACK, 0.04), Vector3(-0.72, 0.09, 1.25)) # a hammer on the floor
	model.use(Surface.WOOD, Color("8a6b48")).spar(Vector3(-0.4, 0.0, 0.0), Vector3(0.35, 0.0, 0.0), 0.022, 0.026, 7)
	model.use(Surface.IRON, Fittings.IRON).box(Vector3(0.36, 0.0, 0.0), Vector3(0.13, 0.15, 0.3), 0.014)
	model.place = before
	Buildings.barrel(model, Vector3(0.95, 0.0, 0.5), 0.82, Color("5b4a3a"))
	model.use(Surface.GEM, Color("20343a")).spar(Vector3(0.95, 0.6, 0.5), Vector3(0.95, 0.68, 0.5), 0.2, 0.2, 12) # water, for cooling things


## Gun barrels waiting for their carriages.
static func guns(model: MeshMaker) -> void:
	var before := model.place
	for layer: Array in [[0.0, 4], [1.0, 3], [2.0, 2]]:
		for i: int in layer[1]:
			var x: float = (i - (layer[1] - 1) * 0.5) * 0.47
			var along := 1.0 if (i + int(layer[0])) % 2 else -1.0
			model.place = before * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * along), Vector3(x, 0.24 + layer[0] * 0.39, 1.05 - 0.85 * along))
			model.use(Surface.IRON, Fittings.IRON.lightened(model.random.randf() * 0.08))
			model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, -0.17), Vector2(0.05, -0.16), Vector2(0.05, -0.08), Vector2(0.13, -0.06), Vector2(0.215, 0.0), Vector2(0.215, 0.08),
					Vector2(0.2, 0.1), Vector2(0.185, 0.75), Vector2(0.2, 0.76), Vector2(0.2, 0.82), Vector2(0.175, 0.83), Vector2(0.14, 1.62), Vector2(0.175, 1.7), Vector2(0.175, 1.78), Vector2(0.09, 1.78), Vector2(0.085, 1.4)]), 12)
	model.place = before
	model.use(Surface.WOOD, Color("5b4632"))
	for z: float in [0.45, 1.6]:
		model.box(Vector3(0.0, 0.03, z), Vector3(2.3, 0.1, 0.2), 0.015)
		for side: float in [-1.0, 1.0]:
			model.box(Vector3(side * 1.08, 0.4, z), Vector3(0.14, 0.8, 0.16), 0.015)


## Cannonballs, and the moulds they came out of.
static func moulds(model: MeshMaker) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis.IDENTITY, Vector3(-0.75, 0.0, 0.85))
	Stores.shot(model, 4)
	model.place = before
	for i in 3:
		var y := 0.2 + i * 0.36
		model.use(Surface.IRON, Fittings.IRON.darkened(0.1 * (i % 2)))
		model.box(Vector3(1.05 + 0.05 * (i % 2), y, 0.75), Vector3(1.15, 0.32, 0.62), 0.03)
		model.use(Surface.IRON, Fittings.RUST)
		for x: float in [-0.35, 0.0, 0.35]:
			model.ball(Vector3(1.05 + 0.05 * (i % 2) + x, y, 1.06), Vector3(0.2, 0.2, 0.05), 9)
	model.glow = 0.8
	for x: float in [-0.35, 0.0, 0.35]: # the last lot is still cooling
		model.use(Surface.PLAIN, Color("ff7a24")).ball(Vector3(1.1 + x, 1.1, 0.75), Vector3(0.21, 0.12, 0.21), 9)
	model.glow = 0.0


## A pot of melted iron on chains. `top` is how high they go.
static func crucible(model: MeshMaker, top := 6.0) -> void:
	const WIDE := 0.85
	var foot := Vector3(0.0, 0.95, 1.5)
	model.use(Surface.IRON, Fittings.IRON)
	model.lathe(foot, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.38, 0.03), Vector2(0.66, 0.22), Vector2(0.78, 0.6), Vector2(WIDE, 1.08), Vector2(WIDE + 0.08, 1.1), Vector2(WIDE + 0.08, 1.2), Vector2(WIDE - 0.08, 1.2), Vector2(WIDE - 0.12, 0.9)]), 20)
	model.use(Surface.IRON, Fittings.RUST).lathe(foot + Vector3.UP * 0.62, PackedVector2Array([Vector2(0.78, 0.0), Vector2(0.84, 0.0), Vector2(0.86, 0.12), Vector2(0.8, 0.12)]), 20)
	model.glow = 1.0
	model.use(Surface.PLAIN, Color("ffa43a")).lathe(foot + Vector3.UP * 1.0, PackedVector2Array([Vector2(WIDE - 0.1, 0.0), Vector2(0.4, 0.015), Vector2(0.0, 0.02)]), 20)
	model.glow = 0.4
	for i in 3: # it's run down the side
		var angle := 0.9 + i * 0.5
		var out := Vector3(cos(angle), 0.0, sin(angle))
		model.use(Surface.PLAIN, Color("ff6a1c"))
		model.tube(PackedVector3Array([foot + out * 0.8 + Vector3.UP * 1.18, foot + out * 0.95 + Vector3.UP * 1.17, foot + out * 0.9 + Vector3.UP * 0.9, foot + out * 0.85 + Vector3.UP * (0.7 - i * 0.1)]), PackedFloat32Array([0.035, 0.045, 0.03, 0.01]), 6)
	model.glow = 0.0
	for i in 3:
		var angle := PI * 0.5 + TAU * i / 3.0
		var out := Vector3(cos(angle), 0.0, sin(angle)) * (WIDE + 0.02)
		Fittings.chain(model, foot + out + Vector3.UP * 1.2, foot + out * 0.08 + Vector3.UP * 3.1, 0.2)
	Fittings.chain(model, foot + Vector3.UP * 3.1, Vector3(foot.x, top, foot.z), 0.26)


static func coal(model: MeshMaker) -> void:
	var random := model.random
	model.use(Surface.ROCK, Color("1f1c1b")).ball(Vector3(0.0, 0.0, 0.7), Vector3(3.0, 1.5, 2.2), 14, 0.12)
	for i in 34:
		var out := Vector2.from_angle(i * 2.4) * sqrt(i / 34.0) * 1.15
		var y := 0.72 * sqrt(maxf(1.0 - out.length_squared() * 0.72, 0.0))
		model.use(Surface.ROCK, Color("2b2726").lightened(random.randf() * 0.06))
		model.ball(Vector3(out.x * 1.45, y, 0.7 + out.y * 1.05), Vector3.ONE * random.randf_range(0.2, 0.42), 7, 0.25)
	model.use(Surface.WOOD, Color("8a6b48")).spar(Vector3(0.6, 0.55, 1.2), Vector3(1.25, 1.45, 1.75), 0.024, 0.022, 7)
	model.use(Surface.WOOD, Color("8a6b48")).spar(Vector3(1.13, 1.45, 1.8), Vector3(1.37, 1.45, 1.7), 0.02, 0.02, 7)


## Hooks and chains hanging down the wall.
static func hooks(model: MeshMaker) -> void:
	var random := model.random
	model.use(Surface.IRON, Fittings.IRON).box(Vector3(0.0, 3.55, 0.35), Vector3(3.2, 0.16, 0.16), 0.015)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 1.45, 3.55, 0.12), Vector3(0.14, 0.14, 0.5), 0.015)
	for i in 5:
		var x := (i - 2) * 0.62
		var y := random.randf_range(1.2, 2.5)
		Fittings.chain(model, Vector3(x, 3.5, 0.35), Vector3(x + random.randf_range(-0.05, 0.05), y, 0.38), 0.17, 0.0, Fittings.IRON if i % 2 else Fittings.RUST)
		var hook := PackedVector3Array()
		var radii := PackedFloat32Array()
		for j in 9:
			var angle := lerpf(PI * 0.5, -PI * 0.95, j / 8.0)
			hook.append(Vector3(x + cos(angle) * 0.13, y - 0.17 + sin(angle) * 0.15, 0.38))
			radii.append(lerpf(0.026, 0.006, j / 8.0))
		model.use(Surface.IRON, Fittings.IRON).tube(hook, radii, 6)
