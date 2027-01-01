class_name Trap
extends Node3D
## Part of a trap corridor. All of them go by the dungeon's clock, so they always keep the same beat
## and you can learn it. The origin is on the floor in the middle of the corridor, and +Z is the way
## you come from.

signal made_noise(title: String, where: Vector3, pitch: float)

const HALF := 3.8 # of the corridor

var beat := 0.0 # seconds it's ahead of the clock
var hurry := 1.0 # deeper ones are faster

var _clock := 0.0


## The seconds since it last started over.
func _turn(clock: float, seconds: float, ahead := 0.0) -> float:
	return fposmod((clock + beat + ahead) * hurry, seconds)


## True if you'd get hurt standing here at that moment. `spot` is in the trap's own directions. This
## is all there is to a trap: the game checks it for you, and the test robot uses it to plan.
func hurts(_spot: Vector3, _clock_then: float) -> bool:
	return false


## True if it'd be silly to be here at that moment, even if it doesn't hurt. Only the robot asks.
func is_risky(spot: Vector3, clock: float) -> bool:
	return hurts(spot, clock)


## Moves everything to where it is at that moment.
func show_at(_clock_now: float) -> void:
	pass


## What it does to you.
func hit(_dungeon: Dungeon, _spot: Vector3) -> void:
	pass


func update(dungeon: Dungeon) -> void:
	var before := _clock
	_clock = dungeon.clock
	show_at(_clock)
	_make_noise(before, _clock)
	var spot := to_local(dungeon.player.global_position)
	if absf(spot.z) < 6.0 and hurts(spot, _clock):
		hit(dungeon, spot)


## Sounds, when something passed its moment between two frames.
func _make_noise(_before: float, _now: float) -> void:
	pass


## True if a moment in the turn went by between two frames.
func _passed(moment: float, before: float, now: float, seconds: float, ahead := 0.0) -> bool:
	var was := _turn(before, seconds, ahead)
	var is_at := _turn(now, seconds, ahead)
	return was < moment and is_at >= moment if is_at >= was else was < moment or is_at >= moment
