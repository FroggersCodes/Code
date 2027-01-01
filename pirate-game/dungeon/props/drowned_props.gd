class_name DrownedProps
## What the sea's made of the things you'd find in any dungeon: bars, pots, lifts, and fish that go bang.

const DRIFTWOOD := Color("6a6a58")
const CONCH := Color("e0b79d")


# --- To smash -------------------------------------------------------------------------

## A tall pot with things growing on it.
static func urn(model: MeshMaker) -> void:
	PalaceProps.amphora(model, 0.95, Color("a8705a"))
	_crust(model, 0.24, 0.35, 3)


## A round one, with a shell for a lid.
static func jar(model: MeshMaker) -> void:
	model.use(Surface.PLASTER, Color("6f8a86"))
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.16, 0.0), Vector2(0.24, 0.07), Vector2(0.3, 0.2), Vector2(0.29, 0.34), Vector2(0.21, 0.46), Vector2(0.17, 0.49)]), 18)
	model.use(Surface.PLASTER, Color("4f6b6c"))
	for y: float in [0.16, 0.24, 0.32]: # stripes
		model.lathe(Vector3.UP * y, PackedVector2Array([Vector2(0.27, 0.0), Vector2(0.302, 0.01), Vector2(0.302, 0.03), Vector2(0.27, 0.04)]), 18)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.RIGHT, -1.45), Vector3(0.0, 0.52, 0.13))
	PalaceProps.shell(model, 0.24, Color("e0c3ae"), 0.3)
	model.place = before
	_crust(model, 0.27, 0.2, 2)


## Little things that have grown on a pot, `out` from its middle.
static func _crust(model: MeshMaker, out: float, high: float, count: int) -> void:
	for i in count:
		var way := Vector3.RIGHT.rotated(Vector3.UP, model.random.randf() * TAU)
		var kind: Coral.Kind = [Coral.Kind.BARNACLES, Coral.Kind.FINGERS, Coral.Kind.BRAIN][i % 3]
		Coral.grow(model, kind, Coral.on(way * (out - 0.02) + Vector3.UP * high * model.random.randf_range(0.5, 1.4), (way + Vector3.UP * 0.3).normalized(), 0.0), 0.16, Coral.COLORS[model.random.randi() % Coral.COLORS.size()])


## It's full of something that doesn't like being poked. Its middle is at the model's place, and it faces +Z.
static func puffer(model: MeshMaker) -> void:
	model.paint_by = func(point: Vector3) -> Color:
		var spot := 0.5 + 0.5 * sin(point.x * 31.0 + point.z * 17.0) * sin(point.z * 29.0 - point.y * 11.0)
		return Color(1.32, 1.5, 2.3) if point.y < -0.06 else Color.WHITE.darkened(0.55 * smoothstep(0.62, 0.8, spot))
	model.use(Surface.LEATHER, Color("c79a3c")).ball(Vector3.ZERO, Vector3(0.58, 0.54, 0.66), 20, 0.02)
	model.paint_by = Callable()
	for i in 46: # spines, evenly all round
		var y := 1.0 - 2.0 * (i + 0.5) / 46.0
		var around := i * 2.39996
		var out := Vector3(cos(around) * sqrt(1.0 - y * y), y, sin(around) * sqrt(1.0 - y * y))
		if out.z > 0.86:
			continue
		var at := out * Vector3(0.28, 0.26, 0.32)
		model.use(Surface.HORN, Color("e9dcb4")).tube(PackedVector3Array([at, at + out * 0.11]), PackedFloat32Array([0.014, 0.002]), 4, false)
	for side: float in [-1.0, 1.0]:
		model.use(Surface.GEM, Color("f4f0da")).ball(Vector3(side * 0.17, 0.11, 0.24), Vector3.ONE * 0.13, 10)
		model.use(Surface.GEM, Color("14161c")).ball(Vector3(side * 0.195, 0.12, 0.285), Vector3.ONE * 0.075, 8)
		model.use(Surface.LEATHER, Color("d8b75a")) # fins like little fans
		for i in 4:
			var a := Vector3(side * 0.27, 0.0, 0.02)
			var from := Vector3(side * 0.44, 0.14 - i * 0.075, -0.06 - 0.02 * i)
			model.triangle(a, from, from + Vector3(side * -0.01, -0.075, -0.02), Vector3.BACK)
			model.triangle(a, from + Vector3(side * -0.01, -0.075, -0.02), from, Vector3.FORWARD)
	model.use(Surface.LEATHER, Color("e8cfa0")).ball(Vector3(0.0, -0.01, 0.325), Vector3(0.14, 0.09, 0.06), 9)
	model.use(Surface.LEATHER, Color("5a2f2c")).ball(Vector3(0.0, -0.01, 0.35), Vector3(0.07, 0.03, 0.03), 7)
	model.use(Surface.LEATHER, Color("d8b75a"))
	for half: float in [-1.0, 1.0]:
		model.quad(Vector3(0.0, 0.0, -0.3), Vector3(0.0, half * 0.15, -0.5), Vector3(0.0, half * 0.05, -0.53), Vector3(0.0, 0.0, -0.4), Vector3.RIGHT)
		model.quad(Vector3(0.0, 0.0, -0.3), Vector3(0.0, 0.0, -0.4), Vector3(0.0, half * 0.05, -0.53), Vector3(0.0, half * 0.15, -0.5), Vector3.LEFT)


## A great conch on a heap of coral. Something in it keeps singing, and the drowned come when they hear it.
static func siren(model: MeshMaker) -> void:
	model.use(Surface.ROCK, ReefProps.ROCK.darkened(0.25)).ball(Vector3(0.0, 0.2, 0.0), Vector3(1.15, 1.0, 1.1), 14, 0.16)
	model.use(Surface.ROCK, ReefProps.ROCK.darkened(0.1)).ball(Vector3(0.05, 0.75, 0.0), Vector3(0.72, 0.9, 0.7), 12, 0.18)
	for i in 9:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 9.0 + model.random.randf() * 0.4)
		var high := model.random.randf_range(0.2, 1.0)
		var kind: Coral.Kind = Coral.CLUMP[i % Coral.CLUMP.size()]
		Coral.grow(model, kind, Coral.on(way * (0.52 - high * 0.18) + Vector3.UP * high, (way + Vector3.UP * 0.5).normalized(), 0.0), 0.34, Coral.COLORS[i % Coral.COLORS.size()])
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.RIGHT, -0.3) * Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 1.66, 0.0))
	conch(model, 0.95)
	model.place = before


## A shell about `size` metres across, with its mouth to the front and its point at the top.
static func conch(model: MeshMaker, size: float, color := CONCH) -> void:
	const TURNS := 4.5
	const STEPS := 66
	var path := PackedVector3Array()
	var thick := PackedFloat32Array()
	for i in STEPS + 1:
		var angle := TAU * TURNS * i / STEPS - PI * 0.5 - TAU * TURNS + PI
		var grown := exp(-0.145 * (TAU * TURNS) * (1.0 - float(i) / STEPS))
		path.append(Vector3(cos(angle) * 0.27 * grown, 0.72 - 0.8 * grown, sin(angle) * 0.27 * grown) * size)
		thick.append(maxf(0.255 * grown, 0.012) * size)
	model.paint_by = func(point: Vector3) -> Color: return Color.WHITE.darkened(0.34 * smoothstep(0.3, 0.9, 0.5 + 0.5 * sin(point.length() / size * 38.0)))
	model.use(Surface.HORN, color).tube(path, thick, 18)
	model.paint_by = Callable()
	for i in 7: # knobs along the last turn
		var at := path[STEPS - 4 - i * 2]
		var out := (at * Vector3(1.0, 0.0, 1.0)).normalized()
		var wide := thick[STEPS - 4 - i * 2]
		model.use(Surface.HORN, color.lightened(0.15)).tube(PackedVector3Array([at + (out + Vector3.UP * 0.5).normalized() * wide * 0.9, at + (out + Vector3.UP * 0.6).normalized() * wide * 1.5]), PackedFloat32Array([wide * 0.25, 0.01 * size]), 7)
	var end := path[STEPS]
	var way := (path[STEPS] - path[STEPS - 1]).normalized()
	var lip := model.place
	model.place = lip * Transform3D(Basis(Quaternion(Vector3.UP, way)), end)
	var flare := PackedVector2Array([Vector2(0.245, -0.1), Vector2(0.27, 0.02), Vector2(0.35, 0.12), Vector2(0.42, 0.15), Vector2(0.4, 0.17), Vector2(0.3, 0.12), Vector2(0.2, 0.02)])
	for i in flare.size():
		flare[i] *= size
	model.use(Surface.HORN, Color("f2a58e")).lathe(Vector3.ZERO, flare, 22)
	model.glow = 0.8
	model.use(Surface.PLAIN, Color("57ffc4")).ball(Vector3.UP * 0.02 * size, Vector3(0.44, 0.1, 0.44) * size, 14)
	model.glow = 0.0
	model.place = lip


# --- Ways through ---------------------------------------------------------------------

## The bars of a gate. They're bronze, and they've been down here long enough for things to live on them.
static func bars(model: MeshMaker) -> void:
	for i in 8:
		var x := (i - 3.5) * 0.47
		model.use(Surface.IRON, PalaceProps.BRONZE.darkened(0.1 + 0.08 * (i % 2)))
		model.spar(Vector3(x, 0.3, 0.0), Vector3(x, Gate.HIGH, 0.0), 0.05, 0.05, 9)
		model.spar(Vector3(x, 0.3, 0.0), Vector3(x, 0.0, 0.0), 0.075, 0.004, 5)
	for y: float in [0.5, 1.9, 3.3]:
		model.use(Surface.IRON, PalaceProps.BRONZE.darkened(0.25)).box(Vector3(0.0, y, 0.0), Vector3(Gate.WIDE, 0.12, 0.13), 0.02)
		for i in 7: # waves between the bars
			var x := (i - 3.0) * 0.47
			var hoop := PackedVector3Array()
			for j in 7:
				hoop.append(Vector3(x - 0.2 + 0.4 * j / 6.0, y + 0.06 + 0.24 * sin(PI * j / 6.0), 0.0))
			model.use(Surface.IRON, PalaceProps.BRONZE).tube(hoop, Fittings._same(0.022, 7), 6)
	for i in 14:
		var spot := Vector3((model.random.randi() % 8 - 3.5) * 0.47, model.random.randf_range(0.4, 3.7), 0.05)
		var kind: Coral.Kind = [Coral.Kind.BARNACLES, Coral.Kind.BARNACLES, Coral.Kind.FINGERS, Coral.Kind.ANTLERS, Coral.Kind.ANEMONE][i % 5]
		Coral.grow(model, kind, Coral.on(spot, Vector3(model.random.randf_range(-0.4, 0.4), 0.2, 1.0).normalized(), 0.0), model.random.randf_range(0.16, 0.3), Coral.COLORS[model.random.randi() % Coral.COLORS.size()])


## Lumps of coral rock that fill a tunnel, with light coming through the cracks.
static func weak_wall(model: MeshMaker) -> void:
	for row in 6:
		var high := 0.66
		var y := row * high * 0.92 + 0.28
		var count := 5 + row % 2
		for i in count:
			var x := (i - (count - 1) * 0.5) * 3.9 / count
			if absf(x) > 1.95:
				continue
			var tint := ReefProps.ROCK.darkened(0.28).lerp(Coral.COLORS[model.random.randi() % Coral.COLORS.size()], 0.07)
			model.use(Surface.ROCK, tint.darkened(model.random.randf() * 0.15))
			model.ball(Vector3(x + model.random.randf_range(-0.16, 0.16), y + model.random.randf_range(-0.1, 0.1), model.random.randf_range(-0.1, 0.12)), Vector3(4.1 / count, high, 0.8) * model.random.randf_range(0.95, 1.35), 10, 0.24)
	for i in 15:
		var spot := Vector3(model.random.randf_range(-1.6, 1.6), model.random.randf_range(0.5, 3.2), 0.33)
		Coral.grow(model, Coral.CLUMP[i % Coral.CLUMP.size()], Coral.on(spot, Vector3(0.0, 0.35, 1.0).normalized(), 0.0), model.random.randf_range(0.35, 0.62), Coral.COLORS[model.random.randi() % Coral.COLORS.size()])
	model.glow = 0.05
	model.use(Surface.PLAIN, Color("2f9f92")).box(Vector3(0.0, 1.8, -0.02), Vector3(3.8, 3.5, 0.05), 0.0)
	model.glow = 0.0


## A plate held up by barrels that want to go to the surface. Only an old rope keeps it here.
static func raft(model: MeshMaker) -> void:
	model.use(Surface.PLANKS, DRIFTWOOD)
	model.lathe(Vector3.UP * 0.02, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.86, 0.0), Vector2(0.86, 0.09), Vector2(0.0, 0.09)]), 20)
	model.use(Surface.ROPE, Color("8d8a68"))
	model.tube(_ring(0.88, 0.07, 20), Fittings._same(0.045, 21), 7, false)
	for i in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.5) / 4.0)
		model.use(Surface.ROPE, Color("8d8a68")).tube(PackedVector3Array([out * 0.86 + Vector3.UP * 0.07, out * 0.6 + Vector3.UP * 1.4, out * 0.5 + Vector3.UP * 2.5]), Fittings._same(0.024, 3), 6)
	var before := model.place
	for i in 4: # lying on their sides, lashed together
		model.place = before * Transform3D(Basis(Vector3.UP, TAU * i / 4.0) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 2.62, 0.0) + Vector3(0.0, 0.0, 0.47).rotated(Vector3.UP, TAU * (i + 1) / 4.0) + Vector3(0.0, 0.0, -0.45).rotated(Vector3.UP, TAU * i / 4.0))
		Buildings.barrel(model, Vector3.ZERO, 0.85, DRIFTWOOD.darkened(0.1))
	model.place = before
	for y: float in [2.42, 2.86]:
		model.use(Surface.ROPE, Color("8d8a68")).tube(_ring(0.82, y, 20), Fittings._same(0.034, 21), 6, false)


static func _ring(wide: float, y: float, count: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in count + 1:
		ring.append(Vector3(cos(TAU * i / count) * wide, y, sin(TAU * i / count) * wide))
	return ring


## An old diving bell on a chain that goes all the way up. You stand under it.
static func bell_lift(model: MeshMaker) -> void:
	model.use(Surface.PLASTER, PalaceProps.MARBLE.darkened(0.12))
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.1), Vector2(1.5, 0.1), Vector2(1.62, 0.05), Vector2(1.66, -0.1)]), 28)
	var before := model.place
	model.place = before * Transform3D(Basis.from_scale(Vector3.ONE * 1.2), Vector3(0.0, 2.2, 0.0))
	AbyssProps.bell(model)
	model.place = before
	Fittings.chain(model, Vector3.UP * 4.85, Vector3.UP * 11.0, 0.4, 0.0, PalaceProps.BRONZE.darkened(0.3))
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0 + 0.3)
		model.use(Surface.ROPE, Color("8d8a68")).tube(PackedVector3Array([out * 1.25 + Vector3.UP * 2.3, out * 1.3 + Vector3.UP * 1.3, out * 1.28 + Vector3.UP * 0.75]), Fittings._same(0.025, 3), 6) # something to hold on to
		model.ball(out * 1.28 + Vector3.UP * 0.72, Vector3.ONE * 0.1, 7)


# --- Shrines --------------------------------------------------------------------------

static func pedestal(model: MeshMaker) -> void:
	model.use(Surface.PLASTER, PalaceProps.MARBLE)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.6, 0.0), Vector2(0.6, 0.12), Vector2(0.48, 0.18), Vector2(0.32, 0.32), Vector2(0.27, 0.62), Vector2(0.34, 0.86), Vector2(0.5, 0.98), Vector2(0.52, 1.06), Vector2(0.44, 1.06), Vector2(0.3, 0.98), Vector2(0.0, 0.95)]), 20)
	for i in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
		var before := model.place
		model.place = before * Transform3D(Basis(Vector3.UP, TAU * i / 6.0 + PI * 0.5), out * 0.33 + Vector3.UP * 0.5)
		PalaceProps.shell(model, 0.15, Color("e6cdb8"), 0.3)
		model.place = before
	_crust(model, 0.52, 0.12, 3)


## A pearl in half a shell, instead of a candle.
static func pearl_light(model: MeshMaker, foot: Vector3, size: float) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, model.random.randf() * TAU) * Basis(Vector3.RIGHT, -1.0), foot + Vector3.UP * size * 0.35)
	PalaceProps.shell(model, size, Coral.PALE.lerp(Coral.PINK, model.random.randf() * 0.6), 0.4)
	model.place = before
	model.glow = 0.5
	model.use(Surface.GEM, Color("d9fff4")).ball(foot + Vector3.UP * size * 0.62, Vector3.ONE * size * 0.62, 9)
	model.glow = 0.0


# --- To stand on ----------------------------------------------------------------------

## A pillar with a flat top, standing in a trench. Its top's at the model's place and about a metre wide each way.
static func post(model: MeshMaker) -> void:
	model.use(Surface.ROCK, ReefProps.ROCK)
	for i in 6:
		var out := Vector3.ZERO if i == 0 else Vector3(cos(TAU * i / 5.0), 0.0, sin(TAU * i / 5.0)) * 0.5
		model.spar(out * 1.25 + Vector3.DOWN * 3.4, out + Vector3.DOWN * 0.14, 0.62, 0.52, 9)
	Coral.grow(model, Coral.Kind.TABLE, Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.4), 2.3, Color("a98a72"))
	model.use(Surface.SAND, Color("c9bb95"))
	model.lathe(Vector3.DOWN * 0.2, PackedVector2Array([Vector2(1.02, 0.0), Vector2(1.06, 0.1), Vector2(0.98, 0.18), Vector2(0.0, 0.2)]), 24)
	for i in 13:
		var turn := TAU * i / 13.0 + model.random.randf() * 0.2
		var way := Vector3(cos(turn), 0.0, sin(turn))
		var down := model.random.randf_range(0.25, 1.9)
		var kind: Coral.Kind = Coral.CLUMP[i % Coral.CLUMP.size()]
		Coral.grow(model, kind, Coral.on(way * (0.96 + down * 0.07) + Vector3.DOWN * down, (way + Vector3.UP * 0.4).normalized(), 0.0), 0.42, Coral.COLORS[i % Coral.COLORS.size()])


# --- Manta rays -----------------------------------------------------------------------

## It faces -Z, its back is at the model's place, and it's about 5.4 metres from tip to tip.
static func manta(model: MeshMaker) -> void:
	const HALF := 2.7
	model.paint_by = func(point: Vector3) -> Color:
		if point.y < -0.1 - absf(point.x) * 0.02:
			return Color(3.4, 3.1, 2.7) # white underneath
		var patch := smoothstep(0.35, 0.5, sin(absf(point.x) * 2.6 + 0.4) * smoothstep(0.1, -0.7, point.z) * smoothstep(-1.5, -0.9, point.z))
		var rim := smoothstep(0.62, 1.0, absf(point.x) / HALF) * 0.5
		return Color.WHITE.lerp(Color(2.1, 2.1, 1.95), maxf(patch, rim))
	model.use(Surface.LEATHER, Color("4f7f96"))
	var rows: Array[PackedVector3Array] = []
	for i in 33:
		var across := lerpf(-1.0, 1.0, i / 32.0)
		var side := absf(across)
		var front := -1.05 + 1.35 * pow(side, 1.7) - 0.14 * sin(PI * minf(side * 2.2, 1.0))
		var back := 1.15 - 0.95 * sqrt(side) + 0.55 * side * side
		var thick := 0.4 * pow(1.0 - side * 0.94, 1.5) + 0.018
		if back - front < 0.06:
			back = front + 0.06
		var row := PackedVector3Array()
		for j in 17: # round the wing: along the top to the back, and along the bottom to the front again
			var turn := TAU * j / 16.0
			var along := 0.5 - 0.5 * cos(turn)
			var deep := sin(turn) # above 0 is the top, which is nearly flat
			var bulge := thick * (pow(sin(PI * clampf(along * 0.92 + 0.06, 0.0, 1.0)), 0.7))
			row.append(Vector3(across * HALF, -thick * 0.22 + (bulge * 0.22 if deep > 0.0 else -bulge * 0.78) * minf(absf(deep) * 3.0, 1.0), lerpf(front, back, along)))
		row.reverse()
		rows.append(row)
	model.shell(rows)
	model.paint_by = Callable()
	for side: float in [-1.0, 1.0]: # the horns in front of its mouth
		model.tube(PackedVector3Array([Vector3(side * 0.5, -0.12, -0.95), Vector3(side * 0.53, -0.15, -1.25), Vector3(side * 0.44, -0.2, -1.52), Vector3(side * 0.34, -0.24, -1.66)]), PackedFloat32Array([0.12, 0.1, 0.075, 0.02]), 8)
		model.use(Surface.GEM, Color("10141a")).ball(Vector3(side * 0.64, -0.1, -0.94), Vector3.ONE * 0.1, 8)
		model.use(Surface.LEATHER, Color("4f7f96"))
	model.tube(PackedVector3Array([Vector3(0.0, -0.06, 1.0), Vector3(0.0, -0.05, 1.6), Vector3(0.06, -0.02, 2.3), Vector3(-0.04, 0.0, 3.1)]), PackedFloat32Array([0.075, 0.045, 0.026, 0.006]), 7)
	model.triangle(Vector3(0.0, -0.02, 0.95), Vector3(0.0, 0.2, 1.22), Vector3(0.0, -0.02, 1.3), Vector3.RIGHT)
	model.triangle(Vector3(0.0, -0.02, 0.95), Vector3(0.0, -0.02, 1.3), Vector3(0.0, 0.2, 1.22), Vector3.LEFT)
	model.glow = 0.5
	model.use(Surface.PLAIN, Color("7fe9dc"))
	for side: float in [-1.0, 1.0]: # lights along the front of its wings, so you can see it coming
		for i in 9:
			var out := 0.22 + i * 0.09
			model.ball(Vector3(side * out * HALF, 0.0, -1.05 + 1.35 * pow(out, 1.7) - 0.14 * sin(PI * minf(out * 2.2, 1.0)) + 0.07), Vector3(0.1, 0.05, 0.1), 6)
	model.glow = 0.0
