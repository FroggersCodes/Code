@tool
class_name Riches
## Models of things worth finding: chests, coins, gems, goblets, bottles and pearls.

const GOLD := Color("e2ab3f")
const SILVER := Color("c3c9cf")
const GEMS: Array[Color] = [Color("d1243c"), Color("2f6fd0"), Color("2f9d5c"), Color("8c3fc0"), Color("e08a2a")]

## Chests get fancier with the threat level: wood, metal, and what the metal is.
const CHESTS: Array[Array] = [
	[Color("8a6238"), Color("4a4d52"), Surface.IRON],
	[Color("6f4a2c"), Color("b98c46"), Surface.POLISHED],
	[Color("7a2f28"), Color("d9a441"), Surface.POLISHED],
	[Color("2d3340"), Color("c3c9cf"), Surface.POLISHED],
	[Color("d9a033"), Color("f3cf6a"), Surface.POLISHED],
	[Color("4c5a4c"), Color("5f9486"), Surface.IRON], # years at the bottom of the sea
]


const DROWNED := 6
const WIDE := 1.1 # how big a chest is, without its lid
const DEEP := 0.7
const HIGH := 0.5
const HINGE := Vector3(0.0, 0.05 + HIGH, DEEP * -0.5) # what the lid turns around


## A chest that faces +Z. `open` tips the lid back, in radians, and shows what's inside.
## `rank` goes from 1 to 5.
static func chest(model: MeshMaker, open := 0.0, rank := 1) -> void:
	chest_box(model, open > 0.0, rank)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.RIGHT, -open), HINGE)
	chest_lid(model, rank)
	model.place = before


## Everything but the lid.
static func chest_box(model: MeshMaker, is_full: bool, rank := 1) -> void:
	var look: Array = CHESTS[clampi(rank, 1, CHESTS.size()) - 1]
	var wood: Color = look[0]
	var metal: Color = look[1]
	var metal_surface: int = look[2]
	var wood_surface := Surface.POLISHED if rank == 5 else Surface.PLANKS
	model.along = Vector3.RIGHT
	model.use(wood_surface, wood)
	for side: float in [-1.0, 1.0]: # four walls and a bottom, so there's room inside
		model.box(Vector3(0.0, 0.05 + HIGH * 0.5, side * (DEEP * 0.5 - 0.03)), Vector3(WIDE, HIGH, 0.06), 0.01)
		model.box(Vector3(side * (WIDE * 0.5 - 0.03), 0.05 + HIGH * 0.5, 0.0), Vector3(0.06, HIGH, DEEP - 0.12), 0.0)
	model.box(Vector3(0.0, 0.07, 0.0), Vector3(WIDE - 0.1, 0.05, DEEP - 0.1), 0.0)
	model.along = Vector3.ZERO
	model.use(metal_surface, metal)
	for x: float in [-0.36, 0.36]:
		for side: float in [-1.0, 1.0]:
			model.box(Vector3(x, 0.05 + HIGH * 0.5, side * DEEP * 0.5), Vector3(0.1, HIGH, 0.03), 0.006)
			for y: float in [0.14, 0.32, 0.48]:
				model.ball(Vector3(x, y, side * (DEEP * 0.5 + 0.018)), Vector3(0.035, 0.035, 0.025), 6)
	for side: float in [-1.0, 1.0]:
		for y: float in [0.07, HIGH + 0.03]:
			model.box(Vector3(0.0, y, side * DEEP * 0.5), Vector3(WIDE + 0.04, 0.06, 0.035), 0.006)
			model.box(Vector3(side * WIDE * 0.5, y, 0.0), Vector3(0.035, 0.06, DEEP + 0.04), 0.006)
		for z: float in [-1.0, 1.0]:
			model.box(Vector3(side * WIDE * 0.5, 0.05 + HIGH * 0.5, z * DEEP * 0.5), Vector3(0.07, HIGH, 0.07), 0.012)
			model.use(Surface.WOOD, wood.darkened(0.3)).box(Vector3(side * WIDE * 0.44, 0.025, z * DEEP * 0.4), Vector3(0.12, 0.06, 0.12), 0.01)
			model.use(metal_surface, metal)
		var ring := PackedVector3Array() # handles
		for i in 9:
			ring.append(Vector3(side * (WIDE * 0.5 + 0.03 + 0.035 * sin(PI * i / 8.0)), 0.36 - 0.1 * sin(PI * i / 8.0), 0.13 * cos(PI * i / 8.0)))
		model.tube(ring, PackedFloat32Array([0.014, 0.014, 0.014, 0.014, 0.014, 0.014, 0.014, 0.014, 0.014]), 6)

	if is_full:
		pile(model, Vector3(0.0, 0.36, 0.0), Vector2(WIDE - 0.16, DEEP - 0.16), 0.24, rank)


## The lid, measured from its hinge.
static func chest_lid(model: MeshMaker, rank := 1) -> void:
	var look: Array = CHESTS[clampi(rank, 1, CHESTS.size()) - 1]
	var wood: Color = look[0]
	var metal: Color = look[1]
	var metal_surface: int = look[2]
	var arch := func(t: float, out: float) -> Vector3: # from the front edge over to the back
		return Vector3(0.0, sin(t * PI) * (0.27 + out), DEEP * 0.5 + cos(t * PI) * (DEEP * 0.5 + out))
	var rows: Array[PackedVector3Array] = []
	for i in 13: # from the back over to the front, to be seen from outside
		var row := PackedVector3Array()
		for x: float in [-0.5, 0.0, 0.5]:
			row.append(arch.call(1.0 - i / 12.0, 0.0) + Vector3(x * WIDE, 0.0, 0.0))
		rows.append(row)
	model.use(Surface.POLISHED if rank == 5 else Surface.PLANKS, wood.lightened(0.04)).slab(rows, 0.05)
	for side: float in [-1.0, 1.0]:
		for i in 12:
			model.triangle(arch.call(i / 12.0, -0.01) + Vector3(side * WIDE * 0.485, 0, 0), arch.call((i + 1) / 12.0, -0.01) + Vector3(side * WIDE * 0.485, 0, 0), Vector3(side * WIDE * 0.485, 0.0, DEEP * 0.5), Vector3(side, 0.0, 0.0))
	model.use(metal_surface, metal)
	for x: float in [-WIDE * 0.5, -0.36, 0.36, WIDE * 0.5]:
		var strap: Array[PackedVector3Array] = []
		for i in 13:
			var row := PackedVector3Array()
			for w: float in [-0.05, 0.05]:
				row.append(arch.call(1.0 - i / 12.0, 0.014) + Vector3(x + w * (0.6 if absf(x) > 0.5 else 1.0), 0.0, 0.0))
			strap.append(row)
		model.slab(strap, 0.03)
	model.box(Vector3(0.0, 0.0, DEEP + 0.02), Vector3(WIDE + 0.04, 0.05, 0.035), 0.006)
	model.box(Vector3(0.0, -0.02, DEEP + 0.03), Vector3(0.19, 0.24, 0.05), 0.014) # the lock
	model.use(Surface.PLAIN, Color("17120d")).box(Vector3(0.0, -0.05, DEEP + 0.057), Vector3(0.026, 0.07, 0.004), 0.0)
	if rank >= 3 and rank <= 5: # jewels on the lid
		for i in 3:
			var where: Vector3 = arch.call(0.25, 0.02) + Vector3((i - 1) * 0.24, 0.0, 0.0)
			gem(model, where, 0.1, GEMS[(i + rank) % GEMS.size()], Vector3(0.0, 0.7, 0.7))
	if rank == 5:
		var lid := model.place
		model.place = lid * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.05, DEEP + 0.08))
		Bones.skull(model, 0.2, metal, 0.7)
		Bones.eyes(model, 0.2, GEMS[0])
		model.place = lid


## A heap of coins, with better things in it for higher ranks.
static func pile(model: MeshMaker, middle: Vector3, size: Vector2, high: float, rank := 1) -> void:
	var random := model.random
	model.use(Surface.COINS, GOLD)
	model.ball(middle, Vector3(size.x, high * 1.15, size.y), 16, 0.07)
	for i in 46 + rank * 8:
		var out := Vector2.from_angle(i * 2.4) * sqrt((i + 0.5) / 80.0)
		var lift := high * 0.56 * sqrt(maxf(1.0 - out.length_squared(), 0.0))
		var tilt := Basis.from_euler(Vector3(random.randf_range(-0.7, 0.7) + out.y, 0.0, random.randf_range(-0.7, 0.7) - out.x))
		coin(model, middle + Vector3(out.x * size.x * 0.47, lift + 0.01, out.y * size.y * 0.47), tilt, SILVER if i % 9 == 4 else GOLD)
	for i in 2 + rank * 2:
		var out := Vector2.from_angle(i * 2.0 + 0.7) * random.randf_range(0.15, 0.8)
		gem(model, middle + Vector3(out.x * size.x * 0.45, high * 0.6 * sqrt(1.0 - out.length_squared()) + 0.03, out.y * size.y * 0.45), random.randf_range(0.07, 0.11), GEMS[i % GEMS.size()])
	if rank >= 2:
		var before := model.place
		model.place = before * Transform3D(Basis.from_euler(Vector3(0.5, 0.0, -0.5)), middle + Vector3(size.x * 0.24, high * 0.42, -size.y * 0.1))
		goblet(model, GOLD)
		if rank >= 3:
			model.place = before * Transform3D(Basis.from_euler(Vector3(-0.35, 0.4, 0.3)), middle + Vector3(size.x * -0.22, high * 0.5, 0.0))
			crown(model)
		model.place = before


## A heap on the floor, with some that's slid off it.
static func heap(model: MeshMaker, size: Vector2, high: float, rank := 1) -> void:
	var random := model.random
	pile(model, Vector3.ZERO, size, high, rank)
	model.use(Surface.COINS, GOLD)
	for i in 4:
		var out := Vector2.from_angle(TAU * i / 4.0 + random.randf()) * random.randf_range(0.34, 0.46)
		var lump := random.randf_range(0.42, 0.62)
		model.ball(Vector3(out.x * size.x, 0.0, out.y * size.y), Vector3(size.x * lump, high * lump * 1.1, size.y * lump), 12, 0.08)
	for i in 34:
		var out := Vector2.from_angle(i * 2.4) * random.randf_range(0.5, 0.92)
		coin(model, Vector3(out.x * size.x, 0.004, out.y * size.y), Basis.from_euler(Vector3(random.randf_range(-0.12, 0.12), 0.0, random.randf_range(-0.12, 0.12))), SILVER if i % 9 == 4 else GOLD)


static func coin(model: MeshMaker, where: Vector3, turned := Basis.IDENTITY, color := GOLD) -> void:
	var before := model.place
	model.place = before * Transform3D(turned, where)
	model.use(Surface.POLISHED, color).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.036, 0.0), Vector2(0.036, 0.009), Vector2(0.0, 0.009)]), 9)
	model.place = before


## A cut gem with its flat top facing `up`.
static func gem(model: MeshMaker, where: Vector3, size: float, color: Color, up := Vector3.UP) -> void:
	var before := model.place
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
	up = up.normalized()
	model.place = before * Transform3D(Basis(side, up, side.cross(up)), where)
	model.glow = 0.12
	model.use(Surface.GEM, color)
	var rings: Array[Array] = [[0.0, -0.45], [0.5, 0.05], [0.3, 0.24], [0.0, 0.24]]
	for i in 3:
		for j in 8:
			var a := Vector2.from_angle(TAU * j / 8.0) * size
			var b := Vector2.from_angle(TAU * (j + 1) / 8.0) * size
			var low: Array = rings[i]
			var top: Array = rings[i + 1]
			var corners := PackedVector3Array([Vector3(a.x * low[0], low[1] * size, a.y * low[0]), Vector3(b.x * low[0], low[1] * size, b.y * low[0]),
					Vector3(b.x * top[0], top[1] * size, b.y * top[0]), Vector3(a.x * top[0], top[1] * size, a.y * top[0])])
			var out := Vector3(a.x + b.x, size * (i - 0.5), a.y + b.y)
			model.light = fposmod(i * 0.37 + j * 0.618, 1.0) * 0.6 + 0.4 # every facet catches the light differently
			if low[0] > 0.0:
				model.triangle(corners[0], corners[1], corners[2], out)
			if top[0] > 0.0:
				model.triangle(corners[0], corners[2], corners[3], out)
	model.light = 1.0
	model.glow = 0.0
	model.place = before


static func goblet(model: MeshMaker, color := GOLD) -> void:
	model.use(Surface.POLISHED, color)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.06, 0.015), Vector2(0.016, 0.04), Vector2(0.014, 0.1), Vector2(0.026, 0.115), Vector2(0.014, 0.13),
			Vector2(0.05, 0.16), Vector2(0.075, 0.21), Vector2(0.08, 0.28), Vector2(0.072, 0.28), Vector2(0.066, 0.21), Vector2(0.0, 0.17)]), 14)
	for i in 5:
		gem(model, Vector3(cos(TAU * i / 5.0) * 0.078, 0.235, sin(TAU * i / 5.0) * 0.078), 0.026, GEMS[i], Vector3(cos(TAU * i / 5.0), 0.0, sin(TAU * i / 5.0)))


static func crown(model: MeshMaker) -> void:
	model.use(Surface.POLISHED, GOLD)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.115, 0.0), Vector2(0.118, 0.06), Vector2(0.102, 0.06), Vector2(0.1, 0.0)]), 20)
	for i in 7:
		var angle := TAU * i / 7.0
		var out := Vector3(cos(angle), 0.0, sin(angle))
		model.use(Surface.POLISHED, GOLD).spar(out * 0.11 + Vector3.UP * 0.05, out * 0.13 + Vector3.UP * 0.14, 0.026, 0.004, 6)
		model.ball(out * 0.13 + Vector3.UP * 0.145, Vector3.ONE * 0.024, 6)
		gem(model, out * 0.118 + Vector3.UP * 0.03, 0.036, GEMS[i % GEMS.size()], out)


## A bottle with a message in it, standing up.
static func bottle(model: MeshMaker) -> void:
	model.use(Surface.CLOTH, Color("e6d6ad")).spar(Vector3(0.0, 0.05, 0.0), Vector3(0.015, 0.34, 0.01), 0.055, 0.055)
	model.use(Surface.GEM, Color("3f8a66"))
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.03), Vector2(0.08, 0.0), Vector2(0.115, 0.02), Vector2(0.12, 0.3), Vector2(0.1, 0.37), Vector2(0.045, 0.45), Vector2(0.04, 0.55), Vector2(0.052, 0.56), Vector2(0.052, 0.59), Vector2(0.0, 0.59)]), 14)
	model.use(Surface.WOOD, Color("a77d4c")).spar(Vector3(0.0, 0.57, 0.0), Vector3(0.0, 0.64, 0.0), 0.034, 0.038)


## A giant clam, open, with a pearl inside. It opens towards +Z.
static func clam(model: MeshMaker) -> void:
	var before := model.place
	for half: float in [-1.0, 1.0]: # the bottom shell, then the top one tipped back
		var hinge := Transform3D(Basis(Vector3.RIGHT, 0.0 if half < 0.0 else -0.95), Vector3(0.0, 0.24, -0.5))
		var rows: Array[PackedVector3Array] = []
		for i in 9:
			var t := i / 8.0 if half > 0.0 else 1.0 - i / 8.0 # from the hinge out to the edge
			var row := PackedVector3Array()
			for j in 31:
				var u := j / 30.0
				var angle := lerpf(-1.45, 1.45, u)
				var ridge := pow(absf(sin(u * PI * 5.0)), 0.8) # five big folds
				var out := (0.08 + 0.92 * t) * (0.82 + 0.14 * ridge * t)
				var bowl := sin(PI * minf(0.12 + t * 0.62, 1.0)) * 0.36 * cos(angle * 0.5)
				var wave := 0.13 * (ridge - 0.5) * t * t # the lips fit into each other
				row.append(Vector3(sin(angle) * out * 0.95, half * bowl * (1.0 - 0.75 * t * t) + wave, cos(angle) * out))
			rows.append(row)
		model.place = before * hinge
		model.use(Surface.ROCK, Color("cdbfae")).slab(rows, 0.05)
	model.place = before
	model.use(Surface.SKIN, Color("8a5470"))
	model.ball(Vector3(0.0, 0.2, -0.05), Vector3(1.1, 0.2, 0.75), 16, 0.12)
	model.glow = 0.12
	model.use(Surface.GEM, Color("e9e4ea")).ball(Vector3(0.0, 0.36, 0.05), Vector3.ONE * 0.24, 16)
	model.glow = 0.0


## A golden idol: a squat figure with a big head and a sun behind it.
static func idol(model: MeshMaker) -> void:
	model.use(Surface.POLISHED, GOLD)
	model.box(Vector3(0.0, 0.05, 0.0), Vector3(0.4, 0.1, 0.34))
	model.box(Vector3(0.0, 0.13, 0.0), Vector3(0.32, 0.07, 0.27))
	model.lathe(Vector3(0.0, 0.16, 0.0), PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.15, 0.08), Vector2(0.13, 0.2), Vector2(0.09, 0.28), Vector2(0.0, 0.3)]), 16)
	model.ball(Vector3(0.0, 0.57, 0.0), Vector3(0.3, 0.3, 0.26), 16)
	for i in 11: # the sun
		var angle := PI * (0.05 + 0.9 * i / 10.0)
		var out := Vector3(cos(angle), sin(angle), 0.0)
		model.spar(Vector3(0.0, 0.57, -0.05) + out * 0.13, Vector3(0.0, 0.57, -0.07) + out * (0.27 if i % 2 else 0.33), 0.034, 0.006, 6)
	for side: float in [-1.0, 1.0]:
		model.use(Surface.POLISHED, GOLD)
		model.tube(PackedVector3Array([Vector3(side * 0.1, 0.4, 0.02), Vector3(side * 0.19, 0.32, 0.05), Vector3(side * 0.1, 0.25, 0.14)]), PackedFloat32Array([0.036, 0.034, 0.036]), 9)
		model.ball(Vector3(side * 0.09, 0.19, 0.13), Vector3(0.1, 0.08, 0.14), 10)
		model.ball(Vector3(side * 0.16, 0.56, 0.0), Vector3(0.05, 0.12, 0.09), 9)
		gem(model, Vector3(side * 0.065, 0.6, 0.115), 0.055, GEMS[2], Vector3(side * 0.2, 0.1, 1.0))
	model.use(Surface.POLISHED, GOLD).box(Vector3(0.0, 0.55, 0.13), Vector3(0.045, 0.08, 0.05), 0.012)
	model.use(Surface.PLAIN, Color("2a1c0c")).box(Vector3(0.0, 0.48, 0.115), Vector3(0.14, 0.03, 0.03), 0.004)
	gem(model, Vector3(0.0, 0.33, 0.135), 0.09, GEMS[0], Vector3(0.0, 0.1, 1.0))


## Crystals growing out of dark rock.
static func crystals(model: MeshMaker, color := GEMS[0]) -> void:
	model.use(Surface.ROCK, Color("4b4544")).ball(Vector3(0.0, 0.06, 0.0), Vector3(1.0, 0.5, 0.9), 14, 0.25)
	model.glow = 0.3
	model.use(Surface.GEM, color)
	for i in 6:
		var way := Vector3(cos(i * 2.4) * 0.55, 1.0, sin(i * 2.4) * 0.55).normalized() if i > 0 else Vector3.UP
		var foot := Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * (0.2 if i > 0 else 0.0) + Vector3.UP * 0.16
		var long := 0.52 - 0.06 * i
		var before := model.place
		var side := way.cross(Vector3.RIGHT).normalized()
		model.place = before * Transform3D(Basis(side, way, side.cross(way)), foot)
		for j in 6:
			var a := Vector2.from_angle(TAU * j / 6.0) * (0.11 - 0.01 * i)
			var b := Vector2.from_angle(TAU * (j + 1) / 6.0) * (0.11 - 0.01 * i)
			var out := Vector3(a.x + b.x, 0.0, a.y + b.y)
			model.light = fposmod(i * 0.37 + j * 0.618, 1.0) * 0.6 + 0.4
			model.quad(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, long * 0.7, b.y), Vector3(a.x, long * 0.7, a.y), out)
			model.triangle(Vector3(a.x, long * 0.7, a.y), Vector3(b.x, long * 0.7, b.y), Vector3(0.0, long, 0.0), out + Vector3.UP * 0.1)
		model.place = before
	model.light = 1.0
	model.glow = 0.0
