@tool
class_name Coral
## Coral, seaweed and the other things that grow on whatever's been under water for long enough. They all stand on
## the spot you give them and grow along its Y axis, about a metre high if `size` is 1.

enum Kind { ANTLERS, FAN, BRAIN, TABLE, TUBES, ANEMONE, FINGERS, WEED, STAR, BARNACLES }

const RED := Color("d8604e")
const ORANGE := Color("e38a4f")
const PINK := Color("cf5f86")
const PURPLE := Color("8a62b0")
const YELLOW := Color("e2bd58")
const TEAL := Color("55aa9a")
const PALE := Color("eadfce")
const BLUE := Color("4b86bd")
const COLORS: Array[Color] = [RED, ORANGE, PINK, PURPLE, YELLOW, TEAL, PALE, BLUE]
const WEEDS: Array[Color] = [Color("4f6b35"), Color("6d6a2e"), Color("35604a"), Color("7a5a33")]
const GLOW := Color("54e6d8") # tips that shine in the dark

## What grows in a clump, and how big each is next to the others. The first ones are the most common.
const CLUMP: Array[Kind] = [Kind.ANTLERS, Kind.BRAIN, Kind.TUBES, Kind.FAN, Kind.FINGERS, Kind.ANTLERS, Kind.TABLE, Kind.ANEMONE]


## `shine` is how much its tips glow, from 0 to 1.
static func grow(model: MeshMaker, kind: Kind, where: Transform3D, size: float, color: Color, shine := 0.0) -> void:
	var before := model.place
	var glow := model.glow
	model.place = before * where * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	match kind:
		Kind.ANTLERS: _antlers(model, color, shine)
		Kind.FAN: _fan(model, color, shine)
		Kind.BRAIN: _brain(model, color, shine)
		Kind.TABLE: _table(model, color, shine)
		Kind.TUBES: _tubes(model, color, shine)
		Kind.ANEMONE: _anemone(model, color, shine)
		Kind.FINGERS: _fingers(model, color, shine)
		Kind.WEED: _weed(model, color)
		Kind.STAR: _star(model, color)
		Kind.BARNACLES: _barnacles(model)
	model.place = before
	model.glow = glow


## Standing on something that faces `out`, turned round by `turn`.
static func on(spot: Vector3, out: Vector3, turn := 0.0) -> Transform3D:
	out = out.normalized()
	var side := out.cross(Vector3.FORWARD if absf(out.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(side, out, side.cross(out)) * Basis(Vector3.UP, turn), spot)


## A few different kinds next to each other. `reach` is how far they spread.
static func clump(model: MeshMaker, where: Transform3D, size: float, reach: float, count: int, shine := 0.0, colors := COLORS, is_simple := false) -> void:
	var luck := model.random
	for i in count:
		var out := Vector2.from_angle(luck.randf() * TAU) * reach * sqrt((i + 0.3) / count)
		var kind: Kind = CLUMP[mini(int(luck.randf() * luck.randf_range(0.6, 1.0) * CLUMP.size()), CLUMP.size() - 1)]
		var lean := Basis(Vector3(out.y, 0.0, -out.x).normalized(), -0.25 * out.length() / maxf(reach, 0.01))
		(simple if is_simple else grow).call(model, kind, where * Transform3D(lean * Basis(Vector3.UP, luck.randf() * TAU), Vector3(out.x, -0.03 * size, out.y)),
				size * luck.randf_range(0.55, 1.1) * (1.0 if i == 0 else 0.75), colors[luck.randi() % colors.size()], shine)


## The same as grow(), for coral that nobody gets close to. It takes a fifth of the work to draw.
static func simple(model: MeshMaker, kind: Kind, where: Transform3D, size: float, color: Color, shine := 0.0) -> void:
	var luck := model.random
	var before := model.place
	model.place = before * where * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	model.glow = shine * 0.12
	match kind:
		Kind.ANTLERS:
			for i in 4:
				var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + luck.randf() * 0.5) / 4.0)
				var fork := (Vector3.UP * luck.randf_range(0.7, 1.0) + out * luck.randf_range(0.4, 0.9)) * 0.42
				model.use(Surface.BONE, color).tube(PackedVector3Array([Vector3.ZERO, fork]), PackedFloat32Array([0.055, 0.042]), 4, false)
				for side: float in [-0.8, 0.0, 0.8]:
					var way := fork.normalized().rotated(out.cross(Vector3.UP).rotated(Vector3.UP, side * 2.0).normalized(), side)
					model.use(Surface.BONE, color.lightened(0.16)).tube(PackedVector3Array([fork, fork + way * luck.randf_range(0.25, 0.45)]), PackedFloat32Array([0.038, 0.016]), 3, false)
		Kind.FAN: _fan(model, color, 0.0, 2)
		Kind.TABLE:
			model.use(Surface.BONE, color.darkened(0.25)).tube(PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.42, 0.0)]), PackedFloat32Array([0.1, 0.13]), 6, false)
			model.use(Surface.BONE, color).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.1, 0.38), Vector2(0.55, 0.47), Vector2(0.63, 0.53), Vector2(0.55, 0.55), Vector2(0.0, 0.51)]), 14)
		Kind.TUBES, Kind.FINGERS:
			for i in 5:
				var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.15 * sqrt(i)
				model.place = before * where * Transform3D(Basis.from_scale(Vector3.ONE * size) * Basis(Vector3(out.z, 0.0, -out.x).normalized() if i else Vector3.RIGHT, -0.35 if i else 0.0), out * size)
				var high := luck.randf_range(0.4, 0.95) * (1.0 - 0.07 * i)
				var wide := 0.1 if kind == Kind.TUBES else 0.07
				model.use(Surface.BONE, color.lightened(0.05 * (i % 3))).lathe(Vector3.ZERO, PackedVector2Array([Vector2(wide * 0.75, -0.05), Vector2(wide, high * 0.9), Vector2(wide * 0.85, high), Vector2(0.0, high * (0.85 if kind == Kind.TUBES else 1.05))]), 7)
		_: model.use(Surface.BONE, color).ball(Vector3(0.0, 0.08, 0.0), Vector3(0.84, 0.66, 0.84), 12, 0.1)
	model.glow = 0.0
	model.place = before


## The end of a branch, which is paler. There are so many that each one has to be simple.
static func _tip(model: MeshMaker, at: Vector3, way: Vector3, wide: float, color: Color, shine: float) -> void:
	model.glow = shine
	model.use(Surface.PLAIN if shine > 0.0 else Surface.BONE, GLOW if shine > 0.0 else color.lightened(0.38))
	model.tube(PackedVector3Array([at, at + way * wide * 0.55]), PackedFloat32Array([wide * 0.5, wide * 0.3]), 5)
	model.glow = 0.0
	model.use(Surface.BONE, color)


## Staghorn coral: branches that keep forking.
static func _antlers(model: MeshMaker, color: Color, shine: float) -> void:
	var luck := model.random
	model.use(Surface.BONE, color)
	var trunks := luck.randi_range(3, 5)
	for i in trunks:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + luck.randf() * 0.6) / trunks)
		_branch(model, out * 0.05, (Vector3.UP + out * luck.randf_range(0.35, 1.0)).normalized(), 0.36, 0.05, 2, color, shine)
	model.ball(Vector3.ZERO, Vector3(0.24, 0.14, 0.24), 9, 0.2)


static func _branch(model: MeshMaker, from: Vector3, way: Vector3, length: float, thick: float, forks: int, color: Color, shine: float) -> void:
	var luck := model.random
	var bend := Vector3(luck.randf_range(-1.0, 1.0), luck.randf_range(0.2, 1.0), luck.randf_range(-1.0, 1.0)) * length * 0.22
	var to := from + way * length + bend
	if forks == 0:
		model.tube(PackedVector3Array([from, to]), PackedFloat32Array([thick, thick * 0.7]), 5, false)
	else:
		model.tube(PackedVector3Array([from, from + way * length * 0.5 + bend * 0.2, to]), PackedFloat32Array([thick, thick * 0.86, thick * 0.7]), 5, false)
	if forks == 0:
		_tip(model, to, (to - from).normalized(), thick * 1.4, color, shine)
		return
	var on := (to - from).normalized()
	var side := on.cross(Vector3.UP if absf(on.y) < 0.9 else Vector3.RIGHT).normalized().rotated(on, luck.randf() * TAU)
	for i in 2 + int(luck.randf() < 0.45):
		var out := side.rotated(on, TAU * i / 3.0 + luck.randf_range(-0.4, 0.4))
		_branch(model, to, (on + out * luck.randf_range(0.45, 0.95) + Vector3.UP * 0.2).normalized(), length * luck.randf_range(0.6, 0.85), thick * 0.72, forks - 1, color, shine)


## Sea fans are as flat as a hand, and face the way the water comes from.
static func _fan(model: MeshMaker, color: Color, shine: float, forks := 4) -> void:
	model.use(Surface.BONE, color)
	model.ball(Vector3.ZERO, Vector3(0.2, 0.1, 0.16), 8, 0.2)
	for i in 4:
		_twig(model, Vector3.ZERO, PI * 0.5 + (i - 1.5) * 0.52, 0.24 if forks > 2 else 0.34, 0.024 if forks > 2 else 0.032, forks, color, shine)


static func _twig(model: MeshMaker, from: Vector3, angle: float, length: float, thick: float, forks: int, color: Color, shine: float) -> void:
	var luck := model.random
	var way := Vector3(cos(angle), sin(angle), 0.0)
	var to := from + way * length
	to.z = 0.1 * sin(to.x * 4.0) + luck.randf_range(-0.012, 0.012)
	model.tube(PackedVector3Array([from, to]), PackedFloat32Array([thick, thick * 0.78]), 4 if forks > 2 else 3, false)
	if forks == 0:
		if shine > 0.0 and luck.randf() < 0.3:
			_tip(model, to, way, 0.03, color, shine)
		return
	var spread := 0.36
	for side: float in [-1.0, 1.0]:
		_twig(model, to, angle + side * luck.randf_range(0.65, 1.0) * spread + (PI * 0.5 - angle) * 0.06, length * luck.randf_range(0.66, 0.84), thick * 0.74, forks - 1, color, shine)
	if forks >= 3: # and one straight on, so there are no gaps in the middle
		_twig(model, to, angle + luck.randf_range(-0.1, 0.1), length * 0.7, thick * 0.7, forks - 2, color, shine)


## A dome covered in winding grooves.
static func _brain(model: MeshMaker, color: Color, shine: float) -> void:
	const AROUND := 32
	const DOWN := 10
	var noise := FastNoiseLite.new()
	noise.seed = model.random.randi()
	noise.frequency = 0.5
	noise.fractal_octaves = 2
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	for i in DOWN + 1:
		var down := 0.62 * PI * i / DOWN
		for j in AROUND + 1:
			var turn := TAU * (j % AROUND) / AROUND
			var out := Vector3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn))
			var groove := 0.5 + 0.5 * sin(noise.get_noise_3dv(out * 2.2) * 34.0)
			var spot := out * (0.42 + 0.032 * groove + 0.05 * noise.get_noise_3dv(out * 1.3 + Vector3.ONE * 9.0))
			points.append(Vector3(spot.x, spot.y * 0.86 + 0.02, spot.z))
			normals.append(out)
			colors.append(color.darkened(0.5).lerp(color.lightened(0.14), groove))
	for i in DOWN:
		for j in AROUND:
			var a := i * (AROUND + 1) + j
			corners.append_array(PackedInt32Array([a, a + AROUND + 1, a + 1, a + 1, a + AROUND + 1, a + AROUND + 2]))
	model.glow = shine * 0.25
	model.use(Surface.BONE, Color.WHITE).net(points, normals, corners, colors)
	model.glow = 0.0


## Table coral spreads out flat to catch the light.
static func _table(model: MeshMaker, color: Color, shine: float) -> void:
	var luck := model.random
	var rim := FastNoiseLite.new()
	rim.seed = luck.randi()
	rim.frequency = 0.9
	model.use(Surface.BONE, color.darkened(0.25))
	model.tube(PackedVector3Array([Vector3(0.0, -0.05, 0.0), Vector3(0.03, 0.2, 0.0), Vector3(0.0, 0.42, 0.02)]), PackedFloat32Array([0.13, 0.075, 0.15]), 8, false)
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.0, 0.5), Vector2(0.5, 0.505), Vector2(0.92, 0.545), Vector2(1.0, 0.53), Vector2(0.9, 0.485), Vector2(0.45, 0.43), Vector2(0.1, 0.38)]:
		var row := PackedVector3Array()
		for j in 21:
			var out := Vector2.from_angle(-TAU * (j % 20) / 20.0)
			var wide := 0.62 * step.x * (1.0 + 0.3 * rim.get_noise_2dv(out * 1.4) * step.x)
			row.append(Vector3(out.x * wide, step.y + 0.03 * rim.get_noise_2dv(out * 3.0 + Vector2.ONE * 5.0) * step.x, out.y * wide))
		rows.append(row)
	model.use(Surface.BONE, color).shell(rows)
	for i in 24: # little knobs all over it
		var out := Vector2.from_angle(i * 2.4) * 0.53 * sqrt((i + 0.5) / 24.0)
		_tip(model, Vector3(out.x, 0.505, out.y), Vector3.UP, luck.randf_range(0.05, 0.085), color, shine if i % 5 == 0 else 0.0)


## Sponges like a set of chimneys.
static func _tubes(model: MeshMaker, color: Color, shine: float) -> void:
	var luck := model.random
	var count := luck.randi_range(4, 7)
	for i in count:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.13 * sqrt(i)
		var high := luck.randf_range(0.42, 1.0) * (1.0 - 0.06 * i)
		var wide := luck.randf_range(0.07, 0.11)
		var before := model.place
		model.place = before * Transform3D(Basis(Vector3(out.z, 0.0, -out.x).normalized() if i else Vector3.RIGHT, -0.2 if i else 0.05), out)
		model.use(Surface.BONE, color.lightened(0.05 * (i % 3))).lathe(Vector3.ZERO, PackedVector2Array([Vector2(wide * 0.72, -0.05), Vector2(wide * 0.85, high * 0.3), Vector2(wide * 1.06, high * 0.55),
				Vector2(wide * 0.96, high * 0.8), Vector2(wide * 1.16, high * 0.97), Vector2(wide * 1.08, high), Vector2(wide * 0.76, high * 0.97), Vector2(wide * 0.68, high * 0.78)]), 9)
		model.glow = shine * 0.7
		model.use(Surface.PLAIN, color.darkened(0.75) if shine == 0.0 else GLOW.darkened(0.25)).lathe(Vector3(0.0, high * 0.78, 0.0), PackedVector2Array([Vector2(wide * 0.68, 0.0), Vector2(0.0, 0.0)]), 9)
		model.glow = 0.0
		model.place = before


static func _anemone(model: MeshMaker, color: Color, shine: float) -> void:
	var luck := model.random
	model.use(Surface.LEATHER, color.darkened(0.3)).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.24, -0.04), Vector2(0.2, 0.1), Vector2(0.23, 0.24), Vector2(0.27, 0.28), Vector2(0.0, 0.25)]), 14)
	model.sway = 0.06
	for i in 24:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var from := out * 0.24 * sqrt((i + 1.0) / 24.0) + Vector3.UP * 0.25
		var lean := from.length() * 1.5
		var high := luck.randf_range(0.28, 0.42)
		var middle := from + Vector3.UP * high * 0.6 + out * lean * 0.3
		var tip := from + Vector3.UP * high * (1.0 - lean * 0.5) + out * (lean * 0.6 + luck.randf_range(-0.05, 0.05))
		model.use(Surface.LEATHER, color).tube(PackedVector3Array([from, middle, tip]), PackedFloat32Array([0.031, 0.026, 0.018]), 4, false)
		_tip(model, tip, (tip - middle).normalized(), 0.052, color, shine)
	model.sway = 0.0


static func _fingers(model: MeshMaker, color: Color, shine: float) -> void:
	var luck := model.random
	for i in luck.randi_range(5, 8):
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.11 * sqrt(i)
		var high := luck.randf_range(0.35, 0.95) * (1.0 - 0.07 * i)
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		var wide := luck.randf_range(0.055, 0.085)
		for j in 7:
			var up := j / 6.0
			path.append(out * (1.0 + 0.7 * up) + Vector3(0.02 * sin(j * 2.1 + i), up * high - 0.04, 0.02 * cos(j * 1.7 + i)))
			radii.append(wide * (1.0 + 0.16 * sin(j * 2.6 + i)) * (1.0 - 0.3 * up * up))
		model.use(Surface.BONE, color).tube(path, radii, 7, false)
		_tip(model, path[-1], (path[-1] - path[-2]).normalized(), radii[-1] * 2.0, color, shine if i % 2 == 0 else 0.0)


## Kelp. It moves with the water.
static func _weed(model: MeshMaker, color: Color) -> void:
	var luck := model.random
	model.along = Vector3.UP
	for i in luck.randi_range(5, 8):
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.07 * sqrt(i)
		var high := luck.randf_range(0.6, 1.1)
		var side := Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * PI)
		var lean := Vector3.FORWARD.rotated(Vector3.UP, luck.randf() * TAU) * luck.randf_range(0.05, 0.25)
		var rows: Array[PackedVector3Array] = []
		for j in 9:
			var up := 1.0 - j / 8.0
			var middle := out + lean * up * up + Vector3.UP * (up * high - 0.05) + side.cross(Vector3.UP) * 0.05 * sin(up * 9.0 + i)
			var wide := 0.055 * sin(PI * clampf(up * 0.86 + 0.12, 0.0, 1.0)) * (1.0 + 0.25 * sin(up * 23.0))
			rows.append(PackedVector3Array([middle - side * wide, middle, middle + side * wide]))
		model.sway = 0.1
		model.use(Surface.LEATHER, color.lightened(0.1 * (i % 3))).slab(rows, 0.006)
	model.sway = 0.0
	model.along = Vector3.ZERO


## A starfish, lying flat.
static func _star(model: MeshMaker, color: Color) -> void:
	model.use(Surface.BONE, color).ball(Vector3(0.0, 0.03, 0.0), Vector3(0.34, 0.16, 0.34), 10)
	for i in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		var side := out.cross(Vector3.UP)
		model.tube(PackedVector3Array([out * 0.08 + Vector3.UP * 0.03, out * 0.3 + side * 0.03 + Vector3.UP * 0.035, out * 0.52 + side * 0.09 + Vector3.UP * 0.015]), PackedFloat32Array([0.095, 0.07, 0.02]), 7)


static func _barnacles(model: MeshMaker) -> void:
	var luck := model.random
	for i in 9:
		var out := Vector2.from_angle(i * 2.4) * 0.3 * sqrt(i / 9.0)
		var wide := luck.randf_range(0.05, 0.1)
		model.use(Surface.BONE, Color("b9b3a4").darkened(luck.randf() * 0.2)).lathe(Vector3(out.x, -0.02, out.y), PackedVector2Array([Vector2(wide, 0.0), Vector2(wide * 0.62, wide * 0.95), Vector2(wide * 0.42, wide * 0.9)]), 6)
		model.use(Surface.PLAIN, Color("211d1b")).lathe(Vector3(out.x, wide * 0.8, out.y), PackedVector2Array([Vector2(wide * 0.46, 0.0), Vector2(0.0, 0.0)]), 6)
