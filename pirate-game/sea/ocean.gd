@tool
class_name Ocean
extends Node3D
## An endless sea. The shader bends a flat mesh into waves on the graphics card, and
## height_at() repeats the same maths here so ships and loot can float on them.

## Each wave is: direction x, direction z, length in metres, height in metres.
const WAVES: Array[Vector4] = [
	Vector4(1.0, 0.35, 46.0, 0.55),
	Vector4(-0.55, 1.0, 31.0, 0.35),
	Vector4(0.25, -1.0, 21.0, 0.2),
	Vector4(-1.0, -0.6, 15.0, 0.1),
]
const CELL := 4.0
const NEAR_SIZE := 480.0
const FAR_SIZE := 5000.0
const MAX_ROCKS := 32
const MAX_SHIPS := 4 # how many ships get foam and a wake
const WELL_DEEP := 9.0 # metres, for a whirlpool that's wide open
const WELL_PULL := 2.3 # metres a second

## 1 is a normal sea. The weather raises this as a storm builds.
@export_range(0.0, 3.0) var wave_scale := 0.55:
	set(value):
		wave_scale = value
		_send("wave_scale", value)

var time := 0.0
var material := ShaderMaterial.new()

var _world: World
var _packed := PackedVector4Array()
var _well := Vector4.ZERO # a whirlpool: its x and z, how wide it is, and how far it has opened
var _well_part: MeshInstance3D


func _ready() -> void:
	add_to_group("ocean")
	material.shader = preload("res://sea/ocean.gdshader")
	material.set_shader_parameter("ripples", preload("res://textures/ripples.webp"))
	material.set_shader_parameter("cloud_map", preload("res://textures/clouds.webp"))
	material.render_priority = -10 # the water is see-through, so draw it before other see-through things
	for wave in WAVES:
		var direction := Vector2(wave.x, wave.y).normalized()
		var tightness := TAU / wave.z
		# Longer waves travel faster: this is the real formula for deep water.
		_packed.append(Vector4(direction.x * tightness, direction.y * tightness, wave.w, sqrt(9.8 * tightness)))
	_send("waves", _packed)
	_send("wave_scale", wave_scale)

	var near := PlaneMesh.new()
	near.size = Vector2(NEAR_SIZE, NEAR_SIZE)
	near.subdivide_width = int(NEAR_SIZE / CELL) - 1
	near.subdivide_depth = int(NEAR_SIZE / CELL) - 1
	_add_mesh(near)
	_add_mesh(_far_ring())


## Tells the sea where the islands are, for beaches and shallow water.
func surround(world: World) -> void:
	_world = world
	_send("seabed", world.seabed)
	_send("seabed_size", World.SIZE)


## Moves time forward. Called once a frame before anything floats.
func advance(delta: float) -> void:
	time += delta
	_send("wave_time", time)


## Height of the water at a point, ignoring the point's own height.
func height_at(point: Vector3) -> float:
	var height := 0.0
	for wave in _packed:
		height += wave.z * sin(wave.x * point.x + wave.y * point.z + wave.w * time)
	var calm := lerpf(0.3, 1.0, smoothstep(0.5, 8.0, -_world.height_at(point))) if _world else 1.0
	return height * wave_scale * calm - drop_at(point)


# --- A whirlpool ----------------------------------------------------------------------

## Opens one, or shuts it. `share` goes from 0 to 1.
func open_well(at: Vector3, wide: float, share: float) -> void:
	_well = Vector4(at.x, at.z, wide, share)
	_send("well", _well)
	if not _well_part:
		_well_part = _add_mesh(_well_mesh(wide))
		_well_part.top_level = true
		_well_part.extra_cull_margin = WELL_DEEP
	_well_part.visible = share > 0.0
	_well_part.global_position = Vector3(at.x, 0.0, at.z) # the shader can't deal with turned or stretched ones


## How far down it has pulled the water at a point.
func drop_at(point: Vector3) -> float:
	if _well.w <= 0.0:
		return 0.0
	var x := clampf(1.0 - Vector2(point.x - _well.x, point.z - _well.y).length() / _well.z, 0.0, 1.0)
	return WELL_DEEP * _well.w * (0.25 * x * x + 0.75 * pow(x, 5.0))


## Which way the water carries you, in metres a second.
func current_at(point: Vector3) -> Vector3:
	var to := Vector3(_well.x - point.x, 0.0, _well.y - point.z)
	if _well.w <= 0.0 or to.length() > _well.z * 1.25 or to.length() < 0.3:
		return Vector3.ZERO
	var strength := _well.w * smoothstep(_well.z * 1.25, _well.z * 0.5, to.length())
	return (to.normalized() * WELL_PULL + to.normalized().cross(Vector3.UP) * WELL_PULL * 0.8) * strength


## A disc with more and more corners towards the middle, where it gets steep.
func _well_mesh(wide: float) -> ArrayMesh:
	const RINGS := 34
	const SIDES := 56
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(Color.BLACK)
	surface.set_normal(Vector3.UP)
	for i in RINGS + 1:
		for j in SIDES:
			var out := Vector2.from_angle(TAU * j / SIDES) * pow(float(i) / RINGS, 1.5) * wide
			surface.add_vertex(Vector3(out.x, 0.0, out.y))
	for i in RINGS:
		for j in SIDES:
			var next := (j + 1) % SIDES
			for corner: int in [i * SIDES + j, (i + 1) * SIDES + j, (i + 1) * SIDES + next, i * SIDES + j, (i + 1) * SIDES + next, i * SIDES + next]:
				surface.add_index(corner)
	return surface.commit()


## Keeps the sea under whatever is looking at it.
func follow(point: Vector3) -> void:
	# Moving in whole cells stops the waves shimmering.
	position = Vector3(snappedf(point.x, CELL), 0.0, snappedf(point.z, CELL))
	_send("center", Vector2(position.x, position.z))


## Draws foam around the ships nearest to a point.
func show_ships(ships: Array[Ship], near: Vector3) -> void:
	var closest := ships.duplicate()
	closest.sort_custom(func(a: Ship, b: Ship) -> bool:
		return a.position.distance_squared_to(near) < b.position.distance_squared_to(near))
	closest.resize(mini(closest.size(), MAX_SHIPS))
	var hulls := PackedVector4Array()
	var sizes := PackedVector4Array()
	var paints := PackedVector4Array()
	var wakes := PackedVector4Array()
	for ship: Ship in closest:
		var forward := ship.forward()
		hulls.append(Vector4(ship.position.x, ship.position.z, forward.x, forward.z))
		sizes.append(Vector4(
				ship.type.length * 0.5 - ship.type.beam * 0.5,
				ship.type.beam * 0.42,
				clampf(ship.speed / ship.type.top_speed, 0.0, 1.0),
				ship.type.deck_height + ShipShape.RAIL_HEIGHT + ship.type.stern_deck_height * 0.4))
		paints.append(Vector4(ship.hull_color.r, ship.hull_color.g, ship.hull_color.b, 1.0))
		for i in Ship.WAKE_POINTS:
			var point: Vector3 = ship.wake[mini(i, ship.wake.size() - 1)] if ship.wake else Vector3(ship.position.x, ship.position.z, 1.0)
			wakes.append(Vector4(point.x, point.y, clampf(point.z / Ship.WAKE_SECONDS, 0.0, 1.0), 0.0))
	_send("ship_count", hulls.size())
	hulls.resize(MAX_SHIPS)
	sizes.resize(MAX_SHIPS)
	paints.resize(MAX_SHIPS)
	wakes.resize(MAX_SHIPS * Ship.WAKE_POINTS)
	_send("hulls", hulls)
	_send("hull_sizes", sizes)
	_send("hull_paints", paints)
	_send("wakes", wakes)


## Draws foam around the rocks nearest to a point.
func show_rocks(rocks: Array[Rock], near: Vector3) -> void:
	var closest := rocks.filter(func(rock: Rock) -> bool: return rock.position.distance_squared_to(near) < 90000.0)
	var packed := PackedVector4Array()
	for rock: Rock in closest.slice(0, MAX_ROCKS):
		packed.append(Vector4(rock.position.x, rock.position.z, rock.radius, 0.0))
	_send("rock_count", packed.size())
	packed.resize(MAX_ROCKS)
	_send("rocks", packed)


func set_colors(deep: Color, crest: Color) -> void:
	_send("deep_color", deep)
	_send("crest_color", crest)


func _send(uniform_name: StringName, value: Variant) -> void:
	material.set_shader_parameter(uniform_name, value)


func _add_mesh(mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.extra_cull_margin = 20.0
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


## A flat frame around the wavy part that carries the sea out to the horizon.
func _far_ring() -> ArrayMesh:
	var near := NEAR_SIZE * 0.5
	var far := FAR_SIZE * 0.5
	var corners: Array[Vector3] = [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		for point: Vector3 in [a * far, b * far, b * near, a * far, b * near, a * near]:
			surface.add_vertex(point)
	return surface.commit()
