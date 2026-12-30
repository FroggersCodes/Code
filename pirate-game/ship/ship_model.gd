@tool
class_name ShipModel
extends Node3D
## Builds a ship out of triangles using the numbers in a ShipType, so one script makes
## every ship. The bow points along -Z, which is "forward" in Godot.

const EYE_HEIGHT := 1.7
const RAIL_HEIGHT := 0.75
const RAIL_WIDTH := 0.16
const STERN_DECK := 0.32 # share of the ship's length taken up by the raised back deck
const STAIR_WIDTH := 1.1

const FLAG := Color("17191d")
const ROPE := Color("33271d")
const IRON := Color("2b2e33")

## Where your eyes are when you stand at the wheel. build() works out all of these.
var eye := Vector3.ZERO
## Where the cannonballs come out on the right-hand side. The left side is a mirror image.
var muzzles: Array[Vector3] = []
## Places on deck for the crew to stand.
var crew_spots: Array[Vector3] = []
var lantern := Vector3.ZERO
## Where the gangplank meets the deck.
var gangway := Vector3.ZERO

var _wood := Color("7a5030")
var _dark_wood := Color("4a301e")
var _deck_wood := Color("a07a4c")
var _trim := Color("cf9a38")
var _lamp := Color("ffdc8c")

var _type: ShipType
var _haunted := false
var _shape: LowPoly
var _sails: Array[MeshInstance3D] = []
var _wheel: MeshInstance3D
var _flag: Node3D
var _flag_color := Color.BLACK
var _posts: Array[Vector3] = [] # x, z, radius of things you can't walk through


## Throws away the old model and builds a new one. `guns` is the number on each side.
func build(type: ShipType, paint: Color, cloth: Color, guns: int, haunted := false, flag := Color.BLACK) -> void:
	for child in get_children():
		child.free()
	_sails.clear()
	_posts.clear()
	muzzles.clear()
	crew_spots.clear()
	_type = type
	_haunted = haunted
	_flag_color = flag
	if haunted:
		_wood = Color("4b4a42")
		_dark_wood = Color("2a2c2a")
		_deck_wood = Color("6a675a")
		_trim = Color("8f9a86")
		_lamp = Color("5dffb0")
	# The wheel is right of centre so the mast doesn't hide what you're steering at.
	eye = Vector3(type.beam * 0.19, _deck_y(0.13) + type.stern_deck_height + EYE_HEIGHT, _z(0.13, 0.0))

	gangway = Vector3(_half_width(0.37), _deck_y(0.37), _z(0.37, 0.0))
	_shape = LowPoly.new(3)
	_add_hull_section(0.0, STERN_DECK, 5, type.stern_deck_height, paint)
	_add_hull_section(STERN_DECK, 1.0, 14, 0.0, paint)
	_add_stern(paint)
	_add_step()
	_add_bow()
	_add_masts(cloth)
	for i in guns:
		_add_cannon(lerpf(STERN_DECK + 0.12, 0.82, (i + 0.5) / guns))
	_add_clutter()
	var wheel_center := eye + Vector3(0.0, -0.78, -1.15)
	_shape.box(wheel_center + Vector3(0.0, -0.45, -0.22), Vector3(0.2, 0.95, 0.24), _dark_wood)
	_posts.append(Vector3(wheel_center.x, wheel_center.z, 0.35))
	_shape.add_to(self, "Hull")
	_add_wheel(wheel_center)


## Lets out the sails. 0 is rolled up, 1 is full.
func set_sails(amount: float) -> void:
	for sail in _sails:
		sail.scale = Vector3(1.0, lerpf(0.1, 1.0, amount), lerpf(0.35, 1.0, amount))


## Turns the wheel. -1 is hard left, 1 is hard right.
func set_wheel(amount: float) -> void:
	if _wheel:
		_wheel.rotation.z = -amount * deg_to_rad(150.0)


## Points the flag away from the wind. The direction is in the world, not the ship.
func set_wind(wind: Vector2) -> void:
	if _flag and is_inside_tree():
		_flag.global_rotation = Vector3(0.0, atan2(-wind.x, -wind.y), 0.0)


# --- Walking on deck ------------------------------------------------------------------
# These all use the ship's own space, where the deck never moves.

## The height of the deck under a point.
func floor_at(point: Vector3) -> float:
	var t := 0.5 - point.z / _type.length
	if t < STERN_DECK:
		return _deck_y(t) + _type.stern_deck_height
	var stairs := _stairs()
	if stairs.has_point(Vector2(point.x, point.z)):
		return _deck_y(t) + _type.stern_deck_height * (point.z - stairs.position.y) / stairs.size.y
	return _deck_y(t)


## Moves a point back inside the rails and out of masts and cannons.
func keep_on_deck(point: Vector3, radius: float) -> Vector3:
	for post in _posts:
		var away := Vector2(point.x - post.x, point.z - post.y)
		var gap := post.z + radius
		if away.length() < gap:
			away = away.normalized() * gap if away.length() > 0.001 else Vector2(0.0, gap)
			point.x = post.x + away.x
			point.z = post.y + away.y
	point.z = clampf(point.z, _z(0.92, 0.0), _z(0.03, 0.0))
	var room := _half_width(0.5 - point.z / _type.length) - RAIL_WIDTH - radius
	point.x = clampf(point.x, -room, room)
	return point


## True if a point is over the deck rather than over the sea.
func is_over_deck(point: Vector3) -> bool:
	var t := 0.5 - point.z / _type.length
	return t > 0.0 and t < 1.0 and absf(point.x) < _half_width(t)


## The steps up to the back deck, seen from above.
func _stairs() -> Rect2:
	var run := _type.stern_deck_height * 1.25
	var left := -_half_width(STERN_DECK) + RAIL_WIDTH
	return Rect2(left, _z(STERN_DECK, 0.0) - run, STAIR_WIDTH, run)


# --- The hull -------------------------------------------------------------------------
# t is how far along the ship we are: 0 at the stern, 1 at the bow.

func _half_width(t: float) -> float:
	var stern := lerpf(0.76, 1.0, smoothstep(0.0, 0.45, t))
	var bow := 1.0 - pow(clampf((t - 0.5) / 0.5, 0.0, 1.0), 2.3)
	return _type.beam * 0.5 * stern * bow


func _deck_y(t: float) -> float:
	return _type.deck_height + _type.length * 0.05 * pow(clampf((t - 0.5) / 0.5, 0.0, 1.0), 2.0)


## The bow leans forward, so higher points sit further ahead.
func _z(t: float, y: float) -> float:
	var lean := _type.length * 0.07 * pow(t, 4.0) * maxf(y, 0.0) / _type.deck_height
	return _type.length * (0.5 - t) - lean


## One slice through the right-hand side of the hull, from the rail down to the keel,
## followed by the inside edge of the rail and the edge of the deck.
func _rib(t: float, lift: float) -> Array[Vector3]:
	var w := _half_width(t)
	var deck := _deck_y(t) + lift
	var draft := _type.draft() * (1.0 - 0.7 * pow(clampf((t - 0.6) / 0.4, 0.0, 1.0), 2.0))
	var inside := maxf(w + 0.08 - RAIL_WIDTH, 0.0)
	# The rail curves up towards the back, and the hull narrows there near the water.
	var rail := deck + RAIL_HEIGHT + 0.55 * pow(clampf(1.0 - t / STERN_DECK, 0.0, 1.0), 2.0)
	var tuck := smoothstep(0.0, 0.4, t)
	var rib: Array[Vector3] = [
		Vector3(w + 0.08, rail, 0.0),
		Vector3(w + 0.04, deck, 0.0),
		Vector3(w + 0.03, deck - 0.18, 0.0),
		Vector3(w * lerpf(0.68, 0.95, tuck), 0.15, 0.0),
		Vector3(w * lerpf(0.4, 0.62, tuck), -draft * 0.65, 0.0),
		Vector3(0.0, -draft, 0.0),
		Vector3(inside, rail, 0.0),
		Vector3(inside, deck, 0.0),
	]
	for i in rib.size():
		rib[i].z = _z(t, rib[i].y)
	return rib


func _add_hull_section(start: float, end: float, steps: int, lift: float, paint: Color) -> void:
	var bands: Array[Color] = [paint, _trim, paint, _dark_wood, _dark_wood]
	for i in steps:
		var a := _rib(lerpf(start, end, float(i) / steps), lift)
		var b := _rib(lerpf(start, end, float(i + 1) / steps), lift)
		for side: float in [-1.0, 1.0]:
			var flip := Vector3(side, 1.0, 1.0)
			var out := Vector3(side, 0.0, 0.0)
			for row in bands.size():
				var planks := LowPoly.PLANKS_Y if bands[row] != _trim else LowPoly.NO_PLANKS
				_shape.quad(a[row] * flip, a[row + 1] * flip, b[row + 1] * flip, b[row] * flip, bands[row], out, planks)
			_shape.quad(a[0] * flip, a[6] * flip, b[6] * flip, b[0] * flip, _trim, Vector3.UP)
			_shape.quad(a[6] * flip, a[7] * flip, b[7] * flip, b[6] * flip, paint.darkened(0.12), -out, LowPoly.PLANKS_Y)
		var mirror := Vector3(-1.0, 1.0, 1.0)
		_shape.quad(a[7], a[7] * mirror, b[7] * mirror, b[7], _deck_wood, Vector3.UP, LowPoly.PLANKS_X)


## The flat back of the ship.
func _add_stern(paint: Color) -> void:
	var rib := _rib(0.0, _type.stern_deck_height)
	var mirror := Vector3(-1.0, 1.0, 1.0)
	var bands: Array[Color] = [paint, _trim, paint, _dark_wood, _dark_wood]
	for row in bands.size():
		var planks := LowPoly.PLANKS_Y if bands[row] != _trim else LowPoly.NO_PLANKS
		_shape.quad(rib[row], rib[row] * mirror, rib[row + 1] * mirror, rib[row + 1], bands[row], Vector3.BACK, planks)
	var forward := Vector3(0.0, 0.0, -RAIL_WIDTH)
	_shape.quad(rib[6] + forward, rib[6] * mirror + forward, rib[7] * mirror + forward, rib[7] + forward,
			paint.darkened(0.12), Vector3.FORWARD, LowPoly.PLANKS_Y)
	_shape.quad(rib[0], rib[0] * mirror, rib[0] * mirror + forward, rib[0] + forward, _trim, Vector3.UP)

	# Cabin windows, a lantern and the rudder.
	for i in 3:
		var window := Vector3((i - 1) * _type.beam * 0.19, rib[2].y - 0.42, rib[2].z)
		_shape.box(window, Vector3(_type.beam * 0.14, 0.56, 0.08), _trim)
		_shape.glow = 1.0
		_shape.box(window, Vector3(_type.beam * 0.14 - 0.12, 0.44, 0.14), _lamp)
		_shape.glow = 0.0
	var post := Vector3(0.0, rib[0].y, rib[0].z - RAIL_WIDTH * 0.5)
	lantern = post + Vector3.UP * 0.8
	_shape.spar(post, post + Vector3.UP * 0.6, 0.04, 0.04, _dark_wood, 6)
	_shape.glow = 1.0
	_shape.box(lantern, Vector3(0.3, 0.42, 0.3), _lamp)
	_shape.glow = 0.0
	_shape.box(post + Vector3.UP * 1.05, Vector3(0.38, 0.08, 0.38), _dark_wood)
	_shape.box(Vector3(0.0, 0.1, rib[2].z + 0.25), Vector3(0.14, _type.deck_height * 1.7, 0.5), _dark_wood)


## The wall, railing and stairs where the raised back deck drops to the main deck.
func _add_step() -> void:
	var low := _rib(STERN_DECK, 0.0)
	var high := _rib(STERN_DECK, _type.stern_deck_height)
	var mirror := Vector3(-1.0, 1.0, 1.0)
	_shape.quad(high[7], high[7] * mirror, low[7] * mirror, low[7], _wood, Vector3.FORWARD, LowPoly.PLANKS_Y)
	for side: float in [-1.0, 1.0]:
		var flip := Vector3(side, 1.0, 1.0)
		_shape.quad(high[0] * flip, high[6] * flip, low[6] * flip, low[0] * flip, _trim, Vector3.FORWARD)
		# Close the sliver between the raised back part and the lower front part.
		for row in 3:
			_shape.quad(high[row] * flip, high[row + 1] * flip, low[row + 1] * flip, low[row] * flip, _dark_wood, Vector3.FORWARD)

	var stairs := _stairs()
	var steps := ceili(_type.stern_deck_height / 0.24)
	for i in steps:
		var top := low[7].y + _type.stern_deck_height * (i + 0.5) / steps
		var tread := stairs.size.y / steps
		_shape.box(Vector3(stairs.get_center().x, top - 0.04, stairs.position.y + tread * (i + 0.5)),
				Vector3(STAIR_WIDTH, 0.08, tread + 0.04), _deck_wood)
	for x: float in [stairs.position.x + 0.03, stairs.end.x]:
		_shape.quad(Vector3(x, low[7].y, stairs.position.y), Vector3(x, low[7].y + 0.12, stairs.position.y),
				Vector3(x, high[7].y, stairs.end.y), Vector3(x, high[7].y - 0.3, stairs.end.y), _wood, Vector3.RIGHT)

	var left := Vector3(stairs.end.x, high[7].y, high[7].z)
	_shape.spar(left + Vector3.UP * RAIL_HEIGHT, high[7] + Vector3.UP * RAIL_HEIGHT, 0.07, 0.07, _trim, 6)
	var posts := maxi(2, int((high[7].x - left.x) / 0.5))
	for i in posts:
		var foot := left.lerp(high[7], float(i) / posts)
		_shape.spar(foot, foot + Vector3.UP * RAIL_HEIGHT, 0.04, 0.04, _wood, 6)


func _add_bow() -> void:
	var rib := _rib(1.0, 0.0)
	_shape.spar(rib[5], rib[0] + Vector3(-0.08, 0.1, 0.0), 0.14, 0.16, _dark_wood, 6)
	_shape.spar(_bowsprit(0.0), _bowsprit(1.0), 0.16, 0.07, _wood)
	if _haunted:
		_add_skull(rib[1] + Vector3(-0.04, 0.0, -0.4), _type.beam * 0.2)


## The pole sticking out over the bow. 0 is its base, 1 is its tip.
func _bowsprit(t: float) -> Vector3:
	var base := Vector3(0.0, _deck_y(0.94) + 0.35, _z(0.94, _deck_y(0.94)))
	return base + Vector3(0.0, _type.length * 0.075, -_type.length * 0.24) * t


## A skull that looks forwards.
func _add_skull(center: Vector3, size: float) -> void:
	const BONE := Color("dcd8c0")
	_shape.ball(center, Vector3(1.0, 1.05, 1.1) * size, BONE, 8)
	_shape.box(center + Vector3(0.0, -0.45, -0.2) * size, Vector3(0.62, 0.4, 0.6) * size, BONE)
	_shape.glow = 1.0
	for side: float in [-1.0, 1.0]:
		_shape.box(center + Vector3(0.22 * side, -0.02, -0.46) * size, Vector3(0.24, 0.26, 0.2) * size, _lamp)
	_shape.glow = 0.0


func _add_cannon(t: float) -> void:
	var deck := _deck_y(t)
	var x := _half_width(t)
	var z := _z(t, 0.0)
	muzzles.append(Vector3(x + 0.55, deck + 0.93, z))
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side, 1.0, 1.0)
		_shape.box(Vector3(x - 0.65, deck + 0.42, z) * at, Vector3(0.95, 0.42, 0.42), _wood)
		for wheel: Vector2 in [Vector2(-0.3, -0.26), Vector2(-0.3, 0.26), Vector2(0.3, -0.26), Vector2(0.3, 0.26)]:
			_shape.box(Vector3(x - 0.65 + wheel.x, deck + 0.13, z + wheel.y) * at, Vector3(0.26, 0.26, 0.1), _dark_wood)
		_shape.spar(Vector3(x - 1.2, deck + 0.78, z) * at, Vector3(x + 0.45, deck + 0.93, z) * at, 0.19, 0.12, IRON, 8)
		_shape.spar(Vector3(x + 0.4, deck + 0.926, z) * at, Vector3(x + 0.55, deck + 0.94, z) * at, 0.16, 0.16, IRON, 8)
		_posts.append(Vector3((x - 0.7) * side, z, 0.42))


## A hatch, barrels and rope, so the deck looks used.
func _add_clutter() -> void:
	var t := 0.5 if _type.masts > 1 else 0.44
	var hatch := Vector3(0.0, _deck_y(t) + 0.05, _z(t, 0.0) - (0.9 if _type.masts > 1 else 0.0))
	_shape.box(hatch, Vector3(_type.beam * 0.26, 0.14, _type.beam * 0.26), _wood)
	for i in 4:
		_shape.box(hatch + Vector3((i - 1.5) * _type.beam * 0.055, 0.08, 0.0), Vector3(0.05, 0.04, _type.beam * 0.24), _dark_wood)
	for offset: Vector2 in [Vector2(0.0, 0.0), Vector2(0.55, 0.12)]:
		var foot := Vector3(-_type.beam * 0.12 + offset.x, _deck_y(0.86), _z(0.86, 0.0) + offset.y)
		_add_barrel(foot)
		_posts.append(Vector3(foot.x, foot.z, 0.28))
	crew_spots.append(Vector3(_type.beam * 0.2, 0.0, _z(0.7, 0.0)))
	crew_spots.append(Vector3(-_type.beam * 0.22, 0.0, _z(0.5, 0.0)))
	crew_spots.append(Vector3(_type.beam * 0.24, 0.0, _z(0.4, 0.0)))
	crew_spots.append(Vector3(0.0, 0.0, _z(0.9, 0.0)))
	for i in crew_spots.size():
		crew_spots[i] = keep_on_deck(crew_spots[i], 0.3)
		crew_spots[i].y = floor_at(crew_spots[i])


func _add_barrel(foot: Vector3) -> void:
	_shape.spar(foot, foot + Vector3.UP * 0.38, 0.22, 0.27, _wood, 8)
	_shape.spar(foot + Vector3.UP * 0.38, foot + Vector3.UP * 0.76, 0.27, 0.22, _wood, 8)
	for y: float in [0.16, 0.6]:
		_shape.spar(foot + Vector3.UP * y, foot + Vector3.UP * (y + 0.06), 0.27, 0.27, IRON, 8)


# --- Masts and sails ------------------------------------------------------------------

func _add_masts(cloth: Color) -> void:
	var layouts: Array[Array] = [[0.56], [0.46, 0.74], [0.42, 0.62, 0.82]]
	var places: Array = layouts[_type.masts - 1]
	for i in places.size():
		var t: float = places[i]
		var foot := Vector3(0.0, _deck_y(t), _z(t, 0.0))
		# The front mast is a little shorter than the others.
		var height := _type.mast_height * (0.9 if i > 0 and i == places.size() - 1 else 1.0)
		var top := foot + Vector3.UP * height
		_shape.spar(foot, top, 0.015 * _type.mast_height, 0.008 * _type.mast_height, _wood)
		_posts.append(Vector3(foot.x, foot.z, 0.015 * _type.mast_height + 0.05))

		# Sails start above eye level so you can see the sea underneath them.
		var bottom_y := eye.y + 1.25
		var cloth_height := top.y - 0.9 - bottom_y
		_add_sail(Vector3(0.0, bottom_y + cloth_height * 0.57, foot.z), _type.beam * 1.55, _type.beam * 1.75, cloth_height * 0.57, cloth)
		_add_sail(Vector3(0.0, top.y - 0.9, foot.z), _type.beam * 1.15, _type.beam * 1.45, cloth_height * 0.38, cloth)

		for side: float in [-1.0, 1.0]:
			for step in 3:
				var rail := _rib(clampf(t - 0.02 - step * 0.035, 0.0, 1.0), 0.0)[0]
				_shape.spar(Vector3(rail.x * side, rail.y, rail.z), foot + Vector3.UP * height * 0.86, 0.025, 0.02, ROPE, 4)
		if i == 0:
			_add_flag(top)
		if i == places.size() - 1:
			_shape.spar(_bowsprit(0.95), foot + Vector3.UP * height * 0.92, 0.025, 0.02, ROPE, 4)


func _add_sail(top: Vector3, top_width: float, bottom_width: float, height: float, cloth: Color) -> void:
	var yard := top + Vector3(0.0, 0.05, -0.25)
	var reach := Vector3(top_width * 0.54, 0.0, 0.0)
	_shape.spar(yard - reach, yard, 0.05, 0.1, _wood, 6)
	_shape.spar(yard, yard + reach, 0.1, 0.05, _wood, 6)

	const ACROSS := 8
	const DOWN := 6
	var points: Array[Vector3] = []
	for y in DOWN + 1:
		for x in ACROSS + 1:
			var u := float(x) / ACROSS
			var v := float(y) / DOWN
			var belly := sin(u * PI) * sin(pow(v, 0.75) * PI * 0.86) * height * 0.24
			var arch := sin(u * PI) * v * v * height * 0.12
			points.append(Vector3((u - 0.5) * lerpf(top_width, bottom_width, v), arch - v * height, -belly))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0)
	surface.set_color(cloth.darkened(0.2)) # full sun brightens it back up
	for y in DOWN:
		for x in ACROSS:
			# Skeleton ships have holes in their sails, mostly near the bottom.
			if _haunted and _shape.random.randf() < 0.5 * float(y) / DOWN:
				continue
			var i := y * (ACROSS + 1) + x
			for corner: int in [i, i + 1, i + ACROSS + 1, i + 1, i + ACROSS + 2, i + ACROSS + 1]:
				surface.set_uv(Vector2(points[corner].x * 6.0 / bottom_width, 0.12))
				surface.set_uv2(Vector2(0.06 * points[corner].z / -height, 0.0))
				surface.add_vertex(points[corner])
	surface.generate_normals()
	var sail := MeshInstance3D.new()
	sail.name = "Sail"
	sail.mesh = surface.commit()
	sail.material_override = LowPoly.PAINT
	sail.position = yard
	add_child(sail, true)
	_sails.append(sail)


func _add_flag(top: Vector3) -> void:
	var length := _type.mast_height * 0.18
	var cloth := LowPoly.new()
	const PARTS := 4
	for i in PARTS:
		var a := float(i) / PARTS
		var b := float(i + 1) / PARTS
		# The free end flutters the most.
		cloth.sway = length * 0.12 * b
		cloth.quad(Vector3(0.0, -length * 0.1 * a, -length * a), Vector3(0.0, -length * 0.1 * b, -length * b),
				Vector3(0.0, -length * (0.55 - 0.05 * b), -length * b), Vector3(0.0, -length * (0.55 - 0.05 * a), -length * a),
				FLAG if _flag_color == Color.BLACK else _flag_color if i % 2 == 0 else Color("efe8d4"), Vector3.RIGHT)
	for side: float in [-1.0, 1.0] if _flag_color == Color.BLACK else []: # skull and crossbones
		var x := 0.02 * side
		var middle := Vector3(x, -length * 0.27, -length * 0.45)
		cloth.sway = length * 0.06
		cloth.box(middle, Vector3(0.01, length * 0.2, length * 0.2), Color("e9e4d0"))
		cloth.box(middle - Vector3(0.0, length * 0.13, 0.0), Vector3(0.01, length * 0.08, length * 0.12), Color("e9e4d0"))
	_flag = cloth.add_to(self, "Flag")
	_flag.position = top


func _add_wheel(center: Vector3) -> void:
	var wheel := LowPoly.new()
	for i in 8:
		var angle := TAU * i / 8.0 + PI / 2.0
		var out := Vector3(cos(angle), sin(angle), 0.0)
		# One gold handle points straight up when the ship is steering straight.
		wheel.spar(Vector3.ZERO, out * 0.45, 0.025, 0.025, _wood, 6)
		wheel.spar(out * 0.45, out * 0.62, 0.03, 0.036, _trim if i == 0 else _wood, 6)
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		wheel.spar(Vector3(cos(a), sin(a), 0.0) * 0.45, Vector3(cos(b), sin(b), 0.0) * 0.45, 0.04, 0.04, _dark_wood, 6)
	wheel.box(Vector3.ZERO, Vector3(0.17, 0.17, 0.12), _trim)
	_wheel = wheel.add_to(self, "Wheel")
	_wheel.position = center
