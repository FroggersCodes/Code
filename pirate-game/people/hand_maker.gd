@tool
class_name HandMaker
extends RefCounted
## Sculpts hands in one piece, like clay over bones. That's slow, so people/make_hands.gd does
## it once and saves the results in people/hands/.
##
## A hand hangs down from its wrist, which is at the origin. The palm of a right hand faces -X
## and its thumb is on the -Z side.

@warning_ignore_start("integer_division")

enum Digit { INDEX, MIDDLE, RING, LITTLE, THUMB }

const KNUCKLES: Array[Vector3] = [Vector3(0.0015, -0.0895, -0.0295), Vector3(0.004, -0.0925, -0.009), Vector3(0.0025, -0.0875, 0.0108), Vector3(-0.0015, -0.079, 0.0288)]
## How long each finger's three bones are.
const BONES: Array[Vector3] = [Vector3(0.043, 0.025, 0.0165), Vector3(0.047, 0.029, 0.0175), Vector3(0.043, 0.027, 0.0175), Vector3(0.034, 0.02, 0.0155)]
## How thick they are at the knuckle, the two joints and the tip.
const THICK: Array[Vector4] = [Vector4(0.0112, 0.0099, 0.0088, 0.0074), Vector4(0.0115, 0.0102, 0.009, 0.0076), Vector4(0.0108, 0.0096, 0.0085, 0.0072), Vector4(0.0096, 0.0085, 0.0075, 0.0063)]
## Fingers lean towards the thumb as they close.
const LEAN: Array[float] = [0.03, 0.0, -0.08, -0.2]
const THUMB_ROOT := Vector3(-0.005, -0.017, -0.02)
const THUMB_THICK := Vector4(0.0145, 0.012, 0.0108, 0.0088)

## How far each finger is spread out sideways, in degrees. Below 0 is towards the thumb.
var fans := PackedFloat32Array([-5.0, 0.0, 4.0, 10.0])
## How far each finger bends at its three joints, in degrees.
var bends: Array[Vector3] = [Vector3(12, 18, 10), Vector3(14, 22, 12), Vector3(16, 26, 14), Vector3(20, 28, 16)]
## Where the thumb's last three joints are, and which way its nail faces.
var thumb := PackedVector3Array([Vector3(-0.012, -0.05, -0.047), Vector3(-0.019, -0.078, -0.061), Vector3(-0.024, -0.098, -0.067)])
var thumb_back := Vector3(0.35, 0.1, -1.0)
## What it's holding: points along the middle of a handle, and how thick it is.
var handle := PackedVector3Array()
var handle_thick := 0.0165
## Turns the hand to match the thing in it. Put this before a point to go from the hand's space
## to ItemMaker's, tipped forward so that swords point along -Z.
var hold := Transform3D.IDENTITY

## How much of the arm comes with it.
var arm := 0.088

var _from := PackedVector3Array() # every bone and muscle is a bar with round ends
var _way := PackedVector3Array()
var _inverse := PackedFloat32Array()
var _thick := PackedFloat32Array()
var _taper := PackedFloat32Array()
var _soft := PackedFloat32Array() # how much it melts into the ones before it
var _starts := PackedInt32Array() # which of them belong to the palm and to each digit
var _roots := PackedInt32Array()
var _middles := PackedVector3Array()
var _reaches := PackedFloat32Array()
var _joints: Array[PackedVector3Array] = []
var _backs: Array[Vector3] = [] # which way each nail faces


# --- Posing ---------------------------------------------------------------------------

## Gives it a handle, measured the way ItemMaker does. `slant` is how many degrees the handle
## leans across the palm. The more it leans, the straighter your wrist can be.
func give(points: PackedVector3Array, thick: float, slant := 0.0) -> void:
	var turn := Basis(Vector3.RIGHT, deg_to_rad(slant))
	hold = Transform3D(turn, turn * Vector3(0.0118 + thick, -Figure.GRIP.y, 0.0))
	handle = hold.affine_inverse() * (Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO) * points)
	handle_thick = thick


## Lays the thumb on the handle. The angles go round it: 0 is next to the palm, 90 is the far
## side and 180 is where the fingers are. `lift` makes room for a finger underneath.
func lay_thumb(root: Vector3, angles: Vector2, is_forward: bool, lift := Vector2.ZERO) -> void:
	thumb[0] = root
	var middle := hold.affine_inverse() * Vector3.ZERO
	var way := hold.basis.inverse() * Vector3.FORWARD
	var up := Vector3.UP.slide(way).normalized()
	for i in 2:
		var angle := deg_to_rad(angles[i])
		var out := up * cos(angle) + Vector3.LEFT * sin(angle)
		var from := middle + out * (handle_thick + THUMB_THICK[i + 2] - 0.0008 + lift[i]) - thumb[i]
		var long: float = [0.033, 0.024][i]
		var b := from.dot(way)
		var room := b * b - from.length_squared() + long * long
		if room < 0.0:
			push_warning("The thumb is %.1f mm too short to reach" % ((sqrt(from.length_squared() - b * b) - long) * 1000.0))
		var along := -b + sqrt(maxf(room, 0.0)) * (1.0 if is_forward else -1.0)
		thumb[i + 1] = thumb[i] + from + way * along
		thumb_back = out


## Closes the fingers round the handle until each part touches it. `press` is how far it sinks
## into the skin.
func close(fingers: Array[int] = [0, 1, 2, 3], press := 0.0012) -> void:
	for finger in fingers:
		var most := Vector3(92, 108, 72)
		var bend := Vector3.ZERO
		var total := 0.0
		var joint := KNUCKLES[finger]
		for i in 3:
			var turn := 0.0 if i > 0 else 8.0
			while turn < most[i]:
				var way := _bone_way(finger, total + turn)
				var is_touching := false
				for step in 6:
					var along := lerpf(0.3 if i == 0 else 0.35, 1.0, step / 5.0)
					var thick := lerpf(THICK[finger][i], THICK[finger][i + 1], along) + handle_thick - press
					if _to_handle(joint + way * BONES[finger][i] * along) < thick:
						is_touching = true
				if is_touching:
					break
				turn += 1.0
			bend[i] = turn
			total += turn
			joint += _bone_way(finger, total) * BONES[finger][i]
		bends[finger] = bend


func _to_handle(point: Vector3) -> float:
	var nearest := INF
	for i in handle.size() - 1:
		nearest = minf(nearest, point.distance_to(Geometry3D.get_closest_point_to_segment(point, handle[i], handle[i + 1])))
	return nearest


func _bone_way(finger: int, bend: float) -> Vector3:
	var turn := deg_to_rad(bend)
	return Vector3(-sin(turn), -cos(turn), 0.0).rotated(Vector3.UP, LEAN[finger]).rotated(Vector3.RIGHT, -deg_to_rad(fans[finger]))


# --- Bones and muscles ----------------------------------------------------------------

func _bar(from: Vector3, to: Vector3, thick: float, end_thick: float, soft: float) -> void:
	_from.append(from)
	_way.append(to - from)
	_inverse.append(1.0 / maxf((to - from).length_squared(), 0.0000001))
	_thick.append(thick)
	_taper.append(end_thick - thick)
	_soft.append(soft)


## Works out where everything goes. Call this once the pose is right.
func set_up() -> void:
	for digit in 4:
		var joints := PackedVector3Array([KNUCKLES[digit]])
		var total := 0.0
		for i in 3:
			total += bends[digit][i]
			joints.append(joints[i] + _bone_way(digit, total) * BONES[digit][i])
		_joints.append(joints)
		_backs.append(-_bone_way(digit, total + 90.0))
	_joints.append(PackedVector3Array([THUMB_ROOT, thumb[0], thumb[1], thumb[2]]))
	_backs.append(thumb_back.slide((thumb[2] - thumb[1]).normalized()).normalized())
	_starts.append(0)
	_add_palm()
	for digit in 5:
		_starts.append(_from.size())
		_add_digit(digit)
	_starts.append(_from.size())


func _add_palm() -> void:
	# The wrist and the start of the arm.
	_bar(Vector3(0.0, 0.1, -0.0165), Vector3(0.0, 0.004, -0.0122), 0.0235, 0.0172, 0.01)
	_bar(Vector3(0.0, 0.1, 0.0165), Vector3(0.0, 0.006, 0.013), 0.0235, 0.0165, 0.012)
	_bar(Vector3(0.0105, 0.016, 0.018), Vector3(0.0105, 0.012, 0.0182), 0.0084, 0.0084, 0.007) # the bump on the outside of it
	_bar(Vector3(0.0, -0.013, -0.011), Vector3(0.0, -0.013, 0.011), 0.0165, 0.0165, 0.012)
	for i in 4:
		var knuckle := KNUCKLES[i]
		var closed := smoothstep(20.0, 80.0, bends[i].x)
		var from := Vector3(0.002, -0.018, -0.0165 + 0.0108 * i)
		_bar(from, knuckle + Vector3(0.0, 0.003, 0.0), 0.012, 0.0106, 0.012)
		_bar(knuckle + Vector3(0.0018, 0.0, 0.0), knuckle + Vector3(0.0025, -0.002, 0.0) * (1.0 + closed), THICK[i].x * 0.93, THICK[i].x * 0.92, 0.006)
		_bar(Vector3(0.0108, -0.006, -0.008 + 0.0052 * i), knuckle + Vector3(0.0088, 0.007, 0.0), 0.002, 0.0026, 0.007) # a tendon
		var way := _bone_way(i, bends[i].x * 0.4)
		_bar(knuckle + Vector3(-0.0052, 0.002, 0.0), knuckle + Vector3(-0.0045, 0.0, 0.0) + way * 0.011, 0.0088, 0.0078, 0.007) # the pads under your fingers
	_bar(Vector3(-0.0045, -0.034, -0.004), Vector3(-0.0035, -0.064, 0.008), 0.0115, 0.011, 0.012)
	_bar(Vector3(-0.0065, -0.018, 0.0165), Vector3(-0.0068, -0.064, 0.0265), 0.0132, 0.0112, 0.011) # the heel of the hand
	var root := thumb[0]
	_bar(Vector3(-0.0065, -0.017, -0.015), THUMB_ROOT.lerp(root, 0.8) + Vector3(-0.0015, 0.0, 0.002), 0.0158, 0.0128, 0.011) # the thumb's muscle
	_bar(THUMB_ROOT, root, THUMB_THICK.x, THUMB_THICK.y, 0.01)
	# The web between the thumb and the first finger.
	_bar(KNUCKLES[0].lerp(Vector3(0.002, -0.018, -0.0165), 0.36) + Vector3(-0.0015, 0.0, -0.003), root.lerp(THUMB_ROOT, 0.22) + Vector3(0.002, 0.0, 0.002), 0.0088, 0.0092, 0.015)
	_bar(Vector3(0.001, -0.032, -0.02), root.lerp(THUMB_ROOT, 0.45), 0.0115, 0.0112, 0.014)


func _add_digit(digit: int) -> void:
	var joints := _joints[digit]
	var thick := THICK[digit] if digit < 4 else THUMB_THICK
	var middle := Vector3.ZERO
	var first := 0 if digit < 4 else 1 # the thumb's first bone is part of the palm
	for i in range(first, 3):
		var way := (joints[i + 1] - joints[i]).normalized()
		var back := _back(digit, i, way)
		var thin := thick[i]
		var next := thick[i + 1]
		if i == first:
			_roots.append(_from.size())
		_bar(joints[i], joints[i + 1], thin * 0.99, next * 0.97, 0.0032)
		# Flesh on the inside, which leaves a crease at each joint.
		if i < 2:
			_bar(joints[i].lerp(joints[i + 1], 0.34) - back * 0.0022, joints[i].lerp(joints[i + 1], 0.7) - back * 0.002, next * 0.93, next * 0.92, 0.0035)
			var next_way := (joints[i + 2] - joints[i + 1]).normalized()
			var knob := (back + _back(digit, i + 1, next_way)).normalized()
			_bar(joints[i + 1] + knob * 0.0008 - next_way * 0.0015, joints[i + 1] + knob * 0.0008 + way * 0.001, next * 0.97, next * 0.965, 0.0045)
		else:
			_bar(joints[i].lerp(joints[i + 1], 0.45) - back * 0.0017, joints[i + 1] - back * 0.0012, thin * 0.88, next * 0.94, 0.004)
	for joint in joints:
		middle += joint * 0.25
	_middles.append(middle)
	var reach := 0.0
	for i in range(first, 4):
		reach = maxf(reach, middle.distance_to(joints[i]) + thick[i])
	_reaches.append(reach + 0.003)


## Which way the back of a digit faces along one of its bones.
func _back(digit: int, bone: int, way: Vector3) -> Vector3:
	if digit == Digit.THUMB:
		return thumb_back.slide(way).normalized()
	var total := bends[digit].x
	if bone > 0:
		total += bends[digit].y
	if bone > 1:
		total += bends[digit].z
	return -_bone_way(digit, total + 90.0)


# --- The skin -------------------------------------------------------------------------

func _melt(from: int, to: int, point: Vector3) -> float:
	var gap := 1.0
	for i in range(from, to):
		var out := point - _from[i]
		var along := clampf(out.dot(_way[i]) * _inverse[i], 0.0, 1.0)
		var here := (out - _way[i] * along).length() - _thick[i] - _taper[i] * along
		var soft := _soft[i]
		if here < gap + soft:
			var mix := clampf(0.5 + 0.5 * (here - gap) / soft, 0.0, 1.0)
			gap = lerpf(here, gap, mix) - soft * mix * (1.0 - mix)
	return gap


## How far a point is from the skin. It's below 0 inside.
func gap(point: Vector3) -> float:
	var palm := _melt(_starts[0], _starts[1], point)
	var nearest := palm
	for digit in 5:
		if point.distance_to(_middles[digit]) - _reaches[digit] > maxf(nearest, 0.0) + 0.001:
			continue
		var flesh := _melt(_starts[digit + 1], _starts[digit + 2], point)
		var i := _roots[digit]
		var out := point - _from[i]
		var along := clampf(out.dot(_way[i]) * _inverse[i], 0.0, 0.7)
		var root := (out - _way[i] * along).length() - _thick[i] - _taper[i] * along
		# Only the root of a finger melts into the palm. Its tip can touch it without sticking.
		flesh = minf(flesh, Clay.melt(palm, root, 0.0075))
		nearest = Clay.melt(nearest, flesh, 0.0009)
	return nearest


func slope(point: Vector3, step := 0.0008) -> Vector3:
	var a := Vector3(1, -1, -1)
	var b := Vector3(-1, -1, 1)
	var c := Vector3(-1, 1, -1)
	var d := Vector3(1, 1, 1)
	return (a * gap(point + a * step) + b * gap(point + b * step) + c * gap(point + c * step) + d * gap(point + d * step)).normalized()


## Finds the skin and covers it in triangles `cell` metres big. Gives back points and which three
## make up each triangle.
func skin(cell: float) -> Array:
	var box := AABB(Vector3.ZERO, Vector3.ZERO)
	for digit in 5:
		for joint in _joints[digit]:
			box = box.expand(joint)
	box = box.grow(0.021)
	box = box.expand(Vector3(0.0, arm, 0.0)).expand(Vector3(0.03, 0.0, 0.045)).expand(Vector3(-0.03, 0.0, -0.045))
	const BLOCK := 4
	var size := Vector3i((box.size / cell / BLOCK).ceil()) * BLOCK
	var across := Vector3i(size.x + 1, size.y + 1, size.z + 1)
	var down := across.x
	var deep := across.x * across.y
	var gaps := PackedFloat32Array()
	gaps.resize(deep * across.z)
	gaps.fill(1.0)
	# Big blocks that are far from the skin get skipped.
	for z in range(0, size.z, BLOCK):
		for y in range(0, size.y, BLOCK):
			for x in range(0, size.x, BLOCK):
				var middle := box.position + (Vector3(x, y, z) + Vector3.ONE * BLOCK * 0.5) * cell
				var away := gap(middle)
				if absf(away) > cell * BLOCK * 1.15:
					if away < 0.0:
						for k in BLOCK + 1:
							for j in BLOCK + 1:
								for i in BLOCK + 1:
									var at := x + i + (y + j) * down + (z + k) * deep
									if gaps[at] == 1.0:
										gaps[at] = -1.0
					continue
				for k in BLOCK + 1:
					for j in BLOCK + 1:
						for i in BLOCK + 1:
							var at := x + i + (y + j) * down + (z + k) * deep
							if absf(gaps[at]) == 1.0:
								gaps[at] = gap(box.position + Vector3(x + i, y + j, z + k) * cell)
	# One point in every cell that the skin goes through.
	var points := PackedVector3Array()
	var numbers := PackedInt32Array()
	numbers.resize(gaps.size())
	numbers.fill(-1)
	for z in size.z:
		for y in size.y:
			for x in size.x:
				var at := x + y * down + z * deep
				var sum := Vector3.ZERO
				var count := 0
				var corners := [gaps[at], gaps[at + 1], gaps[at + down], gaps[at + down + 1], gaps[at + deep], gaps[at + deep + 1], gaps[at + deep + down], gaps[at + deep + down + 1]]
				for edge: Vector2i in [Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7), Vector2i(0, 2), Vector2i(1, 3), Vector2i(4, 6), Vector2i(5, 7), Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7)]:
					var a: float = corners[edge.x]
					var b: float = corners[edge.y]
					if (a < 0.0) != (b < 0.0):
						var from := Vector3(edge.x & 1, edge.x >> 1 & 1, edge.x >> 2)
						var to := Vector3(edge.y & 1, edge.y >> 1 & 1, edge.y >> 2)
						sum += from.lerp(to, a / (a - b))
						count += 1
				if count > 0:
					numbers[at] = points.size()
					points.append(box.position + (Vector3(x, y, z) + sum / count) * cell)
	for i in points.size(): # move each one exactly onto the skin
		for turn in 2:
			points[i] -= slope(points[i]) * clampf(gap(points[i]), -cell, cell)
	var corners := PackedInt32Array()
	for z in range(1, size.z):
		for y in range(1, size.y):
			for x in range(1, size.x):
				var at := x + y * down + z * deep
				var is_inside := gaps[at] < 0.0
				if (gaps[at + 1] < 0.0) != is_inside:
					_patch(corners, points, numbers, [at - down - deep, at - deep, at, at - down], is_inside)
				if (gaps[at + down] < 0.0) != is_inside:
					_patch(corners, points, numbers, [at - 1 - deep, at - 1, at, at - deep], is_inside)
				if (gaps[at + deep] < 0.0) != is_inside:
					_patch(corners, points, numbers, [at - 1 - down, at - down, at, at - 1], is_inside)
	return [points, corners]


# --- Finishing ------------------------------------------------------------------------

## The colour of the skin at a point, to multiply the paint by. Its alpha is how much light
## gets there.
func tint(point: Vector3, normal: Vector3) -> Color:
	var color := Color.WHITE
	# How much of it is on the inside of the hand, where skin is paler and pinker.
	var inside := smoothstep(0.1, 0.8, -normal.x) * smoothstep(0.03, 0.0, point.y)
	var nearest := 0.002
	for digit in 5:
		var joints := _joints[digit]
		for i in range(1 if digit == Digit.THUMB else 0, 3):
			var away := point.distance_to(Geometry3D.get_closest_point_to_segment(point, joints[i], joints[i + 1])) - (THICK[digit] if digit < 4 else THUMB_THICK)[i]
			if away < nearest:
				nearest = away
				inside = smoothstep(0.0, 0.85, -normal.dot(_back(digit, i, (joints[i + 1] - joints[i]).normalized())))
	color *= Color.WHITE.lerp(Color(1.12, 1.03, 1.0), inside)
	for digit in 5:
		var joints := _joints[digit]
		var thick := THICK[digit] if digit < 4 else THUMB_THICK
		for i in range(1 if digit == Digit.THUMB else 0, 3): # blood shows through where the skin stretches over bone
			var way := (joints[i + 1] - joints[i]).normalized()
			var top := joints[i] + _back(digit, i, way) * thick[i]
			var red := exp(-pow(point.distance_to(top) / (0.0105 if i == 0 else 0.0072), 2.0))
			color *= Color.WHITE.lerp(Color(1.0, 0.82, 0.77), red * 0.7)
		color *= Color.WHITE.lerp(Color(1.05, 0.87, 0.84), exp(-pow(point.distance_to(joints[3]) / 0.0115, 2.0)) * 0.7)
	# Creases are darker, and so is anywhere that's covered.
	var crease := clampf(gap(point + normal * 0.0022) / 0.0022, 0.0, 1.0)
	color *= Color(0.55, 0.38, 0.32).lerp(Color.WHITE, smoothstep(0.35, 0.92, crease))
	var light := 1.0
	for reach: float in [0.005, 0.011, 0.022]:
		var clear := gap(point + normal * reach)
		if handle:
			clear = minf(clear, _to_handle(point + normal * reach) - handle_thick)
		light -= (1.0 - clampf(clear / reach, 0.0, 1.0)) * 0.27
	color.a = clampf(light, 0.12, 1.0)
	return color


## How much of a point follows the arm instead of the hand, so that the wrist can bend. The
## first finger can move by itself too, to pull triggers. Bones are the hand, arm and finger.
func pull(point: Vector3) -> Vector3:
	if point.y > -0.012:
		return Vector3(0, 1, smoothstep(-0.012, 0.045, point.y))
	var joints := _joints[Digit.INDEX]
	var away := point.distance_to(Geometry3D.get_closest_point_to_segment(point, joints[1], joints[2])) - THICK[0].y
	away = minf(away, point.distance_to(Geometry3D.get_closest_point_to_segment(point, joints[2], joints[3])) - THICK[0].z)
	if away > 0.004:
		return Vector3.ZERO
	for digit in range(1, 5): # not if it's part of another finger
		for i in range(1, 3):
			if point.distance_to(Geometry3D.get_closest_point_to_segment(point, _joints[digit][i], _joints[digit][i + 1])) - 0.0095 < away:
				return Vector3.ZERO
	return Vector3(0, 2, smoothstep(-0.006, 0.006, (point - joints[1]).dot((joints[2] - joints[1]).normalized())))


## The joint a trigger finger bends at, turned so that +X is its hinge.
func hinge() -> Transform3D:
	var x := _bone_way(Digit.INDEX, 0.0).cross(_bone_way(Digit.INDEX, 90.0)).normalized()
	return Transform3D(Basis.looking_at(x.cross(Vector3.UP), Vector3.UP), _joints[Digit.INDEX][1])


## Draws the whole hand. `cell` is how small its triangles are to start with, and `most` is how
## many of them to keep.
func draw(model: MeshMaker, color: Color, cell := 0.0022, most := 9000) -> void:
	var made := skin(cell)
	var points: PackedVector3Array = made[0]
	var normals := PackedVector3Array()
	var paint := PackedColorArray()
	for point in points:
		var normal := slope(point)
		normals.append(normal)
		paint.append(tint(point, normal) * color)
	model.use(Surface.SKIN, color).net(points, normals, _simpler(points, normals, made[1], most), paint)
	if most > 4000: # you only see nails up close
		for digit in 5:
			_draw_nail(model, digit, color)


## Leaves out triangles that don't make much difference.
func _simpler(points: PackedVector3Array, normals: PackedVector3Array, corners: PackedInt32Array, most: int) -> PackedInt32Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = corners
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.generate_lods(60.0, 25.0, [])
	for i in mesh.get_surface_lod_count(0):
		corners = mesh.get_surface_lod_indices(0, i)
		if corners.size() / 3 <= most:
			break
	return corners


## A curved plate with rounded corners. It's sunk into the skin round the edges, except at the
## end, where it sticks out.
func _draw_nail(model: MeshMaker, digit: int, color: Color) -> void:
	const STEPS := 9
	var tip := _joints[digit][3]
	var way := (tip - _joints[digit][2]).normalized()
	var back := _backs[digit]
	var side := way.cross(back)
	var thick: float = THICK[digit].w if digit < 4 else THUMB_THICK.w
	var long := thick * 0.86
	var middle := tip - way * thick * 0.1
	var rows: Array[PackedVector3Array] = []
	var paint: Array[PackedColorArray] = []
	var flat := PackedFloat32Array() # how high it is where the finger starts to curve away
	flat.resize(STEPS + 1)
	for i in STEPS + 1:
		var down := 2.0 * i / STEPS - 1.0 # 1 is the end that grows out
		var row := PackedVector3Array()
		var shades := PackedColorArray()
		var wide := pow(1.0 - pow(absf(down), 4.0), 0.36) if down < 0.0 else 1.0 - 0.13 * pow(down, 5.0)
		for j in STEPS + 1:
			var across := 2.0 * j / STEPS - 1.0
			var turn := across * maxf(wide, 0.05) * 0.95
			var spot := middle + way * down * long + (side * sin(turn) + back * cos(turn)) * thick * 1.3
			for step in 6: # drop it onto the skin
				spot -= slope(spot) * gap(spot)
			var rim := maxf(absf(across), -down)
			var height := (spot - middle).dot(back) + lerpf(0.00055, -0.0005, smoothstep(0.78, 1.0, rim))
			if down <= 0.2:
				flat[j] = height
			else:
				height = maxf(height, flat[j] - 0.0011 * pow(down - 0.2, 2.0))
			row.append(spot + back * (height - (spot - middle).dot(back)))
			var shade := Color(1.12, 0.99, 0.96).lerp(Color(1.16, 1.12, 1.02), smoothstep(0.6, 0.8, down))
			shades.append(color * shade * Color.WHITE.lerp(Color(0.55, 0.42, 0.36), smoothstep(0.72, 1.0, rim) * 0.85)) # never quite clean
		rows.append(row)
		paint.append(shades)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	for i in STEPS + 1:
		for j in STEPS + 1:
			var along := rows[mini(i + 1, STEPS)][j] - rows[maxi(i - 1, 0)][j]
			var over := rows[i][mini(j + 1, STEPS)] - rows[i][maxi(j - 1, 0)]
			points.append(rows[i][j])
			normals.append(over.cross(along).normalized())
			colors.append(paint[i][j])
			if i < STEPS and j < STEPS:
				var at := i * (STEPS + 1) + j
				corners.append_array(PackedInt32Array([at, at + STEPS + 1, at + 1, at + 1, at + STEPS + 1, at + STEPS + 2]))
	model.use(Surface.HORN, color).net(points, normals, corners, colors)


func _patch(corners: PackedInt32Array, points: PackedVector3Array, numbers: PackedInt32Array, cells: Array, is_inside: bool) -> void:
	var a := numbers[cells[0]]
	var b := numbers[cells[1]]
	var c := numbers[cells[2]]
	var d := numbers[cells[3]]
	if not is_inside:
		var swap := b
		b = d
		d = swap
	if points[a].distance_squared_to(points[c]) < points[b].distance_squared_to(points[d]):
		corners.append_array(PackedInt32Array([a, c, b, a, d, c]))
	else:
		corners.append_array(PackedInt32Array([a, d, b, b, d, c]))
