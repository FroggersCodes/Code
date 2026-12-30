@tool
class_name Good
extends Resource
## Something you can carry in your hold and sell. Duplicate a file in loot/goods to invent a
## new one, then add it to a crate, an island or a village's "wants" list.

@export var display_name := "Good"
## What traders normally pay for it.
@export var value := 10
## The colour of its icon in the market.
@export var color := Color.WHITE
