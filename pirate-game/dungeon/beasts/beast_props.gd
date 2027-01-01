class_name BeastProps
## The kraken's head and the anglerfish.

const KRAKEN := Color("7a2530")
const ANGLER := Color("3a2f35")


# --- The kraken -----------------------------------------------------------------------

## About four metres high. It faces +Z and comes out of the floor at the model's place.
static func kraken(model: MeshMaker) -> void:
	var old := model.paint_by
	model.paint_by = func(point: Vector3) -> Color:
		var blotch := sin(point.x * 3.1 + sin(point.y * 2.7)) * sin(point.y * 3.7 + point.z * 2.9)
		return Color.WHITE.darkened(0.5 * smoothstep(0.1, 0.65, blotch)).lerp(Color(1.7, 2.1, 2.0), 0.35 * smoothstep(0.6, 0.1, point.y))
	model.use(Surface.LEATHER, KRAKEN)
	# The sac behind its eyes, leaning back.
	var rows: Array[PackedVector3Array] = []
	for i in 19:
		var up := i / 18.0
		var row := PackedVector3Array()
		var wide := 1.95 * sqrt(sin(PI * clampf(0.16 + up * 0.84, 0.0, 1.0))) * (1.0 - 0.24 * up) + 0.02
		var middle := Vector3(0.0, 0.2 + up * 4.3, -0.15 - 1.9 * up * up)
		for j in 33:
			var turn := TAU * j / 32.0
			var ridge := 1.0 + 0.035 * sin(turn * 9.0 + up * 5.0) * sin(PI * up)
			row.append(middle + Vector3(sin(turn) * wide * ridge, 0.0, cos(turn) * wide * 0.92 * ridge))
		rows.append(row)
	rows.reverse()
	model.shell(rows)
	for side: float in [-1.0, 1.0]: # brows
		model.tube(PackedVector3Array([Vector3(side * 0.5, 2.18, 1.72), Vector3(side * 1.1, 2.42, 1.62), Vector3(side * 1.65, 2.2, 1.12), Vector3(side * 1.85, 1.75, 0.6)]), PackedFloat32Array([0.16, 0.3, 0.29, 0.14]), 12)
		model.tube(PackedVector3Array([Vector3(side * 0.6, 1.1, 1.8), Vector3(side * 1.15, 0.92, 1.72), Vector3(side * 1.65, 1.08, 1.2)]), PackedFloat32Array([0.14, 0.24, 0.14]), 11)
	for i in 9: # the stumps of its arms, going into the ground all round
		var turn := TAU * (i + 0.5) / 9.0
		var way := Vector3(sin(turn), 0.0, cos(turn))
		model.tube(PackedVector3Array([way * 1.2 + Vector3.UP * 0.7, way * 2.1 + Vector3.UP * 0.75, way * 2.75 + Vector3.UP * 0.3, way * 3.1 + Vector3.DOWN * 0.5]), PackedFloat32Array([0.5, 0.52, 0.46, 0.36]), 12)
	model.paint_by = Callable()
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * 1.12, 1.68, 1.42)
		var out := Vector3(side * 0.5, 0.05, 1.0).normalized()
		model.glow = 0.16
		model.use(Surface.GEM, Color("f0b93a")).ball(eye, Vector3.ONE * 1.02, 20)
		model.glow = 0.0
		model.use(Surface.GEM, Color("0b0a0d"))
		var before := model.place
		model.place = before * Transform3D(Basis.looking_at(-out), eye + out * 0.4)
		model.ball(Vector3.ZERO, Vector3(0.62, 0.17, 0.3), 14) # a slit that lies flat
		model.place = before
	# Its beak.
	model.use(Surface.HORN, Color("1b161a"))
	model.tube(PackedVector3Array([Vector3(0.0, 1.05, 1.5), Vector3(0.0, 0.98, 1.95), Vector3(0.0, 0.7, 2.22), Vector3(0.0, 0.42, 2.18)]), PackedFloat32Array([0.38, 0.33, 0.19, 0.02]), 12)
	model.tube(PackedVector3Array([Vector3(0.0, 0.5, 1.5), Vector3(0.0, 0.38, 1.9), Vector3(0.0, 0.5, 2.1)]), PackedFloat32Array([0.33, 0.24, 0.02]), 11)
	model.glow = 0.5
	model.use(Surface.PLAIN, Color("59e6c9"))
	for i in 26: # lights down its back
		var up := 0.25 + 0.68 * (i / 26.0)
		var turn := PI + 1.15 * sin(i * 2.4)
		var wide := 1.95 * sqrt(sin(PI * clampf(0.16 + up * 0.84, 0.0, 1.0))) * (1.0 - 0.24 * up) + 0.01
		model.ball(Vector3(sin(turn) * wide, 0.2 + up * 4.3, -0.15 - 1.9 * up * up + cos(turn) * wide * 0.92), Vector3.ONE * 0.11, 6)
	model.glow = 0.0
	model.paint_by = old


## A ring of bones, planks and sand that it has pulled up round itself.
static func kraken_bed(model: MeshMaker) -> void:
	model.use(Surface.SAND, Color("5a5f6b"))
	model.lathe(Vector3.DOWN * 0.05, PackedVector2Array([Vector2(4.9, 0.0), Vector2(4.5, 0.06), Vector2(3.9, 0.24), Vector2(3.3, 0.42), Vector2(2.7, 0.3), Vector2(2.3, -0.2)]), 30)
	for i in 26:
		var turn := TAU * i / 26.0 + model.random.randf() * 0.2
		var way := Vector3(sin(turn), 0.0, cos(turn))
		var spot := way * model.random.randf_range(3.0, 4.2) + Vector3.UP * 0.25
		match i % 4:
			0: Bones.long_bone(model, spot, spot + way.rotated(Vector3.UP, model.random.randf_range(0.8, 2.2)) * model.random.randf_range(0.6, 1.1), 0.05, Color("cfcab2"))
			1: model.use(Surface.WOOD, DrownedProps.DRIFTWOOD).box(spot, Vector3(0.28, 0.1, model.random.randf_range(0.9, 1.7)), 0.02)
			2: model.use(Surface.ROCK, ReefProps.ROCK.darkened(0.2)).ball(spot, Vector3.ONE * model.random.randf_range(0.4, 0.8), 10, 0.2)
			3: Coral.grow(model, Coral.CLUMP[i % Coral.CLUMP.size()], Coral.on(spot, (way * 0.4 + Vector3.UP).normalized(), 0.0), 0.55, Coral.COLORS[i % Coral.COLORS.size()])


# --- The anglerfish -------------------------------------------------------------------

## Everything but its jaw, about six metres long. It faces -Z, and its middle's at the model's place.
static func angler(model: MeshMaker) -> void:
	_warts(model)
	model.use(Surface.LEATHER, ANGLER)
	var rows: Array[PackedVector3Array] = []
	for i in 26:
		var along := i / 25.0
		var z := lerpf(-2.35, 2.6, along)
		var size := sin(PI * pow(clampf(along * 0.97 + 0.03, 0.0, 1.0), 0.62))
		var high := 1.52 * size + 0.1
		var wide := 1.2 * size + 0.07
		var gape := smoothstep(0.36, 0.2, along) # the top half of its mouth
		var row := PackedVector3Array()
		for j in 31:
			var turn := TAU * j / 30.0
			var y := cos(turn) * high
			row.append(Vector3(sin(turn) * wide, maxf(y, lerpf(-high, 0.05 - 0.2 * along, gape)) + 0.12 * gape, z))
		row.reverse()
		rows.append(row)
	model.shell(rows)
	for side: float in [-1.0, 1.0]:
		model.tube(PackedVector3Array([Vector3(side * 0.28, 1.05, -1.95), Vector3(side * 0.72, 1.18, -1.5), Vector3(side * 1.0, 0.95, -0.95)]), PackedFloat32Array([0.07, 0.17, 0.08]), 9) # brows
	model.paint_by = Callable()
	model.use(Surface.LEATHER, Color("5e1f2c")).ball(Vector3(0.0, 0.0, -0.95), Vector3(1.75, 0.75, 2.0), 14, 0.05) # down its throat
	model.use(Surface.BONE, Color("e9e4cf"))
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var along := i / 8.0
			var z := lerpf(-2.3, -0.85, along)
			var share := (z + 2.35) / 4.95
			var wide := 1.2 * sin(PI * pow(share * 0.97 + 0.03, 0.62)) + 0.03
			var root := Vector3(side * wide * 0.94, 0.17, z)
			model.spar(root, root + Vector3(-side * 0.07, -0.5 - 0.3 * (i % 2), -0.06), 0.05, 0.003, 6)
		model.glow = 0.5
		model.use(Surface.GEM, Color("d8ff9a")).ball(Vector3(side * 0.78, 0.86, -1.5), Vector3.ONE * 0.3, 12)
		model.glow = 0.0
		model.use(Surface.GEM, Color("0a0c0a")).ball(Vector3(side * 0.8, 0.86, -1.625), Vector3.ONE * 0.15, 9)
		model.use(Surface.LEATHER, ANGLER.lightened(0.12)) # a fin on each side
		for j in 6:
			var root := Vector3(side * 1.12, -0.3, 0.3)
			var a := Vector3(side * 2.2, -0.05 - j * 0.16, 0.75 + 0.12 * sin(j * 1.3))
			var b := Vector3(side * 2.2, -0.21 - j * 0.16, 0.75 + 0.12 * sin(j * 1.3 + 1.3))
			model.triangle(root, a, b, Vector3.BACK)
			model.triangle(root, b, a, Vector3.FORWARD)
		model.use(Surface.BONE, Color("e9e4cf"))
	model.use(Surface.LEATHER, ANGLER.lightened(0.12))
	for half in 9: # its tail, and a fin with spines on its back
		var a := lerpf(-1.0, 1.0, half / 9.0)
		var b := lerpf(-1.0, 1.0, (half + 1) / 9.0)
		for face: float in [-1.0, 1.0]:
			model.quad(Vector3(0.0, a * 0.16, 2.5), Vector3(0.0, b * 0.16, 2.5), Vector3(0.0, b * 1.15, 3.55 + 0.2 * cos(b * 9.0)), Vector3(0.0, a * 1.15, 3.55 + 0.2 * cos(a * 9.0)), Vector3.RIGHT * face)
	for i in 6:
		var z := 0.1 + i * 0.36
		var top := 1.52 * sin(PI * pow((z + 2.35) / 4.95 * 0.97 + 0.03, 0.62)) + 0.05
		model.spar(Vector3(0.0, top, z), Vector3(0.0, top + 0.75 - i * 0.06, z + 0.38), 0.045, 0.006, 6)
	# The stalk. Its light's a part of its own.
	model.tube(PackedVector3Array([Vector3(0.0, 1.35, -1.2), Vector3(0.0, 2.15, -1.55), Vector3(0.0, 2.6, -2.3), Vector3(0.0, 2.4, -3.1), Vector3(0.0, 1.9, -3.45)]), PackedFloat32Array([0.12, 0.09, 0.065, 0.05, 0.04]), 9)


static func _warts(model: MeshMaker) -> void:
	model.paint_by = func(point: Vector3) -> Color:
		var wart := sin(point.x * 7.0 + sin(point.z * 5.0)) * sin(point.y * 8.0 + point.z * 3.0)
		return Color.WHITE.lerp(Color(1.9, 1.7, 1.5), smoothstep(0.45, 0.9, wart)).darkened(0.35 * smoothstep(-0.2, -0.8, wart))


## Its jaw, which turns round the model's place. It goes on at JAW_HINGE.
static func angler_jaw(model: MeshMaker) -> void:
	_warts(model)
	model.use(Surface.LEATHER, ANGLER.lightened(0.05))
	var rows: Array[PackedVector3Array] = []
	for i in 12:
		var along := i / 11.0
		var z := lerpf(-1.95, 0.25, along)
		var size := sin(PI * clampf(0.1 + along * 0.55, 0.0, 1.0))
		var row := PackedVector3Array()
		for j in 25:
			var turn := TAU * j / 24.0
			row.append(Vector3(sin(turn) * 1.17 * size, minf(cos(turn) * 0.6 * size, 0.06) - 0.1 * (1.0 - along), z))
		row.reverse()
		rows.append(row)
	model.shell(rows)
	model.paint_by = Callable()
	model.use(Surface.LEATHER, Color("7a2a38")).ball(Vector3(0.0, 0.02, -0.85), Vector3(1.1, 0.22, 1.6), 12)
	model.use(Surface.BONE, Color("e9e4cf"))
	for side: float in [-1.0, 1.0]:
		for i in 9:
			var along := i / 10.0
			var size := sin(PI * clampf(0.1 + along * 0.55, 0.0, 1.0))
			var root := Vector3(side * 1.1 * size, 0.0, lerpf(-1.9, 0.25, along))
			model.spar(root, root + Vector3(-side * 0.1, 0.62 + 0.38 * ((i + 1) % 2), 0.05), 0.055, 0.003, 6)


## The light it hunts with.
static func angler_lure(model: MeshMaker) -> void:
	model.glow = 0.85
	model.use(Surface.PLAIN, Color("9dffe0")).ball(Vector3.ZERO, Vector3.ONE * 0.42, 14)
	model.glow = 0.5
	for i in 5:
		var way := Vector3(sin(TAU * i / 5.0), -0.5, cos(TAU * i / 5.0)).normalized()
		model.tube(PackedVector3Array([way * 0.16, way * 0.4 + Vector3.DOWN * 0.1, way * 0.46 + Vector3.DOWN * 0.4]), PackedFloat32Array([0.03, 0.02, 0.005]), 5)
	model.glow = 0.0


# --- Where they live ------------------------------------------------------------------

## A rock like a tooth, worn smooth where something keeps swimming into it. About six metres high.
static func tooth_rock(model: MeshMaker) -> void:
	model.use(Surface.ROCK, AbyssProps.ROCK)
	model.tube(PackedVector3Array([Vector3(0.0, -0.4, 0.0), Vector3(0.05, 1.2, 0.0), Vector3(-0.08, 3.0, 0.1), Vector3(0.1, 4.8, 0.0), Vector3(0.3, 6.3, 0.1)]), PackedFloat32Array([1.5, 1.15, 1.0, 0.7, 0.12]), 14)
	for i in 5:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0 + model.random.randf() * 0.6)
		model.use(Surface.ROCK, AbyssProps.ROCK)
		model.ball(way * 1.25 + Vector3.UP * 0.1, Vector3(1.0, 0.7 + model.random.randf() * 0.6, 1.0), 10, 0.2)
		Coral.grow(model, Coral.CLUMP[i % Coral.CLUMP.size()], Coral.on(way * 1.0 + Vector3.UP * (2.6 + i * 0.45), (way + Vector3.UP * 0.4).normalized(), 0.0), 0.6, Coral.COLORS[(i * 3) % Coral.COLORS.size()], 0.25)


## Where an arm comes up: a ring of broken floor.
static func hole(model: MeshMaker) -> void:
	model.use(Surface.DIRT, Color("15181a")).lathe(Vector3.UP * 0.03, PackedVector2Array([Vector2(0.95, 0.0), Vector2(0.0, 0.01)]), 18)
	for i in 11:
		var turn := TAU * i / 11.0 + model.random.randf() * 0.25
		var way := Vector3(sin(turn), 0.0, cos(turn))
		var before := model.place
		model.place = before * Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -model.random.randf_range(0.15, 0.5)), way * model.random.randf_range(0.9, 1.15) + Vector3.UP * 0.1)
		model.use(Surface.ROCK, Color("6b7a78")).box(Vector3.ZERO, Vector3(model.random.randf_range(0.35, 0.6), 0.2, model.random.randf_range(0.4, 0.7)), 0.04)
		model.place = before


## The Drowned King's throne: one big shell, and two hundred years of coral.
static func throne(model: MeshMaker) -> void:
	model.use(Surface.PLASTER, PalaceProps.MARBLE)
	for i in 2:
		model.box(Vector3(0.0, 0.13 + i * 0.25, 0.1 - i * 0.15), Vector3(3.0 - i * 0.6, 0.26, 2.6 - i * 0.6), 0.04)
	model.box(Vector3(0.0, 0.85, -0.1), Vector3(1.35, 0.75, 1.2), 0.06)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 0.82, 1.1, -0.1), Vector3(0.3, 1.25, 1.3), 0.06)
		model.use(Surface.POLISHED, PalaceProps.BRONZE).ball(Vector3(side * 0.82, 1.82, 0.42), Vector3.ONE * 0.36, 12)
		model.use(Surface.PLASTER, PalaceProps.MARBLE)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.0, 1.1, -0.75))
	PalaceProps.shell(model, 2.5, Color("d8b4a4"), 0.5)
	model.place = before
	for i in 15:
		var turn := lerpf(-2.5, 2.5, i / 14.0)
		var spot := Vector3(sin(turn) * 1.25, 0.45 + 1.3 * absf(cos(turn * 0.6)) * (i % 3) * 0.5, -0.3 - 0.35 * cos(turn))
		Coral.grow(model, Coral.CLUMP[i % Coral.CLUMP.size()], Coral.on(spot, Vector3(sin(turn), 0.6, -cos(turn) * 0.4).normalized(), 0.0), 0.6, Coral.COLORS[(i * 2) % Coral.COLORS.size()])
