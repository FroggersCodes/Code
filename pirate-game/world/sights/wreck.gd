@tool
class_name Wreck
extends Sight
## A big old ship thrown up on the beach. A plank leads up to the deck.

@export var type: ShipType
@export var inside: Good
@export var shot: Supply
@export var shot_count := 10

const TILT := Basis(Vector3(0.0, 0.0, 1.0), 0.3)

## Both ends of the plank that leads up to the deck.
var plank_foot := Vector3.ZERO
var plank_top := Vector3.ZERO


func _build() -> void:
	var ship := ShipModel.new()
	_add(ship, "Hull")
	ship.build(type, Color.WHITE, Color("8d8a7a"), 0, ShipPaint.Style.WRECKED)
	ship.set_sails(0.85)
	var pose := Transform3D(TILT * Basis(Vector3.RIGHT, -0.03), Vector3(0.0, _ground(0.0, 0.0) - 0.3, 0.0))
	ship.transform = pose
	_solid(ship.get_node("Hull").mesh.create_trimesh_shape(), pose)

	# The low side is on the left. Lay a plank from the sand to a gap in the rail.
	var rail := pose * Vector3(-type.beam * 0.5, type.deck_height + ShipModel.RAIL_HEIGHT + 0.22, 1.0)
	var foot := Vector3(rail.x - 5.0, 0.0, rail.z + 1.0)
	foot.y = _ground(foot.x, foot.z) - 0.1
	var over := rail + (rail - foot).normalized() * 0.5
	_model.place = Transform3D(Basis.looking_at(over - foot), (foot + over) * 0.5)
	for x: float in [-0.44, 0.0, 0.44]:
		_model.use(Surface.WOOD, Buildings.GREY_WOOD.darkened(0.08 * absf(x) * 3.0)).box(Vector3(x, -0.05, x * 0.3), Vector3(0.42, 0.1, foot.distance_to(over)))
	for i in 6: # to get a grip
		_model.use(Surface.WOOD, Buildings.TIMBER).box(Vector3(0.0, 0.02, (i / 5.0 - 0.5) * (foot.distance_to(over) - 1.0)), Vector3(1.3, 0.05, 0.1))
	_model.place = Transform3D.IDENTITY
	_solid_ramp(foot + Vector3.UP * 0.1, over + Vector3.UP * 0.1, 1.3, 0.2) # clear of the rail
	plank_foot = foot
	plank_top = over

	var chest := _hide_find(Find.Look.CHEST, pose * Vector3(-1.2, type.deck_height, -2.5))
	chest.transform.basis = TILT * Basis(Vector3.UP, PI * 0.5)
	chest.gold_min = 25
	chest.gold_max = 60
	for i in 2:
		var spot := Vector3(-type.beam * 0.5 - 4.0 - i * 3.0, 0.0, -6.0 + i * 13.0)
		spot.y = _ground(spot.x, spot.z)
		_hide_find(Find.Look.CRATE, spot, i * 1.3).good = inside
	var pile := _hide_find(Find.Look.SHOT, Vector3(-type.beam * 0.5 - 3.6, 0.0, -2.0), 0.4)
	pile.position.y = _ground(pile.position.x, pile.position.z)
	pile.supply = shot
	pile.supply_count = shot_count
	for i in 9: # broken planks and barrels in the sand
		var spot := Vector3(_model.random.randf_range(-11.0, 11.0), 0.0, _model.random.randf_range(-16.0, 16.0))
		if absf(spot.x) < type.beam * 0.7:
			continue
		spot.y = _ground(spot.x, spot.z)
		_model.place = Transform3D(Basis(Vector3.UP, i * 1.9) * Basis(Vector3.RIGHT, 0.15), spot)
		if i % 3 == 0:
			Buildings.barrel(_model, Vector3(0.0, -0.3, 0.0))
		else:
			_model.use(Surface.WOOD, Buildings.GREY_WOOD.darkened(0.2)).box(Vector3.ZERO, Vector3(0.35, 0.1, _model.random.randf_range(1.5, 3.2)))
	_model.place = Transform3D.IDENTITY
	for z: float in [-9.0, 0.0, 9.0]:
		var under := transform * Vector3(0.0, 0.0, z)
		island.keep_clear(under.x, under.z, 7.0)
