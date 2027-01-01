@tool
class_name KingsWell
extends WayIn
## The Drowned King's front door: a hole in the middle of a lagoon that goes straight down into the dark. A road of old
## stones leads to it from the beach at +Z, and a stone king looks down on it. Turn the key in the shell and the water
## starts to go round.

const HOLE := 16.0 # how wide it is, from the middle
const DEEP := -14.0
const RIM := 23.2 # the outside of the stones round it
const TOP := 0.9 # how high they are
const KING := Vector3(0.0, 0.0, -30.0)
const ROAD_TOP := 0.66
const ROAD_WIDE := 4.3
const GAPS: Array[Vector2] = [Vector2(42.0, 44.8), Vector2(66.5, 69.1)] # where the sea has taken the stones away
const MOUTH := 3.2 # get this close to the middle and it has you
const ROCK := Color("7d7a6c")
const SECONDS := 5.0 # it takes this long to open

## How far it is to the beach on the inside.
@export var lagoon := 92.0
@export var depth := 1.75

var _spot: Spot
var _key: Node3D
var _eyes: Node3D
var _glow: OmniLight3D
var _share := 0.0
var _turning: Tween
var _line := PackedVector3Array()
var _arrivals := PackedVector3Array()


func shape_land(on_island: Island) -> void:
	var patches := FastNoiseLite.new() # the reef comes up to just under the water here and there
	patches.seed = on_island.shape_seed
	patches.frequency = 0.03
	patches.fractal_octaves = 2
	on_island.reshape(Vector2.ZERO, on_island.radius * 1.35, func(spot: Vector2, now: float) -> float:
		var away := spot.length()
		var shore := _inner_shore(spot.angle())
		if away >= shore:
			return minf(now, (away - shore) * 0.13)
		var flat := smoothstep(0.02, 0.3, patches.get_noise_2d(spot.x, spot.y)) * smoothstep(HOLE + 8.0, HOLE + 16.0, away)
		var water := -minf((shore - away) * 0.12, lerpf(depth, 0.72, flat))
		return lerpf(DEEP, water, smoothstep(HOLE + 1.0, HOLE + 6.0, away)))


func _inner_shore(angle: float) -> float:
	return lagoon + 4.0 * sin(angle * 3.0 + 1.0) + 2.5 * sin(angle * 7.0)


func _build() -> void:
	is_open = false
	position.y = 0.0 # sea level
	_model.area = 46.0
	_find_way()
	_add_hole()
	_add_terrace()
	_add_king()
	_add_road()
	_add_altar()
	_glow = OmniLight3D.new()
	_glow.light_color = Coral.GLOW
	_glow.light_energy = 0.0
	_glow.omni_range = 30.0
	_glow.position = Vector3(0.0, -5.0, 0.0)
	_add(_glow, "Glow")


# --- Getting there --------------------------------------------------------------------

func _find_way() -> void:
	var inside := _inner_shore(PI * 0.5)
	var outside := island.shore(Vector2.DOWN)
	_line = PackedVector3Array([Vector3(0.0, 0.0, outside - 7.0), Vector3(2.0, 0.0, lerpf(outside, inside, 0.5)), Vector3(0.0, 0.0, inside + 3.0), Vector3(0.0, 0.0, RIM)])
	for i in 2:
		island.add_path(Vector2(_line[i].x, _line[i].z), Vector2(_line[i + 1].x, _line[i + 1].z), 3.6)
		for step in 8:
			var spot := _line[i].lerp(_line[i + 1], step / 7.0)
			island.keep_clear(spot.x, spot.z, 4.0)
	for i in 24:
		island.keep_clear(0.0, lerpf(RIM, inside, i / 23.0), 4.4)
	_arrivals.clear()
	for i in 10: # a row on the beach
		var x := 7.0 + 1.6 * (i / 2)
		var way := Vector2(x, outside).normalized()
		var away := island.shore(way) - 7.5 - 1.8 * (i % 2)
		while island.ground(way.x * away, way.y * away) < 0.8 and away > lagoon:
			away -= 0.5
		_arrivals.append(island.on_ground(way.x * away, way.y * away))
		island.keep_clear(way.x * away, way.y * away, 1.6)


func _stone(at: Vector3, size: Vector3, turn: float, tilt := 0.02) -> void:
	var random := _model.random
	var before := _model.place
	_model.place = before * Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, random.randf_range(-tilt, tilt)) * Basis(Vector3.BACK, random.randf_range(-tilt, tilt)), at)
	_model.use(Surface.ROCK, PalaceProps.MARBLE.darkened(random.randf() * 0.16)).box(Vector3(0.0, -size.y * 0.5, 0.0), size, 0.06)
	_model.place = before


func _add_road() -> void:
	var random := _model.random
	var end := _inner_shore(PI * 0.5) + 4.0
	_model.shade_by = func(point: Vector3) -> float: return lerpf(0.5, 1.0, smoothstep(-0.9, 0.5, point.y))
	_model.paint_by = func(point: Vector3) -> Color: return Color.WHITE.lerp(StoneKing.GREEN, smoothstep(0.45, -0.1, (_model.place * point).y + 0.25 * Crags.bump(_model.place * point * 2.0)))
	var z := RIM - 0.6
	while z < end:
		var long := random.randf_range(1.5, 2.1)
		var is_gone := false
		for gap in GAPS:
			is_gone = is_gone or z + long > gap.x and z < gap.y
		if not is_gone:
			var split := random.randf_range(-0.6, 0.6)
			for side: float in [-1.0, 1.0]:
				var wide := ROAD_WIDE * 0.5 - split * side
				if random.randf() < 0.07:
					continue # one has sunk
				_stone(Vector3(split + side * (wide * 0.5 + 0.02), ROAD_TOP + random.randf_range(-0.05, 0.03), z + long * 0.5), Vector3(wide - 0.07, 0.75, long - 0.08), random.randf_range(-0.02, 0.02))
			_model.use(Surface.ROCK, ROCK).box(Vector3(0.0, -0.55, z + long * 0.5), Vector3(ROAD_WIDE - 0.5, 1.9, long + 0.1), 0.05)
		z += long
	_model.shade_by = Callable()
	_model.paint_by = Callable()
	var from := RIM - 1.2
	for stop: Vector2 in GAPS + ([Vector2(end, end)] as Array[Vector2]):
		_solid_box(Vector3(0.0, ROAD_TOP - 1.2, (from + stop.x) * 0.5), Vector3(ROAD_WIDE, 2.4, stop.x - from))
		for edge: float in [stop.x, stop.y]: # a slab has slid into the water on each side, so that you can climb out
			if stop.x < end:
				var way := 1.0 if edge == stop.x else -1.0
				var x := 1.0 * way
				var head := Vector3(x, ROAD_TOP, edge - 0.1 * way)
				var foot := Vector3(x, -1.5, edge + 1.25 * way)
				_solid_ramp(head, foot, 1.9, 0.3)
				_model.place = Transform3D(Basis.looking_at(foot - head), (head + foot) * 0.5)
				_model.use(Surface.ROCK, PalaceProps.MARBLE.darkened(0.2).lerp(StoneKing.GREEN, 0.3)).box(Vector3(0.0, -0.15, 0.0), Vector3(1.9, 0.3, head.distance_to(foot)), 0.05)
				_model.place = Transform3D.IDENTITY
		from = stop.y
	_solid_ramp(Vector3(0.0, ROAD_TOP, end), Vector3(0.0, island.ground(0.0, end + 1.5) - 0.2, end + 1.5), ROAD_WIDE, 0.4)
	_solid_ramp(Vector3(0.0, TOP + 0.02, RIM - 0.4), Vector3(0.0, ROAD_TOP - 0.05, RIM + 1.3), ROAD_WIDE, 0.3)
	_stone(Vector3(0.0, TOP - 0.1, RIM + 0.35), Vector3(ROAD_WIDE - 0.2, 0.5, 0.9), 0.0, 0.01) # a step up to the terrace
	_add_columns(end)


## Pairs of columns along the road. Hardly any of them are still whole.
func _add_columns(end: float) -> void:
	var random := _model.random
	for i in 7:
		for side: float in [-1.0, 1.0]:
			var z := lerpf(RIM + 5.0, end - 5.0, i / 6.0) + random.randf_range(-0.6, 0.6)
			var foot := Vector3(side * 3.9, -1.0, z)
			var is_whole := i in [1, 4] and side > 0.0 or i == 6
			var high := 7.2 if is_whole else random.randf_range(2.2, 5.0)
			_model.place = Transform3D(Basis(Vector3.UP, random.randf() * TAU) * Basis(Vector3.RIGHT, 0.0 if is_whole else random.randf_range(-0.07, 0.07)), foot)
			_model.paint_by = func(point: Vector3) -> Color: return Color.WHITE.lerp(StoneKing.GREEN, smoothstep(1.9, 0.9, point.y))
			PalaceProps.column(_model, high, 0.56, not is_whole)
			_model.paint_by = Callable()
			_model.place = Transform3D.IDENTITY
			_solid_pole(foot, high, 0.62)
			for j in 3:
				var out := Vector3.RIGHT.rotated(Vector3.UP, random.randf() * TAU)
				Coral.grow(_model, Coral.CLUMP[random.randi() % Coral.CLUMP.size()], Coral.on(foot + out * 0.75 + Vector3.UP * random.randf_range(0.1, 0.35), (out + Vector3.UP * 0.8).normalized()), random.randf_range(0.4, 0.62), Coral.COLORS[random.randi() % Coral.COLORS.size()])
			if i % 2 == 0 and side < 0.0 and not is_whole:
				_add_pearl(foot + Vector3.UP * (high + 0.12), 0.5)
	# A beam across the last two, with a shell on it: that's the gate you walk through.
	var beam := Vector3(0.0, 6.55, end - 5.0)
	_model.use(Surface.ROCK, PalaceProps.MARBLE).box(beam, Vector3(10.2, 0.75, 1.5), 0.06)
	_model.box(beam + Vector3.UP * 0.5, Vector3(10.8, 0.3, 1.9), 0.05)
	_solid_box(beam, Vector3(10.2, 1.0, 1.6))
	for facing: float in [0.0, PI]:
		_model.place = Transform3D(Basis(Vector3.UP, facing), beam + Vector3(0.0, 0.55, 0.0)) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.12))
		PalaceProps.shell(_model, 1.9, Color("cfae9b"))
	_model.place = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		Coral.clump(_model, Coral.on(beam + Vector3(side * 3.6, 0.65, 0.0), Vector3.UP, side), 0.9, 0.9, 3)
		_add_pearl(beam + Vector3(side * 4.9, 0.95, 0.0), 0.62)


## It starts to shine when it gets dark.
func _add_pearl(where: Vector3, size: float) -> void:
	_model.glow = 0.3
	_model.use(Surface.GEM, PalaceProps.PEARL).ball(where, Vector3.ONE * size, 14)
	_model.glow = 0.0
	var lamp := Lamp.make(where + Vector3.UP * 0.3, 15.0, 1.7)
	lamp.light_color = Coral.GLOW
	_add(lamp, "Pearl")


# --- The hole -------------------------------------------------------------------------

## Coral rock all the way round, going down.
func _add_hole() -> void:
	const SIDES := 52
	const DOWN := 15
	var rows: Array[PackedVector3Array] = []
	for i in DOWN + 1:
		var row := PackedVector3Array()
		for j in SIDES + 1:
			var angle := TAU * j / SIDES
			var y := lerpf(0.55, DEEP, float(i) / DOWN)
			var out := HOLE + 1.1 + 1.4 * smoothstep(-1.0, -6.0, y)
			row.append(Vector3(cos(angle) * out, y, sin(angle) * out))
		rows.append(row)
	var rocky := Crags.rough(rows, 0.9, func(point: Vector3) -> float: return smoothstep(0.6, -1.5, point.y))
	_model.shade_by = func(point: Vector3) -> float: return lerpf(0.08, 1.0, smoothstep(-13.0, 0.0, point.y)) * Crags.shade(point)
	_model.use(Surface.ROCK, ROCK)
	_model.sheet(rocky)
	_model.shade_by = Callable()
	var random := _model.random
	for i in 34:
		var row := random.randi_range(2, 8)
		var column := random.randi() % SIDES
		var at := rocky[row][column]
		var out := (Vector3(-at.x, 0.0, -at.z).normalized() + Vector3.UP * 0.35).normalized()
		Coral.grow(_model, Coral.CLUMP[random.randi() % Coral.CLUMP.size()], Coral.on(at, out, random.randf() * TAU), random.randf_range(0.7, 1.5), Coral.COLORS[random.randi() % Coral.COLORS.size()], 0.35)
	for i in 24:
		var angle := TAU * i / 24.0
		_solid_box(Vector3(cos(angle), 0.0, sin(angle)) * (HOLE + 1.9) + Vector3.UP * DEEP * 0.5, Vector3(1.4, -DEEP, 5.2), Basis(Vector3.UP, -angle))


## Two rings of big flat stones.
func _add_terrace() -> void:
	var random := _model.random
	_model.use(Surface.ROCK, ROCK)
	_model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(RIM + 0.5, -3.0), Vector2(RIM + 0.3, TOP - 0.5), Vector2(RIM - 0.1, TOP - 0.14), Vector2(HOLE + 0.6, TOP - 0.14), Vector2(HOLE + 0.6, 0.2)]), 56)
	for ring: Vector3 in [Vector3(HOLE + 2.1, 3.3, 34.0), Vector3(RIM - 1.9, 3.5, 42.0)]:
		for i in int(ring.z):
			if random.randf() < 0.05:
				continue
			var angle := TAU * (i + 0.5) / ring.z
			_stone(Vector3(cos(angle) * ring.x, TOP + random.randf_range(-0.035, 0.035), sin(angle) * ring.x), Vector3(ring.y, 0.6, TAU * ring.x / ring.z - 0.1), -angle, 0.012)
	for i in 28:
		var angle := TAU * i / 28.0
		_solid_box(Vector3(cos(angle), 0.0, sin(angle)) * (HOLE + RIM) * 0.5 + Vector3.UP * (TOP - 1.5), Vector3(RIM - HOLE, 3.0, TAU * RIM / 28.0 + 0.2), Basis(Vector3.UP, -angle))
	for side: float in [-1.0, 1.0]: # steps down into the water
		var out := Vector3.BACK.rotated(Vector3.UP, side * 0.75)
		for i in 8:
			_stone(out * (HOLE + 0.1 - i * 0.42) + Vector3.UP * (TOP - 0.12 - i * 0.34), Vector3(2.6, 0.5, 0.62), side * 0.75, 0.01)
		_solid_ramp(out * (HOLE + 0.5) + Vector3.UP * TOP, out * (HOLE - 3.1) + Vector3.UP * (TOP - 2.75), 2.6, 0.4)
	for i in 9: # what's left of the columns round it
		var angle := lerpf(-0.45, PI + 0.45, i / 8.0)
		if absf(angle - PI * 0.5) < 0.3:
			continue
		var foot := Vector3(cos(angle), 0.0, sin(angle)) * (RIM - 0.9) + Vector3.UP * (TOP - 0.1)
		var high: float = [3.1, 1.4, 4.6, 2.2, 0.0, 1.7, 5.2, 1.2, 2.7][i]
		_model.place = Transform3D(Basis(Vector3.UP, random.randf() * TAU), foot)
		PalaceProps.column(_model, high, 0.5, true)
		_model.place = Transform3D.IDENTITY
		_solid_pole(foot, high, 0.6)
		if i in [1, 3, 5, 7]:
			_add_pearl(foot + Vector3.UP * (high + 0.1), 0.52)
		else:
			Coral.clump(_model, Coral.on(foot + Vector3.UP * (high - 0.15), Vector3.UP, angle), 0.7, 0.35, 3)


func _add_king() -> void:
	var statue := MeshMaker.new(3)
	StoneKing.draw(statue)
	var part := statue.part()
	part.position = KING
	_add(part, "King")
	_solid_box(KING + Vector3(0.0, 3.0, -1.0), Vector3(21.0, 9.0, 10.5))
	_solid_pole(KING + Vector3(0.0, 6.0, 0.0), 10.0, 3.6)
	_solid_pole(KING + StoneKing.SHAFT + Vector3.DOWN * 3.0, 24.0, 0.55)
	_solid_box(KING + StoneKing.SHAFT + Vector3(0.6, 3.2, -1.2), Vector3(3.4, 4.0, 3.8))
	_solid_box(KING + StoneKing.PALM + Vector3(0.0, -0.3, 0.6), Vector3(5.0, 2.0, 6.5))
	for side: float in [-1.0, 1.0]:
		_solid_box(KING + Vector3(13.2 * side, 1.0, 4.0), Vector3(5.0, 6.0, 14.0), Basis(Vector3.UP, side * 0.35))
	_eyes = Node3D.new()
	_eyes.position = KING
	_eyes.visible = false
	_add(_eyes, "Eyes")
	var fire := MeshMaker.new()
	fire.glow = 1.0
	for eye in StoneKing.EYES:
		fire.use(Surface.GEM, Coral.GLOW).ball(eye, Vector3(0.75, 0.36, 0.5), 12)
	fire.add_to(_eyes, "Fire")
	var light := OmniLight3D.new()
	light.light_color = Coral.GLOW
	light.light_energy = 3.0
	light.omni_range = 9.0
	light.position = Vector3(0.0, 11.4, 6.0)
	_eyes.add_child(light)


## A shell with a keyhole in it.
func _add_altar() -> void:
	var at := Vector3(0.0, TOP, HOLE + 2.0)
	_model.place = Transform3D(Basis.IDENTITY, at)
	_model.use(Surface.ROCK, PalaceProps.MARBLE)
	_model.box(Vector3(0.0, 0.12, 0.0), Vector3(2.3, 0.3, 1.5), 0.05)
	_model.box(Vector3(0.0, 0.62, -0.1), Vector3(1.5, 0.8, 0.9), 0.05)
	_model.box(Vector3(0.0, 1.06, -0.1), Vector3(1.9, 0.16, 1.2), 0.04)
	_model.place = Transform3D(Basis(Vector3.RIGHT, -0.2), at + Vector3(0.0, 1.12, -0.2))
	PalaceProps.shell(_model, 1.25, Color("d8a892"))
	_model.use(Surface.POLISHED, StoneKing.BRONZE).lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0)]), 3)
	_model.place = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.2), at + Vector3(0.0, 1.66, -0.33))
	_model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.24, 0.0), Vector2(0.25, 0.06), Vector2(0.2, 0.09), Vector2(0.1, 0.09), Vector2(0.1, 0.06), Vector2(0.0, 0.06)]), 24)
	_model.use(Surface.PLAIN, Color("0d1414")).box(Vector3(0.0, 0.062, 0.03), Vector3(0.055, 0.012, 0.2), 0.0)
	_model.ball(Vector3(0.0, 0.06, -0.06), Vector3(0.11, 0.02, 0.11), 10)
	_model.place = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		Coral.clump(_model, Coral.on(at + Vector3(side * 1.1, 0.1, 0.25), Vector3(side * 0.4, 1.0, 0.2)), 0.55, 0.35, 3, 0.3)
	_solid_box(at + Vector3(0.0, 1.0, -0.1), Vector3(1.9, 2.2, 1.2))
	_key = Node3D.new()
	_key.position = at + Vector3(0.0, 1.655, -0.36)
	_key.rotation.x = PI * 0.5 - 0.2
	_key.visible = false
	_add(_key, "Key")
	var model := MeshMaker.new()
	model.place = Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3.ZERO)
	OreMaker.key(model)
	_key.add_child(model.part())
	_spot = Spot.make("Try the lock", at + Vector3(0.0, 1.2, 0.9), knocked.emit, 3.4)
	_add(_spot, "Knock")


# --- Using it -------------------------------------------------------------------------

func trail() -> PackedVector3Array:
	return _line


func arrival(which: int) -> Transform3D:
	var spot := _arrivals[which % _arrivals.size()]
	return Transform3D(Basis(Vector3.UP, atan2(spot.x, spot.z)), island.to_global(spot))


func doorstep() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, Vector3(2.4, TOP + 0.1, RIM - 2.2))


## The key turns, his eyes light up, and the water starts to go round.
func open() -> void:
	if is_open:
		return
	super()
	_spot.enabled = false
	_key.visible = true
	_eyes.visible = true
	_start_turning()
	_turning.tween_property(_key.get_child(0), "rotation:y", PI * 0.5, 1.2).from(0.0)
	_turning.parallel().tween_method(_pull, _share, 1.0, SECONDS).set_delay(0.5)


func close() -> void:
	super()
	_spot.enabled = true
	_key.visible = false
	_eyes.visible = false
	_start_turning()
	_turning.tween_method(_pull, _share, 0.0, 2.0 * _share + 0.05)


func _start_turning() -> void:
	if _turning:
		_turning.kill()
	_turning = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _pull(share: float) -> void:
	_share = share
	_glow.light_energy = 5.0 * share
	var ocean := get_tree().get_first_node_in_group("ocean") as Ocean
	if ocean:
		ocean.open_well(global_position, HOLE, share)


## How far up it is to the terrace or the road, if you're in the water right next to one of them.
func climb_from(feet: Vector3) -> float:
	var at := to_local(feet)
	var away := Vector2(at.x, at.z).length()
	if away > HOLE - 1.2 and away < HOLE + 0.5 or away > RIM - 0.5 and away < RIM + 1.5:
		return TOP - at.y
	return ROAD_TOP - at.y if absf(at.x) < ROAD_WIDE * 0.5 + 0.9 and at.z > RIM and at.z < lagoon else 0.0


func check(who: Vector3) -> void:
	var at := to_local(who)
	if is_open and _share > 0.9 and at.y < 0.5 and Vector2(at.x, at.z).length() < MOUTH:
		entered.emit()


func sounds_of(what: StringName) -> Array[StringName]:
	match what:
		&"knock": return [&"clash"]
		&"open": return [&"rumble", &"splash"]
		&"answer": return [&"whale"]
		_: return [&"splash"]
