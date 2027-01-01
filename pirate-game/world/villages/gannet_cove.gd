@tool
class_name GannetCove
extends Village
## A farming village: thatched cottages beside a lane that winds up one big green hill, fields
## of wheat and pumpkins, a barn, and a windmill at the top.

@warning_ignore_start("integer_division")

const COB: Array[Color] = [Color("dcc69a"), Color("d3b382"), Color("e3d3b4"), Color("cda57c")]
const PAINTS: Array[Color] = [Color("5d7f4a"), Color("9c4d30"), Color("c79a45"), Color("41707a")]
const THATCH := Color("988560")
const LINEN_WHITE := Color("d9cfba")

const SQUARE := Vector2(0.0, 66.0)
const LANE: Array[Vector2] = [Vector2(-6, 64), Vector2(-16, 60), Vector2(-31, 52), Vector2(-41, 38), Vector2(-35, 24), Vector2(-18, 22), Vector2(0, 28), Vector2(17, 26), Vector2(26, 13), Vector2(18, 1), Vector2(6, -3)]
const FARM_LANE: Array[Vector2] = [Vector2(6, 64), Vector2(18, 61), Vector2(33, 53), Vector2(45, 41), Vector2(47, 33)]
## Each cottage: x, z, and the bit of lane its door faces.
const COTTAGES: Array[Vector4] = [Vector4(-27, 68, -17, 60), Vector4(-43, 57, -32, 51), Vector4(-24, 41, -32, 50), Vector4(-53, 33, -41, 37),
		Vector4(-44, 14, -35, 23), Vector4(-19, 11, -18, 21), Vector4(9, 38, 8, 28), Vector4(38, 21, 25, 16)]
const MILL := Vector2(-3, -11)
const BARN := Vector2(30, 40)
const WHEAT := Vector3(57, 25, 10.5)
const PUMPKINS := Vector3(48, 55, 9.0)


func shape_land(on_island: Island) -> void:
	island = on_island
	island.make_level(SQUARE.x, SQUARE.y, 13.0, 2.7, 0.8)
	for lane: Array[Vector2] in [LANE, FARM_LANE]:
		for i in lane.size() - 1:
			for step in 4:
				var spot := lane[i].lerp(lane[i + 1], step / 4.0)
				island.make_level(spot.x, spot.y, 3.0, NAN, 1.0)
	for cottage in COTTAGES:
		var here := island.ground(cottage.x, cottage.y)
		var there := island.ground(cottage.z, cottage.w)
		island.make_level(cottage.x, cottage.y, 6.0, lerpf(here, there, 0.8), 0.55)
	island.make_level(MILL.x, MILL.y, 9.0, NAN, 0.8)
	island.make_level(BARN.x, BARN.y, 9.0, island.ground(34, 50) + 1.0, 0.6)
	for field: Vector3 in [WHEAT, PUMPKINS]:
		island.make_level(field.x, field.y, field.z, maxf(island.ground(field.x, field.y), 2.6), 0.5)


func _lay_out() -> void:
	center = island.on_ground(SQUARE.x, SQUARE.y)
	_pier(Buildings.PLANK)
	var foot := Vector3(0.0, 0.0, pier_start - 3.5)
	_path(PackedVector3Array([foot, Vector3(0, 0, 69.5), Vector3(-6, 0, 64)]), 4.0)
	_path(PackedVector3Array([Vector3(0, 0, 69.5), Vector3(6, 0, 64), Vector3(-6, 0, 64)]), 4.0)
	for lane: Array[Vector2] in [LANE, FARM_LANE]:
		var spots := PackedVector3Array()
		for spot in lane:
			spots.append(Vector3(spot.x, 0.0, spot.y))
		_path(spots, 3.0)
	island.keep_clear(SQUARE.x, SQUARE.y, 14.0)

	_stand(0.0, 66.6, 0.0, 90.0)
	Buildings.well(_model, Color("7a5a44"))
	_solid_pole(Vector3(0.0, -0.2, 0.0), 1.1, 2.0)
	_block(Vector3.ZERO, 1.3)
	_stop(Vector3(-2.4, 0.0, 67.0), Vector3(0.0, 0.0, 66.6))
	for spot: Vector2 in [Vector2(-3.6, 72.5), Vector2(3.6, 72.5), Vector2(-20, 55), Vector2(-37, 45), Vector2(4, 24)]:
		_stand(spot.x, spot.y, 0.0, 66.0)
		Buildings.lamp_post(_model)
		_solid_pole(Vector3.ZERO, 0.12, 2.6)
	_lamp(island.on_ground(0.0, 67.0) + Vector3.UP * 4.5, 24.0, 2.2)
	_lamp(island.on_ground(-28.0, 50.0) + Vector3.UP * 4.0, 22.0, 2.0)
	_lamp(island.on_ground(0.0, 28.0) + Vector3.UP * 4.0, 20.0, 1.8)

	for i in COTTAGES.size():
		var spot := COTTAGES[i]
		_stand(spot.x, spot.y, spot.z, spot.w)
		_cottage(Vector3(_random.randf_range(6.0, 7.2), 2.5, _random.randf_range(4.8, 5.4)), COB[i % COB.size()], PAINTS[i % PAINTS.size()])
		island.keep_clear(spot.x, spot.y, 7.0)
		island.add_shade(spot.x, spot.y, 5.0)
	_add_shops()
	_add_tally()
	_add_mill()
	_add_barn()
	_add_fields()
	for i in 9: # an orchard near the top
		var spot := Vector2(27.0 + (i % 3) * 6.5, -8.0 - (i / 3) * 6.5)
		island.add_plant(Plants.Kind.TREE, spot.x, spot.y, 0.8)
		island.keep_clear(spot.x, spot.y, 3.0)
	for lane: Array[Vector2] in [LANE, FARM_LANE]:
		for i in lane.size() - 1:
			for step: float in [0.0, 0.5]:
				var spot := lane[i].lerp(lane[i + 1], step)
				island.keep_clear(spot.x, spot.y, 4.5)


## Thick, rounded walls under a deep roof of straw.
func _cottage(size: Vector3, wall: Color, paint: Color) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var high := 0.3 + size.y
	_model.use(Surface.COBBLES, Buildings.STONE).box(Vector3(0.0, -0.5, 0.0), Vector3(size.x + 0.3, 1.6, size.z + 0.3), 0.14)
	_model.use(Surface.PLASTER, wall).box(Vector3(0.0, high * 0.5, 0.0), Vector3(size.x, high + 0.3, size.z), 0.16)
	_model.use(Surface.THATCH, THATCH)
	Buildings.hip(_model, Vector3(0.0, high - 0.05, 0.0), Vector3(size.x + 1.9, 3.0, size.z + 1.9), size.x * 0.42, 0.42, 0.36)
	# A roll of straw along the ridge, held down with hazel rods.
	_model.use(Surface.THATCH, THATCH.darkened(0.2)).tube(PackedVector3Array([Vector3(-size.x * 0.24, high + 3.05, 0.0), Vector3(0.0, high + 3.12, 0.0), Vector3(size.x * 0.24, high + 3.05, 0.0)]), PackedFloat32Array([0.2, 0.23, 0.2]), 10)
	Buildings.chimney(_model, Vector3(x * 0.62, high + 0.4, -0.5), 3.4, Buildings.STONE)
	_smoke(Vector3(x * 0.62, high + 4.3, -0.5))
	_solid(Vector3(0.0, high * 0.5 + 0.5, 0.0), Vector3(size.x + 0.2, high + 1.6, size.z + 0.2))

	# A porch with crooked posts.
	Buildings.door(_model, Vector3(0.0, 0.3, z), Vector3.BACK, paint)
	_front_door(0.0, z)
	_model.use(Surface.THATCH, THATCH)
	Buildings.gable(_model, Vector3(0.0, 2.45, z + 0.55), Vector3(2.2, 0.75, 1.5), 0.2, 0.0)
	_model.use(Surface.BARK, Buildings.TIMBER)
	for side: float in [-1.0, 1.0]:
		_model.tube(PackedVector3Array([Vector3(side * 0.95, -0.3, z + 1.15), Vector3(side * 0.88, 1.2, z + 1.12), Vector3(side * 0.95, 2.6, z + 1.1)]), PackedFloat32Array([0.08, 0.07, 0.07]), 8)
	for side: float in [-1.0, 1.0]:
		Buildings.window(_model, Vector3(side * x * 0.62, 1.55, z), Vector3.BACK, paint, 0.85, 0.95)
		Buildings.window(_model, Vector3(side * x, 1.55, 0.2), Vector3(side, 0.0, 0.0), paint, 0.85, 0.95)
		Buildings.flower_box(_details, _leaves, Vector3(side * x * 0.62, 0.92, z + 0.06), Vector3.BACK, [Color("d6456a"), Color("f0b93a"), Color("e9e4ee")][_random.randi() % 3])
		_leaves.place = _model.place
	if _random.randf() < 0.6:
		Buildings.woodpile(_small(Vector3(-x - 0.6, 0.0, 0.0), -PI * 0.5))
	else:
		Buildings.barrel(_model, Vector3(x + 0.5, 0.0, z * 0.6))
	# A vegetable patch behind a low wall.
	var wall_points := PackedVector3Array()
	for corner: Vector2 in [Vector2(x + 0.8, z + 1.6), Vector2(x + 3.8, z + 1.6), Vector2(x + 3.8, z - 2.6)]:
		var spot := _model.place * Vector3(corner.x, 0.0, corner.y)
		wall_points.append(_model.place.affine_inverse() * island.on_ground(spot.x, spot.z))
	Buildings.stone_wall(_model, wall_points, 0.7)
	for i in 8:
		_cabbage(Vector3(x + 1.5 + (i % 2) * 0.9, 0.0, z + 0.7 - (i / 2) * 0.8))


func _cabbage(where: Vector3) -> void:
	var spot := _model.place * where
	spot.y = island.ground(spot.x, spot.z)
	var before := _leaves.place
	_leaves.place = Transform3D(Basis.IDENTITY, spot)
	for i in 9:
		var out := Vector3(cos(i * 2.4), 0.0, sin(i * 2.4))
		_leaves.use(Surface.PLAIN, Color("7fa35a").lerp(Color("a9c274"), i / 9.0))
		_leaves.leaf(out * 0.03, (out * (1.0 - i * 0.07) + Vector3.UP * (0.25 + i * 0.1)).normalized() * 0.32, Vector3.UP + out * -0.4, 0.3, Vector3.UP + out * 0.5, 0.2)
	_leaves.place = before


func _add_shops() -> void:
	_stand(-10.0, 69.0, 0.0, 67.0)
	Buildings.stall(_model, Color("5d7f4a"), [Color("d0762a"), Color("c23a34"), Color("7d9c46"), Color("e2c65a"), Color("8a5a86")])
	_solid(Vector3(0.0, 0.5, 0.6), Vector3(3.8, 1.2, 0.95))
	trader_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45))
	for i in 3:
		Buildings.pumpkin(_model, Vector3(-2.7 + 0.25 * (i % 2), 0.0, -0.6 + i * 0.7), 0.8 + 0.15 * i)
	_supplies_beside(3.15)
	_shop(trader_spot)

	_stand(10.0, 69.0, 0.0, 67.0)
	Buildings.map_table(_model, Color("c79a45"))
	_solid(Vector3(0.0, 0.5, 0.6), Vector3(3.8, 1.2, 0.95))
	map_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45))
	_shop(map_spot)

	_stand(-13.5, 76.5, -3.0, 73.0)
	Buildings.forge(_model)
	_solid(Vector3(-1.3, 1.2, -1.2), Vector3(1.8, 2.6, 1.5))
	_solid(Vector3(0.75, 0.45, -0.3), Vector3(0.6, 1.0, 0.5))
	_solid(Vector3(2.0, 0.7, -0.8), Vector3(1.3, 1.6, 2.0))
	smith_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.1, 0.0, -0.5))
	_smoke(Vector3(-1.3, 3.0, -1.5))
	_shop(smith_spot)

	_stand(16.0, 78.0, 4.0, 72.0)
	Buildings.workshop(_model, Surface.THATCH, THATCH)
	_solid(Vector3(0.0, 1.4, -1.9), Vector3(5.6, 3.0, 0.4))
	_solid(Vector3(0.6, 0.45, -0.9), Vector3(5.2, 0.95, 0.9))
	shipwright_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.5))
	_shop(shipwright_spot)


func _shop(shop: Transform3D) -> void:
	var front := shop * Vector3(0.0, 0.0, 2.6)
	_join_path(front, 2.6)
	_stop(front, shop.origin)
	island.keep_clear(shop.origin.x, shop.origin.z, 4.5)


## Where Ines Marrow counts the boats: a board with a mark for each one, and the book she writes them in.
func _add_tally() -> void:
	_stand(6.4, 75.0, 1.0, 92.0)
	Buildings.barrel(_model, Vector3(0.95, 0.0, 0.25), 1.05)
	_solid_pole(Vector3(0.95, 0.0, 0.25), 0.42, 1.1)
	_model.use(Surface.LEATHER, Color("5a3428")).box(Vector3(0.95, 1.04, 0.25), Vector3(0.52, 0.035, 0.36), 0.01) # the book
	for side: float in [-1.0, 1.0]:
		_model.use(Surface.CLOTH, Color("e6dabc")).box(Vector3(0.95 + side * 0.122, 1.07, 0.25), Vector3(0.235, 0.03, 0.32), 0.012)
	for i in 6:
		_model.use(Surface.PLAIN, Color("4a3b30")).box(Vector3(0.95 - 0.12, 1.087, 0.14 + i * 0.042), Vector3(0.16 - 0.05 * (i % 2), 0.002, 0.008), 0.0)
	_model.place = _model.place * Transform3D(Basis(Vector3.UP, 0.28), Vector3(-1.05, 0.0, 0.1))
	# The board's next to her. Ten boats, in fives, and one that hasn't got a line through it.
	for x: float in [-1.15, 0.55]:
		_model.use(Surface.WOOD, Buildings.TIMBER).spar(Vector3(x, -0.4, -0.95), Vector3(x, 2.25, -0.95), 0.06, 0.055)
	_model.use(Surface.PLANKS, Color("3c4246")).box(Vector3(-0.3, 1.55, -0.9), Vector3(1.75, 1.05, 0.05), 0.01)
	_model.use(Surface.WOOD, Buildings.PLANK)
	for y: float in [1.0, 2.1]:
		_model.box(Vector3(-0.3, y, -0.88), Vector3(1.9, 0.09, 0.1), 0.012)
	_model.use(Surface.PLAIN, Color("e9e4d6"))
	for row in 2:
		for i in 4:
			_model.spar(Vector3(-0.95 + i * 0.13, 1.72 - row * 0.42, -0.868), Vector3(-0.94 + i * 0.13, 1.96 - row * 0.42, -0.868), 0.011, 0.011, 4)
			_model.spar(Vector3(-0.2 + i * 0.13, 1.72 - row * 0.42, -0.868), Vector3(-0.19 + i * 0.13, 1.96 - row * 0.42, -0.868), 0.011, 0.011, 4)
		_model.spar(Vector3(-1.01, 1.74 - row * 0.42, -0.866), Vector3(-0.49, 1.94 - row * 0.42, -0.866), 0.011, 0.011, 4)
	_model.spar(Vector3(-0.26, 1.74, -0.866), Vector3(0.26, 1.94, -0.866), 0.011, 0.011, 4)
	_solid(Vector3(-0.3, 1.1, -0.95), Vector3(1.9, 2.3, 0.2))
	_stand(6.4, 75.0, 1.0, 92.0)
	_tell_story("ines", Vector3(-0.05, 0.0, -0.1))


func _add_mill() -> void:
	_stand(MILL.x, MILL.y, 4.0, 40.0)
	Buildings.windmill(_model, Color("e6dcc6"), THATCH)
	_solid_pole(Vector3(0.0, -1.0, 0.0), 3.2, 11.0)
	var blades := MeshMaker.new()
	Buildings.windmill_blades(blades)
	var turning: MeshInstance3D = blades.part()
	turning.set_script(preload("res://world/windmill_blades.gd"))
	turning.transform = _model.place * Transform3D(Basis.IDENTITY, Buildings.windmill_hub())
	island.add_part(turning, "WindmillBlades")
	for spot: Vector2 in [Vector2(4.6, 1.0), Vector2(5.4, -1.2), Vector2(4.4, -3.0)]:
		Buildings.sack(_model, Vector3(spot.x, 0.0, spot.y), 1.1)
	Buildings.cart(_small(Vector3(-5.5, 0.0, 1.5), 0.7))
	_stop(_model.place * Vector3(3.6, 0.0, 6.0), _model.place * Vector3(0.0, 0.0, 60.0))
	_join_path(_model.place * Vector3(3.6, 0.0, 6.0))
	island.keep_clear(MILL.x, MILL.y, 9.0)
	island.add_shade(MILL.x, MILL.y, 5.0)


## A big barn with its doors open and hay in the loft.
func _add_barn() -> void:
	const RED := Color("8a4a38")
	_stand(BARN.x, BARN.y, 36.0, 51.0)
	_model.use(Surface.COBBLES, Buildings.STONE).box(Vector3(0.0, -0.35, 0.0), Vector3(8.6, 1.5, 11.3), 0.06)
	_model.along = Vector3.UP
	_model.use(Surface.PLANKS, RED)
	for side: float in [-1.0, 1.0]:
		_model.box(Vector3(side * 4.1, 2.2, 0.0), Vector3(0.16, 3.8, 11.0), 0.0)
		_model.box(Vector3(side * 2.85, 2.2, 5.45), Vector3(2.6, 3.8, 0.16), 0.0)
	_model.box(Vector3(0.0, 2.2, -5.45), Vector3(8.3, 3.8, 0.16), 0.0)
	_model.box(Vector3(0.0, 3.75, 5.45), Vector3(3.2, 0.7, 0.16), 0.0)
	_model.along = Vector3.ZERO
	_model.use(Surface.PLAIN, Color("2b2019")).box(Vector3(0.0, 1.9, 4.6), Vector3(8.0, 3.2, 0.05), 0.0) # dark inside
	var before := _model.place
	_model.place = before * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	_model.along = Vector3.UP
	_model.use(Surface.PLANKS, RED.darkened(0.08))
	Buildings.gable_ends(_model, Vector3(0.0, 4.1, 0.0), 11.0, 3.3, 8.3)
	_model.along = Vector3.ZERO
	_model.use(Surface.THATCH, THATCH)
	Buildings.gable(_model, Vector3(0.0, 3.85, 0.0), Vector3(12.4, 3.6, 10.0), 0.3)
	_model.place = before
	_model.use(Surface.WOOD, LINEN_WHITE)
	for x: float in [-4.12, -1.55, 1.55, 4.12]:
		_model.box(Vector3(x, 2.2, 5.52), Vector3(0.2, 3.8, 0.1))
	_model.box(Vector3(0.0, 4.12, 5.52), Vector3(8.4, 0.2, 0.1))
	for side: float in [-1.0, 1.0]: # doors swung open, with crosses on them
		_model.place = before * Transform3D(Basis(Vector3.UP, side * -2.2), Vector3(side * 1.55, 0.0, 5.6)) * Transform3D(Basis.IDENTITY, Vector3(side * -0.78, 1.95, 0.0))
		_model.along = Vector3.UP
		_model.use(Surface.PLANKS, RED).box(Vector3.ZERO, Vector3(1.5, 3.1, 0.09), 0.006)
		_model.along = Vector3.ZERO
		_model.use(Surface.WOOD, LINEN_WHITE)
		for face: float in [-0.06, 0.06]:
			_model.spar(Vector3(-0.66, -1.45, face), Vector3(0.66, 1.45, face), 0.06, 0.06, 4)
			_model.spar(Vector3(0.66, -1.45, face), Vector3(-0.66, 1.45, face), 0.06, 0.06, 4)
	_model.place = before
	_model.use(Surface.PLAIN, Color("2b2019")).box(Vector3(0.0, 5.3, 5.5), Vector3(1.5, 1.3, 0.06), 0.0)
	_model.use(Surface.THATCH, Buildings.STRAW).ball(Vector3(0.0, 4.95, 5.4), Vector3(1.4, 0.8, 0.7), 12, 0.12)
	_model.use(Surface.WOOD, Buildings.TIMBER).spar(Vector3(0.0, 6.55, 4.6), Vector3(0.0, 6.55, 7.0), 0.09, 0.09)
	_model.use(Surface.ROPE, Buildings.ROPE).spar(Vector3(0.0, 6.5, 6.7), Vector3(0.0, 4.1, 6.7), 0.022, 0.022)
	for spot: Vector3 in [Vector3(-2.4, 0.0, 4.9), Vector3(2.5, 0.0, 4.9), Vector3(5.9, 0.0, 3.2)]:
		_model.place = before * Transform3D(Basis(Vector3.UP, spot.x), spot)
		Buildings.bale(_model)
	_model.place = before
	_solid(Vector3(0.0, 2.6, 0.0), Vector3(8.5, 5.6, 11.2))
	_stand(BARN.x + 9.5, BARN.y - 1.5, BARN.x, BARN.y)
	Buildings.haystack(_model, 1.1)
	_solid_pole(Vector3(0.0, -0.3, 0.0), 1.5, 2.4)
	_stand(BARN.x + 9.0, BARN.y + 3.5, 36.0, 51.0)
	Buildings.cart(_details)
	island.keep_clear(BARN.x, BARN.y, 10.0)
	island.keep_clear(BARN.x + 9.0, BARN.y, 4.0)
	island.add_shade(BARN.x, BARN.y, 7.0)
	yard = Vector3(34.0, 52.0, 6.0)
	_stop(island.on_ground(35.0, 50.0), island.on_ground(BARN.x, BARN.y))


func _add_fields() -> void:
	_stand(WHEAT.x, WHEAT.y, 47.0, 33.0)
	_field(Vector2(15.0, 12.0))
	_leaves.sway = 0.1
	for row in 21:
		for i in 46:
			var spot := Vector3(-7.1 + i * 0.315 + _random.randf_range(-0.08, 0.08), 0.1, -5.7 + row * 0.565 + _random.randf_range(-0.07, 0.07))
			var tall := _random.randf_range(0.75, 1.0)
			var lean := Vector3(_random.randf_range(-0.16, 0.16), 1.0, _random.randf_range(-0.12, 0.2)).normalized()
			var side := Vector3(_random.randf_range(-1.0, 1.0), 0.0, 1.0)
			_leaves.light = 0.8
			_leaves.use(Surface.PLAIN, Color("a8a04e")).leaf(spot, lean * tall, side, 0.06, Vector3.UP)
			_leaves.light = 1.0
			_leaves.use(Surface.PLAIN, Color("dbb65a").darkened(_random.randf() * 0.15)).leaf(spot + lean * tall * 0.8, lean * 0.34, side, 0.11, Vector3(0.0, 1.0, 0.4), 0.5)
	_leaves.sway = 0.0
	_model.place = _model.place * Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.5, 0.35, 0.4))
	Buildings.scarecrow(_model)

	_stand(PUMPKINS.x, PUMPKINS.y, 38.0, 48.0)
	_field(Vector2(11.0, 9.0))
	for i in 30:
		var spot := Vector3(-4.6 + (i % 6) * 1.8 + _random.randf_range(-0.3, 0.3), 0.1, -3.4 + (i / 6) * 1.7 + _random.randf_range(-0.3, 0.3))
		Buildings.pumpkin(_model, spot, _random.randf_range(0.5, 1.0))
		_leaves.sway = 0.02
		for j in 9:
			var out := Vector3(cos(j * 2.4 + i), 0.0, sin(j * 2.4 + i))
			_leaves.use(Surface.PLAIN, Color("5d8a3e").lerp(Color("86a852"), _random.randf()))
			_leaves.leaf(spot + out * _random.randf_range(0.25, 0.6) + Vector3.UP * _random.randf_range(0.1, 0.24), (out + Vector3.UP * 0.35).normalized() * 0.4, Vector3.UP, 0.4, Vector3.UP + out * 0.3, 0.15)
	_leaves.sway = 0.0


## Ploughed earth with a fence round it.
func _field(size: Vector2) -> void:
	var rows: Array[PackedVector3Array] = []
	var count := int(size.y / 0.565) * 2
	for i in count + 1:
		var row := PackedVector3Array()
		var z := (float(i) / count - 0.5) * size.y
		for j in 9:
			row.append(Vector3((j / 8.0 - 0.5) * size.x, (0.13 if i % 2 else 0.0) - (0.12 if i == 0 or i == count else 0.0), z))
		rows.append(row)
	_model.use(Surface.DIRT, Color("6d5138")).sheet(rows)
	var half := size * 0.5 + Vector2(0.9, 0.9)
	for side: Array in [[Vector2(-half.x, half.y), Vector2(-half.x, -half.y)], [Vector2(-half.x, -half.y), Vector2(half.x, -half.y)],
			[Vector2(half.x, -half.y), Vector2(half.x, half.y)], [Vector2(half.x, half.y), Vector2(1.4, half.y)], [Vector2(-1.4, half.y), Vector2(-half.x, half.y)]]:
		var posts := PackedVector3Array()
		var parts := maxi(roundi(side[0].distance_to(side[1]) / 2.1), 1)
		for i in parts + 1:
			var flat_spot: Vector2 = side[0].lerp(side[1], float(i) / parts)
			var spot := _model.place * Vector3(flat_spot.x, 0.0, flat_spot.y)
			posts.append(_model.place.affine_inverse() * island.on_ground(spot.x, spot.z))
		Buildings.fence(_model, posts)
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.35, 0.35]:
			var spot := _model.place * Vector3(x * size.x, 0.0, z * size.y)
			island.keep_clear(spot.x, spot.z, size.y * 0.5)
