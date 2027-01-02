extends SceneTree
## Plays the game by itself to catch bugs. Run it from the project folder with:
##   godot --headless --path . --fixed-fps 30 --script tests/playtest.gd
## Add the name of one test, like "-- voyage", to run only that one.

## A number at the end is passed on to the test, so "village_2" visits the third village.
const TESTS: Array[String] = ["spawning", "village_0", "village_1", "village_2", "village_3", "people_0", "people_1", "people_2", "people_3",
		"voyage", "trading", "gear", "forging", "supplies", "gathering", "treasure", "carrying", "boarding", "ladders", "guardians", "sights", "battle", "gunning", "patching", "crew", "sinking", "rescue", "weather", "wildlife", "words", "voices", "journal", "story", "quest", "totems", "sunken", "scroll", "dungeon", "court", "drifting", "beasts", "opening_0", "opening_1", "opening_2", "opening_3", "doorman"]

const CREW: Array[String] = ["mags", "cobb", "tobias", "sal", "edda"] # most tests don't start with an empty ship

var main: Node
var failures := 0
var heard: Dictionary[String, int] = {} # how many times each sound has played
var alarm := Alarm.new()


## Counts the errors in the game's own code. Without this a test that stops halfway would pass.
class Alarm:
	extends Logger
	var errors := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, why: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if why.begins_with("Unable to send packet on channel"):
			return # Godot was passing something on to a friend at the very moment they left
		if type != ERROR_TYPE_WARNING:
			errors += 1


func _initialize() -> void:
	OS.add_logger(alarm)
	var only := OS.get_cmdline_user_args()
	for test in TESTS:
		if only.is_empty() or test in only:
			print("--- ", test)
			await _start(test)
			var number := test.right(1)
			if number.is_valid_int():
				await call(test.trim_suffix("_" + number), int(number))
			else:
				await call(test)
			_release_keys()
			main.free()
	for i in 4: # let the last sounds stop, or Godot complains they're still in use
		await process_frame
		OS.delay_msec(40)
	_sum_up()


func _sum_up() -> void:
	_check(alarm.errors == 0, "nothing in the game's code went wrong (%d errors, see above)" % alarm.errors)
	print("PLAYTEST ", "PASSED" if failures == 0 else "FAILED (%d problems)" % failures)
	quit(mini(failures, 1))


## Starts a new game. It's saved somewhere else, so your own save is safe.
func _start(test: String, keep_save := false) -> void:
	seed(test.hash())
	main = load("res://main.tscn").instantiate()
	main.save_file = "user://playtest_%s.tres" % test
	if not keep_save and FileAccess.file_exists(main.save_file):
		DirAccess.remove_absolute(main.save_file)
	root.add_child(main)
	await process_frame
	main.graphics.has_warned = true # tests don't run at normal speed
	main.captain.has_journal = true # it would stop the game at the start of every test
	if not keep_save:
		main.captain.lesson = "" # and so would Mags
		main.captain.crew.assign(CREW)
		main._refit()
		main.quests.catch_up()
	heard.clear()
	main.sounds.child_entered_tree.connect(func(sound: Node) -> void:
		var title: String = sound.stream.resource_path.get_file().get_basename()
		heard[title] = heard.get(title, 0) + 1)


# --- Tests ----------------------------------------------------------------------------

## Starts the game over and over to see where you end up.
func spawning() -> void:
	var seen := {}
	for i in 40:
		var last: String = main.captain.home
		main.open_spawn_menu()
		var place: String = main.spawn_menu.village.island.display_name
		_check(place != last, "you never start at the same village twice in a row")
		seen[place] = true
		main.captain.home = place
	_check(seen.size() == 4 and main.villages().size() == 4, "you can start at any of the 4 villages")
	main.spawn_menu._go.pressed.emit()
	await _wait(5)
	_check(main.state == main.State.PLAYING and main.moored_at == main.spawn_menu.village, "the button takes you ashore")


## Walks to every shop, door and favourite spot in a village, then back to the ship.
func village(number: int) -> void:
	var here: Village = main.villages()[number]
	main.spawn_menu.spawned.emit(here)
	await _wait(5)
	print("  ", here.island.display_name)
	_check(main.player.mode == Player.Mode.FOOT and here.is_on_pier(main.player.position, 0.0), "you spawn on the pier")
	_check(main.player.position.y > 1.4, "you stand on the pier, not under it")
	_check(here.path_problems().is_empty(), "the paths are fine: %s" % ", ".join(here.path_problems()))
	for shop: Transform3D in [here.smith_spot, here.trader_spot, here.map_spot]:
		_check(await _go_to(here, shop * Vector3(0, 0, 2.3)), "you can walk to the shop at %s" % shop.origin.round())
	for i in range(0, here.stops.size(), 2):
		_check(await _go_to(here, here.stops[i]), "you can walk to %s" % here.stops[i].round())
	for door in here.doors:
		_check(await _go_to(here, door), "you can walk to the door at %s" % door.round())
	_check(await _go_to(here, here.shipwright_spot * Vector3(0, 0, 2.0)), "you can walk to the shipwright")
	_check(await _press_for("Talk to the shipwright"), "the shipwright offers to talk")
	_check(main.shipyard.visible and main.player.frozen, "talking to the shipwright opens the shipyard")
	main.shipyard.leave()
	await _wait(2)
	_check(await _go_to(here, here.to_local(here.arrival(main.ship.type))), "you can walk back to the ship")
	_check(await _walk_aboard(), "you can walk up the gangplank")
	_check(main.player.mode == Player.Mode.DECK, "which puts you on deck")
	_check(await _walk_to_wheel(), "you can walk to the wheel")
	_check(await _press_for("Take the wheel"), "you can take the wheel")
	_check(main.player.mode == Player.Mode.WHEEL and main.moored_at == here, "you're at the wheel, still tied up")
	_check_heard(["bell", "step_wood", "hammer"])


## Getting on and off a ship: over the gangplank, up and down the ladders, and over the rail. You never jump from one
## place to another, whatever you do.
func boarding() -> void:
	var player: Player = main.player
	var home: Village = main.villages()[0]
	main.spawn_menu.spawned.emit(home)
	await _wait(5)
	var times := player.arrivals
	var watch := Watch.new(main)
	_check(main.gangplank.visible and main.ship.plank_side != 0.0, "the gangplank's out")
	_check(await _walk_aboard(), "you can walk up the gangplank")
	_check(await _walk_ashore() and home.is_on_pier(player.position, 0.0), "and back down it")
	_check(await _walk_aboard(), "and up again")
	watch.check(self, 0.45, "walking over the gangplank")
	# Off the rail and onto the pier.
	var ship: Ship = main.ship
	var side := signf(ship.gangway().x)
	await _walk_to_moving(func() -> Vector3: return ship.to_global(Vector3(-side, 0.0, ship.gangway().z - 1.6)), 10.0, 0.4)
	_face(ship.to_global(Vector3(side * 9.0, 0.0, ship.gangway().z - 1.6)))
	watch = Watch.new(main)
	_hold("move_forward", true)
	_hold("run", true)
	await _wait(8)
	_tap("jump")
	await _until(func() -> bool: return player.mode == Player.Mode.FOOT, 3.0)
	await _wait(2)
	_check(await _until(func() -> bool: return player.is_on_floor(), 3.0) and home.is_on_pier(player.position, 0.0), "you can jump from the rail to the pier")
	_release_keys()
	watch.check(self, 0.5, "jumping to the pier")
	await _walk_aboard()

	for kind: String in ["sloop", "brig", "galleon"]:
		ship.refit(load("res://ship/%s.tres" % kind), ship.hull_color, ship.sail_color)
		main.moored_at = null
		ship.place(Vector3(-250.0, 0.0, -20.0), 0.6)
		ship.anchored = true
		await _wait(3)
		_check(ship.plank_side == 0.0 and not main.gangplank.visible, "there's no gangplank at sea")
		for way: float in [1.0, -1.0]:
			var which := "%s, %s" % [kind, "right" if way > 0.0 else "left"]
			player.board(Vector3(0.0, 0.0, ship.gangway().z))
			await _wait(4)
			var gap := ship.model.gangway * Vector3(way, 1.0, 1.0)
			_face(ship.to_global(gap + Vector3(way * 3.0, 0.0, 0.0)))
			_hold("move_forward", true)
			await _wait(45)
			_check(player.mode == Player.Mode.DECK, "%s: the rail stops you walking off" % which)
			_hold("move_forward", false)
			watch = Watch.new(main)
			player.pitch = -25.0
			_hold("move_forward", true)
			_tap("jump")
			_check(await _until(func() -> bool: return player.mode == Player.Mode.FOOT, 2.0), "%s: you can jump over it" % which)
			_check(await _until(func() -> bool: return player.swimming, 3.0), "%s: and you land in the water" % which)
			_check(await _until(func() -> bool: return main.murk.visible, 1.0), "%s: which you go under" % which)
			_check(absf(player.pitch + 25.0) < 0.1, "%s: still looking the same way" % which)
			_check(await _until(func() -> bool: return not main.murk.visible, 3.0), "%s: and come up again" % which)
			_hold("move_forward", false)
			watch.check(self, 0.55, "%s: jumping overboard" % which)
			watch = Watch.new(main)
			_check(await _climb_aboard(), "%s: you can climb the ladder" % which)
			watch.check(self, 0.45, "%s: climbing aboard" % which)
			_check(ship.to_local(player.global_position).x * way > 0.0, "%s: on the same side" % which)
			_face(ship.to_global(gap + Vector3(way * 3.0, 0.0, 0.0)))
			watch = Watch.new(main)
			_check(await _press_for("Climb down the ladder"), "%s: you can climb down it as well" % which)
			_hold("move_back", true)
			_check(await _until(func() -> bool: return player.swimming, 4.0), "%s: into the water" % which)
			_hold("move_back", false)
			watch.check(self, 0.45, "%s: climbing down" % which)

	# On the rail.
	ship.refit(load("res://ship/brig.tres"), ship.hull_color, ship.sail_color)
	await _wait(2)
	player.board(Vector3(0.0, 0.0, ship.gangway().z - 1.4))
	await _wait(3)
	_face(ship.to_global(Vector3(9.0, 0.0, ship.gangway().z - 1.4)))
	_hold("move_forward", true)
	await _wait(40)
	_tap("jump")
	_check(await _until(func() -> bool: return ship.to_local(player.global_position).x > ship.model.gangway.x - 0.45, 1.0), "you can get up onto the rail")
	_hold("move_forward", false)
	await _wait(25)
	var high := ship.to_local(player.global_position).y - ship.model.gangway.y
	_check(player.mode == Player.Mode.DECK and absf(high - ShipModel.RAIL_HEIGHT) < 0.1, "and stand on it, %.2f m up" % high)
	_hold("move_back", true)
	await _wait(25)
	_hold("move_back", false)
	_check(absf(ship.to_local(player.global_position).y - ship.model.gangway.y) < 0.1, "and get back down")

	# The ladder comes along when she's moving.
	var ladder: Ladder = ship.model.ladders[1]
	player.go_ashore(ladder.to_global(Vector3(0.0, -1.3, 1.0)), 0.0)
	await _wait(3)
	player.take_hold(ladder)
	ship.anchored = false
	ship.sails = 1.0
	ship.speed = 8.0
	watch = Watch.new(main)
	await _wait(40)
	_check(player.mode == Player.Mode.CLIMB and player.ladder == ladder and ladder.to_local(player.global_position).length() < 2.0, "you hang on while she's sailing")
	_tap("jump")
	await _wait(3)
	_check(player.mode == Player.Mode.FOOT, "and Space lets go")
	_check(player.velocity.length() > 2.0, "with a push")
	# Get in her way.
	player.go_ashore(ship.position + ship.forward() * 30.0 + Vector3.DOWN, 0.0)
	ship.speed = 8.0
	var deepest := 0.0
	for i in 150:
		ship.anchored = false
		ship.speed = 8.0
		ship.sails = 1.0
		await process_frame
		deepest = maxf(deepest, ship.model.push_out(ship.to_local(player.global_position), Player.BODY).length())
	_check(deepest < 0.6, "she pushes you aside instead of sailing through you (%.2f m)" % deepest)
	_check(player.arrivals == times + 9, "nothing here put you straight somewhere else (%d)" % (player.arrivals - times))
	_check_heard(["splash", "step_wood"])


## Every ladder on every pier.
func ladders() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	for town: Village in main.villages():
		var count := 0
		for ladder: Ladder in get_nodes_in_group("ladders"):
			if ladder.vessel or not town.island.is_ancestor_of(ladder):
				continue
			count += 1
			var start := ladder.to_global(Vector3(0.0, 0.0, 2.6))
			start.y = maxf(-1.3, town.island.height_at(start) + 0.1)
			main.player.go_ashore(start, 0.0)
			await _wait(8)
			if not main.player.swimming:
				print("  %s: you can stand next to the ladder at %s" % [town.island.display_name, town.to_local(ladder.global_position).round()])
			_check(await _climb(ladder, 10.0) and town.is_on_pier(main.player.position, 0.0) and absf(main.player.position.y - ladder.global_position.y - ladder.tall) < 0.25,
					"%s: you can climb the ladder at %s" % [town.island.display_name, town.to_local(ladder.global_position).round()])
			var is_free := false
			for way: Vector3 in [Vector3(0.0, 0.0, -0.9), Vector3(1.6, 0.0, 0.0), Vector3(-1.6, 0.0, 0.0)]: # there could be a wall in front of you
				is_free = is_free or await _walk_to(ladder.to_global(ladder.landing + way), 2.0, 0.5)
			_check(is_free and town.is_on_pier(main.player.position, 0.0), "and walk away from it")
		_check(count >= 5, "%s has %d ladders" % [town.island.display_name, count])


## Keeps an eye on your eyes: how far they move from one frame to the next, next to the ship if you're on one.
class Watch:
	var _main: Node
	var _last := Vector3.INF
	var _last_aboard := Vector3.ZERO
	var _last_ship: Ship
	var _most := 0.0
	var _when := ""

	func _init(main: Node) -> void:
		_main = main
		main.get_tree().process_frame.connect(_look)

	func _look() -> void:
		var player: Player = _main.player
		var eye := player.camera.global_position
		var vessel := player.ship if player.is_aboard() else null
		if _last != Vector3.INF:
			# On a ship it's next to the ship, which could be moving as well.
			var before := vessel.to_global(_last_aboard) if vessel and vessel == _last_ship else _last
			if eye.distance_to(before) > _most:
				_most = eye.distance_to(before)
				_when = "%s, %s to %s" % [Player.Mode.keys()[player.mode], before.snappedf(0.01), eye.snappedf(0.01)]
		_last = eye
		_last_aboard = vessel.to_local(eye) if vessel else eye
		_last_ship = vessel

	func check(test: Object, limit: float, what: String) -> void:
		_main.get_tree().process_frame.disconnect(_look)
		test._check(_most < limit, "%s is smooth (your eyes never move more than %.2f m at once: %s)" % [what, _most, _when])


## Sails from one village to another island, swims ashore, comes back and moors somewhere else.
func voyage() -> void:
	var home: Village = main.villages()[0]
	main.spawn_menu.spawned.emit(home)
	await _wait(5)
	await _get_to_wheel()
	var key: Island = main.world.island_named("Parrot Key")
	_check(await _sail_to(key.position, key.radius + 105.0, 150.0), "you can sail to an island")
	_check(main.moored_at == null, "setting sail unties the ship")
	var crackle: AudioStreamPlayer3D = main.ship._fire.find_children("*", "AudioStreamPlayer3D", true, false)[0]
	_check(crackle.stream_paused, "a healthy ship doesn't crackle")
	main.ship.hull = main.ship.max_hull() * 0.2
	await _wait(3)
	_check(not crackle.stream_paused, "a burning one does")
	main.ship.hull = main.ship.max_hull()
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
	_check(await _climb_aboard(), "you can climb back aboard")
	_check(await _walk_to_wheel(), "you can get back to the wheel")
	await _press_for("Take the wheel")
	var other: Village = main.villages()[1]
	_check(await _sail_to(other.harbor(), 35.0, 200.0), "you can sail to another village")
	_hold("move_back", true)
	_check(await _press_for("Moor at", 12.0), "you can moor there")
	_release_keys()
	await _wait(40)
	_check(main.moored_at == other and main.player.mode == Player.Mode.DECK, "you're still on deck when you've moored")
	_check(await _walk_ashore() and other.is_on_pier(main.player.position, 0.0), "and you can walk down the gangplank")
	_check_heard(["sails", "splash", "creak", "step_water"])

	main.pause_menu.pause()
	var slider: HSlider = main.pause_menu.get_node("%Sound")
	var yours := slider.value # put back afterwards, because this is your real setting
	var samples: int = heard.get("coins", 0)
	slider.value = 40.0 if yours != 40.0 else 50.0
	await _wait(3)
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(0), (slider.value / 100.0) ** 2.0), "the slider changes the volume")
	_check(heard.get("coins", 0) == samples + 1, "you hear how loud it is while paused")
	slider.value = yours
	var levels: Array = ["%Low", "%Medium", "%High"].map(main.pause_menu.get_node)
	var your_level: int = main.graphics.level
	levels[0].pressed.emit()
	_check(not main.graphics.sun.shadow_enabled and root.scaling_3d_scale < 1.0, "low graphics draw less")
	levels[2].pressed.emit()
	_check(main.graphics.sun.shadow_enabled and root.scaling_3d_scale == 1.0, "and high graphics draw it all again")
	levels[your_level].pressed.emit()
	main.pause_menu.resume()


## Sells cargo, deals in scrolls and upgrades the ship, then checks it was all saved.
func trading() -> void:
	var town: Village = main.villages()[0]
	main.spawn_menu.spawned.emit(town)
	await _wait(5)
	var captain: Captain = main.captain
	_check(captain.gold == 30 and captain.scrolls.is_empty(), "you start with 30 gold and no scrolls")
	var rum: Good = load("res://loot/goods/rum.tres")
	var silk: Good = load("res://loot/goods/silk.tres")
	for i in captain.hold_size():
		_check(captain.stow(silk if i < 2 else rum), "there's room in the hold")
	_check(not captain.stow(rum), "the hold can fill up")
	await _go_to(town, town.trader_spot * Vector3(0, 0, 2.3))
	_check(await _press_for("Talk to the trader"), "you can talk to the trader")
	_check(town.price_of(silk) == 39 and town.price_of(rum) == 12, "Saltwick pays extra for silk")
	main.market.get_node("%SellAll").pressed.emit()
	_check(captain.gold == 30 + 2 * 39 + 6 * 12 and captain.cargo.is_empty(), "selling everything pays the right amount (%d)" % captain.gold)
	captain.shelve(Prize.chest(137))
	captain.shelve(Prize.make(Wares.RUBY, -1, 7))
	captain.pocket(Prize.make(Wares.PEARL, -1, 2))
	_check(captain.shelves.size() == 3 and captain.shelf_room() == 3, "seven rubies need two dishes")
	main.market.refresh()
	var rows: Container = main.market.get_node("%Goods")
	_check(rows.get_child_count() == 3, "the trader wants to see your treasure")
	var before := captain.gold
	rows.get_child(2).get_children().filter(func(each: Node) -> bool: return each is Button)[0].pressed.emit()
	_check(captain.gold == before + Wares.RUBY.value and captain.shelves.size() == 3 and captain.shelves[2].count == 1, "you can sell one ruby")
	main.moored_at = main.villages()[1]
	main._open_market(town)
	_check(rows.get_child_count() == 1, "without your ship there, you can only sell what you've got on you")
	main.moored_at = town
	main._open_market(town)
	main.market.get_node("%SellAll").pressed.emit()
	_check(captain.gold == before + 137 + 7 * Wares.RUBY.value + 2 * Wares.PEARL.value and captain.shelves.is_empty() and captain.satchel.is_empty(), "or you can sell it all")
	main.market.leave()

	await _go_to(town, town.map_spot * Vector3(0, 0, 2.3))
	_check(await _press_for("Talk to the map seller"), "you can talk to the map seller")
	var buy: Button = main.map_shop.get_node("%Buy")
	var gold := captain.gold
	for i in 3:
		buy.pressed.emit()
	_check(captain.gold == gold - 45 and captain.scrolls.size() == 3, "scrolls cost 15 gold each")
	_check(buy.disabled, "you can't carry more than 3 scrolls")
	var places := {}
	for scroll in captain.scrolls:
		places[scroll.island] = true
	_check(places.size() == 3, "every scroll leads to a different island")
	main.map_shop._sell(captain.scrolls[0])
	_check(captain.gold == gold - 40 and captain.scrolls.size() == 2 and not buy.disabled, "a scroll sells back for 5 gold")
	main.map_shop.leave()
	await _wait(3)
	_press_key("map")
	await _wait(4)
	_check(main.map_screen.visible and paused, "M opens the map")
	_press_key("map")
	await _wait(4)
	_check(not main.map_screen.visible and not paused, "M closes it again")

	captain.gold = 1000
	await _go_to(town, town.shipwright_spot * Vector3(0, 0, 2.0))
	await _press_for("Talk to the shipwright")
	var brig: ShipType = load("res://ship/brig.tres")
	main.shipyard._take_ship(brig)
	main.shipyard._upgrade("hull")
	main.shipyard._upgrade("hold")
	_check(captain.gold == 1000 - 500 - 75 - 75, "ships and upgrades cost what they say")
	_check(main.ship.type == brig and is_equal_approx(main.ship.max_hull(), 125.0) and captain.hold_size() == 18, "they change your ship")
	main.shipyard.leave()

	captain.scrolls[0].spot = Vector3(500, 0, 0) # as if someone had changed the islands since
	captain.scrolls[1].island = "Atlantis"
	main._save()
	main.free()
	await _start("trading", true)
	captain = main.captain
	_check(captain.gold == 350 and captain.ship == brig and captain.upgrades.hull == 1 and captain.scrolls.size() == 2, "everything is there when you come back")
	for scroll in captain.scrolls:
		var island: Island = main.world.island_named(scroll.island)
		_check(island != null and island.ground(scroll.spot.x, scroll.spot.z) > 0.9, "a scroll that led nowhere leads to %s now" % scroll.island)


## Chooses things from the wheel, buys some from the smith, then swings and shoots them.
func gear() -> void:
	var town: Village = main.villages()[0]
	main.spawn_menu.spawned.emit(town)
	await _wait(5)
	var captain: Captain = main.captain
	var hands: Hands = main.player.hands
	_check(captain.gear.size() == 3 and captain.in_hand == null and not hands.visible, "you start with three things and empty hands")
	var yaw: float = main.player.yaw
	await _choose(0)
	_check(captain.in_hand.title == "Cutlass" and hands.visible, "the wheel gets your cutlass out")
	_check(main.player.yaw == yaw, "you don't look around while you're choosing")
	await _choose(1)
	_check(captain.in_hand.title == "Torch" and hands.has_torch() and hands._torch.is_visible_in_tree(), "the torch is lit")
	await _tap("items")
	await _wait(20)
	_check(captain.in_hand.title == "Cutlass" and not hands._torch.visible, "a tap of Q swaps back")
	await _choose(4)
	_check(captain.in_hand.title == "Cutlass", "you can't choose a pistol you don't have")
	await _choose(7)
	_check(captain.in_hand == null and not hands.visible, "you can put everything away")
	_check(main.item_wheel._things.size() == 7 and main.fighter.everything.size() == 17, "the wheel keeps quiet about what the bosses carry")
	_check(Engine.time_scale == 1.0, "time goes back to normal")

	captain.gold = 900
	await _go_to(town, town.smith_spot * Vector3(0, 0, 2.3))
	_check(await _press_for("Talk to the smith"), "you can talk to the smith")
	for list: String in ["%Wares", "%Recipes"]:
		for button: Button in main.armory.get_node(list).find_children("*", "Button", true, false):
			if not button.disabled:
				button.pressed.emit()
	_check(captain.gold == 810 and captain.gear.size() == 4, "all the smith sells is an axe (%d gold left)" % captain.gold)
	main.armory.leave()
	_stand_in(town)
	await _wait(5)

	var hits := [0]
	hands.struck.connect(func() -> void: hits[0] += 1)
	await _choose(3)
	_check(captain.in_hand.title == "Boarding axe", "you can hold what you bought")
	_hold("fire", true)
	await _wait(3)
	_hold("fire", false)
	_check(hands.is_swinging(), "clicking swings it")
	await _wait(40)
	_check(hits[0] == 1 and not hands.is_swinging(), "one click is one swing")
	_hold("block", true)
	await _wait(5)
	_check(hands.is_blocking, "right click blocks")
	_hold("block", false)
	for i: int in [4, 5]:
		captain.gear.append(main.fighter.everything[i])
		await _choose(i)
		await _tap("fire")
		_check(hands.reloading > 0.0, "the %s fires" % captain.in_hand.title.to_lower())
		var left := hands.reloading
		await _tap("fire")
		_check(hands.reloading < left, "you can't fire again until it's loaded")
		_check(await _until(hands.can_fire, 5.0), "it gets loaded again")
	_check_heard(["equip", "swing", "pistol", "blast", "anvil"])

	main._save()
	main.free()
	await _start("gear", true)
	_check(main.captain.gear.size() == 6 and main.fighter.gear.title == "Blunderbuss", "your weapons are there when you come back")


## Finds iron, brass and hardwood in chests, takes them to a smith and hits them until they're a pistol.
func forging() -> void:
	var town: Village = main.villages()[2]
	main.spawn_menu.spawned.emit(town)
	await _wait(5)
	var captain: Captain = main.captain
	var bag := captain.stuff
	_check(bag.is_empty(), "you start with nothing to forge with")
	main.discoveries.empty_out(900)
	var found := 0
	for stuff in bag:
		found += bag[stuff]
		_check(stuff in Smithing.COMMON, "there's nothing special in an ordinary chest")
	_check(found == 6, "a good chest has more in it (%d)" % found)
	bag.clear()
	captain.gather({Smithing.IRON: 3, Smithing.BRASS: 3, Smithing.HARDWOOD: 1} as Dictionary[Stuff, int])
	await _go_to(town, town.smith_spot * Vector3(0, 0, 2.3))
	_check(await _press_for("Talk to the smith"), "you can talk to the smith")
	_check(_forge_buttons().is_empty(), "you can't forge anything without the hammer")
	main.armory.leave()
	captain.gear.append(Smithing.HAMMER)
	await _wait(3)
	await _press_for("Talk to the smith")
	_check(_forge_buttons().size() == 1, "three iron, two brass and some hardwood is enough for a pistol")
	_forge_buttons()[0].pressed.emit()
	await _wait(30)
	_check(main.anvil.is_on and captain.in_hand == Smithing.HAMMER and main.player.frozen, "you're standing at the anvil with the hammer in your hands")
	await _tap("fire")
	await _wait(25)
	_check(main.anvil.progress() > 0.0, "the hammer comes down on it")
	await _tap("use")
	await _wait(3)
	_check(not main.anvil.is_on and not main.player.frozen and bag[Smithing.IRON] == 3, "you can leave it and keep what you've got")
	await _press_for("Talk to the smith")
	_forge_buttons()[0].pressed.emit()
	await _wait(30)
	var blows := 0
	while main.anvil.is_on and not main.anvil.is_cooling() and blows < 12:
		blows += 1
		await _tap("fire")
		await _wait(28)
	_check(blows == Smithing.RECIPES[0].blows, "it takes %d blows (%d)" % [Smithing.RECIPES[0].blows, blows])
	_check(await _until(func() -> bool: return not main.anvil.is_on, 5.0), "it cools down")
	await _wait(3)
	_check(captain.in_hand.title == "Flintlock pistol" and captain.in_hand in captain.gear, "and you've got a pistol")
	_check(bag.size() == 1 and bag[Smithing.BRASS] == 1, "everything else is used up")
	_check_heard(["clang", "sizzle", "power"])

	var gear: Array[Gear] = main.fighter.everything
	for recipe in Smithing.RECIPES:
		_check(recipe.opens or recipe.gear in gear and recipe.gear.price == 0, "nobody sells %s" % recipe.title())
	main._save()
	main.free()
	await _start("forging", true)
	_check(main.captain.stuff.get(Smithing.BRASS, 0) == 1 and main.captain.gear.size() == 5, "it's all there when you come back")


## The ones that you can press.
func _forge_buttons() -> Array:
	return main.armory.get_node("%Recipes").find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return not button.disabled)


## Everything a ship uses up: buys some, fires it, mends the ship with it and chops down more.
func supplies() -> void:
	var town: Village = main.villages()[0]
	main.spawn_menu.spawned.emit(town)
	await _wait(5)
	var captain: Captain = main.captain
	var has := func() -> Array: return Captain.SUPPLIES.map(func(supply: Supply) -> int: return main.captain.supplies.get(supply, -1))
	_check(has.call() == [16, 3, 2], "you start with a few of each")
	await _go_to(town, town.trader_spot * Vector3(0, 0, 2.3))
	await _press_for("Talk to the trader")
	var press := func(row: int, button: int) -> void:
		main.market.get_node("%Supplies").get_child(row).find_children("*", "Button", true, false)[button].pressed.emit()
	press.call(0, 0)
	_check(has.call() == [22, 3, 2] and captain.gold == 24, "the trader sells 6 cannonballs for 6 gold")
	press.call(0, 0)
	_check(has.call() == [24, 3, 2] and captain.gold == 22, "you only pay for what fits")
	press.call(1, 1)
	press.call(2, 1)
	_check(has.call() == [24, 6, 4] and captain.gold == 22 - 9 - 8, "you can fill up")
	_check(captain.hold_used() == 0, "they don't use up the hold")
	main.market.leave()

	main.spawn_at(town) # back on the pier
	await _wait(5)
	await _get_to_wheel()
	var ship: Ship = main.ship
	ship.anchored = false
	ship.place(Vector3(-950.0, 0.0, 950.0), 0.0) # open sea, a long way from any skeletons
	var shots := [0]
	main.battle.fired.connect(func(where: Vector3) -> void: shots[0] += int(where.distance_to(ship.position) < 15.0))
	main.player.yaw = -90.0
	await _wait(3)
	await _tap("fire")
	await _wait(30)
	_check(captain.supplies[Captain.CANNONBALLS] == 22 and shots[0] == 2, "two cannons fire two balls")
	captain.supplies[Captain.CANNONBALLS] = 1
	_check(await _until(func() -> bool: return ship.loading[1] <= 0.0, 6.0), "they load again")
	await _tap("fire")
	await _wait(30)
	_check(captain.supplies[Captain.CANNONBALLS] == 0 and shots[0] == 3, "only one can fire the last ball")
	await _until(func() -> bool: return ship.loading[1] <= 0.0, 6.0)
	await _tap("fire")
	await _wait(30)
	_check(shots[0] == 3 and heard.has("click"), "nothing fires when you've run out")

	var fast := ship.top_speed()
	for i in 2:
		ship.tear()
	_check(is_equal_approx(ship.top_speed(), fast * 0.88), "torn sails slow you down")
	ship.hurt(30.0, main.skeletons._ships[0])
	await _wait(3)
	_check(main.hud.get_node("%Mend").visible, "the screen says you can mend it")
	await _tap("repair")
	await _wait(5)
	_check(main.carpenter.is_busy and await _until(func() -> bool: return ship.people[ship.mender()].pose == Person.Pose.NAIL, 12.0), "R gets somebody hammering")
	_check(ship.crewed(-1.0).size() == 1, "which leaves one cannon with nobody behind it")
	_check(await _until(func() -> bool: return not main.carpenter.is_busy, 25.0), "they finish")
	_check(ship.hull == ship.max_hull() and ship.torn == 0.0 and ship.breached == 0 and await _until(func() -> bool: return ship.people[1].pose == Person.Pose.STAND, 5.0), "the ship is good as new")
	_check(has.call() == [0, 3, 2], "it took 3 wood and 2 sailcloth (%s)" % [has.call()])
	captain.supplies[Captain.WOOD] = 1
	ship.hurt(40.0, main.skeletons._ships[0])
	await _tap("repair")
	_check(await _until(func() -> bool: return not main.carpenter.is_busy, 12.0), "they stop when the wood runs out")
	_check(is_equal_approx(ship.hull, ship.max_hull() - 22.0) and captain.supplies[Captain.WOOD] == 0, "one piece mends 12, and half of the last one was left")
	ship.torn = 3.0
	await _tap("repair")
	await _wait(30)
	await _tap("repair")
	_check(not main.carpenter.is_busy and ship.torn < 3.0 and captain.supplies[Captain.SAILCLOTH] == 1, "R again stops them")

	var enemy: SkeletonShip = main.skeletons._ships[0]
	enemy.set_process(false)
	main.set_process(false)
	ship.torn = 0.0
	ship.sails = 1.0
	var hull := ship.hull
	enemy.position = ship.position + Vector3(50.0, 0.0, 0.0)
	enemy.rotation = Vector3.ZERO
	main.battle.broadside(enemy, -1.0, ship.position + Vector3.UP * ship.type.mast_height * 0.5, Vector3.ZERO, 8.0, 0.0)
	for i in 60:
		main.battle.update([ship, enemy] as Array[Ship], main.world, main.ocean, 1.0 / 30.0)
		await process_frame
	_check(ship.torn > 0.0 and ship.hull == hull, "a high shot goes through the sails (%d holes, hull %d of %d)" % [ship.torn, ship.hull, hull])
	enemy.set_process(true)
	main.set_process(true)
	enemy.place(enemy.patrol.position, 0.0)

	for full: bool in [false, true]:
		captain.supplies[Captain.WOOD] = captain.most(Captain.WOOD) if full else 0
		var planks: Loot = load("res://loot/planks.tscn").instantiate()
		main.flotsam.drop(planks, ship.position + ship.forward() * 40.0)
		await _sail_to(planks.position, 4.0, 20.0)
		await _wait(20)
		_check((is_instance_valid(planks) and planks in main.flotsam.loot) == full and captain.supplies[Captain.WOOD] == (6 if full else 3), "you can %s floating wood" % ("only leave" if full else "pick up"))
	for supply in Captain.SUPPLIES:
		captain.supplies[supply] = 0
	main._tie_up(town)
	_check(has.call() == [8, 2, 1], "a village never leaves you with nothing")

	captain.gear.append(load("res://combat/gear/axe.tres"))
	captain.supplies[Captain.WOOD] = 0
	var island := town.island
	var tree := Vector2.ZERO
	for spot in island._trees: # one with level ground around it
		if island.steepness(spot.x, spot.y) < 0.15 and island.ground(spot.x, spot.y) > 1.5:
			tree = spot
			break
	main.player.go_ashore(island.to_global(island.on_ground(tree.x + 1.3, tree.y)) + Vector3.UP * 0.5, 0.0)
	await _wait(15)
	await _choose(3)
	for i in 8:
		_face(island.to_global(island.on_ground(tree.x, tree.y)))
		await _tap("fire")
		await _wait(40)
	_check(captain.supplies[Captain.WOOD] == 2, "an axe gets 2 wood from a tree, and no more (%d)" % captain.supplies[Captain.WOOD])
	_check_heard(["cannon", "reload", "hammer", "rip", "chop", "pickup"])

	captain.supplies.clear() # like a save from before there were any
	main._save()
	main.free()
	await _start("supplies", true)
	captain = main.captain
	_check(has.call() == [16, 3, 2], "an older save gets some too")


## Walks up to every pile of supplies on the islands and picks it up.
func gathering() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	var captain: Captain = main.captain
	var found := {}
	for find: Find in get_nodes_in_group("finds"):
		if not find.supply:
			continue
		var island: Island = main.world.nearest_island(find.global_position)
		var place := "the %s on %s" % [find.supply.many, island.display_name]
		var start := find.global_position + (island.position - find.global_position).normalized() * Vector3(5.0, 0.0, 5.0)
		if find.get_parent() is Wreck: # from the other side, because the ship is in the way
			start = find.to_global(Vector3(-3.0, 0.0, -3.0))
		main.player.go_ashore(Vector3(start.x, maxf(island.height_at(start), 0.0) + 0.6, start.z), 0.0)
		for supply in Captain.SUPPLIES:
			captain.supplies[supply] = 0
		await _wait(15)
		_check(await _walk_to(find.global_position, 8.0, 1.8), "you can get to %s" % place)
		_check(main.discoveries.compass_marks().any(func(mark: Dictionary) -> bool: return mark.kind == Compass.Kind.SUPPLY), "the compass shows %s" % place)
		_check(await _press_for(find._prompts[find.look]), "you can take %s" % place)
		_check(captain.supplies[find.supply] == find.supply_count and find.is_taken and heard.has(find.supply.sound), "you get %s" % place)
		found[find.supply] = found.get(find.supply, 0) + 1
	print("  %s" % ", ".join(found.keys().map(func(supply: Supply) -> String: return "%d piles of %s" % [found[supply], supply.many])))
	_check(found.size() == 3, "there's some of everything out there")

	var pile: Find = get_nodes_in_group("finds").filter(func(find: Find) -> bool: return find.look == Find.Look.SHOT)[0]
	pile._put(true)
	pile.minutes_until_back = 0.05
	captain.supplies[Captain.CANNONBALLS] = captain.most(Captain.CANNONBALLS)
	pile.wanted.emit(pile)
	_check(not pile.is_taken, "you leave them there if you've no room")
	captain.supplies[Captain.CANNONBALLS] = captain.most(Captain.CANNONBALLS) - 5
	pile.wanted.emit(pile)
	_check(pile.is_taken and captain.room_for(Captain.CANNONBALLS) == 0, "you take as many as fit")
	_check(await _until(func() -> bool: return not pile.is_taken, 5.0), "there are more after a while")


## Follows a scroll, beats the skeletons and digs up the treasure, on every island that can have one.
func treasure() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	var captain: Captain = main.captain
	var found := {}
	for i in 60:
		if found.size() == 7:
			break
		var scroll: Scroll = main.world.bury_treasure(captain.scrolls)
		if found.has(scroll.island):
			continue
		found[scroll.island] = true
		scroll.level = 1
		var chest := await _follow(scroll)
		_check(chest.position.y > 0.9, "the treasure on %s is on dry land" % scroll.island)
		var gold := captain.gold
		_hold("use", true)
		await _wait(16)
		_check(main.player.digging and not main.ambush.is_on(), "nothing happens straight away")
		_check(await _until(func() -> bool: return main.ambush.is_on(), 2.0), "digging wakes the skeletons")
		_check(captain.gold == gold and captain.scrolls.size() == 1, "you don't get the treasure yet")
		_hold("use", false)
		_check(await _until(func() -> bool: return main.ambush.standing().size() == 3, 5.0), "three of them climb out on %s" % scroll.island)
		for guardian: Guardian in main.ambush.standing():
			_check(guardian.position.y > 0.2, "they climb out on dry land")
			_check(World.flat_distance(guardian.position, main.player.position) > 3.5, "they don't climb out right next to you")
		main.fighter.health = 1000.0
		var reached := {}
		_check(await _until(func() -> bool:
			for guardian: Guardian in main.ambush.standing():
				if World.flat_distance(guardian.position, main.player.position) < 4.5:
					reached[guardian] = true
			return reached.size() == 3, 12.0), "all of them can get to you on %s" % scroll.island)
		_beat_them()
		_check(await _until(func() -> bool: return chest.is_safe, 6.0), "beating them makes the treasure safe")
		_check(await _walk_to(chest.position, 15.0, 1.0), "you can walk back to it")
		_hold("use", true)
		await _wait(85)
		_hold("use", false)
		var prize: Prize = main.porter.burdens[-1].prize
		_check(captain.gold == gold and prize.good == Wares.CHESTS[0] and prize.worth >= 100 and prize.worth <= 150, "an easy treasure is a chest worth 100 to 150 gold (%d)" % prize.worth)
		_check(captain.scrolls.is_empty(), "digging it up uses the scroll")
	_check(found.size() == 7, "treasure can be on any of the 7 wild islands")
	_check(main.porter.burdens.size() == 7, "the chests stay where they are until you take them")
	_check_heard(["dig", "chop", "treasure", "rumble", "toll", "bones"])


## Carries a chest from an island to the ship, sells it, and loses some treasure at sea.
func carrying() -> void:
	await _set_sail()
	var captain: Captain = main.captain
	var porter: Porter = main.porter
	var ship: Ship = main.ship
	var key: Island = main.world.island_named("Parrot Key")
	var beach := key.shore(Vector2(0.0, 1.0))
	var spot := key.to_global(key.on_ground(0.0, beach - 8.0))
	ship.place(key.to_global(Vector3(0.0, 0.0, beach + 34.0)), PI * 0.5)
	main.player.go_ashore(spot + Vector3.UP * 0.5, 0.0)
	await _choose(0)
	var chest := porter.leave(Prize.chest(137), Transform3D(Basis.IDENTITY, spot + Vector3(1.4, 0.1, 0.0)))
	await _wait(5)
	_face(chest.global_position)
	_check(await _press_for("Pick up the sailor's chest"), "you can pick up a chest")
	await _wait(15)
	_check(porter.yours == chest and main.player.hands.visible and main.player.hands._load_model.visible and captain.in_hand == null, "you've got both arms round it")
	_check(main.hud.get_node("%HeldIcon").texture == Wares.CHESTS[0].icon, "the corner of the screen shows it")
	_check(await _press_for("Put down the sailor's chest"), "E puts it down")
	_check(porter.yours == null and chest.visible and chest.global_position.distance_to(main.player.global_position) < 1.5, "it's right in front of you")
	_check(absf(chest.global_position.y - key.height_at(chest.global_position)) < 0.25, "and on the ground")
	_check(await _press_for("Pick up the sailor's chest"), "you can pick it up again")
	await _wait(10)
	await _tap("fire")
	await _wait(2)
	_check(porter.yours == null and main.fighter.is_holding(Outfit.Item.CUTLASS), "a click drops it and gets your sword out")
	await _press_for("Pick up the sailor's chest")
	_hold("run", true)
	_check(await _walk_to(ship.position, 60.0, ship.type.beam * 0.5 + 2.5), "you can swim with it")
	_hold("run", false)
	_check(porter.yours == chest, "and you don't let go of it")
	_check(await _climb_aboard(), "you can climb aboard with it")
	_check(await _to_the_shelves(), "you can carry it to your shelves")
	_check(await _press_for("Put the sailor's chest on the shelves"), "there's a place for it")
	await _wait(3)
	_check(captain.shelves.size() == 1 and captain.shelves[0].worth == 137 and porter.burdens.is_empty(), "it's on your shelves")
	_check(ship.shelves._things.size() == 1 and ship.shelves._things[0].is_visible_in_tree(), "where everybody can see it")
	_check(main.fighter.is_holding(Outfit.Item.CUTLASS), "and you've got your sword back")
	captain.pocket(Prize.make(Wares.PEARL, -1, 3))
	await _wait(3)
	_check(captain.satchel.is_empty() and captain.shelves.size() == 2, "small things go on a dish by themselves")
	porter.hand_you(Prize.make(load("res://loot/goods/rum.tres")))
	await _wait(3)
	_check(await _press_for("Stow the crate of rum in the hold"), "crates go in the hold")
	_check(captain.hold_used() == 1, "and take up room there")
	porter.hand_you(Prize.make(Wares.IDOL))
	_check(not porter.hand_you(Prize.make(Wares.IDOL)), "you can't carry two idols")
	_check(await _walk_to_wheel(), "you can walk to the wheel with an idol")
	_check(await _press_for("Take the wheel") and porter.yours == null and porter.burdens[0].vessel == ship, "you put it down to take the wheel")
	await _sail_to(ship.position + ship.forward() * 60.0, 15.0, 40.0)
	_check(porter.burdens[0].global_position.distance_to(ship.global_position) < ship.type.length * 0.6, "and it stays on deck")
	for i in 9:
		captain.shelve(Prize.make(Wares.CHESTS[1]))
	_check(captain.shelves.size() == captain.ship.shelves() and captain.shelf_room() == 0, "the shelves can fill up")

	# It's saved wherever it is.
	main.player.leave_wheel()
	porter.leave(Prize.chest(99), Transform3D(Basis.IDENTITY, spot))
	main._save()
	main.free()
	await _start("carrying", true)
	_check(main.captain.shelves.size() == 6 + 2, "your crew fetches what you left behind when you stop playing")
	for prize: Prize in main.captain.shelves:
		_check(prize.good != null and prize.count > 0, "the %s is still what it was" % prize.describe())

	# Sinking.
	captain = main.captain
	porter = main.porter
	ship = main.ship
	captain.shelves.assign(captain.shelves.slice(0, 4))
	captain.stow(load("res://loot/goods/rum.tres"))
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _get_to_wheel()
	main.moored_at = null
	var place: Vector3 = main.villages()[0].harbor() + Vector3(260.0, 0.0, 40.0)
	ship.place(place, 0.0)
	await _wait(3)
	ship.hurt(9999.0)
	_check(await _until(func() -> bool: return main.state == main.State.CHOOSING, 12.0), "your ship goes down")
	_check(captain.shelves.is_empty() and captain.cargo.is_empty() and porter.burdens.size() == 4, "your treasure floats up, but the cargo's gone")
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _get_to_wheel()
	main.moored_at = null
	ship.place(place + Vector3(0.0, 0.0, 60.0), 0.0)
	await _wait(3)
	_check(porter.compass_marks().size() == 4, "the compass shows where it is")
	for i in 4:
		if porter.burdens:
			await _sail_to(porter.burdens[0].global_position, 4.0, 40.0)
			await _wait(10)
	_check(porter.burdens.is_empty() and captain.shelves.size() == 4, "and your crew can pull it out of the water (%d left)" % porter.burdens.size())


## Fights the skeletons that guard treasure: swinging, blocking, shooting, burning, running
## away, losing, and the hardest level.
func guardians() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	var captain: Captain = main.captain
	var fighter: Fighter = main.fighter
	var ambush: Ambush = main.ambush
	captain.gold = 600
	var picks := {}
	for i in 4000:
		var level := Threat.pick()
		picks[level] = picks.get(level, 0) + 1
	_check(picks[1] > 1800 and picks[2] < picks[1] and picks[3] < picks[2] and picks[4] < picks[3] and picks[5] < picks[4] and picks[5] > 40, "higher threat levels are rarer %s" % picks)
	for level in range(1, 6):
		_check(Threat.of(level).level == level and Threat.of(level).waves.size() == level, "threat level %d has %d waves" % [level, level])

	# Win a real fight with the cutlass.
	var scroll: Scroll = main.world.bury_treasure(captain.scrolls)
	scroll.level = 2
	var chest := await _follow(scroll)
	await _wake()
	await _choose(0)
	_check(fighter.is_holding(Outfit.Item.CUTLASS), "you get your cutlass out")
	_check(await _until(func() -> bool:
		_duel()
		return not ambush.is_on(), 90.0), "you can win a fight")
	_release_keys()
	_check(chest.is_safe and fighter.health > 0.0, "and then the treasure is safe")
	_check_heard(["crack", "bones", "swing", "rattle"])
	await _walk_to(chest.position, 15.0, 1.0)
	var gold := captain.gold
	_hold("use", true)
	await _wait(85)
	_hold("use", false)
	var prize: Prize = main.porter.burdens[-1].prize
	_check(captain.gold == gold and prize.worth >= 180 and prize.worth <= 250 and captain.in_satchel() == 1, "level 2 pays more (%d)" % prize.worth)

	# Blocking, one skeleton at a time.
	scroll = main.world.bury_treasure(captain.scrolls)
	scroll.level = 1
	chest = await _follow(scroll)
	await _wake()
	await _until(func() -> bool: return ambush.standing().size() == 3 and ambush.standing().all(func(each: Guardian) -> bool: return each.mood != Guardian.Mood.RISE), 8.0)
	var one: Guardian = ambush.standing()[0]
	for other: Guardian in ambush.standing().slice(1):
		other.hurt(1000.0, Vector3.FORWARD)
	one.health = 1000.0
	fighter.health = 100.0
	_hold("block", true)
	_check(await _until(func() -> bool:
		_face(one.position)
		return fighter.health < 100.0, 15.0), "it attacks you")
	_check(fighter.health > 95.0, "blocking stops most of a blow (%.1f health left)" % fighter.health)
	_hold("block", false)
	fighter.health = 100.0
	_check(await _until(func() -> bool:
		_face(one.position)
		return fighter.health < 100.0, 15.0), "it attacks again")
	_check(fighter.health < 92.0, "and it hurts if you don't block (%.1f health left)" % fighter.health)
	await _wait(20)
	var was_perfect := await _until(func() -> bool:
		_face(one.position)
		_hold("block", one.mood == Guardian.Mood.STRIKE)
		return one.mood == Guardian.Mood.REEL, 25.0)
	_check(was_perfect, "blocking at the last moment throws it off balance")
	_check_heard(["clash", "hurt"])

	# Guns and fire.
	one.health = 200.0
	fighter.take(fighter.everything[4])
	_check(fighter.gear.title == "Flintlock pistol", "the pistol is number 5")
	await _wait(30)
	_aim_at(one)
	await _wait(1)
	_aim_at(one)
	_tap("fire")
	await _wait(3)
	_check(one.health <= 155.0, "a ball hurts a skeleton (%.0f health left)" % one.health)
	one.health = 100.0
	fighter.take(fighter.everything[1])
	_check(fighter.is_holding(Outfit.Item.TORCH), "the torch is number 2")
	_check(await _until(func() -> bool:
		_duel()
		return one.fire != null, 15.0), "a torch sets them on fire")
	_release_keys()
	var before := one.health
	await _wait(50)
	_check(one.health < before - 5.0, "burning hurts them")

	# Running away.
	var spot := chest.position
	main.player.go_ashore(main.ship.position + Vector3.UP * 3.0, 0.0)
	await _wait(5)
	_check(not ambush.is_on() and not chest.is_safe and captain.scrolls.size() == 1, "they go back to sleep if you run away, and you keep the scroll")
	_check(not chest.get_node("Hole").visible and chest.get_node("Mound").position.y == 0.0, "and the treasure is buried again")
	await _wait(60)
	_check(get_nodes_in_group("guardians").is_empty(), "nobody's left behind")
	main.player.go_ashore(spot + Vector3.UP * 0.5, 0.0)
	await _wait(10)
	await _wake()
	_check(ambush.is_on(), "digging again wakes them again")

	# Losing.
	fighter.recover()
	gold = captain.gold
	_check(await _until(func() -> bool: return fighter.health <= 0.0, 60.0), "they beat you if you just stand there")
	_check(await _until(func() -> bool: return main.player.is_aboard(), 6.0), "you wake up on your ship")
	await _wait(40)
	_check(captain.gold == gold - 50 and fighter.health == 100.0 and not main.player.frozen, "you lose a bit of gold, but you're fine (%d of %d left)" % [captain.gold, gold])
	_check(captain.scrolls.size() == 1 and not ambush.is_on(), "and you still have the scroll")

	# The hardest one.
	captain.scrolls.clear()
	scroll = main.world.bury_treasure(captain.scrolls)
	scroll.level = 5
	chest = await _follow(scroll)
	await _wake()
	var most := 0
	var boss: Guardian = null
	for i in 5000:
		if not ambush.is_on():
			break
		fighter.health = 100.0
		most = maxi(most, ambush.wave)
		for guardian in ambush.standing():
			if guardian.foe.is_boss and not boss:
				boss = guardian
				await _until(func() -> bool: return boss.mood != Guardian.Mood.RISE, 5.0)
				_check(main.hud.get_node("%BossBar").is_visible_in_tree(), "the captain has a health bar")
				var how_many := ambush.standing().size()
				boss.hurt(boss.foe.health * 0.6, Vector3.FORWARD)
				await _wait(60)
				_check(ambush.standing().size() > how_many, "the captain calls for help")
		if i % 30 == 0:
			_beat_them()
		await process_frame
	_check(most == 5 and boss != null and chest.is_safe, "the hardest treasure has five waves and a captain")
	_check(main.weather.curse > 0.5, "the sky goes dark")
	await _walk_to(chest.position, 25.0, 1.0)
	main.porter.burdens.clear()
	_hold("use", true)
	await _wait(85)
	_hold("use", false)
	_check(main.porter.burdens.size() == 3 and main.porter.burdens[0].prize.worth >= 1500, "and it's worth a fortune (%d)" % main.porter.burdens[0].prize.worth)
	_check(captain.gear.any(func(each: Gear) -> bool: return each.title == "Dead Man's Blade"), "with the captain's own sword")

	# Swapping easy scrolls doesn't get you a rare one.
	captain.scrolls.clear()
	captain.owed.clear()
	for i in 30:
		captain.buy_scroll(main.world.bury_treasure(captain.scrolls))
		var easy: bool = captain.scrolls[0].level <= Captain.EASY
		var level: int = captain.scrolls[0].level
		captain.sell_scroll(captain.scrolls[0])
		if easy:
			captain.buy_scroll(main.world.bury_treasure(captain.scrolls))
			_check(captain.scrolls[0].level == level, "swapping an easy scroll gets you one that's just as easy")
			break


## Climbs, wades and swims to the things worth finding on each island.
func sights() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	var captain: Captain = main.captain
	var porter: Porter = main.porter
	for find: Find in get_nodes_in_group("finds"):
		if find.supply: # those have a test of their own
			continue
		var sight: Sight = find.get_parent()
		var place := sight.island.display_name
		var route: Array[Vector3] = [find.global_position]
		var start := find.global_position + Vector3(0.0, 1.0, 4.0)
		if sight is Temple:
			start = sight.to_global(Vector3(0.0, sight._ground(0.0, 19.0) + 1.0, 19.0))
			route = [sight.to_global(Vector3(0.0, 0.0, 14.0)), sight.to_global(Vector3(0.0, 0.0, 2.6)), find.global_position]
		elif sight is Skull:
			start = sight.to_global(Vector3(0.0, sight._ground(0.0, 12.0) + 1.0, 12.0))
			route = [sight.to_global(Vector3(0.0, 0.0, 6.5)), find.global_position]
		elif sight is Wreck and find.look == Find.Look.CHEST:
			start = sight.to_global(sight.plank_foot + Vector3(-2.0, 1.0, 0.4))
			route = [sight.to_global(sight.plank_foot), sight.to_global(sight.plank_top), find.global_position]
		elif sight is Volcano: # start further up the crater, away from the lava
			var out := (find.position * Vector3(1, 0, 1)).normalized() * 3.5
			start = sight.to_global(find.position + out + Vector3.UP * 3.5)
		main.player.go_ashore(start, 0.0)
		await _wait(20)
		var thing: String = Find.Look.keys()[find.look].to_lower()
		var arrived := true
		for stop in route:
			arrived = arrived and await _walk_to(stop, 14.0, 1.0 if stop != find.global_position else 1.7)
		_check(arrived, "you can get to the %s on %s" % [thing, place])
		_check(await _press_for(find._prompts[find.look]), "you can pick up the %s on %s" % [thing, place])
		var prize: Prize = porter.yours.prize if porter.yours else captain.satchel[-1] if captain.satchel else null
		_check(prize != null and prize.worth > 0 and find.is_taken, "the %s on %s is worth something" % [thing, place])
		captain.satchel.clear()
		if porter.yours:
			porter.let_go()
	var camp: Camp = get_first_node_in_group("camps")
	main.player.go_ashore(camp.to_global(camp.castaway_spot * Vector3(0.0, 0.6, 2.0)), 0.0)
	await _wait(15)
	_check(await _press_for("Talk to the castaway") and await _hear_out("wick") and captain.scrolls.size() == 1, "the castaway gives you a scroll")
	var stones: Stones = get_first_node_in_group("stones")
	main.player.go_ashore(stones.to_global(Vector3(0.0, 1.0, 2.6)), 0.0)
	await _wait(15)
	_check(await _press_for("Listen to the stones") and main.discoveries.gift_of_wind > 0.0, "the stones give you good wind")
	var volcano: Volcano = get_first_node_in_group("volcanoes")
	main.player.go_ashore(volcano.to_global(Vector3(0.0, volcano._surface + 1.5, 0.0)), 0.0)
	await _wait(12)
	_check(main.player.velocity.y > 2.0, "lava throws you out")


## Finds a skeleton ship, fights it with real clicks, and picks up what it drops.
func battle() -> void:
	await _set_sail()
	var captain: Captain = main.captain
	captain.upgrades.hull = 1 # a fair fight, not a new player's first one
	captain.supplies[Captain.CANNONBALLS] = 200
	main._refit()
	var enemy: SkeletonShip = main.skeletons._ships[0]
	main.ship.place(enemy.position + Vector3(150.0, 0.0, 0.0), 0.0)
	_check(await _until(func() -> bool: return enemy.mood == SkeletonShip.Mood.HUNT, 5.0), "skeletons notice you when you're close")
	_check(main.hud.get_node("%Enemy").visible, "you can see its health")
	var hits := [0, 0]
	main.battle.hit.connect(func(target: Ship, _where: Vector3, _shooter: Ship) -> void: hits[int(target == main.ship)] += 1)
	var frames := 0
	while enemy.mood != SkeletonShip.Mood.SINK and main.state == main.State.PLAYING and frames < 30 * 200:
		_fight(enemy)
		frames += 1
		await process_frame
	_release_keys()
	print("  sank it in %d seconds with %d cannonballs: %d hits on them, %d on us, hull left %d and %d holes in the sails" % [
			frames / 30.0, 200 - captain.supplies[Captain.CANNONBALLS], hits[0], hits[1], main.ship.hull, main.ship.torn])
	_check(enemy.mood == SkeletonShip.Mood.SINK, "you can sink a skeleton ship")
	_check(hits[1] > 0, "they fight back")
	var wreckage: Vector3 = enemy.position
	var gold := captain.gold
	for item in main.flotsam.loot.duplicate():
		if is_instance_valid(item) and World.flat_distance(item.position, wreckage) < 30.0:
			await _sail_to(item.position, 5.0, 60.0)
			await _wait(20)
	_check(captain.gold == gold and captain.shelves.any(func(each: Prize) -> bool: return each.worth >= enemy.patrol.gold_min and each.good.look == Good.Look.CHEST), "it drops a chest worth grabbing")
	_check(captain.shelves.any(func(each: Prize) -> bool: return each.good == main.skeletons.skull), "it drops a cursed skull")
	_check(captain.supplies[Captain.WOOD] > Captain.WOOD.to_start, "and planks you can use")
	_check(await _until(func() -> bool: return not enemy.visible, 30.0), "the wreck disappears")
	main.skeletons._waiting[enemy.patrol] = 0.0
	await _wait(3)
	_check(not enemy.visible, "a new one doesn't appear right in front of you")
	main.ship.place(enemy.patrol.position + Vector3(0.0, 0.0, 700.0), 0.0)
	await _wait(5)
	_check_heard(["horn", "cannon", "wood", "splash", "reload", "sinking", "pickup"])
	_check(enemy.visible and enemy.hull == enemy.max_hull() and enemy.mood != SkeletonShip.Mood.SINK, "another one turns up later")


## Sails without a crew, fires a cannon by hand and hits what the ring says it'll hit.
func gunning() -> void:
	await _set_sail()
	var captain: Captain = main.captain
	var ship: Ship = main.ship
	var player: Player = main.player
	captain.crew.clear()
	main._refit()
	_check(ship.people.is_empty(), "you can sail with nobody else aboard")
	ship.place(Vector3(-950.0, 0.0, 950.0), 0.0)
	ship.anchored = true
	player.yaw = -90.0
	await _wait(3)
	await _tap("fire")
	await _wait(20)
	_check(captain.supplies[Captain.CANNONBALLS] == 16, "nothing fires from the wheel when you're alone")
	await _tap("use")
	player.board(Vector3.ZERO, ship)
	var cannons := ship.model.cannons
	var gun := cannons.find(1.0, 0)
	_check(await _walk_to_moving(func() -> Vector3: return ship.to_global(cannons.stand(gun)), 15.0, 0.5), "you can walk to a cannon")
	_face(ship.to_global(cannons.muzzle(gun)))
	await _wait(3)
	_check(_prompt() == "Take the cannon", "there's a cannon to take (%s)" % _prompt())
	await _tap("use")
	await _wait(5)
	_check(player.mode == Player.Mode.GUN and player.gun == gun, "you're behind it")
	player.yaw = 40.0
	player.pitch = 60.0
	await _wait(3)
	_check(is_equal_approx(player.yaw, -90.0 + Cannons.WIDEST) and is_equal_approx(player.pitch, Cannons.HIGHEST), "it only turns so far")

	# An empty bit of sea, to see that the ball lands where the ring is.
	player.yaw = -98.0
	player.pitch = 2.0
	await _wait(3)
	var landed: Array[Vector3] = []
	main.battle.splashed.connect(func(where: Vector3) -> void: landed.append(where))
	var ring: Vector3 = main.gunner._line._ring.global_position
	_check(main.gunner._line.visible and World.flat_distance(ring, ship.position) > 40.0, "a ring shows where it'll land (%d m away)" % World.flat_distance(ring, ship.position))
	await _tap("fire")
	_check(captain.supplies[Captain.CANNONBALLS] == 15 and gun.loading > 0.0, "it fires one ball")
	await _tap("fire")
	_check(captain.supplies[Captain.CANNONBALLS] == 15, "and then it has to load")
	_check(await _until(func() -> bool: return not landed.is_empty(), 8.0) and World.flat_distance(landed[0], ring) < 9.0, "it lands on the next wave or two from where the ring was (%.1f m off)" % World.flat_distance(landed[0] if landed else Vector3.ZERO, ring))
	var left := gun.loading
	await _until(func() -> bool: return gun.loading <= 0.0, 5.0)
	_check(left < Gunner.BY_HAND and gun.loading == 0.0, "it loads while you stand there")

	var enemy: SkeletonShip = main.skeletons._ships[0]
	enemy.place(ship.to_global(Vector3(85.0, 0.0, 10.0)), 0.0)
	enemy.set_process(false)
	var hull := enemy.hull
	var spot := enemy.position + Vector3.UP * 1.5
	_face(spot)
	for i in 40: # the way you'd do it: up or down until it turns gold
		player.pitch = -4.0 + i * 0.4
		await process_frame
		if main.hud.reticle._on_target:
			break
	await _wait(1)
	_check(main.hud.reticle._on_target, "the ring turns gold when you're pointing at a ship (%.1f degrees up)" % player.pitch)
	await _tap("fire")
	_check(await _until(func() -> bool: return enemy.hull < hull, 5.0) and is_equal_approx(enemy.hull, hull - Gunner.HAND_DAMAGE), "and it hits (%d off her hull)" % (hull - enemy.hull))
	enemy.set_process(true)
	enemy.place(enemy.patrol.position, 0.0)
	await _tap("move_back")
	await _wait(3)
	_check(player.mode == Player.Mode.DECK and ship.held.is_empty(), "S steps away from it")
	_check_heard(["cannon", "splash", "reload"])


## Mends a ship with a hammer.
func patching() -> void:
	await _set_sail()
	var captain: Captain = main.captain
	var ship: Ship = main.ship
	captain.crew.clear()
	main._refit()
	ship.place(Vector3(-950.0, 0.0, 950.0), 0.0)
	ship.anchored = true
	await _tap("use")
	for type: ShipType in main.shipyard.ships:
		captain.ship = type
		main._refit()
		await _wait(2)
		var fine := 0
		for i in Breaches.PLACES:
			var spot := ship.breaches.place_of(i)
			fine += int(ship.model.is_clear(spot, 0.15) and absf(spot.y - ship.model.floor_at(spot)) < 0.05)
			for j in i:
				fine -= int(ship.breaches.place_of(j).distance_to(spot) < 1.0)
		_check(fine == Breaches.PLACES, "the %s has %d good places for a hole" % [type.display_name, fine])
	captain.ship = main.shipyard.ships[0]
	main._refit()
	main.player.board(Vector3.ZERO, ship)
	captain.supplies[Captain.WOOD] = 2
	captain.supplies[Captain.SAILCLOTH] = 1
	ship.hull = ship.max_hull() - 30.0
	ship.torn = 2.0
	await _wait(3)
	_check(Breaches.count(ship.breached) == 3, "30 damage makes 3 holes (%d)" % Breaches.count(ship.breached))
	_check(not main.hud.get_node("%Mend").visible, "nobody's going to do it for you")
	for i in 3:
		var place := 0
		while ship.breached & 1 << place == 0:
			place += 1
		_check(await _walk_on_deck(ship.breaches.place_of(place), 1.2), "you can get to it")
		_look_down_at(ship.to_global(ship.breaches.place_of(place)))
		await _wait(3)
		_check(_prompt() == "Nail a plank over it", "you can mend it (%s)" % _prompt())
		_hold("use", true)
		await _wait(20)
		_check(main.player.nailing == (i < 2), "you get your hammer out" if i < 2 else "not without wood")
		await _wait(50)
		_hold("use", false)
		await _wait(2)
	_check(captain.supplies[Captain.WOOD] == 0 and is_equal_approx(ship.hull, ship.max_hull() - 6.0) and Breaches.count(ship.breached) == 1, "2 planks mend 24 of it")
	var foot := ship.breaches.sail_spot
	await _walk_on_deck(foot.position, 1.3)
	_look_down_at(foot.global_position)
	await _wait(3)
	_check(_prompt() == "Sew up the sail", "and sew up the sail (%s)" % _prompt())
	_hold("use", true)
	await _wait(110)
	_hold("use", false)
	await _wait(2)
	_check(ship.torn == 1.0 and captain.supplies[Captain.SAILCLOTH] == 0, "one piece of cloth closes one hole")
	_check_heard(["hammer"])
	ship.place(ship.position, 0.0)
	await _wait(3)
	_check(ship.breached == 0 and not ship.breaches._boards.any(func(board: MeshInstance3D) -> bool: return board.visible), "she's as good as new when you start again")


## Everybody in your crew has a place on the ship, and a cannon.
func crew() -> void:
	await _set_sail()
	var captain: Captain = main.captain
	var ship: Ship = main.ship
	captain.crew.clear()
	captain.take_on(Shipmate.of("mags"))
	captain.take_on(Shipmate.of("mags"))
	main._refit()
	_check(captain.crew.size() == 1 and captain.has_free_berth() and ship.people.size() == 1, "the first one joins")
	_check(ship.crewed(1.0) == ([0] as Array[int]) and ship.crewed(-1.0) == ([0] as Array[int]), "and can fire one cannon")
	for id: String in ["cobb", "sal", "tobias", "edda"]:
		captain.take_on(Shipmate.of(id))
	main._refit()
	_check(not captain.has_free_berth() and ship.mates.size() == 2, "a sloop only has room for two")
	captain.take_on(Shipmate.of(Shipmate.DOORMAN))
	_check(captain.aboard().size() == 3, "but some people don't take up any")
	captain.crew.pop_back()
	var shots := [0]
	main.battle.fired.connect(func(where: Vector3) -> void: shots[0] += int(where.distance_to(ship.position) < 25.0))
	for want: Array in [[0, 2], [1, 3], [2, 4]]:
		captain.ship = main.shipyard.ships[want[0]]
		main._refit()
		captain.supplies[Captain.CANNONBALLS] = 20
		ship.place(Vector3(-950.0, 0.0, 950.0), 0.0)
		main.player.yaw = -90.0
		ship.loading.fill(0.0)
		shots[0] = 0
		await _wait(3)
		await _tap("fire")
		await _wait(60)
		_check(shots[0] == want[1] and ship.people.size() == captain.ship.berths, "a %s with %d crew fires %d cannons" % [captain.ship.display_name, ship.people.size(), shots[0]])
	captain.upgrades.guns = 3
	main._refit()
	_check(ship.crewed(1.0).size() == 5 and ship.guns() == 7, "more cannons don't help without more people")

	# They go to the side where there's trouble.
	var enemy: SkeletonShip = main.skeletons._ships[0]
	enemy.place(ship.to_global(Vector3(120.0, 0.0, -20.0)), 0.0)
	main.player.yaw = 0.0
	_check(await _until(func() -> bool: return ship.people.all(func(who: Person) -> bool: return who.pose == Person.Pose.GUN), 14.0), "they all go to the cannons (%s)" % ", ".join(ship.people.map(func(who: Person) -> String: return "%d at %s, %s" % [who.pose, who.position.snappedf(0.1), (ship.model.cannons.stand(ship.model.cannons.find(1.0, ship.people.find(who))) - who.position).snappedf(0.01)])))
	_check(ship.people.all(func(who: Person) -> bool: return who.position.x * ship.stations > 0.0), "on the side where the skeletons are")
	enemy.place(enemy.patrol.position, 0.0)
	_check(await _until(func() -> bool: return ship.people.all(func(who: Person) -> bool: return who.pose == Person.Pose.STAND), 14.0), "and go back when it's over")
	# Wherever they are on a ship, they can get to wherever they're wanted.
	for type: ShipType in main.shipyard.ships:
		captain.ship = type
		main._refit()
		var model := ship.model
		var spots: Array[Vector3] = []
		spots.assign(model.crew_spots)
		spots.append_array(ship.breaches.spots.map(func(spot: Spot) -> Vector3: return model.keep_on_deck(spot.position, 0.25)))
		var lost := 0
		for from in spots:
			for to in spots:
				var at := from
				for step in 300:
					if World.flat_distance(at, to) < 0.3:
						break
					var way := (model.way_to(at, to) - at) * Vector3(1, 0, 1)
					at = model.keep_on_deck(at + way.limit_length(0.1), 0.25)
				if World.flat_distance(at, to) > 0.7:
					lost += 1
					if lost < 4:
						print("  stuck at %s from %s to %s" % [at.snappedf(0.1), from.snappedf(0.1), to.snappedf(0.1)])
		_check(lost == 0, "nobody gets stuck on a %s (%d of %d)" % [type.display_name, lost, spots.size() * spots.size()])
	_check(ship.has_knack(Shipmate.Knack.NETS) and not ship.has_knack(Shipmate.Knack.NIGHTS), "and each of them is good at something")

	main._save()
	main.free()
	await _start("crew", true)
	_check(main.captain.crew.size() == 5 and main.ship.mates.size() == 5, "they're still there when you come back")


## Lets the skeletons win, and checks you only lose your cargo. Then runs away from one.
func sinking() -> void:
	await _set_sail()
	var captain: Captain = main.captain
	captain.gold = 200
	captain.stow(load("res://loot/goods/rum.tres"))
	captain.buy_scroll(main.world.bury_treasure(captain.scrolls))
	var enemy: SkeletonShip = main.skeletons._ships[0]
	main.ship.place(enemy.position + Vector3(90.0, 0.0, 0.0), 0.0)
	var seconds := [0.0]
	_check(await _until(func() -> bool:
		seconds[0] += 1.0 / 30.0
		return main.state == main.State.SINKING, 200.0), "skeletons can sink you")
	print("  they sank a ship that didn't fight back in %d seconds" % seconds[0])
	_check(await _until(func() -> bool: return main.state == main.State.CHOOSING, 10.0), "then you wake up at another village")
	_check(captain.cargo.is_empty() and captain.gold == 185 and captain.scrolls.size() == 1, "you lose your cargo but keep the rest")

	await _set_sail()
	enemy = main.skeletons._ships[0]
	enemy.place(main.villages()[0].harbor() + Vector3(330.0, 0.0, -60.0), 0.0)
	enemy.patrol.position = enemy.position
	main.ship.place(enemy.position + Vector3(-60.0, 0.0, 0.0), PI * 0.5)
	_check(await _until(func() -> bool: return enemy.mood == SkeletonShip.Mood.HUNT, 5.0), "it hunts you")
	_check(await _sail_to(main.villages()[0].harbor(), 60.0, 60.0), "you can get away")
	_check(await _until(func() -> bool: return enemy.prey != main.ship, 5.0), "they leave you alone near a village")


## Skeletons attack a merchant. You sink them and get paid. Then nobody helps the next one.
func rescue() -> void:
	await _set_sail()
	var captain: Captain = main.captain
	captain.upgrades.hull = 2
	captain.supplies[Captain.CANNONBALLS] = 200
	main._refit()
	var enemy: SkeletonShip = main.skeletons._ships[0]
	var merchant: MerchantShip = main.merchants._ships[0]
	merchant.place(enemy.position + Vector3(120.0, 0.0, 0.0), 0.0)
	main.ship.place(enemy.position + Vector3(0.0, 0.0, 330.0), 0.0)
	_check(await _until(func() -> bool: return enemy.prey == merchant and merchant.hunter == enemy, 5.0), "skeletons go after merchants")
	_check(await _until(func() -> bool: return merchant.hull < merchant.max_hull() or merchant.torn > 0.0, 40.0), "and hit them or their sails")
	main.ship.place(enemy.position + enemy.forward().cross(Vector3.UP) * 60.0, enemy.heading)
	var gold := captain.gold
	for i in 30 * 60:
		if main.ship in enemy.hit_by:
			break
		merchant.hull = merchant.max_hull() # so it's still there to thank you
		_fight(enemy)
		await process_frame
	_release_keys()
	enemy.hurt(999.0, merchant)
	await _wait(5)
	_check(enemy.mood == SkeletonShip.Mood.SINK, "the attacker sinks")
	_check(captain.gold >= gold + 30, "the merchant pays you for helping, even if their shot was the last (+%d gold)" % (captain.gold - gold))

	merchant.hull = 1.0
	merchant.hurt(5.0, main.ship)
	_check(merchant.hull == 1.0, "you can't sink a merchant by mistake")
	var crates: int = main.flotsam.loot.size()
	merchant.hurt(5.0, enemy)
	await _wait(3)
	_check(main.flotsam.loot.size() >= crates + 3, "a sunk merchant spills its cargo")
	_check(await _until(func() -> bool: return not merchant.visible, 30.0), "it goes under")
	_check(await _until(func() -> bool: return merchant.visible and merchant.hull == merchant.max_hull(), 90.0), "a new one sets out later")


## Watches the people in a village for a while, then through a night and a storm.
func people(number: int) -> void:
	var here: Village = main.villages()[number]
	main.spawn_at(here)
	main.weather.hour = 9.0
	main.weather.set_storm(false)
	_stand_in(here)
	var folk: Array = main.folk.locals[here.island].filter(func(local: Local) -> bool: return local is Villager)
	var before := {}
	var walked := {}
	var stuck := {}
	var longest := 0
	for person: Villager in folk:
		before[person] = person.position
		walked[person] = 0.0
		stuck[person] = 0
	for i in 30 * 150:
		await process_frame
		for person: Villager in folk:
			var step: float = (person.position - before[person]).length()
			before[person] = person.position
			walked[person] += step
			stuck[person] = stuck[person] + 1 if person.person.pose == Person.Pose.WALK and step < 0.005 else 0
			longest = maxi(longest, stuck[person])
			if person.position.y < 0.3:
				_check(false, "%s stays out of the sea (%s, on the way to %s)" % [person.spot.prompt, person.position.snappedf(0.1), person._route])
				person.position = person._home
				person._route.clear()
	var least: float = walked.values().min()
	print("  %s: everyone walked at least %d m" % [here.island.display_name, least])
	_check(least > 15.0, "everyone goes for a walk")
	_check(longest < 60, "nobody gets stuck (%d frames)" % longest)

	var neighbour: Villager
	for person: Villager in folk: # not somebody who's at a counter, or you'd talk to the shop instead
		neighbour = person
		if await _until(func() -> bool: # they may be on their way somewhere
			if person.global_position.distance_to(main.player.global_position) > 2.0:
				main.player.go_ashore(person.to_global(Vector3(0.0, 0.1, -1.6)), 0.0)
			_face(person.global_position)
			return _prompt() == person.spot.prompt, 3.0):
			break
	await _tap("use")
	await _wait(5)
	_check(main.cutscene.is_on and neighbour.person.is_acting, "you can talk to people")
	main.cutscene.stop()
	_stand_in(here)

	main.weather.hour = 21.5
	_check(await _until(func() -> bool: return folk.all(func(p: Villager) -> bool: return not p.visible), 150.0), "they go home at night")
	main.weather.hour = 8.0
	_check(await _until(func() -> bool: return folk.all(func(p: Villager) -> bool: return p.visible), 60.0), "they come out in the morning")
	await _wait(30 * 20)
	main.weather.set_storm(true)
	_check(await _until(func() -> bool: return folk.all(func(p: Villager) -> bool: return not p.visible), 90.0), "they run home in a storm")


## Runs through a day and a storm, and sails with and against the wind.
func weather() -> void:
	main.spawn_at(main.villages()[0])
	var sky: Weather = main.weather
	sky.day_minutes = 1.0
	sky.night_minutes = 0.6
	_check(await _until(func() -> bool: return sky.hour > 12.0 and sky.hour < 12.5, 100.0) and Weather.darkness < 0.05, "it's light at noon")
	_check(await _until(func() -> bool: return sky.hour < 0.5, 100.0) and Weather.darkness > 0.95, "it's dark at midnight")
	_check(await _until(func() -> bool: return sky.hour > 8.0 and sky.hour < 8.5, 100.0) and Weather.darkness < 0.05, "it gets light again")
	sky.day_minutes = 600.0

	var warnings := [0, 0]
	sky.storm_coming.connect(func() -> void: warnings[0] += 1)
	sky.thunder.connect(func(_away: float) -> void: warnings[1] += 1)
	sky._next_storm = 30.0
	_check(await _until(func() -> bool: return sky.storm >= 1.0, 90.0) and warnings[0] == 1, "you're warned before a storm")
	await _wait(30 * 30)
	_check(warnings[1] > 0, "there's thunder")
	_check(main.ocean.height_at(Vector3(400.0, 0.0, 0.0)) != 0.0, "the sea is still moving")
	_check(await _until(func() -> bool: return sky.storm <= 0.0, 260.0), "it clears up")
	_check_heard(["thunder"])

	await _set_sail()
	var speeds: Array[float] = []
	for way: float in [1.0, -1.0]: # with the wind, then against it
		main.ship.place(Vector3(60.0, 0.0, 210.0), 0.0)
		for i in 30 * 14:
			var goal := main.ship.position + Vector3(sky.wind.x, 0.0, sky.wind.y).normalized() * 200.0 * way as Vector3
			if i == 0:
				main.ship.place(main.ship.position, atan2(main.ship.position.x - goal.x, main.ship.position.z - goal.z))
			_steer(goal)
			_hold("move_forward", true)
			await process_frame
		speeds.append(main.ship.speed)
	_release_keys()
	_check(speeds[0] > speeds[1] * 1.2, "wind behind you is faster (%.1f against %.1f m/s)" % speeds)


## Chases a crab and a chicken, and waits for dolphins and a whale.
func wildlife() -> void:
	main.spawn_at(main.villages()[0])
	await _wait(5)
	var animals: Wildlife = main.wildlife
	for critters in animals._critters:
		if critters.island != main.villages()[0].island:
			continue
		var kind := "crab" if critters.kind == Critters.Kind.CRAB else "chicken"
		var critter = critters._all[0]
		main.player.go_ashore(critters.island.to_global(critters.island.on_ground(critter.spot.x, critter.spot.y) + Vector3(2.0, 0.4, 0.0)), 0.0)
		await _wait(3)
		var from: Vector2 = critter.spot
		await _wait(60)
		_check(critter.spot.distance_to(from) > 1.5, "a %s runs away from you" % kind)
		var feet: Vector3 = critters.island.on_ground(critter.spot.x, critter.spot.y)
		_check(feet.y > critters._lowest - 0.01 and feet.y < critters._highest + 0.01, "the %s stays where it belongs" % kind)

	await _set_sail()
	main.ship.place(Vector3(150.0, 0.0, 230.0), -PI * 0.5)
	animals._next_dolphins = 3.0
	animals._next_whale = 6.0
	var seen := [0, 0]
	for i in 30 * 60:
		_hold("move_forward", true)
		await process_frame
		var swimming := animals.get_children()
		seen[0] = maxi(seen[0], swimming.filter(func(animal: Node) -> bool: return animal is Dolphin).size())
		seen[1] = maxi(seen[1], swimming.filter(func(animal: Node) -> bool: return animal is Whale).size())
		if i > 300 and swimming.is_empty() and seen[1] > 0:
			break
	_release_keys()
	_check(seen[0] == 3, "dolphins swim along with you")
	_check(seen[1] == 1, "a whale comes up")
	_check(animals.get_children().is_empty(), "and they all leave again")
	_check_heard(["whale", "splash"])


## Puts you out of everyone's way, next to the smith.
func _stand_in(here: Village) -> void:
	main.player.go_ashore(here.to_global(here.smith_spot * Vector3(0.0, 0.3, 1.2)), 0.0)


## Puts you next to a treasure, and walks you up to the X.
func _follow(scroll: Scroll) -> Treasure:
	main.captain.scrolls.append(scroll)
	main.discoveries.refresh()
	var island: Island = main.world.island_named(scroll.island)
	var spot := island.to_global(scroll.spot)
	main.player.go_ashore(spot + (island.position - spot).normalized() * Vector3(6, 0, 6) + Vector3.UP * 8.0, 0.0)
	await _wait(50)
	_check(await _walk_to(spot, 15.0, 1.0), "you can walk to the X on %s" % scroll.island)
	for chest: Treasure in get_nodes_in_group("treasures"):
		if chest.scroll == scroll:
			return chest
	return null


## Digs until the skeletons notice.
func _wake() -> void:
	_hold("use", true)
	await _until(func() -> bool: return main.ambush.is_on(), 3.0)
	_hold("use", false)


func _beat_them() -> void:
	for guardian: Guardian in main.ambush.standing():
		guardian.hurt(1000.0, Vector3(1.0, 0.0, 1.0))


## One frame of a sword fight: face whoever's closest, hit them when they're close enough, and
## block when they're about to hit you.
func _duel() -> void:
	var closest: Guardian = null
	var fight: Ambush = main.party.fights.yours()
	var foes: Array[Guardian] = []
	if fight:
		foes = fight.standing()
	for guardian in foes:
		if guardian.collision_layer > 0 and (closest == null or World.flat_distance(guardian.position, main.player.position) < World.flat_distance(closest.position, main.player.position)):
			closest = guardian
	if not closest:
		_release_keys()
		return
	var away := World.flat_distance(closest.position, main.player.position)
	_face(closest.position)
	main.player.pitch = -8.0
	_hold("move_forward", away > 1.8)
	_hold("block", away < 3.0 and closest.mood == Guardian.Mood.WIND_UP and closest.person.progress > 0.6 or closest.mood == Guardian.Mood.STRIKE)
	_hold("fire", away < 2.8 and Engine.get_process_frames() % 4 < 2)


# --- The way into the mountain --------------------------------------------------------

## Looks for every line the game could ask for in story/words.txt.
func words() -> void:
	var asked_for := PackedStringArray()
	var pattern := RegEx.create_from_string("Tale\\.(?:line|lines|page)\\(\"([^\"%]+)\"[,)]")
	var folders: Array[String] = ["res://"]
	while folders:
		var folder: String = folders.pop_back()
		for inside in DirAccess.get_directories_at(folder):
			if not inside.begins_with(".") and inside != "tests":
				folders.append(folder.path_join(inside))
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "gd":
				for found in pattern.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
					asked_for.append(found.get_string(1))
	_check(asked_for.size() > 20, "the game asks for lines from it (%d)" % asked_for.size())
	const STEPS: Dictionary[String, String] = {"saltwick": "ask,dig", "gannet": "ask,hunt,carry", "heron": "ask,stones,page", "ember": "ask,riddle,answer,door,forge,page",
			"cook": "ask", "king": "knock,pieces,key,reef,page", "mountain": "beat,again,take,place", "court": "beat,again,take,place",
			"start": "hello,patch,gun,map,sail,dig,fight,haul,sell,buy,join", "crew": "find,aboard,brig,more"}
	for job in STEPS:
		asked_for.append("quest.%s.title" % job)
		for step in STEPS[job].split(","):
			asked_for.append("quest.%s.%s" % [job, step])
	for page in Quests.FIVE:
		asked_for.append_array(["page.%d" % (page + 1), "page.%d.title" % (page + 1)])
	const SAID: Dictionary[String, String] = {"pell": "early,hello,dig,after,totems", "ines": "early,hello,hunt,carry,open,after,totems", "anselm": "early,hello,stones,after,totems",
			"granny": "early,riddle,hint.1,hint.2,door,hammer,page.7,page.9,king,pieces.1,pieces.2,key,reef,after.1,after.2,totems", "wick": "map,before,ask,after,totems,tips",
			"mags": "hello,patch,gun,map,dig,sell,again,join,shout.patched,shout.hit", "cobb": "early,hello,full", "sal": "early,hello,full", "tobias": "early,hello,full", "edda": "early,hello,full",
			"knack": "mags,cobb,sal,tobias,edda,tull,tull.home", "tull": "knock,piece.1,piece.2,piece.3,door,home,deck,village", "crew": "legend", "lesson": "patch,gun,sail,dig,haul,sell,buy",
			"stones": "1,2,3,4", "page.11": "one,one.title,two,two.title", "totem": "asleep,stuck,wakes,free,set.1,set.2"}
	for who in SAID:
		for what in SAID[who].split(","):
			asked_for.append("%s.%s" % [who, what])
	for title in asked_for:
		_check(Tale.has(title) and Tale.page(title) != "", "there's something under [%s]" % title)
	_check(Tale.line("quest.king.pieces", {"count": 1, "all": 3}).contains("1/3"), "it can fill in numbers")
	_check("nothing under [nonsense]" in Tale.line("nonsense"), "and a missing line doesn't stop the game")
	var font: Font = load("res://ui/theme.tres").default_font if load("res://ui/theme.tres").default_font else ThemeDB.fallback_font
	for title: String in Tale._words: # a speech bubble can't be wider than the screen
		if title.get_slice(".", 0) in SAID and not title.begins_with("page"):
			for line in Tale.scene(title):
				var rows := 0
				for part in line.text.split("\n"):
					rows += ceili(font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x / (1280.0 - Cutscene.MARGIN * 2.0 - 10.0))
				_check(rows <= 2, "this fits on the screen: %s" % line.text)
				_check(line.sees in ["", "back", "black"] + Vision.ALL, "there's something to see for \"%s\"" % line.sees)
				_check(not line.text.contains("("), "that's something people can do: %s" % line.text)


## Half a second of nothing, somebody talking for a second, a breath, another second of talking, and nothing again.
func _pretend_recording(loud: float) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(int(3.6 * 22050) * 2)
	for i in int(3.6 * 22050):
		var time := i / 22050.0
		var is_talking := (time > 0.5 and time < 1.5) or (time > 2.1 and time < 3.1)
		data.encode_s16(i * 2, int(sin(time * TAU * 180.0) * 32000.0 * loud) if is_talking else 0)
	sound.data = data
	return sound


## Hearing people, if somebody's recorded them.
func voices() -> void:
	var desk: Control = load("res://voices/voice_desk.gd").new()
	desk._prepare()
	var lines := 0
	for who: String in desk._actors:
		for scene: Dictionary in desk._script_for(who):
			for row: Variant in scene.rows:
				for cue: Variant in row.cues:
					lines += 1
					if Voices.number(who, cue.text) != cue.number:
						_check(false, "%s %d has a number. Run voices/voice_desk.tscn: %s" % [who, cue.number, cue.text])
	_check(lines > 200 and desk._actors.size() == 11, "every line has a number (%d lines)" % lines)
	desk.free()

	# What they say depends on where you start, and there has to be a number for all of it.
	var captain: Captain = main.captain
	var opening_of: Opening = main.opening
	for town: Village in main.villages():
		captain.start = town.island.display_name
		captain.lesson = "map"
		opening_of._next_map = null
		var names := opening_of.names()
		names.holes = 2
		for title: String in ["mags.hello", "mags.map", "mags.dig", "mags.again", "mags.join", "crew.legend"]:
			for line in Tale.scene(title, names):
				if line.text != "" and line.who != Cutscene.YOU:
					var who: String = opening_of.second().id if line.who == "MATE" else "mags"
					_check(Voices.number(who, line.text) > 0, "%s has a number for this in %s: %s" % [who, captain.start, line.text])
		captain.crew.assign(["mags", opening_of.second().id])
		main._refit()
		await _wait(3)
		main._play_aboard("crew.legend", names, Callable())
		_check(main.cutscene._cast["MATE"].voice == opening_of.second().id and main.cutscene._cast["MAGS"].voice == "mags", "%s has their own voice" % opening_of.second().called)
		main.cutscene.stop()
	opening_of._next_map = null
	captain.lesson = ""
	captain.crew.clear()
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(3)
	main._refit()
	main.folk.send_guide_to(main.villages()[0])
	await _wait(3)

	# Two people with very different microphones.
	for take: Array in [[1, 0.9], [2, 0.03]]:
		ResourceSaver.save(_pretend_recording(take[1]), "user://voice_%d.res" % take[0])
	var quiet := Recording.of(load("user://voice_2.res"))
	var loud := Recording.of(load("user://voice_1.res"))
	_check(absf(loud.start - 0.45) < 0.08 and absf(loud.length - 2.75) < 0.2, "the silence at the ends doesn't count (%.2f, %.2f)" % [loud.start, loud.length])
	_check(absf(quiet.loudness * quiet.gain - loud.loudness * loud.gain) < 0.01, "everybody's as loud as each other (%.2f, %.2f)" % [quiet.gain, loud.gain])
	_check(loud.mouth(0.5) > 0.4 and loud.mouth(1.35) == 0.0 and loud.mouth(2.0) > 0.4, "their mouth's shut while they breathe")
	_check(absf(loud.told(1.35) - 0.5) < 0.08 and loud.told(9.0) == 1.0, "and the words wait for them")
	Voices.files("mags").clear()
	Voices.files("mags")[1] = "user://voice_1.res"
	Voices.files("mags")[14] = "user://voice_2.res"
	var mags: Storyteller = main.quests.tellers["mags"]
	main.player.go_ashore(mags.to_global(Vector3(0.0, 0.1, -1.6)), 0.0)
	await _wait(3)
	main.quests.tell("mags", "hello", Callable(), {"holes": 2})
	var scene: Cutscene = main.cutscene
	await _wait(6)
	_check(scene._at == 1 and scene.is_speaking() and scene._voice.playing and scene._voice.bus == "Voices", "you can hear her")
	_check(main.sounds.is_hushed, "and the sea's a bit quieter")
	var lasted := 0
	var open := 0.0
	while scene._at == 1 and lasted < 300:
		await process_frame
		lasted += 1
		open = maxf(open, mags.person.mouth)
	_check(lasted > 80 and lasted < 110, "the line lasts as long as the recording (%d frames)" % lasted)
	_check(open > 0.4, "her mouth moves")
	_check(scene._at == 2 and not scene.is_speaking() and scene._voice == null and scene.is_on, "a line that nobody's recorded still works")
	scene.stop()
	_check(not main.cutscene.is_speaking() and mags.person.mouth < 0.0, "then she's quiet")
	mags.say(Tale.line("mags.shout.patched"), 1.0)
	await _wait(25)
	_check(mags._voice and mags._voice.playing and mags.person.mouth > 0.2 and mags.is_talking(), "you can hear her shout")
	await _wait(100)
	_check(mags._recording == null and mags.person.mouth < 0.0, "and then she stops")
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Voices"), 0.0)
	_check(Voices.find("mags", Tale.as_line(Tale.lines("mags.hello")[1]).text) == null, "with the voices turned off you've got time to read")
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Voices"), 0.64)
	Voices.forget()
	for take: int in [1, 2]:
		DirAccess.remove_absolute("user://voice_%d.res" % take)


## Everything Mags teaches you, from waking up to the story of the Everburning.
func opening(number: int) -> void:
	var captain: Captain = main.captain
	var player: Player = main.player
	var ship: Ship = main.ship
	var quests: Quests = main.quests
	var start: Opening = main.opening
	var town: Village = main.villages()[number]
	captain.crew.clear()
	captain.lesson = "hello"
	captain.has_journal = false
	main._refit()
	main.spawn_menu.spawned.emit(town)
	await _wait(3)
	_check(main.cutscene.is_on and player.frozen and captain.start == town.island.display_name, "it starts with a scene, in %s" % captain.start)
	_check(main.cutscene._vision is RowingVision and main.weather.pretend_hour > 0.0, "about the night she found you")
	if number == 0:
		_check(await _until(func() -> bool: return not main.cutscene.is_on, 150.0), "it plays by itself")
	else:
		_hold("use", true)
		_check(await _until(func() -> bool: return not main.cutscene.is_on, 3.0), "you can skip it")
		_hold("use", false)
	_check(main.weather.pretend_hour < 0.0 and captain.lesson == "patch", "then it's the present again")
	_check(await _until(func() -> bool: return main.journal.visible and main.journal._is_intro, 2.0), "and you've got a book")
	_press_key("use")
	await _wait(3)
	_press_key("journal")
	await _wait(5)
	_check(not player.frozen and quests.tracked() == Quests.Job.START and "2" in quests.words(), "you've got two holes to patch (%s)" % quests.words())
	_check(quests.open_jobs() == ([Quests.Job.START] as Array[Quests.Job]), "and nothing else to do yet")
	for who: String in ["pell", "ines", "anselm", "granny"]:
		if quests.tellers[who].get_parent() == town.island:
			quests.tellers[who].asked.emit()
			_check(main.cutscene.is_on and captain.asked.is_empty() and captain.riddles == 0, "%s hasn't got anything for you yet" % who)
			main.cutscene.stop()
	_check(ship.people.is_empty() and await _walk_aboard(), "you go aboard, all by yourself")
	for i in 2:
		var place := 0
		while ship.breached & 1 << place == 0:
			place += 1
		_check(await _walk_on_deck(ship.breaches.place_of(place), 1.2), "you can get to a hole")
		_look_down_at(ship.to_global(ship.breaches.place_of(place)))
		_hold("use", true)
		await _until(func() -> bool: return ship.breached & 1 << place == 0, 4.0)
		_hold("use", false)
		await _wait(2)
	_check(captain.lesson == "gun" and quests.tellers["mags"].is_talking(), "she's seen that")

	await _wait(3)
	var barrel: PracticeBarrel = start._barrel
	_check(barrel != null and main.world.height_at(barrel.position) < -1.0 and not barrel.is_queued_for_deletion(), "there's a barrel out there, %d m away" % World.flat_distance(barrel.position, ship.position))
	var gun := ship.model.cannons.find(signf(ship.to_local(barrel.position).x), 0)
	_check(await _walk_on_deck(ship.model.cannons.stand(gun), 0.5), "you can walk to a cannon")
	_face(ship.to_global(ship.model.cannons.muzzle(gun)))
	_check(await _press_for("Take the cannon"), "and take it")
	for shot in 8:
		if captain.lesson != "gun":
			break
		for i in 200: # turn it until the ring's on the barrel
			var ring: Vector3 = main.gunner._line._ring.global_position
			var from := ship.to_global(ship.model.cannons.muzzle(gun))
			if main.hud.reticle._on_target and i > 5:
				break
			var off := (barrel.position - from) * Vector3(1, 0, 1)
			var aims := (ring - from) * Vector3(1, 0, 1)
			player.yaw += rad_to_deg(aims.signed_angle_to(off, Vector3.UP)) * 0.3
			player.pitch += clampf(off.length() - aims.length(), -8.0, 8.0) * 0.06
			await process_frame
		await _tap("fire")
		await _until(func() -> bool: return captain.lesson != "gun", 4.0)
	_check(captain.lesson == "map" and captain.supplies[Captain.CANNONBALLS] >= 8, "you can hit it (%d balls left)" % captain.supplies[Captain.CANNONBALLS])
	await _tap("use")
	_check(await _walk_ashore(), "you can go back to her")
	_check(await _go_to(town, town.guide_spot() * Vector3(0.0, 0.0, 1.9)), "she's on the pier")
	_face(quests.tellers["mags"].global_position)
	_check(await _press_for("Talk to Mags Tarrow") and await _hear_out("mags"), "she's got something for you")
	_check(captain.lesson == "dig" and captain.scrolls.size() == 1 and captain.scrolls[0].level == 1, "a map")
	var scroll := captain.scrolls[0]
	var island: Island = main.world.island_named(scroll.island)
	_check(start.step() == "sail" and scroll.island in quests.words(), "to %s, %d m from here" % [scroll.island, World.flat_distance(island.position, town.island.position)])
	main.open_spawn_menu()
	_check(main.spawn_menu.village == town, "if your ship goes down, you're back here")
	main.spawn_menu.spawned.emit(town)
	await _wait(5)
	_check(not main.cutscene.is_on and not player.frozen and ship.breached == 0, "without starting again")

	var enemy: SkeletonShip = main.skeletons._ships[0]
	main.moored_at = null
	ship.place(enemy.position + Vector3(70.0, 0.0, 0.0), 0.0)
	player.board(ship.model.eye, ship)
	await _wait(60)
	_check(start.is_harmless() and enemy.prey != ship and enemy.is_afloat(), "skeletons don't bother with you")
	ship.place(town.berth(ship.type, 0) + Vector3(0.0, 0.0, 0.0), 0.0)
	var spot := island.to_global(scroll.spot)
	main.player.go_ashore(spot + (island.position - spot).normalized() * Vector3(6, 0, 6) + Vector3.UP * 8.0, 0.0)
	await _wait(50)
	_check(start.step() == "dig", "you're there")
	_check(await _walk_to(spot, 15.0, 1.0), "you can walk to the X")
	await _wake()
	_check(start.step() == "fight", "somebody objects")
	_check(await _until(func() -> bool: return main.ambush.standing().size() == 3, 6.0), "three of them")
	_beat_them()
	await _until(func() -> bool: return not main.ambush.is_on(), 8.0)
	await _walk_to(spot, 15.0, 1.0)
	_hold("use", true)
	await _wait(85)
	_hold("use", false)
	await _wait(20)
	_check(start.step() == "haul" and not main.porter.burdens.is_empty(), "you've got a chest to carry (%s)" % start.step())
	var burden: Burden = main.porter.burdens[-1]
	var worth := burden.prize.worth
	await _walk_to(burden.global_position, 6.0, 1.2)
	_face(burden.global_position)
	_check(await _press_for("Pick up the sailor's chest"), "you pick it up")
	main.porter.let_go()
	captain.shelve(Prize.chest(worth))
	await _wait(3)
	_check(start.step() == "sell", "now it has to be sold")
	main.spawn_menu.spawned.emit(town)
	await _wait(5)
	await _go_to(town, town.trader_spot * Vector3(0.0, 0.0, 2.3))
	_check(await _press_for("Talk to the trader"), "to the trader")
	main.market.get_node("%SellAll").pressed.emit()
	main.market.leave()
	await _wait(3)
	_check(captain.gold >= 30 + worth and captain.lesson == "join", "you've made some money (%d gold)" % captain.gold)

	await _go_to(town, town.guide_spot() * Vector3(0.0, 0.0, 1.9))
	_face(quests.tellers["mags"].global_position)
	_check(await _press_for("Talk to Mags Tarrow") and await _hear_out("mags"), "she's seen it")
	_check(captain.crew == (["mags"] as Array[String]) and ship.people.size() == 1 and captain.lesson == "find", "she joins you")
	_check(not quests.tellers["mags"].visible and ship.crewed(1.0).size() == 1, "she's on board, and fires one cannon")
	var second := start.second()
	var teller := quests.tellers[second.id]
	_check(quests.tracked() == Quests.Job.CREW and second.called in quests.words(), "%s is next" % second.called)
	_check(await _go_to(town, town.hand_spot * Vector3(0.0, 0.0, 2.0)), "you can walk there")
	_face(teller.global_position)
	_check(await _press_for("Talk to %s" % second.called) and await _hear_out(second.id), "you ask")
	_check(captain.crew.size() == 2 and ship.people.size() == 2 and captain.lesson == "aboard", "and there are three of you")
	_check(await _go_to(town, town.to_local(town.arrival(ship.type))) and await _walk_aboard(), "you go aboard")
	_check(await _until(func() -> bool: return main.cutscene.is_on, 4.0), "they've got a story for you")
	var crew_of: Dictionary = main.cutscene._cast
	_check(crew_of.size() == 3 and crew_of.values().all(func(who: Person) -> bool: return crew_of.values().all(func(other: Person) -> bool: return who == other or who.global_position.distance_to(other.global_position) > 0.7)), "the three of you have room on deck")
	var seen := {}
	for i in 200:
		if not main.cutscene.is_on:
			break
		if main.cutscene._vision:
			seen[main.cutscene._vision.part] = true
		await _wait(8)
		if main.cutscene.is_on:
			await _tap("use")
	_check(seen.size() == 3 and not main.cutscene.is_on and captain.lesson == "", "about a ship that burns (%s)" % ", ".join(seen.keys()))
	await _wait(3)
	_check(quests.tracked() == Quests.Job.EMBER and quests.step(Quests.Job.EMBER) == "ask", "and somebody who knows more")
	_check(quests.step(Quests.Job.CREW) == "brig" and "500" in quests.words(Quests.Job.CREW), "and you need a bigger ship")
	_check(quests.open_jobs().size() == 5, "now there's plenty to do")

	var other := Shipmate.living_in(main.villages()[(number + 1) % 4].island.display_name)
	quests.tellers[other.id].asked.emit()
	_check(main.cutscene.is_on and await _hear_out(other.id) and other.id not in captain.crew, "there's no bunk for %s" % other.called)
	captain.gold = 600
	captain.take_ship(main.shipyard.ships[1])
	main._refit()
	_check(quests.step(Quests.Job.CREW) == "more", "on a brig there are two more bunks")
	quests.tellers[other.id].asked.emit()
	_check(await _hear_out(other.id) and other.id in captain.crew and ship.people.size() == 3, "so now there is")
	main._save()
	var again: Captain = ResourceLoader.load(main.save_file, "", ResourceLoader.CACHE_MODE_IGNORE)
	_check(again.crew.size() == 3 and again.lesson == "" and again.start == captain.start, "it remembers all that")


## Ambrose Tull knocks on your ship at night, shows you his shadow play, and points you to all three pieces of the key.
func doorman() -> void:
	var captain: Captain = main.captain
	var ship: Ship = main.ship
	var player: Player = main.player
	var quests: Quests = main.quests
	var him: Doorman = main.doorman
	captain.crew.assign(["mags", "cobb"])
	main._refit()
	await _set_sail()
	main.weather.hour = 12.0
	_check(quests.step(Quests.Job.KING) == "", "nobody knocks before you've used the hammer")
	captain.gear.append(Smithing.HAMMER)
	captain.has_forged = true
	_check(quests.step(Quests.Job.KING) == "knock", "then something starts following you")
	var open_sea := Vector3(-950.0, 0.0, 950.0)
	ship.place(open_sea, 0.0)
	ship.anchored = true
	player.board(ship.model.gangway * Vector3(0.3, 1.0, 1.0), ship)
	await _wait(30 * 20)
	_check(not him.is_knocking(), "but not in the daytime")
	main.weather.hour = 23.0
	_check(await _until(him.is_knocking, 30.0), "at night there's a knock on the hull")
	await _wait(3)
	_check(_prompt() == "See who's knocking", "at the ladder (%s)" % _prompt())
	_press_key("use")
	await _wait(2)
	_release_keys()
	_check(main.cutscene.is_on and main.cutscene._cast.has("TULL") and main.cutscene._cast.has("MAGS") and not main.cutscene._cast.has("MATE"), "it's somebody very polite")
	main.cutscene.stop()
	await _wait(5)
	_check(Shipmate.DOORMAN not in captain.crew and him.is_knocking() and ship.find_children("*", "Person", false, false).size() == 2, "if something stops him, he goes on knocking")
	him.answer()
	var seen := {}
	var same := {}
	for i in 200:
		if not main.cutscene.is_on:
			break
		if main.cutscene._vision:
			seen[main.cutscene._vision.part] = true
			same[main.cutscene._vision] = true
			_check(main.cutscene._vision is SailVision and not ship.people[1].visible, "on your sail, with everybody sitting down")
		await _wait(8)
		if main.cutscene.is_on:
			await _tap("use")
	_check(seen.size() == 5 and same.size() == 1, "he tells it in shadows (%s)" % ", ".join(seen.keys()))
	await _wait(5)
	_check(captain.crew == (["mags", "cobb", "tull"] as Array[String]) and ship.people.size() == 3 and ship.people[1].visible and not captain.has_free_berth(), "now he's with you, and he doesn't need a bunk")
	_check(ship.crewed(1.0).size() == 2 and ship.mender() == 1 and not ship.has_knack(Shipmate.Knack.NIGHTS), "he isn't much help yet")
	_check(quests.step(Quests.Job.KING) == "pieces" and quests.tracked() == Quests.Job.KING and quests.place_of(Quests.Job.KING) == Vector3.INF, "and there's nothing on your compass")

	heard.clear()
	for number in 3:
		await _until(func() -> bool: return is_finite(ship.lookout), 2.0)
		var goal := him.target()
		if goal == Vector3.INF:
			_check(false, "he knows where to go")
			return
		_check(World.flat_distance(goal, ship.position) > Doorman.LEAST * 0.9, "piece %d is %d m away" % [number + 1, World.flat_distance(goal, ship.position)])
		_check(await _until(func() -> bool: return ship.doorman().pose == Person.Pose.POINT, 15.0), "he's pointing")
		await _wait(30)
		var arm := -ship.doorman().global_basis.z
		_check(rad_to_deg(arm.angle_to(ship.position.direction_to(goal * Vector3(1, 0, 1) + Vector3.UP * ship.position.y))) < 12.0, "the right way")
		_check(Doorman.chatter_every(500.0) > Doorman.chatter_every(200.0) + 1.0 and Doorman.chatter_every(70.0) < 0.2, "his teeth are worse when you're close")
		ship.place(goal + Vector3(50.0, 0.0, 0.0), 0.0)
		ship.anchored = true
		_check(await _until(func() -> bool: return main.drowned.wrecks.any(func(each: SunkenWreck) -> bool: return World.flat_distance(each.position, ship.position) < 75.0), 2.0), "when you're there, she comes up")
		_check(World.flat_distance(main.drowned.wrecks[-1].position, ship.position) > 45.0 and absf(ship.to_local(main.drowned.wrecks[-1].position).x) > 20.0, "but not right in front of you")
		var wreck: SunkenWreck = main.drowned.wrecks[-1]
		_check(await _until(wreck.is_up, 12.0) and wreck.piece.enabled, "with a captain who's still holding on to it")
		wreck.piece.used.emit()
		_check(quests.pieces() == number + 1, "that's piece %d" % (number + 1))
		_check(await _until(func() -> bool: return main.cutscene.is_on, 5.0), "he knew them")
		_hold("use", true)
		await _until(func() -> bool: return not main.cutscene.is_on, 3.0)
		_hold("use", false)
		main.drowned.clear()
		await _wait(5)
		_check("tull.piece.%d" % (number + 1) in captain.heard and him.wants_to_say() == "", "and he only says it once")
	_check_heard(["rattle"])
	_check(quests.step(Quests.Job.KING) == "key" and not is_finite(ship.lookout), "three pieces, and his teeth have stopped")

	captain.stuff.clear()
	captain.take_scroll_to(Quests.DROWNED)
	await _wait(5)
	_check(quests.step(Quests.Job.KING) == "reef" and is_finite(ship.lookout), "with the key, he points at Crown Reef")
	ship.place(him.target() + Vector3(-250.0, 0.0, 0.0), 0.0)
	_check(await _until(func() -> bool: return main.cutscene.is_on, 5.0), "he's been practising something")
	main.cutscene._finish()
	captain.beaten[Quests.DROWNED] = 1
	captain.been_to.append(Quests.DROWNED)
	captain.pages.append(9)
	captain.dungeon_scrolls.clear()
	ship.place(open_sea, 0.0)
	_check(await _until(func() -> bool: return main.cutscene.is_on, 5.0), "when you come back he asks if there was a message")
	main.cutscene._finish()
	await _wait(5)
	_check(Doorman.is_home(captain) and ship.has_knack(Shipmate.Knack.NIGHTS) and ship.free_hands() == 3, "so he stays, and learns to fire a cannon")
	_check(quests.step(Quests.Job.COURT) == "again" and is_finite(ship.lookout), "and he can find you another key")
	player.board(ship.to_local(ship.doorman().to_global(Vector3(0.0, 0.0, -1.1))), ship)
	await _wait(2)
	_face(ship.doorman().global_position)
	await _wait(2)
	_check(await _press_for("Talk to Ambrose") and main.cutscene.is_on and main.cutscene._at == 0, "you can talk to your crew")
	main._save()
	var again: Captain = ResourceLoader.load(main.save_file, "", ResourceLoader.CACHE_MODE_IGNORE)
	_check(again.heard.size() == 6 and "tull" in again.crew, "it remembers all that")


## Reads the journal from front to back, and picks a quest.
func journal() -> void:
	main.captain.has_journal = false
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(25)
	var journal: Journal = main.journal
	var quests: Quests = main.quests
	_check(journal.visible and journal._is_intro and paused and main.player.frozen, "the first thing you see is who you are")
	_press_key("use")
	await _wait(3)
	_check(journal.visible and not journal._is_intro and journal.spread == 0, "then your captain's journal")
	_check(journal._jobs.size() == 5 and quests.tracked() == Quests.Job.SALTWICK, "with somebody to ask in every village, and the closest one first")
	_press_key("move_back")
	await _wait(3)
	_check(quests.tracked() == Quests.Job.GANNET and main.captain.tracking == Quests.Job.GANNET, "S picks the next one")
	for page in 8:
		_press_key("move_right")
		await _wait(3)
	_check(journal.spread == Journal.LAST_SPREAD, "D turns the pages, all the way to the back")
	_press_key("move_left")
	await _wait(3)
	_check(journal.spread == Journal.LAST_SPREAD - 1, "A turns them back")
	_press_key("journal")
	await _wait(5)
	_check(not journal.visible and not paused and not main.player.frozen and main.captain.has_journal, "J closes it")
	_check("Ines" in main.hud.get_node("%QuestText").text, "what you picked is in the corner of the screen")
	_check(quests.compass_marks(main.player.global_position).any(func(mark: Dictionary) -> bool: return mark.label == "Ines Marrow"), "and on your compass")
	_press_key("journal")
	await _wait(3)
	_check(journal.visible and journal.spread == 0, "J opens it again")
	journal.close()
	await _wait(3)
	main._save()
	var again: Captain = Captain.load_or_start(main.save_file, main.first_ship, main.first_gear)
	_check(again.has_journal and again.tracking == Quests.Job.GANNET, "it remembers all that")


## Does what Tam Pell, Ines Marrow, Brother Anselm and Wick want, and gets a page from each of them.
func story() -> void:
	var captain: Captain = main.captain
	var quests: Quests = main.quests
	var player: Player = main.player
	# A box on Broken Keel.
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	for i in 3:
		captain.scrolls.append(main.world.bury_treasure(captain.scrolls))
	main.discoveries.refresh()
	_check(await _talk_to("pell", "Talk to Tam Pell"), "Tam Pell has a lot to say")
	_check(captain.bells_map() != null and captain.scrolls.size() == 4 and not captain.can_buy_scroll(), "he gives you Captain Bell's map, even if you've got three already")
	_check(captain.bells_map().island == "Broken Keel" and quests.step(Quests.Job.SALTWICK) == "dig", "it leads to Broken Keel")
	var islands := {}
	for scroll in captain.scrolls:
		islands[scroll.island] = true
	_check(islands.size() == 4, "and no other treasure is on the same island")
	_press_key("map")
	await _wait(3)
	_check(main.map_screen.visible, "all of them fit on the map")
	main.map_screen.close()
	await _wait(3)
	var bells := captain.bells_map()
	var chest: Treasure = main.discoveries._treasures.filter(func(treasure: Treasure) -> bool: return treasure.scroll == bells)[0]
	player.go_ashore(chest.to_global(Vector3(0.0, 0.5, 1.0)), 0.0)
	await _wait(10)
	_face(chest.global_position)
	await _wake()
	main.fighter.health = 1000.0
	_check(await _until(func() -> bool: return main.ambush.standing().size() > 0, 12.0), "somebody's sitting on it")
	_check(await _until(func() -> bool:
		_beat_them()
		return chest.is_safe, 40.0), "you can beat them")
	await _walk_to(chest.position, 15.0, 1.0)
	_hold("use", true)
	await _wait(85)
	_hold("use", false)
	_check(quests.has_page(3) and captain.bells_map() == null, "there's a page in the box")
	_check(await _until(func() -> bool: return main.journal.visible, 5.0) and main.journal.spread == 1, "and the journal opens there")
	main.journal.close()
	await _wait(3)
	_check(quests.step(Quests.Job.SALTWICK) == "", "that's Saltwick done")

	# A strongbox that somebody's stolen.
	main.porter.clear_dungeon()
	var widow: SkeletonShip = main.skeletons._ships.filter(func(ship: SkeletonShip) -> bool: return ship.patrol.part == Quests.WIDOW)[0]
	_check(not widow.visible, "the Grinning Widow isn't there until somebody's looking for her")
	_check(await _talk_to("ines", "Talk to Ines Marrow"), "Ines Marrow tells you about her")
	main.ship.place(Vector3(0.0, 0.0, 450.0), 0.0)
	main.moored_at = null
	_check(await _until(func() -> bool: return widow.visible, 5.0), "and then she's there")
	_check(quests.place_of(Quests.Job.GANNET).distance_to(widow.position) < 5.0, "the compass follows her around")
	player.board(main.ship.model.eye)
	await _wait(3)
	main.ship.place(widow.position + Vector3(70.0, 0.0, 0.0), 0.0)
	widow.hull = 0.0
	_check(await _until(func() -> bool: return main.porter.burdens.any(func(burden: Burden) -> bool: return burden.prize.good == Wares.STRONGBOX), 5.0), "sink her and the strongbox floats up")
	_check(quests.step(Quests.Job.GANNET) == "carry", "you need to get it home")
	var box: Burden = main.porter.burdens.filter(func(burden: Burden) -> bool: return burden.prize.good == Wares.STRONGBOX)[0]
	main.ship.place(box.global_position + Vector3(3.0, 0.0, 0.0), 0.0)
	_check(await _until(func() -> bool: return captain.shelves.any(main._is_strongbox), 5.0), "your crew pulls it out of the water")
	await _wait(30)
	main._save()
	_check(not main._is_box_about() == false and not main.skeletons._is_time_for(widow.patrol), "she won't be back as long as you've got it")
	var cove: Village = main.villages()[1]
	main.spawn_at(cove)
	await _wait(5)
	main._open_market(cove)
	main.market.get_node("%SellAll").pressed.emit()
	_check(captain.shelves.size() == 1 and main._is_strongbox(captain.shelves[0]), "no trader wants it")
	main.market.leave()
	await _wait(3)
	_check(await _talk_to("ines", "Talk to Ines Marrow") and not quests.has_page(4), "she can't open it from a hundred metres away")
	player.board(main.ship.gangway())
	await _wait(5)
	_check(await _to_the_shelves(), "you can walk to your shelves")
	_check(await _press_for("Take Captain Bell's strongbox off the shelf") and main.porter.yours != null, "and take it in your arms")
	var gold := captain.gold
	_check(await _talk_to("ines", "Talk to Ines Marrow"), "she opens it")
	await _wait(20)
	_check(quests.has_page(4) and captain.gold == gold + Quests.INES_PAYS and main.porter.yours == null, "there's a page and %d gold for you" % Quests.INES_PAYS)
	main.journal.close()
	await _wait(3)

	# Four stones at night.
	_check(await _talk_to("anselm", "Talk to Brother Anselm"), "Brother Anselm sends you to the Whispering Stones")
	await _wait(3)
	var stones := quests.stones
	main.weather.hour = 13.0
	_check(await _touch(Stones.FALLEN) and stones.woken == 0, "they're only stones in the daytime")
	main.weather.hour = 22.0
	await _touch(Stones.FALLEN)
	await _touch(Stones.HOLED)
	_check(stones.woken == 2, "at night they wake up")
	await _touch(3)
	_check(stones.woken == 0, "if you touch the wrong one you have to start again")
	for stone in Stones.ORDER:
		_check(await _touch(stone), "you can touch stone %d" % stone)
	_check(stones.is_open() and quests.step(Quests.Job.HERON) == "page", "wake all four and the altar opens")
	player.go_ashore(stones.to_global(Vector3(0.0, 1.0, 2.6)), 0.0)
	await _wait(15)
	_check(await _press_for("Take the page") and quests.has_page(5) and stones.woken == 0, "there's a page inside")
	_check(await _until(func() -> bool: return main.journal.visible, 5.0), "which you can read")
	main.journal.close()
	await _wait(3)
	_check(quests.open_jobs() == ([Quests.Job.EMBER, Quests.Job.CREW] as Array[Quests.Job]), "and only Port Ember is left")

	# The cook.
	captain.met_castaway = true
	captain.pages.append(7)
	await _wait(3)
	_check(quests.tracked() == Quests.Job.COOK, "the page in the mountain is about him")
	_check(await _talk_to("wick", "Talk to the castaway"), "he remembers you")
	await _wait(20)
	_check(quests.has_page(8) and quests.tellers["wick"].prompt == Castaway.FRIEND, "he has a page too, and a name")
	main.journal.close()
	await _wait(3)
	captain.pages.append_array([6, 9])
	await _wait(3)
	_check(Quests.TORN.all(quests.has_page) and quests.open_jobs() == ([Quests.Job.EMBER, Quests.Job.CREW] as Array[Quests.Job]), "once you've got every page, there's only the smith left")
	_check_heard(["paper", "chime", "rumble"])


## Goes up to somebody in the story and hears everything they've got to say.
func _talk_to(who: String, offer: String) -> bool:
	var teller: Storyteller = main.quests.tellers[who]
	var at := teller.global_transform * Vector3(0.1, 0.4, -2.0)
	if main.porter.yours == null:
		main.player.go_ashore(at, 0.0)
	else: # without letting go of anything
		main.player.go_ashore(at, 0.0)
	await _wait(12)
	_face(teller.global_position)
	if not await _press_for(offer):
		return false
	return await _hear_out(who)


## Keeps pressing E until they're done.
func _hear_out(who: String) -> bool:
	var teller: Storyteller = main.quests.tellers[who]
	if not teller.is_telling():
		return false
	for i in 120:
		await _wait(8)
		if not main.cutscene.is_on:
			await _wait(4)
			return true
		await _tap("use")
	return false


func _touch(stone: int) -> bool:
	var spot: Spot = main.quests.stones._touch_spots[stone]
	var middle: Vector3 = main.quests.stones.global_position
	var out := (spot.global_position - middle) * Vector3(1, 0, 1)
	var side := 1.0 if stone == Stones.TURNED else -1.0
	var island: Island = main.world.nearest_island(spot.global_position)
	var at := spot.global_position + out.normalized() * 1.1 * side
	main.player.go_ashore(Vector3(at.x, island.height_at(at) + 0.6, at.z), 0.0)
	await _wait(12)
	_face(spot.global_position)
	return await _press_for("Touch the stone")


## Listens to Granny Brine, works out the riddle and does what it says.
func quest() -> void:
	var town: Village = main.villages()[2]
	main.spawn_menu.spawned.emit(town)
	await _wait(5)
	var captain: Captain = main.captain
	var quests: Quests = main.quests
	var granny := quests.tellers["granny"]
	_check(quests.step(Quests.Job.EMBER) == "ask" and "Port Ember" in main.hud.get_node("%QuestText").text, "you start with whoever's closest")
	_check(not quests.compass_marks(main.player.global_position).is_empty(), "she's on your compass when you're close")
	await _go_to(town, town.story_spot * Vector3(-0.3, 0.0, 2.6))
	_check(await _press_for("Listen to Granny Brine") and granny.is_telling(), "you can listen to her")
	await _wait(30 * 4)
	_check(granny.is_telling() and captain.riddles == 0, "it takes a while")
	_check(main.player.frozen and not main.hud.visible and main.cutscene.camera.current, "and you watch it from the outside")
	main.fighter.take_blow(50.0, main.player.global_position + Vector3.FORWARD, false)
	_check(main.fighter.health == Fighter.FULL_HEALTH, "nothing can hurt you meanwhile")
	main.cutscene.stop()
	await _wait(5)
	_check(not granny.is_telling() and captain.riddles == 0 and not main.player.frozen and main.hud.visible and main.player.camera.current, "if something stops her, you haven't heard it")
	await _go_to(town, town.story_spot * Vector3(-0.3, 0.0, 2.6))
	await _press_for("Listen to Granny Brine")
	_check(await _until(func() -> bool: return not granny.is_telling(), 150.0), "she tells you all of it by herself")
	await _wait(3)
	_check(captain.riddles == 1 and quests.step(Quests.Job.EMBER) == "riddle" and "nobody" in quests.words(), "now you've got a riddle")
	_check(quests.place_of(Quests.Job.EMBER) == Vector3.INF, "but nobody tells you what it means")
	await _wait(20)
	_check(quests.has_page(6) and main.journal.visible and main.journal.spread == 3, "and a page of the journal, which opens by itself")
	_press_key("use")
	await _wait(3)
	_check(not main.journal.visible and not paused and not main.player.frozen, "E closes it")
	for hint in Quests.HINTS:
		await _press_for("Listen to Granny Brine")
		await _hear_out("granny")
	_check(captain.riddles == 3 and "midnight" in quests.words(), "unless you ask her twice")
	_check(quests.compass_marks(main.player.global_position).any(func(mark: Dictionary) -> bool: return "smokes" in mark.label), "and then it's on your compass")

	var burning: SkeletonShip = main.skeletons._ships.filter(func(ship: SkeletonShip) -> bool: return ship.patrol.is_burning)[0]
	main.weather.hour = 21.0
	await _wait(20)
	_check(not burning.visible, "she isn't there in the evening")
	main.weather.hour = 23.97
	_check(await _until(func() -> bool: return burning.visible, 10.0) and main.weather.hour < 1.0, "she comes up at midnight")
	_check_heard(["chime", "toll"])

	for i in 6:
		captain.dungeon_scrolls.clear()
		captain.take_scroll_to(Quests.CINDER)
		_check(DungeonPlan.boss_of(captain.dungeon_scrolls[0].number) == RoomShapes.Boss.FORGEMASTER, "it's always the Forgemaster until you have his hammer")
	await _wait(3)
	_check(quests.step(Quests.Job.EMBER) == "door", "the scroll goes to the iron door")
	captain.gear.append(Smithing.HAMMER)
	captain.beat(Quests.CINDER, RoomShapes.Boss.FORGEMASTER)
	captain.dungeon_scrolls.clear()
	await _wait(3)
	_check(quests.step(Quests.Job.EMBER) == "page" and quests.step(Quests.Job.COOK) == "", "if you missed the page in the mountain, Granny Brine has it")
	await _press_for("Listen to Granny Brine")
	await _hear_out("granny")
	await _wait(20)
	_check(quests.has_page(7) and main.journal.visible, "so you get it anyway")
	main.journal.close()
	await _wait(3)
	_check(quests.step(Quests.Job.EMBER) == "forge", "the hammer goes to a smith")
	_check(quests.step(Quests.Job.COOK) == "ask", "and now you know about the cook")
	var bosses := {}
	for i in 40:
		captain.dungeon_scrolls.clear()
		captain.take_scroll_to(Quests.CINDER)
		bosses[DungeonPlan.boss_of(captain.dungeon_scrolls[0].number)] = true
	_check(bosses.size() == 2 and RoomShapes.Boss.FORGEMASTER not in bosses, "after that it's always somebody you haven't met")
	await _wait(3)
	captain.gather(Smithing.RECIPES[0].needs)
	captain.make(Smithing.RECIPES[0])
	await _wait(3)
	_check(quests.step(Quests.Job.KING) == "knock" and main.hud.get_node("%QuestTitle").text == Tale.line("quest.king.title"), "and then something's following you")
	granny.asked.emit()
	_check(granny.is_telling() and "knock" in main.cutscene._lines[1].does[0], "she knows how it starts")
	await _hear_out("granny")
	main._take_on(Shipmate.of(Shipmate.DOORMAN))
	await _wait(3)
	_check(quests.step(Quests.Job.KING) == "pieces" and "0/3" in quests.words(), "so you need the pieces")
	captain.gather({Smithing.KEY_PIECE: 3} as Dictionary[Stuff, int])
	await _wait(3)
	_check(quests.step(Quests.Job.KING) == "key", "and an anvil")
	captain.make(Smithing.RECIPES[-1])
	await _wait(3)
	_check(quests.step(Quests.Job.KING) == "reef" and captain.scroll_to(Quests.DROWNED) != null and quests.pieces() == 0, "and then you've got the key")
	captain.dungeon_scrolls.clear()
	captain.been_to.append(Quests.DROWNED)
	await _wait(3)
	_check(quests.step(Quests.Job.KING) == "page", "once you've used it, she wants to know what he gave you")
	await _press_for("Listen to Granny Brine")
	await _hear_out("granny")
	await _wait(20)
	_check(quests.has_page(9) and quests.step(Quests.Job.KING) == "", "and that's all of hers")
	main.journal.close()
	await _wait(60)
	await _press_for("Listen to Granny Brine")
	_check(granny.is_telling(), "she still has something to say")


## Beats everybody who keeps the Ember Totem, one trip at a time, and puts it on the ship. Then the other one.
func totems() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	var captain: Captain = main.captain
	var quests: Quests = main.quests
	var down: Dungeon = main.dungeon
	var gate: ForgeGate = _gate_to(Quests.CINDER)
	var ember: Good = Quests.CINDER.totem
	captain.pages.append_array(Quests.TORN)
	_check(quests.step(Quests.Job.MOUNTAIN) == "", "nobody tells you about the totem")
	captain.take_scroll_to(Quests.CINDER)
	for trip in 3:
		var scroll := captain.scroll_to(Quests.CINDER)
		_check(scroll != null, "trip %d: the scroll still works" % (trip + 1))
		var boss := DungeonPlan.boss_of(scroll.number)
		_check(not captain.has_beaten(Quests.CINDER, boss) and (trip > 0 or boss == RoomShapes.Boss.FORGEMASTER), "there's somebody new at the bottom (%s)" % Quests.CINDER.keepers[boss])
		await _go_inside(gate)
		var hoard: HoardRoom = down.rooms.filter(func(room: Room) -> bool: return room is HoardRoom)[0]
		_check(hoard._totem != null and hoard._totem_spot.prompt.begins_with("Try"), "the totem's there, but it isn't ready")
		if trip == 0:
			await _stand_by(hoard, hoard._totem_spot)
			_check(await _press_for("Try to lift the Ember Totem") and main.porter.yours == null, "it won't move")
		var arena: BossRoom = down.rooms.filter(func(room: Room) -> bool: return room is BossRoom)[0]
		arena._finish()
		_check(captain.count_beaten(Quests.CINDER) == trip + 1, "that's %d of them" % (trip + 1))
		await _wait(5)
		if trip == 0:
			hoard._take()
		await _stand_by(hoard, hoard._totem_spot)
		hoard.meet()
		await _wait(90)
		var open := range(3).filter(func(level: int) -> bool: return hoard._totem.get_node("Eyes%dOpen" % level).visible)
		_check(open.size() == trip + 1, "%d of its faces are awake" % open.size())
		if trip < 2:
			_check(await _press_for("Try to lift the Ember Totem") and main.porter.yours == null, "it still won't move")
		else:
			_check(await _press_for("Take the Ember Totem") and main.porter.yours != null and main.porter.yours.prize.good == ember, "now it's in your arms")
			_check(not hoard._totem.visible, "and not on its block any more")
		await _stand_by(hoard, hoard._way_up)
		_hold("use", true)
		_check(await _until(func() -> bool: return main.player.frozen, 5.0), "up you go")
		_hold("use", false)
		_check(await _until(func() -> bool: return main.trip_report.visible, 6.0), "and you see how it went")
		_check("%d of 3" % (trip + 1) in down.haul.totem_news, "with the totem in it")
		_press_key("use")
		await _wait(5)
		if trip < 2:
			_check(quests.step(Quests.Job.MOUNTAIN) == "beat" and "%d of its 3" % (trip + 1) in quests.words(Quests.Job.MOUNTAIN), "the log keeps count")
	_check(captain.scroll_to(Quests.CINDER) == null, "the scroll's used up, because nobody's left")
	_check(quests.step(Quests.Job.MOUNTAIN) == "place", "the totem has to go to your ship")

	# Leave it somewhere, and then put it where it belongs.
	main._save()
	_check(captain.left_behind.any(func(prize: Prize) -> bool: return prize.good == ember), "it's saved, whatever you do with it")
	main.porter.send_to(Transform3D(Basis.IDENTITY, main.player.global_position + Vector3.UP * 0.2))
	await _wait(5)
	_check(await _press_for("Pick up the Ember Totem"), "you can put it down and pick it up again")
	main.player.board(main.ship.gangway())
	await _wait(10)
	_check(main.ship.totem_rail._shown.is_empty(), "there are five empty places on your railing")
	_check(await _to_the_shelves(), "you can carry it to your shelves")
	var shelved := captain.shelves.size()
	_check(await _press_for("Set the Ember Totem in its place"), "its place is just above them")
	await _wait(5)
	_check(captain.totems == [ember] and main.porter.yours == null and captain.shelves.size() == shelved and main.ship.totem_rail._shown.has(ember), "and it fits")
	_check(quests.step(Quests.Job.MOUNTAIN) == "", "that's one of them")
	_check(await _until(func() -> bool: return main.journal.visible, 12.0) and main.journal.spread == Journal.LAST_SPREAD, "so you write something in the log")
	main.journal.close()
	await _wait(3)

	# It's never lost.
	main.ship.refit(load("res://ship/galleon.tres"), Color.RED, Color.WHITE)
	_check(main.ship.totem_rail._shown.has(ember), "it comes along when you get a bigger ship")
	main._lose_everything()
	_check(captain.totems == [ember], "it stays with you if your ship goes down")
	_check(not main.market._would_buy(Prize.make(ember)), "and no trader wants one")
	main.porter.hand_you(Prize.make(ember))
	_check(not main.porter.put_away() and captain.totems == [ember], "there's no place for two of the same")
	main.porter.let_go()

	# The one at the bottom of the sea.
	var tide: Good = Quests.DROWNED.totem
	for boss in 3:
		captain.beat(Quests.DROWNED, boss)
	_check(quests.step(Quests.Job.COURT) == "again", "without a key you can't go back for the other one")
	var hoard: HoardRoom = await _go_down(5, RoomPlan.Kind.HOARD)
	_check(hoard._totem != null and hoard._awake == 7, "but it's waiting, wide awake")
	main.porter.hand_you(Prize.make(tide))
	main.dungeon.leave()
	main._show_world(true)
	await _wait(3)
	captain.left_behind = main.porter.belongings()
	captain.find_room()
	_check(captain.totems == [ember, tide] and captain.shelves.is_empty(), "if you stop playing with one in your arms, your crew puts it up for you")
	main.porter.let_go()
	await _wait(3)
	_check(quests.step(Quests.Job.COURT) == "" and quests.step(Quests.Job.MOUNTAIN) == "", "two totems, and that's as far as it goes for now")
	main._save()
	var again: Captain = Captain.load_or_start(main.save_file, main.first_ship, main.first_gear)
	_check(again.totems == [ember, tide] and again.count_beaten(Quests.CINDER) == 3, "it remembers them")
	_check_heard(["power", "rumble"])


## Right in front of something in a room.
func _stand_by(room: Room, spot: Spot) -> void:
	var middle := room.to_global(Vector3.ZERO)
	var out := (middle - spot.global_position) * Vector3(1, 0, 1)
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
		var at := spot.global_position + (out.normalized() if out.length() > 0.5 else Vector3.BACK).rotated(Vector3.UP, turn) * 1.3
		var here := room.to_local(at)
		if room.can_stand(at):
			main.player.go_ashore(Vector3(at.x, room.to_global(room.on_floor(Vector2(here.x, here.z), 0.1)).y, at.z), 0.0)
			break
	main.dungeon.go_to(room)
	await _wait(8)
	_face(spot.global_position)
	await _wait(3)


## An old ship comes up next to you. Swims over, climbs aboard, takes what's there and carries it home before she goes down again.
func sunken() -> void:
	await _set_sail()
	var captain: Captain = main.captain
	var drowned: DrownedShips = main.drowned
	main.ship.position = Vector3(200.0, 0.0, 450.0) # open sea
	_check(drowned.wrecks.is_empty(), "there's nothing there at first")
	drowned.next = 0.5
	_check(await _until(func() -> bool: return not drowned.wrecks.is_empty(), 10.0), "then the sea starts to boil")
	var wreck := drowned.wrecks[0]
	var away: float = main.ship.distance_to(wreck.position)
	_check(away > 90.0 and away < 190.0, "not far away (%d m)" % away)
	_check(drowned.compass_marks(main.player.global_position).size() == 1, "she's on your compass")
	_check(wreck.global_position.y < -15.0, "she starts at the bottom")
	_check(await _until(wreck.is_up, 12.0), "and comes up")
	_check_heard(["rumble"])

	# Sail up next to her.
	var side := wreck.global_basis.x * Vector3(1, 0, 1)
	main.ship.position = wreck.position * Vector3(1, 0, 1) + side.normalized() * 16.0
	main.ship.heading = wreck.heading
	main.ship.speed = 0.0
	main.ship.anchored = true
	await _wait(10)
	_check(wreck.ward_off(main.ship) == 0.0 and main.ship.distance_to(wreck.position) > 8.0, "the two ships aren't inside each other")
	main.ship.position = wreck.position * Vector3(1, 0, 1) + side.normalized() * 2.0
	await _wait(3)
	var apart: float = (SunkenWreck.TYPE.beam + main.ship.type.beam) * 0.5 # side by side, touching
	_check(main.ship.distance_to(wreck.position) > apart - 0.02, "you can't sail through her (%.3f m, and %.1f is touching)" % [main.ship.distance_to(wreck.position), apart])
	main.ship.position = wreck.position * Vector3(1, 0, 1) + side.normalized() * 16.0
	main.ship.speed = 0.0

	# Swim to her bow, over the rail and up the deck.
	var player: Player = main.player
	player.go_ashore(wreck.to_global(Vector3(8.0, 0.0, -5.0)) * Vector3(1, 0, 1) + Vector3.DOWN, 0.0)
	await _wait(20)
	_check(player.swimming, "you're in the water")
	var deck := wreck.chest.position
	_check(await _walk_to(wreck.to_global(Vector3(0.9, 2.4, -3.5)), 14.0), "you can swim in over the rail")
	_check(await _walk_to(wreck.to_global(Vector3(deck.x - 0.7, deck.y, deck.z - 1.3)), 14.0, 0.5), "and walk up the deck")
	_check(not player.swimming and player.is_on_floor(), "until you're out of the water")
	_face(wreck.piece.global_position)
	_check(await _press_for("Take what's in his hand") and captain.stuff.get(Smithing.KEY_PIECE, 0) == 1, "her captain has a piece of the key")
	await _wait(5)
	_check(not wreck.piece.enabled, "only one")
	_face(wreck.chest.global_position)
	_check(await _press_for("Lift the drowned chest") and main.porter.yours != null, "and there's a chest")
	_check(wreck.is_emptied and main.porter.yours.prize.worth == wreck.chest_gold and main.porter.yours.prize.good == Wares.DROWNED, "which is the one that was lying there")
	_check(captain.stuff.size() > 1, "with something to forge with in it")

	# She sinks again, and you don't.
	wreck.age = SunkenWreck.RISING + SunkenWreck.STAYS - SunkenWreck.LAST_CALL - 0.5
	await _wait(40)
	_check(wreck.has_groaned, "she warns you")
	wreck.age = SunkenWreck.RISING + SunkenWreck.STAYS
	_check(await _until(func() -> bool: return drowned.wrecks.is_empty(), 20.0), "and goes down again")
	await _wait(10)
	_check(player.swimming and player.global_position.y > -2.5, "you're left swimming")
	_check(main.porter.yours != null, "with the chest still in your arms")
	_check(drowned.next > 200.0, "the next one won't come straight away")
	main.ship.position = player.global_position * Vector3(1, 0, 1) + Vector3.RIGHT * 4.0
	await _wait(5)
	_check(await _climb_aboard(), "you can get back on your ship")
	await _wait(10)
	_check(main.porter.yours != null or not captain.shelves.is_empty(), "and the chest comes too")


## Hears about the burning ship, sleeps until nightfall, sinks her and picks up what she carries.
func scroll() -> void:
	await _set_sail()
	var captain: Captain = main.captain
	var gate: ForgeGate = _gate_to(Quests.CINDER)
	main.player.go_ashore(gate.to_global(Vector3(0.0, 0.3, -2.5)), rad_to_deg(gate.global_rotation.y))
	await _wait(15)
	_check(await _press_for("Knock on the iron door") and not gate.is_open, "the iron door won't open without the scroll")
	_check(gate.delve in captain.heard_of, "but what's scratched into it tells you there is one")
	await _wait(90)
	var yard: BoneYard = get_first_node_in_group("bone_yards")
	var ledger: Spot = yard.get_node("Ledger")
	main.player.go_ashore(ledger.global_position + (ledger.global_position - yard.global_position).normalized() * 0.4, 0.0)
	await _wait(10)
	_check(await _press_for("Read the shipwright's ledger") and main.ledger.visible, "you can read the ledger")
	_press_key("use")
	await _wait(3)
	_check(not main.ledger.visible and not paused, "and close it again")

	var burning: SkeletonShip = main.skeletons._ships.filter(func(ship: SkeletonShip) -> bool: return ship.patrol.is_burning)[0]
	var home: Village = main.villages()[0]
	main.weather.hour = 12.0
	main.player.go_ashore(home.to_global(home.doors[0] + home.door_ways[0] * 0.6 + Vector3.UP * 0.4), 0.0)
	await _wait(10)
	_check(not burning.visible, "the burning ship isn't there by day")
	_check(await _press_for("Rest until nightfall"), "you can sleep at the inn")
	await _wait(60)
	_check(main.weather.hour > 18.0 and not main.player.frozen, "they wake you when it's getting dark")
	main.weather.hour = 23.9
	_check(await _until(func() -> bool: return burning.visible, 60.0), "then she comes up at midnight")
	_check(burning.mood == SkeletonShip.Mood.RISE and burning.is_under_water() and burning not in main.skeletons.ships(), "from the bottom of the sea")
	_check(await _until(func() -> bool: return burning.mood == SkeletonShip.Mood.PATROL, 20.0), "and sails off")

	captain.ship = load("res://ship/brig.tres")
	captain.upgrades.hull = 2
	captain.supplies[Captain.CANNONBALLS] = 200
	main._refit()
	for turn in 16:
		var spot := burning.position + Vector3(150.0, 0.0, 0.0).rotated(Vector3.UP, TAU * turn / 16.0)
		if main.world.is_open_sea(spot, 14.0):
			main.ship.place(spot, 0.0)
			break
	main.moored_at = null
	main.player.board(main.ship.model.eye + Vector3(0.0, 0.0, 0.4))
	await _wait(10)
	await _press_for("Take the wheel")
	var frames := 0
	while burning.mood != SkeletonShip.Mood.SINK and main.state == main.State.PLAYING and frames < 30 * 120:
		_fight(burning)
		frames += 1
		await process_frame
	_release_keys()
	print("  sank her in %d seconds, with %d%% of our hull left" % [frames / 30.0, 100.0 * main.ship.hull / main.ship.max_hull()])
	_check(burning.mood == SkeletonShip.Mood.SINK, "you can sink the burning ship")
	var floating: Array = main.flotsam.loot.filter(func(item: Loot) -> bool: return item.opens != null)
	_check(floating.size() == 1 and await _sail_to(floating[0].position, 4.0, 60.0), "she leaves her scroll behind")
	await _wait(20)
	_check(captain.scroll_to(gate.delve) != null and not captain.scrolls, "now it's yours, and it doesn't take up a place")
	_check(main.hud.get_node("%Special").visible, "you can see you've got it")
	var saved: Captain = ResourceLoader.load(main.save_file, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	_check(saved.dungeon_scrolls.size() == 1 and saved.dungeon_scrolls[0].number == captain.scroll_to(gate.delve).number, "it's saved")
	_press_key("map")
	await _wait(3)
	_check(main.map_screen.visible, "you can read it")
	_press_key("map")
	await _until(func() -> bool: return not burning.visible, 30.0)
	main.weather.hour = 2.0
	main.skeletons._waiting[burning.patrol] = 0.0
	await _wait(5)
	_check(not burning.visible, "she doesn't come back while you have it")
	captain.dungeon_scrolls.clear()
	await _wait(5)
	_check(burning.visible, "but she does once you've used it")
	await _until(func() -> bool: return burning.mood == SkeletonShip.Mood.PATROL, 20.0)
	main.weather.hour = 6.2
	main.ship.place(Vector3(-900.0, 0.0, 900.0), 0.0) # she doesn't leave while she's after you
	_check(await _until(func() -> bool: return burning.mood == SkeletonShip.Mood.DIVE, 30.0), "she goes back down at dawn")
	_check(await _until(func() -> bool: return not burning.visible, 30.0), "all the way")
	_check_heard(["clang", "thud", "paper", "bell", "rumble", "horn", "sinking", "power", "pickup"])


## Goes into the mountain three times: once for nothing, once to die, and once to bring something out.
func dungeon() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	var captain: Captain = main.captain
	var gate: ForgeGate = _gate_to(Quests.CINDER)
	var down: Dungeon = main.dungeon
	captain.take_scroll_to(gate.delve)
	captain.scroll_to(gate.delve).number = 1
	await _go_inside(gate)
	_check(down.is_on and down.here == down.rooms[0] and not main.world.visible, "you can walk into the mountain")
	_check(down.plan.rooms.size() >= 11 and down.rooms.all(func(room: Room) -> bool: return room.is_built), "there's a whole dungeon there")
	await _walk_out()
	_check(not down.is_on and main.world.visible and down.rooms.is_empty(), "you can walk out again")
	_check(not gate.is_open and World.flat_distance(main.player.position, gate.global_position) < 4.0, "the door shuts behind you")
	_check(captain.scroll_to(gate.delve) != null and captain.scroll_to(gate.delve).number != 1, "the scroll still works, but it leads somewhere else")
	_check(not main.trip_report.visible, "there's nothing to report")

	var gold := captain.gold
	await _go_inside(gate)
	down.find_gold(250)
	_check(captain.gold > gold and captain.gold == gold + down.haul.gold, "gold is yours as soon as you find it")
	gold = captain.gold
	down.find_good(Wares.RUBY)
	_put_near(Prize.make(Wares.IDOL))
	_check(await _press_for("Pick up the golden idol") and main.porter.yours != null, "you can carry an idol down there")
	main.fighter.burn(1000.0, main.player.global_position + Vector3.RIGHT)
	_check(await _until(func() -> bool: return not down.is_on, 6.0), "if you die you end up outside")
	await _wait(40)
	_check(captain.gold == gold and captain.satchel.is_empty() and captain.shelves.is_empty() and main.porter.burdens.is_empty(), "without your treasure")
	_check(captain.scroll_to(gate.delve) != null and captain.scroll_to(gate.delve).left_over() == 0.5, "but with the scroll, and there's less gold next time")
	_check(main.fighter.health == Fighter.FULL_HEALTH and not main.player.frozen, "and you're all right")

	await _go_inside(gate)
	down.find_good(Wares.RUBY)
	down.haul.gear.append(load("res://combat/gear/forge_hammer.tres"))
	for room in down.rooms:
		if room._hoist:
			main.player.go_ashore(room._hoist.global_position + room.global_basis * Vector3(0.0, 0.1, 1.6), 0.0)
			down.go_to(room)
			break
	await _wait(5)
	_put_near(Prize.chest(300))
	await _press_for("Pick up the captain's chest")
	_check(await _press_for("Send the captain's chest up to the beach"), "a hoist takes heavy things up")
	await _wait(3)
	var sent: Burden = main.porter.burdens[0] if main.porter.burdens else null
	_check(sent != null and main.porter.yours == null and World.flat_distance(sent.global_position, gate.island.global_position) < gate.island.radius * 1.3 and sent.global_position.y > 0.3, "it's on the beach")
	main.player.go_ashore(down.to_global(down.rooms[0].plan.doors[0].spot - down.rooms[0].plan.doors[0].out * 3.8 + Vector3.UP * 0.1), 0.0)
	down.go_to(down.rooms[0])
	await _wait(5)
	_put_near(Prize.make(Wares.IDOL))
	await _press_for("Pick up the golden idol")
	await _walk_out()
	_check(await _until(func() -> bool: return main.trip_report.visible, 5.0), "you get to see what you brought back")
	_press_key("use")
	await _wait(3)
	_check(not main.trip_report.visible and not paused, "and put it away")
	_check(captain.in_satchel() == 1 and main.porter.yours != null and captain.gear.any(func(item: Gear) -> bool: return item.title == "Forge Hammer"), "it's all yours now")
	_check(captain.scroll_to(gate.delve) == null and captain.trips == 1, "the scroll has burned up")

	captain.take_scroll_to(gate.delve)
	gate.knocked.emit()
	main.player.go_ashore(gate.to_global(Vector3(0.0, 1.0, 60.0)), 0.0)
	await _wait(5)
	_check(gate.is_open, "the door waits for you")
	main.player.go_ashore(gate.to_global(Vector3(0.0, 1.0, 100.0)), 0.0)
	await _wait(5)
	_check(not gate.is_open and down.rooms.is_empty(), "but not forever")
	await _go_inside(gate)
	main.open_spawn_menu()
	await _wait(3)
	_check(not down.is_on and main.world.visible, "starting again somewhere else gets you out")
	_check_heard(["power", "grind", "rumble", "treasure"])


## Down the king's road, into the whirlpool and out again, twice. The second time you bring something back.
func court() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	var captain: Captain = main.captain
	var gate: KingsWell = _gate_to(Quests.DROWNED)
	var down: Dungeon = main.dungeon
	var line := gate.trail()
	main.player.go_ashore(gate.to_global(Vector3(line[0].x, gate.island.ground(line[0].x, line[0].z) + 0.3, line[0].z)), 0.0)
	await _wait(10)
	_check(await _walk_to(gate.to_global(line[1]), 20.0) and await _walk_to(gate.to_global(line[2]), 20.0), "there's a path through the trees")
	await _run_the_road(gate)
	_check(gate.to_local(main.player.position).z < KingsWell.RIM and main.player.is_on_floor(), "you can jump the gaps in the king's road")
	for spot: Vector3 in [Vector3(4.0, -1.2, 0.0), Vector3(-27.0, -1.2, 9.0), Vector3(0.0, -1.2, KingsWell.GAPS[0].x + 1.2)]:
		main.player.go_ashore(gate.to_global(spot), 0.0)
		var ahead := Vector3.BACK if spot.x == 0.0 else Vector3.RIGHT
		_face(main.player.global_position + ahead * 5.0 + Vector3.UP * 1.6)
		_hold("move_forward", true)
		_check(await _until(func() -> bool: return main.player.is_on_floor() and gate.to_local(main.player.global_position).y > 0.4, 12.0), "you can climb out of the water at %s" % spot)
		_release_keys()
	main.player.go_ashore(gate.to_global(Vector3(0.0, KingsWell.TOP + 0.1, KingsWell.HOLE + 4.6)), 0.0)
	_face(gate.to_global(Vector3(0.0, KingsWell.TOP + 1.2, KingsWell.HOLE + 2.9)))
	await _wait(10)
	_check(await _press_for("Try the lock") and not gate.is_open, "without a key, nothing happens")
	_check(gate.delve in captain.heard_of, "but now you know what you're looking for")
	captain.take_scroll_to(gate.delve)
	captain.scroll_to(gate.delve).number = 3
	_check(await _press_for("Try the lock") and gate.is_open, "the key turns")
	await _wait(int(KingsWell.SECONDS * 30.0) + 20)
	var start: float = main.player.global_position.y
	await _jump_in(gate)
	_check(down.is_on and down.is_sea() and down.here == down.rooms[0] and not main.world.visible and start > 0.5, "the whirlpool takes you down")
	await _wait(40)
	_check(down.rooms.all(func(room: Room) -> bool: return room.plan.is_sea()), "it's the bottom of the sea all the way")
	_check(main.player.is_sunk and not main.player.swimming and Burst.is_under_water, "you walk about down there")
	var floor_y: float = main.player.global_position.y
	_tap("jump")
	var highest := 0.0
	var frames := 0
	while frames < 60 and (frames < 6 or not main.player.is_on_floor()):
		highest = maxf(highest, main.player.global_position.y - floor_y)
		frames += 1
		await process_frame
	_check(highest > 1.6 and frames > 36, "a jump takes you up %.1f m and lasts %.1f s" % [highest, frames / 30.0])
	await _walk_out()
	_check(not down.is_on and main.world.visible and not main.player.is_sunk and not Burst.is_under_water, "you can go back up the same way")
	_check(not gate.is_open and main.player.global_position.y > 0.5 and main.player.is_on_floor(), "and you're standing on dry stone")
	_check(captain.scroll_to(gate.delve) != null, "you've still got the key")

	gate.knocked.emit()
	await _wait(int(KingsWell.SECONDS * 30.0) + 20)
	await _jump_in(gate)
	_check(down.is_on, "it works again")
	for room in down.rooms:
		if room._hoist:
			main.player.go_ashore(room._hoist.global_position + room.global_basis * Vector3(0.0, 0.1, 1.6), 0.0)
			down.go_to(room)
			break
	await _wait(5)
	_put_near(Prize.chest(300))
	await _press_for("Pick up the captain's chest")
	_check(await _press_for("Send the captain's chest up to the beach"), "barrels take heavy things up")
	await _wait(3)
	var sent: Burden = main.porter.burdens[0] if main.porter.burdens else null
	_check(sent != null and sent.global_position.y > 0.3 and World.flat_distance(sent.global_position, gate.island.global_position) < gate.island.radius * 1.3, "it's on the beach")
	var hoard: Room = down.rooms.filter(func(room: Room) -> bool: return room is HoardRoom)[0]
	main.player.go_ashore(hoard._way_up.global_position + hoard.global_basis * Vector3(0.0, -0.9, 1.2), 0.0)
	down.go_to(hoard)
	down.find_good(Wares.RUBY)
	await _wait(5)
	_hold("use", true)
	_check(await _until(func() -> bool: return main.player.frozen, 4.0), "the diving bell takes you up")
	_hold("use", false)
	_check(await _until(func() -> bool: return main.trip_report.visible, 6.0), "you get to see what you brought back")
	_press_key("use")
	await _wait(3)
	_check(captain.scroll_to(gate.delve) == null and captain.trips == 1, "the key has crumbled")
	_check_heard(["treasure"])


## In front of the first door of a room in the Drowned Court.
func _go_down(number: int, kind: RoomPlan.Kind) -> Room:
	var down: Dungeon = main.dungeon
	down.clear()
	down.prepare(number, null, Quests.DROWNED)
	down.finish()
	down.enter()
	var room: Room = down.rooms.filter(func(each: Room) -> bool: return each.plan.kind == kind)[0]
	var door := room.plan.doors[0]
	main.player.go_ashore(down.to_global(door.spot - door.out * 2.0 + Vector3.UP * 0.1), rad_to_deg(atan2(door.out.x, door.out.z)))
	down.go_to(room)
	await _wait(3)
	return room


## What's swimming about in the Drowned Court, and its puzzles.
func drifting() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	var down: Dungeon = main.dungeon
	var you: Player = main.player
	var drift: DriftRoom = await _go_down(2, RoomPlan.Kind.CROSSING)
	var pad: JellyPad = drift.steps[0]
	you.go_ashore(pad.global_position + Vector3.UP * 1.6, 0.0)
	_check(await _until(func() -> bool: return you.velocity.y > 7.0, 3.0), "a jellyfish throws you up")
	var health: float = main.fighter.health
	you.go_ashore(drift.to_global(Vector3(-6.5, -1.5, 0.0)), 0.0)
	await _wait(20)
	_check(main.fighter.health < health and absf(drift.to_local(you.global_position).z) > drift.edge - 1.0, "falling in stings, and you're back at the edge")
	drift = await _go_down(4, RoomPlan.Kind.CROSSING)
	var ray: Manta = drift.steps[0]
	you.go_ashore(ray.global_position + Vector3.UP * 0.05, 0.0)
	var from := you.global_position
	await _wait(75)
	_check(from.distance_to(you.global_position) > 2.0 and World.flat_distance(you.global_position, ray.global_position) < 1.0, "a ray carries you along")

	var mirrors: MirrorRoom = await _go_down(2, RoomPlan.Kind.RIDDLE)
	_check(mirrors.route().size() < 5 or mirrors.route()[-1] != MirrorRoom.AT_SHELL, "the mirrors don't start out right")
	for i in MirrorRoom.MIRRORS:
		var which := mirrors.order[i]
		var right := mirrors.order[i + 1] if i < 3 else MirrorRoom.AT_SHELL
		while mirrors.ways[which][mirrors.turned[which]] != right and not mirrors.is_solved:
			mirrors._try_to_turn(which)
			await _wait(2)
	_check(mirrors.is_solved, "the light goes through all four pearls and the shell opens")
	var shells: ShellRoom = await _go_down(1, RoomPlan.Kind.RIDDLE)
	_check(shells._bells.size() == 4, "there are four shells to blow into")
	var floor_room: LanternRoom = await _go_down(3, RoomPlan.Kind.RIDDLE)
	var wrong := floor_room.path[0] + Vector2i(1 if floor_room.path[0].x < 4 else -1, 0)
	if wrong in floor_room.path:
		wrong = Vector2i(floor_room.path[0].x, 3)
	if wrong in floor_room.path:
		wrong.x = (wrong.x + 2) % LanternRoom.ACROSS
	await _wait(40)
	you.go_ashore(floor_room.to_global(floor_room.on_floor(floor_room.middle_of(floor_room.path[0]), 0.1)), 0.0)
	await _wait(8)
	_check(floor_room.done == 1, "the first plate lights up")
	you.go_ashore(floor_room.to_global(floor_room.on_floor(floor_room.middle_of(wrong), 0.1)), 0.0)
	await _wait(8)
	_check(floor_room.done == 0, "a wrong plate puts them all out")
	_check(await _until(func() -> bool: return not floor_room.standing().is_empty(), 6.0), "something heard you")
	you.go_ashore(floor_room.to_global(floor_room.on_floor(floor_room.middle_of(floor_room.path[0]), 0.1)), 0.0)
	await _wait(8)
	_check(floor_room.done == 0, "the plates stay dark while it's there")
	for i in 20:
		for guardian in floor_room.standing():
			guardian.hurt(1000.0, guardian.position + Vector3.UP)
		await _wait(10)
	you.go_ashore(floor_room.to_global(floor_room.on_floor(floor_room.middle_of(floor_room.path[0]), 0.1)), 0.0)
	await _wait(8)
	_check(floor_room.done == 1, "you can start again")
	await _wait(40)
	you.go_ashore(floor_room.to_global(floor_room.on_floor(floor_room.middle_of(wrong), 0.1)), 0.0)
	await _wait(8)
	_check(floor_room.done == 0, "and they sting again")
	await _until(func() -> bool: return not floor_room.standing().is_empty(), 6.0)
	for i in 20:
		for guardian in floor_room.standing():
			guardian.hurt(1000.0, guardian.position + Vector3.UP)
		await _wait(10)
	for plate in floor_room.path:
		you.go_ashore(floor_room.to_global(floor_room.on_floor(floor_room.middle_of(plate), 0.1)), 0.0)
		await _wait(8)
	_check(floor_room.is_solved, "the way the fish swims is the right one")
	_check_heard(["boing", "zap", "chime"])


## The three who can be at the bottom, and what they leave behind.
func beasts() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	var down: Dungeon = main.dungeon
	var you: Player = main.player
	var captain: Captain = main.captain
	for number: int in [6, 1, 4]:
		var room: BossRoom = await _go_down(number, RoomPlan.Kind.ARENA)
		var door := room.plan.doors[0]
		you.go_ashore(room.to_global(room.on_floor(door.at - door.way * 5.5, 0.1)), you.yaw)
		_check(await _until(func() -> bool: return room.stage == FightRoom.Stage.FIGHTING, 8.0), "%s is waiting for you" % room.boss.title)
		var pearls: int = down.haul.stuff.get(Smithing.MOONPEARL, 0)
		for i in 1500:
			main.fighter.health = 100.0
			if room.stage == FightRoom.Stage.WON:
				break
			if i % 30 == 29:
				if room is KrakenRoom:
					for arm: Tentacle in room.arms:
						if arm.is_there():
							arm.hurt(40.0, arm.global_position)
				if room is BeastRoom:
					room.beast.hurt(70.0, room.beast.global_position)
				elif room._find(room.boss):
					room._find(room.boss).hurt(70.0, Vector3.ZERO)
			await process_frame
		_check(room.stage == FightRoom.Stage.WON and down.is_beaten, "you can beat %s" % room.boss.title)
		_check(down.haul.stuff.get(Smithing.MOONPEARL, 0) == pearls + 1, "you find a moonpearl")
		var hoard: HoardRoom = down.rooms.filter(func(each: Room) -> bool: return each is HoardRoom)[0]
		_check(hoard.weapon != null or hoard.relic == Smithing.DEEP_LIGHT, "there's %s behind it" % (hoard.weapon.title if hoard.weapon else hoard.relic.title))
		hoard._take()
		_check(hoard.weapon in down.haul.gear if hoard.weapon else down.haul.stuff.get(hoard.relic, 0) == 1, "and you can take it")
	var harpoon: Recipe = Smithing.recipe_for(load("res://combat/gear/harpoon_gun.tres"))
	_check(harpoon != null and harpoon.needs.has(Smithing.DEEP_LIGHT), "the light's for a harpoon gun")
	captain.gear.append(harpoon.gear)
	main.fighter.take(harpoon.gear)
	await _wait(30)
	_tap("fire")
	await _wait(6)
	_check(you.hands.reloading > 0.0, "and it shoots")
	_check_heard(["roar", "swing"])


## Jumps wherever the sea's taken the stones away.
func _run_the_road(gate: KingsWell) -> void:
	_hold("move_forward", true)
	_hold("run", true)
	for i in 30 * 25:
		var here := gate.to_local(main.player.global_position)
		if here.z < KingsWell.RIM - 1.5:
			break
		_face(gate.to_global(Vector3(0.0, 1.0, 0.0)) if absf(here.x) < 1.4 else gate.to_global(Vector3(0.0, 1.0, here.z - 5.0)))
		if KingsWell.GAPS.any(func(gap: Vector2) -> bool: return here.z < gap.y + 0.7 and here.z > gap.y - 0.2):
			_tap("jump")
		await process_frame
	_release_keys()
	await _wait(10)


func _jump_in(gate: KingsWell) -> void:
	while not main.dungeon.is_dug(): # time goes by faster in here than it does for whoever's digging
		OS.delay_msec(30)
		await process_frame
	main.player.go_ashore(gate.to_global(Vector3(3.0, KingsWell.TOP + 0.1, KingsWell.HOLE + 2.0)), 0.0)
	await _wait(5)
	_face(gate.global_position)
	_hold("move_forward", true)
	_check(await _until(func() -> bool: return down_there(), 25.0), "it pulls you in")
	_release_keys()


func down_there() -> bool:
	return main.dungeon.is_on


## Something heavy on the floor in front of you, and you're looking at it.
func _put_near(prize: Prize) -> void:
	var ahead := Basis(Vector3.UP, deg_to_rad(main.player.yaw)) * Vector3.FORWARD
	var burden: Burden = main.porter.leave(prize, Transform3D(Basis.IDENTITY, main.player.global_position + ahead * 1.2))
	_face(burden.global_position)


## Knocks, waits for the door to roll aside and walks in.
func _gate_to(delve: Delve) -> WayIn:
	for gate: WayIn in get_nodes_in_group("gates"):
		if gate.delve == delve:
			return gate
	return null


func _go_inside(gate: ForgeGate) -> void:
	main.player.go_ashore(gate.to_global(Vector3(0.0, 0.3, -2.5)), rad_to_deg(gate.global_rotation.y))
	await _wait(15)
	_check(await _press_for("Knock on the iron door") and gate.is_open, "the scroll opens the door")
	await _wait(150)
	_check(await _walk_to(gate.to_global(Vector3(0.0, 0.0, ForgeGate.FACE - 5.2)), 10.0, 0.4) or main.player.frozen or main.dungeon.is_on, "the way in is clear")
	_hold("move_forward", true)
	await _until(func() -> bool: return main.dungeon.is_on, 5.0)
	_release_keys()
	await _wait(40)


## Back out of the first room, by the door you came in through.
func _walk_out() -> void:
	var room: Room = main.dungeon.rooms[0]
	var door: RoomPlan.Door = room.plan.doors[0]
	await _walk_to(room.to_global(room.on_floor(door.at - door.way * 1.4)), 10.0, 1.0)
	_hold("use", true)
	_check(await _until(func() -> bool: return main.player.frozen, 4.0), "you can leave")
	_hold("use", false)
	await _wait(45)


# --- Playing with the real keys -------------------------------------------------------

func _set_sail() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _wait(5)
	await _get_to_wheel()
	_hold("move_forward", true)
	await _wait(10)
	_hold("move_forward", false)


## One frame of fighting: get side-on at a good distance, look at them and click.
func _fight(enemy: Ship) -> void:
	var ship: Ship = main.ship
	var to := (enemy.position - ship.position) * Vector3(1, 0, 1)
	var away := to.length()
	to /= away
	var side_on := to.cross(Vector3.UP)
	if side_on.dot(ship.forward()) < 0.0:
		side_on = -side_on
	var course := side_on + to * clampf((away - 60.0) / 45.0, -0.8, 1.6)
	_steer(Pilot.way_around(ship, ship.position + course.normalized() * 70.0, main.world))
	_hold("move_forward", true)
	_face(enemy.position)
	main.player.pitch = -4.0
	_hold("fire", Engine.get_process_frames() % 10 < 5)


func _until(done: Callable, seconds: float) -> bool:
	for i in int(seconds * 30.0):
		if done.call():
			return true
		await process_frame
	return false


func _get_to_wheel() -> void:
	await _walk_aboard()
	await _walk_to_wheel()
	await _press_for("Take the wheel")


## Over the gangplank and onto the ship.
func _walk_aboard(vessel: Ship = main.ship) -> bool:
	var side := signf(vessel.gangway().x)
	for out: float in [2.1, 0.3, -1.1]:
		if not await _walk_to_moving(func() -> Vector3: return vessel.to_global(vessel.gangway() + Vector3(side * out, 0.0, 0.0)), 12.0, 0.45):
			return false
	return main.player.mode == Player.Mode.DECK and main.player.ship == vessel


## And back again.
func _walk_ashore() -> bool:
	var vessel: Ship = main.player.ship
	var side := signf(vessel.gangway().x)
	for out: float in [-1.1, 0.3, 2.3]:
		if not await _walk_to_moving(func() -> Vector3: return vessel.to_global(vessel.gangway() + Vector3(side * out, 0.0, 0.0)), 15.0, 0.45):
			return false
	return main.player.mode == Player.Mode.FOOT and main.player.is_on_floor()


## Swims to the closest ladder on a ship and goes up it, with nothing but W.
func _climb_aboard(vessel: Ship = main.ship) -> bool:
	var side := 1.0 if vessel.to_local(main.player.global_position).x > 0.0 else -1.0
	if vessel.plank_side == side: # the gangplank's in the way there
		side = -side
	return await _climb(vessel.model.ladders[1 if side > 0.0 else 0], 60.0) and main.player.mode == Player.Mode.DECK and main.player.ship == vessel


## Goes round the end of a ship if the ladder's on the other side of it.
func _climb(ladder: Ladder, seconds: float) -> bool:
	var player: Player = main.player
	if ladder.vessel and ladder.to_local(player.global_position).z < 0.0:
		if not await _walk_to_moving(func() -> Vector3: return ladder.vessel.to_global(Vector3(0.0, 0.0, ladder.vessel.type.length * 0.5 + 2.5)), seconds, 1.0):
			return false
	if not await _walk_to_moving(func() -> Vector3: return ladder.to_global(Vector3(0.0, 0.0, 2.2)), seconds, 0.7):
		return false
	var has_climbed := false
	_hold("move_forward", true)
	for i in 300:
		if player.mode == Player.Mode.FOOT and not has_climbed:
			_face(ladder.global_position)
		has_climbed = has_climbed or player.mode == Player.Mode.CLIMB
		if has_climbed and player.mode != Player.Mode.CLIMB:
			break
		await process_frame
	_release_keys()
	await _wait(2)
	return has_climbed and player.mode != Player.Mode.CLIMB


func _walk_to_wheel() -> bool:
	var model: ShipModel = main.player.ship.model
	var stairs: Rect2 = model._stairs()
	var foot := Vector3(stairs.get_center().x, 0.0, stairs.position.y - 0.7)
	var top := Vector3(stairs.get_center().x, 0.0, stairs.end.y + 0.8)
	if not await _walk_on_deck(foot, 0.6): # round the masts and the cannons
		return false
	for stop: Vector3 in [top, model.eye + Vector3(-0.2, 0.0, 0.4)]:
		if not await _walk_to_moving(func() -> Vector3: return main.player.ship.to_global(stop), 20.0, 0.6):
			return false
	return true


## To your treasure shelves, from wherever you are on the main deck.
func _to_the_shelves() -> bool:
	var ship: Ship = main.ship
	var front := ship.shelves.position + Vector3(0.0, 0.0, -1.1)
	return await _walk_to_moving(func() -> Vector3: return ship.to_global(front), 20.0, 0.7)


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
		if i % 30 == 29: # take a step to the side if something's in the way
			stuck = stuck + 1 if last.distance_to(main.player.global_position) < 0.8 else 0
			last = main.player.global_position
		_hold("move_right", stuck % 2 == 1 and i % 30 < 5 + stuck * 3)
		_hold("move_left", stuck % 2 == 0 and stuck > 0 and i % 30 < 8 + stuck * 3)
		await process_frame
	_release_keys()
	return false


## Follows a village's paths to one of its places.
func _go_to(town: Village, spot: Vector3) -> bool:
	for step in town.route(town.to_local(main.player.global_position), spot):
		if not await _walk_to(town.to_global(step), 25.0):
			var bump: KinematicCollision3D = main.player.get_last_slide_collision()
			print("  stuck at %s on the way to %s, against %s" % [town.to_local(main.player.global_position).snappedf(0.1), step.snappedf(0.1), str(bump.get_collider()) if bump else "nothing"])
			return false
		if main.player.swimming:
			print("  fell in at %s on the way to %s" % [town.to_local(main.player.global_position).snappedf(0.1), step.snappedf(0.1)])
			return false
	return true


func _face(goal: Vector3) -> void:
	var to: Vector3 = goal - main.player.global_position
	main.player.yaw = rad_to_deg(atan2(-to.x, -to.z)) - (rad_to_deg(main.player.ship.heading) if main.player.is_aboard() else 0.0)


## Goes round the masts and up the stairs to somewhere on a ship.
func _walk_on_deck(spot: Vector3, close: float) -> bool:
	var vessel: Ship = main.player.ship
	_hold("move_forward", true)
	for i in 30 * 20:
		var at: Vector3 = vessel.to_local(main.player.global_position)
		if World.flat_distance(at, spot) < close:
			_hold("move_forward", false)
			return true
		_face(vessel.to_global(vessel.model.way_to(at, spot)))
		await process_frame
	_hold("move_forward", false)
	print("  stuck at %s on the way to %s" % [vessel.to_local(main.player.global_position), spot])
	return false


func _look_down_at(goal: Vector3) -> void:
	_face(goal)
	var to: Vector3 = goal - main.player.camera.global_position
	main.player.pitch = rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length()))


## What you'd do if you pressed E.
func _prompt() -> String:
	return main.hud.get_node("%OfferText").text if main.hud.get_node("%OfferText").is_visible_in_tree() else ""


## Looks right at the middle of a skeleton, up or down the hill.
func _aim_at(guardian: Guardian) -> void:
	_face(guardian.position)
	var to: Vector3 = guardian.position + Vector3.UP * 1.1 - main.player.camera.global_position
	main.player.pitch = rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length()))


## Steers for a place at full sail, going around islands and rocks.
func _sail_to(goal: Vector3, close: float, seconds: float) -> bool:
	_hold("move_forward", true)
	var backing_off := 0 # frames left of getting away from a beach
	for i in int(seconds * 30.0):
		var ship: Ship = main.player.ship
		if World.flat_distance(ship.position, goal) < close:
			_release_keys()
			return true
		var next := Pilot.way_around(ship, goal, main.world)
		# Too close to turn that sharply? Sail on a bit before coming round.
		if World.flat_distance(ship.position, next) < 45.0 and absf(ship.forward().signed_angle_to(next - ship.position, Vector3.DOWN)) > 0.8:
			next = ship.position + ship.forward() * 50.0
		if i > 90 and ship.speed < 0.5 and backing_off == 0:
			backing_off = 300
		if backing_off > 0:
			backing_off -= 1
			next = ship.position + (ship.position - _closest_island(ship.position).position).normalized() * 80.0
		_steer(next)
		await process_frame
	_release_keys()
	return false


func _closest_island(from: Vector3) -> Island:
	var closest: Island = main.world.islands[0]
	for island: Island in main.world.islands:
		if World.flat_distance(from, island.position) - island.radius < World.flat_distance(from, closest.position) - closest.radius:
			closest = island
	return closest


func _steer(goal: Vector3) -> void:
	var ship: Ship = main.player.ship
	var angle := ship.forward().signed_angle_to(goal - ship.position, Vector3.DOWN) # positive is to the right
	_hold("move_right", angle > 0.08)
	_hold("move_left", angle < -0.08)


## Holds Q, pushes the mouse towards something on the wheel, and lets go.
func _choose(slot: int) -> void:
	_hold("items", true)
	await _wait(12)
	var push := InputEventMouseMotion.new()
	var on_wheel: Array[Gear] = main.item_wheel._things
	push.screen_relative = Vector2.from_angle(TAU * slot / (on_wheel.size() + 1) - PI * 0.5) * 60.0
	Input.parse_input_event(push)
	await _wait(3)
	_check(main.item_wheel.visible and Engine.time_scale < 0.5, "the wheel opens and time slows down")
	_hold("items", false)
	await _wait(25)


## Waits for the screen to offer something, then presses E.
func _press_for(offer: String, seconds := 2.0) -> bool:
	for i in int(seconds * 30.0):
		if main.hud.get_node("%OfferText").text.begins_with(offer):
			_tap("use")
			await _wait(3)
			return true
		await process_frame
	print("  wanted \"%s\" but was offered \"%s\" at %s" % [offer, main.hud.get_node("%OfferText").text, main.player.global_position.snappedf(0.1)])
	return false


func _tap(action: String) -> void:
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)


## For things that listen for a key press instead of checking every frame.
func _press_key(action: String) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)


func _hold(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_keys() -> void:
	for action: String in ["move_forward", "move_back", "move_left", "move_right", "jump", "run", "use", "fire", "block", "items", "repair"]:
		Input.action_release(action)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


## Checks these sounds have played since the test started.
func _check_heard(titles: Array[String]) -> void:
	for title in titles:
		_check(heard.has(title), "you can hear the %s" % title)


func _check(passed: bool, what: String) -> void:
	if not passed:
		failures += 1
		print("  FAILED: ", what)
