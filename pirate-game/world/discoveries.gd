class_name Discoveries
extends Node3D
## Everything you can find on the islands: buried treasure, chests and pearls, the castaway,
## the stone circle and the volcano.

signal disturbed(treasure: Treasure) # you've woken what's guarding it
signal dug(treasure: Treasure, progress: float) # you're digging it up
signal opened(treasure: Treasure) # you've dug it up
signal forgotten(treasure: Treasure) # there's nothing to dig up there any more
signal marked # you're carrying different scrolls now
signal hit_chest(where: Vector3)
signal found_treasure
signal picked_up(find: Find)
signal burnt # you touched the lava
signal changed # your gold, cargo or scrolls are different now
signal heard(delve: Delve) # somebody told you about a dungeon

const GIFT_SECONDS := 240.0
const CHOPS := 3 # swings of an axe for each piece of wood
const WOOD_IN_A_TREE := 2
const SPOT_SUPPLIES_FROM := 70.0 # metres
const SHARES := 60.0 # you get some of what a friend digs up if you're this close to it
const ASIDE := 1.5 # metres between the chest and what was next to it
const CASTAWAY_LINES: Array[String] = [
	"\"Skeletons sail these waters. Port Ember keeps watch for a reason.\"",
	"\"Clams in Pearl Lagoon. Big as your head. Mind your fingers.\"",
	"\"There's a gold idol on top of the old temple. I'd get it, but the stairs...\"",
	"\"I don't sleep much. Middle of every night, there's a ship on fire off Mount Cinder. Every night!\"",
	"\"Mount Cinder has rubies in its crater. And lava. Mostly lava.\"",
	"\"The Whispering Stones like to be listened to. Good for the wind, they say.\"",
	"\"A trader pays best for what his village can't get. Ask around.\"",
]

## Seconds of good wind left from the stone circle.
var gift_of_wind := 0.0
## Carries what you find.
var porter: Porter

var _world: World
var _player: Player
var _hud: Hud
var _captain: Captain
var _treasures: Array[Treasure] = []
var _chopped: Dictionary[Vector2i, int] = {} # how many swings each tree has had
var _next_line := 0


func set_up(world: World, player: Player, hud: Hud, captain: Captain) -> void:
	_world = world
	_player = player
	_hud = hud
	_captain = captain
	# Forget scrolls for islands that have been renamed or removed.
	captain.scrolls.assign(captain.scrolls.filter(func(scroll: Scroll) -> bool: return world.island_named(scroll.island) != null))
	for find: Find in get_tree().get_nodes_in_group("finds"):
		find.wanted.connect(_on_find_wanted)
	for stones: Stones in get_tree().get_nodes_in_group("stones"):
		stones.listened.connect(_on_stones_listened)
	for camp: Camp in get_tree().get_nodes_in_group("camps"):
		camp.visited.connect(_on_camp_visited)
	refresh()


func update(delta: float) -> void:
	gift_of_wind = maxf(gift_of_wind - delta, 0.0)
	if _player.is_aboard():
		return
	for volcano: Volcano in get_tree().get_nodes_in_group("volcanoes"):
		var from := volcano.burnt_by(_player.position)
		if from != Vector3.INF:
			_player.fling_from(from)
			_hud.flash()
			burnt.emit()
			_hud.say("That's lava!", Hud.BAD)


## Marks the ground with an X for every scroll you're carrying.
func refresh() -> void:
	mark(Skirmish.YOU, _captain.scrolls)
	marked.emit()


## Marks the ground for every scroll a friend's carrying. `whose` is their seat, or Skirmish.YOU.
func mark(whose: int, scrolls: Array[Scroll]) -> void:
	for treasure: Treasure in _treasures.duplicate():
		if treasure.whose == whose and treasure.scroll not in scrolls:
			_treasures.erase(treasure)
			forgotten.emit(treasure)
			treasure.queue_free()
	for scroll in scrolls:
		if _treasures.any(func(other: Treasure) -> bool: return other.scroll == scroll):
			continue
		var island := _world.island_named(scroll.island)
		var treasure := Treasure.new()
		treasure.scroll = scroll
		treasure.whose = whose
		treasure.island = island
		treasure.transform = island.global_transform * island.lying_at(scroll.spot.x, scroll.spot.z)
		treasure.disturbed.connect(disturbed.emit)
		treasure.dug.connect(dug.emit)
		treasure.opened.connect(_on_opened)
		treasure.hit_chest.connect(hit_chest.emit)
		treasure.dug_up.connect(_on_dug_up)
		_treasures.append(treasure)
		add_child(treasure)


## The X somebody has on an island, or null.
func treasure_on(island: Island, whose: int) -> Treasure:
	for treasure in _treasures:
		if treasure.island == island and treasure.whose == whose:
			return treasure
	return null


## Shows the way to every treasure you have a scroll for.
func compass_marks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		if _captain.scroll_to(gate.delve) and World.flat_distance(_player.global_position, gate.global_position) > 14.0:
			marks.append({"at": gate.global_position, "kind": Compass.Kind.TREASURE, "label": gate.delve.door_title})
	for treasure in _treasures:
		var island := _world.island_named(treasure.scroll.island)
		if World.flat_distance(_player.global_position, treasure.position) < 32.0:
			marks.append({"at": treasure.position, "kind": Compass.Kind.TREASURE, "label": "X marks the spot"})
		elif treasure.whose == Skirmish.YOU and World.flat_distance(_player.global_position, island.position) > island.radius * 1.4:
			marks.append({"at": island.position, "kind": Compass.Kind.TREASURE, "label": island.display_name})
		# In between, you're on the island and need to read the scroll.
	if not _player.is_aboard():
		for find: Find in get_tree().get_nodes_in_group("finds"):
			if find.supply and not find.is_taken and World.flat_distance(_player.global_position, find.global_position) < SPOT_SUPPLIES_FROM:
				marks.append({"at": find.global_position, "kind": Compass.Kind.SUPPLY, "label": find.supply.title})
	return marks


## You've dug it up, so you're the one who puts the chest there for everybody.
func _on_opened(treasure: Treasure) -> void:
	opened.emit(treasure)
	var threat := Threat.of(treasure.scroll.level)
	var chest := Prize.chest(randi_range(threat.gold_min, threat.gold_max), threat.level)
	chest.is_shared = Party.together
	porter.leave(chest, treasure.resting_place(), false, false, Treasure.PACKED)
	var side := ASIDE
	for good in threat.goods:
		if good.kind == Good.Kind.TREASURE:
			var prize := Prize.make(good)
			prize.is_shared = Party.together
			porter.leave(prize, treasure.resting_place(side), false, false, Treasure.PACKED * 0.5)
			side *= -1.0
	_hud.say("Buried treasure! %s %s, worth %d gold" % ["An" if chest.good.rank == 4 else "A", chest.describe(), chest.worth], Hud.GOLD, 5.0)


## Everyone who's there gets the small things and whatever's for fighting with, and so does whoever had the scroll.
func _on_dug_up(treasure: Treasure) -> void:
	_treasures.erase(treasure)
	if treasure.whose == Skirmish.YOU:
		_captain.scrolls.erase(treasure.scroll)
	elif _player.is_aboard() or World.flat_distance(_player.global_position, treasure.position) > SHARES:
		return
	var prize := Threat.of(treasure.scroll.level)
	var small: Dictionary[Good, int] = {}
	for good in prize.goods:
		if good.kind == Good.Kind.TRINKET:
			small[good] = small.get(good, 0) + 1
	var extras: Array[String] = []
	for good in small:
		var few := Prize.make(good, -1, small[good])
		_captain.pocket(few)
		extras.append("+%s in your satchel" % few.describe())
	extras.append(empty_out(roundi((prize.gold_min + prize.gold_max) * 0.5)))
	if prize.gear and prize.gear not in _captain.gear:
		_captain.gear.append(prize.gear)
		extras.append("%s! It's on your wheel." % prize.gear.title)
	_captain.chests += 1
	if extras:
		_hud.explain("At the bottom of the chest:\n%s" % "\n".join(extras), 5.0 + 1.5 * treasure.scroll.level)
	found_treasure.emit()
	changed.emit()


func _on_find_wanted(find: Find) -> void:
	if find.has_scroll:
		if not _give_scroll("A treasure map! Press M to read it."):
			return
	if find.good:
		if not porter.hand_you(Prize.make(find.good)):
			return
	if find.supply:
		var taken := _captain.stock(find.supply, find.supply_count)
		if taken == 0:
			_hud.say("There's no room on your ship for more %s." % find.supply.many, Hud.BAD)
			return
		_hud.say("+%s" % find.supply.count(taken), Hud.GOOD)
	if find.gold_max > 0:
		var chest := Prize.chest(randi_range(find.gold_min, find.gold_max))
		if not porter.hand_you(chest):
			return
		_hud.say("A %s, worth %d gold\n%s" % [chest.describe(), chest.worth, empty_out(chest.worth)], Hud.GOLD, 4.0)
	find.vanish()
	picked_up.emit(find)
	changed.emit()


## Takes what you can forge things with out of a chest that's worth this much. Returns what it was: "+2 iron, 1 brass"
func empty_out(worth: int) -> String:
	if _captain.stuff.is_empty():
		_hud.explain("Iron, brass and hardwood are for forging. Ask a smith what you could make out of them.", 10.0)
	var found := Smithing.from_chest(worth)
	_captain.gather(found)
	return "+%s" % Smithing.describe(found)


## You hit something with an axe. If it was a tree, some of it is yours.
func chop(where: Vector3) -> void:
	var island := _world.nearest_island(where)
	var tree := island.tree_at(where)
	if tree < 0:
		return
	var key := Vector2i(_world.islands.find(island), tree)
	if _captain.room_for(Captain.WOOD) == 0:
		_hud.say("There's no room on your ship for more wood.", Hud.BAD)
		return
	var swings: int = _chopped.get(key, 0) + 1
	if swings > CHOPS * WOOD_IN_A_TREE:
		_hud.say("That's all the wood you'll get from this one.", Hud.PLAIN)
		return
	_chopped[key] = swings
	if swings % CHOPS == 0:
		_captain.stock(Captain.WOOD, 1)
		_hud.say("+1 wood", Hud.GOOD)
		changed.emit()


## Gives you a free scroll. Returns false if you're already carrying as many as you can.
func _give_scroll(news: String) -> bool:
	if _captain.scrolls.size() >= Captain.MAX_SCROLLS:
		_hud.say("You can only carry %d scrolls." % Captain.MAX_SCROLLS, Hud.BAD)
		return false
	_captain.scrolls.append(_world.bury_treasure(_captain.scrolls))
	refresh()
	_hud.say(news, Hud.GOLD, 4.0)
	return true


## A bottle you fished out of the sea.
func open_bottle() -> void:
	if _captain.scrolls.size() < Captain.MAX_SCROLLS:
		_give_scroll("A message in a bottle: it's a treasure map!")
		return
	_captain.gold += Captain.SCROLL_REFUND # no room for the map, but there's a coin or two inside
	_hud.say("A bottle with %d gold in it" % Captain.SCROLL_REFUND, Hud.GOLD)


func _on_stones_listened() -> void:
	gift_of_wind = GIFT_SECONDS
	_hud.say("The stones hum. The wind will favour your sails for a while.", Hud.GOOD, 4.0)


func _on_camp_visited() -> void:
	if not _captain.met_castaway and _captain.scrolls.size() < Captain.MAX_SCROLLS:
		_captain.met_castaway = true
		_give_scroll("\"A visitor! Take this map, I've no ship to use it.\"")
		changed.emit()
		return
	var line := CASTAWAY_LINES[_next_line]
	_hud.say(line, Hud.PLAIN, 5.0)
	_next_line = (_next_line + 1) % CASTAWAY_LINES.size()
	if "on fire" in line:
		for gate: WayIn in get_tree().get_nodes_in_group("gates"):
			if gate is ForgeGate:
				heard.emit(gate.delve)
