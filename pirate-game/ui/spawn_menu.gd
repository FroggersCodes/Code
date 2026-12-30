class_name SpawnMenu
extends Control
## Where you choose which village to spawn at.

signal village_picked(village: Village) # you're looking at it
signal spawned(village: Village)

var _villages: Array[Village] = []
var _picked: Village

@onready var _news: Label = %News
@onready var _about: Label = %About
@onready var _spawn: Button = %Spawn


func _ready() -> void:
	_spawn.pressed.connect(func() -> void: spawned.emit(_picked))


## `news` is shown at the top, for when you've just lost your ship.
func open(villages: Array[Village], start_with: Village, news := "") -> void:
	if _villages.is_empty():
		_villages = villages
		_add_buttons()
	_news.text = news
	_news.visible = news != ""
	show()
	_pick(start_with)
	_spawn.grab_focus()


func _pick(village: Village) -> void:
	_picked = village
	_about.text = village.about
	_spawn.text = "Spawn at %s" % village.island.display_name
	for i in _villages.size():
		%Villages.get_child(i).button_pressed = _villages[i] == village
	village_picked.emit(village)


func _add_buttons() -> void:
	var group := ButtonGroup.new()
	for village in _villages:
		var button := Button.new()
		button.text = village.island.display_name
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_pick.bind(village))
		%Villages.add_child(button)
