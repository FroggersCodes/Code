class_name GameOver
extends Control
## The results after your ship sinks.

signal again_pressed
signal dock_pressed


func _ready() -> void:
	%Again.pressed.connect(again_pressed.emit)
	%Dock.pressed.connect(dock_pressed.emit)


func open(time_alive: float, gold: int, best_time: float, is_record: bool) -> void:
	%Result.text = "You lasted %s and found %d gold." % [Hud.clock(time_alive), gold]
	%Best.text = "That's your best run yet!" if is_record else "Best run: %s" % Hud.clock(best_time)
	show()
	%Again.grab_focus()
