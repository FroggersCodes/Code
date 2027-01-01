@tool
class_name Lava
## Makes the lava in lakes, rivers and falls. How it looks is up to lava.gdshader.

const SHADER := preload("res://models/lava.gdshader")
const STEPS := 6 # squares across a river

static var _paints: Dictionary[Vector2, ShaderMaterial] = {}
static var _brine_paint: ShaderMaterial


## Lava that runs downstream this many metres a second.
static func paint(speed := 0.0, heat := 1.0) -> ShaderMaterial:
	var key := Vector2(speed, heat)
	if key not in _paints:
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("cloud_map", preload("res://textures/clouds.webp"))
		material.set_shader_parameter("ripple_map", preload("res://textures/ripples.webp"))
		material.set_shader_parameter("speed", speed)
		material.set_shader_parameter("heat", heat)
		_paints[key] = material
	return _paints[key]


## A round lake with its middle at the node. The crust is thicker within `bank` metres of the edge.
static func lake(radius: float, bank := 3.0) -> MeshInstance3D:
	var rows: Array[PackedVector3Array] = []
	var crust: Array[PackedFloat32Array] = []
	var sides := MeshMaker.sides_for(radius) + 8
	for away: float in [0.0, radius * 0.5, maxf(radius - bank, radius * 0.6), radius]:
		var row := PackedVector3Array()
		var hard := PackedFloat32Array()
		for i in sides + 1:
			row.append(Vector3(cos(TAU * i / sides), 0.0, sin(TAU * i / sides)) * away)
			hard.append(1.0 if away == radius else 0.0)
		rows.append(row)
		crust.append(hard)
	return _weave(rows, crust, [], paint())


## A flat sheet made of rows of points. `crust` says how much it has set at each one, from 0 to 1. Under the sea it's
## a lake of brine instead.
static func sheet(rows: Array[PackedVector3Array], crust: Array[PackedFloat32Array], is_brine := false) -> MeshInstance3D:
	return _weave(rows, crust, [], _brine() if is_brine else paint())


static func _brine() -> ShaderMaterial:
	if not _brine_paint:
		_brine_paint = ShaderMaterial.new()
		_brine_paint.shader = preload("res://models/brine.gdshader")
		_brine_paint.set_shader_parameter("cloud_map", preload("res://textures/clouds.webp"))
		_brine_paint.set_shader_parameter("ripple_map", preload("res://textures/ripples.webp"))
	return _brine_paint


## A river along a line of points. `line` is the middle of its surface.
static func river(line: PackedVector3Array, width: float, speed := 1.1) -> MeshInstance3D:
	var rows: Array[PackedVector3Array] = []
	var crust: Array[PackedFloat32Array] = []
	var travelled := PackedFloat32Array([0.0])
	for i in line.size():
		var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]) * Vector3(1.0, 0.0, 1.0)
		var side := way.normalized().cross(Vector3.UP)
		var row := PackedVector3Array()
		var hard := PackedFloat32Array()
		for j in STEPS + 1:
			var out := j * 2.0 / STEPS - 1.0
			row.append(line[i] + side * out * width * 0.5)
			hard.append(pow(absf(out), 2.0))
		rows.append(row)
		crust.append(hard)
		if i > 0:
			travelled.append(travelled[i - 1] + line[i].distance_to(line[i - 1]))
	return _weave(rows, crust, travelled, paint(speed))


## Fills in the squares between rows of points. A lake has no `travelled`, because it isn't going
## anywhere, so its picture is laid flat over it instead.
static func _weave(rows: Array[PackedVector3Array], crust: Array[PackedFloat32Array], travelled: PackedFloat32Array, material: Material) -> MeshInstance3D:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	var across := rows[0].size()
	for i in rows.size():
		var out := 0.0
		for j in across:
			var point := rows[i][j]
			if j > 0:
				out += point.distance_to(rows[i][j - 1])
			points.append(point)
			uvs.append(Vector2(out, travelled[i]) if travelled else Vector2(point.x, point.z))
			colors.append(Color(crust[i][j], 0.0, 0.0))
			if i > 0 and j > 0:
				var here := i * across + j
				corners.append_array(PackedInt32Array([here - across - 1, here - across, here, here - across - 1, here, here - 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = corners
	var part := MeshInstance3D.new()
	part.mesh = ArrayMesh.new()
	part.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## Glowing bits that get thrown up, over an area `reach` metres wide each way.
static func embers(reach: Vector2, count: int, high := 1.0, color := Color("ffa040")) -> CPUParticles3D:
	var dot := MeshMaker.new()
	dot.glow = 1.0
	dot.use(Surface.PLAIN, color).ball(Vector3.ZERO, Vector3.ONE * 0.09, 5)
	var bits := CPUParticles3D.new()
	bits.mesh = dot.build()
	bits.amount = count
	bits.lifetime = 4.2
	bits.lifetime_randomness = 0.5
	bits.preprocess = 4.0
	bits.direction = Vector3.UP
	bits.spread = 16.0
	bits.gravity = Vector3(0.4, -1.4, 0.2) * high
	bits.initial_velocity_min = 3.0 * high
	bits.initial_velocity_max = 8.5 * high
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bits.emission_box_extents = Vector3(reach.x, 0.1, reach.y)
	bits.scale_amount_min = 0.4
	bits.scale_amount_curve = Curve.new()
	bits.scale_amount_curve.add_point(Vector2(0.0, 1.0))
	bits.scale_amount_curve.add_point(Vector2(1.0, 0.0))
	bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return bits
