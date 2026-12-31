class_name HallRoom
extends FightRoom
## The big fights on the way down. Each hall in a dungeon wants something different from you.

enum Goal { WAVES, TOTEMS, CHAMPION }

const AT_ONCE := 4 # skeletons that can be up while the totems stand
const CHAMPION := preload("res://combat/foes/champion.tres")
const NAMES: Array[String] = ["Old Grist", "Bonesaw Meg", "The Drowned Smith", "Red Tobias", "The Quartermaster", "Mother Marrow", "Iron Pell", "Nine-Finger Knox"]
const WEAPONS: Array[Outfit.Item] = [Outfit.Item.AXE, Outfit.Item.CUTLASS, Outfit.Item.BONE_CLUB, Outfit.Item.FORGE_HAMMER]

var goal := Goal.WAVES

var _waves: Array[Array] = []
var _wave := 0
var _break := 0.0
var _totem_spots: Array[Vector2] = []
var _totems: Array[Totem] = []
var _next_call := 0.0
var _champion: Foe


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
		Goal.TOTEMS:
			_waves.append(dungeon.crew.pick(9, plan.depth * 0.85, random)) # they come up in this order
		Goal.CHAMPION:
			_champion = CHAMPION.duplicate()
			_champion.title = NAMES[random.randi() % NAMES.size()]
			_champion.weapons = [WEAPONS[random.randi() % WEAPONS.size()]]
			_champion.health *= lerpf(0.8, 1.5, plan.depth) * dungeon.omen.health
			_champion.quakes = _champion.weapons[0] == Outfit.Item.FORGE_HAMMER or random.randf() < 0.4
			_champion.is_boss = true
			_waves.append([_champion])
			_waves.append(dungeon.crew.pick(2 if plan.depth < 0.5 else 3, plan.depth * 0.8, random))
	for wave in _waves:
		cast.append_array(wave)


func _design() -> void:
	if plan.variant == RoomShapes.Hall.CHANNELS:
		_build_bridges()
	super()
	if goal == Goal.TOTEMS:
		Kit.draft(&"totem", Props.totem)
		for i in 3:
			var out := Vector2.from_angle(TAU * (i + 0.5) / 3.0 + random.randf_range(-0.3, 0.3)) * plan.reach() * 0.52
			var spot := clearest_spot(out, 1.0)
			_totem_spots.append(spot)
			take(spot, 0.75)


## Two over each channel, never opposite each other.
func _build_bridges() -> void:
	var half := plan.outline[0].half.y
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var z := end * half * random.randf_range(0.35, 0.6) + side * 1.2
			add_bridge(Rect2(side * 6.4 - 2.7, z - 1.25, 5.4, 2.5), 0.03)


func _fill() -> void:
	for i in _totem_spots.size():
		var spot := _totem_spots[i]
		var totem := Totem.make(on_floor(spot, -0.05), atan2(-spot.x, -spot.y))
		totem.struck.connect(func(where: Vector3) -> void: made_noise.emit("crack", where, 0.8))
		totem.broken.connect(tell.bind(&"totem", i))
		_totems.append(totem)
		add_child(totem)


# --- The fight ------------------------------------------------------------------------

func _begin() -> void:
	dungeon.player.shake(0.5)
	made_noise.emit("toll", dungeon.player.global_position, 1.0)
	match goal:
		Goal.WAVES:
			dungeon.say("They're coming up through the floor!", Hud.BAD)
			_break = 1.2
		Goal.TOTEMS:
			dungeon.say("Smash the three totems, or they'll never stop coming!", Hud.BAD, 4.5)
			_next_call = 1.0
		Goal.CHAMPION:
			dungeon.say("%s has been waiting for you." % _champion.title, Hud.BAD, 4.0)
			bring_in(_champion, somewhere(dungeon.player.global_position, 9.0))


func _fight_on(delta: float) -> void:
	match goal:
		Goal.WAVES: _run_waves(delta)
		Goal.TOTEMS: _run_totems(delta)
		Goal.CHAMPION: _run_champion()


func _run_waves(delta: float) -> void:
	var left := foes_left()
	if left == 0:
		if _break == PAUSE and _wave > 0:
			dungeon.heal(25.0)
		_break -= delta
		if _break <= 0.0:
			if _wave == _waves.size():
				tell(&"won")
				return
			call_in(_waves[_wave])
			_wave += 1
			_break = PAUSE
			if _wave > 1:
				made_noise.emit("toll", dungeon.player.global_position, 1.0)
				dungeon.say("The last of them!" if _wave == _waves.size() else "More of them!", Hud.BAD)
	dungeon.show_struggle("Wave %d of %d, %d left" % [maxi(_wave, 1), _waves.size(), left] if left > 0 else "Get ready...")


func _run_totems(delta: float) -> void:
	var up := _totems.filter(func(totem: Totem) -> bool: return not totem.is_broken)
	if up.is_empty():
		tell(&"won")
		return
	_next_call -= delta
	if _next_call <= 0.0 and foes_left() < AT_ONCE:
		_next_call = lerpf(4.6, 3.4, plan.depth) + (3 - up.size()) * 0.6
		var caller: Totem = up.pick_random()
		caller.flare()
		var foes := _waves[0]
		var foe: Foe = foes.pop_front()
		foes.append(foe) # round and round
		bring_in(foe, somewhere(dungeon.player.global_position, 3.5, spot_of(caller.global_position), 4.0))
	dungeon.show_struggle("%d totem%s left" % [up.size(), "" if up.size() == 1 else "s"])


func _run_champion() -> void:
	var big: Guardian = null
	for guardian in standing():
		if guardian.foe == _champion:
			big = guardian
	if not big:
		tell(&"won")
		return
	if _wave == 0 and big.health < _champion.health * 0.6:
		_wave = 1
		call_in(_waves[1])
		made_noise.emit("toll", big.position, 0.8)
		dungeon.say("%s whistles for help." % _champion.title, Hud.BAD)
	dungeon.show_struggle(_champion.title, big.health / _champion.health)


func _on_told(what: StringName, value: Variant) -> void:
	super(what, value)
	if what == &"totem":
		_totems[value].is_broken = true
		made_noise.emit("shatter", _totems[value].heart(), 0.6)
		dungeon.player.shake(0.3)


func _share_out() -> void:
	super()
	dungeon.find_good(preload("res://loot/goods/ruby.tres") if plan.depth > 0.5 else preload("res://loot/goods/pearl.tres"))
	if dungeon.key_room == self:
		dungeon.find_key()
