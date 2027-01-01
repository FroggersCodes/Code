@tool
class_name OreMaker
## Draws the things you forge weapons out of, standing on the ground and about as big as your two hands.

const CORAL_BLACK := Color("1d2226")


static func draw(model: MeshMaker, look: Stuff.Look) -> void:
	match look:
		Stuff.Look.IRON: _bars(model, Surface.IRON, Color("7e868e"))
		Stuff.Look.BRASS: _bars(model, Surface.POLISHED, ItemMaker.BRASS.lightened(0.08))
		Stuff.Look.HARDWOOD: _hardwood(model)
		Stuff.Look.CINDER_STEEL: _cinder_steel(model)
		Stuff.Look.HEARTFIRE: _heartfire(model)
		Stuff.Look.TWIN_LOCK: _twin_lock(model)
		Stuff.Look.BLACK_CORAL: _black_coral(model)
		Stuff.Look.MOONPEARL: _moonpearl(model)
		Stuff.Look.KEY_PIECE: key_piece(model, 0)
		Stuff.Look.DEEP_LIGHT: _deep_light(model)


## A bar with sloping sides, the way it comes out of the mould.
static func _bar(model: MeshMaker, middle: Vector3, size: Vector3, turned := 0.0) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, turned), middle)
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.0, 0.0), Vector2(0.94, 0.0), Vector2(1.0, 0.1), Vector2(0.86, 0.9), Vector2(0.8, 1.0), Vector2(0.0, 1.0)]:
		var row := PackedVector3Array()
		var half := Vector2(maxf(size.x * 0.5 * step.x, 0.0), maxf(size.z * 0.5 * (step.x if step.x < 0.9 else step.x), 0.0))
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
			row.append(Vector3(corner.x * half.x, step.y * size.y, corner.y * half.y))
		rows.append(row)
	for i in rows.size() - 1:
		for j in 4:
			var a := rows[i][j]
			var b := rows[i][j + 1]
			var c := rows[i + 1][j + 1]
			var d := rows[i + 1][j]
			var out := Vector3.DOWN if i == 0 else Vector3.UP if i == rows.size() - 2 else (a + b + c + d) * Vector3(1, 0, 1)
			model.quad(a, b, c, d, out)
	model.place = before


static func _bars(model: MeshMaker, surface: int, color: Color) -> void:
	for i in 2:
		model.use(surface, color.darkened(0.06 * i))
		_bar(model, Vector3(0.0, 0.0, -0.068 + i * 0.136), Vector3(0.34, 0.075, 0.12), 0.03 - 0.07 * i)
	model.use(surface, color.lightened(0.05))
	_bar(model, Vector3(0.0, 0.076, 0.0), Vector3(0.34, 0.075, 0.12), 0.5)


static func _hardwood(model: MeshMaker) -> void:
	for i in 3:
		model.use(Surface.WOOD, [Color("6a4028"), Color("7a4c30"), Color("5c3722")][i])
		model.box(Vector3([-0.066, 0.066, 0.0][i], 0.055 if i < 2 else 0.165, 0.0), Vector3(0.118, 0.105, 0.42), 0.008)
	model.use(Surface.ROPE, Color("b39a68"))
	for z: float in [-0.12, 0.12]:
		model.tube(PackedVector3Array([Vector3(-0.13, 0.005, z), Vector3(-0.132, 0.11, z), Vector3(-0.064, 0.222, z), Vector3(0.064, 0.222, z), Vector3(0.132, 0.11, z), Vector3(0.13, 0.005, z)]), PackedFloat32Array([0.009, 0.009, 0.009, 0.009, 0.009, 0.009]), 6)


static func _cinder_steel(model: MeshMaker) -> void:
	for i in 2:
		model.use(Surface.IRON, Color("2f2b2a").lightened(0.04 * i))
		_bar(model, Vector3(0.0, 0.078 * i, 0.0), Vector3(0.36, 0.08, 0.15), 0.1 + 0.55 * i)
	model.glow = 0.55
	model.use(Surface.PLAIN, Color("ff6a1c"))
	var before := model.place
	for i in 2: # it never quite cools down
		model.place = before * Transform3D(Basis(Vector3.UP, 0.1 + 0.55 * i), Vector3(0.0, 0.078 * i, 0.0))
		var last := Vector3(-0.15, 0.0815, 0.03)
		for j in 7:
			var next := Vector3(-0.15 + (j + 1) * 0.042, 0.0815, 0.04 * sin(j * 2.3 + i))
			model.spar(last, next, 0.004, 0.004, 5)
			last = next
			if j % 2: # down the front
				model.spar(Vector3(next.x, 0.07, 0.0655), Vector3(next.x + 0.012, 0.015, 0.0755), 0.0035, 0.002, 5)
	model.place = before
	model.glow = 0.0


## A piece of fire in an iron cage.
static func _heartfire(model: MeshMaker) -> void:
	model.glow = 0.75
	model.use(Surface.PLAIN, Color("ff8a24")).ball(Vector3(0.0, 0.17, 0.0), Vector3(0.17, 0.2, 0.17), 12, 0.22)
	model.glow = 1.0
	model.use(Surface.PLAIN, Color("ffd27a")).ball(Vector3(0.0, 0.16, 0.02), Vector3(0.11, 0.12, 0.15), 10, 0.2)
	model.glow = 0.0
	model.use(Surface.IRON, Color("2f2f31"))
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.1, 0.02), Vector2(0.06, 0.035), Vector2(0.0, 0.035)]), 14)
	for i in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0)
		model.tube(PackedVector3Array([out * 0.075 + Vector3.UP * 0.02, out * 0.118 + Vector3.UP * 0.09, out * 0.124 + Vector3.UP * 0.18, out * 0.085 + Vector3.UP * 0.275, out * 0.02 + Vector3.UP * 0.315]), PackedFloat32Array([0.008, 0.008, 0.008, 0.0075, 0.007]), 7)
	model.lathe(Vector3(0.0, 0.3, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.032, 0.0), Vector2(0.03, 0.022), Vector2(0.0, 0.03)]), 10)
	var ring := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 15:
		ring.append(Vector3(sin(TAU * i / 14.0) * 0.032, 0.36 + cos(TAU * i / 14.0) * 0.032, 0.0))
		radii.append(0.006)
	model.tube(ring, radii, 6, true)


## Off the nose of something big. It hasn't gone out yet.
static func _deep_light(model: MeshMaker) -> void:
	model.use(Surface.LEATHER, Color("4a3a42"))
	model.tube(PackedVector3Array([Vector3(0.0, 0.1, 0.0), Vector3(0.015, 0.16, 0.0), Vector3(0.05, 0.2, 0.0), Vector3(0.1, 0.205, 0.01)]), PackedFloat32Array([0.017, 0.012, 0.011, 0.014]), 9)
	model.glow = 0.55
	model.use(Surface.PLAIN, Color("8ff5d2")).ball(Vector3(0.0, 0.055, 0.0), Vector3.ONE * 0.115, 16)
	model.glow = 0.3
	for i in 6:
		var way := Vector3(sin(TAU * i / 6.0), 0.0, cos(TAU * i / 6.0))
		model.tube(PackedVector3Array([way * 0.045 + Vector3.UP * 0.035, way * 0.085 + Vector3.UP * 0.012, way * 0.12 + Vector3.DOWN * 0.03]), PackedFloat32Array([0.008, 0.006, 0.0015]), 6)
	model.glow = 0.0


static func _twin_lock(model: MeshMaker) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3.ONE * 3.0), Vector3(0.02, 0.09, 0.0))
	ItemMaker._lock(model, Vector3.ZERO, 1.0)
	model.glow = 0.5
	model.use(Surface.PLAIN, Color("ff6a1c"))
	model.box(Vector3(0.0045, -0.004, 0.0), Vector3(0.002, 0.003, 0.08), 0.0005)
	model.ball(Vector3(0.01, 0.012, -0.013), Vector3(0.012, 0.012, 0.014), 7)
	model.glow = 0.0
	model.place = before


static func _black_coral(model: MeshMaker) -> void:
	for i in 7:
		var turn := i * 2.4
		var lean := 0.25 + 0.5 * float(i % 4) / 3.0
		var way := Vector3(sin(turn) * lean, 1.0, cos(turn) * lean).normalized()
		var high := 0.2 + 0.1 * float((i * 5) % 7) / 6.0
		Forged._coral(model, way * 0.01, way * high, 0.0145, 6, CORAL_BLACK.lightened(0.03 * (i % 3)))
		model.glow = 0.6
		model.use(Surface.PLAIN, Forged.TIDE).ball(way * high, Vector3.ONE * 0.019, 7)
		model.glow = 0.0
	model.use(Surface.ROCK, Color("4b5354")).ball(Vector3(0.0, 0.012, 0.0), Vector3(0.17, 0.06, 0.15), 10, 0.25)


static func _moonpearl(model: MeshMaker) -> void:
	model.glow = 0.35
	model.use(Surface.GEM, Color("dff4ff")).ball(Vector3(0.0, 0.155, 0.0), Vector3.ONE * 0.2, 20)
	model.glow = 0.0
	model.use(Surface.BONE, Forged.CORAL) # held up by little coral fingers
	for i in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		model.tube(PackedVector3Array([out * 0.05 + Vector3.UP * 0.01, out * 0.1 + Vector3.UP * 0.045, out * 0.112 + Vector3.UP * 0.11, out * 0.098 + Vector3.UP * 0.155]), PackedFloat32Array([0.015, 0.0125, 0.01, 0.0065]), 7)
	model.ball(Vector3(0.0, 0.02, 0.0), Vector3(0.15, 0.05, 0.15), 10, 0.15)


## The Key of the Drowned, standing up: coral and old silver with a pearl in its handle.
static func key(model: MeshMaker) -> void:
	for i in 3:
		key_piece(model, i, false)


## One of its three pieces: the handle, the middle and the teeth. If it's `alone` it stands where the whole key would.
static func key_piece(model: MeshMaker, which: int, alone := true) -> void:
	var before := model.place
	if alone:
		model.place = before * Transform3D(Basis(Vector3.BACK, 0.22), Vector3(0.0, [-0.2, -0.03, 0.06][which], 0.0))
	match which:
		0:
			var ring := PackedVector3Array()
			var radii := PackedFloat32Array()
			for i in 19:
				var turn := TAU * i / 18.0
				ring.append(Vector3(sin(turn) * 0.078, 0.36 - cos(turn) * 0.085, 0.0))
				radii.append(0.0145 + 0.003 * sin(turn * 5.0))
			model.use(Surface.BONE, Forged.CORAL).tube(ring, radii, 9, true)
			for i in 7:
				var turn := PI + (i - 3) * 0.55
				var out := Vector3(sin(turn), -cos(turn), 0.0)
				model.spar(Vector3(0.0, 0.36, 0.0) + out * 0.085, Vector3(0.0, 0.36, 0.0) + out * (0.115 + 0.012 * (i % 2)), 0.0095, 0.006, 7)
				model.ball(Vector3(0.0, 0.36, 0.0) + out * (0.117 + 0.012 * (i % 2)), Vector3.ONE * 0.018, 7)
			model.glow = 0.35
			model.use(Surface.GEM, Color("dff4ff")).ball(Vector3(0.0, 0.36, 0.0), Vector3.ONE * 0.085, 14)
			model.glow = 0.0
			model.use(Surface.POLISHED, Forged.SILVER.darkened(0.15)).lathe(Vector3(0.0, 0.225, 0.0), PackedVector2Array([Vector2(0.013, 0.0), Vector2(0.022, 0.01), Vector2(0.024, 0.03), Vector2(0.015, 0.05)]), 12)
		1:
			model.use(Surface.POLISHED, Forged.SILVER.darkened(0.15)).spar(Vector3(0.0, 0.11, 0.0), Vector3(0.0, 0.235, 0.0), 0.013, 0.0125, 10)
			Forged._coral(model, Vector3(0.0, 0.12, 0.012), Vector3(0.0, 0.215, -0.01), 0.0055, 5)
			for y: float in [0.118, 0.21]:
				model.use(Surface.POLISHED, Forged.SILVER).lathe(Vector3(0.0, y, 0.0), PackedVector2Array([Vector2(0.013, 0.0), Vector2(0.0185, 0.004), Vector2(0.0185, 0.012), Vector2(0.013, 0.016)]), 12)
		2:
			model.use(Surface.POLISHED, Forged.SILVER.darkened(0.15)).spar(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.12, 0.0), 0.0115, 0.013, 10)
			for i in 3: # the teeth are like a trident
				model.box(Vector3(0.042, 0.018 + i * 0.03, 0.0), Vector3(0.07 - 0.012 * (i % 2), 0.014, 0.016), 0.003)
				model.spar(Vector3(0.074 - 0.01 * (i % 2), 0.018 + i * 0.03, 0.0), Vector3(0.098 - 0.01 * (i % 2), 0.018 + i * 0.03, 0.0), 0.0095, 0.001, 6)
			model.box(Vector3(0.05, 0.048, 0.0), Vector3(0.014, 0.074, 0.013), 0.003)
	model.place = before


## On its own, for lying about.
static func part(look: Stuff.Look) -> MeshInstance3D:
	return Kit.part(StringName("stuff%d" % look), draw.bind(look))
