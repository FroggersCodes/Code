class_name PauseMenu
extends Control
## Esc or P stops the game and gives you the mouse back.

signal dock_pressed

## Only true while sailing, so you can't pause the shipyard.
var allowed := false


func _ready() -> void:
	%Resume.pressed.connect(resume)
	%Dock.pressed.connect(func() -> void:
		get_tree().paused = false
		hide()
		dock_pressed.emit())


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
