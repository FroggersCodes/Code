class_name Furnisher
## Fills a room with things that suit that part of the dungeon: lamps first, then whatever fits
## along the walls, then rock dripping from the ceiling. It only uses spots nobody else has taken.

const Look := Hollow.Look
const Kind := RoomPlan.Kind
const METRES_PER_PIECE := 6.5 # of wall
const METRES_PER_LAMP := 11.0


## Something that stands against a wall.
class Piece:
	var draw: Callable
	var half: float # metres of wall it takes up, each way from its middle
	var deep: float # how far it comes out
	var high: float # of the box you bump into
	var hangs := false # from the ceiling. Then it needs to know how high that is.

	func _init(draw_it: Callable, half_width: float, how_deep: float, how_high: float, from_ceiling := false) -> void:
		draw = draw_it
		half = half_width
		deep = how_deep
		high = how_high
		hangs = from_ceiling


static func pieces(look: Look) -> Array[Piece]:
	match look:
		Look.MINE:
			return [Piece.new(MineProps.stores, 1.9, 1.7, 1.2), Piece.new(MineProps.cart, 2.2, 1.6, 1.2), Piece.new(MineProps.ribs, 3.5, 1.7, 3.0),
					Piece.new(MineProps.rubble, 2.2, 1.9, 0.9), Piece.new(MineProps.tools, 1.4, 1.5, 1.0), Piece.new(MineProps.mast, 2.1, 1.7, 1.2), Piece.new(MineProps.gun, 1.6, 1.9, 0.9)]
		Look.FOUNDRY:
			return [Piece.new(FoundryProps.forge, 2.4, 1.6, 2.4), Piece.new(FoundryProps.anvil, 1.3, 1.5, 0.95), Piece.new(FoundryProps.guns, 1.3, 2.0, 1.2),
					Piece.new(FoundryProps.moulds, 1.7, 1.4, 1.0), Piece.new(FoundryProps.crucible, 1.1, 2.5, 2.4, true), Piece.new(FoundryProps.coal, 1.7, 1.9, 0.8), Piece.new(FoundryProps.hooks, 1.7, 0.6, 0.0)]
		Look.REEF:
			return [Piece.new(ReefProps.bommie, 1.7, 1.8, 1.3), Piece.new(ReefProps.tables, 1.7, 1.7, 0.9), Piece.new(ReefProps.clam, 1.4, 1.6, 0.8), Piece.new(ReefProps.timbers, 3.5, 1.7, 3.0),
					Piece.new(ReefProps.anchor, 1.5, 1.6, 1.4), Piece.new(ReefProps.gun, 1.6, 1.9, 0.9), Piece.new(ReefProps.sponges, 1.4, 1.6, 1.0), Piece.new(ReefProps.kelp, 1.4, 1.3, 0.0), Piece.new(ReefProps.bommie, 1.7, 1.8, 1.3)]
		Look.PALACE:
			return [Piece.new(PalaceProps.niche, 1.6, 1.3, 1.6), Piece.new(PalaceProps.fallen, 2.2, 1.5, 0.8), Piece.new(PalaceProps.amphorae, 1.4, 1.5, 1.1), Piece.new(PalaceProps.table, 1.6, 1.5, 0.95),
					Piece.new(PalaceProps.seahorse, 0.9, 1.5, 2.4), Piece.new(PalaceProps.hangings, 1.1, 0.6, 0.0), Piece.new(PalaceProps.monument, 1.0, 1.6, 2.6), Piece.new(ReefProps.bommie, 1.7, 1.8, 1.3)]
		Look.ABYSS:
			return [Piece.new(AbyssProps.whalebones, 2.7, 2.1, 1.5), Piece.new(AbyssProps.worms, 1.4, 1.4, 1.4), Piece.new(AbyssProps.smoker, 1.4, 1.5, 2.2), Piece.new(AbyssProps.eggs, 1.4, 1.5, 0.7),
					Piece.new(AbyssProps.bulbs, 1.1, 1.3, 0.0), Piece.new(AbyssProps.diving_bell, 1.3, 2.2, 2.0), Piece.new(AbyssProps.skulls, 1.6, 1.9, 0.7)]
		_:
			return [Piece.new(HeartProps.columns, 2.4, 2.3, 2.4), Piece.new(HeartProps.ribcage, 2.4, 2.0, 1.0), Piece.new(HeartProps.skulls, 1.6, 1.9, 0.7),
					Piece.new(HeartProps.cage, 0.7, 2.0, 0.0, true), Piece.new(HeartProps.obelisk, 0.9, 1.6, 3.0), Piece.new(HeartProps.crystals, 1.7, 1.3, 0.8), Piece.new(HeartProps.banner, 1.1, 0.6, 0.0)]


static func furnish(room: Room) -> void:
	if room.plan.kind == Kind.HALL and room.plan.variant == RoomShapes.Hall.PILLARS or room.plan.kind == Kind.ARENA and room.plan.variant == RoomShapes.Boss.TWINS and not room.plan.is_sea():
		_add_columns(room)
	var walls := _walk_round(room)
	_add_lamps(room, walls)
	if room.plan.kind not in [Kind.GAUNTLET, Kind.VAULT, Kind.NOOK, Kind.SHRINE]:
		_line_the_walls(room, walls)
	if not room.plan.is_built:
		_add_drips(room)


## Places all the way round the walls, about a metre apart: where they are, and which way is out.
static func _walk_round(room: Room) -> Array[Transform2D]:
	var plan := room.plan
	var list: Array[Transform2D] = []
	var angle := 0.0
	while angle < TAU:
		var at := Vector2(sin(angle), -cos(angle)) * plan.wall_towards(angle)
		var out := plan.out_from(at)
		for i in 3: # uneven walls aren't quite where the outline says
			var there := plan.to_place(at)
			at -= out * plan.column(there.x, there.z).x
		list.append(Transform2D(Vector2(-out.y, out.x), out, at))
		angle += 1.0 / maxf(at.length(), 4.0)
	return list


# --- Lamps ----------------------------------------------------------------------------

static func _add_lamps(room: Room, walls: Array[Transform2D]) -> void:
	var plan := room.plan
	var is_smooth := plan.is_built
	var count := clampi(roundi(walls.size() / METRES_PER_LAMP), 2, 6)
	if plan.kind == Kind.GAUNTLET:
		count = 5
	var gap := 0.4 if is_smooth else 1.3
	var start := room.random.randi() % walls.size()
	for i in count:
		for shift in 9: # the closest place along the wall where one fits
			@warning_ignore("integer_division")
			var step := (shift + 1) / 2 * (1 if shift % 2 else -1)
			var wall := walls[posmod(start + roundi(float(i) * walls.size() / count) + step, walls.size())]
			var spot := wall.origin - wall.y * gap
			if room.is_near_door(spot, 2.6) or not plan.is_dry(spot) or room.is_taken(spot, 0.5) or plan.room_at(spot) < gap * 0.7:
				continue
			_add_lamp(room, spot, wall, i)
			break


static func _add_lamp(room: Room, spot: Vector2, wall: Transform2D, number: int) -> void:
	var model := room.model
	var inwards := Vector3(-wall.y.x, 0.0, -wall.y.y)
	var turned := Basis(Vector3.UP.cross(inwards), Vector3.UP, inwards)
	if room.plan.is_sea():
		var tint := room.dungeon.flame
		if room.plan.is_built and (room.plan.kind == Kind.GAUNTLET or number % 2):
			model.place = Transform3D(turned, Vector3(wall.origin.x, room.plan.floor_at(spot) + 2.35, wall.origin.y) + inwards * 0.05)
			room.add_lamp(SeaLamps.on_wall(model, room.plan.look, tint), 11.5, 1.9, tint)
		else:
			model.place = Transform3D(turned, room.on_floor(spot))
			room.add_lamp(SeaLamps.standing(model, room.plan.look, tint), 11.5, 2.0, tint)
			room.add_post(room.on_floor(spot), 0.22, 1.5)
	elif room.plan.is_built and (room.plan.kind == Kind.GAUNTLET or number % 2):
		model.place = Transform3D(turned, Vector3(wall.origin.x, room.plan.floor_at(spot) + 2.35, wall.origin.y) + inwards * 0.05)
		Fittings.sconce(model)
		room.add_fire(model.place * Vector3(0.0, 0.2, 0.34), 0.65, 1.75)
	elif room.plan.look == Look.MINE and number % 2 == 0:
		model.place = Transform3D(turned, room.on_floor(spot))
		Fittings.lantern_post(model)
		room.add_lamp(model.place * Vector3(0.0, 2.1, 0.62), 12.0, 2.4)
		room.add_post(room.on_floor(spot), 0.12, 2.6)
	elif room.plan.look == Look.FOUNDRY or number % 3 == 1:
		spot -= wall.y * 0.4
		model.place = Transform3D(turned, room.on_floor(spot))
		Buildings.brazier(model)
		room.add_fire(room.on_floor(spot, 0.95), 0.95, 1.3)
		room.add_post(room.on_floor(spot), 0.4, 1.0)
	else:
		model.place = Transform3D(turned, room.on_floor(spot))
		Fittings.torch_post(model)
		room.add_fire(room.on_floor(spot, 2.14), 0.75, 1.55)
		room.add_post(room.on_floor(spot), 0.12, 2.2)
	model.place = Transform3D.IDENTITY
	room.take(spot, 0.45)


# --- Along the walls ------------------------------------------------------------------

static func _line_the_walls(room: Room, walls: Array[Transform2D]) -> void:
	var random := room.random
	var kit := pieces(room.plan.look)
	var deck: Array[Piece] = []
	var wanted := roundi(walls.size() / METRES_PER_PIECE)
	if room.plan.kind in [Kind.MOUTH, Kind.SHRINE]:
		wanted = mini(wanted, 3)
	for attempt in wanted * 7:
		if wanted <= 0:
			return
		if deck.is_empty():
			deck = kit.duplicate()
			for i in range(deck.size() - 1, 0, -1):
				var other := random.randi_range(0, i)
				var swap := deck[i]
				deck[i] = deck[other]
				deck[other] = swap
		var wall := walls[random.randi() % walls.size()]
		for piece in deck:
			if _fits(room, piece, wall):
				_place(room, piece, wall)
				deck.erase(piece)
				wanted -= 1
				break


static func _fits(room: Room, piece: Piece, wall: Transform2D) -> bool:
	var plan := room.plan
	var middle := wall.origin - wall.y * piece.deep * 0.5
	if room.is_near_door(wall.origin, piece.half + 2.7):
		return false
	var height := plan.floor_at(middle)
	for side: float in [-1.0, 0.0, 1.0]:
		var back := wall.origin + wall.x * side * piece.half
		if absf(plan.room_at(back)) > 1.2: # the wall bends away, or sticks out
			return false
		for deep: float in [0.4, piece.deep, piece.deep + 1.0]:
			var spot := back - wall.y * deep
			if absf(plan.floor_at(spot) - height) > 0.12 or plan.room_at(spot) < 0.0:
				return false
		if not plan.is_dry(back - wall.y * (piece.deep + 1.2)):
			return false
	var wide := minf(piece.half, piece.deep * 0.5) + 0.25
	for side: float in [-1.0, 0.0, 1.0]:
		if room.is_taken(middle + wall.x * side * maxf(piece.half - wide, 0.0), wide):
			return false
	return true


static func _place(room: Room, piece: Piece, wall: Transform2D) -> void:
	var inwards := Vector3(-wall.y.x, 0.0, -wall.y.y)
	var turned := Basis(Vector3.UP.cross(inwards), Vector3.UP, inwards)
	var middle := wall.origin - wall.y * piece.deep * 0.5
	var foot := Vector3(wall.origin.x, room.plan.ground_at(middle), wall.origin.y)
	room.model.place = Transform3D(turned, foot)
	if piece.hangs:
		piece.draw.call(room.model, room.plan.ceiling_at(wall.origin - wall.y * piece.deep * 0.6) - foot.y + 1.0)
	else:
		piece.draw.call(room.model)
	room.model.place = Transform3D.IDENTITY
	var is_solid := piece.high > 0.0
	if is_solid:
		var size := Vector3(piece.half * 1.85, piece.high, piece.deep * 0.9)
		room.add_box(Transform3D(turned, foot + turned * Vector3(0.0, size.y * 0.5, size.z * 0.5)), size)
	var wide := minf(piece.half, piece.deep * 0.5)
	var steps := ceili(piece.half / wide)
	for i in steps * 2 - 1:
		room.take(middle + wall.x * (piece.half - wide) * ((i + 1.0) / steps - 1.0), wide, is_solid)


# --- In the middle --------------------------------------------------------------------

## Two rows of columns to dodge behind, and a lamp hanging between them.
static func _add_columns(room: Room) -> void:
	var half := room.plan.outline[0].half + Vector2.ONE * room.plan.outline[0].round
	var count := roundi((half.y * 2.0 - 7.0) / 5.4)
	for side: float in [-1.0, 1.0]:
		for i in count:
			var spot := Vector2(side * half.x * 0.48, lerpf(-half.y + 5.0, half.y - 5.0, float(i) / (count - 1)))
			if room.is_near_door(spot, 3.2):
				continue
			var top := room.plan.ceiling_at(spot) + 0.5
			room.model.place = Transform3D(Basis(Vector3.UP, room.random.randf() * TAU), room.on_floor(spot))
			match room.plan.look:
				Look.MINE: _masts(room.model, top)
				Look.FOUNDRY: _column(room.model, top)
				Look.HEART: _basalt(room.model, top)
				Look.REEF: ReefProps.pillar(room.model, top)
				Look.PALACE: PalaceProps.pillar(room.model, top)
				Look.ABYSS: AbyssProps.spine(room.model, top)
			room.model.place = Transform3D.IDENTITY
			room.add_post(room.on_floor(spot), 0.62, top)
			room.take(spot, 0.75)
	for i in roundi(half.y / 12.0) * 2 - 1:
		var z := (i - roundi(half.y / 12.0) + 1) * 9.5
		room.model.place = Transform3D(Basis.IDENTITY, Vector3(0.0, 4.0, z))
		if room.plan.is_sea():
			if room.plan.look == Look.ABYSS:
				AbyssProps.hanging(room.model, SeaLamps.strong(room.dungeon.flame), room.plan.ceiling_at(Vector2(0.0, z)) - 3.6)
			else:
				PalaceProps.chandelier(room.model, SeaLamps.strong(room.dungeon.flame), room.plan.ceiling_at(Vector2(0.0, z)) - 3.6)
			room.add_lamp(Vector3(0.0, 3.3, z), 14.0, 2.6, room.dungeon.flame)
		else:
			Fittings.chandelier(room.model, room.plan.ceiling_at(Vector2(0.0, z)) - 3.6)
			room.add_lamp(Vector3(0.0, 3.3, z), 14.0, 2.6)
	room.model.place = Transform3D.IDENTITY


static func _column(model: MeshMaker, top: float) -> void:
	const STONE := Color("6a615a")
	model.use(Surface.MASONRY, STONE.darkened(0.1)).box(Vector3(0.0, 0.18, 0.0), Vector3(1.5, 0.4, 1.5), 0.04)
	model.lathe(Vector3.UP * 0.36, PackedVector2Array([Vector2(0.7, 0.0), Vector2(0.7, 0.14), Vector2(0.58, 0.24)]), 18)
	model.use(Surface.MASONRY, STONE).lathe(Vector3.UP * 0.58, PackedVector2Array([Vector2(0.58, 0.0), Vector2(0.56, (top - 1.4) * 0.5), Vector2(0.53, top - 1.4)]), 18)
	model.use(Surface.MASONRY, STONE.darkened(0.1)).lathe(Vector3.UP * (top - 0.84), PackedVector2Array([Vector2(0.53, 0.0), Vector2(0.62, 0.1), Vector2(0.86, 0.5), Vector2(0.86, 0.9)]), 18)
	model.use(Surface.IRON, Fittings.IRON)
	for y: float in [1.1, top * 0.62]:
		model.lathe(Vector3.UP * y, PackedVector2Array([Vector2(0.55, 0.0), Vector2(0.61, 0.0), Vector2(0.61, 0.16), Vector2(0.55, 0.16)]), 18)


## Masts from old ships, tied together.
static func _masts(model: MeshMaker, top: float) -> void:
	for i in 4:
		var out := Vector3(cos(TAU * i / 4.0), 0.0, sin(TAU * i / 4.0)) * 0.3
		model.use(Surface.WOOD, MineProps.OLD_WOOD.darkened(model.random.randf() * 0.2))
		model.spar(out * 1.15 + Vector3.DOWN * 0.3, out + Vector3.UP * top, 0.27, 0.23, 10)
	model.use(Surface.ROPE, Buildings.ROPE.darkened(0.35))
	for y: float in [1.3, 2.6, 4.2]:
		for i in 4:
			model.lathe(Vector3.UP * (y + i * 0.07), PackedVector2Array([Vector2(0.52, 0.0), Vector2(0.575, 0.035), Vector2(0.52, 0.07)]), 14)
	for i in 4: # arms that hold the roof up
		var out := Vector3(cos(TAU * i / 4.0 + 0.78), 0.0, sin(TAU * i / 4.0 + 0.78))
		model.use(Surface.WOOD, MineProps.OLD_WOOD).spar(out * 0.4 + Vector3.UP * (top - 2.4), out * 1.9 + Vector3.UP * (top - 0.3), 0.12, 0.1, 7)


static func _basalt(model: MeshMaker, top: float) -> void:
	for i in 7:
		var out := Vector3.ZERO if i == 0 else Vector3(cos(TAU * i / 6.0), 0.0, sin(TAU * i / 6.0)) * 0.46
		var high := top if i == 0 else top * model.random.randf_range(0.45, 1.0)
		model.use(Surface.ROCK, HeartProps.BLACK.lightened(model.random.randf() * 0.09))
		model.spar(out + Vector3.DOWN * 0.3, out + Vector3.UP * high, 0.29, 0.28, 6)
		if high < top * 0.8 and i % 2: # and some more hanging down over it
			model.spar(out + Vector3.UP * (high + model.random.randf_range(0.7, 1.6)), out + Vector3.UP * top, 0.27, 0.29, 6)


# --- Dripping rock --------------------------------------------------------------------

static func _add_drips(room: Room) -> void:
	var plan := room.plan
	var random := room.random
	var rock := Cave.ROCKS[plan.look]
	var reach := plan.reach()
	for i in int(reach * 2.2):
		var spot := Vector2(random.randf_range(-reach, reach), random.randf_range(-reach, reach))
		var inside := plan.room_at(spot)
		if inside < 0.6:
			continue
		var top := plan.ceiling_at(spot)
		var room_below := top - plan.floor_at(spot) - (3.6 if not room.is_near_door(spot, 4.0) else 5.0)
		if room_below > 0.5:
			_drip(room.model, Vector3(spot.x, top + 1.1, spot.y), -minf(random.randf_range(0.6, 2.6), room_below) - 1.1, random.randf_range(0.2, 0.5), rock)
		if inside < 3.0 and room.is_free(spot, 0.6) and not room.is_near_door(spot, 4.0) and random.randf() < 0.6:
			var high := random.randf_range(0.4, 1.7)
			_drip(room.model, room.on_floor(spot, -0.25), high + 0.25, 0.16 + high * 0.17, rock)
			room.take(spot, 0.45, high > 0.8)
			if high > 0.8:
				room.add_post(room.on_floor(spot), 0.25, high * 0.8)


## One stalagmite, or a stalactite if `long` is negative.
static func _drip(model: MeshMaker, foot: Vector3, long: float, wide: float, rock: Color) -> void:
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	var lean := Vector3(model.random.randf_range(-0.06, 0.06), 0.0, model.random.randf_range(-0.06, 0.06)) * absf(long)
	for i in 7:
		var share := i / 6.0
		path.append(foot + Vector3.UP * long * share + lean * share * share)
		radii.append(maxf(wide * pow(1.0 - share, 0.8) * model.random.randf_range(0.86, 1.14), 0.012))
	model.use(Surface.ROCK, rock.lightened(model.random.randf() * 0.07)).tube(path, radii, 8)
