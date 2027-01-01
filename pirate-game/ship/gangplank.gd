class_name Gangplank
extends Node3D
## The plank between a moored ship and the pier. You can walk on it.

const WIDE := 0.96
const THICK := 0.07
const ON_PIER := 0.55 # how far it goes past the edge of the pier
const ON_SHIP := 0.16 # and past the side of the ship

var _model := MeshInstance3D.new()
var _body := AnimatableBody3D.new()
var _box := BoxShape3D.new()
var _ship: Ship


func _ready() -> void:
	var plank := MeshMaker.new()
	plank.along = Vector3.BACK
	for i in 3:
		plank.use(Surface.WOOD, Buildings.PLANK.darkened(0.05 * (i % 2))).box(Vector3((i - 1) * WIDE / 3.0, 0.0, 0.0), Vector3(WIDE / 3.0 - 0.012, THICK, 1.0), 0.008)
	plank.along = Vector3.ZERO
	plank.use(Surface.WOOD, Buildings.PLANK.darkened(0.25))
	for i in 5: # so you don't slip
		plank.box(Vector3(0.0, THICK * 0.5 + 0.008, (i - 2) * 0.2), Vector3(WIDE - 0.08, 0.022, 0.03), 0.004)
	_model.mesh = plank.build()
	add_child(_model)
	_body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	shape.shape = _box
	_body.add_child(shape)
	add_child(_body)
	_put_away()


func _exit_tree() -> void:
	if is_instance_valid(_ship):
		_ship.plank_side = 0.0


## Ships that are anchored a little way out don't get one.
func lay(ship: Ship) -> void:
	_ship = ship
	var is_out := ship.visible and ship.moored_at != null and ship.berth < Village.PIER_BERTHS
	if not is_out:
		if visible:
			_put_away()
		ship.plank_side = 0.0
		return
	var rail := ship.gangway()
	var side := signf(rail.x)
	var pier := ship.moored_at
	var on_ship := ship.to_global(rail - Vector3(ON_SHIP * side, 0.0, 0.0))
	var edge := pier.to_local(on_ship)
	edge.x = signf(edge.x) * (Village.PIER_WIDTH * 0.5 - ON_PIER)
	edge.y = Village.PIER_HEIGHT - 0.02
	var on_pier := pier.to_global(edge)
	ship.plank_side = side
	global_position = (on_ship + on_pier) * 0.5
	look_at(on_ship)
	var long := on_ship.distance_to(on_pier)
	_model.scale.z = long
	_model.position.y = THICK * 0.3
	_box.size = Vector3(WIDE, 0.3, long)
	_body.position.y = THICK * 0.8 - 0.15
	if not visible:
		show()
		_body.process_mode = Node.PROCESS_MODE_INHERIT


func _put_away() -> void:
	hide()
	_body.process_mode = Node.PROCESS_MODE_DISABLED # which takes it out of everybody's way
	if is_instance_valid(_ship):
		_ship.plank_side = 0.0
