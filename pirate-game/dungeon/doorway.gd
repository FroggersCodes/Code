@tool
class_name Doorway
## What goes round the openings between rooms and tunnels: old timbers, a stone arch, bones or coral. It
## hides where the rock has been cut. The middle of the doorstep is at the origin, and the room is
## on the +Z side.

const Look := Hollow.Look

static var _meshes: Dictionary[Look, ArrayMesh] = {}


## They're all the same, so each one only gets drawn once.
static func frame(look: Look) -> MeshInstance3D:
	if look not in _meshes:
		var model := MeshMaker.new(11 + look)
		match look:
			Look.MINE: _timbers(model)
			Look.FOUNDRY: _stones(model)
			Look.HEART: _bones(model)
			Look.REEF: ReefProps.doorway(model)
			Look.PALACE: PalaceProps.doorway(model)
			Look.ABYSS: AbyssProps.doorway(model)
		_meshes[look] = model.build()
	var instance := MeshInstance3D.new()
	instance.mesh = _meshes[look]
	return instance


## How far in from the middle the sides are, for bumping into.
static func add_solids(body: StaticBody3D) -> void:
	for side: float in [-1.0, 1.0]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.9, 4.0, 1.0)
		shape.shape = box
		shape.position = Vector3(side * 2.15, 1.8, 0.0)
		body.add_child(shape)


static func _timbers(model: MeshMaker) -> void:
	var random := model.random
	var wood := func() -> Color: return Buildings.GREY_WOOD.lerp(Color("5b4632"), random.randf()).darkened(random.randf() * 0.2)
	for side: float in [-1.0, 1.0]:
		for deep: float in [-0.42, 0.34]: # two sets of props, one behind the other
			model.use(Surface.WOOD, wood.call())
			model.place = Transform3D(Basis(Vector3.BACK, side * 0.045) * Basis(Vector3.UP, random.randf_range(-0.06, 0.06)), Vector3(side * 1.86, 1.42, deep))
			model.box(Vector3.ZERO, Vector3(0.4, 3.5, 0.38), 0.035)
		model.place = Transform3D(Basis(Vector3.BACK, side * 0.78), Vector3(side * 1.42, 2.78, 0.36)) # a brace into the corner
		model.use(Surface.WOOD, wood.call()).box(Vector3.ZERO, Vector3(0.2, 1.15, 0.2), 0.02)
		model.place = Transform3D.IDENTITY
		for i in 4: # boards keeping the rock back
			var x := 2.12 + i * 0.27
			model.place = Transform3D(Basis(Vector3.BACK, random.randf_range(-0.03, 0.03)), Vector3(side * x, 1.6 + random.randf_range(-0.2, 0.2), 0.04 + 0.03 * (i % 2)))
			model.use(Surface.WOOD, wood.call()).box(Vector3.ZERO, Vector3(0.26, 3.9, 0.07), 0.012)
	for deep: float in [-0.42, 0.34]:
		model.place = Transform3D(Basis(Vector3.BACK, random.randf_range(-0.025, 0.025)), Vector3(0.0, 3.3, deep))
		model.use(Surface.WOOD, wood.call()).box(Vector3.ZERO, Vector3(4.9, 0.42, 0.42), 0.04)
	for i in 5:
		model.place = Transform3D(Basis(Vector3.BACK, random.randf_range(-0.02, 0.02)), Vector3(random.randf_range(-0.12, 0.12), 3.62 + i * 0.27, 0.05 + 0.03 * (i % 2)))
		model.use(Surface.WOOD, wood.call()).box(Vector3.ZERO, Vector3(5.5 - i * 0.35 + random.randf_range(-0.2, 0.2), 0.26, 0.07), 0.012)
	model.place = Transform3D.IDENTITY
	model.use(Surface.IRON, Fittings.RUST)
	for side: float in [-1.0, 1.0]: # straps round the joints
		model.box(Vector3(side * 1.84, 3.28, 0.34), Vector3(0.12, 0.47, 0.47), 0.01)
		model.box(Vector3(side * 1.84, 2.7, 0.34), Vector3(0.45, 0.09, 0.43), 0.01)
		for y: float in [3.18, 3.4]:
			model.ball(Vector3(side * 1.84, y, 0.585), Vector3(0.075, 0.075, 0.05), 7)


static func _stones(model: MeshMaker) -> void:
	var random := model.random
	const STONE := Color("6d645d")
	for side: float in [-1.0, 1.0]:
		var y := -0.3
		for high: float in [0.55, 0.62, 0.58, 0.65]:
			model.use(Surface.MASONRY, STONE.darkened(random.randf() * 0.16))
			var wide := 0.98 if y < 0.0 else 0.88
			model.box(Vector3(side * (1.64 + wide * 0.5), y + high * 0.5, 0.0), Vector3(wide, high * 0.985, 1.16 if y < 0.0 else 1.04), 0.035)
			y += high
		model.use(Surface.MASONRY, STONE.lightened(0.06)) # where the arch starts
		model.box(Vector3(side * 2.1, y + 0.07, 0.0), Vector3(1.06, 0.15, 1.18), 0.03)
	const WEDGES := 13
	for i in WEDGES:
		var angle := PI * (i + 0.5) / WEDGES
		var here := Vector3(cos(angle) * 1.62, 2.24 + sin(angle) * 1.5, 0.0)
		var out := Vector3(cos(angle) * 1.5, sin(angle) * 1.62, 0.0).normalized()
		@warning_ignore("integer_division")
		var is_key := i == WEDGES / 2
		var tall := 1.08 if is_key else 0.84 + 0.05 * (i % 2)
		model.place = Transform3D(Basis(Vector3.BACK, out.angle_to(Vector3.UP) * (-1.0 if out.x > 0.0 else 1.0)), here + out * tall * 0.5)
		model.use(Surface.MASONRY, STONE.darkened(random.randf() * 0.18).lightened(0.08 if is_key else 0.0))
		model.box(Vector3.ZERO, Vector3(0.44 if is_key else 0.46, tall, 1.2 if is_key else 1.02), 0.03)
	model.place = Transform3D.IDENTITY
	model.use(Surface.IRON, Fittings.IRON) # an iron band all the way round, and rings to tie things to
	var band := PackedVector3Array()
	for i in 21:
		var angle := PI * i / 20.0
		band.append(Vector3(cos(angle) * 2.0, 2.24 + sin(angle) * 1.88, 0.55))
	model.tube(band, Fittings._same(0.035, 21), 6)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 2.08, 1.25, 0.0), Vector3(0.94, 0.13, 1.1), 0.012)
		var ring := PackedVector3Array()
		for i in 11:
			ring.append(Vector3(side * 2.08 + 0.1 * sin(TAU * i / 10.0), 1.15 + 0.1 * cos(TAU * i / 10.0), 0.58))
		model.tube(ring, Fittings._same(0.017, 11), 6, false)
	model.place = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 4.18, 0.62))
	Bones.skull(model, 0.42, Color("8c8577"), 0.8, 0.8)
	Bones.eyes(model, 0.42, Fittings.EMBER)
	model.place = Transform3D.IDENTITY


static func _bones(model: MeshMaker) -> void:
	var random := model.random
	const WEDGES := 17
	for i in WEDGES: # columns of basalt that the opening was broken through
		var share := float(i) / (WEDGES - 1)
		var angle := lerpf(-0.42, PI + 0.42, share)
		var here := Vector3(cos(angle) * 1.95, 1.9 + sin(angle) * 2.05, 0.0)
		var way := Vector3(cos(angle), sin(angle), 0.0)
		model.place = Transform3D(Basis(Vector3.BACK, angle - PI * 0.5 + random.randf_range(-0.12, 0.12)), here + way * 0.42)
		model.use(Surface.ROCK, Fittings.BASALT.darkened(random.randf() * 0.25))
		var wide := random.randf_range(0.34, 0.44)
		model.spar(Vector3(0.0, -0.62 - random.randf() * 0.12, 0.0), Vector3(0.0, 0.7, 0.0), wide, wide * 0.94, 6)
		model.place.origin.z = 0.38
		model.use(Surface.ROCK, Fittings.BASALT.darkened(random.randf() * 0.3))
		model.spar(Vector3(0.0, -0.45 - random.randf() * 0.15, 0.0), Vector3(0.0, 0.62, 0.0), wide * 0.8, wide * 0.75, 6)
	model.place = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]: # the jaws of something enormous
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 13:
			var share := i / 12.0
			path.append(Vector3(side * (2.02 * cos(share * 1.42) + 0.12 * sin(share * PI)), -0.4 + 4.55 * sin(share * 1.5), 0.72 + 0.12 * sin(share * PI)))
			radii.append(lerpf(0.27, 0.1, share) * (1.15 if i in [0, 1] else 1.0))
		model.use(Surface.BONE, Bones.OLD_BONE.darkened(0.12)).tube(path, radii, 10)
		for i in range(3, 11): # with its teeth still in
			var out := Vector3(-side, 0.12, 0.35).normalized()
			model.use(Surface.BONE, Bones.OLD_BONE.lightened(0.04))
			model.spar(path[i] + out * radii[i] * 0.6, path[i] + out * (radii[i] + lerpf(0.3, 0.16, i / 11.0)), 0.07, 0.012, 7)
	model.place = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.2), Vector3(0.0, 4.3, 0.86))
	Bones.skull(model, 0.62, Bones.OLD_BONE.darkened(0.08), 1.0, 0.7)
	Bones.eyes(model, 0.62, Fittings.EMBER)
	model.place = Transform3D.IDENTITY
