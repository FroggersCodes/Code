class_name FightRoom
extends Room
## A room that shuts its gates behind you, and only opens them again when you've won.

enum Stage { QUIET, FIGHTING, WON }

const INSIDE := 4.2 # metres away from every door before it starts
const PAUSE := 2.6 # seconds between waves
const CHAMPION := preload("res://combat/foes/champion.tres")
const WEAPONS: Array[Outfit.Item] = [Outfit.Item.AXE, Outfit.Item.CUTLASS, Outfit.Item.BONE_CLUB, Outfit.Item.FORGE_HAMMER]

var stage := Stage.QUIET
## The chest you win, and where it comes up.
var prize_rank := 2
var prize_spot := Vector2.ZERO
## Everyone who's going to be in this fight, so they can be drawn in good time.
var cast: Array[Foe] = []

var _coming: Array[Foe] = []
var _next_one := 0.0
var _champion: Foe # somebody with a name, who calls for help
var _has_called := false
var _helpers: Array[Foe] = []


# --- Getting it ready -----------------------------------------------------------------

func _design() -> void:
	Strongbox.draft(prize_rank)
	prize_spot = clearest_spot(Vector2(0.0, -2.0), 1.4)
	take(prize_spot, 1.1, false)


func _has_gate(door: RoomPlan.Door) -> bool:
	return door.tunnel != null and not door.tunnel.is_secret


# --- The fight ------------------------------------------------------------------------

func update(delta: float) -> void:
	super(delta)
	match stage:
		Stage.QUIET:
			var you := dungeon.player.global_position
			if holds(you) and not is_near_door(spot_of(you), INSIDE):
				tell(&"begin")
		Stage.FIGHTING:
			_send_them_in(delta)
			_fight_on(delta)


## Everyone's here or on their way.
func foes_left() -> int:
	return standing().size() + _coming.size() + dungeon.rising_in(self)


func is_calm() -> bool:
	return stage != Stage.FIGHTING


func call_in(foes: Array) -> void:
	_coming.append_array(foes)


func _send_them_in(delta: float) -> void:
	_next_one -= delta
	if _coming.is_empty() or _next_one > 0.0:
		return
	_next_one = randf_range(0.3, 0.6)
	bring_in(_coming.pop_front(), somewhere(dungeon.player.global_position, 6.0))


func _on_told(what: StringName, value: Variant) -> void:
	super(what, value)
	match what:
		&"begin":
			if stage == Stage.QUIET:
				stage = Stage.FIGHTING
				dungeon.busy = self
				shut_gates()
				_begin()
		&"won":
			if stage == Stage.FIGHTING:
				stage = Stage.WON
				dungeon.busy = null
				dungeon.hud.show_struggle("")
				lift_gates()
				_finish()


## Thinks up somebody with a name.
func _invent_champion(title: String, toughness: float) -> void:
	_champion = CHAMPION.duplicate()
	_champion.title = title
	_champion.weapons = [WEAPONS[random.randi() % WEAPONS.size()]]
	_champion.health *= toughness * dungeon.omen.health
	_champion.quakes = _champion.weapons[0] == Outfit.Item.FORGE_HAMMER or random.randf() < 0.4
	_champion.is_boss = true
	_helpers = dungeon.crew.pick(2 if plan.depth < 0.5 else 3, plan.depth * 0.8, random)
	cast.append(_champion)
	cast.append_array(_helpers)


## One frame of a fight with them. It's over when they are.
func _fight_champion() -> void:
	var big: Guardian = null
	for guardian in standing():
		if guardian.foe == _champion:
			big = guardian
	if not big:
		tell(&"won")
		return
	if not _has_called and big.health < _champion.health * 0.6:
		_has_called = true
		call_in(_helpers)
		made_noise.emit("toll", big.position, 0.8)
		dungeon.say("%s whistles for help." % _champion.title, Hud.BAD)
	dungeon.show_struggle(_champion.title, big.health / _champion.health)


## What happens first.
func _begin() -> void:
	pass


## Called every frame of the fight. It calls tell(&"won") when it's over.
func _fight_on(_delta: float) -> void:
	pass


func _finish() -> void:
	for guardian in standing():
		guardian.crumble()
	dungeon.heal(40.0)
	dungeon.player.shake(0.3)
	add_chest(prize_rank, facing_you(prize_spot)).rise()
