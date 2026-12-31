class_name Scroll
extends Resource
## A map to one buried treasure.

## The island it's buried on.
@export var island := ""
## Where to dig, measured from the middle of the island.
@export var spot := Vector3.ZERO
## How well it's guarded, from 1 to 5.
@export var level := 1
