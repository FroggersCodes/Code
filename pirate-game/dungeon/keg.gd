class_name Keg
extends Breakable
## A barrel of gunpowder. Hit it or shoot it and you've got a moment to get away. Its fuse only gets lit once
## the whole dungeon knows about it, so that it goes off at the same moment for everyone.
## Under the sea it's a pufferfish, which goes off just as well.

signal blew(keg: Keg)

const RADIUS := 3.6
const FUSE := 0.65

var _fuse := 0.0
var _sparks: Fire
var _is_fish := false
var _body: MeshInstance3D
var _time := 0.0


static func make(where: Vector3, is_fish := false) -> Keg:
	var keg := Keg.new()
	keg._is_fish = is_fish
	keg.position = where
	return keg


func _init() -> void:
	health = 1.0
	middle = Vector3.UP * 0.5
	radius = 0.4


func _ready() -> void:
	super()
	add_box(Vector3(0.66, 1.0, 0.66))
	_body = Kit.part(&"puffer", DrownedProps.puffer) if _is_fish else Kit.part(&"powder_barrel", Props.powder_barrel)
	add_child(_body)
	if _is_fish:
		middle = Vector3.UP * 0.75
		_time = position.x * 3.0 + position.z
		_body.rotation.y = position.x * 5.0
		_swim(0.0)
	set_process(_is_fish)


func smash() -> void:
	if not is_broken:
		broken.emit()


## Lights the fuse. They don't all burn as fast, but each one's the same for everybody.
func light() -> void:
	if is_broken:
		return
	is_broken = true
	_fuse = FUSE * lerpf(0.7, 1.1, fposmod(position.x * 7.3 + position.z * 3.1, 1.0))
	set_process(true)
	if _is_fish:
		Burst.bubbles(self, Vector3.UP * 0.8, Vector3.UP, 0.4, 12)
		return
	_sparks = Fire.new()
	_sparks.size = 0.35
	_sparks.has_light = false
	_sparks.position = Vector3(0.17, 1.05, 0.03)
	add_child(_sparks)


## It bobs about, and once it's angry it gets bigger and bigger.
func _swim(delta: float) -> void:
	_time += delta
	_body.position.y = 0.78 + 0.1 * sin(_time * 1.3)
	if is_broken:
		_body.scale = Vector3.ONE * lerpf(2.1, 1.0, clampf(_fuse / FUSE, 0.0, 1.0)) * (1.0 + 0.05 * sin(_time * 60.0))
	else:
		_body.rotation.y += delta * 0.5 * sin(_time * 0.37)
		_body.rotation.z = 0.08 * sin(_time * 1.9)


func _process(delta: float) -> void:
	if _is_fish:
		_swim(delta)
	if not is_broken:
		return
	_fuse -= delta
	if _fuse <= 0.0:
		set_process(false)
		collision_layer = 0
		blew.emit(self)
		queue_free()
