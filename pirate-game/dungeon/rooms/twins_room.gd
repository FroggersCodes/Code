class_name TwinsRoom
extends BossRoom
## Two of them, one with a blade and one with a gun, who share the same life. They keep sinking into
## the floor and coming up in each other's places.

const DIVES := 5 # how many times over the fight

var _blade: Foe
var _gun: Foe
var _life := 0.0 # what they've got between them
var _full := 1.0
var _next_dive := 1


func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	super(with_plan, in_dungeon)
	_blade = _cast_boss(preload("res://combat/foes/twin_blade.tres"))
	_gun = _cast_boss(preload("res://combat/foes/twin_gun.tres"))
	boss = _blade


func _begin() -> void:
	shake(0.5)
	made_noise.emit("toll", ears(), 0.7)
	say("The Twins have drawn lots for you. They both won.", Hud.BAD, 4.5)
	explain("Hurting one hurts the other. Put a pillar between you and the gun.", 9.0)
	bring_in(_blade, somewhere(8.0, Vector2(-4.0, 0.0), 4.0))
	bring_in(_gun, somewhere(14.0, Vector2(4.0, -9.0), 4.0))
	_full = _blade.health
	_life = _full


func _fight_on(_delta: float) -> void:
	var both: Array[Guardian] = [_find(_blade), _find(_gun)]
	if both[0]: # with more of you they've got more of it
		_life *= both[0].most_health / _full
		_full = both[0].most_health
	# Whatever either of them has lost comes off what they share.
	var lost := 0.0
	for one in both:
		lost += _life - (one.health if one else 0.0)
	_life = maxf(_life - lost, 0.0)
	if _life <= 0.0 or null in both:
		for one in both:
			if one:
				Burst.glitter(dungeon.fight, one.position + Vector3.UP, Color("8fc7ff"), 1.6)
				one.crumble()
		tell(&"won")
		return
	for one in both:
		one.health = _life
	if _life < _full * (1.0 - float(_next_dive) / DIVES):
		_next_dive += 1
		_swap(both)
	if _life < _full * 0.4:
		tell(&"worse", 1)
	struggle = "The Twins"
	boss_left = _life / _full


func _get_worse(_part: int) -> void:
	for foe: Foe in [_blade, _gun]:
		foe.speed *= 1.2
		foe.rest *= 0.6
	_blade.wind_up *= 0.85
	_pause_for("They're getting desperate.")


## Down they go. The blade comes up behind one of you, and the gun a long way off.
func _swap(both: Array[Guardian]) -> void:
	var who := somebody()
	var way: Vector3 = who.look_direction()
	var behind := who.global_position - way * Vector3(1, 0, 1) * 4.0
	both[0].dive(behind if can_stand(behind) else somewhere(4.0))
	both[1].dive(somewhere(13.0))
	tell(&"swap")


func knows(what: StringName, which: int) -> bool:
	return what == &"swap" or super(what, which)


func on_told(what: StringName, value: int) -> void:
	super(what, value)
	if what == &"swap":
		made_noise.emit("ghost", ears(), 1.2)
