@tool
class_name Blaze
extends Node3D
## A fire that has taken hold of a whole ship and never goes out. The sea puts out whatever's under
## it, and it catches again as soon as it comes back up.

const HALO := preload("res://ship/halo.gdshader")

var _fires: Array[Fire] = []
var _heights: Array[float] = []
var _smoke: Smoke
var _steam: Smoke
var _embers: CPUParticles3D
var _light: OmniLight3D
var _halo: MeshInstance3D
var _time := randf() * 10.0


static func make(type: ShipType) -> Blaze:
	var blaze := Blaze.new()
	blaze._light_up(type)
	return blaze


func _light_up(type: ShipType) -> void:
	var shape := ShipShape.new(type)
	var side := 1.0
	for t: float in [0.1, 0.25, 0.42, 0.6, 0.76, 0.9]: # on deck
		side = -side
		var spot := shape.on_deck(t, side * 0.52)
		if t < ShipShape.STERN_DECK:
			spot.y += type.stern_deck_height
		_burn(spot, 2.1 if t > 0.3 and t < 0.8 else 1.6, true)
	for i in 6: # along the rails
		var t := 0.16 + i * 0.13
		for rail: float in [-1.0, 1.0]:
			var y := shape.rail_y(t, t < ShipShape.STERN_DECK) - 0.1
			_burn(Vector3(shape.half_width(t) * rail, y, shape.z(t, y)), 0.7 + 0.35 * absf(sin(i * 2.3 + rail)), false)
	for i in type.masts: # up the masts
		for share: float in [0.52, 0.86]:
			_burn(shape.mast_foot(i) + Vector3.UP * shape.mast_high(i) * share, 1.35, false)
	_smoke = Smoke.make(7.5, 3.4, 6.0, 44, Color("2b2726"))
	_smoke.local_coords = false
	_smoke.preprocess = 0.0
	_smoke.position = Vector3(0.0, type.deck_height + 4.0, 0.0)
	_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_smoke.emission_box_extents = Vector3(type.beam * 0.3, 0.5, type.length * 0.3)
	add_child(_smoke)
	_steam = Smoke.make(5.0, 2.6, 3.4, 40, Color("c9d2d2"))
	_steam.local_coords = false
	_steam.preprocess = 0.0
	_steam.emitting = false
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_steam.emission_box_extents = Vector3(type.beam * 0.7, 0.2, type.length * 0.45)
	_steam.top_level = true
	add_child(_steam)
	_embers = Lava.embers(Vector2(type.beam * 0.4, type.length * 0.4), 46, 0.9)
	_embers.local_coords = false
	_embers.preprocess = 0.0
	_embers.position.y = type.deck_height + 1.0
	add_child(_embers)
	_light = OmniLight3D.new()
	_light.light_color = Color("ff9a45")
	_light.omni_range = 46.0
	_light.position.y = type.deck_height + 4.5
	add_child(_light)
	_halo = MeshInstance3D.new()
	var square := QuadMesh.new()
	square.size = Vector2.ONE
	_halo.mesh = square
	var glow := ShaderMaterial.new()
	glow.shader = HALO
	glow.set_shader_parameter("tint", Color("ff7a26"))
	glow.set_shader_parameter("size", type.length * 1.5)
	_halo.material_override = glow
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.extra_cull_margin = 60.0
	_halo.position.y = type.deck_height + 3.5
	add_child(_halo)


func _burn(where: Vector3, size: float, has_sparks: bool) -> void:
	var fire := Fire.new()
	fire.size = size
	fire.has_light = false
	fire.has_sparks = has_sparks
	fire.position = where
	_fires.append(fire)
	add_child(fire)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var under := 0
	for fire in _fires:
		fire.visible = fire.global_position.y > 0.25
		under += int(not fire.visible)
	var share := float(under) / _fires.size() # how much of it the sea has put out
	var flicker := 0.86 + 0.14 * sin(_time * 9.0) * sin(_time * 5.3)
	_light.light_energy = 5.0 * flicker * (1.0 - share)
	_light.visible = share < 1.0
	_halo.visible = share < 1.0
	(_halo.material_override as ShaderMaterial).set_shader_parameter("strength", flicker * (1.0 - share) * lerpf(0.25, 1.0, Weather.darkness))
	_smoke.emitting = share < 0.5
	_embers.emitting = share < 0.5
	_steam.emitting = share > 0.02 and share < 1.0
	_steam.global_position = Vector3(global_position.x, 0.4, global_position.z)
	_steam.global_rotation = Vector3(0.0, global_rotation.y, 0.0)
