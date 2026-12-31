@tool
class_name Supply
extends Resource
## Something your ship uses up: cannonballs, wood or sailcloth. The three of them are in
## loot/supplies.

@export var title := "Cannonballs"
## How it reads after a number: the first is for exactly 1.
@export var one := "cannonball"
@export var many := "cannonballs"
@export var icon: Texture2D
## What it's for. The trader's screen shows this.
@export var note := ""
## What you hear when you pick some up.
@export var sound := "pickup"

@export_group("Numbers")
## What a trader charges for each one.
@export var price := 1
## How many you buy at a time.
@export var pack := 6
## How many fit aboard for each thing that fits in the hold.
@export var room := 3.0
## How many a new captain has.
@export var to_start := 16
## If you have fewer than this when you tie up at a village, they give you a few.
@export var least := 8


func count(how_many: int) -> String:
	return "%d %s" % [how_many, one if how_many == 1 else many]
