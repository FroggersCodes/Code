@tool
class_name RiggingMaker
extends RefCounted
## Draws the masts, the yards that sails hang from, and the ropes. It also cuts the sails.

## Everything ShipModel needs to put up one sail.
class Cut:
	var mesh: ArrayMesh
	var roll: ArrayMesh # what it looks like rolled up, for sails that hang from a yard
	var where: Transform3D
	var size: Vector2

var cuts: Array[Cut] = []

var _shape: ShipShape
var _type: ShipType
var _paint: ShipPaint
var _solid: MeshMaker
var _details: MeshMaker


## `lowest` is the height of the bottom edge of the lowest sails.
func _init(shape: ShipShape, paint: ShipPaint, solid: MeshMaker, details: MeshMaker, lowest: float) -> void:
	_shape = shape
	_type = shape.type
	_paint = paint
	_solid = solid
	_details = details
	for i in _type.masts:
		_add_mast(i, lowest)
	_add_bowsprit()


func _add_mast(i: int, lowest: float) -> void:
	var t := _shape.masts()[i]
	var foot := _shape.mast_foot(i)
	var high := _shape.mast_high(i)
	var is_broken := _paint.style == ShipPaint.Style.WRECKED
	var top := foot + Vector3.UP * high
	var thick := 0.0155 * _type.mast_height
	var cloth := top.y - 0.9 - lowest
	var nest := Vector3(foot.x, lowest + cloth * 0.6, foot.z)

	# Two poles, one above the other, held together at the crow's nest.
	_solid.use(Surface.WOOD, _paint.wood)
	_solid.tube(PackedVector3Array([foot - Vector3.UP * 0.2, foot + Vector3.UP * high * 0.3, nest + Vector3.UP * 0.95]), PackedFloat32Array([thick, thick * 0.98, thick * 0.8]), 16)
	var upper := Vector3(0.0, 0.0, -thick * 1.45)
	if not is_broken:
		_solid.tube(PackedVector3Array([nest + upper - Vector3.UP * 0.7, top + upper]), PackedFloat32Array([thick * 0.62, thick * 0.34]), 12)
		_paint.on_trim(_solid).lathe(top + upper - Vector3.UP * 0.02, PackedVector2Array([Vector2(0.03, 0.0), Vector2(thick * 0.7, 0.02), Vector2(thick * 0.7, 0.07), Vector2(0.0, 0.12)]), 12)
	else: # snapped off, with splinters
		for j in 7:
			var angle := TAU * j / 7.0
			_solid.spar(nest + Vector3(cos(angle), 0.0, sin(angle)) * thick * 0.4 + Vector3.UP * 0.8, nest + Vector3(cos(angle), 0.0, sin(angle)) * thick * 0.55 + Vector3.UP * (1.1 + 0.5 * fmod(j * 0.37, 1.0)), thick * 0.32, 0.0, 5)
	_solid.use(Surface.WOOD, _paint.dark).lathe(foot, PackedVector2Array([Vector2(thick * 1.7, 0.0), Vector2(thick * 1.6, 0.1), Vector2(thick * 1.1, 0.16)]), 16)
	_solid.use(Surface.ROPE, Buildings.ROPE)
	for j in int((nest.y - foot.y) / 1.35):
		var y := 1.1 + j * 1.35
		for turn in 3:
			_solid.lathe(foot + Vector3.UP * (y + turn * 0.05), PackedVector2Array([Vector2(thick * 0.95, 0.0), Vector2(thick * 1.14, 0.025), Vector2(thick * 0.92, 0.05)]), 14)
	_solid.use(Surface.IRON, HullMaker.IRON).box(nest + Vector3(0.0, 0.85, upper.z * 0.5), Vector3(thick * 2.6, 0.13, thick * 4.4))

	# The crow's nest.
	var wide := 0.052 * _type.mast_height
	_solid.along = Vector3.UP
	_solid.use(Surface.PLANKS, _paint.wood.lightened(0.05)).lathe(nest, PackedVector2Array([Vector2(thick, -0.06), Vector2(wide * 0.8, 0.0), Vector2(wide * 0.8, 0.0), Vector2(wide, 0.55), Vector2(wide, 0.55), Vector2(wide - 0.05, 0.55),
			Vector2(wide - 0.05, 0.55), Vector2(wide * 0.8 - 0.05, 0.05), Vector2(wide * 0.8 - 0.05, 0.05), Vector2(0.0, 0.05)]), 16)
	_solid.along = Vector3.ZERO
	_solid.use(Surface.IRON, HullMaker.IRON)
	for y: float in [0.08, 0.44]:
		var out := wide * lerpf(0.8, 1.0, y / 0.55)
		_solid.lathe(nest + Vector3.UP * y, PackedVector2Array([Vector2(out, 0.0), Vector2(out + 0.018, 0.0), Vector2(out + 0.024, 0.05), Vector2(out, 0.05)]), 16)

	var yard_z := foot.z + upper.z - thick * 0.62 - 0.12
	var lower := Vector3(0.0, lowest + cloth * 0.57, yard_z)
	_add_square_sail(lower, Vector2(_type.beam * 1.55, _type.beam * 1.75), cloth * 0.57, top, i == 0)
	_add_yard(lower + Vector3.UP * 0.07, _type.beam * 0.85, nest + Vector3.UP * 0.9, t)
	if not is_broken:
		var higher := Vector3(0.0, top.y - 0.9, yard_z)
		_add_square_sail(higher, Vector2(_type.beam * 1.15, _type.beam * 1.45), cloth * 0.38, top, false)
		_add_yard(higher + Vector3.UP * 0.06, _type.beam * 0.65, top + upper - Vector3.UP * 0.1, t)
	_add_shrouds(i, t, nest, thick)
	if is_broken:
		return
	var rope := _details.use(Surface.ROPE, Buildings.ROPE.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		var back := _clear_of_gate(maxf(t - 0.24, 0.02))
		rope.spar(_shape.side(back, _shape.rail_y(back, back < ShipShape.STERN_DECK)) * Vector3(side, 1, 1), top + upper - Vector3.UP * 0.35, 0.018, 0.016, 5)
	if i < _type.masts - 1:
		rope.spar(top + upper - Vector3.UP * 0.4, _shape.mast_foot(i + 1) + Vector3.UP * _shape.mast_high(i + 1) * 0.62, 0.02, 0.02, 5)


## The spar a sail hangs from, with the ropes that hold it up and turn it.
func _add_yard(middle: Vector3, reach: float, held_from: Vector3, t: float) -> void:
	var thick := 0.0085 * _type.mast_height
	_solid.use(Surface.WOOD, _paint.wood)
	_solid.tube(PackedVector3Array([middle - Vector3(reach, 0, 0), middle - Vector3(reach * 0.45, 0, 0), middle + Vector3(reach * 0.45, 0, 0), middle + Vector3(reach, 0, 0)]), PackedFloat32Array([thick * 0.42, thick * 0.95, thick * 0.95, thick * 0.42]), 10)
	_solid.use(Surface.ROPE, Buildings.ROPE)
	for x: float in [-0.12, 0.0, 0.12]:
		_solid.spar(middle + Vector3(x - 0.05, 0, 0), middle + Vector3(x + 0.05, 0, 0), thick * 1.18, thick * 1.18, 10)
	for side: float in [-1.0, 1.0]:
		var end := middle + Vector3(side * reach * 0.94, 0.0, 0.0)
		_details.use(Surface.ROPE, Buildings.ROPE.darkened(0.25))
		_details.spar(end, held_from, 0.014, 0.014, 4)
		var back := _clear_of_gate(maxf(t - 0.3, 0.02))
		_details.spar(end, _shape.side(back, _shape.rail_y(back, back < ShipShape.STERN_DECK)) * Vector3(side, 1, 1), 0.013, 0.013, 4)
		# The rope sailors stand on while they roll up the sail.
		var step := PackedVector3Array()
		for i in 7:
			var u := i / 6.0
			step.append(middle + Vector3(side * reach * lerpf(0.06, 0.92, u), -0.62 * sqrt(sin(clampf(u, 0.02, 0.98) * PI)), 0.1))
		_details.tube(step, HullMaker._same(0.012, 7), 4)


## Nobody wants a rope across the way aboard.
func _clear_of_gate(t: float) -> float:
	var gate := _shape.gate_ends()
	return gate.x - 0.25 / _type.length if t > gate.x - 0.02 and t < gate.y + 0.02 else t


## Ropes from the sides of the ship up to the crow's nest, with rungs so you can climb them. The first mast's are
## between the back deck and the way aboard.
func _add_shrouds(mast: int, t: float, nest: Vector3, thick: float) -> void:
	var count := 4
	var gap := 0.42 / _type.length
	var first := t - 0.012
	if mast == 0:
		var room := _shape.gate_ends().x - ShipShape.STERN_DECK - 0.3 / _type.length
		count = clampi(floori(room / gap) + 1, 3, 4)
		gap = minf(gap, room / count)
		first = _shape.gate_ends().x - 0.15 / _type.length - (room - (count - 1) * gap) * 0.5
	for side: float in [-1.0, 1.0]:
		var feet := PackedVector3Array()
		var heads := PackedVector3Array()
		for i in count:
			var at := first - i * gap
			var rail := _shape.rail_y(at) + 0.16
			var out := _shape.out(at, rail)
			var foot := (_shape.side(at, rail) + out * 0.2) * Vector3(side, 1, 1)
			var head := Vector3(side * thick * 0.8, nest.y - 0.12, nest.z + (1.5 - i) * -0.05)
			feet.append(foot)
			heads.append(head)
			_solid.use(Surface.ROPE, Buildings.ROPE.darkened(0.35)).spar(foot, head, 0.022, 0.02, 5)
			_details.use(Surface.WOOD, _paint.dark)
			for y: float in [0.02, -0.17]: # wooden blocks that pull it tight
				_details.place = Transform3D(Basis(Vector3.UP, atan2(out.x * side, out.z)), foot + Vector3.UP * y)
				_details.spar(Vector3(0.0, 0.0, -0.035), Vector3(0.0, 0.0, 0.035), 0.062, 0.062, 9)
			_details.place = Transform3D.IDENTITY
			var strap := (_shape.side(at, _shape.deck_y(at) - 0.55) + out * 0.03) * Vector3(side, 1, 1)
			_details.use(Surface.IRON, HullMaker.IRON).spar(foot - Vector3.UP * 0.2, strap, 0.016, 0.016, 4)
		var middle := first - (count - 1) * 0.5 * gap
		var shelf := _shape.side(middle, _shape.deck_y(middle) + 0.62)
		var facing := _shape.out(middle, _shape.deck_y(middle))
		_solid.place = Transform3D(Basis(Vector3.UP, atan2(facing.x * side, facing.z)), shelf * Vector3(side, 1, 1))
		_solid.use(Surface.WOOD, _paint.dark).box(Vector3(0.0, 0.0, 0.1), Vector3(gap * _type.length * (count - 1) + 0.24, 0.07, 0.26))
		_solid.place = Transform3D.IDENTITY
		var climb := nest.y - feet[0].y
		_details.use(Surface.ROPE, Buildings.ROPE.darkened(0.15))
		for i in int((climb - 0.7) / 0.38):
			var up := (0.32 + i * 0.38) / climb
			_details.spar(feet[0].lerp(heads[0], up), feet[count - 1].lerp(heads[count - 1], up), 0.0095, 0.0095, 4)


## The pole at the front, the ropes to it, and the three-cornered sails between them.
func _add_bowsprit() -> void:
	var front := _type.masts - 1
	var foot := _shape.mast_foot(front)
	var thick := 0.013 * _type.mast_height
	_solid.use(Surface.WOOD, _paint.wood)
	_solid.tube(PackedVector3Array([_shape.bowsprit(-0.12), _shape.bowsprit(0.5), _shape.bowsprit(1.0)]), PackedFloat32Array([thick, thick * 0.85, thick * 0.45]), 12)
	_solid.use(Surface.ROPE, Buildings.ROPE)
	for i in 5:
		_solid.spar(_shape.bowsprit(0.13 + i * 0.012), _shape.bowsprit(0.141 + i * 0.012), thick * 1.1, thick * 1.1, 12)
	_solid.use(Surface.IRON, HullMaker.IRON).spar(_shape.bowsprit(0.93), _shape.bowsprit(0.96), thick * 0.62, thick * 0.6, 12)
	var stem := Vector3(0.0, _shape.deck_y(1.0) * 0.45, _shape.z(1.0, _shape.deck_y(1.0) * 0.45) - 0.2)
	_details.use(Surface.ROPE, Buildings.ROPE.darkened(0.35)).spar(_shape.bowsprit(0.9), stem, 0.022, 0.022, 5)
	if _paint.style == ShipPaint.Style.WRECKED:
		return
	for i in 1 if _type.masts == 1 else 2:
		var low := _shape.bowsprit(0.95 - i * 0.36)
		var high := foot + Vector3.UP * _shape.mast_high(front) * (0.93 - i * 0.2)
		_solid.use(Surface.ROPE, Buildings.ROPE.darkened(0.35)).spar(low, high, 0.02, 0.02, 5)
		_add_jib(low.lerp(high, 0.07), low.lerp(high, 0.78 - i * 0.06), Vector3(0.0, _shape.deck_y(0.9) + 2.05 + i * 0.25, lerpf(low.z, foot.z, 0.72 + i * 0.04)))


# --- Cutting cloth --------------------------------------------------------------------

func _add_square_sail(top: Vector3, widths: Vector2, height: float, _mast_top: Vector3, has_emblem: bool) -> void:
	const ACROSS := 14
	const DOWN := 11
	var cut := Cut.new()
	cut.where = Transform3D(Basis.IDENTITY, top)
	cut.size = Vector2((widths.x + widths.y) * 0.5, height)
	cut.mesh = _weave(ACROSS, DOWN, cut.size, Color(cut.size.x, cut.size.y, cuts.size() * 0.37, 1.0 if has_emblem else 0.0), func(u: float, v: float) -> Vector3:
		var belly := pow(maxf(sin(u * PI), 0.0), 0.8) * sin(pow(v, 0.75) * PI * 0.86) * height * 0.27
		var arch := sin(u * PI) * v * v * height * 0.13
		return Vector3((u - 0.5) * lerpf(widths.x, widths.y, v), arch - v * height, -belly))
	cut.roll = _roll(widths.x, 0.05 + height * 0.035)
	cuts.append(cut)


## A sail with three corners that slides down the rope between `tack` and `head`.
func _add_jib(tack: Vector3, head: Vector3, clew: Vector3) -> void:
	var cut := Cut.new()
	var up := (head - tack).normalized()
	var back := (clew - tack).slide(up).normalized()
	cut.where = Transform3D(Basis(back, up, back.cross(up)), tack)
	var tall := head.distance_to(tack)
	var corner := Vector2((clew - tack).dot(back), (clew - tack).dot(up))
	cut.size = Vector2(corner.x, tall)
	cut.mesh = _weave(9, 11, cut.size, Color(cut.size.x, cut.size.y, cuts.size() * 0.37, 0.0), func(u: float, v: float) -> Vector3:
		var front := Vector2(0.0, tall * (1.0 - v))
		var rear := Vector2(0.0, tall).lerp(corner, v) - Vector2(corner.x * 0.07 * sin(v * PI), 0.0)
		var spot := front.lerp(rear, u)
		var belly := pow(maxf(sin(u * PI), 0.0), 0.8) * sin(pow(v, 0.8) * PI * 0.88) * corner.x * 0.16
		return Vector3(spot.x, spot.y, belly))
	cuts.append(cut)


## A grid of cloth. `shape` takes how far across and down a spot is, and says where it goes.
## `extra` is what the cloth shader wants to know about it.
static func _weave(across: int, down: int, size: Vector2, extra: Color, shape: Callable) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	tool.set_smooth_group(0)
	tool.set_custom(0, extra)
	for y in down + 1:
		for x in across + 1:
			var spot := Vector2(float(x) / across, float(y) / down)
			tool.set_uv(spot)
			tool.set_uv2(spot * size)
			tool.add_vertex(shape.call(spot.x, spot.y))
	for y in down:
		for x in across:
			var i := y * (across + 1) + x
			for corner: int in [i, i + 1, i + across + 2, i, i + across + 2, i + across + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()


## A sail rolled up under its yard and tied every so often.
static func _roll(wide: float, thick: float) -> ArrayMesh:
	const SIDES := 10
	var steps := maxi(roundi(wide / 0.16), 8)
	return _weave(SIDES, steps, Vector2(TAU * thick, wide), Color(TAU * thick, wide, wide, 2.0), func(u: float, v: float) -> Vector3:
		var tie := absf(sin(v * wide * PI / 0.9)) # narrow where it's tied
		var radius := thick * lerpf(0.62, 1.12, sqrt(tie)) * lerpf(0.55, 1.0, sqrt(sin(clampf(v, 0.02, 0.98) * PI)))
		var angle := -u * TAU
		return Vector3((v - 0.5) * wide, -thick * 0.9 + cos(angle) * radius, sin(angle) * radius))
