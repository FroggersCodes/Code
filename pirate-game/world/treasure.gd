class_name Treasure
extends Node3D
## Where a scroll says to dig: a red X in the ground, and a chest underneath.

signal dug_up(treasure: Treasure)

const DIG_SECONDS := 2.6
const SOIL := Color("94785a")

var scroll: Scroll

var _marker: MeshInstance3D
var _dirt: CPUParticles3D


func _ready() -> void:
	var marker := MeshMaker.new(5)
	marker.use(Surface.DIRT, SOIL).ball(Vector3(0.0, -0.16, 0.0), Vector3(2.5, 0.62, 2.2), 20, 0.09)
	for turn: float in [PI / 4.0, -PI / 4.0]:
		marker.place = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, turn * 0.05), Vector3(0.0, 0.17 + turn * 0.02, 0.0))
		marker.use(Surface.WOOD, Color("a83228")).box(Vector3.ZERO, Vector3(1.9, 0.06, 0.26))
	_marker = marker.add_to(self, "Marker")

	var clod := MeshMaker.new(2)
	clod.use(Surface.DIRT, SOIL).ball(Vector3.ZERO, Vector3.ONE * 0.1, 7, 0.25)
	_dirt = CPUParticles3D.new()
	_dirt.mesh = clod.build()
	_dirt.emitting = false
	_dirt.amount = 40
	_dirt.lifetime = 0.8
	_dirt.direction = Vector3.UP
	_dirt.spread = 30.0
	_dirt.initial_velocity_min = 2.5
	_dirt.initial_velocity_max = 4.5
	_dirt.position.y = 0.2
	add_child(_dirt)

	var spot := Spot.make("Hold to dig", Vector3.UP * 0.4, _open, 2.8)
	spot.hold = DIG_SECONDS
	spot.shovel = true
	spot.held.connect(func(progress: float) -> void:
		_dirt.emitting = progress > 0.0
		_marker.position.y = -0.35 * progress)
	add_child(spot)


func _open() -> void:
	for child in get_children():
		if child is Spot:
			child.queue_free()
	_marker.hide()
	_dirt.emitting = false
	dug_up.emit(self)

	var hole := MeshMaker.new(6)
	hole.use(Surface.DIRT, SOIL).lathe(Vector3(0.0, -0.1, 0.0), PackedVector2Array([Vector2(1.75, 0.0), Vector2(1.45, 0.22), Vector2(1.2, 0.34), Vector2(1.02, 0.3), Vector2(0.85, 0.12)]), 22)
	hole.use(Surface.DIRT, SOIL.darkened(0.55)).lathe(Vector3(0.0, 0.0, 0.0), PackedVector2Array([Vector2(0.9, 0.03), Vector2(0.0, 0.03)]), 22)
	hole.add_to(self, "Hole")
	var chest := MeshMaker.new()
	Riches.chest(chest, 1.9)
	var model := chest.add_to(self, "Chest")
	model.position.y = -0.7
	var you := to_local(get_viewport().get_camera_3d().global_position)
	model.rotation.y = atan2(you.x, you.z) # so you can see the gold
	var rise := create_tween()
	rise.tween_property(model, "position:y", 0.02, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	rise.tween_interval(40.0)
	rise.tween_property(self, "scale", Vector3.ONE * 0.01, 1.0)
	rise.tween_callback(queue_free)
