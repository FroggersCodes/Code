class_name Lurkers
## Models of the things in the sea that are out to get you: eels, clams and urchins.

const EEL := Color("6a7a3a")
const LONG := 5.2 # an eel


## Its nose is at the model's place and it faces +Z. The rest of it's behind, in the wall.
static func eel(model: MeshMaker) -> void:
	model.paint_by = func(point: Vector3) -> Color:
		var spot := sin(point.z * 13.0 + sin(point.y * 21.0)) * sin(point.x * 17.0 + point.y * 11.0 + point.z * 3.0)
		return Color(1.5, 1.45, 1.1) if point.y < -0.13 else Color.WHITE.darkened(0.5 * smoothstep(0.1, 0.55, spot))
	model.use(Surface.LEATHER, EEL)
	var rows: Array[PackedVector3Array] = []
	for i in 30: # the top of its head and its body
		var back := pow(i / 29.0, 1.35) * LONG
		var wide := 0.25 * smoothstep(-0.1, 0.55, back) + 0.05 - 0.09 * smoothstep(2.5, LONG, back)
		var high := 0.19 * smoothstep(-0.15, 0.9, back) + 0.06 + 0.1 * smoothstep(0.5, 1.2, back) * (1.0 - 0.3 * smoothstep(2.0, LONG, back))
		var drop := 0.0 if back > 0.8 else lerpf(-0.02, high, smoothstep(0.8, 0.62, back)) # its mouth's open
		var row := PackedVector3Array()
		for j in 19:
			var turn := TAU * j / 18.0
			var y := sin(turn) * high
			row.append(Vector3(cos(turn) * wide + 0.12 * sin(back * 1.5), maxf(y, -high + drop) + 0.07 * sin(back * 1.1), -back))
		rows.append(row)
	model.shell(rows)
	rows = []
	for i in 9: # its jaw
		var back := i / 8.0 * 0.95
		var wide := 0.2 * smoothstep(-0.12, 0.5, back) + 0.03
		var row := PackedVector3Array()
		for j in 13:
			var turn := TAU * j / 12.0
			row.append(Vector3(cos(turn) * wide + 0.12 * sin(back * 1.5), sin(turn) * 0.065 - 0.3 + 0.22 * smoothstep(0.0, 0.95, back), -back - 0.06))
		rows.append(row)
	model.shell(rows)
	model.paint_by = Callable()
	model.use(Surface.LEATHER, Color("a33f4a")).ball(Vector3(0.05, -0.09, -0.52), Vector3(0.3, 0.2, 0.5), 10) # inside its mouth
	model.use(Surface.BONE, Color("efe9d2"))
	for side: float in [-1.0, 1.0]:
		for i in 7:
			var back := 0.06 + i * 0.085
			var at := side * (0.24 * smoothstep(-0.1, 0.55, back) + 0.02) + 0.12 * sin(back * 1.5)
			model.spar(Vector3(at, 0.0, -back), Vector3(at * 0.95, -0.1 - 0.05 * (i % 2), -back + 0.02), 0.014, 0.001, 5)
			model.spar(Vector3(at * 0.85, -0.25 + back * 0.16, -back - 0.05), Vector3(at * 0.82, -0.15 + back * 0.16, -back - 0.02), 0.013, 0.001, 5)
		model.use(Surface.GEM, Color("f4e25a")).ball(Vector3(side * 0.19 + 0.06, 0.17, -0.42), Vector3.ONE * 0.085, 9)
		model.use(Surface.GEM, Color("0d0f10")).ball(Vector3(side * 0.222 + 0.06, 0.175, -0.405), Vector3.ONE * 0.05, 7)
		model.use(Surface.BONE, Color("efe9d2"))
	model.use(Surface.LEATHER, EEL.darkened(0.3)) # a fin all the way along its back
	var low := PackedVector3Array()
	var top := PackedVector3Array()
	for i in 16:
		var back := 1.0 + i * (LONG - 1.0) / 15.0
		low.append(Vector3(0.12 * sin(back * 1.5), 0.2 + 0.07 * sin(back * 1.1), -back))
		top.append(low[-1] + Vector3(0.0, 0.17 * smoothstep(0.0, 0.25, i / 15.0) + 0.02 * sin(i * 2.0), -0.05))
	model.deck(low, top)
	model.deck(top, low)


## The hole it lives in, in a wall behind it. It faces +Z.
static func eel_hole(model: MeshMaker) -> void:
	model.use(Surface.PLAIN, Color("020506"))
	model.spar(Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.0, 0.05), 0.5, 0.5, 18)
	for i in 11:
		var turn := TAU * i / 11.0
		var way := Vector3(cos(turn), sin(turn), 0.0)
		model.use(Surface.ROCK, ReefProps.ROCK.darkened(0.1 * (i % 3))).ball(way * 0.6, Vector3(0.36, 0.36, 0.42) * model.random.randf_range(0.85, 1.25), 9, 0.15)
		if i % 3 == 0:
			Coral.grow(model, Coral.CLUMP[i % Coral.CLUMP.size()], Coral.on(way * 0.72 + Vector3(0.0, 0.0, 0.12), (way * 0.6 + Vector3.BACK).normalized(), 0.0), 0.34, Coral.COLORS[i % Coral.COLORS.size()])


## Half of a clam that lies flat in the floor until you stand on it. It turns round its hinge, which is the model's x.
static func jaw(model: MeshMaker) -> void:
	ReefProps.half_clam(model, 1.25, Color("8f8577"))
	model.glow = 0.3
	model.use(Surface.LEATHER, Color("c86bd0"))
	for i in 9: # its lip, with lights in it
		var turn := lerpf(-1.25, 1.25, i / 8.0)
		model.ball(Vector3(sin(turn) * 0.86, 0.12 + cos(turn) * 0.72, 0.03), Vector3(0.27, 0.22, 0.12), 8)
	model.glow = 0.9
	model.use(Surface.PLAIN, Color("ffb5f2"))
	for i in 8:
		var turn := lerpf(-1.1, 1.1, i / 7.0)
		model.ball(Vector3(sin(turn) * 0.84, 0.12 + cos(turn) * 0.72, -0.035), Vector3.ONE * 0.06, 6)
	model.glow = 0.0


## Where a clam lies: a ring of shells and sand.
static func clam_bed(model: MeshMaker) -> void:
	model.use(Surface.SAND, Color("cdbf9a"))
	model.lathe(Vector3.DOWN * 0.03, PackedVector2Array([Vector2(1.16, 0.0), Vector2(1.1, 0.06), Vector2(0.95, 0.075), Vector2(0.9, 0.04)]), 22)
	for i in 9:
		var turn := TAU * i / 9.0 + model.random.randf() * 0.3
		model.use(Surface.HORN, Color("d9cdb4").darkened(model.random.randf() * 0.3)).ball(Vector3(cos(turn) * 1.05, 0.05, sin(turn) * 1.05), Vector3(0.16, 0.06, 0.13), 7, 0.1)


## Urchins all over a stretch of wall, facing +Z. `wide` is how far it goes each way.
static func urchin_bed(model: MeshMaker) -> void:
	for i in 15:
		var at := Vector3(lerpf(-1.3, 1.3, (i % 5) / 4.0) + model.random.randf_range(-0.14, 0.14), 0.22 + (i / 5) * 0.48 + 0.16 * (i % 2), 0.04)
		ItemMaker.urchin(model, at, model.random.randf_range(1.25, 1.9))


## A mouth in the wall that blows water out. It faces +Z.
static func spout(model: MeshMaker) -> void:
	model.use(Surface.POLISHED, PalaceProps.BRONZE)
	model.place = model.place * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 1.0, 0.0))
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.95, -0.1), Vector2(0.95, 0.08), Vector2(0.82, 0.2), Vector2(0.62, 0.26), Vector2(0.54, 0.16), Vector2(0.5, -0.1)]), 26)
	model.use(Surface.PLAIN, Color("03080a")).spar(Vector3.DOWN * 0.1, Vector3.UP * 0.02, 0.52, 0.52, 18)
	for i in 10:
		var turn := TAU * i / 10.0
		model.use(Surface.POLISHED, Forged.BRASS).ball(Vector3(cos(turn) * 0.82, 0.19, sin(turn) * 0.82), Vector3.ONE * 0.11, 8)
