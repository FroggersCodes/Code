class_name BossRoom
extends FightRoom
## The last fight. There's no chest in here, because the hoard's right behind it.

## The one on the health bar.
var boss: Foe

var _next_storm := 6.0


func _design() -> void:
	pass # no chest to keep room for


## Makes somebody up from a file. It's a copy, so the fight can change them.
func _cast_boss(foe: Foe) -> Foe:
	var copy: Foe = dungeon.crew.change(foe).duplicate()
	copy.is_boss = true
	copy.bursts = false
	cast.append(copy)
	return copy


func knows(what: StringName, which: int) -> bool:
	return what == &"worse" and which in [1, 2] or super(what, which)


func on_told(what: StringName, value: int) -> void:
	super(what, value)
	if what == &"worse":
		_get_worse(value)


## The next part of the fight. The files in combat/foes say how it starts, and this changes it.
func _get_worse(_part: int) -> void:
	pass


## You get a breather, and so does he.
func _pause_for(words: String) -> void:
	var him := _find(boss)
	if him and dungeon.is_led_by_you:
		him.reel(1.6)
	heal(30.0)
	made_noise.emit("rumble", him.position if him else ears(), 0.65)
	shake(0.6)
	say(words, Hud.BAD, 3.5)


## Circles that you have to get out of. There's always one where you're heading, and one for each of your
## friends. Returns how many there are.
func _rain(count: int, radius: float, seconds: float, damage: float, falls: bool) -> int:
	var aims := dungeon.people_by(self, true)
	count += maxi(aims.size() - 1, 0)
	for i in count:
		var where := dungeon.heading(aims[i], 0.6) if i < aims.size() else somewhere(2.6)
		if not can_stand(where):
			where = somewhere(1.5)
		dungeon.fight.add_blast(where, self, radius, seconds + i * 0.12, damage, 0.0, false, falls)
	return count


func _finish() -> void:
	for guardian in standing():
		guardian.crumble()
	dungeon.is_beaten = true
	if not dungeon.is_catching_up:
		dungeon.haul.beaten = boss.title
		dungeon.boss_fell.emit(plan.variant)
	heal(100.0)
	shake(0.8)
	made_noise.emit("power", ears(), 0.8)
	var left_behind: Dictionary[Stuff, int] = {dungeon.delve.steel: 2, dungeon.delve.heart: 1}
	dungeon.find_stuff(left_behind)
	say("The way to the hoard is open!\nYou find %s." % Smithing.describe(left_behind), Hud.GOLD, 6.0)
