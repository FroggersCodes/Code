class_name JellyPad
extends Node3D
## A jellyfish big enough to jump on. You can't stand on it: it throws you back up, a lot higher than you can jump.
## It goes by the dungeon's clock, so everybody sees it in the same place.

signal made_noise(title: String, where: Vector3, pitch: float)

const THROW := 8.6 # metres a second, straight up
const TOP := 0.72 # how high its bell is, for its size

var size := 1.7
var drift := Vector3.ZERO # how far it goes to either side
var seconds := 7.0
var beat := 0.0 # how far into its drift it starts, from 0 to 1
var tint := Color.WHITE

var _middle := Vector3.ZERO
var _squash := 0.0
var _bell: MeshInstance3D
var _were_falling: Dictionary[int, float] = {} # how high your friends were a moment ago


## `where` is the top of it.
static func make(where: Vector3, how_big: float, color: Color, how_far: Vector3, start: float) -> JellyPad:
	var pad := JellyPad.new()
	pad.size = how_big
	pad.tint = color
	pad.drift = how_far
	pad.beat = start
	pad._middle = where
	pad.position = where
	return pad


func _ready() -> void:
	_bell = SeaLife.jelly(size, tint, beat)
	_bell.position.y = -TOP * size
	_bell.visibility_range_end = 0.0
	add_child(_bell)
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = 1.1
	light.omni_range = size * 3.6
	light.position.y = 0.6
	add_child(light)


## Where the top of it is at some moment. The test robot asks as well.
func place_at(clock: float) -> Vector3:
	var turn := TAU * (clock / seconds + beat)
	return _middle + drift * sin(turn) + Vector3.UP * 0.22 * sin(turn * 2.0 + beat * 9.0)


func update(player: Player, everyone: Array[Node3D], clock: float, delta: float) -> void:
	position = place_at(clock)
	if player.velocity.y < 0.5 and is_under(player.global_position):
		player.velocity.y = THROW * player.powers.spring
		_squash = 1.0
		made_noise.emit("boing", global_position, 1.0)
		player.bounced.emit()
	for who in everyone:
		if who is Player:
			continue
		var feet := who.global_position
		if is_under(feet) and _were_falling.get(who.get_instance_id(), feet.y) > feet.y + 0.01 and _squash < 0.2:
			_squash = 1.0
			made_noise.emit("boing", global_position, 1.0)
		_were_falling[who.get_instance_id()] = feet.y
	_squash = move_toward(_squash, 0.0, delta * 1.6)
	(_bell.material_override as ShaderMaterial).set_shader_parameter("squash", _squash * absf(cos(_squash * 9.0)))


func is_under(feet: Vector3) -> bool:
	var to := to_local(feet)
	return Vector2(to.x, to.z).length() < size * 0.98 and to.y < 0.12 and to.y > -size * 0.62
