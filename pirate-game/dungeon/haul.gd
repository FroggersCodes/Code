class_name Haul
extends RefCounted
## What you've found on this trip. Gold goes straight into your purse. Everything else is only yours once you're out.

var gold := 0
var goods: Array[Good] = []
var gear: Array[Gear] = []
var stuff: Dictionary[Stuff, int] = {} # for forging
var sent: Array[Good] = [] # what you've sent up on a hoist, which is safe

## How it went.
var seconds := 0.0
var rooms := 0
var rooms_in_all := 0
var broken := 0 # skeletons
var beaten := "" # whoever was at the bottom
var totem_news := "" # how awake the totem is


func is_empty() -> bool:
	return gold == 0 and goods.is_empty() and gear.is_empty() and sent.is_empty() and stuff.is_empty()


## What you'd lose if you didn't get out: "2 rubies, Forge Hammer"
func describe() -> String:
	var parts := PackedStringArray()
	var counts := Haul.count(goods)
	for good in counts:
		parts.append(Haul.name_of(good, counts[good]))
	for each in gear:
		parts.append(each.title)
	if not stuff.is_empty():
		parts.append(Smithing.describe(stuff))
	return ", ".join(parts)


static func name_of(good: Good, how_many: int) -> String:
	return good.display_name if how_many == 1 else "%d %s" % [how_many, good.many.to_lower()]


static func count(list: Array[Good]) -> Dictionary[Good, int]:
	var counts: Dictionary[Good, int] = {}
	for good in list:
		counts[good] = counts.get(good, 0) + 1
	return counts
