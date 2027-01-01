class_name Shipyard
extends Shop
## The shipwright, who sells ships and upgrades and paints yours for free.

signal ship_changed

const UPGRADES: Dictionary[String, String] = {
	"hull": "Stronger hull",
	"sails": "Faster sails",
	"guns": "More cannons",
	"hold": "Bigger hold",
}

## Add another ShipType here and it gets its own button.
@export var ships: Array[ShipType] = []
@export var paints: Dictionary[String, Color] = {
	"Crimson": Color("8c2f2b"),
	"Navy": Color("23476b"),
	"Forest": Color("2f5d43"),
	"Mustard": Color("b8862f"),
	"Plum": Color("5b3560"),
	"Black": Color("26282c"),
}
@export var cloths: Dictionary[String, Color] = {
	"Canvas": Color("f1e6cf"),
	"Black": Color("2b2d33"),
	"Scarlet": Color("c0392f"),
	"Sea green": Color("4fa08b"),
	"Gold": Color("e0ab45"),
	"Sky": Color("8fbfd9"),
}


func open(for_captain: Captain) -> void:
	captain = for_captain
	show()
	refresh()
	%Leave.grab_focus()


func refresh() -> void:
	super()
	_empty(%Ships)
	for type in ships:
		var mine := type in captain.owned
		var button := _button(type.display_name if mine else "%s\n%d gold" % [type.display_name, type.price],
				mine or captain.gold >= type.price, _take_ship.bind(type))
		button.toggle_mode = true
		button.button_pressed = type == captain.ship
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		%Ships.add_child(button)
	%Description.text = "%s\n%s" % [captain.ship.description, _who_fits()]
	%Speed.value = captain.ship.top_speed * (1.0 + 0.08 * captain.upgrades.sails) / 16.0
	%Turning.value = captain.ship.turn_rate / 48.0
	%Strength.value = captain.ship.max_hull * (1.0 + 0.25 * captain.upgrades.hull) / 245.0
	%Guns.value = (captain.ship.guns + captain.upgrades.guns) / 7.0
	%Crew.value = captain.ship.berths / 5.0
	%Hold.value = captain.hold_size() / 36.0

	_empty(%Upgrades)
	for kind in UPGRADES:
		var level := captain.upgrades[kind]
		var price := captain.upgrade_price(kind)
		var pips := "●".repeat(level) + "○".repeat(Captain.UPGRADE_PRICES.size() - level)
		_add_row(%Upgrades, UPGRADES[kind], pips, [
			_button("%d gold" % price if price > 0 else "Maxed", price > 0 and captain.gold >= price, _upgrade.bind(kind)),
		])
	_empty(%Paints)
	_add_swatches(%Paints, paints, captain.paint, func(color: Color) -> void: captain.paint = color)
	_empty(%Cloths)
	_add_swatches(%Cloths, cloths, captain.cloth, func(color: Color) -> void: captain.cloth = color)


## Who'd sail on the ship you've picked, and who'd have to stay ashore.
func _who_fits() -> String:
	var aboard := captain.aboard()
	var waiting := Shipmate.all_of(captain.crew).filter(func(mate: Shipmate) -> bool: return mate not in aboard)
	var names := func(list: Array) -> String: return ", ".join(list.map(func(mate: Shipmate) -> String: return mate.first_name()))
	var text := "Bunks for %d crew" % captain.ship.berths
	if aboard:
		text += ". Aboard: %s" % names.call(aboard)
	if waiting:
		text += ". Waiting for a bigger ship: %s" % names.call(waiting)
	return text + "."


func _take_ship(type: ShipType) -> void:
	captain.take_ship(type)
	_ship_done()


func _upgrade(kind: String) -> void:
	captain.buy_upgrade(kind)
	_ship_done()


func _ship_done() -> void:
	ship_changed.emit()
	_trade_done()


func _add_swatches(row: Container, colors: Dictionary[String, Color], current: Color, choose: Callable) -> void:
	for color_name in colors:
		var color := colors[color_name]
		var button := Button.new()
		button.tooltip_text = color_name
		button.toggle_mode = true
		button.button_pressed = color.is_equal_approx(current)
		button.custom_minimum_size = Vector2(48, 34)
		button.add_theme_stylebox_override("normal", _swatch(color, 0))
		button.add_theme_stylebox_override("hover", _swatch(color.lightened(0.12), 0))
		button.add_theme_stylebox_override("pressed", _swatch(color, 4))
		button.add_theme_stylebox_override("hover_pressed", _swatch(color, 4))
		button.pressed.connect(func() -> void:
			choose.call(color)
			_ship_done())
		row.add_child(button)


func _swatch(color: Color, border: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(7)
	box.set_border_width_all(border)
	box.border_color = Color("fbeecb")
	return box
