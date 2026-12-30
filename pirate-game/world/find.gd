@tool
class_name Find
extends Node3D
## Something you can pick up on land. It comes back after a while.

signal wanted(find: Find) # you pressed E

enum Look { CHEST, CRATE, BOTTLE, CLAM, IDOL, GEM }

@export var look := Look.CRATE
@export_group("What's inside")
@export var good: Good
@export var gold_min := 0
@export var gold_max := 0
@export var has_scroll := false
@export_group("")
@export var minutes_until_back := 10.0

var spot: Spot

var _prompts: Dictionary[Look, String] = {
	Look.CHEST: "Open the chest", Look.CRATE: "Search the crate", Look.BOTTLE: "Read the message in the bottle",
	Look.CLAM: "Open the clam", Look.IDOL: "Take the idol", Look.GEM: "Dig out the ruby",
}


func _ready() -> void:
	add_to_group("finds")
	var model := MeshMaker.new(int(position.x * 7.0 + position.z))
	match look:
		Look.CHEST: Riches.chest(model)
		Look.CRATE:
			Buildings.crate(model, Vector3(0.0, 0.42, 0.0), 0.85)
			Buildings.crate(model, Vector3(0.8, 0.29, 0.35), 0.6, 0.4)
		Look.BOTTLE:
			model.place = Transform3D(Basis(Vector3.BACK, 1.35), Vector3(0.2, 0.1, 0.0))
			Riches.bottle(model)
		Look.CLAM: Riches.clam(model)
		Look.IDOL: Riches.idol(model)
		Look.GEM: Riches.crystals(model)
	model.add_to(self, "Model")
	spot = Spot.make(_prompts[look], Vector3.UP * 0.4, wanted.emit.bind(self), 3.0)
	add_child(spot)


## Takes it away for a while.
func vanish() -> void:
	hide()
	if minutes_until_back > 0.0:
		get_tree().create_timer(minutes_until_back * 60.0, false).timeout.connect(show)

