class_name Blast
extends Node3D
## A patch of floor that glows brighter and brighter, and then goes up. Get out of the circle!

signal went_off(blast: Blast)

const SHADER := preload("res://combat/glow.gdshader")
const SIDES := 28
const RINGS: Array[float] = [0.0, 0.35, 0.7, 1.0]

static var _paint: ShaderMaterial

var radius := 2.5
var warning := 1.2 # seconds
var color := Color("ff7a2c")
## What it does to you and to skeletons when it goes off.
var damage := 20.0
var to_them := 0.0
## The seat of the friend it's thanks to, or Skirmish.YOU.
var by := Skirmish.YOU
## What it lies on.
var ground: Footing
## A jet of flame out of the floor, instead of an explosion.
var is_vent := false
## Something red hot falls out of the roof onto it.
var falls := false

var _time := 0.0
var _disc := MeshInstance3D.new()
var _lump: MeshInstance3D

static var _lump_mesh: ArrayMesh


static func make(on: Footing, where: Vector3, how_wide: float, seconds: float, hurts: float, hurts_them := 0.0) -> Blast:
	var blast := Blast.new()
	blast.ground = on
	blast.position = where
	blast.radius = how_wide
	blast.warning = seconds
	blast.damage = hurts
	blast.to_them = hurts_them
	blast._disc.mesh = disc(on, where, how_wide)
	return blast


## Everything that lies on the floor and glows is painted with this.
static func paint() -> ShaderMaterial:
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = SHADER
		_paint.set_shader_parameter("ripples", preload("res://textures/ripples.webp"))
	return _paint


## A circle that lies on uneven ground.
static func disc(on: Footing, where: Vector3, how_wide: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var corners := PackedInt32Array()
	for i in RINGS.size():
		for j in SIDES + 1:
			var out := Vector2.from_angle(TAU * j / SIDES) * RINGS[i] * how_wide
			var high := 0.0
			if on:
				high = clampf(on.height_at(where + Vector3(out.x, 0.0, out.y)) - where.y, -0.45, 0.45)
			points.append(Vector3(out.x, high + 0.05, out.y))
			uvs.append(Vector2(float(j) / SIDES, RINGS[i]))
			if i > 0 and j > 0:
				var here := i * (SIDES + 1) + j
				corners.append_array(PackedInt32Array([here, here - 1, here - SIDES - 1, here - 1, here - SIDES - 2, here - SIDES - 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _ready() -> void:
	_disc.material_override = paint()
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.set_instance_shader_parameter("metres", radius)
	add_child(_disc)
	if falls:
		if not _lump_mesh:
			_lump_mesh = _draw_lump()
		_lump = MeshInstance3D.new()
		_lump.mesh = _lump_mesh
		add_child(_lump)
	_glow()


static func _draw_lump() -> ArrayMesh:
	var model := MeshMaker.new(4)
	model.glow = 0.5
	model.use(Surface.MAGMA, Color("ff8a34")).ball(Vector3.ZERO, Vector3(0.95, 1.15, 0.95), 10, 0.16)
	return model.build()


func _process(delta: float) -> void:
	_time += delta
	_glow()
	if _time >= warning:
		set_process(false)
		went_off.emit(self)
		queue_free()


func _glow() -> void:
	var share := clampf(_time / warning, 0.0, 1.0)
	_disc.set_instance_shader_parameter("filled", lerpf(0.12, 1.0, share))
	if _lump: # it only drops at the end
		var drop := clampf((share - 0.5) / 0.5, 0.0, 1.0)
		_lump.visible = drop > 0.0
		_lump.position.y = lerpf(13.0, 0.3, drop * drop)
		_lump.rotation = Vector3(_time * 5.0, _time * 3.0, 0.0)
	var flicker := 1.0 + 0.25 * sin(_time * lerpf(9.0, 34.0, share)) * share
	_disc.set_instance_shader_parameter("tint", Color(color, minf(_time * 5.0, 1.0) * lerpf(0.4, 1.0, share) * flicker))
