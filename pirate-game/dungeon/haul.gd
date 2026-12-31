class_name Haul
extends RefCounted
## What you've found on this trip. It's only yours once you're out.

var gold := 0
var goods: Array[Good] = []
var gear: Array[Gear] = []


func is_empty() -> bool:
	return gold == 0 and goods.is_empty() and gear.is_empty()


## "340 gold, 2 Rubies, Forge Hammer"
func describe() -> String:
	var parts := PackedStringArray()
	if gold > 0:
		parts.append("%d gold" % gold)
	var counts: Dictionary[Good, int] = {}
	for good in goods:
		counts[good] = counts.get(good, 0) + 1
	for good in counts:
		parts.append(good.display_name if counts[good] == 1 else "%d x %s" % [counts[good], good.display_name])
	for each in gear:
		parts.append(each.title)
	return ", ".join(parts)
