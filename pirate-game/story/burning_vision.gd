class_name BurningVision
extends Vision
## Granny Brine's old story, the way people tell it: the sea at midnight, the ship that comes up burning, and the door
## in the side of the mountain.

const OFF_SHORE := 130.0 # metres from the beach

var _ship: SkeletonShip
var _ocean: Ocean
var _spot := Vector3.ZERO
var _out := Vector3.ZERO # away from the mountain
var _along := Vector3.ZERO
var _peak := Vector3.ZERO
var _gate: ForgeGate
var _glow: MeshInstance3D # under the water, before she comes up
var _weather: Weather


func _init(which: String) -> void:
	part = which


func begin(player: Player) -> void:
	_weather = get_tree().get_first_node_in_group("weather")
	_weather.pretend_hour = 0.03
	_ocean = get_tree().get_first_node_in_group("ocean")
	for gate in get_tree().get_nodes_in_group("gates"):
		if gate is ForgeGate:
			_gate = gate
	var mountain: Island = _gate.get_parent()
	_peak = mountain.global_position
	_out = Vector3(-0.35, 0.0, -1.0).normalized()
	_along = _out.cross(Vector3.UP)
	_spot = _peak + _out * (mountain.radius + OFF_SHORE)
	if part == "the iron door":
		return
	_glow = MeshInstance3D.new()
	_glow.mesh = QuadMesh.new()
	var fire := ShaderMaterial.new()
	fire.shader = Blaze.HALO
	fire.set_shader_parameter("tint", Color("ff6a1c"))
	fire.set_shader_parameter("size", 34.0)
	fire.set_shader_parameter("strength", 0.0)
	_glow.material_override = fire
	_glow.extra_cull_margin = 60.0
	_glow.position = _spot + Vector3.UP * 0.5
	add_child(_glow)
	if part == "the burning ship":
		for patrol: SkeletonPatrol in get_tree().root.find_children("*", "SkeletonPatrol", true, false):
			if patrol.is_burning:
				_ship = preload("res://ship/skeleton_ship.tscn").instantiate()
				_ship.patrol = patrol
				_ship.type = patrol.type
				add_child(_ship)
				_ship.place(_spot, atan2(-_along.x, -_along.z))
				_ship.start_deep()


func update(camera: Camera3D, delta: float) -> void:
	super(camera, delta)
	match part:
		"the midnight sea":
			# Nothing at all, and then a light where there shouldn't be one.
			_shine(2.6 * smoothstep(1.2, 6.5, time) * (0.85 + 0.15 * sin(time * 7.0)))
			var eye := _spot + _out * (46.0 - time * 0.9) + _along * (10.0 - time * 0.8)
			eye.y = _ocean.height_at(eye) + 2.6
			camera.fov = 48.0
			camera.look_at_from_position(eye, _peak + Vector3.UP * 42.0)
		"the burning ship":
			_ship.rise(delta)
			_ship.float_on(_ocean, delta)
			_shine(2.6 * smoothstep(5.0, 1.0, time))
			var eye := _spot + _out * (17.0 + time * 0.8) + _along * (16.0 - time * 0.9)
			eye.y = maxf(_ocean.height_at(eye) + 1.4, 2.2)
			camera.fov = 56.0
			camera.look_at_from_position(eye, _spot + Vector3.UP * lerpf(3.0, 8.0, smoothstep(0.0, 6.0, time)))
		"the iron door":
			var closer := smoothstep(0.0, 11.0, time)
			var eye := _gate.to_global(Vector3(5.0, 2.4, 10.0).lerp(Vector3(0.5, 2.0, -2.2), closer))
			camera.fov = 50.0
			camera.look_at_from_position(eye, _gate.to_global(ForgeGate.DOOR + Vector3.UP * lerpf(2.4, 0.0, closer)))


func _shine(strength: float) -> void:
	(_glow.material_override as ShaderMaterial).set_shader_parameter("strength", strength)


func leave() -> void:
	_weather.pretend_hour = -1.0
	super()
