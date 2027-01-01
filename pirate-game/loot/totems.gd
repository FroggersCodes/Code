class_name Totems
## The five totems from Captain Bell's log. There's one in every dungeon, behind everybody who keeps it, and each has a
## place of its own on the railing of your ship. Nobody knows what they're for. Yet.
##
## To add another one: give it a file in loot/goods with a look of its own (see Good.Look), carve it in TotemMaker, put it
## at the end of Wares.ALL and in ALL below, and choose it as the totem of a dungeon in dungeon/delves.

const PLACES := 5 # on every ship
const FACES := 3 # one for everybody you have to beat

## What stands in each place, from the left. The other three haven't been found yet.
const ALL: Array[Good] = [preload("res://loot/goods/ember_totem.tres"), preload("res://loot/goods/tide_totem.tres")]


static func is_one(good: Good) -> bool:
	return good in ALL


## Which place it stands in.
static func place_of(good: Good) -> int:
	return ALL.find(good)
