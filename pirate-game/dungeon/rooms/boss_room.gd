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


func _find(foe: Foe) -> Guardian:
	for guardian in standing():
		if guardian.foe == foe:
			return guardian
	return null


## The next part of the fight. You get a breather, and so does he.
func _turn_worse(who: Guardian, words: String) -> void:
	who.reel(1.6)
	dungeon.heal(30.0)
	made_noise.emit("rumble", who.position, 0.65)
	dungeon.player.shake(0.6)
	dungeon.say(words, Hud.BAD, 3.5)


## Circles that you have to get out of. One's always where you're heading.
func _rain(count: int, radius: float, seconds: float, damage: float, falls: bool) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var you := dungeon.player.global_position
	for i in count:
		var where := you + dungeon.player.velocity * Vector3(1, 0, 1) * 0.6 if i == 0 else somewhere(you, 2.6)
		if not can_stand(where):
			where = somewhere(you, 1.5)
		spots.append(where)
		dungeon.fight.add_blast(where, self, radius, seconds + i * 0.12, damage, 0.0, false, falls)
	return spots


func _finish() -> void:
	for guardian in standing():
		guardian.crumble()
	dungeon.is_beaten = true
	dungeon.haul.beaten = boss.title
	dungeon.heal(100.0)
	dungeon.player.shake(0.8)
	made_noise.emit("power", dungeon.player.global_position, 0.8)
	dungeon.say("The way to the hoard is open!", Hud.GOLD, 5.0)
