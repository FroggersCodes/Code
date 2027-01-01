class_name Tentacle
extends Beast
## One of the kraken's arms. It comes up through the floor and sways about until it's told to do something: come down on
## you like a tree, or sweep round along the floor, so you have to jump. It lies still for a moment after it's come down.

signal made_noise(title: String, where: Vector3, pitch: float)
signal landed(where: Vector3)

enum Doing { GONE, GROWING, SWAYING, SLAMMING, SWEEPING, SHRINKING }

const POINTS := 12
const LONG := 8.4 # metres
const THICK := 0.56
const REARS := 1.0 # seconds before it comes down
const FALLS := 0.16
const LIES := 1.7
const RISES := 0.75
const LOWERS := 1.15 # seconds before it sweeps
const SWEEPS := 1.25
const SWING := 4.4 # how far round it goes, in radians
const SLAM_DAMAGE := 27.0
const SWEEP_DAMAGE := 20.0

static var _tube: ArrayMesh

var doing := Doing.GONE

var _time := 0.0
var _way := 0.0 # the way it's facing, in radians
var _from := 0.0 # where a sweep starts
var _turn := 1.0
var _luck := 0.0
var _clock := 0.0
var _spine := PackedVector3Array()
var _bends := PackedFloat32Array()
var _model := MeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _strip := MeshInstance3D.new()
var _bumps: Array[CollisionShape3D] = []
var _has_hit := false


static func make(where: Vector3, luck: float) -> Tentacle:
	var arm := Tentacle.new()
	arm.position = where
	arm._luck = luck
	arm.middle = Vector3.UP * 1.3
	arm.radius = THICK
	return arm


func _ready() -> void:
	super()
	_bends.resize(POINTS)
	_spine.resize(POINTS)
	_paint.shader = preload("res://dungeon/beasts/tentacle.gdshader")
	_model.mesh = _shape_of_it()
	_model.material_override = _paint
	_model.custom_aabb = AABB(Vector3(-LONG, -1.0, -LONG), Vector3(LONG * 2.0, LONG + 2.0, LONG * 2.0))
	add_child(_model)
	var square := PlaneMesh.new()
	square.size = Vector2(1.9, LONG)
	square.center_offset = Vector3(0.0, 0.0, LONG * 0.5)
	_strip.mesh = square
	_strip.material_override = strip_paint()
	_strip.position.y = 0.07
	_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_strip)
	for i in 9:
		_bumps.append(add_bump(THICK * (1.0 - i * 0.085)))
	_go(Doing.GONE)
	_bend(0.0)


static func _shape_of_it() -> ArrayMesh:
	if _tube:
		return _tube
	const AROUND := 16
	const UP := 48
	var points := PackedVector3Array()
	var corners := PackedInt32Array()
	for i in UP + 1:
		for j in AROUND + 1:
			var turn := TAU * j / AROUND - PI
			points.append(Vector3(sin(turn), float(i) / UP, cos(turn)))
			if i > 0 and j > 0:
				var here := i * (AROUND + 1) + j
				corners.append_array(PackedInt32Array([here, here - AROUND - 1, here - AROUND - 2, here, here - AROUND - 2, here - 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = points
	arrays[Mesh.ARRAY_INDEX] = corners
	_tube = ArrayMesh.new()
	_tube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _tube


func _go(what: Doing) -> void:
	doing = what
	_time = 0.0
	_has_hit = false
	visible = what != Doing.GONE
	_model.visible = visible
	if what in [Doing.GONE, Doing.SHRINKING]:
		collision_layer = 0


## It's up, and not busy.
func is_free() -> bool:
	return doing == Doing.SWAYING and not is_broken


func is_there() -> bool:
	return doing in [Doing.GROWING, Doing.SWAYING, Doing.SLAMMING, Doing.SWEEPING]


func grow(how_tough: float) -> void:
	is_broken = false
	toughen(how_tough)
	_go(Doing.GROWING)
	made_noise.emit("crumble", global_position, 0.7)
	Burst.dust(self, Vector3.UP * 0.3, Brawl.SAND, 1.4)
	Burst.bubbles(self, Vector3.UP * 0.3, Vector3.UP, 1.6)


func slam(way: float) -> void:
	_way = way
	_go(Doing.SLAMMING)
	made_noise.emit("creak", global_position + Vector3.UP * 3.0, 0.6)


func sweep(from: float, turn: float) -> void:
	_from = from
	_turn = turn
	_go(Doing.SWEEPING)
	made_noise.emit("creak", global_position + Vector3.UP * 2.0, 0.9)


func cut() -> void:
	if is_there():
		is_broken = true
		_go(Doing.SHRINKING)
		made_noise.emit("roar", global_position, 1.7)
		Burst.shards(self, Vector3.UP * 1.2, Color("4a1420"), 16)
		for i: int in [2, 5, 8]:
			Burst.dust(self, _spine[i], Color("150d1c"), 1.6) # ink


func _process(delta: float) -> void:
	_clock += delta
	_time += delta
	flinch = move_toward(flinch, 0.0, delta * 3.5)
	_bend(delta)


# --- How it bends ---------------------------------------------------------------------

## How far each piece of it leans away from straight up, in radians.
func _sway(share: float) -> float:
	return 0.3 * sin(_clock * 0.9 + _luck + share * 2.4) + 2.3 * share * share * sin(_clock * 0.55 + _luck * 1.7)


func _reared(share: float) -> float:
	return -0.25 - 1.15 * sin(PI * share * 0.75) + 2.7 * share ** 3.0


func _flat(share: float) -> float:
	return lerpf(0.95, 1.72, smoothstep(0.0, 0.14, share)) - 0.15 * smoothstep(0.14, 0.5, share) + 0.12 * sin(share * 9.0) * share


func _bend(delta: float) -> void:
	if doing == Doing.GONE:
		return
	var long := LONG
	var thick := THICK
	var glow := 0.0
	var is_low := 0.0 # how flat it is
	var is_back := 0.0
	match doing:
		Doing.GROWING:
			var share := smoothstep(0.0, 1.0, _time / 1.1)
			long *= share
			thick *= lerpf(0.5, 1.0, share)
			if _time > 1.1:
				_go(Doing.SWAYING)
		Doing.SWAYING:
			_way = lerp_angle(_way, _way + 0.3 * sin(_clock * 0.3 + _luck), delta)
		Doing.SLAMMING:
			is_back = smoothstep(0.0, 0.7, _time) * (1.0 - smoothstep(REARS, REARS + FALLS, _time))
			is_low = smoothstep(REARS, REARS + FALLS, _time) * (1.0 - smoothstep(REARS + FALLS + LIES, REARS + FALLS + LIES + RISES, _time))
			glow = smoothstep(0.1, REARS, _time) * (1.0 - smoothstep(REARS + FALLS, REARS + FALLS + 0.2, _time))
			if _time >= REARS + FALLS and _time - delta < REARS + FALLS:
				_land()
			if _time > REARS + FALLS + LIES + RISES:
				_go(Doing.SWAYING)
		Doing.SWEEPING:
			is_low = smoothstep(0.0, LOWERS * 0.8, _time) * (1.0 - smoothstep(LOWERS + SWEEPS + 0.3, LOWERS + SWEEPS + 0.3 + RISES, _time))
			_way = _from + _turn * SWING * smoothstep(0.0, 1.0, (_time - LOWERS) / SWEEPS)
			if _time >= LOWERS and _time - delta < LOWERS:
				made_noise.emit("swing", global_position, 0.4)
			if _time > LOWERS + SWEEPS + 0.3 + RISES:
				_go(Doing.SWAYING)
		Doing.SHRINKING:
			var share := 1.0 - smoothstep(0.0, 1.0, _time / 0.8)
			long *= share
			thick *= share
			if _time > 0.8:
				_go(Doing.GONE)
				return
	var at := Vector3.ZERO
	var out := Vector3(sin(_way), 0.0, cos(_way))
	for i in POINTS:
		var share := i / (POINTS - 1.0)
		var bend := lerpf(lerpf(_sway(share), _reared(share), is_back), _flat(share), is_low)
		_spine[i] = at
		at += (out * sin(bend) + Vector3.UP * cos(bend)) * long / (POINTS - 1.0)
		at.y = maxf(at.y, thick * (1.0 - share) * 0.8)
	_spine[0].y = -0.5
	_paint.set_shader_parameter("spine", _spine)
	_paint.set_shader_parameter("across", Vector3(out.z, 0.0, -out.x))
	_paint.set_shader_parameter("thick", thick)
	_paint.set_shader_parameter("flinch", flinch)
	_strip.visible = glow > 0.01
	_strip.rotation.y = _way
	(_strip.material_override as StandardMaterial3D).albedo_color = Color(0.25, 0.95, 0.8) * Color(1, 1, 1, 0.9 * glow)
	for i in _bumps.size():
		_bumps[i].position = _spine[i + 1]
	if is_there():
		collision_layer = 2 if is_low > 0.02 and is_low < 0.98 or doing == Doing.SWEEPING or _time < 0.3 else 3


func _land() -> void:
	landed.emit(to_global(_spine[6]))
	made_noise.emit("boom", to_global(_spine[6]), 1.1)
	for i: int in [3, 6, 9]:
		Burst.dust(self, _spine[i] * Vector3(1, 0, 1) + Vector3.UP * 0.2, Brawl.SAND, 1.0)


## The closest bit of it to you, so you can hit it anywhere.
func heart() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if not camera or _spine.is_empty():
		return super()
	var eye := to_local(camera.global_position)
	var best := _spine[1]
	for i in range(1, POINTS - 1):
		var point := Geometry3D.get_closest_point_to_segment(eye, _spine[i], _spine[i + 1])
		if point.distance_squared_to(eye) < best.distance_squared_to(eye):
			best = point
	return to_global(best)


# --- Hitting you ----------------------------------------------------------------------

## Whether it'd hurt you to be at this spot now. `soon` looks that many seconds ahead.
func hurts(where: Vector3, soon := 0.0) -> bool:
	var to := to_local(where)
	var away := Vector2(to.x, to.z).length()
	var time := _time + soon
	match doing:
		Doing.SLAMMING:
			var out := Vector3(sin(_way), 0.0, cos(_way))
			var along := clampf(to.dot(out), 0.4, LONG * 0.97)
			return time > REARS + FALLS * 0.7 and time < REARS + FALLS + 0.12 and to.y < 1.2 and ((to - out * along) * Vector3(1, 0, 1)).length() < 1.05
		Doing.SWEEPING:
			if time < LOWERS or time > LOWERS + SWEEPS or to.y > 0.75 or away > LONG * 0.97 or away < 0.3:
				return false
			var now := _from + _turn * SWING * smoothstep(0.0, 1.0, (time - LOWERS) / SWEEPS)
			return absf(angle_difference(now, atan2(to.x, to.z))) < 0.07 + 0.75 / maxf(away, 1.0)
	return false


func update(dungeon: Dungeon) -> void:
	if _has_hit or not is_there():
		return
	var you := dungeon.player.global_position
	if hurts(you):
		_has_hit = true
		var is_slam := doing == Doing.SLAMMING
		if dungeon.hurt_you(SLAM_DAMAGE if is_slam else SWEEP_DAMAGE, global_position + Vector3.UP):
			made_noise.emit("thud", you, 0.7)
			var side := Vector3(sin(_way), 0.0, cos(_way)).cross(Vector3.UP) * _turn
			dungeon.player.push_from(global_position if is_slam else you - global_basis * side * -1.0, 7.0)
