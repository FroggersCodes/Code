@tool
class_name Person
extends Node3D
## A person or a skeleton, built in code. They face -Z. Set `pose` to change what they're
## doing. The same look_seed always gives the same face and clothes.

signal struck # their hammer came down

enum Kind { SAILOR, VILLAGER, TRADER, MAP_SELLER, SHIPWRIGHT, CASTAWAY, SKELETON }
enum Pose { STAND, WALK, HAMMER, STEER, HAUL, WAVE, CHEER, SIT }

const SKINS: Array[Color] = [Color("f0c8a0"), Color("dba571"), Color("b97f4f"), Color("8a5a36"), Color("5f3d26")]
const HAIRS: Array[Color] = [Color("2a1f1a"), Color("4d3322"), Color("7a4a22"), Color("a8642c"), Color("c9a45c"), Color("9a9690")]
const CLOTHS: Array[Color] = [Color("a94438"), Color("3f7ea6"), Color("e3d6b8"), Color("5d8a5a"), Color("c98a3a"), Color("6a5a86"), Color("7a6a58")]
const TROUSERS: Array[Color] = [Color("4a4038"), Color("5c4a35"), Color("38424f"), Color("6b5b48")]
const LEATHER := Color("3a2a1f")
const BONE := Color("ddd8c0")
const GHOST := Color("5dffb0")
const DARK := Color("1c1a18")

@export var kind := Kind.VILLAGER
@export var look_seed := 1
@export var pose := Pose.STAND
## Metres per second, so the legs move at the right rate.
var pace := 1.3
## Turns their head towards this place while `is_watching` is true.
var watching := Vector3.ZERO
var is_watching := false

var _random := RandomNumberGenerator.new()
var _time := 0.0
var _stride := 0.0
var _beat := 0.0
var _is_near := true
var _next_look := 0.0
var _glance := 0.0
var _torso: Node3D
var _head: Node3D
var _arms: Array[Node3D] = [] # left, right
var _legs: Array[Node3D] = []

var _skin := Color.WHITE
var _hair := Color.WHITE
var _shirt := Color.WHITE
var _trousers := Color.WHITE
var _skirt := false


static func make(of_kind: Kind, with_seed: int, starting_pose := Pose.STAND) -> Person:
	var person := Person.new()
	person.kind = of_kind
	person.look_seed = with_seed
	person.pose = starting_pose
	return person


func _ready() -> void:
	_random.seed = look_seed * 7919
	_time = _random.randf() * 10.0
	_skin = SKINS[_random.randi() % SKINS.size()]
	_hair = HAIRS[_random.randi() % HAIRS.size()]
	_shirt = CLOTHS[_random.randi() % CLOTHS.size()]
	_trousers = TROUSERS[_random.randi() % TROUSERS.size()]
	_skirt = kind == Kind.VILLAGER and _random.randf() < 0.45
	if kind == Kind.SKELETON:
		_skin = BONE
	scale = Vector3.ONE * _random.randf_range(0.94, 1.05)

	_torso = _add_part(self, "Torso", Vector3(0.0, 0.86, 0.0), _draw_torso)
	_head = _add_part(_torso, "Head", Vector3(0.0, 0.54, 0.0), _draw_head)
	for side: float in [-1.0, 1.0]:
		_arms.append(_add_part(_torso, "Arm", Vector3(0.235 * side, 0.46, 0.0), _draw_arm))
		_legs.append(_add_part(self, "Leg", Vector3(0.095 * side, 0.86, 0.0), _draw_leg))
	_animate(10.0)


func _process(delta: float) -> void:
	_time += delta
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = _random.randf_range(0.6, 1.0)
		var camera := get_viewport().get_camera_3d()
		_is_near = camera == null or camera.global_position.distance_to(global_position) < 110.0
		if _random.randf() < 0.3:
			_glance = _random.randf_range(-0.7, 0.7)
	if _is_near:
		_animate(delta)


# --- Moving ---------------------------------------------------------------------------

func _animate(delta: float) -> void:
	# Positive x swings a limb forwards. Positive z swings the right arm outwards.
	var left_arm := Vector3(0.06 + 0.03 * sin(_time * 1.7), 0.0, -0.09)
	var right_arm := Vector3(0.06 + 0.03 * sin(_time * 1.7 + 1.0), 0.0, 0.09)
	var left_leg := 0.0
	var right_leg := 0.0
	var lean := 0.0
	var height := 0.006 * sin(_time * 1.9)
	match pose:
		Pose.WALK:
			_stride += delta * pace * 3.6
			var swing := sin(_stride) * clampf(pace * 0.45, 0.2, 0.75)
			left_leg = swing
			right_leg = -swing
			left_arm.x = -swing * 0.8
			right_arm.x = swing * 0.8
			lean = -0.05
			height = 0.03 * absf(cos(_stride))
		Pose.HAMMER:
			var beat := fmod(_time * 1.1, 1.0)
			if beat < _beat:
				struck.emit()
			_beat = beat
			right_arm = Vector3(lerpf(0.9, 2.5, smoothstep(0.0, 0.7, beat)) if beat < 0.75 else lerpf(2.5, 0.9, (beat - 0.75) * 4.0), 0.0, 0.1)
			left_arm = Vector3(0.8, 0.0, 0.15)
			lean = -0.22
		Pose.STEER:
			var turn := 0.12 * sin(_time * 0.9)
			left_arm = Vector3(1.35 + turn, 0.0, 0.18)
			right_arm = Vector3(1.35 - turn, 0.0, -0.18)
		Pose.HAUL:
			var pull := sin(_time * 2.2)
			left_arm = Vector3(1.5 + 0.35 * pull, 0.0, 0.2)
			right_arm = Vector3(1.5 - 0.35 * pull, 0.0, -0.2)
			lean = 0.1 + 0.08 * pull
		Pose.WAVE:
			right_arm = Vector3(0.0, 0.0, 2.65 + 0.28 * sin(_time * 9.0))
		Pose.CHEER:
			left_arm = Vector3(0.0, 0.0, -2.7 - 0.2 * sin(_time * 10.0))
			right_arm = Vector3(0.0, 0.0, 2.7 + 0.2 * sin(_time * 10.0))
			height = 0.16 * absf(sin(_time * 5.5))
		Pose.SIT:
			left_leg = 1.45
			right_leg = 1.35
			left_arm.x = 0.7
			right_arm.x = 0.7
			height = -0.52

	var blend := 1.0 - exp(-10.0 * delta)
	if pose == Pose.WALK:
		blend = 1.0
	_arms[0].rotation = _arms[0].rotation.lerp(left_arm, blend)
	_arms[1].rotation = _arms[1].rotation.lerp(right_arm, blend)
	_legs[0].rotation.x = lerpf(_legs[0].rotation.x, left_leg, blend)
	_legs[1].rotation.x = lerpf(_legs[1].rotation.x, right_leg, blend)
	for i in 2:
		_legs[i].position.y = 0.86 + minf(height, 0.0) + (height if pose == Pose.CHEER else 0.0)
	_torso.rotation.x = lerpf(_torso.rotation.x, lean, blend)
	_torso.position.y = 0.86 + height

	var turn_head := _glance
	var nod := 0.0
	if is_watching:
		var to := to_local(watching) - Vector3(0.0, 1.5, 0.0)
		turn_head = clampf(atan2(-to.x, -to.z), -1.2, 1.2)
		nod = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.5)
	_head.rotation.y = lerp_angle(_head.rotation.y, turn_head, 1.0 - exp(-4.0 * delta))
	_head.rotation.x = lerpf(_head.rotation.x, nod - lean, 1.0 - exp(-4.0 * delta))


# --- Building -------------------------------------------------------------------------

func _add_part(parent: Node3D, part_name: String, where: Vector3, draw: Callable) -> Node3D:
	var shape := LowPoly.new(look_seed)
	draw.call(shape)
	var part := shape.add_to(parent, part_name)
	part.position = where
	part.visibility_range_end = 170.0
	return part


func _draw_torso(shape: LowPoly) -> void:
	shape.place = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.66)), Vector3.ZERO)
	if kind == Kind.SKELETON:
		shape.ball(Vector3(0.0, 0.0, 0.0), Vector3(0.3, 0.13, 0.26), BONE, 6)
		shape.spar(Vector3(0.0, 0.0, 0.05), Vector3(0.0, 0.52, 0.05), 0.035, 0.03, BONE, 5)
		for i in 4:
			var y := 0.2 + i * 0.075
			shape.spar(Vector3(0.0, y, 0.0), Vector3(0.0, y + 0.04, 0.0), 0.12 + 0.016 * i, 0.13 + 0.016 * i, BONE.darkened(0.04 * (i % 2)), 8)
		shape.spar(Vector3(-0.22, 0.48, 0.0), Vector3(0.22, 0.48, 0.0), 0.035, 0.035, BONE, 5)
		if _random.randf() < 0.6: # what's left of a waistcoat
			var rag := Color("4a2f35") if _random.randf() < 0.5 else Color("2f3a45")
			for side: float in [-1.0, 1.0]:
				shape.box(Vector3(0.13 * side, 0.3, 0.02), Vector3(0.1, 0.36, 0.38), rag)
		return
	shape.spar(Vector3.ZERO, Vector3(0.0, 0.5, 0.0), 0.165, 0.205, _shirt, 8)
	shape.spar(Vector3(0.0, 0.5, 0.0), Vector3(0.0, 0.56, 0.0), 0.2, 0.09, _shirt, 8)
	shape.spar(Vector3(0.0, -0.03, 0.0), Vector3(0.0, 0.05, 0.0), 0.185, 0.185, LEATHER, 8)
	shape.box(Vector3(0.0, 0.01, -0.18), Vector3(0.07, 0.06, 0.03), Color("d9a441"))
	if _skirt:
		shape.spar(Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.6, 0.0), 0.175, 0.31, _trousers.lerp(_shirt, 0.5), 9)
	match kind:
		Kind.TRADER:
			shape.box(Vector3(0.0, 0.08, -0.19), Vector3(0.28, 0.66, 0.04), Color("e8dcc0"))
		Kind.MAP_SELLER:
			shape.spar(Vector3(0.0, 0.52, 0.0), Vector3(0.0, -0.7, 0.0), 0.23, 0.34, Color("5b3f74"), 9)
		Kind.SHIPWRIGHT:
			shape.box(Vector3(0.0, 0.12, -0.19), Vector3(0.27, 0.62, 0.04), Color("6b4a30"))
		Kind.SAILOR:
			if _random.randf() < 0.6:
				var vest := Color("2f3a45") if _random.randf() < 0.5 else Color("5a2f2a")
				for side: float in [-1.0, 1.0]:
					shape.box(Vector3(0.135 * side, 0.27, 0.0), Vector3(0.13, 0.46, 0.43), vest)


func _draw_head(shape: LowPoly) -> void:
	if kind == Kind.SKELETON:
		shape.ball(Vector3(0.0, 0.2, 0.0), Vector3(0.28, 0.28, 0.3), BONE, 8)
		shape.box(Vector3(0.0, 0.07, -0.05), Vector3(0.17, 0.09, 0.17), BONE.darkened(0.06))
		for side: float in [-1.0, 1.0]:
			shape.box(Vector3(0.062 * side, 0.19, -0.125), Vector3(0.075, 0.08, 0.05), DARK)
			shape.glow = 1.0
			shape.box(Vector3(0.062 * side, 0.19, -0.14), Vector3(0.036, 0.036, 0.04), GHOST)
			shape.glow = 0.0
		shape.box(Vector3(0.0, 0.125, -0.145), Vector3(0.03, 0.05, 0.02), DARK)
		match _random.randi() % 3:
			0: _draw_bandana(shape, Color("7a2a2a"))
			1: _draw_tricorn(shape, Color("26282c"))
		return

	shape.spar(Vector3(0.0, -0.02, 0.0), Vector3(0.0, 0.08, 0.0), 0.06, 0.06, _skin, 6)
	shape.ball(Vector3(0.0, 0.19, 0.0), Vector3(0.27, 0.32, 0.29), _skin, 8)
	shape.ball(Vector3(0.0, 0.17, -0.15), Vector3(0.06, 0.08, 0.08), _skin.darkened(0.08), 5)
	for side: float in [-1.0, 1.0]:
		shape.box(Vector3(0.058 * side, 0.215, -0.132), Vector3(0.03, 0.042, 0.02), DARK)
		shape.box(Vector3(0.058 * side, 0.252, -0.13), Vector3(0.055, 0.016, 0.02), _hair)
	if not _skirt and (kind == Kind.CASTAWAY or _random.randf() < 0.45):
		var long := 0.34 if kind == Kind.CASTAWAY else 0.2
		shape.ball(Vector3(0.0, 0.1 - long * 0.2, -0.075), Vector3(0.23, long, 0.17), _hair, 7, 0.06)
	shape.ball(Vector3(0.0, 0.245, 0.045), Vector3(0.31, 0.29, 0.29), _hair, 8, 0.03)
	if _skirt:
		shape.ball(Vector3(0.0, 0.1, 0.12), Vector3(0.27, 0.36, 0.15), _hair, 7, 0.04)

	match kind:
		Kind.SAILOR:
			if _random.randf() < 0.75:
				_draw_bandana(shape, CLOTHS[_random.randi() % CLOTHS.size()])
		Kind.TRADER: _draw_straw_hat(shape)
		Kind.SHIPWRIGHT: _draw_bandana(shape, Color("3d5a70"))
		Kind.MAP_SELLER:
			shape.ball(Vector3(0.0, 0.2, 0.07), Vector3(0.37, 0.44, 0.33), Color("5b3f74"), 8)
		Kind.VILLAGER:
			var luck := _random.randf()
			if luck < 0.3:
				_draw_straw_hat(shape)
			elif luck < 0.45:
				_draw_bandana(shape, CLOTHS[_random.randi() % CLOTHS.size()])


func _draw_bandana(shape: LowPoly, color: Color) -> void:
	shape.ball(Vector3(0.0, 0.28, 0.01), Vector3(0.32, 0.23, 0.33), color, 8)
	shape.box(Vector3(0.0, 0.22, 0.17), Vector3(0.07, 0.14, 0.05), color.darkened(0.12))


func _draw_straw_hat(shape: LowPoly) -> void:
	const STRAW := Color("d9bd74")
	shape.spar(Vector3(0.0, 0.295, 0.0), Vector3(0.0, 0.32, 0.0), 0.29, 0.27, STRAW, 10)
	shape.spar(Vector3(0.0, 0.31, 0.0), Vector3(0.0, 0.43, 0.0), 0.155, 0.12, STRAW.lightened(0.06), 9)


func _draw_tricorn(shape: LowPoly, color: Color) -> void:
	shape.ball(Vector3(0.0, 0.32, 0.0), Vector3(0.3, 0.2, 0.32), color, 8)
	for i in 3: # three turned-up brims
		var turn := Basis(Vector3.UP, TAU * i / 3.0 + PI)
		shape.quad(turn * Vector3(-0.21, 0.27, 0.1), turn * Vector3(0.21, 0.27, 0.1), turn * Vector3(0.15, 0.4, 0.2), turn * Vector3(-0.15, 0.4, 0.2),
				color.lightened(0.05), turn * Vector3.BACK)


func _draw_arm(shape: LowPoly) -> void:
	if kind == Kind.SKELETON:
		shape.spar(Vector3.ZERO, Vector3(0.0, -0.26, 0.0), 0.028, 0.024, BONE, 5)
		shape.spar(Vector3(0.0, -0.26, 0.0), Vector3(0.0, -0.5, -0.02), 0.026, 0.02, BONE, 5)
		shape.ball(Vector3(0.0, -0.54, -0.02), Vector3(0.08, 0.1, 0.07), BONE, 5)
		return
	var sleeve := Color("5b3f74") if kind == Kind.MAP_SELLER else _shirt
	shape.spar(Vector3(0.0, 0.02, 0.0), Vector3(0.0, -0.3, 0.0), 0.072, 0.06, sleeve, 6)
	shape.spar(Vector3(0.0, -0.28, 0.0), Vector3(0.0, -0.5, -0.02), 0.046, 0.04, _skin, 6)
	shape.ball(Vector3(0.0, -0.54, -0.02), Vector3(0.095, 0.11, 0.09), _skin, 5)
	if kind == Kind.SHIPWRIGHT and _arms.size() == 1: # a hammer in the right hand
		shape.spar(Vector3(0.0, -0.56, 0.1), Vector3(0.0, -0.56, -0.3), 0.016, 0.016, Color("93704a"), 5)
		shape.box(Vector3(0.0, -0.56, -0.3), Vector3(0.06, 0.16, 0.07), Color("5a5f66"))


func _draw_leg(shape: LowPoly) -> void:
	if kind == Kind.SKELETON:
		shape.spar(Vector3.ZERO, Vector3(0.0, -0.42, 0.0), 0.034, 0.028, BONE, 5)
		shape.spar(Vector3(0.0, -0.42, 0.0), Vector3(0.0, -0.82, 0.0), 0.03, 0.024, BONE, 5)
		shape.box(Vector3(0.0, -0.83, -0.05), Vector3(0.08, 0.06, 0.22), BONE)
		return
	shape.spar(Vector3.ZERO, Vector3(0.0, -0.52, 0.0), 0.098, 0.075, _trousers, 6)
	if kind == Kind.CASTAWAY:
		shape.spar(Vector3(0.0, -0.5, 0.0), Vector3(0.0, -0.82, 0.0), 0.05, 0.042, _skin, 6)
		shape.box(Vector3(0.0, -0.825, -0.05), Vector3(0.1, 0.07, 0.23), _skin)
		return
	shape.spar(Vector3(0.0, -0.46, 0.0), Vector3(0.0, -0.8, 0.0), 0.088, 0.075, LEATHER, 6)
	shape.box(Vector3(0.0, -0.81, -0.045), Vector3(0.13, 0.1, 0.25), LEATHER)
