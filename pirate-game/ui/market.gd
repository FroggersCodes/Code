class_name Market
extends Shop
## The trader, who buys whatever is in your hold.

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
	%Nothing.visible = captain.cargo.is_empty()
	%SellAll.disabled = captain.cargo.is_empty()
	%SellAll.text = "Sell everything for %d gold" % total if total > 0 else "Nothing to sell"


func _ready() -> void:
	super()
	%SellAll.pressed.connect(func() -> void:
		for good: Good in captain.cargo.keys():
			captain.sell(good, captain.cargo[good], _village.price_of(good))
		_trade_done())


func _sell(good: Good, count: int) -> void:
	captain.sell(good, count, _village.price_of(good))
	_trade_done()
