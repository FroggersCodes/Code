class_name Gangplank
extends MeshInstance3D
## The plank between a moored ship and the pier.


func _ready() -> void:
	var plank := MeshMaker.new()
	for x: float in [-0.22, 0.22]:
		plank.use(Surface.WOOD, Buildings.PLANK).box(Vector3(x, 0.0, 0.0), Vector3(0.42, 0.07, 1.0), 0.008)
	mesh = plank.build()
	hide()


## Ships that are anchored a little way out don't get one.
func lay(ship: Ship) -> void:
	visible = ship.visible and ship.moored_at != null and ship.berth < Village.PIER_BERTHS
	if not visible:
		return
	var rail := ship.gangway()
	var on_ship := ship.to_global(rail + Vector3(0.1 * signf(rail.x), ShipModel.RAIL_HEIGHT + 0.04, 0.0))
	var on_pier := ship.moored_at.arrival(ship.type, ship.berth)
	on_pier += (on_ship - on_pier).slide(Vector3.UP).normalized() * 1.2
	position = (on_ship + on_pier) * 0.5
	look_at(on_ship)
	scale = Vector3(1.0, 1.0, on_ship.distance_to(on_pier))
