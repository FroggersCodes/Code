@tool
class_name Bones
## Bones: skulls to wear, to fly on flags and to build islands out of, and the rest of a
## skeleton. They face -Z.

const BONE := Color("cfc6ac")
const OLD_BONE := Color("a79f88")

static var _skulls: Dictionary[Vector3, MeshMaker] = {}


## A skull `size` metres tall without its jaw. The middle is at the brush. Give big ones more
## `detail`, up to 2, and a smaller `grain` so the texture isn't blown up.
static func skull(model: MeshMaker, size := 0.24, color := BONE, detail := 1.0, grain := 1.0) -> void:
	var look := Vector3(detail, color.to_rgba32(), grain)
	if look not in _skulls:
		_skulls[look] = _sculpt(detail, color, grain)
	model.stamp(_skulls[look], Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))


## The lower jaw. It turns around the brush, which goes where `hinge()` says. `missing` lists
## teeth to leave out, from 0 to 11.
static func jaw(model: MeshMaker, size := 0.24, color := BONE, missing: Array[int] = []) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis.from_scale(Vector3.ONE * size), -hinge() * size)
	# Half of it, from the hinge to the chin: where it goes, how tall it is and how thick.
	const HALF: Array[Array] = [
		[Vector3(0.292, -0.13, 0.0), 0.02, 0.02], [Vector3(0.292, -0.155, 0.0), 0.075, 0.05], [Vector3(0.292, -0.24, -0.012), 0.12, 0.045], [Vector3(0.288, -0.35, -0.03), 0.155, 0.045],
		[Vector3(0.274, -0.46, -0.07), 0.17, 0.05], [Vector3(0.245, -0.53, -0.15), 0.15, 0.06], [Vector3(0.195, -0.565, -0.255), 0.13, 0.066], [Vector3(0.12, -0.59, -0.36), 0.135, 0.07], [Vector3(0.05, -0.6, -0.415), 0.155, 0.078],
	]
	var steps: Array[Array] = []
	for i in HALF.size():
		steps.append(HALF[i])
	for i in range(HALF.size() - 1, -1, -1):
		steps.append([HALF[i][0] * Vector3(-1, 1, 1), HALF[i][1], HALF[i][2]])
	var rows: Array[PackedVector3Array] = []
	for i in steps.size():
		var way: Vector3 = (steps[mini(i + 1, steps.size() - 1)][0] - steps[maxi(i - 1, 0)][0]).normalized()
		var middle: Vector3 = steps[i][0]
		var out := (Vector3(middle.x, 0.0, middle.z + 0.12)).slide(way).normalized()
		var up := out.cross(way)
		var row := PackedVector3Array()
		for j in 11:
			var angle := TAU * (j % 10) / 10.0
			row.append(middle + out * cos(angle) * steps[i][2] * 0.5 + up * sin(angle) * steps[i][1] * 0.5)
		rows.append(row)
	model.use(Surface.BONE, color).shell(rows)
	teeth(model, color, 1.0, 0.075, missing)
	model.place = before


## Where the jaw joins a skull that's 1 metre tall.
static func hinge() -> Vector3:
	return Vector3(0.0, -0.15, 0.0)


## A row of teeth for a skull that's 1 metre tall. `way` is -1 for the top ones and 1 for the
## bottom ones.
static func teeth(model: MeshMaker, color: Color, way: float, long := 0.09, missing: Array[int] = []) -> void:
	const COUNT := 12
	model.use(Surface.BONE, color.lightened(0.2))
	var before := model.place
	for i in COUNT:
		if i in missing:
			continue
		var angle := ((i + 0.5) / COUNT - 0.5) * 2.7
		model.place = before * Transform3D(Basis(Vector3.UP, -angle), Vector3(sin(angle) * 0.162, (-0.43 if way < 0.0 else -0.535) + way * long * 0.5, -0.215 - cos(angle) * 0.2))
		model.box(Vector3.ZERO, Vector3(0.034 if absf(angle) < 0.75 else 0.038, long, 0.034), 0.008)
	model.place = before


## Lights in the eye sockets.
static func eyes(model: MeshMaker, size: float, color: Color) -> void:
	model.glow = 1.0
	model.use(Surface.PLAIN, color)
	for side: float in [-1.0, 1.0]:
		model.ball(Vector3(0.15 * side, -0.035, -0.325) * size, Vector3.ONE * 0.062 * size, 8)
	model.glow = 0.0


## A long bone with a knob at each end.
static func long_bone(model: MeshMaker, from: Vector3, to: Vector3, thick: float, color := BONE) -> void:
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for step: Vector2 in [Vector2(0.0, 0.6), Vector2(0.035, 1.55), Vector2(0.09, 1.5), Vector2(0.17, 0.95), Vector2(0.5, 0.78), Vector2(0.83, 0.95), Vector2(0.91, 1.5), Vector2(0.965, 1.55), Vector2(1.0, 0.6)]:
		path.append(from.lerp(to, step.x))
		radii.append(thick * step.y)
	model.use(Surface.BONE, color).tube(path, radii, 8)


## Crossed bones behind a skull, for signs and carvings.
static func crossed(model: MeshMaker, reach: float, thick: float, color := BONE) -> void:
	for side: float in [-1.0, 1.0]:
		long_bone(model, Vector3(-reach * side, -reach * 0.62, 0.0), Vector3(reach * side, reach * 0.62, 0.02 * side), thick, color)


# --- Sculpting a skull ----------------------------------------------------------------
# A skull is a few solid shapes melted together, with the eyes and nose carved out. `_solid`
# says how far a point is from the surface, so walking inwards along a line until that gets to
# zero finds where the bone is.

static func _sculpt(detail: float, color: Color, grain: float) -> MeshMaker:
	var columns := int(20 * detail) * 2
	var ups: Array[float] = [90.0, 74.0, 59.0, 45.0, 33.0, 23.0, 15.0, 9.0, 4.0, -1.0, -6.0, -11.0, -16.0, -21.0, -26.0, -31.0, -36.0, -41.0, -46.0, -51.0, -57.0, -64.0, -74.0, -90.0]
	if detail < 0.8:
		ups = [90.0, 68.0, 47.0, 30.0, 17.0, 8.0, 0.0, -8.0, -16.0, -24.0, -32.0, -40.0, -48.0, -56.0, -68.0, -90.0]
	elif detail > 1.2:
		for i in range(ups.size() - 1, 0, -1):
			ups.insert(i, (ups[i - 1] + ups[i]) * 0.5)
	var rows: Array[PackedVector3Array] = []
	for degrees in ups:
		var row := PackedVector3Array()
		var up := deg_to_rad(degrees)
		for j in columns / 2 + 1: # one half, from the back to the front, with more points on the face
			var around := PI * pow(1.0 - 2.0 * j / columns, 1.5)
			var out := Vector3(sin(around) * cos(up), sin(up), -cos(around) * cos(up))
			var away := 0.85
			for i in 24:
				var gap := _solid(out * away)
				if gap < 0.0015:
					break
				away -= gap * 0.75
			row.append(out * away)
		for j in range(columns / 2 - 1, -1, -1):
			row.append(row[j] * Vector3(-1, 1, 1))
		rows.append(row)
	var bone := MeshMaker.new(3)
	bone.grain = grain
	bone.shade_by = func(point: Vector3) -> float: # dark inside the holes
		var side := Vector3(absf(point.x), point.y, point.z)
		return 1.0 - 0.94 * smoothstep(0.0, 0.085, -_whole(side)) - 0.55 * smoothstep(-0.3, -0.5, point.y) * smoothstep(-0.3, -0.1, point.z)
	bone.use(Surface.BONE, color).shell(rows)
	bone.shade_by = Callable()
	teeth(bone, color, -1.0)
	return bone


## Everything before the holes are carved out. Only works for the +X half.
static func _whole(point: Vector3) -> float:
	var gap := _egg(point, Vector3(0.0, 0.13, 0.07), Vector3(0.37, 0.355, 0.455))
	gap = _melt(gap, _egg(point, Vector3(0.0, 0.02, -0.18), Vector3(0.3, 0.23, 0.245)), 0.08) # forehead
	gap = _melt(gap, _egg(point, Vector3(0.0, -0.13, 0.13), Vector3(0.25, 0.22, 0.29)), 0.1) # base
	gap = _melt(gap, _block(point, Vector3(0.0, -0.28, -0.245), Vector3(0.105, 0.115, 0.1), 0.07), 0.07) # upper jaw
	gap = _melt(gap, _bar(point, Vector3(0.185, -0.17, -0.335), Vector3(0.335, -0.115, -0.06), 0.052), 0.05) # cheeks
	gap = _melt(gap, _bar(point, Vector3(0.06, 0.05, -0.415), Vector3(0.26, 0.055, -0.335), 0.035), 0.06) # brows
	return gap


static func _solid(point: Vector3) -> float:
	var side := Vector3(absf(point.x), point.y, point.z)
	var gap := _whole(side)
	gap = _carve(gap, _egg(side, Vector3(0.152, -0.045, -0.415), Vector3(0.105, 0.092, 0.16)), 0.025) # eyes
	gap = _carve(gap, _egg(side, Vector3(0.022, -0.2, -0.4), Vector3(0.036, 0.075, 0.11)), 0.02) # nose
	gap = _carve(gap, _egg(side, Vector3(0.27, -0.33, -0.27), Vector3(0.1, 0.105, 0.14)), 0.05) # under the cheeks
	return _carve(gap, _egg(side, Vector3(0.43, 0.0, -0.2), Vector3(0.09, 0.13, 0.17)), 0.06) # temples


static func _egg(point: Vector3, middle: Vector3, size: Vector3) -> float:
	var near := ((point - middle) / size).length()
	return near * (near - 1.0) / maxf(((point - middle) / (size * size)).length(), 0.0001)


static func _block(point: Vector3, middle: Vector3, half: Vector3, rounded: float) -> float:
	var out := (point - middle).abs() - half
	return out.max(Vector3.ZERO).length() + minf(out[out.max_axis_index()], 0.0) - rounded


static func _bar(point: Vector3, from: Vector3, to: Vector3, thick: float) -> float:
	return point.distance_to(Geometry3D.get_closest_point_to_segment(point, from, to)) - thick


## Joins two shapes with a soft edge.
static func _melt(a: float, b: float, soft: float) -> float:
	var mix := clampf(0.5 + 0.5 * (b - a) / soft, 0.0, 1.0)
	return lerpf(b, a, mix) - soft * mix * (1.0 - mix)


static func _carve(gap: float, hole: float, soft: float) -> float:
	return -_melt(-gap, hole, soft)
