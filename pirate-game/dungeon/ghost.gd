class_name Ghost
extends Node3D
## Somebody who died in here. It comes straight at you, slowly, and walls don't stop it. When it
## touches you it goes away for a while. Nothing hurts it.

const SPEED := 1.75 # metres a second. You can always walk away from it.
const TOUCH := 25.0
const GONE := 9.0 # seconds
const COLOR := Color("9dffef")

var dungeon: Dungeon

var _seen := 0.0 # from 0 to 1
var _away := 0.0 # seconds until it's back
var _time := 0.0
var _moan := 4.0
var _paint: ShaderMaterial
var _light := OmniLight3D.new()


func _ready() -> void:
	top_level = true
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://dungeon/ghost.gdshader")
	_paint.set_shader_parameter("cloud_map", preload("res://textures/clouds.webp"))
	var body := MeshInstance3D.new()
	body.mesh = Kit.mesh(&"ghost", _draw_it)
	body.material_override = _paint
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	_light.light_color = COLOR
	_light.omni_range = 6.0
	_light.position.y = 1.4
	add_child(_light)
	_come_back()


## A skull and two hands in a torn sheet that never touches the ground.
static func _draw_it(model: MeshMaker) -> void:
	model.use(Surface.PLAIN, Color.WHITE)
	var rows: Array[PackedVector3Array] = []
	for i in 13:
		var y := 2.12 - i * 0.165
		var wide := 0.17 + 0.3 * smoothstep(0.0, 3.0, float(i)) + 0.017 * i
		if i == 0:
			wide = 0.05
		var row := PackedVector3Array()
		for j in 25:
			var angle := TAU * j / 24.0
			var fold := 1.0 + 0.1 * sin(angle * 5.0 + i * 0.3) * smoothstep(3.0, 9.0, float(i))
			var opening := 0.42 * smoothstep(0.55, 1.0, sin(angle)) * float(i > 0 and i < 4)
			row.append(Vector3(cos(angle) * wide * fold, y + 0.09 * sin(angle * 7.0) * float(i == 12), -sin(angle) * wide * fold * (1.0 - opening) * 0.8))
		rows.append(row)
	model.sheet(rows)
	model.place = Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0.0, 1.78, -0.1))
	Bones.skull(model, 0.34, Color.WHITE, 0.7)
	model.place = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]: # reaching out for you
		var elbow := Vector3(side * 0.42, 1.28, -0.25)
		var wrist := Vector3(side * 0.3, 1.32, -0.72)
		Bones.long_bone(model, Vector3(side * 0.3, 1.52, 0.0), elbow, 0.035, Color.WHITE)
		Bones.long_bone(model, elbow, wrist, 0.03, Color.WHITE)
		for finger in 4:
			var tip := wrist + Vector3((finger - 1.5) * 0.045, -0.02 - 0.02 * (finger % 2), -0.2)
			model.spar(wrist + Vector3((finger - 1.5) * 0.025, 0.0, -0.02), tip, 0.013, 0.006, 5)


func update(delta: float) -> void:
	_time += delta
	var you := dungeon.player.global_position
	if _away > 0.0:
		_away -= delta
		_seen = move_toward(_seen, 0.0, delta * 1.6)
		if _away <= 0.0:
			_come_back()
	else:
		_seen = move_toward(_seen, 1.0, delta * 0.5)
		var to := you - global_position
		var way := to.normalized()
		# It hurries when you're a long way off, so that it never loses you.
		global_position += way * minf(SPEED * maxf(1.0, to.length() / 14.0) * delta, to.length())
		if absf(way.x) + absf(way.z) > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-3.0 * delta))
		_moan -= delta
		if _moan <= 0.0 and to.length() < 16.0:
			_moan = randf_range(6.0, 11.0)
			dungeon.made_noise.emit("ghost", global_position + Vector3.UP * 1.5, randf_range(0.85, 1.1))
		if to.length() < 0.95 and _seen > 0.7 and not dungeon.player.has_fallen:
			dungeon.fighter.burn(TOUCH, global_position)
			dungeon.made_noise.emit("ghost", global_position + Vector3.UP * 1.5, 1.5)
			_away = GONE
	get_child(0).position.y = 0.12 + 0.1 * sin(_time * 1.7)
	_light.light_energy = 1.5 * _seen
	_paint.set_shader_parameter("seen", _seen)
	visible = _seen > 0.01


## Starts again from somewhere behind you.
func _come_back() -> void:
	var out := -dungeon.player.look_direction() * Vector3(1, 0, 1)
	out = out.normalized().rotated(Vector3.UP, randf_range(-1.0, 1.0))
	global_position = dungeon.player.global_position + out * 15.0
	_seen = 0.0
