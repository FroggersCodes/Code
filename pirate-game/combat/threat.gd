class_name Threat
extends Resource
## How well a treasure is guarded, from level 1 to 5, and what's in it. The files are in
## combat/threats, and you can change the waves and rewards there.

const HIGHEST := 5

@export_range(1, 5) var level := 1
@export var title := ""
## How often a scroll leads to one of these, compared with the other levels.
@export var chance := 1.0
## What the map seller says when he hands it over.
@export_multiline var whisper := ""
@export var waves: Array[Wave] = []
## How many of them can attack at the same time.
@export var at_once := 2
## How dark the sky gets while they're about, from 0 to 1.
@export_range(0.0, 1.0) var curse := 0.0

@export_group("Reward")
@export var gold_min := 100
@export var gold_max := 150
@export var goods: Array[Good] = []
## A weapon that's in the chest too, if you don't have it yet.
@export var gear: Gear


static func of(which: int) -> Threat:
	return load("res://combat/threats/level_%d.tres" % clampi(which, 1, HIGHEST))


## Picks a level at random. The high ones are rare.
static func pick() -> int:
	var total := 0.0
	for which in range(1, HIGHEST + 1):
		total += of(which).chance
	var luck := randf() * total
	for which in range(1, HIGHEST + 1):
		luck -= of(which).chance
		if luck <= 0.0:
			return which
	return 1


## The colour that goes with a level: the same as the skeletons' eyes.
static func color(which: int) -> Color:
	return SkeletonMaker.EYES[clampi(which, 1, HIGHEST) - 1]
