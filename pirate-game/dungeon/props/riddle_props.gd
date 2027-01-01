class_name RiddleProps
## Things the puzzles under the sea are made of.

const HIGH := 1.35 # how high the light goes from one pearl to the next


## A bronze stand for a mirror, without the mirror.
static func mirror_stand(model: MeshMaker) -> void:
	model.use(Surface.POLISHED, PalaceProps.BRONZE)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.42, 0.0), Vector2(0.4, 0.08), Vector2(0.2, 0.16), Vector2(0.085, 0.3), Vector2(0.07, 0.72), Vector2(0.12, 0.8), Vector2(0.07, 0.86), Vector2(0.0, 0.86)]), 22)
	for i in 3:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3.0)
		model.tube(PackedVector3Array([way * 0.1 + Vector3.UP * 0.5, way * 0.32 + Vector3.UP * 0.34, way * 0.42 + Vector3.UP * 0.08, way * 0.55 + Vector3.UP * 0.03]), PackedFloat32Array([0.035, 0.04, 0.045, 0.03]), 8)
	for i in 4:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * 1.7)
		Coral.grow(model, Coral.CLUMP[i % Coral.CLUMP.size()], Coral.on(way * 0.36 + Vector3.UP * 0.05, (way + Vector3.UP).normalized(), 0.0), 0.3, Coral.COLORS[(i * 3) % Coral.COLORS.size()])


## It turns round the model's place, faces +Z, and has a pearl as big as your head in it.
static func mirror(model: MeshMaker) -> void:
	model.use(Surface.POLISHED, Forged.BRASS)
	model.tube(PackedVector3Array([Vector3(0.0, -0.5, 0.0), Vector3(0.0, -0.42, 0.0), Vector3(0.0, -0.36, 0.0)]), PackedFloat32Array([0.05, 0.05, 0.07]), 10)
	var ring := PackedVector3Array()
	for i in 29:
		ring.append(Vector3(cos(TAU * i / 28.0), sin(TAU * i / 28.0), 0.0) * 0.36)
	var thick := PackedFloat32Array()
	thick.resize(29)
	thick.fill(0.035)
	model.tube(ring, thick, 8)
	var before := model.place
	model.place = before * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.3, -0.06))
	PalaceProps.shell(model, 0.66, Color("d9b7a3"), 0.3)
	model.place = before * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 0.05)) # a dish behind it
	model.use(Surface.POLISHED, Color("cfe0dd")).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.3, 0.06), Vector2(0.31, 0.07), Vector2(0.2, 0.0), Vector2(0.0, -0.02)]), 24)
	model.place = before
	model.use(Surface.GEM, PalaceProps.PEARL).ball(Vector3(0.0, 0.0, 0.14), Vector3.ONE * 0.27, 14)
	model.use(Surface.POLISHED, Forged.BRASS)
	model.tube(PackedVector3Array([Vector3(0.0, 0.3, 0.05), Vector3(0.0, 0.42, 0.14), Vector3(0.0, 0.44, 0.34)]), PackedFloat32Array([0.022, 0.02, 0.004]), 7) # it shows which way it's pointing


## Where the light comes from: a stone head with its mouth open.
static func light_well(model: MeshMaker) -> void:
	PalaceProps.column(model, HIGH - 0.38, 0.34, true)
	model.use(Surface.PLASTER, PalaceProps.MARBLE)
	model.lathe(Vector3.UP * (HIGH - 0.38), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.5, 0.0), Vector2(0.52, 0.1), Vector2(0.44, 0.16), Vector2(0.0, 0.18)]), 20)
	var before := model.place
	for i in 5:
		model.place = before * Transform3D(Basis(Vector3.UP, PI * 0.5 + lerpf(-1.9, 1.9, i / 4.0) + PI * 0.5) * Basis(Vector3.RIGHT, 0.3), Vector3(0.0, HIGH - 0.2, 0.0))
		PalaceProps.shell(model, 0.5, Color("c9a99a"), 0.24)
	model.place = before
	model.glow = 0.7
	model.use(Surface.GEM, Color("bff7ec")).ball(Vector3.UP * HIGH, Vector3.ONE * 0.42, 16)
	model.glow = 0.0


## A plate you can tread on, with a shell carved in it. About a metre wide each way.
static func plate(model: MeshMaker) -> void:
	model.use(Surface.PLASTER, Color("5d7377"))
	model.lathe(Vector3.DOWN * 0.03, PackedVector2Array([Vector2(1.12, 0.0), Vector2(1.1, 0.065), Vector2(1.0, 0.075), Vector2(0.0, 0.075)]), 26)
	model.use(Surface.PLASTER, Color("7d9492"))
	for i in 9:
		var turn := lerpf(-1.15, 1.15, i / 8.0)
		var way := Vector3(sin(turn), 0.0, -cos(turn))
		model.spar(Vector3(0.0, 0.03, 0.5) + way * 0.12, Vector3(0.0, 0.035, 0.5) + way * 1.12 * (1.0 - 0.1 * absf(turn)), 0.022, 0.06, 6)
	model.lathe(Vector3.DOWN * 0.03, PackedVector2Array([Vector2(1.0, 0.07), Vector2(0.98, 0.095), Vector2(0.92, 0.095), Vector2(0.9, 0.07)]), 26)


## Lights up on a plate you got right.
static func plate_ring(model: MeshMaker) -> void:
	model.glow = 1.0
	model.use(Surface.PLAIN, Color.WHITE)
	model.lathe(Vector3.UP * 0.055, PackedVector2Array([Vector2(0.99, 0.0), Vector2(0.97, 0.022), Vector2(0.91, 0.022), Vector2(0.89, 0.0)]), 30)
	for i in 9:
		var turn := lerpf(-1.15, 1.15, i / 8.0)
		var way := Vector3(sin(turn), 0.0, -cos(turn))
		model.spar(Vector3(0.0, 0.068, 0.5) + way * 0.2, Vector3(0.0, 0.082, 0.5) + way * 1.08 * (1.0 - 0.1 * absf(turn)), 0.012, 0.022, 4)


## The fish that knows the way. It faces -Z, its middle's at the model's place, and the light hangs out in front.
static func guide(model: MeshMaker) -> void:
	model.use(Surface.LEATHER, Color("3c4a66")).ball(Vector3(0.0, 0.0, 0.0), Vector3(0.34, 0.42, 0.62), 16, 0.03)
	model.use(Surface.LEATHER, Color("2b3650"))
	for side: float in [-1.0, 1.0]:
		model.use(Surface.GEM, Color("fff2c0")).ball(Vector3(side * 0.13, 0.06, -0.2), Vector3.ONE * 0.1, 9)
		model.use(Surface.GEM, Color("12151c")).ball(Vector3(side * 0.155, 0.065, -0.225), Vector3.ONE * 0.06, 7)
		model.use(Surface.LEATHER, Color("54688f"))
		model.triangle(Vector3(side * 0.15, -0.04, 0.02), Vector3(side * 0.4, -0.1, 0.16), Vector3(side * 0.16, -0.08, 0.15), Vector3.UP)
		model.triangle(Vector3(side * 0.15, -0.04, 0.02), Vector3(side * 0.16, -0.08, 0.15), Vector3(side * 0.4, -0.1, 0.16), Vector3.DOWN)
		model.quad(Vector3(0.0, 0.0, 0.26), Vector3(0.0, 0.2, 0.52), Vector3(0.0, 0.0, 0.44), Vector3(0.0, -0.2, 0.52), Vector3.RIGHT * side)
		model.triangle(Vector3(0.0, 0.18, -0.1), Vector3(0.0, 0.34, 0.1), Vector3(0.0, 0.16, 0.2), Vector3.RIGHT * side)
	model.use(Surface.LEATHER, Color("2b3650"))
	model.tube(PackedVector3Array([Vector3(0.0, 0.18, -0.16), Vector3(0.0, 0.42, -0.28), Vector3(0.0, 0.46, -0.5), Vector3(0.0, 0.34, -0.64)]), PackedFloat32Array([0.022, 0.017, 0.013, 0.01]), 7)
	model.glow = 0.9
	model.use(Surface.PLAIN, Color("ffe9a0")).ball(Vector3(0.0, 0.29, -0.66), Vector3.ONE * 0.14, 11)
	model.glow = 0.0


## A shelf of coral with a place for a conch, 1.1 m up.
static func shell_stand(model: MeshMaker) -> void:
	model.use(Surface.ROCK, ReefProps.ROCK.darkened(0.15)).ball(Vector3(0.0, 0.25, 0.0), Vector3(1.3, 1.0, 1.1), 14, 0.15)
	model.use(Surface.ROCK, ReefProps.ROCK).ball(Vector3(0.0, 0.72, -0.04), Vector3(0.85, 0.75, 0.75), 12, 0.15)
	for i in 10:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 10.0 + model.random.randf() * 0.3)
		var high := model.random.randf_range(0.1, 0.8)
		Coral.grow(model, Coral.CLUMP[i % Coral.CLUMP.size()], Coral.on(way * (0.6 - high * 0.24) + Vector3.UP * high, (way + Vector3.UP * 0.5).normalized(), 0.0), 0.36, Coral.COLORS[i % Coral.COLORS.size()])


## The ring of light in the mouth of a conch a metre across. Its mouth opens towards +Z here.
static func shell_glow(model: MeshMaker) -> void:
	model.glow = 1.0
	model.use(Surface.PLAIN, Color.WHITE)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.37, 0.0), Vector2(0.41, 0.03), Vector2(0.45, 0.0), Vector2(0.41, -0.03), Vector2(0.37, 0.0)]), 26)
