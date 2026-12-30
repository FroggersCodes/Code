class_name Hud
extends Control
## What you see while sailing: hull, sails, time, gold and short messages.

const GOOD := Color("41f0ae") # same green as the light on planks
const GOLD := Color("ffcc54")
const BAD := Color("ff7a5c")

var _message_tween: Tween
var _flash_tween: Tween

@onready var _hull_bar: ProgressBar = %HullBar
@onready var _hull_text: Label = %HullText
@onready var _sail_text: Label = %SailText
@onready var _time_text: Label = %TimeText
@onready var _gold_text: Label = %GoldText
@onready var _message: Control = %Message
@onready var _message_text: Label = %MessageText
@onready var _flash: ColorRect = %Flash
@onready var _help: Control = %Help


## Turns seconds into minutes and seconds, like 2:05.
static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


func begin() -> void:
	show()
	_message.modulate.a = 0.0
	_flash.modulate.a = 0.0
	_help.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(12.0)
	tween.tween_property(_help, "modulate:a", 0.0, 1.0)


func show_status(ship: Ship, time_alive: float, gold: int) -> void:
	var share := ship.hull / ship.type.max_hull
	_hull_bar.max_value = ship.type.max_hull
	_hull_bar.value = ship.hull
	_hull_bar.self_modulate = GOOD if share > 0.35 else BAD
	_hull_text.text = "Hull %d / %d" % [ceili(ship.hull), int(ship.type.max_hull)]
	_sail_text.text = "Sails %d%%" % roundi(ship.sails * 100.0)
	_time_text.text = clock(time_alive)
	_gold_text.text = "%d gold" % gold


func say(text: String, color: Color, seconds := 1.4) -> void:
	_message_text.text = text
	_message_text.add_theme_color_override("font_color", color)
	_message.reset_size() # shrink to fit the new text
	_message.modulate.a = 1.0
	if _message_tween:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(seconds)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)


func flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.modulate.a = 0.45
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, 0.5)
