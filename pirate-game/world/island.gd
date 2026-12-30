@tool
class_name Island
extends Node3D
## An island made from a grid of heights. Change its numbers in the Inspector and click
## Rebuild to see the result. To add an island, duplicate one in world.tscn and move it.

const CELL := 4.0 # metres between grid points
const DEEP := -12.0 # height of the seabed away from islands
const BEACH_SLOPE := 0.13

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
## Turns the hills into a volcano.
@export var crater := false
## Level ground for a village, on the +Z side.
@export var flat_radius := 0.0

@export_group("Looks")
@export var sand := Color("d6bd86")
@export var grass := Color("6d9f45")
@export var rock := Color("8d877a")
@export var palms := 40
@export var trees := 0
@export var dead_trees := 0
@export var bushes := 50
@export var boulders := 8

var _heights := PackedFloat32Array()
var _side := 0 # grid points along each side
var _half := 0.0 # metres from the middle to the edge of the grid
var _coast_noise := FastNoiseLite.new()
var _hill_noise := FastNoiseLite.new()
var _clear: Array[Vector3] = [] # x, z, radius of places where nothing should grow
var _body: StaticBody3D
var _trunks := PackedVector2Array() # where trees and boulders are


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
	_body = StaticBody3D.new()
	add_part(_body, "Body")
	_make_ground()
	for child in get_children():
		if child.has_method("build_on"): # villages, wrecks, ruins and so on
			child.build_on(self)
	_plant()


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


## A random dry, fairly level spot that isn't taken, or the middle if there isn't one.
func random_spot(random: RandomNumberGenerator, lowest: float, highest: float, room := 1.0, away_from_trees := 0.0) -> Vector3:
	for attempt in 60:
		var spot := Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf()) * radius * 1.2
		var height := ground(spot.x, spot.y)
		if height < lowest or height > highest or steepness(spot.x, spot.y) > 0.55 or not is_clear(spot.x, spot.y, room):
			continue
		if away_from_trees > 0.0 and _is_by_a_tree(spot, away_from_trees):
			continue
		return Vector3(spot.x, height, spot.y)
	return on_ground(0.0, 0.0)


## False on steep ground and where there's a tree or a boulder.
func is_walkable(x: float, z: float) -> bool:
	return steepness(x, z) < 0.6 and not _is_by_a_tree(Vector2(x, z), 0.8)


func _is_by_a_tree(spot: Vector2, room: float) -> bool:
	for trunk in _trunks:
		if trunk.distance_to(spot) < room:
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
	_hill_noise.frequency = 0.014
	_hill_noise.fractal_octaves = 3
	_side = ceili((_reach() + 34.0) * 2.0 / CELL) + 1
	_half = (_side - 1) * CELL * 0.5
	_heights.resize(_side * _side)
	for iz in _side:
		for ix in _side:
			_heights[iz * _side + ix] = _height(ix * CELL - _half, iz * CELL - _half)
	for child in get_children():
		if child is Sight and child.level > 0.0:
			_make_level(Vector2(child.position.x, child.position.z), child.level)


## Flattens the ground around a spot, with a gentle slope up or down to the rest.
func _make_level(middle: Vector2, size: float) -> void:
	var height := ground(middle.x, middle.y)
	for iz in _side:
		for ix in _side:
			var away := middle.distance_to(Vector2(ix * CELL - _half, iz * CELL - _half))
			var i := iz * _side + ix
			_heights[i] = lerpf(height, _heights[i], smoothstep(size, size * 1.7, away))


func _height(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	var away := spot.length()
	var direction := spot / maxf(away, 0.01)
	# Villages need a plain coast in front of them for the pier.
	var wander := wiggle * (1.0 - smoothstep(0.4, 0.95, direction.y) if flat_radius > 0.0 else 1.0)
	var coast := radius * (1.0 + 2.0 * wander * _coast_noise.get_noise_2d(direction.x * 90.0, direction.y * 90.0))
	var inland := coast - away
	if bay > 0.0:
		inland = minf(inland, spot.distance_to(Vector2(0.0, radius * 0.75)) - radius * bay)

	if inland < 0.0:
		# A shallow shelf, then deep water. Harbours get deep sooner so ships can tie up.
		var shelf := 4.0 if flat_radius > 0.0 else 7.0
		return maxf(maxf(inland, -shelf) * BEACH_SLOPE + minf(inland + shelf, 0.0) * 0.36, DEEP)

	var height := minf(inland, 13.0) * BEACH_SLOPE
	var hills := smoothstep(9.0, radius * 0.75, inland)
	if crater:
		var cone := clampf(1.0 - away / (radius * 0.9), 0.0, 1.0)
		var rim := 0.8 # how far up the cone the crater starts
		height += hill_height * (pow(cone, 1.5) if cone < rim else pow(rim, 1.5) - (cone - rim) * 1.15)
		height += _hill_noise.get_noise_2d(x * 2.0, z * 2.0) * 3.0 * hills
	else:
		height += hills * hill_height * clampf(0.5 + 0.9 * _hill_noise.get_noise_2d(x, z), 0.05, 1.2)
	if flat_radius > 0.0:
		var from_village := spot.distance_to(Vector2(0.0, village_z()))
		var level := (1.0 - smoothstep(flat_radius * 0.9, flat_radius * 1.5, from_village)) * smoothstep(9.0, 17.0, inland)
		height = lerpf(height, 2.1, level)
	return height


## Where the middle of the level village ground is.
func village_z() -> float:
	return radius - flat_radius - 8.0


func _make_ground() -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var solid := PackedVector3Array()
	var random := RandomNumberGenerator.new()
	random.seed = shape_seed
	for iz in _side - 1:
		for ix in _side - 1:
			var i := iz * _side + ix
			var x := ix * CELL - _half
			var z := iz * CELL - _half
			if maxf(maxf(_heights[i], _heights[i + 1]), maxf(_heights[i + _side], _heights[i + _side + 1])) < -7.0:
				continue
			var a := Vector3(x, _heights[i], z)
			var b := Vector3(x + CELL, _heights[i + 1], z)
			var c := Vector3(x, _heights[i + _side], z + CELL)
			var d := Vector3(x + CELL, _heights[i + _side + 1], z + CELL)
			# Every other square is split the other way, which hides the grid.
			for corners: Array in ([[a, b, d], [a, d, c]] if (ix + iz) % 2 == 0 else [[a, b, c], [b, d, c]]):
				var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
				var color := _ground_color((corners[0] + corners[1] + corners[2]) / 3.0, normal.y, random.randf())
				for corner: Vector3 in corners:
					points.append(corner)
					normals.append(normal)
					colors.append(color)
				if a.y > -4.0:
					solid.append_array(PackedVector3Array(corners))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = LowPoly.PAINT
	add_part(part, "Ground")

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(solid)
	add_solid(shape, Transform3D.IDENTITY)


func _ground_color(spot: Vector3, up: float, luck: float) -> Color:
	var color := grass.lerp(grass.darkened(0.3), clampf(_hill_noise.get_noise_2d(spot.x * 3.0, spot.z * 3.0) + 0.5, 0.0, 1.0))
	var sand_line := 1.75 + 0.9 * _coast_noise.get_noise_2d(spot.x * 4.0, spot.z * 4.0)
	if up < 0.76 or (crater and spot.y > hill_height * 0.3 + luck * 5.0):
		color = rock
	elif spot.y < 0.35:
		color = sand.darkened(0.2) # wet
	elif _is_path(spot):
		color = sand.lerp(Color("a5835a"), 0.45) # trodden earth
	elif spot.y < sand_line:
		color = sand
	return color.darkened(luck * 0.09)


## The village square and the path from it to the pier are worn down to sand.
func _is_path(spot: Vector3) -> bool:
	if flat_radius <= 0.0:
		return false
	return absf(spot.x) < 3.5 and spot.z > village_z() or Vector2(spot.x, spot.z - village_z()).length() < 14.0


# --- Trees, bushes and boulders -------------------------------------------------------

func _plant() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = shape_seed + 7
	_scatter(random, Plants.Kind.PALM, palms, 1.1, 14.0, 0.35, 1.6)
	_scatter(random, Plants.Kind.TREE, trees, 2.4, 30.0, 0.35, 2.2)
	_scatter(random, Plants.Kind.DEAD_TREE, dead_trees, 1.2, 30.0, 0.35, 1.6)
	_scatter(random, Plants.Kind.BOULDER, boulders, 0.2, 40.0, 1.0, 1.8)
	_scatter(random, Plants.Kind.BUSH, bushes, 1.9, 40.0, 0.0, 1.0)
	_scatter(random, Plants.Kind.GRASS, bushes * 4, 1.9, 40.0, 0.0, 0.5)


func _scatter(random: RandomNumberGenerator, kind: Plants.Kind, count: int, lowest: float, highest: float,
		solid_radius: float, room: float) -> void:
	var spots: Array[Array] = [[], [], []] # one list for each variant
	for i in count:
		var spot := random_spot(random, lowest, highest, room)
		if spot.is_equal_approx(on_ground(0.0, 0.0)):
			continue
		var size := random.randf_range(0.8, 1.25)
		var turned := Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size)
		spots[i % 3].append(Transform3D(turned, spot - Vector3.UP * 0.1))
		if solid_radius > 0.0:
			var trunk := CylinderShape3D.new()
			trunk.radius = solid_radius * size
			trunk.height = 4.0 if kind != Plants.Kind.BOULDER else 1.4 * size
			add_solid(trunk, Transform3D(Basis.IDENTITY, spot + Vector3.UP * trunk.height * 0.4))
			_trunks.append(Vector2(spot.x, spot.z))
	for variant in 3:
		if spots[variant].is_empty():
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = Plants.mesh(kind, variant)
		many.instance_count = spots[variant].size()
		for i: int in spots[variant].size():
			many.set_instance_transform(i, spots[variant][i])
		var plants := MultiMeshInstance3D.new()
		plants.multimesh = many
		plants.material_override = LowPoly.PAINT
		if kind == Plants.Kind.GRASS:
			plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			plants.visibility_range_end = 220.0
		add_part(plants, "Plants")
