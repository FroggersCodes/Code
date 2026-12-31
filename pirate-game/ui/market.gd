class_name Market
extends Shop
## The trader, who buys whatever is in your hold and sells you supplies.

const MOST_ROWS := 196.0 # how tall the list of goods can get before it scrolls

var _village: Village


func open(for_captain: Captain, village: Village) -> void:
	captain = for_captain
	_village = village
	show()
	refresh()
	%Leave.grab_focus()


func refresh() -> void:
	super()
	var liked := _village.wants.map(func(good: Good) -> String: return good.display_name.to_lower())
	%Hint.text = "%s pays extra for %s." % [_village.island.display_name, " and ".join(liked)]
	_empty(%Goods)
	var total := 0
	for good in captain.cargo:
		var price := _village.price_of(good)
		var count := captain.cargo[good]
		total += price * count
		_add_row(%Goods, good.display_name, "x%d" % count, [
			_button("Sell for %d" % price, true, _sell.bind(good, 1)),
			_button("All", count > 1, _sell.bind(good, count)),
		], good.color)
	%GoodsFrame.visible = not captain.cargo.is_empty()
	%GoodsFrame.custom_minimum_size.y = minf(%Goods.get_combined_minimum_size().y, MOST_ROWS)
	%Nothing.visible = captain.cargo.is_empty()
	%SellAll.disabled = captain.cargo.is_empty()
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
		for good: Good in captain.cargo.keys():
			captain.sell(good, captain.cargo[good], _village.price_of(good))
		_trade_done())


func _buy(supply: Supply, how_many: int) -> void:
	captain.buy_supply(supply, how_many)
	_trade_done()


func _sell(good: Good, count: int) -> void:
	captain.sell(good, count, _village.price_of(good))
	_trade_done()
