@tool
class_name ShipModel
extends Node3D
## Builds a ship out of triangles using the numbers in a ShipType, so one script makes
## all three ships. The bow points along -Z, which is "forward" in Godot.

enum Planks { NONE, DECK, SIDE }

const PLANK_SHADER := preload("res://ship/planks.gdshader")

const WOOD := Color("7a5030")
const DARK_WOOD := Color("4a301e")
const DECK_WOOD := Color("a07a4c")
const TRIM := Color("cf9a38")
const ROPE := Color("33271d")
const FLAG := Color("17191d")
const LAMP := Color("ffdc8c")

const EYE_HEIGHT := 1.7
const RAIL_HEIGHT := 0.75
const RAIL_WIDTH := 0.16
const STERN_DECK := 0.32 # share of the ship's length taken up by the raised back deck
const PLANK_WIDTH := 0.34

## Where your eyes are when you stand at the wheel. build() works this out.
var eye := Vector3.ZERO

var _type: ShipType
var _surface: SurfaceTool
var _sails: Array[MeshInstance3D] = []
var _wheel: MeshInstance3D


## Throws away the old model and builds a new one.
func build(type: ShipType, paint: Color, cloth: Color) -> void:
	for child in get_children():
		child.free()
	_sails.clear()
	_type = type
	# The wheel is right of centre so the mast doesn't hide what you're steering at.
	eye = Vector3(type.beam * 0.19, _deck_y(0.13) + type.stern_deck_height + EYE_HEIGHT, _z(0.13, 0.0))

	_surface = _new_surface()
	_add_hull_section(0.0, STERN_DECK, 5, type.stern_deck_height, paint)
	_add_hull_section(STERN_DECK, 1.0, 14, 0.0, paint)
	_add_stern(paint)
	_add_step()
	_add_bow()
	_add_masts(cloth)
	var wheel_center := eye + Vector3(0.0, -0.78, -1.15)
	_box(wheel_center + Vector3(0.0, -0.45, -0.22), Vector3(0.2, 0.95, 0.24), DARK_WOOD)
	_add_part("Hull", _surface, PLANK_WIDTH, 0.35)
	_add_wheel(wheel_center)


## Lets out the sails. 0 is rolled up, 1 is full.
func set_sails(amount: float) -> void:
	for sail in _sails:
		sail.scale = Vector3(1.0, lerpf(0.1, 1.0, amount), lerpf(0.35, 1.0, amount))


## Turns the wheel. -1 is hard left, 1 is hard right.
func set_wheel(amount: float) -> void:
	if _wheel:
		_wheel.rotation.z = -amount * deg_to_rad(150.0)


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
	var draft := _type.deck_height * 0.9 * (1.0 - 0.7 * pow(clampf((t - 0.6) / 0.4, 0.0, 1.0), 2.0))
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
	var bands: Array[Color] = [paint, TRIM, paint, DARK_WOOD, DARK_WOOD]
	for i in steps:
		var a := _rib(lerpf(start, end, float(i) / steps), lift)
		var b := _rib(lerpf(start, end, float(i + 1) / steps), lift)
		for side: float in [-1.0, 1.0]:
			var flip := Vector3(side, 1.0, 1.0)
			var out := Vector3(side, 0.0, 0.0)
			for row in bands.size():
				var planks := Planks.SIDE if bands[row] != TRIM else Planks.NONE
				_quad(a[row] * flip, a[row + 1] * flip, b[row + 1] * flip, b[row] * flip, bands[row], out, planks)
			_quad(a[0] * flip, a[6] * flip, b[6] * flip, b[0] * flip, TRIM, Vector3.UP)
			_quad(a[6] * flip, a[7] * flip, b[7] * flip, b[6] * flip, paint.darkened(0.12), -out, Planks.SIDE)
		var mirror := Vector3(-1.0, 1.0, 1.0)
		_quad(a[7], a[7] * mirror, b[7] * mirror, b[7], DECK_WOOD, Vector3.UP, Planks.DECK)


## The flat back of the ship.
func _add_stern(paint: Color) -> void:
	var rib := _rib(0.0, _type.stern_deck_height)
	var mirror := Vector3(-1.0, 1.0, 1.0)
	var bands: Array[Color] = [paint, TRIM, paint, DARK_WOOD, DARK_WOOD]
	for row in bands.size():
		var planks := Planks.SIDE if bands[row] != TRIM else Planks.NONE
		_quad(rib[row], rib[row] * mirror, rib[row + 1] * mirror, rib[row + 1], bands[row], Vector3.BACK, planks)
	var forward := Vector3(0.0, 0.0, -RAIL_WIDTH)
	_quad(rib[6] + forward, rib[6] * mirror + forward, rib[7] * mirror + forward, rib[7] + forward,
			paint.darkened(0.12), Vector3.FORWARD, Planks.SIDE)
	_quad(rib[0], rib[0] * mirror, rib[0] * mirror + forward, rib[0] + forward, TRIM, Vector3.UP)

	# Cabin windows, a lantern and the rudder.
	for i in 3:
		var window := Vector3((i - 1) * _type.beam * 0.19, rib[2].y - 0.42, rib[2].z)
		_box(window, Vector3(_type.beam * 0.14, 0.56, 0.08), TRIM)
		_box(window, Vector3(_type.beam * 0.14 - 0.12, 0.44, 0.14), LAMP)
	var post := Vector3(0.0, rib[0].y, rib[0].z - RAIL_WIDTH * 0.5)
	_spar(post, post + Vector3.UP * 0.6, 0.04, 0.04, DARK_WOOD, 6)
	_box(post + Vector3.UP * 0.8, Vector3(0.3, 0.42, 0.3), LAMP)
	_box(post + Vector3.UP * 1.05, Vector3(0.38, 0.08, 0.38), DARK_WOOD)
	_box(Vector3(0.0, 0.1, rib[2].z + 0.25), Vector3(0.14, _type.deck_height * 1.7, 0.5), DARK_WOOD)


## The wall and railing where the raised back deck drops to the main deck.
func _add_step() -> void:
	var low := _rib(STERN_DECK, 0.0)
	var high := _rib(STERN_DECK, _type.stern_deck_height)
	var mirror := Vector3(-1.0, 1.0, 1.0)
	_quad(high[7], high[7] * mirror, low[7] * mirror, low[7], WOOD, Vector3.FORWARD, Planks.SIDE)
	for side: float in [-1.0, 1.0]:
		var flip := Vector3(side, 1.0, 1.0)
		_quad(high[0] * flip, high[6] * flip, low[6] * flip, low[0] * flip, TRIM, Vector3.FORWARD)
		# Close the sliver between the raised back part and the lower front part.
		for row in 3:
			_quad(high[row] * flip, high[row + 1] * flip, low[row + 1] * flip, low[row] * flip, DARK_WOOD, Vector3.FORWARD)
	var top := high[7] + Vector3(0.0, RAIL_HEIGHT, 0.0)
	_spar(top * mirror, top, 0.07, 0.07, TRIM, 6)
	var posts := int(high[7].x * 2.0 / 0.55)
	for i in range(1, posts):
		var foot := Vector3(lerpf(-high[7].x, high[7].x, float(i) / posts), high[7].y, high[7].z)
		_spar(foot, foot + Vector3.UP * RAIL_HEIGHT, 0.04, 0.04, WOOD, 6)


func _add_bow() -> void:
	var rib := _rib(1.0, 0.0)
	_spar(rib[5], rib[0] + Vector3(-0.08, 0.1, 0.0), 0.14, 0.16, DARK_WOOD, 6)
	_spar(_bowsprit(0.0), _bowsprit(1.0), 0.16, 0.07, WOOD)


## The pole sticking out over the bow. 0 is its base, 1 is its tip.
func _bowsprit(t: float) -> Vector3:
	var base := Vector3(0.0, _deck_y(0.94) + 0.35, _z(0.94, _deck_y(0.94)))
	return base + Vector3(0.0, _type.length * 0.075, -_type.length * 0.24) * t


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
		_spar(foot, top, 0.015 * _type.mast_height, 0.008 * _type.mast_height, WOOD)

		# Sails start above eye level so you can see the sea underneath them.
		var bottom_y := eye.y + 1.25
		var cloth_height := top.y - 0.9 - bottom_y
		_add_sail(Vector3(0.0, bottom_y + cloth_height * 0.57, foot.z), _type.beam * 1.55, _type.beam * 1.75, cloth_height * 0.57, cloth)
		_add_sail(Vector3(0.0, top.y - 0.9, foot.z), _type.beam * 1.15, _type.beam * 1.45, cloth_height * 0.38, cloth)

		for side: float in [-1.0, 1.0]:
			for step in 3:
				var rail := _rib(clampf(t - 0.02 - step * 0.035, 0.0, 1.0), 0.0)[0]
				_spar(Vector3(rail.x * side, rail.y, rail.z), foot + Vector3.UP * height * 0.86, 0.025, 0.02, ROPE, 4)
		if i == 0:
			_add_flag(top)
		if i == places.size() - 1:
			_spar(_bowsprit(0.95), foot + Vector3.UP * height * 0.92, 0.025, 0.02, ROPE, 4)


func _add_sail(top: Vector3, top_width: float, bottom_width: float, height: float, cloth: Color) -> void:
	var yard := top + Vector3(0.0, 0.05, -0.25)
	var reach := Vector3(top_width * 0.54, 0.0, 0.0)
	_spar(yard - reach, yard, 0.05, 0.1, WOOD, 6)
	_spar(yard, yard + reach, 0.1, 0.05, WOOD, 6)

	var across := 8
	var down := 6
	var points: Array[Vector3] = []
	for y in down + 1:
		for x in across + 1:
			var u := float(x) / across
			var v := float(y) / down
			var belly := sin(u * PI) * sin(pow(v, 0.75) * PI * 0.86) * height * 0.24
			var arch := sin(u * PI) * v * v * height * 0.12
			points.append(Vector3((u - 0.5) * lerpf(top_width, bottom_width, v), arch - v * height, -belly))
	var surface := _new_surface()
	surface.set_smooth_group(0)
	surface.set_color(cloth.darkened(0.2)) # full sun brightens it back up
	for y in down:
		for x in across:
			var i := y * (across + 1) + x
			for corner: int in [i, i + 1, i + across + 1, i + 1, i + across + 2, i + across + 1]:
				surface.set_uv(Vector2(points[corner].x + bottom_width, 0.0))
				surface.add_vertex(points[corner])
	surface.generate_normals()
	var sail := _add_part("Sail", surface, bottom_width / 6.0, 0.12)
	sail.position = yard
	_sails.append(sail)


func _add_flag(top: Vector3) -> void:
	var length := _type.mast_height * 0.16
	var drop := Vector3(0.0, -length * 0.55, 0.0)
	var tip := top + Vector3(0.0, -length * 0.2, -length)
	_quad(top, tip, tip + drop * 0.7, top + drop, FLAG, Vector3.RIGHT)


func _add_wheel(center: Vector3) -> void:
	_surface = _new_surface()
	for i in 8:
		var angle := TAU * i / 8.0 + PI / 2.0
		var out := Vector3(cos(angle), sin(angle), 0.0)
		# One gold handle points straight up when the ship is steering straight.
		_spar(Vector3.ZERO, out * 0.45, 0.025, 0.025, WOOD, 6)
		_spar(out * 0.45, out * 0.62, 0.03, 0.036, TRIM if i == 0 else WOOD, 6)
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		_spar(Vector3(cos(a), sin(a), 0.0) * 0.45, Vector3(cos(b), sin(b), 0.0) * 0.45, 0.04, 0.04, DARK_WOOD, 6)
	_box(Vector3.ZERO, Vector3(0.17, 0.17, 0.12), TRIM)
	_wheel = _add_part("Wheel", _surface, PLANK_WIDTH, 0.0)
	_wheel.position = center


# --- Drawing helpers ------------------------------------------------------------------

func _new_surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


func _add_part(part_name: String, surface: SurfaceTool, plank_width: float, gap_strength: float) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = PLANK_SHADER
	material.set_shader_parameter("plank_width", plank_width)
	material.set_shader_parameter("gap_strength", gap_strength)
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = surface.commit()
	part.material_override = material
	add_child(part)
	return part


## Adds a flat four-sided shape that faces roughly towards `out`.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, out: Vector3, planks := Planks.NONE) -> void:
	_triangle(a, b, c, color, out, planks)
	_triangle(a, c, d, color, out, planks)


func _triangle(a: Vector3, b: Vector3, c: Vector3, color: Color, out: Vector3, planks: Planks) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.is_zero_approx():
		return
	var corners: Array[Vector3] = [a, b, c]
	if normal.dot(out) < 0.0:
		normal = -normal
		corners = [a, c, b]
	_surface.set_normal(normal)
	_surface.set_color(color)
	for corner in corners:
		var across := PLANK_WIDTH * 0.5
		if planks == Planks.DECK:
			across = corner.x + _type.beam
		elif planks == Planks.SIDE:
			across = corner.y + _type.length
		_surface.set_uv(Vector2(across, 0.0))
		_surface.add_vertex(corner)


## A pole between two points.
func _spar(from: Vector3, to: Vector3, from_radius: float, to_radius: float, color: Color, sides := 8) -> void:
	var axis := (to - from).normalized()
	var right := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var up := axis.cross(right)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var out_a := right * cos(a) + up * sin(a)
		var out_b := right * cos(b) + up * sin(b)
		_quad(from + out_a * from_radius, to + out_a * to_radius, to + out_b * to_radius, from + out_b * from_radius,
				color, out_a + out_b)


func _box(center: Vector3, size: Vector3, color: Color) -> void:
	var half := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = half[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = half[(axis + 2) % 3]
			var middle := center + out * half[axis]
			_quad(middle - u - v, middle + u - v, middle + u + v, middle - u + v, color, out)
