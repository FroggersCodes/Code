class_name Shipyard
extends Control
## The screen where you pick a ship and its colours.

signal design_changed(type: ShipType, paint: Color, cloth: Color)
signal launched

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

var _type: ShipType
var _paint: Color
var _cloth: Color

@onready var _description: Label = %Description
@onready var _set_sail: Button = %SetSail
@onready var _best: Label = %Best


func _ready() -> void:
	_type = ships[1]
	_paint = paints.values()[0]
	_cloth = cloths.values()[0]
	_add_ship_buttons()
	_add_swatches(%Paints, paints, func(color: Color) -> void: _paint = color)
	_add_swatches(%Cloths, cloths, func(color: Color) -> void: _cloth = color)
	_set_sail.pressed.connect(launched.emit)


func open(best_time: float) -> void:
	show()
	_best.text = "Best run: %s" % Hud.clock(best_time) if best_time > 0.0 else "Stay afloat as long as you can."
	_set_sail.grab_focus()
	_refresh()


func _refresh() -> void:
	_description.text = _type.description
	%Speed.value = _type.top_speed / 15.0
	%Turning.value = _type.turn_rate / 48.0
	%Strength.value = _type.max_hull / 160.0
	design_changed.emit(_type, _paint, _cloth)


func _add_ship_buttons() -> void:
	var group := ButtonGroup.new()
	for type in ships:
		var button := Button.new()
		button.text = type.display_name
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = type == _type
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			_type = type
			_refresh())
		%Ships.add_child(button)


func _add_swatches(row: Container, colors: Dictionary[String, Color], choose: Callable) -> void:
	var group := ButtonGroup.new()
	for color_name in colors:
		var color := colors[color_name]
		var button := Button.new()
		button.tooltip_text = color_name
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = color == colors.values()[0]
		button.custom_minimum_size = Vector2(48, 40)
		button.add_theme_stylebox_override("normal", _swatch(color, 0))
		button.add_theme_stylebox_override("hover", _swatch(color.lightened(0.12), 0))
		button.add_theme_stylebox_override("pressed", _swatch(color, 4))
		button.add_theme_stylebox_override("hover_pressed", _swatch(color, 4))
		button.pressed.connect(func() -> void:
			choose.call(color)
			_refresh())
		row.add_child(button)


func _swatch(color: Color, border: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(7)
	box.set_border_width_all(border)
	box.border_color = Color("fbeecb")
	return box
