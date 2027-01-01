class_name Stuff
extends Resource
## Something you forge weapons out of. Smithing.ALL has the whole list.

enum Look { IRON, BRASS, HARDWOOD, CINDER_STEEL, HEARTFIRE, TWIN_LOCK, BLACK_CORAL, MOONPEARL, KEY_PIECE, DEEP_LIGHT }

@export var title := ""
## What you call more than one, if that's different.
@export var many := ""
@export var icon: Texture2D
@export var look: Look
## Where you get it: "in any chest"
@export var found := ""
## Lights it up when you find some.
@export var color := Color.WHITE
## You only see it in recipes, and in your list, once you've got some.
@export var is_secret := false


func count(how_many: int) -> String:
	return "%d %s" % [how_many, (many if many != "" and how_many != 1 else title).to_lower()]
