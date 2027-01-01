class_name FloatStone
extends AnimatableBody3D
## The top of a basalt column in the lava. Some of them sink if you stay on them, so keep moving. It doesn't matter how
## many of you cross, as long as nobody hangs about.

signal made_noise(title: String, where: Vector3, pitch: float)

const HOLDS := 0.9 # seconds before it starts to sink
const SINKS := 1.1 # metres a second
const DEEP := 3.4
const UNDER := 3.2 # seconds before it comes back up

var radius := 1.2
var sinks := true
var is_coral := false # a coral pillar. Those never sink.

var _top := 0.0
var _stood: Dictionary[int, float] = {} # how many seconds each of you has been on it
var _gone := 0.0
var _is_sinking := false
var _model := Node3D.new()


static func make(where: Vector3, how_wide: float, does_sink: bool) -> FloatStone:
	var stone := FloatStone.new()
	stone.position = where
	stone.radius = how_wide
	stone.sinks = does_sink
	return stone


func _ready() -> void:
	sync_to_physics = false
	_top = position.y
	var shape := CollisionShape3D.new()
	var post := CylinderShape3D.new()
	post.radius = radius
	post.height = 3.0
	shape.shape = post
	shape.position.y = -1.5
	add_child(shape)
	var part := Kit.part(&"coral_post", DrownedProps.post) if is_coral else Kit.part(&"step_stone", Props.step_stone) if sinks else Kit.part(&"firm_stone", Props.firm_stone)
	part.scale = Vector3(radius / 1.06, 1.0, radius / 1.06)
	part.rotation.y = position.x * 7.0
	_model.add_child(part)
	add_child(_model)


## True if somebody's standing on it.
func is_under(feet: Vector3) -> bool:
	var to := feet - global_position
	return Vector2(to.x, to.z).length() < radius + 0.2 and absf(to.y) < 0.25


## `feet` is where everybody's standing, by their instance ids.
func update(feet: Dictionary[int, Vector3], delta: float) -> void:
	if not sinks:
		return
	var longest := 0.0
	if not _is_sinking:
		for who: int in _stood.keys():
			if not feet.has(who) or not is_under(feet[who]):
				_stood[who] -= delta * 0.5
				if _stood[who] <= 0.0:
					_stood.erase(who)
		for who in feet:
			if is_under(feet[who]):
				if _stood.is_empty():
					made_noise.emit("crumble", global_position, 1.5)
				_stood[who] = _stood.get(who, 0.0) + delta
		for who in _stood:
			longest = maxf(longest, _stood[who])
		if longest > HOLDS:
			_is_sinking = true
			_gone = 0.0
			made_noise.emit("grind", global_position, 1.2)
	var shudder := 0.035 * smoothstep(0.0, HOLDS, longest) * sin(longest * 60.0) if not _is_sinking else 0.0
	_model.position = Vector3(shudder, 0.0, shudder * 0.7)
	if _is_sinking:
		if position.y > _top - DEEP:
			position.y -= SINKS * delta
		else:
			_gone += delta
			if _gone > UNDER:
				_is_sinking = false
				_stood.clear()
	elif position.y < _top:
		position.y = minf(position.y + SINKS * 1.6 * delta, _top)
