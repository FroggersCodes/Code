class_name SpawnMenu
extends Control
## The start screen. It shows the village you've ended up at, which is a different one each time.

signal spawned(village: Village)
signal came_aboard(mate: Mate) # you'd rather start on a friend's ship
signal friends_pressed

var village: Village

@onready var _news: Label = %News
@onready var _go: Button = %Go
@onready var _friends: Control = %Friends


func _ready() -> void:
	_go.pressed.connect(func() -> void: spawned.emit(village))
	%Together.pressed.connect(friends_pressed.emit)


## `news` is shown at the top, for when you've just lost your ship.
func open(at_village: Village, news: String, mates: Array[Mate]) -> void:
	village = at_village
	_news.text = news
	_news.visible = news != ""
	%Place.text = village.island.display_name
	%About.text = village.about
	show_friends(mates)
	show()
	_go.grab_focus()


## A button for each friend whose ship you could start on.
func show_friends(mates: Array[Mate]) -> void:
	for button in _friends.get_children():
		_friends.remove_child(button)
		button.queue_free()
	for mate in mates:
		var button := Button.new()
		button.text = "Go aboard %s's ship" % mate.called
		button.custom_minimum_size.y = 40.0
		button.pressed.connect(came_aboard.emit.bind(mate))
		_friends.add_child(button)
	_friends.visible = not mates.is_empty()
	%Together.text = "Your friends" if mates else "Play with friends"
