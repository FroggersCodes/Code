class_name Omen
extends Resource
## What's strange about the mountain today. Every trip has one, and a stone by the way in says which.
## The files are in dungeon/omens. To add one, copy a file, change it, and add it to Dungeon.OMENS.

@export var title := ""
@export_multiline var note := ""
@export var color := Color("ff8c2a")

@export_group("What it does")
## Seconds between bursts of fire from the floor. 0 for none.
@export var vents := 0.0
## All the lights are out until you touch them with your torch.
@export var is_dark := false
## Skeletons get up again once, unless they were burning.
@export var is_restless := false
## Extra powder barrels in every room.
@export var barrels := 0
## Every skeleton blows up a moment after you break it.
@export var is_explosive := false
## Something follows you, and walls don't stop it.
@export var is_haunted := false
## Times the gold, and times the skeletons' health.
@export var gold := 1.0
@export var health := 1.0
