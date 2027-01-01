class_name BeastRoom
extends BossRoom
## A boss that isn't a skeleton. It takes more than one of you if there are more of you.

var beast := Beast.new()
var part := 0 # 0, 1 and 2

var _last_shrug := 0.0


func _name_it(title: String, toughness: float) -> void:
	boss = Foe.new() # only for its name
	boss.title = title
	beast.toughen(toughness * dungeon.omen.health)


func _begin() -> void:
	if not dungeon.is_catching_up:
		beast.toughen(beast.most_health * (1.0 + Guardian.TOUGHER_BOSS * (people().size() - 1)))


func _add_beast() -> void:
	beast.struck.connect(_feel)
	beast.shrugged.connect(_shrug)
	add_sturdy(beast)


func _feel(where: Vector3) -> void:
	Burst.shards(self, to_local(where), Color("4a1420"), 7)
	made_noise.emit("thud", where, 0.7)


func _shrug() -> void:
	if _last_shrug < 4.0:
		return
	_last_shrug = 0.0
	say(_why_not(), Hud.PLAIN, 2.5)


## What it says when you hit it and it doesn't care.
func _why_not() -> String:
	return ""


func _watch_it() -> void:
	struggle = boss.title
	boss_left = clampf(beast.health / beast.most_health, 0.0, 1.0)
	if part < 2 and boss_left < 0.67 - part * 0.33:
		tell(&"worse", part + 1)


func _get_worse(which: int) -> void:
	part = which


func update(delta: float) -> void:
	super(delta)
	_last_shrug += delta
