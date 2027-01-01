class_name Market
extends Shop
## The trader, who buys your treasure and your cargo and sells you supplies.

signal sold(prize: Prize, price: int) # the price is for all of them

const MOST_ROWS := 226.0 # how tall the list of goods can get before it scrolls

var _village: Village
var _porter: Porter
var _is_ship_here := false


## They only take what's on your ship if it's tied up at their pier.
func open(for_captain: Captain, village: Village, porter: Porter, is_ship_here: bool) -> void:
	captain = for_captain
	_village = village
	_porter = porter
	_is_ship_here = is_ship_here
	show()
	refresh()
	%Leave.grab_focus()


func refresh() -> void:
	super()
	var liked := _village.wants.map(func(good: Good) -> String: return good.display_name.to_lower())
	%Hint.text = "%s pays extra for %s." % [_village.island.display_name, " and ".join(liked)]
	if not _is_ship_here:
		%Hint.text += "\nYour ship isn't tied up here, so you can only sell what you've got on you."
	_empty(%Goods)
	var total := 0
	if _porter.yours and _would_buy(_porter.yours.prize):
		var prize := _porter.yours.prize
		var price := _price(prize)
		total += price
		_add_row(%Goods, _title(prize), "in your arms", [_button("Sell for %d" % price, true, func() -> void:
			_sell_load()
			_trade_done())], Color.TRANSPARENT, prize.good.icon, 42.0)
	for prize in captain.satchel:
		total += _offer(prize, "in your satchel", captain.satchel)
	if _is_ship_here:
		for prize in _alike(captain.shelves):
			total += _offer(prize, "on your shelves", captain.shelves)
		for good in captain.cargo:
			var price := _village.price_of(good)
			var count := captain.cargo[good]
			total += price * count
			_add_row(%Goods, good.display_name, "x%d in your hold" % count, [
				_button("Sell for %d" % price, true, _sell.bind(good, 1)),
				_button("All", count > 1, _sell.bind(good, count)),
			], Color.TRANSPARENT, good.icon, 42.0)
	var is_empty := %Goods.get_child_count() == 0
	%GoodsFrame.visible = not is_empty
	%GoodsFrame.custom_minimum_size.y = minf(%Goods.get_combined_minimum_size().y, MOST_ROWS)
	%Nothing.visible = is_empty
	%Nothing.text = "You've got nothing to sell. Fish crates out of the sea, or search the islands for treasure." if _is_ship_here else "You've got nothing on you. Bring your ship to the pier to sell what's on board."
	%SellAll.disabled = is_empty
	%SellAll.text = "Sell everything for %d gold" % total if total > 0 else "Nothing to sell"

	_empty(%Supplies)
	for supply in Captain.SUPPLIES:
		var room := captain.room_for(supply)
		var few := mini(supply.pack, room)
		@warning_ignore("integer_division")
		var lots := mini(room, captain.gold / supply.price)
		var buttons: Array[Button] = []
		if room > 0:
			buttons.append(_button("%d for %d" % [few, few * supply.price], captain.gold >= few * supply.price, _buy.bind(supply, few)))
			buttons.append(_button("Fill up" if lots == room or lots == 0 else "Buy %d" % lots, lots > few, _buy.bind(supply, lots)))
			buttons[1].tooltip_text = "%d gold" % (lots * supply.price)
		else:
			buttons.append(_button("Full", false, _buy.bind(supply, 0)))
		_add_row(%Supplies, supply.title, "%d / %d" % [captain.supplies[supply], captain.most(supply)], buttons, Color.TRANSPARENT, supply.icon, 42.0)


func _ready() -> void:
	super()
	%SellAll.pressed.connect(func() -> void:
		if _porter.yours and _would_buy(_porter.yours.prize):
			_sell_load()
		_sell_prizes(captain.satchel.duplicate(), captain.satchel)
		if _is_ship_here:
			_sell_prizes(captain.shelves.duplicate(), captain.shelves)
			for good: Good in captain.cargo.keys():
				captain.sell(good, captain.cargo[good], _village.price_of(good))
		_trade_done())


## Nobody wants Captain Bell to find out that they've bought her strongbox. And nobody wants a totem looking at them.
func _would_buy(prize: Prize) -> bool:
	return prize.good.is_for_sale()


func _price(prize: Prize) -> int:
	return _village.price_of(prize.good, prize.worth)


func _title(prize: Prize) -> String:
	return "Crate of %s" % prize.good.display_name.to_lower() if prize.good.kind == Good.Kind.CARGO else prize.good.display_name


## Things that are exactly the same, added together so that they only take up one line. Returns copies.
func _alike(prizes: Array[Prize]) -> Array[Prize]:
	var list: Array[Prize] = []
	for prize in prizes.filter(_would_buy):
		var found := false
		for other in list:
			if other.good == prize.good and other.worth == prize.worth and other.is_shared == prize.is_shared:
				other.count += prize.count
				found = true
				break
		if not found:
			list.append(prize.duplicate())
	return list


## A line for something you could sell. Returns what you'd get for all of them.
func _offer(prize: Prize, where: String, from: Array[Prize]) -> int:
	var price := _price(prize)
	var buttons: Array[Button] = [_button("Sell for %d" % price, true, _sell_some.bind(prize, 1, from))]
	if prize.count > 1:
		buttons.append(_button("All", true, _sell_some.bind(prize, prize.count, from)))
	_add_row(%Goods, _title(prize), ("x%d " % prize.count if prize.count > 1 else "") + where, buttons, Color.TRANSPARENT, prize.good.icon, 42.0)
	return price * prize.count


func _sell_load() -> void:
	var prize := _porter.yours.prize
	captain.gold += _price(prize)
	_porter.let_go()
	sold.emit(prize, _price(prize))


## Sells that many things like `what` out of a list.
func _sell_some(what: Prize, how_many: int, from: Array[Prize]) -> void:
	var left := how_many
	for i in range(from.size() - 1, -1, -1): # the last ones first, so the others stay where they are
		var prize := from[i]
		if left > 0 and prize.good == what.good and prize.worth == what.worth and prize.is_shared == what.is_shared:
			var count := mini(left, prize.count)
			left -= count
			var some := prize.take(count)
			captain.gold += count * _price(prize)
			if prize.count <= 0:
				from.remove_at(i)
			sold.emit(some, count * _price(prize))
	_trade_done()


func _sell_prizes(prizes: Array[Prize], from: Array[Prize]) -> void:
	for prize: Prize in prizes.filter(_would_buy):
		captain.gold += prize.count * _price(prize)
		from.erase(prize)
		sold.emit(prize, prize.count * _price(prize))


func _buy(supply: Supply, how_many: int) -> void:
	captain.buy_supply(supply, how_many)
	_trade_done()


func _sell(good: Good, count: int) -> void:
	captain.sell(good, count, _village.price_of(good))
	_trade_done()
