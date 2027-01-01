class_name Captain
extends Resource
## Everything you own. It's saved to a file, so you carry on where you left off.

const EDITION := 1
const FIRST_BERTHS := 2 # on the ship you start with
const SCROLL_PRICE := 15
const SCROLL_REFUND := 5
const MAX_SCROLLS := 3
const EASY := 2 # threat levels up to this are easy
const UPGRADE_PRICES: Array[int] = [75, 160, 300] # one for each level
const HOLD_PER_LEVEL := 4
const CANNONBALLS: Supply = preload("res://loot/supplies/cannonballs.tres")
const WOOD: Supply = preload("res://loot/supplies/wood.tres")
const SAILCLOTH: Supply = preload("res://loot/supplies/sailcloth.tres")
const SUPPLIES: Array[Supply] = [CANNONBALLS, WOOD, SAILCLOTH]
const FIRST_NAMES: Array[String] = ["Salty", "Stormy", "Rusty", "Lucky", "One-Eyed", "Mad", "Barnacle", "Grim", "Peg-Leg", "Old", "Quick", "Silver"]
const LAST_NAMES: Array[String] = ["Finch", "Reed", "Drake", "Marlow", "Quill", "Hook", "Wren", "Flint", "Teach", "Pike", "Gale", "Crow"]

## Which version of the game this was saved by.
@export var edition := 0
@export var nickname := "" # what your friends call you
@export var look := 0 # which face and clothes they see you with
@export var gold := 30
@export var home := "" # the village you last tied up at
@export var met_castaway := false # the first visit gets you a free scroll
@export var chests := 0 # how many treasures you've dug up
@export var trips := 0 # how many times you've brought something back from a dungeon
@export var heard_of: Array[Delve] = [] # dungeons somebody has told you about
@export var riddles := 0 # how much Granny Brine has told you
@export var knows_the_king := false # and whether she's told you about the other one
@export var has_forged := false

@export_group("Story")
@export var lesson := "" # what you're learning, from Opening.LESSONS. Empty once the rest of the story has started.
@export var start := "" # the village where you were pulled out of the sea
@export var has_journal := false # you've read the first page of it
## The pages of Captain Bell's journal that you've found, apart from the two that were never torn out.
@export var pages: Array[int] = []
## The jobs you've been given, from Quests.Job.
@export var asked: Array[int] = []
@export var heard: Array[String] = [] # scenes that only happen once
@export var tracking := -1 # the one you've picked in the journal
## Who you've beaten at the bottom of each dungeon: 1 for the first one in RoomShapes.Boss, 2 for the next and 4 for the
## last, added together.
@export var beaten: Dictionary[Delve, int] = {}
## The totems on your ship. They don't go down with her.
@export var totems: Array[Good] = []

@export_group("Ship")
@export var ship: ShipType
@export var owned: Array[ShipType] = []
@export var paint := Color("8c2f2b")
@export var cloth := Color("f1e6cf")
## Levels from 0 to 3. They stay with you when you change ships.
@export var upgrades: Dictionary[String, int] = {"hull": 0, "sails": 0, "guns": 0, "hold": 0}

## Everyone who's joined your crew, in the order they came. They're in Shipmate.EVERYONE.
@export var crew: Array[String] = []

@export_group("Gear")
@export var gear: Array[Gear] = []
## What you're holding. Null when your hands are empty.
@export var in_hand: Gear

@export_group("Carrying")
@export var cargo: Dictionary[Good, int] = {}
## What's on your shelves, one for each place.
@export var shelves: Array[Prize] = []
## Small things that you haven't put on a shelf yet.
@export var satchel: Array[Prize] = []
## What you were carrying, or had left lying about, when you last stopped playing. Your crew goes back for it.
@export var left_behind: Array[Prize] = []
@export var supplies: Dictionary[Supply, int] = {}
@export var stuff: Dictionary[Stuff, int] = {} # for forging
@export var scrolls: Array[Scroll] = []
## These open dungeons. Nobody sells them.
@export var dungeon_scrolls: Array[DungeonScroll] = []
## The dungeons you've brought something back from.
@export var been_to: Array[Delve] = []
## The threat levels of easy scrolls you've sold back.
@export var owed: Array[int] = []


## Loads your save, or starts a new game with the given ship and gear.
static func load_or_start(file: String, first_ship: ShipType, first_gear: Array[Gear]) -> Captain:
	var captain: Captain
	if ResourceLoader.exists(file):
		captain = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE) as Captain
	if not captain or not captain.ship:
		captain = Captain.new()
		captain.edition = EDITION
		captain.lesson = Opening.LESSONS[0]
		captain.ship = first_ship
		captain.owned = [first_ship]
	if captain.edition < 1: # everybody used to start with a crew
		captain.crew.assign(["mags", "cobb", "tobias", "sal", "edda"].slice(0, captain.ship.berths))
	captain.edition = EDITION
	for item in first_gear: # older saves don't have any
		if item not in captain.gear:
			captain.gear.append(item)
	for supply in SUPPLIES: # or any of these
		if supply not in captain.supplies:
			captain.supplies[supply] = supply.to_start
	for good: Good in captain.cargo.keys(): # they kept their treasure in the hold
		if good.kind != Good.Kind.CARGO:
			captain.shelve(Prize.make(good, -1, captain.cargo[good]), true)
			captain.cargo.erase(good)
	for delve: Delve in [Quests.CINDER, Quests.DROWNED]: # or any idea who they'd beaten
		if delve.first_prize in captain.gear:
			captain.beat(delve, delve.first_boss)
	for scroll in captain.dungeon_scrolls: # or a boss they could count on
		var left := captain.still_to_beat(scroll.delve)
		if left and DungeonPlan.boss_of(scroll.number, scroll.delve.realm) not in left:
			scroll.move_the_tunnels(left.pick_random())
	captain.find_room()
	if captain.nickname == "": # or a name
		captain.nickname = "%s %s" % [FIRST_NAMES.pick_random(), LAST_NAMES.pick_random()]
		captain.look = randi() % Person.LOOKS[Person.Kind.CAPTAIN]
	return captain


func save(file: String) -> void:
	var problem := ResourceSaver.save(self, file)
	if problem != OK:
		push_warning("Couldn't save the game: %s" % error_string(problem))


# --- The hold -------------------------------------------------------------------------

func hold_size() -> int:
	return ship.hold + upgrades.hold * HOLD_PER_LEVEL


func hold_used() -> int:
	var total := 0
	for good in cargo:
		total += cargo[good]
	return total


func hold_is_full() -> bool:
	return hold_used() >= hold_size()


## Returns false if there's no room.
func stow(good: Good) -> bool:
	if hold_is_full():
		return false
	cargo[good] = cargo.get(good, 0) + 1
	return true


func sell(good: Good, count: int, price: int) -> void:
	count = mini(count, cargo.get(good, 0))
	gold += count * price
	cargo[good] -= count
	if cargo[good] <= 0:
		cargo.erase(good)


# --- Treasure -------------------------------------------------------------------------

## How many more things fit on your shelves.
func shelf_room() -> int:
	return ship.shelves() - shelves.size()


## Puts something on your shelves. Small things share a dish. Returns false if it doesn't all fit, unless you `squeeze`
## it in anyway.
func shelve(prize: Prize, squeeze := false) -> bool:
	if prize.is_small():
		for dish in shelves:
			if dish.is_like(prize):
				dish.count += prize.take(Prize.IN_A_DISH - dish.count).count
	while prize.count > 0:
		if shelf_room() <= 0 and not squeeze:
			return false
		shelves.append(prize.take(Prize.IN_A_DISH if prize.is_small() else 1))
	return true


func pocket(prize: Prize) -> void:
	for other in satchel:
		if other.is_like(prize):
			other.count += prize.count
			return
	satchel.append(prize.duplicate())


## Moves what's in your satchel to your shelves. Returns how many things that was.
func unpack() -> int:
	var before := in_satchel()
	for prize: Prize in satchel.duplicate():
		if shelve(prize):
			satchel.erase(prize)
	return before - in_satchel()


func in_satchel() -> int:
	var total := 0
	for prize in satchel:
		total += prize.count
	return total


## Puts everything you've left behind on your shelves and in your hold, even if it's a squeeze.
func find_room() -> void:
	for prize in left_behind:
		if prize.good.kind == Good.Kind.CARGO:
			cargo[prize.good] = cargo.get(prize.good, 0) + 1
		elif not set_totem(prize.good):
			shelve(prize.duplicate() as Prize, true)
	left_behind.clear()


## Puts a totem in its place on your ship. Returns false if it's something else, or if you've got that one already.
func set_totem(good: Good) -> bool:
	if not Totems.is_one(good) or good in totems:
		return false
	totems.append(good)
	return true


## Whether there's room for one more.
func can_take(good: Good) -> bool:
	if Totems.is_one(good):
		return good not in totems
	match good.kind:
		Good.Kind.CARGO: return not hold_is_full()
		Good.Kind.TREASURE: return shelf_room() > 0
	return true # into your satchel


# --- Supplies -------------------------------------------------------------------------

## How many your ship can carry. A bigger hold has more room for these too.
func most(supply: Supply) -> int:
	return roundi(hold_size() * supply.room)


func room_for(supply: Supply) -> int:
	return maxi(most(supply) - supplies[supply], 0)


## Takes as many as fit, and returns how many that was.
func stock(supply: Supply, how_many: int) -> int:
	how_many = mini(how_many, room_for(supply))
	supplies[supply] += how_many
	return how_many


## Uses some up. Returns how many you really had.
func use(supply: Supply, how_many := 1) -> int:
	how_many = mini(how_many, supplies[supply])
	supplies[supply] -= how_many
	return how_many


func buy_supply(supply: Supply, how_many: int) -> void:
	gold -= stock(supply, how_many) * supply.price


## A few of whatever you're nearly out of, so you're never stuck. Returns true if you got any.
func top_up() -> bool:
	var got := 0
	for supply in SUPPLIES:
		got += stock(supply, maxi(supply.least - supplies[supply], 0))
	return got > 0


# --- Scrolls --------------------------------------------------------------------------

func has_room_for_scrolls() -> bool:
	return bought_scrolls().size() < MAX_SCROLLS


## Captain Bell's map doesn't count, and nobody would buy it.
func bought_scrolls() -> Array[Scroll]:
	return scrolls.filter(func(scroll: Scroll) -> bool: return not scroll.is_bells)


## Captain Bell's map, or null.
func bells_map() -> Scroll:
	for scroll in scrolls:
		if scroll.is_bells:
			return scroll
	return null


func can_buy_scroll() -> bool:
	return gold >= SCROLL_PRICE and has_room_for_scrolls()


## Your very first one is easy. If you sold back an easy one, the next is just as easy, so you
## can't keep swapping them until you get a rare one.
func buy_scroll(scroll: Scroll) -> void:
	gold -= SCROLL_PRICE
	if chests == 0 and scrolls.is_empty():
		scroll.level = 1
	elif not owed.is_empty():
		scroll.level = owed.pop_back()
	scrolls.append(scroll)


func sell_scroll(scroll: Scroll) -> void:
	scrolls.erase(scroll)
	gold += SCROLL_REFUND
	if scroll.level <= EASY:
		owed.append(scroll.level)


## The scroll that opens a dungeon, or null if you don't have it.
func scroll_to(delve: Delve) -> DungeonScroll:
	for scroll in dungeon_scrolls:
		if scroll.delve == delve:
			return scroll
	return null


func take_scroll_to(delve: Delve) -> void:
	if not scroll_to(delve):
		dungeon_scrolls.append(DungeonScroll.make(delve, boss_for(delve)))
	hear_of(delve)


## Who has to be at the bottom of a dungeon next: somebody you haven't beaten yet. -1 means it could be anybody.
func boss_for(delve: Delve) -> int:
	var left := still_to_beat(delve)
	return left.pick_random() if left else -1


## The first one's always the same, until you've got what they carry.
func still_to_beat(delve: Delve) -> Array[int]:
	if delve.first_prize and delve.first_prize not in gear:
		return [delve.first_boss]
	var left: Array[int] = []
	for boss in Totems.FACES:
		if not has_beaten(delve, boss):
			left.append(boss)
	return left


func has_beaten(delve: Delve, boss: int) -> bool:
	return beaten.get(delve, 0) & 1 << boss != 0


func count_beaten(delve: Delve) -> int:
	return range(Totems.FACES).filter(func(boss: int) -> bool: return has_beaten(delve, boss)).size()


## Returns false if you'd beaten them before.
func beat(delve: Delve, boss: int) -> bool:
	if boss < 0 or has_beaten(delve, boss):
		return false
	beaten[delve] = beaten.get(delve, 0) | 1 << boss
	return true


func hear_of(delve: Delve) -> void:
	if delve not in heard_of:
		heard_of.append(delve)


# --- Gear -----------------------------------------------------------------------------

func buy_gear(item: Gear) -> void:
	gold -= item.price
	gear.append(item)


## Puts away what you've found to forge things with.
func gather(found: Dictionary[Stuff, int]) -> void:
	for each in found:
		stuff[each] = stuff.get(each, 0) + found[each]


## Uses it up again, and gives you what you've made.
func make(recipe: Recipe) -> void:
	for each in recipe.needs:
		stuff[each] -= recipe.needs[each]
		if stuff[each] <= 0:
			stuff.erase(each)
	has_forged = true
	if recipe.gear:
		gear.append(recipe.gear)
	if recipe.opens:
		take_scroll_to(recipe.opens)


## You've got one already, so there's no point in making another.
func has_made(recipe: Recipe) -> bool:
	return recipe.gear in gear if recipe.gear else scroll_to(recipe.opens) != null


# --- The crew -------------------------------------------------------------------------

## Who's sailing with you. A smaller ship doesn't have room for everyone, and the rest wait for a bigger one.
func aboard() -> Array[Shipmate]:
	var room := ship.berths
	var list: Array[Shipmate] = []
	for mate in Shipmate.all_of(crew):
		if mate.id != Shipmate.DOORMAN:
			room -= 1
		if room >= 0 or mate.id == Shipmate.DOORMAN:
			list.append(mate)
	return list


func has_free_berth() -> bool:
	return crew.filter(func(id: String) -> bool: return id != Shipmate.DOORMAN).size() < ship.berths


func take_on(mate: Shipmate) -> void:
	if mate.id not in crew:
		crew.append(mate.id)


# --- Ships and upgrades ---------------------------------------------------------------

## The price of the next level, or 0 if it can't go any higher.
func upgrade_price(kind: String) -> int:
	return UPGRADE_PRICES[upgrades[kind]] if upgrades[kind] < UPGRADE_PRICES.size() else 0


func buy_upgrade(kind: String) -> void:
	gold -= upgrade_price(kind)
	upgrades[kind] += 1


## Switches to a ship, paying for it if it isn't yours yet.
func take_ship(type: ShipType) -> void:
	if type not in owned:
		gold -= type.price
		owned.append(type)
	ship = type
