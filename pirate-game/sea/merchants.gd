class_name Merchants
extends Node3D
## Runs the merchant ships that trade between the villages.

signal hailed(ship: MerchantShip)
signal called_for_help(ship: MerchantShip)
signal sunk(ship: MerchantShip)

const PAINTS: Array[Color] = [Color("2f6f8f"), Color("3f7a4a"), Color("8a4a7a"), Color("b0803a")]
const CLOTHS: Array[Color] = [Color("e8dcc0"), Color("d8c49a"), Color("c9d7dd"), Color("e6c0a8")]
const SECONDS_UNTIL_BACK := 90.0

@export var ship_scene: PackedScene
@export var crate_scene: PackedScene
@export var types: Array[ShipType] = []
@export var count := 3

var _ships: Array[MerchantShip] = []
var _lost: Dictionary[MerchantShip, float] = {} # seconds until a sunk ship is replaced
var _weather: Weather


func set_up(world: World, weather: Weather) -> void:
	_weather = weather
	var villages := get_tree().get_nodes_in_group("villages")
	for i in count:
		var ship: MerchantShip = ship_scene.instantiate()
		ship.type = types[i % types.size()]
		ship.hull_color = PAINTS[i % PAINTS.size()]
		ship.sail_color = CLOTHS[i % CLOTHS.size()]
		ship.flag = PAINTS[i % PAINTS.size()].lightened(0.15)
		ship.from_village = villages[i % villages.size()]
		ship.to_village = villages[(i + 1) % villages.size()]
		add_child(ship)
		# Start them part of the way there.
		var from := MerchantShip.roads(ship.from_village)
		var to := MerchantShip.roads(ship.to_village)
		var where := from.lerp(to, 0.35)
		for step in 20:
			if world.is_open_sea(where, 14.0):
				break
			where = from.lerp(to, 0.35 - step * 0.017)
		ship.place(where, atan2(from.x - to.x, from.z - to.z))
		ship.hailed.connect(func() -> void: hailed.emit(ship))
		ship.called_for_help.connect(func() -> void: called_for_help.emit(ship))
		_ships.append(ship)


## Every ship, even one that's going down.
func everyone() -> Array[MerchantShip]:
	return _ships


## The ones still afloat.
func ships() -> Array[Ship]:
	var afloat: Array[Ship] = []
	afloat.assign(_ships.filter(func(ship: MerchantShip) -> bool: return ship.hull > 0.0))
	return afloat


## `player_ship` is null when there's nobody to wave at. `eyes` is where everyone's looking from.
func update(player_ship: Ship, eyes: PackedVector3Array, skeletons: SkeletonFleet, battle: Battle, flotsam: Flotsam, world: World, ocean: Ocean, delta: float) -> void:
	for ship in _ships:
		if ship.hull <= 0.0:
			_go_down(ship, eyes, flotsam, delta)
		else:
			ship.wave_at(player_ship, delta)
			if not ship.is_copy:
				ship.wind_help = (MerchantShip.RUN if ship.hunter else MerchantShip.PACE) * _weather.push(ship)
				ship.think(skeletons.hunter(ship), world, battle, delta)
				for other in ships():
					if other != ship:
						Ship.push_apart(ship, other)
		ship.float_on(ocean, delta)


## Does what the host says about a ship. `is_news` is true the first time you hear about it.
func follow(ship: MerchantShip, chased_by: Ship, is_news: bool) -> void:
	if ship.hull > 0.0:
		_lost.erase(ship)
		ship.show()
	elif is_news:
		_lost[ship] = SECONDS_UNTIL_BACK
		ship.hide()
	ship.notice(chased_by if ship.hull > 0.0 else null, is_news)


## Sinks, spills its cargo, and comes back later from a village as a new ship.
func _go_down(ship: MerchantShip, eyes: PackedVector3Array, flotsam: Flotsam, delta: float) -> void:
	if ship not in _lost:
		_lost[ship] = SECONDS_UNTIL_BACK
		sunk.emit(ship)
		for i in 3:
			flotsam.drop(crate_scene.instantiate(), ship.position + Vector3.RIGHT.rotated(Vector3.UP, i * 2.1) * 8.0)
	_lost[ship] -= delta
	ship.sink(delta)
	ship.visible = ship.visible and not ship.is_under_water()
	if _lost[ship] <= 0.0 and not ship.is_copy:
		_lost.erase(ship)
		var villages := get_tree().get_nodes_in_group("villages")
		var away := func(village: Village) -> float: # from whoever's closest to it
			var closest := INF
			for eye in eyes:
				closest = minf(closest, village.global_position.distance_to(eye))
			return closest
		villages.sort_custom(func(a: Village, b: Village) -> bool: return away.call(a) > away.call(b))
		ship.from_village = villages[0] # the furthest one, so you don't see it appear
		ship.to_village = villages[1]
		ship.place(MerchantShip.roads(ship.from_village), ship.from_village.berth_heading())
		ship.hunter = null
		ship.show()
