class_name Haul
extends RefCounted
## What you've found on this trip. It's only yours once you're out.

var gold := 0
var goods: Array[Good] = []
var gear: Array[Gear] = []

## How it went.
var seconds := 0.0
var rooms := 0
var rooms_in_all := 0
var broken := 0 # skeletons
var beaten := "" # whoever was at the bottom


func is_empty() -> bool:
	return gold == 0 and goods.is_empty() and gear.is_empty()


## "340 gold, 2 Rubies, Forge Hammer"
func describe() -> String:
	var parts := PackedStringArray()
	if gold > 0:
		parts.append("%d gold" % gold)
	var counts := count_goods()
	for good in counts:
		parts.append(good.display_name if counts[good] == 1 else "%d x %s" % [counts[good], good.display_name])
	for each in gear:
		parts.append(each.title)
	return ", ".join(parts)


func count_goods() -> Dictionary[Good, int]:
	var counts: Dictionary[Good, int] = {}
	for good in goods:
		counts[good] = counts.get(good, 0) + 1
	return counts
