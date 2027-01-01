class_name LairRoom
extends FightRoom
## Something big lives in here. You don't have to go in, but look at the size of that chest.

const NAMES: Array[String] = ["The Keeper", "Old Cinderjaw", "The Lamp Eater", "Gravel Annie"]
const SEA_NAMES: Array[String] = ["The Warden", "Old Brineback", "The Diver Who Stayed", "Mother Conch"]


func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	super(with_plan, in_dungeon)
	prize_rank = 4
	var names := SEA_NAMES if plan.is_sea() else NAMES
	_invent_champion(names[random.randi() % names.size()], 1.3)


func danger() -> int:
	return mini(super() + 2, 5)


func _has_gate(_door: RoomPlan.Door) -> bool:
	return false # you can run


func _begin() -> void:
	shake(0.5)
	made_noise.emit("rumble", ears(), 0.8)
	say("%s wakes up." % _champion.title, Hud.BAD, 4.0)
	bring_in(_champion, somewhere(8.0))


func _fight_on(_delta: float) -> void:
	_fight_champion()


func _share_out(box: Strongbox) -> void:
	super(box)
	bring_out(Prize.make(Wares.IDOL), box)
	dungeon.find_good(preload("res://loot/goods/ruby.tres"))
