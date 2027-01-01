class_name Props
## Things in the dungeon that you can use, smash or fight over. They stand at the model's `place` with
## their front facing +Z.

const CLAY := Color("9a5f3f")
const POWDER := Color("6b3a2c")
## What a strongbox's bands are made of, from the worst to the best.
const BANDS: Array = [[Surface.IRON, Color("6b4a38")], [Surface.IRON, Color("6b4a38")], [Surface.POLISHED, Color("b07a3c")], [Surface.POLISHED, Color("b9bcc4")], [Surface.POLISHED, Color("d9ab45")]]
const STRONGBOX_HINGE := Vector3(0.0, 0.5, -0.37)


# --- To smash -------------------------------------------------------------------------

static func urn(model: MeshMaker) -> void:
	model.use(Surface.PLASTER, CLAY)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.13, 0.0), Vector2(0.15, 0.03), Vector2(0.24, 0.2), Vector2(0.27, 0.34), Vector2(0.24, 0.48), Vector2(0.15, 0.58), Vector2(0.12, 0.64), Vector2(0.17, 0.7), Vector2(0.175, 0.72), Vector2(0.13, 0.71), Vector2(0.09, 0.6)]), 16)
	model.use(Surface.PLASTER, CLAY.darkened(0.45))
	for y: float in [0.25, 0.43]:
		var wide := 0.262 if y < 0.3 else 0.262
		model.lathe(Vector3.UP * y, PackedVector2Array([Vector2(wide - 0.01, 0.0), Vector2(wide + 0.006, 0.006), Vector2(wide + 0.006, 0.03), Vector2(wide - 0.01, 0.036)]), 16)
	for side: float in [-1.0, 1.0]:
		var path := PackedVector3Array([Vector3(side * 0.13, 0.64, 0.0), Vector3(side * 0.24, 0.65, 0.0), Vector3(side * 0.285, 0.55, 0.0), Vector3(side * 0.23, 0.46, 0.0)])
		model.use(Surface.PLASTER, CLAY.darkened(0.1)).tube(path, PackedFloat32Array([0.022, 0.022, 0.022, 0.022]), 7)


## Fat and low, with a lid that's a face.
static func jar(model: MeshMaker) -> void:
	const STONE := Color("7d7266")
	model.use(Surface.PLASTER, STONE)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.23, 0.06), Vector2(0.28, 0.2), Vector2(0.28, 0.32), Vector2(0.22, 0.45), Vector2(0.18, 0.48)]), 16)
	model.use(Surface.PLASTER, STONE.darkened(0.2)).lathe(Vector3.UP * 0.47, PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.21, 0.03), Vector2(0.17, 0.06)]), 16)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.6, 0.0))
	Bones.skull(model, 0.22, Color("a89a82"), 0.5, 0.8)
	model.place = before


## A keg of gunpowder. Don't stand next to it.
static func powder_barrel(model: MeshMaker) -> void:
	Buildings.barrel(model, Vector3.ZERO, 1.0, POWDER)
	model.use(Surface.PAINTED, Color("c9b48a"))
	for side: float in [-1.0, 1.0]:
		var before := model.place
		model.place = before * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI) * Basis(Vector3.UP, PI), Vector3(0.0, 0.52, side * 0.375))
		Bones.skull(model, 0.2, Color("d8c79c"), 0.45, 0.8)
		model.place = before
		Bones.long_bone(model, Vector3(-0.17, 0.32, side * 0.385), Vector3(0.17, 0.45, side * 0.385), 0.014, Color("d8c79c"))
		Bones.long_bone(model, Vector3(0.17, 0.32, side * 0.39), Vector3(-0.17, 0.45, side * 0.39), 0.014, Color("d8c79c"))
	model.use(Surface.ROPE, Color("8d7a52"))
	model.tube(PackedVector3Array([Vector3(0.05, 0.98, 0.0), Vector3(0.06, 1.08, 0.0), Vector3(0.12, 1.12, 0.02), Vector3(0.17, 1.07, 0.03)]), PackedFloat32Array([0.014, 0.014, 0.013, 0.012]), 6)


## A stack of skulls on a stake, with something burning in it. It wakes the dead.
static func skull_stake(model: MeshMaker) -> void:
	model.use(Surface.ROCK, HeartProps.BLACK.lightened(0.05))
	for i in 6:
		var out := Vector3(cos(TAU * i / 6.0), 0.0, sin(TAU * i / 6.0))
		model.spar(out * 0.42 + Vector3.DOWN * 0.3, out * 0.34 + Vector3.UP * (0.3 + 0.12 * (i % 3)), 0.21, 0.19, 6)
	model.use(Surface.WOOD, Fittings.BLACK_WOOD).spar(Vector3.ZERO, Vector3(0.0, 2.65, 0.0), 0.12, 0.07, 9)
	for side: float in [-1.0, 1.0]:
		var horn := PackedVector3Array()
		for i in 7:
			var share := i / 6.0
			horn.append(Vector3(side * (0.1 + 0.62 * sin(share * 1.7)), 1.92 + 0.75 * share * share, 0.0))
		model.use(Surface.HORN, Color("4c4038")).tube(horn, PackedFloat32Array([0.075, 0.07, 0.062, 0.052, 0.04, 0.026, 0.008]), 8)
	model.use(Surface.CLOTH, Color("5a1f1c"))
	for i in 3: # rags tied round it
		model.lathe(Vector3.UP * (1.2 + i * 0.05), PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.15, 0.03), Vector2(0.1, 0.06)]), 9)
	var before := model.place
	for step: Array in [[0.62, 0.62, 0.0], [1.1, 0.5, 0.25], [1.56, 0.44, -0.2], [2.1, 0.66, 0.0]]:
		model.place = before * Transform3D(Basis(Vector3.UP, PI + step[2]) * Basis(Vector3.RIGHT, 0.08), Vector3(0.0, step[0], 0.12))
		Bones.skull(model, step[1], Bones.OLD_BONE.darkened(0.1), 0.6, 0.8)
		Bones.eyes(model, step[1], SkeletonMaker.EYES[4])
	model.place = before


# --- To open --------------------------------------------------------------------------

## A low iron box that's bolted to the floor, so you can only take what's in it. Better ones have brighter bands.
static func strongbox(model: MeshMaker, rank: int) -> void:
	var band: Array = BANDS[clampi(rank, 1, BANDS.size()) - 1]
	const WIDE := 1.16
	const DEEP := 0.74
	const HIGH := 0.44
	model.use(Surface.IRON, Color("45464b"))
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(0.0, HIGH * 0.5 + 0.06, side * (DEEP * 0.5 - 0.035)), Vector3(WIDE, HIGH, 0.07), 0.012)
		model.box(Vector3(side * (WIDE * 0.5 - 0.035), HIGH * 0.5 + 0.06, 0.0), Vector3(0.07, HIGH, DEEP - 0.14), 0.012)
	model.box(Vector3(0.0, 0.06, 0.0), Vector3(WIDE, 0.08, DEEP), 0.01)
	for side: float in [-1.0, 1.0]: # feet with bolts through them
		model.use(Surface.IRON, Fittings.RUST).box(Vector3(side * (WIDE * 0.5 + 0.07), 0.03, 0.0), Vector3(0.24, 0.06, DEEP * 0.94), 0.012)
		for z: float in [-0.24, 0.24]:
			model.use(Surface.IRON, Color("2c2c30")).lathe(Vector3(side * (WIDE * 0.5 + 0.11), 0.055, z), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.055, 0.0), Vector2(0.055, 0.05), Vector2(0.045, 0.06), Vector2(0.0, 0.06)]), 6)
	model.use(band[0], band[1])
	for side: float in [-1.0, 1.0]:
		for y: float in [0.12, HIGH + 0.02]:
			model.box(Vector3(0.0, y, side * DEEP * 0.5), Vector3(WIDE + 0.03, 0.07, 0.03), 0.006)
		for x: float in [-0.52, -0.19, 0.19, 0.52]:
			model.box(Vector3(x, HIGH * 0.5 + 0.06, side * DEEP * 0.5), Vector3(0.075, HIGH, 0.026), 0.006)
			for y: float in [0.12, HIGH * 0.5 + 0.07, HIGH + 0.02]:
				model.ball(Vector3(x, y, side * (DEEP * 0.5 + 0.02)), Vector3(0.042, 0.042, 0.03), 6)
	model.use(Surface.IRON, Color("2c2c30")) # the lock
	model.box(Vector3(0.0, 0.34, DEEP * 0.5 + 0.035), Vector3(0.24, 0.26, 0.06), 0.02)
	model.use(band[0], band[1]).lathe(Vector3(0.0, 0.36, DEEP * 0.5 + 0.068), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.02, 0.0)]), 8)
	model.box(Vector3(0.0, 0.33, DEEP * 0.5 + 0.068), Vector3(0.022, 0.09, 0.012), 0.0)
	Riches.pile(model, Vector3(0.0, 0.3, 0.0), Vector2(WIDE - 0.18, DEEP - 0.18), 0.2, rank)


## Its flat lid, measured from the hinge.
static func strongbox_lid(model: MeshMaker, rank: int) -> void:
	var band: Array = BANDS[clampi(rank, 1, BANDS.size()) - 1]
	model.use(Surface.IRON, Color("4b4c52")).box(Vector3(0.0, 0.045, 0.37), Vector3(1.2, 0.09, 0.78), 0.03)
	model.use(band[0], band[1])
	for x: float in [-0.52, -0.19, 0.19, 0.52]:
		model.box(Vector3(x, 0.05, 0.37), Vector3(0.075, 0.112, 0.8), 0.01)
		for z: float in [0.08, 0.37, 0.66]:
			model.ball(Vector3(x, 0.108, z), Vector3(0.045, 0.03, 0.045), 6)
	for side: float in [-1.0, 1.0]: # handles
		model.tube(PackedVector3Array([Vector3(side * 0.1 - 0.08, 0.09, 0.56), Vector3(side * 0.1 - 0.06, 0.15, 0.56), Vector3(side * 0.1 + 0.06, 0.15, 0.56), Vector3(side * 0.1 + 0.08, 0.09, 0.56)]), Fittings._same(0.014, 4), 6)


static func key(model: MeshMaker) -> void:
	model.use(Surface.POLISHED, Color("d2a24a"))
	var ring := PackedVector3Array()
	for i in 17:
		ring.append(Vector3(cos(TAU * i / 16.0) * 0.1, 0.3 + sin(TAU * i / 16.0) * 0.1, 0.0))
	model.tube(ring, Fittings._same(0.02, 17), 8, false)
	model.spar(Vector3(0.0, 0.2, 0.0), Vector3(0.0, -0.22, 0.0), 0.022, 0.02, 8)
	for i in 3:
		model.box(Vector3(0.05, -0.2 + i * 0.05, 0.0), Vector3(0.09 - 0.02 * (i % 2), 0.028, 0.022), 0.003)
	model.lathe(Vector3.UP * 0.16, PackedVector2Array([Vector2(0.02, 0.0), Vector2(0.036, 0.012), Vector2(0.036, 0.028), Vector2(0.02, 0.04)]), 10)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.3, 0.0))
	Bones.skull(model, 0.09, Bones.BONE, 0.4)
	model.place = before


# --- To break through -----------------------------------------------------------------

## Rough stones piled up in a doorway, with light showing in the cracks.
static func weak_wall(model: MeshMaker) -> void:
	model.use(Surface.ROCK, Color("5d5751"))
	for row in 6:
		var high := 0.66
		var y := row * high * 0.92 + 0.28
		var count := 5 + row % 2
		for i in count:
			var x := (i - (count - 1) * 0.5) * 3.9 / count
			if absf(x) > 1.95:
				continue
			model.use(Surface.ROCK, Color("5d5751").lightened(model.random.randf() * 0.12).darkened(model.random.randf() * 0.1))
			model.ball(Vector3(x + model.random.randf_range(-0.06, 0.06), y, model.random.randf_range(-0.08, 0.08)), Vector3(4.1 / count, high, model.random.randf_range(0.66, 0.9)), 9, 0.14)
	model.glow = 0.045
	model.use(Surface.MAGMA, Color("8a4a2a"))
	model.box(Vector3(0.0, 1.8, -0.02), Vector3(3.8, 3.5, 0.05), 0.0)
	model.glow = 0.0


# --- Shrines --------------------------------------------------------------------------

static func pedestal(model: MeshMaker) -> void:
	model.use(Surface.MASONRY, Color("5c5552"))
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.62, 0.0), Vector2(0.62, 0.16), Vector2(0.52, 0.2), Vector2(0.36, 0.34), Vector2(0.32, 0.8), Vector2(0.44, 0.98), Vector2(0.52, 1.02), Vector2(0.52, 1.1), Vector2(0.42, 1.1), Vector2(0.36, 1.03), Vector2(0.0, 1.01)]), 8)
	model.use(Surface.IRON, Fittings.IRON)
	model.lathe(Vector3.UP * 0.56, PackedVector2Array([Vector2(0.34, 0.0), Vector2(0.38, 0.01), Vector2(0.38, 0.09), Vector2(0.34, 0.1)]), 8)
	for i in 4:
		var out := Vector3(cos(TAU * i / 4.0), 0.0, sin(TAU * i / 4.0))
		var before := model.place
		model.place = before * Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), out * 0.4 + Vector3.UP * 0.62)
		Bones.skull(model, 0.17, Bones.OLD_BONE.darkened(0.15), 0.4, 0.8)
		model.place = before


## The mark of a brand: a ring with a jagged letter in it. It's white, and glows in any colour.
static func rune(model: MeshMaker, which: int) -> void:
	model.glow = 1.0
	model.use(Surface.PLAIN, Color.WHITE)
	var ring := PackedVector3Array()
	for i in 25:
		ring.append(Vector3(cos(TAU * i / 24.0), sin(TAU * i / 24.0), 0.0) * 0.27)
	model.tube(ring, Fittings._same(0.014, 25), 6, false)
	model.random.seed = which * 7717 + 5
	var spots := PackedVector3Array()
	var turn := model.random.randf() * TAU
	for i in 5 + which % 3:
		turn += model.random.randf_range(1.7, 2.9)
		spots.append(Vector3(cos(turn), sin(turn), 0.0) * model.random.randf_range(0.09, 0.21))
	for i in range(1, spots.size()):
		model.spar(spots[i - 1], spots[i], 0.021, 0.015, 6)
	model.glow = 0.0


## A slab of black stone with a skull on top. A rune goes on the front, 1.42 m up.
static func omen_stone(model: MeshMaker) -> void:
	model.use(Surface.ROCK, Fittings.BASALT.lightened(0.06))
	var before := model.place
	for i in 5: # rubble round its foot
		var angle := TAU * i / 5.0 + 0.5
		model.ball(Vector3(cos(angle) * 0.7, 0.04, sin(angle) * 0.34), Vector3(0.6, 0.36, 0.46), 8, 0.2)
	model.use(Surface.MASONRY, Fittings.BASALT.lightened(0.09))
	model.box(Vector3(0.0, 1.1, 0.0), Vector3(1.24, 2.3, 0.4), 0.07)
	model.use(Surface.MASONRY, Fittings.BASALT.darkened(0.2))
	model.box(Vector3(0.0, 1.42, 0.2), Vector3(0.94, 1.06, 0.05), 0.02)
	model.use(Surface.IRON, Fittings.RUST)
	for y: float in [0.55, 2.12]:
		model.box(Vector3(0.0, y, 0.0), Vector3(1.32, 0.1, 0.48), 0.02)
	model.place = before * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 2.5, 0.02))
	Bones.skull(model, 0.42, Bones.OLD_BONE, 0.8, 0.8)
	Bones.eyes(model, 0.42, Fittings.EMBER)
	model.place = before


## A mark that glows in any colour. How bright it is goes in the colour's alpha.
static func glowing(mark: Mesh, color: Color) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://dungeon/props/rune.gdshader")
	paint.set_shader_parameter("tint", color)
	var part := MeshInstance3D.new()
	part.mesh = mark
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


# --- The way out ----------------------------------------------------------------------

## A round platform on chains that go up into the dark.
static func lift(model: MeshMaker) -> void:
	model.use(Surface.PLANKS, Fittings.BLACK_WOOD.lightened(0.2))
	model.lathe(Vector3.UP * 0.02, PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.42, 0.0), Vector2(1.42, 0.12), Vector2(0.0, 0.12)]), 24)
	model.use(Surface.IRON, Fittings.RUST)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(1.4, 0.0), Vector2(1.52, 0.0), Vector2(1.52, 0.18), Vector2(1.4, 0.18), Vector2(1.4, 0.0)]), 24)
	for i in 4:
		var out := Vector3(cos(TAU * (i + 0.5) / 4.0), 0.0, sin(TAU * (i + 0.5) / 4.0))
		model.use(Surface.IRON, Fittings.IRON).ball(out * 1.44 + Vector3.UP * 0.22, Vector3.ONE * 0.18, 8)
		Fittings.chain(model, out * 1.44 + Vector3.UP * 0.22, out * 0.16 + Vector3.UP * 4.2, 0.24)
	model.use(Surface.IRON, Fittings.IRON).ball(Vector3.UP * 4.3, Vector3(0.44, 0.3, 0.44), 10)
	Fittings.chain(model, Vector3.UP * 4.3, Vector3.UP * 10.5, 0.4)


## A shaft of light from above.
static func beam(high: float, wide: float, color: Color) -> MeshInstance3D:
	var cone := CylinderMesh.new()
	cone.height = high
	cone.top_radius = wide * 0.62
	cone.bottom_radius = wide
	cone.radial_segments = 28
	cone.cap_top = false
	cone.cap_bottom = false
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://dungeon/props/beam.gdshader")
	paint.set_shader_parameter("tint", color)
	paint.set_shader_parameter("cloud_map", preload("res://textures/clouds.webp"))
	var part := MeshInstance3D.new()
	part.mesh = cone
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position.y = high * 0.5
	return part


# --- Riddles --------------------------------------------------------------------------

## A bowl on a pillar, with a skull for each side. The fire goes 1.32 m up.
static func fire_bowl(model: MeshMaker) -> void:
	model.use(Surface.MASONRY, Color("625a55"))
	model.lathe(Vector3.DOWN * 0.1, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.52, 0.0), Vector2(0.52, 0.22), Vector2(0.36, 0.3), Vector2(0.27, 0.42), Vector2(0.24, 0.98), Vector2(0.32, 1.08)]), 12)
	model.use(Surface.IRON, Fittings.IRON)
	model.lathe(Vector3.UP * 0.96, PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.34, 0.06), Vector2(0.5, 0.22), Vector2(0.53, 0.3), Vector2(0.48, 0.3), Vector2(0.4, 0.18), Vector2(0.0, 0.12)]), 16)
	for i in 4:
		var angle := TAU * i / 4.0 + 0.4
		var before := model.place
		model.place = before * Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO)
		model.use(Surface.IRON, Fittings.IRON).spar(Vector3(0.0, 1.1, 0.46), Vector3(0.0, 1.4, 0.58), 0.022, 0.006, 6)
		model.place = before
	model.use(Surface.CHARRED, Color("3a322c"))
	for i in 6:
		var way := Vector3(cos(i * 1.7), 0.25, sin(i * 1.7))
		model.spar(Vector3(0.0, 1.14, 0.0) - way * 0.22, Vector3(0.0, 1.16, 0.0) + way * 0.26, 0.04, 0.035, 6)


## A bell in a frame. The bell itself is separate, so it can swing.
static func bell_frame(model: MeshMaker) -> void:
	model.use(Surface.WOOD, Fittings.BLACK_WOOD.lightened(0.05))
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 0.62, 1.05, 0.0), Vector3(0.17, 2.3, 0.2), 0.02)
		model.box(Vector3(side * 0.62, 0.06, 0.0), Vector3(0.3, 0.16, 0.95), 0.02)
		for way: float in [-1.0, 1.0]:
			model.spar(Vector3(side * 0.62, 0.8, way * 0.06), Vector3(side * 0.62, 0.12, way * 0.42), 0.055, 0.055, 6)
		model.spar(Vector3(side * 0.62, 1.75, 0.0), Vector3(side * 0.28, 2.12, 0.0), 0.05, 0.05, 6)
	model.box(Vector3(0.0, 2.2, 0.0), Vector3(1.72, 0.2, 0.24), 0.02)
	model.use(Surface.IRON, Fittings.IRON)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 0.62, 2.2, 0.0), Vector3(0.22, 0.24, 0.28), 0.01)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 2.46, 0.0))
	Bones.skull(model, 0.26, Bones.OLD_BONE, 0.5)
	model.place = before


## Hangs from the origin.
static func bell(model: MeshMaker) -> void:
	model.use(Surface.POLISHED, Color("9a7a3c"))
	model.lathe(Vector3.DOWN * 0.78, PackedVector2Array([Vector2(0.33, 0.02), Vector2(0.36, 0.0), Vector2(0.37, 0.05), Vector2(0.3, 0.16), Vector2(0.24, 0.32), Vector2(0.215, 0.5), Vector2(0.17, 0.6), Vector2(0.05, 0.65)]), 20)
	model.use(Surface.POLISHED, Color("5c4722")).lathe(Vector3.DOWN * 0.78, PackedVector2Array([Vector2(0.05, 0.6), Vector2(0.15, 0.55), Vector2(0.2, 0.32), Vector2(0.27, 0.16), Vector2(0.33, 0.02)]), 20)
	model.use(Surface.POLISHED, Color("80622c"))
	for y: float in [-0.6, -0.36]:
		var wide := 0.29 if y < -0.5 else 0.238
		model.lathe(Vector3.UP * y, PackedVector2Array([Vector2(wide - 0.02, 0.0), Vector2(wide + 0.012, 0.01), Vector2(wide + 0.012, 0.03), Vector2(wide - 0.02, 0.04)]), 20)
	model.use(Surface.IRON, Fittings.IRON)
	model.spar(Vector3(0.0, -0.16, 0.0), Vector3(0.0, 0.0, 0.0), 0.045, 0.06, 8)
	model.spar(Vector3(0.0, -0.3, 0.0), Vector3(0.0, -0.76, 0.0), 0.014, 0.018, 6)
	model.ball(Vector3(0.0, -0.78, 0.0), Vector3(0.11, 0.12, 0.11), 9)


static func powder_keg(model: MeshMaker) -> void:
	Buildings.barrel(model, Vector3.ZERO, 0.52, POWDER)


## Enough of the roof to fill a doorway.
static func rubble_plug(model: MeshMaker) -> void:
	var random := model.random
	for i in 64:
		var high := random.randf()
		var wide := lerpf(2.5, 1.75, high)
		var spot := Vector3(random.randf_range(-wide, wide), 0.1 + high * 3.9, random.randf_range(-0.5, 0.35) + (1.0 - high) * random.randf_range(0.0, 1.3))
		var size := random.randf_range(0.55, 1.25) * lerpf(1.0, 0.8, high)
		model.use(Surface.ROCK, Color("6b635c").lerp(Color("4d4744"), random.randf()))
		model.ball(spot, Vector3(size, size * random.randf_range(0.6, 0.9), size * random.randf_range(0.7, 1.0)), 9, 0.22)
	model.use(Surface.WOOD, Fittings.BLACK_WOOD.lightened(0.08))
	model.spar(Vector3(-1.9, 0.2, 1.3), Vector3(0.7, 2.9, 0.25), 0.15, 0.13, 7)
	model.spar(Vector3(1.8, 0.1, 1.0), Vector3(0.3, 2.1, 0.7), 0.13, 0.12, 7)


static func cannonball(model: MeshMaker) -> void:
	model.use(Surface.IRON, Color("2f3032")).ball(Vector3(0.0, 0.13, 0.0), Vector3.ONE * 0.26, 14)


# --- Crossings ------------------------------------------------------------------------

## The top of a clump of basalt columns, about 2.1 metres across. This one's cracked, and won't hold
## you for long.
static func step_stone(model: MeshMaker) -> void:
	for i in 7:
		var out := Vector3.ZERO if i == 0 else Vector3(cos(TAU * i / 6.0), 0.0, sin(TAU * i / 6.0)) * 0.66
		var top := 0.0 if i == 0 else -0.03 * (i % 3)
		model.use(Surface.ROCK, Color("3a3230").lightened(model.random.randf() * 0.05))
		model.spar(out * 0.92 + Vector3.DOWN * 3.4, out + Vector3.UP * top, 0.35, 0.385, 6)
	model.glow = 0.35
	model.use(Surface.MAGMA, Color("ff7a2c")) # you can see it glowing between them
	model.lathe(Vector3.DOWN * 3.0, PackedVector2Array([Vector2(0.7, 0.0), Vector2(0.7, 2.86), Vector2(0.0, 2.86)]), 12)
	model.glow = 0.0


## One that doesn't move.
static func firm_stone(model: MeshMaker) -> void:
	for i in 7:
		var out := Vector3.ZERO if i == 0 else Vector3(cos(TAU * i / 6.0), 0.0, sin(TAU * i / 6.0)) * 0.67
		model.use(Surface.ROCK, Color("5b5450").lightened(model.random.randf() * 0.07))
		model.spar(out * 1.12 + Vector3.DOWN * 3.4, out + Vector3.UP * (0.0 if i == 0 else -0.012 * (i % 3)), 0.44, 0.41, 6)


## An iron grating hanging from four chains. Two metres square.
static func hanging_slab(model: MeshMaker) -> void:
	model.use(Surface.IRON, Fittings.IRON)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 0.98, -0.09, 0.0), Vector3(0.16, 0.18, 2.12), 0.015)
		model.box(Vector3(0.0, -0.09, side * 0.98), Vector3(2.12, 0.18, 0.16), 0.015)
	model.use(Surface.PLANKS, Fittings.BLACK_WOOD.lightened(0.12))
	for i in 6:
		model.box(Vector3(-0.78 + i * 0.312, -0.07 + 0.008 * (i % 2), 0.0), Vector3(0.29, 0.09, 1.86), 0.012)
	model.use(Surface.IRON, Fittings.RUST)
	for i in 4:
		var corner := Vector3(0.98 if i % 2 else -0.98, 0.0, 0.98 if i > 1 else -0.98)
		model.ball(corner + Vector3.UP * 0.05, Vector3.ONE * 0.16, 8)
	for i in 4:
		var corner := Vector3(0.98 if i % 2 else -0.98, 0.06, 0.98 if i > 1 else -0.98)
		var top := Vector3(corner.x * 0.1, 9.0, corner.z * 0.1)
		Fittings.chain(model, corner, corner.lerp(top, 0.24), 0.3)
		model.use(Surface.IRON, Fittings.IRON).spar(corner.lerp(top, 0.24), top, 0.035, 0.035, 5)


# --- Traps ----------------------------------------------------------------------------

## A big skull that sticks out of the wall, with its mouth open. The fire comes out 0.62 m in front.
static func fire_skull(model: MeshMaker) -> void:
	model.use(Surface.MASONRY, Color("595250")).box(Vector3(0.0, 0.0, 0.02), Vector3(1.24, 1.5, 0.22), 0.05)
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.22), Vector3(0.0, 0.16, 0.36))
	Bones.skull(model, 0.92, Color("6d6258"), 1.0, 0.7)
	Bones.eyes(model, 0.92, Fittings.EMBER)
	model.place = model.place * Transform3D(Basis(Vector3.RIGHT, -0.52), Bones.hinge() * 0.92)
	Bones.jaw(model, 0.92, Color("6d6258"))
	model.place = before
	model.glow = 0.8
	model.use(Surface.MAGMA, Color("ff6a1c")).ball(Vector3(0.0, -0.16, 0.36), Vector3(0.36, 0.3, 0.3), 9, 0.1)
	model.glow = 0.0


## A ship's anchor on a long chain. It hangs from the origin, and its arms are 5 metres down.
static func swinging_anchor(model: MeshMaker) -> void:
	Fittings.chain(model, Vector3.ZERO, Vector3(0.0, -3.0, 0.0), 0.3)
	var before := model.place
	model.place = before * Transform3D(Basis.IDENTITY, Vector3(0.0, -5.05, 0.0))
	Fittings.anchor(model, 2.15, Color("45464b"))
	model.place = before


## A block of iron as wide as half the corridor, on a shaft that goes up through the ceiling. Its
## face is at the origin.
static func crusher(model: MeshMaker) -> void:
	model.use(Surface.IRON, Color("6d7076")).box(Vector3(0.0, 0.62, 0.0), Vector3(3.1, 1.0, 1.7), 0.05)
	model.use(Surface.IRON, Fittings.RUST)
	for x: float in [-1.3, 1.3]:
		model.box(Vector3(x, 0.64, 0.0), Vector3(0.16, 1.08, 1.78), 0.02)
	model.box(Vector3(0.0, 1.0, 0.0), Vector3(3.18, 0.14, 1.78), 0.02)
	model.use(Surface.IRON, Color("8a8d93"))
	for i in 7: # spikes underneath
		for j in 4:
			model.spar(Vector3(-1.32 + i * 0.44, 0.16, -0.6 + j * 0.4), Vector3(-1.32 + i * 0.44, -0.05, -0.6 + j * 0.4), 0.09, 0.012, 4)
	model.use(Surface.IRON, Color("55575c"))
	for x: float in [-0.8, 0.8]:
		model.spar(Vector3(x, 1.0, 0.0), Vector3(x, 7.0, 0.0), 0.14, 0.14, 10)


## A plate with holes in it, 2 metres square. The spikes are separate.
static func spike_plate(model: MeshMaker) -> void:
	model.use(Surface.IRON, Color("6a645e")).box(Vector3(0.0, 0.015, 0.0), Vector3(1.92, 0.05, 1.92), 0.01)
	model.use(Surface.IRON, Fittings.RUST)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 0.93, 0.03, 0.0), Vector3(0.09, 0.05, 1.95), 0.01)
		model.box(Vector3(0.0, 0.03, side * 0.93), Vector3(1.95, 0.05, 0.09), 0.01)
	model.use(Surface.PLAIN, Color("0d0c0c"))
	for i in 5:
		for j in 5:
			model.lathe(Vector3(-0.72 + i * 0.36, 0.042, -0.72 + j * 0.36), PackedVector2Array([Vector2(0.075, 0.0), Vector2(0.0, 0.001)]), 8)


static func spikes(model: MeshMaker) -> void:
	for i in 5:
		for j in 5:
			var foot := Vector3(-0.72 + i * 0.36, -0.1, -0.72 + j * 0.36)
			model.use(Surface.IRON, Color("a3a7ad"))
			model.spar(foot, foot + Vector3.UP * (1.02 + 0.1 * ((i + j) % 2)), 0.055, 0.004, 6)
