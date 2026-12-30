@tool
class_name Fire
extends Node3D
## Flames and a flickering light, for torches and campfires.

@export var size := 1.0
@export var color := Color("ff9a3c")

var _flames: MeshInstance3D
var _light := OmniLight3D.new()
var _time := randf() * 10.0


func _ready() -> void:
	add_to_group("fires")
	var model := LowPoly.new()
	model.glow = 1.0
	for i in 5:
		var out := Vector3(cos(i * 1.26), 0.0, sin(i * 1.26)) * 0.16
		model.spar(out, out * 0.3 + Vector3.UP * (0.55 + 0.12 * (i % 2)), 0.13, 0.0, color.lerp(Color("ffd35c"), 0.25 * (i % 3)), 5)
	model.spar(Vector3.ZERO, Vector3.UP * 0.85, 0.16, 0.0, Color("ffe08a"), 5)
	_flames = model.add_to(self, "Flames")
	_flames.scale = Vector3.ONE * size
	_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light.light_color = color
	_light.omni_range = 9.0 * size
	_light.position.y = 0.8 * size
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	var flicker := 0.8 + 0.2 * sin(_time * 11.0) * sin(_time * 7.3)
	_flames.scale = Vector3(1.0, 0.75 + flicker * 0.35, 1.0) * size
	_flames.rotation.y = _time * 1.3
	_light.light_energy = 1.4 * flicker
