class_name SeaLife
## What moves about in the rooms under the sea: schools of fish, jellyfish, bubbles, and the specks that drift past you.

enum Fish { ANTHIAS, TANG, HERRING, LANTERN }

const KINDS: Dictionary[Hollow.Look, Array] = {
	Hollow.Look.REEF: [Fish.ANTHIAS, Fish.TANG], Hollow.Look.PALACE: [Fish.HERRING, Fish.ANTHIAS], Hollow.Look.ABYSS: [Fish.LANTERN],
}
const SCHOOLS: Dictionary[RoomPlan.Kind, int] = {
	RoomPlan.Kind.MOUTH: 1, RoomPlan.Kind.HALL: 2, RoomPlan.Kind.CROSSING: 3, RoomPlan.Kind.RIDDLE: 1, RoomPlan.Kind.SHRINE: 1, RoomPlan.Kind.LAIR: 1,
	RoomPlan.Kind.ARENA: 2, RoomPlan.Kind.HOARD: 1,
}

static var _drop: ArrayMesh
static var _speck: ArrayMesh


## Everything that lives in a room. It only moves on the graphics card, so nobody has to look after it.
static func settle(room: Room) -> void:
	var plan := room.plan
	var random := RandomNumberGenerator.new()
	random.seed = hash([plan.luck, "fish"])
	var closest := INF
	for i in 16:
		closest = minf(closest, plan.wall_towards(TAU * i / 16.0))
	for i: int in SCHOOLS.get(plan.kind, 0):
		var kind: Fish = KINDS[plan.look][i % KINDS[plan.look].size()]
		var fish := school(kind, Vector2.ONE * closest * random.randf_range(0.5, 0.68), random)
		fish.position.y = random.randf_range(2.9, maxf(plan.high * 0.72, 3.2))
		room.add_child(fish)
	if plan.look == Hollow.Look.ABYSS and plan.kind in [RoomPlan.Kind.HALL, RoomPlan.Kind.MOUTH, RoomPlan.Kind.RIDDLE, RoomPlan.Kind.ARENA, RoomPlan.Kind.HOARD]:
		for i in 5:
			var way := Vector2.from_angle(random.randf() * TAU) * closest * sqrt(random.randf()) * 0.85
			var drifter := jelly(random.randf_range(0.45, 0.9), room.dungeon.flame.lerp(Color("8f8cff"), random.randf()), random.randf())
			drifter.position = Vector3(way.x, plan.floor_at(way) + random.randf_range(3.4, maxf(plan.ceiling_at(way) - 1.4, 3.6)), way.y)
			drifter.rotation = Vector3(random.randf_range(-0.3, 0.3), random.randf() * TAU, random.randf_range(-0.3, 0.3))
			room.add_child(drifter)
	else: # daylight, from wherever the roof has cracked
		for i in (2 if plan.kind in [RoomPlan.Kind.VAULT, RoomPlan.Kind.NOOK, RoomPlan.Kind.GAUNTLET] else 5):
			var spot := Vector2.from_angle(random.randf() * TAU) * closest * sqrt(random.randf()) * 0.8
			var high := plan.ceiling_at(spot) - plan.floor_at(spot) + 1.5
			var shaft := Props.beam(high, random.randf_range(0.7, 1.5), Color("8fe3da").darkened(0.2))
			shaft.position = Vector3(spot.x, plan.floor_at(spot) + high * 0.5, spot.y)
			shaft.rotation = Vector3(0.16, 0.0, 0.12)
			room.add_child(shaft)
	for i in 3:
		var spot := room.clearest_spot(Vector2.from_angle(random.randf() * TAU) * closest * 0.8, 0.3)
		var up := bubbles(7, clampf(plan.ceiling_at(spot) - plan.floor_at(spot), 3.0, 8.0))
		up.position = room.on_floor(spot, 0.1)
		room.add_child(up)


## Fish going round and round together, with the middle of their circle at the node.
static func school(kind: Fish, reach: Vector2, random: RandomNumberGenerator) -> MultiMeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://dungeon/fish.gdshader")
	paint.set_shader_parameter("reach", reach)
	paint.set_shader_parameter("pace", (0.34 if random.randf() < 0.5 else -0.34) * 5.0 / maxf(reach.x, 2.0) * random.randf_range(0.8, 1.2))
	paint.set_shader_parameter("start", random.randf() * TAU)
	paint.set_shader_parameter("glow", 1.0 if kind == Fish.LANTERN else 0.0)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.use_colors = true
	many.mesh = Kit.mesh(StringName("fish%d" % kind), _draw_fish.bind(kind))
	many.instance_count = [22, 9, 34, 14][kind]
	for i in many.instance_count:
		var size: float = [0.3, 0.46, 0.26, 0.34][kind] * random.randf_range(0.75, 1.2)
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_color(i, Color.WHITE)
		many.set_instance_custom_data(i, Color(random.randf() * many.instance_count * 0.11, random.randfn(0.0, 0.42), random.randfn(0.0, 0.3), size))
	var part := MultiMeshInstance3D.new()
	part.multimesh = many
	part.material_override = paint
	part.custom_aabb = AABB(Vector3(-reach.x * 1.5 - 1.0, -2.0, -reach.y * 1.5 - 1.0), Vector3(reach.x * 3.0 + 2.0, 4.0, reach.y * 3.0 + 2.0))
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 42.0
	return part


## About a metre long, facing +Z. Its colours go in the corners, because all of them share one surface.
static func _draw_fish(model: MeshMaker, kind: Fish) -> void:
	var body: Color = [Color("f0803c"), Color("f2cf3a"), Color("c4d3d8"), Color("26304a")][kind]
	var belly: Color = [Color("f5b48c"), Color("f6e08a"), Color("f0f4f2"), Color("3b4668")][kind]
	var fins: Color = [Color("c9508a"), Color("3f78c9"), Color("8fa3ab"), Color("1b2238")][kind]
	var tall: float = [0.15, 0.25, 0.11, 0.17][kind]
	var rows: Array[PackedVector3Array] = []
	const SIDES := 10
	model.paint_by = func(point: Vector3) -> Color:
		if kind == Fish.TANG and absf(point.z - 0.22) < 0.05:
			return Color(0.25, 0.5, 1.4)
		if kind == Fish.LANTERN and point.y < -0.02 and fposmod(point.z * 9.0, 1.0) < 0.4:
			return Color(3.0, 7.0, 4.5)
		return Color.WHITE.lerp(Color(belly.r / body.r, belly.g / body.g, belly.b / body.b), smoothstep(0.02, -tall * 0.7, point.y))
	for i in 9:
		var along := i / 8.0
		var size := sin(PI * pow(along, 0.72)) * 0.98 + 0.05
		if i == 8:
			size = 0.12
		var row := PackedVector3Array()
		for j in SIDES + 1:
			var angle := TAU * j / SIDES
			row.append(Vector3(cos(angle) * tall * 0.42 * size, sin(angle) * tall * size, 0.5 - along * 0.8))
		rows.append(row)
	model.use(Surface.PLAIN, body).shell(rows)
	model.paint_by = Callable()
	model.use(Surface.PLAIN, fins)
	for side: float in [-1.0, 1.0]: # the tail, in two halves
		model.quad(Vector3(0.0, 0.0, -0.26), Vector3(0.0, side * tall * 1.05, -0.5), Vector3(0.0, side * tall * 0.8, -0.46), Vector3(0.0, 0.0, -0.36), Vector3.RIGHT)
		model.triangle(Vector3(side * tall * 0.4, -0.02, 0.18), Vector3(side * tall * 0.95, -0.05, 0.02), Vector3(side * tall * 0.4, -0.06, 0.1), Vector3.UP)
	model.quad(Vector3(0.0, tall * 0.85, 0.2), Vector3(0.0, tall * 1.5, 0.02), Vector3(0.0, tall * 1.1, -0.2), Vector3(0.0, tall * 0.5, -0.16), Vector3.RIGHT)
	model.triangle(Vector3(0.0, -tall * 0.8, 0.02), Vector3(0.0, -tall * 1.3, -0.14), Vector3(0.0, -tall * 0.45, -0.18), Vector3.RIGHT)
	model.use(Surface.PLAIN, Color("101418"))
	for side: float in [-1.0, 1.0]:
		model.ball(Vector3(side * tall * 0.27, tall * 0.2, 0.37), Vector3.ONE * 0.05, 6)


## A jellyfish with its bell about `size` metres wide each way from its middle. Nothing in it is solid.
static func jelly(size: float, tint: Color, luck := 0.0) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://dungeon/jelly.gdshader")
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("luck", luck)
	var part := MeshInstance3D.new()
	part.mesh = _jelly_mesh()
	part.material_override = paint
	part.scale = Vector3.ONE * size
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin = 1.0
	part.visibility_range_end = 60.0
	return part


static var _bell: ArrayMesh


static func _jelly_mesh() -> ArrayMesh:
	if _bell:
		return _bell
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var corners := PackedInt32Array()
	const AROUND := 32
	const DOWN := 10
	for i in DOWN + 1: # the bell, which curls in at its rim
		var down := float(i) / DOWN
		var angle := down * 1.75
		for j in AROUND + 1:
			var turn := TAU * j / AROUND
			var scallop := 1.0 + 0.05 * cos(turn * 8.0) * pow(down, 4.0)
			points.append(Vector3(cos(turn) * sin(angle) * scallop, cos(angle) * 0.72, sin(turn) * sin(angle) * scallop))
			normals.append(Vector3(cos(turn) * sin(angle), cos(angle) * 1.2, sin(turn) * sin(angle)).normalized())
			uvs.append(Vector2(float(j) / AROUND, down))
			if i > 0 and j > 0:
				var here := i * (AROUND + 1) + j
				corners.append_array(PackedInt32Array([here - AROUND - 2, here - AROUND - 1, here, here - AROUND - 2, here, here - 1]))
	for arm in 14: # ribbons, and a few wider ones in the middle
		var is_wide := arm >= 10
		var turn := TAU * (arm / 10.0 if not is_wide else (arm - 10) / 4.0 + 0.1)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var side := Vector3(-out.z, 0.0, out.x)
		for i in 9:
			var share := i / 8.0
			var middle := out * (0.28 if is_wide else 0.88) * (1.0 - share * 0.3) + Vector3.DOWN * (0.05 + share * (1.5 if is_wide else 2.3))
			var wide := (0.13 * (1.0 - share * 0.7) * (1.0 + 0.3 * sin(share * 22.0)) if is_wide else 0.022 * (1.0 - share * 0.6))
			for half: float in [-1.0, 1.0]:
				points.append(middle + side * wide * half)
				normals.append(out)
				uvs.append(Vector2(arm / 14.0, 1.002 + share))
			if i > 0:
				var here := points.size() - 2
				corners.append_array(PackedInt32Array([here - 2, here - 1, here + 1, here - 2, here + 1, here]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = corners
	_bell = ArrayMesh.new()
	_bell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _bell


## A string of them, going up about `high` metres.
static func bubbles(count: int, high: float, wide := 0.12) -> CPUParticles3D:
	if not _drop:
		var dot := MeshMaker.new()
		dot.glow = 0.35
		dot.use(Surface.GEM, Color("c9f5ee")).ball(Vector3.ZERO, Vector3.ONE * 0.09, 7)
		_drop = dot.build()
	var up := CPUParticles3D.new()
	up.mesh = _drop
	up.amount = count
	up.lifetime = high / 1.5
	up.preprocess = up.lifetime
	up.direction = Vector3.UP
	up.spread = 6.0
	up.gravity = Vector3.ZERO
	up.initial_velocity_min = 1.2
	up.initial_velocity_max = 1.8
	up.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	up.emission_sphere_radius = wide
	up.scale_amount_min = 0.3
	up.scale_amount_max = 1.3
	up.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	up.visibility_range_end = 40.0
	return up


## Specks that hang in the water all round you. Keep it where your eyes are.
static func snow() -> CPUParticles3D:
	if not _speck:
		var dot := MeshMaker.new()
		dot.glow = 0.5
		dot.use(Surface.PLAIN, Color("b9e6df")).ball(Vector3.ZERO, Vector3.ONE * 0.022, 4)
		_speck = dot.build()
	var drift := CPUParticles3D.new()
	drift.mesh = _speck
	drift.amount = 110
	drift.lifetime = 9.0
	drift.preprocess = 9.0
	drift.gravity = Vector3.ZERO
	drift.direction = Vector3(0.6, -0.5, 0.2)
	drift.spread = 60.0
	drift.initial_velocity_min = 0.05
	drift.initial_velocity_max = 0.3
	drift.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(9.0, 4.0, 9.0)
	drift.scale_amount_min = 0.5
	drift.scale_amount_max = 1.6
	drift.scale_amount_curve = Curve.new()
	for step: Vector2 in [Vector2(0.0, 0.0), Vector2(0.15, 1.0), Vector2(0.85, 1.0), Vector2(1.0, 0.0)]:
		drift.scale_amount_curve.add_point(step)
	drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return drift


## Water turning in a doorway, `wide` metres each way from its middle.
static func whirl(wide: float) -> MeshInstance3D:
	var square := QuadMesh.new()
	square.size = Vector2.ONE * wide * 2.0
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://dungeon/whirl.gdshader")
	paint.set_shader_parameter("cloud_map", preload("res://textures/clouds.webp"))
	paint.set_shader_parameter("ripple_map", preload("res://textures/ripples.webp"))
	var part := MeshInstance3D.new()
	part.mesh = square
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part
