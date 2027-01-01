@tool
class_name Lagoon
extends Sight
## Giant clams in the shallows of a bay. Wade in and open them for pearls.

@export var pearl: Good
@export var clams := 6
## How far out to look for shallow water, compared to the size of the island.
@export var reach := 0.6


func _build() -> void:
	var placed := 0
	for attempt in 400:
		if placed >= clams:
			return
		var spot := Vector3(_model.random.randf_range(-1.0, 1.0), 0.0, _model.random.randf_range(-1.0, 1.0)) * island.radius * reach
		var height := _ground(spot.x, spot.z) + position.y
		if height > -0.35 or height < -0.85:
			continue
		var where := Vector3(spot.x, height - position.y, spot.z)
		if get_children().any(func(other: Node3D) -> bool: return other.position.distance_to(where) < 9.0):
			continue
		_hide_find(Find.Look.CLAM, where, spot.x, pearl)
		placed += 1
