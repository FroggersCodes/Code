@tool
class_name Village
extends Node3D
## What every village has: a pier, shops, prices, and paths for people to walk along. The
## scripts in world/villages/ add the rest. Each one shapes its own land and has its own kind
## of buildings, so no two are alike. Put one under an Island that has `harbor` ticked.
##
## The pier always sticks out of the island's +Z side, so turn the island to point it somewhere
## else.

const PIER_WIDTH := 3.8
const PIER_HEIGHT := 1.6
const PIER_REACH := 38.0 # metres past the shore
const BERTHS := 4 # one on each side of the pier, and two at anchor near the end of it
const PIER_BERTHS := 2
const ANCHORAGE := Vector2(17.0, 10.0) # how far those two are to the side of the pier, and past the end

## Shown on the start screen.
@export_multiline var about := ""
## Goods this village pays half as much again for.
@export var wants: Array[Good] = []

var island: Island
var pier_start := 0.0
var pier_end := 0.0
## Where each house's front door is.
var doors: Array[Vector3] = []
## Which way each of them faces. The first one is the inn.
var door_ways: Array[Vector3] = []
## Places people like to stop, each followed by what they look at while they're there.
var stops: Array[Vector3] = []
## Things people have to walk around: x, z and radius.
var blocks: Array[Vector3] = []
var center := Vector3.ZERO
## Where the chickens live: x, z and radius. No radius means no chickens.
var yard := Vector3.ZERO
## Where the shopkeepers stand. +Z points at their customers.
var trader_spot := Transform3D.IDENTITY
var map_spot := Transform3D.IDENTITY
var shipwright_spot := Transform3D.IDENTITY
var smith_spot := Transform3D.IDENTITY
## Where the one who knows about Captain Bell stands or sits. +Z points at you.
var story_spot := Transform3D.IDENTITY
## Where somebody's looking for a ship to join. +Z points at you.
var hand_spot := Transform3D.IDENTITY
## And who it is: "pell", "ines", "anselm" or "granny".
var storyteller := ""

var _model: MeshMaker
var _leaves: MeshMaker
var _details: MeshMaker # small things that you can't see from far away
var _random := RandomNumberGenerator.new()
var _decks: Array[Deck] = []
var _walks := AStar3D.new() # finds the way along the paths
var _walls: Array[Array] = [] # everything solid, so paths can go round it: [where it is, half its size]
var _joins: Array[Array] = [] # places to join to the paths once everything's up: [spot, path width]


## Somewhere to walk that isn't the ground: a pier, a bridge or a platform.
class Deck:
	var from: Vector3
	var to: Vector3
	var width: float

	func _init(starts: Vector3, ends: Vector3, how_wide: float) -> void:
		from = starts
		to = ends
		width = how_wide

	## The height of the deck over a spot, or minus infinity if it doesn't reach that far.
	func height_over(x: float, z: float, margin := 0.0) -> float:
		var way := Vector2(to.x - from.x, to.z - from.z)
		var length := way.length()
		way /= length
		var spot := Vector2(x - from.x, z - from.z)
		var along := spot.dot(way)
		if along < -margin or along > length + margin or absf(spot.cross(way)) > width * 0.5 + margin:
			return -INF
		return lerpf(from.y, to.y, clampf(along / length, 0.0, 1.0))


# --- Filled in by each village --------------------------------------------------------

## Called by the island before anything is built, to make room for the village.
func shape_land(_on_island: Island) -> void:
	pass


## Puts everything up. The pier's length is already known.
func _lay_out() -> void:
	pass


# --- Asking about it ------------------------------------------------------------------

## Where a ship ties up: beside the pier with its bow pointing out to sea. You nearly always get
## the first one, but friends need somewhere to tie up as well.
func berth(type: ShipType, which := 0) -> Vector3:
	var side := 1.0 if which % 2 == 0 else -1.0
	if which >= PIER_BERTHS:
		return to_global(Vector3(side * ANCHORAGE.x, 0.0, pier_end + ANCHORAGE.y + type.length * 0.5))
	return to_global(Vector3((PIER_WIDTH * 0.5 + type.beam * 0.5 + 1.0) * side, 0.0, pier_end - type.length * 0.5 - 1.0))


func berth_heading() -> float:
	return island.global_rotation.y + PI


## Where you appear on the pier, next to a ship in its berth. If it's at anchor, you come ashore at
## the end.
func arrival(type: ShipType, which := 0) -> Vector3:
	return to_global(Vector3(0.0, PIER_HEIGHT, pier_end - (2.2 if which >= PIER_BERTHS else type.length * 0.62 + 1.0)))


## On the pier, where you first set foot, a few steps away from you.
func guide_spot() -> Transform3D:
	var arrives := to_local(arrival(preload("res://ship/sloop.tres")))
	return Transform3D(Basis.IDENTITY, arrives + Vector3(1.0, 0.0, -2.9)).looking_at(arrives + Vector3(-1.6, 0.0, 4.0), Vector3.UP, true)


## What the trader pays for one. `worth` is for things that aren't all worth the same, like chests.
func price_of(good: Good, worth := -1) -> int:
	return roundi((good.value if worth < 0 else worth) * (1.5 if good in wants else 1.0))


func harbor() -> Vector3:
	return to_global(Vector3(0.0, 0.0, pier_end))


## The height people walk at, counting piers and bridges as ground.
func floor_at(x: float, z: float) -> float:
	var height := island.ground(x, z)
	for deck in _decks:
		height = maxf(height, deck.height_over(x, z))
	return height


## True if there's a pier or a platform here, whether you're on it or under it.
func is_on_pier(point: Vector3, margin: float) -> bool:
	return deck_height(point, margin) > -INF


func deck_height(point: Vector3, margin: float) -> float:
	var spot := to_local(point)
	var highest := -INF
	for deck in _decks:
		highest = maxf(highest, deck.height_over(spot.x, spot.z, margin))
	return highest


## The way from one place to another along the paths. Heights are left out.
func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	from.y = 0.0
	to.y = 0.0
	var way := _walks.get_point_path(_walks.get_closest_point(from), _walks.get_closest_point(to))
	way.append(to)
	return way


# --- Building it ----------------------------------------------------------------------

## Called by the island once its ground is ready.
func build_on(on_island: Island) -> void:
	add_to_group("villages")
	island = on_island
	for list: Array in [doors, door_ways, stops, blocks, _decks, _walls, _joins]:
		list.clear()
	_walks.clear()
	_random.seed = island.shape_seed
	_model = MeshMaker.new(island.shape_seed)
	_leaves = MeshMaker.new(island.shape_seed)
	_details = MeshMaker.new(island.shape_seed)
	for maker: MeshMaker in [_model, _leaves, _details]:
		maker.area = 36.0
	var shore := island.shore(Vector2.DOWN) # Vector2.DOWN is +Z seen from above
	pier_start = shore - 13.0
	pier_end = shore + PIER_REACH
	_lay_out()
	_hang_sign(doors[0], door_ways[0])
	_find_hand_spot({"Saltwick": smith_spot, "Port Ember": smith_spot, "Heron's Rest": story_spot}.get(island.display_name, shipwright_spot))
	_join_up()
	for piece in _model.pieces():
		island.add_part(piece, "Buildings")
	for piece in _leaves.pieces(MeshMaker.LEAVES):
		island.add_part(piece, "Greenery")
	for piece in _details.pieces():
		piece.visibility_range_end = 130.0
		piece.visibility_range_end_margin = 10.0
		island.add_part(piece, "Details")


## Moves the brushes to a spot on the ground, with the front facing another spot.
func _stand(x: float, z: float, face_x: float, face_z: float) -> void:
	_stand_at(island.on_ground(x, z), Vector3(face_x, 0.0, face_z))


func _stand_at(spot: Vector3, facing: Vector3) -> void:
	_model.place = Transform3D(Basis(Vector3.UP, atan2(facing.x - spot.x, facing.z - spot.z)), spot)
	_details.place = _model.place
	_leaves.place = _model.place


## Moves only the brush for small things, measured from where the others are, and hands it over.
func _small(where := Vector3.ZERO, turned := 0.0) -> MeshMaker:
	_details.place = _model.place * Transform3D(Basis(Vector3.UP, turned), where)
	return _details


## Makes a box solid. It's measured from where the brush is.
func _solid(middle: Vector3, size: Vector3) -> void:
	_solid_floor(middle, size)
	_walls.append([_model.place * Transform3D(Basis.IDENTITY, middle), size * 0.5])


## The same, but for something you walk over or under, so paths can cross it.
func _solid_floor(middle: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	island.add_solid(box, _model.place * Transform3D(Basis.IDENTITY, middle))


## Sets out cannonballs, wood and sailcloth beside the stall you've just made, this far from
## the middle of it.
func _supplies_beside(away: float) -> void:
	var stall := _model.place
	_model.place = stall * Transform3D(Basis.IDENTITY, Vector3(away, 0.0, 0.0))
	Stores.display(_model)
	_solid(Vector3(0.0, 0.4, 0.0), Vector3(2.0, 0.9, 2.2))
	_model.place = stall


func _solid_pole(foot: Vector3, radius: float, high: float) -> void:
	_walls.append([_model.place * Transform3D(Basis.IDENTITY, foot), Vector3(radius, high, radius)])
	var pole := CylinderShape3D.new()
	pole.radius = radius
	pole.height = high
	island.add_solid(pole, _model.place * Transform3D(Basis.IDENTITY, foot + Vector3.UP * high * 0.5))


## Something people have to walk round, in front of the brush.
func _block(spot: Vector3, radius: float) -> void:
	var where := _model.place * spot
	blocks.append(Vector3(where.x, where.z, radius))


func _lamp(where: Vector3, reach: float, bright := 1.6) -> void:
	island.add_part(Lamp.make(where, reach, bright), "Lamp")


func _smoke(where: Vector3) -> void:
	var smoke := Smoke.make(1.5, 1.3, 6.5, 14, Color("b9b6b0"))
	smoke.visibility_range_end = 320.0
	smoke.position = _model.place * where
	island.add_part(smoke, "Smoke")


func _fire(where: Vector3, size: float) -> void:
	var fire := Fire.new()
	fire.size = size
	fire.position = _model.place * where
	island.add_part(fire, "Fire")


## Joins places up with a path. People walk along it, and it wears into the ground unless
## `width` is 0. Paths that share a place are joined there.
func _path(spots: PackedVector3Array, width := 3.0) -> void:
	var before := -1
	for i in spots.size():
		var spot := spots[i] * Vector3(1, 0, 1)
		var here := _walks.get_closest_point(spot)
		if here < 0 or _walks.get_point_position(here).distance_to(spot) > 0.8:
			here = _walks.get_available_point_id()
			_walks.add_point(here, spot)
		if before >= 0 and before != here:
			_walks.connect_points(before, here)
			if width > 0.0:
				var a := _walks.get_point_position(before)
				var b := _walks.get_point_position(here)
				island.add_path(Vector2(a.x, a.z), Vector2(b.x, b.z), width)
		before = here


## Joins a new place to the closest path that you can walk straight to.
func _join_path(spot: Vector3, width := 2.0) -> void:
	_joins.append([spot * Vector3(1, 0, 1), width])


func _join_up() -> void:
	for join in _joins:
		var spot: Vector3 = join[0]
		var closest := Vector3.INF
		for id in _walks.get_point_ids():
			var there := _walks.get_point_position(id)
			if there.distance_squared_to(spot) < closest.distance_squared_to(spot) and is_open_way(there, spot):
				closest = there
		if closest == Vector3.INF:
			push_warning("%s has no way to %s" % [island.display_name, spot])
			closest = _walks.get_point_position(_walks.get_closest_point(spot))
		_path(PackedVector3Array([closest, spot]), join[1])


## True if you can walk straight from one spot to another without bumping into anything or
## falling off anything.
func is_open_way(from: Vector3, to: Vector3) -> bool:
	for wall in _walls:
		var into: Transform3D = wall[0].affine_inverse()
		var a := into * Vector3(from.x, wall[0].origin.y, from.z)
		var b := into * Vector3(to.x, wall[0].origin.y, to.z)
		var half: Vector3 = wall[1] + Vector3(0.35, 0.0, 0.35)
		if AABB(Vector3(-half.x, -1000.0, -half.z), Vector3(half.x * 2.0, 2000.0, half.z * 2.0)).intersects_segment(a, b):
			return false
	var steps := ceili(World.flat_distance(from, to) / 0.5)
	var before := floor_at(from.x, from.z)
	for i in range(1, steps + 1):
		var spot := from.lerp(to, float(i) / steps)
		var height := floor_at(spot.x, spot.z)
		if height < 0.2 or absf(height - before) > 0.62:
			return false
		before = height
	return true


## Everything wrong with the paths, for the tests: walls in the way, gaps, and places you can't get to.
func path_problems() -> PackedStringArray:
	var bad := PackedStringArray()
	var start := _walks.get_closest_point(Vector3(0.0, 0.0, pier_start))
	for id in _walks.get_point_ids():
		var here := _walks.get_point_position(id)
		if _walks.get_id_path(start, id).is_empty():
			bad.append("no way to %s" % here.round())
		for other in _walks.get_point_connections(id):
			var there := _walks.get_point_position(other)
			if id < other and not is_open_way(here, there):
				bad.append("something between %s and %s" % [here.round(), there.round()])
	return bad


## A place people like to stop at, and what they look at there.
func _stop(spot: Vector3, facing: Vector3) -> void:
	stops.append(spot)
	stops.append(facing)


## Finds somewhere to stand next to a shop, for whoever's looking for a ship to join.
func _find_hand_spot(shop: Transform3D) -> void:
	for off: Vector3 in [Vector3(-3.4, 0.0, 1.9), Vector3(3.4, 0.0, 1.9), Vector3(-3.9, 0.0, 0.9), Vector3(3.9, 0.0, 0.9), Vector3(-3.0, 0.0, 3.4), Vector3(3.0, 0.0, 3.4), Vector3(-4.8, 0.0, 2.6), Vector3(4.8, 0.0, 2.6)]:
		var spot := shop * off
		var front := shop * (off * Vector3(0.8, 1.0, 1.0) + Vector3(0.0, 0.0, 2.3))
		if blocks.any(func(block: Vector3) -> bool: return Vector2(block.x - spot.x, block.y - spot.z).length() < block.z + 0.9):
			continue
		if is_open_way(spot, front) and is_open_way(spot, spot + shop.basis.x * 0.9) and is_open_way(spot, spot - shop.basis.x * 0.9) and is_open_way(spot, spot - shop.basis.z * 0.7):
			spot.y = floor_at(spot.x, spot.z)
			hand_spot = Transform3D(Basis.IDENTITY, spot).looking_at(Vector3(front.x, spot.y, front.z), Vector3.UP, true)
			blocks.append(Vector3(spot.x, spot.z, 0.7))
			_join_path(front, 0.0)
			return


## Somebody from the story belongs here, right in front of the brush. People stop `away` metres from them.
func _tell_story(who: String, where := Vector3.ZERO, away := 2.3) -> void:
	storyteller = who
	story_spot = _model.place * Transform3D(Basis.IDENTITY, where)
	_block(where, 0.7)
	var listening := story_spot * Vector3(0.0, 0.0, away)
	_join_path(listening, 2.0)
	_stop(listening, story_spot.origin)


## Remembers a front door, `out` metres in front of the brush, and joins it to the path.
func _front_door(x: float, z: float) -> void:
	var step := _model.place * Vector3(x, 0.0, z + 1.2)
	doors.append(step)
	door_ways.append(_model.place.basis.z)
	_join_path(step, 1.8)


## A sign with a moon on it, so you know where you can get some sleep.
func _hang_sign(door: Vector3, way: Vector3) -> void:
	var foot := door + way.cross(Vector3.UP) * 1.35 + way * 0.25
	foot.y = floor_at(foot.x, foot.z)
	_stand_at(foot, foot + way)
	_model.use(Surface.WOOD, Buildings.TIMBER).spar(Vector3(0.0, -0.4, 0.0), Vector3(0.0, 2.75, 0.0), 0.075, 0.06, 8)
	_model.spar(Vector3(0.0, 2.6, 0.0), Vector3(-1.0, 2.6, 0.0), 0.045, 0.035, 7)
	_model.spar(Vector3(0.0, 2.15, 0.0), Vector3(-0.42, 2.58, 0.0), 0.03, 0.03, 6)
	for x: float in [-0.32, -0.88]:
		_model.use(Surface.IRON, Buildings.IRON).spar(Vector3(x, 2.6, 0.0), Vector3(x, 2.36, 0.0), 0.012, 0.012, 5)
	_model.use(Surface.WOOD, Buildings.PLANK.darkened(0.25)).box(Vector3(-0.6, 2.06, 0.0), Vector3(0.84, 0.62, 0.06), 0.015)
	_model.use(Surface.PAINTED, Color("22344c")).box(Vector3(-0.6, 2.06, 0.0), Vector3(0.74, 0.52, 0.075), 0.01)
	_model.use(Surface.PLAIN, Color("f2d27a"))
	for side: float in [-1.0, 1.0]:
		for i in 10: # a crescent
			var ring := func(j: int, inside: bool) -> Vector3:
				var angle := lerpf(0.75, TAU - 0.75, j / 10.0)
				var out := Vector2(cos(angle), sin(angle)) * 0.19
				if inside:
					out = Vector2(0.075, 0.0) + (out - Vector2(0.075, 0.0)) * lerpf(1.0, 0.62, sin(PI * j / 10.0))
				return Vector3(-0.6 + out.x * side, 2.06 + out.y, 0.041 * side)
			_model.quad(ring.call(i, false), ring.call(i + 1, false), ring.call(i + 1, true), ring.call(i, true), Vector3.BACK * side)
		for star: Vector2 in [Vector2(0.13, 0.12), Vector2(0.22, -0.02), Vector2(0.15, -0.13)]:
			_model.box(Vector3(-0.6 + star.x * side, 2.06 + star.y, 0.04 * side), Vector3(0.035, 0.035, 0.008))
	_model.place = Transform3D.IDENTITY


# --- Piers, bridges and platforms -----------------------------------------------------

## Planks from one place to another that you can walk on.
func _boardwalk(from: Vector3, to: Vector3, width: float, wood := Buildings.PLANK, posts_every := 4.5) -> void:
	_decks.append(Deck.new(from, to, width))
	var length := from.distance_to(to)
	_model.place = Transform3D(Basis.looking_at(to - from), from) # -Z runs along it
	_solid_floor(Vector3(0.0, -0.15, length * -0.5), Vector3(width, 0.3, length))
	var boards := maxi(roundi(length / 0.33), 1)
	var deep := length / boards
	for i in boards:
		var shade := 1.0 - _random.randf() * 0.16
		_model.along = Vector3.RIGHT
		_model.use(Surface.PLANKS, Color(wood.r * shade, wood.g * shade, wood.b * shade))
		_model.grain = 0.8
		_model.box(Vector3(_random.randf_range(-0.04, 0.04), -0.035 - _random.randf() * 0.012, -(i + 0.5) * deep),
				Vector3(width + _random.randf_range(-0.05, 0.08), 0.07, deep - 0.018), 0.008)
	_model.grain = 1.0
	_model.along = Vector3.ZERO
	_model.use(Surface.WOOD, wood.darkened(0.35))
	for x: float in [-0.4, 0.4]:
		_model.box(Vector3(x * width, -0.17, length * -0.5), Vector3(0.18, 0.2, length))
	if posts_every <= 0.0:
		return
	var count := maxi(roundi(length / posts_every), 1)
	for i in count + 1:
		var z := -0.3 - (length - 0.6) * i / count
		for side: float in [-1.0, 1.0]:
			_post(Vector3(side * (width * 0.5 - 0.12), -0.05, z), wood.darkened(0.3))
		_model.use(Surface.WOOD, wood.darkened(0.3)).box(Vector3(0.0, -0.3, z), Vector3(width + 0.1, 0.18, 0.2))


## A post from under a deck down into the ground or the seabed.
func _post(top: Vector3, color: Color, radius := 0.14) -> void:
	var where := _model.place * top
	var depth := where.y - island.ground(where.x, where.z)
	if depth > 0.1:
		_model.use(Surface.WOOD, color).spar(top - Vector3.UP * (minf(depth, 7.0) + 0.6), top, radius * 1.1, radius)


## A way up out of the water onto the edge of a deck. `out` points away from the deck.
func _ladder(edge: Vector3, out: Vector3, wood := Buildings.PLANK) -> void:
	_model.place = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), Vector3(edge.x, 0.0, edge.z) + out * 0.16)
	Ladder.draw(_model, Ladder.DEEP, edge.y, wood.darkened(0.1))
	Ladder.draw_posts(_model, edge.y, wood)
	var ladder := Ladder.make(edge.y, 0.75)
	ladder.transform = _model.place
	island.add_part(ladder, "Ladder")
	_model.place = Transform3D.IDENTITY


## Gets you up onto a deck from the ground.
func _ramp(foot: Vector3, top: Vector3, width: float, wood := Buildings.PLANK) -> void:
	foot.y = island.ground(foot.x, foot.z) - 0.05
	_boardwalk(foot, top, width, wood, 0.0)


## The pier your ship ties up to.
func _pier(wood := Buildings.PLANK, ramp := true) -> void:
	_boardwalk(Vector3(0.0, PIER_HEIGHT, pier_start), Vector3(0.0, PIER_HEIGHT, pier_end), PIER_WIDTH, wood)
	if ramp:
		_ramp(Vector3(0.0, 0.0, pier_start - 2.8), Vector3(0.0, PIER_HEIGHT, pier_start + 0.02), PIER_WIDTH, wood)
	_dress_pier(wood)


## Mooring posts, ropes, lamps and cargo.
func _dress_pier(wood: Color) -> void:
	_model.place = Transform3D.IDENTITY
	_details.place = Transform3D.IDENTITY
	for i in 6:
		var z := pier_end - 0.6 - i * 6.0
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(side * (PIER_WIDTH * 0.5 - 0.16), PIER_HEIGHT - 0.6, z)
			_model.use(Surface.WOOD, wood.darkened(0.35)).lathe(foot, PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.14, 1.05), Vector2(0.16, 1.08), Vector2(0.15, 1.18), Vector2(0.0, 1.22)]), 10)
			if i % 2 == 0:
				_details.use(Surface.ROPE, Buildings.ROPE)
				for turn in 3:
					_details.lathe(foot + Vector3.UP * (0.68 + turn * 0.06), PackedVector2Array([Vector2(0.145, 0.0), Vector2(0.185, 0.03), Vector2(0.145, 0.06)]), 10)
	for i in 3:
		_model.place = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(PIER_WIDTH * -0.5 + 0.16, PIER_HEIGHT, pier_end - 3.0 - i * 15.0))
		Buildings.lamp_post(_model)
	_lamp(Vector3(0.0, PIER_HEIGHT + 2.6, pier_end - 11.0), 17.0)
	_model.place = Transform3D.IDENTITY
	for spot: Vector2 in [Vector2(-1.35, 10.5), Vector2(-1.3, 11.3), Vector2(-1.38, 26.4)]:
		var foot := Vector3(spot.x, PIER_HEIGHT, pier_start + spot.y)
		Buildings.barrel(_model, foot)
		_solid(foot + Vector3.UP * 0.45, Vector3(0.62, 0.9, 0.62))
	for box: Vector3 in [Vector3(-1.3, 0.4, 25.3), Vector3(-1.38, 0.35, 12.3), Vector3(-1.32, 1.1, 25.35)]:
		var size := 0.8 if box.y < 1.0 else 0.6
		Buildings.crate(_model, Vector3(box.x, PIER_HEIGHT + box.y, pier_start + box.z), size, box.z)
		_solid(Vector3(box.x, PIER_HEIGHT + box.y, pier_start + box.z), Vector3.ONE * size)
	Buildings.coil(_details, Vector3(1.35, PIER_HEIGHT, pier_end - 1.6))
	Buildings.coil(_details, Vector3(-1.3, PIER_HEIGHT, pier_end - 15.0))
	# Rolls of rope keep ships off the wood.
	_details.use(Surface.ROPE, Color("9a8358"))
	for i in 6:
		var z := pier_end - 2.0 - i * 5.0
		_details.spar(Vector3(PIER_WIDTH * 0.5 + 0.16, 0.35, z), Vector3(PIER_WIDTH * 0.5 + 0.16, 1.3, z), 0.16, 0.16, 10)
	for side: float in [-1.0, 1.0]:
		for back: float in [4.3, 28.8]: # between the posts, and clear of where the gangplanks go
			_ladder(Vector3(side * PIER_WIDTH * 0.5, PIER_HEIGHT, pier_end - back), Vector3.RIGHT * side, wood)
	_ladder(Vector3(-0.6, PIER_HEIGHT, pier_end), Vector3.BACK, wood)
	island.keep_clear(0.0, pier_start, 8.0)
	_path(PackedVector3Array([Vector3(0.0, 0.0, pier_start + 19.0), Vector3(0.0, 0.0, pier_start + 4.0), Vector3(0.0, 0.0, pier_start - 3.5)]), 0.0)
	_stop(Vector3(-1.3, 0.0, pier_start + 19.0), Vector3(-30.0, 0.0, pier_start + 60.0)) # looking out to sea
