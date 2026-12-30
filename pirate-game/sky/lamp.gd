@tool
class_name Lamp
extends OmniLight3D
## A light that comes on when it gets dark.

@export var brightness := 2.4


static func make(where: Vector3, reach: float, how_bright := 2.4) -> Lamp:
	var lamp := Lamp.new()
	lamp.position = where
	lamp.omni_range = reach
	lamp.brightness = how_bright
	lamp.light_color = Color("ffb964")
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 120.0
	lamp.distance_fade_length = 30.0
	return lamp


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	light_energy = brightness * Weather.darkness
	visible = Weather.darkness > 0.02
