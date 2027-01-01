class_name PracticeBarrel
extends Node3D
## A barrel with a flag in it, floating off the pier, for learning to shoot at.

signal smashed

const BIG := 1.9 # metres from the middle that still counts as a hit

var ocean: Ocean
var _time := 0.0


func _ready() -> void:
	var shape := MeshMaker.new()
	Buildings.barrel(shape, Vector3.ZERO, 1.5, Color("8a5a34"))
	shape.place = Transform3D.IDENTITY
	shape.use(Surface.WOOD, Color("6b4a2e")).spar(Vector3(0.0, 1.5, 0.0), Vector3(0.0, 4.2, 0.0), 0.05, 0.035)
	shape.use(Surface.CLOTH, Color("c23b2e"))
	for row in 2: # two red stripes and a white one between them
		shape.box(Vector3(0.0, 3.98 - row * 0.62, 0.62), Vector3(0.02, 0.3, 1.15), 0.0)
	shape.use(Surface.CLOTH, Color("f1e6cf")).box(Vector3(0.0, 3.67, 0.62), Vector3(0.02, 0.3, 1.15), 0.0)
	var model := MeshInstance3D.new()
	model.mesh = shape.build()
	model.position.y = -0.8
	add_child(model)


func _process(delta: float) -> void:
	_time += delta
	if ocean:
		position.y = ocean.height_at(position)
	rotation = Vector3(0.12 * sin(_time * 1.3), rotation.y + delta * 0.12, 0.1 * sin(_time * 1.7 + 1.0))


func is_hit_by(where: Vector3) -> bool:
	return where.distance_to(global_position + Vector3.UP * 0.5) < BIG


func smash() -> void:
	Burst.splinters(get_parent(), global_position + Vector3.UP * 0.6, Vector3.UP)
	Burst.splash(get_parent(), global_position)
	smashed.emit()
	queue_free()
