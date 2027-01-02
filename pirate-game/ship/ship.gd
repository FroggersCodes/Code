@tool
class_name Ship
extends Node3D
## A ship: how it's painted, how it steers, and how it floats. Yours, the traders' and the
## skeletons' are all this. steer() takes plain numbers, so you or the computer can use it.

signal rebuilt
signal hammered(where: Vector3) # one of the crew is nailing something down
signal copy_hurt(amount: float, by: Ship) # it's a friend's computer that needs to know
signal copy_torn(by: Ship)

enum Crew { NONE, SAILORS, SKELETONS, MATES } # MATES are people you've taken on, and each of them has a name

const SAIL_SPEED := 0.6 # how fast sails go up and down, in full sails per second
const RUDDER_SPEED := 2.2
const KNOCK_REST := 1.5 # seconds before another ship can take half your speed again
const SCRAPE_TURN := 0.45 # radians a second
const ACCELERATION := 1.9
const SLOWDOWN := 1.5
const ANCHOR := 4.0
const MOST_TORN := 5.0
const SLOWED := 0.06 # how much of its speed a ship loses with every hole in its sails
const STAND_DOWN := 4.0 # seconds they wait at the cannons after the trouble's gone
const STEP := 2.3 # metres a second your crew walks, when there's no hurry
const RUSH := 3.9
const WIND_KNACK := 1.06 # how much faster she goes with somebody aboard who knows sails
const WAKE_SECONDS := 5.0
const WAKE_POINTS := 16
## What tell() says, in order: where it is, which way it faces and moves, how fast, how fast it's turning,
## its sails, its rudder, the holes in the sails, its hull, and how often it's been put somewhere new.
const NEWS: Array[Track.Kind] = [Track.Kind.GLIDES, Track.Kind.GLIDES, Track.Kind.TURNS, Track.Kind.TURNS, Track.Kind.GLIDES,
		Track.Kind.GLIDES, Track.Kind.GLIDES, Track.Kind.GLIDES, Track.Kind.STEPS, Track.Kind.GLIDES, Track.Kind.JUMPS]

@export var type: ShipType:
	set(value):
		type = value
		_rebuild()
@export var hull_color := Color("8c2f2b"):
	set(value):
		hull_color = value
		_rebuild()
@export var sail_color := Color("f1e6cf"):
	set(value):
		sail_color = value
		_rebuild()
@export var haunted := false:
	set(value):
		haunted = value
		_rebuild()

## Black flies the skull and crossbones.
@export var flag := Color.BLACK
@export var crew := Crew.NONE:
	set(value):
		crew = value
		_rebuild()
## Puts someone at the wheel. Yours is empty because that's your job.
@export var has_helmsman := false
## Somewhere on deck for treasure. Only captains who go looking for it have them.
@export var has_shelves := false

# Upgrades, from 0 to 3.
var hull_level := 0
var sail_level := 0
var gun_level := 0
## Which side there's a gangplank on: 1 is the right, -1 is the left, and 0 is neither.
var plank_side := 0.0
## True if her ladders are down, so you can come aboard.
var is_welcoming := false:
	set(value):
		is_welcoming = value
		if is_node_ready():
			_show_ladders()

var hull := 100.0 # health left
var torn := 0.0 # holes in the sails
var sails := 0.0 # 0 is rolled up, 1 is full
var rudder := 0.0 # -1 is hard left, 1 is hard right
var speed := 0.0 # metres per second
var heading := 0.0 # radians, 0 faces -Z
var wind_help := 1.0 # above 1 with the wind behind you
var anchored := false
var wake: Array[Vector3] = [] # x, z and age in seconds of points behind the ship
var people: Array[Person] = []
var hit_by: Array[Ship] = [] # everyone who has damaged it
## True when a friend's computer runs it, and this one only draws it.
var is_copy := false
var places := 0 # how many times it's been put somewhere new
var moored_at: Village
var berth := 0 # which one, when several ships are tied up there

# What the crew's busy with. Whoever owns the ship keeps these right, so friends aboard can see them.
var loading: Array[float] = [0.0, 0.0] # seconds until the guns on the left and on the right are ready
var balls := 0 # cannonballs left
var is_mending := false
## Which way the doorman's pointing, or INF. Until he's found his way home that's all he does.
var lookout := INF
var is_looking_for_home := true
var breached := 0: # a bit for each place in the deck that's got a hole in it. Breaches shows them.
	set(value):
		breached = value
		if breaches:
			breaches.show_holes(breached, false)
var breaches: Breaches
var mates: Array[Shipmate] = []: # who's in your crew
	set(value):
		if value != mates:
			mates = value
			if is_node_ready():
				_add_crew()
var held: Array[Cannons.Gun] = [] # cannons that you or your friends are standing behind
var stations := 0.0 # the side your crew's ready to fire on: 1 is the right, -1 the left, and 0 when there's no need
var could_mend := false # something's badly broken, and they've got something to fix it with
var treasure: Array[Prize] = []: # what's on the shelves
	set(value):
		treasure = value
		if shelves:
			shelves.show_things(treasure)
var shelves: Shelves
var totems: Array[Good] = []: # what's on the railing above them
	set(value):
		totems = value
		if totem_rail:
			totem_rail.show_totems(totems)
var totem_rail: TotemRail

var _course := 0.0 # the way it's really moving, which lags behind heading in a turn
var _knocked := 0.0
var _turn := 0.0
var _height := 0.0
var _pitch := 0.0
var _roll := 0.0
var _sunk := 0.0
var _busy := false
var _sails_were := 0.0
var _calm := 0.0 # seconds since there was any trouble
var _hauling := 0.0 # seconds left of pulling on ropes
var _smoke: Smoke
var _fire: Fire

@onready var model: ShipModel = $Model
@onready var lantern: OmniLight3D = $Lantern


func _ready() -> void:
	_smoke = Smoke.make(4.6, 2.4, 4.5, 40, Color("3c3a3a"))
	_smoke.local_coords = false
	_smoke.preprocess = 0.0
	_smoke.emitting = false
	add_child(_smoke)
	_fire = Fire.new()
	_fire.size = 1.5
	_fire.visible = false
	add_child(_fire)
	if has_shelves:
		is_welcoming = true
		shelves = Shelves.new()
		shelves.name = "Shelves"
		add_child(shelves)
		totem_rail = TotemRail.new()
		totem_rail.name = "TotemRail"
		add_child(totem_rail)
		breaches = Breaches.new()
		breaches.name = "Breaches"
		add_child(breaches)
	_rebuild()


## Changes the ship and its paint all at once.
func refit(new_type: ShipType, new_hull_color: Color, new_sail_color: Color) -> void:
	_busy = true
	type = new_type
	hull_color = new_hull_color
	sail_color = new_sail_color
	_busy = false
	_rebuild()


func max_hull() -> float:
	return type.max_hull * (1.0 + 0.25 * hull_level)


func top_speed() -> float:
	return type.top_speed * (1.0 + 0.08 * sail_level) * (1.0 - SLOWED * torn) * (WIND_KNACK if has_knack(Shipmate.Knack.SAILS) else 1.0)


## Cannons on each side.
func guns() -> int:
	return type.guns + gun_level


func has_knack(knack: Shipmate.Knack) -> bool:
	return mates.any(func(mate: Shipmate) -> bool: return mate.knack == knack and not (mate.id == Shipmate.DOORMAN and is_looking_for_home))


## The king's doorman, if he's on board.
func doorman() -> Person:
	for i in mini(mates.size(), people.size()):
		if mates[i].id == Shipmate.DOORMAN:
			return people[i]
	return null


## How many of the crew could be at the cannons right now. Nobody counts traders, or the dead.
func free_hands() -> int:
	if crew != Crew.MATES:
		return 0 if crew == Crew.NONE else guns()
	return maxi(mates.size() - int(is_mending) - int(is_looking_for_home and doorman() != null), 0)


## The cannons on one side that your crew's working. They leave the ones you're using to you.
func crewed(side: float) -> Array[int]:
	var list: Array[int] = []
	for number in guns():
		if list.size() >= free_hands():
			break
		if model.cannons.find(side, number) not in held:
			list.append(number)
	return list


## Whoever mends things: somebody who knows how, or whoever joined last.
func mender() -> int:
	for i in mates.size():
		if mates[i].knack == Shipmate.Knack.TOOLS:
			return i
	for i in range(mates.size() - 1, -1, -1):
		if mates[i].id != Shipmate.DOORMAN:
			return i
	return mates.size() - 1


func hurt(amount: float, by: Ship = null) -> void:
	if by and by not in hit_by:
		hit_by.append(by)
	if is_copy:
		copy_hurt.emit(amount, by)
	else:
		hull = maxf(hull - amount, 0.0)


## Puts another hole in the sails.
func tear(by: Ship = null) -> void:
	if is_copy:
		copy_torn.emit(by)
	else:
		torn = minf(torn + 1.0, MOST_TORN)


## Where you step off onto the pier, or over the side into a rowing boat.
func gangway() -> Vector3:
	return model.gangway * Vector3(-1.0 if berth % 2 == 1 else 1.0, 1.0, 1.0)


## The crew steps aside when somebody walks up to them. `feet` is where everyone is on deck.
func make_way(feet: PackedVector3Array, delta: float) -> void:
	if crew == Crew.MATES:
		_keep_busy(feet, delta)
		return
	for i in people.size():
		if i >= model.crew_spots.size() or people[i].pose == Person.Pose.STEER:
			continue
		var wanted := model.crew_spots[i]
		if people[i].pose == Person.Pose.HAMMER:
			wanted = model.at_the_rail(wanted)
		for foot in feet:
			var away := (wanted - foot) * Vector3(1, 0, 1)
			if away.length() < 0.85:
				wanted = foot + (away.normalized() if away.length() > 0.01 else Vector3.RIGHT) * 0.85
				wanted = model.keep_on_deck(wanted, 0.25)
				wanted.y = model.floor_at(wanted)
		people[i].position = people[i].position.lerp(wanted, 1.0 - exp(-7.0 * delta))


## Sends the crew to the cannons on one side, or lets them go back once it's been quiet for a bit.
func stand_to(side: float, delta: float) -> void:
	_calm = 0.0 if side != 0.0 else _calm + delta
	if side != 0.0 or _calm > STAND_DOWN:
		stations = side


## Your crew goes to the cannons when there's trouble, hauls on the ropes when the sails move, and somebody nails planks
## on if you've asked for that.
func _keep_busy(feet: PackedVector3Array, delta: float) -> void:
	_hauling = 0.8 if absf(sails - _sails_were) > 0.001 else _hauling - delta
	_sails_were = sails
	var to_man: Array[int] = []
	if stations != 0.0:
		to_man = crewed(stations)
	for i in people.size():
		var person := people[i]
		if person.is_acting:
			continue
		var wanted := model.crew_spots[i]
		var facing := -PI * 0.5 * signf(wanted.x) + 0.3 * i
		var busy := Person.Pose.HAUL if _hauling > 0.0 and i < 3 else Person.Pose.STAND
		var tool := Person.Item.NONE
		if busy == Person.Pose.HAUL:
			facing = 0.3 * i
		if mates[i].id == Shipmate.DOORMAN and is_finite(lookout) and (is_looking_for_home or stations == 0.0):
			wanted = model.beside_the_wheel()
			facing = lookout - heading
			busy = Person.Pose.POINT
		elif mates[i].id == Shipmate.DOORMAN and is_looking_for_home:
			busy = Person.Pose.STAND
		elif is_mending and i == mender():
			var hole := _first_hole()
			wanted = model.keep_on_deck(hole + Vector3(-signf(hole.x) * 0.5, 0.0, 0.0), 0.25) if hole != Vector3.INF else model.at_the_rail(wanted)
			facing = atan2(wanted.x - hole.x, wanted.z - hole.z) if hole != Vector3.INF else -PI * 0.5 * signf(wanted.x)
			busy = Person.Pose.NAIL if hole != Vector3.INF else Person.Pose.HAMMER
			tool = Person.Item.HAMMER
		elif to_man:
			var gun := model.cannons.find(stations, to_man[0])
			to_man.remove_at(0)
			wanted = model.cannons.stand(gun)
			facing = -PI * 0.5 * stations + gun.aim.x
			busy = Person.Pose.GUN
			tool = Person.Item.LINSTOCK
		if busy != Person.Pose.GUN:
			for foot in feet:
				var away := (wanted - foot) * Vector3(1, 0, 1)
				if away.length() < 0.85:
					wanted = model.keep_on_deck(foot + (away.normalized() if away.length() > 0.01 else Vector3.RIGHT) * 0.85, 0.25)
		_walk_to(person, wanted, facing, busy, tool, delta)


func _walk_to(person: Person, where: Vector3, facing: float, then: Person.Pose, tool: Person.Item, delta: float) -> void:
	var to := (where - person.position) * Vector3(1, 0, 1)
	if to.length() > (0.06 if person.pose == Person.Pose.WALK else 0.16):
		person.pose = Person.Pose.WALK
		person.pace = RUSH if stations != 0.0 or then == Person.Pose.NAIL else STEP
		var step := to
		if to.length() > 0.9:
			step = (model.way_to(person.position, where) - person.position) * Vector3(1, 0, 1)
		var next := person.position + step.limit_length(person.pace * delta)
		if to.length() > 0.9: # close up, they can lean over things
			next = model.keep_on_deck(next, 0.25)
		next.y = model.floor_at(next)
		person.position = next
		facing = atan2(-step.x, -step.z)
	else:
		person.pose = then
		person.position.y = model.floor_at(person.position)
		if person.holding != tool:
			person.holding = tool
	person.rotation.y = lerp_angle(person.rotation.y, facing, 1.0 - exp(-9.0 * delta))


## True once whoever's mending has got to the next hole, or if there's nowhere that they have to go.
func is_mender_there() -> bool:
	var who := mender()
	return who < 0 or who >= people.size() or _first_hole() == Vector3.INF or people[who].is_acting or people[who].pose == Person.Pose.NAIL


func count_holes() -> int:
	return Breaches.count(breached)


func _first_hole() -> Vector3:
	for i in Breaches.PLACES:
		if breached & 1 << i != 0 and breaches:
			return breaches.place_of(i)
	return Vector3.INF


## Gets one of the crew nailing on planks, or lets them rest again.
func put_to_work(is_nailing: bool) -> void:
	if crew == Crew.MATES: # they know what to do
		return
	if people.is_empty() or is_nailing == (people[0].pose == Person.Pose.HAMMER):
		return
	people[0].pose = Person.Pose.HAMMER if is_nailing else Person.Pose.STAND
	people[0].holding = Person.Item.HAMMER if is_nailing else Person.Item.NONE


## True if something at this point would hit the hull.
func is_hit_by(point: Vector3) -> bool:
	var top := type.deck_height + ShipModel.RAIL_HEIGHT + type.stern_deck_height * 0.5
	return point.y > position.y - 1.5 and point.y < position.y + top and distance_to(point) < type.beam * 0.5 + 0.35


## True if something at this point would go through a sail.
func is_sail_at(point: Vector3) -> bool:
	if sails < 0.3 or absf(point.x - position.x) > type.length or absf(point.z - position.z) > type.length:
		return false
	var spot := to_local(point)
	return (absf(spot.x) < type.beam * 0.6 and absf(spot.z) < type.length * 0.3
			and spot.y > type.deck_height + type.stern_deck_height + 1.5 and spot.y < type.mast_height * 0.85)


## Stops two ships sailing through each other. Returns how hard they hit.
static func push_apart(a: Ship, b: Ship) -> float:
	var a_ends := a.keel_ends()
	var b_ends := b.keel_ends()
	var closest := Geometry2D.get_closest_points_between_segments(a_ends[0], a_ends[1], b_ends[0], b_ends[1])
	var gap := Vector3(closest[0].x - closest[1].x, 0.0, closest[0].y - closest[1].y)
	var overlap := (a.type.beam + b.type.beam) * 0.5 - gap.length()
	if overlap <= 0.0:
		return 0.0
	var out := gap.normalized() if gap.length() > 0.01 else (a.position - b.position).normalized()
	var impact := maxf((b.velocity() - a.velocity()).dot(out), 0.0)
	# A moored ship stays where it is. If a friend's computer runs one of them, it does its own half.
	a.position += out * overlap * (0.0 if a.anchored else 1.0 if b.anchored or b.is_copy else 0.5)
	b.position -= out * overlap * (0.0 if b.anchored and not a.anchored else 1.0 if a.anchored or a.is_copy else 0.5)
	a._scrape_past(out, impact)
	b._scrape_past(-out, impact)
	return impact


## Another ship's in the way, and `out` points away from it. The first knock takes half your speed. After that
## you turn and slide along its side, or two ships going the same way would hold each other up for ever.
func _scrape_past(out: Vector3, impact: float) -> void:
	if anchored or is_copy:
		return
	if impact > 1.0 and _knocked <= 0.0:
		speed *= 0.5
		_knocked = KNOCK_REST
	if forward().dot(out) < 0.15:
		heading += signf(forward().cross(out).y) * SCRAPE_TURN * get_process_delta_time()


## A whole ship tied up at a village.
func moor(village: Village, at_berth: int) -> void:
	place(village.berth(type, at_berth), village.berth_heading())
	moored_at = village
	berth = at_berth
	anchored = true


## A whole, stationary ship at a new place. Heading 0 faces -Z.
func place(where: Vector3, new_heading: float) -> void:
	position = Vector3(where.x, 0.0, where.z)
	heading = new_heading
	_course = new_heading
	_turn = 0.0
	hull = max_hull()
	torn = 0.0
	sails = 0.0
	rudder = 0.0
	speed = 0.0
	anchored = false
	moored_at = null
	hit_by.clear()
	_sunk = 0.0
	wake.clear()
	places += 1
	_make_good()


## Everything that was broken has been properly mended, in a village.
func _make_good() -> void:
	if breaches:
		breaches.show_holes(0, true)
	breached = 0


# --- Sharing it with friends ----------------------------------------------------------

## Everything a friend's computer needs to draw this ship, as a row of numbers for a Track.
func tell() -> PackedFloat32Array:
	return PackedFloat32Array([position.x, position.z, heading, _course, speed, _turn, sails, rudder, torn, hull, places])


## Does what a friend's computer says this ship is doing.
func copy(row: PackedFloat32Array) -> void:
	position.x = row[0]
	position.z = row[1]
	heading = row[2]
	_course = row[3]
	speed = row[4]
	_turn = row[5]
	sails = clampf(row[6], 0.0, 1.0)
	rudder = clampf(row[7], -1.0, 1.0)
	torn = row[8]
	hull = row[9]
	if places != int(row[10]):
		places = int(row[10])
		hit_by.clear()
		wake.clear()
		_sunk = 0.0
		_make_good()


func forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func velocity() -> Vector3:
	return Vector3(-sin(_course), 0.0, -cos(_course)) * speed


func steer(sail_input: float, turn_input: float, delta: float) -> void:
	sails = clampf(sails + sail_input * SAIL_SPEED * delta, 0.0, 1.0)
	rudder = move_toward(rudder, turn_input, RUDDER_SPEED * delta)
	var target := 0.0 if anchored else top_speed() * sails * wind_help
	var change := ACCELERATION if target > speed else SLOWDOWN
	speed = move_toward(speed, target, (ANCHOR if anchored else change) * delta)
	# A slow ship turns slowly, but it can always turn a bit so you never get stuck.
	var grip := 0.0 if anchored else lerpf(0.4, 1.0, clampf(speed / type.top_speed, 0.0, 1.0))
	# Heavy hulls take a moment to start and stop turning, and slide sideways a little.
	_turn = lerpf(_turn, rudder * deg_to_rad(type.turn_rate) * grip, 1.0 - exp(-2.5 * delta))
	heading -= _turn * delta
	_course = lerp_angle(_course, heading, 1.0 - exp(-1.8 * delta))
	position += velocity() * delta


## Rides the waves by checking the water height at the bow, stern and both sides.
func float_on(ocean: Ocean, delta: float) -> void:
	_knocked -= delta
	var ahead := forward() * type.length * 0.38
	var right := Vector3(cos(heading), 0.0, -sin(heading)) * type.beam * 0.5
	var bow := ocean.height_at(position + ahead)
	var stern := ocean.height_at(position - ahead)
	var port := ocean.height_at(position - right)
	var starboard := ocean.height_at(position + right)

	var tilt := 1.0 - exp(-4.0 * delta)
	_height = lerpf(_height, (bow + stern + port + starboard) / 4.0, 1.0 - exp(-8.0 * delta))
	_pitch = lerpf(_pitch, atan2(bow - stern, type.length * 0.76) + _sunk * 0.05, tilt)
	var lean := _turn * speed * 0.012
	_roll = lerpf(_roll, atan2(starboard - port, type.beam) + lean + _sunk * 0.03, tilt)
	position.y = _height - _sunk
	rotation = Vector3(_pitch, heading, _roll)

	model.set_sails(sails)
	model.set_holes(torn)
	if breaches:
		breaches.sail_spot.enabled = torn >= 1.0
	model.set_wheel(rudder)
	lantern.visible = Weather.darkness > 0.02
	lantern.light_energy = 1.7 * Weather.darkness
	_leave_wake(delta)
	var health := hull / max_hull()
	_smoke.emitting = health < 0.5 and _sunk < 3.0 and visible
	_fire.visible = health < 0.25 and _sunk < 3.0


func sink(delta: float) -> void:
	sails = move_toward(sails, 0.0, delta * 0.3)
	speed = move_toward(speed, 0.0, delta * 3.0)
	position += velocity() * delta
	_sunk = minf(_sunk + delta * 1.6, type.mast_height + 8.0)


## Starts at the bottom of the sea, with its bow pointing up.
func start_deep() -> void:
	_sunk = type.mast_height + 8.0
	_pitch = _sunk * 0.05


## Comes up out of the sea, slowly at the end. Returns true once it's afloat.
func rise(delta: float) -> bool:
	_sunk = move_toward(_sunk, 0.0, delta * lerpf(1.1, 5.5, clampf(_sunk / 9.0, 0.0, 1.0)))
	return _sunk <= 0.0


func is_under_water() -> bool:
	return _sunk >= type.mast_height + 8.0


## How far a point is from the line running down the middle of the ship.
func distance_to(point: Vector3) -> float:
	return _flat(point - _closest_on_keel(point)).length()


## Moves the ship out of a rock and bounces it back.
func bump(rock_position: Vector3, overlap: float) -> void:
	bounce(_flat(_closest_on_keel(rock_position) - rock_position).normalized() * overlap)


func bounce(out: Vector3) -> void:
	position += out
	speed = -speed * 0.35


## Slides the ship back off a beach or a pier.
func run_aground(push: Vector3) -> void:
	position += _flat(push)
	speed = minf(speed, 0.5) * 0.8


## Points around the edge of the hull at the waterline, for checking the depth.
func outline() -> PackedVector3Array:
	var ahead := forward()
	var right := ahead.cross(Vector3.UP)
	var points := PackedVector3Array()
	for spot: Vector2 in [Vector2(0.0, 0.47), Vector2(0.4, 0.25), Vector2(-0.4, 0.25), Vector2(0.45, -0.1),
			Vector2(-0.45, -0.1), Vector2(0.36, -0.46), Vector2(-0.36, -0.46)]:
		points.append(_flat(position) + right * spot.x * type.beam + ahead * spot.y * type.length)
	return points


func keel_ends() -> PackedVector2Array:
	var half := forward() * (type.length - type.beam) * 0.5
	return PackedVector2Array([
			Vector2(position.x - half.x, position.z - half.z), Vector2(position.x + half.x, position.z + half.z)])


func _leave_wake(delta: float) -> void:
	for i in wake.size():
		wake[i].z += delta
	var stern := position - forward() * type.length * 0.42
	if wake.size() < 2 or wake[1].z >= WAKE_SECONDS / (WAKE_POINTS - 2):
		wake.push_front(Vector3(stern.x, stern.z, 0.0))
	wake[0] = Vector3(stern.x, stern.z, 0.0) # the newest point stays on the ship
	if wake.size() > WAKE_POINTS:
		wake.resize(WAKE_POINTS)


func _closest_on_keel(point: Vector3) -> Vector3:
	var half := (type.length - type.beam) * 0.5
	return position + forward() * clampf(_flat(point - position).dot(forward()), -half, half)


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


func _rebuild() -> void:
	if _busy or not is_node_ready() or type == null:
		return
	model.has_shelves = has_shelves
	model.build(type, hull_color, sail_color, guns(), _style(), flag)
	if shelves:
		shelves.fit(type)
		shelves.show_things(treasure)
		totem_rail.fit(type)
		totem_rail.show_totems(totems)
		breaches.fit(ShipShape.new(type), model)
	held.clear()
	model.set_sails(sails if not Engine.is_editor_hint() else 1.0)
	_show_ladders()
	_add_crew()
	_smoke.position = Vector3(-type.beam * 0.28, type.deck_height + type.stern_deck_height + 0.3, type.length * 0.45)
	_fire.position = _smoke.position - Vector3.UP * 0.3
	lantern.position = model.lantern
	lantern.light_color = Color("5dffb0") if _style() == ShipPaint.Style.HAUNTED else Color("ff7a26") if _style() == ShipPaint.Style.CINDER else Color("ffcf7a")
	rebuilt.emit()


func _show_ladders() -> void:
	for ladder in model.ladders:
		ladder.visible = is_welcoming


func _style() -> ShipPaint.Style:
	return ShipPaint.Style.HAUNTED if haunted else ShipPaint.Style.SOUND


func _add_crew() -> void:
	for person in people:
		person.free()
	people.clear()
	if crew == Crew.NONE:
		return
	if crew == Crew.MATES:
		for i in mini(mates.size(), model.crew_spots.size()):
			var mate := Person.make(mates[i].kind, mates[i].look, Person.Pose.STAND)
			mate.voice = mates[i].id
			mate.position = model.crew_spots[i]
			if mates[i].id == Shipmate.DOORMAN:
				mate.rank = CoralBones.DOORMAN
			mate.struck.connect(func() -> void: hammered.emit(mate.global_position + Vector3.UP * 0.4))
			people.append(mate)
			add_child(mate)
		return
	var kind := Person.Kind.SKELETON if crew == Crew.SKELETONS else Person.Kind.SAILOR
	var first_seed := randi() % 1000 if has_helmsman else 40 # your own crew always looks the same
	for i in mini(type.masts + 1, model.crew_spots.size()):
		var person := Person.make(kind, first_seed + i, Person.Pose.HAUL if i == 1 else Person.Pose.STAND)
		person.position = model.crew_spots[i]
		person.rotation.y = -PI * 0.5 * signf(person.position.x) + 0.4 * i if i != 1 else 0.0
		person.rank = 1 + i % 2
		people.append(person)
	if has_helmsman:
		var helmsman := Person.make(kind, first_seed + 9, Person.Pose.STEER)
		helmsman.position = model.eye + Vector3(0.0, -ShipModel.EYE_HEIGHT, -0.65)
		helmsman.rank = 4
		people.append(helmsman)
	for person in people:
		person.struck.connect(func() -> void: hammered.emit(person.global_position + Vector3.UP))
		add_child(person)
