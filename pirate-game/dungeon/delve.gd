class_name Delve
extends Resource
## A dungeon you can go to, and the scroll that opens it. The files are in dungeon/delves.

@export var title := ""
## The island the way in is on.
@export var island := ""
@export var scroll_title := ""
## A picture of it, if it's something you can make.
@export var icon: Texture2D
@export_multiline var note := ""
## What you'd hear about the scroll before you have it.
@export_multiline var rumour := ""
@export var color := Color("ff8c2a")

@export_group("The first time")
## Who's at the bottom until you've got what they carry. It's a number from RoomShapes.Boss, and -1 is for anybody.
@export var first_boss := -1
@export var first_prize: Gear

@export_group("Forging")
## What's in its better strongboxes.
@export var steel: Stuff
## What you get for beating whoever's at the bottom.
@export var heart: Stuff
