@tool
class_name Reef
extends Sight
## Coral growing in shallow water all the way round an island, and in its lagoon if it has one. Here and there it grows
## on a rock that sticks out.

const KINDS := 6
const AREA := 46.0 # coral this close together is drawn in one go
const SEEN_FROM := 105.0 # from further away all you see is the sky in the water
const ROCK := Color("8d8272")

@export var clumps := 320
@export var rocks := 16
## How deep the water is where it grows.
@export var shallowest := 0.45
@export var deepest := 3.0
## Nothing grows this close to the middle of the sight.
@export var bare := 26.0


func _build() -> void:
	var random := _model.random
	_model.area = 40.0
	var meshes: Array[ArrayMesh] = []
	for i in KINDS:
		var clump := MeshMaker.new(40 + i)
		Coral.clump(clump, Transform3D.IDENTITY, [1.15, 0.9, 1.0, 0.8, 1.05, 0.95][i], [0.8, 1.3, 1.0, 1.4, 0.8, 1.1][i], [3, 4, 3, 5, 3, 4][i], 0.3)
		meshes.append(clump.build())
	var places: Dictionary[Vector3i, Array] = {}
	var reach := island.radius * 1.3
	var placed := 0
	for attempt in clumps * 30:
		if placed >= clumps:
			break
		var spot := Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf()) * reach
		var depth := -(_ground(spot.x, spot.y) + position.y)
		if spot.length() < bare or depth < shallowest or depth > deepest or not _is_clear(spot):
			continue
		if depth > 1.15 and random.randf() < 0.8: # it likes the sun
			continue
		var there := transform * Vector3(spot.x, 0.0, spot.y)
		var size := random.randf_range(0.75, 1.5)
		var foot := Vector3(spot.x, _ground(spot.x, spot.y) - 0.05, spot.y)
		if placed % roundi(float(clumps) / maxi(rocks, 1)) == 0: # one of these sticks out, with coral all over it
			_add_rock(foot, depth)
		else:
			var key := Vector3i(roundi(spot.x / AREA), roundi(spot.y / AREA), random.randi() % KINDS)
			island.add_rock(there.x, there.z, size * 1.9)
			places.get_or_add(key, []).append(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size), foot))
		placed += 1
	for key in places:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = meshes[key.z]
		many.instance_count = places[key].size()
		for i in many.instance_count:
			many.set_instance_transform(i, places[key][i])
		var part := MultiMeshInstance3D.new()
		part.multimesh = many
		part.visibility_range_end = SEEN_FROM
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(part, "Coral")


func _is_clear(spot: Vector2) -> bool:
	var there := transform * Vector3(spot.x, 0.0, spot.y)
	return island.is_clear(there.x, there.z, 1.0)


func _add_rock(foot: Vector3, depth: float) -> void:
	var random := _model.random
	var wide := random.randf_range(1.8, 3.4)
	var high := depth + random.randf_range(0.3, 0.9)
	_model.use(Surface.ROCK, ROCK.darkened(random.randf() * 0.15)).ball(foot + Vector3.UP * high * 0.28, Vector3(wide * 1.25, high * 1.45, wide), 14, 0.26)
	_solid_pole(foot, high * 0.9, wide * 0.42)
	for i in 7:
		var angle := TAU * (i + random.randf() * 0.6) / 7.0
		var out := Vector3(cos(angle), random.randf_range(0.1, 0.7), sin(angle) * 0.85).normalized()
		var at := foot + Vector3.UP * high * 0.28 + out * Vector3(wide * 0.6, high * 0.68, wide * 0.48)
		if at.y + position.y > -0.25:
			Coral.grow(_model, Coral.Kind.BARNACLES, Coral.on(at, out, angle), random.randf_range(0.4, 0.7), Color.WHITE)
		else:
			Coral.grow(_model, Coral.CLUMP[random.randi() % Coral.CLUMP.size()], Coral.on(at, out, angle), random.randf_range(0.5, 0.85), Coral.COLORS[random.randi() % Coral.COLORS.size()])
