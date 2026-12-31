class_name MapShop
extends Shop
## The map seller, who deals in scrolls that lead to buried treasure.

var _world: World

@onready var _pitch: String = %About.text


func open(for_captain: Captain, world: World) -> void:
	captain = for_captain
	_world = world
	%About.text = _pitch
	show()
	refresh()
	%Buy.grab_focus()


func refresh() -> void:
	super()
	%Count.text = "You're carrying %d of %d scrolls" % [captain.scrolls.size(), Captain.MAX_SCROLLS]
	%Buy.text = "Buy a scroll for %d gold" % Captain.SCROLL_PRICE
	%Buy.disabled = not captain.can_buy_scroll()
	_empty(%Scrolls)
	for scroll in captain.scrolls:
		var threat := Threat.of(scroll.level)
		_add_row(%Scrolls, scroll.island, "Threat %d, worth %d to %d" % [threat.level, threat.gold_min, threat.gold_max], [
			_button("Sell back for %d" % Captain.SCROLL_REFUND, true, _sell.bind(scroll)),
		], Threat.color(threat.level))


func _ready() -> void:
	super()
	%Buy.pressed.connect(func() -> void:
		captain.buy_scroll(_world.bury_treasure(captain.scrolls))
		%About.text = Threat.of(captain.scrolls[-1].level).whisper
		_trade_done())


func _sell(scroll: Scroll) -> void:
	captain.sell_scroll(scroll)
	_trade_done()
