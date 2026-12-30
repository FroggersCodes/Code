class_name Captain
extends Resource
## Everything you own. It's saved to a file, so you carry on where you left off.

const SCROLL_PRICE := 15
const SCROLL_REFUND := 5
const MAX_SCROLLS := 3
const TREASURE_MIN := 100
const TREASURE_MAX := 150
const UPGRADE_PRICES: Array[int] = [75, 160, 300] # one for each level
const HOLD_PER_LEVEL := 4

@export var gold := 30
@export var home := "" # the village you last tied up at
@export var met_castaway := false # the first visit gets you a free scroll

@export_group("Ship")
@export var ship: ShipType
@export var owned: Array[ShipType] = []
@export var paint := Color("8c2f2b")
@export var cloth := Color("f1e6cf")
## Levels from 0 to 3. They stay with you when you change ships.
@export var upgrades: Dictionary[String, int] = {"hull": 0, "sails": 0, "guns": 0, "hold": 0}

@export_group("Carrying")
@export var cargo: Dictionary[Good, int] = {}
@export var scrolls: Array[Scroll] = []


## Loads your save, or starts a new game with the given ship.
static func load_or_start(file: String, first_ship: ShipType) -> Captain:
	if ResourceLoader.exists(file):
		var saved := ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE) as Captain
		if saved and saved.ship:
			return saved
	var captain := Captain.new()
	captain.ship = first_ship
	captain.owned = [first_ship]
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


# --- Scrolls --------------------------------------------------------------------------

func can_buy_scroll() -> bool:
	return gold >= SCROLL_PRICE and scrolls.size() < MAX_SCROLLS


func buy_scroll(scroll: Scroll) -> void:
	gold -= SCROLL_PRICE
	scrolls.append(scroll)


func sell_scroll(scroll: Scroll) -> void:
	scrolls.erase(scroll)
	gold += SCROLL_REFUND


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
