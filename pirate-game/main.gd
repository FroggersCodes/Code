extends Node3D
## Runs the game: fit out your ship, sail, stay afloat as long as you can, sink, repeat.

enum State { SHIPYARD, SAILING, SUNK }

const SINKING_SECONDS := 2.5 # time to watch the ship go down before the results

@export_group("Difficulty")
## Hull lost every second when you set sail.
@export var leak_at_start := 0.8
## How much faster the leak gets with every minute you stay afloat.
@export var leak_per_minute := 0.7
## Minutes until the storm is at its worst.
@export var storm_minutes := 4.0
## Hull lost when you hit a rock, for every metre per second you were going.
@export var rock_damage := 2.2

var state := State.SHIPYARD
var time_alive := 0.0
var gold := 0
var best_time := 0.0
var save_file := "user://save.cfg"

var _orbit := 0.6

@onready var weather: Weather = $Weather
@onready var ocean: Ocean = $Ocean
@onready var ship: Ship = $Ship
@onready var spawner: Spawner = $Spawner
@onready var dock_camera: Camera3D = $DockCamera
@onready var hud: Hud = $UI/Hud
@onready var shipyard: Shipyard = $UI/Shipyard
@onready var game_over: GameOver = $UI/GameOver
@onready var pause_menu: PauseMenu = $UI/PauseMenu


func _ready() -> void:
	var save := ConfigFile.new()
	if save.load(save_file) == OK:
		best_time = save.get_value("records", "best_time", 0.0)

	shipyard.design_changed.connect(ship.customize)
	shipyard.launched.connect(set_sail)
	game_over.again_pressed.connect(set_sail)
	game_over.dock_pressed.connect(open_shipyard)
	pause_menu.dock_pressed.connect(open_shipyard)
	spawner.loot_taken.connect(_on_loot_taken)
	spawner.rock_hit.connect(_on_rock_hit)
	open_shipyard()


func _process(delta: float) -> void:
	delta = minf(delta, 0.1) # don't leap ahead after a stutter
	ocean.advance(delta)
	match state:
		State.SHIPYARD:
			_circle_ship(delta)
		State.SAILING:
			_sail(delta)
		State.SUNK:
			ship.sink(delta)
			_circle_ship(delta)
	ship.float_on(ocean, delta)
	ocean.follow(ship, delta)


func open_shipyard() -> void:
	state = State.SHIPYARD
	hud.hide()
	game_over.hide()
	pause_menu.allowed = false
	spawner.clear()
	ocean.show_rocks(spawner.rocks)
	ocean.clear_wake()
	weather.set_storm(0.0)
	ship.launch()
	ship.speed = 0.0
	ship.sails = 1.0
	dock_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	shipyard.open(best_time)


func set_sail() -> void:
	state = State.SAILING
	time_alive = 0.0
	gold = 0
	shipyard.hide()
	game_over.hide()
	weather.set_storm(0.0)
	ocean.clear_wake()
	ship.launch()
	spawner.restock(ship)
	ship.camera.look_ahead()
	ship.camera.make_current()
	hud.begin()
	pause_menu.allowed = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _sail(delta: float) -> void:
	var minute := int(time_alive / 60.0)
	time_alive += delta
	var storm := clampf(time_alive / (storm_minutes * 60.0), 0.0, 1.0)
	weather.set_storm(storm)
	ship.steer(Input.get_axis("sails_up", "sails_down"), Input.get_axis("steer_left", "steer_right"), delta)
	spawner.update(ship, ocean, storm, delta)

	ship.hull -= (leak_at_start + leak_per_minute * time_alive / 60.0) * delta
	if int(time_alive / 60.0) > minute:
		hud.say("The storm is building. You're leaking faster.", Hud.BAD, 2.5)
	hud.show_status(ship, time_alive, gold)
	if ship.hull <= 0.0:
		_go_down()


func _go_down() -> void:
	state = State.SUNK
	hud.hide()
	pause_menu.allowed = false
	dock_camera.make_current()
	var is_record := time_alive > best_time
	if is_record:
		best_time = time_alive
		var save := ConfigFile.new()
		save.set_value("records", "best_time", best_time)
		save.save(save_file)
	await get_tree().create_timer(SINKING_SECONDS).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game_over.open(time_alive, gold, best_time, is_record)


## Slowly moves the outside camera around the ship.
func _circle_ship(delta: float) -> void:
	_orbit += delta * 0.12
	var away := ship.type.length * 1.15 + 9.0
	var target := Vector3(ship.position.x, ship.type.mast_height * 0.42, ship.position.z)
	dock_camera.position = target + Vector3(sin(_orbit) * away, ship.type.length * 0.16, cos(_orbit) * away)
	dock_camera.look_at(target)
	# Leave room for the menu on the left.
	dock_camera.h_offset = -away * 0.24 if state == State.SHIPYARD else 0.0


func _on_loot_taken(loot: Loot) -> void:
	if loot.repair > 0.0:
		ship.hull = minf(ship.hull + loot.repair, ship.type.max_hull)
		hud.say("+%d hull" % int(loot.repair), Hud.GOOD)
	if loot.gold_max > 0:
		var found := randi_range(loot.gold_min, loot.gold_max)
		gold += found
		hud.say("+%d gold" % found, Hud.GOLD)


func _on_rock_hit(_rock: Rock, impact_speed: float) -> void:
	var damage := ceilf(impact_speed * rock_damage)
	ship.hull -= damage
	ship.camera.shake(clampf(impact_speed / 8.0, 0.2, 1.2))
	hud.flash()
	hud.say("You hit a rock! -%d hull" % int(damage), Hud.BAD)
