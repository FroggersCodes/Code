extends SceneTree
## Plays the game by itself to catch bugs. Run it from the project folder with:
##   godot --headless --path . --fixed-fps 30 --script tests/playtest.gd
## Add the name of one test, like "-- voyage", to run only that one.

const TESTS: Array[String] = ["villages", "voyage"]

var main: Node
var failures := 0


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for test in TESTS:
		if only.is_empty() or test in only:
			print("--- ", test)
			await _start(test)
			await call(test)
			_release_keys()
			main.free()
	print("PLAYTEST ", "PASSED" if failures == 0 else "FAILED (%d problems)" % failures)
	quit(mini(failures, 1))


func _start(test: String) -> void:
	seed(test.hash())
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame


# --- Tests ----------------------------------------------------------------------------

## Spawns at every village, walks to the shops and back, and boards the ship.
func villages() -> void:
	for village: Village in main.villages():
		var place := village.island.display_name
		main.open_spawn_menu()
		main.spawn_menu.spawned.emit(village)
		await _wait(5)
		_check(main.player.mode == Player.Mode.FOOT and village.is_on_pier(main.player.position, 0.0), "you spawn on the pier at %s" % place)
		_check(main.player.position.y > 1.4, "you stand on the pier, not under it")
		for stop: Vector3 in [Vector3(0.0, 0.0, village.pier_start - 3.0), village.trader_spot * Vector3(0, 0, 2.4),
				village.map_spot * Vector3(0, 0, 2.4), village.center + Vector3(0, 0, 4.0), village.shipwright_spot * Vector3(0, 0, 2.0)]:
			var arrived := await _walk_to(village.to_global(stop), 40.0)
			_check(arrived, "you can walk to every shop at %s (%s)" % [place, stop.round()])
		_check(await _press_for("Talk to the shipwright"), "the shipwright at %s offers to talk" % place)
		_check(main.shipyard.visible and main.player.frozen, "talking to the shipwright opens the shipyard")
		main.shipyard.get_node("%Done").pressed.emit()
		await _wait(2)
		await _walk_to(village.to_global(Vector3(0.0, 0.0, village.pier_start - 3.0)), 40.0)
		_check(await _walk_to(village.arrival(main.ship.type), 40.0), "you can walk back to the ship at %s" % place)
		_check(await _press_for("Board your ship"), "you can board at %s" % place)
		_check(main.player.mode == Player.Mode.DECK, "boarding puts you on deck")
		_check(await _walk_to_wheel(), "you can walk to the wheel")
		_check(await _press_for("Take the wheel"), "you can take the wheel")
		_check(main.player.mode == Player.Mode.WHEEL and main.moored_at == village, "you're at the wheel, still tied up")


## Sails from one village to another island, swims ashore, comes back and moors somewhere else.
func voyage() -> void:
	var home: Village = main.villages()[0]
	main.spawn_menu.spawned.emit(home)
	await _wait(5)
	await _get_to_wheel()
	var key: Island = main.world.island_named("Parrot Key")
	_check(await _sail_to(key.position, key.radius + 75.0, 150.0), "you can sail to an island")
	_check(main.moored_at == null, "setting sail unties the ship")
	_hold("move_back", true)
	await _wait(150)
	_hold("move_back", false)
	_tap("use")
	await _wait(2)
	_check(main.player.mode == Player.Mode.DECK, "E lets go of the wheel")
	# Run at the rail and jump over it, on the side facing the island.
	_face(key.position)
	_hold("run", true)
	_hold("move_forward", true)
	for i in 240:
		if main.player.mode == Player.Mode.FOOT:
			break
		if i % 15 == 14:
			_tap("jump")
		await process_frame
	_check(main.player.mode == Player.Mode.FOOT, "you can jump overboard")
	for i in 120:
		if not main.player.swimming:
			await process_frame
	_check(main.player.swimming, "you swim when you fall in")
	_check(await _walk_to(key.on_ground(0.0, 0.0) + key.position, 90.0, 25.0), "you can swim ashore and walk inland")
	_check(not main.player.swimming and main.player.position.y > 0.5, "you're standing on dry land")
	_check(main.ship.speed < 0.2, "the crew stops the ship when you leave it")
	_check(await _walk_to(main.ship.position, 90.0, main.ship.type.beam * 0.5 + 2.5), "you can swim back to the ship")
	_check(await _press_for("Climb aboard"), "you can climb back aboard")
	_check(await _walk_to_wheel(), "you can get back to the wheel")
	await _press_for("Take the wheel")
	var other: Village = main.villages()[1]
	_check(await _sail_to(other.harbor(), 35.0, 200.0), "you can sail to another village")
	_hold("move_back", true)
	_check(await _press_for("Moor at", 12.0), "you can moor there")
	_release_keys()
	await _wait(40)
	_check(main.moored_at == other and main.player.mode == Player.Mode.FOOT, "mooring puts you on the pier")


# --- Playing with the real keys -------------------------------------------------------

func _get_to_wheel() -> void:
	await _press_for("Board your ship")
	await _walk_to_wheel()
	await _press_for("Take the wheel")


func _walk_to_wheel() -> bool:
	var model: ShipModel = main.ship.model
	var stairs: Rect2 = model._stairs()
	var foot := Vector3(stairs.get_center().x, 0.0, stairs.position.y - 0.7)
	var top := Vector3(stairs.get_center().x, 0.0, stairs.end.y + 0.8)
	for stop: Vector3 in [foot, top, model.eye + Vector3(-0.2, 0.0, 0.4)]:
		if not await _walk_to_moving(func() -> Vector3: return main.ship.to_global(stop), 20.0, 0.6):
			return false
	return true


## Holds W and looks where it's going. Returns false if it doesn't get there.
func _walk_to(goal: Vector3, seconds: float, close := 1.2) -> bool:
	return await _walk_to_moving(func() -> Vector3: return goal, seconds, close)


func _walk_to_moving(goal: Callable, seconds: float, close: float) -> bool:
	_hold("move_forward", true)
	var stuck := 0
	var last: Vector3 = main.player.global_position
	for i in int(seconds * 30.0):
		var to: Vector3 = goal.call() - main.player.global_position
		if Vector2(to.x, to.z).length() < close:
			_hold("move_forward", false)
			return true
		_face(goal.call())
		_hold("run", Vector2(to.x, to.z).length() > 6.0)
		if i % 30 == 29: # step around whatever is in the way
			stuck = stuck + 1 if last.distance_to(main.player.global_position) < 0.8 else 0
			_hold("move_right", stuck % 4 in [1, 2])
			_hold("move_left", stuck % 4 == 3)
			last = main.player.global_position
		await process_frame
	_release_keys()
	return false


func _face(goal: Vector3) -> void:
	var to: Vector3 = goal - main.player.global_position
	main.player.yaw = rad_to_deg(atan2(-to.x, -to.z)) - (rad_to_deg(main.ship.heading) if main.player.is_aboard() else 0.0)


## Steers for a place at full sail, going around islands and rocks.
func _sail_to(goal: Vector3, close: float, seconds: float) -> bool:
	_hold("move_forward", true)
	for i in int(seconds * 30.0):
		var ship: Ship = main.ship
		if World.flat_distance(ship.position, goal) < close:
			_release_keys()
			return true
		_steer(_way_around(goal))
		await process_frame
	_release_keys()
	return false


func _way_around(goal: Vector3) -> Vector3:
	var ship: Ship = main.ship
	var to := goal - ship.position
	to.y = 0.0
	var ahead := to.normalized()
	for thing: Node3D in main.world.islands + main.world.rocks:
		var size: float = thing.radius * 1.35 + 24.0 if thing is Island else thing.radius + 9.0
		var from_ship: Vector3 = thing.position - ship.position
		var along := from_ship.dot(ahead)
		if along < 0.0 or along > minf(to.length(), 60.0 + size) or World.flat_distance(goal, thing.position) < size:
			continue
		var side: Vector3 = ahead * along - from_ship
		side.y = 0.0
		if side.length() < size:
			return thing.position + (side.normalized() if side.length() > 0.1 else ahead.cross(Vector3.UP)) * (size + 6.0)
	return goal


func _steer(goal: Vector3) -> void:
	var ship: Ship = main.ship
	var angle := ship.forward().signed_angle_to(goal - ship.position, Vector3.DOWN) # positive is to the right
	_hold("move_right", angle > 0.08)
	_hold("move_left", angle < -0.08)


## Waits for the screen to offer something, then presses E.
func _press_for(offer: String, seconds := 2.0) -> bool:
	for i in int(seconds * 30.0):
		if main.hud.get_node("%OfferText").text.begins_with(offer):
			_tap("use")
			await _wait(3)
			return true
		await process_frame
	return false


func _tap(action: String) -> void:
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)


func _hold(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_keys() -> void:
	for action: String in ["move_forward", "move_back", "move_left", "move_right", "jump", "run", "use", "fire"]:
		Input.action_release(action)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _check(passed: bool, what: String) -> void:
	if not passed:
		failures += 1
		print("  FAILED: ", what)
