@tool
class_name Prize
extends Resource
## Something you've found, and what it's worth: a chest, an idol, a crate, or a few pearls.

const IN_A_DISH := 5 # small things that fit in one place on a shelf

@export var good: Good
## What traders normally pay for one.
@export var worth := 0
@export var count := 1
## You found it together, so everyone gets paid when one of you sells it.
@export var is_shared := false


static func make(from: Good, for_one := -1, how_many := 1) -> Prize:
	var prize := Prize.new()
	prize.good = from
	prize.worth = from.value if for_one < 0 else for_one
	prize.count = how_many
	return prize


## A treasure chest with that much gold inside. The more there is, the better the chest.
static func chest(gold: int, rank := 0) -> Prize:
	return make(Wares.chest(gold) if rank == 0 else Wares.CHESTS[rank - 1], gold)


func is_small() -> bool:
	return good.kind == Good.Kind.TRINKET


## True if they can share a dish.
func is_like(other: Prize) -> bool:
	return is_small() and good == other.good and worth == other.worth and is_shared == other.is_shared


## Splits some off.
func take(most: int) -> Prize:
	var some: Prize = duplicate()
	some.count = mini(most, count)
	count -= some.count
	return some


## "captain's chest", "crate of rum" or "3 rubies".
func describe() -> String:
	if good.kind == Good.Kind.CARGO:
		return "crate of %s" % good.display_name.to_lower()
	if not good.is_for_sale(): # there's only one of each
		return "strongbox" if good.look == Good.Look.STRONGBOX else good.display_name
	return good.display_name.to_lower() if count == 1 else "%d %s" % [count, good.many.to_lower()]
