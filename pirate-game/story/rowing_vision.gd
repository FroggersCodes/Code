class_name RowingVision
extends Vision
## Three weeks ago, just before the sun came up: you, in a boat without any oars, and Mags with her net.

const MEETS := 8.0 # seconds until she's next to you

var _ocean: Ocean
var _weather: Weather
var _yours := Node3D.new()
var _hers := Node3D.new()
var _mags: Person


func begin(player: Player) -> void:
	_weather = get_tree().get_first_node_in_group("weather")
	_weather.pretend_hour = 6.05
	_ocean = get_tree().get_first_node_in_group("ocean")
	# Somewhere with nothing but water.
	var best := Vector3.ZERO
	var most := 0.0
	for x in range(-4, 5):
		for z in range(-4, 5):
			var spot := Vector3(x * 210.0, 0.0, z * 210.0)
			var island := world.nearest_island(spot)
			var room := World.flat_distance(spot, island.position) - island.radius
			if room > most and world.is_open_sea(spot, 40.0):
				most = room
				best = spot
	position = best
	for boat: Node3D in [_yours, _hers]:
		var model := MeshMaker.new()
		Buildings.rowboat(model, Color("5d6b70") if boat == _yours else Color("a2452f"), boat == _hers)
		var shape := MeshInstance3D.new()
		shape.mesh = model.build()
		shape.position.y = -0.2
		boat.add_child(shape)
		add_child(boat)
	var you := Person.make(Person.Kind.CAPTAIN, player.look)
	you.pose = Person.Pose.LIE
	you.position = Vector3(0.0, 0.12, 0.75)
	_yours.add_child(you)
	_mags = Person.make(Shipmate.of(Opening.GUIDE).kind, Shipmate.of(Opening.GUIDE).look)
	_mags.pose = Person.Pose.HAUL
	_mags.position = Vector3(0.0, 0.15, -0.5)
	_hers.add_child(_mags)
	_hers.add_child(Lamp.make(Vector3(0.0, 1.5, -1.7), 13.0, 3.0))


func update(camera: Camera3D, delta: float) -> void:
	super(camera, delta)
	var near := smoothstep(0.0, MEETS, time)
	_float(_yours, Vector3.ZERO, 0.35)
	_float(_hers, Vector3(lerpf(-13.0, -2.3, near), 0.0, lerpf(-11.0, -0.4, near)), lerpf(0.9, 0.55, near))
	_mags.is_watching = true
	_mags.watching = to_global(Vector3(0.0, 0.3, 0.3))
	var eye := to_global(Vector3(5.6 - near * 1.2, 0.0, 4.2 - near * 0.9))
	eye.y = lerpf(2.9, 2.2, near)
	camera.fov = 50.0
	camera.look_at_from_position(eye, to_global(Vector3(-1.6, lerpf(1.0, 0.7, near), -0.9)))


func _float(boat: Node3D, where: Vector3, turned: float) -> void:
	where.y = _ocean.height_at(to_global(where))
	var bow := _ocean.height_at(to_global(where + Vector3.FORWARD.rotated(Vector3.UP, turned) * 1.8))
	var side := _ocean.height_at(to_global(where + Vector3.RIGHT.rotated(Vector3.UP, turned) * 0.8))
	boat.transform = Transform3D(Basis(Vector3.UP, turned) * Basis(Vector3.RIGHT, atan2(bow - where.y, 1.8) * 0.7) * Basis(Vector3.BACK, atan2(side - where.y, 0.8) * 0.5), where)


func leave() -> void:
	_weather.pretend_hour = -1.0
	super()
