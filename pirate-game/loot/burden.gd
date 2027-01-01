class_name Burden
extends Node3D
## Treasure or cargo that still has to get to a ship: lying about, floating in the sea, or in somebody's arms.

signal wanted(burden: Burden) # you pressed E

const NOBODY := -1
const SINKS := 0.24 # how deep it sits in the water
const SEEN_FROM := 220.0

var id := 0 # the same in every friend's game
var prize: Prize
var carrier := NOBODY # the seat of whoever has it in their arms
var vessel: Ship # the one whose deck it's on, or null
var at := Transform3D.IDENTITY # where it is, in the ship's own space if it's on one
var is_afloat := false
var later := 0.0 # seconds before you can see it
var is_lost := false # it went down with a ship or up on a hoist, so the compass shows where it is from anywhere
var spot: Spot

var _model := MeshInstance3D.new()
var _glint: Node3D


static func make(what: Prize, number: int) -> Burden:
	var burden := Burden.new()
	burden.prize = what
	burden.id = number
	return burden


func _ready() -> void:
	_model.mesh = Wares.mesh(prize.good)
	_model.visibility_range_end = SEEN_FROM
	add_child(_model)
	_glint = Glint.make(Vector3.UP * (Wares.size_of(prize.good).y + 0.12))
	add_child(_glint)
	spot = Spot.make("Pick up the %s" % prize.describe(), Vector3.UP * 0.3, wanted.emit.bind(self), 2.6)
	spot.pull = 0.4
	add_child(spot)


## Somebody's put it there. `where` is in the ship's own space if it's on one.
func lie(where: Transform3D, on: Ship, afloat: bool) -> void:
	carrier = NOBODY
	at = where
	vessel = on
	is_afloat = afloat
	_glint.show()
	stay(null)


## Keeps it where it should be.
func stay(ocean: Ocean) -> void:
	if is_instance_valid(vessel):
		global_transform = vessel.global_transform * at
	elif is_afloat and ocean:
		var bob := Time.get_ticks_msec() * 0.0011 + id
		global_transform = Transform3D(at.basis * Basis.from_euler(Vector3(0.09 * sin(bob), 0.0, 0.07 * cos(bob * 1.3))), Vector3(at.origin.x, ocean.height_at(at.origin) - SINKS, at.origin.z))
	else:
		global_transform = at


## You can't see it or pick it up yet.
func wait(seconds: float) -> void:
	later = seconds
	hide()
	await get_tree().create_timer(seconds, false).timeout
	later = 0.0
	if carrier == NOBODY:
		show()


## In somebody's arms.
func go_with(seat: int) -> void:
	carrier = seat
	vessel = null
	is_afloat = false
	is_lost = false
	_glint.hide()
