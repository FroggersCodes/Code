class_name SunkenWreck
extends AnimatableBody3D
## An old treasure ship that the sea has given back for a few minutes. Her stern sticks out, and her bow stays
## under, so you can swim in over the rail and walk up the deck. Her captain's still at his post.

signal taken # somebody's got the chest

const TYPE := preload("res://ship/galleon.tres")
const OVER := 1.0 # metres you can pull yourself up
const LOOKS := 3 # how many ways the coral has grown
const PITCH := -0.31
const ROLL := 0.13
const HIGH := -2.55 # how high the middle of her comes
const DEEP := 21.0 # and how far down she starts
const RISING := 9.0 # seconds
const SINKING := 13.0
const STAYS := 240.0
const LAST_CALL := 30.0 # seconds left when she starts to groan
const GLOW := Color("58e0cf")
const GALLEON_CLOTH := Color("5f6f63")

var number := 0 # which one it is. Everything about her comes from it.
var heading := 0.0
var age := 0.0
var chest_gold := 0
var is_emptied := false
var has_groaned := false
var chest := Spot.make("Lift the drowned chest", Vector3.UP * 0.35, _ask_for_chest, 2.8)
var piece := Spot.make("Take what's in his hand", Vector3.UP * 0.55, _ask_for_piece, 3.0)
var wants_chest := Callable() # called when you reach for them
var wants_piece := Callable()

var _shape := ShipShape.new(TYPE)
var _chest_model := MeshInstance3D.new()
var _piece_model := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _halo := OmniLight3D.new() # makes her easy to find at night
var _bubbles := 0.0


## Draws the coral, which takes a while. Any thread can do it.
static func get_ready() -> void:
	for look in LOOKS:
		Kit.draft("drowned_%d" % look, _draw_reef)


static func make(which: int, where: Vector3, facing: float) -> SunkenWreck:
	var wreck := SunkenWreck.new()
	wreck.number = which
	wreck.heading = facing
	wreck.position = Vector3(where.x, 0.0, where.z)
	return wreck


func _ready() -> void:
	sync_to_physics = false
	var luck := RandomNumberGenerator.new()
	luck.seed = number
	chest_gold = luck.randi_range(110, 210)
	var ship := ShipModel.new()
	add_child(ship)
	ship.build(TYPE, Color.WHITE, GALLEON_CLOTH, 0, ShipPaint.Style.WRECKED)
	ship.set_sails(0.55)
	var reef := Kit.part("drowned_%d" % (number % LOOKS), _draw_reef)
	reef.visibility_range_end = 320.0
	add_child(reef)
	_make_solid(ship.get_node("Hull").mesh)

	var wall := _shape.z(ShipShape.STERN_DECK, 0.0) - 0.1
	var deck := _shape.deck_y(0.34)
	var at_the_wall := Basis(Vector3.BACK, 0.04)
	_chest_model.mesh = Wares.mesh(Wares.DROWNED)
	_chest_model.transform = Transform3D(at_the_wall * Basis(Vector3.UP, PI + 0.25), Vector3(1.95, deck, wall - 0.55))
	chest.position += _chest_model.position
	add_child(_chest_model)
	add_child(chest)
	var glint := Glint.make(Vector3.UP * 0.75)
	_chest_model.add_child(glint)

	var captain := Person.make(Person.Kind.SKELETON, 5, Person.Pose.SIT)
	captain.rank = 5
	captain.position = Vector3(0.1, deck, wall - 0.3)
	add_child(captain)
	_piece_model.position = captain.position + Vector3(0.0, 0.62, -0.5)
	_piece_model.rotation = Vector3(-1.1, 0.4, 0.0)
	_piece_model.scale = Vector3.ONE * 1.5
	_piece_model.add_child(Glint.make(Vector3.UP * 0.2))
	piece.pull = 0.5
	piece.position += captain.position + Vector3(0.0, 0.0, -0.4)
	add_child(_piece_model)
	add_child(piece)
	_light.light_color = GLOW
	_light.light_energy = 1.5
	_light.omni_range = 11.0
	_light.position = Vector3(0.9, deck + 1.7, wall - 2.2)
	add_child(_light)
	_halo.light_color = GLOW
	_halo.omni_range = 24.0
	_halo.omni_attenuation = 0.7
	_halo.position = Vector3(0.0, 11.0, 3.0)
	add_child(_halo)
	_settle(0.0)


## The trimesh of a whole ship is a lot to walk on, but it's the only thing that fits her curves.
func _make_solid(hull: ArrayMesh) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = hull.create_trimesh_shape()
	add_child(shape)


## Which piece of the key he's holding, or -1 if he's got nothing for you.
func show_piece(which: int) -> void:
	_piece_model.visible = which >= 0
	piece.enabled = which >= 0
	if which >= 0:
		_piece_model.mesh = Kit.mesh("key_piece_%d" % which, OreMaker.key_piece.bind(which))


func empty() -> void:
	is_emptied = true
	_chest_model.hide()
	chest.enabled = false


func is_up() -> bool:
	return age >= RISING and age < RISING + STAYS


func is_gone() -> bool:
	return age >= RISING + STAYS + SINKING


func seconds_left() -> float:
	return RISING + STAYS - age


## Call this every frame, before anybody moves.
func carry_on(ocean: Ocean, delta: float) -> void:
	age += delta
	if age < RISING:
		_settle(1.0 - pow(1.0 - age / RISING, 2.6))
	elif is_up():
		_settle(1.0)
	else:
		_settle(1.0 - pow(clampf((age - RISING - STAYS) / SINKING, 0.0, 1.0), 2.2))
	_light.light_energy = 1.1 + 0.35 * sin(age * 1.7) + 3.0 * Weather.darkness
	_halo.light_energy = (2.6 + 0.5 * sin(age * 0.9)) * Weather.darkness
	_halo.visible = Weather.darkness > 0.02
	_bubbles -= delta
	if _bubbles <= 0.0:
		_foam(ocean)


## 0 is at the bottom of the sea and 1 is as far up as she comes.
func _settle(up: float) -> void:
	var sway := 0.012 * sin(age * 0.55) * up
	var tilt := Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, PITCH * lerpf(1.9, 1.0, up) + sway * 0.5) * Basis(Vector3.BACK, ROLL + sway)
	transform = Transform3D(tilt, Vector3(position.x, lerpf(HIGH - DEEP, HIGH, up) + 0.1 * sin(age * 0.8) * up, position.z))


## The sea boils round her while she's moving, and a few bubbles come up the rest of the time.
func _foam(ocean: Ocean) -> void:
	var is_moving := not is_up()
	_bubbles = randf_range(0.1, 0.22) if is_moving else randf_range(0.8, 2.2)
	var out := Vector3(randf_range(-1.0, 1.0) * TYPE.beam * (0.75 if is_moving else 0.6), 0.0, randf_range(-0.35, 0.5) * TYPE.length)
	var where := Basis(Vector3.UP, heading) * out + Vector3(position.x, 0.0, position.z)
	where.y = ocean.height_at(where) - 0.2
	Burst.splash(get_parent(), where, randf_range(1.0, 2.1) if is_moving else randf_range(0.25, 0.5))


## Ships go round her. Returns how fast one hit her, or 0.
func ward_off(ship: Ship) -> float:
	var along := Vector2(sin(heading), cos(heading)) * (TYPE.length - TYPE.beam) * 0.5
	var middle := Vector2(position.x, position.z)
	var theirs := ship.keel_ends()
	var closest := Geometry2D.get_closest_points_between_segments(theirs[0], theirs[1], middle - along, middle + along)
	var gap := closest[0] - closest[1]
	var overlap := (TYPE.beam + ship.type.beam) * 0.5 - gap.length()
	if overlap <= 0.0:
		return 0.0
	var impact := absf(ship.speed)
	if gap.length() < 0.01: # right across her, so off to the side it's mostly on
		gap = along.orthogonal() * (1.0 if (Vector2(ship.position.x, ship.position.z) - middle).dot(along.orthogonal()) >= 0.0 else -1.0)
	gap = gap.normalized() * overlap
	ship.bounce(Vector3(gap.x, 0.0, gap.y))
	return impact


## How far up the rail is for somebody swimming right next to her. It's 0 where they can't reach it.
func climb_from(feet: Vector3) -> float:
	var spot := to_local(feet)
	var along := 0.5 - spot.z / TYPE.length
	if along < ShipShape.STERN_DECK or along > 1.0:
		return 0.0
	var rise := to_global(Vector3(spot.x, _shape.rail_y(along), spot.z)).y - feet.y
	return maxf(rise, 0.1) if rise < OVER else 0.0


func _ask_for_chest() -> void:
	if wants_chest.is_valid():
		wants_chest.call(self)


func _ask_for_piece() -> void:
	if wants_piece.is_valid():
		wants_piece.call(self)


# --- What's grown on her --------------------------------------------------------------

static func _draw_reef(model: MeshMaker) -> void:
	var shape := ShipShape.new(TYPE)
	var luck := model.random
	for side: float in [-1.0, 1.0]:
		for i in 6: # out of the sides
			var t := lerpf(0.02, 0.72, (i + luck.randf()) / 6.0)
			var y := luck.randf_range(-0.9, shape.deck_y(t) * 0.95)
			var spot := shape.side(t, y)
			var out := shape.out(t, y)
			out = (out + Vector3.UP * 0.55).normalized()
			_grow(model, Vector3(spot.x * side, spot.y, spot.z), Vector3(out.x * side, out.y, out.z), luck.randf_range(1.3, 2.3), 3)
		for i in 7: # along the rail, with weed hanging off it
			var t := lerpf(0.03, 0.9, (i + luck.randf()) / 7.0)
			var spot := shape.side(t, shape.rail_y(t, t < ShipShape.STERN_DECK))
			spot.x = (spot.x - 0.08) * side
			if i % 2 == 0:
				_grow(model, spot, Vector3(side * 0.3, 1.0, 0.0), luck.randf_range(0.8, 1.3), 2)
			var drop := spot + Vector3(side * 0.1, 0.05, 0.3)
			Coral.grow(model, Coral.Kind.WEED, Transform3D(Basis(Vector3.BACK, PI + side * 0.08), drop), luck.randf_range(0.9, 1.8), Coral.WEEDS[luck.randi() % Coral.WEEDS.size()])
		for i in 7:
			var t := luck.randf_range(0.05, 0.8)
			var spot := shape.side(t, luck.randf_range(-0.4, shape.deck_y(t)))
			var out := shape.out(t, spot.y)
			Coral.grow(model, Coral.Kind.BARNACLES, Coral.on(Vector3(spot.x * side, spot.y, spot.z), Vector3(out.x * side, out.y, out.z), luck.randf() * TAU), luck.randf_range(1.0, 1.8), Color.WHITE)
	for i in 8: # on deck, but not where you walk
		var t := lerpf(0.36, 0.9, (i + 0.5) / 8.0)
		var across := (0.72 + 0.16 * luck.randf()) * (1.0 if i % 2 else -1.0)
		_grow(model, shape.on_deck(t, across), Vector3.UP, luck.randf_range(0.6, 1.2), 2)
	var back := shape.deck_y(0.1) + TYPE.stern_deck_height
	for spot: Vector3 in [Vector3(-2.0, back, shape.z(0.1, back)), Vector3(1.9, back, shape.z(0.14, back)), Vector3(0.4, back, shape.z(0.04, back))]:
		_grow(model, spot, Vector3.UP, luck.randf_range(1.1, 1.7), 3)
	var wall := shape.z(ShipShape.STERN_DECK, 0.0) - 0.1
	_grow(model, Vector3(shape.half_width(ShipShape.STERN_DECK) - 0.45, shape.deck_y(0.34), wall - 0.4), Vector3.UP, 1.1, 3) # behind the chest
	for i in 4:
		Coral.grow(model, Coral.Kind.STAR, Coral.on(shape.on_deck(luck.randf_range(0.36, 0.8), luck.randf_range(-0.5, 0.5)), Vector3.UP, luck.randf() * TAU), 0.42, [Coral.ORANGE, Coral.RED, Coral.PURPLE][i % 3])
	for i in TYPE.masts:
		var foot := shape.mast_foot(i)
		for j in 2:
			var turn := luck.randf() * TAU
			var out := Vector3(cos(turn), 0.5, sin(turn))
			_grow(model, foot + Vector3(cos(turn) * 0.2, luck.randf_range(0.2, 2.6), sin(turn) * 0.2), out, luck.randf_range(0.6, 1.1), 1)


static func _grow(model: MeshMaker, spot: Vector3, out: Vector3, size: float, count: int) -> void:
	Coral.clump(model, Coral.on(spot, out), size, size * 0.62, count, 0.75 if model.random.randf() < 0.4 else 0.0)
