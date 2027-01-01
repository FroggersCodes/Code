@tool
class_name TotemRail
extends Node3D
## The five places on the railing in front of the wheel, above the treasure shelves. Every totem has a place of its own.

const SIZE := 0.84 # a little smaller up here, so that you can still see over them from the wheel
const SEEN_FROM := 120.0

var _shape: ShipShape
var _shown: Dictionary[Good, MeshInstance3D] = {}


## Moves it to where the railing is on that kind of ship. The holes are part of the ship: see HullMaker.
func fit(type: ShipType) -> void:
	_shape = ShipShape.new(type)
	for good in _shown:
		_shown[good].position = _shape.totem_place(Totems.place_of(good))


func show_totems(totems: Array[Good]) -> void:
	for good: Good in _shown.keys():
		if good not in totems:
			_shown[good].queue_free()
			_shown.erase(good)
	for good in totems:
		if good in _shown or not Totems.is_one(good):
			continue
		var totem := MeshInstance3D.new()
		totem.mesh = Wares.mesh(good)
		totem.visibility_range_end = SEEN_FROM
		totem.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * SIZE), _shape.totem_place(Totems.place_of(good)))
		add_child(totem)
		_shown[good] = totem


## Where a totem stands, in the ship's own space.
func spot_of(totem: Good) -> Vector3:
	return _shape.totem_place(Totems.place_of(totem))


## How far somebody is from it, whichever deck they're on. `feet` is in the ship's own space.
func distance_to(feet: Vector3) -> float:
	var left := _shape.totem_place(0)
	var right := _shape.totem_place(Totems.PLACES - 1)
	return Vector2(clampf(feet.x, left.x, right.x), left.z).distance_to(Vector2(feet.x, feet.z))
