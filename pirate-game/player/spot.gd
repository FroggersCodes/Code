@tool
class_name Spot
extends Node3D
## A place where pressing E does something. Add one to any scene, set its text, and connect
## its "used" signal.

signal used
@warning_ignore("unused_signal") # the game sends it
signal held(progress: float) # while E is held down, from 0 to 1

## What the screen says after "E".
@export var prompt := "Use"
## How close you have to be, in metres.
@export var reach := 2.8
## Seconds you have to hold E. 0 means a single press.
@export var hold := 0.0
## Get a shovel out while E is held.
@export var shovel := false
## Or a hammer.
@export var hammer := false
@export var enabled := true
## Wins over other things you could use that are this many metres closer.
@export var pull := 0.0
## Goes before everything else, even getting on a ship.
@export var is_urgent := false


func _ready() -> void:
	add_to_group("spots")


## Makes a spot in code. `on_use` is called when you press E there.
static func make(text: String, where: Vector3, on_use: Callable, how_close := 2.8) -> Spot:
	var spot := Spot.new()
	spot.prompt = text
	spot.position = where
	spot.reach = how_close
	spot.used.connect(on_use)
	return spot
