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
const WAKE_POINTS := 16
const WAKE_SECONDS := 5.0

## 1 is a normal sea. The weather raises this as the storm builds.
@export_range(0.0, 3.0) var wave_scale := 0.55:
	set(value):
		wave_scale = value
		_send("wave_scale", value)

var time := 0.0

var _material := ShaderMaterial.new()
var _packed := PackedVector4Array()
var _wake: Array[Vector3] = [] # x, z, age in seconds


func _ready() -> void:
	_material.shader = preload("res://sea/ocean.gdshader")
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


## Moves time forward. Called once a frame before anything floats.
func advance(delta: float) -> void:
	time += delta
	_send("wave_time", time)


## Height of the water at a point, ignoring the point's own height.
func height_at(point: Vector3) -> float:
	var height := 0.0
	for wave in _packed:
		height += wave.z * sin(wave.x * point.x + wave.y * point.z + wave.w * time)
	return height * wave_scale


## Keeps the sea under the ship and draws the foam around it.
func follow(ship: Ship, delta: float) -> void:
	# Moving in whole cells stops the facets sliding across the water.
	position = Vector3(snappedf(ship.position.x, CELL), 0.0, snappedf(ship.position.z, CELL))
	var forward := ship.forward()
	_send("center", Vector2(position.x, position.z))
	_send("hull", Vector4(ship.position.x, ship.position.z, forward.x, forward.z))
	_send("hull_size", Vector3(
			ship.type.length * 0.5 - ship.type.beam * 0.5,
			ship.type.beam * 0.42,
			clampf(ship.speed / ship.type.top_speed, 0.0, 1.0)))
	_update_wake(ship.position - forward * ship.type.length * 0.42, delta)


func show_rocks(rocks: Array[Rock]) -> void:
	var packed := PackedVector4Array()
	for rock in rocks.slice(0, 32):
		packed.append(Vector4(rock.position.x, rock.position.z, rock.radius, 0.0))
	_send("rock_count", packed.size())
	packed.resize(32)
	_send("rocks", packed)


func clear_wake() -> void:
	_wake.clear()


func set_colors(deep: Color, crest: Color, sky: Color) -> void:
	_send("deep_color", deep)
	_send("crest_color", crest)
	_send("sky_color", sky)


func _update_wake(stern: Vector3, delta: float) -> void:
	for i in _wake.size():
		_wake[i].z += delta
	var spacing := WAKE_SECONDS / (WAKE_POINTS - 2)
	if _wake.size() < 2 or _wake[1].z >= spacing:
		_wake.push_front(Vector3(stern.x, stern.z, 0.0))
	_wake[0] = Vector3(stern.x, stern.z, 0.0) # the newest point stays on the ship
	if _wake.size() > WAKE_POINTS:
		_wake.resize(WAKE_POINTS)
	var packed := PackedVector4Array()
	for i in WAKE_POINTS:
		var point := _wake[mini(i, _wake.size() - 1)]
		packed.append(Vector4(point.x, point.y, clampf(point.z / WAKE_SECONDS, 0.0, 1.0), 0.0))
	_send("wake", packed)


func _send(uniform_name: StringName, value: Variant) -> void:
	_material.set_shader_parameter(uniform_name, value)


func _add_mesh(mesh: Mesh) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material
	instance.extra_cull_margin = 20.0
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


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
