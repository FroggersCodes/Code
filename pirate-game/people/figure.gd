@tool
class_name Figure
extends Skeleton3D
## The joints inside a person, and how they bend. Standing at rest, every joint faces the same
## way as the person, which is -Z. So turning one by a positive X swings whatever hangs from it
## forwards, and turning the right arm by a positive Z swings it out to the side.
##
## Each frame: call relax(), then bend() and reach() to set the pose you want, then settle().

enum Joint { HIPS, CHEST, HEAD, JAW, ARM_L, ELBOW_L, HAND_L, ARM_R, ELBOW_R, HAND_R, LEG_L, KNEE_L, FOOT_L, LEG_R, KNEE_R, FOOT_R, LIDS, BROWS }

const PARENTS: Array[int] = [-1, 0, 1, 2, 1, 4, 5, 1, 7, 8, 0, 10, 11, 0, 13, 14, 2, 2]
const SPOTS: Array[Vector3] = [
	Vector3(0.0, 0.93, 0.0), Vector3(0.0, 1.09, 0.01), Vector3(0.0, 1.53, 0.015), Vector3(0.0, 1.634, 0.0),
	Vector3(-0.185, 1.425, 0.01), Vector3(-0.195, 1.14, 0.015), Vector3(-0.2, 0.885, 0.0),
	Vector3(0.185, 1.425, 0.01), Vector3(0.195, 1.14, 0.015), Vector3(0.2, 0.885, 0.0),
	Vector3(-0.092, 0.92, 0.0), Vector3(-0.095, 0.5, -0.005), Vector3(-0.095, 0.085, 0.01),
	Vector3(0.092, 0.92, 0.0), Vector3(0.095, 0.5, -0.005), Vector3(0.095, 0.085, 0.01),
	Vector3(0.0, 1.646, -0.0806), Vector3(0.0, 1.65, 0.0),
]
const THIGH := 0.42
const SHIN := 0.415
## Where the middle of a fist is, from the wrist. The palm faces inwards.
const GRIP := Vector3(-0.028, -0.082, 0.0)
## What stays joined to the body when a skeleton falls to pieces, and how it bends then.
const STAYS_ON: Dictionary[int, Vector3] = {
	Joint.CHEST: Vector3(0.05, 0.25, 0.1), Joint.LEG_L: Vector3(0.05, 0.2, -0.3), Joint.LEG_R: Vector3(0.05, -0.2, 0.45),
	Joint.KNEE_L: Vector3(-0.1, 0.0, 0.2), Joint.KNEE_R: Vector3(-0.1, 0.0, -0.75),
	Joint.FOOT_L: Vector3(-0.7, 0.0, 0.0), Joint.FOOT_R: Vector3(-0.6, 0.0, 0.0), Joint.LIDS: Vector3.ZERO, Joint.BROWS: Vector3.ZERO,
}

var _goal: Array[Quaternion] = []
var _now: Array[Quaternion] = []
var _shift := Vector3.ZERO # how far the hips are from where they'd be standing up straight
var _shift_goal := Vector3.ZERO

# For falling to pieces.
var _pieces: Array[Transform3D] = []
var _speeds: Array[Vector3] = []
var _spins: Array[Vector3] = []


func _init() -> void:
	for i in PARENTS.size():
		add_bone(Joint.keys()[i])
		var from := Vector3.ZERO
		if PARENTS[i] >= 0:
			set_bone_parent(i, PARENTS[i])
			from = SPOTS[PARENTS[i]]
		set_bone_rest(i, Transform3D(Basis.IDENTITY, SPOTS[i] - from))
		_goal.append(Quaternion.IDENTITY)
		_now.append(Quaternion.IDENTITY)
	reset_bone_poses()


# --- Setting a pose -------------------------------------------------------------------

func relax() -> void:
	_goal.fill(Quaternion.IDENTITY)
	_shift_goal = Vector3.ZERO


func bend(joint: Joint, x: float, y := 0.0, z := 0.0) -> void:
	_goal[joint] = Quaternion.from_euler(Vector3(x, y, z))


func move_hips(by: Vector3) -> void:
	_shift_goal = by


## Lowers the hips until the lowest foot is on the ground. Call it after bending the legs.
func stand_on_feet(extra := 0.0) -> void:
	var longest := 0.0
	for leg: int in [Joint.LEG_L, Joint.LEG_R]:
		var hip := (_goal[Joint.HIPS] * _goal[leg]) * Vector3.DOWN
		var shin := (_goal[Joint.HIPS] * _goal[leg] * _goal[leg + 1]) * Vector3.DOWN
		longest = maxf(longest, -hip.y * THIGH - shin.y * SHIN)
	_shift_goal.y = longest - THIGH - SHIN + extra


## Keeps the feet flat whatever the legs are doing. Call it after bending them.
func flatten_feet(amount := 1.0) -> void:
	for leg: int in [Joint.LEG_L, Joint.LEG_R]:
		var turned := _goal[Joint.HIPS] * _goal[leg] * _goal[leg + 1]
		_goal[leg + 2] = Quaternion.IDENTITY.slerp(turned.inverse(), amount)


## Bends an arm so that the middle of the fist gets to a place, or as close as it can. The
## elbow points towards `elbow`. Call it after bending the hips and chest.
func reach(right: bool, place: Vector3, elbow := Vector3(0.0, -1.0, 0.35), fist := Quaternion.IDENTITY) -> void:
	var arm := Joint.ARM_R if right else Joint.ARM_L
	var body := _goal[Joint.HIPS] * _goal[Joint.CHEST]
	var chest := SPOTS[Joint.HIPS] + _shift_goal + _goal[Joint.HIPS] * (SPOTS[Joint.CHEST] - SPOTS[Joint.HIPS])
	var shoulder := chest + body * (SPOTS[arm] - SPOTS[Joint.CHEST])
	var upper := SPOTS[arm].distance_to(SPOTS[arm + 1])
	var lower := SPOTS[arm + 1].distance_to(SPOTS[arm + 2]) + absf(GRIP.y)
	var to := place - shoulder
	var away := clampf(to.length(), 0.12, upper + lower - 0.004)
	to = to.normalized()
	if not right:
		elbow.x = -elbow.x
	var out := elbow.slide(to).normalized()
	if out == Vector3.ZERO:
		out = Vector3.DOWN.slide(to).normalized()
	# The three sides of the triangle give its angles.
	var open := acos(clampf((upper * upper + away * away - lower * lower) / (2.0 * upper * away), -1.0, 1.0))
	var first := to * cos(open) + out * sin(open)
	var second := (to * away - first * upper).normalized()
	var axis := first.cross(second).normalized()
	if axis == Vector3.ZERO:
		axis = Vector3.RIGHT
	var arm_turn := Basis(axis, -first, axis.cross(-first)).get_rotation_quaternion()
	var elbow_turn := Basis(axis, -second, axis.cross(-second)).get_rotation_quaternion()
	_goal[arm] = body.inverse() * arm_turn
	_goal[arm + 1] = arm_turn.inverse() * elbow_turn
	_goal[arm + 2] = fist


## Turns a fist so that a blade in it points along `way`, with its edge facing `edge`. A gun in
## it stands up along `way` and shoots towards `edge`. Call it after reach().
func point(right: bool, way: Vector3, edge: Vector3) -> void:
	var arm := Joint.ARM_R if right else Joint.ARM_L
	var z := -way.normalized()
	var y := -edge.slide(z).normalized()
	var held := Basis(y.cross(z), y, z).get_rotation_quaternion()
	_goal[arm + 2] = (_goal[Joint.HIPS] * _goal[Joint.CHEST] * _goal[arm] * _goal[arm + 1]).inverse() * held


## Moves everything towards the pose. 1 gets there straight away.
func settle(blend: float) -> void:
	_shift = _shift.lerp(_shift_goal, blend)
	set_bone_pose_position(Joint.HIPS, SPOTS[Joint.HIPS] + _shift)
	for i in _goal.size():
		_now[i] = _now[i].slerp(_goal[i], blend)
		set_bone_pose_rotation(i, _now[i])


## How far the body leans back right now. It's below 0 when leaning forwards.
func lean() -> float:
	return (_now[Joint.HIPS] * _now[Joint.CHEST]).get_euler().x


## Turns a joint straight away, on top of the pose. Good for heads that look around.
func turn(joint: Joint, by: Quaternion) -> void:
	set_bone_pose_rotation(joint, _now[joint] * by)


# --- Falling to pieces ----------------------------------------------------------------

## Knocks the skull, the arms and whatever they're holding loose, and the rest falls over.
## Then call tumble() each frame.
func scatter(push: Vector3) -> void:
	_pieces.clear()
	_speeds.clear()
	_spins.clear()
	for i in PARENTS.size():
		_pieces.append(get_bone_global_pose(i))
		_speeds.append(push * randf_range(0.6, 1.3) + Vector3(randf_range(-1.3, 1.3), randf_range(0.6, 2.6), randf_range(-1.3, 1.3)))
		_spins.append(Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)))
	_speeds[Joint.HIPS] = push * 0.45


## `floor_at` takes a point in this space and returns the height of the ground there.
func tumble(delta: float, floor_at: Callable) -> void:
	for i in _pieces.size():
		var parent := PARENTS[i]
		if i in STAYS_ON:
			# Clothes would stretch if these came off, so they just go limp.
			var limp: Vector3 = STAYS_ON[i]
			var turned := get_bone_pose_rotation(i).slerp(Quaternion.from_euler(limp), 1.0 - exp(-6.0 * delta))
			set_bone_pose_rotation(i, turned)
			_pieces[i] = _pieces[parent] * Transform3D(Basis(turned), get_bone_rest(i).origin)
			continue
		_speeds[i].y -= 12.0 * delta
		var piece := _pieces[i]
		piece.origin += _speeds[i] * delta
		var low: float = floor_at.call(piece.origin) + (0.13 if i == Joint.HIPS else 0.05)
		var has_landed := piece.origin.y < low
		if has_landed:
			piece.origin.y = low
			_speeds[i] = Vector3(_speeds[i].x * 0.55, -_speeds[i].y * 0.35, _speeds[i].z * 0.55)
			_spins[i] *= 0.45
		if i == Joint.HIPS or has_landed and i not in [Joint.HEAD, Joint.JAW]:
			# Long bones lie down flat, and the body falls the way it was pushed.
			var flat := piece.basis.y.slide(Vector3.UP)
			if i == Joint.HIPS:
				flat = (_speeds[i] * Vector3(1.0, 0.0, 1.0)).normalized() * 0.2 + flat
			if flat.length() > 0.05:
				var lying := Quaternion(piece.basis.y.normalized(), flat.normalized())
				piece.basis = Basis(Quaternion.IDENTITY.slerp(lying, minf(delta * (4.5 if i == Joint.HIPS else 14.0), 1.0))) * piece.basis
		if i != Joint.HIPS and _spins[i].length() > 0.3:
			piece.basis = Basis(_spins[i].normalized(), _spins[i].length() * delta) * piece.basis
		_pieces[i] = piece.orthonormalized()
		var here := _pieces[i] if parent < 0 else _pieces[parent].affine_inverse() * _pieces[i]
		set_bone_pose_position(i, here.origin)
		set_bone_pose_rotation(i, here.basis.get_rotation_quaternion())
