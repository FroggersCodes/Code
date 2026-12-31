class_name Powers
extends RefCounted
## What the brands you've picked up do for you. Everything starts off making no difference, and a
## Brand changes some of it by name.

var damage := 1.0 # times how hard you hit
var armour := 1.0 # times how much blows and shots hurt
var reach := 0.0 # more metres for your swings
var quick := 1.0 # times how long a swing takes
var reload := 1.0
var burns := 0.0 # above 0, everything you hit catches fire
var feast := 0.0 # health for every skeleton you break
var thunder := 0.0 # what a perfect block does to everyone near you
var blasts := 0.0 # skeletons blow up when you break them, and hurt the others this much
var speed := 1.0
var spring := 1.0 # times how fast you leave the ground
var cool := 1.0 # times how much fire and lava hurt
var greed := 1.0 # times the gold you find
var ward := 0.0 # blows that do nothing, for every room you walk into
var second_wind := 0.0 # times you get back up

## How many of those blows are left in this room.
var wards_left := 0


func add(changes: Dictionary[StringName, float]) -> void:
	for title in changes:
		var now: float = get(title)
		# Some start at 1 and get multiplied. The rest start at 0 and add up.
		set(title, now * changes[title] if title in [&"damage", &"armour", &"quick", &"reload", &"speed", &"spring", &"cool", &"greed"] else now + changes[title])
	wards_left = int(ward)
