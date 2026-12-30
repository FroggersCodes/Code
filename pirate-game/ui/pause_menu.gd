class_name PauseMenu
extends Control
## Esc or P stops the game and gives you the mouse back. You can set the volume here too.

signal respawn_pressed
signal volume_moved(bus: String)

## Your volumes are kept here, away from your progress.
const SETTINGS := "user://settings.cfg"

## Only true while playing, so you can't pause the menus.
var allowed := false


func _ready() -> void:
	%Resume.pressed.connect(resume)
	%Respawn.pressed.connect(func() -> void:
		get_tree().paused = false
		hide()
		respawn_pressed.emit())
	var settings := ConfigFile.new()
	settings.load(SETTINGS) # there isn't one the first time, and that's fine
	var sliders: Dictionary[String, HSlider] = {"Master": %Sound, "Music": %Music}
	for bus in sliders:
		sliders[bus].value_changed.connect(func(value: float) -> void:
			AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), (value / 100.0) ** 2.0)
			settings.set_value("volume", bus, value)
			if visible:
				volume_moved.emit(bus))
		sliders[bus].drag_ended.connect(func(_moved: bool) -> void: settings.save(SETTINGS))
		sliders[bus].value = settings.get_value("volume", bus, 80.0)
		sliders[bus].value_changed.emit(sliders[bus].value)
	visibility_changed.connect(settings.save.bind(SETTINGS)) # for when you use the arrow keys


func pause() -> void:
	if not allowed or visible:
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	%Resume.grab_focus()


func resume() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
			resume()
		else:
			pause()


func _notification(what: int) -> void:
	# Pause if you switch to another window.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		pause()
