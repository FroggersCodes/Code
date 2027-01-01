@tool
class_name HullMaker
extends RefCounted
## Draws a ship's hull, its decks and everything fixed to them. Most of it is the same on both
## sides, so that part is drawn once for the right-hand side and copied over to the left.

const IRON := Color("3a3d42")

var solid := MeshMaker.new(3) # the big parts
var details := MeshMaker.new(5) # small parts that you only see from close by

var _shape: ShipShape
var _type: ShipType
var _paint: ShipPaint
var _half := MeshMaker.new(7) # the right-hand side
var _half_details := MeshMaker.new(9)
var _ports: Array[Vector2] = [] # where along the ship each gunport starts and ends
var _haunted := false
var _has_shelves := false
var _gate := Vector2.ZERO # where the way aboard starts and ends


func _init(shape: ShipShape, paint: ShipPaint, guns: int, has_shelves := false) -> void:
	_shape = shape
	_type = shape.type
	_paint = paint
	_haunted = paint.is_haunted()
	_has_shelves = has_shelves
	_gate = shape.gate_ends()
	for t in shape.guns(guns):
		var reach := 0.3 * shape.gun_size() / _type.length
		_ports.append(Vector2(t - reach, t + reach))

	_add_sides()
	_add_bulwark()
	_add_mouldings()
	_add_stern_rail()
	_add_guns(guns)
	_add_bow_sides()
	for way: float in [1.0, -1.0]:
		var mirror := Transform3D(Basis.from_scale(Vector3(way, 1.0, 1.0)), Vector3.ZERO)
		solid.stamp(_half, mirror)
		details.stamp(_half_details, mirror)
	_add_decks()
	_add_way_aboard()
	_add_step()
	_add_stern()
	_add_bow()
	_add_clutter()


# --- The sides ------------------------------------------------------------------------

func _add_sides() -> void:
	var all := _stations(0.0, 1.0, 34, 1.25)
	var under_deck := func(t: float) -> float: return _shape.deck_y(t) - 0.1
	var tar := func(t: float) -> float: return minf(0.34 + 0.25 * pow(maxf(t - 0.5, 0.0) * 2.0, 2.0), _shape.deck_y(t) * 0.5)
	_paint.on_hull(_half)
	_strip(all, under_deck, tar, 5)
	_half.use(Surface.PLANKS, _paint.dark)
	_strip(all, tar, _shape.keel_y, 5)
	# The raised part at the back.
	_paint.on_hull(_half)
	var stern := _stations(0.0, ShipShape.STERN_DECK, 10)
	_strip(stern, func(t: float) -> float: return _raised(t) + 0.06, under_deck, 4)
	# Bigger ships have a lower row of gunports, kept shut.
	if _type.deck_height > 1.5:
		var count := 4 if _type.masts < 3 else 6
		for i in count:
			var t := lerpf(0.2, 0.78, i / (count - 1.0))
			if absf(t - _shape.gate()) * _type.length < 0.66:
				continue # the ladder's there
			_half.place = _on_side(t, _shape.deck_y(t) * 0.6)
			_paint.on_trim(_half).box(Vector3(0.0, 0.0, 0.0), Vector3(0.66, 0.6, 0.07))
			if _haunted and i % 2 == 0:
				_half.glow = 0.5
				_half.use(Surface.PLAIN, _paint.lamp.darkened(0.45)).box(Vector3(0.0, 0.0, 0.012), Vector3(0.5, 0.44, 0.06), 0.0)
				_half.glow = 0.0
				_half.use(Surface.PLANKS, _paint.dark).box(Vector3(0.0, 0.42, 0.2), Vector3(0.52, 0.05, 0.42)) # the lid, propped open
			else:
				_half.use(Surface.PLANKS, _paint.dark).box(Vector3(0.0, 0.0, 0.03), Vector3(0.52, 0.46, 0.06))
				_half_details.place = _half.place
				for x: float in [-0.15, 0.15]:
					_half_details.use(Surface.IRON, IRON).box(Vector3(x, 0.12, 0.066), Vector3(0.05, 0.3, 0.015), 0.0)
		_half.place = Transform3D.IDENTITY
		_half_details.place = Transform3D.IDENTITY


## The wall round the main deck, with gaps for the cannons and for coming aboard.
func _add_bulwark() -> void:
	var edges := PackedFloat32Array([ShipShape.STERN_DECK, _gate.x, _gate.y])
	for port in _ports:
		edges.append_array([port.x, port.y])
	edges.append(1.0)
	var all := _stations(ShipShape.STERN_DECK, 1.0, 22, 1.5)
	var under_deck := func(t: float) -> float: return _shape.deck_y(t) - 0.1
	for i in edges.size() - 1:
		var span := PackedFloat32Array([edges[i]])
		for t in all:
			if t > edges[i] + 0.004 and t < edges[i + 1] - 0.004:
				span.append(t)
		span.append(edges[i + 1])
		var is_gap := i % 2 == 1
		var is_port := is_gap and i > 1
		var sill := _sill() if is_port else 0.03
		var top := func(t: float) -> float: return _shape.deck_y(t) + (sill if is_gap else ShipShape.RAIL_HEIGHT - 0.03)
		_paint.on_hull(_half)
		_strip(span, top, under_deck, 1 if is_gap else 3)
		# The inside.
		var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
		for j in range(span.size() - 1, -1, -1):
			rows[0].append(_inside(span[j], top.call(span[j])))
			rows[1].append(_inside(span[j], _shape.deck_y(span[j]) - 0.02))
		_half.use(Surface.PLANKS, _paint.wood).sheet(rows)
		if is_gap: # the edges of the hole
			_half.use(Surface.WOOD, _paint.dark)
			var middle := _shape.side((edges[i] + edges[i + 1]) * 0.5, _shape.deck_y(edges[i]))
			for t: float in [edges[i], edges[i + 1]]:
				var low := _shape.deck_y(t) + sill
				var high := _shape.deck_y(t) + ShipShape.RAIL_HEIGHT
				_half.quad(_shape.side(t, low), _shape.side(t, high), _inside(t, high), _inside(t, low), (middle - _shape.side(t, _shape.deck_y(t))) * Vector3(1, 0, 1))
			_half.quad(_shape.side(edges[i], top.call(edges[i])), _shape.side(edges[i + 1], top.call(edges[i + 1])),
					_inside(edges[i + 1], top.call(edges[i + 1])), _inside(edges[i], top.call(edges[i])), Vector3.UP)
			if not is_port:
				continue
			_paint.on_trim(_half)
			var frame := PackedVector3Array()
			for t: float in [edges[i], edges[i + 1]]:
				var low := _shape.side(t, _shape.deck_y(t) + sill - 0.03)
				_bar(_half, low, _shape.side(t, _shape.deck_y(t) + ShipShape.RAIL_HEIGHT - 0.05), Vector2(0.08, 0.1), middle * Vector3(1, 0, 0))
				frame.append(low)
			_bar(_half, frame[0] + Vector3(0, 0, 0.07), frame[1] - Vector3(0, 0, 0.07), Vector2(0.07, 0.12), middle * Vector3(1, 0, 0))
	# The ribs of the ship, showing on the inside.
	_half_details.use(Surface.WOOD, _paint.wood.darkened(0.15))
	var count := int(_type.length * 0.6 / 0.85)
	for i in count:
		var t := lerpf(ShipShape.STERN_DECK + 0.03, 0.93, i / (count - 1.0))
		if (_ports + [_gate]).any(func(gap: Vector2) -> bool: return t > gap.x - 0.012 and t < gap.y + 0.012):
			continue
		var foot := _inside(t, _shape.deck_y(t))
		_bar(_half_details, foot, _inside(t, _shape.deck_y(t) + 0.92), Vector2(0.12, 0.16), foot * Vector3(1, 0, 0))


func _add_mouldings() -> void:
	var all := _stations(0.0, 1.0, 34, 1.25)
	var back := _stations(0.0, ShipShape.STERN_DECK, 10)
	# A belt of thicker planks takes the knocks.
	_half.use(Surface.WOOD, _paint.dark)
	_moulding(all, func(t: float) -> float: return _shape.deck_y(t) - 0.1, [Vector2(0.0, 0.1), Vector2(0.055, 0.075), Vector2(0.06, -0.06), Vector2(0.0, -0.1)])
	_paint.on_trim(_half)
	_moulding(all, func(t: float) -> float: return _shape.deck_y(t) * 0.62 - 0.04, [Vector2(0.0, 0.05), Vector2(0.04, 0.02), Vector2(0.04, -0.02), Vector2(0.0, -0.05)])
	_moulding(back, func(t: float) -> float: return _raised(t) + 0.02, [Vector2(0.0, 0.07), Vector2(0.05, 0.05), Vector2(0.055, -0.03), Vector2(0.0, -0.07)])
	# The rail you lean on.
	_half.use(Surface.WOOD, _paint.rail)
	for front: PackedFloat32Array in [_stations(ShipShape.STERN_DECK, _gate.x, 5), _stations(_gate.y, 1.0, 21, 1.5)]:
		_moulding(front, _shape.rail_y, [Vector2(-0.2, -0.05), Vector2(-0.21, 0.0), Vector2(-0.17, 0.03), Vector2(0.03, 0.03), Vector2(0.07, 0.0), Vector2(0.06, -0.05)])
	_moulding(back, func(t: float) -> float: return _shape.rail_y(t, true), [Vector2(-0.13, -0.05), Vector2(-0.14, 0.0), Vector2(-0.1, 0.03), Vector2(0.0, 0.03), Vector2(0.04, 0.0), Vector2(0.03, -0.05), Vector2(-0.13, -0.05)])


## An open railing round the back deck, so you can see the sea from the wheel.
func _add_stern_rail() -> void:
	var from := 0.012
	var to := ShipShape.STERN_DECK - 0.012
	var count := roundi((to - from) * _type.length / 0.27)
	for i in count + 1:
		var t := lerpf(from, to, float(i) / count)
		var foot := _shape.side(t, _raised(t)) - _shape.out(t, _raised(t)) * 0.05
		var high := _shape.rail_y(t, true) - foot.y - 0.03
		if i % 5 == 0:
			_half.use(Surface.WOOD, _paint.wood).box(foot + Vector3.UP * high * 0.5, Vector3(0.11, high, 0.11))
		elif _haunted:
			Bones.long_bone(_half_details, foot, foot + Vector3.UP * high, 0.026, Bones.OLD_BONE)
		else:
			_half_details.use(Surface.WOOD, _paint.wood)
			_half_details.lathe(foot, PackedVector2Array([Vector2(0.036, 0.0), Vector2(0.036, high * 0.1), Vector2(0.02, high * 0.14), Vector2(0.042, high * 0.3),
					Vector2(0.034, high * 0.45), Vector2(0.018, high * 0.72), Vector2(0.032, high * 0.8), Vector2(0.032, high)]), 7)


# --- Decks ----------------------------------------------------------------------------

func _add_decks() -> void:
	for raised: bool in [false, true]:
		var stations := _stations(0.0, ShipShape.STERN_DECK, 8) if raised else _stations(ShipShape.STERN_DECK, 1.0, 20, 1.5)
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		for i in range(stations.size() - 1, -1, -1):
			var t := stations[i]
			var y := _raised(t) if raised else _shape.deck_y(t)
			var edge := Vector3(_shape.half_width(t), y, _shape.z(t, y))
			right.append(edge)
			left.append(edge * Vector3(-1, 1, 1))
		solid.use(Surface.PLANKS, _paint.deck).deck(left, right)


## The wall, railing and stairs where the raised back deck drops to the main deck.
func _add_step() -> void:
	const T := ShipShape.STERN_DECK
	var low := _shape.deck_y(T)
	var high := _raised(T)
	var lift := high - low
	var wide := _shape.half_width(T)
	var z := _shape.z(T, 0.0)
	solid.along = Vector3.UP
	_paint.on_hull(solid, 0.08).box(Vector3(0.0, low + lift * 0.5, z + 0.05), Vector3(wide * 2.0, lift, 0.1), 0.0)
	solid.along = Vector3.ZERO
	_paint.on_trim(solid).box(Vector3(0.0, high - 0.02, z), Vector3(wide * 2.0, 0.1, 0.17))
	solid.box(Vector3(0.0, low + 0.06, z - 0.02), Vector3(wide * 2.0, 0.12, 0.07))
	# Posts where the two rails end.
	for side: float in [-1.0, 1.0]:
		var top := _shape.rail_y(T, true) + 0.06
		solid.use(Surface.WOOD, _paint.wood).box(Vector3(side * (wide - 0.05), (low + top) * 0.5 - 0.1, z), Vector3(0.22, top - low + 0.2, 0.2))
		_finial(Vector3(side * (wide - 0.05), top, z), 0.1)

	var stairs := _shape.stairs()
	var steps := ceili(lift / 0.24)
	var tread := stairs.size.y / steps
	solid.use(Surface.PLANKS, _paint.deck)
	solid.along = Vector3.RIGHT
	for i in steps:
		solid.box(Vector3(stairs.get_center().x, low + lift * (i + 1.0) / (steps + 1.0) - 0.025, stairs.position.y + tread * (i + 0.5)), Vector3(stairs.size.x, 0.05, tread + 0.05))
	solid.along = Vector3.ZERO
	var foot := Vector3(0.0, low, stairs.position.y)
	var head := Vector3(0.0, high, stairs.end.y)
	for x: float in [stairs.position.x + 0.03, stairs.end.x - 0.03]:
		var across := Vector3(x, 0.0, 0.0)
		solid.place = Transform3D(Basis.looking_at(foot - head), across + (foot + head) * 0.5 - Vector3.UP * 0.09)
		solid.use(Surface.WOOD, _paint.wood).box(Vector3.ZERO, Vector3(0.06, 0.24, foot.distance_to(head) + 0.08))
		solid.place = Transform3D.IDENTITY
	var inner := Vector3(stairs.end.x - 0.03, 0.0, 0.0)
	solid.box(inner + foot + Vector3(0.0, 0.46, 0.04), Vector3(0.09, 0.92, 0.09))
	_finial(inner + foot + Vector3(0.0, 0.92, 0.04), 0.06)
	solid.use(Surface.WOOD, _paint.wood).box(inner + head + Vector3(0.0, 0.47, 0.0), Vector3(0.11, 1.0, 0.11))
	_finial(inner + head + Vector3(0.0, 0.97, 0.0), 0.07)
	solid.use(Surface.WOOD, _paint.rail).spar(inner + foot + Vector3(0.0, 0.84, 0.04), inner + head + Vector3(0.0, 0.88, 0.0), 0.035, 0.035)

	# The railing along the edge.
	var end := wide - 0.1
	solid.box(Vector3((inner.x + end) * 0.5, high + ShipShape.RAIL_HEIGHT - 0.02, z), Vector3(end - inner.x, 0.07, 0.14))
	var count := roundi((end - inner.x) / 0.25)
	for i in range(1, count):
		var spot := Vector3(lerpf(inner.x, end, float(i) / count), high + 0.02, z)
		if _haunted:
			Bones.long_bone(details, spot, spot + Vector3.UP * (ShipShape.RAIL_HEIGHT - 0.06), 0.026, Bones.OLD_BONE)
		else:
			details.use(Surface.WOOD, _paint.wood).lathe(spot, PackedVector2Array([Vector2(0.036, 0.0), Vector2(0.036, 0.08), Vector2(0.02, 0.12), Vector2(0.042, 0.28), Vector2(0.034, 0.42), Vector2(0.018, 0.66), Vector2(0.032, 0.74), Vector2(0.032, 0.9)]), 7)

	if _has_shelves:
		_add_totem_places(z)
		return
	# A door to the cabin, and a window if there's room.
	var door_high := minf(lift - 0.12, 1.75)
	var door_x := lerpf(inner.x, end, 0.62)
	solid.place = Transform3D(Basis(Vector3.UP, PI), Vector3(door_x, low + 0.02, z))
	_paint.on_trim(solid).box(Vector3(0.0, door_high * 0.5, 0.0), Vector3(0.82, door_high + 0.06, 0.1))
	solid.along = Vector3.UP
	solid.use(Surface.PLANKS, _paint.wood).box(Vector3(0.0, door_high * 0.5, 0.03), Vector3(0.68, door_high - 0.06, 0.09))
	solid.along = Vector3.ZERO
	solid.use(Surface.IRON, IRON)
	for y: float in [0.22, 0.78]:
		solid.box(Vector3(0.0, door_high * y, 0.08), Vector3(0.6, 0.05, 0.02), 0.0)
	solid.ball(Vector3(0.24, door_high * 0.52, 0.1), Vector3.ONE * 0.06, 8)
	solid.place = Transform3D.IDENTITY
	if lift > 1.0:
		_window(Transform3D(Basis(Vector3.UP, PI), Vector3(lerpf(inner.x, end, 0.18), low + lift * 0.58, z)), Vector2(0.55, minf(lift * 0.4, 0.7)))


## A thicker piece of old wood on top of the railing, with five holes in it.
func _add_totem_places(z: float) -> void:
	const OLD := Color("4d3b2c")
	var left := _shape.totem_place(0)
	var right := _shape.totem_place(Totems.PLACES - 1)
	var apart := (right.x - left.x) / (Totems.PLACES - 1)
	var middle := (left + right) * 0.5
	solid.along = Vector3.RIGHT
	solid.use(Surface.WOOD, OLD).box(Vector3(middle.x, middle.y - 0.035, z), Vector3(right.x - left.x + apart * 0.96, 0.09, 0.25), 0.014)
	solid.along = Vector3.ZERO
	for i in Totems.PLACES:
		var place := _shape.totem_place(i)
		for side: float in [-1.0, 1.0]: # worn brass round every hole
			solid.use(Surface.POLISHED, Color("9a7a3c"))
			solid.box(place + Vector3(0.0, 0.014, side * 0.083), Vector3(0.2, 0.014, 0.018), 0.003)
			solid.box(place + Vector3(side * 0.091, 0.014, 0.0), Vector3(0.018, 0.014, 0.184), 0.003)
		solid.use(Surface.PLAIN, Color("0e0b09")).box(place + Vector3.UP * 0.0115, Vector3(0.164, 0.003, 0.148), 0.0)
		for face: float in [-1.0, 1.0]: # and three notches below it
			for notch in 3:
				solid.use(Surface.PLAIN, Color("1a130d")).box(place + Vector3((notch - 1) * 0.035, -0.036, face * 0.1255), Vector3(0.012, 0.04, 0.003), 0.0)


# --- The stern ------------------------------------------------------------------------

func _add_stern() -> void:
	var top := _raised(0.0)
	var tar := minf(0.34, _shape.deck_y(0.0) * 0.5)
	_paint.on_hull(solid).sheet(_across([top + 0.05, lerpf(top, tar, 0.3), lerpf(top, tar, 0.6), lerpf(top, tar, 0.85), tar]))
	var keel := _shape.keel_y(0.0)
	solid.use(Surface.PLANKS, _paint.dark).sheet(_across([tar, lerpf(tar, keel, 0.3), lerpf(tar, keel, 0.6), keel]))
	# The board above the deck, with a carving in the middle.
	var rail := _shape.rail_y(0.0, true)
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var edge := PackedVector3Array()
	for j in 13:
		var u := j / 6.0 - 1.0
		var crest := rail + 0.3 * (1.0 - u * u)
		for i in 3:
			rows[i].append(_on_stern(u, lerpf(crest, top + 0.02, i / 2.0)))
		edge.append(_on_stern(u, crest + 0.02) - Vector3(0.0, 0.0, 0.05))
	_paint.on_hull(solid, 0.05).slab(rows, 0.1)
	_paint.on_trim(solid).tube(edge, _same(0.065, edge.size()), 10)
	for line: Vector2 in [Vector2(top + 0.02, 0.06), Vector2(_shape.deck_y(0.0) - 0.1, 0.08), Vector2(_shape.deck_y(0.0) * 0.62 - 0.04, 0.04)]:
		var path := PackedVector3Array()
		for j in 13:
			path.append(_on_stern(j / 6.0 - 1.0, line.x))
		solid.use(Surface.WOOD, _paint.dark if line.y == 0.08 else _paint.trim).tube(path, _same(line.y, path.size()), 8)
	for side: float in [-1.0, 1.0]:
		var corner := _shape.side(0.0, rail) * Vector3(side, 1, 1)
		var foot := _shape.side(0.0, top) * Vector3(side, 1, 1)
		solid.use(Surface.WOOD, _paint.wood).box(Vector3(foot.x - side * 0.05, (corner.y + foot.y) * 0.5, foot.z - 0.02), Vector3(0.2, corner.y - foot.y + 0.2, 0.2))
		_finial(Vector3(foot.x - side * 0.05, corner.y + 0.1, foot.z - 0.02), 0.1)
	var middle := _on_stern(0.0, (rail + top) * 0.5 + 0.12)
	if _haunted:
		solid.place = Transform3D(Basis(Vector3.UP, PI), middle + Vector3(0.0, 0.02, 0.06))
		Bones.skull(solid, 0.52, Bones.OLD_BONE)
		Bones.eyes(solid, 0.52, _paint.lamp)
		solid.place.origin.z -= 0.03
		Bones.crossed(solid, 0.62, 0.035, Bones.OLD_BONE)
	else:
		solid.place = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), middle)
		solid.use(Surface.POLISHED if _paint.style == ShipPaint.Style.SOUND else Surface.WOOD, _paint.metal)
		solid.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.16, 0.0), Vector2(0.16, 0.03), Vector2(0.12, 0.075), Vector2(0.0, 0.09)]), 16)
		for i in 12: # rays, like the sun
			var ray := Vector3(sin(TAU * i / 12.0), 0.0, cos(TAU * i / 12.0))
			solid.spar(ray * 0.18 + Vector3.UP * 0.02, ray * (0.33 if i % 2 else 0.27) + Vector3.UP * 0.02, 0.028, 0.004, 5)
	solid.place = Transform3D.IDENTITY

	# Cabin windows, in one row or two.
	var lift := _type.stern_deck_height
	var wide := _shape.side(0.0, top).x
	var count := 3 if _type.masts < 3 else 5
	var levels: Array[Vector2] = [Vector2(_shape.deck_y(0.0) + lift * 0.5 - 0.02, minf(lift * 0.52, 0.78))]
	if _type.masts == 3:
		levels.append(Vector2(_shape.deck_y(0.0) - 0.62, 0.6))
	for level in levels:
		for i in count:
			var u := (i - (count - 1) * 0.5) * 1.62 / count
			var spot := _on_stern(u, level.x)
			_window(Transform3D(Basis(Vector3.UP, u * 0.2) * Basis(Vector3.RIGHT, 0.1), spot), Vector2(wide * 1.12 / count, level.y))
	for side: float in [-1.0, 1.0]:
		var spot := _on_side(0.085, levels[0].x)
		_window(Transform3D(spot.basis if side > 0.0 else Basis(Vector3.UP, -spot.basis.get_euler().y), spot.origin * Vector3(side, 1, 1)), Vector2(0.52, levels[0].y * 0.92))

	for i in 3 if _type.masts == 3 else 1:
		var u: float = [0.0, -0.72, 0.72][i]
		_stern_lantern(_on_stern(u, rail + 0.3 * (1.0 - u * u)) - Vector3(0.0, 0.0, 0.05), 1.0 if i == 0 else 0.8)

	# The rudder, on iron hinges.
	var post := _on_stern(0.0, 0.0)
	var high := _shape.deck_y(0.0) * 0.86
	solid.use(Surface.PLANKS, _paint.dark)
	solid.along = Vector3.UP
	solid.box(Vector3(0.0, (high + keel) * 0.5, post.z + 0.3), Vector3(0.13, high - keel, 0.5))
	solid.along = Vector3.ZERO
	solid.use(Surface.IRON, IRON)
	for y: float in [0.3, 0.85]:
		solid.box(Vector3(0.0, high * y, post.z + 0.2), Vector3(0.17, 0.07, 0.62), 0.01)


## A cabin window with a frame, facing +Z of `where`.
func _window(where: Transform3D, pane: Vector2) -> void:
	var before := solid.place
	solid.place = where
	_paint.on_trim(solid)
	for side: float in [-1.0, 1.0]:
		solid.box(Vector3(side * (pane.x * 0.5 + 0.02), 0.0, 0.02), Vector3(0.07, pane.y + 0.1, 0.09), 0.012)
	solid.box(Vector3(0.0, -pane.y * 0.5 - 0.04, 0.03), Vector3(pane.x + 0.18, 0.07, 0.13), 0.012)
	solid.box(Vector3(0.0, pane.y * 0.5 + 0.04, 0.03), Vector3(pane.x + 0.18, 0.08, 0.12), 0.012)
	solid.glow = 0.6
	solid.use(Surface.WINDOW, _paint.lamp).box(Vector3.ZERO, Vector3(pane.x, pane.y, 0.05), 0.0)
	solid.glow = 0.0
	details.place = where
	_paint.on_trim(details)
	for i in 2:
		details.box(Vector3((i - 0.5) * pane.x * 0.34, 0.0, 0.03), Vector3(0.022, pane.y, 0.03), 0.0)
	for i in 2:
		details.box(Vector3(0.0, (i - 0.5) * pane.y * 0.36, 0.03), Vector3(pane.x, 0.022, 0.03), 0.0)
	details.place = Transform3D.IDENTITY
	solid.place = before


func _stern_lantern(foot: Vector3, size: float) -> void:
	solid.use(Surface.IRON, IRON).tube(PackedVector3Array([foot, foot + Vector3(0.0, 0.22, 0.1) * size, foot + Vector3(0.0, 0.42, 0.06) * size]), PackedFloat32Array([0.035, 0.03, 0.03]), 8)
	var base := foot + Vector3(0.0, 0.42, 0.06) * size
	solid.use(Surface.POLISHED, _paint.metal)
	solid.lathe(base, _sized(size) * PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.15, 0.06), Vector2(0.16, 0.1), Vector2(0.0, 0.1)]), 8)
	solid.lathe(base, _sized(size) * PackedVector2Array([Vector2(0.24, 0.5), Vector2(0.24, 0.53), Vector2(0.15, 0.6), Vector2(0.07, 0.68), Vector2(0.03, 0.7), Vector2(0.045, 0.74), Vector2(0.0, 0.8)]), 8)
	for i in 8:
		var angle := TAU * i / 8.0
		solid.spar(base + Vector3(cos(angle) * 0.145, 0.09, sin(angle) * 0.145) * size, base + Vector3(cos(angle) * 0.21, 0.52, sin(angle) * 0.21) * size, 0.012, 0.012, 4)
	solid.glow = 0.0 if _paint.style == ShipPaint.Style.WRECKED else 1.0
	solid.use(Surface.PLAIN, _paint.lamp).lathe(base, _sized(size) * PackedVector2Array([Vector2(0.125, 0.1), Vector2(0.185, 0.51)]), 8)
	solid.glow = 0.0


# --- The bow --------------------------------------------------------------------------

## Catheads with the anchors, and on haunted ships the ribs of something enormous.
func _add_bow_sides() -> void:
	var t := 0.85
	var y := _shape.rail_y(t)
	var spot := _shape.side(t, y)
	var way := (_shape.out(t, y) + Vector3(0.0, 0.12, -0.35)).normalized()
	var tip := spot + way * 0.62
	_half.place = Transform3D(Basis.looking_at(way), (spot - way * 0.5 + tip) * 0.5 + Vector3.UP * 0.06)
	_half.use(Surface.WOOD, _paint.dark).box(Vector3.ZERO, Vector3(0.2, 0.2, 1.12))
	_half.place = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z) + PI * 0.5), tip + Vector3(0.0, -0.1, 0.0))
	_anchor(_half, clampf(_type.beam / 5.0, 0.75, 1.15))
	_half.place = Transform3D.IDENTITY
	if _haunted:
		for i in 6:
			var at := 0.5 + i * 0.075
			if _ports.any(func(port: Vector2) -> bool: return at > port.x - 0.02 and at < port.y + 0.02):
				at = _ports.filter(func(port: Vector2) -> bool: return at > port.x - 0.02 and at < port.y + 0.02)[0].y + 0.025
			var path := PackedVector3Array()
			var radii := PackedFloat32Array()
			var high := _shape.rail_y(at)
			for step: Array in [[high + 0.62, 0.34, 0.012], [high + 0.36, 0.27, 0.05], [high + 0.08, 0.16, 0.07], [high - 0.45, 0.09, 0.08], [lerpf(high, 0.0, 0.55), 0.09, 0.085], [0.25, 0.08, 0.075], [-0.3, 0.05, 0.055]]:
				path.append(_shape.side(at, step[0]) + _shape.out(at, step[0]) * step[1])
				radii.append(step[2])
			_half.use(Surface.BONE, Bones.OLD_BONE.darkened(0.06 * (i % 3))).tube(path, radii, 9)


## The way aboard has a post on each side of it.
func _add_way_aboard() -> void:
	for t: float in [_gate.x, _gate.y]:
		var foot := _shape.side(t, _shape.deck_y(t)) - _shape.out(t, _shape.deck_y(t)) * 0.07
		var high := ShipShape.RAIL_HEIGHT + 0.16
		for side: float in [-1.0, 1.0]:
			var spot := foot * Vector3(side, 1.0, 1.0)
			_paint.on_trim(solid).box(spot + Vector3.UP * (high * 0.5 - 0.12), Vector3(0.24, high + 0.24, 0.14), 0.012)
			_finial(spot + Vector3.UP * high, 0.075)


static func draw_ladder(paint: ShipPaint, tall: float) -> ArrayMesh:
	var model := MeshMaker.new(6)
	Ladder.draw(model, Ladder.DEEP, tall, paint.wood, 0.0 if paint.style == ShipPaint.Style.SOUND else 1.0)
	return model.build()


## The piece of rail across the way aboard, which lifts out. It's measured from the middle of the gap, at deck height, and
## +Z points out from the ship.
static func draw_bar(paint: ShipPaint) -> ArrayMesh:
	const WIDE := ShipShape.GATE * 2.0 - 0.1
	const HIGH := ShipShape.RAIL_HEIGHT
	var model := MeshMaker.new(6)
	model.use(Surface.WOOD, paint.rail)
	model.along = Vector3.RIGHT
	model.box(Vector3(0.0, HIGH - 0.02, -0.07), Vector3(WIDE, 0.07, 0.17), 0.015)
	model.along = Vector3.ZERO
	model.use(Surface.IRON, IRON)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * (WIDE * 0.5 - 0.02), HIGH - 0.03, -0.07), Vector3(0.05, 0.11, 0.19), 0.006)
	model.use(Surface.ROPE, Buildings.ROPE)
	for y: float in [0.34, 0.62]:
		var rope := PackedVector3Array()
		for i in 9:
			var u := i / 4.0 - 1.0
			rope.append(Vector3(u * WIDE * 0.5, y - 0.07 * (1.0 - u * u), -0.07))
		model.tube(rope, _same(0.017, 9), 7)
	return model.build()


func _add_bow() -> void:
	# The post at the very front, where the planks from both sides meet.
	var rows: Array[PackedVector3Array] = []
	var top := _shape.rail_y(1.0) + 0.16
	for i in 11:
		var y := lerpf(top, _shape.keel_y(1.0) - 0.1, i / 10.0)
		var z := _shape.z(1.0, y)
		rows.append(PackedVector3Array([Vector3(0.1, y, z + 0.4), Vector3(0.1, y, z - 0.1), Vector3(0.07, y, z - 0.19), Vector3(0.0, y, z - 0.21),
				Vector3(-0.07, y, z - 0.19), Vector3(-0.1, y, z - 0.1), Vector3(-0.1, y, z + 0.4)]))
	solid.use(Surface.WOOD, _paint.dark)
	solid.along = Vector3.UP
	solid.sheet(rows)
	solid.along = Vector3.ZERO
	solid.box(Vector3(0.0, top, _shape.z(1.0, top) + 0.1), Vector3(0.24, 0.08, 0.62))

	# A curved bracket that carries the figurehead.
	var deck := _shape.deck_y(1.0)
	var nose := _shape.z(1.0, deck)
	var tip := Vector3(0.0, deck + 0.32, nose - _type.length * 0.075)
	var over := PackedVector3Array()
	var under := PackedVector3Array()
	for i in 9:
		var s := i / 8.0
		over.append(_curve(Vector3(0.0, deck + 0.1, nose), Vector3(0.0, deck - 0.12, lerpf(nose, tip.z, 0.6)), tip, s))
		under.append(_curve(Vector3(0.0, deck * 0.35, _shape.z(1.0, deck * 0.35) - 0.1), Vector3(0.0, deck * 0.55, lerpf(nose, tip.z, 0.75)), tip - Vector3(0.0, 0.14, 0.0), s))
	for side: float in [-1.0, 1.0]:
		var lines: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
		for i in 9:
			var j := i if side > 0.0 else 8 - i
			lines[0].append(over[j] + Vector3(side * 0.07, 0.0, 0.0))
			lines[1].append(under[j] + Vector3(side * 0.07, 0.0, 0.0))
		solid.use(Surface.WOOD, _paint.dark).sheet(lines)
		# Rails sweep from the sides up to the tip.
		for i in 2:
			var from := _shape.side(0.93, _shape.deck_y(0.93) + 0.62 - i * 0.55) * Vector3(side, 1, 1)
			var path := PackedVector3Array()
			for j in 8:
				path.append(_curve(from, Vector3(side * 0.32, tip.y - 0.42 - i * 0.12, nose - 0.1), tip + Vector3(side * 0.06, -0.03 - i * 0.1, 0.1), j / 7.0))
			_paint.on_trim(solid).tube(path, _same(0.045, 8), 7)
	solid.use(Surface.WOOD, _paint.dark).tube(over, _same(0.085, 9), 8)
	solid.tube(under, _same(0.085, 9), 8)

	if _haunted:
		var size := _type.beam * 0.21
		solid.place = Transform3D(Basis(Vector3.RIGHT, -0.1), tip + Vector3(0.0, size * 0.45, -size * 0.2))
		Bones.skull(solid, size, Bones.BONE, 1.5, 0.6)
		Bones.eyes(solid, size, _paint.lamp)
		solid.place *= Transform3D(Basis(Vector3.RIGHT, -0.4), Bones.hinge() * size)
		Bones.jaw(solid, size, Bones.BONE, [3, 8])
		solid.place = Transform3D.IDENTITY
	else: # a scroll, like the end of a violin
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		var size := _type.beam * 0.075
		for i in 25:
			var s := i / 24.0
			var out := lerpf(1.0, 0.2, pow(s, 0.8)) * size
			var angle := -0.4 + s * TAU * 1.6
			path.append(tip + Vector3(0.0, 0.02, -0.02) + Vector3(0.0, size - cos(angle) * out, -sin(angle) * out))
			radii.append(size * lerpf(0.42, 0.2, s))
		solid.use(Surface.POLISHED if _paint.style == ShipPaint.Style.SOUND else Surface.WOOD, _paint.metal).tube(path, radii, 9)
		solid.spar(path[24] - Vector3(size * 0.45, 0, 0), path[24] + Vector3(size * 0.45, 0, 0), size * 0.3, size * 0.3, 10)


## Hangs down from the brush by its ring.
func _anchor(model: MeshMaker, size: float) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	model.use(Surface.IRON, IRON)
	var ring := PackedVector3Array()
	for i in 11:
		ring.append(Vector3(cos(TAU * i / 10.0) * 0.1, -0.1 + sin(TAU * i / 10.0) * 0.1, 0.0))
	model.tube(ring, _same(0.02, 11), 6, false)
	model.spar(Vector3(0.0, -0.18, 0.0), Vector3(0.0, -1.5, 0.0), 0.045, 0.06, 8)
	for side: float in [-1.0, 1.0]:
		var arm := PackedVector3Array()
		for i in 6:
			var angle := i / 5.0 * 1.15
			arm.append(Vector3(side * sin(angle) * 0.62, -0.88 - cos(angle) * 0.62, 0.0))
		model.tube(arm, PackedFloat32Array([0.065, 0.06, 0.055, 0.05, 0.04, 0.02]), 8)
		var fluke := model.place
		model.place = fluke * Transform3D(Basis(Vector3.BACK, side * 0.85), arm[4])
		model.box(Vector3.ZERO, Vector3(0.05, 0.3, 0.26), 0.015)
		model.place = fluke
	model.use(Surface.WOOD, _paint.wood).spar(Vector3(0.0, -0.34, -0.62), Vector3(0.0, -0.34, 0.0), 0.05, 0.085, 8)
	model.spar(Vector3(0.0, -0.34, 0.0), Vector3(0.0, -0.34, 0.62), 0.085, 0.05, 8)
	model.place = before


# --- On deck --------------------------------------------------------------------------

func _add_guns(count: int) -> void:
	var size := _shape.gun_size()
	for t in _shape.guns(count):
		var deck := _shape.deck_y(t)
		var out := _shape.half_width(t) + 0.04
		_half.place = Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * size), Vector3(out + 0.45 - 1.08 * size, deck, _shape.z(t, deck + 0.68 * size)))
		Buildings.cannon(_half, _paint.wood.darkened(0.12))
		# Spare shot, sponges and a rope to stop it rolling back.
		_half_details.place = _half.place
		_half_details.use(Surface.ROPE, Buildings.ROPE)
		for side: float in [-1.0, 1.0]:
			_half_details.tube(PackedVector3Array([Vector3(0.0, 0.62, -0.74), Vector3(side * 0.3, 0.42, -0.5), Vector3(side * 0.42, 0.34, 0.1), Vector3(side * 0.44, 0.45, 0.62)]), _same(0.02, 4), 5)
		_half_details.place = Transform3D(Basis.IDENTITY, Vector3(_shape.half_width(t + 0.05) - 0.24, _shape.deck_y(t + 0.05), _shape.z(t + 0.05, deck)))
		_half_details.use(Surface.WOOD, _paint.dark).box(Vector3(0.0, 0.05, 0.0), Vector3(0.2, 0.08, 0.62))
		_half_details.use(Surface.IRON, Color("33363a"))
		for i in 4:
			_half_details.ball(Vector3(0.0, 0.13, (i - 1.5) * 0.14), Vector3.ONE * 0.125, 10)
	_half.place = Transform3D.IDENTITY
	_half_details.place = Transform3D.IDENTITY


## A hatch, barrels and rope, so the deck looks used.
func _add_clutter() -> void:
	var hatch := _shape.hatch()
	var wide := _type.beam * 0.26
	solid.use(Surface.WOOD, _paint.wood)
	for side: float in [-1.0, 1.0]:
		solid.box(hatch + Vector3(side * wide * 0.5, 0.1, 0.0), Vector3(0.12, 0.2, wide + 0.12))
		solid.box(hatch + Vector3(0.0, 0.1, side * wide * 0.5), Vector3(wide - 0.12, 0.2, 0.12))
	solid.glow = 0.7 if _haunted else 0.0
	solid.use(Surface.PLAIN, _paint.lamp.darkened(0.5) if _haunted else Color("14100c")).box(hatch + Vector3(0.0, 0.05, 0.0), Vector3(wide, 0.02, wide), 0.0)
	solid.glow = 0.0
	var bars := roundi(wide / 0.16)
	for i in range(1, bars):
		var x := (float(i) / bars - 0.5) * wide
		solid.use(Surface.WOOD, _paint.dark if _haunted else _paint.wood.darkened(0.2))
		solid.box(hatch + Vector3(x, 0.17, 0.0), Vector3(0.055, 0.05, wide), 0.0)
		solid.box(hatch + Vector3(0.0, 0.165, x), Vector3(wide, 0.05, 0.055), 0.0)
	for foot in _shape.barrels():
		Buildings.barrel(solid, foot, 0.9, _paint.deck)
	Buildings.coil(details, _shape.on_deck(0.8, 0.62))
	if not _has_shelves:
		Buildings.coil(details, _shape.on_deck(0.4, 0.7))
	# A bucket on a rope.
	details.use(Surface.WOOD, _paint.wood.lightened(0.1)).lathe(_shape.on_deck(0.67, -0.62), PackedVector2Array([Vector2(0.0, 0.01), Vector2(0.11, 0.0), Vector2(0.15, 0.27), Vector2(0.135, 0.27), Vector2(0.1, 0.04), Vector2(0.0, 0.04)]), 12)
	details.use(Surface.IRON, IRON)
	for y: float in [0.05, 0.2]:
		details.lathe(_shape.on_deck(0.67, -0.62) + Vector3.UP * y, PackedVector2Array([Vector2(0.112 + y * 0.148, 0.0), Vector2(0.122 + y * 0.148, 0.0), Vector2(0.125 + y * 0.148, 0.03), Vector2(0.115 + y * 0.148, 0.03)]), 12)
	# The ship's bell, on the rail in front of the wheel.
	var rail := Vector3(_shape.half_width(ShipShape.STERN_DECK) * 0.45, _raised(ShipShape.STERN_DECK) + ShipShape.RAIL_HEIGHT, _shape.z(ShipShape.STERN_DECK, 0.0))
	details.use(Surface.WOOD, _paint.wood)
	for side: float in [-1.0, 1.0]:
		details.box(rail + Vector3(side * 0.16, 0.17, 0.0), Vector3(0.05, 0.36, 0.07))
	details.box(rail + Vector3(0.0, 0.36, 0.0), Vector3(0.44, 0.05, 0.1))
	details.use(Surface.POLISHED, _paint.metal).lathe(rail + Vector3(0.0, 0.12, 0.0), PackedVector2Array([Vector2(0.03, 0.02), Vector2(0.098, 0.0), Vector2(0.105, 0.005), Vector2(0.075, 0.06), Vector2(0.062, 0.14), Vector2(0.04, 0.18), Vector2(0.015, 0.2), Vector2(0.015, 0.22)]), 14)
	if _type.masts > 1:
		_capstan(_shape.capstan())


## A big winch for the anchor.
func _capstan(foot: Vector3) -> void:
	solid.use(Surface.WOOD, _paint.dark).lathe(foot, PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.5, 0.08), Vector2(0.26, 0.1), Vector2(0.2, 0.3), Vector2(0.23, 0.72), Vector2(0.36, 0.76), Vector2(0.38, 0.98), Vector2(0.3, 1.04), Vector2(0.0, 1.06)]), 16)
	solid.use(Surface.WOOD, _paint.wood)
	for i in 8:
		solid.place = Transform3D(Basis(Vector3.UP, TAU * i / 8.0), foot)
		solid.box(Vector3(0.0, 0.42, 0.25), Vector3(0.07, 0.62, 0.12))
		solid.use(Surface.PLAIN, Color("0f0d0b")).box(Vector3(0.0, 0.87, 0.36), Vector3(0.09, 0.09, 0.05), 0.0)
		solid.use(Surface.WOOD, _paint.wood)
	solid.place = Transform3D.IDENTITY


# --- Shared parts ---------------------------------------------------------------------

## A round knob on top of a post, or a skull if it's that sort of ship.
func _finial(top: Vector3, size: float) -> void:
	if _haunted and size > 0.08:
		var before := solid.place
		solid.place = before * Transform3D(Basis(Vector3.UP, PI if top.z > 0.0 and absf(top.z) > _type.length * 0.45 else 0.0), top + Vector3.UP * size * 1.1)
		Bones.skull(solid, size * 2.5, Bones.OLD_BONE, 0.6)
		solid.place = before
		return
	solid.use(Surface.WOOD, _paint.rail)
	solid.lathe(top - Vector3.UP * 0.01, PackedVector2Array([Vector2(size * 0.95, 0.0), Vector2(size * 0.95, size * 0.25), Vector2(size * 0.45, size * 0.4), Vector2(size * 0.85, size * 0.9),
			Vector2(size * 0.8, size * 1.4), Vector2(size * 0.4, size * 1.75), Vector2(0.0, size * 1.85)]), 12)


## Points along the ship, closer together towards the bow if `ease` is above 1.
static func _stations(from: float, to: float, count: int, bunched := 1.0) -> PackedFloat32Array:
	var stations := PackedFloat32Array()
	for i in count + 1:
		stations.append(lerpf(from, to, 1.0 - pow(1.0 - float(i) / count, bunched)))
	return stations


## A strip of planking between two heights, which are functions of how far along you are.
func _strip(stations: PackedFloat32Array, top: Callable, bottom: Callable, rows: int) -> void:
	var lines: Array[PackedVector3Array] = []
	for i in rows + 1:
		var line := PackedVector3Array()
		for t in stations:
			line.append(_shape.side(t, lerpf(top.call(t), bottom.call(t), float(i) / rows)))
		lines.append(line)
	_half.sheet(lines)


## A square bar between two points. Its depth goes towards `out`.
static func _bar(model: MeshMaker, from: Vector3, to: Vector3, size: Vector2, out: Vector3) -> void:
	var up := (to - from).normalized()
	var deep := out.slide(up).normalized()
	var before := model.place
	model.place = before * Transform3D(Basis(up.cross(deep), up, deep), (from + to) * 0.5)
	model.box(Vector3.ZERO, Vector3(size.x, from.distance_to(to), size.y), 0.012)
	model.place = before


## A shaped strip of wood running along the hull at a height. The outline goes over the top
## from the inside to the outside: x is how far out, y is how far up.
func _moulding(stations: PackedFloat32Array, height: Callable, outline: Array[Vector2]) -> void:
	var lines: Array[PackedVector3Array] = []
	for corner in outline:
		lines.append(PackedVector3Array())
	for t in stations:
		var y: float = height.call(t)
		var spot := _shape.side(t, y)
		var out := _shape.out(t, y)
		for i in outline.size():
			lines[i].append(spot + out * outline[i].x + Vector3.UP * outline[i].y)
	_half.sheet(lines)


## Rows right across the back of the ship at some heights.
func _across(heights: Array[float]) -> Array[PackedVector3Array]:
	var rows: Array[PackedVector3Array] = []
	for y in heights:
		var row := PackedVector3Array()
		for j in 9:
			row.append(_on_stern(j / 4.0 - 1.0, y))
		rows.append(row)
	return rows


## A spot on the back of the ship, which bulges a little. `u` goes from -1 on the left to 1.
func _on_stern(u: float, y: float) -> Vector3:
	var corner := _shape.side(0.0, y)
	return Vector3(corner.x * u, y, corner.z + _type.beam * 0.04 * (1.0 - u * u))


## The inside of the wall round the deck.
func _inside(t: float, y: float) -> Vector3:
	var spot := _shape.side(t, y) - _shape.out(t, y) * ShipShape.RAIL_WIDTH
	return Vector3(maxf(spot.x, 0.0), y, spot.z)


## For drawing something on the right-hand side: +Z points out from the hull.
func _on_side(t: float, y: float) -> Transform3D:
	var out := _shape.out(t, y)
	return Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), _shape.side(t, y))


func _raised(t: float) -> float:
	return _shape.deck_y(t) + _type.stern_deck_height


## How far above the deck the gunports start.
func _sill() -> float:
	return 0.36 * _shape.gun_size()


static func _sized(size: float) -> Transform2D:
	return Transform2D(0.0, Vector2.ONE * size, 0.0, Vector2.ZERO)


static func _same(radius: float, count: int) -> PackedFloat32Array:
	var radii := PackedFloat32Array()
	radii.resize(count)
	radii.fill(radius)
	return radii


static func _curve(from: Vector3, bend: Vector3, to: Vector3, t: float) -> Vector3:
	return from.lerp(bend, t).lerp(bend.lerp(to, t), t)
