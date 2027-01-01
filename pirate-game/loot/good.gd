@tool
class_name Good
extends Resource
## Something you can sell in a village. Duplicate a file in loot/goods to invent a new one and add it to Wares.ALL,
## then put it in a crate, on an island or on a village's "wants" list.

## Cargo goes in your hold. Treasure takes both your arms, and a place on your shelves. Trinkets are small enough for
## your satchel, and a few of them share a dish on the shelves.
enum Kind { CARGO, TREASURE, TRINKET }
enum Look { HEAP, BOTTLES, ROLLS, CHEST, IDOL, SKULL, GEM, PEARL, DROWNED, STRONGBOX, EMBER_TOTEM, TIDE_TOTEM }

@export var display_name := "Good"
## When there's more than one.
@export var many := "Goods"
## What traders normally pay for it.
@export var value := 10
## The colour of its icon in the market.
@export var color := Color.WHITE
@export var icon: Texture2D
@export var kind := Kind.CARGO
@export var look := Look.HEAP
## How fancy a chest is.
@export_range(1, 5) var rank := 1


## No trader would dare touch Captain Bell's strongbox, or a totem.
func is_for_sale() -> bool:
	return look < Look.STRONGBOX


func is_chest() -> bool:
	return look in [Look.CHEST, Look.DROWNED]
