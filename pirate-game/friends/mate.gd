class_name Mate
extends Node3D
## One of your friends: what they look like, what they're doing, and their ship. Their computer keeps
## telling us about them in rows of numbers, and this turns those back into somebody walking about.
## It sits where their feet are, like Player does.

signal made_noise(title: String, where: Vector3, pitch: float)
signal bumped # something hit their ship
signal guns_loaded # one side of their ship is ready to fire again
signal helped # you've got them back on their feet

enum Place { AWAY, WORLD, DUNGEON } # AWAY is when they're in a menu or have just sunk
enum Doing { NOTHING, STEERING, SWIMMING, DIGGING, BLOCKING, AIMING, RELOADING, LEAPING, LYING, CLIMBING, GUNNING, NAILING }
enum Sight { HIDDEN, AFLOAT, SINKING }

## The numbers in a row about a person. DECK is 0 on foot, or 1 more than the seat of whoever owns the
## ship they're on. ASIDE and AHEAD are how fast they're walking, TURN and PULL are what they're doing with
## the wheel, and LACKS says which dungeon scrolls they still need.
enum Row { PLACE, ARRIVALS, DECK, X, Y, Z, YAW, PITCH, ASIDE, AHEAD, DOING, HOLDING, HEALTH, SWINGS, SHOTS, TURN, PULL, LACKS }
## What comes after Ship.NEWS in a row about a ship.
enum Extra { SIGHT, BERTH, ANCHORED, LOADING_LEFT, LOADING_RIGHT, BALLS, MENDING, BREACHED, LOOKOUT }

const G := Track.Kind.GLIDES
const S := Track.Kind.STEPS
const J := Track.Kind.JUMPS
const ABOUT_PERSON: Array[Track.Kind] = [J, J, J, G, G, G, Track.Kind.TURNS, G, G, G, S, S, S, S, S, S, S, S]
const ABOUT_SHIP: Array[Track.Kind] = [J, J, S, G, G, S, S, S, J]
const NOWHERE := -99.0 # their doorman isn't pointing at anything

const TAG_NEAR := 40.0 # metres. Their name fades from here
const TAG_FAR := 170.0
const TAG_HEIGHT := 1.98
const TAG_FAINT := 0.35 # but never all the way
const TOO_CLOSE := 0.45 # metres. You'd be looking at the inside of their hat.
const SIDEWAYS := 1.2 # radians their body turns away from where they're looking
const ON_GUARD := 4.0 # seconds they keep their weapon up after a swing
const HELP_SECONDS := 2.2 # it takes to get them up
const HIT_AT := 0.4 # how far through a swing it hits, the same as in Hands

var id := 0 # their computer
var seat := 0
var called := "":
	set(value):
		called = value
		_tag.text = value
		_help.prompt = "Help %s up" % value
var look := 0:
	set(value):
		look = value
		_dress()
var ship: Ship
var gangplank := Gangplank.new()
var gear: Array[Gear] = [] # everything anybody could be holding
var trip: SharedTrip
var carrying: Good # what they've got in their arms, or null

# What they've told us about themselves.
var place := Place.AWAY
var deck := -1 # whose ship they're on, or -1
var on: Ship
var doing := Doing.NOTHING
var helm := Vector2.ZERO # what they're doing with a wheel, like Player.helm()
var health := 100.0
var lacks := 0
var yaw := 0.0 # radians
var pitch := 0.0

## True once their computer has told us where they are.
var is_known := false

var person: Person

var _person_track := Track.new(ABOUT_PERSON)
var _ship_track := Track.new(_about_ship())
var _row := PackedFloat32Array()
var _held: Gear
var _swings := -1
var _shots := -1
var _swinging := INF # seconds since their last swing started
var _hull := INF
var _tag := Label3D.new()
var _help := Spot.make("", Vector3.UP * 0.4, helped.emit)
var _torch: Fire
var _load := MeshInstance3D.new() # what they're carrying


# --- Turning things into numbers ------------------------------------------------------

static func _about_ship() -> Array[Track.Kind]:
	var kinds: Array[Track.Kind] = []
	kinds.assign(Ship.NEWS + ABOUT_SHIP)
	return kinds


## `on_deck_of` is the seat of whoever owns the ship you're on.
static func describe(where: Place, player: Player, on_deck_of: int, fighter: Fighter, still_lacks: int) -> PackedFloat32Array:
	var row := PackedFloat32Array()
	row.resize(Row.size())
	var is_aboard := player.is_aboard() and on_deck_of >= 0
	var feet := player.ship.to_local(player.global_position) if is_aboard else player.global_position
	var hands := player.hands
	var steps := player.pace()
	row[Row.PLACE] = where
	row[Row.ARRIVALS] = player.arrivals % 1000
	row[Row.DECK] = on_deck_of + 1 if is_aboard else 0
	row[Row.X] = feet.x
	row[Row.Y] = feet.y
	row[Row.Z] = feet.z
	row[Row.YAW] = deg_to_rad(player.yaw)
	row[Row.PITCH] = deg_to_rad(player.pitch)
	row[Row.ASIDE] = steps.x
	row[Row.AHEAD] = -steps.z
	row[Row.DOING] = _doing_now(player)
	row[Row.HOLDING] = fighter.everything.find(fighter.gear) + 1
	row[Row.HEALTH] = fighter.health
	row[Row.SWINGS] = (hands.swings % 1000) * 3 + hands.which_swing
	row[Row.SHOTS] = hands.shots % 1000
	var helm := player.helm()
	row[Row.TURN] = helm.x
	row[Row.PULL] = helm.y
	row[Row.LACKS] = still_lacks
	return row


static func _doing_now(player: Player) -> Doing:
	if player.has_fallen:
		return Doing.LYING
	if player.mode == Player.Mode.WHEEL:
		return Doing.STEERING
	if player.mode == Player.Mode.CLIMB:
		return Doing.CLIMBING
	if player.mode == Player.Mode.GUN:
		return Doing.GUNNING
	if player.nailing:
		return Doing.NAILING
	if player.swimming:
		return Doing.SWIMMING
	if player.digging:
		return Doing.DIGGING
	if player.is_in_the_air():
		return Doing.LEAPING
	if player.hands.is_blocking:
		return Doing.BLOCKING
	if player.hands.is_aiming:
		return Doing.AIMING
	return Doing.RELOADING if player.hands.reloading > 0.0 and player.hands.visible else Doing.NOTHING


static func describe_ship(vessel: Ship) -> PackedFloat32Array:
	var sight := Sight.HIDDEN if vessel.is_under_water() else Sight.SINKING if vessel.hull <= 0.0 else Sight.AFLOAT
	var berth := _villages(vessel).find(vessel.moored_at) * Village.BERTHS + vessel.berth + 1 if vessel.moored_at else 0
	var mending := 2 if vessel.is_mending else 1 if vessel.could_mend else 0
	return vessel.tell() + PackedFloat32Array([sight, berth, float(vessel.anchored), vessel.loading[0], vessel.loading[1], vessel.balls, mending, vessel.breached, vessel.lookout if is_finite(vessel.lookout) else NOWHERE])


static func _villages(near: Node) -> Array[Node]:
	return near.get_tree().get_nodes_in_group("villages")


# --- And back again -------------------------------------------------------------------

func _ready() -> void:
	_dress()
	ship.add_sibling(gangplank)
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.fixed_size = true
	_tag.pixel_size = 0.00062
	_tag.font_size = 44
	_tag.outline_size = 14
	_tag.outline_modulate = Color(0.045, 0.105, 0.135, 0.85)
	_tag.render_priority = 20
	_tag.outline_render_priority = 19
	_tag.position.y = TAG_HEIGHT
	add_child(_tag)
	_help.hold = HELP_SECONDS
	_help.is_urgent = true
	_help.enabled = false
	add_child(_help)
	hide()
	for each in gear:
		Person.prepare(Person.Kind.CAPTAIN, look, 1, each.item, 60.0)


func _exit_tree() -> void:
	gangplank.queue_free()


func _dress() -> void:
	if not is_node_ready() or person and person.look_seed == look:
		return
	if person:
		person.remove_child(_load)
		person.queue_free()
		_torch = null
	person = Person.make(Person.Kind.CAPTAIN, look)
	person.is_watching = true
	add_child(person)
	if _load.get_parent():
		_load.reparent(person, false)
	else:
		person.add_child(_load)


func hear(stamp: float, about_you: PackedFloat32Array, about_ship: PackedFloat32Array) -> void:
	if Track.makes_sense(about_you, ABOUT_PERSON.size()):
		_person_track.hear(stamp, about_you)
	if Track.makes_sense(about_ship, Ship.NEWS.size() + ABOUT_SHIP.size()):
		_ship_track.hear(stamp, about_ship)


## Moves their ship, and finds out what they're doing. Where they're standing can wait until every ship
## has moved.
func move_ship(ocean: Ocean, delta: float) -> void:
	_read()
	var row := _ship_track.now()
	if row.is_empty():
		return
	ship.copy(row)
	var first := Ship.NEWS.size()
	var sight := int(row[first + Extra.SIGHT])
	var villages := _villages(self)
	var berth := int(row[first + Extra.BERTH]) - 1
	@warning_ignore("integer_division")
	var village := berth / Village.BERTHS if berth >= 0 else -1
	ship.moored_at = villages[village] if village >= 0 and village < villages.size() else null
	ship.berth = maxi(berth, 0) % Village.BERTHS
	ship.anchored = row[first + Extra.ANCHORED] > 0.5
	for side in 2:
		var before := ship.loading[side]
		ship.loading[side] = row[first + Extra.LOADING_LEFT + side]
		if before > 0.0 and ship.loading[side] <= 0.0:
			guns_loaded.emit()
	ship.balls = int(row[first + Extra.BALLS])
	ship.is_mending = int(row[first + Extra.MENDING]) == 2
	ship.could_mend = int(row[first + Extra.MENDING]) == 1
	var broken := int(row[first + Extra.BREACHED])
	if broken != ship.breached:
		ship.breached = broken
	var points := row[first + Extra.LOOKOUT]
	ship.lookout = points if absf(points) < 10.0 else INF
	ship.visible = sight != Sight.HIDDEN
	if sight == Sight.SINKING:
		ship.sink(delta)
	ship.float_on(ocean, delta)
	ship.put_to_work(ship.is_mending)
	gangplank.lay(ship)
	if ship.hull < _hull - 0.5 and _hull < INF and sight == Sight.AFLOAT:
		bumped.emit()
	_hull = ship.hull


func _read() -> void:
	_row = _person_track.now()
	if _row.is_empty():
		return
	place = clampi(int(_row[Row.PLACE]), 0, Place.size() - 1) as Place
	deck = int(_row[Row.DECK]) - 1
	doing = clampi(int(_row[Row.DOING]), 0, Doing.size() - 1) as Doing
	helm = Vector2(clampf(_row[Row.TURN], -1.0, 1.0), clampf(_row[Row.PULL], -1.0, 1.0)) if doing == Doing.STEERING else Vector2.ZERO
	health = _row[Row.HEALTH]
	lacks = int(_row[Row.LACKS])
	yaw = _row[Row.YAW]
	pitch = _row[Row.PITCH]


## Stands them on their feet. `aboard` is the ship they're on, or null.
func move(aboard: Ship, delta: float) -> void:
	on = aboard
	is_known = not _row.is_empty()
	visible = is_known and place != Place.AWAY and (deck < 0 or on != null and on.visible)
	if not visible:
		return
	var feet := Vector3(_row[Row.X], _row[Row.Y], _row[Row.Z])
	if on and doing == Doing.STEERING: # you look over the wheel, but they need to hold it
		feet = on.model.eye + Vector3(0.0, -ShipModel.EYE_HEIGHT, -0.65)
	var there := Transform3D(Basis(Vector3.UP, yaw), feet)
	global_transform = on.global_transform * there if on else there
	_act(delta)
	_fade_tag()


## The cannon they're behind, or null.
func gun() -> Cannons.Gun:
	return on.model.cannons.nearest(on.to_local(global_position)) if on and doing == Doing.GUNNING else null


## The way they're looking.
func look_direction() -> Vector3:
	return global_basis.orthonormalized() * Vector3(0.0, sin(pitch), -cos(pitch))


## How fast they're walking, and which way.
func velocity() -> Vector3:
	return global_basis.orthonormalized() * Vector3(_row[Row.ASIDE], 0.0, -_row[Row.AHEAD]) if not _row.is_empty() else Vector3.ZERO


## Where to look for them. It's the way in while they're under a mountain.
func whereabouts() -> Vector3:
	match place:
		Place.WORLD: return global_position
		Place.DUNGEON:
			for gate: WayIn in get_tree().get_nodes_in_group("gates"):
				if gate.delve == trip.delve:
					return gate.global_position
	return ship.position


func eye() -> Vector3:
	return global_position + global_basis.y * Player.EYES


func is_standing() -> bool:
	return doing != Doing.LYING


# --- What they look like --------------------------------------------------------------

func _act(delta: float) -> void:
	var steps := Vector2(_row[Row.ASIDE], _row[Row.AHEAD])
	var speed := steps.length()
	var now := int(_row[Row.HOLDING]) - 1
	_held = gear[now] if now >= 0 and now < gear.size() else null
	var hands_full := doing in [Doing.STEERING, Doing.SWIMMING, Doing.LYING, Doing.CLIMBING] or carrying != null
	var tools: Dictionary[Doing, Outfit.Item] = {Doing.DIGGING: Outfit.Item.SHOVEL, Doing.NAILING: Outfit.Item.HAMMER, Doing.GUNNING: Outfit.Item.LINSTOCK}
	person.holding = Outfit.Item.NONE if hands_full else tools[doing] if doing in tools else _held.item if _held else Outfit.Item.NONE
	_help.enabled = doing == Doing.LYING
	person.watching = eye() + look_direction() * 12.0
	person.kick = move_toward(person.kick, 0.0, delta * 4.0)
	person.pace = speed
	person.way = steps / speed if speed > 0.1 else Vector2.DOWN
	person.aim_up = pitch
	_swinging += delta
	_notice_swings()
	_notice_shots()
	var turned := 0.0
	match doing:
		Doing.LYING: person.pose = Person.Pose.LIE
		Doing.SWIMMING: person.pose = Person.Pose.SWIM
		Doing.STEERING: person.pose = Person.Pose.STEER
		Doing.DIGGING: person.pose = Person.Pose.DIG
		Doing.NAILING: person.pose = Person.Pose.NAIL
		Doing.GUNNING:
			person.pose = Person.Pose.GUN
			var theirs := gun()
			if theirs:
				on.model.cannons.point(theirs, wrapf(yaw + theirs.side * PI * 0.5, -PI, PI), pitch)
		Doing.LEAPING: person.pose = Person.Pose.LEAP
		Doing.CLIMBING: turned = _hold_ladder()
		Doing.BLOCKING: person.pose = Person.Pose.BLOCK
		Doing.AIMING: person.pose = Person.Pose.AIM
		_:
			if doing == Doing.RELOADING and speed < 0.5:
				person.pose = Person.Pose.RELOAD
			elif _swinging < ON_GUARD and speed < Player.WALK * 1.2:
				person.pose = Person.Pose.GUARD
			else:
				person.pose = Person.Pose.WALK if speed > 0.4 else Person.Pose.STAND
				turned = _way_to_walk(steps)
	var swing_seconds := _held.seconds if _held else 1.0
	if _swinging < swing_seconds and doing in [Doing.NOTHING, Doing.LEAPING]:
		person.pose = Person.Pose.SWING
		turned = 0.0
		var done := _swinging / swing_seconds
		person.progress = done / HIT_AT * FightMoves.HIT if done < HIT_AT else remap(done, HIT_AT, 1.0, FightMoves.HIT, 2.0)
	if carrying and person.pose in [Person.Pose.STAND, Person.Pose.WALK, Person.Pose.GUARD, Person.Pose.RELOAD, Person.Pose.LEAP]:
		person.pose = Person.Pose.CARRY
	_show_load()
	person.rotation.y = lerp_angle(person.rotation.y, turned, 1.0 - exp(-12.0 * delta))
	_carry_torch()


## Turns them to face whatever they're climbing. They can look anywhere they like.
func _hold_ladder() -> float:
	person.pose = Person.Pose.CLIMB
	var ladder := Ladder.under(global_position, self)
	if not ladder:
		return 0.0
	person.progress = ladder.to_local(global_position).y - ladder.tall + 0.02
	return (global_basis.inverse() * ladder.global_basis).orthonormalized().get_euler().y


## Their body turns towards where they're walking, up to a point. Then they walk backwards.
func _way_to_walk(steps: Vector2) -> float:
	if steps.length() < 0.4:
		return 0.0
	var angle := atan2(-steps.x, steps.y)
	if absf(angle) > PI * 0.6:
		person.pace = -person.pace
		angle = wrapf(angle + PI, -PI, PI)
	return clampf(angle, -SIDEWAYS, SIDEWAYS)


func _notice_swings() -> void:
	var swings := int(_row[Row.SWINGS])
	if swings != _swings and _swings >= 0 and _held:
		_swinging = 0.0
		person.which_swing = posmod(swings, 3)
		made_noise.emit("swing", eye(), 0.7 / _held.seconds)
	_swings = swings


func _notice_shots() -> void:
	var shots := int(_row[Row.SHOTS])
	if shots != _shots and _shots >= 0 and _held and _held.is_gun():
		person.kick = 1.0
		_swinging = INF
		var barrel := eye() + look_direction() * 0.9 - global_basis.y * 0.15
		if _held.item == Outfit.Item.HARPOON_GUN:
			Harpoon.shoot(get_parent() as Node3D, barrel, look_direction())
			made_noise.emit("thud", barrel, 1.5)
			made_noise.emit("swing", barrel, 1.7)
		else:
			Burst.smoke(get_parent(), barrel, look_direction(), 0.24 if _held.balls > 1 else 0.16)
			made_noise.emit("blast" if _held.balls > 1 else "pistol", barrel, 1.0)
	_shots = shots


## What they're carrying is in front of their chest.
func _show_load() -> void:
	_load.visible = carrying != null
	if carrying:
		_load.mesh = Wares.mesh(carrying)
		_load.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, CaptainMoves.LOAD_AT, -0.26 - Wares.size_of(carrying).z * 0.5))
		if doing == Doing.CLIMBING: # on their back
			_load.position = Vector3(0.0, 1.0, 0.2 + Wares.size_of(carrying).z * 0.5)


## Lights up whatever they're near.
func _carry_torch() -> void:
	var has_torch := person.holding == Outfit.Item.TORCH
	if has_torch and not _torch:
		var hand := BoneAttachment3D.new()
		person.figure.add_child(hand)
		hand.bone_name = "HAND_R"
		_torch = Fire.new()
		_torch.size = 0.55
		_torch.strength = 2.4
		_torch.top_level = true # flames always go up
		hand.add_child(_torch)
	if _torch:
		_torch.visible = has_torch
		if has_torch:
			var hand: Node3D = _torch.get_parent()
			_torch.global_position = hand.to_global(Figure.GRIP + Vector3.FORWARD * ItemMaker.TORCH_TOP.y)


## Their name gets fainter when they're far away, and redder when they're hurt.
func _fade_tag() -> void:
	var camera := get_viewport().get_camera_3d()
	var away := camera.global_position.distance_to(global_position) if camera else 0.0
	var color := Color("ff7a5c").lerp(Color("f7edd6"), smoothstep(15.0, 90.0, health))
	_tag.modulate = Color(color, lerpf(1.0, TAG_FAINT, smoothstep(TAG_NEAR, TAG_FAR, away)))
	_tag.outline_modulate.a = 0.85 * _tag.modulate.a
	_tag.position.y = (0.8 if doing == Doing.LYING else TAG_HEIGHT) + 0.02 * away
	var beside := to_local(camera.global_position) if camera else Vector3.INF
	person.visible = doing == Doing.LYING or Vector2(beside.x, beside.z).length() > TOO_CLOSE or absf(beside.y - 1.0) > 1.1
