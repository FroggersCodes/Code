class_name SailVision
extends Vision
## Ambrose Tull's shadow play. He hangs a spare sail on your mast and puts your lantern behind it, and everybody sits
## down on the deck to watch. ShadowPlay has the puppets.

const SHADOWS := preload("res://story/shadow_cloth.gdshader")
const CLOTH := Vector2(4.5, 2.8125)
const FOOT := 0.55 # metres from the deck to the bottom of the cloth
const SEAT := 3.5 # from the cloth to the front of the stalls

var _theatre := SubViewport.new()
var _play := ShadowPlay.new()
var _cloth := MeshInstance3D.new()
var _lamp := OmniLight3D.new()
var _hidden: Array[Person] = []
var _audience: Array[Person] = []
var _ship: Ship


func _init(which: String) -> void:
	part = which


func begin(player: Player) -> void:
	_ship = player.ship
	_theatre.size = ShadowPlay.SIZE
	_theatre.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_theatre.disable_3d = true
	var light := ColorRect.new()
	light.color = Color.WHITE
	light.size = ShadowPlay.SIZE
	_theatre.add_child(light)
	_theatre.add_child(_play)
	add_child(_theatre)
	_play.part = part

	var hung := Node3D.new()
	add_child(hung)
	var mast := _ship.model.mast_at()
	hung.position = Vector3(0.0, _ship.model.floor_at(mast + Vector3(0.0, 0.0, -1.2)), mast.z - 0.42)
	hung.rotation.y = PI # towards the bow, where there's room to sit
	var mesh := QuadMesh.new()
	mesh.size = CLOTH
	mesh.subdivide_width = 24
	mesh.subdivide_depth = 12
	var paint := ShaderMaterial.new()
	paint.shader = SHADOWS
	paint.set_shader_parameter("shadows", _theatre.get_texture())
	_cloth.mesh = mesh
	_cloth.material_override = paint
	_cloth.position.y = FOOT + CLOTH.y * 0.5
	hung.add_child(_cloth)
	var wood := MeshMaker.new(3)
	wood.use(Surface.WOOD, Color("6d4a2c"))
	for y: float in [FOOT + CLOTH.y + 0.03, FOOT - 0.03]:
		wood.spar(Vector3(-CLOTH.x * 0.53, y, 0.0), Vector3(CLOTH.x * 0.53, y, 0.0), 0.045, 0.045, 9)
	wood.use(Surface.ROPE, Buildings.ROPE)
	for side: float in [-1.0, 1.0]:
		wood.spar(Vector3(CLOTH.x * 0.47 * side, FOOT + CLOTH.y + 0.03, 0.0), Vector3(0.1 * side, FOOT + CLOTH.y + 1.5, -0.3), 0.016, 0.016, 6)
	var spars := MeshInstance3D.new()
	spars.mesh = wood.build()
	hung.add_child(spars)
	_lamp.light_color = Color("ffb35c")
	_lamp.light_energy = 1.6
	_lamp.omni_range = 7.0
	_lamp.position = Vector3(0.0, FOOT + CLOTH.y * 0.5, 0.7)
	hung.add_child(_lamp)

	# Everybody who was standing about sits down.
	for who: Person in cast.values() + _ship.people:
		if is_instance_valid(who) and who.visible:
			who.visible = false
			_hidden.append(who)
	var seats: Array[float] = [-1.05, 1.0]
	for key in cast:
		if key in [Cutscene.YOU, "MAGS"] and seats:
			var watcher := Person.make(cast[key].kind, cast[key].look_seed, Person.Pose.SIT)
			watcher.is_acting = true
			watcher.position = Vector3(seats.pop_back() if key == Cutscene.YOU else seats.pop_front(), 0.34, SEAT - 1.15)
			watcher.rotation.y = 0.0
			watcher.is_watching = true
			hung.add_child(watcher)
			_audience.append(watcher)


func stage() -> Node3D:
	return _cloth.get_parent()


## The next part goes on the same sail.
func turn_to(title: String) -> bool:
	if title not in PLAY:
		return false
	part = title
	time = 0.0
	create_tween().tween_method(func(much: float) -> void: (_cloth.material_override as ShaderMaterial).set_shader_parameter("strength", much), 0.12, 1.0, 1.1)
	_play.part = title
	return true


func next_line() -> void:
	_play.next_line()


func update(camera: Camera3D, delta: float) -> void:
	super(camera, delta)
	_lamp.light_energy = 1.6 + 0.12 * sin(time * 9.0) + 0.08 * sin(time * 23.0)
	for watcher in _audience:
		watcher.watching = _cloth.global_position
	var middle := Vector3(0.0, FOOT + CLOTH.y * 0.5, 0.0)
	camera.fov = 46.0
	var eye := middle + Vector3(0.10 * sin(time * 0.21), 0.05, SEAT + 0.55 - 0.02 * minf(time, 12.0))
	camera.transform = Transform3D(Basis.looking_at(middle + Vector3.DOWN * 0.3 - eye, Vector3.UP), eye) # there are words at the bottom


func leave() -> void:
	for who in _hidden:
		if is_instance_valid(who):
			who.visible = true
	super()
