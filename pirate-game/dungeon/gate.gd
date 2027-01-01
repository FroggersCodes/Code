class_name Gate
extends StaticBody3D
## Iron bars that drop across a doorway. They come down with a crash when there's a fight, and go
## up again when it's over. Under the sea they're bronze.

signal made_noise(title: String, where: Vector3, pitch: float)

const HIGH := 4.0
const WIDE := 3.7
const SECONDS_UP := 1.7

var is_shut := false

var _bars: MeshInstance3D
var _shape := CollisionShape3D.new()
var _slide: Tween

static var _mesh: ArrayMesh


func _init(is_drowned := false) -> void:
	if is_drowned:
		_bars = Kit.part(&"sea_bars", DrownedProps.bars)
	else:
		if not _mesh:
			_mesh = _draw()
		_bars = MeshInstance3D.new()
		_bars.mesh = _mesh
	_bars.position.y = HIGH
	add_child(_bars)
	var box := BoxShape3D.new()
	box.size = Vector3(WIDE, HIGH, 0.35)
	_shape.shape = box
	_shape.position.y = HIGH * 0.5
	_shape.disabled = true
	add_child(_shape)


static func _draw() -> ArrayMesh:
	var model := MeshMaker.new(3)
	for i in 10:
		var x := (i - 4.5) * 0.375
		model.use(Surface.IRON, Fittings.IRON.lightened(0.04 * (i % 2)))
		model.box(Vector3(x, HIGH * 0.5 + 0.12, 0.0), Vector3(0.085, HIGH - 0.24, 0.05), 0.008)
		model.spar(Vector3(x, 0.26, 0.0), Vector3(x, 0.0, 0.0), 0.06, 0.004, 4)
	for y: float in [0.55, 1.45, 2.35, 3.25]:
		model.use(Surface.IRON, Fittings.IRON)
		model.box(Vector3(0.0, y, 0.045), Vector3(WIDE, 0.11, 0.045), 0.008)
		model.use(Surface.IRON, Fittings.RUST)
		for i in 10:
			model.ball(Vector3((i - 4.5) * 0.375, y, 0.075), Vector3(0.055, 0.055, 0.04), 6)
	return model.build()


func shut(is_quiet := false) -> void:
	if is_shut:
		return
	is_shut = true
	_shape.set_deferred("disabled", false)
	if is_quiet: # it was like that when you got here
		_bars.position.y = 0.0
		return
	_start().tween_property(_bars, "position:y", 0.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_slide.tween_callback(func() -> void:
		made_noise.emit("clang", global_position + Vector3.UP, 0.9)
		for x: float in [-1.2, 0.0, 1.2]:
			Burst.dust(self, Vector3(x, 0.1, 0.0), Color("7d7264"), 0.35))
	_slide.tween_property(_bars, "position:y", 0.07, 0.06)
	_slide.tween_property(_bars, "position:y", 0.0, 0.07)


func lift(is_quiet := false) -> void:
	if not is_shut:
		return
	is_shut = false
	if is_quiet:
		_shape.set_deferred("disabled", true)
		_bars.position.y = HIGH
		return
	made_noise.emit("chains", global_position + Vector3.UP * 2.0, 1.0)
	_start().tween_property(_bars, "position:y", HIGH, SECONDS_UP).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_slide.parallel().tween_callback(func() -> void: _shape.disabled = true).set_delay(SECONDS_UP * 0.55)


func _start() -> Tween:
	if _slide:
		_slide.kill()
	_slide = create_tween()
	return _slide
