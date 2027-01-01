@tool
class_name Shelves
extends Node3D
## The rack below the back deck where your treasure goes. Whatever you've got is there for everyone to see.

const LEVEL := 0.58 # metres from one shelf to the next
const FOOT := 0.1
const BOARD := 0.04
const CHEST := 0.8 # big things are a little smaller on a shelf, so there's some air around them
const IDOL := 0.74
const SEEN_FROM := 70.0

var _shape: ShipShape
var _things: Array[MeshInstance3D] = []
var _frame := MeshInstance3D.new()
var _lamp := OmniLight3D.new()

static var _frames: Dictionary[Vector3, ArrayMesh] = {}


func _ready() -> void:
	_frame.name = "Frame"
	_frame.visibility_range_end = 150.0
	add_child(_frame)
	_lamp.light_color = Color("ffc476")
	_lamp.omni_range = 3.6
	_lamp.visible = false
	add_child(_lamp)


func _process(_delta: float) -> void:
	_lamp.visible = Weather.darkness > 0.02
	_lamp.light_energy = 1.1 * Weather.darkness


## Builds a rack that fits that kind of ship.
func fit(type: ShipType) -> void:
	_shape = ShipShape.new(type)
	var rack := _shape.rack()
	var places := _shape.rack_places()
	position = Vector3(rack.get_center().x, _shape.deck_y(ShipShape.STERN_DECK), rack.get_center().y)
	rotation.y = PI # so that it faces the bow
	var key := Vector3(rack.size.x, places.x, places.y)
	if key not in _frames:
		_frames[key] = _draw_frame(rack.size, places)
	_frame.mesh = _frames[key]
	_lamp.position = Vector3(0.0, FOOT + places.y * LEVEL + 0.3, ShipShape.RACK_DEEP * 0.5 + 0.35)
	show_things([] as Array[Prize])


## What's on them, from the top left.
func show_things(prizes: Array[Prize]) -> void:
	var places := _shape.rack_places()
	while _things.size() > mini(prizes.size(), places.x * places.y):
		_things.pop_back().queue_free()
	for i in mini(prizes.size(), places.x * places.y):
		var prize := prizes[i]
		if i == _things.size():
			var thing := MeshInstance3D.new()
			thing.visibility_range_end = SEEN_FROM
			_things.append(thing)
			add_child(thing)
		var mesh := Wares.mesh(prize.good, prize.count, true)
		if _things[i].mesh == mesh:
			continue
		_things[i].mesh = mesh
		var size := CHEST if prize.good.look == Good.Look.CHEST else IDOL if prize.good.look == Good.Look.IDOL else 1.0
		var turn := Basis(Vector3.UP, 0.09 * sin(i * 5.1 + prize.worth))
		_things[i].transform = Transform3D(turn.scaled(Vector3.ONE * size), place_of(i))


## Where the thing with that number stands, in the rack's own space.
func place_of(i: int) -> Vector3:
	var places := _shape.rack_places()
	var wide := _shape.rack().size.x
	@warning_ignore("integer_division")
	var level := places.y - 1 - i / places.x
	return Vector3(((i % places.x + 0.5) / places.x - 0.5) * wide, FOOT + BOARD * 0.5 + level * LEVEL, 0.01)


## How far somebody is from the front of it. `feet` is in the ship's own space.
func distance_to(feet: Vector3) -> float:
	var rack := _shape.rack()
	var closest := Vector2(clampf(feet.x, rack.position.x, rack.end.x), rack.position.y)
	return closest.distance_to(Vector2(feet.x, feet.z)) + absf(feet.y - position.y)


# --- The woodwork ---------------------------------------------------------------------

static func _draw_frame(size: Vector2, places: Vector2i) -> ArrayMesh:
	const WOOD := Color("7a5230")
	const DARK := Color("5a3b22")
	var model := MeshMaker.new(places.x)
	var high := FOOT + places.y * LEVEL
	var front := size.y * 0.5
	# Boards up the back.
	var boards := roundi(size.x / 0.2)
	for i in boards:
		model.light = 0.72
		model.use(Surface.WOOD, DARK.lightened(0.05 * (i * 7 % 3))).box(Vector3(((i + 0.5) / boards - 0.5) * size.x, high * 0.5, -front + 0.012), Vector3(size.x / boards - 0.005, high, 0.024), 0.003)
	model.light = 1.0
	for i in places.y + 1:
		var y := FOOT + i * LEVEL
		model.along = Vector3.RIGHT
		for j in 2: # two planks deep
			model.use(Surface.WOOD, WOOD.lightened(0.04 * ((i + j) % 2))).box(Vector3(0.0, y, (j - 0.5) * size.y * 0.5), Vector3(size.x + (0.06 if i == places.y else 0.0), BOARD, size.y * 0.5 - 0.004), 0.006)
		if i < places.y: # a rail, so nothing slides off in a storm
			model.use(Surface.POLISHED, Color("b98c46")).spar(Vector3(-size.x * 0.5, y + 0.095, front - 0.014), Vector3(size.x * 0.5, y + 0.095, front - 0.014), 0.009, 0.009, 8)
		model.along = Vector3.ZERO
	for i in places.x + 1:
		var x := (float(i) / places.x - 0.5) * (size.x - 0.045)
		var is_end := i == 0 or i == places.x
		model.use(Surface.WOOD, WOOD.darkened(0.08))
		model.box(Vector3(x, high * 0.5, front - 0.022), Vector3(0.055 if is_end else 0.038, high, 0.045), 0.008)
		if is_end: # closed at the sides
			model.use(Surface.WOOD, DARK).box(Vector3(x, high * 0.5, 0.0), Vector3(0.026, high, size.y - 0.03), 0.004)
			model.use(Surface.WOOD, WOOD.lightened(0.1)).ball(Vector3(x, high + 0.06, front - 0.022), Vector3(0.075, 0.085, 0.075), 12)
		for level in places.y: # brass where the rails go in
			model.use(Surface.POLISHED, Color("b98c46")).box(Vector3(x, FOOT + level * LEVEL + 0.095, front + 0.002), Vector3(0.034, 0.034, 0.01), 0.003)
	# A board along the top of the wall behind it, with a ring bolt at each end.
	model.use(Surface.WOOD, WOOD.darkened(0.16)).box(Vector3(0.0, FOOT * 0.5, front - 0.05), Vector3(size.x, FOOT, 0.03), 0.004)
	return model.build()
