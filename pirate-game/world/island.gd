@tool
class_name Island
extends Node3D
## An island made from a grid of heights. Change its numbers in the Inspector and click
## Rebuild to see the result. To add an island, duplicate one in world.tscn and move it.

const CELL := 3.0 # metres between grid points
const DEEP := -12.0 # height of the seabed away from islands
const BEACH_SLOPE := 0.13
const PLANT_AREA := 44.0 # trees this close together are drawn in one go
const DETAILED_SHADOWS := 70.0
const GROUND := preload("res://world/ground.tres")

@export_tool_button("Rebuild", "Reload") var rebuild_button := rebuild
@export var display_name := "Island"
@export_range(20.0, 140.0) var radius := 70.0
@export var hill_height := 16.0
## How much the coast wanders in and out.
@export_range(0.0, 0.5) var wiggle := 0.25
@export var shape_seed := 1

@export_group("Special shapes")
## Cuts a round bay out of the coast on the +Z side, as a share of the radius.
@export_range(0.0, 0.8) var bay := 0.0
## Where the middle of the bay is, as a share of the radius. 1 is right on the coast.
@export_range(0.5, 1.2) var bay_middle := 0.75
## How far inland the hills start, in metres.
@export var hills_start := 9.0
## 0 gives you several rolling hills, and 1 gives you a single round one.
@export_range(0.0, 1.0) var dome := 0.0
## Turns the hills into a volcano.
@export var crater := false
## For islands with a village. Keeps the +Z coast plain, with deep water close by for ships.
@export var harbor := false

@export_group("Looks")
@export var sand := Color("cdb58a")
@export var grass := Color("5d7a38")
@export var rock := Color("837d70")
## Paths are cobbled instead of dirt.
@export var paved := false
@export var palms := 40
@export var trees := 0
@export var dead_trees := 0
@export var bushes := 50
@export var ferns := 40
@export var boulders := 8

var _heights := PackedFloat32Array()
var _side := 0 # grid points along each side
var _half := 0.0 # metres from the middle to the edge of the grid
var _coast_noise := FastNoiseLite.new()
var _hill_noise := FastNoiseLite.new()
var _clear: Array[Vector3] = [] # x, z, radius of places where nothing should grow
var _body: StaticBody3D
var _trunks := PackedVector2Array() # where trees and boulders are
var _trees: Array[Vector2] = [] # the ones you can chop
var _leaves := PackedVector2Array() # where bushes and ferns are
var _shade := PackedVector3Array() # x, z and size of the shade under them
var _ways: Array[PackedFloat32Array] = [] # paths: x and z at each end, and how wide
var _planted: Dictionary[Plants.Kind, Array] = {} # plants that somebody asked for: x, z and size

## The height of the ground in red and how grassy it is in green, for growing grass on.
var turf: ImageTexture


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for child in get_children():
		if child.has_meta("made_by_island"):
			child.free()
	_heights.clear()
	_make_heights()
	_clear.clear()
	_trunks.clear()
	_trees.clear()
	_leaves.clear()
	_shade.clear()
	_ways.clear()
	_planted.clear()
	_body = StaticBody3D.new()
	add_part(_body, "Body")
	for child in get_children():
		if child.has_method("build_on"): # villages, wrecks, ruins and so on
			child.build_on(self)
	_plant()
	_make_ground()


# --- Asking about the ground ----------------------------------------------------------

## The height of the ground or seabed under a point in the world.
func height_at(point: Vector3) -> float:
	var spot := to_local(point)
	return ground(spot.x, spot.z)


## The same, but for a spot measured from the middle of the island.
func ground(x: float, z: float) -> float:
	var gx := (x + _half) / CELL
	var gz := (z + _half) / CELL
	if gx < 0.0 or gz < 0.0 or gx >= _side - 1 or gz >= _side - 1:
		return DEEP
	var ix := int(gx)
	var iz := int(gz)
	gx -= ix
	gz -= iz
	var i := iz * _side + ix
	var a := _heights[i]
	var b := _heights[i + 1]
	var c := _heights[i + _side]
	var d := _heights[i + _side + 1]
	# Match the two triangles that _make_ground() draws in this square.
	if (ix + iz) % 2 == 0:
		return a + (b - a) * gx + (d - b) * gz if gx > gz else a + (d - c) * gx + (c - a) * gz
	return a + (b - a) * gx + (c - a) * gz if gx + gz < 1.0 else d + (c - d) * (1.0 - gx) + (b - d) * (1.0 - gz)


## The same spot with its height filled in.
func on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, ground(x, z), z)


## How steep the ground is: 0 is level, 1 is 45 degrees.
func steepness(x: float, z: float) -> float:
	return Vector2(ground(x + 1.0, z) - ground(x - 1.0, z), ground(x, z + 1.0) - ground(x, z - 1.0)).length() * 0.5


## How far it is from the middle to the water in a direction.
func shore(direction: Vector2) -> float:
	direction = direction.normalized()
	var away := _reach()
	while away > 0.0 and ground(direction.x * away, direction.y * away) < 0.0:
		away -= 1.0
	return away


## How many metres a map of the island should cover.
func chart_width() -> float:
	return _reach() * 2.0 + 24.0


## Stops anything growing here. Villages and other features call this.
func keep_clear(x: float, z: float, size: float) -> void:
	_clear.append(Vector3(x, z, size))


func is_clear(x: float, z: float, size: float) -> bool:
	for spot in _clear:
		if Vector2(x - spot.x, z - spot.y).length() < spot.z + size:
			return false
	return true


## A random dry spot that isn't too steep or already taken, or the middle if there isn't one.
func random_spot(random: RandomNumberGenerator, lowest: float, highest: float, room := 1.0, away_from_plants := 0.0, steepest := 0.55) -> Vector3:
	for attempt in 200:
		var spot := Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf()) * radius * 1.2
		if is_free(spot.x, spot.y, lowest, highest, room, away_from_plants, steepest):
			return on_ground(spot.x, spot.y)
	return on_ground(0.0, 0.0)


## True if the ground here is between two heights and not too steep, and nothing's in the way.
func is_free(x: float, z: float, lowest: float, highest: float, room := 1.0, away_from_plants := 0.0, steepest := 0.55) -> bool:
	var height := ground(x, z)
	if height < lowest or height > highest or steepness(x, z) > steepest or not is_clear(x, z, room):
		return false
	var spot := Vector2(x, z)
	return away_from_plants == 0.0 or not (_is_near(_trunks, spot, away_from_plants) or _is_near(_leaves, spot, away_from_plants))


## Where to put something so that it lies flat on the ground, measured from the middle of the
## island.
func lying_at(x: float, z: float, turned := 0.0) -> Transform3D:
	var up := Vector3(ground(x - 1.0, z) - ground(x + 1.0, z), 2.0, ground(x, z - 1.0) - ground(x, z + 1.0)).normalized()
	return Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turned), on_ground(x, z))


## The tree you'd hit here, or -1. The point is in the world.
func tree_at(point: Vector3) -> int:
	var spot := to_local(point)
	for i in _trees.size():
		if _trees[i].distance_to(Vector2(spot.x, spot.z)) < 0.75:
			return i
	return -1


## False on steep ground and where there's a tree or a boulder.
func is_walkable(x: float, z: float) -> bool:
	return steepness(x, z) < 0.6 and not _is_near(_trunks, Vector2(x, z), 0.8)


## Puts a plant exactly here. The rest are scattered around by themselves.
func add_plant(kind: Plants.Kind, x: float, z: float, size := 1.0) -> void:
	_planted.get_or_add(kind, []).append(Vector3(x, z, size))


## Wears a path into the ground between two places.
func add_path(from: Vector2, to: Vector2, width := 3.2) -> void:
	_ways.append(PackedFloat32Array([from.x, from.y, to.x, to.y, width]))


## Darkens the ground here, where a tree or a building keeps the light out.
func add_shade(x: float, z: float, size: float) -> void:
	_shade.append(Vector3(x, z, size))


func _is_near(plants: PackedVector2Array, spot: Vector2, room: float) -> bool:
	for plant in plants:
		if plant.distance_to(spot) < room:
			return true
	return false


## Adds something solid. The shape is measured from the middle of the island.
func add_solid(shape: Shape3D, where: Transform3D) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = where
	_body.add_child(collider)


## Adds a node that goes away again when the island is rebuilt.
func add_part(node: Node3D, node_name: String) -> void:
	node.name = node_name
	node.set_meta("made_by_island", true)
	add_child(node, true)


# --- Making the ground ----------------------------------------------------------------

func _reach() -> float:
	return radius * (1.0 + wiggle * 1.2)


func _make_heights() -> void:
	_coast_noise.seed = shape_seed
	_coast_noise.frequency = 0.01
	_hill_noise.seed = shape_seed + 100
	_hill_noise.frequency = 0.0125
	_hill_noise.fractal_octaves = 3
	_hill_noise.fractal_gain = 0.27
	_side = ceili((_reach() + 34.0) * 2.0 / CELL) + 1
	_half = (_side - 1) * CELL * 0.5
	_heights.resize(_side * _side)
	for iz in _side:
		for ix in _side:
			_heights[iz * _side + ix] = _height(ix * CELL - _half, iz * CELL - _half)
	_smooth_hills()
	for child in get_children():
		if child.has_method("shape_land"):
			child.shape_land(self)


## Rounds off ridges that are too sharp for the size of the grid.
func _smooth_hills() -> void:
	for again in 2:
		var before := _heights.duplicate()
		for iz in range(1, _side - 1):
			for ix in range(1, _side - 1):
				var i := iz * _side + ix
				if before[i] > 2.5:
					_heights[i] = before[i] * 0.4 + (before[i - 1] + before[i + 1] + before[i - _side] + before[i + _side]) * 0.15


## Flattens the ground within `size` metres of a spot, with a slope up or down to the rest. It
## keeps the height that's there unless you give it one.
func make_level(x: float, z: float, size: float, height := NAN, slope := 0.7) -> void:
	if is_nan(height):
		height = ground(x, z)
	var reach := size * (1.0 + slope)
	var middle := Vector2(x, z)
	for iz in range(maxi(ceili((z - reach + _half) / CELL), 0), mini(floori((z + reach + _half) / CELL), _side - 1) + 1):
		for ix in range(maxi(ceili((x - reach + _half) / CELL), 0), mini(floori((x + reach + _half) / CELL), _side - 1) + 1):
			var away := middle.distance_to(Vector2(ix * CELL - _half, iz * CELL - _half))
			var i := iz * _side + ix
			_heights[i] = lerpf(height, _heights[i], smoothstep(size, reach, away))


## The same for a rectangle, given by two of its corners. `edge` is how wide the slope is.
func make_level_box(from: Vector2, to: Vector2, height: float, edge := 3.0) -> void:
	var middle := (from + to) * 0.5
	var half := (to - from).abs() * 0.5
	for iz in _side:
		for ix in _side:
			var out := (Vector2(ix * CELL - _half, iz * CELL - _half) - middle).abs() - half
			var away := Vector2(maxf(out.x, 0.0), maxf(out.y, 0.0)).length()
			if away < edge:
				var i := iz * _side + ix
				_heights[i] = lerpf(height, _heights[i], smoothstep(0.0, edge, away))


func _height(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	var away := spot.length()
	var direction := spot / maxf(away, 0.01)
	# Villages need a plain coast in front of them for the pier.
	var wander := wiggle * (1.0 - smoothstep(0.4, 0.95, direction.y) if harbor else 1.0)
	var coast := radius * (1.0 + 2.0 * wander * _coast_noise.get_noise_2d(direction.x * 90.0, direction.y * 90.0))
	var inland := coast - away
	if bay > 0.0:
		inland = minf(inland, spot.distance_to(Vector2(0.0, radius * bay_middle)) - radius * bay)

	if inland < 0.0:
		# A shallow shelf, then deep water. Harbours get deep sooner so ships can tie up.
		var shelf := 4.0 if harbor else 7.0
		return maxf(maxf(inland, -shelf) * BEACH_SLOPE + minf(inland + shelf, 0.0) * 0.36, DEEP)

	var height := minf(inland, 13.0) * BEACH_SLOPE
	var hills := smoothstep(hills_start, maxf(radius * 0.75, hills_start + 30.0), inland)
	if crater:
		var cone := clampf(1.0 - away / (radius * 0.9), 0.0, 1.0)
		var rim := 0.8 # how far up the cone the crater starts
		height += hill_height * (pow(cone, 1.5) if cone < rim else pow(rim, 1.5) - (cone - rim) * 1.15)
		height += _hill_noise.get_noise_2d(x * 2.0, z * 2.0) * 3.0 * hills
	else:
		# Rolling hills. tanh() rounds off the tops and the valleys.
		height += hills * hill_height * lerpf(0.52 + 0.48 * tanh(1.9 * _hill_noise.get_noise_2d(x, z)), 0.9, dome)
		height += hills * 0.9 * _hill_noise.get_noise_2d(x * 5.0 + 300.0, z * 5.0)
	return height


func _make_ground() -> void:
	var count := _side * _side
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var looks := PackedColorArray()
	var turf_image := PackedFloat32Array()
	points.resize(count)
	normals.resize(count)
	looks.resize(count)
	turf_image.resize(count * 2)
	for iz in _side:
		for ix in _side:
			var i := iz * _side + ix
			var height := _heights[i]
			var spot := Vector3(ix * CELL - _half, height, iz * CELL - _half)
			points[i] = spot
			# Smooth normals, from how much the ground rises on each side.
			var east := _heights[i + 1] if ix < _side - 1 else height
			var west := _heights[i - 1] if ix > 0 else height
			var south := _heights[i + _side] if iz < _side - 1 else height
			var north := _heights[i - _side] if iz > 0 else height
			var normal := Vector3(west - east, CELL * 2.0, north - south).normalized()
			normals[i] = normal
			var look := _ground_look(spot)
			looks[i] = look
	_wear_paths(looks)
	for i in count:
		var look := looks[i]
		turf_image[i * 2] = _heights[i]
		turf_image[i * 2 + 1] = clampf((look.g - look.r - look.b) * 1.6 - 0.35, 0.0, 1.0) * smoothstep(0.72, 0.84, normals[i].y)
	_shade_ground(looks)

	var corners := PackedInt32Array()
	var solid := PackedVector3Array()
	for iz in _side - 1:
		for ix in _side - 1:
			var a := iz * _side + ix
			var b := a + 1
			var c := a + _side
			var d := c + 1
			if maxf(maxf(_heights[a], _heights[b]), maxf(_heights[c], _heights[d])) < -7.0:
				continue
			# Every other square is split the other way, which hides the grid.
			var square := PackedInt32Array([a, b, d, a, d, c] if (ix + iz) % 2 == 0 else [a, b, c, b, d, c])
			corners.append_array(square)
			if _heights[a] > -4.0:
				for i in square:
					solid.append(points[i])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = looks
	arrays[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var material: ShaderMaterial = GROUND.duplicate()
	material.set_shader_parameter("sand", _numbers(sand))
	material.set_shader_parameter("grass", _numbers(grass))
	material.set_shader_parameter("rock", _numbers(rock))
	material.set_shader_parameter("path", _numbers(rock.lightened(0.12) if paved else sand.lerp(Color("8a6a45"), 0.6)))
	material.set_shader_parameter("path_look", Surface.COBBLES if paved else Surface.DIRT)
	part.material_override = material
	add_part(part, "Ground")

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(solid)
	add_solid(shape, Transform3D.IDENTITY)

	var image := Image.create_from_data(_side, _side, false, Image.FORMAT_RGF, turf_image.to_byte_array())
	image.convert(Image.FORMAT_RGH)
	turf = ImageTexture.create_from_image(image)


## How wide the ground grid is, in metres.
func grid_width() -> float:
	return _side * CELL


func _numbers(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


## What the ground is like at a spot: red is path, green is grass, blue is rock.
func _ground_look(spot: Vector3) -> Color:
	var sand_line := 1.7 + 0.9 * _coast_noise.get_noise_2d(spot.x * 4.0, spot.z * 4.0)
	var look := Color(0, smoothstep(sand_line - 0.5, sand_line + 0.5, spot.y), 0)
	if crater:
		var line := hill_height * 0.32 + 5.0 * _hill_noise.get_noise_2d(spot.x * 3.0, spot.z * 3.0)
		look.b = smoothstep(line - 3.0, line + 3.0, spot.y)
	return look


## Less light gets to the ground under trees and beside buildings.
func _shade_ground(looks: PackedColorArray) -> void:
	for patch in _shade:
		var reach := patch.z * 1.3
		var from_x := clampi(ceili((patch.x - reach + _half) / CELL), 0, _side - 1)
		var to_x := clampi(floori((patch.x + reach + _half) / CELL), 0, _side - 1)
		var from_z := clampi(ceili((patch.y - reach + _half) / CELL), 0, _side - 1)
		var to_z := clampi(floori((patch.y + reach + _half) / CELL), 0, _side - 1)
		for iz in range(from_z, to_z + 1):
			for ix in range(from_x, to_x + 1):
				var away := Vector2(ix * CELL - _half - patch.x, iz * CELL - _half - patch.y).length()
				var i := iz * _side + ix
				looks[i].a = maxf(looks[i].a * lerpf(0.55, 1.0, smoothstep(patch.z * 0.3, reach, away)), 0.3)


## Where people walk, the grass is worn away.
func _wear_paths(looks: PackedColorArray) -> void:
	for way in _ways:
		var a := Vector2(way[0], way[1])
		var b := Vector2(way[2], way[3])
		var half := way[4] * 0.5
		var reach := half + 2.6
		for iz in range(maxi(ceili((minf(a.y, b.y) - reach + _half) / CELL), 0), mini(floori((maxf(a.y, b.y) + reach + _half) / CELL), _side - 1) + 1):
			for ix in range(maxi(ceili((minf(a.x, b.x) - reach + _half) / CELL), 0), mini(floori((maxf(a.x, b.x) + reach + _half) / CELL), _side - 1) + 1):
				var spot := Vector2(ix * CELL - _half, iz * CELL - _half)
				var away := spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, a, b))
				var i := iz * _side + ix
				if _heights[i] > 0.0:
					looks[i].r = maxf(looks[i].r, 1.0 - smoothstep(half - 0.6, reach, away))


# --- Trees, bushes and boulders -------------------------------------------------------

func _plant() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = shape_seed + 7
	_scatter(random, Plants.Kind.PALM, palms, 1.1, 14.0, 0.35, 1.6)
	_scatter(random, Plants.Kind.TREE, trees, 2.4, 30.0, 0.35, 2.2)
	_scatter(random, Plants.Kind.DEAD_TREE, dead_trees, 1.2, 30.0, 0.35, 1.6)
	_scatter(random, Plants.Kind.BOULDER, boulders, 0.2, 40.0, 1.0, 1.8)
	_scatter(random, Plants.Kind.BUSH, bushes, 1.9, 40.0, 0.0, 1.0)
	_scatter(random, Plants.Kind.FERN, ferns, 2.0, 40.0, 0.0, 0.8)


func _scatter(random: RandomNumberGenerator, kind: Plants.Kind, count: int, lowest: float, highest: float,
		solid_radius: float, room: float) -> void:
	var spots: Array[Array] = [[], [], []] # one list for each variant
	var wanted: Array = _planted.get(kind, [])
	for i in wanted.size() + count:
		var spot := Vector3.ZERO
		var size := random.randf_range(0.8, 1.25)
		if i < wanted.size():
			spot = on_ground(wanted[i].x, wanted[i].y)
			size = wanted[i].z
		else:
			spot = random_spot(random, lowest, highest, room)
			if spot.is_equal_approx(on_ground(0.0, 0.0)):
				continue
		var turned := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size)
		spots[i % Plants.VARIANTS].append(Transform3D(turned, spot - Vector3.UP * 0.08))
		if solid_radius > 0.0:
			var trunk := CylinderShape3D.new()
			trunk.radius = solid_radius * size
			trunk.height = 4.0 if kind != Plants.Kind.BOULDER else 1.4 * size
			add_solid(trunk, Transform3D(Basis.IDENTITY, spot + Vector3.UP * trunk.height * 0.4))
			_trunks.append(Vector2(spot.x, spot.z))
			if kind != Plants.Kind.BOULDER:
				_trees.append(Vector2(spot.x, spot.z))
		else:
			_leaves.append(Vector2(spot.x, spot.z))
		if kind != Plants.Kind.FERN and kind != Plants.Kind.DEAD_TREE:
			add_shade(spot.x, spot.z, 3.6 if kind == Plants.Kind.TREE else 2.4)
	for variant in Plants.VARIANTS:
		if not spots[variant].is_empty():
			_grow(kind, variant, spots[variant], random)


## Draws one kind of plant in many places at once. From far away that's all of them together, in
## a simpler version. Up close they're grouped by area, so the ones behind you don't get drawn.
func _grow(kind: Plants.Kind, variant: int, spots: Array, random: RandomNumberGenerator) -> void:
	var is_small := kind == Plants.Kind.BUSH or kind == Plants.Kind.FERN
	var is_tree := not is_small and kind != Plants.Kind.BOULDER
	var width := PLANT_AREA if is_tree else 70.0 if kind == Plants.Kind.BUSH else 1000.0
	var tints: Array[Color] = []
	var areas: Dictionary[Vector2i, Array] = {}
	for i in spots.size():
		tints.append(Color(Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.94, 0.78), random.randf()) * random.randf_range(0.84, 1.0), 1.0))
		var spot: Vector3 = spots[i].origin
		var key := Vector2i(roundi(spot.x / width), roundi(spot.z / width))
		if key not in areas:
			areas[key] = []
		areas[key].append(i)
	var detailed := Plants.mesh(kind, variant, false)
	var simple := Plants.mesh(kind, variant, true)
	var far := _plant_out(simple, spots, tints, range(spots.size()), 0.0, 420.0 if kind == Plants.Kind.BUSH else 200.0 if is_small else 0.0)
	far.visibility_range_begin = radius + (45.0 if is_small else 90.0)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for key in areas:
		var near: Array[MultiMeshInstance3D] = []
		if kind == Plants.Kind.FERN or kind == Plants.Kind.BOULDER:
			near.append(_plant_out(detailed, spots, tints, areas[key]))
		else: # a shadow doesn't need every leaf, unless it's right next to you
			near.append(_plant_out(detailed, spots, tints, areas[key], 0.0, DETAILED_SHADOWS))
			near.append(_plant_out(detailed, spots, tints, areas[key], DETAILED_SHADOWS))
			near[1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_tree:
			near.append(_plant_out(simple, spots, tints, areas[key], DETAILED_SHADOWS))
			near[2].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if kind == Plants.Kind.FERN:
			near[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for plants in near:
			plants.visibility_parent = plants.get_path_to(far) # only there when you're too close for the far ones


## Plants some of them, to be seen between two distances. 0 means there's no limit.
func _plant_out(mesh: Mesh, spots: Array, tints: Array[Color], which: Array, from := 0.0, to := 0.0) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = which.size()
	for i in which.size():
		many.set_instance_transform(i, spots[which[i]])
		many.set_instance_color(i, tints[which[i]])
	var plants := MultiMeshInstance3D.new()
	plants.multimesh = many
	plants.visibility_range_begin = from
	plants.visibility_range_end = to
	add_part(plants, "Plants")
	return plants
