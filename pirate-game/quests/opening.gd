class_name Opening
extends Node
## How a new captain learns everything: Mags Tarrow pulled you out of the sea, and now she shows you how to patch a hull,
## fire a cannon and dig for treasure. Once you've earned something she comes with you, and so does somebody else from the
## same village. Then the two of them tell you about the Everburning, and the rest of the story starts.
## What they say is in story/words.txt.

signal gave_log # she's handed you Captain Bell's log

const GUIDE := "mags"
## Everything you learn, in order. Captain.lesson says where you are, and it's empty once you're done.
const LESSONS: Array[String] = ["hello", "patch", "gun", "map", "dig", "join", "find", "aboard"]
const HOLES := 24.0 # how much is wrong with the ship when you get it
const TARGET := 40.0 # metres from your ship to the barrel
const DANGEROUS: Array[String] = ["Mount Cinder", "Crown Reef", "Skull Rock"] # she wouldn't send you there
const BRIG: ShipType = preload("res://ship/brig.tres")
const SETTLE := 1.0 # seconds on deck before they start talking

## Plays a scene with somebody on land, and one with two of your crew. Main does that.
var play := Callable()
var play_on_deck := Callable()
var is_fighting := func() -> bool: return false
var is_reading := func() -> bool: return false # or about to

var _captain: Captain
var _ship: Ship
var _player: Player
var _quests: Quests
var _folk: Folk
var _discoveries: Discoveries
var _hud: Hud
var _sounds: Sounds
var _world: World
var _battle: Battle
var _ocean: Ocean
var _villages: Array[Village] = []
var _barrel: PracticeBarrel
var _explained := "" # the last thing there was a help text for
var _on_deck := 0.0
var _was_shot_at := false # you started it


func set_up(captain: Captain, ship: Ship, player: Player, quests: Quests, folk: Folk, discoveries: Discoveries, hud: Hud, sounds: Sounds, world: World, battle: Battle, ocean: Ocean, villages: Array[Village]) -> void:
	_captain = captain
	_ship = ship
	_player = player
	_quests = quests
	_folk = folk
	_discoveries = discoveries
	_hud = hud
	_sounds = sounds
	_world = world
	_battle = battle
	_ocean = ocean
	_villages = villages
	battle.hit.connect(func(_ship_hit: Ship, _where: Vector3, shooter: Ship) -> void:
		if shooter == _ship:
			_was_shot_at = true)


func is_on() -> bool:
	return _captain.lesson != ""


## Skeletons don't think that somebody on their own is worth a cannonball. They'll change their minds if you shoot first.
func is_harmless() -> bool:
	return is_on() and _captain.crew.is_empty() and not _was_shot_at


## The village where you start, or null if it could be any of them.
func village() -> Village:
	for each in _villages:
		if is_on() and each.island.display_name == _captain.start:
			return each
	return null


## Whoever else lives there and wants to go to sea.
func second() -> Shipmate:
	return Shipmate.living_in(_captain.start)


## You've just turned up, either for the first time or because you lost your ship.
func arrive(at: Village) -> void:
	if not is_on():
		return
	if _captain.start == "":
		_captain.start = at.island.display_name
	_was_shot_at = false
	_explained = ""
	if _captain.crew.is_empty():
		_folk.send_guide_to(village())
	if _captain.lesson in ["hello", "patch"]:
		_ship.hull = _ship.max_hull() - HOLES
		_ship.breached = 0b10010 # two of them


## She starts talking as soon as you can see her.
func greet() -> void:
	if _captain.lesson == "hello":
		_say("hello", func() -> void:
			_go_on("patch")
			gave_log.emit())


## You asked her something.
func ask() -> void:
	match _captain.lesson:
		"hello": greet()
		"map": _say("map", func() -> void:
			_give_map()
			_go_on("dig"))
		"join": _say("join", func() -> void:
			_quests.takes_on.emit(Shipmate.of(GUIDE))
			_go_on("find"))
		"dig":
			if _captain.scrolls.is_empty() and _captain.gold < Captain.SCROLL_PRICE and step() == "buy":
				_say("again", _give_map)
			else:
				_say("dig")
		_: _say(_captain.lesson)


func _say(what: String, then := Callable()) -> void:
	_quests.tell(GUIDE, what, then, names())


## What goes in the curly brackets in words.txt.
func names() -> Dictionary:
	var scroll := _captain.scrolls[0] if _captain.scrolls else null
	if _captain.lesson == "map":
		scroll = _map()
	return {"village": _captain.start, "mate": second().called if second() else "", "island": scroll.island if scroll else "", "price": BRIG.price, "holes": _ship.count_holes()}


var _next_map: Scroll # she's already looked at it, so she can tell you where it goes


func _map() -> Scroll:
	if not _next_map:
		_next_map = Scroll.new()
		_next_map.level = 1
		_world.hide_treasure(_next_map, first_island(_world.islands, village().island.position if village() else _ship.position))
	return _next_map


## Where your first treasure is: the closest island where nothing too bad lives.
static func first_island(islands: Array[Island], from: Vector3) -> Island:
	var near: Array[Island] = islands.filter(func(island: Island) -> bool: return not island.harbor and island.display_name not in DANGEROUS)
	near.sort_custom(func(a: Island, b: Island) -> bool: return World.flat_distance(a.position, from) < World.flat_distance(b.position, from))
	return near[0]


func _give_map() -> void:
	_captain.scrolls.append(_map())
	_next_map = null
	_discoveries.refresh()
	_sounds.play("paper")


func _go_on(lesson: String) -> void:
	_captain.lesson = lesson
	_explained = ""
	_quests.moved_on.emit()


## You've sold some treasure, whoever told you where it was.
func earned() -> void:
	if is_on() and LESSONS.find(_captain.lesson) < LESSONS.find("join"):
		_go_on("join")


## And somebody's joined you.
func took_on(mate: Shipmate) -> void:
	if _captain.lesson == "find" and mate.id != GUIDE:
		_go_on("aboard")


## What you should be doing, by its name in words.txt.
func step() -> String:
	if _captain.lesson != "dig":
		return _captain.lesson
	if _captain.shelves.any(func(prize: Prize) -> bool: return prize.good.is_for_sale()):
		return "sell"
	if _discoveries.porter.belongings().any(func(prize: Prize) -> bool: return prize.good.is_for_sale()):
		return "haul"
	if is_fighting.call():
		return "fight"
	if _captain.scrolls.is_empty():
		return "buy"
	var island := _world.island_named(_captain.scrolls[0].island)
	if not _player.is_aboard() and World.flat_distance(_player.global_position, island.position) < island.radius * 1.5:
		return "dig"
	return "sail"


func update(delta: float) -> void:
	if not is_on():
		return
	match _captain.lesson:
		"patch":
			if _ship.breached == 0:
				_shout("patched")
				_go_on("gun")
		"gun":
			if not _barrel and _ship.moored_at:
				_float_a_barrel()
		"aboard":
			var is_ready := _player.is_aboard() and _player.ship == _ship and _player.mode == Player.Mode.DECK and not _player.frozen and _ship.mates.size() >= 2
			_on_deck = _on_deck + delta if is_ready else 0.0
			if _on_deck > SETTLE:
				_on_deck = 0.0
				play_on_deck.call("crew.legend", names(), func() -> void:
					_go_on("")
					_quests.follow(Quests.Job.EMBER))
	if _barrel and _captain.lesson != "gun":
		_barrel.queue_free()
		_barrel = null
	var now := step()
	if now != _explained and not _player.frozen and not is_reading.call():
		_explained = now
		if Tale.has("lesson.%s" % now):
			_hud.explain(Tale.page("lesson.%s" % now).format(names()), 14.0)


## Out to the side that hasn't got a pier on it.
func _float_a_barrel() -> void:
	var at := _ship.moored_at
	var pier := at.to_global(Vector3(0.0, 0.0, at.to_local(_ship.position).z))
	var out := ((_ship.position - pier) * Vector3(1, 0, 1)).normalized()
	var along := out.cross(Vector3.UP)
	var best := _ship.position + out * TARGET
	for spot: Vector2 in [Vector2(TARGET, 0.0), Vector2(TARGET - 8.0, 5.0), Vector2(TARGET - 8.0, -5.0), Vector2(TARGET + 9.0, 0.0), Vector2(TARGET - 14.0, 0.0), Vector2(TARGET + 9.0, 14.0), Vector2(TARGET + 9.0, -14.0)]:
		var where := _ship.position + out * spot.x + along * spot.y
		if _world.height_at(where) < -2.0 and _world.rocks.all(func(rock: Rock) -> bool: return World.flat_distance(rock.position, where) > rock.radius + 4.0):
			best = where
			break
	_barrel = PracticeBarrel.new()
	_barrel.ocean = _ocean
	_barrel.position = best * Vector3(1, 0, 1)
	_barrel.smashed.connect(func() -> void:
		_barrel = null
		_battle.targets.clear()
		_shout("hit")
		_go_on("map"))
	_world.add_child(_barrel)
	_battle.targets.assign([_barrel])


## Where the barrel is, for your compass.
func target() -> Vector3:
	return _barrel.global_position if _barrel else _ship.position


func _shout(what: String) -> void:
	var guide := _folk.tellers.get(GUIDE) as Storyteller
	if guide:
		guide.say(Tale.line("mags.shout.%s" % what), 5.0)
