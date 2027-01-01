@tool
class_name PortEmber
extends Village
## A walled port on black sand: a stone quay with cannons, a gate, a cobbled street of tall
## timbered houses, and a watchtower whose fire never goes out.

const BLACKSTONE := Color("6c6761")
const DARK_WOOD := Color("3f2f25")
const SLATE := Color("4a3f3f")
const PLASTERS: Array[Color] = [Color("cdb48a"), Color("b98a63"), Color("d6cbb4"), Color("a9614a"), Color("b9a98c")]
const PAINTS: Array[Color] = [Color("8c2f26"), Color("2f4a57"), Color("5b5a34"), Color("8a5a2a")]
const BANNER := Color("9c2a22")

const QUAY := 2.6 # how high the quay is
const GATE := 59.0 # z of the wall
const TOWER := Vector2(0.0, 2.0)


func shape_land(on_island: Island) -> void:
	island = on_island
	island.make_level_box(Vector2(-29.0, 55.0), Vector2(29.0, 70.0), QUAY, 5.0)
	island.make_level_box(Vector2(-16.0, 70.0), Vector2(16.0, 71.0), QUAY, 3.0)
	for i in 9: # the street climbs a little towards the tower
		var z := 54.0 - i * 6.0
		island.make_level_box(Vector2(-13.0, z), Vector2(13.0, z - 6.0), _street_height(z - 3.0), 5.0)


func _street_height(z: float) -> float:
	return QUAY + maxf(54.0 - z, 0.0) * 0.075


func _lay_out() -> void:
	center = island.on_ground(0.0, 68.0)
	_add_quay()
	_pier(Buildings.PLANK.darkened(0.25), false)
	var market := Vector3(0.0, 0.0, 69.0)
	_path(PackedVector3Array([Vector3(0.0, 0.0, pier_start - 3.5), market, Vector3(0.0, 0.0, GATE), Vector3(0.0, 0.0, 50.0), Vector3(0.0, 0.0, 40.0),
			Vector3(0.0, 0.0, 30.0), Vector3(0.0, 0.0, 20.0), Vector3(0.0, 0.0, 11.0)]), 6.5)
	_path(PackedVector3Array([Vector3(-21.0, 0.0, 67.0), Vector3(-10.0, 0.0, 69.0), market, Vector3(10.0, 0.0, 69.0), Vector3(21.0, 0.0, 67.0)]), 7.0)
	_add_wall()
	_add_shops()
	for i in 5:
		for side: float in [-1.0, 1.0]:
			if i == 4 and side < 0.0:
				continue # room for a square with a well
			var z := 50.0 - i * 7.6
			_stand(side * 8.3, z, 0.0, z)
			_town_house(Vector2(6.3 + 0.7 * float((i + int(side > 0.0)) % 2), 7.0), 2 + (i + int(side)) % 2, PLASTERS[(i * 2 + int(side > 0.0)) % PLASTERS.size()], PAINTS[(i + int(side > 0.0)) % PAINTS.size()])
			island.add_shade(side * 8.3, z, 5.0)
	_stand(-8.0, 19.5, 0.0, 19.5)
	Buildings.well(_model, SLATE)
	_solid_pole(Vector3(0.0, -0.2, 0.0), 1.1, 2.0)
	_block(Vector3.ZERO, 1.3)
	_join_path(island.on_ground(-5.6, 19.5), 4.0)
	_stop(island.on_ground(-5.6, 19.5), island.on_ground(-8.0, 19.5))
	_add_story_corner()
	_add_tower()
	for spot: Vector3 in [Vector3(-3.6, 46.2, 1.0), Vector3(3.6, 38.6, -1.0), Vector3(-3.6, 31.0, 1.0), Vector3(3.6, 23.4, -1.0)]:
		_stand(spot.x, spot.y, spot.x + spot.z, spot.y)
		Buildings.lamp_post(_model)
		_solid_pole(Vector3.ZERO, 0.12, 2.6)
	_lamp(island.on_ground(0.0, 42.0) + Vector3.UP * 4.2, 20.0, 2.2)
	_lamp(island.on_ground(0.0, 25.0) + Vector3.UP * 4.2, 20.0, 2.2)
	for z in range(-4, 80, 7):
		island.keep_clear(0.0, z, 15.0)
	for x: float in [-26.0, 26.0]:
		island.keep_clear(x, 66.0, 12.0)


# --- The quay and the wall ------------------------------------------------------------

func _add_quay() -> void:
	# The quay is built out over the beach, so the pier starts from the end of it.
	const WIDE := 33.0
	var front := pier_start + 4.0
	_model.place = Transform3D.IDENTITY
	_decks.append(Deck.new(Vector3(-WIDE * 0.5, QUAY, (66.0 + front) * 0.5), Vector3(WIDE * 0.5, QUAY, (66.0 + front) * 0.5), front - 66.0))
	_model.use(Surface.MASONRY, BLACKSTONE)
	_model.box(Vector3(0.0, QUAY - 2.6, (66.0 + front) * 0.5), Vector3(WIDE, 5.2 - 0.12, front - 66.0), 0.08)
	_solid_floor(Vector3(0.0, QUAY - 2.6, (66.0 + front) * 0.5), Vector3(WIDE, 5.2, front - 66.0))
	_model.use(Surface.COBBLES, BLACKSTONE.lightened(0.12)).box(Vector3(0.0, QUAY - 0.05, (66.0 + front) * 0.5 - 0.4), Vector3(WIDE - 0.9, 0.1, front - 66.8), 0.0)
	_model.use(Surface.MASONRY, BLACKSTONE.lightened(0.06)) # big stones along the edge
	for i in 11:
		var x := (i - 5) * 3.0
		if absf(x) > 2.5:
			_model.box(Vector3(x, QUAY + 0.02, front - 0.32), Vector3(2.96, 0.24, 0.7), 0.04)
	# Steps down to the pier.
	for i in 3:
		_model.box(Vector3(0.0, QUAY - 0.2 - i * 0.33, front + 0.28 + i * 0.42), Vector3(4.4, 0.34, 0.5), 0.03)
	_decks.append(Deck.new(Vector3(0.0, QUAY, front - 0.02), Vector3(0.0, PIER_HEIGHT, front + 1.5), PIER_WIDTH))
	_model.place = Transform3D(Basis.looking_at(Vector3(0.0, PIER_HEIGHT - QUAY, 1.52)), Vector3(0.0, QUAY, front - 0.02))
	_solid_floor(Vector3(0.0, -0.15, -0.9), Vector3(4.2, 0.3, 1.9))
	_model.place = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		_ladder(Vector3(side * 9.75, QUAY, front), Vector3.BACK, DARK_WOOD)
		for i in 2:
			_model.place = Transform3D(Basis.IDENTITY, Vector3(side * (6.5 + i * 6.5), QUAY, front - 1.7))
			Buildings.cannon(_model)
			_solid(Vector3(0.0, 0.45, 0.0), Vector3(0.9, 0.9, 1.9))
			_block(Vector3.ZERO, 1.0)
			_shot_pile(Vector3(side * 1.4, 0.0, -0.7))
		_model.place = Transform3D(Basis(Vector3.UP, side * 0.8), Vector3(side * 15.2, QUAY, front - 1.4))
		Buildings.brazier(_model)
		_solid_pole(Vector3.ZERO, 0.4, 1.0)
		_fire(Vector3(0.0, 0.92, 0.0), 0.75)
	# A crane for unloading ships.
	_model.place = Transform3D(Basis(Vector3.UP, 0.5), Vector3(3.6, QUAY, front - 1.6))
	_model.use(Surface.WOOD, DARK_WOOD)
	_model.box(Vector3(0.0, 0.12, 0.0), Vector3(1.6, 0.24, 1.6))
	_model.box(Vector3(0.0, 1.9, 0.0), Vector3(0.3, 3.6, 0.3))
	_model.spar(Vector3(0.0, 1.2, 0.0), Vector3(0.0, 4.1, 2.9), 0.13, 0.1)
	_model.spar(Vector3(0.0, 3.6, 0.0), Vector3(0.0, 4.05, 2.8), 0.05, 0.05)
	_model.use(Surface.ROPE, Buildings.ROPE).spar(Vector3(0.0, 4.0, 2.75), Vector3(0.0, 1.9, 2.75), 0.025, 0.025)
	Buildings.crate(_model, Vector3(0.0, 1.45, 2.75), 0.8, 0.3)
	_solid(Vector3(0.0, 1.2, 0.0), Vector3(1.4, 2.4, 1.4))
	_block(Vector3.ZERO, 1.0)
	island.keep_clear(0.0, 74.0, 16.0)


func _shot_pile(where: Vector3) -> void:
	_model.use(Surface.IRON, Color("33363a"))
	for layer in 3:
		for x in 3 - layer:
			for z in 3 - layer:
				_model.ball(where + Vector3((x + layer * 0.5) * 0.22, 0.11 + layer * 0.16, (z + layer * 0.5) * 0.22), Vector3.ONE * 0.22, 8)


func _add_wall() -> void:
	const HIGH := 5.4
	const THICK := 1.7
	_model.place = Transform3D(Basis.IDENTITY, Vector3(0.0, QUAY, GATE))
	for side: float in [-1.0, 1.0]:
		var from := 4.6
		var to := 27.0
		var middle := Vector3(side * (from + to) * 0.5, HIGH * 0.5 - 1.0, 0.0)
		_model.use(Surface.MASONRY, BLACKSTONE).box(middle, Vector3(to - from, HIGH + 2.0, THICK), 0.05)
		_solid(middle, Vector3(to - from, HIGH + 4.0, THICK))
		_battlements(Vector3(side * from, HIGH, THICK * 0.5 - 0.2), Vector3(side * to, HIGH, THICK * 0.5 - 0.2))
		# Round towers beside the gate and at the ends.
		for spot: Array in [[side * 3.9, 1.75, 7.6], [side * 27.0, 2.6, 7.2]]:
			_round_tower(Vector3(spot[0], 0.0, 0.0), spot[1], spot[2])
		_banner(Vector3(side * 3.9, 5.9, 1.8), 1.25, 3.0)
		_banner(Vector3(side * 15.5, 5.0, 0.9), 1.5, 3.2)
	# The arch over the gate.
	_model.use(Surface.MASONRY, BLACKSTONE)
	const WIDE := 2.3
	for i in 8:
		var a := PI * i / 8.0
		var b := PI * (i + 1) / 8.0
		for way: float in [-1.0, 1.0]:
			var low_a := Vector3(-cos(a) * WIDE, 3.0 + sin(a) * 1.7, way * THICK * 0.5)
			var low_b := Vector3(-cos(b) * WIDE, 3.0 + sin(b) * 1.7, way * THICK * 0.5)
			_model.quad(low_a, Vector3(low_a.x, 6.6, low_a.z), Vector3(low_b.x, 6.6, low_b.z), low_b, Vector3(0.0, 0.0, way))
		_model.quad(Vector3(-cos(a) * WIDE, 3.0 + sin(a) * 1.7, THICK * 0.5), Vector3(-cos(a) * WIDE, 3.0 + sin(a) * 1.7, -THICK * 0.5),
				Vector3(-cos(b) * WIDE, 3.0 + sin(b) * 1.7, -THICK * 0.5), Vector3(-cos(b) * WIDE, 3.0 + sin(b) * 1.7, THICK * 0.5), Vector3.DOWN)
	_model.box(Vector3(0.0, 6.7, 0.0), Vector3(5.0, 0.3, THICK + 0.3), 0.04)
	_solid_floor(Vector3(0.0, 6.0, 0.0), Vector3(5.0, 2.4, THICK))
	_battlements(Vector3(-2.2, 6.85, THICK * 0.5 - 0.1), Vector3(2.2, 6.85, THICK * 0.5 - 0.1))
	_model.use(Surface.IRON, Buildings.IRON) # the portcullis, pulled up
	for i in 6:
		var x := -1.7 + i * 0.68
		_model.spar(Vector3(x, 3.55, 0.35), Vector3(x, 4.7, 0.35), 0.04, 0.04, 5)
		_model.spar(Vector3(x, 3.55, 0.35), Vector3(x, 3.3, 0.35), 0.045, 0.0, 5)
	_model.spar(Vector3(-2.2, 3.85, 0.35), Vector3(2.2, 3.85, 0.35), 0.035, 0.035, 5)
	for side: float in [-1.0, 1.0]: # torches
		_model.use(Surface.IRON, Buildings.IRON).spar(Vector3(side * 2.75, 2.6, 1.25), Vector3(side * 2.75, 3.1, 1.9), 0.05, 0.08)
		_fire(Vector3(side * 2.75, 3.05, 1.92), 0.42)


## The tooth-shaped tops of walls.
func _battlements(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	var count := maxi(roundi(length / 1.7), 1)
	_model.use(Surface.MASONRY, BLACKSTONE)
	for i in count:
		var spot := from.lerp(to, (i + 0.5) / count)
		_model.box(spot + Vector3.UP * 0.42, Vector3(length / count * 0.58, 0.9, 0.5), 0.03)


func _round_tower(foot: Vector3, wide: float, high: float) -> void:
	_model.use(Surface.MASONRY, BLACKSTONE)
	_model.lathe(foot, PackedVector2Array([Vector2(wide * 1.12, -2.6), Vector2(wide, 1.0), Vector2(wide, high - 0.7), Vector2(wide * 1.16, high - 0.2), Vector2(wide * 1.16, high), Vector2(0.0, high)]), 24)
	var teeth := maxi(roundi(wide * 4.0), 6)
	for i in teeth:
		var angle := TAU * i / teeth
		var out := Vector3(sin(angle), 0.0, cos(angle)) * (wide * 1.16 - 0.25)
		var before := _model.place
		_model.place = before * Transform3D(Basis(Vector3.UP, angle), foot + out + Vector3.UP * (high + 0.38))
		_model.box(Vector3.ZERO, Vector3(wide * 1.16 * TAU / teeth * 0.56, 0.8, 0.42), 0.03)
		_model.place = before
	_solid_pole(foot - Vector3.UP * 2.0, wide * 1.05, high + 3.0)
	_model.use(Surface.PLAIN, Color("171412"))
	_model.box(foot + Vector3(0.0, high * 0.5, wide - 0.03), Vector3(0.16, 0.95, 0.12), 0.0)


func _banner(top: Vector3, wide: float, long: float) -> void:
	_model.use(Surface.WOOD, DARK_WOOD).spar(top + Vector3(-wide * 0.5 - 0.15, 0.03, 0.05), top + Vector3(wide * 0.5 + 0.15, 0.03, 0.05), 0.045, 0.045)
	Buildings.cloth(_model, top + Vector3(-wide * 0.5, 0.0, 0.08), Vector3(wide, 0.0, 0.0), Vector3(0.0, -long, 0.0), BANNER, 0.1)
	_model.sway = 0.05
	# A flame, for Port Ember.
	var outline := [Vector2(0.0, -0.44), Vector2(0.2, -0.38), Vector2(0.31, -0.2), Vector2(0.28, 0.02), Vector2(0.17, 0.2), Vector2(0.15, 0.06), Vector2(0.06, 0.3), Vector2(0.03, 0.56),
			Vector2(-0.1, 0.36), Vector2(-0.18, 0.16), Vector2(-0.22, 0.27), Vector2(-0.31, 0.02), Vector2(-0.29, -0.2), Vector2(-0.18, -0.38)]
	for layer: Array in [[Color("e2a03c"), 1.0, 0.13, 0.0], [BANNER, 0.42, 0.15, -0.13]]:
		_model.use(Surface.CLOTH, layer[0])
		var middle := top + Vector3(0.0, -long * 0.47 + layer[3] * wide, layer[2])
		for i in outline.size():
			var a: Vector2 = outline[i] * layer[1] * wide
			var b: Vector2 = outline[(i + 1) % outline.size()] * layer[1] * wide
			_model.triangle(middle, middle + Vector3(a.x, a.y, 0.0), middle + Vector3(b.x, b.y, 0.0), Vector3.BACK)
	_model.glow = 0.0
	_model.sway = 0.0


# --- Houses ---------------------------------------------------------------------------

## A tall house with its narrow end to the street. Every floor sticks out over the one below.
func _town_house(size: Vector2, floors: int, plaster: Color, paint: Color) -> void:
	var y := 0.25
	var wide := size.x
	var front := size.y * 0.5
	var back := -size.y * 0.5
	_model.use(Surface.MASONRY, BLACKSTONE.lightened(0.08))
	_model.box(Vector3(0.0, 0.9, 0.0), Vector3(wide, 4.0, size.y), 0.05) # the ground floor is stone
	Buildings.door(_model, Vector3(-wide * 0.24, y, front), Vector3.BACK, paint, 1.05, 2.1)
	_front_door(-wide * 0.24, front)
	Buildings.window(_model, Vector3(wide * 0.22, 1.65, front), Vector3.BACK, paint, 1.25, 1.2, DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		Buildings.window(_model, Vector3(side * wide * 0.5, 1.7, -0.6), Vector3(side, 0.0, 0.0), Color(0, 0, 0, 0), 0.8, 0.9, DARK_WOOD)
	y = 2.9
	for level in floors - 1:
		var out := 0.32 * (level + 1)
		var tall := 2.55
		var middle := Vector3(0.0, y + tall * 0.5, (front + out + back) * 0.5)
		var box := Vector3(wide + out * 0.6, tall, front + out - back)
		_model.use(Surface.PLASTER, plaster).box(middle, box - Vector3(0.12, 0.0, 0.12), 0.0)
		_timbers(middle, box)
		_model.use(Surface.WOOD, DARK_WOOD) # the ends of the floor beams
		for i in 6:
			_model.box(Vector3(lerpf(-box.x, box.x, (i + 0.5) / 6.0) * 0.5, y - 0.1, front + out - 0.06), Vector3(0.18, 0.2, 0.5))
		for x: float in [-0.24, 0.24]:
			Buildings.window(_model, Vector3(x * wide, y + 1.35, front + out - 0.03), Vector3.BACK, paint if level == 0 else Color(0, 0, 0, 0), 0.9, 1.15, DARK_WOOD)
		for side: float in [-1.0, 1.0]:
			Buildings.window(_model, Vector3(side * (box.x * 0.5 - 0.03), y + 1.35, middle.z), Vector3(side, 0.0, 0.0), Color(0, 0, 0, 0), 0.75, 1.0, DARK_WOOD)
		if level == 0:
			Buildings.flower_box(_details, _leaves, Vector3(0.24 * wide, y + 0.6, front + out + 0.05), Vector3.BACK, Color("c8402f"))
			_leaves.place = _model.place
		y += tall
		if level == floors - 2:
			front += out
			wide = box.x
	# The gable faces the street, with a steep roof.
	var depth := front - back
	var before := _model.place
	var pitch := wide * 0.62
	_model.place = before * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, y, (front + back) * 0.5))
	_model.use(Surface.PLASTER, plaster)
	Buildings.gable_ends(_model, Vector3(0.0, -0.02, 0.0), depth - 0.12, pitch, wide - 0.1)
	_model.use(Surface.TILES, SLATE)
	Buildings.gable(_model, Vector3(0.0, -0.22, 0.0), Vector3(depth + 0.9, pitch + 0.2, wide + 0.95), 0.1, 0.02)
	_model.place = before * Transform3D(Basis.IDENTITY, Vector3(0.0, y, front + 0.02))
	_model.use(Surface.WOOD, DARK_WOOD)
	for side: float in [-1.0, 1.0]: # beams across the gable
		_beam(Vector3(side * wide * 0.5, 0.0, 0.0), Vector3(0.0, pitch, 0.0), 0.2)
		_beam(Vector3(side * wide * 0.22, 0.05, 0.0), Vector3(side * wide * 0.1, pitch * 0.55, 0.0), 0.15)
	_beam(Vector3(-wide * 0.5, 0.02, 0.0), Vector3(wide * 0.5, 0.02, 0.0), 0.2)
	_beam(Vector3(-wide * 0.24, pitch * 0.5, 0.0), Vector3(wide * 0.24, pitch * 0.5, 0.0), 0.16)
	Buildings.window(_model, Vector3(0.0, pitch * 0.25, 0.0), Vector3.BACK, Color(0, 0, 0, 0), 0.6, 0.75, DARK_WOOD)
	_model.place = before
	Buildings.chimney(_model, Vector3(wide * 0.28, y + 0.6, back + 1.6), pitch + 0.4, BLACKSTONE)
	_smoke(Vector3(wide * 0.28, y + pitch + 1.5, back + 1.6))
	_solid(Vector3(0.0, 3.5, (front + back) * 0.5 - 0.15), Vector3(size.x + 0.1, 9.0, size.y + 0.1))
	if _random.randf() < 0.6: # a sign over the street
		_model.use(Surface.IRON, Buildings.IRON).spar(Vector3(wide * 0.02, 2.75, front - 0.3), Vector3(wide * 0.02, 2.75, front + 1.0), 0.025, 0.025)
		_model.use(Surface.PLANKS, paint.lightened(0.05)).box(Vector3(wide * 0.02, 2.36, front + 0.62), Vector3(0.06, 0.55, 0.75), 0.01)
		_model.use(Surface.POLISHED, Buildings.BRASS)
		for face: float in [-0.04, 0.04]:
			_model.ball(Vector3(wide * 0.02 + face, 2.36, front + 0.62), Vector3(0.03, 0.3, 0.3), 10)
	if _random.randf() < 0.6:
		Buildings.barrel(_model, Vector3(wide * 0.42, 0.0, size.y * 0.5 + 0.5))


func _beam(from: Vector3, to: Vector3, thick: float) -> void:
	var before := _model.place
	_model.place = before * Transform3D(Basis(Vector3.BACK, Vector2(to.x - from.x, to.y - from.y).angle()), (from + to) * 0.5)
	_model.box(Vector3.ZERO, Vector3(from.distance_to(to), thick, 0.13), 0.012)
	_model.place = before


## The dark frame around a floor: posts, rails and a slanted brace in each corner.
func _timbers(middle: Vector3, size: Vector3) -> void:
	var half := size * 0.5
	_model.use(Surface.WOOD, DARK_WOOD)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_model.box(middle + Vector3(x * (half.x - 0.06), 0.0, z * (half.z - 0.06)), Vector3(0.2, size.y, 0.2), 0.012)
	for y: float in [-half.y + 0.09, half.y - 0.09]:
		for way: float in [-1.0, 1.0]:
			_model.box(middle + Vector3(0.0, y, way * (half.z - 0.05)), Vector3(size.x, 0.18, 0.14), 0.012)
			_model.box(middle + Vector3(way * (half.x - 0.05), y, 0.0), Vector3(0.14, 0.18, size.z), 0.012)
	for face in 3: # the front and both sides
		var turned := Basis(Vector3.UP, [0.0, PI * 0.5, -PI * 0.5][face])
		var wide := half.x if face == 0 else half.z
		var before := _model.place
		_model.place = before * Transform3D(turned, middle + turned * Vector3(0.0, 0.0, (half.z if face == 0 else half.x) - 0.05))
		_beam(Vector3(0.0, -half.y, 0.0), Vector3(0.0, half.y, 0.0), 0.17)
		for side: float in [-1.0, 1.0]:
			_beam(Vector3(side * wide * 0.96, -half.y + 0.15, 0.0), Vector3(side * wide * 0.62, half.y - 0.15, 0.0), 0.13)
		_model.place = before


# --- Shops and the watchtower ---------------------------------------------------------

func _add_shops() -> void:
	_stand(-11.0, 63.6, -11.0, 90.0)
	Buildings.stall(_model, BANNER, [Color("c23a34"), Color("d8a03c"), Color("8a5a86"), Color("cfc5a8")])
	_solid(Vector3(0.0, 0.5, 0.6), Vector3(3.8, 1.2, 0.95))
	trader_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45))
	for i in 4:
		Buildings.barrel(_model, Vector3(-2.7, 0.9 * float(i == 3), -0.9 + (i % 3) * 0.72 + 0.36 * float(i == 3)))
	_solid(Vector3(-2.7, 0.6, -0.2), Vector3(0.7, 1.4, 2.2))
	_supplies_beside(3.15)
	_shop(trader_spot)

	_stand(11.0, 63.6, 11.0, 90.0)
	Buildings.map_table(_model, Color("2f4a57"))
	_solid(Vector3(0.0, 0.5, 0.6), Vector3(3.8, 1.2, 0.95))
	map_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.45))
	_shop(map_spot)

	# The forge has a roof here, and it's always lit.
	_stand(-20.5, 64.0, -19.0, 90.0)
	Buildings.forge(_model, BLACKSTONE)
	_model.use(Surface.WOOD, DARK_WOOD)
	for x: float in [-2.9, 3.0]:
		for z: float in [-2.2, 1.7]:
			_model.box(Vector3(x, 1.5, z), Vector3(0.24, 3.8, 0.24))
			_solid_pole(Vector3(x, 0.0, z), 0.2, 3.0)
	_model.use(Surface.TILES, SLATE)
	Buildings.gable(_model, Vector3(0.0, 3.3, -0.25), Vector3(6.9, 1.3, 5.0))
	_solid(Vector3(-1.3, 1.2, -1.2), Vector3(1.8, 2.6, 1.5))
	_solid(Vector3(0.75, 0.45, -0.3), Vector3(0.6, 1.0, 0.5))
	_solid(Vector3(2.0, 0.7, -0.8), Vector3(1.3, 1.6, 2.0))
	smith_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.1, 0.0, -0.5))
	_fire(Vector3(-1.3, 1.0, -1.0), 0.6)
	_smoke(Vector3(-1.3, 4.9, -1.5))
	_shop(smith_spot)

	_stand(20.5, 64.6, 19.0, 90.0)
	Buildings.workshop(_model, Surface.TILES, SLATE, DARK_WOOD.lightened(0.15))
	_solid(Vector3(0.0, 1.4, -1.9), Vector3(5.6, 3.0, 0.4))
	_solid(Vector3(0.6, 0.45, -0.9), Vector3(5.2, 0.95, 0.9))
	shipwright_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.5))
	_shop(shipwright_spot)


## Where Granny Brine sits, in half a boat on the corner of the quay. She's got a burning ship of her own.
func _add_story_corner() -> void:
	var front := pier_start + 4.0
	_stand_at(Vector3(14.6, QUAY, front - 6.3), Vector3(4.0, QUAY, front - 7.6))
	Buildings.boat_seat(_model, Color("3f5f63"))
	_solid(Vector3(0.0, 1.0, -0.15), Vector3(1.6, 2.0, 0.95))
	storyteller = "granny"
	story_spot = _model.place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.16))
	_model.use(Surface.CLOTH, Color("a8683c")).box(Vector3(0.0, 0.41, 0.08), Vector3(0.62, 0.07, 0.5), 0.03) # a cushion
	_model.use(Surface.CLOTH, Color("5f3a33")).box(Vector3(0.0, 0.012, 1.05), Vector3(2.3, 0.02, 1.5), 0.0) # a rug
	_model.use(Surface.CLOTH, Color("c09a5a"))
	for x: float in [-0.95, -0.75, 0.75, 0.95]:
		_model.box(Vector3(x, 0.014, 1.05), Vector3(0.06, 0.022, 1.5), 0.0)
	var blanket: Array[PackedVector3Array] = [] # over her knees
	for spot: Vector3 in [Vector3(0.2, 0.585, 0.16), Vector3(0.24, 0.625, 0.3), Vector3(0.27, 0.64, 0.48), Vector3(0.285, 0.62, 0.64), Vector3(0.3, 0.53, 0.725), Vector3(0.31, 0.36, 0.76), Vector3(0.325, 0.2, 0.785), Vector3(0.34, 0.1, 0.8)]:
		var row := PackedVector3Array()
		for i in 17:
			var side := 1.0 - i / 8.0
			var hang := maxf(absf(side) - 0.62, 0.0) / 0.38
			row.append(Vector3(side * spot.x * (1.0 - 0.1 * hang), lerpf(spot.y, maxf(spot.y - 0.2, 0.08), hang * hang) - 0.035 * (1.0 - minf(absf(side * 2.2), 1.0)) , spot.z + 0.012 * sin(side * 11.0 + spot.y * 4.0) * (1.0 - spot.y)))
		blanket.append(row)
	_model.use(Surface.CLOTH, Color("4d6a63")).slab(blanket, 0.014)
	# A crate with a little ship on it, full of candles.
	Buildings.crate(_model, Vector3(1.28, 0.34, 0.55), 0.68, 0.25)
	_solid(Vector3(1.28, 0.34, 0.55), Vector3(0.75, 0.7, 0.75))
	_little_ship(Vector3(1.28, 0.7, 0.55))
	for spot: Vector3 in [Vector3(-1.05, 0.0, 0.75), Vector3(-1.25, 0.0, 0.45), Vector3(-0.95, 0.0, 0.35), Vector3(1.0, 0.68, 0.8), Vector3(1.56, 0.68, 0.36)]:
		HeartProps.candle(_model, spot, 0.1 + 0.17 * absf(sin(spot.x * 9.0)))
	for i in 5: # shells on a string
		var along := (i - 2) * 0.24
		_model.use(Surface.BONE, [Color("e8d8c4"), Color("d9a58c")][i % 2]).ball(Vector3(along, 1.72 - 0.1 * sin(i * PI / 4.0) + 0.06, 0.56), Vector3(0.07, 0.09, 0.05), 8, 0.1)
	_model.use(Surface.ROPE, Buildings.ROPE).tube(PackedVector3Array([Vector3(-0.64, 1.82, 0.52), Vector3(-0.3, 1.73, 0.56), Vector3(0.0, 1.7, 0.56), Vector3(0.3, 1.73, 0.56), Vector3(0.64, 1.82, 0.52)]), PackedFloat32Array([0.008, 0.008, 0.008, 0.008, 0.008]), 5)
	_lamp(_model.place * Vector3(0.35, 1.5, 1.0), 7.0, 1.3)
	_block(Vector3(0.3, 0.0, 0.3), 1.5)
	var listening := _model.place * Vector3(-0.3, 0.0, 2.7)
	_join_path(listening, 2.0)
	_stop(listening, _model.place * Vector3.ZERO)


## A model of a ship as long as your arm, with a flame where the mast should be.
func _little_ship(foot: Vector3) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in 9:
		var on := i / 8.0
		var wide := 0.085 * pow(sin(PI * clampf(on * 0.88 + 0.1, 0.0, 1.0)), 0.7)
		var row := PackedVector3Array()
		for j in 9:
			var turn := lerpf(-PI * 0.5, PI * 0.5, j / 8.0)
			row.append(foot + Vector3((on - 0.5) * 0.52, 0.14 + 0.07 * pow(absf(on * 2.0 - 1.0), 2.0) - cos(turn) * 0.12, sin(turn) * wide))
		rows.append(row)
	_model.use(Surface.WOOD, Color("2c211b")).slab(rows, 0.012)
	_model.use(Surface.WOOD, DARK_WOOD)
	_model.box(foot + Vector3(0.0, 0.01, 0.0), Vector3(0.3, 0.03, 0.14), 0.0)
	for x: float in [-0.11, 0.09]:
		_model.spar(foot + Vector3(x, 0.05, 0.0), foot + Vector3(x, 0.47, 0.0), 0.009, 0.006, 6)
		_model.spar(foot + Vector3(x, 0.36, -0.1), foot + Vector3(x, 0.36, 0.1), 0.006, 0.006, 5)
		_model.use(Surface.SAIL, Color("2b2826"))
		Buildings.cloth(_model, foot + Vector3(x + 0.008, 0.36, -0.09), Vector3(0.0, 0.0, 0.18), Vector3(0.0, -0.17, 0.0), Color("2b2826"), 0.02)
		_model.use(Surface.WOOD, DARK_WOOD)
	_fire(foot + Vector3(-0.01, 0.13, 0.0), 0.16)


func _shop(shop: Transform3D) -> void:
	var front := shop * Vector3(0.0, 0.0, 2.6)
	_join_path(front, 3.0)
	_stop(front, shop.origin)


func _add_tower() -> void:
	const HIGH := 15.0
	_stand(TOWER.x, TOWER.y, 0.0, 60.0)
	_model.use(Surface.MASONRY, BLACKSTONE)
	_model.box(Vector3(0.0, 0.4, 0.0), Vector3(8.4, 3.4, 8.4), 0.08)
	_model.box(Vector3(0.0, HIGH * 0.5, 0.0), Vector3(6.8, HIGH, 6.8), 0.08)
	for y: float in [6.2, 11.0]:
		_model.box(Vector3(0.0, y, 0.0), Vector3(7.1, 0.3, 7.1), 0.05)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: # corner stones
		for i in 13:
			var long := 1.15 if i % 2 else 0.75
			_model.box(Vector3(corner.x * (3.44 - long * 0.5), 2.5 + i * 0.98, corner.y * (3.44 - (1.9 - long) * 0.5)), Vector3(long, 0.86, 1.9 - long), 0.04)
	_model.box(Vector3(0.0, HIGH + 0.2, 0.0), Vector3(8.2, 0.6, 8.2), 0.05)
	for i in 4: # stones holding up the top
		var turned := Basis(Vector3.UP, i * PI * 0.5)
		var before := _model.place
		_model.place = before * Transform3D(turned, Vector3.ZERO)
		for x: float in [-2.6, -0.87, 0.87, 2.6]:
			_model.box(Vector3(x, HIGH - 0.4, 3.65), Vector3(0.5, 0.8, 0.6), 0.04)
		_battlements(Vector3(-4.05, HIGH + 0.5, 3.8), Vector3(4.05, HIGH + 0.5, 3.8))
		if i == 0:
			Buildings.door(_model, Vector3(0.0, 2.1, 3.42), Vector3.BACK, PAINTS[0], 1.5, 2.6)
		for y: float in [8.4, 12.6]:
			_model.use(Surface.PLAIN, Color("171412")).box(Vector3(0.0, y, 3.38), Vector3(0.5, 1.4, 0.12), 0.0)
			_model.use(Surface.MASONRY, BLACKSTONE.lightened(0.1))
			_model.box(Vector3(0.0, y - 0.8, 3.45), Vector3(0.9, 0.2, 0.3), 0.03)
			_model.box(Vector3(0.0, y + 0.8, 3.45), Vector3(0.9, 0.24, 0.25), 0.03)
		_model.place = before
	_model.use(Surface.MASONRY, BLACKSTONE.lightened(0.05))
	for i in 6: # steps up to the door
		_model.box(Vector3(0.0, 1.75 - i * 0.34, 4.5 + i * 0.42), Vector3(3.0, 0.7, 0.5), 0.04)
	_banner(Vector3(-2.0, 10.6, 3.6), 1.3, 3.6)
	_banner(Vector3(2.0, 10.6, 3.6), 1.3, 3.6)
	_solid(Vector3(0.0, 7.0, 0.0), Vector3(8.3, 17.0, 8.3))
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(3.0, 0.4, 3.2)
	island.add_solid(ramp, _model.place * Transform3D(Basis(Vector3.RIGHT, 0.68), Vector3(0.0, 0.85, 5.5)))
	# The fire on top.
	_model.use(Surface.IRON, Buildings.IRON).lathe(Vector3(0.0, HIGH + 0.5, 0.0), PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.25, 0.7), Vector2(1.0, 1.35), Vector2(1.05, 1.35), Vector2(1.05, 1.5), Vector2(0.95, 1.5), Vector2(0.4, 0.95), Vector2(0.0, 0.9)]), 20)
	_model.use(Surface.BARK, Buildings.TIMBER)
	for i in 6:
		_model.spar(Vector3(cos(i * 1.05) * 0.8, HIGH + 1.8, sin(i * 1.05) * 0.8), Vector3(cos(i * 1.05 + 2.6) * 0.4, HIGH + 2.5, sin(i * 1.05 + 2.6) * 0.4), 0.12, 0.1, 8)
	_fire(Vector3(0.0, HIGH + 1.9, 0.0), 2.6)
	_smoke(Vector3(0.0, HIGH + 5.0, 0.0))
	for side: float in [-1.0, 1.0]:
		_model.place = Transform3D(Basis.IDENTITY, island.on_ground(side * 4.6, 10.6))
		Buildings.brazier(_model)
		_solid_pole(Vector3.ZERO, 0.4, 1.0)
		_fire(Vector3(0.0, 0.92, 0.0), 0.7)
	_stop(island.on_ground(1.5, 11.5), Vector3(0.0, 20.0, 80.0))
	island.add_shade(TOWER.x, TOWER.y, 6.5)
