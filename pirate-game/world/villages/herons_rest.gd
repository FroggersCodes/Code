@tool
class_name HeronsRest
extends Village
## A village on stilts in a shallow lagoon: reed huts joined by boardwalks, lanterns, canoes,
## and a mangrove tree so big that it was there before anyone.

const WOOD := Color("8a7a66")
const REED := Color("b0986a")
const PALM_ROOF := Color("8d7a56")
const PAINTS: Array[Color] = [Color("2f7d7a"), Color("c0603a"), Color("d1a13d"), Color("7a4f7d"), Color("4f7f45")]

const LAGOON := Vector2(0.0, 62.0)
const MARKET_Z := 74.0
const HUT_DECK := 8.4 # how wide each hut's platform is
const TREE := Vector2(0.0, 17.0)
## The middle of each hut's platform.
const HUTS: Array[Vector2] = [Vector2(-17.5, 62), Vector2(17.5, 61), Vector2(-19.5, 47.5), Vector2(18.5, 46.5), Vector2(-19, 81)]


func shape_land(on_island: Island) -> void:
	island = on_island
	island.make_level(LAGOON.x, LAGOON.y, 32.0, -0.75, 0.32)
	island.make_level(TREE.x, TREE.y + 4.0, 11.0, 2.0, 0.6)


func _lay_out() -> void:
	# The whole village stands in the water, so the pier starts where the lagoon ends.
	pier_start = 86.0
	pier_end = 129.0
	center = Vector3(0.0, 0.0, MARKET_Z)
	_boardwalk(Vector3(0.0, PIER_HEIGHT, 33.0), Vector3(0.0, PIER_HEIGHT, MARKET_Z - 6.0), 3.6, WOOD)
	_ramp(Vector3(0.0, 0.0, 27.5), Vector3(0.0, PIER_HEIGHT, 33.02), 3.6, WOOD)
	_boardwalk(Vector3(-10.0, PIER_HEIGHT, MARKET_Z), Vector3(10.0, PIER_HEIGHT, MARKET_Z), 12.0, WOOD)
	_boardwalk(Vector3(0.0, PIER_HEIGHT, MARKET_Z + 6.0), Vector3(0.0, PIER_HEIGHT, pier_start), 3.6, WOOD)
	_pier(WOOD, false)
	# The way through the village goes round both sides of the pole in the middle of the market,
	# with a stop wherever a hut's own boardwalk joins it.
	_path(PackedVector3Array([Vector3(0, 0, pier_start - 3.5), Vector3(0, 0, HUTS[4].y), Vector3(0, 0, 79), Vector3(-2.2, 0, MARKET_Z), Vector3(0, 0, 69), Vector3(0, 0, HUTS[0].y), Vector3(0, 0, HUTS[1].y),
			Vector3(0, 0, HUTS[2].y), Vector3(0, 0, HUTS[3].y), Vector3(0, 0, 33.0)]), 0.0)
	_path(PackedVector3Array([Vector3(0, 0, 79), Vector3(2.2, 0, MARKET_Z), Vector3(0, 0, 69)]), 0.0)
	_path(PackedVector3Array([Vector3(0, 0, 33.0), Vector3(0, 0, 25.0)]), 4.0)

	_add_shops()
	for i in HUTS.size():
		_add_hut(HUTS[i], i)
	_link_huts(HUTS[0], HUTS[2])
	_link_huts(HUTS[1], HUTS[3])
	_link_huts(HUTS[4], HUTS[0])
	# Ways out of the water.
	_ramp(Vector3(-8.0, 0.0, 89.0), Vector3(-8.0, PIER_HEIGHT, HUTS[4].y + 0.98), 2.0, WOOD)
	_ramp(Vector3(9.0, 0.0, 39.0), Vector3(1.7, PIER_HEIGHT, 39.0), 2.0, WOOD)

	_add_lanterns()
	_add_tree()
	_add_shrine()
	_add_boats()
	_add_greenery()
	yard = Vector3(13.0, 21.0, 6.0)
	for z in range(26, 92, 6):
		island.keep_clear(0.0, z, 6.0)


## A way round the back, from one hut to the next one along.
func _link_huts(from: Vector2, to: Vector2) -> void:
	var way := signf(to.y - from.y)
	_boardwalk(Vector3(from.x, PIER_HEIGHT, from.y + way * (HUT_DECK * 0.5 - 0.1)), Vector3(to.x, PIER_HEIGHT, to.y - way * (HUT_DECK * 0.5 - 0.1)), 1.8, WOOD)
	var side := signf(from.x)
	var edge := HUT_DECK * 0.5 - 0.6
	_path(PackedVector3Array([_hut_front(from), Vector3(from.x - side * 2.9, 0, from.y + way * edge), Vector3(from.x, 0, from.y + way * edge),
			Vector3(to.x, 0, to.y - way * edge), Vector3(to.x - side * 2.9, 0, to.y - way * edge), _hut_front(to)]), 0.0)


func _hut_front(spot: Vector2) -> Vector3:
	return Vector3(spot.x - signf(spot.x) * 2.9, 0.0, spot.y)


func _add_hut(spot: Vector2, look: int) -> void:
	const SIZE := HUT_DECK
	var side := signf(spot.x)
	var edge := SIZE * 0.5
	_boardwalk(Vector3(spot.x - edge, PIER_HEIGHT, spot.y), Vector3(spot.x + edge, PIER_HEIGHT, spot.y), SIZE, WOOD)
	_boardwalk(Vector3(side * 1.8, PIER_HEIGHT, spot.y), Vector3(side * (absf(spot.x) - edge), PIER_HEIGHT, spot.y), 2.0, WOOD)
	_stand_at(Vector3(spot.x + side * 1.0, PIER_HEIGHT, spot.y), Vector3(0.0, PIER_HEIGHT, spot.y))
	var paint := PAINTS[look % PAINTS.size()]
	var high := 2.5
	if look % 2: # a round one
		_model.use(Surface.REEDS, REED).lathe(Vector3.ZERO, PackedVector2Array([Vector2(2.7, 0.0), Vector2(2.7, high)]), 24)
		_model.use(Surface.WOOD, Buildings.TIMBER)
		for i in 12:
			var out := Vector3(sin(TAU * (i + 0.5) / 12.0), 0.0, cos(TAU * (i + 0.5) / 12.0)) * 2.74
			_model.spar(out, out + Vector3.UP * high, 0.075, 0.07)
		for y: float in [0.12, 1.25, high - 0.1]:
			_model.lathe(Vector3(0.0, y, 0.0), PackedVector2Array([Vector2(2.66, 0.0), Vector2(2.8, 0.0), Vector2(2.8, 0.1), Vector2(2.66, 0.1)]), 24)
		_model.use(Surface.THATCH, PALM_ROOF)
		Buildings.hip(_model, Vector3(0.0, high - 0.1, 0.0), Vector3(7.6, 3.9, 7.6), 0.0, 1.0, 0.3)
		_solid_pole(Vector3.ZERO, 2.85, 4.0)
	else:
		_model.use(Surface.REEDS, REED).box(Vector3(0.0, high * 0.5, 0.0), Vector3(5.8, high, 5.0), 0.0)
		_model.use(Surface.WOOD, Buildings.TIMBER)
		for x: float in [-2.9, -0.97, 0.97, 2.9]:
			for z: float in [-2.5, 2.5]:
				_model.spar(Vector3(x, 0.0, z), Vector3(x, high, z), 0.085, 0.08)
		for z: float in [-2.5, 2.5]:
			for y: float in [0.12, high - 0.1]:
				_model.spar(Vector3(-3.0, y, z), Vector3(3.0, y, z), 0.06, 0.06)
		for x: float in [-2.9, 2.9]:
			for y: float in [0.12, 1.25, high - 0.1]:
				_model.spar(Vector3(x, y, -2.6), Vector3(x, y, 2.6), 0.06, 0.06)
		_model.use(Surface.THATCH, PALM_ROOF)
		Buildings.hip(_model, Vector3(0.0, high - 0.1, 0.0), Vector3(8.0, 3.6, 7.2), 2.4, 0.4, 0.3)
		_model.use(Surface.WOOD, Buildings.TIMBER)
		for x: float in [-1.1, 1.1]: # crossed poles at the ends of the ridge
			for way: float in [-1.0, 1.0]:
				_model.spar(Vector3(x, high + 3.0, way * 0.35), Vector3(x, high + 4.2, way * -0.4), 0.05, 0.035, 6)
		_solid(Vector3(0.0, 1.8, 0.0), Vector3(5.95, 3.6, 5.15))
	# A doorway with a curtain, and a window.
	var front := 2.5 if look % 2 == 0 else 2.68
	_model.use(Surface.PLAIN, Color("2a211a")).box(Vector3(0.0, 1.02, front), Vector3(1.1, 2.04, 0.1), 0.0)
	_model.use(Surface.WOOD, Buildings.TIMBER)
	for x: float in [-0.6, 0.6]:
		_model.box(Vector3(x, 1.05, front + 0.05), Vector3(0.12, 2.1, 0.14))
	_model.box(Vector3(0.0, 2.12, front + 0.05), Vector3(1.4, 0.12, 0.16))
	Buildings.cloth(_model, Vector3(-0.54, 2.04, front + 0.1), Vector3(0.62, 0.0, 0.0), Vector3(0.0, -1.85, 0.0), paint, 0.09)
	var place := _model.place
	_ladder(Vector3(spot.x + side * edge, PIER_HEIGHT, spot.y + 1.9), Vector3.RIGHT * side, WOOD)
	_model.place = place
	_path(PackedVector3Array([Vector3(0, 0, spot.y), _hut_front(spot)]), 0.0)
	doors.append(_hut_front(spot) + Vector3.UP * PIER_HEIGHT)
	door_ways.append(Vector3(-side, 0.0, 0.0))
	for side_x: float in [-1.0, 1.0]:
		if look % 2 == 0:
			Buildings.window(_model, Vector3(side_x * 1.95, 1.5, front + 0.02), Vector3.BACK, Color(0, 0, 0, 0), 0.8, 0.8)
		Buildings.window(_model, Vector3(side_x * (2.92 if look % 2 == 0 else 2.7), 1.5, 0.0), Vector3(side_x, 0, 0), Color(0, 0, 0, 0), 0.8, 0.8)
	_smoke(Vector3(0.0, high + 3.6, 0.0))
	# Things left out on the deck.
	var out_front := front + 0.6
	match look:
		0:
			Buildings.fish_rack(_small(Vector3(3.6, 0.0, 1.2), PI * 0.5))
			_basket(Vector3(-2.4, 0.0, out_front))
		1:
			_basket(Vector3(2.5, 0.0, 2.0))
			_basket(Vector3(3.0, 0.0, 1.3))
			Buildings.barrel(_model, Vector3(-2.7, 0.0, 1.7))
		2:
			Buildings.net(_small(Vector3(0.0, 0.0, -3.0)), 5.0)
			Buildings.crate(_model, Vector3(2.2, 0.35, out_front), 0.7, 0.2)
		3:
			Buildings.washing(_small(Vector3(3.7, 0.0, 0.0), PI * 0.5), 4.6)
			Buildings.barrel(_model, Vector3(-2.6, 0.0, 2.0))
		4:
			Buildings.fish_rack(_small(Vector3(-3.6, 0.0, 0.8), PI * 0.5))
			Buildings.coil(_model, Vector3(2.4, 0.0, out_front))
	_details.place = _model.place
	island.add_shade(spot.x, spot.y, 4.0)
	island.keep_clear(spot.x, spot.y, 6.5)


func _basket(where: Vector3) -> void:
	_model.use(Surface.REEDS, Color("a98a54")).lathe(where, PackedVector2Array([Vector2(0.0, 0.02), Vector2(0.24, 0.0), Vector2(0.33, 0.3), Vector2(0.28, 0.52), Vector2(0.24, 0.52), Vector2(0.27, 0.3), Vector2(0.0, 0.3)]), 14)


func _add_shops() -> void:
	_stand_at(Vector3(-7.2, PIER_HEIGHT, MARKET_Z), Vector3(0.0, PIER_HEIGHT, MARKET_Z))
	Buildings.stall(_model, Color("2f7d7a"), [Color("8fa0a8"), Color("d8a03c"), Color("d9785a"), Color("7d9c46")])
	_solid(Vector3(0.0, 0.5, 0.6), Vector3(3.8, 1.2, 0.95))
	trader_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45))
	_basket(Vector3(2.4, 0.0, 0.2))
	_basket(Vector3(2.5, 0.0, -0.6))
	_supplies_beside(-3.15)
	_shop(trader_spot)

	_stand_at(Vector3(7.2, PIER_HEIGHT, MARKET_Z), Vector3(0.0, PIER_HEIGHT, MARKET_Z))
	Buildings.map_table(_model, Color("c0603a"))
	_solid(Vector3(0.0, 0.5, 0.6), Vector3(3.8, 1.2, 0.95))
	map_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45))
	_shop(map_spot)

	# The shipwright works on a platform of their own, next to where the big ships come in.
	_boardwalk(Vector3(6.5, PIER_HEIGHT, 92.0), Vector3(16.5, PIER_HEIGHT, 92.0), 9.0, WOOD)
	_boardwalk(Vector3(1.8, PIER_HEIGHT, 92.0), Vector3(6.5, PIER_HEIGHT, 92.0), 2.4, WOOD)
	_stand_at(Vector3(13.6, PIER_HEIGHT, 92.0), Vector3(0.0, PIER_HEIGHT, 92.0))
	Buildings.workshop(_model, Surface.THATCH, PALM_ROOF, WOOD)
	_solid(Vector3(0.0, 1.4, -1.9), Vector3(5.6, 3.0, 0.4))
	_solid(Vector3(0.6, 0.45, -0.9), Vector3(5.2, 0.95, 0.9))
	shipwright_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.5))
	_path(PackedVector3Array([Vector3(0, 0, pier_start + 4.0), Vector3(0, 0, 92), Vector3(6.5, 0, 92)]), 0.0)
	_shop(shipwright_spot)

	# Fires and wooden platforms don't mix, so the smith is on dry land.
	_stand(-11.5, 24.5, -2.0, 25.0)
	Buildings.forge(_model)
	_solid(Vector3(-1.3, 1.2, -1.2), Vector3(1.8, 2.6, 1.5))
	_solid(Vector3(0.75, 0.45, -0.3), Vector3(0.6, 1.0, 0.5))
	_solid(Vector3(2.0, 0.7, -0.8), Vector3(1.3, 1.6, 2.0))
	smith_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.1, 0.0, -0.5))
	_smoke(Vector3(-1.3, 3.0, -1.5))
	_join_path(smith_spot * Vector3(0.0, 0.0, 2.6), 2.6)
	_stop(smith_spot * Vector3(0.0, 0.0, 2.6), smith_spot.origin)
	island.keep_clear(-11.5, 24.5, 5.0)


func _shop(shop: Transform3D) -> void:
	var front := shop * Vector3(0.0, 0.0, 2.6)
	_join_path(front, 0.0)
	_stop(front, shop.origin)


## Posts along the boardwalk with strings of lanterns between them.
func _add_lanterns() -> void:
	_model.place = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		var before := Vector3.INF
		for i in 5:
			var foot := Vector3(side * 1.65, PIER_HEIGHT, 36.0 + i * 7.6)
			_model.place = Transform3D.IDENTITY
			_model.use(Surface.WOOD, WOOD.darkened(0.3)).spar(foot - Vector3.UP * 0.4, foot + Vector3.UP * 2.7, 0.075, 0.055)
			var top := foot + Vector3.UP * 2.6
			if before != Vector3.INF:
				_string(before, top)
			before = top
	for corner: Vector2 in [Vector2(-9.7, -5.7), Vector2(9.7, -5.7), Vector2(9.7, 5.7), Vector2(-9.7, 5.7)]:
		_model.place = Transform3D.IDENTITY
		var foot := Vector3(corner.x, PIER_HEIGHT, MARKET_Z + corner.y)
		_model.use(Surface.WOOD, WOOD.darkened(0.3)).spar(foot - Vector3.UP * 0.4, foot + Vector3.UP * 3.3, 0.085, 0.06)
		_string(foot + Vector3.UP * 3.2, Vector3(0.0, PIER_HEIGHT + 4.4, MARKET_Z))
	_model.place = Transform3D.IDENTITY
	_model.use(Surface.WOOD, WOOD.darkened(0.3)).spar(Vector3(0.0, PIER_HEIGHT - 0.4, MARKET_Z), Vector3(0.0, PIER_HEIGHT + 4.7, MARKET_Z), 0.13, 0.08)
	_solid_pole(Vector3(0.0, PIER_HEIGHT, MARKET_Z), 0.16, 4.0)
	_block(Vector3(0.0, 0.0, MARKET_Z), 0.3)
	_lamp(Vector3(0.0, PIER_HEIGHT + 3.4, MARKET_Z), 22.0, 2.4)
	_lamp(Vector3(0.0, PIER_HEIGHT + 3.0, 56.0), 22.0, 2.0)
	_lamp(Vector3(0.0, PIER_HEIGHT + 3.0, 39.0), 20.0, 2.0)


func _string(from: Vector3, to: Vector3) -> void:
	_model.place = Transform3D.IDENTITY
	var rope := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 9:
		var t := i / 8.0
		rope.append(from.lerp(to, t) - Vector3.UP * 0.55 * sin(PI * t))
		radii.append(0.014)
	_model.use(Surface.ROPE, Buildings.ROPE).tube(rope, radii, 5)
	for i: int in [2, 4, 6]:
		_details.place = Transform3D(Basis.IDENTITY, rope[i])
		@warning_ignore("integer_division")
		_paper_lantern(PAINTS[(i / 2 + int(from.z)) % PAINTS.size()])
	_details.place = Transform3D.IDENTITY


func _paper_lantern(color: Color) -> void:
	_details.glow = 0.55
	_details.use(Surface.CLOTH, color.lerp(Color("ffd9a0"), 0.35)).lathe(Vector3(0.0, -0.36, 0.0), PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.13, 0.05), Vector2(0.16, 0.14), Vector2(0.13, 0.24), Vector2(0.06, 0.29)]), 10)
	_details.glow = 0.0
	_details.use(Surface.WOOD, Buildings.TIMBER).spar(Vector3(0.0, -0.08, 0.0), Vector3(0.0, 0.0, 0.0), 0.05, 0.02, 6)


func _add_tree() -> void:
	_stand(TREE.x, TREE.y, 0.0, 60.0)
	Buildings.mangrove(_model, _leaves, 3.5, 13)
	_leaves.place = _model.place
	_solid_pole(Vector3.ZERO, 2.4, 9.0)
	_block(Vector3.ZERO, 3.4)
	for i in 14: # lanterns hang from it
		var angle := i * 2.4
		var spot := Vector3(cos(angle), 0.0, sin(angle)) * _random.randf_range(3.2, 7.0) + Vector3.UP * _random.randf_range(4.2, 7.0)
		_model.use(Surface.ROPE, Buildings.ROPE).spar(spot, spot + Vector3.UP * 3.5, 0.012, 0.012, 4)
		_details.place = _model.place * Transform3D(Basis.from_scale(Vector3.ONE * 1.3), spot)
		_paper_lantern(PAINTS[i % PAINTS.size()])
	_details.place = _model.place
	_lamp(_model.place * Vector3(0.0, 6.0, 4.0), 24.0, 2.4)
	for side: float in [-1.0, 1.0]:
		Buildings.bench(_small(Vector3(side * 4.6, 0.0, 5.6), side * -0.7))
	island.keep_clear(TREE.x, TREE.y, 9.0)
	island.add_shade(TREE.x, TREE.y, 9.0)
	_stop(Vector3(1.4, 0.0, 25.5), Vector3(TREE.x, 0.0, TREE.y))


## Brother Anselm's lanterns, one for everybody who's been lost at sea. Three of them stand on their own.
func _add_shrine() -> void:
	_stand(6.4, 24.6, 1.5, 30.0)
	for step in 3: # like stairs, with lanterns on every one
		_model.use(Surface.WOOD, WOOD.darkened(0.12 * step)).box(Vector3(0.0, 0.22 + step * 0.36, -1.05 - step * 0.42), Vector3(3.3, 0.44 + step * 0.72, 0.42), 0.02)
		for i in 9 - step:
			var x := (i - (8 - step) * 0.5) * 0.37
			_details.place = _model.place * Transform3D(Basis.from_scale(Vector3.ONE * (0.85 + 0.25 * absf(sin(i * 2.3 + step)))), Vector3(x, 0.76 + step * 0.72, -1.05 - step * 0.42))
			_paper_lantern(PAINTS[(i + step) % PAINTS.size()])
	_solid(Vector3(0.0, 0.8, -1.45), Vector3(3.4, 1.9, 1.3))
	_model.use(Surface.WOOD, WOOD.darkened(0.3)).spar(Vector3(1.25, -0.2, 0.1), Vector3(1.25, 2.15, 0.1), 0.05, 0.04)
	_model.spar(Vector3(1.25, 2.05, 0.1), Vector3(0.0, 2.3, 0.6), 0.03, 0.02)
	for i in 3: # the cook, you, and Captain Bell
		var hook := Vector3(1.25, 2.05, 0.1).lerp(Vector3(0.0, 2.3, 0.6), 0.28 + i * 0.34)
		_model.use(Surface.ROPE, Buildings.ROPE).spar(hook, hook - Vector3.UP * (0.3 + 0.16 * (i % 2)), 0.008, 0.008, 4)
		_details.place = _model.place * Transform3D(Basis.IDENTITY, hook - Vector3.UP * (0.24 + 0.16 * (i % 2)))
		_paper_lantern([PAINTS[0], Color("8f9a9b"), Color("7fd8d0")][i])
	_details.place = _model.place
	_solid_pole(Vector3(1.25, 0.0, 0.1), 0.07, 2.1)
	_lamp(_model.place * Vector3(0.0, 1.9, 0.4), 9.0, 1.5)
	island.keep_clear(6.4, 24.6, 4.0)
	_tell_story("anselm", Vector3(-0.2, 0.0, -0.15))


func _add_boats() -> void:
	for boat: Array in [[-12.0, 69.0, 0.4, 0], [12.4, 67.5, 2.9, 1], [-13.4, 53.8, 1.2, 2], [13.0, 53.4, -0.5, 3], [6.0, 84.0, 0.2, 4], [-13.5, 87.0, 1.0, 1]]:
		_model.place = Transform3D(Basis(Vector3.UP, boat[2]), Vector3(boat[0], -0.12, boat[1]))
		Buildings.canoe(_model, PAINTS[boat[3]])


## Mangroves round the lagoon, and reeds in the shallows.
func _add_greenery() -> void:
	var kinds: Array[Array] = []
	for i in 3:
		var wood := MeshMaker.new(i + 40)
		var leaves := MeshMaker.new(i + 50)
		Buildings.mangrove(wood, leaves, 1.0, 6)
		kinds.append([wood, leaves])
	for i in 15:
		var angle := lerpf(-2.35, 2.35, i / 14.0)
		var away := _random.randf_range(33.5, 37.5)
		var spot := LAGOON + Vector2(sin(angle), -cos(angle)) * away
		if absf(spot.x) < 9.0:
			continue
		var kind := kinds[i % 3]
		var size := _random.randf_range(0.85, 1.35)
		var where := Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), island.on_ground(spot.x, spot.y))
		_model.place = Transform3D.IDENTITY
		_leaves.place = Transform3D.IDENTITY
		_model.stamp(kind[0], where)
		_leaves.stamp(kind[1], where)
		_model.place = where
		_solid_pole(Vector3.ZERO, 0.6, 2.5)
		island.keep_clear(spot.x, spot.y, 3.5)
		island.add_shade(spot.x, spot.y, 3.5)
	_leaves.sway = 0.06
	for i in 60:
		var angle := _random.randf_range(-2.5, 2.5)
		var spot := LAGOON + Vector2(sin(angle), -cos(angle)) * _random.randf_range(27.0, 34.5)
		if HUTS.any(func(hut: Vector2) -> bool: return hut.distance_to(spot) < 6.5) or absf(spot.x) < 5.0:
			continue
		_leaves.place = Transform3D(Basis(Vector3.UP, angle), island.on_ground(spot.x, spot.y))
		for j in 13:
			var foot := Vector3(_random.randf_range(-0.5, 0.5), 0.0, _random.randf_range(-0.5, 0.5))
			var tall := _random.randf_range(1.2, 2.3)
			var lean := Vector3(_random.randf_range(-0.2, 0.2), 1.0, _random.randf_range(-0.2, 0.2)).normalized()
			_leaves.use(Surface.PLAIN, Color("7c9a4a").lerp(Color("a5a05a"), _random.randf()))
			_leaves.leaf(foot, lean * tall, Vector3(cos(j), 0.0, sin(j)), 0.075, Vector3.UP + lean * 0.3)
			if j % 5 == 0:
				_leaves.use(Surface.PLAIN, Color("7a5534")).leaf(foot + lean * tall * 0.86, lean * 0.36, Vector3(cos(j), 0.0, sin(j)), 0.12, Vector3.UP, 0.6)
	_leaves.sway = 0.0
	_leaves.place = Transform3D.IDENTITY
	_model.place = Transform3D.IDENTITY
