extends "res://tests/playtest.gd"
## Plays the game with friends to catch bugs. This copy of the game starts others on the same
## computer, tells them what to do, and checks that everyone sees the same things:
##   godot --headless --path . --script tests/friends.gd
## Add the name of one test, like "-- meeting", to run only that one.

const PLAYS: Array[String] = ["meeting", "sailing", "skirmish", "parting", "manners"]
const FRAMES := 30 # a second

var _wires := TCPServer.new() # the other copies listen for orders on these


## Another copy of the game.
class Friend:
	extends RefCounted
	var called := ""
	var wire: StreamPeerTCP
	var tree: SceneTree
	var _count := 0
	var _answers: Dictionary[int, Variant] = {}

	## Runs some code over there. It can use `main` and `test`, like the tests here do.
	func run(code: String, patience := 60.0) -> Variant:
		_count += 1
		var number := _count
		wire.put_var([number, code])
		var until := Time.get_ticks_msec() + int(patience * 1000.0)
		while number not in _answers:
			await tree.process_frame
			wire.poll()
			while wire.get_available_bytes() > 0:
				var answer: Array = wire.get_var()
				_answers[answer[0]] = answer[1]
			if Time.get_ticks_msec() > until or wire.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				tree.call("_check", false, "%s never answered: %s" % [called, code])
				return null
		var said: Variant = _answers[number]
		_answers.erase(number)
		return said

	## Finds something out over there.
	func ask(what: String) -> Variant:
		return await run("return " + what)


func _initialize() -> void:
	Engine.max_fps = FRAMES
	var only := OS.get_cmdline_user_args()
	if only.size() == 3 and only[0] == "friend":
		await _take_orders(only[1], int(only[2]))
		quit()
		return
	for play in PLAYS:
		if only.is_empty() or play in only:
			print("--- ", play)
			await _start("friends_" + play)
			main.captain.nickname = "Robin"
			await call(play)
			_release_keys()
			main.free()
	for i in 4:
		await process_frame
		OS.delay_msec(40)
	print("PLAYTEST ", "PASSED" if failures == 0 else "FAILED (%d problems)" % failures)
	quit(mini(failures, 1))


# --- The other copies -----------------------------------------------------------------

## Starts another copy of the game. It still has to join.
func _call_friend(called: String) -> Friend:
	if not _wires.is_listening():
		for port in range(28600, 28650):
			if _wires.listen(port, "127.0.0.1") == OK:
				break
	OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--script", "tests/friends.gd", "--", "friend", called, str(_wires.get_local_port())])
	var friend := Friend.new()
	friend.called = called
	friend.tree = self
	for i in FRAMES * 90:
		await process_frame
		if _wires.is_connection_available():
			friend.wire = _wires.take_connection()
			friend.wire.set_no_delay(true)
			return friend
	_check(false, "%s's copy of the game starts" % called)
	return null


## What another copy does: waits for orders, and stops when the wire goes dead.
func _take_orders(called: String, port: int) -> void:
	await _start("friend_%s_%d" % [called, port])
	main.captain.nickname = called
	var wire := StreamPeerTCP.new()
	wire.connect_to_host("127.0.0.1", port)
	while wire.get_status() in [StreamPeerTCP.STATUS_CONNECTING, StreamPeerTCP.STATUS_CONNECTED]:
		await process_frame
		wire.poll()
		while wire.get_status() == StreamPeerTCP.STATUS_CONNECTED and wire.get_available_bytes() > 0:
			_obey(wire, wire.get_var())
	main.free()


func _obey(wire: StreamPeerTCP, order: Array) -> void:
	var script := GDScript.new()
	script.source_code = "extends RefCounted\nvar main: Node\nvar test: SceneTree\nfunc go() -> Variant:\n\t%s\n\treturn null\n" % "\n\t".join(order[1].split("\n"))
	if script.reload() != OK:
		print("  %s can't do this: %s" % [main.captain.nickname, order[1]])
		wire.put_var([order[0], null])
		return
	var plan: RefCounted = script.new()
	plan.set("main", main)
	plan.set("test", self)
	var answer: Variant = await plan.call("go")
	wire.poll()
	if wire.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		wire.put_var([order[0], answer])


## Calls a friend and has them join your game.
func _invite(called: String) -> Friend:
	if main.party.state == Party.State.ALONE:
		_check(main.party.host(), "you can host a game")
	var friend: Friend = await _call_friend(called)
	if friend:
		var before: int = main.party.mates.size()
		await friend.run("main.party.join(\"127.0.0.1\", %d)" % main.party.port)
		_check(await _until(func() -> bool: return main.party.mates.size() == before + 1, 12.0), "%s can join" % called)
	return friend


func _pause(seconds: float) -> void:
	await create_timer(seconds).timeout
	await process_frame # timers run out at the end of a frame, and that's too late to press a key in it


## Goes ashore at a village with a friend.
func _go_ashore_with(called: String, number := 0) -> Friend:
	main.spawn_menu.spawned.emit(main.villages()[number])
	await _pause(0.3)
	var friend := await _invite(called)
	await _pause(0.8)
	await friend.run("main.spawn_menu.spawned.emit(main.spawn_menu.village)")
	await _pause(0.8)
	return friend


## Two places should be the same, give or take a bit.
func _is_close(a: Variant, b: Variant, by: float, what: String) -> void:
	var away: float = a.distance_to(b) if a is Vector3 and b is Vector3 else INF
	_check(away <= by, "%s (%s and %s are %.2f m apart)" % [what, a, b, away])


# --- Tests ----------------------------------------------------------------------------

## A friend joins, you meet at a village, and you can see each other walk about.
func meeting() -> void:
	main.spawn_menu.spawned.emit(main.villages()[2])
	await _pause(0.3)
	var sam := await _invite("Sam")
	if not sam:
		return
	await _pause(1.0)
	var mate: Mate = main.party.mates[0]
	_check(mate.called == "Sam" and mate.seat == 1, "you know who joined")
	_check(await sam.ask("main.party.mates.size()") == 1 and await sam.ask("main.party.mates[0].called") == "Robin", "they know who you are")
	for number: int in [0, 1, 3, 2]:
		main.spawn_menu.spawned.emit(main.villages()[number])
		await _pause(0.4)
		await sam.run("main.open_spawn_menu()")
		_check(await sam.ask("main.spawn_menu.village.island.display_name") == main.villages()[number].island.display_name, "they can start at %s if that's where you are" % main.villages()[number].island.display_name)
	_check(not mate.visible and mate.place == Mate.Place.AWAY, "you can't see somebody who's in a menu")
	await sam.run("main.spawn_menu.spawned.emit(main.spawn_menu.village)")
	await _pause(1.5)
	_check(mate.visible and mate.place == Mate.Place.WORLD, "you can see them once they've come ashore")
	_is_close(mate.global_position, await sam.ask("main.player.global_position"), 0.1, "they're standing where they think they are")
	_is_close(main.player.global_position, await sam.ask("main.party.mates[0].global_position"), 0.1, "and so are you")
	_check(mate.ship.moored_at == main.villages()[2] and mate.ship.berth == 1 and main.ship.berth == 0, "each ship has its own berth")
	_is_close(mate.ship.position, await sam.ask("main.ship.position"), 0.1, "their ship's in it")
	_check(mate.ship.type == main.ship.type and mate.gangplank.visible, "with a plank to the pier")
	var number: int = main._count_windows()
	_check(await sam.ask("main._count_windows()") > number, "two windows on one computer don't share a save")


## You sail somewhere with a friend aboard, then they take the wheel, fire the cannons and moor her.
func sailing() -> void:
	var sam := await _go_ashore_with("Sam", 1)
	var ship: Ship = main.ship
	var mate: Mate = main.party.mates[0]
	await sam.run("test._face(main.party.mates[0].ship.position)")
	_check(await sam.ask("await test._press_for(\"Board Robin's ship\")"), "they're offered your ship when they look at it")
	await _get_to_wheel()
	_check(main.player.mode == Player.Mode.WHEEL and main.player.ship == ship, "you take your own wheel")
	await _pause(0.4)
	_check(mate.on == ship and main.party.aboard(ship) == [mate], "they're on your ship")
	_hold("move_forward", true)
	await _pause(8.0)
	_release_keys()
	_check(main.moored_at == null and ship.speed > 5.0, "you set sail together")
	_check(mate.on == ship and await sam.ask("main.player.ship == main.party.mates[0].ship and main.player.is_aboard()"), "they come along")
	_is_close(ship.to_local(mate.global_position), await sam.ask("main.player.ship.to_local(main.player.global_position)"), 0.15, "they stay in the same place on deck")
	_is_close(ship.position, await sam.ask("main.player.ship.position"), 4.0, "the ship's in the same place for both of you")
	_check(await sam.ask("main.party.mates[0].person.pose") == Person.Pose.STEER, "they see you at the wheel")
	_check(await sam.ask("main.ship.moored_at != null"), "their own ship waits in the harbour")

	await sam.ask("await test._walk_to_wheel()")
	_check(await sam.ask("main.hud.get_node(\"%OfferText\").text") != "Take the wheel", "they can't take the wheel while you have it")
	main.player.leave_wheel()
	await _pause(0.5)
	_check(await sam.ask("await test._press_for(\"Take the wheel\")"), "they can once you let go")
	var heading := ship.heading
	await sam.run("test._hold(\"move_forward\", true)\ntest._hold(\"move_right\", true)")
	await _pause(2.5)
	await sam.run("test._release_keys()")
	_check(main.party.helmsman(ship) == mate and wrapf(heading - ship.heading, -PI, PI) > 0.5, "they can steer your ship")
	main.player.take_wheel()
	await _pause(0.6)
	_check(main.player.mode == Player.Mode.WHEEL and await sam.ask("main.player.mode") == Player.Mode.DECK, "if you both hold the wheel, whoever was here first keeps it")
	main.player.leave_wheel()
	var balls: int = main.captain.supplies[Captain.CANNONBALLS]
	var theirs: int = await sam.ask("main.captain.supplies[Captain.CANNONBALLS]")
	await sam.run("main.player.yaw = -90.0\nmain.player.pitch = -4.0\nawait test._pause(0.2)\nawait test._tap(\"fire\")")
	await _pause(1.0)
	_check(main.captain.supplies[Captain.CANNONBALLS] == balls - ship.guns() and await sam.ask("main.captain.supplies[Captain.CANNONBALLS]") == theirs, "they fire your cannons, with your cannonballs")
	_check(ship.loading[1] > 2.0 and await sam.ask("main.player.ship.loading[1] > 2.0"), "you both see them loading")
	_check(await sam.ask("test.heard.has(\"cannon\")") and heard.has("cannon"), "you both hear them")

	ship.hurt(30.0)
	await _pause(0.4)
	_check(await sam.ask("main.hud.get_node(\"%Mend\").visible"), "they see that she's broken")
	await sam.run("await test._tap(\"repair\")")
	await _pause(0.6)
	_check(main.carpenter.is_busy and await sam.ask("main.player.ship.is_mending"), "they can have her mended")
	_check(await _until(func() -> bool: return ship.hull == ship.max_hull(), 14.0), "with your wood")

	var home: Village = main.villages()[1]
	ship.place(home.harbor() + Vector3(0.0, 0.0, 20.0), 0.0)
	await _pause(0.5)
	_check(await sam.ask("await test._walk_to_wheel()") and await sam.ask("await test._press_for(\"Take the wheel\")"), "they take the wheel again")
	_check(await sam.ask("await test._press_for(\"Moor at %s\")" % home.island.display_name), "they're asked whether to moor")
	await _pause(1.8)
	_check(main.moored_at == home and main.player.mode == Player.Mode.FOOT and home.is_on_pier(main.player.position, 0.0), "she's moored, and you're on the pier")
	_check(await sam.ask("main.player.mode") == Player.Mode.FOOT, "so are they")
	_is_close(mate.global_position, await sam.ask("main.player.global_position"), 0.1, "in the same place for both of you")


## Two ships against the skeletons. Everyone has to agree about who's been hit.
func skirmish() -> void:
	var sam := await _go_ashore_with("Sam", 3)
	var mate: Mate = main.party.mates[0]
	var enemy: SkeletonShip = main.skeletons.everyone()[0]
	var there := "main.skeletons.everyone()[0]"
	for i in main.merchants.everyone().size(): # skeletons would go for a merchant that's right next to them
		main.merchants.everyone()[i].place(Vector3(600.0 + i * 60.0, 0.0, 900.0), 0.0)
	await sam.run("main.player.board(main.ship.model.eye + Vector3(0.0, 0.0, -1.5), main.ship)\nmain.ship.place(Vector3(-250.0, 0.0, -20.0), 0.0)")
	main.player.board(main.ship.model.eye + Vector3(0.0, 0.0, -1.5), main.ship)
	main.ship.place(Vector3(-210.0, 0.0, -20.0), 0.0)
	await _until(func() -> bool: return World.flat_distance(mate.ship.position, Vector3(-250.0, 0.0, -20.0)) < 5.0, 5.0)
	main.battle.broadside(main.ship, -1.0, mate.ship.position + Vector3.UP, Vector3.ZERO, 12.0, 0.0)
	await _pause(2.0)
	_check(await sam.ask("main.ship.hull == main.ship.max_hull() and main.party.mates[0].ship in main.ship.hit_by"), "cannonballs don't hurt your friends")
	main.ship.place(Vector3(-290.0, 0.0, 150.0), 0.0)
	enemy.place(Vector3(-200.0, 0.0, -20.0), 0.0)
	enemy.mood = SkeletonShip.Mood.PATROL
	_check(await _until(func() -> bool: return enemy.mood == SkeletonShip.Mood.HUNT and enemy.prey == mate.ship, 5.0), "skeletons go for your friend if they're closer")
	_check(await sam.ask("await test._until(func(): return %s.mood == SkeletonShip.Mood.HUNT and %s.prey == main.ship and test.heard.has(\"horn\"), 5.0)" % [there, there]), "your friend knows it, and hears the horn")
	_check(await _until(func() -> bool: return mate.ship.hull < mate.ship.max_hull(), 40.0), "the skeletons hit their ship")
	await _pause(0.5)
	_check(absf(mate.ship.hull - await sam.ask("main.ship.hull")) < 0.1, "you both know how much is left of it")
	_check(main.ship.hull == main.ship.max_hull(), "yours is fine")

	enemy.think([], main.world, main.battle, 0.0)
	enemy.set("reload", 9999.0)
	enemy.set("_loading", 9999.0)
	var before := enemy.hull
	await sam.run("main.battle.broadside(main.ship, 1.0 if %s.position.x > main.ship.position.x else -1.0, %s.position + Vector3.UP, %s.velocity(), 12.0, 0.0)" % [there, there, there])
	await _pause(2.5)
	_check(enemy.hull < before, "your friend can hurt them")
	_check(absf(enemy.hull - await sam.ask(there + ".hull")) < 0.1, "you both know how much is left of them")
	_check(mate.ship in enemy.hit_by, "you know who did it")

	await sam.run("%s.hurt(500.0, main.ship)" % there)
	_check(await _until(func() -> bool: return enemy.mood == SkeletonShip.Mood.SINK, 5.0), "it goes down")
	_check(await sam.ask("await test._until(func(): return %s.mood == SkeletonShip.Mood.SINK, 5.0)" % there), "for your friend too")
	var chests := func(item: Loot) -> bool: return item.gold_max == enemy.patrol.gold_max
	_check(main.flotsam.loot.any(chests), "there's a chest for you")
	_check(await sam.ask("main.flotsam.loot.any(func(item): return item.gold_max == %d)" % enemy.patrol.gold_max), "and one for your friend")
	var gold: int = main.captain.gold
	var theirs: int = await sam.ask("main.captain.gold")
	await sam.run("for item in main.flotsam.loot:\n\tif item.gold_max == %d:\n\t\tmain.ship.place(item.position, 0.0)" % enemy.patrol.gold_max)
	await _pause(0.6)
	_check(await sam.ask("main.captain.gold") > theirs and main.captain.gold == gold, "when they take theirs, yours is still there")
	_check(main.flotsam.loot.any(chests), "you can still see it")
	var ids: Array = main.flotsam.loot.map(func(item: Loot) -> String: return item.id).filter(func(id: String) -> bool: return id != "")
	var shared: int = await sam.ask("main.flotsam.loot.filter(func(item): return item.id in %s).size()" % str(ids).replace("[", "[\"").replace("]", "\"]").replace(", ", "\", \"").replace("\"\"", "\""))
	_check(ids.size() > 4 and shared > ids.size() * 0.6, "the same things float about for both of you (%d of %d)" % [shared, ids.size()])
	main.ship.place(Vector3(0.0, 0.0, 200.0), 0.0)
	await sam.run("main.ship.hurt(999.0)")
	await _pause(1.0)
	_check(await sam.ask("main.state == main.State.SINKING") and mate.ship.hull <= 0.0, "their ship can sink")
	_check(main.state == main.State.PLAYING, "your game goes on")
	_check(await _until(func() -> bool: return mate.ship.hull == mate.ship.max_hull() and mate.ship.moored_at != null, 9.0), "it's back in a village, good as new")
	_check(await sam.ask("main.state == main.State.CHOOSING"), "and they can start again")


## Going home, with and without saying goodbye.
func parting() -> void:
	var sam := await _go_ashore_with("Sam", 0)
	var mate: Mate = main.party.mates[0]
	main.player.board(mate.ship.gangway(), mate.ship)
	await _pause(0.5)
	_check(main.is_on(mate.ship) and await sam.ask("main.party.aboard(main.ship).size()") == 1, "you're on their ship")
	await sam.run("main.party.leave()")
	await _pause(0.5)
	_check(main.party.mates.is_empty() and not Party.together, "they've gone")
	_check(main.state == main.State.CHOOSING and main.player.ship == main.ship, "without their ship, you start again in a village")
	_check(await sam.ask("main.party.mates.is_empty() and main.party.state == Party.State.ALONE and main.state == main.State.PLAYING"), "they're on their own now")
	_check(not await sam.ask("main.skeletons.everyone().any(func(ship): return ship.is_copy)"), "their computer runs the skeletons again")
	main.spawn_menu.spawned.emit(main.villages()[0])
	await sam.run("main.party.join(\"127.0.0.1\", %d)" % main.party.port)
	_check(await _until(func() -> bool: return main.party.mates.size() == 1, 8.0), "they can come back")
	await _pause(0.6)
	await sam.run("main.spawn_menu.spawned.emit(main.spawn_menu.village)")
	await _pause(0.5)
	var hour: float = await sam.ask("main.weather.hour")
	_check(absf(hour - main.weather.hour) < 0.05, "you agree on the time")
	await sam.run("main.party.sea.sleep_until(18.6)")
	await _pause(0.5)
	_check(absf(main.weather.hour - 18.6) < 0.1, "when they've slept, it's night for you as well")
	await _pause(1.5)
	_check(absf(await sam.ask("main.weather.hour") - 18.6) < 0.1, "it stays that way")
	main.party.leave()
	await _pause(1.0)
	_check(await sam.ask("main.party.state == Party.State.ALONE and main.state == main.State.PLAYING"), "when the host leaves, they carry on alone")
	_check(not await sam.ask("main.skeletons.everyone().any(func(ship): return ship.is_copy)"), "with skeletons of their own")
	_check(not paused and not await sam.ask("test.paused"), "nobody's game has stopped")


## Full crews, old copies of the game, wrong codes and strange names.
func manners() -> void:
	_check(Party.tidy("  a|b\n") == "ab" and Party.tidy(" ") == "Nameless" and Party.tidy("x".repeat(99)).length() == Party.LONGEST_NAME, "strange names get tidied up")
	for address: String in ["192.168.1.20", "10.0.0.7", "255.0.13.77"]:
		var code := JoinCode.read(JoinCode.of(address, Party.PORT + 2))
		_check(code.address == address and code.port == Party.PORT + 2 and code.problem == "", "%s survives being turned into words" % address)
	_check(JoinCode.read("banana").problem != "" and JoinCode.read("one two three four").problem != "", "nonsense isn't a code")
	var friends: Array[Friend] = []
	for called: String in ["Sam", "Alex", "Kim"]:
		friends.append(await _invite(called))
	await _pause(0.5)
	_check(main.party.mates.map(func(mate: Mate) -> int: return mate.seat) == [1, 2, 3], "everyone gets a seat of their own")
	for friend in friends:
		_check(await friend.ask("main.party.mates.size()") == 3, "%s can see everyone" % friend.called)
	var late: Friend = await _call_friend("Lee")
	await late.run("main.party.turned_away.connect(func(why): main.set_meta(\"why\", why))\nmain.party.join(\"127.0.0.1\", %d)" % main.party.port)
	await _pause(1.5)
	_check(await late.ask("main.get_meta(\"why\", \"\")") == "That crew's full.", "a fifth captain is told there's no room")
	_check(main.party.mates.size() == 3, "and doesn't get in")
	await late.run("main.party.neighbours.look()")
	await _pause(2.0)
	_check(await late.ask("main.party.neighbours.games.any(func(game): return game.title == \"Robin\" and game.is_full())"), "they can see your game on the Wi-Fi, and that it's full")
	await friends[2].run("main.party.leave()")
	await _pause(0.5)
	await late.run("main.party.join(\"127.0.0.1\", %d)" % main.party.port)
	_check(await _until(func() -> bool: return main.party.mates.size() == 3, 8.0), "there's room once somebody's left")
	await late.run("main.party.leave()\nmain.remove_meta(\"why\")\nmain.party.join(\"127.0.0.1\", 1)")
	await _pause(Party.PATIENCE + 1.5)
	_check(await late.ask("main.get_meta(\"why\", \"\")") != "", "knocking on the wrong door doesn't take forever")
