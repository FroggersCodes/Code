class_name Cave
## Digs rooms and tunnels out of solid rock. It measures how far inside or outside the rock a grid
## of points is, then stretches a skin over the places where that changes sides. However the rooms
## are joined, there are never any gaps in it.

const SIZE := 0.7 # metres between points
const PIECE := 13.0 # it's drawn in pieces this many metres wide, so each one only has a few lights on it

const PAINT := preload("res://dungeon/cave.tres")
const ROCKS: Dictionary[Hollow.Look, Color] = {
	Hollow.Look.MINE: Color("6a5a4e"), Hollow.Look.FOUNDRY: Color("57504c"), Hollow.Look.HEART: Color("4d4647"),
	Hollow.Look.REEF: Color("8d8474"), Hollow.Look.PALACE: Color("667370"), Hollow.Look.ABYSS: Color("3d4150"),
}

static var _paints: Dictionary[Hollow.Look, ShaderMaterial] = {}


## What comes out: a skin of triangles facing into the room.
class Walls:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	## Red is light from lava, green is cut stone, blue is fire in the rock (or what grows on it under the sea), and
	## alpha is shade.
	var colors := PackedColorArray()
	var corners := PackedInt32Array()

	var _pieces: Array[Array] = []

	## Cuts it up into pieces that can be turned into meshes. This is the slow part, so do it on
	## another thread too.
	func cut() -> void:
		var lists: Dictionary[Vector2i, PackedInt32Array] = {}
		for i in range(0, corners.size(), 3):
			var spot := points[corners[i]]
			var key := Vector2i(floori(spot.x / PIECE), floori(spot.z / PIECE))
			if key not in lists:
				lists[key] = PackedInt32Array()
			lists[key].append(corners[i])
			lists[key].append(corners[i + 1])
			lists[key].append(corners[i + 2])
		for list: PackedInt32Array in lists.values():
			var place_of := {}
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			var some_points := PackedVector3Array()
			var some_normals := PackedVector3Array()
			var some_colors := PackedColorArray()
			for i in list.size():
				var old := list[i]
				if old not in place_of:
					place_of[old] = some_points.size()
					some_points.append(points[old])
					some_normals.append(normals[old])
					some_colors.append(colors[old])
				list[i] = place_of[old]
			arrays[Mesh.ARRAY_VERTEX] = some_points
			arrays[Mesh.ARRAY_NORMAL] = some_normals
			arrays[Mesh.ARRAY_COLOR] = some_colors
			arrays[Mesh.ARRAY_INDEX] = list
			_pieces.append(arrays)

	func meshes() -> Array[ArrayMesh]:
		var all: Array[ArrayMesh] = []
		for arrays in _pieces:
			var result := ArrayMesh.new()
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			all.append(result)
		return all

	func shape() -> ConcavePolygonShape3D:
		var faces := PackedVector3Array()
		faces.resize(corners.size())
		for i in corners.size():
			faces[i] = points[corners[i]]
		var result := ConcavePolygonShape3D.new()
		result.set_faces(faces)
		return result


## Digs out one room or tunnel. This takes a while, so run it on another thread. Where it meets its
## neighbours it stops exactly where they start.
static func dig(hollow: Hollow) -> Walls:
	var low := Vector3i((hollow.box.position / SIZE).floor()) - Vector3i.ONE
	var size := Vector3i((hollow.box.end / SIZE).ceil()) + Vector3i.ONE * 2 - low
	var up := size.y
	var on_x := up # how far apart in the lists two points next to each other are
	var on_z := up * size.x
	var gaps := PackedFloat32Array() # how deep inside the rock each point is. Negative is in the open.
	gaps.resize(on_z * size.z)
	var is_mine := PackedByteArray()
	is_mine.resize(gaps.size())
	_measure(hollow, low, size, gaps, is_mine)

	var walls := Walls.new()
	var corner_of := PackedInt32Array() # which corner of the skin is in each little cube
	corner_of.resize(gaps.size())
	for iz in size.z - 1:
		for ix in size.x - 1:
			var column := iz * on_z + ix * on_x
			for iy in up - 1:
				var i := column + iy
				var a := gaps[i]
				var b := gaps[i + on_x]
				var c := gaps[i + 1]
				var d := gaps[i + on_x + 1]
				var e := gaps[i + on_z]
				var f := gaps[i + on_x + on_z]
				var g := gaps[i + on_z + 1]
				var h := gaps[i + on_x + on_z + 1]
				if a > 0.0:
					if b > 0.0 and c > 0.0 and d > 0.0 and e > 0.0 and f > 0.0 and g > 0.0 and h > 0.0:
						continue
				elif b <= 0.0 and c <= 0.0 and d <= 0.0 and e <= 0.0 and f <= 0.0 and g <= 0.0 and h <= 0.0:
					continue
				# The skin goes through this cube. Its corner goes in the middle of where it crosses the edges.
				var spot := Vector3.ZERO
				var count := 0
				if (a > 0.0) != (b > 0.0):
					spot += Vector3(a / (a - b), 0.0, 0.0)
					count += 1
				if (c > 0.0) != (d > 0.0):
					spot += Vector3(c / (c - d), 1.0, 0.0)
					count += 1
				if (e > 0.0) != (f > 0.0):
					spot += Vector3(e / (e - f), 0.0, 1.0)
					count += 1
				if (g > 0.0) != (h > 0.0):
					spot += Vector3(g / (g - h), 1.0, 1.0)
					count += 1
				if (a > 0.0) != (c > 0.0):
					spot += Vector3(0.0, a / (a - c), 0.0)
					count += 1
				if (b > 0.0) != (d > 0.0):
					spot += Vector3(1.0, b / (b - d), 0.0)
					count += 1
				if (e > 0.0) != (g > 0.0):
					spot += Vector3(0.0, e / (e - g), 1.0)
					count += 1
				if (f > 0.0) != (h > 0.0):
					spot += Vector3(1.0, f / (f - h), 1.0)
					count += 1
				if (a > 0.0) != (e > 0.0):
					spot += Vector3(0.0, 0.0, a / (a - e))
					count += 1
				if (b > 0.0) != (f > 0.0):
					spot += Vector3(1.0, 0.0, b / (b - f))
					count += 1
				if (c > 0.0) != (g > 0.0):
					spot += Vector3(0.0, 1.0, c / (c - g))
					count += 1
				if (d > 0.0) != (h > 0.0):
					spot += Vector3(1.0, 1.0, d / (d - h))
					count += 1
				corner_of[i] = walls.points.size()
				walls.points.append((Vector3(low.x + ix, low.y + iy, low.z + iz) + spot / count) * SIZE)
				walls.normals.append(-Vector3(b + d + f + h - a - c - e - g, c + d + g + h - a - b - e - f, e + f + g + h - a - b - c - d).normalized())
				if ix == 0 or iy == 0 or iz == 0:
					continue
				# Join it to the cubes before it, wherever an edge between them gets crossed.
				if (a > 0.0) != (b > 0.0) and is_mine[i if a <= 0.0 else i + on_x]:
					_fill(walls, corner_of[i - 1 - on_z], corner_of[i - on_z], corner_of[i], corner_of[i - 1], a <= 0.0)
				if (a > 0.0) != (c > 0.0) and is_mine[i if a <= 0.0 else i + 1]:
					_fill(walls, corner_of[i - on_z - on_x], corner_of[i - on_x], corner_of[i], corner_of[i - on_z], a <= 0.0)
				if (a > 0.0) != (e > 0.0) and is_mine[i if a <= 0.0 else i + on_z]:
					_fill(walls, corner_of[i - on_x - 1], corner_of[i - 1], corner_of[i], corner_of[i - on_x], a <= 0.0)
	_tidy(walls)
	_paint(hollow, walls, low, size, gaps)
	walls.cut()
	return walls


## Works out how deep inside the rock every point of the grid is.
static func _measure(hollow: Hollow, low: Vector3i, size: Vector3i, gaps: PackedFloat32Array, is_mine: PackedByteArray) -> void:
	var up := size.y
	var there: Array[Hollow] = []
	var columns := PackedVector4Array()
	var at := 0
	for iz in size.z:
		var z := (low.z + iz) * SIZE
		for ix in size.x:
			var x := (low.x + ix) * SIZE
			there.clear()
			columns.clear()
			var closest := INF
			for each: Hollow in [hollow] + hollow.neighbours:
				if each == hollow or each.covers(x, z):
					var column := each.column(x, z)
					there.append(each)
					columns.append(column)
					closest = minf(closest, column.x)
			if closest > 2.6: # nowhere near anything
				for iy in up:
					gaps[at + iy] = closest
				at += up
				continue
			for iy in up:
				var y := (low.y + iy) * SIZE
				var best := INF
				var bump := NAN # it's slow to work out, so only do it near the surface
				for k in there.size():
					var c := columns[k]
					var wall := c.x
					var top := y - c.z
					var gap := maxf(maxf(wall, top), c.y - y)
					if c.w > 0.0 and absf(gap) < c.w * 1.6 + 0.9:
						if is_nan(bump):
							bump = Crags.bump(Vector3(x, y, z))
						wall += bump * c.w * smoothstep(0.1, 2.4, y - c.y)
						top += bump * c.w
					if gap < 3.5 and gap > -3.5:
						gap = -Blob.melt(-wall, -top, there[k].soft)
						gap = -Blob.melt(-gap, y - c.y, 0.5)
					if gap < best:
						best = gap
						is_mine[at + iy] = 1 if k == 0 else 0
				gaps[at + iy] = best if best != 0.0 else 0.0001
			at += up


## Two triangles between four corners. Turned over, they face the other way.
static func _fill(walls: Walls, a: int, b: int, c: int, d: int, is_over: bool) -> void:
	if not is_over:
		var swap := b
		b = d
		d = swap
	var p := walls.points
	if p[a].distance_squared_to(p[c]) <= p[b].distance_squared_to(p[d]):
		walls.corners.append_array(PackedInt32Array([a, b, c, a, c, d]))
	else:
		walls.corners.append_array(PackedInt32Array([b, c, d, b, d, a]))


## Drops the corners that belong to somebody else.
static func _tidy(walls: Walls) -> void:
	var new_place := PackedInt32Array()
	new_place.resize(walls.points.size())
	new_place.fill(-1)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in walls.corners.size():
		var old := walls.corners[i]
		if new_place[old] < 0:
			new_place[old] = points.size()
			points.append(walls.points[old])
			normals.append(walls.normals[old])
		walls.corners[i] = new_place[old]
	walls.points = points
	walls.normals = normals


static func _paint(hollow: Hollow, walls: Walls, low: Vector3i, size: Vector3i, gaps: PackedFloat32Array) -> void:
	var on_x := size.y
	var on_z := size.y * size.x
	var built := 1.0 if hollow.is_built else 0.0
	for i in walls.points.size():
		var point := walls.points[i]
		var out := walls.normals[i]
		# Less light gets into corners. If there's rock close in front of a point, it's in one.
		var light := 1.0
		for reach: float in [1.0, 2.2]:
			var ahead := Vector3i(((point + out * reach) / SIZE).round()) - low
			var gap := -gaps[ahead.z * on_z + ahead.x * on_x + ahead.y]
			light *= clampf(0.42 + 0.58 * gap / reach, 0.35, 1.0)
		var fire := smoothstep(0.16, 0.5, Crags.bump(point * 0.55 + Vector3(40.0, 0.0, 7.0))) if hollow.look == Hollow.Look.HEART else 0.0
		if hollow.is_sea():
			fire = smoothstep(-0.25, 0.45, Crags.bump(point * 0.4 + Vector3(40.0, 0.0, 7.0)))
			if hollow.look != Hollow.Look.ABYSS: # not much grows on a roof
				fire *= lerpf(1.0, 0.12, smoothstep(0.1, -0.5, out.y))
		walls.colors.append(Color(hollow.heat(point), built, fire, clampf(light * 1.12, 0.25, 1.0)))


## What the walls of one part of the mountain look like. Give it the way a room's turned, and the rows
## of stones run along its walls.
static func paint(look: Hollow.Look, turn := 0.0) -> ShaderMaterial:
	if look not in _paints:
		var material: ShaderMaterial = PAINT.duplicate()
		material.set_shader_parameter("rock", ROCKS[look])
		match look:
			Hollow.Look.MINE:
				material.set_shader_parameter("stone", Color("6b6258"))
				material.set_shader_parameter("ground", Color("5e4c3c"))
				material.set_shader_parameter("ground_look", float(Surface.DIRT))
				material.set_shader_parameter("ground_size", Surface.SIZES[Surface.DIRT].x)
			Hollow.Look.FOUNDRY:
				material.set_shader_parameter("stone", Color("625a54"))
				material.set_shader_parameter("ground", Color("5a524c"))
				material.set_shader_parameter("ground_look", float(Surface.COBBLES))
				material.set_shader_parameter("ground_size", Surface.SIZES[Surface.COBBLES].x)
			Hollow.Look.HEART:
				material.set_shader_parameter("stone", Color("4a4444"))
				material.set_shader_parameter("ground", Color("584d49"))
				material.set_shader_parameter("ground_look", float(Surface.DIRT))
				material.set_shader_parameter("ground_size", 3.4)
				material.set_shader_parameter("veins", 1.0)
			Hollow.Look.REEF:
				material.set_shader_parameter("stone", Color("8d8474"))
				material.set_shader_parameter("ground", Color("b5a88a"))
				material.set_shader_parameter("ground_look", float(Surface.SAND))
				material.set_shader_parameter("ground_size", Surface.SIZES[Surface.SAND].x)
				material.set_shader_parameter("crust", 1.0)
				material.set_shader_parameter("caustics", 1.0)
			Hollow.Look.PALACE:
				material.set_shader_parameter("stone", Color("8fa09b"))
				material.set_shader_parameter("ground", Color("8b9690"))
				material.set_shader_parameter("ground_look", float(Surface.COBBLES))
				material.set_shader_parameter("ground_size", Surface.SIZES[Surface.COBBLES].x)
				material.set_shader_parameter("crust", 0.6)
				material.set_shader_parameter("caustics", 0.6)
			Hollow.Look.ABYSS:
				material.set_shader_parameter("stone", Color("434857"))
				material.set_shader_parameter("ground", Color("4c505c"))
				material.set_shader_parameter("ground_look", float(Surface.SAND))
				material.set_shader_parameter("ground_size", 3.4)
				material.set_shader_parameter("specks", 1.0)
		if look >= Hollow.Look.REEF:
			material.set_shader_parameter("heat_tint", Vector3(0.28, 1.9, 1.7))
		_paints[look] = material
	if turn == 0.0:
		return _paints[look]
	var turned: ShaderMaterial = _paints[look].duplicate()
	turned.set_shader_parameter("turned", Vector2(cos(turn), sin(turn)))
	return turned
