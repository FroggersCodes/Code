class_name SkullStake
extends Breakable
## Skulls on a stake that keep calling skeletons out of the ground. Smash it to make it stop. Under the sea it's a
## great shell that never stops singing.

const HEALTH := 62.0

var _model := Node3D.new()
var _fire: Fire
var _color := SkeletonMaker.EYES[4]
var _is_shell := false
var _time := 0.0
var _shudder := 0.0


static func make(where: Vector3, turned: float, is_shell := false) -> SkullStake:
	var stake := SkullStake.new()
	stake._is_shell = is_shell
	stake.position = where
	stake.rotation.y = turned
	return stake


func _init() -> void:
	health = HEALTH
	middle = Vector3.UP * 1.2
	radius = 0.5


func _ready() -> void:
	super()
	add_box(Vector3(0.7, 2.6, 0.7))
	_model.add_child(Kit.part(&"siren", DrownedProps.siren) if _is_shell else Kit.part(&"skull_stake", Props.skull_stake))
	add_child(_model)
	if _is_shell:
		_color = Color("57ffc4")
		var light := Lamp.make(Vector3(0.0, 1.7, 1.0), 7.0, 1.9)
		light.light_color = _color
		_model.add_child(light)
		var song := SeaLife.bubbles(9, 3.0, 0.2)
		song.position = Vector3(0.0, 1.8, 0.4)
		_model.add_child(song)
	else:
		_fire = Fire.new()
		_fire.color = _color
		_fire.size = 0.55
		_fire.strength = 1.5
		_fire.position.y = 2.45
		_model.add_child(_fire)
	struck.connect(func(where: Vector3) -> void:
		_shudder = 1.0
		Burst.chips(get_parent(), get_parent().to_local(where), 9))
	broken.connect(func() -> void:
		var here := position
		for i in 3:
			Burst.chips(get_parent(), here + Vector3.UP * (0.6 + i * 0.7), 14)
		Burst.glitter(get_parent(), here + Vector3.UP * 1.6, _color, 1.6)
		_model.hide())


func _process(delta: float) -> void:
	_shudder = move_toward(_shudder, 0.0, delta * 3.0)
	_model.rotation.z = 0.09 * _shudder * sin(_shudder * 30.0)
	_model.rotation.x = 0.06 * _shudder * cos(_shudder * 26.0)
	if _is_shell: # it breathes
		_time += delta
		_model.scale = Vector3.ONE * (1.0 + 0.018 * sin(_time * 2.4))


## A burst of light when it calls somebody up.
func flare() -> void:
	Burst.glitter(get_parent(), position + Vector3.UP * (1.7 if _is_shell else 2.3), _color, 1.0)
