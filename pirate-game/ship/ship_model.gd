@tool
class_name ShipModel
extends Node3D
## Builds a ship from the numbers in a ShipType, so one script makes every ship. The bow points
## along -Z, which is "forward" in Godot. ShipShape works out the lines, HullMaker and
## RiggingMaker draw it, and this puts it together and moves the parts that move.

const SQUARE := 0.2 # metres, for finding the way round on deck
const EYE_HEIGHT := 1.7
const RAIL_HEIGHT := ShipShape.RAIL_HEIGHT
const PULL_UP := 0.3 # if your feet are this close to the top of the rail, you can get onto it
const GATE := ShipShape.GATE
const BLACK_FLAG := Color("1b1b1e")
const BONE_WHITE := Color("ece6d2")
const CLOTH := preload("res://ship/sail.tres")

## Where your eyes are when you stand at the wheel. build() works out all of these.
var eye := Vector3.ZERO
## Where the cannonballs come out on the right-hand side. The left side is a mirror image.
var muzzles: Array[Vector3] = []
var cannons: Cannons
## Places on deck for the crew to stand.
var crew_spots: Array[Vector3] = []
var lantern := Vector3.ZERO
## The middle of the opening in the right-hand rail, where the gangplank meets the deck. The left side has one as well.
var gangway := Vector3.ZERO
## The middle of the hatch to the hold.
var hatch := Vector3.ZERO
## Leaves room for treasure shelves below the back deck. Set it before build().
var has_shelves := false
## The ladders up to the two openings, left and right. Ships that don't want you aboard keep theirs hidden.
var ladders: Array[Ladder] = []

var _type: ShipType
var _shape: ShipShape
var _sails: Array[Sail] = []
var _out := 1.0 # how far out the sails are
var _holes := 0.0
var _square := ShaderMaterial.new() # the cloth of the square sails
var _jib := ShaderMaterial.new() # and of the three-cornered ones, which fill sideways
var _wheel: MeshInstance3D
var _flag: Flag
var _posts: Array[Vector3] = [] # x, z, radius of things you can't walk through
var _map: AStarGrid2D # where you can walk, once somebody wants to know
var _tall_posts := 0 # how many of them, from the start, you can't jump over either
var _bars: Array[MeshInstance3D] = [] # the gates in the rail, left and right
var _shut: Array[Transform3D] = [] # where they are when they're shut
var _open: Array[float] = [0.0, 0.0] # 1 when they're open


## The meshes for one design. Ships that look the same share them.
class Design:
	var hull: ArrayMesh
	var details: ArrayMesh
	var bar: ArrayMesh
	var ladder: ArrayMesh
	var wheel: ArrayMesh
	var cuts: Array[RiggingMaker.Cut] = []

static var _designs: Dictionary[int, Design] = {}


## Throws away the old model and builds a new one. `guns` is the number on each side. Only a
## sound ship gets a coat of paint.
func build(type: ShipType, hull_color: Color, cloth: Color, guns: int, style := ShipPaint.Style.SOUND, flag := Color.BLACK) -> void:
	for child in get_children():
		child.free()
	_sails.clear()
	_bars.clear()
	_shut.clear()
	ladders.clear()
	_type = type
	_shape = ShipShape.new(type)
	_lay_out(guns)
	var paint := ShipPaint.new(style)
	var design := _design(paint, guns)
	var hull := _add("Hull", design.hull)
	if style == ShipPaint.Style.SOUND:
		var coat: ShaderMaterial = MeshMaker.SOLID.duplicate()
		coat.set_shader_parameter("coat", Vector3(hull_color.r, hull_color.g, hull_color.b))
		hull.material_override = coat
	var details := _add("Details", design.details)
	details.visibility_range_end = 150.0
	details.visibility_range_end_margin = 10.0
	cannons = Cannons.new()
	cannons.name = "Cannons"
	add_child(cannons)
	cannons.fit(_shape, paint.wood.darkened(0.12), guns)
	_wheel = _add("Wheel", design.wheel)
	_wheel.position = _wheel_spot()
	for side: float in [-1.0, 1.0]:
		var bar := _add("Bar", design.bar)
		bar.transform = Transform3D(Basis(Vector3.UP, side * PI * 0.5), gangway * Vector3(side, 1.0, 1.0))
		_bars.append(bar)
		_shut.append(bar.transform)
		_hang_gate(_bars.size() - 1)
		var ladder := Ladder.make(gangway.y, LADDER_OUT + BODY_IN, get_parent() as Ship)
		ladder.transform = ladder_place(_shape, side)
		var rungs := MeshInstance3D.new()
		rungs.mesh = design.ladder
		ladder.add_child(rungs)
		add_child(ladder)
		ladders.append(ladder)
	_square = _canvas(style, cloth)
	_jib = _canvas(style, cloth)
	_holes = 0.0
	for cut in design.cuts:
		var sail := Sail.new(cut, _square if cut.roll else _jib)
		add_child(sail)
		_sails.append(sail)
	if style != ShipPaint.Style.WRECKED:
		_raise_flag(style, flag)


func _add(part_name: String, mesh: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	add_child(part)
	return part


## What the sails are made of. The skull only shows up on black ones.
func _canvas(style: ShipPaint.Style, color: Color) -> ShaderMaterial:
	var canvas: ShaderMaterial = CLOTH.duplicate()
	var ink := BONE_WHITE.darkened(0.08) if style == ShipPaint.Style.HAUNTED else Color("ff8a3c") if style == ShipPaint.Style.CINDER else color
	canvas.set_shader_parameter("dye", Vector3(color.r, color.g, color.b))
	canvas.set_shader_parameter("ink", Vector3(ink.r, ink.g, ink.b))
	canvas.set_shader_parameter("tatters", [0.0, 0.62, 1.0, 0.8][style])
	canvas.set_shader_parameter("ship_luck", fmod(get_instance_id() * 0.0137, 5.0))
	return canvas


func _design(paint: ShipPaint, guns: int) -> Design:
	var key := hash([_type.length, _type.beam, _type.deck_height, _type.stern_deck_height, _type.mast_height, _type.masts, guns, paint.style, has_shelves])
	if not _designs.has(key):
		var design := Design.new()
		var hull := HullMaker.new(_shape, paint, guns, has_shelves)
		# Sails start above your eyes so you can see the sea underneath them.
		var rigging := RiggingMaker.new(_shape, paint, hull.solid, hull.details, eye.y + 1.25)
		design.hull = hull.solid.build()
		design.details = hull.details.build()
		design.bar = HullMaker.draw_bar(paint)
		design.ladder = HullMaker.draw_ladder(paint, gangway.y)
		design.wheel = _draw_wheel(hull.solid, paint)
		design.cuts = rigging.cuts
		_designs[key] = design
	return _designs[key]


# --- Things that move -----------------------------------------------------------------

## Lets out the sails. 0 is rolled up, 1 is full.
func set_sails(amount: float) -> void:
	_out = amount
	for sail in _sails:
		sail.set_out(amount)


## How many cannonballs have been through each sail. In between whole numbers, the last hole
## is partly mended.
func set_holes(amount: float) -> void:
	if amount == _holes:
		return
	_holes = amount
	_square.set_shader_parameter("holes", amount)
	_jib.set_shader_parameter("holes", amount * 0.6)


## Turns the wheel. -1 is hard left, 1 is hard right.
func set_wheel(amount: float) -> void:
	if _wheel:
		_wheel.rotation.z = -amount * deg_to_rad(150.0)


## Fills the sails and points the flag away from the wind. The direction is in the world, not
## the ship.
func set_wind(wind: Vector2) -> void:
	if not is_inside_tree():
		return
	if _flag:
		_flag.set_wind(wind)
	var felt := (Vector3(wind.x, 0.0, wind.y) * global_basis).normalized() # as it blows across the deck
	var loose := lerpf(0.3, 1.0, _out)
	_square.set_shader_parameter("fill", lerpf(0.72, 1.12, clampf(0.5 - felt.z * 0.5, 0.0, 1.0)) * loose)
	_jib.set_shader_parameter("fill", clampf(-felt.x * 1.6, -1.0, 1.0) * loose)


# --- Walking on deck ------------------------------------------------------------------
# These all use the ship's own space, where the deck never moves.

## The height of the deck under a point.
func floor_at(point: Vector3) -> float:
	var t := _along(point.z)
	if t < ShipShape.STERN_DECK:
		return _shape.deck_y(t) + _type.stern_deck_height
	var stairs := _shape.stairs()
	if stairs.has_point(Vector2(point.x, point.z)):
		return _shape.deck_y(t) + _type.stern_deck_height * (point.z - stairs.position.y) / stairs.size.y
	return _shape.deck_y(t)


## Moves a point back inside the rails and out of masts and cannons. `plank_side` is 1 or -1 if there's a gangplank on
## that side, so you can walk out onto it.
func keep_on_deck(point: Vector3, radius: float, plank_side := 0.0) -> Vector3:
	point = keep_off_posts(point, radius, _posts.size())
	if has_shelves: # they're against the wall, so the way out is forwards
		var rack := _shape.rack().grow(radius)
		if rack.has_point(Vector2(point.x, point.z)) and point.z < _shape.z(ShipShape.STERN_DECK, 0.0) and not _shape.stairs().has_point(Vector2(point.x, point.z)):
			point.z = rack.position.y
	point.z = clampf(point.z, _shape.z(0.93, _type.deck_height), _shape.z(0.03, 0.0))
	var room := _room(_along(point.z), radius)
	if plank_side != 0.0 and point.x * plank_side > room:
		var aside := point.z - gangway.z
		if absf(aside) < GATE - radius + 0.14:
			point.z = gangway.z + clampf(aside, radius - GATE, GATE - radius)
			return point
	point.x = clampf(point.x, -room, room)
	return point


## Where to walk next to get from one spot on deck to another: round the masts and cannons, and by the stairs if one of
## them's up on the back deck.
func way_to(from: Vector3, to: Vector3) -> Vector3:
	if not _map:
		_draw_map()
	var start := _nearest_cell(from)
	var end := _nearest_cell(to)
	var path := _map.get_point_path(start, end)
	if path.size() < 2:
		return to
	var next := path[mini(2, path.size() - 1)]
	return Vector3(next.x, 0.0, next.y)


## False for corners that are closed off by barrels and the like.
func can_reach(spot: Vector3) -> bool:
	if not _map:
		_draw_map()
	var cell := _nearest_cell(spot)
	return Vector2(cell.x * SQUARE - spot.x, cell.y * SQUARE - spot.z).length() < 0.5 and not _map.get_id_path(_nearest_cell(gangway), cell).is_empty()


## Squares of deck, and which of them you can stand on.
func _draw_map() -> void:
	_map = AStarGrid2D.new()
	var edge := _shape.z(ShipShape.STERN_DECK, 0.0)
	var wide := ceili(_type.beam * 0.5 / SQUARE)
	var back := ceili(_shape.z(0.0, 0.0) / SQUARE)
	var front := floori(_shape.z(1.0, 0.0) / SQUARE)
	_map.region = Rect2i(-wide, front, wide * 2 + 1, back - front + 1)
	_map.cell_size = Vector2.ONE * SQUARE
	_map.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_map.update()
	var stairs := _shape.stairs()
	for x in range(-wide, wide + 1):
		for z in range(front, back + 1):
			var spot := Vector3(x, 0.0, z) * SQUARE
			var kept := keep_on_deck(spot, 0.22)
			var on_edge := absf(spot.z - edge) < SQUARE and (spot.x < stairs.position.x or spot.x > stairs.end.x)
			_map.set_point_solid(Vector2i(x, z), on_edge or Vector2(kept.x - spot.x, kept.z - spot.z).length() > 0.03)


func _nearest_cell(spot: Vector3) -> Vector2i:
	var middle := Vector2i(roundi(spot.x / SQUARE), roundi(spot.z / SQUARE))
	var best := middle.clamp(_map.region.position, _map.region.end - Vector2i.ONE)
	var closest := INF
	var is_up := spot.z > _shape.z(ShipShape.STERN_DECK, 0.0)
	for x in range(-5, 6):
		for z in range(-5, 6):
			var cell := middle + Vector2i(x, z)
			var away := Vector2(cell.x * SQUARE - spot.x, cell.y * SQUARE - spot.z).length_squared()
			if away < closest and _map.is_in_boundsv(cell) and not _map.is_point_solid(cell) and (cell.y * SQUARE > _shape.z(ShipShape.STERN_DECK, 0.0)) == is_up:
				closest = away
				best = cell
	return best


## The same, but only for things like masts that you can't jump over either.
func keep_off_posts(point: Vector3, radius: float, count := _tall_posts) -> Vector3:
	for i in count:
		var post := _posts[i]
		var away := Vector2(point.x - post.x, point.z - post.y)
		var gap := post.z + radius
		if away.length() < gap:
			away = away.normalized() * gap if away.length() > 0.001 else Vector2(0.0, gap)
			point.x = post.x + away.x
			point.z = post.y + away.y
	return point


## How far from the middle you can stand before you bump into the rail.
func _room(t: float, radius: float) -> float:
	return _shape.half_width(t) - ShipShape.RAIL_WIDTH - radius


## The top of the rail next to a spot on deck.
func rail_at(point: Vector3) -> float:
	var t := _along(point.z)
	return _shape.rail_y(t, t < ShipShape.STERN_DECK)


## What's under your feet. If they're high enough you can stand on the rail, and otherwise it's the deck.
func footing(point: Vector3, radius: float, plank_side := 0.0) -> float:
	var rail := rail_at(point)
	if point.y < rail - PULL_UP:
		return floor_at(point)
	var t := _along(point.z)
	if absf(point.x) < _room(t, radius) and point.z > _shape.z(0.93, _type.deck_height) and point.z < _shape.z(0.03, 0.0):
		return floor_at(point)
	if point.x * plank_side > 0.0 and absf(point.z - gangway.z) < GATE - 0.1:
		return floor_at(point) # the rail's been lifted out
	return rail


## Which way to move somebody next to the ship so they aren't inside her side, and how far. It's in the ship's own space.
func push_out(feet: Vector3, radius: float, plank_side := 0.0) -> Vector3:
	var t := _along(feet.z)
	if t > 1.06 or feet.z > _shape.z(0.0, maxf(feet.y, 0.0)) + radius or feet.y > rail_at(feet):
		return Vector3.ZERO
	var deck := _shape.deck_y(clampf(t, 0.0, 1.0))
	if feet.x * plank_side > 0.0 and absf(feet.z - gangway.z) < GATE and feet.y > deck - 0.5:
		var aside := feet.z - gangway.z # only the posts at the sides are in the way
		return Vector3(0.0, 0.0, clampf(aside, radius - GATE, GATE - radius) - aside)
	var widest := minf(feet.y + 1.3, deck) # the hull gets wider on the way up, and you're this tall
	if widest < _shape.keel_y(clampf(t, 0.0, 1.0)):
		return Vector3.ZERO # right underneath her
	var gap := _shape.side(clampf(t, 0.0, 1.0), widest).x + radius - absf(feet.x)
	if gap <= 0.0:
		return Vector3.ZERO
	var behind := _shape.z(0.0, maxf(widest, 0.0)) + radius - feet.z
	if behind < gap:
		return Vector3(0.0, 0.0, behind)
	return Vector3(gap if feet.x >= 0.0 else -gap, 0.0, 0.0)


const LADDER_OUT := 0.2 # metres from the side of the ship to the rungs
const BODY_IN := ShipShape.RAIL_WIDTH + 0.42 # and from there to where you stand when you've climbed over

## Where the ladder on one side goes, at the height of the sea. +Z points out from the ship.
static func ladder_place(shape: ShipShape, side: float) -> Transform3D:
	var t := shape.gate()
	return Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * (shape.half_width(t) + 0.04 + LADDER_OUT), 0.0, shape.z(t, 0.0)))


## Swings the gates in the rail open or shut, on the left and the right.
func open_up(left: bool, right: bool, delta: float) -> void:
	for side in 2:
		var is_open := right if side == 1 else left
		if _open[side] == float(is_open):
			continue
		_open[side] = move_toward(_open[side], float(is_open), delta * 3.0)
		_hang_gate(side)


## They're hinged at the front, so they swing in out of the way of the stairs.
func _hang_gate(side: int) -> void:
	var way := -1.0 if side == 0 else 1.0
	var hinge := Vector3(way * (ShipShape.GATE - 0.05), 0.0, -0.07)
	var turned := Basis(Vector3.UP, -way * 1.52 * smoothstep(0.0, 1.0, _open[side]))
	_bars[side].transform = _shut[side] * Transform3D(turned, hinge - turned * hinge)


## The place to stand at the side of the ship, right next to a spot on deck.
func at_the_rail(point: Vector3) -> Vector3:
	var spot := keep_on_deck(Vector3(signf(point.x) * _type.beam, point.y, point.z), 0.42)
	return Vector3(spot.x, floor_at(spot), spot.z)


## What you can't walk through: where it is, as x and z, and how far across it is from the middle.
## Where somebody stands to show you the way: on the back deck, just ahead of the wheel and to the left, so you can see
## them while you're steering.
func beside_the_wheel() -> Vector3:
	var stand := keep_on_deck(Vector3(eye.x - 1.5, 0.0, maxf(_shape.z(ShipShape.STERN_DECK, 0.0) + 0.55, eye.z - 1.45)), 0.3)
	return Vector3(stand.x, floor_at(stand), stand.z)


## The foot of the tallest mast.
func mast_at() -> Vector3:
	return _shape.mast_foot(0) if _type.masts < 3 else _shape.mast_foot(1)


func posts() -> Array[Vector3]:
	return _posts


## True if there's nothing within `room` metres of a spot on deck that you'd have to walk round.
func is_clear(point: Vector3, room: float) -> bool:
	var flat := Vector2(point.x, point.z)
	for post in _posts:
		if flat.distance_to(Vector2(post.x, post.y)) < post.z + room:
			return false
	if flat.distance_to(Vector2(hatch.x, hatch.z)) < _type.beam * 0.2 + room or flat.distance_to(Vector2(eye.x, eye.z)) < 0.5 + room:
		return false
	for side: float in [-1.0, 1.0]: # the way aboard
		if flat.distance_to(Vector2(gangway.x * side, gangway.z)) < 0.9 + room:
			return false
	if absf(point.z - _shape.z(ShipShape.STERN_DECK, 0.0)) < 0.3 + room: # the edge of the back deck
		return false
	return not _shape.stairs().grow(room).has_point(flat) and not _shape.rack().grow(room).has_point(flat)


## True if a point is over the deck rather than over the sea.
func is_over_deck(point: Vector3) -> bool:
	var t := _along(point.z)
	return t > 0.0 and t < 1.0 and absf(point.x) < _shape.half_width(t)


## How far along the ship a spot on deck is, from 0 at the stern to 1 at the bow.
func _along(z: float) -> float:
	var t := 0.5 - z / _type.length
	for i in 2: # the bow leans out, so home in on it
		var y := _shape.deck_y(t) + (_type.stern_deck_height if t < ShipShape.STERN_DECK else 0.0)
		t += (_shape.z(t, y) - z) / _type.length
	return t


## The steps up to the back deck, seen from above.
func _stairs() -> Rect2:
	return _shape.stairs()


func _lay_out(guns: int) -> void:
	_posts.clear()
	_map = null
	muzzles.clear()
	crew_spots.clear()
	# The wheel is right of centre so the mast doesn't hide what you're steering at.
	var back := _shape.deck_y(0.13) + _type.stern_deck_height
	eye = Vector3(_type.beam * 0.19, back + EYE_HEIGHT, _shape.z(0.13, 0.0))
	var middle := _shape.gate()
	gangway = Vector3(_shape.half_width(middle), _shape.deck_y(middle), _shape.z(middle, 0.0))
	lantern = Vector3(0.0, _shape.rail_y(0.0, true) + 1.0, _shape.z(0.0, back) + 0.1)
	hatch = _shape.hatch()
	for i in _type.masts:
		_posts.append(Vector3(0.0, _shape.mast_foot(i).z, 0.0155 * _type.mast_height + 0.06))
	_tall_posts = _posts.size()
	var size := _shape.gun_size()
	for t in _shape.guns(guns):
		var out := _shape.half_width(t)
		var z := _shape.z(t, _shape.deck_y(t) + 0.68 * size)
		muzzles.append(Vector3(out + 0.55, _shape.deck_y(t) + 0.68 * size, z))
		for side: float in [-1.0, 1.0]:
			_posts.append(Vector3((out - 0.62) * side, z, 0.44))
	for foot in _shape.barrels():
		_posts.append(Vector3(foot.x, foot.z, 0.3))
	if _type.masts > 1:
		_posts.append(Vector3(0.0, _shape.capstan().z, 0.5))
	_posts.append(Vector3(_wheel_spot().x, _wheel_spot().z - 0.1, 0.35))
	for spot: Vector2 in [Vector2(0.2, 0.7), Vector2(-0.22, 0.5), Vector2(0.24, 0.4), Vector2(0.1, 0.9), Vector2(-0.2, 0.74), Vector2(0.13, 0.56), Vector2(-0.08, 0.82)]:
		var stand := keep_on_deck(Vector3(_type.beam * spot.x, 0.0, _shape.z(spot.y, _type.deck_height)), 0.3)
		while not can_reach(stand) and spot.y > 0.4:
			spot.y -= 0.03
			stand = keep_on_deck(Vector3(_type.beam * spot.x, 0.0, _shape.z(spot.y, _type.deck_height)), 0.3)
		crew_spots.append(Vector3(stand.x, floor_at(stand), stand.z))


func _wheel_spot() -> Vector3:
	return eye + Vector3(0.0, -0.78, -1.15)


## Draws the stand along with the hull, and returns the wheel itself.
func _draw_wheel(hull: MeshMaker, paint: ShipPaint) -> ArrayMesh:
	var middle := _wheel_spot()
	var deck := middle.y - EYE_HEIGHT + 0.78
	for z: float in [-0.12, -0.52]:
		hull.use(Surface.WOOD, paint.wood)
		hull.box(Vector3(middle.x, (deck + middle.y) * 0.5 + 0.02, middle.z + z), Vector3(0.17, middle.y - deck + 0.16, 0.08))
		hull.box(Vector3(middle.x, deck + 0.05, middle.z + z), Vector3(0.46, 0.1, 0.13))
		paint.on_trim(hull).box(Vector3(middle.x, middle.y + 0.12, middle.z + z), Vector3(0.22, 0.05, 0.12))
	hull.use(Surface.WOOD, paint.dark).spar(middle + Vector3(0.0, 0.0, -0.6), middle, 0.035, 0.035, 10)
	hull.use(Surface.ROPE, Buildings.ROPE) # it winds up the ropes that pull the rudder
	for i in 6:
		hull.spar(middle + Vector3(0.0, 0.0, -0.46 + i * 0.052), middle + Vector3(0.0, 0.0, -0.41 + i * 0.052), 0.105, 0.105, 12)

	var wheel := MeshMaker.new(2)
	wheel.place = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	wheel.use(Surface.WOOD, paint.wood)
	wheel.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.405, -0.022), Vector2(0.42, -0.034), Vector2(0.475, -0.034), Vector2(0.49, -0.022), Vector2(0.49, 0.022), Vector2(0.475, 0.034), Vector2(0.42, 0.034), Vector2(0.405, 0.022), Vector2(0.405, -0.022)]), 32)
	wheel.use(Surface.POLISHED, paint.metal)
	for y: float in [-0.0365, 0.0315]:
		wheel.lathe(Vector3(0.0, y, 0.0), PackedVector2Array([Vector2(0.434, 0.0), Vector2(0.462, 0.0), Vector2(0.462, 0.005), Vector2(0.434, 0.005), Vector2(0.434, 0.0)]), 32)
	wheel.lathe(Vector3(0.0, -0.06, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.06, 0.0), Vector2(0.07, 0.015), Vector2(0.07, 0.105), Vector2(0.06, 0.12), Vector2(0.0, 0.125)]), 16)
	wheel.use(Surface.WOOD, paint.dark).lathe(Vector3(0.0, -0.045, 0.0), PackedVector2Array([Vector2(0.07, 0.0), Vector2(0.11, 0.012), Vector2(0.11, 0.078), Vector2(0.07, 0.09)]), 16)
	for i in 8:
		var angle := TAU * i / 8.0
		wheel.place = Transform3D(Basis(Vector3.BACK, angle), Vector3.ZERO)
		wheel.use(Surface.WOOD, paint.wood).lathe(Vector3(0.0, 0.1, 0.0), PackedVector2Array([Vector2(0.021, 0.0), Vector2(0.021, 0.04), Vector2(0.013, 0.06), Vector2(0.026, 0.13), Vector2(0.026, 0.17), Vector2(0.013, 0.24), Vector2(0.021, 0.27), Vector2(0.021, 0.32)]), 9)
		# One gold handle points straight up when the ship is steering straight.
		wheel.use(Surface.POLISHED if i == 0 else Surface.WOOD, paint.metal if i == 0 else paint.wood)
		wheel.lathe(Vector3(0.0, 0.48, 0.0), PackedVector2Array([Vector2(0.014, 0.0), Vector2(0.021, 0.02), Vector2(0.017, 0.035), Vector2(0.026, 0.09), Vector2(0.024, 0.135), Vector2(0.012, 0.155), Vector2(0.0, 0.157)]), 10)
	return wheel.build()


## Skeletons fly a big black flag with one of their own on it. Traders fly their own stripes.
func _raise_flag(style: ShipPaint.Style, color: Color) -> void:
	var high := _type.mast_height
	if style == ShipPaint.Style.HAUNTED or style == ShipPaint.Style.CINDER:
		_flag = Flag.make(Vector2(high * 0.34, high * 0.235), BLACK_FLAG, Flag.Emblem.SKELETON, BONE_WHITE, 0.32)
	elif color == Color.BLACK:
		_flag = Flag.make(Vector2(high * 0.21, high * 0.14), BLACK_FLAG, Flag.Emblem.SKULL)
	else:
		_flag = Flag.make(Vector2(high * 0.2, high * 0.12), color, Flag.Emblem.STRIPES)
	_flag.name = "Flag"
	add_child(_flag)
	_flag.position = _shape.mast_foot(0) + Vector3(0.0, _shape.mast_high(0) - 0.03, -0.0155 * high * 1.45)
