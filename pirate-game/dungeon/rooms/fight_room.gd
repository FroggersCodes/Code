class_name FightRoom
extends Room
## A room that shuts its gates behind you, and only opens them again when you've won. It waits a moment for
## friends who are right behind you. After that there's just enough space between the bars.

enum Stage { QUIET, FIGHTING, WON }

const INSIDE := 4.2 # metres away from every door before it starts
const WAITS := 4.0 # seconds for friends who are on their way in
const PAUSE := 2.6 # seconds between waves
const MORE := 0.5 # how much bigger a wave gets for every friend who's in it with you
const CHAMPION := preload("res://combat/foes/champion.tres")
const SEA_CHAMPION := preload("res://combat/foes/sea_champion.tres")
const SEA_WEAPONS: Array[Outfit.Item] = [Outfit.Item.TRIDENT, Outfit.Item.TIDECUTTER, Outfit.Item.PIKE, Outfit.Item.AXE]
const WEAPONS: Array[Outfit.Item] = [Outfit.Item.AXE, Outfit.Item.CUTLASS, Outfit.Item.BONE_CLUB, Outfit.Item.FORGE_HAMMER]

var stage := Stage.QUIET
## The chest you win, and where it comes up.
var prize_rank := 2
var prize_spot := Vector2.ZERO
## What it says at the top of the screen, and how much health a boss has left: from 0 to 1, or -1 if there isn't
## one. Whoever's leading works it out.
var struggle := ""
var boss_left := -1.0

var _waited := 0.0
var _coming: Array[Foe] = []
var _next_one := 0.0
var _champion: Foe # somebody with a name, who calls for help
var _helpers: Array[Foe] = []
var _gaps: Array[Spot] = [] # where you can squeeze in


# --- Getting it ready -----------------------------------------------------------------

func _design() -> void:
	Strongbox.draft(prize_rank)
	prize_spot = clearest_spot(Vector2(0.0, -2.0), 1.4)
	take(prize_spot, 1.1, false)


func _has_gate(door: RoomPlan.Door) -> bool:
	return door.tunnel != null and not door.tunnel.is_secret


func _add_things() -> void:
	super()
	for door in gates:
		var gap := Spot.make("Squeeze through the bars", Vector3(door.at.x + door.way.x, door.height + 1.2, door.at.y + door.way.y), dungeon.squeeze_in.bind(self, door), 2.6)
		gap.hold = 0.8
		gap.enabled = false
		_gaps.append(gap)
		add_child(gap)


# --- The fight ------------------------------------------------------------------------

func update(delta: float) -> void:
	super(delta)
	for gap in _gaps:
		gap.enabled = stage == Stage.FIGHTING and dungeon.here != self
	if not dungeon.is_led_by_you:
		return
	match stage:
		Stage.QUIET:
			var close := dungeon.people_by(self, true)
			if close.any(_is_well_in):
				_waited += delta
				if _waited > WAITS or close.all(_is_well_in):
					tell(&"begin")
		Stage.FIGHTING:
			_send_them_in(delta)
			_fight_on(delta)


func _is_well_in(who: Node3D) -> bool:
	return holds(who.global_position) and not is_near_door(spot_of(who.global_position), INSIDE)


## Everyone's here or on their way.
func foes_left() -> int:
	return standing().size() + _coming.size() + dungeon.rising_in(self)


func is_calm() -> bool:
	return stage != Stage.FIGHTING


func call_in(foes: Array) -> void:
	if dungeon.is_led_by_you:
		_coming.append_array(foes)


## A wave with enough in it for all of you.
func enough(foes: Array) -> Array:
	var list := foes.duplicate()
	for i in roundi(foes.size() * MORE * (people().size() - 1)):
		list.append(foes[i % foes.size()])
	return list


func _send_them_in(delta: float) -> void:
	_next_one -= delta
	if _coming.is_empty() or _next_one > 0.0:
		return
	_next_one = randf_range(0.3, 0.6)
	bring_in(_coming.pop_front(), somewhere(6.0))


func knows(what: StringName, which: int) -> bool:
	return what in [&"begin", &"won"] or what == &"called" and _champion != null or super(what, which)


func on_told(what: StringName, value: int) -> void:
	super(what, value)
	match what:
		&"begin":
			if stage == Stage.QUIET:
				stage = Stage.FIGHTING
				shut_gates(dungeon.is_catching_up)
				_begin()
		&"called":
			call_in(enough(_helpers))
			made_noise.emit("toll", ears(), 0.8)
			say("%s whistles for help." % _champion.title, Hud.BAD)
		&"won":
			if stage == Stage.FIGHTING:
				stage = Stage.WON
				lift_gates()
				_finish()


## Thinks up somebody with a name.
func _invent_champion(title: String, toughness: float) -> void:
	var weapons := SEA_WEAPONS if plan.is_sea() else WEAPONS
	_champion = (SEA_CHAMPION if plan.is_sea() else CHAMPION).duplicate()
	_champion.title = title
	_champion.weapons = [weapons[random.randi() % weapons.size()]]
	if plan.is_sea() and _champion.weapons[0] not in ItemMaker.POLES:
		_champion.reach = CHAMPION.reach
	_champion.health *= toughness * dungeon.omen.health
	_champion.quakes = _champion.weapons[0] == Outfit.Item.FORGE_HAMMER or random.randf() < 0.4
	_champion.is_boss = true
	_helpers = dungeon.crew.pick(2 if plan.depth < 0.5 else 3, plan.depth * 0.8, random)
	cast.append(_champion)
	cast.append_array(_helpers)


## The one who's this foe, if it's still standing.
func _find(foe: Foe) -> Guardian:
	for guardian in standing():
		if guardian.foe == foe:
			return guardian
	return null


## One frame of a fight with them. It's over when they are.
func _fight_champion() -> void:
	var big := _find(_champion)
	if not big:
		tell(&"won")
		return
	if big.health < big.most_health * 0.6:
		tell(&"called")
	struggle = _champion.title
	boss_left = big.health / big.most_health


## What happens first.
func _begin() -> void:
	pass


## Called every frame of the fight on the leader's computer. It calls tell(&"won") when it's over.
func _fight_on(_delta: float) -> void:
	pass


func _finish() -> void:
	for guardian in standing():
		guardian.crumble()
	heal(40.0)
	shake(0.3)
	raise_chest(prize_rank, prize_spot)
