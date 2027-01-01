@tool
class_name Saltwick
extends Village
## A fishing village: whitewashed cottages in a row round a sandy bay, a little chapel, boats
## pulled up on the beach, and a striped lighthouse on the headland.

const WHITE := Color("e9e3d5")
const SLATE := Color("5a6b7b")
const BLUE := Color("3c6f93")
const PAINTS: Array[Color] = [Color("3c6f93"), Color("6d9a90"), Color("b0503f"), Color("4b5f86"), Color("c39a49")]

const STREET := 57.0 # metres from the middle of the bay
const HOUSES := 65.5
const HEADLAND := Vector2(-52.0, 57.0)


func shape_land(on_island: Island) -> void:
	island = on_island
	for degrees in range(-46, 63, 6):
		var spot := _round_bay(degrees, 61.0)
		island.make_level(spot.x, spot.z, 11.0, 2.3)
	island.make_level(HEADLAND.x, HEADLAND.y, 6.5, 4.6, 0.9)


## A place given as an angle round the bay, where 0 is behind the pier, and how far it is from
## the middle of the bay.
func _round_bay(degrees: float, away: float) -> Vector3:
	var angle := deg_to_rad(degrees)
	var spot := Vector2(0.0, island.radius * island.bay_middle) + Vector2(sin(angle), -cos(angle)) * away
	return island.on_ground(spot.x, spot.y)


func _lay_out() -> void:
	center = _round_bay(0.0, STREET - 1.0)
	_pier(Buildings.GREY_WOOD)
	var street := PackedVector3Array()
	for degrees in range(-40, 65, 8):
		street.append(_round_bay(degrees, STREET))
	_path(street, 4.4)
	_path(PackedVector3Array([Vector3(0.0, 0.0, pier_start - 3.5), _round_bay(0.0, STREET)]), 4.0)

	_add_houses()
	_add_shops()
	_add_beach()
	_add_net_corner()
	_add_lighthouse()

	var well := _round_bay(8.5, 61.8)
	_stand_at(well, _round_bay(8.5, 0.0))
	Buildings.well(_model, SLATE)
	_solid_pole(Vector3(0.0, -0.2, 0.0), 1.1, 2.0)
	_block(Vector3.ZERO, 1.3)
	_join_path(_round_bay(8.5, 59.6), 2.0)
	_stop(_round_bay(8.5, 59.6), well)
	for degrees: float in [-32.0, -7.0, 20.0, 45.0]:
		_stand_at(_round_bay(degrees, STREET - 3.4), _round_bay(degrees, STREET))
		Buildings.lamp_post(_model)
		_solid_pole(Vector3.ZERO, 0.12, 2.6)
	_lamp(_round_bay(-7.0, STREET) + Vector3.UP * 4.0, 22.0, 2.2)
	_lamp(_round_bay(32.0, STREET) + Vector3.UP * 4.0, 24.0, 2.2)
	yard = Vector3(_round_bay(-19.0, 62.0).x, _round_bay(-19.0, 62.0).z, 7.0)
	for degrees in range(-46, 63, 9):
		var spot := _round_bay(degrees, 60.0)
		island.keep_clear(spot.x, spot.z, 9.0)


func _add_houses() -> void:
	var angles: Array[float] = [-39.0, -27.5, -15.5, 15.5, 27.0, 38.0, 49.5, 60.0]
	for i in angles.size():
		var spot := _round_bay(angles[i], HOUSES + _random.randf_range(-0.8, 1.6))
		_stand_at(spot, _round_bay(angles[i] + _random.randf_range(-3.0, 3.0), 0.0))
		var size := Vector3(_random.randf_range(6.0, 7.6), _random.randf_range(2.5, 2.9), _random.randf_range(4.6, 5.4))
		_cottage(size, PAINTS[i % PAINTS.size()], i % 3 == 1)
		island.keep_clear(spot.x, spot.z, 7.0)
		island.add_shade(spot.x, spot.z, 5.0)
		if i % 2 == 0 and i < angles.size() - 1: # washing hung between the houses
			var gap := _round_bay((angles[i] + angles[i + 1]) * 0.5, HOUSES + 1.5)
			_stand_at(gap, _round_bay(angles[i], 0.0))
			Buildings.washing(_details, 4.2)
	_chapel()


## A low cottage with thick white walls. Some have a second, smaller part on one end.
func _cottage(size: Vector3, paint: Color, has_wing: bool) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var high := 0.35 + size.y
	_model.use(Surface.COBBLES, Buildings.STONE).box(Vector3(0.0, -0.35, 0.0), Vector3(size.x + 0.26, 1.4, size.z + 0.26), 0.05)
	_model.use(Surface.PLASTER, WHITE).box(Vector3(0.0, high * 0.5 + 0.1, 0.0), Vector3(size.x, high - 0.2, size.z), 0.05)
	var pitch := size.z * 0.52
	Buildings.gable_ends(_model, Vector3(0.0, high - 0.02, 0.0), size.x, pitch, size.z)
	_model.use(Surface.TILES, SLATE)
	Buildings.gable(_model, Vector3(0.0, high - 0.16, 0.0), Vector3(size.x + 0.7, pitch + 0.16, size.z + 0.9))
	_model.use(Surface.WOOD, WHITE.darkened(0.1)) # boards along the edges of the roof
	for side: float in [-1.0, 1.0]:
		for way: float in [-1.0, 1.0]:
			_model.spar(Vector3(side * (x + 0.31), high - 0.2, way * (z + 0.4)), Vector3(side * (x + 0.31), high + pitch - 0.08, 0.0), 0.055, 0.055, 5)
	var tall := pitch + 1.0
	Buildings.chimney(_model, Vector3(x - 0.5, high - 0.3, 0.0), tall, WHITE.darkened(0.12))
	_smoke(Vector3(x - 0.5, high + tall, 0.0))
	_solid(Vector3(0.0, high * 0.5 + 0.7, 0.0), Vector3(size.x + 0.2, high + 1.6, size.z + 0.2))

	Buildings.door(_model, Vector3(-x * 0.36, 0.35, z), Vector3.BACK, paint)
	_front_door(-x * 0.36, z)
	Buildings.window(_model, Vector3(x * 0.42, 1.7, z), Vector3.BACK, paint)
	Buildings.flower_box(_details, _leaves, Vector3(x * 0.42, 0.98, z + 0.06), Vector3.BACK, [Color("d6456a"), Color("f0b93a"), Color("e9e4ee")][_random.randi() % 3])
	_leaves.place = _model.place
	for side: float in [-1.0, 1.0]:
		Buildings.window(_model, Vector3(x * side, 1.7, 0.4 * side), Vector3(side, 0.0, 0.0), paint)
	Buildings.window(_model, Vector3(x * 0.4, 1.7, -z), Vector3.FORWARD, paint)
	Buildings.window(_model, Vector3(-x, high + pitch * 0.4, 0.0), Vector3.LEFT, Color(0, 0, 0, 0), 0.5, 0.55)
	Buildings.bench(_small(Vector3(x * 0.42, 0.0, z + 0.55)))
	_details.place = _model.place
	if _random.randf() < 0.6:
		Buildings.barrel(_model, Vector3(-x - 0.5, 0.0, z * 0.5))
	if _random.randf() < 0.5:
		Buildings.woodpile(_small(Vector3(x + 0.55, 0.0, -0.8), PI * 0.5))
	if has_wing:
		var wing := Vector3(3.2, 2.2, size.z * 0.72)
		var middle := -x - wing.x * 0.5 + 0.1
		_model.use(Surface.PLASTER, WHITE.darkened(0.04)).box(Vector3(middle, 1.05, -0.4), Vector3(wing.x, wing.y + 0.3, wing.z), 0.05)
		Buildings.gable_ends(_model, Vector3(middle, 2.18, -0.4), wing.x, wing.z * 0.5, wing.z)
		_model.use(Surface.TILES, SLATE.lightened(0.05))
		Buildings.gable(_model, Vector3(middle - 0.1, 2.05, -0.4), Vector3(wing.x + 0.5, wing.z * 0.5 + 0.12, wing.z + 0.7))
		Buildings.window(_model, Vector3(middle, 1.45, wing.z * 0.5 - 0.4), Vector3.BACK, Color(0, 0, 0, 0), 0.8, 0.8)
		_solid(Vector3(middle, 1.5, -0.4), Vector3(wing.x, 3.4, wing.z + 0.1))


func _chapel() -> void:
	var spot := _round_bay(0.0, HOUSES + 4.0)
	_stand_at(spot, _round_bay(0.0, 0.0))
	_model.use(Surface.COBBLES, Buildings.STONE).box(Vector3(0.0, -0.3, -2.2), Vector3(5.7, 1.5, 9.4), 0.05)
	_model.use(Surface.PLASTER, WHITE)
	_model.box(Vector3(0.0, 2.1, -2.2), Vector3(5.4, 3.8, 9.0), 0.05)
	_model.box(Vector3(0.0, 4.4, 2.6), Vector3(2.6, 8.8, 2.4), 0.05) # the tower
	_model.box(Vector3(0.0, 7.0, 2.6), Vector3(2.8, 0.2, 2.6), 0.04)
	var nave := _model.place
	_model.place = nave * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 0.0, -2.2))
	Buildings.gable_ends(_model, Vector3(0.0, 3.98, 0.0), 9.0, 2.9, 5.4)
	_model.use(Surface.TILES, SLATE)
	Buildings.gable(_model, Vector3(0.0, 3.85, 0.0), Vector3(9.5, 3.05, 6.4))
	_model.place = nave
	_model.use(Surface.WOOD, Buildings.TIMBER) # the bell and its opening
	for side: float in [-1.0, 1.0]:
		_model.box(Vector3(side * 0.62, 8.9, 3.4), Vector3(0.5, 1.5, 0.3))
		_model.box(Vector3(side * 0.62, 8.9, 1.8), Vector3(0.5, 1.5, 0.3))
	_model.use(Surface.PLASTER, WHITE)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_model.box(Vector3(corner.x * 1.05, 9.55, 2.6 + corner.y * 0.95), Vector3(0.5, 1.7, 0.5), 0.03)
	_model.box(Vector3(0.0, 10.4, 2.6), Vector3(2.8, 0.22, 2.6), 0.03)
	_model.use(Surface.POLISHED, Color("b98a3e")).lathe(Vector3(0.0, 9.05, 2.6), PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.42, 0.12), Vector2(0.33, 0.5), Vector2(0.24, 0.72), Vector2(0.0, 0.8)]), 16)
	_model.use(Surface.WOOD, Buildings.TIMBER).spar(Vector3(-1.0, 9.95, 2.6), Vector3(1.0, 9.95, 2.6), 0.07, 0.07)
	_model.use(Surface.TILES, SLATE)
	Buildings.hip(_model, Vector3(0.0, 10.5, 2.6), Vector3(3.4, 3.3, 3.2), 0.0, 0.0, 0.12)
	_model.use(Surface.POLISHED, Buildings.BRASS).spar(Vector3(0.0, 13.6, 2.6), Vector3(0.0, 14.5, 2.6), 0.035, 0.02)
	_model.box(Vector3(0.1, 14.3, 2.6), Vector3(0.6, 0.18, 0.02)) # a fish that shows the wind
	Buildings.door(_model, Vector3(0.0, 0.35, 3.8), Vector3.BACK, BLUE, 1.3, 2.4)
	_front_door(0.0, 3.8)
	Buildings.window(_model, Vector3(0.0, 5.0, 3.8), Vector3.BACK, Color(0, 0, 0, 0), 0.6, 1.2)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			Buildings.window(_model, Vector3(side * 2.7, 2.4, -4.8 + i * 2.6), Vector3(side, 0, 0), Color(0, 0, 0, 0), 0.7, 1.7)
	_solid(Vector3(0.0, 2.5, -2.2), Vector3(5.6, 5.0, 9.2))
	_solid(Vector3(0.0, 5.0, 2.6), Vector3(2.8, 10.0, 2.6))
	island.keep_clear(spot.x, spot.z - 2.0, 9.0)


func _add_shops() -> void:
	_stand_at(_round_bay(-13.5, STREET - 5.6), _round_bay(-13.5, 90.0))
	Buildings.stall(_model, PAINTS[0], [Color("d8a03c"), Color("b5483a"), Color("7d9c46"), Color("d9cba8")])
	_solid(Vector3(0.0, 0.5, 0.6), Vector3(3.8, 1.2, 0.95))
	trader_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45))
	for i in 3:
		Buildings.sack(_model, Vector3(-2.6, 0.0, -0.8 + i * 0.55))
	_supplies_beside(3.15)
	_shop_front(trader_spot)

	_stand_at(_round_bay(13.5, STREET - 5.6), _round_bay(13.5, 90.0))
	Buildings.map_table(_model, Color("7a5a96"))
	_solid(Vector3(0.0, 0.5, 0.6), Vector3(3.8, 1.2, 0.95))
	map_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45))
	_shop_front(map_spot)

	_stand_at(_round_bay(-41.0, STREET - 5.0), _round_bay(-41.0, 90.0))
	Buildings.forge(_model, Buildings.STONE)
	_solid(Vector3(-1.3, 1.2, -1.2), Vector3(1.8, 2.6, 1.5))
	_solid(Vector3(0.75, 0.45, -0.3), Vector3(0.6, 1.0, 0.5))
	_solid(Vector3(2.0, 0.7, -0.8), Vector3(1.3, 1.6, 2.0))
	smith_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.1, 0.0, -0.5))
	_shop_front(smith_spot)
	_smoke(Vector3(-1.3, 3.0, -1.5))

	_stand_at(_round_bay(33.0, STREET - 7.6), _round_bay(33.0, 90.0))
	Buildings.workshop(_model, Surface.TILES, SLATE)
	_solid(Vector3(0.0, 1.4, -1.9), Vector3(5.6, 3.0, 0.4))
	_solid(Vector3(0.6, 0.45, -0.9), Vector3(5.2, 0.95, 0.9))
	shipwright_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.5))
	_shop_front(shipwright_spot)
	_stand_at(_round_bay(43.5, STREET - 11.0), _round_bay(43.5, 0.0))
	Buildings.half_built_boat(_model)
	_solid(Vector3(0.0, 0.9, 0.0), Vector3(2.0, 1.8, 5.6))


## Joins a shop to the path, with somewhere to stand in front of it.
func _shop_front(shop: Transform3D, away := 2.6) -> void:
	var front := shop * Vector3(0.0, 0.0, away)
	_join_path(front, 2.4)
	_stop(front, shop.origin)
	island.keep_clear(shop.origin.x, shop.origin.z, 4.5)


func _add_beach() -> void:
	for i in 4:
		var degrees := -21.0 - i * 6.2
		var spot := _round_bay(degrees, 44.5 + 0.8 * (i % 2))
		_stand_at(spot, _round_bay(degrees + _random.randf_range(-9.0, 9.0), 0.0))
		_model.place = _model.place * Transform3D(Basis(Vector3.BACK, 0.1 if i % 2 else -0.12), Vector3(0.0, 0.12, 0.0))
		Buildings.rowboat(_model, PAINTS[(i + 1) % PAINTS.size()])
		_solid(Vector3(0.0, 0.3, 0.0), Vector3(1.5, 0.7, 4.0))
		island.keep_clear(spot.x, spot.z, 3.0)
	for i in 2:
		_stand_at(_round_bay(-24.0 - i * 9.0, 51.0), _round_bay(-24.0 - i * 9.0, 0.0))
		Buildings.net(_details, 4.6)
	for i in 2:
		_stand_at(_round_bay(56.0 + i * 5.0, 51.5), _round_bay(56.0, 0.0))
		Buildings.fish_rack(_details)
	var baskets := _round_bay(-29.0, 48.5)
	_stand_at(baskets, center)
	for spot: Vector3 in [Vector3(0.0, 0.3, 0.0), Vector3(0.75, 0.3, 0.15), Vector3(0.36, 0.88, 0.05), Vector3(1.7, 0.3, -0.3)]:
		Buildings.crate(_details, spot, 0.58, spot.x * 0.6)


## Where Tam Pell sits and mends nets, next to what he could save of the Kittiwake's spare parts.
func _add_net_corner() -> void:
	_stand_at(_round_bay(4.5, 48.6), _round_bay(-3.0, 30.0))
	Buildings.crate(_model, Vector3(0.0, 0.215, -0.06), 0.43, 0.0) # his seat
	_model.use(Surface.CLOTH, Color("46606b")).box(Vector3(0.0, 0.445, -0.06), Vector3(0.42, 0.035, 0.42), 0.015)
	_solid(Vector3(0.0, 0.5, -0.06), Vector3(0.5, 1.0, 0.5))
	# A net hanging between two poles, half mended.
	for side: float in [-1.0, 1.0]:
		_model.use(Surface.BARK, Buildings.GREY_WOOD).spar(Vector3(1.75 * side, -0.4, -1.25), Vector3(1.7 * side, 2.15, -1.25), 0.06, 0.045)
	_model.spar(Vector3(-1.85, 2.02, -1.25), Vector3(1.85, 2.06, -1.25), 0.04, 0.035)
	_model.use(Surface.ROPE, Color("a3916c"))
	for i in 15:
		var x := lerpf(-1.62, 1.62, i / 14.0)
		var low := 0.35 + 0.45 * maxf(sin(i * 0.9), 0.0)
		for lean: float in [-0.35, 0.35]:
			_model.spar(Vector3(x, 2.02, -1.25), Vector3(clampf(x + lean * (2.02 - low), -1.72, 1.72), low, -1.25 + 0.05 * sin(i * 2.1)), 0.008, 0.008, 4)
	_solid(Vector3(0.0, 1.0, -1.25), Vector3(3.7, 2.0, 0.2))
	# A ship's bell that isn't on a ship any more, and his crutch.
	Buildings.barrel(_model, Vector3(1.15, 0.0, -0.35), 0.8)
	_solid_pole(Vector3(1.15, 0.0, -0.35), 0.36, 0.9)
	_model.use(Surface.WOOD, Color("7c5c3c")).spar(Vector3(0.68, 0.02, 0.22), Vector3(0.86, 1.24, -0.2), 0.022, 0.02)
	_model.box(Vector3(0.865, 1.26, -0.21), Vector3(0.05, 0.05, 0.26), 0.02)
	Buildings.coil(_model, Vector3(-1.25, 0.0, -0.2))
	_tell_story("pell", Vector3(0.0, 0.0, 0.0))


func _add_lighthouse() -> void:
	_stand(HEADLAND.x, HEADLAND.y, _round_bay(-20.0, STREET).x, _round_bay(-20.0, STREET).z)
	_model.use(Surface.COBBLES, Buildings.STONE).lathe(Vector3(0.0, -1.4, 0.0), PackedVector2Array([Vector2(3.6, 0.0), Vector2(3.15, 1.9), Vector2(3.15, 2.1), Vector2(0.0, 2.1)]))
	# The tower curves in as it goes up, with red stripes.
	var width := func(y: float) -> float: return 1.45 + 1.15 * pow(1.0 - y / 15.0, 1.7)
	const BANDS := 7
	for i in BANDS:
		_model.use(Surface.PLASTER, Color("ad3f33") if i % 2 else WHITE)
		var outline := PackedVector2Array()
		for j in 4:
			var y := 15.0 * (i + j / 3.0) / BANDS
			outline.append(Vector2(width.call(y), y))
		_model.lathe(Vector3(0.0, 0.7, 0.0), outline, 24)
	_model.use(Surface.MASONRY, Buildings.STONE)
	_model.lathe(Vector3(0.0, 15.7, 0.0), PackedVector2Array([Vector2(1.45, -0.5), Vector2(2.35, 0.0), Vector2(2.35, 0.22), Vector2(0.0, 0.22)]), 24)
	_model.use(Surface.IRON, Buildings.IRON)
	for i in 16:
		var out := Vector3(cos(TAU * i / 16.0), 0.0, sin(TAU * i / 16.0)) * 2.2
		var next := Vector3(cos(TAU * (i + 1) / 16.0), 0.0, sin(TAU * (i + 1) / 16.0)) * 2.2
		_model.spar(out + Vector3.UP * 15.9, out + Vector3.UP * 16.95, 0.03, 0.03, 5)
		for y: float in [16.45, 16.95]:
			_model.spar(out + Vector3.UP * y, next + Vector3.UP * y, 0.028, 0.028, 5)
	_model.glow = 1.0
	_model.use(Surface.PLAIN, Color("ffdf9c")).spar(Vector3(0.0, 16.2, 0.0), Vector3(0.0, 17.6, 0.0), 0.42, 0.42, 12)
	_model.glow = 0.5
	_model.use(Surface.WINDOW, Color("ffdf9c")).spar(Vector3(0.0, 15.95, 0.0), Vector3(0.0, 18.0, 0.0), 1.16, 1.16, 12)
	_model.glow = 0.0
	_model.use(Surface.IRON, Buildings.IRON)
	for i in 12:
		var out := Vector3(cos(TAU * i / 12.0), 0.0, sin(TAU * i / 12.0)) * 1.18
		_model.spar(out + Vector3.UP * 15.9, out + Vector3.UP * 18.05, 0.04, 0.04, 5)
	_model.use(Surface.IRON, Color("8c3a30")).lathe(Vector3(0.0, 18.0, 0.0), PackedVector2Array([Vector2(1.5, 0.0), Vector2(1.5, 0.12), Vector2(1.15, 0.55), Vector2(0.55, 1.05), Vector2(0.16, 1.2), Vector2(0.2, 1.4), Vector2(0.0, 1.6)]), 24)
	_model.spar(Vector3(0.0, 19.5, 0.0), Vector3(0.0, 20.8, 0.0), 0.035, 0.015)
	Buildings.door(_model, Vector3(0.0, 0.7, 2.52), Vector3.BACK, Color("ad3f33"), 1.0, 2.1)
	for i in 3:
		var y := 5.0 + i * 3.6
		Buildings.window(_model, Vector3(0.0, 0.7 + y, width.call(y) - 0.04), Vector3.BACK, Color(0, 0, 0, 0), 0.5, 0.9)
	_solid_pole(Vector3(0.0, -1.0, 0.0), 3.0, 14.0)
	var beam := LightBeam.new()
	beam.position = _model.place * Vector3(0.0, 16.9, 0.0)
	island.add_part(beam, "LightBeam")
	island.keep_clear(HEADLAND.x, HEADLAND.y, 7.0)
	island.add_shade(HEADLAND.x, HEADLAND.y, 4.0)
	_path(PackedVector3Array([_round_bay(-40.0, STREET), _model.place * Vector3(0.0, 0.0, 6.0)]), 2.4)
	_stop(_model.place * Vector3(0.0, 0.0, 6.0), _round_bay(0.0, 0.0))
