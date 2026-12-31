class_name Dungeon
extends Node3D
## A trip into the mountain. Every trip has its own rooms, worked out from a number: the same
## number always gives the same dungeon. It gets dug out on other threads while the iron door opens.

signal made_noise(title: String, where: Vector3, pitch: float)
signal leaving # you've asked to go back outside
signal found # something went in your sack
signal dug_out(room: Room) # a room is there now

const LAMP_COLORS: Array[Color] = [Color("ff8c2a"), Color("ff8c2a"), Color("5dffb0"), Color("6fb0ff"), Color("ff5a3c"), Color("c98bff")]
const LAVA_DAMAGE := 34.0
const SORE_SECONDS := 0.7 # a trap can't hurt you twice in a row
const BRANDS: Array[Brand] = [
	preload("res://dungeon/brands/ember_edge.tres"), preload("res://dungeon/brands/ghost_ward.tres"), preload("res://dungeon/brands/thunderclap.tres"),
	preload("res://dungeon/brands/soul_feast.tres"), preload("res://dungeon/brands/giants_grip.tres"), preload("res://dungeon/brands/quick_hands.tres"),
	preload("res://dungeon/brands/cats_feet.tres"), preload("res://dungeon/brands/salamander.tres"), preload("res://dungeon/brands/second_wind.tres"),
	preload("res://dungeon/brands/grave_robber.tres"), preload("res://dungeon/brands/long_arm.tres"), preload("res://dungeon/brands/powder_bones.tres"),
	preload("res://dungeon/brands/iron_skin.tres"),
]
const OMENS: Array[Omen] = [
	preload("res://dungeon/omens/breath.tres"), preload("res://dungeon/omens/dark.tres"), preload("res://dungeon/omens/restless.tres"),
	preload("res://dungeon/omens/powder.tres"), preload("res://dungeon/omens/haunted.tres"), preload("res://dungeon/omens/greed.tres"),
]

## Rooms and tunnels, in the order you come to them.
var rooms: Array[Room] = []
var passages: Array[Passage] = []
var plan: DungeonPlan
## Which dungeon it is.
var delve: Delve
## You're inside.
var is_on := false
## The room or tunnel you're in.
var here: Node3D
## The colour of its fires.
var flame := LAMP_COLORS[0]
## Seconds since you came in. All the traps go by this.
var clock := 0.0

## What's strange about it today.
var omen := OMENS[0]
var crew: Crew
## Every skeleton in here fights in this.
var fight := Skirmish.new()
var haul := Haul.new()
## What you've taken from the shrines, and what they add up to.
var brands: Array[Brand] = []
var powers := Powers.new()
var has_key := false
## You've beaten whoever's at the bottom.
var is_beaten := false
## The room with the vault's key in it, if there's a vault.
var key_room: Room
## The room you're locked in.
var busy: Room
var player: Player
var fighter: Fighter
var hud: Hud

var _waiting: Array[Node3D] = [] # what nobody has started on yet, closest to the door first
var _tasks: Dictionary[Node3D, int] = {} # what's being drawn right now
var _weather: Weather
var _oddities: Oddities
var _last_safe := Vector3.ZERO # where you go back to if you fall in the lava
var _sore := 0.0


func set_up(weather: Weather, with_player: Player, with_fighter: Fighter, with_hud: Hud) -> void:
	_weather = weather
	player = with_player
	fighter = with_fighter
	hud = with_hud
	fight.set_up(player, fighter, hud)


func _ready() -> void:
	fight.top_level = true # so that it's in the same place as the world
	fight.made_noise.connect(made_noise.emit)
	fight.broke.connect(func(_guardian: Guardian) -> void: haul.broken += 1)
	add_child(fight)


# --- Digging it -----------------------------------------------------------------------

## What's strange about the tunnels a number leads to.
static func omen_of(number: int) -> Omen:
	return OMENS[posmod(hash([number, "omen"]), OMENS.size())]


## Starts digging. It's ready to go into a second or two later.
func prepare(with_seed: int, with_omen: Omen = null, for_delve: Delve = preload("res://dungeon/delves/mount_cinder.tres")) -> void:
	clear()
	delve = for_delve
	Crags.bump(Vector3.ZERO) # everybody shares this, so it has to be there before the threads start
	plan = DungeonPlan.make(with_seed)
	var random := RandomNumberGenerator.new()
	random.seed = hash([with_seed, "colours"])
	flame = LAMP_COLORS[random.randi() % LAMP_COLORS.size()]
	omen = with_omen if with_omen else omen_of(with_seed)
	crew = Crew.new(omen)
	_name_rooms(random)
	for each in plan.rooms:
		var room := _new_room(each)
		room.set_up(each, self)
		rooms.append(room)
	_choose_fights(random)
	_choose_brands(random)
	for each in plan.tunnels:
		passages.append(Passage.make(each, self))
	var all: Array[Node3D] = []
	all.append_array(rooms)
	all.append_array(passages)
	all.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.plan.box.get_center().length() < b.plan.box.get_center().length())
	for each in all:
		each.hide()
		if each is Room:
			each.made_noise.connect(made_noise.emit)
		add_child(each)
		_waiting.append(each)
	_start_digging()


## Hands out work, but leaves some of the computer free so the game still runs smoothly.
func _start_digging() -> void:
	while _waiting and _tasks.size() < maxi(OS.get_processor_count() - 2, 1):
		var each: Node3D = _waiting.pop_front()
		_tasks[each] = WorkerThreadPool.add_task(each.draft, true, "Digging")


func _new_room(each: RoomPlan) -> Room:
	match each.kind:
		RoomPlan.Kind.MOUTH: return MouthRoom.new()
		RoomPlan.Kind.HALL: return HallRoom.new()
		RoomPlan.Kind.CROSSING: return CrossingRoom.new()
		RoomPlan.Kind.GAUNTLET: return GauntletRoom.new()
		RoomPlan.Kind.RIDDLE:
			match each.variant:
				RoomShapes.Riddle.BRAZIERS: return BrazierRoom.new()
				RoomShapes.Riddle.BELLS: return BellRoom.new()
			return CannonRoom.new()
		RoomPlan.Kind.SHRINE: return ShrineRoom.new()
		RoomPlan.Kind.VAULT: return VaultRoom.new()
		RoomPlan.Kind.NOOK: return NookRoom.new()
		RoomPlan.Kind.LAIR: return LairRoom.new()
		RoomPlan.Kind.ARENA:
			match each.variant:
				RoomShapes.Boss.FORGEMASTER: return ForgemasterRoom.new()
				RoomShapes.Boss.TWINS: return TwinsRoom.new()
			return CaptainRoom.new()
		RoomPlan.Kind.HOARD: return HoardRoom.new()
	return Room.new()


func _name_rooms(random: RandomNumberGenerator) -> void:
	var taken: Array[String] = []
	for each in plan.rooms:
		each.title = RoomNames.pick(each, random, taken)
		taken.append(each.title)


## Every hall in a trip wants something different from you, and the first one has the key.
func _choose_fights(random: RandomNumberGenerator) -> void:
	var goals: Array = [HallRoom.Goal.WAVES, HallRoom.Goal.TOTEMS, HallRoom.Goal.CHAMPION]
	for i in range(2, 0, -1):
		var other := random.randi_range(0, i)
		var swap: int = goals[i]
		goals[i] = goals[other]
		goals[other] = swap
	if goals[2] == HallRoom.Goal.CHAMPION: # not before you've warmed up
		goals[2] = goals[0]
		goals[0] = HallRoom.Goal.CHAMPION
	key_room = null
	for room in rooms:
		if room is HallRoom and not room.plan.is_side:
			room.choose(goals.pop_back())
			if not key_room and plan.rooms.any(func(each: RoomPlan) -> bool: return each.kind == RoomPlan.Kind.VAULT):
				key_room = room
	for room in rooms:
		if room is FightRoom:
			Skirmish.prepare(room.cast, 5.0 + room.plan.depth * 100.0)


## Three different ones for every shrine.
func _choose_brands(random: RandomNumberGenerator) -> void:
	var left := BRANDS.duplicate()
	for room in rooms:
		if room is ShrineRoom:
			var three: Array[Brand] = []
			for i in 3:
				three.append(left.pop_at(random.randi() % left.size()))
			room.offer(three)


## True when you could go in without seeing any gaps.
func is_ready() -> bool:
	return not rooms.is_empty() and around(rooms[0]).all(func(each: Node3D) -> bool: return each.is_built)


## Turns drawings into rooms, a bit every frame. The closest ones go first.
func dig(at_once := 1) -> void:
	for each: Node3D in _tasks.keys():
		if at_once <= 0:
			break
		if WorkerThreadPool.is_task_completed(_tasks[each]):
			WorkerThreadPool.wait_for_task_completion(_tasks[each])
			_tasks.erase(each)
			_build(each)
			at_once -= 1
	_start_digging()


## Finishes everything right now.
func finish() -> void:
	while _tasks:
		var each: Node3D = _tasks.keys()[0]
		WorkerThreadPool.wait_for_task_completion(_tasks[each])
		_tasks.erase(each)
		_build(each)
		_start_digging()


func _build(each: Node3D) -> void:
	each.build()
	if each is Room:
		dug_out.emit(each)


func _exit_tree() -> void:
	_stop_digging()


func _stop_digging() -> void:
	_waiting.clear()
	for each: Node3D in _tasks.keys():
		WorkerThreadPool.wait_for_task_completion(_tasks[each])
	_tasks.clear()


func clear() -> void:
	_stop_digging()
	for each: Node3D in rooms:
		each.queue_free()
	for each: Node3D in passages:
		each.queue_free()
	for each in fight.get_children():
		each.queue_free()
	fight.guardians.clear()
	if _oddities:
		_oddities.queue_free()
		_oddities = null
	rooms.clear()
	passages.clear()
	if plan:
		plan.forget()
	here = null
	busy = null
	key_room = null
	plan = null
	is_on = false
	if _weather:
		_weather.gloom = null


# --- Being in it ----------------------------------------------------------------------

func enter() -> void:
	is_on = true
	clock = 0.0
	haul = Haul.new()
	haul.rooms_in_all = rooms.size()
	brands.clear()
	_use(Powers.new())
	has_key = false
	is_beaten = false
	busy = null
	fight.start_again()
	_oddities = Oddities.new()
	_oddities.set_up(self)
	add_child(_oddities)
	var door := rooms[0].plan.doors[0]
	player.go_ashore(to_global(door.spot - door.out * 3.8 + Vector3.UP * 0.1), rad_to_deg(atan2(door.out.x, door.out.z)))
	_last_safe = player.global_position
	_go_to(rooms[0])
	_weather.gloom = _gloom()


## You're outside again.
func leave() -> void:
	clear()
	_use(Powers.new())
	hud.show_struggle("")
	hud.show_trip(null)


## The same brands work for your sword arm and your legs.
func _use(new_powers: Powers) -> void:
	powers = new_powers
	fighter.powers = new_powers
	player.powers = new_powers


## Called once a frame, after you've moved.
func update(delta: float) -> void:
	dig()
	Person.keep_drawing() # there's nobody about yet to do it
	if not is_on:
		return
	clock += delta
	haul.seconds = clock
	_sore -= delta
	var now := _whats_at(player.global_position)
	if now and now != here:
		_go_to(now)
	_weather.gloom = _weather.gloom.mix(_gloom(), 1.0 - exp(-1.3 * delta))
	_mind_the_lava()
	for each in around(here):
		if each is Room and each.is_built:
			each.update(delta)
	fight.act(delta)
	_oddities.update(delta)


func _whats_at(point: Vector3) -> Node3D:
	if here and here.holds(point):
		return here
	for each in around(here):
		if each.holds(point):
			return each
	return null


## Shows what you can see from here, and hides the rest.
func _go_to(where: Node3D) -> void:
	here = where
	var seen := around(here, 3)
	for each: Node3D in rooms:
		each.visible = each in seen
	for each: Node3D in passages:
		each.visible = each in seen
	if here is Room:
		powers.wards_left = int(powers.ward)
	if not here.is_known:
		here.is_known = true
		if here is Room:
			haul.rooms += 1
			if here.plan.title != "":
				hud.say(here.plan.title, Hud.GOLD, 2.6)
			here.meet()


## Somewhere, and everything you could see from there: the tunnels, and the rooms at their other ends.
func around(where: Node3D, steps := 2) -> Array[Node3D]:
	var list: Array[Node3D] = [where]
	for step in steps:
		for each: Node3D in list.duplicate():
			for next: Hollow in each.plan.neighbours:
				var node: Node3D = rooms[next.index] if next is RoomPlan else passages[plan.tunnels.find(next)]
				if node not in list:
					list.append(node)
	return list


## Puts you back on dry land if you fall in.
func _mind_the_lava() -> void:
	var room := here as Room
	var you := player.global_position
	if to_local(you).y < here.plan.box.position.y - 6.0: # just in case there's ever a hole
		player.velocity = Vector3.ZERO
		player.global_position = _last_safe + Vector3.UP * 0.1
		return
	if not room or player.has_fallen:
		return
	if room.burns_at(you):
		made_noise.emit("sizzle", you, 0.6)
		Burst.geyser(fight, you, 1.6)
		fighter.burn(LAVA_DAMAGE, you)
		hud.blind(Room.LAVA_LIGHT)
		player.velocity = Vector3.ZERO
		player.global_position = _last_safe + Vector3.UP * 0.05
	elif player.is_on_floor() and room.can_stand(you):
		_last_safe = you


## True on planks, for the sound of your feet.
func is_on_wood(feet: Vector3) -> bool:
	return here is Room and here.is_on_bridge(feet)


## Skeletons, and the ways out of here.
func compass_marks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	for guardian in fight.standing():
		marks.append({"at": guardian.position, "kind": Compass.Kind.SKELETON, "label": ""})
	var front := rooms[0].plan.doors[0]
	marks.append({"at": to_global(front.spot), "kind": Compass.Kind.VILLAGE, "label": "Way out"})
	if here is Passage:
		if not here.plan.is_secret and not here.plan.to.is_side:
			marks.append({"at": to_global(here.plan.end.spot), "kind": Compass.Kind.TREASURE, "label": "Deeper"})
	elif not busy:
		for door in here.plan.doors:
			if here.is_way_on(door):
				marks.append({"at": to_global(door.spot), "kind": Compass.Kind.TREASURE, "label": "Deeper"})
	return marks


## What the light's like here.
func _gloom() -> Weather.Gloom:
	var light: Weather.Gloom
	match here.plan.look:
		Hollow.Look.MINE: light = Weather.Gloom.new(Color(0.47, 0.48, 0.51), Color(0.45, 0.39, 0.33), Color(0.085, 0.085, 0.09), 80.0)
		Hollow.Look.FOUNDRY: light = Weather.Gloom.new(Color(0.51, 0.47, 0.44), Color(0.54, 0.41, 0.31), Color(0.13, 0.09, 0.07), 85.0)
		_: light = Weather.Gloom.new(Color(0.57, 0.49, 0.51), Color(0.65, 0.42, 0.31), Color(0.15, 0.065, 0.05), 80.0)
	var kind: RoomPlan.Kind = here.plan.kind if here is Room else RoomPlan.Kind.MOUTH
	if kind == RoomPlan.Kind.ARENA: # you have to see what's coming
		light.above *= 1.7
		light.below *= 1.5
	elif omen.is_dark and kind not in Room.ALWAYS_LIT:
		light.above = Color(0.54, 0.6, 0.74) # dim and cold, but enough to fight by
		light.below = Color(0.38, 0.4, 0.5)
	return light


# --- What rooms use -------------------------------------------------------------------

func say(text: String, color := Hud.PLAIN, seconds := 3.0) -> void:
	hud.say(text, color, seconds)


## A tip at the bottom of the screen.
func explain(text: String, seconds := 8.0) -> void:
	hud.explain(text, seconds)


## The panel at the top. `boss` is somebody's health, from 0 to 1.
func show_struggle(text: String, boss := -1.0) -> void:
	hud.show_struggle(text, here.danger() if here is Room else 1, boss)


## Its number in the list, for the mark on the stone.
func which_omen() -> int:
	return OMENS.find(omen)


## Restless skeletons that are about to get up again in a room.
func rising_in(room: Room) -> int:
	return _oddities.rising_in(room)


func has_torch() -> bool:
	return fighter.is_holding(Outfit.Item.TORCH)


func heal(amount: float) -> void:
	fighter.heal(amount)


## For traps. You can't block them.
func hurt_you(damage: float, from: Vector3, is_fire := false) -> bool:
	if _sore > 0.0 or player.has_fallen:
		return false
	_sore = SORE_SECONDS
	if is_fire:
		fighter.burn(damage, from)
	else:
		fighter.take_shot(damage, from)
	return true


func find_gold(amount: int) -> void:
	amount = roundi(amount * omen.gold * powers.greed)
	haul.gold += amount
	say("+%d gold" % amount, Hud.GOLD, 1.6)
	found.emit()


func find_good(good: Good) -> void:
	haul.goods.append(good)
	say("+1 %s" % good.display_name, Hud.GOOD, 2.2)
	found.emit()


func find_gear(gear: Gear) -> void:
	haul.gear.append(gear)
	say("%s! %s." % [gear.title, gear.note], Hud.GOLD, 6.0)
	found.emit()


func find_key() -> void:
	has_key = true
	say("A heavy key. There must be a vault somewhere.", Hud.GOLD, 5.0)
	found.emit()


func take_brand(brand: Brand) -> void:
	brands.append(brand)
	powers.add(brand.changes)
	say("%s: %s" % [brand.title, brand.note], brand.color.lightened(0.25), 5.0)
	found.emit()
