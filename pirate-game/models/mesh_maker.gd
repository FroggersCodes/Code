@tool
class_name MeshMaker
extends RefCounted
## Builds models in code. Say what the next part is made of with use(), then add shapes:
##
##     var stool := MeshMaker.new()
##     stool.use(Surface.WOOD, Color("8a6238"))
##     stool.box(Vector3(0, 0.5, 0), Vector3(0.4, 0.06, 0.4))
##     stool.add_to(self, "Stool")
##
## Corners are bevelled and curves are shaded smoothly. The grain of the wood follows the
## longest side of each part.

@warning_ignore_start("integer_division")

const SOLID := preload("res://models/solid.tres")
const LEAVES := preload("res://models/leaves.tres")

## Moves, turns and scales everything you add after changing it.
var place := Transform3D.IDENTITY
## How far parts swing in the wind, in metres.
var sway := 0.0
## How brightly parts light up, from 0 to 1. They shine more in the dark.
var glow := 0.0
## Turn this down for parts tucked into corners, where less light gets in.
var light := 1.0
## For shade that changes across a part: a function that takes a point and returns how much
## light it gets. Leave it empty to light the whole part the same.
var shade_by := Callable()
## For colour that changes across a part: a function that takes a point and returns a colour to
## multiply the paint by.
var paint_by := Callable()
## For models with joints: which bone moves the next parts. -1 is for models without any.
var bone := -1
## For parts that stretch over a joint: a function that takes a point and returns two bones, and
## how much the second one moves it, packed in a Vector3.
var bones_by := Callable()
## Makes the texture bigger or smaller.
var grain := 1.0
## Which way the grain runs. Leave it at zero to follow the longest side.
var along := Vector3.ZERO
## For big things like villages: sorts what you add into areas this many metres across. Get them
## with pieces() instead of part(), and the ones that are out of sight don't get drawn.
var area := 0.0
var random := RandomNumberGenerator.new()

var _surface: int = Surface.PLAIN
var _color := Color.WHITE
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _uvs := PackedVector2Array()
var _colors := PackedColorArray()
var _extras := PackedFloat32Array() # surface, sway and glow, packed into one number for every corner
var _bones := PackedInt32Array() # four of these for every corner, if the model has joints
var _weights := PackedFloat32Array()
var _areas: Dictionary[Vector2i, MeshMaker] = {}


func _init(random_seed := 1) -> void:
	random.seed = random_seed


## What the next shapes are made of. The colour is their paint, or what the material looks
## like on average.
func use(surface: int, color: Color) -> MeshMaker:
	_surface = surface
	_color = color
	return self


# --- Finishing ------------------------------------------------------------------------

func is_empty() -> bool:
	return _points.is_empty()


## Turns everything so far into a mesh. Pass a mesh to add this to it as another surface.
func build(into: ArrayMesh = null, material: Material = SOLID) -> ArrayMesh:
	var mesh := into if into else ArrayMesh.new()
	return mesh if _points.is_empty() else prepare(material).commit(mesh)


## Does the slow part of build(). Unlike the rest, this can run on another thread. Call commit()
## on the result to get the mesh, back on the main thread.
func prepare(material: Material = SOLID) -> SurfaceTool:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_CUSTOM0] = _extras
	if _bones:
		arrays[Mesh.ARRAY_BONES] = _bones
		arrays[Mesh.ARRAY_WEIGHTS] = _weights
	var tool := SurfaceTool.new() # shares corners between triangles, which draws faster
	tool.create_from_arrays(arrays)
	tool.index()
	tool.set_material(material)
	return tool


## Builds the mesh and wraps it in a node.
func part() -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = build()
	return instance


## A node for every area that has something in it.
func pieces(material: Material = SOLID) -> Array[MeshInstance3D]:
	var all: Array[MeshInstance3D] = []
	for maker: MeshMaker in _areas.values():
		var instance := MeshInstance3D.new()
		instance.mesh = maker.build(null, material)
		all.append(instance)
	return all


## Builds the mesh and adds it to a node.
func add_to(parent: Node3D, part_name: String) -> MeshInstance3D:
	var instance := part()
	instance.name = part_name
	parent.add_child(instance)
	return instance


## Adds a copy of another model, which is much quicker than drawing the same thing twice. Its
## colours get multiplied by `tint`.
func stamp(other: MeshMaker, where := Transform3D.IDENTITY, tint := Color.WHITE) -> void:
	var colors := other._colors
	if tint != Color.WHITE:
		colors = colors.duplicate()
		for i in colors.size():
			colors[i] *= tint
	_append(place * where, other._points, other._normals, other._uvs, colors, other._extras)


## A shape you can bump into that fits this model exactly. Only for things that stay put.
func solid_shape() -> ConcavePolygonShape3D:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_points)
	return shape


# --- Flat shapes ----------------------------------------------------------------------

## A triangle facing roughly towards `out`.
func triangle(a: Vector3, b: Vector3, c: Vector3, out := Vector3.UP) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal == Vector3.ZERO: # squashed flat
		return
	if normal.dot(out) < 0.0:
		normal = -normal
		var swap := b
		b = c
		c = swap
	var points := PackedVector3Array([a, b, c])
	_add(points, PackedVector3Array([normal, normal, normal]), _flat_uvs(points, normal, a, b - a))


## Four corners in order, facing roughly towards `out`.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out := Vector3.UP) -> void:
	var normal := (c - a).cross(b - d).normalized()
	if normal == Vector3.ZERO: # squashed flat
		return
	if normal.dot(out) < 0.0:
		normal = -normal
		var swap := b
		b = d
		d = swap
	var points := PackedVector3Array([a, b, c, a, c, d])
	_add(points, PackedVector3Array([normal, normal, normal, normal, normal, normal]),
			_flat_uvs(points, normal, a, b - a if (b - a).length_squared() > (d - a).length_squared() else d - a))


## A box with its edges bevelled. The bevel picks a sensible size by itself. 0 is a plain box.
func box(center: Vector3, size: Vector3, bevel := -1.0) -> void:
	if bevel < 0.0:
		bevel = clampf(minf(size.x, minf(size.y, size.z)) * 0.13, 0.003, 0.05)
	var half := size * 0.5
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tile := Surface.SIZES[_surface] * grain
	var shift := Vector2(random.randf(), randf_step())
	var long := _long_axis(size)
	for face in 6:
		var axis := face >> 1
		var side := 1.0 if face & 1 else -1.0
		var normal := Vector3.ZERO
		normal[axis] = side
		var across := (axis + 1) % 3 # the two directions within the face
		var up := (axis + 2) % 3
		if _surface in Surface.UPRIGHT:
			if across == Vector3.AXIS_Y:
				across = up
				up = Vector3.AXIS_Y
		elif up == long:
			up = across
			across = long
		var corners := PackedVector3Array()
		corners.resize(4)
		for i in 4:
			var corner := center
			corner[axis] += side * half[axis]
			corner[across] += (half[across] - bevel) * (1.0 if i == 1 or i == 2 else -1.0)
			corner[up] += (half[up] - bevel) * (1.0 if i >= 2 else -1.0)
			corners[i] = corner
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		u[across] = 1.0
		v[up] = 1.0
		var order := PackedInt32Array([0, 1, 2, 0, 2, 3])
		if (u.cross(v)).dot(normal) > 0.0:
			order = PackedInt32Array([0, 2, 1, 0, 3, 2])
		for i in order:
			points.append(corners[i])
			normals.append(normal)
			uvs.append(Vector2((corners[i][across] - center[across] + half[across]) / tile.x + shift.x,
					(half[up] + center[up] - corners[i][up]) / tile.y + shift.y))
	if bevel > 0.0:
		_bevel(center, half, bevel, tile, points, normals, uvs)
	_add(points, normals, uvs)


## The strips along a box's edges, and the little triangles at its corners.
func _bevel(center: Vector3, half: Vector3, bevel: float, tile: Vector2, points: PackedVector3Array,
		normals: PackedVector3Array, uvs: PackedVector2Array) -> void:
	for axis in 3: # edges that run along this axis
		var b := (axis + 1) % 3
		var c := (axis + 2) % 3
		var reach := half[axis] - bevel
		for i in 4:
			var side_b := 1.0 if i & 1 else -1.0
			var side_c := 1.0 if i & 2 else -1.0
			var on_b := center # a point on the face that looks along b, and one on the other face
			on_b[b] += side_b * half[b]
			on_b[c] += side_c * (half[c] - bevel)
			var on_c := center
			on_c[b] += side_b * (half[b] - bevel)
			on_c[c] += side_c * half[c]
			var normal_b := Vector3.ZERO
			normal_b[b] = side_b
			var normal_c := Vector3.ZERO
			normal_c[c] = side_c
			var step := Vector3.ZERO
			step[axis] = reach if side_b * side_c > 0.0 else -reach
			points.append_array(PackedVector3Array([on_b - step, on_b + step, on_c + step, on_b - step, on_c + step, on_c - step]))
			normals.append_array(PackedVector3Array([normal_b, normal_b, normal_c, normal_b, normal_c, normal_c]))
			var u := reach * 2.0 / tile.x
			uvs.append_array(PackedVector2Array([Vector2.ZERO, Vector2(u, 0.0), Vector2(u, 0.02), Vector2.ZERO, Vector2(u, 0.02), Vector2(0.0, 0.02)]))
	for i in 8:
		var side := Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)
		var inner := center + (half - Vector3.ONE * bevel) * side
		var x := inner + Vector3(side.x * bevel, 0.0, 0.0)
		var y := inner + Vector3(0.0, side.y * bevel, 0.0)
		var z := inner + Vector3(0.0, 0.0, side.z * bevel)
		if side.x * side.y * side.z > 0.0:
			points.append_array(PackedVector3Array([x, z, y]))
			normals.append_array(PackedVector3Array([Vector3(side.x, 0, 0), Vector3(0, 0, side.z), Vector3(0, side.y, 0)]))
		else:
			points.append_array(PackedVector3Array([x, y, z]))
			normals.append_array(PackedVector3Array([Vector3(side.x, 0, 0), Vector3(0, side.y, 0), Vector3(0, 0, side.z)]))
		uvs.append_array(PackedVector2Array([Vector2.ZERO, Vector2(0.01, 0.0), Vector2(0.0, 0.01)]))


# --- Round shapes ---------------------------------------------------------------------

## A pole, or a cone if one end's radius is 0.
func spar(from: Vector3, to: Vector3, from_radius: float, to_radius: float, sides := 0) -> void:
	tube(PackedVector3Array([from, to]), PackedFloat32Array([from_radius, to_radius]), sides)


## A pole that bends through a list of points, with a radius at each one.
func tube(path: PackedVector3Array, radii: PackedFloat32Array, sides := 0, caps := true) -> void:
	var widest := 0.0
	for radius in radii:
		widest = maxf(widest, radius)
	if sides == 0:
		sides = sides_for(widest)
	var tile := Surface.SIZES[_surface] * grain
	var turns := maxf(roundf(TAU * widest / tile.y), 1.0) # whole pictures, so there's no seam
	if _surface == Surface.ROPE:
		tile.x = TAU * widest
		turns = 1.0
	var travelled := random.randf() * tile.x
	var spin := random.randf()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var last_ring := PackedVector3Array()
	var last_normals := PackedVector3Array()
	var last_u := 0.0
	var side_way := Vector3.ZERO
	for i in path.size():
		var ahead := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		var length := ahead.length()
		ahead = ahead / maxf(length, 0.00001)
		if side_way == Vector3.ZERO:
			side_way = ahead.cross(Vector3.RIGHT if absf(ahead.x) < 0.9 else Vector3.UP).normalized()
		side_way = (side_way - ahead * side_way.dot(ahead)).normalized() # carried along, so it doesn't twist
		var up_way := ahead.cross(side_way)
		var slope := (radii[maxi(i - 1, 0)] - radii[mini(i + 1, path.size() - 1)]) / maxf(length, 0.00001)
		if i > 0:
			travelled += path[i].distance_to(path[i - 1])
		var u := travelled / tile.x
		var ring := PackedVector3Array()
		var ring_normals := PackedVector3Array()
		for side in sides + 1:
			var angle := TAU * side / sides
			var out := side_way * cos(angle) + up_way * sin(angle)
			ring.append(path[i] + out * radii[i])
			ring_normals.append((out + ahead * slope).normalized())
		if i > 0:
			for side in sides:
				var v := side * turns / sides + spin
				var next_v := (side + 1) * turns / sides + spin
				points.append_array(PackedVector3Array([last_ring[side], ring[side], ring[side + 1], last_ring[side], ring[side + 1], last_ring[side + 1]]))
				normals.append_array(PackedVector3Array([last_normals[side], ring_normals[side], ring_normals[side + 1], last_normals[side], ring_normals[side + 1], last_normals[side + 1]]))
				uvs.append_array(PackedVector2Array([Vector2(last_u, v), Vector2(u, v), Vector2(u, next_v), Vector2(last_u, v), Vector2(u, next_v), Vector2(last_u, next_v)]))
		if caps and (i == 0 or i == path.size() - 1) and radii[i] > 0.004:
			var out := -ahead if i == 0 else ahead
			for side in range(1, sides - 1):
				for corner: int in [0, side, side + 1] if i == 0 else [0, side + 1, side]:
					points.append(ring[corner])
					normals.append(out)
					var flat := ring[corner] - path[i]
					uvs.append(Vector2(flat.dot(side_way) / tile.x, flat.dot(up_way) / tile.y))
		last_ring = ring
		last_normals = ring_normals
		last_u = u
	_add(points, normals, uvs)


## Spins an outline round an upright pole, like clay on a potter's wheel. Each point in the
## outline is how far out, then how high. Repeat a point to get a sharp edge there.
func lathe(base: Vector3, outline: PackedVector2Array, sides := 0, arc := TAU) -> void:
	var widest := 0.0
	for point in outline:
		widest = maxf(widest, point.x)
	if sides == 0:
		sides = sides_for(widest)
	var tile := Surface.SIZES[_surface] * grain
	var turns := arc / TAU * maxf(roundf(TAU * widest / tile.x), 1.0)
	var along_u := _surface not in Surface.UPRIGHT # grain runs up the side, but bricks go round
	if along_u:
		turns = arc / TAU * maxf(roundf(TAU * widest / tile.y), 1.0)
	var spin := random.randf()
	var slopes := PackedVector2Array() # the way each stretch of the outline faces
	for i in outline.size() - 1:
		var step := outline[i + 1] - outline[i]
		slopes.append(Vector2(step.y, -step.x).normalized())
	var rim := PackedVector2Array()
	for side in sides + 1:
		rim.append(Vector2.from_angle(arc * side / sides))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var climbed := 0.0
	for i in outline.size() - 1:
		var low := outline[i]
		var high := outline[i + 1]
		var length := low.distance_to(high)
		if length < 0.00001:
			continue
		var face := slopes[i]
		var low_face := face if i == 0 or slopes[i - 1].dot(face) < 0.5 else (slopes[i - 1] + face).normalized()
		var high_face := face if i == slopes.size() - 1 or slopes[i + 1].dot(face) < 0.5 else (slopes[i + 1] + face).normalized()
		var from := climbed / (tile.x if along_u else tile.y)
		climbed += length
		var to := climbed / (tile.x if along_u else tile.y)
		for side in sides:
			var a := rim[side]
			var b := rim[side + 1]
			var v := side * turns / sides + spin
			var next_v := (side + 1) * turns / sides + spin
			var low_a := base + Vector3(a.x * low.x, low.y, a.y * low.x)
			var low_b := base + Vector3(b.x * low.x, low.y, b.y * low.x)
			var high_a := base + Vector3(a.x * high.x, high.y, a.y * high.x)
			var high_b := base + Vector3(b.x * high.x, high.y, b.y * high.x)
			var normal_low_a := Vector3(a.x * low_face.x, low_face.y, a.y * low_face.x)
			var normal_low_b := Vector3(b.x * low_face.x, low_face.y, b.y * low_face.x)
			var normal_high_a := Vector3(a.x * high_face.x, high_face.y, a.y * high_face.x)
			var normal_high_b := Vector3(b.x * high_face.x, high_face.y, b.y * high_face.x)
			var uv_low_a := Vector2(from, v) if along_u else Vector2(-v, -from)
			var uv_low_b := Vector2(from, next_v) if along_u else Vector2(-next_v, -from)
			var uv_high_a := Vector2(to, v) if along_u else Vector2(-v, -to)
			var uv_high_b := Vector2(to, next_v) if along_u else Vector2(-next_v, -to)
			if low.x > 0.0001:
				points.append_array(PackedVector3Array([low_a, low_b, high_b]))
				normals.append_array(PackedVector3Array([normal_low_a, normal_low_b, normal_high_b]))
				uvs.append_array(PackedVector2Array([uv_low_a, uv_low_b, uv_high_b]))
			if high.x > 0.0001:
				points.append_array(PackedVector3Array([low_a, high_b, high_a]))
				normals.append_array(PackedVector3Array([normal_low_a, normal_high_b, normal_high_a]))
				uvs.append_array(PackedVector2Array([uv_low_a, uv_high_b, uv_high_a]))
	_add(points, normals, uvs)


## A ball or an egg. `rough` makes it lumpy: 0.1 is a potato, 0.3 is a boulder.
func ball(center: Vector3, size: Vector3, sides := 0, rough := 0.0) -> void:
	if sides == 0:
		sides = clampi(sides_for(maxf(size.x, maxf(size.y, size.z)) * 0.5) + 2, 8, 24)
	var rings := maxi(sides / 2, 4)
	var lumps := FastNoiseLite.new()
	lumps.seed = random.randi()
	lumps.frequency = 0.9
	var rows: Array[PackedVector3Array] = []
	for ring in rings + 1:
		var row := PackedVector3Array()
		var down := PI * ring / rings
		for side in sides + 1:
			var around := -TAU * (side % sides) / sides
			var out := Vector3(sin(down) * cos(around), cos(down), sin(down) * sin(around))
			var reach := 0.5
			if rough > 0.0:
				reach += rough * (lumps.get_noise_3dv(out) * 0.9 + lumps.get_noise_3dv(out * 2.7) * 0.4)
			row.append(center + out * size * reach)
		rows.append(row)
	var normals: Array[PackedVector3Array] = []
	if rough > 0.0:
		normals = _smooth_normals(rows, true)
	else:
		for ring in rings + 1:
			var row := PackedVector3Array()
			for point in rows[ring]:
				row.append(((point - center) / (size * size)).normalized())
			normals.append(row)
	_weave(rows, normals, Vector2(TAU * maxf(size.x, size.z) * 0.5, PI * size.y * 0.5))


# --- Curved sheets --------------------------------------------------------------------

## A smooth surface through rows of points, such as a hull or a roof. Every row needs the same
## number of points. Set `metres` to how big it is if you want to control the texture. It can
## only be seen from one side: the side you're on when rows go down and points go right.
func sheet(rows: Array[PackedVector3Array], metres := Vector2.ZERO) -> void:
	if metres == Vector2.ZERO:
		metres = _measure(rows)
	_weave(rows, _smooth_normals(rows, false), metres)


## A level floor between two edges, such as a deck. Both edges start at the front, which is -Z,
## and boards run from front to back however the edges bend.
func deck(left: PackedVector3Array, right: PackedVector3Array) -> void:
	var tile := Surface.SIZES[_surface] * grain
	var points := PackedVector3Array()
	for i in left.size() - 1:
		points.append_array(PackedVector3Array([left[i], right[i], right[i + 1], left[i], right[i + 1], left[i + 1]]))
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var uvs := PackedVector2Array()
	for point in points:
		uvs.append(Vector2(point.z / tile.x, point.x / tile.y))
	_add(points, normals, uvs)


## The same as sheet(), but wrapped all the way round, with the first point of each row repeated
## at the end. Rows go from the top down.
func shell(rows: Array[PackedVector3Array], metres := Vector2.ZERO) -> void:
	if metres == Vector2.ZERO:
		metres = _measure(rows)
	_weave(rows, _smooth_normals(rows, true), metres)


## The same, but everything from row `cut` down goes to another maker. The two parts still look like one.
func shell_in_two(rows: Array[PackedVector3Array], cut: int, lower: MeshMaker) -> void:
	var metres := _measure(rows)
	var normals := _smooth_normals(rows, true)
	var share := float(cut) / (rows.size() - 1)
	_weave(rows.slice(0, cut + 1), normals.slice(0, cut + 1), Vector2(metres.x, metres.y * share))
	lower._weave(rows.slice(cut), normals.slice(cut), Vector2(metres.x, metres.y * (1.0 - share)))


## The same as sheet(), but `thick` metres deep and closed all the way round.
func slab(rows: Array[PackedVector3Array], thick: float, metres := Vector2.ZERO) -> void:
	if metres == Vector2.ZERO:
		metres = _measure(rows)
	var normals := _smooth_normals(rows, false)
	_weave(rows, normals, metres)
	var under: Array[PackedVector3Array] = []
	var under_normals: Array[PackedVector3Array] = []
	for i in rows.size():
		var row := PackedVector3Array()
		var row_normals := PackedVector3Array()
		for j in range(rows[i].size() - 1, -1, -1):
			row.append(rows[i][j] - normals[i][j] * thick)
			row_normals.append(-normals[i][j])
		under.append(row)
		under_normals.append(row_normals)
	_weave(under, under_normals, metres)
	# The rim.
	var last := rows[0].size() - 1
	for i in rows.size() - 1:
		quad(rows[i][0], rows[i + 1][0], under[i + 1][last], under[i][last], rows[i][0] - rows[i][1])
		quad(rows[i][last], rows[i + 1][last], under[i + 1][0], under[i][0], rows[i][last] - rows[i][last - 1])
	for end: int in [0, rows.size() - 1]:
		var out := rows[end][0] - rows[1 if end == 0 else end - 1][0]
		for j in last:
			quad(rows[end][j], rows[end][j + 1], under[end][last - j - 1], under[end][last - j], out)


## How many sides look round enough for a radius.
static func sides_for(radius: float) -> int:
	if radius < 0.02:
		return 5
	if radius < 0.06:
		return 7
	if radius < 0.16:
		return 10
	if radius < 0.5:
		return 14
	return 20 if radius < 1.6 else 28


# --- Leaves ---------------------------------------------------------------------------

## A pointed leaf, folded along the middle. Build models made of leaves with the LEAVES
## material. `face` is the way the top of the leaf looks, and `lit` is the way it's shaded,
## which is usually outwards from the middle of the plant so that crowns look round.
func leaf(from: Vector3, reach: Vector3, face: Vector3, width: float, lit := Vector3.ZERO, fold := 0.25) -> void:
	var side := reach.cross(face).normalized() * width * 0.5
	var lift := side.cross(reach).normalized() * width * fold
	var belly := from + reach * 0.42
	var tip := from + reach
	var shine := lit.normalized() if lit != Vector3.ZERO else face.normalized()
	_add(PackedVector3Array([from, belly + side + lift, tip, from, tip, belly - side + lift]),
			PackedVector3Array([shine, shine, shine, shine, shine, shine]),
			PackedVector2Array([Vector2(0, 0), Vector2(0.42, 1), Vector2(1, 0), Vector2(0, 0), Vector2(1, 0), Vector2(0.42, -1)]))


# --- Sculpted things ------------------------------------------------------------------

## A net of points with its own normals and colours. `corners` is which three points make up
## each triangle.
func net(points: PackedVector3Array, normals: PackedVector3Array, corners: PackedInt32Array, colors: PackedColorArray) -> void:
	var tile := Surface.SIZES[_surface] * grain
	var all_points := PackedVector3Array()
	var all_normals := PackedVector3Array()
	var all_colors := PackedColorArray()
	var uvs := PackedVector2Array()
	for i in corners.size():
		if i % 3 == 0: # its picture comes from whichever side it faces the most
			var out := (normals[corners[i]] + normals[corners[i + 1]] + normals[corners[i + 2]]).abs()
			var axis := out.max_axis_index()
			for j in 3:
				var point := points[corners[i + j]]
				uvs.append(Vector2(point[(axis + 1) % 3], point[(axis + 2) % 3]) / tile)
		all_points.append(points[corners[i]])
		all_normals.append(normals[corners[i]])
		all_colors.append(colors[corners[i]])
	var extras := PackedFloat32Array()
	extras.resize(all_points.size())
	extras.fill(_surface)
	_append(place, all_points, all_normals, uvs, all_colors, extras)


## Adds a finished mesh, painted `color`. It has to be saved in this project's own format.
func graft(mesh: ArrayMesh, color := Color.WHITE) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var from_points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var from_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var from_uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var from_colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var from_extras: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var extras := PackedFloat32Array()
	for i in corners:
		points.append(from_points[i])
		normals.append(from_normals[i])
		uvs.append(from_uvs[i])
		colors.append(from_colors[i] * color)
		extras.append(from_extras[i])
	_append(place, points, normals, uvs, colors, extras)


# --- Shared parts ---------------------------------------------------------------------

func randf_step() -> float:
	return random.randi_range(0, 7) / 8.0 # keeps planks starting at the edge of a board


func _long_axis(size: Vector3) -> int:
	if along != Vector3.ZERO:
		return along.abs().max_axis_index()
	return size.max_axis_index()


func _flat_uvs(points: PackedVector3Array, normal: Vector3, corner: Vector3, longest: Vector3) -> PackedVector2Array:
	var tile := Surface.SIZES[_surface] * grain
	var u := (along if along != Vector3.ZERO else longest).slide(normal)
	var v := Vector3.ZERO
	if _surface in Surface.UPRIGHT and absf(normal.y) < 0.95:
		v = Vector3.DOWN.slide(normal).normalized()
		u = v.cross(normal)
	else:
		u = u.normalized() if u.length_squared() > 0.000001 else normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
		v = normal.cross(u)
	var shift := Vector2(random.randf(), randf_step())
	var uvs := PackedVector2Array()
	for point in points:
		uvs.append(Vector2((point - corner).dot(u) / tile.x, (point - corner).dot(v) / tile.y) + shift)
	return uvs


func _measure(rows: Array[PackedVector3Array]) -> Vector2:
	var middle := rows[rows.size() / 2]
	var down := PackedVector3Array()
	for row in rows:
		down.append(row[row.size() / 2])
	return Vector2(_lengths(middle)[-1], _lengths(down)[-1])


## How far along a line each of its points is.
func _lengths(line: PackedVector3Array) -> PackedFloat32Array:
	var lengths := PackedFloat32Array([0.0])
	for i in line.size() - 1:
		lengths.append(lengths[i] + line[i].distance_to(line[i + 1]))
	return lengths


func _smooth_normals(rows: Array[PackedVector3Array], joined: bool) -> Array[PackedVector3Array]:
	var normals: Array[PackedVector3Array] = []
	var last := rows[0].size() - 1
	for i in rows.size():
		var above := rows[maxi(i - 1, 0)]
		var below := rows[mini(i + 1, rows.size() - 1)]
		var here := rows[i]
		var row := PackedVector3Array()
		for j in last + 1:
			var left := here[j - 1] if j > 0 else here[last - 1] if joined else here[0]
			var right := here[j + 1] if j < last else here[1] if joined else here[last]
			var normal := (below[j] - above[j]).cross(right - left)
			if normal.length_squared() < 0.0000000001: # a row that comes to a point
				var middle := (above[0] + above[last / 2] - below[0] - below[last / 2])
				normal = middle
			row.append(normal.normalized())
		normals.append(row)
	return normals


## Fills in the triangles between rows of points.
func _weave(rows: Array[PackedVector3Array], row_normals: Array[PackedVector3Array], metres: Vector2) -> void:
	var tile := Surface.SIZES[_surface] * grain
	var size := metres / tile
	var turned := along == Vector3.UP # the grain runs down the rows instead of along them
	if turned:
		size = Vector2(metres.x / tile.y, metres.y / tile.x)
	var shift := Vector2(random.randf(), randf_step())
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var down := rows.size() - 1
	var across := rows[0].size() - 1
	# Rows and points can be any distance apart, so the picture is spaced out to match.
	var side := PackedVector3Array()
	for row in rows:
		side.append(row[across / 2])
	var us := _lengths(rows[rows.size() / 2])
	var vs := _lengths(side)
	for i in us.size():
		us[i] = size.x * (us[i] / us[across] if us[across] > 0.0001 else float(i) / across)
	for i in vs.size():
		vs[i] = size.y * (vs[i] / vs[down] if vs[down] > 0.0001 else float(i) / down)
	for i in down:
		var top := rows[i]
		var bottom := rows[i + 1]
		var top_normals := row_normals[i]
		var bottom_normals := row_normals[i + 1]
		var v := vs[i]
		var next_v := vs[i + 1]
		for j in across:
			var u := us[j]
			var next_u := us[j + 1]
			points.append_array(PackedVector3Array([top[j], top[j + 1], bottom[j + 1], top[j], bottom[j + 1], bottom[j]]))
			normals.append_array(PackedVector3Array([top_normals[j], top_normals[j + 1], bottom_normals[j + 1], top_normals[j], bottom_normals[j + 1], bottom_normals[j]]))
			if turned:
				uvs.append_array(PackedVector2Array([Vector2(v, u), Vector2(v, next_u), Vector2(next_v, next_u), Vector2(v, u), Vector2(next_v, next_u), Vector2(next_v, u)]))
			else:
				uvs.append_array(PackedVector2Array([Vector2(u, v), Vector2(next_u, v), Vector2(next_u, next_v), Vector2(u, v), Vector2(next_u, next_v), Vector2(u, next_v)]))
	for i in uvs.size():
		uvs[i] += shift
	_add(points, normals, uvs)


## Adds finished triangles in the current material.
func _add(points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array) -> void:
	var paint := PackedColorArray()
	paint.resize(points.size())
	paint.fill(Color(_color, light))
	if shade_by.is_valid():
		for i in points.size():
			paint[i].a = light * shade_by.call(points[i])
	if paint_by.is_valid():
		for i in points.size():
			paint[i] *= paint_by.call(points[i])
	var extras := PackedFloat32Array()
	extras.resize(points.size())
	extras.fill(_surface | int(clampf(sway, 0.0, 1.0) * 255.0) << 5 | int(clampf(glow, 0.0, 1.0) * 255.0) << 13)
	_append(place, points, normals, uvs, paint, extras)


func _append(where: Transform3D, points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array,
		colors: PackedColorArray, extras: PackedFloat32Array) -> void:
	if points.is_empty():
		return
	if area > 0.0:
		var spot := where * points[0]
		var key := Vector2i(floori(spot.x / area), floori(spot.z / area))
		if key not in _areas:
			_areas[key] = MeshMaker.new()
		_areas[key]._append(where, points, normals, uvs, colors, extras)
		return
	if where != Transform3D.IDENTITY:
		points = where * points
		normals = Transform3D(where.basis.inverse().transposed(), Vector3.ZERO) * normals
		if where.basis.determinant() < 0.0: # a mirror image needs its triangles the other way round
			points.reverse()
			normals.reverse()
			uvs = uvs.duplicate()
			uvs.reverse()
			colors = colors.duplicate()
			colors.reverse()
			extras = extras.duplicate()
			extras.reverse()
	_points.append_array(points)
	_normals.append_array(normals)
	_uvs.append_array(uvs)
	_colors.append_array(colors)
	_extras.append_array(extras)
	if bones_by.is_valid():
		for point in points:
			var pull: Vector3 = bones_by.call(point)
			_bones.append_array(PackedInt32Array([int(pull.x), int(pull.y), 0, 0]))
			_weights.append_array(PackedFloat32Array([1.0 - pull.z, pull.z, 0.0, 0.0]))
	elif bone >= 0:
		var bones := PackedInt32Array()
		bones.resize(points.size() * 4)
		bones.fill(bone)
		_bones.append_array(bones)
		var weights := PackedFloat32Array()
		weights.resize(points.size() * 4)
		weights.fill(0.25)
		_weights.append_array(weights)
