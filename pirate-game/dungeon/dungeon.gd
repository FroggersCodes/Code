class_name Dungeon
extends Node3D
## A trip into the mountain. Every trip has its own rooms, worked out from a number: the same
## number always gives the same dungeon. It gets dug out on other threads while the iron door opens.
##
## Whoever opened the door leads the trip, and friends can follow them in. They all dig out the same dungeon, and
## the leader's computer decides what happens in it. When you're on your own, you're the leader.

signal made_noise(title: String, where: Vector3, pitch: float)
signal page_taken # a page of Captain Bell's log, which was in the hoard
signal boss_fell(boss: int) # you've beaten whoever's at the bottom, from RoomShapes.Boss
signal leaving # you've asked to go back outside
signal found # something went in your sack
signal paid(gold: int) # which is yours already
signal unearthed(prize: Prize, where: Transform3D, seconds: float) # something big enough to need carrying, in a moment
signal sent_up # you've put what's in your arms on a hoist
signal dug_out(room: Room) # a room is there now
signal slipped_in(room: Room, where: Vector3, facing: float) # you're squeezing through the bars of a gate

# For your friends' computers.
signal happened(event: Vector3i) # if you're leading
signal asked(event: Vector3i) # if you aren't, but you've done something
signal chipped(room: int, thing: int, amount: float, where: Vector3) # you've damaged something that takes a few blows

## Everything lasting that can happen in a room, in the same order on every computer. The first few are things that
## anybody can do. The rest is up to whoever's leading.
const EVENTS: Array[StringName] = [&"urn", &"keg", &"secret", &"opened", &"scooped", &"lit", &"stake", &"listen", &"ring", &"light",
		&"taken", &"loaded", &"lit_fuse", &"unlocked", &"hoisted", &"out",
		&"begin", &"guards", &"wave", &"breath", &"flare", &"called", &"worse", &"guns", &"swap", &"solved", &"won"]
const DEEDS := 16
## These can happen again and again. Everything else only happens once.
const REPEATS: Array[StringName] = [&"listen", &"ring", &"light", &"flare", &"guns", &"swap", &"out", &"hoisted"]
const ASK_AGAIN := 0.4 # seconds
const WAY_OFF := 1.0 # seconds between two clocks, before one of them has to jump

const LAMP_COLORS: Array[Color] = [Color("ff8c2a"), Color("ff8c2a"), Color("5dffb0"), Color("6fb0ff"), Color("ff5a3c"), Color("c98bff")]
const PEARL_COLORS: Array[Color] = [Color("7df0dd"), Color("9fd8ff"), Color("ffe0a8"), Color("ffa6c9"), Color("c3a4ff"), Color("a8f5a0")]
const LAVA_DAMAGE := 34.0
const STING_DAMAGE := 22.0 # what's at the bottom of the trenches in the sea
const SORE_SECONDS := 0.7 # a trap can't hurt you twice in a row
## Brands that are only any good in one of them.
const MOUNTAIN_BRANDS: Array[Brand] = [preload("res://dungeon/brands/salamander.tres"), preload("res://dungeon/brands/ember_edge.tres"), preload("res://dungeon/brands/cats_feet.tres")]
const SEA_BRANDS: Array[Brand] = [preload("res://dungeon/brands/manta_wings.tres"), preload("res://dungeon/brands/mother_of_pearl.tres"), preload("res://dungeon/brands/riptide.tres")]
const BRANDS: Array[Brand] = [
	preload("res://dungeon/brands/ember_edge.tres"), preload("res://dungeon/brands/ghost_ward.tres"), preload("res://dungeon/brands/thunderclap.tres"),
	preload("res://dungeon/brands/soul_feast.tres"), preload("res://dungeon/brands/giants_grip.tres"), preload("res://dungeon/brands/quick_hands.tres"),
	preload("res://dungeon/brands/cats_feet.tres"), preload("res://dungeon/brands/salamander.tres"), preload("res://dungeon/brands/second_wind.tres"),
	preload("res://dungeon/brands/grave_robber.tres"), preload("res://dungeon/brands/long_arm.tres"), preload("res://dungeon/brands/powder_bones.tres"),
	preload("res://dungeon/brands/manta_wings.tres"), preload("res://dungeon/brands/mother_of_pearl.tres"), preload("res://dungeon/brands/riptide.tres"),
	preload("res://dungeon/brands/iron_skin.tres"),
]
const SEA_OMENS: Array[Omen] = [
	preload("res://dungeon/omens/boiling.tres"), preload("res://dungeon/omens/no_glow.tres"), preload("res://dungeon/omens/restless.tres"),
	preload("res://dungeon/omens/puffers.tres"), preload("res://dungeon/omens/haunted.tres"), preload("res://dungeon/omens/greed.tres"),
]
const OMENS: Array[Omen] = [
	preload("res://dungeon/omens/breath.tres"), preload("res://dungeon/omens/dark.tres"), preload("res://dungeon/omens/restless.tres"),
	preload("res://dungeon/omens/powder.tres"), preload("res://dungeon/omens/haunted.tres"), preload("res://dungeon/omens/greed.tres"),
]

## Says whether there's still a page of the log in here for you.
var wants_page := func() -> bool: return false
## Says whether the totem's still here as far as you're concerned, and who you've beaten so far: see Captain.beaten.
var wants_totem := func() -> bool: return false
var who_is_beaten := func() -> int: return 0
## Says whether what you opened it with would still work if you left now.
var is_unfinished := func() -> bool: return false
## Rooms and tunnels, in the order you come to them.
var rooms: Array[Room] = []
var passages: Array[Passage] = []
var plan: DungeonPlan
## Which dungeon it is, and the number it was worked out from.
var delve: Delve
var number := 0
## Every skeleton that could come up in here, in the same order on every computer.
var foes: Array[Foe] = []
## You're inside.
var is_on := false
## The room or tunnel you're in.
var here: Node3D
## The colour of its fires.
var flame := LAMP_COLORS[0]
## Seconds since the leader came in. All the traps go by this.
var clock := 0.0
## Your friends, if there are any.
var party: Party
var is_led_by_you := true
## Everything that has happened so far, if you're leading. Anybody who comes in later gets to hear it.
var story: Array[Vector3i] = []
## True while you're hearing about what happened before you came in.
var is_catching_up := false

## What's strange about it today.
var omen := OMENS[0]
var crew: Crew
## Every skeleton in here fights in this.
var fight := Brawl.new()
var haul := Haul.new()
## What you've taken from the shrines, and what they add up to.
var brands: Array[Brand] = []
var powers := Powers.new()
var has_key := false
## You've beaten whoever's at the bottom.
var is_beaten := false
## The room with the vault's key in it, if there's a vault.
var key_room: Room
## The room you're locked in, if you are.
var busy: Room:
	get:
		return here if here is FightRoom and here.stage == FightRoom.Stage.FIGHTING and not here.gates.is_empty() else null
var player: Player
var fighter: Fighter
var hud: Hud
var porter: Porter
## The share of the gold that's still there.
var left_over := 1.0

var _waiting: Array[Node3D] = [] # what nobody has started on yet, closest to the door first
var _tasks: Dictionary[Node3D, int] = {} # what's being drawn right now
var _weather: Weather
var _oddities: Oddities
var _snow: CPUParticles3D # specks that drift past you in the sea
var _last_safe := Vector3.ZERO # where you go back to if you fall in the lava
var _sore := 0.0
var _company: Array[Mate] = [] # friends who are in here too
var _places: Dictionary[Mate, Node3D] = {} # and which room or tunnel they're in
var _is_done: Dictionary[Vector3i, bool] = {}
var _asked_at: Dictionary[Vector3i, float] = {}
var _is_hearing := false
var _clock_off := 0.0 # how far your clock is behind the leader's


func set_up(weather: Weather, with_player: Player, with_fighter: Fighter, with_hud: Hud) -> void:
	_weather = weather
	player = with_player
	fighter = with_fighter
	hud = with_hud
	fight.set_up(player, fighter, hud)


func _ready() -> void:
	fight.dungeon = self
	fight.top_level = true # so that it's in the same place as the world
	fight.made_noise.connect(_pass_on)
	fight.broke.connect(func(_guardian: Guardian) -> void: haul.broken += 1)
	add_child(fight)


# --- Digging it -----------------------------------------------------------------------

## What's strange about the tunnels a number leads to.
static func omen_of(a_number: int, in_realm := Delve.Realm.MOUNTAIN) -> Omen:
	var list := omens_in(in_realm)
	return list[posmod(hash([a_number, "omen"]), list.size())]


static func omens_in(realm: Delve.Realm) -> Array[Omen]:
	return SEA_OMENS if realm == Delve.Realm.SEA else OMENS


## It's the one under the sea.
func is_sea() -> bool:
	return delve != null and delve.realm == Delve.Realm.SEA


## Starts digging. It's ready to go into a second or two later.
func prepare(with_seed: int, with_omen: Omen = null, for_delve: Delve = preload("res://dungeon/delves/mount_cinder.tres")) -> void:
	clear()
	number = with_seed
	delve = for_delve
	Crags.bump(Vector3.ZERO) # everybody shares this, so it has to be there before the threads start
	plan = DungeonPlan.make(with_seed, delve.realm)
	var random := RandomNumberGenerator.new()
	random.seed = hash([with_seed, "colours"])
	var colors := PEARL_COLORS if is_sea() else LAMP_COLORS
	flame = colors[random.randi() % colors.size()]
	omen = with_omen if with_omen else omen_of(with_seed, delve.realm)
	crew = Crew.new(omen, is_sea())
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
			each.made_noise.connect(_pass_on)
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
		RoomPlan.Kind.CROSSING: return DriftRoom.new() if is_sea() else CrossingRoom.new()
		RoomPlan.Kind.GAUNTLET: return LurkerRoom.new() if is_sea() else GauntletRoom.new()
		RoomPlan.Kind.RIDDLE:
			if is_sea():
				return [MirrorRoom, ShellRoom, LanternRoom][each.variant].new()
			match each.variant:
				RoomShapes.Riddle.BRAZIERS: return BrazierRoom.new()
				RoomShapes.Riddle.BELLS: return BellRoom.new()
			return CannonRoom.new()
		RoomPlan.Kind.SHRINE: return ShrineRoom.new()
		RoomPlan.Kind.VAULT: return VaultRoom.new()
		RoomPlan.Kind.NOOK: return NookRoom.new()
		RoomPlan.Kind.LAIR: return LairRoom.new()
		RoomPlan.Kind.ARENA:
			if is_sea():
				return [KingRoom, KrakenRoom, AnglerRoom][each.variant].new()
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
	var goals: Array = [HallRoom.Goal.WAVES, HallRoom.Goal.STAKES, HallRoom.Goal.CHAMPION]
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
		Skirmish.prepare(room.cast, 5.0 + room.plan.depth * 100.0)
		for foe in room.cast:
			if foe not in foes:
				foes.append(foe)


## Three different ones for every shrine.
func _choose_brands(random: RandomNumberGenerator) -> void:
	var wrong := MOUNTAIN_BRANDS if is_sea() else SEA_BRANDS
	var left := BRANDS.filter(func(brand: Brand) -> bool: return brand not in wrong)
	for room in rooms:
		if room is ShrineRoom:
			var three: Array[Brand] = []
			for i in 3:
				three.append(left.pop_at(random.randi() % left.size()))
			room.offer(three)


## Something that's only the same for two dungeons if they are. Not every computer rounds things off in the same way,
## so once in a blue moon the same number could give two different ones.
func fingerprint() -> int:
	var about := []
	for each in plan.rooms:
		about.append_array([each.kind, each.variant, each.look, each.luck, each.doors.size(), Vector3i((each.middle * 2.0).round())])
	for each in plan.tunnels:
		about.append_array([each.from.index, each.to.index, each.is_secret])
	return hash(about)


## True when it's all there.
func is_dug() -> bool:
	return not rooms.is_empty() and _tasks.is_empty() and _waiting.is_empty()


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
		Errands.finish(_tasks[each])
		_tasks.erase(each)
		_build(each)
		_start_digging()


func _build(each: Node3D) -> void:
	each.build()
	if each is Room:
		dug_out.emit(each)


func _exit_tree() -> void:
	_stop_digging()
	if plan:
		plan.forget()


func _stop_digging() -> void:
	_waiting.clear()
	for each: Node3D in _tasks.keys():
		Errands.finish(_tasks[each])
	_tasks.clear()


func clear() -> void:
	_stop_digging()
	for each: Node3D in rooms:
		each.queue_free()
	for each: Node3D in passages:
		each.queue_free()
	fight.clear()
	if _oddities:
		_oddities.queue_free()
		_oddities = null
	rooms.clear()
	passages.clear()
	foes.clear()
	story.clear()
	_is_done.clear()
	_asked_at.clear()
	_company.clear()
	_places.clear()
	if plan:
		plan.forget()
	here = null
	key_room = null
	plan = null
	number = 0
	is_on = false
	_dive(false)
	if _weather:
		_weather.gloom = null


# --- Being in it ----------------------------------------------------------------------

func enter(as_leader := true) -> void:
	is_on = true
	_dive(is_sea())
	is_led_by_you = as_leader
	fight.is_copy = not as_leader
	fight.party = party
	clock = 0.0
	_clock_off = 0.0
	haul = Haul.new()
	haul.rooms_in_all = rooms.size()
	brands.clear()
	_use(Powers.new())
	has_key = false
	is_beaten = false
	fight.start_again()
	_oddities = Oddities.new()
	_oddities.set_up(self)
	add_child(_oddities)
	var door := rooms[0].plan.doors[0]
	player.go_ashore(to_global(door.spot - door.out * 3.8 + Vector3.UP * 0.1), rad_to_deg(atan2(door.out.x, door.out.z)))
	_last_safe = player.global_position
	go_to(rooms[0])
	_weather.gloom = _gloom()


## You're outside again.
func leave() -> void:
	clear()
	_use(Powers.new())
	hud.show_struggle("")
	hud.show_trip(null)


## Under the sea you can breathe, don't ask how, but you move like you're in water. So does everything else.
func _dive(is_under: bool) -> void:
	Burst.is_under_water = is_under
	if player:
		player.is_sunk = is_under
		player.hands.burn_cold(is_under)
	if is_under and not _snow:
		_snow = SeaLife.snow()
		add_child(_snow)
	elif not is_under and _snow:
		_snow.queue_free()
		_snow = null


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
	var sooner := clampf(_clock_off, -0.15 * delta, 0.15 * delta)
	_clock_off -= sooner
	clock += delta + sooner
	haul.seconds += delta
	_sore -= delta
	_find_friends()
	var now := _whats_at(player.global_position, here)
	if now and now != here:
		go_to(now)
	_weather.gloom = _weather.gloom.mix(_gloom(), 1.0 - exp(-1.3 * delta))
	_mind_the_lava()
	player.drift = Vector3.ZERO
	for room in _awake():
		room.update(delta)
	fight.act(delta)
	_oddities.update(delta)
	if _snow:
		_snow.global_position = player.camera.global_position
	_show_struggle()


## The room or tunnel at a point. It'll be close to `near`.
func _whats_at(point: Vector3, near: Node3D) -> Node3D:
	if near.holds(point):
		return near
	for each in around(near):
		if each.holds(point):
			return each
	return null


## Rooms where something could be going on. If you're leading you have to keep an eye on everybody.
func _awake() -> Array[Room]:
	var list: Array[Room] = []
	var places: Array[Node3D] = [here]
	if is_led_by_you:
		for mate in _company:
			if place_of(mate) not in places:
				places.append(place_of(mate))
	for place in places:
		for each in around(place):
			if each is Room and each.is_built and each not in list:
				list.append(each)
	return list


## What's at the top of the screen while you're in a fight.
func _show_struggle() -> void:
	var room := here as FightRoom
	if room and room.stage == FightRoom.Stage.FIGHTING:
		hud.show_struggle(room.struggle, room.danger(), room.boss_left)
	else:
		hud.show_struggle("")


## Shows what you can see from here, and hides the rest.
func go_to(where: Node3D) -> void:
	here = where
	var seen := around(here, 3)
	for each: Node3D in rooms:
		each.visible = each in seen
	for each: Node3D in passages:
		each.visible = each in seen
	if here is Room:
		powers.wards_left = int(powers.ward)
	here.is_charted = true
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
	if not room:
		if player.is_on_floor():
			_last_safe = you
		return
	if player.has_fallen: # no friend could get to you out in the lava
		if room.burns_at(you) or room is CrossingRoom and player.is_on_floor() and not room.can_stand(you):
			player.velocity = Vector3.ZERO
			player.global_position = _last_safe + Vector3.UP * 0.05
	elif room.burns_at(you):
		if is_sea():
			made_noise.emit("zap", you, 0.8)
			Burst.steam(fight, you, 1.6)
		else:
			made_noise.emit("sizzle", you, 0.6)
			Burst.geyser(fight, you, 1.6)
		fighter.burn(STING_DAMAGE if is_sea() else LAVA_DAMAGE, you)
		hud.blind(room.lake_light())
		player.velocity = Vector3.ZERO
		player.global_position = _last_safe + Vector3.UP * 0.05
	elif player.is_on_floor() and room.can_stand(you):
		_last_safe = you


## Whether you could put something down there and get it back.
func is_solid(where: Vector3) -> bool:
	var room := _whats_at(where, here) as Room
	return not room or room.can_stand(where) and not room.burns_at(where)


## True on planks, for the sound of your feet.
func is_on_wood(feet: Vector3) -> bool:
	return here is Room and here.is_on_bridge(feet)


## Skeletons, friends, and the ways out of here.
func compass_marks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	for guardian in fight.standing():
		if guardian.visible:
			marks.append({"at": guardian.position, "kind": Compass.Kind.SKELETON, "label": ""})
	for mate in _company:
		marks.append({"at": mate.global_position, "kind": Compass.Kind.FRIEND, "label": mate.called})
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
		Hollow.Look.HEART: light = Weather.Gloom.new(Color(0.57, 0.49, 0.51), Color(0.65, 0.42, 0.31), Color(0.15, 0.065, 0.05), 80.0)
		Hollow.Look.REEF: light = Weather.Gloom.new(Color(0.66, 0.82, 0.84), Color(0.56, 0.62, 0.57), Color(0.07, 0.27, 0.31), 54.0)
		Hollow.Look.PALACE: light = Weather.Gloom.new(Color(0.58, 0.70, 0.77), Color(0.47, 0.54, 0.57), Color(0.05, 0.18, 0.245), 60.0)
		_: light = Weather.Gloom.new(Color(0.43, 0.50, 0.66), Color(0.42, 0.37, 0.55), Color(0.03, 0.05, 0.105), 56.0)
	var kind: RoomPlan.Kind = here.plan.kind if here is Room else RoomPlan.Kind.MOUTH
	if kind == RoomPlan.Kind.ARENA: # you have to see what's coming
		light.above *= 1.7
		light.below *= 1.5
	elif omen.is_dark and kind not in Room.ALWAYS_LIT:
		light.above = Color(0.54, 0.6, 0.74) # dim and cold, but enough to fight by
		light.below = Color(0.38, 0.4, 0.5)
	return light


# --- What happens in it ---------------------------------------------------------------
# Nothing lasting ever changes in any other way. An event is three numbers: the room, what happened in there, and which
# urn, chest or bell it was about.

## Somebody has done something in a room, or it's time for the next part of a fight. If you aren't leading, you can only
## ask for it.
func tell(room: Room, what: StringName, which: int) -> void:
	var event := Vector3i(room.plan.index, EVENTS.find(what), which)
	if is_led_by_you:
		happen(event)
	elif not _is_hearing and event.y < DEEDS and haul.seconds - _asked_at.get(event, -INF) > ASK_AGAIN:
		_asked_at[event] = haul.seconds
		asked.emit(event)


## Makes it so, if that's possible. Only on the leader's computer.
func happen(event: Vector3i) -> void:
	if event in _is_done or not _makes_sense(event) or not rooms[event.x].allows(EVENTS[event.y], event.z):
		return
	if EVENTS[event.y] not in REPEATS:
		_is_done[event] = true
		story.append(event)
	happened.emit(event) # before anything that comes of it
	rooms[event.x].on_told(EVENTS[event.y], event.z)


## The leader says it's happened. Whatever comes of it, they'll say so as well.
func hear(event: Vector3i) -> void:
	if not is_led_by_you and _makes_sense(event):
		_is_hearing = true
		rooms[event.x].on_told(EVENTS[event.y], event.z)
		_is_hearing = false


func _makes_sense(event: Vector3i) -> bool:
	return is_on and event.x >= 0 and event.x < rooms.size() and event.y >= 0 and event.y < EVENTS.size() and event.z >= 0 \
			and rooms[event.x].is_built and rooms[event.x].knows(EVENTS[event.y], event.z)


## How each room is, for things that aren't in the story because they keep changing.
func sum_up() -> PackedInt32Array:
	var sums := PackedInt32Array()
	for room in rooms:
		sums.append(room.sum_up())
	return sums


## Everything that happened before you came in, without any noise or fuss. `charted` is a yes or no for every room and
## then for every tunnel.
func catch_up(seconds: float, so_far: Array[Vector3i], sums: PackedInt32Array, charted: PackedByteArray) -> void:
	clock = seconds
	is_catching_up = true
	Burst.is_quiet = true
	for event in so_far:
		hear(event)
	for i in mini(sums.size(), rooms.size()):
		rooms[i].catch_up(sums[i])
	Burst.is_quiet = false
	is_catching_up = false
	for i in mini(charted.size(), rooms.size() + passages.size()):
		if charted[i]:
			(rooms[i] if i < rooms.size() else passages[i - rooms.size()]).is_charted = true


func whats_charted() -> PackedByteArray:
	var charted := PackedByteArray()
	for room in rooms:
		charted.append(int(room.is_charted))
	for passage in passages:
		charted.append(int(passage.is_charted))
	return charted


## What time it is for the leader.
func set_clock(seconds: float) -> void:
	_clock_off = seconds - clock
	if absf(_clock_off) > WAY_OFF:
		clock = seconds
		_clock_off = 0.0


## A friend's damaged something that takes a few blows.
func chip(room: int, thing: int, amount: float, where: Vector3) -> void:
	if is_on and room >= 0 and room < rooms.size() and thing >= 0 and thing < rooms[room].sturdy.size():
		rooms[room].sturdy[thing].chip(amount, where)


func _pass_on(title: String, where: Vector3, pitch: float) -> void:
	if not is_catching_up:
		made_noise.emit(title, where, pitch)


# --- Who's in it ----------------------------------------------------------------------

## Friends who are in here with you.
func company() -> Array[Mate]:
	return _company


func everyone() -> Array[Node3D]:
	var list: Array[Node3D] = [player]
	list.append_array(_company)
	return list


func _find_friends() -> void:
	_company.clear()
	if not party:
		return
	for mate in party.mates:
		if not mate.is_known or mate.place != Mate.Place.DUNGEON:
			_places.erase(mate)
			continue
		_company.append(mate)
		var now := _whats_at(mate.global_position, _places.get(mate, rooms[0]))
		if not now: # they've gone straight to somewhere else
			for each: Node3D in rooms + passages:
				if each.holds(mate.global_position):
					now = each
		if now:
			_places[mate] = now
			now.is_charted = true


## A friend's leaving the game.
func forget(mate: Mate) -> void:
	_company.erase(mate)
	_places.erase(mate)
	fight.forget(mate)


## The room or tunnel somebody's in.
func place_of(who: Node3D) -> Node3D:
	return here if who == player else _places.get(who, rooms[0])


## Everyone who's in a room, or in one of the tunnels that lead to it.
func people_by(room: Room, is_up := false) -> Array[Node3D]:
	var list: Array[Node3D] = []
	for who in everyone():
		var place := place_of(who)
		if (place == room or place is Passage and (place.plan.from == room.plan or place.plan.to == room.plan)) and (not is_up or fight.is_up(who)):
			list.append(who)
	return list


## Where somebody will be in a moment, if they carry on like this.
func heading(who: Node3D, seconds: float) -> Vector3:
	return who.global_position + (who.velocity if who is Player else (who as Mate).velocity()) * Vector3(1, 0, 1) * seconds


## Puts you on the inside of a gate that's shut.
func squeeze_in(room: Room, door: RoomPlan.Door) -> void:
	slipped_in.emit(room, to_global(door.spot - door.out * 2.4 + Vector3.UP * 0.1), rad_to_deg(atan2(door.out.x, door.out.z)))


# --- What rooms use -------------------------------------------------------------------

func say(text: String, color := Hud.PLAIN, seconds := 3.0) -> void:
	hud.say(text, color, seconds)


## A tip at the bottom of the screen.
func explain(text: String, seconds := 8.0) -> void:
	hud.explain(text, seconds)


## Its number in the list, for the mark on the stone.
func which_omen() -> int:
	return omens_in(delve.realm).find(omen)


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


# Everyone who's in here gets the same, whoever opened the chest.

func find_gold(amount: int) -> void:
	if is_catching_up:
		return
	amount = maxi(roundi(amount * omen.gold * powers.greed * left_over), 1)
	haul.gold += amount
	paid.emit(amount)
	say("+%d gold" % amount, Hud.GOLD, 1.6)
	found.emit()


func find_good(good: Good) -> void:
	if is_catching_up:
		return
	haul.goods.append(good)
	say("+1 %s" % good.display_name, Hud.GOOD, 2.2)
	found.emit()


## Something too big for your sack. There's only one of it, so whoever's leading decides that it's there.
func unearth(prize: Prize, where: Transform3D, seconds := 0.0) -> void:
	if is_led_by_you and not is_catching_up:
		prize.is_shared = Party.together
		unearthed.emit(prize, where, seconds)


func find_gear(gear: Gear) -> void:
	haul.gear.append(gear)
	say("%s! %s." % [gear.title, gear.note], Hud.GOLD, 6.0)
	found.emit()


## Something to forge with.
func find_stuff(found_here: Dictionary[Stuff, int]) -> void:
	if is_catching_up or found_here.is_empty():
		return
	for each in found_here:
		haul.stuff[each] = haul.stuff.get(each, 0) + found_here[each]
	say("+%s" % Smithing.describe(found_here), Hud.GOOD, 2.6)
	found.emit()


func find_key() -> void:
	has_key = true
	if not is_catching_up:
		say("A heavy key. There must be a vault somewhere.", Hud.GOLD, 5.0)
	found.emit()


func take_brand(brand: Brand) -> void:
	brands.append(brand)
	powers.add(brand.changes)
	say("%s: %s" % [brand.title, brand.note], brand.color.lightened(0.25), 5.0)
	found.emit()
