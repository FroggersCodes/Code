class_name SkeletonFleet
extends Node3D
## Runs the skeleton ships. Every SkeletonPatrol under this node gets one.

signal noticed_you(ship: SkeletonShip)
signal sunk(ship: SkeletonShip)
signal rose(ship: SkeletonShip) # it's coming up out of the sea
signal stopped(ship: SkeletonShip) # she can't fight any more, but she hasn't sunk yet
signal went_under(ship: SkeletonShip) # it's going back down by itself

const SAFE_WATER := 230.0 # they don't dare come this close to a village
const OUT_OF_SIGHT := 400.0 # how far away you have to be for a new ship to turn up
const RISES_AWAY := 170.0 # a ship from the deep likes to come up about this far from you
const DAWN := 5.6
const KEEP_AWAY := 420.0

@export var ship_scene: PackedScene
@export var chest_scene: PackedScene
@export var crate_scene: PackedScene
@export var skull: Good
@export var scroll_scene: PackedScene
## Bits of ship you can use to mend your own. Bigger ships leave more.
@export var wreckage: Array[PackedScene] = []

## Asks whether anybody still needs the scroll to a dungeon.
var is_wanted := func(_delve: Delve) -> bool: return true
## Asks whether a part of the story is going on.
var is_going_on := func(_part: StringName) -> bool: return false
## Asks whether you do.
var is_needed := func(_delve: Delve) -> bool: return true

var _ships: Array[SkeletonShip] = []
var _weather: Weather
var _waiting: Dictionary[SkeletonPatrol, float] = {} # seconds until a sunk ship is back


func set_up(world: World, weather: Weather) -> void:
	_weather = weather
	for patrol: SkeletonPatrol in get_children():
		var ship: SkeletonShip = ship_scene.instantiate()
		ship.type = patrol.type
		ship.patrol = patrol
		add_child(ship)
		ship.place(patrol.random_spot(world), randf() * TAU)
		if patrol.rises_at_midnight or patrol.part != &"":
			ship.hide()
			_waiting[patrol] = 0.0
		ship.noticed_you.connect(func() -> void: noticed_you.emit(ship))
		_ships.append(ship)


## Every ship, even the ones at the bottom of the sea.
func everyone() -> Array[SkeletonShip]:
	return _ships


## The ships that are still afloat.
func ships() -> Array[Ship]:
	var afloat: Array[Ship] = []
	for ship in _ships:
		if ship.is_afloat():
			afloat.append(ship)
	return afloat


## The closest skeleton ship that's after someone, or null.
func hunter(prey: Ship) -> SkeletonShip:
	var closest: SkeletonShip = null
	for ship: SkeletonShip in ships():
		if ship.mood == SkeletonShip.Mood.HUNT and ship.prey == prey and (closest == null
				or ship.distance_to(prey.position) < closest.distance_to(prey.position)):
			closest = ship
	return closest


## `targets` is every ship they're allowed to go after, and `eyes` is where everyone's looking from.
func update(targets: Array[Ship], eyes: PackedVector3Array, world: World, ocean: Ocean, battle: Battle, flotsam: Flotsam, delta: float) -> void:
	targets = targets.filter(_is_out_at_sea)
	var left_alone := targets.filter(_is_far_from_the_kittiwake)
	for ship in _ships:
		if not ship.visible:
			_waiting[ship.patrol] = _waiting.get(ship.patrol, 0.0) - delta
			if not ship.is_copy and _waiting[ship.patrol] <= 0.0 and _is_time_for(ship.patrol):
				if ship.patrol.rises_at_midnight:
					_raise(ship, eyes, world, flotsam)
				else:
					_bring_back(ship, eyes, world, flotsam)
			continue
		match ship.mood:
			SkeletonShip.Mood.RISE:
				if ship.rise(delta) and not ship.is_copy:
					_become(ship, SkeletonShip.Mood.PATROL, flotsam)
			SkeletonShip.Mood.DIVE, SkeletonShip.Mood.SINK:
				var is_diving := ship.mood == SkeletonShip.Mood.DIVE
				ship.sink(delta * (1.8 if is_diving else ship.haste_to_sink()))
				if ship.is_under_water():
					ship.hide()
					_waiting[ship.patrol] = 0.0 if is_diving else ship.patrol.minutes_until_back * 60.0
			SkeletonShip.Mood.STOPPED:
				ship.drift(delta)
				if ship.hull <= 0.0 and not ship.is_copy:
					_become(ship, SkeletonShip.Mood.SINK, flotsam)
			_:
				if ship.is_copy:
					ship.rise(delta) # in case the host's got there first
				elif ship.mood == SkeletonShip.Mood.PATROL and not _is_time_for(ship.patrol):
					_become(ship, SkeletonShip.Mood.DIVE, flotsam)
				elif ship.hull <= 0.0:
					_become(ship, SkeletonShip.Mood.STOPPED if ship.is_kittiwake() else SkeletonShip.Mood.SINK, flotsam)
				else:
					ship.wind_help = SkeletonShip.HASTE * _weather.push(ship)
					ship.think(targets if ship.is_kittiwake() else left_alone, world, battle, delta)
		ship.float_on(ocean, delta)


## Everything that happens when a ship starts coming up, going down or sinking.
func _become(ship: SkeletonShip, mood: SkeletonShip.Mood, flotsam: Flotsam) -> void:
	ship.mood = mood
	ship.is_welcoming = mood == SkeletonShip.Mood.STOPPED
	match mood:
		SkeletonShip.Mood.STOPPED:
			ship.show()
			ship.hull = SkeletonShip.LAST_GASP
			ship.anchored = true
			ship.prey = null
			stopped.emit(ship)
		SkeletonShip.Mood.RISE:
			ship.start_deep()
			ship.show()
			rose.emit(ship)
		SkeletonShip.Mood.DIVE:
			went_under.emit(ship)
		SkeletonShip.Mood.SINK:
			ship.hull = 0.0
			_spill(ship, flotsam)
			sunk.emit(ship)
		_:
			ship.show()


## She's had long enough.
func let_sink(ship: SkeletonShip, flotsam: Flotsam) -> void:
	_become(ship, SkeletonShip.Mood.SINK, flotsam)


## Does what the host says a ship is doing, or -1 when it isn't there. `is_news` is true the first time
## you hear about it, when none of it has just happened.
func follow(ship: SkeletonShip, mood: int, after: Ship, flotsam: Flotsam, is_news: bool) -> void:
	var is_going := ship.mood in [SkeletonShip.Mood.DIVE, SkeletonShip.Mood.SINK]
	var has_seen_someone := mood == SkeletonShip.Mood.HUNT and after != ship.prey and after != null and not after is MerchantShip
	ship.prey = after
	if is_news or mood < 0:
		if is_news or not is_going: # otherwise let it finish sinking
			ship.visible = mood >= 0
			ship.mood = maxi(mood, 0) as SkeletonShip.Mood
		return
	if mood != ship.mood or not ship.visible and not is_going:
		_become(ship, mood as SkeletonShip.Mood, flotsam)
	if has_seen_someone:
		ship.noticed_you.emit()


## Sends out a new ship, but not where anyone would see it appear out of nowhere.
func _bring_back(ship: SkeletonShip, eyes: PackedVector3Array, world: World, flotsam: Flotsam) -> void:
	var spot := ship.patrol.random_spot(world)
	for eye in eyes:
		if World.flat_distance(spot, eye) < OUT_OF_SIGHT:
			return
	ship.place(spot, randf() * TAU)
	_become(ship, SkeletonShip.Mood.PATROL, flotsam)


func _is_time_for(patrol: SkeletonPatrol) -> bool:
	if patrol.rises_at_midnight and _weather.hour > DAWN: # it's midnight when the hour goes back to 0
		return false
	if patrol.part != &"" and not is_going_on.call(patrol.part):
		return false
	return patrol.carries == null or is_wanted.call(patrol.carries)


## Comes up from the bottom, and where somebody can see it if they're anywhere near.
func _raise(ship: SkeletonShip, eyes: PackedVector3Array, world: World, flotsam: Flotsam) -> void:
	var eye := eyes[0]
	for other in eyes: # whoever's closest
		if World.flat_distance(other, ship.patrol.position) < World.flat_distance(eye, ship.patrol.position):
			eye = other
	var best := ship.patrol.random_spot(world)
	for attempt in 30:
		var spot := ship.patrol.random_spot(world)
		if absf(World.flat_distance(spot, eye) - RISES_AWAY) < absf(World.flat_distance(best, eye) - RISES_AWAY):
			best = spot
	var on := ship.patrol.next_spot(best, world) - best
	ship.place(best, atan2(-on.x, -on.z))
	_become(ship, SkeletonShip.Mood.RISE, flotsam)


## The other ships keep well away from her, so it's only you and Captain Bell.
func _is_far_from_the_kittiwake(ship: Ship) -> bool:
	return _ships.all(func(other: SkeletonShip) -> bool: return not (other.is_kittiwake() and other.visible) or World.flat_distance(other.position, ship.position) > KEEP_AWAY)


func _is_out_at_sea(ship: Ship) -> bool:
	for village: Village in get_tree().get_nodes_in_group("villages"):
		if World.flat_distance(ship.position, village.island.position) < SAFE_WATER:
			return false
	return true


func _spill(ship: SkeletonShip, flotsam: Flotsam) -> void:
	var chest: Loot = chest_scene.instantiate()
	chest.gold_min = ship.patrol.gold_min
	chest.gold_max = ship.patrol.gold_max
	flotsam.drop(chest, ship.position)
	if ship.patrol.carries and is_needed.call(ship.patrol.carries): # friends get their own
		var scroll: Loot = scroll_scene.instantiate()
		scroll.opens = ship.patrol.carries
		flotsam.drop(scroll, ship.position + ship.forward().cross(Vector3.UP) * 8.0)
	for i in ship.patrol.skulls:
		var crate: Loot = crate_scene.instantiate()
		crate.goods = [skull]
		flotsam.drop(crate, ship.position + Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + 1.0) * 9.0)
	for i in wreckage.size() * ship.type.masts:
		flotsam.drop(wreckage[i % wreckage.size()].instantiate(), ship.position + Vector3.RIGHT.rotated(Vector3.UP, i * 1.7 + 3.0) * 13.0)
