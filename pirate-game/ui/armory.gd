class_name Armory
extends Shop
## The smith, who sells weapons.

var _wares: Array[Gear] = []


func open(for_captain: Captain, wares: Array[Gear]) -> void:
	captain = for_captain
	_wares = wares
	show()
	refresh()
	%Leave.grab_focus()


func refresh() -> void:
	super()
	_empty(%Wares)
	for gear in _wares:
		var is_mine := gear in captain.gear
		if gear.price == 0 and not is_mine:
			continue
		_add_row(%Wares, gear.title, gear.note, [
			_button("Yours" if is_mine else "%d gold" % gear.price, not is_mine and captain.gold >= gear.price, _buy.bind(gear)),
		], Color.TRANSPARENT, gear.icon)


func _buy(gear: Gear) -> void:
	captain.buy_gear(gear)
	_trade_done()
