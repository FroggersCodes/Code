class_name LairRoom
extends FightRoom
## Something big lives in here. You don't have to go in, but look at the size of that chest.

const NAMES: Array[String] = ["The Keeper", "Old Cinderjaw", "The Lamp Eater", "Gravel Annie"]


func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	super(with_plan, in_dungeon)
	prize_rank = 4
	_invent_champion(NAMES[random.randi() % NAMES.size()], 1.7)


func danger() -> int:
	return mini(super() + 2, 5)


func _has_gate(_door: RoomPlan.Door) -> bool:
	return false # you can run


func _begin() -> void:
	dungeon.busy = null
	dungeon.player.shake(0.5)
	made_noise.emit("rumble", dungeon.player.global_position, 0.8)
	dungeon.say("%s wakes up." % _champion.title, Hud.BAD, 4.0)
	bring_in(_champion, somewhere(dungeon.player.global_position, 8.0))


func _fight_on(_delta: float) -> void:
	if dungeon.here == self:
		_fight_champion()
	elif standing().is_empty():
		tell(&"won")


func _share_out(box: Strongbox) -> void:
	super(box)
	dungeon.find_good(preload("res://loot/goods/idol.tres"))
	dungeon.find_good(preload("res://loot/goods/ruby.tres"))
