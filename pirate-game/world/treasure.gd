class_name Treasure
extends Node3D
## Where a scroll says to dig: a red X in the ground, and a chest underneath. There's a skull
## on a stake for each threat level.

signal disturbed(treasure: Treasure) # you've woken its guardians
signal dug_up(treasure: Treasure)

const DIG_SECONDS := 2.6
const WAKES_THEM := 0.3 # how far you get before the guardians notice, from 0 to 1
const SOIL := Color("94785a")

var scroll: Scroll
## True once you've beaten everyone who's guarding it.
var is_safe := false:
	set(value):
		is_safe = value
		_spot.enabled = true
		_spot.prompt = "Hold to dig" if is_safe else "Hold to dig (threat level %d)" % scroll.level

var _marker: MeshInstance3D
var _dirt: CPUParticles3D
var _spot: Spot


func _ready() -> void:
	add_to_group("treasures")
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

	_spot = Spot.make("", Vector3.UP * 0.4, _open, 2.8)
	_spot.hold = DIG_SECONDS
	_spot.shovel = true
	_spot.held.connect(_on_held)
	add_child(_spot)
	is_safe = false
	_put_up_skulls()


func _on_held(progress: float) -> void:
	_dirt.emitting = progress > 0.0
	_marker.position.y = -0.35 * progress
	if progress >= WAKES_THEM and not is_safe:
		_dirt.emitting = false
		_spot.enabled = false
		disturbed.emit(self)


## The guardians have gone back to sleep, so it all starts again.
func rest_again() -> void:
	is_safe = false
	_marker.position.y = 0.0


func _put_up_skulls() -> void:
	var stakes := MeshMaker.new(scroll.level)
	for i in scroll.level:
		var angle := (i - (scroll.level - 1) * 0.5) * 0.62
		var high := 0.75 + 0.22 * fposmod(i * 0.618, 1.0)
		var foot := Vector3(sin(angle), 0.0, -cos(angle)) * 1.75
		var top := foot + Vector3(0.05 * sin(i * 3.0), high, 0.06 * cos(i * 5.0))
		stakes.use(Surface.WOOD, Color("6b5540")).spar(foot + Vector3.DOWN * 0.3, top, 0.035, 0.024, 7)
		stakes.place = Transform3D(Basis(Vector3.UP, PI - angle + 0.35 * sin(i * 2.0)) * Basis(Vector3.RIGHT, 0.12), top + Vector3.UP * 0.07)
		Bones.skull(stakes, 0.24, Bones.OLD_BONE, 0.6)
		Bones.eyes(stakes, 0.24, Threat.color(scroll.level))
		stakes.place = Transform3D.IDENTITY
	stakes.add_to(self, "Skulls")


func _open() -> void:
	_spot.queue_free()
	_marker.hide()
	_dirt.emitting = false
	dug_up.emit(self)

	var hole := MeshMaker.new(6)
	hole.use(Surface.DIRT, SOIL).lathe(Vector3(0.0, -0.1, 0.0), PackedVector2Array([Vector2(1.75, 0.0), Vector2(1.45, 0.22), Vector2(1.2, 0.34), Vector2(1.02, 0.3), Vector2(0.85, 0.12)]), 22)
	hole.use(Surface.DIRT, SOIL.darkened(0.55)).lathe(Vector3(0.0, 0.0, 0.0), PackedVector2Array([Vector2(0.9, 0.03), Vector2(0.0, 0.03)]), 22)
	hole.add_to(self, "Hole")
	var chest := MeshMaker.new()
	Riches.chest(chest, 1.9, scroll.level)
	var model := chest.add_to(self, "Chest")
	model.position.y = -0.7
	var you := to_local(get_viewport().get_camera_3d().global_position)
	model.rotation.y = atan2(you.x, you.z) # so you can see the gold
	var rise := create_tween()
	rise.tween_property(model, "position:y", 0.02, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	rise.parallel().tween_callback(func() -> void: Burst.coins(get_parent(), position + Vector3.UP * 0.6, 10 * scroll.level)).set_delay(0.35)
	rise.tween_interval(40.0)
	rise.tween_property(self, "scale", Vector3.ONE * 0.01, 1.0)
	rise.tween_callback(queue_free)
