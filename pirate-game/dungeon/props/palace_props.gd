@tool
class_name PalaceProps
## What's left of the Drowned King's palace: sea-worn marble, shells and pearls, with coral on everything.

const MARBLE := Color("c4bfae")
const BRONZE := Color("5b8f7f")
const PEARL := Color("eef3ee")


## A column made of drums that have slid a bit. If it's `broken` the top's gone.
static func column(model: MeshMaker, high: float, thick := 0.5, broken := false, color := MARBLE) -> void:
	var random := model.random
	model.use(Surface.PLASTER, color)
	model.box(Vector3(0.0, thick * 0.2, 0.0), Vector3(thick * 3.0, thick * 0.5, thick * 3.0), 0.04)
	model.lathe(Vector3(0.0, thick * 0.4, 0.0), PackedVector2Array([Vector2(thick * 1.36, 0.0), Vector2(thick * 1.42, thick * 0.14), Vector2(thick * 1.3, thick * 0.28), Vector2(thick * 1.1, thick * 0.36), Vector2(thick * 1.14, thick * 0.5), Vector2(thick, thick * 0.6)]), 20)
	var y := thick * 0.9
	var top := high if broken else high - thick * 1.1
	var slip := Vector3.ZERO
	while y < top - 0.02:
		var tall := minf(thick * random.randf_range(1.7, 2.3), top - y)
		if top - y - tall < thick * 0.6:
			tall = top - y
		slip += Vector3(random.randf_range(-1.0, 1.0), 0.0, random.randf_range(-1.0, 1.0)) * thick * 0.05
		_drum(model, Vector3(slip.x, y, slip.z), tall, thick * lerpf(1.0, 0.86, y / maxf(high, 4.0)), broken and is_equal_approx(y + tall, top))
		y += tall
	if broken:
		return
	model.use(Surface.PLASTER, color) # a ring of shells holds the roof up
	model.lathe(Vector3(slip.x, top, slip.z), PackedVector2Array([Vector2(thick * 0.86, 0.0), Vector2(thick * 1.0, thick * 0.1), Vector2(thick * 0.92, thick * 0.2), Vector2(thick * 1.4, thick * 0.8)]), 20)
	for i in 8:
		var out := Vector3(cos(TAU * i / 8.0), 0.0, sin(TAU * i / 8.0))
		model.ball(Vector3(slip.x, top + thick * 0.5, slip.z) + out * thick * 1.12, Vector3.ONE * thick * 0.62, 8)
	model.box(Vector3(slip.x, top + thick * 0.95, slip.z), Vector3(thick * 3.1, thick * 0.34, thick * 3.1), 0.03)


## One piece of a column, with grooves down it.
static func _drum(model: MeshMaker, foot: Vector3, tall: float, thick: float, snapped: bool) -> void:
	const FLUTES := 14
	var rows: Array[PackedVector3Array] = []
	for share: float in [1.0, 0.94, 0.06, 0.0]:
		var row := PackedVector3Array()
		for i in FLUTES * 2 + 1:
			var angle := -TAU * i / (FLUTES * 2.0)
			var out := thick * (1.0 if i % 2 == 0 else 0.9) * (0.96 if share in [0.0, 1.0] else 1.0)
			var drop := thick * (0.5 + 0.5 * sin(angle * 2.0 + foot.x * 9.0)) * 0.8 if snapped and share > 0.5 else 0.0
			row.append(foot + Vector3(cos(angle) * out, tall * share - drop, sin(angle) * out))
		rows.append(row)
	model.shell(rows)
	var cap := PackedVector3Array(rows[0])
	var middle := Vector3.ZERO
	for i in cap.size() - 1:
		middle += cap[i] / (cap.size() - 1)
	for i in cap.size() - 1:
		model.triangle(middle, cap[i], cap[i + 1], Vector3.UP)


## A scallop shell that stands up with its back against something, facing +Z.
static func shell(model: MeshMaker, size: float, color := Color("d9b7a3"), deep := 0.28) -> void:
	const RIBS := 11
	const STEPS := 6 # across each rib
	var bands := model.paint_by
	model.paint_by = func(point: Vector3) -> Color:
		var out := Vector2(point.x, point.y).length() / size
		return Color.WHITE.lerp(Color(1.25, 1.2, 1.12), smoothstep(-0.2, 0.9, sin(out * 15.0))).lerp(Color(0.66, 0.5, 0.48), smoothstep(0.55, 0.0, out))
	model.use(Surface.HORN, color)
	var rows: Array[PackedVector3Array] = []
	for i in 9:
		var out := float(i) / 8.0
		var row := PackedVector3Array()
		for j in RIBS * STEPS + 1:
			var angle := lerpf(-1.28, 1.28, float(j) / (RIBS * STEPS))
			var ridge := sqrt(absf(sin(PI * j / STEPS)))
			var rib := 0.06 * ridge * out
			var long := out * (0.94 + 0.07 * ridge) * (1.0 - 0.06 * absf(angle))
			row.append(Vector3(sin(angle) * long, cos(angle) * long, rib + deep * (1.0 - out) * out * -2.2 - deep * 0.1 * absf(angle)) * size)
		rows.append(row)
	model.slab(rows, 0.03 * size)
	model.paint_by = bands
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(0.14 * side, 0.03, 0.0) * size, Vector3(0.2, 0.15, 0.08) * size, 0.02 * size)


## A pearl that gives light, in a clam on a short column. The light goes `high` + 0.25 m up.
static func pearl_lamp(model: MeshMaker, high := 1.3, tint := Coral.GLOW) -> void:
	column(model, high, 0.24, true)
	var before := model.place
	for side: float in [0.0, PI]:
		model.place = before * Transform3D(Basis(Vector3.UP, side) * Basis(Vector3.RIGHT, 1.05), Vector3(0.0, high - 0.02, 0.0))
		shell(model, 0.42, Color("c9a99a"), 0.34)
	model.place = before
	model.glow = 0.42
	model.use(Surface.GEM, PEARL.lerp(tint, 0.55)).ball(Vector3(0.0, high + 0.2, 0.0), Vector3.ONE * 0.36, 14)
	model.glow = 0.0


## The same, in a shell on a wall behind it. The light goes 0.2 m up and 0.4 m out.
static func pearl_sconce(model: MeshMaker, tint := Coral.GLOW) -> void:
	shell(model, 0.62, Color("c9a99a"), 0.3)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.RIGHT, 1.25), Vector3(0.0, 0.0, 0.05))
	shell(model, 0.42, Color("c9a99a"), 0.34)
	model.place = before
	model.glow = 0.42
	model.use(Surface.GEM, PEARL.lerp(tint, 0.55)).ball(Vector3(0.0, 0.16, 0.25), Vector3.ONE * 0.27, 13)
	model.glow = 0.0


# --- Along the walls ------------------------------------------------------------------

## A great shell with a basin of pearls in front of it.
static func niche(model: MeshMaker) -> void:
	var random := model.random
	var before := model.place
	model.use(Surface.PLASTER, MARBLE.darkened(0.08))
	model.box(Vector3(0.0, 0.3, 0.45), Vector3(2.7, 0.7, 0.9), 0.05)
	model.place = before * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.62, 0.16))
	shell(model, 1.55)
	model.place = before
	for side: float in [-1.0, 1.0]:
		model.place = before * Transform3D(Basis.IDENTITY, Vector3(side * 1.25, 0.0, 0.85))
		column(model, 1.25 if side > 0.0 else 0.8, 0.2, true)
	model.place = before
	model.use(Surface.PLASTER, MARBLE).lathe(Vector3(0.0, 0.62, 0.72), PackedVector2Array([Vector2(0.16, 0.0), Vector2(0.2, 0.2), Vector2(0.52, 0.42), Vector2(0.56, 0.47), Vector2(0.5, 0.47), Vector2(0.0, 0.3)]), 22)
	for i in 12:
		var out := Vector2.from_angle(i * 2.4) * 0.36 * sqrt(i / 12.0)
		model.glow = 0.15
		model.use(Surface.GEM, PEARL.darkened(random.randf() * 0.15)).ball(Vector3(out.x, 1.1 + 0.05 * (1.0 - out.length()), 0.72 + out.y), Vector3.ONE * random.randf_range(0.09, 0.15), 9)
	model.glow = 0.0


## A column that fell a long time ago, and the stump it left.
static func fallen(model: MeshMaker) -> void:
	var random := model.random
	var before := model.place
	model.place = before * Transform3D(Basis.IDENTITY, Vector3(-1.5, 0.0, 0.8))
	column(model, 1.3, 0.42, true)
	var x := -0.55
	for i in 3:
		var tall := random.randf_range(0.75, 0.95)
		model.place = before * Transform3D(Basis(Vector3.UP, random.randf_range(-0.16, 0.16)) * Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.UP, random.randf() * TAU), Vector3(x, 0.36, 0.85 + random.randf_range(-0.1, 0.15)))
		model.use(Surface.PLASTER, MARBLE.darkened(0.1 + random.randf() * 0.1))
		_drum(model, Vector3.ZERO, tall, 0.38 - 0.02 * i, i == 0)
		model.triangle(Vector3.ZERO, Vector3.RIGHT * 0.01, Vector3.BACK * 0.01, Vector3.DOWN)
		x += tall + random.randf_range(0.08, 0.2)
	model.place = before
	for part: Array in [[Vector3(-1.05, 0.0, 1.35), Coral.Kind.BRAIN, 0.7], [Vector3(0.2, 0.68, 0.85), Coral.Kind.ANTLERS, 0.6], [Vector3(1.3, 0.0, 1.35), Coral.Kind.ANEMONE, 0.6], [Vector3(0.9, 0.62, 0.8), Coral.Kind.FAN, 0.65]]:
		Coral.grow(model, part[1], Transform3D(Basis(Vector3.UP, random.randf() * 0.8), part[0]), part[2], Coral.COLORS[random.randi() % Coral.COLORS.size()])


## A tall jar with two handles and a pointed foot.
static func amphora(model: MeshMaker, size := 1.0, color := Color("a8705a")) -> void:
	model.use(Surface.PLASTER, color)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.07, 0.05), Vector2(0.18, 0.26), Vector2(0.25, 0.5), Vector2(0.24, 0.66), Vector2(0.13, 0.82), Vector2(0.085, 0.9), Vector2(0.08, 1.02), Vector2(0.12, 1.07), Vector2(0.12, 1.11), Vector2(0.075, 1.11), Vector2(0.06, 0.95), Vector2(0.0, 0.94)].map(func(step: Vector2) -> Vector2: return step * size)), 18)
	for side: float in [-1.0, 1.0]:
		model.tube(PackedVector3Array([Vector3(side * 0.08, 1.0, 0.0) * size, Vector3(side * 0.2, 1.01, 0.0) * size, Vector3(side * 0.24, 0.88, 0.0) * size, Vector3(side * 0.2, 0.7, 0.0) * size]), Fittings._same(0.022 * size, 4), 6)
	model.use(Surface.PLASTER, color.darkened(0.55))
	for y: float in [0.42, 0.6]:
		model.lathe(Vector3(0.0, y * size, 0.0), PackedVector2Array([Vector2(0.236, 0.0) * size, Vector2(0.256, 0.01) * size, Vector2(0.256, 0.035) * size, Vector2(0.24, 0.045) * size]), 18)


## Jars of wine for the King's table, some of them in a rack.
static func amphorae(model: MeshMaker) -> void:
	var random := model.random
	var before := model.place
	model.use(Surface.WOOD, Fittings.BLACK_WOOD.lightened(0.15))
	for y: float in [0.3, 0.72]:
		model.box(Vector3(0.0, y, 0.95), Vector3(2.5, 0.09, 0.07), 0.012)
		model.box(Vector3(0.0, y, 0.25), Vector3(2.5, 0.09, 0.07), 0.012)
	for x: float in [-1.22, 1.22]:
		for z: float in [0.25, 0.95]:
			model.box(Vector3(x, 0.42, z), Vector3(0.09, 0.95, 0.09), 0.012)
	for i in 4:
		if i == 2 and random.randf() < 0.5:
			continue
		model.place = before * Transform3D(Basis(Vector3.BACK, random.randf_range(-0.09, 0.09)) * Basis(Vector3.RIGHT, random.randf_range(-0.05, 0.05)), Vector3(-0.92 + i * 0.61, 0.0, 0.6))
		amphora(model, random.randf_range(0.95, 1.1), Color("a8705a").lerp(Color("8f8672"), random.randf()))
	model.place = before * Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, 1.48), Vector3(0.7, 0.22, 1.4))
	amphora(model, 0.95, Color("9a6a58"))
	model.place = before
	Coral.grow(model, Coral.Kind.TUBES, Transform3D(Basis.IDENTITY, Vector3(-0.95, 0.0, 1.35)), 0.55, Coral.PURPLE)


## Nobody cleared away after the last feast.
static func table(model: MeshMaker) -> void:
	var random := model.random
	var before := model.place
	model.use(Surface.PLASTER, MARBLE).box(Vector3(0.0, 0.86, 0.85), Vector3(2.9, 0.14, 1.15), 0.03)
	for x: float in [-1.05, 1.05]:
		model.use(Surface.PLASTER, MARBLE.darkened(0.1)).box(Vector3(x, 0.4, 0.85), Vector3(0.26, 0.86, 0.85), 0.05)
		model.box(Vector3(x, 0.05, 0.85), Vector3(0.42, 0.14, 1.0), 0.03)
	for i in 5:
		var spot := Vector3(-1.2 + i * 0.58, 0.93, 0.85 + (0.3 if i % 2 else -0.22))
		model.place = before * Transform3D(Basis.IDENTITY, spot)
		model.use(Surface.POLISHED, BRONZE).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.12, 0.0), Vector2(0.21, 0.035), Vector2(0.2, 0.045), Vector2(0.0, 0.015)]), 18)
		if random.randf() < 0.7:
			var is_over := random.randf() < 0.4
			model.place = before * Transform3D(Basis(Vector3.UP, random.randf() * TAU) * (Basis(Vector3.RIGHT, 1.45) if is_over else Basis.IDENTITY), spot + Vector3(0.3, 0.06 if is_over else 0.0, 0.0))
			Riches.goblet(model)
	model.place = before
	Coral.grow(model, Coral.Kind.ANTLERS, Transform3D(Basis.IDENTITY, Vector3(0.1, 0.92, 0.75)), 0.62, Coral.PINK)
	Coral.grow(model, Coral.Kind.ANEMONE, Transform3D(Basis.IDENTITY, Vector3(1.2, 0.92, 0.6)), 0.4, Coral.ORANGE)
	Coral.grow(model, Coral.Kind.STAR, Transform3D(Basis.IDENTITY, Vector3(-0.6, 0.93, 1.15)), 0.35, Coral.RED)


## A seahorse, carved by somebody who'd met one.
static func seahorse(model: MeshMaker) -> void:
	var before := model.place
	model.use(Surface.PLASTER, MARBLE.darkened(0.08))
	model.box(Vector3(0.0, 0.2, 0.8), Vector3(1.3, 0.5, 1.2), 0.05)
	model.box(Vector3(0.0, 0.52, 0.8), Vector3(1.0, 0.2, 0.95), 0.04)
	model.place = before * Transform3D(Basis(Vector3.UP, model.random.randf_range(-0.5, 0.5)), Vector3(0.0, 0.62, 0.75))
	model.use(Surface.PLASTER, MARBLE)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for step: Array in [[0.32, 0.34, 0.03], [0.14, 0.4, 0.05], [0.08, 0.24, 0.065], [0.24, 0.1, 0.08], [0.46, 0.14, 0.1], [0.5, 0.4, 0.125], [0.3, 0.72, 0.17], [0.12, 1.05, 0.25], [0.12, 1.36, 0.27], [0.02, 1.64, 0.2], [-0.12, 1.84, 0.15], [-0.16, 2.02, 0.13]]:
		path.append(Vector3(0.0, step[1], -step[0] + 0.3))
		radii.append(step[2])
	model.tube(path, radii, 12)
	for i in range(4, 11): # rings of bone round it
		var on := (path[i + 1] - path[i - 1]).normalized()
		model.spar(path[i] - on * 0.035, path[i] + on * 0.035, radii[i] * 1.12, radii[i] * 1.12, 8)
	model.ball(Vector3(0.0, 2.1, 0.5), Vector3(0.27, 0.34, 0.4), 12)
	model.tube(PackedVector3Array([Vector3(0.0, 2.06, 0.6), Vector3(0.0, 1.95, 0.86), Vector3(0.0, 1.9, 0.98)]), PackedFloat32Array([0.1, 0.058, 0.075]), 9)
	for i in 5: # a crown
		model.spar(Vector3(0.0, 2.2, 0.5 - i * 0.05), Vector3((i - 2) * 0.06, 2.42, 0.48 - i * 0.07), 0.04, 0.008, 6)
	var fin: Array[PackedVector3Array] = []
	for i in 7:
		var up := i / 6.0
		fin.append(PackedVector3Array([Vector3(0.0, 0.95 + up * 0.55, -0.02 - 0.05 * up), Vector3(0.0, 0.95 + up * 0.6, -0.02 - 0.34 * sin(PI * (0.15 + up * 0.7)))]))
	model.slab(fin, 0.05)
	model.glow = 0.3
	for side: float in [-1.0, 1.0]:
		model.use(Surface.GEM, Coral.GLOW).ball(Vector3(side * 0.125, 2.13, 0.58), Vector3.ONE * 0.075, 8)
	model.glow = 0.0
	model.place = before
	Coral.grow(model, Coral.Kind.BARNACLES, Coral.on(Vector3(0.4, 0.3, 1.41), Vector3.BACK), 0.6, Color.WHITE)
	Coral.grow(model, Coral.Kind.ANTLERS, Transform3D(Basis.IDENTITY, Vector3(-0.6, 0.0, 1.3)), 0.6, Coral.RED)


## The King's own colours, with his trident on them.
static func hangings(model: MeshMaker) -> void:
	model.use(Surface.POLISHED, BRONZE).spar(Vector3(-1.0, 4.2, 0.35), Vector3(1.0, 4.2, 0.35), 0.035, 0.035, 8)
	for side: float in [-1.0, 1.0]:
		model.ball(Vector3(side * 1.02, 4.2, 0.35), Vector3.ONE * 0.14, 8)
		model.spar(Vector3(side * 0.8, 4.2, 0.35), Vector3(side * 0.8, 4.2, -0.1), 0.022, 0.022, 6)
	const SILK := Color("2c6b6f")
	Buildings.cloth(model, Vector3(-0.85, 4.2, 0.36), Vector3(1.7, 0.0, 0.0), Vector3(0.0, -2.9, 0.1), SILK, 0.06)
	for x: float in [-0.85, 0.75]:
		Buildings.cloth(model, Vector3(x, 4.18, 0.375), Vector3(0.1, 0.0, 0.0), Vector3(0.0, -2.85, 0.1), Color("c9ab5e"), 0.06)
	model.use(Surface.POLISHED, Color("c9ab5e"))
	var before := model.place
	model.place = before * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.3)), Vector3(0.0, 1.9, 0.44))
	trident(model, 1.9, 0.035)
	model.place = before


## Stands on its end, with the points up.
static func trident(model: MeshMaker, high: float, thick: float) -> void:
	model.spar(Vector3.ZERO, Vector3.UP * high * 0.98, thick, thick * 0.9, 9)
	var wide := high * 0.17
	var fork := high * 0.7
	model.ball(Vector3.UP * fork, Vector3.ONE * thick * 3.4, 10)
	for side: float in [-1.0, 1.0]:
		model.tube(PackedVector3Array([Vector3(0.0, fork, 0.0), Vector3(side * wide * 0.6, fork + high * 0.015, 0.0), Vector3(side * wide, fork + high * 0.075, 0.0), Vector3(side * wide * 1.02, high * 0.9, 0.0)]), PackedFloat32Array([thick * 0.9, thick * 0.9, thick * 0.9, thick * 0.75]), 8)
	for x: float in [-wide * 1.02, 0.0, wide * 1.02]:
		var tip := high * (1.0 if x != 0.0 else 1.08)
		model.spar(Vector3(x, tip - high * 0.13, 0.0), Vector3(x, tip, 0.0), thick * 2.0, 0.003, 4)


## A huge bronze one, for people to bow to.
static func monument(model: MeshMaker) -> void:
	var before := model.place
	model.use(Surface.PLASTER, MARBLE.darkened(0.08))
	model.lathe(Vector3(0.0, -0.05, 0.8), PackedVector2Array([Vector2(0.85, 0.0), Vector2(0.85, 0.3), Vector2(0.7, 0.34), Vector2(0.66, 0.6), Vector2(0.5, 0.68), Vector2(0.0, 0.7)]), 24)
	model.place = before * Transform3D(Basis(Vector3.BACK, 0.07), Vector3(0.0, 0.5, 0.8))
	model.use(Surface.POLISHED, BRONZE)
	trident(model, 2.9, 0.07)
	model.place = before
	Coral.grow(model, Coral.Kind.ANTLERS, Coral.on(Vector3(0.5, 0.5, 1.1), Vector3(0.3, 1.0, 0.4)), 0.7, Coral.PINK)
	Coral.grow(model, Coral.Kind.FINGERS, Transform3D(Basis.IDENTITY, Vector3(-0.8, 0.0, 1.3)), 0.6, Coral.YELLOW)
	Coral.grow(model, Coral.Kind.BRAIN, Transform3D(Basis.IDENTITY, Vector3(0.85, 0.0, 1.2)), 0.6, Coral.TEAL)


# --- Round the openings ---------------------------------------------------------------

## Marble ribs over a tunnel.
static func arch(model: MeshMaker) -> void:
	var random := model.random
	var before := model.place
	for side: float in [-1.0, 1.0]:
		model.place = before * Transform3D(Basis.IDENTITY, Vector3(side * 1.78, -0.05, 0.0))
		column(model, 2.05, 0.2)
	for i in 9:
		var angle := PI * (i + 0.5) / 9.0
		model.place = before * Transform3D(Basis(Vector3.BACK, angle - PI * 0.5), Vector3(cos(angle) * 1.82, 2.0 + sin(angle) * 1.82, 0.0))
		model.use(Surface.PLASTER, MARBLE.darkened(random.randf() * 0.16)).box(Vector3.ZERO, Vector3(0.7, 0.42, 0.5), 0.03)
	model.place = before * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.55, 0.26))
	shell(model, 0.5)
	model.place = before
	for i in 3:
		var angle := random.randf_range(0.1, PI - 0.1)
		Coral.grow(model, Coral.CLUMP[random.randi() % Coral.CLUMP.size()], Coral.on(Vector3(cos(angle) * 1.65, 2.0 + sin(angle) * 1.65, 0.25), Vector3(-cos(angle) * 0.4, 0.5, 1.0), random.randf() * TAU), 0.3, Coral.COLORS[random.randi() % Coral.COLORS.size()])


static func doorway(model: MeshMaker) -> void:
	var random := model.random
	var before := model.place
	for side: float in [-1.0, 1.0]:
		model.place = before
		model.use(Surface.PLASTER, MARBLE.darkened(0.14))
		for i in 5: # the wall behind the columns
			model.box(Vector3(side * 2.35, 0.25 + i * 0.62, -0.1), Vector3(1.15, 0.6, 0.95), 0.03)
		model.place = before * Transform3D(Basis.IDENTITY, Vector3(side * 2.05, -0.05, 0.42))
		column(model, 2.75, 0.3)
	model.place = before
	const WEDGES := 13
	for i in WEDGES:
		var angle := PI * (i + 0.5) / WEDGES
		var here := Vector3(cos(angle) * 1.72, 2.42 + sin(angle) * 1.45, 0.0)
		var out := Vector3(cos(angle) * 1.45, sin(angle) * 1.72, 0.0).normalized()
		var tall := 0.86 + 0.06 * (i % 2)
		model.place = before * Transform3D(Basis(Vector3.BACK, out.angle_to(Vector3.UP) * (-1.0 if out.x > 0.0 else 1.0)), here + out * tall * 0.5)
		model.use(Surface.PLASTER, MARBLE.darkened(random.randf() * 0.16)).box(Vector3.ZERO, Vector3(0.5, tall, 1.1), 0.035)
	model.place = before * Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0.0, 3.55, 0.6))
	shell(model, 1.15, Color("dcb8a4"), 0.3)
	model.place = before
	model.use(Surface.POLISHED, BRONZE)
	var band := PackedVector3Array()
	for i in 21:
		var angle := PI * i / 20.0
		band.append(Vector3(cos(angle) * 2.06, 2.42 + sin(angle) * 1.8, 0.58))
	model.tube(band, Fittings._same(0.045, 21), 7)
	for side: float in [-1.0, 1.0]:
		for part: Array in [[Vector3(side * 2.55, 0.0, 0.75), Coral.Kind.ANTLERS, 0.75], [Vector3(side * 1.9, 3.5, 0.55), Coral.Kind.FAN, 0.8], [Vector3(side * 2.45, 2.95, 0.5), Coral.Kind.TUBES, 0.55], [Vector3(side * 2.75, 1.5, 0.4), Coral.Kind.BRAIN, 0.7]]:
			Coral.grow(model, part[1], Coral.on(part[0], Vector3(side * 0.25, 1.0, 0.45), random.randf()), part[2], Coral.COLORS[random.randi() % Coral.COLORS.size()])


## Holds the roof up in the King's own rooms, with coral climbing up it.
static func pillar(model: MeshMaker, top: float) -> void:
	var random := model.random
	column(model, top, 0.5)
	for i in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.1 + random.randf() * 0.6)
		var spot := out * 0.48 + Vector3.UP * (0.5 + pow(random.randf(), 1.6) * (top - 1.6))
		Coral.grow(model, Coral.CLUMP[random.randi() % Coral.CLUMP.size()], Coral.on(spot, out.lerp(Vector3.UP, 0.35), random.randf() * TAU), random.randf_range(0.35, 0.6), Coral.COLORS[random.randi() % Coral.COLORS.size()])
	for i in 2:
		var out := Vector3.RIGHT.rotated(Vector3.UP, random.randf() * TAU)
		Coral.grow(model, Coral.Kind.ANTLERS, Transform3D(Basis.IDENTITY, out * 0.95), 0.5, Coral.PINK)


## A ring of pearls that hangs from the ceiling. `top` is how high its chains go.
static func chandelier(model: MeshMaker, tint: Color, top := 3.0) -> void:
	model.use(Surface.POLISHED, BRONZE)
	var rim := PackedVector3Array()
	for i in 25:
		rim.append(Vector3(cos(TAU * i / 24.0), 0.0, sin(TAU * i / 24.0)) * 1.05)
	model.tube(rim, Fittings._same(0.05, 25), 8, false)
	var before := model.place
	for i in 6:
		var out := Vector3(cos(TAU * i / 6.0), 0.0, sin(TAU * i / 6.0))
		model.place = before * Transform3D(Basis(Vector3.UP, -TAU * i / 6.0 + PI * 0.5) * Basis(Vector3.RIGHT, 1.25), out * 1.05)
		shell(model, 0.3, Color("c9a99a"), 0.34)
		model.place = before
		model.glow = 0.45
		model.use(Surface.GEM, PEARL.lerp(tint, 0.55)).ball(out * 1.2 + Vector3.UP * 0.14, Vector3.ONE * 0.2, 10)
		model.glow = 0.0
		if i % 2 == 0:
			Fittings.chain(model, out * 1.05, Vector3(0.0, 1.2, 0.0), 0.12, 0.0, BRONZE)
	Fittings.chain(model, Vector3(0.0, 1.2, 0.0), Vector3(0.0, top, 0.0), 0.2, 0.0, BRONZE)
