@tool
class_name HeadMaker
## Sculpts faces, and draws hair, beards and hats. In here a head is 1 unit tall, has its middle
## at the brush and faces -Z. So shrink the brush to the size of head you want.

const PALE := Color("ded9cd")
const LIPS := 19 # the row of a sculpture that runs along the mouth, where it comes apart
const TEETH := Color("e4dcc4")

## A sculpted face, kept so that everyone with the same one can share it.
class Sculpture:
	var rows: Array[PackedVector3Array]
	var ups: PackedFloat32Array
	var face: MeshMaker # white, so it can be tinted any skin colour
	var jaw: MeshMaker # everything below the mouth

static var _faces: Dictionary[Outfit.Face, Sculpture] = {}
static var _lock := Mutex.new() # people get drawn on several threads at once


static func draw(model: MeshMaker, look: Outfit) -> void:
	var clay := _sculpture(look.face)
	model.stamp(clay.face, Transform3D.IDENTITY, look.skin)
	model.bones_by = _pull_jaw
	model.stamp(clay.jaw, Transform3D.IDENTITY, look.skin)
	model.bones_by = Callable()
	_draw_mouth(model)
	_draw_eyes(model, look)
	if look.beard != Outfit.Beard.NONE:
		_draw_beard(model, clay, look)
	_draw_hair(model, clay, look)
	draw_hat(model, look.hat, look.hat_color)
	if look.earring:
		model.use(Surface.POLISHED, Color("d3a23c"))
		var ring := PackedVector3Array()
		for i in 9:
			ring.append(Vector3(0.36, -0.165 + sin(TAU * i / 8.0) * 0.035, 0.02 + cos(TAU * i / 8.0) * 0.035))
		model.tube(ring, PackedFloat32Array([0.008, 0.008, 0.008, 0.008, 0.008, 0.008, 0.008, 0.008, 0.008]), 5, false)


# --- The face -------------------------------------------------------------------------

static func _sculpture(face: Outfit.Face) -> Sculpture:
	_lock.lock()
	if not _faces.has(face):
		var clay := Sculpture.new()
		clay.ups = PackedFloat32Array([90.0, 72.0, 56.0, 42.0, 30.0, 21.0, 14.0, 8.5, 4.0, 0.0, -4.0, -8.0, -12.0, -15.5, -18.5, -21.5, -24.5, -27.5, -30.5, -33.0, -35.5, -39.0, -43.0, -48.0, -54.0, -62.0, -73.0, -90.0])
		clay.rows = Clay.sculpt(_solid.bind(face), 38, clay.ups)
		var model := MeshMaker.new(5)
		model.shade_by = func(point: Vector3) -> float: # less light gets into the eye sockets and under the chin
			var side := Vector3(absf(point.x), point.y, point.z)
			return 1.0 - 0.35 * _near(side, Vector3(0.115, 0.005, -0.36), 0.1) - 0.45 * smoothstep(-0.38, -0.5, point.y) * smoothstep(-0.3, 0.1, point.z) - 0.3 * _near(side, Vector3(0.0, -0.19, -0.4), 0.06) \
					- 0.42 * _near(side, Vector3(0.075, -0.1, -0.375), 0.075) - 0.5 * _near(side, Vector3(0.035, -0.172, -0.43), 0.03) - 0.16 * _near(side, Vector3(0.13, -0.2, -0.35), 0.08)
		model.paint_by = func(point: Vector3) -> Color:
			var side := Vector3(absf(point.x), point.y, point.z)
			var lips := 1.0 - smoothstep(0.7, 1.2, ((side - Vector3(0.0, -0.263, -0.4)) / Vector3(0.1, 0.045, 0.09)).length())
			var flush := maxf(_near(side, Vector3(0.18, -0.1, -0.33), 0.13), _near(side, Vector3(0.0, -0.14, -0.5), 0.09)) * 0.4
			var up := rad_to_deg(asin(clampf(point.y / point.length(), -1.0, 1.0)))
			var line := (1.0 - smoothstep(0.3, 1.5, absf(up + 33.0))) * (1.0 - smoothstep(0.075, 0.105, side.x)) * smoothstep(-0.2, -0.3, point.z)
			return Color.WHITE.lerp(Color(0.82, 0.62, 0.62), lips).lerp(Color(1.0, 0.86, 0.83), flush).lerp(Color(0.42, 0.26, 0.25), line)
		model.use(Surface.SKIN, Color.WHITE)
		model.grain = 1.0 / BodyMaker.HEAD_SIZE # heads get shrunk, but the pores shouldn't
		var jaw := MeshMaker.new(6)
		jaw.shade_by = model.shade_by
		jaw.paint_by = model.paint_by
		jaw.use(Surface.SKIN, Color.WHITE)
		jaw.grain = model.grain
		model.shell_in_two(clay.rows, LIPS, jaw)
		clay.jaw = jaw
		model.paint_by = Callable()
		model.shade_by = Callable()
		for side: float in [-1.0, 1.0]: # ears
			model.place = Transform3D(Basis(Vector3.UP, side * 0.42) * Basis(Vector3.RIGHT, -0.18), Vector3(0.338 * side, -0.025, 0.05))
			model.use(Surface.SKIN, Color(1.0, 0.95, 0.93)).ball(Vector3.ZERO, Vector3(0.055, 0.225, 0.14), 10)
			model.light = 0.7
			model.use(Surface.SKIN, Color(0.86, 0.7, 0.66)).ball(Vector3(0.018 * side, 0.012, -0.006), Vector3(0.036, 0.13, 0.075), 8)
			model.light = 1.0
		model.place = Transform3D.IDENTITY
		clay.face = model
		_faces[face] = clay
	var found := _faces[face]
	_lock.unlock()
	return found


static func _near(point: Vector3, middle: Vector3, reach: float) -> float:
	return 1.0 - smoothstep(0.0, reach, point.distance_to(middle))


## A few shapes melted together and carved, like the skulls in Bones.
static func _solid(point: Vector3, face: Outfit.Face) -> float:
	var p := Vector3(absf(point.x), point.y, point.z)
	var wide: float = [1.05, 0.95, 0.98][face]
	var jaw: float = [0.13, 0.08, 0.1][face]
	var nose: float = [1.2, 1.0, 1.4][face]
	var gap := Clay.egg(p, Vector3(0.0, 0.13, 0.055), Vector3(0.335 * wide, 0.365, 0.41))
	gap = Clay.melt(gap, Clay.egg(p, Vector3(0.0, -0.1, -0.1), Vector3(0.275 * wide, 0.34, 0.285)), 0.1)
	gap = Clay.melt(gap, Clay.block(p, Vector3(0.0, -0.375, -0.16), Vector3(jaw, 0.025, 0.09), 0.09), 0.12) # jaw
	gap = Clay.melt(gap, Clay.egg(p, Vector3(0.0, -0.42, -0.31), Vector3(jaw * 0.62, 0.06, 0.06)), 0.07) # chin
	gap = Clay.melt(gap, Clay.egg(p, Vector3(0.17 * wide, -0.075, -0.25), Vector3(0.1, 0.085, 0.09)), 0.1) # cheeks
	gap = Clay.melt(gap, Clay.bar(p, Vector3(0.03, 0.085, -0.37), Vector3(0.2, 0.075, -0.285), 0.026 if face == Outfit.Face.FINE else 0.036), 0.06) # brows
	gap = Clay.carve(gap, Clay.egg(p, Vector3(0.125, 0.0, -0.44), Vector3(0.088, 0.052, 0.085)), 0.05) # eye sockets
	if face == Outfit.Face.OLD:
		gap = Clay.carve(gap, Clay.egg(p, Vector3(0.2, -0.21, -0.34), Vector3(0.05, 0.1, 0.06)), 0.07) # hollow cheeks
	gap = Clay.melt(gap, Clay.bar(p, Vector3(0.0, 0.03, -0.375), Vector3(0.0, -0.12, -0.4 - 0.055 * nose), 0.03 * nose), 0.03) # nose
	gap = Clay.melt(gap, Clay.egg(p, Vector3(0.0, -0.142, -0.4 - 0.052 * nose), Vector3(0.045, 0.04, 0.05) * nose), 0.03)
	gap = Clay.melt(gap, Clay.egg(p, Vector3(0.046 * nose, -0.155, -0.415), Vector3(0.03, 0.028, 0.045) * nose), 0.02) # nostrils
	gap = Clay.melt(gap, Clay.egg(p, Vector3(0.0, -0.236, -0.385), Vector3(0.088, 0.03, 0.042)), 0.03) # lips
	gap = Clay.melt(gap, Clay.egg(p, Vector3(0.0, -0.29, -0.375), Vector3(0.072, 0.03, 0.045)), 0.03)
	return Clay.carve(gap, Clay.bar(p, Vector3(0.0, -0.264, -0.45), Vector3(0.09, -0.262, -0.405), 0.014), 0.014)


## How far something below the mouth moves when it opens. It's the most in the middle of the lips and nothing at the
## corners, so that the mouth opens like a mouth and not like a letterbox.
static func _pull_jaw(point: Vector3) -> Vector3:
	var p := (point - BodyMaker.HEAD_MIDDLE) / BodyMaker.HEAD_SIZE
	var below := (-33.0 - rad_to_deg(asin(clampf(p.y / maxf(p.length(), 0.01), -1.0, 1.0)))) / 13.0
	var at_the_lips := 1.0 - smoothstep(0.035, 0.1, absf(p.x))
	var moved := lerpf(at_the_lips, 1.0, smoothstep(0.0, 1.0, below)) * smoothstep(0.14, -0.14, p.z)
	return Vector3(Figure.Joint.HEAD, Figure.Joint.JAW, moved)


## It's dark in there, apart from the teeth. You only see it when they talk.
static func _draw_mouth(model: MeshMaker) -> void:
	for lower: bool in [false, true]:
		model.bone = Figure.Joint.JAW if lower else Figure.Joint.HEAD
		model.light = 0.35
		model.use(Surface.PLAIN, Color("3a1513")).ball(Vector3(0.0, -0.29 if lower else -0.247, -0.322), Vector3(0.19, 0.11, 0.115), 12)
		model.light = 0.8
		model.use(Surface.SKIN, TEETH)
		var y := -0.288 if lower else -0.246
		for i in 6:
			var turn := (i - 2.5) * 0.3
			model.ball(Vector3(sin(turn) * 0.075, y, -0.31 - cos(turn) * 0.072), Vector3(0.023, 0.03, 0.014), 6)
	model.light = 1.0
	model.bone = Figure.Joint.HEAD


static func _draw_eyes(model: MeshMaker, look: Outfit) -> void:
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(0.122 * side, 0.004, -0.336)
		model.use(Surface.GEM, Color(PALE, 1.0)).ball(eye, Vector3.ONE * 0.112, 12)
		model.use(Surface.GEM, look.eye_color).ball(eye + Vector3(-0.002 * side, 0.0, -0.037), Vector3(0.05, 0.05, 0.05), 10)
		model.use(Surface.GEM, Color("0b0908")).ball(eye + Vector3(-0.002 * side, 0.0, -0.05), Vector3(0.027, 0.027, 0.03), 8)
		model.use(Surface.SKIN, look.skin.darkened(0.06))
		model.bone = Figure.Joint.LIDS
		model.ball(eye + Vector3(0.0, 0.037, 0.01), Vector3(0.134, 0.112, 0.132), 12) # lids
		model.bone = Figure.Joint.HEAD
		model.ball(eye + Vector3(0.0, -0.043, 0.012), Vector3(0.128, 0.09, 0.122), 12)
		var lashes := PackedVector3Array()
		for i in 6:
			var angle := lerpf(-1.05, 1.05, i / 5.0)
			lashes.append(eye + Vector3(sin(angle) * 0.057 * side, 0.0125 - 0.022 * sin(angle) * sin(angle), -cos(angle) * 0.0595))
		model.bone = Figure.Joint.LIDS
		model.use(Surface.HAIR, look.hair_color.darkened(0.55)).tube(lashes, PackedFloat32Array([0.003, 0.0055, 0.0065, 0.0065, 0.006, 0.003]), 5)
		model.bone = Figure.Joint.BROWS
		var thick := 0.8 if look.face == Outfit.Face.FINE else 1.25
		model.use(Surface.HAIR, look.hair_color.darkened(0.2))
		model.tube(PackedVector3Array([Vector3(0.042 * side, 0.07, -0.408), Vector3(0.09 * side, 0.092, -0.406), Vector3(0.15 * side, 0.095, -0.368), Vector3(0.205 * side, 0.066, -0.302)]),
				PackedFloat32Array([0.01 * thick, 0.018 * thick, 0.016 * thick, 0.005]), 6)
		model.bone = Figure.Joint.HEAD


# --- Hair -----------------------------------------------------------------------------

## Draws the head again, pushed out where there's hair and pulled in where there isn't. `push`
## takes how far round a point is (0 at the front, 180 at the back) and how far up, in degrees,
## and returns how far to move it.
static func _grow(model: MeshMaker, clay: Sculpture, push: Callable, from := 0, to := -1) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in range(from, clay.rows.size() if to < 0 else to):
		var row := PackedVector3Array()
		for point in clay.rows[i]:
			var out := point.normalized()
			var by: Vector3 = push.call(rad_to_deg(atan2(absf(out.x), -out.z)), clay.ups[i], out)
			row.append(point + by)
		rows.append(row)
	model.along = Vector3.UP
	model.shell(rows)
	model.along = Vector3.ZERO


## Where there isn't any hair it's hidden just under the skin. That has to be further in near the mouth, or you'd see it
## when they open it.
static func _behind_the_mouth(around: float, up: float) -> float:
	return 0.24 * smoothstep(62.0, 46.0, around) * smoothstep(-8.0, -16.0, up)


static func _draw_hair(model: MeshMaker, clay: Sculpture, look: Outfit) -> void:
	var style := look.hair
	var is_bald := style == Outfit.Hair.BALD
	var bulk: float = {Outfit.Hair.SHORT: 0.035, Outfit.Hair.LONG: 0.06, Outfit.Hair.TIED: 0.035, Outfit.Hair.BUN: 0.04, Outfit.Hair.SHAGGY: 0.09, Outfit.Hair.BALD: 0.014}[style]
	var is_flat := look.hat != Outfit.Hat.NONE
	if is_flat:
		bulk = minf(bulk, 0.016) # squashed by the hat
	var long := style in [Outfit.Hair.LONG, Outfit.Hair.SHAGGY]
	# How low the hair grows, from the forehead round to the back of the neck.
	var is_parted := style in [Outfit.Hair.LONG, Outfit.Hair.BUN, Outfit.Hair.TIED]
	var line := func(around: float, side: float) -> float:
		if around < 45.0:
			var top := 41.0 if look.face == Outfit.Face.OLD else 34.0
			if is_parted: # in the middle, or to one side
				top += 11.0 * (1.0 - around / 45.0)
			else:
				top += 7.0 * sin(around / 45.0 * PI) * signf(side)
			return lerpf(top, 24.0, around / 45.0)
		if around < 78.0:
			return lerpf(24.0, -14.0, (around - 45.0) / 33.0)
		if around < 105.0: # over the ears
			return lerpf(-14.0, -4.0 if not long else -20.0, (around - 78.0) / 27.0)
		return lerpf(-4.0 if not long else -20.0, -38.0, minf((around - 105.0) / 40.0, 1.0))
	model.use(Surface.HAIR, look.hair_color)
	_grow(model, clay, func(around: float, up: float, out: Vector3) -> Vector3:
		var edge: float = line.call(around, out.x)
		var thick := smoothstep(edge - 2.0, edge + lerpf(26.0, 12.0, minf(around / 60.0, 1.0)), up)
		if is_bald:
			thick = minf(thick, 1.0 - smoothstep(18.0, 34.0, up)) * smoothstep(60.0, 80.0, around)
		var clump := 1.0 + 0.2 * sin(around * 0.42 + up * 0.11) * (0.0 if is_flat else 2.2 if style == Outfit.Hair.SHAGGY else 0.4 if is_bald else 1.0)
		return out * (lerpf(-0.045, bulk * clump, thick) if thick > 0.0 else -0.045 - _behind_the_mouth(around, up)), 0, 25)
	match style:
		Outfit.Hair.LONG, Outfit.Hair.SHAGGY: # hangs down behind the ears
			var low := -0.86 if style == Outfit.Hair.LONG else -0.62
			var rows: Array[PackedVector3Array] = []
			for i in 7:
				var down := i / 6.0
				var row := PackedVector3Array()
				for j in 17:
					var angle := lerpf(-1.42, 1.42, j / 16.0)
					var wide := lerpf(0.35, 0.41, sin(down * PI * 0.8)) * (1.0 + 0.05 * sin(j * 2.4 + i * 0.7))
					var y := lerpf(0.02, low + 0.07 * sin(j * 1.9), down)
					row.append(Vector3(sin(angle) * wide, y, 0.06 + cos(angle) * wide * lerpf(1.08, 0.72, down)))
				rows.append(row)
			model.along = Vector3.UP
			model.slab(rows, 0.05)
			model.along = Vector3.ZERO
		Outfit.Hair.TIED:
			model.tube(PackedVector3Array([Vector3(0.0, 0.02, 0.43), Vector3(0.0, -0.02, 0.53), Vector3(0.0, -0.18, 0.56), Vector3(0.01, -0.42, 0.5), Vector3(0.0, -0.6, 0.46)]), PackedFloat32Array([0.05, 0.075, 0.08, 0.06, 0.01]), 9)
			model.use(Surface.CLOTH, look.hat_color.darkened(0.3)).tube(PackedVector3Array([Vector3(0.0, 0.015, 0.45), Vector3(0.0, -0.005, 0.5)]), PackedFloat32Array([0.066, 0.066]), 9)
		Outfit.Hair.BUN:
			model.ball(Vector3(0.0, 0.3, 0.42), Vector3(0.3, 0.28, 0.26), 12, 0.03)


static func _draw_beard(model: MeshMaker, clay: Sculpture, look: Outfit) -> void:
	var style := look.beard
	var color := look.hair_color.darkened(0.05)
	if style in [Outfit.Beard.FULL, Outfit.Beard.LONG, Outfit.Beard.STUBBLE, Outfit.Beard.GOATEE]:
		var bulk: float = {Outfit.Beard.FULL: 0.075, Outfit.Beard.LONG: 0.1, Outfit.Beard.STUBBLE: 0.003, Outfit.Beard.GOATEE: 0.055}[style]
		var drop: float = {Outfit.Beard.FULL: 0.05, Outfit.Beard.LONG: 0.42, Outfit.Beard.STUBBLE: 0.0, Outfit.Beard.GOATEE: 0.09}[style]
		model.use(Surface.SKIN if style == Outfit.Beard.STUBBLE else Surface.HAIR, look.skin.lerp(color, 0.42) if style == Outfit.Beard.STUBBLE else color)
		model.bones_by = _pull_jaw
		_grow(model, clay, func(around: float, up: float, out: Vector3) -> Vector3:
			# It follows the jaw, and leaves room for the mouth.
			var top := lerpf(-37.0, -26.0, smoothstep(6.0, 26.0, around))
			top = lerpf(top, 2.0, smoothstep(45.0, 72.0, around))
			var thick := smoothstep(top + 1.5, top - 5.0, up) * (1.0 - smoothstep(80.0, 96.0, around)) * smoothstep(-86.0, -62.0, up + (0.0 if style != Outfit.Beard.LONG else 12.0))
			if style == Outfit.Beard.GOATEE:
				thick *= 1.0 - smoothstep(18.0, 34.0, around)
			if thick <= 0.0:
				return out * (-0.03 - _behind_the_mouth(around, up))
			var wave := 1.0 + 0.22 * sin(around * 0.5) + 0.15 * sin(around * 1.3 + up * 0.3)
			var hang := thick * drop * (1.0 - smoothstep(10.0, 62.0, around)) * smoothstep(-28.0, -48.0, up) * wave
			return out * lerpf(-0.03, bulk * wave * lerpf(1.0, 0.25, smoothstep(42.0, 82.0, around)), thick) + Vector3(0.0, -hang, -hang * 0.12), 8)
		model.bones_by = Callable()
	if style in [Outfit.Beard.FULL, Outfit.Beard.LONG, Outfit.Beard.MOUSTACHE, Outfit.Beard.GOATEE]:
		model.use(Surface.HAIR, color)
		var curl := 0.03 if style == Outfit.Beard.MOUSTACHE else -0.05
		for side: float in [-1.0, 1.0]:
			model.tube(PackedVector3Array([Vector3(0.0, -0.205, -0.425), Vector3(0.05 * side, -0.212, -0.425), Vector3(0.1 * side, -0.245, -0.395), Vector3(0.145 * side, -0.27 + curl, -0.36), Vector3(0.175 * side, -0.27 + curl * 2.2, -0.335)]),
					PackedFloat32Array([0.018, 0.03, 0.027, 0.018, 0.004]), 7)


# --- Hats -----------------------------------------------------------------------------

static func draw_hat(model: MeshMaker, hat: Outfit.Hat, color: Color, rank := 0) -> void:
	match hat:
		Outfit.Hat.BANDANA: _draw_bandana(model, color)
		Outfit.Hat.STRAW: _draw_straw_hat(model, color)
		Outfit.Hat.TRICORN: _draw_tricorn(model, color, rank)
		Outfit.Hat.HOOD: _draw_hood(model, color)
		Outfit.Hat.SCARF: _draw_scarf(model, color)
		Outfit.Hat.TOPPER: _draw_topper(model, color)


## Part of an egg that fits over the head, tipped back a little. `low` is how far down it goes
## at the front and at the back, in degrees.
static func _dome(size: Vector3, low: Vector2, folds: float) -> Array[PackedVector3Array]:
	var rows: Array[PackedVector3Array] = []
	for i in 9:
		var row := PackedVector3Array()
		for j in 29:
			var turn := TAU * (j % 28) / 28.0 # starts at the back
			var up := deg_to_rad(lerpf(90.0, lerpf(low.y, low.x, 0.5 - 0.5 * cos(turn)), i / 8.0))
			var out := Vector3(sin(turn) * cos(up), sin(up), cos(turn) * cos(up))
			row.append(Vector3(0.0, 0.13, 0.05) + out * size * (1.0 + folds * sin(turn * 3.0 + i * 0.9) * i / 8.0))
		rows.append(row)
	return rows


static func _draw_bandana(model: MeshMaker, color: Color) -> void:
	model.use(Surface.CLOTH, color)
	model.shell(_dome(Vector3(0.385, 0.405, 0.455), Vector2(8.0, -24.0), 0.018))
	var band := PackedVector3Array()
	for j in 25:
		var turn := TAU * j / 24.0
		var up := deg_to_rad(lerpf(-22.0, 9.0, 0.5 - 0.5 * cos(turn)))
		band.append(Vector3(0.0, 0.13, 0.05) + Vector3(sin(turn) * cos(up) * 0.38, sin(up) * 0.4, cos(turn) * cos(up) * 0.45))
	var radii := PackedFloat32Array()
	radii.resize(band.size())
	radii.fill(0.032)
	model.use(Surface.CLOTH, color.darkened(0.12)).tube(band, radii, 7, false)
	# The knot, with two ends hanging down.
	model.ball(Vector3(0.05, -0.04, 0.49), Vector3(0.12, 0.1, 0.09), 9)
	for end: Array in [[Vector3(0.09, -0.36, 0.6), 0.05], [Vector3(-0.02, -0.43, 0.55), 0.065]]:
		var rows: Array[PackedVector3Array] = []
		for i in 5:
			var down := i / 4.0
			var middle := Vector3(0.05, -0.04, 0.49).lerp(end[0], down) + Vector3(0.0, 0.0, 0.05 * sin(down * PI))
			var half: float = lerpf(0.02, end[1], sqrt(down))
			rows.append(PackedVector3Array([middle + Vector3(-half, 0.0, 0.0), middle + Vector3(0.0, 0.0, 0.012), middle + Vector3(half, 0.0, 0.0)]))
		model.slab(rows, 0.012)


static func _draw_straw_hat(model: MeshMaker, band: Color) -> void:
	const STRAW := Color("cfae66")
	model.place *= Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.0, 0.0, 0.02))
	model.use(Surface.THATCH, STRAW)
	var rows: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(0.0, 0.62), Vector2(0.2, 0.615), Vector2(0.3, 0.57), Vector2(0.36, 0.42), Vector2(0.41, 0.25), Vector2(0.47, 0.21), Vector2(0.7, 0.19), Vector2(0.95, 0.13), Vector2(0.99, 0.11), Vector2(0.95, 0.105), Vector2(0.7, 0.165), Vector2(0.4, 0.18)]:
		var row := PackedVector3Array()
		for j in 29:
			var turn := TAU * (j % 28) / 28.0
			var wave := 0.035 * sin(turn * 2.0 + 0.6) * smoothstep(0.45, 0.95, ring.x) + 0.012 * sin(turn * 7.0) * smoothstep(0.6, 0.95, ring.x)
			row.append(Vector3(sin(turn) * ring.x * 0.97, ring.y + wave, 0.04 + cos(turn) * ring.x * 1.08))
		rows.append(row)
	model.shell(rows)
	model.use(Surface.CLOTH, band.darkened(0.15)).place *= Transform3D(Basis.from_scale(Vector3(0.97, 1.0, 1.08)), Vector3(0.0, 0.0, 0.04))
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.425, 0.24), Vector2(0.39, 0.35)]), 28)
	model.place *= Transform3D(Basis.from_scale(Vector3(0.97, 1.0, 1.08)), Vector3(0.0, 0.0, 0.04)).affine_inverse()
	model.place *= Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.0, 0.0, 0.02)).affine_inverse()


## A top hat that's been under water for a few hundred years.
static func _draw_topper(model: MeshMaker, color: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(0.0, 1.0), Vector2(0.36, 1.005), Vector2(0.405, 0.975), Vector2(0.385, 0.8), Vector2(0.37, 0.6), Vector2(0.378, 0.4), Vector2(0.392, 0.27)]:
		var row := PackedVector3Array()
		for j in 25:
			var turn := TAU * (j % 24) / 24.0
			var dent := 0.03 * sin(turn * 2.0 + ring.y * 7.0) * smoothstep(0.3, 0.9, ring.y)
			row.append(Vector3(sin(turn) * (ring.x + dent) + 0.045 * ring.y, ring.y + 0.02 * sin(turn) * ring.y, 0.04 + cos(turn) * (ring.x + dent) * 1.12))
		rows.append(row)
	model.use(Surface.CLOTH, color).shell(rows)
	var brim: Array[PackedVector3Array] = []
	for ring: Vector3 in [Vector3(0.38, 0.285, 0.0), Vector3(0.5, 0.262, 0.4), Vector3(0.6, 0.27, 1.0), Vector3(0.615, 0.25, 1.0), Vector3(0.5, 0.238, 0.4), Vector3(0.38, 0.255, 0.0)]:
		var row := PackedVector3Array()
		for j in 25:
			var turn := TAU * (j % 24) / 24.0
			row.append(Vector3(sin(turn) * ring.x, ring.y + 0.085 * ring.z * absf(sin(turn)) - 0.03 * ring.z * absf(cos(turn)), 0.04 + cos(turn) * ring.x * 1.1))
		brim.append(row)
	model.shell(brim)
	var band: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(0.386, 0.45), Vector2(0.394, 0.44), Vector2(0.405, 0.3), Vector2(0.398, 0.285)]:
		var row := PackedVector3Array()
		for j in 25:
			var turn := TAU * (j % 24) / 24.0
			row.append(Vector3(sin(turn) * ring.x + 0.045 * ring.y, ring.y, 0.04 + cos(turn) * ring.x * 1.12))
		band.append(row)
	model.use(Surface.CLOTH, Color("8d2b32")).shell(band)


## A three-cornered hat. Grander for skeletons of a higher `rank`.
static func _draw_tricorn(model: MeshMaker, color: Color, rank: int) -> void:
	model.use(Surface.LEATHER, color)
	var crown: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(0.0, 0.66), Vector2(0.24, 0.64), Vector2(0.34, 0.56), Vector2(0.38, 0.4), Vector2(0.4, 0.22)]:
		var row := PackedVector3Array()
		for j in 25:
			var turn := TAU * (j % 24) / 24.0
			row.append(Vector3(sin(turn) * ring.x, ring.y, 0.04 + cos(turn) * ring.x * 1.14))
		crown.append(row)
	model.shell(crown)
	var brim: Array[PackedVector3Array] = []
	var edge := PackedVector3Array()
	for i in 5:
		var row := PackedVector3Array()
		for j in 37:
			var turn := TAU * (j % 36) / 36.0
			var fold := pow(0.5 + 0.5 * cos(3.0 * turn), 0.7) # 0 at the three corners, 1 where it's turned up
			var out := i / 4.0
			var flat := Vector2(lerpf(0.39, 0.98, out), 0.21 + 0.05 * out)
			var turned := Vector2(lerpf(0.39, 0.52, pow(out, 0.6)), 0.2 + 0.46 * pow(out, 1.3))
			var spot := flat.lerp(turned, fold)
			row.append(Vector3(sin(turn) * spot.x, spot.y, 0.04 + cos(turn) * spot.x * 1.1))
		brim.append(row)
		if i == 4:
			edge = row
	brim.reverse()
	model.slab(brim, 0.02)
	var radii := PackedFloat32Array()
	radii.resize(edge.size())
	radii.fill(0.018)
	model.use(Surface.POLISHED if rank >= 4 else Surface.CLOTH, Color("c79a3f") if rank >= 4 else color.lightened(0.18)).tube(edge, radii, 5, false)
	if rank >= 5: # a feather
		model.use(Surface.CLOTH, Color("8d2020"))
		var rows: Array[PackedVector3Array] = []
		for i in 8:
			var along := i / 7.0
			var middle := Vector3(0.42, 0.42 + 0.62 * sin(along * 1.9), 0.05 + 0.95 * along)
			var half := 0.13 * sin(along * PI * 0.9 + 0.25)
			rows.append(PackedVector3Array([middle + Vector3(0.0, half, half * 0.6), middle + Vector3(0.02, 0.0, 0.0), middle - Vector3(0.0, half, half * 0.6)]))
		model.slab(rows, 0.015)


static func _draw_hood(model: MeshMaker, color: Color) -> void:
	model.use(Surface.CLOTH, color)
	var rows: Array[PackedVector3Array] = []
	for i in 12:
		var down := i / 11.0
		var row := PackedVector3Array()
		var y := lerpf(0.6, -0.72, down)
		var wide := 0.46 * sqrt(clampf(1.0 - pow(maxf(0.35 - down, 0.0) / 0.35, 2.2), 0.0, 1.0)) + 0.14 * smoothstep(0.65, 1.0, down) + 0.012
		var open := lerpf(0.12, 0.74, smoothstep(0.0, 0.22, down)) - 0.16 * down # how much of the front is open
		for j in 25:
			var turn := lerpf(-PI + open, PI - open, j / 24.0)
			var fold := 1.0 + 0.03 * sin(turn * 5.0 + down * 6.0)
			row.append(Vector3(sin(turn) * wide * fold, y + 0.05 * cos(turn), 0.05 + cos(turn) * wide * 1.15 * fold))
		rows.append(row)
	model.slab(rows, 0.035)


static func _draw_scarf(model: MeshMaker, color: Color) -> void:
	model.use(Surface.CLOTH, color)
	model.shell(_dome(Vector3(0.39, 0.42, 0.48), Vector2(12.0, -46.0), 0.015))
	var rows: Array[PackedVector3Array] = [] # the corner that hangs down the back
	for i in 5:
		var down := i / 4.0
		var half := lerpf(0.3, 0.02, down)
		var middle := Vector3(0.0, lerpf(-0.12, -0.62, down), 0.47 - 0.03 * down)
		rows.append(PackedVector3Array([middle - Vector3(half, 0.0, 0.1 * (1.0 - down)), middle, middle + Vector3(half, 0.0, -0.1 * (1.0 - down))]))
	model.slab(rows, 0.02)
