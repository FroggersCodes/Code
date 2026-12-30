extends Node3D
## Runs the game: spawning at a village, sailing, walking about, and sinking.

enum State { CHOOSING, PLAYING, SINKING }

const SINKING_SECONDS := 4.0
const MOORING_RANGE := 45.0
const MOORING_SPEED := 6.5

@export var player_ship: ShipType
## Hull lost when you hit a rock, for every metre per second you were going.
@export var rock_damage := 2.2

var state := State.CHOOSING
var gold := 0
var moored_at: Village
var home: Village # where you spawned or moored last

var _orbit := 0.6
var _rock_cooldown := 0.0
var _hint_cooldown := 0.0
var _action := Callable() # what pressing E does right now
var _held := 0.0
var _hold_time := 0.0

@onready var weather: Weather = $Weather
@onready var ocean: Ocean = $Ocean
@onready var world: World = $World
@onready var ship: Ship = $Ship
@onready var gangplank: MeshInstance3D = $Gangplank
@onready var flotsam: Flotsam = $Flotsam
@onready var player: Player = $Player
@onready var menu_camera: Camera3D = $MenuCamera
@onready var hud: Hud = $UI/Hud
@onready var spawn_menu: SpawnMenu = $UI/SpawnMenu
@onready var shipyard: Shipyard = $UI/Shipyard
@onready var pause_menu: PauseMenu = $UI/PauseMenu
@onready var curtain: ColorRect = $UI/Curtain


func _ready() -> void:
	ocean.surround(world)
	flotsam.set_up(world)
	player.set_up(ship, ocean)
	ship.refit(player_ship, ship.hull_color, ship.sail_color)
	var plank := LowPoly.new()
	plank.box(Vector3.ZERO, Vector3(0.85, 0.07, 1.0), Color("93704a"), LowPoly.PLANKS_X)
	gangplank.mesh = plank.build()
	gangplank.material_override = LowPoly.PAINT
	for village in villages():
		village.add_child(Spot.make("Talk to the shipwright", village.shipwright_spot.origin, _open_shipyard))
	flotsam.taken.connect(_on_loot_taken)
	spawn_menu.village_picked.connect(_look_at_village)
	spawn_menu.spawned.connect(spawn_at)
	shipyard.design_changed.connect(_on_design_changed)
	shipyard.closed.connect(_resume_walking)
	pause_menu.menu_pressed.connect(open_spawn_menu)
	open_spawn_menu()


func villages() -> Array[Village]:
	var list: Array[Village] = []
	list.assign(get_tree().get_nodes_in_group("villages"))
	return list


func _process(delta: float) -> void:
	delta = minf(delta, 0.1) # don't leap ahead after a stutter
	ocean.advance(delta)
	match state:
		State.PLAYING:
			_sail(delta)
		State.SINKING:
			ship.sink(delta)
	ship.float_on(ocean, delta)
	if state == State.PLAYING:
		_update_gangplank()
		player.update(delta)
		_update_action(delta)
		_update_hud()
		if ship.hull <= 0.0:
			_go_down()
	else:
		_circle_ship(delta)
	var eye := get_viewport().get_camera_3d().global_position
	ocean.follow(eye)
	ocean.show_ships([ship], eye)
	ocean.show_rocks(world.rocks, eye)


# --- Spawning -------------------------------------------------------------------------

func open_spawn_menu(news := "") -> void:
	state = State.CHOOSING
	hud.hide()
	shipyard.hide()
	pause_menu.allowed = false
	flotsam.clear()
	menu_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	spawn_menu.open(villages(), home if home else villages()[0], news)


## Shows your ship at a village's pier while you choose.
func _look_at_village(village: Village) -> void:
	home = village
	ship.place(village.berth(ship.type), village.berth_heading())
	_orbit = village.berth_heading() + 0.7


func spawn_at(village: Village) -> void:
	spawn_menu.hide()
	state = State.PLAYING
	_tie_up(village)
	player.frozen = false
	player.camera.make_current()
	pause_menu.allowed = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.begin()
	hud.say(village.island.display_name, Hud.GOLD, 3.0)
	hud.explain("WASD to walk, Shift to run, Space to jump, E to use things.\nYour ship is right beside you.", 10.0)


## Puts the ship in its berth and you on the pier next to it.
func _tie_up(village: Village) -> void:
	moored_at = village
	home = village
	ship.place(village.berth(ship.type), village.berth_heading())
	ship.anchored = true
	player.go_ashore(village.arrival(ship.type), rad_to_deg(village.island.global_rotation.y))


## Fades out, does something, and fades back in.
func _behind_curtain(change: Callable) -> void:
	player.frozen = true
	var tween := create_tween()
	tween.tween_property(curtain, "modulate:a", 1.0, 0.35)
	tween.tween_callback(change)
	tween.tween_interval(0.15)
	tween.tween_property(curtain, "modulate:a", 0.0, 0.45)
	tween.parallel().tween_callback(func() -> void: player.frozen = false)


# --- Sailing --------------------------------------------------------------------------

func _sail(delta: float) -> void:
	_rock_cooldown -= delta
	_hint_cooldown -= delta
	var at_wheel := player.mode == Player.Mode.WHEEL and not player.frozen
	var sail_input := Input.get_axis("move_back", "move_forward") if at_wheel else 0.0
	var turn_input := Input.get_axis("move_left", "move_right") if at_wheel else 0.0
	if moored_at:
		if sail_input <= 0.0:
			return
		moored_at = null
		ship.anchored = false
		hud.explain("W lets the sails out, S rolls them up. A and D steer.\nE lets go of the wheel. Your crew holds the course.", 10.0)

	if not player.is_aboard():
		ship.anchored = true # man overboard! The crew stops the ship.
		sail_input = -1.0
	ship.wind_help = _edge_of_the_map()
	ship.steer(sail_input, turn_input, delta)
	var speed := ship.speed
	if world.keep_afloat(ship) and speed > 2.0:
		_hint("You've run aground.")
	var impact := world.bounce_off_rocks(ship)
	if impact > 1.0 and _rock_cooldown <= 0.0: # gentle scrapes are free
		_rock_cooldown = 1.0
		var damage := ceilf(impact * rock_damage)
		damage_ship(damage, clampf(impact / 8.0, 0.2, 1.2))
		hud.say("You hit a rock! -%d hull" % int(damage), Hud.BAD)
	flotsam.update(ship, ocean, delta)


func damage_ship(damage: float, jolt: float) -> void:
	ship.hull -= damage
	if player.is_aboard():
		player.shake(jolt)
		hud.flash()


## Returns how much the wind helps. Far from any island it stops you sailing further out.
func _edge_of_the_map() -> float:
	var out := Vector2(ship.position.x, ship.position.z)
	var past := (out.length() - World.EDGE) / 90.0
	if past <= 0.0:
		return 1.0
	var ahead := Vector2(ship.forward().x, ship.forward().z)
	if ahead.dot(out.normalized()) < 0.0:
		return 1.0
	_hint("The wind turns against you. There's nothing but open sea out here.")
	return clampf(1.0 - past, 0.0, 1.0)


func _hint(text: String) -> void:
	if _hint_cooldown <= 0.0:
		_hint_cooldown = 6.0
		hud.say(text, Hud.PLAIN, 2.5)


func _go_down() -> void:
	state = State.SINKING
	hud.hide()
	pause_menu.allowed = false
	menu_camera.make_current()
	_orbit = ship.heading + 2.4
	await get_tree().create_timer(SINKING_SECONDS).timeout
	open_spawn_menu("Your ship went down, but the sea spat you out. The shipwrights have patched her up.")


## Slowly moves the outside camera around the ship.
func _circle_ship(delta: float) -> void:
	_orbit += delta * 0.05
	var away := ship.type.length * 1.5 + 14.0
	var target := Vector3(ship.position.x, ship.type.mast_height * 0.4, ship.position.z)
	menu_camera.position = target + Vector3(sin(_orbit) * away, ship.type.length * 0.22, cos(_orbit) * away)
	menu_camera.look_at(target)
	# Leave room for the menu on the left.
	menu_camera.h_offset = -away * 0.24 if state == State.CHOOSING else 0.0


# --- Pressing E -----------------------------------------------------------------------

func _update_action(delta: float) -> void:
	_action = Callable()
	_hold_time = 0.0
	var text := ""
	if not player.frozen:
		match player.mode:
			Player.Mode.WHEEL: text = _wheel_action()
			Player.Mode.DECK: text = _deck_action()
			Player.Mode.FOOT: text = _foot_action()

	if _action.is_valid() and Input.is_action_pressed("use") and _hold_time > 0.0:
		_held += delta
	else:
		_held = 0.0
	hud.offer(text, _held / _hold_time if _hold_time > 0.0 else 0.0)
	if _action.is_valid():
		if _hold_time > 0.0 and _held >= _hold_time:
			_held = 0.0
			_action.call()
		elif _hold_time == 0.0 and Input.is_action_just_pressed("use"):
			_action.call()


func _wheel_action() -> String:
	_action = player.leave_wheel
	if moored_at:
		return ""
	for village in villages():
		var to := village.harbor() - ship.position
		if Vector2(to.x, to.z).length() < MOORING_RANGE:
			if ship.speed > MOORING_SPEED:
				if ship.velocity().dot(to) > 0.0:
					_hint("Slow down to moor at %s" % village.island.display_name)
				return ""
			_action = _moor.bind(village)
			return "Moor at %s" % village.island.display_name
	return ""


func _deck_action() -> String:
	var feet := ship.to_local(player.global_position)
	if feet.distance_to(ship.model.eye - Vector3.UP * Player.EYES) < 1.7:
		_action = func() -> void:
			ship.anchored = moored_at != null
			player.take_wheel()
		return "Take the wheel"
	if moored_at and feet.distance_to(ship.model.gangway) < 2.4:
		_action = func() -> void:
			player.go_ashore(moored_at.arrival(ship.type), rad_to_deg(moored_at.island.global_rotation.y))
		return "Go ashore"
	return ""


func _foot_action() -> String:
	if moored_at and player.global_position.distance_to(moored_at.arrival(ship.type)) < 3.2 and not player.swimming:
		_action = func() -> void: player.board(ship.model.gangway)
		return "Board your ship"
	if player.swimming:
		if ship.distance_to(player.position) < ship.type.beam * 0.5 + 3.5:
			_action = func() -> void: player.board(ship.to_local(player.position))
			return "Climb aboard"
		for village in villages():
			if village.is_on_pier(player.position, 2.5):
				_action = func() -> void:
					var spot := village.to_local(player.position)
					player.go_ashore(village.to_global(Vector3(0.0, Village.PIER_HEIGHT, minf(spot.z, village.pier_end - 1.0))), player.yaw)
				return "Climb onto the pier"
	var spot := _nearest_spot()
	if spot == null:
		return ""
	_action = spot.used.emit
	_hold_time = spot.hold
	return spot.prompt


## The closest thing you can use, favouring whatever you're looking at.
func _nearest_spot() -> Spot:
	var best: Spot = null
	var best_score := INF
	var eye := player.camera.global_position
	var look := player.look_direction()
	for spot: Spot in get_tree().get_nodes_in_group("spots"):
		var to := spot.global_position - player.global_position
		if not spot.enabled or to.length() > spot.reach or not spot.is_visible_in_tree():
			continue
		var score := to.length() - 1.5 * look.dot((spot.global_position - eye).normalized())
		if score < best_score:
			best_score = score
			best = spot
	return best


func _moor(village: Village) -> void:
	_behind_curtain(func() -> void:
		_tie_up(village)
		flotsam.clear()
		hud.say("Welcome to %s. Your ship is being patched up." % village.island.display_name, Hud.GOLD, 3.0))


## Lays the plank between the pier and the ship.
func _update_gangplank() -> void:
	gangplank.visible = moored_at != null
	if not moored_at:
		return
	var on_ship := ship.to_global(ship.model.gangway + Vector3(0.1, ShipModel.RAIL_HEIGHT + 0.04, 0.0))
	var on_pier := moored_at.arrival(ship.type)
	on_pier += (on_ship - on_pier).slide(Vector3.UP).normalized() * 1.2
	gangplank.position = (on_ship + on_pier) * 0.5
	gangplank.look_at(on_ship)
	gangplank.scale = Vector3(1.0, 1.0, on_ship.distance_to(on_pier))


# --- Menus ----------------------------------------------------------------------------

func _open_shipyard() -> void:
	player.frozen = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu_camera.make_current()
	_orbit = moored_at.berth_heading() + 0.7 if moored_at else 0.0
	hud.hide()
	pause_menu.allowed = false
	shipyard.open()


func _resume_walking() -> void:
	player.frozen = false
	player.camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show()
	pause_menu.allowed = true


func _on_design_changed(type: ShipType, paint: Color, cloth: Color) -> void:
	ship.refit(type, paint, cloth)
	if moored_at:
		ship.place(moored_at.berth(type), moored_at.berth_heading())
		ship.anchored = true


func _update_hud() -> void:
	hud.show_ship(ship, player.is_aboard())
	hud.show_gold(gold)
	var look := player.look_direction()
	var marks: Array[Dictionary] = []
	for village in villages():
		marks.append({"at": village.harbor(), "kind": Compass.Kind.VILLAGE, "label": village.island.display_name})
	if not player.is_aboard():
		marks.append({"at": ship.position, "kind": Compass.Kind.SHIP, "label": "Your ship"})
	hud.compass.point(player.global_position, rad_to_deg(atan2(look.x, -look.z)), marks)


func _on_loot_taken(loot: Loot) -> void:
	if loot.repair > 0.0:
		ship.hull = minf(ship.hull + loot.repair, ship.max_hull())
		hud.say("+%d hull" % int(loot.repair), Hud.GOOD)
	if loot.gold_max > 0:
		var found := randi_range(loot.gold_min, loot.gold_max)
		gold += found
		hud.say("+%d gold" % found, Hud.GOLD)
