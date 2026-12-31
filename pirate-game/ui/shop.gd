class_name Shop
extends Control
## The parts every shop screen shares: showing your gold and leaving.

signal closed
## Something was bought or sold.
signal changed

const FADED := Color(0.97, 0.93, 0.84, 0.72)

var captain: Captain


func _ready() -> void:
	%Leave.pressed.connect(leave)


func leave() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		leave()


## Saves and redraws after a purchase.
func _trade_done() -> void:
	changed.emit()
	refresh()


## Each shop fills this in to show what's on offer.
func refresh() -> void:
	%Gold.text = "%d gold" % captain.gold


func _empty(rows: Container) -> void:
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()


## A line with a name, a note and one or more buttons. It can start with a dot or a picture.
func _add_row(rows: Container, title: String, note: String, buttons: Array[Button], dot := Color.TRANSPARENT, picture: Texture2D = null, picture_size := 56.0) -> void:
	var row := HBoxContainer.new()
	if picture:
		var frame := TextureRect.new()
		frame.texture = picture
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.custom_minimum_size = Vector2.ONE * picture_size
		row.add_child(frame)
	if dot.a > 0.0:
		var icon := Panel.new()
		var look := StyleBoxFlat.new()
		look.bg_color = dot
		look.set_corner_radius_all(8)
		icon.add_theme_stylebox_override("panel", look)
		icon.custom_minimum_size = Vector2(16, 16)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
	var name_label := Label.new()
	name_label.text = title
	row.add_child(name_label)
	var note_label := Label.new()
	note_label.text = note
	note_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note_label.add_theme_color_override("font_color", FADED)
	note_label.add_theme_font_size_override("font_size", 16)
	row.add_child(note_label)
	for button in buttons:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
	rows.add_child(row)


func _button(text: String, enabled: bool, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.disabled = not enabled
	button.pressed.connect(on_press)
	return button
