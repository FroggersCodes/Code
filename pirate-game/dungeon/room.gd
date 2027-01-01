class_name Room
extends Footing
## One room of the dungeon. A RoomPlan says what shape it is. draft() does the slow parts, so it
## runs on another thread, and then build() makes it real. What happens inside is up to the scripts
## in dungeon/rooms, which all start from this one.
##
## Spots are measured from the middle of the room: x and z, in its own directions. The way on is
## towards -Z.

signal made_noise(title: String, where: Vector3, pitch: float)

const CELL := 0.8 # metres, for finding a way round things
const STEEP := 0.55 # how much higher the next cell can be
const LAVA_LIGHT := Color("ff7630")
const BRINE_LIGHT := Color("58e6d2")
const RELIGHT := 2.7 # metres from your torch
## How many urns stand about in each kind of room, and how many powder kegs.
const URNS := {RoomPlan.Kind.MOUTH: 3, RoomPlan.Kind.HALL: 7, RoomPlan.Kind.RIDDLE: 4, RoomPlan.Kind.SHRINE: 2, RoomPlan.Kind.NOOK: 2, RoomPlan.Kind.LAIR: 4,
		RoomPlan.Kind.CROSSING: 4, RoomPlan.Kind.ARENA: 4, RoomPlan.Kind.HOARD: 5}
const KEGS := {RoomPlan.Kind.HALL: 2, RoomPlan.Kind.LAIR: 1, RoomPlan.Kind.ARENA: 2}
const PEARL := preload("res://loot/goods/pearl.tres")
const WEAK_WALL := 40.0 # how much hitting it takes
## Here the lamps never go out.
const ALWAYS_LIT: Array[RoomPlan.Kind] = [RoomPlan.Kind.SHRINE, RoomPlan.Kind.ARENA, RoomPlan.Kind.HOARD]

var plan: RoomPlan
var dungeon: Dungeon
var random := RandomNumberGenerator.new()
## Draws everything that never moves, apart from the walls.
var model: MeshMaker
var fires: Array[Fire] = []
var gates: Dictionary[RoomPlan.Door, Gate] = {}
## Chests and heaps of gold, in the order they were added.
var chests: Array[Strongbox] = []
var piles: Array[Node3D] = []
## Things that it takes a few blows to smash.
var sturdy: Array[Breakable] = []
## Every skeleton that could come up in here, so they can be drawn in good time.
var cast: Array[Foe] = []
var is_built := false
## True once you've been in.
var is_known := false
## True once you or one of your friends has. That puts it on the map.
var is_charted := false

var _hoist: Hoist
var _walls: Cave.Walls
var _still: SurfaceTool
var _solids: Array[Dictionary] = [] # things to bump into: a shape and where it goes
var _flames: Array[Dictionary] = [] # where fires go
var _lamps: Array[Dictionary] = []
var _taken := PackedVector3Array() # circles that something's standing in: x, z and radius
var _blocked := PackedVector3Array() # the ones you can't walk through
var _paths: AStarGrid2D
var _corner := Vector2.ZERO # of the grid
var _bridges: Array[Rect2] = [] # planks that skeletons can walk over
var _bridge_heights := PackedFloat32Array()
var _urn_spots: Array[Transform3D] = []
var _keg_spots: Array[Vector3] = []
var _urns: Array[Urn] = []
var _kegs: Array[Keg] = []
var _weak_walls: Dictionary[int, Breakable] = {} # by the number of the door they block
var _lights: Array[Lamp] = []
var _cold: Array[Node3D] = [] # fires and lamps that are out
var _growth: Growth
var _lava_rows: Array[PackedVector3Array] = []
var _lava_crust: Array[PackedFloat32Array] = []


func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	plan = with_plan
	dungeon = in_dungeon
	random.seed = plan.luck
	transform = plan.place()


# --- Drawing it, on another thread ----------------------------------------------------

func draft() -> void:
	_walls = Cave.dig(plan)
	model = MeshMaker.new(plan.luck)
	_design()
	Furnisher.furnish(self)
	_scatter()
	if plan.is_sea():
		_growth = Growth.grow(plan, _walls, plan.luck, plan.doors, self)
	_still = model.prepare()
	if plan.has_lava():
		_pour()
	_survey()


## Where scripts for each kind of room decide what goes where. It comes before the furniture, so
## they get the best places.
func _design() -> void:
	pass


## True if there's level, dry, empty floor this many metres round a spot.
func is_free(spot: Vector2, around: float) -> bool:
	if plan.room_at(spot) < around or not plan.is_dry(spot):
		return false
	var height := plan.floor_at(spot)
	for i in 6:
		var edge := spot + Vector2.from_angle(i * TAU / 6.0) * around
		if absf(plan.floor_at(edge) - height) > 0.12:
			return false
	return not is_taken(spot, around)


func is_taken(spot: Vector2, around: float) -> bool:
	for circle in _taken:
		if spot.distance_to(Vector2(circle.x, circle.y)) < circle.z + around:
			return true
	return false


func is_near_door(spot: Vector2, away: float) -> bool:
	return plan.doors.any(func(door: RoomPlan.Door) -> bool: return door.at.distance_to(spot) < away)


## Keeps other things out of a circle. `is_solid` makes skeletons walk round it as well.
func take(spot: Vector2, around: float, is_solid := true) -> void:
	_taken.append(Vector3(spot.x, spot.y, around))
	if is_solid:
		_blocked.append(Vector3(spot.x, spot.y, around))


## A point on the floor.
func on_floor(spot: Vector2, height := 0.0) -> Vector3:
	return Vector3(spot.x, plan.ground_at(spot) + height, spot.y)


func add_box(middle: Transform3D, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_solids.append({"shape": box, "at": middle})


func add_post(foot: Vector3, radius: float, high: float) -> void:
	var post := CylinderShape3D.new()
	post.radius = radius
	post.height = high
	_solids.append({"shape": post, "at": Transform3D(Basis.IDENTITY, foot + Vector3.UP * high * 0.5)})


func add_fire(where: Vector3, size := 0.9, strength := 1.3) -> void:
	_flames.append({"at": where, "size": size, "strength": strength})


func add_lamp(where: Vector3, reach := 11.0, brightness := 2.2, color := Color("ffb964")) -> void:
	_lamps.append({"at": where, "reach": reach, "brightness": brightness, "color": color})


## What a lake shines with.
func lake_light() -> Color:
	return BRINE_LIGHT if plan.is_sea() else LAVA_LIGHT


## Lays planks over the lava between two banks. `area` is where they go, looking down.
func add_bridge(area: Rect2, height := 0.0) -> void:
	_bridges.append(area)
	_bridge_heights.append(height)
	take(area.get_center(), minf(area.size.x, area.size.y) * 0.5, false)
	var is_across := area.size.x > area.size.y
	var long := maxf(area.size.x, area.size.y)
	var wide := minf(area.size.x, area.size.y)
	var middle := area.get_center()
	var turned := Basis(Vector3.UP, PI * 0.5) if is_across else Basis.IDENTITY
	model.place = Transform3D(turned, Vector3(middle.x, height, middle.y))
	var wood := DrownedProps.DRIFTWOOD.darkened(0.25) if plan.is_sea() else Fittings.BLACK_WOOD
	for side: float in [-1.0, 1.0]:
		model.use(Surface.WOOD, wood).box(Vector3(side * (wide * 0.5 - 0.2), -0.17, 0.0), Vector3(0.24, 0.22, long), 0.02)
	var count := roundi(long / 0.34)
	for i in count:
		model.use(Surface.WOOD, wood.lightened(0.06 + model.random.randf() * 0.12))
		model.box(Vector3(model.random.randf_range(-0.05, 0.05), -0.035, (i + 0.5) / count * long - long * 0.5), Vector3(wide + model.random.randf_range(-0.12, 0.12), 0.07, 0.31), 0.012)
	model.place = Transform3D.IDENTITY
	add_box(Transform3D(Basis.IDENTITY, Vector3(middle.x, height - 0.15, middle.y)), Vector3(area.size.x, 0.3, area.size.y))


## The height you'd stand at, bridges included.
func surface(spot: Vector2) -> float:
	for i in _bridges.size():
		if _bridges[i].has_point(spot):
			return _bridge_heights[i]
	return plan.ground_at(spot)


## Pots along the walls, and kegs of powder out in the open.
func _scatter() -> void:
	if plan.is_sea():
		Kit.draft(&"sea_urn", DrownedProps.urn)
		Kit.draft(&"sea_jar", DrownedProps.jar)
		Kit.draft(&"puffer", DrownedProps.puffer)
		Kit.draft(&"sea_bars", DrownedProps.bars)
	else:
		Kit.draft(&"urn", Props.urn)
		Kit.draft(&"jar", Props.jar)
		Kit.draft(&"powder_barrel", Props.powder_barrel)
	var urns: int = URNS.get(plan.kind, 0)
	for attempt in 160:
		if _urn_spots.size() >= urns:
			break
		var spot := _any_spot()
		var inside := plan.room_at(spot)
		if inside < 0.7 or inside > 2.4 or not is_free(spot, 0.4) or is_near_door(spot, 2.8):
			continue
		for i in random.randi_range(1, 3): # they come in twos and threes
			var near := spot + Vector2.from_angle(random.randf() * TAU) * (0.62 if i > 0 else 0.0)
			if i == 0 or is_free(near, 0.28):
				_urn_spots.append(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(0.85, 1.2)), on_floor(near, -0.02)))
				take(near, 0.26)
	var kegs: int = KEGS.get(plan.kind, 0)
	if kegs > 0 or plan.kind == RoomPlan.Kind.RIDDLE and plan.variant == RoomShapes.Riddle.CANNON:
		kegs += dungeon.omen.barrels
	for attempt in 120:
		if _keg_spots.size() >= kegs:
			break
		var spot := _any_spot()
		if plan.room_at(spot) > 1.4 and is_free(spot, 0.6) and not is_near_door(spot, 4.0):
			_keg_spots.append(on_floor(spot))
			take(spot, 0.45)


func _any_spot() -> Vector2:
	var out := plan.reach()
	return Vector2(random.randf_range(-out, out), random.randf_range(-out, out))


## Works out the lava, with a crust along its banks.
func _pour() -> void:
	const STEP := 1.4
	var half := plan.reach() + 1.0
	var count := ceili(half * 2.0 / STEP)
	for i in count + 1:
		var row := PackedVector3Array()
		var crust := PackedFloat32Array()
		for j in count + 1:
			var spot := Vector2(lerpf(-half, half, float(j) / count), lerpf(-half, half, float(i) / count))
			row.append(Vector3(spot.x, 0.0, spot.y))
			crust.append(smoothstep(-1.4, 0.4, plan.floor_at(spot) - plan.lava) + smoothstep(1.6, 0.0, plan.room_at(spot)) * 0.8)
		_lava_rows.append(row)
		_lava_crust.append(crust)
	for x in range(-2, 3):
		for z in range(-2, 3):
			var spot := Vector2(x, z) * 8.0
			if plan.room_at(spot) > 1.0 and plan.floor_at(spot) < plan.lava - 0.5 and _lamps.size() < 7:
				add_lamp(Vector3(spot.x, plan.lava + 1.5, spot.y), 13.0, 2.3, lake_light())


## Works out where skeletons can walk.
func _survey() -> void:
	var half := plan.reach()
	var count := ceili(half * 2.0 / CELL) + 1
	_corner = Vector2.ONE * -half
	_paths = AStarGrid2D.new()
	_paths.region = Rect2i(0, 0, count, count)
	_paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_paths.update()
	var heights := PackedFloat32Array()
	heights.resize(count * count)
	for y in count:
		for x in count:
			var spot := _corner + Vector2(x, y) * CELL
			heights[y * count + x] = _walkable(spot) if plan.room_at(spot) > 0.55 else NAN
	for y in count:
		for x in count:
			var height := heights[y * count + x]
			var spot := _corner + Vector2(x, y) * CELL
			var is_shut := is_nan(height) or plan.has_lava() and height < plan.lava + 0.25
			if not is_shut:
				for next: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var at := Vector2i(x, y) + next
					if at.x >= 0 and at.y >= 0 and at.x < count and at.y < count:
						var other := heights[at.y * count + at.x]
						is_shut = is_shut or not is_nan(other) and absf(other - height) > STEEP
			if not is_shut:
				for circle in _blocked:
					is_shut = is_shut or spot.distance_to(Vector2(circle.x, circle.y)) < circle.z + 0.35
			if is_shut:
				_paths.set_point_solid(Vector2i(x, y))
	_close_pockets()


## Bits of floor behind the furniture that you can't walk to from any door. Nobody should come up there.
func _close_pockets() -> void:
	var reached: Dictionary[Vector2i, bool] = {}
	var next: Array[Vector2i] = []
	for door in plan.doors:
		var cell := _open_cell(_cell(door.at - door.way * 2.0))
		if not _paths.is_point_solid(cell):
			reached[cell] = true
			next.append(cell)
	while next:
		var cell: Vector2i = next.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other := cell + step
			if _paths.is_in_boundsv(other) and not reached.has(other) and not _paths.is_point_solid(other):
				reached[other] = true
				next.append(other)
	for x in _paths.region.size.x:
		for y in _paths.region.size.y:
			if not reached.has(Vector2i(x, y)):
				_paths.set_point_solid(Vector2i(x, y))


func _walkable(spot: Vector2) -> float:
	for i in _bridges.size():
		if _bridges[i].grow(0.3).has_point(spot):
			return _bridge_heights[i]
	return plan.floor_at(spot)


# --- Making it real -------------------------------------------------------------------

func build() -> void:
	is_built = true
	var from_entrance := transform.affine_inverse() # the walls are measured from there
	var paint := Cave.paint(plan.look, plan.turn)
	for mesh in _walls.meshes():
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = paint
		part.transform = from_entrance
		add_child(part)
	var body := StaticBody3D.new()
	body.name = "Solid"
	_solids.append({"shape": _walls.shape(), "at": from_entrance})
	for solid in _solids:
		var shape := CollisionShape3D.new()
		shape.shape = solid.shape
		shape.transform = solid.at
		body.add_child(shape)
	add_child(body)
	var furniture := MeshInstance3D.new()
	furniture.name = "Furniture"
	furniture.mesh = _still.commit()
	add_child(furniture)
	var bright := 1.3 if plan.look in [Hollow.Look.HEART, Hollow.Look.ABYSS] else 1.0 # it's all black rock down there
	for flame in _flames:
		var fire := Fire.new()
		fire.size = flame.size
		fire.strength = flame.strength * bright
		fire.color = dungeon.flame
		fire.position = flame.at
		fires.append(fire)
		add_child(fire)
	for lamp in _lamps:
		var light := Lamp.make(lamp.at, lamp.reach, lamp.brightness * bright)
		light.light_color = lamp.color if not plan.is_sea() else (lamp.color as Color).lerp(Color.WHITE, 0.0 if lamp.color == lake_light() else 0.5) # seen through water everything's tinted already
		_lights.append(light)
		add_child(light)
	if plan.has_lava():
		var lava := Lava.sheet(_lava_rows, _lava_crust, plan.is_sea())
		lava.name = "Lava"
		lava.position.y = plan.lava
		add_child(lava)
		if not plan.is_sea():
			var embers := Lava.embers(Vector2.ONE * plan.reach() * 0.45, 26, 0.6)
			embers.position.y = plan.lava
			add_child(embers)
	for door in plan.doors:
		if _has_gate(door):
			var gate := Gate.new(plan.is_sea())
			gate.transform = Room.facing_in(door.at, door.way, door.height)
			gate.translate_object_local(Vector3(0.0, 0.0, -0.32))
			gate.made_noise.connect(made_noise.emit)
			gates[door] = gate
			add_child(gate)
	if _growth:
		_growth.build(self, from_entrance)
		SeaLife.settle(self)
	_growth = null
	_walls = null
	_still = null
	model = null
	_solids.clear()
	_lava_rows.clear()
	_lava_crust.clear()
	_add_things()
	_fill()


## Urns, kegs, and walls over the secret ways out.
func _add_things() -> void:
	for i in _urn_spots.size():
		var urn := Urn.make(_urn_spots[i], i % 3 == 2, plan.is_sea())
		urn.broken.connect(func() -> void: made_noise.emit("shatter", urn.global_position, randf_range(0.9, 1.15)))
		urn.broken.connect(tell.bind(&"urn", i))
		_urns.append(urn)
		add_child(urn)
	for i in _keg_spots.size():
		add_keg(_keg_spots[i])
	for i in plan.doors.size():
		var door := plan.doors[i]
		if door.tunnel and door.tunnel.is_secret and door.tunnel.from == plan:
			var wall := Breakable.new()
			wall.transform = Room.facing_in(door.at, door.way, door.height)
			wall.health = WEAK_WALL
			wall.middle = Vector3(0.0, 1.5, 0.0)
			wall.radius = 1.7
			wall.add_child(Kit.part(&"sea_wall", DrownedProps.weak_wall) if plan.is_sea() else Kit.part(&"weak_wall", Props.weak_wall))
			wall.add_box(Vector3(3.9, 3.8, 0.8))
			wall.struck.connect(func(where: Vector3) -> void:
				made_noise.emit("crumble", where, 1.2)
				Burst.shards(self, to_local(where), Color("6a625a"), 7, 0.8))
			wall.broken.connect(tell.bind(&"secret", i))
			_weak_walls[i] = wall
			add_sturdy(wall)
	if dungeon.omen.is_dark and plan.kind not in ALWAYS_LIT:
		for fire in fires:
			_put_out(fire)
		for light in _lights:
			if light.light_color != lake_light():
				_put_out(light)


func add_keg(where: Vector3) -> Keg:
	var keg := Keg.make(where, plan.is_sea())
	keg.broken.connect(tell.bind(&"keg", _kegs.size()))
	keg.blew.connect(func(done: Keg) -> void: dungeon.fight.explode(done.global_position, Keg.RADIUS, 26.0, 75.0))
	_kegs.append(keg)
	add_child(keg)
	return keg


## Adds something that everybody can help you to smash.
func add_sturdy(thing: Breakable) -> void:
	thing.chipped.connect(func(amount: float, where: Vector3) -> void: dungeon.chipped.emit(plan.index, sturdy.find(thing), amount, where))
	sturdy.append(thing)
	add_child(thing)


func _put_out(light: Node3D) -> void:
	light.set_process(false)
	light.hide()
	_cold.append(light)


## Where a doorway stands, with +Z pointing into the room.
static func facing_in(at: Vector2, way: Vector2, height := 0.0) -> Transform3D:
	var inwards := Vector3(-way.x, 0.0, -way.y)
	return Transform3D(Basis(Vector3.UP.cross(inwards), Vector3.UP, inwards), Vector3(at.x, height, at.y))


## Where scripts for each kind of room add things that move.
func _fill() -> void:
	pass


func _has_gate(_door: RoomPlan.Door) -> bool:
	return false


## True for the door that goes further in.
func is_way_on(door: RoomPlan.Door) -> bool:
	return door.tunnel != null and door.tunnel.from == plan and not door.tunnel.to.is_side


func shut_gates(is_quiet := false) -> void:
	for gate: Gate in gates.values():
		gate.shut(is_quiet)


func lift_gates() -> void:
	for gate: Gate in gates.values():
		gate.lift(dungeon.is_catching_up)


# --- Things to find, and who's guarding them ------------------------------------------

## The open spot closest to somewhere, with this much room round it.
func clearest_spot(near: Vector2, around: float) -> Vector2:
	for ring in 24:
		for i in 16:
			var spot := near + Vector2.from_angle(TAU * i / 16.0 + ring) * ring * 0.6
			if is_free(spot, around) and not is_near_door(spot, 4.5) and plan.room_at(spot) > around + 0.6:
				return spot
	return near


## Standing at a spot in here and turned towards you. With friends about, it's towards the way in.
func facing_you(spot: Vector2) -> Transform3D:
	var is_alone := dungeon.company().is_empty() and not dungeon.is_catching_up
	var to := (spot_of(dungeon.player.global_position) if is_alone else plan.doors[0].at) - spot
	return Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), on_floor(spot))


func add_chest(rank: int, where: Transform3D) -> Strongbox:
	var box := Strongbox.make(rank, where)
	box.opened.connect(tell.bind(&"opened", chests.size()))
	chests.append(box)
	add_child(box)
	return box


## A chest that comes up out of the floor.
func raise_chest(rank: int, spot: Vector2) -> void:
	var box := add_chest(rank, facing_you(spot))
	if not dungeon.is_catching_up:
		box.rise()


## A heap of gold that you can scoop up.
func add_pile(where: Vector3, rank: int) -> void:
	var pile := Node3D.new()
	pile.position = where
	pile.rotation.y = where.x * 5.0
	pile.add_child(Kit.part("pile%d" % rank, draw_pile.bind(rank)))
	pile.add_child(Spot.make("Scoop up the gold", Vector3.UP * 0.3, tell.bind(&"scooped", piles.size()), 2.4))
	piles.append(pile)
	add_child(pile)


static func draw_pile(part: MeshMaker, rank: int) -> void:
	Riches.heap(part, Vector2(1.0, 0.9) * (0.8 + rank * 0.25), 0.4 + rank * 0.15, rank)


## Something too big for your sack comes out of a strongbox and stands in front of it.
func bring_out(prize: Prize, box: Strongbox) -> void:
	var place := global_transform * box.transform.translated_local(Vector3(0.0, 0.0, 1.05))
	place.origin.y = height_at(place.origin)
	dungeon.unearth(prize, place, 0.7)


## Gets the one below ready. It belongs in _design().
func draft_hoist() -> void:
	if plan.is_sea():
		Kit.draft(&"raft", DrownedProps.raft)
	else:
		Kit.draft(&"lift", Props.lift)


## Somewhere to send heavy treasure up to daylight.
func add_hoist(spot: Vector2) -> void:
	_hoist = Hoist.make(on_floor(spot), plan.is_sea())
	_hoist.used.connect(func() -> void:
		if not dungeon.porter.yours:
			return
		tell(&"hoisted", Wares.ALL.find(dungeon.porter.yours.prize.good))
		dungeon.sent_up.emit())
	add_child(_hoist)


## What's in a chest. Better ones have more in them, and so do deeper ones.
func _share_out(box: Strongbox) -> void:
	var most: Array[int] = [20, 40, 65, 105, 160]
	dungeon.find_gold(roundi(most[box.rank - 1] * _luck_of(&"chest", chests.find(box)).randf_range(0.8, 1.2) * (1.0 + plan.depth * 0.5)))
	dungeon.find_stuff(_stuff_in(box))


## Ordinary things to forge with, and something better in the stronger boxes.
func _stuff_in(box: Strongbox) -> Dictionary[Stuff, int]:
	var luck := _luck_of(&"stuff", chests.find(box))
	var inside := Smithing.from_chest([30, 60, 110, 160, 250][box.rank - 1], luck)
	var better := maxi(box.rank - 2, 1 if luck.randf() < 0.4 else 0)
	if better > 0:
		inside[dungeon.delve.steel] = better
	return inside


## Decides what's in something. It comes out the same on every computer.
func _luck_of(what: StringName, which: int) -> RandomNumberGenerator:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([plan.luck, what, which])
	return luck


## How many skulls it's worth, from 1 to 5.
func danger() -> int:
	return clampi(1 + int(plan.depth * 4.99), 1, 5)


## The skeletons that are up and about in this room.
func standing() -> Array[Guardian]:
	return dungeon.fight.standing().filter(func(guardian: Guardian) -> bool: return guardian.ground() == self)


## Somebody climbs out of the floor. It's null if you aren't leading, because then the leader brings them in.
func bring_in(foe: Foe, where: Vector3) -> Guardian:
	return dungeon.fight.add(foe, self, where) if dungeon.is_led_by_you else null


# --- Who's here -----------------------------------------------------------------------

## True if you're in here to see it. When you're on your own, everything's about you.
func is_yours() -> bool:
	return not dungeon.is_catching_up and (dungeon.here == self or dungeon.company().is_empty())


## Everyone who's in here or on their way in.
func people() -> Array[Node3D]:
	var list := dungeon.people_by(self)
	if list.is_empty():
		list.append(dungeon.player)
	return list


## One of them who's still standing, if there's anybody.
func somebody() -> Node3D:
	var list := dungeon.people_by(self, true)
	return dungeon.player if list.is_empty() else list[0] if list.size() == 1 else list.pick_random()


## Where to make a noise that everyone in here should hear just as well.
func ears() -> Vector3:
	return dungeon.player.global_position if is_yours() else global_position + Vector3.UP * 2.0


# What happens in here only matters to you if you're in here.

func say(text: String, color := Hud.PLAIN, seconds := 3.0) -> void:
	if is_yours():
		dungeon.say(text, color, seconds)


func explain(text: String, seconds := 8.0) -> void:
	if is_yours():
		dungeon.explain(text, seconds)


func heal(amount: float) -> void:
	if is_yours():
		dungeon.heal(amount)


func shake(amount: float) -> void:
	if is_yours():
		dungeon.player.shake(amount)


# --- While you're here ----------------------------------------------------------------

## You've come in for the first time.
func meet() -> void:
	pass


## False while there's a fight going on.
func is_calm() -> bool:
	return true


## Called every frame while you're in here or close by.
func update(_delta: float) -> void:
	if _hoist:
		_hoist.offer(dungeon.porter.yours.prize if dungeon.porter.yours else null)
	if _cold and dungeon.has_torch() and dungeon.here == self:
		var you := dungeon.player.global_position
		for light in _cold:
			var to := light.global_position - you
			if Vector2(to.x, to.z).length() < RELIGHT and to.y < 4.0:
				tell(&"lit", fires.size() + _lights.find(light) if light is Lamp else fires.find(light))
				break


## Something that happened in here, which everybody in the dungeon should know about. It's the only
## way anything lasting ever changes. `which` is the number of an urn or a chest, or whatever it's about.
func tell(what: StringName, which := 0) -> void:
	dungeon.tell(self, what, which)


## True if there's such a thing in here at all.
func knows(what: StringName, which: int) -> bool:
	match what:
		&"urn": return which < _urns.size()
		&"keg": return which < _kegs.size()
		&"secret": return which in _weak_walls
		&"opened": return which < chests.size()
		&"scooped": return which < piles.size()
		&"lit": return which < fires.size() + _lights.size()
		&"hoisted": return _hoist != null and which < Wares.ALL.size()
	return false


## True if it could happen right now. The leader's computer checks this first.
func allows(_what: StringName, _which: int) -> bool:
	return true


## It has happened, so this makes it look like it. It's the same on every computer.
func on_told(what: StringName, value: int) -> void:
	match what:
		&"urn": _empty_urn(value)
		&"keg": _light_keg(value)
		&"secret": _open_secret(value)
		&"opened":
			chests[value].open()
			made_noise.emit("treasure", chests[value].global_position, 1.0)
			_share_out(chests[value])
		&"scooped":
			if piles[value].visible:
				piles[value].hide()
				Burst.coins(self, piles[value].position + Vector3.UP * 0.3, 16)
				made_noise.emit("coins", piles[value].global_position, 0.9)
				dungeon.find_gold(roundi(_luck_of(&"pile", value).randi_range(18, 30) * (1.0 + plan.depth)))
		&"hoisted":
			if not dungeon.is_catching_up:
				_hoist.take_up(Wares.ALL[value])
				made_noise.emit("chains", _hoist.global_position + Vector3.UP, 0.8)
		&"lit":
			var light: Node3D = fires[value] if value < fires.size() else _lights[value - fires.size()]
			if light in _cold:
				_cold.erase(light)
				light.set_process(true)
				light.show()
				made_noise.emit("flames", light.global_position, 1.3)
				Burst.glitter(self, light.position + Vector3.UP * 0.3, dungeon.flame, 0.6)


## For things that can happen more than once: how it is now, as a single number.
func sum_up() -> int:
	return 0


## And the other way round, for somebody who's only just come in.
func catch_up(_sum: int) -> void:
	pass


func _light_keg(which: int) -> void:
	if not is_instance_valid(_kegs[which]):
		return
	if dungeon.is_catching_up: # that was a while ago
		_kegs[which].queue_free()
	else:
		_kegs[which].light()


## Some have a few coins in them, and some have a heart that's still warm.
func _empty_urn(which: int) -> void:
	var urn := _urns[which]
	urn.smash()
	var luck := RandomNumberGenerator.new()
	luck.seed = plan.luck + which * 31
	var roll := luck.randf()
	var where := urn.position + Vector3.UP * 0.4
	if roll < 0.52:
		Burst.coins(self, where, 7)
		dungeon.find_gold(luck.randi_range(2, 5) + int(plan.depth * 4.0))
	elif roll < 0.68:
		Burst.glitter(self, where, Color("ff5a4a"), 0.7)
		heal(20.0)
	elif roll < 0.72:
		Burst.glitter(self, where, Color("e8f4ff"), 0.7)
		dungeon.find_good(PEARL)


func _open_secret(which: int) -> void:
	var wall := _weak_walls[which]
	wall.smash()
	wall.hide()
	made_noise.emit("crumble", wall.global_position + Vector3.UP, 0.7)
	for i in 5:
		Burst.shards(self, wall.transform * Vector3(i * 0.8 - 1.6, 1.0 + (i % 2) * 1.2, 0.0), Color("6a625a"), 9, 1.7)
	say("There's something behind it!", Hud.GOLD)


## Where you are, in the room's own directions.
func spot_of(point: Vector3) -> Vector2:
	var here := to_local(point)
	return Vector2(here.x, here.z)


## True if a point is inside, and not in a doorway.
func holds(point: Vector3, inside := 0.4) -> bool:
	var here := to_local(point)
	return here.y > -8.0 and here.y < plan.high + plan.dome + 2.0 and plan.room_at(Vector2(here.x, here.z)) > inside


# --- Where skeletons can walk ---------------------------------------------------------

func height_at(point: Vector3) -> float:
	return global_position.y + surface(spot_of(point))


func is_on_bridge(point: Vector3) -> bool:
	var spot := spot_of(point)
	return _bridges.any(func(area: Rect2) -> bool: return area.has_point(spot))


func burns_at(point: Vector3) -> bool:
	return plan.has_lava() and to_local(point).y < plan.lava + 0.12


func can_stand(point: Vector3) -> bool:
	return not _paths.is_point_solid(_cell(spot_of(point)))


func nearest(point: Vector3) -> Vector3:
	return to_global(_on_top(_corner + Vector2(_open_cell(_cell(spot_of(point)), 60)) * CELL) + Vector3.UP * 0.1)


func next_step(from: Vector3, to: Vector3) -> Vector3:
	var here := spot_of(from)
	var start := _open_cell(_cell(here))
	var end := _open_cell(_cell(spot_of(to)))
	if start == end or _is_clear(here, spot_of(to)):
		return to
	var path := _paths.get_id_path(start, end, true)
	if path.is_empty():
		return to
	# Head for the furthest point on it that you can walk straight to. If there isn't one, get back to
	# the middle of the path first.
	var best := 0 if here.distance_to(_middle_of(path[0])) > 0.25 else mini(1, path.size() - 1)
	for i in range(mini(path.size() - 1, 12), best, -1):
		if _is_clear(here, _middle_of(path[i])):
			best = i
			break
	return to_global(_on_top(_middle_of(path[best])))


func _middle_of(cell: Vector2i) -> Vector2:
	return _corner + Vector2(cell) * CELL


func _on_top(spot: Vector2) -> Vector3:
	return Vector3(spot.x, surface(spot), spot.y)


func _cell(spot: Vector2) -> Vector2i:
	return Vector2i(((spot - _corner) / CELL).round()).clamp(Vector2i.ZERO, _paths.region.size - Vector2i.ONE)


## The closest one to this that isn't blocked, if there's one this close.
func _open_cell(cell: Vector2i, within := 4) -> Vector2i:
	if not _paths.is_point_solid(cell):
		return cell
	for ring in range(1, within + 1):
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var other := cell + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == ring and _paths.is_in_boundsv(other) and not _paths.is_point_solid(other):
					return other
	return cell


## True if somebody could walk straight there, shoulders and all.
func _is_clear(from: Vector2, to: Vector2) -> bool:
	var steps := ceili(from.distance_to(to) / 0.4)
	var wide := (to - from).normalized().orthogonal() * 0.28
	for i in range(1, steps):
		var spot := from.lerp(to, float(i) / steps)
		if _paths.is_point_solid(_cell(spot)) or _paths.is_point_solid(_cell(spot + wide)) or _paths.is_point_solid(_cell(spot - wide)):
			return false
	return true


## A random clear spot at least this far from everyone in here, or as far as it can find.
func somewhere(least := 5.0, near := Vector2.INF, within := 99.0) -> Vector3:
	var feet := PackedVector2Array()
	for who in people():
		feet.append(spot_of(who.global_position))
	var best := Vector2.ZERO
	var best_score := -INF
	for attempt in 60:
		var cell := Vector2i(randi() % _paths.region.size.x, randi() % _paths.region.size.y)
		if near != Vector2.INF and attempt < 45: # most of the tries are where you asked for
			cell = _cell(near + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * minf(within, 14.0))
		if _paths.is_point_solid(cell):
			continue
		var spot := _corner + Vector2(cell) * CELL
		if plan.room_at(spot) < 1.2 or is_near_door(spot, 2.5):
			continue
		var score := least
		for you in feet:
			score = minf(score, spot.distance_to(you))
		if near != Vector2.INF:
			score -= maxf(spot.distance_to(near) - within, 0.0)
		if score > best_score:
			best_score = score
			best = spot
		if best_score >= least:
			break
	return to_global(_on_top(best))
