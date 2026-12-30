extends SceneTree
## Plays the game by itself to catch bugs and check the difficulty. Run it with:
##   godot --headless --path . --fixed-fps 30 --script tests/playtest.gd
## Add "-- 0", "-- 1" or "-- 2" to test only the sloop, brig or galleon.

const ROUNDS := 3
const TOO_LONG := 900.0 # no round should last 15 minutes

var main: Node
var failures := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	main.save_file = "user://playtest.cfg" # leave the player's real best time alone
	root.add_child(main)
	await process_frame
	var only := OS.get_cmdline_user_args()
	for i in main.shipyard.ships.size():
		if only.is_empty() or int(only[0]) == i:
			await _test_ship(i)
	print("PLAYTEST ", "PASSED" if failures == 0 else "FAILED (%d problems)" % failures)
	quit(mini(failures, 1))


func _test_ship(index: int) -> void:
	main.open_shipyard()
	main.shipyard.get_node("%Ships").get_child(index).pressed.emit()
	var type: ShipType = main.ship.type
	print("--- ", type.display_name)
	_check(type == main.shipyard.ships[index], "picking a ship in the shipyard changes the ship")

	var idle := await _play_round(100 + index, false)
	print("  hands off: %s" % _describe(idle))
	_check(idle.time > 25.0 and idle.time < 180.0, "doing nothing sinks you, but not instantly")

	var total := 0.0
	for number in ROUNDS:
		var played := await _play_round(number + 1, true)
		print("  bot round %d: %s" % [number + 1, _describe(played)])
		_check(played.time < TOO_LONG, "every round ends")
		_check(played.gold > 0, "sailing into chests gives gold")
		_check(played.repairs > 0, "sailing into planks repairs the hull")
		_check(played.deck_washes < 0.03, "the sea stays off the deck (%.1f%% of the time)" % (played.deck_washes * 100.0))
		total += played.time
	_check(total / ROUNDS > idle.time * 1.3, "playing well lasts longer than doing nothing")
	await _test_ramming()
	await _test_pausing()


## Plays one round to the end and reports what happened.
func _play_round(random_seed: int, use_bot: bool) -> Dictionary:
	seed(random_seed)
	main.set_sail()
	_check(main.time_alive == 0.0 and main.gold == 0 and main.ship.hull == main.ship.type.max_hull, "a new round starts fresh")
	var result := {"time": 0.0, "gold": 0, "repairs": 0, "crashes": 0, "deck_washes": 0.0}
	var count_loot := func(loot: Loot) -> void: result.repairs += int(loot.repair > 0.0)
	var count_crash := func(_rock: Rock, _speed: float) -> void: result.crashes += 1
	main.spawner.loot_taken.connect(count_loot)
	main.spawner.rock_hit.connect(count_crash)
	var frames := 0
	var washes := 0
	while main.state == main.State.SAILING and main.time_alive < TOO_LONG:
		if use_bot:
			_steer_bot()
		await process_frame
		frames += 1
		washes += int(_water_on_deck())
	_release_keys()
	main.spawner.loot_taken.disconnect(count_loot)
	main.spawner.rock_hit.disconnect(count_crash)
	result.time = main.time_alive
	result.gold = main.gold
	result.deck_washes = float(washes) / maxi(frames, 1)
	for i in 100: # let the ship sink and the results appear
		await process_frame
	_check(main.game_over.visible, "the results appear after sinking")
	return result


## Sails straight at a rock, then checks you take damage and can get away again.
func _test_ramming() -> void:
	seed(5)
	main.set_sail()
	for rock: Rock in main.spawner.rocks.slice(1):
		main.spawner.rocks.erase(rock)
		rock.queue_free()
	var rock: Rock = main.spawner.rocks[0]
	rock.position = main.ship.position + main.ship.forward() * 40.0
	var before: float = main.ship.hull
	Input.action_press("sails_down")
	for i in 300:
		await process_frame
	_check(main.ship.hull < before - 10.0, "ramming a rock hurts")
	_check(main.ship.distance_to(rock.position) >= rock.radius, "you can't sail through a rock")
	Input.action_press("steer_right")
	main.ship.hull = main.ship.type.max_hull
	var furthest := 0.0
	for i in 300:
		await process_frame
		furthest = maxf(furthest, main.ship.distance_to(rock.position) - rock.radius)
	_release_keys()
	_check(furthest > 15.0, "you can steer away after hitting a rock")
	main.ship.hull = 0.0
	for i in 100:
		await process_frame


## Pauses by switching windows, resumes, then quits to the shipyard from the pause menu.
func _test_pausing() -> void:
	main.set_sail()
	await process_frame
	main.pause_menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(paused, "switching to another window pauses the game")
	var frozen: float = main.time_alive
	for i in 10:
		await process_frame
	_check(main.time_alive == frozen, "time stops while paused")
	main.pause_menu.get_node("%Resume").pressed.emit()
	await process_frame
	_check(not paused and main.time_alive > frozen, "Keep sailing carries on")
	main.pause_menu.pause()
	main.pause_menu.get_node("%Dock").pressed.emit()
	await process_frame
	_check(not paused and main.shipyard.visible and main.spawner.loot.is_empty(), "Back to shipyard works from the pause menu")
	main.pause_menu.pause()
	_check(not paused, "you can't pause in the shipyard")


## Heads for the best loot nearby and dodges rocks, using the same keys a player has.
func _steer_bot() -> void:
	var ship: Ship = main.ship
	var forward := ship.forward()
	var right := forward.cross(Vector3.UP)
	var hurt := ship.hull / ship.type.max_hull < 0.75
	var turn := 0.0
	var best := INF
	for loot: Loot in main.spawner.loot:
		var to := Vector3(loot.position.x - ship.position.x, 0.0, loot.position.z - ship.position.z)
		var angle := forward.signed_angle_to(to, Vector3.DOWN) # positive is to the right
		var cost := to.length() + absf(angle) * 30.0 + (120.0 if hurt and loot.repair <= 0.0 else 0.0)
		if cost < best:
			best = cost
			turn = clampf(angle * 3.0, -1.0, 1.0)
	for rock: Rock in main.spawner.rocks:
		var to := rock.position - ship.position
		var ahead := to.dot(forward)
		var side := to.dot(right)
		if ahead > -5.0 and ahead < 40.0 and absf(side) < rock.radius + ship.type.beam * 0.5 + 4.0:
			turn = -1.0 if side > 0.0 else 1.0
	_hold("steer_right", turn > 0.15)
	_hold("steer_left", turn < -0.15)
	_hold("sails_down", true)


func _water_on_deck() -> bool:
	var ship: Ship = main.ship
	for along: float in [-0.3, 0.0, 0.3]:
		var deck: Vector3 = ship.to_global(Vector3(0.0, ship.type.deck_height, -ship.type.length * along))
		if main.ocean.height_at(deck) > deck.y:
			return true
	return false


func _hold(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_keys() -> void:
	for action: String in ["sails_down", "sails_up", "steer_left", "steer_right"]:
		Input.action_release(action)


func _describe(result: Dictionary) -> String:
	return "lasted %s, %d gold, %d repairs, %d crashes" % [Hud.clock(result.time), result.gold, result.repairs, result.crashes]


func _check(passed: bool, what: String) -> void:
	if not passed:
		failures += 1
		print("  FAILED: ", what)
