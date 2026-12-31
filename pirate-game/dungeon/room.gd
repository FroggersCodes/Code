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

var plan: RoomPlan
var dungeon: Dungeon
var random := RandomNumberGenerator.new()
## Draws everything that never moves, apart from the walls.
var model: MeshMaker
var fires: Array[Fire] = []
var gates: Dictionary[RoomPlan.Door, Gate] = {}
var is_built := false
## True once you've been in.
var is_known := false

var _walls: Cave.Walls
var _still: SurfaceTool
var _solids: Array[Dictionary] = [] # things to bump into: a shape and where it goes
var _flames: Array[Dictionary] = [] # where fires go
var _lamps: Array[Dictionary] = []
var _taken := PackedVector3Array() # circles that something's standing in: x, z and radius
var _blocked := PackedVector3Array() # the ones you can't walk through
var _paths: AStarGrid2D
var _corner := Vector2.ZERO # of the grid
var _lava_rows: Array[PackedVector3Array] = []
var _lava_crust: Array[PackedFloat32Array] = []


static func make(with_plan: RoomPlan, in_dungeon: Dungeon) -> Room:
	var room := Room.new()
	room.set_up(with_plan, in_dungeon)
	return room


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
				add_lamp(Vector3(spot.x, plan.lava + 1.5, spot.y), 13.0, 2.3, LAVA_LIGHT)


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
			heights[y * count + x] = plan.floor_at(spot) if plan.room_at(spot) > 0.55 else NAN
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


# --- Making it real -------------------------------------------------------------------

func build() -> void:
	is_built = true
	var from_entrance := transform.affine_inverse() # the walls are measured from there
	for mesh in _walls.meshes():
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = Cave.paint(plan.look)
		part.transform = from_entrance
		part.set_instance_shader_parameter("turned", Vector2(cos(plan.turn), sin(plan.turn)))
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
	for flame in _flames:
		var fire := Fire.new()
		fire.size = flame.size
		fire.strength = flame.strength
		fire.color = dungeon.flame
		fire.position = flame.at
		fires.append(fire)
		add_child(fire)
	for lamp in _lamps:
		var light := Lamp.make(lamp.at, lamp.reach, lamp.brightness)
		light.light_color = lamp.color
		add_child(light)
	if plan.has_lava():
		var lava := Lava.sheet(_lava_rows, _lava_crust)
		lava.name = "Lava"
		lava.position.y = plan.lava
		add_child(lava)
		var embers := Lava.embers(Vector2.ONE * plan.reach() * 0.45, 26, 0.6)
		embers.position.y = plan.lava
		add_child(embers)
	for door in plan.doors:
		if _has_gate(door):
			var gate := Gate.new()
			gate.transform = Room.facing_in(door.at, door.way, door.height)
			gate.translate_object_local(Vector3(0.0, 0.0, -0.32))
			gate.made_noise.connect(made_noise.emit)
			gates[door] = gate
			add_child(gate)
	_walls = null
	_still = null
	model = null
	_solids.clear()
	_lava_rows.clear()
	_lava_crust.clear()
	_fill()


## Where a doorway stands, with +Z pointing into the room.
static func facing_in(at: Vector2, way: Vector2, height := 0.0) -> Transform3D:
	var inwards := Vector3(-way.x, 0.0, -way.y)
	return Transform3D(Basis(Vector3.UP.cross(inwards), Vector3.UP, inwards), Vector3(at.x, height, at.y))


## Where scripts for each kind of room add things that move.
func _fill() -> void:
	pass


func _has_gate(_door: RoomPlan.Door) -> bool:
	return false


func shut_gates() -> void:
	for gate: Gate in gates.values():
		gate.shut()


func lift_gates() -> void:
	for gate: Gate in gates.values():
		gate.lift()


# --- While you're here ----------------------------------------------------------------

## You've come in for the first time.
func meet() -> void:
	pass


## Called every frame while you're in here or close by.
func update(_delta: float) -> void:
	pass


## Something that happened in here, which everybody in the dungeon should know about. It's the only
## way anything lasting ever changes.
func tell(what: StringName, value: Variant = true) -> void:
	_on_told(what, value)


func _on_told(_what: StringName, _value: Variant) -> void:
	pass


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
	return global_position.y + plan.ground_at(spot_of(point))


func can_stand(point: Vector3) -> bool:
	return not _paths.is_point_solid(_cell(spot_of(point)))


func next_step(from: Vector3, to: Vector3) -> Vector3:
	var start := _open_cell(_cell(spot_of(from)))
	var end := _open_cell(_cell(spot_of(to)))
	if start == end or _is_clear(start, end):
		return to
	var path := _paths.get_id_path(start, end, true)
	# Head for the furthest point on it that you can walk straight to.
	var best := mini(1, path.size() - 1)
	if best < 0:
		return to
	for i in range(mini(path.size() - 1, 12), best, -1):
		if _is_clear(start, path[i]):
			best = i
			break
	var spot := _corner + Vector2(path[best]) * CELL
	return to_global(on_floor(spot))


func _cell(spot: Vector2) -> Vector2i:
	return Vector2i(((spot - _corner) / CELL).round()).clamp(Vector2i.ZERO, _paths.region.size - Vector2i.ONE)


## The closest one to this that isn't blocked.
func _open_cell(cell: Vector2i) -> Vector2i:
	if not _paths.is_point_solid(cell):
		return cell
	for ring in range(1, 5):
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var other := cell + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == ring and _paths.is_in_boundsv(other) and not _paths.is_point_solid(other):
					return other
	return cell


func _is_clear(from: Vector2i, to: Vector2i) -> bool:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y)) * 2
	for i in range(1, steps):
		if _paths.is_point_solid(Vector2i(Vector2(from).lerp(Vector2(to), float(i) / steps).round())):
			return false
	return true


## A random clear spot at least this far from the player, or as far as it can find.
func somewhere(away_from: Vector3, least := 5.0, near := Vector2.INF, within := 99.0) -> Vector3:
	var you := spot_of(away_from)
	var best := Vector2.ZERO
	var best_score := -INF
	for attempt in 40:
		var cell := Vector2i(randi() % _paths.region.size.x, randi() % _paths.region.size.y)
		if _paths.is_point_solid(cell):
			continue
		var spot := _corner + Vector2(cell) * CELL
		if plan.room_at(spot) < 1.2 or is_near_door(spot, 2.5):
			continue
		var score := minf(spot.distance_to(you), least) - maxf(spot.distance_to(near) - within, 0.0) if near != Vector2.INF else minf(spot.distance_to(you), least)
		if score > best_score:
			best_score = score
			best = spot
		if best_score >= least:
			break
	return to_global(on_floor(best))
