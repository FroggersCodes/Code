class_name Totem
extends Breakable
## Skulls on a stake that keep calling skeletons out of the ground. Smash it to make it stop.

const HEALTH := 62.0

var _model := Node3D.new()
var _fire: Fire
var _shudder := 0.0


static func make(where: Vector3, turned: float) -> Totem:
	var totem := Totem.new()
	totem.position = where
	totem.rotation.y = turned
	return totem


func _init() -> void:
	health = HEALTH
	middle = Vector3.UP * 1.2
	radius = 0.5


func _ready() -> void:
	super()
	add_box(Vector3(0.7, 2.6, 0.7))
	_model.add_child(Kit.part(&"totem", Props.totem))
	add_child(_model)
	_fire = Fire.new()
	_fire.color = SkeletonMaker.EYES[4]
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
		Burst.glitter(get_parent(), here + Vector3.UP * 1.6, _fire.color, 1.6)
		_model.hide())


func _process(delta: float) -> void:
	_shudder = move_toward(_shudder, 0.0, delta * 3.0)
	_model.rotation.z = 0.09 * _shudder * sin(_shudder * 30.0)
	_model.rotation.x = 0.06 * _shudder * cos(_shudder * 26.0)


## A burst of light when it calls somebody up.
func flare() -> void:
	Burst.glitter(get_parent(), position + Vector3.UP * 2.3, _fire.color, 1.0)
