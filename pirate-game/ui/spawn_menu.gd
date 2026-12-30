class_name SpawnMenu
extends Control
## The start screen. It shows the village you've ended up at, which is a different one each time.

signal spawned(village: Village)

var village: Village

@onready var _news: Label = %News
@onready var _go: Button = %Go


func _ready() -> void:
	_go.pressed.connect(func() -> void: spawned.emit(village))


## `news` is shown at the top, for when you've just lost your ship.
func open(at_village: Village, news := "") -> void:
	village = at_village
	_news.text = news
	_news.visible = news != ""
	%Place.text = village.island.display_name
	%About.text = village.about
	show()
	_go.grab_focus()
