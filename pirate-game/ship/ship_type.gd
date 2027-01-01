@tool
class_name ShipType
extends Resource
## One kind of ship. Click sloop.tres, brig.tres or galleon.tres in the FileSystem dock
## to change its numbers in the Inspector, or duplicate one to make a new ship.

@export var display_name := "Ship"
@export_multiline var description := ""
## What a shipwright charges for it.
@export var price := 0

@export_group("Stats")
## Metres per second with full sails.
@export var top_speed := 10.0
## Degrees per second at top speed.
@export var turn_rate := 30.0
## How much damage it can take.
@export var max_hull := 100.0
## Cannons on each side.
@export var guns := 3
## How many of your crew can sleep on board.
@export var berths := 4
## How many things fit in the hold.
@export var hold := 12

@export_group("Shape in metres")
@export var length := 18.0
@export var beam := 5.2
@export var deck_height := 1.6
## How far the back deck, where you stand, is raised above the main deck.
@export var stern_deck_height := 1.2
@export var mast_height := 13.0
@export_range(1, 3) var masts := 2


## How many pieces of treasure fit on the shelves.
func shelves() -> int:
	var places := ShipShape.new(self).rack_places()
	return places.x * places.y


## How deep the keel sits below the water.
func draft() -> float:
	return deck_height * 0.9
