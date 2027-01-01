class_name Crew
extends RefCounted
## Who's down here today. The deeper you go, the worse they get. The mountain has its skeletons, and the sea has its own.

const FOES: Dictionary[StringName, Foe] = {
	&"deckhand": preload("res://combat/foes/deckhand.tres"), &"raider": preload("res://combat/foes/raider.tres"),
	&"gunner": preload("res://combat/foes/gunner.tres"), &"bomber": preload("res://combat/foes/bomber.tres"),
	&"duellist": preload("res://combat/foes/duellist.tres"), &"officer": preload("res://combat/foes/officer.tres"),
	&"cinder": preload("res://combat/foes/cinder.tres"),
	&"drowned": preload("res://combat/foes/drowned.tres"), &"harpooner": preload("res://combat/foes/harpooner.tres"),
	&"diver": preload("res://combat/foes/diver.tres"), &"urchiner": preload("res://combat/foes/urchiner.tres"),
	&"tide_guard": preload("res://combat/foes/tide_guard.tres"), &"warden": preload("res://combat/foes/warden.tres"),
	&"stinger": preload("res://combat/foes/stinger.tres"),
}
## How likely each one is, for the top, the middle and the bottom of the mountain.
const CHANCES: Array[Dictionary] = [
	{&"deckhand": 5, &"raider": 3, &"gunner": 1, &"bomber": 1},
	{&"raider": 4, &"duellist": 2, &"gunner": 1, &"bomber": 2, &"cinder": 2},
	{&"raider": 1, &"duellist": 3, &"officer": 2, &"gunner": 1, &"bomber": 2, &"cinder": 3},
]

const SEA_CHANCES: Array[Dictionary] = [
	{&"drowned": 5, &"harpooner": 3, &"diver": 1, &"urchiner": 1},
	{&"harpooner": 4, &"tide_guard": 2, &"diver": 1, &"urchiner": 2, &"stinger": 2},
	{&"harpooner": 1, &"tide_guard": 3, &"warden": 2, &"diver": 1, &"urchiner": 2, &"stinger": 3},
]

var _omen: Omen
var _is_sea := false
var _changed: Dictionary[Foe, Foe] = {}


func _init(omen: Omen, in_the_sea := false) -> void:
	_omen = omen
	_is_sea = in_the_sea


## Some skeletons for a fight. No more than a third of them keep their distance.
func pick(count: int, depth: float, random: RandomNumberGenerator) -> Array[Foe]:
	var chances := (SEA_CHANCES if _is_sea else CHANCES)[0 if depth < 0.32 else 1 if depth < 0.62 else 2]
	var total := 0
	for title: StringName in chances:
		total += chances[title]
	var list: Array[Foe] = []
	var cowards := 0
	while list.size() < count:
		var roll := random.randi() % total
		for title: StringName in chances:
			roll -= chances[title]
			if roll < 0:
				var foe := FOES[title]
				if foe.shoots or foe.throws:
					if cowards >= ceili(count / 3.0):
						break
					cowards += 1
				list.append(change(foe))
				break
	return list


## What today's omen does to somebody.
func change(foe: Foe) -> Foe:
	if _omen.health == 1.0 and not _omen.is_explosive:
		return foe
	if foe not in _changed:
		var other: Foe = foe.duplicate()
		other.health *= _omen.health
		other.bursts = other.bursts or _omen.is_explosive and not foe.is_boss
		_changed[foe] = other
	return _changed[foe]
