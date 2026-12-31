class_name Keg
extends Breakable
## A barrel of gunpowder. Hit it or shoot it and you've got a moment to get away.

signal blew(keg: Keg)

const RADIUS := 3.6
const FUSE := 0.65

var _fuse := 0.0
var _sparks: Fire


static func make(where: Vector3) -> Keg:
	var keg := Keg.new()
	keg.position = where
	return keg


func _init() -> void:
	health = 1.0
	middle = Vector3.UP * 0.5
	radius = 0.4


func _ready() -> void:
	super()
	add_box(Vector3(0.66, 1.0, 0.66))
	add_child(Kit.part(&"powder_barrel", Props.powder_barrel))
	set_process(false)


## Lights the fuse. A blast close by sets it off sooner.
func smash() -> void:
	if is_broken:
		return
	is_broken = true
	broken.emit()
	_fuse = FUSE * randf_range(0.7, 1.1)
	_sparks = Fire.new()
	_sparks.size = 0.35
	_sparks.has_light = false
	_sparks.position = Vector3(0.17, 1.05, 0.03)
	add_child(_sparks)
	set_process(true)


func _process(delta: float) -> void:
	_fuse -= delta
	if _fuse <= 0.0:
		set_process(false)
		collision_layer = 0
		blew.emit(self)
		queue_free()
