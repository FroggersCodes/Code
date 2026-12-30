class_name Loot
extends Node3D
## Something floating in the sea that's worth grabbing. To invent new loot, duplicate one of
## the scenes in this folder and change these numbers in the Inspector.

@export var gold_min := 0
@export var gold_max := 0
## Hull repaired when you pick it up.
@export var repair := 0.0
## One of these goes in your hold.
@export var goods: Array[Good] = []
## A message in a bottle, with a treasure map inside.
@export var has_scroll := false

var good: Good # the one that's in this crate

@onready var _beam: MeshInstance3D = $Beam


func _ready() -> void:
	if goods:
		good = goods.pick_random()
	rotation.y = randf() * TAU
	_beam.scale.y = 0.1
	create_tween().tween_property(_beam, "scale:y", 26.0, 1.5)


func float_on(ocean: Ocean, delta: float) -> void:
	position.y = ocean.height_at(position)
	rotation.y += delta * 0.25


## Hops onto the ship, then disappears.
func fly_to(target: Vector3) -> void:
	_beam.hide()
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position", target, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "scale", Vector3.ONE * 0.05, 0.45).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)
