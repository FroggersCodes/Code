class_name Anvil
extends Node3D
## Forging. You stand at a smith's anvil and hit something hot until it's a weapon. Then it goes in the water.

signal struck(where: Vector3)
signal quenched(where: Vector3)
signal finished(recipe: Recipe)

const TOP := Vector3(0.65, 0.915, 0.2) # the middle of the anvil, seen from where the smith works
const STAND := Vector3(0.62, 0.05, 1.12) # where you stand
const LOOK_DOWN := -33.0 # degrees
const SWING := 0.85 # seconds
const OVERHEAD := 2 # which of the three swings it is
const EAGER := 0.3 # a click this early still counts
const COOLS := 0.05 # how much heat it loses every second
const COLDEST := 0.5 # it goes back in the fire before it gets any colder
const AIM := 40.0 # degrees from the anvil that still count as looking at it
const STEAM_SECONDS := 0.9
const SHOW_SECONDS := 1.7

var is_on := false
var recipe: Recipe

var _player: Player
var _done := 0 # blows so far
var _clicked := 0.0
var _heat := 1.0
var _cooling := -1.0 # seconds since it went in the water
var _bar := MeshInstance3D.new()
var _work := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _paint := ShaderMaterial.new()


func _ready() -> void:
	_paint.shader = preload("res://forge/hot.gdshader")
	var bar := MeshMaker.new()
	bar.use(Surface.IRON, Color.WHITE).box(Vector3(0.0, 0.5, 0.0), Vector3.ONE, 0.08)
	_bar.mesh = bar.build()
	_bar.material_override = _paint
	_light.light_color = Color("ff7a2c")
	_light.omni_range = 4.5
	_light.position = TOP + Vector3(0.0, 0.35, 0.2)
	for part: Node3D in [_bar, _work, _light]:
		add_child(part)
	hide()
	set_process(false)


func set_up(player: Player) -> void:
	_player = player
	player.hands.struck.connect(_on_struck)


## `where` is where the smith works. +Z points at his customers.
func begin(where: Transform3D, what: Recipe) -> void:
	recipe = what
	is_on = true
	global_transform = where
	_done = 0
	_clicked = 0.0
	_heat = 1.0
	_cooling = -1.0
	var model := MeshMaker.new()
	recipe.draw(model)
	_work.mesh = model.build()
	_work.transform = recipe.lying_down().translated(TOP)
	show()
	_shape_it()
	_player.is_forging = true
	_player.go_ashore(global_transform * STAND, rad_to_deg(global_rotation.y))
	_player.pitch = LOOK_DOWN


func stop() -> void:
	if not is_on:
		return
	is_on = false
	_player.is_forging = false
	hide()


## From 0 to 1.
func progress() -> float:
	return float(_done) / recipe.blows


func is_cooling() -> bool:
	return _cooling >= 0.0


func update(delta: float) -> void:
	if not is_on:
		return
	if is_cooling():
		_cool_down(delta)
		return
	_heat -= COOLS * delta
	if _heat < COLDEST: # the smith holds it in the fire for a moment
		_heat = 1.0
	_shape_it()
	_clicked -= delta
	if Input.is_action_just_pressed("fire") and not _player.is_reading:
		_clicked = EAGER
	if _clicked > 0.0 and _player.hands.can_swing():
		_clicked = 0.0
		_player.hands.swing(SWING, OVERHEAD)


func _on_struck() -> void:
	if not is_on or is_cooling():
		return
	var top := to_global(TOP)
	if _player.look_direction().angle_to(top - _player.camera.global_position) > deg_to_rad(AIM):
		return
	_done += 1
	_heat = minf(_heat + 0.06, 1.0)
	Burst.sparks(self, top)
	Burst.sparks(self, top + global_basis * Vector3(-0.12, 0.0, 0.05))
	_player.shake(0.22)
	struck.emit(top)
	_shape_it()
	if _done >= recipe.blows:
		_cooling = 0.0


## It starts as a bar. Halfway through, you can see what it's going to be.
func _shape_it() -> void:
	var half := ceilf(recipe.blows * 0.5)
	_bar.visible = _done < half
	_work.visible = not _bar.visible
	_work.material_override = _paint
	var flat := _done / half
	_bar.transform = Transform3D(Basis.from_scale(Vector3(lerpf(0.26, 0.56, flat), lerpf(0.065, 0.024, flat), lerpf(0.062, 0.092, flat))), TOP)
	_paint.set_shader_parameter("heat", _heat)
	_light.light_energy = 1.6 * _heat


## Into the water, and then you get to see it.
func _cool_down(delta: float) -> void:
	var before := _cooling
	_cooling += delta
	if before < 0.35 and _cooling >= 0.35:
		for i in 3:
			Burst.steam(self, to_global(TOP + Vector3(0.22 * (i - 1), 0.02, 0.0)), 0.55)
		quenched.emit(to_global(TOP))
	_heat = move_toward(_heat, 0.0, delta * 2.2)
	_paint.set_shader_parameter("heat", _heat)
	_light.light_energy = 1.6 * _heat
	if _cooling < STEAM_SECONDS:
		return
	if before < STEAM_SECONDS:
		_work.material_override = null
		Burst.glitter(self, to_global(TOP + Vector3.UP * 0.1), Color("ffd98a"), 0.8)
	# Up off the anvil, turning in front of your eyes.
	var up := smoothstep(0.0, 0.7, _cooling - STEAM_SECONDS)
	var held := to_global(TOP).lerp(_player.camera.global_transform * Vector3(0.0, -0.06, -1.05), up)
	var turn := Basis(Vector3.UP, (_cooling - STEAM_SECONDS) * 1.5)
	var lying := recipe.lying_down()
	var middle := lying.affine_inverse() * Vector3.ZERO * (1.0 - up) + recipe.middle() * up
	var size := lerpf(1.0, recipe.showing_size(), up)
	var way := global_basis * turn * lying.basis.scaled(Vector3.ONE * size)
	_work.global_transform = Transform3D(way, held - way * middle)
	if _cooling > STEAM_SECONDS + SHOW_SECONDS:
		stop()
		finished.emit(recipe)
