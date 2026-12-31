class_name Brand
extends Resource
## A power you can take from a shrine. It lasts until you leave the mountain. The files are in
## dungeon/brands. To add one, copy a file, change it, and add it to Dungeon.BRANDS.

@export var title := ""
@export_multiline var note := ""
@export var color := Color("ff8c2a")
## What it changes, by the names in player/powers.gd.
@export var changes: Dictionary[StringName, float] = {}
