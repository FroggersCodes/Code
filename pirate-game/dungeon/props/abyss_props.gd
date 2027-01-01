@tool
class_name AbyssProps
## The deep, where the sun has never been: whale bones, worms as long as you are, and things that make their own light.
## Everything stands with its back to the wall and its front facing +Z.

const ROCK := Color("3d4150")
const BONE := Color("a9a894")
const LURE := Color("7df0dd")


## Something enormous came down here to rest: part of its back and a few ribs.
static func whalebones(model: MeshMaker) -> void:
	var random := model.random
	for i in 7:
		var spot := Vector3(-2.3 + i * 0.76, 0.26 + random.randf_range(-0.04, 0.04), 0.5 + 0.1 * sin(i * 1.3))
		model.use(Surface.BONE, BONE.darkened(random.randf() * 0.15))
		model.spar(spot - Vector3(0.25, 0.0, 0.0), spot + Vector3(0.25, 0.0, 0.0), 0.27, 0.27, 12)
		model.tube(PackedVector3Array([spot, spot + Vector3(-0.1, 0.45, -0.15), spot + Vector3(-0.22, 0.75, -0.2)]), PackedFloat32Array([0.15, 0.09, 0.03]), 7)
		if i in [1, 2, 3, 4, 5]:
			var long := 1.9 - 0.25 * absf(i - 3.0)
			var rib := PackedVector3Array()
			for j in 9:
				var share := j / 8.0
				rib.append(spot + Vector3(0.12 * sin(share * 2.0), sin(share * 2.5) * long * 0.9 - 0.02, 0.15 + long * 0.85 * sin(share * 1.9) * (0.55 + 0.45 * share)))
			model.tube(rib, PackedFloat32Array([0.1, 0.1, 0.095, 0.09, 0.08, 0.07, 0.06, 0.05, 0.03]), 8)
	Coral.grow(model, Coral.Kind.ANEMONE, Transform3D(Basis.IDENTITY, Vector3(-1.5, 0.0, 1.5)), 0.6, Color("5b4c86"), 1.0)
	Coral.grow(model, Coral.Kind.FINGERS, Transform3D(Basis.IDENTITY, Vector3(1.9, 0.0, 1.1)), 0.7, Color("474d7d"), 1.0)


## Tube worms, with red plumes that wave about.
static func worms(model: MeshMaker) -> void:
	var random := model.random
	for i in 13:
		var out := Vector2.from_angle(i * 2.4) * sqrt(i / 13.0)
		_worm(model, Vector3(out.x * 1.15, -0.1, 0.72 + out.y * 0.5), random.randf_range(0.75, 1.9) * (1.15 - 0.4 * out.length()))


static func _worm(model: MeshMaker, foot: Vector3, high: float) -> void:
	var random := model.random
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	var lean := Vector3(random.randf_range(-0.28, 0.28), 0.0, random.randf_range(-0.05, 0.32))
	for i in 6:
		var up := i / 5.0
		path.append(foot + Vector3.UP * high * up + lean * up * up + Vector3(0.05 * sin(i * 2.0 + foot.x * 9.0), 0.0, 0.04 * cos(i * 1.7)))
		radii.append(lerpf(0.05, 0.085, up))
	model.use(Surface.BONE, Color("c9c3b0").darkened(random.randf() * 0.15)).tube(path, radii, 8, false)
	var way := (path[5] - path[4]).normalized()
	var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.BACK).normalized()
	model.glow = 0.28
	model.sway = 0.03
	model.use(Surface.LEATHER, Color("c62f35"))
	for i in 9:
		var out := side.rotated(way, TAU * i / 9.0)
		model.tube(PackedVector3Array([path[5] - way * 0.03, path[5] + way * 0.15 + out * 0.07, path[5] + way * 0.27 + out * 0.15]), PackedFloat32Array([0.035, 0.04, 0.008]), 5, false)
	model.sway = 0.0
	model.glow = 0.0


## A chimney that the heat of the earth comes out of.
static func smoker(model: MeshMaker) -> void:
	var random := model.random
	for part: Array in [[Vector3(-0.1, -0.2, 0.75), 2.7, 0.52], [Vector3(0.75, -0.2, 0.65), 1.6, 0.36], [Vector3(-0.85, -0.2, 0.8), 1.1, 0.34]]:
		var outline := PackedVector2Array()
		for i in 9:
			var up := i / 8.0
			outline.append(Vector2(part[2] * (1.0 - 0.62 * up) * random.randf_range(0.84, 1.2), up * part[1]))
		outline.append(Vector2(part[2] * 0.2, part[1] * 0.98))
		outline.append(Vector2(part[2] * 0.16, part[1] * 0.9))
		model.use(Surface.ROCK, Color("2c2a2e").lightened(random.randf() * 0.05)).lathe(part[0], outline, 11)
		model.glow = 0.9
		model.use(Surface.PLAIN, Color("ff8a3c")).lathe(part[0] + Vector3.UP * part[1] * 0.93, PackedVector2Array([Vector2(part[2] * 0.19, 0.0), Vector2(0.0, 0.0)]), 9)
		model.glow = 0.0
	for i in 7:
		_worm(model, Vector3(-1.0 + i * 0.33, -0.05, 1.2 + 0.1 * sin(i * 2.0)), random.randf_range(0.35, 0.7))


## Eggs of something you don't want to meet.
static func eggs(model: MeshMaker) -> void:
	var random := model.random
	for i in 11:
		var out := Vector2.from_angle(i * 2.4) * sqrt(i / 11.0)
		var size := random.randf_range(0.34, 0.56) * (1.15 - 0.45 * out.length())
		var spot := Vector3(out.x * 1.1, size * 0.5 - 0.06, 0.75 + out.y * 0.55)
		model.glow = 0.3
		model.use(Surface.HORN, Color("7b6fb5").lerp(Color("5aa7b0"), random.randf())).ball(spot, Vector3(size, size * 1.35, size), 12, 0.05)
		model.glow = 0.0
		model.use(Surface.LEATHER, Color("38304a")) # something holds them down
		for j in 4:
			var turn := Vector3.RIGHT.rotated(Vector3.UP, TAU * (j + random.randf()) / 4.0)
			model.tube(PackedVector3Array([spot + Vector3.UP * size * 0.5 + turn * size * 0.25, spot + turn * size * 0.54, spot + turn * size * 0.75 - Vector3.UP * size * 0.5]), PackedFloat32Array([0.012, 0.022, 0.035]), 5)


## Stalks with a light on the end. Other things down here have those too.
static func bulbs(model: MeshMaker) -> void:
	var random := model.random
	for i in 5:
		lure(model, Vector3(-0.8 + i * 0.4, 0.0, 0.5 + 0.35 * sin(i * 2.3)), random.randf_range(0.7, 1.6), LURE.lerp(Color("8f8cff"), random.randf()), 0.6)


## Lures on long stalks, hanging down from the roof. They end about where the model is.
static func hanging(model: MeshMaker, tint: Color, top: float) -> void:
	var before := model.place
	for i in 7:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.34 * sqrt(i)
		var high := top + 0.6 - model.random.randf() * 1.6
		model.place = before * Transform3D(Basis(Vector3.UP, i * 1.7) * Basis(Vector3.RIGHT, PI), out + Vector3.UP * (top + 0.6))
		lure(model, Vector3.ZERO, high, tint, 1.3)
	model.place = before


## One stalk, which curls over at the top towards +Z.
static func lure(model: MeshMaker, foot: Vector3, high: float, tint: Color, size := 1.0) -> Vector3:
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 11:
		var up := i / 10.0
		var curl := maxf(up - 0.55, 0.0) / 0.45
		path.append(foot + Vector3(0.05 * sin(up * 5.0 + foot.x), high * (minf(up, 0.55) / 0.55 * 0.86 + 0.14 * sin(curl * PI * 0.8)), (0.08 * sin(up * 4.0) + 0.46 * curl * curl) * size))
		radii.append(lerpf(0.075, 0.022, up) * size)
	model.use(Surface.LEATHER, Color("2f2b40")).tube(path, radii, 8)
	var bulb := path[10] + Vector3(0.0, -0.1, 0.02) * size
	model.glow = 0.55
	model.use(Surface.PLAIN, tint).ball(bulb, Vector3(0.19, 0.23, 0.19) * size, 11)
	model.glow = 0.35
	model.use(Surface.LEATHER, tint.darkened(0.45))
	for i in 6: # little feelers under it
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
		model.tube(PackedVector3Array([bulb + Vector3.DOWN * 0.08 * size, bulb + (Vector3.DOWN * 0.22 + out * 0.08) * size, bulb + (Vector3.DOWN * 0.38 + out * 0.05) * size]), PackedFloat32Array([0.014, 0.01, 0.003]), 4, false)
	model.glow = 0.0
	return bulb


## Somebody came down here in a bell once.
static func diving_bell(model: MeshMaker) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, -0.12), Vector3(0.0, -0.15, 1.05))
	bell(model)
	model.place = before
	Fittings.chain(model, Vector3(-0.45, 1.95, 1.1), Vector3(-1.1, 0.06, 1.7), 0.24, 0.1, Fittings.RUST)
	Coral.grow(model, Coral.Kind.ANEMONE, Transform3D(Basis.IDENTITY, Vector3(1.0, 0.0, 1.7)), 0.55, Color("5b4c86"), 1.0)


## The bell itself, 2.2 m high and open underneath.
static func bell(model: MeshMaker) -> void:
	model.use(Surface.IRON, PalaceProps.BRONZE.darkened(0.25))
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(1.0, 0.0), Vector2(1.08, 0.04), Vector2(1.08, 0.2), Vector2(0.96, 0.26), Vector2(0.94, 1.0), Vector2(0.82, 1.45), Vector2(0.5, 1.78), Vector2(0.14, 1.9), Vector2(0.14, 2.05), Vector2(0.0, 2.08)]), 26)
	for y: float in [0.62, 1.2]:
		model.lathe(Vector3.UP * y, PackedVector2Array([Vector2(0.95, 0.0), Vector2(1.0, 0.03), Vector2(1.0, 0.09), Vector2(0.94, 0.12)]), 26)
	for i in 16:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0)
		model.ball(out * 1.09 + Vector3.UP * 0.12, Vector3.ONE * 0.08, 6)
	var ring := PackedVector3Array()
	for i in 13:
		ring.append(Vector3(0.0, 2.2 + sin(TAU * i / 12.0) * 0.17, cos(TAU * i / 12.0) * 0.17))
	model.tube(ring, Fittings._same(0.04, 13), 7, false)
	for turn: float in [0.25, 1.5, -1.1]: # windows, with something green behind them
		var inside := model.place
		model.place = inside * Transform3D(Basis(Vector3.UP, turn), Vector3(0.0, 0.92, 0.0) + Basis(Vector3.UP, turn) * Vector3(0.0, 0.0, 0.93))
		model.use(Surface.IRON, PalaceProps.BRONZE)
		var rim := PackedVector3Array()
		for i in 17:
			rim.append(Vector3(cos(TAU * i / 16.0) * 0.22, sin(TAU * i / 16.0) * 0.22, 0.02))
		model.tube(rim, Fittings._same(0.045, 17), 7, false)
		model.glow = 0.4
		model.use(Surface.GEM, Color("2f7d74")).ball(Vector3.ZERO, Vector3(0.42, 0.42, 0.08), 12)
		model.glow = 0.0
		model.place = inside


## A pile of skulls. The King doesn't throw anything away.
static func skulls(model: MeshMaker) -> void:
	HeartProps.skulls(model, false)
	for x: float in [-1.0, 0.9]:
		Coral.grow(model, Coral.Kind.ANTLERS, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 1.2)), 0.55, Color("474d7d"), 1.0)


## A backbone that goes all the way up, with lights growing on it.
static func spine(model: MeshMaker, top: float) -> void:
	var random := model.random
	var y := -0.15
	var i := 0
	while y < top:
		var wide := 0.44 - 0.03 * sin(i * 0.9)
		model.use(Surface.BONE, BONE.darkened(random.randf() * 0.2))
		model.lathe(Vector3(0.05 * sin(i * 0.7), y, 0.05 * cos(i * 0.9)), PackedVector2Array([Vector2(wide * 0.9, 0.0), Vector2(wide, 0.06), Vector2(wide * 0.78, 0.24), Vector2(wide, 0.42), Vector2(wide * 0.9, 0.48)]), 14)
		for j in 3:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * j / 3.0 + i * 0.16)
			model.tube(PackedVector3Array([out * wide * 0.7 + Vector3.UP * (y + 0.24), out * (wide + 0.3) + Vector3.UP * (y + 0.3), out * (wide + 0.5) + Vector3.UP * (y + 0.16)]), PackedFloat32Array([0.1, 0.07, 0.025]), 6)
		if i % 3 == 1:
			var out := Vector3.RIGHT.rotated(Vector3.UP, i * 1.9)
			Coral.grow(model, Coral.Kind.ANEMONE, Coral.on(out * wide * 0.95 + Vector3.UP * (y + 0.24), out.lerp(Vector3.UP, 0.3)), 0.5, Color("5b4c86"), 1.0)
		y += 0.52
		i += 1


## Ribs over a tunnel, as if you'd been swallowed.
static func ribs(model: MeshMaker) -> void:
	var bone := BONE.darkened(0.12)
	for side: float in [-1.0, 1.0]:
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 12:
			var share := i / 11.0
			path.append(Vector3(side * (1.84 * cos(share * 1.5) + 0.1 * sin(share * PI)), -0.25 + 3.95 * sin(share * 1.55), 0.16 * sin(share * 3.0) * side))
			radii.append(lerpf(0.2, 0.1, share))
		model.use(Surface.BONE, bone).tube(path, radii, 9)
	model.use(Surface.BONE, bone).ball(Vector3(0.0, 3.74, 0.0), Vector3(0.6, 0.42, 0.72), 11, 0.08)
	if model.random.randf() < 0.5:
		var side := 1.0 if model.random.randf() < 0.5 else -1.0
		Coral.grow(model, Coral.Kind.ANEMONE, Coral.on(Vector3(side * 1.6, 1.2, 0.1), Vector3(-side, 0.5, 0.2)), 0.4, Color("5b4c86"), 1.0)


## You walk in through the jaws of a shark that must have been as big as a ship.
static func doorway(model: MeshMaker) -> void:
	var random := model.random
	const WEDGES := 15
	for i in WEDGES: # rock behind them
		var angle := lerpf(-0.5, PI + 0.5, float(i) / (WEDGES - 1))
		model.use(Surface.ROCK, ROCK.darkened(random.randf() * 0.25))
		model.ball(Vector3(cos(angle) * 2.5, 1.95 + sin(angle) * 2.55, 0.0), Vector3(1.25, 1.25, 1.2), 11, 0.25)
	var jaw := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 29:
		var angle := lerpf(-0.95, PI + 0.95, i / 28.0)
		jaw.append(Vector3(cos(angle) * 2.02, maxf(1.85 + sin(angle) * 2.1, -0.1), 0.62 + 0.1 * sin(angle)))
		radii.append(0.2 + 0.05 * absf(cos(angle)))
	model.use(Surface.BONE, BONE).tube(jaw, radii, 10)
	for row in 2:
		for i in range(2, 27):
			if jaw[i].y < 0.75:
				continue
			var inwards := (Vector3(0.0, 1.85, 0.62) - jaw[i]).normalized()
			var along := (jaw[i + 1] - jaw[i - 1]).normalized()
			var root := jaw[i] + inwards * radii[i] * 0.7 + Vector3(0.0, 0.0, 0.05 - 0.2 * row)
			_tooth(model, root, (inwards + Vector3(0.0, 0.0, -0.25 - 0.55 * row)).normalized(), along, random.randf_range(0.22, 0.3) * (1.0 - 0.2 * row))
	for side: float in [-1.0, 1.0]:
		lure(model, Vector3(side * 2.45, 0.1, 0.75), 1.5, LURE, 0.9)
		Coral.grow(model, Coral.Kind.FINGERS, Transform3D(Basis.IDENTITY, Vector3(side * 2.2, 0.0, 1.0)), 0.55, Color("474d7d"), 1.0)


## A flat, sharp triangle with its edges along `side`.
static func _tooth(model: MeshMaker, root: Vector3, way: Vector3, side: Vector3, long: float) -> void:
	var face := way.cross(side).normalized()
	var a := root - side * long * 0.42
	var b := root + side * long * 0.42
	var tip := root + way * long
	var front := root + face * long * 0.14
	var back := root - face * long * 0.14
	model.use(Surface.BONE, Color("dcd8c6"))
	model.triangle(a, front, tip, face - side)
	model.triangle(front, b, tip, face + side)
	model.triangle(b, back, tip, side - face)
	model.triangle(back, a, tip, -side - face)
