class_name Smithing
## Everything there is to know about forging: what you need, what you can make, and what's in a chest.

const IRON := preload("res://forge/stuffs/iron.tres")
const BRASS := preload("res://forge/stuffs/brass.tres")
const HARDWOOD := preload("res://forge/stuffs/hardwood.tres")
const CINDER_STEEL := preload("res://forge/stuffs/cinder_steel.tres")
const HEARTFIRE := preload("res://forge/stuffs/heartfire.tres")
const TWIN_LOCK := preload("res://forge/stuffs/twin_lock.tres")
const BLACK_CORAL := preload("res://forge/stuffs/black_coral.tres")
const MOONPEARL := preload("res://forge/stuffs/moonpearl.tres")
const KEY_PIECE := preload("res://forge/stuffs/key_piece.tres")
const DEEP_LIGHT := preload("res://forge/stuffs/deep_light.tres")
## Friends' games have the same list, so they can go by number. New ones go at the end.
const ALL: Array[Stuff] = [IRON, BRASS, HARDWOOD, CINDER_STEEL, HEARTFIRE, TWIN_LOCK, BLACK_CORAL, MOONPEARL, KEY_PIECE, DEEP_LIGHT]
const RECIPES: Array[Recipe] = [
	preload("res://forge/recipes/pistol.tres"), preload("res://forge/recipes/pike.tres"), preload("res://forge/recipes/blunderbuss.tres"), preload("res://forge/recipes/musket.tres"),
	preload("res://forge/recipes/hellmouth.tres"), preload("res://forge/recipes/twin_pistol.tres"),
	preload("res://forge/recipes/tidecutter.tres"), preload("res://forge/recipes/trident.tres"), preload("res://forge/recipes/harpoon_gun.tres"), preload("res://forge/recipes/storm_gun.tres"),
	preload("res://forge/recipes/drowned_key.tres"),
]
const KEY_PIECES := 3 # how many it was broken into
const HAMMER := preload("res://combat/gear/forge_hammer.tres")
const COMMON: Array[Stuff] = [IRON, IRON, IRON, IRON, BRASS, BRASS, BRASS, HARDWOOD, HARDWOOD, HARDWOOD] # what you get is drawn from these


## What's lying at the bottom of a chest that's worth this much gold, or that somebody has just emptied.
static func from_chest(gold: int, luck: RandomNumberGenerator = null) -> Dictionary[Stuff, int]:
	var found: Dictionary[Stuff, int] = {}
	for i in clampi(roundi(sqrt(gold) / 5.0), 1, 9):
		var stuff := COMMON[(luck.randi() if luck else randi()) % COMMON.size()]
		found[stuff] = found.get(stuff, 0) + 1
	return found


## "2 iron, 1 brass"
static func describe(found: Dictionary[Stuff, int]) -> String:
	var parts := PackedStringArray()
	for stuff in ALL:
		if found.get(stuff, 0) > 0:
			parts.append(stuff.count(found[stuff]))
	return ", ".join(parts)


## How you make something, or null if nobody can.
static func recipe_for(gear: Gear) -> Recipe:
	for recipe in RECIPES:
		if recipe.gear == gear:
			return recipe
	return null
