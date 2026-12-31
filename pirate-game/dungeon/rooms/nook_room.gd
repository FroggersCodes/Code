class_name NookRoom
extends Room
## Somebody hid something behind that wall.

var _place := Transform3D.IDENTITY


func _design() -> void:
	Strongbox.draft(2)
	Kit.draft(&"pile1", Room.draw_pile.bind(1))
	var door := plan.doors[0]
	var spot := clearest_spot(-door.at * 0.35, 0.8)
	var to := door.at - spot
	take(spot, 1.0)
	_place = Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), on_floor(spot))


func _fill() -> void:
	add_chest(2, _place)
	add_pile(_place * Vector3(1.6, 0.0, 0.35), 1)


func _share_out(box: Strongbox) -> void:
	super(box)
	if random.randf() < 0.6:
		dungeon.find_good(PEARL)
