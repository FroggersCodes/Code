class_name Hands
extends Node3D
## Your arms and whatever you're holding, seen through your own eyes.
##
## They're drawn a third of the size and three times closer. That looks exactly the same, but
## it stops a long sword from poking through walls.

signal struck # a swing has got to where it hits
signal dug # your shovel went in
signal ready_to_fire # you've finished reloading

const Item := Outfit.Item
const SMALL := 0.34
const SKIN := Color("c08f6c")
## Hands that fit each thing, from people/make_hands.gd.
const FISTS: Dictionary[Item, ArrayMesh] = {
	Item.CUTLASS: preload("res://people/hands/sword.res"), Item.DEAD_MANS_BLADE: preload("res://people/hands/sword.res"),
	Item.TORCH: preload("res://people/hands/torch.res"), Item.SHOVEL: preload("res://people/hands/shovel.res"),
	Item.AXE: preload("res://people/hands/axe.res"), Item.PISTOL: preload("res://people/hands/pistol.res"),
	Item.BLUNDERBUSS: preload("res://people/hands/blunderbuss.res"),
	Item.FORGE_HAMMER: preload("res://people/hands/axe.res"), Item.CINDER_CUTLASS: preload("res://people/hands/sword.res"),
	Item.TWIN_PISTOL: preload("res://people/hands/pistol.res"),
	Item.MUSKET: preload("res://people/hands/blunderbuss.res"), Item.HELLMOUTH: preload("res://people/hands/blunderbuss.res"),
	Item.STORM_GUN: preload("res://people/hands/blunderbuss.res"), Item.TIDECUTTER: preload("res://people/hands/sword.res"),
	Item.HARPOON_GUN: preload("res://people/hands/blunderbuss.res"),
	Item.PIKE: preload("res://people/hands/shovel.res"), Item.TRIDENT: preload("res://people/hands/shovel.res"),
	Item.HAMMER: preload("res://people/hands/axe.res"), Item.LINSTOCK: preload("res://people/hands/torch.res"),
}
const LEFT_FISTS: Dictionary[Item, ArrayMesh] = {
	Item.SHOVEL: preload("res://people/hands/left_pole.res"), Item.BLUNDERBUSS: preload("res://people/hands/left_barrel.res"),
	Item.MUSKET: preload("res://people/hands/left_barrel.res"), Item.HELLMOUTH: preload("res://people/hands/left_barrel.res"),
	Item.STORM_GUN: preload("res://people/hands/left_barrel.res"), Item.HARPOON_GUN: preload("res://people/hands/left_barrel.res"),
	Item.PIKE: preload("res://people/hands/left_pole.res"), Item.TRIDENT: preload("res://people/hands/left_pole.res"),
}
const ROD_FIST := preload("res://people/hands/left_rod.res")
const CARRYING: Array[ArrayMesh] = [preload("res://people/hands/left_carry.res"), preload("res://people/hands/carry.res")]
const LOAD_TOP := 0.33 # how far below your eyes the top of something you carry is
const LOAD_AWAY := 0.84 # and how far in front of them its middle is
const SLEEVE := Color("d8ccb2")
## Your arms come from down here, off the bottom of the screen. The right one moves about in a swing.
const ON_A_RUNG: Array[ArrayMesh] = [preload("res://people/hands/left_pole.res"), preload("res://people/hands/shovel.res")]
const ELBOWS: Array[Vector3] = [Vector3(-0.42, -0.62, 0.05), Vector3(0.44, -0.62, 0.08)]
const AIMING_ELBOW := Vector3(0.55, -0.56, -0.36) # out to the side, or your sleeve would be too close to see
const RAMMING_ELBOW := Vector3(-0.62, -0.72, -0.3) # further out, so your sleeve doesn't hide what's coming
const MOST_BENT := deg_to_rad(52.0) # how far a wrist can go
const MOST_BENT_AIMING := deg_to_rad(88.0)
const STRIKE := 0.4 # how far through a swing it hits
const RECOVERED := 0.62 # how far through a swing you can start the next one
const NAILING := 0.5 # seconds for each blow
const TOUCH := 0.55 # seconds it takes to reach out and light a cannon

var holding := Item.NONE
var is_blocking := false
var is_aiming := false
var is_digging := false
var is_nailing := false
var is_gunning := false # you're behind a cannon
var is_swimming := false
## How many swings you've made and shots you've fired, so friends can see them.
var swings := 0
var shots := 0
var which_swing := 0
## Seconds until your gun's ready.
var reloading := 0.0
var reload_seconds := 1.0

var _shown := Item.NONE # changes once your hands are off the screen
var _raised := 0.0
var _pose := Transform3D.IDENTITY
var _steady := Transform3D.IDENTITY # the pose without any swaying
var _elbow := ELBOWS[1]
var _sighting := 0.0 # 1 when a long gun's up at your eye
var _swing: Array = [] # steps of [how far through, pose, how it speeds up, elbow]
var _swing_time := 0.0
var _swing_seconds := 1.0
var _next_swing := 0
var _since_swing := 9.0
var _kick := 0.0 # from firing
var _dig := 0.9
var _ram := 0.0 # 1 when your left hand's busy reloading
var _let_go := 0.0 # 1 when your left hand's out of the way of a swing
var _put_away: Dictionary[Item, Vector2] = {} # how far you got with reloading each gun
var _jolt := Vector3.ZERO # knocked about when you're hit
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _time := 0.0
var _trail: Array[Array] = [] # where a blade has just been: its base, its tip and seconds ago

var _load: Good # something big that you've got in both arms
var _lifted := 0.0 # 1 when you've got it all the way up
var _keep_dry := 0.0 # 1 when you're holding it up out of the water
var _load_size := Vector3.ONE

var _ladder: Ladder # the one you're climbing
var _climbed := 0.0 # how high your feet are on it
var _let_up := 0.0 # 1 when you've climbed over the top and don't need your hands any more
var _holding_on := 0.0 # 1 when both hands are on it

var _hand := Node3D.new()
var _model := MeshInstance3D.new()
var _load_model := MeshInstance3D.new()
var _rod := MeshInstance3D.new()
var _left_pose := Transform3D.IDENTITY # where the thing in your left hand is
# For each side: the skin of the hand and wrist, the bones that bend it, and the sleeve.
var _fists: Array[MeshInstance3D] = [MeshInstance3D.new(), MeshInstance3D.new()]
var _bones: Array[Skeleton3D] = [Skeleton3D.new(), Skeleton3D.new()]
var _arms: Array[MeshInstance3D] = [MeshInstance3D.new(), MeshInstance3D.new()]
var _dirt := MeshInstance3D.new()
var _streak := MeshInstance3D.new()
var _flame: Fire
var _flame_color: Color
var _torch := OmniLight3D.new()
var _fill := OmniLight3D.new() # lights your hands, because the torch is too close to them

static var _models: Dictionary[Item, ArrayMesh] = {}


func _ready() -> void:
	scale = Vector3.ONE * SMALL
	add_child(_hand)
	add_child(_load_model)
	_hand.add_child(_model)
	for side in 2:
		for bone: String in ["Hand", "Arm", "Finger"]:
			_bones[side].add_bone(bone)
		add_child(_bones[side])
		_bones[side].add_child(_fists[side])
		_fists[side].skeleton = NodePath("..")
		_fists[side].extra_cull_margin = 3.0 # the bones move it a long way from where it was made
		_arms[side].mesh = _draw_arm(side == 1)
		add_child(_arms[side])
	var rod := MeshMaker.new()
	rod.use(Surface.WOOD, ItemMaker.ASH).spar(Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.0, 0.36), 0.0055, 0.0055, 8)
	rod.use(Surface.POLISHED, ItemMaker.BRASS).spar(Vector3(0.0, 0.0, 0.36), Vector3(0.0, 0.0, 0.385), 0.009, 0.009, 10)
	_rod.mesh = rod.build()
	add_child(_rod)
	var clod := MeshMaker.new(4)
	clod.use(Surface.DIRT, Treasure.SOIL).ball(Vector3.ZERO, Vector3(0.17, 0.06, 0.21), 12, 0.16)
	_dirt.mesh = clod.build()
	_hand.add_child(_dirt)
	_dirt.position = Vector3(0.0, -0.035, -1.07)
	_flame = Fire.new()
	_flame.size = 0.2
	_flame.has_light = false
	_flame.has_sparks = false
	_hand.add_child(_flame)
	_flame.position = Vector3(0.0, 0.0, -ItemMaker.TORCH_TOP.y)
	_flame_color = _flame.color
	_streak.mesh = ImmediateMesh.new()
	_streak.material_override = preload("res://player/streak.tres")
	add_child(_streak)
	for part: MeshInstance3D in [_model, _load_model, _fists[0], _fists[1], _rod, _arms[0], _arms[1], _dirt, _streak]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.layers = 2 # so the torch can leave them out
	for part: GeometryInstance3D in _flame.find_children("*", "GeometryInstance3D", true, false):
		part.layers = 2
	_torch.light_color = Color("ffbd7d")
	_torch.omni_range = 19.0
	_torch.light_cull_mask = 1
	_fill.light_color = _torch.light_color
	_fill.omni_range = 0.8
	_fill.light_cull_mask = 2
	for light: OmniLight3D in [_torch, _fill]:
		light.top_level = true
		light.visible = false
		add_child(light)
	_pose = _rest()
	_steady = _pose
	hide()


# --- What they do ---------------------------------------------------------------------

func is_swinging() -> bool:
	return not _swing.is_empty()


func can_swing() -> bool:
	return _raised > 0.9 and (_swing.is_empty() or _swing_time > RECOVERED)


## Swings whatever's in your hand. Swings follow on from each other if you're quick, unless you ask for one of the three.
func swing(seconds: float, which := -1) -> void:
	if _since_swing > 0.45 and _swing.is_empty():
		_next_swing = 0
	which_swing = which if which >= 0 else _next_swing % 3
	swings += 1
	_swing = _swings()[which_swing]
	_swing[0][1] = _steady
	_swing[0][3] = _elbow
	_next_swing += 1
	_swing_seconds = seconds
	_swing_time = 0.0
	_since_swing = 0.0


## A torch that goes on burning under water, with a flame that's gone green.
func burn_cold(is_cold: bool) -> void:
	_flame.color = Color("5dffd0") if is_cold else _flame_color


func can_fire() -> bool:
	return _raised > 0.9 and reloading == 0.0 and _shown in ItemMaker.MUZZLES


func fire(seconds_to_reload: float) -> void:
	_kick = 1.0
	shots += 1
	reload_seconds = seconds_to_reload
	reloading = seconds_to_reload


## Reaches out to light a cannon.
func touch_off() -> void:
	if _shown == Item.LINSTOCK:
		var down := _grip(Vector3(0.14, -0.3, -0.56), Vector3(-0.2, 0.02, -1.0), Vector3(-0.3, -1.0, 0.0))
		_swing = [[0.0, _steady, 1.0, _elbow], [0.12, down, 0.5, ELBOWS[1]], [0.3, down, 1.0, ELBOWS[1]], [1.0, _rest(), -1.6, ELBOWS[1]]]
		_swing_time = 0.0
		_swing_seconds = TOUCH


## Puts something big in your arms. Pass null when you've put it down.
func carry(good: Good) -> void:
	_load = good
	_load_model.visible = good != null
	if good:
		_load_model.mesh = Wares.mesh(good)
		_load_size = Wares.size_of(good)


## Puts your hands on a ladder, or takes them off it if it's null. `over` is how far you've got with climbing over the top.
func climb(ladder: Ladder, height: float, over: float) -> void:
	_ladder = ladder
	_climbed = height
	_let_up = over


func flinch(from_side: float) -> void:
	_jolt = Vector3(-0.05 * from_side, -0.05, 0.05)


## Where the end of the barrel is in the world.
func muzzle() -> Vector3:
	var tip: Vector3 = ItemMaker.MUZZLES.get(_shown, Vector3.ZERO)
	return get_parent().global_transform * (_pose * Vector3(tip.x, tip.z, -tip.y))


func has_torch() -> bool:
	return _shown == Item.TORCH and visible


# --- Every frame ----------------------------------------------------------------------

## `look` is your yaw and pitch, `stride` is how many steps you've taken, and `show_them` is
## false when your hands are busy with something else, like swimming.
func update(look: Vector2, stride: float, speed: float, show_them: bool, delta: float) -> void:
	_time += delta
	_since_swing += delta
	if _shown == Item.NONE and (_ladder or _holding_on > 0.0):
		_climb_on(delta)
		return
	if _shown == Item.NONE and (_load or _lifted > 0.0):
		_carry_on(look, stride, speed, delta)
		return
	_hand.show()
	var wanted := holding if show_them and not _load and not _ladder else Item.NONE
	if is_digging and show_them:
		wanted = Item.SHOVEL
	elif is_nailing and show_them:
		wanted = Item.HAMMER
	elif is_gunning and show_them:
		wanted = Item.LINSTOCK
	if wanted != _shown:
		_swing = []
		_raised = move_toward(_raised, 0.0, delta * 6.5)
		if _raised == 0.0:
			_take_out(wanted)
	else:
		_raised = move_toward(_raised, 1.0 if _shown != Item.NONE else 0.0, delta * 4.5)
	visible = _raised > 0.0 and _shown != Item.NONE
	_update_torch()
	if not visible:
		_trail.clear()
		return

	if reloading > 0.0 and _raised > 0.9:
		reloading = maxf(reloading - delta, 0.0)
		if reloading == 0.0:
			ready_to_fire.emit()
	_move(delta)
	_pose = _steady
	_add_life(look, stride, speed, delta)
	_hand.transform = _pose
	_move_left_hand(delta)
	for side in 2:
		_place_arm(side)
	_update_trail(delta)


## One hand after the other, from rung to rung. Past the top one there's a post on each side to hold.
func _climb_on(delta: float) -> void:
	var is_busy := _ladder != null and _let_up < 0.45
	_holding_on = move_toward(_holding_on, float(is_busy), delta * 5.0)
	visible = _holding_on > 0.0
	_lifted = 0.0 # whatever you were carrying is over your shoulder
	_raised = 0.0
	_update_torch()
	for part: Node3D in [_hand, _rod, _dirt, _load_model]:
		part.hide()
	if _ladder:
		var to_eye: Transform3D = get_parent().global_transform.affine_inverse() * _ladder.global_transform
		var top := _ladder.tall - 0.02
		for side in 2:
			var way := -1.0 if side == 0 else 1.0
			var high := Ladder.hold(_climbed - top, 1 - side, 2.02)
			var on_post := smoothstep(0.0, 0.3, high)
			var moving := absf(fposmod((_climbed - top + 2.02 + (1 - side) * Ladder.RUNG) / (Ladder.RUNG * 2.0), 1.0) - 0.2) / 0.2
			var spot := Vector3(way * 0.15, high, 0.07 * maxf(1.0 - moving * moving, 0.0))
			spot = spot.lerp(Vector3(way * Ladder.POSTS.x, minf(high, Ladder.POST_HIGH - 0.1), Ladder.POSTS.z), on_post)
			var along := Vector3(-way, 0.0, 0.0).slerp(Vector3.UP, on_post * 0.98 + 0.01)
			var grip := _reach(to_eye * (spot + Vector3.UP * top), to_eye.basis.orthonormalized() * along, ELBOWS[side])
			if side == 0:
				_left_pose = grip
			else:
				_pose = grip
	var low := (1.0 - _holding_on) * (1.0 - _holding_on)
	for side in 2:
		_bones[side].show()
		_arms[side].show()
		_fists[side].mesh = ON_A_RUNG[side]
	_elbow = ELBOWS[1]
	_ram = 0.0
	var poses: Array[Transform3D] = [_left_pose, _pose]
	_left_pose.origin += Vector3(-0.08, -0.6, 0.1) * low
	_pose.origin += Vector3(0.08, -0.6, 0.1) * low
	for side in 2:
		if (_pose if side == 1 else _left_pose).origin.z > -0.16: # you've climbed past it
			_bones[side].hide()
			_arms[side].hide()
		_place_arm(side)
	_left_pose = poses[0]
	_pose = poses[1]
	_steady = _pose
	_trail.clear()
	(_streak.mesh as ImmediateMesh).clear_surfaces()


## Both arms round something big.
func _carry_on(look: Vector2, stride: float, speed: float, delta: float) -> void:
	_lifted = move_toward(_lifted, 1.0 if _load else 0.0, delta * (3.4 if _load else 6.0))
	visible = _lifted > 0.0
	_update_torch()
	for part: Node3D in [_hand, _rod, _dirt]:
		part.hide()
	_load_model.visible = _load != null
	for side in 2:
		_bones[side].show()
		_arms[side].show()
		_fists[side].mesh = CARRYING[side]
	_raised = _lifted
	_keep_dry = move_toward(_keep_dry, float(is_swimming), delta * 3.0)
	_steady = Transform3D(Basis.IDENTITY, Vector3(0.0, -LOAD_TOP - _load_size.y + 0.15 * _keep_dry, -LOAD_AWAY - 0.12 * _keep_dry))
	_pose = _steady
	_add_life(look, stride, speed, delta)
	_load_model.transform = _pose
	var middle := _pose
	var palms := Basis(Vector3.RIGHT, PI * 0.5 + 0.12)
	var high := _load_size.y - (0.055 if _load_size.x > 0.7 else 0.15) # your fingers go over the top of a wide one
	for side in 2:
		var way := -1.0 if side == 0 else 1.0
		var out := 0.014 + (0.1 if not _load else 0.0) # they come apart when you've let go
		var palm := middle * Transform3D(Basis(Vector3.UP, way * 0.1) * palms, Vector3(way * (_load_size.x * 0.5 + out), high, 0.1))
		if side == 0:
			_left_pose = palm
		else:
			_pose = palm
	_elbow = ELBOWS[1]
	_ram = 0.0
	for side in 2:
		_place_arm(side)
	_trail.clear()
	(_streak.mesh as ImmediateMesh).clear_surfaces()
	_raised = 0.0


## Works out the pose, not counting the swaying.
func _move(delta: float) -> void:
	_dirt.visible = false
	if is_nailing and _shown == Item.HAMMER and can_swing():
		swing(NAILING, 2)
		swings -= 1 # nobody needs to see this one
	if _swing:
		var before := _swing_time
		_swing_time += delta / _swing_seconds
		_steady = _sample(_swing, _swing_time)
		_elbow = _sample_elbow(_swing, _swing_time)
		if before < STRIKE and _swing_time >= STRIKE:
			struck.emit()
		if _swing_time >= 1.0:
			_swing = []
			_since_swing = 0.0
		return
	var is_sighting := is_aiming and _shown in LEFT_FISTS and reloading == 0.0
	_elbow = _elbow.lerp(AIMING_ELBOW if is_sighting else ELBOWS[1], 1.0 - exp(-13.0 * delta))
	_sighting = lerpf(_sighting, float(is_sighting), 1.0 - exp(-13.0 * delta))
	if is_digging and _shown == Item.SHOVEL:
		_steady = _steady.interpolate_with(_dig_pose(delta), 1.0 - exp(-16.0 * delta))
		return
	_dig = 0.9
	var goal := _rest()
	if is_blocking and _shown not in ItemMaker.MUZZLES:
		goal = _grip(Vector3(0.13, -0.13, -0.5), Vector3(-0.88, 0.45, -0.18), Vector3(-0.1, 0.15, -1.0))
	elif is_aiming and _shown in ItemMaker.MUZZLES and reloading == 0.0:
		goal = _grip(Vector3(0.0, -0.13 if _shown == Item.MUSKET else -0.138, -0.3), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, -1.0)) if _shown in LEFT_FISTS else _grip(Vector3(0.0, -0.142, -0.44), Vector3(0.0, 1.0, 0.03), Vector3(0.0, 0.03, -1.0))
	elif reloading > 0.0:
		goal = _reload_pose()
	_steady = _steady.interpolate_with(goal, 1.0 - exp(-13.0 * delta))


## Breathing, footsteps, lagging behind when you turn, and getting knocked about.
func _add_life(look: Vector2, stride: float, speed: float, delta: float) -> void:
	var turned := Vector2(wrapf(look.x - _last_look.x, -180.0, 180.0), look.y - _last_look.y)
	_last_look = look
	_sway = _sway.lerp((turned / maxf(delta, 0.001) * 0.0002).limit_length(0.07), 1.0 - exp(-9.0 * delta))
	var hold_still := 0.3 if is_aiming else 1.0
	var pace := clampf(speed / 4.6, 0.0, 1.5) * hold_still
	_pose.origin += Vector3(0.012 * pace * sin(stride * PI), -0.012 * pace * absf(cos(stride * PI)) + 0.004 * hold_still * sin(_time * 1.7), 0.0)
	_pose.origin += Vector3(_sway.x, -_sway.y, 0.0) * hold_still
	_pose.basis = Basis(Vector3.UP, _sway.x * 1.4) * Basis(Vector3.RIGHT, _sway.y * 1.4 + 0.012 * hold_still * sin(_time * 1.7 + 0.8)) * _pose.basis
	_jolt = _jolt.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * delta))
	_pose.origin += _jolt
	_kick = move_toward(_kick, 0.0, delta * 3.2)
	var push := _kick * _kick
	_pose.origin += Vector3(0.0, 0.035, 0.11) * push
	_pose.basis = Basis(Vector3.RIGHT, 0.42 * push) * _pose.basis
	var low := 1.0 - _raised * _raised * (3.0 - 2.0 * _raised)
	_pose.origin += Vector3(0.05, -0.62, 0.08) * low
	_pose.basis = Basis(Vector3.RIGHT, -0.7 * low) * _pose.basis


# --- Poses ----------------------------------------------------------------------------

## Where your right hand is, which way the thing in it points and which way its edge faces.
static func _grip(place: Vector3, point: Vector3, edge: Vector3) -> Transform3D:
	var z := -point.normalized()
	var y := -edge.slide(z).normalized()
	return Transform3D(Basis(y.cross(z), y, z), place)


## The same, with the edge facing the way it would for an arm that comes from `elbow`. A wrist only
## bends so far, so swings need this to look right. `turn` twists the edge a bit, in degrees.
static func _reach(place: Vector3, point: Vector3, elbow: Vector3, turn := 0.0) -> Transform3D:
	return _grip(place, point, (place - elbow).rotated(point.normalized(), deg_to_rad(turn)))


func _rest() -> Transform3D:
	match _shown:
		Item.SHOVEL: return _grip(Vector3(0.23, -0.3, -0.36), Vector3(-0.42, 0.02, -0.9), Vector3(0.1, 1.0, 0.0))
		Item.TORCH: return _grip(Vector3(0.34, -0.36, -0.62), Vector3(-0.14, 0.95, -0.27), Vector3(-0.4, -0.1, -0.9))
		Item.PISTOL, Item.TWIN_PISTOL: return _grip(Vector3(0.19, -0.21, -0.48), Vector3(0.05, 1.0, 0.02), Vector3(-0.07, 0.04, -1.0))
		Item.PIKE, Item.TRIDENT: return _grip(Vector3(0.25, -0.33, -0.3), Vector3(-0.13, 0.11, -1.0), Vector3.UP)
		Item.BLUNDERBUSS, Item.MUSKET, Item.HELLMOUTH, Item.STORM_GUN, Item.HARPOON_GUN: return _grip(Vector3(0.18, -0.23, -0.34), Vector3(0.05, 1.0, 0.0), Vector3(-0.13, 0.03, -1.0))
		Item.LINSTOCK: return _grip(Vector3(0.3, -0.3, -0.5), Vector3(-0.22, 0.62, -0.72), Vector3(-0.4, -0.3, -0.9))
		Item.AXE, Item.FORGE_HAMMER, Item.HAMMER: return _grip(Vector3(0.28, -0.29, -0.52), Vector3(-0.2, 0.88, -0.44), Vector3(-0.35, -0.4, -0.85))
	return _grip(Vector3(0.28, -0.27, -0.54), Vector3(-0.26, 0.85, -0.46), Vector3(-0.35, -0.45, -0.85))


## Three swings: from the right, from the left, and down from above.
func _swings() -> Array:
	if _shown in ItemMaker.POLES:
		return [_make_thrust(Vector3(0.16, -0.24, -0.86), Vector3(-0.05, 0.05, -1.0)), _make_thrust(Vector3(0.1, -0.17, -0.84), Vector3(-0.02, -0.02, -1.0)), _make_thrust(Vector3(0.19, -0.3, -0.88), Vector3(-0.07, 0.13, -1.0))]
	return [
		_make_swing([
			[0.24, Vector3(0.4, -0.08, -0.48), Vector3(0.66, 0.72, 0.24), Vector3(0.44, -0.62, 0.08), 0.0, 0.6],
			[0.4, Vector3(0.1, -0.3, -0.62), Vector3(-0.06, 0.68, -0.73), Vector3(0.42, -0.48, 0.15), 20.0, 1.6],
			[0.54, Vector3(-0.22, -0.35, -0.5), Vector3(-0.86, 0.42, -0.3), Vector3(0.36, -0.4, 0.1), 40.0, 0.7]]),
		_make_swing([
			[0.24, Vector3(-0.18, -0.18, -0.5), Vector3(-0.86, 0.52, 0.1), Vector3(0.36, -0.6, 0.05), 0.0, 0.6],
			[0.4, Vector3(0.08, -0.31, -0.62), Vector3(0.06, 0.7, -0.71), Vector3(0.25, -0.5, 0.15), -25.0, 1.6],
			[0.54, Vector3(0.38, -0.35, -0.5), Vector3(0.8, 0.46, -0.4), Vector3(0.14, -0.5, 0.1), -35.0, 0.7]]),
		_make_swing([
			[0.27, Vector3(0.24, 0.04, -0.46), Vector3(0.18, 0.74, 0.65), Vector3(0.42, -0.45, 0.0), 0.0, 0.6],
			[0.42, Vector3(0.1, -0.2, -0.64), Vector3(-0.06, 0.6, -0.8), Vector3(0.36, -0.24, 0.12), 20.0, 1.8],
			[0.56, Vector3(0.05, -0.41, -0.58), Vector3(-0.14, 0.02, -0.99), Vector3(0.42, -0.14, 0.1), 25.0, 0.7]]),
	]


## Back a bit, and then forwards with all your weight behind it.
func _make_thrust(place: Vector3, point: Vector3) -> Array:
	var back := _grip(Vector3(0.31, -0.3, -0.06), Vector3(-0.12, 0.07, -1.0), Vector3.UP)
	var out := _grip(place, point, Vector3.UP)
	return [[0.0, _steady, 1.0, _elbow], [0.22, back, 0.6, Vector3(0.5, -0.5, 0.35)], [0.42, out, 2.0, Vector3(0.38, -0.5, -0.1)], [0.54, out.translated(Vector3(0.0, 0.0, -0.03)), 0.7, Vector3(0.38, -0.5, -0.1)], [1.0, _rest(), -1.8, ELBOWS[1]]]


## Each step is how far through it is, where your hand is, which way it points, where your elbow is,
## how far the edge is twisted, and how it speeds up.
func _make_swing(steps: Array) -> Array:
	var swing := [[0.0, _steady, 1.0, _elbow]]
	for step: Array in steps:
		swing.append([step[0], _reach(step[1], step[2], step[3], step[4]), step[5], step[3]])
	swing.append([1.0, _rest(), -1.8, ELBOWS[1]])
	return swing


## Digs: down into the ground, and up again with some dirt.
func _dig_pose(delta: float) -> Transform3D:
	if floorf(_dig - 0.15) != floorf(_dig - 0.15 + delta * 1.15):
		dug.emit()
	_dig += delta * 1.15
	var turn := fposmod(_dig, 1.0)
	_dirt.visible = turn > 0.3 and turn < 0.78
	return _sample([
		[0.0, _grip(Vector3(0.23, -0.05, -0.42), Vector3(-0.24, -0.56, -0.79), Vector3(0.0, 0.8, -0.6)), 1.0],
		[0.16, _grip(Vector3(0.17, -0.19, -0.66), Vector3(-0.2, -0.6, -0.77), Vector3(0.0, 0.8, -0.6)), 0.5],
		[0.34, _grip(Vector3(0.2, -0.33, -0.5), Vector3(-0.21, -0.33, -0.92), Vector3(0.0, 0.94, -0.34)), -1.6],
		[0.58, _grip(Vector3(0.26, -0.27, -0.36), Vector3(-0.36, -0.06, -0.93), Vector3(0.0, 1.0, 0.0)), -1.6],
		[0.76, _grip(Vector3(0.12, -0.25, -0.44), Vector3(-0.8, 0.02, -0.6), Vector3(-0.3, 0.6, -0.75)), -1.8],
		[1.0, _grip(Vector3(0.23, -0.05, -0.42), Vector3(-0.24, -0.56, -0.79), Vector3(0.0, 0.8, -0.6)), -1.8],
	], turn)


## Lowers the gun and tips it up and to the left, so you can load it from the front and still see
## where you're going. Then levels it again.
func _reload_pose() -> Transform3D:
	var done := 1.0 - reloading / reload_seconds
	if done < 0.08 or done > 0.88:
		return _rest()
	var barrel := Vector3(-0.6, 0.5, -0.62)
	var place := Vector3(0.15, -0.28, -0.45)
	if _shown == Item.MUSKET: # so long that you have to hold it lower
		place = Vector3(0.3, -0.56, -0.24)
	elif _shown in LEFT_FISTS:
		place = Vector3(0.22, -0.42, -0.39)
	return _grip(place, Vector3(0.0, 0.3, 1.0).slide(barrel.normalized()), barrel)


## Your left hand holds the front of things that take two hands, and rams the powder down
## when you reload.
func _move_left_hand(delta: float) -> void:
	var done := 1.0 - reloading / reload_seconds
	_ram = move_toward(_ram, 1.0 if reloading > 0.0 and done > 0.12 and done < 0.84 else 0.0, delta * 5.0)
	var is_out := _shown in LEFT_FISTS or _ram > 0.0
	_bones[0].visible = is_out
	_arms[0].visible = is_out
	_rod.visible = _ram > 0.6
	if not is_out:
		return
	_fists[0].mesh = ROD_FIST if _ram > 0.6 or _shown not in LEFT_FISTS else LEFT_FISTS[_shown]
	_let_go = move_toward(_let_go, 1.0 if _swing and _swing_time < 0.7 and _shown not in ItemMaker.POLES else 0.0, delta * 7.0)
	var low := _grip(ELBOWS[0] + Vector3(0.1, -0.1, -0.3), Vector3.UP, Vector3.FORWARD)
	_left_pose = low
	if _shown in LEFT_FISTS:
		var spot := ItemMaker.LEFT_HAND[_shown]
		var place := Vector3(spot.x, spot.z, -spot.y)
		if _shown == Item.SHOVEL or _shown in ItemMaker.POLES: # a round handle, so it can turn to suit your arm
			_left_pose = _reach(_pose * place, _pose.basis * Vector3.FORWARD, ELBOWS[0])
		else:
			_left_pose = _pose * _grip(place, Vector3.DOWN, Vector3(1.0, 0.0, -0.25))
		_left_pose = _left_pose.interpolate_with(low, smoothstep(0.0, 1.0, _let_go))
	if _ram > 0.0:
		var tip: Vector3 = ItemMaker.MUZZLES[_shown] if _shown in ItemMaker.MUZZLES else Vector3.ZERO
		var out := 0.05 + 0.17 * (0.5 + 0.5 * cos(done * TAU * 4.0))
		var ramming := _pose * _grip(Vector3(tip.x, tip.z - out, -tip.y), Vector3.DOWN, Vector3(1.0, 0.0, 0.5))
		_left_pose = _left_pose.interpolate_with(ramming, smoothstep(0.0, 1.0, _ram))
	_rod.transform = _left_pose


static func _sample(steps: Array, time: float) -> Transform3D:
	var at := _find_step(steps, time)
	return (steps[int(at.x) - 1][1] as Transform3D).interpolate_with(steps[int(at.x)][1], at.y)


static func _sample_elbow(steps: Array, time: float) -> Vector3:
	var at := _find_step(steps, time)
	return (steps[int(at.x) - 1][3] as Vector3).lerp(steps[int(at.x)][3], at.y)


## Which step it's on the way to, and how far it's got, from 0 to 1.
static func _find_step(steps: Array, time: float) -> Vector2:
	for i in range(1, steps.size()):
		if time <= steps[i][0]:
			return Vector2(i, ease((time - steps[i - 1][0]) / (steps[i][0] - steps[i - 1][0]), steps[i][2]))
	return Vector2(steps.size() - 1, 1.0)


# --- Drawing --------------------------------------------------------------------------

func _take_out(item: Item) -> void:
	_put_away[_shown] = Vector2(reloading, reload_seconds)
	_shown = item
	var load_left: Vector2 = _put_away.get(item, Vector2(0.0, 1.0))
	reloading = load_left.x
	reload_seconds = load_left.y
	if item == Item.NONE:
		return
	if not _models.has(item):
		_models[item] = _draw_held(item)
	_model.mesh = _models[item]
	_fists[1].mesh = FISTS[item]
	_steady = _rest()
	_flame.visible = item == Item.TORCH


static func _draw_held(item: Item) -> ArrayMesh:
	var model := MeshMaker.new()
	model.place.basis = Basis(Vector3.RIGHT, -PI * 0.5)
	if item == Item.SHOVEL:
		model.place.basis *= Basis(Vector3.UP, PI) # so you hold it from underneath
	elif item in ItemMaker.POLES:
		model.place.basis *= Basis(Vector3.UP, PI * 0.5) # with the prongs side by side
	ItemMaker.draw(model, item)
	return model.build()


## A sleeve that starts at the wrist and goes up +Y, off the edge of the screen.
static func _draw_arm(is_right: bool) -> ArrayMesh:
	var model := MeshMaker.new(7 if is_right else 8)
	var tube := func(rings: Array[Vector3], folds: float) -> void:
		var rows: Array[PackedVector3Array] = []
		for i in range(rings.size() - 1, -1, -1):
			rows.append(BodyMaker.ring(Vector3(0.0, rings[i].x, 0.0), Vector2(rings[i].y, rings[i].z), 18, 2.0, folds))
		model.shell(rows)
	model.grain = 0.5
	model.use(Surface.LEATHER, Color("5a3d27")) # a leather guard with straps
	tube.call([Vector3(0.064, 0.026, 0.031), Vector3(0.063, 0.0335, 0.0385), Vector3(0.068, 0.0355, 0.0405), Vector3(0.075, 0.0335, 0.0385), Vector3(0.13, 0.0385, 0.043), Vector3(0.19, 0.0435, 0.0475), Vector3(0.196, 0.0455, 0.0495), Vector3(0.202, 0.0435, 0.0475), Vector3(0.203, 0.036, 0.04)] as Array[Vector3], 0.0)
	for y: float in [0.1, 0.162]:
		var wide := lerpf(0.0365, 0.0415, (y - 0.1) / 0.062)
		model.use(Surface.LEATHER, Color("33231a"))
		tube.call([Vector3(y - 0.007, wide, wide + 0.0045), Vector3(y - 0.006, wide + 0.003, wide + 0.0075), Vector3(y + 0.006, wide + 0.003, wide + 0.0075), Vector3(y + 0.007, wide, wide + 0.0045)] as Array[Vector3], 0.0)
		model.use(Surface.POLISHED, ItemMaker.BRASS).box(Vector3((0.7 if is_right else -0.7) * wide, y, 0.8 * wide), Vector3(0.012, 0.018, 0.012), 0.002)
	model.grain = 0.35
	model.use(Surface.CLOTH, SLEEVE)
	tube.call([Vector3(0.186, 0.038, 0.042), Vector3(0.192, 0.049, 0.053), Vector3(0.215, 0.0585, 0.062), Vector3(0.26, 0.063, 0.066), Vector3(0.32, 0.062, 0.066), Vector3(0.4, 0.064, 0.068), Vector3(0.5, 0.063, 0.067), Vector3(0.65, 0.066, 0.07), Vector3(1.0, 0.075, 0.08), Vector3(1.8, 0.095, 0.1)] as Array[Vector3], 0.05)
	return model.build()


## Puts a hand round what it's holding, and joins it to an arm that comes from your elbow.
func _place_arm(side: int) -> void:
	if not _arms[side].visible:
		return
	var fist := _fists[side].mesh
	var hold: Transform3D = fist.get_meta("hold")
	var hinge: Transform3D = fist.get_meta("hinge")
	var hand := (_pose if side == 1 else _left_pose) * hold
	var up := hand.basis.y
	var elbow := _elbow if side == 1 else ELBOWS[0].lerp(RAMMING_ELBOW, smoothstep(0.0, 1.0, _ram))
	var to_elbow := (elbow - hand.origin).normalized()
	var bent := up.angle_to(to_elbow)
	var most := lerpf(MOST_BENT, MOST_BENT_AIMING, _sighting) if side == 1 else MOST_BENT
	if bent > most:
		to_elbow = up.slerp(to_elbow, most / bent)
	var arm := Transform3D(Basis(Quaternion(up, to_elbow)) * hand.basis, hand.origin)
	_arms[side].transform = arm
	_bones[side].set_bone_pose(0, hand)
	_bones[side].set_bone_pose(1, arm)
	var squeeze := Basis(Vector3.RIGHT, -0.3 * smoothstep(0.55, 1.0, _kick) if side == 1 else 0.0)
	_bones[side].set_bone_pose(2, hand * hinge * Transform3D(squeeze, Vector3.ZERO) * hinge.affine_inverse())


func _update_torch() -> void:
	var is_lit := visible and _shown == Item.TORCH
	_torch.visible = is_lit
	_fill.visible = is_lit
	if not is_lit:
		return
	var eye: Transform3D = get_parent().global_transform
	var flicker := 0.86 + 0.14 * sin(_time * 11.0) * sin(_time * 7.3) + 0.05 * sin(_time * 23.0)
	_torch.global_position = eye * (Vector3(0.22, 0.28, -0.55) + Vector3(sin(_time * 9.0), sin(_time * 12.0), 0.0) * 0.012)
	_torch.light_energy = 3.0 * flicker * lerpf(0.12, 1.0, Weather.darkness)
	_fill.global_position = eye * (Vector3(0.1, 0.3, -0.45) * SMALL)
	_fill.light_energy = 0.12 * flicker


## The streak a blade leaves in the air.
func _update_trail(delta: float) -> void:
	for spot in _trail:
		spot[2] += delta
	while _trail and _trail[0][2] > 0.13:
		_trail.pop_front()
	var blade: Vector2 = ItemMaker.BLADES.get(_shown, Vector2.ZERO)
	if _swing and _swing_time > 0.27 and _swing_time < 0.56 and blade.y > 0.0:
		_trail.append([_pose * Vector3(0.0, 0.0, -blade.x), _pose * Vector3(0.0, 0.0, -blade.y), 0.0])
	var mesh: ImmediateMesh = _streak.mesh
	mesh.clear_surfaces()
	if _trail.size() < 2:
		return
	var color := ItemMaker.CURSED if _shown == Item.DEAD_MANS_BLADE else Color("ffa64d") if _shown == Item.TORCH else Color("e8f0f4")
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _trail.size():
		var fade: float = float(i) / (_trail.size() - 1) * (1.0 - _trail[i][2] / 0.13)
		mesh.surface_set_color(Color(color, 0.0))
		mesh.surface_add_vertex(_trail[i][0])
		mesh.surface_set_color(Color(color, fade * 0.5))
		mesh.surface_add_vertex(_trail[i][1])
	mesh.surface_end()
