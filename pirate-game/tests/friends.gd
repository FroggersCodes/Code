extends "res://tests/playtest.gd"
## Plays the game with friends to catch bugs. This copy of the game starts others on the same
## computer, tells them what to do, and checks that everyone sees the same things:
##   godot --headless --path . --script tests/friends.gd
## Add the name of one test, like "-- meeting", to run only that one.

const PLAYS: Array[String] = ["meeting", "sailing", "climbing", "skirmish", "parting", "manners", "digging", "helping", "squabbling", "crowding",
		"delving", "brawling", "puzzling", "bossing", "chasing", "sharing", "stowing", "wrecking", "diving", "monsters", "latecoming", "telling", "waking", "pointing"]
const FRAMES := 30 # a second

var way := Quests.CINDER # the dungeon that you're going to

var _wires := TCPServer.new() # the other copies listen for orders on these
var _friends: Array[Friend] = []


## Another copy of the game.
class Friend:
	extends RefCounted
	var called := ""
	var wire: StreamPeerTCP
	var tree: SceneTree
	var errors := 0 # that they've had so far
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
				errors = answer[2]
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
	OS.add_logger(alarm)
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
	for friend in _friends:
		alarm.errors += friend.errors
	_sum_up()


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
	_friends.append(friend)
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
		wire.put_var([order[0], null, alarm.errors])
		return
	var plan: RefCounted = script.new()
	plan.set("main", main)
	plan.set("test", self)
	var answer: Variant = await plan.call("go")
	wire.poll()
	if wire.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		wire.put_var([order[0], answer, alarm.errors])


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


# --- In the dungeon -------------------------------------------------------------------

func _gate() -> WayIn:
	return _gate_to(way)


func _stand_at_gate(aside := 0.0) -> void:
	if _gate() is KingsWell:
		main.player.go_ashore(_gate().doorstep() * Vector3(aside, 0.1, 0.0), 0.0)
		return
	main.player.go_ashore(_gate().to_global(Vector3(aside, 0.3, -2.5)), rad_to_deg(_gate().global_rotation.y))


## Gives you a scroll, and knocks with it.
func _knock_with(number: int) -> void:
	main.captain.dungeon_scrolls.clear()
	main.captain.take_scroll_to(_gate().delve)
	main.captain.scroll_to(_gate().delve).number = number
	_stand_at_gate()
	await _pause(0.4)
	_gate().knocked.emit()


## Goes into the mountain with a friend, without waiting for the door.
func _go_under(friend: Friend, number: int) -> void:
	await friend.run("test._stand_at_gate(1.8)")
	await _knock_with(number)
	_check(await friend.ask("await test._until(func(): return main.dungeon.number == %d, 6.0)" % number), "the door opens for both of you")
	await _walk_in()
	await friend.run("await test._until(func(): return main.party.trip.is_inside, 5.0)\nawait test._walk_in()", 40.0)
	_check(await friend.ask("await test._until(func(): return main.dungeon.is_on and not main.player.frozen, 8.0)"), "you're both in there")
	await _pause(0.5)


## Through the door, as soon as there's something behind it.
func _walk_in() -> void:
	await _until(func() -> bool: return main.dungeon.is_dug(), 25.0)
	main.enter_dungeon()
	await _until(func() -> bool: return main.dungeon.is_on, 2.0)


## Puts you down in a room without walking there, well away from its doors.
func _drop_in(index: int, at := Vector2.ZERO) -> void:
	var room: Room = main.dungeon.rooms[index]
	main.player.go_ashore(room.to_global(room.on_floor(room.clearest_spot(at, 0.8), 0.15)), 0.0)
	main.dungeon.go_to(room)


## Puts you down in the tunnel, right in front of the way into a room.
func _drop_by(index: int) -> void:
	var door: RoomPlan.Door = main.dungeon.rooms[index].plan.doors[0]
	main.player.go_ashore(main.dungeon.to_global(door.spot + door.out * 1.6 + Vector3.UP * 0.1), rad_to_deg(atan2(door.out.x, door.out.z)))
	main.dungeon.go_to(main.dungeon.passages[main.dungeon.plan.tunnels.find(door.tunnel)])


## Which room it is, counting from 0.
func _find_room(is_right: Callable) -> int:
	for room: Room in main.dungeon.rooms:
		if is_right.call(room):
			return room.plan.index
	_check(false, "there's a room like that")
	return 0


## Everything that's in there, boiled down to one number. It should be the same for everybody.
func _whats_in_there() -> int:
	var list := []
	for room: Room in main.dungeon.rooms:
		list.append_array([room.plan.title, room.plan.middle, room._weak_walls.keys()])
		for thing: Node3D in room._urns + room._kegs + room.chests + room.piles:
			list.append(thing.transform)
		for foe in room.cast:
			list.append_array([foe.title, foe.health, foe.weapons])
	return hash(list)


## Nobody dies while this goes on.
const TOUGH := "main.fighter.health = 100.0"


func _panel() -> String:
	return main.hud.get_node("%FightText").text if main.hud.get_node("%Fight").visible else ""


## Checks that a friend sees every skeleton where you do.
func _compare_skeletons(friend: Friend) -> void:
	var there: Dictionary = await friend.ask("main.dungeon.fight.standing().reduce(func(all, one):\n\t\tall[one.id] = one.position\n\t\treturn all, {})")
	var here: Array[Guardian] = main.dungeon.fight.standing()
	_check(there.size() == here.size() and not here.is_empty(), "you see the same skeletons (%d and %d)" % [here.size(), there.size()])
	for guardian in here:
		if guardian.id in there:
			_is_close(guardian.position, there[guardian.id], 1.8, "%s is in the same place for both of you" % guardian.foe.title)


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
	await sam.run("main.player.go_ashore(main.party.mates[0].global_position + Vector3.UP * 0.05, 0.0)")
	await _bump(sam, "you don't stand inside each other")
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
	_check(await sam.ask("await test._go_to(main.villages()[1], main.villages()[1].to_local(main.party.mates[0].ship.to_global(main.party.mates[0].ship.gangway()) + Vector3(2.0, 0.0, 0.0)))"), "they can get to your ship")
	_check(await sam.ask("await test._walk_aboard(main.party.mates[0].ship)"), "they can walk up your gangplank")
	await _get_to_wheel()
	_check(main.player.mode == Player.Mode.WHEEL and main.player.ship == ship, "you take your own wheel")
	await _pause(0.4)
	_check(mate.on == ship and main.party.aboard(ship) == [mate], "they're on your ship")
	_hold("move_forward", true)
	await _pause(8.0)
	_release_keys()
	_check(main.moored_at == null and ship.speed > 5.0, "you set sail together")
	await sam.run("main.player.board(main.party.mates[0].ship.to_local(main.party.mates[0].global_position), main.party.mates[0].ship)")
	await _pause(0.8)
	_check(main.player.mode == Player.Mode.WHEEL, "nobody can push you away from the wheel")
	_check(await sam.ask("World.flat_distance(main.player.global_position, main.party.mates[0].global_position)") > Player.ELBOWS * 0.8, "they make room for you instead")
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

	# They take one of your cannons, and then a hammer.
	await sam.run("main.player.man_gun(main.player.ship.model.cannons.find(1.0, 0))\nmain.player.yaw = -80.0\nmain.player.pitch = 5.0")
	await _pause(0.8)
	balls = main.captain.supplies[Captain.CANNONBALLS]
	var gun := ship.model.cannons.find(1.0, 0)
	_check(mate.doing == Mate.Doing.GUNNING and mate.gun() == gun and gun in ship.held, "they're behind a cannon")
	_check(absf(gun.aim.x - deg_to_rad(10.0)) < 0.03 and absf(gun.aim.y - deg_to_rad(5.0)) < 0.03, "you see where they point it (%s)" % gun.aim)
	await sam.run("await test._tap(\"fire\")")
	await _pause(0.5)
	_check(main.captain.supplies[Captain.CANNONBALLS] == balls - 1 and await sam.ask("main.player.gun.loading > 0.0"), "they fire it with your cannonball")
	await sam.run("main.player.leave_gun()")
	ship.hurt(30.0)
	await _pause(0.4)
	_check(Breaches.count(ship.breached) == 3 and await sam.ask("main.player.ship.breached") == ship.breached, "you both see the same holes")
	var hull := ship.hull
	await sam.run("""
		var ship: Ship = main.player.ship
		var place := 0
		while ship.breached & 1 << place == 0:
			place += 1
		main.player.board(ship.model.keep_on_deck(ship.breaches.place_of(place) + Vector3(-signf(ship.breaches.place_of(place).x) * 0.9, 0.0, 0.0), 0.3), ship)
		await test._pause(0.2)
		test._look_down_at(ship.to_global(ship.breaches.place_of(place)))
		await test._pause(0.2)
		test._hold("use", true)""".dedent().strip_edges())
	await _pause(1.2)
	_check(mate.doing == Mate.Doing.NAILING and mate.person.pose == Person.Pose.NAIL, "you see them hammering")
	await _pause(1.6)
	await sam.run("test._hold(\"use\", false)")
	_check(is_equal_approx(ship.hull, hull + Carpenter.PLANK) and Breaches.count(ship.breached) == 2, "and that mends her")
	_check(await sam.ask("main.hud.get_node(\"%Mend\").visible"), "they see that she's broken")
	await sam.run("await test._tap(\"repair\")")
	await _pause(0.6)
	_check(main.carpenter.is_busy and await sam.ask("main.player.ship.is_mending"), "they can have her mended")
	_check(await _until(func() -> bool: return ship.hull == ship.max_hull(), 25.0), "with your wood")

	var home: Village = main.villages()[1]
	ship.place(home.harbor() + Vector3(0.0, 0.0, 20.0), 0.0)
	await _pause(0.5)
	_check(await sam.ask("await test._walk_to_wheel()") and await sam.ask("await test._press_for(\"Take the wheel\")"), "they take the wheel again")
	_check(await sam.ask("await test._press_for(\"Moor at %s\")" % home.island.display_name), "they're asked whether to moor")
	await _pause(1.8)
	_check(main.moored_at == home and main.player.mode == Player.Mode.DECK, "she's moored, and you're still on deck")
	_check(await sam.ask("main.player.mode") == Player.Mode.DECK, "so are they")
	_is_close(ship.to_local(mate.global_position), await sam.ask("main.player.ship.to_local(main.player.global_position)"), 0.1, "in the same place for both of you")
	_check(ship.plank_side != 0.0 and await sam.ask("main.player.ship.plank_side") == ship.plank_side, "the gangplank's out for both of you")
	_check(await _walk_ashore() and home.is_on_pier(main.player.position, 0.0), "you can walk down it")


## A friend climbs up your ladder at sea, and jumps off again.
func climbing() -> void:
	var sam := await _go_ashore_with("Sam", 1)
	var ship: Ship = main.ship
	var mate: Mate = main.party.mates[0]
	main.moored_at = null
	ship.place(Vector3(-250.0, 0.0, -20.0), 0.0)
	ship.anchored = true
	main.player.board(Vector3(0.0, 0.0, ship.gangway().z))
	await _pause(0.5)
	await sam.run("main.player.go_ashore(Vector3%s, 0.0)" % ship.to_global(Vector3(7.0, -1.3, ship.model.gangway.z)))
	await _pause(0.6)
	_check(mate.doing == Mate.Doing.SWIMMING, "they're swimming next to your ship")
	# They go up while you watch.
	var poses: Dictionary[int, bool] = {}
	var opened := [false]
	var highest := [0.0]
	var jump := [0.0]
	var last := [mate.global_position]
	var look := func() -> void:
		poses[mate.person.pose] = true
		opened[0] = opened[0] or ship.model._open[1] > 0.9
		if mate.doing == Mate.Doing.CLIMBING:
			highest[0] = maxf(highest[0], mate.global_position.y - ship.position.y)
		jump[0] = maxf(jump[0], last[0].distance_to(mate.global_position))
		last[0] = mate.global_position
	process_frame.connect(look)
	_check(await sam.ask("await test._climb_aboard(main.party.mates[0].ship)"), "they can climb aboard your ship")
	await _pause(0.5)
	_check(poses.has(Person.Pose.CLIMB), "you see them climb")
	_check(opened[0] and ship.model._open[1] < 0.1, "the gate opens for them and shuts again")
	_check(highest[0] > ship.model.gangway.y - 0.3, "they go all the way up (%.2f m)" % highest[0])
	_check(mate.on == ship and main.party.aboard(ship) == [mate], "they're on your ship")
	_is_close(ship.to_local(mate.global_position), await sam.ask("main.player.ship.to_local(main.player.global_position)"), 0.15, "in the same place for both of you")
	poses.clear()
	await sam.run("test._face(main.player.ship.to_global(Vector3(12.0, 0.0, main.player.ship.gangway().z)))\ntest._hold(\"move_forward\", true)\ntest._tap(\"jump\")\nawait test._pause(0.9)\ntest._release_keys()")
	await _pause(0.9)
	_check(poses.has(Person.Pose.LEAP) and mate.on == null and mate.doing == Mate.Doing.SWIMMING, "you see them jump off and swim")
	_check(jump[0] < 1.2, "and they never skip from one place to another (%.2f m at most)" % jump[0])
	process_frame.disconnect(look)
	# And you can visit them.
	_check(await sam.ask("main.ship.moored_at != null"), "their own ship's still at the pier")


## Puts both of you in the same spot, and checks that you make room for each other.
func _bump(friend: Friend, what: String) -> void:
	await _pause(0.9)
	var gap := World.flat_distance(main.player.global_position, main.party.mates[0].global_position)
	_check(gap > Player.ELBOWS * 0.8 and gap < 1.6, "%s (%.2f m apart)" % [what, gap])
	gap = await friend.ask("World.flat_distance(main.player.global_position, main.party.mates[0].global_position)")
	_check(gap > Player.ELBOWS * 0.8 and gap < 1.6, "your friend thinks so too (%.2f m)" % gap)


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
	await sam.run("await test._until(func(): return World.flat_distance(main.party.mates[0].ship.position, Vector3(-210.0, 0.0, -20.0)) < 5.0, 5.0)")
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
	await sam.run("for item in main.flotsam.loot:\n\tif item.gold_max == %d:\n\t\tmain.ship.place(item.position, 0.0)" % enemy.patrol.gold_max)
	await _pause(0.6)
	_check(await sam.ask("main.captain.shelves.size()") >= 1 and main.captain.shelves.is_empty(), "when they take theirs, yours is still there")
	_check(mate.ship.treasure.size() == await sam.ask("main.captain.shelves.size()"), "you can see it on their shelves")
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


## Gives you a scroll, and puts both of you next to the X.
func _go_digging(sam: Friend, level: int) -> Treasure:
	var scroll: Scroll = main.world.bury_treasure(main.captain.scrolls)
	scroll.level = level
	var chest := await _follow(scroll)
	await sam.run("main.player.go_ashore(Vector3%s, 0.0)\nawait test._pause(1.0)\nawait test._walk_to(Vector3%s, 10.0, 1.5)" % [chest.position + Vector3(0.0, 8.0, 5.0), chest.position])
	return chest


## What a friend calls an X of yours.
func _their_name_for(chest: Treasure) -> String:
	return "main.discoveries.treasure_on(main.world.islands[%d], 0)" % main.world.islands.find(chest.island)


## A friend digs at your X, you beat the skeletons together, and you both get what's in the chest.
func digging() -> void:
	var sam := await _go_ashore_with("Sam", 0)
	var chest := await _go_digging(sam, 2)
	var theirs := _their_name_for(chest)
	_check(await sam.ask(theirs + " != null"), "they can see your X")
	_is_close(chest.position, await sam.ask(theirs + ".position"), 0.01, "it's in the same place")
	main.fighter.take(main.fighter.everything[0])
	await sam.run("main.fighter.take(main.fighter.everything[0])\nawait test._wake()")
	await _pause(0.4)
	var fight: Ambush = main.party.fights.yours()
	_check(fight != null and fight.is_copy and fight.threat.level == 2, "they wake the skeletons, and you're in the fight too")
	_check(await sam.ask("main.ambush.is_yours()") and not main.ambush.is_on(), "their computer runs it")
	_check(not chest.get_node("Hole").visible == false, "you can see the hole they've dug")
	var usual: int = fight.threat.waves[0].foes.size()
	var expected := usual + roundi(usual * Ambush.MORE)
	_check(await _until(func() -> bool: return fight.standing().size() == expected, 8.0), "there are more of them for two (%d instead of %d)" % [fight.standing().size(), usual])
	await _pause(0.5)
	var there: Dictionary = await sam.ask("main.ambush.standing().reduce(func(all, one):\n\t\tall[one.id] = one.position\n\t\treturn all, {})")
	for guardian in fight.standing():
		_is_close(guardian.position, there.get(guardian.id), 1.6, "%s is in the same place for both of you" % guardian.foe.title)
	var one := fight.standing()[0]
	var before: float = await sam.ask("main.ambush.find(%d).health" % one.id)
	one.hurt(5.0, Vector3.FORWARD)
	_check(await sam.ask("await test._until(func(): return absf(main.ambush.find(%d).health - %f) < 0.1, 2.0)" % [one.id, before - 5.0]), "you can hurt them")
	_check(await _until(func() -> bool: return absf(one.health - before + 5.0) < 0.1, 2.0), "you both know how much health they've got left (%.0f, %.0f)" % [before, one.health])
	_check(await _until(func() -> bool: return main.fighter.health < 100.0, 20.0), "their skeletons can hurt you")

	sam.run("await test._until(func():\n\t\ttest._duel()\n\t\tif main.fighter.health < 40.0:\n\t\t\tmain.fighter.health = 100.0\n\t\treturn not main.ambush.is_on(), 110.0)\ntest._release_keys()", 115.0)
	var won := await _until(func() -> bool:
		_duel()
		if main.fighter.health < 40.0:
			main.fighter.health = 100.0
		return not fight.is_on(), 110.0)
	_release_keys()
	_check(won and chest.is_safe, "you can beat them together")
	_check_heard(["bones", "rattle", "swing", "toll"])
	await _pause(0.4)
	_check(await sam.ask(theirs + ".is_safe"), "you both know that it's safe")
	_check(await _walk_to(chest.position, 15.0, 1.0), "you can get back to the X")
	await sam.run("await test._walk_to(Vector3%s, 15.0, 2.0)" % chest.position)
	_hold("use", true)
	await _pause(3.2)
	_release_keys()
	await _pause(Treasure.PACKED + 0.5)
	_check(main.porter.burdens.size() == 1 and main.captain.scrolls.is_empty(), "you dig it up")
	var found: Burden = main.porter.burdens[0]
	_check(found.prize.worth >= 180 and found.prize.is_shared and found.visible, "there's a chest for the two of you (%d gold)" % found.prize.worth)
	_check(await sam.ask("main.porter.burdens.size()") == 1 and await sam.ask("main.porter.burdens[0].visible") and await sam.ask("main.porter.burdens[0].prize.worth") == found.prize.worth, "it's the same one for both of you")
	_is_close(found.global_position, await sam.ask("main.porter.burdens[0].global_position"), 0.02, "in the same place")
	_check(not main.captain.stuff.is_empty() and await sam.ask("not main.captain.stuff.is_empty()"), "you each get something to forge with")
	_check(await sam.ask(theirs) == null, "the X is gone for both of you")


## Getting knocked out isn't so bad with a friend around.
func helping() -> void:
	var sam := await _go_ashore_with("Sam", 3)
	var mate: Mate = main.party.mates[0]
	var knock_out := "main.fighter.burn(500.0, main.player.position + Vector3.FORWARD)"
	await sam.run(knock_out)
	await _pause(1.0)
	_check(await sam.ask("main.player.has_fallen and main._waiting > 0.0"), "they're knocked out, and they wait for you")
	_check(mate.doing == Mate.Doing.LYING and mate.person.pose == Person.Pose.LIE, "you can see them lying there")
	_check(await sam.ask("main.hud.get_node(\"%OfferText\").text") == "Hold to give up", "they can give up")
	_check(await _walk_to_moving(func() -> Vector3: return mate.global_position, 10.0, 1.4), "you can get to them")
	await _pause(0.2)
	_check(main.hud.get_node("%OfferText").text == "Help Sam up", "you can help them up")
	_hold("use", true)
	await _pause(Mate.HELP_SECONDS + 0.4)
	_release_keys()
	await _pause(0.3)
	_check(await sam.ask("not main.player.has_fallen and not main.player.frozen and main.fighter.health > 30.0"), "they're back on their feet")
	_check(mate.is_standing() and main.hud.get_node("%OfferText").text != "Help Sam up", "you can see that")
	_check(await sam.ask("main.player.mode") == Player.Mode.FOOT, "right where they were")

	await sam.run(knock_out)
	await _pause(0.5)
	await sam.run("test._hold(\"use\", true)\nawait test._pause(1.5)\ntest._release_keys()")
	await _pause(3.0)
	_check(await sam.ask("main.is_on(main.ship) and main.fighter.health == 100.0 and not main.player.frozen"), "if they give up, they wake up on their ship")

	var chest := await _go_digging(sam, 1)
	await _wake()
	await _until(func() -> bool: return main.ambush.standing().size() == 5, 8.0)
	await sam.run(knock_out)
	await _pause(0.4)
	_check(await _until(func() -> bool: return main.ambush.standing().all(func(guardian: Guardian) -> bool: return guardian.prey == main.player), 2.0), "they all go for you when your friend's down")
	_check(await sam.ask("main._waiting > 0.0"), "your friend's still waiting")
	main.fighter.burn(500.0, main.player.position)
	await _pause(0.5)
	_check(main.ambush.standing().any(func(guardian: Guardian) -> bool: return guardian.mood == Guardian.Mood.CHEER), "they cheer once you're both down")
	_check(await _until(func() -> bool: return main.is_on(main.ship), 6.0), "you wake up on your ship")
	await _pause(1.0)
	_check(await sam.ask("main.is_on(main.ship)"), "and they wake up on theirs")
	_check(not main.ambush.is_on() and not chest.is_safe and main.captain.scrolls.size() == 1, "the skeletons go back to sleep, and you keep your scroll")
	_check(await sam.ask("main.party.fights.yours() == null and not %s.is_safe" % _their_name_for(chest)), "for both of you")


## Both of you dig at the same moment, and somebody leaves in the middle of a fight.
func squabbling() -> void:
	var sam := await _go_ashore_with("Sam", 1)
	var chest := await _go_digging(sam, 1)
	sam.run("await test._wake()")
	await _wake()
	await _pause(0.6)
	_check(main.ambush.is_yours() and main.party.fights.yours() == main.ambush, "if you both wake them, it's the fight of whoever was here first")
	_check(await sam.ask("not main.ambush.is_on() and main.party.fights.yours() != null and main.party.fights.yours().is_copy"), "and the other one joins in")
	await _until(func() -> bool: return main.ambush.standing().size() == 5, 8.0)
	await _pause(0.3)
	_check(await sam.ask("main.party.fights.yours().standing().size()") == 5 and await sam.ask("get_nodes_in_group(\"guardians\").size()".replace("get_nodes", "test.get_nodes")) == 5, "nobody sees any skeletons that aren't there")
	main.player.go_ashore(main.ship.position + Vector3.UP * 3.0, 0.0)
	await _pause(1.0)
	_check(main.ambush.is_on() and main.party.fights.yours() == null, "if you leave, it carries on without you")
	_check(await sam.ask("main.party.fights.yours() != null"), "your friend's still in it")
	_check(main.ambush.standing().all(func(guardian: Guardian) -> bool: return guardian.prey == main.party.mates[0]), "they all go for your friend")
	await sam.run("main.party.leave()")
	await _pause(0.6)
	_check(not main.ambush.is_on() and not chest.is_safe, "when they've gone home, the skeletons go back to sleep")
	_check(await sam.ask("main.party.fights.yours() == null and test.get_nodes_in_group(\"guardians\").is_empty() and test.get_nodes_in_group(\"treasures\").is_empty()"), "and there's nothing left of it on their computer")

	await sam.run("main.party.join(\"127.0.0.1\", %d)" % main.party.port)
	_check(await _until(func() -> bool: return main.party.mates.size() == 1, 8.0), "they come back")
	await _pause(0.5)
	_check(await sam.ask(_their_name_for(chest) + " != null"), "and see your X again")
	await sam.run("main.spawn_menu.spawned.emit(main.spawn_menu.village)")
	await _pause(0.5)
	main.player.go_ashore(chest.position + Vector3(0.0, 2.0, 4.0), 0.0)
	await _pause(1.0)
	await _walk_to(chest.position, 10.0, 1.0)
	await _wake()
	await _until(func() -> bool: return main.ambush.standing().size() == 3, 8.0)
	await _pause(0.5)
	_check(await sam.ask("main.party.fights.yours() == null and test.get_nodes_in_group(\"guardians\").size() == 3"), "they know about a fight that's far away, but aren't in it")
	main.party.leave()
	await _pause(0.8)
	_check(main.ambush.is_on() and main.ambush.standing().size() == 3, "when you stop playing together, your fight goes on")
	_check(await sam.ask("test.get_nodes_in_group(\"guardians\").is_empty() and test.get_nodes_in_group(\"treasures\").is_empty()"), "but not for them")


## You dig at Sam's X, and Ann joins in the middle of it.
func crowding() -> void:
	var sam := await _go_ashore_with("Sam", 2)
	var spot: Vector3 = await sam.ask("(func():\n\t\tvar scroll = main.world.bury_treasure(main.captain.scrolls)\n\t\tscroll.level = 2\n\t\tmain.captain.scrolls.append(scroll)\n\t\tmain.discoveries.refresh()\n\t\treturn main.world.island_named(scroll.island).to_global(scroll.spot)).call()")
	await _pause(0.4)
	var chests := get_nodes_in_group("treasures")
	_check(chests.size() == 1 and chests[0].whose == main.party.mates[0].seat, "you can see an X of theirs")
	main.player.go_ashore(spot + Vector3(0.0, 8.0, 4.0), 0.0)
	await _pause(1.0)
	await _walk_to(spot, 10.0, 1.0)
	await _wake()
	await _until(func() -> bool: return main.ambush.standing().size() >= 3, 8.0)
	var ann := await _invite("Ann")
	await _pause(2.0)
	_check(await ann.ask("test.get_nodes_in_group(\"treasures\").size()") == 1, "somebody who joins later can see it too")
	_check(await ann.ask("test.get_nodes_in_group(\"guardians\").size()") == main.ambush.guardians.size(), "and the skeletons")
	await ann.run("main.spawn_menu.spawned.emit(main.spawn_menu.village)\nawait test._pause(0.5)\nmain.player.go_ashore(Vector3%s, 0.0)" % (spot + Vector3(3.0, 6.0, 3.0)))
	await _pause(1.5)
	_check(await ann.ask("main.party.fights.yours() != null and main.party.fights.yours().wave == 1"), "and she can join in")
	_check(main.ambush.people().size() == 2, "Sam's still at the village, so there are two of you")
	await _until(func() -> bool:
		_beat_them()
		main.fighter.health = 100.0
		return not main.ambush.is_on(), 40.0)
	await _pause(0.5)
	_check(await _walk_to(spot, 10.0, 1.0), "you get back to it")
	_hold("use", true)
	await _pause(3.2)
	_release_keys()
	await _pause(0.4)
	_check(main.porter.burdens.size() == 1 and not main.captain.stuff.is_empty(), "you dig up Sam's treasure")
	_check(await ann.ask("main.porter.burdens.size() == 1 and not main.captain.stuff.is_empty()"), "Ann can see it, and gets some of what was in it")
	_check(await sam.ask("main.porter.burdens.size() == 1 and not main.captain.stuff.is_empty() and main.captain.scrolls.is_empty()"), "and so does Sam, because it was their scroll")
	_check(await sam.ask("main.party.fights.yours() == null"), "they weren't in the fight")


## A friend follows you into the mountain. What you find there is for both of you.
func delving() -> void:
	var sam := await _go_ashore_with("Sam", 0)
	var down: Dungeon = main.dungeon
	await sam.run("main.captain.take_scroll_to(test._gate().delve)\ntest._stand_at_gate(1.8)")
	await _knock_with(3)
	await _pause(0.5)
	_check(_gate().is_open and await sam.ask("test._gate().is_open and main.dungeon.number == 3"), "they see the door open")
	_check(await sam.ask("main.hud.get_node(\"%MessageText\").text") == "Robin has opened the iron door. You can follow them in.", "they know that it was you")
	await _pause(4.6)
	await sam.run("await test._walk_to(test._gate().to_global(Vector3(0.6, 0.0, ForgeGate.FACE - 5.9)), 6.0, 0.4)")
	_check(await sam.ask("not main.dungeon.is_on and main.hud.get_node(\"%MessageText\").text == \"Robin has to go in first.\""), "they can't go in before you do")
	await _walk_to(_gate().to_global(Vector3(-0.6, 0.0, ForgeGate.FACE - 5.2)), 10.0, 0.4)
	_hold("move_forward", true)
	_check(await _until(func() -> bool: return down.is_on, 5.0), "you walk in")
	_release_keys()
	_check(await sam.ask("await test._until(func(): return main.dungeon.is_on, 5.0)"), "and they're right behind you")
	await _pause(1.0)
	var mate: Mate = main.party.mates[0]
	_check(await sam.ask("test._whats_in_there()") == _whats_in_there(), "it's the same dungeon for both of you")
	_check(down.is_led_by_you and not await sam.ask("main.dungeon.is_led_by_you"), "you're the one who leads")
	_check(down.company() == [mate] and await sam.ask("main.dungeon.company().size()") == 1 and mate.visible, "you can see each other")
	_is_close(mate.global_position, await sam.ask("main.player.global_position"), 0.1, "they're where they think they are")
	_check(absf(await sam.ask("main.dungeon.clock") - down.clock) < 0.2, "the traps keep the same time")

	var urns := _find_room(func(room: Room) -> bool: return room is not FightRoom and room._urns.size() >= 2)
	var room := down.rooms[urns]
	_drop_in(urns)
	await sam.run("test._drop_in(%d)" % urns)
	await _pause(0.3)
	for i in room._urns.size():
		if i % 2 == 0:
			room._urns[i].hurt(20.0, room._urns[i].heart())
		else:
			await sam.run("main.dungeon.rooms[%d]._urns[%d].hurt(20.0, Vector3.ZERO)" % [urns, i])
	await _pause(0.4)
	_check(room._urns.all(func(urn: Urn) -> bool: return urn.is_broken) and await sam.ask("main.dungeon.rooms[%d]._urns.all(func(urn): return urn.is_broken)" % urns), "you can both smash urns, for both of you")
	var nook := _find_room(func(each: Room) -> bool: return each is NookRoom and not each.chests.is_empty())
	await sam.run("main.dungeon.rooms[%d].chests[0].opened.emit()" % nook)
	await _pause(0.4)
	_check(down.rooms[nook].chests[0].is_open and await sam.ask("main.dungeon.rooms[%d].chests[0].is_open" % nook), "they can open a chest for both of you")
	_check(down.haul.gold > 0 and await sam.ask("main.dungeon.haul.gold") == down.haul.gold, "you both get what's in it (%d gold)" % down.haul.gold)
	var powder := _find_room(func(each: Room) -> bool: return not each._kegs.is_empty())
	await sam.run("main.dungeon.rooms[%d]._kegs[0].hurt(5.0, Vector3.ZERO)" % powder)
	await _pause(0.25)
	_check(is_instance_valid(down.rooms[powder]._kegs[0]) and down.rooms[powder]._kegs[0].is_broken, "they can set off a keg")
	await _pause(1.8)
	_check(not is_instance_valid(down.rooms[powder]._kegs[0]) and await sam.ask("not is_instance_valid(main.dungeon.rooms[%d]._kegs[0])" % powder), "and it goes off for both of you")
	var secret := _find_room(func(each: Room) -> bool: return not each._weak_walls.is_empty())
	var which: int = down.rooms[secret]._weak_walls.keys()[0]
	var wall: Breakable = down.rooms[secret]._weak_walls[which]
	var before := wall.health
	wall.hurt(4.0, wall.heart())
	await sam.run("main.dungeon.rooms[%d]._weak_walls[%d].hurt(3.0, Vector3.ZERO)" % [secret, which])
	await _pause(0.3)
	_check(is_equal_approx(wall.health, before - 7.0) and is_equal_approx(await sam.ask("main.dungeon.rooms[%d]._weak_walls[%d].health" % [secret, which]), wall.health), "you can knock a wall down together")
	wall.hurt(wall.health + 1.0, wall.heart())
	await _pause(0.3)
	_check(await sam.ask("main.dungeon.rooms[%d]._weak_walls[%d].is_broken" % [secret, which]), "until it's gone")

	var gold: int = await sam.ask("main.captain.gold")
	var theirs: int = await sam.ask("main.dungeon.haul.gold")
	await sam.run("test._drop_in(0)\nawait test._walk_out()")
	_check(await sam.ask("await test._until(func(): return main.trip_report.visible, 5.0)"), "they can leave without you")
	await sam.run("test._press_key(\"use\")\nawait test._wait(3)")
	_check(await sam.ask("main.captain.gold") == gold and theirs > 0 and gold >= theirs, "with what they've found")
	_check(await sam.ask("main.captain.scroll_to(test._gate().delve) == null"), "their scroll has burned up as well")
	_check(down.is_on and down.company().is_empty() and mate.place == Mate.Place.WORLD, "you carry on alone")
	down.find_key()
	var vault := _find_room(func(each: Room) -> bool: return each is VaultRoom)
	down.rooms[vault].tell(&"unlocked")
	_drop_in(urns)
	await _pause(0.4)
	_check(await sam.ask("await test._until(func(): return test._gate().is_open, 3.0)"), "the door's still open for them")
	await sam.run("test._stand_at_gate(1.8)\nawait test._pause(4.8)\nawait test._walk_to(test._gate().to_global(Vector3(0.0, 0.0, ForgeGate.FACE - 5.2)), 8.0, 0.5)\ntest._hold(\"move_forward\", true)\nawait test._until(func(): return main.dungeon.is_on, 5.0)\ntest._release_keys()", 40.0)
	await _pause(1.0)
	_check(await sam.ask("main.dungeon.is_on") and down.company().size() == 1, "so they can come back in")
	_check(await sam.ask("main.dungeon.rooms[%d]._urns.all(func(urn): return urn.is_broken) and main.dungeon.rooms[%d].chests[0].is_open and main.dungeon.rooms[%d]._weak_walls[%d].is_broken and main.dungeon.rooms[%d].is_unlocked" % [urns, nook, secret, which, vault]), "nothing's been put back")
	_check(await sam.ask("main.dungeon.haul.is_empty()"), "and there's nothing in their sack")
	_check(await sam.ask("main.dungeon.whats_charted()") == down.whats_charted(), "you have the same map")
	_check(absf(await sam.ask("main.dungeon.clock") - down.clock) < 0.2, "and the same time")
	await sam.run("test._press_key(\"map\")\nawait test._pause(0.4)")
	_check(await sam.ask("main.dungeon_map.visible and not test.paused"), "they can look at the map while you go on")

	gold = main.captain.gold
	var found: int = down.haul.gold
	_drop_in(0)
	await _walk_to(down.rooms[0].to_global(down.rooms[0].on_floor(down.rooms[0].plan.doors[0].at - down.rooms[0].plan.doors[0].way * 1.4)), 10.0, 1.0)
	_check(main.hud.get_node("%OfferText").text == "Leave, and take everyone with you", "you know that it's the end of the trip for both of you")
	await _walk_out()
	_check(not down.is_on and main.captain.gold >= gold and gold >= found and main.captain.scroll_to(_gate().delve) == null, "you leave with everything you've found")
	_check(await sam.ask("await test._until(func(): return not main.dungeon.is_on, 3.0)"), "that brings them out as well")
	await _pause(0.6)
	_check(await sam.ask("not main.dungeon_map.visible and main.state == main.State.PLAYING and main.hud.get_node(\"%MessageText\").text.begins_with(\"Robin has come out\")"), "and they know why")
	_check(not _gate().is_open and await sam.ask("not test._gate().is_open and main.party.trip.leader == null"), "the door's shut again")


## Two halls full of skeletons, one of you gets locked out, and both of you go down.
func brawling() -> void:
	var sam := await _go_ashore_with("Sam", 1)
	await _go_under(sam, 4)
	var down: Dungeon = main.dungeon
	var mate: Mate = main.party.mates[0]
	var index := _find_room(func(room: Room) -> bool: return room is HallRoom and room.goal == HallRoom.Goal.WAVES)
	var hall: HallRoom = down.rooms[index]
	var there := "main.dungeon.rooms[%d]" % index
	await sam.run("test._drop_by(%d)" % index)
	_drop_in(index)
	_check(await _until(func() -> bool: return hall.stage == FightRoom.Stage.FIGHTING, 2.0), "it starts as soon as you're in there")
	await _pause(0.5)
	_check(await sam.ask(there + ".stage == 1 and %s.gates.values().all(func(gate): return gate.is_shut)" % there), "the gates shut in front of them")
	_check(await sam.ask("main.hud.get_node(\"%Fight\").visible") == false and _panel() != "", "only you get to see how it's going")
	_check(down.people_by(hall).size() == 2, "they're close enough to count")
	await sam.run("test._hold(\"use\", true)\nawait test._pause(1.1)\ntest._release_keys()\nawait test._pause(0.9)")
	_check(await sam.ask("main.dungeon.here == %s and %s.holds(main.player.global_position)" % [there, there]), "but they can squeeze through")
	sam.run("await test._until(func():\n\t\t%s\n\t\treturn %s.stage == 2, 80.0)" % [TOUGH, there], 90.0)
	_check(await _until(func() -> bool: return hall.standing().size() == hall.enough(hall._waves[0]).size(), 9.0), "there are enough skeletons for two (%d instead of %d)" % [hall.standing().size(), hall._waves[0].size()])
	main.fighter.health = 100.0
	await _pause(1.0)
	await _compare_skeletons(sam)
	_check(await sam.ask("test._panel()") == _panel() and _panel().begins_with("Wave 1"), "you both see how it's going (%s)" % _panel())
	var one := down.fight.standing()[0]
	var before := one.health
	await sam.run("main.dungeon.fight.find(%d).hurt(6.0, Vector3.FORWARD)" % one.id)
	await _pause(0.3)
	_check(absf(one.health - before + 6.0) < 0.1, "they can hurt them")
	await sam.run("test._drop_in(%d, Vector2(3.0, 0.0))" % index)
	_check(await _until(func() -> bool:
		main.fighter.health = maxf(main.fighter.health, 60.0)
		return down.fight.guardians.any(func(guardian: Guardian) -> bool: return guardian.prey == mate) and down.fight.guardians.any(func(guardian: Guardian) -> bool: return guardian.prey == main.player), 15.0), "they go for both of you")
	var most := 0
	var won := await _until(func() -> bool:
		main.fighter.health = 100.0
		most = maxi(most, hall.standing().size())
		if Engine.get_process_frames() % 12 == 0 and not hall.standing().is_empty():
			hall.standing()[0].hurt(500.0, Vector3.FORWARD)
		return hall.stage == FightRoom.Stage.WON, 70.0)
	_check(won, "you can win")
	await _pause(2.2)
	_check(await sam.ask(there + ".stage == 2 and not %s.gates.values().any(func(gate): return gate.is_shut)" % there), "then the gates open for both of you")
	_check(hall.chests.size() == 1 and await sam.ask(there + ".chests.size()") == 1, "there's a chest")
	_is_close(hall.chests[0].global_position, await sam.ask(there + ".chests[0].global_position"), 0.02, "in the same place")
	var gold := down.haul.gold
	await sam.run(there + ".chests[0].opened.emit()")
	await _pause(0.3)
	_check(down.haul.gold > gold and await sam.ask("main.dungeon.haul.gold") == down.haul.gold, "for both of you")
	_check(down.has_key == await sam.ask("main.dungeon.has_key"), "you both know about the key")
	_check(await sam.ask("main.dungeon.fight.standing().is_empty()"), "and nobody's left standing on their side")

	index = _find_room(func(room: Room) -> bool: return room is HallRoom and room.goal == HallRoom.Goal.STAKES)
	hall = down.rooms[index]
	there = "main.dungeon.rooms[%d]" % index
	_drop_in(index)
	await sam.run("test._drop_in(%d)" % index)
	await _until(func() -> bool: return hall.stage == FightRoom.Stage.FIGHTING, 3.0)
	sam.run("await test._until(func():\n\t\t%s\n\t\treturn %s.stage == 2, 40.0)" % [TOUGH, there], 50.0)
	await _pause(2.5)
	main.fighter.health = 100.0
	_check(hall.standing().size() > 0, "the skull stakes call skeletons")
	before = hall._stakes[0].health
	hall._stakes[0].hurt(10.0, hall._stakes[0].heart())
	await sam.run(there + "._stakes[0].hurt(10.0, Vector3.ZERO)")
	await _pause(0.3)
	_check(is_equal_approx(hall._stakes[0].health, before - 20.0) and is_equal_approx(await sam.ask(there + "._stakes[0].health"), before - 20.0), "you can smash one together")
	hall._stakes[0].hurt(500.0, hall._stakes[0].heart())
	hall._stakes[1].hurt(500.0, hall._stakes[1].heart())
	await _pause(0.4)
	_check(await sam.ask(there + "._stakes.filter(func(stake): return stake.is_broken).size()") == 2, "they can see that two are gone")
	main.fighter.health = 100.0
	await sam.run(there + "._stakes[2].hurt(500.0, Vector3.ZERO)")
	await _pause(0.6)
	_check(hall.stage == FightRoom.Stage.WON and await sam.ask(there + ".stage") == 2, "that's the end of it")

	var knock_out := "main.fighter.burn(500.0, main.player.position + Vector3.FORWARD)"
	await sam.run("main.fighter.powers = Powers.new()\n" + knock_out)
	await _pause(0.8)
	_check(await sam.ask("main.player.has_fallen and main._waiting > 0.0") and mate.doing == Mate.Doing.LYING, "they're knocked out, and they wait for you")
	_check(await _walk_to_moving(func() -> Vector3: return mate.global_position, 14.0, 1.3), "you can get to them")
	await _pause(0.2)
	_check(main.hud.get_node("%OfferText").text == "Help Sam up", "you can help them up")
	_hold("use", true)
	await _pause(Mate.HELP_SECONDS + 0.4)
	_release_keys()
	await _pause(0.3)
	_check(await sam.ask("not main.player.has_fallen and main.dungeon.is_on"), "they're back on their feet")
	await sam.run(knock_out)
	await _pause(0.5)
	var number: int = main.captain.scroll_to(_gate().delve).number
	main.fighter.burn(500.0, main.player.position)
	_check(await _until(func() -> bool: return not down.is_on, 5.0), "if you're both down, you wake up outside")
	await _pause(0.8)
	_check(await sam.ask("not main.dungeon.is_on and main.fighter.health == 100.0 and not main.player.frozen and not main.trip_report.visible"), "so do they")
	_check(not main.trip_report.visible and main.captain.scroll_to(_gate().delve).number != number, "without your loot, but with the scroll")


## All three kinds of puzzle, and a jump across the lava.
func puzzling() -> void:
	var sam := await _go_ashore_with("Sam", 2)
	await _go_under(sam, 1)
	var down: Dungeon = main.dungeon
	var index := _find_room(func(room: Room) -> bool: return room is BellRoom)
	var bells: BellRoom = down.rooms[index]
	var there := "main.dungeon.rooms[%d]" % index
	_drop_in(index)
	await _pause(0.5)
	await sam.run("test._drop_in(%d)" % index)
	var is_quiet := func() -> bool: return bells._playing < 0
	_check(bells._playing >= 0 and await sam.ask(there + "._playing >= 0"), "the bells play for both of you")
	await _until(is_quiet, 8.0)
	await _pause(0.4)
	bells._try_to_ring((bells.tunes[0][0] + 1) % 4)
	await _pause(0.4)
	_check(bells.heard == 0 and bells.standing().size() == 2 and await sam.ask("main.dungeon.fight.guardians.size()") == 2, "a wrong note wakes somebody up")
	for guardian in bells.standing():
		guardian.hurt(500.0, Vector3.FORWARD)
	for round_now in 2:
		await _until(is_quiet, 8.0)
		await _pause(0.5)
		for i in bells.tunes[round_now].size():
			if i % 2 == 0:
				bells._try_to_ring(bells.tunes[round_now][i])
			else:
				await sam.run(there + "._try_to_ring(%s.tunes[%d][%d])" % [there, round_now, i])
			await _pause(0.3)
			main.fighter.health = 100.0
			if i == 1:
				_check(await sam.ask(there + ".heard") == bells.heard and bells.heard == 2, "you can ring them together")
	await _pause(1.8)
	_check(bells.is_solved and await sam.ask(there + ".is_solved"), "that's the tune")
	_is_close(bells.chests[0].global_position, await sam.ask(there + ".chests[0].global_position"), 0.02, "there's a chest for both of you")

	await _swap_dungeons(sam, 4)
	index = _find_room(func(room: Room) -> bool: return room is BrazierRoom)
	var fires: BrazierRoom = down.rooms[index]
	there = "main.dungeon.rooms[%d]" % index
	_drop_in(index)
	await sam.run("test._drop_in(%d)" % index)
	await _pause(0.4)
	var wrong := range(6).filter(func(i: int) -> bool: return i not in fires.wanted)
	await sam.run("%s.tell(&\"light\", %d)" % [there, fires.wanted[0]])
	await _pause(0.3)
	_check(fires._is_lit[fires.wanted[0]] and await sam.ask(there + "._is_lit") == fires._is_lit, "they can light a fire")
	fires.tell(&"light", wrong[0])
	await _pause(1.2)
	_check(not true in fires._is_lit and await sam.ask(there + "._is_lit") == fires._is_lit, "after a wrong one they all go out")
	_check(fires.standing().size() == 2 and await sam.ask("main.dungeon.fight.standing().size()") == 2, "and somebody wakes up")
	for guardian in fires.standing():
		guardian.hurt(500.0, Vector3.FORWARD)
	fires.tell(&"light", fires.wanted[0])
	fires.tell(&"light", fires.wanted[1])
	await sam.run("%s.tell(&\"light\", %d)" % [there, fires.wanted[2]])
	await _pause(0.4)
	_check(fires.is_solved and await sam.ask(there + ".is_solved"), "three right ones open the way")

	await _swap_dungeons(sam, 6)
	index = _find_room(func(room: Room) -> bool: return room is CannonRoom)
	var gun: CannonRoom = down.rooms[index]
	there = "main.dungeon.rooms[%d]" % index
	_drop_in(index)
	await sam.run("test._drop_in(%d)" % index)
	await _pause(0.4)
	await sam.run(there + "._pick_up(CannonRoom.Step.BALL)")
	gun._pick_up(CannonRoom.Step.POWDER)
	await _pause(0.4)
	_check(gun._carried != null and await sam.ask(there + "._carried != null"), "you can each carry something")
	_check(gun.standing().size() == 4, "they mind that")
	for guardian in gun.standing():
		guardian.hurt(500.0, Vector3.FORWARD)
	await sam.run(there + "._use_gun()")
	_check(await sam.ask("main.hud.get_node(\"%MessageText\").text") == "The powder goes in first." and gun.step == CannonRoom.Step.POWDER, "the powder goes in first")
	gun._use_gun()
	await _pause(0.3)
	await sam.run(there + "._use_gun()")
	await _pause(0.3)
	_check(gun.step == CannonRoom.Step.FIRE and await sam.ask(there + ".step") == CannonRoom.Step.FIRE and await sam.ask(there + "._carried == null"), "between you, you load her")
	await sam.run(there + "._use_gun()")
	_check(await _until(func() -> bool: return gun.is_solved, CannonRoom.FUSE + 1.0), "they light the fuse")
	await _pause(0.4)
	_check(await sam.ask(there + ".is_solved and %s._wall.is_broken" % there), "and the way's clear for both of you")

	index = _find_room(func(room: Room) -> bool: return room is CrossingRoom and room.plan.variant == RoomShapes.Crossing.STONES)
	var lake: CrossingRoom = down.rooms[index]
	there = "main.dungeon.rooms[%d]" % index
	var weak := lake.steps.find_custom(func(step: Node3D) -> bool: return step is FloatStone and step.sinks)
	var stone: FloatStone = lake.steps[weak]
	var top := stone.position.y
	main.player.go_ashore(lake.to_global(lake.on_floor(Vector2(0.0, lake.edge + 2.0), 0.2)), 0.0)
	down.go_to(lake)
	await sam.run("main.player.go_ashore(%s.steps[%d].global_position + Vector3.UP * 0.1, 0.0)\nmain.dungeon.go_to(%s)" % [there, weak, there])
	await _pause(FloatStone.HOLDS + 0.9)
	_check(stone.position.y < top - 0.3, "a stone sinks under your friend's feet")
	_is_close(Vector3(0.0, stone.position.y, 0.0), Vector3(0.0, await sam.ask(there + ".steps[%d].position.y" % weak), 0.0), 0.5, "at the same time for both of you")
	await sam.run("main.fighter.health = 100.0\nmain.player.go_ashore(%s.to_global(%s.on_floor(Vector2(0.0, -%s.edge - 2.0), 0.2)), 0.0)" % [there, there, there])
	await _pause(0.8)
	_check(lake._are_up and await sam.ask("main.dungeon.fight.standing().size()") == lake.standing().size() and not lake.standing().is_empty(), "somebody's waiting for them on the far side")
	await _until(func() -> bool: return not stone._is_sinking and stone.position.y > top - 0.05, 9.0)
	var on_it := "main.player.go_ashore(%s.steps[%d].global_position + Vector3.UP * 0.1, 0.0)" % [there, weak]
	for i in 3: # one after the other, but nobody for long
		await sam.run("main.fighter.health = 100.0\n" + on_it + "\nawait test._pause(0.45)\ntest._drop_in(%d, Vector2(0.0, 12.0))" % index)
		main.player.go_ashore(stone.global_position + Vector3.UP * 0.1, 0.0)
		await _pause(0.45)
		main.player.go_ashore(lake.to_global(lake.on_floor(Vector2(0.0, lake.edge + 2.0), 0.2)), 0.0)
		await _pause(0.5)
	_check(not stone._is_sinking and stone.position.y > top - 0.05, "it doesn't mind lots of feet, as long as nobody stays")
	await sam.run("main.fighter.health = 100.0\n" + on_it)
	main.player.go_ashore(stone.global_position + Vector3.UP * 0.1, 0.0)
	await _pause(0.5)
	_check(World.flat_distance(main.player.global_position, stone.global_position) < 0.1 and await sam.ask("World.flat_distance(main.player.global_position, %s.steps[%d].global_position)" % [there, weak]) < 0.1, "nobody gets pushed off it")
	main.player.go_ashore(lake.to_global(lake.on_floor(Vector2(0.0, lake.edge + 2.0), 0.2)), 0.0)
	await _pause(0.3)
	var bank := lake.on_floor(Vector2(0.0, lake.edge + 2.0), 0.2)
	while lake.can_stand(lake.to_global(bank + Vector3.FORWARD * 0.1)):
		bank += Vector3.FORWARD * 0.1
	main.player.go_ashore(lake.to_global(bank), 0.0)
	await sam.run("main.fighter.health = 100.0\nmain.player.go_ashore(%s.to_global(Vector3%s), 0.0)" % [there, bank + Vector3.BACK * 0.3])
	await _pause(1.0)
	_check(lake.can_stand(main.player.global_position) and main.fighter.health > 99.0, "and nobody gets pushed in from the side")
	await sam.run("main.fighter.health = 100.0\ntest._drop_in(%d, Vector2(0.0, 12.0))" % index)
	await _until(func() -> bool: return not stone._is_sinking and stone._stood.is_empty() and stone.position.y > top - 0.05, 9.0)
	await sam.run(on_it + "\nawait test._pause(0.3)\nmain.fighter.powers = Powers.new()\nmain.fighter.burn(500.0, main.player.position)\nawait test._pause(0.6)")
	_check(await sam.ask("main.player.has_fallen and %s.can_stand(main.player.global_position)" % there), "if you're knocked out over the lava, you're lying where somebody can get to you")


## What the host says to a copy of the game with another version.
func _say_version(version: int) -> String:
	var answers: Array[String] = []
	var line := ENetMultiplayerPeer.new()
	line.create_client("127.0.0.1", main.party.port)
	var net := SceneMultiplayer.new()
	net.auth_callback = func(_id: int, said: PackedByteArray) -> void: answers.append(said.get_string_from_utf8())
	net.peer_authenticating.connect(func(id: int) -> void: net.send_auth(id, ("PIRATES|%d|Old Joe" % version).to_utf8_buffer()))
	net.multiplayer_peer = line
	await _until(func() -> bool:
		net.poll()
		return not answers.is_empty(), 5.0)
	line.close()
	return answers[0] if answers else ""


## Leaves, and goes into another one together.
func _swap_dungeons(friend: Friend, number: int) -> void:
	main.dungeon.haul = Haul.new()
	await friend.run("main.dungeon.haul = Haul.new()")
	main._leave_dungeon()
	await _until(func() -> bool: return not main.dungeon.is_on, 3.0)
	await _pause(1.6)
	_check(await friend.ask("not main.dungeon.is_on"), "you both come out")
	await _go_under(friend, number)


## All three bosses, and what you get for beating them.
func bossing() -> void:
	var sam := await _go_ashore_with("Sam", 3)
	var down: Dungeon = main.dungeon
	var is_first := true
	for number: int in [4, 6, 1]:
		if is_first:
			await _go_under(sam, number)
		else:
			await _swap_dungeons(sam, number)
		is_first = false
		var index := _find_room(func(room: Room) -> bool: return room is BossRoom)
		var arena: BossRoom = down.rooms[index]
		var there := "main.dungeon.rooms[%d]" % index
		_drop_in(index)
		await sam.run("test._drop_in(%d)" % index)
		sam.run("await test._until(func():\n\t\t%s\n\t\treturn %s.stage == 2, 60.0)" % [TOUGH, there], 70.0)
		_check(await _until(func() -> bool: return arena._find(arena.boss) != null, 5.0), "%s is waiting for you" % arena.boss.title)
		main.fighter.health = 100.0
		var him := arena._find(arena.boss)
		await _pause(1.5)
		main.fighter.health = 100.0
		_check(him.most_health > arena.boss.health * 1.7, "with more health for two (%d instead of %d)" % [him.most_health, arena.boss.health])
		await _compare_skeletons(sam)
		_check(_panel() != "" and await sam.ask("test._panel()") == _panel(), "you both see their health (%s)" % _panel())
		var blasts := [0]
		down.fight.laid.connect(func(_blast: Blast) -> void: blasts[0] += 1)
		await sam.run("main.set_meta(\"blasts\", 0)\nmain.dungeon.fight.child_entered_tree.connect(func(node):\n\t\tif node is Blast:\n\t\t\tmain.set_meta(\"blasts\", main.get_meta(\"blasts\") + 1))")
		for part in 2:
			for guardian in down.fight.standing():
				if guardian == him:
					guardian.hurt(him.most_health * 0.36, Vector3.FORWARD)
			await _pause(1.2)
			main.fighter.health = 100.0
		if arena is CaptainRoom:
			_check((arena as CaptainRoom)._calls == 2 and await sam.ask(there + "._calls") == 2, "he calls his crew twice")
		elif arena is ForgemasterRoom:
			_check((arena as ForgemasterRoom)._mood == 2 and await sam.ask(there + "._mood") == 2, "he gets angry")
		elif arena is TwinsRoom:
			_check(await sam.ask(there + "._blade.speed") == (arena as TwinsRoom)._blade.speed, "they get faster")
		_check(await _until(func() -> bool:
			main.fighter.health = 100.0
			return blasts[0] >= 3 or arena is TwinsRoom, 12.0), "watch the floor")
		await _pause(0.3)
		_check(arena is TwinsRoom or await sam.ask("main.get_meta(\"blasts\")") >= blasts[0], "it's just as dangerous for them (%d)" % blasts[0])
		await _compare_skeletons(sam)
		_check(await _until(func() -> bool:
			main.fighter.health = 100.0
			for guardian in down.fight.standing():
				guardian.hurt(400.0, Vector3.FORWARD)
			return arena.stage == FightRoom.Stage.WON, 20.0), "you can win")
		await _pause(1.0)
		_check(down.is_beaten and await sam.ask("main.dungeon.is_beaten and %s.stage == 2 and main.dungeon.haul.beaten == \"%s\"" % [there, arena.boss.title]), "you've both beaten them")
		var hoard := _find_room(func(room: Room) -> bool: return room is HoardRoom)
		var weapon: Gear = (down.rooms[hoard] as HoardRoom).weapon
		var title := weapon.title if weapon else (down.rooms[hoard] as HoardRoom).relic.title
		var count := "main.dungeon.haul.gear.size() + main.dungeon.haul.stuff.get(Smithing.TWIN_LOCK, 0)"
		_drop_in(hoard)
		(down.rooms[hoard] as HoardRoom)._take()
		await _pause(0.3)
		_check(down.haul.gear.size() + down.haul.stuff.get(Smithing.TWIN_LOCK, 0) == 1 and await sam.ask(count) == 0, "the %s is yours" % title)
		await sam.run("test._drop_in(%d)\nmain.dungeon.rooms[%d]._take()" % [hoard, hoard])
		_check(await sam.ask(count) == 1, "and there's one for them")
		down.haul = Haul.new()
		await sam.run("main.dungeon.haul = Haul.new()")


## A friend turns up in the middle of it, and then whoever was leading goes home.
func chasing() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _pause(0.3)
	var down: Dungeon = main.dungeon
	await _knock_with(4)
	await _walk_in()
	await _pause(0.6)
	var index := _find_room(func(room: Room) -> bool: return room is HallRoom and room.goal == HallRoom.Goal.WAVES)
	var hall: HallRoom = down.rooms[index]
	var there := "main.dungeon.rooms[%d]" % index
	_drop_in(1)
	_drop_in(index)
	await _until(func() -> bool: return hall.standing().size() == hall._waves[0].size(), 9.0)
	main.fighter.health = 100000.0
	var sam := await _invite("Sam")
	await _pause(0.5)
	_check(await sam.ask("await test._until(func(): return main.party.trip.is_inside and main.party.trip.leader == main.party.mates[0], 2.0)"), "somebody who's just joined knows you're in there")
	await sam.run("main.spawn_menu.spawned.emit(main.spawn_menu.village)\nawait test._pause(0.3)\ntest._stand_at_gate()")
	_check(await sam.ask("await test._until(func(): return test._gate().is_open, 3.0)"), "the door opens for them")
	await sam.run("await test._walk_in()\nawait test._pause(0.8)", 40.0)
	_check(await sam.ask(there + ".stage == 1 and %s._wave == 1 and %s.gates.values().all(func(gate): return gate.is_shut)" % [there, there]), "they find you in the middle of a fight")
	await _compare_skeletons(sam)
	_check(await sam.ask("main.dungeon.rooms[1].is_charted and not main.dungeon.rooms[1].is_known"), "they can see where you've been")
	await sam.run("test._drop_by(%d)\nawait test._pause(0.3)\ntest._hold(\"use\", true)\nawait test._pause(1.1)\ntest._release_keys()\nawait test._pause(0.8)" % index)
	_check(await sam.ask("main.dungeon.here == " + there), "they can join in")
	await sam.run("main.party.leave()")
	await _pause(1.5)
	_check(await sam.ask("not main.dungeon.is_on and main.party.trip.leader == null and main.dungeon.rooms.is_empty()"), "if they go home, they're out of there")
	_check(down.is_on and down.company().is_empty() and not down.fight.standing().any(func(guardian: Guardian) -> bool: return guardian.prey != main.player), "and it all carries on without them")
	main.open_spawn_menu()
	await _pause(0.3)

	await sam.run("main.party.join(\"127.0.0.1\", %d)" % main.party.port)
	await _until(func() -> bool: return main.party.mates.size() == 1, 8.0)
	await _pause(0.4)
	main.fighter.recover()
	main.spawn_menu.spawned.emit(main.villages()[0])
	await sam.run("main.trip_report.close()\nmain.spawn_menu.spawned.emit(main.spawn_menu.village)\nawait test._pause(0.3)\nawait test._knock_with(6)")
	_stand_at_gate(1.8)
	_check(await _until(func() -> bool: return _gate().is_open and down.number == 6, 5.0), "now it's their turn")
	await _walk_in()
	_check(not down.is_on, "you have to wait for them")
	await sam.run("await test._walk_in()\nawait test._pause(0.8)", 40.0)
	await _walk_in()
	_check(down.is_on and not down.is_led_by_you, "you can follow them in")
	await _pause(1.0)
	_check(await sam.ask("test._whats_in_there()") == _whats_in_there(), "it's their dungeon")
	var nook := _find_room(func(room: Room) -> bool: return room is NookRoom and not room.chests.is_empty())
	down.rooms[nook].chests[0].opened.emit()
	await _pause(0.4)
	var found := down.haul.gold
	_check(found > 0 and await sam.ask("main.dungeon.haul.gold") == found, "you can open a chest in it")
	var gold: int = main.captain.gold
	await sam.run("main.party.leave()")
	_check(await _until(func() -> bool: return main.trip_report.visible, 5.0), "when they go home, you're out of there")
	_check(main.captain.gold >= gold and gold >= found and not down.is_on, "with what you've found")
	_check(await sam.ask("main.dungeon.is_on and main.dungeon.is_led_by_you and main.dungeon.company().is_empty()"), "and they carry on alone")


# --- Treasure -------------------------------------------------------------------------

const ONE := "main.porter.burdens[0]"


## There's one chest, and it's the same one for everybody.
func sharing() -> void:
	var sam := await _go_ashore_with("Sam", 0)
	var mate: Mate = main.party.mates[0]
	var village: Village = main.villages()[0]
	main.player.go_ashore(village.to_global(village.trader_spot.origin) + Vector3(0.0, 0.2, 0.0), 0.0)
	await sam.run("main.player.go_ashore(Vector3%s, 0.0)" % (main.player.global_position + Vector3(1.5, 0.3, 0.0)))
	await _pause(0.6)
	var prize := Prize.chest(320)
	prize.is_shared = true
	_put_near(prize)
	var chest: Burden = main.porter.burdens[0]
	await _pause(0.3)
	_check(await sam.ask("main.porter.burdens.size()") == 1 and await sam.ask(ONE + ".prize.describe()") == chest.prize.describe(), "your friend sees what you've found")
	_is_close(chest.global_position, await sam.ask(ONE + ".global_position"), 0.02, "in the same place")
	await sam.run("main.porter.reach_for(%s)" % ONE)
	await _pause(0.4)
	_check(await sam.ask("main.porter.yours == " + ONE) and chest.carrier == mate.seat and not chest.visible, "they can pick it up")
	_check(mate.carrying == chest.prize.good and mate.person.pose == Person.Pose.CARRY and mate._load.is_visible_in_tree(), "you see it in their arms")
	main.porter.reach_for(chest)
	await _pause(0.3)
	_check(main.porter.yours == null and await sam.ask("main.porter.yours != null"), "you can't take it away from them")
	await sam.run("main.player.go_ashore(Vector3%s, 90.0)\nawait test._pause(0.5)\nmain.porter.put_down()" % (main.player.global_position + Vector3(3.0, 0.3, 1.0)))
	await _pause(0.4)
	_check(chest.carrier == Burden.NOBODY and chest.visible and mate.carrying == null, "they can put it down again")
	_is_close(chest.global_position, await sam.ask(ONE + ".global_position"), 0.02, "in the same place for both of you")

	var ends: Array[int] = []
	for i in 4: # both at the same moment
		sam.run("main.porter.reach_for(%s)" % ONE)
		if i % 2 == 0:
			await _pause(0.02)
		main.porter.reach_for(chest)
		await _pause(0.4)
		var theirs: bool = await sam.ask("main.porter.yours != null")
		_check(theirs != (main.porter.yours != null), "only one of you gets it")
		ends.append(chest.carrier)
		_check(await sam.ask("await test._until(func(): return %s.carrier == %d, 1.5)" % [ONE, chest.carrier]), "and you agree on who")
		main.porter.put_down()
		await sam.run("main.porter.put_down()")
		await _pause(0.3)

	# Somebody who joins later.
	await sam.run("main.porter.reach_for(%s)" % ONE)
	_put_near(Prize.make(Wares.IDOL))
	main.captain.shelve(Prize.chest(80))
	main._save()
	var ann := await _invite("Ann")
	await _pause(0.8)
	_check(await ann.ask("main.porter.burdens.size()") == 2 and await ann.ask("main.porter.burdens.filter(func(one): return one.carrier == 1).size()") == 1, "somebody who joins later sees what's lying about, and what's in Sam's arms")
	_check(await ann.ask("main.party.mate_in(0).ship.treasure.size()") == 1, "and what's on your shelves")

	# Selling it.
	var gold: int = main.captain.gold
	var sams: int = await sam.ask("main.captain.gold")
	var anns: int = await ann.ask("main.captain.gold")
	await sam.run("main._open_market(main.villages()[0])\nmain.market.get_node(\"%SellAll\").pressed.emit()\nmain.market.closed.emit()")
	await _pause(0.7)
	var got: int = await sam.ask("main.captain.gold") - sams
	_check(got >= 320, "they can sell it (+%d)" % got)
	_check(main.captain.gold == gold + got and await ann.ask("main.captain.gold") == anns + got, "and everyone gets just as much")
	_check("Sam sold the" in main.hud.get_node("%MessageText").text, "you're told about it")
	_check(main.porter.burdens.size() == 1 and await ann.ask("main.porter.burdens.size()") == 1, "then it's gone")

	# Going home with something.
	await ann.run("main.spawn_menu.spawned.emit(main.spawn_menu.village)\nawait test._pause(0.4)\nmain.porter.reach_for(main.porter.burdens[0])\nawait test._pause(0.4)")
	await sam.run("main.porter.leave(Prize.chest(50), Transform3D(Basis.IDENTITY, main.player.global_position))")
	await _pause(0.3)
	_check(main.porter.burdens.size() == 2, "there are two things about")
	await ann.run("main.party.leave()")
	await _pause(0.5)
	_check(main.porter.burdens.size() == 1 and await sam.ask("main.porter.burdens.size()") == 1, "when Ann goes home, what's in her arms goes with her")
	_check(await ann.ask("main.porter.yours != null and main.porter.burdens.size() == 1"), "and the rest stays here")
	await sam.run("main.party.leave()")
	await _pause(0.5)
	_check(main.porter.burdens.size() == 1 and await sam.ask("main.porter.burdens.is_empty()"), "what Sam found is still lying here when they've left")
	await ann.run("main.party.join(\"127.0.0.1\", %d)" % main.party.port)
	await _pause(1.5)
	_check(await ann.ask("main.porter.yours == null and main.captain.shelves.size() == 1 and main.porter.burdens.size() == 1"), "if she comes back, hers is on her shelves and she can see yours")


## Getting things onto each other's ships, and what happens when one goes down.
func stowing() -> void:
	var sam := await _go_ashore_with("Sam", 1)
	var mate: Mate = main.party.mates[0]
	var rack := mate.ship.shelves
	_check(rack != null, "your friend's ship has shelves")
	main.porter.hand_you(Prize.chest(210))
	main.player.board(Vector3(rack.position.x, rack.position.y + 0.1, rack.position.z - 1.3), mate.ship)
	await _pause(0.5)
	_check(await _press_for("Put the %s on Sam's shelves" % Prize.chest(210).describe()), "you can put a chest on their shelves")
	await _pause(0.5)
	_check(main.porter.yours == null and main.porter.burdens.is_empty(), "it's out of your arms")
	_check(await sam.ask("main.captain.shelves.size() == 1 and main.captain.shelves[0].worth == 210"), "it's theirs now")
	_check(mate.ship.treasure.size() == 1 and rack._things.size() == 1, "and you can see it there")
	_check("Robin put the" in await sam.ask("main.hud.get_node(\"%MessageText\").text"), "they know it was you")
	await sam.run("while main.captain.shelf_room() > 0:\n\tmain.captain.shelve(Prize.chest(20))\nmain._save()")
	main.porter.hand_you(Prize.chest(60))
	await _pause(0.4)
	_check(mate.ship.treasure.size() == await sam.ask("main.captain.ship.shelves()"), "you can see that they're full")
	await _press_for("Put the %s on Sam's shelves" % Prize.chest(60).describe())
	await _pause(0.4)
	_check(main.porter.yours != null, "then it stays in your arms")
	main.porter.put_down()
	await _pause(0.3)
	_check(main.porter.burdens[0].vessel == mate.ship and await sam.ask(ONE + ".vessel == main.ship"), "but you can leave it on their deck")

	# Out at sea.
	main.player.board(main.ship.model.eye + Vector3(0.0, 0.0, -1.5), main.ship)
	await sam.run("main.player.board(main.ship.model.eye + Vector3(0.0, 0.0, -1.5), main.ship)\nmain.moored_at = null\nmain.ship.place(Vector3(-950.0, 0.0, 950.0), 0.0)")
	main.moored_at = null
	main.ship.place(Vector3(-900.0, 0.0, 950.0), 0.0)
	await _pause(1.0)
	_is_close(main.porter.burdens[0].global_position, mate.ship.to_global(main.porter.burdens[0].at.origin), 0.05, "it sails along with them")
	main.porter.leave(Prize.chest(90), Transform3D(Basis.IDENTITY, main.ship.position + Vector3(12.0, 0.0, 0.0)), true)
	await _pause(0.3)
	_check(await sam.ask("main.porter.burdens.size()") == 2 and await sam.ask("main.porter.burdens[1].is_afloat"), "you both see what's floating about")
	main.ship.place(main.ship.position + Vector3(9.0, 0.0, 0.0), 0.0)
	await _pause(0.6)
	_check(main.captain.shelves.size() == 1 and main.porter.yours == null and main.porter.burdens.size() == 1, "your crew pulls it out")
	_check(await sam.ask("main.porter.burdens.size()") == 1, "so it's gone for both of you")

	var count: int = await sam.ask("main.captain.shelves.size()")
	await sam.run("main.ship.hurt(9999.0)")
	await _pause(5.5)
	var floating: int = main.porter.burdens.filter(func(burden: Burden) -> bool: return burden.is_afloat).size()
	_check(floating == count + 1, "when they sink, all their treasure floats (%d of %d)" % [floating, count + 1])
	_check(await sam.ask("main.porter.burdens.size()") == floating and mate.ship.treasure.is_empty(), "for both of you, and their shelves are empty")
	main.ship.place(Vector3(-950.0, 0.0, 950.0), 0.0)
	await _pause(5.0)
	_check(main.captain.shelves.size() > 2, "you can fish it out for them (%d)" % main.captain.shelves.size())


## The parts of the story that you can do together.
func telling() -> void:
	var sam := await _go_ashore_with("Sam", 1)
	var captain: Captain = main.captain
	var quests: Quests = main.quests
	var widow := "main.skeletons._ships.filter(func(ship): return ship.patrol.part == Quests.WIDOW)[0]"
	_check(not await sam.ask(widow + ".visible"), "nobody's looking for the Grinning Widow yet")
	captain.asked.append(Quests.Job.GANNET)
	_check(quests.step(Quests.Job.GANNET) == "hunt", "you are now")
	_check(await sam.ask("await test._until(func(): return main.party.tale.is_anyone_in(SharedTale.Part.WIDOW), 4.0)"), "and your friend's computer knows it")
	await sam.run("main.captain.asked.append(Quests.Job.GANNET)")
	var gold: int = await sam.ask("main.captain.gold")
	quests.find_page(4)
	_check(await sam.ask("await test._until(func(): return main.quests.has_page(4), 3.0)"), "when you've done it, they've done it too")
	_check(await sam.ask("main.captain.gold") == gold + Quests.INES_PAYS, "and Ines pays them as well")
	_check("Robin has found a page" in await sam.ask("main.hud.get_node(\"%MessageText\").text"), "they hear who it was")
	quests.find_page(3)
	await _pause(0.6)
	_check(not await sam.ask("main.quests.has_page(3)"), "but not if they haven't started on it")

	# Everybody hears the same stones.
	main.weather.hour = 22.0
	await sam.run("main.weather.hour = 22.0")
	var stones := quests.stones
	stones.touched.emit(Stones.ORDER[0])
	_check(await sam.ask("await test._until(func(): return main.quests.stones.woken == 1, 3.0)") and stones.woken == 1, "if you wake a stone, it's awake for both of you")
	await sam.run("main.quests.stones.touched.emit(Stones.ORDER[1])")
	_check(await _until(func() -> bool: return stones.woken == 2, 3.0), "and so are theirs")
	var ann := await _invite("Ann")
	_check(await ann.ask("await test._until(func(): return main.quests.stones.woken == 2, 5.0)"), "somebody who turns up later gets to hear how far you are")
	await sam.run("main.quests.stones.touched.emit(Stones.ORDER[3])")
	_check(await _until(func() -> bool: return stones.woken == 0, 3.0) and await ann.ask("await test._until(func(): return main.quests.stones.woken == 0, 3.0)"), "one mistake and they're all asleep again")


## Everybody has their own totem, and it wakes up for whoever was there.
func waking() -> void:
	var sam := await _go_ashore_with("Sam", 3)
	var captain: Captain = main.captain
	var down: Dungeon = main.dungeon
	var ember: Good = Quests.CINDER.totem
	captain.gear.append(Smithing.HAMMER)
	await sam.run("main.captain.gear.append(Smithing.HAMMER)")
	for boss in 3:
		if boss != RoomShapes.Boss.TWINS:
			captain.beat(Quests.CINDER, boss)
	var number := 0
	for i in range(1, 60):
		if DungeonPlan.boss_of(i) == RoomShapes.Boss.TWINS:
			number = i
			break
	await _go_under(sam, number)
	var arena := _find_room(func(room: Room) -> bool: return room is BossRoom)
	var index := _find_room(func(room: Room) -> bool: return room is HoardRoom)
	var hoard: HoardRoom = down.rooms[index]
	var theirs := "main.dungeon.rooms[%d]" % index
	_check(hoard._awake == 5 and await sam.ask(theirs + "._awake") == 0, "it's nearly awake for you, and fast asleep for your friend")
	_drop_in(arena)
	await sam.run("test._drop_in(%d)" % arena)
	sam.run("await test._until(func():\n\t\t%s\n\t\treturn main.dungeon.is_beaten, 30.0)" % TOUGH, 40.0)
	_check(await _until(func() -> bool:
		main.fighter.health = 100.0
		for guardian in down.fight.standing():
			guardian.hurt(400.0, Vector3.FORWARD)
		return down.is_beaten, 30.0), "you beat them together")
	await _pause(0.6)
	_check(captain.count_beaten(Quests.CINDER) == 3 and await sam.ask("main.captain.count_beaten(Quests.CINDER)") == 1, "it counts for both of you")
	_check(not captain.still_to_beat(Quests.CINDER).size() and await sam.ask("main.captain.still_to_beat(Quests.CINDER).size()") == 2, "you've met them all, and they've got two to go")
	_drop_in(index)
	hoard.meet()
	await sam.run("test._drop_in(%d)\n%s.meet()" % [index, theirs])
	await _pause(3.0)
	_check(hoard._awake == 7 and await sam.ask(theirs + "._awake") == 2, "the same face wakes up for both of you")
	hoard._take_totem()
	await sam.run(theirs + "._take_totem()")
	await _pause(0.5)
	_check(main.porter.yours != null and main.porter.yours.prize.good == ember, "you can take yours")
	_check(await sam.ask("main.porter.yours == null and %s._totem.visible" % theirs), "theirs stays where it is")
	_check(await sam.ask("main.porter.burdens.any(func(burden): return burden.prize.good == Quests.CINDER.totem and burden.carrier == main.party.mates[0].seat)"), "they can see what you've got in your arms")
	main._leave_dungeon()
	_check(await _until(func() -> bool: return not down.is_on, 4.0), "out you go")
	await _pause(1.5)
	_check(captain.scroll_to(Quests.CINDER) == null and main.porter.yours != null, "you've still got it, and your scroll's used up")
	_check(await sam.ask("await test._until(func(): return not main.dungeon.is_on, 5.0)"), "they come out too")
	main.trip_report.hide()
	await _pause(0.5)

	# A present.
	var mate: Mate = main.party.mates[0]
	var spot: Vector3 = mate.ship.totem_rail.spot_of(ember)
	main.player.frozen = false
	main.player.board(Vector3(spot.x, mate.ship.model.eye.y - Player.EYES, spot.z + 0.9), mate.ship)
	await _pause(0.5)
	_check(await _press_for("Set the Ember Totem in its place on Sam's ship"), "you can give it to your friend")
	await _pause(0.6)
	_check(main.porter.yours == null and await sam.ask("main.captain.totems.size() == 1 and main.ship.totem_rail._shown.size() == 1"), "then it's theirs")
	_check(mate.ship.totem_rail._shown.has(ember) and main.ship.totem_rail._shown.is_empty(), "and you can see it on their railing")
	main.porter.hand_you(Prize.make(ember))
	await _pause(0.5)
	await _press_for("Set the Ember Totem in its place on Sam's ship")
	await _pause(0.5)
	_check(main.porter.yours != null and "already got one" in main.hud.get_node("%MessageText").text, "they only need one")
	var ann := await _invite("Ann")
	_check(await ann.ask("await test._until(func(): return main.party.mates.any(func(mate): return mate.ship.totems.size() == 1), 5.0)"), "somebody who turns up later sees it too")


## An old ship comes up, and there's one chest on her.
func wrecking() -> void:
	var sam := await _go_ashore_with("Sam", 0)
	_check(main.drowned.is_up_to_you and not await sam.ask("main.drowned.is_up_to_you"), "the host decides when they come up")
	var wreck: SunkenWreck = main.drowned.rise(77, Vector3(-950.0, 0.0, 950.0), 0.6)
	wreck.age = SunkenWreck.RISING + 1.0
	await _pause(0.5)
	_check(await sam.ask("main.drowned.find(77) != null"), "she comes up for both of you")
	await sam.run("main.drowned.find(77).age = %f" % wreck.age)
	await _pause(0.2)
	_is_close(wreck.position, await sam.ask("main.drowned.find(77).position"), 0.1, "in the same place")
	_check(wreck.chest_gold == await sam.ask("main.drowned.find(77).chest_gold"), "with the same chest")
	await sam.run("main.player.go_ashore(Vector3%s, 0.0)" % wreck.to_global(wreck.chest.position + Vector3(-1.2, 0.3, -1.2)))
	main.player.go_ashore(wreck.to_global(wreck.chest.position + Vector3(-0.9, 0.3, -2.2)), 0.0)
	await _pause(0.4)
	sam.run("main._take_drowned_chest(main.drowned.find(77))")
	main._take_drowned_chest(wreck)
	await _pause(0.6)
	var theirs: bool = await sam.ask("main.porter.yours != null")
	_check(theirs != (main.porter.yours != null), "only one of you gets the chest")
	_check(wreck.is_emptied and await sam.ask("main.drowned.find(77).is_emptied") and main.porter.burdens.size() == 1, "and it isn't there any more")
	_check(main.porter.burdens[0].prize.is_shared, "but it belongs to both of you")
	_check(not main.captain.stuff.is_empty() and await sam.ask("not main.captain.stuff.is_empty()"), "you both get something to forge with")
	main._take_key_piece(wreck)
	await sam.run("main._take_key_piece(main.drowned.find(77))")
	_check(main.captain.stuff[Smithing.KEY_PIECE] == 1 and await sam.ask("main.captain.stuff[Smithing.KEY_PIECE]") == 1, "and a piece of the key each")
	var ann := await _invite("Ann")
	await _pause(0.5)
	_check(await ann.ask("main.drowned.find(77) != null and main.drowned.find(77).is_emptied and absf(main.drowned.find(77).age - %f) < 3.0" % wreck.age), "somebody who joins later sees her as well")
	await sam.run("main.party.leave()")
	_check(await sam.ask("main.drowned.is_up_to_you"), "when Sam's alone again, their sea has its own")


## Your friend's got the doorman on board. You can see him pointing, and what he finds comes up for both of you.
func pointing() -> void:
	var sam := await _go_ashore_with("Sam", 0)
	var mate: Mate = main.party.mates[0]
	await sam.run("main.captain.gear.append(Smithing.HAMMER)\nmain.captain.has_forged = true\nmain._take_on(Shipmate.of(Shipmate.DOORMAN))\nmain.captain.heard.append(\"tull.knock\")")
	await sam.run("main.ship.place(Vector3(-950.0, 0.0, 950.0), 0.0)\nmain.ship.anchored = true\nmain.player.board(main.ship.model.gangway * Vector3(0.3, 1.0, 1.0), main.ship)")
	_check(await _until(func() -> bool: return mate.ship.doorman() != null, 3.0), "you can see who's on their ship")
	_check(mate.ship.doorman().rank == CoralBones.DOORMAN and main.captain.crew.size() == CREW.size(), "in his top hat, but he isn't yours")
	main.ship.place(Vector3(-950.0, 0.0, 990.0), 0.0)
	main.ship.anchored = true
	main.player.board(main.ship.model.gangway * Vector3(0.3, 1.0, 1.0), main.ship)
	_check(await _until(func() -> bool: return is_finite(mate.ship.lookout) and mate.ship.doorman().pose == Person.Pose.POINT, 15.0), "he's pointing")
	_check(absf(angle_difference(mate.ship.lookout, await sam.ask("main.ship.lookout"))) < 0.05, "the same way for both of you")
	_check(not is_finite(main.ship.lookout), "nobody's pointing on your ship")
	var goal: Vector3 = await sam.ask("main.doorman.target()")
	await sam.run("main.ship.place(%s, 0.0)\nmain.ship.anchored = true" % var_to_str(goal + Vector3(50.0, 0.0, 0.0)))
	_check(await _until(func() -> bool: return main.drowned.wrecks.any(func(wreck: SunkenWreck) -> bool: return World.flat_distance(wreck.position, goal) < 130.0), 4.0), "what he finds comes up in your game")
	_check(await sam.ask("await test._until(func(): return main.drowned.wrecks.size() == 1, 3.0)"), "and in theirs, once")
	await _pause(11.0)
	await sam.run("main.drowned.wrecks[0].piece.used.emit()")
	_check(await sam.ask("main.quests.pieces()") == 1 and main.quests.pieces() == 0 and main.drowned.wrecks[0].piece.enabled, "they take their piece, and there's still one for you")
	_check(await sam.ask("await test._until(func(): return main.cutscene.is_on, 5.0)"), "he tells them about it")
	_check(not main.cutscene.is_on and not main.player.frozen, "and you can get on with things meanwhile")
	await sam.run("main.cutscene._finish()")
	await _pause(0.5)
	_check(await sam.ask("main.doorman.target() != Vector3.INF and World.flat_distance(main.doorman.target(), main.ship.position) > 200.0"), "then he's pointing somewhere else")


# --- The bottom of the sea ------------------------------------------------------------

## The Drowned Court with a friend: what swims about, the puzzles, and sending treasure up.
func diving() -> void:
	var sam := await _go_ashore_with("Sam", 0)
	way = Quests.DROWNED
	await sam.run("test.way = Quests.DROWNED")
	await _go_under(sam, 3)
	var down: Dungeon = main.dungeon
	var mate: Mate = main.party.mates[0]
	_check(down.is_sea() and await sam.ask("main.dungeon.is_sea() and main.player.is_sunk"), "you're both at the bottom of the sea")
	_check(await sam.ask("test._whats_in_there()") == _whats_in_there(), "it's the same for both of you")
	_check(mate.whereabouts().distance_to(_gate().global_position) < 0.1, "anyone outside would know where you are")

	var index := _find_room(func(room: Room) -> bool: return room is LanternRoom)
	var plates: LanternRoom = down.rooms[index]
	var there := "main.dungeon.rooms[%d]" % index
	_drop_in(index)
	await sam.run("test._drop_in(%d)" % index)
	await _pause(0.5)
	var on_plate := "main.player.go_ashore(%s.to_global(%s.on_floor(%s.middle_of(%%s), 0.1)), 0.0)\nawait test._pause(0.35)" % [there, there, there]
	await sam.run(on_plate % (there + ".path[0]"))
	await _pause(0.3)
	_check(plates.done == 1 and await sam.ask(there + ".done") == 1, "they light the first plate for both of you")
	main.player.go_ashore(plates.to_global(plates.on_floor(plates.middle_of(plates.path[1]), 0.1)), 0.0)
	await _pause(0.5)
	_check(plates.done == 2 and await sam.ask(there + ".done") == 2, "and you light the next")
	var wrong := Vector2i.ZERO
	while wrong in plates.path:
		wrong.x += 1
	await sam.run("main.fighter.health = 100.0\n" + on_plate % ("Vector2i%s" % wrong))
	await _pause(0.5)
	_check(plates.done == 0 and await sam.ask(there + ".done") == 0 and await sam.ask("main.fighter.health < 100.0"), "if they step on a wrong one, it stings them and all the lights go out")
	_check(plates.standing().size() == await sam.ask("main.dungeon.fight.standing().size()"), "and you both see who heard it (%d)" % plates.standing().size())
	_check(await _until(func() -> bool: # the plates stay dark until they're gone
		for guardian in plates.standing():
			guardian.hurt(900.0, Vector3.FORWARD)
		return plates.standing().is_empty(), 8.0), "you can beat them")
	_check(await sam.ask("await test._until(func(): return %s.standing().is_empty(), 3.0)" % there), "they're gone for your friend as well")
	await _pause(1.5)
	_check(plates.standing().is_empty() and main.fighter.health > 99.0, "standing where the lights went out isn't another mistake")
	for i in plates.path.size():
		main.fighter.health = 100.0
		if i % 2 == 0:
			await sam.run("main.fighter.health = 100.0\n" + on_plate % (there + ".path[%d]" % i))
		else:
			main.player.go_ashore(plates.to_global(plates.on_floor(plates.middle_of(plates.path[i]), 0.1)), 0.0)
		await _pause(0.4)
	_check(await _until(func() -> bool: return plates.is_solved, 1.5) and await sam.ask("await test._until(func(): return %s.is_solved, 1.5)" % there), "together you get to the other side")

	index = _find_room(func(room: Room) -> bool: return room is DriftRoom)
	there = "main.dungeon.rooms[%d]" % index
	var drift: DriftRoom = down.rooms[index]
	_drop_in(index, Vector2(0.0, 12.0))
	await sam.run("test._drop_in(%d, Vector2(0.0, 12.0))" % index)
	await _pause(0.3)
	for step in drift.steps.size():
		_is_close(drift.steps[step].position, await sam.ask(there + ".steps[%d].position" % step), 1.2, "the same things swim past")
	await sam.run("main.fighter.health = 100.0\nmain.player.go_ashore(%s.steps[0].global_position + Vector3.UP * 1.2, 0.0)" % there)
	_check(await _until(func() -> bool: return mate.global_position.y > drift.steps[0].global_position.y + 2.0, 3.0), "a jellyfish throws your friend up")

	# Something heavy to send up.
	index = _find_room(func(room: Room) -> bool: return room._hoist != null)
	_drop_in(index)
	await sam.run("main.fighter.health = 100.0\ntest._drop_in(%d)" % index)
	await _pause(0.3)
	down.unearth(Prize.chest(330), Transform3D(Basis.IDENTITY, main.player.global_position))
	await _pause(0.5)
	_check(await sam.ask("main.porter.burdens.size()") == 1, "you both see a chest that's down there")
	await sam.run("main.porter.reach_for(%s)\nawait test._until(func(): return main.porter.yours != null, 2.0)\nawait test._pause(0.2)" % ONE)
	_check(await _until(func() -> bool: return mate.carrying != null, 2.0), "they pick it up")
	await sam.run("main.dungeon.rooms[%d]._hoist.used.emit()" % index)
	await _pause(0.6)
	var sent: Burden = main.porter.burdens[0]
	_check(sent.carrier == Burden.NOBODY and sent.global_position.y < 20.0 and sent.is_lost and await sam.ask("main.porter.yours == null"), "and send it up to the beach")
	_is_close(sent.global_position, await sam.ask(ONE + ".global_position"), 0.05, "it's in the same place for both of you")
	_check(down.rooms[index]._hoist.is_busy(), "you see it go up")
	down.unearth(Prize.chest(40), Transform3D(Basis.IDENTITY, main.player.global_position))
	await _pause(0.3)

	var key: Vector3i = Vector3i(0, 0, 0)
	_check(key == Vector3i.ZERO and main.porter.burdens.size() == 2, "there's one more")
	_drop_in(0)
	await _pause(0.2)
	main._leave_dungeon()
	_check(await _until(func() -> bool: return not down.is_on, 3.0), "you leave")
	await _pause(1.2)
	_check(await sam.ask("not main.dungeon.is_on and not main.player.is_sunk"), "and so do they")
	_check(main.porter.burdens.size() == 1 and await sam.ask("main.porter.burdens.size()") == 1, "what you sent up is still there, and what you left behind isn't")


## Somebody joins while you're fighting the kraken, with things left half done behind you.
func latecoming() -> void:
	main.spawn_menu.spawned.emit(main.villages()[0])
	await _pause(0.3)
	way = Quests.DROWNED
	var down: Dungeon = main.dungeon
	await _knock_with(3)
	await _walk_in()
	await _pause(0.6)
	var lights := _find_room(func(room: Room) -> bool: return room is LanternRoom)
	var plates: LanternRoom = down.rooms[lights]
	_drop_in(lights)
	for i in 3:
		main.player.go_ashore(plates.to_global(plates.on_floor(plates.middle_of(plates.path[i]), 0.1)), 0.0)
		await _pause(0.3)
	_check(plates.done == 3, "you light some of the plates")
	down.unearth(Prize.chest(120), Transform3D(Basis.IDENTITY, main.player.global_position))
	var arena := _find_room(func(room: Room) -> bool: return room is KrakenRoom)
	var kraken: KrakenRoom = down.rooms[arena]
	_drop_in(arena, Vector2(0.0, 11.0))
	process_frame.connect(_stay_healthy)
	_check(await _until(func() -> bool: return kraken.stage == FightRoom.Stage.FIGHTING and kraken.sum_up() > 0, 8.0), "the kraken's awake")
	var sam := await _invite("Sam")
	await sam.run("test.way = Quests.DROWNED\nmain.spawn_menu.spawned.emit(main.spawn_menu.village)\nawait test._pause(0.3)\ntest._stand_at_gate()")
	_check(await sam.ask("await test._until(func(): return test._gate().is_open, 3.0)"), "the well opens for them")
	await sam.run("await test._walk_in()\nawait test._pause(0.8)", 40.0)
	var there := "main.dungeon.rooms[%d]" % arena
	_check(await sam.ask("main.dungeon.is_on and %s.stage == 1" % there), "they find you in the middle of a fight")
	_check(await sam.ask(there + ".sum_up()") == kraken.sum_up(), "with the same arms")
	_check(await sam.ask("main.dungeon.rooms[%d].done" % lights) == 3, "the plates are as you left them")
	_check(await sam.ask("main.porter.burdens.size()") == main.porter.burdens.size() and await sam.ask("main.porter.burdens.any(func(one): return one.prize.worth == 120)"), "and so is the chest")
	await sam.run("test.process_frame.connect(test._stay_healthy)\ntest._drop_by(%d)\nawait test._pause(0.3)\ntest._hold(\"use\", true)\nawait test._pause(1.1)\ntest._release_keys()\nawait test._pause(0.8)" % arena)
	_check(await sam.ask("main.dungeon.here == " + there), "they can join in")
	_check(await _until(func() -> bool: return kraken.beast.crowd == 2 and kraken.beast.most_health > 1000.0, 2.0), "and now it takes two of you")
	_check(await _until(func() -> bool:
		for arm in kraken.arms:
			if arm.is_there():
				arm.hurt(30.0, arm.global_position)
		return kraken.is_down, 12.0), "you cut its arms off")
	_check(await sam.ask("await test._until(func(): return %s.is_down, 1.5)" % there), "they see its head go down")
	var before := kraken.beast.health
	await sam.run("%s.beast.hurt(50.0, Vector3.ZERO)" % there)
	_check(await _until(func() -> bool: return kraken.beast.health < before - 45.0, 1.5), "and they can hurt it")
	process_frame.disconnect(_stay_healthy)


func _stay_healthy() -> void:
	main.fighter.health = Fighter.FULL_HEALTH


## The three who can be at the bottom of the Drowned Court.
func monsters() -> void:
	var sam := await _go_ashore_with("Sam", 3)
	way = Quests.DROWNED
	await sam.run("test.way = Quests.DROWNED")
	var down: Dungeon = main.dungeon
	var is_first := true
	for number: int in [1, 4, 6]:
		if is_first:
			await _go_under(sam, number)
		else:
			await _swap_dungeons(sam, number)
		is_first = false
		var index := _find_room(func(room: Room) -> bool: return room is BossRoom)
		var arena: BossRoom = down.rooms[index]
		var there := "main.dungeon.rooms[%d]" % index
		_drop_in(index, Vector2(0.0, 11.0))
		await sam.run("test._drop_in(%d, Vector2(2.0, 11.0))" % index)
		sam.run("await test._until(func():\n\t\t%s\n\t\treturn %s.stage == 2, 90.0)" % [TOUGH, there], 100.0)
		_check(await _until(func() -> bool: return arena.stage == FightRoom.Stage.FIGHTING, 6.0), "%s is waiting for you" % arena.boss.title)
		main.fighter.health = 100.0
		await _pause(3.0)
		main.fighter.health = 100.0
		_check(await sam.ask(there + ".stage") == 1, "for both of you")
		if arena is BeastRoom:
			var beast: Beast = (arena as BeastRoom).beast
			_check(beast.most_health > 1000.0, "it's tougher with two of you (%d)" % beast.most_health)
			var seen := 0
			for i in 90:
				main.fighter.health = 100.0
				await _pause(0.25)
				if arena.stage == FightRoom.Stage.WON:
					break
				if arena is KrakenRoom:
					var kraken: KrakenRoom = arena
					var up := kraken.arms.filter(func(arm: Tentacle) -> bool: return arm.is_there())
					if i % 8 == 0:
						await _pause(0.3)
						var now := kraken.sum_up()
						var theirs: int = await sam.ask(there + ".sum_up()")
						seen += int(now == theirs or now != kraken.sum_up())
					for arm: Tentacle in up:
						arm.hurt(30.0, arm.global_position)
				var before := beast.health
				await sam.run("%s.beast.hurt(40.0, Vector3.ZERO)" % there)
				await _pause(0.15)
				if beast.softness > 0.0 and before - beast.health > 40.0 * beast.softness * 0.9:
					seen += 1
				if arena is AnglerRoom and i % 4 == 0:
					_is_close(beast.position, await sam.ask(there + ".beast.position"), 4.0, "it's in the same place for both of you")
				if beast.softness > 0.0:
					beast.hurt(90.0 if beast.softness >= 1.0 else 200.0, beast.global_position)
			_check(seen > 1, "you both hurt it, and you both see it do the same things (%d times)" % seen)
		else:
			var him := arena._find(arena.boss)
			_check(him != null and him.most_health > arena.boss.health * 1.7, "he's tougher with two of you")
			await _compare_skeletons(sam)
			for part in 2:
				him.hurt(him.most_health * 0.36, Vector3.FORWARD)
				await _pause(1.5)
				main.fighter.health = 100.0
			_check((arena as KingRoom)._part == 2 and await sam.ask(there + "._part") == 2, "he gets angry")
			arena.tell(&"guns", 32 + 32 * KingRoom.CELLS)
			await _pause(0.4)
			_check((arena as KingRoom)._swirl.visible and await sam.ask(there + "._swirl.visible"), "the water goes round for both of you")
			await _until(func() -> bool:
				main.fighter.health = 100.0
				for guardian in down.fight.standing():
					guardian.hurt(500.0, Vector3.FORWARD)
				return arena.stage == FightRoom.Stage.WON, 20.0)
		_check(arena.stage == FightRoom.Stage.WON, "you can win")
		await _pause(1.0)
		_check(down.is_beaten and await sam.ask("main.dungeon.is_beaten and %s.stage == 2" % there), "you've both beaten %s" % arena.boss.title)
		_check(down.haul.stuff.get(Smithing.MOONPEARL, 0) == 1 and await sam.ask("main.dungeon.haul.stuff.get(Smithing.MOONPEARL, 0)") == 1, "and there's a moonpearl for each of you")
		var hoard := _find_room(func(room: Room) -> bool: return room is HoardRoom)
		await sam.run("test._drop_in(%d)\nmain.dungeon.rooms[%d]._take()" % [hoard, hoard])
		_check(await sam.ask("main.dungeon.haul.gear.size() + main.dungeon.haul.stuff.get(Smithing.DEEP_LIGHT, 0)") == 1 and down.haul.gear.is_empty(), "what's on the pedestal is theirs")
		(down.rooms[hoard] as HoardRoom)._take()
		await _pause(0.2)
		_check(down.haul.gear.size() + down.haul.stuff.get(Smithing.DEEP_LIGHT, 0) == 1, "and there's one for you")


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
	var answer: String = await _say_version(Party.VERSION - 1)
	_check(answer.begins_with("SORRY|Your copy of the game is older"), "somebody with an older copy of the game is told so")
	answer = await _say_version(Party.VERSION + 1)
	_check(answer.begins_with("SORRY|Their copy of the game is older"), "and so is somebody with a newer one")
	_check(main.party.mates.size() == 3, "and they don't get in")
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
