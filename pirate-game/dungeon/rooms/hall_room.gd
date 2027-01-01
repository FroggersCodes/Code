class_name HallRoom
extends FightRoom
## The big fights on the way down. Each hall in a dungeon wants something different from you.

enum Goal { WAVES, STAKES, CHAMPION }

const AT_ONCE := 4 # skeletons that can be up while the stakes stand
const MORE_AT_ONCE := 3 # for every friend who's in here with you
const NAMES: Array[String] = ["Old Grist", "Bonesaw Meg", "The Drowned Smith", "Red Tobias", "The Quartermaster", "Mother Marrow", "Iron Pell", "Nine-Finger Knox"]
const SEA_NAMES: Array[String] = ["Captain Brack", "The Pearl Widow", "Salt Annie", "Barnacle Joss", "The Queen's Diver", "Old Undertow", "Sister Kelp", "The Tide Reeve"]

var goal := Goal.WAVES

var _waves: Array[Array] = []
var _wave := 0
var _break := 0.0
var _stake_spots: Array[Vector2] = []
var _stakes: Array[SkullStake] = []
var _next_call := 0.0


# --- Getting it ready -----------------------------------------------------------------

## Decides who'll be in it. This has to come before draft().
func choose(what: Goal) -> void:
	goal = what
	prize_rank = 2 if plan.depth < 0.35 else 3
	match goal:
		Goal.WAVES:
			var sizes: Array = [2, 3] if plan.depth < 0.3 else [3, 4] if plan.depth < 0.55 else [3, 4, 4]
			for size: int in sizes:
				_waves.append(dungeon.crew.pick(size, plan.depth, random))
		Goal.STAKES:
			_waves.append(dungeon.crew.pick(9, plan.depth * 0.85, random)) # they come up in this order
		Goal.CHAMPION:
			var names := SEA_NAMES if plan.is_sea() else NAMES
			_invent_champion(names[random.randi() % names.size()], lerpf(0.65, 1.2, plan.depth))
	for wave in _waves:
		cast.append_array(wave)


func _design() -> void:
	if plan.variant == RoomShapes.Hall.CHANNELS:
		_build_bridges()
	super()
	if goal == Goal.STAKES:
		if plan.is_sea():
			Kit.draft(&"siren", DrownedProps.siren)
		else:
			Kit.draft(&"skull_stake", Props.skull_stake)
		for i in 3:
			var out := Vector2.from_angle(TAU * (i + 0.5) / 3.0 + random.randf_range(-0.3, 0.3)) * plan.reach() * 0.52
			var spot := clearest_spot(out, 1.0)
			_stake_spots.append(spot)
			take(spot, 0.75)


## Two over each channel, never opposite each other.
func _build_bridges() -> void:
	var half := plan.outline[0].half.y
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var z := end * half * random.randf_range(0.35, 0.6) + side * 1.2
			add_bridge(Rect2(side * 6.4 - 2.7, z - 1.25, 5.4, 2.5), 0.03)


func _fill() -> void:
	for i in _stake_spots.size():
		var spot := _stake_spots[i]
		var stake := SkullStake.make(on_floor(spot, -0.05), atan2(-spot.x, -spot.y), plan.is_sea())
		stake.struck.connect(func(where: Vector3) -> void: made_noise.emit("crack", where, 0.8))
		stake.broken.connect(func() -> void: made_noise.emit("shatter", stake.heart(), 0.6))
		stake.broken.connect(tell.bind(&"stake", i))
		_stakes.append(stake)
		add_sturdy(stake)


# --- The fight ------------------------------------------------------------------------

func _begin() -> void:
	shake(0.5)
	made_noise.emit("toll", ears(), 1.0)
	match goal:
		Goal.WAVES:
			say("They're coming up out of the sand!" if plan.is_sea() else "They're coming up through the floor!", Hud.BAD)
			_break = 1.2
		Goal.STAKES:
			say("Smash the three singing shells, or they'll never stop coming!" if plan.is_sea() else "Smash the three skull stakes, or they'll never stop coming!", Hud.BAD, 4.5)
			_next_call = 1.0
		Goal.CHAMPION:
			say("%s has been waiting for you." % _champion.title, Hud.BAD, 4.0)
			bring_in(_champion, somewhere(9.0))


func _fight_on(delta: float) -> void:
	match goal:
		Goal.WAVES: _run_waves(delta)
		Goal.STAKES: _run_stakes(delta)
		Goal.CHAMPION: _fight_champion()


func _run_waves(delta: float) -> void:
	var left := foes_left()
	if left == 0:
		if _break == PAUSE and _wave > 0:
			tell(&"breath", _wave)
		_break -= delta
		if _break <= 0.0:
			if _wave == _waves.size():
				tell(&"won")
				return
			tell(&"wave", _wave + 1)
	struggle = "Wave %d of %d, %d left" % [maxi(_wave, 1), _waves.size(), left] if left > 0 else "Get ready..."


func _run_stakes(delta: float) -> void:
	var up := _stakes.filter(func(stake: SkullStake) -> bool: return not stake.is_broken)
	if up.is_empty():
		tell(&"won")
		return
	_next_call -= delta
	var friends := people().size() - 1
	if _next_call <= 0.0 and foes_left() < AT_ONCE + MORE_AT_ONCE * friends:
		_next_call = (lerpf(4.6, 3.4, plan.depth) + (3 - up.size()) * 0.6) / (1.0 + friends * MORE)
		var caller: SkullStake = up.pick_random()
		tell(&"flare", _stakes.find(caller))
		var foes := _waves[0]
		var foe: Foe = foes.pop_front()
		foes.append(foe) # round and round
		bring_in(foe, somewhere(3.5, spot_of(caller.global_position), 4.0))
	struggle = "%d %s%s left" % [up.size(), "singing shell" if plan.is_sea() else "skull stake", "" if up.size() == 1 else "s"]


func knows(what: StringName, which: int) -> bool:
	match what:
		&"stake", &"flare": return which < _stakes.size()
		&"wave", &"breath": return which > 0 and which <= _waves.size()
	return super(what, which)


func on_told(what: StringName, value: int) -> void:
	super(what, value)
	match what:
		&"stake":
			_stakes[value].smash()
			shake(0.3)
		&"flare": _stakes[value].flare()
		&"breath": heal(25.0)
		&"wave":
			_wave = value
			_break = PAUSE
			call_in(enough(_waves[_wave - 1]))
			if _wave > 1:
				made_noise.emit("toll", ears(), 1.0)
				say("The last of them!" if _wave == _waves.size() else "More of them!", Hud.BAD)


func _share_out(box: Strongbox) -> void:
	super(box)
	dungeon.find_good(preload("res://loot/goods/ruby.tres") if plan.depth > 0.5 else preload("res://loot/goods/pearl.tres"))
	if dungeon.key_room == self:
		dungeon.find_key()
