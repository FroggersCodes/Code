class_name Hoist
extends Node3D
## A little platform on chains that takes heavy treasure up out of the dungeon, so that you don't have to carry it all
## the way back. Whatever you send up waits for you by the sea. At the bottom of the sea it's barrels that pull it up.

const SIZE := 0.62 # of the one you ride on
const UP := 7.5 # metres, by which time it's in the dark
const SECONDS := 3.6

signal used

var spot: Spot

var _is_raft := false
var _platform := Node3D.new()
var _load := MeshInstance3D.new()
var _moving: Tween


static func make(where: Vector3, is_raft := false) -> Hoist:
	var hoist := Hoist.new()
	hoist.position = where
	hoist._is_raft = is_raft
	var tint := Color("8fe3da") if is_raft else Color("bcd9ff")
	hoist.add_child(Props.beam(9.0, 1.0, tint))
	return hoist


func _ready() -> void:
	var lift := Kit.part(&"raft", DrownedProps.raft) if _is_raft else Kit.part(&"lift", Props.lift)
	lift.scale = Vector3.ONE * (1.0 if _is_raft else SIZE)
	if _is_raft:
		var trail := SeaLife.bubbles(10, 4.0, 0.5)
		trail.position.y = 2.7
		_platform.add_child(trail)
	_platform.add_child(lift)
	_load.position.y = 0.1
	_platform.add_child(_load)
	add_child(_platform)
	spot = Spot.make("", Vector3.UP * 0.9, used.emit, 2.5)
	spot.pull = 0.6
	spot.enabled = false
	add_child(spot)


## Offers to take what you've got in your arms.
func offer(prize: Prize) -> void:
	spot.enabled = prize != null and not is_busy()
	if prize:
		spot.prompt = "Send the %s up to the beach" % prize.describe()


func is_busy() -> bool:
	return _moving != null and _moving.is_running()


## Takes something up, and comes back down without it.
func take_up(good: Good) -> void:
	if _moving:
		_moving.kill()
	_load.mesh = Wares.mesh(good)
	_platform.position.y = 0.0
	_moving = create_tween()
	if _is_raft:
		Burst.bubbles(self, Vector3.UP * 0.2, Vector3.UP, 1.0)
	_moving.tween_property(_platform, "position:y", UP, SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_moving.tween_callback(func() -> void: _load.mesh = null)
	_moving.tween_property(_platform, "position:y", 0.0, SECONDS * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
