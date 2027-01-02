@tool
class_name Person
extends Node3D
## A person or a skeleton. They face -Z. Set `pose` to change what they're doing. The same
## look_seed always gives the same face and clothes.

signal struck # their hammer came down

const Kind := Outfit.Kind
const Item := Outfit.Item
enum Pose { STAND, WALK, HAMMER, STEER, HAUL, WAVE, CHEER, SIT, RISE, GUARD, SWING, AIM, RELOAD, REEL, BLOCK, DIG, SWIM, LEAP, LIE, CARRY, CLIMB, NAIL, GUN, POINT }

const Joint := Figure.Joint
const WHEEL := Vector3(0.49, 0.92, -0.5) # its radius, how high it is, and where
const SEE := 170.0 # metres
const MOVE := 110.0
const FACE := 16.0 # metres. Further away than this you can't see them blink.
const BLINK := 0.17 # seconds
const LOOKS := {Kind.SAILOR: 14, Kind.SKELETON: 7, Kind.CAPTAIN: 14} # how many different ones there are, so they can share

@export var kind := Kind.VILLAGER
@export var look_seed := 1
@export var pose := Pose.STAND
## Only for skeletons: 1 is a deckhand, 5 is a captain, 6 has been in a fire, and 7 to 10 have been in the sea. 11 is the king's doorman.
@export_range(1, 11) var rank := 1
@export var holding := Item.NONE:
	set(value):
		_is_dressed = _is_dressed and value == holding
		holding = value
## Metres per second, so the legs move at the right rate. Below 0 is backwards.
var pace := 1.3
## Turns their head towards this place while `is_watching` is true.
var watching := Vector3.ZERO
var is_watching := false
var is_talking := false
var is_acting := false # they're in a scene, so nobody else may tell them what to do
var voice := "" # whose recordings they talk with, like "mags"
var mouth := -1.0 # how far open, from 0 to 1. Below 0 it moves by itself while they're talking.

# These are for fighting, and FightMoves explains them.
var progress := 0.0 # how far through a swing they are, or how far up a ladder
var which_swing := 0
var way := Vector2(0.0, 1.0) # where they're stepping while on guard, as right and forwards
var aim_up := 0.0 # radians
var kick := 0.0

var figure := Figure.new()

var _skin := MeshInstance3D.new()
var _is_dressed := false # false while what they should look like is still being drawn
var _random := RandomNumberGenerator.new()
var _time := 0.0
var _stride := 0.0
var _beat := 0.0
var _away := 0.0 # metres from the camera
var _next_look := 0.0
var _glance := 0.0
var _head_turn := Vector2.ZERO # up, and round
var _waited := 0.0 # seconds since they last moved
var _gesture := ""
var _gesture_time := 0.0
var _face := Gestures.Face.new() # what the gesture wants
var _head_extra := Vector3.ZERO
var _brows := 0.0
var _lids := 0.0
var _jaw := 0.0
var _next_blink := 1.0

# Drawing someone takes a while, so it happens on another thread. It's one person at a time,
# whoever's closest first: Godot can get stuck when you quit if there's a queue of tasks left.
# People who look the same share a mesh.
static var _meshes: Dictionary[int, ArrayMesh] = {}
static var _orders: Dictionary[int, Order] = {}
static var _next := 0 # which one is being drawn
static var _task := -1


## Somebody who needs drawing.
class Order:
	var kind: Kind
	var look_seed: int
	var rank: int
	var holding: Item
	var away := 0.0 # metres from the camera
	var result: SurfaceTool

	func draw() -> void:
		result = Person._draw(kind, look_seed, rank, holding)


static func make(of_kind: Kind, with_seed: int, starting_pose := Pose.STAND) -> Person:
	var person := Person.new()
	person.kind = of_kind
	person.look_seed = with_seed % LOOKS.get(of_kind, 1000000)
	person.pose = starting_pose
	if of_kind in [Kind.SHIPWRIGHT, Kind.SMITH]:
		person.holding = Item.HAMMER
	return person


## Gets somebody drawn who'll be needed soon. `away` is how many metres from you they'll be.
static func prepare(of_kind: Kind, with_seed: int, of_rank := 1, item := Item.NONE, away := 0.0) -> void:
	var key := hash([of_kind, with_seed, of_rank, item])
	if _meshes.has(key):
		return
	if not _orders.has(key):
		var order := Order.new()
		order.kind = of_kind
		order.look_seed = with_seed
		order.rank = of_rank
		order.holding = item
		_orders[key] = order
	_orders[key].away = away


## Collects whoever has just been drawn, and starts on the next one.
static func keep_drawing() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_meshes[_next] = _orders[_next].result.commit()
		_orders.erase(_next)
		return
	var closest := INF
	for key in _orders:
		if _orders[key].away < closest:
			closest = _orders[key].away
			_next = key
	if closest < INF:
		_task = WorkerThreadPool.add_task(_orders[_next].draw)


## Waits for whoever's being drawn, because the game's about to close.
static func stop_drawing() -> void:
	if _task >= 0:
		Errands.finish(_task)
		_task = -1


static func _draw(of_kind: Kind, with_seed: int, of_rank: int, item: Item) -> SurfaceTool:
	var model := MeshMaker.new(with_seed)
	if of_kind == Kind.SKELETON:
		SkeletonMaker.draw(model, with_seed, of_rank, item)
	else:
		BodyMaker.draw(model, Outfit.new(of_kind, with_seed), item)
	return model.prepare()


func _ready() -> void:
	_random.seed = look_seed * 7919
	_time = _random.randf() * 10.0
	scale = Vector3.ONE * (_random.randf_range(0.96, 1.05) if kind == Kind.SKELETON else Outfit.new(kind, look_seed).tall)
	if rank == 5:
		scale *= 1.14
	add_child(figure)
	_skin.visibility_range_end = SEE
	_skin.extra_cull_margin = 0.6
	figure.add_child(_skin)
	_animate(10.0)


func _process(delta: float) -> void:
	if not _orders.is_empty():
		keep_drawing()
	_time += delta
	_waited += delta
	_next_look -= delta
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if _next_look <= 0.0:
		_next_look = _random.randf_range(0.5, 0.9)
		_away = camera.global_position.distance_to(global_position)
		if _random.randf() < 0.3:
			_glance = _random.randf_range(-0.7, 0.7)
		if not _is_dressed and _away < SEE:
			_get_dressed()
	if _away > MOVE or _skin.mesh == null:
		return
	# Moving less often looks the same from far away, or when nobody can see them.
	var is_seen := _away < 8.0 or camera.is_position_in_frustum(global_position + Vector3.UP)
	if _waited >= (_away * 0.0009 if is_seen else 0.3):
		_animate(_waited)
		_waited = 0.0


## Puts their body on if it's ready, or asks for it.
func _get_dressed() -> void:
	var key := hash([kind, look_seed, rank, holding])
	if _meshes.has(key):
		_skin.mesh = _meshes[key]
		_skin.skeleton = NodePath("..")
		_is_dressed = true
		return
	prepare(kind, look_seed, rank, holding, _away)
	_next_look = 0.05


## Makes their body right now. Normally it happens by itself when you get close.
func build() -> void:
	var key := hash([kind, look_seed, rank, holding])
	if not _meshes.has(key):
		_meshes[key] = _draw(kind, look_seed, rank, holding).commit()
	_get_dressed()


## Knocks a skeleton to pieces. After this, call figure.tumble() each frame.
func come_apart(push: Vector3) -> void:
	_skin.extra_cull_margin = 6.0
	figure.scatter(figure.global_basis.inverse() * push)


## Does one of the things in Gestures. An empty one stops whatever they were doing.
func is_doing(any_of: Array[String]) -> bool:
	return _gesture in any_of


func gesture(which: String) -> void:
	_gesture = which if Gestures.has(which) else ""
	_gesture_time = 0.0


# --- Moving ---------------------------------------------------------------------------

func _animate(delta: float) -> void:
	figure.relax()
	var quickness := 10.0
	match pose:
		Pose.STAND: _stand()
		Pose.WALK:
			_walk(delta)
			quickness = 18.0
		Pose.HAMMER: _hammer()
		Pose.NAIL: _nail()
		Pose.GUN: _tend_gun()
		Pose.POINT: _point()
		Pose.STEER: _steer()
		Pose.HAUL: _haul()
		Pose.WAVE:
			_stand()
			figure.reach(true, Vector3(0.44 + 0.15 * sin(_time * 7.5), 1.93, -0.12), Vector3(1.0, -0.3, 0.1))
		Pose.CHEER: _cheer()
		Pose.SIT: _sit()
		Pose.RISE: FightMoves.rise(figure, progress, _time)
		Pose.GUARD:
			_stride = fposmod(_stride + delta * pace * 3.4, TAU)
			FightMoves.guard(figure, _stride, way, pace, _time, holding in ItemMaker.POLES)
		Pose.SWING:
			FightMoves.swing(figure, which_swing + (FightMoves.THRUST if holding in ItemMaker.POLES and which_swing != FightMoves.SLAM else 0), progress)
			quickness = 40.0
		Pose.AIM: FightMoves.aim(figure, aim_up, kick, holding in ItemMaker.LONG_GUNS)
		Pose.RELOAD: FightMoves.load_gun(figure, _time)
		Pose.REEL:
			FightMoves.reel(figure, progress, 1.0 if which_swing == 1 else -1.0)
			quickness = 25.0
		Pose.BLOCK:
			_stride = fposmod(_stride + delta * pace * 3.4, TAU)
			CaptainMoves.block(figure, _stride, way, pace, _time)
			quickness = 22.0
		Pose.DIG: CaptainMoves.dig(figure, _time)
		Pose.SWIM: CaptainMoves.swim(figure, pace, _time)
		Pose.LEAP: CaptainMoves.leap(figure)
		Pose.CLIMB:
			CaptainMoves.climb(figure, progress)
			quickness = 22.0
		Pose.CARRY:
			if absf(pace) > 0.4:
				_walk(delta)
			else:
				_stand()
			CaptainMoves.carry(figure)
			quickness = 16.0
		Pose.LIE:
			CaptainMoves.lie(figure, _time)
			quickness = 6.0
	_face = Gestures.Face.new()
	if _gesture != "":
		_gesture_time += delta
		if Gestures.ALL[_gesture] > 0.0 and _gesture_time > Gestures.ALL[_gesture]:
			_gesture = ""
		elif pose in [Pose.STAND, Pose.SIT]:
			_face = Gestures.pose(figure, _gesture, _gesture_time, pose == Pose.SIT)
			quickness = 9.0
	figure.settle(1.0 - exp(-quickness * delta))
	_look_around(delta)
	if _away < FACE:
		_move_face(delta)


func _stand() -> void:
	var sway := sin(_time * 0.8)
	var breath := sin(_time * 1.8)
	var slouch := 0.16 if kind == Kind.SKELETON else 0.0
	figure.bend(Joint.HIPS, 0.0, 0.04 * sway, 0.018 * sway)
	figure.bend(Joint.CHEST, -0.02 - slouch + 0.014 * breath, 0.0, -0.03 * sway)
	figure.move_hips(Vector3(0.016 * sway, 0.0, 0.0))
	figure.bend(Joint.LEG_L, 0.03 + slouch * 0.5, 0.0, -0.05)
	figure.bend(Joint.LEG_R, -0.01 + slouch * 0.9, 0.0, 0.06)
	figure.bend(Joint.KNEE_L, -0.06 - slouch)
	figure.bend(Joint.KNEE_R, -0.04 - slouch * 1.6)
	figure.flatten_feet()
	figure.stand_on_feet()
	figure.bend(Joint.ARM_L, 0.05 + slouch + 0.02 * breath, 0.0, -0.1)
	figure.bend(Joint.ELBOW_L, 0.2 + slouch)
	figure.bend(Joint.ARM_R, 0.03 + slouch + 0.02 * breath, 0.0, 0.1)
	figure.bend(Joint.ELBOW_R, 0.24 + slouch)
	if is_talking and holding == Item.NONE:
		_talk_with_hands(Vector3.ZERO)
	elif holding != Item.NONE:
		figure.reach(true, Vector3(0.27, 0.95, -0.2), Vector3(0.4, -0.6, 1.0))


## A hand goes out on some of the beats, and sometimes both do.
func _talk_with_hands(low: Vector3) -> void:
	var beat := floori(_time / 1.1)
	var roll := hash([look_seed, beat]) % 7
	var lift := 0.04 * sin(_time * 5.1)
	if roll in [0, 1, 4]:
		figure.reach(true, Vector3(0.27 + 0.03 * roll, 1.16 + lift, -0.34) + low, Vector3(0.6, -1.0, 0.2))
	if roll in [1, 3]:
		figure.reach(false, Vector3(-0.3, 1.13 - lift, -0.32) + low, Vector3(0.6, -1.0, 0.2))


func _walk(delta: float) -> void:
	# How far the legs swing depends on the pace, and how fast depends on both, so that feet
	# don't slide along the ground.
	var swing := clampf(0.25 + absf(pace) * 0.12, 0.25, 0.7)
	_stride = fposmod(_stride + delta * TAU * pace / (3.68 * sin(swing)), TAU)
	var run := smoothstep(2.0, 4.0, pace)
	for i in 2:
		var turn := _stride + i * PI
		var leg := Joint.LEG_L if i == 0 else Joint.LEG_R
		figure.bend(leg, swing * sin(turn) + 0.08 + 0.12 * run, 0.0, -0.03 if i == 0 else 0.03)
		figure.bend(leg + 1, -0.12 - 0.1 * run - (0.85 + 0.6 * run) * pow(maxf(cos(turn - 0.25), 0.0), 1.4))
	var beat := sin(_stride)
	figure.bend(Joint.HIPS, -0.03 - 0.1 * run, 0.09 * beat, 0.03 * cos(_stride))
	figure.bend(Joint.CHEST, -0.04 - 0.09 * run - (0.12 if kind == Kind.SKELETON else 0.0), -0.2 * beat, -0.03 * cos(_stride))
	figure.flatten_feet(0.8)
	figure.stand_on_feet(0.05 * run * absf(cos(_stride)))
	var arms := swing * (0.85 + 0.3 * run)
	figure.bend(Joint.ARM_L, -arms * beat, 0.0, -0.1)
	figure.bend(Joint.ELBOW_L, 0.28 + 1.0 * run + 0.25 * maxf(-beat, 0.0))
	if holding == Item.NONE:
		figure.bend(Joint.ARM_R, arms * beat, 0.0, 0.1)
		figure.bend(Joint.ELBOW_R, 0.28 + 1.0 * run + 0.25 * maxf(beat, 0.0))
	else:
		figure.reach(true, Vector3(0.27, 0.98 + 0.03 * beat, -0.2 + 0.08 * beat), Vector3(0.4, -0.6, 1.0))


func _hammer() -> void:
	var beat := fmod(_time * 1.1, 1.0)
	if beat < _beat:
		struck.emit()
	_beat = beat
	var up := smoothstep(0.0, 0.7, beat) if beat < 0.75 else 1.0 - (beat - 0.75) * 4.0
	figure.bend(Joint.HIPS, -0.08)
	figure.bend(Joint.CHEST, -0.2 + 0.1 * up, 0.14 * up)
	figure.bend(Joint.LEG_L, 0.32, 0.0, -0.06)
	figure.bend(Joint.LEG_R, -0.1, 0.0, 0.08)
	figure.bend(Joint.KNEE_L, -0.35)
	figure.bend(Joint.KNEE_R, -0.12)
	figure.flatten_feet()
	figure.stand_on_feet()
	figure.reach(true, Vector3(0.13, 1.02, -0.46).lerp(Vector3(0.3, 1.6, -0.16), up), Vector3(1.0, -0.6, 0.5))
	figure.reach(false, Vector3(-0.13, 1.0, -0.42), Vector3(0.8, -0.8, 0.3))


## The same, but down on one knee with the nail in the deck.
func _nail() -> void:
	var beat := fmod(_time * 1.5, 1.0)
	if beat < _beat:
		struck.emit()
	_beat = beat
	var up := smoothstep(0.0, 0.7, beat) if beat < 0.75 else 1.0 - (beat - 0.75) * 4.0
	figure.move_hips(Vector3(0.0, -0.46, 0.1))
	figure.bend(Joint.HIPS, -0.25)
	figure.bend(Joint.CHEST, -0.42 + 0.1 * up, 0.12 * up)
	figure.bend(Joint.LEG_L, 1.62, 0.0, -0.14)
	figure.bend(Joint.KNEE_L, -1.72)
	figure.bend(Joint.LEG_R, 0.42, 0.0, 0.08)
	figure.bend(Joint.KNEE_R, -1.95)
	figure.reach(true, Vector3(0.1, 0.2, -0.56).lerp(Vector3(0.28, 0.86, -0.34), up), Vector3(1.0, -0.4, 0.5))
	figure.reach(false, Vector3(-0.12, 0.12, -0.52), Vector3(1.0, -0.6, 0.3))


## Crouched behind a cannon, sighting along it, with a match in the right hand.
## Straight ahead, for as long as it takes.
func _point() -> void:
	_stand()
	var breath := sin(_time * 1.5)
	figure.bend(Joint.CHEST, -0.1)
	figure.reach(true, Vector3(0.27, 1.6 + 0.012 * breath, -0.6), Vector3(0.8, -1.0, 0.2))
	figure.reach(false, Vector3(-0.1, 1.04, 0.17), Vector3(1.0, -0.3, 0.6))


func _tend_gun() -> void:
	var breath := sin(_time * 1.6)
	figure.move_hips(Vector3(0.0, -0.13, 0.06))
	figure.bend(Joint.HIPS, -0.18)
	figure.bend(Joint.CHEST, -0.34 + 0.02 * breath, -0.12)
	figure.bend(Joint.LEG_L, 0.72, 0.0, -0.12)
	figure.bend(Joint.KNEE_L, -0.85)
	figure.bend(Joint.LEG_R, 0.1, 0.0, 0.14)
	figure.bend(Joint.KNEE_R, -0.72)
	figure.flatten_feet()
	figure.stand_on_feet()
	figure.reach(true, Vector3(0.36, 1.02 + 0.015 * breath, -0.3), Vector3(1.0, -0.6, 0.3))
	figure.reach(false, Vector3(-0.16, 0.76, -0.46), Vector3(0.9, -0.7, 0.2))


## Hands on a ship's wheel in front of them.
func _steer() -> void:
	_stand()
	var turn := 0.25 * sin(_time * 0.7)
	for side: float in [-1.0, 1.0]:
		var angle := 1.0 * side + turn
		var spot := Vector3(sin(angle) * WHEEL.x, WHEEL.y + cos(angle) * WHEEL.x, WHEEL.z)
		figure.reach(side > 0.0, spot / scale.y, Vector3(0.7, -1.0, 0.2))


func _haul() -> void:
	var pull := sin(_time * 2.2)
	figure.bend(Joint.HIPS, 0.06 + 0.05 * pull)
	figure.bend(Joint.CHEST, 0.05 + 0.09 * pull, 0.14 * pull)
	figure.bend(Joint.LEG_L, 0.3, 0.0, -0.08)
	figure.bend(Joint.LEG_R, -0.22, 0.0, 0.1)
	figure.bend(Joint.KNEE_L, -0.42 + 0.1 * pull)
	figure.bend(Joint.KNEE_R, -0.14)
	figure.flatten_feet()
	figure.stand_on_feet()
	figure.reach(true, Vector3(0.05, 1.42 + 0.2 * pull, -0.42), Vector3(1.0, -0.7, 0.2))
	figure.reach(false, Vector3(-0.01, 1.2 - 0.2 * pull, -0.4), Vector3(1.0, -0.7, 0.2))


func _cheer() -> void:
	var hop := absf(sin(_time * 5.5))
	_stand()
	for leg: int in [Joint.LEG_L, Joint.LEG_R]:
		figure.bend(leg, 0.45 * (1.0 - hop), 0.0, -0.07 if leg == Joint.LEG_L else 0.07)
		figure.bend(leg + 1, -0.85 * (1.0 - hop))
	figure.flatten_feet(1.0 - 0.5 * hop)
	figure.stand_on_feet(0.18 * hop)
	for right: bool in [false, true]:
		var side := 1.0 if right else -1.0
		figure.reach(right, Vector3(0.3 * side, 1.86 + 0.16 * hop, -0.08 + 0.06 * sin(_time * 11.0 + side)), Vector3(1.0, -0.4, 0.2))


func _sit() -> void:
	var breath := sin(_time * 1.8)
	figure.move_hips(Vector3(0.0, -0.47, 0.06))
	figure.bend(Joint.HIPS, 0.1)
	figure.bend(Joint.CHEST, -0.32 + 0.015 * breath)
	for side: float in [-1.0, 1.0]:
		var leg := Joint.LEG_R if side > 0.0 else Joint.LEG_L
		figure.bend(leg, 1.48 + 0.06 * side, 0.0, 0.16 * side)
		figure.bend(leg + 1, -1.62)
		figure.reach(side > 0.0, Vector3(0.13 * side, 0.52, -0.36), Vector3(1.0, -0.6, 0.2))
	figure.flatten_feet()
	if is_talking:
		_talk_with_hands(Vector3(0.0, -0.42, -0.02))


func _look_around(delta: float) -> void:
	var to := Vector2(0.0, _glance)
	if is_watching:
		var place := to_local(watching) - Vector3(0.0, 1.62, 0.0)
		to = Vector2(clampf(atan2(place.y, Vector2(place.x, place.z).length()), -0.5, 0.5), clampf(atan2(-place.x, -place.z), -1.15, 1.15))
	_head_turn = _head_turn.lerp(to, 1.0 - exp(-4.0 * delta))
	var extra := _face.head
	if is_talking:
		extra += Vector3(0.03 * sin(_time * 4.3) + 0.03 * sin(_time * 2.7), 0.05 * sin(_time * 1.7), 0.035 * sin(_time * 1.1))
	_head_extra = _head_extra.lerp(extra, 1.0 - exp(-12.0 * delta))
	var body := figure.lean() # so they keep looking ahead when they lean
	figure.turn(Joint.HEAD, Quaternion.from_euler(Vector3(_head_turn.x - body + _head_extra.x, _head_turn.y + _head_extra.y, _head_extra.z)))


## Blinking, talking and eyebrows. Skeletons have only got a jaw, and it never stops.
func _move_face(delta: float) -> void:
	var wanted := maxf(mouth, _face.mouth)
	if mouth < 0.0 and is_talking: # about as often as people say something
		wanted = maxf(wanted, absf(sin(_time * 8.7)) * (0.35 + 0.65 * absf(sin(_time * 3.1))) * 0.8)
	_jaw = lerpf(_jaw, maxf(wanted, 0.0), 1.0 - exp(-26.0 * delta))
	if kind == Kind.SKELETON:
		var chatter := 0.0 if mouth >= 0.0 else 0.16 * maxf(sin(_time * 2.1 + look_seed), 0.0) * absf(sin(_time * 17.0))
		figure.turn(Joint.JAW, Quaternion(Vector3.RIGHT, -0.06 - maxf(chatter, 0.3 * _jaw)))
		return
	_next_blink -= delta
	if _next_blink < -BLINK:
		_next_blink = _random.randf_range(1.2, 4.6)
	var blink := 1.0 if _next_blink < 0.0 else _face.lids
	_lids = lerpf(_lids, blink, 1.0 - exp(-38.0 * delta))
	_brows = lerpf(_brows, _face.brows + (0.35 * sin(_time * 1.9) if is_talking else 0.0), 1.0 - exp(-9.0 * delta))
	figure.turn(Joint.JAW, Quaternion(Vector3.RIGHT, -0.2 * _jaw))
	figure.turn(Joint.LIDS, Quaternion(Vector3.RIGHT, -0.95 * _lids))
	figure.turn(Joint.BROWS, Quaternion(Vector3.RIGHT, 0.085 * _brows))
