@tool
class_name Buildings
## The parts villages are made of: roofs, windows, doors, stalls, boats, barrels and so on.
## Everything stands at the model's `place`, with its front facing +Z.

const STONE := Color("948d80")
const TIMBER := Color("5d4530")
const PLANK := Color("8d6f4e")
const GREY_WOOD := Color("857a6b") # left out in the sun and the salt for years
const IRON := Color("3c4046")
const BRASS := Color("c79a45")
const GLASS := Color("ffc970")
const ROPE := Color("b59b6d")
const STRAW := Color("a38a59")
const LINEN := Color("e6dcc4")

static var _kit: Dictionary[String, MeshMaker] = {} # things drawn once and copied
static var _lock := Mutex.new() # the dungeon's rooms get drawn on several threads at once


## Something that's drawn once, however many times it's used.
static func _copy(model: MeshMaker, part_name: String, draw: Callable, where := Transform3D.IDENTITY) -> void:
	_lock.lock()
	if not _kit.has(part_name):
		var part := MeshMaker.new(part_name.hash())
		draw.call(part)
		_kit[part_name] = part
	_lock.unlock()
	model.stamp(_kit[part_name], where)


## Draws with the brush moved to a spot and turned so its front faces `out`.
static func _facing(model: MeshMaker, where: Vector3, out: Vector3, draw: Callable) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), where)
	draw.call()
	model.place = before


# --- Roofs ----------------------------------------------------------------------------

## A roof with two slopes and a ridge along x. `base` is the middle, level with the eaves, and
## `size` includes the overhang. Old roofs sag a little.
static func gable(model: MeshMaker, base: Vector3, size: Vector3, thick := 0.1, sag := 0.035) -> void:
	for side: float in [1.0, -1.0]:
		var rows: Array[PackedVector3Array] = []
		for i in 5:
			var t := i / 4.0
			var row := PackedVector3Array()
			for j in 7:
				var u := j / 3.0 - 1.0
				var height := size.y * (1.0 - t - 0.05 * sin(PI * t)) - sag * size.x * 0.25 * (1.0 - u * u) * (1.0 - t * 0.6)
				row.append(base + Vector3(u * side * size.x * 0.5, height + thick, t * side * size.z * 0.5))
			rows.append(row)
		model.slab(rows, thick)
	var ridge := PackedVector3Array()
	var radii := PackedFloat32Array()
	for j in 7:
		var u := j / 3.0 - 1.0
		ridge.append(base + Vector3(u * (size.x * 0.5 + 0.02), size.y + thick * 0.85 - sag * size.x * 0.25 * (1.0 - u * u), 0.0))
		radii.append(maxf(thick * 0.95, 0.09))
	model.tube(ridge, radii, 10)


## The triangle of wall under each end of a gable roof.
static func gable_ends(model: MeshMaker, base: Vector3, width: float, height: float, depth: float) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * width * 0.5
		model.triangle(base + Vector3(x, 0.0, -depth * 0.5), base + Vector3(x, 0.0, depth * 0.5), base + Vector3(x, height, 0.0), Vector3(side, 0.0, 0.0))


## A thick roof that slopes on every side and has soft corners, for straw and reeds. `ridge` is
## how long the top is. Set `rounded` to 1 for a round one.
static func hip(model: MeshMaker, base: Vector3, size: Vector3, ridge: float, rounded := 0.35, thick := 0.3) -> void:
	const SIDES := 28
	var rows: Array[PackedVector3Array] = []
	var steps: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.05, 1.0)] # how far out, then how high
	for i in 6:
		var t := (i + 1) / 6.0
		steps.append(Vector2(lerpf(0.05, 1.0, t), 1.0 - t * 0.96 - 0.07 * sin(PI * t)))
	steps.append(Vector2(1.01, 0.0)) # the thick edge, then underneath
	steps.append(Vector2(0.97, -thick / size.y))
	steps.append(Vector2(0.7, -thick * 0.4 / size.y))
	for step in steps:
		var row := PackedVector3Array()
		for j in SIDES + 1:
			var angle := -TAU * (j % SIDES) / SIDES
			var out := Vector2(cos(angle), sin(angle))
			# Somewhere between a circle and a rectangle.
			var square := out / maxf(absf(out.x), absf(out.y))
			var edge := square.lerp(out, rounded) * Vector2(size.x, size.z) * 0.5
			var top := Vector2(clampf(out.x * 3.0, -1.0, 1.0) * ridge * 0.5, 0.0)
			var spot := top.lerp(edge, step.x)
			row.append(base + Vector3(spot.x, step.y * size.y + thick * 0.6, spot.y))
		rows.append(row)
	model.shell(rows)


# --- Doors and windows ----------------------------------------------------------------

## `where` is the bottom of the door, on the face of the wall.
static func door(model: MeshMaker, where: Vector3, out: Vector3, paint: Color, wide := 1.0, high := 2.05) -> void:
	_facing(model, where, out, func() -> void:
		model.use(Surface.WOOD, TIMBER)
		for side: float in [-1.0, 1.0]:
			model.box(Vector3(side * (wide * 0.5 + 0.08), high * 0.5, 0.05), Vector3(0.16, high, 0.2))
		model.box(Vector3(0.0, high + 0.09, 0.05), Vector3(wide + 0.44, 0.2, 0.24))
		model.along = Vector3.UP
		model.use(Surface.PLANKS, paint)
		model.box(Vector3(0.0, high * 0.5, 0.03), Vector3(wide, high, 0.08), 0.004)
		model.along = Vector3.ZERO
		model.use(Surface.IRON, IRON)
		for y: float in [0.22, 0.8]:
			model.box(Vector3(-wide * 0.14, high * y, 0.08), Vector3(wide * 0.68, 0.07, 0.025))
		model.use(Surface.POLISHED, BRASS).ball(Vector3(wide * 0.36, high * 0.48, 0.12), Vector3.ONE * 0.07, 8)
		model.use(Surface.MASONRY, STONE).box(Vector3(0.0, -0.12, 0.36), Vector3(wide + 0.5, 0.24, 0.72), 0.03))


## `where` is the middle of the window, on the face of the wall.
static func window(model: MeshMaker, where: Vector3, out: Vector3, shutter: Color, wide := 0.95, high := 1.1, frame := TIMBER) -> void:
	var look := "window %s %s %.2f %.2f" % [shutter.to_html(), frame.to_html(), wide, high]
	_copy(model, look, _draw_window.bind(shutter, wide, high, frame), Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), where))


static func _draw_window(model: MeshMaker, shutter: Color, wide: float, high: float, frame: Color) -> void:
	model.use(Surface.WINDOW, GLASS)
	model.glow = 0.55
	model.box(Vector3(0.0, 0.0, 0.0), Vector3(wide, high, 0.05), 0.0)
	model.glow = 0.0
	model.use(Surface.WOOD, frame)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * wide * 0.5, 0.0, 0.04), Vector3(0.1, high + 0.1, 0.12))
		model.box(Vector3(0.0, side * high * 0.5, 0.04), Vector3(wide + 0.1, 0.1, 0.12))
	model.box(Vector3(0.0, 0.0, 0.03), Vector3(0.05, high, 0.06), 0.0)
	for y: float in [-0.17, 0.17]:
		model.box(Vector3(0.0, y * high, 0.03), Vector3(wide, 0.045, 0.06), 0.0)
	model.box(Vector3(0.0, -high * 0.5 - 0.08, 0.1), Vector3(wide + 0.34, 0.07, 0.24))
	if shutter.a == 0.0:
		return
	model.along = Vector3.UP
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(side * (wide * 0.5 + wide * 0.27 + 0.07), 0.0, 0.05)
		model.use(Surface.PLANKS, shutter).box(middle, Vector3(wide * 0.52, high + 0.04, 0.045), 0.006)
		model.along = Vector3.RIGHT
		model.use(Surface.WOOD, shutter.darkened(0.15))
		for y: float in [-0.32, 0.32]:
			model.box(middle + Vector3(0.0, y * high, 0.035), Vector3(wide * 0.5, 0.08, 0.03), 0.0)
		model.along = Vector3.UP
	model.along = Vector3.ZERO


## A box of flowers for under a window.
static func flower_box(model: MeshMaker, leaves: MeshMaker, where: Vector3, out: Vector3, petals: Color) -> void:
	_facing(model, where, out, func() -> void:
		model.use(Surface.WOOD, TIMBER).box(Vector3(0.0, 0.0, 0.16), Vector3(1.05, 0.18, 0.22))
		model.use(Surface.DIRT, Color("4a3a2a")).box(Vector3(0.0, 0.08, 0.16), Vector3(0.95, 0.05, 0.16), 0.0)
		leaves.place = model.place)
	for i in 22:
		var foot := Vector3(leaves.random.randf_range(-0.46, 0.46), 0.1, leaves.random.randf_range(0.1, 0.24))
		var way := Vector3(leaves.random.randf_range(-0.5, 0.5), 1.0, leaves.random.randf_range(-0.1, 1.0)).normalized()
		leaves.sway = 0.02
		leaves.use(Surface.PLAIN, Color("5f8a3e") if i % 3 else petals)
		leaves.leaf(foot, way * leaves.random.randf_range(0.14, 0.26), Vector3(0, 0.4, 1), 0.1, Vector3(way.x, 1.0, 0.6))
	leaves.sway = 0.0


static func chimney(model: MeshMaker, foot: Vector3, high: float, color := STONE, wide := 0.72) -> void:
	model.use(Surface.MASONRY, color)
	model.box(foot + Vector3.UP * high * 0.5, Vector3(wide, high, wide), 0.03)
	model.box(foot + Vector3.UP * high, Vector3(wide + 0.16, 0.16, wide + 0.16), 0.03)
	model.use(Surface.PLASTER, Color("a5674a"))
	for side: float in [-0.5, 0.5]:
		model.lathe(foot + Vector3(side * wide * 0.5, high + 0.06, 0.0), PackedVector2Array([Vector2(0.13, 0.0), Vector2(0.1, 0.34), Vector2(0.125, 0.36), Vector2(0.125, 0.41), Vector2(0.07, 0.41)]), 10)
	model.use(Surface.PLAIN, Color("191512"))
	for side: float in [-0.5, 0.5]:
		model.spar(foot + Vector3(side * wide * 0.5, high + 0.3, 0.0), foot + Vector3(side * wide * 0.5, high + 0.42, 0.0), 0.08, 0.08, 8)


# --- Things on the ground -------------------------------------------------------------

static func barrel(model: MeshMaker, foot := Vector3.ZERO, size := 1.0, wood := PLANK) -> void:
	_copy(model, "barrel" + wood.to_html(), _draw_barrel.bind(wood), Transform3D(Basis(Vector3.UP, foot.x * 3.0 + foot.z).scaled(Vector3.ONE * size), foot))


static func _draw_barrel(model: MeshMaker, wood: Color) -> void:
	model.use(Surface.PLANKS, wood)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.03), Vector2(0.24, 0.03), Vector2(0.24, 0.0), Vector2(0.27, 0.0),
			Vector2(0.325, 0.2), Vector2(0.345, 0.45), Vector2(0.325, 0.7), Vector2(0.27, 0.9), Vector2(0.24, 0.9), Vector2(0.24, 0.86), Vector2(0.0, 0.86)]), 16)
	model.use(Surface.IRON, IRON)
	for band: Vector2 in [Vector2(0.29, 0.05), Vector2(0.338, 0.27), Vector2(0.338, 0.58), Vector2(0.29, 0.8)]:
		model.lathe(Vector3(0.0, band.y, 0.0), PackedVector2Array([Vector2(band.x, 0.0), Vector2(band.x + 0.012, 0.0), Vector2(band.x + 0.012, 0.055), Vector2(band.x, 0.055)]), 16)


## `center` is the middle of the crate.
static func crate(model: MeshMaker, center: Vector3, size: float, turned := 0.0) -> void:
	_copy(model, "crate", _draw_crate, Transform3D(Basis(Vector3.UP, turned).scaled(Vector3.ONE * size), center))


static func _draw_crate(model: MeshMaker) -> void:
	model.use(Surface.PLANKS, Color("9b7c55")).box(Vector3.ZERO, Vector3.ONE * 0.94, 0.0)
	model.use(Surface.WOOD, Color("7e6242"))
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			model.box(Vector3(x, y, 0.0) * 0.455, Vector3(0.09, 0.09, 1.0))
			model.box(Vector3(0.0, y, x) * 0.455, Vector3(0.82, 0.09, 0.09))
			model.box(Vector3(x, 0.0, y) * 0.455, Vector3(0.09, 0.82, 0.09))


static func sack(model: MeshMaker, foot: Vector3, size := 1.0, color := Color("b39a6e")) -> void:
	_copy(model, "sack " + color.to_html(), func(part: MeshMaker) -> void:
		part.use(Surface.CLOTH, color)
		part.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.22, 0.01), Vector2(0.29, 0.1), Vector2(0.3, 0.26), Vector2(0.25, 0.42), Vector2(0.11, 0.53), Vector2(0.08, 0.57), Vector2(0.14, 0.68), Vector2(0.05, 0.66)]), 14)
		part.use(Surface.ROPE, ROPE).lathe(Vector3(0.0, 0.54, 0.0), PackedVector2Array([Vector2(0.085, 0.0), Vector2(0.115, 0.02), Vector2(0.085, 0.045)]), 12),
		Transform3D(Basis(Vector3.UP, foot.x * 5.0).scaled(Vector3(1.0, 1.0, 0.85) * size), foot))


static func lamp_post(model: MeshMaker) -> void:
	_copy(model, "lamp post", func(part: MeshMaker) -> void:
		part.use(Surface.WOOD, TIMBER).tube(PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0, 1.2, 0.01), Vector3(0, 2.75, 0)]), PackedFloat32Array([0.09, 0.075, 0.06]))
		part.box(Vector3(0.0, 2.55, 0.26), Vector3(0.07, 0.07, 0.6))
		part.spar(Vector3(0.0, 2.2, 0.0), Vector3(0.0, 2.52, 0.34), 0.028, 0.028)
		part.place = Transform3D(Basis.IDENTITY, Vector3(0.0, 2.5, 0.5))
		lantern(part))


## A lantern hanging from the brush.
static func lantern(model: MeshMaker) -> void:
	model.use(Surface.IRON, IRON)
	model.spar(Vector3.ZERO, Vector3(0.0, -0.1, 0.0), 0.012, 0.012)
	model.lathe(Vector3(0.0, -0.46, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.11, 0.035), Vector2(0.0, 0.035)]), 6)
	model.lathe(Vector3(0.0, -0.2, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.13, 0.0), Vector2(0.13, 0.02), Vector2(0.03, 0.11), Vector2(0.0, 0.12)]), 6)
	for i in 6:
		var out := Vector3(cos(TAU * i / 6.0), 0.0, sin(TAU * i / 6.0)) * 0.1
		model.spar(out + Vector3.UP * -0.44, out + Vector3.UP * -0.19, 0.009, 0.009, 4)
	model.glow = 1.0
	model.use(Surface.PLAIN, GLASS).spar(Vector3(0.0, -0.43, 0.0), Vector3(0.0, -0.2, 0.0), 0.075, 0.085, 8)
	model.glow = 0.0


## A fence from one spot to another, following the ground.
static func fence(model: MeshMaker, posts: PackedVector3Array, color := GREY_WOOD) -> void:
	for i in posts.size():
		var lean := Vector3(model.random.randf_range(-0.04, 0.04), 0.0, model.random.randf_range(-0.04, 0.04))
		model.use(Surface.WOOD, color).spar(posts[i] - Vector3.UP * 0.3, posts[i] + Vector3.UP * 1.02 + lean, 0.065, 0.05, 7)
		if i > 0:
			for y: float in [0.42, 0.8]:
				var slip := Vector3.UP * (y + model.random.randf_range(-0.05, 0.05))
				model.spar(posts[i - 1] + slip, posts[i] + slip, 0.036, 0.036, 6)


static func well(model: MeshMaker, roof: Color) -> void:
	model.use(Surface.COBBLES, STONE)
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(1.08, -0.4), Vector2(1.02, 0.78), Vector2(1.08, 0.8), Vector2(1.08, 0.92), Vector2(0.72, 0.92), Vector2(0.72, 0.3)]), 22)
	model.use(Surface.PLAIN, Color("1b3038")).lathe(Vector3(0.0, 0.32, 0.0), PackedVector2Array([Vector2(0.74, 0.0), Vector2(0.0, 0.01)]), 18)
	model.use(Surface.WOOD, TIMBER)
	for x: float in [-0.92, 0.92]:
		model.box(Vector3(x, 1.5, 0.0), Vector3(0.14, 1.9, 0.14))
	model.spar(Vector3(-1.05, 1.75, 0.0), Vector3(1.05, 1.75, 0.0), 0.075, 0.075)
	model.use(Surface.ROPE, ROPE).spar(Vector3(0.0, 1.7, 0.02), Vector3(0.0, 1.12, 0.0), 0.02, 0.02)
	model.use(Surface.PLANKS, PLANK).lathe(Vector3(0.0, 0.94, 0.0), PackedVector2Array([Vector2(0.0, 0.02), Vector2(0.12, 0.0), Vector2(0.16, 0.24), Vector2(0.14, 0.24), Vector2(0.11, 0.05), Vector2(0.0, 0.05)]), 12)
	model.use(Surface.TILES, roof)
	gable(model, Vector3(0.0, 2.35, 0.0), Vector3(2.6, 0.75, 1.9), 0.07, 0.0)
	model.use(Surface.WOOD, TIMBER)
	gable_ends(model, Vector3(0.0, 2.38, 0.0), 2.0, 0.65, 1.5)


static func bench(model: MeshMaker) -> void:
	model.use(Surface.WOOD, PLANK).box(Vector3(0.0, 0.45, 0.0), Vector3(1.5, 0.07, 0.36))
	for x: float in [-0.55, 0.55]:
		model.box(Vector3(x, 0.2, 0.0), Vector3(0.09, 0.44, 0.3))


## Logs stacked against something behind them.
static func woodpile(model: MeshMaker, wide := 1.8) -> void:
	model.use(Surface.BARK, Color("7a6048"))
	var across := int(wide / 0.24)
	for row in 4:
		for i in across - row % 2:
			var spot := Vector3((i - (across - 1) * 0.5 + (row % 2) * 0.5) * 0.24, 0.12 + row * 0.2, model.random.randf_range(-0.05, 0.05))
			model.spar(spot + Vector3(0, 0, -0.4), spot + Vector3(0, 0, 0.4), 0.115, 0.11, 8)
			model.use(Surface.WOOD, Color("c9a877")).spar(spot + Vector3(0, 0, 0.395), spot + Vector3(0, 0, 0.41), 0.095, 0.095, 8)
			model.use(Surface.BARK, Color("7a6048"))


static func cart(model: MeshMaker) -> void:
	model.use(Surface.PLANKS, PLANK)
	model.box(Vector3(0.0, 0.72, 0.0), Vector3(1.3, 0.08, 2.1))
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 0.64, 0.95, 0.0), Vector3(0.05, 0.4, 2.1))
		model.box(Vector3(0.0, 0.95, side * 1.03), Vector3(1.3, 0.4, 0.05))
	model.use(Surface.WOOD, TIMBER)
	for side: float in [-1.0, 1.0]:
		model.spar(Vector3(side * 0.45, 0.68, 0.9), Vector3(side * 0.38, 0.36, 2.7), 0.045, 0.04)
		_facing(model, Vector3(side * 0.8, 0.5, -0.2), Vector3(side, 0.0, 0.0), wheel.bind(model, 0.5))
	model.spar(Vector3(-0.85, 0.5, -0.2), Vector3(0.85, 0.5, -0.2), 0.05, 0.05)


## A wheel in the plane of the brush.
static func wheel(model: MeshMaker, radius: float) -> void:
	model.use(Surface.WOOD, TIMBER)
	var rim := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 21:
		rim.append(Vector3(cos(TAU * i / 20.0), sin(TAU * i / 20.0), 0.0) * radius)
		radii.append(0.045)
	model.tube(rim, radii, 7, false)
	for i in 8:
		model.spar(Vector3.ZERO, Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0.0) * radius, 0.03, 0.025, 6)
	model.spar(Vector3(0.0, 0.0, -0.08), Vector3(0.0, 0.0, 0.08), 0.09, 0.09)


## Washing on a line between two posts, `wide` metres apart.
static func washing(model: MeshMaker, wide := 4.0) -> void:
	model.use(Surface.WOOD, GREY_WOOD)
	for side: float in [-1.0, 1.0]:
		model.spar(Vector3(side * wide * 0.5, -0.3, 0.0), Vector3(side * wide * 0.5, 2.05, 0.0), 0.05, 0.04)
	model.use(Surface.ROPE, ROPE)
	var line := func(u: float) -> float: return 1.98 - 0.16 * (1.0 - u * u)
	var rope := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 9:
		var u := i / 4.0 - 1.0
		rope.append(Vector3(u * wide * 0.5, line.call(u), 0.0))
		radii.append(0.011)
	model.tube(rope, radii, 5)
	var x := -wide * 0.5 + 0.35
	while x < wide * 0.5 - 0.7:
		var width := model.random.randf_range(0.45, 0.85)
		var long := model.random.randf_range(0.6, 1.1)
		var color: Color = [LINEN, Color("a9bccb"), Color("c98f6e"), Color("e9e4d8"), Color("8fa583")][model.random.randi() % 5]
		cloth(model, Vector3(x, line.call(x / wide * 2.0), 0.0), Vector3(width, 0, 0), Vector3(0, -long, 0), color, 0.09)
		x += width + model.random.randf_range(0.1, 0.35)


## A hanging sheet of cloth that moves in the wind. You can see both sides.
static func cloth(model: MeshMaker, corner: Vector3, across: Vector3, down: Vector3, color: Color, sway := 0.1, surface := Surface.CLOTH) -> void:
	const PARTS := 4
	var out := down.cross(across).normalized()
	for side: float in [1.0, -1.0]:
		for i in PARTS: # each strip swings further than the one above it
			var rows: Array[PackedVector3Array] = []
			for t: float in [float(i) / PARTS, float(i + 1) / PARTS]:
				var row := PackedVector3Array()
				for j in 5:
					var u := j / 4.0 if side > 0.0 else 1.0 - j / 4.0
					row.append(corner + across * u + down * t + out * (sin(u * 9.0) * 0.035 * t * across.length() + side * 0.004))
				rows.append(row)
			model.sway = sway * (i + 0.5) / PARTS
			model.use(surface, color).sheet(rows)
	model.sway = 0.0


# --- Shops ----------------------------------------------------------------------------

## A market stall with a striped awning. The shopkeeper stands behind the counter.
static func stall(model: MeshMaker, stripe: Color, goods: Array[Color]) -> void:
	model.use(Surface.WOOD, TIMBER)
	for x: float in [-1.85, 1.85]:
		model.spar(Vector3(x, -0.4, 0.95), Vector3(x, 2.24, 0.95), 0.06, 0.05)
		model.spar(Vector3(x, -0.4, -1.3), Vector3(x, 2.94, -1.3), 0.06, 0.05)
		model.spar(Vector3(x, 2.9, -1.3), Vector3(x, 2.2, 0.98), 0.04, 0.04)
	model.spar(Vector3(-1.95, 2.92, -1.3), Vector3(1.95, 2.92, -1.3), 0.04, 0.04)
	model.spar(Vector3(-1.95, 2.24, 0.98), Vector3(1.95, 2.24, 0.98), 0.04, 0.04)
	const STRIPES := 9
	for i in STRIPES:
		var color := stripe if i % 2 == 0 else LINEN
		var rows: Array[PackedVector3Array] = []
		for t: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var row := PackedVector3Array()
			for j in 4:
				var u := (i + j / 3.0) / STRIPES * 2.0 - 1.0
				row.append(Vector3(u * 2.1, lerpf(3.06, 2.34, t) - 0.1 * sin(PI * t) * (1.0 - u * u), lerpf(-1.42, 1.22, t)))
			rows.append(row)
		model.use(Surface.CLOTH, color).slab(rows, 0.02)
		var hem := rows[4]
		var middle := (hem[0] + hem[3]) * 0.5
		model.sway = 0.03
		for side: float in [1.0, -1.0]: # the scalloped edge
			model.triangle(hem[0], middle + Vector3(-0.12, -0.28, 0.02), hem[3], Vector3(0, 0, side))
			model.triangle(middle + Vector3(-0.12, -0.28, 0.02), middle + Vector3(0.12, -0.28, 0.02), hem[3], Vector3(0, 0, side))
		model.sway = 0.0
	model.use(Surface.PLANKS, PLANK).box(Vector3(0.0, 0.46, 0.6), Vector3(3.6, 0.92, 0.72))
	model.use(Surface.WOOD, TIMBER)
	model.box(Vector3(0.0, 0.96, 0.6), Vector3(3.8, 0.09, 0.92))
	for x: float in [-1.76, 0.0, 1.76]:
		model.box(Vector3(x, 0.44, 0.98), Vector3(0.1, 0.94, 0.05))
	for i in goods.size():
		var spot := Vector3(lerpf(-1.42, 1.42, float(i) / maxi(goods.size() - 1, 1)), 1.0, 0.62)
		_basket(model, spot, goods[i])


static func _basket(model: MeshMaker, spot: Vector3, color: Color) -> void:
	model.use(Surface.REEDS, Color("a98a54"))
	model.lathe(spot, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.22, 0.0), Vector2(0.31, 0.17), Vector2(0.33, 0.19), Vector2(0.29, 0.19), Vector2(0.2, 0.1), Vector2(0.0, 0.1)]), 14)
	model.use(Surface.PLAIN, color)
	for j in 9:
		var out := sqrt(j / 9.0) * 0.21
		model.ball(spot + Vector3(cos(j * 2.4) * out, 0.17 + 0.07 * (1.0 - out * 3.5), sin(j * 2.4) * out), Vector3.ONE * model.random.randf_range(0.13, 0.17), 8)


## A counter covered in charts, for the map seller.
static func map_table(model: MeshMaker, stripe: Color) -> void:
	stall(model, stripe, [])
	model.use(Surface.CLOTH, Color("dcc795"))
	for i in 3: # charts laid out flat, and rolled up ones
		var turned := model.place
		model.place = turned * Transform3D(Basis(Vector3.UP, [-0.1, 0.16, 0.05][i]), Vector3(-1.1 + i * 1.05, 1.015, 0.62))
		model.use(Surface.CLOTH, [Color("dcc795"), Color("cfb67e"), Color("e2d2a6")][i]).box(Vector3.ZERO, Vector3(0.85, 0.012, 0.58), 0.0)
		model.use(Surface.PLAIN, Color("7d5a36"))
		for j in 5:
			model.box(Vector3(-0.28 + j * 0.13, 0.008, 0.12 * sin(j * 1.9 + i)), Vector3(0.09, 0.006, 0.025), 0.0)
		model.use(Surface.PLAIN, Color("a8392e")).box(Vector3(0.28, 0.009, -0.05), Vector3(0.1, 0.007, 0.03), 0.0)
		model.place = turned
	for i in 7:
		var spot := Vector3(-0.35 + i * 0.12, 0.62 + 0.03 * (i % 3), -1.15)
		model.use(Surface.CLOTH, Color("d9c48d").darkened(0.06 * (i % 3))).spar(spot, spot + Vector3(0.02 * (i - 3), 0.75, 0.03), 0.045, 0.045)
	model.use(Surface.REEDS, Color("8f7547")).lathe(Vector3(0.0, 0.0, -1.12), PackedVector2Array([Vector2(0.4, 0.0), Vector2(0.45, 0.75), Vector2(0.42, 0.75), Vector2(0.37, 0.2)]), 14)
	# A spyglass and a compass.
	model.use(Surface.POLISHED, BRASS).spar(Vector3(1.38, 1.06, 0.78), Vector3(1.7, 1.06, 0.62), 0.045, 0.035)
	model.spar(Vector3(1.56, 1.0, 0.45), Vector3(1.56, 1.05, 0.45), 0.08, 0.08)


## A shed open at the front, with a bench and tools, for the shipwright.
static func workshop(model: MeshMaker, roof_surface: int, roof: Color, wood := GREY_WOOD) -> void:
	model.use(Surface.WOOD, TIMBER)
	for x: float in [-2.7, 0.0, 2.7]:
		for z: float in [-1.9, 1.9]:
			if x == 0.0 and z > 0.0:
				continue
			model.box(Vector3(x, 1.25, z), Vector3(0.24, 3.5, 0.24))
		if x != 0.0:
			model.box(Vector3(x, 2.9, 0.0), Vector3(0.2, 0.2, 4.0))
			model.spar(Vector3(x, 2.2, 1.9), Vector3(x, 2.85, 1.2), 0.06, 0.06)
			model.spar(Vector3(x, 2.25, 1.9), Vector3(x * 0.72, 2.9, 1.9), 0.06, 0.06)
	for z: float in [-1.9, 1.9]:
		model.box(Vector3(0.0, 2.98, z), Vector3(5.7, 0.2, 0.2))
	model.use(Surface.PLANKS, wood).box(Vector3(0.0, 1.45, -1.98), Vector3(5.5, 2.9, 0.08), 0.0)
	model.box(Vector3(-2.72, 1.45, -1.1), Vector3(0.08, 2.9, 1.7), 0.0)
	model.use(roof_surface, roof)
	gable(model, Vector3(0.0, 3.05, 0.0), Vector3(6.5, 1.5, 5.0), 0.28 if roof_surface == Surface.THATCH else 0.09)
	model.use(Surface.PLANKS, wood)
	gable_ends(model, Vector3(0.0, 3.0, 0.0), 5.5, 1.45, 3.9)
	model.use(Surface.WOOD, PLANK).box(Vector3(1.0, 0.86, -0.9), Vector3(2.6, 0.1, 0.8))
	for x: float in [-0.15, 2.15]:
		for z: float in [-1.2, -0.6]:
			model.box(Vector3(x, 0.4, z), Vector3(0.12, 0.85, 0.12))
	model.use(Surface.PLANKS, Color("b18d5e"))
	for i in 6: # fresh boards
		model.box(Vector3(-1.75 + 0.03 * (i % 2), 0.1 + i * 0.09, -0.95 + 0.05 * (i % 3)), Vector3(1.5, 0.075, 0.95 - 0.06 * i), 0.005)
	for i in 5: # tools on the back wall
		var x := -0.5 + i * 0.55
		model.use(Surface.WOOD, PLANK).spar(Vector3(x, 1.45, -1.88), Vector3(x, 1.95, -1.88), 0.02, 0.018)
		model.use(Surface.IRON, IRON)
		match i:
			0, 3: model.box(Vector3(x, 2.0, -1.87), Vector3(0.24, 0.1, 0.07))
			1: model.triangle(Vector3(x - 0.02, 1.9, -1.86), Vector3(x + 0.22, 2.12, -1.86), Vector3(x + 0.22, 1.84, -1.86), Vector3.BACK)
			_: model.box(Vector3(x, 2.05, -1.88), Vector3(0.16, 0.34, 0.015), 0.0)


## An anvil, a forge and a rack of blades. The smith stands in the middle.
static func forge(model: MeshMaker, stone := STONE) -> void:
	model.use(Surface.MASONRY, stone)
	model.box(Vector3(-1.3, 0.45, -1.1), Vector3(1.7, 0.95, 1.3), 0.04)
	model.box(Vector3(-1.3, 1.9, -1.5), Vector3(1.5, 2.1, 0.5), 0.04)
	for x: float in [-2.0, -0.6]:
		model.box(Vector3(x, 1.2, -0.95), Vector3(0.22, 0.6, 0.9), 0.03)
	var hood: Array[PackedVector3Array] = []
	for step: Vector3 in [Vector3(0.3, 3.4, -1.45), Vector3(0.32, 2.6, -1.4), Vector3(0.88, 1.5, -1.0)]: # the hood over the fire
		var row := PackedVector3Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			row.append(Vector3(-1.3 + corner.x * step.x, step.y, step.z + corner.y * step.x * 0.62))
		hood.append(row)
	for i in 2:
		for j in 4:
			model.quad(hood[i][j], hood[i + 1][j], hood[i + 1][j + 1], hood[i][j + 1], (hood[i][j] + hood[i][j + 1]) * 0.5 - Vector3(-1.3, hood[i][j].y, -1.2))
	model.use(Surface.PLAIN, Color("231c18")).box(Vector3(-1.3, 0.95, -1.0), Vector3(1.2, 0.1, 0.8), 0.0)
	model.glow = 1.0
	for i in 26:
		var spot := Vector3(-1.3 + model.random.randf_range(-0.45, 0.45), 1.02, -1.0 + model.random.randf_range(-0.28, 0.28))
		model.use(Surface.PLAIN, [Color("ff7a24"), Color("ffb23c"), Color("d2401a")][i % 3]).ball(spot, Vector3.ONE * model.random.randf_range(0.1, 0.17), 6, 0.2)
	model.glow = 0.0
	model.use(Surface.BARK, Color("6d543d")).spar(Vector3(0.75, -0.2, -0.3), Vector3(0.75, 0.55, -0.3), 0.27, 0.25)
	model.use(Surface.IRON, Color("565b62"))
	model.box(Vector3(0.75, 0.62, -0.3), Vector3(0.34, 0.14, 0.24))
	model.box(Vector3(0.75, 0.73, -0.3), Vector3(0.2, 0.12, 0.17))
	model.box(Vector3(0.75, 0.84, -0.3), Vector3(0.52, 0.14, 0.2))
	model.spar(Vector3(1.0, 0.85, -0.3), Vector3(1.33, 0.88, -0.3), 0.075, 0.012)
	model.use(Surface.WOOD, TIMBER) # the rack
	for x: float in [1.55, 2.65]:
		model.box(Vector3(x, 0.7, -1.5), Vector3(0.09, 1.9, 0.09))
	for y: float in [0.5, 1.45]:
		model.box(Vector3(2.1, y, -1.5), Vector3(1.2, 0.08, 0.1))
	for i in 4:
		var x := 1.72 + i * 0.26
		model.use(Surface.POLISHED, Color("b9bec4")).box(Vector3(x, 1.0, -1.42), Vector3(0.05, 0.85, 0.012), 0.004)
		model.use(Surface.POLISHED, BRASS).box(Vector3(x, 1.46, -1.42), Vector3(0.17, 0.03, 0.04))
		model.use(Surface.LEATHER, Color("4a3020")).spar(Vector3(x, 1.47, -1.42), Vector3(x, 1.62, -1.42), 0.018, 0.018)
	model.use(Surface.IRON, Color("33363a")) # cannonballs
	for i in 10:
		var layer := 0 if i < 6 else 1 if i < 9 else 2
		var spot: Vector2 = [Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(0.5, 0.87), Vector2(1.5, 0.87), Vector2(1, 1.73),
				Vector2(0.5, 0.29), Vector2(1.5, 0.29), Vector2(1, 1.16), Vector2(1, 0.58)][i]
		model.ball(Vector3(1.6 + spot.x * 0.24, 0.12 + layer * 0.2, 0.3 + spot.y * 0.24), Vector3.ONE * 0.24, 10)


# --- By the water ---------------------------------------------------------------------

## An open rowing boat about 4 m long.
## Half an old rowboat, stood on end, with a seat in it. Keeps the wind off.
static func boat_seat(model: MeshMaker, paint: Color) -> void:
	const HIGH := 2.35
	const RIBS := 14
	const ROUND := 16
	var shape := func(up: float, turn: float, smaller := 0.0) -> Vector3: # turn goes from one edge round the back to the other
		var wide := 0.78 * pow(maxf(1.0 - pow(up, 3.2), 0.0), 0.75) - smaller
		var deep := 0.82 * pow(maxf(1.0 - pow(up, 4.0), 0.0), 0.6) - smaller
		var angle := lerpf(-PI * 0.5, PI * 0.5, turn)
		return Vector3(sin(angle) * maxf(wide, 0.0), up * HIGH, 0.34 - cos(angle) * maxf(deep, 0.0) + 0.3 * pow(up, 2.0))
	for inside: bool in [false, true]:
		var rows: Array[PackedVector3Array] = []
		for i in RIBS:
			var row := PackedVector3Array()
			for j in ROUND + 1:
				row.append(shape.call(i / (RIBS - 1.0), j / float(ROUND) if not inside else 1.0 - j / float(ROUND), 0.035 if inside else 0.0))
			rows.append(row)
		model.use(Surface.PLANKS, PLANK if inside else paint).sheet(rows)
	for i: int in [3, 7, 10]: # ribs
		var rib := PackedVector3Array()
		var thick := PackedFloat32Array()
		for j in ROUND + 1:
			rib.append(shape.call(i / (RIBS - 1.0), j / float(ROUND), 0.045))
			thick.append(0.026)
		model.use(Surface.WOOD, TIMBER).tube(rib, thick, 6)
	var rail := PackedVector3Array()
	var radii := PackedFloat32Array()
	for side: float in [0.0, 1.0]:
		for i in RIBS:
			rail.append(shape.call((i if side == 0.0 else RIBS - 1 - i) / (RIBS - 1.0), side))
			radii.append(0.042)
	model.use(Surface.WOOD, TIMBER).tube(rail, radii, 7)
	model.use(Surface.WOOD, PLANK.darkened(0.1)).box(Vector3(0.0, 0.36, 0.05), Vector3(1.34, 0.06, 0.62))
	model.box(Vector3(0.0, 0.17, 0.3), Vector3(1.3, 0.34, 0.05))


static func rowboat(model: MeshMaker, paint: Color, has_oars := true) -> void:
	_copy(model, "rowboat %s %s" % [paint.to_html(), has_oars], _draw_rowboat.bind(paint, has_oars))


static func _draw_rowboat(model: MeshMaker, paint: Color, has_oars := true) -> void:
	const RIBS := 13
	var shape := func(t: float, side: float, down: float) -> Vector3: # t runs from the stern to the bow
		var width := 0.78 * (1.0 - pow(absf(t * 2.0 - 1.0), 2.8) * (1.0 if t > 0.5 else 0.42))
		var rise := 0.26 * pow(absf(t * 2.0 - 1.0), 2.0)
		return Vector3(side * width * cos(down * PI * 0.5) ** 0.62, lerpf(0.58 + rise, rise * 0.4, sin(down * PI * 0.5)), (0.5 - t) * 4.2)
	for side: float in [-1.0, 1.0]:
		for inside: bool in [false, true]:
			var rows: Array[PackedVector3Array] = []
			for i in 6:
				var row := PackedVector3Array()
				for j in RIBS:
					var t := float(j) / (RIBS - 1)
					if (side > 0.0) == inside:
						t = 1.0 - t
					var spot: Vector3 = shape.call(t, side, i / 5.0)
					row.append(spot * Vector3(0.94, 1.0, 0.985) + Vector3(0, 0.035, 0) if inside else spot)
				rows.append(row)
			model.use(Surface.PLANKS, PLANK if inside else paint).sheet(rows)
		var rail := PackedVector3Array()
		var radii := PackedFloat32Array()
		for j in RIBS:
			rail.append(shape.call(float(j) / (RIBS - 1), side, 0.0))
			radii.append(0.035)
		model.use(Surface.WOOD, TIMBER).tube(rail, radii, 6)
	var stern: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for i in 6:
			stern.append(shape.call(0.0, side, i / 5.0 if side < 0.0 else 1.0 - i / 5.0))
	model.along = Vector3.RIGHT
	model.use(Surface.PLANKS, paint)
	for i in range(1, stern.size() - 1):
		model.triangle(stern[0], stern[i], stern[i + 1], Vector3.BACK)
	model.use(Surface.PLANKS, PLANK)
	for i in range(1, stern.size() - 1):
		model.triangle(stern[0] + Vector3(0, 0, -0.03), stern[i] + Vector3(0, 0, -0.03), stern[i + 1] + Vector3(0, 0, -0.03), Vector3.FORWARD)
	model.along = Vector3.ZERO
	model.use(Surface.WOOD, PLANK)
	for z: float in [-0.95, 0.25, 1.4]:
		model.box(Vector3(0.0, 0.42, z), Vector3(1.36 if absf(z) < 1.0 else 1.2, 0.05, 0.26))
	for side: float in [-1.0, 1.0] if has_oars else []:
		model.spar(Vector3(side * 0.3, 0.5, 1.5), Vector3(side * 0.36, 0.56, -0.85), 0.024, 0.02)
		model.box(Vector3(side * 0.37, 0.57, -1.05), Vector3(0.12, 0.018, 0.45))
	model.use(Surface.WOOD, TIMBER).tube(PackedVector3Array([Vector3(0, 0.0, 1.5), Vector3(0, -0.03, 0.0), Vector3(0, 0.02, -1.4), Vector3(0, 0.3, -2.0), Vector3(0, 0.92, -2.16)]),
			PackedFloat32Array([0.04, 0.045, 0.045, 0.045, 0.035]), 7)


## The skeleton of a boat that's being built, on trestles.
static func half_built_boat(model: MeshMaker) -> void:
	model.use(Surface.WOOD, Color("b18d5e"))
	model.tube(PackedVector3Array([Vector3(0, 1.1, 2.9), Vector3(0, 0.62, 2.5), Vector3(0, 0.55, 0.0), Vector3(0, 0.62, -2.3), Vector3(0, 1.0, -2.9), Vector3(0, 1.75, -3.2)]),
			PackedFloat32Array([0.07, 0.08, 0.08, 0.08, 0.07, 0.06]), 8)
	for i in 8:
		var t := i / 7.0
		var z := lerpf(2.4, -2.5, t)
		var width := 1.05 * (1.0 - pow(absf(t * 1.9 - 0.85), 2.6))
		var top := 1.5 + 0.25 * pow(absf(t * 2.0 - 1.0), 2.0)
		for side: float in [-1.0, 1.0]:
			model.tube(PackedVector3Array([Vector3(0, 0.6, z), Vector3(side * width * 0.62, 0.72, z), Vector3(side * width * 0.95, 1.08, z), Vector3(side * width, top, z)]),
					PackedFloat32Array([0.045, 0.045, 0.04, 0.035]), 6)
	model.use(Surface.PLANKS, Color("a5835a"))
	for side: float in [-1.0, 1.0]: # the first few planks
		for row in 2:
			var strip: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
			for i in 8:
				var t := i / 7.0 if side < 0.0 else 1.0 - i / 7.0
				var width := 1.05 * (1.0 - pow(absf(t * 1.9 - 0.85), 2.6))
				var z := lerpf(2.4, -2.5, t)
				strip[0].append(Vector3(side * width * [0.86, 0.62][row], [0.95, 0.72][row], z) + Vector3(side * 0.05, 0, 0))
				strip[1].append(Vector3(side * width * [0.62, 0.3][row], [0.72, 0.62][row], z) + Vector3(side * 0.05, -0.03, 0))
			model.slab(strip, 0.03)
	model.use(Surface.WOOD, TIMBER)
	for z: float in [-1.6, 1.6]:
		model.box(Vector3(0.0, 0.42, z), Vector3(1.5, 0.14, 0.18))
		for side: float in [-1.0, 1.0]:
			model.spar(Vector3(side * 0.62, 0.42, z), Vector3(side * 0.8, -0.3, z + 0.25), 0.05, 0.05)
			model.spar(Vector3(side * 0.62, 0.42, z), Vector3(side * 0.8, -0.3, z - 0.25), 0.05, 0.05)


## Fish hung up to dry.
static func fish_rack(model: MeshMaker) -> void:
	model.use(Surface.WOOD, GREY_WOOD)
	for x: float in [-1.4, 1.4]:
		model.spar(Vector3(x, -0.4, 0.42), Vector3(x, 1.95, -0.05), 0.045, 0.035)
		model.spar(Vector3(x, -0.4, -0.42), Vector3(x, 1.95, 0.05), 0.045, 0.035)
	for y: float in [1.8, 1.15]:
		model.spar(Vector3(-1.65, y, 0.0), Vector3(1.65, y, 0.0), 0.035, 0.035)
	for i in 11:
		var spot := Vector3(-1.25 + i * 0.25, 1.78 if i % 2 else 1.13, 0.05 if i % 2 else -0.05)
		var long := model.random.randf_range(0.36, 0.5)
		model.sway = 0.03
		model.use(Surface.LEATHER, Color("8fa0a8")).ball(spot - Vector3.UP * long * 0.55, Vector3(0.07, long, 0.17), 8)
		model.triangle(spot - Vector3.UP * long, spot + Vector3(0.0, -long - 0.14, 0.09), spot + Vector3(0.0, -long - 0.14, -0.09), Vector3.RIGHT)
		model.triangle(spot - Vector3.UP * long, spot + Vector3(0.0, -long - 0.14, 0.09), spot + Vector3(0.0, -long - 0.14, -0.09), Vector3.LEFT)
	model.sway = 0.0


## A fishing net draped between poles, with floats along the top.
static func net(model: MeshMaker, wide := 4.0) -> void:
	model.use(Surface.WOOD, GREY_WOOD)
	for x: float in [-0.5, 0.0, 0.5]:
		model.spar(Vector3(x * wide, -0.4, 0.0), Vector3(x * wide, 1.75, 0.0), 0.045, 0.035)
	var hang := func(u: float, t: float) -> Vector3:
		var dip := 0.22 * absf(sin(u * TAU))
		return Vector3((u - 0.5) * wide, (1.68 - dip) * (1.0 - t * 0.85), 0.25 * t * sin(u * 12.0) + 0.3 * t * t)
	model.use(Surface.ROPE, Color("9c8a66"))
	const ACROSS := 18
	const DOWN := 7
	model.sway = 0.015
	for i in ACROSS + 1:
		for j in DOWN:
			for way: int in [-1, 1]:
				if i + way < 0 or i + way > ACROSS or (i + j) % 2:
					continue
				model.spar(hang.call(float(i) / ACROSS, float(j) / DOWN), hang.call(float(i + way) / ACROSS, float(j + 1) / DOWN), 0.008, 0.008, 3)
	for i in 9:
		model.use(Surface.WOOD, Color("b0643e")).ball(hang.call(i / 8.0, 0.0), Vector3(0.14, 0.1, 0.1), 8)
	model.sway = 0.0


static func coil(model: MeshMaker, foot: Vector3) -> void:
	_copy(model, "coil", func(part: MeshMaker) -> void:
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 61:
			var angle := TAU * i / 14.0
			var out := 0.3 - 0.012 * (i % 28) / 28.0 * 6.0
			path.append(Vector3(cos(angle) * out, 0.035 + 0.045 * floorf(i / 14.0), sin(angle) * out))
			radii.append(0.03)
		part.use(Surface.ROPE, ROPE).tube(path, radii, 6),
		Transform3D(Basis.IDENTITY, foot))


## A cannon on a wooden carriage, pointing along +Z.
static func cannon(model: MeshMaker, wood := Color("6b4a30")) -> void:
	carriage(model, wood)
	barrel_of_a_cannon(model)


static func carriage(model: MeshMaker, wood: Color) -> void:
	_copy(model, "carriage" + wood.to_html(), func(part: MeshMaker) -> void:
		part.use(Surface.WOOD, wood)
		for side: float in [-1.0, 1.0]:
			part.box(Vector3(side * 0.24, 0.42, 0.0), Vector3(0.1, 0.34, 1.15))
			for z: float in [-0.38, 0.4]:
				part.spar(Vector3(side * 0.18, 0.17, z), Vector3(side * 0.36, 0.17, z), 0.17, 0.17)
		part.box(Vector3(0.0, 0.32, 0.0), Vector3(0.46, 0.1, 1.0)))


## Cannons.AXLE is what it tilts on.
static func barrel_of_a_cannon(model: MeshMaker) -> void:
	_copy(model, "cannon", func(part: MeshMaker) -> void:
		part.place = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.68, -0.62))
		part.use(Surface.IRON, IRON)
		part.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, -0.17), Vector2(0.05, -0.16), Vector2(0.05, -0.08), Vector2(0.12, -0.06), Vector2(0.2, 0.0), Vector2(0.2, 0.08),
				Vector2(0.185, 0.1), Vector2(0.175, 0.7), Vector2(0.19, 0.71), Vector2(0.19, 0.77), Vector2(0.165, 0.78), Vector2(0.13, 1.55), Vector2(0.165, 1.62), Vector2(0.165, 1.7), Vector2(0.09, 1.7), Vector2(0.085, 1.3)]), 16)
		part.place = Transform3D.IDENTITY)


# --- On the farm ----------------------------------------------------------------------

## A stone tower mill without its sails. They go at `windmill_hub()`.
static func windmill(model: MeshMaker, wall: Color, roof: Color) -> void:
	model.use(Surface.COBBLES, STONE).lathe(Vector3(0.0, -1.0, 0.0), PackedVector2Array([Vector2(3.5, 0.0), Vector2(3.25, 2.2), Vector2(3.25, 2.4), Vector2(0.0, 2.4)]), 24)
	model.use(Surface.PLASTER, wall).lathe(Vector3(0.0, 1.0, 0.0), PackedVector2Array([Vector2(3.05, 0.0), Vector2(2.75, 3.0), Vector2(2.45, 6.0), Vector2(2.2, 8.6), Vector2(2.2, 8.8), Vector2(0.0, 8.8)]), 24)
	model.use(Surface.WOOD, TIMBER)
	for y: float in [3.7, 9.55]: # hoops of timber
		var out := 3.08 - y * 0.082
		model.lathe(Vector3(0.0, y, 0.0), PackedVector2Array([Vector2(out - 0.1, 0.0), Vector2(out + 0.1, 0.0), Vector2(out + 0.1, 0.22), Vector2(out - 0.1, 0.22)]), 24)
	model.use(Surface.THATCH, roof)
	hip(model, Vector3(0.0, 9.9, 0.0), Vector3(5.6, 2.9, 6.4), 0.4, 0.75, 0.25)
	model.use(Surface.WOOD, TIMBER)
	model.box(Vector3(0.0, 10.35, 2.4), Vector3(1.1, 0.95, 1.5))
	model.spar(Vector3(0.0, 10.4, 2.0), Vector3(0.0, 10.4, 3.9), 0.19, 0.17)
	model.spar(Vector3(0.0, 10.2, -2.4), Vector3(0.0, 0.6, -6.0), 0.12, 0.14) # the pole that turns the top
	door(model, Vector3(0.0, 1.35, 3.0), Vector3.BACK, Color("7c4a2c"), 1.1, 2.0)
	model.use(Surface.MASONRY, STONE)
	for i in 3:
		model.box(Vector3(0.0, 1.0 - i * 0.36, 3.75 + i * 0.42), Vector3(2.0 + i * 0.4, 0.36, 0.5), 0.03)
	for spot: Vector3 in [Vector3(0.6, 4.9, 0.0), Vector3(-0.7, 7.0, 0.0), Vector3(2.4, 5.6, 0.0), Vector3(3.8, 4.7, 0.0)]:
		var out := Vector3(sin(spot.x), 0.0, cos(spot.x))
		window(model, out * (3.0 - (spot.y - 1.0) * 0.1) + Vector3.UP * spot.y, out, Color(0, 0, 0, 0), 0.65, 0.85)


static func windmill_hub() -> Vector3:
	return Vector3(0.0, 10.4, 3.75)


## Four lattice sails with canvas on them, turning around Z.
static func windmill_blades(model: MeshMaker) -> void:
	model.use(Surface.WOOD, TIMBER).spar(Vector3(0, 0, -0.2), Vector3(0, 0, 0.35), 0.24, 0.2)
	for i in 4:
		model.place = Transform3D(Basis(Vector3.BACK, i * PI * 0.5 + 0.35), Vector3.ZERO)
		model.use(Surface.WOOD, TIMBER)
		model.spar(Vector3.ZERO, Vector3(0.0, 6.6, 0.0), 0.12, 0.06)
		for j in 8:
			model.spar(Vector3(-0.12, 1.5 + j * 0.7, 0.05), Vector3(1.35, 1.5 + j * 0.7, 0.05 + 0.12), 0.03, 0.025, 5)
		for x: float in [0.65, 1.33]:
			model.spar(Vector3(x, 1.4, 0.05 + x * 0.09), Vector3(x, 6.45, 0.05 + x * 0.09), 0.028, 0.028, 5)
		cloth(model, Vector3(0.12, 6.35, 0.1), Vector3(1.16, 0.0, 0.1), Vector3(0.0, -4.7, 0.0), Color("e3d8c0"), 0.0, Surface.SAIL)
	model.place = Transform3D.IDENTITY


static func haystack(model: MeshMaker, size := 1.0) -> void:
	_copy(model, "haystack", func(part: MeshMaker) -> void:
		part.use(Surface.THATCH, Color("bd9c58"))
		part.lathe(Vector3.ZERO, PackedVector2Array([Vector2(1.5, -0.3), Vector2(1.55, 0.3), Vector2(1.42, 0.9), Vector2(1.05, 1.55), Vector2(0.55, 2.1), Vector2(0.14, 2.35), Vector2(0.0, 2.36)]), 18)
		part.use(Surface.WOOD, TIMBER).spar(Vector3(0.0, 2.2, 0.0), Vector3(0.0, 2.8, 0.0), 0.05, 0.04),
		Transform3D(Basis(Vector3.UP, model.random.randf() * TAU).scaled(Vector3.ONE * size), Vector3.ZERO))


## A round bale of hay, lying on its side.
static func bale(model: MeshMaker) -> void:
	_copy(model, "bale", func(part: MeshMaker) -> void:
		part.use(Surface.THATCH, Color("bd9c58")).spar(Vector3(-0.6, 0.6, 0.0), Vector3(0.6, 0.6, 0.0), 0.62, 0.62, 18)
		part.use(Surface.ROPE, ROPE)
		for x: float in [-0.3, 0.3]:
			part.place = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x + 0.02, 0.6, 0.0))
			part.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.615, 0.0), Vector2(0.64, 0.02), Vector2(0.615, 0.04)]), 18))


static func pumpkin(model: MeshMaker, spot: Vector3, size: float) -> void:
	_copy(model, "pumpkin", func(part: MeshMaker) -> void:
		part.use(Surface.LEATHER, Color("d0762a"))
		var rows: Array[PackedVector3Array] = []
		for i in 7:
			var down := PI * (0.06 + 0.88 * i / 6.0)
			var row := PackedVector3Array()
			for j in 25:
				var around := -TAU * (j % 24) / 24.0
				var out := sin(down) * 0.4 * (0.9 + 0.1 * absf(cos(around * 4.0)))
				row.append(Vector3(cos(around) * out, 0.27 + cos(down) * 0.27 - 0.06 * float(i == 0), sin(around) * out))
			rows.append(row)
		part.shell(rows)
		part.use(Surface.WOOD, Color("6c7a3c")).tube(PackedVector3Array([Vector3(0, 0.45, 0), Vector3(0, 0.6, 0), Vector3(0.09, 0.68, 0)]), PackedFloat32Array([0.06, 0.045, 0.05]), 6),
		Transform3D(Basis(Vector3.UP, spot.x * 9.0).scaled(Vector3.ONE * size), spot))


static func scarecrow(model: MeshMaker) -> void:
	model.use(Surface.WOOD, GREY_WOOD)
	model.spar(Vector3(0, -0.3, 0), Vector3(0, 1.75, 0), 0.05, 0.05)
	model.spar(Vector3(-0.8, 1.35, 0), Vector3(0.8, 1.42, 0), 0.04, 0.04)
	model.use(Surface.CLOTH, Color("7a4a3c"))
	model.lathe(Vector3(0, 0.7, 0), PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.2, 0.45), Vector2(0.24, 0.7), Vector2(0.06, 0.8)]), 12)
	for side: float in [-1.0, 1.0]:
		model.tube(PackedVector3Array([Vector3(side * 0.15, 1.36, 0), Vector3(side * 0.7, 1.39, 0)]), PackedFloat32Array([0.11, 0.15]), 10)
		model.use(Surface.THATCH, STRAW).tube(PackedVector3Array([Vector3(side * 0.66, 1.39, 0), Vector3(side * 0.88, 1.36, 0)]), PackedFloat32Array([0.08, 0.02]), 8)
		model.use(Surface.CLOTH, Color("7a4a3c"))
	model.use(Surface.CLOTH, Color("cdb98b")).ball(Vector3(0, 1.72, 0), Vector3(0.3, 0.34, 0.3), 12)
	model.use(Surface.PLAIN, Color("2a2018"))
	for side: float in [-1.0, 1.0]:
		model.ball(Vector3(side * 0.065, 1.76, 0.14), Vector3.ONE * 0.045, 6)
	model.box(Vector3(0, 1.65, 0.145), Vector3(0.13, 0.018, 0.02), 0.0)
	model.use(Surface.THATCH, STRAW).lathe(Vector3(0, 1.84, 0), PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.38, -0.05), Vector2(0.38, -0.02), Vector2(0.16, 0.03), Vector2(0.12, 0.2), Vector2(0.0, 0.22)]), 14)


## A low wall of loose stones. It follows the ground if the points do.
static func stone_wall(model: MeshMaker, points: PackedVector3Array, high := 0.85, stone := STONE) -> void:
	model.use(Surface.COBBLES, stone)
	for i in points.size() - 1:
		var along := points[i + 1] - points[i]
		var side := along.cross(Vector3.UP).normalized() * 0.24
		var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
		for j in 5:
			var spot := points[i] + along * j / 4.0
			var bump := 0.05 * sin(spot.x * 3.1 + spot.z * 2.3)
			for row: Array in [[0, -1.25, -0.3], [1, -0.85, high * 0.9 + bump], [2, -0.45, high + bump], [3, 0.45, high + bump], [4, 0.85, high * 0.9 + bump], [5, 1.25, -0.3]]:
				rows[row[0]].append(spot + side * row[1] + Vector3.UP * row[2])
		model.sheet(rows)
	for end: int in [0, points.size() - 1]:
		model.box(points[end] + Vector3.UP * (high * 0.5 - 0.1), Vector3(0.62, high + 0.4, 0.62), 0.06)


## A stone or iron bowl for a fire. The fire goes 1.05 m up.
static func brazier(model: MeshMaker) -> void:
	_copy(model, "brazier", func(part: MeshMaker) -> void:
		part.use(Surface.IRON, IRON)
		for i in 3:
			var out := Vector3(cos(TAU * i / 3.0), 0.0, sin(TAU * i / 3.0))
			part.tube(PackedVector3Array([out * 0.42 + Vector3.UP * -0.05, out * 0.2 + Vector3.UP * 0.45, out * 0.36 + Vector3.UP * 0.95]), PackedFloat32Array([0.03, 0.03, 0.03]), 6)
		part.lathe(Vector3(0, 0.62, 0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.24, 0.04), Vector2(0.4, 0.28), Vector2(0.43, 0.28), Vector2(0.43, 0.33), Vector2(0.38, 0.33), Vector2(0.2, 0.12), Vector2(0.0, 0.1)]), 16)
		part.glow = 1.0
		for i in 9:
			part.use(Surface.PLAIN, Color("ff7a24") if i % 2 else Color("c23a16")).ball(Vector3(cos(i * 2.4) * 0.08 * sqrt(i), 0.84, sin(i * 2.4) * 0.08 * sqrt(i)), Vector3.ONE * 0.17, 6, 0.25)
		part.glow = 0.0)


# --- In the swamp ---------------------------------------------------------------------

## A long, narrow boat carved from one trunk.
static func canoe(model: MeshMaker, paint: Color) -> void:
	_copy(model, "rowboat " + paint.to_html(), _draw_rowboat.bind(paint), Transform3D(Basis.from_scale(Vector3(0.62, 0.68, 1.22)), Vector3.ZERO))


## A tree on arching roots. `size` 1 is about 6 m tall.
static func mangrove(model: MeshMaker, leaves: MeshMaker, size := 1.0, limbs := 7) -> void:
	var random := model.random
	var plant := Plants.Plant.new(1, false)
	plant.wood = model
	plant.leaves = leaves
	plant.random = random
	var trunk := Vector3(random.randf_range(-0.2, 0.2), 2.0, random.randf_range(-0.2, 0.2)) * size
	model.use(Surface.BARK, Color("7b6750"))
	model.tube(PackedVector3Array([Vector3(0, 0.75, 0) * size, Vector3(0.04, 1.2, 0) * size, trunk, trunk + Vector3(0, 0.9, 0) * size]),
			PackedFloat32Array([0.34, 0.27, 0.23, 0.16].map(func(r: float) -> float: return r * size)), 0, false)
	for i in 11: # roots
		var angle := i * 2.4 + random.randf() * 0.4
		var out := Vector3(cos(angle), 0.0, sin(angle)) * random.randf_range(0.8, 1.55) * size
		var top := Vector3(out.x * 0.12, random.randf_range(0.8, 1.25) * size, out.z * 0.12)
		model.tube(PackedVector3Array([top, out * 0.45 + Vector3.UP * top.y * 0.92, out * 0.85 + Vector3.UP * top.y * 0.45, out + Vector3.DOWN * 0.7 * size]),
				PackedFloat32Array([0.13 * size, 0.1 * size, 0.08 * size, 0.06 * size]), 7 if size < 1.8 else 9, false)
	var crown := trunk + Vector3(0, 1.4, 0) * size
	for i in limbs:
		var angle := i * 2.4 + random.randf() * 0.5
		var spread := random.randf_range(1.2, 2.3) * size if i > 0 else 0.2
		var end := trunk + Vector3(cos(angle) * spread, random.randf_range(0.7, 1.9) * size, sin(angle) * spread)
		var start := trunk + Vector3.UP * random.randf_range(-0.5, 0.7) * size
		model.use(Surface.BARK, Color("7b6750"))
		model.tube(PackedVector3Array([start, start.lerp(end, 0.5) + Vector3(0, 0.15 * size, 0), end]), PackedFloat32Array([0.14 * size, 0.09 * size, 0.04 * size]), 7, false)
		Plants._leaf_ball(plant, end, random.randf_range(0.85, 1.15) * size, crown, roundi(80.0 * minf(size, 2.4)), 0.42 * sqrt(size) * (0.75 + size * 0.25), Color("66913f").lerp(Color("3f6d33"), random.randf()))
	leaves.sway = 0.0
	leaves.light = 1.0
